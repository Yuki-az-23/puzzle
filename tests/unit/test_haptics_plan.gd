extends "res://tests/test_base.gd"
## HapticsPlan (src/systems/haptics_plan.gd, spec 15.18): every event at
## every level, the caps, "nothing on a loss", and the rate limit.

const HapticsPlan := preload("res://src/systems/haptics_plan.gd")

const KEYS: Array[String] = ["handheld_ms", "handheld_amplitude", "weak", "strong", "seconds", "pulses", "gap_seconds"]
const PLAYED: Array[StringName] = [
	HapticsPlan.EVENT_PULSE, HapticsPlan.EVENT_COLLECT, HapticsPlan.EVENT_COMBO,
	HapticsPlan.EVENT_PERFECT_TURN, HapticsPlan.EVENT_LEVEL_WON,
	HapticsPlan.EVENT_REWIND,
]


func test_levels_and_default() -> void:
	assert_eq(HapticsPlan.LEVELS, [&"off", &"soft", &"strong"] as Array[StringName])
	assert_eq(HapticsPlan.LEVEL_DEFAULT, &"soft", "soft is the default")
	for level: StringName in HapticsPlan.LEVELS:
		assert_false(HapticsPlan.level_label(level).is_empty())
	assert_eq(HapticsPlan.valid_level("strong"), &"strong")
	assert_eq(HapticsPlan.valid_level(&"loud"), &"soft", "an unknown level falls back")
	assert_eq(HapticsPlan.valid_level(7), &"soft", "a value of the wrong type falls back")


func test_off_gives_nothing_for_every_event() -> void:
	for event: StringName in HapticsPlan.EVENTS:
		assert_true(HapticsPlan.pattern(event, HapticsPlan.LEVEL_OFF).is_empty(), String(event))


func test_every_event_at_every_level_is_a_pattern_or_nothing() -> void:
	for level: StringName in [HapticsPlan.LEVEL_SOFT, HapticsPlan.LEVEL_STRONG]:
		for event: StringName in HapticsPlan.EVENTS:
			var pattern: Dictionary = HapticsPlan.pattern(event, level)
			var what: String = "%s at %s" % [event, level]
			if event in PLAYED:
				assert_false(pattern.is_empty(), what)
				for key: String in KEYS:
					assert_true(pattern.has(key), "%s has %s" % [what, key])
				assert_true(int(pattern["handheld_ms"]) > 0, what)
				assert_true(float(pattern["weak"]) > 0.0 or float(pattern["strong"]) > 0.0, what)
				assert_true(float(pattern["seconds"]) > 0.0, what)
				assert_true(int(pattern["pulses"]) >= 1, what)
			else:
				assert_true(pattern.is_empty(), "%s is nothing" % what)


func test_nothing_on_a_loss() -> void:
	var quiet: Array[StringName] = [
		HapticsPlan.EVENT_LOST, HapticsPlan.EVENT_OVERLOAD,
		HapticsPlan.EVENT_STASIS, HapticsPlan.EVENT_LEVEL_LOST,
	]
	for event: StringName in quiet:
		assert_true(event in HapticsPlan.QUIET_EVENTS, String(event))
		assert_false(HapticsPlan.SOFT.has(event), "%s has no pattern row" % event)
		for level: StringName in HapticsPlan.LEVELS:
			assert_true(HapticsPlan.pattern(event, level).is_empty(), "%s at %s" % [event, level])


func test_unknown_event_or_level_is_nothing() -> void:
	assert_true(HapticsPlan.pattern(&"explosion", HapticsPlan.LEVEL_SOFT).is_empty())
	assert_true(HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, &"loud").is_empty())
	assert_true(HapticsPlan.pattern(&"", &"").is_empty())


func test_soft_values() -> void:
	var pulse: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, HapticsPlan.LEVEL_SOFT)
	assert_eq(int(pulse["handheld_ms"]), 25)
	assert_near(float(pulse["weak"]), 0.25)
	assert_near(float(pulse["strong"]), 0.0)
	assert_near(float(pulse["seconds"]), 0.08)
	assert_eq(int(pulse["pulses"]), 1)

	var tick: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_COLLECT, HapticsPlan.LEVEL_SOFT)
	assert_eq(int(tick["handheld_ms"]), 10)
	assert_near(float(tick["weak"]), 0.12)
	assert_near(float(tick["strong"]), 0.0)
	assert_near(float(tick["seconds"]), 0.04)

	var combo: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_COMBO, HapticsPlan.LEVEL_SOFT)
	assert_true(float(combo["seconds"]) > float(pulse["seconds"]), "a combo is slightly longer than the pulse")
	assert_true(int(combo["handheld_ms"]) > int(pulse["handheld_ms"]))

	var perfect: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PERFECT_TURN, HapticsPlan.LEVEL_SOFT)
	assert_eq(int(perfect["pulses"]), 2, "a perfect turn is two pulses")
	assert_true(float(perfect["gap_seconds"]) > 0.0, "with a gap")
	assert_near(float(perfect["weak"]), float(pulse["weak"]))

	var won: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_LEVEL_WON, HapticsPlan.LEVEL_SOFT)
	assert_true(float(won["seconds"]) > float(combo["seconds"]), "the win pulse is the longest")
	assert_true(float(won["strong"]) > 0.0, "the win pulse is warm (uses the heavy motor)")
	assert_eq(int(won["pulses"]), 1)


func test_the_win_pulse_stays_gentle_at_every_level() -> void:
	for level: StringName in [HapticsPlan.LEVEL_SOFT, HapticsPlan.LEVEL_STRONG]:
		var won: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_LEVEL_WON, level)
		assert_true(float(won["seconds"]) <= 0.25 + 0.0001, "%s: at most 0.25 s (%f)" % [level, float(won["seconds"])])
		assert_true(float(won["strong"]) <= 0.4 + 0.0001, "%s: strong motor at most 0.4 (%f)" % [level, float(won["strong"])])


func test_strong_scales_soft_by_at_most_1_6_and_keeps_the_caps() -> void:
	assert_true(HapticsPlan.STRONG_SCALE > 1.0 and HapticsPlan.STRONG_SCALE <= 1.6)
	for event: StringName in PLAYED:
		var soft: Dictionary = HapticsPlan.pattern(event, HapticsPlan.LEVEL_SOFT)
		var strong: Dictionary = HapticsPlan.pattern(event, HapticsPlan.LEVEL_STRONG)
		for key: String in ["handheld_ms", "handheld_amplitude", "weak", "strong", "seconds"]:
			var low: float = float(soft[key])
			var high: float = float(strong[key])
			assert_true(high >= low, "%s %s: strong is not weaker than soft" % [event, key])
			# handheld_ms is rounded to a whole millisecond.
			assert_true(high <= low * 1.6 + 0.5 * float(key == "handheld_ms") + 0.0001, "%s %s: at most x1.6 (%f -> %f)" % [event, key, low, high])
		assert_eq(int(strong["pulses"]), int(soft["pulses"]), "%s: the same number of pulses" % event)
		assert_near(float(strong["gap_seconds"]), float(soft["gap_seconds"]), "%s: the same gap" % event)


func test_caps_hold_for_every_pattern() -> void:
	for level: StringName in HapticsPlan.LEVELS:
		for event: StringName in HapticsPlan.EVENTS:
			var pattern: Dictionary = HapticsPlan.pattern(event, level)
			if pattern.is_empty():
				continue
			var what: String = "%s at %s" % [event, level]
			assert_true(float(pattern["weak"]) <= 0.6 + 0.0001, what)
			assert_true(float(pattern["strong"]) <= 0.6 + 0.0001, what)
			assert_true(int(pattern["handheld_ms"]) <= 60, what)
			assert_true(float(pattern["handheld_amplitude"]) > 0.0 and float(pattern["handheld_amplitude"]) <= 0.6 + 0.0001, what)
			assert_true(float(pattern["seconds"]) <= 0.3 + 0.0001, what)
			assert_true(float(pattern["weak"]) >= 0.0 and float(pattern["strong"]) >= 0.0, what)
	assert_near(HapticsPlan.MAX_WEAK, 0.6)
	assert_near(HapticsPlan.MAX_STRONG, 0.6)
	assert_eq(HapticsPlan.MAX_HANDHELD_MS, 60)
	assert_near(HapticsPlan.MAX_HANDHELD_AMPLITUDE, 0.6)
	assert_near(HapticsPlan.HANDHELD_AMPLITUDE, 0.35)
	for event: StringName in PLAYED:
		assert_near(float(HapticsPlan.pattern(event, HapticsPlan.LEVEL_SOFT)["handheld_amplitude"]), 0.35, "%s at soft" % event)
		assert_near(float(HapticsPlan.pattern(event, HapticsPlan.LEVEL_STRONG)["handheld_amplitude"]), 0.525, "%s at strong" % event)
	assert_near(HapticsPlan.MAX_SECONDS, 0.3)


## The browser's own lengths (owner's decision 2026-12-03, spec 15.18).
func test_web_ms_doubles_with_a_floor_and_a_cap() -> void:
	assert_eq(HapticsPlan.web_ms(0), 0, "no pulse stays no pulse")
	assert_eq(HapticsPlan.web_ms(-5), 0)
	assert_eq(HapticsPlan.web_ms(1), 30, "the floor")
	assert_eq(HapticsPlan.web_ms(10), 30)
	assert_eq(HapticsPlan.web_ms(15), 30)
	assert_eq(HapticsPlan.web_ms(16), 32)
	assert_eq(HapticsPlan.web_ms(25), 50)
	assert_eq(HapticsPlan.web_ms(60), 120)
	assert_eq(HapticsPlan.web_ms(61), 120, "the cap")
	assert_eq(HapticsPlan.web_ms(1000), 120)
	assert_eq(HapticsPlan.MIN_WEB_MS, 30)
	assert_eq(HapticsPlan.MAX_WEB_MS, 120)


func test_web_lengths_of_every_pattern() -> void:
	var expected: Dictionary = {
		HapticsPlan.EVENT_COLLECT: [30, 30],
		HapticsPlan.EVENT_REWIND: [40, 60],
		HapticsPlan.EVENT_PULSE: [50, 76],
		HapticsPlan.EVENT_PERFECT_TURN: [50, 76],
		HapticsPlan.EVENT_COMBO: [70, 106],
		HapticsPlan.EVENT_LEVEL_WON: [80, 120],
	}
	assert_eq(expected.size(), HapticsPlan.SOFT.size(), "every pattern is listed")
	var levels: Array[StringName] = [HapticsPlan.LEVEL_SOFT, HapticsPlan.LEVEL_STRONG]
	for event: StringName in expected:
		for i: int in levels.size():
			var pattern: Dictionary = HapticsPlan.pattern(event, levels[i])
			var what: String = "%s at %s" % [event, levels[i]]
			var ms: int = HapticsPlan.web_ms(int(pattern["handheld_ms"]))
			assert_eq(ms, int(expected[event][i]), what)
			# A web pulse ends inside one pulse of the pattern, so the two
			# pulses of a perfect turn and two patterns in a row never overlap.
			assert_true(ms <= roundi(float(pattern["seconds"]) * 1000.0), what + ": inside its own pulse")
			# The web bound of a whole pattern.
			var total: int = ms * int(pattern["pulses"])
			assert_true(total <= 2 * HapticsPlan.MAX_WEB_MS, what)
			assert_true(float(total) / 1000.0 <= HapticsPlan.MAX_SECONDS, what + ": under MAX_SECONDS")
	# The collect tick still leaves silence inside its rate limit.
	assert_true(HapticsPlan.web_ms(15) < HapticsPlan.min_interval_msec(HapticsPlan.EVENT_COLLECT))


func test_a_quiet_event_has_no_web_length_either() -> void:
	for event: StringName in HapticsPlan.QUIET_EVENTS:
		var pattern: Dictionary = HapticsPlan.pattern(event, HapticsPlan.LEVEL_STRONG)
		assert_true(pattern.is_empty(), str(event))
		assert_eq(HapticsPlan.web_ms(int(pattern.get("handheld_ms", 0))), 0, str(event))


func test_pattern_is_a_fresh_dictionary() -> void:
	var first: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, HapticsPlan.LEVEL_SOFT)
	first["weak"] = 1.0
	var second: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, HapticsPlan.LEVEL_SOFT)
	assert_near(float(second["weak"]), 0.25, "changing a returned pattern does not change the plan")


func test_rate_limit_of_the_collect_tick() -> void:
	assert_eq(HapticsPlan.min_interval_msec(HapticsPlan.EVENT_COLLECT), 120)
	assert_true(HapticsPlan.allows(HapticsPlan.EVENT_COLLECT, 0, -1), "the first tick always plays")
	assert_false(HapticsPlan.allows(HapticsPlan.EVENT_COLLECT, 1000, 1000))
	assert_false(HapticsPlan.allows(HapticsPlan.EVENT_COLLECT, 1119, 1000))
	assert_true(HapticsPlan.allows(HapticsPlan.EVENT_COLLECT, 1120, 1000), "120 ms later it may play again")
	# A particle every 10 ms for one second: at most one tick per 120 ms.
	var last: int = -1
	var played: int = 0
	for now: int in range(0, 1000, 10):
		if HapticsPlan.allows(HapticsPlan.EVENT_COLLECT, now, last):
			last = now
			played += 1
	assert_eq(played, 9, "0, 120, ..., 960 ms")


func test_events_without_a_limit_are_always_allowed() -> void:
	assert_eq(HapticsPlan.min_interval_msec(HapticsPlan.EVENT_PULSE), 0)
	assert_true(HapticsPlan.allows(HapticsPlan.EVENT_PULSE, 5, 5))
	assert_true(HapticsPlan.allows(HapticsPlan.EVENT_LEVEL_WON, 5, 5))
	assert_true(HapticsPlan.min_interval_msec(HapticsPlan.EVENT_COMBO) > 0, "combos are limited too")


func test_length_of_a_pattern() -> void:
	assert_eq(HapticsPlan.length_msec({}), 0)
	assert_eq(HapticsPlan.length_msec(HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, HapticsPlan.LEVEL_SOFT)), 80)
	assert_eq(HapticsPlan.length_msec(HapticsPlan.pattern(HapticsPlan.EVENT_PERFECT_TURN, HapticsPlan.LEVEL_SOFT)), 250, "two pulses and the gap")
