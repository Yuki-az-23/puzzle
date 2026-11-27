extends RefCounted
## ReplayLightPlan: when each operator's light and each forward wave of one
## replayed turn happen (look port plan 2026-11-24 T5; port design 9a).
## Pure: no scene tree, no autoloads, deterministic. Built from the
## TurnResult the board already replays and the board's step seconds; it
## reads the event log and never changes it, so the simulation stays the one
## source of what happened.
##
##     const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
##     var plan: ReplayLightPlan = ReplayLightPlan.build(result, step_seconds, grid_size, reduced, clock)
##     for cell: Vector2i in plan.take_due(clock_now): view_at(cell).light_up()
##     for hit: Dictionary in plan.take_due_hits(clock_now): ...  # {cell, key, arrival}
##     plan.rebuild_from(clock_now, step_index, step_fraction, landed, new_step_seconds, reduced)
##
## CLOCK. Times are seconds on the caller's clock (the board's look clock,
## which only moves forward); `start` is that clock at the press of Pulse.
## The board's replay gives every cascade step the same `step_seconds`; its
## particles slide for MOVE_FRACTION of a step and land, and what they cause
## (an "operate") happens on landing. So, for the step n of a plan built at
## clock c from step k at fraction f of it:
##     step_start(n) = c + (n - k - f) x step_seconds
##     arrival(n)    = step_start(n) + MOVE_FRACTION x step_seconds
## or step_start(n) itself for a step with no "move" event and under
## reduced motion (the board lands those at once). MOVE_FRACTION is the
## board's (GameBoard.MOVE_FRACTION; test_replay_light_plan compares them).
##
## LIGHTS. `hits` holds one {time, cell, arrival, key} per operate event that
## really acts (any action that is not a pass, as the board lights a pill
## only for an act): time = max(clock at build, arrival - StageLight
## RISE_SECONDS). A StageLight hit then rises over RISE_SECONDS and peaks
## exactly on the arrival; an arrival less than RISE_SECONDS after the plan
## was made peaks late, never faster (photosensitive players first: no light
## from 0 to full in under UiStyle.LIGHT_EASE_MIN). `take_due(now)` returns
## the cells whose hit is due, each once; `take_due_hits(now)` returns the
## same hits with their key and arrival (see it). A key is
## `key_of(step, index)`: the step and the event's index in it.
##
## FRONTS. `fronts` holds one forward wave per distinct outgoing direction of
## each acting operate event (its incoming direction when nothing leaves),
## in LookWave's format with one more key, `speed`:
##     {key, kind (OpType), origin (cell centre, cells), dir (Vector2),
##      t_crest (the arrival, see below), length (cells to the grid's edge), speed}
## t_crest is the arrival, or later: never sooner than front_lead() after
## the plan was made (or rebuilt), so a front starts dark everywhere and
## every point's light takes the envelope's whole rise, as a hit does (the
## first fronts of a pulse, a step with no move and a front rebuilt after a
## speed change crest late, never faster).
## speed = LookWave.WAVE_SPEED x max(1, BASE_STEP_SECONDS / step_seconds):
## at a faster replay the crest still leads the particles it was sent with.
## `front_value()` / `front_start()` / `front_end()` are LookWave's maths
## with the front's own speed, so a point's light is still a constant times
## LookWave.envelope() (rise 0.565 s, fall 0.695 s, both over 0.5 s).
##
## SPEED CHANGES. `rebuild_from()` (a new cascade speed, reduced motion
## turned on mid-replay) recomputes from "now": a hit already given out and
## a front already started are kept as they are (a started front never
## jumps); every other hit and front of the steps still to land is
## recomputed with the new step seconds. `skip()` (the replay finished at
## once) drops every hit and front not yet started; the board then lets
## the lit operators and the live fronts fall through their fades.

const GameTypes := preload("res://src/systems/game_types.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LookWave := preload("res://src/ui/look/look_wave.gd")
const Self := preload("res://src/systems/replay_light_plan.gd")

## Part of a step the particles slide (GameBoard.MOVE_FRACTION).
const MOVE_FRACTION: float = 0.6
## Seconds per cascade step at speed 1 (GameBoard.STEP_SECONDS): the step
## the wave speed of LookWave was set for.
const BASE_STEP_SECONDS: float = 0.35

## {time, cell: Vector2i, arrival, key: String}, by time.
var hits: Array[Dictionary] = []
## The forward waves (see FRONTS), by t_crest.
var fronts: Array[Dictionary] = []
## The clock at the press of Pulse.
var start: float = 0.0
## The step seconds in use (the last build or rebuild).
var step_seconds: float = BASE_STEP_SECONDS

var _result: TurnResult = null
var _grid: Vector2i = Vector2i.ONE
var _fired: Dictionary[String, bool] = {}
## Per step: whether it has any "move" (else it lands at once).
var _moving: PackedByteArray = PackedByteArray()
## Per operate key: its incoming directions (from the moves before it).
var _in_dirs: Dictionary[String, Array] = {}


## The plan of `result`'s replay starting at clock `clock`.
static func build(result: TurnResult, p_step_seconds: float, grid_size: Vector2i, reduced: bool, clock: float = 0.0) -> Self:
	var plan: Self = Self.new()
	plan._result = result
	plan._grid = Vector2i(maxi(1, grid_size.x), maxi(1, grid_size.y))
	plan.start = clock
	plan._read_moves()
	plan._fill(clock, 0, 0.0, false, p_step_seconds, reduced)
	return plan


## Wave speed in cells a second for a replay of `p_step_seconds` a step.
static func wave_speed(p_step_seconds: float) -> float:
	return LookWave.WAVE_SPEED * maxf(1.0, BASE_STEP_SECONDS / maxf(p_step_seconds, 0.0001))


## Whether `event` lights its operator: any action that is not a pass.
static func acts(event: Dictionary) -> bool:
	var actions: Array = event.get("actions", [])
	for action: Dictionary in actions:
		if StringName(action.get("kind", &"")) != GameTypes.KIND_PASS:
			return true
	return false


## Recomputes what is still to come from clock `now`, the replay being at
## step `step_index`, `fraction` (0..1) of the way through it, `landed`
## when that step's events have happened. See SPEED CHANGES.
func rebuild_from(now: float, step_index: int, fraction: float, landed: bool, p_step_seconds: float, reduced: bool) -> void:
	var kept_hits: Array[Dictionary] = []
	for hit: Dictionary in hits:
		if _fired.has(String(hit["key"])):
			kept_hits.append(hit)
	hits = kept_hits
	var kept_fronts: Array[Dictionary] = []
	for front: Dictionary in fronts:
		if front_start(front) <= now:
			kept_fronts.append(front)
	fronts = kept_fronts
	_fill(now, step_index, fraction, landed, p_step_seconds, reduced)


## The replay ended at once: nothing more starts (lit operators and live
## fronts fall through their own fades).
func skip(now: float) -> void:
	var kept: Array[Dictionary] = []
	for front: Dictionary in fronts:
		if front_start(front) <= now:
			kept.append(front)
	fronts = kept
	var due: Array[Dictionary] = []
	for hit: Dictionary in hits:
		if _fired.has(String(hit["key"])):
			due.append(hit)
	hits = due


## The cells whose light is due at `now` and was not given out before.
func take_due(now: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for hit: Dictionary in take_due_hits(now):
		out.append(hit["cell"])
	return out


## The hits due at `now` that were not given out before, each once, as
## {cell: Vector2i, key: String, arrival: float}: the board lights the pill
## at `cell` and starts the effect of `key` with the same hit, so both peak
## on `arrival`. take_due() gives the same hits out as cells only; a hit
## given out by either is never given out by the other.
func take_due_hits(now: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for hit: Dictionary in hits:
		if float(hit["time"]) > now:
			break
		var key: String = hit["key"]
		if _fired.has(key):
			continue
		_fired[key] = true
		out.append({"cell": hit["cell"], "key": key, "arrival": hit["arrival"]})
	return out


## The arrival times at `cell`, in order.
func arrivals_at(cell: Vector2i) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for hit: Dictionary in hits:
		if hit["cell"] == cell:
			out.append(hit["arrival"])
	return out


## Whether any front is alive at `now` or still to start.
func fronts_pending(now: float) -> bool:
	for front: Dictionary in fronts:
		if now < front_end(front):
			return true
	return false


# ----------------------------------------------------------------------------
# A front's maths with its own speed (LookWave's, see FRONTS)
# ----------------------------------------------------------------------------

static func front_start(front: Dictionary) -> float:
	return float(front["t_crest"]) - front_lead(float(front["speed"]))


## Seconds from a front's start (dark everywhere) to its crest at the
## operator: the whole rise from behind the operator.
static func front_lead(speed: float) -> float:
	return LookWave.WAVE_BACK / maxf(speed, 0.0001) + LookWave.WAVE_RISE


static func front_end(front: Dictionary) -> float:
	return float(front["t_crest"]) + float(front["length"]) / float(front["speed"]) + LookWave.WAVE_FALL


static func front_alive(front: Dictionary, now: float) -> bool:
	return now >= front_start(front) and now < front_end(front)


## One front's light at `point` (cells) at clock `now`, 0..1.
static func front_value(front: Dictionary, point: Vector2, now: float) -> float:
	var dir: Vector2 = front["dir"]
	var rel: Vector2 = point - (front["origin"] as Vector2)
	var d: float = rel.dot(dir)
	var s: float = rel.dot(Vector2(-dir.y, dir.x))
	var form: float = LookWave.shape(d, s, front["length"])
	if form <= 0.0:
		return 0.0
	return form * LookWave.envelope(now - float(front["t_crest"]) - d / float(front["speed"]))


## All fronts at `point`, summed and soft-capped (LookWave.soft_cap()).
func brightness(point: Vector2, now: float) -> float:
	var sum: float = 0.0
	for front: Dictionary in fronts:
		if front_alive(front, now):
			sum += front_value(front, point, now)
	return LookWave.soft_cap(sum)


## Cells from `origin` (cells) to the grid's edge along `dir`.
func edge_distance(origin: Vector2, dir: Vector2i) -> float:
	if dir.x > 0:
		return float(_grid.x) - origin.x
	if dir.x < 0:
		return origin.x
	if dir.y > 0:
		return float(_grid.y) - origin.y
	return origin.y


# ----------------------------------------------------------------------------
# Reading the log
# ----------------------------------------------------------------------------

## Which steps move, and every operate event's incoming directions.
func _read_moves() -> void:
	var came_from: Dictionary[int, Vector2i] = {}
	var steps: Array = _result.steps if _result != null else []
	_moving.resize(steps.size())
	for n: int in steps.size():
		var step: Array = steps[n]
		var moving: bool = false
		for i: int in step.size():
			var event: Dictionary = step[i]
			var kind: StringName = event["t"]
			if kind == &"move":
				moving = true
				var path: Array = event["path"]
				var previous: Vector2i = event["from"]
				for cell: Vector2i in path:
					came_from[int(event["id"])] = cell - previous
					previous = cell
			elif kind == &"operate":
				var dirs: Array = []
				var inputs: Array = event["inputs"]
				for id: int in inputs:
					var from: Vector2i = came_from.get(id, Vector2i.ZERO)
					if from != Vector2i.ZERO and not dirs.has(from):
						dirs.append(from)
				_in_dirs[key_of(n, i)] = dirs
		_moving[n] = 1 if moving else 0


## The key of the operate event at `index` of step `step`: a hit's `key`,
## the first part of a front's key, and OperatorEffectPlan's entry key.
static func key_of(step: int, index: int) -> String:
	return "%d:%d" % [step, index]


func _fill(now: float, step_index: int, fraction: float, landed: bool, p_step_seconds: float, reduced: bool) -> void:
	step_seconds = maxf(p_step_seconds, 0.0001)
	if _result == null:
		return
	var speed: float = wave_speed(step_seconds)
	var started: Dictionary[String, bool] = {}
	for front: Dictionary in fronts:
		started[String(front["key"]).get_slice("/", 0)] = true
	var steps: Array = _result.steps
	for n: int in range(maxi(step_index, 0), steps.size()):
		if n == step_index and landed:
			continue
		var begin: float = now + (float(n - step_index) - fraction) * step_seconds
		var arrival: float = begin
		if _moving[n] == 1 and not reduced:
			arrival += MOVE_FRACTION * step_seconds
		arrival = maxf(arrival, now)
		var step: Array = steps[n]
		for i: int in step.size():
			var event: Dictionary = step[i]
			if StringName(event["t"]) != &"operate" or not acts(event):
				continue
			var key: String = key_of(n, i)
			var cell: Vector2i = event["pos"]
			if not _fired.has(key):
				hits.append({"time": maxf(now, arrival - StageLight.RISE_SECONDS), "cell": cell, "arrival": arrival, "key": key})
			if started.has(key):
				continue
			var dirs: Array = []
			var outputs: Array = event["outputs"]
			for snapshot: Dictionary in outputs:
				var dir: Vector2i = snapshot["dir"]
				if dir != Vector2i.ZERO and not dirs.has(dir):
					dirs.append(dir)
			if dirs.is_empty():
				dirs = _in_dirs.get(key, [])
			var origin: Vector2 = Vector2(cell) + Vector2(0.5, 0.5)
			var crest: float = maxf(arrival, now + front_lead(speed))
			for dir: Vector2i in dirs:
				fronts.append({
					"key": "%s/%d,%d" % [key, dir.x, dir.y], "kind": int(event["op"]), "origin": origin,
					"dir": Vector2(dir), "t_crest": crest, "length": edge_distance(origin, dir), "speed": speed,
				})
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	fronts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t_crest"]) < float(b["t_crest"]))
