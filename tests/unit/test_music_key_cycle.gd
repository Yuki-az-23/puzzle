extends "res://tests/test_base.gd"
## music_key_cycle.gd: the C major <-> F major schedule (spec 15.13) is
## deterministic, alternates, holds each key for 2-4 phrases, crossfades
## slowly with an equal-power curve, and follows the chaos bias.

const MusicKeyCycle := preload("res://src/systems/music_key_cycle.gd")


# The stages the cycle passes through in `seconds`, stepped by `step`.
func _stages(cycle: MusicKeyCycle, seconds: float, step: float, bias: float = 0.0) -> Array[int]:
	var stages: Array[int] = [cycle.stage]
	var t: float = 0.0
	while t < seconds:
		cycle.advance(step, bias)
		t += step
		if cycle.stage != stages[stages.size() - 1]:
			stages.append(cycle.stage)
	return stages


func test_starts_in_c() -> void:
	var cycle: MusicKeyCycle = MusicKeyCycle.new()
	assert_eq(cycle.current_key(), MusicKeyCycle.KEY_C)
	assert_eq(cycle.f_weight(), 0.0)
	assert_near(cycle.gain_c(), 1.0, "C full", 0.000001)
	assert_near(cycle.gain_f(), 0.0, "F silent", 0.000001)
	assert_true(cycle.is_holding())


func test_alternates_in_order() -> void:
	var cycle: MusicKeyCycle = MusicKeyCycle.new()
	var stages: Array[int] = _stages(cycle, 600.0, 0.05)
	assert_true(stages.size() >= 9, "many changes in ten minutes (%d stages)" % stages.size())
	for i: int in range(stages.size()):
		assert_eq(stages[i], i % 4, "stage %d" % i)
	assert_true(cycle.changes >= 4)


func test_deterministic_whatever_the_frame_rate() -> void:
	var a: MusicKeyCycle = MusicKeyCycle.new()
	var b: MusicKeyCycle = MusicKeyCycle.new()
	var c: MusicKeyCycle = MusicKeyCycle.new()
	for i: int in range(4000):
		a.advance(0.05)
	for i: int in range(12000):
		b.advance(1.0 / 60.0)
	c.advance(200.0)  # one long step passes through several stages
	assert_eq(a.stage, b.stage)
	assert_eq(a.changes, b.changes)
	assert_near(a.elapsed, b.elapsed, "same position", 0.01)
	assert_eq(a.stage, c.stage)
	assert_eq(a.changes, c.changes)
	assert_near(a.elapsed, c.elapsed, "same position after one step", 0.001)


func test_hold_lengths_follow_the_bias() -> void:
	assert_eq(MusicKeyCycle.hold_phrases(MusicKeyCycle.KEY_C, 0.0), MusicKeyCycle.MAX_HOLD_PHRASES, "home key held longest in balance")
	assert_eq(MusicKeyCycle.hold_phrases(MusicKeyCycle.KEY_F, 0.0), MusicKeyCycle.MIN_HOLD_PHRASES)
	assert_eq(MusicKeyCycle.hold_phrases(MusicKeyCycle.KEY_C, 1.0), MusicKeyCycle.MIN_HOLD_PHRASES)
	assert_eq(MusicKeyCycle.hold_phrases(MusicKeyCycle.KEY_F, 1.0), MusicKeyCycle.MAX_HOLD_PHRASES, "F held longest in chaos")
	for i: int in range(0, 11):
		var bias: float = float(i) / 10.0
		for key: StringName in [MusicKeyCycle.KEY_C, MusicKeyCycle.KEY_F]:
			var phrases: int = MusicKeyCycle.hold_phrases(key, bias)
			assert_true(phrases >= 2 and phrases <= 4, "%s holds 2-4 phrases" % key)
	assert_eq(MusicKeyCycle.hold_phrases(MusicKeyCycle.KEY_C, NAN), MusicKeyCycle.MAX_HOLD_PHRASES, "NaN bias is 0")
	assert_eq(MusicKeyCycle.hold_phrases(MusicKeyCycle.KEY_F, 9.0), MusicKeyCycle.MAX_HOLD_PHRASES, "bias clamped")


func test_both_keys_are_heard_at_any_bias() -> void:
	for bias: float in [0.0, 0.5, 1.0]:
		var cycle: MusicKeyCycle = MusicKeyCycle.new(bias)
		var time_in: Dictionary[StringName, float] = {MusicKeyCycle.KEY_C: 0.0, MusicKeyCycle.KEY_F: 0.0}
		for i: int in range(6000):  # 300 s
			cycle.advance(0.05, bias)
			time_in[cycle.current_key()] += 0.05
		assert_true(time_in[MusicKeyCycle.KEY_C] > 30.0, "C heard at bias %.1f" % bias)
		assert_true(time_in[MusicKeyCycle.KEY_F] > 30.0, "F heard at bias %.1f" % bias)
		if bias == 0.0:
			assert_true(time_in[MusicKeyCycle.KEY_C] > time_in[MusicKeyCycle.KEY_F], "more C in balance")
		if bias == 1.0:
			assert_true(time_in[MusicKeyCycle.KEY_F] > time_in[MusicKeyCycle.KEY_C], "more F in chaos")


func test_a_bias_change_never_cuts_the_hold_short() -> void:
	var cycle: MusicKeyCycle = MusicKeyCycle.new(0.0)
	cycle.advance(20.0, 0.0)  # 20 s into a 32 s hold of C
	assert_eq(cycle.stage, MusicKeyCycle.Stage.HOLD_C)
	cycle.advance(0.0, 1.0)  # C now only wants 16 s: it ends now, not before
	assert_eq(cycle.stage, MusicKeyCycle.Stage.HOLD_C, "no jump")
	assert_near(cycle.stage_length, 20.0, "ends at the current moment", 0.0001)
	cycle.advance(0.01, 1.0)
	assert_eq(cycle.stage, MusicKeyCycle.Stage.TO_F, "then crossfades")
	assert_true(cycle.f_weight() < 0.01, "from where it was")


func test_crossfade_is_slow_smooth_and_equal_power() -> void:
	var cycle: MusicKeyCycle = MusicKeyCycle.new()
	cycle.advance(MusicKeyCycle.hold_seconds(MusicKeyCycle.KEY_C, 0.0) + 0.001)
	assert_eq(cycle.stage, MusicKeyCycle.Stage.TO_F)
	assert_true(MusicKeyCycle.CROSSFADE_SECONDS >= 4.0, "several seconds")
	var last_weight: float = cycle.f_weight()
	var largest_step: float = 0.0
	while cycle.stage == MusicKeyCycle.Stage.TO_F:
		cycle.advance(1.0 / 60.0)
		var weight: float = cycle.f_weight()
		assert_true(weight >= last_weight - 0.000001, "F only rises")
		largest_step = maxf(largest_step, weight - last_weight)
		last_weight = weight
		assert_near(cycle.gain_c() * cycle.gain_c() + cycle.gain_f() * cycle.gain_f(), 1.0, "equal power", 0.000001)
	assert_true(largest_step < 0.006, "no step (largest %.4f per frame)" % largest_step)
	assert_eq(cycle.stage, MusicKeyCycle.Stage.HOLD_F)
	assert_eq(cycle.f_weight(), 1.0)
	assert_eq(cycle.current_key(), MusicKeyCycle.KEY_F)
	assert_eq(cycle.changes, 1)


func test_bad_deltas_are_ignored() -> void:
	var cycle: MusicKeyCycle = MusicKeyCycle.new()
	cycle.advance(-5.0)
	cycle.advance(NAN)
	assert_eq(cycle.elapsed, 0.0)
	assert_eq(cycle.stage, MusicKeyCycle.Stage.HOLD_C)
	cycle.advance(3.0)
	cycle.reset()
	assert_eq(cycle.elapsed, 0.0, "reset goes home")
	assert_eq(cycle.changes, 0)
