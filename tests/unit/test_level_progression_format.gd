extends "res://tests/test_base.gd"
## src/levels/level_data.gd: the progression fields of spec 15.12,
## "allow_static" and "auto_pulse": {"plan_seconds": int}, with the exact
## message a level designer gets for each mistake.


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


## Spec 15.12: auto-pulse belongs to World 5 (and, at most, the end of
## World 4), starts generous and tightens gently. The shipped levels: none
## before level 20, every World 5 level timed, never longer than the level
## before it, no step down of more than 30 s, and the finale still allows
## two minutes per wave at the Standard setting.
func test_shipped_levels_auto_pulse_schedule() -> void:
	var previous: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		var seconds: int = level.auto_pulse_seconds
		if n < 20:
			assert_eq(seconds, 0, "level %d (before the end of World 4) has no auto-pulse" % n)
			continue
		if GameTypes.world_of(n) < 5:
			if seconds > 0:
				assert_true(seconds >= 180, "level %d: an end-of-World-4 auto-pulse must be generous" % n)
				previous = seconds
			continue
		assert_true(level.has_auto_pulse(), "level %d (World 5) has an auto-pulse" % n)
		assert_true(seconds >= 120, "level %d: at least 120 s per wave, got %d" % [n, seconds])
		if previous > 0:
			assert_true(seconds <= previous, "level %d: %d s is not longer than the level before (%d s)" % [n, seconds, previous])
			assert_true(previous - seconds <= 30, "level %d: tightens gently (%d -> %d s)" % [n, previous, seconds])
		previous = seconds


## Spec 15.29, section 9 and the owner's ruling of 2026-11-22: waiting
## Observers are retrofitted onto World 4-5 only, on levels 19 and 20 (16 is
## left out: its full Barrier row would give marks the player cannot avoid;
## the spec allows 16, 19, 20 and 21). At least two levels opt in.
func test_waiting_levels() -> void:
	const ALLOWED_BY_SPEC: Array[int] = [16, 19, 20, 21]
	const SHIPPED: Array[int] = [19, 20]
	var opted: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		if not level.has_waiting():
			continue
		opted.append(n)
		assert_true(ALLOWED_BY_SPEC.has(n), "level %d has a waiting Observer, but the spec allows only 16, 19, 20 and 21" % n)
		assert_true(SHIPPED.has(n), "level %d has a waiting Observer, but the owner's ruling ships them on 19 and 20 only" % n)
	assert_true(opted.size() >= 2, "at least two levels have a waiting Observer (found %s)" % str(opted))


## Spec 15.30: the levels that bring something new carry a one-line cue,
## and only they: 1-5 (World 1, one new limit per level: a Kin turns,
## turning it, two streams in one Kin, an Observer's own type, Barriers and
## the cap of 9), 6 (Tide), 7 (the gauge), 11 (Echo), 16 (Prism), 17 (notes),
## 14 (Resonance), 19 (waiting Observers), 21 (the auto-pulse timer). Level 19 keeps its
## waiting Observers and its six tutorial steps (step 5 is waiting_trail).
func test_cue_levels() -> void:
	const CUE_LEVELS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 11, 14, 16, 17, 19, 21]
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
	assert_eq(found, CUE_LEVELS)
	var waiting: LevelData = LevelData.load_from_file("res://src/levels/data/world_4/level_19.json")
	assert_true(waiting.has_waiting(), "level 19 keeps its waiting Observer")
	assert_eq(waiting.tutorial.steps.size(), 6, "level 19 keeps its six tutorial steps")


## Simpler start: a level's intro is one short sentence and its hint is
## short. Levels 1-5: intro <= 15 words, hint <= 20. Levels 6-25: intro one
## sentence of <= 12 words, hint <= 40.
func test_intro_one_sentence() -> void:
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % n)
		var intro_words: int = level.intro.split(" ", false).size()
		var hint_words: int = level.hint.split(" ", false).size()
		if n <= 5:
			assert_true(intro_words <= 15, "level %d intro has %d words, at most 15" % [n, intro_words])
			assert_true(hint_words <= 20, "level %d hint has %d words, at most 20" % [n, hint_words])
		else:
			assert_true(intro_words <= 12, "level %d intro has %d words, at most 12" % [n, intro_words])
			assert_false(level.intro.contains(". "), "level %d intro is one sentence: %s" % [n, level.intro])
			assert_true(hint_words <= 40, "level %d hint has %d words, at most 40" % [n, hint_words])
