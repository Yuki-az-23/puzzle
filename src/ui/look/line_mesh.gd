extends RefCounted
## LineMesh: antialiased lines and plain filled shapes gathered in ONE
## triangle list, drawn with one command (light-perf fix, 2026-11-26; moved
## out of GridGlass on 2026-12-22, so a cell's rings and the board's paths
## use the same lines without a cyclic preload).
##
##     const LineMesh := preload("res://src/ui/look/line_mesh.gd")
##     var mesh: LineMesh = LineMesh.new()
##     mesh.line(path, color, width)          # open, or a loop when it ends where it starts
##     mesh.shape(points, color)              # a convex polygon
##     mesh.dashes(from, to, color, width, dash, gap)
##     mesh.segment(from, to, color, width)   # one straight piece, crisp
##     mesh.disc(centre, radius, color)       # a filled circle, soft rim
##     mesh.band(outer, inner, color_out, color_in)
##     mesh.cross(at, arm, color, width)
##     mesh.draw(self)                        # from the CanvasItem's _draw()
##
## WHY. The canvas renderer cannot join a polygon, an arc or a polyline with
## the next one, and an antialiased polyline is three commands (its line and
## its two feathers). A cell's ring, its fill and its forecast, or a board's
## twenty dashed paths, are one list here: one draw call.
##
## THE LINE is the renderer's own antialiased polyline: the core at full
## alpha plus `feather` px on each side fading to 0, mitred joints, ends that
## run on `feather` px, and no ends on a loop (add_line(), GridGlass's
## header). FEATHER (1.25 px) is the renderer's. On a phone a canvas pixel is
## two or three screen pixels, so that feather would blur a thin line over a
## small cell's digits: feather_for() gives about one SCREEN pixel instead.
##
## Pure but for draw() and feather_for(), which take the canvas item. The
## caller picks every colour.

## The renderer's antialiasing feather, in canvas px on each side.
const FEATHER: float = 1.25
## The longest a mitred joint may be, in line widths: a star's tips (2.6) come
## out as sharp as the renderer draws them.
const MITER_MOST: float = 4.0
## How far a disc's straight sides may stay inside the true circle, in px.
const DISC_ERROR: float = 0.04
## How far the tip of an arrow head that points in between the arms of a cross
## stays behind that cross's middle, px (arrow_between()).
const ARMS_CLEAR: float = 0.5
## The least feather (a canvas scaled up a lot).
const FEATHER_LEAST: float = 0.3

## A plain triangle list: every three points are one triangle, one colour
## per point.
var points: PackedVector2Array = PackedVector2Array()
var colors: PackedColorArray = PackedColorArray()
## The feather line(), dashes() and arrow() use.
var feather: float = FEATHER


func _init(p_feather: float = FEATHER) -> void:
	feather = p_feather


func is_empty() -> bool:
	return points.size() < 3


## An antialiased line through `path` (add_line()).
func line(path: PackedVector2Array, color: Color, width: float) -> void:
	add_line(points, colors, path, color, width, feather)


## A convex polygon, no feather.
func shape(outline: PackedVector2Array, color: Color) -> void:
	add_fan(points, colors, outline, color)


## A straight line from `from` to `to`: crisp ends, no feather.
func segment(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	add_segment(points, colors, from, to, color, width)


## A dashed line from `from` to `to`: dashes of `dash` px with `gap` px
## between, the first starting at `from`; the last is cut at `to`. Crisp
## ends, no feather (as CanvasItem.draw_dashed_line()).
func dashes(from: Vector2, to: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
	var total: float = from.distance_to(to)
	if total < 0.5 or dash <= 0.0:
		return
	var way: Vector2 = (to - from) / total
	var at: float = 0.0
	while at < total:
		var stop: float = minf(at + dash, total)
		# A last crumb of a dash would read as a dot off the line.
		if stop - at >= minf(dash * 0.35, total):
			segment(from + way * at, from + way * stop, color, width)
		at += dash + maxf(gap, 0.0)


## A solid arrow head: its tip at `tip`, pointing along `way`, `length`
## long and `width` wide at the base.
func arrow(tip: Vector2, way: Vector2, length: float, width: float, color: Color) -> void:
	if length <= 0.0 or width <= 0.0 or way == Vector2.ZERO:
		return
	var forward: Vector2 = way.normalized()
	var side: Vector2 = Vector2(-forward.y, forward.x) * width * 0.5
	var base: Vector2 = tip - forward * length
	add_fan(points, colors, PackedVector2Array([tip, base + side, base - side]), color)


## Whether `box` reaches into the arrow head that arrow() draws, `way` one of
## the four ways along the axes: a triangle, so there is room beside its tip.
static func arrow_meets(tip: Vector2, way: Vector2, length: float, width: float, box: Rect2) -> bool:
	# How far behind the tip the box begins and ends; the head is widest at
	# the end that lies furthest back in it.
	var one: float = (tip - box.position).dot(way)
	var other: float = (tip - box.end).dot(way)
	var back: float = minf(maxf(one, other), length)
	if back <= 0.0 or minf(one, other) >= length:
		return false
	var side: Vector2 = Vector2(way.y, way.x).abs()
	return maxf((box.position - tip).dot(side), (tip - box.end).dot(side)) < width * 0.5 * back / length


## Whether that arrow head points in between two arms of a cross that fills
## `box`: they go back from its middle at half a right angle, and no head
## that is longer than half its width is blunter.
static func arrow_between(tip: Vector2, way: Vector2, box: Rect2) -> bool:
	var ahead: Vector2 = box.get_center() - tip
	return ahead.dot(way) - absf(ahead.cross(way)) >= ARMS_CLEAR


## A filled circle with a soft rim (as draw_circle(..., antialiased)): solid
## to `radius`, then `feather` px fading to 0.
func disc(centre: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0 or color.a <= 0.0:
		return
	var soft: float = feather * minf(1.0, radius)
	var clear: Color = Color(color, 0.0)
	# As many sides as keep the rim within DISC_ERROR px of round.
	var sides: int = clampi(ceili(PI / acos(maxf(0.0, 1.0 - DISC_ERROR / radius))), 12, 64)
	var from: Vector2 = Vector2.RIGHT
	for i: int in sides:
		var to: Vector2 = Vector2.from_angle(TAU * float(i + 1) / float(sides))
		var a: Vector2 = centre + from * radius
		var b: Vector2 = centre + to * radius
		var a_out: Vector2 = centre + from * (radius + soft)
		var b_out: Vector2 = centre + to * (radius + soft)
		points.append_array([centre, a, b, a, a_out, b_out, a, b_out, b])
		colors.append_array([color, color, color, color, clear, clear, color, clear, color])
		from = to


## The band between two outlines of the same point count, `outer_color` at
## the outer one and `inner_color` at the inner one.
func band(outer: PackedVector2Array, inner: PackedVector2Array, outer_color: Color, inner_color: Color) -> void:
	var count: int = outer.size()
	if count < 3 or inner.size() != count:
		return
	for i: int in count:
		var j: int = (i + 1) % count
		points.append_array([outer[i], outer[j], inner[j], outer[i], inner[j], inner[i]])
		colors.append_array([outer_color, outer_color, inner_color, outer_color, inner_color, inner_color])


## A soft line as the renderer draws it for any width: a line thinner than
## 1 px has thinner feathers too (FEATHER x its width).
func soft_line(path: PackedVector2Array, color: Color, width: float) -> void:
	if width > 0.0:
		add_line(points, colors, path, color, width, feather * minf(1.0, width))
## A diagonal cross centred on `at`: two lines reaching `arm` px to every
## side.
func cross(at: Vector2, arm: float, color: Color, width: float) -> void:
	add_segment(points, colors, at + Vector2(-arm, -arm), at + Vector2(arm, arm), color, width)
	add_segment(points, colors, at + Vector2(-arm, arm), at + Vector2(arm, -arm), color, width)


## Draws the list on `canvas`: one command, nothing when it is empty.
func draw(canvas: CanvasItem) -> void:
	if canvas != null:
		draw_to(canvas.get_canvas_item())


## The same by the item's RID (a StyleBox draws with it).
func draw_to(canvas: RID) -> void:
	if not is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas, PackedInt32Array(), points, colors)


## The pieces of the line `path` that lie outside every box of `boxes`, in the
## line's order (pure; grow a box by half the line's width first). A loop (its
## last point is its first) that is cut comes back as open pieces, its end
## running on into its start; one that is not cut stays a loop.
static func pieces_off(path: PackedVector2Array, boxes: Array[Rect2]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var piece: PackedVector2Array = PackedVector2Array()
	for i: int in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var gaps: Array[Vector2] = []
		for box: Rect2 in boxes:
			var inside: Vector2 = _share_inside(a, b, box)
			if inside.y > inside.x:
				gaps.append(inside)
		gaps.sort()
		var at: float = 0.0
		for gap: Vector2 in gaps:
			if gap.y <= at:
				continue
			if gap.x > at:
				if piece.is_empty():
					piece.append(a.lerp(b, at))
				piece.append(a.lerp(b, gap.x))
			if piece.size() > 1:
				out.append(piece)
			piece = PackedVector2Array()
			at = gap.y
		if at < 1.0:
			if piece.is_empty():
				piece.append(a.lerp(b, at))
			piece.append(b)
	if piece.size() < 2:
		return out
	if not out.is_empty() and path[0] == path[path.size() - 1] and out[0][0] == path[0]:
		piece.append_array(out[0].slice(1))
		out[0] = piece
	else:
		out.append(piece)
	return out


## The part of the way from `a` to `b` that is inside `box`: (from, to) as
## shares of it, ZERO where none is.
static func _share_inside(a: Vector2, b: Vector2, box: Rect2) -> Vector2:
	var way: Vector2 = b - a
	var from: float = 0.0
	var to: float = 1.0
	for axis: int in 2:
		if absf(way[axis]) < 0.00001:
			if a[axis] <= box.position[axis] or a[axis] >= box.end[axis]:
				return Vector2.ZERO
			continue
		var near: float = (box.position[axis] - a[axis]) / way[axis]
		var far: float = (box.end[axis] - a[axis]) / way[axis]
		from = maxf(from, minf(near, far))
		to = minf(to, maxf(near, far))
	return Vector2(from, to) if to > from else Vector2.ZERO


## About one screen pixel in the canvas item's own px, at most FEATHER.
static func feather_for(canvas: CanvasItem) -> float:
	if canvas == null or not canvas.is_inside_tree():
		return FEATHER
	var scale: float = canvas.get_viewport_transform().get_scale().x * canvas.get_global_transform().get_scale().x
	return clampf(1.0 / maxf(scale, 0.01), FEATHER_LEAST, FEATHER)


## An antialiased line through `path`, `width` px wide in `color`,
## appended as triangles, the way the renderer draws draw_polyline(path,
## color, width, true): the core at the colour's alpha and `p_feather` px on
## each side fading to 0, mitred at every inner point, and at each end
## the line runs on `p_feather` px more, fading to 0. A path whose last point
## is its first is a loop: mitred at every point and with no ends, as the
## renderer draws it.
static func add_line(p_points: PackedVector2Array, p_colors: PackedColorArray, path: PackedVector2Array, color: Color, width: float, p_feather: float = FEATHER) -> void:
	var count: int = path.size()
	if count < 2 or color.a <= 0.0:
		return
	# A path that ends where it starts is a loop (as the renderer treats
	# it): mitred at every point, the first too, and no ends.
	var closed: bool = count > 3 and path[0].is_equal_approx(path[count - 1])
	if closed:
		path = path.slice(0, count - 1)
		count -= 1
	var half: float = width * 0.5
	var offsets: Array[float] = [-(half + p_feather), -half, half, half + p_feather]
	var clear: Color = Color(color.r, color.g, color.b, 0.0)
	var tints: Array[Color] = [clear, color, color, clear]
	var normals: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		normals.append(_miter(path, i, closed))
	for i: int in (count if closed else count - 1):
		var j: int = (i + 1) % count
		for band: int in 3:
			var a0: Vector2 = path[i] + normals[i] * offsets[band]
			var a1: Vector2 = path[i] + normals[i] * offsets[band + 1]
			var b0: Vector2 = path[j] + normals[j] * offsets[band]
			var b1: Vector2 = path[j] + normals[j] * offsets[band + 1]
			var ca0: Color = tints[band]
			var ca1: Color = tints[band + 1]
			p_points.append_array([a0, b0, b1, a0, b1, a1])
			p_colors.append_array([ca0, ca0, ca1, ca0, ca1, ca1])
	if closed:
		return
	# The ends: the core runs on `p_feather` px, fading out.
	for end: int in [0, count - 1]:
		var inward: int = 1 if end == 0 else count - 2
		var along: Vector2 = path[end] - path[inward]
		if along.length_squared() < 0.000001:
			continue
		# A mitred frame: the core's end fades along the line, its feathers
		# across it, and the two meet on the diagonals.
		var at: Vector2 = path[end]
		var out: Vector2 = along.normalized() * p_feather
		var core: Vector2 = normals[end] * half
		var rim: Vector2 = normals[end] * (half + p_feather)
		p_points.append_array([at - core, at + core, at + out + rim, at - core, at + out + rim, at + out - rim,
			at - core, at - rim, at + out - rim, at + core, at + rim, at + out + rim])
		p_colors.append_array([color, color, clear, color, clear, clear, color, clear, clear, color, clear, clear])


## The mitred normal at point `i` of `path`, scaled so that a line keeps
## its width through the joint (at most MITER_MOST times the width at a sharp turn);
## at an end of an open path, the end segment's normal. `closed`: the path
## runs on from its last point to its first.
static func _miter(path: PackedVector2Array, i: int, closed: bool = false) -> Vector2:
	var count: int = path.size()
	if not closed and i == 0:
		return _normal(path[0], path[1])
	if not closed and i == count - 1:
		return _normal(path[i - 1], path[i])
	var n_prev: Vector2 = _normal(path[(i - 1 + count) % count], path[i])
	var n_next: Vector2 = _normal(path[i], path[(i + 1) % count])
	var sum: Vector2 = n_prev + n_next
	if sum.length_squared() < 0.000001:
		return n_next
	var miter: Vector2 = sum.normalized()
	return miter / maxf(miter.dot(n_next), 1.0 / MITER_MOST)


static func _normal(a: Vector2, b: Vector2) -> Vector2:
	var d: Vector2 = b - a
	if d.length_squared() < 0.000001:
		return Vector2.ZERO
	return Vector2(-d.y, d.x).normalized()


## A straight line of `width` without antialiasing (as draw_line()).
static func add_segment(p_points: PackedVector2Array, p_colors: PackedColorArray, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var d: Vector2 = b - a
	if d.length_squared() < 0.000001:
		return
	var n: Vector2 = Vector2(-d.y, d.x).normalized() * width * 0.5
	p_points.append_array([a - n, b - n, b + n, a - n, b + n, a + n])
	for k: int in 6:
		p_colors.append(color)


## A convex polygon as a fan from its first point.
static func add_fan(p_points: PackedVector2Array, p_colors: PackedColorArray, outline: PackedVector2Array, color: Color) -> void:
	if color.a <= 0.0:
		return
	for i: int in range(1, outline.size() - 1):
		p_points.append_array([outline[0], outline[i], outline[i + 1]])
		p_colors.append_array([color, color, color])
