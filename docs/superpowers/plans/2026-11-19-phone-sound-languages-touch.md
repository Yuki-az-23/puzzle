# Phone fixes (sound on silent, language bar, touch help) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sound plays on an iPhone set to silent, the title's language picker becomes a collapsible bar at the bottom (order rm, nl, pl, en, he, ru), and the board explains and shows the touch hold-to-remove gesture.

**Architecture:** Sound is one guarded inline script in the Web preset's `html/head_include` (no addon edit). The bar is a third form of `LanguagePicker` (`collapsible`), used only by the title screen; the HUD popup and the Settings row only follow the new order. The touch help is a new no-key status text plus a progress ring drawn on the board's Overlay from the existing press timer.

**Tech Stack:** Godot 4.6 GDScript, headless test scripts, Cloudflare Worker deploy (`deploy/site`).

**Spec:** `docs/superpowers/specs/2026-11-19-phone-sound-languages-touch-design.md`

## Global Constraints

- Language order: `I18n.LANGUAGES = [&"rm", &"nl", &"pl", &"en", &"he", &"ru"]`. The default language does not change (English, or the browser's).
- Bar: title screen only; centred at the bottom edge; one row; `layout_direction = LAYOUT_DIRECTION_LTR` in Hebrew too; every flag button at least 44 x 44 (`ThemePalette.MIN_TOUCH_TARGET`).
- First show: open for `4.0` s once per launch (a `static var`); the countdown pauses while a flag (or the toggle) has focus or is hovered; driven by `step(delta)` in tests, never real waits.
- No animation under reduced motion (`UiStyle.reduced_motion()`) or high contrast (`UiStyle.high_contrast()`).
- Touch text: `"%s selected. Tap again to turn, hold to remove, drag to move."` in English, in all five catalogs (nl, he, ru, pl, rm). Spoken and keyboard forms unchanged.
- Hold ring: visible from `0.15` s of a hold on an operator, fills over `LONG_PRESS_SECONDS` (0.5 s), existing tokens, no glow, linear under reduced motion.
- Gestures do not change.
- Never edit `addons/`. No `class_name`. Static typing everywhere. Each touched script's `##` header kept current.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. The bar's first show runs while the web play-data question is open: the 4 s collapse rebuilds the buttons, and the rebuilt toggle must still be disabled and out of the focus chain until the question is answered. (Task 2, test step 1, case g.)
2. Escape / back while the bar is open on the title: it collapses the bar and keeps the player on the title, focus on the toggle; it never leaves the screen. (Task 2, case h.)
3. At 960x540 with font scale 2.0 the open bar must not overlap the menu panel or the browser note. (Task 2, case i, plus shots.)
4. A finger that drifts more than `TAP_SLOP` or starts a drag shows no ring and removes nothing. (Task 3, case d.)
5. A hold on an empty cell or during the replay shows no ring. (Task 3, case e.)

---

### Task 1: Sound on a silent iPhone

**Files:**
- Modify: `export_presets.cfg:31` (`html/head_include`)
- Create: `tests/unit/test_web_preset.gd`
- Modify: `docs/superpowers/specs/2026-05-14-operator-matrix-design.md` (new `### 15.24 Sound on phones` after 15.23; the "Audio:" line near 522 ends with "See 15.24.")
- Modify: `CLAUDE.md` ("No audio files" bullet: one sentence on the head include)

**Interfaces:**
- Produces: nothing other tasks use.

- [ ] **Step 1: Write the failing test** `tests/unit/test_web_preset.gd` (extends `res://tests/test_base.gd`):

```gdscript
func test_web_head_include_asks_for_playback_audio() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for s: String in cfg.get_sections():
		if s.begins_with("preset.") and not s.ends_with(".options") and cfg.get_value(s, "name", "") == "Web":
			section = s + ".options"
	assert_true(section != "", "a Web preset")
	var head: String = cfg.get_value(section, "html/head_include", "")
	assert_true(head.contains("navigator.audioSession"), "guarded on audioSession")
	assert_true(head.contains("audioSession.type=\"playback\""), "asks for playback")
	assert_true(head.contains("try{") and head.contains("catch"), "can never stop the page")
```

- [ ] **Step 2: Run it, expect FAIL** — `$GODOT --headless --path . --script res://tests/run_tests.gd -- test_web_preset` → 1 failure (empty head include).

- [ ] **Step 3: Set the head include** in `export_presets.cfg` (one line, quotes escaped for the cfg):
`html/head_include="<script>try{if(navigator.audioSession){navigator.audioSession.type=\"playback\";}}catch(e){}</script>"`

- [ ] **Step 4: Run it, expect PASS.** Write spec 15.24 (why: iOS "ambient" Web Audio is muted by the silent switch; the ruling: `playback`, cost: pauses the player's other audio; the silent-`<audio>` fallback left out until an old-iOS tester reports silence; unverifiable here, a real iPhone checks it) and the CLAUDE.md sentence.

- [ ] **Step 5: Commit** `export_presets.cfg tests/unit/test_web_preset.gd(.uid) docs/... CLAUDE.md` — "Web: play sound on a silent iPhone (spec 15.24)".

---

### Task 2: Language order and the title's language bar

**Files:**
- Modify: `src/systems/i18n.gd:58` (order + header line about the order)
- Modify: `src/ui/language_picker.gd` (third form `collapsible`)
- Modify: `src/menus/title_screen.gd` (bar at the bottom; fit; note; focus; block; back)
- Modify: `tests/unit/test_i18n.gd:17`, `tests/ui/test_language_smoke.gd` (title part, walks that assume the old order)
- Modify: spec 15.22, `CLAUDE.md` (Languages bullet: the title bar)

**Interfaces:**
- Produces (in `language_picker.gd`):
  - `var collapsible: bool = false` — row form that collapses to one toggle; set before `_ready`.
  - `signal open_changed(open: bool)`
  - `const FIRST_SHOW_SECONDS: float = 4.0`
  - `func is_open() -> bool` — true in the row form; in the collapsible form whether the six flags show.
  - `func open_row(focus_active: bool = true) -> void`, `func collapse(focus_toggle: bool = true) -> void`
  - `func toggle_button() -> FlagButton` — the collapsed form's one flag (name `"LanguageToggle"`, active language, open mark), else null. `flag_buttons()` is empty while collapsed. `focus_target()` returns the toggle while collapsed, the active flag while open.
  - `func start_first_show() -> bool` — opens the bar and starts the countdown if this launch has not had it; returns whether it did.
  - `static func reset_first_show() -> void` — tests only.
  - `func step(delta: float) -> void` — advances the countdown (called from `_process`; tests call it after `set_process(false)`); does nothing while any of its buttons has focus or `is_hovered()`.
  - `func set_blocked(blocked: bool) -> void` — disables every button it has or builds later, `FOCUS_NONE` while blocked.
- Produces (in `title_screen.gd`): `handle_back()` also collapses an open bar (returns true).

Decisions the implementer cannot make alone:
- The toggle reuses the existing texts (no new catalog keys): name `I18n.t("Language")`, description `"%s. %s" % [native_name, I18n.t("Opens the list of languages.")]`, tooltip `I18n.t("Language: %s")`. Its open mark is the existing chevron pointing UP (add `var chevron_dir: Vector2 = Vector2.DOWN` to `FlagButton`).
- Opening fades the flags in over `UiStyle.MOTION_FAST` (modulate alpha 0 → 1); closing is immediate; no tween under reduced motion or high contrast.
- Choosing a flag in the collapsible form collapses first, then calls `set_language` (Main reopens the title). Choosing the active language just collapses, focus on the toggle.
- Title placement: `PRESET_CENTER_BOTTOM`, grow up and both ways horizontally, bottom offset `-UiStyle.SPACE_2`. In `_apply_fit` the frame's `margin_bottom` becomes `edge + bar height + UiStyle.SPACE_2` (bar height = the picker's minimum height at the open state), so `_needed_height` counts it without other changes. The browser note's bottom offset moves up by the same bar height.
- Focus: `Shell.link_column` keeps the menu column; then the last visible menu button's `focus_neighbor_bottom` → `focus_target()`, and every bar button's `focus_neighbor_top` → that last button. Drop the old Right/Left link between menu and column. Relink on `open_changed`.
- `_block_menu` calls `language_picker.set_blocked(blocked)` instead of iterating `flag_buttons()`.
- `title_screen._ready` calls `start_first_show()`; `focus_language_picker()` focuses `focus_target()` (the toggle after a change).

- [ ] **Step 1: Write the failing tests.** `test_i18n.gd:17` expects `[&"rm", &"nl", &"pl", &"en", &"he", &"ru"]`. In `test_language_smoke.gd`, replace the title-column part with a title-bar part (call `LanguagePicker.reset_first_show()` and `picker.set_process(false)` first; English, 1280x720 unless said):
  - a. open on first show: `is_open()`, `flag_buttons()` codes == `I18n.LANGUAGES`, all at one `global_position.y`, x increasing, each size ≥ 44 x 44, bar centre x within 1 px of the view centre, bar bottom inside the view.
  - b. `step(3.9)` → open; `step(0.2)` → collapsed, `toggle_button() != null`, `flag_buttons().is_empty()`, toggle code == `I18n.language()`.
  - c. the pause: `reset_first_show()`, rebuild the title, focus a flag, `step(5.0)` → still open; focus Play, `step(4.1)` → collapsed. A manual `open_row()` has no countdown: after `step(10.0)` it is still open (it closes on a pick, on the active flag, or on Escape).
  - d. keys: focus the last menu button, `ui_down` → toggle focused; `ui_accept` → open, active flag focused; `ui_right` → the next code in `I18n.LANGUAGES` (wrapping); `ui_up` → last menu button.
  - e. a pick by keys (focus `Flag_nl`, `ui_accept`) → Main reopens the title: collapsed (no second first show), focus on the toggle, toggle code `nl`.
  - f. Hebrew: bar `layout_direction == LAYOUT_DIRECTION_LTR`, flags left to right in `I18n.LANGUAGES` order, `ui_right` moves to the flag drawn on the right.
  - g. `show_consent()` during the first show: toggle/flags disabled; `step(4.1)` collapses → the new toggle is disabled and `FOCUS_NONE`; answering enables it.
  - h. bar open, `handle_back()` → true, collapsed, focus on toggle, still the title.
  - i. 960x540 at font scale 2.0, bar open: the bar's global rect does not intersect `MenuPanel`'s or a shown `BrowserNote`'s.
  Also update the HUD popup and Settings row walks that name neighbours by the old order (e.g. line ~598 "Dutch before, Russian on the left").

- [ ] **Step 2: Run, expect FAIL** — `-- test_i18n` (order) and `test_language_smoke.gd` (no `collapsible`).

- [ ] **Step 3: Implement** the order, the `collapsible` form and the title changes as above. Headers of `i18n.gd`, `language_picker.gd` (third form) and `title_screen.gd` (LANGUAGE paragraph) updated.

- [ ] **Step 4: Run, expect PASS:** `test_i18n`, `test_language_smoke.gd`, `test_menus_smoke.gd`, `test_shell_smoke.gd`, `i18n_extract.gd` (0 / 0 / 0), `i18n_pseudo.gd` plain, `-- --rtl`, `-- --size 960x540` (exit 0), `screens/shots.gd` default and `-- --size 960x540`, `-- --lang he --size 960x540`, `-- --touch --size 960x540` (exit 0). Spec 15.22 and CLAUDE.md updated.

- [ ] **Step 5: Commit** — "Title: language bar at the bottom, new language order (spec 15.22)".

---

### Task 3: Touch help line and hold ring

**Files:**
- Modify: `src/main/game_board.gd` (`_plan_status` ~2158, `_process` ~3984, `_draw_overlay` ~3146, header)
- Modify: `locale/nl.json`, `he.json`, `ru.json`, `pl.json`, `rm.json` (new key; prune the replaced one)
- Modify: `tests/ui/test_touch_hints_smoke.gd`
- Modify: spec 15.23 (one paragraph), `CLAUDE.md` (touch bullet: one sentence)

**Interfaces:**
- Produces (in `game_board.gd`):
  - `const HOLD_RING_DELAY: float = 0.15`
  - `func hold_ring_progress() -> float` — the fraction the ring shows now (0..1, eased; linear under reduced motion), or `-1.0` when no ring is drawn. Drawn only while: pointer down, not dragging, long press not done, `_press_cell` holds an operator, `_can_edit()`, `_press_time >= HOLD_RING_DELAY`, pointer within `TAP_SLOP` of the press. Raw fraction `p = _press_time / LONG_PRESS_SECONDS`; eased `1.0 - (1.0 - p) * (1.0 - p)`.
- The ring: an arc on the Overlay around the pressed cell, radius `0.46 *` cell size, width `UiStyle.px(3)`, track `line.control`, fill `text.primary`, starting at the top, clockwise. `_process` queues an Overlay redraw while `hold_ring_progress() >= 0.0` and on the frame it stops.
- Status: the branch where both written keys are empty returns `I18n.t("%s selected. Tap again to turn, hold to remove, drag to move.") % display`. The old key `"%s selected. Tap it again to rotate, drag to move."` goes away (`i18n_extract.gd -- --prune`).

- [ ] **Step 1: Write the failing tests** in `test_touch_hints_smoke.gd`, touch forced (`KeyHints.touch_override = 1`), on a level with a placed operator (place one through the board's own placement call that the other smoke tests use), `board.set_process(false)`, presses through `board._pointer_press(local)` / `_pointer_move` / `_pointer_release` and time through `board._process(delta)`:
  - a. selecting the operator: the HUD's written status == `"%s selected. Tap again to turn, hold to remove, drag to move." % display` and has no key name; the spoken status still contains `KeyBindings.label(&"rotate_operator")`.
  - b. press on it, `_process(0.1)` → `hold_ring_progress() == -1.0`; `_process(0.1)` (0.2 s) → between 0.0 and 1.0; with reduced motion on, at 0.2 s it is `0.4` (± 0.001).
  - c. release → `-1.0`, operator still there; press again, `_process(0.3)` twice → operator removed, `-1.0`.
  - d. press, `_pointer_move` by `TAP_SLOP + 1` → `-1.0` at 0.3 s; a drag past `DRAG_THRESHOLD` → `-1.0`.
  - e. press on an empty cell, `_process(0.3)` → `-1.0`.
  - f. with key hints shown again (a key press), the status is the keyboard form with keys (unchanged).

- [ ] **Step 2: Run, expect FAIL** (`hold_ring_progress` missing, old text).

- [ ] **Step 3: Implement** the status branch, `hold_ring_progress()`, the redraw in `_process` and the arc in `_draw_overlay`. Translate the new key into nl, he, ru, pl, rm (same meaning, `%s` kept; Kin/Tide/Echo/Prism never appear in it) and prune.

- [ ] **Step 4: Run, expect PASS:** `test_touch_hints_smoke.gd`, `test_board_smoke.gd`, `test_hud_layout_smoke.gd` (the longer line fits 960x540 and font scale 2.0), `i18n_extract.gd` 0/0/0, `i18n_pseudo.gd` (plain, `--rtl`, `--size 960x540`), `shots.gd -- --touch --size 960x540`.

- [ ] **Step 5: Commit** — "Board: say hold to remove on touch, and show the hold (spec 15.23)".

---

### Task 4: Full check, review, export, deploy

- [ ] Full suite: unit tests, `verify_levels.gd`, `hint_player.gd`, every smoke test listed in CLAUDE.md, i18n extract / pseudo (3 runs), shots at 1280x720 and 960x540 (+ `--lang he`, `--touch`). All exit 0.
- [ ] Whole-branch adversarial review (workflow); fix what it confirms; rerun the affected tests.
- [ ] Raise `application/config/version` in `project.godot` to `0.24.0`; `bash deploy/site/scripts/build-site.sh`; `cd deploy/site && npm test && npx wrangler deploy`.
- [ ] Check `/play/` in phone emulation: the bar opens, collapses after 4 s, a pick switches language; the touch status line shows on the board.
- [ ] Merge into master, push. Ask the tester to check sound on the iPhone with the silent switch on.
