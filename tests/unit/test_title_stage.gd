extends "res://tests/test_base.gd"
## TitleStage (src/systems/title_stage.gd, entry menu plan T1 with the
## owner's answers of 2026-11-27): two takes at once, one each way, played by
## the real GameSession and timed to pass each other between two pills; the
## deck rules for every entry x type, the order, the meeting pairs, the clock
## (determinism, hold, gap), the still cycle and the purity scan.

const TitleStage := preload("res://src/systems/title_stage.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const VISITS: int = 5
const CYCLES: int = 16


func _cycles_of(visit: int, count: int) -> Array:
	var stage: TitleStage = TitleStage.new(TitleStage.SEED, visit)
	var out: Array = [stage.cycle()]
	while out.size() < count:
		var at: int = stage.cycle_index()
		stage.step(stage.cycle().duration - stage.cycle_time() + TitleStage.GAP_SECONDS * 0.5)
		assert_eq(stage.cycle_index(), at + 1, "one cycle at a time")
		out.append(stage.cycle())
	return out


func _signature(made: TitleStage.Cycle) -> String:
	return "%d:%d:%d/%d:%d:%d@%.4f" % [made.right.type, made.right.count, made.right.density,
		made.left.type, made.left.count, made.left.density, made.left_start - made.right_start]


# ----------------------------------------------------------------------------
# The order and the decks
# ----------------------------------------------------------------------------

func test_the_order_is_the_mocks() -> void:
	assert_eq(TitleStage.ORDER, [GameTypes.OpType.SUBTRACTOR, GameTypes.OpType.ADDER, GameTypes.OpType.DIVIDER, GameTypes.OpType.MULTIPLIER],
		"Tide, Kin, Prism, Echo from the left")
	assert_eq(TitleStage.PILL_COLUMNS, [2, 4, 6, 8])
	assert_eq(TitleStage.COLUMNS, 11)
	assert_eq(TitleStage.ROW, 1)
	# The mock's two lanes: Observer, Emitter, the pills, Emitter, Observer.
	for lane: StringName in [TitleStage.LANE_NARROW, TitleStage.LANE_WIDE]:
		var columns: int = TitleStage.columns_of(lane)
		assert_eq(TitleStage.observer_column(lane, TitleStage.LEFT), 0, "%s: an Observer on column 0" % lane)
		assert_eq(TitleStage.emitter_column(lane, TitleStage.RIGHT), 1, "%s: an Emitter beside it" % lane)
		assert_eq(TitleStage.emitter_column(lane, TitleStage.LEFT), columns - 2, "%s: an Emitter at the other end" % lane)
		assert_eq(TitleStage.observer_column(lane, TitleStage.RIGHT), columns - 1, "%s: and an Observer beside it" % lane)
	assert_eq(TitleStage.columns_of(TitleStage.LANE_WIDE), 16)
	assert_eq(TitleStage.pill_columns_of(TitleStage.LANE_WIDE), [3, 6, 9, 12])
	assert_eq(TitleStage.lane_for_width(16.0 * 44.0), TitleStage.LANE_WIDE)
	assert_eq(TitleStage.lane_for_width(16.0 * 44.0 - 1.0), TitleStage.LANE_NARROW)


func test_key_order_has_no_start_from_the_right() -> void:
	# Tide removes density 1 and 2 and Prism only makes 1 and 2: with Prism
	# last from the left, nothing reaches the far end from the right.
	var good: int = 0
	for count: int in [1, 2, 3]:
		for density: int in range(1, 10):
			var take: TitleStage.Take = TitleStage.play(TitleStage.LEFT, 0, count, density, TitleStage.KEY_ORDER)
			assert_true(take.errors.is_empty(), "the key order level plays: %s" % str(take.errors))
			if TitleStage.rules(take).is_empty():
				good += 1
	assert_eq(good, 0, "key order has no valid right-to-left start (the reason ORDER is not key order)")


func test_the_decks_are_every_start_that_obeys_the_rules() -> void:
	for direction: int in [TitleStage.RIGHT, TitleStage.LEFT]:
		var deck: Array = TitleStage.DECK_RIGHT if direction == TitleStage.RIGHT else TitleStage.DECK_LEFT
		var expected: Array = []
		for count: int in [1, 2, 3]:
			for density: int in range(1, 10):
				var ok: bool = true
				for type: int in 4:
					if not TitleStage.rules(TitleStage.play(direction, type, count, density)).is_empty():
						ok = false
				if ok:
					expected.append([count, density])
		assert_eq(deck, expected, "deck %d is all the valid starts" % direction)


func test_every_deck_entry_and_type_obeys_the_rules() -> void:
	for direction: int in [TitleStage.RIGHT, TitleStage.LEFT]:
		var deck: Array = TitleStage.DECK_RIGHT if direction == TitleStage.RIGHT else TitleStage.DECK_LEFT
		var two_types: int = 0
		for entry: Array in deck:
			for type: int in 4:
				var take: TitleStage.Take = TitleStage.play(direction, type, int(entry[0]), int(entry[1]))
				var label: String = "dir %d %dx%d type %d" % [direction, entry[0], entry[1], type]
				assert_eq(TitleStage.rules(take), PackedStringArray(), label)
				assert_eq(take.acted_columns, TitleStage.PILL_COLUMNS, "%s: all four act" % label)
				assert_true(take.collected >= 1, "%s: a collect" % label)
				assert_eq(take.lost, 0, "%s: nothing lost" % label)
				for step: Array in take.result.steps:
					for event: Dictionary in step:
						assert_ne(event["t"], &"lost", label)
				for alive: int in take.alive_after:
					assert_true(alive <= TitleStage.MAX_BEADS, "%s: at most 12 alive" % label)
				assert_eq(take.facing(), GameTypes.DIR_RIGHT if direction == TitleStage.RIGHT else GameTypes.DIR_LEFT)
			if TitleStage.play(direction, 0, int(entry[0]), int(entry[1])).types_seen.size() >= 2:
				two_types += 1
		assert_true(two_types * 2 >= deck.size(), "at least half of deck %d makes two types (%d of %d)" % [direction, two_types, deck.size()])


func test_level_dict_is_a_valid_miniature_level() -> void:
	for lane: StringName in [TitleStage.LANE_NARROW, TitleStage.LANE_WIDE]:
		var last: int = TitleStage.columns_of(lane) - 1
		for direction: int in [TitleStage.RIGHT, TitleStage.LEFT]:
			_check_level_dict(lane, direction, last)


func _check_level_dict(lane: StringName, direction: int, last: int) -> void:
	var data: Dictionary = TitleStage.level_dict(direction, 2, 2, 5, lane)
	var level: LevelData = LevelData.from_dict(data)
	assert_true(level.is_valid(), str(level.errors))
	assert_eq(data["grid_size"], [last + 1, 3])
	var source: Dictionary = (data["sources"] as Array)[0]
	var zone: Dictionary = (data["collection_zones"] as Array)[0]
	assert_eq(source["position"], [1 if direction == TitleStage.RIGHT else last - 1, 1], "%s: the Emitter beside its end's Observer" % lane)
	assert_eq(zone["position"], [last if direction == TitleStage.RIGHT else 0, 1], "%s: the Observer at the other end" % lane)
	assert_false(zone.has("accepts"), "the Observer accepts every type")
	assert_eq(source["type"], "green")
	assert_eq(source["wave"], [2])


# ----------------------------------------------------------------------------
# The cycles: two takes, one each way, crossing between two pills
# ----------------------------------------------------------------------------

func test_every_cycle_has_one_take_each_way() -> void:
	for visit: int in VISITS:
		var types: Dictionary = {}
		var index: int = 0
		for made: TitleStage.Cycle in _cycles_of(visit, CYCLES):
			assert_true(made.is_ok(), "visit %d: %s" % [visit, str(made.problems)])
			assert_false(made.fallback, "visit %d: a pairing was found" % visit)
			assert_eq(made.right.direction, TitleStage.RIGHT)
			assert_eq(made.left.direction, TitleStage.LEFT)
			assert_ne(made.right.type, made.left.type, "the two pulses are of different types")
			if index < 6:
				types[made.right.type] = true
				types[made.left.type] = true
			index += 1
		assert_eq(types.size(), 4, "visit %d: all four types in the first 12 takes" % visit)


func test_the_fronts_pass_between_two_pills() -> void:
	# CROSS_X lies in a cell with no pill, between two neighbouring pills.
	var cell: int = int(floor(TitleStage.CROSS_X))
	assert_false(TitleStage.PILL_COLUMNS.has(cell), "no pill on the crossing cell")
	assert_true(TitleStage.PILL_COLUMNS.has(cell - 1) and TitleStage.PILL_COLUMNS.has(cell + 1), "a pill on each side")
	for visit: int in VISITS:
		for made: TitleStage.Cycle in _cycles_of(visit, CYCLES):
			assert_true(is_zero_approx(minf(made.right_start, made.left_start)), "one take starts the cycle")
			var t: float = made.cross_time
			assert_true(t > 0.0 and t < made.duration)
			var front_right: float = -INF
			for id: int in made.right.tracks:
				var x: float = made.right.x_at(id, t - made.right_start)
				if not is_nan(x):
					front_right = maxf(front_right, x)
			var front_left: float = INF
			for id: int in made.left.tracks:
				var x: float = made.left.x_at(id, t - made.left_start)
				if not is_nan(x):
					front_left = minf(front_left, x)
			assert_near(front_right, TitleStage.CROSS_X, "visit %d: the right-going front is at the crossing" % visit, 0.001)
			assert_near(front_left, TitleStage.CROSS_X, "visit %d: the left-going front is at the crossing" % visit, 0.001)
			assert_eq(made.right.type_at(_front_id(made.right, t - made.right_start), t - made.right_start), made.right.type,
				"the right-going front still has its own type (it has met only Tide and Kin)")


func _front_id(take: TitleStage.Take, t: float) -> int:
	var best: int = -1
	var best_x: float = -INF
	for id: int in take.tracks:
		var x: float = take.x_at(id, t)
		if not is_nan(x) and x * take.direction > best_x:
			best_x = x * take.direction
			best = id
	return best


func test_at_most_twelve_beads_across_both_takes() -> void:
	for visit: int in VISITS:
		for made: TitleStage.Cycle in _cycles_of(visit, CYCLES):
			assert_true(made.peak_beads <= TitleStage.MAX_BEADS, "peak %d" % made.peak_beads)
			assert_true(made.peak_beads > 0)
			var t: float = 0.0
			while t < made.duration:
				assert_true(made.beads_alive(t) <= TitleStage.MAX_BEADS, "visit %d at %.2f s: %d" % [visit, t, made.beads_alive(t)])
				t += 0.05


# ----------------------------------------------------------------------------
# The meeting
# ----------------------------------------------------------------------------

func test_meeting_pairs_pair_different_types_of_the_two_takes() -> void:
	for visit: int in VISITS:
		for made: TitleStage.Cycle in _cycles_of(visit, CYCLES):
			assert_false(made.meetings.is_empty(), "every cycle has a meeting")
			assert_true(made.meetings.size() <= TitleStage.MEETINGS_MAX)
			assert_eq(made.meetings, TitleStage.meeting_pairs(made), "computed once, the same again")
			var seen_a: Dictionary = {}
			var seen_b: Dictionary = {}
			var last_t: float = -INF
			for pair: Dictionary in made.meetings:
				var a: int = pair["a"]
				var b: int = pair["b"]
				var t: float = pair["t"]
				assert_true(made.right.tracks.has(a), "a is a bead of the right-going take")
				assert_true(made.left.tracks.has(b), "b is a bead of the left-going take")
				assert_false(seen_a.has(a) or seen_b.has(b), "each bead once")
				seen_a[a] = true
				seen_b[b] = true
				assert_ne(pair["type_a"], pair["type_b"], "only different types meet")
				assert_eq(pair["type_a"], made.right.type_at(a, t - made.right_start))
				assert_eq(pair["type_b"], made.left.type_at(b, t - made.left_start))
				assert_near(made.right.x_at(a, t - made.right_start), made.left.x_at(b, t - made.left_start), "they pass at t", 0.001)
				assert_near(float(pair["x"]), made.right.x_at(a, t - made.right_start), "x is where", 0.001)
				assert_true(t >= last_t, "earliest first")
				last_t = t
				assert_true(t > 0.0 and t < made.duration)
			assert_near(float(made.meetings[0]["t"]), made.cross_time, "the first meeting is the fronts' crossing", 0.001)


func test_no_meeting_when_the_passing_beads_share_a_type() -> void:
	# The left take of 1 x 3 never makes a second type, and the right take
	# has met only Tide and Kin when they pass: same type, no meeting.
	var made: TitleStage.Cycle = TitleStage.pair(
		TitleStage.play(TitleStage.RIGHT, 1, 2, 6), TitleStage.play(TitleStage.LEFT, 1, 1, 3))
	assert_eq(made.left.types_seen, [1], "one type in the left take")
	assert_true(made.meetings.is_empty(), "no pair of the same type")
	assert_false(made.is_ok(), "a cycle needs a meeting")
	var other: TitleStage.Cycle = TitleStage.pair(
		TitleStage.play(TitleStage.RIGHT, 0, 2, 6), TitleStage.play(TitleStage.LEFT, 1, 1, 3))
	assert_false(other.meetings.is_empty(), "with another type they meet")


func test_a_cycle_is_one_take_each_way() -> void:
	var made: TitleStage.Cycle = TitleStage.pair(
		TitleStage.play(TitleStage.RIGHT, 0, 2, 6), TitleStage.play(TitleStage.RIGHT, 1, 2, 6))
	assert_false(made.is_ok())


# ----------------------------------------------------------------------------
# The clock
# ----------------------------------------------------------------------------

func test_the_same_seed_and_visit_give_the_same_stage() -> void:
	for visit: int in VISITS:
		var one: Array = _cycles_of(visit, 8)
		var two: Array = _cycles_of(visit, 8)
		for i: int in one.size():
			assert_eq(_signature(one[i]), _signature(two[i]), "visit %d cycle %d" % [visit, i])
	var a: PackedStringArray = PackedStringArray()
	var b: PackedStringArray = PackedStringArray()
	for made: TitleStage.Cycle in _cycles_of(0, 6):
		a.append(_signature(made))
	for made: TitleStage.Cycle in _cycles_of(1, 6):
		b.append(_signature(made))
	assert_ne(a, b, "another visit, another sequence")


func test_split_steps_equal_one_step() -> void:
	var one: TitleStage = TitleStage.new(TitleStage.SEED, 2)
	var two: TitleStage = TitleStage.new(TitleStage.SEED, 2)
	one.step(37.25)
	for i: int in 149:
		two.step(0.25)
	two.step(0.0)
	assert_eq(one.cycle_index(), two.cycle_index())
	assert_near(one.cycle_time(), two.cycle_time(), "the same moment", 0.0001)
	assert_eq(_signature(one.cycle()), _signature(two.cycle()))
	var three: TitleStage = TitleStage.new(TitleStage.SEED, 2)
	three.step(12.5)
	three.step(24.75)
	assert_eq(three.cycle_index(), one.cycle_index())
	assert_near(three.cycle_time(), one.cycle_time(), "step(a); step(b) is step(a + b)", 0.0001)


func test_lead_gap_and_running() -> void:
	var stage: TitleStage = TitleStage.new()
	assert_near(stage.cycle_time(), -TitleStage.LEAD_SECONDS, "dark before the first cycle")
	assert_false(stage.running())
	stage.step(TitleStage.LEAD_SECONDS + 0.01)
	assert_true(stage.running(), "the first cycle plays")
	var first: TitleStage.Cycle = stage.cycle()
	stage.step(first.duration - stage.cycle_time() + 0.01)
	assert_eq(stage.cycle_index(), 1, "the next cycle is drawn at once")
	assert_false(stage.running(), "but the dark comes first")
	assert_near(stage.cycle_time(), -TitleStage.GAP_SECONDS + 0.01, "the gap counts up to 0", 0.0001)
	stage.step(TitleStage.GAP_SECONDS)
	assert_true(stage.running())
	stage.step(-1.0)
	assert_eq(stage.cycle_index(), 1, "a negative step does nothing")


func test_hold_lets_the_cycle_finish_and_starts_none() -> void:
	var stage: TitleStage = TitleStage.new()
	stage.step(TitleStage.LEAD_SECONDS + 1.0)
	stage.hold = true
	assert_true(stage.running(), "the cycle that plays goes on")
	var made: TitleStage.Cycle = stage.cycle()
	stage.step(made.duration + 30.0)
	assert_eq(stage.cycle_index(), 0, "no new cycle while held")
	assert_near(stage.cycle_time(), made.duration, "it waits on its last moment")
	assert_false(stage.running())
	stage.step(5.0)
	assert_eq(stage.cycle_index(), 0)
	stage.hold = false
	stage.step(0.25)
	assert_eq(stage.cycle_index(), 1, "released: the next cycle")
	assert_near(stage.cycle_time(), -TitleStage.GAP_SECONDS + 0.25, "after the whole gap", 0.0001)


func test_hold_in_the_lead_starts_no_cycle() -> void:
	var stage: TitleStage = TitleStage.new()
	stage.hold = true
	stage.step(TitleStage.LEAD_SECONDS + 5.0)
	assert_false(stage.running(), "held from the start: the first cycle does not start")
	assert_near(stage.cycle_time(), -TitleStage.LEAD_SECONDS, "the dark waits where it was")
	stage.hold = false
	stage.step(TitleStage.LEAD_SECONDS + 0.01)
	assert_true(stage.running(), "released: the rest of the lead, then the cycle")
	assert_eq(stage.cycle_index(), 0)


func test_hold_in_the_gap_starts_no_cycle() -> void:
	var stage: TitleStage = TitleStage.new()
	stage.step(TitleStage.LEAD_SECONDS + stage.cycle().duration + 0.1)
	assert_eq(stage.cycle_index(), 1)
	assert_false(stage.running(), "in the gap")
	var at: float = stage.cycle_time()
	stage.hold = true
	for i: int in 300:
		stage.step(0.05)
	assert_false(stage.running(), "held in the gap: the next cycle does not start")
	assert_near(stage.cycle_time(), at, "the gap waits where it was", 0.0001)
	assert_eq(stage.cycle_index(), 1)
	stage.hold = false
	stage.step(-at + 0.01)
	assert_true(stage.running(), "released: the rest of the gap, then the cycle")


func test_times_against_the_light_rules() -> void:
	assert_true(TitleStage.GAP_SECONDS >= StageLight.FALL_SECONDS + 2.0 * UiStyle.LIGHT_EASE_MIN - 0.0001,
		"every light has fallen in the gap")
	assert_true(TitleStage.STEP_SECONDS >= UiStyle.LIGHT_EASE_MIN, "a step is no shorter than a light's ease")
	assert_true(TitleStage.LEAD_SECONDS > 0.0)
	assert_true(TitleStage.STEP_SECONDS > 0.35, "slower than the board")


# ----------------------------------------------------------------------------
# The still cycle
# ----------------------------------------------------------------------------

func test_the_still_cycle_is_fixed_and_shows_two_types() -> void:
	var one: TitleStage.Cycle = TitleStage.still_cycle()
	var two: TitleStage.Cycle = TitleStage.still_cycle()
	assert_eq(one, two, "one object, never redrawn")
	assert_true(one.is_ok(), str(one.problems))
	assert_eq([one.right.type, one.right.count, one.right.density], TitleStage.STILL_RIGHT)
	assert_eq([one.left.type, one.left.count, one.left.density], TitleStage.STILL_LEFT)
	assert_true(one.right.types_seen.size() >= 2, "the right-going take leaves two types after Prism")
	assert_false(one.meetings.is_empty(), "and the still picture has a meeting")
	assert_eq(_signature(TitleStage.still_cycle()), _signature(one), "the same after many stages")


# ----------------------------------------------------------------------------
# The merged log (THE MERGED LOG)
# ----------------------------------------------------------------------------

func test_every_take_starts_on_a_whole_step() -> void:
	for visit: int in VISITS:
		for made: TitleStage.Cycle in _cycles_of(visit, CYCLES):
			assert_true(TitleStage.starts_on_steps(made), "visit %d: %s starts at %.3f / %.3f s" % [visit, _signature(made), made.right_start, made.left_start])


func test_the_merged_log_holds_both_takes_step_by_step() -> void:
	for visit: int in 3:
		for made: TitleStage.Cycle in _cycles_of(visit, 6):
			var log: TurnResult = TitleStage.merged(made)
			var shift_r: int = TitleStage.step_of(made.right_start)
			var shift_l: int = TitleStage.step_of(made.left_start)
			var wanted: int = maxi(shift_r + made.right.result.steps.size(), shift_l + made.left.result.steps.size())
			assert_eq(log.steps.size(), wanted, "as many steps as the later take ends on")
			assert_near(float(log.steps.size()) * TitleStage.STEP_SECONDS, made.duration, "the merged log lasts the cycle", 0.001)
			for i: int in log.steps.size():
				var expected: int = 0
				for pair: Array in [[made.right, shift_r], [made.left, shift_l]]:
					var take: TitleStage.Take = pair[0]
					var k: int = i - int(pair[1])
					if k >= 0 and k < take.result.steps.size():
						expected += (take.result.steps[k] as Array).size()
				assert_eq((log.steps[i] as Array).size(), expected, "step %d has the events of both takes" % i)
			assert_eq(log.collected_count, made.right.result.collected_count + made.left.result.collected_count)


func test_the_left_takes_ids_are_moved_up_and_nothing_else_changes() -> void:
	var made: TitleStage.Cycle = TitleStage.still_cycle()
	var log: TurnResult = TitleStage.merged(made)
	var shift: int = TitleStage.step_of(made.left_start)
	var right_ids: Dictionary[int, bool] = {}
	for step: Array in made.right.result.steps:
		for event: Dictionary in step:
			if event.has("id") and StringName(event["t"]) != &"combo":
				right_ids[int(event["id"])] = true
	for k: int in made.left.result.steps.size():
		var source: Array = made.left.result.steps[k]
		var merged_step: Array = log.steps[k + shift]
		var left_part: Array = merged_step.slice(merged_step.size() - source.size())
		for j: int in source.size():
			var before: Dictionary = source[j]
			var after: Dictionary = left_part[j]
			assert_eq(after["t"], before["t"], "the same event")
			match StringName(before["t"]):
				&"spawn", &"move", &"collect", &"lost":
					assert_eq(int(after["id"]), int(before["id"]) + TitleStage.LEFT_ID_OFFSET)
					assert_false(right_ids.has(int(after["id"])), "no id is shared with the other take")
				&"operate":
					assert_eq(after["pos"], before["pos"])
					assert_eq(after["dir"], before["dir"], "an operate keeps its own take's facing")
					for i: int in (before["inputs"] as Array).size():
						assert_eq(int(after["inputs"][i]), int(before["inputs"][i]) + TitleStage.LEFT_ID_OFFSET)
					for i: int in (before["outputs"] as Array).size():
						assert_eq(int(after["outputs"][i]["id"]), int(before["outputs"][i]["id"]) + TitleStage.LEFT_ID_OFFSET)
					for a: int in (before["actions"] as Array).size():
						for i: int in (before["actions"][a]["outputs"] as Array).size():
							assert_eq(int(after["actions"][a]["outputs"][i]), int(before["actions"][a]["outputs"][i]) + TitleStage.LEFT_ID_OFFSET)
	# The take's own log is not changed by the merge.
	var first: Dictionary = made.left.result.steps[0][0]
	assert_true(int(first["id"]) < TitleStage.LEFT_ID_OFFSET, "the take keeps its own ids")


func test_merged_meetings_fall_in_the_step_where_the_beads_pass() -> void:
	for visit: int in 3:
		for made: TitleStage.Cycle in _cycles_of(visit, 6):
			var list: Array[Dictionary] = TitleStage.merged_meetings(made)
			assert_eq(list.size(), made.meetings.size())
			for i: int in list.size():
				var t: float = made.meetings[i]["t"]
				var step: int = list[i]["step"]
				assert_true(t >= float(step) * TitleStage.STEP_SECONDS - 0.0001 and t <= float(step + 1) * TitleStage.STEP_SECONDS + 0.0001,
					"meeting at %.3f s is in step %d" % [t, step])
				assert_eq(int(list[i]["b"]), int(made.meetings[i]["b"]) + TitleStage.LEFT_ID_OFFSET)
				assert_eq(int(list[i]["a"]), int(made.meetings[i]["a"]))


func test_beads_after_follows_the_merged_log() -> void:
	var made: TitleStage.Cycle = TitleStage.still_cycle()
	var log: TurnResult = TitleStage.merged(made)
	# After the spawns: the right take's beads on its Emitter's column, the
	# left's on the other Emitter's.
	var first: Array[Dictionary] = TitleStage.beads_after(log, 0)
	var on_zero: int = 0
	var on_nine: int = 0
	for bead: Dictionary in first:
		var pos: Vector2i = bead["pos"]
		if pos.x == TitleStage.emitter_column(TitleStage.LANE_NARROW, TitleStage.RIGHT):
			on_zero += 1
		elif pos.x == TitleStage.emitter_column(TitleStage.LANE_NARROW, TitleStage.LEFT):
			on_nine += 1
		assert_eq(pos.y, TitleStage.ROW)
		assert_eq(bead["at"], Vector2(pos) + Vector2(0.5, 0.5), "part 0: at is the cell centre")
		assert_true(bead.has("type") and bead.has("density") and bead.has("state") and bead.has("dir") and bead.has("id"))
	assert_eq(on_zero, TitleStage.STILL_RIGHT[1], "the right take's spawns rest on its Emitter")
	var left_spawns: int = TitleStage.STILL_LEFT[1] if TitleStage.step_of(made.left_start) == 0 else 0
	assert_eq(on_nine, left_spawns, "the left take's spawns rest on its Emitter once it has started")
	# After the last step nothing is left on the stage.
	assert_true(TitleStage.beads_after(log, log.steps.size() - 1).is_empty(), "every bead was collected or lost")
	# At every step at most MAX_BEADS, and an operate's outputs replace its removed.
	for k: int in log.steps.size():
		var beads: Array[Dictionary] = TitleStage.beads_after(log, k)
		assert_true(beads.size() <= TitleStage.MAX_BEADS, "step %d: %d beads" % [k, beads.size()])


func test_the_still_step_is_the_step_before_the_first_meeting() -> void:
	var made: TitleStage.Cycle = TitleStage.still_cycle()
	var meetings: Array[Dictionary] = TitleStage.merged_meetings(made)
	assert_false(meetings.is_empty(), "the still cycle has a meeting")
	var step: int = TitleStage.still_step(made)
	assert_eq(step, maxi(0, int(meetings[0]["step"]) - 1))
	var beads: Array[Dictionary] = TitleStage.beads_after(TitleStage.merged(made), step)
	assert_true(beads.size() >= 2 and beads.size() <= TitleStage.MAX_BEADS, "%d beads in the still picture" % beads.size())
	var right: bool = false
	var left: bool = false
	for bead: Dictionary in beads:
		if int(bead["id"]) >= TitleStage.LEFT_ID_OFFSET:
			left = true
		else:
			right = true
	assert_true(right and left, "both takes are in the still picture")
	# Where the picture stands: no bead in a pill's glass.
	for bead: Dictionary in TitleStage.beads_after(TitleStage.merged(made), step, TitleStage.still_part_of(TitleStage.LANE_NARROW)):
		var at: Vector2 = bead["at"]
		assert_eq(at.y, float(TitleStage.ROW) + 0.5)
		for column: int in TitleStage.PILL_COLUMNS:
			assert_true(absf(at.x - (float(column) + 0.5)) >= 0.45, "bead at %s is clear of the pill on column %d" % [str(at), column])


func test_the_still_picture_stands_where_the_pulses_cross_on_both_lanes() -> void:
	# The view lays the beads of one spot out as a line up to a cell long
	# (StackLine), so a spot half a cell from a pill puts beads on its glass
	# (seen on the narrow lane, 2026-12-29: four beads lay over the Prism's
	# sign). The picture stands where the lane's two fronts pass, a whole
	# cell or more from every pill, on both lanes.
	for lane: StringName in [TitleStage.LANE_NARROW, TitleStage.LANE_WIDE]:
		var made: TitleStage.Cycle = TitleStage.still_cycle(lane)
		var beads: Array[Dictionary] = TitleStage.beads_after(
			TitleStage.merged(made), TitleStage.still_step(made), TitleStage.still_part_of(lane))
		assert_true(beads.size() >= 2 and beads.size() <= TitleStage.MAX_BEADS, "%s lane: %d beads in the still picture" % [lane, beads.size()])
		for bead: Dictionary in beads:
			var at: Vector2 = bead["at"]
			assert_near(at.x, TitleStage.cross_x_of(lane), "%s lane: the bead at %s stands where the fronts pass" % [lane, str(at)], 0.001)
			for column: int in TitleStage.pill_columns_of(lane):
				assert_true(absf(at.x - (float(column) + 0.5)) >= 1.0,
					"%s lane: the bead at %s is a whole cell from the pill on column %d" % [lane, str(at), column])


# ----------------------------------------------------------------------------
# Purity
# ----------------------------------------------------------------------------

func test_the_model_is_pure() -> void:
	var code: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string("res://src/systems/title_stage.gd").split("\n"):
		if not line.strip_edges().begins_with("#"):
			code.append(line)
	var source: String = "\n".join(code)
	assert_true(source.begins_with("extends RefCounted"))
	for word: String in ["Time.", "randf(", "randi(", "randomize(", "GameEvents", "SaveManager", "PlayTelemetry",
			"ActionLog", "Haptics", "AudioManager", "get_tree", "Engine.", "res://src/ui/", "res://src/particles/"]:
		assert_false(source.contains(word), "title_stage.gd names no %s" % word)


func test_the_wide_lane_has_the_same_decks_and_cycles() -> void:
	var lane: StringName = TitleStage.LANE_WIDE
	for direction: int in [TitleStage.RIGHT, TitleStage.LEFT]:
		var deck: Array = TitleStage.DECK_RIGHT if direction == TitleStage.RIGHT else TitleStage.DECK_LEFT
		var expected: Array = []
		for count: int in [1, 2, 3]:
			for density: int in range(1, 10):
				var ok: bool = true
				for type: int in 4:
					var take: TitleStage.Take = TitleStage.play(direction, type, count, density, TitleStage.ORDER, lane)
					if not TitleStage.rules(take).is_empty():
						ok = false
					elif take.acted_columns != TitleStage.pill_columns_of(lane):
						ok = false
				if ok:
					expected.append([count, density])
		assert_eq(deck, expected, "wide lane: deck %d is all the valid starts" % direction)
	var still: TitleStage.Cycle = TitleStage.still_cycle(lane)
	assert_true(still.is_ok(), str(still.problems))
	assert_eq(still.right.lane, lane)
	var stage: TitleStage = TitleStage.new(TitleStage.SEED, 0, lane)
	for i: int in 6:
		while stage.cycle_index() == i:
			stage.step(0.25)
		assert_true(stage.cycle().is_ok(), "wide lane cycle %d: %s" % [i, str(stage.cycle().problems)])
		assert_eq(stage.cycle().right.lane, lane)
