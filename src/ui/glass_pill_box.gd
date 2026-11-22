@tool
extends StyleBox
## A glass pill (Dark Stage Phase 2, game look spec sections 8 and 10): a
## capsule (the short side is a half circle) or, with `max_radius`, a
## rounded rectangle, with a glass fill, a thin highlight line along its
## top, an edge, and when focused a ring outside a gap band and a soft warm
## halo outside the ring. Make it with UiStyle.pill_box(state, kind) or, for
## a button, UiStyle.pill_button_box(); this script holds no colours of its
## own (it does not preload UiStyle, so UiStyle can preload it).
##
##     var pill: StyleBox = UiStyle.pill_box(&"focus")
##     pill.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
##
## Drawing order: halo, ring, gap band, fill, lift, highlight, edge. The
## `lift` is a faint light laid over whatever is under the box (a focus box
## brightens the state box under it without hiding its fill or its edge).
## With `edge_dash` above 0 the edge is drawn in dashes (`edge_dash` long,
## EDGE_GAP apart): a disabled pill's shape cue. The ring, its
## gap and the halo are drawn outside the rect (they do not change the
## control's size; _get_draw_rect() reports them), each band concentric with
## the shape (its corners' radius grows by the band's distance). A colour
## with alpha 0 or a width of 0 leaves its part out.
##
## SHAPE: corner_radius() is the corners' radius in a rect: half the short
## side (a capsule, also a vertical one), at most `max_radius` when that is
## 0 or more. radius_for_pads() is the largest radius that keeps a content
## rect inset by the given padding inside the shape, so a button's text
## never crosses its curved ends (UiStyle.pill_button_box() uses it).
## SIZE: the minimum size is the content margins, never less than
## `min_size` (so a pill keeps the exact size of the box it replaces).

## Glass fill.
@export var fill: Color = Color(0, 0, 0, 0.62)
## The highlight line along the top (a short arc inside the edge).
@export var highlight: Color = Color(1, 1, 1, 0.16)
## The pill's edge.
@export var edge: Color = Color(1, 1, 1, 0.4)
@export var edge_width: float = 1.0
## Dash length of the edge; 0: a solid edge.
@export var edge_dash: float = 0.0
## A light laid over the fill (alpha 0: none).
@export var lift: Color = Color(0, 0, 0, 0)
## The focus ring (alpha 0: none), outside a `ring_gap` band of `gap_color`.
@export var ring: Color = Color(0, 0, 0, 0)
@export var ring_width: float = 3.0
@export var ring_gap: float = 2.0
@export var gap_color: Color = Color(0, 0, 0, 1)
## The warm halo outside everything (alpha 0: none).
@export var halo: Color = Color(0, 0, 0, 0)
@export var halo_width: float = 8.0
## The corners' largest radius; below 0: none (a capsule).
@export var max_radius: float = -1.0
## The smallest size the box reports (see SIZE in the header).
@export var min_size: Vector2 = Vector2.ZERO

## Points on each quarter circle of a corner.
const ARC_POINTS: int = 5
## The gap between two dashes of a dashed edge.
const EDGE_GAP: float = 3.0


## The outline of a capsule in `rect` (corners of half the short side).
static func capsule_points(rect: Rect2) -> PackedVector2Array:
	return rounded_points(rect, minf(rect.size.x, rect.size.y) * 0.5)


## The outline of `rect` with corners of `radius` (clamped to half the short
## side), clockwise from the top right corner; always 4 x (ARC_POINTS + 1)
## points, so two outlines can be joined into a band.
static func rounded_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return points
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var centres: Array[Vector2] = [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r),
	]
	for corner: int in 4:
		var start: float = -PI * 0.5 + PI * 0.5 * float(corner)
		for k: int in ARC_POINTS + 1:
			var angle: float = start + PI * 0.5 * float(k) / float(ARC_POINTS)
			points.append(centres[corner] + Vector2(cos(angle), sin(angle)) * r)
	return points


## The largest corner radius that keeps the corner of a content rect inset
## by `pad_h` x `pad_v` inside the rounded shape: (r - h)^2 + (r - v)^2 <= r^2.
static func radius_for_pads(pad_h: float, pad_v: float) -> float:
	var h: float = maxf(0.0, pad_h)
	var v: float = maxf(0.0, pad_v)
	return h + v + sqrt(2.0 * h * v)


## The corners' radius of this box in `rect` (see SHAPE in the header).
func corner_radius(rect: Rect2) -> float:
	var half: float = minf(rect.size.x, rect.size.y) * 0.5
	return half if max_radius < 0.0 else minf(half, max_radius)


## The outline of this box's shape in `rect` grown by `by` (negative
## shrinks), concentric with the shape in `rect`.
func shape_points(rect: Rect2, by: float = 0.0) -> PackedVector2Array:
	return rounded_points(rect.grow(by), maxf(0.0, corner_radius(rect) + by))


func _outer_reach() -> float:
	var reach: float = 0.0
	if ring.a > 0.0 and ring_width > 0.0:
		reach = ring_gap + ring_width
	if halo.a > 0.0 and halo_width > 0.0:
		reach += halo_width
	return reach


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(_outer_reach())


func _get_minimum_size() -> Vector2:
	var margins: Vector2 = Vector2(
		get_content_margin(SIDE_LEFT) + get_content_margin(SIDE_RIGHT),
		get_content_margin(SIDE_TOP) + get_content_margin(SIDE_BOTTOM))
	return Vector2(maxf(maxf(margins.x, edge_width * 2.0), min_size.x), maxf(maxf(margins.y, edge_width * 2.0), min_size.y))


func _test_mask(point: Vector2, rect: Rect2) -> bool:
	return Geometry2D.is_point_in_polygon(point, shape_points(rect))


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var shape: PackedVector2Array = shape_points(rect)
	var has_ring: bool = ring.a > 0.0 and ring_width > 0.0
	var ring_reach: float = ring_gap + ring_width if has_ring else 0.0
	if halo.a > 0.0 and halo_width > 0.0:
		_add_band(to_canvas_item, shape_points(rect, ring_reach + halo_width), shape_points(rect, ring_reach), Color(halo, 0.0), halo)
	if has_ring:
		_add_band(to_canvas_item, shape_points(rect, ring_reach), shape_points(rect, ring_gap), ring, ring)
		if ring_gap > 0.0 and gap_color.a > 0.0:
			_add_band(to_canvas_item, shape_points(rect, ring_gap), shape, gap_color, gap_color)
	if fill.a > 0.0:
		_add_fan(to_canvas_item, shape, fill)
	if lift.a > 0.0:
		_add_fan(to_canvas_item, shape, lift)
	if highlight.a > 0.0 and rect.size.y >= 8.0:
		# A thin arc along the top, inside the edge: from a quarter of the way
		# in at each end.
		var inset: float = edge_width + 1.0
		var top: float = rect.position.y + inset + 0.5
		var radius: float = corner_radius(rect)
		var from: Vector2 = Vector2(rect.position.x + radius * 0.9, top)
		var to: Vector2 = Vector2(rect.end.x - radius * 0.9, top)
		if to.x > from.x:
			RenderingServer.canvas_item_add_line(to_canvas_item, from, to, highlight, 1.0, true)
	if edge.a > 0.0 and edge_width > 0.0:
		if edge_dash > 0.0:
			_add_dashes(to_canvas_item, shape_points(rect, -edge_width * 0.5), edge, edge_width, edge_dash, EDGE_GAP)
		else:
			_add_band(to_canvas_item, shape, shape_points(rect, -edge_width), edge, edge)


## The dashes along the closed outline `points`: `on` long, `off` apart,
## each `width` wide and centred on the outline. Returns them (one
## PackedVector2Array per dash) for tests.
static func dash_runs(points: PackedVector2Array, on: float, off: float) -> Array[PackedVector2Array]:
	var runs: Array[PackedVector2Array] = []
	var count: int = points.size()
	if count < 2 or on <= 0.0:
		return runs
	var period: float = on + maxf(0.0, off)
	var travelled: float = 0.0
	var run: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % count]
		var length: float = a.distance_to(b)
		var at: float = 0.0
		while at < length:
			var phase: float = fmod(travelled + at, period)
			var drawing: bool = phase < on
			var step: float = minf(length - at, (on - phase) if drawing else (period - phase))
			step = maxf(step, 0.0001)
			if drawing:
				if run.is_empty():
					run.append(a.lerp(b, at / length))
				run.append(a.lerp(b, minf(1.0, (at + step) / length)))
			elif not run.is_empty():
				runs.append(run)
				run = PackedVector2Array()
			at += step
		travelled += length
	if run.size() >= 2:
		runs.append(run)
	return runs


static func _add_dashes(canvas: RID, points: PackedVector2Array, color: Color, width: float, on: float, off: float) -> void:
	for run: PackedVector2Array in dash_runs(points, on, off):
		if run.size() >= 2:
			RenderingServer.canvas_item_add_polyline(canvas, run, PackedColorArray([color]), width, true)


## Fills a convex polygon as a triangle fan.
static func _add_fan(canvas: RID, points: PackedVector2Array, color: Color) -> void:
	if points.size() < 3:
		return
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in range(1, points.size() - 1):
		indices.append_array([0, i, i + 1])
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, points, colors)


## Fills the band between `outer` and `inner` (same point count), `outer_color`
## at the outer edge and `inner_color` at the inner one.
static func _add_band(canvas: RID, outer: PackedVector2Array, inner: PackedVector2Array, outer_color: Color, inner_color: Color) -> void:
	var count: int = outer.size()
	if count < 3 or inner.size() != count:
		return
	var vertices: PackedVector2Array = PackedVector2Array(outer)
	vertices.append_array(inner)
	var colors: PackedColorArray = PackedColorArray()
	for i: int in count:
		colors.append(outer_color)
	for i: int in count:
		colors.append(inner_color)
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in count:
		var j: int = (i + 1) % count
		indices.append_array([i, j, count + j, i, count + j, count + i])
	RenderingServer.canvas_item_add_triangle_array(canvas, indices, vertices, colors)
