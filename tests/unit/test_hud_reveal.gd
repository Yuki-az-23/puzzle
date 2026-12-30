extends "res://tests/test_base.gd"
## HudReveal: the HUD controls each level shows (simpler start, Task 7).

const HudReveal := preload("res://src/systems/hud_reveal.gd")


func _level(n: int) -> LevelData:
	var level: LevelData = LevelData.load_from_file(level_path(n))
	assert_true(level.is_valid(), "level %d loads" % n)
	return level


func test_level_one_exact() -> void:
	var level: LevelData = _level(1)
	var expected: Array[StringName] = HudReveal.ALWAYS.duplicate()
	expected.append(&"AdderButton")
	# Level 1 has no countdown (first world Part A: none before the
	# countdown step, 14), so no countdown and no Pulse button (data rows),
	# and one wave: no wave readout (first world, Task 4.1).
	var shown: Array[StringName] = HudReveal.shown_controls(level)
	expected.sort()
	shown.sort()
	assert_eq(shown, expected)
	for id: StringName in HudReveal.CONTROL_IDS:
		assert_eq(HudReveal.shown(id, level), expected.has(id), "%s on level 1" % id)


func test_number_rows_are_monotone() -> void:
	var levels: Array[int] = shipped_levels()
	for i: int in range(levels.size() - 1):
		var n: int = levels[i]
		var m: int = levels[i + 1]
		var here: LevelData = _level(n)
		var next: LevelData = _level(m)
		for id: StringName in HudReveal.BY_LEVEL:
			# A level that stars by pieces has its own row for the chip.
			if id == &"ParChip" and here.stars_by_pieces:
				continue
			if HudReveal.shown(id, here):
				assert_true(HudReveal.shown(id, next), "%s shown on %d stays on %d" % [id, n, m])


func test_new_on_gives_the_table() -> void:
	assert_eq(HudReveal.new_on(1), [] as Array[StringName], "level 1 adds nothing to the always row")
	# Spec 15.40 in the 64-level numbering (first world, Task 6.1): Turn is
	# level 14, Together 19, At Most Nine 29; the first stretch (2-10) and
	# the practice levels between them add nothing.
	# The audit of 2026-12-22 (H) gives each readout a level of its own, away
	# from a new rule: the score on 12, the count on 15, Rewind on 30.
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		assert_eq(HudReveal.new_on(n), [] as Array[StringName], "first stretch level %d: no turn key yet" % n)
	assert_eq(HudReveal.new_on(11), [] as Array[StringName], "the waves come alone")
	assert_eq(HudReveal.new_on(12), [&"ScoreDisplay"] as Array[StringName])
	assert_eq(HudReveal.new_on(13), [] as Array[StringName], "the last practice of the waves: no turn key yet")
	assert_eq(HudReveal.new_on(14), [&"TurnKey"] as Array[StringName], "the clock comes alone (the key word is no control)")
	assert_eq(HudReveal.new_on(15), [&"ParChip"] as Array[StringName])
	assert_eq(HudReveal.new_on(19), [] as Array[StringName], "one Kin for two streams comes alone")
	assert_eq(HudReveal.new_on(24), [] as Array[StringName], "the wave chips are gone (spec 15.34): level 24 adds nothing")
	assert_false(HudReveal.CONTROL_IDS.has(&"WavePreview"), "WavePreview is not a control any more")
	assert_eq(HudReveal.POINT_TARGET_IDS[&"wave"], &"WaveIndicator", "the wave point is the readout")
	assert_eq(HudReveal.new_on(29), [] as Array[StringName], "at most 9 comes alone")
	assert_eq(HudReveal.new_on(30), [&"RemoveKey", &"RewindControl"] as Array[StringName])
	for n: int in [13, 16, 17, 18, 20, 21, 22, 23, 25, 26, 27, 28, 31, 32]:
		assert_eq(HudReveal.new_on(n), [] as Array[StringName], "level %d adds nothing" % n)


func test_every_tutorial_point_is_shown() -> void:
	var pointed: int = 0
	for n: int in shipped_levels():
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
	# Level 1 counts pieces now (its score is hidden whatever show_all says):
	# this test is about the by-level controls of a score level.
	level.stars_by_pieces = false
	for id: StringName in [&"RemoveKey", &"TurnKey", &"ScoreDisplay", &"RewindControl"]:
		assert_false(HudReveal.shown(id, level), "%s hidden on level 1" % id)
		assert_true(HudReveal.shown(id, level, true), "%s shown with show_all" % id)
		assert_true(HudReveal.shown_controls(level, true).has(id), "%s in the list with show_all" % id)
	var untimed: LevelData = _level(1)
	untimed.auto_pulse_seconds = 0
	assert_false(HudReveal.shown(&"PulseTimer", untimed, true), "the timer stays data-driven")
	assert_false(HudReveal.shown(&"SubtractorButton", level, true), "the tiles stay data-driven")


## Every shipped level from the countdown step (GameTypes.FIRST_COUNTDOWN_LEVEL,
## 14; spec 15.36, Tasks 28-29, first world Part A) has a countdown; levels
## 1-13 ("auto_pulse": null: level 1, the first stretch and the waves step)
## show none, nor a Pulse button. The countdown is shown unless the
## player's timer setting is Off (`timer_off`), which hides it on every
## level, also with "Show controls early". A level with no auto_pulse data
## has no countdown to show.
func test_timer_on_every_level_unless_off() -> void:
	for n: int in shipped_levels():
		var level: LevelData = _level(n)
		if n < GameTypes.FIRST_COUNTDOWN_LEVEL:
			assert_false(HudReveal.shown(&"PulseTimer", level, true), "level %d: no countdown, not even with show_all" % n)
			assert_false(HudReveal.shown(&"PulseButton", level, true), "level %d: no Pulse button" % n)
			continue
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
	for n: int in [1, 29, 47, 64]:
		var level: LevelData = _level(n)
		var on: Array[StringName] = HudReveal.shown_controls(level)
		var off: Array[StringName] = HudReveal.shown_controls(level, false, true)
		on.erase(&"PulseTimer")
		assert_eq(off, on, "level %d: Off hides the countdown only" % n)


## The Observers readout ("◎ 0/2") counts the Observers that have their number.
## With one Observer its ring says all of it, and "Observer 0/1" over a ring
## with "0/3" read as two numbers for one thing (three of three new readers,
## 2026-12-24): a data row, and no setting brings it back.
func test_the_observers_are_counted_where_there_are_several() -> void:
	var counted: int = 0
	for n: int in shipped_levels():
		var level: LevelData = _level(n)
		var several: bool = level.collectors.size() > 1
		counted += int(several)
		assert_eq(HudReveal.shown(&"ObserversReadout", level), several, "level %d has %d Observers" % [n, level.collectors.size()])
		assert_eq(HudReveal.shown(&"ObserversReadout", level, true), several, "level %d: show_all changes nothing" % n)
		assert_eq(HudReveal.shown_controls(level).has(&"ObserversReadout"), several, "level %d in the list" % n)
		if not level.collectors.filter(func(c: LevelData.CollectorDef) -> bool: return c.waiting).is_empty():
			assert_true(several, "level %d: its waiting marks have their readout" % n)
	assert_true(counted > 0 and counted < shipped_levels().size(), "some levels count them and some do not")
	assert_false(HudReveal.shown(&"ObserversReadout", null), "no level, no count")


func test_data_rows_follow_the_level() -> void:
	for n: int in shipped_levels():
		var level: LevelData = _level(n)
		assert_eq(HudReveal.shown(&"EntropyGauge", level), level.entropy_enabled, "gauge on %d" % n)
		assert_eq(HudReveal.shown(&"ComboGoals", level), not level.required_combos.is_empty(), "combos on %d" % n)
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			var id: StringName = HudReveal.TILE_IDS[op_type]
			assert_eq(HudReveal.shown(id, level), level.stock_of(op_type) > 0, "%s on %d" % [id, n])


func test_every_list_is_known_ids() -> void:
	for n: int in [1, 35, 47, 64]:
		for id: StringName in HudReveal.shown_controls(_level(n), true):
			assert_true(HudReveal.CONTROL_IDS.has(id), "%s is a known id" % id)


## A step that points at a control comes on the level where the control
## first shows: the score on 12, the piece count on 15, Rewind on 30 (audit
## 2026-12-22, H).
func test_a_new_readout_is_pointed_at() -> void:
	for id: StringName in [&"ScoreDisplay", &"ParChip", &"RewindControl"]:
		var target: StringName = HudReveal.POINT_TARGET_IDS.find_key(id)
		var points: Array[StringName] = []
		for step: Variant in _level(HudReveal.BY_LEVEL[id]).tutorial.steps:
			points.append(step.point)
		assert_true(points.has(target), "level %d points at %s (%s)" % [HudReveal.BY_LEVEL[id], id, points])


func test_par_chip_from_level_fifteen() -> void:
	assert_true(HudReveal.CONTROL_IDS.has(&"ParChip"), "the par chip is a revealed control")
	var score_one: LevelData = _level(1)
	score_one.stars_by_pieces = false
	assert_false(HudReveal.shown(&"ParChip", score_one), "no par chip on a score level 1")
	assert_true(HudReveal.shown(&"ParChip", score_one, true), "Show controls early shows it on a score level 1")
	# The shipped level 1 counts pieces: the chip waits for its first win.
	assert_false(HudReveal.shown(&"ParChip", _level(1), true), "shipped level 1: not before a win, also with show_all")
	assert_true(HudReveal.shown(&"ParChip", _level(1), false, false, true), "shipped level 1: after a win")
	assert_false(HudReveal.shown(&"ScoreDisplay", _level(1), true, false, true), "shipped level 1: no score display")
	assert_eq(HudReveal.BY_LEVEL[&"ParChip"], 15, "the par chip comes one level after the countdown step")
	assert_true(HudReveal.shown(&"ParChip", _level(HudReveal.BEST_TAUGHT)), "level 10 teaches the best count: shown from the first visit")
	for n: int in shipped_levels():
		if n < 2 or n == HudReveal.BEST_TAUGHT:
			continue
		if n < HudReveal.BY_LEVEL[&"ParChip"]:
			assert_false(HudReveal.shown(&"ParChip", _level(n)), "no par chip on level %d" % n)
		else:
			assert_true(HudReveal.shown(&"ParChip", _level(n)), "par chip on level %d" % n)
	assert_true(HudReveal.new_on(15).has(&"ParChip"))


func test_pulse_follows_the_countdown() -> void:
	var level: LevelData = _level(1)
	level.auto_pulse_seconds = 0
	assert_false(HudReveal.shown(&"PulseButton", level), "no countdown, no Pulse button")
	assert_false(HudReveal.shown(&"PulseButton", level, true), "show_all does not bring it back")
	level.auto_pulse_seconds = 60
	assert_true(HudReveal.shown(&"PulseButton", level), "60 s: the button shows")
	assert_false(HudReveal.ALWAYS.has(&"PulseButton"))


func test_wave_readout_follows_waves() -> void:
	var level: LevelData = _level(1)
	level.turns = 1
	assert_false(HudReveal.shown(&"WaveIndicator", level), "one wave: no readout")
	assert_false(HudReveal.shown_controls(level).has(&"WaveIndicator"))
	level.turns = 2
	assert_true(HudReveal.shown(&"WaveIndicator", level), "two waves: the readout")
	assert_true(HudReveal.shown_controls(level).has(&"WaveIndicator"))


func test_show_all_never_brings_back_data_rows() -> void:
	var level: LevelData = _level(1)
	level.turns = 1
	level.auto_pulse_seconds = 0
	level.stars_by_pieces = true
	for id: StringName in [&"PulseButton", &"WaveIndicator", &"ParChip", &"ScoreDisplay", &"SubtractorButton"]:
		assert_false(HudReveal.shown(id, level, true), "%s stays hidden with show_all" % id)
		assert_false(HudReveal.shown_controls(level, true).has(id), "%s not in the show_all list" % id)


func test_par_chip_on_piece_levels_after_a_win() -> void:
	var level: LevelData = _level(29)
	level.stars_by_pieces = true
	assert_false(HudReveal.shown(&"ParChip", level), "piece level, not won: no chip")
	assert_false(HudReveal.shown(&"ParChip", level, true), "show_all does not show it")
	assert_true(HudReveal.shown(&"ParChip", level, false, false, true), "won before: the chip")
	assert_true(HudReveal.shown_controls(level, false, false, true).has(&"ParChip"))
	assert_false(HudReveal.shown(&"ScoreDisplay", level, true, false, true), "no score on a piece level")
	level.stars_by_pieces = false
	assert_true(HudReveal.shown(&"ParChip", level), "score level: by level number")
	assert_true(HudReveal.shown(&"ScoreDisplay", level))


func test_stars_by_parses() -> void:
	var level: LevelData = _level(1)
	assert_true(level.stars_by_pieces, "level 1 counts pieces (Task 5.3)")
	assert_false(_level(14).stars_by_pieces, "the default is score")
	var data: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://src/levels/data/world_1/level_01.json")) as Dictionary)
	data["stars_by"] = "pieces"
	var pieces: LevelData = LevelData.from_dict(data)
	assert_true(pieces.is_valid(), "pieces is valid")
	assert_true(pieces.stars_by_pieces)
	data["stars_by"] = "score"
	data["stars"] = {"1_star": 50, "2_star": 85, "3_star": 110}
	assert_false(LevelData.from_dict(data).stars_by_pieces)
	data["stars_by"] = "banana"
	assert_false(LevelData.from_dict(data).is_valid(), "an unknown value is an error")


## KEY WORDS (audit 2026-12-22, spec 15.34 amended): the round Turn and
## Remove buttons are gone; their ids are words of the key line only.
func test_the_board_buttons_are_gone() -> void:
	for id: StringName in [&"RotateButton", &"RemoveButton"]:
		assert_false(HudReveal.CONTROL_IDS.has(id), "%s is no control any more" % id)
		assert_false(HudReveal.shown(id, _level(64), true), "%s is never shown" % id)
	assert_eq(HudReveal.KEY_WORD_IDS, [&"TurnKey", &"RemoveKey"] as Array[StringName])
	for id: StringName in HudReveal.KEY_WORD_IDS:
		assert_true(HudReveal.BY_LEVEL.has(id) and HudReveal.CONTROL_IDS.has(id), "%s comes with a level" % id)
