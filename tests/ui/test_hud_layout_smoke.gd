extends SceneTree
## Headless smoke test of the HUD's layout and contents (spec 15.14, 5.3,
## 15.4).
##
##   godot --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd
##
## Every level 1-25, on a 1280x720 frame at font scale 1.0, in EVERY wave of
## the stored solution: while planning, in the middle of the replay, and in
## the planning right after the replay (with the combo multiplier and the
## gain still shown, as in normal play: nothing refreshes the HUD there):
## - ONE wave / turn readout: the WaveIndicator, no turn label, no "NEXT
##   WAVE" title label; its heading says "Next wave" while planning and
##   "This wave" during the replay, and the per-source WavePreview's
##   accessible text starts the same way;
## - everything essential fits: the info block needs no scrolling, and the
##   level name, score, combos, gauge, wave readout, wave list, collectors,
##   status line, tray, Rotate / Remove, timer, Pulse and the button row all
##   lie inside the 720 pixels and inside the window's width;
## - the star marks ("win", 2-star and 3-star score) are under the stars and
##   in the accessible description; the ScoreDisplay has the same height
##   with and without a combo multiplier and gain, so nothing below it jumps;
## - after a replay the banner names the wave ("Wave 2: +130 ...") and never
##   says "Turn", and the status line does not repeat it;
## - levels with "required_combos" show them (ComboGoals) as not done, and
##   the stored solution marks them done; other levels hide ComboGoals.
## Also on every level at both sizes (style spec 3.3 / 4.3, spec 15.16): the
## rail is UiStyle.SIZE_RAIL wide at 1280x720 (COMPACT_RAIL_MIN at 960x540),
## there is no "OPERATORS" title (the tray is named "Operators" for screen
## readers), and the level line says "Level N: name" when that fits on one
## line, else "Lv N: name", while its accessible name keeps the full title
## and its tooltip the line's uncut text (so the layout measurer never counts
## it as cut); a name too long for the rail forces the short form. The tray
## is a group named "Operators", and its first button's accessible
## description starts with "Operators:" (godot-aria mirrors only buttons).
## Then every level again, every wave, on a 960x540 frame (the compact
## layout, spec 15.16): the same fit checks (no scrolling for the info
## block), and also: every HUD button is at least 44 x 44 px, the grid's
## cells are at least 44 px and lie left of the rail, the status line is at
## most two lines (the longest placement message fits them without scrolling),
## and the mistakes toggle shown after "Retry and show my mistakes"
## keeps the button row on one row.
## Then a 1024x600 frame: the controls below the info block still fit, the
## grid stays left of the HUD, and the info block can scroll to its end.
## Then font scale 2.0 at 1280x720 and at 960x540: the controls still fit,
## the rail stays on screen (UiStyle.SIZE_RAIL_MAX wide at 1280x720; at
## 960x540 at least COMPACT_RAIL_MIN and at most SIZE_RAIL_MAX), and the info block follows the focus (focus on
## the collector list scrolls it into view); level 25 also at 1280x720,
## where a name too long for the rail is elided and its tooltip must carry it.
## The rewind buttons (spec 15.19) are part of all of this: RewindButton and
## RewindFirstButton count as essential and as fixed controls in every check
## above, and on every level at both sizes, while planning, during the replay
## and at the end (_check_rewind): both are visible, at least 44 x 44, inside
## the rail, the Rewind button is big enough for its pips and number, the
## pair sits left of the Pulse button and is no taller than it (1280x720: in
## its wide form with the word and the keycap), or (960x540) in the button
## row before Settings, which stays one row; and at font scale 2.0 they sit
## in the Pulse button's row at both sizes. With the mistakes toggle shown at
## 960x540 they stay in the button row.
## Then the replay at 960x540 and font scale 2.0 in English, Russian, Dutch,
## Polish, Romansh and Hebrew (_test_replay_fit()): "Skip" drops its Space
## keycap (never its "Shortcut:" text) or the rewind buttons move to the
## button row, so the Pulse row fits the rail and the rail the window.
## Last, every tutorial step of every level with a tutorial on a 960x540
## frame at font scale 1.0 and 2.0: the tutorial panel and its buttons lie
## inside the frame, and the Next button is at least 44 px tall.
##
## Portrait (spec 15.25, UiStyle.set_form(UiStyle.FORM_UPRIGHT), put back after):
## every level at 390x664 and 360x560 (_test_portrait_level()), while
## planning and during the first replay: the HUD is an InfoStrip above the
## board and a ControlPanel under it; the grid lies between them and inside
## the window's width, the panel ends inside the window, there is no
## PageScroll at font scale 1.0, Pulse is the bottom right control of the
## panel (bottom left in Hebrew, where the grid stays left to right; above
## the key line where that is shown, which is then the panel's last row), the
## status line is visible, cells are at least 44 px on levels 1-12 and 28 px
## on all at 390x664, 24 px at 360x560, every HUD button is at least 44 x 44,
## the strip shows the level line and the wave readout, the cells keep their
## size between planning and replay, and Tab runs strip -> grid -> control
## panel with Settings last. Levels 1, 13, 23 and 25 again with the
## mistakes toggle shown (_check_portrait_mistakes()): the same rules (on
## level 25 at 360x560 the grid still ends above the panel with 24 px
## cells), the toggle at least 44 x 44 in the strip or the panel, and a
## press of it moves nothing. Then level 25 at 360x560 and font scale 2.0
## (_test_portrait_large_font()): cells of at least 24 px, Pulse and the tray
## reachable (on screen or in the board's PageScroll) and not inside a
## scroll region of their own.
## Overlays upright, at both phone sizes: the turn banner after the first
## replay lies over the grid (never on the control panel below it); every
## tutorial step's panel and buttons fit the window at font scale 1.0 and
## 2.0 (_test_portrait_tutorial()); the intro dialog is at most the window
## width - 32 and inside the window (_test_portrait_dialog()); the HUD's
## language popup lies inside the window, at most its width - 32, with all
## seven flags (_test_portrait_popup(); it opens above its flag when there is
## no room below).
## The info strip (spec 15.25, amendment 2026-11-21; _test_portrait_strip()):
## at 402x679, 390x664, 360x560 and 430x740, levels 1, 7, 13, 21 and 25, in
## English, Romansh, Russian and Hebrew, with key hints and as on a touch
## phone: when the HUD shows the whole strip, its scroll bar is hidden, it
## does not scroll and every part lies inside it; when it does not
## (the fallback), it scrolls and clips, and the fallback was needed: the
## whole strip would have left a cell under the floor the layout kept
## (Hud.strip_fit()); every cell keeps portrait_floor() (or what the width
## allows, or in a fallback the floor kept), the language button is at least
## 44 x 44, the title row is mirrored in Hebrew, the arrow links move by the
## strip's visual lines (_check_strip_links()), and a tap on the wave
## readout draws no focus ring and does not scroll the strip. The fallback
## cases are printed and must be exactly STRIP_FALLBACKS (the list hud.gd
## and spec 15.25 state).
## Waiting Observers (spec 15.29; _test_waiting()): on each level with a
## waiting Observer (WAITING_UNFED: 19 and 20), wave 1 is played with the
## stored solution minus the move that feeds that Observer, and every wave
## after it, at 1280x720 and 960x540 (font scale 1.0 and 2.0) and upright at
## both phone sizes: after each replay the HUD row and the board cell show
## the session's marks (1 after wave 1, up to the cap on level 19), the
## Observer rows' width (Hud._zones_strip_size()) never changes from the
## level's start, and the layout rules of the size hold (_check_fits(),
## _check_rail() and _check_compact() in landscape, the fixed controls at
## font scale 2.0, _check_portrait() upright). Then a starved first wave
## (nothing placed; the level ends on it, so by spec 15.29 the wave gives no
## mark and the final score is floored at 0): no mark shows, the layout still
## fits, and the gain is never drawn in the danger colour, nor the status
## line as an error.
## Icon buttons (ICON BUTTONS in hud.gd; _check_icon_buttons(),
## _test_icon_review()): wherever the Tutorial pill is checked, every icon
## button is round, at least 44 x 44, inside the window, has no keycap and
## names its key in its tooltip; levels 1, 13 and 25 once more at 360x560 in
## Hebrew at font scale 2.0 on a touch phone, with Pulse's play sign alone.
## A check also fails when the engine logs an error. Exit code = number of
## failed checks (max 100). Settings go to a scratch file; the player's files
## are never written.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const WavePreview := preload("res://src/ui/wave_preview.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const LayoutMeasurer := preload("res://screens/layout_measurer.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const Hud := preload("res://src/ui/hud.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_hud_layout_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_hud_layout_settings.cfg"
## Languages whose replay is measured at 960x540 and font scale 2.0
## (_test_replay_fit()): English and the longest "Skip" + Space labels.
const REPLAY_LANGUAGES: Array[StringName] = [&"en", &"ru", &"uk", &"nl", &"pl", &"rm", &"he"]
## Portrait frames (spec 15.25): an iPhone's page area in Safari and the floor.
const PORTRAIT_FRAMES: Array[Vector2] = [Vector2(390.0, 664.0), Vector2(360.0, 560.0)]
## The frame whose level 1 cell size is printed (a measurement, not an assert).
const PULSE_CELL_FRAME_X: float = 384.0
const PULSE_ROW_FRAMES: Array[Vector2] = [Vector2(390.0, 664.0), Vector2(360.0, 560.0), Vector2(402.0, 679.0), Vector2(384.0, 682.0)]
## The info strip pass (spec 15.25, amendment 2026-11-21): phone frames,
## levels and languages (the longest words: Romansh and Russian; Hebrew right
## to left).
const STRIP_FRAMES: Array[Vector2] = [Vector2(402.0, 679.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0), Vector2(430.0, 740.0)]
const STRIP_LEVELS: Array[int] = [1, 7, 13, 21, 25]

## Where the strip falls back at font scale 1.0 (spec 15.25 amendment
## 2026-11-21, hud.gd PORTRAIT): the pass fails when the fallbacks differ,
## so the list written in the spec and in hud.gd is checked.
const STRIP_FALLBACKS: PackedStringArray = [
	"402x679 en keys L25", "390x664 en keys L25", "360x560 en keys L21", "360x560 en keys L25",
	"402x679 rm keys L25", "390x664 rm keys L25", "360x560 rm keys L21", "360x560 rm keys L25",
	"402x679 ru keys L25", "390x664 ru keys L25", "360x560 ru keys L21", "360x560 ru keys L25",
	"402x679 he keys L25", "390x664 he keys L25", "360x560 he keys L21", "360x560 he keys L25",
	"402x679 en touch L25", "390x664 en touch L25", "360x560 en touch L21", "360x560 en touch L25",
	"402x679 rm touch L25", "390x664 rm touch L25", "360x560 rm touch L21", "360x560 rm touch L25",
	"402x679 ru touch L25", "390x664 ru touch L25", "360x560 ru touch L21", "360x560 ru touch L25",
	"402x679 he touch L25", "390x664 he touch L25", "360x560 he touch L21", "360x560 he touch L25"
]
const STRIP_LANGUAGES: Array[StringName] = [&"en", &"rm", &"ru", &"he"]
## The cue pass (spec 15.30, amendment 2026-11-25): every level with a cue,
## upright on the phones and the base of 768x1024 (668x890), named by the
## device size. Levels 1-5 carry their one new limit as a cue with no
## Tutorial sentence (GameBoard.cue_has_suffix()); measured 2026-11-30, each
## shows whole in every frame, so none is in CUE_CUT, and their info strips
## add no STRIP_FALLBACKS case (level 1 is the strip pass's first level).
const CUE_LEVELS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 11, 14, 16, 17, 19, 21]
const CUE_FRAMES: Dictionary = {
	"390x664": Vector2(390.0, 664.0), "402x679": Vector2(402.0, 679.0),
	"360x560": Vector2(360.0, 560.0), "768x1024": Vector2(668.0, 890.0),
}
## Where the whole cue does not fit at font scale 1.0 (hud.gd CUE LINES,
## spec 15.30 amendment 2026-11-25), with the reason: the board is already at
## its floor (portrait_floor(): 44 px on level 7, 28 px on 19 and 21, 24 px
## at 360x560) with the whole strip, so the status line keeps its one line
## (status_second_line() gives it no second). The timer's narrower slot
## (PulseTimer cue_slot) leaves the cue's own words room on that line, but
## even the short form ("Tap Tutorial.", cue_short_text()) needs a second
## line there, even with the board's margins at 0 (checked: status_cue_fit()
## tried_cell under its floor). The line shows the whole cue cut with "..."
## (its own words first); its tooltip and accessible name carry it whole.
## The pass fails when the list differs.
## Simpler start (HudReveal): only a level with a wave timer (21 and up)
## shows one, so levels 7, 19 and 17 now show their short form whole on the
## full width; level 21 keeps its timer and its cut.
const CUE_CUT: PackedStringArray = [
	"390x664 en L21", "390x664 he L21",
]
## Waiting Observers (spec 15.29): per level with one, the actions that,
## applied after wave 1's stored solution, leave its waiting Observer
## unfed (level 19: no Echo for the Amplitude Observer; level 20: the Kin one
## column over, away from the Frequency Observer). The level goes on.
const WAITING_UNFED: Dictionary = {
	19: [{"op": "remove", "pos": [4, 7]}],
	20: [{"op": "move", "from": [4, 6], "to": [3, 6]}],
}
## The reveal pass (HudReveal): the levels and frames it measures.
const REVEAL_LEVELS: Array[int] = [1, 2, 5, 21]
const REVEAL_FRAMES: Array[Vector2] = [
	Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0),
]
## Portrait levels measured again with the mistakes toggle shown.
const PORTRAIT_MISTAKE_LEVELS: Array[int] = [1, 13, 23, 25]
## Upright tablets (spec 15.25 amendment 2026-11-22): the layout bases of
## 768x1024, 820x1180, 834x1194, 1024x1366 and the edges 601x900 and
## 700x1000 (UiStyle.content_base_size()).
const TABLET_FRAMES: Array[Vector2] = [Vector2(668.0, 890.0), Vector2(713.0, 1026.0), Vector2(725.0, 1038.0),
	Vector2(890.0, 1188.0), Vector2(600.0, 899.0), Vector2(609.0, 870.0)]
## Tall sideways screens (spec 15.16 amendment 2026-11-22): the bases of
## 1024x768, 1180x820, 1194x834 and 1366x1024.
const TALL_FRAMES: Array[Vector2] = [Vector2(1024.0, 768.0), Vector2(1180.0, 820.0), Vector2(1194.0, 834.0), Vector2(1280.0, 960.0)]
const TABLET_LEVELS: Array[int] = [1, 7, 13, 21, 25]
## The room, in cells, a tablet keeps beside the grid (GameBoard.LOST_MARK_REACH
## less half a pixel's rounding: the grid's origin is floored).
const TABLET_CLEARANCE: float = 0.44
## Controls that must always be on screen without scrolling at 1280x720.
const ESSENTIAL: Array[String] = [
	"LevelLabel", "ScoreDisplay", "WaveIndicator", "WavePreview", "ZoneProgress", "Status",
	"OperatorTray", "EditRow", "PulseTimer", "PulseButton", "ButtonRow",
	"RewindButton", "RewindFirstButton", "TutorialButton",
]
## The fixed controls under the info block (they never scroll).
const FIXED: Array[String] = [
	"OperatorTray", "EditRow", "PulseTimer", "PulseButton", "ButtonRow",
	"RewindButton", "RewindFirstButton", "TutorialButton",
]
## REVEAL (simpler start, HudReveal): the reveal id that decides whether a
## name of ESSENTIAL / FIXED is on screen on a level; a name not listed is
## shown on every level. The edit row is there from level 2 (Rotate).
const REVEAL_OF: Dictionary = {
	"ScoreDisplay": &"ScoreDisplay", "WavePreview": &"WavePreview", "PulseTimer": &"PulseTimer",
	"RewindButton": &"RewindControl", "RewindFirstButton": &"RewindControl",
	"TutorialButton": &"TutorialButton", "EditRow": &"RotateButton",
}


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		if file.contains("addons/") or file.contains("stream_peer_tcp") or file.contains("tcp_server"):
			return
		count += 1
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _errors_seen: int = 0

var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _real_settings_path: String = ""
var _real_save_path: String = ""
var _long_status_runs: int = 0
var _long_status_two_lines: int = 0


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _check_no_errors(where: String) -> void:
	_checks += 1
	if _catcher.count > _errors_seen:
		_failures += 1
		print("  FAIL  no engine errors %s" % where)
		for index: int in range(_errors_seen, _catcher.count):
			print("          %s" % _catcher.messages[index])
		_errors_seen = _catcher.count
	else:
		print("  ok    no engine errors %s" % where)


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	print("")
	print("=== HUD layout smoke test ===")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_saves != null and _levels != null and _settings != null, "autoloads are in the tree")
	if _saves == null or _levels == null or _settings == null:
		_finish()
		return
	_real_save_path = _saves.get("save_path")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_check(is_equal_approx(float(_settings.get("font_scale")), 1.0), "font scale 1.0")

	var count: int = _levels.call("get_level_count")
	_check(count == 25, "25 levels (%d)" % count)
	for n: int in range(1, count + 1):
		await _test_level(n, Vector2(1280.0, 720.0))
	for n: int in range(1, count + 1):
		await _test_level(n, Vector2(960.0, 540.0))
	_check(_long_status_two_lines * 2 >= _long_status_runs,
		"960x540: a long status takes two lines on most levels (%d of %d)" % [_long_status_two_lines, _long_status_runs])
	await _test_compact_mistakes(23)
	await _test_small_frame(25)
	await _test_small_frame(23)
	await _test_large_font(23, Vector2(1280.0, 720.0))
	await _test_large_font(25, Vector2(1280.0, 720.0))
	await _test_large_font(25, Vector2(960.0, 540.0))
	for code: StringName in REPLAY_LANGUAGES:
		await _test_replay_fit(23, code)
	await _test_crowded_pill(23, Vector2(960.0, 540.0), 2.0, &"uk", false)
	await _test_crowded_pill(23, Vector2(960.0, 540.0), 1.0, &"nl", true)
	await _test_crowded_pill(23, Vector2(960.0, 540.0), 1.0, &"en", true)
	await _test_crowded_pill(25, Vector2(1024.0, 600.0), 1.5, &"uk", false)
	await _test_crowded_pill(23, Vector2(1280.0, 720.0), 1.0, &"en", false)
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for n: int in range(1, count + 1):
			await _test_tutorial_fit(n, Vector2(960.0, 540.0), scale)
	_settings.call("set_font_scale", 1.0)
	# Portrait (spec 15.25): every level upright at both phone sizes.
	for frame: Vector2 in PORTRAIT_FRAMES:
		for n: int in range(1, count + 1):
			await _test_portrait_level(n, frame)
	await _test_portrait_level(10, PORTRAIT_FRAMES[0], &"he")
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for frame: Vector2 in PULSE_ROW_FRAMES:
			for n: int in [1, 21]:
				await _test_pulse_one_row(n, frame)
	# Hebrew at the floor and the largest font (mirrored row).
	_settings.call("set_language", &"he")
	_settings.call("set_font_scale", 2.0)
	await _test_pulse_one_row(21, PULSE_ROW_FRAMES[1])
	_settings.call("set_language", I18n.ENGLISH)
	_settings.call("set_font_scale", 1.0)
	# The mistakes toggle shown ("Retry and show my mistakes"): the widest
	# boards and a small one at both sizes.
	for frame: Vector2 in PORTRAIT_FRAMES:
		for n: int in PORTRAIT_MISTAKE_LEVELS:
			await _test_portrait_level(n, frame, &"en", true)
	await _test_portrait_large_font(25)
	for n: int in [1, 13, 25]:
		await _test_icon_review(n)
	# Tablets (amendments 2026-11-22): upright and tall sideways.
	for frame: Vector2 in TABLET_FRAMES:
		for n: int in TABLET_LEVELS:
			await _test_tablet_level(n, frame)
	# The mistakes toggle keeps TrayLine on the narrowest tablet; Hebrew
	# mirrors the whole panel there.
	for n: int in PORTRAIT_MISTAKE_LEVELS:
		await _test_tablet_level(n, TABLET_FRAMES[0], &"en", true)
	for n: int in [10, 25]:
		await _test_tablet_level(n, TABLET_FRAMES[0], &"he")
	for frame: Vector2 in TALL_FRAMES:
		for n: int in TABLET_LEVELS:
			await _test_tall_level(n, frame)
	for scale: float in [1.0, 2.0]:
		await _test_tall_to_wide(scale)
	# The info strip shows all of itself unless the board's cell floor stops it.
	await _test_portrait_strip()
	# REVEAL (simpler start): what each level shows, and Tab never lands on
	# a hidden control.
	for frame: Vector2 in REVEAL_FRAMES:
		for n: int in REVEAL_LEVELS:
			await _test_reveal(n, frame)
	for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(390.0, 664.0)]:
		await _test_focus_walk(1, frame)
	# The level cue upright shows whole (spec 15.30, amendment 2026-11-25).
	await _test_portrait_cue()
	# Waiting Observers (spec 15.29): an unfed wave and a starved one.
	for n: int in WAITING_UNFED:
		for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]:
			for scale: float in [1.0, 2.0]:
				await _test_waiting(n, frame, scale, false)
				await _test_waiting(n, frame, scale, true)
		for frame: Vector2 in PORTRAIT_FRAMES:
			await _test_waiting(n, frame, 1.0, false)
			await _test_waiting(n, frame, 1.0, true)
	# Overlays upright: every tutorial step, the dialog and the HUD language
	# popup at both phone sizes, font scale 1.0 and 2.0.
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for frame: Vector2 in PORTRAIT_FRAMES:
			for n: int in range(1, count + 1):
				await _test_portrait_tutorial(n, frame, scale)
			await _test_portrait_dialog(frame, scale)
			await _test_portrait_popup(frame, scale)
	_settings.call("set_font_scale", 1.0)
	_finish()


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
		if not _real_save_path.is_empty():
			_saves.set("save_path", _real_save_path)
			_saves.call("load_from_disk")
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_check_no_errors("during the whole run")
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## A board inside a plain Control of `frame_size` (the board fills its parent).
func _make_board(n: int, frame_size: Vector2) -> Control:
	var frame: Control = Control.new()
	frame.name = "Frame"
	frame.position = Vector2.ZERO
	frame.size = frame_size
	root.add_child(frame)
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", {"level_number": n})
	frame.add_child(board)
	await _frames(3)
	board.call("close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(3)
	return board


func _free_board(board: Control) -> void:
	var frame: Node = board.get_parent() if board != null else null
	if frame != null and is_instance_valid(frame):
		frame.queue_free()
	await _frames(2)


func _hud(board: Control) -> Control:
	return board.get_node_or_null("HUD") as Control


func _part(hud: Control, node_name: String) -> Control:
	return hud.find_child(node_name, true, false) as Control


## REVEAL: the names of `names` that `level` shows (HudReveal.shown_controls()).
func _shown_names(names: Array[String], level: LevelData) -> Array[String]:
	var shown: Array[StringName] = HudReveal.shown_controls(level, false)
	var result: Array[String] = []
	for node_name: String in names:
		if not REVEAL_OF.has(node_name) or shown.has(REVEAL_OF[node_name]):
			result.append(node_name)
	return result


## REVEAL: whether the board's level shows the control with reveal id `id`.
func _revealed(board: Control, id: StringName) -> bool:
	return HudReveal.shown_controls(board.get("level") as LevelData, false).has(id)


## The fixed controls `board`'s level shows.
func _fixed(board: Control) -> Array[String]:
	return _shown_names(FIXED, board.get("level") as LevelData)


## REVEAL: every id of HudReveal.CONTROL_IDS the level does not show is not
## on screen (the tiles by their tray, the rest anywhere in the HUD).
func _check_hidden(board: Control, label: String, level: LevelData) -> void:
	var hud: Control = _any_hud(board)
	var shown: Array[StringName] = HudReveal.shown_controls(level, false)
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in HudReveal.CONTROL_IDS:
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null:
			wrong.append("%s missing" % id)
		elif node.is_visible_in_tree() != shown.has(id):
			# The Tutorial pill is also hidden on a level with no tutorial,
			# and ComboGoals while it has no goals: shown ids may be hidden.
			if not shown.has(id) or not (id == &"TutorialButton" or id == &"ComboGoals"):
				wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
	_check(wrong.is_empty(), "%s: the HUD shows exactly what HudReveal says %s" % [label, str(wrong)])


## Every essential control is visible and lies inside `bottom` and inside the
## visible part of the info block; the info block needs no scrolling.
func _check_fits(board: Control, label: String, bottom: float, level: LevelData) -> void:
	var hud: Control = _hud(board)
	var scroll: ScrollContainer = _part(hud, "InfoScroll") as ScrollContainer
	var info: Control = _part(hud, "Info")
	var content: float = info.get_combined_minimum_size().y
	_check(content <= scroll.size.y + 0.5, "%s: the info block fits without scrolling (needs %.0f of %.0f px)" % [label, content, scroll.size.y])
	var names: Array[String] = _shown_names(ESSENTIAL, level)
	if level.entropy_enabled:
		names.append("EntropyGauge")
	if not level.required_combos.is_empty():
		names.append("ComboGoals")
	var outside: PackedStringArray = PackedStringArray()
	var scroll_rect: Rect2 = scroll.get_global_rect()
	for node_name: String in names:
		var node: Control = _part(hud, node_name)
		if node == null or not node.is_visible_in_tree():
			outside.append("%s missing" % node_name)
			continue
		var rect: Rect2 = node.get_global_rect()
		if rect.end.y > bottom + 0.5 or rect.size.y < 1.0:
			outside.append("%s ends at %.0f" % [node_name, rect.end.y])
		elif rect.end.x > board.size.x + 0.5:
			outside.append("%s ends at x %.0f, right of the window (%.0f)" % [node_name, rect.end.x, board.size.x])
		elif not FIXED.has(node_name) and rect.end.y > scroll_rect.end.y + 0.5:
			outside.append("%s ends at %.0f, under the info block (%.0f)" % [node_name, rect.end.y, scroll_rect.end.y])
	_check(outside.is_empty(), "%s: every essential control is on screen %s" % [label, str(outside)])
	_check_hidden(board, label, level)
	_check_tutorial_pill(board, label)


## The Tutorial pill (spec 15.30): always visible on a level with a tutorial
## (never left out), at least 44 x 44, inside the window, named "Tutorial", next to Hint (right after it in the button row,
## or in the edit row), enabled while a wave is planned and disabled during
## the replay and at the end. In the compact landscape layout the button row
## and the edit row each stay one row, as they were before the pill. Right to
## left, a pill on Hint's line is drawn left of Hint.
func _check_tutorial_pill(board: Control, label: String) -> void:
	var hud: Control = _any_hud(board)
	var pill: Button = hud.get("tutorial_button") as Button if hud != null else null
	var hint: Button = hud.get("hint_button") as Button if hud != null else null
	if pill == null or hint == null:
		_check(false, "%s: the HUD has the Tutorial pill" % label)
		return
	_check_icon_buttons(board, label)
	var rect: Rect2 = pill.get_global_rect()
	var window: Rect2 = board.get_global_rect()
	_check(pill.is_visible_in_tree() and rect.size.x >= 43.5 and rect.size.y >= 43.5 and window.grow(0.5).encloses(rect) and HudIcons.icon_of(pill) == &"tutorial",
		"%s: the Tutorial pill is visible, at least 44 x 44, inside the window (%s)" % [label, str(rect)])
	var home: String = str(pill.get_parent().name)
	_check((pill.get_parent() == hint.get_parent() and pill.get_index() == hint.get_index() + 1) or home == "EditRow",
		"%s: the pill follows Hint or ends the edit row (%s)" % [label, home])
	var session: GameSession = board.get("session") as GameSession
	var planning: bool = session != null and not session.is_finished and not bool(board.call("is_replaying"))
	_check(pill.disabled != planning, "%s: the pill is %s" % [label, "enabled while planning" if planning else "disabled outside planning"])
	if bool(hud.call("is_compact")) and not bool(hud.call("is_portrait")) and float(_settings.get("font_scale")) < 1.05:
		var edit: Control = _part(hud, "EditRow")
		var row: Control = _part(hud, "ButtonRow")
		_check(edit.size.y <= 44.5 and row.size.y <= 44.5,
			"%s: with the pill the edit row (%.0f px) and the button row (%.0f px) stay one row" % [label, edit.size.y, row.size.y])
	var hint_rect: Rect2 = hint.get_global_rect()
	if pill.get_parent() == hint.get_parent() and absf(rect.position.y - hint_rect.position.y) < 0.5:
		var rtl: bool = pill.is_layout_rtl()
		_check((rect.position.x < hint_rect.position.x) == rtl, "%s: the pill is drawn %s of Hint" % [label, "left" if rtl else "right"])


## ICON BUTTONS (hud.gd, src/ui/hud_icons.gd): every icon button on screen
## is round (its width equals its height within 1 px), at least 44 x 44,
## inside the window, has no keycap on it, and, while key hints are shown,
## names its key in its tooltip.
func _check_icon_buttons(board: Control, label: String, reach: Rect2 = Rect2()) -> void:
	var hud: Control = _any_hud(board)
	# `reach`: the board's page where it scrolls (font scale above 1.0).
	var window: Rect2 = (reach if reach.has_area() else board.get_global_rect()).grow(0.5)
	var wrong: PackedStringArray = PackedStringArray()
	for key: String in ["rotate_button", "remove_button", "hint_button", "tutorial_button", "restart_button", "menu_button", "settings_button"]:
		var button: Button = hud.get(key) as Button
		if button == null or not button.is_visible_in_tree():
			continue  # REVEAL: not on this level
		var rect: Rect2 = button.get_global_rect()
		var fault: String = ""
		if not HudIcons.is_icon_only(button):
			fault = "no icon"
		elif rect.size.x < 43.5 or rect.size.y < 43.5:
			fault = "smaller than 44"
		elif absf(rect.size.x - rect.size.y) > 1.0:
			fault = "not round"
		elif not window.encloses(rect):
			fault = "outside"
		elif button.icon != null or not Keycap.key_of(button).is_empty():
			fault = "a keycap"
		elif button != hud.get("settings_button") and Keycap.hints_shown() and not KeyBindings.label(_action_of(hud, button)).is_empty() \
				and not button.tooltip_text.contains(KeyBindings.label(_action_of(hud, button))):
			fault = "no key in the tooltip"
		if not fault.is_empty():
			wrong.append("%s %s %s" % [button.name, fault, str(rect)])
	_check(wrong.is_empty(), "%s: the icon buttons are round, at least 44 x 44, inside the window, keyed in the tooltip %s" % [label, str(wrong)])


func _action_of(hud: Control, button: Button) -> StringName:
	if button == hud.get("rotate_button"):
		return &"rotate_operator"
	if button == hud.get("remove_button"):
		return &"remove_operator"
	if button == hud.get("tutorial_button"):
		return KeyBindings.TUTORIAL
	if button == hud.get("restart_button"):
		return KeyBindings.RESTART
	if button == hud.get("menu_button"):
		return KeyBindings.BACK
	return &"show_hint"


## Lines of a row: the distinct tops of its visible children.
func _row_line_count(row: Control) -> int:
	var tops: Array[int] = []
	for child: Node in row.get_children():
		var control: Control = child as Control
		if control != null and control.visible and not tops.has(roundi(control.position.y)):
			tops.append(roundi(control.position.y))
	return tops.size()


## Crowded rails (finding: the pill was hidden at 960x540 font 2.0 and in
## Dutch with the mistakes toggle): the pill stays visible, 44 px, inside the
## rail, the fixed controls fit, and no row has more lines than without it.
func _test_crowded_pill(n: int, frame: Vector2, scale: float, code: StringName, with_mistakes: bool) -> void:
	var where: String = "level %d %dx%d font %.1f %s%s" % [n, roundi(frame.x), roundi(frame.y), scale, code, " with mistakes" if with_mistakes else ""]
	_section("the Tutorial pill on a crowded rail: " + where)
	_settings.call("set_font_scale", scale)
	_settings.call("set_language", code)
	var board: Control = await _make_board(n, frame)
	var hud: Control = _hud(board)
	if with_mistakes:
		hud.call("set_mistakes_available", true, true)
	await _frames(3)
	var rows: Array[Control] = [_part(hud, "ButtonRow"), _part(hud, "EditRow")]
	var with_pill: Array[int] = [_row_line_count(rows[0]), _row_line_count(rows[1])]
	var pill: Button = hud.get("tutorial_button") as Button
	var panel: Rect2 = _part(hud, "Panel").get_global_rect()
	var rect: Rect2 = pill.get_global_rect()
	_check(pill.is_visible_in_tree() and rect.size.x >= 43.5 and rect.size.y >= 43.5 and panel.grow(0.5).encloses(rect),
		"%s: the pill is visible, at least 44 x 44 and inside the rail (%s in %s)" % [where, str(rect), str(panel)])
	var outside: PackedStringArray = PackedStringArray()
	for node_name: String in _fixed(board):
		var node: Control = _part(hud, node_name)
		if node == null or not node.is_visible_in_tree() or node.get_global_rect().end.y > frame.y + 0.5 or node.get_global_rect().end.x > frame.x + 0.5:
			outside.append(node_name)
	_check(outside.is_empty(), "%s: the fixed controls fit %s" % [where, str(outside)])
	hud.call("set_tutorial_available", false)
	await _frames(3)
	var without: Array[int] = [_row_line_count(rows[0]), _row_line_count(rows[1])]
	_check(with_pill[0] <= without[0] and with_pill[1] <= maxi(1, without[1]),
		"%s: the pill adds no line (button row %d vs %d, edit row %d vs %d)" % [where, with_pill[0], without[0], with_pill[1], without[1]])
	hud.call("set_tutorial_available", true)
	await _frames(1)
	_check_no_errors("with the pill on a crowded rail, " + where)
	await _free_board(board)
	_settings.call("set_language", &"en")
	_settings.call("set_font_scale", 1.0)


## The rewind buttons (spec 15.19): visible, 44 px targets inside the rail,
## big enough for the stamina, and in the row that costs no height: left of
## the Pulse button and no taller than it (`in_pulse_row`), or in the button
## row before Settings.
func _check_rewind(board: Control, label: String, in_pulse_row: bool, want_wide: bool) -> void:
	var hud: Control = _hud(board)
	var control: Control = hud.get("rewind_control") as Control
	var rewind: Button = _part(hud, "RewindButton") as Button
	var first: Button = _part(hud, "RewindFirstButton") as Button
	if control == null or rewind == null or first == null:
		_check(false, "%s: the HUD has the rewind buttons" % label)
		return
	if not _revealed(board, &"RewindControl"):
		# REVEAL: levels 1-4 show no rewind buttons (the key still works).
		_check(not control.is_visible_in_tree(), "%s: no rewind buttons before level %d" % [label, HudReveal.BY_LEVEL[&"RewindControl"]])
		return
	# REVEAL: with no wave timer nothing shares Pulse's compact row, so the
	# rewind buttons stay beside Pulse there too (Hud._place_rewind()).
	var beside_free: bool = false
	if not in_pulse_row and not _revealed(board, &"PulseTimer"):
		in_pulse_row = true
		beside_free = true
	var panel: Rect2 = _part(hud, "Panel").get_global_rect()
	var bad: PackedStringArray = PackedStringArray()
	for button: Button in [rewind, first]:
		var rect: Rect2 = button.get_global_rect()
		if not button.is_visible_in_tree() or rect.size.x < 43.5 or rect.size.y < 43.5:
			bad.append("%s is %s" % [button.name, str(rect.size)])
		elif rect.position.x < panel.position.x - 0.5 or rect.end.x > panel.end.x + 0.5 or rect.end.y > panel.end.y + 0.5:
			bad.append("%s at %s leaves the rail %s" % [button.name, str(rect), str(panel)])
	_check(bad.is_empty(), "%s: Rewind and To wave 1 are visible, at least 44 x 44 and inside the rail %s" % [label, str(bad)])
	var wide: bool = control.get("wide")
	var need: Vector2 = control.call("wide_size") if wide else control.call("narrow_size")
	_check(rewind.size.x >= need.x - 0.5 and rewind.size.y >= need.y - 0.5,
		"%s: the Rewind button holds its word and pips (%s, needs %s)" % [label, str(rewind.size), str(need)])
	var pulse: Control = _part(hud, "PulseButton")
	var settings: Control = hud.get("settings_button") as Control
	if in_pulse_row:
		_check(control.get_parent() == pulse.get_parent() and rewind.get_global_rect().end.x <= pulse.get_global_rect().position.x + 0.5
			and control.size.y <= pulse.size.y + 0.5 and absf(control.global_position.y - pulse.global_position.y) < 0.5,
			"%s: the rewind buttons sit left of the Pulse button and are no taller (%.0f of %.0f px)" % [label, control.size.y, pulse.size.y])
		if beside_free:
			# Moved beside Pulse because no timer shares its row: the word
			# shows exactly when the wide form fits beside Pulse's minimum
			# width and is no taller than Pulse (Hud._place_rewind()).
			var line: Control = pulse.get_parent() as Control
			var gap: float = float(line.get_theme_constant(&"separation"))
			var pulse_min: Vector2 = pulse.get_combined_minimum_size()
			var wide_need: Vector2 = control.call("wide_size")
			want_wide = float(control.call("wide_width")) + gap + pulse_min.x <= line.size.x + 0.5 and wide_need.y <= pulse_min.y + 0.5
		_check(wide == want_wide, "%s: the Rewind button %s the word" % [label, "shows" if want_wide else "leaves out"])
	else:
		var row: Control = _part(hud, "ButtonRow")
		_check(control.get_parent() == row and control.get_index() == settings.get_index() - 1 and row.size.y <= 44.5 and not wide,
			"%s: the rewind buttons are in the button row before Settings, one row (%.0f px)" % [label, row.size.y])
	_check(hud.call("last_focus") == settings and settings.get_index() == settings.get_parent().get_child_count() - 1,
		"%s: Settings is still the last control" % label)


## The rail's width, no OPERATORS title, and the level line's full or short
## form (style spec 3.3, 4.3 items 3 and 5).
func _check_rail(board: Control, label: String, n: int, level: LevelData, compact: bool) -> void:
	var hud: Control = _hud(board)
	var panel: Control = _part(hud, "Panel")
	var want: float = UiStyle.COMPACT_RAIL_MIN if compact else UiStyle.SIZE_RAIL
	_check(absf(panel.size.x - want) < 0.5, "%s: the rail is %.0f px wide (%.0f)" % [label, want, panel.size.x])
	var title: Control = _part(hud, "OperatorsTitle")
	var tray: Control = _part(hud, "OperatorTray")
	_check(title == null and tray != null and tray.accessibility_name == "Operators",
		"%s: no OPERATORS title; the tray is named 'Operators' for screen readers" % label)
	# godot-aria mirrors buttons only, so the group name rides on the first
	# tray button's description on the web (AriaSupport.described()).
	var tray_buttons: Array[Node] = []
	if tray != null:
		# REVEAL: only the tiles the level offers are shown and described.
		tray_buttons = tray.find_children("*", "Button", true, false).filter(
			func(node: Node) -> bool: return (node as Control).visible)
	var first_ok: bool = not tray_buttons.is_empty() and AriaSupport.described(tray_buttons[0] as Control).begins_with("Operators: ")
	var rest_ok: bool = true
	for i: int in range(1, tray_buttons.size()):
		rest_ok = rest_ok and not AriaSupport.described(tray_buttons[i] as Control).begins_with("Operators")
	_check(first_ok and rest_ok, "%s: on the web the first tray button is described 'Operators: ...', the others are not" % label)
	# Desktop too: the description itself carries the group name (a desktop
	# screen reader may not announce the container), and the web layer does
	# not add it twice.
	var raw_ok: bool = not tray_buttons.is_empty() and (tray_buttons[0] as Control).accessibility_description.begins_with("Operators: ")
	var once: bool = not tray_buttons.is_empty() and not AriaSupport.described(tray_buttons[0] as Control).begins_with("Operators: Operators")
	_check(raw_ok and once, "%s: the first tray button's own description starts 'Operators: ', once" % label)
	# A container that only names itself (a dialog, a panel) does not opt in
	# with AriaSupport.GROUP_META, so its first button is not prefixed.
	var named := VBoxContainer.new()
	named.accessibility_name = "Some dialog"
	var inner := Button.new()
	inner.accessibility_description = "Does a thing."
	named.add_child(inner)
	_check(AriaSupport.described(inner) == "Does a thing.",
		"%s: a named container without GROUP_META does not prefix its first button" % label)
	named.free()
	var line: Label = _part(hud, "LevelLabel") as Label
	var full: String = "Level %d: %s" % [n, level.name]
	var face: Font = line.get_theme_font(&"font")
	var px: int = line.get_theme_font_size(&"font_size")
	var fits: bool = face.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= line.size.x + 0.5
	var shown: String = full if fits else "Lv %d: %s" % [n, level.name]
	_check(line.text == shown and line.accessibility_name.begins_with(full) and line.tooltip_text.begins_with(shown),
		"%s: the level line says '%s' (fits: %s), its accessible name the full title, its tooltip the uncut line" % [label, line.text, fits])
	_check(LayoutMeasurer.label_cut(line) == 0.0,
		"%s: the level line is never cut without its whole text in the tooltip (layout measurer)" % label)
	if n == 25:
		var saved: String = line.text
		var long_name: String = "A Level Name Far Too Long For One Line Of The Rail"
		hud.call("set_level_title", n, long_name, "Test")
		_check(line.text == "Lv %d: %s" % [n, long_name] and line.accessibility_name.begins_with("Level %d: %s" % [n, long_name]),
			"%s: a name too long for the rail uses 'Lv %d' on screen, 'Level %d' for screen readers" % [label, n, n])
		_check(line.tooltip_text == "Lv %d: %s\nTest" % [n, long_name] and LayoutMeasurer.label_cut(line) == 0.0,
			"%s: the elided long name is whole in the tooltip, with the world" % label)
		hud.call("set_level_title", n, level.name, "")
		_check(line.text == saved, "%s: the level line goes back to '%s'" % [label, saved])


## One wave / turn readout and one per-source wave list.
func _check_one_readout(board: Control, label: String, caption: String) -> void:
	var hud: Control = _hud(board)
	var indicators: Array[Node] = hud.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node.get_script() == WaveIndicator)
	var previews: Array[Node] = hud.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node.get_script() == WavePreview)
	var extra: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Label", true, false):
		var text: String = (node as Label).text
		if text.begins_with("Turn ") or text.to_upper() == "NEXT WAVE" or text.begins_with("Wave "):
			extra.append(text)
	_check(indicators.size() == 1 and previews.size() == 1 and extra.is_empty() and _part(hud, "TurnLabel") == null,
		"%s: one wave readout, one wave list, no other turn or wave label %s" % [label, str(extra)])
	var indicator: WaveIndicator = hud.get("wave_indicator") as WaveIndicator
	var preview: WavePreview = hud.get("wave_preview") as WavePreview
	_check(indicator.caption_text() == caption and preview.accessibility_name.begins_with(caption),
		"%s: the heading says '%s' and the wave list reads '%s'" % [label, indicator.caption_text(), preview.accessibility_name.left(48)])


func _check_score_marks(board: Control, label: String, level: LevelData) -> void:
	var score: ScoreDisplay = _hud(board).get("score_display") as ScoreDisplay
	var marks: PackedStringArray = score.star_marks()
	var stars: Control = score.get_node_or_null("Stars") as Control
	_check(marks.size() == 3 and marks[0] == "win" and marks[1].replace(",", "") == str(level.star_2)
		and marks[2].replace(",", "") == str(level.star_3) and stars != null and stars.size.x > 40.0 and stars.size.y > 20.0,
		"%s: star marks %s under the stars" % [label, str(marks)])
	_check(score.accessibility_description.contains("%d points" % level.star_2) and score.accessibility_description.contains("%d points" % level.star_3),
		"%s: the marks are in the accessible description" % label)


## The ScoreDisplay keeps its height when a combo multiplier and a gain
## appear (the worst case: a large score, "x9 combo", a five-digit gain).
func _check_score_height(board: Control, label: String) -> void:
	var score: ScoreDisplay = _hud(board).get("score_display") as ScoreDisplay
	var plain: float = score.get_combined_minimum_size().y
	var before: int = score.get_score()
	score.set_score(99999)
	score.set_multiplier(9)
	score.set_gain_text("+99999")
	var with_combo: float = score.get_combined_minimum_size().y
	score.set_multiplier(1)
	score.set_gain_text("")
	score.set_score(before)
	_check(is_equal_approx(plain, with_combo), "%s: the score keeps its height with a combo shown (%.0f / %.0f px)" % [label, plain, with_combo])


## The banner after wave `wave` (1-based) names the wave and never says
## "Turn"; the status line does not repeat it.
func _check_banner(board: Control, label: String, wave: int) -> void:
	var banner: Label = board.get("_banner_label") as Label
	var text: String = banner.text if banner != null else ""
	var status: Label = _part(_hud(board), "Status") as Label
	var status_text: String = status.text.strip_edges() if status != null else ""
	_check(text.begins_with("Wave %d: +" % wave) and not text.contains("Turn") and not status_text.is_empty() and not text.contains(status_text),
		"%s: the banner says '%s', the status '%s'" % [label, text.replace("\n", " | "), status_text])


func _check_combos(board: Control, label: String, level: LevelData, expect_done: bool) -> void:
	var goals: ComboGoals = _hud(board).get("combo_goals") as ComboGoals
	if level.required_combos.is_empty():
		_check(not goals.visible, "%s: no required combo, ComboGoals hidden" % label)
		return
	var all_listed: bool = goals.visible and goals.goals == level.required_combos
	var state_ok: bool = true
	for combo_id: StringName in level.required_combos:
		state_ok = state_ok and goals.is_done(combo_id) == expect_done \
			and goals.accessibility_name.contains("%s, %s" % [GameTypes.combo_name(combo_id), "done" if expect_done else "not done yet"])
	_check(all_listed and state_ok and goals.focus_mode == Control.FOCUS_ALL and not goals.accessibility_description.is_empty(),
		"%s: required combos %s shown as %s ('%s')" % [label, str(level.required_combos), "done" if expect_done else "not done", goals.accessibility_name])


# ----------------------------------------------------------------------------
# Tests
# ----------------------------------------------------------------------------

func _test_level(n: int, frame: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var bottom: float = frame.y
	var compact: bool = frame.y < 719.5
	_section("level %d at %s" % [n, at])
	var board: Control = await _make_board(n, frame)
	var session: GameSession = board.get("session") as GameSession
	var level: LevelData = board.get("level") as LevelData
	if session == null or level == null or _hud(board) == null:
		_check(false, "level %d: board, session and HUD exist" % n)
		await _free_board(board)
		return
	var label: String = "level %d plan" % n if not compact else "level %d %s plan" % [n, at]
	_check_one_readout(board, label, "Next wave")
	_check_fits(board, label, bottom, level)
	_check_rail(board, label, n, level, compact)
	_check_rewind(board, label, not compact, not compact)
	if compact:
		_check_compact(board, label, level)
	_check_score_marks(board, label, level)
	_check_combos(board, label, level, false)

	_check_score_height(board, label)
	if compact:
		await _check_long_status(board, label, bottom, level)

	# Every wave: planning, mid-replay, and the planning right after the
	# replay. play_solution_step() refreshes the HUD from the session, which
	# clears the combo multiplier and gain, so the after-replay checks run
	# before it, as the player sees that state.
	var wave: int = 0
	while not session.is_finished and wave < 40:
		wave += 1
		if wave > 1:
			label = "level %d%s wave %d plan" % [n, " " + at if compact else "", wave]
			_check_fits(board, label + " (after the replay)", bottom, level)
			_check_one_readout(board, label + " (after the replay)", "Next wave")
			_check_banner(board, label, wave - 1)
		board.call("play_solution_step")
		await _frames(1)
		if wave > 1:
			_check_fits(board, label, bottom, level)
		board.call("start_pulse")
		await _frames(4)
		label = "level %d%s wave %d replay" % [n, " " + at if compact else "", wave]
		_check(bool(board.call("is_replaying")), "%s: the replay runs" % label)
		_check_one_readout(board, label, "This wave")
		_check_fits(board, label, bottom, level)
		if wave == 1:
			_check_rewind(board, label, not compact, not compact)
		board.call("skip_replay")
		await _frames(2)
	_check(session.outcome == GameTypes.OUTCOME_WIN, "level %d: the stored solution wins" % n)
	_check_combos(board, "level %d won" % n, level, true)
	var preview: WavePreview = _hud(board).get("wave_preview") as WavePreview
	_check(preview.accessibility_name == "No more waves.", "level %d: the wave list says '%s' at the end" % [n, preview.accessibility_name])
	if compact:
		_check_compact(board, "level %d %s won" % [n, at], level)
	_check_rewind(board, "level %d %s won" % [n, at], not compact, not compact)
	_check_no_errors("on level %d at %s" % [n, at])
	await _free_board(board)


## The longest status message the board shows while planning (a placement)
## takes the compact status line's two lines where the info block has room,
## and never makes the info block scroll.
func _check_long_status(board: Control, label: String, bottom: float, level: LevelData) -> void:
	var hud: Control = _hud(board)
	var status: Label = _part(hud, "Status") as Label
	var saved: String = status.text
	hud.call("set_status", "Prism placed on row 12, column 12, facing right. 9 left. Tap it or press R to rotate.")
	await _frames(2)
	var shown: int = status.get_visible_line_count()
	_check(shown >= 1 and shown <= 2, "%s: a placement message takes one or two lines (%d)" % [label, shown])
	_long_status_runs += 1
	if shown == 2:
		_long_status_two_lines += 1
	_check_fits(board, "%s with a long status" % label, bottom, level)
	hud.call("set_status", saved)
	await _frames(1)


## The compact layout's own rules: HUD buttons at least 44 x 44, grid cells
## at least 44 px and left of the rail, the status line at most two lines,
## and the button row one row.
func _check_compact(board: Control, label: String, level: LevelData) -> void:
	var hud: Control = _hud(board)
	_check(bool(hud.call("is_compact")), "%s: the HUD uses its compact layout" % label)
	var small: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.is_visible_in_tree() and (button.size.x < 43.5 or button.size.y < 43.5):
			small.append("%s %s" % [button.name, str(button.size)])
	_check(small.is_empty(), "%s: every HUD button is at least 44 x 44 %s" % [label, str(small)])
	var panel: Control = _part(hud, "Panel")
	var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	var last: Rect2 = board.call("get_cell_rect", level.grid_size - Vector2i.ONE)
	_check(first.size.x >= 43.5 and first.position.x >= -0.5 and first.position.y >= -0.5
		and last.end.x <= panel.get_global_rect().position.x + 0.5 and last.end.y <= board.size.y + 0.5,
		"%s: %.0f px cells, the grid ends at %s left of the rail at %.0f" % [label, first.size.x, str(last.end), panel.get_global_rect().position.x])
	var status: Label = _part(hud, "Status") as Label
	var line: float = status.get_theme_font(&"font").get_height(status.get_theme_font_size(&"font_size"))
	_check(status.size.y <= line * 2.5 + 0.5 and status.tooltip_text == status.text,
		"%s: the status line is at most two lines (%.0f px), its tooltip is the full text" % [label, status.size.y])
	var row: Control = _part(hud, "ButtonRow")
	_check(row.size.y <= 44.5, "%s: the button row is one row (%.0f px)" % [label, row.size.y])


## 960x540 after "Retry and show my mistakes": the mistakes toggle is in the
## edit row, both rows stay one row, and the info block still fits.
func _test_compact_mistakes(n: int) -> void:
	_section("level %d at 960x540 with the mistakes toggle" % n)
	var board: Control = await _make_board(n, Vector2(960.0, 540.0))
	var hud: Control = _hud(board)
	hud.call("set_mistakes_available", true, true)
	await _frames(3)
	var toggle: Button = hud.get("mistakes_button") as Button
	var edit_row: Control = _part(hud, "EditRow")
	_check(toggle.is_visible_in_tree() and toggle.get_parent() == edit_row, "level %d 960x540: the mistakes toggle is in the edit row" % n)
	_check(edit_row.size.y <= 44.5 and _part(hud, "ButtonRow").size.y <= 44.5,
		"level %d 960x540: the edit row (%.0f px) and the button row stay one row" % [n, edit_row.size.y])
	var lines_before: Array[int] = [_row_line_count(_part(hud, "ButtonRow")), _row_line_count(edit_row)]
	var width_before: float = toggle.size.x
	hud.call("set_mistakes_available", true, false)
	await _frames(3)
	_check(absf(toggle.size.x - width_before) < 0.5 and _row_line_count(_part(hud, "ButtonRow")) == lines_before[0] and _row_line_count(edit_row) == lines_before[1],
		"level %d 960x540: the toggle's label change keeps its width (%.0f -> %.0f) and the rows' lines" % [n, width_before, toggle.size.x])
	hud.call("set_mistakes_available", true, true)
	await _frames(3)
	_check_fits(board, "level %d 960x540 with the mistakes toggle" % n, 540.0, board.get("level") as LevelData)
	_check_rewind(board, "level %d 960x540 with the mistakes toggle" % n, false, false)
	_check_compact(board, "level %d 960x540 with the mistakes toggle" % n, board.get("level") as LevelData)
	_check_no_errors("with the mistakes toggle at 960x540")
	await _free_board(board)


## A 1024x600 frame: scrolling the info block is allowed there, but the
## controls under it must fit and the info block must reach its end.
func _test_small_frame(n: int) -> void:
	_section("level %d at 1024x600" % n)
	var board: Control = await _make_board(n, Vector2(1024.0, 600.0))
	var hud: Control = _hud(board)
	var outside: PackedStringArray = PackedStringArray()
	for node_name: String in _fixed(board):
		var node: Control = _part(hud, node_name)
		if node == null or not node.is_visible_in_tree() or node.get_global_rect().end.y > 600.5:
			outside.append(node_name)
	_check(outside.is_empty(), "level %d 1024x600: tray, Rotate / Remove, timer, Pulse, rewind and buttons fit %s" % [n, str(outside)])
	_check_rewind(board, "level %d 1024x600" % n, false, false)
	var scroll: ScrollContainer = _part(hud, "InfoScroll") as ScrollContainer
	_check(scroll.size.y > 100.0, "level %d 1024x600: the info block keeps %.0f px" % [n, scroll.size.y])
	scroll.scroll_vertical = 100000
	await _frames(2)
	var status: Control = _part(hud, "Status")
	_check(status.get_global_rect().end.y <= scroll.get_global_rect().end.y + 0.5,
		"level %d 1024x600: scrolled to its end, the status line is visible" % n)
	var panel: Control = _part(hud, "Panel")
	var last_cell: Rect2 = board.call("get_cell_rect", (board.get("level") as LevelData).grid_size - Vector2i.ONE)
	_check(last_cell.end.x <= panel.get_global_rect().position.x + 0.5 and last_cell.end.y <= 600.5,
		"level %d 1024x600: the grid stays left of the HUD (%s)" % [n, str(last_cell)])
	_check_no_errors("at 1024x600 on level %d" % n)
	await _free_board(board)


## Font scale 2.0 at 1280x720: the controls fit, the info block keeps room,
## scrolls, and follows the focus.
func _test_large_font(n: int, frame: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var where: String = "level %d %s" % [n, at]
	_section("level %d at font scale 2.0, %s" % [n, at])
	_settings.call("set_font_scale", 2.0)
	var board: Control = await _make_board(n, frame)
	var hud: Control = _hud(board)
	var scroll: ScrollContainer = _part(hud, "InfoScroll") as ScrollContainer
	_check(scroll.follow_focus, "%s font 2.0: the info block follows the focus" % where)
	var outside: PackedStringArray = PackedStringArray()
	for node_name: String in _fixed(board):
		var node: Control = _part(hud, node_name)
		if node == null or not node.is_visible_in_tree() or node.get_global_rect().end.y > frame.y + 0.5 or node.get_global_rect().end.x > frame.x + 0.5:
			outside.append(node_name)
	_check(outside.is_empty(), "%s font 2.0: tray, Rotate / Remove, timer, Pulse, rewind and buttons fit %s" % [where, str(outside)])
	_check_rewind(board, "%s font 2.0" % where, true, false)
	# Compact frames keep the rail narrow so grid cells stay 44 px (spec 15.16);
	# the info block then scrolls and must still show two lines of its text.
	var least_info: float = 200.0 if frame.y > 700.0 else 2.0 * float(ThemePalette.font_size(13)) + 4.0
	_check(scroll.size.y >= least_info, "%s font 2.0: the info block keeps %.0f px (needs %.0f)" % [where, scroll.size.y, least_info])
	if frame.y < 700.0:
		var cell: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
		_check(cell.size.x >= 43.5, "%s font 2.0: grid cells stay 44 px (%.0f px)" % [where, cell.size.x])
	var zones: Control = _part(hud, "ZoneProgress")
	zones.grab_focus()
	await _frames(3)
	var rect: Rect2 = zones.get_global_rect()
	var view: Rect2 = scroll.get_global_rect()
	_check(rect.position.y >= view.position.y - 0.5 and rect.end.y <= view.end.y + 0.5,
		"%s font 2.0: focus on the collectors scrolls them into view (%.0f..%.0f in %.0f..%.0f)" % [where, rect.position.y, rect.end.y, view.position.y, view.end.y])
	var line: Label = _part(hud, "LevelLabel") as Label
	var full: String = "Level %d: %s" % [n, (board.get("level") as LevelData).name]
	_check(line.accessibility_name.begins_with(full) and line.tooltip_text.begins_with(line.text) and LayoutMeasurer.label_cut(line) == 0.0,
		"%s font 2.0: the level line '%s' is whole in its tooltip, full in its accessible name" % [where, line.text])
	_check_no_errors("at font scale 2.0 on level %d at %s" % [n, at])
	var panel: Control = _part(hud, "Panel")
	# 1280x720: exactly SIZE_RAIL_MAX. Compact: at least COMPACT_RAIL_MIN (a
	# few px more when its buttons need them), never past SIZE_RAIL_MAX.
	var rail_ok: bool = absf(panel.size.x - UiStyle.SIZE_RAIL_MAX) < 0.5
	if frame.y < 700.0:
		rail_ok = panel.size.x >= UiStyle.COMPACT_RAIL_MIN - 0.5 and panel.size.x <= UiStyle.SIZE_RAIL_MAX + 0.5
	_check(rail_ok, "%s font 2.0: the rail is %s (%.0f px)" % [where, "COMPACT_RAIL_MIN to SIZE_RAIL_MAX" if frame.y < 700.0 else "SIZE_RAIL_MAX", panel.size.x])
	var last_cell: Rect2 = board.call("get_cell_rect", (board.get("level") as LevelData).grid_size - Vector2i.ONE)
	_check(panel.get_global_rect().end.x <= frame.x + 0.5 and last_cell.end.x <= panel.get_global_rect().position.x + 0.5,
		"level %d %s font 2.0: the rail stays on screen (ends at %.0f) and the grid left of it" % [n, at, panel.get_global_rect().end.x])
	await _free_board(board)
	_settings.call("set_font_scale", 1.0)


## The replay at 960x540 and font scale 2.0 in language `code` (spec 15.22):
## the Pulse button's replay label ("Skip", with the Space keycap only when
## it fits) and the rewind buttons beside it fit the rail, the rail stays
## inside the window, the fixed controls stay on screen, and a label without
## its keycap still names the keys in its description and tooltip. After the
## replay the planning row is back as it was.
func _test_replay_fit(n: int, code: StringName) -> void:
	var where: String = "level %d 960x540 font 2.0 %s replay" % [n, code]
	_section(where)
	_settings.call("set_font_scale", 2.0)
	_settings.call("set_language", code)
	var frame: Vector2 = Vector2(960.0, 540.0)
	var board: Control = await _make_board(n, frame)
	var hud: Control = _hud(board)
	var control: Control = hud.get("rewind_control") as Control
	var plan_home: Node = control.get_parent()
	board.call("play_solution_step")
	await _frames(1)
	board.call("start_pulse")
	await _frames(4)
	_check(bool(board.call("is_replaying")), "%s: the replay runs" % where)
	var pulse: Button = _part(hud, "PulseButton") as Button
	var line: Control = pulse.get_parent() as Control
	var panel: Rect2 = _part(hud, "Panel").get_global_rect()
	# The board's own rect: right to left, the frame may sit elsewhere in the
	# root viewport, so the window is the board, not 0..960.
	var window: Rect2 = board.get_global_rect()
	_check(panel.position.x >= window.position.x - 0.5 and panel.end.x <= window.end.x + 0.5,
		"%s: the rail stays inside the window (%.0f..%.0f in %.0f..%.0f)" % [where, panel.position.x, panel.end.x, window.position.x, window.end.x])
	_check(line.get_combined_minimum_size().x <= line.size.x + 0.5 and pulse.get_global_rect().end.x <= panel.end.x + 0.5,
		"%s: the Pulse row needs %.0f of %.0f px" % [where, line.get_combined_minimum_size().x, line.size.x])
	var outside: PackedStringArray = PackedStringArray()
	for node_name: String in _fixed(board):
		var node: Control = _part(hud, node_name)
		if node == null or not node.is_visible_in_tree():
			outside.append("%s missing" % node_name)
			continue
		var rect: Rect2 = node.get_global_rect()
		if rect.end.y > window.end.y + 0.5 or rect.position.x < panel.position.x - 0.5 or rect.end.x > panel.end.x + 0.5:
			outside.append("%s at %s" % [node_name, str(rect)])
	_check(outside.is_empty(), "%s: tray, Rotate / Remove, timer, Pulse, rewind and buttons fit the rail %s" % [where, str(outside)])
	_check(HudIcons.icon_of(pulse) == &"skip" and Keycap.key_of(pulse).is_empty(),
		"%s: Pulse shows the skip sign and no keycap during the replay" % where)
	_check(pulse.accessibility_description.contains(I18n.t("Shortcut: %s.").get_slice("%s", 0)) and not pulse.tooltip_text.is_empty(),
		"%s: the description still names the keys ('%s')" % [where, pulse.accessibility_description])
	board.call("skip_replay")
	await _frames(3)
	_check(control.get_parent() == plan_home and HudIcons.icon_of(pulse) == &"play",
		"%s: after the replay the rewind buttons are back in %s and Pulse shows its play sign" % [where, plan_home.name])
	_check_no_errors(where)
	await _free_board(board)
	_settings.call("set_language", I18n.ENGLISH)
	_settings.call("set_font_scale", 1.0)


## Every step of level `n`'s tutorial on `frame` at font scale `scale`: the
## panel and its buttons lie inside the frame (spec 15.16).
func _test_tutorial_fit(n: int, frame: Vector2, scale: float) -> void:
	var holder: Control = Control.new()
	holder.name = "Frame"
	holder.size = frame
	root.add_child(holder)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": n})
	holder.add_child(board)
	await _frames(4)
	# Spec 15.30: tutorials are closed by default; open it as the Tutorial
	# key does, so every level keeps its fit coverage.
	if not bool(board.call("is_tutorial_open")):
		board.call("open_tutorial")
		await _frames(2)
	_check(bool(board.call("is_tutorial_open")), "level %d: the tutorial opens" % n)
	if not bool(board.call("is_tutorial_open")):
		await _free_board(board)
		return
	var where: String = "level %d tutorial %dx%d font %.1f" % [n, roundi(frame.x), roundi(frame.y), scale]
	var tutorial: Control = board.call("get_tutorial")
	var total: int = (board.get("level") as LevelData).tutorial.steps.size()
	var outside: PackedStringArray = PackedStringArray()
	var short: PackedStringArray = PackedStringArray()
	for step: int in total:
		await _frames(3)
		var parts: Array[Control] = [tutorial.find_child("Panel", true, false) as Control]
		for button_name: String in ["SkipButton", "BackButton", "ReplayButton", "NextButton"]:
			parts.append(tutorial.find_child(button_name, true, false) as Control)
		for part: Control in parts:
			if part == null or not part.is_visible_in_tree():
				continue
			var rect: Rect2 = part.get_global_rect()
			if rect.position.x < -0.5 or rect.position.y < -0.5 or rect.end.x > frame.x + 0.5 or rect.end.y > frame.y + 0.5:
				outside.append("step %d %s %s" % [step + 1, part.name, str(rect)])
		var next: Control = tutorial.find_child("NextButton", true, false) as Control
		if next.size.y < 43.5:
			short.append("step %d %.0f" % [step + 1, next.size.y])
		tutorial.call("next")
	_check(outside.is_empty(), "%s: every step's panel and buttons fit %s" % [where, str(outside)])
	_check(short.is_empty(), "%s: Next is at least 44 px tall %s" % [where, str(short)])
	_check_no_errors(where)
	await _free_board(board)


# ----------------------------------------------------------------------------
# Portrait (spec 15.25)
# ----------------------------------------------------------------------------

## A portrait board: the form is set before the board is built (as Main does)
## and put back by _free_portrait_board().
func _make_portrait_board(n: int, frame: Vector2) -> Control:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	return await _make_board(n, frame)


func _free_portrait_board(board: Control) -> void:
	await _free_board(board)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The HUD wherever it is (a PageScroll moves it under the board's page).
func _any_hud(board: Control) -> Control:
	return board.find_child("HUD", true, false) as Control


## True when `node` lies under a ScrollContainer below `top` (exclusive).
func _scroll_between(node: Node, top: Node) -> ScrollContainer:
	var at: Node = node.get_parent()
	while at != null and at != top:
		if at is ScrollContainer:
			return at as ScrollContainer
		at = at.get_parent()
	return null


## "strip", "grid", "panel" or "other" for a focusable control of the board.
func _region_of(control: Control, hud: Control, board: Control) -> String:
	var strip: Node = hud.get_node_or_null("InfoStrip")
	var panel: Node = hud.get_node_or_null("ControlPanel")
	if strip != null and strip.is_ancestor_of(control):
		return "strip"
	if panel != null and panel.is_ancestor_of(control):
		return "panel"
	if control.get_parent() != null and control.get_parent().name == "GridContainer" and board.is_ancestor_of(control):
		return "grid"
	return "other:%s" % control.name


## The Tab order (spec 15.25): strip -> grid -> control panel, Settings last,
## then back to the strip.
func _check_portrait_tab_order(board: Control, label: String) -> void:
	var hud: Control = _any_hud(board)
	var start: Control = hud.call("info_first_focus") as Control
	var settings: Control = hud.get("settings_button") as Control
	var regions: PackedStringArray = PackedStringArray()
	var before_start: Control = null
	var at: Control = start
	var steps: int = 0
	while steps < 400:
		steps += 1
		var region: String = _region_of(at, hud, board)
		if regions.is_empty() or regions[regions.size() - 1] != region:
			regions.append(region)
		var next: Control = at.find_next_valid_focus()
		if next == null or next == start:
			before_start = at
			break
		at = next
	_check(regions == PackedStringArray(["strip", "grid", "panel"]) and before_start == settings,
		"%s: Tab runs %s, last %s" % [label, " -> ".join(regions), before_start.name if before_start != null else "none"])


## The portrait board's own rules (see the header) at one moment.
func _check_portrait(board: Control, label: String, n: int, frame: Vector2, rtl: bool) -> void:
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var strip: Control = hud.get_node_or_null("InfoStrip") as Control
	var panel: Control = hud.get_node_or_null("ControlPanel") as Control
	_check(strip is ScrollContainer and panel is PanelContainer and hud.get_node_or_null("Panel") == null,
		"%s: the HUD is an InfoStrip and a ControlPanel, no rail" % label)
	_check_hidden(board, label, level)
	if strip == null or panel == null:
		return
	var strip_rect: Rect2 = strip.get_global_rect()
	var panel_rect: Rect2 = panel.get_global_rect()
	var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	var last: Rect2 = board.call("get_cell_rect", level.grid_size - Vector2i.ONE)
	_check(first.position.y >= strip_rect.end.y - 0.5 and last.end.y <= panel_rect.position.y + 0.5,
		"%s: the grid (%.0f..%.0f) lies between the strip (ends %.0f) and the panel (starts %.0f)" % [label, first.position.y, last.end.y, strip_rect.end.y, panel_rect.position.y])
	# The board's own rect is the window: right to left, the test's frame may
	# sit elsewhere in the root viewport (as in _test_replay_fit()).
	var window: Rect2 = board.get_global_rect()
	_check(window.size.is_equal_approx(frame), "%s: the board fills the %s window (%s)" % [label, str(frame), str(window.size)])
	_check(first.position.x >= window.position.x - 0.5 and last.end.x <= window.end.x + 0.5 and first.position.x < last.position.x,
		"%s: the grid lies inside the width, left to right (%.0f..%.0f of %s)" % [label, first.position.x, last.end.x, str(window)])
	_check(panel_rect.end.y <= window.end.y + 0.5 and panel_rect.position.x >= window.position.x - 0.5 and panel_rect.end.x <= window.end.x + 0.5
		and strip_rect.position.y >= window.position.y - 0.5 and strip_rect.position.x >= window.position.x - 0.5 and strip_rect.end.x <= window.end.x + 0.5,
		"%s: strip %s and panel %s lie inside the window %s" % [label, str(strip_rect), str(panel_rect), str(window)])
	_check(board.find_child("PageScroll", true, false) == null, "%s: no page scroll at font scale 1.0" % label)
	var least: float = 24.0
	if frame.x > 380.0:
		least = 44.0 if n <= 12 else 28.0
	_check(first.size.x >= least - 0.5, "%s: %.0f px cells (at least %.0f)" % [label, first.size.x, least])
	# Pulse: the bottom right control of the panel (bottom left right to left).
	var pulse: Control = hud.get("pulse_button") as Control
	var pulse_rect: Rect2 = pulse.get_global_rect()
	var box: StyleBox = panel.get_theme_stylebox(&"panel")
	var inner: Rect2 = Rect2(panel_rect.position + Vector2(box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP)),
		panel_rect.size - box.get_minimum_size())
	var at_side: bool = absf(pulse_rect.position.x - inner.position.x) < 1.0 if rtl else absf(pulse_rect.end.x - inner.end.x) < 1.0
	# The key line (KEY LINE in hud.gd), where shown, is the panel's last
	# row, under Pulse's row: Pulse ends one gap above it.
	var rows_end: float = inner.end.y
	var key_line: Control = hud.get("key_line") as Control
	if key_line != null and key_line.is_visible_in_tree():
		var key_rect: Rect2 = key_line.get_global_rect()
		_check(absf(key_rect.end.y - inner.end.y) < 1.0 and key_rect.position.y >= pulse_rect.end.y - 0.5,
			"%s: the key line %s is the panel's last row, under Pulse (%s)" % [label, str(key_rect), str(inner)])
		rows_end = key_rect.position.y - float(UiStyle.COMPACT_GAP)
	_check(at_side and absf(pulse_rect.end.y - rows_end) < 1.0,
		"%s: Pulse %s sits at the panel's bottom %s (%s)" % [label, str(pulse_rect), "left" if rtl else "right", str(inner)])
	var widest: float = 0.0
	var tallest: float = 0.0
	# Pulse without its word (ICON BUTTONS in hud.gd) is outsized by the
	# mistakes toggle's words alone; it stays larger than every icon button.
	var pulse_bare: bool = HudIcons.word_of(pulse).is_empty()
	for node: Node in panel.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if pulse_bare and button == hud.get("mistakes_button"):
			continue
		if button != pulse and button.is_visible_in_tree():
			widest = maxf(widest, button.size.x)
			tallest = maxf(tallest, button.size.y)
	_check(pulse_rect.size.x * pulse_rect.size.y >= widest * 44.0 - 0.5 and pulse_rect.size.y >= tallest - 0.5,
		"%s: Pulse (%s) is the largest button" % [label, str(pulse_rect.size)])
	var status: Control = hud.find_child("Status", true, false) as Control
	_check(status != null and status.is_visible_in_tree() and panel.is_ancestor_of(status)
		and status.get_global_rect().end.y <= panel_rect.end.y + 0.5 and status.size.y >= 12.0,
		"%s: the status line is visible in the panel" % label)
	var small: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.is_visible_in_tree() and (button.size.x < 43.5 or button.size.y < 43.5):
			small.append("%s %s" % [button.name, str(button.size)])
	_check(small.is_empty(), "%s: every HUD button is at least 44 x 44 %s" % [label, str(small)])
	var outside: PackedStringArray = PackedStringArray()
	for node: Node in panel.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and control.size.x > 0.0 and not panel_rect.grow(0.5).encloses(control.get_global_rect()):
			outside.append("%s %s" % [control.name, str(control.get_global_rect())])
	_check(outside.is_empty(), "%s: everything in the panel lies inside it %s" % [label, str(outside.slice(0, 3))])
	for node_name: String in ["LevelLabel", "WaveIndicator"]:
		var part: Control = strip.find_child(node_name, true, false) as Control
		var rect: Rect2 = part.get_global_rect() if part != null else Rect2()
		_check(part != null and part.is_visible_in_tree() and rect.size.y >= 12.0 and strip_rect.grow(0.5).encloses(rect),
			"%s: the strip shows %s (%s in %s)" % [label, node_name, str(rect), str(strip_rect)])
	var line: Label = strip.find_child("LevelLabel", true, false) as Label
	if line != null:
		_check(line.text.contains(str(n)) and LayoutMeasurer.label_cut(line) == 0.0,
			"%s: the level line '%s' is never cut without its tooltip" % [label, line.text])
	var picker: Control = hud.get("language_picker") as Control
	_check(picker != null and strip.is_ancestor_of(picker), "%s: the language button is in the strip" % label)
	_check_tutorial_pill(board, label)


## Pulse is one row on a phone (spec 15.25 amendment, Task 11): at font scale
## 1.0 and 2.0 it is at most px(SIZE_BUTTON_PRIMARY) tall and at most TABLET_PULSE_MAX
## wide. The L1 cell at 384x682 is printed (the spec estimates 52 px).
func _test_pulse_one_row(n: int, frame: Vector2) -> void:
	var at: String = "%dx%d x%.1f" % [roundi(frame.x), roundi(frame.y), float(_settings.get("font_scale"))]
	_section("level %d pulse one row %s" % [n, at])
	var board: Control = await _make_portrait_board(n, frame)
	var hud: Control = _any_hud(board)
	if hud == null:
		_check(false, "level %d %s: the HUD exists" % [n, at])
		await _free_portrait_board(board)
		return
	var pulse: Control = hud.get("pulse_button") as Control
	_check(pulse.size.y <= UiStyle.px(UiStyle.SIZE_BUTTON_PRIMARY) + 1.0,
		"level %d %s: Pulse is one row tall (%.0f of %.0f px)" % [n, at, pulse.size.y, UiStyle.px(UiStyle.SIZE_BUTTON_PRIMARY)])
	_check(pulse.size.x <= float(hud.get("TABLET_PULSE_MAX")) + 1.0,
		"level %d %s: Pulse is at most TABLET_PULSE_MAX wide (%.0f px)" % [n, at, pulse.size.x])
	_check(pulse.size.y >= UiStyle.SIZE_TARGET - 1.0,
		"level %d %s: Pulse keeps its 44 px target (%.0f px)" % [n, at, pulse.size.y])
	var panel_rect: Rect2 = (hud.get("_panel") as Control).get_global_rect()
	_check(pulse.get_global_rect().end.y <= panel_rect.end.y + 1.0 and pulse.get_global_rect().end.y >= panel_rect.end.y - UiStyle.px(UiStyle.SIZE_BUTTON_PRIMARY) - 40.0,
		"level %d %s: Pulse sits at the bottom of the panel" % [n, at])
	if n == 1 and frame.x == PULSE_CELL_FRAME_X and is_equal_approx(float(_settings.get("font_scale")), 1.0) and is_equal_approx(float(_settings.get("font_scale")), 1.0):
		print("  L1 cell at %s: %.0f px" % [at, (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x])
	await _free_portrait_board(board)


func _test_portrait_level(n: int, frame: Vector2, language: StringName = &"en", mistakes: bool = false) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var rtl: bool = language == &"he"
	if language != &"en":
		_settings.call("set_language", language)
	_section("level %d portrait %s %s%s" % [n, at, language, " mistakes" if mistakes else ""])
	var board: Control = await _make_portrait_board(n, frame)
	var level: LevelData = board.get("level") as LevelData
	if level == null or _any_hud(board) == null:
		_check(false, "level %d portrait: board and HUD exist" % n)
		await _free_portrait_board(board)
		return
	var label: String = "level %d portrait %s%s%s" % [n, at, " he" if rtl else "", " mistakes" if mistakes else ""]
	if mistakes:
		_any_hud(board).call("set_mistakes_available", true, true)
		await _frames(4)
	_check(_any_hud(board).has_method("is_portrait") and bool(_any_hud(board).call("is_portrait")), "%s: the HUD uses its portrait form" % label)
	_check_portrait(board, label + " plan", n, frame, rtl)
	if not rtl:
		_check_portrait_tab_order(board, label)
	var cell: float = (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x
	if mistakes:
		await _check_portrait_mistakes(board, label, cell)
	var cue_up: bool = board.has_method("is_cue_shown") and bool(board.call("is_cue_shown"))
	board.call("play_solution_step")
	await _frames(1)
	# A level's cue (spec 15.30) may take more status lines until the first
	# action: on a cue level the cell the replay keeps is the one after it;
	# every other level keeps its planning cell.
	if cue_up:
		cell = (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x
	board.call("start_pulse")
	await _frames(4)
	_check(bool(board.call("is_replaying")), "%s: the replay runs" % label)
	_check_portrait(board, label + " replay", n, frame, rtl)
	var during: float = (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x
	_check(is_equal_approx(cell, during), "%s: the cells keep their size in the replay (%.0f / %.0f)" % [label, cell, during])
	board.call("skip_replay")
	await _frames(2)
	_check_portrait_banner(board, label)
	_check_no_errors("on level %d portrait %s" % [n, at])
	await _free_portrait_board(board)
	if language != &"en":
		_settings.call("set_language", I18n.ENGLISH)


## An upright tablet (spec 15.25 amendment 2026-11-22): every portrait rule
## (_check_portrait()); wider than UiStyle.PORTRAIT_MAX_WIDTH, the grid keeps
## TABLET_CLEARANCE cells free beside it, its cell is at least what the
## 600 px phone width gives, the tray and the edit row share TrayLine
## where they fit (also with the mistakes toggle shown), mirrored right to
## left with the rest of the panel, and Pulse is at most
## TABLET_PULSE_MAX wide; at 600 (a phone width) there is no TrayLine.
func _test_tablet_level(n: int, frame: Vector2, language: StringName = &"en", mistakes: bool = false) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var rtl: bool = language == &"he"
	if language != &"en":
		_settings.call("set_language", language)
	_section("level %d upright tablet %s %s%s" % [n, at, language, " mistakes" if mistakes else ""])
	var board: Control = await _make_portrait_board(n, frame)
	var level: LevelData = board.get("level") as LevelData
	var hud: Control = _any_hud(board)
	if level == null or hud == null:
		_check(false, "level %d tablet %s: board and HUD exist" % [n, at])
		await _free_portrait_board(board)
		if language != &"en":
			_settings.call("set_language", I18n.ENGLISH)
		return
	var label: String = "level %d tablet %s%s%s" % [n, at, " he" if rtl else "", " mistakes" if mistakes else ""]
	if mistakes:
		hud.call("set_mistakes_available", true, true)
		await _frames(4)
	_check(bool(hud.call("is_portrait")), "%s: the HUD uses its portrait form" % label)
	# Width 600 and under is a phone's (UiStyle.PORTRAIT_MAX_WIDTH).
	if frame.x > UiStyle.PORTRAIT_MAX_WIDTH:
		_check((hud.get("pulse_button") as Control).size_flags_vertical == Control.SIZE_EXPAND_FILL,
			"%s: Pulse still fills its row on a tablet" % label)
	_check_tablet(board, label, n, frame, rtl)
	if mistakes:
		var cell: float = (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x
		await _check_portrait_mistakes(board, label, cell)
	board.call("play_solution_step")
	await _frames(1)
	board.call("start_pulse")
	await _frames(4)
	_check_tablet(board, label + " replay", n, frame, rtl)
	board.call("skip_replay")
	await _frames(2)
	_check_no_errors("on level %d tablet %s" % [n, at])
	await _free_portrait_board(board)
	if language != &"en":
		_settings.call("set_language", I18n.ENGLISH)


func _check_tablet(board: Control, label: String, n: int, frame: Vector2, rtl: bool = false) -> void:
	_check_portrait(board, label, n, frame, rtl)
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	var last: Rect2 = board.call("get_cell_rect", level.grid_size - Vector2i.ONE)
	var cell: float = first.size.x
	var line: Control = hud.find_child("TrayLine", true, false) as Control
	var tray: Control = hud.get("operator_tray") as Control
	if frame.x <= UiStyle.PORTRAIT_MAX_WIDTH + 0.5:
		_check(line == null or not line.visible, "%s: a phone width has no TrayLine" % label)
		return
	# The board's own rect is the window (right to left it may sit elsewhere
	# in the root viewport).
	var window: Rect2 = board.get_global_rect()
	var room: float = minf(first.position.x - window.position.x, window.end.x - last.end.x)
	_check(room >= cell * TABLET_CLEARANCE, "%s: the grid keeps %.0f px beside it (cell %.0f, at least %.2f cell)" % [label, room, cell, TABLET_CLEARANCE])
	var fit: float = floorf(minf((frame.x - UiStyle.COMPACT_BOARD_MARGIN * 2.0) / float(level.grid_size.x), 104.0))
	_check(cell >= minf(fit, 104.0) * 0.8, "%s: the cell (%.0f) uses the width (%.0f)" % [label, cell, fit])
	var edit_row: Control = _part(hud, "EditRow")
	if edit_row != null and not edit_row.visible:
		# REVEAL: an empty edit row (level 1) is hidden; the tray has its line.
		var shown: Array[Node] = edit_row.get_children().filter(func(node: Node) -> bool: return (node as Control).visible)
		_check(shown.is_empty(), "%s: the hidden edit row has nothing shown in it %s" % [label, str(shown)])
	else:
		_check(line != null and line.visible and tray.get_parent() == line,
			"%s: the tray and the edit row share one line" % label)
	var pulse: Rect2 = _part(hud, "PulseButton").get_global_rect()
	var widest: float = maxf(float(hud.get("TABLET_PULSE_MAX")), maxf(float(hud.get("_pulse_planning_width")), float(hud.get("_skip_bare_width"))))
	_check(pulse.size.x <= ceilf(widest) + 1.0, "%s: Pulse is %.0f wide, at most %.0f" % [label, pulse.size.x, widest])
	if line != null and line.visible and edit_row != null and edit_row.visible:
		var tray_rect: Rect2 = tray.get_global_rect()
		var edit_rect: Rect2 = _part(hud, "EditRow").get_global_rect()
		var mirrored: bool = tray_rect.position.x > edit_rect.position.x
		_check(mirrored == rtl, "%s: the tray is %s the edit row (tray x %.0f, edit x %.0f)" % [label, "right of" if rtl else "left of", tray_rect.position.x, edit_rect.position.x])


## TALL RAIL: a tall sideways window (at font scale 2.0 its rail falls back
## to full height) resized to a 16:9 compact one gets the 16:9 status line
## back, one line high, as if it had opened there.
func _test_tall_to_wide(scale: float) -> void:
	_settings.call("set_font_scale", scale)
	_section("tall to 16:9 at font scale %.1f" % scale)
	var board: Control = await _make_board(25, Vector2(1024.0, 768.0))
	var hud: Control = _any_hud(board)
	var status: Control = _part(hud, "Status")
	var tall_min: float = status.custom_minimum_size.y
	(board.get_parent() as Control).size = Vector2(1024.0, 576.0)
	await _frames(4)
	var want: float = float(hud.call("_status_min_h"))
	_check(is_equal_approx(status.custom_minimum_size.y, want),
		"tall to 16:9 at %.1f: the status line's least height is %.0f again (was %.0f tall, now %.0f; snug %s)" % [scale, want, tall_min, status.custom_minimum_size.y, str(hud.get("_rail_snug"))])
	_check_no_errors("on tall to 16:9 at %.1f" % scale)
	await _free_board(board)
	_settings.call("set_font_scale", 1.0)


## A tall sideways screen (spec 15.16 amendment 2026-11-22): the landscape
## fit checks with no scrolling (_check_fits(), _check_rail()); the grid is
## centred left of the rail and keeps TABLET_CLEARANCE cells from the window
## and the rail; the rail has no hollow band (the tray follows the status
## line within two gaps) and lies inside the window.
func _test_tall_level(n: int, frame: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	_section("level %d tall sideways %s" % [n, at])
	var board: Control = await _make_board(n, frame)
	var level: LevelData = board.get("level") as LevelData
	var label: String = "level %d tall %s" % [n, at]
	_check_tall(board, label, frame, level)
	board.call("play_solution_step")
	await _frames(1)
	board.call("start_pulse")
	await _frames(4)
	_check_tall(board, label + " replay", frame, level)
	board.call("skip_replay")
	await _frames(2)
	_check_no_errors("on level %d tall %s" % [n, at])
	await _free_board(board)


func _check_tall(board: Control, label: String, frame: Vector2, level: LevelData) -> void:
	var hud: Control = _hud(board)
	_check_fits(board, label, frame.y, level)
	var panel: Rect2 = _part(hud, "Panel").get_global_rect()
	_check(panel.position.x >= 0.0 and panel.end.x <= frame.x + 0.5 and panel.position.y >= -0.5 and panel.end.y <= frame.y + 0.5,
		"%s: the rail %s lies inside the window" % [label, str(panel)])
	var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	var last: Rect2 = board.call("get_cell_rect", level.grid_size - Vector2i.ONE)
	var cell: float = first.size.x
	var left: float = first.position.x
	var right: float = panel.position.x - last.end.x
	_check(minf(left, right) >= cell * TABLET_CLEARANCE and first.position.y >= cell * TABLET_CLEARANCE
		and frame.y - last.end.y >= cell * TABLET_CLEARANCE,
		"%s: the grid %s..%s keeps %.2f cell (%.0f px) from the window and the rail %s" % [label, str(first.position), str(last.end), TABLET_CLEARANCE, cell * TABLET_CLEARANCE, str(panel)])
	_check(absf(left - right) <= 1.5, "%s: the grid is centred left of the rail (%.0f / %.0f)" % [label, left, right])
	var status: Rect2 = _part(hud, "Status").get_global_rect()
	var tray: Rect2 = _part(hud, "OperatorTray").get_global_rect()
	_check(tray.position.y - status.end.y <= float(UiStyle.SPACE_6) + 0.5,
		"%s: no hollow band in the rail (status ends %.0f, tray starts %.0f)" % [label, status.end.y, tray.position.y])


## The mistakes toggle in portrait: shown, at least 44 x 44, inside the
## window, in the strip or the panel; pressing it (its label changes) moves
## nothing: the grid, the strip, the panel and the toggle keep their place.
func _check_portrait_mistakes(board: Control, label: String, cell: float) -> void:
	var hud: Control = _any_hud(board)
	var toggle: Button = hud.get("mistakes_button") as Button
	var strip: Control = hud.get_node("InfoStrip") as Control
	var panel: Control = hud.get_node("ControlPanel") as Control
	var window: Rect2 = board.get_global_rect()
	var rect: Rect2 = toggle.get_global_rect()
	var where: String = "strip" if strip.is_ancestor_of(toggle) else ("panel" if panel.is_ancestor_of(toggle) else "elsewhere")
	_check(toggle.is_visible_in_tree() and rect.size.x >= 43.5 and rect.size.y >= 43.5 and window.grow(0.5).encloses(rect) and where != "elsewhere",
		"%s: the mistakes toggle %s is shown in the %s" % [label, str(rect), where])
	var panel_before: Rect2 = panel.get_global_rect()
	var strip_before: Rect2 = strip.get_global_rect()
	var first_before: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	toggle.button_pressed = false
	await _frames(3)
	var after: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	_check(toggle.text == "Show notes" and after.is_equal_approx(first_before)
		and panel.get_global_rect().is_equal_approx(panel_before)
		and strip.get_global_rect().is_equal_approx(strip_before)
		and toggle.get_global_rect().is_equal_approx(rect),
		"%s: pressing the toggle moves nothing (cell %.0f -> %.0f, toggle %s -> %s)" % [label, cell, after.size.x, str(rect), str(toggle.get_global_rect())])
	toggle.button_pressed = true
	await _frames(3)


## Level `n` upright at 360x560 and font scale 2.0: the one place where the
## board screen may scroll as a page (spec 15.25). The stage gets the
## operators' boxes again only when the page has moved (look port T3).
func _test_portrait_large_font(n: int) -> void:
	var frame: Vector2 = Vector2(360.0, 560.0)
	var label: String = "level %d portrait 360x560 font 2.0" % n
	_section(label)
	_settings.call("set_font_scale", 2.0)
	var board: Control = await _make_portrait_board(n, frame)
	await _frames(3)
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	_check(first.size.x >= 23.5, "%s: %.0f px cells (at least 24)" % [label, first.size.x])
	var page: ScrollContainer = board.find_child("PageScroll", true, false) as ScrollContainer
	var reach: Rect2 = Rect2(Vector2.ZERO, frame)
	if page != null:
		var content: Control = page.get_child(0) as Control
		reach = Rect2(content.global_position, content.size) if content != null else reach
		_check(page.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and content.size.x <= page.size.x + 0.5,
			"%s: the page scrolls only vertically" % label)
	var last: Rect2 = board.call("get_cell_rect", level.grid_size - Vector2i.ONE)
	_check(reach.grow(0.5).encloses(Rect2(first.position, last.end - first.position)),
		"%s: the grid lies on the page (%s in %s)" % [label, str(last), str(reach)])
	for node_name: String in _shown_names(["PulseButton", "OperatorTray", "RewindButton", "SettingsButton", "Status"], level):
		var part: Control = hud.find_child(node_name, true, false) as Control
		var rect: Rect2 = part.get_global_rect() if part != null else Rect2()
		var nested: ScrollContainer = _scroll_between(part, board) if part != null else null
		_check(part != null and part.is_visible_in_tree() and reach.grow(0.5).encloses(rect) and (nested == null or nested == page),
			"%s: %s is reachable %s, in no scroll of its own (%s)" % [label, node_name, str(rect), nested.name if nested != null else "-"])
	if page != null:
		# Look port T3 review: the stage gets the pills' boxes only when the
		# page has moved, not on every frame the page exists.
		var backdrop: EntropyBackdrop = board.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
		if backdrop != null:
			await _frames(3)
			var sets: int = backdrop.pill_set_count()
			await _frames(10)
			_check(backdrop.pill_set_count() == sets, "%s: no pill boxes sent while the page stands still (%d -> %d)" % [label, sets, backdrop.pill_set_count()])
	if page != null:
		var pulse: Control = hud.get("pulse_button") as Control
		pulse.grab_focus()
		await _frames(3)
		var rect: Rect2 = pulse.get_global_rect()
		_check(rect.position.y >= -0.5 and rect.end.y <= frame.y + 0.5,
			"%s: focus on Pulse scrolls it into view (%s)" % [label, str(rect)])
		var stage: EntropyBackdrop = board.get_node_or_null("EntropyBackdrop") as EntropyBackdrop
		if stage != null:
			var sent: int = stage.pill_set_count()
			page.scroll_vertical = 0 if page.scroll_vertical > 0 else 40
			await _frames(3)
			_check(stage.pill_set_count() > sent, "%s: a scroll of the page sends the pill boxes again" % label)
		# Back to font scale 1.0 on the same board: the page goes away. Moving
		# the HUD out of it lays the board out again (a second _update_page()
		# inside the first), which must not find the page half removed.
		_settings.call("set_font_scale", 1.0)
		await _frames(3)
		_check(board.find_child("PageScroll", true, false) == null and hud.get_parent() == board,
			"%s: back at font scale 1.0 the page is gone and the HUD is the board's again" % label)
	_check_no_errors(label)
	await _free_portrait_board(board)
	_settings.call("set_font_scale", 1.0)


## Icon buttons on the smallest phone at their hardest (simpler start, task
## 9 review focus 4): 360x560, Hebrew, font scale 2.0, a touch phone. Every
## icon button is round, at least 44 x 44 and on the page (the board's
## PageScroll content when it scrolls, else the window); Pulse shows its
## play sign without its word (the view is under PULSE_WORD_MIN_WIDTH), is
## at least 44 x 44 and on the page too.
func _test_icon_review(n: int) -> void:
	var frame: Vector2 = Vector2(360.0, 560.0)
	var label: String = "level %d icons 360x560 he font 2.0 touch" % n
	_section(label)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	_settings.call("set_font_scale", 2.0)
	_settings.call("set_language", &"he")
	var board: Control = await _make_portrait_board(n, frame)
	await _frames(3)
	var hud: Control = _any_hud(board)
	var page: ScrollContainer = board.find_child("PageScroll", true, false) as ScrollContainer
	var reach: Rect2 = Rect2(board.global_position, frame)
	if page != null and page.get_child_count() > 0:
		var content: Control = page.get_child(0) as Control
		reach = Rect2(content.global_position.x, content.global_position.y, page.size.x, content.size.y)
	_check_icon_buttons(board, label, reach)
	var pulse: Button = hud.get("pulse_button") as Button
	var rect: Rect2 = pulse.get_global_rect()
	_check(HudIcons.icon_of(pulse) == &"play" and HudIcons.word_of(pulse).is_empty(),
		"%s: Pulse shows its play sign alone ('%s')" % [label, HudIcons.word_of(pulse)])
	_check(rect.size.x >= 43.5 and rect.size.y >= 43.5 and reach.grow(0.5).encloses(rect),
		"%s: Pulse %s is at least 44 x 44 and on the page %s" % [label, str(rect), str(reach)])
	_check_no_errors(label)
	await _free_portrait_board(board)
	_settings.call("set_language", I18n.ENGLISH)
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## The turn banner after the first replay (when the level goes on) lies over
## the grid: upright the room under the board is the control panel's.
func _check_portrait_banner(board: Control, label: String) -> void:
	var session: GameSession = board.get("session") as GameSession
	if session == null or session.is_finished:
		return
	var holder: Control = board.get_node_or_null("Banner") as Control
	var banner: Control = board.get("_banner") as Control
	var level: LevelData = board.get("level") as LevelData
	var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
	var last: Rect2 = board.call("get_cell_rect", level.grid_size - Vector2i.ONE)
	var grid: Rect2 = Rect2(first.position, last.end - first.position)
	var rect: Rect2 = banner.get_global_rect() if banner != null else Rect2()
	_check(holder != null and holder.visible and banner != null and grid.grow(0.5).encloses(rect),
		"%s: the banner %s lies over the grid %s" % [label, str(rect), str(grid)])


## Every step of level `n`'s tutorial upright (see _test_tutorial_fit()).
func _test_portrait_tutorial(n: int, frame: Vector2, scale: float) -> void:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	await _test_tutorial_fit(n, frame, scale)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The intro dialog (every level has a tutorial instead, so level 25's
## intro is shown the way load_level() shows one): upright it is at most
## the window's width - 32 and lies inside the window.
func _test_portrait_dialog(frame: Vector2, scale: float) -> void:
	var where: String = "dialog portrait %dx%d font %.1f" % [roundi(frame.x), roundi(frame.y), scale]
	_section(where)
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	var holder: Control = Control.new()
	holder.name = "Frame"
	holder.size = frame
	root.add_child(holder)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": 25})
	holder.add_child(board)
	await _frames(4)
	board.call("close_dialog")
	var level: LevelData = board.get("level") as LevelData
	board.call("_show_dialog", &"intro", "Level %d" % level.number, level.intro, "Start")
	await _frames(4)
	var panel: Control = board.find_child("Dialog", false, false).find_child("Panel", true, false) as Control
	var rect: Rect2 = panel.get_global_rect() if panel != null else Rect2()
	_check(panel != null and panel.is_visible_in_tree(), "%s: the intro dialog opens" % where)
	_check(rect.size.x <= frame.x - 32.0 + 0.5 and Rect2(Vector2.ZERO, frame).grow(0.5).encloses(rect),
		"%s: the dialog %s is at most %.0f wide and inside the window" % [where, str(rect), frame.x - 32.0])
	_check_no_errors(where)
	holder.queue_free()
	await _frames(2)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The HUD's language popup upright: inside the window, at most its width -
## 32, all seven flags at least 44 x 44. The root's content is the frame
## here (content_scale_size, aspect ignored: a headless window keeps its own
## size), as on a phone, so the popup measures the real screen.
func _test_portrait_popup(frame: Vector2, scale: float) -> void:
	var where: String = "language popup portrait %dx%d font %.1f" % [roundi(frame.x), roundi(frame.y), scale]
	_section(where)
	var real_scale: Vector2i = root.content_scale_size
	var real_aspect: Window.ContentScaleAspect = root.content_scale_aspect
	root.content_scale_size = Vector2i(frame)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	await _frames(2)
	var board: Control = await _make_portrait_board(10, frame)
	var picker: Control = _any_hud(board).get("language_picker") as Control
	picker.call("open_popup")
	await _frames(3)
	var popup: Window = picker.find_child("LanguagePopup", true, false) as Window
	var rect: Rect2 = Rect2(Vector2(popup.position), Vector2(popup.size)) if popup != null else Rect2()
	_check(popup != null and popup.visible, "%s: the popup opens" % where)
	_check(rect.size.x <= frame.x - 32.0 + 0.5 and Rect2(Vector2.ZERO, frame).grow(0.5).encloses(rect),
		"%s: the popup %s is at most %.0f wide and inside the window" % [where, str(rect), frame.x - 32.0])
	var flags: Array = picker.call("flag_buttons")
	var small: PackedStringArray = PackedStringArray()
	for flag: Control in flags:
		if flag.size.x < 43.5 or flag.size.y < 43.5:
			small.append("%s %s" % [flag.name, str(flag.size)])
	_check(flags.size() == 7 and small.is_empty(), "%s: seven flags of at least 44 x 44 (%d) %s" % [where, flags.size(), str(small)])
	if popup != null:
		popup.hide()
	await _frames(2)
	# A flag button near the bottom of the window opens its popup above it.
	var low: Control = LanguagePicker.new()
	low.set("compact", true)
	board.add_child(low)
	low.position = Vector2(frame.x - 80.0, frame.y - 60.0)
	await _frames(2)
	low.call("open_popup")
	await _frames(2)
	var low_popup: Window = low.find_child("LanguagePopup", true, false) as Window
	var low_rect: Rect2 = Rect2(Vector2(low_popup.position), Vector2(low_popup.size)) if low_popup != null else Rect2()
	var opener: Control = low.call("opener") as Control
	_check(low_popup != null and low_popup.visible and Rect2(Vector2.ZERO, frame).grow(0.5).encloses(low_rect)
		and low_rect.end.y <= opener.get_global_rect().position.y + 0.5,
		"%s: near the bottom it opens above its flag (%s, flag %s)" % [where, str(low_rect), str(opener.get_global_rect())])
	if low_popup != null:
		low_popup.hide()
	await _frames(2)
	_check_no_errors(where)
	await _free_portrait_board(board)
	root.content_scale_size = real_scale
	root.content_scale_aspect = real_aspect
	await _frames(2)


## The info strip pass (see the header).
func _test_portrait_strip() -> void:
	_section("portrait info strip")
	var fallbacks: PackedStringArray = PackedStringArray()
	for touch: bool in [false, true]:
		KeyHints.touch_override = 1 if touch else 0
		KeyHints.shared().reset()
		for language: StringName in STRIP_LANGUAGES:
			if language != &"en":
				_settings.call("set_language", language)
			for frame: Vector2 in STRIP_FRAMES:
				for n: int in STRIP_LEVELS:
					var board: Control = await _make_portrait_board(n, frame)
					var label: String = "strip %dx%d %s %s level %d" % [roundi(frame.x), roundi(frame.y), language, "touch" if touch else "keys", n]
					var whole: bool = _check_strip(board, label, n, frame, language == &"he")
					var case: String = "%dx%d %s %s L%d" % [roundi(frame.x), roundi(frame.y), language, "touch" if touch else "keys", n]
					if not whole:
						fallbacks.append(case)
					_check(whole != STRIP_FALLBACKS.has(case), "%s: %s, as STRIP_FALLBACKS says" % [label, "falls back" if not whole else "the whole strip fits"])
					if language == &"en" and n == 7:
						await _check_strip_tap(board, label)
					await _free_portrait_board(board)
			if language != &"en":
				_settings.call("set_language", I18n.ENGLISH)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	print("  strip fallback (part of the strip scrolls) in %d of %d: %s" % [fallbacks.size(),
		2 * STRIP_LANGUAGES.size() * STRIP_FRAMES.size() * STRIP_LEVELS.size(), ", ".join(fallbacks)])
	_check_no_errors("in the info strip pass")


## The level cue upright (spec 15.30, amendment 2026-11-25): each level of
## CUE_LEVELS on each CUE_FRAMES size, in English and Hebrew, with key hints
## hidden, at font scale 1.0 and 2.0. On a fresh start the cue is on the
## status line, whole: every line it wraps to is shown (no "..."), the
## status line lies in the panel, the strip shows what it shows without the
## cue, and every rule of the size holds (_check_portrait() and, on the
## tablet, _check_tablet() at font scale 1.0; the fixed controls reachable
## at 2.0). After the first action (an operator picked from the tray) the
## cue is gone and the status line is laid out as on the same level started
## again without its cue: the same lines, height and cell.
func _test_portrait_cue() -> void:
	_section("portrait level cue")
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	var cut_cases: PackedStringArray = PackedStringArray()
	var short_cases: Array[String] = []
	var cases: int = 0
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for language: StringName in [&"en", &"he"]:
			if language != &"en":
				_settings.call("set_language", language)
			for at: String in CUE_FRAMES:
				var frame: Vector2 = CUE_FRAMES[at]
				for n: int in CUE_LEVELS:
					var label: String = "cue %s %s font %.1f level %d" % [at, language, scale, n]
					var case: String = "%s %s L%d" % [at, language, n]
					var listed: bool = scale <= 1.0 + 0.001 and CUE_CUT.has(case)
					var whole: bool = await _check_cue_case(n, frame, label, language == &"he", scale, listed, short_cases)
					cases += 1
					if not whole:
						cut_cases.append("%s font %.1f" % [case, scale])
			if language != &"en":
				_settings.call("set_language", I18n.ENGLISH)
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	print("  cue whole in its short form (\"Tap Tutorial.\") in %d of %d: %s" % [short_cases.size(), cases, ", ".join(PackedStringArray(short_cases))])
	print("  cue cut (board at its floor) in %d of %d: %s" % [cut_cases.size(), cases, ", ".join(cut_cases)])
	_check_no_errors("in the portrait cue pass")


## One case of _test_portrait_cue(); `listed`: the case is in CUE_CUT.
## Returns whether the whole cue showed.
func _check_cue_case(n: int, frame: Vector2, label: String, rtl: bool, scale: float, listed: bool, short_cases: Array[String]) -> bool:
	var board: Control = await _make_portrait_board(n, frame)
	await _frames(3)
	var hud: Control = _any_hud(board)
	var status: Label = hud.find_child("Status", true, false) as Label if hud != null else null
	if status == null:
		_check(false, "%s: the HUD and its status line exist" % label)
		await _free_portrait_board(board)
		return false
	var cue: String = str(board.call("cue_text", true))
	var fit: Dictionary = hud.call("status_cue_fit")
	# The whole cue, or where it cannot get its lines its shorter form
	# (cue_short_text(): "Tap Tutorial."); a CUE_CUT case cuts the whole cue.
	var short: bool = bool(fit.get(&"short", false))
	var shown: String = str(board.call("cue_short_text")) if short else cue
	_check(bool(board.call("is_cue_shown")) and bool(hud.call("status_cue_shown")) and status.text == shown and not shown.is_empty()
		and status.tooltip_text == cue and status.accessibility_name == str(board.call("cue_text", false)),
		"%s: the cue is on the status line ('%s'%s), its tooltip and spoken form whole" % [label, status.text, ", short" if short else ""])
	var font: Font = status.get_theme_font(&"font")
	var px: int = status.get_theme_font_size(&"font_size")
	var count: int = status.get_line_count()
	var whole: bool = bool(fit.get(&"taken", false)) and count <= status.get_visible_line_count()
	if short and whole:
		short_cases.append(label)
	if not whole:
		var bare: String = I18n.t_data((board.get("level") as LevelData).cue)
		print("  %s: cut, %d line(s) of %d, cell %.0f, fit %s; the cue alone takes %d line(s) beside the timer" % [label,
			status.get_visible_line_count(), count, (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x, str(fit),
			int(hud.call("_status_text_lines", bare, float(fit.get(&"beside_w", 0.0))))])
	if listed:
		_check(not whole and status.tooltip_text == cue and not status.accessibility_name.is_empty(),
			"%s: as CUE_CUT says, the board at its floor keeps the normal lines (%d of %d), the tooltip the whole cue (%s)" % [label, status.get_visible_line_count(), count, str(fit)])
		# The reason holds: even with the board's margins at 0 the lines the
		# cue needs would take the cell under its floor.
		_check(float(fit.get(&"tried_cell", 0.0)) < float(fit.get(&"floor", 0.0)) - 0.001,
			"%s: CUE_CUT's reason holds, margins at 0 leave %.0f px under the %.0f px floor" % [label, float(fit.get(&"tried_cell", 0.0)), float(fit.get(&"floor", 0.0))])
	else:
		# At most the lines the fit planned: it measures a pixel short (so a
		# planned fit never wraps), and a cue on the full width with no timer
		# (HudReveal) can draw in one line what it planned two for.
		_check(whole and count <= int(fit.get(&"lines", -1)),
			"%s: the whole cue shows, %d of %d line(s), no '...' (%s)" % [label, status.get_visible_line_count(), count, str(fit)])
		_check(status.size.y >= font.get_height(px) * float(count) - 0.5,
			"%s: the status line is %.0f px tall for %d line(s)" % [label, status.size.y, count])
	var page: ScrollContainer = board.find_child("PageScroll", true, false) as ScrollContainer
	var panel: Control = hud.get_node_or_null("ControlPanel") as Control
	_check(panel != null and panel.get_global_rect().grow(0.5).encloses(status.get_global_rect()),
		"%s: the status line %s lies in the panel" % [label, str(status.get_global_rect())])
	# The timer beside the cue (its narrower slot, PulseTimer cue_slot):
	# its line is drawn whole, at 12 px or more, in its own rect, also held.
	var timer: Control = hud.get("pulse_timer") as Control
	# REVEAL: a level with no wave timer (before level 21) shows none.
	var timed: bool = _revealed(board, &"PulseTimer")
	_check(timer != null and (bool(timer.get("cue_slot")) or not timed) and timer.visible == timed,
		"%s: the timer %s" % [label, "has the cue's narrower slot while the cue is shown" if timed else "is hidden"])
	if timer != null and timed:
		var pacer: Node = board.find_child("WavePacer", true, false)
		for held: bool in [false, true]:
			if pacer != null:
				pacer.set("hold_for_test", held)
				pacer.call("step", 0.02)
			timer.set("record_draws", true)
			timer.queue_redraw()
			await _frames(1)
			var drawn: Array = (timer.get("draw_log") as Array).filter(func(entry: Dictionary) -> bool: return entry.get("kind", "") == "text")
			var inside: bool = not drawn.is_empty()
			for entry: Dictionary in drawn:
				var pos: Vector2 = entry["pos"]
				inside = inside and int(entry["px"]) >= UiStyle.MIN_TEXT_PX and pos.x >= -0.5 and pos.x + float(entry["width"]) <= timer.size.x + 0.5
			_check(inside, "%s: the timer line is whole in %.0f px%s (%s)" % [label, timer.size.x, " (held)" if held else "", str(drawn)])
			timer.set("record_draws", false)
		if pacer != null:
			pacer.set("hold_for_test", false)
			pacer.call("step", 0.02)
	var strip_cut: bool = bool(hud.get("_strip_cut"))
	if scale <= 1.0 + 0.001:
		if frame.x > UiStyle.PORTRAIT_MAX_WIDTH + 0.5:
			_check_tablet(board, label, n, frame, rtl)
		else:
			_check_portrait(board, label, n, frame, rtl)
	else:
		var reach: Rect2 = Rect2(board.get_global_rect().position, frame)
		if page != null:
			var content: Control = page.get_child(0) as Control
			reach = Rect2(content.global_position, content.size)
		for node_name: String in _shown_names(["PulseButton", "OperatorTray", "RewindButton", "SettingsButton", "TutorialButton", "Status"], board.get("level") as LevelData):
			var part: Control = hud.find_child(node_name, true, false) as Control
			var nested: ScrollContainer = _scroll_between(part, board) if part != null else null
			_check(part != null and part.is_visible_in_tree() and reach.grow(0.5).encloses(part.get_global_rect()) and (nested == null or nested == page),
				"%s: %s is reachable %s, in no scroll of its own" % [label, node_name, str(part.get_global_rect()) if part != null else "-"])
		var first: Rect2 = board.call("get_cell_rect", Vector2i.ZERO)
		_check(first.size.x >= UiStyle.PORTRAIT_MIN_CELL - 0.5, "%s: %.0f px cells (at least 24)" % [label, first.size.x])
	# The first action ends the cue; the status line follows the normal rule.
	var op_type: int = int((board.get("level") as LevelData).operators_available.keys()[0])
	hud.emit_signal(&"operator_chosen", op_type)
	await _frames(3)
	var after: Dictionary = _status_shape(board, hud, status)
	_check(not bool(board.call("is_cue_shown")) and not bool(hud.call("status_cue_shown")) and int(after[&"max"]) <= 2
		and status.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and timer != null and not bool(timer.get("cue_slot")),
		"%s: after the first action the cue is gone, the status at most two lines, the timer in its usual slot (%s)" % [label, str(after)])
	if scale <= 1.0 + 0.001:
		_check(bool(hud.get("_strip_cut")) == strip_cut, "%s: the cue costs the strip nothing (cut %s / %s)" % [label, str(strip_cut), str(hud.get("_strip_cut"))])
	board.call("restart_level")
	await _frames(3)
	_check(not bool(board.call("is_cue_shown")), "%s: a restart shows no cue" % label)
	hud = _any_hud(board)
	status = hud.find_child("Status", true, false) as Label
	hud.emit_signal(&"operator_chosen", op_type)
	await _frames(3)
	var fresh: Dictionary = _status_shape(board, hud, status)
	_check(after == fresh, "%s: after the first action the layout is the one without a cue (%s / %s)" % [label, str(after), str(fresh)])
	_check_no_errors(label)
	await _free_portrait_board(board)
	return whole


## The status line's lines and height and the board's cell, for comparing.
func _status_shape(board: Control, hud: Control, status: Label) -> Dictionary:
	return {
		&"max": status.max_lines_visible,
		&"height": roundi(status.size.y),
		&"cell": roundi((board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x),
		&"stacked": bool((hud.find_child("StatusRow", true, false) as BoxContainer).vertical) if hud.find_child("StatusRow", true, false) is BoxContainer else false,
	}


## One strip's rules; returns whether the whole strip shows.
func _check_strip(board: Control, label: String, n: int, frame: Vector2, rtl: bool) -> bool:
	var hud: Control = _any_hud(board)
	var strip: ScrollContainer = hud.get_node_or_null("InfoStrip") as ScrollContainer if hud != null else null
	var flow: Control = strip.find_child("StripFlow", true, false) as Control if strip != null else null
	_check(strip != null and flow != null, "%s: an InfoStrip with its StripFlow" % label)
	if strip == null or flow == null:
		return true
	var level: LevelData = board.get("level") as LevelData
	var cut: bool = bool(hud.get("_strip_cut"))
	var strip_rect: Rect2 = strip.get_global_rect()
	var cell: float = (board.call("get_cell_rect", Vector2i.ZERO) as Rect2).size.x
	var floor_px: float = Hud.portrait_floor(frame, n)
	# The floor, or what the width allows (the grid then spans the window).
	var width_bound: bool = cell * float(level.grid_size.x) >= frame.x - 48.0
	var fit: Dictionary = hud.call("strip_fit")
	var kept: float = float(fit.get(&"floor", floor_px))
	_check(cell >= UiStyle.PORTRAIT_MIN_CELL - 0.5 and (cell >= floor_px - 0.5 or width_bound or (cut and cell >= kept - 0.5)),
		"%s: %.0f px cells (floor %.0f, kept %.0f)" % [label, cell, floor_px, kept])
	if not cut:
		var outside: PackedStringArray = PackedStringArray()
		for node: Node in flow.get_children():
			var part: Control = node as Control
			if part.visible and not strip_rect.grow(0.5).encloses(part.get_global_rect()):
				outside.append("%s %s" % [part.name, str(part.get_global_rect())])
		_check(outside.is_empty() and not strip.get_v_scroll_bar().visible and strip.scroll_vertical == 0,
			"%s: the whole strip shows, no scroll bar %s" % [label, str(outside)])
	else:
		_check(strip.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO and strip.clip_contents,
			"%s: the part of the strip that does not fit scrolls (cells %.0f, floor %.0f)" % [label, cell, floor_px])
		_check(float(fit.get(&"whole", INF)) < kept,
			"%s: the fallback was needed: the whole strip leaves %.0f px cells, under the floor %.0f" % [label, float(fit.get(&"whole", INF)), kept])
	_check_strip_links(strip, label)
	var picker: LanguagePicker = hud.get("language_picker") as LanguagePicker
	var opener: Control = picker.opener() if picker != null else null
	_check(opener != null and opener.size.x >= 43.5 and opener.size.y >= 43.5 and strip.is_ancestor_of(opener),
		"%s: the language button is in the strip, at least 44 x 44 (%s)" % [label, str(opener.size) if opener != null else "none"])
	var line: Control = strip.find_child("LevelLabel", true, false) as Control
	if line != null and opener != null:
		var left: bool = opener.get_global_rect().get_center().x < line.get_global_rect().get_center().x
		_check(left == rtl, "%s: the language button is on the %s of the level line" % [label, "left" if rtl else "right"])
	return not cut


## The strip's arrow links (Main.link_lines() by visual line): Right moves
## to a control drawn to the right on the same line, Left to the left, Down
## to a control further down, Up further up (the language button spans two
## text lines, so "same line" is an overlap in y).
func _check_strip_links(strip: Control, label: String) -> void:
	var bad: PackedStringArray = PackedStringArray()
	var linked: int = 0
	for control: Control in _strip_focusables(strip):
		var rect: Rect2 = control.get_global_rect()
		for side: Array in [[&"focus_neighbor_right", 1], [&"focus_neighbor_left", -1], [&"focus_neighbor_bottom", 2], [&"focus_neighbor_top", -2]]:
			var path: NodePath = control.get(side[0])
			if path.is_empty():
				continue
			var other: Control = control.get_node_or_null(path) as Control
			if other == null:
				bad.append("%s %s -> missing" % [control.name, side[0]])
				continue
			if other == control:
				continue
			linked += 1
			var to: Rect2 = other.get_global_rect()
			var dir: int = side[1]
			var same_line: bool = to.position.y < rect.end.y - 0.5 and rect.position.y < to.end.y - 0.5
			var ok: bool = false
			match dir:
				1: ok = same_line and to.get_center().x > rect.get_center().x
				-1: ok = same_line and to.get_center().x < rect.get_center().x
				2: ok = to.position.y >= rect.position.y and to.get_center().y > rect.get_center().y
				-2: ok = to.position.y <= rect.position.y and to.get_center().y < rect.get_center().y
			if not ok:
				bad.append("%s %s -> %s" % [control.name, side[0], other.name])
	_check(bad.is_empty() and linked > 0, "%s: arrows move by the strip's lines (%d links) %s" % [label, linked, str(bad)])


func _strip_focusables(node: Node) -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in node.get_children():
		var control: Control = child as Control
		if control == null or not control.visible:
			continue
		if control.focus_mode == Control.FOCUS_ALL:
			out.append(control)
		out.append_array(_strip_focusables(control))
	return out


## A tap on the wave readout: no focus ring, the strip does not scroll.
func _check_strip_tap(board: Control, label: String) -> void:
	var hud: Control = _any_hud(board)
	var strip: ScrollContainer = hud.get_node_or_null("InfoStrip") as ScrollContainer
	var readout: Control = hud.get("wave_indicator") as Control
	var before: int = strip.scroll_vertical
	var at: Vector2 = readout.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
		await _frames(2)
	await _frames(2)
	_check(not readout.has_focus(true) and strip.scroll_vertical == before,
		"%s: a tap on the wave readout draws no ring and does not scroll (%d -> %d)" % [label, before, strip.scroll_vertical])


# ----------------------------------------------------------------------------
# Waiting Observers (spec 15.29)
# ----------------------------------------------------------------------------

## Level `n` on `frame` at font scale `scale` (upright when the frame is):
## wave 1 leaves its waiting Observer unfed (WAITING_UNFED) and the stored
## solution plays on, or (`starved`) wave 1 is fired with nothing placed.
## After each replay the marks show on the HUD row and the cell, the rows
## never widen, and the size's layout rules hold.
func _test_waiting(n: int, frame: Vector2, scale: float, starved: bool) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var portrait: bool = UiStyle.is_portrait(frame, false)
	var where: String = "level %d waiting %s font %.1f%s" % [n, at, scale, " starved" if starved else ""]
	_section(where)
	_settings.call("set_font_scale", scale)
	var board: Control = null
	if portrait:
		board = await _make_portrait_board(n, frame)
	else:
		board = await _make_board(n, frame)
	var session: GameSession = board.get("session") as GameSession
	var level: LevelData = board.get("level") as LevelData
	var hud: Control = _any_hud(board)
	var index: int = -1
	if level != null:
		for collector: LevelData.CollectorDef in level.collectors:
			if collector.waiting:
				index = collector.index
	_check(session != null and hud != null and index >= 0, "%s: the level has a waiting Observer (%d)" % [where, index])
	if session == null or hud == null or index < 0:
		await _free_waiting_board(board, portrait)
		return
	var rows: Vector2 = hud.call("_zones_strip_size", 100000.0)
	var cells: Dictionary = board.get("_cells")
	var cell: Control = cells.get(level.collectors[index].pos) as Control
	var most: int = 0
	var wave: int = 0
	while not session.is_finished and wave < 10:
		wave += 1
		if not starved:
			board.call("play_solution_step")
			if wave == 1:
				session.apply_actions(WAITING_UNFED[n])
				board.call("refresh_from_session")
		await _frames(1)
		board.call("start_pulse")
		await _frames(2)
		board.call("skip_replay")
		await _frames(3)
		var label: String = "%s wave %d" % [where, wave]
		var marks: int = session.zone_waiting(index)
		most = maxi(most, marks)
		if wave == 1 and not starved:
			_check(marks == 1, "%s: the unfed Observer holds one mark (%d)" % [label, marks])
		elif wave == 1:
			_check(marks == 0, "%s: a wave that ends the level gives no mark (%d)" % [label, marks])
		_check(int(hud.call("zone_waiting_marks", index)) == marks, "%s: the HUD row shows %d mark(s)" % [label, marks])
		_check(cell != null and int(cell.call("waiting_marks")) == marks and int(cell.get("need")) == session.zone_need(index),
			"%s: the cell shows %d mark(s) and need %d" % [label, marks, session.zone_need(index)])
		var now: Vector2 = hud.call("_zones_strip_size", 100000.0)
		_check(now.is_equal_approx(rows), "%s: the Observer rows keep their size (%s, at the start %s)" % [label, str(now), str(rows)])
		if portrait:
			_check_portrait(board, label, n, frame, false)
		elif scale > 1.0:
			var outside: PackedStringArray = PackedStringArray()
			for node_name: String in _fixed(board):
				var node: Control = _part(hud, node_name)
				if node == null or not node.is_visible_in_tree() or node.get_global_rect().end.y > frame.y + 0.5 or node.get_global_rect().end.x > frame.x + 0.5:
					outside.append(node_name)
			_check(outside.is_empty(), "%s: tray, Rotate / Remove, timer, Pulse, rewind and buttons fit %s" % [label, str(outside)])
		else:
			_check_fits(board, label, frame.y, level)
			_check_rail(board, label, n, level, frame.y < 719.5)
			if frame.y < 719.5:
				_check_compact(board, label, level)
		if starved:
			_check(session.is_finished and session.score == 0, "%s: nothing placed ends the level with the score floored at 0 (%d)" % [label, session.score])
			var gain: Label = hud.find_child("GainLabel", true, false) as Label
			var danger: Color = UiStyle.color(&"status.danger")
			_check(gain != null and not gain.get_theme_color(&"font_color").is_equal_approx(danger),
				"%s: the gain '%s' is not drawn in the danger colour" % [label, gain.text if gain != null else ""])
			var status: Label = _part(hud, "Status") as Label
			_check(status.theme_type_variation != UiStyle.LABEL_STATUS_ERROR, "%s: the status line '%s' is no error" % [label, status.text])
	if n == 19 and not starved:
		_check(most == GameTypes.WAITING_CAP, "%s: the marks reach the cap (%d)" % [where, most])
	_check_no_errors(where)
	await _free_waiting_board(board, portrait)


func _free_waiting_board(board: Control, portrait: bool) -> void:
	if portrait:
		await _free_portrait_board(board)
	else:
		await _free_board(board)
	_settings.call("set_font_scale", 1.0)


# ----------------------------------------------------------------------------
# REVEAL (simpler start, HudReveal)
# ----------------------------------------------------------------------------

## Level `n` at `frame` (upright when taller than wide): every id of
## HudReveal.shown_controls() is visible, every other id of CONTROL_IDS is
## not, and the essential controls the level shows are on screen.
func _test_reveal(n: int, frame: Vector2) -> void:
	var upright: bool = frame.y > frame.x
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	_section("reveal: level %d at %s" % [n, at])
	if upright:
		UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	var board: Control = await _make_board(n, frame)
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var shown: Array[StringName] = HudReveal.shown_controls(level, false)
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in HudReveal.CONTROL_IDS:
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null:
			wrong.append("%s missing" % id)
		elif node.is_visible_in_tree() != shown.has(id):
			wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
	_check(wrong.is_empty(), "reveal level %d %s: visible exactly %s %s" % [n, at, str(shown), str(wrong)])
	var label: String = "reveal level %d %s" % [n, at]
	if upright:
		_check_portrait(board, label, n, frame, false)
	else:
		_check_fits(board, label, frame.y, level)
	_check_no_errors("in the reveal pass, level %d at %s" % [n, at])
	if upright:
		await _free_portrait_board(board)
	else:
		await _free_board(board)


## Review Focus 2: 40 Tab presses and 40 Shift+Tab presses on level `n` at
## `frame`; after each the focus owner is visible (never a hidden control).
func _test_focus_walk(n: int, frame: Vector2) -> void:
	var upright: bool = frame.y > frame.x
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	_section("reveal: Tab walk on level %d at %s" % [n, at])
	if upright:
		UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	var board: Control = await _make_board(n, frame)
	await _frames(2)
	var start: Control = root.gui_get_focus_owner()
	if start == null:
		(_any_hud(board).call("first_focus") as Control).grab_focus()
		await _frames(1)
	for shift: bool in [false, true]:
		var hidden: PackedStringArray = PackedStringArray()
		var lost: int = 0
		var seen: Dictionary = {}
		for i: int in 40:
			_tab(shift)
			await _frames(1)
			var owner: Control = root.gui_get_focus_owner()
			if owner == null:
				lost += 1
			elif not owner.is_visible_in_tree():
				hidden.append(str(owner.name))
			else:
				seen[str(owner.name)] = true
		_check(hidden.is_empty() and lost == 0 and seen.size() >= 3,
			"Tab walk level %d %s%s: the focus is on a visible control after every press and moves (at least 3 controls; hidden %s, lost %d; visited %s)"
			% [n, at, " (Shift)" if shift else "", str(hidden), lost, ", ".join(PackedStringArray(seen.keys()))])
	_check_no_errors("in the Tab walk, level %d at %s" % [n, at])
	if upright:
		await _free_portrait_board(board)
	else:
		await _free_board(board)


func _tab(shift: bool) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)
