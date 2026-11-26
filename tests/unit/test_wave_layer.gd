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


## A plan of `count` hand-made fronts: front i crests at `first` + i x `gap`,
## goes right along row i (rows `row_gap` apart) at `speed`, `length` long.
func _hand_plan(count: int, first: float, gap: float, row_gap: float, length: float, speed: float = LookWave.WAVE_SPEED) -> ReplayLightPlan:
	var plan: ReplayLightPlan = ReplayLightPlan.new()
	for i: int in count:
		plan.fronts.append({
			"key": "%d:0/1,0" % i, "kind": i % 4, "origin": Vector2(0.5, 0.5 + float(i) * row_gap),
			"dir": Vector2(1.0, 0.0), "t_crest": first + float(i) * gap, "length": length, "speed": speed,
		})
	return plan


## T5 review, finding 2: with more fronts alive than slots, a front that
## found no slot when it started is never drawn later (no pop-in at its
## peak), and a drawn front keeps its slot until it ends.
func test_a_front_left_out_never_pops_in() -> void:
	var layer: WaveLayer = WaveLayer.new()
	layer.size = Vector2(12.0 * 64.0, 14.0 * 64.0)
	tree.root.add_child(layer)
	layer.grid_size = Vector2i(12, 14)
	# 14 fronts, 0.05 s apart, each alive ~2.5 s: far more than 8 at once.
	layer.show_plan(_hand_plan(14, 1.0, 0.05, 1.0, 11.5))
	var now: float = 0.0
	var drawn: Dictionary = {}
	var ended: Dictionary = {}
	var most: int = 0
	while now < 6.0:
		now += DT
		layer.advance(now)
		var this_frame: Dictionary = {}
		for front: Dictionary in layer.fronts_now():
			var key: String = front["key"]
			this_frame[key] = true
			assert_false(ended.has(key), "front %s is not drawn again after it left" % key)
			if not drawn.has(key):
				assert_true(now - ReplayLightPlan.front_start(front) <= WaveLayer.ADMIT_SECONDS + 0.0001,
					"front %s first drawn %.3f s after its start, still dark" % [key, now - ReplayLightPlan.front_start(front)])
			drawn[key] = true
		for key: String in drawn:
			if not this_frame.has(key) and not ended.has(key):
				ended[key] = now
		most = maxi(most, layer.fronts_now().size())
	assert_eq(most, LookWave.WAVE_SLOTS, "every slot was used")
	assert_true(drawn.size() < 14, "some fronts were left out (%d drawn)" % drawn.size())
	for key: String in ended:
		var i: int = int(key.get_slice(":", 0))
		var front_end: float = 1.0 + float(i) * 0.05 + 11.5 / LookWave.WAVE_SPEED + LookWave.WAVE_FALL
		assert_true(float(ended[key]) >= front_end - DT - 0.0001, "front %s kept its slot to its end (%.3f < %.3f)" % [key, float(ended[key]), front_end])
	layer.free()


## Finding 2, rebuilt fronts: fronts of another speed (a rebuild) do not take
## a slot from a front being drawn.
func test_a_faster_front_takes_no_drawn_slot() -> void:
	var layer: WaveLayer = WaveLayer.new()
	layer.size = Vector2(12.0 * 64.0, 16.0 * 64.0)
	tree.root.add_child(layer)
	layer.grid_size = Vector2i(12, 16)
	# The rebuilt fronts come first in the plan's list (as a rebuild may
	# order them) but start after the slow fronts are drawn.
	var plan: ReplayLightPlan = _hand_plan(4, 1.4, 0.01, 1.0, 11.5, LookWave.WAVE_SPEED * 4.0)
	for front: Dictionary in plan.fronts:
		front["key"] = "fast " + String(front["key"])
		front["origin"] = (front["origin"] as Vector2) + Vector2(0.0, 8.0)
	var slow: ReplayLightPlan = _hand_plan(8, 1.0, 0.02, 1.0, 11.5)
	plan.fronts.append_array(slow.fronts)
	layer.show_plan(plan)
	var now: float = 0.0
	var first: Array = []
	while now < 3.0:
		now += DT
		layer.advance(now)
		var keys: Array = []
		for front: Dictionary in layer.fronts_now():
			keys.append(front["key"])
		if first.is_empty() and keys.size() == 8:
			first = keys.duplicate()
		if not first.is_empty() and now < 1.0 + 11.5 / LookWave.WAVE_SPEED:
			for key: String in first:
				assert_true(keys.has(key), "front %s keeps its slot at %.2f s" % [key, now])
	assert_eq(first.size(), 8, "the slow fronts filled the slots")
	layer.free()


## Finding 6: with nothing alive the layer stops redrawing.
func test_idle_layer_does_no_work() -> void:
	var layer: WaveLayer = WaveLayer.new()
	layer.size = Vector2(320.0, 256.0)
	tree.root.add_child(layer)
	var now: float = 0.0
	for i: int in 30:
		now += DT
		layer.advance(now)
	assert_true(layer.is_idle(), "idle before any plan")
	assert_eq(layer.bands_redraws(), 0, "no redraw before any plan")
	layer.show_plan(_hand_plan(2, now + 1.0, 0.1, 1.0, 4.0))
	assert_false(layer.is_idle())
	while now < 10.0:
		now += DT
		layer.advance(now)
	assert_true(layer.is_idle(), "idle again once every front ended")
	var after: int = layer.bands_redraws()
	for i: int in 60:
		now += DT
		layer.advance(now)
	assert_eq(layer.bands_redraws(), after, "no redraw while idle")
	layer.free()


## Finding 5: the bands' shares are the capped sum's (as before), and fronts
## far apart cost no extra evaluations.
func test_band_shares_are_exact_and_cheap() -> void:
	var layer: WaveLayer = WaveLayer.new()
	layer.size = Vector2(8.0 * 64.0, 8.0 * 64.0)
	tree.root.add_child(layer)
	layer.grid_size = Vector2i(8, 8)
	# Two crossing fronts and one far away: right along row 0, down column 0.
	var plan: ReplayLightPlan = _hand_plan(1, 1.0, 0.0, 1.0, 7.5)
	plan.fronts.append({"key": "down", "kind": 1, "origin": Vector2(0.5, 0.5), "dir": Vector2(0.0, 1.0), "t_crest": 1.05, "length": 7.5, "speed": LookWave.WAVE_SPEED})
	plan.fronts.append({"key": "far", "kind": 2, "origin": Vector2(7.5, 7.5), "dir": Vector2(-1.0, 0.0), "t_crest": 1.0, "length": 3.0, "speed": LookWave.WAVE_SPEED})
	layer.show_plan(plan)
	var now: float = 0.0
	while now < 1.1:
		now += DT
		layer.advance(now)
	var fronts: Array[Dictionary] = layer.fronts_now()
	assert_eq(fronts.size(), 3, "three fronts alive")
	for index: int in fronts.size():
		for point: Vector2 in [Vector2(0.6, 0.6), Vector2(1.0, 0.7), Vector2(0.7, 1.4), Vector2(6.5, 7.5), Vector2(2.0, 0.5)]:
			var own: float = ReplayLightPlan.front_value(fronts[index], point, now)
			var sum: float = 0.0
			for front: Dictionary in fronts:
				sum += ReplayLightPlan.front_value(front, point, now)
			var want: float = own * LookWave.soft_cap(sum) / sum if own > 0.0 else 0.0
			assert_near(layer.band_share(index, point), want, "share of %s at %s" % [fronts[index]["key"], point], 0.0001)
	var before: int = layer.share_evaluations()
	var far: int = -1
	for index: int in fronts.size():
		if fronts[index]["key"] == "far":
			far = index
	layer.band_share(far, Vector2(6.5, 7.5))
	assert_eq(layer.share_evaluations(), before, "the far front adds no other front's evaluation")
	layer.free()
