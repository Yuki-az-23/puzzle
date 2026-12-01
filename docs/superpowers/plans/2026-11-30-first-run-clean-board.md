# First Run and the Clean Board Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship four releases that turn the first minute and the board screen into what the owner approved:
- a fresh save goes from the splash straight into level 1;
- the board loses its side panel and reads like `board-clean.html` on desktops, tablets and phones from about 2016 to now (Galaxy S20, iPhone 13);
- levels 1-10 teach one idea each with a different solution shape;
- every level has a wave countdown on the Pulse button;
- every text that ends a try or refuses a move speaks of relief, not blame.

**Architecture:** Pure `RefCounted` scripts hold every new rule, and the views only read their answers:
- `BoardLayout` picks the arrangement (stacked or wings), the cell and a rect for every part;
- `UiStyle.form()` names the window form (landscape, upright, sideways);
- `PulseFace` turns the wave clock into what the Pulse button shows;
- `ContextButtons.side_for()` places Turn and Remove beside an operator.

The simulation is not touched. The board still replays a computed turn. Levels are JSON, proven by `verify_levels.gd` and `hint_player.gd`. Every new or changed English key lands in all six catalogs in the task that adds it.

**Tech Stack:** Godot 4.6 GDScript (static typing, `preload` consts, no `class_name`). Tests: the headless runner `tests/run_tests.gd`, the UI smoke scripts under `tests/ui/`, `screens/shots.gd`, the level tools and the i18n tools under `tests/`.

**Spec:** `docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md` (untracked at `ad40549`; Task 1 commits it with this plan). The approved mock is `.superpowers/mocks/2026-11-30/board-clean.html`. Read both with this plan. Line numbers here were checked against `ad40549` (build 0.32.0) on 2026-11-30; they drift as tasks land, so search for the named function. Where this plan corrects the spec, the plan is right.

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
# unit tests (exit code = failures); a filter runs matching file::method
$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null
$GODOT --headless --path . --script res://tests/run_tests.gd -- test_board_layout 2>/dev/null
# levels
$GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null
$GODOT --headless --path . --script res://tests/hint_player.gd 2>/dev/null
# i18n: 0 / 0 / 0, then exit 0 three ways
$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd 2>/dev/null
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --rtl 2>/dev/null
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --size 960x540 2>/dev/null
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --size 390x664 2>/dev/null
```

**The whole suite** (named in each release-close task) is: the unit runner; `verify_levels.gd`; `hint_player.gd` (also `-- --scramble` and `-- --late 1`); every smoke script listed in CLAUDE.md "Commands" (`smoke_autoloads`, `test_board_smoke`, `test_shell_smoke`, `test_debug_smoke`, `test_atmosphere_smoke`, `test_wave_timing_smoke`, `test_hud_layout_smoke`, `test_full_game`, `test_rewind_smoke`, `test_hint_smoke`, `test_menus_smoke`, `test_result_tabs_smoke`, `test_settings_tabs_smoke`, `test_language_smoke`, `test_touch_hints_smoke`, `test_rotation_smoke`, `test_splash_smoke`, `test_title_stage_smoke`, `test_title_fit_sweep`); `i18n_extract.gd` (0 / 0 / 0); `i18n_pseudo.gd` plain, `--rtl`, `--size 960x540`, `--size 390x664`; `shots.gd` at the release's size list; and the web export `$GODOT --headless --path . --export-release "Web" build/web/index.html`. Each exits 0.

## Global Constraints

Copied from the spec (sections 2 and 3); every task's requirements include them.

**Consent and play data**
- "`share_play_data` stays `off` until the player answers on the title. Nothing is sent at `off` (spec line 942); the in-memory `ActionLog` and the save's attempt count are game state, not sent; the attempt number (`attempts_<n>`) counts every finish, also before the answer (owner decided, item 7). "Not now" on the card stores nothing but its own counter and leaves `share_play_data` at `off` (item 6). Only the title's cards and Settings, Progress store terms 2. A log never carries actions from before the yes (15.28). Desktop is never asked (`play_data_consent.gd:234-235`)."
- "No new play data field, no new count kind, no new server schema."

**Accessibility**
- "Full keyboard play with rebindable keys (15.9); a screen reader hears every readout the eye sees; 44 px targets and 12 px text in CSS px (15.16, 15.25); high contrast; reduced motion (no smooth drains, no flashing); colour is never the only signal; WCAG 2.2.1: a time limit can be turned off or extended."
- "One named exception: the iPhone SE 1st gen held sideways in Safari (~568x270) is drawn at ~0.96 (~42 px targets, ~11.6 px text; C.3)."
- Anti-goal: "A keyboard, switch or screen-reader player loses a way to do or hear something that the removed panel gave them."

**Languages**
- "Seven languages, English text is the key, every new or changed key lands in all six catalogs in the same commit; Hebrew right to left with the board, the tray and the stage pinned left to right. Proper names stay English (15.20, 15.27)."
- Player text avoids "failed, wrong, mistake, lost (for the player)". "Lost" stays for particles.
- Cues: "at most 40 characters, no keys, no device-specific verbs"; levels 1-5 start with "New: ".

**Web and graphics**
- "One thread; the engine is ~14 MB (`index.wasm.gz` 9.4 MB + `index.pck` 4.9 MB). No new shader loop without the owner's yes (look spec section 7). The godot-aria shell is never edited; page additions go in the Web preset's `html/head_include`."
- "Every new view part asks `LookLevel`; Light graphics and the `GraphicsGuard` fallback keep working; Dark Stage tokens only (one red on the board: the refused edge)."
- Gauge colours do not change in this programme (game-look design lines 446-479 own them).

**Scope**
- "No change to any rule of the simulation (`GameSession`, `CascadeResolver`, operators, scoring formula, entropy, waiting Observers)."
- "Levels 11-25 keep their boards and solutions in this programme. Only their timer data and level 21's text change."
- "Level select, Settings and the result screen keep their layout ... They change only in words."
- "No change to the splash's look or its one press, and no "Skip to levels" door on it (owner decided, item 10)."
- "No chapter cards between worlds in this programme (owner decided, item 11: deferred until levels 1-10 are playtested)."
- Mock values that break a rule are built with the rule's value (spec B table): context buttons 44 px; count and key line 12 px (`UiStyle.text_px`); keys from `KeyBindings.label()`; star targets through `I18n.group_digits()`; gauge colours unchanged; level names read from the level.

**Repository**
- "Pure rules in `RefCounted` scripts, unit-tested; the board replays a computed turn; no `class_name`; `addons/` untouched."
- Two uncommitted edits are not ours: `project.godot` key order and `tests/ui/test_atmosphere_smoke.gd` (a blank line removed near the end of `_test_thin_gauge`). Never stage them. When the version is raised, stage only that line: in `project.godot` the key reorder sits in the same hunk as `config/version` (line 14), so split it in `git add -p` (`s`, or `e` to keep only the version line) and check `git diff --cached project.godot` shows one changed line. Tasks 7, 11 and 23 touch `test_atmosphere_smoke.gd`; stage their lines with `git add -p` and leave the blank-line hunk out.
- Commit only files the task names. Every commit ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, merge or deploy (deploying is a human step).
- Each script's `##` header is kept true; a new script opens with one. Anti-goal: "Tests are weakened to pass instead of moved to what still shows the rule." A deleted assert names, in the commit message, the test that now holds its rule.

**Owner decisions** (spec section 7, "Owner decided"). On 2026-12-01 the owner answered all 13 open items with "Take all"; no task waits on the owner. Where each lands:
- 1, World 5 countdown 90, 85, 80, 70, 60 s: Task 30.
- 2, level 1's clock from the first placement, level 1 only (`HOLD_GUIDE`): Task 31.
- 3, wave chips dropped: Task 16 (Task 9 keeps them as a header row only until then).
- 4, sideways phones supported, with the "turn upright" line on big boards: Task 17.
- 5, the par chip from level 2, display only, "used" = peak count: Task 24.
- 6, "Not now" as a 4th equal button, asked again at most twice: Task 5.
- 7, `attempts_<n>` is game state, level 1's first win not counted: spec text in Task 6; no code change (today's counting already does it).
- 8, old saves keep their stars, the build is raised, tutorial flags of 1-10 reset once, progress never wiped: Task 25.
- 9, the language bar first shows on the first title after level 1: spec text in Task 6; no code change (Part A causes it).
- 10, no splash door; 11, no chapter cards yet: no task (Scope above).
- 12, new days x0.85 per day from the day-1 table, floor 30 s: spec text in Task 32 (the narrative design's A.8); code belongs to narrative Phase 4.
- 13, keep the 3x3 level 1 at the 104 px cap: Task 22 Step 4 and the Part G checkpoints.
- One new question (spec item 14, level 1's hold on the story's new days) blocks nothing here.

## Review Focus

Failure modes the spec implies that no part's own tests would catch. Each line has its test in the owning task.

1. **A routed first-timer leaves level 1 sideways.** Settings, a language change or a layout flip on level 1 after a splash route must reopen level 1 with its wave, not the title; Escape / back from level 1 goes to level select; the music hold is released. Pinned in Task 1 (`_test_routed_start_survives_reloads`).
2. **A keyboard or screen-reader player loses a readout.** With the panel gone, Tab from Levels must reach every shown readout and control in the B.3 order, never a hidden part (a hidden context button, Remove on level 1, the chips when dropped), and each readout's spoken text must hold what the panel spoke (Observers' waiting sentence, gauge numbers, next wave). Pinned in Task 15 (`_test_tab_walk` at 1280x720, 390x664 and 752x290, also in Hebrew).
3. **Font scale 2.0 in Hebrew on the smallest sizes.** At 320x460 upright and 752x290 sideways the board must stay at or above its floor, nothing overlaps, and any scroll is a listed `LAYOUT_FALLBACKS` case. Pinned in Task 18 (`_test_matrix` font 2.0 rows).
4. **Safari's bars change the height mid-wave.** 390x664 <-> 390x750 and 750x340 <-> 750x370 during a replay, a rewind hold or an operator drag must re-fit without a reload, keep the press, and may switch stacked <-> wings only at that re-fit. Pinned in Task 14 (`_test_refit_keeps_the_press`) and Task 17.
5. **The countdown reaches 0:00 while the player is mid-gesture.** A drag, a hold-to-remove or an open context button at 0:00: the pulse fires once, the dragged operator ends on its old cell or its drop cell (never lost), and no refusal is logged. Pinned in Task 29 (`_test_auto_pulse_mid_drag`).

---

## File map

| File | Responsibility | Tasks |
|---|---|---|
| `src/menus/creator_splash.gd`, `src/main/main.gd` (header) | route a fresh save to level 1 | 1 |
| `src/menus/level_complete.gd`, `src/systems/attempt_analysis.gd`, `src/systems/missed_pattern.gd` | relief words, result side | 2 |
| `src/main/game_board.gd`, `src/systems/game_session.gd`, `src/grid/grid_manager.gd`, `src/menus/title_screen.gd`, `src/menus/level_select.gd`, `src/ui/hud.gd` | relief words, board side | 3 |
| `export_presets.cfg`, `src/ui/hud.gd` (`portrait_floor`) | page colour, small-phone rule | 4 |
| `src/ui/play_data_consent.gd`, `src/autoload/settings_manager.gd` | "Not now" | 5 |
| `src/ui/ui_style.gd`, `src/main/main.gd`, `screens/shots.gd` | form state, 320 floor, sideways form | 7, 17 |
| `src/ui/board_layout.gd` (new) | every size on the board screen | 8, 14, 17 |
| `src/ui/hud.gd`, `src/ui/hud.tscn`, `src/main/game_board.gd` | clean board parts on `BoardLayout` | 9-15 |
| `src/ui/score_display.gd`, `src/ui/observers_readout.gd` (new), `src/ui/combo_goals.gd` | count line | 10 |
| `src/ui/entropy_gauge.gd` | thin board-wide gauge | 11 |
| `src/ui/context_buttons.gd` (new) | Turn / Remove beside the operator | 12 |
| `src/ui/pulse_face.gd` (new), `src/ui/pulse_timer.gd` (removed) | countdown on Pulse | 13 |
| `src/systems/hud_reveal.gd`, `src/ui/hud_icons.gd` | reveal ids, Notes icon | 15, 16, 29 |
| `src/ui/wave_preview.gd`, `src/ui/wave_indicator.gd` | chips out | 16 |
| `src/systems/par_count.gd` (new) | the par chip | 24 |
| `src/levels/save_manager.gd` | one-time tutorial flag reset for old saves | 25, 29 |
| `src/levels/data/world_1/*.json`, `world_2/*.json`, `docs/superpowers/drafts/levels-1-10/` | levels 1-10 | 19-23 |
| `src/systems/wave_clock.gd`, `src/main/wave_pacer.gd` | no break before wave 1; `HOLD_GUIDE` | 27, 31 |
| `src/levels/data/world_*/*.json` (`auto_pulse`) | a countdown on every level | 28, 30 |
| `locale/{nl,he,ru,pl,uk,rm}.json` | every task that adds or changes text | 2, 3, 5, 9-13, 15-17, 22-24, 28, 29 |
| spec `2026-05-14-operator-matrix-design.md`, `CLAUDE.md`, `project.godot` (version only) | rulings 15.34-15.39, docs, build | 6, 18, 26, 32 |
| `docs/superpowers/specs/2026-11-20-narrative-design.md` | A.8 new days: the day table | 32 |

---

## Milestone 1 — Release 1: First run

Ships alone: routing, copy, two phone fixes on today's HUD. No layout rewrite.

### Task 1: Splash Continue opens level 1 on a save with no star

**Files:**
- Modify: `src/menus/creator_splash.gd:344-349` (`continue_to_title()` -> `continue_on()`), its callers at `:292-301`, header `:22`.
- Modify: `src/main/main.gd:32-39` (header: where the splash leads). `BACK_TARGETS` `&"splash": &"title"` (`:143`) stays.
- Modify: `CLAUDE.md` "Creator splash".
- Add: the design doc and this plan (`git add` both).
- Test: `tests/unit/test_splash_route.gd` (new), `tests/ui/test_splash_smoke.gd:477-520`, `tests/ui/test_shell_smoke.gd`, `tests/ui/test_rotation_smoke.gd` (check for a splash-to-title assumption).

**Interfaces:**
- Produces: `CreatorSplash.route_target(total_stars: int, has_level_one: bool) -> StringName` (static, pure): `&"game"` when `total_stars == 0 and has_level_one`, else `&"title"`. `CreatorSplash.continue_on() -> void` (keeps the `_leaving` guard, releases the music hold, navigates with `{"level_number": 1}` for `&"game"`). A missing `Shell.saves()` or `Shell.levels()` routes to the title.

- [ ] **Step 1: Write the unit test.** `test_splash_route::test_route`: `(0, true) -> &"game"`; `(1, true) -> &"title"`; `(0, false) -> &"title"`; `(5, false) -> &"title"`.
- [ ] **Step 2: Rewrite the smoke passes.** In `_test_continue_paths` the five paths (button, Confirm focused, Confirm unfocused, Escape, back request) expect `_screen_id() == &"game"` and the board's level number 1 on the scratch save; "continuing twice changes the screen once" stays. New `_test_continue_with_a_star()`: seed one star on level 1 through the save call `test_full_game` uses, then each path expects `&"title"`. New `_test_routed_start_survives_reloads()` (Review Focus 1): after a routed Continue, assert the music hold is released; place one operator; open Settings and come back, switch language to `nl` and back, flip 1280x720 -> 390x664 -> 1280x720; after each, assert `&"game"`, level 1, wave index 0 and the placed operator; then a back request opens `&"level_select"`. Put English and the window back.
- [ ] **Step 3: Run them; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_splash_route 2>/dev/null` (FAIL: no `route_target`) and `$GODOT --headless --path . --script res://tests/ui/test_splash_smoke.gd 2>/dev/null` (FAIL: lands on the title).
- [ ] **Step 4: Implement** `route_target()` and `continue_on()`; point every caller at `continue_on()`; fix the three headers and CLAUDE.md. `grep -rn "continue_to_title" src tests screens` gives no hits.
- [ ] **Step 5: Run again.** The two commands above, plus `test_shell_smoke.gd`, `test_rotation_smoke.gd`, `test_full_game.gd` (adds Main itself, starts on the title, no change). Expected: all exit 0.
- [ ] **Step 6: Commit** `First run: splash Continue opens level 1 on a save with no star (spec 15.37 draft)`.

---

### Task 2: Words of relief on the result screen and in the analysis

**Files:**
- Modify: `src/menus/level_complete.gd:313,1153,1202,1264,1890,1929,2240-2241,2946,2991`; `src/systems/attempt_analysis.gd:165,207,248,250`; `src/systems/missed_pattern.gd:264,553`.
- Modify: `locale/{nl,he,ru,pl,uk,rm}.json`.
- Test: `tests/unit/test_attempt_analysis.gd`, `tests/unit/test_missed_pattern.gd`, `tests/ui/test_result_tabs_smoke.gd`, `tests/ui/test_full_game.gd:569,643,652` ("What went wrong" pass), `tests/ui/test_shell_smoke.gd:1284,1334,1434-1471,1519-1549` (result heading, "What went wrong", "Pattern you missed", "No mistakes."), `tests/ui/test_language_smoke.gd:778`; comments naming the old words in `tests/ui/test_rotation_smoke.gd`.

**Interfaces:** none new. Rows 1-4 and 13-17 of the spec's Part F table, exactly:
- "What happened"; "What happened, most costly first."
- "Retry with notes on the board"
- "Note %d of %d. %s"; "And %s more smaller note(s)." (`I18n.tn`, 3 plural forms in ru/pl/uk)
- "A pattern to try" (all three keys); "A pattern to try: %s. %s"
- "Nothing to note."; the analysis word "notes"
- "Note %d above is this pattern: try that one first."
- Row 17: the descriptions reworded with "notes" and "your last try".

- [ ] **Step 1: Move the asserts.** Every test that compares one of the old English texts compares the new one. Add `test_attempt_analysis::test_no_blame_words`: for a sample attempt record with 3 mistakes, the joined player text of `analyse()`'s output contains none of `"mistake"`, `"wrong"`, `"failed"` (case-insensitive).
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_attempt_analysis test_missed_pattern 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_result_tabs_smoke.gd 2>/dev/null`. Expected: FAIL on the old texts.
- [ ] **Step 3: Implement.** Change the keys in code. Add the new keys to all six catalogs (ru/uk follow `test_ru_glossary`), then `$GODOT --headless --path . --script res://tests/i18n_extract.gd -- --prune 2>/dev/null`.
- [ ] **Step 4: Run again.** The filters above, `test_full_game.gd`, `test_i18n`, `test_ru_glossary`, `i18n_extract.gd` (0 / 0 / 0) and `i18n_pseudo.gd -- --only result_fail,result_win,result_win3` (or the full run). Expected: exit 0.
- [ ] **Step 5: Commit** `Copy: the result screen speaks of notes, not mistakes (spec 15.39 draft)`.

---

### Task 3: Words of relief on the board, the title and level select

**Files:**
- Modify: `src/main/game_board.gd:1919-1920,3086,5276,5282,5284-5285,5608,5895`; `src/systems/game_session.gd:196`; `src/grid/grid_manager.gd:216`; `src/menus/title_screen.gd:209`; `src/menus/level_select.gd:708-714`; `src/ui/hud.gd:1138-1140,1599`; `src/menus/level_complete.gd:771`.
- Modify: `locale/*.json`.
- Test: `tests/ui/test_board_smoke.gd` (incl. `:1655` "Show mistakes" / "Mistake markers hidden."), `tests/ui/test_hint_smoke.gd`, `tests/ui/test_rewind_smoke.gd`, `tests/ui/test_menus_smoke.gd`, `tests/ui/test_hud_layout_smoke.gd:1624` ("Show mistakes"), `tests/unit/test_robustness.gd:334` (the locked text), `tests/unit/test_grid_manager.gd:69` and `tests/unit/test_level_verifier.gd:156` ("cell already holds an operator").

**Interfaces:** rows 5-12 and 18 of Part F, exactly:
- Hint dead end: "This try can't be won from here. Rewind a wave or restart."; on levels where `HudReveal.shown(&"RewindControl", level, show_all)` is false: "This try can't be won from here. Restart for a fresh start."
- Spoken end: "... This try is over; Retry starts fresh." (overload and stasis).
- "NOT YET"; "Not yet"; "Not yet. %s".
- "Operators can change once the pulse has finished."
- "This cell is taken. Pick an empty cell, or move the operator first."
- Level select: a visible caption on a locked card from the existing key "Earn at least one star on level %d to unlock it."
- Title pitch: "Guide light into calm. Your first win takes a minute." It has no `%s`: `title_screen.gd:763` drops `% Names.EQUILIBRIUM`, and the `PITCH` comment at `:208` changes with it.
- Notes toggle: "Show notes" / "Hide notes"; names "Notes: shown" / "Notes: hidden"; tooltip and description "Shows or hides the notes from your last try on the cells." The toggle's announcement (`game_board.gd:5608`, today "Mistake markers shown." / "Mistake markers hidden.") becomes "Notes shown." / "Notes hidden." (not in Part F; proposed here so the spoken text matches the button).
- "Rewind did not work: the earlier waves could not be played again. Nothing was changed."; "Rewind did not work. Nothing was changed."

- [ ] **Step 1: Sweep.** Run `grep -rn "mistake\|went wrong\|failed\|Level failed\|wrong" src --include="*.gd"` (bash) and add any player-text row it finds that Parts F and Task 2 miss to this task's list. Debug-only texts stay.
- [ ] **Step 2: Move the asserts and add two.** `test_hint_smoke::_test_dead_end_words`: on level 3 (no Rewind) the dead-end status is the Restart form; on level 10 the Rewind form. `test_menus_smoke`: a locked card in level select shows a visible label whose text is the unlock caption for its level, at 1280x720 and 390x664.
- [ ] **Step 3: Run; they should fail.** The smoke scripts above. Expected: FAIL on the old texts and the missing caption.
- [ ] **Step 4: Implement.** Keys in code, all six catalogs, `i18n_extract.gd -- --prune`.
- [ ] **Step 5: Run again.** The smoke scripts, the unit runner, `i18n_extract.gd` (0 / 0 / 0), `i18n_pseudo.gd` plain and `--rtl`. Expected: exit 0.
- [ ] **Step 6: Commit** `Copy: refusals and endings name the next step (spec 15.39 draft)`.

---

### Task 4: Phones on today's HUD: the page colour and the small-phone rule

**Files:**
- Modify: `export_presets.cfg:31` (Web preset `html/head_include`: append `<style>html,body{background:#030304}</style>`; keep the existing script and styles; no `viewport-fit=cover`).
- Modify: `src/ui/hud.gd:1875-1888` (`PORTRAIT_SMALL` -> `SMALL_PHONE_MIN_W: float = 360.0`, `SMALL_PHONE_MIN_H: float = 600.0`; `portrait_floor()` and the PORTRAIT header).
- Modify: `CLAUDE.md` ("PWA in landscape" -> "PWA in any orientation").
- Test: `tests/unit/test_web_preset.gd`, `tests/unit/test_hud_strip.gd` (floor cases), `tests/ui/test_hud_layout_smoke.gd` (`STRIP_FALLBACKS`).

**Interfaces:**
- Produces: `Hud.portrait_floor(view: Vector2, level: int) -> float` (same signature): `UiStyle.PORTRAIT_MIN_CELL` when `view.x < 360 or view.y < 600`, else 44 on levels 1-12 and 28 after.

- [ ] **Step 1: Write the tests.** `test_web_preset::test_page_ground_is_the_stage_colour`: the Web preset's `head_include` contains `html,body{background:#030304}` and does not contain `viewport-fit`. `test_hud_strip::test_small_phone_rule`: `portrait_floor(Vector2(360,664),1) == 44`, `(360,612),1 == 44`, `(375,553),1 == 24`, `(320,460),1 == 24`, `(390,664),13 == 28`, `(375,635),1 == 44`.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_web_preset test_hud_strip 2>/dev/null`. Expected: FAIL (no page style; 360 wide is small today).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Re-measure.** `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null`. Update `STRIP_FALLBACKS` (and `hud.gd` PORTRAIT text) to the printed cases; each new entry carries its reason. Then `screens/shots.gd -- --size 360x664`, `--size 375x635`, `--size 360x560` and `--size 390x664`: "short by 0" everywhere.
- [ ] **Step 5: Run again.** The unit filter and the layout smoke. Expected: exit 0.
- [ ] **Step 6: Commit** `Phones: stage-coloured page; 360-wide Androids keep the 44 px floor (spec 15.35 draft)`.

---

### Task 5: "Not now" on the play data card

Owner decided (item 6, "Take all", 2026-12-01): a 4th equal button with focus and Escape; asked again on the next launch, at most twice, then only in Settings. "Asked again at most twice" means the card is shown on at most three launches: the third "Not now" ends the title's question.

**Files:** `src/ui/play_data_consent.gd` (the button; `mode_to_ask()` at `:233`), `src/autoload/settings_manager.gd` (`play_data_not_now: int`, section `play_data`, read back defensively and clamped to 0-3; Reset progress sets it to 0), `src/menus/title_screen.gd` (`show_consent()` at `:434`), `locale/*.json`. Test: `tests/unit/test_settings_play_data.gd`, `tests/ui/test_menus_smoke.gd` (consent pass).

**Interfaces:**
- `SettingsManager.play_data_not_now: int` (0-3), `SettingsManager.note_not_now() -> void` (+1, saved); `PlayDataConsent.NOT_NOW_MAX: int = 3`.
- `PlayDataConsent.asked_this_launch: bool` (static; set when the card is shown; a test puts it back to false): `mode_to_ask()` returns `&""` while it is true after a "Not now", so the card never comes back in the same launch.
- `mode_to_ask()` returns `&""` once `play_data_not_now >= NOT_NOW_MAX` and `play_data_asked` is false; Settings, Progress keeps its "Share play data" row as the one place to answer.
- "Not now" stores nothing but the counter: `share_play_data` stays `&"off"`, `play_data_asked` stays false, `play_data_age_ok` and `play_data_terms` are not touched, nothing is queued or sent, and the title menu is enabled again.
- Focus and Escape go to "Not now" (Escape was Level counts only). The age and terms cards keep their own focus and Escape (No; Keep what I share now).

- [ ] **Step 1: Tests.**
  - `test_settings_play_data::test_not_now_stores_only_the_counter`: after one "Not now", `play_data_not_now == 1`, `share_play_data == &"off"`, `play_data_asked == false`, `play_data_age_ok` unchanged; a recorder `PlayTelemetry` platform records no request.
  - `test_settings_play_data::test_not_now_asks_at_most_three_launches`: on a scratch settings file, with `asked_this_launch` put back to false between "launches" and `load_from_disk()` each time: launches 1, 2 and 3 return the choices mode from `mode_to_ask()`; after three "Not now" answers launch 4 returns `&""`; `share_play_data == &"off"` throughout.
  - `test_settings_play_data::test_not_now_once_per_launch`: after a "Not now", a second `mode_to_ask()` in the same launch returns `&""`.
  - `test_settings_play_data::test_answer_after_not_now_ends_the_question`: one "Not now", then "Level counts only" on the next launch: `play_data_asked == true`, `mode_to_ask() == &""`.
  - `test_settings_play_data::test_not_now_counter_read_back_defensively`: a stored `-4` reads as 0, `9` as 3, a string as 0.
  - Consent pass of `test_menus_smoke` (web forced with `PlayTelemetry.web_override = 1`, put back to -1): the choices card has 4 buttons of equal width (within 1 px); the focus owner is "Not now"; Escape answers "Not now", closes the card and leaves the title menu enabled; at 960x540 and 390x664 the four buttons fit with 44 px targets.
- [ ] **Step 2: Run; FAIL.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_settings_play_data 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_menus_smoke.gd 2>/dev/null`.
- [ ] **Step 3: Implement**, the key "Not now" in all six catalogs.
- [ ] **Step 4: Run again;** add `i18n_extract.gd` (0 / 0 / 0) and `i18n_pseudo.gd -- --only title_consent` (plain and `--rtl`). Expected: exit 0.
- [ ] **Step 5: Commit** `Play data card: Not now, asked again at most twice (spec 15.37 draft)`.

---

### Task 6: Release 1 close

**Files:**
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new 15.37 and 15.39 from the design's appendix; dated amendment bullets on 15.11, 15.16, 15.21 and 15.22 pointing at them; the 15.22 sentence on the language bar's first show now reads "on the first title of a launch" (owner decided, item 9)).
- Modify: `project.godot` (`application/config/version` +0.1; that hunk only), `CLAUDE.md` (copy and routing lines if Tasks 1-5 missed one; the Play data paragraph gains "Not now" and its counter, and says the attempt number is game state).

- [ ] **Step 1: Write the spec texts.** 15.37 in full, with the "Not now" sentences (item 6) and the sentence that the attempt number is game state, counted on every finish, also before the answer (item 7). The 15.21 amendment bullet names both, and says the question no longer "never returns": it returns on the next launch, at most twice.
- [ ] **Step 2: Raise the build.**
- [ ] **Step 3: Run the whole suite** with `shots.gd` at 1280x720, `--size 960x540`, `--size 390x664`, `--size 360x560`, `--size 360x664`, `--touch --size 390x664` and `--lang he --size 390x664`, plus `--only title_consent` at 960x540 and 390x664. Expected: every command exits 0; shots "short by 0".
- [ ] **Step 4: Commit** `Release 1: first run, Not now and words of relief; build 0.33.0`.

**Checkpoint (human, Part G baseline).** Five watched sessions on the release 1 build, per the spec's Part G script, before Milestone 2 merges. Notes go in a dated file under `docs/superpowers/`. Not a coding task.

---

## Milestone 2 — Release 2: The clean board

Ships alone on today's levels and today's timer data. It includes Task 16 (the wave chips go, item 3) and Task 17 (the sideways phone form, item 4); both were decided by the owner on 2026-12-01, so the release does not ship without them.

### Task 7: Window forms in `UiStyle` and the 320 x 540 upright floor

**Files:**
- Modify: `src/ui/ui_style.gd:454-461` (`PORTRAIT_MIN`), `:842-861` (`content_base_size`), `:894-905` (form state).
- Modify: every caller of `content_base_size(` and `set_portrait_form(` (`grep -rn` in `src tests screens`). Today: `src/main/main.gd:203,242,426` (`_fit_window()` at `:411`), `screens/shots.gd:335`, `tests/ui/test_settings_tabs_smoke.gd:1025`, `tests/ui/test_atmosphere_smoke.gd:433,453` (stage with `git add -p`, see Global Constraints), `tests/ui/test_menus_smoke.gd:333,880,1171`, `tests/ui/test_language_smoke.gd:481,610`, `tests/ui/test_hint_smoke.gd:546,573`, `tests/ui/test_hud_layout_smoke.gd:1229,1235,1753,1755`.
- Test: `tests/unit/test_ui_style.gd:570-580,615-625,668-692`.

**Interfaces:**
- Produces: `UiStyle.FORM_LANDSCAPE: StringName = &"landscape"`, `FORM_UPRIGHT = &"upright"`, `FORM_SIDEWAYS = &"sideways"`; `static func form() -> StringName` (default `FORM_LANDSCAPE`); `static func set_form(value: StringName) -> void`; `static func portrait_form() -> bool` stays as `form() == FORM_UPRIGHT`; `set_portrait_form(on)` is removed (callers use `set_form`); `content_base_size(window_px: Vector2, screen_scale: float = 1.0, window_form: StringName = FORM_LANDSCAPE) -> Vector2i`; `PORTRAIT_MIN: Vector2 = Vector2(320, 540)`. `FORM_SIDEWAYS` is accepted and laid out as landscape until Task 17.

- [ ] **Step 1: Move and add the tests.** `test_portrait_form_flag` becomes `test_form_state`: default `&"landscape"`; `set_form(&"upright")` makes `portrait_form()` true; `set_form(&"sideways")` keeps it false; put back `&"landscape"`. `PORTRAIT_MIN == Vector2(320, 540)`. The 1.0-scale floor at `:620` becomes `content_base_size(Vector2(320,540),1.0,&"upright") == Vector2i(320,540)`; `(360,560)` stays `(360,560)`; `(320,460)` gives `.y == 540` and `.x == roundi(320.0*540.0/460.0)`. Landscape cases at `:578` and `:671` unchanged with `&"landscape"`; the "portrait=false is the old call" line compares the default argument.
- [ ] **Step 2: Run; FAIL.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_ui_style 2>/dev/null`.
- [ ] **Step 3: Implement** and update every caller. `grep -rn "set_portrait_form" src tests screens` gives no hits.
- [ ] **Step 4: Run again.** The unit filter, `test_rotation_smoke.gd`, `test_hud_layout_smoke.gd`, `shots.gd -- --size 320x460` and `--size 344x780`. Expected: unit and smoke exit 0; at 320 wide today's HUD may report shortfalls (the clean board fixes them in Task 9), so record them, do not gate on them.
- [ ] **Step 5: Commit** `UiStyle: a named window form; upright laid out from 320x540 (spec 15.35 draft)`.

---

### Task 8: `BoardLayout`, the one plan for every size

**Files:**
- Create: `src/ui/board_layout.gd` (pure `RefCounted`, `##` header with the rule, both give-way orders, the upright rows and the spare-height rule).
- Create: `tests/unit/test_board_layout.gd`.
- Create (scratch, not committed): a script outside the repo that loads `main.tscn` at each C.4 size and prints the natural sizes of today's header parts that already exist (level line, wave readout, score, help sentence, tray, round buttons, Pulse). Parts that do not exist yet (count line, combo line, context row, wings) take the mock's values (`.superpowers/mocks/2026-11-30/board-clean.html`). Commit only the fixtures; Task 9 Step 5 measures the real parts and updates `PARTS_*`.

**Interfaces:**
- Produces:
  - `const BoardLayout := preload("res://src/ui/board_layout.gd")`
  - `const STACKED: StringName = &"stacked"`, `const WINGS: StringName = &"wings"`
  - constants (points at scale 1, scaled by `UiStyle.px()`): `EDGE = 16`, `EDGE_UPRIGHT = 10`, `EDGE_SIDEWAYS = 8`, `GAP = 12`, `GAP_TIGHT = 8`, `ROW_GAP = 16`, `ROUND = 44`, `TRAY_TILE = 56`, `TRAY_TILE_TIGHT = 44`, `GAUGE_H = 18`, `PULSE_MIN_W = 96`, `PULSE_MAX_W = 150`, `CELL_MIN = 24`, `MAX_CELL = 104`, `TABLET_PULSE_MAX = 220`, `LOST_MARK_REACH = 0.45`. `BoardLayout` preloads only `ui_style.gd`, never `hud.gd` or `game_board.gd` (both will preload it: a cycle). It owns the three values; `GameBoard.MAX_CELL_SIZE` (`game_board.gd:554`), `GameBoard.LOST_MARK_REACH` (`:560`) and `Hud.TABLET_PULSE_MAX` (`hud.gd:500`) become aliases of them (`const MAX_CELL_SIZE: float = BoardLayout.MAX_CELL`).
  - give-way step ids, in order: stacked `[&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line", &"cell_to_floor", &"page_scroll"]`; wings `[&"help_one_line", &"tray_44", &"combo_icons", &"gaps", &"wing_scroll"]`; upright rows `[&"tray_words", &"tray_row"]`.
  - `static func cell_floor(view: Vector2, window_form: StringName, level_number: int) -> float`: 44 in landscape and sideways; upright 44 on levels 1-12, 28 after, 24 when `view.x < 360 or view.y < 600` (moves here from `Hud.portrait_floor()`, which then calls it).
  - `static func margin(view: Vector2, window_form: StringName, cell: float) -> float`: 16 in landscape, `UiStyle.COMPACT_BOARD_MARGIN` (6) when compact, `LOST_MARK_REACH * cell` in tall landscape and upright, `EDGE_SIDEWAYS` (8) in sideways.
  - `static func mirrored(result: Dictionary, view_width: float) -> Dictionary`: the same plan with every rect but `&"board"` flipped about the view's middle (right to left); the board rect keeps its x.
  - A part that is absent from `parts` or has a zero size (the key line on touch, combo line on a level with no combo goal) gets no rect and no space.
  - `static func plan(view: Vector2, window_form: StringName, grid: Vector2i, level_number: int, font_scale: float, parts: Dictionary) -> Dictionary`. `parts` maps `&"corners"`, `&"level_line"`, `&"count_line"`, `&"combo_line"`, `&"help"`, `&"help_one"`, `&"row"`, `&"row_upright"`, `&"key_line"`, `&"wing_left"`, `&"wing_right"`, `&"tray"` to their natural `Vector2`. Returns `{&"arrangement": StringName, &"cell": float, &"floor": float, &"steps": Array[StringName], &"rects": Dictionary}`; rect ids `&"levels"`, `&"flag"`, `&"settings"`, `&"level_line"`, `&"count_line"`, `&"combo_line"`, `&"help"`, `&"gauge"`, `&"board"`, `&"row"`, `&"row_2"`, `&"row_3"`, `&"pulse"`, `&"key_line"`, `&"wing_left"`, `&"wing_right"` (absent when not shown).
- Rule: compute both cells; use stacked when its cell is at least the floor or at least the wings cell, else wings; cell clamped to `[CELL_MIN, MAX_CELL_SIZE]`. Upright never uses wings. Sideways always uses wings (Task 17).

- [ ] **Step 1: Write the tests** (sizes from spec C.4; fixtures `PARTS_LANDSCAPE`, `PARTS_COMPACT`, `PARTS_UPRIGHT` from the measuring script):
  - `test_stacked_when_it_meets_the_floor`: 1280x720, 5x5 -> `STACKED`, cell in `[44, 104]`.
  - `test_twelve_rows_at_960_keep_44`: 960x540, 12x12 -> `WINGS`, `cell == 44`, board height 528.
  - `test_rule_prefers_stacked_on_ties`: a fixture where both cells are equal -> `STACKED`.
  - `test_cell_bounds`: every C.4 size x grids 3x3, 5x5, 8x8, 10x10, 12x12: `24 <= cell <= 104`.
  - `test_cell_floor`: landscape 44; upright `(360,664)` L1 44, L13 28; `(375,553)` 24; `(320,460)` 24.
  - `test_margin`: 1280x720 16; 960x540 6; 1366x1024 tall and 390x664 upright `0.45 * cell`.
  - `test_board_centred_in_width`: stacked, `abs(board.get_center().x - view.x / 2) <= 1`.
  - `test_give_way_order_stacked`: with growing `&"help"` and `&"row"` heights at 390x664, `steps` is always a prefix of the stacked order.
  - `test_give_way_order_wings`: at 752x290 with a 3-type tray, `steps` is a prefix of the wings order.
  - `test_upright_rows`: 320x540 -> `pulse.size.x` in `[96, 150]`, Pulse rect touches the bottom and trailing edges (less `EDGE_UPRIGHT`), at most 3 rows, `&"tray_words"` comes before `&"tray_row"`; 768x1024 -> `pulse.size.x <= 220`.
  - `test_spare_height`: 360x712 upright, 5x5: header top at 10, last row bottom at 702, board centred between them, cell equals the width limit.
  - `test_rects_inside_and_apart`: every size and grid: every rect inside the view, no two overlap.
  - `test_absent_parts_take_no_space`: `&"key_line"` with size zero -> no `&"key_line"` rect and the same cell as with the part left out.
  - `test_mirrored`: at 390x664, `mirrored()` puts `&"levels"` at the top right and `&"pulse"` at the bottom left; the board rect is unchanged.
  - `test_aliases`: `GameBoard.MAX_CELL_SIZE == BoardLayout.MAX_CELL`, `GameBoard.LOST_MARK_REACH == BoardLayout.LOST_MARK_REACH`, `Hud.TABLET_PULSE_MAX == BoardLayout.TABLET_PULSE_MAX` (the test may preload all three; the scripts may not preload each other).
- [ ] **Step 2: Run; FAIL.** `-- test_board_layout` (no script).
- [ ] **Step 3: Implement** `cell_floor()`, `margin()`, `plan()`; make `Hud.portrait_floor()` call `cell_floor()` (Task 4's test still passes).
- [ ] **Step 4: Run again.** `-- test_board_layout test_hud_strip`. Expected: PASS.
- [ ] **Step 5: Commit** `BoardLayout: one pure plan for stacked and wings (spec 15.34 draft)`.

---

### Task 9: The board screen on `BoardLayout`, stacked: corners, header, help, control row, key line

**Files:**
- Modify: `src/ui/hud.gd` — remove the rail `Panel` (`:1401`), `ControlPanel` (`:1627`), `InfoStrip` (`:1630`), `StripFlow` (`:1645`), `StatusRow` (`:1673`), `TrayLine` (`:2179`), `strip_plan()` / `strip_cut()` / `strip_keep()` / `flow_lines()` / `_fit_tall_rail()` / `_link_strip()` and the TALL RAIL, TABLET PANEL, PORTRAIT and CUE LINES header sections; build the parts of spec B.1 and place them from `BoardLayout.plan()` on every re-fit. `board_area()` / `board_area_changed` stay. `reserved_width_for()` returns 0 everywhere, then is removed with its callers.
- Modify: `src/main/game_board.gd:2618-2631` (`board_cell_for()` takes the plan's cell), the board's position from the plan.
- Modify: `src/ui/ui_style.gd:541-543,580-582` (drop `PanelRail` / `PanelRailCompact` variations and their theme entries if unused); `src/ui/hud.gd:1591-1592` (`MenuButton`: word "Menu" -> "Levels", icon `&"levels"`) and its tooltip at `:1037-1038`. `main.gd`'s `BACK_TARGETS` (game -> level_select, `:142-148`) already matches and stays.
- Modify: `locale/*.json` (new key-line entries: the tray range and Pulse, using the same template as the existing entries).
- Test: `tests/ui/test_hud_layout_smoke.gd` (rewritten around the plan), `tests/unit/test_hud_strip.gd` (deleted; its rules now in `test_board_layout`), `tests/ui/test_board_smoke.gd`, `tests/ui/test_touch_hints_smoke.gd`.

**Interfaces:**
- Consumes: `BoardLayout.plan()`, `cell_floor()`, `margin()` (Task 8); `UiStyle.form()` (Task 7).
- Produces: `Hud.layout_plan() -> Dictionary` (the last plan, for tests); `Hud.help_label() -> Label` (the help sentence, today's `Status`, 14 px, at most 2 lines, `set_status()` signature unchanged); `Hud.key_line_text() -> String` now `"1-4 pick · R turn · X remove · B rewind · H hint · T tutorial · P pulse"` at default bindings, built from `KeyBindings.label(&"select_op_1")`..`(&"select_op_4")`, the shown controls' actions and `&"start_pulse"`; `Hud.LAYOUT_FALLBACKS` lives in the smoke test.
- The wave chips (`WavePreview`) stay only until Task 16 in this release, as one header row under the count line that gives way before the help sentence's second line, so Task 9's tests have a place for them. The owner decided to drop them (item 3); Task 16 removes the row.

- [ ] **Step 1: Rewrite the layout smoke.** Replace `STRIP_FALLBACKS` and `CUE_CUT` with one `LAYOUT_FALLBACKS: PackedStringArray` of `"size level step reason"` lines. New `_test_clean_board()` on levels 1, 5, 9, 13, 18, 23, 25 at 1280x720, 1024x600, 960x540, 1366x1024, 390x664, 360x560: no node named `Panel`, `ControlPanel`, `InfoStrip`, `StripFlow`, `TrayLine`; every visible button at least 44x44; every visible text at least 12 px; the Levels button top left and Settings top right within 16 px (10 upright); the board centred in the width in stacked; Pulse in the bottom trailing corner upright; the plan's steps past `&"gaps"` equal the matching `LAYOUT_FALLBACKS` lines exactly. Keep the existing font scale 2.0, Hebrew, touch, "Show all controls" and every-tutorial-step passes, asserting against the plan's rects.
- [ ] **Step 2: Map the deleted strip tests.** For each test in `test_hud_strip.gd`, name the `test_board_layout` test that now holds its rule in the commit message; add one there if none does.
- [ ] **Step 3: Run; FAIL.** `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null`.
- [ ] **Step 4: Implement.** Corners are glass pills (`UiStyle.pill_button_box()`), Pulse the one filled pill; no `calm_box()` backings; the key line hides on touch and is the first part to give way.
- [ ] **Step 5: Run again.** The layout smoke, `test_board_smoke`, `test_touch_hints_smoke`, `test_rewind_smoke` (RewindControl keeps its press-down rule), `test_language_smoke`, the unit runner, `i18n_extract.gd`, `i18n_pseudo.gd` plain and `--size 390x664`. Expected: exit 0. Then print `Hud.layout_plan()` parts at the C.4 sizes and replace any mock-valued `PARTS_*` fixture in `test_board_layout.gd` with the measured size; `-- test_board_layout` still passes.
- [ ] **Step 6: Shots.** `shots.gd` at 1280x720, `--size 960x540`, `--size 390x664`, `--size 360x560`, `--size 320x460`: "short by 0".
- [ ] **Step 7: Commit** `Board screen: no side panel; header, help, control row and key line on BoardLayout (spec 15.34 draft)`.

---

### Task 10: The count line: star targets, score gain, Observers readout, combo row

**Files:**
- Create: `src/ui/observers_readout.gd` (replaces the `ZoneProgress` rows, `hud.gd:1493`).
- Modify: `src/ui/score_display.gd` (gain text), `src/ui/combo_goals.gd` (one line "Needs: %s" for stacked), `src/ui/hud.gd` (count line order: wave readout · score · three star marks with targets · Observers readout · combo row), `src/systems/hud_reveal.gd` (`FIXED_IDS`: `&"ZoneProgress"` -> `&"ObserversReadout"`; `POINT_TARGET_IDS[&"collectors"]` -> `&"ObserversReadout"`), `src/main/game_board.gd:1148-1152` (the `collectors` tutorial target today calls `_hud.info_last_focus()`; it points at the Observers readout), `locale/*.json`.
- Test: `tests/unit/test_observers_readout.gd` (new), `tests/unit/test_hud_reveal.gd`, `tests/ui/test_hud_layout_smoke.gd` (waiting pass; the node name lists at `:241-254` name `ZoneProgress`), `tests/ui/test_touch_hints_smoke.gd:82-89` (same name list), `tests/ui/test_rewind_smoke.gd` (waiting pass).

**Interfaces:**
- Produces: `ObserversReadout.text_for(satisfied: int, total: int) -> String` ("◎ 1/2"); `ObserversReadout.spoken_for(zones: Array[Dictionary]) -> String` (each Observer's progress and waiting sentence, the same keys the rows used; reads `zone_need()`, never `required`); `ObserversReadout.WAIT_CHIP_BELOW: float = GridCell.MARKS_MIN_EXTENT` (48): under it on a waiting level the readout shows "O2 waits ◔◔" (`Names.observer_tag()`). `ScoreDisplay.GAIN_SECONDS: float = 1.5`; the gain "+4,175" via `I18n.group_digits()`, appears and leaves with no motion under reduced motion. Star targets via `I18n.group_digits()`.

- [ ] **Step 1: Tests.** `test_observers_readout`: `text_for(1, 2) == "◎ 1/2"`; `spoken_for()` of two zones (one waiting with 2 marks) contains both Observer names, "2" marks' sentence and each `d/need`. `test_hud_reveal::test_every_tutorial_point_is_shown` passes with `collectors -> ObserversReadout`. Layout smoke `_test_count_line` on level 19 at 1280x720 and 390x664: the readout is focusable, its `accessibility_description` equals `spoken_for()`; at 390x664 (cell under 48) the chip form shows. A score change during replay shows "+" text for 1.5 s (driven with `step()`), none of it moves under reduced motion.
- [ ] **Step 2: Run; FAIL.** `-- test_observers_readout test_hud_reveal` and the layout smoke.
- [ ] **Step 3: Implement**, keys in all six catalogs ("Needs: %s", the wait chip "%s waits").
- [ ] **Step 4: Run again,** plus `test_rewind_smoke.gd`, `i18n_pseudo.gd -- --only waiting`. Expected: exit 0.
- [ ] **Step 5: Commit** `Count line: star targets, score gain, Observers readout (spec 15.34 draft)`.

---

### Task 11: The thin board-wide gauge

**Files:**
- Modify: `src/ui/entropy_gauge.gd` (THIN form becomes the only board form: 18 px tall, the board's width, the Equilibrium box, the now tick, the ◇ prediction, the advice arrow beside ◇; words "BASIS / EQUILIBRIUM / OVERLORD" from `Names` above it when the board is at least 360 px wide).
- Modify: `src/ui/hud.gd` (a tap on the gauge on touch writes its readout into the help sentence for 4 s), `locale/*.json`.
- Create: `tests/unit/test_entropy_gauge.gd` (no gauge unit test exists today).
- Test: that file, `tests/ui/test_atmosphere_smoke.gd` (stage only the lines this task adds; the file has an unrelated uncommitted edit: use `git add -p`).

**Interfaces:**
- Produces: `EntropyGauge.WORDS_MIN_WIDTH: float = 360.0`, `EntropyGauge.HEIGHT: float = 18.0` (replaces `THIN_HEIGHT` 24 at `entropy_gauge.gd:70`); `static func words_shown(width: float) -> bool`; `static func readout_text(chaos: int, next: int, direction: int) -> String` with the key "Chaos %d%% · next %d%% · %s", where `direction` is the existing `EntropyMood.PUSH_*` value that `advice()` (`:197`) returns and the last slot is the existing `advice_text(direction)` (`:211`), so no second advice vocabulary appears; `Hud.show_help_for(text: String, seconds: float) -> void` (restores the previous help sentence after `seconds`). Numbers and advice stay in the gauge's accessible text and tooltip. Colours unchanged.

- [ ] **Step 1: Tests.** `words_shown(width)` false at 359, true at 360. `readout_text(45, 52, d)` for each `EntropyMood.PUSH_*` value `d` equals `"Chaos 45% · next 52% · " + EntropyGauge.advice_text(d)`. Atmosphere smoke: on level 7 at 390x664 with `KeyHints.touch_override = 1`, a tap on the gauge sets the help text to the readout; after `step(4.0)` it is back. The arrow is a shape (asserted by its draw call list), never colour alone.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_entropy_gauge 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_atmosphere_smoke.gd 2>/dev/null`. Expected: FAIL (no `words_shown` / `readout_text`; a tap sets no readout).
- [ ] **Step 3: Implement**, the keys in all six catalogs.
- [ ] **Step 4: Run again,** plus `test_hud_layout_smoke.gd` and `i18n_pseudo.gd -- --rtl`. Expected: exit 0.
- [ ] **Step 5: Commit** `Gauge: one thin line over the board; touch reads it into the help sentence (spec 15.34 draft)`.

---

### Task 12: Context buttons: Turn and Remove beside the operator

**Files:**
- Create: `src/ui/context_buttons.gd` (a Control with two 44 px round icon buttons, `HudIcons` `&"rotate"` and `&"remove"`, names "Turn" / "Remove" as today's buttons, keycap tooltips as today, `HudReveal` ids `&"RotateButton"` / `&"RemoveButton"` kept).
- Modify: `src/ui/hud.gd:1521-1533` (remove `EditRow`), `src/main/game_board.gd` (show on selection or when the cursor rests on an operator's cell while planning; hide otherwise; tab links cell -> Turn -> Remove -> next control).
- Test: `tests/unit/test_context_buttons.gd` (new), `tests/ui/test_board_smoke.gd`, `tests/ui/test_touch_hints_smoke.gd`.

**Interfaces:**
- Produces: `ContextButtons.side_for(op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2], size: Vector2) -> StringName` (pure static): `&"trailing"`, else `&"leading"`, else `&"above"`; the chosen rect never overlaps `op` or any `blocked` rect and stays inside `view`. Trailing follows the locale (left in Hebrew); the inner order Turn, Remove stays left to right. `GameBoard.context_target() -> Vector2i` (the cell the buttons act on, `NO_CELL` when hidden).

- [ ] **Step 1: Tests.** `test_context_buttons`: op at the board's right edge -> `&"leading"`; op with operators both sides -> `&"above"`; result inside view and apart from `blocked` for a grid of 25 positions. Board smoke `_test_context_buttons`: on level 5, select a placed Kin by click -> both buttons visible, Turn changes its facing, Remove removes it and hides them; with the keyboard cursor resting on a placed operator (no selection) -> visible, R and X act on the cursor cell; during the replay -> hidden; on level 1 -> Turn hidden (reveal), Remove hidden. Touch smoke: visible on touch too, 44 px.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_context_buttons 2>/dev/null`, `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_touch_hints_smoke.gd 2>/dev/null`. Expected: FAIL (no script; no context buttons).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run again,** plus `test_hud_layout_smoke.gd` and `test_rewind_smoke.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Board: Turn and Remove as buttons beside the operator (spec 15.34 draft)`.

---

### Task 13: The Pulse face carries the countdown

**Files:**
- Create: `src/ui/pulse_face.gd` (pure rules) and the drawing on the Pulse button in `src/ui/hud.gd:1552`.
- Remove: `src/ui/pulse_timer.gd` (+ `.uid`) and the `PulseTimer` node (`hud.gd:1546`); `PulseTimer.cue_slot` users go with the strip.
- Modify: `src/main/wave_pacer.gd:57` (preload), `:78` (`timer_view: PulseTimer`), `:100` (`attach(host, p_indicator, p_timer)`: the third argument becomes the Pulse face's owner, the Pulse button or a `PulseFaceView`); `src/main/game_board.gd:2142` (the `attach` call); `tests/i18n_pseudo.gd:131` (`"pulse_timer.gd": ["main_text", "number_text"]` -> the Pulse face's drawn text).
- Modify: `src/systems/hud_reveal.gd` (id `&"PulseTimer"` now means the countdown on Pulse; still shown only on `auto_pulse` levels until Task 29), `locale/*.json`.
- Test: `tests/unit/test_pulse_face.gd` (new), `tests/unit/test_pulse_timer_cue.gd` (removed; `test_cue_slot_fits_every_planning_line_in_every_language` moves to `test_pulse_face` as "the time and mark fit the Pulse face in every language at 96 px"), `tests/ui/test_wave_timing_smoke.gd`, the node name lists in `tests/ui/test_touch_hints_smoke.gd:82-89` and `tests/ui/test_hud_layout_smoke.gd:241-254`.

**Interfaces:**
- Consumes: `WaveClock` (unchanged), `WavePacer.hold_reason()`.
- Produces: `PulseFace.state(seconds_left: float, limit: float, held: bool, replay: bool, timer_off: bool, reduced_motion: bool) -> Dictionary` with `&"time"` ("0:42", `""` when off or replay), `&"mark"` (`""`, `"!"` in the last 10 s, `"‖"` when held), `&"warn"` (bool), `&"line"` (0-1 fraction; whole seconds under reduced motion; -1 for no line), `&"word"` (`"Pulse"` or `"Skip"` in the replay). `PulseFace.WARN_SECONDS: float = 10.0`. `PulseFace.drop_word(width: float) -> bool` (narrow phones drop the word before the time). High contrast: the track has a 2 px `line.control` outline. Pulse's accessible name never changes with the seconds; speech as today at the wave start and at 10 and 5 s.

- [ ] **Step 1: Tests.** `state(42, 60, ...) .time == "0:42"`, no mark; `state(8, 60, ...)` -> `"0:08"`, mark `"!"`, warn true; held -> mark `"‖"`; replay -> word `"Skip"`, time `""`; off -> time `""`, line -1; reduced motion at 41.6 of 60 -> line `42.0/60.0`. Timing smoke on level 21: the Pulse face shows the time, "!" at 0:08, "‖" while Settings is open, "Skip" in the replay; the stopwatch is not drawn on level 1 but `timing` still reaches the result screen.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_pulse_face 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_wave_timing_smoke.gd 2>/dev/null`. Expected: FAIL (no `PulseFace`; the time is not on Pulse).
- [ ] **Step 3: Implement**; no pulsing, no flashing; `LookLevel` decides the line's look.
- [ ] **Step 4: Run again,** plus `test_hud_layout_smoke.gd`, `test_rotation_smoke.gd`, `i18n_extract.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Pulse: the wave countdown lives on the Pulse button (spec 15.34/15.36 draft)`.

---

### Task 14: Wings for big grids on short windows

**Files:**
- Modify: `src/ui/board_layout.gd` (wings rects: left wing Levels, level line, count line, combo goals, gauge (no words), help, tray 2 per line; right wing flag + Settings, Hint / Tutorial / Restart, Rewind + To wave 1, Pulse at the bottom), `src/ui/hud.gd` (re-parent parts on a re-fit without cancelling a press, as `RewindControl` does today).
- Test: `tests/unit/test_board_layout.gd`, `tests/ui/test_hud_layout_smoke.gd`, `tests/ui/test_rewind_smoke.gd`.

**Interfaces:**
- Consumes/produces: `BoardLayout.plan()` unchanged; `&"wing_left"`, `&"wing_right"` rects now filled. `Hud.arrangement() -> StringName`.

- [ ] **Step 1: Tests.** Unit: 960x540 level 25 (12x12) -> wings, cell 44; levels 23 and 24 (12 wide, 10 tall: `grid_size` is `[width, height]`) -> wings, cell >= 44 (the spec's "12-row levels 23-25" is true of 25 only); 1280x720 10x10 -> wings; 1280x960 12x12 -> stacked; the wings give-way order (from Task 8) on a 3-type tray. Layout smoke `_test_wings`: levels 23 and 25 at 960x540 and 1024x600: no part overlaps the board; tray 2 per line; Pulse at the right wing's bottom; Hebrew mirrors the wings, not the board. `_test_refit_keeps_the_press` (Review Focus 4): start a rewind hold on level 23 at 1024x600, resize to 1280x720 (wings -> wings) and to 1280x960 (wings -> stacked) mid-hold; the hold completes; an operator drag survives the same resize.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_board_layout 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null`. Expected: FAIL (no wings form; cells below 44 at 960x540 on level 25).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run again,** plus `shots.gd -- --size 960x540 --level 25` and `--size 1024x600 --level 23`. Expected: exit 0; "short by 0".
- [ ] **Step 5: Commit** `Board screen: wings for big grids on short windows (spec 15.34 draft)`.

---

### Task 15: Tab order, right to left, tutorial targets, Notes and Levels

**Files:**
- Modify: `src/main/game_board.gd:2394` (`_link_tab_order()`), `:1150` (tutorial point targets), `:5608` (Notes); `src/ui/hud.gd:1600` (`MistakesButton` -> a 44 px round icon "Notes", present only while notes exist); `src/ui/hud_icons.gd` (`IDS` at `:46` gains `&"notes"`, strokes in code; icons are never flipped, so nothing else changes); `src/ui/tutorial_player.gd:86-99`; `src/systems/hud_reveal.gd` (`POINT_TARGET_IDS`); `locale/*.json`.
- Test: `tests/ui/test_hud_layout_smoke.gd`, `tests/ui/test_language_smoke.gd`, `tests/unit/test_hud_icons.gd`, `tests/unit/test_hud_reveal.gd`, `tests/unit/test_tutorial.gd`.

**Interfaces:**
- Produces: the Tab order Levels -> wave -> score -> Observers -> combo goals -> (par) -> gauge -> board -> Turn -> Remove -> tray -> Rewind -> To wave 1 -> Hint -> Tutorial -> Restart -> Notes -> Pulse -> flag -> Settings -> Levels. Wrapped rows via `Main.link_lines()`, mirrored rows via `Main.link_row()`. Tutorial targets: `tray`, `gauge`, `score` keep their parts; `collectors` -> Observers readout; `wave` -> the count line's wave readout (or the chips while they stay).

- [ ] **Step 1: Tests.** `_test_tab_walk` (Review Focus 2) on levels 1, 5, 19 at 1280x720, 390x664 and (after Task 17) 752x290, in English and Hebrew: Tab from Levels visits exactly the expected list for the level's shown controls and returns to Levels; Shift+Tab walks it backwards; every focused control is visible; each readout's `accessibility_description` is non-empty. Language smoke: in Hebrew Levels is top right, Right moves to the control drawn on the right in the control row, the board and the tray's inside stay left to right. `test_hud_icons`: `test_ids_are_the_thirteen_of_the_brief` (`:26`) becomes `test_ids_are_the_fourteen` (size 14, `&"notes"` included); `&"notes"` has strokes; `test_mirrored_twin_draws_the_same_picture` (`:37`) covers it by iterating `IDS`. Every tutorial step's point target is visible (`test_hud_reveal::test_every_tutorial_point_is_shown`).
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_hud_icons test_hud_reveal test_tutorial 2>/dev/null`, `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_language_smoke.gd 2>/dev/null`. Expected: FAIL (`_test_tab_walk` meets hidden or missing controls; "Menu" not yet "Levels").
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run again,** plus `test_board_smoke.gd`, `test_full_game.gd`, `i18n_pseudo.gd -- --rtl`. Expected: exit 0.
- [ ] **Step 5: Commit** `Board screen: Tab order, right to left, tutorial targets, Notes (spec 15.34 draft)`.

---

### Task 16: Drop the wave chips

Owner decided (item 3, "Take all", 2026-12-01): the wave list chips are dropped; the Emitter plates show the counts and the wave readout speaks the whole wave. This amends spec 5.3 and 15.14, which kept them. The header-row fallback is not taken.

**Files:** `src/ui/wave_preview.gd` (+ `.uid`, removed), `src/ui/wave_indicator.gd` (accessible description carries the whole next wave), `src/systems/hud_reveal.gd` (`&"WavePreview"` out of `BY_LEVEL` and `CONTROL_IDS`; `POINT_TARGET_IDS[&"wave"] -> &"WaveIndicator"`), `src/ui/board_layout.gd` (no chip row), `src/main/game_board.gd:1150,3382-3384,4133,4700` (every `_hud.wave_preview` use), `src/main/wave_pacer.gd:94` (comment), `tests/i18n_pseudo.gd:134`, `locale/*.json` (`--prune`). `GameSession.get_wave_preview()` stays (simulation). Test: `tests/unit/test_hud_reveal.gd:41` (`new_on(4)`) and `:66` (`test_show_all` list), `tests/ui/test_wave_timing_smoke.gd:330-332`, `tests/ui/test_rewind_smoke.gd:480`, `tests/ui/test_touch_hints_smoke.gd:82,89`, `tests/ui/test_hud_layout_smoke.gd:136,241,254,836,845,960`.

**Interfaces:** `WaveIndicator.next_wave_spoken(session) -> String`: per Emitter, "Next wave: %d %s particles from %s, moving %s" (the chips' own sentences, `Names.particle_phrase()`, `Names.emitter_tag()`).

- [ ] **Step 1: Tests.** `test_board_smoke::_test_wave_readout_speaks_next_wave`: on level 10 the wave readout's `accessibility_description` equals the joined chip sentences of today's build (captured before the change into the test as expected strings), and after one pulse it equals the next wave's sentences; `board.find_child("WavePreview", true, false) == null`. `test_hud_reveal`: `HudReveal.new_on(4)` is empty; `&"WavePreview"` is not in `CONTROL_IDS`; the point target `&"wave"` maps to `&"WaveIndicator"`.
- [ ] **Step 2: Run; FAIL.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_hud_reveal 2>/dev/null` (FAIL: `new_on(4)` still holds `&"WavePreview"`) and `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null` (FAIL: the chips' row still exists; the readout's description lacks the wave).
- [ ] **Step 3: Implement**; the spec text of 15.34's bracket and the amendments of 5.3 and 15.14.
- [ ] **Step 4: Run again,** plus `i18n_extract.gd -- --prune` then 0 / 0 / 0. Expected: exit 0.
- [ ] **Step 5: Commit** `Board screen: the wave readout speaks the next wave; chips removed (spec 15.34)`.

---

### Task 17: The sideways phone form

Owner decided (item 4, "Take all", 2026-12-01): phones held sideways get their own form, laid out at their own size with wings (spec C.3 option A). The "only ask the player to turn" option is not taken; the "turn upright" line below is shown only when the cell is under its floor.

**Files:** `src/ui/ui_style.gd` (`form_for()`, sideways base), `src/main/main.gd:411-434` (`_fit_window()` reads `KeyHints.shared().is_touch_only()`; a form change is a flip through `_reload_for_layout()` and waits on `layout_flip_blocked()`), `src/ui/board_layout.gd` (sideways = wings always, `EDGE_SIDEWAYS` 8), `src/main/game_board.gd` (the line once per level), `screens/shots.gd` (`--size` with `--touch` sets the sideways form), `locale/*.json`. Test: `tests/unit/test_ui_style.gd`, `tests/unit/test_board_layout.gd`, `tests/ui/test_rotation_smoke.gd`, `tests/ui/test_board_smoke.gd`.

**Interfaces:**
- `UiStyle.SIDEWAYS_ENTER_H: float = 540.0`, `SIDEWAYS_LEAVE_H: float = 560.0`, `SIDEWAYS_MIN_H: float = 280.0`.
- `UiStyle.form_for(points: Vector2, was: StringName, touch_only: bool) -> StringName` (pure): upright by today's `is_portrait()` rule; else sideways when `touch_only` and height < 540, kept while `was == FORM_SIDEWAYS` and height < 560; else landscape.
- `content_base_size(window, scale, FORM_SIDEWAYS)`: own size at scale 1 down to 280 tall; under 280, scale `height / 280`.
- `GameBoard.UPRIGHT_LINE := "Turn your phone upright for a bigger board."` (key-free; shown once per level when the cell is under `cell_floor()`; dismissed by any action).

- [ ] **Step 1: Tests.** `form_for`: `(750,340)` touch -> sideways; `(750,340)` not touch -> landscape; `(752,550)` was sideways -> sideways, `(752,560)` -> landscape; `(390,664)` -> upright. Base: `(752,290)` sideways -> `(752,290)`; `(568,270)` -> `.y == 280`; `(640,360)` landscape -> `(960,540)`; DPR cases 2, 2.625 (411.43 points), 3 and 4 give the same points. Plan: 752x290 12x12 -> wings, cell about 23, line shown; 750x340 5x5 -> cell >= 44, no line. Rotation smoke: 390x664 -> 750x340 -> 390x664 with wave 2 in progress keeps the wave and operators; a flip during a replay waits; 750x340 -> 750x370 re-fits without a reload (Review Focus 4). A desktop window 900x400 never shows the line. (Unit cases in `test_ui_style` and `test_board_layout`; the flips in `test_rotation_smoke`; the line in `test_board_smoke` with `KeyHints.touch_override = 1`, put back to -1.)
- [ ] **Step 2: Run; FAIL.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_ui_style test_board_layout 2>/dev/null` (FAIL: no `form_for`, no sideways base), `$GODOT --headless --path . --script res://tests/ui/test_rotation_smoke.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null` (FAIL: 750x340 is laid out on the scaled 960x540 base; no upright line).
- [ ] **Step 3: Implement**, the line in all six catalogs, 15.35's sentences in the spec draft.
- [ ] **Step 4: Run again,** plus `shots.gd -- --touch --size 752x290`, `--size 750x340`, `--size 568x270` (the named exception), `--lang he`. Expected: exit 0.
- [ ] **Step 5: Commit** `Phones: a sideways form laid out at its own size, with wings (spec 15.35)`.

---

### Task 18: The phone matrix and release 2 close

**Files:**
- Modify: `tests/ui/test_hud_layout_smoke.gd` (`_test_matrix`), `LAYOUT_FALLBACKS`.
- Modify: spec (15.34, 15.35, amendments of 15.14, 15.16, 15.19, 15.25, 15.29, 15.30 pointing at them), `CLAUDE.md` (the HUD sections: strip, rail, TALL RAIL, TABLET PANEL, PORTRAIT, CUE LINES replaced by `BoardLayout`; the shots size list; the test descriptions), `project.godot` (version).

- [ ] **Step 1: Write `_test_matrix`.** Sizes of spec C.4 — upright 320x460, 360x560, 360x664, 360x712, 375x553, 375x635, 390x664, 390x750, 390x797, 402x679, 412x795, 430x740, 344x780, 768x1024; sideways 568x270, 667x325, 750x340, 752x290, 800x360, 844x390, 870x350 (with `--touch`, the sideways form of Task 17); landscape 960x540, 1024x600, 1280x720, 1024x768, 1366x1024; edges 673x841, 1000x1100 — x levels 1, 5, 9, 13, 18, 23, 25 x font 1.0 and 2.0 (Review Focus 3: 320x460 and 752x290 also in Hebrew). Each: fit, 44 px, 12 px (except 568x270), no part overlaps, any step past `&"gaps"` is a `LAYOUT_FALLBACKS` line.
- [ ] **Step 2: Run it.** `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null`. Fix code until the only listed cases are the ones with a reason; never widen a floor to pass.
- [ ] **Step 3: Shots.** `shots.gd` at every C.4 size, also `--touch`, and `--lang he` on 320x460, 360x560, 360x664, 390x664: "short by 0".
- [ ] **Step 4: Docs and build.** Spec texts, CLAUDE.md, version +0.1.
- [ ] **Step 5: Run the whole suite.** Expected: every command exits 0.
- [ ] **Step 6: Commit** `Release 2: the clean board on phones old to new; build 0.34.0`.

---

## Milestone 3 — Release 3: Levels 1-10

Drafts (Tasks 20-21) may start right after Release 1; the replacements (22-23) wait for Release 2. The par chip (24) needs Task 22's level 2; old saves (25) may land any time before the close (26). May ship with Milestone 4 as one tester build.

### Task 19: Level checks for the new 1-10

**Files:**
- Modify: `tests/unit/test_level_progression_format.gd:116-178`.
- Test: the same file.

**Interfaces:**
- Produces: `CUE_LEVELS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 14, 16, 17, 19, 21]` (21 leaves in Task 28). Today `CUE_LEVELS` is a local const inside `test_cue_levels` (`:166`); edit it there (or lift it to file level if another test needs it); `const NEW_LEVELS_LAST: int = 10`.

- [ ] **Step 1: Write the tests** (they fail on today's levels until Tasks 22-23):
  - `test_level_one_has_one_wave`: level 1's emitters emit in exactly one wave.
  - `test_cue_levels` with the list above; cues on 1-5 start "New: "; every cue at most 40 characters, no `{key:`.
  - `test_shapes_differ_on_one_to_ten`: each of levels 1-10 has `_design.shape` (a string), and no two are equal.
  - `test_boards_one_to_ten`: grids within 3x3-6x6 (level 1 3x3, level 10 6x6); `"entropy": null` on 1-6; `allow_static` only on 1-3.
  - `test_word_limits_world_one`: intro at most 15 words, hint at most 20 on 1-5.
  - `test_combo_goals_kept`: `required_combos` is `["perfect_loop"]` on 8; on 18, 23 and 25 it equals today's lists (18 `["fragment_gather_resolve"]`, 23 `["perfect_loop", "quantum_collapse", "fragment_gather_resolve"]`, 25 `["full_spectrum"]`). Only 8 changes; it passes on today's levels too.
- [ ] **Step 2: Run them.** `-- test_level_progression_format`. Expected: the new ones FAIL on today's levels; record which.
- [ ] **Step 3: Commit** with the failing tests skipped by a `NEW_LEVELS_LANDED := false` guard that Task 23 flips: `Levels: checks for the new levels 1-10 (spec 15.38 draft)`. A guarded test still makes an assertion while the guard is false (the runner fails a test with none): `assert_false(NEW_LEVELS_LANDED, "new levels 1-10 not landed yet")`, then return. Task 22 may flip the guard for the 1-5 parts by splitting it (`WORLD_ONE_LANDED`), so World 1's checks run before 6-10 land.

---

### Task 20: Draft and verify levels 1, 2, 4, 5 and 6

**Files:**
- Create: `docs/superpowers/drafts/levels-1-10/level_01.json`, `level_02.json`, `level_04.json`, `level_05.json`, `level_06.json` (outside `src/levels/data`; `docs/` is not exported).

Each draft follows its row in the spec's Part E table (grid, new idea, cue, trap, solution shape, HUD added) and its builder notes:
- L1: 3x3, one Kin, one wave, `"guide": true`, `allow_static`, no entropy.
- L2: 4x4, Barrier at [3,0], stock 3, solution 280, all three Kins 230; the tutorial step names the Barrier; the obvious corner Kin sends the stream into the Barrier.
- L4: one cell turned between waves; stock 2.
- L5: the cap of 9 and Rewind (tutorial step and hint "Rewind takes back a wave."); a wave-1-only stream clears the held-layout warning.
- L6: 4x3, Tide in wave 2, stock 2 (no spare by design).
- Tutorials play the wrong move first, then the fix; captions name only what their demo shows.

- [ ] **Step 1: Verify each draft.** `$GODOT --headless --path . --script res://tests/verify_levels.gd -- --file res://docs/superpowers/drafts/levels-1-10/level_02.json 2>/dev/null` (and the others). Expected: validates, the stored solution wins with 3 stars, doing nothing does not win, escalation lines have no FLAT warning beyond levels 1-3.
- [ ] **Step 2: Check the trap.** `verify_levels.gd -- --trace-file PATH` on a scratch copy of the draft (outside the repo) whose `"solution"` is the trap layout: it does not reach 3 stars, and the event log shows why (record the event in `_design`).
- [ ] **Step 3: Measure slack.** `$GODOT --headless --path . --script res://tests/level_slack.gd -- --file res://docs/superpowers/drafts/levels-1-10/level_02.json 2>/dev/null` (and the others; ~20 s each). Record static winners and star shares in `_design`.
- [ ] **Step 4: Commit** `Levels: drafts of 1, 2, 4, 5, 6, verified (spec 15.38 draft)`.

---

### Task 21: Draft and verify levels 3, 7, 8, 9 and 10

**Files:** `docs/superpowers/drafts/levels-1-10/level_03.json`, `level_07.json`, `level_08.json`, `level_09.json`, `level_10.json`.

Per Part E: L3 crossing merge, stock 2; L7 5x5 loop Kin, Tide, Kin, gauge, Overlord end; L8 5x5 "Sharpen" Perfect Loop with `required_combos: ["perfect_loop"]`, the Tide's halving of 5+, a cue, **no Barrier U**; L9 5x5 subtract (remove the Tide in wave 2), 3 stars need the Equilibrium edge bonus (a tutorial step and the hint name it); L10 6x6, both gauge ends and the cap, one Emitter's type has no Observer, a shape unlike 1-9.

- [ ] **Step 1-3:** as Task 20 (verify each with `--file`, trace the trap, `level_slack.gd`). L3, L7, L9 and L10 were never traced: a draft whose trap does not trap is redesigned, not shipped.
- [ ] **Step 4: Hand-check shapes.** The ten `_design.shape` values differ; write them in the commit message.
- [ ] **Step 5: Commit** `Levels: drafts of 3, 7, 8, 9, 10, verified (spec 15.38 draft)`.

---

### Task 22: Replace World 1 (levels 1-5)

**Files:** `src/levels/data/world_1/level_01.json`..`level_05.json` (from the drafts), `locale/*.json` (every intro, hint, cue, caption, `caption_touch` and tutorial text), tests that pin level 1-5 facts: `tests/ui/test_board_smoke.gd` (guided start), `tests/ui/test_hud_layout_smoke.gd` (`LAYOUT_FALLBACKS` cue lines), `tests/ui/test_full_game.gd`, `tests/unit/test_tutorial.gd`, `tests/unit/test_hud_reveal.gd:16` (`test_level_one_exact`).

- [ ] **Step 1: Replace in place.** Copy the drafts; remove the draft files in the same commit.
- [ ] **Step 2: Catalogs.** `i18n_extract.gd -- --todo CODE` for nl, he, ru, pl, uk, rm; translate; merge; `--prune`. ru/uk follow `test_ru_glossary`. Proper names stay English.
- [ ] **Step 3: Run.** `verify_levels.gd -- world_1`, `hint_player.gd` (also `--scramble`, `--late 1`), `-- test_tutorial test_hud_reveal test_display_names test_i18n test_ru_glossary test_level_progression_format`, `test_board_smoke.gd`, `test_full_game.gd`, `test_hud_layout_smoke.gd`, `i18n_pseudo.gd` plain, `--rtl`, `--size 960x540`, `--size 390x664`. Expected: exit 0 except the 6-10 checks still guarded.
- [ ] **Step 4: Measure** levels 1-5 at the C.4 sizes (`shots.gd -- --level N --size ...`); add cue cuts to `LAYOUT_FALLBACKS` with reasons. Level 1 stays 3x3 at 104 px (owner decided, item 13); note it for the Part G watch.
- [ ] **Step 5: Commit** `Levels: World 1 rebuilt, one idea and one shape each (spec 15.38)`.

---

### Task 23: Replace levels 6-10

**Files:** `src/levels/data/world_2/level_06.json`..`level_10.json`, `locale/*.json`, `tests/unit/test_level_progression_format.gd` (flip `NEW_LEVELS_LANDED`), tests pinning levels 6-10 (`test_board_smoke` stack pass on level 10, `test_rewind_smoke` on level 10, `test_atmosphere_smoke` on level 7: re-point or keep, never drop the rule; the atmosphere file's unrelated edit stays unstaged).

- [ ] **Step 1-2:** as Task 22 for world 2.
- [ ] **Step 3: Run.** Full `verify_levels.gd` (all 25), `hint_player.gd` (also `--scramble`, `--late 1`), the unit runner, `test_board_smoke`, `test_rewind_smoke`, `test_hint_smoke`, `test_atmosphere_smoke`, `test_full_game`, `test_hud_layout_smoke`, the i18n tools. Expected: exit 0.
- [ ] **Step 4: Commit** `Levels: 6-10 rebuilt: Tide, both gauge ends, the Perfect Loop, the edge bonus (spec 15.38)`.

---

### Task 24: The par chip

Owner decided (item 5, "Take all", 2026-12-01): from level 2 the count line shows "Kin 2 · best 1". It is display only; stars stay score-based.

**Files:**
- Create: `src/systems/par_count.gd` (pure, + `.uid`), `tests/unit/test_par_count.gd`.
- Modify: `src/ui/hud.gd` (the chip on the count line), `src/systems/hud_reveal.gd` (`&"ParChip"` from level 2), `src/main/game_board.gd` (the peak of each finished wave goes into the board's history; the chip updates on placement, removal and rewind), `src/menus/level_complete.gd` (the Summary sentence), `tests/level_verifier.gd` (the warning), `locale/*.json`.
- Test: `tests/unit/test_par_count.gd`, `tests/unit/test_hud_reveal.gd`, `tests/unit/test_level_verifier.gd` (the verifier's tests live there), `tests/ui/test_result_tabs_smoke.gd`, `tests/ui/test_rewind_smoke.gd`.

**Interfaces:**
- `ParCount.peak(per_wave_counts: Array[int]) -> int`: the largest number of operators on the board in any wave.
- `ParCount.of_solution(level: LevelData) -> int`: the stored solution's peak.
- `ParCount.used_so_far(history_peaks: Array[int], board_now: int) -> int`: the peak of the finished waves and the board now.
- Chip text `I18n.t("%s %d · best %d")`, filled with the operator's display name from `Names` (the level's main operator type; on a level with two or more types, "Operators"), the count and the best. Accessible name: "%d operators used; the best solution uses %d."
- Result screen, Summary: "You used %d; best is %d." Never a cell, place or direction of the solution.
- Verifier: warns (not fails) when a level with the chip has `3_star <= solution_score - 50`, because then par and stars could disagree.

- [ ] **Step 1: Write the tests.**
  - `test_peak`: `peak([1, 3, 2]) == 3`; `peak([]) == 0`.
  - `test_move_or_turn_keeps_the_count`: a move or turn in a wave does not change `used_so_far`.
  - `test_removed_operator_still_counts`: placed and removed in wave 1, then wave 2 with 1 on the board: `used_so_far([2], 1) == 2`.
  - `test_of_solution_level_two`: `of_solution(level 2) == 2` (after Task 22's level 2).
  - `test_hud_reveal`: `&"ParChip"` is hidden on level 1 and shown on 2-25; `new_on(2)` contains it.
  - `test_level_verifier`: a fixture level with `3_star` at solution - 50 gets the warning; one at solution - 49 does not.
  - Result tabs smoke: on level 2, a 3-star win shows "You used 2; best is 2." in Summary.
  - Rewind smoke: on level 10, a rewind to wave 1 puts the chip's count back to wave 1's.
- [ ] **Step 2: Run them.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_par_count test_hud_reveal test_level_verifier 2>/dev/null`. Expected: FAIL (`par_count.gd` does not exist).
- [ ] **Step 3: Implement**, the keys in all six catalogs, and the texts of 15.38 (par) and the 15.5 amendment in the spec draft.
- [ ] **Step 4: Run again,** plus `verify_levels.gd` (no level warns), `test_result_tabs_smoke.gd`, `test_rewind_smoke.gd`, `test_hud_layout_smoke.gd` (the chip fits the count line at every C.4 size), `i18n_extract.gd` (0 / 0 / 0) and `i18n_pseudo.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Par: operators used against the stored solution, display only (spec 15.38)`.

---

### Task 25: Old saves on the new levels

Owner decided (item 8, "Take all", 2026-12-01): testers keep their stars and unlocked levels on 1-10, though those levels are now new puzzles. The build is raised, and the tutorial facts of levels 1-10 are reset once. Progress is never wiped.

**Files:** `src/levels/save_manager.gd` (a one-time `levels_version` key, header updated). Test: `tests/unit/test_save_manager.gd`.

**Interfaces:**
- `SaveManager.LEVELS_VERSION: int = 2`.
- On load, when the stored `levels_version` is missing or below 2 and the save has any progress, clear `tutorial/seen_<n>`, `tutorial/popped_<n>` and `progress/fails_<n>` for n in 1-10, then store `levels_version = 2` and save. A fresh save (no progress) only stores 2.
- Stars, best scores, unlocked levels and every key of levels 11-25 are kept. `reset_tutorials()` and Reset progress are unchanged.

- [ ] **Step 1: Write the tests** (each on a scratch save path):
  - `test_new_levels_reset_tutorial_flags_once`: a seeded save with stars on 1-10 and `tutorial/seen_n`, `tutorial/popped_n`, `progress/fails_n` on 1-12, and no `levels_version`. After the first load: the flags of 1-10 are gone, the flags of 11 and 12 are kept, `levels_version == 2`.
  - `test_new_levels_keep_progress`: the same save keeps every star, best score and unlocked level after the load.
  - `test_new_levels_reset_runs_once`: set `tutorial/seen_3` again after the first load, load again: it is kept.
  - `test_fresh_save_is_untouched`: an empty save gets `levels_version == 2` and no other key.
- [ ] **Step 2: Run them.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_save_manager 2>/dev/null`. Expected: FAIL (no `levels_version`; the flags of 1-10 are kept).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run again,** plus `test_full_game.gd` and `test_board_smoke.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Save: tutorial flags of levels 1-10 reset once for the new levels; progress kept`.

---

### Task 26: Release 3 close

- [ ] **Step 1: Spec.** 15.38 in full (the new levels 1-10, the 3x3 level 1 kept, par from level 2, old saves keep stars and lose the tutorial flags of 1-10 once); the 15.5 amendment (par is shown, stars stay score-based); amendments to section 7's World 1-2 tables, 15.30's cue list, 15.12's `allow_static` note, and the simpler-start design's level table. CLAUDE.md: the cue list, the level descriptions, `ParCount`, `levels_version`.
- [ ] **Step 2: Build.** Version +0.1.
- [ ] **Step 3: Run the whole suite**, `shots.gd` at 1280x720, `--size 960x540`, `--size 390x664`, `--size 360x664`, `--size 320x460` for levels 1-10. Expected: exit 0.
- [ ] **Step 4: Commit** `Release 3: levels 1-10, par, old saves kept; build 0.35.0`.

---

## Milestone 4 — Release 4: A countdown on every level

### Task 27: No break before wave 1

**Files:** `src/systems/wave_clock.gd:182-217` (`begin_wave()`, `rewind_to()`, `_start_break()`), header. Test: `tests/unit/test_wave_clock.gd:42-72`.

**Interfaces:** `WaveClock.begin_wave(0)` goes straight to `PHASE_PLAN`; waves 1+ (index) keep `_start_break()`; `rewind_to(0)` follows the same rule. Today `EVENT_START` is emitted only when a break ends inside `advance()` (`wave_clock.gd:228-237`), and `WavePacer` (`:290-297`) turns it into the wave-start speech that Task 29 extends. With no break, wave 1 must still emit `EVENT_START` once: on the first `advance()` after `begin_wave(0)` / `rewind_to(0)` (a held pacer does not call `advance()`, so a hold such as Task 31's `HOLD_GUIDE` delays it to the first unheld frame).

- [ ] **Step 1: Tests.** New `test_wave_one_starts_in_plan`: after `begin_wave(0)` on a timed level, `phase == PHASE_PLAN` and the countdown runs from the first `advance()`. New `test_wave_one_emits_start_once`: the first `advance(0.1)` after `begin_wave(0)` returns exactly one `EVENT_START` with `seconds` near the limit; the next `advance()` returns none; the same after `rewind_to(0)`. Timing smoke: the wave-1 start announcement is still spoken on level 21. The asserts at `:46` and `:58` that wave 1 starts in `PHASE_BREAK` move to `begin_wave(1)`. `rewind_to(0)` -> `PHASE_PLAN`.
- [ ] **Step 2: Run; FAIL.** `-- test_wave_clock`.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run again,** plus `test_wave_timing_smoke.gd` and `test_rewind_smoke.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Wave clock: wave 1 starts with no break (spec 15.36 draft)`.

---

### Task 28: Timers in levels 1-20; level 21 no longer introduces the timer

**Files:** `src/levels/data/world_1..4/*.json` (`"auto_pulse": {"plan_seconds": N}`: 60 on 1-5, 55 on 6-10, 50 on 11-15, 45 on 16-20), `src/levels/data/world_5/level_21.json` (cue and the intro sentence "Every wave has a timer now." removed; `_` note at `:9` kept), `locale/*.json` (`--prune`), `tests/unit/test_level_progression_format.gd:116-141,166`.

- [ ] **Step 1: Tests.** `test_shipped_levels_auto_pulse_schedule` rewritten: every level has `auto_pulse`; level 1 is 60; values per world as above and non-increasing within worlds 1-4; World 5 equals today's 180, 165, 150, 135, 120 until Task 30 sets 90, 85, 80, 70, 60. `CUE_LEVELS` loses 21.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_level_progression_format 2>/dev/null`. Expected: FAIL (levels 1-20 have no `auto_pulse`; `CUE_LEVELS` still holds 21).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run again,** plus `verify_levels.gd`, `hint_player.gd` (both ignore time), `test_wave_timing_smoke.gd`, `i18n_extract.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Levels: a wave countdown on levels 1-20 (spec 15.36 draft)`.

---

### Task 29: The countdown shows on every level; the first one says Settings can help

**Files:** `src/systems/hud_reveal.gd:24-26,108-109` (`&"PulseTimer"` shown on every level unless `SettingsManager.auto_pulse_timer == &"off"`), `src/main/game_board.gd` (the first countdown of a save adds "Settings can give more time." once to the wave-start announcement), `src/levels/save_manager.gd` (`timer/explained`), `locale/*.json`. Test: `tests/unit/test_hud_reveal.gd:16,70-77`, `tests/ui/test_wave_timing_smoke.gd`, `tests/ui/test_board_smoke.gd`.

**Interfaces:** `HudReveal.shown(control: StringName, level: LevelData, show_all: bool = false, timer_off: bool = false) -> bool` (`hud_reveal.gd:93`; the new last parameter matters only for `&"PulseTimer"`); `shown_controls()` gains the same parameter. The HUD passes `SettingsManager.auto_pulse_timer == &"off"`; the pure script never reads an autoload. `show_all` does not show a timer that `timer_off` hides.

- [ ] **Step 1: Tests.** `test_level_one_exact` gains the countdown; `test_timer_only_on_auto_pulse_levels` becomes `test_timer_on_every_level_unless_off` (every level shown; all hidden with `timer_off`). Timing smoke: level 1 at 60 s counts down on Pulse; Off shows the word only and never fires; the announcement carries the Settings sentence on the first countdown of a fresh save and not on the second. `_test_auto_pulse_mid_drag` (Review Focus 5): on level 5, drag a placed operator and step the pacer past 0:00 mid-drag; then hold-to-remove at 0:00; then a context button focused at 0:00: in each the pulse fires once, the operator ends on its old cell or its drop cell, `get_action_log()` gains no refusal.
- [ ] **Step 2: Run; they should fail.** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_hud_reveal test_level_one_exact 2>/dev/null` and `$GODOT --headless --path . --script res://tests/ui/test_wave_timing_smoke.gd 2>/dev/null`. Expected: FAIL (the timer is hidden on levels 1-20).
- [ ] **Step 3: Implement**, the sentence in six catalogs.
- [ ] **Step 4: Run again,** plus `test_hud_layout_smoke.gd` and `i18n_pseudo.gd`. Expected: exit 0.
- [ ] **Step 5: Commit** `Timer: the countdown on every level; Off removes it (spec 15.36 draft)`.

---

### Task 30: World 5 timer values

Owner decided (item 1, "Take all", 2026-12-01): World 5 grows again, to 90, 85, 80, 70 and 60 s per wave at the Standard setting. Its levels are the hardest to plan, so they get more time than World 4's 45 s. The "keep shrinking" list (40, 38, 36, 34, 30) is not taken.

**Files:** `src/levels/data/world_5/level_21..25.json` (`"auto_pulse": {"plan_seconds": N}`), `tests/unit/test_level_progression_format.gd`.

- [ ] **Step 1: Tests.** In `test_shipped_levels_auto_pulse_schedule`: World 5's `plan_seconds`, levels 21-25 in order, equal `[90, 85, 80, 70, 60]`; they do not increase within the world; level 21 (90) is more than level 20 (45), the one place the schedule grows. Run `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_level_progression_format 2>/dev/null`. Expected: FAIL (today 180-120).
- [ ] **Step 2: Implement.** Edit the five files.
- [ ] **Step 3: Run again,** plus `verify_levels.gd -- world_5`, `hint_player.gd`, and `test_wave_timing_smoke.gd` (level 21's countdown starts at 90 at Standard, 180 at Long, 360 at Very long). Expected: exit 0.
- [ ] **Step 4: Commit** `Levels: World 5 countdown 90, 85, 80, 70, 60 (spec 15.36)`.

---

### Task 31: Level 1's clock starts at the first placement

Owner decided (item 2, "Take all", 2026-12-01): on level 1 only, the wave-1 countdown waits for the first placement. Until then Pulse shows "‖" and the full time. This keeps the anti-goal "A first-time player loses level 1 to the clock before their first action". The "from the start" option is not taken.

**Files:** `src/main/wave_pacer.gd:66-74,241-` (`HOLD_GUIDE`), `src/main/game_board.gd` (held from the load of a `guide` level until the first placement; once released it does not return in that visit: removing or moving the operator does not hold again; a restart or a new load holds again. Level 1 has one wave and no Rewind after Task 22, so no rewind reaches the hold). Test: `tests/ui/test_wave_timing_smoke.gd`, `tests/ui/test_board_smoke.gd` (guided start).

**Interfaces:** `WavePacer.HOLD_GUIDE: StringName = &"guide"`; `hold_reason()` returns it while `GameBoard.guide_hold()` is true.

- [ ] **Step 1: Tests.** `test_wave_timing_smoke::_test_guide_hold` (pacer driven with `set_process(false)` + `WavePacer.step()`, setting Standard): on level 1, `step(120.0)` before any placement: no pulse, `hold_reason() == &"guide"`, the Pulse face's state is held ("‖") with 60 s shown; after one placement `hold_reason() != &"guide"` and `step(10.0)` leaves 50 s; removing that operator and `step(10.0)` leaves 40 s (the hold does not return); a restart (F5) holds again at 60 s; on level 2, `step(61.0)` with no placement fires the pulse once. `test_board_smoke` guided start: the guide glow shows and the clock is held until the first placement. Unit: `test_level_progression_format` gains `test_only_level_one_is_guided`: no level but 1 sets `"guide": true`, so the hold cannot spread to another level (this one passes today; it is a guard).
- [ ] **Step 2: Run; FAIL.** `$GODOT --headless --path . --script res://tests/ui/test_wave_timing_smoke.gd 2>/dev/null` (FAIL: no `HOLD_GUIDE`; the pulse fires at 0:00 on level 1 with no placement), `$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null` and `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_level_progression_format 2>/dev/null`.
- [ ] **Step 3: Implement;** the 15.36 sentence "On level 1 only, wave 1's countdown starts at the first placement; until then the clock is held."
- [ ] **Step 4: Run again,** the three commands above plus `$GODOT --headless --path . --script res://tests/ui/test_rewind_smoke.gd 2>/dev/null`. Expected: exit 0.
- [ ] **Step 5: Commit** `Timer: level 1's first countdown starts at the first placement (spec 15.36)`.

---

### Task 32: Release 4 close

- [ ] **Step 1: Spec.** 15.36 in full (60/55/50/45 on worlds 1-4, World 5 90/85/80/70/60, level 1 holds until the first placement, no break before wave 1); amendments to 5.1 ("Plan (unlimited time)"), 15.12 line 797, 15.14 (withdraw the 2026-11-28 amendment at line 822; the countdown's place; no break before wave 1), 15.30 line 1060. CLAUDE.md: waves and time, `HudReveal`, level 21.
- [ ] **Step 1b: Narrative A.8** (owner decided, item 12; spec text only, no code). Edit `docs/superpowers/specs/2026-11-20-narrative-design.md`: A.8 (lines 154-160), the day row at line 305 and Phase 4 (lines 456-461). The rule "day 2 uses World 5's schedule (180→120), x0.85 per later day, floor 60 s" becomes: "Day N multiplies the day-1 table (the level's own `plan_seconds`) by 0.85^(N-1), floor 30 s." Examples to write in: level 1 on day 2 ~51 s; level 21 on day 2 ~76 s; level 16 on day 5 at the 30 s floor. Rounding to whole seconds is left to narrative Phase 4's builder (`new_day.gd`), which this plan does not build. Check: `grep -n "floor 60 s\|World 5's schedule\|180→120" docs/superpowers/specs/2026-11-20-narrative-design.md` prints nothing.
- [ ] **Step 2: Build.** Version +0.1.
- [ ] **Step 3: Run the whole suite** with `shots.gd` at 1280x720, `--size 960x540`, `--size 390x664`, `--size 360x664`, `--size 752x290 --touch`. Expected: exit 0.
- [ ] **Step 4: Commit** `Release 4: a countdown on every level; build 0.36.0`.

**Checkpoint (human, Part G second sessions).** Five watched sessions on the release 4 build. Pass bar from the spec: 4 of 5 win level 1 in under 60 s (loading excluded); 3 of 5 win level 2 without the tutorial; no player names the timer as stress on levels 1-3; no player meets a control they cannot hit.

---

## Self-review

1. **Spec coverage.** Part A: Task 1, "Not now" 5 (+ 15.37 in 6). Part B: B.1 Task 9; B.2 Tasks 8, 14; B.3 rows: containers 9, chips 9/16, Observers 10, score gain 10, combo goals 10, gauge 11, PulseTimer 13, Status 9, Rotate/Remove 12, Mistakes/Notes 15 (copy 3), key line 9, flag 9, wave heading 9; Tab order, RTL, tutorial targets, `HudReveal` 15; rotation 14/17; B.4 floors 8 (and 4). Part C: C.2 small-phone rule and page colour 4; C.3 forms 7, sideways 17, 320 width 7-9, DPR 17, safe areas 4; C.4 sizes 18. Part D: table 28/30; clock rules 27/31; Pulse face 13; speech 29; level 21 28; `HudReveal` 29; play data needs no change. Part E: checks 19; drafts 20-21; replacement 22-23; par 24; old saves 25. Part F: 2-3. Part G: two checkpoints. Section 6 order: milestones 1-4 match releases 1-4. All 13 owner decisions of 2026-12-01 are mapped to tasks or spec steps (Global Constraints, "Owner decisions"); item 14 is open and blocks nothing.
2. **Step scan.** Every code step names a signature or the spec's exact values; tests name their asserts. Bodies are left to the implementer.
3. **Type consistency.** `UiStyle.form()` / `set_form()` / `FORM_*` (7, 17); `BoardLayout.plan()` / `cell_floor()` / `margin()` / `mirrored()` and its step ids (8, 9, 14, 17, 18); `BoardLayout.MAX_CELL` / `LOST_MARK_REACH` / `TABLET_PULSE_MAX` aliased by `GameBoard` and `Hud` (8); `EntropyGauge.readout_text(chaos, next, direction: int)` on the existing `EntropyMood.PUSH_*` (11); `HudReveal.shown(..., timer_off)` (29); `HudReveal` ids `&"PulseTimer"`, `&"ObserversReadout"`, `&"ParChip"` (10, 13, 24, 29); `ParCount` (24); `SaveManager.LEVELS_VERSION` (25); `PulseFace.state()` (13, 31); `WavePacer.HOLD_GUIDE` (31); `PlayDataConsent.NOT_NOW_MAX` and `SettingsManager.play_data_not_now` (5).
4. **Review Focus.** Five lines, each pinned: Tasks 1, 15, 18, 14/17, 29.
5. **Proportion.** Shorter than the spec; no function bodies.
