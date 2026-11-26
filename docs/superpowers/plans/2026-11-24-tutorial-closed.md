# Tutorials Closed by Default Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The animated tutorial no longer opens at every level start. Levels 1 and 2 open it on the first visit only; from level 3 a one-line, non-blocking cue on the status line marks levels that bring something new; after two failed tries on a level the next try opens with the tutorial, once per level; a rebindable Tutorial key (default T) and a "Tutorial" black-glass pill next to Hint open it on demand. The tutorials' own content is unchanged.

**Architecture:** A pure rule (`src/systems/tutorial_policy.gd`) decides what a fresh level start shows from four saved facts (`SaveManager`: seen, fails, popped) and two level facts (has a tutorial, has a cue). The board asks it once in `load_level()` (fresh starts only; restart and resume keep today's behaviour), counts a fail in `_begin_ending()`, and opens the tutorial from a new key and a new HUD signal through one entry point, `request_tutorial()`. The level file gains an optional `"cue"` (key-free English, translated with `I18n.t_data()`); the board adds the "how to get more" half itself, with or without the key.

**Tech Stack:** Godot 4.6, GDScript (static typing, no `class_name`, `const X := preload(...)`), the project's headless test runner.

**Design (binding):** `/private/tmp/claude-501/-Users-alekseyzgeria-Development-projects-Game-puzzle/acbf9d44-2c62-4f2e-b2a0-7db15434c20d/scratchpad/tutorial-closed/approved-plan.md` (owner-approved 2026-11-24). This plan records it as spec ruling **15.30** in Task 4.

## Global Constraints

- Work only in `.claude/worktrees/tutorial-closed` (branch `tutorial-closed`, off master `efbd6d8`). Never push, deploy, merge, use `git stash`, or edit `addons/`. Never touch the main checkout or another worktree (`look-port` is being worked on in parallel: board visuals).
- **One Godot process at a time.** Before every run: `pgrep -fl Godot | grep -v -- --editor` must print nothing; while it prints something, poll every 20 s. Never kill the `--editor` process. `GODOT=/Applications/Godot.app/Contents/MacOS/Godot`. Add `2>/dev/null` to hide the two harmless addon warnings.
- Every test that starts a level points `SaveManager.save_path` and `SettingsManager.settings_path` at scratch files (all current board tests already do; new tests must too). Scratch files of this work go in `/private/tmp/claude-501/-Users-alekseyzgeria-Development-projects-Game-puzzle/acbf9d44-2c62-4f2e-b2a0-7db15434c20d/scratchpad/tutorial-closed`.
- **Owned by another session; do not change:** in `src/ui/hud.gd` the Waiting Observers parts (`_draw_zone_row` and the marks, the `_zone_row_width` / `_zones_strip_size` reservations, `zone_waiting_marks()`, `zone_row(index)` and its "Zone<n>" row names, `_zone_text`'s waiting sentence). Levels 19 and 20 keep `"waiting": true`; level 19's step 5 of 6 (the `waiting_trail` demo) stays reachable from the Tutorial pill. In level JSONs this plan only ADDS the `"cue"` key on seven levels; no other key changes.
- Player text: every string through `I18n.t()` / `I18n.t_data()` in a resolvable form (literal or const), whole sentences, templates filled after translation. Keys in written text only while `Keycap.hints_shown()`; spoken forms keep them. Gentle words, never blame: no "failed", "wrong", "mistake", "you lost", "should" in any new text.
- New keys go into all six catalogs (`locale/{nl,he,ru,pl,uk,rm}.json`; English is the source) in the same task that adds them: `i18n_extract.gd -- --todo CODE`, translate `locale/_todo_CODE.json`, merge by hand. `i18n_extract.gd` must report 0 / 0 / 0.
- Proper names stay English: Kin, Tide, Echo, Prism, Basis, Overlord, Equilibrium, Emitter, Observer, Barrier, the particle names. A level text says "type", never "kind".
- Layout must hold at 1280x720, 960x540 (compact), 1024x600, tall landscape (1366x1024), upright phones (390x664, 360x560, 402x679, 430x740), upright tablet (768x1024), Hebrew right to left, font scale 2.0, high contrast, touch (key hints hidden).
- Every script keeps its `##` header current. Commit the `.uid` files Godot generates. LF, UTF-8.
- Commit messages: plain English, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Facts read from the code (2026-11-24, `efbd6d8`)

- `GameBoard.load_level(n, show_intro = true, resume = {})` (`src/main/game_board.gd:756`): at `:825-835` a fresh start with `show_intro` opens the tutorial, else a resumed `"tutorial_step"` reopens it, else the intro dialog (`DIALOG_INTRO`), else `_focus_cursor()`. `restart_level()` (`:876`) passes `show_intro = false`. The result screen's Retry and the level select build a new board with the default `true`.
- `open_tutorial(step)` (`:842`) refuses when `level == null`, `_replaying`, `_ending`, no steps, or `DIALOG_ERROR`; on success it calls `_log_tutorial_opened()`.
- `_begin_ending()` (`:4308`): `saves.note_attempt(level_number)` for every finished attempt; `won := session.outcome == GameTypes.OUTCOME_WIN`.
- `_unhandled_key_input()` (`:3068`): while `_dialog_mode != DIALOG_NONE` only Confirm is handled; during a replay or ending only Confirm / Pulse (skip). Actions are matched with `_action(event, &"...")`.
- Hint chip Tutorial button: `_build_hint()` (`:4780`) -> `_on_hint_tutorial_pressed()` (`:4933`). Hint panel "Show tutorial" button: `_on_dialog_tutorial_pressed()` (`:3436`). Both stay.
- `_set_status(text, is_error, spoken)` (`:2194`), `_set_plan_status()` (`:2201`), `_announce()` (`:2185`).
- `SaveManager` (`src/levels/save_manager.gd`): section `progress` (`stars_<n>`, `best_<n>`, `attempts_<n>`), `note_attempt()` / `get_attempts()` at `:98-110`; `reset_progress()` (`:130`) erases only `progress`, other sections are kept (so a new `tutorial` section must be erased explicitly).
- `KeyBindings` (`src/systems/key_bindings.gd`): `ACTION_NAMES` (`:106`), `ACTIONS` (`:130`), constants `:77-93`. No action uses T. Conflict is checked before "full" (`:605` vs `:612`).
- `ActionLog` (`src/systems/action_log.gd`): `tut_open {again}` (`:51`, `:178`), `tut_step`, `tut_close`. `has_player_action()` (`:304`) treats a `tut_open` with `again` false as the game's own start-up event. The server (`services/equilibrium-api/src/schemas.js:155`) only validates `again: boolean`; `measures.js` reads no `tut_*` field.
- Levels that introduce something (read from the files): **6** first Tide ("New operator: Tide [-]"), **7** the gauge with Basis and Overlord ("Meet the gauge"), **11** first Echo, **16** first Prism, **17** notes (the note cycle), **19** waiting Observers (zone 2 `"waiting": true`), **21** first `auto_pulse`. Levels 1-2 have 7 and 3 tutorial steps; every level 1-25 has a tutorial.
- `HUD` (`src/ui/hud.gd`): `hint_button` built in `_build()` at `:1209` into `ButtonRow` with Restart, Menu, Mistakes, Settings (`:1229`); `set_mode()` disables it outside planning (`:815`); labels and keycaps in `refresh_key_hints()` (`:865-873`); it is in `_portrait_rows()` (`:1635-1636`), `_fit_last_row_font()` (`:1767`), `_cap_buttons()` (`:1793`), `_set_bare_caps()` (`:1810`), `_tighten_button_row()` (`:2263`); `_apply_compact()` (`:2306`) moves the mistakes toggle into `EditRow` when compact.
- Tests whose start-state assumptions change: `test_board_smoke.gd:668-669` (dialog open at start on every level), `_test_tutorials`/`_walk_tutorial` (`:2803-2864`), `_test_tutorial_controls` (`:2929`), `_test_tutorial_reopen` (`:3097`), `_test_tutorial_large_text` (`:3145`); `test_full_game.gd:268-288` `_close_start_panel`; `test_wave_timing_smoke.gd:379-382`; `test_hud_layout_smoke.gd:899-910` `_test_tutorial_fit`; `test_touch_hints_smoke.gd:266-290` and `:719-724`; `test_rotation_smoke.gd:186`, `:637-655`. `screens/shots.gd:588` and `tests/i18n_pseudo.gd:651-652` already call `open_tutorial(0)` when it is closed.

## Conflicts found in the code (resolved here)

1. **T is used as a free key by two tests.** `tests/unit/test_key_bindings.gd:396` adds `KEY_T` to a full Rotate (expects `CODE_FULL`; with T bound to the tutorial it gets `CODE_CONFLICT`, which is checked first), and `tests/ui/test_shell_smoke.gd:932-933` adds T to Rotate. Both switch to `KEY_O` (unused anywhere) in Task 2.
2. **`tut_open.again` would misreport a player's first opening.** Today the first `tut_open` of a visit is always the automatic one, so `again` = "opened before in this log". With tutorials closed, the first opening is usually the player's (key, pill, hint chip), and `has_player_action()` would not count it, so a level left right after reading the tutorial would not be sent as `incomplete`. Resolution: `again` becomes "opened by the player, or opened before in this visit"; the automatic openings (first visit, after two tries, a resume) keep `again` false. The wire shape (`again: boolean`) is unchanged, the server reads no meaning from it, so **no server schema change and no API redeploy**. Task 2 changes the header text and the board call; Task 4 records it in the spec.
3. **`reset_progress()` keeps other sections.** The new `tutorial` section must be erased by it explicitly (Task 1), or Reset progress would leave levels 1-2 "seen".
4. **Repeated level-1 loads in one test run.** With one scratch save per run, the second load of level 1 no longer opens the tutorial (seen). Tests that load level 1 several times and expect the tutorial (touch hints `:266` and `:721`, rotation `:641`, wave timing `:379`, board smoke `_walk_tutorial`) must either call `SaveManager.reset_tutorials()` (new, Task 1) before loading, or open it explicitly with `request_tutorial()` / `open_tutorial()`. Each test below says which.
5. **Start status line on cue levels.** On levels 6, 7, 11, 16, 17, 19 and 21 the status line at start is the cue, not the plan status. Any check that reads the start status there must accept the cue (Task 2 greps for them).
6. **The LevelData header's ACTION list is already stale** (`level_data.gd:33-38` lacks `rewind_wave`); Task 4 adds `rewind_wave` and `open_tutorial`.
7. **`hud.gd` and the level JSONs are owned in part by another session**, and `look-port` edits board visuals in parallel. This plan touches `game_board.gd` only in `load_level()`, `open_tutorial()`, `_begin_ending()`, `_unhandled_key_input()`, the HUD signal wiring near `:1652`, `get_resume_state()`/`_restore()`, and the `_log_*` helpers, plus one new section; expect a merge with `look-port` to be textual only in the header. The level JSONs gain one key each, on seven files.

---

### Task 1: TutorialPolicy and the saved facts (TDD)

**Files:**
- Create: `src/systems/tutorial_policy.gd`
- Modify: `src/levels/save_manager.gd`
- Create: `tests/unit/test_tutorial_policy.gd`
- Modify: `tests/unit/test_save_manager.gd`

**Interfaces:**

```gdscript
# src/systems/tutorial_policy.gd
extends RefCounted
## What a fresh level start shows (spec 15.30). Pure: no tree, no autoloads.
##     const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
##     match TutorialPolicy.at_start(n, seen, fails, popped, has_tutorial, has_cue): ...
## Only for a fresh start (level select, Retry, the next level). Restart (F5)
## and a resume (Settings, language change, layout flip) never ask.

const AUTO_LEVELS: Array[int] = [1, 2]
const FAILS_TO_OPEN: int = 2

const SHOW_TUTORIAL: StringName = &"tutorial"
const SHOW_CUE: StringName = &"cue"
const SHOW_NONE: StringName = &"none"

const REASON_FIRST_VISIT: StringName = &"first_visit"
const REASON_AFTER_FAILS: StringName = &"after_fails"
const REASON_NONE: StringName = &""

## `has_tutorial`: the level has tutorial steps, or failing that an intro
## text (the board opens whichever it has). `seen`: the tutorial was opened on
## this level before (any route). `fails`: finished tries that were not won.
## `popped`: the after-fails opening already happened on this level.
static func at_start(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool, has_cue: bool) -> StringName
## Why at_start() gives SHOW_TUTORIAL; REASON_NONE when it does not.
## REASON_FIRST_VISIT wins over REASON_AFTER_FAILS.
static func open_reason(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool) -> StringName
```

Rules: `open_reason` = `REASON_NONE` when not `has_tutorial`; `REASON_FIRST_VISIT` when `AUTO_LEVELS.has(level)` and not `seen`; `REASON_AFTER_FAILS` when `fails >= FAILS_TO_OPEN` and not `popped`; else `REASON_NONE`. `at_start` = `SHOW_TUTORIAL` when the reason is not empty; else `SHOW_CUE` when `has_cue`; else `SHOW_NONE`. A negative `fails` counts as 0.

```gdscript
# src/levels/save_manager.gd (new, next to note_attempt / get_attempts)
const SECTION_TUTORIAL: String = "tutorial"
## One more finished try at level n that was not won (overload, stasis, goal
## not met). Returns the new count; 0 for n outside 1-25. Saved, no signal.
func note_fail(n: int) -> int            # key progress/fails_<n>
func get_fails(n: int) -> int
func mark_tutorial_seen(n: int) -> void  # key tutorial/seen_<n> = true
func tutorial_seen(n: int) -> bool
func mark_tutorial_popped(n: int) -> void  # key tutorial/popped_<n> = true
func tutorial_popped(n: int) -> bool
## Forgets seen and popped of every level and every fail count (reset_progress()
## calls it; tests call it before loading a level whose first visit they test).
func reset_tutorials() -> void
```

`reset_progress()` erases `SECTION_PROGRESS` and `SECTION_TUTORIAL`. Out-of-range `n` is a no-op / false / 0, like `note_attempt()`. The class header's "progress" paragraph gains `fails_<n>` and a sentence on the `tutorial` section.

- [ ] **Step 1: Write the failing tests.** `tests/unit/test_tutorial_policy.gd` extends `res://tests/test_base.gd`:

```gdscript
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")

func test_level_one_and_two_open_on_the_first_visit_only() -> void:
	for n: int in [1, 2]:
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "level %d unseen" % n)
		assert_eq(TutorialPolicy.open_reason(n, false, 0, false, true), TutorialPolicy.REASON_FIRST_VISIT)
		assert_eq(TutorialPolicy.at_start(n, true, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d seen" % n)

func test_level_three_on_opens_on_the_board() -> void:
	for n: int in [3, 4, 5, 8, 25]:
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d" % n)

func test_a_cue_level_shows_its_cue() -> void:
	assert_eq(TutorialPolicy.at_start(6, false, 0, false, true, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.at_start(6, true, 1, false, true, true), TutorialPolicy.SHOW_CUE, "one fail is not enough")

func test_two_fails_open_it_once() -> void:
	assert_eq(TutorialPolicy.at_start(8, false, 1, false, true, false), TutorialPolicy.SHOW_NONE, "1 fail")
	assert_eq(TutorialPolicy.at_start(8, false, 2, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "2 fails")
	assert_eq(TutorialPolicy.open_reason(8, true, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "seen does not matter")
	assert_eq(TutorialPolicy.at_start(8, false, 5, true, true, false), TutorialPolicy.SHOW_NONE, "popped: never again")
	assert_eq(TutorialPolicy.at_start(6, false, 5, true, true, true), TutorialPolicy.SHOW_CUE, "popped cue level: the cue again")

func test_first_visit_wins_over_after_fails() -> void:
	assert_eq(TutorialPolicy.open_reason(1, false, 3, false, true), TutorialPolicy.REASON_FIRST_VISIT)
	assert_eq(TutorialPolicy.open_reason(2, true, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS)

func test_a_level_without_a_tutorial_never_opens_one() -> void:
	assert_eq(TutorialPolicy.at_start(1, false, 9, false, false, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.at_start(1, false, 9, false, false, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.open_reason(1, false, 9, false, false), TutorialPolicy.REASON_NONE)

func test_negative_fails_count_as_none() -> void:
	assert_eq(TutorialPolicy.at_start(8, false, -3, false, true, false), TutorialPolicy.SHOW_NONE)
```

In `tests/unit/test_save_manager.gd` (same scratch-file helper as the existing tests):

```gdscript
func test_fails_seen_and_popped_are_saved_and_reset() -> void:
	var first: Node = _manager()
	assert_eq(first.call("get_fails", 8), 0)
	assert_eq(first.call("note_fail", 8), 1)
	assert_eq(first.call("note_fail", 8), 2)
	assert_eq(first.call("note_fail", 0), 0, "out of range")
	assert_false(first.call("tutorial_seen", 1))
	first.call("mark_tutorial_seen", 1)
	first.call("mark_tutorial_popped", 8)
	first.call("flush")
	var second: Node = _manager()   # reads the same scratch file
	assert_eq(second.call("get_fails", 8), 2)
	assert_true(second.call("tutorial_seen", 1))
	assert_false(second.call("tutorial_seen", 2))
	assert_true(second.call("tutorial_popped", 8))
	assert_eq(second.call("get_attempts", 8), 0, "a fail is not an attempt by itself")
	second.call("reset_progress")
	assert_eq(second.call("get_fails", 8), 0)
	assert_false(second.call("tutorial_seen", 1))
	assert_false(second.call("tutorial_popped", 8))

func test_reset_tutorials_keeps_stars() -> void:
	var manager: Node = _manager()
	manager.call("record_result", 1, 500, 2)
	manager.call("note_fail", 1)
	manager.call("mark_tutorial_seen", 1)
	manager.call("reset_tutorials")
	assert_eq(manager.call("get_stars", 1), 2)
	assert_eq(manager.call("get_fails", 1), 0)
	assert_false(manager.call("tutorial_seen", 1))
```

(Use the file's existing helper name and free pattern; if the helper is not `_manager()`, adapt the call, not the assertions.)

- [ ] **Step 2: Run, expect failures** (missing script / methods):
  `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_tutorial_policy test_save_manager 2>/dev/null`
- [ ] **Step 3: Implement** `tutorial_policy.gd` and the `SaveManager` methods as specified (static typing, `##` headers).
- [ ] **Step 4: Run again, expect 0 failures**, then the whole unit suite: `$GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null` (exit code 0).
- [ ] **Step 5: Commit** "Tutorial policy and saved tutorial facts (spec 15.30)".

---

### Task 2: Board wiring, Tutorial key, level cues, after-fail opening

**Files:**
- Modify: `src/main/game_board.gd`, `src/systems/key_bindings.gd`, `src/levels/level_data.gd`, `src/systems/action_log.gd` (header text only)
- Modify: level JSONs `world_2/level_06.json`, `world_2/level_07.json`, `world_3/level_11.json`, `world_4/level_16.json`, `world_4/level_17.json`, `world_4/level_19.json`, `world_5/level_21.json` (add `"cue"` only)
- Modify: `tests/i18n_catalog.gd` (`LEVEL_TEXT_KEYS` += `"cue"`), `tests/unit/test_display_names.gd` (`LEVEL_TEXT_KEYS` += `"cue"`)
- Modify tests: `tests/unit/test_key_bindings.gd`, `tests/unit/test_level_data.gd`, `tests/unit/test_level_progression_format.gd`, `tests/smoke_autoloads.gd`, `tests/ui/test_shell_smoke.gd`, `tests/ui/test_board_smoke.gd`, `tests/ui/test_full_game.gd`, `tests/ui/test_wave_timing_smoke.gd`, `tests/ui/test_hud_layout_smoke.gd` (tutorial fit only; the pill is Task 3), `tests/ui/test_touch_hints_smoke.gd`, `tests/ui/test_rotation_smoke.gd`
- Modify: `locale/{nl,he,ru,pl,uk,rm}.json`

**Key (`key_bindings.gd`):**
- `const TUTORIAL: StringName = &"open_tutorial"`; `ACTION_NAMES[&"open_tutorial"] = "Open tutorial"`; in `ACTIONS` after `rewind_wave`: `{"id": &"open_tutorial", "name": ACTION_NAMES[&"open_tutorial"], "fixed": [], "defaults": [KEY_T]}`. Header's action list mentions it.
- `GameEvents.register_input_actions()` iterates `action_ids()`, so nothing else registers it; the Controls tab lists it by itself.

**Level cue (`level_data.gd`):**
- `const CUE_MAX_CHARS: int = 40`; `var cue: String = ""`; `"cue"` in the known-key list (`:299`); in `_parse_header()`: `cue = _optional_string(data, "cue")` and, when `cue.length() > CUE_MAX_CHARS`, `warnings.append("cue: %d characters, at most %d" % [cue.length(), CUE_MAX_CHARS])`; a `{key:...}` / `{keys:...}` token in a cue is a warning too ("cue: write it without keys; the board adds the key"), because the board adds the key half itself.
- `func has_cue() -> bool: return not cue.strip_edges().is_empty()`.
- Cue texts (English source, key-free, each <= 40 characters):
  - 6: `"New: Tide [-]."`
  - 7: `"New: the gauge, Basis and Overlord."`
  - 11: `"New: Echo [*]."`
  - 16: `"New: Prism [/]."`
  - 17: `"New: notes move along a cycle."`
  - 19: `"New: Observers that wait."`
  - 21: `"New: a timer on every wave."`

**Board (`game_board.gd`):**

```gdscript
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
## The level's cue is on the status line (spec 15.30). Carried in the resume
## state as "cue" so a flip or a language change writes it again.
var _cue_shown: bool = false

## Opens the tutorial for the player (Tutorial key, HUD pill). Returns true
## when it is open afterwards. Refused while a wave is replayed, the level is
## ending or over: the status line says so gently. Closes an intro or hint
## panel first. `how`: &"key" or &"button" (not logged; for tests' messages).
func request_tutorial(how: StringName = &"button") -> bool
## True while the cue is on the status line.
func is_cue_shown() -> bool
## The written / spoken cue line ("" when the level has none).
func cue_text(written: bool = true) -> String
```

- `load_level()`, replacing `:825-835`: when `show_intro and not resumed`: gather `seen := saves.tutorial_seen(n)`, `fails := saves.get_fails(n)`, `popped := saves.tutorial_popped(n)` (all false / 0 when `_saves()` is null), `has_tutorial := level.tutorial.has_steps() or not level.intro.strip_edges().is_empty()`; `match TutorialPolicy.at_start(...)`:
  - `SHOW_TUTORIAL`: `open_tutorial()` when the level has steps, else today's intro dialog. When `open_reason(...) == REASON_AFTER_FAILS`: `saves.mark_tutorial_popped(n)` and `_set_status(I18n.t("Here is how this level works."))` behind the tutorial (and `_announce` it before the tutorial's own announcement).
  - `SHOW_CUE`: `_show_cue()`; `_focus_cursor()`.
  - `SHOW_NONE`: `_focus_cursor()`.
  The resumed `"tutorial_step"` branch stays. A resumed board with `resume.get("cue") == true` calls `_show_cue()` after the plan status.
- `open_tutorial()`: on success also `saves.mark_tutorial_seen(level_number)` and `_dismiss_cue()`. Signature unchanged; tests keep using it.
- `_show_cue()`: sets `_cue_shown = true`; `_set_status(cue_text(true), false, cue_text(false))`; `_announce(cue_text(false))`. `cue_text(written)`: `var cue := I18n.t_data(level.cue)`; with a key bound (`KeyBindings.label(KeyBindings.TUTORIAL)` not empty) and (`not written` or `Keycap.hints_shown()`): `I18n.t("%s Press %s for the tutorial.") % [cue, key]`; otherwise `I18n.t("%s The Tutorial button shows how it works.") % cue`.
- `_dismiss_cue()`: when `_cue_shown`: `_cue_shown = false`; if the session is planning, `_set_plan_status()`. Call it at the first board action: from `_log_add()` when `kind` is in `ActionLog.PLAYER_KINDS` or is `"pulse"` (one line; the log helper already runs for every player action), and from `open_tutorial()` and `request_tutorial()`. Any other `_set_status()` caller just overwrites the line; `_set_status()` sets `_cue_shown = false` unless called from `_show_cue()`.
- `_on_key_hints_changed()` and the key-rebind refresh (`:2560`, `:2574`): when `_cue_shown`, write the cue again (`_show_cue()` without the announcement).
- `get_resume_state()`: add `"cue": _cue_shown`; document it in the resume-state list (`:620-635`).
- `_begin_ending()`: next to `note_attempt()`: `if not won: saves.note_fail(level_number)`. Leaving for the menu never reaches `_begin_ending()`, so it is not a fail.
- `_unhandled_key_input()`: a new branch in the planning `if/elif` chain: `elif _action(event, &"open_tutorial"): request_tutorial(&"key")`. In the `_replaying or _ending` branch, `_action(event, &"open_tutorial")` calls `request_tutorial(&"key")` too (which refuses with the gentle line) and consumes the key. While a dialog is open the key does nothing (unchanged early return).
- `request_tutorial()`: `if is_tutorial_open(): return true`; refuse when `session == null or session.is_finished or _replaying or _ending` -> `_set_status(I18n.t("The tutorial opens while you plan a wave."))`, return false; when `_dialog_mode in [DIALOG_INTRO, DIALOG_HINT]` `_close_dialog()`; `_ui_pressed()` only for the button route; then `open_tutorial()`; when it returns false (no steps) `_set_status(I18n.t("This level has no tutorial."))`.
- Wire the HUD signal (it exists after Task 3; add the connection here behind `if _hud.has_signal(&"tutorial_pressed")` so Task 2 runs alone, and drop the guard in Task 3): `_hud.tutorial_pressed.connect(_on_tutorial_button_pressed)` next to `:1652`; `_on_tutorial_button_pressed()` calls `request_tutorial(&"button")`.
- Action log: `_log_tutorial_opened(by_player: bool)`; `again` = `by_player or _log.tutorial_opened()`. `request_tutorial()`, `_on_hint_tutorial_pressed()` and `_on_dialog_tutorial_pressed()` pass true; the policy's openings and the resume pass false. Implement by setting a member `_tutorial_by_player` around the `open_tutorial()` call (keeps `open_tutorial(step)`'s signature). `action_log.gd` header `:51`: `tut_open  again (true when the player opened it, or it was opened before in this visit)`; the `has_player_action()` doc follows. No change to `KINDS`, `SHAPES`, the server, or `PlayReport`.
- Header LEVEL START (`:81-91`) rewritten: the policy, the cue, the after-fails opening, the Tutorial key and pill, the hint chip and Hint panel buttons, resume behaviour; the board's key list (`:205`) adds "T opens the tutorial".

**Tests:**
- `tests/unit/test_key_bindings.gd`: `test_action_list` expects `&"open_tutorial"` last and `KeyBindings.action_name(KeyBindings.TUTORIAL) == "Open tutorial"`; add `assert_eq(KeyBindings.default_keys(KeyBindings.TUTORIAL), [KEY_T])` (use the file's existing accessor for defaults); `:396` `KEY_T` -> `KEY_O`. The existing "no default key is reserved or shared" loop covers T.
- `tests/smoke_autoloads.gd:45`, `:65`: add `&"open_tutorial"` and `&"open_tutorial": [KEY_T]`.
- `tests/ui/test_shell_smoke.gd:932-933`: `KEY_T` -> `KEY_O`.
- `tests/unit/test_level_data.gd`: `test_cue_parses_and_warns`: a level with `"cue": "New: Tide [-]."` has `cue` set, `has_cue()` true, no warning; a 41-character cue gives one warning containing "cue:"; a cue with `{key:show_hint}` gives a warning; a non-string cue is an error.
- `tests/unit/test_level_progression_format.gd`: `test_cue_levels`: the levels with a cue are exactly `[6, 7, 11, 16, 17, 19, 21]`, each loads with no warning, each cue starts with "New: " and is at most `LevelData.CUE_MAX_CHARS`; level 19 still `has_waiting()` and its tutorial still has 6 steps (the `waiting_trail` step stays).
- `tests/ui/test_board_smoke.gd` (scratch save already at `:240`):
  - `:668-669`: replace the "intro panel shown" check with the policy: call `_saves.call("reset_tutorials")` before the per-level loop; then for each level `n` expect `is_tutorial_open() == (n <= 2)`, and `is_cue_shown() == level.has_cue()` for `n >= 3`; close what is open with `close_dialog()` before the solution is played.
  - `_test_tutorials` / `_walk_tutorial` (`:2803-2864`): after loading, open with `board.call("request_tutorial", &"key")` (or a real key press of T: `_key(KEY_T)`) when it is not already open; the check at `:2864` reads "level %d: the Tutorial key opens it".
  - `_test_tutorial_controls` (`:2929`), `_test_tutorial_reopen` (`:3097`), `_test_tutorial_large_text` (`:3145`): open it explicitly at the start the same way; the reopen and refusal checks stay.
  - New `_test_start_policy()` with assertions:
    1. Fresh tutorial facts: level 1 opens its tutorial; `_saves.tutorial_seen(1)` is true afterwards; `restart_level()` opens nothing; a new board on level 1 opens nothing.
    2. Level 2: first board opens it; a second board on level 2 does not.
    3. Level 3 opens on the board: no dialog, the focus is on a grid cell, the status is the plan status, `is_cue_shown()` false.
    4. Level 7: `is_cue_shown()` true, the status text contains "New: the gauge" and "T"; placing an operator (`place_operator_at`) clears it (`is_cue_shown()` false, status is the plan status); a new board, then `show_hint()`, clears it too.
    5. After fails: on level 8, finish two attempts that are not won (drive `start_pulse()` with nothing placed until the session ends; assert `session.outcome != GameTypes.OUTCOME_WIN`), check `_saves.get_fails(8) == 2`; a new board on level 8 opens the tutorial, the status says "Here is how this level works.", `tutorial_popped(8)` is true; close it; a third non-won attempt and a new board: no tutorial.
    6. A won attempt adds no fail (play level 3's solution; `get_fails(3)` unchanged); going to the menu mid-level adds no fail.
    7. The T key: on level 9 (no cue, closed), `_key(KEY_T)` opens the tutorial; during a replay T opens nothing and the status says "The tutorial opens while you plan a wave."; with the hint chip shown, T closes the hint and opens the tutorial.
    8. The action log: after T opened the tutorial on a fresh visit, `board.get_action_log().has_player_action()` is true; after the first-visit opening on level 1 alone, it is false.
    9. A resume state taken while the cue shows has `"cue": true`, and a board set up with it shows the cue again.
- `tests/ui/test_full_game.gd` `_close_start_panel` (`:268-288`): expect the tutorial only when `n <= 2` and level `n` was not opened before in this run (keep a `Dictionary` of levels already visited, or call `reset_tutorials()` once at the start of the run); levels 3+ expect `not is_dialog_open()` at once and, on cue levels, the cue on the status line; the focus check stays. The 25-level run, the failure with "What went wrong" and the settings round trip must still pass.
- `tests/ui/test_wave_timing_smoke.gd:379-382`: call `board.call("request_tutorial")` (or `open_tutorial`) when the dialog is not open, then keep the "nothing counts while the tutorial is open" assertion; add: on level 7 (cue) the planning clock runs at once (`pacer.step(2.0)` -> `plan_elapsed == 2.0`), the cue does not hold it.
- `tests/ui/test_hud_layout_smoke.gd` `_test_tutorial_fit` (`:899-910`): after `setup`, if the tutorial is not open, `board.call("open_tutorial")`, so levels 3+ keep their fit coverage at every frame and font scale (no early `return` for a closed tutorial).
- `tests/ui/test_touch_hints_smoke.gd` `:266` and `:721`: call `_saves.call("reset_tutorials")` before `_start_level(1)` so level 1 opens on its first visit as before. New check: on level 7 with touch forced, the status line's written text contains "The Tutorial button shows how it works." and no key name, and its spoken form (the HUD status accessible name) contains "T".
- `tests/ui/test_rotation_smoke.gd` `:186`, `:641`: `reset_tutorials()` before the level-1 start that expects the tutorial; new: a flip while the cue shows on level 7 keeps the cue (the new screen `is_cue_shown()`).
- Grep the other smoke tests for checks of the start status or `is_dialog_open()` right after a level start on levels 6, 7, 11, 16, 17, 19, 21 (`grep -n "is_dialog_open\|status_text\|set_status" tests/ui/*.gd`) and make each accept the policy.

**i18n:** new keys: "Open tutorial", "%s Press %s for the tutorial.", "%s The Tutorial button shows how it works.", "Here is how this level works.", "The tutorial opens while you plan a wave.", "This level has no tutorial.", the seven cues. `tests/i18n_catalog.gd:31` and `tests/unit/test_display_names.gd:61` gain `"cue"` so the cues are extracted and checked for old words. Translate in all six catalogs ("Tutorial" in the cue templates is the button's label, so it must match the pill's translation from Task 3: add "Tutorial" now too).

- [ ] **Step 1:** Write the unit tests (key bindings, level data, progression format) and run them failing: `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_key_bindings test_level_data test_level_progression_format 2>/dev/null`.
- [ ] **Step 2:** Implement the key, `LevelData.cue`, the seven cues; the unit tests pass.
- [ ] **Step 3:** Implement the board changes and the action-log header text.
- [ ] **Step 4:** Update and add the smoke checks listed above.
- [ ] **Step 5:** i18n: `$GODOT --headless --path . --script res://tests/i18n_extract.gd -- --todo nl` (and he, ru, pl, uk, rm), translate, merge; `$GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null` prints 0 unresolved / 0 missing / 0 broken.
- [ ] **Step 6: Verify** (one at a time, each exit 0):
  ```sh
  $GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/hint_player.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/smoke_autoloads.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_full_game.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_wave_timing_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_touch_hints_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_rotation_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_shell_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_rewind_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_hint_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_language_smoke.gd 2>/dev/null
  ```
- [ ] **Step 7: Commit** "Tutorials closed by default: start policy, Tutorial key, level cues (spec 15.30)".

---

### Task 3: The HUD Tutorial pill in every layout

**Files:**
- Modify: `src/ui/hud.gd` (not the Waiting Observers parts listed in Global Constraints)
- Modify: `src/main/game_board.gd` (drop the `has_signal` guard from Task 2; `_hud.set_tutorial_available()` in `load_level()`)
- Modify tests: `tests/ui/test_hud_layout_smoke.gd`, `tests/ui/test_board_smoke.gd`, `tests/ui/test_touch_hints_smoke.gd`, `tests/ui/test_rewind_smoke.gd` (only if its button-row checks list the row's buttons), `tests/unit/test_hud_strip.gd` / `tests/unit/test_hud_pills.gd` only if they enumerate the rail buttons
- Modify: `screens/shots.gd`, `tests/i18n_pseudo.gd`
- Modify: `locale/*.json` for the pill's new texts

**Interface (`hud.gd`):**

```gdscript
signal tutorial_pressed()
var tutorial_button: Button = null   # name "TutorialButton"
## Hides the pill on a level that has neither tutorial steps nor an intro.
func set_tutorial_available(available: bool) -> void
```

- Built in `_build()` with `_rail_button(I18n.t("Tutorial"), I18n.t("Tutorial"), "")` (the same black-glass pill as Hint: `UiStyle.pill_button_box(&"glass", ...)` through the rail theme), `tutorial_button.pressed.connect(_emit_pressed.bind(&"tutorial_pressed"))`, placed in `ButtonRow` right after `HintButton` (row order: Hint, Tutorial, Restart, Menu, [Mistakes], Settings; Settings stays last, `last_focus()` unchanged).
- `set_mode()`: `tutorial_button.disabled = not plan` (like Hint).
- `refresh_key_hints()`: `tutorial_button.text = I18n.t("Tutorial")`; `Keycap.set_button_key(tutorial_button, _cap_key(KeyBindings.TUTORIAL), RAIL_CAP)`; `var tutorial_text := I18n.t("Shows how this level works, step by step.")`; `accessibility_description = tutorial_text + shortcut_text(KeyBindings.TUTORIAL)`; `tooltips[tutorial_button] = tutorial_text + shortcut_tokens(KeyBindings.TUTORIAL)`; `bare[tutorial_button] = tutorial_text` (so touch phones get no "Shortcut:" and no cap).
- Add it everywhere Hint is listed as a text button of the row: `_cap_buttons()` and `_set_bare_caps()` (BARE CAPS), `_fit_last_row_font()` (LONG WORDS: the size is shared by the row's text buttons), `_tighten_button_row()`, and `_portrait_rows()` (`last` = Hint, Tutorial, Restart, Menu, Settings; candidates that may move up into the edit lines: Hint, Tutorial, Restart, Menu).
- **Home rule (no new line).** Landscape rail (1280x720, tall rail) keeps it in `ButtonRow`. In the compact layout (`_apply_compact(true)`), when `ButtonRow` with the pill (plus the rewind buttons when `_place_rewind()` put them there) would need one more flow line than without it (`flow_lines()` on the members' minimum widths, the same helper the portrait rules use), the pill moves to `EditRow` after Remove (and after the mistakes toggle); `_place_tutorial_pill()` decides, runs after `_place_rewind()`, and keeps focus across a move as the mistakes toggle does. In portrait the pill takes part in `_portrait_rows()` like Hint; on the tablet panel `TrayLine` is counted (`tray_line_fits()` uses the edit row's width with the pill). Above font scale 1.0 a wrap is accepted where the page already scrolls (as today for the row).
- Header: a TUTORIAL PILL paragraph (spec 15.30) next to REWIND; the BARE CAPS and LONG WORDS paragraphs name the pill.
- Board: in `load_level()` `_hud.set_tutorial_available(level.tutorial.has_steps() or not level.intro.strip_edges().is_empty())`; the tutorial's `point` target map (`open_tutorial()` `:850-854`) is unchanged.

**Tests:**
- `test_hud_layout_smoke.gd`: `"TutorialButton"` in `ESSENTIAL` and `FIXED` (`:198-207`); every existing level / frame / font-scale / portrait / tablet / tall pass then checks it is on screen and unscrolled. Add `_check_tutorial_pill(hud, where)`: the pill is visible, at least 44x44 (`UiStyle.SIZE_TARGET`), its text is "Tutorial", it is disabled during the replay and enabled while planning, the rail is not taller than the frame, and in the compact layout `ButtonRow` has as many flow lines as it had before the pill existed (compute with the members minus the pill). Right to left (`he`): it is drawn right of Hint's mirrored position as the row's locale order says (Hint's neighbour in visual order). The waiting pass (levels 19, 20) stays green and is not edited.
- `test_board_smoke.gd`: pressing `TutorialButton` (`_press()` / `emit_signal(&"pressed")`) opens the tutorial on level 9; while replaying it is disabled; on level 19 the pill opens the tutorial and `get_tutorial().next()` four times reaches step 5 (index 4) whose demo is `waiting_trail` (read it from `level.tutorial.steps[4]`).
- `test_touch_hints_smoke.gd`: with touch forced, `_check_capless(hud, ["TutorialButton"], ...)` (no keycap icon), its tooltip has no "Shortcut:", its `accessibility_description` still names T; a key press brings its cap back.
- `screens/shots.gd`: two new shot names, `board_cue` (level 7 at start, cue on the status line) and `board_tutorial_pill` (level 9 with the pill focused; keyboard mode); add both to the "names:" help line at `:329` and to the header; each must report "short by 0" at every scale.
- `tests/i18n_pseudo.gd`: two new states, `cue` (level 7 just loaded; the status line, its accessible name and the announcement) and `pill` (the pill's text, tooltip, accessible name and description); both pass with `--rtl` and at `--size 960x540` and `--size 390x664`.

- [ ] **Step 1:** Add the layout smoke checks and the board smoke pill pass; run them failing.
- [ ] **Step 2:** Build the pill, its texts, lists and the home rule.
- [ ] **Step 3:** i18n: "Tutorial" (already added in Task 2), "Shows how this level works, step by step." in all six catalogs; `i18n_extract.gd` 0 / 0 / 0.
- [ ] **Step 4: Verify** (one Godot process at a time, each exit 0 unless noted):
  ```sh
  $GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_touch_hints_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_rewind_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_rotation_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_language_smoke.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/ui/test_full_game.gd 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd -- --size 960x540 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd -- --size 390x664 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd -- --size 360x560 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd -- --size 768x1024 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd -- --touch --size 960x540 2>/dev/null
  $GODOT --headless --path . --script res://screens/shots.gd -- --lang he --size 960x540 2>/dev/null
  $GODOT --headless --path . --script res://tests/i18n_pseudo.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --rtl 2>/dev/null
  $GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --size 960x540 2>/dev/null
  $GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --size 390x664 2>/dev/null
  ```
  Every shots run: every region "short by 0".
- [ ] **Step 5: Commit** "Tutorial pill next to Hint in every HUD layout (spec 15.30)".

---

### Task 4: Spec ruling 15.30, docs, catalogs, play-data decision

**Files:**
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new `### 15.30 Tutorials closed by default` after 15.29; one sentence in 15.10 "When it shows" pointing to 15.30)
- Modify: `CLAUDE.md` (Levels paragraph; Keyboard section; unit test count; the smoke-test comments that change)
- Modify: `src/levels/level_data.gd` header (`"cue"`; ACTION list gains `rewind_wave` and `open_tutorial`)
- Modify: `src/systems/action_log.gd` header (checked: done in Task 2), `services/` untouched
- Modify: `locale/*.json` only if anything is still missing

**15.30 content:** overrides 15.10's "shown at level start". (1) Levels 1-2: first visit only, saved as `tutorial/seen_<n>`, set by any opening. (2) Level 3 on: no tutorial at start; the seven cue levels (6, 7, 11, 16, 17, 19, 21) show a one-line cue on the status line, non-blocking (the wave clock runs), gone at the first board action, kept through a flip or a language change, written without the key on touch phones. (3) After two finished tries that were not won (overload, stasis, goal not met; a win or leaving for the menu does not count; `progress/fails_<n>`, saved across sessions), the next fresh start opens the tutorial once per level (`tutorial/popped_<n>`), with "Here is how this level works." (4) On demand: the Tutorial key (`open_tutorial`, default T, rebindable) and the HUD's Tutorial pill next to Hint, enabled while planning; the hint chip's Tutorial button and the Hint panel's "Show tutorial" stay. (5) Restart (F5) and resume show nothing new; an open tutorial survives a flip or language change at its step. (6) Reset progress forgets all of it. (7) Play data: `tut_open.again` now means "opened by the player, or opened before in this visit"; no new event, no server change, no consent text change. (8) The pure rule is `src/systems/tutorial_policy.gd`; the tests are named.

**CLAUDE.md:** the Levels paragraph's "shown instead of the `intro` panel at level start (not on restart or resume; the Hint panel reopens it)" becomes the 15.30 policy with the cue field and the Tutorial key / pill; the Keyboard section and the Rewind bullet's key style gain "`KeyBindings.TUTORIAL` (default T)"; the unit test count in "Unit tests (N tests, ~30 s)" becomes the number the runner prints; the board smoke and HUD layout smoke comments mention the start policy and the pill; the shots option list gains `board_cue` and `board_tutorial_pill`; the pseudo-locale state count follows.

- [ ] **Step 1:** Write 15.30 and the 15.10 pointer.
- [ ] **Step 2:** Update CLAUDE.md and the `level_data.gd` header.
- [ ] **Step 3:** Confirm the play-data decision: `grep -n "tut_" services/equilibrium-api/src/*.js` shows only the unchanged schema line; `test_action_log` passes; no change under `services/`.
- [ ] **Step 4: Final verification** (one at a time):
  ```sh
  $GODOT --headless --path . --script res://tests/run_tests.gd 2>/dev/null          # note the count for CLAUDE.md
  $GODOT --headless --path . --script res://tests/i18n_extract.gd 2>/dev/null        # 0 / 0 / 0
  $GODOT --headless --path . --script res://tests/verify_levels.gd 2>/dev/null
  $GODOT --headless --path . --script res://tests/hint_player.gd 2>/dev/null
  for t in test_board_smoke test_shell_smoke test_debug_smoke test_atmosphere_smoke test_wave_timing_smoke \
           test_hud_layout_smoke test_full_game test_rewind_smoke test_hint_smoke test_menus_smoke \
           test_result_tabs_smoke test_settings_tabs_smoke test_language_smoke test_touch_hints_smoke \
           test_rotation_smoke test_splash_smoke; do
    $GODOT --headless --path . --script res://tests/ui/$t.gd 2>/dev/null || echo "FAILED $t"
  done
  $GODOT --headless --path . --script res://tests/smoke_autoloads.gd 2>/dev/null
  ```
  (Run the loop's members one after another as written; never in parallel.) Then the shots and pseudo-locale runs of Task 3 once more.
- [ ] **Step 5: Commit** "Spec 15.30: tutorials closed by default; docs and catalogs".

## Manual check (owner, after Task 4)

Fresh save: level 1 opens its tutorial, Retry does not; level 3 opens on the board; level 7 shows its cue, which goes at the first action; two losses on level 8 open the tutorial on the third try and a fourth try does not; T and the pill open it on any level, also on a touch phone (pill only, no keycap).
