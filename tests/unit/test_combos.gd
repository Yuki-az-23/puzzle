extends "res://tests/test_base.gd"
## Combo detection (15.4) through full turns, and the scores they produce.
##
## Operators sit in row 3 between the source at [0, 3] and the collector at [6, 3].

const CascadeResolver := preload("res://src/systems/cascade_resolver.gd")


func _session(wave_count: int, density: int, stock: Dictionary, extra: Dictionary = {}) -> GameSession:
	var overrides: Dictionary = {
		"sources": [source([0, 3], "red", "right", [wave_count], density)],
		"collection_zones": [collector([6, 3], [])],
		"operators_available": stock,
	}
	for key: Variant in extra:
		overrides[key] = extra[key]
	return make_session(overrides)


func _place_row(session: GameSession, ops: Array) -> void:
	# ops: [[op_type, x], ...] all in row 3 facing right.
	for op: Array in ops:
		var op_type: int = op[0]
		var x: int = op[1]
		if not session.place_operator(op_type, Vector2i(x, 3), RIGHT):
			fail("could not place operator at x=%d" % x)


func _combo_events(result: TurnResult) -> Array[Dictionary]:
	return events_of(result, &"combo")


func test_perfect_loop() -> void:
	var session: GameSession = _session(3, 1, {"adder": 1, "subtractor": 1})
	_place_row(session, [[ADDER, 2], [SUBTRACTOR, 4]])
	var result: TurnResult = session.resolve_pulse()
	var combos: Array[Dictionary] = _combo_events(result)
	assert_eq(combos.size(), 1)
	assert_eq(combos[0]["name"], "Perfect Loop")
	assert_eq(combos[0]["id"], &"perfect_loop")
	assert_eq(combos[0]["multiplier"], 2)
	assert_eq(combos[0]["bonus"], 50)
	assert_eq(combos[0]["pos"], Vector2i(4, 3), "the operator that completed it")
	assert_eq(result.combos, ["Perfect Loop"])
	assert_eq(result.combo_ids, [&"perfect_loop"])
	assert_eq(result.multiplier, 2)
	assert_eq(result.combo_bonus, 50)
	# 3 merged -> density 3 Dense -> Refined 3: 90 points x2 + 50 + 100 perfect.
	assert_eq(result.collected_points, 90)
	assert_eq(result.score_gained, 330)
	assert_eq(session.combos_triggered, ["Perfect Loop"])
	assert_true(session.has_combo(&"perfect_loop"))


func test_quantum_collapse() -> void:
	var session: GameSession = _session(1, 6, {"multiplier": 1, "subtractor": 1})
	_place_row(session, [[MULTIPLIER, 2], [SUBTRACTOR, 4]])
	var result: TurnResult = session.resolve_pulse()
	var combos: Array[Dictionary] = _combo_events(result)
	assert_eq(combos.size(), 1, "one combo per operation, even with two copies in the group")
	assert_eq(combos[0]["id"], &"quantum_collapse")
	assert_eq(combos[0]["name"], "Quantum Collapse")
	assert_eq(combos[0]["multiplier"], 2)
	assert_eq(combos[0]["bonus"], 75)
	# 6 -> [3, 3] Excited -> both Refined 3: 180 points x2 + 75 + 100 perfect.
	assert_eq(result.collected_count, 2)
	assert_eq(result.score_gained, 535)


func test_fragment_gather_resolve() -> void:
	var session: GameSession = _session(2, 3, {"divider": 1, "adder": 1, "subtractor": 1})
	_place_row(session, [[DIVIDER, 1], [ADDER, 2], [SUBTRACTOR, 3]])
	var result: TurnResult = session.resolve_pulse()
	var combos: Array[Dictionary] = _combo_events(result)
	assert_eq(combos.size(), 1)
	assert_eq(combos[0]["id"], &"fragment_gather_resolve", "the longer '/ + -' wins over '+ -'")
	assert_eq(combos[0]["name"], "Fragment-Gather-Resolve")
	assert_eq(combos[0]["multiplier"], 3)
	assert_eq(combos[0]["bonus"], 150)
	assert_eq(result.multiplier, 3)
	# 2 x density 3 -> [R2, B1] x2 -> R4, B2 -> R4 Refined, B2 shattered.
	# 120 points x3 + 150 + 100 perfect (a shatter is not a loss).
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 0)
	assert_eq(result.score_gained, 610)


func test_full_spectrum() -> void:
	var session: GameSession = _session(2, 9, {"divider": 1, "adder": 1, "multiplier": 1, "subtractor": 1})
	_place_row(session, [[DIVIDER, 1], [ADDER, 2], [MULTIPLIER, 3], [SUBTRACTOR, 4]])
	var result: TurnResult = session.resolve_pulse()
	var combos: Array[Dictionary] = _combo_events(result)
	assert_eq(combos.size(), 1)
	assert_eq(combos[0]["id"], &"full_spectrum", "the longer '/ + * -' wins over '* -'")
	assert_eq(combos[0]["name"], "Full Spectrum")
	assert_eq(combos[0]["multiplier"], 5)
	assert_eq(combos[0]["bonus"], 400)
	assert_eq(result.multiplier, 5)
	# Red 9 -> [3,3,3], blue 8 -> [3,3,2]; five Refined 3s are collected.
	assert_eq(result.collected_count, 5)
	assert_eq(result.collected_points, 450)
	# The Kin merges 10 red density into 9: 1 is destroyed by the cap, so
	# the turn is not perfect (spec 15.5).
	assert_eq(result.capped_density, 1)
	assert_false(result.perfect)
	assert_eq(result.score_gained, 2650, "450 x5 + 400, no perfect bonus")


func test_lone_adder_pass_does_not_count() -> void:
	# One particle: the Adder only redirects it, so the Subtractor sees no "+" history.
	var session: GameSession = _session(1, 3, {"adder": 1, "subtractor": 1})
	_place_row(session, [[ADDER, 2], [SUBTRACTOR, 4]])
	var result: TurnResult = session.resolve_pulse()
	assert_eq(_combo_events(result).size(), 0)
	assert_eq(result.multiplier, 1)
	assert_eq(result.combos.size(), 0)
	assert_eq(result.score_gained, 190, "90 + 100 perfect, no combo")
	var operates: Array[Dictionary] = events_of(result, &"operate")
	var refined: Array = operates[1]["outputs"]
	assert_eq(refined[0]["chain"], [SUBTRACTOR], "the lone Adder pass is not in the history")


func test_refined_pass_does_not_complete_a_combo() -> void:
	# - then + then -: the merged particle is Refined, so the second
	# Subtractor passes it through without acting.
	var session: GameSession = _session(2, 3, {"adder": 1, "subtractor": 2})
	_place_row(session, [[SUBTRACTOR, 1], [ADDER, 2], [SUBTRACTOR, 3]])
	var result: TurnResult = session.resolve_pulse()
	assert_eq(_combo_events(result).size(), 0)
	var operates: Array[Dictionary] = events_of(result, &"operate")
	assert_eq(operates.size(), 3)
	assert_eq(operates[1]["kind"], &"merge")
	var merged: Array = operates[1]["outputs"]
	assert_eq(merged[0]["state"], REFINED, "all inputs were Refined")
	assert_eq(merged[0]["density"], 6)
	assert_eq(operates[2]["kind"], &"pass")
	assert_eq(result.score_gained, 280, "density 6 Refined = 180, + 100 perfect")


func test_shatter_completes_a_combo() -> void:
	var session: GameSession = _session(2, 1, {"adder": 1, "subtractor": 1})
	_place_row(session, [[ADDER, 2], [SUBTRACTOR, 4]])
	var result: TurnResult = session.resolve_pulse()
	var combos: Array[Dictionary] = _combo_events(result)
	assert_eq(combos.size(), 1)
	assert_eq(combos[0]["id"], &"perfect_loop")
	assert_eq(result.collected_count, 0)
	assert_eq(result.score_gained, 50, "only the combo bonus: nothing to multiply, not perfect")
	assert_false(result.perfect)


func test_combo_event_follows_its_operate_event() -> void:
	var session: GameSession = _session(3, 1, {"adder": 1, "subtractor": 1})
	_place_row(session, [[ADDER, 2], [SUBTRACTOR, 4]])
	var result: TurnResult = session.resolve_pulse()
	var step: Array = result.steps[4]
	var kinds: Array[StringName] = []
	for event: Dictionary in step:
		var kind: StringName = event["t"]
		kinds.append(kind)
	assert_eq(kinds, [&"move", &"operate", &"combo"])


func test_turn_multiplier_is_the_highest_and_bonuses_add_up() -> void:
	# Row 1: Perfect Loop (x2, 50). Row 3: Fragment-Gather-Resolve (x3, 150).
	var session: GameSession = make_session({
		"sources": [source([0, 1], "red", "right", [3]), source([0, 3], "red", "right", [2], 3)],
		"collection_zones": [collector([6, 1], []), collector([6, 3], [])],
		"operators_available": {"adder": 2, "subtractor": 2, "divider": 1},
	})
	assert_true(session.place_operator(ADDER, Vector2i(2, 1), RIGHT))
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(4, 1), RIGHT))
	_place_row(session, [[DIVIDER, 1], [ADDER, 2], [SUBTRACTOR, 3]])
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.combos, ["Fragment-Gather-Resolve", "Perfect Loop"], "in the order they triggered")
	assert_eq(result.multiplier, 3, "the highest multiplier, not the product or the sum")
	assert_eq(result.combo_bonus, 200)
	# Row 1 collects Refined 3 (90); row 3 collects Refined 4 (120).
	assert_eq(result.collected_points, 210)
	assert_eq(result.score_gained, 210 * 3 + 200 + 100)


func test_same_combo_twice_pays_its_bonus_twice() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 1], "red", "right", [3]), source([0, 3], "red", "right", [4])],
		"collection_zones": [collector([6, 1], []), collector([6, 3], [])],
		"operators_available": {"adder": 2, "subtractor": 2},
	})
	for row: int in [1, 3]:
		assert_true(session.place_operator(ADDER, Vector2i(2, row), RIGHT))
		assert_true(session.place_operator(SUBTRACTOR, Vector2i(4, row), RIGHT))
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.combos, ["Perfect Loop", "Perfect Loop"])
	assert_eq(result.combo_bonus, 100)
	assert_eq(result.multiplier, 2)
	assert_eq(result.score_gained, (90 + 120) * 2 + 100 + 100)


func test_detect_combo_takes_longest_suffix_over_any_input() -> void:
	# One group, mixed histories: "+" and "/ +". The Subtractor triggers the
	# longer Fragment-Gather-Resolve once.
	var plain: ParticleData = particle(1, RED, 4, DENSE, [ADDER])
	var gathered: ParticleData = particle(2, BLUE, 4, DENSE, [DIVIDER, ADDER])
	var combo: Dictionary = CascadeResolver.detect_combo(SUBTRACTOR, group_of([plain, gathered]))
	assert_eq(combo["id"], &"fragment_gather_resolve")
	combo = CascadeResolver.detect_combo(SUBTRACTOR, group_of([gathered, plain]))
	assert_eq(combo["id"], &"fragment_gather_resolve", "input order does not matter")
	combo = CascadeResolver.detect_combo(SUBTRACTOR, group_of([plain]))
	assert_eq(combo["id"], &"perfect_loop")
	var spectrum: ParticleData = particle(3, RED, 3, EXCITED, [DIVIDER, ADDER, MULTIPLIER])
	var copied: ParticleData = particle(4, RED, 3, EXCITED, [MULTIPLIER])
	combo = CascadeResolver.detect_combo(SUBTRACTOR, group_of([copied, spectrum]))
	assert_eq(combo["id"], &"full_spectrum")
	combo = CascadeResolver.detect_combo(SUBTRACTOR, group_of([copied]))
	assert_eq(combo["id"], &"quantum_collapse")


func test_detect_combo_none() -> void:
	var fresh: ParticleData = particle(1, RED, 4)
	assert_true(CascadeResolver.detect_combo(SUBTRACTOR, group_of([fresh])).is_empty())
	assert_true(CascadeResolver.detect_combo(SUBTRACTOR, group_of([])).is_empty())
	var dense: ParticleData = particle(2, RED, 4, DENSE, [ADDER])
	assert_true(CascadeResolver.detect_combo(ADDER, group_of([dense])).is_empty(), "no combo ends with an Adder")
	assert_true(CascadeResolver.detect_combo(MULTIPLIER, group_of([dense])).is_empty())
	var split: ParticleData = particle(3, RED, 2, FRAGMENTED, [DIVIDER])
	assert_true(CascadeResolver.detect_combo(SUBTRACTOR, group_of([split])).is_empty(), "'/ -' is not a combo")


func test_combos_accumulate_across_turns() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [3, 3])],
		"collection_zones": [collector([6, 3], [], 100)],
		"operators_available": {"adder": 1, "subtractor": 1},
	})
	_place_row(session, [[ADDER, 2], [SUBTRACTOR, 4]])
	session.resolve_pulse()
	assert_eq(session.combos_triggered.size(), 1)
	var second: TurnResult = session.resolve_pulse()
	assert_eq(second.combos, ["Perfect Loop"], "TurnResult.combos is per turn")
	assert_eq(session.combos_triggered, ["Perfect Loop", "Perfect Loop"])
	assert_eq(session.combo_ids_triggered, [&"perfect_loop", &"perfect_loop"])
