extends "res://tests/test_base.gd"
## WaveLayer (src/ui/look/wave_layer.gd, look port T5): the board's forward
## waves. Its gain and cap are the controller's (0.2 linear per front, a soft
## cap of 1.2), its colours have no red, it shows nothing under reduced motion
## or in high contrast, and a fade_out() lets the light fall, never cut.

const WaveLayer := preload("res://src/ui/look/wave_layer.gd")
const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const LookWave := preload("res://src/ui/look/look_wave.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const DT: float = 1.0 / 60.0


func _plan() -> ReplayLightPlan:
	var sample: LookWave = LookWave.build()
	assert_true(sample.is_ok(), "the sample level plays")
	return ReplayLightPlan.build(sample.result, 0.35, Vector2i(LookWave.COLS, LookWave.ROWS), false, 0.0)


func test_gain_and_cap_are_the_controllers() -> void:
	assert_near(WaveLayer.WAVE_GAIN, 0.2, "one front's peak is 0.2 linear light")
	assert_near(LookWave.OVERLAP_CAP, 1.2, "fronts that meet are capped at 1.2 x one peak")
	assert_true(WaveLayer.BAND_GAIN <= 0.25, "the Light bands stay as soft")


func test_wave_colours_have_no_red() -> void:
	var colours: Array[Color] = LookWave.WAVE_COLORS.duplicate()
	colours.append(LookWave.WAVE_PRISM_B)
	var refused: Color = UiStyle.color(&"board.refused")
	for colour: Color in colours:
		var hue: float = colour.h * 360.0
		assert_true(colour.s < 0.25 or (hue > 25.0 and hue < 335.0), "hue %.0f is not red" % hue)
		assert_true(absf(colour.h - refused.h) * 360.0 > 20.0 or colour.s < 0.25,
			"the refused edge is the only red on the board")


func test_no_wave_under_reduced_motion_or_in_high_contrast() -> void:
	assert_eq(WaveLayer.wanted_gates(LookLevel.REDUCED), Vector2.ZERO)
	assert_eq(WaveLayer.wanted_gates(LookLevel.CONTRAST), Vector2.ZERO)
	assert_eq(WaveLayer.wanted_gates(LookLevel.FULL), Vector2(1.0, 0.0), "the shader at Full")
	assert_eq(WaveLayer.wanted_gates(LookLevel.LIGHT), Vector2(0.0, 1.0), "the bands at Light")


func test_a_plan_lights_capped_and_fades_out_slowly() -> void:
	var want: Vector2 = WaveLayer.wanted_gates(LookLevel.of_settings(ThemePalette.settings()))
	var layer: WaveLayer = WaveLayer.new()
	layer.size = Vector2(5.0 * 64.0, 4.0 * 64.0)
	tree.root.add_child(layer)
	layer.grid_size = Vector2i(LookWave.COLS, LookWave.ROWS)
	var plan: ReplayLightPlan = _plan()
	layer.show_plan(plan)
	var now: float = 0.0
	var brightest: float = 0.0
	while layer.lit_fronts() == 0 and now < 5.0:
		now += DT
		layer.advance(now)
	if want == Vector2.ZERO:
		assert_eq(layer.lit_fronts(), 0, "nothing shows in this look")
		layer.free()
		return
	assert_true(layer.lit_fronts() > 0, "a front lights by %.2f s" % now)
	for i: int in 30:
		now += DT
		layer.advance(now)
		for front: Dictionary in layer.fronts_now():
			var point: Vector2 = (front["origin"] as Vector2) + (front["dir"] as Vector2) * 0.5
			brightest = maxf(brightest, layer.brightness_at(point))
	assert_true(brightest > 0.1, "lit (%.2f)" % brightest)
	assert_true(brightest <= LookWave.OVERLAP_CAP + 0.0001, "capped (%.2f)" % brightest)
	assert_true(layer.fronts_now().size() <= LookWave.WAVE_SLOTS, "at most the shader's slots")
	layer.fade_out()
	var last: float = layer.wave_gate()
	var fell: float = 0.0
	while layer.wave_gate() > 0.0 and fell < 3.0:
		now += DT
		fell += DT
		layer.advance(now)
		assert_true(last - layer.wave_gate() <= DT / StageLight.FALL_SECONDS + 0.0001, "falls over 0.8 s, never cut")
		last = layer.wave_gate()
	assert_true(fell >= StageLight.FALL_SECONDS - DT, "it took %.2f s" % fell)
	now += DT
	layer.advance(now)
	assert_eq(layer.lit_fronts(), 0, "dark after the fade")
	assert_false(layer.shader_drawn(), "the shader rect is hidden")
	layer.free()


func test_the_layer_takes_no_input() -> void:
	var layer: WaveLayer = WaveLayer.new()
	assert_eq(layer.name, &"WaveLayer")
	assert_eq(layer.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(layer.focus_mode, Control.FOCUS_NONE)
	layer.free()
