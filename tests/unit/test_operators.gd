extends "res://tests/test_base.gd"
## Operator rules (spec 15.2) with boundary densities, and the tray's one
## line on the Echo held against its rule (OperatorTray.OPERATOR_HELP).

const OperatorBase := preload("res://src/operators/operator_base.gd")
const OperatorFactory := preload("res://src/operators/operator_factory.gd")
const Adder := preload("res://src/operators/adder.gd")
const Subtractor := preload("res://src/operators/subtractor.gd")
const Multiplier := preload("res://src/operators/multiplier.gd")
const Divider := preload("res://src/operators/divider.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")

const OP_POS: Vector2i = Vector2i(3, 2)


func _op(op_type: int, dir: Vector2i = DOWN) -> OperatorBase:
	return OperatorFactory.create(op_type, OP_POS, dir)


func _process(op_type: int, particles: Array, next_id: int = 100) -> OperatorBase.Result:
	return _op(op_type).process(group_of(particles), next_id)


# --- Factory -----------------------------------------------------------------

func test_factory_creates_each_type() -> void:
	assert_true(_op(ADDER) is Adder)
	assert_true(_op(SUBTRACTOR) is Subtractor)
	assert_true(_op(MULTIPLIER) is Multiplier)
	assert_true(_op(DIVIDER) is Divider)
	for op_type: int in 4:
		var op: OperatorBase = _op(op_type, LEFT)
		assert_eq(op.type, op_type)
		assert_eq(op.pos, OP_POS)
		assert_eq(op.dir, LEFT)
		assert_eq(op.snapshot(), {"type": op_type, "pos": OP_POS, "dir": LEFT})


func test_factory_rejects_bad_input() -> void:
	assert_null(OperatorFactory.create(7, OP_POS, DOWN))
	assert_null(OperatorFactory.create(-1, OP_POS, DOWN))
	assert_null(OperatorFactory.create(ADDER, OP_POS, Vector2i.ZERO))
	assert_null(OperatorFactory.create(ADDER, OP_POS, Vector2i(1, 1)))


# --- Adder -------------------------------------------------------------------

func test_adder_lone_particle_passes_unchanged() -> void:
	for density: int in [1, 2, 3, 4, 5, 8, 9]:
		var input: ParticleData = particle(7, BLUE, density, EXCITED, [MULTIPLIER])
		var result: OperatorBase.Result = _process(ADDER, [input])
		assert_eq(result.kind, &"pass")
		assert_eq(result.outputs.size(), 1)
		var output: ParticleData = result.outputs[0]
		assert_eq(output.id, 7, "keeps its id")
		assert_eq(output.type, BLUE)
		assert_eq(output.density, density)
		assert_eq(output.state, EXCITED, "state is unchanged")
		assert_eq(output.chain, PackedInt32Array([MULTIPLIER]), "a lone pass adds no history")
		assert_eq(output.pos, OP_POS)
		assert_eq(output.dir, DOWN, "only redirected")
		assert_eq(result.removed.size(), 0)
		assert_eq(result.acted.size(), 0)
		assert_true(result.entropy_events.is_empty())
		assert_eq(result.ids_used, 0)


func test_adder_merges_same_type() -> void:
	var result: OperatorBase.Result = _process(ADDER, [particle(1, RED, 1), particle(2, RED, 1)])
	assert_eq(result.kind, &"merge")
	assert_eq(result.outputs.size(), 1)
	var merged: ParticleData = result.outputs[0]
	assert_eq(merged.density, 2)
	assert_eq(merged.type, RED)
	assert_eq(merged.state, DENSE)
	assert_eq(merged.id, 100, "a merge creates a new particle")
	assert_eq(merged.pos, OP_POS)
	assert_eq(merged.dir, DOWN)
	assert_eq(merged.chain, PackedInt32Array([ADDER]))
	assert_eq(result.removed, PackedInt32Array([1, 2]))
	assert_eq(result.acted.size(), 2)
	assert_eq(result.ids_used, 1)
	assert_eq(result.entropy_events, {&"adder_absorb": 1})


func test_adder_density_sums_and_caps_at_nine() -> void:
	# [inputs] -> expected density
	var cases: Array = [
		[[1, 1], 2], [[1, 2], 3], [[2, 2], 4], [[2, 3], 5], [[4, 4], 8], [[4, 5], 9],
		[[5, 5], 9], [[8, 1], 9], [[8, 9], 9], [[9, 9], 9], [[3, 3, 3], 9], [[1, 1, 1], 3],
		[[9, 9, 9], 9],
	]
	for case: Array in cases:
		var inputs: Array = case[0]
		var expected: int = case[1]
		var particles: Array = []
		var total: int = 0
		for i: int in inputs.size():
			var density: int = inputs[i]
			particles.append(particle(i + 1, GREEN, density))
			total += density
		var result: OperatorBase.Result = _process(ADDER, particles)
		assert_eq(result.outputs.size(), 1, str(inputs))
		assert_eq(result.outputs[0].density, expected, str(inputs))
		assert_eq(result.outputs[0].state, DENSE, str(inputs))
		assert_eq(result.entropy_events[&"adder_absorb"], inputs.size() - 1, "absorbs k - 1")
		assert_eq(result.actions[0]["discarded"], total - expected, "excess is discarded")


func test_adder_groups_per_type() -> void:
	var result: OperatorBase.Result = _process(ADDER, [
		particle(1, RED, 2), particle(2, BLUE, 4), particle(3, RED, 3), particle(4, YELLOW, 1), particle(5, YELLOW, 1),
	])
	assert_eq(result.kind, &"merge")
	assert_eq(result.outputs.size(), 3)
	# Outputs are ordered by type: red (merged), blue (lone), yellow (merged).
	assert_eq(types_of(result.outputs), [RED, BLUE, YELLOW])
	assert_eq(densities_of(result.outputs), [5, 4, 2])
	assert_eq(result.outputs[0].id, 100)
	assert_eq(result.outputs[1].id, 2, "the lone blue keeps its id")
	assert_eq(result.outputs[1].state, DRIFTING)
	assert_eq(result.outputs[2].id, 101)
	assert_eq(result.removed, PackedInt32Array([1, 3, 4, 5]))
	assert_eq(result.acted.size(), 4, "the lone blue was not acted on")
	assert_eq(result.ids_used, 2)
	assert_eq(result.entropy_events[&"adder_absorb"], 2)


func test_adder_never_merges_different_types() -> void:
	var result: OperatorBase.Result = _process(ADDER, [particle(1, RED, 2), particle(2, BLUE, 2)])
	assert_eq(result.kind, &"pass")
	assert_eq(result.outputs.size(), 2)
	assert_eq(densities_of(result.outputs), [2, 2])
	assert_true(result.entropy_events.is_empty())


func test_adder_refined_only_if_all_inputs_refined() -> void:
	var all_refined: OperatorBase.Result = _process(ADDER, [particle(1, RED, 3, REFINED), particle(2, RED, 4, REFINED)])
	assert_eq(all_refined.outputs[0].state, REFINED)
	assert_eq(all_refined.outputs[0].density, 7)
	var mixed: OperatorBase.Result = _process(ADDER, [particle(1, RED, 3, REFINED), particle(2, RED, 4, DRIFTING)])
	assert_eq(mixed.outputs[0].state, DENSE)
	var excited: OperatorBase.Result = _process(ADDER, [particle(1, RED, 1, EXCITED), particle(2, RED, 1, EXCITED)])
	assert_eq(excited.outputs[0].state, DENSE, "merged Excited particles slow down")
	assert_eq(excited.outputs[0].speed, 1)


func test_adder_merged_history_takes_best_combo_progress() -> void:
	# A fresh particle merged with a fragment inherits the fragment's history.
	var result: OperatorBase.Result = _process(ADDER, [particle(1, RED, 1), particle(2, RED, 2, FRAGMENTED, [DIVIDER])])
	assert_eq(result.outputs[0].chain, PackedInt32Array([DIVIDER, ADDER]))
	# "/ +" progresses further towards a combo than "* * * +", even though it is shorter.
	result = _process(ADDER, [
		particle(1, RED, 1, EXCITED, [MULTIPLIER, MULTIPLIER, MULTIPLIER]),
		particle(2, RED, 2, FRAGMENTED, [DIVIDER]),
	])
	assert_eq(result.outputs[0].chain, PackedInt32Array([DIVIDER, ADDER]))
	# Equal progress: the longer history wins, then the lower id.
	result = _process(ADDER, [particle(1, RED, 1, DRIFTING, []), particle(2, RED, 1, EXCITED, [MULTIPLIER])])
	assert_eq(result.outputs[0].chain, PackedInt32Array([MULTIPLIER, ADDER]))


func test_adder_is_pure() -> void:
	var a: ParticleData = particle(1, RED, 4)
	var b: ParticleData = particle(2, RED, 4)
	var op: OperatorBase = _op(ADDER)
	var first: OperatorBase.Result = op.process(group_of([a, b]), 10)
	var second: OperatorBase.Result = op.process(group_of([a, b]), 10)
	assert_eq(a.density, 4)
	assert_eq(a.pos, Vector2i(1, 1), "inputs are not moved")
	assert_eq(a.dir, RIGHT)
	assert_eq(a.chain.size(), 0)
	assert_eq(first.outputs[0].snapshot(), second.outputs[0].snapshot())
	assert_eq(op.dir, DOWN)


func test_adder_empty_group() -> void:
	var result: OperatorBase.Result = _process(ADDER, [])
	assert_eq(result.outputs.size(), 0)
	assert_eq(result.kind, &"pass")


# --- Subtractor --------------------------------------------------------------

func test_subtractor_shatters_density_one_and_two() -> void:
	for density: int in [1, 2]:
		var result: OperatorBase.Result = _process(SUBTRACTOR, [particle(5, RED, density)])
		assert_eq(result.kind, &"shatter", "density %d" % density)
		assert_eq(result.outputs.size(), 0)
		assert_eq(result.removed, PackedInt32Array([5]))
		assert_eq(result.acted.size(), 1)
		assert_eq(result.entropy_events, {&"subtractor_shatter": 1})
		assert_eq(result.actions[0]["kind"], &"shatter")


func test_subtractor_refines_density_three_and_four() -> void:
	for density: int in [3, 4]:
		var result: OperatorBase.Result = _process(SUBTRACTOR, [particle(5, BLUE, density)])
		assert_eq(result.kind, &"refine", "density %d" % density)
		assert_eq(result.outputs.size(), 1)
		var output: ParticleData = result.outputs[0]
		assert_eq(output.density, density, "same density")
		assert_eq(output.state, REFINED)
		assert_eq(output.id, 5, "keeps its id")
		assert_eq(output.type, BLUE)
		assert_eq(output.dir, DOWN)
		assert_eq(output.pos, OP_POS)
		assert_eq(output.chain, PackedInt32Array([SUBTRACTOR]))
		assert_eq(result.removed.size(), 0)
		assert_eq(result.entropy_events, {&"subtractor_refine": 1})
		assert_eq(result.ids_used, 0)


func test_subtractor_collapses_density_five_and_up() -> void:
	var expected: Dictionary = {5: 3, 6: 3, 7: 4, 8: 4, 9: 5}
	for density: int in expected:
		var result: OperatorBase.Result = _process(SUBTRACTOR, [particle(5, GREEN, density, DENSE, [ADDER])])
		assert_eq(result.kind, &"collapse", "density %d" % density)
		assert_eq(result.outputs.size(), 1)
		assert_eq(result.outputs[0].density, expected[density], "ceil(%d / 2)" % density)
		assert_eq(result.outputs[0].state, REFINED)
		assert_eq(result.outputs[0].id, 5)
		assert_eq(result.outputs[0].chain, PackedInt32Array([ADDER, SUBTRACTOR]))
		assert_eq(result.entropy_events, {&"subtractor_collapse": 1})


func test_subtractor_refined_passes_unchanged() -> void:
	for density: int in [1, 2, 3, 4, 5, 8, 9]:
		var input: ParticleData = particle(5, RED, density, REFINED, [SUBTRACTOR])
		var result: OperatorBase.Result = _process(SUBTRACTOR, [input])
		assert_eq(result.kind, &"pass", "density %d" % density)
		assert_eq(result.outputs.size(), 1, "a Refined %d is not shattered" % density)
		assert_eq(result.outputs[0].density, density)
		assert_eq(result.outputs[0].state, REFINED)
		assert_eq(result.outputs[0].chain, PackedInt32Array([SUBTRACTOR]), "no history added")
		assert_eq(result.outputs[0].dir, DOWN, "still redirected")
		assert_eq(result.acted.size(), 0)
		assert_true(result.entropy_events.is_empty())


func test_subtractor_handles_each_particle_separately() -> void:
	var result: OperatorBase.Result = _process(SUBTRACTOR, [
		particle(1, RED, 2), particle(2, RED, 3), particle(3, RED, 9), particle(4, RED, 4, REFINED), particle(5, BLUE, 1),
	])
	assert_eq(result.kind, &"collapse", "collapse outranks refine and shatter")
	assert_eq(densities_of(result.outputs), [3, 5, 4])
	assert_eq(result.removed, PackedInt32Array([1, 5]))
	assert_eq(result.acted.size(), 4)
	assert_eq(result.entropy_events, {
		&"subtractor_shatter": 2, &"subtractor_refine": 1, &"subtractor_collapse": 1,
	})
	assert_eq(result.actions.size(), 5)
	# Same-type particles are NOT merged by a Subtractor.
	assert_eq(result.outputs.size(), 3)


func test_subtractor_excited_particle_slows_down_when_refined() -> void:
	var result: OperatorBase.Result = _process(SUBTRACTOR, [particle(1, RED, 3, EXCITED, [MULTIPLIER])])
	assert_eq(result.outputs[0].state, REFINED)
	assert_eq(result.outputs[0].speed, 1)


func test_subtractor_kind_priority() -> void:
	assert_eq(_process(SUBTRACTOR, [particle(1, RED, 1), particle(2, RED, 3)]).kind, &"refine")
	assert_eq(_process(SUBTRACTOR, [particle(1, RED, 1), particle(2, RED, 3, REFINED)]).kind, &"shatter")
	assert_eq(_process(SUBTRACTOR, [particle(1, RED, 5), particle(2, RED, 3)]).kind, &"collapse")


# --- Multiplier --------------------------------------------------------------

func test_multiplier_output_table() -> void:
	var expected: Dictionary = {
		1: [1, 1], 2: [1, 1], 3: [2, 1], 4: [2, 2], 5: [3, 2],
		6: [3, 3], 7: [3, 2, 2], 8: [3, 3, 2], 9: [3, 3, 3],
	}
	for density: int in expected:
		var result: OperatorBase.Result = _process(MULTIPLIER, [particle(1, YELLOW, density)])
		var shares: Array = expected[density]
		assert_eq(densities_of(result.outputs), shares, "density %d" % density)
		assert_eq(result.outputs.size(), maxi(2, ceili(density / 3.0)), "N = max(2, ceil(d / 3))")
		assert_eq(result.kind, &"duplicate")
		assert_eq(result.entropy_events, {&"multiplier_extra": shares.size() - 1})
		assert_eq(result.removed, PackedInt32Array([1]))
		assert_eq(result.ids_used, shares.size())


func test_multiplier_conserves_density_except_density_one() -> void:
	for density: int in range(2, 10):
		var result: OperatorBase.Result = _process(MULTIPLIER, [particle(1, RED, density)])
		var total: int = 0
		for output: ParticleData in result.outputs:
			total += output.density
			assert_true(output.density >= 1)
		assert_eq(total, density, "density %d is conserved" % density)
	var one: OperatorBase.Result = _process(MULTIPLIER, [particle(1, RED, 1)])
	assert_eq(densities_of(one.outputs), [1, 1], "density 1 is the only case that creates density")


func test_multiplier_outputs_are_excited_copies() -> void:
	var result: OperatorBase.Result = _process(MULTIPLIER, [particle(4, GREEN, 9, REFINED, [ADDER])], 50)
	assert_eq(result.outputs.size(), 3)
	for i: int in result.outputs.size():
		var output: ParticleData = result.outputs[i]
		assert_eq(output.id, 50 + i, "new sequential ids")
		assert_eq(output.type, GREEN, "type is kept")
		assert_eq(output.state, EXCITED, "even a Refined input comes out Excited")
		assert_eq(output.speed, 2)
		assert_eq(output.pos, OP_POS)
		assert_eq(output.dir, DOWN)
		assert_eq(output.chain, PackedInt32Array([ADDER, MULTIPLIER]))
	assert_eq(result.acted.size(), 1)


func test_multiplier_processes_each_particle() -> void:
	var result: OperatorBase.Result = _process(MULTIPLIER, [particle(1, RED, 3), particle(2, BLUE, 7)], 10)
	assert_eq(densities_of(result.outputs), [2, 1, 3, 2, 2])
	assert_eq(types_of(result.outputs), [RED, RED, BLUE, BLUE, BLUE])
	assert_eq(result.ids_used, 5)
	assert_eq(result.outputs[4].id, 14)
	assert_eq(result.entropy_events, {&"multiplier_extra": 3})
	assert_eq(result.removed, PackedInt32Array([1, 2]))


## The tray's one line on the Echo (its tile's tooltip and description) says
## what the rule does to every particle. It said "Duplicates a particle into
## fast copies.", which is true of a 1 alone: a 9 comes out as 3, 3 and 3.
func test_the_tray_s_line_on_the_echo_is_true_of_every_particle() -> void:
	var help: String = OperatorTray.OPERATOR_HELP[MULTIPLIER]
	var doubled: Array[int] = []
	for density: int in range(1, GameTypes.MAX_DENSITY + 1):
		var shares: PackedInt32Array = Multiplier.output_densities(density)
		assert_true(shares.size() >= 2, "a %d comes out as two parts or more" % density)
		var total: int = 0
		var same: bool = true
		for share: int in shares:
			total += share
			same = same and share == density
		if same:
			doubled.append(density)
		else:
			assert_eq(total, density, "the parts of a %d share its number" % density)
	assert_eq(doubled, [1] as Array[int], "only a 1 comes out as itself, twice")
	assert_eq(Array(Multiplier.output_densities(1)), [1, 1], "a 1 becomes two 1s")
	for word: String in ["cop", "duplicat", "double"]:
		assert_false(help.to_lower().contains(word),
			"only a 1 is copied, so the line calls no part a copy ('%s' in: %s)" % [word, help])
	assert_true(help.contains("a 1 becomes two 1s"), "the line names the one case that gains: %s" % help)
	assert_true(help.contains("fast"), "every part leaves fast (Excited), and the line says so: %s" % help)


# --- Divider -----------------------------------------------------------------

func test_divider_output_table() -> void:
	var expected: Dictionary = {
		1: [1], 2: [2], 3: [2, 1], 4: [2, 2], 5: [2, 2, 1], 6: [2, 2, 2],
		7: [2, 2, 2, 1], 8: [2, 2, 2, 2], 9: [2, 2, 2, 2, 1],
	}
	for density: int in expected:
		var result: OperatorBase.Result = _process(DIVIDER, [particle(1, RED, density)])
		var shares: Array = expected[density]
		assert_eq(densities_of(result.outputs), shares, "density %d" % density)
		assert_eq(result.outputs.size(), ceili(density / 2.0), "N = ceil(d / 2)")
		assert_eq(result.kind, &"fragment")
		for output: ParticleData in result.outputs:
			assert_eq(output.state, FRAGMENTED)
			assert_eq(output.chain, PackedInt32Array([DIVIDER]))
			assert_eq(output.dir, DOWN)
			assert_eq(output.pos, OP_POS)
		if shares.size() > 1:
			assert_eq(result.entropy_events, {&"divider_extra": shares.size() - 1})
			assert_eq(result.removed, PackedInt32Array([1]))
			assert_eq(result.ids_used, shares.size())
		else:
			assert_true(result.entropy_events.is_empty(), "no extra particle, no chaos")
			assert_eq(result.removed.size(), 0)
			assert_eq(result.outputs[0].id, 1, "a 1 -> 1 split keeps the id")
			assert_eq(result.ids_used, 0)


func test_divider_type_cycling() -> void:
	# Odd indices change to the next type after the input type.
	var red: OperatorBase.Result = _process(DIVIDER, [particle(1, RED, 9)])
	assert_eq(types_of(red.outputs), [RED, BLUE, RED, BLUE, RED])
	var blue: OperatorBase.Result = _process(DIVIDER, [particle(1, BLUE, 5)])
	assert_eq(types_of(blue.outputs), [BLUE, GREEN, BLUE])
	var green: OperatorBase.Result = _process(DIVIDER, [particle(1, GREEN, 4)])
	assert_eq(types_of(green.outputs), [GREEN, YELLOW])
	var yellow: OperatorBase.Result = _process(DIVIDER, [particle(1, YELLOW, 8)])
	assert_eq(types_of(yellow.outputs), [YELLOW, RED, YELLOW, RED], "yellow wraps to red")
	var single: OperatorBase.Result = _process(DIVIDER, [particle(1, YELLOW, 2)])
	assert_eq(types_of(single.outputs), [YELLOW], "index 0 keeps the type")


func test_divider_counts_as_acting_even_on_small_particles() -> void:
	var result: OperatorBase.Result = _process(DIVIDER, [particle(3, RED, 1)])
	assert_eq(result.acted.size(), 1)
	assert_eq(result.outputs[0].state, FRAGMENTED)
	assert_eq(result.outputs[0].chain, PackedInt32Array([DIVIDER]))


func test_divider_conserves_density() -> void:
	for density: int in range(1, 10):
		var result: OperatorBase.Result = _process(DIVIDER, [particle(1, RED, density)])
		var total: int = 0
		for output: ParticleData in result.outputs:
			total += output.density
			assert_true(output.density == 1 or output.density == 2, "each output has density 1-2")
		assert_eq(total, density)


func test_divider_processes_each_particle() -> void:
	var result: OperatorBase.Result = _process(DIVIDER, [particle(1, RED, 3), particle(2, GREEN, 4)], 20)
	assert_eq(types_of(result.outputs), [RED, BLUE, GREEN, YELLOW])
	assert_eq(densities_of(result.outputs), [2, 1, 2, 2])
	assert_eq(result.outputs[0].id, 20)
	assert_eq(result.outputs[3].id, 23)
	assert_eq(result.entropy_events, {&"divider_extra": 2})


# --- Result helpers ----------------------------------------------------------

func test_result_chaos_delta_uses_weights() -> void:
	var result: OperatorBase.Result = _process(SUBTRACTOR, [particle(1, RED, 1), particle(2, RED, 9)])
	assert_near(result.chaos_delta(GameTypes.DEFAULT_ENTROPY_WEIGHTS), -9.0)
	assert_near(result.chaos_delta({&"subtractor_shatter": 1.0, &"subtractor_collapse": 10.0}), 11.0)
	var split: OperatorBase.Result = _process(MULTIPLIER, [particle(1, RED, 9)])
	assert_near(split.chaos_delta(GameTypes.DEFAULT_ENTROPY_WEIGHTS), 8.0)
	assert_eq(split.output_ids(), [100, 101, 102])


func test_operator_descriptions() -> void:
	var op: OperatorBase = _op(ADDER, RIGHT)
	assert_eq(op.get_symbol(), "+")
	assert_eq(op.get_display_name(), "Kin")
	assert_eq(op.get_id_name(), "Adder", "the working name stays the id")
	assert_eq(op.describe(), "Kin, plus, piece facing right, row 3, column 4")
