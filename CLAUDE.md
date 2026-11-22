# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Equilibrium** (working title: The Operator Matrix; subtitle "Quantum Equilibrium State of Notion") — a turn-based 2D puzzle game in Godot 4.6 (GDScript, GL Compatibility renderer), targeting web export with full keyboard and screen-reader accessibility. The player places operators (Kin [+], Tide [-], Echo [*], Prism [/]) on a grid, then fires a pulse; particles leave Emitters, are transformed by the operators they hit, and must reach Observers. From level 7 a chaos gauge has two losing ends, Basis (all order) and Overlord (chaos), and the middle band, Equilibrium. It speaks seven languages (spec 15.22: English, Dutch, Hebrew right to left, Russian, Polish, Ukrainian, Romansh), chosen with drawn flags on the title, in the HUD and in Settings; English text is the catalog key.

**Display names and internal names** (spec 15.20). The player reads and hears only the display names above. They live in one place, `src/systems/names.gd` (`Names`: `operator()`, `signed()` gives "Kin [+]" for written text, `spoken()` / `spoken_text()` give "Kin, plus" for screen readers, `GAME_TITLE`, `BASIS`, `OVERLORD`, `EQUILIBRIUM`); no other script types one of those names in a string, and level JSON texts write them out. Internal ids keep the working names and never change: file names (`adder.gd`), `GameTypes.OpType.ADDER`, level-file keys and `"type"` values (`"adder"`, `"subtractor"`, `"multiplier"`, `"divider"`), the outcomes `&"overload"` and `&"stasis"`, save and settings keys, debug commands. `tests/unit/test_display_names.gd` fails a player text that uses a working name and a script that retypes a display name. `project.godot`'s name is now "Equilibrium", which moved `user://` on desktop: `src/systems/legacy_user_data.gd` copies an old save and settings from the "The Operator Matrix" folder once.

**Story names** (spec 15.27; the whole ruling is `docs/superpowers/specs/2026-11-20-narrative-design.md`, A.9 and Part B Phase 1). The four particles are Amplitude, Frequency, Resonance and Decay (in the order red, blue, green, yellow; short letters A, F, R, D), the board pieces are Emitter, Observer and Barrier, and the worlds are Hum, Surge, Feedback, Undertow and Stillness. They live in `src/systems/names.gd` too: `PARTICLES`, `PARTICLE_LETTERS`, `PARTICLE_PHRASES` ("Amplitude circle"), `EMITTER` / `EMITTERS`, `OBSERVER` / `OBSERVERS`, `BARRIER` / `BARRIERS`, `WORLDS`, and `particle()`, `particle_letter()`, `particle_phrase()`, `emitter_tag(index)`, `observer_tag(index)` (from `emitter_initial()` / `observer_initial()`, which the debug wireframe uses too); the tags draw "E1" and "O2" on the board and are never translated. The particle and piece names are proper names, English in all seven languages (a particle phrase translates only its shape word); the world headings are translated through `I18n.t(Names.WORLDS[i])`. Internal ids are unchanged: `red` / `blue` / `green` / `yellow`, `source` / `collector` / `wall`, the tutorial tags `[red:...]` and the level-file keys. The debug commands print the internal ids (`red`, `source 0`, `collector 0`, `Adder`); only the cell inspector's "particles here now" lines repeat the board's own particle descriptions, which use the display names ("#7 Amplitude circle particle, density 3, drifting"). A level text says "type" for a particle type, never "kind" (which sounds like Kin); level 17 calls the types "notes" and says once that they are the four types of particle. `tests/unit/test_display_names.gd` fails a player text or level text that uses an old word (`OLD_STORY_WORDS`) or "kind", and a script that retypes a name (singular or plural, a piece name in any case). The "green band" is now the Equilibrium zone. The creator splash also carries the content note on grief and guilt (spec 15.27 A.11).

The design spec is `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`. Code comments cite it by section number ("spec 11.1", "15.3"). **Section 15 "Implementation Rulings" overrides the earlier sections** where they disagree.

## Commands

There is no `godot` on PATH. Use the app binary:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot

# Unit tests (1143 tests, ~30 s). Exit code = number of failures.
$GODOT --headless --path . --script res://tests/run_tests.gd
# Filter: runs any test whose "file::method" contains one of the given texts
$GODOT --headless --path . --script res://tests/run_tests.gd -- combos
$GODOT --headless --path . --script res://tests/run_tests.gd -- test_operators::test_adder
# Dark Stage (style doc section 9): the light timing rules and the light textures
$GODOT --headless --path . --script res://tests/run_tests.gd -- test_stage_light test_light_textures
# Action recording (spec 15.28): the log, what an attempt sends, the sender,
# the terms and age rules
$GODOT --headless --path . --script res://tests/run_tests.gd -- test_action_log test_play_report test_play_telemetry test_settings_play_data

# Level verifier: validates each level JSON, plays its stored solution,
# checks it wins and reaches 3 stars, and checks that doing nothing does not win
$GODOT --headless --path . --script res://tests/verify_levels.gd              # all 25
$GODOT --headless --path . --script res://tests/verify_levels.gd -- world_1   # one world
$GODOT --headless --path . --script res://tests/verify_levels.gd -- --trace 7 # with event log

# Hint follower: plays every level by doing only what the hint says; must win
# all 25. --scramble [--seed N] spoils the board each turn, --late N skips waves,
# --verbose prints each hint. Exit code = levels not won.
$GODOT --headless --path . --script res://tests/hint_player.gd
# Level slack (measuring tool, always exit 0): static winners, chaos margins,
# star shares. ~20 s per level; run one world at a time.
$GODOT --headless --path . --script res://tests/level_slack.gd -- world_2
$GODOT --headless --path . --script res://tests/level_slack.gd -- --no-search   # all 25, fast

# Smoke tests (need the real scene tree / autoloads)
$GODOT --headless --path . --script res://tests/smoke_autoloads.gd
$GODOT --headless --path . --script res://tests/ui/test_board_smoke.gd
$GODOT --headless --path . --script res://tests/ui/test_shell_smoke.gd
$GODOT --headless --path . --script res://tests/ui/test_debug_smoke.gd
# Chaos atmosphere (spec 15.13): backdrop, gauge hints, reverb across 0-100-0
$GODOT --headless --path . --script res://tests/ui/test_atmosphere_smoke.gd
# Waves and time (spec 15.14): wave indicator on every level, planning/replay
# times, auto-pulse countdown (injected into a loaded level), holds, timer setting
$GODOT --headless --path . --script res://tests/ui/test_wave_timing_smoke.gd
# HUD layout (spec 15.14 "HUD fit", 15.16): every level fits 1280x720 and
# 960x540 (compact: 44 px buttons and cells) without scrolling, one wave
# readout, star marks, required combos; 1024x600 and font scale 2.0 too; every
# tutorial step fits 960x540 at font scale 1.0 and 2.0; upright tablets (the
# bases of six sizes: shared tray line, Pulse width, grid clearance, also with
# the mistakes toggle and in Hebrew) and tall sideways screens (four bases:
# grid centred left of the rail, no hollow band, the 16:9 status line back
# after a resize) (~25 s)
$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd
# End to end through main.tscn: every level from the title screen to its
# result (expected stars read from the level files), a failure with
# "What went wrong", the settings round trip, godot-aria present/absent
$GODOT --headless --path . --script res://tests/ui/test_full_game.gd
# Rewind and stamina (spec 15.19) on the real board: exact state after
# pulse, pulse, rewind (levels 10, 18, 21; also cell texts, path preview,
# banner, selection), refusals, the stamina rules (restart loops and level
# hopping give nothing; wave 2 costs 1), tap / hold / To wave 1 / the key,
# sliding off and lost releases (real mouse events), disabled buttons that
# say why, the effect and the flood's fade-out, the result row, the Settings
# round trip (~1 min)
$GODOT --headless --path . --script res://tests/ui/test_rewind_smoke.gd
# Hint states beyond one turn (spec 15.17, F1) on the real board
$GODOT --headless --path . --script res://tests/ui/test_hint_smoke.gd
# Synth Console look (visual style spec 4.1-4.6): title and level select
# (type variations, keycap hint, LED stars, five worlds fit 1280x720, high
# contrast, reduced motion); the result tabs (which tab opens, names, Ctrl+Tab,
# fit at font scale 2.0 and in high contrast; the cards' flip driven with
# step(): both faces, mid-flip scale, a re-sort, double presses, reduced
# motion; the key hints that dissolve on mouse movement and return on a key,
# with no layout change); the settings tabs (six tabs,
# keyboard switching, Tab order, 720 px fit, the tab remembered for the session);
# each of the three also has a 960x540 (compact layout) pass
$GODOT --headless --path . --script res://tests/ui/test_menus_smoke.gd
$GODOT --headless --path . --script res://tests/ui/test_result_tabs_smoke.gd
$GODOT --headless --path . --script res://tests/ui/test_settings_tabs_smoke.gd
# Language picker (spec 15.22) by keyboard: the title's language bar at the
# bottom (open 4 s on the first title, driven with step(); folded to the
# active flag; Down / Up / Escape; a pick reopens the title folded with the
# focus on it; blocked by the play data question; 960x540 at font 2.0), the
# HUD popup on level 10 (the board keeps its wave and placed operators),
# Hebrew right to left with the board left to right, arrows that follow the
# mirrored rows (level select, Settings tabs and flags), mistake markers
# written again, the Settings Language row, the settings.cfg round trip, a
# change during the last replay and the end banner (-> the result screen),
# back to English
$GODOT --headless --path . --script res://tests/ui/test_language_smoke.gd

# Key hints on touch phones (spec 15.23): with KeyHints forced to a touch
# phone, no keycaps on the HUD (which still fits 1280x720 and 960x540), no
# tray numbers, level 1's caption_touch, no title / settings key line, no
# Controls tab, a result screen with no key hints, no keyed tooltips; a key
# press (also one a screen consumes) brings them back on every screen; the
# touch status line ("Tap again to turn, hold to remove, drag to move") and
# the hold ring (after 0.15 s, gone on release, drift or remove)
$GODOT --headless --path . --script res://tests/ui/test_touch_hints_smoke.gd

# Rotation (spec 15.25) through main.tscn, by window size only: a flip
# mid-wave keeps wave, operators, timer and mistake markers; a flip during
# a replay, the end banner, a held operator or a held rewind waits for its
# end; the result tab, the Settings tab, the tutorial step and the play data
# question survive a flip; 390x664 <-> 390x750 (Safari's toolbar) does not
# reload or move the focus; after each reload the focus is on the screen's
# default control
$GODOT --headless --path . --script res://tests/ui/test_rotation_smoke.gd

# Creator splash (src/menus/creator_splash.gd): a normal start shows it first,
# a Main added by a harness starts on the title; Continue / Confirm / Escape /
# back lead to the title; not shown again; fit at 1280x720 and 960x540, font
# scales 0.8-2.0, both contrast modes; the drawing's two tokens, its static
# scan rows and its breath; the music held back until Continue. It waits 6 s
# of real time on the splash, so it takes about 15 s
$GODOT --headless --path . --script res://tests/ui/test_splash_smoke.gd

# Screenshots + layout measurer (style spec 5.4): creator splash, title, the title
# with the play data question (title_consent) and its age and terms cards
# (title_age, title_terms; their text may scroll inside the card), level select, every
# settings tab, a board level, the result screen of three attempts (fail, win
# below 3 stars, 3-star win; Summary and What went wrong where it has them)
# and every tutorial step, at font scales 0.8 / 1.0 / 1.5 / 2.0 in both
# contrast modes. Rows per state: page, squeeze, parent, each scroll, text,
# and on the board and tutorial the HUD rail width. Each must be "short by
# 0"; exit code = regions short by more than 0 (253 = an --only text matched
# no shot). Run it at both sizes: the default 1280x720 and --size 960x540
# (compact layout). Headless it only measures; with a display it also saves
# PNGs (default user://shots/). Options after --: --out DIR, --size WxH,
# --only a,b (shot names: splash, title_consent, title_age, title_terms, result_win3, mistakes, settings_sound, step_2, ...),
# --scales a,b, --level N, --tutorial N, --lang CODE (spec 15.22: the game in
# that language; PNG names then start with CODE_), --touch (spec 15.23: key
# hints hidden as on a touch phone; no Controls tab shot; PNG names start
# with touch_), --verbose
$GODOT --headless --path . --script res://screens/shots.gd
$GODOT --headless --path . --script res://screens/shots.gd -- --size 960x540
$GODOT --headless --path . --script res://screens/shots.gd -- --touch --size 960x540
$GODOT --headless --path . --script res://screens/shots.gd -- --lang he --size 960x540
# Portrait (spec 15.25): a size taller than 1.15 x its width is laid out
# upright. Run each of 390x664, 360x560, 430x740 and 768x1024, also with
# --touch and --lang he
$GODOT --headless --path . --script res://screens/shots.gd -- --size 390x664
$GODOT --path . --script res://screens/shots.gd -- --out /tmp/shots

# Pseudo-locale sweep (spec 15.22): every catalog key K becomes "‹K›" (as
# Dutch; --rtl: Hebrew), the game switches language through the title's
# picker, and every visible text, tooltip, accessible name / description,
# drawn widget text and announcement on ~76 states (splash, title + consent, age and terms cards,
# level select, each settings tab + confirmations, levels 1/7/8/13/21:
# tutorial steps, planning, hint presses, replay, after a pulse, rewind; the
# HUD language popup; fail / win / 3-star results with both tabs and open
# cards; retry with mistakes) is checked for English outside ‹ ›. Names,
# key names and native language names are allowed. Prints
# "state | path | property | text"; exit code = distinct offenders. ~6 s.
# Options after --: --only a,b (state names), --rtl, --size WxH, --verbose, --dump
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --rtl
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --size 960x540
$GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --size 390x664          # upright (also with --rtl)

# Translation catalogs (spec 15.22): counts the texts the game translates,
# lists every I18n.t() call it cannot resolve, and per language the keys
# missing, stale or broken (a token or placeholder lost). Must be 0 / 0 / 0.
# Exit code = unresolved + broken. --write: the key list locale/_template.json;
# --todo CODE: the missing keys of CODE as locale/_todo_CODE.json, to translate
# and merge by hand; --prune: drops stale keys from every catalog. (locale/_*
# is git-ignored and not exported.)
$GODOT --headless --path . --script res://tests/i18n_extract.gd
$GODOT --headless --path . --script res://tests/i18n_extract.gd -- --todo nl

# Run the game
$GODOT --path .
```

Headless runs always print two harmless warnings from addons ("Addon only available for web platform", "Unable to set TCP no delay option"). Add `2>/dev/null` to hide them.

All 25 level files exist, so a full `verify_levels.gd` run checks every level, including the escalation rule (spec 15.12: a round-1 layout left in place must not reach 3 stars). A missing file counts as a failure only in a full run or with `--strict`, so one world or one level can be checked while it is being rewritten.

Web export: `export_presets.cfg` has a "Web" preset (single-threaded, PWA in landscape, adaptive canvas, the godot-aria HTML shell). It writes to `build/web/index.html`, and `build/` is git-ignored. It leaves out `addons/godot_ai_bridge/`, `addons/godot_mcp/`, `tests/`, `docs/` and `screens/`. Their two autoloads stay in `project.godot` for the editor, so a web build only logs that it cannot load them. Exporting needs the 4.6.2 web export templates (installed on this machine under `~/Library/Application Support/Godot/export_templates/4.6.2.stable/`): `$GODOT --headless --path . --export-release "Web" build/web/index.html`.

**Look showcase** (`screens/look_showcase/`, design draft `docs/superpowers/specs/2026-11-20-landing-look-port-design.md`): a separate scene that shows the landing page's look (stage shader, the four aura shaders, stepping grain, glass pills, the red refused edge) on a sample board, a HUD sample and a menu sample, with Full / Light / reduced motion / high contrast and stress views. It is not part of the game: nothing under `src/` uses it, and the game's "Web" preset leaves `screens/` out. Run it with `$GODOT --path . res://screens/look_showcase/look_showcase.tscn` (options `--stress N --seconds S --quit`, `--shot PATH`, `--scale 1`, `--exact`). Its own preset "Showcase Web" sets the custom feature `showcase`, which picks `application/run/main_scene.showcase`: `$GODOT --headless --path . --export-release "Showcase Web" build/showcase/index.html`.

**Public test site** (`deploy/site/`, see its README): a Cloudflare Worker for equilibrium.solorpunk.com that serves the landing page (`docs/landing/index.html`) at `/`, this export at `/play/` and proxies `/api/*` to the Railway API. `bash deploy/site/scripts/build-site.sh` exports into `deploy/site/dist/play/` and stores the engine as `index.wasm.gz` (it is over Cloudflare's 25 MiB file limit; the Worker serves it gzipped). `cd deploy/site && npm test` tests the Worker. On the action-recording work the build refuses (exit 1, also with `SKIP_GAME=1`) while the landing page has a `[[DATA HOLDER ...]]` / `[[DATA LOCATION ...]]` placeholder (the holder's contact address is still to be supplied, spec 15.28), and it refuses the game's age question without the Privacy text and the reverse. The landing page and the game share one browser key, localStorage `equilibrium.signup_token`. Deploying is a human step.

The verifier prints two escalation lines per level and a summary table at the end (spec 15.12). In `demand per round`, a FLAT tag on a round is a warning. In `static play`, a result of 3 stars fails the level unless it sets `"allow_static": true` (level 1 only). A re-planned count of 0 means the stored solution never changes its arrangement.

There is no linter and no build step. A script error shows up as a failed test, because the runner fails any test during which the engine logs an error.

## Godot MCP

Three addons are enabled in `project.godot`. Do not edit any of them.

- `addons/godot_ai_bridge/` — the bridge for the `godot-mcp` server that this setup uses (tools named `godot_*`: scene, script, editor and `godot_runtime_*` tools). It listens on `127.0.0.1:6550` and only works while the Godot editor is open on this project. Check with `godot_connection_status` before relying on editor or runtime tools; the file-based tools and the headless commands above work without the editor.
- `addons/godot_mcp/` (v0.5.0) — client for a different MCP server. It does not talk to the server above.
- `addons/godot-aria/` — ARIA / screen-reader layer for the web export. It is inactive on desktop. On the web it mirrors every Button, Range and Label as a hidden HTML element, as an extra child node, so code must not assume those controls have only its own children. `src/ui/aria_support.gd` (created by Main on web builds only) copies `accessibility_name` / `accessibility_description` onto those elements, and `sr_announcer.gd` uses the addon's live region. The game must run with the autoload missing.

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

`Main` (`src/main/main.gd`) owns the active screen. Screens never reference each other; they call `GameEvents.go_to(screen, params)`, and Main instantiates the scene and calls its optional `setup(params)` **before** it enters the tree. Screen ids and their params are listed at the top of `main.gd`: `&"splash"`, `&"title"`, `&"level_select"`, `&"game"`, `&"level_complete"`, `&"settings"`. The second half of `main.gd` is the shared static look of the menu screens, used as `const Shell := preload("res://src/main/main.gd")`.

**Creator splash.** The first screen is `Main.start_screen()`: the creator's note (`src/menus/creator_splash.gd`: "Best with headphones", a black-and-white scan-line drawing made in code by `src/ui/blanket_illustration.gd`, one press continues, no timer, no sound on entry: it holds the music back with `AudioManager.set_music_hold(true)` and releases it on Continue and in `_exit_tree()`) when Main is the tree's `current_scene` (the game was launched, or `change_scene_to_file()` to `main.tscn`) and `Main.show_splash` is true; otherwise the title. A test or tool that instantiates `main.tscn` and adds it to the tree itself is not the current scene, so it still starts on the title and needs no change. Nothing navigates to `&"splash"` later, so it is shown once per launch. The drawing uses two tokens only (`text.primary`, `surface.panel`). It is thin horizontal lines only: `shapes()` is a mask of toned shapes that is never drawn, `scan_rows(count)` cuts it into rows of segments (thickness and row density from the tone; end jitter, drifting rows and stray lines from a fixed hash, never a random number or the time), and `_draw()` draws them on the screen's pixel grid. The picture is static; its one motion is a slow breath of the screen glow, off under reduced motion and in high contrast. Its description (`DESCRIPTION`) is on the control and in the splash's announcement. The splash's last line is the content note "This game gently touches on grief and guilt." (spec 15.27 A.11): it stays in the announcement; its English wording is fixed by spec A.11 and it is translated in the catalogs like every other splash line.

`GameEvents` (autoload) is the global signal bus between board, HUD, audio and accessibility. It also owns the keyboard part of the InputMap (see "Keyboard and key bindings"), so the game actions are not in `project.godot`.

Other autoloads: `SettingsManager`, `SaveManager`, `LevelManager`, `AudioManager`, `AudioInit`. Scripts look the singletons up in the tree instead of using their global names, so they still compile where autoloads are not registered (the `--script` test runs).

### Keyboard and key bindings

The player can rebind keys (spec 15.9). Three places, one direction of flow:

- `src/systems/key_bindings.gd` (`KeyBindings`, pure `RefCounted`) holds the rules: the action list with names and default keys (`ACTIONS`), fixed keys that can never be removed (arrows, Enter, Space, Escape), reserved keys, conflict refusal, reset, key names for hints, plain-data load/save. An action id is its InputMap action name.
- `SettingsManager.key_bindings` is the live instance. It is stored in `user://settings.cfg`, section `controls` (only actions that differ from their defaults), and read back defensively.
- `GameEvents.register_input_actions()` copies it into the InputMap at startup and after every change. W A S D are extra keys on the built-in `ui_up/down/left/right`, which is why they move wherever the arrows move. While a `LineEdit`/`TextEdit` has focus, only the fixed keys stay in the InputMap.

Never write a key name into a string. Ask for it: `KeyBindings.label(&"rotate_operator")` gives `"R"`, `KeyBindings.keys_text(&"remove_operator")` gives `"X, Delete or Backspace"`, both `""` when the action has no key; level `intro`/`hint` texts use `{key:rotate_operator}` / `{keys:remove_operator}` tokens (an unknown token is a `LevelData` warning). Code tests InputMap actions, never keycodes. The rebinding UI is the Controls section of `src/ui/accessibility_settings.gd`.

**Show a key on screen as a keycap.** `src/ui/keycap.gd` (`Keycap`) draws a key name as a small raised key: JetBrains Mono Bold (bundled, so it is the same on the web; no `SystemFont`) with a little letter spacing, in a small chamfered `ChamferStyleBox` with an outline and a raised bottom edge. It follows font scale and high contrast, and it updates itself when a binding changes. Every new button or text that names a key uses it:
- A button: make it with `Keycap.make_button(...)` (the same arguments as `ThemePalette.make_button`). Keep `text` as the plain label and call `Keycap.set_button_key(button, KeyBindings.label(action))` whenever its key can change. Put the key into `accessibility_description` as text ("Shortcut: R."), so screen readers read words, not the picture.
- A tooltip with keys: call `Keycap.set_tooltip(control, plain_text, "... {keys:ACTION}")`. While key hints are hidden (a touch phone, spec 15.23) Keycap shows `plain_text` exactly as given, so when `plain_text` has a "Shortcut: ..." sentence, leave it out while `Keycap.hints_shown()` is false (as `hud.gd`, `operator_tray.gd`, `rewind_control.gd` and `tutorial_player.gd` do).
- Something that draws a cap itself (`Keycap.draw_cap()`, which returns whether it drew) or puts keys in a status line asks `Keycap.hints_shown()` for the written form; the spoken form keeps the keys (`HUD.set_status(text, is_error, spoken)`).
- Text with keys: use `Keycap.make_rich_label()` + `Keycap.fill_rich_text(label, "Press {key:ACTION}")`; `{cap:Name}` draws a key that is not an action. `Keycap.plain_text()` gives the same text for screen readers.
- Custom drawing: use `Keycap.cap_size()` + `Keycap.draw_cap()`.

The HUD, the operator tray, tutorial captions and buttons, and the Controls list already use it.

Tests that change bindings or settings first point `SettingsManager.settings_path` at a scratch file and call `load_from_disk()` (as the smoke tests do), so the player's `settings.cfg` is never written.

### Levels

Levels are JSON at `src/levels/data/world_W/level_NN.json`: 5 worlds of 5 levels, numbered 1-25 across worlds. The format is documented in the header of `src/levels/level_data.gd`. `LevelData.load_from_file()` always returns an object; check `is_valid()` before using it. Every level stores a `"solution"`, which the verifier plays. Keys starting with `_` are comments.

Most levels also have a `"tutorial"` (spec 15.10): a few short animated steps shown instead of the `intro` panel at level start (not on restart or resume; the Hint panel reopens it). Each step's `demo` is a miniature level resolved by the real `GameSession` (`src/systems/tutorial_demo.gd`) and replayed by `src/ui/tutorial_player.gd`; `intro` stays the full sentence that screen readers hear. Captions use `[KIND:words]`, `{key:ACTION}` and `|`; `tests/unit/test_tutorial.gd` fails a caption that names something its demo does not show, and the verifier fails a demo that does not play. The step progress (`src/ui/step_progress.gd`) sits centred under the picture: one pip per step, plus "Step 2 of 5". The pips can be clicked or reached with Tab.

### Other things to know

- **No audio files.** Every sound is synthesised in `src/systems/audio_synth.gd` and rendered in small blocks over several frames, because the web export has one thread. On iPhones the sound plays on silent too (spec 15.24): the Web preset's `html/head_include` sets `navigator.audioSession.type = "playback"` (guarded, in try/catch), and `tests/unit/test_web_preset.gd` keeps it there.
- **Chaos atmosphere** (spec 15.13). `src/systems/entropy_mood.gd` (pure) maps chaos + the level's limits to one mood position p from -1 (order) through 0 (band middle) to 1 (chaos), and p to every look and sound value. The board's first child `src/ui/entropy_backdrop.gd` (one shader, hidden without entropy) shows the predicted chaos while planning and the replayed chaos during the replay; the HUD gauge (`balance_hints`) adds the prediction diamond, the "more order / more chaos" arrow and the announcements. `AudioManager` owns the `Reverb` bus (Master <- Reverb <- SFX / Music <- MusicC, MusicF) and crossfades the C major and F major music layers on the schedule of `src/systems/music_key_cycle.gd`; the collect pluck and chords follow `get_music_key()`. A new music layer with a key goes in `AudioSynth.MUSIC_LAYER_KEYS` and needs a partner of the same length in the other key.
- **Waves and time** (spec 15.14). Time is UI state only; the simulation never sees it. `src/systems/wave_clock.gd` (pure) holds the rules: per-wave planning and replay times, the auto-pulse countdown, the player's "Auto-pulse timer" setting (`SettingsManager.auto_pulse_timer`: standard / long x2 / very_long x4 / off), and the result-screen rows. The board's child `WavePacer` (`src/main/wave_pacer.gd`) drives it each frame, stops it while anything holds the game (pause, Settings, tutorial, hint, dialog, the HUD language popup, debug console), fires the auto-pulse through `start_pulse()` once, and feeds the HUD's `src/ui/wave_indicator.gd` (the one wave / turn readout: "NEXT WAVE 4 of 5" + pips, the heading of the per-source `wave_preview.gd` list under it; there is no turn label) and `src/ui/pulse_timer.gd` (stopwatch, or the countdown ring / reduced-motion bar; one line of the same height either way, so a timed level fits the HUD). Levels 21-25 (World 5) set `"auto_pulse"` (spec 15.12): 180, 165, 150, 135 and 120 s per wave at the Standard setting; level 20 and earlier have none, and `test_level_progression_format.gd` checks that schedule. Times go to the result screen in the `timing` param and survive Settings in the resume state. Tests drive time with `WavePacer.step(delta)` after `set_process(false)`, never with real waits.
- **Debug tools** (spec 10) load only in debug builds: an overlay and a console whose commands live in `src/debug/debug_commands.gd` (pure parsing and execution, unit-tested).
- The board builds its node tree in code. `game_board.tscn` is nearly empty; node names follow spec 11.1.
- **One style** (spec 15.15 / 15.16, `docs/superpowers/specs/2026-11-17-visual-style-design.md`, the "Synth Console" look). `src/ui/ui_style.gd` (`UiStyle`) holds every colour token (`TOKENS_NORMAL`, `TOKENS_HIGH_CONTRAST`, `COLOR_BLIND_OVERRIDES`), the fonts, the type scale, spacing, chamfer cuts, motion values and the Theme that Main applies to the window. `src/ui/theme_palette.gd` (board and HUD) and the menus' `Shell.color()` read their colours from it, so high contrast and the colour-blind modes change every screen alike. A new colour role is a new token in `UiStyle` (and a `CONTRAST_PAIRS` entry if it is text or an edge), not a literal in a screen. Rules the unit test (`tests/unit/test_ui_style.gd`) enforces:
  - Every `CONTRAST_PAIRS` entry passes in both contrast modes and every colour-blind mode (4.5:1 text, 3:1 edges, focus rings and graphics). Control outlines (tabs, cards, setting rows, insets) use `line.control`, never `line.subtle`.
  - Each `CHROME_ACCENTS` token (accent, signal, pulse, good, warn, star, stage fill, stage chaos) stays at least ΔE 20 (CIE76, Machado simulation) from every operator and particle colour in every vision mode, and a saturated one at least 30° of hue away. `COLOR_BLIND_OVERRIDES` may change only those tokens. The accent and the focus ring differ by at least `ACCENT_FOCUS_MIN_RATIO`.
  - Fonts: Space Grotesk (text) and JetBrains Mono (numbers, keycaps), variable TTFs under `assets/fonts/` with their OFL texts. `UiStyle.font(weight)` / `mono_font(weight)` return cached `FontVariation`s whose `variation_opentype` is keyed by the integer `wght` tag (`UiStyle.weight_tag()`); a String key is silently ignored by Godot.
  - Sizes: `UiStyle.px(base)` scales a size or gap with the font scale (floor 8), `text_px(base)` / `ThemePalette.font_size(base)` a text size (floor 12, `MIN_TEXT_PX`).
  - Motion: glow (`glow_color()`) and the scanlines are subtle, never flash, and are off under reduced motion; glow is off in high contrast too.
  - Boxes: `src/ui/chamfer_stylebox.gd` (`ChamferStyleBox`) draws every chamfered box (cut corners, optional glow, raised bottom edge); make them with `UiStyle.box()`, `button_box()`, `panel_box()`, `focus_box()`.
  - Dark Stage, Phase 1: the board (style doc section 9, `docs/superpowers/specs/2026-11-20-game-look-design.md`). The board alone has the new look; the HUD and the menus keep Synth Console until Phases 2 and 3. Its tokens: `board.bg`, `board.grid`, `surface.glass`, `glass.highlight`, `light.solus`, `stage.fill`, `stage.chaos`, `stage.muted`. Operators are glass pills whose aura lights only when they act; cells are glass; Emitters breathe; Observers keep a ring and a fill; particles carry a light core. No light rises from 0 to full or falls from full to 0 in less than `UiStyle.LIGHT_EASE_MIN` (0.5 s): the timing rules are the pure `src/ui/stage_light.gd` (`StageLight`; a pill rises over 0.5 s and falls over 0.8 s). Light is additive quads with the 128 px textures of `src/ui/light_textures.gd` (`LightTextures`, made on the CPU, cached): no per-pixel shader loop, no SubViewport, no screen texture. `src/ui/board_reflection.gd` (`BoardReflection`) mirrors the bottom row under the board when there is room (never upright; not at 1280x720 on the current levels). Board effects use no red and no shake, ease in, and wait rather than being dropped over a dozen. Glow, auras, halos, trails and the reflection are off in high contrast and under reduced motion; a lit pill's fill and the Observer fill stay. The stage backdrop is always shown (`EntropyBackdrop.stage_shown()`; `is_active()` means the entropy patterns).
  - Compact layout (spec 15.16, style doc 7.1): Main sets `content_scale_size` to `UiStyle.content_base_size(window)`, so windows from 960x540 up to 1280x720 are laid out at their own size. A sideways window taller than 16:9 (`UiStyle.is_tall_landscape()`: height >= 0.6 x width, 4:3 tablets) keeps its real shape, scaled to a width of 960-1280 (1366x1024 -> 1280x960; amendment 2026-11-22): the grid is centred left of the rail with `GameBoard.LOST_MARK_REACH` (0.45) cells free on every side (`board_cell_for()`, `max_cell_for()`), and the rail is as tall as its parts, centred (`Hud._fit_tall_rail()`, TALL RAIL in `hud.gd`). 1280x720, 960x540, 16:9 and landscape phones are unchanged. Screens ask `UiStyle.is_compact(view)` and take gaps from `UiStyle.compact_or()` / the `COMPACT_*` constants; HUD widgets have a `compact` property that `HUD._apply_compact()` sets. Keep 44 px targets and 12 px text there too, and check new HUD or menu parts at 960x540 (the smoke tests above do).
  - Tabs: the settings screen (`src/ui/accessibility_settings.gd`, one tab per category, the last tab remembered for the session) and the result screen (`src/menus/level_complete.gd`, Summary / What went wrong) use a row of tab buttons styled by `UiStyle.style_led_tab()`: an LED on the selected tab, so selection is never colour alone. Left/Right move along the bar, Down or Tab enter the page, Ctrl+Tab / Ctrl+Shift+Tab switch tabs from anywhere except on the web (the browser keeps them). Both screens fit 1280x720 without a page scroll: each tab page scrolls on its own, and a full-width footer (the result buttons, main action centred; the settings status and key hint) stays on screen.
- **Portrait layout** (spec 15.25, style doc 7.2). Upright windows (height >= 1.15 x width; back to landscape at width >= height; in between the form is kept) are laid out at their own width in points, 360-600 at scale 1 (`UiStyle.content_base_size(window, scale, portrait)`); an upright tablet wider than 600 at its real width with the scale capped at `UiStyle.PORTRAIT_TABLET_SCALE` (1.15; 768x1024 -> 668x890; amendment 2026-11-22, "board first"): there the panel puts the tray and the edit row on one line (`TrayLine`, TABLET PANEL in `hud.gd`; it follows the locale, mirrored in Hebrew), the rewind buttons may move to the last row, Pulse is at most `Hud.TABLET_PULSE_MAX` (220 points) wide, and the grid grows with the width and keeps 0.45 cell free beside it. Phones (600 and narrower) are unchanged. Main owns the form: `_fit_window()` asks `UiStyle.is_portrait(points, UiStyle.portrait_form())` and publishes it with `UiStyle.set_portrait_form()`; screens ask `UiStyle.portrait_form()` when they build (a test that sets it puts it back to false; the rotation smoke sets the window size instead). `is_compact()` is true upright, so compact rules apply too. Landscape code paths must not change: guard every portrait value with `portrait_form()`. Rules for every change:
  - **A flip reopens the screen** (`Main._reload_for_layout()`: the screen's `reload_params()`, as for a language change, then its `focus_default()`, deferred). A size change within one form only re-fits. A screen with state gives `reload_params()`, and every screen gives `focus_default()`; the board focuses its cursor cell or the open tutorial's Next itself. The board's resume state carries `"tutorial_step"`.
  - **A flip waits** while `GameBoard.layout_flip_blocked()` (a replay, the end banner, a pointer press, hold or drag, a rewind key or a rewind hold); Main retries each frame (`_flip_pending`) and keeps re-fitting the old form's base meanwhile. Something that moves a control between parents on a re-fit must not cancel a press on it: the HUD leaves `RewindControl` where it is while `press_down()` and places it again on `press_released`.
  - **Board screen:** `HUD/InfoStrip`, the board between them (`Hud.board_area()`, `board_area_changed`), `HUD/ControlPanel` with Pulse bottom right; `PageScroll` only at font scale > 1.0; `EntropyGauge.thin`; the tutorial takes `top_margin` / `bottom_margin`. `Hud.reserved_width_for()` is 0 upright.
  - **The info strip shows all of itself** (spec 15.25, amendment 2026-11-21; `hud.gd` PORTRAIT): the board gives way down to `Hud.portrait_floor()` (44 px on levels 1-12, 28 px after, 24 = `PORTRAIT_MIN_CELL` on phones under 375x640), the board's margins first; only then the strip's last lines scroll (`Hud.strip_scrolls()`, the fallback; `shots.gd` allows `InfoStrip` to scroll only then). The pure rules are `Hud.strip_plan()`, `strip_cut()`, `flow_lines()` (`tests/unit/test_hud_strip.gd`); the HUD smoke's strip pass checks where the fallback is used against `STRIP_FALLBACKS` (update it, `hud.gd` PORTRAIT and the spec together) and that each one was needed (`Hud.strip_fit()`). The status line's second line never costs a whole strip a line (`Hud.status_second_line()`; a scrolling strip gives one to the touch help line). Arrow keys in the strip move by visual line (`_link_strip()`). Order: TitleRow (level line over the wave readout, the language button beside them), then the `StripFlow` (an HFlowContainer): wave list, score, gauge, combos, Observers' rows; each part reports its one-line width with `strip_size()` and its sizes only grow during a level. A new strip part goes in `_strip_parts_all()` with a `strip_size()`. Look (Dark Stage Phase 2, first slice): `UiStyle.calm_box()` behind it (a `CalmShadeBox`, `src/ui/calm_shade_box.gd`: never bordered, its soft edge within the padding, flat `calm.shade` in high contrast; the strip clips only while cut), the language button a black-glass pill (`FlagButton.glass`, `UiStyle.pill_box()`, `src/ui/glass_pill_box.gd`), pips, star marks and LEDs in `light.solus`; read-only parts draw their ring only for keyboard focus (`has_focus(true)`), and a tap never scrolls the strip.
  - **Wrapped rows** move by visual line: link them with `Main.link_lines(lines)` (Up / Down to the nearest control of the line above / below, Left / Right along the line, mirrored in right to left).
  - Dialogs and popups are at most `view.x - 32` wide; targets 44 px and text 12 px hold upright too (they are CSS px there). Check a new screen or HUD part at 390x664 and 360x560 (`screens/shots.gd -- --size`, also `--touch` and `--lang he`) and add a portrait pass to its smoke test.
- **Rewind and stamina** (spec 15.19). While planning a wave the player can go back one wave (tap: ANY release of the button or key before the hold completes; costs 1 stamina) or to wave 1 (hold 0.7 s, or the "To wave 1" button, which needs no hold; costs 2, and 1 while wave 2 is planned, where it is the same as a tap). The rules are the pure `src/systems/rewind_stamina.gd`: 0-3, and +1 only for a wave further than any wave of that level reached before in this launch. The "furthest wave" mark is kept per level for the whole launch (a Dictionary, level number -> furthest wave; `begin_attempt()` on a load or a restart does not reset it), so stamina cannot be farmed: not by rewinding and replaying, not by restarting, not by hopping between levels. The one live instance is `LevelManager.rewind_stamina` (never saved; the stamina itself is not per level; do not add an autoload for it). Always pass the wave index to `cost()` / `spend()` / `refusal_text()`. The simulation knows nothing of it: `GameBoard.rewind()` builds a NEW `GameSession`, resolves the recorded layouts (`_history`) up to the wave without animation and swaps it in, so anything that keeps a session must read `GameEvents.current_session` again on `GameEvents.wave_rewound`. New per-wave UI state must be restored there too (`_rewind_marks` holds the hint state; `WavePacer.rewound()` restarts the wave's time). The buttons are `src/ui/rewind_control.gd` (the HUD places them where they cost no height: left of Pulse, or in the compact button row). Its press rules are easy to break: the tap of a pointer press comes from the button's `pressed` (a release inside), never from `button_up`; the hold counts only while the press is inside the button; focus leaving the button, the window or application losing focus, and a rewind key that is no longer pressed all cancel; a disabled button that is clicked emits `refused` so the board says why (touch has no tooltip). The look is `src/ui/rewind_effect.gd` (thin lines for 0.5 s, nothing under reduced motion or high contrast); a perfect turn's flood still on the grid fades out over 0.2 s (`CrystalField.fade_out()`), it is never cut in one frame. The key is `KeyBindings.REWIND` (default B). Tests drive the hold and the effects with their `step(delta)`; a test that holds the rewind key must also set the action's state (`Input.action_press(KeyBindings.REWIND)`), and a test that depends on what a wave earns starts with a new `RewindStamina` on `LevelManager`.
- **"What went wrong"** (spec 15.11): `GameSession` keeps a compact record of each turn (`get_attempt_record()`), and the pure `src/systems/attempt_analysis.gd` turns it into ranked mistakes for the result screen. It plays the stored solution only for numbers and never puts the solution's cells, placements or directions in its output. On the result screen each mistake (and the "Pattern you missed" block) is a card that is closed by default: its advice ("Try: ...") is its back face, shown only after a click, a tap or Confirm on the focused card (`level_complete.gd`, CARDS, THE FLIP and KEY HINTS in its header). The card flips: its vertical scale goes 1 -> edge -> 1 over 2 x `MOTION_FAST` and the face changes at the edge (at once under reduced motion). The back face is `UiStyle.panel_box(&"row_back")`: another shape, not another colour. Two things are easy to break. A container sets a child's scale back to 1 on every sort, so the screen gives the scale again on `sort_children` and `resized` (`_apply_flip()`). `is_card_open()` is what was asked for, `card_face_open()` is the face on screen; a second press mid-flip turns the card back from where it is. The face changes exactly edge-on at any frame rate (the frame that passes the middle is drawn at the middle). A turning card keeps its whole place for the pointer (`CardPanel._has_point()`), changes its height only edge-on and when the turn ends, and a page scrolled to its end glides, never jumps, when a card on it gets shorter (`_step_settle()`). Tests drive it with `screen.set_process(false)` + `screen.step(delta)`, or call `finish_flips()`. The keyboard-only decoration of that screen (the Confirm keycap in each cue, the Ctrl+Tab hint, the focus rings) fades out when the mouse really moves or the screen is touched, and returns at once with a key, which still does its job. The rule is the pure `src/ui/input_mode.gd` (`InputMode`: mode from input events, no autoload, one instance per screen with the screen's own clock; mouse travel counts inside a sliding half second; a gamepad axis counts once per push; after a key, and while one is held, the keyboard keeps the mode for `KEY_HOLD_SEC`, so a held key with a moving mouse cannot make the hints blink). Main feeds one more instance, `InputMode.shared()`, with every input event, and the result screen opens in its mode (no key hints for a mouse player on entry); only the result screen shows or hides anything with it so far. A test that wants a screen to open in keyboard mode calls `InputMode.shared().reset()` before it navigates, and steps the screen past `KEY_HOLD_SEC` between a key and the pointer input that should switch. Only alpha and colours change: the focus owner, the layout and every screen-reader text stay as they are. `Keycap.fill_rich_text()` takes a `cap_modulate` for this.
- **Play data** (spec 15.21; opt-in, web only). `SettingsManager.share_play_data` is `off` (default) / `counts` ("Level counts only") / `anonymous` ("Results only") / `detailed` (`PlayReport.DETAIL_LEVELS`, in that order), with `play_data_asked` and a random `tester_id` (`get_tester_id()` makes it lazily; Reset progress and "Delete my play data" renew it), in `settings.cfg` section `play_data`. On the web the title asks once (`src/ui/play_data_consent.gd`: three equal buttons from least to most data (Level counts only / Results only / Detailed; Off is only in Settings), focus on Level counts only, Escape = Level counts only, the title menu disabled meanwhile; `title_screen.show_consent()`; since 15.28 the same card also asks the age question (No first, focus and Escape on No) and the new Detailed terms (Keep what I share now first, focus and Escape on it), see below); Settings, Progress has the "Share play data" row and "Delete my play data" (asks first, like Reset progress). `src/systems/play_report.gd` (pure) turns the board's `level_finished` summary (which carries `timing`, `rewinds_used`, `attempt_no` from `SaveManager.note_attempt()`, and `attempt_record`) into one attempt and batch envelope of the server contract; per-wave `turns` only when detailed. `src/systems/play_telemetry.gd` is the sender, a child of Main named "PlayTelemetry" (group `telemetry`, not an autoload): a queue of at most 50 in `user://telemetry_queue.json`, batches of 20 to `POST /api/events/attempt` on the page's own origin through `fetch` + `JavaScriptBridge.create_callback`, the sign-up link (`localStorage["equilibrium.signup_token"]` -> `POST /api/testers/link`, only at Detailed; never at Results only, and not again after a delete until Detailed is picked again) and `DELETE /api/testers/<id>` for every tester id it ever sent (kept in the queue file, so ids from before a Reset progress stay deletable). The build sent with each batch is `application/config/version` in project.godot: raise it for each test build. At every level but `off`, `send_count()` sends one anonymous body `{level, outcome, stars, first_win, build}` as a keepalive `POST /api/events/count`; it is never queued or retried, carries no id, so Delete my play data cannot reach it, and no attempt is queued or linked at `counts` (going down to it empties the queue and unlinks). Off the web it does nothing. Every page call goes through its inner class `Platform`; tests swap in a recorder (`use_platform()`) and force web behaviour with the static `PlayTelemetry.web_override = 1` (put it back to -1), so no test sends anything. A new field goes in `PlayReport` and in the server's schema together. Every text of the question and the Settings rows goes through `I18n` (see Languages); a change to what is sent changes the English text and all six catalogs in the same commit, and a translation says exactly what the English says about the data. Spec 15.28 extends it. `SettingsManager.play_data_terms` is the version of the Detailed text the player agreed to (`PlayReport.TERMS_VERSION` = 2; a stored `detailed` with no key reads as 1), `play_data_terms_seen` makes "Keep what I share now" final, and `play_data_age_ok` (unknown / no / yes, never sent) is the answer to "Are you 16 or older?". Only two places store terms 2: the title's cards (`PlayDataConsent`, modes choices / age / terms; `mode_to_ask()`) and Settings, Progress; never add a third. Results only and Detailed need a "Yes" (`set_share_play_data()` refuses them otherwise); while sharing is at either and the answer is not "Yes", the sender queues, sends and links nothing under a number (also at launch), and a "No" moves sharing to `counts` and runs the `delete_my_data()` path. A DELETE the server does not confirm (2xx or 404) stays owed in the queue file (`delete_pending`) and `retry_deletes()` sends it again at each launch and level start, whatever the sharing level; the title and Settings say when it failed. Only at `detailed` with terms 2 does an attempt carry the five new keys (`PlayReport.ACTION_KEYS`: `events`, `dropped`, `context`, `waves`, `first_win`); going down from Detailed strips them with `turns`. A level left for the menu after a player action is sent as `incomplete` through `GameEvents.level_left` (`record_left()`, Detailed under terms 2 only; no count, not counted in the save). An attempt with events whose body is over `PlayReport.SOLO_BODY_BYTES` (30,000) goes in a batch alone, a batch with events stays under `KEEPALIVE_MAX_BYTES` (60,000), and queued events live in `user://telemetry_events/<client id>.json`, not in the queue file. The server keeps play data under a number 3 months and publishes totals of Detailed play under terms 2 (`services/equilibrium-api/README.md`); `DELETE /api/signup` (leaving the test list) deletes the linked play data too.
- **Action recording** (spec 15.28). The pure `src/systems/action_log.gd` (`ActionLog`, read its header: the event table, the word lists, the limits) is the timed list of the board's actions in one visit to a level. Only the board feeds it, through one-line `_log_*` calls and the helper block at the end of `game_board.gd` (`_input()` there keeps the last input kind); `GameSession` and every rule of the game never see it. A new board action adds its event code to `ActionLog.KINDS` / `SHAPES`, to the server's `services/equilibrium-api/src/schemas.js` and to `src/measures.js` together (`test_action_log` compares the lists with the server's). A new refusal gets a `why` code (`ActionLog.WHYS`) where it is decided, never a text. New per-board state that must survive Settings, a language change or a flip goes through `get_resume_state()` (the log travels there as `"action_log"`, with `"action_log_agreed"`: a board resumed after the player agreed to Detailed, terms 2, "Yes" in Settings during the level starts a new log, so no action from before the yes is sent; a hint on screen is closed in the log before the board is given up). Tests read the log with `board.get_action_log()`. The debug console's `telemetry fill` times a full queue write.
- **Key hints on touch phones** (spec 15.23). `src/ui/key_hints.gd` (`KeyHints`, pure, `KeyHints.shared()`; no autoload) is the one source of truth: `visible()` is false only while the device is touch-only (web: matchMedia `(any-pointer: fine)` false and `(pointer: coarse)` true; native: `OS.has_feature("mobile")`) and no physical key or gamepad button has been pressed. Main sets the device in `_ready()` and feeds it from a node it keeps as the root's last child (`KeyHintsFeed`; Godot calls `_input()` in reverse tree order, so it sees a key before a screen's `_input()` can consume it, such as the tutorial's arrows or Ctrl+Tab); the first key emits `changed` once. Code asks `Keycap.hints_shown()`. While hidden, `Keycap` draws no caps (a button gets no icon but keeps the meta, `draw_cap()` draws nothing, `fill_rich_text()` keeps the words only, `make_tooltip()` gives the plain tooltip, which Keycap does not edit: a caller leaves its "Shortcut:" sentence out of `plain_text` itself), the operator tray draws no numbers (`OperatorTray.drawn_key()`), the board status is written in its key-free form (its accessible name keeps the keys), the title and settings key hint lines and the settings Controls tab are hidden (the title then ends its entry announcement with the hint; settings numbers its tabs among the shown ones, "tab 5 of 5", and a tab's tooltip is its name), the result screen opens at key hint strength 0, a selected operator's status reads "Tap again to turn, hold to remove, drag to move", a held operator shows a ring that fills over the 0.5 s hold (`GameBoard.hold_ring_progress()`, from 0.15 s; linear under reduced motion), and a tutorial step shows its `caption_touch` (key-free words with the same `|` parts; a warning when a caption names a key and has none; a catalog key). Screen-reader texts never change. On `changed` each button cap restores itself (a weak reference to its button) and those screens refresh. Tests force it with `KeyHints.touch_override = 1` + `shared().reset()` and put it back to -1.
- **Answers from the page.** On the web export `JavaScriptBridge.eval()` returns a JavaScript boolean as the int 1 or 0, never a bool, so read every true/false answer with `WebValue.truthy()` (`src/systems/web_value.gd`); a type test for bool on an eval() answer is always false on the web. `tests/unit/test_web_value.gd` fails a script that does it.
- **Vibration** (spec 15.18, "haptics"; gentle and optional). `src/systems/haptics_plan.gd` (pure) maps an event and the player's setting (`SettingsManager.haptics`: off / soft, the default / strong) to a pattern, or to nothing: a lost particle, an overload, a stasis and a level that was not won never vibrate, and the caps (weak 0.6, strong 0.6, 60 ms, 0.3 s) and the rate limit (one collect tick per 120 ms) live there. `src/systems/haptics.gd` is the driver, a child of Main named "Haptics" (group `haptics`, not an autoload): it listens to the `GameEvents` signals of the replay and calls `Input.vibrate_handheld` / `Input.start_joy_vibration`, or on the web `navigator.vibrate` and the gamepad `vibrationActuator` through `JavaScriptBridge`. Every platform call goes through its inner class `Platform`; a test replaces `platform` with a recorder (`tests/unit/test_haptics.gd`), so no test vibrates anything. A new vibration is a new event in the plan, never a direct `Input` call. The setting is the Vibration row of the Motion & time tab; reduced motion does not change it.
- "Retry and show my mistakes" sends the analysis `markers` to the board as `{"mistakes": [...]}`. The board draws them on the Overlay for the turn being planned, and the HUD toggle hides them. Everything in navigate params stays plain data: cells are `[x, y]` arrays.
- **Languages** (spec 15.22). `src/systems/i18n.gd` (`I18n`, pure; read its header) holds the seven languages (`LANGUAGES`: rm, nl, pl, uk, en, he, ru, the picker's order), loads `locale/<code>.json` (English text -> translation; `_` keys are comments; each starts `"_status": "draft ..."` until a native speaker checks it) and applies it (`I18n.apply()`, called by `SettingsManager.set_language()`). English text IS the key, and a missing translation stays English. Rules for every change:
  - Every text the player reads or hears (labels, buttons, tooltips, `accessibility_name` / `accessibility_description`, announcements, status lines, drawn text) goes through `I18n.t("...")`, `I18n.tn("%d star", "%d stars", n) % n` (ru/pl/uk have 3 plural forms, the catalog value is a list) or, for a level file's text, `I18n.t_data()`. A control whose `text` equals a key is translated by the engine (its `text` stays English), but `accessibility_*` is not: wrap it. The debug tools stay English.
  - The argument must be a form `tests/i18n_catalog.gd` can resolve: a string literal, or a `const` of the same script / a preloaded alias (`I18n.t(NAME[i])`, `I18n.t(Alias.NAME[i])`; every string value in the const becomes a key). A variable or a call is "unresolved" and fails `test_i18n`.
  - Translate the template, then fill it: `I18n.t("Wave %d of %d") % [n, total]`, never `I18n.t(filled)`; the same before `KeyBindings.active().expand()` / `Keycap.fill_rich_text()` of `{key:ACTION}` tokens. One key per whole sentence, never fragments glued together; lists through `I18n.join_list()` (its "%s and %s" / "%s or %s" templates), numbers through `I18n.group_digits()`. A key with no words ("%s, %s") fails `test_i18n`: give each use its own key with a note in brackets, `I18n.t_noted("%s, %s (list of reasons)")` (falls back to the English without the note). A translation must not itself be another key (the engine translates `text` once more); `test_i18n` checks it. `%` fills slots in English order (no reordering yet), so do not write a template whose slot order only works in English when one sentence per case would do.
  - Proper names stay: Kin, Tide, Echo, Prism, Basis, Overlord, Equilibrium, the particle names (Amplitude, Frequency, Resonance, Decay), the piece names (Emitter, Observer, Barrier, with their plurals), the title (`Names`), and key legends printed on keys (`KeyBindings.KEY_NAMES`: Enter, Tab, F5); described keys (`KEY_WORDS`: Up arrow, Space) are translated. Tokens, placeholders and BBCode must survive a translation; the catalog test fails one that does not.
  - A new or changed key: run `i18n_extract.gd -- --todo CODE` for each of nl, he, ru, pl, uk, rm, translate `locale/_todo_CODE.json` and merge it into `locale/CODE.json` (then `--prune` for keys that went away). `test_i18n` fails a catalog that misses a key, so add it to every catalog in the same change. Then run `i18n_pseudo.gd` (and `-- --rtl`, `-- --size 960x540`): exit 0, no English outside ‹ ›.
  - Right to left: the root follows the locale, so Hebrew mirrors containers. Pin `layout_direction = LAYOUT_DIRECTION_LTR` on anything whose order is meaning (the board and the HUD/board split, the tutorial stage, the operator tray and the title's operator tiles, the title's language bar); give text panels inside a pinned parent `LAYOUT_DIRECTION_APPLICATION_LOCALE` (HUD column, banner, flash, dialogs). Check new screens with `screens/shots.gd -- --lang he`.
  - Arrow keys in a mirrored row: Godot does not swap explicit `focus_neighbor_left/right` under right to left. Link rows with `Main.link_row()` (it swaps them when the row `is_layout_rtl()`), or swap them yourself, so Right always moves to the control drawn on the right.
  - A language change reopens the current screen with its params (`Main._reload_for_language()`); a screen with state gives `reload_params()` (the board: its resume state, with the mistake markers' attempt record so their notes are written again; once the level has ended it returns `{"screen": &"level_complete", "params": ...}` and Main opens the result screen instead) and `focus_language_picker()`. A new picker place needs both. The HUD's open language popup holds the wave time (`WavePacer.HOLD_LANGUAGE`).
  - Fonts: Cyrillic and Hebrew come from the Noto fallbacks in `UiStyle.FONT_FALLBACK_PATHS`, with Space Grotesk's vertical metrics; a new font file must get the same metrics or every line grows.
  - Tests stay English: the editor binary never follows the system language, assertions compare English `text`, and a test that switches language (or overrides a catalog with `I18n.override_catalog()`) puts English back and calls `I18n.clear_cache()`. The web preset's include filter exports `locale/*.json` and excludes `locale/_*`; a new data folder needs the same.

## Conventions

- Scripts refer to each other with `const Name := preload("res://...")`. There are **no `class_name` declarations**; follow this. Cyclic preloads are the reason `operator_factory.gd` is separate from `operator_base.gd`.
- Static typing everywhere, including loop variables (`for file: String in files`).
- Each script opens with a `##` doc comment covering its usage and contract. Read it before changing the file, and keep it up to date.
- Unit tests are `tests/unit/test_*.gd` extending `res://tests/test_base.gd`. Every `test_` method runs on a fresh instance. A test fails if it makes no assertion or if the engine logs an error; set `expected_errors` when an error is intended.
- Line endings LF, charset UTF-8. `.godot/` and `android/` are git-ignored. Commit the `.uid` files that Godot generates next to scripts.
