extends "res://tests/test_base.gd"
## Cascade resolution (15.3): movement outcomes, Excited speed, operator
## grouping and ordering, the 200-step cap, event log shape, determinism.
##
## The default test level is 7x7 with a red source at [0, 3] going right and a
## collector at [6, 3].

const CascadeResolver := preload("res://src/systems/cascade_resolver.gd")
const GridManager := preload("res://src/grid/grid_manager.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")


## Plays one turn. `ops` entries are [op_type, Vector2i, dir].
func _run(overrides: Dictionary = {}, ops: Array = []) -> TurnResult:
	var session: GameSession = make_session(overrides)
	for op: Array in ops:
		var op_type: int = op[0]
		var pos: Vector2i = op[1]
		var dir: Vector2i = op[2]
		if not session.place_operator(op_type, pos, dir):
			fail("could not place operator at %s" % str(pos))
	return session.resolve_pulse()


func _first(result: TurnResult, kind: StringName) -> Dictionary:
	var list: Array[Dictionary] = events_of(result, kind)
	if list.is_empty():
		fail("no '%s' event" % kind)
		return {}
	return list[0]


## Index of the step that holds the first event of `kind` (-1 if none).
func _step_of(result: TurnResult, kind: StringName) -> int:
	for i: int in result.steps.size():
		var step: Array = result.steps[i]
		for event: Dictionary in step:
			var event_kind: StringName = event["t"]
			if event_kind == kind:
				return i
	return -1


# --- Spawning ----------------------------------------------------------------

func test_step_zero_holds_the_spawns() -> void:
	var result: TurnResult = _run({"sources": [source([0, 3], "red", "right", [3], 4)]})
	var step0: Array = result.steps[0]
	assert_eq(step0.size(), 3, "no entropy event when entropy is disabled")
	for i: int in 3:
		var event: Dictionary = step0[i]
		assert_eq(event["t"], &"spawn")
		assert_eq(event["id"], i + 1, "ids start at 1")
		assert_eq(event["type"], RED)
		assert_eq(event["density"], 4, "source density")
		assert_eq(event["state"], DRIFTING)
		assert_eq(event["pos"], Vector2i(0, 3), "stacked on the source cell")
		assert_eq(event["dir"], RIGHT)
		assert_eq(event["source_index"], 0)
	assert_eq(result.emitted_count, 3)


func test_sources_spawn_in_index_order() -> void:
	var result: TurnResult = _run({"sources": [
		source([0, 3], "red", "right", [2]),
		source([0, 5], "blue", "right", [0]),
		source([0, 1], "green", "right", [1]),
	]})
	var spawns: Array[Dictionary] = events_of(result, &"spawn")
	assert_eq(spawns.size(), 3, "a wave entry of 0 emits nothing")
	assert_eq(spawns[0]["source_index"], 0)
	assert_eq(spawns[1]["source_index"], 0)
	assert_eq(spawns[2]["source_index"], 2)
	assert_eq(spawns[2]["id"], 3)
	assert_eq(spawns[2]["type"], GREEN)


func test_empty_wave_resolves_with_no_steps() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [0, 1])],
	})
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.steps.size(), 1, "only step 0")
	assert_eq(result.step_count, 0)
	assert_eq(result.emitted_count, 0)
	assert_false(result.perfect, "nothing collected")
	assert_eq(result.score_gained, 0)


# --- Movement outcomes -------------------------------------------------------

func test_particle_travels_one_cell_per_step_and_is_collected() -> void:
	var result: TurnResult = _run()
	assert_eq(result.step_count, 6)
	assert_eq(result.steps.size(), 7)
	var moves: Array[Dictionary] = events_of(result, &"move")
	assert_eq(moves.size(), 6)
	for i: int in 6:
		assert_eq(moves[i]["id"], 1)
		assert_eq(moves[i]["from"], Vector2i(i, 3))
		assert_eq(moves[i]["to"], Vector2i(i + 1, 3))
		assert_eq(moves[i]["path"], [Vector2i(i + 1, 3)])
	var collect: Dictionary = _first(result, &"collect")
	assert_eq(collect["id"], 1)
	assert_eq(collect["pos"], Vector2i(6, 3))
	assert_eq(collect["zone_index"], 0)
	assert_eq(collect["points"], 10)
	assert_eq(collect["density"], 1)
	assert_eq(collect["refined"], false)
	assert_eq(_step_of(result, &"collect"), 6)
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 0)
	assert_eq(result.zone_delivered, PackedInt32Array([1]))


func test_leaving_the_grid_loses_the_particle() -> void:
	var result: TurnResult = _run({"sources": [source([0, 3], "red", "left", [1])]})
	var lost: Dictionary = _first(result, &"lost")
	assert_eq(lost["reason"], &"exit")
	assert_eq(lost["pos"], Vector2i(-1, 3), "pos is the first cell outside the grid")
	assert_eq(lost["id"], 1)
	assert_eq(_first(result, &"move")["to"], Vector2i(-1, 3))
	assert_eq(result.step_count, 1)
	assert_eq(result.lost_count, 1)
	assert_eq(result.collected_count, 0)


func test_exit_on_every_edge() -> void:
	var cases: Dictionary = {"up": Vector2i(3, -1), "down": Vector2i(3, 7), "left": Vector2i(-1, 3), "right": Vector2i(7, 3)}
	for direction: String in cases:
		var result: TurnResult = _run({
			"sources": [source([3, 3], "red", direction, [1])],
			"collection_zones": [collector([0, 0], ["red"])],
		})
		var lost: Dictionary = _first(result, &"lost")
		assert_eq(lost["reason"], &"exit", direction)
		assert_eq(lost["pos"], cases[direction], direction)


func test_hitting_a_wall_loses_the_particle() -> void:
	var result: TurnResult = _run({"obstacles": [{"position": [3, 3], "type": "wall"}]})
	var lost: Dictionary = _first(result, &"lost")
	assert_eq(lost["reason"], &"wall")
	assert_eq(lost["pos"], Vector2i(3, 3))
	assert_eq(result.step_count, 3)
	assert_eq(result.collected_count, 0)


func test_collector_rejects_other_types() -> void:
	var result: TurnResult = _run({"collection_zones": [collector([6, 3], ["blue", "green"])]})
	var lost: Dictionary = _first(result, &"lost")
	assert_eq(lost["reason"], &"rejected")
	assert_eq(lost["pos"], Vector2i(6, 3))
	assert_eq(result.collected_count, 0)
	assert_eq(result.lost_count, 1)
	assert_eq(result.zone_delivered, PackedInt32Array([0]))
	assert_eq(result.score_gained, 0)


func test_source_cells_are_passed_through() -> void:
	var result: TurnResult = _run({
		"sources": [source([0, 3], "red", "right", [1]), source([3, 3], "blue", "down", [1])],
	})
	var collects: Array[Dictionary] = events_of(result, &"collect")
	assert_eq(collects.size(), 1, "the red particle crosses the blue source and is collected")
	assert_eq(collects[0]["id"], 1)
	assert_eq(_step_of(result, &"collect"), 6)
	var crossed: bool = false
	for move: Dictionary in events_of(result, &"move"):
		if move["id"] == 1 and move["to"] == Vector2i(3, 3):
			crossed = true
	assert_true(crossed)
	# The blue particle runs off the bottom edge.
	var lost: Dictionary = _first(result, &"lost")
	assert_eq(lost["id"], 2)
	assert_eq(lost["reason"], &"exit")
	assert_eq(lost["pos"], Vector2i(3, 7))


func test_particles_share_cells_without_interacting() -> void:
	# Red goes right along row 3, blue goes down column 3; they meet on [3, 3]
	# on step 3 and pass through each other.
	var result: TurnResult = _run({
		"sources": [source([0, 3], "red", "right", [1]), source([3, 0], "blue", "down", [1])],
		"collection_zones": [collector([6, 3], ["red"]), collector([3, 6], ["blue"])],
	})
	assert_eq(result.collected_count, 2)
	assert_eq(result.lost_count, 0)
	assert_eq(events_of(result, &"operate").size(), 0)
	assert_eq(result.zone_delivered, PackedInt32Array([1, 1]))


func test_collected_density_counts_as_units() -> void:
	var result: TurnResult = _run({"sources": [source([0, 3], "red", "right", [2], 4)]})
	assert_eq(result.collected_count, 2)
	assert_eq(result.zone_delivered, PackedInt32Array([8]))
	assert_eq(result.collected_points, 80)


# --- Operators in the cascade -----------------------------------------------

func test_operator_turns_particles_and_outputs_move_next_step() -> void:
	var result: TurnResult = _run({"collection_zones": [collector([2, 6], ["red"])]}, [[ADDER, Vector2i(2, 3), DOWN]])
	assert_eq(_step_of(result, &"operate"), 2, "arrives on step 2 and is processed in that step")
	var operate: Dictionary = _first(result, &"operate")
	assert_eq(operate["pos"], Vector2i(2, 3))
	assert_eq(operate["op"], ADDER)
	assert_eq(operate["dir"], DOWN)
	assert_eq(operate["kind"], &"pass")
	assert_eq(operate["inputs"], [1])
	assert_eq(operate["removed"], [])
	var outputs: Array = operate["outputs"]
	assert_eq(outputs.size(), 1)
	assert_eq(outputs[0]["id"], 1)
	assert_eq(outputs[0]["pos"], Vector2i(2, 3))
	assert_eq(outputs[0]["dir"], DOWN)
	# Step 3 is the first move out of the operator.
	var step3: Array = result.steps[3]
	assert_eq(step3[0]["t"], &"move")
	assert_eq(step3[0]["from"], Vector2i(2, 3))
	assert_eq(step3[0]["to"], Vector2i(2, 4))
	assert_eq(_step_of(result, &"collect"), 5)
	assert_eq(result.collected_count, 1)


func test_stack_arrives_as_one_group_and_merges() -> void:
	var result: TurnResult = _run({"sources": [source([0, 3], "red", "right", [4])]}, [[ADDER, Vector2i(3, 3), RIGHT]])
	var operate: Dictionary = _first(result, &"operate")
	assert_eq(operate["kind"], &"merge")
	assert_eq(operate["inputs"], [1, 2, 3, 4])
	assert_eq(operate["removed"], [1, 2, 3, 4])
	var outputs: Array = operate["outputs"]
	assert_eq(outputs.size(), 1)
	assert_eq(outputs[0]["id"], 5, "new ids continue after the spawned ones")
	assert_eq(outputs[0]["density"], 4)
	assert_eq(outputs[0]["state"], DENSE)
	var collect: Dictionary = _first(result, &"collect")
	assert_eq(collect["id"], 5)
	assert_eq(collect["density"], 4)
	assert_eq(collect["points"], 40)
	assert_eq(result.collected_count, 1)


func test_arrivals_from_different_directions_in_one_step_are_one_group() -> void:
	# Red from the left and red from the top both reach [3, 3] on step 3.
	var result: TurnResult = _run({
		"sources": [source([0, 3], "red", "right", [1]), source([3, 0], "red", "down", [1])],
	}, [[ADDER, Vector2i(3, 3), RIGHT]])
	var operates: Array[Dictionary] = events_of(result, &"operate")
	assert_eq(operates.size(), 1)
	assert_eq(operates[0]["kind"], &"merge")
	assert_eq(operates[0]["inputs"], [1, 2])
	assert_eq(_first(result, &"collect")["density"], 2)


func test_arrivals_on_different_steps_are_separate_groups() -> void:
	# The top source is one cell closer, so its particle arrives a step earlier.
	var result: TurnResult = _run({
		"sources": [source([0, 3], "red", "right", [1]), source([3, 1], "red", "down", [1])],
	}, [[ADDER, Vector2i(3, 3), RIGHT]])
	var operates: Array[Dictionary] = events_of(result, &"operate")
	assert_eq(operates.size(), 2)
	assert_eq(operates[0]["kind"], &"pass")
	assert_eq(operates[0]["inputs"], [2])
	assert_eq(operates[1]["kind"], &"pass")
	assert_eq(operates[1]["inputs"], [1])
	assert_eq(result.collected_count, 2, "two separate density-1 particles")


func test_operators_process_in_row_major_order() -> void:
	# Three operators all receive a particle on step 1. Source order (and so
	# particle id order) is deliberately different from row-major order.
	var result: TurnResult = _run({
		"sources": [
			source([0, 5], "red", "right", [1]),
			source([6, 1], "red", "left", [1]),
			source([0, 1], "red", "right", [1]),
		],
		"collection_zones": [collector([3, 6], ["red"])],
	}, [[ADDER, Vector2i(1, 5), UP], [ADDER, Vector2i(5, 1), UP], [ADDER, Vector2i(1, 1), UP]])
	var step1: Array = result.steps[1]
	var order: Array[Vector2i] = []
	for event: Dictionary in step1:
		if event["t"] == &"operate":
			var pos: Vector2i = event["pos"]
			order.append(pos)
	assert_eq(order, [Vector2i(1, 1), Vector2i(5, 1), Vector2i(1, 5)], "top row first, left to right")


func test_event_order_inside_a_step() -> void:
	# Step 1: particle 1 reaches an Adder, particle 2 exits the grid.
	var result: TurnResult = _run({
		"sources": [source([0, 3], "red", "right", [1]), source([0, 5], "blue", "left", [1])],
		"entropy": entropy_dict(),
	}, [[ADDER, Vector2i(1, 3), RIGHT]])
	var kinds: Array[StringName] = []
	var step1: Array = result.steps[1]
	for event: Dictionary in step1:
		var kind: StringName = event["t"]
		kinds.append(kind)
	assert_eq(kinds, [&"move", &"move", &"lost", &"operate", &"entropy"], "moves, then outcomes, then operators, then entropy")
	var step0: Array = result.steps[0]
	assert_eq(step0[step0.size() - 1]["t"], &"entropy", "step 0 ends with entropy too")


func test_operator_facing_the_edge_loses_its_output() -> void:
	var result: TurnResult = _run({}, [[ADDER, Vector2i(3, 3), UP], [ADDER, Vector2i(3, 0), UP]])
	var lost: Dictionary = _first(result, &"lost")
	assert_eq(lost["reason"], &"exit")
	assert_eq(lost["pos"], Vector2i(3, -1))
	assert_eq(events_of(result, &"operate").size(), 2)


# --- Excited particles -------------------------------------------------------

func test_excited_particles_move_two_cells_per_step() -> void:
	var result: TurnResult = _run({}, [[MULTIPLIER, Vector2i(1, 3), RIGHT]])
	var operate: Dictionary = _first(result, &"operate")
	assert_eq(operate["kind"], &"duplicate")
	var outputs: Array = operate["outputs"]
	assert_eq(outputs.size(), 2)
	assert_eq(outputs[0]["state"], EXCITED)
	assert_eq(outputs[0]["speed"], 2)
	# Step 2: [1,3] -> [3,3] through [2,3].
	var step2: Array = result.steps[2]
	assert_eq(step2[0]["from"], Vector2i(1, 3))
	assert_eq(step2[0]["to"], Vector2i(3, 3))
	assert_eq(step2[0]["path"], [Vector2i(2, 3), Vector2i(3, 3)])
	# Step 3: -> [5,3]. Step 4: the collector is the FIRST cell, so they stop early.
	var step4: Array = result.steps[4]
	assert_eq(step4[0]["path"], [Vector2i(6, 3)], "stops early on the collector")
	assert_eq(_step_of(result, &"collect"), 4)
	assert_eq(result.collected_count, 2)
	assert_eq(result.step_count, 4)


func test_excited_stops_early_on_an_operator() -> void:
	# The Adder is the first cell after the Multiplier: the Excited pair must
	# stop there instead of jumping over it.
	var result: TurnResult = _run({"collection_zones": [collector([2, 6], ["red"])]}, [
		[MULTIPLIER, Vector2i(1, 3), RIGHT], [ADDER, Vector2i(2, 3), DOWN],
	])
	var operates: Array[Dictionary] = events_of(result, &"operate")
	assert_eq(operates.size(), 2)
	assert_eq(operates[1]["pos"], Vector2i(2, 3))
	assert_eq(operates[1]["kind"], &"merge")
	var step2: Array = result.steps[2]
	assert_eq(step2[0]["path"], [Vector2i(2, 3)], "one cell only")
	var collect: Dictionary = _first(result, &"collect")
	assert_eq(collect["density"], 2)
	# Merged particles are Dense (speed 1): [2,4] [2,5] [2,6] takes three steps.
	assert_eq(_step_of(result, &"collect"), 5)


func test_excited_stops_on_an_operator_two_cells_away() -> void:
	var result: TurnResult = _run({}, [[MULTIPLIER, Vector2i(1, 3), RIGHT], [SUBTRACTOR, Vector2i(3, 3), RIGHT]])
	var operates: Array[Dictionary] = events_of(result, &"operate")
	assert_eq(operates.size(), 2)
	assert_eq(operates[1]["pos"], Vector2i(3, 3))
	assert_eq(operates[1]["kind"], &"shatter", "two density-1 copies shatter")
	assert_eq(_step_of(result, &"combo"), 2)
	assert_eq(result.collected_count, 0)
	assert_eq(result.lost_count, 0, "shattered particles are not 'lost'")


func test_excited_stops_early_on_a_wall() -> void:
	var result: TurnResult = _run({"obstacles": [{"position": [2, 3], "type": "wall"}]}, [[MULTIPLIER, Vector2i(1, 3), RIGHT]])
	var losts: Array[Dictionary] = events_of(result, &"lost")
	assert_eq(losts.size(), 2)
	assert_eq(losts[0]["reason"], &"wall")
	assert_eq(losts[0]["pos"], Vector2i(2, 3))
	var step2: Array = result.steps[2]
	assert_eq(step2[0]["path"], [Vector2i(2, 3)])


func test_excited_stops_early_on_the_edge() -> void:
	# Facing left from [1, 3]: crosses the source cell [0, 3], then leaves the grid.
	var result: TurnResult = _run({}, [[MULTIPLIER, Vector2i(1, 3), LEFT]])
	var losts: Array[Dictionary] = events_of(result, &"lost")
	assert_eq(losts.size(), 2)
	assert_eq(losts[0]["reason"], &"exit")
	assert_eq(losts[0]["pos"], Vector2i(-1, 3))
	var step2: Array = result.steps[2]
	assert_eq(step2[0]["path"], [Vector2i(0, 3), Vector2i(-1, 3)], "passes through the source cell")
	# Facing up from [1, 3]: [1,2] [1,1] then [1,0] [1,-1].
	result = _run({}, [[MULTIPLIER, Vector2i(1, 3), UP]])
	assert_eq(_first(result, &"lost")["pos"], Vector2i(1, -1))
	assert_eq(result.step_count, 3)
	# From [1, 2] facing up the edge is the FIRST cell of the second move.
	result = _run({"sources": [source([0, 2], "red", "right", [1])]}, [[MULTIPLIER, Vector2i(1, 2), UP]])
	var last_step: Array = result.steps[result.step_count]
	assert_eq(last_step[0]["path"], [Vector2i(1, -1)])


func test_excited_rejected_by_a_collector_on_the_first_cell() -> void:
	var result: TurnResult = _run({
		"collection_zones": [collector([2, 3], ["blue"])],
	}, [[MULTIPLIER, Vector2i(1, 3), RIGHT]])
	var losts: Array[Dictionary] = events_of(result, &"lost")
	assert_eq(losts.size(), 2)
	assert_eq(losts[0]["reason"], &"rejected")
	assert_eq(losts[0]["pos"], Vector2i(2, 3))


# --- Caps --------------------------------------------------------------------

func test_two_hundred_step_cap_with_an_operator_loop() -> void:
	# Two Adders facing each other bounce a lone particle forever.
	var result: TurnResult = _run({"entropy": entropy_dict()}, [
		[ADDER, Vector2i(1, 3), RIGHT], [ADDER, Vector2i(3, 3), LEFT],
	])
	assert_eq(result.step_count, 200)
	assert_eq(result.steps.size(), 201)
	assert_true(result.timed_out)
	assert_eq(result.lost_count, 1)
	assert_eq(result.collected_count, 0)
	var losts: Array[Dictionary] = events_of(result, &"lost")
	assert_eq(losts.size(), 1)
	assert_eq(losts[0]["reason"], &"timeout")
	assert_eq(losts[0]["id"], 1)
	assert_eq(_step_of(result, &"lost"), 200, "lost on the last step")
	var last: Array = result.steps[200]
	assert_eq(last[last.size() - 1]["t"], &"entropy")
	assert_near(result.chaos_after, 55.0, "emit +3, lost +2")


func test_plain_run_is_not_a_timeout() -> void:
	# A plain run never gets near the cap. The exact boundary (collected on step
	# 200 vs still moving after it) is pinned in test_scenarios.gd.
	var result: TurnResult = _run()
	assert_false(result.timed_out)
	assert_eq(result.step_count, 6)


func test_particle_cap_stops_a_multiplier_loop() -> void:
	var result: TurnResult = _run({}, [[MULTIPLIER, Vector2i(1, 3), RIGHT], [MULTIPLIER, Vector2i(3, 3), LEFT]])
	assert_true(result.timed_out)
	assert_true(result.step_count < 30, "ends long before the step cap (%d steps)" % result.step_count)
	assert_true(result.lost_count > GameTypes.MAX_LIVE_PARTICLES)
	assert_eq(result.collected_count, 0)
	for lost: Dictionary in events_of(result, &"lost"):
		if lost["reason"] != &"timeout":
			fail("unexpected loss reason %s" % str(lost["reason"]))
			break


# --- Event log shape / determinism ------------------------------------------

func test_operate_event_inputs_are_removed_or_in_outputs() -> void:
	var result: TurnResult = _run({"sources": [source([0, 3], "red", "right", [2], 5)]}, [
		[DIVIDER, Vector2i(1, 3), RIGHT], [ADDER, Vector2i(2, 3), RIGHT], [SUBTRACTOR, Vector2i(3, 3), RIGHT],
	])
	for operate: Dictionary in events_of(result, &"operate"):
		var inputs: Array = operate["inputs"]
		var removed: Array = operate["removed"]
		var output_ids: Array = []
		var outputs: Array = operate["outputs"]
		for snapshot: Dictionary in outputs:
			output_ids.append(snapshot["id"])
		for id: int in inputs:
			assert_true(removed.has(id) != output_ids.has(id), "input %d is either removed or an output" % id)
		var actions: Array = operate["actions"]
		assert_true(actions.size() > 0)


func test_particle_paths_helper() -> void:
	var result: TurnResult = _run({"collection_zones": [collector([2, 6], ["red"])]}, [[ADDER, Vector2i(2, 3), DOWN]])
	var paths: Dictionary = result.particle_paths()
	assert_eq(paths.size(), 1)
	assert_eq(paths[1], [
		Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6),
	])


func test_same_inputs_give_identical_event_logs() -> void:
	var overrides: Dictionary = {
		"sources": [
			source([0, 3], "red", "right", [3], 5),
			source([3, 0], "blue", "down", [2], 9),
			source([0, 5], "yellow", "right", [4], 2),
		],
		"collection_zones": [collector([6, 3], []), collector([3, 6], ["blue", "green"])],
		"entropy": entropy_dict(),
	}
	var ops: Array = [
		[DIVIDER, Vector2i(1, 3), RIGHT], [ADDER, Vector2i(3, 3), RIGHT], [MULTIPLIER, Vector2i(4, 3), RIGHT],
		[SUBTRACTOR, Vector2i(5, 3), RIGHT], [MULTIPLIER, Vector2i(2, 5), UP], [ADDER, Vector2i(3, 2), DOWN],
	]
	var first: TurnResult = _run(overrides, ops)
	var second: TurnResult = _run(overrides, ops)
	assert_true(first.steps.size() > 3)
	assert_true(events_of(first, &"operate").size() >= 4)
	assert_eq(str(first.steps), str(second.steps), "event logs are identical")
	assert_true(first.steps == second.steps)
	assert_eq(first.score_gained, second.score_gained)
	assert_near(first.chaos_after, second.chaos_after)
	assert_eq(first.combos, second.combos)


func test_resolver_can_be_used_directly() -> void:
	var level: LevelData = make_level()
	var grid: GridManager = GridManager.create(level)
	grid.place(ADDER, Vector2i(2, 3), RIGHT)
	var entropy: EntropyManager = EntropyManager.from_level(level)
	var spawns: Array[Dictionary] = [
		CascadeResolver.make_spawn(RED, 3, Vector2i(0, 3), RIGHT, 0, 2),
		CascadeResolver.make_spawn(BLUE, 12, Vector2i(2, 0), DOWN),
	]
	var result: TurnResult = CascadeResolver.resolve(grid, spawns, entropy)
	assert_eq(result.emitted_count, 3)
	var spawn_events: Array[Dictionary] = events_of(result, &"spawn")
	assert_eq(spawn_events[2]["density"], 9, "density is clamped to 9")
	assert_eq(spawn_events[2]["source_index"], -1)
	var operates: Array[Dictionary] = events_of(result, &"operate")
	assert_eq(operates.size(), 2, "step 2: the red pair merges; step 3: the lone blue passes")
	assert_eq(operates[0]["kind"], &"merge")
	assert_eq(operates[1]["kind"], &"pass")
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 1, "blue is rejected by the red collector")
	assert_eq(result.score_gained, 0, "scoring is added by GameSession, not the resolver")
	assert_eq(result.collected_points, 60)
