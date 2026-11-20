# equilibrium-api

A small service that stores Equilibrium playtest sign-ups and play data in Postgres. It runs on Railway. Players never reach it directly: the Cloudflare Worker on `equilibrium.solorpunk.com` forwards `/api/*` here, strips the `/api` prefix, and adds two headers:

- `X-Edge-Secret`: a shared secret. Every write route refuses a request without the right value.
- `X-Client-IP`: the player's IP address, used only for the in-memory rate limit. It is not stored.

Stack: Node 22 (ES modules), Hono on `@hono/node-server`, node-postgres (`pg`), zod for validation. Tests use vitest and pg-mem (an in-memory Postgres), so they need no database; the same tests also run against a real Postgres (see below).

## Routes

Paths are as the service sees them. The public URL adds `/api` in front, except for the admin routes, which exist only on the Railway domain.

| Method and path | Guard | Result |
|---|---|---|
| `GET /health` | none | `{ok: true}`, or 503 when the database does not answer |
| `POST /signup` | edge secret | 201 `{token, already: false}`; a known contact gives 200 `{already: true}` and no token |
| `DELETE /signup` | edge secret | body `{token}`; 204, or 404 for an unknown token. Deletes the sign-up and the play data of the testers linked to it; their ids are not remembered as deleted |
| `POST /testers/link` | edge secret | body `{tester_id, token}`; 204. Attaches that sign-up to the tester. 410 for a deleted tester |
| `DELETE /testers/:tester_id` | edge secret | 204. Deletes the tester, its attempts, their turns and their action rows ("Delete my play data"), and remembers the id as deleted |
| `POST /events/attempt` | edge secret | a batch of 1 to 20 attempts; 200 `{accepted: n}` (n = new attempts stored) |
| `POST /events/count` | edge secret | one anonymous finished level `{level, outcome, stars, first_win, build}` (no other keys); 204. Adds 1 to the day's row in `level_counts`; stores no tester id and no address |
| `GET /admin/testers` | admin bearer, Railway domain only | progress per tester |
| `GET /admin/levels` | admin bearer, Railway domain only | funnel per level (always 25 rows) |
| `GET /admin/counts` | admin bearer, Railway domain only | anonymous counts per level (always 25 rows); optional `?build=`, `?from=YYYY-MM-DD`, `?to=YYYY-MM-DD` (UTC days) |
| `GET /admin/testers/:id/attempts` | admin bearer, Railway domain only | one tester's attempts (ids, level, outcome, stars, ...), newest first, at most 1000 |
| `GET /admin/attempts/:id` | admin bearer, Railway domain only | one attempt and its turns; `:id` is the attempt id or the game's `client_id` |

Errors are always JSON `{error: "..."}`: 400 for a body that fails the schema (or a value Postgres refuses), 401 for a wrong admin token, 403 for a wrong edge secret, 404, 410 for a deleted tester, 413 for a body over 256 KB, 429 when a rate limit is reached.

Rate limits, all in memory. A client is its IPv4 address, or the /64 prefix of its IPv6 address (one home or phone usually holds a whole /64):

- Every edge route: 60 requests a minute per client, and 3000 a minute in all.
- `POST /signup` as well: 5 per client per 10 minutes. Its two answers (201 or 200 `{already: true}`) tell whether a contact signed up, so they are rationed.
- Admin routes: 10 a minute, counted before the token is checked, keyed by the connection's address. Behind Railway's proxy that is one budget for everyone, which is enough for the report script.

The admin routes answer 404 to a request that carries the edge secret, that is, one that came through the Worker. The Worker also answers 404 for `/api/admin/*` itself and never forwards it.

The request shapes are in `src/schemas.js`; they follow the shared contract between the landing page, the game and this service. Points worth knowing:

- The sign-up token is shown once, in the 201 answer. The database keeps only its SHA-256 (`signups.token_hash`). The landing page stores the token in the browser under `localStorage["equilibrium.signup_token"]`.
- Each attempt has a `client_id` made by the game. A resent `client_id` is ignored, so the game can retry a batch safely.
- With `detail: "anonymous"` the service drops the `turns` and the five action keys below, and keeps only the summary row. Only `detail: "detailed"` stores the per-wave layouts.
- A detailed attempt may carry the path of the attempt (spec 15.28). Every key is optional, and an attempt without them is stored as before:
  - `events`: every board action of the visit, in order. At most 2,000 events and 40,000 bytes as JSON. Each event has `k` (one of 24 fixed codes), `t` (seconds since the log began, a multiple of 0.5, at most 86400), `w` (the wave, from 1; 0 = unknown), an optional `via` (`touch`, `mouse`, `key`) and the keys of its kind (the table `EVENT_KEYS` in `src/schemas.js`). An unknown code, an unknown key or a text that is not in a list is a 400, not dropped.
  - `dropped`: how many events the game left out, per event code (`{press: 12}`).
  - `context`: the interface when the attempt ended: `lang`, `form` (`portrait` / `landscape`), `compact`, `font_scale`, `touch_only`, `reduced_motion`, `timer`, `tutorial` (`opened` / `none`). No other key is taken.
  - `waves`: at most 20 of `{wave, plan, replay, auto}` (seconds planned and replayed; whether the timer fired the pulse).
  - `first_win`: true when this win was the tester's first of the level. Stored as false when the outcome is not `win`.
- An attempt with large `events` should travel in a batch of its own: the body limit is 256 KB.
- An attempt has at most 20 turns, and a batch at most 200 turns in all. A batch is stored with one `INSERT` for its attempts, one for all their turns and one for all their action rows.
- A placement's `extra` is flat: at most 8 keys (lower-case names, up to 24 characters), each a number or a boolean. No strings, no nesting.
- `finished_at` must be a real date and time from the year 2000 to 9999 (so `0000-01-01` and `2026-02-30` are 400, not stored). Without a time zone it is read as UTC.
- Text fields must not contain control characters.
- After `DELETE /testers/:id`, that id stays deleted: a later batch for it answers 200 `{accepted: 0}` and stores nothing, a link answers 410, and a sign-up that names it is stored without the link. The game should still clear its upload queue and make a new tester id after a delete.

## Tables

The schema is in `migrations/` (`001_init.sql` to `004_attempt_actions.sql`). Migrations run on every start: each file that is not yet listed in `schema_migrations` runs inside a transaction. The files also use `IF NOT EXISTS`, so running one twice is harmless.

- `signups`: contact, device, reader / motion / colour answers, `token_hash`, the linked `tester_id`.
- `testers`: one row per game install (a random id the game keeps), first and last seen, platform, browser family (never the full user agent), the linked `signup_id`.
- `attempts`: one row per level attempt: level, `attempt_no`, outcome, stars, score, turns, chaos, hints, rewinds, losses, times in seconds, `finished_at`, build, `detail`, `client_id` (unique), `first_win` (null when the game did not send it, and for an anonymous report).
- `attempt_turns`: one row per wave of a detailed attempt: `layout` and `losses` as JSON, collected, lost, `chaos_after`.
- `attempt_actions`: one row per detailed attempt that sent any of `events`, `context`, `waves` or `dropped`, each as JSON; a key that was not sent is null.
- `deleted_testers`: the SHA-256 of each deleted tester id (never the id) and when it was deleted.

## Environment variables

| Name | Needed | Meaning |
|---|---|---|
| `DATABASE_URL` | yes | Postgres connection string. On Railway, reference the Postgres service: `${{Postgres.DATABASE_URL}}`. |
| `EDGE_SECRET` | yes | Shared with the Worker, at least 32 characters. Missing or shorter: every write is refused. |
| `ADMIN_TOKEN` | yes | Bearer token for `/admin/*`, at least 32 characters. Missing or shorter: the admin routes are off. |
| `PORT` | no | Railway sets it. Default 8080. |

Make both secrets long and random, for example `openssl rand -base64 48`. The service logs an error at start when one is missing or too short.

## Run and test locally

```sh
cd services/equilibrium-api
npm install
npm test                     # vitest + pg-mem, no database needed

# the same tests against a real Postgres (each test gets its own schema):
TEST_DATABASE_URL=postgres://postgres@127.0.0.1:5432/postgres npm test

# run it against a local Postgres:
DATABASE_URL=postgres://localhost/equilibrium \
  EDGE_SECRET="$(openssl rand -base64 48)" ADMIN_TOKEN="$(openssl rand -base64 48)" npm start
curl -s localhost:8080/health
```

## Deploy on Railway (manual steps)

These steps are for a person with access to the Railway account. The live service (project "equilibrium") was set up this way.

1. In Railway, create a new project. Add a **PostgreSQL** database to it.
2. Add a service from this Git repository. In the service's settings set **Root Directory** to `services/equilibrium-api`, and under **Deploy** set: start command `npm start`, health check path `/health` with a 60 s timeout, restart policy "On failure" with 5 retries. The default builder (Railpack) finds Node from `package.json`. These settings live on the service, not in a file: Railway's `railway.json` (Config as Code) stops working on 2026-12-01, and this repo does not use one.
3. In the service's **Variables**, add:
   - `DATABASE_URL` = `${{Postgres.DATABASE_URL}}`
   - `EDGE_SECRET` = a new random secret
   - `ADMIN_TOKEN` = another new random secret
4. Deploy. The log shows `migrations applied: 001_init.sql, 002_deleted_testers.sql, ...` (every file in `migrations/`) on the first start and `database schema up to date` after that.
5. Under **Networking**, generate a public domain (for example `equilibrium-api-production.up.railway.app`). The Worker needs it.
6. Give the Worker the same values: `RAILWAY_URL` = that `https://...` domain, `EDGE_SECRET` = the same secret (with `wrangler secret put`, in `deploy/site/`).
7. Check it: `curl https://<railway domain>/health` answers `{"ok":true}`, and a write without the secret answers 403.

Or with the Railway CLI, from `services/equilibrium-api`: `railway link`, `railway variables --set "EDGE_SECRET=..."` and so on, then `railway up`.

## Pull the analytics

### With the report script

```sh
cd services/equilibrium-api
export API_URL=https://<railway domain>   # the service's own domain; the public site answers 404 for admin
export ADMIN_TOKEN=...                    # the service's ADMIN_TOKEN
npm run report                     # levels and testers
node scripts/report.mjs levels     # per-level funnel
node scripts/report.mjs counts [build] [from] [to]   # anonymous level counts, all players
node scripts/report.mjs testers    # per-tester progress
node scripts/report.mjs attempts <tester id>   # one tester's attempts and their ids
node scripts/report.mjs attempt <attempt id>   # one attempt, wave by wave (or its client_id)
```

### The measures

The six measures of spec 15.28 (section 6), computed from the stored action events, as CSV:

```sh
cd services/equilibrium-api
DATABASE_URL=postgres://... npm run --silent measures > measures.csv
# the same: DATABASE_URL=postgres://... node scripts/measures.mjs > measures.csv
```

`DATABASE_URL` is the Postgres service's public connection string (its **Connect** tab). The script reads the database directly: there is no admin route for it and no HTTP call. It only reads. Without `DATABASE_URL` it exits with code 2. It reads every stored event once, so run it by hand, not on a timer.

One row per build, language, input kind and form, over every attempt that has an `attempt_actions` row (so: sent at Detailed by a build that records actions). `lang` and `form` are the attempt's `context`; `via` is the input kind most of its events carry (a tie goes to touch, then mouse, then key). Each is `unknown` where the attempt does not say. **A group of fewer than 5 testers gives no row**; it is not merged into another group. The rows hold no tester id and no attempt id.

| Column | Measure | Meaning |
|---|---|---|
| `build`, `lang`, `via`, `form` | | the group |
| `testers`, `attempts` | | distinct testers and attempts in the group |
| `first_place_avg` | 1 | seconds from a wave's `plan` event to its first `place`, averaged over the plans that have one before the next `plan`, `rewind` or `restart` |
| `refuses_per_wave` | 2 | `refuse` events divided by the waves planned (`plan` events: tries before a restart, waves undone by a rewind and a wave left before its pulse count, as their refusals do); empty when there is no `plan` event |
| `refuse_<why>` | 2 | `refuse` events with that reason: `locked`, `dialog`, `outside`, `occupied`, `blocked`, `no_stock`, `unavailable`, `nothing_selected`, `no_operator`, `other` |
| `hints_idle` | 3 | `hint` events with no place, move, rotate or remove before the next `pulse` (or the end of the attempt) |
| `hints_idle_closed` | 3 | those of `hints_idle` that the player closed before that pulse (`hint_close` with `by: player`) |
| `on_<on>` | 4 | `press` and `refuse` events together by what was under the pointer: `empty`, `emitter`, `observer`, `barrier`, `operator`, `outside` (a `refuse` without `on` is not counted) |
| `skips_per_attempt` | 5 | `skip` events divided by the attempts |
| `pulses_to_first_win_avg` | 6 | per tester and level: the `pulse` events of that tester's attempts at that level, in the order `attempt_no` then `finished_at`, up to and including the first attempt with `first_win` true; averaged over the tester-and-level pairs whose winning attempt is in this group. Earlier attempts count whatever group they are in; an attempt without an `attempt_actions` row has no pulses to count |
| `place_remove` | | `remove` events at a cell that got an operator (a `place`, or a `move` to it) since the last `plan`: a sign of trial and error |

An average is empty when there is nothing to divide by. The counting is in `src/measures.js` (`countersOf` for one attempt, `measureRows` for the groups).

### With the admin endpoints

```sh
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/levels
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/testers
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/testers/<tester id>/attempts
curl -s -H "Authorization: Bearer $ADMIN_TOKEN" $API_URL/admin/attempts/<id>
```

The admin limit is 10 calls a minute; list a tester's attempts with one call (`/admin/testers/<tester id>/attempts`, the tester ids come from `/admin/testers`) rather than opening attempts one by one.

- `/admin/testers`: for each tester, `furthest_level_won`, `total_stars` (the best stars of each level, added up), `attempts`, `time_total` (seconds), the linked `contact` (or null), browser family, first and last seen.
- `/admin/levels`: for each level 1 to 25, `attempts`, `testers`, `wins`, `win_rate` (null with no attempts), `outcomes` (`win`, `overload`, `stasis`, `incomplete`), `median_time_total`.
- `/admin/counts`: for each level 1 to 25, `tries`, `wins`, `first_wins`, `outcomes` (`win`, `overload`, `stasis`, `incomplete`) and `stars` (`[n0, n1, n2, n3]`), summed over the days asked for. The counts come from every player, including those who share no results, so they are larger than `/admin/levels`.
- `/admin/testers/:id/attempts`: `{tester_id, attempts}`, each with `id`, `client_id`, `level`, `attempt_no`, `outcome`, `stars`, `score`, turns played and total, `time_total`, `detail`, `finished_at`; newest first, at most 1000.
- `/admin/attempts/:id`: the attempt row and its `turns`, ordered by wave. `:id` is the attempt's `id` or its `client_id`.

The testers and levels answers are aggregated in SQL (`GROUP BY`, and `percentile_cont` for the median), so their cost does not grow with the attempts sent to Node.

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

- Play data is tied to a random tester id, not to a person. When the player picks "Detailed" in the game and signed up in the same browser, the game links that tester id to the sign-up (`POST /testers/link` also writes it into `signups.tester_id`), and `/admin/testers` shows the contact next to that id's play data. The game gives a new tester id before it links, so results sent earlier under "Results only" are not linked.
- The full user agent and the IP address are never stored.
- `DELETE /signup` (with the token) removes a sign-up and the play data linked to it: the attempts, turns, action rows and tester row of every tester that points at the sign-up, and of the tester the sign-up names. Those tester ids are not marked as deleted: the browser keeps its id, and later play under it is stored again, without a link to a sign-up.
- `DELETE /testers/:id` removes a tester's play data, the action rows included. The game's "Delete my play data" button calls it. A deleted tester id is kept only as a SHA-256 hash, so a late upload cannot bring the data back.
- Operator `extra` fields hold only numbers and booleans, and events, context and waves hold only fixed codes, bounded numbers and booleans, so no free text reaches the analytics tables.
