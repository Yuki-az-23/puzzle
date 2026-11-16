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
## Dense = glow, Refined = crystalline outline, Fragmented = split into shards.
##
## The static draw_icon() draws the same picture on any CanvasItem (used by
## the wave preview, the collectors and the sources).

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")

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


func _ready() -> void:
	_phase = float(particle_id) * 0.7
	set_process(not static_labels)


func _process(delta: float) -> void:
	_phase += delta
	queue_redraw()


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
	set_process(not enabled)
	queue_redraw()


## Body radius in pixels.
func radius() -> float:
	return radius_for(density, cell_size)


## "Red circle particle, density 5, drifting".
func describe() -> String:
	return GameTypes.describe_particle(type, density, state)


func _draw() -> void:
	var body: float = radius()
	if not static_labels and not wireframe:
		match state:
			GameTypes.ParticleState.EXCITED:
				body *= 1.0 + 0.08 * sin(_phase * 14.0)
			GameTypes.ParticleState.REFINED:
				pass
			_:
				body *= 1.0 + 0.035 * sin(_phase * 3.0)
	var sub_label: String = GameTypes.state_abbreviation(state) if static_labels else ""
	draw_icon(self, Vector2.ZERO, body, type, state, str(density), 1.0, wireframe, Vector2(dir), sub_label)


# ----------------------------------------------------------------------------
# Static drawing
# ----------------------------------------------------------------------------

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
##   sub_label  small text under the particle (state abbreviation)
static func draw_icon(
		canvas: CanvasItem, center: Vector2, icon_radius: float, p_type: int,
		p_state: int = GameTypes.ParticleState.DRIFTING, label: String = "", alpha: float = 1.0,
		p_wireframe: bool = false, trail_dir: Vector2 = Vector2.ZERO, sub_label: String = "") -> void:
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
		var wire_text: String = GameTypes.particle_type_name(p_type).left(1) + label
		if p_state != GameTypes.ParticleState.DRIFTING:
			wire_text += GameTypes.state_abbreviation(p_state)
		ThemePalette.draw_text_centered(canvas, center, wire_text, maxi(8, roundi(icon_radius * 0.8)), Color(1.0, 1.0, 1.0, alpha))
		return

	match p_state:
		GameTypes.ParticleState.DENSE:
			canvas.draw_circle(center, icon_radius * 1.5, Color(fill.r, fill.g, fill.b, 0.16 * alpha))
			canvas.draw_circle(center, icon_radius * 1.25, Color(fill.r, fill.g, fill.b, 0.24 * alpha))
		GameTypes.ParticleState.EXCITED:
			if trail_dir != Vector2.ZERO:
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

	if not label.is_empty():
		ThemePalette.draw_text_centered(
			canvas, center, label, label_size, Color(1.0, 1.0, 1.0, alpha),
			maxi(3, label_size / 4), Color(0.0, 0.0, 0.0, alpha))
	if not sub_label.is_empty():
		var sub_size: int = maxi(8, roundi(icon_radius * 0.7))
		ThemePalette.draw_text_centered(
			canvas, center + Vector2(0.0, icon_radius * 1.25 + float(sub_size) * 0.5), sub_label, sub_size,
			Color(1.0, 1.0, 1.0, alpha), 3, Color(0.0, 0.0, 0.0, alpha))


## The fill pattern of a shape (14.3). Red circles are solid: nothing to add.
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
