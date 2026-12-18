extends "res://tests/test_base.gd"
## Debug console: running every command (DebugCommands.run / execute) against
## a real GameSession, without a board, plus the defensive board calls against
## stand-in boards. Parsing is in test_debug_parser.gd.
##
## Two levels are used:
## - the real level 1 file, for "every command works on the shipped level".
##   Its layout belongs to the level designer and may change, so those tests
##   read positions, thresholds and the solution from the level itself;
## - a fixed training level (_fixture) where exact numbers can be checked:
##   6x6, red source at 0,1 moving right with wave [2, 3, 4], collector at 0,4
##   needing 7 red density, 2 Adders in stock, no entropy, stars 100/250/380.
##   Adder at 4,1 facing down plus Adder at 4,4 facing left wins it with
##   120 + 130 + 140 = 390 points and 3 stars.

const DebugCommands := preload("res://src/debug/debug_commands.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const SaveScript := preload("res://src/levels/save_manager.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const TELEMETRY_SETTINGS: String = "user://test_debug_telemetry_settings.cfg"
const TELEMETRY_QUEUE: String = "user://test_debug_telemetry_queue.json"
## PlayTelemetry.events_path() for TELEMETRY_QUEUE.
const TELEMETRY_EVENTS: String = "user://test_debug_telemetry_queue_events"

const LEVEL_1: String = "res://src/levels/data/world_1/level_01.json"
const NO_LEVEL: String = DebugCommands.NO_LEVEL


## A board with the methods the commands look for; it records what is called.
class FakeBoard:
	extends Node
	var session: GameSession = null
	var calls: PackedStringArray = PackedStringArray()
	var replaying: bool = false
	var speed: float = 1.0
	var paths: bool = true

	func is_replaying() -> bool:
		return replaying

	func skip_replay() -> void:
		calls.append("skip_replay")
		replaying = false
		if session != null:
			session.begin_plan()

	func start_pulse() -> bool:
		calls.append("start_pulse")
		if session == null or session.is_finished or replaying:
			return false
		session.resolve_pulse()
		replaying = true
		return true

	func refresh_from_session() -> void:
		calls.append("refresh_from_session")
		if session != null:
			session.begin_plan()

	func set_cascade_speed(mult: float) -> void:
		calls.append("set_cascade_speed")
		speed = mult

	func set_show_paths(on: bool) -> void:
		calls.append("set_show_paths")
		paths = on

	func restart_level() -> bool:
		calls.append("restart_level")
		return true

	func load_level(n: int) -> bool:
		calls.append("load_level %d" % n)
		return true

	func get_cell_info(_pos: Vector2i) -> Dictionary:
		return {
			"particles": [{"id": 7, "type": 0, "density": 3, "state": 0, "description": "Amplitude circle particle, density 3, drifting"}],
			"particle_count": 1,
			"predicted_visits": 4,
		}


## A LevelManager stand-in where only level 1 has a file.
class FakeLevels:
	extends Node

	func has_level(n: int) -> bool:
		return n == 1

	func get_level_path(n: int) -> String:
		return "res://nowhere/level_%02d.json" % n


var _nodes: Array[Node] = []
var _navigations: Array = []


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	PlayTelemetry.web_override = -1
	for path: String in [TELEMETRY_SETTINGS, TELEMETRY_QUEUE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(TELEMETRY_EVENTS):
		for file_name: String in DirAccess.get_files_at(TELEMETRY_EVENTS):
			DirAccess.remove_absolute(TELEMETRY_EVENTS.path_join(file_name))
		DirAccess.remove_absolute(TELEMETRY_EVENTS)


## A session on the real level 1 file.
func _level_1() -> GameSession:
	var level: LevelData = LevelData.load_from_file(LEVEL_1)
	if not level.is_valid():
		fail("level 1 is invalid: %s" % str(level.errors))
		return null
	return GameSession.create(level)


## Applies the stored solution's actions for the upcoming turn of `session`.
func _apply_solution_step(session: GameSession) -> void:
	if not session.apply_actions(session.solution_actions_for_current_turn()):
		fail("solution step failed: %s" % session.last_action_error)


## The first free cell of the grid (no wall, source, collector or operator).
func _free_cell(session: GameSession) -> Vector2i:
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			if session.grid.is_free(Vector2i(x, y)):
				return Vector2i(x, y)
	fail("the level has no free cell")
	return Vector2i.ZERO


func _at(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]


## The fixed training level described at the top of this file.
func _fixture() -> GameSession:
	return make_session({
		"name": "First Pulse",
		"grid_size": [6, 6],
		"operators_available": {"adder": 2, "subtractor": 0, "multiplier": 0, "divider": 0},
		"sources": [source([0, 1], "red", "right", [2, 3, 4])],
		"collection_zones": [collector([0, 4], ["red"], 9)],
		"turns": 3,
		"stars": {"1_star": 100, "2_star": 250, "3_star": 380},
	})


## The training level with its two winning Adders on the grid.
func _solved_fixture() -> GameSession:
	var session: GameSession = _fixture()
	session.place_operator(ADDER, Vector2i(4, 1), DOWN)
	session.place_operator(ADDER, Vector2i(4, 4), LEFT)
	return session


func _ctx(session: GameSession) -> DebugCommands.Context:
	return DebugCommands.make_context(session)


## A SaveManager that is not in the tree: nothing is ever written to disk.
func _save() -> Node:
	var save: Node = SaveScript.new()
	save.set(&"save_path", "user://test_debug_commands_never_written.cfg")
	_nodes.append(save)
	return save


func _events() -> Node:
	var events: Node = GameEventsScript.new()
	events.connect(&"navigate", _on_navigate)
	_nodes.append(events)
	return events


func _on_navigate(screen: StringName, params: Dictionary) -> void:
	_navigations.append([screen, params])


func _board(session: GameSession) -> FakeBoard:
	var board: FakeBoard = FakeBoard.new()
	board.session = session
	_nodes.append(board)
	return board


func _run(line: String, ctx: DebugCommands.Context) -> String:
	return DebugCommands.run(line, ctx)


func _has(text: String, fragment: String) -> void:
	assert_true(text.contains(fragment), "expected '%s' in: %s" % [fragment, text])


# --- without a session -----------------------------------------------------------

func test_session_commands_without_a_level() -> void:
	var ctx: DebugCommands.Context = _ctx(null)
	for line: String in [
		"spawn red 5 at 3,4", "place multiplier at 2,2", "set chaos 80", "skip", "skip 3", "god",
		"god on", "entropy", "combos", "status", "grid", "cell 1,1", "win", "restart",
	]:
		assert_eq(_run(line, ctx), NO_LEVEL, line)
	_has(_run("trace", ctx), "no turn has been resolved yet")


func test_commands_that_need_no_level() -> void:
	var ctx: DebugCommands.Context = _ctx(null)
	_has(_run("help", ctx), "spawn <type> <density> at <x>,<y> [dir]")
	_has(_run("speed 2", ctx), "cascade speed 2x")
	assert_near(ctx.speed, 2.0)
	_has(_run("trace on", ctx), "ON")
	assert_true(ctx.trace)
	assert_eq(_run("unlock", ctx), "unlock: no SaveManager")
	assert_eq(_run("stars", ctx), "stars: no SaveManager")
	_has(_run("level 3", ctx), "cannot change level")
	assert_eq(_run("", ctx), "")
	assert_eq(_run("-- just a comment", ctx), "")


func test_null_context_is_tolerated() -> void:
	assert_eq(DebugCommands.run("entropy", null), NO_LEVEL)
	assert_eq(DebugCommands.execute("skip", null), NO_LEVEL)
	_has(DebugCommands.execute("help", null), "commands")


# --- spawn -----------------------------------------------------------------------

func test_spawn_queues_a_particle_for_the_next_pulse() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	var text: String = _run("spawn red 5 at 3,4", ctx)
	_has(text, "queued red density 5 at 3,4 moving right")
	var extras: Array[Dictionary] = []
	for entry: Dictionary in session.get_wave_preview():
		if entry["source_index"] == -1:
			extras.append(entry)
	assert_eq(extras.size(), 1)
	assert_eq(extras[0]["type"], RED)
	assert_eq(extras[0]["density"], 5)
	assert_eq(extras[0]["pos"], Vector2i(3, 4))
	assert_eq(extras[0]["dir"], RIGHT, "default direction is right")


func test_spawned_particle_takes_part_in_the_pulse() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	# Row 4 leads straight into the collector at 0,4.
	_has(_run("spawn red 5 at 3,4 left", ctx), "moving left")
	var text: String = _run("skip", ctx)
	_has(text, "turn 1: +")
	var result: TurnResult = session.last_result
	assert_eq(result.emitted_count, 3, "the wave of 2 plus the debug particle")
	assert_eq(result.collected_count, 1)
	assert_eq(result.collected_points, 50)
	assert_eq(session.zone_delivered(0), 5)
	assert_true(session.get_wave_preview().size() == 1, "the queue is used up")


func test_spawn_default_direction_on_a_source_is_the_source_direction() -> void:
	var session: GameSession = make_session({
		"sources": [source([3, 0], "blue", "down", [1])],
		"collection_zones": [collector([3, 6], ["blue"], 1)],
	})
	var ctx: DebugCommands.Context = _ctx(session)
	_has(_run("spawn blue 2 at 3,0", ctx), "moving down")
	_has(_run("spawn blue 2 at 3,0 up", ctx), "moving up")


func test_spawn_problems() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_has(_run("spawn red 5 at 6,0", ctx), "6,0 is outside the 6x6 grid")
	_has(_run("spawn red 5 at -1,2", ctx), "outside")
	_has(_run("spawn purple 5 at 1,1", ctx), "unknown particle type 'purple'")
	_has(_run("spawn red 12 at 1,1", ctx), "usage: spawn")
	assert_eq(session.get_wave_preview().size(), 1, "nothing was queued")


# --- place -----------------------------------------------------------------------

func test_place_ignores_stock() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	assert_eq(session.stock_remaining(MULTIPLIER), 0, "the training level has no Multiplier")
	var text: String = _run("place multiplier at 2,2", ctx)
	_has(text, "placed Multiplier at 2,2 facing right")
	var op: OperatorBase = session.get_operator(Vector2i(2, 2))
	assert_not_null(op)
	assert_eq(op.type, MULTIPLIER)
	assert_eq(op.dir, RIGHT)
	assert_false(session.ignore_stock, "the stock limit is back for normal play")
	assert_false(session.can_place(MULTIPLIER, Vector2i(3, 3)))


func test_place_with_direction_and_replace() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_has(_run("place adder at 4,1 down", ctx), "facing down")
	assert_eq(session.get_operator(Vector2i(4, 1)).dir, DOWN)
	var text: String = _run("place divider at 4,1 up", ctx)
	_has(text, "replaced the Adder there")
	assert_eq(session.get_operator(Vector2i(4, 1)).type, DIVIDER)
	assert_eq(session.get_operator(Vector2i(4, 1)).dir, UP)
	assert_eq(session.grid.operator_count(), 1)
	assert_eq(session.stock_remaining(ADDER), 2, "the replaced Adder went back to stock")


func test_place_more_than_the_stock() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	for x: int in range(1, 6):
		_has(_run("place adder at %d,2" % x, ctx), "placed Adder")
	assert_eq(session.grid.placed_count(ADDER), 5, "five Adders with a stock of two")


func test_place_problems() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_has(_run("place adder at 0,1", ctx), "cell 0,1 is a source")
	_has(_run("place adder at 0,4", ctx), "cell 0,4 is a collector")
	_has(_run("place adder at 9,9", ctx), "outside the 6x6 grid")
	_has(_run("place wibble at 1,1", ctx), "unknown operator 'wibble'")
	assert_eq(session.grid.operator_count(), 0)
	var walled: GameSession = make_session({"obstacles": [{"position": [2, 2], "type": "wall"}]})
	_has(_run("place adder at 2,2", _ctx(walled)), "cell 2,2 is a wall")


func test_place_after_a_resolved_turn_and_after_the_end() -> void:
	var session: GameSession = _solved_fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	session.resolve_pulse()
	assert_eq(session.phase, GameSession.PHASE_RESOLVED)
	_has(_run("place subtractor at 1,3", ctx), "placed Subtractor")
	assert_eq(session.phase, GameSession.PHASE_PLAN)
	session.resolve_pulse()
	session.resolve_pulse()
	assert_true(session.is_finished)
	_has(_run("place adder at 2,2", ctx), "the level is over")
	_has(_run("spawn red 1 at 2,2", ctx), "the level is over")


# --- set chaos / entropy ---------------------------------------------------------

func test_set_chaos_on_a_level_without_entropy() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	var text: String = _run("set chaos 80", ctx)
	_has(text, "chaos set to 80 (order 20)")
	_has(text, "no entropy gauge")
	assert_near(session.chaos, 80.0)


func test_set_chaos_with_entropy() -> void:
	var session: GameSession = make_session({"entropy": entropy_dict()})
	var ctx: DebugCommands.Context = _ctx(session)
	assert_eq(_run("set chaos 45", ctx), "chaos set to 45 (order 55)")
	_has(_run("set chaos 80", ctx), "outside the equilibrium zone 30-70")
	_has(_run("set chaos 96", ctx), "overload threshold 95")
	assert_near(session.chaos, 96.0)
	_has(_run("set chaos 2", ctx), "stasis threshold 5")
	assert_eq(_run("set order 30", ctx), "chaos set to 70 (order 30)")
	assert_near(session.chaos, 70.0)
	_has(_run("set chaos 101", ctx), "0-100")
	assert_near(session.chaos, 70.0, "a refused value changes nothing")


func test_set_chaos_decides_the_turn() -> void:
	var session: GameSession = make_session({"entropy": entropy_dict()})
	var ctx: DebugCommands.Context = _ctx(session)
	_run("set chaos 99", ctx)
	_has(_run("skip", ctx), "level ended: overload")
	assert_eq(session.outcome, GameTypes.OUTCOME_OVERLOAD)


func test_entropy_readout() -> void:
	var plain: String = _run("entropy", _ctx(_fixture()))
	_has(plain, "chaos 50 / order 50")
	_has(plain, "DISABLED")
	var session: GameSession = make_session({"entropy": entropy_dict({"start": 66})})
	var text: String = _run("entropy", _ctx(session))
	_has(text, "chaos 66 / order 34")
	_has(text, "equilibrium zone 30-70, overload at >= 95, stasis at <= 5")
	_has(text, "in the zone, near-miss")
	_has(text, "emit +3")
	_has(text, "subtractor_collapse -6")
	assert_false(text.contains("DISABLED"))
	_has(DebugCommands.entropy_line(session), "chaos 66 / order 34   zone 30-70   in zone")
	assert_eq(DebugCommands.entropy_line(null), NO_LEVEL)


# --- skip ------------------------------------------------------------------------

func test_skip_resolves_one_turn() -> void:
	var session: GameSession = _solved_fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	var text: String = _run("skip", ctx)
	_has(text, "turn 1: +120 points (collected 20 x1, perfect +100); 2 emitted, 1 collected, 0 lost; 11 steps")
	_has(text, "skipped 1 turn; next is turn 2 of 3")
	assert_eq(session.turn_index, 1)
	assert_eq(session.phase, GameSession.PHASE_PLAN, "ready for the next plan")
	assert_eq(session.score, 120)


func test_skip_several_turns_ends_the_level() -> void:
	var session: GameSession = _solved_fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	var text: String = _run("skip 5", ctx)
	_has(text, "level ended: win - score 390, 3 stars")
	assert_true(session.is_finished)
	assert_eq(session.turn_index, 3, "only the three turns of the level were played")
	assert_eq(session.stars, 3)
	_has(_run("skip", ctx), "the level is over")


func test_skip_without_operators_fails_the_level() -> void:
	var session: GameSession = _fixture()
	var text: String = _run("skip 3", _ctx(session))
	_has(text, "level ended: incomplete")
	assert_eq(session.outcome, GameTypes.OUTCOME_INCOMPLETE)


# --- god -------------------------------------------------------------------------

func test_god_toggles() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_has(_run("god", ctx), "god mode ON")
	assert_true(session.god_mode)
	_has(_run("god", ctx), "god mode OFF")
	assert_false(session.god_mode)
	_run("god on", ctx)
	_run("god on", ctx)
	assert_true(session.god_mode, "'god on' is not a toggle")
	_run("god off", ctx)
	assert_false(session.god_mode)


func test_god_mode_never_ends_the_level() -> void:
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_run("god", ctx)
	var text: String = _run("skip 5", ctx)
	_has(text, "skipped 5 turns")
	assert_false(session.is_finished)
	assert_eq(session.turn_index, 5, "past the three turns of the level")
	_has(DebugCommands.status_line(session), "god mode")


# --- level / restart -------------------------------------------------------------

func test_level_navigates_to_the_game_screen() -> void:
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, null, null, null, _events())
	assert_eq(_run("level 15", ctx), "loading level 15")
	assert_eq(_navigations.size(), 1)
	assert_eq(_navigations[0][0], &"game")
	assert_eq(_navigations[0][1], {"level_number": 15})


func test_level_without_a_file_is_refused() -> void:
	var levels: FakeLevels = FakeLevels.new()
	_nodes.append(levels)
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, null, null, levels, _events())
	_has(_run("level 7", ctx), "level 7 has no file yet (res://nowhere/level_07.json)")
	assert_eq(_navigations.size(), 0)
	assert_eq(_run("level 1", ctx), "loading level 1")
	assert_eq(_navigations.size(), 1)
	_has(_run("level 65", ctx), "levels 1-64")
	_has(_run("level", ctx), "usage: level")


func test_level_falls_back_to_the_board() -> void:
	var board: FakeBoard = _board(null)
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, board)
	assert_eq(_run("level 4", ctx), "loading level 4")
	assert_eq(board.calls, ["load_level 4"])


func test_restart() -> void:
	var session: GameSession = _fixture()
	var board: FakeBoard = _board(session)
	assert_eq(_run("restart", DebugCommands.make_context(session, board)), "level restarted")
	assert_eq(board.calls, ["restart_level"])
	# Without a board the level is opened again through GameEvents.
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, null, null, null, _events())
	assert_eq(_run("restart", ctx), "level 1 restarted")
	assert_eq(_navigations[0][0], &"game")
	assert_eq(_navigations[0][1], {"level_number": 1})
	_has(_run("restart", _ctx(session)), "cannot restart here")


# --- speed / trace ---------------------------------------------------------------

func test_speed() -> void:
	var board: FakeBoard = _board(null)
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, board)
	assert_eq(_run("speed 0.25", ctx), "cascade speed 0.25x")
	assert_near(ctx.speed, 0.25)
	assert_near(board.speed, 0.25)
	for preset: float in DebugCommands.SPEED_PRESETS:
		_run("speed %s" % DebugCommands.fmt(preset), ctx)
		assert_near(board.speed, preset)
	_has(_run("speed 0", ctx), "usage: speed")
	_has(_run("speed fast", ctx), "'fast' is not a number")
	assert_near(board.speed, 4.0, "a refused speed changes nothing")
	_has(_run("speed 2", _ctx(null)), "applies when a level is on screen")


func test_trace_switches_path_lines_and_path_output() -> void:
	var session: GameSession = _solved_fixture()
	var board: FakeBoard = _board(session)
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, board)
	_has(_run("trace off", ctx), "OFF")
	assert_false(board.paths)
	assert_false(ctx.trace)
	_has(_run("trace on", ctx), "ON")
	assert_true(board.paths)
	assert_true(ctx.trace)
	var text: String = _run("skip", ctx)
	# The two reds meet in the Adder at 4,1 and their sum travels to 0,4.
	_has(text, "#1 red d1: 0,1 > 4,1 - merge by + at 4,1")
	_has(text, "#3 red d2 De: 4,1 > 4,4 > 0,4 - collected, 20 points")
	var shown: String = _run("trace", ctx)
	_has(shown, "particle path tracing is ON")
	_has(shown, "turn 1: 3 particles, 11 steps")
	assert_eq(DebugCommands.trace_text(null), "no turn has been resolved yet")


func test_skip_does_not_list_paths_while_trace_is_off() -> void:
	var session: GameSession = _solved_fixture()
	var text: String = _run("skip", _ctx(session))
	assert_false(text.contains("#1"))


# --- combos ----------------------------------------------------------------------

func test_combos() -> void:
	# Two reds merge in the Adder, the Subtractor shatters the result: + -.
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [2, 2])],
		"turns": 2,
		"required_combos": ["perfect_loop"],
	})
	var ctx: DebugCommands.Context = _ctx(session)
	var before: String = _run("combos", ctx)
	_has(before, "no turn resolved yet")
	_has(before, "level: none triggered yet")
	_has(before, "required: Perfect Loop [MISSING]")
	_run("place adder at 2,3", ctx)
	_run("place subtractor at 4,3", ctx)
	_run("skip", ctx)
	var after: String = _run("combos", ctx)
	_has(after, "turn 1: Perfect Loop x2 +50 at 4,3 (turn multiplier x2, bonus +50)")
	_has(after, "level (1): Perfect Loop")
	_has(after, "required: Perfect Loop [done]")
	_run("skip", ctx)
	_has(_run("combos", ctx), "level (2): Perfect Loop, Perfect Loop")


func test_combo_event_text_tolerates_missing_keys() -> void:
	assert_eq(DebugCommands.combo_event_text({}), "? x1 +0")
	assert_eq(DebugCommands.combo_event_text({"name": "Full Spectrum", "multiplier": 5, "bonus": 400, "pos": Vector2i(1, 2)}),
			"Full Spectrum x5 +400 at 1,2")


# --- status / grid / cell --------------------------------------------------------

func test_status() -> void:
	var session: GameSession = _solved_fixture()
	var text: String = _run("status", _ctx(session))
	_has(text, "level 1 'First Pulse': turn 1 of 3, plan, score 0")
	_has(text, "+ 0/2")
	_has(text, "on the board: 2")
	_has(text, "collector 0 at 0,4: 0 of 9 density")
	session.resolve_pulse()
	session.resolve_pulse()
	session.resolve_pulse()
	_has(_run("status", _ctx(session)), "ended: win, 3 stars, score 390")
	assert_eq(DebugCommands.status_line(null), NO_LEVEL)


func test_grid() -> void:
	var session: GameSession = _solved_fixture()
	var text: String = _run("grid", _ctx(session))
	_has(text, "   012345")
	_has(text, " 1 S...+.")
	_has(text, " 4 C...+.")
	_has(text, "Adder at 4,1 facing down")
	_has(text, "Adder at 4,4 facing left")


func test_cell_inspector() -> void:
	var session: GameSession = _solved_fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	var source_text: String = _run("cell 0,1", ctx)
	_has(source_text, "cell 0,1 (row 2, column 1): source")
	_has(source_text, "source 0: red density 1 moving right; emits 2 on the next pulse")
	_has(source_text, "next pulse: 2 particles predicted to pass")
	var collector_text: String = _run("cell 0,4", ctx)
	_has(collector_text, "collector 0: accepts red; 0 of 9 density delivered")
	_has(collector_text, "next pulse: 1 particle predicted to pass")
	var operator_text: String = _run("cell 4,1", ctx)
	_has(operator_text, "operator: Adder [+] facing down")
	var empty_text: String = _run("cell 5,5", ctx)
	_has(empty_text, "cell 5,5 (row 6, column 6): empty")
	_has(empty_text, "next pulse: 0 particles predicted to pass")
	_has(_run("cell 6,6", ctx), "6,6 is outside the 6x6 grid")
	assert_eq(session.turn_index, 0, "inspecting changes nothing")

	_run("skip", ctx)
	_has(_run("cell 0,4", ctx), "collector 0: accepts red; 2 of 9 density delivered")
	_has(_run("cell 2,1", ctx), "last turn: 2 passed (#1 #2)")
	_has(_run("cell 2,4", ctx), "last turn: 1 passed (#3)")
	_has(_run("cell 5,5", ctx), "last turn: nothing passed here")


func test_cell_inspector_lists_the_particles_the_board_reports() -> void:
	var session: GameSession = _fixture()
	var board: FakeBoard = _board(session)
	var text: String = DebugCommands.describe_cell(session, board, Vector2i(2, 2))
	_has(text, "particles here now: 1")
	_has(text, "#7 Amplitude circle particle, density 3, drifting")
	_has(text, "next pulse: 4 particles predicted to pass")
	assert_eq(DebugCommands.describe_cell(null, board, Vector2i(2, 2)), NO_LEVEL)


# --- help / clear ----------------------------------------------------------------

func test_help_and_clear() -> void:
	var ctx: DebugCommands.Context = _ctx(_fixture())
	var help: String = _run("help", ctx)
	for command_name: String in DebugCommands.command_names():
		_has(help, DebugCommands.usage(command_name))
	_has(_run("help place", ctx), "place <operator> at <x>,<y> [dir]")
	_has(_run("help nonsense", ctx), "no command called 'nonsense'")
	assert_false(ctx.clear_requested)
	assert_eq(_run("clear", ctx), "")
	assert_true(ctx.clear_requested, "the console is asked to empty itself")
	_run("help", ctx)
	assert_false(ctx.clear_requested, "only for the clear command itself")


# --- unlock / stars / win --------------------------------------------------------

func test_unlock() -> void:
	var save: Node = _save()
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, null, save)
	assert_false(save.call(&"is_unlocked", 20))
	_has(_run("unlock", ctx), "all levels unlocked")
	assert_true(save.get(&"unlock_all"))
	assert_true(save.call(&"is_unlocked", 20))
	_has(_run("stars", ctx), "every level unlocked for this run")
	_has(_run("unlock off", ctx), "saved progress")
	assert_false(save.get(&"unlock_all"))
	assert_false(save.call(&"is_unlocked", 20))


func test_stars() -> void:
	var save: Node = _save()
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, null, save)
	_has(_run("stars", ctx), "0 of 192 stars")
	_has(_run("stars", ctx), "nothing played yet")
	assert_eq(_run("stars 12 2", ctx), "level 12 now has 2 stars")
	assert_eq(save.call(&"get_stars", 12), 2)
	_has(_run("stars 12 1", ctx), "level 12 already has 2 stars")
	assert_eq(save.call(&"get_stars", 12), 2, "stars never go down")
	assert_eq(_run("stars 12 3", ctx), "level 12 now has 3 stars")
	assert_eq(_run("stars 1 1", ctx), "level 1 now has 1 star")
	var listing: String = _run("stars", ctx)
	_has(listing, "4 of 192 stars")
	_has(listing, "level 12: 3 stars, best 0")
	_has(listing, "level 1: 1 star, best 0")
	_has(listing, "highest unlocked level 13")
	_has(_run("stars 12 9", ctx), "usage: stars")
	assert_eq(_run("stars reset", ctx), "all stars and best scores forgotten")
	assert_eq(save.call(&"total_stars"), 0)


func test_win_records_the_result_and_opens_the_result_screen() -> void:
	var session: GameSession = _fixture()
	var save: Node = _save()
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, null, save, null, _events())
	var text: String = _run("win", ctx)
	_has(text, "level 1 force-completed: win, 3 stars, score 380 - recorded")
	assert_eq(save.call(&"get_stars", 1), 3)
	assert_eq(save.call(&"get_best_score", 1), 380, "the 3-star threshold of the level")
	assert_true(save.call(&"is_unlocked", 2), "the next level is open")
	assert_eq(_navigations.size(), 1)
	assert_eq(_navigations[0][0], &"level_complete")
	var params: Dictionary = _navigations[0][1]
	assert_eq(params["level_number"], 1)
	assert_eq(params["outcome"], &"win")
	assert_eq(params["score"], 380)
	assert_eq(params["stars"], 3)
	assert_eq(params["best_score"], 380)
	var summary: Dictionary = params["summary"]
	assert_true(summary["won"])
	assert_eq(summary["outcome"], &"win")
	assert_eq(summary["score"], 380)
	assert_eq(summary["stars"], 3)
	assert_eq(summary["level_name"], "First Pulse")
	assert_false(session.is_finished, "the session itself is not touched")


func test_win_with_fewer_stars_and_without_a_save() -> void:
	var session: GameSession = _fixture()
	var text: String = _run("win 1", _ctx(session))
	_has(text, "win, 1 star, score 100")
	_has(text, "not recorded (no SaveManager)")
	_has(text, "the result screen was not opened")
	var save: Node = _save()
	_run("win 2", DebugCommands.make_context(session, null, save))
	assert_eq(save.call(&"get_stars", 1), 2)
	assert_eq(save.call(&"get_best_score", 1), 250)
	_has(_run("win 4", _ctx(session)), "usage: win")


func test_win_keeps_a_higher_real_score() -> void:
	var session: GameSession = _solved_fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_run("god", ctx)
	_run("skip 6", ctx)
	assert_true(session.score > 380)
	_has(_run("win", ctx), "score %d" % session.score)


# --- the real level 1 ------------------------------------------------------------------

func test_level_1_every_command_runs() -> void:
	var session: GameSession = _level_1()
	var ctx: DebugCommands.Context = _ctx(session)
	var level: LevelData = session.level
	var first_source: LevelData.SourceDef = level.sources[0]
	var first_collector: LevelData.CollectorDef = level.collectors[0]
	var free: Vector2i = _free_cell(session)

	_has(_run("status", ctx), "level 1 '%s': turn 1 of %d, plan, score 0" % [level.name, level.turns])
	var grid: String = _run("grid", ctx)
	_has(grid, "S")
	_has(grid, "C")
	_has(_run("cell %s" % _at(first_source.pos), ctx), "source 0: %s density %d moving %s" % [
		GameTypes.particle_type_key(first_source.type), first_source.density, GameTypes.dir_name(first_source.dir)])
	_has(_run("cell %s" % _at(first_collector.pos), ctx), "collector 0: accepts")
	_has(_run("cell %s" % _at(first_collector.pos), ctx), "0 of %d density delivered" % first_collector.required)
	_has(_run("entropy", ctx), "chaos ")
	_has(_run("combos", ctx), "no turn resolved yet")
	_has(_run("trace", ctx), "no turn has been resolved yet")

	_has(_run("spawn red 5 at %s" % _at(first_source.pos), ctx), "moving %s" % GameTypes.dir_name(first_source.dir))
	var queued: int = 0
	for entry: Dictionary in session.get_wave_preview():
		if entry["source_index"] == -1:
			queued += 1
	assert_eq(queued, 1)

	_has(_run("place divider at %s up" % _at(free), ctx), "placed Divider at %s facing up" % _at(free))
	assert_eq(session.get_operator(free).type, DIVIDER)
	assert_false(session.ignore_stock)
	_has(_run("place adder at %s" % _at(first_source.pos), ctx), "is a source")
	_has(_run("place adder at %s" % _at(first_collector.pos), ctx), "is a collector")

	_has(_run("set chaos 80", ctx), "chaos set to 80 (order 20)")
	assert_near(session.chaos, 80.0)
	_has(_run("god on", ctx), "god mode ON")
	_has(_run("skip %d" % (level.turns + 2), ctx), "skipped %d turns" % (level.turns + 2))
	assert_false(session.is_finished, "god mode keeps the level open")
	assert_eq(session.turn_index, level.turns + 2)
	_has(_run("trace", ctx), "turn %d:" % (level.turns + 2))
	_has(_run("god off", ctx), "god mode OFF")
	_has(_run("help", ctx), "spawn <type>")
	assert_eq(_run("clear", ctx), "")


func test_level_1_solution_through_skip_wins() -> void:
	var session: GameSession = _level_1()
	var ctx: DebugCommands.Context = _ctx(session)
	var text: String = ""
	for turn: int in session.turns_total:
		_apply_solution_step(session)
		text = _run("skip", ctx)
		_has(text, "turn %d: +" % (turn + 1))
	_has(text, "level ended: win - score %d, 3 stars" % session.score)
	assert_true(session.is_finished)
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN)
	assert_true(session.score >= session.level.star_3, "the stored solution earns 3 stars")
	_has(_run("skip", ctx), "the level is over")
	_has(_run("status", ctx), "ended: win, 3 stars")


func test_level_1_win_command() -> void:
	var session: GameSession = _level_1()
	var save: Node = _save()
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, null, save, null, _events())
	var threshold: int = session.level.star_3
	_has(_run("win", ctx), "level 1 force-completed: win, 3 stars, score %d - recorded" % threshold)
	assert_eq(save.call(&"get_stars", 1), 3)
	assert_eq(save.call(&"get_best_score", 1), threshold)
	assert_eq(_navigations.size(), 1)
	assert_eq(_navigations[0][0], &"level_complete")
	var params: Dictionary = _navigations[0][1]
	assert_eq(params["level_number"], 1)
	assert_eq(params["stars"], 3)
	var summary: Dictionary = params["summary"]
	assert_eq(summary["level_name"], session.level.name)


func test_level_1_every_command_answers_in_every_state() -> void:
	var lines: Array[String] = [
		"help", "help spawn", "status", "grid", "entropy", "combos", "trace", "trace on", "trace off",
		"cell 0,0", "cell 5,5", "cell 99,99", "spawn red 1 at 1,1", "spawn yellow 9 at 5,5 up",
		"spawn red 1 at 99,99", "place adder at 1,1", "place / at 1,1 left", "place adder at 0,1",
		"set chaos 0", "set chaos 100", "set order 50", "god", "god", "speed 1", "skip", "skip 2",
		"skip 99", "restart", "level 1", "unlock", "unlock off", "stars", "win", "clear",
		"", "bogus", "spawn", "place", "set", "level", "speed", "skip x", "win 9", "stars 1",
	]
	var answered: int = 0
	for state: int in 3:
		var session: GameSession = _level_1()
		_apply_solution_step(session)
		if state == 1:
			session.resolve_pulse()
		elif state == 2:
			while not session.is_finished:
				session.resolve_pulse()
		var ctx: DebugCommands.Context = _ctx(session)
		for line: String in lines:
			var text: String = _run(line, ctx)
			var silent: bool = line.is_empty() or line == "clear"
			if silent == text.is_empty():
				answered += 1
			else:
				fail("state %d: '%s' answered '%s'" % [state, line, text])
	assert_eq(answered, lines.size() * 3)


# --- the board is optional and may lack anything -------------------------------------

func test_skip_goes_through_the_board_when_it_can() -> void:
	var session: GameSession = _solved_fixture()
	var board: FakeBoard = _board(session)
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, board)
	var text: String = _run("skip 2", ctx)
	assert_eq(board.calls, ["start_pulse", "skip_replay", "start_pulse", "skip_replay"])
	_has(text, "skipped 2 turns; next is turn 3 of 3")
	assert_eq(session.turn_index, 2)


func test_skip_finishes_a_running_replay_first() -> void:
	var session: GameSession = _solved_fixture()
	var board: FakeBoard = _board(session)
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, board)
	board.start_pulse()
	board.calls.clear()
	assert_true(board.is_replaying())
	var text: String = _run("skip", ctx)
	assert_eq(board.calls, ["skip_replay"], "the turn on screen is the one that is skipped")
	assert_eq(session.turn_index, 1)
	_has(text, "turn 1: +120 points (collected 20 x1, perfect +100); 2 emitted, 1 collected, 0 lost; 11 steps")


func test_place_during_a_replay_finishes_the_replay() -> void:
	var session: GameSession = _solved_fixture()
	var board: FakeBoard = _board(session)
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, board)
	board.start_pulse()
	assert_eq(session.phase, GameSession.PHASE_RESOLVED)
	_has(_run("place divider at 1,3", ctx), "placed Divider")
	assert_false(board.is_replaying())
	assert_true(board.calls.has("refresh_from_session"), "the board is told to redraw")


func test_a_board_without_any_method_is_fine() -> void:
	var session: GameSession = _solved_fixture()
	var bare: Node = Node.new()
	_nodes.append(bare)
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, bare)
	_has(_run("spawn red 2 at 1,1", ctx), "queued")
	_has(_run("place divider at 2,2", ctx), "placed Divider")
	_has(_run("set chaos 40", ctx), "chaos set to 40")
	_has(_run("speed 2", ctx), "applies when a level is on screen")
	_has(_run("trace on", ctx), "ON")
	_has(_run("god", ctx), "god mode ON")
	_has(_run("god", ctx), "god mode OFF")
	_has(_run("skip", ctx), "skipped 1 turn")
	_has(_run("cell 1,1", ctx), "cell 1,1")
	_has(_run("restart", ctx), "cannot restart here")
	_has(_run("level 2", ctx), "cannot change level")
	assert_eq(session.phase, GameSession.PHASE_PLAN)


func test_a_freed_board_is_fine() -> void:
	var session: GameSession = _fixture()
	var gone: Node = Node.new()
	var ctx: DebugCommands.Context = DebugCommands.make_context(session, gone)
	gone.free()
	_has(_run("spawn red 2 at 1,1", ctx), "queued")
	_has(_run("place adder at 2,2", ctx), "placed Adder")
	_has(_run("skip", ctx), "skipped 1 turn")
	_has(_run("speed 4", ctx), "cascade speed 4x")
	_has(_run("cell 2,2", ctx), "operator: Adder")


# --- nothing a player can type is an error -------------------------------------------

func test_random_lines_never_break_execution() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 424242
	var words: Array[String] = [
		"spawn", "place", "set", "skip", "god", "speed", "trace", "entropy", "combos", "status",
		"grid", "cell", "help", "clear", "red", "blue", "green", "yellow", "adder", "subtractor",
		"multiplier", "divider", "at", "chaos", "order", "on", "off", "up", "down", "left", "right",
		"0", "1", "2", "3", "4", "5", "6", "9", "50", "100", "-1", "0.5", "1,1", "2,3", "5,5", "7,7",
	]
	var session: GameSession = _fixture()
	var ctx: DebugCommands.Context = _ctx(session)
	_run("god on", ctx)
	var count: int = 0
	for i: int in 400:
		var parts: PackedStringArray = PackedStringArray()
		for j: int in rng.randi_range(1, 6):
			parts.append(words[rng.randi_range(0, words.size() - 1)])
		_run(" ".join(parts), ctx)
		count += 1
	assert_eq(count, 400)
	assert_true(session.turn_index >= 0)


# --- telemetry fill (spec 15.28, 4.2: the queue write) ---------------------------

## Records requests; refuses none, so a request would show.
class TelemetryRecorder:
	extends PlayTelemetry.Platform
	var requests: Array = []

	func send(id: int, method: String, path: String, body: String) -> bool:
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return ""


## A sender on scratch files, forced to web behaviour, holding one real
## queued attempt (its send is never answered).
func _telemetry_with_one_queued() -> PlayTelemetry:
	PlayTelemetry.web_override = 1
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = TELEMETRY_SETTINGS
	settings.load_from_disk()
	_nodes.append(settings)
	settings.set_play_data_age_ok(true)
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	var telemetry: PlayTelemetry = PlayTelemetry.new()
	telemetry.settings = settings
	telemetry.queue_path = TELEMETRY_QUEUE
	telemetry.use_platform(TelemetryRecorder.new())
	_nodes.append(telemetry)
	telemetry.record({"level_number": 2, "outcome": &"win", "stars": 1})
	return telemetry


func test_telemetry_fill_parses() -> void:
	var command: Dictionary = DebugCommands.parse("telemetry fill")
	assert_true(command["ok"])
	assert_eq(command["cmd"], "telemetry")
	assert_eq(command["mode"], "fill")
	assert_false(DebugCommands.parse("telemetry")["ok"], "the mode is needed")
	assert_false(DebugCommands.parse("telemetry send")["ok"])
	assert_true(DebugCommands.command_names().has("telemetry"))


func test_worst_case_attempt_fills_the_event_budget() -> void:
	var item: Dictionary = DebugCommands.worst_case_attempt()
	var bytes: int = JSON.stringify(item["events"]).to_utf8_buffer().size()
	assert_true(bytes <= PlayReport.EVENTS_MAX_BYTES, "%d bytes" % bytes)
	assert_true(bytes > PlayReport.EVENTS_MAX_BYTES - 200, "%d bytes: the whole budget" % bytes)
	assert_true(item.has("context") and item.has("waves"))


func test_telemetry_fill_measures_and_puts_the_queue_back() -> void:
	var ctx: DebugCommands.Context = _ctx(null)
	_has(_run("telemetry fill", ctx), "no play telemetry here")
	var telemetry: PlayTelemetry = _telemetry_with_one_queued()
	var recorder: TelemetryRecorder = telemetry.platform
	var before: Array[Dictionary] = telemetry.queued()
	var requests: int = recorder.requests.size()
	ctx.telemetry = telemetry
	var text: String = _run("telemetry fill", ctx)
	_has(text, "50 attempts")
	_has(text, " ms")
	_has(text, "nothing was sent")
	_has(text, "each events file")
	_has(text, "queuing one attempt costs")
	assert_eq(telemetry.events_path(), TELEMETRY_EVENTS)
	assert_true(not DirAccess.dir_exists_absolute(TELEMETRY_EVENTS) or DirAccess.get_files_at(TELEMETRY_EVENTS).is_empty(),
		"the events files it made are removed")
	assert_eq(recorder.requests.size(), requests, "it sends nothing")
	assert_eq(telemetry.queued(), before, "the queue is as it was")
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(TELEMETRY_QUEUE))
	assert_eq(((on_disk as Dictionary)["queue"] as Array).size(), before.size(), "on disk too")
	PlayTelemetry.web_override = 0
	_has(_run("telemetry fill", ctx), "only on the web")


func test_status_shows_waiting() -> void:
	# O2 (collector 1) waits; red comes every wave but reaches it only on wave 3.
	var waiting_zone: Dictionary = collector([5, 5], ["red"], 1)
	waiting_zone["waiting"] = true
	var session: GameSession = make_session({
		"grid_size": [6, 6],
		"sources": [source([0, 1], "red", "right", [1, 1, 1]), source([0, 5], "red", "right", [0, 0, 1])],
		"collection_zones": [collector([5, 1], ["red"], 1), waiting_zone],
		"operators_available": {},
		"turns": 3,
	})
	var ctx: DebugCommands.Context = _ctx(session)
	_has(_run("status", ctx), "collector 1 at 5,5: 0 of 1+0 density, waiting 0")
	_has(_run("status", ctx), "collector 0 at 5,1: 0 of 1 density")
	session.resolve_pulse()
	var text: String = _run("status", ctx)
	_has(text, "collector 1 at 5,5: 0 of 1+1 density, waiting 1")
	_has(text, "collector 0 at 5,1: 1 of 1 density (met)")
	assert_false(text.contains("collector 0 at 5,1: 1 of 1+"), "a zone that is not waiting has no marks")
	_has(_run("cell 5,5", ctx), "collector 1: accepts red; 0 of 1+1 density delivered, waiting 1")
