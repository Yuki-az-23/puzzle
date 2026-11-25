extends RefCounted
## LookWave (was the showcase's ShowcaseWave; moved to src/ui/look/ for the
## look port, plan 2026-11-24 T2): the sample board's pulse, played by the
## game's REAL rules, and the timing and shape maths of its lights. Pure: no
## scene tree, no autoloads, deterministic. The look showcase's SampleBoard
## draws what it computes, tests/unit/test_showcase_wave.gd checks it, and the
## game's board takes its wave maths from here (T5).
##
##     const ShowcaseWave := preload("res://src/ui/look/look_wave.gd")
##     var plan: ShowcaseWave = ShowcaseWave.build()
##     if plan.is_ok(): ... plan.pieces_at(t, false), plan.light_level(kind, t),
##                          plan.brightness(point, t, false, false)
##
## REAL RULES. `sample_level()` is a 5 x 4 miniature level: one Emitter that
## sends two Amplitude particles of density 2 together, Kin [+], Tide [-],
## Prism [/] and Echo [*] in a line round the board, the Barrier off the path
## and the Observer at the end. `build()` places the operators with the
## session's own apply_action() and resolves ONE pulse with resolve_pulse(),
## exactly as a tutorial demo does (src/systems/tutorial_demo.gd). What the
## rules give, and what the event log says:
##   Kin    the two particles arrive together and merge: Amplitude 4, Dense
##   Tide   density 3-4 is refined: Amplitude 4, Refined (same particle)
##   Prism  4 splits into two of density 2; the second changes type:
##          Amplitude 2 and Frequency 2, Fragmented
##   Echo   each of the two is copied: four particles of density 1, Excited
##   Observer  collects all four (density 4 = its requirement)
## Nothing here is scripted: the pieces, their times and what they become
## are read from the TurnResult. Change the layout, never the events.
##
## TIME. t = 0 is the press of Pulse. The particles fade in on the Emitter
## over APPEAR_SECONDS and leave it at SPAWN_AT; cascade step n moves during
## [SPAWN_AT + (n - 1) STEP_SECONDS, SPAWN_AT + n STEP_SECONDS]. A particle of
## speed s (2 when Excited) enters each cell of its step's path STEP / s after
## the last. A particle that reaches an operator ARRIVES at the moment it
## enters that cell; the operator's outputs start there at that moment and
## wait on the cell for the next step.
##
## LIGHT IN SYNC. `light_level(kind, t)` is the operator's StageLight driven
## by the known arrival times: it rises over StageLight.RISE_SECONDS ENDING at
## the arrival (so it peaks exactly when the particle arrives) and falls over
## FALL_SECONDS after it. With several arrivals it is the highest of those
## envelopes, which is what StageLight gives when hit() is called where the
## rise line crosses the falling level: a hit never makes it dip.
##
## FORWARD WAVE. Every "operate" event sends one front per distinct direction
## of its outgoing particles (the incoming direction when nothing leaves). A
## front is a band of light in the operator's colour (WAVE_COLORS: never red)
## that travels in a straight line at WAVE_SPEED from the operator's centre
## to the edge of the board field and is then gone. At a point at distance d
## along the front's direction and s across it:
##     value = lateral(s, d) * reach(d) * envelope(t - t_crest(d))
##     t_crest(d) = arrival + d / WAVE_SPEED     (the crest leaves the operator
##                                                at the arrival: in sync with
##                                                the operator's light peak)
##     envelope(tau) = smoothstep(-WAVE_RISE, 0, tau)       tau <= 0
##                     1 - smoothstep(0, WAVE_FALL, tau)    tau > 0
##     lateral = exp(-(s / half(d))^2),  half(d) = WAVE_HALF + WAVE_WIDEN d
##     reach   = smoothstep(-0.45, 0.1, d) * (1 - smoothstep(WAVE_FADE L, L, d))
## (L = the distance to the board's edge): it widens a little as it travels
## and fades with distance to 0 AT the edge, so it ends softly there.
##
## SAFETY (photosensitive and grieving players first; style doc section 9).
##   - At a fixed point lateral and reach do not change with time, so the
##     point's light is a constant times envelope(): it rises from 5 % to its
##     peak in 0.869 WAVE_RISE = 0.565 s and falls from its peak to 5 % in
##     0.869 WAVE_FALL = 0.695 s, both over UiStyle.LIGHT_EASE_MIN (0.5 s).
##     In space that is a soft leading edge WAVE_RISE x WAVE_SPEED = 3.9 cells
##     long ahead of the crest (over the v x 0.5 = 3.0 cells the rule asks
##     for) and a tail of 4.8 cells behind it.
##   - Fronts that overlap are summed and then soft-clamped (`soft_cap()`):
##     the sum itself up to OVERLAP_KNEE, then an exponential knee that never
##     passes OVERLAP_CAP (1.2 x one front's peak), however many fronts meet.
##   - The colours have no red; nothing shakes; nothing strobes: the texture
##     a shader puts on a front is fixed in space and drifts at most 0.1
##     cycles a second, so the only fast change is the eased envelope above.
##   - `wave_shown()`: no wave under reduced motion or in high contrast.
##     `brightness()` is 0 there.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const Self := preload("res://src/ui/look/look_wave.gd")

const COLS: int = 5
const ROWS: int = 4
## Operator cells and facings by kind: Kin, Tide, Echo, Prism (OpType order).
const OP_CELLS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(4, 0), Vector2i(0, 2), Vector2i(4, 2)]
const OP_DIRS: Array[String] = ["right", "down", "down", "left"]
const OP_KEYS: Array[String] = ["adder", "subtractor", "multiplier", "divider"]
const EMITTER_CELL: Vector2i = Vector2i(0, 0)
const OBSERVER_CELL: Vector2i = Vector2i(0, 3)
const BARRIER_CELL: Vector2i = Vector2i(2, 1)
const EMITTER_TYPE: int = GameTypes.ParticleType.RED
## Density the Observer needs (one pulse delivers it).
const REQUIRED: int = 4

## Seconds per cascade step (the game's replay step).
const STEP_SECONDS: float = 0.35
## When the particles leave the Emitter (after fading in on it).
const SPAWN_AT: float = 0.5
## A particle fades in on the Emitter and out on the Observer over this.
const APPEAR_SECONDS: float = 0.5
## Cells apart of particles that travel together (across their direction).
const STACK_GAP: float = 0.25
## Stepped (reduced motion): how far the outputs of a split or copy that
## leave an operator by different ways stand from its centre, towards their
## way, while they wait on its cell (with the across spread of STACK_GAP).
const HOLD_NUDGE: float = 0.2

## Cells per second of every front. A particle steps 1 / 0.35 = 2.9 cells a
## second; an Excited one (speed 2, Echo's copies) 5.7. The crest is faster
## than both, so it leads every particle it was sent with: well ahead of a
## drifting one, just ahead of an Excited one (it rides with it).
## test_fronts_lead_their_particles checks it on every key of every output.
const WAVE_SPEED: float = 6.0
const WAVE_RISE: float = 0.65
const WAVE_FALL: float = 0.8
## Half width across the front (cells) at the operator, and its growth per
## cell travelled.
const WAVE_HALF: float = 0.34
const WAVE_WIDEN: float = 0.09
## Share of the way to the edge after which the front fades out.
const WAVE_FADE: float = 0.3
## Where the front starts behind the operator's centre (cells, d < 0).
const WAVE_BACK: float = 0.45
## Fronts a shader draws at once (a fixed-size uniform array).
const WAVE_SLOTS: int = 8
const OVERLAP_KNEE: float = 0.9
const OVERLAP_CAP: float = 1.2
## The fronts' colours by kind: Kin gold, Tide teal, Echo blue, Prism cyan
## (its rays alternate with WAVE_PRISM_B, a pink). No red.
const WAVE_COLORS: Array[Color] = [
	Color(1.0, 0.74, 0.34), Color(0.10, 0.86, 0.66), Color(0.48, 0.54, 1.0), Color(0.30, 0.86, 1.0),
]
const WAVE_PRISM_B: Color = Color(1.0, 0.52, 0.84)
## 5 % of a peak: where a rise starts and a fall ends (the safety rule).
const DARK_SHARE: float = 0.05


## The resolved turn (null when the level could not be played).
var result: TurnResult = null
## The session's outcome after the pulse (&"win" for the sample level).
var outcome: StringName = &""
## Why the sample could not be played. Empty when fine.
var problems: PackedStringArray = PackedStringArray()
## One per stretch of a particle's life between two things that happened to
## it: {id, type, density, state, dir: Vector2i, times: PackedFloat32Array,
## points: PackedVector2Array (cell units, centre of (2, 1) = (2.5, 1.5)),
## start, end: float, fade_in, fade_out: bool}.
var pieces: Array[Dictionary] = []
## One per "operate" event: {time, pos: Vector2i, op: int, kind: StringName,
## inputs: Array (ids), outputs: Array (snapshots), out_dirs, in_dirs:
## Array[Vector2i]}.
var operations: Array[Dictionary] = []
## One per front: {operation: int, kind: int, origin: Vector2, dir: Vector2,
## t_crest: float, length: float}.
var fronts: Array[Dictionary] = []
## {time, density} per collected particle.
var collects: Array[Dictionary] = []
## Seconds from the press to the end of the last light.
var duration: float = 0.0


## The miniature level, in the game's level format (LevelData).
static func sample_level() -> Dictionary:
	var actions: Array = []
	for kind: int in OP_CELLS.size():
		actions.append({"op": "place", "type": OP_KEYS[kind], "pos": [OP_CELLS[kind].x, OP_CELLS[kind].y], "dir": OP_DIRS[kind]})
	return {
		"number": 1,
		"name": "Look showcase sample",
		"grid_size": [COLS, ROWS],
		"operators_available": {"adder": 1, "subtractor": 1, "multiplier": 1, "divider": 1},
		"sources": [{"position": [EMITTER_CELL.x, EMITTER_CELL.y], "type": "red", "direction": "right", "density": 2, "wave": [2]}],
		"collection_zones": [{"position": [OBSERVER_CELL.x, OBSERVER_CELL.y], "required": REQUIRED}],
		"obstacles": [{"position": [BARRIER_CELL.x, BARRIER_CELL.y], "type": "wall"}],
		"stars": {"1_star": 0, "2_star": 0, "3_star": 0},
		"solution": [{"turn": 0, "actions": actions}],
	}


## Plays the sample level's one pulse through GameSession and reads its log.
static func build() -> Self:
	var out: Self = Self.new()
	var level: LevelData = LevelData.from_dict(sample_level())
	if not level.is_valid():
		out.problems.append_array(level.errors)
		return out
	var session: GameSession = GameSession.create(level)
	for action: Dictionary in level.solution_actions(0):
		if not session.apply_action(action):
			out.problems.append(session.last_action_error)
	if not out.problems.is_empty():
		return out
	out.result = session.resolve_pulse()
	out.outcome = session.outcome
	out._read(out.result)
	return out


func is_ok() -> bool:
	return problems.is_empty() and result != null


static func centre(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


## The start of cascade step n (n >= 1).
static func step_start(n: int) -> float:
	return SPAWN_AT + float(n - 1) * STEP_SECONDS


## Particles that travel together meet on an operator's centre; anywhere
## else (the Emitter and the Observer too) they keep their places side by side.
static func _is_piece_cell(cell: Vector2i) -> bool:
	return OP_CELLS.has(cell)


static func _stack_offset(dir: Vector2i, index: int, count: int) -> Vector2:
	var across: Vector2 = Vector2(-dir.y, dir.x)
	return across * (float(index) - float(count - 1) * 0.5) * STACK_GAP


## `hold`: where the piece stands, relative to its first point, while it is
## still there in the stepped (reduced motion) view: the outputs of a split
## or a copy start on one point (the operator's centre, where they move apart
## from in the full view), and would otherwise hide each other there.
func _new_piece(snapshot: Dictionary, at: Vector2, time: float, fade_in: bool, offset: Vector2, hold: Vector2 = Vector2.ZERO) -> int:
	pieces.append({
		"id": snapshot["id"], "type": snapshot.get("type", 0), "density": snapshot.get("density", 1),
		"state": snapshot.get("state", 0), "dir": snapshot.get("dir", GameTypes.DIR_RIGHT),
		"speed": GameTypes.speed_for_state(snapshot.get("state", 0)),
		"times": PackedFloat32Array([time]), "points": PackedVector2Array([at]),
		"start": time, "end": INF, "fade_in": fade_in, "fade_out": false, "offset": offset, "hold": hold,
	})
	return pieces.size() - 1


func _key(index: int, time: float, at: Vector2) -> void:
	var piece: Dictionary = pieces[index]
	var times: PackedFloat32Array = piece["times"]
	var points: PackedVector2Array = piece["points"]
	times.append(time)
	points.append(at)
	piece["times"] = times
	piece["points"] = points


func _last_time(index: int) -> float:
	var times: PackedFloat32Array = pieces[index]["times"]
	return times[times.size() - 1]


func _read(turn: TurnResult) -> void:
	var open: Dictionary = {}
	var came_from: Dictionary = {}
	for n: int in turn.steps.size():
		var step: Array = turn.steps[n]
		if n == 0:
			var spawns: Array[Dictionary] = []
			for event: Dictionary in step:
				if event["t"] == &"spawn":
					spawns.append(event)
			for i: int in spawns.size():
				var spawn: Dictionary = spawns[i]
				var spawn_dir: Vector2i = spawn["dir"]
				var offset: Vector2 = _stack_offset(spawn_dir, i, spawns.size())
				var at: Vector2 = centre(spawn["pos"]) + offset
				var index: int = _new_piece(spawn, at, SPAWN_AT - APPEAR_SECONDS, true, offset)
				_key(index, SPAWN_AT, at)
				open[spawn["id"]] = index
			continue
		var base: float = step_start(n)
		for event: Dictionary in step:
			var kind: StringName = event["t"]
			match kind:
				&"move":
					var id: int = event["id"]
					if not open.has(id):
						continue
					var index: int = open[id]
					var piece: Dictionary = pieces[index]
					var speed: int = piece["speed"]
					var points: PackedVector2Array = piece["points"]
					if _last_time(index) < base:
						_key(index, base, points[points.size() - 1])
					var path: Array = event["path"]
					var previous: Vector2i = event["from"]
					for j: int in path.size():
						var cell: Vector2i = path[j]
						var at: Vector2 = centre(cell)
						if not _is_piece_cell(cell):
							at += piece["offset"]
						_key(index, base + float(j + 1) * STEP_SECONDS / float(speed), at)
						came_from[id] = cell - previous
						previous = cell
				&"collect", &"lost":
					var end_id: int = event["id"]
					if not open.has(end_id):
						continue
					var end_index: int = open[end_id]
					var arrived: float = _last_time(end_index)
					pieces[end_index]["end"] = arrived + APPEAR_SECONDS
					pieces[end_index]["fade_out"] = true
					open.erase(end_id)
					if kind == &"collect":
						collects.append({"time": arrived, "density": event["density"]})
				&"operate":
					_read_operate(event, open, came_from)
	for id: int in open:
		var index: int = open[id]
		pieces[index]["end"] = _last_time(index) + APPEAR_SECONDS
		pieces[index]["fade_out"] = true
	_make_fronts()
	duration = 0.0
	for piece: Dictionary in pieces:
		duration = maxf(duration, piece["end"])
	for front: Dictionary in fronts:
		duration = maxf(duration, front_end(front))
	for operation: Dictionary in operations:
		duration = maxf(duration, float(operation["time"]) + StageLight.FALL_SECONDS)


func _read_operate(event: Dictionary, open: Dictionary, came_from: Dictionary) -> void:
	var pos: Vector2i = event["pos"]
	var time: float = 0.0
	var in_dirs: Array[Vector2i] = []
	var inputs: Array = event["inputs"]
	for id: int in inputs:
		if open.has(id):
			var index: int = open[id]
			time = maxf(time, _last_time(index))
			pieces[index]["end"] = _last_time(index)
			open.erase(id)
		var from: Vector2i = came_from.get(id, Vector2i.ZERO)
		if from != Vector2i.ZERO and not in_dirs.has(from):
			in_dirs.append(from)
	var outputs: Array = event["outputs"]
	var out_dirs: Array[Vector2i] = []
	for snapshot: Dictionary in outputs:
		var dir: Vector2i = snapshot["dir"]
		if not out_dirs.has(dir):
			out_dirs.append(dir)
	for dir: Vector2i in out_dirs:
		var same: Array[Dictionary] = []
		for snapshot: Dictionary in outputs:
			if snapshot["dir"] == dir:
				same.append(snapshot)
		for i: int in same.size():
			var offset: Vector2 = _stack_offset(dir, i, same.size())
			var hold: Vector2 = offset
			if out_dirs.size() > 1:
				hold += Vector2(dir) * HOLD_NUDGE
			var index: int = _new_piece(same[i], centre(pos), time, false, offset, hold)
			open[same[i]["id"]] = index
	operations.append({
		"time": time, "pos": pos, "op": event["op"], "kind": event["kind"], "inputs": inputs,
		"outputs": outputs, "out_dirs": out_dirs, "in_dirs": in_dirs,
	})


func _make_fronts() -> void:
	for i: int in operations.size():
		var operation: Dictionary = operations[i]
		var dirs: Array[Vector2i] = operation["out_dirs"]
		if dirs.is_empty():
			dirs = operation["in_dirs"]
		var origin: Vector2 = centre(operation["pos"])
		for dir: Vector2i in dirs:
			fronts.append({
				"operation": i, "kind": operation["op"], "origin": origin, "dir": Vector2(dir),
				"t_crest": operation["time"], "length": edge_distance(origin, dir),
			})


## Cells from `origin` to the board field's edge along `dir`.
static func edge_distance(origin: Vector2, dir: Vector2i) -> float:
	if dir.x > 0:
		return float(COLS) - origin.x
	if dir.x < 0:
		return origin.x
	if dir.y > 0:
		return float(ROWS) - origin.y
	return origin.y


# ----------------------------------------------------------------------------
# The operators' lights
# ----------------------------------------------------------------------------

## Arrival times at the operator of `kind`, in order.
func arrivals(kind: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for operation: Dictionary in operations:
		if operation["op"] == kind:
			out.append(operation["time"])
	return out


## The operator's light, 0..1: peaks at each arrival (see LIGHT IN SYNC).
func light_level(kind: int, t: float) -> float:
	var level: float = 0.0
	for operation: Dictionary in operations:
		if operation["op"] != kind:
			continue
		var at: float = operation["time"]
		var value: float = 1.0 - (at - t) / StageLight.RISE_SECONDS if t <= at else 1.0 - (t - at) / StageLight.FALL_SECONDS
		level = maxf(level, clampf(value, 0.0, 1.0))
	return level


# ----------------------------------------------------------------------------
# The fronts
# ----------------------------------------------------------------------------

static func wave_shown(reduced: bool, high_contrast: bool) -> bool:
	return not reduced and not high_contrast


## The eased envelope of a front at a point, tau seconds after its crest.
static func envelope(tau: float) -> float:
	if tau <= 0.0:
		return smoothstep(-WAVE_RISE, 0.0, tau)
	return 1.0 - smoothstep(0.0, WAVE_FALL, tau)


static func front_start(front: Dictionary) -> float:
	return float(front["t_crest"]) - WAVE_BACK / WAVE_SPEED - WAVE_RISE


static func front_end(front: Dictionary) -> float:
	return float(front["t_crest"]) + float(front["length"]) / WAVE_SPEED + WAVE_FALL


static func front_alive(front: Dictionary, t: float) -> bool:
	return t >= front_start(front) and t < front_end(front)


## How far the crest is from the operator's centre (cells) at time t.
static func crest_distance(front: Dictionary, t: float) -> float:
	return (t - float(front["t_crest"])) * WAVE_SPEED


## Half width across the front at distance d.
static func half_width(d: float) -> float:
	return WAVE_HALF + WAVE_WIDEN * maxf(d, 0.0)


## The time-free part of a front at distance d along and s across it.
static func shape(d: float, s: float, length: float) -> float:
	if d <= -WAVE_BACK or d >= length:
		return 0.0
	var half: float = half_width(d)
	var lateral: float = exp(-(s / half) * (s / half))
	var reach: float = smoothstep(-WAVE_BACK, 0.1, d) * (1.0 - smoothstep(WAVE_FADE * length, length, d))
	return lateral * reach


## One front's light at `point` (cell units) at time t, 0..1.
static func front_value(front: Dictionary, point: Vector2, t: float) -> float:
	var dir: Vector2 = front["dir"]
	var rel: Vector2 = point - (front["origin"] as Vector2)
	var d: float = rel.dot(dir)
	var s: float = rel.dot(Vector2(-dir.y, dir.x))
	var form: float = shape(d, s, front["length"])
	if form <= 0.0:
		return 0.0
	return form * envelope(t - float(front["t_crest"]) - d / WAVE_SPEED)


## The overlap rule: the sum up to the knee, then never past OVERLAP_CAP.
static func soft_cap(sum: float) -> float:
	if sum <= OVERLAP_KNEE:
		return sum
	var room: float = OVERLAP_CAP - OVERLAP_KNEE
	return OVERLAP_KNEE + room * (1.0 - exp(-(sum - OVERLAP_KNEE) / room))


## The fronts alive at t, at most WAVE_SLOTS (the earliest first).
func active_fronts(t: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	fill_active_fronts(t, out)
	return out


## active_fronts() written into `out` (cleared first), for a caller that
## keeps one array for every frame.
func fill_active_fronts(t: float, out: Array[Dictionary]) -> void:
	out.clear()
	for front: Dictionary in fronts:
		if front_alive(front, t) and out.size() < WAVE_SLOTS:
			out.append(front)


## Whether any front is alive at t (no array made).
func any_front_alive(t: float) -> bool:
	for front: Dictionary in fronts:
		if front_alive(front, t):
			return true
	return false


## The waves' light at `point` at time t, all fronts summed and capped;
## 0 under reduced motion and in high contrast.
func brightness(point: Vector2, t: float, reduced: bool, high_contrast: bool) -> float:
	if not wave_shown(reduced, high_contrast):
		return 0.0
	var sum: float = 0.0
	for front: Dictionary in active_fronts(t):
		sum += front_value(front, point, t)
	return soft_cap(sum)


# ----------------------------------------------------------------------------
# The particles
# ----------------------------------------------------------------------------

## The particles on screen at time t: [{at: Vector2 (cells), type, density,
## state, dir: Vector2i, alpha}]. `stepped` (reduced motion): each stands on
## the last cell it entered (the outputs of a split or copy apart on their
## operator's cell, see `hold`), appears at once, and stays APPEAR_SECONDS on
## the cell where it ends (the Observer) before it goes at once.
func pieces_at(t: float, stepped: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	fill_pieces(t, stepped, out)
	return out


## pieces_at() written into `out`: its dictionaries are reused (the array
## grows only when more particles are on screen than ever before), so a
## caller that keeps `out` makes no new array or dictionary per frame.
func fill_pieces(t: float, stepped: bool, out: Array[Dictionary]) -> void:
	var count: int = 0
	for piece: Dictionary in pieces:
		var start: float = piece["start"]
		var end: float = piece["end"]
		var fade_in: bool = piece["fade_in"]
		var fade_out: bool = piece["fade_out"]
		if stepped and fade_in:
			start += APPEAR_SECONDS
		if t < start or t >= end:
			continue
		var alpha: float = 1.0
		if not stepped:
			if fade_in:
				alpha = minf(alpha, (t - start) / APPEAR_SECONDS)
			if fade_out:
				alpha = minf(alpha, (end - t) / APPEAR_SECONDS)
		if count == out.size():
			out.append({})
		var shown: Dictionary = out[count]
		shown["at"] = position(piece, t, stepped)
		shown["type"] = piece["type"]
		shown["density"] = piece["density"]
		shown["state"] = piece["state"]
		shown["dir"] = piece["dir"]
		shown["alpha"] = clampf(alpha, 0.0, 1.0)
		count += 1
	out.resize(count)


static func position(piece: Dictionary, t: float, stepped: bool) -> Vector2:
	var times: PackedFloat32Array = piece["times"]
	var points: PackedVector2Array = piece["points"]
	var at: Vector2 = points[points.size() - 1]
	if t <= times[0]:
		at = points[0]
	else:
		for i: int in range(1, times.size()):
			if t < times[i]:
				if not stepped:
					var span: float = times[i] - times[i - 1]
					var share: float = (t - times[i - 1]) / span if span > 0.0 else 1.0
					return points[i - 1].lerp(points[i], share)
				at = points[i - 1]
				break
	if stepped and at == points[0]:
		at += piece.get("hold", Vector2.ZERO) as Vector2
	return at


## Density collected by time t.
func delivered_at(t: float) -> int:
	var total: int = 0
	for entry: Dictionary in collects:
		if float(entry["time"]) <= t:
			total += int(entry["density"])
	return total
