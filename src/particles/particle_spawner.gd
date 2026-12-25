extends Node2D
## The board's "ParticleLayer": creates and owns the particle visuals of the
## cascade replay and draws the short effects around them (collect, lost,
## floating texts, the operators' light) and what a Tide leaves behind.
##
##     const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
##
## The board feeds it TurnResult events: spawn() for "spawn" events and for
## new "operate" outputs, remove() for collected / lost / consumed particles.
## Positions are pixels inside the board (cell (0, 0) starts at the origin).
##
## STACKS (spec 15.33 "one baseline"): the particles that share a cell sit on
## their own travel line, never in a ring. Whoever moves particles (the
## board's replay, the tutorial stage) hands the particles of ONE cell, in
## the order they arrive, to line_up(): it asks StackLine where each goes
## and sets its stack_offset, scale (line_scale(): stack_scale(), smaller
## where a short line must fit as a row of whole beads), ring_lead,
## show_droplets and show_digit, and orders them as children so a line is
## drawn from its back and its lead is whole. The caller then sets the
## positions (cell_center(cell) + stack_offset).
## Once per cascade step it calls settle_rings(), which tells the particles
## how many are on the board (their rings thin out on a crowded board, spec
## 15.33; the particles draw their own rings).
##
## SIGNS (spec 15.33 "in the glass"): this layer is drawn over the
## operators, so a bead on an operator's cell covers the pill's sign, which
## is the operator's cue that is not colour. The child "Signs" (above the
## particles, under the effects) draws the sign again over such a bead, with
## the pill's own OperatorView.draw_marks(). The replay's driver
## (ReplayLooks) hands the list each frame with set_signs(): one {cell, op,
## dir, alpha} per operator cell that holds a bead in its glass. `sign_lit`
## (a Callable: cell -> 0..1) tells how lit that pill is, so the sign has
## the pill's own colour; without it the sign is drawn lit.
## `signs_facing` false draws every sign (also one over a Tide's ghost) with
## no facing, for pills that have none (the title's stage).
##
## NUMBERS (phone audit 2026-12-22, #174 and #211; the rules are the pure
## BeadNumbers): a bead big enough carries its own number; for a line of
## smaller ones the child "Numbers" (above the signs, under the effects)
## writes it on one small dark plate beside them, in the particles' colour,
## that goes with them. Once per landing (after line_up(), with the next
## drawing) it is settled on which side of the line it stands
## (Particle.number_side): whole inside `number_room` (the grid, in layer
## pixels), off the other plates and, where the caller gives `place_free` (a Callable: Rect2 -> bool), off what the cells
## draw. On its way it fades before another line's plate and before the boxes
## of `number_keep_off` (the board: the Observers' numbers). Every plate is in
## one triangle list. None in the wireframe, none
## while `number_plates` is false (a stage that says its numbers itself).
##
## FLOATING TEXTS (EFFECT_TEXT: "+20", "9 at most: 3 lost"): words of at
## least 12 px on a dark plate of their own, so they are read over beads,
## rings and light. They rise TEXT_RISE cell while they last (not under
## reduced motion). Where they stand is the caller's to choose (the board:
## FLOATING TEXTS in game_board.gd).
##
## THE OPERATORS' LIGHT (spec 15.33, particles plan T8b): four effect kinds,
## one per operator, started by the replay's driver (ReplayLooks.light_up())
## with the pill's own light hit, so both rise together and peak on the
## landing. add_operator_effect() plays one for OPERATOR_EFFECT_SECONDS
## (1.5 s: rise 0.5 s to the landing, hold 0.5 s, fall 0.5 s; with the usual
## 1.0 s it would fall from the landing on). They are ordinary effects (ONE
## PER SPOT, THE DOZEN, drop_waiting()) drawn on the additive child
## "Lights", which is UNDER the particles (the beads ride over the light):
##   EFFECT_GATHER  Kin: one HALO quad in the particle type's colour on the
##                  pill, GATHER_REACH x 2 cells wide, alpha GATHER_ALPHA,
##                  and up to 4 small motes of that type's shape that ride
##                  in from the sides the inputs came from and are gone by
##                  the landing
##   EFFECT_SHED    Tide: a pale halo of the operator colour, alpha SHED_ALPHA
##   EFFECT_ECHO    Echo: a halo in the operator colour and up to 3 thin
##                  rings of the particle's shape that grow out of the pill
##                  towards the way out, one after the other, after the landing
##   EFFECT_SPLIT   Prism: a thin pale line from the entry side to the pill
##                  centre before the landing, then a thin ray from the
##                  pill's end towards each output's place in the fan (at
##                  most 5, SPLIT_RAY cell long, its outer half fainter),
##                  each in its output's own colour, alpha SPLIT_ALPHA; the
##                  Prism's aura fans the same way (aura_prism.gdshaderinc)
## The halo follows effect_alpha(). Each HIT of a spot also adds an ACT (the
## effect's "acts", at most ACTS_MAX): the shape of that one landing, with
## its own key (the light plan's), its own real-seconds age and envelope
## (act_alpha(), the same 1.5 s) and its own progress `u`, in cascade steps
## since its landing (negative before it). So a second hit never starts the
## first one's shape over and never cuts it; a hit over ACTS_MAX only makes
## the halo rise on. `u` runs by itself (a step every `step_seconds` given
## at the hit), but while the replay's driver sets the exact value each
## frame (set_act_progress(); the frame it was told, it does not run), a
## speed change keeps the shapes with the beads.
## Only geometry reads `u` (how far a ring or a ray has grown, held at its
## end); every alpha is an envelope on real seconds. What comes before the
## landing (the motes, the entry line) follows the act's own rise.
##
## WHAT IS LEFT BEHIND (spec 15.33): a Tide's shed ghost (REMAINS_GHOST: a
## bead with no digit) and shed skin (REMAINS_SKIN: one ring of the
## particle's shape). They are NOT effects: add_remains() puts each in its
## own short list under its own key, the board's driver adds them at the
## landing (ReplayLooks.land_step()), a second hit adds its own and
## restarts none, and at most REMAINS_MAX (8) are alive (one more is not
## drawn). Each starts at Particle.GLASS_ALPHA, the alpha the bead had in
## the glass, drifts by its `drift`, a ghost shrinks to GHOST_END_SCALE, and
## falls to nothing over StageLight.FALL_SECONDS of real time
## (remains_alpha()). They are drawn by the first child "Remains", under
## the particles; while a ghost is over its operator's cell the pill's sign
## is drawn again over it (SIGNS), until the operators change
## (drop_remains_signs()). effect_count(), effects_of() and
## dropped_effects() do not count them. In high contrast each is drawn as a
## fading outline of the particle's shape in its colour (no fill, no tint;
## remains_outline()). Nothing is drawn of them under reduced motion, with
## high contrast or without (remains_shown_at(); the driver adds none there).
##
## THE MEETINGS (spec 15.33 "Meetings are a look, never a rule"; the rules
## are the pure ParticleMeetings, src/ui/look/particle_meetings.gd). When
## two particles of different types pass near each other or travel together
## each takes a little of the other's colour for MEETING_SECONDS (1.0 s of
## real time, the usual envelope: rise 0.5 s, fall 0.5 s). The replay's
## driver finds the pairs once per cascade step (ReplayLooks.start_step())
## and calls add_meeting(a, b). They are their own short list, NOT effects:
## effect_count(), effects_of() and dropped_effects() do not count them, and
## they take nothing from the dozen. At most ParticleMeetings.cap_for() are
## alive (6 at Full, 3 at Light; meeting_room()); one more is not added
## (its moment passes, so it cannot wait). A particle is in one at a time
## (meeting_busy()). Each frame a meeting follows its two beads; when one is
## collected or removed that end stays where it was and the light finishes
## its fall. Drawn on the additive "Lights" child, under the beads:
##   Full   a thread: one soft quad between the two centres, the first
##          particle's colour at its end and the second's at the other,
##          alpha meeting_thread_alpha(): MEETING_THREAD_ALPHA x light x
##          near, where near eases (at the light rate, 1 / LIGHT_EASE_MIN a
##          second) toward 1 - length / MEETING_THREAD_CELLS cells, so a
##          bead that jumps (a restack, a collect) never cuts the thread;
##          under 1 px between the centres only the span is skipped; on each bead a HALO quad of the
##          OTHER's colour, MEETING_HALO_REACH radii wide, alpha
##          MEETING_HALO_ALPHA x light; and each bead's rings lean halfway
##          to the other's colour (Particle.ring_lean; no new ring)
##   Light  the two halos only
##   reduced motion, high contrast: none is added and none is drawn
## Only the two particles' own colours: no white, no red, nothing shakes. A
## bead's body, shape and digit are never recoloured.
##
## LIGHT (Dark Stage, spec "no flash"): every effect lasts at least
## StageLight.effect_seconds(duration) (1.0 s) and its colour alpha is
## multiplied by effect_alpha() = StageLight.envelope(age, dur): it rises
## over UiStyle.LIGHT_EASE_MIN, holds and falls over LIGHT_EASE_MIN. An
## effect's "age" (its light and its life) runs in real seconds, never
## scaled by time_scale; its "motion" (the ring that grows, the word that rises:
## its shape, t = motion / shape, held at its end) runs at time_scale. No
## effect pops to full and none shakes anything; the board never asks for
## red.
##
## ONE PER SPOT (the light budget): an effect asked for where one of the
## same kind still plays (same kind, same pixel) is hit again instead of
## stacked, like a StageLight hit while lit: it takes the new colour, text,
## size and duration, its shape starts over (an operator's light gets one
## more act instead), and its light rises on from where it is (its age is
## set on the rising side of the envelope at its current alpha, and its
## "dur" is that age plus a whole new life), so it never dips and never
## pops. Effects live 1.0 s of real time; at a fast cascade speed one
## operator acts many times in that second, and stacking would pile copies
## up without limit.
##
## THE DOZEN (the light budget): while the light is on (not under reduced
## motion or in high contrast, where there is no glow to bound and nothing
## is held back) at most MAX_LIT_EFFECTS (12) effects play at once, and no
## effect that means something is ever left out. One asked for at a new
## spot while a dozen play waits, dark and still (its age and motion do not
## run), and starts, in the order asked, as soon as one of the dozen ends
## (its "waiting" key is true until then; a re-hit of its spot updates it).
## Only the ambient EFFECT_SPAWN glint, which marks a particle that is drawn
## anyway, gives way instead of waiting. None is cut short, which would pop.
## At the normal speeds a wave's effects spread over seconds and the dozen
## is not reached; at 64x a whole wave's effects fall into one second.
## dropped_effects() counts what was not shown, by kind. When a replay ends
## the board calls drop_waiting(): effects still waiting (at a high speed the
## queue outlasts the replay) are cut, so nothing plays on after the turn;
## they are never lit yet, so no light is cut.

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StackLine := preload("res://src/particles/stack_line.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const BeadTextures := preload("res://src/ui/look/bead_textures.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const ParticleMeetings := preload("res://src/ui/look/particle_meetings.gd")
const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const Plate := preload("res://src/ui/look/plate.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")

## Effects at which an ambient effect gives way (THE DOZEN).
const MAX_LIT_EFFECTS: int = 12

const EFFECT_RING: StringName = &"ring"
const EFFECT_COLLECT: StringName = &"collect"
const EFFECT_LOST: StringName = &"lost"
const EFFECT_SPAWN: StringName = &"spawn"
const EFFECT_FLASH: StringName = &"flash"
const EFFECT_TEXT: StringName = &"text"
## How far a floating text rises while it lasts (cells).
const TEXT_RISE: float = 0.2
## THE OPERATORS' LIGHT: one kind per operator (ids, never shown as text).
const EFFECT_GATHER: StringName = &"gather"
const EFFECT_SHED: StringName = &"shed"
const EFFECT_ECHO: StringName = &"echo_rings"
const EFFECT_SPLIT: StringName = &"split"
## Real seconds an operator's light lives (rise, hold, fall: 0.5 s each).
const OPERATOR_EFFECT_SECONDS: float = 1.5
## Shapes (acts) one operator's light holds at once.
const ACTS_MAX: int = 3
## Half width of an operator's halo (cells) and each kind's alpha.
const GATHER_REACH: float = 0.6
const GATHER_ALPHA: float = 0.35
const SHED_ALPHA: float = 0.25
const ECHO_ALPHA: float = 0.25
const ECHO_RING_ALPHA: float = 0.45
const SPLIT_ALPHA: float = 0.4
## The Kin's motes: radius (cells), most at once, and how far apart they
## ride side by side (cells).
const MOTE_RADIUS: float = 0.045
const MOTES_MAX: int = 4
const MOTE_GAP: float = 0.1
## The Echo's rings: most at once, the first one's final radius and how much
## wider each next one ends (cells), how far they follow the outputs
## (cells), the steps between two rings and the steps one takes to grow.
const ECHO_RINGS_MAX: int = 3
const ECHO_RING_RADIUS: float = 0.3
const ECHO_RING_WIDER: float = 0.07
const ECHO_RING_TRAVEL: float = 0.3
const ECHO_RING_APART: float = 0.2
const SHAPE_STEPS: float = 0.85
## The Prism's rays: most at once, their length and where they start (cells
## from the centre: the pill's end), their width (cells) and how bright
## their outer half is.
const SPLIT_RAYS_MAX: int = 5
const SPLIT_RAY: float = 0.6
const SPLIT_RAY_FROM: float = 0.4
const SPLIT_RAY_WIDTH: float = 0.018
const SPLIT_RAY_TAIL: float = 0.45

## WHAT IS LEFT BEHIND: the two kinds, the most alive at once, and the share
## of its size a ghost shrinks to.
const REMAINS_GHOST: StringName = &"ghost"
const REMAINS_SKIN: StringName = &"skin"
const REMAINS_MAX: int = 8
const GHOST_END_SCALE: float = 0.3
const SKIN_END_SCALE: float = 1.2

## THE MEETINGS: real seconds one lasts; the thread's alpha, the length
## (cells) at which it is gone and its half width (cells; at least
## MEETING_THREAD_MIN_PX); the tint halo's alpha and its half side in bead radii.
const MEETING_SECONDS: float = 1.0
const MEETING_THREAD_ALPHA: float = 0.4
const MEETING_THREAD_CELLS: float = 2.0
const MEETING_THREAD_HALF: float = 0.05
const MEETING_THREAD_MIN_PX: float = 2.0
const MEETING_HALO_ALPHA: float = 0.3
const MEETING_HALO_REACH: float = 2.4

## Pixel size of one grid cell. Change it with set_cell_size().
var cell_size: float = 64.0
## The looks' share of a cell (set_look_scale()): beads, stacks, signs,
## effects and lights are drawn for a cell of look_cell() px while the
## positions keep cell_size. 1 on the board; the title's stage spaces its
## pills wider than they are big.
var look_scale: float = 1.0
## Effect playback speed (the board's cascade speed).
var time_scale: float = 1.0
## Debug wireframe mode for new and existing particles.
var wireframe: bool = false
## Reduced motion: particles do not pulse and show their state abbreviation.
var static_labels: bool = false
## SIGNS: how lit the pill of a cell is (func(cell: Vector2i) -> float, the
## `lit` of OperatorView.draw_marks()). Not set: lit.
var sign_lit: Callable = Callable()
## SIGNS: false draws the signs with no facing (upright pills, no arrow).
var signs_facing: bool = true
## SIGNS: the sign's scale (OperatorView.sign_scale of the pills).
var sign_scale: float = 1.0
## NUMBERS: false draws no plates.
var number_plates: bool = true
## NUMBERS: where the plates may stand (layer pixels; empty: anywhere).
var number_room: Rect2 = Rect2()
## NUMBERS: whether a plate may stand in a box (layer pixels); not set: yes.
var place_free: Callable = Callable()
## NUMBERS: the numbers of the board no plate may cover (layer pixels).
var number_keep_off: Array[Rect2] = []

var _particles: Dictionary[int, Particle] = {}
var _effects: Array[Dictionary] = []
var _dropped: Dictionary[StringName, int] = {}
var _effects_node: Node2D = null
var _signs_node: Node2D = null
var _signs: Array[Dictionary] = []
var _numbers_node: Node2D = null
# NUMBERS: particles were lined up since the sides were settled.
var _sides_due: bool = false
var _lights_node: Node2D = null
var _remains_node: Node2D = null
var _remains: Array[Dictionary] = []
var _meetings: Array[Dictionary] = []
# The quads of the operators' light and of the remains (one draw call each).
var _light_quads: Particle.Quads = Particle.Quads.new()
var _remains_quads: Particle.Quads = Particle.Quads.new()


func _ready() -> void:
	# Under the particles: what is left behind, then the operators' light.
	_remains_node = Node2D.new()
	_remains_node.name = "Remains"
	add_child(_remains_node)
	_remains_node.draw.connect(_draw_remains)
	_lights_node = Node2D.new()
	_lights_node.name = "Lights"
	_lights_node.material = LightTextures.additive_material()
	add_child(_lights_node)
	_lights_node.draw.connect(_draw_lights)
	_signs_node = Node2D.new()
	_signs_node.name = "Signs"
	add_child(_signs_node)
	_signs_node.draw.connect(_draw_signs)
	_numbers_node = Node2D.new()
	_numbers_node.name = "Numbers"
	add_child(_numbers_node)
	_numbers_node.draw.connect(_draw_numbers)
	_effects_node = Node2D.new()
	_effects_node.name = "Effects"
	add_child(_effects_node)
	_effects_node.draw.connect(_draw_effects)
	set_process(false)


func _process(delta: float) -> void:
	var seconds: float = maxf(delta, 0.0)
	var motion_step: float = seconds * maxf(0.05, time_scale)
	var index: int = _effects.size() - 1
	while index >= 0:
		var effect: Dictionary = _effects[index]
		if effect.get("waiting", false):
			index -= 1
			continue
		var age: float = effect["age"]
		var duration: float = effect["dur"]
		var motion: float = effect["motion"]
		# Light and life in real seconds; the shape at the replay speed.
		age += seconds
		effect["age"] = age
		effect["motion"] = motion + motion_step
		if effect.has("acts"):
			_step_acts(effect["acts"], seconds)
		if age >= duration:
			_effects.remove_at(index)
		index -= 1
	_start_waiting()
	for at: int in range(_remains.size() - 1, -1, -1):
		var left: Dictionary = _remains[at]
		left["age"] = float(left["age"]) + seconds
		if float(left["age"]) >= StageLight.FALL_SECONDS:
			_remains.remove_at(at)
	_step_meetings(seconds)
	_redraw_overlays()
	# NUMBERS: the plates go with their beads.
	if _numbers_node != null:
		_numbers_node.queue_redraw()
	if _effects.is_empty() and _remains.is_empty() and _meetings.is_empty() and _particles.is_empty():
		set_process(false)


# One frame of an operator light's acts: each on its own real seconds and
# its own steps; an act that has gone dark is dropped.
func _step_acts(acts: Array, seconds: float) -> void:
	for at: int in range(acts.size() - 1, -1, -1):
		var act: Dictionary = acts[at]
		act["age"] = float(act["age"]) + seconds
		if act.get("told", false):
			act["told"] = false  # the driver gave this frame's place
		else:
			act["u"] = float(act["u"]) + seconds / maxf(float(act["step"]), 0.001)
		if float(act["age"]) >= float(act["dur"]):
			acts.remove_at(at)


func _redraw_overlays() -> void:
	for node: Node2D in [_remains_node, _lights_node, _effects_node]:
		if node != null:
			node.queue_redraw()
	# A ghost over its operator's cell has the pill's sign drawn over it.
	if _signs_node != null and not _remains.is_empty():
		_signs_node.queue_redraw()


# ----------------------------------------------------------------------------
# Particles
# ----------------------------------------------------------------------------

## Pixel centre of a grid cell.
func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


## Creates the visual for a "spawn" event or an "operate" output snapshot
## ({id, type, density, state, pos, dir, ...}) on its cell, shifted by
## `offset` pixels (used to fan out a stack). An existing particle with the
## same id is replaced.
func spawn(snapshot: Dictionary, offset: Vector2 = Vector2.ZERO) -> Particle:
	var id: int = snapshot.get("id", 0)
	remove(id)
	var particle: Particle = Particle.new()
	particle.particle_id = id
	particle.cell_size = look_cell()
	particle.wireframe = wireframe
	particle.static_labels = static_labels
	particle.ring_crowd = _particles.size() + 1
	particle.apply_snapshot(snapshot)
	var pos: Vector2i = snapshot.get("pos", Vector2i.ZERO)
	particle.cell = pos
	particle.stack_offset = offset
	particle.position = cell_center(pos) + offset
	particle.move_from = particle.position
	particle.move_to = particle.position
	particle.name = "Particle%d" % id
	add_child(particle)
	# Signs and effects draw above the particles but, unlike a z_index, stay
	# below the HUD and the dialogs that come after this layer in the tree.
	_raise_overlays()
	_particles[id] = particle
	set_process(true)
	return particle


## The visual for a particle id, or null.
func get_particle(id: int) -> Particle:
	var particle: Particle = _particles.get(id)
	return particle


## Removes the visual for a particle id (no effect is played).
func remove(id: int) -> void:
	if not _particles.has(id):
		return
	var particle: Particle = _particles[id]
	_particles.erase(id)
	if is_instance_valid(particle):
		particle.queue_free()
	if _numbers_node != null:
		_numbers_node.queue_redraw()


## Removes every particle (and so every sign). Effects, what is left
## behind and meetings keep playing unless `effects_too`.
func clear(effects_too: bool = false) -> void:
	for id: int in _particles.keys():
		remove(id)
	set_signs([] as Array[Dictionary])
	if effects_too:
		_effects.clear()
		_remains.clear()
		_meetings.clear()
		_redraw_overlays()
		if _signs_node != null:
			_signs_node.queue_redraw()


## Number of particles on screen.
func count() -> int:
	return _particles.size()


## Every particle on screen, in id order.
func all_particles() -> Array[Particle]:
	var ids: Array = _particles.keys()
	ids.sort()
	var result: Array[Particle] = []
	for id: int in ids:
		result.append(_particles[id])
	return result


## Particles whose cell is `cell`, in id order.
func particles_in_cell(cell: Vector2i) -> Array[Particle]:
	var result: Array[Particle] = []
	for particle: Particle in all_particles():
		if particle.cell == cell:
			result.append(particle)
	return result


## Particles that share a cell are drawn smaller so the stack stays readable.
static func stack_scale(count: int) -> Vector2:
	if count <= 1:
		return Vector2.ONE
	if count == 2:
		return Vector2(0.9, 0.9)
	if count <= 4:
		return Vector2(0.78, 0.78)
	return Vector2(0.62, 0.62)


## The scale line_up() draws one cell's particles with: stack_scale(), made
## smaller where a short line would not fit as a row of whole beads
## (StackLine.fit_scale(), THE LINE).
static func line_scale(dirs: Array[Vector2i], densities: Array[int], cell: float) -> float:
	return StackLine.fit_scale(dirs, densities, cell, stack_scale(dirs.size()).x)


## Places the particles of ONE cell on their travel lines (STACKS in the
## header). `group` is every particle of that cell in the order they arrive;
## the cell size is this layer's. It sets each one's stack_offset, scale,
## ring_lead, show_droplets and show_digit (number_side follows: NUMBERS) and
## the draw order inside the group (the group ends up above the other particles,
## under the effects).
## It does not move anything: the caller sets position / move_to.
func line_up(group: Array[Particle]) -> void:
	var count: int = group.size()
	if count == 0:
		return
	var dirs: Array[Vector2i] = []
	var densities: Array[int] = []
	for particle: Particle in group:
		dirs.append(particle.dir)
		densities.append(particle.density)
	var scale_now: Vector2 = Vector2.ONE * line_scale(dirs, densities, look_cell())
	var slots: Array[Dictionary] = StackLine.slots(dirs, densities, look_cell(), scale_now.x)
	var by_order: Array[Particle] = []
	by_order.resize(count)
	for index: int in count:
		var particle: Particle = group[index]
		var slot: Dictionary = slots[index]
		var order: int = slot["order"]
		particle.stack_offset = slot["offset"]
		particle.scale = scale_now
		particle.ring_lead = slot["lead"]
		particle.show_droplets = slot["last"]
		particle.show_digit = slot["digit"]
		particle.queue_redraw()
		by_order[order] = particle
	_sides_due = true
	if count == 1:
		return
	for particle: Particle in by_order:
		if particle != null and particle.get_parent() == self:
			move_child(particle, -1)
	_raise_overlays()


## A LOST PARTICLE STOPS AT ITS CROSS. `group`: particles of one cell that
## are lost in it, lined up (line_up()) and with their move_from and move_to
## set. `spot_of(particle) -> Rect2`: the box of its cross; one with no area
## changes nothing. The front of their line then goes no further than the far
## edge of the cross, so a particle never runs into an Observer that does not
## take it, nor past its own cross. A cross beside the lane: no further than
## the edge of the cell either. Never backwards: a cross can stand a cell back
## on the stream. `ahead`: they are lost with the next step only, but in this one
## they would already come to stand past the cross.
func stop_short(group: Array[Particle], spot_of: Callable, ahead: bool = false) -> void:
	var fronts: Dictionary[Vector2i, float] = {}
	for particle: Particle in group:
		var front: float = particle.stack_offset.dot(Vector2(particle.dir)) + particle.drawn_radius()
		fronts[particle.dir] = maxf(fronts.get(particle.dir, -INF), front)
	for particle: Particle in group:
		var spot: Rect2 = spot_of.call(particle)
		if not spot.has_area():
			continue
		var way: Vector2 = Vector2(particle.dir)
		var off: Vector2 = spot.get_center() - cell_center(particle.cell)
		var half: float = spot.size.x * 0.5
		var stop: float = off.dot(way) + half
		if not ahead:
			stop = minf(stop, -cell_size * 0.5 + (spot.size.x if absf(off.cross(way)) <= half else 0.0))
		var at: Vector2 = particle.move_to + way * minf(stop - fronts[particle.dir], 0.0)
		particle.move_to = at if (at - particle.move_from).dot(way) > 0.0 else particle.move_from


# The signs, the numbers, then the effects, are the last children (drawn on
# top). The remains and the operators' light stay the first two (under the
# particles).
func _raise_overlays() -> void:
	for node: Node2D in [_signs_node, _numbers_node, _effects_node]:
		if node != null:
			move_child(node, -1)


## NUMBERS (header): the text size of the plates: 12 px at the player's font
## scale, but at least 12 px and on a small cell not larger for the scale's
## sake (as the board's stream counts).
func number_px() -> int:
	return clampi(ThemePalette.font_size(UiStyle.MIN_TEXT_PX), UiStyle.MIN_TEXT_PX, maxi(UiStyle.MIN_TEXT_PX, roundi(look_cell() * 0.4)))


## The number plates drawn now (BeadNumbers.plates(), `rect` in layer
## pixels). Empty while every bead carries its own number. `all`: also those
## that give way to something else now.
func numbers_now(all: bool = false) -> Array[Dictionary]:
	if not number_plates or wireframe:
		return []
	_settle_numbers()
	var beads: Array[Dictionary] = []
	for id: int in _particles:
		var particle: Particle = _particles[id]
		if not is_instance_valid(particle) or particle.carries_digit():
			continue
		beads.append(_bead_of(particle, particle.position + particle.nudge, particle.number_side))
	if beads.is_empty():
		return []
	var plates: Array[Dictionary] = BeadNumbers.plates(beads, number_px(), number_room, _number_width, Callable(), number_keep_off)
	if all:
		return plates
	return plates.filter(func(plate: Dictionary) -> bool: return float(plate["alpha"]) > BeadNumbers.ALPHA_LEAST)


# One particle as BeadNumbers reads it.
func _bead_of(particle: Particle, at: Vector2, side: int) -> Dictionary:
	return {
		"at": at, "radius": particle.drawn_radius(), "dir": particle.dir, "cell": particle.cell, "text": particle.digit_label(),
		"alpha": Particle.glass_digit_alpha(particle.immerse), "type": particle.type, "lead": particle.ring_lead, "side": side,
	}


# NUMBERS: after particles were lined up, settles on which side of its line
# each plate stands from now on, where they all land.
func _settle_numbers() -> void:
	if not _sides_due:
		return
	_sides_due = false
	var beads: Array[Dictionary] = []
	for id: int in _particles:
		var particle: Particle = _particles[id]
		if is_instance_valid(particle) and not particle.carries_digit():
			var bead: Dictionary = _bead_of(particle, cell_center(particle.cell) + particle.stack_offset, -1)
			bead["alpha"] = 1.0
			beads.append(bead)
	var sides: Dictionary[Vector4i, int] = {}
	for plate: Dictionary in BeadNumbers.plates(beads, number_px(), number_room, _number_width, place_free):
		var cell: Vector2i = plate["cell"]
		var dir: Vector2i = plate["dir"]
		sides[Vector4i(cell.x, cell.y, dir.x, dir.y)] = plate["side"]
	for id: int in _particles:
		var particle: Particle = _particles[id]
		if is_instance_valid(particle):
			particle.number_side = sides.get(Vector4i(particle.cell.x, particle.cell.y, particle.dir.x, particle.dir.y), 0)


func _number_width(text: String) -> float:
	return ThemePalette.mono_font(UiStyle.WEIGHT_BOLD).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, number_px()).x


func _draw_numbers() -> void:
	var plates: Array[Dictionary] = numbers_now()
	if plates.is_empty():
		return
	var high_contrast: bool = ThemePalette.high_contrast()
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(_numbers_node))
	for plate: Dictionary in plates:
		Plate.add(mesh, plate["rect"], Plate.particle_edge(plate["type"], high_contrast), high_contrast, plate["alpha"])
	mesh.draw(_numbers_node)
	var face: Font = ThemePalette.mono_font(UiStyle.WEIGHT_BOLD)
	var ink: Color = ThemePalette.text()
	for plate: Dictionary in plates:
		Plate.write(_numbers_node, face, plate["rect"], plate["text"], number_px(), Color(ink, ink.a * float(plate["alpha"])))


## SIGNS: the operator signs to draw over beads in the glass, one
## {cell: Vector2i, op: int (GameTypes.OpType), dir: Vector2i, alpha: float}
## per operator cell. An empty list draws none.
func set_signs(list: Array[Dictionary]) -> void:
	if list.is_empty() and _signs.is_empty():
		return
	_signs = list.duplicate()
	if _signs_node != null:
		_signs_node.queue_redraw()


## Copies of the signs drawn now (set_signs()), for tests.
func signs() -> Array[Dictionary]:
	return _signs.duplicate(true)


func _draw_signs() -> void:
	var drawn: Dictionary[Vector2i, bool] = {}
	var list: Array[Dictionary] = _signs.duplicate()
	# A ghost that is still over its operator's cell covers the sign too.
	if _remains_shown():
		for left: Dictionary in _remains:
			if left.has("op") and Rect2(Vector2(left["cell"] as Vector2i) * cell_size, Vector2(cell_size, cell_size)).has_point(remains_place(left)):
				list.append({"cell": left["cell"], "op": left["op"], "dir": left.get("dir", Vector2i.ZERO), "alpha": remains_alpha(left) / Particle.GLASS_ALPHA})
	for entry: Dictionary in list:
		var alpha: float = clampf(float(entry.get("alpha", 0.0)), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var cell: Vector2i = entry["cell"]
		if drawn.has(cell):
			continue
		drawn[cell] = true
		var lit: float = 1.0
		if sign_lit.is_valid():
			lit = float(sign_lit.call(cell))
		var look: float = look_cell()
		OperatorView.draw_marks(
			_signs_node, Rect2(cell_center(cell) - Vector2(look, look) * 0.5, Vector2(look, look)),
			int(entry["op"]), entry.get("dir", Vector2i.ZERO) if signs_facing else Vector2i.ZERO, alpha, lit, sign_scale)


## Tells every particle how many are on the board, which lowers the number
## of rings each lead sends out on a crowded board (ParticleRings.count_for();
## spec 15.33). Call it once per cascade step, not per frame, so the count
## is steady during a step. A new particle is told the number at its spawn.
func settle_rings() -> void:
	var on_board: int = _particles.size()
	for id: int in _particles:
		var particle: Particle = _particles[id]
		particle.ring_crowd = on_board


## Cells that currently hold at least one particle.
func occupied_cells() -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	for id: int in _particles:
		var particle: Particle = _particles[id]
		cells[particle.cell] = true
	return cells


## The px size the looks are drawn for: cell_size x look_scale.
func look_cell() -> float:
	return cell_size * look_scale


## Sets look_scale (0 < scale <= 1) and resizes the particles' looks; their
## positions stay.
func set_look_scale(new_scale: float) -> void:
	new_scale = clampf(new_scale, 0.05, 1.0)
	if is_equal_approx(new_scale, look_scale):
		return
	var ratio: float = new_scale / look_scale
	look_scale = new_scale
	for id: int in _particles:
		var particle: Particle = _particles[id]
		particle.cell_size = look_cell()
		particle.stack_offset *= ratio
		particle.queue_redraw()


## Rescales everything after the board was resized.
func set_cell_size(new_size: float) -> void:
	if new_size <= 0.0 or is_equal_approx(new_size, cell_size):
		return
	var ratio: float = new_size / cell_size
	cell_size = new_size
	number_room = Rect2(number_room.position * ratio, number_room.size * ratio)
	for index: int in number_keep_off.size():
		number_keep_off[index] = Rect2(number_keep_off[index].position * ratio, number_keep_off[index].size * ratio)
	for id: int in _particles:
		var particle: Particle = _particles[id]
		particle.cell_size = look_cell()
		particle.position *= ratio
		particle.move_from *= ratio
		particle.move_to *= ratio
		particle.stack_offset *= ratio
		particle.nudge *= ratio
		particle.queue_redraw()
	for effect: Dictionary in _effects:
		var pos: Vector2 = effect["pos"]
		effect["pos"] = pos * ratio
	for left: Dictionary in _remains:
		left["pos"] = (left["pos"] as Vector2) * ratio
		left["drift"] = (left["drift"] as Vector2) * ratio
		left["radius"] = float(left["radius"]) * ratio
	for meeting: Dictionary in _meetings:
		for key: String in ["pos_a", "pos_b"]:
			meeting[key] = (meeting[key] as Vector2) * ratio
		for key: String in ["radius_a", "radius_b"]:
			meeting[key] = float(meeting[key]) * ratio
	_redraw_overlays()
	if _signs_node != null:
		_signs_node.queue_redraw()
	if _numbers_node != null:
		_numbers_node.queue_redraw()


## Applies the wireframe / reduced-motion flags to existing particles.
func refresh_style() -> void:
	for id: int in _particles:
		var particle: Particle = _particles[id]
		particle.wireframe = wireframe
		particle.set_static_labels(static_labels)
	_redraw_overlays()
	if _signs_node != null:
		_signs_node.queue_redraw()


# ----------------------------------------------------------------------------
# Effects
# ----------------------------------------------------------------------------

## Plays a short effect of `kind` (EFFECT_*) centred on pixel `at`.
## `text` is used by EFFECT_TEXT (FLOATING TEXTS in the header; `text_size`
## its px, 0: from the cell). It lasts StageLight.effect_seconds(duration)
## (see LIGHT in the header). One of the same kind still playing at `at` is
## hit again (ONE PER SPOT).
func add_effect(kind: StringName, at: Vector2, color: Color, text: String = "", duration: float = 0.45, text_size: int = 0) -> void:
	_add_effect(kind, at, color, text, duration, text_size)


## A lost particle's cross (EFFECT_LOST) that reaches `reach` px from `at`
## to every side, as the board's plan draws it. `disc`: how far the dark disc
## under it reaches, for one that stands on an Observer's ring (0: none).
func add_lost(at: Vector2, reach: float, color: Color, duration: float = 0.6, disc: float = 0.0) -> void:
	var effect: Dictionary = _add_effect(EFFECT_LOST, at, color, "", duration, 0)
	effect["reach"] = reach
	effect["disc"] = disc


## add_effect(); returns the effect that plays (new, or the one hit again),
## or {} for an ambient effect that gives way (THE DOZEN).
func _add_effect(kind: StringName, at: Vector2, color: Color, text: String, duration: float, text_size: int) -> Dictionary:
	var life: float = StageLight.effect_seconds(maxf(0.05, duration))
	var effect: Dictionary = {}
	for playing: Dictionary in _effects:
		var spot: Vector2 = playing["pos"]
		if playing["kind"] == kind and spot.distance_squared_to(at) < 0.25:
			effect = playing
			break
	if effect.is_empty():
		var held: bool = _held_back()
		if held and kind == EFFECT_SPAWN:
			_dropped[kind] = _dropped.get(kind, 0) + 1
			return {}
		effect = {"kind": kind, "pos": at}
		_effects.append(effect)
		effect["age"] = 0.0
		effect["waiting"] = held
	else:
		# Hit again: on the rising side at the light it has now (no dip, no
		# pop), with a whole new life still ahead of it.
		effect["age"] = effect_alpha(effect) * UiStyle.LIGHT_EASE_MIN
	effect["color"] = color
	effect["text"] = text
	effect["size"] = text_size
	effect["motion"] = 0.0
	effect["shape"] = life
	effect["dur"] = float(effect["age"]) + life
	set_process(true)
	if _effects_node != null:
		_effects_node.queue_redraw()
	return effect


## THE OPERATORS' LIGHT: plays `kind` (EFFECT_GATHER, _SHED, _ECHO or
## _SPLIT) on pixel `at` (the operator's cell centre) for
## OPERATOR_EFFECT_SECONDS, and adds the act `key` (the light plan's key of
## that landing) with its shape:
##   spec          what the shape shows, all optional, directions as unit
##                 Vector2 and nothing in pixels:
##                   gather  {type: int, motes: int, sides: Array[Vector2]
##                           (where the inputs came FROM)}
##                   echo    {type: int, rings: int, out: Vector2}
##                   split   {from: Vector2 (the entry side), rays: Array of
##                           {dir: Vector2, color: Color}}
##   lead          real seconds until the landing (StageLight.RISE_SECONDS on
##                 the board; 0 where the light starts at the landing)
##   step_seconds  real seconds of one cascade step now
## One still playing on that spot is hit again (ONE PER SPOT): its halo
## rises on and the act is added next to the others (a key only once; none
## over ACTS_MAX). Over the dozen it waits (THE DOZEN).
func add_operator_effect(kind: StringName, at: Vector2, color: Color, key: String, spec: Dictionary = {}, lead: float = 0.0, step_seconds: float = 0.35) -> void:
	var effect: Dictionary = _add_effect(kind, at, color, "", OPERATOR_EFFECT_SECONDS, 0)
	if effect.is_empty():
		return
	if not effect.has("acts"):
		effect["acts"] = []
	var acts: Array = effect["acts"]
	for act: Dictionary in acts:
		if act["key"] == key:
			return
	if acts.size() >= ACTS_MAX:
		return
	var step: float = maxf(step_seconds, 0.001)
	var wait: float = maxf(lead, 0.0)
	var act: Dictionary = spec.duplicate(true)
	act["key"] = key
	act["age"] = 0.0
	act["dur"] = StageLight.effect_seconds(OPERATOR_EFFECT_SECONDS)
	act["lead"] = wait
	act["step"] = step
	act["u"] = -wait / step
	acts.append(act)


## The keys of every act alive (playing or waiting), in the order asked.
func act_keys() -> Array[String]:
	var keys: Array[String] = []
	for effect: Dictionary in _effects:
		var acts: Array = effect.get("acts", [])
		for act: Dictionary in acts:
			keys.append(String(act["key"]))
	return keys


## Sets the progress of the act `key`: cascade steps since its landing
## (negative before it). The replay's driver calls it each frame, and the
## next _process() keeps that value; without it the act runs on by itself.
## Nothing for a key that is not alive.
func set_act_progress(key: String, u: float) -> void:
	for effect: Dictionary in _effects:
		var acts: Array = effect.get("acts", [])
		for act: Dictionary in acts:
			if act["key"] == key:
				act["u"] = u
				act["told"] = true
				return


## The light 0..1 of one act of an operator's light (one of an effect's
## "acts"): StageLight.envelope() of its own real-seconds age.
static func act_alpha(act: Dictionary) -> float:
	return StageLight.envelope(float(act.get("age", 0.0)), float(act.get("dur", 0.0)))


# ----------------------------------------------------------------------------
# What is left behind
# ----------------------------------------------------------------------------

## WHAT IS LEFT BEHIND: adds one thing a Tide left, under `key` (unique per
## act and particle: a key that is alive is not added again). `spec`:
##   {kind: REMAINS_GHOST or REMAINS_SKIN, pos: Vector2 (layer pixels),
##    drift: Vector2 (pixels it moves in all), type: int (the particle type),
##    radius: float (pixels at the start),
##    and, for the sign over a ghost: cell: Vector2i, op: int, dir: Vector2i}
## False when it was not added (the key is alive, or REMAINS_MAX are).
func add_remains(key: String, spec: Dictionary) -> bool:
	if _remains.size() >= REMAINS_MAX:
		return false
	for left: Dictionary in _remains:
		if left["key"] == key:
			return false
	var entry: Dictionary = spec.duplicate(true)
	entry["key"] = key
	entry["age"] = 0.0
	if not entry.has("kind"):
		entry["kind"] = REMAINS_GHOST
	if not entry.has("drift"):
		entry["drift"] = Vector2.ZERO
	_remains.append(entry)
	set_process(true)
	_redraw_overlays()
	return true


## The operators changed (placed, removed, moved or turned while remains
## still fall after a replay): no remains draws its operator's sign again,
## because the sign it remembers may no longer be on its cell. The remains
## themselves fall on as before.
func drop_remains_signs() -> void:
	var had: bool = false
	for left: Dictionary in _remains:
		had = left.erase("op") or had
	if had and _signs_node != null:
		_signs_node.queue_redraw()


## Things left behind that are still on screen.
func remains_count() -> int:
	return _remains.size()


## Copies of them ({key, kind, pos, drift, type, radius, age, ...}), oldest
## first, for tests.
func remains() -> Array[Dictionary]:
	return _remains.duplicate(true)


## The alpha of one of remains(): Particle.GLASS_ALPHA at its start, falling
## evenly to 0 over StageLight.FALL_SECONDS of real time.
static func remains_alpha(entry: Dictionary) -> float:
	return Particle.GLASS_ALPHA * clampf(1.0 - float(entry.get("age", 0.0)) / StageLight.FALL_SECONDS, 0.0, 1.0)


## Where one of remains() is drawn now (layer pixels): it eases along its drift.
static func remains_place(entry: Dictionary) -> Vector2:
	var t: float = clampf(float(entry.get("age", 0.0)) / StageLight.FALL_SECONDS, 0.0, 1.0)
	return (entry["pos"] as Vector2) + (entry.get("drift", Vector2.ZERO) as Vector2) * (1.0 - (1.0 - t) * (1.0 - t))


## Whether what is left behind is added and drawn at look level `look` with
## the reduced motion setting `reduced`: whenever motion is on (Full, Light
## and high contrast); never under reduced motion, with high contrast or
## without (high contrast beats reduced motion in the look level, but not
## for motion).
static func remains_shown_at(look: StringName, reduced: bool) -> bool:
	return look != LookLevel.REDUCED and not reduced


## True when what is left behind is drawn as a fading outline of the
## particle's shape, no fill and no tint (high contrast); else as a glass
## ghost or ring.
static func remains_outline(look: StringName) -> bool:
	return look == LookLevel.CONTRAST


## The closed outline (layer pixels) of one of remains() now, as high
## contrast draws it: the particle type's shape at its place and size.
static func remains_outline_points(entry: Dictionary) -> PackedVector2Array:
	var points: PackedVector2Array = Particle.shape_points(
		GameTypes.particle_shape(int(entry.get("type", 0))), remains_radius(entry), remains_place(entry))
	if not points.is_empty():
		points.append(points[0])
	return points


## The radius (pixels) one of remains() is drawn at now: a ghost shrinks to
## GHOST_END_SCALE, a skin grows to SKIN_END_SCALE, over its fall.
static func remains_radius(entry: Dictionary) -> float:
	var t: float = clampf(float(entry.get("age", 0.0)) / StageLight.FALL_SECONDS, 0.0, 1.0)
	var end: float = SKIN_END_SCALE if entry.get("kind", REMAINS_GHOST) == REMAINS_SKIN else GHOST_END_SCALE
	return float(entry.get("radius", 0.0)) * lerpf(1.0, end, t)


# Remains are drawn whenever motion is on (remains_shown_at()).
func _remains_shown() -> bool:
	return not _remains.is_empty() and remains_shown_at(LookLevel.of_settings(ThemePalette.settings()), ThemePalette.reduced_motion())


func _draw_remains() -> void:
	if not _remains_shown():
		return
	var look: StringName = LookLevel.of_settings(ThemePalette.settings())
	if remains_outline(look):
		# High contrast: a fading outline in the particle's colour, no fill.
		for left: Dictionary in _remains:
			var fade: float = remains_alpha(left) / Particle.GLASS_ALPHA
			if fade <= 0.0:
				continue
			var color: Color = ThemePalette.particle_color(int(left.get("type", 0)))
			color.a = fade
			_remains_node.draw_polyline(remains_outline_points(left), color,
				ThemePalette.particle_outline_width(remains_radius(left)), true)
		return
	_remains_quads.clear()
	for left: Dictionary in _remains:
		var alpha: float = remains_alpha(left)
		if alpha <= 0.0:
			continue
		var at: Vector2 = remains_place(left)
		var type: int = int(left.get("type", 0))
		if left["kind"] == REMAINS_SKIN:
			var ring: float = remains_radius(left)
			var color: Color = ThemePalette.particle_color(type)
			_remains_quads.add_square(Particle.LAYER_BEAD, at, ring * BeadTextures.half_side(BeadTextures.Part.RING),
				BeadTextures.tile(GameTypes.particle_shape(type), BeadTextures.Part.RING, ring), Color(color.r, color.g, color.b, alpha))
		else:
			var body: float = remains_radius(left)
			Particle.bead_quads(_remains_quads, at, body, type, GameTypes.ParticleState.DRIFTING, alpha,
				Vector2.ZERO, Particle.bead_detail(body), look, 0, false)
	Particle.draw_bead(_remains_node, _remains_quads, Particle.LAYER_BEAD)


# ----------------------------------------------------------------------------
# The meetings
# ----------------------------------------------------------------------------

## THE MEETINGS: the particles `a` and `b` (ids) meet. False when it was not
## added: one of them is not on the board or is in a meeting already, they
## are the same particle or type, or there is no room (meeting_room()).
func add_meeting(a: int, b: int) -> bool:
	if a == b or meeting_room() <= 0:
		return false
	var first: Particle = get_particle(a)
	var second: Particle = get_particle(b)
	if first == null or second == null or first.type == second.type:
		return false
	for meeting: Dictionary in _meetings:
		if int(meeting["a"]) == a or int(meeting["b"]) == a or int(meeting["a"]) == b or int(meeting["b"]) == b:
			return false
	_meetings.append({
		"a": a, "b": b, "type_a": first.type, "type_b": second.type,
		"pos_a": first.position + first.nudge, "pos_b": second.position + second.nudge,
		"radius_a": first.drawn_radius(), "radius_b": second.drawn_radius(),
		"age": 0.0, "dur": StageLight.effect_seconds(MEETING_SECONDS),
		"near": _meeting_near_target(first.position + first.nudge, second.position + second.nudge),
	})
	set_process(true)
	return true


## Meetings alive.
func meeting_count() -> int:
	return _meetings.size()


## How many more may start now: ParticleMeetings.cap_for() of the look level
## (6 at Full, 3 at Light, none under reduced motion or in high contrast)
## less the ones alive; never under 0.
func meeting_room() -> int:
	return maxi(0, ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings())) - _meetings.size())


## The ids of the particles that are in a meeting now.
func meeting_busy() -> Dictionary[int, bool]:
	var busy: Dictionary[int, bool] = {}
	for meeting: Dictionary in _meetings:
		busy[int(meeting["a"])] = true
		busy[int(meeting["b"])] = true
	return busy


## Copies of the meetings alive ({a, b, type_a, type_b, pos_a, pos_b (layer
## pixels), radius_a, radius_b (pixels), age, dur, near}), oldest first, for
## tests.
func meetings() -> Array[Dictionary]:
	return _meetings.duplicate(true)


## The light 0..1 of one of meetings(): StageLight.envelope() of its
## real-seconds age (it rises over 0.5 s and falls over 0.5 s).
static func meeting_alpha(entry: Dictionary) -> float:
	return StageLight.envelope(float(entry.get("age", 0.0)), float(entry.get("dur", 0.0)))


## The thread's alpha of one of meetings(): MEETING_THREAD_ALPHA x
## meeting_alpha() x its eased nearness (0..1).
static func meeting_thread_alpha(entry: Dictionary) -> float:
	return MEETING_THREAD_ALPHA * meeting_alpha(entry) * clampf(float(entry.get("near", 0.0)), 0.0, 1.0)


# How near two bead centres are for the thread: 1 together, 0 at
# MEETING_THREAD_CELLS cells or more.
func _meeting_near_target(pos_a: Vector2, pos_b: Vector2) -> float:
	return clampf(1.0 - pos_a.distance_to(pos_b) / (MEETING_THREAD_CELLS * cell_size), 0.0, 1.0)


# One frame of the meetings: each ages in real seconds, follows its two
# beads while they are there, and tells them how far their rings lean.
func _step_meetings(seconds: float) -> void:
	if _meetings.is_empty():
		return
	var leans: bool = LookLevel.meeting_thread(LookLevel.of_settings(ThemePalette.settings()))
	for at: int in range(_meetings.size() - 1, -1, -1):
		var meeting: Dictionary = _meetings[at]
		meeting["age"] = float(meeting["age"]) + seconds
		var over: bool = float(meeting["age"]) >= float(meeting["dur"])
		var light: float = 0.0 if over or not leans else meeting_alpha(meeting)
		for side: Array in [["a", "b"], ["b", "a"]]:
			var particle: Particle = get_particle(int(meeting[side[0]]))
			if particle == null or not is_instance_valid(particle):
				continue
			meeting["pos_" + side[0]] = particle.position + particle.nudge
			meeting["radius_" + side[0]] = particle.drawn_radius()
			var other: Color = ThemePalette.particle_color(int(meeting["type_" + side[1]]))
			particle.ring_lean = Color(other.r, other.g, other.b, light)
		# The nearness eases at the light rate: a jump never cuts the thread.
		var target: float = _meeting_near_target(meeting["pos_a"], meeting["pos_b"])
		meeting["near"] = move_toward(float(meeting.get("near", target)), target, seconds / UiStyle.LIGHT_EASE_MIN)
		if over:
			_meetings.remove_at(at)


# THE MEETINGS on the "Lights" child: the two tint halos, and at Full the
# thread between the two beads.
func _add_meeting_quads(cell: float) -> void:
	var look: StringName = LookLevel.of_settings(ThemePalette.settings())
	if _meetings.is_empty() or not LookLevel.meeting_tint(look):
		return
	var thread: bool = LookLevel.meeting_thread(look)
	var halo_uv: Rect2 = BeadTextures.halo_uv()
	var middle: float = halo_uv.position.x + halo_uv.size.x * 0.5
	var across_uv: Rect2 = Rect2(middle, halo_uv.position.y, 0.0, halo_uv.size.y)
	for meeting: Dictionary in _meetings:
		var light: float = meeting_alpha(meeting)
		if light <= 0.0:
			continue
		var pos_a: Vector2 = meeting["pos_a"]
		var pos_b: Vector2 = meeting["pos_b"]
		var color_a: Color = ThemePalette.particle_color(int(meeting["type_a"]))
		var color_b: Color = ThemePalette.particle_color(int(meeting["type_b"]))
		# Each bead takes a faint halo of the other's colour.
		_light_quads.add_square(Particle.LAYER_LIGHT, pos_a, float(meeting["radius_a"]) * MEETING_HALO_REACH, halo_uv,
			Color(color_b.r, color_b.g, color_b.b, MEETING_HALO_ALPHA * light))
		_light_quads.add_square(Particle.LAYER_LIGHT, pos_b, float(meeting["radius_b"]) * MEETING_HALO_REACH, halo_uv,
			Color(color_a.r, color_a.g, color_a.b, MEETING_HALO_ALPHA * light))
		if not thread:
			continue
		var length: float = pos_a.distance_to(pos_b)
		var alpha: float = MEETING_THREAD_ALPHA * light * (1.0 - length / (MEETING_THREAD_CELLS * cell))
		if length < 1.0 or alpha <= 0.0:
			continue
		_light_quads.add_span(Particle.LAYER_LIGHT, pos_a, pos_b, maxf(MEETING_THREAD_MIN_PX, cell * MEETING_THREAD_HALF), across_uv,
			Color(color_a.r, color_a.g, color_a.b, alpha), Color(color_b.r, color_b.g, color_b.b, alpha))


# ----------------------------------------------------------------------------
# The dozen
# ----------------------------------------------------------------------------

## True when a new effect at a new spot is held back (THE DOZEN): the light
## is on and MAX_LIT_EFFECTS play (or wait already, so the order is kept).
func _held_back() -> bool:
	if ThemePalette.reduced_motion() or ThemePalette.high_contrast():
		return false
	return _playing_count() >= MAX_LIT_EFFECTS or waiting_count() > 0


## Starts waiting effects, oldest first, while fewer than a dozen play (all
## of them when the light is off).
func _start_waiting() -> void:
	var light_off: bool = ThemePalette.reduced_motion() or ThemePalette.high_contrast()
	var playing: int = _playing_count()
	for effect: Dictionary in _effects:
		if not effect.get("waiting", false):
			continue
		if not light_off and playing >= MAX_LIT_EFFECTS:
			return
		effect["waiting"] = false
		playing += 1


func _playing_count() -> int:
	var count: int = 0
	for effect: Dictionary in _effects:
		if not effect.get("waiting", false):
			count += 1
	return count


## Drops every effect still waiting (THE DOZEN), at the end of a replay. They
## are dark and still, so nothing pops. Not counted in dropped_effects().
func drop_waiting() -> void:
	for index: int in range(_effects.size() - 1, -1, -1):
		if _effects[index].get("waiting", false):
			_effects.remove_at(index)
	_redraw_overlays()


## Effects asked for that wait for one of the dozen to end (THE DOZEN).
func waiting_count() -> int:
	return _effects.size() - _playing_count()


## Effects asked for but not shown since the layer was made, by kind
## (THE DOZEN; only EFFECT_SPAWN can be there), for tests.
func dropped_effects() -> Dictionary[StringName, int]:
	return _dropped.duplicate()


## Number of effects still playing or waiting to start.
func effect_count() -> int:
	return _effects.size()


## Copies of the effects of `kind` still playing ({kind, pos, color, age,
## motion, dur, shape, ...}: "dur" is the light's whole life in real
## seconds, "shape" the motion time its shape takes; an operator's light
## also has "acts": {key, age, dur, lead, step, u, ...its spec}), for tests.
func effects_of(kind: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for effect: Dictionary in _effects:
		if effect["kind"] == kind:
			found.append(effect.duplicate(true))
	return found


## The light 0..1 of `effect` (one of effects_of()): StageLight.envelope()
## of its real-seconds age over its duration. Every colour an effect draws
## has its alpha multiplied by this.
static func effect_alpha(effect: Dictionary) -> float:
	return StageLight.envelope(float(effect.get("age", 0.0)), float(effect.get("dur", 0.0)))


## The text size (px) of a floating text asked for with `wanted` (0: from
## the cell), never under 12.
func text_px(wanted: int = 0) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, wanted if wanted > 0 else ThemePalette.fitted_font_size(look_cell(), 0.3, 0.45))


## The plate of the floating text `effect` (one of effects_of(EFFECT_TEXT))
## now, in layer pixels: it rises TEXT_RISE cell over its life.
func text_rect(effect: Dictionary) -> Rect2:
	var t: float = clampf(float(effect["motion"]) / float(effect["shape"]), 0.0, 1.0)
	var rise: Vector2 = Vector2.ZERO if static_labels else Vector2(0.0, -look_cell() * TEXT_RISE * t)
	var size: Vector2 = Plate.size_of(ThemePalette.font(), effect["text"], text_px(effect["size"]))
	return Rect2((effect["pos"] as Vector2) + rise - size * 0.5, size)


## The ground every floating text that shows (or waits to) still covers
## until it has gone, its rise included, in layer pixels; but not of one at
## `but_at`.
func text_sweeps(but_at: Vector2 = Vector2.INF) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for effect: Dictionary in _effects:
		if effect["kind"] == EFFECT_TEXT and not (effect["pos"] as Vector2).distance_squared_to(but_at) < 0.25:
			out.append(_text_sweep(effect))
	return out


## A plate of the screen comes to stand on `area` (layer pixels; the board's
## wave banner and its end plate): the floating texts that lie there now or
## on their way up go at once, so none looks out from under it.
func end_texts(area: Rect2) -> void:
	for index: int in range(_effects.size() - 1, -1, -1):
		var effect: Dictionary = _effects[index]
		if effect["kind"] == EFFECT_TEXT and _text_sweep(effect).intersects(area):
			_effects.remove_at(index)
	_redraw_overlays()


## The ground the floating text `effect` covers from now until it has gone.
func _text_sweep(effect: Dictionary) -> Rect2:
	var last: Dictionary = {"pos": effect["pos"], "text": effect["text"], "size": effect["size"], "motion": effect["shape"], "shape": effect["shape"]}
	return text_rect(effect).merge(text_rect(last))


# FLOATING TEXTS: the plates as one list, then the words.
func _draw_texts() -> void:
	var canvas: Node2D = _effects_node
	var high_contrast: bool = ThemePalette.high_contrast()
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	var shown: Array[Dictionary] = []
	for effect: Dictionary in _effects:
		if effect["kind"] == EFFECT_TEXT and not effect.get("waiting", false):
			shown.append(effect)
			var color: Color = effect["color"]
			Plate.add(mesh, text_rect(effect), color if high_contrast else Color(color, 0.0), high_contrast, effect_alpha(effect))
	if shown.is_empty():
		return
	mesh.draw(canvas)
	for effect: Dictionary in shown:
		var color: Color = effect["color"]
		Plate.write(canvas, ThemePalette.font(), text_rect(effect), effect["text"], text_px(effect["size"]), Color(color, color.a * effect_alpha(effect)))


func _draw_effects() -> void:
	var canvas: Node2D = _effects_node
	var reach: float = look_cell() * 0.5
	for effect: Dictionary in _effects:
		if effect.get("waiting", false):
			continue
		var kind: StringName = effect["kind"]
		var pos: Vector2 = effect["pos"]
		var color: Color = effect["color"]
		var motion: float = effect["motion"]
		var duration: float = effect["shape"]
		# Shape progress at the replay speed, held at its end; the light
		# (every alpha) from the real-seconds envelope.
		var t: float = clampf(motion / duration, 0.0, 1.0)
		var fade: float = 1.0 - t
		var light: float = effect_alpha(effect)
		match kind:
			EFFECT_RING:
				canvas.draw_arc(pos, reach * (0.3 + 1.0 * t), 0.0, TAU, 32, Color(color.r, color.g, color.b, light), maxf(1.5, 4.0 * fade), true)
			EFFECT_COLLECT:
				# ObserverRing THE FED LIGHT: never over the number.
				var ring: Dictionary = ObserverRing.shape(look_cell(), ThemePalette.high_contrast())
				var closing: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
				closing.line(Transform2D(0.0, pos) * ObserverRing.closing_path(ring, look_cell(), t), Color(color.r, color.g, color.b, light), ObserverRing.closing_width(ring))
				closing.draw(canvas)
			EFFECT_LOST:
				# On a dark cross a little larger, as in the plan.
				var half: float = effect.get("reach", reach * 0.35 + 1.5)
				var width: float = clampf(half * 0.36, 2.0, 4.0)
				var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
				mesh.disc(pos, effect.get("disc", 0.0) as float, Color(UiStyle.color(&"board.bg"), light))
				mesh.cross(pos, half - width * 0.5 + 0.75, Color(0.0, 0.0, 0.0, 0.7 * light), width + 2.0)
				mesh.cross(pos, half - width * 0.5, Color(color, color.a * light), width)
				mesh.draw(canvas)
			EFFECT_SPAWN:
				canvas.draw_arc(pos, reach * (0.25 + 0.5 * t), 0.0, TAU, 24, Color(color.r, color.g, color.b, light), 2.0, true)
			EFFECT_FLASH:
				var half: Vector2 = Vector2(reach, reach) * 0.94
				canvas.draw_rect(Rect2(pos - half, half * 2.0), Color(color.r, color.g, color.b, 0.45 * light), true)
				canvas.draw_rect(Rect2(pos - half, half * 2.0), Color(color.r, color.g, color.b, light), false, 2.0)
	_draw_texts()


# THE OPERATORS' LIGHT, on the additive "Lights" child: every halo, mote and
# ring as one triangle array, then the Prism's lines.
func _draw_lights() -> void:
	if not LookLevel.halos_shown(LookLevel.of_settings(ThemePalette.settings())):
		return
	var canvas: Node2D = _lights_node
	var cell: float = look_cell()
	var halo_uv: Rect2 = BeadTextures.halo_uv()
	_light_quads.clear()
	var lines: Array[Array] = []
	for effect: Dictionary in _effects:
		if effect.get("waiting", false):
			continue
		var kind: StringName = effect["kind"]
		var halo: float = 0.0
		match kind:
			EFFECT_GATHER:
				halo = GATHER_ALPHA
			EFFECT_SHED:
				halo = SHED_ALPHA
			EFFECT_ECHO:
				halo = ECHO_ALPHA
			EFFECT_SPLIT:
				halo = 0.0
			_:
				continue
		var pos: Vector2 = effect["pos"]
		var color: Color = effect["color"]
		var light: float = effect_alpha(effect)
		if halo > 0.0 and light > 0.0:
			_light_quads.add_square(Particle.LAYER_LIGHT, pos, cell * GATHER_REACH, halo_uv, Color(color.r, color.g, color.b, halo * light))
		var acts: Array = effect.get("acts", [])
		for act: Dictionary in acts:
			var lit: float = act_alpha(act)
			if lit <= 0.0:
				continue
			var u: float = act["u"]
			# 0..1 of the way to the landing, on the act's own rise.
			var lead: float = act["lead"]
			var coming: float = clampf(float(act["age"]) / lead, 0.0, 1.0) if lead > 0.01 else 1.0
			match kind:
				EFFECT_GATHER:
					_add_motes(act, pos, cell, coming, minf(lit, (1.0 - coming) * minf(1.0, lead / StageLight.RISE_SECONDS)))
				EFFECT_ECHO:
					_add_echo_rings(act, pos, cell, u, Color(color.r, color.g, color.b, ECHO_RING_ALPHA * lit))
				EFFECT_SPLIT:
					_add_split_lines(lines, act, pos, cell, u, coming, SPLIT_ALPHA * lit)
	_add_meeting_quads(cell)
	Particle.draw_bead(canvas, _light_quads, Particle.LAYER_LIGHT)
	for line: Array in lines:
		canvas.draw_line(line[0], line[1], line[2], line[3], true)


# The Kin's motes: they ride in from the sides the inputs came from at
# `alpha` (they rise with the act's light and fall towards the landing, both
# never faster than a light may) and are gone at the landing.
func _add_motes(act: Dictionary, pos: Vector2, cell: float, coming: float, alpha: float) -> void:
	var count: int = mini(int(act.get("motes", 0)), MOTES_MAX)
	var sides: Array = act.get("sides", [])
	if count <= 0 or sides.is_empty() or alpha <= 0.0:
		return
	var type: int = int(act.get("type", 0))
	var shape: StringName = GameTypes.particle_shape(type)
	var color: Color = ThemePalette.particle_color(type)
	var radius: float = maxf(1.5, cell * MOTE_RADIUS)
	var eased: float = coming * coming * (3.0 - 2.0 * coming)
	for index: int in count:
		var side: Vector2 = sides[index % sides.size()]
		var across: Vector2 = Vector2(-side.y, side.x)
		var row: int = index / sides.size()
		var rows: int = (count - 1) / sides.size() + 1
		var at: Vector2 = pos + side * cell * 0.5 * (1.0 - eased) + across * cell * MOTE_GAP * (float(row) - float(rows - 1) * 0.5)
		_light_quads.add_square(Particle.LAYER_LIGHT, at, radius * BeadTextures.half_side(BeadTextures.Part.BODY),
			BeadTextures.tile(shape, BeadTextures.Part.BODY, radius), Color(color.r, color.g, color.b, alpha))


# The Echo's rings: after the landing each grows out of the pill, one after
# the other, and follows the outputs a little; `color` carries the alpha.
func _add_echo_rings(act: Dictionary, pos: Vector2, cell: float, u: float, color: Color) -> void:
	var count: int = mini(int(act.get("rings", 0)), ECHO_RINGS_MAX)
	if count <= 0:
		return
	var shape: StringName = GameTypes.particle_shape(int(act.get("type", 0)))
	var out: Vector2 = act.get("out", Vector2.ZERO)
	for index: int in count:
		var grown: float = clampf((u - ECHO_RING_APART * float(index)) / SHAPE_STEPS, 0.0, 1.0)
		grown = 1.0 - (1.0 - grown) * (1.0 - grown)
		var radius: float = cell * (ECHO_RING_RADIUS + ECHO_RING_WIDER * float(index)) * grown
		if radius < 2.0:
			continue
		_light_quads.add_square(Particle.LAYER_LIGHT, pos + out * cell * ECHO_RING_TRAVEL * grown,
			radius * BeadTextures.half_side(BeadTextures.Part.RING), BeadTextures.tile(shape, BeadTextures.Part.RING, radius), color)


# The Prism's lines ([from, to, colour, width] each): the pale line comes
# in from the entry side with the act's rise; after the landing a thin ray
# grows from the pill's end (SPLIT_RAY_FROM cell out of the centre) towards
# each output's place in the fan, its outer half fainter (SPLIT_RAY_TAIL),
# so it fades out as the mock's rays do instead of ending in a bar.
func _add_split_lines(lines: Array[Array], act: Dictionary, pos: Vector2, cell: float, u: float, coming: float, alpha: float) -> void:
	var from: Vector2 = act.get("from", Vector2.ZERO)
	var thin: float = maxf(1.0, cell * SPLIT_RAY_WIDTH)
	if from != Vector2.ZERO and coming > 0.0:
		var edge: Vector2 = pos + from * cell * 0.5
		var pale: Color = ThemePalette.solus()
		lines.append([edge, edge.lerp(pos, coming * coming * (3.0 - 2.0 * coming)), Color(pale.r, pale.g, pale.b, alpha * SPLIT_RAY_TAIL), thin])
	var grown: float = clampf(u / SHAPE_STEPS, 0.0, 1.0)
	grown = 1.0 - (1.0 - grown) * (1.0 - grown)
	var reach: float = cell * SPLIT_RAY * grown
	if reach < 1.0:
		return
	var rays: Array = act.get("rays", [])
	for index: int in mini(rays.size(), SPLIT_RAYS_MAX):
		var ray: Dictionary = rays[index]
		var color: Color = ray.get("color", Color.WHITE)
		var dir: Vector2 = ray.get("dir", Vector2.ZERO)
		var start: Vector2 = pos + dir * cell * SPLIT_RAY_FROM
		var middle: Vector2 = start + dir * reach * 0.5
		lines.append([start, middle, Color(color.r, color.g, color.b, alpha), thin])
		lines.append([middle, start + dir * reach, Color(color.r, color.g, color.b, alpha * SPLIT_RAY_TAIL), thin])
