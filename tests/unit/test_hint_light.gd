extends "res://tests/test_base.gd"
## The stream the hint's first press lights (HintPlanner, THE LIT STREAM;
## phone audit 2026-12-22, second round, faults 33-48-2 and F2): the whole
## stream, from its Emitter through every piece to its end, and the one the
## next press is about. Of the wave's moves one on a stream that runs now is
## named before any other; a piece that stands where none runs (or where its
## stream lies wholly under pieces) goes into one: that one is lit (fourth
## phone round, 24 December). Only where there is none of these either, the
## first press lights nothing and says what stands there.
##
## What a stream is, is worked out here a second time, from the event log
## alone (_streams_of()), and what the wave's moves are is asked of follow me
## (_moves_now()), so the planner is not checked against itself.

const HintFollower := preload("res://tests/hint_follower.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

const BROAD: int = HintPlanner.TIER_BROAD
const CELL: int = HintPlanner.TIER_CELL
## More hints than this in one wave means they go in circles.
const HINTS_MOST: int = 40


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## The streams that would run if `session` pulsed now, one for every Emitter
## that sends: {emitter: Vector2i, cells: {cell inside the grid: true}, ends:
## {cell: true} (where its particles are collected or lost)}.
func _streams_of(session: GameSession) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var preview: TurnResult = session.preview_pulse()
	var emitters: Dictionary[Vector2i, bool] = {}
	for spawn: Dictionary in preview.events_of(&"spawn"):
		emitters[spawn["pos"] as Vector2i] = true
	for emitter: Vector2i in emitters:
		var mine: Dictionary[int, bool] = {}
		var cells: Dictionary[Vector2i, bool] = {emitter: true}
		var ends: Dictionary[Vector2i, bool] = {}
		for event: Dictionary in preview.all_events():
			match StringName(event["t"]):
				&"spawn":
					if event["pos"] == emitter:
						mine[int(event["id"])] = true
				&"operate":
					for action: Dictionary in event["actions"]:
						var fed: bool = false
						for id: int in action["inputs"]:
							fed = fed or mine.has(id)
						if fed:
							for id: int in action["outputs"]:
								mine[id] = true
				&"move":
					if mine.has(int(event["id"])):
						for cell: Vector2i in event["path"]:
							if session.grid.in_bounds(cell):
								cells[cell] = true
				&"collect", &"lost":
					if mine.has(int(event["id"])):
						ends[event["pos"] as Vector2i] = true
		out.append({"emitter": emitter, "cells": cells, "ends": ends})
	return out


func _on_a_stream(streams: Array[Dictionary], cell: Vector2i) -> bool:
	for stream: Dictionary in streams:
		if (stream["cells"] as Dictionary).has(cell):
			return true
	return false


## The moves of the wave that can be made now: follow me's, but one onto a
## cell that another piece still has to leave.
func _moves_now(session: GameSession) -> Array[Dictionary]:
	var goal: Array[Dictionary] = HintPlanner.target_arrangement(session.level, session.turn_index)
	var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), goal, session)
	return steps.filter(func(step: Dictionary) -> bool:
		return not step["kind"] in [FollowPlan.KIND_MOVE, FollowPlan.KIND_PLACE] or not session.grid.has_operator(step["pos"]))


## What is wrong with the first press of `plan` on `session` ("" when
## nothing is): its light is one whole stream that crosses the cell of the
## second press, or, `into`, the one a move goes into; some of it can be seen;
## or there is none, and then no move of the wave lies on a stream or goes
## into one.
func _problem(plan: Dictionary, session: GameSession) -> String:
	var streams: Array[Dictionary] = _streams_of(session)
	var framed: Vector2i = HintPlanner.framed_cell(plan, CELL)
	var lit: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in plan["path"]["cells"] as Array:
		lit[cell] = true
	if not HintPlanner.has_stream(plan):
		for move: Dictionary in _moves_now(session):
			if _on_a_stream(streams, move["from"]) or _on_a_stream(streams, move["pos"]):
				return "no light, though the %s from %s to %s touches a stream" % [move["kind"], move["from"], move["pos"]]
		return ""
	var into: bool = plan["path"]["into"]
	if into and (plan["top"]["kind"] != HintPlanner.KIND_MOVE or not lit.has(plan["top"]["pos"] as Vector2i)):
		return "the %s to %s does not go into the lit stream" % [plan["top"]["kind"], plan["top"]["pos"]]
	if not into and not lit.has(framed):
		return "the %s at %s is not on the lit stream" % [plan["top"]["kind"], framed]
	if _free_cells(lit, session) == 0 and plan["top"]["kind"] == HintPlanner.KIND_MOVE and _on_a_stream(streams, plan["top"]["pos"]):
		return "nothing of the light over %s can be seen" % str(lit.keys())
	for stream: Dictionary in streams:
		var cells: Dictionary = stream["cells"]
		if cells.size() == lit.size() and cells.has_all(lit.keys()):
			return ""
	return "the light over %s is no whole stream" % str(lit.keys())


## How many of `cells` hold nothing: what shows of a light over them.
func _free_cells(cells: Dictionary, session: GameSession) -> int:
	return cells.keys().filter(func(cell: Vector2i) -> bool: return session.grid.is_free(cell)).size()


## The stored line of `n` played up to wave `wave` (from 1), which is open.
func _at_wave(n: int, wave: int) -> GameSession:
	var level: LevelData = LevelData.load_from_file(level_path(n))
	var session: GameSession = GameSession.create(level)
	for turn: int in wave - 1:
		session.apply_actions(level.solution_actions(turn))
		session.resolve_pulse()
		session.begin_plan()
	return session


# ----------------------------------------------------------------------------
# The shipped levels
# ----------------------------------------------------------------------------

## Every level, every wave of its stored line, every hint until the wave is
## ready: the piece or the cell of the second press lies on the stream of the
## first, or the first press lights none.
func test_the_second_press_is_on_the_stream_of_the_first() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var lit: int = 0
	var waves: int = 0
	for n: int in shipped_levels():
		var level: LevelData = LevelData.load_from_file(level_path(n))
		var session: GameSession = GameSession.create(level)
		while not session.is_finished:
			waves += 1
			for step: int in HINTS_MOST:
				var plan: Dictionary = HintPlanner.plan(session)
				if bool(plan["solved"]) or bool(plan["lost"]) or not bool(plan["ok"]):
					break
				var problem: String = _problem(plan, session)
				if not problem.is_empty():
					problems.append("L%d wave %d, hint %d: %s" % [n, session.turn_index + 1, step + 1, problem])
				lit += 1 if HintPlanner.has_stream(plan) else 0
				var refused: String = HintFollower.perform(session, plan["top"])
				if not refused.is_empty():
					problems.append("L%d wave %d, hint %d: %s" % [n, session.turn_index + 1, step + 1, refused])
					break
			session.resolve_pulse()
			if not session.is_finished:
				session.begin_plan()
	assert_true(waves > 150, "%d waves were walked" % waves)
	assert_true(lit > 200, "%d hints light a stream" % lit)
	assert_true(problems.is_empty(), "%d: %s" % [problems.size(), "; ".join(problems.slice(0, 12))])


## Levels 45 (wave 2) and 47 (wave 3): the first press lit the few pixels
## between the Emitter and the piece beside it.
func test_the_light_goes_on_behind_the_first_piece() -> void:
	for at: Array in [[45, 2], [47, 3]]:
		var session: GameSession = _at_wave(at[0], at[1])
		var plan: Dictionary = HintPlanner.plan(session)
		var where: String = "level %d, wave %d" % at
		assert_eq(HintPlanner.first_tier(plan), BROAD, where)
		var cells: Array = plan["path"]["cells"]
		assert_eq(session.grid.cell_kind(cells[0]), GameTypes.CellKind.SOURCE, "%s: it starts at an Emitter" % where)
		var pieces: int = 0
		for cell: Vector2i in cells:
			pieces += 1 if session.grid.has_operator(cell) else 0
		assert_true(pieces > 0 and cells.size() > 6, "%s: it goes on behind the pieces (%d cells, %d pieces)" % [where, cells.size(), pieces])
		var ends: Dictionary[Vector2i, bool] = {}
		for stream: Dictionary in _streams_of(session):
			if stream["emitter"] == cells[0]:
				ends.merge(stream["ends"] as Dictionary)
		if ends.is_empty():
			assert_true(session.grid.has_operator(cells[-1]) and plan["path"]["end"] == &"", "%s: its last piece takes every particle" % where)
		else:
			assert_true(ends.has(plan["path"]["end_cell"] as Vector2i), "%s: and ends where its particles end (%s)" % [where, plan["path"]["end_cell"]])


## Levels 60 (wave 1) and 53 (wave 4): the first press lit one stream, the
## second framed a cell no stream crosses.
func test_a_change_on_a_running_stream_is_named_first() -> void:
	for at: Array in [[60, 1], [53, 4]]:
		var session: GameSession = _at_wave(at[0], at[1])
		var plan: Dictionary = HintPlanner.plan(session)
		assert_true(_on_a_stream(_streams_of(session), plan["top"]["from"]), "level %d, wave %d: %s at %s" % [at[0], at[1], plan["top"]["kind"], plan["top"]["from"]])
		assert_eq(_problem(plan, session), "", "level %d, wave %d" % at)


## Fourth phone round: "Move the unused piece." stood over 23 waves with no
## light at all, and on level 40 (wave 3) the light lay under the Emitter, the
## Kin and the Tide beside it.
func test_an_idle_piece_goes_into_the_lit_stream() -> void:
	for at: Array in [[12, 2], [23, 2], [40, 3], [51, 2], [58, 2]]:
		var session: GameSession = _at_wave(at[0], at[1])
		var plan: Dictionary = HintPlanner.plan(session)
		var where: String = "level %d, wave %d" % at
		assert_eq(plan["top"]["kind"], HintPlanner.KIND_MOVE, where)
		assert_true(plan["path"]["into"], "%s: the light is where it goes to" % where)
		assert_true((plan["path"]["cells"] as Array).has(plan["top"]["pos"]), "%s: over the cell it goes to" % where)
		assert_eq(HintPlanner.framed_cell(plan, CELL), plan["top"]["from"], "%s: the second press frames the piece" % where)
		var idle: bool = not _on_a_stream(_streams_of(session), plan["top"]["from"])
		assert_eq(idle, at[0] != 40, "%s: does a stream run where it stands" % where)
		assert_eq(_said(plan), ["A piece stands where no stream runs. Move it into the lit stream." if idle else "Hint: move a piece into the lit stream.",
			"Move a piece into the lit stream.", "Change this stream."], where)


## Level 34, wave 3: the board of wave 2 wins as it stands, for fewer points.
## Nowhere else in the stored lines, and never before the last wave.
func test_the_plan_knows_a_board_that_wins_already() -> void:
	var found: PackedStringArray = PackedStringArray()
	for n: int in shipped_levels():
		var session: GameSession = _at_wave(n, 1)
		while not session.is_finished:
			var plan: Dictionary = HintPlanner.plan(session)
			var wins: bool = session.would_win(session.preview_pulse())
			assert_eq(bool(plan["wins"]), wins and not bool(plan["solved"]), "level %d, wave %d" % [n, session.turn_index + 1])
			if bool(plan["wins"]):
				found.append("%d/%d" % [n, session.turn_index + 1])
			session.apply_actions(session.solution_actions_for_current_turn())
			assert_false(bool(HintPlanner.plan(session)["wins"]), "level %d, wave %d: the stored board is ready, not less" % [n, session.turn_index + 1])
			session.resolve_pulse()
			if not session.is_finished:
				session.begin_plan()
	assert_eq(found, PackedStringArray(["34/3"]))


# ----------------------------------------------------------------------------
# The rule by hand
# ----------------------------------------------------------------------------

## One wave through a Kin to the Observer, but the Kin faces the wrong way; a
## second Kin stands in a lane where nothing runs, one more than the wave
## needs, and leaving it there costs a point bonus.
func _idle_session() -> GameSession:
	var level: LevelData = make_level({
		"sources": [source([0, 1], "red", "right", [2])],
		"collection_zones": [collector([3, 4], ["red"], 2)],
		"operators_available": {"adder": 2},
		"turns": 1,
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 1], "dir": "down"}]}],
	})
	assert_true(level.is_valid() and level.has_solution, "the level loads: %s" % str(level.errors))
	var session: GameSession = GameSession.create(level)
	assert_true(session.place_operator(ADDER, Vector2i(3, 1), RIGHT), "the Kin on the stream")
	assert_true(session.place_operator(ADDER, Vector2i(5, 5), RIGHT), "a Kin in an empty lane")
	return session


## The change on the stream first, whatever the idle piece would gain; then
## the idle piece alone is left, and nothing is lit for it.
func test_an_idle_piece_comes_last_and_without_a_light() -> void:
	var session: GameSession = _idle_session()
	var plan: Dictionary = HintPlanner.plan(session)
	assert_eq([plan["top"]["kind"], plan["top"]["from"]], [HintPlanner.KIND_ROTATE, Vector2i(3, 1)], "the piece on the stream first")
	assert_true(HintPlanner.has_stream(plan), "its stream is lit")
	assert_true(session.rotate_operator(Vector2i(3, 1), DOWN))
	plan = HintPlanner.plan(session)
	assert_false(bool(plan["solved"]), "the idle Kin is still too many")
	assert_eq([plan["top"]["kind"], plan["top"]["from"]], [HintPlanner.KIND_REMOVE, Vector2i(5, 5)], "now the idle one")
	assert_false(HintPlanner.has_stream(plan), "no stream runs there: none is lit")
	assert_true((plan["path"]["cells"] as Array).is_empty())


## A stream that a Prism splits is lit with all its arms, and one that joins
## another in a Kin goes on behind it.
func test_the_light_has_every_arm() -> void:
	var level: LevelData = make_level({
		"grid_size": [7, 7],
		"sources": [source([0, 3], "red", "right", [1], 4)],
		"collection_zones": [collector([3, 0], ["red"], 9), collector([3, 6], ["red"], 9)],
		"operators_available": {"divider": 1, "adder": 1},
		"turns": 1,
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "divider", "pos": [3, 3], "dir": "right"}, {"op": "place", "type": "adder", "pos": [5, 3], "dir": "right"}]}],
	})
	assert_true(level.is_valid(), str(level.errors))
	var session: GameSession = GameSession.create(level)
	assert_true(session.place_operator(DIVIDER, Vector2i(3, 3), RIGHT))
	var path: Dictionary = HintPlanner.lit_path(session.preview_pulse(), Vector2i(3, 3), session)
	var stream: Dictionary = _streams_of(session)[0]
	assert_eq((path["cells"] as Array).size(), (stream["cells"] as Dictionary).size(), "every cell once (%s)" % str(path["cells"]))
	assert_true((stream["cells"] as Dictionary).has_all(path["cells"] as Array))
	# Every cell is reached by a link from one that was reached before it.
	var reached: Dictionary[Vector2i, bool] = {(path["cells"] as Array)[0] as Vector2i: true}
	for link: Array in path["links"] as Array:
		assert_true(reached.has(link[0] as Vector2i), "the link %s starts on the stream" % str(link))
		assert_eq(absi(link[0].x - link[1].x) + absi(link[0].y - link[1].y), 1, "to a neighbour")
		reached[link[1] as Vector2i] = true
	assert_true(reached.has_all(path["cells"] as Array), "every cell is joined")


# ----------------------------------------------------------------------------
# The words
# ----------------------------------------------------------------------------

func _said(plan: Dictionary, about: Dictionary = {}) -> Array:
	var words: Dictionary = HintPlanner.words(plan, BROAD, about)
	return [words["long"], words["short"], words["tiny"]]


## With no stream to light the first press says what stands there, and what
## to do with it; the level's own text still comes before it.
func test_without_a_light_the_first_press_says_what_to_do() -> void:
	var plan: Dictionary = HintPlanner.empty_plan()
	plan["ok"] = true
	plan["target_score"] = 100
	plan["distance"] = 90
	var top: Dictionary = {"kind": HintPlanner.KIND_REMOVE, "type": ADDER, "pos": Vector2i(1, 1), "dir": Vector2i.ZERO,
		"from": Vector2i(1, 1), "current_type": ADDER, "have_dir": UP, "gain": 0, "measured": false, "order": 1}
	plan["corrections"] = [top]
	plan["top"] = top
	assert_eq(HintPlanner.first_tier(plan), BROAD, "far from the goal it is a press of its own, light or not")
	assert_eq(_said(plan), ["A piece stands where no stream runs. Take it away.", "Take the unused piece away.", "Take one piece away."])
	top["kind"] = HintPlanner.KIND_MOVE
	assert_eq(_said(plan), ["A piece stands where no stream runs. Move it.", "Move the unused piece.", "Move one piece."])
	for kind: StringName in [HintPlanner.KIND_ROTATE, HintPlanner.KIND_REPLACE]:
		top["kind"] = kind
		assert_eq(_said(plan), ["A piece stands where no stream runs. Change it.", "Change the unused piece.", "Change one piece."], str(kind))
	top["kind"] = HintPlanner.KIND_PLACE
	assert_eq(_said(plan), ["Hint: put a piece where no stream runs yet.", "Put a piece where no stream runs yet.", "Put a piece."])
	assert_eq(_said(plan, {"text": "Turn both streams."})[0], "Turn both streams.")
	assert_true(HintPlanner.describe(plan, BROAD).ends_with("Put a piece where no stream runs yet."), HintPlanner.describe(plan, BROAD))


## The hint says "piece": the word operator is in none of its sentences.
func test_no_sentence_of_the_hint_says_operator() -> void:
	var names: PackedStringArray = PackedStringArray()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		names.append(Names.signed(op_type))
	var plan: Dictionary = HintPlanner.empty_plan()
	plan["ok"] = true
	for kind: StringName in HintPlanner.KIND_ORDER:
		for lit: bool in [true, false]:
			for only: int in [-1, ADDER]:
				for from: Vector2i in [Vector2i(1, 1), Vector2i(1, 2)]:
					plan["top"] = {"kind": kind, "type": ADDER, "pos": Vector2i(1, 1), "dir": Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT,
						"from": from if kind == HintPlanner.KIND_MOVE else Vector2i(1, 1), "current_type": SUBTRACTOR, "have_dir": UP, "gain": 0, "measured": false, "order": 1}
					plan["path"]["cells"] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2)] if lit else []
					for tier: int in [BROAD, CELL, HintPlanner.TIER_EXACT]:
						var words: Dictionary = HintPlanner.words(plan, tier, {"names": names, "only": only})
						for form: String in [words["long"], words["short"], words["tiny"], HintPlanner.describe(plan, tier)]:
							assert_false(form.to_lower().contains("operator"), "%s, tier %d: '%s'" % [kind, tier, form])
							assert_false(form.is_empty(), "%s, tier %d" % [kind, tier])
