# Portrait Layout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Held upright, every screen of Equilibrium is laid out at the phone's own width (1 logical px = 1 CSS px), the board screen stacks info strip / board / control panel, and turning the phone reopens the current screen without losing the game.

**Architecture:** Main tracks one layout form (portrait or landscape) with hysteresis and publishes it through a static flag on `UiStyle`; `content_base_size()` gets a portrait branch. A flip of the form reopens the current screen through the same `reload_params()` path a language change uses, after any replay, end banner or pointer press is over. Each screen and the HUD build their portrait tree when `UiStyle.portrait_form()` is true; landscape code paths stay unchanged.

**Tech Stack:** Godot 4.6, GDScript (static typing, `const X := preload()`, no `class_name`), headless test scripts.

**Spec:** `docs/superpowers/specs/2026-11-19-portrait-layout-design.md` (approved). Project rules: `CLAUDE.md` at the repo root.

## Global Constraints

- Landscape is unchanged: every existing test passes unchanged at 1280x720 and 960x540, and no landscape layout value changes.
- Portrait enters when window height ≥ 1.15 × width; returns to landscape when width ≥ height; in between the current form is kept.
- Portrait base: width in points 360..600 → the window itself at scale 1; narrower than 360 or shorter than 560 → scaled down uniformly so the logical size is at least 360x560; wider than 600 → scaled up from a 600-wide base.
- `UiStyle.is_compact(view)` is true in portrait.
- A form flip reopens the screen; a size change within one form only re-fits. A flip waits while the board replays, shows its end banner, or a pointer press is down.
- Kept across a flip: board resume state (+ open tutorial and its step), result tab, Settings tab, the play data question until answered. Closed: confirmations, hint panel, HUD language popup, flipped cards. Focus goes to the screen's default control.
- PWA `progressive_web_app/orientation` becomes "any".
- Board, portrait: info strip on top, board, control panel at the bottom (status line, tray, edit row with rewind, buttons, Pulse bottom right; bottom left in right to left). Board pinned left to right; the vertical split is never mirrored.
- Give-way order: (1) info strip shrinks to two lines (level, wave) and scrolls inside; (2) board narrows, cell = `floor(min(w/cols, h/rows))`, portrait floor 24 px; (3) only at font scale > 1.0, the whole board screen scrolls as one page. Pulse and the tray are never inside a region that scrolls on its own.
- At font scale 1.0: no page scroll at 360x560 and up; cells ≥ 44 px on levels 1-12 and ≥ 28 px on all levels at 390x664.
- Targets ≥ 44 px, text ≥ 12 px (logical, = CSS px upright). Dialogs and popups at most `view.x - 32` wide.
- Gauge (levels 7+) in portrait: one thin bar with the prediction diamond and the order/chaos arrow; same announcements.
- Every wrapped row: Up/Down to the visual line above/below, Left/Right along the line, mirrored in right to left.
- New player-facing text goes through `I18n` into all five catalogs; screen-reader texts never change with the form.
- Test sizes: 390x664, 360x560, 430x740, 768x1024 (tablet, scaled from 600).
- Never edit `addons/`. Commit `.uid` files. Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. Safari's toolbar sliding (390x664 ↔ 390x750 window) mid-wave must never reload the screen or move focus — pinned in Task 1 (`test_ui_style` hysteresis) and Task 8 (rotation test "height change alone").
2. A rotation while a finger holds an operator or the rewind button must not remove, rewind or drop the press half-way; the flip happens after release — Task 1 (`layout_flip_blocked()`), test in Task 8.
3. Hebrew upright: Pulse bottom left, board still left to right, tray order unchanged, Up/Down by line in mirrored wrapped rows — Task 2 smoke pass with `--lang he`, Tasks 5-7 keyboard walks in right to left.
4. Font scale 2.0 at 360x560 on level 25: board at ≥ 24 px, Pulse and tray reachable (page scroll allowed only here), no clipped text — Task 2 `_test_portrait_large_font`.
5. A keyboard player in a narrow desktop window: Tab order strip → board → control panel, and after a flip the focus lands on the default control, never nowhere — Task 2 (focus order) and Task 8 (focus after reload).

---

### Task 1: Layout form, portrait base size, reload on flip

**Files:**
- Modify: `src/ui/ui_style.gd` (near `content_base_size` / `is_compact`, ~646-668)
- Modify: `src/main/main.gd` (`_fit_window` ~380, beside `_reload_for_language` ~457, `link_row` ~875)
- Modify: `src/main/game_board.gd` (new `layout_flip_blocked()`; resume state ~1208 gains the tutorial step; `setup()` ~508 reopens it)
- Modify: `export_presets.cfg:39`
- Test: `tests/unit/test_ui_style.gd`, `tests/unit/test_web_preset.gd`, `tests/unit/test_main_links.gd` (new, or the existing unit test that covers `link_row` if one exists)

**Interfaces:**
- Produces:
  - `const UiStyle.PORTRAIT_ENTER_RATIO: float = 1.15`, `PORTRAIT_MIN: Vector2 = Vector2(360, 560)`, `PORTRAIT_MAX_WIDTH: float = 600.0`, `PORTRAIT_MIN_CELL: float = 24.0`
  - `static func UiStyle.is_portrait(view: Vector2, was_portrait: bool) -> bool` (pure hysteresis)
  - `static func UiStyle.content_base_size(window_px: Vector2, screen_scale: float = 1.0, portrait: bool = false) -> Vector2i` (landscape branch unchanged)
  - `static func UiStyle.portrait_form() -> bool` / `static func UiStyle.set_portrait_form(on: bool) -> void` (a static var, default false; Main sets it; tests set it and put it back to false, like `KeyHints.touch_override`)
  - `func Main._reload_for_layout() -> void` (same `reload_params()` contract as `_reload_for_language`; no language announcement; calls the screen's optional `focus_default()` deferred)
  - `func GameBoard.layout_flip_blocked() -> bool` (true while `_replaying`, `_ending`, or any pointer press/hold/drag or rewind hold is in progress)
  - Resume state key `"tutorial_step": int` (-1 or absent when no tutorial is open)
  - `static func Main.link_lines(lines: Array) -> void` where `lines` is `Array[Array[Control]]` of visual lines top to bottom: calls `link_row(line, false)` per line and sets `focus_neighbor_top/bottom` to the control in the line above/below nearest in x (by global rect centre). Used by Tasks 5-7.

- [ ] **Step 1: Failing tests in `test_ui_style.gd`**: `test_is_portrait_hysteresis` (390x844 from landscape → true; 1000x1100 from landscape → false, from portrait → true; 1000x1000 from portrait → false); `test_portrait_base_size` (390x844 @1 → 390x844; 780x1688 @2 → 390x844; 320x568 → scaled to width 360, height ≥ 560; 390x500 → height 560, width ≥ 360 with the window's aspect; 768x1024 → 600x800); `test_landscape_base_unchanged` (the existing cases with `portrait=false`); `test_compact_in_portrait` (`is_compact(Vector2(390, 664))` true). In `test_web_preset.gd`: `test_pwa_orientation_any` reads `progressive_web_app/orientation` and expects the "any" value (check the Godot 4.6 enum: 0 = any). New `test_link_lines` with a 3+2 grid of Buttons: Down from line 1 col 3 goes to line 2 col 2 (nearest), Up returns, Left/Right per line, mirrored when `layout_direction` is RTL.
- [ ] **Step 2: Run** `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_ui_style test_web_preset test_link` → FAIL.
- [ ] **Step 3: Implement** the UiStyle functions, `Main.link_lines`, the preset value. In Main: `_fit_window()` computes `wanted := UiStyle.is_portrait(points, UiStyle.portrait_form())`; when it differs and the current screen does not report `layout_flip_blocked()`, set the form, set the base, `_reload_for_layout.call_deferred()`; when blocked, keep the old form's base (re-fit only) and set `_flip_pending`, re-checked each frame in `_process` until it can flip (turn processing off when nothing is pending). In the board: `layout_flip_blocked()`, `"tutorial_step"` in `get_resume_state()`, and `setup()` reopening the tutorial at that step only when the key is ≥ 0.
- [ ] **Step 4: Run** the filter above → PASS; then the full unit suite and `tests/ui/test_language_smoke.gd`, `tests/ui/test_rewind_smoke.gd` → exit 0.
- [ ] **Step 5: Commit** `Portrait: layout form, base size, reload on flip`.

### Task 2: Board screen portrait form (HUD strip + control panel, board area)

**Files:**
- Modify: `src/ui/hud.gd` (`_build` ~659, `_layout_panel` ~897, `_apply_compact`, `reserved_width_for` ~334, header doc)
- Modify: `src/main/game_board.gd` (`_layout` ~1680, `board_margin` ~1721, `MIN_CELL_SIZE` use)
- Modify: `screens/layout_measurer.gd` (`rail_row` ~124: portrait rule), `screens/shots.gd` (set the form from `--size`)
- Test: `tests/ui/test_hud_layout_smoke.gd` (portrait pass)

**Interfaces:**
- Consumes: `UiStyle.portrait_form()`, `PORTRAIT_MIN_CELL` (Task 1).
- Produces:
  - `func Hud.board_area() -> Rect2` — the rect the grid may use, in the HUD's coordinates (landscape: what `_layout` computes today from `reserved_width_for`; portrait: between the strip and the control panel, minus `board_margin`).
  - `func Hud.set_grid_size(cells: Vector2i) -> void` — lets the HUD pick the strip height by the give-way order.
  - `signal Hud.board_area_changed` — the board re-runs `_layout()` on it.
  - `static func Hud.reserved_width_for(view)` stays for landscape callers; returns 0 in portrait.
  - Node names: `HUD/InfoStrip` (ScrollContainer), `HUD/ControlPanel` (the PanelContainer holding status, tray, edit row, button rows, Pulse). Landscape keeps `HUD/Panel`.
  - In portrait at font scale > 1.0 only, the board screen may scroll as one page: `GameBoard` node `PageScroll` (ScrollContainer) wraps board + HUD; absent otherwise.

- [ ] **Step 1: Failing portrait pass** in `test_hud_layout_smoke.gd`: `_test_portrait_level(n, frame)` for every level at 390x664 and 360x560 (form set to portrait, reset after): grid bottom ≤ ControlPanel top, grid top ≥ InfoStrip bottom, grid within the view's width, ControlPanel bottom ≤ view height, no `PageScroll` at font 1.0, Pulse right edge at the panel's right (left in he), status visible; cells ≥ 44 for levels 1-12 and ≥ 28 for all at 390x664, ≥ 24 at 360x560; every button ≥ 44x44; the strip shows the level line and the wave readout. `_test_portrait_large_font(25)` at 360x560 font 2.0: cell ≥ 24, Pulse and tray reachable (inside the view or the `PageScroll`), not inside a nested scroll. Tab order check: strip → grid → control panel → Settings last.
- [ ] **Step 2: Run** `$GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd` → the portrait checks FAIL, the landscape ones pass.
- [ ] **Step 3: Implement** the portrait HUD tree (builder's choice of containers; landscape nodes untouched when not portrait), the strip give-way (full content while it costs the board no cell px against the 2-line strip, else 2 lines + inner scroll), the control panel rows (rows may wrap; Pulse largest, bottom right), `_layout()` reading `_hud.board_area()` with the 24 px floor in portrait, and `rail_row()` returning short_by 0 when the view is portrait (rule text "portrait: no rail"). `shots.gd` calls `UiStyle.set_portrait_form(UiStyle.is_portrait(size, false))` after setting `root.size`.
- [ ] **Step 4: Run** the smoke → exit 0; `screens/shots.gd -- --size 390x664 --only level,step_1` and `-- --size 360x560` → board rows short by 0; the landscape `shots.gd` runs at both sizes → exit 0.
- [ ] **Step 5: Commit** `Portrait: board screen with info strip and control panel`.

### Task 3: Board overlays and the thin gauge

**Files:**
- Modify: `src/ui/entropy_gauge.gd` (portrait thin form), `src/ui/hud.gd` (uses it)
- Modify: `src/main/game_board.gd` (`_place_banner`, dialog width in `_layout`, `_tell_hint_board` ~4250, tutorial margins)
- Modify: `src/ui/tutorial_player.gd` (`right_margin` ~104 gains `top_margin` / `bottom_margin`), `src/ui/language_picker.gd` (popup opens above when no room below)
- Test: `tests/ui/test_hud_layout_smoke.gd` (tutorial portrait pass), `tests/ui/test_atmosphere_smoke.gd` (thin gauge), `tests/ui/test_hint_smoke.gd` (portrait hint), `tests/ui/test_touch_hints_smoke.gd` (portrait pass)

**Interfaces:**
- Consumes: `Hud.board_area()`, `board_area_changed` (Task 2).
- Produces: `var EntropyGauge.thin: bool` (portrait form, height ≤ 24 px at font 1.0, same `accessibility_*` texts and announcements); `var TutorialPlayer.top_margin: float`, `var TutorialPlayer.bottom_margin: float` (it may still drop them to fit, as with `right_margin`).

- [ ] **Step 1: Failing tests**: tutorial portrait pass — every tutorial step at 390x664 and 360x560, font 1.0 and 2.0, fits (as `_test_tutorial_fit`); thin gauge on level 7 at 390x664: height ≤ 24, diamond and arrow drawn (exposed state), announcements equal to the landscape ones; banner rect inside the grid rect; dialog width ≤ `view.x - 32`; hint overlay highlights inside `board_area()`; HUD language popup fully on screen (opens above when it would leave the bottom); touch portrait pass: hold ring and touch status line fit on a 31 px cell (level 23 at 390x664), a drag of 20 px and a hold of 0.5 s behave as in landscape.
- [ ] **Step 2: Run** those four smokes → the portrait checks FAIL.
- [ ] **Step 3: Implement.** Keep `DRAG_THRESHOLD` 20 and `TAP_SLOP` 10 unless the touch test shows a 31 px cell misfires; any change needs that test.
- [ ] **Step 4: Run** the four smokes and `test_hud_layout_smoke.gd` → exit 0; `shots.gd -- --size 390x664` (all board, tutorial and step shots) → exit 0.
- [ ] **Step 5: Commit** `Portrait: thin gauge, banner, dialog, hint and tutorial placement`.

### Task 4: Splash, title and the play data question

**Files:**
- Modify: `src/menus/title_screen.gd` (`MENU_WIDTH` ~104 use, browser note ~338, `_fit`), `src/ui/play_data_consent.gd` (`_fit` ~224: body scrolls), `src/menus/creator_splash.gd` (only if a check fails)
- Test: `tests/ui/test_menus_smoke.gd`, `tests/ui/test_splash_smoke.gd`, `tests/ui/test_language_smoke.gd` (title bar portrait)

**Interfaces:**
- Produces: `func TitleScreen.focus_default() -> void`, `func CreatorSplash.focus_default() -> void` (used by `Main._reload_for_layout`); the consent panel's body is a ScrollContainer named `Body`.

- [ ] **Step 1: Failing portrait passes** at 390x664, 360x560, 430x740, 768x1024 (font 0.8, 1.0, 2.0, both contrast modes): title menu width = `min(360, room)`, every button ≥ 44 high, nothing past the view, no page scroll at font 1.0; browser note's button under its text; the language bar (6 flags ≥ 44) fits open and folded; the consent question fits with `Body` scrolling at font 2.0 and its three buttons on screen; splash fits. The existing 960x540 font 2.0 side-by-side menu check stays landscape-only.
- [ ] **Step 2: Run** the three smokes → portrait checks FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the three smokes and `shots.gd -- --size 390x664 --only splash,title,title_consent` (and 360x560) → exit 0.
- [ ] **Step 5: Commit** `Portrait: splash, title and play data question`.

### Task 5: Level select

**Files:**
- Modify: `src/menus/level_select.gd` (columns ~333-366, `CARD_MIN_WIDTH` 170, `_link_focus` ~484)
- Test: `tests/ui/test_menus_smoke.gd`

**Interfaces:**
- Consumes: `Main.link_lines()` (Task 1).
- Produces: `func LevelSelect.focus_default() -> void`.

- [ ] **Step 1: Failing test**: at 390x664 each world shows 2 card columns (as many as fit at `CARD_MIN_WIDTH`), no horizontal scroll, cards ≥ 44 high; keyboard walk: Down from card 1 → card 3 (same world, next visual row), Down from the last row → the next world's first row, Up back, Left/Right along a row; the same walk in Hebrew (mirrored Left/Right); landscape walk unchanged.
- [ ] **Step 2: Run** `tests/ui/test_menus_smoke.gd` → FAIL.
- [ ] **Step 3: Implement** with `Main.link_lines()` per world plus the links between worlds.
- [ ] **Step 4: Run** the smoke and `shots.gd -- --size 390x664 --only level_select` → exit 0.
- [ ] **Step 5: Commit** `Portrait: level select columns and keyboard by row`.

### Task 6: Settings

**Files:**
- Modify: `src/ui/accessibility_settings.gd` (margins 48 → 16 in portrait, `_add_row` ~1212 stacks widget under text when it does not fit, tab `HFlowContainer` ~795 wraps 3+3 with `Main.link_lines()`, confirmations stack with Confirm on top)
- Test: `tests/ui/test_settings_tabs_smoke.gd`

**Interfaces:**
- Consumes: `Main.link_lines()`.
- Produces: `func AccessibilitySettings.focus_default() -> void`.

- [ ] **Step 1: Failing portrait pass** at 390x664 and 360x560, fonts 1.0 and 2.0, both contrast modes, en and he: every tab page fits its width (no horizontal scroll, no cut text), rows that do not fit put the control under the text at full width, the tab bar is two lines of three (touch: Controls hidden, 5 tabs), Up/Down move between tab lines, Down from the second line enters the page, Confirm above Cancel in the Reset progress and Delete my play data confirmations, no page scroll at font 1.0 (the tab page scrolls inside).
- [ ] **Step 2: Run** `tests/ui/test_settings_tabs_smoke.gd` → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the smoke and `shots.gd -- --size 390x664 --only settings_` (every tab) → exit 0.
- [ ] **Step 5: Commit** `Portrait: settings rows, tab lines and stacked confirmations`.

### Task 7: Result screen

**Files:**
- Modify: `src/menus/level_complete.gd` (`_columns` HBox ~781 → stacked in portrait, `_fit_outcome_column`, footer `_primary_row` ~367: main button full width, the others two per row; new `reload_params()`)
- Test: `tests/ui/test_result_tabs_smoke.gd`

**Interfaces:**
- Consumes: `Main.link_lines()`.
- Produces: `func LevelComplete.reload_params() -> Dictionary` (the screen's params plus `"tab": StringName`, which `setup()` honours); `func LevelComplete.focus_default() -> void`.

- [ ] **Step 1: Failing portrait pass** for fail, win below 3 stars and 3-star win, at 390x664 and 360x560, fonts 1.0 and 2.0, en and he: outcome on top and outside any scroll, tabs below it, page scrolls inside, footer on screen with the main button full width and the others two per row, Up/Down between footer lines; cards flip as in landscape; `reload_params()` with "What went wrong" open reopens on that tab.
- [ ] **Step 2: Run** `tests/ui/test_result_tabs_smoke.gd` → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the smoke and `shots.gd -- --size 390x664 --only result_,mistakes` → exit 0.
- [ ] **Step 5: Commit** `Portrait: stacked result screen, open tab survives a flip`.

### Task 8: Rotation end to end, sweeps, docs, version

**Files:**
- Create: `tests/ui/test_rotation_smoke.gd`
- Modify: `tests/i18n_pseudo.gd` (only if `--size 390x664` needs the form set), `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new 15.25; 15.16 "in landscape"), `docs/superpowers/specs/2026-11-17-visual-style-design.md` (7.2 Portrait), `CLAUDE.md` (portrait helpers, reload on flip, new commands and sizes), `project.godot` (`config/version` 0.25.0), the `##` headers of every changed script
- Test: the whole suite

**Interfaces:**
- Consumes: everything above. The test drives Main's `_fit_window()` by setting the root window size and the form through Main (not by calling `UiStyle.set_portrait_form` directly), and steps the board with `step()` / `WavePacer.step()`, never real waits.

- [ ] **Step 1: Write `test_rotation_smoke.gd`** through `main.tscn`: level 10 mid-wave 2 with operators placed and the timer at a known value → portrait → landscape: same wave, operators, timer, mistake markers; during a replay: the flip waits, the replay plays to its end (no `skip_replay`), then the screen reopens; during the end banner: waits, then the result screen; while an operator is held (pointer down): no flip, no removal, flip after release; while the rewind is held: same; on the result screen with "What went wrong" open: same tab; in Settings on tab 4: same tab; during tutorial step 3 of level 1: same step; on the title with the consent question open: question shown again; 390x664 → 390x750 → 390x664: no reload (the screen node is the same instance) and the focus owner unchanged; after every reload the focus owner is the screen's default control.
- [ ] **Step 2: Run** it → PASS (fix the owning task's code if not).
- [ ] **Step 3: Sweeps**: `shots.gd` at `--size 390x664`, `360x560`, `430x740`, `768x1024`, each also with `--touch` and `--lang he` (both contrast modes are in its default scales/modes) → exit 0; `i18n_pseudo.gd -- --size 390x664` and `-- --rtl --size 390x664` → exit 0; `test_language_smoke.gd` and `test_touch_hints_smoke.gd` get a 390x664 pass (HUD popup, title bar, touch status) → exit 0.
- [ ] **Step 4: Docs and version**, then the full suite: unit, `verify_levels.gd`, `hint_player.gd`, every smoke listed in CLAUDE.md, `shots.gd` at 1280x720 and 960x540 (+ `--lang he`, `--touch`), `i18n_extract.gd` 0/0/0, `i18n_pseudo.gd` (+ `--rtl`, `--size 960x540`) → all exit 0.
- [ ] **Step 5: Commit** `Version 0.25.0: portrait layout`.
