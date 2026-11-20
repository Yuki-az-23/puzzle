extends Node2D
## Visual node for ONE particle during the cascade replay (the simulation's
## particle is src/particles/particle_data.gd; this only draws).
##
##     const Particle := preload("res://src/particles/particle.gd")
##
## A particle is identified by SHAPE and PATTERN first, colour second
## (spec 14.3): red = circle, solid fill, thick border; blue = square,
## diagonal hatch; green = triangle, dots; yellow = diamond, horizontal
## stripes. Density is shown as size plus a number. State is shown as:
## Drifting = gentle pulse, Excited = trail behind it and fast pulse,
## Dense = glow (a ring where there is no glow), Refined = crystalline
## outline, Fragmented = split into shards.
##
## DENSITY AND WEIGHT (spec 4: "density controls size, glow intensity";
## Dense: "larger, brighter glow, heavier movement"). Everything is driven by
## the particle data the replay applies (apply_snapshot()):
##   glow_alpha()   halo strength from density and state: none at density 1,
##                  growing to density 9; Dense adds to it.
##   halo_alpha()   the halo actually drawn: glow_alpha(), or none under
##                  reduced motion or in high contrast (style rule: no glow
##                  there). A Dense particle without its halo gets a solid
##                  ring in its own colour around the shape instead
##                  (dense_ring()), so the state still reads without glow;
##                  under reduced motion its "DN" label is written too.
##   pulse_scale()  the body's breathing: Dense breathes slowly and deeply,
##                  heavier particles breathe slower; none under reduced
##                  motion (static_labels).
##   travel_ease()  the slide curve the board's replay uses: Dense particles
##                  start slow and catch up late (heavier), others smoothstep.
## crystallize() briefly overlays crystal facets (draw_crystal()) that fade
## out: the Divider's fragments crystallize before they shatter apart. With
## a `delay` the particle stays hidden that long first (the board's split:
## the input's crystal forms, then the fragments appear and the shards fly).
## The board never calls it under reduced motion.
##
## LIGHT (Dark Stage): a particle has a core, a disc of core_radius() in the
## Solus light colour at its centre, in every mode (it is not glow). The core
## is drawn only where it covers nothing (core_shown()): never under a
## density label (the digit is the exact density and white on cream does not
## read), and never on an icon smaller than CORE_MIN_ICON px (it would cover
## the pattern, the type cue, or turn a small solid disc into a ring). It has
## a thin rim in the board background, so it keeps 3:1 against the shape's
## fill in every vision mode. The halo is one LightTextures.halo() quad tinted by the
## particle colour (same alpha and reach as before), and the Excited trail is
## trail_copies() fading halo quads behind it. Halo and trail are glow: off in
## high contrast and under reduced motion, and not drawn in wireframe. In high
## contrast an Excited particle keeps the old solid ghost trail instead
## (solid_trail(), as dense_ring() covers Dense); under reduced motion the
## "EX" label is its cue. The Particle node draws them on a child LightLayer with the additive material;
## draw_icon() on any other canvas (the HUD wave preview) draws them itself
## with that canvas's own blending (normal blending where it has no additive
## material).
##
## The static draw_icon() draws the same picture on any CanvasItem (used by
## the wave preview, the collectors and the sources).

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")

## Share of the shape radius that the light core takes (at least CORE_MIN px).
const CORE_SHARE: float = 0.22
const CORE_MIN: float = 1.5
## Icons smaller than this radius (px) draw no core (it would cover the pattern).
const CORE_MIN_ICON: float = 6.0
## Width of the core's rim in the board background.
const CORE_RIM: float = 1.0
## Halo quads of the Excited trail.
const TRAIL_COPIES: int = 5


## The additive light layer of one particle: draws its halo and trail behind
## the body (show_behind_parent), with the shared additive material.
class LightLayer extends Node2D:
	var particle: Node2D = null

	func _draw() -> void:
		if particle != null:
			particle.call(&"_draw_light", self)


var _light: LightLayer = null

## Particle id inside the turn (TurnResult event "id").
var particle_id: int = 0
## GameTypes.ParticleType.
var type: int = GameTypes.ParticleType.RED
## 1-9.
var density: int = 1
## GameTypes.ParticleState.
var state: int = GameTypes.ParticleState.DRIFTING
## Travel direction (unit Vector2i).
var dir: Vector2i = GameTypes.DIR_RIGHT
## Grid cell the particle is on (or moving to).
var cell: Vector2i = Vector2i.ZERO
## Pixel size of one grid cell.
var cell_size: float = 64.0
## Debug wireframe mode: outline and a text label only.
var wireframe: bool = false
## Reduced motion: no pulsing, and the state abbreviation is written under
## the particle (spec 14.5).
var static_labels: bool = false
## Slide endpoints in layer pixels, owned by the board's replay.
var move_from: Vector2 = Vector2.ZERO
var move_to: Vector2 = Vector2.ZERO
## Offset inside the cell when several particles share it.
var stack_offset: Vector2 = Vector2.ZERO

var _phase: float = 0.0
# crystallize(): seconds hidden before the facets show, seconds left, total
# seconds and the facet colour. Real seconds (the raw _process delta): the
# board passes real seconds too (fragment_form_seconds() and the facets come
# from its _step_seconds, already divided by the cascade speed), so they stay
# in step with the replay at any debug speed.
var _hidden_left: float = 0.0
var _crystal_left: float = 0.0
var _crystal_total: float = 1.0
var _crystal_color: Color = Color.WHITE


func _ready() -> void:
	_light = LightLayer.new()
	_light.name = "Light"
	_light.particle = self
	_light.show_behind_parent = true
	_light.material = LightTextures.additive_material()
	add_child(_light)
	_phase = float(particle_id) * 0.7
	set_process(not static_labels or _crystal_left > 0.0 or _hidden_left > 0.0)


func _process(delta: float) -> void:
	_phase += delta
	if _hidden_left > 0.0:
		_hidden_left = maxf(0.0, _hidden_left - delta)
		if _hidden_left <= 0.0:
			visible = true
	elif _crystal_left > 0.0:
		_crystal_left = maxf(0.0, _crystal_left - delta)
	if _crystal_left <= 0.0 and _hidden_left <= 0.0 and static_labels:
		set_process(false)
	queue_redraw()


## Overlays crystal facets in `color` that fade out over `seconds`. With a
## `delay` (seconds) the particle is hidden first and appears, crystallized,
## when it has passed.
func crystallize(seconds: float, color: Color, delay: float = 0.0) -> void:
	_crystal_total = maxf(0.01, seconds)
	_crystal_left = _crystal_total
	_crystal_color = color
	_hidden_left = maxf(0.0, delay)
	if _hidden_left > 0.0:
		visible = false
	set_process(true)
	queue_redraw()


## True while crystallize() is under way: hidden for its delay or showing
## its facets.
func is_crystallized() -> bool:
	return _crystal_left > 0.0 or _hidden_left > 0.0


## Seconds the particle stays hidden before it appears (crystallize()'s
## delay); 0 once it shows.
func reveal_delay() -> float:
	return _hidden_left


## Copies type, density, state and dir from a TurnResult "spawn" event or an
## "operate" output snapshot.
func apply_snapshot(snapshot: Dictionary) -> void:
	var snapshot_type: int = snapshot.get("type", type)
	var snapshot_density: int = snapshot.get("density", density)
	var snapshot_state: int = snapshot.get("state", state)
	var snapshot_dir: Vector2i = snapshot.get("dir", dir)
	type = snapshot_type
	density = snapshot_density
	state = snapshot_state
	dir = snapshot_dir
	queue_redraw()


## Turns pulsing off / on (reduced motion) and shows the state abbreviation.
func set_static_labels(enabled: bool) -> void:
	static_labels = enabled
	set_process(not enabled or _crystal_left > 0.0 or _hidden_left > 0.0)
	queue_redraw()


## Body radius in pixels.
func radius() -> float:
	return radius_for(density, cell_size)


## "Amplitude circle particle, density 5, drifting".
func describe() -> String:
	return GameTypes.describe_particle(type, density, state)


## Called by the LightLayer: the halo and trail of this particle.
func _draw_light(canvas: CanvasItem) -> void:
	if wireframe:
		return
	var body: float = radius()
	if not static_labels:
		body *= pulse_scale(state, density, _phase)
	draw_light(canvas, Vector2.ZERO, body, type, state, 1.0, Vector2(dir), density)


func _draw() -> void:
	var body: float = radius()
	if not static_labels and not wireframe:
		body *= pulse_scale(state, density, _phase)
	var sub_label: String = GameTypes.state_abbreviation(state) if static_labels else ""
	draw_icon(self, Vector2.ZERO, body, type, state, str(density), 1.0, wireframe, Vector2(dir), sub_label, density, false)
	if _light != null:
		_light.queue_redraw()
	if _crystal_left > 0.0 and not wireframe:
		draw_crystal(self, Vector2.ZERO, body * 1.35, _crystal_color, _crystal_left / _crystal_total)


# ----------------------------------------------------------------------------
# Density and weight (pure)
# ----------------------------------------------------------------------------

## Halo alpha for a particle of `p_density` in `p_state`: 0 at density 1,
## rising with density (at most DENSITY_GLOW_MAX at density 9); Dense adds
## DENSE_GLOW_BASE and glows 1.4x as strongly.
static func glow_alpha(p_density: int, p_state: int) -> float:
	var weight: float = float(clampi(p_density, 1, GameTypes.MAX_DENSITY) - 1) / float(GameTypes.MAX_DENSITY - 1)
	var alpha: float = DENSITY_GLOW_MAX * weight
	if p_state == GameTypes.ParticleState.DENSE:
		alpha = DENSE_GLOW_BASE + alpha * 1.4
	return alpha


## The halo actually drawn (draw_icon()): glow_alpha(), with `p_density` 0
## (icons) counting as density 5 for a Dense particle and as no halo
## otherwise; 0 under reduced motion and in high contrast (no glow there).
static func halo_alpha(p_density: int, p_state: int, is_reduced: bool, is_high_contrast: bool) -> float:
	if is_reduced or is_high_contrast:
		return 0.0
	if p_state == GameTypes.ParticleState.DENSE:
		return glow_alpha(p_density if p_density > 0 else 5, p_state)
	if p_density > 0:
		return glow_alpha(p_density, p_state)
	return 0.0


## True when a Dense particle shows its ring instead of the halo: whenever
## halo_alpha() is 0 for it (reduced motion, high contrast).
static func dense_ring(p_state: int, is_reduced: bool, is_high_contrast: bool) -> bool:
	return p_state == GameTypes.ParticleState.DENSE and (is_reduced or is_high_contrast)


## Body scale at animation time `phase`: Excited jitters fast, Refined holds
## still, Dense breathes slowly and deeply, the rest pulse gently, a little
## slower the denser they are.
static func pulse_scale(p_state: int, p_density: int, phase: float) -> float:
	match p_state:
		GameTypes.ParticleState.EXCITED:
			return 1.0 + 0.08 * sin(phase * 14.0)
		GameTypes.ParticleState.REFINED:
			return 1.0
		GameTypes.ParticleState.DENSE:
			return 1.0 + 0.055 * sin(phase * 1.7)
	var speed: float = 3.4 - 0.15 * float(clampi(p_density, 1, GameTypes.MAX_DENSITY))
	return 1.0 + 0.035 * sin(phase * speed)


## The slide curve of one replay step: `t` (0-1 of the slide) to the part of
## the way covered. Every state starts at 0 and ends at 1; a Dense particle
## lags behind (it starts slow and catches up late), more so the denser it
## is. Others use smoothstep.
static func travel_ease(t: float, p_state: int, p_density: int) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	if p_state == GameTypes.ParticleState.DENSE:
		var heaviness: float = 0.6 + 0.08 * float(clampi(p_density, 1, GameTypes.MAX_DENSITY))
		x = pow(x, 1.0 + heaviness)
	return x * x * (3.0 - 2.0 * x)


# ----------------------------------------------------------------------------
# Static drawing
# ----------------------------------------------------------------------------

## Halo alpha at density 9 (Drifting, Excited, Refined, Fragmented).
const DENSITY_GLOW_MAX: float = 0.26
## Extra halo alpha of the Dense state.
const DENSE_GLOW_BASE: float = 0.14


## Radius of the light core for a shape of `shape_radius`.
static func core_radius(shape_radius: float) -> float:
	return maxf(CORE_MIN, shape_radius * CORE_SHARE)


## True when the light core is drawn: the icon is big enough that the core
## leaves its pattern readable, and no density label sits on the centre.
static func core_shown(icon_radius: float, has_label: bool) -> bool:
	return icon_radius >= CORE_MIN_ICON and not has_label


## Halo quads of the trail: 5 for Excited when glow is allowed, else 0.
static func trail_copies(p_state: int, is_reduced: bool, is_high_contrast: bool) -> int:
	if p_state == GameTypes.ParticleState.EXCITED and not is_reduced and not is_high_contrast:
		return TRAIL_COPIES
	return 0


## True when an Excited particle shows the solid ghost trail instead of the
## glow trail: in high contrast (no glow there) without reduced motion, so the
## state still reads. Under reduced motion the "EX" label is the cue.
static func solid_trail(p_state: int, is_reduced: bool, is_high_contrast: bool) -> bool:
	return p_state == GameTypes.ParticleState.EXCITED and is_high_contrast and not is_reduced


## Draws the halo and the Excited trail (glow) on `canvas`, with the
## canvas's own blending. Nothing when glow is off.
static func draw_light(
		canvas: CanvasItem, center: Vector2, icon_radius: float, p_type: int, p_state: int,
		alpha: float, trail_dir: Vector2, p_density: int) -> void:
	if icon_radius < 2.0:
		return
	var is_reduced: bool = ThemePalette.reduced_motion()
	var is_high_contrast: bool = ThemePalette.high_contrast()
	var fill: Color = ThemePalette.particle_color(p_type)
	var texture: Texture2D = LightTextures.halo()
	var halo: float = halo_alpha(p_density, p_state, is_reduced, is_high_contrast)
	if halo > 0.01:
		var reach: float = 1.5 if p_state == GameTypes.ParticleState.DENSE else 1.4
		_draw_halo_quad(canvas, texture, center, icon_radius * reach, Color(fill.r, fill.g, fill.b, halo * alpha))
	var copies: int = trail_copies(p_state, is_reduced, is_high_contrast)
	if copies > 0 and trail_dir != Vector2.ZERO:
		var back: Vector2 = -trail_dir.normalized()
		for i: int in range(copies, 0, -1):
			var fade: float = 1.0 - float(i) / float(copies + 1)
			_draw_halo_quad(
				canvas, texture, center + back * icon_radius * 0.6 * float(i),
				icon_radius * (1.25 - 0.1 * float(i)), Color(fill.r, fill.g, fill.b, 0.4 * fade * alpha))


static func _draw_halo_quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, reach: float, tint: Color) -> void:
	canvas.draw_texture_rect(texture, Rect2(center - Vector2(reach, reach), Vector2(reach, reach) * 2.0), false, tint)


## Body radius for a density on a cell of `p_cell_size` pixels: density 1 is
## about 18% of the cell, density 9 about 36%.
static func radius_for(p_density: int, p_cell_size: float) -> float:
	return p_cell_size * (0.16 + 0.022 * float(clampi(p_density, 1, GameTypes.MAX_DENSITY)))


## Outline points of a particle shape (&"circle", &"square", &"triangle",
## &"diamond") of roughly `shape_radius` around `center`.
static func shape_points(shape: StringName, shape_radius: float, center: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	match shape:
		&"square":
			var half: float = shape_radius * 0.86
			points.append(center + Vector2(-half, -half))
			points.append(center + Vector2(half, -half))
			points.append(center + Vector2(half, half))
			points.append(center + Vector2(-half, half))
		&"triangle":
			points.append(center + Vector2(0.0, -shape_radius * 1.2))
			points.append(center + Vector2(shape_radius * 1.05, shape_radius * 0.62))
			points.append(center + Vector2(-shape_radius * 1.05, shape_radius * 0.62))
		&"diamond":
			points.append(center + Vector2(0.0, -shape_radius * 1.15))
			points.append(center + Vector2(shape_radius * 1.05, 0.0))
			points.append(center + Vector2(0.0, shape_radius * 1.15))
			points.append(center + Vector2(-shape_radius * 1.05, 0.0))
		_:
			var segments: int = 24
			for i: int in segments:
				var angle: float = TAU * float(i) / float(segments)
				points.append(center + Vector2(cos(angle), sin(angle)) * shape_radius)
	return points


## Draws one particle on `canvas` (call it from that item's _draw).
##   label      text in the middle (usually the density), "" for none
##   alpha      overall opacity
##   trail_dir  travel direction, used for the Excited trail
##   p_light    draw the halo and trail here (false: the caller's light layer does)
##   sub_label  small text under the particle (state abbreviation)
##   p_density  > 0: a halo whose strength follows the density (glow_alpha());
##              0 (icons): only the Dense state glows, as at density 5
static func draw_icon(
		canvas: CanvasItem, center: Vector2, icon_radius: float, p_type: int,
		p_state: int = GameTypes.ParticleState.DRIFTING, label: String = "", alpha: float = 1.0,
		p_wireframe: bool = false, trail_dir: Vector2 = Vector2.ZERO, sub_label: String = "",
		p_density: int = 0, p_light: bool = true) -> void:
	if icon_radius < 2.0:
		return
	var shape: StringName = GameTypes.particle_shape(p_type)
	var fill: Color = ThemePalette.particle_color(p_type)
	fill.a *= alpha
	var outline: Color = ThemePalette.particle_outline(p_type)
	outline.a *= alpha
	var outline_width: float = ThemePalette.particle_outline_width(icon_radius)
	var points: PackedVector2Array = shape_points(shape, icon_radius, center)
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])
	var label_size: int = maxi(8, roundi(icon_radius * 1.15))

	if p_wireframe:
		canvas.draw_polyline(closed, fill, 1.5)
		var wire_text: String = GameTypes.particle_type_letter(p_type) + label
		if p_state != GameTypes.ParticleState.DRIFTING:
			wire_text += GameTypes.state_abbreviation(p_state)
		ThemePalette.draw_text_centered(canvas, center, wire_text, maxi(8, roundi(icon_radius * 0.8)), Color(1.0, 1.0, 1.0, alpha))
		return

	var is_reduced: bool = ThemePalette.reduced_motion()
	var is_high_contrast: bool = ThemePalette.high_contrast()
	if dense_ring(p_state, is_reduced, is_high_contrast):
		# Dense without glow: a solid ring in the particle's colour around the
		# shape (Refined's outer outline is pale and has facet lines).
		var ring: PackedVector2Array = shape_points(shape, icon_radius * 1.32, center)
		ring.append(ring[0])
		canvas.draw_polyline(ring, fill, maxf(2.0, outline_width * 1.3), true)
	if p_light:
		draw_light(canvas, center, icon_radius, p_type, p_state, alpha, trail_dir, p_density)
	if solid_trail(p_state, is_reduced, is_high_contrast) and trail_dir != Vector2.ZERO:
		var back: Vector2 = -trail_dir.normalized()
		for i: int in range(3, 0, -1):
			var ghost: PackedVector2Array = shape_points(
				shape, icon_radius * (1.0 - 0.17 * float(i)), center + back * icon_radius * 0.75 * float(i))
			canvas.draw_colored_polygon(ghost, Color(fill.r, fill.g, fill.b, 0.3 * alpha / float(i)))

	var pattern_color: Color = fill.darkened(0.5)
	pattern_color.a = alpha
	if p_state == GameTypes.ParticleState.FRAGMENTED:
		_draw_shards(canvas, points, center, icon_radius, fill, outline, outline_width)
	else:
		canvas.draw_colored_polygon(points, fill)
		_draw_pattern(canvas, shape, center, icon_radius, pattern_color)
		var border: float = outline_width * (1.6 if shape == &"circle" else 1.0)
		canvas.draw_polyline(closed, outline, border, true)

	if p_state == GameTypes.ParticleState.REFINED:
		# Crystalline look: a second, pale outline and facets towards the middle.
		var crystal: Color = Color(0.82, 0.96, 1.0, alpha)
		var outer: PackedVector2Array = shape_points(shape, icon_radius * 1.24, center)
		var outer_closed: PackedVector2Array = outer.duplicate()
		outer_closed.append(outer[0])
		canvas.draw_polyline(outer_closed, crystal, maxf(1.5, outline_width * 0.8), true)
		var stride: int = maxi(1, points.size() / 4)
		for i: int in range(0, points.size(), stride):
			canvas.draw_line(outer[i], points[i].lerp(center, 0.35), crystal, 1.5, true)

	if core_shown(icon_radius, not label.is_empty()):
		var core: float = core_radius(icon_radius)
		canvas.draw_circle(center, core + CORE_RIM, Color(ThemePalette.board_background(), alpha))
		var solus: Color = ThemePalette.solus()
		solus.a *= alpha
		canvas.draw_circle(center, core, solus)

	if not label.is_empty():
		ThemePalette.draw_text_centered(
			canvas, center, label, label_size, Color(1.0, 1.0, 1.0, alpha),
			maxi(3, label_size / 4), Color(0.0, 0.0, 0.0, alpha))
	if not sub_label.is_empty():
		var sub_size: int = maxi(8, roundi(icon_radius * 0.7))
		ThemePalette.draw_text_centered(
			canvas, center + Vector2(0.0, icon_radius * 1.25 + float(sub_size) * 0.5), sub_label, sub_size,
			Color(1.0, 1.0, 1.0, alpha), 3, Color(0.0, 0.0, 0.0, alpha))


## The fill pattern of a shape (14.3). Amplitude circles are solid: nothing to add.
static func _draw_pattern(canvas: CanvasItem, shape: StringName, center: Vector2, shape_radius: float, color: Color) -> void:
	var line_width: float = maxf(1.0, shape_radius * 0.09)
	match shape:
		&"square":
			# Diagonal hatch, clipped to the square analytically.
			var half: float = shape_radius * 0.86
			var step: float = half * 0.5
			var offset: float = -2.0 * half + step
			while offset < 2.0 * half - 0.01:
				var x_start: float = maxf(-half, -half - offset)
				var x_end: float = minf(half, half - offset)
				if x_end > x_start:
					canvas.draw_line(
						center + Vector2(x_start, x_start + offset), center + Vector2(x_end, x_end + offset),
						color, line_width)
				offset += step
		&"triangle":
			var dot: float = maxf(1.0, shape_radius * 0.1)
			var spots: Array[Vector2] = [
				Vector2(0.0, -0.62), Vector2(-0.34, -0.05), Vector2(0.34, -0.05),
				Vector2(-0.62, 0.4), Vector2(0.0, 0.4), Vector2(0.62, 0.4),
			]
			for spot: Vector2 in spots:
				canvas.draw_circle(center + spot * shape_radius, dot, color)
		&"diamond":
			var half_width: float = shape_radius * 1.05
			var half_height: float = shape_radius * 1.15
			for row: int in range(-2, 3):
				var y: float = float(row) * half_height * 0.3
				var reach: float = half_width * (1.0 - absf(y) / half_height) * 0.9
				canvas.draw_line(center + Vector2(-reach, y), center + Vector2(reach, y), color, line_width)


## Fragmented state: the shape cut into wedges that drift apart.
static func _draw_shards(
		canvas: CanvasItem, points: PackedVector2Array, center: Vector2, shape_radius: float,
		fill: Color, outline: Color, outline_width: float) -> void:
	var count: int = points.size()
	var wedges: int = count if count <= 4 else 4
	var per_wedge: int = maxi(1, count / wedges)
	for wedge: int in wedges:
		var first: int = wedge * per_wedge
		var shard: PackedVector2Array = PackedVector2Array()
		shard.append(center)
		var middle: Vector2 = Vector2.ZERO
		for k: int in per_wedge + 1:
			var point: Vector2 = points[(first + k) % count]
			shard.append(point)
			middle += point
		middle /= float(per_wedge + 1)
		var push: Vector2 = (middle - center).normalized() * shape_radius * 0.2
		# Shrink each shard a little towards its own middle so the gaps show.
		var shard_middle: Vector2 = (center + middle) * 0.5
		for k: int in shard.size():
			shard[k] = shard_middle + (shard[k] - shard_middle) * 0.84 + push
		canvas.draw_colored_polygon(shard, fill)
		var shard_closed: PackedVector2Array = shard.duplicate()
		shard_closed.append(shard[0])
		canvas.draw_polyline(shard_closed, outline, maxf(1.0, outline_width * 0.7), true)


## Crystal facets around `center`: a hexagon of `crystal_radius` with lines
## from each corner towards the middle, in `color` at `alpha` (0-1). Used by
## crystallize() and by the board's crystal effects.
static func draw_crystal(canvas: CanvasItem, center: Vector2, crystal_radius: float, color: Color, alpha: float = 1.0) -> void:
	if crystal_radius < 2.0 or alpha <= 0.0:
		return
	var tint: Color = Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))
	var width: float = maxf(1.5, crystal_radius * 0.07)
	var corners: PackedVector2Array = PackedVector2Array()
	for i: int in 6:
		var angle: float = TAU * float(i) / 6.0 - PI * 0.5
		corners.append(center + Vector2(cos(angle), sin(angle)) * crystal_radius)
	var closed: PackedVector2Array = corners.duplicate()
	closed.append(corners[0])
	canvas.draw_polyline(closed, tint, width, true)
	for i: int in 6:
		canvas.draw_line(corners[i], corners[i].lerp(center, 0.55), tint, maxf(1.0, width * 0.7), true)
