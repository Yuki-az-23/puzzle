extends RefCounted
## LogReplay: plays one resolved turn (a TurnResult's event log) step by
## step on a ParticleSpawner, at a given step time. It is the one replay
## loop of the tutorial stage (src/ui/tutorial_stage.gd) and the title's
## stage (entry-menu plan T4a); the board keeps its own loop, which is tied
## to the HUD, the hint and the rewind.
##
##     const LogReplay := preload("res://src/particles/log_replay.gd")
##     var replay: LogReplay = LogReplay.new(spawner, 0.9)   # step seconds
##     replay.on_operate = func(event: Dictionary) -> void: ...
##     replay.play(result)          # self-clocked: step 0 starts now
##     replay.step(delta)           # every frame; is_done() at the end
##     replay.finish()              # a skip, the end: every look neutral
##
## WHAT IT DOES per step, in this order (the tutorial stage's old
## _start_step() / _land_step() / _restack() / particle part of
## _show_operate(), moved here unchanged):
##   start   every "move" event's particle is given its cell; those heading
##           for one cell line up on their travel line
##           (ParticleSpawner.line_up()) and get move_from / move_to; then
##           ReplayLooks.start_step() finds the step's meetings. A step with
##           no move lands at once.
##   slide   over move_fraction of the step, eased (smoothstep)
##   land    the step's events in log order: "spawn" spawns, "collect" and
##           "lost" remove, "operate" removes its inputs and applies or
##           spawns its outputs; each then calls its callback. The cells of
##           spawns and operators are restacked. With `light_effects`, each
##           acting operator's own light starts (ReplayLooks.light_up(),
##           lead 0: it starts at the landing), then ReplayLooks.land_step(),
##           then `on_landed`.
## Everything the replay's user adds (words, cell marks, a gauge, a pill's
## light) goes in the callbacks; the replay draws nothing itself and
## decides no rule. Every number and movement comes from the TurnResult.
##
## CALLBACKS (each optional; an invalid Callable is skipped):
##   on_spawn(particle: Particle, event)   after the particle is spawned
##   on_collect(event)                     after it is removed
##   on_lost(event, at: Vector2)           after it is removed; `at` is the
##                                         middle of its cross: of `lost_spot`,
##                                         else where it was (or its cell's
##                                         centre); `lost_box`: that cross's
##                                         box; `lost_dir`: the way it was going
##   on_operate(event)                     after inputs and outputs, also
##                                         for a pass (event "kind")
##   on_combo(event), on_entropy(event)
##   on_landed(step: int)                  after the whole landing
##
## TWO WAYS TO DRIVE IT.
##   Self-clocked (the title): play(result), then step(delta) each frame.
##   One step follows the other with no time lost; after the last step a
##   tail of `tail_steps` steps lets the looks' windows ease to their ends
##   (never cut), then is_done() is true. step(a); step(b) equals
##   step(a + b) up to the frame on which a slide is drawn.
##   Driven (the tutorial stage, whose queue owns time): begin(result),
##   then for each of its "step" entries start_step(i) and advance_step()
##   every frame until it returns true; begin_tail() and advance_tail() for
##   the pause after the last step; feed() once per frame after the queue
##   has moved on.
##
## LOOKS (ReplayLooks, the board's driver): begin() starts them with an
## OperatorEffectPlan of the turn, feed() writes the frame, finish() puts
## every bead back to neutral and draws no sign. Lights, what a Tide leaves
## behind and meetings are the spawner's and fall on their own.
##
## Particle ids are the TurnResult's own. Two replays whose results number
## their particles alike need a spawner each.

const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const ReplayLooks := preload("res://src/particles/replay_looks.gd")

## The slide's share of a step when none is given (the tutorial stage's).
const MOVE_FRACTION: float = 0.6
## Steps of tail after the last step in the self-clocked form: an output's
## longest window (OperatorEffectPlan.OUT_STEPS) after its landing.
const TAIL_STEPS: float = OperatorEffectPlan.OUT_STEPS

const MODE_IDLE: int = 0
const MODE_STEP: int = 1
const MODE_TAIL: int = 2
const MODE_DONE: int = 3

var spawner: ParticleSpawner = null
var step_seconds: float = 0.55
var move_fraction: float = MOVE_FRACTION
var tail_steps: float = TAIL_STEPS
## Start each acting operator's own light at its landing (lead 0).
var light_effects: bool = true

var on_spawn: Callable = Callable()
var on_collect: Callable = Callable()
var on_lost: Callable = Callable()
var on_operate: Callable = Callable()
var on_combo: Callable = Callable()
var on_entropy: Callable = Callable()
var on_landed: Callable = Callable()

## During on_lost: the way the lost particle was going (ZERO: unknown). A
## cell that turned it away shows it on the side it came from:
## GridCell.refused(-Vector2(lost_dir)).
var lost_dir: Vector2i = Vector2i.ZERO
## Where the cross of a particle that is lost in the cell it goes to comes:
## (particle) -> Rect2, its box. Its slide stops there
## (ParticleSpawner.stop_short()). Not set, or no area: it goes to the middle
## of that cell.
var lost_spot: Callable = Callable()
## During on_lost: what `lost_spot` said (no area without it).
var lost_box: Rect2 = Rect2()

var _looks: ReplayLooks = ReplayLooks.new()
var _result: TurnResult = null
var _plan: OperatorEffectPlan = null
var _mode: int = MODE_IDLE
var _step: int = 0
var _t: float = 0.0
var _landed: bool = true
var _moves: Array[Particle] = []


func _init(p_spawner: ParticleSpawner = null, p_step_seconds: float = 0.55, p_move_fraction: float = MOVE_FRACTION) -> void:
	spawner = p_spawner
	step_seconds = maxf(0.01, p_step_seconds)
	move_fraction = clampf(p_move_fraction, 0.01, 1.0)


# ----------------------------------------------------------------------------
# Queries
# ----------------------------------------------------------------------------

## The turn being replayed, or null.
func result() -> TurnResult:
	return _result


## True from begin() to finish() (the looks have a plan).
func has_plan() -> bool:
	return _plan != null


## The step being replayed (the last one during the tail).
func current_step() -> int:
	return _step


## Seconds into the current step (or into the tail).
func step_time() -> float:
	return _t


## True once the current step's particles have arrived.
func is_landed() -> bool:
	return _landed


## True while a step or the tail is playing.
func is_running() -> bool:
	return _mode == MODE_STEP or _mode == MODE_TAIL


## True once the self-clocked replay has played its tail.
func is_done() -> bool:
	return _mode == MODE_DONE


## Seconds a self-clocked replay of `p_result` lasts, tail included.
func duration_of(p_result: TurnResult) -> float:
	if p_result == null:
		return 0.0
	return (float(p_result.steps.size()) + tail_steps) * step_seconds


## The looks' driver (tests read it).
func looks() -> ReplayLooks:
	return _looks


# ----------------------------------------------------------------------------
# Self-clocked
# ----------------------------------------------------------------------------

## Starts replaying `p_result` at its first step.
func play(p_result: TurnResult) -> void:
	begin(p_result)
	if _result == null:
		_mode = MODE_DONE
		return
	if _result.steps.is_empty():
		begin_tail()
	else:
		start_step(0)
	feed()


## Moves the self-clocked replay on by `delta` seconds and writes the frame.
func step(delta: float) -> void:
	var left: float = maxf(0.0, delta)
	var guard: int = 0
	while left > 0.0 and is_running() and guard < 4096:
		guard += 1
		if _mode == MODE_STEP:
			var remaining: float = step_seconds - _t
			if left < remaining:
				advance_step(left)
				left = 0.0
				break
			advance_step(remaining)
			left -= remaining
			if not _landed:
				land()
			if _step + 1 < _result.steps.size():
				start_step(_step + 1)
			else:
				begin_tail()
		elif _mode == MODE_TAIL:
			var tail_left: float = tail_steps * step_seconds - _t
			if left < tail_left:
				advance_tail(left)
				left = 0.0
				break
			advance_tail(tail_left)
			left -= tail_left
			_mode = MODE_DONE
	feed()


# ----------------------------------------------------------------------------
# Driven
# ----------------------------------------------------------------------------

## Starts the looks for `p_result` (a new turn's replay begins). No step
## plays until start_step().
func begin(p_result: TurnResult) -> void:
	_moves.clear()
	_result = p_result
	_step = 0
	_t = 0.0
	_landed = true
	_mode = MODE_IDLE
	if _result == null:
		_looks.finish()
		_plan = null
		return
	_plan = OperatorEffectPlan.build(_result)
	_looks.begin(_plan, spawner, move_fraction)


## Everything moves first; particles heading for the same cell line up on
## their travel line (ParticleSpawner.line_up(), as on the board).
func start_step(index: int) -> void:
	_mode = MODE_STEP
	_t = 0.0
	_landed = false
	_moves.clear()
	_step = index
	var events: Array = _result.steps[index]
	var heading: Dictionary[Vector2i, Array] = {}
	var lost: Dictionary[int, bool] = {}
	for event: Dictionary in events:
		var kind: StringName = event["t"]
		if kind == &"lost" and lost_spot.is_valid():
			lost[event["id"] as int] = true
		if kind != &"move":
			continue
		var id: int = event["id"]
		var to: Vector2i = event["to"]
		var particle: Particle = spawner.get_particle(id)
		if particle == null:
			continue
		particle.cell = to
		if not heading.has(to):
			var new_group: Array[Particle] = []
			heading[to] = new_group
		var group: Array[Particle] = heading[to]
		group.append(particle)
	for to: Vector2i in heading:
		var group: Array[Particle] = heading[to]
		spawner.line_up(group)
		for particle: Particle in group:
			particle.move_from = particle.position
			particle.move_to = spawner.cell_center(to) + particle.stack_offset
			_moves.append(particle)
		if not lost.is_empty():
			spawner.stop_short(group.filter(func(particle: Particle) -> bool: return lost.has(particle.particle_id)), lost_spot)
	# After the moves are known: the step's meetings are found from them.
	_looks.start_step(index)
	if _moves.is_empty():
		land()


## Moves the current step on by `delta`: the slide, then the landing.
## Returns true when the step's time is over (it has landed by then).
func advance_step(delta: float) -> bool:
	if _mode != MODE_STEP:
		return true
	_t += delta
	if not _landed:
		var travelled: float = clampf(_t / (step_seconds * move_fraction), 0.0, 1.0)
		var eased: float = travelled * travelled * (3.0 - 2.0 * travelled)
		for particle: Particle in _moves:
			if is_instance_valid(particle):
				particle.position = particle.move_from.lerp(particle.move_to, eased)
		if travelled >= 1.0:
			land()
	if _t >= step_seconds:
		if not _landed:
			land()
		return true
	return false


## The pause after the last step begins: the looks run on from its end.
func begin_tail() -> void:
	_mode = MODE_TAIL
	_t = 0.0


func advance_tail(delta: float) -> void:
	if _mode == MODE_TAIL:
		_t += delta


## Writes the looks of this moment (ReplayLooks.frame()): during a step
## its fraction; during the tail the last step, fraction 1 + the tail in
## steps, so a window still open eases to its end and is never cut.
func feed() -> void:
	if _plan == null:
		return
	if _mode == MODE_STEP:
		_looks.frame(_step, clampf(_t / step_seconds, 0.0, 1.0), _landed)
	elif _mode == MODE_TAIL or _mode == MODE_DONE:
		_looks.frame(_step, 1.0 + _t / step_seconds, true)


## The particles have arrived: everything else of the step happens.
func land() -> void:
	if _result == null or _step < 0 or _step >= _result.steps.size():
		_landed = true
		return
	_landed = true
	for particle: Particle in _moves:
		if is_instance_valid(particle):
			particle.position = particle.move_to
	_moves.clear()
	var touched: Dictionary[Vector2i, bool] = {}
	var events: Array = _result.steps[_step]
	for event: Dictionary in events:
		var kind: StringName = event["t"]
		match kind:
			&"spawn":
				var spawned: Particle = spawner.spawn(event)
				var spawn_pos: Vector2i = event["pos"]
				touched[spawn_pos] = true
				_call(on_spawn, [spawned, event])
			&"collect":
				var collect_id: int = event["id"]
				spawner.remove(collect_id)
				_call(on_collect, [event])
			&"lost":
				var lost_id: int = event["id"]
				var lost_pos: Vector2i = event["pos"]
				var lost: Particle = spawner.get_particle(lost_id)
				var at: Vector2 = lost.position if lost != null else spawner.cell_center(lost_pos)
				lost_dir = lost.dir if lost != null else Vector2i.ZERO
				lost_box = lost_spot.call(lost) if lost != null and lost_spot.is_valid() else Rect2()
				if lost_box.has_area():
					at = lost_box.get_center()
				spawner.remove(lost_id)
				_call(on_lost, [event, at])
			&"operate":
				_operate(event)
				var op_pos: Vector2i = event["pos"]
				touched[op_pos] = true
				_call(on_operate, [event])
			&"combo":
				_call(on_combo, [event])
			&"entropy":
				_call(on_entropy, [event])
	for pos: Vector2i in touched:
		restack(pos)
	if _plan != null:
		# Each acting operator's own light starts here (lead 0); then, after
		# the restack, the looks read where the outputs' slots are and a Tide
		# leaves what it leaves.
		if light_effects:
			for acted: Dictionary in _plan.of_step(_step):
				_looks.light_up(acted["key"], 0.0, step_seconds)
		_looks.land_step(_step)
	_call(on_landed, [_step])


## The particles of `pos` stand in their slots at once.
func restack(pos: Vector2i) -> void:
	var here: Array[Particle] = spawner.particles_in_cell(pos)
	spawner.line_up(here)
	for particle: Particle in here:
		particle.position = spawner.cell_center(pos) + particle.stack_offset
		particle.move_from = particle.position
		particle.move_to = particle.position


## Ends the replay at once: every bead neutral, no sign (ReplayLooks
## .finish()). The particles stay on the spawner; its owner clears them.
func finish() -> void:
	_looks.finish()
	_plan = null
	_result = null
	_step = 0
	_t = 0.0
	_landed = true
	_moves.clear()
	_mode = MODE_IDLE


# An operator's inputs go, its outputs are applied (an id it keeps) or spawned.
func _operate(event: Dictionary) -> void:
	var pos: Vector2i = event["pos"]
	var removed: Array = event["removed"]
	var outputs: Array = event["outputs"]
	for removed_id: int in removed:
		spawner.remove(removed_id)
	for snapshot: Dictionary in outputs:
		var out_id: int = snapshot["id"]
		var existing: Particle = spawner.get_particle(out_id)
		if existing != null:
			existing.apply_snapshot(snapshot)
			existing.cell = pos
		else:
			spawner.spawn(snapshot)


static func _call(callback: Callable, args: Array) -> void:
	if callback.is_valid():
		callback.callv(args)
