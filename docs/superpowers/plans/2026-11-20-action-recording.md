# Action Recording: the Path of an Attempt — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** At "Detailed", and only under the new consent text, each attempt carries every board action as a timed event with its input kind, plus the interface context; the server stores it for 3 months, publishes anonymous totals, and deletes it on request.

**Architecture:** A pure `ActionLog` (`src/systems/action_log.gd`) is fed by the board through one-line calls and one helper block; it travels in the board's resume state and in the `level_finished` summary. `PlayReport` turns it into the new attempt keys (byte budget, strict shapes) and `PlayTelemetry` sends them only at `detailed` with terms 2. The API gains one table, a monthly totals step and a daily deletion step in the same process, two public files and one export script. The simulation (`GameSession`, `CascadeResolver`) never sees the log.

**Tech Stack:** Godot 4.6 GDScript (static typing, no `class_name`, the project's own test runner); Node 22, Hono, zod 4, pg, vitest + pg-mem (`services/equilibrium-api`); a Cloudflare Worker in TypeScript (`deploy/site`); JSON catalogs in `locale/`.

**Spec:** `docs/superpowers/specs/2026-11-20-action-recording-design.md` (becomes 15.28 of `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`, extends 15.21). Read CLAUDE.md "Play data", "Languages", "Rewind and stamina", "Portrait layout" and "Conventions" first.

## Global Constraints

- **Order of release (spec 4.3).** The server drops keys it does not know and still answers 200, and the game then forgets the attempt. Tasks 1-3 are the server and are released (deployed by the owner) **before** any game build made from Task 7 or later is published. Tasks 1-3 change nothing an old game build sends or relies on, so they can go out alone. See "Release order and blockers" at the end.
- Every task ends with the whole suite green: `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null` (exit 0; `GODOT=/Applications/Godot.app/Contents/MacOS/Godot`), and for a task that touches them `cd services/equilibrium-api && npm test`, `cd deploy/site && npm test`.
- The simulation stays pure; time stays UI state (15.14). The log is fed by the board and `WavePacer`, never by `GameSession`. No rule of the game reads the log.
- New keys are sent only when `share_play_data == detailed` **and** `play_data_terms >= 2` (`PlayReport.TERMS_VERSION`). "Level counts only" and "Results only" send exactly what they send today.
- No identifier beyond the tester id; no window size in pixels, no user agent detail, no free text, no time finer than 0.5 s. Not sent: colour-blind mode, high contrast, mistake kinds, key bindings, haptics.
- Limits, verbatim: 2,000 events per log; 40,000 bytes of serialised events per attempt; an attempt with `events` whose body is over 30,000 bytes goes in a batch of its own; keepalive limit 60,000 bytes; `PlayReport.MAX_TURNS` 20; time step 0.5 s; retention 3 months; groups of fewer than 5 testers are never shown alone; publishing may cost at most 3% of the server's running cost (no new service, no new database).
- Every player text goes through `I18n` in all seven languages (en + nl, he, ru, pl, rm, uk) in the same commit: `i18n_extract.gd` 0 / 0 / 0, `i18n_pseudo.gd` exit 0 (also `-- --rtl`, `-- --size 960x540`, `-- --size 390x664`). Translations are drafts (`"_status": "draft ..."` stays).
- No test sends anything: `PlayTelemetry.Platform` recorder and `PlayTelemetry.web_override`, as today. Off the web nothing is sent; the log is still kept in memory.
- Conventions: `const Name := preload(...)`, static typing including loop variables, a `##` header on every script kept up to date, `.uid` files committed, never edit `addons/`.
- **Merge with the Dark Stage branch.** That session changes how `game_board.gd` draws (flash / pop calls, one added line in `rewind()`, `_draw_frame`, `_build_ui`). This plan touches the board only with one-line calls and one helper block at the end of the file (Task 6). Never put a hook next to a `flash(` or `pop(` call, never edit `_build_ui`, `_draw_frame` or any `_draw*` function. Expected conflicts: `rewind()` (both sides add one line; keep both) and possibly `place_operator_at` near `view.pop()`.
- Two facts are not supplied (spec 7.5, 7.7). They appear only as the literal placeholders `[[DATA HOLDER: name]]`, `[[DATA HOLDER: contact address]]` and `[[DATA LOCATION]]`. Never invent them.

## Review Focus

1. **A log that arrives broken in the resume state** (a hand-edited or older params Dictionary, an event with a String where a number belongs): the board must load the level with an empty log, never fail → Task 4 `test_restore_reads_defensively`, Task 6 `test_resume_with_a_broken_log`.
2. **A very long visit** (2,000+ events, or a `t` beyond a day): play continues, nothing grows, the attempt still sends under 40,000 bytes and says what was dropped → Task 4 `test_stops_at_max_events`, Task 7 `test_worst_case_fits_the_budget`.
3. **A player who goes down from Detailed, or says "No" to the age question, with attempts still queued:** no queued attempt keeps `events`, `context`, `waves` or `first_win` → Task 7 `test_downgrade_strips_actions`, Task 8 `test_age_no_moves_to_counts_and_empties_the_queue`.
4. **An old Detailed player who chose "Keep what I share now":** never sends a new key, is not asked again, and the title does not reopen the card on every visit → Task 8 `test_keep_is_not_asked_again`, Task 7 `test_terms_1_sends_exactly_the_old_keys`.
5. **A tester alone in a group** (one Romansh player on a phone in a month): never a row of their own in the totals or the export → Task 3 `folds a group of fewer than 5 testers`, Task 2 `leaves out groups under 5 testers`.

---

## File map

| File | Responsibility | Task |
|---|---|---|
| `services/equilibrium-api/src/schemas.js` | the new attempt keys, strict | 1 |
| `services/equilibrium-api/migrations/004_attempt_actions.sql` | `attempt_actions`, `attempts.first_win` | 1 |
| `services/equilibrium-api/src/app.js` | store, delete (tester, sign-up), public routes | 1, 3 |
| `services/equilibrium-api/src/measures.js` (new) | pure: one attempt's counters; grouped measure rows | 2 |
| `services/equilibrium-api/scripts/measures.mjs` (new) | the CSV export | 2 |
| `services/equilibrium-api/migrations/005_public_totals.sql`, `src/retention.js` (new), `src/server.js` | totals, deletion, the daily timer | 3 |
| `deploy/site/src/site.ts` | cache `/api/public/*` at the edge | 3 |
| `src/systems/action_log.gd` (new) | the log, its tables, restore | 4 |
| `src/grid/grid_manager.gd`, `src/systems/game_session.gd` | reason codes for refused edits | 5 |
| `src/main/game_board.gd`, `src/main/wave_pacer.gd`, `src/autoload/game_events.gd` | hooks, resume, summary, `level_left` | 6 |
| `src/systems/play_report.gd`, `src/systems/play_telemetry.gd` | what is sent, and how | 7 |
| `src/autoload/settings_manager.gd` | terms, age, the rules | 8 |
| `src/ui/play_data_consent.gd`, `src/menus/title_screen.gd`, `src/ui/accessibility_settings.gd`, `locale/*.json` | the questions and texts | 9 |
| `docs/landing/index.html`, `deploy/site/test/` | the Privacy text | 10 |
| `CLAUDE.md`, the main spec, the API README | docs | 11 |

---

### Task 1: API — the new attempt keys, stored and deleted

**Files:**
- Modify: `services/equilibrium-api/src/schemas.js` (after `turn`, lines 99-125)
- Create: `services/equilibrium-api/migrations/004_attempt_actions.sql`
- Modify: `services/equilibrium-api/src/app.js:217-227` (`DELETE /signup`), `:249-273` (`DELETE /testers/:tester_id`), `:277-350` (`POST /events/attempt`)
- Modify: `services/equilibrium-api/README.md` (Routes, Tables, Privacy)
- Test: `services/equilibrium-api/test/api.test.js`

**Interfaces:**
- Produces (exports of `schemas.js`, used by Tasks 2 and 3): `EVENT_KINDS`, `VIAS = ["touch","mouse","key"]`, `WHYS`, `REWIND_WHYS`, `ONS`, `LANGS = ["en","nl","he","ru","pl","rm","uk"]`, `FORMS = ["portrait","landscape"]`, `MAX_EVENTS = 2000`, `MAX_EVENTS_BYTES = 40000`.
- Produces (`app.js`): `export async function deleteTesterData(client, testerId)` — deletes `attempt_actions`, `attempt_turns`, `attempts` and the `testers` row of one id, explicitly, in that order, inside the caller's transaction.
- The game's contract (Task 7 sends exactly this). Every key on the attempt is optional:
  - `events`: array, at most 2,000, serialised at most 40,000 bytes (`Buffer.byteLength(JSON.stringify(events))`). Each event is one of a `z.discriminatedUnion("k", [...])` of `.strict()` objects. Common keys: `k`, `t` (number 0 to 86400, a multiple of 0.5), `w` (int 0 to 20, 1-based; 0 = unknown), `via` (optional, `VIAS`). Per kind:

    | `k` | extra keys (all required unless marked) |
    |---|---|
    | `plan`, `restart` | none |
    | `select` | `op` |
    | `pick` | `cell` |
    | `clear` | `how`: `tray` / `back` / `secondary` |
    | `place` | `op`, `cell`, `dir` (int 0-3) |
    | `move` | `op`, `from`, `cell` |
    | `rotate` | `cell`, `dir` |
    | `remove` | `cell`, `how` (optional): `button` / `key` / `secondary` / `hold` |
    | `refuse` | `what`: `place` / `move` / `rotate` / `remove` / `select`; `why` (`WHYS`); `on` (optional, `ONS`); `cell` (optional) |
    | `press` | `on` (`ONS`), `cell`, `how`: `tap` / `hold` |
    | `pulse` | `auto` (bool) |
    | `skip` | `step`, `steps` (int 0 to 100000) |
    | `hint` | `tier` (int 0 to 5) |
    | `hint_close` | `by`: `player` / `auto` |
    | `rewind` | `to` (int 1 to 20) |
    | `rewind_refuse` | `why` (`REWIND_WHYS`) |
    | `tut_open` | `again` (bool) |
    | `tut_step` | `step` (int 0 to 100) |
    | `tut_close` | `skipped` (bool) |
    | `marks` | `on` (bool) |
    | `lang` | `code` (`LANGS`) |
    | `flip` | `form` (`FORMS`) |
    | `leave` | `to`: `settings` / `menu` |

    `op` is `adder` / `subtractor` / `multiplier` / `divider`; `cell` and `from` are the existing `cell` tuple.
    `WHYS = ["locked","dialog","outside","occupied","blocked","no_stock","unavailable","nothing_selected","no_operator","other"]`, `REWIND_WHYS = ["not_planning","first_wave","no_stamina","other"]`, `ONS = ["empty","emitter","observer","barrier","operator","outside"]`.
  - `dropped`: `z.partialRecord(z.enum(EVENT_KINDS), int(1, 100000))` (zod 4's `z.record` with an enum key demands every key).
  - `context`: `.strict()` `{lang (LANGS), form (FORMS), compact (bool), font_scale (number 0.5 to 3), touch_only (bool), reduced_motion (bool), timer: standard / long / very_long / off, tutorial: opened / none}`.
  - `waves`: at most 20 of `.strict()` `{wave: int(1, 1000), plan: seconds, replay: seconds, auto: bool}`.
  - `first_win`: bool.
- Storage: with `detail: "detailed"`, an attempt that has any of `events`, `context`, `waves`, `dropped` gets one `attempt_actions` row; `attempts.first_win` is `a.first_win === true && a.outcome === "win"` when the key was sent, else NULL. With `detail: "anonymous"` all five keys are dropped, as `turns` is.
- `DELETE /signup` (owner, 7.4): also calls `deleteTesterData` for every tester with `signup_id = found.id` and for `signups.tester_id`, in the same transaction. It does **not** write `deleted_testers`: the browser keeps its tester id, and later play under it is stored again, unlinked.

- [ ] **Step 1: Write the failing tests** in `test/api.test.js`, in the existing `describe` blocks, with the file's own helpers (the `post` / attempt-factory pattern at the top of the file):

```js
// describe("POST /events/attempt")
it("stores events, context, waves, dropped and first_win of a detailed attempt", ...)
//   one attempt, outcome "win", first_win true, events [plan, select, place, pulse], context, waves [1 wave]
//   -> 200 {accepted: 1}; attempt_actions has 1 row whose events has 4 items and context.lang === "nl";
//      attempts.first_win === true
it("drops the action keys of an anonymous report", ...)          // 200; attempt_actions empty; first_win null
it("still takes an attempt without any of the new keys", ...)    // an old build: 200, no attempt_actions row
it("refuses an unknown event code, an unknown key inside an event and a text where an enum belongs", ...)
//   each -> 400: {k:"dance"}; {k:"plan", t:0, w:1, note:"hi"}; {k:"refuse", what:"place", why:"because I said so"}
it("refuses a t that is not a half second, more than 2000 events, and events over 40000 bytes", ...)  // 400 each
it("stores first_win false when the outcome is not win", ...)
// describe("DELETE /testers/:tester_id")
it("leaves no attempt_actions row behind", ...)                  // count(*) of all four tables for that tester === 0
// describe("DELETE /signup")
it("also deletes the play data of the tester linked to that sign-up", ...)
//   sign up, link tester T, send a detailed attempt with events; DELETE /signup -> 204;
//   attempts, attempt_turns, attempt_actions, testers have no row of T; deleted_testers is empty;
//   a later batch for T -> 200 {accepted: 1} and testers.signup_id is null
```

- [ ] **Step 2: Run to see them fail** — `cd services/equilibrium-api && npm test`. Expected: the new tests fail (no table `attempt_actions`; unknown keys are dropped, so the 400 cases answer 200).

- [ ] **Step 3: Migration.** `004_attempt_actions.sql`, idempotent like 001: `attempt_actions (attempt_id uuid PRIMARY KEY REFERENCES attempts(id) ON DELETE CASCADE, events jsonb NOT NULL, context jsonb, waves jsonb, dropped jsonb)` and `ALTER TABLE attempts ADD COLUMN IF NOT EXISTS first_win boolean`.

- [ ] **Step 4: Schemas and routes** as in Interfaces. In `POST /events/attempt` the rows go in with one more `insertRows` call (eight statements per batch; correct the comment at `app.js:288-290`). `DELETE /testers/:tester_id` keeps its claim-and-lock lines and its `deleted_testers` insert and calls `deleteTesterData` for the rest.

- [ ] **Step 5: README.** Routes (the new keys, one line each), Tables (`attempt_actions`, `attempts.first_win`), Privacy (`DELETE /signup` deletes the linked play data).

- [ ] **Step 6: Run and pass** — `npm test`. Expected: all pass, including every test that existed.

- [ ] **Step 7: Commit** — `git add services/equilibrium-api && git commit -m "API: action events, context and waves on a detailed attempt (spec 15.28)"`

---

### Task 2: API — the measures and the export script

**Files:**
- Create: `services/equilibrium-api/src/measures.js`, `services/equilibrium-api/scripts/measures.mjs`, `services/equilibrium-api/test/measures.test.js`
- Modify: `services/equilibrium-api/package.json` (`"measures": "node scripts/measures.mjs"`), `README.md` ("Pull the analytics": a "The measures" part)

**Interfaces:**
- Consumes: Task 1's `EVENT_KINDS`, `WHYS`, `ONS`, `attempt_actions`.
- Produces (`measures.js`, pure except `measureRows`):
  - `export const EDITS = ["place", "move", "rotate", "remove"]`
  - `export function countersOf(attempt)` — `attempt` is `{outcome, turns_played, first_win, events}` (events may be missing); returns
    `{attempts: 1, wins, waves_played, pulses, skips, ev: {<k>: n}, refuse_why: {<why>: n}, on: {<on>: n}, first_place_sum, first_place_n, hints_idle, hints_idle_closed, place_remove}`:
    - `first_place_sum` / `first_place_n` (measure 1): for each `plan` event that has a `place` before the next `plan`, `rewind` or `restart`, the seconds from that `plan` to its first `place`.
    - `refuse_why` (measure 2): `refuse` events by `why`.
    - `hints_idle` (measure 3): `hint` events with no event of `EDITS` before the next `pulse` (or the end of the list); `hints_idle_closed`: those followed, before that `pulse`, by `hint_close` with `by: "player"`.
    - `on` (measure 4): `press` and `refuse` events together, by `on` (a `refuse` without `on` is not counted).
    - `skips` (measure 5): `skip` events. `pulses`: `pulse` events (measure 6 sums them).
    - `place_remove`: `remove` events at a cell where a `place` (or a `move` to it) happened since the last `plan`.
  - `export function viaOf(events)` — the attempt's input kind: the `via` most events carry (ties in the order touch, mouse, key), `"unknown"` when none carries one.
  - `export function addCounters(into, counters)` — sums two counter objects key by key (nested objects too); returns `into`.
  - `export async function measureRows(pool, { minTesters = 5 } = {})` — one row per `(build, lang, via, form)` over every attempt that has an `attempt_actions` row: `{build, lang, via, form, testers, attempts, first_place_avg, refuses_per_wave, <refuse_why columns>, hints_idle, hints_idle_closed, <on columns>, skips_per_attempt, pulses_to_first_win_avg, place_remove}`. `pulses_to_first_win_avg` (measure 6): per tester and level, the `pulses` of that tester's attempts at that level up to and including the first with `first_win` true, averaged over the testers that have one. Rows with fewer than `minTesters` distinct testers are left out, not merged.
  - `export function toCsv(rows, columns)` — RFC 4180 text, header first.
- `scripts/measures.mjs`: `DATABASE_URL=... node scripts/measures.mjs > measures.csv` (reads the database directly; no admin route, no HTTP). Exit 2 without `DATABASE_URL`.

- [ ] **Step 1: Write the failing tests** (`test/measures.test.js`; the database ones use `test/db.js` as `report.test.js` does):

```js
it("measure 1: seconds from plan to the first place, per plan", ...)
//   [plan t0, select t2, place t4.5, place t6, pulse, plan t20, pulse] -> first_place_sum 4.5, first_place_n 1
it("measure 1 starts again after a rewind and a restart", ...)
it("measures 2 and 4: refuse by why; press and refuse together by on", ...)
it("measure 3: a hint with no edit before the next pulse, split by who closed it", ...)
it("counts skips, pulses and place-then-remove within one wave", ...)
it("viaOf: the most used kind, ties touch > mouse > key, unknown when none", ...)
it("countersOf an attempt without events gives zeros and attempts 1", ...)
it("measure 6: pulses up to and including the first win, over earlier attempts of that tester and level", ...)
it("leaves out groups under 5 testers", ...)   // 5 testers nl/touch/portrait + 1 tester rm/touch/portrait -> one row
it("toCsv quotes commas and quotes", ...)
```

- [ ] **Step 2: Run to see them fail** — `npm test -- measures`. Expected: FAIL, `src/measures.js` not found.
- [ ] **Step 3: Implement** as in Interfaces. `measureRows` reads the rows with two queries and does the grouping in Node (pg-mem has little jsonb support).
- [ ] **Step 4: Run and pass** — `npm test`. Expected: all pass.
- [ ] **Step 5: Commit** — `git commit -m "API: the six measures and their CSV export (spec 15.28, section 6)"` (add the new files).

---

### Task 3: API — retention: monthly totals, deletion after 3 months, the public files

**Files:**
- Create: `services/equilibrium-api/migrations/005_public_totals.sql`, `services/equilibrium-api/src/retention.js`, `services/equilibrium-api/test/retention.test.js`
- Modify: `services/equilibrium-api/src/app.js` (two routes before the admin block at `:372`), `src/server.js:31-34` (the timer), `README.md` (Routes, Tables, "Retention and the public totals", Privacy)
- Modify: `deploy/site/src/site.ts:211-262` (`proxyApi`), `deploy/site/test/worker.test.ts`, `deploy/site/README.md`

**Interfaces:**
- Consumes: `countersOf`, `viaOf`, `addCounters`, `toCsv` (Task 2); `deleteTesterData` is not used here (rows are deleted by age, not by tester).
- Produces (`retention.js`):
  - `export const RETENTION_MONTHS = 3`, `export const MIN_GROUP = 5`, `export const TOTALS_COLUMNS` — `[[name, description], ...]`: `month`, `level`, `build`, `lang`, `via`, `form`, then every counter of `countersOf` flattened (`ev_<k>` for each of `EVENT_KINDS`, `refuse_<why>`, `on_<on>`, the rest by name) and `first_wins`, `pulses_to_first_win`.
  - `export function cutoff(now)` — `now` minus 3 calendar months, UTC.
  - `export async function runRetention(pool, now = new Date())` → `{months_summed: [..], unsummed, attempts_deleted, testers_deleted}`. In one transaction per step:
    1. **Totals first.** For every calendar month `M` (UTC month of `attempts.created_at`) that has attempts, is not in `totals_months`, and whose first day is at or before `cutoff(now)`: read all its attempts (with `attempt_actions`), compute one counter object per attempt, key it by `(M, level, build, lang, via, form)` (`lang`, `form` from `context`, `via` from `viaOf`; each `"unknown"` when the attempt has no actions row), fold, insert, and record `M` in `totals_months`.
    2. **Then deletion.** Delete `attempt_actions`, `attempt_turns`, `attempts` (explicitly, in that order) of every attempt with `created_at < cutoff(now)` whose month is in `totals_months`; then every `testers` row with no attempts and `last_seen < cutoff(now)` (first `UPDATE signups SET tester_id = NULL` for them).
  - **Folding** (spec 4.6): while a key has fewer than 5 distinct `tester_id`s among that month's attempts, its attempts move to a wider key: first `lang` becomes `"other"`, then `via`, then `form` (recount after each step). Attempts whose key still has fewer than 5 testers after all three are added to no row and counted in `unsummed`. The tester ids are used for this count only and are in no stored row.
  - `export async function totalsRows(pool)` → the `public_totals` rows as flat objects in `TOTALS_COLUMNS` order, sorted by month, level, build, lang, via, form.
- Tables (005, idempotent): `public_totals (month text, level int, build text, lang text, via text, form text, n jsonb NOT NULL, PRIMARY KEY (month, level, build, lang, via, form))`; `totals_months (month text PRIMARY KEY, summed_at timestamptz NOT NULL DEFAULT now())`. A month is summed once, so rows are inserted, never merged.
- Routes (`app.js`, through `edge` like every other route): `GET /public/totals.json` → `{license: "CC0-1.0", columns: {<name>: <description>}, rows: [...]}`; `GET /public/totals.csv` → `toCsv(rows, names)`, `text/csv; charset=utf-8`. Both `Cache-Control: public, max-age=86400`.
- `server.js`: after `migrate`, `runRetention(pool)` once and then every 24 hours (`setInterval(...).unref()`); a failure is logged and never stops the server. No new service (the 3% cost limit).
- Worker (`site.ts`): a `GET` whose upstream path starts with `/public/` is answered from `caches.default` when it is there; on a miss the upstream 200 is stored in it and returned with the upstream `Cache-Control` kept (every other `/api/*` answer stays `no-store`). `handle()` takes the `ExecutionContext` from `worker.ts` for `waitUntil`.

- [ ] **Step 1: Write the failing tests** (`test/retention.test.js`, pg-mem, a fixed `now = new Date("2027-06-10T00:00:00Z")`; rows are inserted directly with chosen `created_at`):

```js
it("cutoff is three calendar months back, in UTC", ...)            // 2027-06-10 -> 2027-03-10
it("sums a month only once its first day is three months old", ...)// attempts in 2027-02 and 2027-03: only 2027-02 is summed
it("deletes attempts older than three months with their turns and actions, and no younger one", ...)
it("never deletes an attempt whose month was not summed", ...)
it("deletes a tester with no attempts left and not seen for three months, and keeps one seen since", ...)
it("folds a group of fewer than 5 testers: language, then input kind, then form", ...)
//   5 testers nl/touch/portrait and 1 tester rm/touch/portrait on level 3 ->
//   rows (nl, touch, portrait) and... the rm tester's key has 1 tester -> lang "other": still 1 -> via "other":
//   still 1 -> form "other": still 1 -> unsummed 1; and a second case where folding lang reaches 5
it("a row holds no tester id, no attempt id and no time finer than the month", ...)  // keys of every stored row
it("running it twice changes nothing", ...)
it("an attempt deleted by its tester before the month is summed is in no total", ...)
// in api.test.js:
it("GET /public/totals.json and .csv give the rows, CC0, with a day of cache", ...)
```

In `deploy/site/test/worker.test.ts`: `GET /api/public/totals.csv` is fetched upstream once for two requests and keeps `public, max-age=86400`; `GET /api/health` still answers `no-store`.

- [ ] **Step 2: Run to see them fail** — `npm test -- retention` (FAIL: no `src/retention.js`), `cd deploy/site && npm test` (FAIL: two upstream fetches).
- [ ] **Step 3: Implement** as in Interfaces. Month and cutoff arithmetic in Node, not SQL (pg-mem has no `AT TIME ZONE`, as `app.js:352-354` notes).
- [ ] **Step 4: README** (both). API README: the job, the fold rule, the two files, that "Delete my play data" cannot take out what a summed month already holds, and that play data under a number lives 3 months.
- [ ] **Step 5: Run and pass** — `npm test` in both folders. Expected: all pass.
- [ ] **Step 6: Commit** — `git commit -m "API: 3 months of retention, public totals in groups of five (spec 15.28)"` (add the new files).

**Release gate A.** After this task the owner deploys the API and the Worker (a human step). Nothing below may reach a public game build before that.

---

### Task 4: The pure `ActionLog`

**Files:**
- Create: `src/systems/action_log.gd` (+ `.uid`)
- Test: `tests/unit/test_action_log.gd` (+ `.uid`)

**Interfaces:**
- Produces (`const ActionLog := preload("res://src/systems/action_log.gd")`, `extends RefCounted`, no scene tree, no autoload, no clock of its own):
  - `const MAX_EVENTS: int = 2000`, `const TIME_STEP: float = 0.5`, `const MAX_SECONDS: float = 86400.0`, `const VERSION: int = 1`
  - `const KINDS: Array[String]` — the 24 codes of spec 4.1 in the table's order: `plan, select, pick, clear, place, move, rotate, remove, refuse, press, pulse, skip, hint, hint_close, rewind, rewind_refuse, restart, tut_open, tut_step, tut_close, marks, lang, flip, leave`
  - `const KEEP_KINDS: Array[String] = ["plan", "pulse", "rewind", "restart"]` (never dropped for the byte budget)
  - `const VIAS`, `WHYS`, `REWIND_WHYS`, `ONS`, `FORMS`, `WHATS`, `CLEAR_HOWS`, `REMOVE_HOWS`, `PRESS_HOWS`, `CLOSE_BYS`, `LEAVE_TOS`: `Array[String]`, the same values as Task 1's schema.
  - `const SHAPES: Dictionary` — per kind, its extra keys and each key's check (the table of Task 1), the one table `clean_event()` reads.
  - `var via: String = ""`, `var language: String = ""`, `var form: String = ""` (what the log last knew; carried in `to_data()`)
  - `func advance(delta: float) -> void` (the clock; stops at `MAX_SECONDS`), `func now() -> float` (snapped down to `TIME_STEP`)
  - `func add(kind: String, wave: int, extra: Dictionary = {}) -> bool` — appends `{"k", "t": now(), "w": wave, "via" (left out when `via` is ""), ...extra}`. False and nothing appended for an unknown kind or an event `clean_event()` refuses. At `MAX_EVENTS` nothing is appended and the kind is counted in `overflow()`.
  - `func events() -> Array[Dictionary]` (a deep copy), `func size() -> int`, `func overflow() -> Dictionary` (`{kind: count}`)
  - `func tutorial_opened() -> bool` (a `tut_open` exists), `func tutorial_open() -> bool` (the last `tut_open` has no `tut_close` after it), `func has_player_action() -> bool` (any event that is not `plan`, `lang`, `flip` or `leave`)
  - `func to_data() -> Dictionary` — `{"v": 1, "clock": float, "events": [...], "overflow": {...}, "via", "language", "form"}`
  - `static func restore(data: Variant) -> RefCounted` — always a log; anything unreadable gives an empty one, a bad event is skipped, the clock is never negative or not finite (like `WaveClock.restore()`).
  - `static func clean_event(value: Variant) -> Dictionary` — the event with exactly its allowed keys and types (ints as `int`, cells as `[int, int]`), or `{}`.
  - `static func cell(pos: Vector2i) -> Array` → `[x, y]`
  - `static func via_of(event: InputEvent) -> String` — `"touch"` for `InputEventScreenTouch` / `InputEventScreenDrag`; `"mouse"` for an `InputEventMouseButton` whose device is not `InputEvent.DEVICE_ID_EMULATION`; `"key"` for a pressed `InputEventKey` or `InputEventJoypadButton`; `""` for everything else (mouse motion, joypad motion, releases, emulated mouse).

- [ ] **Step 1: Write the failing tests** (`extends "res://tests/test_base.gd"`):

```gdscript
func test_time_is_in_half_second_steps() -> void:
	var log: ActionLog = ActionLog.new()
	log.advance(0.49)
	log.add("plan", 1)
	log.advance(0.02)
	log.add("select", 1, {"op": "adder"})
	log.advance(1.3)
	log.add("pulse", 1, {"auto": false})
	assert_eq(log.events().map(func(e: Dictionary) -> float: return e["t"]), [0.0, 0.5, 1.5])

func test_event_shape_and_via() -> void:
	# via "" leaves the key out; via "touch" stamps it; the event has k, t, w and its extras only
func test_unknown_kind_and_bad_extras_are_refused() -> void:
	# add("dance", 1) false; add("refuse", 1, {"what": "place", "why": "a sentence"}) false;
	# add("place", 1, {"op": "adder", "cell": [1, 2], "dir": 7}) false; size() stays 0
func test_stops_at_max_events() -> void:
	# 2,005 adds of "press": size() == 2000, overflow() == {"press": 5}, add() returned false 5 times
func test_clock_stops_at_a_day() -> void:
func test_rewind_and_restart_keep_what_came_before() -> void:
	# place, pulse, rewind {to: 1}, plan, restart, plan: all six are still there, in order
func test_tutorial_and_player_action_questions() -> void:
func test_to_data_and_restore_round_trip() -> void:
	# events, clock, via, language, form and overflow survive; restore(to_data()).to_data() == to_data()
func test_restore_reads_defensively() -> void:
	# restore(null), restore("x"), restore({"events": "no"}), {"clock": -5}, {"clock": NAN},
	# {"events": [{"k": "plan", "t": "soon"}, 7, {"k": "plan", "t": 1.0, "w": 1}]} -> a log; only the good event kept
func test_every_kind_has_a_shape_and_tables_match_the_spec() -> void:
	# KINDS.size() == 24, SHAPES has each; WHYS, ONS and the others equal the literal lists of Task 1
func test_via_of() -> void:
	# a touch, a drag, a real mouse button, an emulated one (""), a key press, a key release (""), mouse motion ("")
```

- [ ] **Step 2: Run to see them fail** — `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_action_log 2>/dev/null`. Expected: FAIL, the script does not exist.
- [ ] **Step 3: Implement** `action_log.gd` as in Interfaces, with a `##` header (usage, the event table, the limits, "the simulation never sees it").
- [ ] **Step 4: Run and pass** — the same command, then the full unit suite. Expected: exit 0.
- [ ] **Step 5: Commit** — `git add src/systems/action_log.gd* tests/unit/test_action_log.gd* && git commit -m "ActionLog: the timed list of board actions (spec 15.28)"`

---

### Task 5: Reason codes for refused edits

**Files:**
- Modify: `src/grid/grid_manager.gd:193-209` (next to `placement_problem`), `src/systems/game_session.gd:165-168`
- Test: `tests/unit/test_grid_manager.gd`, `tests/unit/test_session.gd`, `tests/unit/test_action_log.gd`

**Interfaces:**
- Produces (`GridManager`; codes are `StringName`, no text, nothing about the log):
  - `const CODE_NONE: StringName = &""`, `CODE_OUTSIDE = &"outside"`, `CODE_OCCUPIED = &"occupied"`, `CODE_BLOCKED = &"blocked"` (a Barrier, an Emitter or an Observer), `CODE_NO_STOCK = &"no_stock"`, `CODE_OTHER = &"other"`
  - `func placement_code(op_type: int, pos: Vector2i) -> StringName` — the same rules in the same order as `placement_problem()`; an unknown operator type is `CODE_OTHER`.
  - `func move_code(from: Vector2i, to: Vector2i) -> StringName` — `&"no_operator"` when `from` holds none, else `placement_code` of `to` without the stock rule.
- Produces (`GameSession`): `const CODE_LOCKED: StringName = &"locked"`; `func placement_code(op_type: int, pos: Vector2i) -> StringName` and `func move_code(from: Vector2i, to: Vector2i) -> StringName` — `CODE_LOCKED` outside the plan phase, else the grid's answer.
- The whole `why` list and where each is decided (Task 6 writes them): `locked` (not planning: a replay, the end, the resolved phase), `dialog` (a tutorial or panel is open), `outside`, `occupied`, `blocked`, `no_stock`, `unavailable` (the level has none of that operator: `arm_operator`, `game_board.gd:1018-1020`), `nothing_selected` (`_rotate_target` / `_remove_target` with no target, `game_board.gd:2577-2600`), `no_operator` (rotate, remove or move at a cell without one), `other`.

- [ ] **Step 1: Write the failing tests**

```gdscript
# test_grid_manager.gd
func test_placement_code_agrees_with_placement_problem() -> void:
	# on a grid with a wall, a source, a collector, one placed operator and stock 1 of ADDER (now used):
	# for every cell and every op type: (placement_code == &"") == (placement_problem == "")
	# and: outside -> &"outside"; the operator's cell -> &"occupied"; wall, source, collector -> &"blocked";
	# a free cell with no stock -> &"no_stock"; op type 99 -> &"other"
func test_move_code() -> void:
	# from an empty cell -> &"no_operator"; onto a wall -> &"blocked"; onto a free cell with stock 0 -> &""
# test_session.gd
func test_codes_are_locked_outside_the_plan_phase() -> void:
# test_action_log.gd
func test_every_refusal_code_is_in_the_log_table() -> void:
	# each GridManager.CODE_* (but NONE) and GameSession.CODE_LOCKED is in ActionLog.WHYS
```

- [ ] **Step 2: Run to see them fail** — `... run_tests.gd -- test_grid_manager test_session test_action_log 2>/dev/null`. Expected: FAIL on the missing functions.
- [ ] **Step 3: Implement.** `placement_problem()` keeps its texts and its behaviour.
- [ ] **Step 4: Run and pass** — the full unit suite and `$GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null`. Expected: exit 0 each.
- [ ] **Step 5: Commit** — `git commit -am "Refused edits have a reason code (spec 15.28)"`

---

### Task 6: The board — hooks, input kind, resume state, summary, leaving

**Files:**
- Modify: `src/main/game_board.gd` — one helper block appended at the end of the file (after `_hint_nudge`, line 4568 on) and the one-line calls listed below; the `##` header gains an "ACTION LOG (spec 15.28)" part
- Modify: `src/main/wave_pacer.gd` (one getter next to `summary()`, line 200), `src/autoload/game_events.gd:62-68` (the `level_finished` comment; a new signal)
- Test: `tests/ui/test_board_smoke.gd` (a new part), `tests/ui/test_rewind_smoke.gd`, `tests/ui/test_language_smoke.gd`, `tests/ui/test_rotation_smoke.gd`

**Interfaces:**
- Consumes: `ActionLog` (Task 4), `GameSession.placement_code` / `move_code` (Task 5).
- Produces:
  - `WavePacer.is_auto_firing() -> bool` (true only inside the countdown's own `start_pulse()` call).
  - `GameEvents.level_left(summary: Dictionary)` — the player left an unfinished level for the menu and the log holds a player action. The summary is `session.get_summary()` plus the same extras as `level_finished` (below), with `outcome` `"incomplete"`, `attempt_no` = `SaveManager.get_attempts(level) + 1` (nothing is saved or counted), `first_win` false.
  - `GameBoard.get_action_log() -> ActionLog` (tests, the debug console).
  - `level_finished` and `level_left` summaries gain: `"actions"` (`ActionLog.events()`), `"actions_overflow"` (`ActionLog.overflow()`), `"context"` (`{lang, form, compact, font_scale, touch_only, reduced_motion, timer, tutorial}`: `SettingsManager.language`, `UiStyle.portrait_form()`, `UiStyle.is_compact(view)`, `font_scale`, `KeyHints.shared().is_touch_only()`, `reduced_motion`, `auto_pulse_timer`, `"opened"` / `"none"` from `ActionLog.tutorial_opened()`).
  - `get_resume_state()` gains `"action_log"`: `ActionLog.to_data()`.
- **`w` is 1-based** (`_pacer.clock.wave + 1`), like `turns[].wave` and `waves[].wave`; `rewind.to` too.

**The helper block** (new, at the end of `game_board.gd`; nothing else in the file knows `_log`):

```gdscript
var _log: ActionLog = null
var _log_level: int = 0
var _log_left: bool = false          # this board handed its log on (Settings, language, flip) or sent it

func get_action_log() -> ActionLog
func _input(event: InputEvent) -> void                       # only: var kind := ActionLog.via_of(event); if kind != "": _log.via = kind
func _log_wave() -> int                                      # _pacer.clock.wave + 1
func _log_add(kind: String, extra: Dictionary = {}) -> void  # null-safe; _log.add(kind, _log_wave(), extra)
func _log_on(pos: Vector2i) -> String                        # outside / operator / emitter / observer / barrier / empty
func _log_refuse(what: String, why: StringName, pos: Vector2i = NO_CELL) -> void
                                                             # why "" becomes "other"; adds on + cell when pos != NO_CELL
func _log_edit_block() -> StringName                         # &"dialog" when _dialog_mode != DIALOG_NONE, else &"locked"
func _log_begin(resume: Dictionary, resumed: bool) -> void   # see below
func _log_rewound(target: int) -> void                       # "rewind" {to: target + 1}, then "plan"
func _log_tick(delta: float) -> void                         # _log.advance(delta)
func _log_fill(summary: Dictionary) -> void                  # actions, actions_overflow, context
func _log_leave() -> void                                    # "leave" {to: "menu"}; emits level_left once; see below
func _log_wire() -> void                                     # connects _tutorial.step_changed and _tutorial.closed
func _on_log_tutorial_step(index: int) -> void               # "tut_step" {step: index}
func _on_log_tutorial_closed() -> void                       # "tut_close" {skipped: step_index() < steps - 1}
```

`_log_begin`: a resume that carries `"action_log"` for this level restores it (also when `_restore()` could not continue the playthrough), then appends `lang` `{code}` when the language differs from `_log.language` and `flip` `{form}` when the form differs, and no `plan` when `resumed`. Otherwise, the same board loading the same level again (`_log != null and _log_level == level_number`) appends `hint_close` `{by: "auto"}` if a hint was showing, then `restart`, then `plan`. Otherwise (a new board, or another level on this board: first `_log_leave()` for the old one) it starts a new log and appends `plan`. It always sets `_log.language`, `_log.form`, `_log_level` and `_log_left = false`.

`_log_leave`: does nothing when `_log == null`, `_log_left`, the session is finished or `_ending`. Else appends `leave` `{to: "menu"}`, sets `_log_left`, and emits `level_left` when `_log.has_player_action()`.

**The one-line calls** (line numbers of today's file; put a success line directly before the function's final `return true`, a refusal line directly before its `return false`):

| Where | Call |
|---|---|
| `_ready()` (541), after the UI is built | `_log_wire()` |
| `_exit_tree()` (570), first line | `_log_leave()` |
| `load_level()` (645), right after `_pacer.level_loaded(...)` (697) | `_log_begin(resume, resumed)` |
| `_process()` (4209), first line | `_log_tick(delta)` |
| `get_resume_state()` (1231), before `return state` | `state["action_log"] = _log.to_data()` and `_log_left = true` — put both inside one helper call `_log_hand_over(state)` in the block |
| `_begin_ending()` (3937), after `summary["attempt_record"] = ...` (3964) | `_log_fill(summary)` |
| `arm_operator()` (1009) | top guard: `_log_refuse("select", _log_edit_block())`; disarm branch, only when something was armed: `_log_add("clear", {"how": "tray"})`; stock branch: `_log_refuse("select", &"unavailable" or &"no_stock")`; end: `_log_add("select", {"op": GameTypes.op_type_key(op_type)})` |
| `place_operator_at()` (1049) | guard: `_log_refuse("place", _log_edit_block(), pos)`; refused: `_log_refuse("place", session.placement_code(type, pos), pos)` (taken before the `_reject` line); placed: `_log_add("place", {"op", "cell", "dir": GameTypes.DIRECTIONS.find(facing)})` |
| `rotate_operator_at()` (1081) | split the combined guard into two `if`s; refused: `_log_refuse("rotate", ..., pos)` with `_log_edit_block()` or `&"no_operator"`; turned: `_log_add("rotate", {"cell", "dir"})` |
| `remove_operator_at(pos, how: String = "")` (1098; new optional trailing argument) | refused likewise; removed: `_log_add("remove", {"cell", "how"})` (`how` left out when "") |
| `move_operator_to()` (1122) | refused: `_log_refuse("move", session.move_code(from, to), to)`; moved: `_log_add("move", {"op", "from", "cell"})` |
| `_activate_cell()` (2553) | selecting branch: `_log_add("pick", {"cell"})`; the last branch (nothing armed, no operator): `_log_add("press", {"on": _log_on(pos), "cell", "how": "tap"})` |
| `_rotate_target()` / `_remove_target(how: String = "key")` (2577, 2593) | the two "Select an operator ..." branches: `_log_refuse("rotate" / "remove", &"nothing_selected")`; `_remove_target` passes `how` on; `_on_remove_pressed()` (2702) calls `_remove_target("button")` |
| `_pointer_release()` (2966), the "Drop the operator on an empty cell" branch | `_log_refuse("move", &"outside", NO_CELL)` with `on: "outside"` |
| `_pointer_secondary()` (2987) | `remove_operator_at(cell, "secondary")`; the clearing branch: `_log_add("clear", {"how": "secondary"})` |
| `_long_press()` (3000) | `remove_operator_at(cell, "hold")`; the describing branch: `_log_add("press", {"on", "cell", "how": "hold"})` |
| `handle_back()` (605) | `hide_hint("player")`; the clearing branch: `_log_add("clear", {"how": "back"})` |
| `start_pulse()` (768), after `_pacer.pulse_started()` (795) | `_log_add("pulse", {"auto": _pacer.is_auto_firing()})` |
| `skip_replay(by_player: bool = true)` (819), first line inside `if _replaying:` | `if by_player: _log_add("skip", {"step": _replay_step + 1, "steps": _replay_result.steps.size()})`; `reload_params()` (2721) and `_go_settings()` (2745) call `skip_replay(false)` |
| `_enter_plan()` (3915), last line | `_log_add("plan")` |
| `show_hint()` (1150) | before each of its two `return`s that show a tier (1167, 1187): `_log_add("hint", {"tier": ...})` |
| `hide_hint(by: String = "auto")` (1190), before `return true` | `_log_add("hint_close", {"by": by})`; `_on_hint_hide_pressed()` (4544) calls `hide_hint("player")` |
| `rewind()` (1301) | each refusal exit: `_log_add("rewind_refuse", {"why": ...})` (`String(reason)`; `"other"` for the failed rebuild and the failed spend); after `_pacer.rewound(session)` (1344): `_log_rewound(target)` — **expected merge conflict with the Dark Stage line; keep both** |
| `open_tutorial()` (729), before `return true` | `if not _log.tutorial_open(): _log_add("tut_open", {"again": _log.tutorial_opened()})` as one helper call `_log_tutorial_opened()` in the block |
| `_on_mistakes_toggled()` (4290) | `_log_add("marks", {"on": shown})` |
| `_go_settings()` (2743), before `get_resume_state()` | `_log_add("leave", {"to": "settings"})` |

`_can_edit()` (1975) and every `_draw*`, `_build_ui`, `_layout` function are not touched. `_tutorial.step_changed` fires for the first step on open, so `tut_step` follows `tut_open` by itself; a tutorial reopened by a resume adds neither `tut_open` nor a duplicate `tut_step` (`_on_log_tutorial_step` skips a step equal to the log's last `tut_step` while `tutorial_open()`).

- [ ] **Step 1: Write the failing smoke part.** In `tests/ui/test_board_smoke.gd`, a new part "Action log (spec 15.28)" on level 1 (and level 10 for the rewind), with `SettingsManager.settings_path` on a scratch file as the file already does. It performs each action once through the real input path the file already uses for that action, then reads `board.get_action_log().events()`:

```gdscript
# after a fresh load:                         kinds == ["plan"] (a level with a tutorial: plan, tut_open {again:false}, tut_step {step:0})
# tutorial: next, then skip                   -> tut_step {step:1}, tut_close {skipped:true}; reopened from the hint chip -> tut_open {again:true}
# key 1                                       -> select {op:"adder", via:"key"}
# key 1 again                                 -> clear {how:"tray"}
# tray button by mouse, click a free cell     -> select {via:"mouse"}, place {op, cell, dir, via:"mouse"}
# click a wall with an operator armed         -> refuse {what:"place", why:"blocked", on:"barrier", cell}
# arm an operator whose stock is used up      -> refuse {what:"select", why:"no_stock"}
# touch tap on the placed operator, twice     -> pick {cell, via:"touch"}, rotate {cell, dir}
# drag it to a free cell; drag it off the grid-> move {op, from, cell}; refuse {what:"move", why:"outside", on:"outside"}
# rotate key with nothing selected            -> refuse {what:"rotate", why:"nothing_selected"}
# tap an empty cell, nothing armed; hold it   -> press {on:"empty", how:"tap"}; press {how:"hold"}
# tap a collector cell, nothing armed         -> press {on:"observer"}
# right click the operator; hold another; X   -> remove {how:"secondary"}; {how:"hold"}; {how:"key"}; HUD Remove -> {how:"button"}
# Escape with an operator armed               -> clear {how:"back"}
# Hint, Hint again, Hide                      -> hint {tier:1}, hint {tier:2}, hint_close {by:"player"}
# Hint, then Pulse                            -> hint, hint_close {by:"auto"}, pulse {auto:false}, w == 1 on the pulse
# skip the replay with Confirm                -> skip {step, steps} with w == 1; then plan with w == 2
# mistakes toggle (board started with markers)-> marks {on:false}
# restart                                     -> restart, plan; every earlier event is still there
# every event: t is a multiple of 0.5 and never decreases; ActionLog.clean_event(e) == e
# level_finished's summary has "actions" (equal to the log), "context" with the eight keys, "actions_overflow"
# Menu after an action                        -> level_left once, outcome "incomplete", last event leave {to:"menu"};
#                                                Menu on a fresh level with no action: no level_left
# an auto-pulse fired with pacer.step()       -> pulse {auto:true}
```

In `test_rewind_smoke.gd` (level 10): after pulse, pulse, rewind the log reads `..., pulse, plan, pulse, plan, rewind {to: 2}, plan`, a refused rewind on wave 1 adds `rewind_refuse {why: "first_wave"}`, and nothing before the rewind was cut. In `test_board_smoke.gd`'s "resume after Settings" part: the new board's log equals the old one plus `leave {to: "settings"}`, with the clock where it was; `test_resume_with_a_broken_log`: a resume state whose `"action_log"` is `"nonsense"` loads the level with a log of one `plan`. In `test_language_smoke.gd` (the HUD popup on level 10): the log survives and gains `lang {code: "he"}`. In `test_rotation_smoke.gd` (a flip mid-wave): the log survives and gains `flip {form: "portrait"}`; a flip with the tutorial open adds no second `tut_open`.

- [ ] **Step 2: Run to see them fail** — `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null`. Expected: FAIL, `get_action_log` does not exist.
- [ ] **Step 3: Add `WavePacer.is_auto_firing()` and the `level_left` signal**; update the `level_finished` comment in `game_events.gd`.
- [ ] **Step 4: Add the helper block**, then the one-line calls, table row by table row.
- [ ] **Step 5: Run and pass** — the full unit suite, then `test_board_smoke.gd`, `test_rewind_smoke.gd`, `test_hint_smoke.gd`, `test_language_smoke.gd`, `test_rotation_smoke.gd`, `test_wave_timing_smoke.gd`, `test_touch_hints_smoke.gd`, `test_full_game.gd`. Expected: exit 0 each.
- [ ] **Step 6: Commit** — `git commit -am "Board: every action goes into the ActionLog; it survives Settings, a language change and a flip (spec 15.28)"`

---

### Task 7: `PlayReport` and `PlayTelemetry`

**Files:**
- Modify: `src/systems/play_report.gd` (header 27-53; constants 64-73; `attempt()` 107-137; `envelope()` 231-248)
- Modify: `src/systems/play_telemetry.gd` (header; `_ready()` 190-203; `record()` 231-246; `send_queued()` 261-289; `_on_setting_changed()` 499-527)
- Test: `tests/unit/test_play_report.gd` (`test_caps_turns_losses_and_layout`, line 102, expects 20 now), `tests/unit/test_play_telemetry.gd`

**Interfaces:**
- Consumes: the summary keys of Task 6 (`actions`, `actions_overflow`, `context`, `timing.waves`, `first_win`); `ActionLog.clean_event`, `KEEP_KINDS`; `SettingsManager.play_data_terms` (Task 8 adds it; until then `settings.get(&"play_data_terms")` is null and reads as 1).
- Produces (`PlayReport`):
  - `const TERMS_VERSION: int = 2`, `const MAX_TURNS: int = 20`, `const EVENTS_MAX_BYTES: int = 40_000`, `const SOLO_BODY_BYTES: int = 30_000`, `const ACTION_KEYS: Array[String] = ["events", "dropped", "context", "waves", "first_win"]`
  - `static func attempt(summary: Dictionary, detail: StringName, client_id: String, finished_at: String, terms: int = 1) -> Dictionary` — the five keys only when `detail == DETAIL_DETAILED and terms >= TERMS_VERSION`; `dropped` only when not empty; `events` only when not empty.
  - `static func fit_events(events: Variant, overflow: Variant = {}, max_bytes: int = EVENTS_MAX_BYTES) -> Dictionary` → `{"events": Array[Dictionary], "dropped": Dictionary}`: every event through `ActionLog.clean_event()` (a refused one is dropped and counted under its `k` when that is a known kind); then, while `JSON.stringify(events).to_utf8_buffer().size() > max_bytes`, the oldest event whose kind is not in `KEEP_KINDS` goes and is counted; `overflow` is added to the counts.
  - `static func context(value: Variant) -> Dictionary` — exactly the eight keys with their types, or `{}` when any is missing or of the wrong type (then the key is not sent).
  - `static func waves(timing: Variant) -> Array[Dictionary]` — from `timing["waves"]`, at most `MAX_TURNS`, each `{wave, plan, replay, auto}` with seconds through `_seconds()`.
  - `static func strip_detail(item: Dictionary) -> void` — erases `turns` and every key of `ACTION_KEYS`. `envelope()` uses it for a batch that is not detailed.
- Produces (`PlayTelemetry`):
  - `func terms() -> int` — the player's `play_data_terms` (1 when the setting is missing).
  - `record(summary)` passes `terms()`.
  - `func record_left(summary: Dictionary) -> bool` — connected to `GameEvents.level_left`: queues the attempt only on the web, at `detailed`, with `terms() >= PlayReport.TERMS_VERSION`; never sends a count; false otherwise.
  - `send_queued()`: an entry whose attempt has `events` and whose own envelope is over `PlayReport.SOLO_BODY_BYTES` goes alone: it is taken only into an empty batch, which it then closes, and it is passed over by a batch that already holds something.
  - `_on_setting_changed()`: going down to `anonymous` strips each queued attempt with `PlayReport.strip_detail()`.

- [ ] **Step 1: Write the failing tests**

```gdscript
# test_play_report.gd — a helper _summary_with_actions() builds a summary with 6 events, a context and timing.waves
func test_new_keys_only_at_detailed_with_terms_2() -> void:
	# detailed + 2: has events, context, waves, first_win; detailed + 1, anonymous + 2: has none of ACTION_KEYS
func test_terms_1_sends_exactly_the_old_keys() -> void:
	# attempt(summary, DETAILED, id, at) and attempt(summary, DETAILED, id, at, 1) have the same keys as before this change
func test_events_are_cleaned_and_bad_ones_counted() -> void:
	# an event with an extra key "note" loses nothing but is refused whole -> dropped {"place": 1}
func test_worst_case_fits_the_budget() -> void:
	# 2,000 "refuse" events with every key at its longest, 20 "pulse" and 20 "plan" among them:
	# JSON.stringify(result["events"]).to_utf8_buffer().size() <= 40_000; every plan and pulse is still there;
	# the events dropped are the oldest; dropped["refuse"] == 2000 - (refuse events kept)
func test_overflow_is_added_to_dropped() -> void:
func test_context_needs_all_eight_keys() -> void:
func test_waves_from_timing() -> void:
func test_envelope_strips_actions_of_an_anonymous_batch() -> void:
func test_strip_detail() -> void:

# test_play_telemetry.gd — with the recorder platform and web_override = 1, as the file does
func test_an_attempt_with_a_large_log_goes_alone() -> void:
	# queue: small A, large B (events > 30,000 bytes), small C -> first batch [A, C], second [B]; each body <= 60,000 bytes
func test_two_small_logs_share_a_batch() -> void:
func test_downgrade_strips_actions() -> void:
	# detailed terms 2, two queued attempts with events; set anonymous -> no queued attempt has any of ACTION_KEYS or turns
func test_level_left_queues_an_incomplete_attempt_only_at_detailed_terms_2() -> void:
	# at detailed + 2: one queued attempt, outcome "incomplete", with events, and no count request;
	# at detailed + 1, at anonymous, at counts: nothing queued
func test_record_passes_the_terms() -> void:
```

Until Task 8 these tests give the terms through a `play_data_terms` property set on the settings node the test file already builds (`_settings()`, line 73); Task 8 replaces that with the real setter.

- [ ] **Step 2: Run to see them fail** — `... run_tests.gd -- test_play_report test_play_telemetry 2>/dev/null`. Expected: failures on the missing constants and functions, and `MAX_TURNS` 40.
- [ ] **Step 3: Implement** as in Interfaces; update both `##` headers (OUTPUT gains the five keys; "Sharing turned down" names them).
- [ ] **Step 4: Run and pass** — the full unit suite and `tests/ui/test_full_game.gd`. Expected: exit 0.
- [ ] **Step 5: Measure the queue write** (spec 4.2; by hand, on a phone, once a web build exists): fill the queue with 50 worst-case attempts and time `_save_queue()`. Note the result in the commit message. Over one frame (16 ms) it becomes a follow-up (events of queued attempts in a file per attempt), not part of this plan.
- [ ] **Step 6: Commit** — `git commit -am "Play report: events, context, waves and first_win at Detailed with terms 2 (spec 15.28)"`

---

### Task 8: Settings — the terms, the age answer and their rules

**Files:**
- Modify: `src/autoload/settings_manager.gd` (header 35-48; constants 90-92; vars 113-117; setters 227-262; `load_from_disk` 288-290; `_save_settings` 359-364; `_load_play_data` 440-456)
- Modify: `src/ui/play_data_consent.gd:126-130` (`should_ask`), `src/ui/accessibility_settings.gd:2559-2572` (`_on_share_selected` stores the terms)
- Test: `tests/unit/test_autoloads.gd` (or the file that already tests `play_data_asked`; follow where `set_share_play_data` is tested), `tests/unit/test_play_telemetry.gd`

**Interfaces:**
- Produces (`SettingsManager`, all in section `play_data`, written only when set):
  - `var play_data_terms: int = 0` (`SETTING_PLAY_DATA_TERMS`), `func set_play_data_terms(version: int) -> void`. A stored `detailed` with no terms key loads as 1.
  - `var play_data_terms_seen: int = 0` (`SETTING_PLAY_DATA_TERMS_SEEN`), `func set_play_data_terms_seen(version: int) -> void` — the newest terms version a question was answered about.
  - `var play_data_age_ok: int = -1` (`AGE_UNKNOWN = -1`, `AGE_NO = 0`, `AGE_YES = 1`; a bool in the file, absent while unknown; never sent), `func set_play_data_age_ok(ok: bool) -> void`. `false` while the level is `anonymous` or `detailed` calls `set_share_play_data(PlayReport.DETAIL_COUNTS)` (the usual effect: `PlayTelemetry` empties the queue and cuts the link).
  - `set_share_play_data(level)`: `anonymous` and `detailed` are refused with a warning unless `play_data_age_ok == AGE_YES`. A stored `anonymous` / `detailed` with a stored "no" loads as `counts`; with no stored answer it loads as it is (the player is asked at the next title).
  - `load_from_disk()` resets the three to their defaults.
- Produces (`PlayDataConsent`):
  - `const MODE_NONE: StringName = &""`, `MODE_CHOICES = &"choices"`, `MODE_AGE = &"age"`, `MODE_TERMS = &"terms"`
  - `static func mode_to_ask() -> StringName` — off the web `MODE_NONE`; never asked → `MODE_CHOICES`; level `anonymous` or `detailed` with the age unknown → `MODE_AGE`; level `detailed` with `play_data_terms < 2` and `play_data_terms_seen < 2` → `MODE_TERMS`; else `MODE_NONE`.
  - `should_ask()` is unchanged in this task (Task 9 switches it to `mode_to_ask() != MODE_NONE` together with the cards).
- `accessibility_settings._on_share_selected()` calls `set_play_data_terms(PlayReport.TERMS_VERSION)` and `set_play_data_terms_seen(PlayReport.TERMS_VERSION)` **before** `set_share_play_data()`, so the sender sees the terms when the level changes; `PlayDataConsent.answer()` does the same.

- [ ] **Step 1: Write the failing tests** (scratch `settings_path` + `load_from_disk()` first, as CLAUDE.md says):

```gdscript
func test_terms_default_and_legacy_detailed() -> void:
	# a new file: terms 0; a file with share_play_data="detailed" and no terms key: terms 1
func test_terms_and_age_round_trip() -> void:
	# set terms 2, terms_seen 2, age yes; flush; load_from_disk -> the same; the keys are in section play_data
func test_age_unknown_writes_no_key() -> void:
func test_results_and_detailed_need_age_yes() -> void:
	# age unknown: set_share_play_data(&"detailed") warns (expected_errors / warning) and stays off;
	# age yes: it is stored; counts and off never need an answer
func test_age_no_moves_to_counts_and_empties_the_queue() -> void:
	# in test_play_telemetry.gd: detailed + terms 2 with two queued attempts; set_play_data_age_ok(false)
	# -> share_play_data == counts, queued_count() == 0
func test_stored_detailed_with_age_no_loads_as_counts() -> void:
func test_mode_to_ask() -> void:
	# web_override = 1: never asked -> choices; anonymous + age unknown -> age; detailed + age yes + terms 1 -> terms;
	# detailed + age yes + terms 2 -> none; counts -> none; web_override = 0 -> none
func test_keep_is_not_asked_again() -> void:
	# detailed, age yes, terms 1, terms_seen 2 -> mode_to_ask() == MODE_NONE
```

- [ ] **Step 2: Run to see them fail** — the unit suite filtered to the touched files. Expected: failures on the missing members.
- [ ] **Step 3: Implement.** Update every existing test that sets `anonymous` or `detailed` to give the age first (`test_play_telemetry.gd`'s helper at line 87 and the direct calls listed by `grep -n "set_share_play_data" tests`), and replace Task 7's stand-in property with `set_play_data_terms()`.
- [ ] **Step 4: Run and pass** — the full unit suite; `test_menus_smoke.gd`, `test_settings_tabs_smoke.gd`, `test_shell_smoke.gd`, `test_language_smoke.gd`, `test_rotation_smoke.gd` (they answer the card: each sets the age to yes in its setup where it picks Results only or Detailed). Expected: exit 0 each.
- [ ] **Step 5: Commit** — `git commit -am "Settings: the Detailed terms version and the 16-and-over answer (spec 15.28)"`

Between this task and Task 9 the old card cannot store Results only or Detailed (the setter refuses them without an age answer). The suite is green, but no build is made from this commit alone.

---

### Task 9: The questions and the texts, in seven languages

**Files:**
- Modify: `src/ui/play_data_consent.gd` (header; `BODY` 94; `CHOICE_DESCRIPTIONS[2]` 103-107; `should_ask` 126; `_ready` 139-152; `answer` / `cancel` 160-175; `_build` 194-255; `_link_focus` 257)
- Modify: `src/menus/title_screen.gd:206-213, 245-252, 1048` (the card may follow itself: age, then terms)
- Modify: `src/ui/accessibility_settings.gd:263-270` (texts), `:1269-1299` (the Progress page), `:2559-2586`
- Modify: `locale/{nl,he,ru,pl,rm,uk}.json`
- Modify: `screens/shots.gd:362-367` and `tests/i18n_pseudo.gd:428-432` (new states `title_age`, `title_terms`), CLAUDE.md's shot names
- Test: `tests/ui/test_menus_smoke.gd`, `tests/ui/test_settings_tabs_smoke.gd`, `tests/ui/test_rotation_smoke.gd`, `tests/unit/test_i18n.gd`

**Interfaces:**
- Consumes: Task 8's `mode_to_ask()`, setters and constants.
- Produces: `PlayDataConsent.new()` reads `mode_to_ask()` when it is built, or takes `mode` set before it enters the tree; `var mode: StringName`; `answer(choice: StringName)` as today in `MODE_CHOICES`; `func answer_age(ok: bool) -> void`; `func answer_terms(share_new: bool) -> void`; `signal answered(choice)` still fires once per card. `title_screen.show_consent(mode: StringName = &"") -> PlayDataConsent`; after `answered` the title asks `mode_to_ask()` again and opens the next card when there is one.

**Behaviour**
- `MODE_CHOICES`: the three buttons. Pressing "Share results only" or "Share detailed play" while the age is unknown turns the same card into the age question, remembering the choice; "Yes" stores the age and then that choice (with terms 2); "No" stores the age and returns to the three buttons, the two now disabled with the tooltip and `accessibility_description` "For players aged 16 and over", focus on "Level counts only". With a stored "No" the card opens that way.
- `MODE_AGE` (a player already at Results only or Detailed): title "Are you 16 or older?", buttons "Yes" and "No", focus on "No", Escape is "No". "No" moves the player to Level counts only and says so with the existing "Play data: %s." announcement.
- `MODE_TERMS`: title text 15, text 4 as the body, buttons "Share everything, with the new data" (terms 2, terms_seen 2) and "Keep what I share now" (terms stay 1, terms_seen 2; focus here; Escape chooses it).
- Order on the title: age first, then terms.
- Settings, Progress: choosing Results only or Detailed while the age is unknown opens a question in the row (the `_build_confirmation` pattern of Reset progress, `accessibility_settings.gd:1294`): "Are you 16 or older?", "Yes" / "No", focus on "No". "No" puts the option back, stores the age, and disables the two items (`set_item_disabled`, tooltip "For players aged 16 and over"). A player at Detailed with terms 1 sees one more sentence in the row's help (below); picking Detailed again stores terms 2.
- Every card keeps the FIT rules of the header: at most `view.x - 32` wide upright, buttons 44 px, the body scrolls inside the card only where the header already allows it. If the longer Detailed text cannot fit 960x540 at font scale 2.0 without the body scrolling, the body may scroll there too: change the measurer's rule for `title_consent` in `screens/shots.gd` and write the reason next to it (spec 4.4).

**The English keys, exactly** (each one catalog key; from the spec unless marked *derived*):

1. `CHOICE_DESCRIPTIONS[2]`: `Sends the level counts and the same as results only, plus everything you do on the board in each try: every operator you pick, place, move, turn or remove, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, text size, reduced motion and the timer setting. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.`
2. `BODY`: `Level counts only: each finished level adds one to a shared tally (level, win or which loss, stars, first win, game version, day), with no number, so it cannot be traced to you. Results only adds scores, times and more, under a random number. Detailed adds everything you do on the board, with its time, linked to a sign-up. Turn it off in Settings, Progress.`
3. `Full details: equilibrium.solorpunk.com/#privacy` (the card's last line, its own Label under the body inside the same scroll; and the last line of the Share play data row's help)
4. `New in Detailed: every action on the board with its time, and your language and display settings.`
5. `Share everything, with the new data`
6. `Keep what I share now`
7. `Are you 16 or older?`
8. `Yes` and `No` (add them to a catalog only where `i18n_extract.gd` reports them missing)
9. `For players aged 16 and over`
10. `SHARE_HELP` (*derived*: today's text with its Detailed clause replaced by text 1's wording): `What the web version sends to the test server. Level counts only: one added to a shared tally for each finished level (level, win or which loss, stars, first win, game version, day), with no number and nothing to trace back to you. Results only: the level counts, plus each level's result (win or which loss, stars, score, chaos, particles lost), waves played, tries, hints, rewinds, times, when you finished, the game version and your browser type, under a random tester number, never linked to a sign-up. Detailed: the same as results only, plus everything you do on the board in each try: every operator you pick, place, move, turn or remove, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, text size, reduced motion and the timer setting. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.`
11. `SHARE_HELP_DESKTOP` (*derived*): `Only the web version sends play data. There it sends nothing, level counts only, your results, or also everything you do on the board with its time.`
12. `DELETE_HELP` (*derived*; spec 4.6 "the texts say so"): `Deletes everything this browser sent to the test server and starts a new tester number. Sharing stays as chosen above. Level counts carry no number, so they cannot be found or deleted. What was already added to the published totals carries no number either and cannot be taken out. Your new play data is not linked to your sign-up until you pick Detailed again.`
13. (*derived*) `You kept the earlier Detailed. Pick Detailed again to add the new data.` (the row's help, only at Detailed with terms 1)
14. (*derived*, announcements) `%s %s Two choices: %s, %s.` (the terms card: title, body, the two buttons) and `%s Two choices: %s, %s.` (the age card)
15. (*derived*) the terms card's title: `New in Detailed`

The translations say exactly what the English says about the data (15.21). Proper names and the address stay as they are.

- [ ] **Step 1: Write the failing smoke passes.**

In `test_menus_smoke.gd` (where the consent card is driven today), with `PlayTelemetry.web_override = 1` and scratch settings:

```gdscript
# choices -> Detailed with the age unknown: the card shows "Are you 16 or older?", focus on "No";
#   Yes -> share_play_data == detailed, play_data_terms == 2, age yes, play_data_asked, the card is gone
# choices -> Results only -> No: share stays off, the two buttons are disabled with
#   accessibility_description "For players aged 16 and over", focus on "Level counts only";
#   Level counts only -> counts
# Escape on the age question == No
# a stored detailed with terms 1 and age unknown: the title opens the age card, Yes, then the terms card:
#   body == text 4, focus on "Keep what I share now", Escape -> terms 1, terms_seen 2; reopening the title shows no card
# the same start, "Share everything, with the new data" -> terms 2
# a stored anonymous, age unknown, "No" -> counts, announced
# fit: each of the three cards at 1280x720 and 960x540, font scales 0.8-2.0, both contrast modes (the file's own fit helper)
```

In `test_settings_tabs_smoke.gd`: picking Detailed with the age unknown opens the question in the row; "No" puts the option back and disables items 2 and 3; "Yes" stores detailed with terms 2; at Detailed with terms 1 the help ends with text 13 and picking Detailed again stores terms 2; the row's help ends with text 3. In `test_rotation_smoke.gd`: the age card and the terms card survive a flip (`reload_params()` gives `{"consent": true}` and `mode_to_ask()` finds the same mode); 360x560 at font 2.0 fits.

- [ ] **Step 2: Run to see them fail** — `$GODOT --headless --path . --script res://tests/ui/test_menus_smoke.gd 2>/dev/null`. Expected: FAIL at the first new assertion.
- [ ] **Step 3: Implement the cards and the Settings row** as in Behaviour; `should_ask()` becomes `mode_to_ask() != MODE_NONE`. Every text through `I18n.t()` with a literal or a `const` (so `tests/i18n_catalog.gd` resolves it). Update both `##` headers.
- [ ] **Step 4: Catalogs.** For each `CODE` of `nl he ru pl rm uk`:

```sh
$GODOT --headless --path . --script res://tests/i18n_extract.gd -- --todo CODE 2>/dev/null
# translate locale/_todo_CODE.json (drafts; tokens, %s and the address kept), merge into locale/CODE.json
$GODOT --headless --path . --script res://tests/i18n_extract.gd -- --prune 2>/dev/null   # drops the three replaced long texts
```

Russian, Polish and Ukrainian need no plural lists here (no `tn()` key is added).

- [ ] **Step 5: Run and pass**

```sh
$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null
$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null            # 0 unresolved / 0 missing / 0 broken
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd 2>/dev/null             # also -- --rtl, -- --size 960x540, -- --size 390x664
for t in test_menus_smoke test_settings_tabs_smoke test_shell_smoke test_language_smoke test_rotation_smoke; do
  $GODOT --headless --path . --script res://tests/ui/$t.gd 2>/dev/null || echo "FAILED $t"; done
# the cards' fit in seven languages, both sizes, and upright:
for L in en nl he ru pl rm uk; do for S in 1280x720 960x540 390x664 360x560; do
  $GODOT --headless --path . --script res://screens/shots.gd -- --only title_consent,title_age,title_terms,settings_progress --lang $L --size $S 2>/dev/null || echo "SHORT $L $S"; done; done
```

Expected: exit 0 everywhere, every region "short by 0" (use the Progress tab's real shot name from `shots.gd`).

- [ ] **Step 6: Commit** — `git add src locale screens tests CLAUDE.md && git commit -m "Play data: the new Detailed text, the second question and the age question, in seven languages (spec 15.28)"`

---

### Task 10: The landing page's Privacy section

This is the text of spec 4.5. If the landing session owns `docs/landing/index.html` at that moment, hand it this task unchanged; it must land in the same release as Task 9.

**Files:**
- Modify: `docs/landing/index.html:585-623` (`<section id="privacy">`)
- Modify: `deploy/site/test/fixtures/privacy.txt`, `deploy/site/test/landing.test.ts:499-545`, `deploy/site/scripts/build-site.sh` (the guard)

**The English, exactly** (other `dd`s stay as they are):

- "The test list", first `dd`: `This page no longer takes sign-ups. If you signed up before, the button "Take me off the test list" shows here, in the browser you signed up with, and removes your sign-up and the play data linked to it.`
- "Three levels", the Detailed `dd`: `Detailed: the level counts and the same as Results only, plus what you placed on each wave, how many particles were collected, the chaos after each wave, and where particles were lost. It also sends everything you do on the board in each try: every operator you pick, place, move, turn or remove, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, in order, with the time of each to the half second and whether you used touch, a mouse or keys. And the game's language, upright or landscape, text size, reduced motion and the timer setting. If you leave a level for the menu before it ends, that try is sent too, marked incomplete. Closing the tab sends nothing.`
- New block, `dt` `Age`: `The test is for players aged 16 and over. Before the game offers Results only or Detailed it asks "Are you 16 or older?". The answer stays on your device and is never sent. If you are younger you can play the whole game: only Off and Level counts only can be chosen, and nothing is kept under an id.`
- New block, `dt` `How long`: `Everything kept under a random id (Results only and Detailed) is kept for 3 months and then deleted.` and `Before it is deleted it is added to totals: counts and sums per month, level, game build, language, input kind and screen form, with no id and no time finer than the month. A group that fewer than 5 testers added to is merged into a wider one or left out, so no row can be about one person. The totals are in the public domain (CC0), free for anyone to use, with no conditions:` followed by links `totals.csv` (`/api/public/totals.csv`) and `totals.json` (`/api/public/totals.json`), then `The JSON file describes each column.`
- "Removing it", added `dd`: `What was already added to the published totals cannot be taken out, because nothing in the totals says whose it was.`
- New block, `dt` `Who holds it, and your rights`: `The data is held by [[DATA HOLDER: name]]. Write to [[DATA HOLDER: contact address]].` / `It is collected for one purpose: to see how players use the game, so that the game and its interface can be made better.` / `The basis is your consent. You withdraw it in the game, in Settings > Progress: choose Off or a lower level, and use "Delete my play data".` / `[[DATA LOCATION]]` / `You can ask for a copy of your data, or for a correction, at the address above. You have the right to complain to a data protection authority.`
- The closing `p.small`: `No ads and no third-party tracking. The game records your play only if you choose it, as described above.` then the rest of today's paragraph from "The server sees your IP address" on, unchanged.

`[[DATA LOCATION]]` is replaced, when the owner supplies 7.7, by one sentence saying where the database is and, if that is outside the EU, under which safeguard.

- [ ] **Step 1: Write the failing tests** in `landing.test.ts`: update `fixtures/privacy.txt` to the new section text (the pinned-text test at line 501 then fails); add

```ts
test("privacy: 16 and over, 3 months, public totals, who holds it, the right to complain", () => { /* each sentence above, toContain */ });
test("privacy: the totals links point at /api/public/totals.csv and .json", () => { ... });
test("privacy: the only placeholders are the three known ones", () => {
  expect([...new Set(sectionText("privacy").match(/\[\[[^\]]*\]\]/g) ?? [])].sort())
    .toEqual(["[[DATA HOLDER: contact address]]", "[[DATA HOLDER: name]]", "[[DATA LOCATION]]"]);
});   // when the owner supplies them, this test changes to toEqual([])
test("build-site.sh refuses a page that still has a placeholder", () => { /* the script's text contains the guard */ });
```

- [ ] **Step 2: Run to see them fail** — `cd deploy/site && npm test`. Expected: the four tests fail.
- [ ] **Step 3: Edit the section** and add to `build-site.sh`, before the export: stop with exit 1 and the message `privacy text: [[...]] placeholders are not filled in` when `docs/landing/index.html` contains `[[`. The page's one inline script is not touched (its sha256 in the build stays valid); the existing contrast and structure tests must still pass.
- [ ] **Step 4: Run and pass** — `npm test`. Expected: all pass.
- [ ] **Step 5: Commit** — `git commit -am "Landing: the Privacy text for action recording, 16 and over, 3 months, public totals (spec 15.28)"`

---

### Task 11: Docs and the build number

**Files:**
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new `### 15.28 Action recording`, after 15.27 at line 1008 on; a line in 15.21 that 15.28 extends it)
- Modify: `CLAUDE.md` (the "Play data" bullet; a new "Action recording (spec 15.28)" bullet; the Commands block), `services/equilibrium-api/README.md` (the Privacy part, read as a whole once more), `project.godot:14` (`config/version`)
- Modify: `docs/superpowers/specs/2026-11-20-action-recording-design.md` (Status line: implemented by this plan; the decisions listed under "Decisions made in this plan")

- [ ] **Step 1: 15.28** — a ruling in the main spec's style, about 15 lines: the log and its lifetime, the event table by reference to `action_log.gd`'s header, 1-based `w`, the limits, what is sent and when (Detailed, terms 2), leaving a level, the age rule, retention and totals, the order of release, and the decisions below.
- [ ] **Step 2: CLAUDE.md.** "Action recording" bullet: `ActionLog` is pure and fed only by the board's one-line `_log_*` calls; a new board action adds its event code to `ActionLog.KINDS` / `SHAPES`, to the server's schema and to `measures.js` together; a new refusal gets a `why` code where it is decided; new per-board state that must survive Settings goes through `get_resume_state()`; tests read `board.get_action_log()`. "Play data" bullet: terms, the age answer, `level_left`, the five new keys, the solo batch, 3 months, `DELETE /signup`. Commands: `test_action_log`, and the `shots.gd` names `title_age`, `title_terms`.
- [ ] **Step 3: Raise `application/config/version`** to `0.26.0` (the build is what separates the old look from the new in every measure).
- [ ] **Step 4: Run everything once** — the full unit suite, `verify_levels.gd`, `hint_player.gd`, every smoke test named in CLAUDE.md, `i18n_extract.gd`, `i18n_pseudo.gd`, `npm test` in `services/equilibrium-api` and `deploy/site`. Expected: exit 0 everywhere.
- [ ] **Step 5: Commit** — `git commit -am "Docs: spec 15.28, CLAUDE.md and the API README for action recording; build 0.26.0"`

---

## Release order and blockers

1. **Server first.** Deploy the API (Tasks 1-3) and the Worker (Task 3). Check `GET /api/public/totals.json` answers `{"license":"CC0-1.0",...}` and a hand-made detailed attempt with `events` is stored (`scripts/report.mjs attempt <id>` shows the attempt; `SELECT count(*) FROM attempt_actions`).
2. **Then the game and the landing page together** (Tasks 4-11), as one site build.
3. **Blockers for step 2** (the owner supplies them; nothing in this plan invents them):
   - **Who holds the data** (spec 7.5): a name and a contact address, for `[[DATA HOLDER: name]]` and `[[DATA HOLDER: contact address]]`.
   - **Where the data sits** (spec 7.7): whether the Railway database is outside the EU, for `[[DATA LOCATION]]`.
   `build-site.sh` refuses to build while a placeholder is on the page (Task 10).
4. **To confirm with the owner before step 2** (readings made in the spec and in this plan): the 3 months cover everything under a tester number, so players at "Results only" are covered too, while the game's "Results only" texts are not changed by the spec and do not mention the 3 months or the totals (the site's Privacy text does); and the decisions below.
5. **By hand on a phone:** the queue write (Task 7, step 5).

## Decisions made in this plan (where the spec left a choice or was unclear)

1. **`w` and `rewind.to` are 1-based**, like `turns[].wave`.
2. **Reason codes:** `locked, dialog, outside, occupied, blocked, no_stock, unavailable, nothing_selected, no_operator, other`. A Barrier, Emitter or Observer cell is `blocked`; which one it was is in `on`.
3. **The input kind** is kept by the board (an `_input()` in the helper block), not by `InputMode`, which cannot tell touch from mouse.
4. **Events past 2,000** are counted per code and sent in `dropped`, together with those dropped for the byte budget.
5. **"Not shown again" against `should_ask()`** (spec 4.4 says both): a third setting, `play_data_terms_seen`, records that the second question was answered, so "Keep what I share now" is final; Settings then says "Pick Detailed again to add the new data".
6. **The age answer is asked once and is final on that device** (focus and Escape are "No", as the spec says). There is no way to change it in the game; the owner may want one.
7. **Leaving a level** is sent only when the log holds at least one player action, through a new `GameEvents.level_left`; it is not counted as an attempt in the save and sends no anonymous count. `attempt_no` is the number the try would have had.
8. **Totals and "groups of five in that month"** (4.3 says a daily job sums what is older than 3 months; 4.6 counts testers per month, which a daily slice cannot do): a calendar month is summed once, on the day its first day turns 3 months old, while all of its rows still exist; rows are still deleted day by day at 3 months. Nothing lives longer than 3 months. A key still under 5 testers after language, input kind and form are folded is added to no total.
9. **"Older than 3 months"** is measured on the server's `created_at` (a client clock cannot move it), in calendar months, UTC.
10. **`DELETE /signup`** deletes the linked tester's rows but does not mark the id as deleted, so later play in that browser is stored again, unlinked.
11. **The daily job** runs inside the API process (at start, then every 24 hours); the public files are API routes cached by the Worker. No new service.
12. **The export** is `scripts/measures.mjs`, Node, reading the database directly; one row per build, language, input kind and form.
13. **Texts marked *derived* in Task 9** (Settings help, desktop line, delete help, the "kept the earlier Detailed" sentence, two announcements, the terms card's title) are worded here because the spec says "the same change" or gives no wording; the owner may reword them before translation.
