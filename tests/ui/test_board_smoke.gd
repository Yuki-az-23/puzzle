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
## mouse / touch / keyboard input pushed through the viewport (arrow keys and
## W A S D, the default game keys, and keys rebound by the player, spec 15.9),
## rejected placements, the debug API, resume after Settings, a level that
## does not exist, and forced overload / stasis.
## Part 3, the animated tutorial (spec 15.10): every level's tutorial opens
## at the start, steps to the end and closes, with normal and with reduced
## motion; then on the first level that has one: the animation settling,
## keys (arrows, W A S D, rebound keys, Confirm, Escape), pointer and touch,
## Skip, reopening from the Hint panel, no tutorial on restart or resume,
## screen-reader announcements, and font scale 2.0 + high contrast.
## Part 4: the board inside Main (navigation, Escape).
##
## Nothing here depends on the layout of a particular level: cells are picked
## from the session (free cells, the first source, the first collector).
##
## A check also fails when the engine logs an error (script errors included).
## Exit code = number of failed checks (max 100). Progress is written to a
## scratch save file, never to the player's user://save.cfg. SettingsManager
## is pointed at a scratch settings file as well, so the run starts from the
## default keys and the rebinding test saves nothing of the player's; the
## accessibility settings are changed in memory only.

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_board_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_board_smoke_settings.cfg"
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
var _bindings: KeyBindings = null
var _real_settings_path: String = ""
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
	# Nor the settings: default keys for the run, saves go to a scratch file.
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_bindings = _settings.get("key_bindings") as KeyBindings
	_check(_bindings != null and _bindings.is_all_default(), "the run starts from the default keys")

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
		await _test_rebound_keys()
		await _test_debug_api()
		await _test_resume()
	await _test_missing_level()
	await _test_failed_outcomes()
	await _test_tutorials()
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
	if _settings != null and not _real_settings_path.is_empty():
		# Pending writes go to the scratch file; then the player's file is read again.
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(SCRATCH_SETTINGS)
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

	# W A S D move the cursor like the arrows.
	_key(KEY_W)
	_key(KEY_A)
	focus = root.gui_get_focus_owner()
	var back: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
	var expected_back: Vector2i = Vector2i(maxi(cursor.x - 1, 0), maxi(cursor.y - 1, 0))
	_check(back == expected_back, "W and A move the cursor up and left (%s -> %s)" % [cursor, back])
	_key(KEY_S)
	_key(KEY_D)
	focus = root.gui_get_focus_owner()
	var forth: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
	var expected_forth: Vector2i = Vector2i(mini(back.x + 1, session.grid.size.x - 1), mini(back.y + 1, session.grid.size.y - 1))
	_check(forth == expected_forth, "S and D move it down and right (%s -> %s)" % [back, forth])
	_check(String(board.accessibility_description).ends_with("Arrow keys or W A S D move between cells."), "the board says which keys move the cursor ('%s')" % board.accessibility_description)
	var hud: Node = board.get_node("HUD")
	var rotate_button: Button = hud.get("rotate_button")
	var pulse_button: Button = hud.get("pulse_button")
	_check(rotate_button.text == "Rotate (R)" and pulse_button.text == "Pulse (P)", "the HUD names the default keys ('%s', '%s')" % [rotate_button.text, pulse_button.text])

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


## Keys the player rebound (spec 15.9): the board acts on the new keys, not
## on the old ones, and every hint names them.
func _test_rebound_keys() -> void:
	print("")
	print("--- level %d: rebound keys ---" % _detail)
	_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	_bindings.rebind(KeyBindings.REMOVE, KEY_Z)
	_bindings.rebind(KeyBindings.MOVE_RIGHT, KEY_L)
	_bindings.clear(KeyBindings.PULSE)
	_bindings.add_key(KeyBindings.ACCEPT, KEY_E)
	var board: Control = _make_board({"level_number": _detail})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var grid: Node = board.get_node("GridContainer")
	board.call("close_dialog")
	await _frames(1)
	var hud: Node = board.get_node("HUD")
	var rotate_button: Button = hud.get("rotate_button")
	var remove_button: Button = hud.get("remove_button")
	var pulse_button: Button = hud.get("pulse_button")
	_check(rotate_button.text == "Rotate (Q)" and remove_button.text == "Remove (Z)", "the HUD names the new keys ('%s', '%s')" % [rotate_button.text, remove_button.text])
	_check(pulse_button.text == "Pulse" and not pulse_button.accessibility_description.contains("Shortcut"), "an action without a key shows none ('%s')" % pulse_button.text)

	var op_type: int = _stocked_type(session)
	var free: Array[Vector2i] = _free_cells(session, 1)
	if op_type >= 0 and not free.is_empty():
		var cell: Vector2i = free[0]
		_grid_cell(board, cell).grab_focus()
		_key(TYPE_KEYS[op_type])
		_check(String(_grid_cell(board, cell).accessibility_description).begins_with("Press E to place"), "an empty cell names the player's Confirm key ('%s')" % _grid_cell(board, cell).accessibility_description)
		_key(KEY_E)
		var op: OperatorBase = session.get_operator(cell)
		_check(op != null and op.type == op_type, "E (added to Confirm) places the armed operator")
		var status: Label = hud.find_child("Status", true, false) as Label
		_check(status != null and status.text.contains("press Q to rotate"), "the status line names the new rotate key ('%s')" % (status.text if status != null else ""))
		var described: String = _grid_cell(board, cell).accessibility_description
		_check(described.contains("Q rotates it") and described.contains("Z removes it") and not described.contains("R rotates"), "the cell names the new keys ('%s')" % described)
		_key(KEY_R)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_RIGHT, "R no longer rotates")
		_key(KEY_Q)
		op = session.get_operator(cell)
		_check(op != null and op.dir == GameTypes.DIR_DOWN, "Q rotates now")
		_key(KEY_X)
		_check(session.get_operator(cell) != null, "X no longer removes")
		_key(KEY_Z)
		_check(session.get_operator(cell) == null, "Z removes now")

		_grid_cell(board, cell).grab_focus()
		var before: Vector2i = cell
		_key(KEY_D)
		var focus: Control = root.gui_get_focus_owner()
		_check(focus == _grid_cell(board, cell), "D no longer moves the cursor")
		_key(KEY_L)
		focus = root.gui_get_focus_owner()
		var moved: Vector2i = focus.get("grid_pos") if focus != null and focus.get_parent() == grid else NO_CELL
		_check(moved == Vector2i(mini(before.x + 1, session.grid.size.x - 1), before.y), "L moves it right now (%s -> %s)" % [before, moved])
		_key(KEY_LEFT)
		_key(KEY_RIGHT)
		focus = root.gui_get_focus_owner()
		_check(focus != null and focus.get("grid_pos") == moved, "the arrow keys always work")
	else:
		print("  skip  level %d has no operator stock or no free cell" % _detail)

	var pulses_before: int = _pulses
	_key(KEY_P)
	_check(_pulses == pulses_before and not board.call("is_replaying"), "P does nothing once Start pulse has no key")
	pulse_button.pressed.emit()
	_check(_pulses == pulses_before + 1, "the Pulse button still starts the pulse")
	board.call("skip_replay")

	# Back to the defaults while the board is open: keys and hints follow.
	_bindings.reset_all()
	_check(rotate_button.text == "Rotate (R)" and remove_button.text == "Remove (X)", "after a reset the HUD names the defaults again ('%s')" % rotate_button.text)
	if not session.is_finished:
		pulses_before = _pulses
		_key(KEY_P)
		_check(_pulses == pulses_before + 1, "and P starts the pulse again")
		board.call("skip_replay")
	await _frames(2)
	_check_no_errors("with rebound keys")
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
# Part 3: the animated tutorial
# ----------------------------------------------------------------------------

func _test_tutorials() -> void:
	var first: int = 0
	var with_gauge: int = 0
	var count: int = _levels.call("get_level_count")
	for n: int in range(1, count + 1):
		if not _levels.call("has_level", n):
			continue
		var level: LevelData = _levels.call("load_level", n)
		if level == null or not level.tutorial.has_steps():
			continue
		if first == 0:
			first = n
		if with_gauge == 0 and _has_gauge_demo(level):
			with_gauge = n
		await _walk_tutorial(n, false)
		await _walk_tutorial(n, true)
	_check(first > 0, "at least one level has a tutorial")
	if first == 0:
		return
	await _test_tutorial_controls(first)
	await _test_tutorial_reopen(first)
	await _test_tutorial_large_text(first)
	_check(with_gauge > 0, "a tutorial demo shows the chaos gauge")
	if with_gauge > 0 and with_gauge != first:
		await _test_tutorial_large_text(with_gauge)


func _has_gauge_demo(level: LevelData) -> bool:
	for step: TutorialData.Step in level.tutorial.steps:
		if step.demo != null and (step.demo.level as LevelData).entropy_enabled:
			return true
	return false


func _tutorial_of(board: Control) -> Control:
	return board.call("get_tutorial") as Control


func _tutorial_button(player: Control, node_name: String) -> Button:
	return player.find_child(node_name, true, false) as Button


func _grid_has_focus(board: Control) -> bool:
	var focus: Control = root.gui_get_focus_owner()
	return focus != null and focus.get_parent() == board.get_node("GridContainer")


## Opens level `n`, walks its tutorial from the first step to the last with
## next() and checks every step on the way; then that it closed.
func _walk_tutorial(n: int, reduced: bool) -> void:
	print("")
	print("--- level %d: tutorial, %s ---" % [n, "reduced motion" if reduced else "normal motion"])
	_set_setting("reduced_motion", &"reduced_motion", reduced)
	var spoken: PackedStringArray = PackedStringArray()
	var listener: Callable = func(text: String) -> void: spoken.append(text)
	_events.connect("announce", listener)
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var session: GameSession = _session_of(board)
	var player: Control = _tutorial_of(board)
	var steps: int = session.level.tutorial.steps.size()
	_check(board.call("is_tutorial_open") and board.call("is_dialog_open"), "level %d: the tutorial opens instead of the intro panel" % n)
	var state: Dictionary = player.call("state")
	_check(state["open"] and state["steps"] == steps and state["step"] == 0, "level %d: on step 1 of %d" % [n, steps])
	var problems: PackedStringArray = PackedStringArray()
	for i: int in steps:
		state = player.call("state")
		if not state["open"] or state["step"] != i:
			problems.append("step %d is not showing" % (i + 1))
			break
		var kind: StringName = state["kind"]
		if String(state["caption"]).is_empty():
			problems.append("step %d has no caption" % (i + 1))
		if not state["demo_ok"]:
			problems.append("step %d: the demo did not play as written" % (i + 1))
		if kind == &"point" and not state["highlighted"]:
			problems.append("step %d: '%s' is not highlighted" % [i + 1, state["point"]])
		if reduced:
			if state["animating"] or not state["cue_shown"] or state["can_replay"]:
				problems.append("step %d moves with reduced motion" % (i + 1))
			if kind == &"demo" and not state["static"]:
				problems.append("step %d: no still picture with reduced motion" % (i + 1))
		else:
			await _frames(2)
			if not player.call("is_animating"):
				problems.append("step %d does not animate" % (i + 1))
			player.call("finish_animation")
			await _frames(1)
			state = player.call("state")
			if state["animating"] or not state["cue_shown"] or (kind == &"demo" and not state["static"]):
				problems.append("step %d: finish_animation() did not show the end state" % (i + 1))
		player.call("next")
		await _frames(1)
	_check(problems.is_empty(), "level %d: every step shows its caption, picture and highlight %s" % [n, problems])
	_check(not player.call("is_open") and not board.call("is_dialog_open"), "level %d: Next on the last step closes the tutorial" % n)
	_check(_grid_has_focus(board), "level %d: the grid has the focus afterwards" % n)
	_check(session.phase == GameSession.PHASE_PLAN and session.turn_index == 0, "level %d: the level is ready to play" % n)
	# Screen readers hear the intro sentence once and every step once.
	var intro: String = KeyBindings.active().expand(session.level.intro.strip_edges())
	var intro_times: int = 0
	var step_times: PackedInt32Array = PackedInt32Array()
	step_times.resize(steps)
	for text: String in spoken:
		if not intro.is_empty() and text.contains(intro):
			intro_times += 1
		for i: int in steps:
			if text.contains("Step %d of %d: " % [i + 1, steps]):
				step_times[i] += 1
	_check(intro_times == 1, "level %d: the intro sentence is announced once (%d)" % [n, intro_times])
	_check(Array(step_times).all(func(times: int) -> bool: return times == 1), "level %d: every step is announced once %s" % [n, step_times])
	_events.disconnect("announce", listener)
	_set_setting("reduced_motion", &"reduced_motion", false)
	await _frames(1)
	_check_no_errors("in the tutorial of level %d" % n)
	await _free_board(board)


func _test_tutorial_controls(n: int) -> void:
	print("")
	print("--- level %d: tutorial controls ---" % n)
	_navigations.clear()
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var player: Control = _tutorial_of(board)
	var steps: int = player.call("step_count")
	var deadline: int = Time.get_ticks_msec() + 30000
	while player.call("is_animating") and Time.get_ticks_msec() < deadline:
		await process_frame
	var state: Dictionary = player.call("state")
	_check(not state["animating"] and state["cue_shown"], "step 1 finishes animating on its own, with both caption parts")
	await _frames(20)
	_check(player.call("is_open") and player.call("step_index") == 0, "it never moves on by itself")

	# Arrows and W A S D.
	_key(KEY_RIGHT)
	_check(player.call("step_index") == 1, "Right arrow: next step")
	if steps > 2:
		_key(KEY_D)
		_check(player.call("step_index") == 2, "D: next step")
		_key(KEY_A)
		_check(player.call("step_index") == 1, "A: step back")
	_key(KEY_LEFT)
	_check(player.call("step_index") == 0, "Left arrow: step back")
	_key(KEY_LEFT)
	_check(player.call("step_index") == 0 and player.call("is_open"), "Left on the first step stays there")
	player.call("finish_animation")
	_key(KEY_W)
	_check(player.call("is_animating") and player.call("step_index") == 0, "W replays the step")
	player.call("finish_animation")
	_key(KEY_UP)
	_check(player.call("is_animating"), "Up arrow replays the step")
	player.call("finish_animation")
	_key(KEY_ENTER)
	_check(player.call("step_index") == 1, "Enter (Confirm) on the focused Next button: next step")
	_key(KEY_LEFT)

	# Keys rebound by the player, while the tutorial is open.
	var back_button: Button = _tutorial_button(player, "BackButton")
	var next_button: Button = _tutorial_button(player, "NextButton")
	_bindings.rebind(KeyBindings.MOVE_RIGHT, KEY_L)
	_bindings.rebind(KeyBindings.MOVE_LEFT, KEY_J)
	_bindings.rebind(KeyBindings.ACCEPT, KEY_E)
	await _frames(1)
	_check(back_button.text == "Back (%s)" % KeyBindings.display_label(KEY_J), "the Back button names the new key ('%s')" % back_button.text)
	_check(next_button.text.ends_with("(%s)" % KeyBindings.display_label(KEY_E)), "the Next button names the new Confirm key ('%s')" % next_button.text)
	_key(KEY_D)
	_check(player.call("step_index") == 0, "D no longer moves on")
	_key(KEY_L)
	_check(player.call("step_index") == 1, "L moves on now")
	_key(KEY_J)
	_check(player.call("step_index") == 0, "J steps back now")
	_key(KEY_RIGHT)
	_key(KEY_LEFT)
	_check(player.call("step_index") == 0, "the arrow keys always work")
	_bindings.reset_all()
	await _frames(1)
	_check(back_button.text == "Back (%s)" % KeyBindings.label(KeyBindings.MOVE_LEFT), "after a reset the Back button names the default key again ('%s')" % back_button.text)

	# Pointer and touch.
	player.call("finish_animation")
	await _frames(1)
	_click(next_button.get_global_rect().get_center())
	_check(player.call("step_index") == 1, "a click on Next: next step")
	_click(back_button.get_global_rect().get_center())
	_check(player.call("step_index") == 0, "a click on Back: step back")
	player.call("replay")
	await _frames(2)
	var stage: Control = player.call("get_stage")
	var picture: Vector2 = stage.get_global_rect().get_center()
	_check(player.call("is_animating"), "Replay animates the step again")
	_click(picture)
	_check(not player.call("is_animating") and player.call("step_index") == 0, "a tap on the moving picture shows its end at once")
	_click(picture)
	_check(player.call("step_index") == 1, "a tap on the still picture: next step")
	# A finger: the touch itself, then the mouse click the browser emulates
	# from it. Only the emulated click presses the button, and only once.
	var back_px: Vector2 = back_button.get_global_rect().get_center()
	_touch(true, back_px)
	_touch(false, back_px)
	_check(player.call("step_index") == 1, "the raw touch alone does nothing")
	for pressed: bool in [true, false]:
		var emulated: InputEventMouseButton = InputEventMouseButton.new()
		emulated.device = InputEvent.DEVICE_ID_EMULATION
		emulated.button_index = MOUSE_BUTTON_LEFT
		emulated.pressed = pressed
		emulated.position = back_px
		emulated.global_position = back_px
		root.push_input(emulated, true)
	_check(player.call("step_index") == 0, "a touch on Back: step back")
	# Skip, and Escape.
	_click(_tutorial_button(player, "SkipButton").get_global_rect().get_center())
	_check(not player.call("is_open") and not board.call("is_dialog_open"), "Skip closes the tutorial")
	_check(_grid_has_focus(board), "the grid has the focus after Skip")
	_check(board.call("open_tutorial"), "open_tutorial() opens it again")
	_key(KEY_ESCAPE)
	_check(not board.call("is_tutorial_open") and _navigations_to(&"level_select") == 0, "Escape closes the tutorial and the board stays")
	await _frames(1)
	_check_no_errors("with the tutorial controls")
	await _free_board(board)


func _test_tutorial_reopen(n: int) -> void:
	print("")
	print("--- level %d: tutorial reopened, not shown on restart or resume ---" % n)
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var player: Control = _tutorial_of(board)
	var steps: int = player.call("step_count")
	player.call("skip")
	_check(not board.call("is_dialog_open"), "skipped")
	_key(KEY_H)
	var reopen: Button = board.find_child("TutorialButton", true, false) as Button
	_check(board.call("is_dialog_open") and reopen != null and reopen.is_visible_in_tree(), "the Hint panel offers the tutorial again")
	if reopen != null:
		_click(reopen.get_global_rect().get_center())
	_check(board.call("is_tutorial_open") and player.call("step_index") == 0, "Show tutorial opens it at step 1")
	player.call("skip")
	_check(board.call("open_tutorial", steps - 1) and player.call("step_index") == steps - 1, "open_tutorial(step) opens it on that step")
	player.call("next")
	_check(not board.call("is_tutorial_open"), "and Next there closes it")

	_check(board.call("restart_level"), "restart_level()")
	await _frames(2)
	_check(not board.call("is_dialog_open") and not player.call("is_open"), "no tutorial after a restart")

	var session: GameSession = _session_of(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	_check(not board.call("open_tutorial"), "the tutorial does not open during a replay")
	board.call("skip_replay")
	if session.is_finished:
		print("  skip  level %d has a single turn" % n)
		await _free_board(board)
		return
	var resume: Dictionary = board.call("get_resume_state")
	await _free_board(board)
	var again: Control = _make_board({"level_number": n, "resume": resume})
	await _frames(3)
	_check(_session_of(again).turn_index == 1 and not again.call("is_dialog_open") and not _tutorial_of(again).call("is_open"), "no tutorial when the level resumes after Settings")
	await _frames(1)
	_check_no_errors("reopening the tutorial")
	await _free_board(again)


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.5).encloses(inner)


func _test_tutorial_large_text(n: int) -> void:
	print("")
	print("--- level %d: tutorial at font scale 2.0, high contrast, colour-blind palette ---" % n)
	_set_setting("high_contrast_mode", &"high_contrast", true)
	_set_setting("font_scale", &"font_scale", 2.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"deuteranopia")
	var board: Control = _make_board({"level_number": n})
	await _frames(3)
	var player: Control = _tutorial_of(board)
	var steps: int = player.call("step_count")
	var screen: Rect2 = board.get_global_rect()
	var hud_panel: Control = board.get_node("HUD/Panel") as Control
	var panel: Control = player.get_node("Panel") as Control
	var problems: PackedStringArray = PackedStringArray()
	for i: int in steps:
		player.call("finish_animation")
		await _frames(2)
		var box: Rect2 = panel.get_global_rect()
		if not _inside(box, screen):
			problems.append("step %d: the panel %s leaves the screen %s" % [i + 1, box, screen])
		if box.end.x > hud_panel.get_global_rect().position.x + 0.5:
			problems.append("step %d: the panel covers the HUD" % (i + 1))
		for node_name: String in ["SkipButton", "BackButton", "ReplayButton", "NextButton", "Caption", "Stage"]:
			var part: Control = player.find_child(node_name, true, false) as Control
			if part == null or not _inside(part.get_global_rect(), box):
				problems.append("step %d: %s is outside the panel" % [i + 1, node_name])
		# The demo's own gauge and its note stay inside the picture.
		var stage_box: Rect2 = (player.find_child("Stage", true, false) as Control).get_global_rect()
		for node_name: String in ["Gauge", "GaugeNote"]:
			var part: Control = player.find_child(node_name, true, false) as Control
			if part != null and part.is_visible_in_tree() and not _inside(part.get_global_rect(), stage_box):
				problems.append("step %d: the demo's %s %s leaves the picture %s" % [i + 1, node_name, part.get_global_rect(), stage_box])
		player.call("next")
	_check(problems.is_empty(), "every step fits the screen, left of the HUD %s" % [problems])
	_check(board.call("open_tutorial"), "reopened")
	_set_setting("reduced_motion", &"reduced_motion", true)
	await _frames(1)
	var state: Dictionary = player.call("state")
	_check(not state["animating"] and not state["can_replay"], "switching on reduced motion stops the animation at once")
	_set_setting("reduced_motion", &"reduced_motion", false)
	_set_setting("high_contrast_mode", &"high_contrast", false)
	_set_setting("font_scale", &"font_scale", 1.0)
	_set_setting("color_blind_mode", &"color_blind_mode", &"off")
	await _frames(2)
	_check_no_errors("with large text and high contrast in the tutorial")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 4: the board inside Main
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
