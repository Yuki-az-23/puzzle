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
##   - the HUD of level 14 (and level 62, the fullest rail): no button shows a
##     keycap (its icon is empty), every accessible description still names
##     the shortcut, and every essential HUD control lies inside the window
##     its tooltip has no "Shortcut:" and no keycap tooltip (the HUD's icon
##     buttons, HudIcons, never draw a cap: their key is in the tooltip
##     only); the rewind button's tooltip names no key; the status line is
##     written without key names, and its accessible name keeps them, a
##     hint's words too
##   - the operator tray draws no key numbers (what its last draw put on each
##     button, last_drawn_key()) and its tooltips name no key
##   - level 15's tutorial (opened on request) draws its "caption_touch" on every step that has
##     one (the words the caption control was given), the keyed caption is
##     still what the tutorial says aloud, and its buttons show no cap and
##     no "Shortcut:" tooltip
##   - the title has no key hint line (KeyHintCaps hidden) and says it in
##     its entry announcement instead
##   - settings: no Controls tab, no key hint line, Ctrl+Tab from Screen
##     reader goes to Progress, the tabs count five ("tab 5 of 5") and
##     their tooltips name no key
##   - the result screen opens with no key hints (alpha 0, the Ctrl+Tab hint
##     hidden) even for a keyboard player (InputMode keyboard)
##   - the splash's Continue button shows no cap
##   - touch help on level 14 (spec 15.23; the tap cycle, first world Part C):
##     the current piece's status reads "Tap the Kin to turn it. All set?
##     Press Pulse." with no key (phone audit G1), spoken with the keys and
##     every gesture; the hold ring (GameBoard.hold_ring_progress(),
##     the board's _process driven by hand) is hidden for the first
##     HOLD_RING_DELAY, fills linearly under reduced motion, is gone on
##     release, after the hold removes the operator, when the finger drifts
##     past TAP_SLOP, on an empty cell and outside planning
##   - a portrait phone (spec 15.25, _test_portrait_touch()): level 62 at
##     390x664, where a cell is about 31 px. No HUD button shows a keycap;
##     the touch status line is on screen with none of its lines hidden;
##     the hold ring (GameBoard.hold_ring_rect()) stays inside its cell;
##     a move of DRAG_THRESHOLD (20 px) is no drag, a move past it drags
##     and a drop on an empty cell moves the operator; a hold of
##     LONG_PRESS_SECONDS (0.5 s) removes it, as in landscape
##   - a key press (a real InputEventKey through the root viewport) shows
##     the hints again, without reopening the screen, on: the HUD (caps,
##     keyed tooltips, tray numbers, the rewind key in its tooltip), the title, settings (the
##     Controls tab is back and selectable), an open tutorial (the keyed
##     caption), the result screen and the splash; and a key that a screen
##     consumes in its own _input() (Right in the tutorial, Ctrl+Tab in
##     settings and on the result screen) counts too (Main's KeyHintsFeed)
## Any engine or script error logged on the way fails the run.
##
## The player's files are not touched: SaveManager and SettingsManager point
## at scratch files. KeyHints.touch_override is put back to -1.
##
## Exit code = number of failed checks (99 = the run hung).

const KeyHints := preload("res://src/ui/key_hints.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_touch_hints_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_touch_hints_settings.cfg"
const WATCHDOG_SEC: float = 120.0
## The HUD pass's level that also runs the hint overlay check and
## _test_touch_help(): Turn's teaching level (HudReveal reveals Rotate
## there, not Remove). One constant for the call and the branch, so the two
## cannot drift apart again (the branch read `n == 4` while the pass ran on
## 5 from e39dc19 to Task 6.1, and never ran).
const TOUCH_HELP_LEVEL: int = 14
const ESSENTIAL: Array[String] = [
	"LevelLabel", "ScoreDisplay", "WaveIndicator", "ObserversReadout", "Status",
	"OperatorTray", "HintButton", "TutorialButton", "PulseButton",
	"RewindButton", "RewindFirstButton",
]
## ESSENTIAL nodes the level's HudReveal decides (simpler start): the rest
## are always shown.
const REVEAL_OF: Dictionary = {
	"ScoreDisplay": &"ScoreDisplay", "ObserversReadout": &"ObserversReadout",
	"RewindButton": &"RewindControl", "RewindFirstButton": &"RewindControl",
}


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
	# No pass here is about a first visit (spec 15.40: a tutorial opens on a
	# level's first visit): boards open with no tutorial over them.
	_saves.call("mark_all_tutorials_seen")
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
		await _test_cue(where)
		await _test_hud(TOUCH_HELP_LEVEL, where)
		await _test_hud(62, where)
		await _test_title(where)
		await _test_settings(where)
		await _test_result(where)
	await _test_portrait_touch()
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


## Buttons of `node` that were given a keycap (Keycap.set_button_key), and
## the HUD's icon buttons with a key (HudIcons; ICON BUTTONS in hud.gd: their
## key is only in the tooltip and the accessible description, never a cap).
func _keyed_buttons(node: Node) -> Array[Button]:
	var found: Array[Button] = []
	for child: Node in node.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if not button.is_visible_in_tree():
			continue
		if button.has_meta(Keycap.META_KEYCAP) or (button.has_meta(HudIcons.META) and button.accessibility_description.contains("Shortcut")):
			found.append(button)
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
	_section("level 15 tutorial %s" % where)
	# Spec 15.30, 15.40: a level opens its tutorial by itself on the first
	# visit only; here it is seen, and the Tutorial pill / key opens it.
	# Level 15's second step has a caption_touch.
	_saves.call("reset_tutorials")
	_saves.call("mark_all_tutorials_seen")
	var board: Control = await _start_level(15)
	if board != null:
		board.call("request_tutorial")
	if not _check(board != null and bool(board.call("is_tutorial_open")), "%s: level 15's tutorial opens on request" % where):
		return
	var tutorial: Control = board.call("get_tutorial")
	# The steps shown at the run's Standard timer (a step's "timer" mode,
	# first world fix round 1 of Task 6.3).
	var steps: Array = (board.get("level") as LevelData).tutorial.steps_for(false)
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
	_check_capless(tutorial, ["BackButton", "SkipButton", "ReplayButton", "NextButton"], "%s tutorial" % where)


## Spec 15.30: level 35's cue on a touch phone is written without the key
## and points to the Tutorial button; its spoken form keeps the key. When
## the whole written line would be cut with "..." the help sentence writes
## the cue alone (Hud._fit_help_text()) and the Tutorial pill on screen is
## the pointer; the tooltip keeps the whole key-free line.
func _test_cue(where: String) -> void:
	_section("level 35 cue %s" % where)
	var board: Control = await _start_level(35)
	if not _check(board != null and bool(board.call("is_cue_shown")), "%s: level 35 shows its cue" % where):
		return
	var hud: Control = board.get_node("HUD")
	var status: Label = hud.find_child("Status", true, false) as Label
	var key: String = KeyBindings.label(KeyBindings.TUTORIAL)
	var pointer: String = "The Tutorial button shows how it works."
	var full: String = str(board.call("cue_text", true))
	var bare: String = str(board.call("cue_bare_text"))
	_check(full.contains(pointer) and not full.contains("Press %s" % key) and status.tooltip_text == full,
		"%s: the whole written cue points to the Tutorial button with no key, kept whole in the tooltip ('%s')" % [where, status.tooltip_text])
	if status.text == bare and not bare.is_empty():
		var probe: Label = status.duplicate(0) as Label
		hud.add_child(probe)
		probe.size = status.size
		probe.text = full
		var full_lines: int = probe.get_line_count()
		probe.free()
		var pill: Button = hud.get("tutorial_button") as Button
		_check(full_lines > status.max_lines_visible and pill != null and pill.is_visible_in_tree(),
			"%s: the written cue drops its pointer only when the whole line would be cut and the Tutorial pill is on screen (%d lines of %d: '%s')" % [where, full_lines, status.max_lines_visible, status.text])
	else:
		_check(status.text == full, "%s: the written cue has no key ('%s')" % [where, status.text])
	_check(status.accessibility_name.contains("Press %s for the tutorial." % key), "%s: the spoken cue names the key ('%s')" % [where, status.accessibility_name])


func _test_hud(n: int, where: String) -> void:
	_section("level %d HUD %s" % [n, where])
	# A won level: "Follow me" plays on a first visit, and on a busy computer it
	# began by itself between two of these checks and wrote its own line.
	_saves.call("record_result", n, 100, 1)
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
	var keyed_tip: PackedStringArray = PackedStringArray()
	for button: Button in keyed:
		if button.tooltip_text.find("Shortcut") >= 0 or Keycap.make_tooltip(button, button.tooltip_text) != null:
			keyed_tip.append("%s: '%s'" % [button.name, button.tooltip_text])
	_check(keyed_tip.is_empty(), "%s level %d: no HUD tooltip names a key %s" % [where, n, str(keyed_tip)])
	# The Tutorial pill (spec 15.30): no cap and no "Shortcut:" on screen,
	# its key still said to screen readers.
	_check_capless(hud, ["TutorialButton"], "%s level %d Tutorial pill" % [where, n])
	var pill: Button = hud.find_child("TutorialButton", true, false) as Button
	_check(pill != null and pill.is_visible_in_tree() and pill.accessibility_description.contains("Shortcut: %s." % KeyBindings.keys_text(KeyBindings.TUTORIAL)),
		"%s level %d: the Tutorial pill shows and says its key to screen readers ('%s')" % [where, n, pill.accessibility_description if pill != null else ""])
	var rewind: Node = hud.get("rewind_control")
	var rewind_button: Control = hud.find_child("RewindButton", true, false) as Control
	_check(rewind != null and rewind_button != null
		and rewind_button.tooltip_text.find("Shortcut") < 0 and not rewind_button.has_meta(Keycap.META_TOOLTIP),
		"%s level %d: the rewind button's tooltip names no key ('%s')" % [where, n, rewind_button.tooltip_text if rewind_button != null else ""])
	var view: Rect2 = root.get_visible_rect()
	var outside: PackedStringArray = PackedStringArray()
	var level: LevelData = _levels.call(&"load_level", n)
	for node_name: String in ESSENTIAL:
		if REVEAL_OF.has(node_name) and not HudReveal.shown(REVEAL_OF[node_name], level):
			continue
		var node: Control = hud.find_child(node_name, true, false) as Control
		if node == null or not node.is_visible_in_tree():
			outside.append("%s missing" % node_name)
		elif not view.grow(0.5).encloses(node.get_global_rect()):
			outside.append("%s at %s" % [node_name, str(node.get_global_rect())])
	_check(outside.is_empty(), "%s level %d: every essential HUD control is on screen %s" % [where, n, str(outside)])
	# The info block's own scroll is gone (spec 15.34): the header's lines
	# stand in their plan rects, which test_hud_layout_smoke's touch pass
	# checks (_test_touch()).
	var tray: Control = hud.find_child("OperatorTray", true, false) as Control
	_check(_tray_drawn_keys(tray).is_empty(), "%s level %d: the tray draws no key numbers %s" % [where, n, str(_tray_drawn_keys(tray))])
	_check(_tray_keyed_tips(tray).is_empty(), "%s level %d: the tray tooltips name no key %s" % [where, n, str(_tray_keyed_tips(tray))])
	# An armed operator: the status says "Tap an empty cell to place Kin
	# [+].", spoken "Kin armed, facing right. ..." (phone audit G2: "armed" and
	# the facing are for screen readers), with no key in either (every
	# placement faces right, THE TAP CYCLE: no key turns an armed type). A level with one stocked type
	# starts with it armed (simpler start, GameBoard._arm_silently());
	# arm_operator() toggles, so that is cleared first, as silently as it came.
	if int(board.call("get_armed_operator")) >= 0:
		board.set("_armed", -1)
		board.call("_refresh_selection")
	board.call("arm_operator", GameTypes.OpType.ADDER)
	await _frames(2)
	var status: Label = hud.find_child("Status", true, false) as Label
	var rotate: String = "(%s " % KeyBindings.label(&"rotate_operator")
	_check(status != null and status.text == "Tap an empty cell to place \u2066Kin\u00a0[+]\u2069.",
		"%s level %d: the status names no key and says what to tap ('%s')" % [where, n, status.text if status != null else ""])
	var armed_line: String = I18n.t("%s armed, facing %s. Tap an empty cell to place it.") % [GameTypes.op_name(GameTypes.OpType.ADDER), GameTypes.dir_word(GameTypes.DIR_RIGHT)]
	_check(status != null and status.accessibility_name == armed_line and status.accessibility_name.find(rotate) < 0,
		"%s level %d: the armed line is spoken, faces right and names no turning key ('%s')" % [where, n, status.accessibility_name if status != null else ""])
	board.call("arm_operator", GameTypes.OpType.ADDER)
	await _frames(2)
	if _tray_types(level) == 1:
		# The only type stays in hand (audit design 2026-12-22, A2).
		_check(int(board.call("get_armed_operator")) == GameTypes.OpType.ADDER and status != null and status.accessibility_name == armed_line,
			"%s level %d: picked again, the only type stays in hand ('%s')" % [where, n, status.accessibility_name if status != null else ""])
	else:
		_check(status != null and status.accessibility_name != status.text and status.accessibility_name.find(KeyBindings.label(KeyBindings.SELECT_OPS[0])) >= 0,
			"%s level %d: the plan status is written without keys and spoken with them ('%s' / '%s')" % [where, n, status.text if status != null else "", status.accessibility_name if status != null else ""])
	if n == TOUCH_HELP_LEVEL:
		# The hint speaks on the status line (spec 15.17): finger words, no key.
		var keys: PackedStringArray = PackedStringArray(["(", "Press ", "Enter"])
		while int(board.call("show_hint")) != 0:
			await _frames(1)
			var named: bool = false
			for key: String in keys:
				named = named or status.text.contains(key)
			_check(not status.text.is_empty() and not named, "%s level %d: a hint names no key ('%s')" % [where, n, status.text])
		board.call("close_dialog")
		await _frames(2)
		await _test_touch_help(board, hud, where)


## How many operator types `level` has in stock.
static func _tray_types(level: LevelData) -> int:
	var types: int = 0
	for op_type: int in level.operators_available:
		types += 1 if int(level.operators_available[op_type]) > 0 else 0
	return types


## The touch status line and the hold ring on level 14 (see the header;
## level 1 is guided, where a placed Kin gives the ready line instead).
func _test_touch_help(board: Control, hud: Control, where: String) -> void:
	_section("touch help %s" % where)
	board.set_process(false)
	var session: RefCounted = board.get("session")
	var grid_size: Vector2i = board.get("_grid_size")
	var cell: Vector2i = Vector2i(-1, -1)
	var empty: Vector2i = Vector2i(-1, -1)
	for y: int in grid_size.y:
		for x: int in grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			if session.call("get_operator", pos) != null:
				continue
			if cell.x < 0 and bool(board.call("place_operator_at", pos, GameTypes.OpType.ADDER)):
				cell = pos
			elif cell.x >= 0 and empty.x < 0 and session.call("get_operator", pos) == null:
				empty = pos
	if not _check(cell.x >= 0 and empty.x >= 0, "%s: a piece is placed (%s), an empty cell left (%s)" % [where, cell, empty]):
		board.set_process(true)
		return
	var center: Vector2 = (board.call("_cell_rect", cell) as Rect2).get_center()
	var status: Label = hud.find_child("Status", true, false) as Label
	var hold: float = board.get("LONG_PRESS_SECONDS")
	var delay: float = board.get("HOLD_RING_DELAY")
	var slop: float = board.get("TAP_SLOP")

	# Placing makes it the current piece (the placement message shows first;
	# the plan status follows): the touch line, no key; spoken with the keys.
	_check(board.get("_selected") == cell, "%s: placing makes the operator the current piece" % where)
	# A FINGER'S CELL (audit 2026-12-22): no HUD button lies on a cell.
	await _frames(2)
	var on_board: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.is_visible_in_tree() and button.get_global_rect().grow(-0.5).intersects((board.call("get_cell_rect", cell) as Rect2).merge(board.call("get_cell_rect", empty) as Rect2)):
			on_board.append(String(button.name))
	_check(on_board.is_empty(), "%s: no button lies on the board's cells %s" % [where, on_board])
	board.call("_set_plan_status")
	await _frames(2)
	var display: String = (session.call("get_operator", cell) as RefCounted).call("get_display_name")
	var want: String = "Tap the Kin to turn it. Like this, the Observer ends with 2 of 3 at best."
	_check(status != null and status.text == want, "%s: the current piece's status says turn, then send ('%s', %s)" % [where, status.text if status != null else "", display])
	var remove_key: String = KeyBindings.label(&"remove_operator")
	_check(status != null and status.accessibility_name != status.text and status.accessibility_name.find(remove_key) >= 0,
		"%s: spoken with the keys ('%s')" % [where, status.accessibility_name if status != null else ""])

	# A quick tap shows no ring; a hold shows it after the delay and fills.
	board.call("_pointer_press", center)
	board.call("_process", delay * 0.5)
	_check(float(board.call("hold_ring_progress")) < 0.0, "%s: no ring for the first %.2f s" % [where, delay])
	board.call("_process", delay)
	var p: float = board.call("hold_ring_progress")
	var linear: float = delay * 1.5 / hold
	_check(p > 0.0 and absf(p - linear) < 0.01, "%s: the ring shows and fills linearly under reduced motion (%.3f, want %.3f)" % [where, p, linear])
	board.call("_pointer_release", center, false)
	_check(float(board.call("hold_ring_progress")) < 0.0, "%s: the ring is gone on release" % where)
	_check(session.call("get_operator", cell) != null, "%s: a short hold removes nothing" % where)

	# A finger that drifts past TAP_SLOP (within its cell, short of a drag)
	# hides a ring already drawn: the Overlay draws once more without it.
	board.call("_pointer_press", center)
	board.call("_process", delay * 2.0)
	await _frames(2)
	_check(bool(board.get("_ring_drawn")), "%s: the Overlay draws the ring" % where)
	board.call("_pointer_move", center + Vector2(slop + 3.0, 0.0))
	board.call("_process", 0.01)
	_check(float(board.call("hold_ring_progress")) < 0.0, "%s: no ring when the finger drifts" % where)
	await _frames(2)
	_check(not bool(board.get("_ring_drawn")), "%s: and the Overlay no longer draws it" % where)
	board.call("_cancel_pointer")

	# No ring on an empty cell.
	var empty_center: Vector2 = (board.call("_cell_rect", empty) as Rect2).get_center()
	board.call("_pointer_press", empty_center)
	board.call("_process", delay * 2.0)
	_check(float(board.call("hold_ring_progress")) < 0.0, "%s: no ring on an empty cell" % where)
	board.call("_cancel_pointer")

	# The full hold removes the operator and the ring goes with it.
	board.call("_pointer_press", center)
	board.call("_process", delay * 2.0)
	board.call("_process", hold)
	_check(session.call("get_operator", cell) == null, "%s: holding %.1f s removes the operator" % [where, hold])
	_check(float(board.call("hold_ring_progress")) < 0.0, "%s: and the ring is gone" % where)
	board.call("_pointer_release", center, false)
	board.set_process(true)
	await _frames(2)


## The touch help on a portrait phone (see the header): level 62 at 390x664.
func _test_portrait_touch() -> void:
	_section("portrait touch 390x664")
	root.size = Vector2i(390, 664)
	await _frames(4)
	var board: Control = await _start_level(62)
	if not _check(board != null and UiStyle.portrait_form(), "portrait: level 62 opens in the portrait form (%s)" % UiStyle.portrait_form()):
		await _restore_landscape()
		return
	board.call("close_dialog")
	await _frames(4)
	var hud: Control = board.get_node_or_null("HUD") as Control
	if hud == null:
		hud = board.find_child("HUD", true, false) as Control
	var cell_px: float = board.get("_cell_size")
	_check(cell_px >= float(UiStyle.PORTRAIT_MIN_CELL) and cell_px <= 40.0, "portrait: a cell is %.1f px (about 31)" % cell_px)
	var with_icon: PackedStringArray = PackedStringArray()
	for button: Button in _keyed_buttons(hud):
		if button.icon != null:
			with_icon.append(button.name)
	_check(with_icon.is_empty(), "portrait: no HUD button shows a keycap %s" % str(with_icon))
	_check(_tray_drawn_keys(hud.find_child("OperatorTray", true, false) as Control).is_empty(), "portrait: the tray draws no key numbers")

	board.set_process(false)
	var session: RefCounted = board.get("session")
	var grid_size: Vector2i = board.get("_grid_size")
	var cell: Vector2i = Vector2i(-1, -1)
	var target: Vector2i = Vector2i(-1, -1)
	for y: int in grid_size.y:
		for x: int in grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			if session.call("get_operator", pos) != null:
				continue
			if cell.x < 0:
				if bool(board.call("place_operator_at", pos, GameTypes.OpType.ADDER)):
					cell = pos
			elif target.x < 0 and absi(pos.x - cell.x) + absi(pos.y - cell.y) >= 2:
				target = pos
	if not _check(cell.x >= 0 and target.x >= 0, "portrait: a piece is placed (%s), a cell to move it to (%s)" % [cell, target]):
		board.set_process(true)
		await _restore_landscape()
		return
	var status: Label = hud.find_child("Status", true, false) as Label
	board.call("_set_plan_status")
	await _frames(3)
	# Level 62 upright: Pulse shows no word there, or it does (the plan says
	# which); the line names what is on screen.
	var pulse_word: bool = hud.call("pulse_word_shown")
	var want: String = "Tap the Kin to turn it. Chaos ends at 80%: too much."
	if not pulse_word and (session.get("grid").get("collectors") as Array).size() == 1:
		want = "Tap the Kin to turn it. All\u00a0set? Tap the Observer."
	var view: Rect2 = root.get_visible_rect()
	var hidden_lines: int = status.get_line_count() - status.get_visible_line_count() if status != null else -1
	# Where the layout plan gives the help one line (help_one_line, spec
	# 15.34; listed for 390x664 in test_hud_layout_smoke's LAYOUT_FALLBACKS
	# until the header shrinks, Tasks 10 and 16), the line is cut with "..."
	# and its tooltip and accessible name carry it whole; otherwise it shows
	# whole.
	var one_line: bool = ((hud.call("layout_plan") as Dictionary).get(&"steps", []) as Array).has(&"help_one_line")
	var page: ScrollContainer = board.find_child("PageScroll", true, false) as ScrollContainer
	var shown_area: Rect2 = page.get_global_rect() if page != null else view
	var cut_ok: bool = status != null and (hidden_lines == 0 if not one_line
		else (status.max_lines_visible == 1 and status.tooltip_text == want and status.accessibility_name.find("After up, a tap takes it away.") >= 0))
	_check(status != null and str(hud.call("status_text")) == want and status.is_visible_in_tree()
		and (view.grow(0.5).encloses(status.get_global_rect()) or page != null) and cut_ok,
		"portrait: the touch status line is on screen, whole or cut with its whole text in the tooltip ('%s', %s, %d lines hidden, one line %s, page %s, tip %s, name %s)"
		% [status.text if status != null else "", str(status.get_global_rect()) if status != null else "", hidden_lines, str(one_line), str(shown_area), status.tooltip_text if status != null else "", status.accessibility_name if status != null else ""])

	var hold: float = board.get("LONG_PRESS_SECONDS")
	var delay: float = board.get("HOLD_RING_DELAY")
	var threshold: float = board.get("DRAG_THRESHOLD")
	var cell_rect: Rect2 = board.call("_cell_rect", cell)
	var center: Vector2 = cell_rect.get_center()

	# The ring fits its cell.
	board.call("_pointer_press", center)
	board.call("_process", delay * 2.0)
	var ring: Rect2 = board.call("hold_ring_rect")
	_check(ring.has_area() and cell_rect.grow(0.01).encloses(ring), "portrait: the hold ring %s stays inside its cell %s" % [str(ring), str(cell_rect)])
	board.call("_cancel_pointer")

	# A move of exactly DRAG_THRESHOLD is no drag; past it, it drags.
	var away: Vector2 = ((board.call("_cell_rect", target) as Rect2).get_center() - center).normalized()
	board.call("_pointer_press", center)
	board.call("_pointer_move", center + away * threshold)
	_check(not bool(board.get("_dragging")), "portrait: a move of %.0f px is no drag" % threshold)
	board.call("_pointer_move", center + away * (threshold + 2.0))
	_check(bool(board.get("_dragging")), "portrait: a move past %.0f px drags" % threshold)
	var drop: Vector2 = (board.call("_cell_rect", target) as Rect2).get_center()
	board.call("_pointer_move", drop)
	board.call("_pointer_release", drop, false)
	await _frames(2)
	_check(session.call("get_operator", cell) == null and session.call("get_operator", target) != null,
		"portrait: the drop moves the operator from %s to %s" % [cell, target])

	# The full hold removes it.
	var target_center: Vector2 = drop
	board.call("_pointer_press", target_center)
	board.call("_process", delay * 2.0)
	board.call("_process", hold)
	_check(session.call("get_operator", target) == null, "portrait: holding %.1f s removes the operator" % hold)
	board.call("_pointer_release", target_center, false)
	board.set_process(true)
	await _frames(2)
	await _restore_landscape()


func _restore_landscape() -> void:
	root.size = Vector2i(1280, 720)
	await _frames(4)
	_check(not UiStyle.portrait_form(), "portrait: back in the landscape form at 1280x720")


func _test_title(where: String) -> void:
	_section("title %s" % where)
	await _navigate(&"title")
	var caps: Control = _find("KeyHintCaps") as Control
	_check(caps != null and not caps.is_visible_in_tree(), "%s: the title has no key hint line" % where)
	var title: Control = _screen()
	_check(str(title.call(&"entry_announcement")).ends_with(str(title.call(&"key_hint_text"))),
		"%s: the title says its key hint in its entry announcement instead" % where)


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
	var progress: Button = _find("ProgressTab") as Button
	_check(progress != null and progress.accessibility_name.find("tab 5 of 5") >= 0,
		"%s: the tabs count the shown tabs ('%s')" % [where, progress.accessibility_name if progress != null else ""])
	var keyed_tab_tips: PackedStringArray = PackedStringArray()
	for button: Node in _find("DisplayTab").get_parent().get_children():
		if button is Button and (button as Button).visible and (button as Button).tooltip_text.find("Tab") >= 0:
			keyed_tab_tips.append((button as Button).tooltip_text)
	_check(keyed_tab_tips.is_empty(), "%s: the tab tooltips name no key %s" % [where, str(keyed_tab_tips)])


## The result screen of a failed level 1 (nothing placed).
func _show_result() -> void:
	var session: GameSession = GameSession.create(_levels.call(&"load_level", 1))
	while not session.is_finished:
		session.resolve_pulse()
	var summary: Dictionary = session.get_summary()
	await _navigate(&"level_complete", {
		"level_number": 1, "outcome": summary.get("outcome", &"incomplete"), "score": summary.get("score", 0),
		"stars": summary.get("stars", 0), "best_score": summary.get("score", 0), "summary": summary,
		"analysis": AttemptAnalysis.analyse_session(session),
	})


func _test_result(where: String) -> void:
	_section("result %s" % where)
	await _show_result()
	var screen: Control = _screen()
	_check(screen != null and is_zero_approx(float(screen.call(&"key_hints_alpha"))), "%s: the result screen opens with no key hints" % where)
	var hint: Control = _find("TabHint") as Control
	_check(hint == null or not hint.visible, "%s: the result screen shows no Ctrl+Tab hint" % where)


## Hides the hints again, as on a touch phone where no key was pressed.
func _hide_again() -> void:
	(KeyHints.shared() as KeyHints).reset()
	await _frames(2)


## A real key press and release through the root viewport (every _input()).
func _press(keycode: Key, ctrl: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		root.push_input(event)
	await _frames(3)


## Checks that none of the named buttons under `node` shows a keycap or a
## keyed tooltip.
func _check_capless(node: Node, names: Array, what: String) -> void:
	var wrong: PackedStringArray = PackedStringArray()
	for node_name: String in names:
		var button: Button = node.find_child(node_name, true, false) as Button if node != null else null
		if button == null:
			wrong.append("%s missing" % node_name)
		elif button.icon != null:
			wrong.append("%s has a cap" % node_name)
		elif button.tooltip_text.find("Shortcut") >= 0 or Keycap.make_tooltip(button, button.tooltip_text) != null:
			wrong.append("%s tooltip '%s'" % [node_name, button.tooltip_text])
	_check(wrong.is_empty(), "%s: no cap and no keyed tooltip on %s %s" % [what, str(names), str(wrong)])


## The ops whose tray button's last draw put a key on it (the tiles the
## level shows; a hidden tile draws nothing).
func _tray_drawn_keys(tray: Control) -> PackedStringArray:
	var drawn: PackedStringArray = PackedStringArray()
	for op: int in GameTypes.OP_TYPE_COUNT:
		if not bool(tray.call(&"tile_shown", op)):
			continue
		if not bool(tray.call(&"was_drawn", op)):
			drawn.append("%d never drawn" % op)
		elif str(tray.call(&"last_drawn_key", op)) != "":
			drawn.append(str(op))
	return drawn


## The tray tooltips that name a key: the "(1)" of the keyed template, a
## "Shortcut:", or a keycap tooltip.
func _tray_keyed_tips(tray: Control) -> PackedStringArray:
	var keyed: PackedStringArray = PackedStringArray()
	var buttons: Array[Node] = tray.find_children("*", "Button", true, false)
	for op: int in buttons.size():
		var button: Control = buttons[op] as Control
		var tip: String = button.tooltip_text
		var key: String = OperatorTray.shortcut_key(op)
		if tip.find("Shortcut") >= 0 or (not key.is_empty() and tip.find("(%s)" % key) >= 0) or button.has_meta(Keycap.META_TOOLTIP):
			keyed.append(tip)
	return keyed


func _test_key_press() -> void:
	root.size = Vector2i(1280, 720)
	await _frames(2)
	_section("the key feed")
	var feed: Node = _main.call(&"key_feed")
	_check(feed != null and feed.get_index() == root.get_child_count() - 1, "Main keeps KeyHintsFeed as the root's last child")

	_section("a key press on the HUD")
	await _hide_again()
	var board: Control = await _start_level(14)
	board.call("close_dialog")
	await _frames(2)
	var hud: Control = board.get_node_or_null("HUD") as Control
	var tray: Control = hud.find_child("OperatorTray", true, false) as Control
	var line_before: RichTextLabel = hud.get("key_line") as RichTextLabel
	_check(line_before != null and not line_before.visible, "the key line is hidden on a touch phone")
	await _press(KEY_SHIFT)
	_check(KeyHints.shown(), "a real key press shows the key hints")
	_check(line_before != null and line_before.visible and Keycap.plain_text(str(hud.call("key_line_text"))).contains("R turn"),
		"the key line comes back after a key press (%s)" % str(hud.call("key_line_text")))
	var keyed: Array[Button] = _keyed_buttons(hud)
	var bare: PackedStringArray = PackedStringArray()
	var plain_tips: PackedStringArray = PackedStringArray()
	for button: Button in keyed:
		# Icon buttons never draw a cap (ICON BUTTONS in hud.gd).
		if button.icon == null and not button.has_meta(HudIcons.META):
			bare.append(button.name)
		if Keycap.make_tooltip(button, button.tooltip_text) == null:
			plain_tips.append(button.name)
	_check(keyed.size() >= 3 and bare.is_empty(), "the HUD buttons have their caps or keyed tooltips back (%d) %s" % [keyed.size(), str(bare)])
	_check(plain_tips.is_empty(), "the HUD tooltips draw their keys again %s" % str(plain_tips))
	var pill_back: Button = hud.find_child("TutorialButton", true, false) as Button
	_check(pill_back != null and pill_back.icon == null and Keycap.make_tooltip(pill_back, pill_back.tooltip_text) != null,
		"the Tutorial pill's tooltip names its key again")
	var redrawn: bool = true
	for op: int in GameTypes.OP_TYPE_COUNT:
		if not bool(tray.call(&"tile_shown", op)):
			continue
		redrawn = redrawn and str(tray.call(&"last_drawn_key", op)) == OperatorTray.shortcut_key(op)
	_check(redrawn, "the tray redraws its key numbers")
	var rewind_back: Button = hud.find_child("RewindButton", true, false) as Button
	_check(rewind_back != null and Keycap.make_tooltip(rewind_back, rewind_back.tooltip_text) != null, "the rewind button's tooltip names its key again")

	_section("a key press on the title")
	await _hide_again()
	await _navigate(&"title")
	var caps: Control = _find("KeyHintCaps") as Control
	await _press(KEY_SHIFT)
	_check(caps != null and is_instance_valid(caps) and caps.is_visible_in_tree(), "the title's key hint line comes back")

	_section("a key press in settings (Ctrl+Tab, consumed by the screen)")
	await _hide_again()
	await _navigate(&"settings")
	var screen: Control = _screen()
	screen.call(&"select_tab", 0)
	await _frames(2)
	await _press(KEY_TAB, true)
	_check(KeyHints.shown(), "Ctrl+Tab that settings consumes still shows the key hints")
	var controls: Button = _find("ControlsTab") as Button
	_check(controls != null and controls.visible, "the Controls tab comes back")
	_check(bool(screen.call(&"select_tab", 4)), "the Controls tab can be selected again")
	var progress: Button = _find("ProgressTab") as Button
	_check(progress != null and progress.accessibility_name.find("tab 6 of 6") >= 0, "the tabs count six again ('%s')" % progress.accessibility_name)
	_check(progress != null and progress.tooltip_text.find("Tab") >= 0, "the tab tooltips name their keys again")
	var key_caps: Control = _find("KeyHintCaps") as Control
	_check(key_caps != null and key_caps.is_visible_in_tree(), "the settings key hint line comes back")

	for consumed: bool in [false, true]:
		var how: String = "Right, consumed by the tutorial" if consumed else "Shift"
		_section("a key press in the open tutorial (%s)" % how)
		await _hide_again()
		_saves.call("reset_tutorials")
		_saves.call("mark_all_tutorials_seen")
		var tutorial_board: Control = await _start_level(14)
		if tutorial_board != null:
			tutorial_board.call("request_tutorial")
		if not _check(tutorial_board != null and bool(tutorial_board.call("is_tutorial_open")), "level 14's tutorial opens on request"):
			continue
		var tutorial: Control = tutorial_board.call("get_tutorial")
		var before: int = int((tutorial.call("state") as Dictionary).get("step", 0))
		await _press(KEY_RIGHT if consumed else KEY_SHIFT)
		var info: Dictionary = tutorial.call("state")
		_check(KeyHints.shown(), "%s shows the key hints" % how)
		_check(int(info.get("step", 0)) == (before + 1 if consumed else before), "%s: the tutorial is on the expected step" % how)
		var step: TutorialData.Step = tutorial.call("current_step")
		var want: PackedStringArray = PackedStringArray()
		for word: TutorialData.Word in step.shown_words(false):
			want.append(word.plain())
		_check(str(info.get("shown_caption", "")) == " ".join(want), "%s: the tutorial draws its keyed caption ('%s')" % [how, info.get("shown_caption", "")])
		var next_button: Button = tutorial.find_child("NextButton", true, false) as Button
		_check(next_button != null and next_button.icon != null, "%s: the tutorial buttons have their caps back" % how)

	_section("a key press on the result screen (Ctrl+Tab, consumed by the screen)")
	await _hide_again()
	await _show_result()
	var result: Control = _screen()
	_check(is_zero_approx(float(result.call(&"key_hints_alpha"))), "the result screen opens with no key hints")
	await _press(KEY_TAB, true)
	_check(KeyHints.shown(), "Ctrl+Tab that the result screen consumes still shows the key hints")
	_check(is_equal_approx(float(result.call(&"key_hints_alpha")), 1.0), "the result screen's key hints come back (alpha %.2f)" % float(result.call(&"key_hints_alpha")))
	var tab_hint: Control = _find("TabHint") as Control
	_check(tab_hint == null or tab_hint.visible, "the result screen's Ctrl+Tab hint comes back")

	_section("a key press on the splash")
	await _hide_again()
	_main.call(&"show_screen", &"splash", {})
	await _frames(4)
	var splash_button: Button = _find("ContinueButton") as Button
	_check(splash_button != null and splash_button.icon == null and splash_button.has_meta(Keycap.META_KEYCAP), "the splash's Continue button shows no cap")
	await _press(KEY_SHIFT)
	_check(splash_button != null and splash_button.icon != null, "the splash's Continue button gets its cap back")
	await _navigate(&"title")
