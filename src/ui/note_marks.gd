extends RefCounted
## NoteMarks: where the marks of the last try's notes stand on a cell of the
## board ("Retry with notes on the board", spec 15.11; phone audit
## 2026-12-22, G7, F4 and F6). Pure: static functions in pixels, no scene
## tree. The board draws them (NOTES ON THE BOARD in game_board.gd).
##
##     const NoteMarks := preload("res://src/ui/note_marks.gd")
##     var square: Rect2 = NoteMarks.frame(cell_rect)      # the dashed frame
##     NoteMarks.sides(square, texts)                      # its lines, [from, to, from, to, ...]
##     NoteMarks.badges(cell_rect, 1, false, room, texts, discs)  # [{at, radius}]
##
## THE FRAME is a square INSET px inside the cell on a large cell, and it
## moves out to the cell's own edge as the cell gets smaller, so it stays
## clear of the cell's content. Where a tag or a count stands on the glass's
## edge ("O2"), the frame is open there and the text stays whole.
##
## THE PICTURES (MistakePictogram, one for each kind of note of the cell, up
## to BADGES_MAX) are small discs that stand ON THE FRAME'S CORNERS: top
## right first, then top left, bottom right and bottom left. A corner is the
## one part of a cell where nothing else is drawn: an Observer's ring, number
## and type shapes lie inside ring_reach(), an operator's pill in the
## middle, a stream runs through the middle of its edges. A corner is passed
## over where
##   - the disc would reach an Observer's ring (`on_ring`) with less than
##     BADGE_LEAST px of radius left,
##   - it would lie on one of `texts` (what the cell and its neighbours
##     write: an Emitter's count and tag) or of `discs` (another cell's
##     picture, the ring of an Observer next door).
## At the board's edge a disc moves in until it is whole inside `room`. With
## no free corner, and in a cell under SMALL_UNDER px, there is the frame
## alone: a tap on the cell writes its note.

## Under this many px a cell has only the frame.
const SMALL_UNDER: float = 34.0
## From this many px up the frame is INSET px inside the cell; at
## SMALL_UNDER px and under INSET_SMALL.
const ROOMY: float = 65.0
const INSET: float = 5.0
const INSET_SMALL: float = 1.0
## A picture's disc: its radius as a share of the cell, the least that is
## still a picture, and the most.
const BADGE_SHARE: float = 0.18
const BADGE_LEAST: float = 8.0
const BADGE_MOST: float = 15.0
const BADGES_MAX: int = 3
## The dark gap between a disc and an Observer's ring or a text, and between
## a side of the frame and a text.
const GAP: float = 1.5
## A part of a side shorter than this is left out: it would read as a dot.
const SIDE_LEAST: float = 6.0
## An Observer's ring: its outer edge as a share of a roomy cell (the glass
## square's edge), and the size at and under which it may lie on the cell's
## own edge.
const RING_HALF: float = 0.43
const RING_EDGE_EXTENT: float = 45.0


## How far inside a cell of `extent` px its frame lies.
static func inset(extent: float) -> float:
	return lerpf(INSET_SMALL, INSET, clampf((extent - SMALL_UNDER) / (ROOMY - SMALL_UNDER), 0.0, 1.0))


## The dashed frame of the cell whose rectangle is `cell`.
static func frame(cell: Rect2) -> Rect2:
	return cell.grow(-inset(minf(cell.size.x, cell.size.y)))


## The four sides of the frame `square` as pairs of points, clockwise from its
## top left corner, open where one of `texts` stands on them.
static func sides(square: Rect2, texts: Array[Rect2] = []) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [square.position, Vector2(square.end.x, square.position.y), square.end, Vector2(square.position.x, square.end.y)]
	for i: int in 4:
		var from: Vector2 = corners[i]
		var length: float = from.distance_to(corners[(i + 1) % 4])
		var along: Vector2 = from.direction_to(corners[(i + 1) % 4])
		# The parts of the side that are left, as distances from its start.
		var parts: Array[Vector2] = [Vector2(0.0, length)]
		for text: Rect2 in texts:
			var box: Rect2 = text.grow(GAP + 1.0)
			var line: Rect2 = Rect2(from, Vector2.ZERO).expand(corners[(i + 1) % 4])
			if line.position.x >= box.end.x or line.end.x <= box.position.x or line.position.y >= box.end.y or line.end.y <= box.position.y:
				continue
			var one: float = (box.position - from).dot(along)
			var other: float = (box.end - from).dot(along)
			var left: Array[Vector2] = []
			for part: Vector2 in parts:
				left.append(Vector2(part.x, minf(part.y, minf(one, other))))
				left.append(Vector2(maxf(part.x, maxf(one, other)), part.y))
			parts = left
		for part: Vector2 in parts:
			if part.y - part.x >= SIDE_LEAST:
				out.append(from + along * part.x)
				out.append(from + along * part.y)
	return out


## How far an Observer's ring reaches from the middle of a cell of `extent` px.
static func ring_reach(extent: float) -> float:
	return lerpf(extent * 0.5, extent * RING_HALF, clampf((extent - RING_EDGE_EXTENT) / (ROOMY - RING_EDGE_EXTENT), 0.0, 1.0))


## The discs of the pictures of `count` kinds of note on the cell `cell`:
## [{&"at": its centre, &"radius": px}], fewer than `count` where there is no
## free corner. `on_ring`: the cell is an Observer. `room`: where a disc may
## be drawn. `texts` and `discs` ({&"at", &"radius"}): what else is there.
static func badges(cell: Rect2, count: int, on_ring: bool, room: Rect2, texts: Array[Rect2] = [], discs: Array[Dictionary] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var extent: float = minf(cell.size.x, cell.size.y)
	if extent < SMALL_UNDER:
		return out
	var square: Rect2 = frame(cell)
	var wanted: float = clampf(extent * BADGE_SHARE, BADGE_LEAST, BADGE_MOST)
	var corners: Array[Vector2] = [Vector2(square.end.x, square.position.y), square.position, square.end, Vector2(square.position.x, square.end.y)]
	for corner: Vector2 in corners:
		if out.size() >= mini(count, BADGES_MAX):
			break
		var radius: float = wanted
		var at: Vector2 = _inside(corner, radius, room)
		if on_ring:
			radius = minf(wanted, at.distance_to(cell.get_center()) - ring_reach(extent) - GAP)
			if radius < BADGE_LEAST:
				continue
		if _is_free(at, radius, texts, out) and _is_free(at, radius, [], discs):
			out.append({&"at": at, &"radius": radius})
	return out


## `at` moved the least way that keeps a disc of `radius` whole in `room`.
static func _inside(at: Vector2, radius: float, room: Rect2) -> Vector2:
	var low: Vector2 = room.position + Vector2(radius, radius)
	var high: Vector2 = room.end - Vector2(radius, radius)
	return Vector2(clampf(at.x, low.x, maxf(low.x, high.x)), clampf(at.y, low.y, maxf(low.y, high.y)))


static func _is_free(at: Vector2, radius: float, texts: Array[Rect2], others: Array[Dictionary]) -> bool:
	for text: Rect2 in texts:
		var nearest: Vector2 = at.clamp(text.position, text.end)
		if nearest.distance_to(at) < radius + GAP:
			return false
	for other: Dictionary in others:
		if (other[&"at"] as Vector2).distance_to(at) < radius + (other[&"radius"] as float) + GAP:
			return false
	return true
