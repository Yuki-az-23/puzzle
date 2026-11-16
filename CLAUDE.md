# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**The Operator Matrix** — a turn-based 2D puzzle game in Godot 4.6 (GDScript, GL Compatibility renderer), targeting web export with full keyboard and screen-reader accessibility. The player places operators (Adder, Subtractor, Multiplier, Divider) on a grid, then fires a pulse; particles leave sources, are transformed by the operators they hit, and must reach collectors.

The design spec is `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`. Code comments cite it by section number ("spec 11.1", "15.3"). **Section 15 "Implementation Rulings" overrides the earlier sections** where they disagree.

## Commands

There is no `godot` on PATH. Use the app binary:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot

# Unit tests (487 tests, ~4s). Exit code = number of failures.
$GODOT --headless --path . --script res://tests/run_tests.gd
# Filter: runs any test whose "file::method" contains one of the given texts
$GODOT --headless --path . --script res://tests/run_tests.gd -- combos
$GODOT --headless --path . --script res://tests/run_tests.gd -- test_operators::test_adder

# Level verifier: validates each level JSON, plays its stored solution,
# checks it wins and reaches 3 stars, and checks that doing nothing does not win
$GODOT --headless --path . --script res://tests/verify_levels.gd              # all 25
$GODOT --headless --path . --script res://tests/verify_levels.gd -- world_1   # one world
$GODOT --headless --path . --script res://tests/verify_levels.gd -- --trace 7 # with event log

# Smoke tests (need the real scene tree / autoloads)
$GODOT --headless --path . --script res://tests/smoke_autoloads.gd
$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd
$GODOT --headless --path . --script res://tests/ui/test_shell_smoke.gd

# Run the game
$GODOT --path .
```

Headless runs always print two harmless warnings from addons ("Addon only available for web platform", "Unable to set TCP no delay option"). Add `2>/dev/null` to hide them.

Running `verify_levels.gd` with no arguments currently fails: only 12 of the 25 level files exist (1-5, 11, 16-18, 21-23). Check one world or one level while the rest are being written; a missing file only counts as a failure for a full run or with `--strict`.

There is no linter and no build step. A script error shows up as a failed test, because the runner fails any test during which the engine logs an error.

## Godot MCP

Three addons are enabled in `project.godot`. Do not edit any of them.

- `addons/godot_ai_bridge/` — the bridge for the `godot-mcp` server that this setup uses (tools named `godot_*`: scene, script, editor and `godot_runtime_*` tools). It listens on `127.0.0.1:6550` and only works while the Godot editor is open on this project. Check with `godot_connection_status` before relying on editor or runtime tools; the file-based tools and the headless commands above work without the editor.
- `addons/godot_mcp/` (v0.5.0) — client for a different MCP server. It does not talk to the server above.
- `addons/godot-aria/` — ARIA / screen-reader layer for the web export. It is inactive on desktop.

## Architecture

### Simulation and presentation are separate

Everything under `src/systems/`, `src/operators/`, `src/grid/grid_manager.gd`, `src/particles/particle_data.gd` and `src/levels/level_data.gd` is pure `RefCounted` code: no scene tree, no autoloads, deterministic. This is why the unit tests and the level verifier run headless in seconds.

`GameSession` (`src/systems/game_session.gd`) is the one facade onto the simulation, used by the board, the tests, the verifier and the debug console. Its phases are `&"plan"` → `resolve_pulse()` → `&"resolved"` → `begin_plan()` → … → `&"ended"`.

`resolve_pulse()` computes the **whole turn at once** through `CascadeResolver` and returns a `TurnResult` holding an event log. The board (`src/main/game_board.gd`) then **replays** that log as animation. Consequences:

- Game rules belong in the simulation, never in the board or in animation callbacks.
- `GameSession.ended` fires before the replay has been shown, so the UI waits for its replay before showing a result.
- Operators are locked during `&"resolved"`; edits return `false`.
- The simulation never emits `GameEvents` signals. The board emits them while replaying.

### Screens and the signal bus

`Main` (`src/main/main.gd`) owns the active screen. Screens never reference each other; they call `GameEvents.go_to(screen, params)`, and Main instantiates the scene and calls its optional `setup(params)` **before** it enters the tree. Screen ids and their params are listed at the top of `main.gd`. The second half of `main.gd` is the shared static look of the menu screens, used as `const Shell := preload("res://src/main/main.gd")`.

`GameEvents` (autoload) is the global signal bus between board, HUD, audio and accessibility. It also owns the keyboard part of the InputMap (see "Keyboard and key bindings"), so the game actions are not in `project.godot`.

Other autoloads: `SettingsManager`, `SaveManager`, `LevelManager`, `AudioManager`, `AudioInit`. Scripts look the singletons up in the tree instead of using their global names, so they still compile where autoloads are not registered (the `--script` test runs).

### Keyboard and key bindings

The player can rebind keys (spec 15.9). Three places, one direction of flow:

- `src/systems/key_bindings.gd` (`KeyBindings`, pure `RefCounted`) holds the rules: the action list with names and default keys (`ACTIONS`), fixed keys that can never be removed (arrows, Enter, Space, Escape), reserved keys, conflict refusal, reset, key names for hints, plain-data load/save. An action id is its InputMap action name.
- `SettingsManager.key_bindings` is the live instance. It is stored in `user://settings.cfg`, section `controls` (only actions that differ from their defaults), and read back defensively.
- `GameEvents.register_input_actions()` copies it into the InputMap at startup and after every change. W A S D are extra keys on the built-in `ui_up/down/left/right`, which is why they move wherever the arrows move. While a `LineEdit`/`TextEdit` has focus, only the fixed keys stay in the InputMap.

Never write a key name into a string. Ask for it: `KeyBindings.label(&"rotate_operator")` gives `"R"`, `KeyBindings.keys_text(&"remove_operator")` gives `"X, Delete or Backspace"`, both `""` when the action has no key; level `intro`/`hint` texts use `{key:rotate_operator}` / `{keys:remove_operator}` tokens (an unknown token is a `LevelData` warning). Code tests InputMap actions, never keycodes. The rebinding UI is the Controls section of `src/ui/accessibility_settings.gd`.

Tests that change bindings or settings first point `SettingsManager.settings_path` at a scratch file and call `load_from_disk()` (as the smoke tests do), so the player's `settings.cfg` is never written.

### Levels

Levels are JSON at `src/levels/data/world_W/level_NN.json`: 5 worlds of 5 levels, numbered 1-25 across worlds. The format is documented in the header of `src/levels/level_data.gd`. `LevelData.load_from_file()` always returns an object; check `is_valid()` before using it. Every level stores a `"solution"`, which the verifier plays. Keys starting with `_` are comments.

Most levels also have a `"tutorial"` (spec 15.10): a few short animated steps shown instead of the `intro` panel at level start (not on restart or resume; the Hint panel reopens it). Each step's `demo` is a miniature level resolved by the real `GameSession` (`src/systems/tutorial_demo.gd`) and replayed by `src/ui/tutorial_player.gd`; `intro` stays the full sentence that screen readers hear. Captions use `[KIND:words]`, `{key:ACTION}` and `|`; `tests/unit/test_tutorial.gd` fails a caption that names something its demo does not show, and the verifier fails a demo that does not play.

### Other things to know

- **No audio files.** Every sound is synthesised in `src/systems/audio_synth.gd` and rendered in small blocks over several frames, because the web export has one thread.
- **Debug tools** (spec 10) load only in debug builds: an overlay and a console whose commands live in `src/debug/debug_commands.gd` (pure parsing and execution, unit-tested).
- The board builds its node tree in code. `game_board.tscn` is nearly empty; node names follow spec 11.1.

## Conventions

- Scripts refer to each other with `const Name := preload("res://...")`. There are **no `class_name` declarations**; follow this. Cyclic preloads are the reason `operator_factory.gd` is separate from `operator_base.gd`.
- Static typing everywhere, including loop variables (`for file: String in files`).
- Each script opens with a `##` doc comment covering its usage and contract. Read it before changing the file, and keep it up to date.
- Unit tests are `tests/unit/test_*.gd` extending `res://tests/test_base.gd`. Every `test_` method runs on a fresh instance. A test fails if it makes no assertion or if the engine logs an error; set `expected_errors` when an error is intended.
- Line endings LF, charset UTF-8. `.godot/` and `android/` are git-ignored. Commit the `.uid` files that Godot generates next to scripts.
