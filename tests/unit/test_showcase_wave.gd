extends "res://tests/test_base.gd"
## The look showcase's sample pulse (screens/look_showcase/showcase_wave.gd):
## the real rules, the operators' light in sync with the arrivals, and the
## forward waves' timing, shape and safety.

const ShowcaseWave := preload("res://screens/look_showcase/showcase_wave.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const SampleBoard := preload("res://screens/look_showcase/sample_board.gd")

## Time step of the dense samples (seconds).
const DT: float = 1.0 / 240.0


func _plan() -> ShowcaseWave:
	var plan: ShowcaseWave = ShowcaseWave.build()
	assert_true(plan.is_ok(), "the sample level plays: %s" % ", ".join(plan.problems))
	return plan


func test_sample_level_resolves_and_wins() -> void:
	var plan: ShowcaseWave = _plan()
	assert_eq(plan.outcome, &"win", "one pulse fills the Observer")
	assert_eq(plan.delivered_at(plan.duration), ShowcaseWave.REQUIRED)
	assert_true(plan.collects.size() >= 1, "at least one particle reaches the Observer")


func test_every_operator_acts() -> void:
	var plan: ShowcaseWave = _plan()
	var acted: Dictionary = {}
	for operation: Dictionary in plan.operations:
		if operation["kind"] != GameTypes.KIND_PASS:
			acted[operation["op"]] = operation["kind"]
	for kind: int in [ADDER, SUBTRACTOR, MULTIPLIER, DIVIDER]:
		assert_true(acted.has(kind), "operator %d acts on a particle" % kind)
	assert_eq(acted.get(ADDER), GameTypes.KIND_MERGE, "Kin merges")
	assert_eq(acted.get(SUBTRACTOR), GameTypes.KIND_REFINE, "Tide refines")
	assert_eq(acted.get(MULTIPLIER), GameTypes.KIND_DUPLICATE, "Echo copies")
	assert_eq(acted.get(DIVIDER), GameTypes.KIND_FRAGMENT, "Prism splits")


func test_prism_changes_a_type_and_echo_copies() -> void:
	var plan: ShowcaseWave = _plan()
	var types: Dictionary = {}
	var echo_outputs: int = 0
	for operation: Dictionary in plan.operations:
		var outputs: Array = operation["outputs"]
		if operation["op"] == DIVIDER:
			for snapshot: Dictionary in outputs:
				types[snapshot["type"]] = true
		if operation["op"] == MULTIPLIER:
			echo_outputs += outputs.size()
	assert_true(types.has(RED) and types.has(BLUE), "Prism gives Amplitude and Frequency")
	assert_eq(echo_outputs, 4, "Echo copies both fragments")


func test_pieces_follow_the_log() -> void:
	var plan: ShowcaseWave = _plan()
	# every collected particle is drawn arriving on the Observer's cell
	var on_observer: int = 0
	for piece: Dictionary in plan.pieces:
		var points: PackedVector2Array = piece["points"]
		var last: Vector2 = points[points.size() - 1]
		if Vector2i(last.floor()) == ShowcaseWave.OBSERVER_CELL:
			on_observer += 1
	assert_eq(on_observer, plan.collects.size())
	# a Frequency particle (made by Prism) is on screen at some moment
	var blue_seen: bool = false
	var t: float = 0.0
	while t < plan.duration:
		for shown: Dictionary in plan.pieces_at(t, false):
			if shown["type"] == BLUE:
				blue_seen = true
		t += 0.05
	assert_true(blue_seen)


func test_light_peaks_at_each_arrival() -> void:
	var plan: ShowcaseWave = _plan()
	assert_eq(plan.operations.size(), 4)
	for operation: Dictionary in plan.operations:
		var kind: int = operation["op"]
		var arrival: float = operation["time"]
		var best_t: float = -1.0
		var best: float = -1.0
		var t: float = arrival - 1.0
		while t < arrival + 1.0:
			var level: float = plan.light_level(kind, t)
			if level > best:
				best = level
				best_t = t
			t += DT
		assert_near(best, 1.0, "operator %d reaches full" % kind, 0.01)
		assert_near(best_t, arrival, "operator %d peaks when the particle arrives" % kind, DT * 1.01)
		# it rises over the stage light's rise time, not faster
		assert_near(plan.light_level(kind, arrival - StageLight.RISE_SECONDS), 0.0, "rise starts 0.5 s before", 0.001)
		assert_near(plan.light_level(kind, arrival - StageLight.RISE_SECONDS * 0.5), 0.5, "", 0.001)
		assert_near(plan.light_level(kind, arrival + StageLight.FALL_SECONDS * 0.5), 0.5, "", 0.001)


func test_one_front_per_output_direction() -> void:
	var plan: ShowcaseWave = _plan()
	for i: int in plan.operations.size():
		var operation: Dictionary = plan.operations[i]
		var dirs: Array[Vector2i] = operation["out_dirs"]
		var expected: int = dirs.size() if not dirs.is_empty() else (operation["in_dirs"] as Array).size()
		var count: int = 0
		var seen: Dictionary = {}
		for front: Dictionary in plan.fronts:
			if front["operation"] == i:
				count += 1
				seen[front["dir"]] = true
				assert_true(dirs.has(Vector2i(front["dir"])), "a front goes where a particle goes")
				assert_near(front["t_crest"], operation["time"], "the crest leaves at the arrival")
		assert_eq(count, expected, "operation %d" % i)
		assert_eq(seen.size(), count, "no two fronts the same way")


func test_front_reaches_the_edge_then_ends() -> void:
	var plan: ShowcaseWave = _plan()
	for front: Dictionary in plan.fronts:
		var length: float = front["length"]
		var origin: Vector2 = front["origin"]
		var dir: Vector2 = front["dir"]
		var edge: Vector2 = origin + dir * length
		assert_true(edge.x <= 0.0001 or edge.y <= 0.0001 or edge.x >= ShowcaseWave.COLS - 0.0001 or edge.y >= ShowcaseWave.ROWS - 0.0001,
			"the front's way ends on the board's edge")
		var at_edge: float = float(front["t_crest"]) + length / ShowcaseWave.WAVE_SPEED
		assert_near(ShowcaseWave.crest_distance(front, at_edge), length, "the crest reaches the edge")
		assert_true(ShowcaseWave.front_alive(front, at_edge), "alive when its crest is at the edge")
		var end: float = ShowcaseWave.front_end(front)
		assert_false(ShowcaseWave.front_alive(front, end + 0.001), "gone after its end")
		# it is not cut: by its end it is dark everywhere on its line
		var lit_late: float = 0.0
		var d: float = -0.5
		while d < length:
			lit_late = maxf(lit_late, ShowcaseWave.front_value(front, origin + dir * d, end - 0.001))
			d += 0.05
		assert_true(lit_late < 0.01, "dark at its end (%.4f)" % lit_late)
		# and it ends softly: next to the edge it is far below its peak
		var near_edge: float = 0.0
		var t: float = ShowcaseWave.front_start(front)
		while t < end:
			near_edge = maxf(near_edge, ShowcaseWave.front_value(front, origin + dir * (length - 0.05), t))
			t += DT
		assert_true(near_edge < 0.05, "soft at the edge (%.4f)" % near_edge)


## The worst rise and fall at a point: for every local peak, the time from the
## last sample at or under 5 % of it, and to the first one after it.
func _ease_times(plan: ShowcaseWave, point: Vector2, t0: float, t1: float, dt: float) -> Vector2:
	var values: PackedFloat32Array = PackedFloat32Array()
	var t: float = t0
	while t <= t1:
		values.append(plan.brightness(point, t, false, false))
		t += dt
	var worst_rise: float = INF
	var worst_fall: float = INF
	for i: int in range(1, values.size() - 1):
		var peak: float = values[i]
		if peak < 0.002 or peak < values[i - 1] or peak < values[i + 1]:
			continue
		var dark: float = ShowcaseWave.DARK_SHARE * peak
		var j: int = i
		while j > 0 and values[j] > dark:
			j -= 1
		if values[j] <= dark:
			worst_rise = minf(worst_rise, float(i - j) * dt)
		var k: int = i
		while k < values.size() - 1 and values[k] > dark:
			k += 1
		if values[k] <= dark:
			worst_fall = minf(worst_fall, float(k - i) * dt)
	return Vector2(worst_rise, worst_fall)


func test_no_point_lights_faster_than_the_ease_minimum() -> void:
	var plan: ShowcaseWave = _plan()
	var t0: float = -0.2
	var t1: float = plan.duration + 0.2
	var worst: Vector2 = Vector2(INF, INF)
	var x: float = 0.05
	while x < ShowcaseWave.COLS:
		var y: float = 0.05
		while y < ShowcaseWave.ROWS:
			var times: Vector2 = _ease_times(plan, Vector2(x, y), t0, t1, 1.0 / 120.0)
			worst = Vector2(minf(worst.x, times.x), minf(worst.y, times.y))
			y += 0.25
		x += 0.25
	# denser, along every front's own line (where its peak is)
	for front: Dictionary in plan.fronts:
		var d: float = -0.4
		while d < float(front["length"]):
			var point: Vector2 = (front["origin"] as Vector2) + (front["dir"] as Vector2) * d
			var times: Vector2 = _ease_times(plan, point, t0, t1, DT)
			worst = Vector2(minf(worst.x, times.x), minf(worst.y, times.y))
			d += 0.1
	assert_true(worst.x < INF, "a rise was measured")
	assert_true(worst.x >= UiStyle.LIGHT_EASE_MIN, "dark to peak in %.3f s" % worst.x)
	assert_true(worst.y >= UiStyle.LIGHT_EASE_MIN, "peak to dark in %.3f s" % worst.y)


func test_overlap_cap_holds_with_every_front_on_one_point() -> void:
	var front: Dictionary = {"origin": Vector2(0.5, 0.5), "dir": Vector2(1, 0), "t_crest": 0.0, "length": 4.5, "kind": 0, "operation": 0}
	var plan: ShowcaseWave = ShowcaseWave.new()
	for i: int in ShowcaseWave.WAVE_SLOTS:
		plan.fronts.append(front.duplicate())
	var at: Vector2 = Vector2(1.5, 0.5)
	var crest_time: float = 1.0 / ShowcaseWave.WAVE_SPEED
	var single: float = ShowcaseWave.front_value(front, at, crest_time)
	assert_true(single > 0.9, "one front is near full at its crest (%.3f)" % single)
	var all: float = plan.brightness(at, crest_time, false, false)
	assert_true(all <= ShowcaseWave.OVERLAP_CAP, "8 fronts on one point: %.3f" % all)
	assert_true(all > single, "the cap is soft: more fronts still add a little")
	assert_near(ShowcaseWave.soft_cap(0.5), 0.5, "under the knee it is the sum")
	assert_true(ShowcaseWave.soft_cap(1000.0) <= ShowcaseWave.OVERLAP_CAP)
	var previous: float = 0.0
	var sum: float = 0.0
	while sum < 10.0:
		var capped: float = ShowcaseWave.soft_cap(sum)
		assert_true(capped >= previous - 0.000001, "the cap never goes down as light is added")
		previous = capped
		sum += 0.05


func test_reduced_motion_and_high_contrast_show_no_wave() -> void:
	var plan: ShowcaseWave = _plan()
	assert_false(ShowcaseWave.wave_shown(true, false))
	assert_false(ShowcaseWave.wave_shown(false, true))
	assert_true(ShowcaseWave.wave_shown(false, false))
	var lit: float = 0.0
	for front: Dictionary in plan.fronts:
		var t: float = float(front["t_crest"]) + 0.2
		var point: Vector2 = (front["origin"] as Vector2) + (front["dir"] as Vector2) * 0.9
		assert_true(plan.brightness(point, t, false, false) > 0.1, "lit in the full look")
		lit = maxf(lit, plan.brightness(point, t, true, false))
		lit = maxf(lit, plan.brightness(point, t, false, true))
	assert_eq(lit, 0.0)


func test_wave_colours_have_no_red() -> void:
	var colours: Array[Color] = ShowcaseWave.WAVE_COLORS.duplicate()
	colours.append(ShowcaseWave.WAVE_PRISM_B)
	for colour: Color in colours:
		var hue: float = colour.h * 360.0
		assert_true(colour.s < 0.25 or (hue > 25.0 and hue < 335.0), "hue %.0f is not red" % hue)


## The output pieces of an operation: made at its time from its outputs.
func _outputs_of(plan: ShowcaseWave, operation: Dictionary) -> Array[Dictionary]:
	var ids: Dictionary = {}
	for snapshot: Dictionary in operation["outputs"]:
		ids[snapshot["id"]] = true
	var out: Array[Dictionary] = []
	for piece: Dictionary in plan.pieces:
		if ids.has(piece["id"]) and absf(float(piece["start"]) - float(operation["time"])) < 0.0001:
			out.append(piece)
	return out


func test_fronts_lead_their_particles() -> void:
	var plan: ShowcaseWave = _plan()
	assert_true(ShowcaseWave.WAVE_SPEED >= 4.0 and ShowcaseWave.WAVE_SPEED <= 6.0)
	# the crest is faster than any particle it is sent with, Excited ones too
	var fastest: float = float(GameTypes.speed_for_state(GameTypes.ParticleState.EXCITED)) / ShowcaseWave.STEP_SECONDS
	assert_true(ShowcaseWave.WAVE_SPEED >= fastest, "%.2f cells/s against an Excited %.2f" % [ShowcaseWave.WAVE_SPEED, fastest])
	# and on every key of every output the crest is at or ahead of it
	var checked: int = 0
	for i: int in plan.operations.size():
		var operation: Dictionary = plan.operations[i]
		for piece: Dictionary in _outputs_of(plan, operation):
			var front: Dictionary = {}
			for candidate: Dictionary in plan.fronts:
				if candidate["operation"] == i and Vector2i(candidate["dir"]) == Vector2i(piece["dir"]):
					front = candidate
			assert_false(front.is_empty(), "a front goes the way of particle %d" % piece["id"])
			if front.is_empty():
				continue
			var times: PackedFloat32Array = piece["times"]
			var points: PackedVector2Array = piece["points"]
			for k: int in times.size():
				var along: float = (points[k] - (front["origin"] as Vector2)).dot(front["dir"] as Vector2)
				assert_true(ShowcaseWave.crest_distance(front, times[k]) >= along - 0.0001,
					"operation %d: the crest leads particle %d at %.3f s" % [i, piece["id"], times[k]])
				checked += 1
	assert_true(checked > 8, "keys checked: %d" % checked)
	# the soft leading edge, measured: from 5 % of the peak to the peak it is
	# at least v x 0.5 cells long
	var tau: float = 0.0
	while ShowcaseWave.envelope(tau) > ShowcaseWave.DARK_SHARE:
		tau -= 0.0005
	assert_true(-tau * ShowcaseWave.WAVE_SPEED >= ShowcaseWave.WAVE_SPEED * UiStyle.LIGHT_EASE_MIN,
		"leading edge %.2f cells" % (-tau * ShowcaseWave.WAVE_SPEED))


func test_stepped_outputs_stand_apart() -> void:
	var plan: ShowcaseWave = _plan()
	var splits: int = 0
	for operation: Dictionary in plan.operations:
		var outputs: Array[Dictionary] = _outputs_of(plan, operation)
		assert_eq(outputs.size(), (operation["outputs"] as Array).size())
		if outputs.size() < 2:
			continue
		splits += 1
		var time: float = operation["time"]
		var centre: Vector2 = ShowcaseWave.centre(operation["pos"])
		for a: int in outputs.size():
			# the full view is unchanged: they leave from the centre together
			assert_eq(ShowcaseWave.position(outputs[a], time, false), centre)
			var at: Vector2 = ShowcaseWave.position(outputs[a], time + 0.01, true)
			assert_eq(Vector2i(at.floor()), operation["pos"] as Vector2i, "a waiting output stays on its operator's cell")
			for b: int in range(a + 1, outputs.size()):
				var other: Vector2 = ShowcaseWave.position(outputs[b], time + 0.01, true)
				assert_true(at.distance_to(other) >= ShowcaseWave.STACK_GAP * 0.99,
					"op %d: outputs %d and %d apart under reduced motion (%.3f)" % [operation["op"], a, b, at.distance_to(other)])
		# and what pieces_at() shows is as many particles, all apart
		var shown: Array[Dictionary] = plan.pieces_at(time + 0.01, true)
		var on_cell: int = 0
		for piece: Dictionary in shown:
			if Vector2i((piece["at"] as Vector2).floor()) == operation["pos"]:
				on_cell += 1
		assert_eq(on_cell, outputs.size())
	assert_eq(splits, 2, "Prism and Echo make more than one particle")


func test_stepped_particles_rest_on_the_observer() -> void:
	var plan: ShowcaseWave = _plan()
	var last: float = 0.0
	for entry: Dictionary in plan.collects:
		last = maxf(last, entry["time"])
	var on_observer: int = 0
	for piece: Dictionary in plan.pieces_at(last + 0.1, true):
		if Vector2i((piece["at"] as Vector2).floor()) == ShowcaseWave.OBSERVER_CELL:
			on_observer += 1
	assert_eq(on_observer, plan.collects.size(), "the collected particles are seen on the Observer")
	assert_eq(plan.pieces_at(last + ShowcaseWave.APPEAR_SECONDS + 0.01, true).size(), 0, "then they go")


func test_fill_pieces_reuses_its_dictionaries() -> void:
	var plan: ShowcaseWave = _plan()
	var out: Array[Dictionary] = []
	plan.fill_pieces(4.1, false, out)
	assert_eq(out.size(), 4)
	var first: Dictionary = out[0]
	plan.fill_pieces(4.12, false, out)
	assert_true(is_same(out[0], first), "the same dictionary, refilled")
	assert_eq(out, plan.pieces_at(4.12, false))
	var fronts: Array[Dictionary] = []
	plan.fill_active_fronts(2.9, fronts)
	assert_eq(fronts, plan.active_fronts(2.9))
	assert_eq(plan.any_front_alive(2.9), not fronts.is_empty())
	assert_false(plan.any_front_alive(plan.duration + 0.01))


# ----------------------------------------------------------------------------
# The sample board drives its pills, particles and fronts from the plan
# ----------------------------------------------------------------------------

func _board() -> Control:
	var board: Control = SampleBoard.new()
	board.auto_demo = false
	board.full = false
	return board


func test_board_lights_peak_at_each_arrival() -> void:
	var plan: ShowcaseWave = _plan()
	var board: Control = _board()
	board.pulse()
	var steps: int = 0
	var peaks: Dictionary = {}
	while board.pulse_time() >= 0.0 and steps < 4000:
		board.step(DT)
		steps += 1
		for kind: int in ShowcaseWave.OP_CELLS.size():
			var want: float = plan.light_level(kind, board.pulse_time())
			if want >= 0.999:
				peaks[kind] = board.light_level(kind)
	for kind: int in ShowcaseWave.OP_CELLS.size():
		assert_true(peaks.has(kind), "operator %d is lit at its arrival" % kind)
		assert_true(float(peaks.get(kind, 0.0)) >= 0.99, "operator %d peaks with its particle" % kind)
	board.free()


func test_board_shows_the_plans_particles_and_fronts() -> void:
	var plan: ShowcaseWave = _plan()
	var board: Control = _board()
	board.pulse_hold = 2.9
	board.pulse()
	for i: int in 800:
		board.step(DT)
	assert_near(board.pulse_time(), 2.9, "a held pulse stands at its moment")
	assert_eq(board.lit_fronts(), plan.active_fronts(2.9).size(), "the fronts of that moment are lit")
	assert_true(board.lit_fronts() >= 1)
	board.reduced = true
	board.modes_changed()
	for i: int in 400:
		board.step(DT)
	assert_eq(board.lit_fronts(), 0, "no wave under reduced motion")
	board.free()


func test_board_pulse_fills_the_observer_once() -> void:
	var board: Control = _board()
	board.pulse()
	var steps: int = 0
	while board.pulse_time() >= 0.0 and steps < 4000:
		board.step(DT)
		steps += 1
	assert_true(board.pulse_time() < 0.0, "the pulse ends")
	assert_eq(board.delivered(), ShowcaseWave.REQUIRED, "the Observer is full")
	board.free()


## Steps a held board to its moment (and the gates fully open).
func _hold_board(at: float, full: bool) -> Control:
	var board: Control = _board()
	board.full = full
	board.pulse_hold = at
	board.pulse()
	for i: int in int((at + 1.0) / DT):
		board.step(DT)
	return board


func test_a_live_front_keeps_the_wave_gate_easing() -> void:
	var plan: ShowcaseWave = _plan()
	# 3.45 s: Prism's light is out, Echo's has not begun, Prism's front lives
	var at: float = 3.45
	for kind: int in ShowcaseWave.OP_CELLS.size():
		assert_eq(plan.light_level(kind, at), 0.0, "no operator lit at %.2f s" % at)
	assert_true(plan.any_front_alive(at))
	var board: Control = _hold_board(at, false)
	assert_near(board.wave_gates().y, 1.0, "the bands' gate is open")
	assert_true(board.lit_fronts() >= 1)
	board.reduced = true
	board.modes_changed()
	board.step(DT)
	assert_true(board.wave_gates().y > 0.95, "reduced motion lets the front fall (%.3f)" % board.wave_gates().y)
	for i: int in int(StageLight.FALL_SECONDS / DT) + 2:
		board.step(DT)
	assert_eq(board.wave_gates().y, 0.0, "and it is gone after the fall")
	board.reduced = false
	board.modes_changed()
	board.step(DT)
	assert_true(board.wave_gates().y < 0.05, "turned back on, it rises (%.3f)" % board.wave_gates().y)
	for i: int in int(StageLight.RISE_SECONDS / DT) + 2:
		board.step(DT)
	assert_near(board.wave_gates().y, 1.0, "over the rise time")
	board.free()


func test_held_stress_fronts_keep_the_gate_easing() -> void:
	var board: Control = _board()
	board.wave_stress = true
	for i: int in 300:
		board.step(DT)
	assert_near(board.wave_gates().y, 1.0, "")
	assert_eq(board.lit_fronts(), ShowcaseWave.WAVE_SLOTS)
	board.high_contrast = true
	board.modes_changed()
	board.step(DT)
	assert_true(board.wave_gates().y > 0.95, "high contrast lets the stress fronts fall (%.3f)" % board.wave_gates().y)
	board.free()


func test_changing_the_graphics_level_never_cuts_a_front() -> void:
	var board: Control = _hold_board(2.9, true)
	assert_true(board.wave_shader_drawn(), "the wave shader draws at Full")
	assert_near(board.wave_gates().x, 1.0, "")
	board.full = false
	board.modes_changed()
	board.step(DT)
	assert_true(board.wave_shader_drawn(), "it is still drawn just after the change to Light")
	assert_true(board.wave_gates().x > 0.95, "falling, not cut (%.3f)" % board.wave_gates().x)
	assert_true(board.wave_gates().y < 0.05, "the bands rise (%.3f)" % board.wave_gates().y)
	for i: int in int(StageLight.FALL_SECONDS / DT) + 2:
		board.step(DT)
	assert_false(board.wave_shader_drawn(), "the shader is off once its gate is closed")
	assert_near(board.wave_gates().y, 1.0, "the bands are up")
	board.free()


func test_band_shares_add_up_to_the_capped_light() -> void:
	var plan: ShowcaseWave = _plan()
	# 1.05 s: Kin's front alone, its crest near full; 2.9 s: two fronts
	for at: float in [1.05, 2.9]:
		var board: Control = _hold_board(at, false)
		var count: int = board.front_count()
		assert_eq(count, plan.active_fronts(at).size())
		var worst: float = 0.0
		var x: float = 0.05
		while x < ShowcaseWave.COLS:
			var y: float = 0.05
			while y < ShowcaseWave.ROWS:
				var point: Vector2 = Vector2(x, y)
				var sum: float = 0.0
				for i: int in count:
					sum += board.band_light(i, point)
				worst = maxf(worst, absf(sum - plan.brightness(point, at, false, false)))
				y += 0.1
			x += 0.1
		assert_true(worst < 0.02, "at %.2f s the bands give the capped light (worst %.4f)" % [at, worst])
		board.free()
	# a lone front over the knee is capped as brightness() caps it
	var lone: Control = _hold_board(1.05, false)
	assert_eq(lone.front_count(), 1)
	var front: Dictionary = plan.active_fronts(1.05)[0]
	var crest: Vector2 = (front["origin"] as Vector2) + (front["dir"] as Vector2) * ShowcaseWave.crest_distance(front, 1.05)
	var raw: float = ShowcaseWave.front_value(front, crest, 1.05)
	assert_true(raw > ShowcaseWave.OVERLAP_KNEE, "over the knee (%.3f)" % raw)
	assert_near(lone.band_light(0, crest), ShowcaseWave.soft_cap(raw), "capped", 0.0001)
	assert_true(lone.band_light(0, crest) < raw)
	lone.free()
