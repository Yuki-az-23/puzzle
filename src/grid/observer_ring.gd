extends RefCounted
## ObserverRing: where an Observer's ring runs in a cell of any size, and
## the room it leaves for the number inside it (phone audit 2026-12-22, F1,
## F2, F6). Pure: static functions, no scene tree; it reads only the font.
##
##     const ObserverRing := preload("res://src/grid/observer_ring.gd")
##     var ring: Dictionary = ObserverRing.shape(cell_px)
##     ObserverRing.clears(ring, box)                 # a text's box, round the cell's centre
##     ObserverRing.path(ring, inset, from, to)       # points for a line on the ring
##     ObserverRing.line_at(ring, off)                # where the ring's line is, `off` px beside a lane
##
## ONE RING ON ONE BOARD. The shape depends on the cell's size alone, never
## on the number, so every Observer of a board has the same ring:
##   from ROOMY_EXTENT px up   the two circles of the Dark Stage look: the
##                 track (its outer edge on the glass square's edge,
##                 ROOMY_HALF) and the inner ring at INNER_RING; the content
##                 lies inside the inner ring (`roomy`)
##   below it      ONE ring, a circle that moves out to the cell's own edge
##                 as the cell gets smaller (EDGE_EXTENT px and under: its
##                 outer edge EDGE_PX inside the cell), so a two-digit count
##                 stays inside it on one line down to about 45 px and in
##                 two rows below that
##   where even a circle on the cell's edge would touch the two rows (under
##                 about 33 px), its four sides flatten: a rounded square
##                 whose corners are as round as the digits allow
##   under SMALLEST_EXTENT px two rows of digits at the text floor are higher
##                 than the cell (a late board on a small phone held
##                 sideways: 15 to 21 px), so the ring stops getting smaller
##                 and stands over the cell's edge (over_cell(): under 3 px at
##                 15 px), as the counts on the streams do
## The line's full width (`stroke`: the delivered arc, the green "done"
## ring) is 7 % of the cell and at least 3 px, less only under
## STROKE_FULL_EXTENT px, where 3 px would lie on the digits; the quiet
## ring's own line is `thin`.
##
## THE FED LIGHT (closing_path()): the light of a particle that arrives
## closes on the ring from outside and stays off it and off the number.
##
## ANGLES are the arc's: radians, clockwise, -PI / 2 at the top. On a
## rounded square they run along the outline by length (a quarter turn is a
## quarter of the way round), so a share of the ring is a share of its
## length on every shape.

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## From this many px up: the two circles of the Dark Stage look.
const ROOMY_EXTENT: float = 65.0
## At this many px and under, the ring's outer edge is on the cell's edge.
const EDGE_EXTENT: float = 45.0
## How far inside the cell's edge that is, in px.
const EDGE_PX: float = 0.25
## A roomy cell's ring: its outer edge (the glass square's edge) and its
## inner ring's radius, as shares of the cell.
const ROOMY_HALF: float = 0.43
const INNER_RING: float = 0.335
## The full line's width as a share of the cell, its least width, the size
## under which it gets thinner and its width on the smallest cell.
const STROKE: float = 0.07
const STROKE_LEAST: float = 3.0
const STROKE_FULL_EXTENT: float = 36.0
const SMALLEST_EXTENT: float = 22.0
const STROKE_SMALLEST: float = 1.0
## The quiet ring's line: a share of the cell between two widths.
const THIN: float = 0.03
const THIN_LEAST: float = 0.8
const THIN_MOST: float = 1.6
## The dark gap kept between the full line and anything inside the ring, in
## px (a little less on the very smallest cells).
const GAP_PX: float = 1.0
## THE FED LIGHT: how far outside the ring it starts, as a share of the cell,
## and how wide its line is at most, in px.
const CLOSE_FROM: float = 0.16
const CLOSE_WIDTH: float = 2.0
const GAP_SMALLEST_PX: float = 0.7
## Under SMALLEST_EXTENT that gap gets narrower down to this one at
## LEAST_EXTENT px (the smallest cell of any level on any phone), so the ring
## stands less far over its cell.
const GAP_LEAST_PX: float = 0.4
const LEAST_EXTENT: float = 15.0
## Two rows of digits (delivered over need): half the space between the
## rows, with the fraction's line in it, and without one on a cell smaller
## than LINE_EXTENT px.
const LINE_EXTENT: float = 26.0
const ROW_HALF_GAP: float = 1.5
const ROW_HALF_GAP_NO_LINE: float = 0.5
const ROW_HALF_GAP_SMALLEST: float = 0.3
## Half the height of a digit in em (GridCell.GLYPH_HALF_EM).
const GLYPH_HALF_EM: float = 0.36
## Points round the whole ring.
const POINTS: int = 72


## The ring of a cell of `extent` px. Keys (px, round the cell's centre):
##   half, corner   half the outer size and the outer corner radius of the
##                  full line (corner == half: a circle)
##   stroke, thin   the full line's and the quiet line's widths
##   roomy          the two circles of the Dark Stage look
##   inner, inner_width
##                  the inner ring's radius and width (roomy only, else 0)
##   clear_half, clear_corner
##                  the region the content must stay in (clears())
static func shape(extent: float, high_contrast: bool = false) -> Dictionary:
	var out: Dictionary = {}
	var stroke: float = stroke_of(extent)
	out[&"stroke"] = stroke
	out[&"roomy"] = extent >= ROOMY_EXTENT
	out[&"inner"] = 0.0
	out[&"inner_width"] = 0.0
	if extent >= ROOMY_EXTENT:
		var ring_width: float = maxf(2.0, extent * 0.035) if high_contrast else maxf(1.5, extent * 0.025)
		var clear: float = extent * INNER_RING - ring_width * 0.5 - GAP_PX
		out[&"half"] = extent * ROOMY_HALF
		out[&"corner"] = extent * ROOMY_HALF
		out[&"thin"] = ring_width
		out[&"inner"] = extent * INNER_RING
		out[&"inner_width"] = ring_width
		out[&"clear_half"] = clear
		out[&"clear_corner"] = clear
		return out
	var edge: float = extent * 0.5 - EDGE_PX
	# The circle moves out from the glass square's edge to the cell's.
	var half: float = lerpf(edge, extent * ROOMY_HALF, clampf((extent - EDGE_EXTENT) / (ROOMY_EXTENT - EDGE_EXTENT), 0.0, 1.0))
	var gap: float = gap_of(extent)
	if extent < SMALLEST_EXTENT:
		half = maxf(half, rows_box(extent).y + gap + stroke)
	var room: float = maxf(half - stroke - gap, 0.0)
	var round_by: float = _roundest(room, rows_box(extent)) if extent < EDGE_EXTENT else room
	out[&"half"] = half
	out[&"corner"] = minf(round_by + stroke + gap, half)
	out[&"thin"] = maxf(clampf(extent * THIN, THIN_LEAST, THIN_MOST), 1.5 if high_contrast and extent >= 30.0 else 0.0)
	out[&"clear_half"] = room
	out[&"clear_corner"] = round_by
	return out


## The full line's width on a cell of `extent` px.
static func stroke_of(extent: float) -> float:
	if extent >= STROKE_FULL_EXTENT:
		return maxf(STROKE_LEAST, extent * STROKE)
	var share: float = clampf((extent - SMALLEST_EXTENT) / (STROKE_FULL_EXTENT - SMALLEST_EXTENT), 0.0, 1.0)
	return lerpf(STROKE_SMALLEST, STROKE_LEAST, share)


## The dark gap between the full line and the content, px.
static func gap_of(extent: float) -> float:
	if extent < SMALLEST_EXTENT:
		return lerpf(GAP_LEAST_PX, GAP_SMALLEST_PX, clampf((extent - LEAST_EXTENT) / (SMALLEST_EXTENT - LEAST_EXTENT), 0.0, 1.0))
	return lerpf(GAP_SMALLEST_PX, GAP_PX, clampf((extent - SMALLEST_EXTENT) * 0.5, 0.0, 1.0))


## How far the ring of a cell of `extent` px stands over the cell's edge, px
## (0 from SMALLEST_EXTENT up).
static func over_cell(extent: float, high_contrast: bool = false) -> float:
	return maxf((shape(extent, high_contrast)[&"half"] as float) - extent * 0.5, 0.0)


## Half the space between two rows of digits on a cell of `extent` px.
static func row_half_gap(extent: float) -> float:
	if extent >= LINE_EXTENT:
		return ROW_HALF_GAP
	return lerpf(ROW_HALF_GAP_SMALLEST, ROW_HALF_GAP_NO_LINE, clampf((extent - SMALLEST_EXTENT) * 0.5, 0.0, 1.0))


## Half the box of two rows of two digits at the text floor ("00": no pair
## of digits is wider at any size of the game's font).
static func rows_box(extent: float) -> Vector2:
	var px: int = UiStyle.MIN_TEXT_PX
	var wide: float = ThemePalette.font().get_string_size("00", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	return Vector2(wide * 0.5, float(px) * GLYPH_HALF_EM * 2.0 + row_half_gap(extent))


## The largest corner radius (0 .. `room`) at which a rounded square of half
## size `room` still holds a box of half size `box`: `room` is a circle, 0 a
## square (also when no radius holds it).
static func _roundest(room: float, box: Vector2) -> float:
	var radius: float = room
	while radius > 0.0:
		if _depth(room, radius, box) <= 0.001:
			return radius
		radius -= 0.25
	return 0.0


## The signed distance of the point `at` to the outline of a rounded square
## of half size `half` and corner radius `corner`: under 0 inside.
static func _depth(half: float, corner: float, at: Vector2) -> float:
	var q: Vector2 = at.abs() - Vector2(half - corner, half - corner)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - corner


## Whether the box `box` (round the cell's centre) lies in the ring's clear
## region: at least gap_of() px away from the full line.
static func clears(ring: Dictionary, box: Rect2) -> bool:
	for corner: Vector2 in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
		if _depth(ring[&"clear_half"] as float, ring[&"clear_corner"] as float, corner) > 0.01:
			return false
	return true


## Whether the disc of `radius` round `at` lies in the ring's clear region.
static func clears_disc(ring: Dictionary, at: Vector2, radius: float) -> bool:
	return _depth(ring[&"clear_half"] as float, ring[&"clear_corner"] as float, at) <= -radius + 0.01


## Whether the box `box` lies outside the ring by at least `gap` px (the
## cell's tag in its corner).
static func outside(ring: Dictionary, box: Rect2, gap: float) -> bool:
	var half: float = ring[&"half"] as float
	var nearest: Vector2 = Vector2(clampf(0.0, box.position.x, box.end.x), clampf(0.0, box.position.y, box.end.y))
	return _depth(half, ring[&"corner"] as float, nearest) >= gap


## How far the clear region reaches from the centre along one axis at the
## distance `off` along the other (0: nowhere).
static func reach_at(ring: Dictionary, off: float) -> float:
	return _reach(ring[&"clear_half"] as float, ring[&"clear_corner"] as float, off)


## The same for the ring's own line, where a lost cross stands on it
## (StreamPaths.ring_spots()): the middle of the full line, on a roomy ring
## the middle of the band between its two circles.
static func line_at(ring: Dictionary, off: float) -> float:
	var half: float = ring[&"half"] as float
	var roomy: bool = ring[&"roomy"] as bool
	var band: float = half - (ring[&"inner"] as float) if roomy else ring[&"stroke"] as float
	var inset: float = band * 0.5
	return _reach(half - inset, clampf((ring[&"corner"] as float) - inset, 0.0, half - inset), off)


## How far a rounded square of half size `half` and corner radius `corner`
## reaches from its centre along one axis at `off` along the other.
static func _reach(half: float, corner: float, off: float) -> float:
	var side: float = absf(off)
	if side > half:
		return 0.0
	var bend: float = side - (half - corner)
	if bend <= 0.0:
		return half
	return half - corner + sqrt(maxf(corner * corner - bend * bend, 0.0))


## The points of a line along the ring, `inset` px inside its outer edge
## (the full line's own middle: stroke / 2; under 0: outside it), from the
## angle `from` to `to` (ANGLES in the header), round the cell's centre. A
## whole turn ends on its first point, so it is drawn as a loop.
static func path(ring: Dictionary, inset: float, from: float, to: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var half: float = maxf((ring[&"half"] as float) - inset, 0.0)
	var corner: float = clampf((ring[&"corner"] as float) - inset, 0.0, half)
	if to <= from or half <= 0.0:
		return points
	var whole: bool = to - from >= TAU - 0.0001
	var steps: int = maxi(2, ceili(float(POINTS) * minf(to - from, TAU) / TAU))
	for i: int in steps + 1:
		points.append(_point(half, corner, from + minf(to - from, TAU) * float(i) / float(steps)))
	if whole:
		points[points.size() - 1] = points[0]
	return points


## THE FED LIGHT (header) in a cell of `extent` px at `share` (0..1) of its
## way: a loop for a line of closing_width(), which ends side by side with
## the ring, on its outside.
static func closing_path(ring: Dictionary, extent: float, share: float) -> PackedVector2Array:
	return path(ring, -lerpf(extent * CLOSE_FROM, closing_width(ring) * 0.5, clampf(share, 0.0, 1.0)), -PI * 0.5, PI * 1.5)


static func closing_width(ring: Dictionary) -> float:
	return minf(ring[&"stroke"] as float, CLOSE_WIDTH)


## The point of the ring `inset` px inside its outer edge at `angle` (path()).
static func point(ring: Dictionary, inset: float, angle: float) -> Vector2:
	var half: float = maxf((ring[&"half"] as float) - inset, 0.0)
	return _point(half, clampf((ring[&"corner"] as float) - inset, 0.0, half), angle)


## The point of the outline (half size `half`, corner radius `corner`) at
## `angle`: on a circle the angle's own, on a rounded square the point that
## share of its length round from the top.
static func _point(half: float, corner: float, angle: float) -> Vector2:
	if corner >= half - 0.001:
		return Vector2(cos(angle), sin(angle)) * half
	var side: float = half - corner
	var bend: float = PI * 0.5 * corner
	var quarter: float = side * 2.0 + bend
	# From the top's middle, clockwise: four times (half a side, a corner,
	# half a side), each quarter turned by a right angle.
	var way: float = fposmod((angle + PI * 0.5) / TAU, 1.0) * 4.0
	var turn: int = mini(int(way), 3)
	var along: float = (way - float(turn)) * quarter
	var at: Vector2 = Vector2.ZERO
	if along <= side:
		at = Vector2(along, -half)
	elif along <= side + bend and corner > 0.0:
		var a: float = (along - side) / corner
		at = Vector2(side + sin(a) * corner, -side - cos(a) * corner)
	else:
		at = Vector2(half, -side + (along - side - bend))
	return at.rotated(PI * 0.5 * float(turn))
