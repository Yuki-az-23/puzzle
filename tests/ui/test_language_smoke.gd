extends SceneTree
## Headless smoke test of the language picker (spec 15.22) through the real
## Main (res://src/main/main.tscn) and its autoloads.
##
##   godot --headless --path . --script res://tests/ui/test_language_smoke.gd
##
## Covers, all with the keyboard (InputEventAction / push_input):
##   - the title's flag column: six flags in I18n.LANGUAGES order, exactly
##     the active one marked; Right from Play reaches the active flag, Left
##     goes back to Play; Down + Confirm on a flag switches the language
##     (I18n.language(), SettingsManager.language, a known label now reads
##     its translation through atr()); Main reopens the title and the focus
##     is on the new active flag;
##   - the HUD picker on a board level (level 10, one wave played, the next
##     wave's operators placed): Confirm on the HUD's language button opens
##     the popup with the focus on the active flag, Right + Confirm chooses
##     Hebrew; the board comes back on the same wave with the same placed
##     operators (resume state: turns and current layout), the focus is on
##     the language button again;
##   - Hebrew: the root and the screen lay out right to left, the board and
##     the operator tray stay left to right, the HUD column follows the
##     language;
##   - the Settings screen's Display tab, Language row: Right + Confirm
##     chooses Russian; Main reopens Settings on the Display tab with the
##     focus on the new active flag;
##   - the setting survives a flush + load_from_disk of settings.cfg;
##   - back to English from the title column: left to right again, labels
##     read English, I18n.language() is "en".
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files; the
## language is set back to English and everything is put back at the end.
##
## Exit code = number of failed checks (99 = the run hung).

const I18n := preload("res://src/systems/i18n.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_language_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_language_smoke_settings.cfg"
const WATCHDOG_SEC: float = 90.0
## A board level with more than one wave (the rewind smoke test uses it too).
const LEVEL: int = 10


class ErrorCatcher:
	extends Logger
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _save: Node = null
var _main: Control = null


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds" % int(WATCHDOG_SEC))
	quit(99)


func _check(condition: bool, what: String) -> bool:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)
	return condition


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


## An input action (press and release) through the root viewport.
func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


func _screen() -> Node:
	var node: Variant = _main.get(&"current_screen")
	return node if node is Node else null


func _screen_id() -> StringName:
	var id: Variant = _main.get(&"current_screen_id")
	return id if id is StringName else &""


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _focus() -> Control:
	return root.gui_get_focus_owner()


## The language code of a flag button (null and other controls: &"").
func _code_of(control: Control) -> StringName:
	if control == null or not (&"code" in control):
		return &""
	return StringName(control.get(&"code"))


## The code of the flag among `flags` that has the focus (a popup is its
## own viewport, so the root's focus owner does not see it).
func _focused_flag(flags: Array) -> StringName:
	for flag: Control in flags:
		if is_instance_valid(flag) and flag.has_focus():
			return _code_of(flag)
	return &""


## Waits for Main's deferred reload after a language change.
func _await_reload() -> void:
	await _frames(6)


func _run() -> void:
	print("")
	print("=== language picker smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	if _events == null or _settings == null or _save == null:
		print("  FAIL  the autoloads are missing")
		quit(1)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_unlock_all: bool = _save.get(&"unlock_all")
	var real_settings_path: String = _settings.get(&"settings_path")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", true)
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_language", I18n.ENGLISH)
	_check(I18n.language() == I18n.ENGLISH, "the run starts in English")

	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	await _test_title_column()
	await _test_hud_picker()
	await _test_settings_row()
	_test_round_trip()
	await _test_back_to_english()

	_section("teardown")
	_main.queue_free()
	await _frames(2)
	_settings.call(&"set_language", I18n.ENGLISH)
	_save.set(&"unlock_all", real_unlock_all)
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	for message: String in _catcher.messages:
		print("        error: %s" % message)
	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 98))


# ----------------------------------------------------------------------------
# Title
# ----------------------------------------------------------------------------

func _test_title_column() -> void:
	_section("title: the flag column")
	_check(_screen_id() == &"title", "Main starts on the title (%s)" % _screen_id())
	var picker: Node = _screen().get(&"language_picker") if _screen() != null else null
	if not _check(picker != null, "the title has a language picker"):
		return
	var flags: Array = picker.call(&"flag_buttons")
	var codes: Array[StringName] = []
	var marked: Array[StringName] = []
	for flag: Control in flags:
		codes.append(_code_of(flag))
		if bool(flag.get(&"active")):
			marked.append(_code_of(flag))
	_check(codes == I18n.LANGUAGES, "six flags in I18n.LANGUAGES order (%s)" % str(codes))
	_check(marked == [I18n.ENGLISH], "only the English flag is marked active (%s)" % str(marked))
	_check(bool(picker.get(&"vertical")), "the flags are a column")
	_check(not (picker as Control).is_layout_rtl(), "the column is laid out left to right")
	var all_named: bool = true
	for flag: Control in flags:
		all_named = all_named and flag.accessibility_name == I18n.native_name(_code_of(flag)) and flag.size.x >= 43.5 and flag.size.y >= 43.5
	_check(all_named, "each flag is named in its own language and is at least 44 x 44")

	var play: Button = _find("PlayButton") as Button
	if not _check(play != null, "the title has its Play button"):
		return
	play.grab_focus()
	await _frames(1)
	await _tap(&"ui_right")
	_check(_code_of(_focus()) == I18n.ENGLISH, "Right from Play reaches the active flag (%s)" % _focus())
	await _tap(&"ui_left")
	_check(_focus() == play, "Left from the flag goes back to Play (%s)" % _focus())

	_section("title: choosing Dutch")
	await _tap(&"ui_right")
	await _tap(&"ui_down")
	_check(_code_of(_focus()) == &"nl", "Down walks the column to Dutch (%s)" % _code_of(_focus()))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == &"nl", "the language is Dutch (%s)" % I18n.language())
	_check(StringName(_settings.get(&"language")) == &"nl", "SettingsManager.language is nl")
	_check(_screen_id() == &"title", "Main reopened the title (%s)" % _screen_id())
	var new_play: Button = _find("PlayButton") as Button
	var shown: String = new_play.atr(new_play.text) if new_play != null else ""
	_check(new_play != null and shown == I18n.t("Play") and shown != "Play", "Play now reads '%s' (atr)" % shown)
	var settings_label: String = (_find("SettingsButton") as Button).atr("Settings") if _find("SettingsButton") != null else ""
	_check(settings_label == I18n.t("Settings") and settings_label != "Settings", "Settings now reads '%s'" % settings_label)
	_check(_code_of(_focus()) == &"nl", "the focus is back on the picker, on the Dutch flag (%s)" % _focus())
	var picker2: Node = _screen().get(&"language_picker")
	var marked2: Array[StringName] = []
	for flag: Control in picker2.call(&"flag_buttons"):
		if bool(flag.get(&"active")):
			marked2.append(_code_of(flag))
	_check(marked2 == [&"nl"], "only the Dutch flag is marked active now (%s)" % str(marked2))
	_check(not root.is_layout_rtl(), "Dutch keeps the root left to right")


# ----------------------------------------------------------------------------
# HUD picker
# ----------------------------------------------------------------------------

func _test_hud_picker() -> void:
	_section("HUD: the language popup on level %d" % LEVEL)
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Control = _screen() as Control
	if not _check(_screen_id() == &"game" and board != null, "level %d is open" % LEVEL):
		return
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(2)
	# One wave played, the next one's operators placed.
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	await _frames(3)
	board.call(&"skip_replay")
	await _frames(2)
	board.call(&"play_solution_step")
	await _frames(2)
	var before: Dictionary = board.call(&"get_resume_state")
	var turn_before: int = (board.get(&"session") as RefCounted).get(&"turn_index")
	var placed: Array = before.get("current", [])
	_check(turn_before >= 1 and not placed.is_empty(), "wave %d is being planned with %d operator(s) placed" % [turn_before + 1, placed.size()])

	var hud: Node = board.get_node_or_null("HUD")
	var picker: Node = hud.get(&"language_picker") if hud != null else null
	var opener: Button = picker.call(&"opener") if picker != null else null
	if not _check(opener != null and opener.is_visible_in_tree(), "the HUD has its language button"):
		return
	_check(opener.size.x >= 43.5 and opener.size.y >= 43.5, "the language button is at least 44 x 44 (%s)" % opener.size)
	opener.grab_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	await _frames(2)
	_check(bool(picker.call(&"popup_open")), "Confirm on the language button opens the popup")
	var flags: Array = picker.call(&"flag_buttons")
	_check(flags.size() == I18n.LANGUAGES.size(), "the popup holds six flags (%d)" % flags.size())
	_check(_focused_flag(flags) == &"nl", "the focus is on the active flag in the popup (%s)" % _focused_flag(flags))
	await _tap(&"ui_right")
	_check(_focused_flag(flags) == &"he", "Right walks to Hebrew (%s)" % _focused_flag(flags))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == &"he", "the language is Hebrew (%s)" % I18n.language())
	var reloaded: Control = _screen() as Control
	_check(_screen_id() == &"game" and reloaded != null and reloaded != board, "Main reopened the board (%s)" % _screen_id())
	if reloaded == null or _screen_id() != &"game":
		return
	var reloaded_pacer: Node = reloaded.get_node_or_null("WavePacer")
	if reloaded_pacer != null:
		reloaded_pacer.set_process(false)
	var after: Dictionary = reloaded.call(&"get_resume_state")
	var turn_after: int = (reloaded.get(&"session") as RefCounted).get(&"turn_index")
	_check(turn_after == turn_before, "the same wave is being planned (%d, was %d)" % [turn_after + 1, turn_before + 1])
	_check(after.get("turns", []) == before.get("turns", []), "the played waves are kept")
	_check(after.get("current", []) == before.get("current", []), "the placed operators are kept (%d)" % (after.get("current", []) as Array).size())
	var new_hud: Node = reloaded.get_node_or_null("HUD")
	var new_picker: Node = new_hud.get(&"language_picker") if new_hud != null else null
	var new_opener: Button = new_picker.call(&"opener") if new_picker != null else null
	_check(new_opener != null and _focus() == new_opener, "the focus is back on the language button (%s)" % _focus())
	_check(new_opener != null and _code_of(new_opener) == &"he", "the language button shows the Hebrew flag")

	_section("Hebrew: right to left, the board stays left to right")
	_check(root.is_layout_rtl(), "the root is right to left")
	_check((_main as Control).is_layout_rtl(), "Main is right to left")
	_check(not reloaded.is_layout_rtl(), "the board stays left to right")
	var column: Control = new_hud.find_child("Column", true, false) as Control if new_hud != null else null
	_check(column != null and column.is_layout_rtl(), "the HUD rail column follows the language (right to left)")
	var tray: Control = new_hud.find_child("OperatorTray", true, false) as Control if new_hud != null else null
	_check(tray != null and not tray.is_layout_rtl(), "the operator tray stays left to right")
	var rail: Control = new_hud.find_child("Panel", false, false) as Control if new_hud != null else null
	var grid_x: float = INF
	var grid: Control = reloaded.find_child("GridContainer", true, false) as Control
	if grid != null:
		grid_x = grid.get_global_rect().position.x
	_check(rail != null and grid != null and grid_x < rail.get_global_rect().position.x,
		"the grid is left of the HUD rail (%.0f < %.0f)" % [grid_x, rail.get_global_rect().position.x if rail != null else -1.0])


# ----------------------------------------------------------------------------
# Settings
# ----------------------------------------------------------------------------

func _test_settings_row() -> void:
	_section("Settings: Display, Language row")
	await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
	var screen: Node = _screen()
	if not _check(_screen_id() == &"settings" and screen != null, "Settings is open"):
		return
	screen.call(&"select_tab", 0)
	await _frames(2)
	var row: Control = _find("LanguageRow") as Control
	_check(row != null and row.is_visible_in_tree(), "the Display tab has the Language row")
	var picker: Node = screen.get(&"_language_picker")
	if not _check(picker != null, "the row holds the picker"):
		return
	var flags: Array = picker.call(&"flag_buttons")
	_check(flags.size() == I18n.LANGUAGES.size(), "the row holds six flags (%d)" % flags.size())
	var target: Control = picker.call(&"focus_target")
	_check(_code_of(target) == &"he", "the row's focus stop is the active flag (%s)" % _code_of(target))
	target.grab_focus()
	await _frames(1)
	# Right to left the row is mirrored, so "next" is ui_left there; the
	# focus neighbours walk I18n.LANGUAGES either way.
	await _tap(&"ui_right")
	var walked: StringName = _code_of(_focus())
	_check(walked == &"ru" or walked == &"nl", "an arrow walks along the row (%s)" % walked)
	if walked != &"ru":
		await _tap(&"ui_left")
		await _tap(&"ui_left")
	_check(_code_of(_focus()) == &"ru", "the focus is on Russian (%s)" % _code_of(_focus()))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == &"ru", "the language is Russian (%s)" % I18n.language())
	_check(_screen_id() == &"settings", "Main reopened Settings (%s)" % _screen_id())
	var reopened: Node = _screen()
	_check(reopened != null and int(reopened.call(&"current_tab_index")) == 0, "on the Display tab")
	_check(_code_of(_focus()) == &"ru", "the focus is on the Russian flag (%s)" % _code_of(_focus()))
	_check(not root.is_layout_rtl(), "Russian is left to right")


func _test_round_trip() -> void:
	_section("settings.cfg round trip")
	_settings.call(&"flush")
	var config: ConfigFile = ConfigFile.new()
	var loaded: int = config.load(SCRATCH_SETTINGS)
	var stored: String = ""
	for section: String in config.get_sections() if loaded == OK else PackedStringArray():
		if config.has_section_key(section, "language"):
			stored = str(config.get_value(section, "language"))
	_check(stored == "ru", "settings.cfg stores the language (%s)" % stored)
	_settings.set(&"language", I18n.ENGLISH)
	_settings.call(&"load_from_disk")
	_check(StringName(_settings.get(&"language")) == &"ru", "load_from_disk reads it back (%s)" % _settings.get(&"language"))
	_check(I18n.language() == &"ru", "and applies it (%s)" % I18n.language())


func _test_back_to_english() -> void:
	_section("back to English")
	await _navigate(&"title")
	var picker: Node = _screen().get(&"language_picker") if _screen() != null else null
	if not _check(picker != null, "the title has its picker"):
		return
	var target: Control = picker.call(&"focus_target")
	_check(_code_of(target) == &"ru", "the active flag is Russian (%s)" % _code_of(target))
	target.grab_focus()
	await _frames(1)
	# Russian is the 4th flag: Up three times reaches English.
	for i: int in 3:
		await _tap(&"ui_up")
	_check(_code_of(_focus()) == I18n.ENGLISH, "Up walks the column to English (%s)" % _code_of(_focus()))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == I18n.ENGLISH, "the language is English (%s)" % I18n.language())
	_check(StringName(_settings.get(&"language")) == I18n.ENGLISH, "SettingsManager.language is en")
	_check(not root.is_layout_rtl() and not (_main as Control).is_layout_rtl(), "everything is left to right")
	var play: Button = _find("PlayButton") as Button
	_check(play != null and play.atr(play.text) == "Play", "Play reads 'Play' again")
	_check(I18n.t("Settings") == "Settings", "I18n.t() returns English")
	_check(_code_of(_focus()) == I18n.ENGLISH, "the focus is on the English flag (%s)" % _code_of(_focus()))
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Control = _screen() as Control
	if board != null:
		board.call(&"close_dialog")
		await _frames(2)
		var hud: Node = board.get_node_or_null("HUD")
		var column: Control = hud.find_child("Column", true, false) as Control if hud != null else null
		_check(column != null and not column.is_layout_rtl(), "the HUD rail column is left to right again")
		var opener: Button = hud.get(&"language_picker").call(&"opener") if hud != null else null
		_check(opener != null and _code_of(opener) == I18n.ENGLISH, "the HUD language button shows the English flag")
