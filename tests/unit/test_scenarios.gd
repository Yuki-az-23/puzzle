extends "res://tests/test_base.gd"
## Whole turns worked out BY HAND from spec section 15 and compared with the
## engine event by event: every event of every step, chaos after every step,
## and every score component.
##
## All scenarios use the 7x7 test level: the source is on [0, 3] and emits to
## the right; operators sit in row 3.

const OperatorBase := preload("res://src/operators/operator_base.gd")


# --- expected-event builders -------------------------------------------------

func _spawn(id: int, type: int, density: int, pos: Vector2i, dir: Vector2i, source_index: int = 0) -> Dictionary:
	return {
		"t": &"spawn", "id": id, "type": type, "density": density, "state": DRIFTING,
		"pos": pos, "dir": dir, "source_index": source_index,
	}


func _move(id: int, from: Vector2i, path: Array) -> Dictionary:
	return {"t": &"move", "id": id, "from": from, "to": path[path.size() - 1], "path": path}


func _snap(id: int, type: int, density: int, state: int, pos: Vector2i, dir: Vector2i, chain: Array) -> Dictionary:
	return {
		"id": id, "type": type, "density": density, "state": state, "pos": pos, "dir": dir,
		"chain": chain, "speed": 2 if state == EXCITED else 1, "source_index": 0,
	}


func _operate(pos: Vector2i, op: int, dir: Vector2i, kind: StringName, inputs: Array, removed: Array, outputs: Array, actions: Array) -> Dictionary:
	return {
		"t": &"operate", "pos": pos, "op": op, "dir": dir, "kind": kind, "inputs": inputs,
		"removed": removed, "outputs": outputs, "actions": actions,
	}


func _action(kind: StringName, inputs: Array, outputs: Array) -> Dictionary:
	return {"kind": kind, "inputs": inputs, "outputs": outputs}


func _merge_action(inputs: Array, output: int, discarded: int) -> Dictionary:
	return {"kind": &"merge", "inputs": inputs, "outputs": [output], "discarded": discarded}


func _collect(id: int, pos: Vector2i, zone_index: int, points: int, density: int, refined: bool, type: int) -> Dictionary:
	return {
		"t": &"collect", "id": id, "pos": pos, "zone_index": zone_index, "points": points,
		"density": density, "refined": refined, "type": type,
	}


func _lost(id: int, pos: Vector2i, reason: StringName) -> Dictionary:
	return {"t": &"lost", "id": id, "pos": pos, "reason": reason}


func _combo(name: String, id: StringName, multiplier: int, bonus: int, pos: Vector2i) -> Dictionary:
	return {"t": &"combo", "name": name, "id": id, "multiplier": multiplier, "bonus": bonus, "pos": pos}


func _entropy(chaos: float) -> Dictionary:
	return {"t": &"entropy", "chaos": chaos}


# --- comparison --------------------------------------------------------------

## Deep comparison that ignores Dictionary key order and array typing.
func _matches(actual: Variant, expected: Variant) -> bool:
	if typeof(actual) == TYPE_DICTIONARY and typeof(expected) == TYPE_DICTIONARY:
		var a: Dictionary = actual
		var e: Dictionary = expected
		if a.size() != e.size():
			return false
		for key: Variant in e:
			if not a.has(key) or not _matches(a[key], e[key]):
				return false
		return true
	if _is_array_like(typeof(actual)) and _is_array_like(typeof(expected)):
		var a_list: Array = Array(actual)
		var e_list: Array = Array(expected)
		if a_list.size() != e_list.size():
			return false
		for i: int in e_list.size():
			if not _matches(a_list[i], e_list[i]):
				return false
		return true
	return _same(actual, expected)


## Compares the whole event log with the hand-made one, step by step.
func _assert_log(result: TurnResult, expected: Array) -> void:
	assert_eq(result.steps.size(), expected.size(), "number of steps (spawn step + cascade steps)")
	assert_eq(result.step_count, expected.size() - 1, "step_count")
	for step_index: int in mini(result.steps.size(), expected.size()):
		var actual_step: Array = result.steps[step_index]
		var expected_step: Array = expected[step_index]
		assert_eq(actual_step.size(), expected_step.size(), "events in step %d: %s" % [step_index, str(actual_step)])
		for i: int in mini(actual_step.size(), expected_step.size()):
			if _matches(actual_step[i], expected_step[i]):
				assert_true(true)
			else:
				fail("step %d event %d:\n         expected %s\n         but got  %s" % [
					step_index, i, str(expected_step[i]), str(actual_step[i]),
				])


func _play(overrides: Dictionary, ops: Array) -> GameSession:
	var session: GameSession = make_session(overrides)
	for op: Array in ops:
		var op_type: int = op[0]
		var pos: Vector2i = op[1]
		var dir: Vector2i = op[2]
		if not session.place_operator(op_type, pos, dir):
			fail("could not place operator at %s" % str(pos))
	return session


# --- Scenario 1 --------------------------------------------------------------
# Three red density-1 particles -> Adder [2,3] -> Subtractor [4,3] -> collector
# [6,3]. Entropy on (start 50, zone 30-70). Stock: 2 Adders, 1 Subtractor.
#
# By hand:
#   pulse   3 emitted                         chaos 50 + 3x3      = 59
#   step 2  Adder merges 3 -> one Dense 3     2 absorbed, -2 each = 55
#   step 4  Subtractor: density 3 -> Refined  -2                  = 53
#           history "+ -" = Perfect Loop (x2, +50)
#   step 6  collected: 3 x 10 x 3 = 90 pts    -2                  = 51
#   score   90 x 2 + 50 = 230; perfect turn +100; level won; one Adder left in
#           stock +50; chaos 51 is 19 from either edge, no near-miss. Total 380.
func test_three_reds_through_adder_then_subtractor() -> void:
	var session: GameSession = _play({
		"sources": [source([0, 3], "red", "right", [3])],
		"collection_zones": [collector([6, 3], ["red"], 3)],
		"operators_available": {"adder": 2, "subtractor": 1},
		"entropy": entropy_dict(),
		"stars": {"1_star": 0, "2_star": 300, "3_star": 380},
	}, [[ADDER, Vector2i(2, 3), RIGHT], [SUBTRACTOR, Vector2i(4, 3), RIGHT]])
	var result: TurnResult = session.resolve_pulse()

	var merged: Dictionary = _snap(4, RED, 3, DENSE, Vector2i(2, 3), RIGHT, [ADDER])
	var refined: Dictionary = _snap(4, RED, 3, REFINED, Vector2i(4, 3), RIGHT, [ADDER, SUBTRACTOR])
	_assert_log(result, [
		[
			_spawn(1, RED, 1, Vector2i(0, 3), RIGHT), _spawn(2, RED, 1, Vector2i(0, 3), RIGHT),
			_spawn(3, RED, 1, Vector2i(0, 3), RIGHT), _entropy(59.0),
		],
		[
			_move(1, Vector2i(0, 3), [Vector2i(1, 3)]), _move(2, Vector2i(0, 3), [Vector2i(1, 3)]),
			_move(3, Vector2i(0, 3), [Vector2i(1, 3)]), _entropy(59.0),
		],
		[
			_move(1, Vector2i(1, 3), [Vector2i(2, 3)]), _move(2, Vector2i(1, 3), [Vector2i(2, 3)]),
			_move(3, Vector2i(1, 3), [Vector2i(2, 3)]),
			_operate(Vector2i(2, 3), ADDER, RIGHT, &"merge", [1, 2, 3], [1, 2, 3], [merged], [_merge_action([1, 2, 3], 4, 0)]),
			_entropy(55.0),
		],
		[_move(4, Vector2i(2, 3), [Vector2i(3, 3)]), _entropy(55.0)],
		[
			_move(4, Vector2i(3, 3), [Vector2i(4, 3)]),
			_operate(Vector2i(4, 3), SUBTRACTOR, RIGHT, &"refine", [4], [], [refined], [_action(&"refine", [4], [4])]),
			_combo("Perfect Loop", &"perfect_loop", 2, 50, Vector2i(4, 3)),
			_entropy(53.0),
		],
		[_move(4, Vector2i(4, 3), [Vector2i(5, 3)]), _entropy(53.0)],
		[
			_move(4, Vector2i(5, 3), [Vector2i(6, 3)]),
			_collect(4, Vector2i(6, 3), 0, 90, 3, true, RED),
			_entropy(51.0),
		],
	])

	assert_eq(result.emitted_count, 3)
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 0)
	assert_eq(result.collected_points, 90)
	assert_eq(result.multiplier, 2)
	assert_eq(result.combos, ["Perfect Loop"])
	assert_eq(result.combo_bonus, 50)
	assert_true(result.perfect)
	assert_eq(result.perfect_bonus, 100)
	assert_eq(result.efficiency_bonus, 50)
	assert_eq(result.near_miss_bonus, 0)
	assert_eq(result.score_gained, 380)
	assert_near(result.chaos_before, 50.0)
	assert_near(result.chaos_after, 51.0)
	assert_eq(result.zone_delivered, PackedInt32Array([3]))
	assert_false(result.timed_out)
	assert_eq(result.outcome, &"win")
	assert_eq(result.stars, 3)
	assert_eq(session.score, 380)
	assert_near(session.chaos, 51.0)
	assert_eq(session.stars, 3)
	assert_eq(session.zone_delivered(0), 3)


# --- Scenario 2 --------------------------------------------------------------
# One blue density-7 particle -> Multiplier [2,3] facing right -> Subtractor
# [5,3] facing DOWN -> collector [5,6]. Entropy on (start 50, zone 48-70).
#
# By hand:
#   pulse   1 emitted                                        50 + 3 = 53
#   step 2  Multiplier: N = max(2, ceil(7/3)) = 3 -> 3, 2, 2 Excited
#           2 extra particles, +4 each                              = 61
#   step 3  Excited: two cells, [3,3] then [4,3]
#   step 4  Excited stop early on the Subtractor at [5,3] (one cell).
#           density 3 -> Refined 3 (-2); the two density 2 shatter (-3 each)
#           61 - 2 - 3 - 3                                          = 53
#           history "* -" = Quantum Collapse (x2, +75), once for the group
#   step 5-7 the Refined particle is no longer Excited: one cell per step
#           down to [5,6]; collected 3 x 10 x 3 = 90 pts, -2        = 51
#   score   90 x 2 + 75 = 255; perfect +100 (a shatter is not a loss);
#           no operator left in stock; chaos 51 is 3 above the lower
#           edge 48: near-miss +200. Total 555.
func test_density_seven_through_multiplier_then_subtractor() -> void:
	var session: GameSession = _play({
		"sources": [source([0, 3], "blue", "right", [1], 7)],
		"collection_zones": [collector([5, 6], ["blue"], 3)],
		"operators_available": {"multiplier": 1, "subtractor": 1},
		"entropy": entropy_dict({"equilibrium_min": 48}),
		"stars": {"1_star": 0, "2_star": 300, "3_star": 555},
	}, [[MULTIPLIER, Vector2i(2, 3), RIGHT], [SUBTRACTOR, Vector2i(5, 3), DOWN]])
	var result: TurnResult = session.resolve_pulse()

	var at_multiplier: Vector2i = Vector2i(2, 3)
	var at_subtractor: Vector2i = Vector2i(5, 3)
	var hop: Array = [Vector2i(3, 3), Vector2i(4, 3)]
	_assert_log(result, [
		[_spawn(1, BLUE, 7, Vector2i(0, 3), RIGHT), _entropy(53.0)],
		[_move(1, Vector2i(0, 3), [Vector2i(1, 3)]), _entropy(53.0)],
		[
			_move(1, Vector2i(1, 3), [at_multiplier]),
			_operate(at_multiplier, MULTIPLIER, RIGHT, &"duplicate", [1], [1], [
				_snap(2, BLUE, 3, EXCITED, at_multiplier, RIGHT, [MULTIPLIER]),
				_snap(3, BLUE, 2, EXCITED, at_multiplier, RIGHT, [MULTIPLIER]),
				_snap(4, BLUE, 2, EXCITED, at_multiplier, RIGHT, [MULTIPLIER]),
			], [_action(&"duplicate", [1], [2, 3, 4])]),
			_entropy(61.0),
		],
		[_move(2, at_multiplier, hop), _move(3, at_multiplier, hop), _move(4, at_multiplier, hop), _entropy(61.0)],
		[
			_move(2, Vector2i(4, 3), [at_subtractor]), _move(3, Vector2i(4, 3), [at_subtractor]),
			_move(4, Vector2i(4, 3), [at_subtractor]),
			_operate(at_subtractor, SUBTRACTOR, DOWN, &"refine", [2, 3, 4], [3, 4], [
				_snap(2, BLUE, 3, REFINED, at_subtractor, DOWN, [MULTIPLIER, SUBTRACTOR]),
			], [_action(&"refine", [2], [2]), _action(&"shatter", [3], []), _action(&"shatter", [4], [])]),
			_combo("Quantum Collapse", &"quantum_collapse", 2, 75, at_subtractor),
			_entropy(53.0),
		],
		[_move(2, at_subtractor, [Vector2i(5, 4)]), _entropy(53.0)],
		[_move(2, Vector2i(5, 4), [Vector2i(5, 5)]), _entropy(53.0)],
		[
			_move(2, Vector2i(5, 5), [Vector2i(5, 6)]),
			_collect(2, Vector2i(5, 6), 0, 90, 3, true, BLUE),
			_entropy(51.0),
		],
	])

	assert_eq(result.emitted_count, 1)
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 0, "shattered particles are not lost")
	assert_eq(result.collected_points, 90)
	assert_eq(result.multiplier, 2)
	assert_eq(result.combo_ids, [&"quantum_collapse"])
	assert_eq(result.combo_bonus, 75)
	assert_true(result.perfect)
	assert_eq(result.efficiency_bonus, 0)
	assert_eq(result.near_miss_bonus, 200)
	assert_eq(result.score_gained, 555)
	assert_near(result.chaos_after, 51.0)
	assert_eq(result.outcome, &"win")
	assert_eq(result.stars, 3)
	assert_eq(session.score, 555)


# --- Scenario 3 --------------------------------------------------------------
# One red density-5 particle -> Divider [1,3] -> Adder [3,3] -> Subtractor
# [4,3] -> collector [6,3] (accepts anything). Entropy on (start 50, 30-70).
#
# By hand:
#   pulse   1 emitted                                        50 + 3 = 53
#   step 1  Divider: N = ceil(5/2) = 3 -> red 2, BLUE 2 (odd index), red 1,
#           all Fragmented; 2 extra, +3 each                        = 59
#   step 3  Adder: the two reds merge (2 + 1 = Dense 3, history "/ +");
#           the lone blue only passes. 1 absorbed, -2               = 57
#   step 4  Subtractor: blue 2 shatters (-3), red 3 -> Refined 3 (-2) = 52
#           red history "/ + -" = Fragment-Gather-Resolve (x3, +150); the
#           blue's "/ -" is no combo
#   step 6  collected 3 x 10 x 3 = 90 pts, -2                       = 50
#   score   90 x 3 + 150 = 420; perfect +100; nothing left in stock; chaos 50
#           is not a near-miss. Total 520.
func test_density_five_through_divider_adder_subtractor() -> void:
	var session: GameSession = _play({
		"sources": [source([0, 3], "red", "right", [1], 5)],
		"collection_zones": [collector([6, 3], [], 3)],
		"operators_available": {"divider": 1, "adder": 1, "subtractor": 1},
		"entropy": entropy_dict(),
	}, [[DIVIDER, Vector2i(1, 3), RIGHT], [ADDER, Vector2i(3, 3), RIGHT], [SUBTRACTOR, Vector2i(4, 3), RIGHT]])
	var result: TurnResult = session.resolve_pulse()

	var at_divider: Vector2i = Vector2i(1, 3)
	var at_adder: Vector2i = Vector2i(3, 3)
	var at_subtractor: Vector2i = Vector2i(4, 3)
	_assert_log(result, [
		[_spawn(1, RED, 5, Vector2i(0, 3), RIGHT), _entropy(53.0)],
		[
			_move(1, Vector2i(0, 3), [at_divider]),
			_operate(at_divider, DIVIDER, RIGHT, &"fragment", [1], [1], [
				_snap(2, RED, 2, FRAGMENTED, at_divider, RIGHT, [DIVIDER]),
				_snap(3, BLUE, 2, FRAGMENTED, at_divider, RIGHT, [DIVIDER]),
				_snap(4, RED, 1, FRAGMENTED, at_divider, RIGHT, [DIVIDER]),
			], [_action(&"fragment", [1], [2, 3, 4])]),
			_entropy(59.0),
		],
		[
			_move(2, at_divider, [Vector2i(2, 3)]), _move(3, at_divider, [Vector2i(2, 3)]),
			_move(4, at_divider, [Vector2i(2, 3)]), _entropy(59.0),
		],
		[
			_move(2, Vector2i(2, 3), [at_adder]), _move(3, Vector2i(2, 3), [at_adder]),
			_move(4, Vector2i(2, 3), [at_adder]),
			_operate(at_adder, ADDER, RIGHT, &"merge", [2, 3, 4], [2, 4], [
				_snap(5, RED, 3, DENSE, at_adder, RIGHT, [DIVIDER, ADDER]),
				_snap(3, BLUE, 2, FRAGMENTED, at_adder, RIGHT, [DIVIDER]),
			], [_merge_action([2, 4], 5, 0), _action(&"pass", [3], [3])]),
			_entropy(57.0),
		],
		[
			_move(3, at_adder, [at_subtractor]), _move(5, at_adder, [at_subtractor]),
			_operate(at_subtractor, SUBTRACTOR, RIGHT, &"refine", [3, 5], [3], [
				_snap(5, RED, 3, REFINED, at_subtractor, RIGHT, [DIVIDER, ADDER, SUBTRACTOR]),
			], [_action(&"shatter", [3], []), _action(&"refine", [5], [5])]),
			_combo("Fragment-Gather-Resolve", &"fragment_gather_resolve", 3, 150, at_subtractor),
			_entropy(52.0),
		],
		[_move(5, at_subtractor, [Vector2i(5, 3)]), _entropy(52.0)],
		[
			_move(5, Vector2i(5, 3), [Vector2i(6, 3)]),
			_collect(5, Vector2i(6, 3), 0, 90, 3, true, RED),
			_entropy(50.0),
		],
	])

	assert_eq(result.collected_points, 90)
	assert_eq(result.multiplier, 3)
	assert_eq(result.combo_bonus, 150)
	assert_true(result.perfect)
	assert_eq(result.efficiency_bonus, 0)
	assert_eq(result.near_miss_bonus, 0)
	assert_eq(result.score_gained, 520)
	assert_near(result.chaos_after, 50.0)
	assert_eq(result.outcome, &"win")


# --- Scenario 4 --------------------------------------------------------------
# Two turns, no operators, no entropy gauge. Source A (red, density 2) at
# [0, 3] going right with wave [2, 1]; source B (blue) at [3, 0] going down
# with wave [1, 0]. One collector at [6, 3] that accepts only red, required 6.
#
# By hand:
#   turn 0  reds #1 #2 reach [6,3] on step 6: 2 x 20 = 40 pts, 4 density.
#           blue #3 goes down column 3 and leaves the grid below row 6 on
#           step 7 (first cell outside is [3,7]): lost. Not perfect. +40.
#   turn 1  ids restart at 1. One red: +20 pts, 6 of 6 density delivered,
#           nothing lost: perfect +100. The level is won; no stock, no gauge.
#           +120. Final score 160.
func test_two_turns_without_operators() -> void:
	var session: GameSession = _play({
		"sources": [source([0, 3], "red", "right", [2, 1], 2), source([3, 0], "blue", "down", [1, 0])],
		"collection_zones": [collector([6, 3], ["red"], 6)],
		"operators_available": {},
	}, [])
	var first: TurnResult = session.resolve_pulse()

	var first_log: Array = [[
		_spawn(1, RED, 2, Vector2i(0, 3), RIGHT), _spawn(2, RED, 2, Vector2i(0, 3), RIGHT),
		_spawn(3, BLUE, 1, Vector2i(3, 0), DOWN, 1),
	]]
	for step: int in range(1, 6):
		first_log.append([
			_move(1, Vector2i(step - 1, 3), [Vector2i(step, 3)]), _move(2, Vector2i(step - 1, 3), [Vector2i(step, 3)]),
			_move(3, Vector2i(3, step - 1), [Vector2i(3, step)]),
		])
	first_log.append([
		_move(1, Vector2i(5, 3), [Vector2i(6, 3)]), _move(2, Vector2i(5, 3), [Vector2i(6, 3)]),
		_move(3, Vector2i(3, 5), [Vector2i(3, 6)]),
		_collect(1, Vector2i(6, 3), 0, 20, 2, false, RED), _collect(2, Vector2i(6, 3), 0, 20, 2, false, RED),
	])
	first_log.append([_move(3, Vector2i(3, 6), [Vector2i(3, 7)]), _lost(3, Vector2i(3, 7), &"exit")])
	_assert_log(first, first_log)
	assert_eq(first.collected_count, 2)
	assert_eq(first.lost_count, 1)
	assert_false(first.perfect)
	assert_eq(first.score_gained, 40)
	assert_eq(first.outcome, &"")
	assert_eq(session.zone_delivered(0), 4)

	var second: TurnResult = session.resolve_pulse()
	var second_log: Array = [[_spawn(1, RED, 2, Vector2i(0, 3), RIGHT)]]
	for step: int in range(1, 6):
		second_log.append([_move(1, Vector2i(step - 1, 3), [Vector2i(step, 3)])])
	second_log.append([_move(1, Vector2i(5, 3), [Vector2i(6, 3)]), _collect(1, Vector2i(6, 3), 0, 20, 2, false, RED)])
	_assert_log(second, second_log)
	assert_eq(second.emitted_count, 1, "no particle survived turn 0 (15.1)")
	assert_true(second.perfect)
	assert_eq(second.score_gained, 120)
	assert_eq(second.efficiency_bonus, 0)
	assert_eq(second.near_miss_bonus, 0, "no near-miss without an entropy gauge")
	assert_eq(second.outcome, &"win")
	assert_eq(session.score, 160)
	assert_eq(session.scoring.turn_scores, [40, 120])
	assert_eq(session.zone_delivered(0), 6)


# --- 15.3: the 200-step cap, exactly at the boundary -------------------------

## A serpentine of Adders (lone particles are only turned) that is exactly
## `extra` cells longer than 192 moves: rows 0-11 of a 16x16 grid, then `extra`
## cells along row 12 to the collector.
func _serpentine(extra: int) -> GameSession:
	var session: GameSession = make_session({
		"grid_size": [16, 16],
		"sources": [source([0, 0], "red", "right", [1])],
		"collection_zones": [collector([extra, 12], ["red"], 1)],
		"operators_available": {"adder": 24},
		"entropy": entropy_dict(),
	})
	for row: int in 12:
		var right_to_left: bool = row % 2 == 1
		var end_x: int = 0 if right_to_left else 15
		# Turn down at the end of this row, then along the next row.
		if not session.place_operator(ADDER, Vector2i(end_x, row), DOWN):
			fail("could not place the turn at the end of row %d" % row)
		if not session.place_operator(ADDER, Vector2i(end_x, row + 1), RIGHT if right_to_left else LEFT):
			fail("could not place the turn at the start of row %d" % (row + 1))
	return session


func test_particle_collected_on_step_200_is_not_lost() -> void:
	var result: TurnResult = _serpentine(8).resolve_pulse()
	assert_eq(result.step_count, 200)
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 0)
	assert_false(result.timed_out)
	assert_near(result.chaos_after, 51.0)
	assert_eq(result.outcome, &"win")


func test_particle_still_moving_after_step_200_is_lost() -> void:
	var result: TurnResult = _serpentine(9).resolve_pulse()
	assert_eq(result.step_count, 200)
	assert_eq(result.collected_count, 0)
	assert_eq(result.lost_count, 1)
	assert_true(result.timed_out)
	var losts: Array[Dictionary] = events_of(result, &"lost")
	assert_eq(losts.size(), 1)
	assert_eq(losts[0]["reason"], &"timeout")
	assert_eq(losts[0]["pos"], Vector2i(8, 12), "one cell short of the collector")
	assert_near(result.chaos_after, 55.0)
	assert_eq(result.outcome, &"incomplete")
