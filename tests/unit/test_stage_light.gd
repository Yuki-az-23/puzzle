extends "res://tests/test_base.gd"
## StageLight (src/ui/stage_light.gd): the pure timing rules of the Dark Stage
## lights. Checks the rise and fall times, that no frame rate beats the
## minimum ease, the one-shot envelope, the Observer fill, the reflection rule
## the Emitter breath, and that a particle's rings (ParticleRings) keep the
## minimum ease.

const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ParticleRings := preload("res://src/ui/look/particle_rings.gd")


func test_rises_over_half_a_second() -> void:
	var light: StageLight = StageLight.new()
	light.hit()
	light.step(0.25)
	assert_near(light.level, 0.5, "half way after 0.25 s", 0.01)
	light.step(0.25)
	assert_near(light.level, 1.0, "full after 0.5 s", 0.01)


func test_falls_over_point_eight_after_full() -> void:
	var light: StageLight = StageLight.new()
	light.hit()
	light.step(0.5)
	light.step(0.4)
	assert_near(light.level, 0.5, "half way down after 0.4 s", 0.01)
	light.step(0.4)
	assert_false(light.is_lit(), "dark after 0.8 s")


func test_second_hit_never_dips() -> void:
	var light: StageLight = StageLight.new()
	light.hit()
	light.step(0.5)
	light.step(0.2)
	var before: float = light.level
	light.hit()
	light.step(0.05)
	assert_true(light.level > before, "a hit while falling rises again")


func test_no_frame_rate_makes_it_faster() -> void:
	for dt: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0]:
		var light: StageLight = StageLight.new()
		light.hit()
		var t: float = 0.0
		while light.level < 1.0 and t < 2.0:
			light.step(dt)
			t += dt
		assert_true(t >= UiStyle.LIGHT_EASE_MIN - dt, "rise takes at least the minimum at dt %f" % dt)


func test_leftover_time_starts_the_fall() -> void:
	var one: StageLight = StageLight.new()
	one.hit()
	one.step(0.6)
	var two: StageLight = StageLight.new()
	two.hit()
	two.step(0.5)
	two.step(0.1)
	assert_near(one.level, two.level, "one big step equals two", 0.001)
	assert_near(one.level, 1.0 - 0.1 / 0.8, "the 0.1 s left over falls", 0.001)


func test_reset_stops_everything() -> void:
	var light: StageLight = StageLight.new()
	light.hit()
	light.step(0.2)
	light.reset()
	assert_eq(light.level, 0.0)
	light.step(0.2)
	assert_eq(light.level, 0.0, "reset stops rising")


func test_envelope_rises_and_falls_slowly() -> void:
	assert_eq(StageLight.envelope(0.0, 0.45), 0.0)
	assert_near(StageLight.envelope(0.25, 0.45), 0.5, "half way up", 0.01)
	assert_eq(StageLight.effect_seconds(0.45), 1.0)
	assert_eq(StageLight.envelope(1.0, 0.45), 0.0)
	assert_near(StageLight.envelope(0.75, 0.45), 0.5, "half way down", 0.01)
	assert_eq(StageLight.envelope(0.5, 0.45), 1.0, "holds")


func test_observer_fill() -> void:
	assert_eq(StageLight.observer_fill(0, 4), 0.0)
	assert_eq(StageLight.observer_fill(2, 4), 0.5)
	assert_eq(StageLight.observer_fill(9, 4), 1.0, "too many stays clamped at full; the cell, not the fill, keeps it calm")
	assert_eq(StageLight.observer_fill(0, 0), 1.0)


func test_reflection_rule() -> void:
	assert_true(StageLight.reflection_shown(false, false, false, 40.0, 64.0))
	assert_false(StageLight.reflection_shown(true, false, false, 400.0, 64.0))
	assert_false(StageLight.reflection_shown(false, true, false, 400.0, 64.0))
	assert_false(StageLight.reflection_shown(false, false, true, 400.0, 64.0))
	assert_false(StageLight.reflection_shown(false, false, false, 31.0, 64.0))


func test_fade_out_only_gets_weaker() -> void:
	var light: StageLight = StageLight.new()
	light.hit()
	light.step(0.3)
	var before: float = light.level
	light.fade_out()
	light.step(0.05)
	assert_true(light.level < before and light.level > 0.0, "falls from where it is")


func test_breath_period_and_range() -> void:
	assert_near(StageLight.breath(0.0), 0.0, "starts at 0", 0.0001)
	assert_near(StageLight.breath(3.0), 1.0, "peak at half the period", 0.0001)
	assert_near(StageLight.breath(6.0), 0.0, "back at 0 after 6 s", 0.0001)
	assert_near(StageLight.breath(1.7), StageLight.breath(7.7), "period 6 s", 0.0001)
	for i: int in 61:
		var b: float = StageLight.breath(i * 0.1)
		assert_true(b >= 0.0 and b <= 1.0, "within 0..1")


func test_particle_rings_keep_the_minimum_ease() -> void:
	# Spec 15.33: a ring rises from dark to its peak inside a turn, and comes
	# in on a new bead, over at least LIGHT_EASE_MIN (the quickest turn is the
	# Excited one).
	for state: int in [GameTypes.ParticleState.DRIFTING, GameTypes.ParticleState.EXCITED, GameTypes.ParticleState.DENSE]:
		assert_true(ParticleRings.rise_seconds(state) >= UiStyle.LIGHT_EASE_MIN, "state %d rises over %.2f s" % [state, ParticleRings.rise_seconds(state)])
	assert_true(ParticleRings.BIRTH_SECONDS >= UiStyle.LIGHT_EASE_MIN, "a new bead's rings come in over the minimum ease")
	assert_near(ParticleRings.alpha(0.3, 0.0), 0.0, "and start dark")


## A held light (the Observer's forecast ghost, GridCell FORECAST): toward()
## rises over RISE_SECONDS while on, holds full, falls over FALL_SECONDS
## while off, and no frame rate makes it faster.
func test_toward_holds_rises_and_falls() -> void:
	assert_near(StageLight.toward(0.0, true, 0.25), 0.5, "half way up after 0.25 s", 0.0001)
	assert_near(StageLight.toward(0.0, true, 0.5), 1.0, "full after 0.5 s", 0.0001)
	assert_eq(StageLight.toward(1.0, true, 5.0), 1.0, "held full while on")
	assert_near(StageLight.toward(1.0, false, 0.4), 0.5, "half way down after 0.4 s", 0.0001)
	assert_eq(StageLight.toward(1.0, false, 0.8), 0.0, "dark after 0.8 s")
	assert_eq(StageLight.toward(0.0, false, 1.0), 0.0, "stays dark while off")
	assert_eq(StageLight.toward(0.3, true, 0.0), 0.3, "no time, no change")
	assert_eq(StageLight.toward(0.3, true, -1.0), 0.3, "nor a negative step")
	for dt: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0, 0.3]:
		var level: float = 0.0
		var t: float = 0.0
		while level < 1.0 and t < 3.0:
			level = StageLight.toward(level, true, dt)
			t += dt
		assert_true(t >= StageLight.RISE_SECONDS - dt - 0.0001, "the rise takes at least RISE_SECONDS at dt %f (%.3f)" % [dt, t])
		assert_true(t >= UiStyle.LIGHT_EASE_MIN - dt - 0.0001, "and the minimum ease at dt %f" % dt)
		t = 0.0
		while level > 0.0 and t < 3.0:
			level = StageLight.toward(level, false, dt)
			t += dt
		assert_true(t >= StageLight.FALL_SECONDS - dt - 0.0001, "the fall takes at least FALL_SECONDS at dt %f (%.3f)" % [dt, t])
