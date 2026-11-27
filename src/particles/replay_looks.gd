extends RefCounted
## ReplayLooks: the driver that shows on the beads what each operator of a
## replayed turn does (design spec 15.33 "Particles and what operators
## show"; particles plan 2026-11-26 T8a). It turns the replay position (step
## index, fraction of the step, landed or not) into the particles' look
## values (Particle THE LOOK VALUES: look_scale, shown_density, immerse,
## mark, nudge) and into the signs the spawner draws over a bead in an
## operator's glass. It has no clock of its own: a speed change or a skip
## needs no rebuild, and the replay is not one frame longer. It reads the
## OperatorEffectPlan and never the rules; it changes nothing but drawing.
##
##     const ReplayLooks := preload("res://src/particles/replay_looks.gd")
##     var looks: ReplayLooks = ReplayLooks.new()
##     looks.begin(OperatorEffectPlan.build(result), particle_layer, MOVE_FRACTION)
##     looks.start_step(i)                     # when step i starts
##     looks.land_step(i)                      # after the landing's events
##                                             # and the restack of step i
##     looks.frame(step, fraction, landed)     # every frame of the replay
##     looks.finish()                          # a skip, the end of the replay
##
## Whoever steps a log calls it (the board's replay; the tutorial stage
## after plan T9). `land_fraction` is the part of a step the slide takes
## (the board's MOVE_FRACTION), so the landing L of step n is at n +
## land_fraction steps.
##
## THE WINDOW of one entry (OperatorEffectPlan THE WINDOW), with `after` =
## steps since its landing:
##   -IN_STEPS .. 0    each INPUT of a part goes into the glass: immerse
##                     0 -> 1 (eased), under the operator's sign and colour
##   0 .. out_steps()  each OUTPUT comes out: immerse 1 -> 0, mark 0 -> 1,
##                     look_scale from its start size to 1 (all eased over
##                     the output's own out_steps(): 1.35 steps, or up to
##                     its next landing when an operator takes it sooner)
##   0 .. COUNT_STEPS  the digit counts (OperatorEffectPlan.shown_density())
##   0 .. PLACE_STEPS  the place settles (nudge)
## A passing particle gets nothing. Per kind:
##   merge      starts at the size of its largest input; counts through the
##              real partial sums
##   refine     the mark only
##   collapse   starts at its old size; counts down one by one
##   duplicate  the outputs start on the cell centre and peel apart along
##              the line into their slots; the first starts at the input's
##              size, the others at PEEL_FROM_SCALE
##   fragment   the outputs start on the cell centre and slide to their
##              slots while they fan out sideways and come back: output i of
##              N is off the line by spread_i x sin(pi x v), spread from
##              -FAN_SPREAD to +FAN_SPREAD cell (0 for N = 1), v over
##              PLACE_STEPS
## A bead that two entries hold at once (the end of one's Out, the next
## one's In, PLACE_STEPS .. 1 step apart) takes the deeper immerse and that
## operator's sign, and the first one's other values.
##
## values() is the pure part (no node is read or written): the tests step
## it by hand. land_step() reads, once per landing, the slots the board gave
## the outputs (their stack_offset), which is where a peel or a fan ends.
## frame() writes the values to the particles, puts every particle that
## left its window back to neutral, and hands the spawner the signs: one
## per operator cell that has a bead in its glass whose centre is on that
## cell (over_cell()), at the deepest immerse there. A bead that has slid
## on still eases out of the glass, but it covers no sign. Under
## reduced motion (LookLevel.REDUCED) nothing is shown: every look is
## neutral and no sign is drawn (the board lands at once and writes the
## action word, as before). In high contrast the values are written and the
## particle draws size, digit and place only.

const GameTypes := preload("res://src/systems/game_types.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")

## An Echo's later outputs start at this share of their size.
const PEEL_FROM_SCALE: float = 0.6
## A Prism's outer outputs fan this far off the line (cells).
const FAN_SPREAD: float = 0.22
## Steps back from the current one whose entries can still be in their window.
const BACK_STEPS: int = 2

var _plan: OperatorEffectPlan = null
var _spawner: ParticleSpawner = null
var _land: float = 0.6
# id -> where the output starts, relative to its slot (cells): the peel.
var _peel: Dictionary[int, Vector2] = {}
# id -> how far off the line the output is at the top of its fan (cells).
var _fan: Dictionary[int, Vector2] = {}
# ids whose look was set by the last frame().
var _touched: Dictionary[int, bool] = {}


## Starts a replay: `plan` of its turn, the `spawner` that holds its
## particles (null: values() only) and the part of a step the slide takes.
func begin(plan: OperatorEffectPlan, spawner: ParticleSpawner, land_fraction: float = 0.6) -> void:
	finish()
	_plan = plan
	_spawner = spawner
	_land = clampf(land_fraction, 0.0, 1.0)


## Step `step` starts (its particles set off). Nothing to do yet; the
## meetings of plan T10 are found here, once per step.
func start_step(_step: int) -> void:
	pass


## Step `step` has landed and the board has applied its events and lined
## the cell up again: reads where each peeling or fanning output's slot is.
func land_step(step: int) -> void:
	if _plan == null or _spawner == null or not is_instance_valid(_spawner):
		return
	var cell_px: float = maxf(_spawner.cell_size, 0.001)
	for entry: Dictionary in _plan.of_step(step):
		var facing: Vector2 = Vector2(entry["out_dir"] as Vector2i)
		var across: Vector2 = Vector2(-facing.y, facing.x)
		var parts: Array = entry["parts"]
		for part: Dictionary in parts:
			var kind: StringName = part["kind"]
			if kind != GameTypes.KIND_DUPLICATE and kind != GameTypes.KIND_FRAGMENT:
				continue
			var outputs: Array = part["outputs"]
			var count: int = outputs.size()
			for index: int in count:
				var id: int = int(outputs[index]["id"])
				var particle: Particle = _spawner.get_particle(id)
				if particle == null:
					continue
				# From the cell centre to its slot.
				_peel[id] = -particle.stack_offset / cell_px
				if kind == GameTypes.KIND_FRAGMENT and count > 1:
					_fan[id] = across * lerpf(-FAN_SPREAD, FAN_SPREAD, float(index) / float(count - 1))


## One frame of the replay at step `step`, `fraction` 0..1 of it, `landed`
## once its particles have arrived: writes the looks and the signs.
func frame(step: int, fraction: float, landed: bool) -> void:
	if _plan == null or _spawner == null or not is_instance_valid(_spawner):
		return
	var now: Dictionary[int, Dictionary] = {}
	if LookLevel.of_settings(ThemePalette.settings()) != LookLevel.REDUCED:
		now = values(step, fraction, landed)
	for id: int in _touched:
		if not now.has(id):
			var gone: Particle = _spawner.get_particle(id)
			if gone != null:
				gone.clear_look()
	var cell_px: float = _spawner.cell_size
	var signs: Dictionary[Vector2i, Dictionary] = {}
	var touched: Dictionary[int, bool] = {}
	for id: int in now:
		var particle: Particle = _spawner.get_particle(id)
		if particle == null:
			continue
		var look: Dictionary = now[id]
		var immerse: float = look["immerse"]
		var op: int = look["op"]
		particle.set_look(look["scale"], look["density"], immerse, ThemePalette.operator_color(op), look["mark"], (look["nudge"] as Vector2) * cell_px)
		touched[id] = true
		var cell: Vector2i = look["cell"]
		if immerse > 0.0 and over_cell(particle.position + particle.nudge, cell, cell_px):
			if not signs.has(cell) or float(signs[cell]["alpha"]) < immerse:
				signs[cell] = {"cell": cell, "op": op, "dir": look["dir"], "alpha": immerse}
	_touched = touched
	var list: Array[Dictionary] = []
	list.assign(signs.values())
	_spawner.set_signs(list)


## Ends the looks at once (a skip, the end of a replay): every particle is
## neutral, no sign is drawn, and frame() does nothing until the next begin().
func finish() -> void:
	if _spawner != null and is_instance_valid(_spawner):
		for id: int in _touched:
			var particle: Particle = _spawner.get_particle(id)
			if particle != null:
				particle.clear_look()
		_spawner.set_signs([] as Array[Dictionary])
	_touched = {}
	_peel = {}
	_fan = {}
	_plan = null
	_spawner = null


## True while a bead drawn at layer pixel `at` has its centre on `cell`:
## only then is the operator's sign drawn over it (a bead that has left the
## cell still eases out of the glass, but covers no sign).
static func over_cell(at: Vector2, cell: Vector2i, cell_px: float) -> bool:
	return Rect2(Vector2(cell) * cell_px, Vector2(cell_px, cell_px)).has_point(at)


## The look of every particle that is in a window at this replay position,
## by id: {scale: float, density: int (-1 = the real one), immerse: float,
## mark: float, nudge: Vector2 (cells), op: int, cell: Vector2i,
## dir: Vector2i} (the operator that holds it: its type, cell and facing).
## Pure. A particle that is not in the result is neutral.
func values(step: int, fraction: float, landed: bool) -> Dictionary[int, Dictionary]:
	var out: Dictionary[int, Dictionary] = {}
	if _plan == null:
		return out
	var at: float = float(step) + fraction
	for n: int in range(maxi(0, step - BACK_STEPS), step + 1):
		for entry: Dictionary in _plan.of_step(n):
			var after: float = at - (float(n) + _land)
			if n == step:
				# The landing itself decides the side, not the fraction.
				after = maxf(after, 0.0) if landed else minf(after, -0.000001)
			if after < 0.0:
				_going_in(out, entry, after)
			else:
				_coming_out(out, entry, after)
	return out


func _going_in(out: Dictionary[int, Dictionary], entry: Dictionary, after: float) -> void:
	if after <= -OperatorEffectPlan.IN_STEPS:
		return
	var level: float = _ease((after + OperatorEffectPlan.IN_STEPS) / OperatorEffectPlan.IN_STEPS)
	var parts: Array = entry["parts"]
	for part: Dictionary in parts:
		var inputs: Array = part["inputs"]
		for record: Dictionary in inputs:
			_put(out, int(record["id"]), entry, 1.0, -1, level, 1.0, Vector2.ZERO)


func _coming_out(out: Dictionary[int, Dictionary], entry: Dictionary, after: float) -> void:
	var settle: float = _ease(after / OperatorEffectPlan.PLACE_STEPS)
	var swing: float = sin(PI * clampf(after / OperatorEffectPlan.PLACE_STEPS, 0.0, 1.0))
	var parts: Array = entry["parts"]
	for part: Dictionary in parts:
		var outputs: Array = part["outputs"]
		var shown: int = OperatorEffectPlan.shown_density(part, after)
		for index: int in outputs.size():
			var record: Dictionary = outputs[index]
			var id: int = int(record["id"])
			var span: float = OperatorEffectPlan.out_steps(entry, id)
			if span <= 0.0 or after >= span:
				continue
			var done: float = _ease(after / span)
			var nudge: Vector2 = _peel.get(id, Vector2.ZERO) * (1.0 - settle) + _fan.get(id, Vector2.ZERO) * swing
			_put(out, id, entry, lerpf(start_scale(part, index), 1.0, done), shown, 1.0 - done, done, nudge)


## The share of its own size at which output `index` of `part` starts (see
## the header's list per kind).
static func start_scale(part: Dictionary, index: int) -> float:
	var inputs: Array = part.get("inputs", [])
	var outputs: Array = part.get("outputs", [])
	if inputs.is_empty() or index < 0 or index >= outputs.size():
		return 1.0
	var own: float = Particle.radius_for(int(outputs[index]["density"]), 1.0)
	var kind: StringName = part.get("kind", &"")
	if kind == GameTypes.KIND_MERGE or kind == GameTypes.KIND_COLLAPSE or (kind == GameTypes.KIND_DUPLICATE and index == 0):
		var largest: int = 1
		for record: Dictionary in inputs:
			largest = maxi(largest, int(record["density"]))
		return Particle.radius_for(largest, 1.0) / own
	if kind == GameTypes.KIND_DUPLICATE:
		return PEEL_FROM_SCALE
	return 1.0


# Writes one look into `out`; a particle that is there already (two windows
# at once) takes the deeper immerse with its operator and keeps the rest.
func _put(out: Dictionary[int, Dictionary], id: int, entry: Dictionary, scale: float, density: int, immerse: float, mark: float, nudge: Vector2) -> void:
	if out.has(id):
		var held: Dictionary = out[id]
		if immerse > float(held["immerse"]):
			held["immerse"] = immerse
			held["op"] = int(entry["op"])
			held["cell"] = entry["cell"]
			held["dir"] = entry["out_dir"]
		return
	out[id] = {
		"scale": scale, "density": density, "immerse": immerse, "mark": mark, "nudge": nudge,
		"op": int(entry["op"]), "cell": entry["cell"], "dir": entry["out_dir"],
	}


static func _ease(x: float) -> float:
	var t: float = clampf(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
