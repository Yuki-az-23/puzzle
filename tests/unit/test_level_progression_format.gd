extends "res://tests/test_base.gd"
## src/levels/level_data.gd: the progression fields of spec 15.12,
## "allow_static" and "auto_pulse": {"plan_seconds": int}, with the exact
## message a level designer gets for each mistake.

## The first-run levels of spec 15.38 (the old 1-10) and the practice
## levels among them (spec 15.40, 55-level numbering): 1-35, Hum and Surge.
const NEW_LEVELS_LAST: int = 35
## The ten boards rebuilt by spec 15.38 (the old levels 1-10), renumbered
## by spec 15.40 and its 2026-12-12 amendment.
const REBUILT_LEVELS: Array[int] = [1, 5, 10, 15, 20, 23, 26, 29, 32, 35]
## Levels with a cue: the 14 teaching levels (spec 15.40; the old 1-9, 11,
## 14, 16, 17, 19; 21 left in Task 28: every level has a countdown now).
## A practice level has no cue.
const CUE_LEVELS: Array[int] = [1, 5, 10, 15, 20, 23, 26, 29, 32, 36, 39, 42, 45, 48]
## The last level with "entropy": null (Hum and Clean Cut 23-25, spec 15.40).
const LAST_WITHOUT_ENTROPY: int = 25


func _level_path(n: int) -> String:
	return "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]


## The level file as plain data (for keys LevelData does not keep, like _design).
func _raw(n: int) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_level_path(n)))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _load(overrides: Dictionary) -> LevelData:
	return LevelData.from_dict(level_dict(overrides))


func _errors(overrides: Dictionary) -> PackedStringArray:
	return _load(overrides).errors


func test_defaults_without_the_fields() -> void:
	var level: LevelData = _load({})
	assert_true(level.is_valid())
	assert_false(level.allow_static)
	assert_false(level.has_auto_pulse())
	assert_eq(level.auto_pulse_seconds, 0)
	assert_eq(level.warnings, PackedStringArray())


func test_auto_pulse_null_is_off() -> void:
	var level: LevelData = _load({"auto_pulse": null})
	assert_true(level.is_valid())
	assert_false(level.has_auto_pulse())
	assert_eq(level.auto_pulse_seconds, 0)
	assert_eq(level.warnings, PackedStringArray(), "a known key gives no warning")


func test_auto_pulse_plan_seconds() -> void:
	var level: LevelData = _load({"auto_pulse": {"plan_seconds": 40, "_why": "comments are ignored"}})
	assert_true(level.is_valid())
	assert_true(level.has_auto_pulse())
	assert_eq(level.auto_pulse_seconds, 40)
	assert_eq(level.warnings, PackedStringArray())
	assert_eq(_load({"auto_pulse": {"plan_seconds": 40.0}}).auto_pulse_seconds, 40, "JSON 40.0 is a whole number")


func test_auto_pulse_range_edges() -> void:
	assert_eq(LevelData.AUTO_PULSE_MIN_SECONDS, 10)
	assert_eq(LevelData.AUTO_PULSE_MAX_SECONDS, 300)
	assert_eq(_load({"auto_pulse": {"plan_seconds": 10}}).auto_pulse_seconds, 10)
	assert_eq(_load({"auto_pulse": {"plan_seconds": 300}}).auto_pulse_seconds, 300)
	assert_eq(_errors({"auto_pulse": {"plan_seconds": 9}}), PackedStringArray([
		"auto_pulse.plan_seconds: 9 is outside 10-300",
	]))
	assert_eq(_errors({"auto_pulse": {"plan_seconds": 301}}), PackedStringArray([
		"auto_pulse.plan_seconds: 301 is outside 10-300",
	]))
	assert_eq(_errors({"auto_pulse": {"plan_seconds": 0}}), PackedStringArray([
		"auto_pulse.plan_seconds: 0 is outside 10-300",
	]))
	assert_eq(_errors({"auto_pulse": {"plan_seconds": -20}}), PackedStringArray([
		"auto_pulse.plan_seconds: -20 is outside 10-300",
	]))


func test_auto_pulse_wrong_shapes() -> void:
	assert_eq(_errors({"auto_pulse": 40}), PackedStringArray([
		"auto_pulse: must be null or an object like {\"plan_seconds\": 40}",
	]))
	assert_eq(_errors({"auto_pulse": true}), PackedStringArray([
		"auto_pulse: must be null or an object like {\"plan_seconds\": 40}",
	]))
	assert_eq(_errors({"auto_pulse": {}}), PackedStringArray([
		"auto_pulse.plan_seconds: required integer 10-300",
	]))
	assert_eq(_errors({"auto_pulse": {"plan_seconds": "fast"}}), PackedStringArray([
		"auto_pulse.plan_seconds: must be a whole number of seconds 10-300, got fast",
	]))
	assert_eq(_errors({"auto_pulse": {"plan_seconds": 12.5}}), PackedStringArray([
		"auto_pulse.plan_seconds: must be a whole number of seconds 10-300, got 12.5",
	]))
	assert_eq(_errors({"auto_pulse": {"plan_seconds": true}}), PackedStringArray([
		"auto_pulse.plan_seconds: must be a whole number of seconds 10-300, got true",
	]))
	var invalid: LevelData = _load({"auto_pulse": {"plan_seconds": 5}})
	assert_false(invalid.has_auto_pulse(), "an invalid value never turns auto-pulse on")


func test_auto_pulse_unknown_key_is_a_warning() -> void:
	var level: LevelData = _load({"auto_pulse": {"plan_seconds": 30, "seconds": 30}})
	assert_true(level.is_valid())
	assert_eq(level.warnings, PackedStringArray(["auto_pulse: unknown key 'seconds'"]))
	assert_eq(level.auto_pulse_seconds, 30)


func test_allow_static() -> void:
	var level: LevelData = _load({"allow_static": true})
	assert_true(level.is_valid())
	assert_true(level.allow_static)
	assert_eq(level.warnings, PackedStringArray(), "a known key gives no warning")
	assert_false(_load({"allow_static": false}).allow_static)
	assert_eq(_errors({"allow_static": "yes"}), PackedStringArray(["allow_static: must be true or false"]))
	assert_eq(_errors({"allow_static": 1}), PackedStringArray(["allow_static: must be true or false"]))


func test_guide() -> void:
	var level: LevelData = _load({"guide": true})
	assert_true(level.is_valid())
	assert_true(level.guide)
	assert_eq(level.warnings, PackedStringArray(), "a known key gives no warning")
	assert_false(_load({}).guide, "false without the key")
	var bad: LevelData = _load({"guide": "yes"})
	assert_false(bad.guide)
	assert_eq(bad.warnings.size(), 1, str(bad.warnings))


## Spec 15.36: only level 1 is guided, so the guide hold of its first
## countdown (WavePacer.HOLD_GUIDE) cannot spread to another level.
func test_only_level_one_is_guided() -> void:
	var guided: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if not FileAccess.file_exists(_level_path(n)):
			continue
		var level: LevelData = LevelData.load_from_file(_level_path(n))
		if level.guide:
			guided.append(n)
	assert_eq(guided, [1] as Array[int], "only level 1 sets \"guide\": true (%s)" % [guided])


## Spec 15.36 (Part D of the first-run design, owner's table), by world
## since spec 15.40: every level has a wave countdown. 60 s per wave in Hum
## (1-22), 55 in Surge (23-35), 50 in Feedback (36-41), 45 in Undertow
## (42-50) at the Standard setting; level 1 is 60; within Worlds 1-4 a level
## is never longer than the level before it. Stillness (51-55) is 90, 85,
## 80, 70, 60 s: it grows once, at level 51, then tightens.
func test_shipped_levels_auto_pulse_schedule() -> void:
	const BY_WORLD: Array[int] = [60, 55, 50, 45]
	const WORLD_5: Array[int] = [90, 85, 80, 70, 60]
	var previous: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		assert_true(level.has_auto_pulse(), "level %d has a wave countdown" % n)
		var seconds: int = level.auto_pulse_seconds
		var world: int = GameTypes.world_of(n)
		var first_5: int = GameTypes.first_of_world(5)
		if world == 5:
			assert_eq(seconds, WORLD_5[n - first_5], "level %d (World 5)" % n)
			if n == first_5:
				assert_true(seconds > previous, "level %d (%d s) is longer than level %d (%d s), the one place the schedule grows" % [n, seconds, n - 1, previous])
			elif n > first_5:
				assert_true(seconds <= previous, "level %d: %d s is not longer than the level before (%d s)" % [n, seconds, previous])
			previous = seconds
			continue
		assert_eq(seconds, BY_WORLD[world - 1], "level %d (World %d)" % [n, world])
		if previous > 0 and GameTypes.world_of(n - 1) == world:
			assert_true(seconds <= previous, "level %d: %d s is not longer than the level before (%d s)" % [n, seconds, previous])
		previous = seconds
	assert_eq(LevelData.load_from_file("res://src/levels/data/world_1/level_01.json").auto_pulse_seconds, 60, "level 1 is 60 s")


## Spec 15.29, section 9 and the owner's ruling of 2026-11-22: waiting
## Observers are retrofitted onto World 4-5 only, on levels 48 and 49 (the
## old 19 and 20; 42, the old 16, is left out: its full Barrier row would
## give marks the player cannot avoid; the spec allows the old 16, 19, 20 and
## 21, now 42, 48, 49 and 51, 55-level numbering). Spec 15.40 adds 50, the
## practice of 48. Both 48 and 49 opt in.
func test_waiting_levels() -> void:
	const ALLOWED_BY_SPEC: Array[int] = [42, 48, 49, 50, 51]
	const SHIPPED: Array[int] = [48, 49, 50]
	var opted: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		if not level.has_waiting():
			continue
		opted.append(n)
		assert_true(ALLOWED_BY_SPEC.has(n), "level %d has a waiting Observer, but the spec allows only 42, 48, 49, 50 and 51" % n)
		assert_true(SHIPPED.has(n), "level %d has a waiting Observer, but the owner's ruling ships them on 48, 49 and 50 only" % n)
	assert_true(opted.has(48) and opted.has(49), "levels 48 and 49 have a waiting Observer (found %s)" % str(opted))


## Spec 15.30, numbered by spec 15.40 (55 levels): the levels that bring
## something new carry a one-line cue, and only they (a practice level has
## none): 1, 5, 10, 15, 20 (Hum, one new limit per level: a Kin turns,
## turning it, two streams in one Kin, an Observer's own type, Barriers and
## the cap of 9), 23 (Tide), 26 (the gauge's chaos end), 29 (the Perfect
## Loop), 32 (the gauge's order end), 36 (Echo), 39 (Resonance), 42 (Prism),
## 45 (notes), 48 (waiting Observers). Level 51 has none since every level
## got a countdown (spec 15.36). Level 48 keeps its waiting Observers and its
## six tutorial steps (step 5 is waiting_trail).
func test_cue_levels() -> void:
	var expected: Array[int] = CUE_LEVELS
	var found: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		if not level.has_cue():
			continue
		found.append(n)
		assert_eq(level.warnings, PackedStringArray(), "level %d: no warning" % n)
		assert_true(level.cue.begins_with("New: "), "level %d: the cue starts with 'New: ' (%s)" % [n, level.cue])
		assert_true(level.cue.length() <= LevelData.CUE_MAX_CHARS, "level %d: the cue is at most %d characters" % [n, LevelData.CUE_MAX_CHARS])
		assert_true(level.cue.length() <= 40, "level %d: the cue is at most 40 characters" % n)
		assert_false(level.cue.contains("{key:"), "level %d: the cue names no key" % n)
	assert_eq(found, expected)
	var waiting: LevelData = LevelData.load_from_file("res://src/levels/data/world_4/level_48.json")
	assert_true(waiting.has_waiting(), "level 48 keeps its waiting Observer")
	assert_eq(waiting.tutorial.steps.size(), 6, "level 48 keeps its six tutorial steps")


## Simpler start: a level's intro is one short sentence and its hint is
## short. Hum (1-22): intro <= 15 words, hint <= 20. Levels 23-55: intro
## one sentence of <= 12 words, hint <= 40.
func test_intro_one_sentence() -> void:
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		var intro_words: int = level.intro.split(" ", false).size()
		var hint_words: int = level.hint.split(" ", false).size()
		if GameTypes.world_of(n) == 1:
			assert_true(intro_words <= 15, "level %d intro has %d words, at most 15" % [n, intro_words])
			assert_true(hint_words <= 20, "level %d hint has %d words, at most 20" % [n, hint_words])
		else:
			assert_true(intro_words <= 12, "level %d intro has %d words, at most 12" % [n, intro_words])
			assert_false(level.intro.contains(". "), "level %d intro is one sentence: %s" % [n, level.intro])
			assert_true(hint_words <= 40, "level %d hint has %d words, at most 40" % [n, hint_words])


## Spec 15.38: level 1's Emitters emit in exactly one wave.
func test_level_one_has_one_wave() -> void:
	var level: LevelData = LevelData.load_from_file(_level_path(1))
	assert_true(level.is_valid(), "level 1 loads")
	assert_true(level.sources.size() >= 1, "level 1 has an Emitter")
	for source: LevelData.SourceDef in level.sources:
		assert_eq(source.wave.size(), 1, "level 1: an Emitter emits in one wave")


## Each of levels 1-35 (the first-run levels and their practice levels)
## says in `_design.shape` what its board is about, and no two say the same.
func test_shapes_differ_on_one_to_thirty_five() -> void:
	var seen: Dictionary = {}
	for n: int in range(1, NEW_LEVELS_LAST + 1):
		var design: Variant = _raw(n).get("_design")
		assert_true(typeof(design) == TYPE_DICTIONARY, "level %d: _design is an object" % n)
		if typeof(design) != TYPE_DICTIONARY:
			continue
		var shape: Variant = (design as Dictionary).get("shape")
		assert_true(typeof(shape) == TYPE_STRING and not (shape as String).is_empty(), "level %d: _design.shape is a string" % n)
		if typeof(shape) != TYPE_STRING:
			continue
		assert_false(seen.has(shape), "level %d: its shape equals level %s" % [n, str(seen.get(shape))])
		seen[shape] = n


## Levels 1-35: the rebuilt boards (REBUILT_LEVELS) are grids from 3x3 to
## 6x6 (level 1 3x3, level 35 6x6); no entropy on 1-25, allow_static on level
## 1 only (every later wave asks for a move).
func test_boards_one_to_thirty_five() -> void:
	for n: int in range(1, NEW_LEVELS_LAST + 1):
		var level: LevelData = LevelData.load_from_file(_level_path(n))
		assert_true(level.is_valid(), "level %d loads" % n)
		assert_true(level.grid_size.x >= 3 and level.grid_size.y >= 3, "level %d: grid at least 3x3 (%s)" % [n, str(level.grid_size)])
		if REBUILT_LEVELS.has(n):
			assert_true(level.grid_size.x <= 6 and level.grid_size.y <= 6, "level %d: grid at most 6x6 (%s)" % [n, str(level.grid_size)])
		if n <= LAST_WITHOUT_ENTROPY:
			assert_true(_raw(n).has("entropy") and _raw(n)["entropy"] == null, "level %d: entropy is null" % n)
			assert_false(level.entropy_enabled, "level %d has no entropy" % n)
		assert_eq(level.allow_static, n == 1, "level %d: allow_static only on level 1 (spec 15.12, 2026-12-02)" % n)
	assert_eq(LevelData.load_from_file(_level_path(1)).grid_size, Vector2i(3, 3), "level 1 is 3x3")
	assert_eq(LevelData.load_from_file(_level_path(35)).grid_size, Vector2i(6, 6), "level 35 is 6x6")
	for n: int in range(LAST_WITHOUT_ENTROPY + 1, GameTypes.LEVEL_COUNT + 1):
		if FileAccess.file_exists(_level_path(n)):
			assert_true(LevelData.load_from_file(_level_path(n)).entropy_enabled, "level %d has the gauge (it starts at 26)" % n)


## World 1 (Hum, 1-22): intro at most 15 words, hint at most 20 (also held
## for every level by test_intro_one_sentence; here it is the World 1 rule on
## its own).
func test_word_limits_world_one() -> void:
	for n: int in GameTypes.levels_of_world(1):
		var level: LevelData = LevelData.load_from_file(_level_path(n))
		assert_true(level.is_valid(), "level %d loads" % n)
		assert_true(level.intro.split(" ", false).size() <= 15, "level %d: intro at most 15 words" % n)
		assert_true(level.hint.split(" ", false).size() <= 20, "level %d: hint at most 20 words" % n)


## Only level 29's combo goal (the old 8) changed in the first-run design;
## 46, 53 and 55 (the old 18, 23 and 25) keep their lists.
func test_combo_goals_kept() -> void:
	assert_eq(LevelData.load_from_file(_level_path(29)).required_combos, [&"perfect_loop"] as Array[StringName])
	assert_eq(LevelData.load_from_file(_level_path(46)).required_combos, [&"fragment_gather_resolve"] as Array[StringName])
	assert_eq(LevelData.load_from_file(_level_path(53)).required_combos, [&"perfect_loop", &"quantum_collapse", &"fragment_gather_resolve"] as Array[StringName])
	assert_eq(LevelData.load_from_file(_level_path(55)).required_combos, [&"full_spectrum"] as Array[StringName])
