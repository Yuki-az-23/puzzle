extends RefCounted
## Marks drawn over the board's cells, shared by everything that points at a
## cell: the hint (src/ui/hint_overlay.gd), the follow-me demo's marks and
## whatever comes next. Static helpers only, no state; each draws on the
## canvas it is given, in that canvas's own coordinates.
##
##     const BoardMarks := preload("res://src/ui/board_marks.gd")
##     BoardMarks.dashed_rect(self, rect.grow(-3.0), color, width, cell_size)
##     BoardMarks.dashed_arrow(self, from, to, color, width, cell_size)
##     BoardMarks.turn_glyph(self, rect, color, width)
##     BoardMarks.facing_tick(self, rect, Vector2i.RIGHT, color, width)
##     BoardMarks.tap_ring(self, center, cell_size, t)      # t 0..1
##     BoardMarks.hold_ring(self, center, cell_size, t, alpha)  # t 0..1
##     BoardMarks.ring_points(cell_rect, width)             # the cursor's ring
##     BoardMarks.solid_frame(self, cell_rect, width, color, glow, inner)
##     BoardMarks.collect_ring(self, cell_rect, width, color, avoid)
##
## dashed_rect(), dashed_arrow() and turn_glyph() are the hint's own marks,
## moved here unchanged: HintOverlay's private methods of those names call
## them, so a change here changes the hint's picture too. Do not change one
## without looking at a hint shot before and after.
##
##   dashed_rect   a dashed outline on a dark backing line ("this cell")
##   dashed_arrow  a dashed arrow between two cell centres, stopping short of
##                 both ("move it from there to here")
##   turn_glyph    a curved arrow round the cell ("turn it")
##   facing_tick   a short arrowhead on the cell's own edge ("it faces this
##                 way"). Unlike the hint's bold arrow it never leaves its
##                 cell, so it cannot lie over a neighbouring Emitter's or
##                 Observer's count. facing_tick_points() is its geometry
##                 (pure): the tip first, then the two base corners; with
##                 `backing` the larger dark triangle drawn under it. Every
##                 point is inside `rect`. Nothing for a zero direction or an
##                 empty rect.
##   tap_ring      the tutorial stage's tap ring (tutorial_stage.gd
##                 _draw_top()): a dot that fades and a ring that grows from
##                 0.16 to 0.5 of a cell while it fades, in the focus colour.
##                 `t` is the tap's age as a share of its life, held to 0..1.
##                 tap_ring_radius() and tap_ring_alpha() are its numbers
##                 (pure). It is a pointer mark, the picture of a tap, like
##                 the cursor ring: whole at the tap and gone with its
##                 beat, so it is the stated exception to the Dark Stage's
##                 light rule (UiStyle.LIGHT_EASE_MIN; spec 15.30 as amended
##                 2026-12-11). Its caller shows it only while an animation
##                 plays, never under reduced motion.
##   hold_ring     the board's own hold-to-remove ring (GameBoard
##                 _draw_hold_ring(): a track in line.control and a fill in
##                 text.primary that grows clockwise from the top), drawn at
##                 `alpha`; hold_ring_width() and hold_ring_radius() are its
##                 numbers (pure), the board's for a cell at font scale 1.
##                 The board still shows its hold-to-remove ring on every
##                 hold, drawn by GameBoard._draw_hold_ring() itself (its
##                 own draw_arc calls, the same numbers). This static copy
##                 of that picture was drawn by the follow-me demo round a
##                 removal until THE TAP CYCLE (2026-12-17), when the demo
##                 began to show a removal as taps (tap_ring); since then no
##                 script calls BoardMarks.hold_ring(), and it is kept, with
##                 hold_ring_width() and hold_ring_radius(), as the board
##                 ring's shared numbers and picture. A pointer mark like
##                 the tap ring, so the same stated exception: it is whole
##                 at the press, and a caller fades it out with what it is
##                 drawn round.
##   collect_ring  the path preview's "collected here" ring on an Observer
##                 (GameBoard._draw_paths()): a circle inside the cell's
##                 glass square (collect_ring_radius(), its outer edge on the
##                 glass edge or inside it) that leaves a gap where it would
##                 cross a box of `avoid` (the cell's "O2" tag, grown by the
##                 stroke): collect_ring_span() is the drawn arc, from and to
##                 in radians (pure; the whole circle when nothing is in the
##                 way). Before 2026-12-12 it was a circle of 0.46 of a cell
##                 that spilled past the glass and ran over the tag.
##   ring_points   the rounded ring just inside a cell's glass square
##                 (GridCell.glass_rect(), GridCell.GLASS_RADIUS), its outer
##                 edge on the glass edge, closed (the first point again at
##                 the end), `inset` px further in. The board's keyboard
##                 cursor ring is ring_points(cell_rect, cursor width), so a
##                 mark drawn on the same points with the same width lies
##                 exactly on it. Pure.
##   solid_frame   a SOLID rounded frame on ring_points(): a dark backing
##                 line, a glow band under it at `glow` alpha (0: none), the
##                 line itself, and with `inner` a second, thinner line
##                 inside it with a dark gap between (the high-contrast form,
##                 where there is no glow to tell it from the cursor ring).
##                 The follow-me demo's "now" frame (FollowMarks
##                 draw_frame()). solid_frame_lines() is its plan (pure).
##
## The caller picks the colour (a token, never a literal; no red) and decides
## whether a mark is drawn at all (LookLevel); nothing here reads a setting
## except the backing line's strength in high contrast, as the hint had it.
## Shapes carry the meaning, never colour alone. Nothing here moves by
## itself: tap_ring() draws the moment it is asked for.

const GridCell := preload("res://src/grid/grid_cell.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The tap ring's radius at its start and its end, as shares of a cell.
const TAP_RING_START: float = 0.16
const TAP_RING_END: float = 0.5
## The tap ring's centre dot, as a share of a cell.
const TAP_DOT: float = 0.12

## The facing tick, as shares of the cell's shorter side: how long it is and
## half its width at the base.
const TICK_LENGTH: float = 0.16
const TICK_HALF_WIDTH: float = 0.15
## The room kept between the tick's backing and the cell's edge, in pixels.
const TICK_EDGE: float = 1.0

## The solid frame: the glow band's width as a multiple of the line's, the
## inner line's width and the dark gap before it, as shares of the line's
## width (the inner line never thinner than 1.5 px).
const FRAME_GLOW_WIDTH: float = 3.0
const FRAME_INNER_SHARE: float = 0.5
const FRAME_GAP_SHARE: float = 0.75


static func dashed_rect(canvas: CanvasItem, rect: Rect2, color: Color, width: float, cell_size: float) -> void:
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85 if ThemePalette.high_contrast() else 0.6)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var dash: float = maxf(5.0, cell_size * 0.12)
	for i: int in 4:
		canvas.draw_line(corners[i], corners[(i + 1) % 4], backing, width + 2.5)
		canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], color, width, dash)


static func dashed_arrow(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float, cell_size: float) -> void:
	var direction: Vector2 = to - from
	if direction.length() < 2.0:
		return
	var forward: Vector2 = direction.normalized()
	var tip: Vector2 = to - forward * cell_size * 0.34
	var start: Vector2 = from + forward * cell_size * 0.34
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.7)
	canvas.draw_line(start, tip, backing, width + 3.0)
	canvas.draw_dashed_line(start, tip, color, width + 0.5, maxf(5.0, cell_size * 0.12))
	ThemePalette.draw_arrow_head(canvas, tip + forward * 2.0, forward, cell_size * 0.2 + 3.0, cell_size * 0.22 + 5.0, backing)
	ThemePalette.draw_arrow_head(canvas, tip, forward, cell_size * 0.18, cell_size * 0.2, color)


## A curved "turn it" arrow around the cell.
static func turn_glyph(canvas: CanvasItem, rect: Rect2, color: Color, width: float) -> void:
	var center: Vector2 = rect.get_center()
	var radius: float = minf(rect.size.x, rect.size.y) * 0.44
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.8)
	canvas.draw_arc(center, radius, -PI * 0.85, PI * 0.35, 28, backing, width + 3.0)
	canvas.draw_arc(center, radius, -PI * 0.85, PI * 0.35, 28, color, width + 0.5)
	var end_angle: float = PI * 0.35
	var tip: Vector2 = center + Vector2(cos(end_angle), sin(end_angle)) * radius
	var tangent: Vector2 = Vector2(-sin(end_angle), cos(end_angle))
	ThemePalette.draw_arrow_head(canvas, tip + tangent * radius * 0.18, tangent, radius * 0.32, radius * 0.36, color)


## The facing tick's triangle in `rect`: the tip, then the two base corners.
## `backing`: the larger triangle drawn under it; `width` (the caller's line
## width) sets how far the backing stands out. Every point is inside `rect`.
static func facing_tick_points(rect: Rect2, dir: Vector2i, width: float, backing: bool) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var extent: float = minf(rect.size.x, rect.size.y)
	if dir == Vector2i.ZERO or extent <= 0.0:
		return points
	var facing: Vector2 = Vector2(dir).normalized()
	var side: Vector2 = Vector2(-facing.y, facing.x)
	var center: Vector2 = rect.get_center()
	# How far the backing stands out round the tick: the line width, but
	# never so much that a small cell's tick is pushed off its edge.
	var margin: float = clampf(width, 1.0, maxf(1.0, extent * 0.05))
	var edge: float = minf(TICK_EDGE, extent * 0.04)
	var tip: float = extent * 0.5 - edge - margin * 1.5
	var base: float = tip - extent * TICK_LENGTH
	var half: float = extent * TICK_HALF_WIDTH
	if backing:
		tip += margin * 1.5
		base -= margin
		half += margin * 1.5
	points.append(center + facing * tip)
	points.append(center + facing * base + side * half)
	points.append(center + facing * base - side * half)
	return points


## A short arrowhead on the cell's own edge, pointing in `dir`, on a dark
## backing. It stays inside `rect`.
static func facing_tick(canvas: CanvasItem, rect: Rect2, dir: Vector2i, color: Color, width: float) -> void:
	var ink: PackedVector2Array = facing_tick_points(rect, dir, width, false)
	if ink.size() != 3:
		return
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85)
	canvas.draw_colored_polygon(facing_tick_points(rect, dir, width, true), backing)
	canvas.draw_colored_polygon(ink, color)


## The tap ring's radius for a cell of `cell` pixels at age `t` (0..1).
static func tap_ring_radius(cell: float, t: float) -> float:
	return cell * lerpf(TAP_RING_START, TAP_RING_END, clampf(t, 0.0, 1.0))


## The tap ring's alpha at age `t` (0..1): full at the tap, gone at the end.
static func tap_ring_alpha(t: float) -> float:
	var held: float = clampf(t, 0.0, 1.0)
	return 1.0 - held * held


## The tutorial stage's tap ring at `center`: a dot that fades and a ring
## that grows while it fades. `t` is the tap's age, 0..1.
static func tap_ring(canvas: CanvasItem, center: Vector2, cell: float, t: float) -> void:
	var held: float = clampf(t, 0.0, 1.0)
	var ring: Color = ThemePalette.focus()
	var radius: float = tap_ring_radius(cell, held)
	canvas.draw_circle(center, cell * TAP_DOT, Color(ring.r, ring.g, ring.b, 0.9 * (1.0 - held)))
	canvas.draw_arc(center, radius, 0.0, TAU, 32, Color(UiStyle.color(&"bg.base"), 0.7 * (1.0 - held)), 6.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 32, Color(ring.r, ring.g, ring.b, tap_ring_alpha(held)), 3.0, true)


## The hold ring's stroke for a cell of `cell` pixels: 3 px (font scaled),
## at most a tenth of a cell (GameBoard._hold_ring_width()).
static func hold_ring_width(cell: float) -> float:
	return minf(float(UiStyle.px(3)), maxf(1.0, cell * 0.1))


## The hold ring's radius for a cell of `cell` pixels: 0.46 of the cell, the
## stroke kept inside it (GameBoard.hold_ring_rect()).
static func hold_ring_radius(cell: float) -> float:
	return minf(cell * 0.46, cell * 0.5 - hold_ring_width(cell) * 0.5)


## The board's hold ring at `center`, filled to `t` (0..1) clockwise from
## the top, at `alpha` (0..1).
static func hold_ring(canvas: CanvasItem, center: Vector2, cell: float, t: float, alpha: float = 1.0) -> void:
	var strength: float = clampf(alpha, 0.0, 1.0)
	if strength <= 0.0 or cell <= 0.0:
		return
	var width: float = hold_ring_width(cell)
	var radius: float = hold_ring_radius(cell)
	canvas.draw_arc(center, radius, 0.0, TAU, 48, Color(UiStyle.color(&"line.control"), strength), width, true)
	var progress: float = clampf(t, 0.0, 1.0)
	if progress > 0.0:
		var start: float = -PI * 0.5
		var points: int = maxi(4, int(48.0 * progress))
		canvas.draw_arc(center, radius, start, start + TAU * progress, points, Color(UiStyle.color(&"text.primary"), strength), width, true)


## The closed rounded ring just inside the glass square of the cell in
## `cell_rect`: the line of `width` px whose outer edge lies on the glass
## edge, moved `inset` px further in (the keyboard cursor's ring with inset
## 0). Pure.
static func ring_points(cell_rect: Rect2, width: float, inset: float = 0.0) -> PackedVector2Array:
	var extent: float = minf(cell_rect.size.x, cell_rect.size.y)
	var glass: Rect2 = GridCell.glass_rect(cell_rect.size)
	glass.position += cell_rect.position
	var pull: float = maxf(0.0, inset) + width * 0.5
	var ring: Rect2 = glass.grow(-pull)
	if ring.size.x <= 0.0 or ring.size.y <= 0.0:
		return PackedVector2Array()
	var radius: float = maxf(0.0, extent * GridCell.GLASS_RADIUS - pull)
	var points: PackedVector2Array = GridCell.rounded_points(ring, radius)
	if not points.is_empty():
		points.append(points[0])
	return points


## The lines of solid_frame() in drawing order (pure): each {part: &"backing"
## / &"glow" / &"line" / &"gap" / &"inner", width: float, inset: float (px in
## from the glass edge, ring_points()), alpha: float (a share of the
## caller's colour alpha; the backing and the gap are bg.base)}.
static func solid_frame_lines(width: float, glow: float, inner: bool) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var w: float = maxf(1.0, width)
	lines.append({"part": &"backing", "width": w * 2.0, "inset": -w * 0.5, "alpha": 0.7})
	if glow > 0.0:
		lines.append({"part": &"glow", "width": w * FRAME_GLOW_WIDTH, "inset": -w, "alpha": clampf(glow, 0.0, 1.0)})
	lines.append({"part": &"line", "width": w, "inset": 0.0, "alpha": 1.0})
	if inner:
		var gap: float = maxf(1.0, w * FRAME_GAP_SHARE)
		var inner_w: float = maxf(1.5, w * FRAME_INNER_SHARE)
		lines.append({"part": &"gap", "width": gap, "inset": w, "alpha": 1.0})
		lines.append({"part": &"inner", "width": inner_w, "inset": w + gap, "alpha": 1.0})
	return lines


## A solid rounded frame inside the glass square of `cell_rect`
## (solid_frame_lines()): `color` for the line (its alpha is the frame's
## strength), `glow` the glow band's alpha share (0: none), `inner` the
## high-contrast second line.
static func solid_frame(canvas: CanvasItem, cell_rect: Rect2, width: float, color: Color, glow: float = 0.0, inner: bool = false) -> void:
	if color.a <= 0.0:
		return
	var dark: Color = UiStyle.color(&"bg.base")
	for line: Dictionary in solid_frame_lines(width, glow, inner):
		var part: StringName = line["part"]
		var w: float = line["width"]
		var points: PackedVector2Array = ring_points(cell_rect, w, float(line["inset"]))
		if points.size() < 3:
			continue
		var share: float = float(line["alpha"])
		var ink: Color = Color(dark, share * color.a) if part == &"backing" or part == &"gap" else Color(color, share * color.a)
		canvas.draw_polyline(points, ink, w, part != &"backing")


## collect_ring's radius in a cell of `cell` px for a stroke `width` px: its
## outer edge on the glass square's inscribed circle (GridCell.GLASS_INSET),
## never under a tenth of the cell. Pure.
static func collect_ring_radius(cell: float, width: float) -> float:
	return maxf(cell * 0.1, cell * (0.5 - GridCell.GLASS_INSET) - width * 0.5)


## The arc collect_ring draws round `center` at `radius` (stroke `width`),
## as Vector2(from, to) in radians, to > from: the whole circle, less the
## angles where the stroke would touch a box of `avoid` (in the same
## coordinates; empty boxes are skipped). A box the stroke does not reach
## leaves no gap. With more than one box in the way the gaps' hull is left
## out (the cell's labels sit in one corner). Pure.
static func collect_ring_span(center: Vector2, radius: float, width: float, avoid: Array[Rect2]) -> Vector2:
	var half: float = width * 0.5
	var gap_from: float = INF
	var gap_to: float = -INF
	var anchor: float = 0.0
	var anchored: bool = false
	for box: Rect2 in avoid:
		if not box.has_area():
			continue
		var grown: Rect2 = box.grow(half + 1.0)
		var nearest: Vector2 = Vector2(clampf(center.x, grown.position.x, grown.end.x), clampf(center.y, grown.position.y, grown.end.y))
		var far: float = 0.0
		var corners: Array[Vector2] = [grown.position, Vector2(grown.end.x, grown.position.y), grown.end, Vector2(grown.position.x, grown.end.y)]
		for corner: Vector2 in corners:
			far = maxf(far, center.distance_to(corner))
		if center.distance_to(nearest) > radius or far < radius:
			continue
		if grown.has_point(center):
			return Vector2.ZERO
		if not anchored:
			anchor = (grown.get_center() - center).angle()
			anchored = true
		for corner: Vector2 in corners:
			var offset: float = wrapf((corner - center).angle() - anchor, -PI, PI)
			gap_from = minf(gap_from, offset)
			gap_to = maxf(gap_to, offset)
	if not anchored:
		return Vector2(0.0, TAU)
	return Vector2(anchor + gap_to, anchor + gap_from + TAU)


## Draws the collect ring of the cell `cell_rect` (see collect_ring_span()).
static func collect_ring(canvas: CanvasItem, cell_rect: Rect2, width: float, color: Color, avoid: Array[Rect2] = []) -> void:
	var cell: float = minf(cell_rect.size.x, cell_rect.size.y)
	var center: Vector2 = cell_rect.get_center()
	var radius: float = collect_ring_radius(cell, width)
	var span: Vector2 = collect_ring_span(center, radius, width, avoid)
	if span.y - span.x <= 0.0:
		return
	var points: int = maxi(8, int(32.0 * (span.y - span.x) / TAU))
	canvas.draw_arc(center, radius, span.x, span.y, points, color, width, true)
