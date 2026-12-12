extends "res://tests/test_base.gd"
## HudReveal: the HUD controls each level shows (simpler start, Task 7).

const HudReveal := preload("res://src/systems/hud_reveal.gd")

const LAST_LEVEL: int = GameTypes.LEVEL_COUNT


func _level(n: int) -> LevelData:
	var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
	var level: LevelData = LevelData.load_from_file(path)
	assert_true(level.is_valid(), "level %d loads" % n)
	return level


func test_level_one_exact() -> void:
	var level: LevelData = _level(1)
	var expected: Array[StringName] = HudReveal.ALWAYS.duplicate()
	expected.append(&"AdderButton")
	expected.append(&"PulseTimer") # every level has a countdown (spec 15.36, Task 28)
	var shown: Array[StringName] = HudReveal.shown_controls(level)
	expected.sort()
	shown.sort()
	assert_eq(shown, expected)
	for id: StringName in HudReveal.CONTROL_IDS:
		assert_eq(HudReveal.shown(id, level), expected.has(id), "%s on level 1" % id)


func test_number_rows_are_monotone() -> void:
	for n: int in range(1, LAST_LEVEL):
		var here: LevelData = _level(n)
		var next: LevelData = _level(n + 1)
		for id: StringName in HudReveal.BY_LEVEL:
			if HudReveal.shown(id, here):
				assert_true(HudReveal.shown(id, next), "%s shown on %d stays on %d" % [id, n, n + 1])


func test_new_on_gives_the_table() -> void:
	assert_eq(HudReveal.new_on(1), [] as Array[StringName], "level 1 adds nothing to the always row")
	# Spec 15.40 (55-level numbering): Turn is level 5, Together 10, At Most
	# Nine 20; the practice levels between them add nothing.
	assert_eq(HudReveal.new_on(2), [] as Array[StringName], "practice of First Pulse: no Rotate yet")
	assert_eq(HudReveal.new_on(3), [] as Array[StringName])
	assert_eq(HudReveal.new_on(4), [] as Array[StringName], "the last practice of First Pulse: no Rotate yet")
	assert_eq(HudReveal.new_on(5), [&"RotateButton", &"ParChip"] as Array[StringName])
	assert_eq(HudReveal.new_on(10), [&"ScoreDisplay"] as Array[StringName])
	assert_eq(HudReveal.new_on(15), [] as Array[StringName], "the wave chips are gone (spec 15.34): level 15 adds nothing")
	assert_false(HudReveal.CONTROL_IDS.has(&"WavePreview"), "WavePreview is not a control any more")
	assert_eq(HudReveal.POINT_TARGET_IDS[&"wave"], &"WaveIndicator", "the wave point is the readout")
	assert_eq(HudReveal.new_on(20), [&"RemoveButton", &"RewindControl"] as Array[StringName])
	for n: int in [4, 6, 7, 8, 9, 11, 12, 13, 14, 16, 17, 18, 19, 21, 23]:
		assert_eq(HudReveal.new_on(n), [] as Array[StringName], "level %d adds nothing" % n)


func test_every_tutorial_point_is_shown() -> void:
	var pointed: int = 0
	for n: int in range(1, LAST_LEVEL + 1):
		var level: LevelData = _level(n)
		var shown: Array[StringName] = HudReveal.shown_controls(level)
		for step: Variant in level.tutorial.steps:
			var point: StringName = step.point
			if point == &"":
				continue
			pointed += 1
			assert_true(HudReveal.POINT_TARGET_IDS.has(point), "level %d: point '%s' has an id" % [n, point])
			var id: StringName = HudReveal.POINT_TARGET_IDS.get(point, &"")
			assert_true(HudReveal.shown(id, level), "level %d points at %s (%s), which it shows" % [n, point, id])
			if HudReveal.CONTROL_IDS.has(id):
				assert_true(shown.has(id), "level %d: %s in shown_controls" % [n, id])
	assert_true(pointed > 0, "some tutorial points at the HUD")


func test_show_all() -> void:
	var level: LevelData = _level(1)
	for id: StringName in [&"RemoveButton", &"RotateButton", &"ScoreDisplay", &"RewindControl"]:
		assert_false(HudReveal.shown(id, level), "%s hidden on level 1" % id)
		assert_true(HudReveal.shown(id, level, true), "%s shown with show_all" % id)
		assert_true(HudReveal.shown_controls(level, true).has(id), "%s in the list with show_all" % id)
	var untimed: LevelData = _level(1)
	untimed.auto_pulse_seconds = 0
	assert_false(HudReveal.shown(&"PulseTimer", untimed, true), "the timer stays data-driven")
	assert_false(HudReveal.shown(&"SubtractorButton", level, true), "the tiles stay data-driven")


## Every shipped level has a countdown (spec 15.36, Tasks 28-29): shown on
## every level unless the player's timer setting is Off (`timer_off`), which
## hides it on every level, also with "Show all controls". A level with no
## auto_pulse data has no countdown to show.
func test_timer_on_every_level_unless_off() -> void:
	for n: int in range(1, LAST_LEVEL + 1):
		var level: LevelData = _level(n)
		assert_true(HudReveal.shown(&"PulseTimer", level), "level %d" % n)
		assert_true(HudReveal.shown(&"PulseTimer", level, false, false), "level %d with the timer on" % n)
		assert_false(HudReveal.shown(&"PulseTimer", level, false, true), "level %d with the timer Off" % n)
		assert_false(HudReveal.shown(&"PulseTimer", level, true, true), "level %d: show_all does not show an Off timer" % n)
		assert_true(HudReveal.shown_controls(level).has(&"PulseTimer"), "level %d in the list" % n)
		assert_false(HudReveal.shown_controls(level, false, true).has(&"PulseTimer"), "level %d not in the list when Off" % n)
		assert_false(HudReveal.shown_controls(level, true, true).has(&"PulseTimer"), "level %d not in the show_all list when Off" % n)
		level.auto_pulse_seconds = 0
		assert_false(HudReveal.shown(&"PulseTimer", level), "level %d with no auto_pulse" % n)


## timer_off changes only the countdown.
func test_timer_off_touches_only_the_countdown() -> void:
	for n: int in [1, 20, 38, 55]:
		var level: LevelData = _level(n)
		var on: Array[StringName] = HudReveal.shown_controls(level)
		var off: Array[StringName] = HudReveal.shown_controls(level, false, true)
		on.erase(&"PulseTimer")
		assert_eq(off, on, "level %d: Off hides the countdown only" % n)


func test_data_rows_follow_the_level() -> void:
	for n: int in range(1, LAST_LEVEL + 1):
		var level: LevelData = _level(n)
		assert_eq(HudReveal.shown(&"EntropyGauge", level), level.entropy_enabled, "gauge on %d" % n)
		assert_eq(HudReveal.shown(&"ComboGoals", level), not level.required_combos.is_empty(), "combos on %d" % n)
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			var id: StringName = HudReveal.TILE_IDS[op_type]
			assert_eq(HudReveal.shown(id, level), level.stock_of(op_type) > 0, "%s on %d" % [id, n])


func test_every_list_is_known_ids() -> void:
	for n: int in [1, 26, 38, 55]:
		for id: StringName in HudReveal.shown_controls(_level(n), true):
			assert_true(HudReveal.CONTROL_IDS.has(id), "%s is a known id" % id)


func test_par_chip_from_level_five() -> void:
	assert_true(HudReveal.CONTROL_IDS.has(&"ParChip"), "the par chip is a revealed control")
	assert_false(HudReveal.shown(&"ParChip", _level(1)), "no par chip on level 1")
	assert_true(HudReveal.shown(&"ParChip", _level(1), true), "Show all controls shows it on level 1")
	for n: int in range(2, HudReveal.BY_LEVEL[&"ParChip"]):
		assert_false(HudReveal.shown(&"ParChip", _level(n)), "no par chip on level %d" % n)
	for n: int in range(HudReveal.BY_LEVEL[&"ParChip"], LAST_LEVEL + 1):
		assert_true(HudReveal.shown(&"ParChip", _level(n)), "par chip on level %d" % n)
	assert_true(HudReveal.new_on(5).has(&"ParChip"))
