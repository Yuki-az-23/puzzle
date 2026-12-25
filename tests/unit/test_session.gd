extends "res://tests/test_base.gd"
## GameSession: turn flow, scoring (15.5), entropy checks (15.6), winning
## (15.7), stock, previews, actions, debug helpers, waiting Observers (15.29).

const ScoreManager := preload("res://src/systems/score_manager.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const CascadeResolver := preload("res://src/systems/cascade_resolver.gd")
const SAMPLE_PATH: String = "res://src/levels/data/world_1/level_01.json"


## One red source at [0, 3] going right, collector at [6, 3] accepting anything.
## One Emitter, one Observer taking everything. Observers are judged exactly,
## so the Observer's `required` is what the waves deliver (sum of the waves
## times density) unless `extra` gives its own "collection_zones".
func _simple(waves: Array, extra: Dictionary = {}, density: int = 1) -> GameSession:
	var delivers: int = 0
	for count: int in waves:
		delivers += count * density
	var overrides: Dictionary = {
		"sources": [source([0, 3], "red", "right", waves, density)],
		"collection_zones": [collector([6, 3], [], maxi(delivers, 1))],
		"operators_available": {},
	}
	for key: Variant in extra:
		overrides[key] = extra[key]
	return make_session(overrides)


func _state_fingerprint(session: GameSession) -> String:
	var ops: Array = []
	for op: OperatorBase in session.operators_placed():
		ops.append(op.snapshot())
	return str([
		session.turn_index, session.phase, session.score, session.chaos, session.is_finished,
		session.outcome, session.stars, session.zone_progress(), session.combos_triggered,
		session.collected_total, session.lost_total, session.perfect_turns, ops,
		session.get_wave_preview(), session.scoring.turn_scores, session.operators_unused(),
	])


# --- Creation ----------------------------------------------------------------

func test_create_initial_state() -> void:
	var session: GameSession = _simple([1, 2, 3])
	assert_eq(session.turn_index, 0)
	assert_eq(session.turns_total, 3)
	assert_eq(session.phase, &"plan")
	assert_eq(session.score, 0)
	assert_false(session.is_finished)
	assert_eq(session.outcome, &"")
	assert_eq(session.stars, 0)
	assert_false(session.entropy_enabled)
	assert_near(session.chaos, 50.0)
	assert_eq(session.turns_remaining(), 3)
	assert_eq(session.operators_placed().size(), 0)
	assert_null(session.last_result)
	assert_not_null(session.grid)
	assert_eq(session.level.number, 1)


func test_create_rejects_invalid_level() -> void:
	expected_errors = 2
	var broken: LevelData = LevelData.from_dict(level_dict({"grid_size": [1, 1]}))
	assert_null(GameSession.create(broken))
	assert_null(GameSession.create(null))


# --- Operators and stock -----------------------------------------------------

func test_place_remove_rotate_move() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 2}})
	assert_true(session.can_place(ADDER, Vector2i(2, 2)))
	assert_true(session.place_operator(ADDER, Vector2i(2, 2), UP))
	assert_false(session.can_place(ADDER, Vector2i(2, 2)))
	assert_eq(session.get_operator(Vector2i(2, 2)).dir, UP)
	assert_eq(session.stock_remaining(ADDER), 1)

	assert_true(session.rotate_operator(Vector2i(2, 2)), "default rotates clockwise")
	assert_eq(session.get_operator(Vector2i(2, 2)).dir, RIGHT)
	assert_true(session.rotate_operator(Vector2i(2, 2)))
	assert_eq(session.get_operator(Vector2i(2, 2)).dir, DOWN)
	assert_true(session.rotate_operator(Vector2i(2, 2), UP), "explicit direction")
	assert_eq(session.get_operator(Vector2i(2, 2)).dir, UP)
	assert_false(session.rotate_operator(Vector2i(5, 5)))
	assert_false(session.rotate_operator(Vector2i(2, 2), Vector2i(3, 3)))

	assert_true(session.move_operator(Vector2i(2, 2), Vector2i(4, 4)))
	assert_null(session.get_operator(Vector2i(2, 2)))
	assert_eq(session.get_operator(Vector2i(4, 4)).dir, UP)
	assert_eq(session.stock_remaining(ADDER), 1, "moving does not use stock")
	assert_false(session.move_operator(Vector2i(4, 4), Vector2i(6, 3)), "collector")

	assert_true(session.remove_operator(Vector2i(4, 4)))
	assert_false(session.remove_operator(Vector2i(4, 4)))
	assert_eq(session.stock_remaining(ADDER), 2)


func test_stock_limits() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 1, "subtractor": 2}})
	assert_true(session.place_operator(ADDER, Vector2i(1, 1), UP))
	assert_false(session.place_operator(ADDER, Vector2i(2, 1), UP), "only one Adder")
	assert_false(session.can_place(ADDER, Vector2i(2, 1)))
	assert_eq(session.placement_problem(ADDER, Vector2i(2, 1)), "no Kin left in stock")
	assert_false(session.place_operator(MULTIPLIER, Vector2i(2, 1), UP), "none in stock")
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(2, 1), UP))
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(3, 1), UP))
	assert_false(session.place_operator(SUBTRACTOR, Vector2i(4, 1), UP))
	assert_eq(session.stock_remaining(ADDER), 0)
	assert_eq(session.stock_remaining(SUBTRACTOR), 0)
	assert_eq(session.operators_placed().size(), 3)
	assert_true(session.remove_operator(Vector2i(1, 1)))
	assert_true(session.place_operator(ADDER, Vector2i(5, 5), UP), "stock came back")


func test_operators_stay_between_turns() -> void:
	var session: GameSession = _simple([1, 1], {"operators_available": {"adder": 1}})
	session.place_operator(ADDER, Vector2i(3, 3), RIGHT)
	session.resolve_pulse()
	assert_not_null(session.get_operator(Vector2i(3, 3)))
	assert_eq(session.stock_remaining(ADDER), 0)


func test_operators_changed_signal() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 2}})
	var count: Array[int] = [0]
	session.operators_changed.connect(func() -> void: count[0] += 1)
	session.place_operator(ADDER, Vector2i(1, 1), UP)
	session.rotate_operator(Vector2i(1, 1))
	session.move_operator(Vector2i(1, 1), Vector2i(2, 2))
	session.remove_operator(Vector2i(2, 2))
	assert_eq(count[0], 4)
	session.place_operator(ADDER, Vector2i(6, 3), UP)
	session.remove_operator(Vector2i(5, 5))
	assert_eq(count[0], 4, "failed edits emit nothing")


# --- Phases ------------------------------------------------------------------

func test_phase_flow_and_locking() -> void:
	var session: GameSession = _simple([1, 1, 1], {"operators_available": {"adder": 3}})
	var phases: Array[StringName] = []
	session.phase_changed.connect(func(p: StringName) -> void: phases.append(p))
	session.place_operator(ADDER, Vector2i(1, 1), UP)
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.turn, 0)
	assert_eq(session.phase, &"resolved")
	assert_eq(session.turn_index, 1, "turn_index is the upcoming turn")
	# Locked while the UI replays the cascade.
	assert_false(session.place_operator(ADDER, Vector2i(2, 2), UP))
	assert_false(session.remove_operator(Vector2i(1, 1)))
	assert_false(session.rotate_operator(Vector2i(1, 1)))
	assert_false(session.move_operator(Vector2i(1, 1), Vector2i(2, 2)))
	assert_false(session.can_place(ADDER, Vector2i(2, 2)))
	assert_true(session.begin_plan())
	assert_false(session.begin_plan(), "already planning")
	assert_eq(session.phase, &"plan")
	assert_true(session.place_operator(ADDER, Vector2i(2, 2), UP))
	# resolve_pulse() from "resolved" continues without an explicit begin_plan().
	session.resolve_pulse()
	assert_eq(session.phase, &"resolved")
	session.resolve_pulse()
	assert_eq(session.phase, &"ended")
	assert_eq(session.turn_index, 3)
	assert_eq(phases, [&"resolved", &"plan", &"resolved", &"plan", &"ended"])


func test_codes_are_locked_outside_the_plan_phase() -> void:
	var session: GameSession = _simple([1, 1], {"operators_available": {"adder": 2}})
	assert_true(session.place_operator(ADDER, Vector2i(1, 1), UP))
	# Planning: the grid's answer.
	assert_eq(session.placement_code(ADDER, Vector2i(2, 2)), &"")
	assert_eq(session.placement_code(ADDER, Vector2i(1, 1)), &"occupied")
	assert_eq(session.placement_code(ADDER, Vector2i(0, 3)), &"blocked")
	assert_eq(session.placement_code(MULTIPLIER, Vector2i(2, 2)), &"no_stock")
	assert_eq(session.move_code(Vector2i(1, 1), Vector2i(2, 2)), &"")
	assert_eq(session.move_code(Vector2i(2, 2), Vector2i(1, 1)), &"no_operator")
	assert_eq(session.move_code(Vector2i(1, 1), Vector2i(9, 9)), &"outside")
	# Resolved (the replay): locked, whatever the cell.
	session.resolve_pulse()
	assert_eq(session.phase, &"resolved")
	assert_eq(session.placement_code(ADDER, Vector2i(2, 2)), GameSession.CODE_LOCKED)
	assert_eq(session.placement_code(ADDER, Vector2i(2, 2)), &"locked")
	assert_eq(session.placement_code(ADDER, Vector2i(1, 1)), &"locked")
	assert_eq(session.placement_code(99, Vector2i(9, 9)), &"locked")
	assert_eq(session.move_code(Vector2i(1, 1), Vector2i(2, 2)), &"locked")
	assert_eq(session.move_code(Vector2i(2, 2), Vector2i(1, 1)), &"locked")
	assert_false(session.can_place(ADDER, Vector2i(2, 2)))
	# Planning again: the grid's answer again.
	assert_true(session.begin_plan())
	assert_eq(session.placement_code(ADDER, Vector2i(2, 2)), &"")
	assert_eq(session.move_code(Vector2i(1, 1), Vector2i(2, 2)), &"")
	# Ended: locked.
	session.resolve_pulse()
	assert_eq(session.phase, &"ended")
	assert_eq(session.placement_code(ADDER, Vector2i(2, 2)), &"locked")
	assert_eq(session.move_code(Vector2i(1, 1), Vector2i(2, 2)), &"locked")


func test_level_lasts_exactly_turns_turns() -> void:
	var session: GameSession = _simple([1, 1, 1])
	for expected_turn: int in 3:
		assert_false(session.is_finished)
		var result: TurnResult = session.resolve_pulse()
		assert_eq(result.turn, expected_turn)
	assert_true(session.is_finished)
	assert_eq(session.phase, &"ended")
	assert_eq(session.turns_remaining(), 0)
	assert_null(session.resolve_pulse(), "no more turns")
	assert_null(session.preview_pulse())
	assert_false(session.begin_plan())
	assert_false(session.place_operator(ADDER, Vector2i(1, 1), UP), "nothing can change after the end")
	assert_eq(session.get_wave_preview().size(), 0)


func test_turn_resolved_and_ended_signals() -> void:
	var session: GameSession = _simple([1, 1])
	var log: Array = []
	session.turn_resolved.connect(func(r: RefCounted) -> void: log.append(r))
	session.ended.connect(func(o: StringName) -> void: log.append(o))
	var first: TurnResult = session.resolve_pulse()
	assert_eq(log.size(), 1)
	assert_true(log[0] == first)
	var second: TurnResult = session.resolve_pulse()
	assert_eq(log.size(), 3)
	assert_true(log[1] == second)
	assert_eq(log[2], &"win")
	assert_true(session.last_result == second)


# --- Wave preview ------------------------------------------------------------

func test_wave_preview() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [2, 0], 4), source([3, 0], "blue", "down", [1, 5])],
		"collection_zones": [collector([6, 3], ["red"], 8)],
	})
	var preview: Array[Dictionary] = session.get_wave_preview()
	assert_eq(preview.size(), 2)
	assert_eq(preview[0], {"source_index": 0, "type": RED, "count": 2, "density": 4, "pos": Vector2i(0, 3), "dir": RIGHT})
	assert_eq(preview[1], {"source_index": 1, "type": BLUE, "count": 1, "density": 1, "pos": Vector2i(3, 0), "dir": DOWN})
	session.resolve_pulse()
	preview = session.get_wave_preview()
	assert_eq(preview.size(), 1, "sources that emit nothing are skipped")
	assert_eq(preview[0]["source_index"], 1)
	assert_eq(preview[0]["count"], 5)
	assert_eq(session.get_wave_preview(true).size(), 2, "include_empty lists every source")
	assert_eq(session.get_wave_preview(true)[0]["count"], 0)


# --- Scoring (15.5) ----------------------------------------------------------

func test_collected_particle_scores_density_times_ten() -> void:
	# Two turns so the first one has no end-of-level effects.
	var session: GameSession = _simple([1, 1], {}, 7)
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.collected_points, 70)
	assert_eq(result.multiplier, 1)
	assert_true(result.perfect)
	assert_eq(result.perfect_bonus, 100)
	assert_eq(result.score_gained, 170)
	assert_eq(result.score_after, 170)
	assert_eq(session.score, 170)
	assert_eq(result.outcome, &"")
	assert_eq(result.efficiency_bonus, 0)


func test_refined_particles_score_triple() -> void:
	var session: GameSession = _simple([1, 1], {"operators_available": {"subtractor": 1}}, 4)
	session.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT)
	var result: TurnResult = session.resolve_pulse()
	var collect: Dictionary = events_of(result, &"collect")[0]
	assert_eq(collect["refined"], true)
	assert_eq(collect["points"], 120)
	assert_eq(result.score_gained, 220)


func test_perfect_turn_needs_a_collection_and_no_losses() -> void:
	# Half the wave is lost: red is collected, blue is rejected.
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [1, 1]), source([0, 5], "blue", "right", [1, 0])],
		"collection_zones": [collector([6, 3], ["red"]), collector([6, 5], ["red"])],
	})
	var mixed: TurnResult = session.resolve_pulse()
	assert_eq(mixed.collected_count, 1)
	assert_eq(mixed.lost_count, 1)
	assert_false(mixed.perfect)
	assert_eq(mixed.score_gained, 10)
	var clean: TurnResult = session.resolve_pulse()
	assert_true(clean.perfect)
	assert_eq(session.perfect_turns, 1)
	assert_eq(session.collected_total, 2)
	assert_eq(session.lost_total, 1)

	var nothing: GameSession = _simple([0, 1])
	assert_false(nothing.resolve_pulse().perfect, "nothing collected is not perfect")


func test_perfect_turn_needs_equilibrium_when_entropy_is_enabled() -> void:
	var outside: GameSession = _simple([1, 1], {"entropy": entropy_dict({"start": 80})})
	var result: TurnResult = outside.resolve_pulse()
	assert_near(result.chaos_after, 81.0)
	assert_false(result.perfect, "chaos 81 is outside 30-70")
	assert_eq(result.score_gained, 10)
	var inside: GameSession = _simple([1, 1], {"entropy": entropy_dict({"start": 50})})
	assert_true(inside.resolve_pulse().perfect)


func test_efficiency_bonus_for_unused_operators() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 2, "subtractor": 1, "divider": 4}})
	session.place_operator(ADDER, Vector2i(3, 3), RIGHT)
	assert_eq(session.operators_unused(), 6)
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.outcome, &"win")
	assert_eq(result.efficiency_bonus, 300, "6 unused x 50")
	assert_eq(result.near_miss_bonus, 0, "no near-miss without entropy")
	assert_eq(result.score_gained, 10 + 100 + 300)
	assert_eq(session.score, 410)


func test_efficiency_bonus_only_on_a_win() -> void:
	var session: GameSession = _simple([1], {
		"operators_available": {"adder": 5},
		"collection_zones": [collector([6, 3], [], 9)],
	})
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.outcome, &"incomplete")
	assert_eq(result.efficiency_bonus, 0)
	assert_eq(result.score_gained, 110)


func test_efficiency_counts_the_stock_at_the_end_of_the_level() -> void:
	# 15.5 read literally: "+50 per operator left in stock" at the end of the
	# level. Two Adders were used on turn 0; one is back in stock for the final
	# pulse, so two of the three are left in stock when the level ends.
	var session: GameSession = _simple([1, 1], {"operators_available": {"adder": 3}})
	session.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	session.place_operator(ADDER, Vector2i(4, 3), RIGHT)
	assert_eq(session.operators_unused(), 1)
	var first: TurnResult = session.resolve_pulse()
	assert_eq(first.efficiency_bonus, 0, "the bonus is paid once, at the end of the level")
	session.begin_plan()
	assert_true(session.remove_operator(Vector2i(4, 3)))
	assert_eq(session.stock_remaining(ADDER), 2)
	assert_eq(session.operators_unused(), 2)
	var last: TurnResult = session.resolve_pulse()
	assert_eq(last.outcome, &"win")
	assert_eq(last.efficiency_bonus, 100)
	assert_eq(last.score_gained, 10 + 100 + 100)
	assert_eq(session.get_summary()["operators_unused"], 2)
	assert_eq(session.get_summary()["efficiency_bonus"], 100)


func test_efficiency_sums_every_operator_type() -> void:
	var stock: Dictionary = {"adder": 2, "subtractor": 3, "multiplier": 1, "divider": 4}
	var session: GameSession = _simple([1], {"operators_available": stock})
	session.place_operator(SUBTRACTOR, Vector2i(1, 1), UP)
	session.place_operator(DIVIDER, Vector2i(2, 1), UP)
	session.place_operator(DIVIDER, Vector2i(3, 1), UP)
	assert_eq(session.operators_unused(), 2 + 2 + 1 + 2)
	assert_eq(session.resolve_pulse().efficiency_bonus, 350)


func test_near_miss_bonus() -> void:
	# One particle collected: chaos +3 -2 = +1.
	var near_top: GameSession = _simple([1], {"entropy": entropy_dict({"start": 64})})
	var result: TurnResult = near_top.resolve_pulse()
	assert_near(result.chaos_after, 65.0)
	assert_eq(result.outcome, &"win")
	assert_eq(result.near_miss_bonus, 200, "65 is within 5 of the upper edge 70")
	assert_eq(result.score_gained, 10 + 100 + 200)

	var near_bottom: GameSession = _simple([1], {"entropy": entropy_dict({"start": 31})})
	assert_eq(near_bottom.resolve_pulse().near_miss_bonus, 200, "32 is within 5 of the lower edge 30")

	var middle: GameSession = _simple([1], {"entropy": entropy_dict({"start": 50})})
	assert_eq(middle.resolve_pulse().near_miss_bonus, 0)

	var just_outside: GameSession = _simple([1], {"entropy": entropy_dict({"start": 63})})
	assert_eq(just_outside.resolve_pulse().near_miss_bonus, 0, "64 is 6 away from the edge")


func test_stars() -> void:
	var stars: Dictionary = {"1_star": 50, "2_star": 110, "3_star": 300}
	var two: GameSession = _simple([1], {"stars": stars})
	var result: TurnResult = two.resolve_pulse()
	assert_eq(two.score, 110)
	assert_eq(two.stars, 2)
	assert_eq(result.stars, 2)

	var three: GameSession = _simple([1], {"stars": stars}, 9)
	three.resolve_pulse()
	assert_eq(three.score, 190)
	assert_eq(three.stars, 2)

	var one: GameSession = _simple([1], {"stars": {"1_star": 500, "2_star": 600, "3_star": 700}})
	one.resolve_pulse()
	assert_eq(one.outcome, &"win")
	assert_eq(one.stars, 1, "a win is at least 1 star even below the 1_star score")

	var top: GameSession = _simple([1], {"stars": {"1_star": 0, "2_star": 50, "3_star": 110}})
	top.resolve_pulse()
	assert_eq(top.stars, 3)

	var failed: GameSession = _simple([1], {"stars": {"1_star": 0, "2_star": 0, "3_star": 0}, "collection_zones": [collector([6, 3], ["blue"])]})
	failed.resolve_pulse()
	assert_eq(failed.outcome, &"incomplete")
	assert_eq(failed.stars, 0, "no stars without a win")


# --- Piece stars (Task 5.1) --------------------------------------------------
## One Emitter, one Observer, two Kin; the stored solution places one piece
## (off the line, so the pieces never change the delivery), so best is 1. `stars` is left out on purpose.
func _pieces_session(extra: Dictionary = {}) -> GameSession:
	var overrides: Dictionary = {
		"stars_by": "pieces",
		"sources": [source([0, 3], "red", "right", [1])],
		"collection_zones": [collector([6, 3], [], 1)],
		"operators_available": {"adder": 3},
		"solution": [{"turn": 0, "actions": [
			{"op": "place", "type": "adder", "pos": [3, 1], "dir": "right"}]}],
	}
	for key: Variant in extra:
		overrides[key] = extra[key]
	var dict: Dictionary = level_dict(overrides)
	dict.erase("stars")
	return GameSession.create(LevelData.from_dict(dict))


func test_pieces_level_needs_no_score_thresholds() -> void:
	var dict: Dictionary = level_dict({"stars_by": "pieces"})
	dict.erase("stars")
	var level: LevelData = LevelData.from_dict(dict)
	assert_true(level.is_valid(), "valid without stars: %s" % str(level.errors))
	assert_true(level.stars_by_pieces)
	var score_dict: Dictionary = level_dict({})
	score_dict.erase("stars")
	assert_false(LevelData.from_dict(score_dict).is_valid(), "a score level still needs stars")


func test_piece_stars() -> void:
	assert_eq(ScoreManager.stars_for_pieces(false, 1, 1), 0)
	assert_eq(ScoreManager.stars_for_pieces(true, 1, 1), 3)
	assert_eq(ScoreManager.stars_for_pieces(true, 0, 1), 3, "fewer than best is still 3")
	assert_eq(ScoreManager.stars_for_pieces(true, 2, 1), 2)
	assert_eq(ScoreManager.stars_for_pieces(true, 3, 1), 1)
	assert_eq(ScoreManager.stars_for_pieces(true, 9, 1), 1)
	var session: GameSession = _pieces_session()
	assert_eq(session.par_best, 1)
	assert_true(session.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 1), Vector2i.RIGHT))
	var result: TurnResult = session.resolve_pulse()
	assert_eq(session.outcome, &"win")
	assert_eq(result.stars, 3)
	assert_eq(session.stars, 3)
	var two: GameSession = _pieces_session()
	two.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 1), Vector2i.RIGHT)
	two.place_operator(GameTypes.OpType.ADDER, Vector2i(4, 1), Vector2i.RIGHT)
	two.resolve_pulse()
	assert_eq(two.stars, 2)
	var three: GameSession = _pieces_session()
	for x: int in [2, 3, 4]:
		three.place_operator(GameTypes.OpType.ADDER, Vector2i(x, 1), Vector2i.RIGHT)
	three.resolve_pulse()
	assert_eq(three.stars, 1)
	var miss: GameSession = _pieces_session({"collection_zones": [collector([6, 3], ["blue"])]})
	miss.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 1), Vector2i.RIGHT)
	miss.resolve_pulse()
	assert_eq(miss.stars, 0, "a miss gives no stars")


func test_cleared_pieces_do_not_count() -> void:
	var session: GameSession = _pieces_session()
	for x: int in [2, 3, 4]:
		session.place_operator(GameTypes.OpType.ADDER, Vector2i(x, 1), Vector2i.RIGHT)
	assert_eq(session.pieces_used(), 3, "nothing committed: the board now")
	session.remove_operator(Vector2i(2, 1))
	session.remove_operator(Vector2i(4, 1))
	session.resolve_pulse()
	assert_eq(session.pieces_at_pulse, [1] as Array[int])
	assert_eq(session.pieces_used(), 1)
	assert_eq(session.stars, 3)


func test_rebuilt_session_has_the_pieces_of_its_waves() -> void:
	# A rewind builds a NEW session and resolves the recorded layouts again.
	var waves: Array = [1, 1, 1]
	var original: GameSession = _simple(waves, {"stars_by": "pieces", "operators_available": {"adder": 3}, "turns": 3,
		"collection_zones": [collector([6, 3], [], 3)]})
	original.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 1), Vector2i.RIGHT)
	original.resolve_pulse()
	original.begin_plan()
	original.place_operator(GameTypes.OpType.ADDER, Vector2i(4, 1), Vector2i.RIGHT)
	original.resolve_pulse()
	assert_eq(original.pieces_at_pulse, [1, 2] as Array[int])
	var rebuilt: GameSession = GameSession.create(original.level)
	rebuilt.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 1), Vector2i.RIGHT)
	rebuilt.resolve_pulse()
	rebuilt.begin_plan()
	assert_eq(rebuilt.pieces_at_pulse, [1] as Array[int])
	assert_eq(rebuilt.pieces_used(), 1)
	rebuilt.place_operator(GameTypes.OpType.ADDER, Vector2i(4, 1), Vector2i.RIGHT)
	assert_eq(rebuilt.pieces_used(), 2, "the board now counts while planning")


# --- Entropy in the session (15.6) -------------------------------------------

func test_chaos_changes_per_event() -> void:
	# collected: +3 -2
	var collected: GameSession = _simple([1, 1], {"entropy": entropy_dict()})
	var result: TurnResult = collected.resolve_pulse()
	assert_near(result.chaos_before, 50.0)
	assert_near(result.chaos_after, 51.0)
	assert_near(collected.chaos, 51.0)
	assert_true(collected.entropy_enabled)
	# lost: +3 +2
	var lost: GameSession = _simple([1, 1], {"entropy": entropy_dict(), "collection_zones": [collector([6, 3], ["blue"])]})
	assert_near(lost.resolve_pulse().chaos_after, 55.0)


func test_chaos_from_each_operator() -> void:
	var entropy: Dictionary = {"entropy": entropy_dict(), "operators_available": {"adder": 1, "subtractor": 1, "multiplier": 1, "divider": 1}}
	# Adder merging 3: +9 emit, -4 absorb, -2 collect.
	var adder: GameSession = _simple([3, 1], entropy)
	adder.place_operator(ADDER, Vector2i(3, 3), RIGHT)
	assert_near(adder.resolve_pulse().chaos_after, 53.0)
	# Subtractor shatter: +3 -3.
	var shatter: GameSession = _simple([1, 1], entropy, 2)
	shatter.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT)
	assert_near(shatter.resolve_pulse().chaos_after, 50.0)
	# Subtractor refine: +3 -2, collect -2.
	var refine: GameSession = _simple([1, 1], entropy, 3)
	refine.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT)
	assert_near(refine.resolve_pulse().chaos_after, 49.0)
	# Subtractor collapse: +3 -6, collect -2.
	var collapse: GameSession = _simple([1, 1], entropy, 5)
	collapse.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT)
	assert_near(collapse.resolve_pulse().chaos_after, 45.0)
	# Multiplier 9 -> 3 particles: +3 emit, +8 extra, -6 collect.
	var multiplier: GameSession = _simple([1, 1], entropy, 9)
	multiplier.place_operator(MULTIPLIER, Vector2i(3, 3), RIGHT)
	assert_near(multiplier.resolve_pulse().chaos_after, 55.0)
	# Divider 5 -> 3 particles: +3 emit, +6 extra, -6 collect.
	var divider: GameSession = _simple([1, 1], entropy, 5)
	divider.place_operator(DIVIDER, Vector2i(3, 3), RIGHT)
	assert_near(divider.resolve_pulse().chaos_after, 53.0)


func test_entropy_events_track_chaos_step_by_step() -> void:
	var session: GameSession = _simple([2, 1], {"entropy": entropy_dict(), "operators_available": {"adder": 1}})
	session.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	var result: TurnResult = session.resolve_pulse()
	var values: Array[float] = []
	for event: Dictionary in events_of(result, &"entropy"):
		var chaos: float = event["chaos"]
		values.append(chaos)
	assert_eq(values.size(), result.steps.size(), "one entropy event per step")
	assert_near(values[0], 56.0, "after the pulse: 2 emitted")
	assert_near(values[1], 56.0)
	assert_near(values[2], 54.0, "after the merge")
	assert_near(values[values.size() - 1], 52.0, "after the collection")
	assert_near(result.chaos_after, 52.0)


func test_no_entropy_events_when_disabled() -> void:
	var session: GameSession = _simple([3, 1])
	var result: TurnResult = session.resolve_pulse()
	assert_eq(events_of(result, &"entropy").size(), 0)
	assert_near(result.chaos_before, 50.0)
	assert_near(result.chaos_after, 50.0)
	assert_near(session.chaos, 50.0)


func test_level_weight_overrides_are_used() -> void:
	var session: GameSession = _simple([1, 1], {"entropy": entropy_dict({"weights": {"emit": 10, "collect": -1}})})
	assert_near(session.resolve_pulse().chaos_after, 59.0)


func test_chaos_carries_over_between_turns() -> void:
	var session: GameSession = _simple([1, 1, 1], {"entropy": entropy_dict()})
	session.resolve_pulse()
	session.resolve_pulse()
	var third: TurnResult = session.resolve_pulse()
	assert_near(third.chaos_before, 52.0)
	assert_near(third.chaos_after, 53.0)


func test_overload_ends_the_level() -> void:
	# One lost particle: +5. From 90 that reaches the threshold 95 exactly.
	var extra: Dictionary = {"entropy": entropy_dict({"start": 90}), "collection_zones": [collector([6, 3], ["blue"])]}
	var session: GameSession = _simple([1, 1, 1], extra)
	var ended: Array[StringName] = []
	session.ended.connect(func(o: StringName) -> void: ended.append(o))
	var result: TurnResult = session.resolve_pulse()
	assert_near(result.chaos_after, 95.0)
	assert_eq(result.outcome, &"overload", "chaos >= overload_threshold")
	assert_true(session.is_finished)
	assert_eq(session.outcome, &"overload")
	assert_eq(session.phase, &"ended")
	assert_eq(session.stars, 0)
	assert_eq(session.turn_index, 1, "ended on the first of three turns")
	assert_eq(ended, [&"overload"])
	assert_null(session.resolve_pulse())

	var below: GameSession = _simple([1, 1, 1], {"entropy": entropy_dict({"start": 89}), "collection_zones": [collector([6, 3], ["blue"])]})
	var safe: TurnResult = below.resolve_pulse()
	assert_near(safe.chaos_after, 94.0)
	assert_eq(safe.outcome, &"", "94 is below the threshold")
	assert_false(below.is_finished)


func test_stasis_ends_the_level() -> void:
	# Collapse + collect: -5 per turn. From 10 that reaches the threshold 5 exactly.
	var stock: Dictionary = {"subtractor": 1}
	var session: GameSession = _simple([1, 1, 1], {"entropy": entropy_dict({"start": 10}), "operators_available": stock}, 5)
	session.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT)
	var result: TurnResult = session.resolve_pulse()
	assert_near(result.chaos_after, 5.0)
	assert_eq(result.outcome, &"stasis", "chaos <= stagnation_threshold")
	assert_eq(session.outcome, &"stasis")
	assert_true(session.is_finished)
	assert_eq(session.stars, 0)

	var above: GameSession = _simple([1, 1, 1], {"entropy": entropy_dict({"start": 11}), "operators_available": stock}, 5)
	above.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT)
	var safe: TurnResult = above.resolve_pulse()
	assert_near(safe.chaos_after, 6.0)
	assert_eq(safe.outcome, &"")


func test_overload_on_the_last_turn_beats_the_win_check() -> void:
	var session: GameSession = _simple([1], {"entropy": entropy_dict({"start": 94, "equilibrium_max": 94})})
	var result: TurnResult = session.resolve_pulse()
	assert_near(result.chaos_after, 95.0)
	assert_eq(result.outcome, &"overload")
	assert_eq(result.efficiency_bonus, 0)


func test_entropy_check_happens_only_at_end_of_turn() -> void:
	# Chaos spikes to 99 mid-turn (3 emitted from 90) but ends at 93 after the
	# particles are collected.
	var session: GameSession = _simple([3, 1], {"entropy": entropy_dict({"start": 90})})
	var result: TurnResult = session.resolve_pulse()
	var peak: float = 0.0
	for event: Dictionary in events_of(result, &"entropy"):
		var chaos: float = event["chaos"]
		peak = maxf(peak, chaos)
	assert_near(peak, 99.0)
	assert_near(result.chaos_after, 93.0)
	assert_eq(result.outcome, &"", "only the end-of-turn value is checked")


# --- Winning (15.7) ----------------------------------------------------------

func test_win_when_every_collector_met_its_required() -> void:
	var session: GameSession = _simple([1, 2], {"collection_zones": [collector([6, 3], [], 3)]})
	var first: TurnResult = session.resolve_pulse()
	assert_eq(first.outcome, &"", "the win check only runs after the last turn")
	assert_false(session.all_zones_met())
	var last: TurnResult = session.resolve_pulse()
	assert_eq(last.outcome, &"win")
	assert_eq(session.outcome, &"win")
	assert_true(session.all_zones_met())
	assert_true(session.stars >= 1)


func test_incomplete_when_a_collector_is_short() -> void:
	var session: GameSession = _simple([1, 2], {"collection_zones": [collector([6, 3], [], 4)]})
	session.resolve_pulse()
	var last: TurnResult = session.resolve_pulse()
	assert_eq(last.outcome, &"incomplete")
	assert_eq(session.outcome, &"incomplete")
	assert_eq(session.stars, 0)
	assert_true(session.is_finished)


func test_every_collector_must_be_met() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [2])],
		"collection_zones": [collector([6, 3], ["red"], 2), collector([6, 5], ["blue"], 1)],
	})
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.outcome, &"incomplete")
	var progress: Array[Dictionary] = session.zone_progress()
	assert_true(progress[0]["met"])
	assert_false(progress[1]["met"])


func test_required_counts_density_units_so_merging_never_hurts() -> void:
	var extra: Dictionary = {"collection_zones": [collector([6, 3], [], 4)], "operators_available": {"adder": 1}}
	var session: GameSession = _simple([4], extra)
	session.place_operator(ADDER, Vector2i(3, 3), RIGHT)
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.collected_count, 1, "one merged particle of density 4")
	assert_eq(session.zone_delivered(0), 4)
	assert_eq(result.outcome, &"win")
	var progress: Array[Dictionary] = session.zone_progress()
	assert_eq(progress[0], {
		"zone_index": 0, "pos": Vector2i(6, 3), "accepts": [RED, BLUE, GREEN, YELLOW],
		"delivered": 4, "required": 4, "waiting": 0, "need": 4, "state": &"exact", "met": true,
	})


func test_required_combos_must_be_triggered() -> void:
	var extra: Dictionary = {
		"required_combos": ["perfect_loop"],
		"operators_available": {"adder": 1, "subtractor": 1},
	}
	var without: GameSession = _simple([3], extra)
	var result: TurnResult = without.resolve_pulse()
	assert_eq(result.outcome, &"incomplete", "collector met, combo missing")
	assert_eq(without.missing_required_combos(), [&"perfect_loop"])

	var with_combo: GameSession = _simple([3], extra)
	with_combo.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	with_combo.place_operator(SUBTRACTOR, Vector2i(4, 3), RIGHT)
	assert_eq(with_combo.resolve_pulse().outcome, &"win")
	assert_eq(with_combo.missing_required_combos().size(), 0)


func test_required_combo_from_an_earlier_turn_counts() -> void:
	var session: GameSession = _simple([3, 1], {
		"required_combos": ["perfect_loop"],
		"operators_available": {"adder": 1, "subtractor": 1},
	})
	session.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	session.place_operator(SUBTRACTOR, Vector2i(4, 3), RIGHT)
	session.resolve_pulse()
	session.begin_plan()
	session.remove_operator(Vector2i(2, 3))
	session.remove_operator(Vector2i(4, 3))
	assert_eq(session.resolve_pulse().outcome, &"win")


func test_chaos_must_end_in_equilibrium() -> void:
	var outside: GameSession = _simple([1], {"entropy": entropy_dict({"start": 75})})
	var result: TurnResult = outside.resolve_pulse()
	assert_near(result.chaos_after, 76.0)
	assert_eq(result.outcome, &"incomplete", "collector met but chaos 76 is outside 30-70")
	var edge: GameSession = _simple([1], {"entropy": entropy_dict({"start": 69})})
	assert_eq(edge.resolve_pulse().outcome, &"win", "70 is inside the zone (inclusive)")
	var low_edge: GameSession = _simple([1], {"entropy": entropy_dict({"start": 29})})
	assert_eq(low_edge.resolve_pulse().outcome, &"win", "30 is inside the zone (inclusive)")
	var low: GameSession = _simple([1], {"entropy": entropy_dict({"start": 28})})
	assert_eq(low.resolve_pulse().outcome, &"incomplete")


func test_sample_level_solution_wins() -> void:
	var level: LevelData = LevelData.load_from_file(SAMPLE_PATH)
	var session: GameSession = GameSession.create(level)
	for turn: int in level.turns:
		assert_true(session.apply_actions(level.solution_actions(turn)), session.last_action_error)
		session.resolve_pulse()
	assert_eq(session.outcome, &"win")
	assert_eq(session.stars, 3)
	assert_true(session.score >= level.star_3)


# --- Preview -----------------------------------------------------------------

func test_preview_does_not_change_anything() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [3, 2], 2)],
		"collection_zones": [collector([6, 3], [], 5)],
		"operators_available": {"adder": 2, "subtractor": 1, "multiplier": 1},
		"entropy": entropy_dict(),
	})
	session.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	session.place_operator(SUBTRACTOR, Vector2i(4, 3), RIGHT)
	var signals: Array[int] = [0]
	session.turn_resolved.connect(func(_r: RefCounted) -> void: signals[0] += 1)
	session.phase_changed.connect(func(_p: StringName) -> void: signals[0] += 1)
	session.operators_changed.connect(func() -> void: signals[0] += 1)
	session.ended.connect(func(_o: StringName) -> void: signals[0] += 1)

	var before: String = _state_fingerprint(session)
	var preview: TurnResult = session.preview_pulse()
	var again: TurnResult = session.preview_pulse()
	assert_eq(_state_fingerprint(session), before, "state is untouched")
	assert_eq(signals[0], 0, "no signals")
	assert_true(preview.is_preview)
	assert_eq(preview.turn, 0)
	assert_null(session.last_result)
	assert_eq(str(preview.steps), str(again.steps), "previews are repeatable")
	assert_true(preview.collected_count > 0)

	var real: TurnResult = session.resolve_pulse()
	assert_false(real.is_preview)
	assert_eq(str(real.steps), str(preview.steps), "the preview predicted the real turn exactly")
	assert_eq(real.score_gained, preview.score_gained)
	assert_near(real.chaos_after, preview.chaos_after)
	assert_eq(real.outcome, preview.outcome)
	assert_eq(real.combos, preview.combos)
	assert_ne(_state_fingerprint(session), before)


func test_preview_predicts_the_final_outcome() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 2}})
	var preview: TurnResult = session.preview_pulse()
	assert_eq(preview.outcome, &"win")
	assert_eq(preview.efficiency_bonus, 100)
	assert_eq(preview.score_after, 210)
	assert_eq(preview.stars, 3)
	assert_false(session.is_finished)
	assert_eq(session.score, 0)
	assert_eq(session.outcome, &"")
	assert_eq(session.stars, 0)
	assert_eq(session.phase, &"plan")


func test_preview_follows_operator_changes() -> void:
	var session: GameSession = _simple([1, 1], {"operators_available": {"adder": 1}})
	assert_eq(session.preview_pulse().collected_count, 1)
	session.place_operator(ADDER, Vector2i(3, 3), UP)
	var turned: TurnResult = session.preview_pulse()
	assert_eq(turned.collected_count, 0)
	assert_eq(turned.lost_count, 1)
	assert_eq(turned.particle_paths()[1].back(), Vector2i(3, -1))


# --- Determinism -------------------------------------------------------------

func test_two_sessions_with_the_same_actions_match() -> void:
	var overrides: Dictionary = {
		"sources": [source([0, 3], "red", "right", [3, 4, 2], 5), source([3, 0], "yellow", "down", [1, 0, 6], 2)],
		"collection_zones": [collector([6, 3], [], 100), collector([3, 6], [], 100)],
		"entropy": entropy_dict(),
	}
	var plan: Array = [
		[
			{"op": "place", "type": "divider", "pos": [1, 3], "dir": "right"},
			{"op": "place", "type": "adder", "pos": [2, 3], "dir": "right"},
			{"op": "place", "type": "multiplier", "pos": [4, 3], "dir": "right"},
		],
		[
			{"op": "place", "type": "subtractor", "pos": [5, 3], "dir": "right"},
			{"op": "rotate", "pos": [2, 3], "dir": "down"},
		],
		[
			{"op": "move", "from": [2, 3], "to": [3, 3]},
			{"op": "remove", "pos": [4, 3]},
		],
	]
	var logs: Array[String] = []
	var scores: Array[int] = []
	for run: int in 2:
		var session: GameSession = make_session(overrides)
		var text: String = ""
		for turn: int in 3:
			var actions: Array = plan[turn]
			assert_true(session.apply_actions(actions), session.last_action_error)
			var result: TurnResult = session.resolve_pulse()
			if result == null:
				break
			text += str(result.steps)
		logs.append(text)
		scores.append(session.score)
	assert_true(logs[0].length() > 500)
	assert_eq(logs[0], logs[1])
	assert_eq(scores[0], scores[1])


# --- apply_actions -----------------------------------------------------------

func test_apply_actions_all_operations() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 1, "divider": 1}})
	assert_true(session.apply_actions([
		{"op": "place", "type": "adder", "pos": [2, 2], "dir": "down"},
		{"op": "place", "type": "divider", "pos": [4, 4], "dir": "left"},
		{"op": "rotate", "pos": [2, 2], "dir": "left"},
		{"op": "rotate", "pos": [4, 4]},
		{"op": "move", "from": [2, 2], "to": [1, 1]},
		{"op": "remove", "pos": [4, 4]},
	]))
	assert_eq(session.last_action_error, "")
	assert_eq(session.operators_placed().size(), 1)
	var op: OperatorBase = session.get_operator(Vector2i(1, 1))
	assert_eq(op.type, ADDER)
	assert_eq(op.dir, LEFT)
	assert_eq(session.stock_remaining(DIVIDER), 1)
	assert_true(session.apply_actions([]), "an empty list succeeds")


func test_apply_actions_accepts_native_values() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"multiplier": 1}})
	assert_true(session.apply_action({"op": "place", "type": MULTIPLIER, "pos": Vector2i(2, 2), "dir": UP}))
	assert_eq(session.get_operator(Vector2i(2, 2)).type, MULTIPLIER)
	assert_true(session.apply_action({"op": "rotate", "pos": Vector2i(2, 2), "dir": DOWN}))
	assert_eq(session.get_operator(Vector2i(2, 2)).dir, DOWN)
	assert_true(session.apply_action({"op": "move", "from": [2.0, 2.0], "to": Vector2i(3, 3)}))
	assert_not_null(session.get_operator(Vector2i(3, 3)))


func test_apply_actions_stops_at_the_first_failure() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 1}})
	var ok: bool = session.apply_actions([
		{"op": "place", "type": "adder", "pos": [2, 2], "dir": "down"},
		{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
		{"op": "place", "type": "adder", "pos": [4, 4], "dir": "down"},
	])
	assert_false(ok)
	assert_eq(session.last_action_error, "action 1: place adder at [3, 3]: no Kin left in stock")
	assert_not_null(session.get_operator(Vector2i(2, 2)), "earlier actions stay applied")
	assert_null(session.get_operator(Vector2i(4, 4)), "later actions are not attempted")


func test_apply_action_error_messages() -> void:
	var session: GameSession = _simple([1], {"operators_available": {"adder": 2}})
	assert_false(session.apply_action({"op": "place", "type": "adder", "pos": [6, 3], "dir": "up"}))
	assert_eq(session.last_action_error, "place adder at [6, 3]: cell is an Observer")
	assert_false(session.apply_action({"op": "place", "type": "mixer", "pos": [1, 1], "dir": "up"}))
	assert_true(session.last_action_error.contains("unknown operator"))
	assert_false(session.apply_action({"op": "place", "type": "adder", "pos": [1, 1], "dir": "north"}))
	assert_true(session.last_action_error.contains("unknown dir"))
	assert_false(session.apply_action({"op": "place", "type": "adder", "pos": "1,1", "dir": "up"}))
	assert_true(session.last_action_error.contains("bad pos"))
	assert_false(session.apply_action({"op": "remove", "pos": [1, 1]}))
	assert_true(session.last_action_error.contains("no operator there"))
	assert_false(session.apply_action({"op": "rotate", "pos": [1, 1], "dir": "down"}))
	assert_true(session.last_action_error.contains("no operator there"))
	assert_false(session.apply_action({"op": "move", "from": [1, 1], "to": [2, 2]}))
	assert_true(session.last_action_error.contains("no operator on the cell to move from"))
	assert_true(session.apply_action({"op": "place", "type": "adder", "pos": [1, 1], "dir": "up"}))
	assert_false(session.apply_action({"op": "move", "from": [1, 1], "to": [0, 3]}))
	assert_true(session.last_action_error.contains("target cell is not free"))
	assert_false(session.apply_action({"op": "dance"}))
	assert_true(session.last_action_error.contains("unknown action"))
	assert_false(session.apply_actions(["nope"]))
	assert_true(session.last_action_error.contains("not an object"))


func test_apply_actions_begins_the_plan_phase() -> void:
	var session: GameSession = _simple([1, 1], {"operators_available": {"adder": 1}})
	session.resolve_pulse()
	assert_eq(session.phase, &"resolved")
	assert_true(session.apply_actions([{"op": "place", "type": "adder", "pos": [2, 2], "dir": "up"}]))
	assert_eq(session.phase, &"plan")
	session.resolve_pulse()
	assert_false(session.apply_actions([{"op": "remove", "pos": [2, 2]}]), "the level is over")
	assert_true(session.last_action_error.contains("the level is over"))


func test_solution_actions_for_current_turn() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"solution": [{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [2, 2], "dir": "up"}]}],
	})
	assert_eq(session.solution_actions_for_current_turn().size(), 0)
	session.resolve_pulse()
	assert_eq(session.solution_actions_for_current_turn().size(), 1)


# --- Debug helpers -----------------------------------------------------------

func test_god_mode_never_ends_the_level() -> void:
	var session: GameSession = _simple([1, 2], {
		"entropy": entropy_dict({"start": 93}),
		"collection_zones": [collector([6, 3], ["blue"], 5)],
	})
	session.god_mode = true
	var ended: Array[StringName] = []
	session.ended.connect(func(o: StringName) -> void: ended.append(o))
	for i: int in 5:
		var result: TurnResult = session.resolve_pulse()
		assert_not_null(result)
		assert_eq(result.outcome, &"", "no win/loss evaluation in god mode")
	assert_false(session.is_finished)
	assert_eq(session.turn_index, 5)
	assert_near(session.chaos, 100.0, "chaos still moves (and clamps)")
	assert_eq(ended.size(), 0)
	# Waves repeat after the last turn: turn 5 uses wave[5 % 2] = wave[1].
	assert_eq(session.get_wave_preview()[0]["count"], 2)
	# Turning god mode off evaluates the level on the next pulse.
	session.god_mode = false
	assert_eq(session.resolve_pulse().outcome, &"overload")
	assert_true(session.is_finished)


func test_ignore_stock() -> void:
	var session: GameSession = _simple([1], {"operators_available": {}})
	assert_false(session.place_operator(MULTIPLIER, Vector2i(1, 1), UP))
	session.ignore_stock = true
	assert_true(session.can_place(MULTIPLIER, Vector2i(1, 1)))
	assert_true(session.place_operator(MULTIPLIER, Vector2i(1, 1), UP))
	assert_true(session.place_operator(MULTIPLIER, Vector2i(2, 1), UP))
	assert_eq(session.stock_remaining(MULTIPLIER), -2)
	assert_eq(session.operators_unused(), 0, "never negative")
	assert_false(session.place_operator(MULTIPLIER, Vector2i(6, 3), UP), "cell rules still apply")
	session.ignore_stock = false
	assert_false(session.place_operator(MULTIPLIER, Vector2i(3, 1), UP))


func test_debug_set_chaos() -> void:
	var session: GameSession = _simple([1, 1], {"entropy": entropy_dict()})
	session.debug_set_chaos(80.0)
	assert_near(session.chaos, 80.0)
	session.debug_set_chaos(500.0)
	assert_near(session.chaos, 100.0)
	session.debug_set_chaos(-1.0)
	assert_near(session.chaos, 0.0)
	session.debug_set_chaos(97.0)
	assert_eq(session.resolve_pulse().outcome, &"overload")


func test_debug_queue_spawn() -> void:
	var session: GameSession = _simple([1, 1])
	assert_true(session.debug_queue_spawn(BLUE, 5, Vector2i(3, 0), DOWN))
	assert_false(session.debug_queue_spawn(BLUE, 5, Vector2i(9, 9), DOWN), "outside the grid")
	assert_false(session.debug_queue_spawn(BLUE, 5, Vector2i(3, 0), Vector2i.ZERO), "bad direction")
	assert_false(session.debug_queue_spawn(7, 5, Vector2i(3, 0), DOWN), "bad type")
	var preview: Array[Dictionary] = session.get_wave_preview()
	assert_eq(preview.size(), 2)
	assert_eq(preview[1]["source_index"], -1)
	assert_eq(preview[1]["type"], BLUE)
	assert_eq(session.preview_pulse().emitted_count, 2, "previews include queued spawns")
	var result: TurnResult = session.resolve_pulse()
	var spawns: Array[Dictionary] = events_of(result, &"spawn")
	assert_eq(spawns.size(), 2)
	assert_eq(spawns[1]["type"], BLUE)
	assert_eq(spawns[1]["density"], 5)
	assert_eq(spawns[1]["pos"], Vector2i(3, 0))
	assert_eq(spawns[1]["source_index"], -1)
	assert_eq(result.lost_count, 1, "the blue particle runs off the bottom")
	assert_eq(session.resolve_pulse().emitted_count, 1, "queued spawns are used once")

	var cleared: GameSession = _simple([1, 1])
	cleared.debug_queue_spawn(BLUE, 5, Vector2i(3, 0), DOWN)
	cleared.debug_clear_spawns()
	assert_eq(cleared.resolve_pulse().emitted_count, 1)


# --- Summary -----------------------------------------------------------------

func test_summary() -> void:
	var session: GameSession = _simple([3, 1], {
		"collection_zones": [collector([6, 3], [], 3)],
		"operators_available": {"adder": 1, "subtractor": 2},
		"entropy": entropy_dict(),
		"stars": {"1_star": 0, "2_star": 100, "3_star": 300},
	})
	session.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	session.place_operator(SUBTRACTOR, Vector2i(4, 3), RIGHT)
	session.resolve_pulse()
	session.resolve_pulse()
	var summary: Dictionary = session.get_summary()
	assert_eq(summary["level_number"], 1)
	assert_eq(summary["level_name"], "Test Level")
	assert_eq(summary["outcome"], &"win")
	assert_eq(summary["won"], true)
	assert_eq(summary["score"], session.score)
	assert_eq(summary["stars"], 3)
	assert_eq(summary["turns_played"], 2)
	assert_eq(summary["turns_total"], 2)
	assert_eq(summary["combos"], ["Perfect Loop"])
	assert_eq(summary["combo_ids"], [&"perfect_loop"])
	assert_eq(summary["collected_total"], 1)
	assert_eq(summary["lost_total"], 0)
	assert_eq(summary["efficiency_bonus"], 50)
	assert_eq(summary["operators_unused"], 1)
	assert_eq(summary["entropy_enabled"], true)
	var turn_scores: Array = summary["turn_scores"]
	assert_eq(turn_scores.size(), 2)
	assert_eq(turn_scores[0] + turn_scores[1], session.score, "turn scores add up to the total")
	var zones: Array = summary["zones"]
	assert_eq(zones.size(), 1)
	assert_true(summary.has("chaos"))
	assert_true(summary.has("near_miss_bonus"))
	assert_true(summary.has("missing_required_combos"))


# --- Waiting Observers (spec 15.29) ------------------------------------------

## Two Observers. O1 (index 0) at [6, 3] takes `main_accepts` (required 1)
## (required = one per wave, so it ends exact) from a red Emitter at [0, 3]
## that emits every wave. O2 (index 1) at [6, 5]
## is waiting, takes `accepts` (required `required`) and is fed by an Emitter
## of `feed_type` at [0, 5] on the waves `feed` lists. Turns = feed.size().
func _waiting(feed: Array, required: int = 2, accepts: Array = ["red"], feed_type: String = "red", main_accepts: Array = ["red"]) -> GameSession:
	var main_wave: Array = []
	for i: int in feed.size():
		main_wave.append(1)
	var waiting_zone: Dictionary = collector([6, 5], accepts, required)
	waiting_zone["waiting"] = true
	return make_session({
		"sources": [source([0, 3], "red", "right", main_wave), source([0, 5], feed_type, "right", feed)],
		"collection_zones": [collector([6, 3], main_accepts, feed.size()), waiting_zone],
		"operators_available": {},
	})


func test_waiting_unfed_gains_mark() -> void:
	var session: GameSession = _waiting([0, 1, 1, 1])
	assert_eq(session.zone_waiting(1), 0)
	assert_eq(session.zone_need(1), 2)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1, "its type came and did not reach it")
	assert_eq(session.zone_need(1), 3, "required + marks")
	assert_eq(session.last_result.care_points, -GameTypes.CARE_POINTS)
	assert_eq(session.zone_waiting(0), 0, "a zone without the key never waits")
	assert_eq(session.zone_need(0), 4, "one per wave, exact at the end")
	assert_eq(Array(session.last_result.waiting_after), [0, 1])


func test_waiting_fed_loses_mark() -> void:
	var session: GameSession = _waiting([0, 1, 1, 1], 3)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1)
	assert_eq(session.last_result.care_points, -50)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 0, "a fed wave takes one mark away")
	assert_eq(session.last_result.care_points, 50, "the points the mark cost come back")


func test_waiting_cap_is_three() -> void:
	var session: GameSession = _waiting([0, 0, 0, 0, 0, 1])
	var marks: Array[int] = []
	while not session.is_finished:
		session.resolve_pulse()
		marks.append(session.zone_waiting(1))
		assert_true(session.zone_waiting(1) <= GameTypes.WAITING_CAP, "never above the cap")
	assert_eq(marks, [1, 2, 3, 3, 3, 3])
	var care: Array[int] = []
	for record: Dictionary in session.turn_records:
		care.append(int(record["care_points"]))
	assert_eq(care, [-50, -50, -50, 0, 0, 0], "a mark held at the cap costs nothing more")


func test_waiting_no_update_after_last_wave() -> void:
	# Fed on wave 1, not on waves 2 and 3: the mark of wave 2 stays, and the
	# last wave adds none (spec 4.2).
	var session: GameSession = _waiting([1, 0, 0], 3)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 0)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1)
	var last: TurnResult = session.resolve_pulse()
	assert_true(session.is_finished)
	assert_eq(session.zone_waiting(1), 1, "no update after the last wave")
	assert_eq(last.care_points, 0)
	assert_eq(Array(last.waiting_after), [0, 1])


func test_waiting_exempt_when_type_not_emitted() -> void:
	var session: GameSession = _waiting([0, 1, 1, 1], 2, ["blue"], "blue")
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 0, "no blue came, so it could not have been fed")
	assert_eq(session.last_result.care_points, 0)


func test_waiting_accepts_any_counts_every_type() -> void:
	var session: GameSession = _waiting([0, 1, 1, 1], 2, [], "blue")
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1, "an Observer that takes any type can take red")


func test_waiting_met_observer_gains_nothing() -> void:
	var session: GameSession = _waiting([2, 0, 0, 0], 2)
	session.resolve_pulse()
	assert_eq(session.zone_delivered(1), 2)
	assert_eq(session.zone_waiting(1), 0)
	session.resolve_pulse()
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 0, "an Observer with its need is content")
	session.resolve_pulse()
	assert_eq(session.outcome, &"win")


func test_waiting_win_uses_need() -> void:
	# Unfed on waves 1 and 2 (marks 2), fed on 3 (mark 1) and 4 (no update):
	# delivered 2 == required, but the need is 3.
	var short: GameSession = _waiting([0, 0, 1, 1], 2)
	while not short.is_finished:
		short.resolve_pulse()
	assert_eq(short.zone_delivered(1), 2)
	assert_eq(short.zone_waiting(1), 1)
	assert_eq(short.zone_need(1), 3)
	assert_eq(short.outcome, &"incomplete")
	assert_false(short.all_zones_met())
	assert_false(short.zone_progress()[1]["met"])
	# Fed on waves 1 and 2: no marks, the same delivery wins.
	var served: GameSession = _waiting([1, 1, 0, 0], 2)
	while not served.is_finished:
		served.resolve_pulse()
	assert_eq(served.zone_delivered(1), 2)
	assert_eq(served.zone_waiting(1), 0)
	assert_eq(served.outcome, &"win")
	assert_true(served.all_zones_met())


func test_waiting_refund_never_nets_positive_at_zero_score() -> void:
	# O1 takes only blue, so the red of [0, 3] is lost every wave: nothing is
	# collected on wave 1, O2 waits (-50), then is fed on wave 2 (+50).
	var session: GameSession = _waiting([0, 1, 0, 0], 1, ["red"], "red", ["blue"])
	session.resolve_pulse()
	assert_eq(session.last_result.collected_points, 0)
	assert_eq(session.score, -50, "no floor per turn")
	while not session.is_finished:
		session.resolve_pulse()
	var care: int = 0
	var collected: int = 0
	for record: Dictionary in session.turn_records:
		care += int(record["care_points"])
		collected += int(record["collected_points"])
	assert_eq(care, 0, "coming back recovers what the wait cost, never more")
	assert_eq(session.score, collected, "the score is the collected points alone")


func test_waiting_final_score_is_floored_at_zero() -> void:
	# Nothing is ever collected (O1 takes only blue, O2 is never reached), so
	# the two waits cost 100 points: the running score dips, the final does not.
	var session: GameSession = _waiting([0, 0, 0], 1, ["red"], "red", ["blue"])
	session.resolve_pulse()
	assert_eq(session.score, -50, "the running score may dip below 0")
	session.resolve_pulse()
	assert_eq(session.score, -100)
	var last: TurnResult = session.resolve_pulse()
	assert_true(session.is_finished)
	assert_eq(last.care_points, 0, "the last wave changes no mark")
	assert_eq(session.score, 0, "the final score is floored at 0")
	assert_eq(last.score_after, 0, "the ending turn reports the floored score")
	assert_eq(session.get_summary()["score"], 0)
	assert_eq(session.get_attempt_record()["score"], 0)


func test_waiting_no_mark_on_a_wave_that_ends_the_level() -> void:
	# Level 57 (the old 19) with nothing placed overloads on wave 1: that wave is judged,
	# so its waiting Observer gains no mark and costs nothing (spec 4.2).
	var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_4/level_57.json")
	assert_true(level.is_valid())
	var session: GameSession = GameSession.create(level)
	var result: TurnResult = session.resolve_pulse()
	assert_true(session.is_finished, "an empty board ends the level on wave 1")
	assert_true(session.outcome == GameTypes.OUTCOME_OVERLOAD or session.outcome == GameTypes.OUTCOME_STASIS)
	assert_eq(result.care_points, 0)
	for i: int in result.waiting_after.size():
		assert_eq(result.waiting_after[i], 0, "no mark on the judged wave")
	assert_true(session.score >= 0)


func test_waiting_preview_does_not_change_marks() -> void:
	var twin: GameSession = _waiting([0, 1, 1, 1])
	var session: GameSession = _waiting([0, 1, 1, 1])
	var before: String = _state_fingerprint(session)
	var preview: TurnResult = session.preview_pulse()
	assert_eq(preview.care_points, -50, "the preview predicts the mark")
	assert_eq(Array(preview.waiting_after), [0, 1])
	assert_eq(session.zone_waiting(1), 0, "a preview changes no mark")
	assert_eq(_state_fingerprint(session), before)
	session.resolve_pulse()
	twin.resolve_pulse()
	assert_eq(session.zone_waiting(1), twin.zone_waiting(1))
	assert_eq(_state_fingerprint(session), _state_fingerprint(twin))


func test_waiting_digest_and_zones() -> void:
	var session: GameSession = _waiting([0, 1, 1, 1])
	session.resolve_pulse()
	var record: Dictionary = session.turn_records[0]
	assert_eq(record["waiting_after"], [0, 1])
	assert_eq(record["care_points"], -50)
	var zone: Dictionary = session.get_summary()["zones"][1]
	assert_eq(zone["waiting"], 1)
	assert_eq(zone["need"], 3)
	assert_eq(zone["required"], 2, "required stays the base")
	var attempt_zone: Dictionary = session.get_attempt_record()["zones"][1]
	assert_eq(attempt_zone["waiting"], 1)
	assert_eq(attempt_zone["need"], 3)
	assert_eq(attempt_zone["required"], 2)


func test_waiting_next_waiting_is_pure() -> void:
	var session: GameSession = _waiting([0, 1, 1, 1])
	var spawns: Array[Dictionary] = [CascadeResolver.make_spawn(RED, 1, Vector2i(0, 3), RIGHT, 0, 1)]
	var marks: PackedInt32Array = PackedInt32Array([0, 2])
	var fed: PackedInt32Array = GameSession.next_waiting(session.level, marks, PackedInt32Array([1, 1]), PackedInt32Array([1, 1]), spawns)
	assert_eq(Array(fed), [0, 1], "fed: one mark less")
	var unfed: PackedInt32Array = GameSession.next_waiting(session.level, marks, PackedInt32Array([1, 0]), PackedInt32Array([1, 0]), spawns)
	assert_eq(Array(unfed), [0, 3], "unfed: one mark more")
	var none: PackedInt32Array = GameSession.next_waiting(session.level, marks, PackedInt32Array([1, 0]), PackedInt32Array([1, 0]), [] as Array[Dictionary])
	assert_eq(Array(none), [0, 2], "nothing emitted: unchanged")
	assert_eq(Array(marks), [0, 2], "the input is not changed")


func test_non_waiting_level_unchanged() -> void:
	var level: LevelData = LevelData.load_from_file(SAMPLE_PATH)
	var session: GameSession = GameSession.create(level)
	for turn: int in level.turns:
		session.apply_actions(level.solution_actions(turn))
		session.resolve_pulse()
		assert_eq(session.last_result.care_points, 0)
		for zone: Dictionary in session.zone_progress():
			assert_eq(zone["waiting"], 0)
			assert_eq(zone["need"], zone["required"])
	assert_eq(session.outcome, &"win")


# --- Exact judging (first world) ---------------------------------------------

func test_exact_wins() -> void:
	var session: GameSession = _simple([1])
	assert_eq(session.resolve_pulse().outcome, &"win")


func test_too_many_is_incomplete() -> void:
	var session: GameSession = _simple([2], {"collection_zones": [collector([6, 3], [], 1)]})
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.outcome, &"incomplete")
	var zone: Dictionary = session.zone_progress()[0]
	assert_eq(zone["state"], &"over")
	assert_false(zone["met"])


func test_over_before_last_wave_ends_the_try() -> void:
	var session: GameSession = _simple([2, 1], {"collection_zones": [collector([6, 3], [], 1)]})
	session.resolve_pulse()
	assert_true(session.is_finished)
	assert_eq(session.turn_index, 1)
	assert_eq(session.outcome, &"incomplete")


func test_short_then_exact_wins() -> void:
	var session: GameSession = _simple([1, 1], {"collection_zones": [collector([6, 3], [], 2)]})
	session.resolve_pulse()
	assert_eq(session.zone_progress()[0]["state"], &"short")
	assert_false(session.is_finished)
	assert_eq(session.resolve_pulse().outcome, &"win")


func test_zone_state_rules() -> void:
	assert_eq(GameTypes.zone_state(1, 2), GameTypes.ZONE_SHORT)
	assert_eq(GameTypes.zone_state(2, 2), GameTypes.ZONE_EXACT)
	assert_eq(GameTypes.zone_state(3, 2), GameTypes.ZONE_OVER)


func test_waiting_exact_uses_need_after_the_wave() -> void:
	# Wave 1 unfed (mark 1, need 3), wave 2 fed 1 (mark falls to 0, need 2),
	# wave 3 fed 1: delivered 2 == need 2.
	var session: GameSession = _waiting([0, 1, 1], 2)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 0)
	assert_eq(session.zone_need(1), 2)
	assert_eq(session.resolve_pulse().outcome, &"win")


func test_fed_mark_never_drops_need_below_held() -> void:
	# required 3, wave 1 unfed (mark 1, need 4); wave 2 delivers 4: the mark
	# stays, so need 4 == held and the try goes on.
	var session: GameSession = _waiting([0, 4, 0], 3)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1)
	session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 1, "the mark stays: need is never below what it holds")
	assert_eq(session.zone_need(1), 4)
	assert_false(session.is_finished)


func test_fed_waiting_observer_never_gains_a_mark() -> void:
	# required 2, no marks; wave 1 delivers 3: a fed Observer gains no mark,
	# so it stays over and over ends the try (spec 15.29, R1).
	var session: GameSession = _waiting([3, 0, 0], 2)
	var result: TurnResult = session.resolve_pulse()
	assert_eq(session.zone_waiting(1), 0, "a fed Observer never gains a mark")
	assert_eq(result.care_points, 0, "no mark gained, no care cost")
	assert_true(session.is_finished, "over ends the try")
	assert_eq(session.outcome, &"incomplete")
	assert_eq(session.turn_index, 1, "ended in wave 1")


func test_fed_mark_catch_up_keeps_its_mark() -> void:
	# The catch-up case of the floor: marks 1, required 3, delivered 4 keeps 1.
	var session: GameSession = _waiting([0, 1, 1])
	var spawns: Array[Dictionary] = [CascadeResolver.make_spawn(RED, 1, Vector2i(0, 3), RIGHT, 0, 1)]
	var level: LevelData = session.level
	level.collectors[1].required = 3
	var kept: PackedInt32Array = GameSession.next_waiting(level, PackedInt32Array([0, 1]),
		PackedInt32Array([1, 4]), PackedInt32Array([1, 4]), spawns)
	assert_eq(Array(kept), [0, 1], "fed, held 4 of required 3: the mark stays")
	var over: PackedInt32Array = GameSession.next_waiting(level, PackedInt32Array([0, 1]),
		PackedInt32Array([1, 6]), PackedInt32Array([1, 6]), spawns)
	assert_eq(Array(over), [0, 1], "fed past its need: no mark gained")


# --- Forecast (first world, 2.1) ---------------------------------------------

func test_fill_after_short_exact_over() -> void:
	var wanted: Dictionary = {&"short": 3, &"exact": 2, &"over": 1}
	for want: StringName in wanted:
		var session: GameSession = _simple([2], {"collection_zones": [collector([6, 3], [], wanted[want])]})
		var forecast: Array[Dictionary] = session.fill_after(session.preview_pulse())
		assert_eq(forecast.size(), 1)
		assert_eq(forecast[0]["state"], want)
		assert_eq(forecast[0]["zone_index"], 0)
		assert_eq(forecast[0]["delivered_now"], 0)
		assert_eq(forecast[0]["delivered_after"], 2)
		assert_eq(forecast[0]["need_after"], wanted[want])
	var s2: GameSession = _simple([1])
	assert_eq(s2.fill_after(null).size(), 0, "null preview gives no forecast")


func test_fill_after_changes_nothing() -> void:
	var session: GameSession = _simple([1, 2], {"collection_zones": [collector([6, 3], [], 3)]})
	session.resolve_pulse()
	var before: String = _state_fingerprint(session)
	var progress_before: Array[Dictionary] = session.zone_progress()
	var forecast: Array[Dictionary] = session.fill_after(session.preview_pulse())
	assert_eq(forecast[0]["delivered_now"], 1)
	assert_eq(forecast[0]["delivered_after"], 3)
	assert_eq(session.zone_progress(), progress_before)
	assert_eq(_state_fingerprint(session), before)


func test_would_win_matches_resolve() -> void:
	var fixtures: Array[GameSession] = [
		_simple([2]),
		_simple([2], {"collection_zones": [collector([6, 3], [], 3)]}),
		_simple([2], {"collection_zones": [collector([6, 3], [], 1)]}),
		_simple([1, 2], {"collection_zones": [collector([6, 3], [], 3)]}),
		_simple([1, 2], {"collection_zones": [collector([6, 3], [], 2)]}),
	]
	for session: GameSession in fixtures:
		while not session.is_finished:
			var predicted: bool = session.would_win(session.preview_pulse())
			var result: TurnResult = session.resolve_pulse()
			assert_eq(predicted, result.outcome == &"win")
	assert_false(fixtures[0].would_win(null))


# ----------------------------------------------------------------------------
# THE PLAIN SUM (most_at_end())
# ----------------------------------------------------------------------------

func _shipped(number: int) -> GameSession:
	for world: int in range(1, 6):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [world, number]
		if FileAccess.file_exists(path):
			return GameSession.create(LevelData.load_from_file(path))
	return null


func test_most_at_end_counts_what_is_still_to_leave() -> void:
	# Level 14: one particle in wave 1, two in wave 2, the Observer asks for 3.
	var session: GameSession = _shipped(14)
	assert_eq(session.most_at_end(0, 0, 0), 3, "nothing sent yet")
	assert_eq(session.most_at_end(0, 0, 1), 2, "wave 1 lost: two are left")
	assert_eq(session.most_at_end(0, 1, 1), 3, "wave 1 arrived")
	assert_eq(session.most_at_end(0, 3, 2), 3, "nothing left to send")


func test_most_at_end_counts_a_zone_s_own_types() -> void:
	# Level 24: two Observers, one type each, and no Prism that changes one.
	var session: GameSession = _shipped(24)
	for zone: int in 2:
		var own: int = 0
		for source: LevelData.SourceDef in session.level.sources:
			if session.level.collectors[zone].accepts.has(source.type):
				for turn: int in session.turns_total:
					own += source.count_for_turn(turn) * source.density
		assert_eq(session.most_at_end(zone, 0, 0), own, "Observer %d" % (zone + 1))


## Levels 51 and 53: two Observers share one supply with nothing to spare. What
## is lost is missing for both together, though each alone could still fill.
func test_too_little_left_counts_the_observers_together() -> void:
	for number: int in [51, 53]:
		var session: GameSession = _shipped(number)
		var none: PackedInt32Array = PackedInt32Array([0, 0])
		assert_false(session.too_little_left(none, 0), "level %d: nothing sent yet" % number)
		assert_true(session.too_little_left(none, 1), "level %d: wave 1 lost" % number)
		for zone: int in 2:
			assert_true(session.most_at_end(zone, 0, 1) >= session.level.collectors[zone].required, "level %d: Observer %d alone could still fill" % [number, zone + 1])
	# What one of them holds over its number helps the other nothing.
	var both: GameSession = _shipped(51)
	assert_true(both.too_little_left(PackedInt32Array([27, 0]), 2) == (21 > both.most_at_end(1, 0, 2)), "a surplus counts for nobody else")


func test_too_little_left_of_one_observer_and_with_an_echo() -> void:
	var session: GameSession = _shipped(14)
	assert_false(session.too_little_left(PackedInt32Array([0]), 0))
	assert_true(session.too_little_left(PackedInt32Array([0]), 1), "wave 1 lost: two are left for 3")
	assert_false(session.too_little_left(PackedInt32Array([1]), 1))
	assert_false(session.too_little_left(PackedInt32Array([3]), 2), "filled: nothing more is needed")
	assert_false(_shipped(45).too_little_left(PackedInt32Array([0, 0]), 2), "an Echo makes more: nothing is sure")


func test_most_at_end_with_operators_that_change_the_sum() -> void:
	# An Echo makes more: no sum. A Prism turns types into others: all count.
	var echo: int = 0
	var prism: int = 0
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var session: GameSession = _shipped(number)
		if session.level.stock_of(GameTypes.OpType.MULTIPLIER) > 0:
			echo += 1
			assert_eq(session.most_at_end(0, 0, 0), -1, "level %d has an Echo" % number)
		elif session.level.stock_of(GameTypes.OpType.DIVIDER) > 0:
			prism += 1
			var all: int = 0
			for source: LevelData.SourceDef in session.level.sources:
				for turn: int in session.turns_total:
					all += source.count_for_turn(turn) * source.density
			assert_eq(session.most_at_end(0, 0, 0), all, "level %d has a Prism" % number)
	assert_true(echo > 0 and prism > 0, "both kinds are shipped (%d, %d)" % [echo, prism])


## The sum never says "lost" about a try the stored line still wins.
func test_most_at_end_holds_along_every_stored_line() -> void:
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var session: GameSession = _shipped(number)
		while not session.is_finished:
			var held: Array[Dictionary] = session.zone_progress()
			for zone: int in held.size():
				var most: int = session.most_at_end(zone, held[zone]["delivered"], session.turn_index)
				assert_true(most < 0 or most >= session.level.collectors[zone].required, "level %d, wave %d, Observer %d: %d of %d" % [number, session.turn_index + 1, zone + 1, most, session.level.collectors[zone].required])
			session.apply_actions(session.solution_actions_for_current_turn())
			session.resolve_pulse()
			session.begin_plan()
		assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "level %d: the stored line wins" % number)
