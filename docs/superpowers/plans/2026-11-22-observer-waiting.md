# Waiting Observers Implementation Plan

**Status (2026-12-08):** done on master, from c5cb368 (2026-11-22) to 1bfe242 (waiting marks as beads, 2026-11-26); spec 15.29. Later rulings replaced some steps: the owner put it on levels 19 and 20 only, and spec 15.34 removed the info strip (`test_hud_strip` became `test_hud_parts`). The checkboxes below were never ticked.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Opted-in Observers gain a waiting mark (+1 need, cap 3) for each wave they could have been fed but were not, lose one for each wave they are fed, and the turn score carries a care refund (-50 per mark gained, +50 per mark lost); retrofitted onto at least two of levels 16, 19, 20, 21.

**Architecture:** The rule lives only in `GameSession._simulate()` (pure, deterministic), computed on local copies like `_delivered`, so previews, rewind, resume, hint forks and tutorial demos inherit it. `zone_progress()` gains `waiting` and `need`; every UI and tool that meant "how much is asked" reads `need`. The board shows marks after each wave's replay.

**Tech Stack:** Godot 4.6, GDScript (static typing, no `class_name`, `const X := preload(...)`), the project's headless test runner.

**Spec:** `docs/superpowers/specs/2026-11-22-observer-waiting-design.md` (in this worktree). Read it first; section numbers below refer to it.

## Global Constraints

- Work only in `.claude/worktrees/observer-waiting` (branch `observer-waiting`). Never commit the user's dirty files on master (`.gitignore`, `project.godot`, `tests/ui/test_atmosphere_smoke.gd`); never use bare `git stash`.
- **One Godot process at a time on this machine.** Before the first headless run, message the peer session `puzzle-b0` and wait for "Godot is free"; never run while it runs. `GODOT=/Applications/Godot.app/Contents/MacOS/Godot`.
- Constants: `GameTypes.WAITING_CAP = 3`, `GameTypes.CARE_POINTS = 50`. Level key: per collection zone `"waiting": true` (bool). Preconditions (errors): a level with any waiting Observer has >= 2 Observers and >= 3 turns.
- No mark update after the last wave (spec 4.2). A mark is gained only if an accepted type was emitted that wave (spec 4.3) and the Observer has not reached its need (spec 2).
- Words allowed: wait, waited, waiting, asks for, came back, care. Never: hungry, starving, neglected, ignored, abandoned, should, failed, punished, debt. No red, no shake, no haptics, no new sound.
- Every player text through `I18n.t` / `I18n.tn` (whole sentences, `Names.observer_tag()` for tags), added to all six catalogs (nl, he, ru, pl, uk, rm) in the same task.
- Light changes follow `UiStyle.LIGHT_EASE_MIN` (0.5 s); marks use existing tokens (`stage.muted`, `light.solus`), shape not colour alone.
- Nothing new in `PlayReport`, `ActionLog`, `SaveManager` (spec 8).
- Every script keeps its `##` header current; commit `.uid` files Godot generates; LF, UTF-8.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Refund at score 0 must not net positive.** Wave 1 unfed (-50) at score 0, then fed (+50): the level's care total is 0, not +50. Do not floor the score per turn; `score` may dip below 0 during a level; only the final shown/saved score is floored at 0. Test in Task 2.
2. **Preview must not change marks.** `preview_pulse()` then `resolve_pulse()` gives the same marks as `resolve_pulse()` alone. Test in Task 2.
3. **A rising need must not widen the info strip.** Need 9 -> 12 gains a digit; the Observer row reserves `required + 3` and three marks from level start. Test in Task 4.
4. **Rewind restores marks.** Pulse, pulse, rewind: marks and need on HUD and cell equal the rewound wave's. Test in Task 7.
5. **"Accepts any" Observer.** Every emitted particle counts as a possible feed for it (spec 4.3). Test in Task 2.

---

### Task 1: Level key and preconditions

**Files:**
- Modify: `src/levels/level_data.gd` (header LEVEL FILE FORMAT collection_zones block; `CollectorDef`; `_parse_collectors` key list; `_parse` after `_parse_turns`)
- Modify: `src/systems/game_types.gd` (constants)
- Test: `tests/unit/test_level_data.gd`

**Interfaces:**
- Produces: `CollectorDef.waiting: bool` (default false); `LevelData.has_waiting() -> bool`; `GameTypes.WAITING_CAP: int = 3`; `GameTypes.CARE_POINTS: int = 50`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_level_data.gd`:
  - `test_waiting_key_parses`: two collectors, the second with `"waiting": true`, `turns` 3 → `is_valid()`, `collectors[1].waiting == true`, `collectors[0].waiting == false`, `has_waiting() == true`, no warning containing `unknown key 'waiting'`.
  - `test_waiting_must_be_bool`: `"waiting": 1` → error exactly `"collection_zones[1].waiting: must be true or false"`.
  - `test_waiting_needs_two_observers`: one collector with `"waiting": true` → error exactly `"waiting Observers need at least 2 collection zones"`.
  - `test_waiting_needs_three_turns`: two collectors, waves of length 2 → error exactly `"waiting Observers need at least 3 turns"`.
- [ ] **Step 2: Run** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_level_data::test_waiting 2>/dev/null` — expect 4 failures.
- [ ] **Step 3: Implement.** Add `"waiting"` to the per-zone key list; parse a bool (anything else is the error above); the two precondition checks go in `_parse()` right after `_parse_turns(data)` (collectors are parsed before turns). Document the key and the rule in the header. Add the two constants to `game_types.gd`.
- [ ] **Step 4: Run** the same filter, then the full unit suite — expect 0.
- [ ] **Step 5: Commit** `Level key "waiting" on collection zones (spec 15.29)`.

### Task 2: The rule in GameSession

**Files:**
- Modify: `src/systems/game_session.gd` (`_waiting` next to `_delivered`; `create()`; `_simulate()`; `_zones_met()`; `zone_progress()`; `_record_turn()` and its header; `get_summary()` / `get_attempt_record()` zones; new accessors)
- Modify: `src/systems/turn_result.gd` (two fields)
- Modify: `src/systems/hint_planner.gd` `fork_session()` (copy `_waiting`)
- Test: `tests/unit/test_session.gd`, `tests/unit/test_hint_planner.gd`

**Interfaces:**
- Consumes: Task 1's `CollectorDef.waiting`, `WAITING_CAP`, `CARE_POINTS`.
- Produces:
  - `GameSession._waiting: PackedInt32Array` (committed marks per collector).
  - `func zone_waiting(zone_index: int) -> int`, `func zone_need(zone_index: int) -> int` (required + marks).
  - `zone_progress()` entries gain `waiting: int`, `need: int`; `met` is `delivered >= need`. `required` stays the base.
  - `static func next_waiting(level: LevelData, waiting: PackedInt32Array, delivered_after: PackedInt32Array, wave_delivered: PackedInt32Array, spawns: Array[Dictionary]) -> PackedInt32Array` — pure, the whole of spec section 2 and 4.3 (gain only if `wave_delivered[i] == 0`, an accepted type is among the spawns' `type`, and `delivered_after[i] < required + waiting[i]`; fed → -1; clamp 0..WAITING_CAP; non-waiting collectors stay 0).
  - `TurnResult.waiting_after: PackedInt32Array`, `TurnResult.care_points: int`.
  - Digest keys `"waiting_after": Array[int]`, `"care_points": int`; summary and attempt-record zones gain `waiting`, `need`.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_session.gd` (two collectors, the second waiting, built with `make_session` / `source` / `collector`; 4 waves unless noted):
  - `test_waiting_unfed_gains_mark`: wave 1 sends nothing to O1 though its type is emitted → `zone_waiting(1) == 1`, `zone_need(1) == required + 1`, `last_result.care_points == -50`.
  - `test_waiting_fed_loses_mark`: unfed wave 1, fed wave 2 → marks 1 then 0, care points -50 then +50.
  - `test_waiting_cap_is_three`: five unfed waves (6 turns) → marks never exceed 3.
  - `test_waiting_no_update_after_last_wave`: 3 turns, unfed on waves 1 and 3 → after the last wave `zone_waiting(1) == 1` and that wave's `care_points == 0`.
  - `test_waiting_exempt_when_type_not_emitted`: O1 accepts blue, wave 1 emits only red → marks stay 0.
  - `test_waiting_accepts_any_counts_every_type`: O1 accepts any, wave 1 emits red only, O1 unfed → marks 1.
  - `test_waiting_met_observer_gains_nothing`: O1 already at its need, then unfed → marks stay 0.
  - `test_waiting_win_uses_need`: final delivered == required but marks 1 → outcome `incomplete`; with marks 0 → `win`.
  - `test_waiting_refund_never_nets_positive_at_zero_score`: nothing collected anywhere on wave 1 (score 0), O1 unfed (-50), then fed → sum of the level's `care_points` over `turn_records` is 0 and `score` equals the collected points alone.
  - `test_waiting_preview_does_not_change_marks`: `preview_pulse()` then `resolve_pulse()` → same `zone_waiting(1)` and `_state_fingerprint` as `resolve_pulse()` alone on a twin session.
  - `test_waiting_digest_and_zones`: `turn_records[0]["waiting_after"]`, `["care_points"]`, and `get_summary()["zones"][1]` has `waiting` and `need`.
  - `test_non_waiting_level_unchanged`: a shipped level (`SAMPLE_PATH`) → every zone has `waiting == 0`, `need == required`.
  - In `tests/unit/test_hint_planner.gd`: extend the fork-equivalence test (or add `test_fork_copies_waiting`) so a fork taken after an unfed wave plays on with identical marks and score.
- [ ] **Step 2: Run** `-- test_session::test_waiting test_session::test_non_waiting test_hint_planner` — expect failures.
- [ ] **Step 3: Implement.** In `_simulate()`, after the local `delivered`: if `turn_index + 1 < turns_total`, `waiting = next_waiting(...)` with `_build_spawns(turn_index)`' spawns (already built for the cascade: build once, pass to both), else `waiting = _waiting.duplicate()`. `result.care_points = CARE_POINTS * (lost marks - gained marks)`; add it to `gained` after `turn_score`. The win check uses `_zones_met(delivered, waiting)`. Commit `_waiting = waiting` beside `_delivered`. No per-turn floor (Review Focus 1). Copy `_waiting` in `fork_session()`. Update both headers.
- [ ] **Step 4: Run** the filter, then the whole unit suite — expect 0.
- [ ] **Step 5: Commit** `Waiting Observers rule in GameSession (spec 15.29)`.

### Task 3: Every reader asks for `need`

**Files:**
- Modify: `src/main/game_board.gd` (`_refresh_zones` stops recomputing `met` from `required`, uses `need`; `_incomplete_reason`; cell inspector dict)
- Modify: `src/menus/level_complete.gd` (fail reason ~:834, density row ~:2181: read `need`)
- Modify: `src/debug/debug_commands.gd` (status lines ~:1410, `describe_cell` ~:1485: `"collector 1 at (x,y): 3 of 4+2 density, waiting 2"`; English, internal ids)
- Modify: `src/systems/attempt_analysis.gd` (KIND_COLLECTOR ~:389 uses `need`; when the shortfall <= the zone's marks, its note adds the waiting sentence naming only the player's own waves)
- Modify: `tests/level_verifier.gd` (`why_not_won`, trace: `"collector 1 got 9 of 8+1 density (1 waiting mark)"`; warning `"collector N is waiting but is fed in every wave of the solution"`), `tests/slack_analyzer.gd` (fitness and text use `need`)
- Test: `tests/unit/test_attempt_analysis.gd`, `tests/unit/test_debug_commands.gd`, `tests/unit/test_level_verifier.gd`

**Interfaces:**
- Consumes: Task 2's zone entries (`waiting`, `need`), `zone_need()`, digest `waiting_after`.
- Produces: analysis sentence key `"%s waited on %s and asked for %d more. Try reaching it in an earlier wave."` (tag, `I18n.join_list` of "wave %d" items, amount) — or the builder's equivalent within the word list.

- [ ] **Step 1: Write failing tests:** `test_attempt_analysis::test_waiting_shortfall_explained` (a lost attempt record where the shortfall equals the marks → the collector item's text contains the waiting sentence and no cell other than the collector's pos); `test_debug_commands::test_status_shows_waiting`; `test_level_verifier::test_waiting_shortfall_reason`.
- [ ] **Step 2: Run** them — expect failures.
- [ ] **Step 3: Implement** the reader changes listed above; add the new English keys to all six catalogs (`i18n_extract.gd -- --todo CODE`, translate, merge).
- [ ] **Step 4: Run** the filter, the whole unit suite, `i18n_extract.gd` (0 / 0 / 0) — expect 0.
- [ ] **Step 5: Commit** `Board, results, debug and tools read an Observer's need`.

### Task 4: What the player sees and hears

**Files:**
- Modify: `src/grid/grid_cell.gd` (new `set_need(need: int, waiting: int) -> void`; ring fill against `need`, eased; marks drawn beside the count when the cell is large enough)
- Modify: `src/main/game_board.gd` (feed `set_need` from `_refresh_zones`; in `_finish_replay()` after the session update, refresh zones and append one neutral wave-end line when any mark changed; care line in the turn's score breakdown)
- Modify: `src/ui/hud.gd` (Observer row: up to three marks, mirrored with `_row_x`; `_zone_row_width` reserves `required + WAITING_CAP` digits and three marks on waiting rows from `set_zones` of the first wave; `_zone_text` adds the waiting sentence)
- Test: `tests/unit/test_hud_strip.gd`, `tests/ui/test_board_smoke.gd`

**Interfaces:**
- Consumes: zone entries from Task 2/3.
- Produces: `GridCell.set_need(need: int, waiting: int)`; `GridCell.waiting_marks() -> int` (for tests); `Hud.zone_waiting_marks(index: int) -> int` (for tests). Spoken keys: `"%s has waited %d wave; it now asks for %d."` / plural via `I18n.tn`; wave-end line `"%s waits for you."` and `"%s came back to %d."` — or the builder's equivalents within the word list.

- [ ] **Step 1: Write failing tests:** `test_hud_strip::test_waiting_row_never_widens` (set zones with need 9 then 12 and marks 0..3 → `_zones_strip_size` width constant across the level, reset on `set_level_title`); board smoke pass `_test_waiting_marks` (an opted-in synthetic or retrofitted level, pulse with nothing placed → after `_finish_replay` the cell's `waiting_marks() == 1`, the HUD row's accessible description contains "has waited", the ring fill eases, never drops in one frame).
- [ ] **Step 2: Run** them — expect failures.
- [ ] **Step 3: Implement** as listed; high contrast and reduced motion keep the marks (they are shapes, not glow); no reflection of marks.
- [ ] **Step 4: Run** the filters, full unit suite, `test_board_smoke.gd`, `test_hud_layout_smoke.gd` — expect 0.
- [ ] **Step 5: Commit** `Waiting marks on the board, the HUD and for screen readers`.

### Task 5: Retrofit levels and the tutorial step

**Files:**
- Modify: at least two of `src/levels/data/world_4/level_16.json`, `world_4/level_19.json`, `world_4/level_20.json`, `world_5/level_21.json` (`"waiting": true` on chosen zones; re-planned `"solution"` where needed; `"stars"` lowered by at most the refund the solution loses; intro/hint sentences naming waiting Observers)
- Modify: the lowest opted-in level's `"tutorial"`: one step, a 3-turn demo with 2 Observers (one `"waiting": true`), served late so its mark appears and then shrinks; captions 2-7 words, `caption_touch` if a key is named
- Modify: `src/systems/tutorial_demo.gd` / `src/ui/tutorial_stage.gd` only to draw the marks in the demo (`set_need`), and `src/levels/tutorial_data.gd` + `tests/unit/test_tutorial.gd` only if a caption emphasis kind is added (calm, never `[bad:]`)
- Test: `tests/unit/test_level_progression_format.gd`

**Interfaces:**
- Consumes: Tasks 1-4.

- [ ] **Step 1: Write the failing test** `test_level_progression_format::test_waiting_levels`: every shipped level with a waiting zone is one of 16, 19, 20, 21; at least two levels have one.
- [ ] **Step 2: Measure** each candidate with `level_slack.gd -- world_4` and `-- world_5` and `verify_levels.gd -- --trace N`; pick Observers so the rule shows in the intended play (the verifier's "fed in every wave" warning must not fire).
- [ ] **Step 3: Edit** the level files and the tutorial step; new texts into all six catalogs.
- [ ] **Step 4: Run** `verify_levels.gd` (all 25, exit 0, every escalation line unchanged in meaning), `hint_player.gd`, `-- --scramble`, `-- --late 1` (exit 0), `test_tutorial`, `i18n_extract.gd` — expect 0.
- [ ] **Step 5: Commit** `Retrofit Waiting Observers onto World 4-5 levels`.

### Task 6: Spec, docs, smoke and screenshot states

**Files:**
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new **15.29 Waiting Observers**, summarising the design spec and naming it; 15.7 notes `need`), `CLAUDE.md` (one bullet under "Other things to know"; the unit test count)
- Modify: `tests/ui/test_hud_layout_smoke.gd` (starved run on each opted-in level at 1280x720, 960x540, portrait frames, font scale 2.0; `STRIP_FALLBACKS`, `hud.gd` PORTRAIT and spec 15.25 updated together if a fallback changes), `tests/ui/test_rewind_smoke.gd` (Review Focus 4), `screens/shots.gd` (`board_waiting` state), `tests/i18n_pseudo.gd` (a waiting state after an unfed wave)

- [ ] **Step 1: Add** the smoke checks and the shot/pseudo states.
- [ ] **Step 2: Run** `test_hud_layout_smoke.gd`, `test_rewind_smoke.gd`, `shots.gd` (default, `--size 960x540`, `--size 390x664`, `--touch --size 960x540`, `--lang he --size 960x540`), `i18n_pseudo.gd` (plain, `--rtl`, `--size 960x540`, `--size 390x664`) — every one exit 0, "short by 0".
- [ ] **Step 3: Write** spec 15.29 and the CLAUDE.md bullet.
- [ ] **Step 4: Commit** `Spec 15.29, docs, smoke and screenshot states for Waiting Observers`.

### Task 7: Merge and the joint test run

- [ ] **Step 1:** Ask the user for approval to merge. Rebase `observer-waiting` onto master if master moved (patch the user's dirty files out and back if a merge touches them; never bare stash).
- [ ] **Step 2:** Fast-forward master to the branch tip with the user's approval.
- [ ] **Step 3:** Message `puzzle-b0`: merged at `<sha>`; please run the full set (run_tests, verify_levels, hint_player, every smoke incl. hud_layout and full_game, i18n_extract, i18n_pseudo plain and --rtl, shots at phone, tablet and desktop sizes). Wait for its exit codes; report them to the user verbatim; fix any failure on a new branch.
