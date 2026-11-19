# Anonymous Level Counts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every finished web attempt, unless the player chose Off, adds 1 to an anonymous daily total on the test server; the title card's lowest choice becomes "Level counts only".

**Architecture:** A new sharing level `counts` sits between `off` and `anonymous`. The pure `PlayReport.count()` builds a five-field payload; `PlayTelemetry` fires it once per `level_finished` with no queue and no retry. The API upserts it into `level_counts` (day, build, level, outcome, stars, first_win → n) and reports it at `/admin/counts`.

**Tech Stack:** Godot 4.6 GDScript (pure RefCounted + Node), Node 22 + Hono + Postgres (pg-mem in tests, vitest), Cloudflare Worker (unchanged code).

**Spec:** `docs/superpowers/specs/2026-11-19-anonymous-level-counts-design.md` (extends spec 15.21 of `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`).

## Global Constraints

- A count carries exactly `{level (1-25), outcome ("win"/"overload"/"stasis"/"incomplete"), stars (0-3), first_win (bool), build (1-40 chars)}`. No tester id, no time, no browser type, nothing else; the server refuses extra keys.
- The server stores only aggregates; never a row per count, never an address, never a time finer than the UTC day.
- `PlayReport.DETAIL_LEVELS` = `[off, counts, anonymous, detailed]`, in that order. Default `off` until the question is answered; a stored `off` stays `off`.
- Card buttons, least to most: "Level counts only", "Share results only", "Share detailed play"; focus starts on "Level counts only"; Escape / back = counts.
- Settings labels: "Off", "Level counts only", "Results only", "Detailed".
- Web only (`PlayTelemetry.is_web()`); desktop sends nothing.
- No test sends anything (recorder platform, `web_override`).
- The card must still fit 960x540 and 1280x720 at font scales 0.8-2.0, both contrast modes, without scrolling.
- Never edit `addons/`. No `class_name`. Static typing everywhere. `##` header comments kept current.

## Review Focus

1. **`counts` treated as "sharing attempts".** Several places test `!= DETAIL_OFF` to mean "sends attempts" (`play_telemetry.gd` `record()`, `send_queued()`, `_on_setting_changed()`; `settings_manager.gd` save). At `counts`, no attempt may be queued, sent or linked. Pinned in Task 3.
2. **Going down from Results/Detailed to `counts`.** Must behave like going to Off for the queue (emptied) and like going below Detailed for the link (`_unlink()`). Pinned in Task 3.
3. **`first_win` read after the save changed.** `record_result()` runs before `level_finished`; reading stars afterwards makes every first win look like a repeat. Pinned in Task 2.
4. **A lost or retried count.** A failed fetch must not be queued, retried, or written to `telemetry_queue.json`. Pinned in Task 3.
5. **Bad bodies on the server.** Extra keys, level 0 or 26, stars 4, an unknown outcome, a non-bool `first_win`, a missing edge secret, a rate-limited client: 400 / 403 / 429 and no row changed. Pinned in Task 1.

---

### Task 1: API — store and report counts

**Files:**
- Create: `services/equilibrium-api/migrations/003_level_counts.sql`
- Modify: `services/equilibrium-api/src/schemas.js` (export `countBody`), `services/equilibrium-api/src/app.js` (two routes, header comment), `services/equilibrium-api/scripts/report.mjs` (`counts` command), `services/equilibrium-api/README.md`
- Test: `services/equilibrium-api/test/api.test.js`, `services/equilibrium-api/test/report.test.js`

**Interfaces:**
- Produces: `POST /events/count` (edge) → 204; body `{level, outcome, stars, first_win, build}`. `GET /admin/counts?build=&from=YYYY-MM-DD&to=YYYY-MM-DD` (admin) → `{levels: [{level, tries, wins, first_wins, outcomes: {win, overload, stasis, incomplete}, stars: [n0, n1, n2, n3]}]}` for levels 1-25 (zeros where none). Through the Worker the path is `/api/events/count`.

- [ ] **Step 1: Write failing tests** in `api.test.js`, `describe("POST /events/count")`:
  - `adds one to the day's total`: two identical posts → one row in `level_counts` with `n = 2`, `day = current_date`.
  - `keeps different fields apart`: stars 2 vs 3 → two rows.
  - `refuses extra keys and out-of-range values`: each of `{tester_id: ...}` extra, `level: 0`, `level: 26`, `stars: 4`, `outcome: "lost"`, `first_win: "yes"`, `build: ""` → 400 and `SELECT count(*) FROM level_counts` = 0.
  - `needs the edge secret` → 403; `is rate limited` with a `createRateLimiter({limit: 1, windowMs: 60_000})` → second call 429.
  - `GET /admin/counts` sums across days, filters by `build`, returns 25 levels, and answers 404 when called with the edge secret (like `/admin/levels`).
  In `report.test.js`: `node scripts/report.mjs counts` prints a row for level 1 with the posted tries.
- [ ] **Step 2: Run** `cd services/equilibrium-api && npx vitest run` → the new tests FAIL (404).
- [ ] **Step 3: Implement.** Migration: `CREATE TABLE level_counts (day date NOT NULL, build text NOT NULL, level int NOT NULL CHECK (level BETWEEN 1 AND 25), outcome text NOT NULL, stars int NOT NULL CHECK (stars BETWEEN 0 AND 3), first_win boolean NOT NULL, n integer NOT NULL DEFAULT 1, PRIMARY KEY (day, build, level, outcome, stars, first_win));`. `countBody` = `z.object({...}).strict()` reusing the file's `int()`/`text()` helpers and the outcome list. Route: `edge` middleware, `readBody(c, countBody)`, `INSERT ... VALUES ((now() AT TIME ZONE 'utc')::date, ...) ON CONFLICT (day, build, level, outcome, stars, first_win) DO UPDATE SET n = level_counts.n + 1`, `c.body(null, 204)`. Admin route mirrors `/admin/levels`. If pg-mem rejects the upsert, use the same SQL on the real-Postgres test path the file already supports and keep pg-mem to a select-then-update inside `transaction()`; do not weaken the production SQL.
- [ ] **Step 4: Run** `npx vitest run` → all pass (98 before + new).
- [ ] **Step 5: Commit** `equilibrium-api: anonymous level counts (store and report)`.

### Task 2: Game — the `counts` level and the payload

**Files:**
- Modify: `src/systems/play_report.gd` (constants, `count()`, `sends_attempts()`, header), `src/main/game_board.gd` (`_begin_ending()`, ~line 3615), `src/systems/game_events.gd` doc of `level_finished` if it lists the summary's extras
- Test: `tests/unit/test_play_report.gd`, `tests/ui/test_board_smoke.gd`

**Interfaces:**
- Produces: `const DETAIL_COUNTS: StringName = &"counts"`; `DETAIL_LEVELS = [DETAIL_OFF, DETAIL_COUNTS, DETAIL_ANONYMOUS, DETAIL_DETAILED]`; `static func sends_attempts(level: StringName) -> bool` (true only for anonymous and detailed); `static func count(summary: Dictionary, build: String) -> Dictionary` returning `{level, outcome, stars, first_win, build}` or `{}` for a level outside 1-25 or an unknown outcome. The summary gains `first_win: bool`.

- [ ] **Step 1: Write failing tests** in `test_play_report.gd`: `test_count_has_exactly_five_fields` (keys sorted == `["build","first_win","level","outcome","stars"]`, values from a sample summary); `test_count_rejects_bad_level` (0 and 26 → `{}`); `test_count_missing_first_win_is_false`; `test_count_clamps_stars_0_to_3`; `test_count_truncates_build_to_MAX_BUILD`; `test_sends_attempts` (off false, counts false, anonymous true, detailed true); `test_detail_levels_order`. In `test_board_smoke.gd`: win a fresh level once → the emitted summary has `first_win == true`; win it again → `false`; a loss → `false`.
- [ ] **Step 2: Run** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_play_report` → FAIL.
- [ ] **Step 3: Implement.** In `_begin_ending()` read `var first_win: bool = won and saves != null and saves.get_stars(level_number) == 0` **before** `record_result()`, and set `summary["first_win"] = first_win` with the other extras.
- [ ] **Step 4: Run** the unit filter and `tests/ui/test_board_smoke.gd` → pass.
- [ ] **Step 5: Commit** `Play report: the counts level and the anonymous count payload`.

### Task 3: Game — send the count

**Files:**
- Modify: `src/systems/play_telemetry.gd` (header, `record()`, `send_queued()`, `_on_setting_changed()`, new `send_count()`), `src/autoload/settings_manager.gd` (header text listing the levels; the save keeps writing any level other than off)
- Test: `tests/unit/test_play_telemetry.gd`

**Interfaces:**
- Consumes: `PlayReport.count()`, `PlayReport.sends_attempts()`, `PlayReport.build_id()`.
- Produces: `const COUNT_PATH: String = "/api/events/count"`; `func send_count(summary: Dictionary) -> bool` (false off the web, at off, or for an empty payload). `_on_level_finished` calls `send_count()` then `record()`.

- [ ] **Step 1: Write failing tests** (recorder platform, `web_override = 1`, scratch queue path):
  - `test_count_sent_at_every_level_but_off`: for counts, anonymous, detailed → one POST to `COUNT_PATH` whose body parses to the five fields; at off → none.
  - `test_counts_level_queues_no_attempt`: at counts, `level_finished` → `queued_count() == 0`, no POST to `/api/events/attempt`, no link POST even with a signup token present, and the queue file is not created.
  - `test_count_not_retried`: recorder answers status 0 → no second count request after `send_queued()` or the next `level_started`.
  - `test_down_to_counts_empties_queue_and_unlinks`: from detailed with a linked id and queued attempts, set counts → queue empty, tester id renewed (same as the existing down-from-Detailed test expects).
  - `test_desktop_sends_no_count` (`web_override = 0`).
- [ ] **Step 2: Run** `-- test_play_telemetry` → FAIL.
- [ ] **Step 3: Implement.** Replace each `== / != DETAIL_OFF` that means "attempts" with `PlayReport.sends_attempts()`; in `_on_setting_changed`, counts takes the off branch for the queue and the `_unlink()` branch for the link. `send_count()` calls `platform.send()` with its own request id kind (`KIND_COUNT`) whose `_on_done` does nothing but forget the id; it never touches `_queue`, `_save_queue()` or `sent_testers`.
- [ ] **Step 4: Run** the unit suite (`run_tests.gd`) → 0 failures.
- [ ] **Step 5: Commit** `Play telemetry: send one anonymous count per finished level`.

### Task 4: Game — the card and Settings

**Files:**
- Modify: `src/ui/play_data_consent.gd` (CHOICES, BODY, focus, cancel, header), `src/ui/accessibility_settings.gd` (`SHARE_LABELS`, `SHARE_HELP`, `SHARE_HELP_DESKTOP`, `DELETE_HELP`), `src/main/title_screen.gd` only if it names the old button
- Test: `tests/ui/test_shell_smoke.gd` (`CONSENT_BUTTONS` and the checks around lines 1494-1565), `tests/ui/test_settings_tabs_smoke.gd`, `tests/unit/test_display_names.gd` must stay green

**Interfaces:**
- Produces: button node names `"CountsOnlyButton"`, `"ShareResultsButton"`, `"ShareDetailedButton"`.

- [ ] **Step 1: Update the tests first**: `CONSENT_BUTTONS` = the three names above; focus starts on `CountsOnlyButton`; Escape sets `share_play_data == &"counts"` and `play_data_asked == true`; no button text or description contains "Sends nothing"; the Counts description contains "Settings". Settings smoke: the Share option has 4 items in the Global Constraints order, selecting index 1 sets `counts`.
- [ ] **Step 2: Run** `tests/ui/test_shell_smoke.gd` and `tests/ui/test_settings_tabs_smoke.gd` → FAIL.
- [ ] **Step 3: Implement.** Card copy (the spec's rule: name every field sent). BODY starts: "Level counts only: each finished level adds one to a shared tally (level, win or which loss, stars, first win, game version, day), with no number, so it cannot be traced to you. Turn it off in Settings." then the existing Results/Detailed sentences. Counts description: "Adds one to a shared tally for each level you finish: the level, win or which loss, stars, whether it is your first win there, the game version and the day. No number, nothing to trace back to you. Turn it off in Settings, Progress." `DELETE_HELP` adds: "Level counts carry no number, so they cannot be found or deleted."
- [ ] **Step 4: Run** both smokes, then `screens/shots.gd` at default and `-- --size 960x540` → `0 region(s) short by more than 0`. If the card overflows at 960x540 x2.0, shorten BODY, not the button texts.
- [ ] **Step 5: Commit** `Play data card: Level counts only replaces Don't share`.

### Task 5: Words outside the game

**Files:**
- Modify: `docs/landing/index.html` (Privacy section: a "Level counts" entry, and the hosting-logs line), `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (15.21: the four levels, the card, the count, the endpoint, the hosting-logs wording), `CLAUDE.md` ("Play data" note: four levels, `/api/events/count`), `project.godot` (`config/version` to "0.22.0")
- Test: `cd deploy/site && npm test` (the Worker's landing-page CSP hash test must still pass after the HTML change; re-run the build script if the hash is generated)

- [ ] **Step 1:** Write the landing entry: what is counted (the five fields + day), no number, cannot be traced or deleted, Settings › Progress › Off stops it; plus: "The hosting services (Cloudflare, Railway) keep their usual short-lived request logs." No Worker config change: Workers observability cannot be turned off per path, so the line covers it.
- [ ] **Step 2:** Update 15.21 and CLAUDE.md to match Tasks 1-4.
- [ ] **Step 3: Run** `cd deploy/site && npm test` → pass; `$GODOT --headless --path . --script res://tests/unit/...` via `run_tests.gd -- test_display_names` → pass.
- [ ] **Step 4: Commit** `Docs and landing page: anonymous level counts`.

### Task 6: Full verification (no deploy)

- [ ] **Step 1: Run** the scratchpad runner (`run_main.sh`) or every command in CLAUDE.md "Commands": unit, verify_levels (25/25), hint_player (25 won), every smoke, shots at both sizes. Expected: `SUITES FAILED: 0`.
- [ ] **Step 2: Run** `cd services/equilibrium-api && npx vitest run` and `cd deploy/site && npm test` → pass.
- [ ] **Step 3:** Report to the owner. Deploying (Railway migration + Worker + site build) waits for their word.
