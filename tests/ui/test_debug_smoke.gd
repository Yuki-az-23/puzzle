extends SceneTree
## Headless smoke test of the developer debug tools (spec 10): the overlay
## panel (F1) and the console (F2).
##
##   godot --headless --path . --script res://tests/ui/test_debug_smoke.gd
##
## It instantiates res://src/debug/debug_overlay.tscn on its own (no Main, no
## board) with the real autoloads and
##   - checks that both windows start hidden and toggles them with the
##     InputMap actions, with real F1 / F2 key events and through the API;
##   - with NO session (as in the menus): lets the panel refresh, presses
##     every panel control and runs every console command, and checks that
##     the session tools answer "no level running" instead of failing;
##   - types into the console with real key events and checks that no key or
##     action reaches a node behind it while its input line has the focus;
##   - replays a real level 1 turn through GameEvents.cascade_event and checks
##     the cascade step counter;
##   - registers a real level 1 session (still no board) and uses the panel
##     and the console on it;
##   - with a stand-in board that places cells: operator range circles
##     ("ranges on" and the panel's Ranges box) and the particle tracker
##     (a real mouse click on a cell with "Click to track" ticked), checking
##     what the Marks layer draws (marks at the board's cell centres, UiStyle
##     colours that follow high contrast, a colour-blind mode and the font
##     scale), that a click on the panel is not a track click even with a
##     board cell under it, and that a newer turn drops the track;
##   - on a turn of a stored solution where two particles pass one cell:
##     clicking the cell again tracks the next particle;
##   - on the REAL game board (game_board.tscn, the first level whose turn 1
##     sends two particles over one cell), in a 1280x720 window laid out at
##     1280x720 and at the 960x540 compact size: range circles at the
##     board's get_cell_rect() centres, a click during the replay tracking
##     the particle on the cell now (not the turn's first visitor), the
##     track drawn at the cell centres, and the panel's Clear button.
## Any engine or script error logged on the way fails the run.
##
## SettingsManager is pointed at a scratch settings file for the run; the
## colour and font settings are changed in memory only and put back.
##
## Exit code = number of failed checks (capped at 100; 99 = the run hung).
##
## Nothing of the player's is changed: SaveManager is pointed at a scratch
## file for the run and put back at the end, and GameEvents.current_session
## is left as it was found.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const DebugCommands := preload("res://src/debug/debug_commands.gd")
const DebugConsole := preload("res://src/debug/debug_console.gd")
const DebugOverlay := preload("res://src/debug/debug_overlay.gd")
const DebugMarks := preload("res://src/debug/debug_marks.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const OVERLAY_SCENE: String = "res://src/debug/debug_overlay.tscn"
const BOARD_SCENE: String = "res://src/main/game_board.tscn"
## The window of the real-board sections, and the compact layout's logical
## size (spec 15.16).
const WINDOW_SIZE: Vector2i = Vector2i(1280, 720)
const COMPACT_SIZE: Vector2i = Vector2i(960, 540)
## How long a replay may take to put a particle on a free cell.
const REPLAY_WAIT_SEC: float = 8.0
## Drawn mark centres may differ from the cell centres by this much (px).
const POINT_TOLERANCE: float = 0.5
const SCRATCH_SAVE: String = "user://test_debug_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_debug_smoke_settings.cfg"
const WATCHDOG_SEC: float = 120.0
## Longer than the panel's refresh interval.
const REFRESH_WAIT_SEC: float = 0.3

## Commands that need a level: with no session each answers NO_LEVEL.
const SESSION_COMMANDS: Array[String] = [
	"spawn red 5 at 3,4",
	"place multiplier at 2,2",
	"set chaos 80",
	"skip",
	"skip 3",
	"god",
	"entropy",
	"combos",
	"status",
	"grid",
	"cell 1,1",
	"win",
	"restart",
]


## Counts engine errors (not warnings) logged during the run.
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


## Stands in for the game behind the overlay: counts the key and action
## events that get past it. It sits before the overlay in the tree, so the
## overlay sees every event first, as it does as Main's last child.
class InputProbe:
	extends Node
	var seen: int = 0

	func _count(event: InputEvent) -> void:
		if event is InputEventKey or event is InputEventAction:
			seen += 1

	func _shortcut_input(event: InputEvent) -> void:
		_count(event)

	func _unhandled_key_input(event: InputEvent) -> void:
		_count(event)

	func _unhandled_input(event: InputEvent) -> void:
		_count(event)


## A board that only places cells: cell (x, y) is the CELL px square at
## origin + (x, y) * CELL (origin can be moved, to put a cell under the
## panel). Clicks that reach it are counted.
class CellBoard:
	extends Node
	const ORIGIN: Vector2 = Vector2(40.0, 40.0)
	const CELL: float = 48.0
	var origin: Vector2 = ORIGIN
	var size: Vector2i = Vector2i(8, 8)
	var clicks: int = 0

	func is_replaying() -> bool:
		return false

	func get_cell_rect(pos: Vector2i) -> Rect2:
		return Rect2(origin + Vector2(pos) * CELL, Vector2(CELL, CELL))

	func cell_at_position(global_pos: Vector2) -> Vector2i:
		var local: Vector2 = (global_pos - origin) / CELL
		var cell: Vector2i = Vector2i(floori(local.x), floori(local.y))
		if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
			return Vector2i(-1, -1)
		return cell

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			clicks += 1


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null

var _events: Node = null
var _save: Node = null
var _levels: Node = null
var _settings: Node = null
var _overlay: DebugOverlay = null
var _probe: InputProbe = null
var _navigations: Array[Dictionary] = []
## Connections on GameEvents.cascade_event before the overlay existed.
var _listeners_before: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds (a script error stopped it?)" % int(WATCHDOG_SEC))
	_print_errors()
	quit(99)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _print_errors() -> void:
	if _catcher == null:
		return
	for message: String in _catcher.messages:
		print("        error: %s" % message)


## Sends an input action (press and release) through the root viewport.
func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## Sends a real key press and release through the root viewport; `unicode`
## is the character it types (0 for none).
func _key(keycode: Key, unicode: int = 0) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.unicode = unicode if pressed else 0
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## Types printable ASCII text, one key per character.
func _type(text: String) -> void:
	for index: int in text.length():
		var character: String = text[index]
		var code: int = character.to_upper().unicode_at(0)
		await _key(code as Key, character.unicode_at(0))


func _on_navigate(screen: StringName, params: Dictionary) -> void:
	_navigations.append({"screen": screen, "params": params})


func _label(node_name: String) -> Label:
	return _overlay.panel.find_child(node_name, true, false) as Label


func _label_text(node_name: String) -> String:
	var label: Label = _label(node_name)
	return label.text if label != null else "<no label %s>" % node_name


## The panel button with this caption (not an OptionButton), or null.
func _button(caption: String, from: Node = null) -> Button:
	var start: Node = from if from != null else (_overlay.panel as Node)
	for child: Node in start.get_children():
		if child is Button and not (child is OptionButton):
			var button: Button = child
			if button.text == caption:
				return button
		var found: Button = _button(caption, child)
		if found != null:
			return found
	return null


## Presses a panel button the way a click does. False when it does not exist.
func _press(caption: String) -> bool:
	var button: Button = _button(caption)
	if button == null:
		return false
	if button.toggle_mode:
		button.button_pressed = not button.button_pressed
	button.pressed.emit()
	await _frames(1)
	return true


func _new_level_one_session() -> GameSession:
	var level: LevelData = _levels.call(&"load_level", 1) as LevelData
	if level == null:
		return null
	return GameSession.create(level)


func _first_free_cell(session: GameSession) -> Vector2i:
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			if session.grid.is_free(Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _run() -> void:
	print("")
	print("=== debug tools smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)

	_events = root.get_node_or_null("GameEvents")
	_save = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	for pair: Array in [["GameEvents", _events], ["SaveManager", _save], ["LevelManager", _levels], ["SettingsManager", _settings]]:
		_check(pair[1] != null, "autoload %s is in the tree" % str(pair[0]))
	_check(OS.is_debug_build(), "this is a debug build (the overlay frees itself in a release build)")
	if _failures > 0:
		_print_errors()
		quit(mini(_failures, 100))
		return

	# The player's progress stays out of it.
	var real_save_path: String = str(_save.get(&"save_path"))
	var real_unlock_all: bool = _save.get(&"unlock_all") == true
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(SCRATCH_SAVE)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", false)
	var real_settings_path: String = str(_settings.get(&"settings_path"))
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	var session_before: Variant = _events.get(&"current_session")
	var board_before: Variant = _events.get(&"current_board")
	_events.connect(&"navigate", _on_navigate)

	await _test_instance()
	if _overlay != null:
		await _test_toggles()
		await _test_panel_without_session()
		await _test_console_without_session()
		await _test_typing()
		await _test_step_counter()
		await _test_with_session()
		await _test_ranges_and_tracker()
		await _test_same_cell_cycles()
		await _test_real_board(false)
		await _test_real_board(true)
		await _test_teardown()

	_events.disconnect(&"navigate", _on_navigate)
	_events.set(&"current_session", session_before)
	_events.set(&"current_board", board_before)
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", real_unlock_all)
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(SCRATCH_SAVE)
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)

	_section("errors")
	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	_print_errors()
	OS.remove_logger(_catcher)

	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 100))


func _test_instance() -> void:
	_section("instancing with no session")
	_check(_events.get(&"current_session") == null and _events.get(&"current_board") == null, "no session and no board are registered")
	var packed: PackedScene = load(OVERLAY_SCENE) as PackedScene
	_check(packed != null, "debug_overlay.tscn loads")
	if packed == null:
		return
	var instance: Node = packed.instantiate()
	_check(instance is CanvasLayer and instance is DebugOverlay, "the root is a CanvasLayer with debug_overlay.gd")
	if not (instance is DebugOverlay):
		instance.free()
		return
	_listeners_before = _events.get_signal_connection_list(&"cascade_event").size()
	_probe = InputProbe.new()
	_probe.name = "InputProbe"
	root.add_child(_probe)
	_overlay = instance
	root.add_child(_overlay)
	await _frames(3)
	_check(is_instance_valid(_overlay) and _overlay.is_inside_tree(), "it stays in the tree in a debug build")
	_check(_overlay.layer >= 100, "it is on a high canvas layer (%d)" % _overlay.layer)
	_check(_overlay.panel != null and _overlay.console != null, "the panel and the console are built")
	if _overlay.panel == null or _overlay.console == null:
		_overlay.queue_free()
		_overlay = null
		return
	_check(not _overlay.panel.visible and not _overlay.console.visible, "both are hidden by default")
	_check(not _overlay.is_panel_open() and not _overlay.is_console_open() and not _overlay.is_capturing_keyboard(), "and the API says so")
	_check(InputMap.has_action(&"debug_overlay") and InputMap.has_action(&"debug_console"), "the InputMap has debug_overlay and debug_console")


func _test_toggles() -> void:
	_section("toggling")
	await _tap(&"debug_overlay")
	_check(_overlay.is_panel_open() and _overlay.panel.visible, "action debug_overlay opens the panel")
	_check(not _overlay.is_console_open(), "the console stays closed")
	await _tap(&"debug_overlay")
	_check(not _overlay.is_panel_open(), "and closes it again")
	await _key(KEY_F1)
	_check(_overlay.is_panel_open(), "a real F1 key press opens the panel")
	await _key(KEY_F1)
	_check(not _overlay.is_panel_open(), "and F1 closes it")

	await _tap(&"debug_console")
	_check(_overlay.is_console_open() and _overlay.console.visible, "action debug_console opens the console")
	_check(not _overlay.is_panel_open(), "the panel stays closed")
	_check(_overlay.is_capturing_keyboard() and _overlay.console.get_line_edit().has_focus(), "its input line has the keyboard")
	await _tap(&"debug_console")
	_check(not _overlay.is_console_open() and not _overlay.is_capturing_keyboard(), "and closes it again, giving the keyboard back")
	await _key(KEY_F2)
	_check(_overlay.is_console_open(), "a real F2 key press opens the console")
	await _key(KEY_F2)
	_check(not _overlay.is_console_open(), "and F2 closes it while its input line has the focus")

	_overlay.toggle_panel()
	_overlay.toggle_console()
	await _frames(2)
	_check(_overlay.is_panel_open() and _overlay.is_console_open(), "both can be open at once")
	var view: Vector2 = root.get_visible_rect().size
	var panel_rect: Rect2 = _overlay.panel.get_global_rect()
	var console_rect: Rect2 = _overlay.console.get_global_rect()
	_check(panel_rect.size.x <= view.x * 0.4 and panel_rect.end.x <= view.x + 1.0 and panel_rect.position.x >= view.x * 0.5,
		"the panel is docked to the right and narrow (%d of %d px)" % [int(panel_rect.size.x), int(view.x)])
	_check(console_rect.size.y <= view.y * 0.5 and not console_rect.intersects(panel_rect),
		"the console is a strip at the bottom that does not overlap the panel")
	_check(panel_rect.get_area() + console_rect.get_area() < view.x * view.y * 0.6, "together they leave most of the screen free")
	_overlay.toggle_console()
	_overlay.toggle_panel()
	await _frames(2)
	_check(not _overlay.is_panel_open() and not _overlay.is_console_open(), "the API closes both")


func _test_panel_without_session() -> void:
	_section("panel with no session")
	_overlay.toggle_panel()
	await create_timer(REFRESH_WAIT_SEC).timeout
	await _frames(2)
	_check(_label_text("Status") == DebugCommands.NO_LEVEL, "status: '%s'" % _label_text("Status"))
	_check(_label_text("Entropy") == DebugCommands.NO_LEVEL, "entropy readout: '%s'" % _label_text("Entropy"))
	_check(_label_text("Inspector") == DebugCommands.NO_LEVEL, "grid inspector: '%s'" % _label_text("Inspector"))
	_check(_label_text("ComboLog") == DebugCommands.NO_LEVEL, "combo log: '%s'" % _label_text("ComboLog"))
	_check(_label_text("Fps").ends_with(" fps"), "FPS counter: '%s'" % _label_text("Fps"))
	_check(_label_text("CascadeStep").begins_with("cascade step 0"), "cascade step counter: '%s'" % _label_text("CascadeStep"))

	for caption: String in ["Skip turn", "God: off", "Restart", "Spawn", "Place", "Win"]:
		var pressed: bool = await _press(caption)
		_check(pressed and _label_text("FeedbackLabel") == DebugCommands.NO_LEVEL, "button '%s' answers '%s'" % [caption, _label_text("FeedbackLabel")])

	var slider: HSlider = _overlay.panel.find_child("ChaosOverride", true, false) as HSlider
	_check(slider != null and not slider.editable, "the entropy override slider is there and disabled")

	for preset: float in DebugCommands.SPEED_PRESETS:
		var caption: String = "%sx" % DebugCommands.fmt(preset)
		var pressed: bool = await _press(caption)
		_check(pressed and is_equal_approx(_overlay.context.speed, preset), "speed button %s is remembered for the next board" % caption)
	await _press("1x")
	_check(_button("1x") != null and _button("1x").button_pressed and not _button("4x").button_pressed, "the current speed is the pressed button")

	for caption: String in ["Paths", "Heatmap", "Wireframe"]:
		var check: Button = _button(caption)
		if check == null:
			_check(false, "view toggle '%s' exists" % caption)
			continue
		var before: bool = check.button_pressed
		check.button_pressed = not before
		await _frames(1)
		check.button_pressed = before
		await _frames(1)
		_check(check.button_pressed == before, "view toggle '%s' works without a board" % caption)
	_check(_overlay.context.show_paths and not _overlay.context.show_heatmap and not _overlay.context.wireframe, "the view state is back at its defaults")

	var target_before: Vector2i = _overlay.target_cell
	await _press("x+")
	await _press("y+")
	_check(_overlay.target_cell == target_before + Vector2i(1, 1) and _label_text("Target") == "%d,%d" % [_overlay.target_cell.x, _overlay.target_cell.y],
		"the target cell steps to %s" % _label_text("Target"))
	await _press("x-")
	await _press("y-")
	await _press("x-")
	_check(_overlay.target_cell == target_before and target_before == Vector2i.ZERO, "and stops at 0,0")

	var unlock: Button = _button("Unlock all levels")
	_check(unlock != null, "the unlock toggle exists")
	if unlock != null:
		unlock.button_pressed = true
		await _frames(1)
		_check(_save.get(&"unlock_all") == true and _save.call(&"is_unlocked", GameTypes.LEVEL_COUNT) == true, "unlock all levels: the last level is unlocked")
		unlock.button_pressed = false
		await _frames(1)
		_check(_save.get(&"unlock_all") == false and _save.call(&"is_unlocked", GameTypes.LEVEL_COUNT) == false, "and locked again when it is switched off")

	var level_option: OptionButton = _overlay.panel.find_child("LevelSelect", true, false) as OptionButton
	_check(level_option != null and level_option.item_count == GameTypes.LEVEL_COUNT, "the level select lists all %d levels" % GameTypes.LEVEL_COUNT)
	if level_option != null and level_option.item_count > 0:
		level_option.select(0)
		_navigations.clear()
		await _press("Go")
		var went: bool = _navigations.size() == 1 and _navigations[0]["screen"] == &"game"
		var params: Dictionary = _navigations[0]["params"] if went else {}
		_check(went and params.get("level_number", 0) == 1, "'Go' asks for the game screen with level 1 (%s)" % _label_text("FeedbackLabel"))

	await _press("-")
	var scroll: Control = _overlay.panel.find_child("Scroll", true, false) as Control
	var collapsed_height: float = _overlay.panel.size.y
	_check(scroll != null and not scroll.visible and collapsed_height < 80.0, "the panel collapses to its header (%d px high)" % int(collapsed_height))
	await _press("+")
	await _frames(1)
	_check(scroll != null and scroll.visible and _overlay.panel.size.y > collapsed_height, "and opens again")

	await _press("x")
	_check(not _overlay.is_panel_open(), "the header's x closes the panel")


func _test_console_without_session() -> void:
	_section("console with no session")
	_overlay.toggle_console()
	await _frames(2)
	for line: String in SESSION_COMMANDS:
		var answer: String = _overlay.run_command(line)
		_check(answer == DebugCommands.NO_LEVEL, "'%s' -> '%s'" % [line, answer])

	var help: String = _overlay.run_command("help")
	var missing: PackedStringArray = PackedStringArray()
	for command_name: String in DebugCommands.command_names():
		if not help.contains(command_name):
			missing.append(command_name)
	_check(missing.is_empty() and DebugCommands.command_names().size() >= 15, "help lists all %d commands %s" % [DebugCommands.command_names().size(), str(missing)])
	_check(_overlay.run_command("speed 0.25").contains("0.25x") and is_equal_approx(_overlay.context.speed, 0.25), "speed 0.25 is remembered for the next board")
	_overlay.run_command("speed 1")
	_check(_overlay.run_command("trace on").contains("ON") and _overlay.context.trace, "trace on")
	_check(_overlay.run_command("trace off").contains("OFF") and not _overlay.context.trace, "trace off")
	_overlay.context.show_paths = true
	_check(_overlay.run_command("trace").contains("no turn has been resolved"), "trace with nothing to show")
	_check(_overlay.run_command("stars").contains("of %d stars" % (GameTypes.LEVEL_COUNT * 3)), "stars prints the saved progress")
	_check(_overlay.run_command("unlock").contains("unlocked") and _save.get(&"unlock_all") == true, "unlock")
	_check(_save.get(&"unlock_all") == true and _overlay.run_command("unlock off").contains("saved progress") and _save.get(&"unlock_all") == false, "unlock off")
	_check(_overlay.run_command("level 99").contains("usage: level"), "level 99 gives the usage line")
	_check(_overlay.run_command("spawn purple 5 at 3,4").contains("usage: spawn"), "a bad particle type gives the usage line")
	_check(_overlay.run_command("frobnicate").contains("unknown command"), "an unknown command says so")
	_check(_overlay.run_command("") == "" and _overlay.run_command("   ") == "", "an empty line does nothing")
	_check(_overlay.console.get_output_text().contains("] entropy") and _overlay.console.get_output_text().contains(DebugCommands.NO_LEVEL), "the scrollback shows the commands and their answers")
	_overlay.run_command("clear")
	_check(_overlay.console.get_output_lines().size() <= 1, "clear empties the scrollback")
	_overlay.toggle_console()
	await _frames(2)


func _test_typing() -> void:
	_section("typing in the console")
	var line: LineEdit = _overlay.console.get_line_edit()
	# The probe works: with the console closed a key gets through.
	_probe.seen = 0
	await _key(KEY_P, "p".unicode_at(0))
	_check(_probe.seen > 0, "with the console closed a key press reaches the game (%d events)" % _probe.seen)

	_overlay.toggle_console()
	await _frames(2)
	line.clear()
	_probe.seen = 0
	await _type("r1x p")
	_check(line.text == "r1x p", "letters bound to game shortcuts are typed into the line ('%s')" % line.text)
	await _key(KEY_SHIFT)
	await _key(KEY_F5)
	await _key(KEY_DELETE)
	await _tap(&"start_pulse")
	await _tap(&"ui_accept")
	_check(_probe.seen == 0, "no key and no action reached the game while typing (%d got through)" % _probe.seen)
	_check(_overlay.is_console_open() and line.has_focus(), "the console is still open and focused")

	line.clear()
	_overlay.console.clear_output()
	await _type("entropy")
	await _key(KEY_ENTER)
	_check(line.text.is_empty(), "Enter empties the input line")
	_check(_overlay.console.get_output_text().contains("] entropy") and _overlay.console.get_output_text().contains(DebugCommands.NO_LEVEL),
		"Enter runs the typed command: %s" % str(_overlay.console.get_output_lines()))
	await _type("help speed")
	await _key(KEY_ENTER)
	_check(_overlay.console.get_output_text().contains("speed <x>"), "a second command runs")
	await _key(KEY_UP)
	_check(line.text == "help speed", "Up recalls the last command ('%s')" % line.text)
	await _key(KEY_UP)
	_check(line.text == "entropy", "Up again recalls the one before ('%s')" % line.text)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	_check(line.text.is_empty(), "Down comes back to the empty line ('%s')" % line.text)
	await _type("ent")
	await _key(KEY_TAB)
	_check(line.text == "entropy ", "Tab completes a command name ('%s')" % line.text)
	_check(line.has_focus(), "Tab does not move the focus away")
	_check(_probe.seen == 0, "still nothing reached the game (%d got through)" % _probe.seen)
	line.clear()
	await _key(KEY_ESCAPE)
	_check(not _overlay.is_console_open() and not _overlay.is_capturing_keyboard(), "Escape closes the console")
	_probe.seen = 0
	await _key(KEY_P, "p".unicode_at(0))
	_check(_probe.seen > 0, "and keys reach the game again")


func _test_step_counter() -> void:
	_section("cascade step counter")
	var session: GameSession = _new_level_one_session()
	_check(session != null, "level 1 loads")
	if session == null:
		return
	session.apply_actions(session.solution_actions_for_current_turn())
	var result: TurnResult = session.resolve_pulse()
	_check(result != null and result.step_count > 0, "its first turn resolves")
	if result == null:
		return
	_overlay.toggle_panel()
	await _frames(1)
	# The way the board replays a turn.
	_events.emit_signal(&"pulse_started", result.turn)
	_check(_overlay.cascade_step == 0 and _overlay.cascade_events == 0, "pulse_started resets the counter")
	var events: Array[Dictionary] = result.all_events()
	for event: Dictionary in events:
		_events.emit_signal(&"cascade_event", event)
	_events.emit_signal(&"turn_finished", result)
	await _frames(1)
	_check(_overlay.cascade_events == events.size(), "every replayed event is counted (%d)" % _overlay.cascade_events)
	_check(_overlay.cascade_step == result.step_count, "the step counter ends on step %d of %d" % [_overlay.cascade_step, result.step_count])
	_check(_label_text("CascadeStep").begins_with("cascade step %d " % result.step_count), "and the panel shows it: '%s'" % _label_text("CascadeStep"))
	_check(_label_text("Status") == DebugCommands.NO_LEVEL, "the session tools still say 'no level running'")
	_events.emit_signal(&"pulse_started", 1)
	_check(_overlay.cascade_step == 0 and _overlay.cascade_events == 0, "the next pulse starts from 0")

	# Every turn of every stored solution: steps of moves only, merges,
	# splits, Excited particles, with and without entropy events.
	var turns_replayed: int = 0
	var levels_replayed: int = 0
	var wrong: PackedStringArray = PackedStringArray()
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if _levels.call(&"has_level", number) != true:
			continue
		var level: LevelData = _levels.call(&"load_level", number) as LevelData
		if level == null:
			continue
		var play: GameSession = GameSession.create(level)
		if play == null:
			continue
		levels_replayed += 1
		var guard: int = 0
		while not play.is_finished and guard < GameTypes.MAX_TURNS:
			guard += 1
			play.apply_actions(play.solution_actions_for_current_turn())
			var turn: TurnResult = play.resolve_pulse()
			if turn == null:
				break
			turns_replayed += 1
			_events.emit_signal(&"pulse_started", turn.turn)
			for event: Dictionary in turn.all_events():
				_events.emit_signal(&"cascade_event", event)
			_events.emit_signal(&"turn_finished", turn)
			if _overlay.cascade_step != turn.step_count:
				wrong.append("level %d turn %d: counted %d of %d" % [number, turn.turn + 1, _overlay.cascade_step, turn.step_count])
	_check(turns_replayed > 0 and wrong.is_empty(), "the counter matches the step count on all %d turns of the %d levels' solutions %s" % [turns_replayed, levels_replayed, str(wrong)])
	_overlay.toggle_panel()
	await _frames(1)


func _test_with_session() -> void:
	_section("a level 1 session, still no board")
	var session: GameSession = _new_level_one_session()
	if session == null:
		_check(false, "level 1 loads")
		return
	var cell: Vector2i = _first_free_cell(session)
	_check(cell.x >= 0, "level 1 has a free cell (%d,%d)" % [cell.x, cell.y])
	_events.set(&"current_session", session)
	_overlay.toggle_panel()
	await create_timer(REFRESH_WAIT_SEC).timeout
	await _frames(2)
	_check(_label_text("Status").begins_with("Level 1: %s" % session.level.name), "status: '%s'" % _label_text("Status").replace("\n", " | "))
	_check(_label_text("Entropy").begins_with("chaos "), "entropy readout: '%s'" % _label_text("Entropy"))
	_check(_label_text("Inspector").contains("cell 0,0"), "the inspector describes the target cell")
	_check(_label_text("ComboLog").contains("no turn resolved yet"), "combo log: '%s'" % _label_text("ComboLog").replace("\n", " | "))

	_overlay.target_cell = cell
	await _press("Spawn")
	_check(_label_text("FeedbackLabel").begins_with("queued "), "force spawn: '%s'" % _label_text("FeedbackLabel"))
	var debug_spawns: int = 0
	for entry: Dictionary in session.get_wave_preview():
		if entry.get("source_index", 0) == -1:
			debug_spawns += 1
	_check(debug_spawns == 1, "the particle is queued for the next pulse")
	var stock_before: int = session.operators_unused()
	session.ignore_stock = false
	await _press("Place")
	_check(session.get_operator(cell) != null, "force operator: '%s'" % _label_text("FeedbackLabel"))
	_check(not session.ignore_stock, "and the session's stock rule is back afterwards")
	var extra: String = _overlay.run_command("place divider at %d,%d up" % [cell.x, cell.y])
	var placed_type: int = session.get_operator(cell).type if session.get_operator(cell) != null else -1
	_check(placed_type == GameTypes.OpType.DIVIDER and session.get_operator(cell).dir == GameTypes.DIR_UP,
		"an operator the level does not stock replaces it (%s; stock left %d -> %d)" % [extra, stock_before, session.operators_unused()])

	var slider: HSlider = _overlay.panel.find_child("ChaosOverride", true, false) as HSlider
	_check(slider != null and slider.editable, "the entropy override slider is enabled")
	if slider != null:
		slider.value = 80.0
		await _frames(1)
		_check(is_equal_approx(session.chaos, 80.0), "the slider sets chaos to %s" % DebugCommands.fmt(session.chaos))
	_overlay.run_command("set chaos 40")
	_check(is_equal_approx(session.chaos, 40.0), "set chaos 40")

	await _press("God: off")
	_check(session.god_mode and _button("God: ON") != null, "the god button switches god mode on")
	await _press("God: ON")
	_check(not session.god_mode and _button("God: off") != null, "and off")

	_check(_overlay.run_command("entropy").begins_with("chaos 40"), "entropy prints the values")
	_check(_overlay.run_command("status").begins_with("level 1 "), "status")
	_check(_overlay.run_command("grid").contains("/"), "grid shows the forced divider")
	_check(_overlay.run_command("cell %d,%d" % [cell.x, cell.y]).contains("Divider"), "cell describes it")

	await _press("Skip turn")
	_check(session.turn_index == 1 or session.is_finished, "skip turn resolves the turn (%s)" % _label_text("FeedbackLabel").replace("\n", " | "))
	_check(session.is_finished or session.phase == GameSession.PHASE_PLAN, "and the session is back in the plan phase")
	_check(_overlay.run_command("combos").contains("turn 1"), "combos lists the turn")
	_check(_overlay.run_command("trace").contains("turn 1:"), "trace lists the particle paths of the turn")
	await create_timer(REFRESH_WAIT_SEC).timeout
	_check(_label_text("Inspector").contains("last turn"), "the inspector follows the session")

	_navigations.clear()
	var win: String = _overlay.run_command("win 2")
	var shown: bool = _navigations.size() == 1 and _navigations[0]["screen"] == &"level_complete"
	var params: Dictionary = _navigations[0]["params"] if shown else {}
	_check(shown and params.get("stars", 0) == 2 and params.get("outcome", &"") == GameTypes.OUTCOME_WIN and params.get("level_number", 0) == 1,
		"win 2 opens the result screen with a 2-star win (%s)" % win)
	_check(_save.call(&"get_stars", 1) == 2 and _save.call(&"is_unlocked", 2) == true, "and records it (in the scratch save)")

	_events.set(&"current_session", null)
	await create_timer(REFRESH_WAIT_SEC).timeout
	_check(_label_text("Status") == DebugCommands.NO_LEVEL, "without the session the panel says 'no level running' again")
	_overlay.toggle_panel()
	await _frames(1)


## A real left click (press and release) at a viewport position.
func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		# push_input() takes window coordinates and applies the content
		# scale itself, so `at` (viewport coordinates) is converted back.
		var window_at: Vector2 = root.get_final_transform() * at
		event.position = window_at
		event.global_position = window_at
		root.push_input(event)
	await _frames(2)


func _test_ranges_and_tracker() -> void:
	_section("operator ranges and the particle tracker (stand-in board)")
	var session: GameSession = _new_level_one_session()
	if session == null:
		_check(false, "level 1 loads")
		return
	var board: CellBoard = CellBoard.new()
	board.size = session.grid.size
	root.add_child(board)
	root.move_child(board, 0)
	_events.set(&"current_session", session)
	_events.set(&"current_board", board)
	var marks: DebugMarks = _overlay.marks
	_check(marks != null and marks.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the Marks layer exists and never takes the mouse")
	_check(_overlay.get_child(0) == marks, "it is the overlay's first child, under the panel and the console")
	await _frames(2)
	_check(not marks.visible, "it is hidden while nothing is shown")

	session.apply_actions(session.solution_actions_for_current_turn())
	var operators: int = session.grid.operator_count()
	_check(operators > 0, "the level 1 solution places %d operator(s)" % operators)
	_check(_overlay.run_command("ranges on").contains("ON") and _overlay.context.show_ranges, "ranges on")
	await _frames(3)
	var expected_cells: int = 0
	for cells: Variant in DebugCommands.operator_ranges(session).values():
		expected_cells += (cells as Array).size()
	_check(marks.visible and marks.range_cell_count() == expected_cells, "the range circles cover %d cells (%d expected)" % [marks.range_cell_count(), expected_cells])
	_check(_overlay.run_command("ranges").contains("facing"), "'ranges' lists them as text")

	_overlay.toggle_panel()
	await _frames(2)
	var ranges_box: CheckBox = _overlay.panel.find_child("Ranges", true, false) as CheckBox
	_check(ranges_box != null and ranges_box.button_pressed, "the panel's Ranges box shows the state")
	if ranges_box != null:
		ranges_box.button_pressed = false
		await _frames(3)
	_check(not _overlay.context.show_ranges and marks.range_cell_count() == 0, "unticking it turns the circles off")

	var turn: TurnResult = session.resolve_pulse()
	var spawns: Array[Dictionary] = turn.events_of(&"spawn")
	_check(not spawns.is_empty(), "turn 1 spawned %d particle(s)" % spawns.size())
	var source_cell: Vector2i = spawns[0]["pos"] if not spawns.is_empty() else Vector2i.ZERO
	var click_at: Vector2 = board.get_cell_rect(source_cell).get_center()
	board.clicks = 0
	await _click(click_at)
	_check(_overlay.context.track.is_empty() and board.clicks == 1, "without 'Click to track' a click reaches the board")
	var track_box: CheckBox = _overlay.panel.find_child("TrackClick", true, false) as CheckBox
	_check(track_box != null, "the panel has a 'Click to track' box")
	if track_box != null:
		track_box.button_pressed = true
		await _frames(1)
	board.clicks = 0
	await _click(click_at)
	var tracked: bool = not _overlay.context.track.is_empty()
	_check(tracked and _label_text("FeedbackLabel").begins_with("tracking #"), "a click on the source cell tracks a particle: '%s'" % _label_text("FeedbackLabel").get_slice("\n", 0))
	_check(board.clicks == 0, "and the click does not reach the board")
	var first_id: int = _overlay.context.track.get("id", -1)
	await _frames(3)
	var path_cells: int = (_overlay.context.track.get("cells", []) as Array).size()
	_check(marks.visible and path_cells > 1 and marks.track_cell_count() == path_cells, "the path is drawn (%d of %d cells)" % [marks.track_cell_count(), path_cells])
	_check_points(marks.track_points(), _track_centres(board), "the stand-in board's track")
	_check(marks.track_color() == UiStyle.color(DebugMarks.TOKEN_TRACK) and marks.track_end_color() == UiStyle.color(DebugMarks.TOKEN_TRACK_END),
		"the track is drawn in the UiStyle tokens %s and %s" % [DebugMarks.TOKEN_TRACK, DebugMarks.TOKEN_TRACK_END])
	_check(is_equal_approx(DebugMarks.stroke(3.0), 3.0), "a 3 px track line is 3 px at font scale 1.0 (%.2f)" % DebugMarks.stroke(3.0))
	await _check_settings_follow()

	# A click inside the panel is not a track click, even with a board cell
	# under it: the board is moved so that `source_cell` lies under the panel.
	_overlay.run_command("track off")
	_check(_overlay.context.track.is_empty(), "track off clears it before the panel click")
	var panel_point: Vector2 = _label("Status").get_global_rect().get_center()
	board.origin = panel_point - (Vector2(source_cell) + Vector2(0.5, 0.5)) * CellBoard.CELL
	_check(board.cell_at_position(panel_point) == source_cell, "the source cell %s now lies under the panel" % str(source_cell))
	var feedback_before: String = _label_text("FeedbackLabel")
	await _click(panel_point)
	_check(_overlay.context.track.is_empty() and _label_text("FeedbackLabel") == feedback_before, "a click on the panel over that cell is not a track click")
	board.origin = CellBoard.ORIGIN
	await _click(click_at)
	_check(_overlay.context.track.get("id", -1) == first_id, "the same cell outside the panel tracks #%d again" % first_id)
	_check(_overlay.run_command("track").begins_with("tracking #"), "'track' shows the tracked path again")

	if not session.is_finished:
		session.begin_plan()
		session.resolve_pulse()
		await _frames(3)
		_check(marks.track_cell_count() == 0, "a newer turn drops the old track from the board")
	_check(_overlay.run_command("track off").contains("cleared") and _overlay.context.track.is_empty(), "track off")
	if track_box != null:
		track_box.button_pressed = false
	_overlay.toggle_panel()
	await _frames(3)
	_check(not marks.visible, "with both tools off the Marks layer hides again")
	_events.set(&"current_session", null)
	_events.set(&"current_board", null)
	board.queue_free()
	await _frames(1)


## Centres of the tracked path's cells on `board` (viewport coordinates).
func _track_centres(board: Node) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for cell: Vector2i in (_overlay.context.track.get("cells", []) as Array):
		var rect: Rect2 = board.call(&"get_cell_rect", cell)
		points.append(rect.get_center())
	return points


## Centres of every operator's range cells on `board`, in the order the Marks
## layer draws them.
func _range_centres(board: Node, session: GameSession) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for op: OperatorBase in session.grid.operators_row_major():
		for cell: Vector2i in DebugCommands.operator_range(session.grid, op):
			var rect: Rect2 = board.call(&"get_cell_rect", cell)
			points.append(rect.get_center())
	return points


## Checks that the Marks layer drew at `expected` (same count, same order,
## each point within POINT_TOLERANCE).
func _check_points(drawn: PackedVector2Array, expected: PackedVector2Array, what: String) -> void:
	var worst: float = 0.0
	for index: int in mini(drawn.size(), expected.size()):
		worst = maxf(worst, drawn[index].distance_to(expected[index]))
	_check(not expected.is_empty() and drawn.size() == expected.size() and worst <= POINT_TOLERANCE,
		"%s: %d marks drawn at the cell centres of %d cells (worst %.2f px off)" % [what, drawn.size(), expected.size(), worst])


## Sets a SettingsManager value in memory only (the settings file is a
## scratch file for the run anyway) and tells the listeners.
func _set_setting(property: String, key: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal(&"setting_changed", key, value)


## The track colours and line widths follow high contrast, a colour-blind
## mode and the font scale (UiStyle tokens read at every draw).
func _check_settings_follow() -> void:
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_check(DebugMarks.track_color() == UiStyle.color_for(DebugMarks.TOKEN_TRACK, true) and DebugMarks.track_end_color() == UiStyle.color_for(DebugMarks.TOKEN_TRACK_END, true),
		"high contrast: the track uses the high-contrast tokens")
	_check(DebugMarks.stroke(3.0) > 3.0, "high contrast: the track line is wider (%.2f px)" % DebugMarks.stroke(3.0))
	await _frames(2)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	_check(DebugMarks.track_color() == UiStyle.color_for(DebugMarks.TOKEN_TRACK, false, &"deuteranopia")
		and DebugMarks.track_color() != UiStyle.color_for(DebugMarks.TOKEN_TRACK, false),
		"deuteranopia: the track takes the mode's accent")
	await _frames(2)
	_check(_catcher.messages.is_empty(), "the Marks layer draws in high contrast and deuteranopia without errors")
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	_set_setting("font_scale", &"font_scale", 2.0)
	_check(is_equal_approx(DebugMarks.stroke(3.0), 6.0), "font scale 2.0: the 3 px track line is 6 px (%.2f)" % DebugMarks.stroke(3.0))
	_set_setting("font_scale", &"font_scale", 1.0)


## A turn of a stored solution where some cell was passed by at least two
## particles: {"level", "turns" (turns resolved before it), "pos"}, or {}.
## Only cells up to 8,8 count, so the cell stays clear of the panel on the
## stand-in board. With `first_turn_only` only turn 1 is searched.
func _find_shared_cell(first_turn_only: bool = false) -> Dictionary:
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if _levels.call(&"has_level", number) != true:
			continue
		var level: LevelData = _levels.call(&"load_level", number) as LevelData
		var play: GameSession = GameSession.create(level) if level != null else null
		if play == null:
			continue
		var turn: int = 0
		while not play.is_finished and turn < GameTypes.MAX_TURNS:
			if turn > 0:
				play.begin_plan()
			play.apply_actions(play.solution_actions_for_current_turn())
			var result: TurnResult = play.resolve_pulse()
			if result == null:
				break
			for y: int in mini(play.grid.size.y, 9):
				for x: int in mini(play.grid.size.x, 9):
					var pos: Vector2i = Vector2i(x, y)
					var first: int = DebugCommands.pick_particle_at(result, pos)
					if first >= 0 and DebugCommands.pick_particle_at(result, pos, [], first) != first:
						return {"level": number, "turns": turn, "pos": pos}
			if first_turn_only:
				break
			turn += 1
	return {}


## Plays `turns` + 1 turns of level `number`'s solution; the last one is the
## turn to track in.
func _session_after(number: int, turns: int) -> GameSession:
	var level: LevelData = _levels.call(&"load_level", number) as LevelData
	var play: GameSession = GameSession.create(level) if level != null else null
	if play == null:
		return null
	for turn: int in turns + 1:
		if turn > 0:
			play.begin_plan()
		play.apply_actions(play.solution_actions_for_current_turn())
		play.resolve_pulse()
	return play


func _test_same_cell_cycles() -> void:
	_section("clicking a cell again tracks the next particle (stand-in board)")
	var found: Dictionary = _find_shared_cell()
	_check(not found.is_empty(), "a stored solution has a turn with two particles on one cell (level %s, turn %s, cell %s)"
		% [str(found.get("level", "-")), str(int(found.get("turns", -1)) + 1), str(found.get("pos", "-"))])
	if found.is_empty():
		return
	var session: GameSession = _session_after(found["level"], found["turns"])
	if session == null:
		_check(false, "level %d loads" % found["level"])
		return
	var pos: Vector2i = found["pos"]
	var board: CellBoard = CellBoard.new()
	board.size = session.grid.size
	root.add_child(board)
	root.move_child(board, 0)
	_events.set(&"current_session", session)
	_events.set(&"current_board", board)
	_overlay.toggle_panel()
	await _frames(2)
	var track_box: CheckBox = _overlay.panel.find_child("TrackClick", true, false) as CheckBox
	track_box.button_pressed = true
	await _frames(1)
	var at: Vector2 = board.get_cell_rect(pos).get_center()
	_check(not _overlay.panel.get_global_rect().has_point(at), "the cell is not under the panel")
	var result: TurnResult = session.last_result
	var expected_first: int = DebugCommands.pick_particle_at(result, pos)
	var expected_second: int = DebugCommands.pick_particle_at(result, pos, [], expected_first)
	await _click(at)
	var first_id: int = _overlay.context.track.get("id", -1)
	_check(first_id == expected_first, "the first click tracks #%d (expected #%d)" % [first_id, expected_first])
	await _click(at)
	var second_id: int = _overlay.context.track.get("id", -1)
	_check(second_id == expected_second and second_id != first_id, "clicking the same cell again tracks the next particle #%d (expected #%d)" % [second_id, expected_second])
	await _frames(2)
	_check_points(_overlay.marks.track_points(), _track_centres(board), "the next particle's track")
	track_box.button_pressed = false
	_overlay.run_command("track off")
	_overlay.toggle_panel()
	_events.set(&"current_session", null)
	_events.set(&"current_board", null)
	board.queue_free()
	await _frames(2)


## A cell of `board` that shows a particle now, outside the panel and the
## console: {"pos", "ids"} (ids sorted), or {}. With `prefer_different`
## only a cell where the particle there now differs from the one a click
## would pick without the replay (the turn's first visitor of the cell).
func _live_cell(board: Control, session: GameSession, prefer_different: bool) -> Dictionary:
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var pos: Vector2i = Vector2i(x, y)
			var info: Dictionary = board.call(&"get_cell_info", pos)
			var ids: Array[int] = []
			for entry: Dictionary in (info.get("particles", []) as Array):
				ids.append(int(entry.get("id", -1)))
			if ids.is_empty():
				continue
			var centre: Vector2 = (board.call(&"get_cell_rect", pos) as Rect2).get_center()
			if _overlay.panel.get_global_rect().has_point(centre) or (_overlay.console.visible and _overlay.console.get_global_rect().has_point(centre)):
				continue
			ids.sort()
			if not prefer_different or DebugCommands.pick_particle_at(session.last_result, pos) != ids[0]:
				return {"pos": pos, "ids": ids}
	return {}


## The debug tools on the real game board (game_board.tscn with the first
## level whose turn 1 sends two particles over one cell, so that a click
## during the replay can tell the particle there now from the turn's first
## visitor), at 1280x720, or with `compact` at the 960x540 compact layout,
## where the window's content scale stretches the viewport (spec 15.16).
func _test_real_board(compact: bool) -> void:
	var label: String = "960x540 compact" if compact else "1280x720"
	_section("the real game board, %s" % label)
	var shared: Dictionary = _find_shared_cell(true)
	_check(not shared.is_empty(), "%s: a level's turn 1 sends two particles over one cell (level %s)" % [label, str(shared.get("level", "-"))])
	if shared.is_empty():
		return
	var level_number: int = shared["level"]
	var scale_before: Vector2i = root.content_scale_size
	var window_before: Vector2i = root.size
	# A 1280x720 window; the compact pass lays it out at 960x540, stretched
	# by 4/3 the way Main's content scale does on a small window.
	root.size = WINDOW_SIZE
	root.content_scale_size = COMPACT_SIZE if compact else WINDOW_SIZE
	await _frames(2)
	var view: Vector2 = root.get_visible_rect().size
	var wanted: Vector2 = Vector2(COMPACT_SIZE if compact else WINDOW_SIZE)
	_check(view.is_equal_approx(wanted) and UiStyle.is_compact(view) == compact,
		"%s: the viewport is %dx%d in a %dx%d window" % [label, int(view.x), int(view.y), root.size.x, root.size.y])
	var frame: Control = Control.new()
	frame.name = "Frame"
	frame.size = view
	root.add_child(frame)
	root.move_child(frame, 0)
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call(&"setup", {"level_number": level_number})
	frame.add_child(board)
	await _frames(3)
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(2)
	var session: GameSession = board.get("session") as GameSession
	_check(session != null and _events.get(&"current_board") == board, "%s: level %d is on the board, registered with GameEvents" % [label, level_number])
	if session == null:
		frame.queue_free()
		root.content_scale_size = scale_before
		root.size = window_before
		await _frames(2)
		return
	var marks: DebugMarks = _overlay.marks
	_check(board.call(&"play_solution_step") == true and session.grid.operator_count() > 0, "%s: the solution's operators are placed" % label)

	_check(_overlay.run_command("ranges on").contains("ON"), "%s: ranges on" % label)
	await _frames(3)
	_check(marks.visible, "%s: the Marks layer shows" % label)
	_check_points(marks.range_points(), _range_centres(board, session), "%s: range circles" % label)
	_overlay.run_command("ranges off")

	# Tracking during the replay: the particle on the cell now.
	_overlay.toggle_panel()
	await _frames(2)
	var track_box: CheckBox = _overlay.panel.find_child("TrackClick", true, false) as CheckBox
	track_box.button_pressed = true
	board.call(&"set_cascade_speed", 0.25)
	_check(board.call(&"start_pulse") == true and board.call(&"is_replaying") == true, "%s: the pulse replays" % label)
	var live: Dictionary = {}
	var deadline: int = Time.get_ticks_msec() + int(REPLAY_WAIT_SEC * 1000.0)
	while live.is_empty() and board.call(&"is_replaying") and Time.get_ticks_msec() < deadline:
		await process_frame
		live = _live_cell(board, session, true)
	_check(not live.is_empty(), "%s: during the replay a particle is on a free cell that another particle of the turn passed first (%s)" % [label, str(live)])
	if not live.is_empty():
		var pos: Vector2i = live["pos"]
		var ids: Array[int] = live["ids"]
		var centre: Vector2 = (board.call(&"get_cell_rect", pos) as Rect2).get_center()
		_check(board.call(&"cell_at_position", centre) == pos, "%s: the board puts cell %s under its rect centre" % [label, str(pos)])
		var first_visitor: int = DebugCommands.pick_particle_at(session.last_result, pos)
		await _click(centre)
		var tracked: int = _overlay.context.track.get("id", -1)
		_check(tracked == ids[0] and tracked != first_visitor,
			"%s: a click on %s during the replay tracks #%d, the particle there now %s (not the turn's first visitor #%d)" % [label, str(pos), tracked, str(ids), first_visitor])
		await _frames(2)
		_check(marks.track_cell_count() > 0, "%s: the track is drawn during the replay" % label)
		_check_points(marks.track_points(), _track_centres(board), "%s: the track" % label)
	board.call(&"skip_replay")
	await _frames(3)
	_check(not board.call(&"is_replaying"), "%s: the replay is finished" % label)

	var clear_pressed: bool = await _press("Clear")
	await _frames(2)
	_check(clear_pressed and _overlay.context.track.is_empty() and marks.track_cell_count() == 0 and _label_text("FeedbackLabel").contains("cleared"),
		"%s: the panel's Clear button stops tracking ('%s')" % [label, _label_text("FeedbackLabel")])
	track_box.button_pressed = false
	_overlay.toggle_panel()
	await _frames(2)
	_check(not marks.visible, "%s: the Marks layer hides again" % label)

	frame.queue_free()
	await _frames(2)
	_events.set(&"current_session", null)
	_events.set(&"current_board", null)
	root.content_scale_size = scale_before
	root.size = window_before
	await _frames(2)


func _test_teardown() -> void:
	_section("teardown")
	_overlay.toggle_panel()
	_overlay.toggle_console()
	await _frames(2)
	_overlay.queue_free()
	_probe.queue_free()
	await _frames(3)
	_check(not is_instance_valid(_overlay), "the overlay frees cleanly with both windows open")
	var listeners_now: int = _events.get_signal_connection_list(&"cascade_event").size()
	_check(listeners_now == _listeners_before, "and leaves no connection on GameEvents.cascade_event (%d before it, %d now)" % [_listeners_before, listeners_now])
	_overlay = null
	_probe = null
	# A stray event after the overlay is gone must not reach a freed object.
	_events.emit_signal(&"pulse_started", 0)
	await _frames(1)
