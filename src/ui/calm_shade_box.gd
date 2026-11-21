@tool
extends StyleBox
## The calm backing (Dark Stage Phase 2, game look spec section 8): a soft
## dark shade with no border behind text on the stage. A solid core of
## `shade` in the rect shrunk by `feather`, and a band that fades from
## `shade` to transparent over the last `feather` px, with round corners
## whose fade is radial (the core's corners have radius `feather`, the
## outer edge's 2 x `feather`, about the same centres). Nothing is drawn
## outside the rect, so a ScrollContainer that clips it cuts nothing.
## `feather` 0 draws a flat rectangle (high contrast). Make it with
## UiStyle.calm_box(); this script holds no colours of its own (it does not
## preload UiStyle, so UiStyle can preload it).
##
##     var calm: StyleBox = UiStyle.calm_box(4.0, 4.0)
##     calm.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
##
## Its minimum size is its content margins; a caller that wants every text
## on the full shade gives margins at least `feather` (calm_box() does).

@export var shade: Color = Color(0, 0, 0, 0.86)
@export var feather: float = 4.0

## Points on each quarter circle of a corner.
const ARC_POINTS: int = 6


## The outline of `rect` with corners of `radius`, clockwise from the top
## left corner; always 4 x (ARC_POINTS + 1) points, so two outlines can be
## joined into a band.
static func rounded_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var centres: Array[Vector2] = [
		Vector2(rect.position.x + r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
	]
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in 4:
		var start: float = PI + PI * 0.5 * float(corner)
		for k: int in ARC_POINTS + 1:
			var angle: float = start + PI * 0.5 * float(k) / float(ARC_POINTS)
			points.append(centres[corner] + Vector2(cos(angle), sin(angle)) * r)
	return points


func _get_minimum_size() -> Vector2:
	return Vector2(get_content_margin(SIDE_LEFT) + get_content_margin(SIDE_RIGHT),
		get_content_margin(SIDE_TOP) + get_content_margin(SIDE_BOTTOM))


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 1.0 or rect.size.y < 1.0 or shade.a <= 0.0:
		return
	var soft: float = clampf(feather, 0.0, minf(rect.size.x, rect.size.y) * 0.25)
	if soft < 0.5:
		RenderingServer.canvas_item_add_rect(to_canvas_item, rect, shade)
		return
	var core: PackedVector2Array = rounded_points(rect.grow(-soft), soft)
	var outer: PackedVector2Array = rounded_points(rect, soft * 2.0)
	_add_fan(to_canvas_item, core, shade)
	var count: int = outer.size()
	var vertices: PackedVector2Array = PackedVector2Array(outer)
	vertices.append_array(core)
	var colors: PackedColorArray = PackedColorArray()
	for i: int in count:
		colors.append(Color(shade, 0.0))
	for i: int in count:
		colors.append(shade)
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in count:
		var j: int = (i + 1) % count
		indices.append_array([i, j, count + j, i, count + j, count + i])
	RenderingServer.canvas_item_add_triangle_array(to_canvas_item, indices, vertices, colors)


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
