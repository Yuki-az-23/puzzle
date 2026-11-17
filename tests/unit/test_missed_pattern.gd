extends "res://tests/test_base.gd"
## MissedPattern (spec 15.17): the "Pattern you missed" block of the result
## screen. An attempt that does nothing misses a pattern on every level; a
## 3-star play misses none; the texts name operators, combos and waves but
## never a cell or a direction; AttemptAnalysis carries the result.
##
## Levels come from the shipped data at run time, so no test depends on one
## level's numbers.

const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")


func _levels() -> Array[LevelData]:
	var found: Array[LevelData] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if level.is_valid() and level.has_solution:
			found.append(level)
	return found


## Pulses with an empty board until the level ends.
func _idle(level: LevelData) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## Plays the stored solution to the end.
func _solved(level: LevelData) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		session.apply_actions(level.solution_actions(session.turn_index))
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## No cell ("row 3", "column 5", "[2, 4]") and no direction in `text`.
func _assert_no_spoiler(text: String, context: String) -> void:
	var lower: String = text.to_lower()
	for word: String in ["row ", "column ", "facing", " left", " right", " up.", " down", "(", "["]:
		assert_false(lower.contains(word), "%s: no '%s' in '%s'" % [context, word.strip_edges(), text])


func test_doing_nothing_misses_a_pattern_on_every_level() -> void:
	var levels: Array[LevelData] = _levels()
	assert_true(levels.size() > 0, "shipped levels with solutions exist")
	for level: LevelData in levels:
		var session: GameSession = _idle(level)
		var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
		var context: String = "level %d" % level.number
		assert_false(pattern.is_empty(), "%s: a pattern" % context)
		if pattern.is_empty():
			continue
		assert_true(pattern["kind"] == MissedPattern.KIND_COMBO or pattern["kind"] == MissedPattern.KIND_SEQUENCE, context)
		assert_false(str(pattern["name"]).is_empty(), "%s: a name" % context)
		var sequence: Array = pattern["sequence"]
		assert_true(sequence.size() > 0, "%s: operators in order" % context)
		for op_type: Variant in sequence:
			assert_true(int(op_type) >= 0 and int(op_type) < GameTypes.OP_TYPE_COUNT, "%s: real operator types" % context)
		assert_true(pattern["never"], "%s: an idle attempt never completed it" % context)
		assert_true(int(pattern["points"]) > 0, "%s: it would have added points" % context)
		assert_true(str(pattern["points_text"]).begins_with("about "), "%s: '%s'" % [context, pattern["points_text"]])
		assert_false(str(pattern["change"]).is_empty(), "%s: the kind of change" % context)
		assert_true(str(pattern["text"]).begins_with("Pattern you missed: "), "%s: spoken text" % context)
		var turns: Array = pattern["turns"]
		assert_true(turns.size() > 0 and int(turns[0]) >= 1, "%s: 1-based turns" % context)
		_assert_no_spoiler(str(pattern["change"]), context)
		_assert_no_spoiler(str(pattern["text"]), context)


func test_a_three_star_play_misses_nothing() -> void:
	for level: LevelData in _levels():
		var session: GameSession = _solved(level)
		assert_eq(session.stars, 3, "level %d: the solution reaches 3 stars" % level.number)
		assert_eq(MissedPattern.find(level, session.get_attempt_record()), {}, "level %d: no pattern on 3 stars" % level.number)


func test_find_is_deterministic() -> void:
	var level: LevelData = _levels()[0]
	var record: Dictionary = _idle(level).get_attempt_record()
	assert_eq(str(MissedPattern.find(level, record)), str(MissedPattern.find(level, record)))


func test_no_pattern_without_a_reference() -> void:
	var level: LevelData = make_level()
	assert_false(level.has_solution)
	assert_eq(MissedPattern.find(level, {"won": false, "stars": 0, "turns": []}), {})
	assert_eq(MissedPattern.find(null, {}), {})
	assert_false(MissedPattern.reference_patterns(level)["ok"])


func test_reference_patterns_come_from_the_solution() -> void:
	for level: LevelData in _levels():
		var reference: Dictionary = MissedPattern.reference_patterns(level)
		assert_true(reference["ok"], "level %d: the solution plays" % level.number)
		var patterns: Array = reference["patterns"]
		assert_true(patterns.size() > 0, "level %d: the solution completes some pattern" % level.number)
		var seen_sequence: bool = false
		for pattern_value: Variant in patterns:
			var pattern: Dictionary = pattern_value
			if pattern["kind"] == MissedPattern.KIND_SEQUENCE:
				seen_sequence = true
			elif seen_sequence:
				fail("level %d: combos are listed before plain sequences" % level.number)


func test_attempt_analysis_carries_the_pattern() -> void:
	var level: LevelData = _levels()[0]
	var idle: Dictionary = AttemptAnalysis.analyse_session(_idle(level))
	assert_true(idle.has("pattern"), "the analysis has a pattern key")
	var pattern: Dictionary = idle["pattern"]
	assert_false(pattern.is_empty(), "an idle attempt misses a pattern")
	var best: Dictionary = AttemptAnalysis.analyse_session(_solved(level))
	assert_eq(best["pattern"], {}, "none on 3 stars")
	assert_eq(AttemptAnalysis.empty_result()["pattern"], {}, "the empty result has one too")


# ----------------------------------------------------------------------------
# Texts
# ----------------------------------------------------------------------------

func test_change_text_kinds() -> void:
	var adder: int = GameTypes.OpType.ADDER
	var multiplier: int = GameTypes.OpType.MULTIPLIER
	var subtractor: int = GameTypes.OpType.SUBTRACTOR
	var base: Dictionary = {"sequence": [multiplier, subtractor], "wave": 0, "never": true, "short": true, "turns": [2], "reference_count": 2, "attempt_count": 0}
	assert_true(MissedPattern.change_text(base, [[subtractor, multiplier]]).begins_with("Same operators, new order"), "the same operators, swapped")
	assert_true(MissedPattern.change_text(base, [[multiplier]]).begins_with("After the Multiplier, send"), "half done")
	assert_true(MissedPattern.change_text(base, [[adder]]).contains("through two operators, not one"), "one operator short")
	assert_true(MissedPattern.change_text(base, []).contains("through two operators before it is collected"), "nothing collected")
	var fewer: Dictionary = base.duplicate(true)
	fewer["never"] = false
	fewer["attempt_count"] = 1
	assert_true(MissedPattern.change_text(fewer, []).begins_with("Do it more often"), "completed fewer times")
	var late: Dictionary = base.duplicate(true)
	late["never"] = false
	late["short"] = false
	late["turns"] = [3]
	assert_true(MissedPattern.change_text(late, []).begins_with("Keep it going on turn 3"), "same total, missing on one turn")
	for text: String in [MissedPattern.change_text(base, [[subtractor, multiplier]]), MissedPattern.change_text(base, [[multiplier]])]:
		_assert_no_spoiler(text, "change text")
		assert_true(text.contains(MissedPattern.wave_text(0)), "names the wave by colour and shape: " + text)


func test_names_and_words() -> void:
	var adder: int = GameTypes.OpType.ADDER
	var multiplier: int = GameTypes.OpType.MULTIPLIER
	assert_eq(MissedPattern.sequence_name([adder]), "Through an Adder")
	assert_eq(MissedPattern.sequence_name([adder, multiplier]), "Adder then Multiplier")
	assert_eq(MissedPattern.sequence_words([adder, multiplier]), "an Adder and then a Multiplier")
	assert_eq(MissedPattern.turns_text([3]), "turn 3")
	assert_eq(MissedPattern.turns_text([1, 2, 4]), "turns 1, 2 and 4")
	assert_eq(MissedPattern.wave_text(-1), "the wave")
	var wave: String = MissedPattern.wave_text(1)
	assert_true(wave.contains(GameTypes.particle_type_name(1)) and wave.contains(GameTypes.PARTICLE_SHAPE_NAMES[1]), "colour and shape: " + wave)
	assert_eq(MissedPattern.spoken({}), "")
