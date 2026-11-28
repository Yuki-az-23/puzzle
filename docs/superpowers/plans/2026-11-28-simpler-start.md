# Simpler Start Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship one release where a new player meets one rule at a time. It has four parts:
- a guided World 1 (levels 1-5 rewritten in place);
- HUD controls that appear as their level introduces them, drawn as icon buttons;
- the phone layout fixes;
- Russian and Ukrainian wording that matches what the board shows.

**Architecture:** Two new pure scripts hold the rules:
- `HudReveal` decides which HUD control is shown on which level.
- `HudIcons` draws the button symbols as strokes.

The board, the HUD, the tray and the title only read their answers, so the unit tests cover the rules headless. Level 1-5 content is JSON, proven by `verify_levels.gd` and `hint_player.gd`. Every changed English key lands in all six catalogs in the same task.

**Tech Stack:** Godot 4.6 GDScript (static typing, `preload` consts, no `class_name`). Tests use the headless runner `tests/run_tests.gd`, the UI smoke scripts under `tests/ui/`, and the level tools under `tests/`.

**Spec:** `docs/superpowers/specs/2026-11-27-simpler-start-design.md` (commit 796539b). Read it with this plan. Where the plan corrects a line number or a fact in the spec, the plan is right: it was checked against the code on 2026-11-28.

**Recon notes** (exact line numbers, the intro drafts, the 141 Russian keys): `~/Library/Application Support/Claude/side-session-notes/local_cbca9eda-47f3-456d-afa4-f71bf99e6a67/simpler-start-recon/` (`policy.md`, `levels.md`, `hud.md`, `icons.md`, `title.md`, `intros.md`, `misc.md`, `russian.md`). They sit outside the repo. Line numbers in them and in this plan may drift as tasks land, so search for the named function.

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
# unit tests (exit code = failures); a filter runs matching file::method
$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null
```

## Global Constraints

**Content and text**
- 25 levels, 5 worlds of 5; levels 1-5 are rewritten in place. No level is inserted or renumbered (owner, 2026-11-28: "Approve, 25 levels").
- Proper names stay English in every language: Kin, Tide, Echo, Prism, Amplitude, Frequency, Resonance, Decay, Emitter, Observer, Barrier, Basis, Overlord, Equilibrium (spec 15.27). Display names come only from `src/systems/names.gd`.
- Every player text goes through `I18n`. Every new or changed English key lands in nl, he, ru, pl, uk and rm in the same commit. Afterwards `i18n_extract.gd` must report 0 / 0 / 0 and `i18n_pseudo.gd` must exit 0.
- Cues on levels 1-5 start with `"New: "` and are at most 40 characters including the prefix, with no `{key:` tokens. Levels 1-5 get no tutorial suffix; levels 6+ keep it.
- `CUE_LEVELS = [1, 2, 3, 4, 5, 6, 7, 11, 14, 16, 17, 19, 21]`.
- Word limits:
  - World 1: `"intro"` ≤ 15 words, `"hint"` ≤ 20 words, tutorials of 2-3 steps.
  - Levels 6-25: `"intro"` is one sentence of ≤ 12 words; `"hint"` ≤ 40 words (builder call).
  - Captions on levels 1-20: 2-7 words (the existing `SHORT_CAPTION_LEVELS` rule). Every caption that names a key has a `caption_touch`.
- Russian glossary (spec Part 3 table), used for every new or touched ru/uk value:
  - **Kin:** сливает / слияние. **Tide 5+:** сжимает вдвое. **Echo big particle:** делит на копии. **Echo copies:** быстрые. **Prism:** расщепляет.
  - **States:** Быстрая (Бс) / Расщеплённая (Рщ); uk Швидка (Шв) / Розщеплена (Рщ).
  - **Round:** волна. **Pulse button:** Пуск. **Auto-pulse:** Автопуск.
  - **Replay:** Полёт %s / Идёт полёт волны / Пропустить полёт частиц / «Смотрите на волну.»
  - **Status spoken:** «Шаг %d из %d.» **Tray:** Панель операторов.
  - Every catalog keeps `"_status": "draft ..."`.

**Accessibility and look**
- 44 px targets, 12 px text, keyboard and screen reader, high contrast, reduced motion, colour-blind modes, font scale 0.8-2.0.
- Icon buttons keep the word as `accessibility_name` and as the tooltip. Nothing a screen reader hears is removed.
- Arrows that mean time (↶, ⏮, ↻, ⏭) are not mirrored in Hebrew.
- The keys of a hidden control still work (X, F5, T, H, B). There are no new refusal texts and no new `ActionLog.WHYS` codes.
- The silent arming and the guide glow log no `ActionLog` event, call no `note_hint_used()`, make no announcement and do not change the score.

**Repository rules**
- Never edit `addons/`. The creator splash stays. When the play-data question appears does not change.
- Do not touch the two uncommitted edits that are not ours: `project.godot` key order and `tests/ui/test_atmosphere_smoke.gd` trailing line. When the version is raised, stage only that hunk (`git add -p project.godot`).
- Commit only files this plan changes. Every commit ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, merge or deploy.
- Each script's `##` header is kept true. A new script opens with one.

**Owner decisions 2-9** take the spec's recommended answer unless the owner objects before the task that uses it:
- ▶ Pulse;
- score and stars hidden on L1-2;
- the timer only on L21-25;
- Pulse one row on phones;
- a "Show all controls" row in the Display tab;
- old stars kept (no save migration);
- Russian reader and world headings left to the owner;
- play-data timing unchanged.

## Review Focus

These failures are the most likely to bite a player and are not covered by the tests above. Each one has a test added to the owning task.

1. **Resume, language change or layout flip mid-level on L1-5.** After the screen reopens, the reveal set, the armed Kin, the guide glow (until the first placement only) and the facing must match a fresh load. Pinned in Task 3 (rotation flip on L1 keeps the glow cell, arming and facing) and Task 7 (language change on L2 keeps Rotate shown and Remove hidden).
2. **A hidden control reachable by focus.** Tab or arrow keys must never land on a hidden button (Remove on L1, score on L2), including from the tray's neighbour links and `Main.link_lines()` rows. Pinned in Task 7: walk focus with Tab / Shift+Tab on L1 at 1280x720 and 390x664 and assert every focused control is visible.
3. **"Show all controls" turned on mid-level.** Controls must appear at once without a reload that loses the wave. Pinned in Task 8.
4. **Font scale 2.0 with icon buttons upright at 360x560, in Hebrew.** Icons must stay 44 px, round and unclipped, with the key line hidden on touch. Pinned in Task 9 (HUD layout smoke pass) and Task 11.
5. **A returning player whose save has stars from the old levels 1-5.** The title must show Levels and the star count, and the Play subline must name the right next level. Pinned in Task 12 (a seeded save with old L1-3 records).

---

## File map

| File | Responsibility | Tasks |
|---|---|---|
| `src/systems/tutorial_policy.gd` | no auto-open levels | 1 |
| `src/levels/level_data.gd`, `tests/level_verifier.gd` | `guide` key, static rule up to level 3 | 2 |
| `src/ui/look/look_level.gd` | `guide_glow()` | 3 |
| `src/main/game_board.gd` | silent arming, facing reset, guide glow, status words, cue suffix, reveal call | 3, 4, 7 |
| `src/levels/data/world_1/level_01..05.json` | the new World 1 | 5 |
| `src/levels/data/world_2..5/*.json` | one-sentence intros, L8 cap step, L14 Resonance, wording | 6 |
| `src/systems/hud_reveal.gd` (new) | which control on which level | 7 |
| `src/ui/hud.gd`, `src/ui/operator_tray.gd` | apply the reveal, hide stock-0 tiles, focus, timer | 7 |
| `src/autoload/settings_manager.gd`, `src/ui/accessibility_settings.gd` | "Show all controls" | 8 |
| `src/ui/hud_icons.gd` (new), `src/ui/ui_style.gd` | drawn symbols, `BUTTON_ICON` | 9 |
| `src/ui/hud.gd` (key line), `src/ui/rewind_control.gd` | key-hint line, rewind word | 10 |
| `src/ui/hud.gd` (portrait) | Pulse one row on phones | 11 |
| `src/menus/title_screen.gd` | Play + subline, icon row, fresh-save hiding | 12 |
| `src/particles/particle.gd` | no Drifting tag | 10 |
| `locale/*.json` | all six catalogs | every task that adds text, and 13 |
| `screens/shots.gd`, `project.godot`, `CLAUDE.md`, spec 15.x | tooling, version, docs | 14 |

---

### Task 1: Tutorials never open by themselves on a first visit

**Files:**
- Modify: `src/systems/tutorial_policy.gd:17,30,37,57-62`
- Test: `tests/unit/test_tutorial_policy.gd:7-11,32-34`

**Interfaces:**
- Produces: `TutorialPolicy.AUTO_LEVELS: Array[int] = []`. `REASON_FIRST_VISIT` is deleted. `at_start()` and `open_reason()` keep their signatures. Return values: `REASON_AFTER_FAILS`, a cue reason, or `REASON_NONE`.

- [ ] **Step 1: Rewrite the two tests.** In `test_tutorial_policy.gd`:
  - Replace `test_level_one_and_two_open_on_the_first_visit_only` with `test_no_level_opens_on_the_first_visit`. Loop over levels `[1, 2, 3, 5, 25]` with `seen=false, fails=0, popped=false, has_tutorial=true` and assert `open_reason(...) == REASON_NONE`.
  - Replace `test_first_visit_wins_over_after_fails` with `test_after_fails_opens_level_one_once`. Level 1 with `fails=2, popped=false` gives `REASON_AFTER_FAILS`; with `popped=true` it gives `REASON_NONE`.
- [ ] **Step 2: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_tutorial_policy 2>/dev/null`. Expected: the new tests FAIL (level 1 returns `first_visit`).
- [ ] **Step 3: Change the policy.** Set `AUTO_LEVELS = []`, delete `REASON_FIRST_VISIT` and its branch, and rewrite the header lines 17 and 57 (spec 15.30 as amended: no level opens on its first visit).
- [ ] **Step 4: Run the filter again.** Expected: all `test_tutorial_policy` tests PASS. Then run `grep -rn "REASON_FIRST_VISIT\|first_visit" src tests screens`. Expected: no hits other than save keys.
- [ ] **Step 5: Commit** `Tutorials: no level opens its tutorial on the first visit (spec 15.30)`.

The UI smoke tests that expect L1 to open a tutorial by itself are fixed in Task 5, together with the new levels.

---

### Task 2: Level format: the `guide` key and static wins up to level 3

**Files:**
- Modify: `src/levels/level_data.gd`:
  - header near 141-146: the `allow_static` doc now says "levels 1-3";
  - add a `guide` header entry;
  - `KNOWN_KEYS` 310-315;
  - a var near 385;
  - a parse after 566.
- Modify: `tests/level_verifier.gd`:
  - comment at 66;
  - `LAST_LEVEL_ALLOWED_STATIC` at 67 becomes 3;
  - message at 220: "(levels 1-%d only)" with the constant;
  - warning at 231-232.
- Test: `tests/unit/test_level_progression_format.gd` (new `test_guide`), `tests/unit/test_level_escalation.gd:197,210-218`.

**Interfaces:**
- Produces: `LevelData.guide: bool` (default false; a non-bool value is a warning, as `allow_static` does). `LevelVerifier.LAST_LEVEL_ALLOWED_STATIC == 3`.

- [ ] **Step 1: Write the tests.**
  - `test_level_progression_format::test_guide`: a level dict with `"guide": true` parses with `guide == true` and no warnings; without the key it is false; `"guide": "yes"` gives one warning.
  - In `test_level_escalation`:
    - rename the test at 210 to `test_allow_static_opts_out_up_to_level_three`;
    - use `"number": 4`;
    - assert the warning text contains `"level 3 at most"`;
    - add a case with `"number": 3` that has no such warning;
    - update the pinned text at 197 to the new message.
- [ ] **Step 2: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_level_progression_format test_level_escalation 2>/dev/null`. Expected: FAIL.
- [ ] **Step 3: Implement.** Make the changes above.
- [ ] **Step 4: Run the tests again.** Run the same filter, then `$GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null`. Expected: tests PASS; the verifier still passes all 25 with the old levels.
- [ ] **Step 5: Commit** `Levels: guide key; allow_static up to level 3 (spec 15.12)`.

---

### Task 3: The board on level 1: silent arming, facing reset, guide glow

**Files:**
- Modify: `src/ui/look/look_level.gd` (new static function after `meeting_tint`; header table row).
- Modify: `src/main/game_board.gd`:
  - a new `_arm_silently()`;
  - its calls in `load_level` (before ~1003), `_enter_plan` (~4946) and `rewind` (~1821, after the swap);
  - `_place_dir = DIR_RIGHT` in `_stop_everything` (2656) and in `load_level`;
  - the guide glow node next to `CursorHalo` (~1957), shown from `_refresh_selection` / `place_operator_at` (1483);
  - `_default_cursor` (2253) returns the guide cell when one is set;
  - the header: a GUIDE section.
- Test: `tests/unit/test_look_level.gd`, `tests/ui/test_board_smoke.gd` (new `_test_guided_start()`), `tests/ui/test_rotation_smoke.gd` (one flip on L1).

**Interfaces:**
- Produces:
  - `LookLevel.guide_glow(level: StringName) -> StringName`: `&"breath"` at FULL and LIGHT, `&"steady"` at REDUCED, `&"edge"` at CONTRAST.
  - `GameBoard.guide_cell() -> Vector2i`: the glowing cell, or `NO_CELL` when no glow is shown.
  - `GameBoard.armed_type() -> int`. If an equivalent getter exists, reuse it and name it here.
- Consumes: `LevelData.guide` (Task 2); `HintPlanner.target_arrangement(level, 0) -> Array[Dictionary]` (its first entry's `position`).

Rules:
- **Arming.** `_arm_silently()` runs only when exactly one operator type has stock > 0. It sets `_armed`, sets `_selected = NO_CELL` and calls `_refresh_selection()`. It does not call `arm_operator()`, `_log_*`, `announce` or `_set_plan_status()`.
- **Glow.** The glow shows only when:
  - `level.guide` is true;
  - the wave index is 0;
  - no operator is placed;
  - the session phase is plan.

  It goes out on the first placement, also when the player places on another cell. It does not come back after a removal, but it returns after Restart or a rewind to wave 1.
- **Glow light.** Use the `StageLight` timings: never 0 to full in under 0.5 s. In high contrast it is an edge on the cell's glass with the `focus.ring` token, never red.
- **Cursor and announcement.** The cursor starts on `guide_cell()`. The entry announcement adds the cell's spoken name, using the existing cell-naming helper the board uses for cursor moves.

- [ ] **Step 1: Write the unit test.** `test_look_level::test_guide_glow`: the four levels map to `breath, breath, steady, edge`.
- [ ] **Step 2: Write the smoke pass.** `test_board_smoke::_test_guided_start()` loads level 1 after `SaveManager.reset_tutorials()`. The old level 1 already offers Kin only, so arming works on it. Until Task 5 adds `"guide": true` to the file, the test sets `guide = true` on the loaded `LevelData` before `load_level`. It asserts:
  - no tutorial is open;
  - `armed_type() == GameTypes.OpType.ADDER`;
  - `get_action_log()` has 0 player events;
  - `guide_cell()` equals the solution's cell, and `cursor == guide_cell()`;
  - `_place_dir == DIR_RIGHT` after a rotate followed by `restart()`;
  - one `place_operator_at(guide_cell())` puts a Kin facing right and makes `guide_cell() == NO_CELL`;
  - the status line text is "Now Pulse." (Task 4 makes this pass; mark that assert as the Task 4 check);
  - `LevelManager` hints-used count is unchanged.
- [ ] **Step 3: Write the rotation check.** `test_rotation_smoke`: on the guided fixture, flip 1280x720 → 390x664. Assert `guide_cell()`, `armed_type()` and the cursor are the same after the reload.
- [ ] **Step 4: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_look_level 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null`. Expected: FAIL on the new asserts.
- [ ] **Step 5: Implement.** Make the changes listed under Files and Rules.
- [ ] **Step 6: Run the tests again.** Run the unit filter, `test_board_smoke.gd` and `test_rotation_smoke.gd`. Expected: PASS, except the "Now Pulse." assert, which is pending Task 4.
- [ ] **Step 7: Commit** `Board: silent arming, facing reset and the guide glow (simpler start)`.

---

### Task 4: Status words and the cue suffix

**Files:**
- Modify: `src/main/game_board.gd`:
  - `cue_text()` (1147) and `cue_short_text()` (1161): no suffix when `level.number <= 5`;
  - `_plan_status()` (2950): "Now Pulse." when the level is guided (`level.guide`), the wave is 0, and every operator in stock is placed;
  - `place_operator_at` (~1508-1512): no later status overwrites it;
  - the replay status at ~4505: on screen "Watch the pulse.", spoken "Cascade step %d of %d." kept.
- Modify: `locale/{nl,he,ru,pl,uk,rm}.json`: keys "Now Pulse." and "Watch the pulse." (ru «Теперь нажмите Пуск.», «Смотрите на волну.»).
- Test: `tests/ui/test_board_smoke.gd`, `tests/ui/test_hud_layout_smoke.gd` (cue pass).

**Interfaces:**
- Produces: `GameBoard.cue_text(written: bool = true) -> String` and `cue_short_text() -> String`, unchanged signatures.

- [ ] **Step 1: Write the failing asserts.**
  - In `test_board_smoke`: the rule lives in one static helper, `GameBoard.cue_has_suffix(level_number: int) -> bool` (false for 1-5). Assert it for 1, 5, 6 and 21. On level 6, `cue_text()` still ends with the suffix. The check that level 3's real cue has no suffix is added in Task 5, Step 4, once level 3 has a cue.
  - During a replay, the HUD status text is "Watch the pulse." and its spoken text starts "Cascade step".
- [ ] **Step 2: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null`. Expected: FAIL.
- [ ] **Step 3: Implement and add the two keys to all six catalogs.**
- [ ] **Step 4: Run the checks.** Run `test_board_smoke.gd`, `$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_i18n 2>/dev/null`. Expected: PASS, with 0 unresolved / 0 missing / 0 broken.
- [ ] **Step 5: Commit** `Board: plain status words; no tutorial suffix on levels 1-5`.

---

### Task 5: The new World 1 (levels 1-5)

**Files:**
- Rewrite: `src/levels/data/world_1/level_01.json` … `level_05.json`.
- Modify the tests that pin the old levels:
  - `tests/unit/test_missed_pattern.gd`: 27, 482, 773-830;
  - `tests/unit/test_tutorial.gd`: 180-199, 592-612;
  - `tests/unit/test_level_progression_format.gd`: 153;
  - `tests/ui/test_board_smoke.gd`: policy pass 3924-4083, CAP LOSS 3771-3784, `_test_action_log` ~4784/4942;
  - `tests/ui/test_touch_hints_smoke.gd`: 266-292, 660;
  - `tests/ui/test_rotation_smoke.gd`: 656-663;
  - `tests/ui/test_full_game.gd`: 287-316;
  - `tests/ui/test_shell_smoke.gd`: 540, 1135, 1217, 1221, 1480;
  - `tests/ui/test_result_tabs_smoke.gd`: 1486;
  - `tests/ui/test_hud_layout_smoke.gd`: `CUE_LEVELS` 181, `CUE_CUT` 197, `STRIP_FALLBACKS` 162;
  - `tests/i18n_pseudo.gd`: the `record_result(1, 390, 2)` seed and the "static win below 3" state;
  - `screens/shots.gd`: `_tutorial_level` and the level 1 attempts.
- Modify: `locale/*.json` (every new level text, in all six catalogs).

**Interfaces:**
- Consumes: `guide` (Task 2), `LAST_LEVEL_ALLOWED_STATIC = 3` (Task 2), silent arming and glow (Task 3), cue rule (Task 4).
- Produces: level names used by later tasks and by the title subline: 1 "First Pulse", 2 "Turn", 3 "Together", 4 "Its Own Type", 5 "Barrier".

**Level targets.** Exact numbers are the builder's, proven by the tools. Shared rules:
- No top-level `operators` key.
- Cues ≤ 40 characters and start with "New: ".
- Captions 2-7 words.

| Level | Board | Texts | Must hold |
|---|---|---|---|
| 1 First Pulse | 5x5. Red Emitter [1,0] facing down, `wave [1,2]`. Observer [4,3] accepts red, `required 3`. Stock Kin 1. Solution: wave 0, Kin [1,3] facing right. `guide: true`, `allow_static: true`, `turns: 2` | Intro "Particles fly straight." Cue "New: Kin turns a stream." (or similar ≤ 40). Tutorial: 2 steps, no key captions required | Doing nothing does not win. The only win is 3 stars. |
| 2 Turn | The Observer is round the corner, so the Kin must face down (the default facing is wrong). Stock Kin 1. `allow_static: true` | Intro "The Observer is round the corner." Cue names turning | Facing right does not win. One arrangement wins 3 stars. |
| 3 Together | Two Amplitude streams meet. Stock Kin 1. `allow_static: true` | Intro "One Kin for two streams." | Has a 1-star or 2-star win below 3 (needed by `test_result_tabs_smoke`). |
| 4 Its Own Type | Amplitude plus Frequency, a second Observer that accepts blue. A new Emitter wakes in wave 2, so the Kin is moved. No `allow_static` | Intro "Each Observer takes its own type." | Escalation: the round-1 layout held does not reach 3 stars; no FLAT round. |
| 5 Barrier | Barriers, two particle types only (red and blue), ≥ 3 waves, `entropy: null`. A Kin from wave 1 sends a later stream into a Barrier, so it is removed. One wave sends 6 + 8 into one Kin (CAP LOSS). No `allow_static` | Intro "Barriers stop everything." | Re-plan required; `test_rewind_smoke` `LEVEL_PLAIN = 5` holds (no entropy). |

- [ ] **Step 1: Write the five level files.** Fill in `_design` notes on why each number was picked.
- [ ] **Step 2: Run the level tools.**
  - `$GODOT --headless --path . --script res://tests/verify_levels.gd -- world_1 2>/dev/null`. Expected: 5 pass; no FLAT on 3-5; level 4 and 5 escalation lines clean.
  - `$GODOT --headless --path . --script res://tests/hint_player.gd 2>/dev/null`. Expected: exit 0 (25 won).
  - `$GODOT --headless --path . --script res://tests/level_slack.gd -- world_1 2>/dev/null`: read the star shares. Aim for the spec 15.12 targets; record the numbers in each `_design` note.

  Iterate on the boards until all three hold.
- [ ] **Step 3: Update the unit tests that pin the old levels.**
  - `test_missed_pattern`: add `1` (and 2 if needed) to `NO_SUB_THREE_STAR_WIN` with a reason comment. Re-pick the spoilt cases at 773-830 from level 3 or 4. The kinds check at 509-511 must still see PERFECT somewhere.
  - `test_tutorial`: lower `checked >= 4` to the count the new files give, with a floor of 1. Move the pulsing-demo test to a level whose first step pulses.
  - `test_level_progression_format`: set `CUE_LEVELS` to the constraint list. Level 14's cue lands in Task 6, so keep 14 out here and add it there.
  - Run `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null`. Expected: 0 failures.
- [ ] **Step 4: Update the UI smoke tests.**
  - Where a test expects L1 to open its tutorial by itself, open it with `board.request_tutorial()`.
  - Move `caption_touch` and the hold-ring checks to level 2 or 3, and `_test_action_log` to level 4.
  - Move CAP LOSS to the 6 + 8 wave on level 5.
  - Add an explicit two-fails case to `test_full_game`.
  - Re-seed `test_shell_smoke` from the new star thresholds. Move `test_result_tabs_smoke` 1486 to level 3.
  - Re-measure `CUE_CUT` and `STRIP_FALLBACKS`, and write a reason for each entry.
  - Move `i18n_pseudo` and `shots.gd` seeds off level 1.
  - Add to `test_board_smoke`: on level 3, `cue_text()` equals the level's cue exactly (no tutorial sentence), and the guided-start pass from Task 3 drops its `guide = true` override (the file sets it now).
  - Run each script under `tests/ui/` named in Files. Expected: exit 0 each.
- [ ] **Step 5: Add every new text to the six catalogs.** Use `i18n_extract.gd -- --todo CODE` for each code, translate (ru/uk follow the glossary), merge, then `--prune`. Expected: 0 / 0 / 0, `test_i18n` and `test_display_names` PASS, and `$GODOT --headless --path . --script res://tests/i18n_pseudo.gd 2>/dev/null` exits 0.
- [ ] **Step 6: Commit** `World 1: one new limit per level (levels 1-5 rewritten in place)`.

---

### Task 6: Levels 6-25: one-sentence intros, the cap on level 8, Resonance on level 14

**Files:**
- Modify: the `"intro"` and `"hint"` of `src/levels/data/world_2..5/level_06..25.json`, using the drafts in `intros.md` in the recon folder (see "Recon notes" below).
- Modify: `level_08.json` (+1 tutorial step for the density cap of 9) and `level_14.json` (cue "New: Resonance…", one intro sentence, one tutorial step).
- English wording:
  - `level_12.json:6`: "excited" → "fast";
  - `level_13.json:6,10` and `level_19.json:7`: "halves" → "shrinks to half";
  - `src/ui/operator_tray.gd:57`: "excited copies" → "fast copies".
- Modify: `tests/unit/test_level_progression_format.gd:153` (add 14), `tests/ui/test_hud_layout_smoke.gd:181` (add 14), and `locale/*.json`.

**Interfaces:**
- Consumes: `CUE_LEVELS` (Task 5).

Rules:
- Boards, solutions and stars do not change: `git diff` on these files shows only `intro`, `hint`, `cue`, `tutorial` and `_` keys.
- The facts a sighted player needs move into tutorial captions, not into `hint`, because a hint is never drawn whole on screen.
- Level 8's cap step uses a demo where 5 + 5 meet in a Kin and the rest is destroyed. Its caption is `[bad:...]` only if the demo shows a loss.
- These level texts are pinned by `test_display_names`:
  - L7 names the gauge ends (Basis, Overlord, Equilibrium);
  - L11 names Echo;
  - L17 calls the types "notes" and says once that they are the four types of particle;
  - every first mention of an operator is signed ("Kin [+]").

- [ ] **Step 1: Write the failing check.** A new `test_level_progression_format::test_intro_one_sentence`. For levels 6-25 it asserts that `intro` has ≤ 12 words and one sentence (no ". " inside), and that `hint` has ≤ 40 words. For levels 1-5 it asserts `intro` ≤ 15 words and `hint` ≤ 20 words.
- [ ] **Step 2: Run it.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_level_progression_format 2>/dev/null`. Expected: FAIL on levels 6-25.
- [ ] **Step 3: Rewrite the texts and catalogs.** Rewrite the texts, add the L8 and L14 steps, then run the catalogs' `--todo` / merge / `--prune` round.
- [ ] **Step 4: Run every check.**
  - Unit tests: 0 failures, including `test_tutorial`, `test_display_names` and `test_i18n`.
  - `verify_levels.gd`: all 25 pass.
  - `hint_player.gd`: exit 0.
  - `i18n_pseudo.gd` with no options, `-- --rtl` and `-- --size 390x664`: exit 0.
  - `test_hud_layout_smoke.gd`: exit 0 (tutorial steps fit at 960x540, font 1.0 and 2.0).
- [ ] **Step 5: Commit** `Levels 6-25: one-sentence intros; density cap on 8; Resonance on 14`.

---

### Task 7: HudReveal and the HUD that applies it

**Files:**
- Create: `src/systems/hud_reveal.gd`, `tests/unit/test_hud_reveal.gd`.
- Modify: `src/ui/hud.gd`:
  - new `apply_reveal(shown: Array[StringName])`;
  - `_portrait_rows` (1759) and `_portrait_pulse_rows` (1934) skip hidden controls;
  - `set_tutorial_available` (2721) ANDs with the reveal (its early return must not skip that);
  - `first_focus()` (1095) returns the first visible tray tile;
  - `info_first_focus()` (1106) falls back to `wave_indicator`;
  - the "Operators: " accessible prefix moves to the first visible tile;
  - the cue layout at ~2101 and ~2209 gets a no-timer branch;
  - the strip holds no room for hidden parts.
- Modify: `src/ui/operator_tray.gd`:
  - tiles with level stock 0 are hidden (not dimmed);
  - `compact_width()` (184) and the four-tile sizing (189) count visible tiles;
  - the number-key refusal for a hidden tile is unchanged;
  - the 0.35 alpha stays for locked and placed-out tiles (249).
- Modify: `src/main/game_board.gd` `_refresh_hud()` (3222): call `_hud.apply_reveal(HudReveal.shown_controls(level, SettingsManager.show_all_controls))`. Task 8 adds that setting; pass `false` until then.
- Modify the tests:
  - `tests/ui/test_hud_layout_smoke.gd`: `ESSENTIAL`/`FIXED` 224-233 become `HudReveal.shown_controls(level, false)`, and hidden ones are asserted not visible; also `_check_rail` 638, `_check_rewind` 600, `_check_tutorial_pill` 505.
  - `tests/ui/test_wave_timing_smoke.gd`: the L1 stopwatch cases 379-620 move to L21; 333.
  - `tests/ui/test_touch_hints_smoke.gd`: `ESSENTIAL` 78, tray numbers over visible tiles.
  - `tests/ui/test_shell_smoke.gd`: 981-1030, where RemoveButton is found on L1.

**Interfaces:**
- Produces, in `HudReveal`:
  - `static func shown(control: StringName, level: LevelData, show_all: bool = false) -> bool`
  - `static func shown_controls(level: LevelData, show_all: bool = false) -> Array[StringName]`
  - `static func new_on(level_number: int) -> Array[StringName]`: the table's additions for that level; used by tests only, makes no text.
  - `const POINT_TARGET_IDS: Dictionary`: `TutorialData.POINT_TARGETS` id → HUD node name.
- Control ids are HUD node names: `PulseButton`, `HintButton`, `TutorialButton`, `RestartButton`, `MenuButton`, `SettingsButton`, `RotateButton`, `RemoveButton`, `RewindControl`, `ScoreDisplay`, `WavePreview`, `PulseTimer`, `EntropyGauge`, `ComboGoals`, and the tray tiles `Tile_adder` … `Tile_divider`. Use the real node names and list them in the header.
- Table, by level number:
  - always: PulseButton, Hint, Tutorial, Restart, Menu, Settings, WaveIndicator;
  - +RotateButton from 2;
  - +ScoreDisplay from 3;
  - +WavePreview from 4;
  - +RemoveButton and RewindControl from 5.
- Data-driven parts:
  - a tile iff the level's stock of that type is > 0;
  - EntropyGauge iff `level.entropy`;
  - ComboGoals iff `required_combos` is not empty;
  - PulseTimer iff `level.has_auto_pulse()` (builder call: data, not the player's timer setting).
- With `show_all`, every level-number row is shown; the data rows stay data-driven.

- [ ] **Step 1: Write the unit tests** in `test_hud_reveal.gd`:
  - `test_level_one_exact`: L1's set is exactly the always-row plus `Tile_adder`.
  - `test_number_rows_are_monotone`: for the number-keyed ids, shown on n means shown on n+1 (n = 1..24).
  - `test_every_tutorial_point_is_shown`: every `"point"` in every level's tutorial maps through `POINT_TARGET_IDS` to a control shown on that level.
  - `test_show_all`: L1 with `show_all` shows Remove, Rotate, Score, WavePreview and RewindControl, but not PulseTimer.
  - `test_timer_only_on_auto_pulse_levels`: levels 1-20 hide PulseTimer and 21-25 show it.
- [ ] **Step 2: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_hud_reveal 2>/dev/null`. Expected: FAIL (the file does not exist).
- [ ] **Step 3: Implement `hud_reveal.gd`.** Run the filter. Expected: PASS.
- [ ] **Step 4: Write the smoke asserts.**
  - In `test_hud_layout_smoke`, a reveal pass on L1, L2, L5 and L21 at 1280x720, 960x540, 390x664 and 360x560: every id in `shown_controls` is visible, and every other known id is not.
  - A focus walk on L1 at 1280x720 and 390x664: press Tab / Shift+Tab 40 times each and assert `get_viewport().gui_get_focus_owner().is_visible_in_tree()` each time (Review Focus 2).
  - In `test_language_smoke`, on L2: switch to Hebrew and back. Rotate is shown and Remove hidden after each reload (Review Focus 1).
- [ ] **Step 5: Implement the HUD, tray and board changes.** Run every script named in Files plus `test_language_smoke.gd`. Expected: exit 0 each. Then run `shots.gd` at both default sizes and at `--size 390x664`. Expected: every region "short by 0".
- [ ] **Step 6: Commit** `HUD: controls revealed as their level introduces them (HudReveal)`.

---

### Task 8: "Show all controls" setting

**Files:**
- Modify: `src/autoload/settings_manager.gd`:
  - `var show_all_controls: bool = false`;
  - `set_show_all_controls(on: bool) -> void` emits `setting_changed(&"show_all_controls", on)`;
  - saved in section `display`;
  - read back defensively, as `graphics` is (159, 278).
- Modify: `src/ui/accessibility_settings.gd`: a toggle row "Show all controls" in the Display tab (`TAB_DISPLAY`), with the description "Show every button from the first level." and focus order kept.
- Modify: `src/main/game_board.gd`: on `setting_changed(&"show_all_controls", …)`, call `_refresh_hud()` (no reload).
- Modify: `locale/*.json` (two keys).
- Test: `tests/unit/test_settings_show_all.gd` (new), `tests/ui/test_settings_tabs_smoke.gd`, `tests/ui/test_board_smoke.gd`.

**Interfaces:**
- Consumes: `HudReveal.shown_controls(level, show_all)` (Task 7).
- Produces: `SettingsManager.show_all_controls`.

- [ ] **Step 1: Write the tests.**
  - Unit: default false; set, save and load round trip through a scratch `settings_path`; a non-bool in the file reads as false.
  - Board smoke on L1 mid-wave 2 (Review Focus 3): set it on; RemoveButton is visible on the next frame, and the wave number and the placed operators are unchanged.
  - Settings tabs smoke: the row is in Display, reachable by keyboard, and fits 720 px at font 2.0.
- [ ] **Step 2: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_settings_show_all 2>/dev/null`. Expected: FAIL.
- [ ] **Step 3: Implement.** Add the two catalog keys in all six languages.
- [ ] **Step 4: Run the checks.** Run the unit filter, `test_settings_tabs_smoke.gd`, `test_board_smoke.gd`, `i18n_extract.gd` and `i18n_pseudo.gd -- --only settings_display`, or the nearest state name; check with `--verbose`. Expected: all pass.
- [ ] **Step 5: Commit** `Settings: Show all controls (Display tab)`.

---

### Task 9: Icon buttons

**Files:**
- Create: `src/ui/hud_icons.gd`, `tests/unit/test_hud_icons.gd`.
- Modify: `src/ui/ui_style.gd`:
  - a `BUTTON_ICON` theme variation: round `GlassPillBox`, minimum 44x44 px scaled by `px()`, `SIZE_SHRINK_CENTER` flags;
  - add it to `PILL_BUTTON_VARIATIONS` and the pill specs.
- Modify: `src/ui/hud.gd` (Menu, Restart, Settings, Hint, Tutorial, Rotate, Remove, Skip, Pulse), `src/ui/rewind_control.gd` (Rewind ↶, To wave 1 ⏮).
- Test: `tests/unit/test_hud_pills.gd`, `tests/ui/test_hud_layout_smoke.gd`, `tests/ui/test_board_smoke.gd:1201-1203,1297-1352` (the keycap asserts on these buttons).

**Interfaces:**
- Produces:
  - `HudIcons.IDS: Array[StringName] = [&"menu", &"restart", &"settings", &"hint", &"tutorial", &"rewind", &"to_first", &"rotate", &"remove", &"skip", &"play", &"levels", &"quit"]`
  - `static func strokes(id: StringName, rect: Rect2) -> Array[PackedVector2Array]`: polylines inside `rect`; pure, no node.
  - `static func draw_icon(canvas: CanvasItem, id: StringName, rect: Rect2, ink: Color, width: float) -> void`
  - `static func attach(button: Button, id: StringName) -> void`: sets `text = ""` and `theme_type_variation = &"ButtonIcon"`, connects the button's `draw` signal to draw the icon centred in 60% of the button, with ink from the button's current font colour for its state (so disabled, high contrast and colour-blind modes follow), and sets `meta "hud_icon"`.
  - `static func attach_with_word(button: Button, id: StringName, word: String) -> void`: the icon then the word on one line. Pulse uses it with `&"play"`. The HUD drops the word when its width is < 400 points (`Hud.PULSE_WORD_MIN_WIDTH := 400`).
  - `static func attach_labelled(button: Button, id: StringName, word: String) -> void`: the icon over one small word. The title's icon row (Task 12) uses it.
- Builder calls:
  - the mistakes toggle keeps its word (it carries a state);
  - Skip gets ⏭;
  - `Button.icon` is not used, because `Keycap.set_button_key()` writes it. Icon buttons call no `set_button_key`; their key goes into the tooltip and `accessibility_description` as today.
- Symbols:
  - Menu: three lines.
  - Restart: circular arrow.
  - Settings: gear with 6 teeth.
  - Hint: bulb.
  - Tutorial: ? in a circle.
  - Rewind: ↶.
  - To wave 1: bar plus a triangle pointing back.
  - Rotate: an arrow round a dot.
  - Remove: ✕.
  - Skip: triangle pointing forward plus a bar.
  - Play: triangle.
  - Levels: 2x2 grid.
  - Quit: a door with an arrow.

  The time arrows are never mirrored, so `strokes()` ignores layout direction.

- [ ] **Step 1: Write the unit tests** in `test_hud_icons.gd`:
  - every id gives ≥ 1 polyline with all points inside `rect`;
  - an unknown id gives `[]` with no error;
  - `strokes()` is the same for a rect and its mirrored twin (no RTL input exists);
  - `attach()` on a plain `Button` sets `text == ""` and keeps `accessibility_name`.

  In `test_hud_pills`: `BUTTON_ICON` minimum size ≥ 44 at font scale 1.0 and 2.0, and its box is round (radius ≥ half its height).
- [ ] **Step 2: Run them; they should fail.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_hud_icons test_hud_pills 2>/dev/null`. Expected: FAIL.
- [ ] **Step 3: Implement `hud_icons.gd` and the variation.** Run the filter. Expected: PASS.
- [ ] **Step 4: Convert the HUD and rewind buttons.**
  - Update the `test_board_smoke` keycap asserts: icon buttons have no keycap, and their tooltip still names the key.
  - Add a pass to `test_hud_layout_smoke` (Review Focus 4): at 360x560, Hebrew, font 2.0, touch. Every icon button is ≥ 44x44, its width equals its height within 1 px, and it is inside the view.
  - Run `test_hud_layout_smoke.gd`, `test_board_smoke.gd`, `test_touch_hints_smoke.gd`, `test_rewind_smoke.gd` and `test_rotation_smoke.gd`. Expected: exit 0 each.
- [ ] **Step 5: Run `shots.gd` at both sizes, `--size 390x664` and `--lang he --size 960x540`.** Expected: "short by 0" everywhere. Open the PNGs (not headless) and look at the icons at font 1.0 and 2.0 in both contrast modes.
- [ ] **Step 6: Commit** `HUD: icon buttons drawn in code (HudIcons)`.

---

### Task 10: Key-hint line, rewind word, no Drifting tag

**Files:**
- Modify: `src/ui/hud.gd`: a `KeyLine` rich label under the board (landscape: the bottom of the rail; upright: under the control panel's last row).
  - Built from `KeyBindings` with one template per item: "{key:rotate_operator} turn", "{key:remove_operator} remove", "{key:rewind_wave} rewind", "{key:show_hint} hint", "{key:open_tutorial} tutorial", "{key:restart_level} restart". Use the real action ids from `KeyBindings.ACTIONS`.
  - Joined with " · " through `I18n.t_noted("%s · %s (key hint list)")`.
  - Only items whose control is shown (`HudReveal`).
  - Hidden while `not Keycap.hints_shown()`, and refreshed on `KeyHints.changed` and on a binding change.
- Modify: `src/ui/rewind_control.gd`: the narrow form shows `REWIND_WORD` ("Rewind") over the pips. Remove "3 of 3" and the "■1" cost glyph from To wave 1. The accessible description keeps the stamina count as words.
- Modify: `src/particles/particle.gd:535`: no `sub_label` for Drifting. `GameTypes.state_abbreviation()` is unchanged for the wireframe (922) and the debug commands.
- Modify: `locale/*.json` (the six item templates plus the joiner).
- Test: `tests/ui/test_shell_smoke.gd` `_test_key_hints` 981-1030, `tests/ui/test_touch_hints_smoke.gd` `_test_key_press` 687-716, `tests/ui/test_rewind_smoke.gd`, `tests/unit/test_board_visuals.gd` (new `test_drifting_has_no_tag`).

- [ ] **Step 1: Write the failing asserts.**
  - The key line on L5 (keyboard) contains "R" and "B"; on L1 it does not contain "B"; it is hidden with `KeyHints.touch_override = 1` and back after a key press.
  - The rewind narrow label text is "Rewind".
  - A Drifting particle under reduced motion has an empty sub label; an Excited one keeps its letter.
- [ ] **Step 2: Run them; they should fail.** Expected: FAIL.
- [ ] **Step 3: Implement.** Add the catalog keys.
- [ ] **Step 4: Run the checks.** Run the unit filter `test_board_visuals`, plus `test_shell_smoke.gd`, `test_touch_hints_smoke.gd`, `test_rewind_smoke.gd`, `test_hud_layout_smoke.gd` and `i18n_pseudo.gd` (and `-- --rtl`). Expected: all exit 0.
- [ ] **Step 5: Commit** `HUD: key-hint line; Rewind word; no tag for Drifting`.

---

### Task 11: Pulse one row on phones

**Files:**
- Modify: `src/ui/hud.gd`:
  - the size flags at ~1418/1421: vertical `SIZE_SHRINK_CENTER` with a minimum height of `UiStyle.SIZE_BUTTON_PRIMARY` (56) when `UiStyle.portrait_form()` and the width ≤ 600;
  - the width cap at ~2155-2159 applies to phones too, at `TABLET_PULSE_MAX`;
  - the PORTRAIT header text.
- Test: `tests/ui/test_hud_layout_smoke.gd`.

- [ ] **Step 1: Write the failing assert.** At 390x664, 360x560, 402x679 and 384x682, on L1 and L21, font 1.0: `pulse_button.size.y <= px(56) + 1` and `pulse_button.size.x <= TABLET_PULSE_MAX`. Record the L1 cell size at 384x682 in the test output (the spec's estimate is 52 px; it is a measurement, not an assert).
- [ ] **Step 2: Run it; it should fail.** Run `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the checks.** Run `test_hud_layout_smoke.gd`, `test_rotation_smoke.gd`, `shots.gd -- --size 390x664`, `--size 360x560` and `--touch --size 390x664`. Expected: exit 0 and "short by 0"; `STRIP_FALLBACKS` re-measured if it changed.
- [ ] **Step 5: Commit** `HUD: Pulse is one row on phones (spec 15.25 amended)`.

---

### Task 12: Title: one Play, the next level under it, icon row

**Files:**
- Modify: `src/menus/title_screen.gd`:
  - PlayButton gets a subline "Level %d · %s" (new key; the name through `I18n.t_data`), naming `_continue_level()`'s level;
  - under it an icon row: LevelSelectButton (icon `levels`, word "Levels", new key), SettingsButton (icon `settings`, word "Settings"), QuitButton (icon `quit`, word "Quit", where Quit is shown today);
  - on a fresh save (`total_stars() == 0`) LevelSelectButton and the whole StarsRow are hidden;
  - `_name_toggle`, `_apply` (~994) and `_fit_stars_label` must measure only visible parts;
  - the node names PlayButton, LevelSelectButton and SettingsButton are kept;
  - header.
- Modify: `src/menus/title_layout.gd` if the column's height rules count the menu rows.
- Modify the tests:
  - `tests/ui/test_menus_smoke.gd` 249-251, 557-591, 719-737 (STAGE_DROPPED);
  - `tests/ui/test_title_fit_sweep.gd` (a progress dimension: fresh / some stars; `EXPECTED` / `VARIANTS` re-measured);
  - `tests/ui/test_full_game.gd` 312-316, 585 (seed a won level before pressing Levels, or use Play);
  - `tests/ui/test_shell_smoke.gd` 421-484, 579-581;
  - `tests/ui/test_language_smoke.gd` (unlock_all → stars > 0, so Levels is shown; confirm).
- Modify: `locale/*.json`.

**Interfaces:**
- Consumes: `HudIcons.attach_labelled(button, id, word)` with the ids `levels`, `settings` and `quit` (Task 9).

- [ ] **Step 1: Write the failing asserts** (`test_menus_smoke`).
  - Fresh save: Levels and StarsRow are hidden; Play is focused; its subline is "Level 1 · First Pulse".
  - A seeded save with old records on L1-3 (`record_result` for 1, 2 and 3; Review Focus 5): Levels and stars are shown, and the subline names level 4.
  - Both at 1280x720, 960x540 and 390x664.
- [ ] **Step 2: Run it; it should fail.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the checks.** Run `test_menus_smoke.gd`, `test_title_stage_smoke.gd`, `test_full_game.gd`, `test_shell_smoke.gd`, `test_language_smoke.gd`, `test_splash_smoke.gd` and, in the background (~4 min), `test_title_fit_sweep.gd`. Then run `shots.gd -- --only title_still,title_living,title_consent` at both sizes. Expected: all exit 0.
- [ ] **Step 5: Commit** `Title: one Play with the next level, an icon row, Levels after the first star`.

---

### Task 13: Russian and Ukrainian wording against the glossary

**Files:**
- Modify: `locale/ru.json`, `locale/uk.json` (hand edits to values), and their `_glossary` comments.
- Modify: `locale/{nl,he,pl,rm}.json` only where an English key changed in Task 6. pl «dzieli na pół» and he «חוצה» for Tide follow "shrinks to half".

Edits, from `russian.md` in the recon folder (141 keys, listed by key):
- ход → волна forms (57 keys: «Ход %d», «Очки за ход», «Идеальный ход/ходы»; never where "turn" means rotate);
- импульс / Автоимпульс → Пуск / Автопуск (44 keys);
- Prism → расщепляет; Рз → Рщ;
- Kin Сбор / складывает → слияние / сливает;
- Tide пополам → сжимает вдвое;
- Echo возбуждённ- → быстр- (Вз/Зб → Бс);
- «каскад» removed from player text;
- показ → Полёт;
- лоток → Панель операторов.

The combo name changes only where it holds one of these old verbs (builder call), and is noted for the native reader. uk follows with its own forms.

- [ ] **Step 1: Write the failing test.** A new `tests/unit/test_ru_glossary.gd`. Over ru and uk values (not keys) it asserts none contain «каскад», «Лоток», «лоток», «возбужд», «пополам», «Автоимпульс», «Автоімпульс», «Ход », «Хід » (with a list of allowed keys where "turn" means rotate, each with a comment). Every value whose English key contains "Pulse" (the button) contains «Пуск».
- [ ] **Step 2: Run it.** Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_ru_glossary 2>/dev/null`. Expected: FAIL with the offender list.
- [ ] **Step 3: Edit the values** until the test passes.
- [ ] **Step 4: Run the checks.** Run all unit tests (`test_i18n`, `test_display_names` with `test_story_names_survive_translation`), `i18n_extract.gd` (0 / 0 / 0), `test_language_smoke.gd` and `test_hud_layout_smoke.gd` (Russian `STRIP_FALLBACKS` re-measured). Then run `shots.gd -- --lang ru --size 384x682 --touch` and the same with `--lang uk`. Expected: all pass.
- [ ] **Step 5: Commit** `ru/uk: one word per thing on the board (glossary)`.

---

### Task 14: Tooling, version, docs, and the whole suite

**Files:**
- Modify: `screens/shots.gd:328`: `root.size = Vector2i(Vector2(_size) * DisplayServer.screen_get_scale())`. The portrait form keeps `_size` in points.
- Modify: `project.godot:14`: `application/config/version` 0.31.1 → 0.32.0. Stage this hunk alone.
- Modify: `CLAUDE.md`:
  - :59-61 (title), :78 (levels 1-2 auto-open, `CUE_LEVELS`, cue suffix), :243, :309, :315;
  - the Commands block (new tests: `test_hud_reveal`, `test_hud_icons`, `test_ru_glossary`, `test_settings_show_all`);
  - a short paragraph on `HudReveal` / `HudIcons` / the key line.
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`, amending:
  - 15.12 (:791, `allow_static` up to level 3);
  - 15.14 (:817-819, the timer only on auto-pulse levels; planning time still measured);
  - 15.25 (:1003, Pulse one row on phones);
  - 15.30 (:1053-1058, no auto-open; cue on 1-5 without suffix; `CUE_LEVELS`).

  Each amendment is dated 2026-11-28 and cites the simpler-start design.

- [ ] **Step 1: The shots fix.** Run `$GODOT --path . --script res://screens/shots.gd -- --size 384x682 --level 1 --out /tmp/shots`. Expected: a PNG 2x on a retina display, and the measurer still "short by 0". Commit `shots: size the window in pixels on retina screens`.
- [ ] **Step 2: Version, CLAUDE.md and spec amendments.** Commit `Docs and spec: simpler start; build 0.32.0`.
- [ ] **Step 3: Run the whole suite.** Run each command and record its exit code; long ones go in the background:
  - `run_tests.gd`;
  - `verify_levels.gd`;
  - `hint_player.gd`;
  - `smoke_autoloads.gd`;
  - every `tests/ui/test_*.gd`;
  - `i18n_extract.gd`;
  - `i18n_pseudo.gd` with no options, `-- --rtl`, `-- --size 960x540` and `-- --size 390x664`;
  - `shots.gd` at the default size, `--size 960x540`, `--touch --size 960x540`, `--lang he --size 960x540`, and `--size` 390x664, 360x560, 430x740 and 768x1024.

  Expected: every exit code is 0. Any failure goes back to the task that owns the file.
- [ ] **Step 4: Export the web build.** Run `$GODOT --headless --path . --export-release "Web" build/web/index.html`. Expected: it builds (not deployed).
