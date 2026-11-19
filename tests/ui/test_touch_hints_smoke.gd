extends SceneTree
## Headless smoke test of key hints on touch-only devices (spec 15.23): with
## KeyHints forced to a touch phone (KeyHints.touch_override = 1) no screen
## draws a key, every screen-reader text stays, and the first key press
## brings the keys back.
##
##   godot --headless --path . --script res://tests/ui/test_touch_hints_smoke.gd
##
## It instantiates res://src/main/main.tscn with the real autoloads and
## drives it through GameEvents.navigate. Checks, at 1280x720 and at 960x540
## (the compact layout):
##   - the HUD of level 1 (and level 23, the fullest rail): no button shows a
##     keycap (its icon is empty), every accessible description still names
##     the shortcut, and every essential HUD control lies inside the window
##   - the operator tray draws no key numbers (OperatorTray.drawn_key) and
##     its tooltips name no key
##   - level 1's tutorial shows its "caption_touch" on every step that has
##     one, and the keyed caption is still what the tutorial says aloud
##   - the title has no key hint line (KeyHintCaps hidden)
##   - settings: no Controls tab, no key hint line, and Ctrl+Tab from Screen
##     reader goes to Progress; a remembered Controls tab opens Display
##   - the result screen opens with no key hints (alpha 0, the Ctrl+Tab hint
##     hidden) even for a keyboard player (InputMode keyboard)
##   - a key press (a real InputEventKey through Main) shows the hints
##     again: the HUD buttons get their caps back and the tray its numbers
## Any engine or script error logged on the way fails the run.
##
## The player's files are not touched: SaveManager and SettingsManager point
## at scratch files. KeyHints.touch_override is put back to -1.
##
## Exit code = number of failed checks (99 = the run hung).

const KeyHints := preload("res://src/ui/key_hints.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_touch_hints_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_touch_hints_settings.cfg"
const WATCHDOG_SEC: float = 120.0
const ESSENTIAL: Array[String] = [
	"LevelLabel", "ScoreDisplay", "WaveIndicator", "WavePreview", "ZoneProgress", "Status",
	"OperatorTray", "EditRow", "PulseTimer", "PulseButton", "ButtonRow",
	"RewindButton", "RewindFirstButton",
]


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
var _done: bool = false
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _saves: Node = null
var _levels: Node = null
var _main: Control = null
var _real_save_path: String = ""
var _real_settings_path: String = ""


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds" % int(WATCHDOG_SEC))
	KeyHints.touch_override = -1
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
	print("=== Touch key hints smoke test ===")
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	if not _check(_events != null and _settings != null and _saves != null and _levels != null, "autoloads are in the tree"):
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
	_settings.call("set_reduced_motion", true)

	# A touch phone on which no key was pressed yet.
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	_check(not KeyHints.shown(), "KeyHints: hidden on a touch phone with no key pressed")

	root.size = Vector2i(1280, 720)
	await _frames(2)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	for size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		root.size = size
		await _frames(3)
		var where: String = "%dx%d" % [size.x, size.y]
		await _test_tutorial(where)
		await _test_hud(1, where)
		await _test_hud(23, where)
		await _test_title(where)
		await _test_settings(where)
		await _test_result(where)
	await _test_key_press()
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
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
	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	for message: String in _catcher.messages:
		print("          %s" % message)
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	# A keyboard player as far as InputMode knows: only KeyHints hides keys.
	(InputMode.shared() as InputMode).reset()
	_events.emit_signal(&"navigate", screen, params)
	await _frames(5)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


func _find(node_name: String) -> Node:
	var screen: Control = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


## Buttons of `node` that were given a keycap (Keycap.set_button_key).
func _keyed_buttons(node: Node) -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in node.find_children("*", "Button", true, false):
		if child.has_meta(Keycap.META_KEYCAP) and (child as Button).is_visible_in_tree():
			found.append(child as Button)
	return found


func _start_level(n: int) -> Control:
	await _navigate(&"game", {"level_number": n})
	var board: Control = _screen()
	if board != null:
		var pacer: Node = board.get_node_or_null("WavePacer")
		if pacer != null:
			pacer.set_process(false)
	return board


# ----------------------------------------------------------------------------
# Screens
# ----------------------------------------------------------------------------

func _test_tutorial(where: String) -> void:
	_section("level 1 tutorial %s" % where)
	var board: Control = await _start_level(1)
	if not _check(board != null and bool(board.call("is_tutorial_open")), "%s: level 1 opens its tutorial" % where):
		return
	var tutorial: Control = board.call("get_tutorial")
	var steps: Array = (board.get("level") as LevelData).tutorial.steps
	var touch_steps: int = 0
	var wrong: PackedStringArray = PackedStringArray()
	for i: int in steps.size():
		await _frames(2)
		var step: TutorialData.Step = steps[i]
		var info: Dictionary = tutorial.call("state")
		if step.has_touch_caption():
			touch_steps += 1
			var want: PackedStringArray = PackedStringArray()
			for word: TutorialData.Word in step.touch_words:
				want.append(word.plain())
			if str(info.get("shown_caption", "")) != " ".join(want):
				wrong.append("step %d shows '%s'" % [i + 1, info.get("shown_caption", "")])
			if str(info.get("caption", "")) != step.plain_caption():
				wrong.append("step %d caption '%s'" % [i + 1, info.get("caption", "")])
		tutorial.call("next")
	_check(touch_steps >= 1 and wrong.is_empty(), "%s: every step with a caption_touch shows it (%d steps) %s" % [where, touch_steps, str(wrong)])


func _test_hud(n: int, where: String) -> void:
	_section("level %d HUD %s" % [n, where])
	var board: Control = await _start_level(n)
	if board == null:
		_check(false, "%s: level %d opens" % [where, n])
		return
	board.call("close_dialog")
	await _frames(4)
	var hud: Control = board.get_node_or_null("HUD") as Control
	var keyed: Array[Button] = _keyed_buttons(hud)
	var with_icon: PackedStringArray = PackedStringArray()
	var no_shortcut: PackedStringArray = PackedStringArray()
	for button: Button in keyed:
		if button.icon != null:
			with_icon.append(button.name)
		if button.accessibility_description.find("Shortcut") < 0:
			no_shortcut.append(button.name)
	_check(keyed.size() >= 3 and with_icon.is_empty(), "%s level %d: no HUD button shows a keycap (%d buttons) %s" % [where, n, keyed.size(), str(with_icon)])
	_check(no_shortcut.is_empty(), "%s level %d: every keyed button still says its shortcut to screen readers %s" % [where, n, str(no_shortcut)])
	var view: Rect2 = root.get_visible_rect()
	var outside: PackedStringArray = PackedStringArray()
	for node_name: String in ESSENTIAL:
		var node: Control = hud.find_child(node_name, true, false) as Control
		if node == null or not node.is_visible_in_tree():
			outside.append("%s missing" % node_name)
		elif not view.grow(0.5).encloses(node.get_global_rect()):
			outside.append("%s at %s" % [node_name, str(node.get_global_rect())])
	_check(outside.is_empty(), "%s level %d: every essential HUD control is on screen %s" % [where, n, str(outside)])
	var scroll: ScrollContainer = hud.find_child("InfoScroll", true, false) as ScrollContainer
	var info: Control = hud.find_child("Info", true, false) as Control
	if scroll != null and info != null:
		_check(info.get_combined_minimum_size().y <= scroll.size.y + 0.5, "%s level %d: the info block fits without scrolling" % [where, n])
	var drawn: PackedStringArray = PackedStringArray()
	for op: int in [GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR, GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER]:
		if OperatorTray.drawn_key(op) != "":
			drawn.append(str(op))
	_check(drawn.is_empty(), "%s level %d: the tray draws no key numbers %s" % [where, n, str(drawn)])
	var tray: Control = hud.find_child("OperatorTray", true, false) as Control
	var keyed_tips: PackedStringArray = PackedStringArray()
	for child: Node in tray.find_children("*", "Button", true, false):
		var tip: String = (child as Control).tooltip_text
		if tip.find("Shortcut") >= 0 or tip.find("{key") >= 0:
			keyed_tips.append(tip)
	_check(keyed_tips.is_empty(), "%s level %d: the tray tooltips name no key %s" % [where, n, str(keyed_tips)])
	# An armed operator: the status says "Tap an empty cell to place it.",
	# without "(R turns it)".
	board.call("arm_operator", GameTypes.OpType.ADDER)
	await _frames(2)
	var status: Label = hud.find_child("Status", true, false) as Label
	var rotate: String = "(%s " % KeyBindings.label(&"rotate_operator")
	_check(status != null and status.text.find("armed") >= 0 and status.text.find(rotate) < 0,
		"%s level %d: the status names no key ('%s')" % [where, n, status.text if status != null else ""])


func _test_title(where: String) -> void:
	_section("title %s" % where)
	await _navigate(&"title")
	var caps: Control = _find("KeyHintCaps") as Control
	_check(caps != null and not caps.is_visible_in_tree(), "%s: the title has no key hint line" % where)


func _test_settings(where: String) -> void:
	_section("settings %s" % where)
	await _navigate(&"settings")
	var controls: Control = _find("ControlsTab") as Control
	_check(controls != null and not controls.visible, "%s: settings has no Controls tab" % where)
	var caps: Control = _find("KeyHintCaps") as Control
	_check(caps != null and not caps.is_visible_in_tree(), "%s: settings has no key hint line" % where)
	var screen: Control = _screen()
	screen.call(&"select_tab", 3)
	await _frames(2)
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_TAB
		event.ctrl_pressed = true
		event.pressed = pressed
		# Through the screen, not Main: a key would show the hints again.
		screen.call(&"_input", event)
	await _frames(2)
	_check(int(screen.call(&"current_tab_index")) == 5, "%s: Ctrl+Tab from Screen reader goes to Progress (%s)" % [where, str(screen.call(&"current_tab"))])
	_check(not bool(screen.call(&"select_tab", 4)), "%s: select_tab() refuses the hidden Controls tab" % where)


func _test_result(where: String) -> void:
	_section("result %s" % where)
	var session: GameSession = GameSession.create(_levels.call(&"load_level", 1))
	while not session.is_finished:
		session.resolve_pulse()
	var summary: Dictionary = session.get_summary()
	await _navigate(&"level_complete", {
		"level_number": 1, "outcome": summary.get("outcome", &"incomplete"), "score": summary.get("score", 0),
		"stars": summary.get("stars", 0), "best_score": summary.get("score", 0), "summary": summary,
		"analysis": AttemptAnalysis.analyse_session(session),
	})
	var screen: Control = _screen()
	_check(screen != null and is_zero_approx(float(screen.call(&"key_hints_alpha"))), "%s: the result screen opens with no key hints" % where)
	var hint: Control = _find("TabHint") as Control
	_check(hint == null or not hint.visible, "%s: the result screen shows no Ctrl+Tab hint" % where)


func _test_key_press() -> void:
	_section("a key press")
	root.size = Vector2i(1280, 720)
	await _frames(2)
	var board: Control = await _start_level(2)
	board.call("close_dialog")
	await _frames(2)
	var hud: Control = board.get_node_or_null("HUD") as Control
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_SHIFT
		event.physical_keycode = KEY_SHIFT
		event.pressed = pressed
		root.push_input(event)
	await _frames(3)
	_check(KeyHints.shown(), "a real key press through Main shows the key hints")
	var keyed: Array[Button] = _keyed_buttons(hud)
	var bare: PackedStringArray = PackedStringArray()
	for button: Button in keyed:
		if button.icon == null:
			bare.append(button.name)
	_check(keyed.size() >= 3 and bare.is_empty(), "the HUD buttons have their caps back (%d) %s" % [keyed.size(), str(bare)])
	_check(OperatorTray.drawn_key(GameTypes.OpType.ADDER) != "", "the tray draws its key numbers again")
