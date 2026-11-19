# equilibrium-api

A small service that stores Equilibrium playtest sign-ups and play data in Postgres. It runs on Railway. Players never reach it directly: the Cloudflare Worker on `equilibrium.solorpunk.com` forwards `/api/*` here, strips the `/api` prefix, and adds two headers:

- `X-Edge-Secret`: a shared secret. Every write route refuses a request without the right value.
- `X-Client-IP`: the player's IP address, used only for the in-memory rate limit. It is not stored.

Stack: Node 22 (ES modules), Hono on `@hono/node-server`, node-postgres (`pg`), zod for validation. Tests use vitest and pg-mem (an in-memory Postgres), so they need no database.

## Routes

Paths are as the service sees them. The public URL adds `/api` in front.

| Method and path | Guard | Result |
|---|---|---|
| `GET /health` | none | `{ok: true}`, or 503 when the database does not answer |
| `POST /signup` | edge secret | 201 `{token, already: false}`; a known contact gives 200 `{already: true}` and no token |
| `DELETE /signup` | edge secret | body `{token}`; 204, or 404 for an unknown token. Unlinks the sign-up's testers |
| `POST /testers/link` | edge secret | body `{tester_id, token}`; 204. Attaches that sign-up to the tester |
| `DELETE /testers/:tester_id` | edge secret | 204. Deletes the tester, its attempts and their turns ("Delete my play data") |
| `POST /events/attempt` | edge secret | a batch of 1 to 20 attempts; 200 `{accepted: n}` (n = new attempts stored) |
| `GET /admin/testers` | admin bearer | progress per tester |
| `GET /admin/levels` | admin bearer | funnel per level (always 25 rows) |
| `GET /admin/attempts/:id` | admin bearer | one attempt and its turns |

Errors are always JSON `{error: "..."}`: 400 for a body that fails the schema, 401 for a wrong admin token, 403 for a wrong edge secret, 404, 413 for a body over 256 KB, 429 when one IP sends more than 60 writes a minute.

The request shapes are in `src/schemas.js`; they follow the shared contract between the landing page, the game and this service. Points worth knowing:

- The sign-up token is shown once, in the 201 answer. The database keeps only its SHA-256 (`signups.token_hash`). The landing page stores the token in the browser under `localStorage["equilibrium.signup_token"]`.
- Each attempt has a `client_id` made by the game. A resent `client_id` is ignored, so the game can retry a batch safely.
- With `detail: "anonymous"` the service drops the `turns` and keeps only the summary row. Only `detail: "detailed"` stores the per-wave layouts.
- `finished_at` without a time zone is read as UTC.

## Tables

The schema is `migrations/001_init.sql`. Migrations run on every start: each file that is not yet listed in `schema_migrations` runs inside a transaction. The files also use `IF NOT EXISTS`, so running one twice is harmless.

- `signups`: contact, device, reader / motion / colour answers, `token_hash`, the linked `tester_id`.
- `testers`: one row per game install (a random id the game keeps), first and last seen, platform, browser family (never the full user agent), the linked `signup_id`.
- `attempts`: one row per level attempt: level, `attempt_no`, outcome, stars, score, turns, chaos, hints, rewinds, losses, times in seconds, `finished_at`, build, `detail`, `client_id` (unique).
- `attempt_turns`: one row per wave of a detailed attempt: `layout` and `losses` as JSON, collected, lost, `chaos_after`.

## Environment variables

| Name | Needed | Meaning |
|---|---|---|
| `DATABASE_URL` | yes | Postgres connection string. On Railway, reference the Postgres service: `${{Postgres.DATABASE_URL}}`. |
| `EDGE_SECRET` | yes | Shared with the Worker. Without it every write is refused. |
| `ADMIN_TOKEN` | yes | Bearer token for `/admin/*`. Without it every admin call is refused. |
| `PORT` | no | Railway sets it. Default 8080. |

Make both secrets long and random, for example `openssl rand -base64 48`.

## Run and test locally

```sh
cd services/equilibrium-api
npm install
npm test                     # vitest + pg-mem, no database needed

# against a local Postgres:
DATABASE_URL=postgres://localhost/equilibrium EDGE_SECRET=dev ADMIN_TOKEN=dev npm start
curl -s localhost:8080/health
```

## Deploy on Railway (manual steps)

These steps are for a person with access to the Railway account. Nothing here has been run.

1. In Railway, create a new project. Add a **PostgreSQL** database to it.
2. Add a service from this Git repository. In the service's settings set **Root Directory** to `services/equilibrium-api`. Railway then reads `railway.json`: Nixpacks build, `npm start`, health check on `/health`.
3. In the service's **Variables**, add:
   - `DATABASE_URL` = `${{Postgres.DATABASE_URL}}`
   - `EDGE_SECRET` = a new random secret
   - `ADMIN_TOKEN` = another new random secret
4. Deploy. The log shows `migrations applied: 001_init.sql` on the first start and `database schema up to date` after that.
5. Under **Networking**, generate a public domain (for example `equilibrium-api-production.up.railway.app`). The Worker needs it.
6. Give the Worker the same values: `RAILWAY_URL` = that `https://...` domain, `EDGE_SECRET` = the same secret (with `wrangler secret put`, in `deploy/site/`).
7. Check it: `curl https://<railway domain>/health` answers `{"ok":true}`, and a write without the secret answers 403.

Or with the Railway CLI, from `services/equilibrium-api`: `railway link`, `railway variables --set "EDGE_SECRET=..."` and so on, then `railway up`.

## Pull the analytics

### With the report script

```sh
cd services/equilibrium-api
export API_URL=https://equilibrium.solorpunk.com/api   # or the Railway domain
export ADMIN_TOKEN=...                                # the service's ADMIN_TOKEN
npm run report                     # levels and testers
node scripts/report.mjs levels     # per-level funnel
node scripts/report.mjs testers    # per-tester progress
node scripts/report.mjs attempt <attempt id>   # one attempt, wave by wave
```

### With the admin endpoints

```sh
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/levels
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/testers
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/attempts/<id>
```

- `/admin/testers`: for each tester, `furthest_level_won`, `total_stars` (the best stars of each level, added up), `attempts`, `time_total` (seconds), the linked `contact` (or null), browser family, first and last seen.
- `/admin/levels`: for each level 1 to 25, `attempts`, `testers`, `wins`, `win_rate` (null with no attempts), `outcomes` (`win`, `overload`, `stasis`, `incomplete`), `median_time_total`.
- `/admin/attempts/:id`: the attempt row and its `turns`, ordered by wave.

### With SQL

Connect with any Postgres client (`railway connect Postgres`, or psql with the public connection string from the Postgres service's **Connect** tab). Examples:

```sql
-- How far each tester got, and who they are when they linked a sign-up
SELECT t.id, s.contact,
       max(a.level) FILTER (WHERE a.outcome = 'win') AS furthest_won,
       count(a.*) AS attempts,
       round(sum(a.time_total)::numeric / 60, 1) AS minutes
FROM testers t
LEFT JOIN signups s ON s.id = t.signup_id
LEFT JOIN attempts a ON a.tester_id = t.id
GROUP BY t.id, s.contact
ORDER BY furthest_won DESC NULLS LAST;

-- Funnel: how many testers reached and won each level
SELECT level,
       count(DISTINCT tester_id) AS testers,
       count(DISTINCT tester_id) FILTER (WHERE outcome = 'win') AS testers_won,
       count(*) FILTER (WHERE outcome = 'overload') AS overloads,
       count(*) FILTER (WHERE outcome = 'stasis') AS stases,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY time_total) AS median_seconds
FROM attempts GROUP BY level ORDER BY level;

-- Attempts needed for a first win, per level
SELECT level, round(avg(first_win), 1) AS avg_attempts_to_win
FROM (SELECT tester_id, level, min(attempt_no) FILTER (WHERE outcome = 'win') AS first_win
      FROM attempts GROUP BY tester_id, level) w
WHERE first_win IS NOT NULL GROUP BY level ORDER BY level;

-- Why particles were lost on a level (detailed attempts only)
SELECT l->>'reason' AS reason, sum((l->>'count')::int) AS lost
FROM attempts a
JOIN attempt_turns t ON t.attempt_id = a.id
CROSS JOIN jsonb_array_elements(t.losses) l
WHERE a.level = 7
GROUP BY 1 ORDER BY 2 DESC;

-- Which operators testers placed, per level and wave
SELECT a.level, t.wave, p->>'type' AS operator, count(*)
FROM attempts a
JOIN attempt_turns t ON t.attempt_id = a.id
CROSS JOIN jsonb_array_elements(t.layout) p
GROUP BY 1, 2, 3 ORDER BY 1, 2, 4 DESC;
```

The `type` values are the game's internal operator ids: `adder` is Kin [+], `subtractor` is Tide [-], `multiplier` is Echo [*], `divider` is Prism [/].

## Privacy

- Play data is tied to a random tester id, not to a person, unless the player links their sign-up from the game.
- The full user agent and the IP address are never stored.
- `DELETE /signup` (with the token) removes a sign-up. `DELETE /testers/:id` removes a tester's play data. The game's "Delete my play data" button calls the second one.
