extends RefCounted
## ReplayLooks: the driver that shows on the beads what each operator of a
## replayed turn does (design spec 15.33 "Particles and what operators
## show"; particles plan 2026-11-26 T8a and T8b). It turns the replay
## position (step index, fraction of the step, landed or not) into the
## particles' look values (Particle THE LOOK VALUES: look_scale,
## shown_density, immerse, mark, nudge) and into the signs the spawner draws
## over a bead in an operator's glass; it starts each operator's light
## (light_up()), adds what a Tide leaves behind (land_step()) and finds the
## meetings of each step (start_step()). It has no
## clock of its own: a speed change or a skip needs no rebuild, and the
## replay is not one frame longer. It reads the OperatorEffectPlan and never
## the rules; it changes nothing but drawing.
##
##     const ReplayLooks := preload("res://src/particles/replay_looks.gd")
##     var looks: ReplayLooks = ReplayLooks.new()
##     looks.begin(OperatorEffectPlan.build(result), particle_layer, MOVE_FRACTION)
##     looks.light_up(key, lead, step_seconds) # with the pill's light hit
##     looks.start_step(i)                     # when step i starts, after
##                                             # its particles got move_to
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
##   0 .. GLASS_OUT_STEPS  each OUTPUT comes out of the glass: immerse
##                     1 -> 0. Short, so that what the operator made stands
##                     whole over its sign and glow, with its number, while
##                     it is still on the cell (phone audit #212)
##   0 .. out_steps()  it takes its size and its mark: look_scale from its
##                     start size to 1, mark 0 -> 1 (eased over the output's
##                     own out_steps(): 1.35 steps, or up to its next landing
##                     when an operator takes it sooner)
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
## cell (over_cell()), at Particle.glass_sign_alpha() of the deepest immerse
## there: the sign comes only where the bead's digit has gone. Under
## reduced motion nothing is shown: every look is neutral and no sign is
## drawn (the board lands at once and writes the action word, as before).
## That is the reduced motion setting itself, also with high contrast on
## (where the look level is CONTRAST). In high contrast without reduced
## motion the values are written and the particle draws size, digit and
## place only.
##
## THE LIGHT (ParticleSpawner THE OPERATORS' LIGHT). light_up(key, lead,
## step_seconds) is called with the light hit of the entry `key` (the board:
## ReplayLightPlan.take_due_hits(), `lead` = seconds until the arrival, so
## the effect rises with the pill and peaks on the landing; where the light
## starts at the landing, lead 0). It starts the operator's kind
## (effect_kind()) on its cell with the shape effect_spec() reads from the
## entry, and frame() then tells the spawner each live shape's exact place
## (steps since its landing). A light is never cut: finish() leaves it to
## fall. No light at a level without halos (reduced motion, high contrast).
##
## WHAT IS LEFT BEHIND (ParticleSpawner WHAT IS LEFT BEHIND). land_step()
## adds, once per landing, for each part of a Tide's entry:
##   shatter   a ghost of the bead that is gone, as big as it was in the
##             glass, that drifts GHOST_ON cell on, the way the operator
##             faces; a stack that shatters at once leaves them one behind
##             the other on the line (GHOST_GAP)
##   collapse  a ghost sized for the density that was lost
##             (OperatorEffectPlan.ghost_density()), that drifts GHOST_BACK
##             cell back the way the bead came, from under the bead
##   refine    a skin: one ring round the bead that slips SKIN_BACK cell back
## One act leaves at most GHOSTS_MAX things (a stack of twelve is not twelve
## ghosts), and each ends within REMAINS_REACH cell of the pill's centre, so
## it never reads as a particle lost on the next cell.
## Each has the key "<entry key>:<particle id>", so it is added once and a
## later act never restarts it. They are real-seconds things of the spawner
## and play on after finish(). In high contrast the spawner draws them as a
## fading outline; none under reduced motion
## (ParticleSpawner.remains_shown_at()).
##
## MEETINGS (spec 15.33 "Meetings are a look, never a rule"; ParticleSpawner
## THE MEETINGS). start_step() asks the pure ParticleMeetings, once per
## cascade step, which particles of different types come within
## ParticleMeetings.REACH of each other during the step, from where every
## particle is and where it lands, and hands the spawner the pairs it has
## room for. Each pair has its moment once in a replay (begin() and
## finish() forget them). A meeting is the spawner's, on real seconds: it
## plays on after finish(). None under reduced motion or in high contrast.
## Call start_step() after the step's particles were given their move_to.

const GameTypes := preload("res://src/systems/game_types.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const ParticleMeetings := preload("res://src/ui/look/particle_meetings.gd")

## An Echo's later outputs start at this share of their size.
const PEEL_FROM_SCALE: float = 0.6
## A Prism's outer outputs fan this far off the line (cells).
const FAN_SPREAD: float = 0.22
## Steps after its landing by which an output is out of the glass (0.1 s at
## the usual speed).
const GLASS_OUT_STEPS: float = 0.3
## Steps back from the current one whose entries can still be in their window.
const BACK_STEPS: int = 2
## THE LIGHT: most motes a Kin's light shows, how far the Prism's rays lean
## forward for a sideways FAN_SPREAD (cells), and how much paler than the
## operator colour a Tide's halo is.
const MOTES_MAX: int = 4
const RAY_FORWARD: float = 0.35
const SHED_PALE: float = 0.5
## WHAT IS LEFT BEHIND (cells): how far a shatter's ghost drifts on, a
## collapse's ghost back, a refine's skin back; most things one act leaves
## and the gap between a stack's ghosts on the line; how far from the cell
## centre one may end.
const GHOST_ON: float = 0.35
const GHOST_BACK: float = 0.4
const SKIN_BACK: float = 0.3
const GHOSTS_MAX: int = 3
const GHOST_GAP: float = 0.14
const REMAINS_REACH: float = 0.45

## MEETINGS: false finds none (for the tests that prove nothing but the
## picture depends on them).
static var meetings_enabled: bool = true
## False: start_step() finds no meetings for THIS replay; its driver hands
## its own pairs to the spawner (the title's stage, whose meetings are
## TitleStage.merged_meetings()). The static flag above still wins.
var find_meetings: bool = true

var _plan: OperatorEffectPlan = null
var _spawner: ParticleSpawner = null
var _land: float = 0.6
# id -> where the output starts, relative to its slot (cells): the peel.
var _peel: Dictionary[int, Vector2] = {}
# id -> how far off the line the output is at the top of its fan (cells).
var _fan: Dictionary[int, Vector2] = {}
# ids whose look was set by the last frame().
var _touched: Dictionary[int, bool] = {}
# MEETINGS: the pairs (lower id, higher id) that have had their moment in
# this replay.
var _met: Dictionary[Vector2i, bool] = {}


## Starts a replay: `plan` of its turn, the `spawner` that holds its
## particles (null: values() only) and the part of a step the slide takes.
func begin(plan: OperatorEffectPlan, spawner: ParticleSpawner, land_fraction: float = 0.6) -> void:
	finish()
	_plan = plan
	_spawner = spawner
	_land = clampf(land_fraction, 0.0, 1.0)


## Step `step` starts: its particles have been told where they go (their
## position is where they are, move_to where they land). Finds the step's
## meetings (MEETINGS in the header), once per step, never per frame.
func start_step(_step: int) -> void:
	if not meetings_enabled or not find_meetings or _spawner == null or not is_instance_valid(_spawner):
		return
	if ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings())) <= 0:
		return
	var cell_px: float = maxf(_spawner.cell_size, 0.001)
	var all: Array[Particle] = _spawner.all_particles()
	var moves: Array[Dictionary] = []
	# The leads of the stacks first: they stand for their cell.
	for leads: bool in [true, false]:
		for particle: Particle in all:
			if particle.ring_lead == leads:
				moves.append({"id": particle.particle_id, "type": particle.type, "from": particle.position / cell_px, "to": particle.move_to / cell_px})
	for pair: Dictionary in ParticleMeetings.find(moves, ParticleMeetings.REACH, _spawner.meeting_room(), _spawner.meeting_busy(), _met):
		_spawner.add_meeting(int(pair["a"]), int(pair["b"]))


## The light hit of the entry `key` is due (THE LIGHT in the header): starts
## that operator's light on its cell. `lead` = real seconds until its
## landing, `step_seconds` = real seconds of one cascade step now.
func light_up(key: String, lead: float, step_seconds: float) -> void:
	if _plan == null or _spawner == null or not is_instance_valid(_spawner) or not _plan.has(key):
		return
	if not LookLevel.halos_shown(LookLevel.of_settings(ThemePalette.settings())):
		return
	var entry: Dictionary = _plan.entry(key)
	var kind: StringName = effect_kind(int(entry["op"]))
	if kind == &"":
		return
	var spec: Dictionary = effect_spec(entry)
	_spawner.add_operator_effect(kind, _spawner.cell_center(entry["cell"]), spec["color"], key, spec, lead, step_seconds)


## The light of an operator type: ParticleSpawner.EFFECT_GATHER (Kin),
## _SHED (Tide), _ECHO (Echo) or _SPLIT (Prism); &"" for anything else.
static func effect_kind(op: int) -> StringName:
	match op:
		GameTypes.OpType.ADDER:
			return ParticleSpawner.EFFECT_GATHER
		GameTypes.OpType.SUBTRACTOR:
			return ParticleSpawner.EFFECT_SHED
		GameTypes.OpType.MULTIPLIER:
			return ParticleSpawner.EFFECT_ECHO
		GameTypes.OpType.DIVIDER:
			return ParticleSpawner.EFFECT_SPLIT
	return &""


## What the light of `entry` (one of the plan's) shows, for
## ParticleSpawner.add_operator_effect(): `color` (the halo) and the shape
## of its kind. Pure but for the palette.
##   Kin    color = the first merged particle's type colour; type; motes = a
##          mote per merged input (at most MOTES_MAX); sides = where the
##          inputs came from
##   Tide   color = the operator colour, paler
##   Echo   color = the operator colour; type = the first copied particle's;
##          rings = its copies less one; out = the way out
##   Prism  color = the first split particle's type colour; from = the entry
##          side; rays = per output of the first split {dir (leaning forward
##          by RAY_FORWARD, sideways by its place in the fan), color (its type)}
static func effect_spec(entry: Dictionary) -> Dictionary:
	var op: int = int(entry["op"])
	var out: Vector2 = Vector2(entry["out_dir"] as Vector2i)
	var across: Vector2 = Vector2(-out.y, out.x)
	var sides: Array[Vector2] = []
	var in_dirs: Array = entry.get("in_dirs", [])
	for dir: Vector2i in in_dirs:
		sides.append(-Vector2(dir))
	var parts: Array = entry["parts"]
	var spec: Dictionary = {"color": ThemePalette.operator_color(op)}
	match op:
		GameTypes.OpType.ADDER:
			var motes: int = 0
			for part: Dictionary in parts:
				if part["kind"] != GameTypes.KIND_MERGE:
					continue
				var inputs: Array = part["inputs"]
				var outputs: Array = part["outputs"]
				if motes == 0 and not outputs.is_empty():
					spec["type"] = int(outputs[0]["type"])
					spec["color"] = ThemePalette.particle_color(int(outputs[0]["type"]))
				motes += inputs.size()
			spec["motes"] = mini(motes, MOTES_MAX)
			spec["sides"] = sides
		GameTypes.OpType.SUBTRACTOR:
			spec["color"] = ThemePalette.operator_color(op).lightened(SHED_PALE)
		GameTypes.OpType.MULTIPLIER:
			for part: Dictionary in parts:
				var outputs: Array = part["outputs"]
				if part["kind"] == GameTypes.KIND_DUPLICATE and not outputs.is_empty():
					spec["type"] = int(outputs[0]["type"])
					spec["rings"] = maxi(1, outputs.size() - 1)
					break
			spec["out"] = out
		GameTypes.OpType.DIVIDER:
			var rays: Array[Dictionary] = []
			for part: Dictionary in parts:
				var outputs: Array = part["outputs"]
				if part["kind"] != GameTypes.KIND_FRAGMENT or outputs.is_empty():
					continue
				var inputs: Array = part["inputs"]
				if not inputs.is_empty():
					spec["color"] = ThemePalette.particle_color(int(inputs[0]["type"]))
				var count: int = outputs.size()
				for index: int in count:
					var lean: float = lerpf(-FAN_SPREAD, FAN_SPREAD, float(index) / float(count - 1)) if count > 1 else 0.0
					rays.append({"dir": (out * RAY_FORWARD + across * lean).normalized(), "color": ThemePalette.particle_color(int(outputs[index]["type"]))})
				break
			spec["rays"] = rays
			spec["from"] = sides[0] if not sides.is_empty() else -out
	return spec


# WHAT IS LEFT BEHIND: adds the remains of a Tide's `entry` at its landing.
func _leave_remains(entry: Dictionary, cell_px: float) -> void:
	if int(entry["op"]) != GameTypes.OpType.SUBTRACTOR:
		return
	var cell: Vector2i = entry["cell"]
	var centre: Vector2 = _spawner.cell_center(cell)
	var facing: Vector2 = Vector2(entry["out_dir"] as Vector2i)
	var parts: Array = entry["parts"]
	var gone: int = 0
	for part: Dictionary in parts:
		if part["kind"] == GameTypes.KIND_SHATTER:
			gone += (part["inputs"] as Array).size()
	var stack: float = ParticleSpawner.stack_scale(gone).x
	var ghosts: int = 0
	for part: Dictionary in parts:
		var kind: StringName = part["kind"]
		var inputs: Array = part["inputs"]
		for record: Dictionary in inputs:
			var id: int = int(record["id"])
			var came: Vector2 = Vector2(record.get("dir", entry["out_dir"]) as Vector2i)
			var spec: Dictionary = {"type": int(record["type"]), "cell": cell, "op": int(entry["op"]), "dir": entry["out_dir"]}
			match kind:
				GameTypes.KIND_SHATTER:
					if ghosts >= GHOSTS_MAX:
						continue
					var drawn: float = Particle.radius_for(int(record["density"]), cell_px) * stack
					spec["kind"] = ParticleSpawner.REMAINS_GHOST
					spec["pos"] = centre - facing * cell_px * GHOST_GAP * float(ghosts)
					spec["drift"] = facing * cell_px * GHOST_ON
					spec["radius"] = drawn * Particle.glass_scale(drawn, cell_px, 1.0)
					ghosts += 1
				GameTypes.KIND_COLLAPSE, GameTypes.KIND_REFINE:
					var particle: Particle = _spawner.get_particle(id)
					if particle == null or ghosts >= GHOSTS_MAX:
						continue
					ghosts += 1
					spec["pos"] = particle.position
					if kind == GameTypes.KIND_COLLAPSE:
						spec["kind"] = ParticleSpawner.REMAINS_GHOST
						spec["drift"] = -came * cell_px * GHOST_BACK
						spec["radius"] = Particle.radius_for(OperatorEffectPlan.ghost_density(part), cell_px) * absf(particle.scale.x)
					else:
						spec["kind"] = ParticleSpawner.REMAINS_SKIN
						spec["drift"] = -came * cell_px * SKIN_BACK
						spec["radius"] = particle.drawn_radius()
				_:
					continue
			# It ends inside REMAINS_REACH of the pill, wherever its bead sat.
			var ends: Vector2 = (spec["pos"] as Vector2) + (spec["drift"] as Vector2) - centre
			spec["drift"] = centre + ends.limit_length(cell_px * REMAINS_REACH) - (spec["pos"] as Vector2)
			_spawner.add_remains("%s:%d" % [entry["key"], id], spec)


## Step `step` has landed and the board has applied its events and lined
## the cell up again: reads where each peeling or fanning output's slot is,
## and adds what a Tide left behind (WHAT IS LEFT BEHIND in the header).
func land_step(step: int) -> void:
	if _plan == null or _spawner == null or not is_instance_valid(_spawner):
		return
	# The looks' cell (ParticleSpawner.look_cell(): the cell on the board).
	var cell_px: float = maxf(_spawner.look_cell(), 0.001)
	var leaves: bool = ParticleSpawner.remains_shown_at(LookLevel.of_settings(ThemePalette.settings()), ThemePalette.reduced_motion())
	for entry: Dictionary in _plan.of_step(step):
		if leaves:
			_leave_remains(entry, cell_px)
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
	# THE LIGHT: each live shape is told its place, in steps since its landing.
	for key: String in _spawner.act_keys():
		if not _plan.has(key):
			continue
		var n: int = int(_plan.entry(key)["step"])
		var after: float = float(step) + fraction - (float(n) + _land)
		if n == step:
			after = maxf(after, 0.0) if landed else minf(after, -0.000001)
		_spawner.set_act_progress(key, after)
	var now: Dictionary[int, Dictionary] = {}
	# The reduced motion setting itself, not the look level: high contrast
	# beats reduced motion there, but never brings the motion back.
	if not ThemePalette.reduced_motion():
		now = values(step, fraction, landed)
	for id: int in _touched:
		if not now.has(id):
			var gone: Particle = _spawner.get_particle(id)
			if gone != null:
				gone.clear_look()
	# Nudges are looks (look_cell()); the cell test is a position (cell_size).
	var cell_px: float = _spawner.look_cell()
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
		var shown: float = Particle.glass_sign_alpha(immerse)
		if shown > 0.0 and over_cell(particle.position + particle.nudge, cell, _spawner.cell_size):
			if not signs.has(cell) or float(signs[cell]["alpha"]) < shown:
				signs[cell] = {"cell": cell, "op": op, "dir": look["dir"], "alpha": shown}
	_touched = touched
	var list: Array[Dictionary] = []
	list.assign(signs.values())
	_spawner.set_signs(list)


## Ends the looks at once (a skip, the end of a replay): every particle is
## neutral, no sign is drawn, and frame() does nothing until the next
## begin(). The operators' lights and what was left behind are the
## spawner's and are not touched.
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
	_met = {}
	_plan = null
	_spawner = null


## True while a bead drawn at layer pixel `at` has its centre on `cell`:
## only then is the operator's sign drawn over it (a bead that has left the
## cell covers no sign).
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
			var inside: float = 1.0 - _ease(after / minf(GLASS_OUT_STEPS, span))
			var nudge: Vector2 = _peel.get(id, Vector2.ZERO) * (1.0 - settle) + _fan.get(id, Vector2.ZERO) * swing
			_put(out, id, entry, lerpf(start_scale(part, index), 1.0, done), shown, inside, done, nudge)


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
