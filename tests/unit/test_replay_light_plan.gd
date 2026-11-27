extends "res://tests/test_base.gd"
## ReplayLightPlan (src/systems/replay_light_plan.gd, look port T5): the
## operator lights and forward waves of a replayed turn, timed from the
## TurnResult and the board's step seconds. The turn is the look sample's
## real one (LookWave.build(): Kin, Tide, Prism and Echo all act).

const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const LookWave := preload("res://src/ui/look/look_wave.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GameBoard := preload("res://src/main/game_board.gd")

const DT: float = 1.0 / 240.0
const GRID: Vector2i = Vector2i(LookWave.COLS, LookWave.ROWS)


func _turn() -> TurnResult:
	var sample: LookWave = LookWave.build()
	assert_true(sample.is_ok(), "the sample level plays")
	return sample.result


## The board's model of a replay: step n lands at n x step + MOVE_FRACTION
## x step when it moves, at its start otherwise.
func _board_arrivals(turn: TurnResult, step: float, start: float) -> Array[float]:
	var out: Array[float] = []
	for n: int in turn.steps.size():
		var events: Array = turn.steps[n]
		var moving: bool = false
		for event: Dictionary in events:
			moving = moving or event["t"] == &"move"
		for event: Dictionary in events:
			if event["t"] == &"operate" and ReplayLightPlan.acts(event):
				out.append(start + float(n) * step + (GameBoard.MOVE_FRACTION * step if moving else 0.0))
	return out


## Plays the plan's hits into one StageLight per cell; returns the end of
## each frame in which a cell's light reached full (it peaks within that DT).
func _peaks(plan: ReplayLightPlan, from: float, until: float) -> Dictionary:
	var lights: Dictionary = {}
	var peaks: Dictionary = {}
	var t: float = from
	while t < until:
		t += DT
		for cell: Vector2i in plan.take_due(t):
			if not lights.has(cell):
				lights[cell] = StageLight.new()
			(lights[cell] as StageLight).hit()
		for cell: Vector2i in lights:
			var light: StageLight = lights[cell]
			var was_rising: bool = light._rising
			light.step(DT)
			# Full is reached inside this frame (left-over time starts the fall).
			if was_rising and not light._rising:
				if not peaks.has(cell):
					peaks[cell] = []
				(peaks[cell] as Array).append(t)
	return peaks


func test_constants_match_the_board() -> void:
	assert_eq(ReplayLightPlan.MOVE_FRACTION, GameBoard.MOVE_FRACTION, "the board's slide share")
	assert_eq(ReplayLightPlan.BASE_STEP_SECONDS, GameBoard.STEP_SECONDS, "the board's step at speed 1")


func test_arrivals_follow_the_board_steps() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 10.0)
	var wanted: Array[float] = _board_arrivals(turn, 0.35, 10.0)
	assert_eq(plan.hits.size(), wanted.size(), "one hit per acting operate event")
	var got: Array[float] = []
	for hit: Dictionary in plan.hits:
		got.append(float(hit["arrival"]))
	got.sort()
	wanted.sort()
	for i: int in mini(got.size(), wanted.size()):
		assert_near(got[i], wanted[i], "arrival %d" % i, 0.0001)


func test_light_peaks_at_arrival() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var peaks: Dictionary = _peaks(plan, 0.0, 8.0)
	var checked: int = 0
	for hit: Dictionary in plan.hits:
		var arrival: float = hit["arrival"]
		if arrival < StageLight.RISE_SECONDS:
			continue
		var cell: Vector2i = hit["cell"]
		var best: float = INF
		for at: float in peaks.get(cell, []):
			best = minf(best, absf(at - arrival))
		assert_true(best <= DT + 0.0001, "the light at %s peaks on its arrival %.3f (off by %.4f)" % [cell, arrival, best])
		checked += 1
	assert_true(checked >= 3, "several arrivals checked (%d)" % checked)


func test_no_hit_before_the_pulse_and_none_rises_fast() -> void:
	var turn: TurnResult = _turn()
	var start: float = 3.0
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.1, GRID, false, start)
	for hit: Dictionary in plan.hits:
		var time: float = hit["time"]
		var arrival: float = hit["arrival"]
		assert_true(time >= start, "no hit before the pulse (%.3f)" % time)
		assert_true(time <= arrival, "a hit never comes after its arrival")
		# Either a full rise ends on the arrival, or it starts at the pulse
		# and peaks late; never a rise squeezed under RISE_SECONDS.
		assert_true(is_equal_approx(arrival - time, StageLight.RISE_SECONDS) or is_equal_approx(time, start),
			"rise %.3f s before %.3f" % [arrival - time, arrival])
	assert_true(StageLight.RISE_SECONDS >= UiStyle.LIGHT_EASE_MIN and StageLight.FALL_SECONDS >= UiStyle.LIGHT_EASE_MIN)


func test_speed_change_keeps_arrivals_in_sync() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	# The board at 1.0 s: step 2 (start 0.70), 0.3 / 0.35 through it, not landed.
	var now: float = 1.0
	var step_index: int = 2
	var fraction: float = (now - 0.7) / 0.35
	plan.take_due(now)
	var fast: float = 0.35 / 4.0
	plan.rebuild_from(now, step_index, fraction, false, fast, false)
	var moving: Array[bool] = []
	for events: Array in turn.steps:
		var any: bool = false
		for event: Dictionary in events:
			any = any or event["t"] == &"move"
		moving.append(any)
	var seen: int = 0
	for n: int in range(step_index, turn.steps.size()):
		var events: Array = turn.steps[n]
		var arrival: float = now + (float(n - step_index) - fraction) * fast + (GameBoard.MOVE_FRACTION * fast if moving[n] else 0.0)
		for event: Dictionary in events:
			if event["t"] != &"operate" or not ReplayLightPlan.acts(event):
				continue
			var found: bool = false
			for hit: Dictionary in plan.hits:
				if hit["cell"] == event["pos"] and is_equal_approx(float(hit["arrival"]), maxf(arrival, now)):
					found = true
			for hit: Dictionary in plan.hits:
				if hit["cell"] == event["pos"] and float(hit["arrival"]) > now:
					assert_true(float(hit["time"]) >= now - 0.0001, "a rebuilt hit is never in the past")
			if float(arrival) > now:
				assert_true(found, "step %d at %s arrives at %.3f at 4x" % [n, event["pos"], arrival])
				seen += 1
	assert_true(seen >= 1, "some arrival came after the speed change (%d)" % seen)
	for front: Dictionary in plan.fronts:
		if ReplayLightPlan.front_start(front) > now:
			assert_near(float(front["speed"]), LookWave.WAVE_SPEED * 4.0, "a new front at 4x runs 4x as fast", 0.001)


func test_started_fronts_keep_their_timing() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var now: float = 2.0
	var started: Dictionary = {}
	for front: Dictionary in plan.fronts:
		if ReplayLightPlan.front_start(front) <= now:
			started[front["key"]] = front["t_crest"]
	assert_false(started.is_empty(), "a front has started by 2 s")
	plan.rebuild_from(now, 5, 0.5, false, 0.1, false)
	var keys: Dictionary = {}
	for front: Dictionary in plan.fronts:
		assert_false(keys.has(front["key"]), "no front twice (%s)" % front["key"])
		keys[front["key"]] = true
		if started.has(front["key"]):
			assert_eq(front["t_crest"], started[front["key"]], "a started front never jumps")
	for key: String in started:
		assert_true(keys.has(key), "started front %s kept" % key)


func test_skip_stops_every_light_still_to_come() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var first: Array[Vector2i] = plan.take_due(0.6)
	plan.skip(0.6)
	assert_true(plan.take_due(100.0).is_empty(), "nothing lights after a skip")
	for front: Dictionary in plan.fronts:
		assert_true(ReplayLightPlan.front_start(front) <= 0.6, "only fronts already started stay (they fade)")
	assert_true(first.size() <= plan.hits.size(), "the hits given out are kept")


func test_each_hit_is_given_once() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var count: int = plan.take_due(100.0).size()
	assert_eq(count, plan.hits.size(), "all due by the end")
	assert_true(plan.take_due(200.0).is_empty(), "never twice")


func test_turn_without_operate_events_has_no_hits() -> void:
	var turn: TurnResult = TurnResult.new()
	turn.steps = [
		[{"t": &"spawn", "id": 1, "type": 0, "density": 1, "state": 0, "pos": Vector2i(0, 0), "dir": Vector2i.RIGHT, "source_index": 0}],
		[{"t": &"move", "id": 1, "from": Vector2i(0, 0), "to": Vector2i(1, 0), "path": [Vector2i(1, 0)]}],
	]
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, Vector2i(3, 1), false, 0.0)
	assert_true(plan.hits.is_empty(), "no hits")
	assert_true(plan.fronts.is_empty(), "no fronts")
	assert_true(plan.take_due(10.0).is_empty())


func test_fronts_reach_the_grid_edge_and_lead_with_the_light() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	assert_false(plan.fronts.is_empty(), "the acts send fronts")
	for front: Dictionary in plan.fronts:
		var origin: Vector2 = front["origin"]
		var dir: Vector2 = front["dir"]
		var end: Vector2 = origin + dir * float(front["length"])
		assert_true(end.x >= -0.001 and end.y >= -0.001 and end.x <= GRID.x + 0.001 and end.y <= GRID.y + 0.001, "ends on the grid")
		assert_true(is_equal_approx(end.x, 0.0) or is_equal_approx(end.y, 0.0) or is_equal_approx(end.x, GRID.x) or is_equal_approx(end.y, GRID.y), "at its edge")
		# The envelope is full at the operator on its arrival: only the fixed
		# shape (which eases in from behind the operator) remains.
		var form: float = LookWave.shape(0.0, 0.0, float(front["length"]))
		assert_near(ReplayLightPlan.front_value(front, origin, float(front["t_crest"])), form, "envelope full at the operator on its arrival", 0.001)
		assert_true(form > 0.5, "and bright there (%.2f)" % form)
		# the light at a point is the fixed shape times the eased envelope
		assert_true(ReplayLightPlan.front_value(front, origin, float(front["t_crest"]) - 0.5) < 0.2, "dark 0.5 s before")


func test_reduced_motion_lands_at_step_start() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.1, GRID, true, 0.0)
	for hit: Dictionary in plan.hits:
		var arrival: float = hit["arrival"]
		var steps: float = arrival / 0.1
		assert_near(steps, roundf(steps), "lands on a step boundary", 0.0001)


## Every front a plan makes at clock `now` starts dark: its light at every
## point is 0 when it starts, and the brightest point of the first frames
## stays faint (the whole envelope rise, never a front at its peak in one
## frame; review of T5, finding 1).
func _assert_fronts_start_dark(plan: ReplayLightPlan, now: float, label: String) -> int:
	var made: int = 0
	for front: Dictionary in plan.fronts:
		var start: float = ReplayLightPlan.front_start(front)
		if start < now - 0.0001:
			continue
		made += 1
		var origin: Vector2 = front["origin"]
		var dir: Vector2 = front["dir"]
		var brightest: float = 0.0
		var d: float = -LookWave.WAVE_BACK
		while d <= float(front["length"]):
			var point: Vector2 = origin + dir * d
			brightest = maxf(brightest, ReplayLightPlan.front_value(front, point, maxf(start, now) + 1.0 / 60.0))
			d += 0.05
		assert_true(brightest < 0.02, "%s: front %s is faint on its first frame (%.3f)" % [label, front["key"], brightest])
	return made


func test_first_fronts_of_a_pulse_start_dark() -> void:
	var turn: TurnResult = _turn()
	for step: float in [0.35, 0.175, 0.0875]:
		for reduced: bool in [false, true]:
			var plan: ReplayLightPlan = ReplayLightPlan.build(turn, step, GRID, reduced, 4.0)
			var made: int = _assert_fronts_start_dark(plan, 4.0, "build %.3f reduced %s" % [step, reduced])
			assert_eq(made, plan.fronts.size(), "no front starts before the pulse")
			for front: Dictionary in plan.fronts:
				assert_true(float(front["t_crest"]) >= 4.0 + ReplayLightPlan.front_lead(float(front["speed"])) - 0.0001,
					"a crest takes the whole rise after the pulse")


func test_rebuilt_fronts_start_dark() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var now: float = 1.0
	plan.take_due(now)
	# landed: the next step has no slide left before its events at 4x
	plan.rebuild_from(now, 2, 0.95, false, 0.35 / 4.0, false)
	var made: int = _assert_fronts_start_dark(plan, now, "rebuilt at 4x")
	assert_true(made >= 1, "some fronts were made again (%d)" % made)
	plan.rebuild_from(now + 0.5, 3, 0.0, false, 0.35 / 4.0, true)
	_assert_fronts_start_dark(plan, now + 0.5, "rebuilt under reduced motion")


func test_key_of_names_the_operate_event() -> void:
	assert_eq(ReplayLightPlan.key_of(3, 7), "3:7", "step, then the event's index in it")
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var wanted: Dictionary = {}
	for n: int in turn.steps.size():
		var events: Array = turn.steps[n]
		for i: int in events.size():
			var event: Dictionary = events[i]
			if event["t"] == &"operate" and ReplayLightPlan.acts(event):
				wanted[ReplayLightPlan.key_of(n, i)] = event["pos"]
	assert_eq(plan.hits.size(), wanted.size(), "one hit per key")
	for hit: Dictionary in plan.hits:
		assert_true(wanted.has(hit["key"]), "hit key %s is an acting operate event" % hit["key"])
		assert_eq(hit["cell"], wanted.get(hit["key"]), "and its cell")
	for front: Dictionary in plan.fronts:
		assert_true(wanted.has(String(front["key"]).get_slice("/", 0)), "a front's key starts with its event's key")


func test_take_due_hits_gives_cell_key_and_arrival_once() -> void:
	var turn: TurnResult = _turn()
	var plan: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var cells: ReplayLightPlan = ReplayLightPlan.build(turn, 0.35, GRID, false, 0.0)
	var seen: Dictionary = {}
	var t: float = 0.0
	while t < 8.0:
		t += 0.05
		var got: Array[Dictionary] = plan.take_due_hits(t)
		var same: Array[Vector2i] = cells.take_due(t)
		assert_eq(got.size(), same.size(), "the same hits as take_due() at %.2f" % t)
		for k: int in got.size():
			var hit: Dictionary = got[k]
			assert_eq(hit["cell"], same[k], "in the same order")
			assert_false(seen.has(hit["key"]), "key %s given once" % hit["key"])
			seen[hit["key"]] = true
			assert_true(float(hit["arrival"]) >= t - 0.05 - 0.0001, "given out before its arrival (%.3f at %.2f)" % [hit["arrival"], t])
			assert_true(float(hit["arrival"]) - t <= StageLight.RISE_SECONDS + 0.0001, "at most one rise ahead")
	assert_eq(seen.size(), plan.hits.size(), "every hit given out")
	assert_true(plan.take_due(100.0).is_empty(), "a hit given out with its key is not given out again as a cell")
