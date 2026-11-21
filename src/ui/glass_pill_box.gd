@tool
extends StyleBox
## A black-glass pill (Dark Stage Phase 2, game look spec sections 8 and 10):
## a capsule (the short side is a half circle) with a glass fill, a thin
## highlight line along its top, an edge, and when focused a ring outside a
## gap band and a soft warm halo outside the ring. Make it with
## UiStyle.pill_box(state); this script holds no colours of its own (it does
## not preload UiStyle, so UiStyle can preload it).
##
##     var pill: StyleBox = UiStyle.pill_box(&"focus")
##     pill.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
##
## Drawing order: halo, ring, gap band, fill, highlight, edge. The ring, its
## gap and the halo are drawn outside the rect (they do not change the
## control's size; _get_draw_rect() reports them). A colour with alpha 0 or a
## width of 0 leaves its part out.

## Glass fill.
@export var fill: Color = Color(0, 0, 0, 0.62)
## The highlight line along the top (a short arc inside the edge).
@export var highlight: Color = Color(1, 1, 1, 0.16)
## The pill's edge.
@export var edge: Color = Color(1, 1, 1, 0.4)
@export var edge_width: float = 1.0
## The focus ring (alpha 0: none), outside a `ring_gap` band of `gap_color`.
@export var ring: Color = Color(0, 0, 0, 0)
@export var ring_width: float = 3.0
@export var ring_gap: float = 2.0
@export var gap_color: Color = Color(0, 0, 0, 1)
## The warm halo outside everything (alpha 0: none).
@export var halo: Color = Color(0, 0, 0, 0)
@export var halo_width: float = 8.0

## Points on the half circles of each end.
const ARC_POINTS: int = 10


## The outline of a capsule in `rect`, clockwise from the left end's top.
static func capsule_points(rect: Rect2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return points
	var radius: float = minf(rect.size.y, rect.size.x) * 0.5
	var left: Vector2 = Vector2(rect.position.x + radius, rect.get_center().y)
	var right: Vector2 = Vector2(rect.end.x - radius, rect.get_center().y)
	for k: int in ARC_POINTS + 1:
		var angle: float = -PI * 0.5 + PI * float(k) / float(ARC_POINTS)
		points.append(right + Vector2(cos(angle), sin(angle)) * radius)
	for k: int in ARC_POINTS + 1:
		var angle: float = PI * 0.5 + PI * float(k) / float(ARC_POINTS)
		points.append(left + Vector2(cos(angle), sin(angle)) * radius)
	return points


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
	return Vector2(maxf(margins.x, edge_width * 2.0), maxf(margins.y, edge_width * 2.0))


func _test_mask(point: Vector2, rect: Rect2) -> bool:
	return Geometry2D.is_point_in_polygon(point, capsule_points(rect))


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var shape: PackedVector2Array = capsule_points(rect)
	var has_ring: bool = ring.a > 0.0 and ring_width > 0.0
	var ring_outer: Rect2 = rect.grow(ring_gap + ring_width) if has_ring else rect
	if halo.a > 0.0 and halo_width > 0.0:
		_add_band(to_canvas_item, capsule_points(ring_outer.grow(halo_width)), capsule_points(ring_outer), Color(halo, 0.0), halo)
	if has_ring:
		var gap_rect: Rect2 = rect.grow(ring_gap)
		_add_band(to_canvas_item, capsule_points(ring_outer), capsule_points(gap_rect), ring, ring)
		if ring_gap > 0.0 and gap_color.a > 0.0:
			_add_band(to_canvas_item, capsule_points(gap_rect), shape, gap_color, gap_color)
	if fill.a > 0.0:
		_add_fan(to_canvas_item, shape, fill)
	if highlight.a > 0.0 and rect.size.y >= 8.0:
		# A thin arc along the top, inside the edge: from a quarter of the way
		# in at each end.
		var inset: float = edge_width + 1.0
		var top: float = rect.position.y + inset + 0.5
		var radius: float = rect.size.y * 0.5
		var from: Vector2 = Vector2(rect.position.x + radius * 0.9, top)
		var to: Vector2 = Vector2(rect.end.x - radius * 0.9, top)
		if to.x > from.x:
			RenderingServer.canvas_item_add_line(to_canvas_item, from, to, highlight, 1.0, true)
	if edge.a > 0.0 and edge_width > 0.0:
		_add_band(to_canvas_item, shape, capsule_points(rect.grow(-edge_width)), edge, edge)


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
