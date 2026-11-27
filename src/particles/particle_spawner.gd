extends Node2D
## The board's "ParticleLayer": creates and owns the particle visuals of the
## cascade replay and draws the short effects around them (merge spiral,
## shatter sparkles, shockwave ring, duplicate ping, fragment shards, collect,
## lost, floating texts, crystals).
##
## EFFECT_FRAGMENT (the Divider, spec 4 "Fragment"): a crystal forms on the
## cell, then breaks into shards that fly apart. add_fragment() plays it with
## the crystal in the input particle's colour, each shard in the colour of
## one output fragment (they take turns) and its own crystal and shatter
## times; through add_effect() the crystal takes FRAGMENT_CRYSTAL_PART of
## the time and everything is in the one colour. EFFECT_CRYSTAL (a perfect turn, spec 4 "Equilibrium
## Wave"): a crystal grows where a particle was collected and fades. Both are
## motion: the board does not play them under reduced motion.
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
## and sets its stack_offset, scale (stack_scale()), ring_lead,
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
##
## LIGHT (Dark Stage, spec "no flash"): every effect lasts at least
## StageLight.effect_seconds(duration) (1.0 s) and its colour alpha is
## multiplied by effect_alpha() = StageLight.envelope(age, dur): it rises
## over UiStyle.LIGHT_EASE_MIN, holds and falls over LIGHT_EASE_MIN. An
## effect's "age" (its light and its life) runs in real seconds, never
## scaled by time_scale; its "motion" (the spiral, the shards, the rings:
## its shape, t = motion / shape, held at its end) runs at time_scale. No
## effect pops to full and none shakes anything; the board never asks for
## red.
##
## ONE PER SPOT (the light budget): an effect asked for where one of the
## same kind still plays (same kind, same pixel) is hit again instead of
## stacked, like a StageLight hit while lit: it takes the new colour, text,
## size and duration (a fragment its new shard colours and split), its
## shape starts over, and its light rises on from where it is (its age is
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

## Effects at which an ambient effect gives way (THE DOZEN).
const MAX_LIT_EFFECTS: int = 12

const EFFECT_MERGE: StringName = &"merge"
const EFFECT_SHATTER: StringName = &"shatter"
const EFFECT_RING: StringName = &"ring"
const EFFECT_PING: StringName = &"ping"
const EFFECT_SHARDS: StringName = &"shards"
const EFFECT_COLLECT: StringName = &"collect"
const EFFECT_LOST: StringName = &"lost"
const EFFECT_SPAWN: StringName = &"spawn"
const EFFECT_FLASH: StringName = &"flash"
const EFFECT_TEXT: StringName = &"text"
const EFFECT_FRAGMENT: StringName = &"fragment"
const EFFECT_CRYSTAL: StringName = &"crystal"
## Part of an EFFECT_FRAGMENT spent as a crystal before it shatters.
const FRAGMENT_CRYSTAL_PART: float = 0.4

## Pixel size of one grid cell. Change it with set_cell_size().
var cell_size: float = 64.0
## Effect playback speed (the board's cascade speed).
var time_scale: float = 1.0
## Debug wireframe mode for new and existing particles.
var wireframe: bool = false
## Reduced motion: particles do not pulse and show their state abbreviation.
var static_labels: bool = false
## SIGNS: how lit the pill of a cell is (func(cell: Vector2i) -> float, the
## `lit` of OperatorView.draw_marks()). Not set: lit.
var sign_lit: Callable = Callable()

var _particles: Dictionary[int, Particle] = {}
var _effects: Array[Dictionary] = []
var _dropped: Dictionary[StringName, int] = {}
var _effects_node: Node2D = null
var _signs_node: Node2D = null
var _signs: Array[Dictionary] = []


func _ready() -> void:
	_signs_node = Node2D.new()
	_signs_node.name = "Signs"
	add_child(_signs_node)
	_signs_node.draw.connect(_draw_signs)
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
		if age >= duration:
			_effects.remove_at(index)
		index -= 1
	_start_waiting()
	if _effects_node != null:
		_effects_node.queue_redraw()
	if _effects.is_empty():
		set_process(false)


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
	particle.cell_size = cell_size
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


## Removes every particle (and so every sign). Effects keep playing unless
## `effects_too`.
func clear(effects_too: bool = false) -> void:
	for id: int in _particles.keys():
		remove(id)
	set_signs([] as Array[Dictionary])
	if effects_too:
		_effects.clear()
		if _effects_node != null:
			_effects_node.queue_redraw()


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


## Places the particles of ONE cell on their travel lines (STACKS in the
## header). `group` is every particle of that cell in the order they arrive;
## the cell size is this layer's. It sets each one's stack_offset, scale,
## ring_lead, show_droplets and show_digit and the draw order inside the
## group (the group ends up above the other particles, under the effects).
## It does not move anything: the caller sets position / move_to.
func line_up(group: Array[Particle]) -> void:
	var count: int = group.size()
	if count == 0:
		return
	var scale_now: Vector2 = stack_scale(count)
	var dirs: Array[Vector2i] = []
	var densities: Array[int] = []
	for particle: Particle in group:
		dirs.append(particle.dir)
		densities.append(particle.density)
	var slots: Array[Dictionary] = StackLine.slots(dirs, densities, cell_size, scale_now.x)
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
	if count == 1:
		return
	for particle: Particle in by_order:
		if particle != null and particle.get_parent() == self:
			move_child(particle, -1)
	_raise_overlays()


# The signs, then the effects, are the last children (drawn on top).
func _raise_overlays() -> void:
	if _signs_node != null:
		move_child(_signs_node, -1)
	if _effects_node != null:
		move_child(_effects_node, -1)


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
	for entry: Dictionary in _signs:
		var alpha: float = clampf(float(entry.get("alpha", 0.0)), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var cell: Vector2i = entry["cell"]
		var lit: float = 1.0
		if sign_lit.is_valid():
			lit = float(sign_lit.call(cell))
		OperatorView.draw_marks(
			_signs_node, Rect2(Vector2(cell) * cell_size, Vector2(cell_size, cell_size)),
			int(entry["op"]), entry.get("dir", Vector2i.ZERO), alpha, lit)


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


## Rescales everything after the board was resized.
func set_cell_size(new_size: float) -> void:
	if new_size <= 0.0 or is_equal_approx(new_size, cell_size):
		return
	var ratio: float = new_size / cell_size
	cell_size = new_size
	for id: int in _particles:
		var particle: Particle = _particles[id]
		particle.cell_size = new_size
		particle.position *= ratio
		particle.move_from *= ratio
		particle.move_to *= ratio
		particle.stack_offset *= ratio
		particle.nudge *= ratio
		particle.queue_redraw()
	for effect: Dictionary in _effects:
		var pos: Vector2 = effect["pos"]
		effect["pos"] = pos * ratio
	if _signs_node != null:
		_signs_node.queue_redraw()


## Applies the wireframe / reduced-motion flags to existing particles.
func refresh_style() -> void:
	for id: int in _particles:
		var particle: Particle = _particles[id]
		particle.wireframe = wireframe
		particle.set_static_labels(static_labels)
	if _effects_node != null:
		_effects_node.queue_redraw()
	if _signs_node != null:
		_signs_node.queue_redraw()


# ----------------------------------------------------------------------------
# Effects
# ----------------------------------------------------------------------------

## Plays a short effect of `kind` (EFFECT_*) centred on pixel `at`.
## `text` is used by EFFECT_TEXT (a label that floats up and fades). It
## lasts StageLight.effect_seconds(duration) (see LIGHT in the header). One
## of the same kind still playing at `at` is hit again (ONE PER SPOT).
func add_effect(kind: StringName, at: Vector2, color: Color, text: String = "", duration: float = 0.45, text_size: int = 0) -> void:
	_add_effect(kind, at, color, text, duration, text_size)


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
		effect = {"kind": kind, "pos": at, "seed": float(_effects.size()) * 1.37 + at.x * 0.013}
		_effects.append(effect)
		effect["age"] = 0.0
		effect["waiting"] = held
	else:
		# Hit again: on the rising side at the light it has now (no dip, no
		# pop), with a whole new life still ahead of it.
		effect["age"] = effect_alpha(effect) * UiStyle.LIGHT_EASE_MIN
		effect.erase("split")
		effect.erase("colors")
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


## Plays EFFECT_FRAGMENT at `at`: a crystal in `crystal_color` forms for
## `crystal_seconds`, then shatters for `shatter_seconds` into shards that
## take the colours of `shard_colors` in turn (one per output fragment).
## Seconds are motion time (scaled by time_scale): the crystal is the first
## `crystal_seconds` of motion. The light follows effect_alpha().
func add_fragment(at: Vector2, crystal_color: Color, shard_colors: Array[Color], crystal_seconds: float, shatter_seconds: float) -> void:
	var crystal: float = maxf(0.01, crystal_seconds)
	var total: float = crystal + maxf(0.05, shatter_seconds)
	var effect: Dictionary = _add_effect(EFFECT_FRAGMENT, at, crystal_color, "", total, 0)
	if effect.is_empty():
		return
	var life: float = effect["shape"]
	effect["split"] = crystal / life
	effect["colors"] = shard_colors.duplicate()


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
	if _effects_node != null:
		_effects_node.queue_redraw()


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
## seconds, "shape" the motion time its shape takes; a fragment also has
## "split" and "colors"), for tests.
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


func _draw_effects() -> void:
	var canvas: Node2D = _effects_node
	var reach: float = cell_size * 0.5
	for effect: Dictionary in _effects:
		if effect.get("waiting", false):
			continue
		var kind: StringName = effect["kind"]
		var pos: Vector2 = effect["pos"]
		var color: Color = effect["color"]
		var motion: float = effect["motion"]
		var duration: float = effect["shape"]
		var phase: float = effect["seed"]
		# Shape progress at the replay speed, held at its end; the light
		# (every alpha) from the real-seconds envelope.
		var t: float = clampf(motion / duration, 0.0, 1.0)
		var fade: float = 1.0 - t
		var light: float = effect_alpha(effect)
		match kind:
			EFFECT_MERGE:
				# Dots spiral inwards, then a flash at the merge point.
				for i: int in 6:
					var angle: float = TAU * float(i) / 6.0 + t * 5.0 + phase
					var point: Vector2 = pos + Vector2(cos(angle), sin(angle)) * reach * 0.95 * fade
					canvas.draw_circle(point, maxf(1.5, reach * 0.09), Color(color.r, color.g, color.b, 0.9 * light))
				if t > 0.6:
					# A soft glow where they meet, eased like every light.
					canvas.draw_circle(pos, reach * 0.6 * (t - 0.6) / 0.4, Color(color.r, color.g, color.b, 0.35 * light))
			EFFECT_SHATTER:
				for i: int in 9:
					var angle: float = TAU * float(i) / 9.0 + phase
					var direction: Vector2 = Vector2(cos(angle), sin(angle))
					var start: Vector2 = pos + direction * reach * (0.2 + 0.9 * t)
					canvas.draw_line(start, start + direction * reach * 0.16, Color(color.r, color.g, color.b, light), 2.0)
					canvas.draw_circle(start + direction * reach * 0.2, 1.5, Color(1.0, 1.0, 1.0, light))
			EFFECT_RING:
				canvas.draw_arc(pos, reach * (0.3 + 1.0 * t), 0.0, TAU, 32, Color(color.r, color.g, color.b, light), maxf(1.5, 4.0 * fade), true)
			EFFECT_PING:
				canvas.draw_arc(pos, reach * (0.2 + 0.8 * t), 0.0, TAU, 28, Color(1.0, 1.0, 1.0, light), 2.0, true)
				canvas.draw_arc(pos, reach * (0.1 + 0.5 * t), 0.0, TAU, 24, Color(color.r, color.g, color.b, light), 3.0, true)
				for i: int in 4:
					var angle: float = TAU * float(i) / 4.0 + PI * 0.25
					var sparkle: Vector2 = pos + Vector2(cos(angle), sin(angle)) * reach * (0.5 + 0.4 * t)
					canvas.draw_line(sparkle - Vector2(3.0, 0.0), sparkle + Vector2(3.0, 0.0), Color(1.0, 1.0, 1.0, light), 1.5)
					canvas.draw_line(sparkle - Vector2(0.0, 3.0), sparkle + Vector2(0.0, 3.0), Color(1.0, 1.0, 1.0, light), 1.5)
			EFFECT_SHARDS:
				for i: int in 6:
					var angle: float = TAU * float(i) / 6.0 + phase
					var direction: Vector2 = Vector2(cos(angle), sin(angle))
					var side: Vector2 = Vector2(-direction.y, direction.x)
					var middle: Vector2 = pos + direction * reach * (0.15 + 0.95 * t)
					var shard_size: float = maxf(2.0, reach * 0.2 * (1.0 - 0.5 * t))
					var shard: PackedVector2Array = PackedVector2Array([
						middle + direction * shard_size, middle + side * shard_size * 0.5, middle - side * shard_size * 0.5,
					])
					canvas.draw_colored_polygon(shard, Color(color.r, color.g, color.b, light))
			EFFECT_FRAGMENT:
				var split: float = effect.get("split", FRAGMENT_CRYSTAL_PART)
				var shard_colors: Array = effect.get("colors", [])
				if t < split:
					# The crystal forms: grows in and brightens.
					var form: float = t / split
					Particle.draw_crystal(canvas, pos, reach * (0.45 + 0.25 * form), color, light)
				else:
					# ... then breaks: six facets fly apart and fade, each in
					# the colour of one fragment in turn.
					var burst: float = (t - split) / maxf(0.001, 1.0 - split)
					for i: int in 6:
						var shard_color: Color = color
						if not shard_colors.is_empty():
							shard_color = shard_colors[i % shard_colors.size()]
						var angle: float = TAU * float(i) / 6.0 - PI * 0.5 + phase * 0.1
						var direction: Vector2 = Vector2(cos(angle), sin(angle))
						var side: Vector2 = Vector2(-direction.y, direction.x)
						var middle: Vector2 = pos + direction * reach * (0.55 + 0.75 * burst)
						var shard_size: float = maxf(2.0, reach * 0.24 * (1.0 - 0.4 * burst))
						var shard: PackedVector2Array = PackedVector2Array([
							middle + direction * shard_size, middle + side * shard_size * 0.45,
							middle - direction * shard_size * 0.35, middle - side * shard_size * 0.45,
						])
						canvas.draw_colored_polygon(shard, Color(shard_color.r, shard_color.g, shard_color.b, light))
			EFFECT_CRYSTAL:
				var grow: float = minf(1.0, t / 0.35)
				Particle.draw_crystal(canvas, pos, reach * (0.35 + 0.35 * grow), color, light)
			EFFECT_COLLECT:
				canvas.draw_circle(pos, reach * 0.9 * fade, Color(color.r, color.g, color.b, 0.25 * light))
				canvas.draw_arc(pos, maxf(1.0, reach * (1.1 - 0.9 * t)), 0.0, TAU, 28, Color(color.r, color.g, color.b, light), 3.0, true)
			EFFECT_LOST:
				var arm: float = reach * 0.35
				var cross: Color = Color(color.r, color.g, color.b, light)
				canvas.draw_line(pos + Vector2(-arm, -arm), pos + Vector2(arm, arm), cross, 3.0)
				canvas.draw_line(pos + Vector2(-arm, arm), pos + Vector2(arm, -arm), cross, 3.0)
			EFFECT_SPAWN:
				canvas.draw_arc(pos, reach * (0.25 + 0.5 * t), 0.0, TAU, 24, Color(color.r, color.g, color.b, light), 2.0, true)
			EFFECT_FLASH:
				var half: Vector2 = Vector2(reach, reach) * 0.94
				canvas.draw_rect(Rect2(pos - half, half * 2.0), Color(color.r, color.g, color.b, 0.45 * light), true)
				canvas.draw_rect(Rect2(pos - half, half * 2.0), Color(color.r, color.g, color.b, light), false, 2.0)
			EFFECT_TEXT:
				var text: String = effect["text"]
				var wanted: int = effect["size"]
				var size: int = wanted if wanted > 0 else ThemePalette.fitted_font_size(cell_size, 0.3, 0.45)
				# Reduced motion: the label stays where it is and only fades.
				var rise: Vector2 = Vector2.ZERO if static_labels else Vector2(0.0, -cell_size * 0.55 * t)
				var alpha: float = light
				ThemePalette.draw_text_centered(
					canvas, pos + rise, text, size, Color(color.r, color.g, color.b, alpha),
					maxi(3, size / 4), Color(0.0, 0.0, 0.0, alpha))
