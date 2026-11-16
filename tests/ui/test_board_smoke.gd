extends SceneTree
## Headless smoke test of the game screen (src/main/game_board.tscn).
##
##   godot --headless --path . --script res://tests/ui/test_board_smoke.gd
##
## Part 1, for every level file that exists: instantiate the board, add it to
## the root, wait a few frames, then per turn apply the stored solution with
## play_solution_step(), start the pulse and skip the replay. The session must
## advance every turn and end in a win; level_finished and the navigation to
## &"level_complete" must fire.
## Part 2, on the first level that exists: an animated replay, reduced motion,
## mouse / touch / keyboard input pushed through the viewport, rejected
## placements, the debug API, resume after Settings, a level that does not
## exist, and forced overload / stasis.
## Part 3: the board inside Main (navigation, Escape).
##
## Nothing here depends on the layout of a particular level: cells are picked
## from the session (free cells, the first source, the first collector).
##
## A check also fails when the engine logs an error (script errors included).
## Exit code = number of failed checks (max 100). Progress is written to a
## scratch save file, never to the player's user://save.cfg, and settings are
## changed in memory only.

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const LevelData := preload("res://src/levels/level_data.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_board_smoke_save.cfg"
const NO_CELL: Vector2i = Vector2i(-1, -1)
const TYPE_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		# Noise from the editor-bridge addons' autoloads, not from the game.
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

var _events: Node = null
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
## The level the detailed tests run on (the first one that exists).
var _detail: int = 0

var _cascade_events: int = 0
var _turns_finished: int = 0
var _levels_finished: int = 0
var _pulses: int = 0
var _rejected: int = 0
var _placed: int = 0
var _rotated: int = 0
var _removed: int = 0
var _announcements: int = 0
var _navigations: Array[Dictionary] = []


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


## Fails once for every batch of new engine errors.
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


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	print("")
	print("=== game board smoke test ===")
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_events != null and _saves != null and _levels != null and _settings != null, "autoloads are in the tree")
	if _events == null or _saves == null or _levels == null or _settings == null:
		_finish()
		return

	# Never touch the player's progress.
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")

	_events.connect("cascade_event", func(_event: Dictionary) -> void: _cascade_events += 1)
	_events.connect("turn_finished", func(_result: RefCounted) -> void: _turns_finished += 1)
	_events.connect("level_finished", func(_summary: Dictionary) -> void: _levels_finished += 1)
	_events.connect("pulse_started", func(_turn: int) -> void: _pulses += 1)
	_events.connect("placement_rejected", func(_pos: Vector2i) -> void: _rejected += 1)
	_events.connect("operator_placed", func(_type: int, _pos: Vector2i) -> void: _placed += 1)
	_events.connect("operator_rotated", func(_pos: Vector2i) -> void: _rotated += 1)
	_events.connect("operator_removed", func(_pos: Vector2i) -> void: _removed += 1)
	_events.connect("announce", func(_text: String) -> void: _announcements += 1)
	_events.connect("navigate", func(screen: StringName, params: Dictionary) -> void:
		_navigations.append({"screen": screen, "params": params}))

	var played: int = 0
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if _levels.call("has_level", n):
			if _detail == 0:
				_detail = n
			await _play_level(n)
			played += 1
	_check(played >= 1, "at least one level file exists (%d played)" % played)

	if _detail > 0:
		await _test_animated_replay()
		await _test_reduced_motion()
		await _test_pointer_input()
		await _test_keyboard_input()
		await _test_debug_api()
		await _test_resume()
	await _test_missing_level()
	await _test_failed_outcomes()
	if _detail > 0:
		await _test_inside_main()
	_check(_announcements > 0, "screen-reader announcements were requested (%d)" % _announcements)
	_finish()


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
	var absolute: String = ProjectSettings.globalize_path(SCRATCH_SAVE)
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(absolute)
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

func _make_board(params: Dictionary) -> Control:
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	if packed == null:
		return null
	var board: Control = packed.instantiate() as Control
	if board.has_method("setup"):
		board.call("setup", params)
	root.add_child(board)
	return board


func _free_board(board: Control) -> void:
	if board != null and is_instance_valid(board):
		board.queue_free()
	await _frames(2)


func _session_of(board: Control) -> GameSession:
	var value: Variant = board.get("session")
	return value as GameSession


## The first operator type with stock on this level (-1 when there is none).
func _stocked_type(session: GameSession) -> int:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.stock_remaining(op_type) > 0:
			return op_type
	return -1


## The first operator type this level does not provide (-1 when it has all).
func _missing_type(session: GameSession) -> int:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.grid.stock_total(op_type) <= 0:
			return op_type
	return -1


## Up to `count` cells an operator can be placed on, in row-major order.
func _free_cells(session: GameSession, count: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var pos: Vector2i = Vector2i(x, y)
			if session.grid.is_free(pos):
				cells.append(pos)
				if cells.size() >= count:
					return cells
	return cells


func _grid_cell(board: Control, pos: Vector2i) -> Control:
	var session: GameSession = _session_of(board)
	return board.get_node("GridContainer").get_child(pos.y * session.grid.size.x + pos.x) as Control


func _layout_of(session: GameSession) -> Array:
	var layout: Array = []
	for op: OperatorBase in session.operators_placed():
		layout.append([op.type, op.pos, op.dir])
	return layout


func _wait_for_replay(board: Control, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while board.call("is_replaying") and Time.get_ticks_msec() < deadline:
		await process_frame
	return not board.call("is_replaying")


func _navigations_to(screen: StringName) -> int:
	var count: int = 0
	for entry: Dictionary in _navigations:
		var entry_screen: StringName = entry["screen"]
		if entry_screen == screen:
			count += 1
	return count


func _cell_center(board: Control, pos: Vector2i) -> Vector2:
	var rect: Rect2 = board.call("get_cell_rect", pos)
	return rect.get_center()


func _mouse(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = at
	event.global_position = at
	if pressed:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	root.push_input(event, true)


func _mouse_move(at: Vector2, held: bool) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	if held:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_mouse(button, true, at)
	_mouse(button, false, at)


func _touch(pressed: bool, at: Vector2, index: int = 0) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)


## arm_operator() toggles, so only call it when the type is not armed yet.
func _arm(board: Control, op_type: int) -> void:
	if board.call("get_armed_operator") != op_type:
		board.call("arm_operator", op_type)


func _key(keycode: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)


func _set_setting(property: String, key: StringName, value: Variant) -> void:
	# Set directly (not through set_*), so nothing is saved to the settings file.
	_settings.set(property, value)
	_settings.emit_signal("setting_changed", key, value)


# ----------------------------------------------------------------------------
# Part 1: every level, solution + skipped replay
# ----------------------------------------------------------------------------

func _play_level(n: int) -> void:
	print("")
	print("--- level %d: solution with skipped replay ---" % n)
	var finished_before: int = _levels_finished
	_navigations.clear()
	var board: Control = _make_board({"level_number": n})
	_check(board != null, "level %d: board scene instantiates" % n)
	if board == null:
		return
	await _frames(3)
	var session: GameSession = _session_of(board)
	_check(session != null, "level %d: session created" % n)
	if session == null:
		await _free_board(board)
		return
	_check(_events.get("current_session") == session, "level %d: GameEvents.current_session is the board's session" % n)
	_check(_events.get("current_board") == board, "level %d: GameEvents.current_board is the board" % n)
	var grid: Node = board.get_node_or_null("GridContainer")
	_check(grid != null and grid.get_child_count() == session.grid.size.x * session.grid.size.y, "level %d: one GridCell per cell (%d x %d)" % [n, session.grid.size.x, session.grid.size.y])
	_check(board.get_node_or_null("HUD") != null and board.get_node_or_null("ParticleLayer") != null and board.get_node_or_null("OperatorLayer") != null, "level %d: HUD, ParticleLayer and OperatorLayer exist" % n)
	var has_intro: bool = not session.level.intro.strip_edges().is_empty()
	_check(board.call("is_dialog_open") == has_intro, "level %d: intro panel shown when the level has an intro" % n)
	var gauge: Control = board.get_node("HUD").get("entropy_gauge")
	_check(gauge.visible == session.entropy_enabled, "level %d: entropy gauge %s" % [n, "shown" if session.entropy_enabled else "hidden"])

	var guard: int = 0
	var advanced: bool = true
	while not session.is_finished and guard < 120:
		guard += 1
		var turn: int = session.turn_index
		if not board.call("play_solution_step"):
			_check(false, "level %d turn %d: play_solution_step() (%s)" % [n, turn, session.last_action_error])
			break
		if not board.call("start_pulse"):
			_check(false, "level %d turn %d: start_pulse()" % [n, turn])
			break
		if not board.call("is_replaying"):
			_check(false, "level %d turn %d: is_replaying() after the pulse" % [n, turn])
		board.call("skip_replay")
		if board.call("is_replaying") or session.turn_index != turn + 1:
			advanced = false
			break
		await process_frame
	_check(advanced and session.is_finished, "level %d: the session advanced every turn and finished (%d turns)" % [n, session.turn_index])
	_check(session.outcome == GameTypes.OUTCOME_WIN, "level %d: the stored solution wins (outcome '%s', score %d, %d stars)" % [n, session.outcome, session.score, session.stars])
	_check(_levels_finished == finished_before + 1, "level %d: level_finished emitted once" % n)
	_check(board.call("is_ending"), "level %d: the result banner is showing" % n)
	board.call("skip_replay")
	var went: bool = false
	for entry: Dictionary in _navigations:
		var screen: StringName = entry["screen"]
		var params: Dictionary = entry["params"]
		if screen == &"level_complete":
			went = (
				params.get("level_number") == n and params.get("outcome") == session.outcome
				and params.get("score") == session.score and params.get("stars") == session.stars
				and params.has("best_score") and params.get("summary") is Dictionary)
	_check(went, "level %d: navigates to level_complete with the full params" % n)
	if session.outcome == GameTypes.OUTCOME_WIN:
		_check(_saves.call("get_stars", n) == session.stars and _saves.call("get_best_score", n) == session.score, "level %d: the win was recorded in SaveManager" % n)
	await _frames(2)
	_check_no_errors("while playing level %d" % n)
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 2: one level in detail
# ----------------------------------------------------------------------------

func _test_animated_replay() -> void:
	print("")
	print("--- level %d: animated replay ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("set_cascade_speed", 30.0)
	_check(is_equal_approx(board.call("get_cascade_speed"), 30.0), "set_cascade_speed(30)")
	_check(board.call("play_solution_step"), "play_solution_step()")
	_check(not board.call("is_dialog_open"), "the intro panel closed")
	var free: Array[Vector2i] = _free_cells(session, 1)
	_cascade_events = 0
	var turns_before: int = _turns_finished
	var pulses_before: int = _pulses
	_check(board.call("start_pulse"), "start_pulse()")
	_check(_pulses == pulses_before + 1, "pulse_started emitted")
	_check(not board.call("start_pulse"), "a second pulse is refused while the first replays")
	if not free.is_empty():
		_check(not session.place_operator(GameTypes.OpType.ADDER, free[0], GameTypes.DIR_RIGHT), "operators are locked during the replay")
		_check(not board.call("place_operator_at", free[0], GameTypes.OpType.ADDER), "the board refuses edits during the replay")
	var particle_layer: Node = board.get_node("ParticleLayer")
	if session.last_result.emitted_count > 0:
		_check(particle_layer.call("count") > 0, "particles are on screen during the replay")
	var done: bool = await _wait_for_replay(board, 12.0)
	_check(done, "the animated replay finishes on its own")
	var result: TurnResult = session.last_result
	_check(result != null and _cascade_events == result.all_events().size(), "cascade_event emitted once per event (%d)" % _cascade_events)
	_check(_turns_finished == turns_before + 1, "turn_finished emitted")
	if not session.is_finished:
		_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 1, "back in the Plan phase of turn 2")
	_check(particle_layer.call("count") == 0, "no particle survives the turn")
	_check_no_errors("during the animated replay")
	await _free_board(board)


func _test_reduced_motion() -> void:
	print("")
	print("--- level %d: reduced motion, high contrast, font scale, colour-blind palette ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	_set_setting("reduced_motion", &"reduced_motion", true)
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("font_scale", &"font_scale", 2.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	await _frames(2)
	var hud_panel: Control = board.get_node("HUD/Panel") as Control
	_check(hud_panel.get_global_rect().end.x <= board.get_global_rect().end.x + 0.5, "the HUD panel still fits the screen at font scale 2.0")
	board.call("play_solution_step")
	var started: int = Time.get_ticks_msec()
	_check(board.call("start_pulse"), "start_pulse() with reduced motion")
	var done: bool = await _wait_for_replay(board, 8.0)
	var elapsed: float = float(Time.get_ticks_msec() - started) / 1000.0
	var steps: int = session.last_result.steps.size()
	_check(done and elapsed <= 0.1 * float(steps) + 1.0, "reduced-motion replay took %.2f s for %d steps (at most 0.1 s per step)" % [elapsed, steps])
	_check(session.turn_index == 1, "the session advanced")
	_set_setting("reduced_motion", &"reduced_motion", false)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("font_scale", &"font_scale", 1.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	await _frames(2)
	_check_no_errors("with reduced motion, high contrast, font scale 2.0 and a colour-blind palette")
	await _free_board(board)


func _test_pointer_input() -> void:
	print("")
	print("--- level %d: mouse and touch ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("close_dialog")
	await _frames(1)
	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 3)
	if op_type < 0 or free.size() < 3:
		print("  skip  level %d has no operator stock or fewer than 3 free cells" % _detail)
		await _free_board(board)
		return
	var stock: int = session.stock_remaining(op_type)
	var op_name: String = GameTypes.op_name(op_type)
	var target: Vector2i = free[0]
	var to_cell: Vector2i = free[1]
	var touch_cell: Vector2i = free[2]
	_check(board.call("cell_at_position", _cell_center(board, target)) == target, "cell_at_position() finds the cell under a point")
	_check(board.call("cell_at_position", Vector2(-50.0, -50.0)) == NO_CELL, "cell_at_position() outside the grid is (-1, -1)")

	# Tap a tray button, then a cell.
	var tray_button: Button = board.get_node("HUD").get("operator_tray").call("button_for", op_type)
	_click(tray_button.get_global_rect().get_center())
	_check(board.call("get_armed_operator") == op_type, "clicking the tray arms the %s" % op_name)
	var placed_before: int = _placed
	_click(_cell_center(board, target))
	var op: OperatorBase = session.get_operator(target)
	_check(op != null and op.type == op_type and op.dir == GameTypes.DIR_RIGHT and _placed == placed_before + 1, "clicking an empty cell places the armed operator (operator_placed)")
	_check(board.call("get_selected_cell") == target, "the new operator is selected")
	_check(board.get_node_or_null("OperatorLayer/Operator_%d_%d" % [target.x, target.y]) != null, "an OperatorView exists for it")

	# Tap the selected operator again: rotate clockwise.
	var rotated_before: int = _rotated
	_click(_cell_center(board, target))
	op = session.get_operator(target)
	_check(op != null and op.dir == GameTypes.DIR_DOWN and _rotated == rotated_before + 1, "clicking the selected operator rotates it clockwise (operator_rotated)")

	# Invalid placement: on the source cell.
	var rejected_before: int = _rejected
	var source_pos: Vector2i = session.grid.sources[0].pos
	_arm(board, op_type)
	if board.call("get_armed_operator") == op_type:
		_click(_cell_center(board, source_pos))
		_check(_rejected == rejected_before + 1 and session.get_operator(source_pos) == null, "placing on a source is rejected (placement_rejected)")

	# Drag to another cell.
	var from_px: Vector2 = _cell_center(board, target)
	var to_px: Vector2 = _cell_center(board, to_cell)
	_mouse(MOUSE_BUTTON_LEFT, true, from_px)
	_mouse_move(from_px.lerp(to_px, 0.5), true)
	_mouse_move(to_px, true)
	_mouse(MOUSE_BUTTON_LEFT, false, to_px)
	op = session.get_operator(to_cell)
	_check(op != null and session.get_operator(target) == null and op.dir == GameTypes.DIR_DOWN, "dragging moves the operator and keeps its direction")

	# Drag onto the collector: refused, snaps back.
	rejected_before = _rejected
	var collector_px: Vector2 = _cell_center(board, session.grid.collectors[0].pos)
	_mouse(MOUSE_BUTTON_LEFT, true, to_px)
	_mouse_move(to_px.lerp(collector_px, 0.5), true)
	_mouse_move(collector_px, true)
	_mouse(MOUSE_BUTTON_LEFT, false, collector_px)
	_check(session.get_operator(to_cell) != null and _rejected == rejected_before + 1, "dragging onto a collector is rejected and the operator stays")

	# Right-click removes.
	var removed_before: int = _removed
	_click(to_px, MOUSE_BUTTON_RIGHT)
	_check(session.get_operator(to_cell) == null and _removed == removed_before + 1, "right-click removes the operator (operator_removed)")
	_check(session.stock_remaining(op_type) == stock, "the operator went back to stock")

	# Touch: tap places, a second finger is ignored, long-press removes.
	_arm(board, op_type)
	var touch_px: Vector2 = _cell_center(board, touch_cell)
	_touch(true, touch_px, 1)
	_touch(false, touch_px, 1)
	_check(session.get_operator(touch_cell) == null, "a touch with index 1 is ignored")
	_touch(true, touch_px)
	_touch(false, touch_px)
	_check(session.get_operator(touch_cell) != null, "a touch tap places the armed operator")
	removed_before = _removed
	_touch(true, touch_px)
	var deadline: int = Time.get_ticks_msec() + 2000
	while session.get_operator(touch_cell) != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_touch(false, touch_px)
	_check(session.get_operator(touch_cell) == null and _removed == removed_before + 1, "a long-press removes the operator")

	# An emulated mouse click (generated from a touch) must not act twice.
	_arm(board, op_type)
	_check(board.call("get_armed_operator") == op_type, "the %s is armed for the emulated click" % op_name)
	for pressed: bool in [true, false]:
		var emulated: InputEventMouseButton = InputEventMouseButton.new()
		emulated.device = InputEvent.DEVICE_ID_EMULATION
		emulated.button_index = MOUSE_BUTTON_LEFT
		emulated.pressed = pressed
		emulated.position = touch_px
		emulated.global_position = touch_px
		root.push_input(emulated, true)
	_check(session.get_operator(touch_cell) == null, "mouse events emulated from touch are ignored on the grid")
	await _frames(2)
	_check_no_errors("during pointer input")
	await _free_board(board)


func _test_keyboard_input() -> void:
	print("")
	print("--- level %d: keyboard ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var grid: Node = board.get_node("GridContainer")
	if board.call("is_dialog_open"):
		_key(KEY_ESCAPE)
		_check(not board.call("is_dialog_open"), "Escape closes the intro panel")
	await _frames(1)
	var focus: Control = root.gui_get_focus_owner()
	_check(focus != null and focus.get_parent() == grid, "a grid cell has keyboard focus")
	var start: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else Vector2i.ZERO
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	focus = root.gui_get_focus_owner()
	var cursor: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
	var expected: Vector2i = Vector2i(mini(start.x + 1, session.grid.size.x - 1), mini(start.y + 1, session.grid.size.y - 1))
	_check(cursor == expected, "arrow keys move the cursor and stay inside the grid (%s -> %s)" % [start, cursor])
	_check(focus != null and focus.accessibility_name.contains("row %d, column %d" % [cursor.y + 1, cursor.x + 1]), "the focused cell has an accessibility name ('%s')" % (focus.accessibility_name if focus != null else ""))

	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 1)
	if op_type >= 0 and not free.is_empty():
		var stock: int = session.stock_remaining(op_type)
		var op_name: String = GameTypes.op_name(op_type)
		var cell: Vector2i = free[0]
		_grid_cell(board, cell).grab_focus()
		_key(TYPE_KEYS[op_type])
		_check(board.call("get_armed_operator") == op_type, "%d arms the %s" % [op_type + 1, op_name])
		var missing: int = _missing_type(session)
		if missing >= 0:
			_key(TYPE_KEYS[missing])
			_check(board.call("get_armed_operator") == op_type, "%d cannot arm the %s (none on this level)" % [missing + 1, GameTypes.op_name(missing)])
		_key(KEY_ENTER)
		var op: OperatorBase = session.get_operator(cell)
		_check(op != null and op.type == op_type, "Enter places the armed operator on the cursor cell")
		var cell_name: String = _grid_cell(board, cell).accessibility_name
		_check(cell_name == "%s operator, row %d, column %d" % [op_name, cell.y + 1, cell.x + 1], "the cell now reads '%s'" % cell_name)
		_key(KEY_R)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_DOWN, "R rotates it")
		_key(KEY_SPACE)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_LEFT, "Space on the selected operator rotates it again")
		_key(KEY_X)
		_check(session.get_operator(cell) == null, "X removes it")
		_arm(board, op_type)
		_key(KEY_ENTER)
		_check(session.get_operator(cell) != null, "placed again")
		_key(KEY_DELETE)
		_check(session.get_operator(cell) == null and session.stock_remaining(op_type) == stock, "Delete removes it too")

		_arm(board, op_type)
		_check(board.call("get_armed_operator") == op_type, "armed again")
		_navigations.clear()
		_key(KEY_ESCAPE)
		_check(board.call("get_armed_operator") == -1 and _navigations_to(&"level_select") == 0, "Escape disarms first")

		# Tab leaves the grid for the tray, Shift+Tab comes back to the cursor.
		_grid_cell(board, cell).grab_focus()
		_key(KEY_TAB)
		focus = root.gui_get_focus_owner()
		_check(focus is Button and focus.accessibility_name.contains(" operator, ") and focus.accessibility_name.ends_with("Press to select."), "Tab moves from the grid to the tray ('%s')" % (focus.accessibility_name if focus != null else ""))
		_key(KEY_TAB, true)
		focus = root.gui_get_focus_owner()
		_check(focus == _grid_cell(board, cell), "Shift+Tab returns to the grid cursor")
		_key(KEY_TAB, true)
		focus = root.gui_get_focus_owner()
		_check(focus != null and focus.name == "ZoneProgress" and focus.accessibility_name.begins_with("Collectors:"), "Shift+Tab from the grid reaches the collector progress ('%s')" % (focus.accessibility_name if focus != null else ""))
		_grid_cell(board, cell).grab_focus()
	else:
		print("  skip  level %d has no operator stock or no free cell" % _detail)

	_key(KEY_H)
	_check(board.call("is_dialog_open"), "H opens the hint")
	_key(KEY_ENTER)
	_check(not board.call("is_dialog_open"), "Enter closes the hint")
	await _frames(1)

	var pulses_before: int = _pulses
	_key(KEY_P)
	_check(_pulses == pulses_before + 1 and board.call("is_replaying"), "P starts the pulse")
	_key(KEY_SPACE)
	_check(not board.call("is_replaying") and session.turn_index == 1, "Space skips the replay")
	if not session.is_finished:
		_navigations.clear()
		_key(KEY_ESCAPE)
		_check(_navigations_to(&"level_select") == 1, "Escape with nothing armed goes back to the level select")
	await _frames(2)
	_check_no_errors("during keyboard input")
	await _free_board(board)


func _test_debug_api() -> void:
	print("")
	print("--- level %d: debug API ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("close_dialog")
	board.call("set_wireframe", true)
	board.call("set_show_heatmap", true)
	board.call("set_show_paths", false)
	await _frames(2)
	board.call("set_wireframe", false)
	board.call("set_show_paths", true)

	# A source that emits on the first turn.
	var source: LevelData.SourceDef = null
	for candidate: LevelData.SourceDef in session.grid.sources:
		if candidate.count_for_turn(0) > 0 and source == null:
			source = candidate
	if source != null:
		var emits: int = source.count_for_turn(0)
		var info: Dictionary = board.call("get_cell_info", source.pos)
		var source_info: Dictionary = info.get("source", {})
		_check(info.get("kind_name") == "source" and source_info.get("next_count") == emits and info.get("predicted_visits", 0) >= emits, "get_cell_info() on a source cell (emits %d)" % emits)
		_check(String(info.get("description", "")).contains("source"), "its description is the screen-reader text ('%s')" % info.get("description", ""))
	var outside: Dictionary = board.call("get_cell_info", Vector2i(99, 99))
	_check(outside.get("in_bounds") == false, "get_cell_info() outside the grid")

	# The session changed from outside: the board follows.
	var op_type: int = _stocked_type(session)
	var ahead: Vector2i = source.pos + source.dir if source != null else NO_CELL
	if op_type >= 0 and source != null and session.grid.is_free(ahead):
		var turn_dir: Vector2i = GameTypes.rotate_cw(source.dir)
		var beyond: Vector2i = ahead + turn_dir
		if not session.grid.in_bounds(beyond):
			turn_dir = GameTypes.rotate_ccw(source.dir)
			beyond = ahead + turn_dir
		_check(session.place_operator(op_type, ahead, turn_dir), "an operator placed straight on the session")
		await _frames(1)
		_check(board.get_node_or_null("OperatorLayer/Operator_%d_%d" % [ahead.x, ahead.y]) != null, "the board shows it (operators_changed)")
		var op_cell: Dictionary = board.call("get_cell_info", ahead)
		var op_info: Dictionary = op_cell.get("operator", {})
		_check(op_info.get("name") == GameTypes.op_name(op_type) and op_info.get("dir") == turn_dir, "get_cell_info() reports the operator")
		if session.grid.in_bounds(beyond):
			var beyond_info: Dictionary = board.call("get_cell_info", beyond)
			_check(beyond_info.get("predicted_visits", 0) >= 1, "the predicted path turns at the operator (visits on the cell it faces)")
	else:
		print("  skip  no free cell in front of a source on level %d" % _detail)
	session.resolve_pulse()
	board.call("refresh_from_session")
	if not session.is_finished:
		_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 1 and not board.call("is_replaying"), "refresh_from_session() after an outside resolve_pulse()")
	board.call("set_show_heatmap", false)

	_check(board.call("restart_level"), "restart_level()")
	session = _session_of(board)
	_check(session != null and session.turn_index == 0 and session.operators_placed().is_empty() and not board.call("is_dialog_open"), "the level starts again without the intro")
	_check(_events.get("current_session") == session, "current_session follows the restart")
	await _frames(2)
	_check_no_errors("in the debug API")
	await _free_board(board)


func _test_resume() -> void:
	print("")
	print("--- level %d: resume after Settings ---" % _detail)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	if session.is_finished:
		print("  skip  level %d has a single turn" % _detail)
		await _free_board(board)
		return
	var placed: Array[OperatorBase] = session.operators_placed()
	if not placed.is_empty():
		board.call("rotate_operator_at", placed[0].pos)
	var layout: Array = _layout_of(session)
	_navigations.clear()
	var settings_button: Button = board.get_node("HUD").get("settings_button")
	settings_button.pressed.emit()
	var params: Dictionary = {}
	for entry: Dictionary in _navigations:
		var screen: StringName = entry["screen"]
		if screen == &"settings":
			params = entry["params"]
	_check(params.get("return_to") == &"game" and params.get("return_params") is Dictionary, "Settings navigates with return_to = game")
	var return_params: Dictionary = params.get("return_params", {})
	_check(return_params.get("level_number") == _detail, "return_params carry the level number")
	var score: int = session.score
	await _free_board(board)

	var again: Control = _make_board(return_params)
	await _frames(3)
	var resumed: GameSession = _session_of(again)
	_check(resumed != null and resumed.turn_index == 1 and resumed.score == score, "the playthrough continues on turn 2 with the same score (%d)" % score)
	_check(resumed != null and _layout_of(resumed) == layout, "the operators are back, as they were left (%d)" % layout.size())
	_check(not again.call("is_dialog_open"), "no intro panel on a resumed level")
	await _frames(1)
	_check_no_errors("while resuming")
	await _free_board(again)


func _test_missing_level() -> void:
	print("")
	print("--- a level that does not exist ---")
	_navigations.clear()
	var board: Control = _make_board({"level_number": 99})
	await _frames(3)
	_check(board != null and _session_of(board) == null, "no session for level 99")
	_check(board.call("is_dialog_open"), "a message is shown instead")
	_check(not board.call("start_pulse") and not board.call("play_solution_step"), "pulse and solution do nothing")
	board.call("refresh_from_session")
	board.call("skip_replay")
	board.call("set_wireframe", true)
	var info: Dictionary = board.call("get_cell_info", Vector2i.ZERO)
	_check(info.get("in_bounds") == false, "the debug API is safe without a session")
	var button: Button = board.get_node("Dialog/Center/Panel").find_child("Button", true, false) as Button
	_check(button != null and button.text == "Back to level select", "the message has a button back to the level select")
	if button != null:
		button.pressed.emit()
	_check(_navigations_to(&"level_select") == 1, "the button navigates to the level select")
	_check_no_errors("for a missing level")
	await _free_board(board)


## The first existing level whose first turn ends in `wanted` when chaos is
## forced to `chaos` before the pulse (0 when there is none).
func _level_ending_in(wanted: StringName, chaos: float) -> int:
	var count: int = _levels.call("get_level_count")
	for candidate: int in range(1, count + 1):
		if not _levels.call("has_level", candidate):
			continue
		var data: LevelData = _levels.call("load_level", candidate) as LevelData
		if data == null or not data.entropy_enabled:
			continue
		var probe: GameSession = GameSession.create(data)
		probe.debug_set_chaos(chaos)
		var predicted: TurnResult = probe.preview_pulse()
		if predicted != null and predicted.outcome == wanted:
			return candidate
	return 0


## Overload and stasis, forced with the debug chaos override on the first
## level with an entropy gauge that fails that way.
func _test_failed_outcomes() -> void:
	print("")
	print("--- overload and stasis ---")
	for wanted: StringName in [GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS]:
		var forced: float = 100.0 if wanted == GameTypes.OUTCOME_OVERLOAD else 0.0
		var n: int = _level_ending_in(wanted, forced)
		if n == 0:
			print("  skip  no existing level ends in %s from forced chaos" % wanted)
			continue
		_navigations.clear()
		var board: Control = _make_board({"level_number": n})
		await _frames(3)
		var session: GameSession = _session_of(board)
		var stars_before: int = _saves.call("get_stars", n)
		var best_before: int = _saves.call("get_best_score", n)
		board.call("close_dialog")
		session.debug_set_chaos(forced)
		board.call("refresh_from_session")
		var gauge: Control = board.get_node("HUD").get("entropy_gauge")
		_check(gauge.visible and gauge.accessibility_name.begins_with("Chaos "), "level %d: the entropy gauge is shown ('%s')" % [n, gauge.accessibility_name])
		board.call("start_pulse")
		board.call("skip_replay")
		_check(session.outcome == wanted and board.call("is_ending"), "level %d: forced %s ends the level" % [n, wanted])
		var label: Label = board.get_node("Flash/FlashLabel") as Label
		var banner: String = "SYSTEM BREACH" if wanted == GameTypes.OUTCOME_OVERLOAD else "STASIS"
		_check(board.get_node("Flash").visible and label.text == banner, "level %d: the '%s' flash is shown" % [n, banner])
		_check(_saves.call("get_stars", n) == stars_before and _saves.call("get_best_score", n) == best_before, "level %d: a failure is not recorded" % n)
		# The banner ends on its own and the board moves on.
		var deadline: int = Time.get_ticks_msec() + 5000
		while _navigations_to(&"level_complete") == 0 and Time.get_ticks_msec() < deadline:
			await process_frame
		var outcome_sent: Variant = null
		for entry: Dictionary in _navigations:
			var params: Dictionary = entry["params"]
			outcome_sent = params.get("outcome")
		_check(_navigations_to(&"level_complete") == 1 and outcome_sent == wanted, "level %d: navigates to level_complete with outcome %s after the banner" % [n, wanted])
		_check_no_errors("for a forced %s" % wanted)
		await _free_board(board)


# ----------------------------------------------------------------------------
# Part 3: the board inside Main
# ----------------------------------------------------------------------------

func _test_inside_main() -> void:
	print("")
	print("--- level %d inside Main ---" % _detail)
	var packed: PackedScene = load("res://src/main/main.tscn") as PackedScene
	_check(packed != null, "main.tscn loads")
	if packed == null:
		return
	var main: Control = packed.instantiate() as Control
	root.add_child(main)
	await _frames(3)
	_events.emit_signal("navigate", &"game", {"level_number": _detail})
	await _frames(3)
	var board: Control = main.get_node_or_null("GameBoard") as Control
	_check(board != null and main.get("current_screen") == board, "Main shows the board at Main/GameBoard")
	if board == null:
		main.queue_free()
		await _frames(2)
		return
	var session: GameSession = _session_of(board)
	_check(session != null and _events.get("current_session") == session, "the session is published")
	_check(board.size.x > 600.0 and board.size.y > 300.0, "the board fills the screen (%s)" % board.size)

	# Escape: the board uses it first (dialog, then disarm), Main never doubles it.
	if board.call("is_dialog_open"):
		_key(KEY_ESCAPE)
		_check(not board.call("is_dialog_open") and main.get("current_screen") == board, "Escape closes the intro, the board stays")
	var op_type: int = _stocked_type(session)
	if op_type >= 0:
		_arm(board, op_type)
		_key(KEY_ESCAPE)
		_check(board.call("get_armed_operator") == -1 and main.get("current_screen") == board, "Escape disarms, the board stays")

	var guard: int = 0
	while not session.is_finished and guard < 120:
		guard += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
	_check(session.outcome == GameTypes.OUTCOME_WIN and board.call("is_ending"), "the level is won and the banner shows")
	_check(main.get("current_screen") == board, "still on the board while the banner shows")
	board.call("skip_replay")
	await _frames(3)
	_check(main.get("current_screen_id") == &"level_complete", "Main moved on to the level-complete screen")
	_check(_events.get("current_session") == null and _events.get("current_board") == null, "current_session / current_board were cleared when the board left")

	# Back to the game, then Escape with nothing armed leaves for the level select.
	_events.emit_signal("navigate", &"game", {"level_number": _detail})
	await _frames(3)
	board = main.get_node_or_null("GameBoard") as Control
	_check(board != null, "a new board for a second game")
	if board != null:
		board.call("close_dialog")
		_key(KEY_ESCAPE)
		await _frames(3)
		_check(main.get("current_screen_id") == &"level_select", "Escape with nothing to cancel goes to the level select")
	_check_no_errors("inside Main")
	main.queue_free()
	await _frames(2)
