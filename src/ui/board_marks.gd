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
##
## The caller picks the colour (a token, never a literal; no red) and decides
## whether a mark is drawn at all (LookLevel); nothing here reads a setting
## except the backing line's strength in high contrast, as the hint had it.
## Shapes carry the meaning, never colour alone. Nothing here moves by
## itself: tap_ring() draws the moment it is asked for.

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
