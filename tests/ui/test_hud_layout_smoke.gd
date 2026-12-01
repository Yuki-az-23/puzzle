extends SceneTree
## HUD layout smoke test (spec 15.34 draft "clean board", 15.14 "HUD fit",
## 15.16, 15.25, 15.29, 15.30). The board screen has no side panel and no
## info strip: the HUD places its parts (the corners, the header lines, the
## help sentence, the gauge, the control rows, Pulse and the key line) in
## the rects of BoardLayout.plan() (Hud.layout_plan()).
##
## Run:
##   $GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd
##
## Passes:
##  - CLEAN BOARD (_test_clean_board()): levels CLEAN_LEVELS at CLEAN_SIZES
##    (window sizes; the board gets UiStyle.content_base_size() of each, in
##    the form Main would pick), and every level at 1280x720 and 960x540,
##    through every wave (planning, replay, after the replay). _check_clean():
##    no node named Panel, ControlPanel, InfoStrip, StripFlow or TrayLine in
##    the HUD; every visible button at least 44 x 44; every visible text at
##    least 12 px; the Levels button in the top leading corner and Settings in
##    the top trailing corner within 16 px (10 upright; times the font scale
##    above 1.0); the grid centred in the width when stacked; Pulse in the
##    bottom trailing corner upright; each part exactly in its plan rect
##    (1 px for the floor / ceil of _put()); every part inside the view
##    unless the plan took page_scroll; the Tutorial pill right after Hint.
##    The give-way steps the plan took past key_line and gaps, at font scale
##    1.0 in English with key hints, must equal LAYOUT_FALLBACKS exactly
##    (both ways, _check_fallbacks()).
##  - Font scale 2.0, Hebrew (mirrored corners), touch (no key line), "Show
##    all controls", the mistakes toggle, the replay in every language: the
##    same _check_clean() rules.
##  - Every tutorial step fits 960x540 and both phones at font scale 1.0 and
##    2.0; the dialog and the HUD language popup upright.
##  - Waiting Observers (spec 15.29), REVEAL (HudReveal) and the Tab walk.
##
## Exit code: number of failed checks (capped at 100). The player's save and
## settings are never written: both point at scratch files for the run.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const WavePreview := preload("res://src/ui/wave_preview.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const Hud := preload("res://src/ui/hud.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const ObserversReadout := preload("res://src/ui/observers_readout.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_hud_layout_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_hud_layout_settings.cfg"
## CLEAN BOARD: the levels and the window sizes measured through every wave.
const CLEAN_LEVELS: Array[int] = [1, 5, 9, 13, 18, 23, 25]
const CLEAN_SIZES: Array[Vector2] = [
	Vector2(1280.0, 720.0), Vector2(1024.0, 600.0), Vector2(960.0, 540.0),
	Vector2(1366.0, 1024.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0),
]
## Every level is also measured at these two sizes.
const SWEEP_SIZES: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]
## The nodes of the side panel and the info strip, which are gone.
const GONE: Array[String] = ["Panel", "ControlPanel", "InfoStrip", "StripFlow", "TrayLine"]
## Where the plan gives way past key_line and gaps at font scale 1.0 in
## English with key hints: "size level step reason", the size the window's.
## The pass fails when the steps the plans took differ from this list.
const LAYOUT_FALLBACKS: PackedStringArray = [
	"1280x720 8 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 9 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 10 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 11 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 12 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 13 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 13 help_one_line stacked until the wings (Task 14)",
	"1280x720 14 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 14 help_one_line stacked until the wings (Task 14)",
	"1280x720 15 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 15 help_one_line stacked until the wings (Task 14)",
	"1280x720 16 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 16 help_one_line stacked until the wings (Task 14)",
	"1280x720 17 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 17 help_one_line stacked until the wings (Task 14)",
	"1280x720 18 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 18 help_one_line stacked until the wings (Task 14)",
	"1280x720 18 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 19 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 19 help_one_line stacked until the wings (Task 14)",
	"1280x720 19 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 20 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 20 help_one_line stacked until the wings (Task 14)",
	"1280x720 20 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 21 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 21 help_one_line stacked until the wings (Task 14)",
	"1280x720 21 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 22 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 22 help_one_line stacked until the wings (Task 14)",
	"1280x720 22 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 23 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 23 help_one_line stacked until the wings (Task 14)",
	"1280x720 23 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 24 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 24 help_one_line stacked until the wings (Task 14)",
	"1280x720 24 cell_to_floor stacked until the wings (Task 14)",
	"1280x720 25 level_line_in_corners stacked until the wings (Task 14)",
	"1280x720 25 help_one_line stacked until the wings (Task 14)",
	"1280x720 25 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 5 level_line_in_corners stacked until the wings (Task 14)",
	"1024x600 5 help_one_line stacked until the wings (Task 14)",
	"1024x600 5 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 9 level_line_in_corners stacked until the wings (Task 14)",
	"1024x600 9 help_one_line stacked until the wings (Task 14)",
	"1024x600 9 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 13 level_line_in_corners stacked until the wings (Task 14)",
	"1024x600 13 help_one_line stacked until the wings (Task 14)",
	"1024x600 13 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 18 level_line_in_corners stacked until the wings (Task 14)",
	"1024x600 18 help_one_line stacked until the wings (Task 14)",
	"1024x600 18 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 23 level_line_in_corners stacked until the wings (Task 14)",
	"1024x600 23 help_one_line stacked until the wings (Task 14)",
	"1024x600 23 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 25 level_line_in_corners stacked until the wings (Task 14)",
	"1024x600 25 help_one_line stacked until the wings (Task 14)",
	"1024x600 25 cell_to_floor stacked until the wings (Task 14)",
	"1024x600 25 page_scroll stacked until the wings (Task 14)",
	"960x540 4 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 5 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 5 help_one_line stacked until the wings (Task 14)",
	"960x540 5 cell_to_floor stacked until the wings (Task 14)",
	"960x540 6 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 6 help_one_line stacked until the wings (Task 14)",
	"960x540 6 cell_to_floor stacked until the wings (Task 14)",
	"960x540 7 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 7 help_one_line stacked until the wings (Task 14)",
	"960x540 7 cell_to_floor stacked until the wings (Task 14)",
	"960x540 8 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 8 help_one_line stacked until the wings (Task 14)",
	"960x540 8 cell_to_floor stacked until the wings (Task 14)",
	"960x540 9 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 9 help_one_line stacked until the wings (Task 14)",
	"960x540 9 cell_to_floor stacked until the wings (Task 14)",
	"960x540 10 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 10 help_one_line stacked until the wings (Task 14)",
	"960x540 10 cell_to_floor stacked until the wings (Task 14)",
	"960x540 11 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 11 help_one_line stacked until the wings (Task 14)",
	"960x540 11 cell_to_floor stacked until the wings (Task 14)",
	"960x540 12 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 12 help_one_line stacked until the wings (Task 14)",
	"960x540 12 cell_to_floor stacked until the wings (Task 14)",
	"960x540 13 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 13 help_one_line stacked until the wings (Task 14)",
	"960x540 13 cell_to_floor stacked until the wings (Task 14)",
	"960x540 14 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 14 help_one_line stacked until the wings (Task 14)",
	"960x540 14 cell_to_floor stacked until the wings (Task 14)",
	"960x540 15 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 15 help_one_line stacked until the wings (Task 14)",
	"960x540 15 cell_to_floor stacked until the wings (Task 14)",
	"960x540 16 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 16 help_one_line stacked until the wings (Task 14)",
	"960x540 16 cell_to_floor stacked until the wings (Task 14)",
	"960x540 17 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 17 help_one_line stacked until the wings (Task 14)",
	"960x540 17 cell_to_floor stacked until the wings (Task 14)",
	"960x540 18 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 18 help_one_line stacked until the wings (Task 14)",
	"960x540 18 cell_to_floor stacked until the wings (Task 14)",
	"960x540 19 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 19 help_one_line stacked until the wings (Task 14)",
	"960x540 19 cell_to_floor stacked until the wings (Task 14)",
	"960x540 20 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 20 help_one_line stacked until the wings (Task 14)",
	"960x540 20 cell_to_floor stacked until the wings (Task 14)",
	"960x540 21 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 21 help_one_line stacked until the wings (Task 14)",
	"960x540 21 cell_to_floor stacked until the wings (Task 14)",
	"960x540 22 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 22 help_one_line stacked until the wings (Task 14)",
	"960x540 22 cell_to_floor stacked until the wings (Task 14)",
	"960x540 23 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 23 help_one_line stacked until the wings (Task 14)",
	"960x540 23 cell_to_floor stacked until the wings (Task 14)",
	"960x540 24 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 24 help_one_line stacked until the wings (Task 14)",
	"960x540 24 cell_to_floor stacked until the wings (Task 14)",
	"960x540 25 level_line_in_corners stacked until the wings (Task 14)",
	"960x540 25 help_one_line stacked until the wings (Task 14)",
	"960x540 25 cell_to_floor stacked until the wings (Task 14)",
	"960x540 25 page_scroll stacked until the wings (Task 14)",
	"390x664 1 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 1 help_one_line header lines until Tasks 10 and 16",
	"390x664 5 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 5 help_one_line header lines until Tasks 10 and 16",
	"390x664 5 cell_to_floor header lines until Tasks 10 and 16",
	"390x664 5 page_scroll header lines until Tasks 10 and 16",
	"390x664 9 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 9 help_one_line header lines until Tasks 10 and 16",
	"390x664 9 cell_to_floor header lines until Tasks 10 and 16",
	"390x664 9 page_scroll header lines until Tasks 10 and 16",
	"390x664 13 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 13 help_one_line header lines until Tasks 10 and 16",
	"390x664 13 cell_to_floor header lines until Tasks 10 and 16",
	"390x664 18 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 18 help_one_line header lines until Tasks 10 and 16",
	"390x664 18 cell_to_floor header lines until Tasks 10 and 16",
	"390x664 18 page_scroll header lines until Tasks 10 and 16",
	"390x664 23 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 23 help_one_line header lines until Tasks 10 and 16",
	"390x664 23 cell_to_floor header lines until Tasks 10 and 16",
	"390x664 23 page_scroll header lines until Tasks 10 and 16",
	"390x664 25 level_line_in_corners header lines until Tasks 10 and 16",
	"390x664 25 help_one_line header lines until Tasks 10 and 16",
	"390x664 25 cell_to_floor header lines until Tasks 10 and 16",
	"390x664 25 page_scroll header lines until Tasks 10 and 16",
	"360x560 1 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 1 help_one_line header lines until Tasks 10 and 16",
	"360x560 1 cell_to_floor the upright target is the width cell",
	"360x560 5 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 5 help_one_line header lines until Tasks 10 and 16",
	"360x560 5 cell_to_floor header lines until Tasks 10 and 16",
	"360x560 9 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 9 help_one_line header lines until Tasks 10 and 16",
	"360x560 9 cell_to_floor header lines until Tasks 10 and 16",
	"360x560 9 page_scroll header lines until Tasks 10 and 16",
	"360x560 13 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 13 help_one_line header lines until Tasks 10 and 16",
	"360x560 13 cell_to_floor header lines until Tasks 10 and 16",
	"360x560 13 page_scroll header lines until Tasks 10 and 16",
	"360x560 18 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 18 help_one_line header lines until Tasks 10 and 16",
	"360x560 18 cell_to_floor header lines until Tasks 10 and 16",
	"360x560 18 page_scroll header lines until Tasks 10 and 16",
	"360x560 23 tray_words four tiles and Pulse need more than 340 points",
	"360x560 23 tray_row four tiles and Pulse need more than 340 points",
	"360x560 23 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 23 help_one_line header lines until Tasks 10 and 16",
	"360x560 23 cell_to_floor header lines until Tasks 10 and 16",
	"360x560 23 page_scroll header lines until Tasks 10 and 16",
	"360x560 25 tray_words four tiles and Pulse need more than 340 points",
	"360x560 25 tray_row four tiles and Pulse need more than 340 points",
	"360x560 25 level_line_in_corners header lines until Tasks 10 and 16",
	"360x560 25 help_one_line header lines until Tasks 10 and 16",
	"360x560 25 cell_to_floor header lines until Tasks 10 and 16",
	"360x560 25 page_scroll header lines until Tasks 10 and 16",
]
## Languages whose replay is measured (_test_replay_fit()): English and the
## longest "Skip" + Space labels.
const REPLAY_LANGUAGES: Array[StringName] = [&"en", &"ru", &"uk", &"nl", &"pl", &"rm", &"he"]
## Portrait frames (spec 15.25): an iPhone's page area in Safari and the floor.
const PORTRAIT_FRAMES: Array[Vector2] = [Vector2(390.0, 664.0), Vector2(360.0, 560.0)]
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
## CONTEXT BUTTONS (spec 15.34 draft): revealed ids that stand beside a
## selected operator, on screen only while it is selected.
const CONTEXT_IDS: Array[StringName] = [&"RotateButton", &"RemoveButton"]
const REVEAL_FRAMES: Array[Vector2] = [
	Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0),
]
## The plan rect id of each HUD part that _check_clean() compares (the rows
## by BoardLayout's row_holds).
const PART_OF_RECT: Dictionary = {
	&"levels": "menu_button", &"settings": "settings_button", &"flag": "language_picker",
	&"level_line": "_level_label", &"count_line": "_count_line", &"combo_line": "_combo_line",
	&"help": "_status_label", &"gauge": "entropy_gauge", &"pulse": "pulse_button", &"key_line": "key_line",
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
## Engine errors already reported by _check_no_errors().
var _errors_seen: int = 0
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _real_save_path: String = ""
var _real_settings_path: String = ""
## CLEAN BOARD: "size level step" -> true for every give-way step past
## key_line and gaps the measured plans took (_record_steps()).
var _taken: Dictionary = {}
## Whether _record_steps() records now (font 1.0, English, key hints).
var _recording: bool = false


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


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

	# CLEAN BOARD: the levels at every size, every level at two sizes.
	_recording = true
	var done: Dictionary = {}
	for window: Vector2 in CLEAN_SIZES:
		for n: int in CLEAN_LEVELS:
			done["%s %d" % [_size_name(window), n]] = true
			await _test_clean_board(n, window)
	for window: Vector2 in SWEEP_SIZES:
		for n: int in range(1, count + 1):
			if not done.has("%s %d" % [_size_name(window), n]):
				await _test_clean_board(n, window)
	_recording = false
	_check_fallbacks()

	# Font scale 2.0.
	_settings.call("set_font_scale", 2.0)
	for n: int in [23, 25]:
		await _test_clean_board(n, Vector2(1280.0, 720.0))
	await _test_clean_board(25, Vector2(960.0, 540.0))
	await _test_clean_board(25, Vector2(390.0, 664.0))
	await _test_clean_board(21, Vector2(360.0, 560.0))
	_settings.call("set_font_scale", 1.0)
	# Hebrew: the corners and Pulse mirror, the board stays left to right.
	_settings.call("set_language", &"he")
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0)]:
		for n: int in [10, 25]:
			await _test_clean_board(n, window)
	_settings.call("set_language", I18n.ENGLISH)
	# Touch phones (spec 15.23): no key line.
	for window: Vector2 in [Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		await _test_touch(23, window)
	# "Show all controls" on the first level.
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		await _test_show_all(1, window)
	# The mistakes toggle shown ("Retry and show my mistakes").
	for window: Vector2 in [Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		for n: int in [13, 23, 25]:
			await _test_mistakes(n, window)
	# The replay (Skip on Pulse) in every language at font scale 2.0.
	_settings.call("set_font_scale", 2.0)
	for code: StringName in REPLAY_LANGUAGES:
		await _test_replay_fit(23, code)
	_settings.call("set_font_scale", 1.0)
	# Every tutorial step fits.
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for n: int in range(1, count + 1):
			await _test_tutorial_fit(n, Vector2(960.0, 540.0), scale)
		for frame: Vector2 in PORTRAIT_FRAMES:
			for n: int in range(1, count + 1):
				await _test_portrait_tutorial(n, frame, scale)
			await _test_portrait_dialog(frame, scale)
			await _test_portrait_popup(frame, scale)
	_settings.call("set_font_scale", 1.0)
	# REVEAL (simpler start): what each level shows, and Tab never lands on
	# a hidden control.
	for frame: Vector2 in REVEAL_FRAMES:
		for n: int in REVEAL_LEVELS:
			await _test_reveal(n, frame)
	for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(390.0, 664.0)]:
		await _test_focus_walk(1, frame)
	# The count line (spec 15.34 draft, design B.3): wave, score, star
	# marks, the Observers readout; the score's gain; the wait chip.
	for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(390.0, 664.0)]:
		await _test_count_line(19, frame)
	# Waiting Observers (spec 15.29): an unfed wave and a starved one.
	for n: int in WAITING_UNFED:
		for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]:
			for scale: float in [1.0, 2.0]:
				await _test_waiting(n, frame, scale, false)
				await _test_waiting(n, frame, scale, true)
		for frame: Vector2 in PORTRAIT_FRAMES:
			await _test_waiting(n, frame, 1.0, false)
			await _test_waiting(n, frame, 1.0, true)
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


## "1280x720" for a window size.
static func _size_name(window: Vector2) -> String:
	return "%dx%d" % [roundi(window.x), roundi(window.y)]


## True when Main would lay a window of `window` points out upright.
static func _upright(window: Vector2) -> bool:
	return UiStyle.is_portrait(window, false)


## The board's frame for a window of `window` points (Main's content scale
## size), in the form Main would pick.
static func _frame_for(window: Vector2) -> Vector2:
	var form: StringName = UiStyle.FORM_UPRIGHT if _upright(window) else UiStyle.FORM_LANDSCAPE
	return Vector2(UiStyle.content_base_size(window, 1.0, form))


## A board for a window of `window` points: the form set as Main sets it
## (put back by _free_any_board()).
func _make_any_board(n: int, window: Vector2) -> Control:
	if _upright(window):
		return await _make_portrait_board(n, _frame_for(window))
	return await _make_board(n, _frame_for(window))


func _free_any_board(board: Control) -> void:
	await _free_portrait_board(board)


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


## The HUD wherever it is (a PageScroll moves it under the board's page).
func _any_hud(board: Control) -> Control:
	return board.find_child("HUD", true, false) as Control


func _part(hud: Control, node_name: String) -> Control:
	return hud.find_child(node_name, true, false) as Control


## A portrait board: the form is set before the board is built (as Main does)
## and put back by _free_portrait_board().
func _make_portrait_board(n: int, frame: Vector2) -> Control:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	return await _make_board(n, frame)


func _free_portrait_board(board: Control) -> void:
	await _free_board(board)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## CLEAN BOARD: level `n` for a window of `window` through every wave:
## planning, replay and the planning after the replay, each held to
## _check_clean(), with the readouts, the banner, the score and the combos.
func _test_clean_board(n: int, window: Vector2) -> void:
	var at: String = _size_name(window)
	var fs: float = ThemePalette.font_scale()
	var where: String = "level %d at %s%s%s" % [n, at, " font %.1f" % fs if fs > 1.0 else "", " " + I18n.language() if I18n.language() != I18n.ENGLISH else ""]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var level: LevelData = board.get("level") as LevelData
	if session == null or level == null or _any_hud(board) == null:
		_check(false, "%s: board, session and HUD exist" % where)
		await _free_any_board(board)
		return
	# The texts are checked in English only (the other passes check the
	# layout in another language).
	var english: bool = I18n.language() == I18n.ENGLISH
	var label: String = "%s plan" % where
	_check_clean(board, label, n, window)
	_check_hidden(board, label, level)
	_check_icon_buttons(board, label, _reach(board))
	_check_score_height(board, label)
	if english:
		_check_one_readout(board, label, "Next wave")
		_check_score_marks(board, label, level)
		_check_combos(board, label, level, false)
	var wave: int = 0
	while not session.is_finished and wave < 40:
		wave += 1
		if wave > 1:
			label = "%s wave %d plan" % [where, wave]
			_check_clean(board, label + " (after the replay)", n, window)
			if english:
				_check_one_readout(board, label + " (after the replay)", "Next wave")
				_check_banner(board, label, wave - 1)
		board.call("play_solution_step")
		await _frames(1)
		if wave > 1:
			_check_clean(board, label, n, window)
		board.call("start_pulse")
		await _frames(4)
		label = "%s wave %d replay" % [where, wave]
		_check(bool(board.call("is_replaying")), "%s: the replay runs" % label)
		if english:
			_check_one_readout(board, label, "This wave")
		_check_clean(board, label, n, window)
		board.call("skip_replay")
		await _frames(2)
	_check(session.outcome == GameTypes.OUTCOME_WIN, "%s: the stored solution wins" % where)
	_check_clean(board, "%s won" % where, n, window)
	if english:
		_check_combos(board, "%s won" % where, level, true)
		var preview: WavePreview = _any_hud(board).get("wave_preview") as WavePreview
		_check(preview.accessibility_name == "No more waves.", "%s: the wave list says '%s' at the end" % [where, preview.accessibility_name])
	_check_no_errors(where)
	await _free_any_board(board)


## The board's page where it scrolls (the plan took page_scroll), else an
## empty rect (the board's own rect is used).
func _reach(board: Control) -> Rect2:
	var hud: Control = _any_hud(board)
	if hud == null or hud.get_parent() == board:
		return Rect2()
	return hud.get_global_rect()


## The clean board's rules (header, CLEAN BOARD) on `board`, level `n`, for
## a window of `window`; records the plan's give-way steps (_record_steps()).
func _check_clean(board: Control, label: String, n: int, window: Vector2) -> void:
	var hud: Control = _any_hud(board)
	if hud == null:
		_check(false, "%s: the HUD exists" % label)
		return
	var plan: Dictionary = hud.call("layout_plan")
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var steps: Array = plan.get(&"steps", []) as Array
	var view: Vector2 = hud.get("_plan_for") as Vector2
	var origin: Vector2 = hud.global_position
	var upright: bool = UiStyle.portrait_form()
	var rtl: bool = I18n.is_rtl()
	var fs: float = ThemePalette.font_scale()
	var paged: bool = steps.has(&"page_scroll")
	_record_steps(window, n, steps)
	# No side panel and no strip.
	var gone: PackedStringArray = PackedStringArray()
	for node_name: String in GONE:
		if hud.find_child(node_name, true, false) != null:
			gone.append(node_name)
	_check(gone.is_empty(), "%s: no side panel or strip node %s" % [label, str(gone)])
	# 44 px targets and 12 px text.
	var small: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node as BaseButton
		if button.is_visible_in_tree() and (button.size.x < 43.5 or button.size.y < 43.5):
			small.append("%s %s" % [button.name, str(button.size)])
	_check(small.is_empty(), "%s: every visible button is at least 44 x 44 %s" % [label, str(small)])
	var tiny: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Label", true, false):
		var text_label: Label = node as Label
		if text_label.is_visible_in_tree() and not text_label.text.is_empty() and text_label.get_theme_font_size(&"font_size") < 12:
			tiny.append("%s %d" % [text_label.name, text_label.get_theme_font_size(&"font_size")])
	for node: Node in hud.find_children("*", "RichTextLabel", true, false):
		var rich: RichTextLabel = node as RichTextLabel
		if rich.is_visible_in_tree() and not rich.text.is_empty() and rich.get_theme_font_size(&"normal_font_size") < 12:
			tiny.append("%s %d" % [rich.name, rich.get_theme_font_size(&"normal_font_size")])
	_check(tiny.is_empty(), "%s: every visible text is at least 12 px %s" % [label, str(tiny)])
	# Each part in its rect.
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in PART_OF_RECT:
		var part: Control = hud.get(PART_OF_RECT[id]) as Control
		if not rects.has(id) or part == null or not part.is_visible_in_tree():
			continue
		_compare(wrong, String(id), part, rects[id], origin)
	var holds: Dictionary = plan.get(&"row_holds", {}) as Dictionary
	for id: StringName in [&"row", &"row_2", &"row_3"]:
		if not rects.has(id):
			continue
		var held: Control = hud.get("operator_tray") if StringName(holds.get(id, &"all")) == &"tray" else hud.get("_button_row")
		_compare(wrong, String(id), held, rects[id], origin)
	_check(wrong.is_empty(), "%s: every part is in its plan rect %s" % [label, str(wrong)])
	# The corners.
	var edge: float = (10.0 if upright else 16.0) * maxf(1.0, fs) + 0.5
	var levels: Rect2 = (hud.get("menu_button") as Control).get_global_rect()
	var settings: Rect2 = (hud.get("settings_button") as Control).get_global_rect()
	var lead_gap: float = (origin.x + view.x - levels.end.x) if rtl else (levels.position.x - origin.x)
	var trail_gap: float = (settings.position.x - origin.x) if rtl else (origin.x + view.x - settings.end.x)
	_check(lead_gap >= -0.5 and lead_gap <= edge and levels.position.y - origin.y <= edge
			and trail_gap >= -0.5 and trail_gap <= edge and settings.position.y - origin.y <= edge,
		"%s: Levels in the top %s corner and Settings in the top %s corner (%s, %s)" % [label,
			"right" if rtl else "left", "left" if rtl else "right", str(levels), str(settings)])
	# The grid centred in the width when stacked.
	var grid: Control = board.find_child("GridContainer", true, false) as Control
	if plan.get(&"arrangement") == &"stacked" and grid != null:
		var grid_rect: Rect2 = grid.get_global_rect()
		var middle: float = origin.x + view.x * 0.5
		_check(absf(grid_rect.get_center().x - middle) <= 1.0,
			"%s: the grid is centred in the width (%.1f, the middle %.1f)" % [label, grid_rect.get_center().x, middle])
		if rects.has(&"board"):
			var board_rect: Rect2 = rects[&"board"]
			_check(Rect2(origin + board_rect.position, board_rect.size).grow(1.0).encloses(grid_rect),
				"%s: the grid %s lies in the plan's board %s" % [label, str(grid_rect), str(board_rect)])
	# Pulse in the bottom trailing corner upright.
	if upright and rects.has(&"pulse"):
		var pulse: Rect2 = rects[&"pulse"]
		var lowest: float = 0.0
		var outer: bool = true
		for id: Variant in rects:
			if id == &"key_line" or id == &"pulse":
				continue
			var other: Rect2 = rects[id]
			lowest = maxf(lowest, other.end.y)
			if other.end.y > pulse.position.y + 0.5:
				outer = outer and (other.position.x >= pulse.end.x - 0.5 if rtl else other.end.x <= pulse.position.x + 0.5) \
					or (other.end.y <= pulse.position.y + 0.5)
		_check(pulse.end.y >= lowest - 0.5 and outer,
			"%s: Pulse %s is in the bottom %s corner" % [label, str(pulse), "left" if rtl else "right"])
	# Inside the view unless the page scrolls.
	if not paged:
		var outside: PackedStringArray = PackedStringArray()
		var frame: Rect2 = Rect2(origin, view).grow(0.5)
		for id: Variant in rects:
			var rect: Rect2 = rects[id]
			if not frame.encloses(Rect2(origin + rect.position, rect.size)):
				outside.append("%s %s" % [id, str(rect)])
		_check(outside.is_empty(), "%s: every part is inside the view %s" % [label, str(outside)])
	# The Tutorial pill right after Hint.
	var hint: Control = hud.get("hint_button") as Control
	var tutorial: Control = hud.get("tutorial_button") as Control
	if hint != null and tutorial != null and hint.is_visible_in_tree() and tutorial.is_visible_in_tree():
		var after: Control = null
		var parent: Node = hint.get_parent()
		for i: int in range(hint.get_index() + 1, parent.get_child_count()):
			var sibling: Control = parent.get_child(i) as Control
			if sibling != null and sibling.visible:
				after = sibling
				break
		_check(after == tutorial, "%s: the Tutorial pill comes right after Hint (%s)" % [label, after.name if after != null else "nothing"])


## Adds to `wrong` when `part`'s rect is not `rect` (HUD coordinates) within
## 1 px.
func _compare(wrong: PackedStringArray, id: String, part: Control, rect: Rect2, origin: Vector2) -> void:
	if part == null:
		wrong.append("%s missing" % id)
		return
	var got: Rect2 = part.get_global_rect()
	var want: Rect2 = Rect2(origin + rect.position, rect.size)
	if (got.position - want.position).abs().x > 1.0 or (got.position - want.position).abs().y > 1.0 \
			or (got.size - want.size).abs().x > 1.0 or (got.size - want.size).abs().y > 1.0:
		wrong.append("%s %s, planned %s" % [id, str(got), str(want)])


## CLEAN BOARD: notes every give-way step past key_line and gaps in `steps`
## (font scale 1.0, English, key hints only).
func _record_steps(window: Vector2, n: int, steps: Array) -> void:
	if not _recording or not is_equal_approx(ThemePalette.font_scale(), 1.0) or I18n.language() != I18n.ENGLISH or not Keycap.hints_shown():
		return
	for step: Variant in steps:
		if step == &"key_line" or step == &"gaps":
			continue
		_taken["%s %d %s" % [_size_name(window), n, String(step)]] = true


## CLEAN BOARD: the steps taken equal LAYOUT_FALLBACKS exactly.
func _check_fallbacks() -> void:
	var listed: Dictionary = {}
	for line: String in LAYOUT_FALLBACKS:
		var words: PackedStringArray = line.split(" ", false)
		_check(words.size() >= 4, "LAYOUT_FALLBACKS '%s' has a size, a level, a step and a reason" % line)
		if words.size() >= 3:
			listed["%s %s %s" % [words[0], words[1], words[2]]] = true
	var extra: PackedStringArray = PackedStringArray()
	for key: String in _taken:
		if not listed.has(key):
			extra.append(key)
	var unused: PackedStringArray = PackedStringArray()
	for key: String in listed:
		if not _taken.has(key):
			unused.append(key)
	extra.sort()
	unused.sort()
	for key: String in extra:
		print("  TAKEN, NOT LISTED: %s" % key)
	_check(extra.is_empty() and unused.is_empty(),
		"the give-way steps taken equal LAYOUT_FALLBACKS (taken, not listed: %s; listed, not taken: %s)" % [str(extra), str(unused)])


## Touch phones (spec 15.23): level `n` with key hints hidden has no key
## line and keeps the clean board's rules.
func _test_touch(n: int, window: Vector2) -> void:
	var where: String = "touch level %d at %s" % [n, _size_name(window)]
	_section(where)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var line: Control = hud.get("key_line") as Control
	_check(line == null or not line.is_visible_in_tree(), "%s: no key line" % where)
	_check(not ((hud.call("layout_plan") as Dictionary).get(&"rects", {}) as Dictionary).has(&"key_line"),
		"%s: the plan keeps no room for a key line" % where)
	_check_clean(board, where, n, window)
	_check_icon_buttons(board, where, _reach(board))
	_check_no_errors(where)
	await _free_any_board(board)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## "Show all controls" (Settings, Display): every by-level control is on
## level `n`, and the clean board's rules hold.
func _test_show_all(n: int, window: Vector2) -> void:
	var where: String = "show all controls level %d at %s" % [n, _size_name(window)]
	_section(where)
	_settings.call("set_show_all_controls", true)
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var shown: Array[StringName] = HudReveal.shown_controls(level, true)
	var hidden: PackedStringArray = PackedStringArray()
	for id: StringName in shown:
		var node: Control = hud.find_child(String(id), true, false) as Control
		# CONTEXT_IDS: revealed by their own `visible` (on screen beside a
		# selected operator only).
		if node == null or not (node.visible if CONTEXT_IDS.has(id) else node.is_visible_in_tree()):
			if id != &"TutorialButton" and id != &"ComboGoals":
				hidden.append(String(id))
	_check(hidden.is_empty(), "%s: every control HudReveal shows is visible %s" % [where, str(hidden)])
	_check_clean(board, where, n, window)
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_show_all_controls", false)


## The mistakes toggle shown ("Retry and show my mistakes") on level `n`:
## it joins the control row and the clean board's rules hold.
func _test_mistakes(n: int, window: Vector2) -> void:
	var where: String = "mistakes toggle level %d at %s" % [n, _size_name(window)]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	hud.call("set_mistakes_available", true, true)
	await _frames(3)
	var toggle: Control = hud.find_child("MistakesButton", true, false) as Control
	_check(toggle != null and toggle.is_visible_in_tree(), "%s: the toggle is shown" % where)
	_check_clean(board, where, n, window)
	_check_icon_buttons(board, where, _reach(board))
	_check_no_errors(where)
	await _free_any_board(board)


## Level `n`'s first replay at 960x540 in language `code`: Pulse shows
## Skip in its rect and the clean board's rules hold.
func _test_replay_fit(n: int, code: StringName) -> void:
	var window: Vector2 = Vector2(960.0, 540.0)
	var where: String = "replay level %d at 960x540 %s font %.1f" % [n, code, ThemePalette.font_scale()]
	_section(where)
	_settings.call("set_language", code)
	var board: Control = await _make_any_board(n, window)
	board.call("play_solution_step")
	await _frames(1)
	board.call("start_pulse")
	await _frames(4)
	_check(bool(board.call("is_replaying")), "%s: the replay runs" % where)
	_check_clean(board, where, n, window)
	board.call("skip_replay")
	await _frames(2)
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_language", I18n.ENGLISH)


## REVEAL: every id of HudReveal.CONTROL_IDS the level does not show is not
## on screen (the tiles by their tray, the rest anywhere in the HUD).
## The context buttons (CONTEXT_IDS) are on screen only beside a selected
## operator (test_board_smoke _test_context_buttons()), so their reveal is
## their own `visible`.
func _check_hidden(board: Control, label: String, level: LevelData) -> void:
	var hud: Control = _any_hud(board)
	var shown: Array[StringName] = HudReveal.shown_controls(level, false)
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in HudReveal.CONTROL_IDS:
		if id == &"PulseTimer":
			# The countdown is drawn on Pulse (PulseFace), not a node of its own.
			var face: Object = hud.get(&"pulse_face") as Object
			if face == null or bool(face.get(&"revealed")) != shown.has(id):
				wrong.append("%s %s" % [id, "missing" if face == null else ("hidden" if shown.has(id) else "shown")])
			continue
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null:
			wrong.append("%s missing" % id)
		elif (node.visible if CONTEXT_IDS.has(id) else node.is_visible_in_tree()) != shown.has(id):
			# The Tutorial pill is also hidden on a level with no tutorial,
			# and ComboGoals while it has no goals: shown ids may be hidden.
			if not shown.has(id) or not (id == &"TutorialButton" or id == &"ComboGoals"):
				wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
	_check(wrong.is_empty(), "%s: the HUD shows exactly what HudReveal says %s" % [label, str(wrong)])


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


## One wave / turn readout and one per-source wave list.
func _check_one_readout(board: Control, label: String, caption: String) -> void:
	var hud: Control = _any_hud(board)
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
	var score: ScoreDisplay = _any_hud(board).get("score_display") as ScoreDisplay
	var marks: PackedStringArray = score.star_marks()
	var stars: Control = score.get_node_or_null("Stars") as Control
	_check(marks.size() == 3 and marks[0] == "win" and marks[1].replace(",", "") == str(level.star_2)
		and marks[2].replace(",", "") == str(level.star_3) and stars != null and stars.size.x > 40.0 and stars.size.y > 20.0,
		"%s: star marks %s under the stars" % [label, str(marks)])
	_check(score.accessibility_description.contains("%d points" % level.star_2) and score.accessibility_description.contains("%d points" % level.star_3),
		"%s: the marks are in the accessible description" % label)


## The ScoreDisplay keeps its height when a combo multiplier and a gain
## appear (the worst case: a large score, a x9 combo, a five-digit gain).
func _check_score_height(board: Control, label: String) -> void:
	var score: ScoreDisplay = _any_hud(board).get("score_display") as ScoreDisplay
	var plain: float = score.get_combined_minimum_size().y
	var before: int = score.get_score()
	score.set_score(99999)
	score.set_multiplier(9)
	score.set_gain(99999)
	var with_combo: float = score.get_combined_minimum_size().y
	score.set_multiplier(1)
	score.clear_gain()
	score.set_score(before)
	_check(is_equal_approx(plain, with_combo), "%s: the score keeps its height with a combo shown (%.0f / %.0f px)" % [label, plain, with_combo])


## The banner after wave `wave` (1-based) names the wave and never says
## "Turn"; the status line does not repeat it.
func _check_banner(board: Control, label: String, wave: int) -> void:
	var banner: Label = board.get("_banner_label") as Label
	var text: String = banner.text if banner != null else ""
	var status: Label = _part(_any_hud(board), "Status") as Label
	var status_text: String = status.text.strip_edges() if status != null else ""
	_check(text.begins_with("Wave %d: +" % wave) and not text.contains("Turn") and not status_text.is_empty() and not text.contains(status_text),
		"%s: the banner says '%s', the status '%s'" % [label, text.replace("\n", " | "), status_text])


func _check_combos(board: Control, label: String, level: LevelData, expect_done: bool) -> void:
	var goals: ComboGoals = _any_hud(board).get("combo_goals") as ComboGoals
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


## Level `n` on `frame` at font scale `scale` (upright when the frame is):
## wave 1 leaves its waiting Observer unfed (WAITING_UNFED) and the stored
## solution plays on, or (`starved`) wave 1 is fired with nothing placed.
## After each replay the marks show on the HUD readout and the cell, the
## readout never widens, and the size's layout rules hold.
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
	var readout: Control = hud.get("observers_readout") as Control
	var rows: Vector2 = readout.call("strip_size", 100000.0)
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
		_check(int(hud.call("zone_waiting_marks", index)) == marks, "%s: the HUD readout holds %d mark(s)" % [label, marks])
		_check(cell != null and int(cell.call("waiting_marks")) == marks and int(cell.get("need")) == session.zone_need(index),
			"%s: the cell shows %d mark(s) and need %d" % [label, marks, session.zone_need(index)])
		var now: Vector2 = readout.call("strip_size", 100000.0)
		_check(now.is_equal_approx(rows), "%s: the Observers readout keeps its size (%s, at the start %s)" % [label, str(now), str(rows)])
		_check_clean(board, label, n, frame)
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


## COUNT LINE: level `n` at `frame` (upright when taller than wide). The
## count line holds the wave readout, the score and the Observers readout in
## that order; the readout takes the focus and speaks spoken_for() of the
## zones; upright the wait chip carries the marks once the cell is under
## WAIT_CHIP_BELOW; a wave's end shows a "+" gain for GAIN_SECONDS (driven
## with step()) that never moves the score, and under reduced motion
## nothing moves at all.
func _test_count_line(n: int, frame: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var portrait: bool = UiStyle.is_portrait(frame, false)
	var where: String = "count line: level %d at %s" % [n, at]
	_section(where)
	var board: Control = null
	if portrait:
		board = await _make_portrait_board(n, frame)
	else:
		board = await _make_board(n, frame)
	var session: GameSession = board.get("session") as GameSession
	var hud: Hud = _any_hud(board) as Hud
	_check(session != null and hud != null, "%s: board, session and HUD exist" % where)
	if session == null or hud == null:
		await _free_waiting_board(board, portrait)
		return
	var readout: ObserversReadout = hud.observers_readout
	var score: ScoreDisplay = hud.score_display
	# The order of the count line.
	var line: Control = hud.get("_count_line") as Control
	var order: Array[Control] = []
	for child: Node in line.get_children():
		if child is Control and (child as Control).visible:
			order.append(child as Control)
	var want: Array[Control] = [hud.wave_indicator, score, readout]
	_check(order.slice(0, 3) == want, "%s: the count line reads wave, score, Observers (%s)" % [where, ", ".join(order.map(func(c: Control) -> String: return String(c.name)))])
	var level: LevelData = board.get("level") as LevelData
	_check(score.star_marks() == PackedStringArray([I18n.t("win"), I18n.group_digits(level.star_2), I18n.group_digits(level.star_3)]),
		"%s: the star marks stand with the score (%s)" % [where, ", ".join(score.star_marks())])
	# The readout: focusable, and it speaks every Observer.
	var zones: Array[Dictionary] = hud.get("_zones")
	_check(readout.visible and readout.focus_mode == Control.FOCUS_ALL, "%s: the Observers readout is shown and takes the focus" % where)
	_check(readout.accessibility_description == ObserversReadout.spoken_for(zones),
		"%s: its description is spoken_for() of the zones (%s)" % [where, readout.accessibility_description])
	_check(readout.shown_text() == ObserversReadout.text_for(ObserversReadout.satisfied(zones), zones.size()),
		"%s: it shows %s" % [where, readout.shown_text()])
	readout.grab_focus()
	await _frames(1)
	_check(readout.has_focus(), "%s: the readout holds the focus" % where)
	# One wave with the waiting Observer left unfed, then the gain.
	board.call("play_solution_step")
	session.apply_actions(WAITING_UNFED[n])
	board.call("refresh_from_session")
	await _frames(1)
	var score_at: Vector2 = score.get_node("ScoreRow/ScoreLabel").global_position if score.has_node("ScoreRow/ScoreLabel") else Vector2.ZERO
	var gain_label: Label = score.find_child("GainLabel", true, false) as Label
	var gain_at: Vector2 = gain_label.global_position
	board.call("start_pulse")
	await _frames(2)
	board.call("skip_replay")
	score.set_process(false)
	await _frames(3)
	zones = hud.get("_zones")
	var cell: float = float(hud.layout_plan().get(&"cell", 0.0))
	_check(readout.chip_form() == ObserversReadout.chip_form_for(zones, cell), "%s: the chip form follows the cell (%.0f px)" % [where, cell])
	if portrait:
		_check(cell < ObserversReadout.WAIT_CHIP_BELOW and readout.chip_form(), "%s: upright the cell is under %.0f px and the wait chip shows (%.0f)" % [where, ObserversReadout.WAIT_CHIP_BELOW, cell])
		_check(readout.shown_text().contains("waits"), "%s: the chip names the waiting Observer (%s)" % [where, readout.shown_text()])
	_check(readout.accessibility_description == ObserversReadout.spoken_for(zones) and readout.accessibility_description.contains("has waited"),
		"%s: after the unfed wave it still speaks every Observer and the wait (%s)" % [where, readout.accessibility_description])
	_check(score.gain_text().begins_with("+"), "%s: the wave's end shows a gain (%s)" % [where, score.gain_text()])
	_check(gain_label.text == score.gain_text() and is_equal_approx(gain_label.modulate.a, 1.0), "%s: the gain is drawn whole" % where)
	await _frames(1)
	_check(gain_label.global_position.is_equal_approx(gain_at), "%s: the gain has its slot from the start (%s, %s)" % [where, str(gain_label.global_position), str(gain_at)])
	if score.has_node("ScoreRow/ScoreLabel"):
		_check(score.get_node("ScoreRow/ScoreLabel").global_position.is_equal_approx(score_at), "%s: the score does not move for the gain" % where)
	score.step(1.0)
	_check(not score.gain_text().is_empty(), "%s: after 1.0 s the gain still shows" % where)
	score.step(ScoreDisplay.GAIN_SECONDS - 1.0 + 0.05)
	_check(score.gain_text().is_empty() and gain_label.text.is_empty(), "%s: after %.1f s the gain is gone" % [where, ScoreDisplay.GAIN_SECONDS])
	# Under reduced motion: the gain does not fade and the score jumps.
	_settings.call("set_reduced_motion", true)
	score.set_gain(4175)
	_check(score.gain_text() == "+4,175", "%s: digits are grouped (%s)" % [where, score.gain_text()])
	score.step(ScoreDisplay.GAIN_SECONDS - 0.1)
	_check(is_equal_approx(score.gain_alpha(), 1.0) and is_equal_approx(gain_label.modulate.a, 1.0), "%s: reduced motion: no fade (%.2f)" % [where, score.gain_alpha()])
	score.step(0.2)
	_check(score.gain_text().is_empty(), "%s: reduced motion: the gain just goes" % where)
	var before: int = score.get_score()
	score.set_score(before + 500, true)
	var shown: String = (score.get_node("ScoreRow/ScoreLabel") as Label).text
	_check(shown.contains(I18n.group_digits(before + 500)) and not score.is_processing(), "%s: reduced motion: the score does not count up (%s)" % [where, shown])
	_settings.call("set_reduced_motion", false)
	_check_no_errors(where)
	await _free_waiting_board(board, portrait)


func _free_waiting_board(board: Control, portrait: bool) -> void:
	if portrait:
		await _free_portrait_board(board)
	else:
		await _free_board(board)
	_settings.call("set_font_scale", 1.0)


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
		if id == &"PulseTimer":
			# The countdown is drawn on Pulse now (PulseFace, spec 15.34 / 15.36
			# draft, Part D), not a node of its own.
			var face: Object = hud.get("pulse_face") as Object
			if face == null or bool(face.get("revealed")) != shown.has(id):
				wrong.append("%s %s" % [id, "missing" if face == null else ("hidden" if shown.has(id) else "shown")])
			continue
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null:
			wrong.append("%s missing" % id)
		elif (node.visible if CONTEXT_IDS.has(id) else node.is_visible_in_tree()) != shown.has(id):
			wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
	_check(wrong.is_empty(), "reveal level %d %s: visible exactly %s %s" % [n, at, str(shown), str(wrong)])
	var label: String = "reveal level %d %s" % [n, at]
	_check_clean(board, label, n, frame)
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
	if upright:
		var hud: Control = _any_hud(board)
		var info_first: Control = hud.call("info_first_focus") as Control
		_check(info_first == hud.get("wave_indicator") and info_first.is_visible_in_tree(),
			"upright level %d %s: the header's first focus is the wave readout, on screen (%s)" % [n, at, str(info_first.name) if info_first != null else "none"])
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
