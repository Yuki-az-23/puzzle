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
## EDGE_GAP apart, both shortened a little so that a whole number of them
## goes round the outline, fitted_dash()): a disabled pill's shape cue.
## ONE MESH (audit 2026-12-22): all of it is one triangle list (mesh(),
## LineMesh), so one draw call. It was one per part, and three per soft
## line: a greyed-out button with its twenty dashes took more than 60, and
## the HUD's buttons half of a phone's frame. A box keeps the meshes of the
## last KEEP rects and looks, so drawing a button again computes nothing.
## SMOOTH EDGES (no MSAA in this project, so triangles alone are stepped):
## the edge, solid or dashed, is an antialiased polyline centred half an
## edge_width inside the shape, as wide as stroke_width(edge_width) so
## that with its soft sides it weighs what a hard band of edge_width did;
## an opaque fill (Pulse, high contrast) ends in an antialiased line of
## the fill colour, so its round ends are smooth too. The highlight is
## left out where it would be shorter than HIGHLIGHT_MIN (a round button,
## where a 4 px line read as a nick) and fades at its ends. The ring, its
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

const LineMesh := preload("res://src/ui/look/line_mesh.gd")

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

## Segments of each quarter circle of a corner: one fixed number, so every
## outline has the same point count whatever its radius (bands join).
const ARC_POINTS: int = 12
## The gap between two dashes of a dashed edge (before the fit).
const EDGE_GAP: float = 3.0
## The soft side the renderer adds to an antialiased polyline: this far
## out on each side, fading to nothing (so it adds FEATHER to the line's
## weight in all); a line thinner than 1 px gets FEATHER x its width.
const FEATHER: float = 1.25
## The shortest highlight line that is drawn (see highlight_line()).
const HIGHLIGHT_MIN: float = 10.0
## The share of the highlight line, at each end, over which it fades in.
const HIGHLIGHT_FADE: float = 0.25
## A fill at least this opaque gets a smooth rim of its own colour.
const OPAQUE_FILL: float = 0.99
## The most meshes a box keeps (buttons of a few sizes share one box; an
## animated colour makes a new mesh every frame).
const KEEP: int = 8

## The kept meshes by the hash of their rect and look (mesh()).
var _kept: Dictionary[int, LineMesh] = {}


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
	if rect.size.x >= 2.0 and rect.size.y >= 2.0:
		mesh(rect).draw_to(to_canvas_item)


## The whole pill in `rect` as one triangle list (ONE MESH in the header).
## Kept while the rect and the look are the same.
func mesh(rect: Rect2) -> LineMesh:
	var key: int = hash([rect, fill, highlight, edge, edge_width, edge_dash, lift, ring, ring_width, ring_gap, gap_color, halo, halo_width, max_radius])
	if _kept.has(key):
		return _kept[key]
	var made: LineMesh = LineMesh.new(FEATHER)
	var shape: PackedVector2Array = shape_points(rect)
	var has_ring: bool = ring.a > 0.0 and ring_width > 0.0
	var ring_reach: float = ring_gap + ring_width if has_ring else 0.0
	if halo.a > 0.0 and halo_width > 0.0:
		made.band(shape_points(rect, ring_reach + halo_width), shape_points(rect, ring_reach), Color(halo, 0.0), halo)
	if has_ring:
		made.band(shape_points(rect, ring_reach), shape_points(rect, ring_gap), ring, ring)
		if ring_gap > 0.0 and gap_color.a > 0.0:
			made.band(shape_points(rect, ring_gap), shape, gap_color, gap_color)
	if fill.a >= OPAQUE_FILL:
		# An opaque fill: the fan ends 1 px inside and a soft line of the
		# fill colour carries it to the outline (its fade is centred there).
		made.shape(shape_points(rect, -1.0), fill)
		_add_outline(made, shape_points(rect, -(0.5 + FEATHER * 0.5)), fill, 1.0)
	elif fill.a > 0.0:
		made.shape(shape, fill)
	if lift.a > 0.0:
		made.shape(shape, lift)
	if highlight.a > 0.0:
		_add_highlight(made, highlight_line(rect), highlight)
	if edge.a > 0.0 and edge_width > 0.0:
		var centre: PackedVector2Array = shape_points(rect, -edge_width * 0.5)
		if edge_dash > 0.0:
			for dash: PackedVector2Array in dash_runs(centre, edge_dash, EDGE_GAP):
				made.soft_line(without_repeats(dash), edge, stroke_width(edge_width))
		else:
			_add_outline(made, centre, edge, stroke_width(edge_width))
	if _kept.size() >= KEEP:
		_kept.clear()
	_kept[key] = made
	return made


## How many meshes are kept (tests).
func kept() -> int:
	return _kept.size()


## The highlight: a straight line just inside the top edge, from 0.9 of
## the corner radius in at each end, as four points (the two outer ones
## are drawn clear, so it fades in over HIGHLIGHT_FADE of its length at
## each end). Empty when the box is under 8 px high or the line would be
## shorter than HIGHLIGHT_MIN: on a round button it was a 4 px nick.
func highlight_line(rect: Rect2) -> PackedVector2Array:
	var line: PackedVector2Array = PackedVector2Array()
	if rect.size.y < 8.0:
		return line
	var top: float = rect.position.y + edge_width + 1.5
	var radius: float = corner_radius(rect)
	var from: float = rect.position.x + radius * 0.9
	var to: float = rect.end.x - radius * 0.9
	var length: float = to - from
	if length < HIGHLIGHT_MIN:
		return line
	line.append(Vector2(from, top))
	line.append(Vector2(from + length * HIGHLIGHT_FADE, top))
	line.append(Vector2(to - length * HIGHLIGHT_FADE, top))
	line.append(Vector2(to, top))
	return line


## The width to give an antialiased polyline so that, with its soft sides
## (FEATHER), the line weighs what a hard band `weight` px wide does: the
## solid core plus the two half-covered sides. 1 px gives about 0.44.
static func stroke_width(weight: float) -> float:
	if weight <= 0.0:
		return 0.0
	if weight >= 1.0 + FEATHER:
		return weight - FEATHER
	return weight / (1.0 + FEATHER)


## The dash and the gap (x, y) that go round an outline `perimeter` long a
## whole number of times: `on` and `off` shortened together, never
## lengthened (a dash stays at most `on`), so no dash is cut where the
## outline closes.
static func fitted_dash(perimeter: float, on: float, off: float) -> Vector2:
	var period: float = on + maxf(0.0, off)
	if perimeter <= 0.0 or on <= 0.0:
		return Vector2(on, maxf(0.0, off))
	var count: float = maxf(1.0, ceilf(perimeter / period - 0.0001))
	var fit: float = perimeter / (count * period)
	return Vector2(on * fit, maxf(0.0, off) * fit)


## The dashes along the closed outline `points`: `on` long and `off` apart
## before the fit (fitted_dash()), the first one starting at the first
## point, all of one length, the last one ending one gap before the first.
## Returns them (one PackedVector2Array per dash) for tests.
static func dash_runs(points: PackedVector2Array, on: float, off: float) -> Array[PackedVector2Array]:
	var runs: Array[PackedVector2Array] = []
	var count: int = points.size()
	if count < 2 or on <= 0.0:
		return runs
	# Distance along the outline of each point; the last entry is the
	# whole perimeter (back at the first point).
	var along: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in count:
		along.append(along[i] + points[i].distance_to(points[(i + 1) % count]))
	var perimeter: float = along[count]
	if perimeter <= 0.0:
		return runs
	var fitted: Vector2 = fitted_dash(perimeter, on, off)
	var period: float = fitted.x + fitted.y
	var dashes: int = maxi(1, roundi(perimeter / period))
	var segment: int = 0
	for dash: int in dashes:
		var from: float = float(dash) * period
		var to: float = minf(perimeter, from + fitted.x)
		while segment < count - 1 and along[segment + 1] <= from:
			segment += 1
		var run: PackedVector2Array = PackedVector2Array([_point_along(points, along, segment, from)])
		while segment < count - 1 and along[segment + 1] < to:
			segment += 1
			if along[segment] > from:
				run.append(points[segment])
		run.append(_point_along(points, along, segment, to))
		runs.append(run)
	return runs


## The point `at` along the outline, on segment `segment` (from point
## `segment` to the next one).
static func _point_along(points: PackedVector2Array, along: PackedFloat32Array, segment: int, at: float) -> Vector2:
	var a: Vector2 = points[segment]
	var b: Vector2 = points[(segment + 1) % points.size()]
	var length: float = along[segment + 1] - along[segment]
	if length <= 0.0:
		return a
	return a.lerp(b, clampf((at - along[segment]) / length, 0.0, 1.0))


## The closed outline `points` as one antialiased line `width` wide. The
## line starts and ends at the first point, where the top's straight part
## meets a corner (on a circle: the top), so both ends have one direction
## and the joint does not show.
static func _add_outline(to: LineMesh, points: PackedVector2Array, color: Color, width: float) -> void:
	if points.size() < 3 or width <= 0.0:
		return
	var closed: PackedVector2Array = PackedVector2Array(points)
	closed.append(points[0])
	closed = without_repeats(closed)
	if closed.size() >= 3:
		to.soft_line(closed, color, width)


## The highlight line (highlight_line(): four points on one level), 1 px
## high with soft sides, clear at its two outer points.
static func _add_highlight(to: LineMesh, line: PackedVector2Array, color: Color) -> void:
	if line.size() != 4:
		return
	var rows: Array[float] = [-(0.5 + FEATHER), -0.5, 0.5, 0.5 + FEATHER]
	var row_alpha: Array[float] = [0.0, 1.0, 1.0, 0.0]
	var end_alpha: Array[float] = [0.0, 1.0, 1.0, 0.0]
	for i: int in 3:
		for row: int in 3:
			var corners: Array[Vector2i] = [Vector2i(i, row), Vector2i(i + 1, row), Vector2i(i + 1, row + 1), Vector2i(i, row), Vector2i(i + 1, row + 1), Vector2i(i, row + 1)]
			for corner: Vector2i in corners:
				to.points.append(line[corner.x] + Vector2(0.0, rows[corner.y]))
				to.colors.append(Color(color, color.a * end_alpha[corner.x] * row_alpha[corner.y]))


## `points` without a point that repeats the one before it (a capsule has
## no straight part between two of its corners, so their arcs share a
## point; a line of no length has no direction to draw).
static func without_repeats(points: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		if out.is_empty() or not out[out.size() - 1].is_equal_approx(point):
			out.append(point)
	return out
