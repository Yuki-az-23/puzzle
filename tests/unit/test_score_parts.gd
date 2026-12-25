extends "res://tests/test_base.gd"
## ScoreParts: the parts of a score level's result add up to the score shown
## above them (phone audit 2026-12-22, rule G5), over real attempts of every
## level that has a score.

const ScoreParts := preload("res://src/systems/score_parts.gd")


## The levels that have a score (from 11 on), loaded.
func _score_levels() -> Array[LevelData]:
	var levels: Array[LevelData] = []
	for n: int in shipped_levels():
		var level: LevelData = _level(n)
		if not level.stars_by_pieces:
			levels.append(level)
	return levels


func _level(n: int) -> LevelData:
	return LevelData.load_from_file(level_path(n))


## Plays `level` with its stored solution; from wave `idle_from` on (0-based)
## nothing is changed any more, so some attempts are not won.
func _played(level: LevelData, idle_from: int = 99) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		if session.turn_index < idle_from:
			session.apply_actions(level.solution_actions(session.turn_index))
		session.resolve_pulse()
	return session


func _sum(parts: Array[Dictionary]) -> int:
	var total: int = 0
	for part: Dictionary in parts:
		total += int(part["points"])
	return total


func _part(parts: Array[Dictionary], id: StringName) -> Dictionary:
	for part: Dictionary in parts:
		if part["id"] == id:
			return part
	return {}


func test_the_parts_add_up_to_the_score_on_every_level() -> void:
	var seen: int = 0
	for level: LevelData in _score_levels():
		for idle_from: int in [99, 1, 0]:
			var session: GameSession = _played(level, idle_from)
			var record: Dictionary = session.get_attempt_record()
			var sum: int = _sum(ScoreParts.of_record(record))
			assert_eq(maxi(0, sum), session.score, "level %d, idle from wave %d: the parts add up" % [level.number, idle_from + 1])
			seen += 1
	assert_true(seen > 150, "over real attempts of every score level (%d)" % seen)


func test_rows_end_with_the_score_and_leave_zeroes_out() -> void:
	for level: LevelData in _score_levels():
		var session: GameSession = _played(level)
		var rows: Array[PackedStringArray] = ScoreParts.rows(session.get_attempt_record())
		assert_true(rows.size() >= 2, "level %d has parts" % level.number)
		assert_eq(rows[rows.size() - 1], PackedStringArray(["Score", _grouped(session.score)]), "level %d: the last row is the score" % level.number)
		var sum: int = 0
		for i: int in rows.size() - 1:
			var value: int = rows[i][1].replace(",", "").to_int()
			assert_true(value != 0, "level %d: no row of nothing (%s)" % [level.number, rows[i][0]])
			sum += value
		assert_eq(sum, session.score, "level %d: what is written adds up" % level.number)


## Fault A15: "2 particles collected 30" stood beside a ring that said 3/3.
## The rows count what the rings add up to: the collected row and the Refined
## row together are everything delivered, each point of the first is worth 10
## and of the second 30.
func test_the_counts_are_what_the_rings_add_up_to() -> void:
	var refined_seen: int = 0
	for level: LevelData in _score_levels():
		for idle_from: int in [99, 1]:
			var session: GameSession = _played(level, idle_from)
			var label: String = "level %d, idle from wave %d" % [level.number, idle_from + 1]
			var parts: Array[Dictionary] = ScoreParts.of_record(session.get_attempt_record())
			var plain: Dictionary = _part(parts, ScoreParts.COLLECTED)
			var refined: Dictionary = _part(parts, ScoreParts.REFINED)
			assert_eq(int(plain.get("points", 0)), int(plain.get("count", 0)) * 10, "%s: 10 for each" % label)
			assert_eq(int(refined.get("points", 0)), int(refined.get("count", 0)) * 30, "%s: 30 for each Refined" % label)
			var rings: int = 0
			for zone: Dictionary in session.zone_progress():
				rings += int(zone["delivered"])
			assert_eq(int(plain.get("count", 0)) + int(refined.get("count", 0)), rings, "%s: as many as the rings hold" % label)
			if not refined.is_empty():
				refined_seen += 1
				assert_true(str(refined["text"]).begins_with("%s Refined" % _grouped(int(refined["count"]))), str(refined["text"]))
			if not plain.is_empty():
				assert_eq(str(plain["text"]), "%s collected" % _grouped(int(plain["count"])))
	assert_true(refined_seen > 0, "a solution delivers Refined ones")


func _grouped(value: int) -> String:
	var digits: String = str(value)
	return digits if digits.length() <= 3 else digits.left(digits.length() - 3) + "," + digits.right(3)


func test_words_of_the_parts() -> void:
	# Level 14 as stored: 3 of 3 in two perfect waves, one Kin left in stock.
	var session: GameSession = _played(_level(14))
	var parts: Array[Dictionary] = ScoreParts.of_record(session.get_attempt_record())
	assert_eq(str(_part(parts, ScoreParts.COLLECTED).get("text", "")), "3 collected", "its ring says 3/3 (fault A15)")
	assert_eq(int(_part(parts, ScoreParts.COLLECTED).get("points", 0)), 30)
	assert_eq(str(_part(parts, ScoreParts.PERFECT).get("text", "")), "2 perfect waves")
	assert_eq(int(_part(parts, ScoreParts.PERFECT).get("points", 0)), 200)
	assert_eq(str(_part(parts, ScoreParts.LEFT_OVER).get("text", "")), "1 unused piece")
	assert_eq(int(_part(parts, ScoreParts.LEFT_OVER).get("points", 0)), 50)
	assert_true(_part(parts, ScoreParts.COMBOS).is_empty(), "no combo, no row")


## A combo's part is what it brought: its bonus and what it multiplied; its
## name stands in the row.
func test_a_combo_gets_what_it_brought() -> void:
	var session: GameSession = _played(_level(38))
	var record: Dictionary = session.get_attempt_record()
	var parts: Array[Dictionary] = ScoreParts.of_record(record)
	var combo: Dictionary = _part(parts, ScoreParts.COMBOS)
	var expected: int = 0
	for turn: Dictionary in record["turns"]:
		expected += int(turn["combo_bonus"]) + int(turn["collected_points"]) * (int(turn["multiplier"]) - 1)
	assert_true(expected > 0, "level 38's solution triggers its combo")
	assert_eq(int(combo.get("points", 0)), expected)
	assert_true(str(combo.get("text", "")).contains("Perfect Loop"), str(combo.get("text", "")))


## Waiting Observers cost points (spec 15.29); their row says so with a minus,
## and a try that ends at nothing shows no sum at all.
func test_waiting_costs_and_a_zero_score() -> void:
	var record: Dictionary = {"score": 20, "turns": [
		{"collected": 2, "zone_delivered": [4, 3], "collected_points": 70, "multiplier": 1, "combo_bonus": 0, "perfect_bonus": 0, "efficiency_bonus": 0,
			"near_miss_bonus": 0, "care_points": -50, "combos": []}]}
	var parts: Array[Dictionary] = ScoreParts.of_record(record)
	assert_eq(int(_part(parts, ScoreParts.WAITED).get("points", 0)), -50)
	assert_eq(ScoreParts.rows(record), [
		PackedStringArray(["7 collected", "70"]),
		PackedStringArray(["Observers that waited", "-50"]),
		PackedStringArray(["Score", "20"])] as Array[PackedStringArray])
	record["score"] = 0
	(record["turns"][0] as Dictionary)["collected_points"] = 10
	(record["turns"][0] as Dictionary)["zone_delivered"] = [1, 0]
	assert_eq(ScoreParts.rows(record), [] as Array[PackedStringArray], "a score of 0 has no sum to show")
	assert_eq(ScoreParts.rows({}), [] as Array[PackedStringArray], "nothing without a record")
