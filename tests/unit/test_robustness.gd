extends "res://tests/test_base.gd"
## Robustness: malformed level data must give validation errors (never a
## script error), and a session must stay safe whatever is called on it.
##
## The test runner fails a test when the engine logs any error, so "no crash"
## is checked by every test here simply running to the end.

const OperatorBase := preload("res://src/operators/operator_base.gd")
const LevelManagerScript := preload("res://src/levels/level_manager.gd")
const TEMP_PATH: String = "user://test_robustness_level.json"

## Values of the wrong type, range or shape, tried in every slot of a level.
var _junk: Array = [
	null, true, false, 0, -1, 3, 99, 3.5, 1e30, -1e30, "", "text", "red", "right", "wall",
	[], [1], [1, 2], [-1, -1], [1, 2, 3], ["a", "b"], [null], [[]], [{}], [[1, 2]],
	{}, {"a": 1}, {"position": null}, {"turn": 0}, Vector2i(1, 1),
]


func after_each() -> void:
	if FileAccess.file_exists(TEMP_PATH):
		DirAccess.remove_absolute(TEMP_PATH)


## A valid level that uses every key of the file format.
func _full_level() -> Dictionary:
	return {
		"id": "level_19",
		"number": 19,
		"name": "Everything",
		"world": 2,
		"intro": "Intro",
		"hint": "Hint",
		"grid_size": [7, 7],
		"operators_available": {"adder": 2, "subtractor": 2, "multiplier": 1, "divider": 1},
		"sources": [
			{"position": [0, 3], "type": "red", "direction": "right", "density": 2, "wave": [3, 2]},
			{"position": [3, 0], "type": "blue", "direction": "down", "wave": [1]},
		],
		"collection_zones": [
			{"position": [6, 3], "accepts": ["red"], "required": 2},
			{"position": [3, 6], "accepts": ["blue", "green"], "required": 1},
		],
		"obstacles": [{"position": [5, 5], "type": "wall"}],
		"entropy": {
			"equilibrium_min": 30, "equilibrium_max": 70, "overload_threshold": 95,
			"stagnation_threshold": 5, "start": 50, "weights": {"emit": 2, "lost": 1.5},
		},
		"turns": 2,
		"required_combos": ["perfect_loop"],
		"stars": {"1_star": 10, "2_star": 20, "3_star": 30},
		"allow_trivial": false,
		"solution": [
			{"turn": 0, "actions": [
				{"op": "place", "type": "adder", "pos": [2, 3], "dir": "right"},
				{"op": "place", "type": "subtractor", "pos": [4, 3], "dir": "right"},
			]},
			{"turn": 1, "actions": [
				{"op": "rotate", "pos": [2, 3], "dir": "right"},
				{"op": "move", "from": [4, 3], "to": [5, 3]},
				{"op": "remove", "pos": [5, 3]},
			]},
		],
	}


## Loads `data`; when it is valid, plays it to the end with its solution.
## Returns true when the level was valid. Whatever happens, nothing may log an
## engine error.
func _load_and_play(data: Dictionary) -> bool:
	var level: LevelData = LevelData.from_dict(data)
	if level == null:
		fail("from_dict returned null")
		return false
	if not level.is_valid():
		return false
	var session: GameSession = GameSession.create(level)
	if session == null:
		fail("a valid level could not be played")
		return true
	var guard: int = 0
	while not session.is_finished and guard < 64:
		guard += 1
		session.apply_actions(level.solution_actions(session.turn_index))
		session.preview_pulse()
		session.resolve_pulse()
	session.get_summary()
	return true


## Every (container, key) slot of the full level, as paths from the root.
func _slots(value: Variant, path: Array, out: Array) -> void:
	if typeof(value) == TYPE_DICTIONARY:
		var dict: Dictionary = value
		for key: Variant in dict:
			var next: Array = path.duplicate()
			next.append(key)
			out.append(next)
			_slots(dict[key], next, out)
	elif typeof(value) == TYPE_ARRAY:
		var list: Array = value
		for i: int in list.size():
			var next: Array = path.duplicate()
			next.append(i)
			out.append(next)
			_slots(list[i], next, out)


## Deep copy of `root` with the slot at `path` replaced (or erased).
func _mutated(root: Dictionary, path: Array, replacement: Variant, erase: bool) -> Dictionary:
	var copy: Dictionary = root.duplicate(true)
	var container: Variant = copy
	for i: int in path.size() - 1:
		container = container[path[i]]
	var last: Variant = path[path.size() - 1]
	if typeof(container) == TYPE_DICTIONARY:
		var dict: Dictionary = container
		if erase:
			dict.erase(last)
		else:
			dict[last] = replacement
	else:
		var list: Array = container
		var index: int = last
		if erase:
			list.remove_at(index)
		else:
			list[index] = replacement
	return copy


func test_full_level_is_valid_and_playable() -> void:
	var level: LevelData = LevelData.from_dict(_full_level())
	assert_eq(level.errors, PackedStringArray(), "the fuzz base level must be valid")
	assert_eq(level.warnings, PackedStringArray())
	assert_true(_load_and_play(_full_level()))


func test_junk_in_every_slot_never_crashes() -> void:
	var base: Dictionary = _full_level()
	var slots: Array = []
	_slots(base, [], slots)
	assert_true(slots.size() > 80, "the fuzz covers every key and array entry (%d slots)" % slots.size())
	var valid: int = 0
	var invalid: int = 0
	for path: Array in slots:
		for junk: Variant in _junk:
			if _load_and_play(_mutated(base, path, junk, false)):
				valid += 1
			else:
				invalid += 1
	assert_true(invalid > 1000, "most junk is rejected with errors (%d invalid, %d still valid)" % [invalid, valid])


func test_removing_any_key_or_entry_never_crashes() -> void:
	var base: Dictionary = _full_level()
	var slots: Array = []
	_slots(base, [], slots)
	var invalid: int = 0
	for path: Array in slots:
		if not _load_and_play(_mutated(base, path, null, true)):
			invalid += 1
	assert_true(invalid >= 10, "missing required keys are reported (%d)" % invalid)


func test_required_keys_are_reported_by_name() -> void:
	var required: Dictionary = {
		"number": "number:", "name": "name:", "grid_size": "grid_size:",
		"operators_available": "operators_available:", "sources": "sources:",
		"collection_zones": "collection_zones:", "stars": "stars:",
	}
	for key: String in required:
		var data: Dictionary = _full_level()
		data.erase(key)
		var level: LevelData = LevelData.from_dict(data)
		assert_false(level.is_valid(), "missing '%s'" % key)
		assert_any_contains(level.errors, required[key])
	assert_false(LevelData.from_dict({}).is_valid(), "an empty object")
	assert_true(LevelData.from_dict({}).errors.size() >= 7, "every missing key is listed at once")


func test_errors_name_the_exact_entry() -> void:
	var data: Dictionary = _full_level()
	data["sources"][1]["wave"] = [1, "two"]
	data["collection_zones"][1]["position"] = [0, 3]
	data["solution"][1]["actions"][1]["to"] = [6, 3]
	var level: LevelData = LevelData.from_dict(data)
	assert_any_contains(level.errors, "sources[1].wave[1]")
	assert_any_contains(level.errors, "collection_zones[1].position: [0, 3] overlaps sources[0]")
	assert_any_contains(level.errors, "solution[1].actions[1].to: [6, 3] is not an empty cell (collection_zones[0])")


func test_huge_turn_counts_are_rejected_quickly() -> void:
	# Regression: "turns": 1e30 used to loop (almost) forever inside the loader.
	for value: Variant in [1e30, 9999999999, 100, 0, -3]:
		var data: Dictionary = _full_level()
		data["turns"] = value
		var level: LevelData = LevelData.from_dict(data)
		assert_any_contains(level.errors, "turns: must be an integer 1-99")
	var long_wave: Array = []
	long_wave.resize(150)
	long_wave.fill(1)
	var data_long: Dictionary = _full_level()
	data_long.erase("turns")
	data_long.erase("solution")
	data_long["sources"][0]["wave"] = long_wave
	assert_any_contains(LevelData.from_dict(data_long).errors, "at most 99 turns")
	var ninety_nine: Dictionary = _full_level()
	ninety_nine.erase("solution")
	ninety_nine["turns"] = 99
	ninety_nine["sources"][0]["wave"] = long_wave.slice(0, 99)
	assert_eq(LevelData.from_dict(ninety_nine).errors, PackedStringArray(), "99 turns is the limit")


func test_broken_files_report_errors() -> void:
	var contents: Array[String] = [
		"", " ", "null", "42", "\"text\"", "[]", "[{}]", "{", "{]", "{\"number\": }", "{\"number\": 1",
		char(1) + char(2) + char(65533), "not json at all", "{\"number\": 1}", "{}",
	]
	for text: String in contents:
		var file: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var level: LevelData = LevelData.load_from_file(TEMP_PATH)
		assert_not_null(level)
		assert_false(level.is_valid(), "content %s" % text.c_escape())
		assert_true(level.errors.size() > 0)
		assert_eq(level.source_path, TEMP_PATH)


func test_level_manager_survives_missing_and_out_of_range_levels() -> void:
	var manager: Node = LevelManagerScript.new()
	for n: int in [-5, 0, 49, 1000]:
		assert_false(manager.has_level(n))
		assert_null(manager.load_level(n))
		var meta: Dictionary = manager.get_level_meta(n)
		assert_eq(meta["number"], n)
		assert_true(meta.has("name") and meta.has("world") and meta.has("id"))
	assert_eq(manager.world_name(0), "")
	assert_eq(manager.next_level(48), 0)
	manager.free()


# --- Session safety ----------------------------------------------------------

func _session() -> GameSession:
	return make_session({
		"operators_available": {"adder": 2, "subtractor": 1},
		"obstacles": [{"position": [3, 1], "type": "wall"}],
	})


func test_operators_cannot_be_placed_on_blocked_cells() -> void:
	var session: GameSession = _session()
	var blocked: Dictionary = {
		Vector2i(3, 1): "cell is a Barrier",
		Vector2i(0, 3): "cell is an Emitter",
		Vector2i(6, 3): "cell is an Observer",
		Vector2i(-1, 3): "outside the grid",
		Vector2i(7, 3): "outside the grid",
		Vector2i(3, -1): "outside the grid",
		Vector2i(3, 7): "outside the grid",
	}
	var changes: Array[int] = [0]
	session.operators_changed.connect(func() -> void: changes[0] += 1)
	for pos: Vector2i in blocked:
		assert_false(session.can_place(ADDER, pos), str(pos))
		assert_eq(session.placement_problem(ADDER, pos), blocked[pos])
		assert_false(session.place_operator(ADDER, pos, RIGHT), str(pos))
		assert_null(session.get_operator(pos))
	assert_eq(session.stock_remaining(ADDER), 2, "refused placements cost no stock")
	assert_eq(changes[0], 0)

	assert_true(session.place_operator(ADDER, Vector2i(2, 2), RIGHT))
	assert_false(session.can_place(SUBTRACTOR, Vector2i(2, 2)), "occupied")
	assert_eq(session.placement_problem(SUBTRACTOR, Vector2i(2, 2)), "This cell is taken. Pick an empty cell, or move the operator first.")
	assert_false(session.place_operator(SUBTRACTOR, Vector2i(2, 2), RIGHT))
	assert_eq(session.get_operator(Vector2i(2, 2)).type, ADDER, "the first operator stays")
	assert_eq(session.stock_remaining(SUBTRACTOR), 1)

	# Moving follows the same cell rules.
	for pos: Vector2i in blocked:
		assert_false(session.move_operator(Vector2i(2, 2), pos), "move to %s" % str(pos))
	assert_not_null(session.get_operator(Vector2i(2, 2)))
	# Bad operator types and directions.
	assert_false(session.place_operator(-1, Vector2i(1, 1), RIGHT))
	assert_false(session.place_operator(4, Vector2i(1, 1), RIGHT))
	assert_false(session.place_operator(ADDER, Vector2i(1, 1), Vector2i(1, 1)), "diagonal")
	assert_false(session.place_operator(ADDER, Vector2i(1, 1), Vector2i.ZERO))
	assert_eq(session.stock_remaining(ADDER), 1)
	assert_eq(session.operators_placed().size(), 1)


func test_removing_an_operator_returns_it_to_stock() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"operators_available": {"adder": 2},
	})
	assert_true(session.place_operator(ADDER, Vector2i(1, 1), UP))
	assert_true(session.place_operator(ADDER, Vector2i(2, 1), UP))
	assert_eq(session.stock_remaining(ADDER), 0)
	assert_false(session.can_place(ADDER, Vector2i(4, 4)))
	assert_true(session.remove_operator(Vector2i(1, 1)))
	assert_eq(session.stock_remaining(ADDER), 1)
	assert_true(session.can_place(ADDER, Vector2i(1, 1)), "the cell is free again")
	assert_false(session.remove_operator(Vector2i(1, 1)), "nothing left to remove")
	assert_eq(session.stock_remaining(ADDER), 1, "a failed removal does not add stock")
	# Stock also comes back in a later Plan phase.
	session.resolve_pulse()
	session.begin_plan()
	assert_true(session.remove_operator(Vector2i(2, 1)))
	assert_eq(session.stock_remaining(ADDER), 2)
	assert_eq(session.operators_placed().size(), 0)


func test_everything_is_safe_after_the_level_ended() -> void:
	var session: GameSession = _session()
	session.place_operator(ADDER, Vector2i(2, 2), RIGHT)
	var last: TurnResult = session.resolve_pulse()
	assert_eq(last.outcome, &"win")
	var score: int = session.score
	var signals: Array[int] = [0]
	session.turn_resolved.connect(func(_r: RefCounted) -> void: signals[0] += 1)
	session.ended.connect(func(_o: StringName) -> void: signals[0] += 1)
	session.phase_changed.connect(func(_p: StringName) -> void: signals[0] += 1)
	session.operators_changed.connect(func() -> void: signals[0] += 1)

	for i: int in 3:
		assert_null(session.resolve_pulse())
		assert_null(session.preview_pulse())
	assert_false(session.begin_plan())
	assert_false(session.place_operator(ADDER, Vector2i(4, 4), UP))
	assert_false(session.can_place(ADDER, Vector2i(4, 4)))
	assert_eq(session.placement_problem(ADDER, Vector2i(4, 4)), "Operators can change once the pulse has finished.")
	assert_false(session.remove_operator(Vector2i(2, 2)))
	assert_false(session.rotate_operator(Vector2i(2, 2)))
	assert_false(session.move_operator(Vector2i(2, 2), Vector2i(4, 4)))
	assert_false(session.apply_action({"op": "remove", "pos": [2, 2]}))
	assert_false(session.apply_actions([{"op": "place", "type": "adder", "pos": [4, 4], "dir": "up"}]))
	assert_false(session.debug_queue_spawn(RED, 1, Vector2i(1, 1), RIGHT))
	assert_eq(session.get_wave_preview(true).size(), 0)
	assert_eq(session.solution_actions_for_current_turn().size(), 0)
	assert_eq(session.turns_remaining(), 0)

	assert_eq(signals[0], 0, "nothing is emitted after the end")
	assert_eq(session.score, score)
	assert_eq(session.turn_index, 1)
	assert_eq(session.outcome, &"win")
	assert_eq(session.phase, &"ended")
	assert_true(session.last_result == last)
	assert_eq(session.get_summary()["outcome"], &"win")
	assert_eq(session.zone_progress().size(), 1)
	assert_not_null(session.get_operator(Vector2i(2, 2)), "the board stays as it was")


func test_queries_with_bad_arguments_are_safe() -> void:
	var session: GameSession = _session()
	assert_eq(session.zone_delivered(-1), 0)
	assert_eq(session.zone_delivered(99), 0)
	assert_eq(session.stock_remaining(-1), 0)
	assert_eq(session.stock_remaining(99), 0)
	assert_null(session.get_operator(Vector2i(-3, 40)))
	assert_false(session.has_combo(&"no_such_combo"))
	assert_eq(session.placement_problem(99, Vector2i(1, 1)), "unknown operator type")
	assert_false(session.rotate_operator(Vector2i(-1, -1)))
	assert_false(session.remove_operator(Vector2i(99, 99)))
	assert_false(session.move_operator(Vector2i(99, 99), Vector2i(1, 1)))
	assert_eq(session.grid.cell_kind(Vector2i(99, 99)), GameTypes.CellKind.WALL)
	assert_eq(session.grid.source_index_at(Vector2i(99, 99)), -1)
	assert_null(session.grid.collector_at(Vector2i(-1, -1)))
	assert_eq(session.level.solution_actions(-1).size(), 0)
	assert_eq(session.level.emitted_on_turn(99), 0)
	assert_eq(session.level.stock_of(99), 0)


func test_junk_actions_are_rejected_with_a_message() -> void:
	var session: GameSession = _session()
	var ops: Array[String] = ["place", "remove", "rotate", "move", "", "explode"]
	var rejected: int = 0
	for op: String in ops:
		for junk: Variant in _junk:
			for key: String in ["type", "pos", "dir", "from", "to"]:
				var action: Dictionary = {"op": op, "type": "adder", "pos": [9, 9], "dir": "up", "from": [9, 9], "to": [9, 9]}
				action[key] = junk
				if not session.apply_action(action):
					rejected += 1
					if session.last_action_error.is_empty():
						fail("no message for %s" % str(action))
	for junk: Variant in _junk:
		if not session.apply_action({"op": junk}):
			rejected += 1
		if not session.apply_actions([junk]):
			rejected += 1
	assert_true(rejected > 800, "%d junk actions were rejected" % rejected)
	assert_eq(session.operators_placed().size(), 0, "none of them changed the board")
	assert_eq(session.stock_remaining(ADDER), 2)


func test_preview_leaves_no_trace_even_with_debug_spawns() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [2, 2], 6)],
		"collection_zones": [collector([6, 3], [], 4)],
		"operators_available": {"adder": 1, "subtractor": 1, "multiplier": 1, "divider": 1},
		"entropy": entropy_dict(),
	})
	session.place_operator(DIVIDER, Vector2i(1, 3), RIGHT)
	session.place_operator(ADDER, Vector2i(2, 3), RIGHT)
	session.place_operator(MULTIPLIER, Vector2i(3, 3), RIGHT)
	session.place_operator(SUBTRACTOR, Vector2i(5, 3), RIGHT)
	session.debug_queue_spawn(GREEN, 9, Vector2i(3, 0), DOWN)
	var before: String = _fingerprint(session)
	for i: int in 3:
		var preview: TurnResult = session.preview_pulse()
		assert_true(preview.is_preview)
		assert_true(preview.combos.size() > 0, "the preview really ran the chain")
		# Scribbling on a preview result must not reach the session either.
		preview.steps.clear()
		preview.zone_delivered.fill(99)
		preview.combo_ids.clear()
	assert_eq(_fingerprint(session), before)
	assert_eq(session.get_wave_preview().size(), 2, "the queued debug spawn is still queued")
	var real: TurnResult = session.resolve_pulse()
	assert_eq(real.emitted_count, 3)
	assert_ne(_fingerprint(session), before)


func _fingerprint(session: GameSession) -> String:
	var ops: Array = []
	for op: OperatorBase in session.operators_placed():
		ops.append(op.snapshot())
	var stock: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		stock.append(session.stock_remaining(op_type))
	return str([
		session.turn_index, session.phase, session.score, session.chaos, session.is_finished,
		session.outcome, session.stars, session.zone_progress(), session.combos_triggered,
		session.combo_ids_triggered, session.collected_total, session.lost_total,
		session.perfect_turns, ops, stock, session.get_wave_preview(true),
		session.scoring.turn_scores, session.operators_unused(), session.last_result == null,
		session.entropy.weights, session.get_summary(),
	])
