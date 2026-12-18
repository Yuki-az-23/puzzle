extends "res://tests/test_base.gd"
## tests/piece_prover.gd: the fewest-pieces proof (first-world design Part G)
## on hand-built small levels. The proof plays every layout of fewer pieces
## than the stored line's best that a particle can reach, by increasing count,
## and is proven only when none of them wins.

const PieceProver := preload("res://tests/piece_prover.gd")


## A place action in the solution format.
func _place(pos: Array, dir: String) -> Dictionary:
	return {"op": "place", "type": "adder", "pos": pos, "dir": dir}


## A one-wave Kin-only level that stars by pieces (no "stars": it is
## optional there). Default: level 1's board, 3x3, two Amplitude drop down
## column 0 from the Emitter at [0, 0]; the Observer at [2, 2] asks for 2.
## One Kin at [0, 2] facing right merges them and turns them into it.
func _pieces_level(overrides: Dictionary = {}) -> LevelData:
	var data: Dictionary = level_dict({
		"grid_size": [3, 3],
		"stars_by": "pieces",
		"operators_available": {"adder": 1},
		"sources": [source([0, 0], "red", "down", [2])],
		"collection_zones": [collector([2, 2], ["red"], 2)],
		"solution": [{"turn": 0, "actions": [_place([0, 2], "right")]}],
	})
	data.erase("stars")
	for key: Variant in overrides:
		data[key] = overrides[key]
	var level: LevelData = LevelData.from_dict(data)
	if not level.is_valid():
		fail("test level is invalid: %s" % str(level.errors))
	return level


## 3x3 with the Observer at [2, 0], top right: the stack must turn right on
## row 1 and up into column 2, so two Kins are the fewest ([0, 1] right,
## [2, 1] up). `actions` is the stored line.
func _two_turns(actions: Array, stock: int) -> LevelData:
	return _pieces_level({
		"operators_available": {"adder": stock},
		"collection_zones": [collector([2, 0], ["red"], 2)],
		"solution": [{"turn": 0, "actions": actions}],
	})


## 7x7: one Amplitude leaves [0, 0] to the right; the Observer at [0, 1] sits
## under the Emitter behind a Barrier at [1, 1], so it can only be entered
## from below: down, left, then up, three Kins at the fewest.
func _three_turns() -> LevelData:
	return _pieces_level({
		"grid_size": [7, 7],
		"operators_available": {"adder": 3},
		"sources": [source([0, 0], "red", "right", [1])],
		"collection_zones": [collector([0, 1], ["red"], 1)],
		"obstacles": [{"position": [1, 1], "type": "wall"}],
		"solution": [{"turn": 0, "actions": [_place([3, 0], "down"), _place([3, 2], "left"), _place([0, 2], "up")]}],
	})


## True when `actions` (solution format) win `level` in one pulse.
func _wins(level: LevelData, actions: Array) -> bool:
	var session: GameSession = GameSession.create(level)
	if not session.apply_actions(actions):
		return false
	session.resolve_pulse()
	return session.outcome == GameTypes.OUTCOME_WIN


func _assert_contract(proof: Dictionary) -> void:
	for key: String in ["best", "proven", "found", "searched", "ms", "counterexample", "timed_out", "why"]:
		assert_true(proof.has(key), "the proof has '%s': %s" % [key, str(proof)])


func test_best_one_on_a_three_by_three_is_proven() -> void:
	var level: LevelData = _pieces_level()
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	_assert_contract(proof)
	assert_eq(proof["best"], 1)
	assert_true(proof["proven"], str(proof))
	assert_false(proof["found"])
	assert_false(proof["timed_out"])
	assert_eq(proof["counterexample"], [])
	assert_eq(proof["why"], "")
	assert_eq(proof["searched"], 1, "best 1: only the empty board is fewer")


## The second Kin stands off the Emitter's own line, where only the first
## one sends the stack, and the search still finds every such pair. The
## pruning shows in the count: the empty board, then the 2 cells of the
## Emitter's line x 4 facings, not the 8 free cells x 4.
func test_best_two_is_proven_when_one_cannot_win() -> void:
	var level: LevelData = _two_turns([_place([0, 1], "right"), _place([2, 1], "up")], 2)
	assert_true(_wins(level, level.solution_actions(0)), "the stored line wins")
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 2)
	assert_true(proof["proven"], str(proof))
	assert_eq(proof["searched"], 9)
	assert_eq(proof["counterexample"], [])


func test_a_line_that_uses_two_where_one_wins_is_not_proven() -> void:
	# Level 1's board with a second Kin in stock and a stored line of two.
	var level: LevelData = _pieces_level({
		"operators_available": {"adder": 2},
		"solution": [{"turn": 0, "actions": [_place([0, 1], "right"), _place([2, 1], "down")]}],
	})
	assert_true(_wins(level, level.solution_actions(0)), "the stored line wins")
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 2)
	assert_false(proof["proven"])
	assert_true(proof["found"])
	assert_false(proof["timed_out"])
	assert_eq(proof["counterexample"], [_place([0, 2], "right")])
	assert_true(_wins(level, proof["counterexample"]), "the counterexample wins")
	assert_ne(proof["why"], "")


## A counterexample whose second piece is reached only through the first.
func test_a_counterexample_off_the_emitter_line_is_found() -> void:
	var level: LevelData = _two_turns([_place([0, 2], "right"), _place([1, 2], "up"), _place([1, 0], "right")], 3)
	assert_true(_wins(level, level.solution_actions(0)), "the stored line of three wins")
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 3)
	assert_false(proof["proven"])
	assert_eq(proof["counterexample"], [_place([0, 1], "right"), _place([2, 1], "up")])
	assert_true(_wins(level, proof["counterexample"]), "the counterexample wins")


func test_a_deadline_of_one_millisecond_times_out() -> void:
	var proof: Dictionary = PieceProver.prove_minimum(_three_turns(), 1)
	assert_eq(proof["best"], 3)
	assert_false(proof["proven"])
	assert_false(proof["found"])
	assert_true(proof["timed_out"])
	assert_eq(proof["counterexample"], [])
	assert_ne(proof["why"], "")


func test_best_three_on_seven_by_seven_is_proven_in_time() -> void:
	var level: LevelData = _three_turns()
	assert_true(_wins(level, level.solution_actions(0)), "the stored line wins")
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 3)
	assert_true(proof["proven"], str(proof))
	assert_false(proof["timed_out"])
	assert_true(int(proof["searched"]) > 25, "the pairs were searched: %d" % int(proof["searched"]))
	assert_true(int(proof["ms"]) < PieceProver.DEADLINE_MS, "%d ms" % int(proof["ms"]))


## Without a stored line the best is 0 and nothing would be searched, so
## the proof must not pass (every win would get fewer than 3 stars).
func test_no_stored_solution_is_not_proven() -> void:
	var level: LevelData = _pieces_level({"solution": null})
	assert_false(level.has_solution)
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 0)
	assert_false(proof["proven"])
	assert_false(proof["timed_out"])
	assert_eq(proof["searched"], 0)
	assert_true(str(proof["why"]).contains("no stored solution"), str(proof["why"]))


## The proof searches one arrangement: a level with more waves could be
## re-planned between them, so it is not proven there.
func test_more_than_one_wave_is_not_proven() -> void:
	var level: LevelData = _pieces_level({
		"sources": [source([0, 0], "red", "down", [1, 1])],
		"turns": 2,
	})
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_false(proof["proven"])
	assert_eq(proof["searched"], 0)
	assert_true(str(proof["why"]).contains("2 waves"), str(proof["why"]))


## An empty stored line (doing nothing wins, "allow_trivial") has best 0:
## nothing uses fewer, so it is proven with nothing to search.
func test_an_empty_stored_line_is_proven_with_nothing_to_search() -> void:
	var level: LevelData = _pieces_level({
		"collection_zones": [collector([0, 2], ["red"], 2)],
		"allow_trivial": true,
		"solution": [],
	})
	assert_true(level.has_solution)
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 0)
	assert_true(proof["proven"], str(proof))
	assert_eq(proof["searched"], 0)


func test_no_level_is_not_proven() -> void:
	var proof: Dictionary = PieceProver.prove_minimum(null, PieceProver.DEADLINE_MS)
	_assert_contract(proof)
	assert_false(proof["proven"])


# ----------------------------------------------------------------------------
# Every offered type, and the guard on the pruning
# ----------------------------------------------------------------------------

const ALL_TYPES: Dictionary = {"adder": 1, "subtractor": 1, "multiplier": 1, "divider": 1}


func _put(pos: Array, type: String, dir: String) -> Dictionary:
	return {"op": "place", "type": type, "pos": pos, "dir": dir}


## 3x3, all four types in stock (two Kins). Two Emitters send one Amplitude
## each along rows 0 and 2; the Observer in the centre asks for 2. The stored
## line turns both streams into it with two Kins. One Kin turns one stream
## (1 of 2) and Tide breaks a density-1 particle, but one Echo turns one
## stream AND doubles it: the only smaller winner is a type the stored line
## does not use.
func _echo_board(stock: Dictionary) -> LevelData:
	return _pieces_level({
		"operators_available": stock,
		"sources": [source([0, 0], "red", "right", [1]), source([0, 2], "red", "right", [1])],
		"collection_zones": [collector([1, 1], ["red"], 2)],
		"solution": [{"turn": 0, "actions": [_place([1, 0], "down"), _place([1, 2], "up")]}],
	})


## 3x3, all four types in stock: the stack of two drops from [0, 0] and the
## Observer at [2, 0] asks for 2, so the line turns right on row 1 and up into
## column 2. The fewest is 2 pieces of mixed types (only one Kin): Kin or Prism
## on [0, 1], then the other on [2, 1], a cell off the Emitter's own line. The
## stored line pads it with an unused Tide.
func _mixed_two_board() -> LevelData:
	return _pieces_level({
		"operators_available": ALL_TYPES,
		"collection_zones": [collector([2, 0], ["red"], 2)],
		"solution": [{"turn": 0, "actions": [
			_put([0, 1], "adder", "right"), _put([2, 1], "divider", "up"), _put([2, 2], "subtractor", "up"),
		]}],
	})


## 3x3, all four types in stock (two Kins): one Amplitude leaves [0, 0] to
## the right; the Observer at [0, 1] sits behind a Barrier at [1, 1], so it is
## entered only from below. Three routers (Kin or Prism; Tide breaks it, Echo
## doubles it past the need) are the fewest: proven.
func _mixed_three_board() -> LevelData:
	var stock: Dictionary = ALL_TYPES.duplicate()
	stock["adder"] = 2
	return _pieces_level({
		"operators_available": stock,
		"sources": [source([0, 0], "red", "right", [1])],
		"collection_zones": [collector([0, 1], ["red"], 1)],
		"obstacles": [{"position": [1, 1], "type": "wall"}],
		"solution": [{"turn": 0, "actions": [
			_put([2, 0], "adder", "down"), _put([2, 2], "divider", "left"), _put([0, 2], "adder", "up"),
		]}],
	})


## The fewest pieces that win, found WITHOUT the reach pruning: every layout
## of 0, 1, ... `below` - 1 pieces on every free cell, of every offered type
## within stock, in every facing. -1 when none of them wins.
func _brute_minimum(level: LevelData, below: int) -> int:
	var session: GameSession = GameSession.create(level)
	var free: Array[Vector2i] = []
	for y: int in level.grid_size.y:
		for x: int in level.grid_size.x:
			if session.grid.is_free(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	for count: int in below:
		if _brute_wins(session, level, free, count, 0, []):
			return count
	return -1


## True when some layout of exactly `count` pieces that extends `chosen`
## ([cell, type, facing index], cells after index `from`) wins.
func _brute_wins(session: GameSession, level: LevelData, free: Array[Vector2i], count: int, from: int, chosen: Array) -> bool:
	if chosen.size() == count:
		session.grid.clear_operators()
		for piece: Array in chosen:
			session.grid.place(int(piece[1]), piece[0], PieceProver.SlackAnalyzer.DIRS[int(piece[2])])
		return session.preview_pulse().outcome == GameTypes.OUTCOME_WIN
	for index: int in range(from, free.size()):
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			var placed: int = 0
			for piece: Array in chosen:
				if int(piece[1]) == op_type:
					placed += 1
			if placed >= level.stock_of(op_type):
				continue
			for dir_index: int in 4:
				chosen.append([free[index], op_type, dir_index])
				var won: bool = _brute_wins(session, level, free, count, index + 1, chosen)
				chosen.pop_back()
				if won:
					return true
	return false


## The multi-type search: the only smaller winner is an Echo, and the stored
## line uses Kins only. With Kins alone in stock the same board is proven.
func test_a_smaller_winner_of_another_type_is_found() -> void:
	var level: LevelData = _echo_board(ALL_TYPES.merged({"adder": 2}, true))
	assert_true(_wins(level, level.solution_actions(0)), "the stored line of two Kins wins")
	var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
	assert_eq(proof["best"], 2)
	assert_false(proof["proven"])
	assert_eq(proof["counterexample"], [_put([1, 0], "multiplier", "down")])
	assert_true(_wins(level, proof["counterexample"]), "the Echo wins")
	var kins_only: Dictionary = PieceProver.prove_minimum(_echo_board({"adder": 2}), PieceProver.DEADLINE_MS)
	assert_true(kins_only["proven"], "no single Kin wins: %s" % str(kins_only))


## SOUNDNESS GUARD. The pruning rests on two rules of the game: a particle
## meets a piece only by moving into its cell, and winning does not read the
## number of pieces. A future rule that broke either would make "proven"
## quietly wrong; then the prover and this unpruned search disagree on these
## mixed-type boards (same "proven", same fewest count).
func test_the_pruned_proof_agrees_with_an_unpruned_search() -> void:
	var boards: Dictionary = {
		"Echo board": _echo_board(ALL_TYPES.merged({"adder": 2}, true)),
		"mixed two": _mixed_two_board(),
		"mixed three": _mixed_three_board(),
	}
	var expected: Dictionary = {"Echo board": 1, "mixed two": 2, "mixed three": -1}
	for name: String in boards:
		var level: LevelData = boards[name]
		assert_true(_wins(level, level.solution_actions(0)), "%s: the stored line wins" % name)
		var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
		var brute: int = _brute_minimum(level, int(proof["best"]))
		assert_eq(brute, expected[name], "%s: the unpruned fewest" % name)
		assert_eq(proof["proven"], brute < 0, "%s: proven" % name)
		var counterexample: Array = proof["counterexample"]
		assert_eq(counterexample.size() if not bool(proof["proven"]) else -1, brute, "%s: the fewest count" % name)
		if not counterexample.is_empty():
			assert_true(_wins(level, counterexample), "%s: the counterexample wins" % name)
