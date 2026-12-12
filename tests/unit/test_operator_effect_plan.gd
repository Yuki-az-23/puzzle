extends "res://tests/test_base.gd"
## OperatorEffectPlan (src/systems/operator_effect_plan.gd, particles plan
## T7, spec 15.33): what each acting operator of a replayed turn did, read
## from the TurnResult. Three sources: the look sample's real turn
## (LookWave.build(): Kin, Tide, Prism and Echo act in a line), event logs
## written by hand for the cases a level may not hold (the cap of 9, a
## mixed event, the three ways an output goes on), and the stored
## solutions, whose every part is checked against the operator files'
## tables.

const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const LookWave := preload("res://src/ui/look/look_wave.gd")
const GameBoard := preload("res://src/main/game_board.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Subtractor := preload("res://src/operators/subtractor.gd")
const Multiplier := preload("res://src/operators/multiplier.gd")
const Divider := preload("res://src/operators/divider.gd")


func _turn() -> TurnResult:
	var sample: LookWave = LookWave.build()
	assert_true(sample.is_ok(), "the sample level plays")
	return sample.result


# --- hand-written logs -------------------------------------------------------

func _spawn(id: int, type: int, density: int, pos: Vector2i, state: int = DRIFTING) -> Dictionary:
	return {"t": &"spawn", "id": id, "type": type, "density": density, "state": state, "pos": pos, "dir": RIGHT, "source_index": 0}


func _move(id: int, from: Vector2i, to: Vector2i) -> Dictionary:
	return {"t": &"move", "id": id, "from": from, "to": to, "path": [to]}


func _snap(id: int, type: int, density: int, state: int, pos: Vector2i, dir: Vector2i = RIGHT) -> Dictionary:
	return {"id": id, "type": type, "density": density, "state": state, "pos": pos, "dir": dir, "chain": PackedInt32Array(), "speed": 1, "source_index": 0}


func _operate(pos: Vector2i, op: int, kind: StringName, inputs: Array[int], removed: Array[int], outputs: Array[Dictionary], actions: Array[Dictionary], dir: Vector2i = RIGHT) -> Dictionary:
	return {"t": &"operate", "pos": pos, "op": op, "dir": dir, "kind": kind, "inputs": inputs, "removed": removed, "outputs": outputs, "actions": actions}


func _result(steps: Array) -> TurnResult:
	var turn: TurnResult = TurnResult.new()
	turn.steps = steps
	turn.step_count = steps.size() - 1
	return turn


func _c(x: int) -> Vector2i:
	return Vector2i(x, 0)


## Kin at (1,0): Amplitude 3 + 4 + 5 merge (cap: 9, 3 destroyed) and a lone
## Frequency passes. The 9 goes straight into a Tide at (2,0) (collapse to
## 5), which is collected at (3,0). The Frequency runs on and leaves.
func _capped_turn() -> TurnResult:
	return _result([
		[_spawn(1, 0, 3, _c(0)), _spawn(2, 0, 4, _c(0)), _spawn(3, 0, 5, _c(0)), _spawn(4, 1, 2, _c(0))],
		[
			_move(1, _c(0), _c(1)), _move(2, _c(0), _c(1)), _move(3, _c(0), _c(1)), _move(4, _c(0), _c(1)),
			_operate(_c(1), GameTypes.OpType.ADDER, &"merge", [1, 2, 3, 4], [1, 2, 3],
				[_snap(5, 0, 9, DENSE, _c(1)), _snap(4, 1, 2, DRIFTING, _c(1))],
				[{"kind": &"merge", "inputs": [1, 2, 3], "outputs": [5], "discarded": 3}, {"kind": &"pass", "inputs": [4], "outputs": [4]}]),
		],
		[
			_move(4, _c(1), _c(2)), _move(5, _c(1), _c(2)),
			_operate(_c(2), GameTypes.OpType.SUBTRACTOR, &"collapse", [4, 5], [4],
				[_snap(5, 0, 5, REFINED, _c(2))],
				[{"kind": &"shatter", "inputs": [4], "outputs": []}, {"kind": &"collapse", "inputs": [5], "outputs": [5]}]),
		],
		[
			_move(5, _c(2), _c(3)),
			{"t": &"collect", "id": 5, "pos": _c(3), "zone_index": 0, "points": 150, "density": 5, "refined": true, "type": 0},
		],
	])


func test_one_entry_per_acting_operate_and_none_for_a_pass() -> void:
	var turn: TurnResult = _turn()
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(turn)
	var light: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, Vector2i(LookWave.COLS, LookWave.ROWS), false, 0.0)
	var keys: Dictionary = {}
	for hit: Dictionary in light.hits:
		keys[hit["key"]] = hit["cell"]
	assert_true(keys.size() >= 4, "the four operators act (%d)" % keys.size())
	assert_eq(plan.entries.size(), keys.size(), "one entry per hit of the light plan")
	for entry: Dictionary in plan.entries:
		var key: String = entry["key"]
		assert_true(keys.has(key), "entry %s has the light plan's key" % key)
		assert_eq(entry["cell"], keys.get(key), "and its cell")
		assert_true(plan.has(key) and plan.entry(key) == entry, "found by its key")
		assert_eq(key, ReplayLightPlan.key_of(entry["step"], entry["index"]), "the key is key_of(step, index)")
		assert_false((entry["parts"] as Array).is_empty(), "an entry has a part")
	# An operate event that only passes gives nothing.
	var passing: TurnResult = _result([
		[_spawn(1, 0, 4, _c(0), REFINED)],
		[_move(1, _c(0), _c(1)), _operate(_c(1), GameTypes.OpType.SUBTRACTOR, &"pass", [1], [], [_snap(1, 0, 4, REFINED, _c(1))], [{"kind": &"pass", "inputs": [1], "outputs": [1]}])],
	])
	var none: OperatorEffectPlan = OperatorEffectPlan.build(passing)
	assert_true(none.entries.is_empty(), "no entry for a pass")
	assert_false(none.has(ReplayLightPlan.key_of(1, 1)), "nothing under its key")
	assert_true(none.entry(ReplayLightPlan.key_of(1, 1)).is_empty(), "entry() of an unknown key is empty")
	assert_true(OperatorEffectPlan.build(null).entries.is_empty(), "no turn, no entries")


func test_mixed_event_has_a_part_per_action() -> void:
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(_capped_turn())
	assert_eq(plan.entries.size(), 2, "two acting events")
	var kin: Dictionary = plan.entry(ReplayLightPlan.key_of(1, 4))
	assert_eq(kin["op"], GameTypes.OpType.ADDER)
	assert_eq(kin["cell"], _c(1))
	assert_eq(kin["out_dir"], RIGHT, "the operator's facing")
	assert_eq(kin["in_dirs"], [RIGHT], "each incoming direction once")
	var parts: Array = kin["parts"]
	assert_eq(parts.size(), 1, "the pass is not a part")
	assert_eq(kin["passes"], [4], "the lone particle is listed as passing")
	assert_eq(parts[0]["kind"], GameTypes.KIND_MERGE)
	var tide: Dictionary = plan.entry(ReplayLightPlan.key_of(2, 2))
	var tide_parts: Array = tide["parts"]
	assert_eq(tide_parts.size(), 2, "a part per action")
	assert_eq(tide_parts[0]["kind"], GameTypes.KIND_SHATTER)
	assert_eq(tide_parts[1]["kind"], GameTypes.KIND_COLLAPSE)
	assert_eq(plan.of_step(2), [tide], "entries of a step")
	assert_true(plan.of_step(3).is_empty())
	assert_eq(OperatorEffectPlan.part_of(tide, 5), tide_parts[1], "the part of a particle")
	assert_eq(OperatorEffectPlan.part_of(tide, 4), tide_parts[0])
	assert_true(OperatorEffectPlan.part_of(tide, 99).is_empty())


func test_merge_counts_through_the_real_partial_sums() -> void:
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(_capped_turn())
	var part: Dictionary = plan.entry(ReplayLightPlan.key_of(1, 4))["parts"][0]
	var inputs: Array = part["inputs"]
	assert_eq(inputs.size(), 3)
	assert_eq(inputs[1], {"id": 2, "type": 0, "density": 4, "state": DRIFTING, "dir": RIGHT}, "an input is its last snapshot and its way in")
	assert_eq(part["outputs"], [{"id": 5, "type": 0, "density": 9, "state": DENSE, "dir": RIGHT}])
	assert_eq(part["discarded"], 3, "what the cap destroyed, from the action")
	var sums: PackedInt32Array = OperatorEffectPlan.count_sequence(part)
	assert_eq(sums, PackedInt32Array([3, 7, 9]), "3, 3 + 4, capped at 9")
	assert_eq(sums[sums.size() - 1], int(part["outputs"][0]["density"]), "ends on the output's density")
	assert_eq(OperatorEffectPlan.shown_density(part, 0.0), 3, "the first sum at the landing")
	assert_eq(OperatorEffectPlan.shown_density(part, OperatorEffectPlan.COUNT_STEPS * 0.5), 7)
	assert_eq(OperatorEffectPlan.shown_density(part, OperatorEffectPlan.COUNT_STEPS), -1, "the real digit from COUNT_STEPS on")
	assert_eq(OperatorEffectPlan.shown_density(part, -0.1), -1, "and before the landing")
	assert_eq(OperatorEffectPlan.ghost_density(part), 0, "a merge leaves no ghost")


func test_tide_kinds() -> void:
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(_capped_turn())
	var parts: Array = plan.entry(ReplayLightPlan.key_of(2, 2))["parts"]
	var shatter: Dictionary = parts[0]
	assert_true((shatter["outputs"] as Array).is_empty(), "a shatter has no output")
	assert_eq(OperatorEffectPlan.ghost_density(shatter), 2, "its ghost is the bead itself")
	assert_true(OperatorEffectPlan.count_sequence(shatter).is_empty())
	var collapse: Dictionary = parts[1]
	assert_eq(collapse["inputs"][0]["density"], 9, "the input is the Kin's output, not the spawn")
	assert_eq(collapse["inputs"][0]["state"], DENSE)
	assert_eq(collapse["outputs"][0]["density"], Subtractor.collapsed_density(9))
	assert_eq(OperatorEffectPlan.ghost_density(collapse), 9 / 2, "the ghost is floor(d / 2)")
	assert_eq(OperatorEffectPlan.count_sequence(collapse), PackedInt32Array([9, 8, 7, 6, 5]), "one by one down to ceil(d / 2)")
	assert_eq(OperatorEffectPlan.shown_density(collapse, 0.0), 9)
	# A refine: same density, becomes Refined, nothing to count, no ghost.
	var refine_turn: TurnResult = _result([
		[_spawn(1, 2, 4, _c(0))],
		[_move(1, _c(0), _c(1)), _operate(_c(1), GameTypes.OpType.SUBTRACTOR, &"refine", [1], [], [_snap(1, 2, 4, REFINED, _c(1), DOWN)], [{"kind": &"refine", "inputs": [1], "outputs": [1]}], DOWN)],
	])
	var refine: Dictionary = OperatorEffectPlan.build(refine_turn).entries[0]["parts"][0]
	assert_eq(refine["kind"], GameTypes.KIND_REFINE)
	assert_eq(refine["outputs"][0], {"id": 1, "type": 2, "density": 4, "state": REFINED, "dir": DOWN})
	assert_eq(OperatorEffectPlan.ghost_density(refine), 0)
	assert_true(OperatorEffectPlan.count_sequence(refine).is_empty(), "the digit does not change")
	assert_eq(OperatorEffectPlan.shown_density(refine, 0.2), -1)


func test_next_landing_of_an_output() -> void:
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(_capped_turn())
	var kin: Dictionary = plan.entry(ReplayLightPlan.key_of(1, 4))
	var tide: Dictionary = plan.entry(ReplayLightPlan.key_of(2, 2))
	assert_eq(kin["next"], {5: 2}, "the 9 is changed by the Tide on the next step")
	assert_eq(tide["next"], {5: 3}, "the 5 is collected on the next step")
	assert_near(OperatorEffectPlan.out_steps(kin, 5), 1.0, "a chained window ends on its next landing")
	assert_near(OperatorEffectPlan.out_steps(tide, 5), 1.0)
	# One that runs free: refined at step 1, then passes a second Tide
	# unchanged at step 2 (not a change), lost off the grid at step 4.
	var free: TurnResult = _result([
		[_spawn(1, 2, 4, _c(0))],
		[_move(1, _c(0), _c(1)), _operate(_c(1), GameTypes.OpType.SUBTRACTOR, &"refine", [1], [], [_snap(1, 2, 4, REFINED, _c(1))], [{"kind": &"refine", "inputs": [1], "outputs": [1]}])],
		[_move(1, _c(1), _c(2)), _operate(_c(2), GameTypes.OpType.SUBTRACTOR, &"pass", [1], [], [_snap(1, 2, 4, REFINED, _c(2))], [{"kind": &"pass", "inputs": [1], "outputs": [1]}])],
		[_move(1, _c(2), _c(3))],
		[_move(1, _c(3), _c(4)), {"t": &"lost", "id": 1, "pos": _c(4), "reason": &"exit"}],
	])
	var entry: Dictionary = OperatorEffectPlan.build(free).entries[0]
	assert_eq(entry["next"], {1: 4}, "a pass is not a change; the exit is")
	assert_near(OperatorEffectPlan.out_steps(entry, 1), OperatorEffectPlan.OUT_STEPS, "a free bead takes the whole window")
	# One that is never touched again.
	var open: TurnResult = _result([free.steps[0], free.steps[1], free.steps[3]])
	var last: Dictionary = OperatorEffectPlan.build(open).entries[0]
	assert_eq(last["next"], {1: -1}, "-1 when nothing removes or changes it")
	assert_near(OperatorEffectPlan.out_steps(last, 1), OperatorEffectPlan.OUT_STEPS)
	assert_near(OperatorEffectPlan.out_steps(last, 77), OperatorEffectPlan.OUT_STEPS, "an id that is not an output")


func test_an_act_that_changes_nothing_still_ends_the_window() -> void:
	# A density 2 Amplitude is fragmented by a Prism at step 1 (it stays one
	# bead, now Fragmented) and fragmented again, unchanged, by a second
	# Prism at step 2; it is lost at step 4.
	var chain: TurnResult = _result([
		[_spawn(1, 0, 2, _c(0))],
		[_move(1, _c(0), _c(1)), _operate(_c(1), GameTypes.OpType.DIVIDER, &"fragment", [1], [], [_snap(1, 0, 2, FRAGMENTED, _c(1))], [{"kind": &"fragment", "inputs": [1], "outputs": [1]}])],
		[_move(1, _c(1), _c(2)), _operate(_c(2), GameTypes.OpType.DIVIDER, &"fragment", [1], [], [_snap(1, 0, 2, FRAGMENTED, _c(2))], [{"kind": &"fragment", "inputs": [1], "outputs": [1]}])],
		[_move(1, _c(2), _c(3))],
		[_move(1, _c(3), _c(4)), {"t": &"lost", "id": 1, "pos": _c(4), "reason": &"exit"}],
	])
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(chain)
	assert_eq(plan.entries.size(), 2, "both Prisms act")
	var first: Dictionary = plan.entries[0]
	var second: Dictionary = plan.entries[1]
	assert_eq(first["next"], {1: 2}, "the second Prism's act ends the first window, though it changes nothing")
	assert_near(OperatorEffectPlan.out_steps(first, 1), 1.0, "a bead that goes straight into the next operator: 1 step")
	assert_eq(second["next"], {1: 4}, "the second window has its own next landing")


func test_window_constants() -> void:
	var free: float = (OperatorEffectPlan.IN_STEPS + OperatorEffectPlan.OUT_STEPS) * GameBoard.STEP_SECONDS
	assert_true(free >= UiStyle.LIGHT_EASE_MIN, "a free bead changes over %.3f s, at least LIGHT_EASE_MIN" % free)
	assert_true(OperatorEffectPlan.PLACE_STEPS < 1.0, "places are settled before the next landing")
	assert_true(OperatorEffectPlan.COUNT_STEPS < OperatorEffectPlan.PLACE_STEPS, "the real digit before the places settle")
	assert_true(OperatorEffectPlan.IN_STEPS <= GameBoard.MOVE_FRACTION, "the bead enters the glass during its slide")
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(_capped_turn())
	var kin: Dictionary = plan.entry(ReplayLightPlan.key_of(1, 4))
	assert_near(OperatorEffectPlan.change_seconds(kin, 5, GameBoard.STEP_SECONDS), (OperatorEffectPlan.IN_STEPS + 1.0) * GameBoard.STEP_SECONDS,
		"chained: from IN_STEPS before the landing to the next landing")
	assert_near(OperatorEffectPlan.change_seconds(kin, 5, GameBoard.STEP_SECONDS), 0.4025, "0.40 s (the owner accepted it)", 0.001)
	assert_near(OperatorEffectPlan.change_seconds(kin, 77, GameBoard.STEP_SECONDS), free)


func test_plan_never_changes_the_turn() -> void:
	for turn: TurnResult in [_turn(), _capped_turn()]:
		var before: Array = turn.steps.duplicate(true)
		var plan: OperatorEffectPlan = OperatorEffectPlan.build(turn)
		assert_eq(turn.steps, before, "the log is as it was")
		# Changing the plan's data does not reach the log either.
		for entry: Dictionary in plan.entries:
			for part: Dictionary in entry["parts"]:
				for record: Dictionary in part["inputs"]:
					record["density"] = 99
				for record: Dictionary in part["outputs"]:
					record["density"] = 99
				(part["inputs"] as Array).clear()
			(entry["in_dirs"] as Array).clear()
		assert_eq(turn.steps, before, "the plan holds copies")


func test_sample_turn_follows_the_operator_tables() -> void:
	var seen: Dictionary = {}
	_check_turn(_turn(), "sample", seen)
	for kind: StringName in [GameTypes.KIND_MERGE, GameTypes.KIND_REFINE, GameTypes.KIND_FRAGMENT, GameTypes.KIND_DUPLICATE]:
		assert_true(seen.has(kind), "the sample turn has a %s" % kind)


func test_all_stored_solutions_build() -> void:
	var seen: Dictionary = {}
	var entries: int = 0
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(number), number]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % number)
		if not level.is_valid():
			continue
		var session: GameSession = GameSession.create(level)
		var turn_index: int = 0
		while not session.is_finished and turn_index < 40:
			for action: Dictionary in level.solution_actions(turn_index):
				assert_true(session.apply_action(action), "level %d turn %d: %s" % [number, turn_index, session.last_action_error])
			var turn: TurnResult = session.resolve_pulse()
			if turn == null:
				break
			entries += _check_turn(turn, "level %d turn %d" % [number, turn_index], seen)
			turn_index += 1
	assert_true(entries > 100, "the stored solutions hold many acting events (%d)" % entries)
	for kind: StringName in [GameTypes.KIND_MERGE, GameTypes.KIND_SHATTER, GameTypes.KIND_REFINE, GameTypes.KIND_COLLAPSE, GameTypes.KIND_DUPLICATE, GameTypes.KIND_FRAGMENT]:
		assert_true(seen.has(kind), "a stored solution has a %s" % kind)
	assert_true(seen.has(&"mixed"), "and an event with more than one kind")
	assert_true(seen.has(&"chained") and seen.has(&"free"), "outputs that go straight into the next change, and ones that run free")


## Checks every entry of `turn`'s plan against the log and the operator
## files' tables; notes the kinds seen. Returns the number of entries.
func _check_turn(turn: TurnResult, label: String, seen: Dictionary) -> int:
	var before: Array = turn.steps.duplicate(true)
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(turn)
	assert_eq(turn.steps, before, "%s: the log is as it was" % label)
	var acting: int = 0
	for n: int in turn.steps.size():
		var events: Array = turn.steps[n]
		for i: int in events.size():
			var event: Dictionary = events[i]
			if event["t"] != &"operate":
				continue
			var key: String = ReplayLightPlan.key_of(n, i)
			if not ReplayLightPlan.acts(event):
				assert_false(plan.has(key), "%s %s: a pass has no entry" % [label, key])
				continue
			acting += 1
			assert_true(plan.has(key), "%s %s: an acting event has an entry" % [label, key])
			if plan.has(key):
				_check_entry(plan.entry(key), event, "%s %s" % [label, key], seen)
	assert_eq(plan.entries.size(), acting, "%s: one entry per acting event" % label)
	return acting


func _check_entry(entry: Dictionary, event: Dictionary, label: String, seen: Dictionary) -> void:
	assert_eq(entry["cell"], event["pos"], label)
	assert_eq(entry["op"], event["op"], label)
	assert_eq(entry["out_dir"], event["dir"], label)
	var parts: Array = entry["parts"]
	var acting: Array[Dictionary] = []
	var passing: Array = []
	for action: Dictionary in event["actions"]:
		if StringName(action["kind"]) == GameTypes.KIND_PASS:
			passing.append_array(action["inputs"])
		else:
			acting.append(action)
	assert_eq(parts.size(), acting.size(), "%s: a part per acting action" % label)
	assert_eq(entry["passes"], passing, "%s: the passing ids" % label)
	var kinds: Dictionary = {}
	var out_ids: Dictionary = {}
	for k: int in mini(parts.size(), acting.size()):
		var part: Dictionary = parts[k]
		var kind: StringName = part["kind"]
		assert_eq(kind, StringName(acting[k]["kind"]), label)
		kinds[kind] = true
		seen[kind] = true
		var inputs: Array = part["inputs"]
		var outputs: Array = part["outputs"]
		var ids: Array = []
		for record: Dictionary in inputs:
			ids.append(record["id"])
			assert_true(int(record["density"]) >= 1 and int(record["density"]) <= GameTypes.MAX_DENSITY, "%s: a known input" % label)
			assert_ne(record["dir"], Vector2i.ZERO, "%s: an input came from somewhere" % label)
			assert_true((entry["in_dirs"] as Array).has(record["dir"]), "%s: its way in is one of in_dirs" % label)
		assert_eq(ids, acting[k]["inputs"], "%s: the action's inputs, in order" % label)
		ids = []
		for record: Dictionary in outputs:
			ids.append(record["id"])
			out_ids[record["id"]] = true
			assert_eq(record["dir"], event["dir"], "%s: an output leaves the operator's way" % label)
		assert_eq(ids, acting[k]["outputs"], "%s: the action's outputs, in order" % label)
		assert_eq(part["discarded"], int(acting[k].get("discarded", 0)), label)
		_check_part(part, int(event["op"]), label)
	if kinds.size() > 1:
		seen[&"mixed"] = true
	var next: Dictionary = entry["next"]
	assert_eq(next.size(), out_ids.size(), "%s: a next step per output" % label)
	for id: int in next:
		assert_true(out_ids.has(id), label)
		var at: int = next[id]
		assert_true(at == -1 or at >= int(entry["step"]), "%s: never an earlier step" % label)
		var steps: float = OperatorEffectPlan.out_steps(entry, id)
		assert_true(steps >= 0.0 and steps <= OperatorEffectPlan.OUT_STEPS, label)
		if at == int(entry["step"]) + 1:
			seen[&"chained"] = true
			assert_near(steps, 1.0, label)
		elif at == -1 or at > int(entry["step"]) + 1:
			seen[&"free"] = true
			assert_near(steps, OperatorEffectPlan.OUT_STEPS, label)


func _check_part(part: Dictionary, op: int, label: String) -> void:
	var inputs: Array = part["inputs"]
	var outputs: Array = part["outputs"]
	var sequence: PackedInt32Array = OperatorEffectPlan.count_sequence(part)
	match StringName(part["kind"]):
		GameTypes.KIND_MERGE:
			assert_eq(op, GameTypes.OpType.ADDER, label)
			assert_true(inputs.size() >= 2 and outputs.size() == 1, "%s: k >= 2 become one" % label)
			var total: int = 0
			var all_refined: bool = true
			for record: Dictionary in inputs:
				total += int(record["density"])
				all_refined = all_refined and int(record["state"]) == REFINED
				assert_eq(record["type"], outputs[0]["type"], "%s: one type" % label)
			assert_eq(outputs[0]["density"], mini(GameTypes.MAX_DENSITY, total), label)
			assert_eq(outputs[0]["state"], REFINED if all_refined else DENSE, label)
			assert_eq(part["discarded"], total - int(outputs[0]["density"]), label)
			assert_eq(sequence.size(), inputs.size(), "%s: a sum per input" % label)
			assert_eq(sequence[sequence.size() - 1], int(outputs[0]["density"]), "%s: the sums end on the output" % label)
			for k: int in range(1, sequence.size()):
				assert_true(sequence[k] >= sequence[k - 1], "%s: the count never goes down" % label)
		GameTypes.KIND_SHATTER:
			assert_eq(op, GameTypes.OpType.SUBTRACTOR, label)
			assert_true(inputs.size() == 1 and outputs.is_empty(), "%s: nothing leaves" % label)
			assert_true(int(inputs[0]["density"]) <= 2, label)
			assert_eq(OperatorEffectPlan.ghost_density(part), int(inputs[0]["density"]), label)
		GameTypes.KIND_REFINE:
			assert_eq(op, GameTypes.OpType.SUBTRACTOR, label)
			assert_true(inputs.size() == 1 and outputs.size() == 1, label)
			assert_eq(outputs[0]["id"], inputs[0]["id"], label)
			assert_eq(outputs[0]["density"], inputs[0]["density"], label)
			assert_true(int(inputs[0]["density"]) == 3 or int(inputs[0]["density"]) == 4, label)
			assert_eq(outputs[0]["state"], REFINED, label)
			assert_true(sequence.is_empty(), label)
		GameTypes.KIND_COLLAPSE:
			assert_eq(op, GameTypes.OpType.SUBTRACTOR, label)
			assert_true(inputs.size() == 1 and outputs.size() == 1, label)
			var d: int = inputs[0]["density"]
			assert_true(d >= 5, label)
			assert_eq(outputs[0]["id"], inputs[0]["id"], label)
			assert_eq(outputs[0]["density"], Subtractor.collapsed_density(d), label)
			assert_eq(outputs[0]["state"], REFINED, label)
			assert_eq(OperatorEffectPlan.ghost_density(part), d / 2, "%s: the ghost is floor(d / 2)" % label)
			assert_eq(sequence.size(), d / 2 + 1, label)
			assert_eq(sequence[0], d, label)
			assert_eq(sequence[sequence.size() - 1], int(outputs[0]["density"]), label)
		GameTypes.KIND_DUPLICATE:
			assert_eq(op, GameTypes.OpType.MULTIPLIER, label)
			assert_eq(inputs.size(), 1, label)
			var shares: PackedInt32Array = Multiplier.output_densities(int(inputs[0]["density"]))
			assert_eq(outputs.size(), shares.size(), "%s: N outputs" % label)
			for k: int in mini(outputs.size(), shares.size()):
				assert_eq(outputs[k]["density"], shares[k], "%s: share %d" % [label, k])
				assert_eq(outputs[k]["type"], inputs[0]["type"], label)
				assert_eq(outputs[k]["state"], EXCITED, label)
				assert_ne(outputs[k]["id"], inputs[0]["id"], label)
			assert_true(sequence.is_empty(), "%s: each share is its digit from the first frame" % label)
		GameTypes.KIND_FRAGMENT:
			assert_eq(op, GameTypes.OpType.DIVIDER, label)
			assert_eq(inputs.size(), 1, label)
			var pieces: PackedInt32Array = Divider.output_densities(int(inputs[0]["density"]))
			assert_eq(outputs.size(), pieces.size(), "%s: N outputs" % label)
			for k: int in mini(outputs.size(), pieces.size()):
				assert_eq(outputs[k]["density"], pieces[k], "%s: piece %d" % [label, k])
				assert_eq(outputs[k]["type"], Divider.output_type(int(inputs[0]["type"]), k), "%s: type of piece %d" % [label, k])
				assert_eq(outputs[k]["state"], FRAGMENTED, label)
			if outputs.size() == 1:
				assert_eq(outputs[0]["id"], inputs[0]["id"], "%s: N = 1 keeps its id" % label)
			assert_true(sequence.is_empty(), label)
		_:
			fail("%s: unknown kind %s" % [label, part["kind"]])
	if StringName(part["kind"]) != GameTypes.KIND_SHATTER and StringName(part["kind"]) != GameTypes.KIND_COLLAPSE:
		assert_eq(OperatorEffectPlan.ghost_density(part), 0, "%s: only a shatter and a collapse leave a ghost" % label)
