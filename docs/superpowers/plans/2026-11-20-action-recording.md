# Action Recording: the Path of an Attempt — Implementation Plan

**Status (2026-12-08):** built and merged (f59c8e5, build 0.27.0). Since then the holder's contact address (az@noit2.com, f56b84b, 2026-11-24) and the data location are filled in, so the site build no longer refuses on a placeholder. Still open before release: blocker 5 (the queue write measured on a phone) and the owner's release steps (deploy, `RETENTION_START`). The release blocker lines below are kept as written at the time.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** At "Detailed", and only under the new consent text, each attempt carries every board action as a timed event with its input kind, plus the interface context; the server stores it for 3 months, publishes anonymous totals, and deletes it on request.

**Architecture:** A pure `ActionLog` (`src/systems/action_log.gd`) is fed by the board through one-line calls and one helper block; it travels in the board's resume state and in the `level_finished` summary. `PlayReport` turns it into the new attempt keys (byte budget, strict shapes) and `PlayTelemetry` sends them only at `detailed` with terms 2. The API gains one table, a monthly totals step and a daily deletion step in the same process, two public files and one export script. The simulation (`GameSession`, `CascadeResolver`) never sees the log.

**Tech Stack:** Godot 4.6 GDScript (static typing, no `class_name`, the project's own test runner); Node 22, Hono, zod 4, pg, vitest + pg-mem (`services/equilibrium-api`); a Cloudflare Worker in TypeScript (`deploy/site`); JSON catalogs in `locale/`.

**Spec:** `docs/superpowers/specs/2026-11-20-action-recording-design.md` (becomes 15.28 of `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`, extends 15.21). Read CLAUDE.md "Play data", "Languages", "Rewind and stamina", "Portrait layout" and "Conventions" first.

## Global Constraints

- **Order of release (spec 4.3).** The server drops keys it does not know and still answers 200, and the game then forgets the attempt. Tasks 1-3 are the server and are released (deployed by the owner) **before** any game build made from Task 7 or later is published. Tasks 1-3 change nothing an old game build sends or relies on, so they can go out alone, with one part kept switched off: the retention job of Task 3 does nothing until the owner sets `RETENTION_START` (release step 3), so no row is deleted or summed before the texts that say so are live. See "Release order and blockers" at the end.
- Every task ends with the whole suite green: `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null` (exit 0; `GODOT=/Applications/Godot.app/Contents/MacOS/Godot`), and for a task that touches them `cd services/equilibrium-api && npm test`, `cd deploy/site && npm test`.
- The simulation stays pure; time stays UI state (15.14). The log is fed by the board and `WavePacer`, never by `GameSession`. No rule of the game reads the log.
- New keys are sent only when `share_play_data == detailed` **and** `play_data_terms >= 2` (`PlayReport.TERMS_VERSION`). "Level counts only" and "Results only" send exactly what they send today. While the level is `anonymous` or `detailed` and the age answer is not "Yes", nothing is sent, linked or queued under a tester number (Task 8). No commit lets a player reach terms 2 before the new texts exist: only Task 9's cards and Settings row store it.
- **Only what was agreed to is published.** The public totals take only attempts that have an `attempt_actions` row (sent at Detailed under terms 2, the one text that names the 3 months and the publication) and were created on or after `RETENTION_START`. "Results only" attempts, Detailed attempts under terms 1 and every row from before that date are deleted at 3 months and are in no total (decision 14).
- No identifier beyond the tester id; no window size in pixels, no user agent detail, no free text, no time finer than 0.5 s. Not sent: colour-blind mode, high contrast, mistake kinds, key bindings, haptics.
- Limits, verbatim: 2,000 events per log; 40,000 bytes of serialised events per attempt; an attempt with `events` whose body is over 30,000 bytes goes in a batch of its own; keepalive limit 60,000 bytes, and a batch that holds any attempt with `events` never passes it; `PlayReport.MAX_TURNS` 20; time step 0.5 s; retention 3 months; groups of fewer than 5 testers are never shown alone; publishing may cost at most 3% of the server's running cost (no new service, no new database).
- Every player text goes through `I18n` in all seven languages (en + nl, he, ru, pl, rm, uk) in the same commit: `i18n_extract.gd` 0 / 0 / 0, `i18n_pseudo.gd` exit 0 (also `-- --rtl`, `-- --size 960x540`, `-- --size 390x664`). Translations are drafts (`"_status": "draft ..."` stays).
- No test sends anything: `PlayTelemetry.Platform` recorder and `PlayTelemetry.web_override`, as today. Off the web nothing is sent; the log is still kept in memory.
- Conventions: `const Name := preload(...)`, static typing including loop variables, a `##` header on every script kept up to date, `.uid` files committed, never edit `addons/`.
- **Merge with the Dark Stage branch.** That session changes how `game_board.gd` draws (flash / pop calls, one added line in `rewind()`, `_draw_frame`, `_build_ui`). This plan touches the board only with one-line calls and one helper block at the end of the file (Task 6), plus the few changes listed in decision 19 (four optional trailing arguments, one split guard, an `_input()` inside the helper block). Never put a hook next to a `flash(` or `pop(` call, never edit `_build_ui`, `_draw_frame` or any `_draw*` function. Expected conflicts: `rewind()` (both sides add one line; keep both) possibly `place_operator_at` near `view.pop()`, and any line of the other branch that calls `remove_operator_at`, `hide_hint`, `skip_replay` or `_remove_target` or edits the guard of `rotate_operator_at` (the new arguments are optional and trailing, so such a call still compiles; give it the right `how` / `by` by hand, and keep the guard split).
- Two facts are not supplied (spec 7.5, 7.7). They appear only as the literal placeholders `[[DATA HOLDER: name]]`, `[[DATA HOLDER: contact address]]` and `[[DATA LOCATION]]`. Never invent them.

## Review Focus

1. **A log that arrives broken in the resume state** (a hand-edited or older params Dictionary, an event with a String where a number belongs): the board must load the level with a new log that holds one `plan`, never fail → Task 4 `test_restore_reads_defensively`, Task 6 `test_resume_with_a_broken_log`.
2. **A very long visit** (2,000+ events, or a `t` beyond a day): play continues, nothing grows, the attempt still sends under 40,000 bytes and says what was dropped → Task 4 `test_stops_at_max_events`, Task 7 `test_worst_case_fits_the_budget`.
3. **A player who goes down from Detailed, or says "No" to the age question, with attempts still queued:** no queued attempt keeps `events`, `context`, `waves` or `first_win` → Task 7 `test_downgrade_strips_actions`, Task 8 `test_age_no_moves_to_counts_and_empties_the_queue`. After "No", nothing this browser sent stays under a number on the server → Task 8 `test_age_no_deletes_what_was_sent`, `test_nothing_goes_out_while_the_age_is_unknown`.
4. **An old Detailed player who chose "Keep what I share now":** never sends a new key, is not asked again, and the title does not reopen the card on every visit → Task 8 `test_keep_is_not_asked_again`, Task 7 `test_terms_1_sends_exactly_the_old_keys`.
5. **A tester alone in a group** (one Romansh player on a phone in a month): never a row of their own in the totals or the export → Task 3 `folds a group of fewer than 5 testers`, Task 2 `leaves out groups under 5 testers`.
6. **A player whose words never named the publication** (Results only, Detailed under terms 1, anything stored before the release): in no public total, and nothing deleted before the texts are live → Task 3 `sums only attempts that have an actions row...`, `does nothing while no start date is given`.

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
| `deploy/site/src/site.ts`, `deploy/site/src/worker.ts` | cache `/api/public/*` at the edge | 3 |
| `src/systems/action_log.gd` (new) | the log, its tables, restore | 4 |
| `src/grid/grid_manager.gd`, `src/systems/game_session.gd` | reason codes for refused edits | 5 |
| `src/main/game_board.gd`, `src/main/wave_pacer.gd`, `src/autoload/game_events.gd` | hooks, resume, summary, `level_left` | 6 |
| `src/systems/play_report.gd`, `src/systems/play_telemetry.gd` | what is sent, and how | 7, 8 |
| `src/autoload/settings_manager.gd` | terms (7), age (8), the rule that Results only and Detailed need a "Yes" (9) | 7, 8, 9 |
| `src/ui/play_data_consent.gd`, `src/menus/title_screen.gd`, `src/ui/accessibility_settings.gd`, `locale/*.json` | the questions and texts | 9 |
| `docs/landing/index.html`, `deploy/site/test/` | the Privacy text | 10 |
| `deploy/site/scripts/build-site.sh` | game text and Privacy text only together (9); no unfilled placeholder (10) | 9, 10 |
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
- Storage: with `detail: "detailed"`, an attempt that has any of `events`, `context`, `waves`, `dropped` gets one `attempt_actions` row; `attempts.first_win` is `a.first_win === true && a.outcome === "win"` when the key was sent, else NULL. With `detail: "anonymous"` all five keys are dropped, as `turns` is. `attempt_actions.events` is NULL when the attempt sent no `events` (the game leaves the key out when the log is empty); the row is still written for its `context` or `waves`.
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
it("stores a detailed attempt that has context and waves but no events", ...)
//   200 {accepted: 1}; one attempt_actions row, events null, context.lang set; the rest of the batch is stored too
// describe("DELETE /testers/:tester_id")
it("leaves no attempt_actions row behind", ...)                  // count(*) of all four tables for that tester === 0
// describe("DELETE /signup")
it("also deletes the play data of the tester linked to that sign-up", ...)
//   sign up, link tester T, send a detailed attempt with events; DELETE /signup -> 204;
//   attempts, attempt_turns, attempt_actions, testers have no row of T; deleted_testers is empty;
//   a later batch for T -> 200 {accepted: 1} and testers.signup_id is null
```

- [ ] **Step 2: Run to see them fail** — `cd services/equilibrium-api && npm test`. Expected: the new tests fail (no table `attempt_actions`; unknown keys are dropped, so the 400 cases answer 200).

- [ ] **Step 3: Migration.** `004_attempt_actions.sql`, idempotent like 001: `attempt_actions (attempt_id uuid PRIMARY KEY REFERENCES attempts(id) ON DELETE CASCADE, events jsonb, context jsonb, waves jsonb, dropped jsonb)` (all four nullable, as in spec 4.3) and `ALTER TABLE attempts ADD COLUMN IF NOT EXISTS first_win boolean`.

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
    `{attempts: 1, wins, first_wins, waves_played, pulses, skips, ev: {<k>: n}, refuse_why: {<why>: n}, on: {<on>: n}, first_place_sum, first_place_n, hints_idle, hints_idle_closed, place_remove}`:
    - `first_place_sum` / `first_place_n` (measure 1): for each `plan` event that has a `place` before the next `plan`, `rewind` or `restart`, the seconds from that `plan` to its first `place`.
    - `refuse_why` (measure 2): `refuse` events by `why`.
    - `hints_idle` (measure 3): `hint` events with no event of `EDITS` before the next `pulse` (or the end of the list); `hints_idle_closed`: those followed, before that `pulse`, by `hint_close` with `by: "player"`.
    - `on` (measure 4): `press` and `refuse` events together, by `on` (a `refuse` without `on` is not counted).
    - `skips` (measure 5): `skip` events. `pulses`: `pulse` events (measure 6 sums them). `first_wins`: 1 when `first_win` is true and the outcome is `win`, else 0.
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
- Modify: `deploy/site/src/site.ts:141` (`handle(request, env, ctx?)`), `:211-262` (`proxyApi`), `deploy/site/src/worker.ts:8` (`fetch(request, env, ctx)` passes `ctx` on), `deploy/site/test/worker.test.ts`, `deploy/site/README.md`

**Interfaces:**
- Consumes: `countersOf`, `viaOf`, `addCounters`, `toCsv` (Task 2); `deleteTesterData` is not used here (rows are deleted by age, not by tester).
- Produces (`retention.js`):
  - `export const RETENTION_MONTHS = 3`, `export const MIN_GROUP = 5`, `export const TOTALS_COLUMNS` — `[[name, description], ...]`: `month`, `level`, `build`, `lang`, `via`, `form`, then every counter of `countersOf` flattened (`ev_<k>` for each of `EVENT_KINDS`, `refuse_<why>`, `on_<on>`, the rest by name, `first_wins` among them) and `pulses_to_first_win`.
  - `export function cutoff(now)` — `now` minus 3 calendar months, UTC.
  - `export function retentionStart(env = process.env)` → a `Date`, or `null` when `RETENTION_START` (an ISO date such as `2027-01-15`, read as UTC midnight) is missing or unreadable. **The switch:** without it the job does nothing at all. The owner sets it in release step 3, to the day the new texts go live.
  - `export async function runRetention(pool, now = new Date(), start = retentionStart())` → `{months_summed: [..], unsummed, attempts_deleted, testers_deleted}`. With `start` null it returns zeros and touches no row. Otherwise, in one transaction per step:
    1. **Totals first.** For every calendar month `M` (UTC month of `attempts.created_at`) that has attempts, is not in `totals_months`, and whose first day is at or before `cutoff(now)`: read its **summable** attempts, which are those that have an `attempt_actions` row **and** `created_at >= start`. (The row exists only for an attempt sent at Detailed under terms 2; such an attempt always carries `context`, so it always has the row.) Compute one counter object per summable attempt, key it by `(M, level, build, lang, via, form)` (`lang`, `form` from `context`, `via` from `viaOf`; `"unknown"` only where the row lacks that value), fold, insert, and record `M` in `totals_months` — also when the month had no summable attempt, so that step 2 may delete it.
    2. **Then deletion.** Delete `attempt_actions`, `attempt_turns`, `attempts` (explicitly, in that order) of every attempt with `created_at < cutoff(now)` whose month is in `totals_months`, summable or not: a "Results only" attempt, a terms 1 attempt and an attempt from before `start` are deleted at 3 months without ever being in a total. Then every `testers` row with no attempts and `last_seen < cutoff(now)` (first `UPDATE signups SET tester_id = NULL` for them).
  - **`first_wins` and `pulses_to_first_win`** (measure 6 in the totals). `first_wins` comes from `countersOf`. `pulses_to_first_win` is computed here, per month: for each summable attempt of `M` with `first_win` true and outcome `win`, the sum of `pulses` of the summable attempts of the same tester and level in `M` with `created_at` at or before it (itself included), added to the row that attempt is counted in. It is a **within-month** sum: pulses of an earlier month, already summed and deleted, are not in it, so it can be lower than Task 2's `pulses_to_first_win_avg` (which sees up to 3 months). The column description says exactly that: "pulses by the same tester on that level in the same month, up to and including the first win; earlier months are not included. Divide by first_wins for an average."
  - **Folding** (spec 4.6): while a key has fewer than 5 distinct `tester_id`s among that month's summable attempts, its attempts move to a wider key: first `lang` becomes `"other"`, then `via`, then `form` (recount after each step). Attempts whose key still has fewer than 5 testers after all three are added to no row and counted in `unsummed`. The tester ids are used for this count only and are in no stored row.
  - `export async function totalsRows(pool)` → the `public_totals` rows as flat objects in `TOTALS_COLUMNS` order, sorted by month, level, build, lang, via, form.
- Tables (005, idempotent): `public_totals (month text, level int, build text, lang text, via text, form text, n jsonb NOT NULL, PRIMARY KEY (month, level, build, lang, via, form))`; `totals_months (month text PRIMARY KEY, summed_at timestamptz NOT NULL DEFAULT now())`. A month is summed once, so rows are inserted, never merged.
- Routes (`app.js`, through `edge` like every other route): `GET /public/totals.json` → `{license: "CC0-1.0", columns: {<name>: <description>}, rows: [...]}`; `GET /public/totals.csv` → `toCsv(rows, names)`, `text/csv; charset=utf-8`. Both `Cache-Control: public, max-age=86400`. Before the switch is set they answer with no rows.
- `server.js`: after `migrate`, `const start = retentionStart()`. Null: one log line `retention is off: RETENTION_START is not set`, and no timer. Otherwise `runRetention(pool, new Date(), start)` once and then every 24 hours (`setInterval(...).unref()`); a failure is logged and never stops the server. No new service (the 3% cost limit).
- Worker (`site.ts`): a `GET` whose upstream path starts with `/public/` is answered from `caches.default` when it is there; on a miss the upstream 200 is stored in it (`ctx.waitUntil(cache.put(...))`) and returned with the upstream `Cache-Control` kept (every other `/api/*` answer stays `no-store`). `worker.ts` passes its `ExecutionContext` to `handle()`. **It must work where either is missing:** when `typeof caches === "undefined"`, or `ctx` or `ctx.waitUntil` is undefined (vitest's `node` environment; every existing test passes `{} as ExecutionContext`), it is a plain proxy that still keeps the upstream `Cache-Control` for `/public/`; with `caches` but no `waitUntil` the `put` is awaited.

- [ ] **Step 1: Write the failing tests** (`test/retention.test.js`, pg-mem, a fixed `now = new Date("2027-06-10T00:00:00Z")`; rows are inserted directly with chosen `created_at`):

```js
it("cutoff is three calendar months back, in UTC", ...)            // 2027-06-10 -> 2027-03-10
it("does nothing while no start date is given", ...)               // start null: zeros; no row deleted, none summed
it("retentionStart reads RETENTION_START and is null for a missing or unreadable value", ...)
it("sums only attempts that have an actions row and were created on or after the start date", ...)
//   in one month, all older than the cutoff: 5 testers with actions rows after start, 3 Results only attempts,
//   1 attempt with an actions row from before start -> the totals hold 5 attempts; all 9 are deleted;
//   a month with only Results only attempts is recorded in totals_months, adds no row, and is deleted
it("sums a month only once its first day is three months old", ...)// attempts in 2027-02 and 2027-03: only 2027-02 is summed
it("an attempt from the last day of a summed month is in the totals and stays stored until its own 3 months", ...)
it("first_wins and pulses_to_first_win: that tester's pulses on that level within the month, up to and including the first win", ...)
//   tester T, level 3, month M: attempts with 4, 2 and 3 pulses, the third a first win; a fourth attempt after it with 5 pulses;
//   an attempt of T on level 3 in month M-1 with 9 pulses (already summed) -> row M: first_wins 1, pulses_to_first_win 9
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

In `deploy/site/test/worker.test.ts` (vitest's `node` environment has no `caches`, and the file stubs only `fetch` today): the new test installs `vi.stubGlobal("caches", { default: { match, put } })` backed by a `Map`, passes a ctx `{ waitUntil: (p) => pending.push(p) }` and awaits `pending`; then `GET /api/public/totals.csv` is fetched upstream once for two requests and keeps `public, max-age=86400`. A second test without the stub and with `{} as ExecutionContext`: the same path is a plain proxy (two upstream fetches), still `public, max-age=86400`, and nothing throws. `GET /api/health` still answers `no-store`. `vi.unstubAllGlobals()` after each.

- [ ] **Step 2: Run to see them fail** — `npm test -- retention` (FAIL: no `src/retention.js`), `cd deploy/site && npm test` (FAIL: two upstream fetches, `no-store`).
- [ ] **Step 3: Implement** as in Interfaces. Month and cutoff arithmetic in Node, not SQL (pg-mem has no `AT TIME ZONE`, as `app.js:352-354` notes).
- [ ] **Step 4: README** (both). API README: the job and its switch (`RETENTION_START`: off without it; rows from before it are deleted, never published), which attempts are summed (an actions row, so Detailed under the new text only), the fold rule, the within-month rule of `pulses_to_first_win`, the two files, that play data under a number lives 3 months, that a month is summed on the day its first day turns 3 months old (so an attempt can enter the totals up to a month before it is deleted), and that "Delete my play data" cannot take out what a summed month already holds.
- [ ] **Step 5: Run and pass** — `npm test` in both folders. Expected: all pass.
- [ ] **Step 6: Commit** — `git commit -m "API: 3 months of retention, public totals in groups of five (spec 15.28)"` (add the new files).

**Release gate A.** After this task the owner deploys the API and the Worker (a human step), **without** `RETENTION_START`: the tables, the routes and the new attempt keys are live, and the job that sums and deletes is off. Nothing below may reach a public game build before that. The switch is set in release step 3, never at this gate.

---

### Task 4: The pure `ActionLog`

**Files:**
- Create: `src/systems/action_log.gd` (+ `.uid`)
- Test: `tests/unit/test_action_log.gd` (+ `.uid`)

**Interfaces:**
- Produces (`const ActionLog := preload("res://src/systems/action_log.gd")`, `extends RefCounted`, no scene tree, no autoload, no clock of its own):
  - `const MAX_EVENTS: int = 2000`, `const TIME_STEP: float = 0.5`, `const MAX_SECONDS: float = 86400.0`, `const VERSION: int = 1`
  - `const KINDS: Array[String]` — the 24 codes of spec 4.1 in the table's order: `plan, select, pick, clear, place, move, rotate, remove, refuse, press, pulse, skip, hint, hint_close, rewind, rewind_refuse, restart, tut_open, tut_step, tut_close, marks, lang, flip, leave`
  - `const KEEP_KINDS: Array[String] = ["plan", "pulse", "rewind", "restart"]` (dropped last for the byte budget: only when nothing else is left to drop, Task 7)
  - `const PLAYER_KINDS: Array[String] = ["select", "pick", "clear", "place", "move", "rotate", "remove", "refuse", "press", "skip", "hint", "rewind", "rewind_refuse", "restart", "marks", "tut_close"]` (always the player's own doing)
  - `const VIAS`, `WHYS`, `REWIND_WHYS`, `ONS`, `FORMS`, `WHATS`, `CLEAR_HOWS`, `REMOVE_HOWS`, `PRESS_HOWS`, `CLOSE_BYS`, `LEAVE_TOS`: `Array[String]`, the same values as Task 1's schema.
  - `const SHAPES: Dictionary` — per kind, its extra keys and each key's check (the table of Task 1), the one table `clean_event()` reads.
  - `var via: String = ""`, `var language: String = ""`, `var form: String = ""` (what the log last knew; carried in `to_data()`)
  - `func advance(delta: float) -> void` (the clock; stops at `MAX_SECONDS`), `func now() -> float` (snapped down to `TIME_STEP`)
  - `func add(kind: String, wave: int, extra: Dictionary = {}) -> bool` — appends `{"k", "t": now(), "w": wave, "via" (left out when `via` is ""), ...extra}`. False and nothing appended for an unknown kind or an event `clean_event()` refuses. At `MAX_EVENTS` nothing is appended and the kind is counted in `overflow()`.
  - `func events() -> Array[Dictionary]` (a deep copy), `func size() -> int`, `func overflow() -> Dictionary` (`{kind: count}`)
  - `func tutorial_opened() -> bool` (a `tut_open` exists), `func tutorial_open() -> bool` (the last `tut_open` has no `tut_close` after it), `func last_tutorial_step() -> int` (the `step` of the last `tut_step` since the last `tut_open`; -1 when none), `func has_player_action() -> bool` — a fixed list, because the game logs events by itself (a level with a tutorial opens it on a fresh load, the countdown fires a pulse, a pulse closes the hint). True when the log holds an event of `PLAYER_KINDS`, or a `pulse` with `auto` false, or a `hint_close` with `by` `"player"`, or a `tut_open` with `again` true, or a `tut_step` that is not the first one after its `tut_open`. Never true for `plan`, `lang`, `flip`, `leave`, a `pulse` with `auto` true, a `hint_close` by `auto`, a first `tut_open` and its first `tut_step`.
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
	# [plan, tut_open {again:false}, tut_step {step:0}] -> has_player_action() false; also with pulse {auto:true},
	# hint_close {by:"auto"}, lang, flip, leave added. True after any one of: tut_step {step:1}, tut_close,
	# tut_open {again:true}, pulse {auto:false}, hint_close {by:"player"}, and each kind of PLAYER_KINDS.
	# last_tutorial_step(): -1, then 0, then 1; -1 again after a new tut_open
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
  - `const CODE_NONE: StringName = &""`, `CODE_OUTSIDE = &"outside"`, `CODE_OCCUPIED = &"occupied"`, `CODE_BLOCKED = &"blocked"` (a Barrier, an Emitter or an Observer), `CODE_NO_STOCK = &"no_stock"`, `CODE_NO_OPERATOR = &"no_operator"`, `CODE_OTHER = &"other"`
  - `func placement_code(op_type: int, pos: Vector2i) -> StringName` — the same rules in the same order as `placement_problem()`; an unknown operator type is `CODE_OTHER`.
  - `func move_code(from: Vector2i, to: Vector2i) -> StringName` — `CODE_NO_OPERATOR` when `from` holds none, else `placement_code` of `to` without the stock rule.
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
                                                             # why "" becomes "other"; pos != NO_CELL adds on (_log_on(pos)) and cell;
                                                             # why &"outside" with pos == NO_CELL adds on: "outside" and no cell
func _log_edit_block() -> StringName                         # &"dialog" when _dialog_mode != DIALOG_NONE, else &"locked"
func _log_level_change(n: int) -> void                       # if _log != null and n != _log_level: _log_leave()
func _log_begin(resume: Dictionary, resumed: bool) -> void   # see below
func _log_rewound(target: int) -> void                       # "rewind" {to: target + 1}, then "plan"
func _log_rewind_refused(reason: StringName) -> void         # "rewind_refuse" {why}; a reason not in REWIND_WHYS becomes "other"
func _log_tick(delta: float) -> void                         # _log.advance(delta)
func _log_fill(summary: Dictionary) -> void                  # actions, actions_overflow, context
func _log_save(state: Dictionary) -> void                    # state["action_log"] = _log.to_data(); no side effect
func _log_hand_over() -> void                                # _log_left = true: the next board continues this log
func _log_leave() -> void                                    # "leave" {to: "menu"}; emits level_left once; see below
func _log_wire() -> void                                     # connects _tutorial.step_changed and _tutorial.closed
func _log_tutorial_opened() -> void                          # see below
func _on_log_tutorial_step(index: int) -> void               # "tut_step" {step: index}; see below
func _on_log_tutorial_closed() -> void                       # "tut_close" {skipped: _log.last_tutorial_step() < level.tutorial.steps.size() - 1}
```

`_log_begin` (it runs after `_stop_everything()`, which has already hidden a hint and closed a tutorial through their own hooks, so it adds no `hint_close` itself): first it finds the log. A resume that carries `"action_log"` for this level is restored with `ActionLog.restore()` (also when `_restore()` could not continue the playthrough). **When that gives an empty log** (the key is missing, unreadable or has no good event), or there is no resume and this is a new board: a new log, and `plan` is appended, whether `resumed` is true or not. A restored log that is not empty gets `lang` `{code}` when the language differs from `_log.language` and `flip` `{form}` when the form differs, and no `plan` when `resumed`. The same board loading the same level again without a resume (`_log != null and _log_level == level_number`: a restart) keeps its log and appends `restart`, then `plan`. It always sets `_log.language`, `_log.form`, `_log_level` and `_log_left = false`.

`_log_level_change` is for another level on the same board (only the debug console reaches that path). It runs as the first line of `load_level()`, while `session`, `level_number` and `_ending` still belong to the old level, so the old level's `level_left` carries the old level's summary; `_log_begin` then finds `_log_level != level_number` and starts a new log.

`_log_leave`: does nothing when `_log == null`, `_log_left`, the session is finished or `_ending`. Else appends `leave` `{to: "menu"}`, sets `_log_left`, and emits `level_left` when `_log.has_player_action()`.

`_log_hand_over` is called only where the board is really given up for a new one (`_go_settings()`, `reload_params()`). `get_resume_state()` only writes the log into the state: tests call it on a board they keep using (`tests/ui/test_board_smoke.gd:1269`), and that board must still be able to emit `level_left`.

**Tutorial events.** `_tutorial.open()` emits `step_changed` for the first step synchronously, before `open_tutorial()` reaches its `return true` (`tutorial_player.gd:241`, `:775`), and `closed` is emitted after the player has marked itself closed, when `step_count()` is already 0 (`:250-256`, `:297`). So:
- `_on_log_tutorial_step(index)` logs nothing while `not _log.tutorial_open()` (the step shown during `open()`), and nothing when `index == _log.last_tutorial_step()` (a tutorial reopened by a resume shows the step the log already has).
- `_log_tutorial_opened()`, called after `_tutorial.open(...)` has succeeded: when `not _log.tutorial_open()`, it appends `tut_open` `{again: _log.tutorial_opened()}` and then `tut_step` `{step: _tutorial.step_index()}`. The order in the log is always `tut_open`, `tut_step`. A tutorial reopened by a resume (the restored log says it is open) adds neither.
- `_on_log_tutorial_closed()` takes the number of steps from the level (`level.tutorial.steps.size()`), never from `_tutorial.step_count()`, and the step reached from the log.
- `tut_step.step` is the tutorial's own 0-based index (decision 17).

**The one-line calls** (line numbers of today's file; put a success line directly before the function's final `return true`, a refusal line directly before its `return false`):

| Where | Call |
|---|---|
| `_ready()` (541), after the UI is built | `_log_wire()` |
| `_exit_tree()` (570), first line | `_log_leave()` |
| `load_level()` (645), first line, before `_stop_everything()` (646) | `_log_level_change(n)` |
| `load_level()`, right after `_pacer.level_loaded(...)` (699) | `_log_begin(resume, resumed)` |
| `_process()` (4209), first line | `_log_tick(delta)` |
| `get_resume_state()` (1231), before `return state` | `_log_save(state)` (no side effect; see `_log_hand_over` above) |
| `reload_params()` (2719), before `params["resume"] = get_resume_state()` | `_log_hand_over()` |
| `_begin_ending()` (3937), after `summary["attempt_record"] = ...` (3964) | `_log_fill(summary)` |
| `arm_operator()` (1009) | top guard: `_log_refuse("select", _log_edit_block())`; disarm branch, only when something was armed: `_log_add("clear", {"how": "tray"})`; stock branch: `_log_refuse("select", &"unavailable" or &"no_stock")`; end: `_log_add("select", {"op": GameTypes.op_type_key(op_type)})` |
| `place_operator_at()` (1049) | guard: `_log_refuse("place", _log_edit_block(), pos)`; nothing armed (`type < 0`, 1054): `_log_refuse("place", &"nothing_selected", pos)`; refused: `_log_refuse("place", session.placement_code(type, pos), pos)` (taken before the `_reject` line); placed: `_log_add("place", {"op", "cell", "dir": GameTypes.DIRECTIONS.find(facing)})` |
| `rotate_operator_at()` (1081) | split the combined guard into two `if`s; refused: `_log_refuse("rotate", ..., pos)` with `_log_edit_block()` or `&"no_operator"`; turned: `_log_add("rotate", {"cell", "dir"})` |
| `remove_operator_at(pos, how: String = "")` (1098; new optional trailing argument) | refused likewise (`_log_edit_block()`, or `&"no_operator"`); a failed `session.remove_operator()` (1105): `_log_refuse("remove", &"other", pos)`; removed: `_log_add("remove", {"cell", "how"})` (`how` left out when "": a direct call, as from the debug console or a test, has no input path; decision 17) |
| `move_operator_to()` (1122) | guard (1123): `_log_refuse("move", _log_edit_block(), to)`; `op == null` (1126): `_log_refuse("move", GridManager.CODE_NO_OPERATOR, to)`; `from == to` logs nothing; refused by the session: `_log_refuse("move", session.move_code(from, to), to)`; moved: `_log_add("move", {"op", "from", "cell"})` |
| `_activate_cell()` (2553) | selecting branch: `_log_add("pick", {"cell"})`; the last branch (nothing armed, no operator): `_log_add("press", {"on": _log_on(pos), "cell", "how": "tap"})` |
| `_rotate_target()` / `_remove_target(how: String = "key")` (2577, 2593) | the two "Select an operator ..." branches: `_log_refuse("rotate" / "remove", &"nothing_selected")`; `_remove_target` passes `how` on; `_on_remove_pressed()` (2702) calls `_remove_target("button")` |
| `_pointer_release()` (2966), the "Drop the operator on an empty cell" branch | `_log_refuse("move", &"outside")` (the helper adds `on: "outside"` and no `cell` for this pair) |
| `_pointer_secondary()` (2987) | `remove_operator_at(cell, "secondary")`; the clearing branch: `_log_add("clear", {"how": "secondary"})` |
| `_long_press()` (3000) | `remove_operator_at(cell, "hold")`; the describing branch: `_log_add("press", {"on", "cell", "how": "hold"})` |
| `handle_back()` (605) | `hide_hint("player")`; the clearing branch: `_log_add("clear", {"how": "back"})` |
| `start_pulse()` (768), after `_pacer.pulse_started()` (796) | `_log_add("pulse", {"auto": _pacer.is_auto_firing()})` |
| `skip_replay(by_player: bool = true)` (819), first line inside `if _replaying:` | `if by_player: _log_add("skip", {"step": _replay_step + 1, "steps": _replay_result.steps.size()})`; `refresh_from_session()` (859), `reload_params()` (2721) and `_go_settings()` (2745) call `skip_replay(false)`: these three are the game's own calls |
| `_enter_plan()` (3915), last line | `_log_add("plan")` |
| `show_hint()` (1150) | before each of its two `return`s that show a tier (1167, 1186): `_log_add("hint", {"tier": ...})` |
| `hide_hint(by: String = "auto")` (1190), before `return true` | `_log_add("hint_close", {"by": by})`; `_on_hint_hide_pressed()` (4544) calls `hide_hint("player")` |
| `rewind()` (1301) | each refusal exit: `_log_rewind_refused(reason)` (`&"other"` for the failed rebuild and the failed spend); after `_pacer.rewound(session)` (1347): `_log_rewound(target)` — **expected merge conflict with the Dark Stage line; keep both** |
| `_on_rewind_refused()` (2168) | `_log_rewind_refused(rewind_refusal(to_first))` — a disabled rewind button that is clicked never reaches `rewind()`; on touch this is the only refusal path |
| `open_tutorial()` (729), after `_tutorial.open(...)` succeeded (743-745), before `return true` | `_log_tutorial_opened()` (see "Tutorial events") |
| `_on_mistakes_toggled()` (4290) | `_log_add("marks", {"on": shown})` |
| `_go_settings()` (2743), before `get_resume_state()` | `_log_add("leave", {"to": "settings"})`, then `_log_hand_over()` (both only inside the `if` that takes the resume state) |

`_can_edit()` (1975) and every `_draw*`, `_build_ui`, `_layout` function are not touched. Every `return false` of the five edit functions has a row above; an exit the table does not name logs `_log_refuse(<what>, &"other", pos)`, never nothing.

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
#                                                Menu on a fresh load of level 1 (it has a tutorial, so the log is
#                                                plan, tut_open, tut_step) with nothing done: no level_left;
#                                                the same after only an auto-pulse
# an auto-pulse fired with pacer.step()       -> pulse {auto:true}
```

In `test_rewind_smoke.gd` (level 10): after pulse, pulse, rewind the log reads `..., pulse, plan, pulse, plan, rewind {to: 2}, plan`, a refused rewind on wave 1 adds `rewind_refuse {why: "first_wave"}` on both paths (the rewind key, which reaches `rewind()`; and a real click on the disabled button, which reaches `_on_rewind_refused()`), one event each, and nothing before the rewind was cut. In `test_board_smoke.gd`'s "resume after Settings" part: the new board's log equals the old one plus `leave {to: "settings"}`, with the clock where it was; a board whose `get_resume_state()` was read and that stays in use still emits `level_left` on Menu. `test_resume_with_a_broken_log`: a resume state whose `"action_log"` is `"nonsense"`, and one without the key, each load the level (the playthrough resumed) with a log of exactly one `plan`. The debug console's jump to another level after an action: `level_left` once, with the old level's number. In `test_language_smoke.gd` (the HUD popup on level 10): the log survives and gains `lang {code: "he"}`. In `test_rotation_smoke.gd` (a flip mid-wave): the log survives and gains `flip {form: "portrait"}`; a flip with the tutorial open adds no second `tut_open`.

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
- Modify: `src/debug/debug_commands.gd` (the `telemetry fill` measuring command of Step 5; debug builds only), `tests/unit/test_debug_commands.gd` (or the file that tests the commands today)
- Modify: `src/autoload/settings_manager.gd` (only `play_data_terms`: the constant, the var at 113-117, its setter, `load_from_disk`, `_save_settings`, `_load_play_data`)
- Test: `tests/unit/test_play_report.gd` (`test_caps_turns_losses_and_layout`, line 102, expects 20 now), `tests/unit/test_play_telemetry.gd`

**Interfaces:**
- Consumes: the summary keys of Task 6 (`actions`, `actions_overflow`, `context`, `timing.waves`, `first_win`); `ActionLog.clean_event`, `KEEP_KINDS`; `SettingsManager.play_data_terms` (added by this task, see below).
- Produces (`SettingsManager`, section `play_data`, written only when set): `var play_data_terms: int = 0` (`SETTING_PLAY_DATA_TERMS`), `func set_play_data_terms(version: int) -> void` (emits `setting_changed`). A stored `detailed` with no terms key loads as 1. `load_from_disk()` resets it. In this task nothing in the game calls the setter, so no player can reach terms 2 yet: only the tests set it. (The telemetry tests build a real `SettingsManager` instance, `tests/unit/test_play_telemetry.gd:73-78`; an undeclared property cannot be set on it, so the member must exist before these tests can pass.)
- Produces (`PlayReport`):
  - `const TERMS_VERSION: int = 2`, `const MAX_TURNS: int = 20`, `const EVENTS_MAX_BYTES: int = 40_000`, `const SOLO_BODY_BYTES: int = 30_000`, `const ACTION_KEYS: Array[String] = ["events", "dropped", "context", "waves", "first_win"]`
  - `static func attempt(summary: Dictionary, detail: StringName, client_id: String, finished_at: String, terms: int = 1) -> Dictionary` — the five keys only when `detail == DETAIL_DETAILED and terms >= TERMS_VERSION`; `dropped` only when not empty; `events` only when not empty.
  - `static func fit_events(events: Variant, overflow: Variant = {}, max_bytes: int = EVENTS_MAX_BYTES) -> Dictionary` → `{"events": Array[Dictionary], "dropped": Dictionary}`: every event through `ActionLog.clean_event()` (a refused one is dropped and counted under its `k` when that is a known kind); then the budget, **in one pass**: each event is serialised once and its byte size kept; the size of the whole array is `2 + the sum of the sizes + (count - 1)` commas, so nothing is serialised again while dropping. While that size is over `max_bytes`, the oldest event whose kind is not in `KEEP_KINDS` goes (walk the list once from the front, subtract its size, count it). When no such event is left and the size is still over, the oldest events of `KEEP_KINDS` go too, counted the same way (spec 4.1 drops the others "first"), so the function always ends at or under the budget and the server never answers 400 for size. `overflow` is added to the counts. A test compares the computed size with `JSON.stringify(result["events"]).to_utf8_buffer().size()`.
  - `static func context(value: Variant) -> Dictionary` — exactly the eight keys with their types, or `{}` when any is missing or of the wrong type (then the key is not sent).
  - `static func waves(timing: Variant) -> Array[Dictionary]` — from `timing["waves"]`, at most `MAX_TURNS`, each `{wave, plan, replay, auto}` with seconds through `_seconds()`.
  - `static func strip_detail(item: Dictionary) -> void` — erases `turns` and every key of `ACTION_KEYS`. `envelope()` uses it for a batch that is not detailed.
- Produces (`PlayTelemetry`):
  - `func terms() -> int` — the player's `play_data_terms` (1 when the setting is missing).
  - `record(summary)` passes `terms()`.
  - `func record_left(summary: Dictionary) -> bool` — connected to `GameEvents.level_left`: queues the attempt only on the web, at `detailed`, with `terms() >= PlayReport.TERMS_VERSION`; never sends a count; false otherwise.
  - `send_queued()`: an entry whose attempt has `events` and whose own envelope is over `PlayReport.SOLO_BODY_BYTES` goes alone: it is taken only into an empty batch, which it then closes, and it is passed over by a batch that already holds something. **And the keepalive rule:** when the batch holds, or the candidate entry is, an attempt with `events`, the entry is not added if the candidate body would pass `KEEPALIVE_MAX_BYTES` (60,000) and the batch is not empty; the batch closes there. So attempts with events below 30,000 bytes share a batch only up to 60,000 bytes (three of 25,000 go as two and one), and `BODY_MAX_BYTES` stays the limit only for batches without events.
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
	# the events dropped are the oldest; dropped["refuse"] == 2000 - (refuse events kept);
	# the size fit_events worked with equals the real serialised size
func test_only_keep_kinds_still_fits_the_budget() -> void:
	# 2,000 events that are all plan / pulse / rewind / restart (about 500 restarts with their plans and pulses):
	# the result is <= 40_000 bytes, the newest are kept, the oldest are in dropped under their own kinds
func test_fit_events_is_one_pass() -> void:
	# the worst case above (2,000 events, about 90 KB) is fitted within 100 ms (Time.get_ticks_usec(); the loop that
	# serialises the whole list again for each dropped event takes seconds headless, a single pass a few ms)
func test_overflow_is_added_to_dropped() -> void:
func test_context_needs_all_eight_keys() -> void:
func test_waves_from_timing() -> void:
func test_envelope_strips_actions_of_an_anonymous_batch() -> void:
func test_strip_detail() -> void:

# test_play_telemetry.gd — with the recorder platform and web_override = 1, as the file does
func test_an_attempt_with_a_large_log_goes_alone() -> void:
	# queue: small A, large B (events > 30,000 bytes), small C -> first batch [A, C], second [B]; each body <= 60,000 bytes
func test_two_small_logs_share_a_batch() -> void:
func test_a_batch_with_events_stays_under_the_keepalive_limit() -> void:
	# three queued attempts whose events are about 25,000 bytes each -> two requests then one (or one, one, one),
	# never three in one; every recorded body is <= 60,000 bytes and was sent with keepalive
func test_attempts_without_events_still_batch_to_the_body_limit() -> void:
func test_downgrade_strips_actions() -> void:
	# detailed terms 2, two queued attempts with events; set anonymous -> no queued attempt has any of ACTION_KEYS or turns
func test_level_left_queues_an_incomplete_attempt_only_at_detailed_terms_2() -> void:
	# at detailed + 2: one queued attempt, outcome "incomplete", with events, and no count request;
	# at detailed + 1, at anonymous, at counts: nothing queued
func test_record_passes_the_terms() -> void:
```

The telemetry tests give the terms with the real `settings.set_play_data_terms(2)` on the node the file already builds (`_settings()`, line 73); there is no stand-in. Add `test_terms_default_and_legacy_detailed` and `test_terms_round_trip` (a new file: terms 0; a file with `share_play_data="detailed"` and no terms key: terms 1; set 2, flush, `load_from_disk()` gives 2; the key is in section `play_data`) to a new `tests/unit/test_settings_play_data.gd`.

- [ ] **Step 2: Run to see them fail** — `... run_tests.gd -- test_play_report test_play_telemetry 2>/dev/null`. Expected: failures on the missing constants and functions, and `MAX_TURNS` 40.
- [ ] **Step 3: Implement** as in Interfaces; update both `##` headers (OUTPUT gains the five keys; "Sharing turned down" names them).
- [ ] **Step 4: Run and pass** — the full unit suite and `tests/ui/test_full_game.gd`. Expected: exit 0.
- [ ] **Step 5: Measure the queue write** (spec 4.2). Add a debug-only console command `telemetry fill` (in `src/debug/debug_commands.gd`, unit-tested like the others; debug builds only) that fills the queue with 50 worst-case attempts (40,000 bytes of events each), calls `_save_queue()` ten times and prints the longest time in ms. It sends nothing (it does not call `send_queued()`), and the measurement is made **offline or against a local API**, with `share_play_data` off afterwards and the queue emptied, so no made-up attempt reaches the production database. Run it on a phone in a debug web build. **Pass: under 16 ms.** This is a release blocker (see "Release order and blockers", step 5). Note the result in the commit message. Over 16 ms: do Task 7b before any release.
- [ ] **Step 6: Commit** — `git add tests/unit/test_settings_play_data.gd* && git commit -am "Play report: events, context, waves and first_win at Detailed with terms 2 (spec 15.28)"`

---

### Task 7b (conditional): queued events in a file per attempt

Only when Step 5 of Task 7 measured 16 ms or more. Then it is part of this plan and blocks the release.

**Files:**
- Modify: `src/systems/play_telemetry.gd` (`_save_queue`, `_load_queue`, `send_queued`, `_on_setting_changed`, `delete_my_data`, the answer handler that drops sent entries; the header)
- Test: `tests/unit/test_play_telemetry.gd`

**Interfaces:**
- The queue file keeps every entry without its attempt's `events`; an entry whose attempt has events carries `"events_file": "<client id>"`. The events are written once, when the attempt is queued, to `user://telemetry_events/<client id>.json` (`events_dir` is a var, so tests use a scratch folder). `send_queued()` reads the files of the entries it takes and puts `events` back before it builds the body. An entry whose file is missing or unreadable is sent without `events`.
- A file is removed when its entry leaves the queue for any reason: sent, forgotten after a 4xx, the queue emptied (a lower level, "No" to the age, "Delete my play data"), the 50-entry cap, `strip_detail`. At `_load_queue()` every file with no entry is removed.

- [ ] **Step 1: Write the failing tests** — `test_events_live_in_their_own_file`, `test_a_sent_attempt_removes_its_file`, `test_downgrade_and_delete_remove_every_events_file`, `test_orphan_files_are_removed_at_load`, `test_a_missing_events_file_sends_the_attempt_without_events`, and the solo and keepalive tests of Task 7 unchanged and green.
- [ ] **Step 2: Run to see them fail** — `... run_tests.gd -- test_play_telemetry 2>/dev/null`.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run and pass; measure again** with `telemetry fill`. Expected: under 16 ms.
- [ ] **Step 5: Commit** — `git commit -am "Play telemetry: queued events in a file per attempt (spec 15.28, 4.2)"`

---

### Task 8: Settings — the terms, the age answer and their rules

**Files:**
- Modify: `src/autoload/settings_manager.gd` (header 35-48; constants 90-92; vars 113-117; setters 227-262; `load_from_disk` 288-290; `_save_settings` 359-364; `_load_play_data` 440-456)
- Modify: `src/ui/play_data_consent.gd:126-130` (`mode_to_ask` beside `should_ask`)
- Modify: `src/systems/play_telemetry.gd` (header; `_ready()` 190-203; `record()`, `record_left()`, `send_queued()`, `try_link()`; `_on_setting_changed()` 499-527)
- Test: `tests/unit/test_settings_play_data.gd` (made in Task 7; `tests/unit/test_autoloads.gd` has no play data test), `tests/unit/test_play_telemetry.gd`

**Interfaces:**
- Consumes: `play_data_terms` and `set_play_data_terms()` (Task 7).
- Produces (`SettingsManager`, all in section `play_data`, written only when set):
  - `var play_data_terms_seen: int = 0` (`SETTING_PLAY_DATA_TERMS_SEEN`), `func set_play_data_terms_seen(version: int) -> void` — the newest terms version a question was answered about.
  - `var play_data_age_ok: int = -1` (`AGE_UNKNOWN = -1`, `AGE_NO = 0`, `AGE_YES = 1`; a bool in the file, absent while unknown; never sent), `func set_play_data_age_ok(ok: bool) -> void`. It emits `setting_changed(&"play_data_age_ok", ok)` first; then `false` while the level is `anonymous` or `detailed` calls `set_share_play_data(PlayReport.DETAIL_COUNTS)` (the usual effect: `PlayTelemetry` empties the queue and cuts the link).
  - A stored `anonymous` / `detailed` with a stored "no" loads as `counts`; with no stored answer it loads as it is (the player is asked at the next title, and nothing goes out meanwhile, below).
  - `load_from_disk()` resets them to their defaults.
  - **Not in this task:** `set_share_play_data()` still stores every level as today. The rule that `anonymous` and `detailed` need `AGE_YES`, and the calls that store terms 2, come in Task 9, in the same commit as the cards and the texts. So at this commit the old card and the old Settings row work as before, and no player can reach terms 2.
- Produces (`PlayTelemetry`; the owner's rule: nothing that could profile a player under 16 is collected at any time):
  - `func age_ok() -> bool` — `play_data_age_ok == AGE_YES` on the settings node.
  - **Nothing goes out under a number while the age is not "Yes".** `record()`, `record_left()`, `send_queued()` and `try_link()` do nothing and return false while `PlayReport.sends_attempts(detail())` and `not age_ok()`: no attempt is queued, sent or linked. This covers the start too: today `_ready()` sends the queue and links the sign-up before the title can ask (`play_telemetry.gd:200-203`). `send_count()` is not changed (a count has no number). What was queued before stays in the queue file, unsent, until the answer: "Yes" sends it (on the `play_data_age_ok` change: `send_queued()`, `try_link()`), "No" empties it.
  - **"No" deletes what was already sent.** On `setting_changed(&"play_data_age_ok", false)` it calls the existing `delete_my_data()`: the queue is emptied, `DELETE /api/testers/<id>` goes out for every tester id this browser ever sent, and the tester id is renewed. When nothing was ever sent, no request is made. Off the web only the queue is emptied, as today.
- Produces (`PlayDataConsent`):
  - `const MODE_NONE: StringName = &""`, `MODE_CHOICES = &"choices"`, `MODE_AGE = &"age"`, `MODE_TERMS = &"terms"`
  - `static func mode_to_ask() -> StringName` — off the web `MODE_NONE`; never asked → `MODE_CHOICES`; level `anonymous` or `detailed` with the age unknown → `MODE_AGE`; level `detailed` with `play_data_terms < 2` and `play_data_terms_seen < 2` → `MODE_TERMS`; else `MODE_NONE`.
  - `should_ask()` is unchanged in this task (Task 9 switches it to `mode_to_ask() != MODE_NONE` together with the cards).

- [ ] **Step 1: Write the failing tests** (scratch `settings_path` + `load_from_disk()` first, as CLAUDE.md says):

```gdscript
# test_settings_play_data.gd
func test_terms_seen_and_age_round_trip() -> void:
	# set terms_seen 2, age yes; flush; load_from_disk -> the same; the keys are in section play_data
func test_age_unknown_writes_no_key() -> void:
func test_stored_detailed_with_age_no_loads_as_counts() -> void:
func test_age_no_moves_a_results_or_detailed_player_to_counts() -> void:
	# and setting_changed(&"play_data_age_ok", false) is emitted before the share change
func test_mode_to_ask() -> void:
	# web_override = 1: never asked -> choices; anonymous + age unknown -> age; detailed + age yes + terms 1 -> terms;
	# detailed + age yes + terms 2 -> none; counts -> none; web_override = 0 -> none
func test_keep_is_not_asked_again() -> void:
	# detailed, age yes, terms 1, terms_seen 2 -> mode_to_ask() == MODE_NONE

# test_play_telemetry.gd (recorder platform, web_override = 1)
func test_nothing_goes_out_while_the_age_is_unknown() -> void:
	# a stored detailed with a queue file of two attempts and a sign-up token, age unknown: after _ready() the recorder
	# saw no attempt request and no link request; record() and record_left() return false and queue nothing;
	# send_count() still sends; set_play_data_age_ok(true) -> the two attempts go and the link is tried
func test_age_no_moves_to_counts_and_empties_the_queue() -> void:
	# detailed + terms 2 + age yes with two queued attempts; set_play_data_age_ok(false)
	# -> share_play_data == counts, queued_count() == 0
func test_age_no_deletes_what_was_sent() -> void:
	# detailed, age yes, one batch answered 200 under tester T; a stored older id U in the sent list;
	# set_play_data_age_ok(false) -> the recorder saw DELETE /api/testers/T and DELETE /api/testers/U,
	# get_tester_id() is a new id, and no attempt or link request follows
func test_age_no_with_nothing_sent_asks_the_server_nothing() -> void:
```

- [ ] **Step 2: Run to see them fail** — the unit suite filtered to the touched files. Expected: failures on the missing members.
- [ ] **Step 3: Implement.** Update every existing telemetry test that expects an attempt, a link or a queue entry at `anonymous` or `detailed` to give the age first (`test_play_telemetry.gd`'s helper at line 87 and the direct calls listed by `grep -n "set_share_play_data" tests`), and the smoke tests that expect a request (`test_settings_tabs_smoke.gd:636` on). Update both `##` headers.
- [ ] **Step 4: Run and pass** — the full unit suite; `test_menus_smoke.gd`, `test_settings_tabs_smoke.gd`, `test_shell_smoke.gd`, `test_language_smoke.gd`, `test_rotation_smoke.gd`, `test_full_game.gd`. Expected: exit 0 each.
- [ ] **Step 5: Commit** — `git commit -am "Settings: the Detailed terms version and the 16-and-over answer (spec 15.28)"`

At this commit the old card and the old Settings row still store every level, and nothing asks the age yet, so a build made from it would send no attempt at Results only or Detailed (the sender waits for a "Yes" that no screen can give). That is safe (less is sent, never more, and never a new key), but it is not a release: Task 9 follows before any build.

---

### Task 9: The questions and the texts, in seven languages

**Files:**
- Modify: `src/ui/play_data_consent.gd` (header; `BODY` 94; `CHOICE_DESCRIPTIONS[2]` 103-107; `should_ask` 126; `_ready` 139-152; `answer` / `cancel` 160-175; `_build` 194-255; `_link_focus` 257)
- Modify: `src/menus/title_screen.gd:206-213, 245-252, 1048` (the card may follow itself: age, then terms)
- Modify: `src/ui/accessibility_settings.gd:263-270` (texts), `:1269-1299` (the Progress page), `:2559-2586` (`_on_share_selected` asks the age and stores the terms)
- Modify: `src/autoload/settings_manager.gd` (`set_share_play_data`: the age rule; header)
- Modify: `deploy/site/scripts/build-site.sh:26-43` (the two-way check), `deploy/site/test/landing.test.ts`
- Modify: `locale/{nl,he,ru,pl,rm,uk}.json`
- Modify: `screens/shots.gd:362-367` and `tests/i18n_pseudo.gd:428-432` (new states `title_age`, `title_terms`), CLAUDE.md's shot names
- Test: `tests/ui/test_shell_smoke.gd` (`_test_consent()`, line 1514: where the card's answers are driven today), `tests/ui/test_menus_smoke.gd` (the fit passes only, lines 520-547), `tests/ui/test_settings_tabs_smoke.gd`, `tests/ui/test_rotation_smoke.gd`, `tests/unit/test_settings_play_data.gd`, `tests/unit/test_i18n.gd`

**Interfaces:**
- Consumes: Task 8's `mode_to_ask()`, setters and constants; Task 7's `set_play_data_terms()`.
- Produces (`SettingsManager`): `set_share_play_data(level)` refuses `anonymous` and `detailed` with a warning unless `play_data_age_ok == AGE_YES` (`off` and `counts` never need an answer). It lands here, with the cards that can give the answer, so no commit has a card whose buttons silently do nothing.
- Produces (the only two places that store terms 2, both showing the new text): `accessibility_settings._on_share_selected()` and `PlayDataConsent.answer()` call `set_play_data_terms(PlayReport.TERMS_VERSION)` and `set_play_data_terms_seen(PlayReport.TERMS_VERSION)` **before** `set_share_play_data()`, so the sender sees the terms when the level changes; `answer_terms(true)` stores them too.
- Produces: `PlayDataConsent.new()` reads `mode_to_ask()` when it is built, or takes `mode` set before it enters the tree; `var mode: StringName`; `answer(choice: StringName)` as today in `MODE_CHOICES`; `func answer_age(ok: bool) -> void`; `func answer_terms(share_new: bool) -> void`; `signal answered(choice)` still fires once per card. `title_screen.show_consent(mode: StringName = &"") -> PlayDataConsent`; after `answered` the title asks `mode_to_ask()` again and opens the next card when there is one.

**Behaviour**
- `MODE_CHOICES`: the three buttons. Pressing "Share results only" or "Share detailed play" while the age is unknown turns the same card into the age question, remembering the choice; "Yes" stores the age and then that choice (with terms 2); "No" stores the age and returns to the three buttons, the two now disabled with the tooltip and `accessibility_description` "For players aged 16 and over", focus on "Level counts only". With a stored "No" the card opens that way.
- `MODE_AGE` (a player already at Results only or Detailed): title "Are you 16 or older?", buttons "Yes" and "No", focus on "No", Escape is "No". "No" moves the player to Level counts only, deletes what this browser sent before (Task 8: `PlayTelemetry` runs the "Delete my play data" path) and says both: the existing "Play data: %s." announcement, then text 16. The same holds for a "No" given in Settings by a player who was at Results only or Detailed.
- `MODE_TERMS`: title text 15; the body is text 4, then text 1 (the whole new Detailed description, so "Share everything" is a yes to the full words, not only to the one-line summary), then text 3; buttons "Share everything, with the new data" (terms 2, terms_seen 2) and "Keep what I share now" (terms stay 1, terms_seen 2; focus here; Escape chooses it).
- Order on the title: age first, then terms.
- Settings, Progress: choosing Results only or Detailed while the age is unknown opens a question in the row (the `_build_confirmation` pattern of Reset progress, `accessibility_settings.gd:1294`): "Are you 16 or older?", "Yes" / "No", focus on "No". "No" puts the option back, stores the age, and disables the two items (`set_item_disabled`, tooltip "For players aged 16 and over"). A player at Detailed with terms 1 sees one more sentence in the row's help (below); picking Detailed again stores terms 2.
- Every card keeps the FIT rules of the header: at most `view.x - 32` wide upright, buttons 44 px, the body scrolls inside the card only where the header already allows it. If the longer Detailed text cannot fit 960x540 at font scale 2.0 without the body scrolling, the body may scroll there too: change the measurer's rule for `title_consent` in `screens/shots.gd` and write the reason next to it (spec 4.4).

**The English keys, exactly** (each one catalog key; from the spec unless marked *derived*):

1. `CHOICE_DESCRIPTIONS[2]` (the spec's text with the additions of decision 15 and of the final repair, see "Rulings", so that the words name everything that is sent; `tests/unit/test_action_log.gd` ties it to `ActionLog.KINDS`): `Sends the level counts and the same as results only, plus what you placed on each wave and what each wave collected and lost, and everything you do on the board in each try: every operator you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show or hide your mistakes, each time you open Settings and each change of language or of upright or landscape, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, the small layout, text size, whether the device is touch only, reduced motion and the timer setting. A try you leave for the menu is sent too. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.`
2. `BODY`: `Level counts only: each finished level adds one to a shared tally (level, win or which loss, stars, first win, game version, day), with no number, so it cannot be traced to you. Results only adds scores, times and more, under a random number. Detailed adds everything you do on the board, with its time, linked to a sign-up. Turn it off in Settings, Progress.`
3. `Full details: equilibrium.solorpunk.com/#privacy` (the card's last line, its own Label under the body inside the same scroll; and the last line of the Share play data row's help)
4. `New in Detailed: every action on the board with its time, and your language and display settings.`
5. `Share everything, with the new data`
6. `Keep what I share now`
7. `Are you 16 or older?`
8. `Yes` and `No` (add them to a catalog only where `i18n_extract.gd` reports them missing)
9. `For players aged 16 and over`
10. `SHARE_HELP` (*derived*: today's text with its Detailed clause replaced by text 1's wording): `What the web version sends to the test server. Level counts only: one added to a shared tally for each finished level (level, win or which loss, stars, first win, game version, day), with no number and nothing to trace back to you. Results only: the level counts, plus each level's result (win or which loss, stars, score, chaos, particles lost), waves played, tries, hints, rewinds, times, when you finished, the game version and your browser type, under a random tester number, never linked to a sign-up. Detailed: the same as results only, plus what you placed on each wave and what each wave collected and lost, and everything you do on the board in each try: every operator you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show or hide your mistakes, each time you open Settings and each change of language or of upright or landscape, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, the small layout, text size, whether the device is touch only, reduced motion and the timer setting. A try you leave for the menu is sent too. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.`
11. `SHARE_HELP_DESKTOP` (*derived*): `Only the web version sends play data. There it sends nothing, level counts only, your results, or also everything you do on the board with its time.`
12. `DELETE_HELP` (*derived*; spec 4.6 "the texts say so"): `Deletes everything this browser sent to the test server and starts a new tester number. Sharing stays as chosen above. Level counts carry no number, so they cannot be found or deleted. What was already added to the published totals carries no number either and cannot be taken out. Your new play data is not linked to your sign-up until you pick Detailed again.`
13. (*derived*) `You kept the earlier Detailed. Pick Detailed again to add the new data.` (the row's help, only at Detailed with terms 1)
14. (*derived*, announcements) `%s %s Two choices: %s, %s.` (the terms card: title, body, the two buttons) and `%s Two choices: %s, %s.` (the age card)
15. (*derived*) the terms card's title: `New in Detailed`
16. (*derived*, the announcement after "No" from a player who was at Results only or Detailed) `What this browser sent before is being deleted.`

The "Results only" texts (`CHOICE_DESCRIPTIONS[1]`, its clause in `SHARE_HELP`) are **not** changed: Results only play is in no published total (Task 3), so its words need not name the publication. That its rows are now deleted after 3 months is said on the site's Privacy page (Task 10) and not in the game; see "To confirm with the owner", item 1.

The translations say exactly what the English says about the data (15.21). Proper names and the address stay as they are.

- [ ] **Step 1: Write the failing smoke passes.**

The answer passes go in `test_shell_smoke.gd`, in `_test_consent()` beside the existing ones; `test_menus_smoke.gd` keeps only the fit passes. **Before `PlayTelemetry.web_override = 1`** in each smoke file that answers a card (`test_shell_smoke.gd`, `test_rotation_smoke.gd`): take Main's `"PlayTelemetry"` child, call `use_platform(recorder)` and set `queue_path` to a scratch file, exactly as `test_settings_tabs_smoke.gd:636-643` does; without it the answers run the real `Platform` and rewrite the player's `user://telemetry_queue.json`. At the end: remove the scratch file, set `web_override` back to -1, and assert the recorder saw no attempt request (a DELETE after "No" is expected only in the pass that sent something first). With scratch settings:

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
# a stored anonymous, age unknown, "No" -> counts, announced with "Play data: Level counts only." then text 16
# a stored detailed, age unknown, the title is open: the recorder has seen no attempt and no link request yet
# fit of the terms card with text 4 + text 1 + text 3: the body scrolls inside the card where the header allows it
# fit: each of the three cards at 1280x720 and 960x540, font scales 0.8-2.0, both contrast modes (the file's own fit helper)
```

In `test_settings_tabs_smoke.gd`: picking Detailed with the age unknown opens the question in the row; "No" puts the option back and disables items 2 and 3; "Yes" stores detailed with terms 2; at Detailed with terms 1 the help ends with text 13 and picking Detailed again stores terms 2; the row's help ends with text 3. In `test_rotation_smoke.gd`: the age card and the terms card survive a flip (`reload_params()` gives `{"consent": true}` and `mode_to_ask()` finds the same mode); 360x560 at font 2.0 fits.

- [ ] **Step 2: Run to see them fail** — `$GODOT --headless --path . --script res://tests/ui/test_menus_smoke.gd 2>/dev/null`. Expected: FAIL at the first new assertion.
In `test_settings_play_data.gd`: `test_results_and_detailed_need_age_yes` (age unknown: `set_share_play_data(&"detailed")` warns and stays off; age yes: it is stored; `counts` and `off` never need an answer). Every smoke test that picks Results only or Detailed sets the age to yes in its setup from this task on.

In `deploy/site/test/landing.test.ts`: `build-site.sh checks the game's consent text and the Privacy text against each other` (the script's text has both directions, below).

- [ ] **Step 3: Implement the cards and the Settings row** as in Behaviour, the age rule in `set_share_play_data()` and the two terms calls; `should_ask()` becomes `mode_to_ask() != MODE_NONE`. Every text through `I18n.t()` with a literal or a `const` (so `tests/i18n_catalog.gd` resolves it). Update both `##` headers.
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

- [ ] **Step 6: The build's two-way check** (`deploy/site/scripts/build-site.sh`, beside the `require_game` lines at 26-43). Nothing else enforces that the game's new English and the site's Privacy text ship together; Task 10 may be done by another session.
  - When `src/ui/play_data_consent.gd` contains `Are you 16 or older?`, `docs/landing/index.html` must contain `The test is for players aged 16 and over` and `/api/public/totals.csv`; else exit 1 with `build-site: the game asks the age and names the published totals, but the Privacy text does not (docs/landing/index.html). Build with Task 10 of the action recording plan.`
  - When the page contains `The test is for players aged 16 and over`: `require_game "src/ui/play_data_consent.gd" "Are you 16 or older?"` and `require_game "src/systems/play_report.gd" "TERMS_VERSION"`.
  From this commit until Task 10 lands, the site cannot be built: that is the point. `cd deploy/site && npm test` passes (the test reads the script's text).

- [ ] **Step 7: Commit** — `git add src locale screens tests deploy/site CLAUDE.md && git commit -m "Play data: the new Detailed text, the second question and the age question, in seven languages (spec 15.28)"`

---

### Task 10: The landing page's Privacy section

This is the text of spec 4.5. If the landing session owns `docs/landing/index.html` at that moment, hand it this task unchanged; it must land in the same release as Task 9 (Task 9's check in `build-site.sh` refuses a site build that has one without the other).

**Files:**
- Modify: `docs/landing/index.html:585-623` (`<section id="privacy">`)
- Modify: `deploy/site/test/fixtures/privacy.txt`, `deploy/site/test/landing.test.ts:499-545`, `deploy/site/scripts/build-site.sh` (the guard)

**The English, exactly** (other `dd`s stay as they are):

- "The test list", first `dd`: `This page no longer takes sign-ups. If you signed up before, the button "Take me off the test list" shows here, in the browser you signed up with, and removes your sign-up and the play data linked to it.`
- "Three levels", the Detailed `dd`: `Detailed: the level counts and the same as Results only, plus what you placed on each wave, how many particles were collected, the chaos after each wave, and where particles were lost. It also sends everything you do on the board in each try: every operator you pick, place, move, turn or remove, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, in order, with the time of each to the half second and whether you used touch, a mouse or keys. And the game's language, upright or landscape, whether the small layout is used, text size, whether the device is touch only, reduced motion, the timer setting, whether the tutorial was opened, and how long you planned each wave and watched its replay. If you leave a level for the menu before it ends, that try is sent too, marked incomplete. Closing the tab sends nothing.`
- New block, `dt` `Age`: `The test is for players aged 16 and over. Before the game offers Results only or Detailed it asks "Are you 16 or older?". The answer stays on your device and is never sent. If you are younger you can play the whole game: only Off and Level counts only can be chosen, and nothing is kept under an id. Until you answer, the game sends nothing under an id. If you answer No after you shared Results only or Detailed, the game moves you to Level counts only and asks the server to delete everything this browser sent.`
- New block, `dt` `How long`: `Everything kept under a random id (Results only and Detailed) is kept for 3 months and then deleted.` and `Play shared at Detailed is also added to totals, up to a month before it is deleted: counts and sums per month, level, game build, language, input kind and screen form, with no id and no time finer than the month. Results only play is never added to them, and neither is anything sent before the game showed the text that says so. A group that fewer than 5 testers added to is merged into a wider one or left out, so no row can be about one person. The totals are in the public domain (CC0), free for anyone to use, with no conditions:` followed by links `totals.csv` (`/api/public/totals.csv`) and `totals.json` (`/api/public/totals.json`), then `The JSON file describes each column.`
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
const PLACEHOLDER = /\[\[DATA (HOLDER|LOCATION)/;      // the same pattern as the script's grep -E
test("build-site.sh refuses a page that still has a placeholder", () => {
  /* the script's text contains  grep -nE '\[\[DATA (HOLDER|LOCATION)'  and the message */
  expect(PLACEHOLDER.test(page)).toBe(true);                         // today: the three are there
  const filled = page.replace(/\[\[DATA [^\]]*\]\]/g, "x");
  expect(PLACEHOLDER.test(filled)).toBe(false);                      // once they are filled in, the guard passes:
  expect(filled.includes("[[")).toBe(true);                          // the page's script keeps its own "[[" (line 1753)
});
```

- [ ] **Step 2: Run to see them fail** — `cd deploy/site && npm test`. Expected: the four tests fail.
- [ ] **Step 3: Edit the section** and add to `build-site.sh`, before the export: stop with exit 1 and the message `privacy text: [[...]] placeholders are not filled in` when `grep -nE '\[\[DATA (HOLDER|LOCATION)' docs/landing/index.html` finds a line. The guard looks for the placeholder form only, never for a bare `[[`: the page's inline script already has `[[1, 1], [2, 0.3], [3, 0.1]].forEach(` (line 1753), and a bare test would refuse every build for ever. The page's one inline script is not touched (its sha256 in the build stays valid); the existing contrast and structure tests must still pass.
- [ ] **Step 4: Run and pass** — `npm test`. Expected: all pass.
- [ ] **Step 5: Commit** — `git commit -am "Landing: the Privacy text for action recording, 16 and over, 3 months, public totals (spec 15.28)"`

---

### Task 11: Docs and the build number

**Files:**
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new `### 15.28 Action recording`, after 15.27 at line 1008 on; a line in 15.21 that 15.28 extends it)
- Modify: `CLAUDE.md` (the "Play data" bullet; a new "Action recording (spec 15.28)" bullet; the Commands block), `services/equilibrium-api/README.md` (the Privacy part, read as a whole once more), `project.godot:14` (`config/version`)
- Modify: `docs/superpowers/specs/2026-11-20-action-recording-design.md` (Status line: implemented by this plan; the decisions listed under "Decisions made in this plan")

- [ ] **Step 1: 15.28** — a ruling in the main spec's style, about 15 lines: the log and its lifetime, the event table by reference to `action_log.gd`'s header, 1-based `w`, the limits, what is sent and when (Detailed, terms 2), leaving a level, the age rule (nothing under a number before "Yes"; "No" deletes what was sent), retention and totals (which attempts are summed, the `RETENTION_START` switch, when a month is summed, the within-month `pulses_to_first_win`), the order of release, and the decisions below.
- [ ] **Step 2: CLAUDE.md.** "Action recording" bullet: `ActionLog` is pure and fed only by the board's one-line `_log_*` calls; a new board action adds its event code to `ActionLog.KINDS` / `SHAPES`, to the server's schema and to `measures.js` together; a new refusal gets a `why` code where it is decided; new per-board state that must survive Settings goes through `get_resume_state()`; tests read `board.get_action_log()`. "Play data" bullet: terms, the age answer (the sender waits for "Yes"; "No" runs the delete path), `level_left`, the five new keys, the solo batch and the keepalive rule for batches with events, 3 months, `DELETE /signup`, and that only Task 9's two places store terms 2. Commands: `test_action_log`, and the `shots.gd` names `title_age`, `title_terms`.
- [ ] **Step 3: Raise `application/config/version`** to `0.26.0` (the build is what separates the old look from the new in every measure).
- [ ] **Step 4: Run everything once** — the full unit suite, `verify_levels.gd`, `hint_player.gd`, every smoke test named in CLAUDE.md, `i18n_extract.gd`, `i18n_pseudo.gd`, `npm test` in `services/equilibrium-api` and `deploy/site`. Expected: exit 0 everywhere.
- [ ] **Step 5: Commit** — `git commit -am "Docs: spec 15.28, CLAUDE.md and the API README for action recording; build 0.26.0"`

---

## Release order and blockers

1. **The owner confirms first** ("To confirm with the owner", below). Items 1-4 there change what Tasks 3, 8, 9 and 10 build, so they are answered before step 2, not after it.
2. **Server next.** Deploy the API (Tasks 1-3) and the Worker (Task 3), **without** `RETENTION_START`: nothing is summed and nothing is deleted yet. Check `GET /api/public/totals.json` answers `{"license":"CC0-1.0",...}` with no rows. Check that a detailed attempt with `events` is stored: send one by hand under a **new** tester id with the build string `check`, see it with `scripts/report.mjs attempt <id>` and `SELECT count(*) FROM attempt_actions`, then end the check with `DELETE /api/testers/<id>` and see the count back at 0. No made-up row stays in the database.
   From this deploy on, "Take me off the test list" also deletes the linked play data, while the page says until step 3 that it removes the sign-up. More is deleted than the page says, never less; accepted for the days between the two steps.
3. **Then the game and the landing page together** (Tasks 4-11), as one site build. In the same hour, set `RETENTION_START` on the API to that day's date and restart it: from then on rows older than 3 months are deleted, and attempts created from that day on, sent at Detailed under the new text, are summed. Rows from before that date are deleted at 3 months and never published.
4. **Blockers for step 3** (the owner supplies them; nothing in this plan invents them):
   - **Who holds the data** (spec 7.5): a name and a contact address, for `[[DATA HOLDER: name]]` and `[[DATA HOLDER: contact address]]`.
   - **Where the data sits** (spec 7.7): whether the Railway database is outside the EU, for `[[DATA LOCATION]]`.
   `build-site.sh` refuses to build while one of these placeholders is on the page (Task 10). That stops **every** site build made from a commit that has Task 10, also one for an unrelated landing or game change, until the two facts are in. So merge Task 10 to the branch that site builds are made from only when they are supplied, or build other changes from a commit before it.
5. **Blocker: the queue write** (Task 7, step 5; spec 4.2). Measured on a phone in a debug web build, offline or against a local API: `_save_queue()` with 50 worst-case attempts under 16 ms. Over that, Task 7b is done and measured before step 3.

## To confirm with the owner

Each has a default that this plan builds; a different answer changes the named tasks.

1. **Whose play goes into the public totals.** Built: only play shared at Detailed under the new text (decision 14). "Results only" play and Detailed play under the earlier text are deleted after 3 months and never published, because their words never named publication (the spec's first anti-goal). The owner's decision 1 reads as "everything is summarised and published". To publish Results only play too, its texts must say so (`CHOICE_DESCRIPTIONS[1]`, the Results only clause of `SHARE_HELP`, all seven catalogs), players already at Results only must be asked again, and each batch must carry the terms it was sent under so the server can leave the old ones out: a change to Tasks 1, 3, 7, 8 and 9.
2. **The 3 months for Results only** are applied (the reading in spec 7.1) and said on the site's Privacy page, not in the game's Results only text. Deleting sooner than a player was told is the harmless direction; the owner may still want one sentence in the game.
3. **An under-16 answer after sharing** (decision 16): "No" deletes everything that browser sent, and the game sends nothing under a number until the age is answered. One limit: play that was already added to a published total (a Detailed player, at least 2 months after the release, who only then answers "No") cannot be taken out, because the totals hold no number. The first "No" a returning player can give is at the first title after the update, long before any of their play is summed.
4. **When a month is summed** (decision 8): on the day its first day turns 3 months old, so an attempt from the end of that month enters the totals when it is about 2 months old, and from then on "Delete my play data" cannot keep it out. The game's text says "before that it is added to totals"; the Privacy page says "up to a month before it is deleted". The alternative (sum a month only when its last day is 3 months old) keeps the deletion right for the full 3 months but lets rows live up to 4 months, which contradicts "3 months".
5. **The two additions to the spec's Detailed text** (decision 15) and the terms card showing the whole Detailed description (decision 18).
6. **The age answer is final on the device** (decision 6).
7. The wording of the texts marked *derived* in Task 9 (decision 13).

## Decisions made in this plan (where the spec left a choice or was unclear)

1. **`w` and `rewind.to` are 1-based**, like `turns[].wave`.
2. **Reason codes:** `locked, dialog, outside, occupied, blocked, no_stock, unavailable, nothing_selected, no_operator, other`. A Barrier, Emitter or Observer cell is `blocked`; which one it was is in `on`.
3. **The input kind** is kept by the board (an `_input()` in the helper block), not by `InputMode`, which cannot tell touch from mouse.
4. **Events past 2,000** are counted per code and sent in `dropped`, together with those dropped for the byte budget.
5. **"Not shown again" against `should_ask()`** (spec 4.4 says both): a third setting, `play_data_terms_seen`, records that the second question was answered, so "Keep what I share now" is final; Settings then says "Pick Detailed again to add the new data".
6. **The age answer is asked once and is final on that device** (focus and Escape are "No", as the spec says). There is no way to change it in the game; the owner may want one.
7. **Leaving a level** is sent only when the log holds at least one player action, through a new `GameEvents.level_left`; it is not counted as an attempt in the save and sends no anonymous count. `attempt_no` is the number the try would have had.
8. **Totals and "groups of five in that month"** (4.3 says a daily job sums what is older than 3 months; 4.6 counts testers per month, which a daily slice cannot do): a calendar month is summed once, on the day its first day turns 3 months old, while all of its rows still exist; rows are still deleted day by day at 3 months. Nothing lives longer than 3 months. The cost: an attempt from the end of a month enters the totals when it is about 2 months old, and from then on "Delete my play data" cannot keep it out; the Privacy text says "up to a month before it is deleted" (Task 10), and the owner is asked ("To confirm with the owner", item 4). A key still under 5 testers after language, input kind and form are folded is added to no total.
9. **"Older than 3 months"** is measured on the server's `created_at` (a client clock cannot move it), in calendar months, UTC.
10. **`DELETE /signup`** deletes the linked tester's rows but does not mark the id as deleted, so later play in that browser is stored again, unlinked.
11. **The daily job** runs inside the API process (at start, then every 24 hours); the public files are API routes cached by the Worker. No new service.
12. **The export** is `scripts/measures.mjs`, Node, reading the database directly; one row per build, language, input kind and form.
13. **Texts marked *derived* in Task 9** (Settings help, desktop line, delete help, the "kept the earlier Detailed" sentence, three announcements, the terms card's title) are worded here because the spec says "the same change" or gives no wording; the owner may reword them before translation.
14. **Only play under the new text is published, and nothing before the texts are live.** The totals take an attempt only when it has an `attempt_actions` row (so: Detailed, terms 2) and was created on or after `RETENTION_START`. Everything else under a tester number is deleted at 3 months, unpublished. The job is off until the owner sets `RETENTION_START` at the game's release. The spec's 4.6 says "an attempt"; its first anti-goal decides which.
15. **The Detailed text names everything that is sent.** `context` keeps `compact` and `touch_only` (spec 4.2), so texts 1 and 10 gain "the small layout" and "whether the device is touch only", and "A try you leave for the menu is sent too." (owner's decision 3). The per-wave times and whether the timer fired a pulse are covered by "every pulse" and "the time of each"; the Privacy page spells them out.
16. **Age.** While a player is at Results only or Detailed and has not answered "Yes", `PlayTelemetry` sends, links and queues nothing under a number. A "No" from such a player runs the existing "Delete my play data" path as well as the move to Level counts only. The spec's 4.4 says only "unsent attempts dropped, the link cut"; the owner's words are that nothing that can profile an under-16 is collected at any time.
17. **Three small readings of spec 4.1 and 4.4.** `remove.how` is optional in the schema and left out by a direct `remove_operator_at()` call (the debug console, a test), which has no input path; every player path gives it. `tut_step.step` is the tutorial's own 0-based index (the one `open_tutorial(step)` and the resume state's `tutorial_step` use), while `w` and `rewind.to` are 1-based wave numbers. The age question is asked when the player presses "Share results only" or "Share detailed play" (or picks one in Settings), before the choice is stored, not before the card shows the buttons: a player who wants Level counts only is never asked their age.
18. **The terms card** shows the one-line summary (text 4) and under it the whole new Detailed description (text 1) and the link, so "Share everything, with the new data" is a yes to the full words.
19. **More than one-line calls on the board** (spec 5 allows one-line calls and one helper block): `remove_operator_at(pos, how = "")`, `hide_hint(by = "auto")`, `skip_replay(by_player = true)` and `_remove_target(how = "key")` gain an optional trailing argument; the combined guard of `rotate_operator_at` is split into two `if`s so each refusal has its code; the helper block has an `_input()` (decision 3). Expected merge conflicts with the Dark Stage branch are named under "Global Constraints".
20. **Two guards in `build-site.sh`.** Task 9's two-way check (the game's new consent text and the Privacy text only together) and Task 10's placeholder guard (the form `[[DATA ...]]` only). Both stop every site build, also for unrelated changes, until Task 10 is in and the owner's two facts are supplied.
21. **The public files:** the JSON carries `license: "CC0-1.0"` and a description per column; the Worker answers `/api/public/*` from its edge cache (`caches.default`, `waitUntil`) and falls back to a plain proxy where either is missing.
22. **`first_wins` and `pulses_to_first_win` in the totals** are within-month sums (Task 3); the three-month value of measure 6 is in the export of Task 2 only.
23. **`KEEP_KINDS` are dropped last, not never:** a log of only `plan` / `pulse` / `rewind` / `restart` over the byte budget loses its oldest ones, counted in `dropped`, so an attempt always fits and is never refused for size.
24. **A resume whose log cannot be read** starts a new log with one `plan`; the playthrough itself resumes as before.
25. **`has_player_action()`** is a fixed list of the player's own events (Task 4); a tutorial that opened by itself, an auto-pulse and a hint closed by the game do not make a left level an attempt.

## Rulings after the owner's answers (2026-11-20)

These override the text above where they differ.

- **The owner's answer on the plan:** the defaults of "To confirm with the
  owner" items 1 to 3 are built as written (only Detailed play under the new
  text is published; a month is summed when its first day is 3 months old;
  "No" to the age question deletes what that browser sent).
- **The age answer can be given again** (item 6 there; the plan had it final).
  In Settings, Progress, pressing the disabled "Results only" or "Detailed"
  option after a "No" opens the question again; "Yes" then stores the answer
  and the chosen level. Task 8 owns the rule (`set_play_data_age_ok()` may go
  from false to true), Task 9 the Settings behaviour and its smoke test. Cost
  if wrong: a child can change the answer, which they could do in any case,
  since the game cannot check an age.
- **Where the data sits (spec 7.7), read from Railway on 2026-11-20:** the
  database and the API both run in `europe-west4` (the Netherlands), inside
  the EU. `[[DATA LOCATION]]` becomes: "The play data is stored in the
  European Union (the Netherlands), on servers run for us by Railway. The site
  is delivered by Cloudflare." Task 10 writes that sentence, not a
  placeholder.
- **Who holds the data (spec 7.5):** the owner allows a holder that is not a
  person's name. `[[DATA HOLDER: name]]` becomes "the Equilibrium playtest
  (solorpunk.com)". A contact address is still needed, because a player must
  be able to ask for a copy, a correction or a deletion:
  `[[DATA HOLDER: contact address]]` stays a placeholder until the owner names
  a mailbox (a role address such as privacy@solorpunk.com is enough). It is
  the one remaining release blocker of this kind.
- **Status (2026-11-21).** Implemented on branch `action-recording` as build
  **0.27.0** (0.26.0, which Task 11 names, was taken by Dark Stage). The
  checkboxes above were not kept up to date. Task 7b was needed and is done:
  queuing one attempt took 41-44 ms on a desktop Mac with the events in the
  queue file and 2.7-3.0 ms with them in a file of their own. Still open
  before release step 3: the holder's contact address, and blocker 5, the
  queue write measured on a phone in a debug web build (`telemetry fill`,
  under 16 ms).
- **Settings after a "No"** (refines the ruling above): a disabled
  `PopupMenu` item cannot be pressed, so the two items stay enabled, the
  row's visible help says "For players aged 16 and over", and picking one
  asks again. On the title's card the two buttons are disabled and the card
  shows that sentence. Escape on the age question is "No" in both places.
- **Actions before the yes are not sent.** A board resumed after the player
  agreed in Settings during a level (Detailed, terms 2, "Yes" to the age
  question) starts a new log with one `plan`, as in decision 24.
