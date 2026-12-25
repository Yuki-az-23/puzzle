@tool
extends StyleBox
## ChamferStyleBox: the panel, button, chip and focus-ring shape of the Synth
## Console look (visual style spec, section 3.3; spec 15.15): a rectangle
## whose corners are cut at 45 degrees, filled and outlined.
##
##     const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
##     var box: ChamferStyleBox = ChamferStyleBox.new()
##     box.bg_color = Color("#0c0e16")
##     box.border_color = Color("#6e76a3")
##     box.border_width = 2
##     box.cut = 8                              # 45-degree cut, in pixels
##     box.corners = ChamferStyleBox.CORNERS_ALL
##     box.set_content_margin_all(12.0)
##     control.add_theme_stylebox_override(&"panel", box)
##
## Godot's StyleBoxFlat only rounds corners (corner_detail = 1 fakes a cut and
## looks rough at small sizes), so this draws the polygon itself, with one
## RenderingServer triangle array for the fill and one for each band (the
## outline, the optional glow), so outlines have clean mitred corners.
## Nothing is animated here; there is no shader.
##
## Properties, named like StyleBoxFlat's where they mean the same, so code
## written for StyleBoxFlat (bg_color, border_color, draw_center,
## set_border_width_all, set_expand_margin_all) keeps working:
##   bg_color, draw_center   the fill (transparent or draw_center = false: none)
##   border_color, border_width   the outline, drawn INSIDE the rect
##   sized_border            the outline's width that counts for the minimum
##                           size (-1: border_width). A box that shows the
##                           focus by a heavier outline gives the width of the
##                           plain one, so its control never changes size
##   cut                     length of each 45-degree cut along an edge, px
##   corners                 which corners are cut (CORNER_* bit mask)
##   expand_margin           grows the drawn rect on every side (focus rings
##                           drawn outside a control); not part of the
##                           minimum size
##   glow_color, glow_width  an optional soft halo OUTSIDE the shape: one
##                           band fading to transparent (no bloom, no shader).
##                           Callers keep it still under reduced motion.
##   bottom_edge             extra px of border colour under the shape: the
##                           raised-key edge of keycaps
##   gap_color, gap_width    a second band just INSIDE the outline: the dark
##                           gap between a focus ring and a filled control
##
## The minimum size is the content margins, and never less than what the cut
## corners and the outline need (get_minimum_size()). The cut shrinks on a
## rect too small for it, so a tiny box never turns inside out.
## test_mask() follows the cut corners, so a click on a cut-off corner misses.

const CORNER_TOP_LEFT: int = 1
const CORNER_TOP_RIGHT: int = 2
const CORNER_BOTTOM_RIGHT: int = 4
const CORNER_BOTTOM_LEFT: int = 8
const CORNERS_ALL: int = 15
## Top-left and bottom-right: the diagonal "module" cut of panels.
const CORNERS_DIAGONAL: int = 5

@export var bg_color: Color = Color(0.05, 0.055, 0.086, 1.0):
	set(value):
		bg_color = value
		emit_changed()
@export var draw_center: bool = true:
	set(value):
		draw_center = value
		emit_changed()
@export var border_color: Color = Color(0.43, 0.46, 0.64, 1.0):
	set(value):
		border_color = value
		emit_changed()
@export var border_width: int = 1:
	set(value):
		border_width = maxi(0, value)
		emit_changed()
@export var sized_border: int = -1:
	set(value):
		sized_border = value
		emit_changed()
@export var cut: float = 8.0:
	set(value):
		cut = maxf(0.0, value)
		emit_changed()
@export_flags("Top left", "Top right", "Bottom right", "Bottom left") var corners: int = CORNERS_ALL:
	set(value):
		corners = value & CORNERS_ALL
		emit_changed()
@export var expand_margin: float = 0.0:
	set(value):
		expand_margin = value
		emit_changed()
@export var glow_color: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		glow_color = value
		emit_changed()
@export var glow_width: float = 0.0:
	set(value):
		glow_width = maxf(0.0, value)
		emit_changed()
@export var bottom_edge: int = 0:
	set(value):
		bottom_edge = maxi(0, value)
		emit_changed()
@export var gap_color: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		gap_color = value
		emit_changed()
@export var gap_width: int = 0:
	set(value):
		gap_width = maxi(0, value)
		emit_changed()


## StyleBoxFlat-compatible setter: the same width on every side.
func set_border_width_all(width: int) -> void:
	border_width = width


## StyleBoxFlat-compatible setter: the same expand margin on every side.
func set_expand_margin_all(size: float) -> void:
	expand_margin = size


## StyleBoxFlat-compatible: a "radius" sets the cut length.
func set_corner_radius_all(radius: int) -> void:
	cut = float(radius)


## The polygon (clockwise from the top-left) of a chamfered `rect` with cuts
## of `cut_px` on the `mask` corners. The cut is limited to a third of the
## shorter side. A cut corner always gives two points, so two shapes with the
## same mask have the same number of points.
static func outline_points(rect: Rect2, cut_px: float, mask: int = CORNERS_ALL) -> PackedVector2Array:
	return _points(rect, clamped_cut(rect, cut_px), mask)


## `cut_px` limited to a third of the shorter side of `rect` (never negative).
static func clamped_cut(rect: Rect2, cut_px: float) -> float:
	return maxf(0.0, minf(cut_px, minf(rect.size.x, rect.size.y) / 3.0))


static func _points(rect: Rect2, c: float, mask: int) -> PackedVector2Array:
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	var points: PackedVector2Array = PackedVector2Array()
	if mask & CORNER_TOP_LEFT:
		points.append(Vector2(p.x, p.y + c))
		points.append(Vector2(p.x + c, p.y))
	else:
		points.append(p)
	if mask & CORNER_TOP_RIGHT:
		points.append(Vector2(e.x - c, p.y))
		points.append(Vector2(e.x, p.y + c))
	else:
		points.append(Vector2(e.x, p.y))
	if mask & CORNER_BOTTOM_RIGHT:
		points.append(Vector2(e.x, e.y - c))
		points.append(Vector2(e.x - c, e.y))
	else:
		points.append(e)
	if mask & CORNER_BOTTOM_LEFT:
		points.append(Vector2(p.x + c, e.y))
		points.append(Vector2(p.x, e.y - c))
	else:
		points.append(Vector2(p.x, e.y))
	return points


## The cut of the same shape inset by `inset` px, so the inset outline stays
## parallel to the 45-degree edge: c - inset x (2 - sqrt 2).
static func inset_cut(c: float, inset: float) -> float:
	return maxf(0.0, c - inset * (2.0 - sqrt(2.0)))


func _get_draw_rect(rect: Rect2) -> Rect2:
	var grow: float = expand_margin + glow_width
	return Rect2(rect.position - Vector2(grow, grow), rect.size + Vector2(grow * 2.0, grow * 2.0 + float(bottom_edge)))


func _get_minimum_size() -> Vector2:
	var margins: Vector2 = Vector2(
		get_content_margin(SIDE_LEFT) + get_content_margin(SIDE_RIGHT),
		get_content_margin(SIDE_TOP) + get_content_margin(SIDE_BOTTOM))
	var shape: float = 2.0 * float(border_width if sized_border < 0 else sized_border)
	if corners != 0:
		shape += cut
	return Vector2(maxf(margins.x, shape), maxf(margins.y, shape + float(bottom_edge)))


func _test_mask(point: Vector2, rect: Rect2) -> bool:
	return Geometry2D.is_point_in_polygon(point, outline_points(rect, cut, corners))


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var area: Rect2 = rect.grow(expand_margin)
	if area.size.x < 2.0 or area.size.y < 2.0:
		return
	var c: float = clamped_cut(area, cut)
	var shape: PackedVector2Array = _points(area, c, corners)
	if glow_width > 0.0 and glow_color.a > 0.0:
		var halo_rect: Rect2 = area.grow(glow_width)
		var halo_outer: PackedVector2Array = _points(halo_rect, c + glow_width * (2.0 - sqrt(2.0)), corners)
		_add_ring(to_canvas_item, halo_outer, shape, Color(glow_color, 0.0), glow_color)
	if bottom_edge > 0 and border_color.a > 0.0:
		var under: PackedVector2Array = _points(Rect2(area.position + Vector2(0.0, float(bottom_edge)), area.size), c, corners)
		_add_fan(to_canvas_item, under, border_color)
	if draw_center and bg_color.a > 0.0:
		_add_fan(to_canvas_item, shape, bg_color)
	if border_width > 0 and border_color.a > 0.0:
		var width: float = minf(float(border_width), minf(area.size.x, area.size.y) * 0.5)
		var inner: PackedVector2Array = _points(area.grow(-width), inset_cut(c, width), corners)
		_add_ring(to_canvas_item, shape, inner, border_color, border_color)
		if gap_width > 0 and gap_color.a > 0.0:
			var gap_area: Rect2 = area.grow(-width - float(gap_width))
			if gap_area.size.x > 0.0 and gap_area.size.y > 0.0:
				var gap_inner: PackedVector2Array = _points(gap_area, inset_cut(c, width + float(gap_width)), corners)
				_add_ring(to_canvas_item, inner, gap_inner, gap_color, gap_color)


## Fills a convex polygon as a triangle fan. No triangulation, so a
## degenerate polygon draws nothing instead of logging an error.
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


## Fills the band between `outer` and `inner` (same point count): the
## outline, or the glow when the two colours differ (outer edge colour
## `outer_color`, inner edge `inner_color`).
static func _add_ring(canvas: RID, outer: PackedVector2Array, inner: PackedVector2Array, outer_color: Color, inner_color: Color) -> void:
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
