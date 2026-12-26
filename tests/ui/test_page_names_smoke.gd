extends SceneTree
## Headless smoke test of what the web page says (AriaSupport, KEPT FRESH):
## on every screen, what a control's element on the page says is what the
## control says in the game.
##
##   godot --headless --path . --script res://tests/ui/test_page_names_smoke.gd
##
## godot-aria is inactive on the desktop, so a stand-in (PageNode) takes its
## place on every Button, Range, Label and RichTextLabel of main.tscn. It does
## what the addon does: it copies the control's text, state and value ONCE, as
## the control enters the tree, and later hears `toggled` and `value_changed`
## only. A game that fills its controls after they are in the tree, or turns a
## toggle with set_pressed_no_signal(), left the page with the first words.
## Checks:
##   - the title, level select, every Settings tab, a lesson, the board while it is planned,
##     with every piece placed, during and after a pulse, and the result
##     screen: every visible control's element says what page_state() asks for
##     a moment after it changed; by name: the tray's tile that has run out,
##     the level's name, the help sentence, the tabs, a slider's value as the
##     page rounds it, and a text and a button in another language
##   - a control that takes the focus is right at once, and by the end of that
##     frame it has what it or its screen changed for the focus (a tab selects
##     itself, a lesson writes its step)
##   - a toggle that is pressed while it is on (Enter or a page's click on the
##     tile in hand, the open tab) is still on there
##   - a page's click on a tile takes the piece (the addon turns the toggle and
##     sends no `pressed`)
##   - a lesson's step stands on the page once: the live region says it, the
##     button with the focus does not repeat it
##   - a page that nobody touches is left alone: while a wave's countdown runs
##     nothing is written (a screen reader would talk over the player)
##   - a control moved to another parent (AriaSupport.move_subtree()) is
##     written again, for its element is a new one
## Any engine or script error logged on the way fails the run.
##
## The player's files are not touched: SaveManager and SettingsManager point
## at scratch files.
##
## Exit code = number of failed checks (99 = the run hung).

const AriaSupport := preload("res://src/ui/aria_support.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const I18n := preload("res://src/systems/i18n.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const CursorSpeech := preload("res://src/ui/cursor_speech.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_page_names_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_page_names_settings.cfg"
const WATCHDOG_SEC: float = 60.0
## A change is on the page within this many frames, on the fullest screen
## (about a second of a phone's).
const FRESH_FRAMES: int = 70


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


## The addon's AccessibleNode with the page's end replaced by a Dictionary.
class PageNode:
	extends Node
	static var writes: PackedStringArray = PackedStringArray()
	var label: String = ""
	var props: Dictionary = {}

	func _enter_tree() -> void:
		var control: Control = get_parent()
		if control is Label or control is RichTextLabel:
			var text: String = (control as RichTextLabel).get_parsed_text() if control is RichTextLabel else (control as Label).text
			props = {"textContent": text, "ariaDescription": text}
			return
		if control is Button:
			label = (control as Button).text
		if not label.is_empty():
			props["ariaLabel"] = label
		if control is CheckBox or control is CheckButton:
			props["ariaChecked"] = str((control as BaseButton).button_pressed)
		elif control is BaseButton and (control as BaseButton).toggle_mode:
			props["ariaPressed"] = str((control as BaseButton).button_pressed)
		if control is BaseButton:
			(control as BaseButton).toggled.connect(_on_toggled)
		if control is Range:
			var bar: Range = control
			props.merge({"min": bar.min_value, "max": bar.max_value, "value": bar.value, "ariaValueNow": bar.value})
			bar.value_changed.connect(_on_value_changed)

	func _on_toggled(on: bool) -> void:
		props["ariaChecked" if props.has("ariaChecked") else "ariaPressed"] = str(on)

	func _on_value_changed(value: float) -> void:
		props["value"] = _sent(value)
		props["ariaValueNow"] = _sent(value)

	func update_property(prop_name: String, prop_value: Variant) -> void:
		props[prop_name] = _sent(prop_value)
		writes.append("%s.%s = %s" % [get_parent().name, prop_name, str(prop_value)])

	## A number arrives on the page as a 32-bit one.
	static func _sent(value: Variant) -> Variant:
		return PackedFloat32Array([value])[0] if value is float else value

	## The value an <input type="range"> shows: rounded to its step from its
	## least (the step of one that names none is 1), and never over its most.
	func shown_value() -> float:
		var value: float = str(props["value"]).to_float()
		if str(props.get("step", 1.0)) == "any":
			return value
		var step: float = str(props.get("step", 1.0)).to_float()
		var least: float = str(props["min"]).to_float()
		var steps: float = roundf((value - least) / step)
		while least + steps * step > str(props["max"]).to_float() + 0.000000001:
			steps -= 1.0
		return least + steps * step


var _failures: int = 0
var _checks: int = 0
var _done: bool = false
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _saves: Node = null
var _main: Control = null
var _support: Node = null
var _real_save_path: String = ""
var _real_settings_path: String = ""


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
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


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	print("")
	print("=== What the page says ===")
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_saves = root.get_node_or_null("SaveManager")
	if not _check(_events != null and _settings != null and _saves != null, "autoloads are in the tree"):
		_finish()
		return
	_real_save_path = _saves.get("save_path")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	_saves.call("record_result", 1, 0, 3)
	# The lesson and the board speak as they do on the web.
	CursorSpeech.web_override = 1
	_real_settings_path = _settings.get("settings_path")
	_settings.set("settings_path", SCRATCH_SETTINGS)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.call("load_from_disk")
	root.size = Vector2i(1280, 720)
	node_added.connect(_mirror)
	_support = AriaSupport.new()
	root.add_child(_support)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(3)

	await _test_menus()
	await _test_settings()
	await _test_board()
	await _test_tiles()
	await _test_countdown()
	await _test_lesson()
	await _test_result()
	await _test_moved()
	await _test_language()
	_check(_catcher.messages.is_empty(), "no engine or script errors%s" % ("" if _catcher.messages.is_empty() else ":\n    " + "\n    ".join(_catcher.messages)))
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	CursorSpeech.web_override = -1
	node_added.disconnect(_mirror)
	if _main != null:
		_main.free()
	if _support != null:
		_support.free()
	if _saves != null and not _real_save_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
		_saves.set("save_path", _real_save_path)
	if _settings != null and not _real_settings_path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
		_settings.set("settings_path", _real_settings_path)
	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(_failures)


func _mirror(node: Node) -> void:
	if node is BaseButton or node is Range or node is Label or node is RichTextLabel:
		node.add_child(PageNode.new())


func _go(screen: StringName, params: Dictionary = {}) -> Control:
	_events.call("go_to", screen, params)
	await _frames(3)
	return _main.get("current_screen") as Control


func _page_of(control: Control) -> PageNode:
	return AriaSupport.find_module(control) as PageNode


## What the page says otherwise than the game, on every visible control.
func _stale() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for node: Node in _main.find_children("*", "Control", true, false):
		var control: Control = node
		var page: PageNode = _page_of(control)
		if page == null or not control.is_visible_in_tree():
			continue
		var wanted: Dictionary = AriaSupport.page_state(control)
		for key: String in wanted:
			if page.props.get(key) != wanted[key]:
				found.append("%s.%s '%s' for '%s'" % [control.name, key, str(page.props.get(key)).left(40), str(wanted[key]).left(60)])
	return found


## Every visible control's element says what the control says.
func _check_fresh(where: String) -> void:
	await _frames(FRESH_FRAMES)
	var stale: PackedStringArray = _stale()
	_check(stale.is_empty(), "%s: the page says what the game says%s" % [where, "" if stale.is_empty() else " (%d not: %s)" % [stale.size(), " | ".join(stale.slice(0, 4))]])


func _test_menus() -> void:
	_section("title and level select")
	await _go(&"title")
	await _check_fresh("the title")
	await _go(&"level_select")
	await _check_fresh("level select")


func _test_settings() -> void:
	_section("settings")
	var screen: Control = await _go(&"settings")
	await _check_fresh("settings")
	var slider: HSlider = screen.find_child("FontScaleSlider", true, false) as HSlider
	_check(absf(_page_of(slider).shown_value() - slider.value) < 0.001, "the page's slider stands where the game's does (%.2f, %.2f)" % [_page_of(slider).shown_value(), slider.value])
	slider.value = 1.2
	await _frames(FRESH_FRAMES)
	_check(absf(_page_of(slider).shown_value() - 1.2) < 0.001, "also after it was moved (%.2f)" % _page_of(slider).shown_value())
	for value: float in [1.9, 2.0, 0.8, 1.0]:
		slider.value = value
		await _frames(FRESH_FRAMES)
		_check(absf(_page_of(slider).shown_value() - value) < 0.001, "it can stand at %.1f (%.3f)" % [value, _page_of(slider).shown_value()])
	var tabs: Array[Button] = []
	for node: Node in screen.find_children("*", "Button", true, false):
		if (node as Button).toggle_mode and (node as Button).accessibility_name.contains(", tab "):
			tabs.append(node)
	_check(tabs.size() == 6, "six tabs (%d)" % tabs.size())
	for tab: Button in tabs:
		tab.grab_focus()
		await process_frame
		_check(_page_of(tab).props.get("ariaPressed") == "true" and str(_page_of(tab).props.get("ariaLabel")).ends_with(", selected"),
			"%s selects itself as it takes the focus, and its element says so in that frame ('%s', %s)" % [tab.text, _page_of(tab).props.get("ariaLabel"), _page_of(tab).props.get("ariaPressed")])
		_page_click(tab)
		await _check_fresh("the tab %s" % tab.text)
		var on: PackedStringArray = PackedStringArray()
		var said: PackedStringArray = PackedStringArray()
		for other: Button in tabs:
			var props: Dictionary = _page_of(other).props
			if props.get("ariaPressed", "") == "true":
				on.append(other.text)
			if str(props.get("ariaLabel", "")).ends_with(", selected"):
				said.append(other.text)
		_check(on == PackedStringArray([tab.text]) and said == on, "%s alone is pressed and said to be selected (%s, %s)" % [tab.text, str(on), str(said)])


func _test_board() -> void:
	_section("the board")
	var board: Control = await _go(&"game", {"level_number": 4})
	var hud: Control = board.get_node("HUD")
	var tile: Button = (hud.get("operator_tray") as OperatorTray).button_for(GameTypes.OpType.ADDER)
	var name_label: Label = hud.find_child("LevelLabel", true, false) as Label
	var status: Label = hud.find_child("Status", true, false) as Label
	await _check_fresh("level 4")
	_check(_page_of(name_label).props["textContent"] == "Level 4: Detour. World: Hum.", "the level's name is on the page ('%s')" % _page_of(name_label).props["textContent"])
	_check(not str(_page_of(status).props["textContent"]).is_empty() and not str(_page_of(status).props["textContent"]).contains("["),
		"the help sentence is, with no bracket ('%s')" % _page_of(status).props["textContent"])
	var session: GameSession = board.get("session")
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			if session.stock_remaining(GameTypes.OpType.ADDER) > 0:
				board.call("place_operator_at", Vector2i(x, y), GameTypes.OpType.ADDER, GameTypes.DIR_RIGHT)
	_check(session.stock_remaining(GameTypes.OpType.ADDER) == 0, "every Kin is placed")
	await _check_fresh("level 4 with every Kin placed")
	_check(str(_page_of(tile).props["ariaLabel"]).contains(" 0 remaining"), "the tile says that none is left ('%s')" % _page_of(tile).props["ariaLabel"])
	_check(_page_of(tile).props["ariaPressed"] == str(tile.button_pressed), "and whether it is the one in hand (%s)" % _page_of(tile).props["ariaPressed"])
	# The focus reads it at once.
	board.call("restart_level")
	_page_of(tile).props["ariaLabel"] = "Old words"
	tile.accessibility_name = "Kin, plus, new words"
	tile.grab_focus()
	_check(_page_of(tile).props["ariaLabel"] == "Kin, plus, new words", "a control that takes the focus is right at once ('%s')" % _page_of(tile).props["ariaLabel"])
	# Through a pulse, on a level with waves.
	board = await _go(&"game", {"level_number": 44})
	await _check_fresh("level 44")
	_check(bool(board.call("play_solution_step")) and bool(board.call("start_pulse")), "level 44: wave 1 is sent")
	await _check_fresh("level 44 during a pulse")
	board.call("skip_replay")
	# The score counts up in real time.
	await create_timer(1.5).timeout
	await _check_fresh("level 44, the next wave")


## A click on the page's element: the addon gives the control the focus and
## turns a toggle, which sends `toggled` and no `pressed`.
func _page_click(button: BaseButton) -> void:
	if not button.has_focus():
		button.grab_focus()
	if button.toggle_mode:
		button.button_pressed = not button.button_pressed
	else:
		button.pressed.emit()


func _press_key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


## The tiles are toggles that the board turns back itself.
func _test_tiles() -> void:
	_section("the tray's tiles")
	var board: Control = await _go(&"game", {"level_number": 2})
	var tray: OperatorTray = board.get_node("HUD").get("operator_tray")
	var kin: Button = tray.button_for(GameTypes.OpType.ADDER)
	await _frames(FRESH_FRAMES)
	_check(_page_of(kin).props["ariaPressed"] == "true", "level 2: the Kin is in hand from the start, and pressed on the page")
	kin.grab_focus()
	await _press_key(KEY_ENTER)
	await _check_fresh("Enter on the tile in hand")
	_check(_page_of(kin).props["ariaPressed"] == "true" and board.call("get_armed_operator") == GameTypes.OpType.ADDER, "it is still in hand and pressed there (%s)" % _page_of(kin).props["ariaPressed"])
	_page_click(kin)
	await _check_fresh("a page's click on it")
	_check(_page_of(kin).props["ariaPressed"] == "true", "the same (%s)" % _page_of(kin).props["ariaPressed"])
	board = await _go(&"game", {"level_number": 44})
	tray = board.get_node("HUD").get("operator_tray")
	var tide: Button = tray.button_for(GameTypes.OpType.SUBTRACTOR)
	await _frames(FRESH_FRAMES)
	_check(board.call("get_armed_operator") == -1, "level 44 opens with nothing in hand")
	_page_click(tide)
	await _check_fresh("a page's click on the Tide")
	_check(board.call("get_armed_operator") == GameTypes.OpType.SUBTRACTOR and _page_of(tide).props["ariaPressed"] == "true",
		"it takes the piece, and says so (%d, %s)" % [board.call("get_armed_operator"), _page_of(tide).props["ariaPressed"]])
	_page_click(tide)
	await _check_fresh("and once more")
	_check(board.call("get_armed_operator") == -1 and _page_of(tide).props["ariaPressed"] == "false", "puts it back (%d, %s)" % [board.call("get_armed_operator"), _page_of(tide).props["ariaPressed"]])


## Nothing on the page moves by itself.
func _test_countdown() -> void:
	_section("a page nobody touches")
	var board: Control = await _go(&"game", {"level_number": 15})
	await _check_fresh("level 15")
	var pacer: Node = board.get("_pacer")
	pacer.set_process(false)
	var clock: RefCounted = pacer.get("clock")
	var left: float = clock.call("time_left")
	PageNode.writes.clear()
	for i: int in FRESH_FRAMES:
		pacer.call("step", 0.25)
		await process_frame
	_check(clock.call("time_left") < left - 10.0, "the countdown ran (%.1f to %.1f s)" % [left, clock.call("time_left")])
	_check(PageNode.writes.is_empty(), "while it runs nothing is written to the page (%s)" % str(PageNode.writes.slice(0, 4)))
	# Nor on a menu.
	await _go(&"settings")
	await _frames(FRESH_FRAMES)
	PageNode.writes.clear()
	await _frames(FRESH_FRAMES)
	_check(PageNode.writes.is_empty(), "nor on a settings page that stands (%s)" % str(PageNode.writes.slice(0, 4)))


func _test_lesson() -> void:
	_section("a lesson")
	var board: Control = await _go(&"game", {"level_number": 14})
	var heard: PackedStringArray = PackedStringArray()
	var listen: Callable = func(text: String) -> void: heard.append(text)
	_events.connect("announce", listen)
	board.call("request_tutorial", &"key")
	await _check_fresh("level 14's lesson")
	var next: Button = root.gui_get_focus_owner() as Button
	_check(next != null and next.accessibility_name == "Next step", "the focus is on Next (%s)" % str(next))
	for step: int in 2:
		_check(heard[-1].contains("Step %d of 3: " % (step + 1)), "step %d is said ('%s')" % [step + 1, heard[-1].left(60)])
		_check(not str(_page_of(next).props["ariaDescription"]).contains("Step "), "and the button does not say it again ('%s')" % _page_of(next).props["ariaDescription"])
		next.pressed.emit()
		await _check_fresh("its next step")
	_check(_page_of(next).props["ariaLabel"] == "Close the tutorial", "the last step's button closes ('%s')" % _page_of(next).props["ariaLabel"])
	# Opened again, the same button says "Next step" in the frame it takes the
	# focus in.
	board.call("close_dialog")
	await _frames(FRESH_FRAMES)
	board.call("request_tutorial", &"key")
	await process_frame
	_check(_page_of(next).props["ariaLabel"] == "Next step", "opened again it is right in that frame ('%s')" % _page_of(next).props["ariaLabel"])
	_events.disconnect("announce", listen)
	board.call("close_dialog")
	await _check_fresh("the board after it")


func _test_result() -> void:
	_section("the result screen")
	var board: Control = await _go(&"game", {"level_number": 2})
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	var guard: int = 0
	while is_instance_valid(board) and bool(board.call("is_ending")) and guard < 200:
		guard += 1
		board.call("_process", 0.05)
	await _frames(4)
	_check(_main.get("current_screen_id") == &"level_complete", "level 2 is won and its result opens (%s)" % _main.get("current_screen_id"))
	await _check_fresh("the result")


## A control with another parent has another element.
func _test_moved() -> void:
	_section("a control that moves")
	var box: HBoxContainer = HBoxContainer.new()
	var home: HBoxContainer = HBoxContainer.new()
	var button: Button = Button.new()
	button.accessibility_name = "Moved"
	_main.add_child(box)
	_main.add_child(home)
	box.add_child(button)
	button.accessibility_name = "Moved and renamed"
	await _check_fresh("before it moves")
	AriaSupport.move_subtree(button, home)
	_check(_page_of(button).props.get("ariaLabel", "") != "Moved and renamed", "its new element knows nothing yet")
	await _frames(FRESH_FRAMES)
	_check(_page_of(button).props.get("ariaLabel", "") == "Moved and renamed", "and then it does ('%s')" % _page_of(button).props.get("ariaLabel", ""))
	box.free()
	home.free()


## A text the engine translates as it draws it is on the page in that
## language too.
func _test_language() -> void:
	_section("another language")
	_settings.call("set_language", &"nl")
	await _frames(4)
	await _go(&"level_select")
	await _check_fresh("level select in Dutch")
	var back: Button = (_main.get("current_screen") as Node).find_child("BackButton", true, false) as Button
	var title: Label = (_main.get("current_screen") as Node).find_child("Title", true, false) as Label
	_check(_page_of(back).props["ariaLabel"] == I18n.t("Back") and I18n.t("Back") != "Back", "a button ('%s')" % _page_of(back).props["ariaLabel"])
	_check(_page_of(title).props["textContent"] == I18n.t("Level select") and I18n.t("Level select") != "Level select", "and a title ('%s')" % _page_of(title).props["textContent"])
	_settings.call("set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
