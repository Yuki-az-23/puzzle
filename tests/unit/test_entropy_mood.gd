extends "res://tests/test_base.gd"
## entropy_mood.gd: the chaos -> mood position mapping and everything derived
## from it (spec 15.13): monotonic, continuous at the band edges, clamped,
## the same in both directions, and safe on bad input.

const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")

# Level 7 limits: band 30-70, stasis 5, overload 95.
const LOW: float = 30.0
const HIGH: float = 70.0
const STAGNATION: float = 5.0
const OVERLOAD: float = 95.0


func _p(chaos: float) -> float:
	return EntropyMood.position(chaos, LOW, HIGH, STAGNATION, OVERLOAD)


func test_landmarks() -> void:
	assert_near(_p(STAGNATION), -1.0, "stasis threshold", 0.000001)
	assert_near(_p(LOW), -EntropyMood.BAND_EDGE, "lower band edge", 0.000001)
	assert_near(_p(50.0), 0.0, "band centre", 0.000001)
	assert_near(_p(HIGH), EntropyMood.BAND_EDGE, "upper band edge", 0.000001)
	assert_near(_p(OVERLOAD), 1.0, "overload threshold", 0.000001)


func test_clamped_outside_the_thresholds() -> void:
	assert_eq(_p(0.0), -1.0)
	assert_eq(_p(-50.0), -1.0)
	assert_eq(_p(100.0), 1.0)
	assert_eq(_p(1000.0), 1.0)


func test_monotonic_and_continuous_in_both_directions() -> void:
	var last: float = -2.0
	var largest_step: float = 0.0
	for i: int in range(0, 1001):
		var p: float = _p(float(i) * 0.1)
		assert_true(p >= last, "never falls as chaos rises (%.1f)" % (float(i) * 0.1))
		if last > -2.0:
			largest_step = maxf(largest_step, p - last)
		last = p
	assert_true(largest_step < 0.02, "no jump anywhere, the band edges included (%.4f)" % largest_step)
	# Coming back down gives the same values (no hysteresis: a pure function).
	for i: int in range(1000, -1, -1):
		var chaos: float = float(i) * 0.1
		assert_eq(_p(chaos), EntropyMood.position(chaos, LOW, HIGH, STAGNATION, OVERLOAD))


func test_in_band_matches_the_limits() -> void:
	assert_true(EntropyMood.in_band(_p(LOW)), "edge is in")
	assert_true(EntropyMood.in_band(_p(HIGH)), "edge is in")
	assert_true(EntropyMood.in_band(_p(50.0)))
	assert_false(EntropyMood.in_band(_p(LOW - 0.5)), "just below")
	assert_false(EntropyMood.in_band(_p(HIGH + 0.5)), "just above")


func test_push_direction() -> void:
	assert_eq(EntropyMood.push(80.0, LOW, HIGH), EntropyMood.PUSH_ORDER, "too much chaos: push order")
	assert_eq(EntropyMood.push(10.0, LOW, HIGH), EntropyMood.PUSH_CHAOS, "too much order: push chaos")
	assert_eq(EntropyMood.push(LOW, LOW, HIGH), EntropyMood.PUSH_NONE, "edges are balanced")
	assert_eq(EntropyMood.push(HIGH, LOW, HIGH), EntropyMood.PUSH_NONE)
	assert_eq(EntropyMood.push(NAN, LOW, HIGH), EntropyMood.PUSH_NONE)
	assert_eq(EntropyMood.push(80.0, HIGH, LOW), EntropyMood.PUSH_ORDER, "limits in either order")
	assert_eq(EntropyMood.push_words(EntropyMood.PUSH_ORDER), "more order")
	assert_eq(EntropyMood.push_words(EntropyMood.PUSH_CHAOS), "more chaos")
	assert_eq(EntropyMood.push_words(EntropyMood.PUSH_NONE), "balanced")


func test_derived_values_are_monotonic_and_bounded() -> void:
	var last: Dictionary[String, float] = {}
	for i: int in range(-100, 101):
		var p: float = float(i) / 100.0
		var values: Dictionary[String, float] = {
			"chaos": EntropyMood.chaos_amount(p),
			"motion": EntropyMood.motion_speed(p),
			"wet": EntropyMood.reverb_wet(p),
			"room": EntropyMood.reverb_room(p),
			"spread": EntropyMood.reverb_spread(p),
			"key": EntropyMood.key_bias(p),
			"-order": -EntropyMood.order_amount(p),
			"-damping": -EntropyMood.reverb_damping(p),
		}
		for name: String in values:
			var value: float = values[name]
			if last.has(name):
				assert_true(value >= last[name] - 0.000001, "%s rises with p (%.2f)" % [name, p])
			last[name] = value
		for name: String in ["wet", "room", "spread", "key", "motion"]:
			assert_true(values[name] >= 0.0 and values[name] <= 1.0, "%s in 0-1" % name)
		assert_true(EntropyMood.reverb_damping(p) >= 0.0 and EntropyMood.reverb_damping(p) <= 1.0)
	assert_true(EntropyMood.reverb_wet(-1.0) < EntropyMood.reverb_wet(0.0), "dry in order")
	assert_true(EntropyMood.reverb_wet(1.0) > EntropyMood.reverb_wet(0.0), "washy in chaos")
	assert_true(EntropyMood.reverb_wet(1.0) <= 0.3, "subtle even at the end")
	assert_eq(EntropyMood.motion_speed(-1.0), 0.0, "still in deep order")
	assert_eq(EntropyMood.key_bias(0.0), 0.0, "equilibrium favours C")
	assert_eq(EntropyMood.key_bias(-1.0), 0.0, "so does order")
	assert_eq(EntropyMood.key_bias(1.0), 1.0, "chaos favours F")


func test_calm_peaks_in_the_middle_of_the_band() -> void:
	assert_eq(EntropyMood.calm_amount(0.0), 1.0)
	assert_eq(EntropyMood.calm_amount(EntropyMood.BAND_EDGE), 0.0)
	assert_eq(EntropyMood.calm_amount(-EntropyMood.BAND_EDGE), 0.0)
	assert_eq(EntropyMood.calm_amount(0.9), 0.0)
	assert_true(EntropyMood.calm_amount(0.1) > EntropyMood.calm_amount(0.2))
	assert_eq(EntropyMood.calm_amount(0.1), EntropyMood.calm_amount(-0.1), "symmetric")


func test_bad_input_is_cleaned_up() -> void:
	assert_eq(_p(NAN), 0.0, "NaN chaos: balanced")
	assert_eq(EntropyMood.reverb_wet(NAN), EntropyMood.reverb_wet(0.0))
	assert_eq(EntropyMood.key_bias(NAN), 0.0)
	assert_eq(EntropyMood.reverb_wet(5.0), EntropyMood.reverb_wet(1.0), "p clamped")
	# Limits in the wrong order give the same answer.
	assert_eq(EntropyMood.position(80.0, HIGH, LOW, STAGNATION, OVERLOAD), _p(80.0))
	# An empty band: the centre is balanced, both sides still move away.
	assert_eq(EntropyMood.position(50.0, 50.0, 50.0, 5.0, 95.0), 0.0)
	assert_true(EntropyMood.position(60.0, 50.0, 50.0, 5.0, 95.0) > EntropyMood.BAND_EDGE)
	assert_true(EntropyMood.position(40.0, 50.0, 50.0, 5.0, 95.0) < -EntropyMood.BAND_EDGE)
	# Thresholds inside the band: just outside the band is already the end.
	assert_eq(EntropyMood.position(71.0, 30.0, 70.0, 40.0, 60.0), 1.0)
	assert_eq(EntropyMood.position(29.0, 30.0, 70.0, 40.0, 60.0), -1.0)


func test_position_for_an_entropy_manager() -> void:
	assert_eq(EntropyMood.position_for(null, 99.0), 0.0, "no entropy: neutral")
	var entropy: EntropyManager = EntropyManager.new()
	entropy.enabled = false
	assert_eq(EntropyMood.position_for(entropy, 99.0), 0.0, "disabled: neutral")
	entropy.enabled = true
	entropy.equilibrium_min = LOW
	entropy.equilibrium_max = HIGH
	entropy.stagnation_threshold = STAGNATION
	entropy.overload_threshold = OVERLOAD
	assert_eq(EntropyMood.position_for(entropy, 82.5), _p(82.5))
	assert_near(EntropyMood.position_for(entropy, 95.0), 1.0, "overload", 0.000001)
