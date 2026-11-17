extends "res://tests/test_base.gd"
## Debug tools beyond the console basics (spec 10.1 particle tracker, spec
## 10.3 operator range circles): the pure functions in debug_commands.gd
## (operator_range, operator_ranges, ranges_text, particle_track, track_text,
## pick_particle_at) and the "ranges" / "track" commands; the colours and
## line widths of the Marks layer (debug_marks.gd) that draws them.
##
## Fixture: the training level of test_debug_commands.gd. 6x6, red source at
## 0,1 moving right with wave [2, 3, 4], collector at 0,4 needing 7 red.
## Adder at 4,1 facing down plus Adder at 4,4 facing left: in turn 1 the two
## red particles merge at 4,1 into one new particle, which the second Adder
## turns left into the collector.

const DebugCommands := preload("res://src/debug/debug_commands.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const DebugMarks := preload("res://src/debug/debug_marks.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")


## Board stand-in for "track at" during a replay.
class ReplayBoard:
	extends Node
	var replaying: bool = true
	var ids_on_cell: Array = []

	func is_replaying() -> bool:
		return replaying

	func get_cell_info(_pos: Vector2i) -> Dictionary:
		var particles: Array = []
		for id: int in ids_on_cell:
			particles.append({"id": id, "type": 0, "density": 1})
		return {"particles": particles}


var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


func _fixture(extra: Dictionary = {}) -> GameSession:
	var overrides: Dictionary = {
		"grid_size": [6, 6],
		"operators_available": {"adder": 2, "subtractor": 1, "multiplier": 1, "divider": 1},
		"sources": [source([0, 1], "red", "right", [2, 3, 4])],
		"collection_zones": [collector([0, 4], ["red"], 7)],
		"turns": 3,
		"stars": {"1_star": 100, "2_star": 250, "3_star": 380},
	}
	for key: Variant in extra:
		overrides[key] = extra[key]
	return make_session(overrides)


func _solved() -> GameSession:
	var session: GameSession = _fixture()
	session.place_operator(ADDER, Vector2i(4, 1), DOWN)
	session.place_operator(ADDER, Vector2i(4, 4), LEFT)
	return session


func _cells(list: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for item: Array in list:
		cells.append(Vector2i(item[0], item[1]))
	return cells


func _has(text: String, fragment: String) -> void:
	assert_true(text.contains(fragment), "expected '%s' in: %s" % [fragment, text])


## The new particle the first Adder made in turn 1.
func _merged_id(result: TurnResult) -> int:
	for event: Dictionary in result.events_of(&"operate"):
		var pos: Vector2i = event["pos"]
		if pos == Vector2i(4, 1):
			var outputs: Array = event["outputs"]
			var snapshot: Dictionary = outputs[0]
			return snapshot["id"]
	fail("no operate event at 4,1")
	return -1


# --- operator ranges ------------------------------------------------------------

func test_range_runs_to_the_next_operator_and_into_a_collector() -> void:
	var session: GameSession = _solved()
	var first: OperatorBase = session.get_operator(Vector2i(4, 1))
	var second: OperatorBase = session.get_operator(Vector2i(4, 4))
	assert_eq(DebugCommands.operator_range(session.grid, first), _cells([[4, 1], [4, 2], [4, 3], [4, 4]]), "ends ON the next operator")
	assert_eq(DebugCommands.operator_range(session.grid, second), _cells([[4, 4], [3, 4], [2, 4], [1, 4], [0, 4]]), "ends ON the collector")


func test_range_stops_at_the_edge_and_before_a_wall() -> void:
	var session: GameSession = _fixture({"obstacles": [{"position": [2, 3], "type": "wall"}]})
	session.place_operator(ADDER, Vector2i(5, 3), RIGHT)
	session.place_operator(ADDER, Vector2i(4, 3), LEFT)
	assert_eq(DebugCommands.operator_range(session.grid, session.get_operator(Vector2i(5, 3))), _cells([[5, 3]]), "facing the edge: only its own cell")
	# 4,3 facing left meets nothing until the wall at 2,3.
	assert_eq(DebugCommands.operator_range(session.grid, session.get_operator(Vector2i(4, 3))), _cells([[4, 3], [3, 3]]), "stops before the wall")
	var text: String = DebugCommands.ranges_text(session)
	_has(text, "at 5,3 facing right: output blocked at once")
	_has(text, "at 4,3 facing left: 3,3 - stops at the wall 2,3")


func test_range_passes_a_source() -> void:
	var session: GameSession = _fixture()
	session.place_operator(ADDER, Vector2i(3, 1), LEFT)
	assert_eq(DebugCommands.operator_range(session.grid, session.get_operator(Vector2i(3, 1))), _cells([[3, 1], [2, 1], [1, 1], [0, 1]]))
	_has(DebugCommands.ranges_text(session), "off the grid")


func test_operator_ranges_and_text() -> void:
	var session: GameSession = _solved()
	var ranges: Dictionary = DebugCommands.operator_ranges(session)
	assert_eq(ranges.size(), 2)
	assert_eq(ranges.keys(), [Vector2i(4, 1), Vector2i(4, 4)], "row-major order")
	var text: String = DebugCommands.ranges_text(session)
	_has(text, "Adder [+] at 4,1 facing down: 4,2 4,3 4,4 - into the Adder")
	_has(text, "Adder [+] at 4,4 facing left: 3,4 2,4 1,4 0,4 - into collector 0")
	assert_eq(DebugCommands.ranges_text(_fixture()), "no operators on the grid")
	assert_eq(DebugCommands.ranges_text(null), DebugCommands.NO_LEVEL)
	assert_true(DebugCommands.operator_ranges(null).is_empty())
	assert_eq(DebugCommands.operator_range(null, null), [] as Array[Vector2i])


func test_ranges_command() -> void:
	var session: GameSession = _solved()
	var ctx: DebugCommands.Context = DebugCommands.make_context(session)
	assert_false(ctx.show_ranges, "off by default")
	_has(DebugCommands.run("ranges on", ctx), "ON")
	assert_true(ctx.show_ranges)
	var shown: String = DebugCommands.run("ranges", ctx)
	_has(shown, "operator range circles are ON")
	_has(shown, "at 4,4 facing left")
	_has(DebugCommands.run("range off", ctx), "OFF")
	assert_false(ctx.show_ranges)
	_has(DebugCommands.run("ranges", DebugCommands.make_context(null)), DebugCommands.NO_LEVEL)
	_has(DebugCommands.run("ranges maybe", ctx), "usage: ranges [on|off]")


# --- particle tracker -------------------------------------------------------------

func test_track_follows_a_particle_through_a_merge_into_the_collector() -> void:
	var session: GameSession = _solved()
	var result: TurnResult = session.resolve_pulse()
	var merged: int = _merged_id(result)
	var track: Dictionary = DebugCommands.particle_track(result, merged)
	assert_true(track["ok"])
	var chain: Array = track["chain"]
	assert_eq(chain.size(), 2, "lineage: the parent and the merged particle (%s)" % str(chain))
	assert_eq(chain[1], merged)
	var cells: Array = track["cells"]
	assert_eq(cells[0], Vector2i(0, 1), "starts on the source")
	assert_eq(cells[cells.size() - 1], Vector2i(0, 4), "ends on the collector")
	assert_true(cells.has(Vector2i(4, 1)) and cells.has(Vector2i(4, 4)) and cells.has(Vector2i(4, 3)), "passes both operators: %s" % str(cells))
	for i: int in range(1, cells.size()):
		var a: Vector2i = cells[i - 1]
		var b: Vector2i = cells[i]
		assert_eq(absi(a.x - b.x) + absi(a.y - b.y), 1, "cells %s -> %s are neighbours" % [a, b])
	var stops: Array = track["stops"]
	assert_eq(stops.size(), 2, "met two operators")
	var first_stop: Dictionary = stops[0]
	assert_eq(first_stop["pos"], Vector2i(4, 1))
	assert_eq(first_stop["to_id"], merged, "the merge hands over to the new particle")
	var second_stop: Dictionary = stops[1]
	assert_eq(second_stop["pos"], Vector2i(4, 4))
	assert_eq(second_stop["from_id"], merged)
	_has(str(track["fate"]), "collected by collector 0 at 0,4")
	var text: String = DebugCommands.track_text(track)
	_has(text, "tracking #%d in turn 1 (lineage #%d > #%d)" % [merged, chain[0], merged])
	_has(text, "path: 0,1 > 4,1 > 4,4 > 0,4")
	_has(text, "became #%d" % merged)
	_has(text, "end: collected")


func test_tracking_a_parent_follows_it_forward_into_the_merge() -> void:
	var session: GameSession = _solved()
	var result: TurnResult = session.resolve_pulse()
	var merged: int = _merged_id(result)
	var spawns: Array[Dictionary] = result.events_of(&"spawn")
	var parent: int = spawns[spawns.size() - 1]["id"]
	var track: Dictionary = DebugCommands.particle_track(result, parent)
	var chain: Array = track["chain"]
	assert_eq(chain[chain.size() - 1], merged, "the parent's chain goes on into what it became (%s)" % str(chain))
	var cells: Array = track["cells"]
	assert_eq(cells[cells.size() - 1], Vector2i(0, 4))


func test_track_of_a_lost_particle() -> void:
	var session: GameSession = _fixture()
	var result: TurnResult = session.resolve_pulse()
	var spawns: Array[Dictionary] = result.events_of(&"spawn")
	var id: int = spawns[0]["id"]
	var track: Dictionary = DebugCommands.particle_track(result, id)
	assert_eq(track["chain"], [id])
	var cells: Array = track["cells"]
	assert_eq(cells, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1)], "straight off the grid")
	_has(str(track["fate"]), "lost at 6,1 (exit)")
	assert_true((track["stops"] as Array).is_empty())


func test_track_errors() -> void:
	var session: GameSession = _solved()
	var result: TurnResult = session.resolve_pulse()
	var missing: Dictionary = DebugCommands.particle_track(result, 999)
	assert_false(missing["ok"])
	_has(str(missing["error"]), "no particle #999 in turn 1")
	assert_false(DebugCommands.particle_track(null, 0)["ok"])
	_has(DebugCommands.track_text({}), "nothing tracked")


func test_pick_particle_at_cycles_through_a_cell() -> void:
	var session: GameSession = _solved()
	var result: TurnResult = session.resolve_pulse()
	var on_source: Array[int] = []
	for event: Dictionary in result.events_of(&"spawn"):
		on_source.append(event["id"])
	on_source.sort()
	assert_true(on_source.size() >= 2)
	var first: int = DebugCommands.pick_particle_at(result, Vector2i(0, 1))
	assert_eq(first, on_source[0], "the lowest id first")
	var second: int = DebugCommands.pick_particle_at(result, Vector2i(0, 1), [], first)
	assert_eq(second, on_source[1], "the same cell again: the next one")
	assert_eq(DebugCommands.pick_particle_at(result, Vector2i(5, 5)), -1, "nothing passed 5,5")
	assert_eq(DebugCommands.pick_particle_at(result, Vector2i(0, 1), [7, 3]), 3, "particles on the cell now win")
	assert_eq(DebugCommands.pick_particle_at(result, Vector2i(0, 1), [7, 3], 7), 3, "and wrap around")
	assert_eq(DebugCommands.pick_particle_at(null, Vector2i(0, 1)), -1)


func test_track_command() -> void:
	var session: GameSession = _solved()
	var ctx: DebugCommands.Context = DebugCommands.make_context(session)
	_has(DebugCommands.run("track 0", ctx), "no turn has been resolved yet")
	_has(DebugCommands.run("track", ctx), "no particle tracked")
	_has(DebugCommands.run("track off", ctx), "no particle was tracked")
	var result: TurnResult = session.resolve_pulse()
	var merged: int = _merged_id(result)
	var text: String = DebugCommands.run("track #%d" % merged, ctx)
	_has(text, "tracking #%d in turn 1" % merged)
	assert_eq(ctx.track["id"], merged)
	assert_true(ctx.track_result == result)
	assert_eq(DebugCommands.run("track", ctx), text, "no argument shows it again")
	_has(DebugCommands.run("track at 2,4", ctx), "tracking #%d" % merged)
	_has(DebugCommands.run("track 0,1", ctx), "tracking #")
	_has(DebugCommands.run("track at 5,5", ctx), "no particle was on 5,5 in turn 1")
	_has(DebugCommands.run("track at 9,9", ctx), "outside the 6x6 grid")
	_has(DebugCommands.run("track 999", ctx), "no particle #999")
	_has(DebugCommands.run("tracker off", ctx), "particle tracker cleared")
	assert_true(ctx.track.is_empty() and ctx.track_result == null)
	_has(DebugCommands.run("track 1", DebugCommands.make_context(null)), DebugCommands.NO_LEVEL)


func test_track_at_a_cell_cycles_and_prefers_the_replayed_particles() -> void:
	var session: GameSession = _solved()
	var result: TurnResult = session.resolve_pulse()
	var ids: Array[int] = []
	for event: Dictionary in result.events_of(&"spawn"):
		ids.append(event["id"])
	ids.sort()
	var ctx: DebugCommands.Context = DebugCommands.make_context(session)
	DebugCommands.run("track at 0,1", ctx)
	var first: int = ctx.track["id"]
	DebugCommands.run("track at 0,1", ctx)
	var second: int = ctx.track["id"]
	assert_eq([first, second], [ids[0], ids[1]], "clicking the same cell again moves on")
	var board: ReplayBoard = ReplayBoard.new()
	board.ids_on_cell = [ids[1]]
	_nodes.append(board)
	ctx.board = board
	ctx.track = {}
	DebugCommands.run("track at 0,1", ctx)
	assert_eq(ctx.track["id"], ids[1], "during a replay the particle on the cell now is the one tracked")


func test_parse_ranges_and_track() -> void:
	assert_eq(DebugCommands.parse("ranges")["mode"], "show")
	assert_eq(DebugCommands.parse("ranges on")["mode"], "on")
	assert_eq(DebugCommands.parse("range off")["cmd"], "ranges")
	assert_false(DebugCommands.parse("ranges on off")["ok"])
	var by_id: Dictionary = DebugCommands.parse("track #12")
	assert_eq([by_id["mode"], by_id["id"]], ["id", 12])
	var by_cell: Dictionary = DebugCommands.parse("] track at 3,4  -- a cell")
	assert_eq([by_cell["mode"], by_cell["pos"]], ["cell", Vector2i(3, 4)])
	assert_eq(DebugCommands.parse("track (2, 5)")["pos"], Vector2i(2, 5))
	assert_eq(DebugCommands.parse("track off")["mode"], "off")
	assert_eq(DebugCommands.parse("track")["mode"], "show")
	for bad: String in ["track x", "track -1", "track 1,2,3", "track at", "track 1 2 up"]:
		var command: Dictionary = DebugCommands.parse(bad)
		assert_false(command["ok"], bad)
		_has(str(command["error"]), "usage: track")
	assert_true(DebugCommands.command_names().has("ranges") and DebugCommands.command_names().has("track"))
	_has(DebugCommands.help_text(), "track <id> | track [at] <x>,<y> | track off")


func test_marks_draw_in_chrome_accent_tokens() -> void:
	# Chrome accents are the tokens the style test keeps apart from every
	# operator and particle colour in every vision mode.
	for token: StringName in [DebugMarks.TOKEN_TRACK, DebugMarks.TOKEN_TRACK_END]:
		assert_true(UiStyle.has_token(token), "%s is a UiStyle token" % token)
		assert_true(UiStyle.CHROME_ACCENTS.has(token), "%s is a chrome accent" % token)
	assert_ne(DebugMarks.TOKEN_TRACK, DebugMarks.TOKEN_TRACK_END, "the end mark stands out from the path")
	assert_eq(DebugMarks.track_color(), UiStyle.color(DebugMarks.TOKEN_TRACK))
	assert_eq(DebugMarks.track_end_color(), UiStyle.color(DebugMarks.TOKEN_TRACK_END))


func test_marks_source_has_no_colour_literals() -> void:
	var text: String = FileAccess.get_file_as_string("res://src/debug/debug_marks.gd")
	assert_false(text.is_empty(), "debug_marks.gd reads")
	for literal: String in ["Color(\"", "Color.", "Color(0", "Color(1"]:
		assert_false(text.contains(literal), "no colour literal '%s' in debug_marks.gd" % literal)


func test_marks_stroke_scales_and_never_vanishes() -> void:
	var scale: float = UiStyle.font_scale()
	var extra: float = 1.0 if UiStyle.high_contrast() else 0.0
	assert_near(DebugMarks.stroke(3.0), 3.0 * scale + extra)
	assert_true(DebugMarks.stroke(0.1) >= 1.0, "a hairline is still 1 px")
	assert_true(DebugMarks.stroke(DebugMarks.WIDTH_TRACK) > DebugMarks.stroke(DebugMarks.WIDTH_RANGE_RING))
