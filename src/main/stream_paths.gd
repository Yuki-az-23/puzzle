extends RefCounted
## StreamPaths: where the lines, crosses and notes of a planned wave go on
## the board (THE STREAM, LOST MARKS and CAP LOSS in game_board.gd's header;
## phone audit 2026-12-22, F8). Pure: static functions over plain data, no
## scene tree. Positions are px in the path layer's coordinates.
##
##     const StreamPaths := preload("res://src/main/stream_paths.gd")
##     var sides: Array[Vector2] = StreamPaths.lanes(segments)
##     var line: PackedVector2Array = StreamPaths.line_ends(a, b, from_reach, to_reach)
##     var spots: Array[Rect2] = StreamPaths.exit_spots(edge, way, cell, half, StreamPaths.room_past(edge, way, room, parts))
##     var at: int = StreamPaths.first_free(spots, is_free)
##     var cross: Dictionary = StreamPaths.refused_cross(ring_shape, center, lane, way, ring, cell, half, open, is_free, on_ring)
##     var bits: Array[Dictionary] = StreamPaths.shared_lane(length, heads, head_length, types, dash)
##
## SEGMENTS are the preview's: {"from": Vector2i, "to": Vector2i, "exit":
## bool, ...}, one per pair of neighbour cells and direction.
##
## LANES. Two streams that run against each other over the same cells are
## drawn side by side, each on the right of its own direction (as traffic),
## lane_offset() px from the middle; a whole straight run shifts with the
## part of it that has an opposite, so a line never jogs.
##
## ENDS. A line is cut back at both ends to what its two cells draw (an
## Emitter's orb, an Observer's ring, the now frame: GridCell.lane_reach(),
## the board; a piece: pill_reach()), and at the cross it ends in (cut_at()),
## so no dash runs over a number, under a piece or on past a cross.
##
## SEVERAL TYPES IN ONE LANE (out of a Prism, behind an Echo; phone round 2,
## F5) are all seen: along the whole lane (shared_runs()) their dashes take
## strict turns, as many of each type, at least SHARED_EACH of each on a line
## of one cell of 22 px, and the arrow heads between them take turns too
## (shared_lane()). Before, every cell's line began again with the first
## type and its head was always that type's: held sideways 296 px of the one
## stood beside 14 of the other.
##
## THE CROSS of a lost particle stands ON its stream's line or touches it,
## where the stream ends (phone round 2, r17_32-01, M7): never in a corner
## between cells, where nothing leads to it. A spot is the cross's box; the
## spots are tried in order, and the board says what is free. A cross gets
## smaller (never under CROSS_LEAST: arms of 4 px) before it moves away from
## the place where its stream ends.
##   A stream that leaves the board (exit_spots()): just outside the grid,
##   whole, else whole at the edge of the last cell, else smaller outside,
##   as far out as the window or the HUD lets it (room_past()): at the tip of
##   a piece that turns it out there may be as little as 6 px (CROSS_TIGHT,
##   TIP_UNDER). Where there is none it has no place. One that leaves it
##   through an Emitter at the edge, whose picture hides the rest of the line:
##   where its line ends before that Emitter, as in a loop, or behind the
##   count that stands on the line there (PLATE_BACK).
##   At an Observer that does not take it (refused_cross()):
##     1. on the free bit of line before the ring (before_spots())
##     2. where a piece leaves none, ON the near side of the ring
##        (ring_spots()): small (ring_reach()), on a dark disc (disc_reach())
##        that covers a bit of the ring and never a digit, on the smallest
##        cells as small as CROSS_TIGHT; where the digits reach the ring, on
##        the ring beside the line's end
##     3. beside the last bit of the line, its arms at the line's side
##        (beside_spots())
##   A stream of which the ring takes a part (`open`) runs on into it: there
##   the cross stands beside the line at once, else on the ring beside the
##   line's end.
##   In the middle of a Barrier. Of a particle that goes round in a loop until
##   the pulse ends (two pieces that face each other; loop_spots(),
##   ways_into()): on the lane it came by, in the middle of the empty cell it
##   ends in, with a gap in the line round it, or right before the piece it
##   ends at; between two pieces side by side (or one and an Emitter), which
##   leave no line, beside the bit between them, in the notch of their ends;
##   on the smallest cells (between Barriers, or beside an Emitter's orb) right
##   between them.
##   A cross may reach over the end of a piece where cells are small: it is
##   drawn over it then, and the piece's sign and arrow head stay to be seen
##   (OperatorView.sign_clear_of(), the board).

const ObserverRing := preload("res://src/grid/observer_ring.gd")

## A lane's shift from the middle of the cells, as a share of the cell,
## between two px values: far enough that two 3 px lines with their dark
## lines stay apart, near enough that both stay in their cells.
const LANE_SHARE: float = 0.08
const LANE_LEAST: float = 3.25
const LANE_MOST: float = 6.0
## A line shorter than this (px) is not drawn.
const LINE_LEAST: float = 2.0
## The arrow head on each cell's line: length and width as shares of the
## cell and their least px, and its place along the uncut line.
const ARROW_LENGTH: float = 0.12
const ARROW_LENGTH_LEAST: float = 5.5
const ARROW_WIDTH: float = 0.14
const ARROW_WIDTH_LEAST: float = 8.0
const ARROW_AT: float = 0.62
## SEVERAL TYPES IN ONE LANE: the least dashes of each type, and the least
## length of a dash and of a gap, px.
const SHARED_EACH: int = 2
const SHARED_DASH_LEAST: float = 1.4
## How far the line of one type runs on under a piece's edge, px, so that no
## gap shows. Where several types share it none does: between two pieces side
## by side only 2 to 7 px show, and a dash under the pill would be missing.
const PILL_TUCK: float = 1.0
## The cross: its arm (a share of the cell less one px, at least
## CROSS_ARM_LEAST px) and its line's width between two px values.
const CROSS_ARM: float = 0.12
const CROSS_ARM_LEAST: float = 4.0
const CROSS_LINE: float = 0.055
const CROSS_LINE_LEAST: float = 2.0
const CROSS_LINE_MOST: float = 4.0
## The least a cross reaches from its centre, px.
const CROSS_LEAST: float = CROSS_ARM_LEAST + CROSS_LINE_LEAST * 0.5
## The dark gap (px) between a cross and what it stands beside, and between
## it and the end of its line.
const CROSS_GAP: float = 1.5
## Where a cross has too little room it is drawn at this share of its size,
## and only where there is none for that either as small as CROSS_LEAST.
const CROSS_SMALL: float = 0.7
## Between the tip of a piece that faces out of the board and the window's
## edge or the HUD, and on the smallest cells between a piece and a ring or
## another piece: how far the least cross reaches there, px (its arms are
## 5.7 px long), and how far the tips of any may lie over the outer edge of
## the line round the current piece.
const CROSS_TIGHT: float = 4.0
const TIP_UNDER: float = 2.3
## A cross beside a line: how far its box stays from the line's middle, px,
## so that its arms touch the side of a 3 px line.
const TOUCH_PX: float = 1.0
## In the notch between the round ends of two pieces side by side, or of a
## piece and an Emitter's arrow: how much further out such a cross may stand,
## px (the last two: with the line round the current piece, or beside an
## Emitter); how far it may lean to the Emitter's side there, whose arrow
## leaves more room than a round end, as a share of the cell; and what the
## lane that comes back keeps free on its near side, px (half a line).
const LOOP_NUDGES: Array[float] = [0.0, 1.0, 2.0, 3.0, 4.25, 5.0]
const NOTCH_LEAN: float = 0.05
const LANE_KEEP_PX: float = 1.5
## Right between a piece and an Emitter, whose arrow reaches the edge of its
## cell where cells are small: how far on the piece's side, share of the cell.
const BETWEEN_LEAN: float = 0.06
## Before an Emitter the count of its own stream can stand on the line: how
## far behind the first place the last two are, as shares of the cell.
const PLATE_BACK: Array[float] = [0.45, 0.6]
## A cross on an Observer's ring: how far it reaches, as a share of the cell,
## at least CROSS_LEAST and at most this many px.
const RING_CROSS: float = 0.07
const RING_CROSS_MOST: float = 7.0
## How far the dark disc under it reaches, in reaches of the cross.
const DISC_SHARE: float = 1.2
## How far such a cross may stand off the ring's own line, px: further out
## (over 0) or further in.
const RING_NUDGES: Array[float] = [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, 1.5, 2.5, 3.5]
## How far the outer tips of such a cross may reach over the edge of the
## piece in the cell before, px, tried in this order (under 0: that far off
## it): a small cell has no more room between the two.
const RING_UNDER: Array[float] = [-1.0, 1.0, 3.0]
## A bit of line leads to a cross when it is at least this long, as a share of
## the cell (LOST MARKS in the board's header).
const LED_LEAST: float = 0.25
## How many times further off than beside its operator a note may stand
## (note_spots()).
const NOTE_RINGS: int = 4
## Whose a note is (note_is_own()): by how much nearer it stands to its own
## operator than to anything else, as a share of the cell. And its tail
## (note_tail()): the least length of one that is seen, px.
const NOTE_NEARER: float = 0.15
const TAIL_LEAST: float = 4.0
## How far a glass square lies inside its cell (GridCell.GLASS_INSET).
const GLASS_INSET: float = 0.07


## How far a lane lies from the middle of its cells, px.
static func lane_offset(cell: float) -> float:
	return clampf(cell * LANE_SHARE, LANE_LEAST, LANE_MOST)


## Per segment the side its lane shifts to: a unit vector to the right of its
## direction when its straight run meets a stream the other way (LANES in the
## header), else ZERO.
static func lanes(segments: Array[Dictionary]) -> Array[Vector2]:
	var index: Dictionary[Vector4i, int] = {}
	for i: int in segments.size():
		index[_key(segments[i]["from"], segments[i]["to"])] = i
	var out: Array[Vector2] = []
	out.resize(segments.size())
	out.fill(Vector2.ZERO)
	var done: Dictionary[int, bool] = {}
	for i: int in segments.size():
		if done.has(i):
			continue
		var from: Vector2i = segments[i]["from"]
		var dir: Vector2i = (segments[i]["to"] as Vector2i) - from
		# Back to the run's first segment, then through all of it.
		while index.has(_key(from - dir, from)) and not done.has(index[_key(from - dir, from)]):
			from -= dir
		var run: Array[int] = []
		var opposed: bool = false
		while index.has(_key(from, from + dir)):
			var at: int = index[_key(from, from + dir)]
			if done.has(at):
				break
			done[at] = true
			run.append(at)
			opposed = opposed or index.has(_key(from + dir, from))
			from += dir
		if opposed:
			for at: int in run:
				out[at] = Vector2(-dir.y, dir.x)
	return out


static func _key(from: Vector2i, to: Vector2i) -> Vector4i:
	return Vector4i(from.x, from.y, to.x, to.y)


## The ends of a line from `start` to `end`, cut back by `head` px and `tail`
## px; empty when less than LINE_LEAST px are left.
static func line_ends(start: Vector2, end: Vector2, head: float, tail: float) -> PackedVector2Array:
	var length: float = start.distance_to(end)
	if length - maxf(head, 0.0) - maxf(tail, 0.0) < LINE_LEAST:
		return PackedVector2Array()
	var way: Vector2 = (end - start) / length
	return PackedVector2Array([start + way * maxf(head, 0.0), end - way * maxf(tail, 0.0)])


## `line` (two points along the unit vector `way`) cut so that it ends at the
## latest at the point `stop` along its way; empty when less than LINE_LEAST
## px are left.
static func cut_at(line: PackedVector2Array, way: Vector2, stop: Vector2) -> PackedVector2Array:
	if line.size() != 2:
		return line
	var over: float = (line[1] - stop).dot(way)
	if over <= 0.0:
		return line
	return line_ends(line[0], line[1], 0.0, over) if over < line[0].distance_to(line[1]) else PackedVector2Array()


## How far from the middle of its cell a piece reaches along the unit vector
## `way`, on a lane `off` px beside the middle: `size` is its capsule's box
## (OperatorView.pill_box()).
static func pill_reach(size: Vector2, way: Vector2, off: float) -> float:
	var half: Vector2 = size * 0.5
	var radius: float = minf(half.x, half.y)
	var along: float = absf(half.dot(way.abs()))
	var past: float = maxf(0.0, absf(off) - (half.x + half.y - along - radius))
	return along - radius + sqrt(maxf(0.0, radius * radius - past * past))


## SEVERAL TYPES IN ONE LANE: the lanes of `segments` ({..., "types"}) that
## carry more than one, each as its segments' indices in its order: straight
## on, the same types, the drawn line (`ends`, line_ends() by segment) not
## cut between two.
static func shared_runs(segments: Array[Dictionary], ends: Array[PackedVector2Array]) -> Array[PackedInt32Array]:
	var index: Dictionary[Vector4i, int] = {}
	for i: int in segments.size():
		if (segments[i]["types"] as Array[int]).size() > 1 and ends[i].size() == 2:
			index[_key(segments[i]["from"], segments[i]["to"])] = i
	var goes_on: Callable = func(a: int, b: int) -> bool:
		var first: Array[int] = (segments[a]["types"] as Array[int]).duplicate()
		var second: Array[int] = (segments[b]["types"] as Array[int]).duplicate()
		first.sort()
		second.sort()
		return first == second and ends[a][1].distance_to(ends[b][0]) < 0.5
	var out: Array[PackedInt32Array] = []
	for key: Vector4i in index:
		var step: Vector4i = Vector4i(key.z - key.x, key.w - key.y, key.z - key.x, key.w - key.y)
		if index.has(key - step) and goes_on.call(index[key - step], index[key]):
			continue
		var run: PackedInt32Array = PackedInt32Array([index[key]])
		var at: Vector4i = key
		while index.has(at + step) and goes_on.call(index[at], index[at + step]):
			at += step
			run.append(index[at])
		out.append(run)
	return out


## SEVERAL TYPES IN ONE LANE: the dashes and arrow heads of a lane `length` px
## long that carries `types` types, in its order: [{&"from", &"to" (px along
## it), &"turn" (which type: 0 to types - 1), &"head"}]. `heads`: how many
## heads of `head` px it may have; it has fewer where they would leave no room
## for the dashes. `dash`: the usual length of a dash and of a gap, which
## gives a little so that the turns come out even. Between two pieces side by
## side, where less than that shows, one dash of each type.
static func shared_lane(length: float, heads: int, head: float, types: int, dash: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if length <= 0.0 or types <= 0 or dash <= 0.0:
		return out
	var arrows: int = maxi(heads, 0) + 1
	var count: int = 0
	var each: float = 0.0
	while arrows > 0 and (each < SHARED_DASH_LEAST or arrows > 1 and count < arrows * types):
		arrows -= 1
		var room: float = length - head * arrows
		count = maxi(roundi(((room / dash) + 1.0 - arrows) * 0.5 / types), SHARED_EACH) * types
		each = room / float(count * 2 + arrows - 1)
	if each < SHARED_DASH_LEAST:
		count = types
		each = length / float(count * 2 - 1)
	# Whole turns before, between and behind the heads: so every type has as
	# many dashes, and the heads take turns.
	var between: int = count / (arrows * types) * types if arrows > 1 else 0
	var outer: int = count - between * maxi(arrows - 1, 0)
	var before: int = roundi(float(outer) / types * ARROW_AT) * types if arrows > 0 else count
	var at: float = 0.0
	var until_head: int = before
	for i: int in count + arrows:
		var is_head: bool = until_head == 0 and arrows > 0
		var size: float = head if is_head else each
		out.append({&"from": at, &"to": at + size, &"turn": i % types, &"head": is_head})
		at += size + each
		if is_head:
			arrows -= 1
			until_head = between if arrows > 0 else -1
		else:
			until_head -= 1
	return out


## Where the arrow head of a line cut to `line` has its middle: ARROW_AT of
## the uncut line from `start` to `end` where the head fits the cut line
## there, else that line's middle; Vector2.INF when the line is too short for
## a head of `length` px.
static func arrow_middle(line: PackedVector2Array, start: Vector2, end: Vector2, length: float) -> Vector2:
	if line.size() != 2 or line[0].distance_to(line[1]) < length + LINE_LEAST:
		return Vector2.INF
	var way: Vector2 = (line[1] - line[0]).normalized()
	var wanted: Vector2 = start.lerp(end, ARROW_AT)
	if (wanted - line[0]).dot(way) >= length * 0.5 and (line[1] - wanted).dot(way) >= length * 0.5:
		return wanted
	return (line[0] + line[1]) * 0.5


## The cross's arm, its line's width, and how far it reaches from its centre
## to every side, on cells of `cell` px.
static func cross_arm(cell: float) -> float:
	return maxf(cell * CROSS_ARM - 1.0, CROSS_ARM_LEAST)


static func cross_line(cell: float, high_contrast: bool = false) -> float:
	return clampf(cell * CROSS_LINE, CROSS_LINE_LEAST, CROSS_LINE_MOST) + (0.5 if high_contrast else 0.0)


static func cross_reach(cell: float, high_contrast: bool = false) -> float:
	return cross_arm(cell) + cross_line(cell, high_contrast) * 0.5


## The box of a mark at `at` that reaches `half` px to every side.
static func box(at: Vector2, half: float) -> Rect2:
	return Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0)


## The boxes for the cross of a stream that leaves the board, best first:
## `edge` is where its lane crosses the grid's edge, `way` its direction (a
## unit vector), `half` how far the whole cross reaches. All on the lane or
## touching it: just outside the grid; where that is taken, whole inside the
## last cell, against its edge; smaller outside, also over the dark rim
## between that cell's glass and the grid's edge; whole beside the line's end,
## and back along the line as far as the middle of the last cell. `far`: the
## room past the edge (room_past()); with too little of it a smaller one
## stands against its end, the last of all at CROSS_TIGHT.
static func exit_spots(edge: Vector2, way: Vector2, cell: float, half: float, far: float = INF) -> Array[Rect2]:
	var side: Vector2 = Vector2(-way.y, way.x)
	var inside: Vector2 = edge - way * (half + CROSS_GAP)
	var out: Array[Rect2] = [box(edge + way * (half + CROSS_GAP), half), box(inside, half)]
	for share: float in [CROSS_SMALL, 0.0]:
		var small: float = _small(half, share)
		if far < small * 2.0 + CROSS_GAP:
			out.append(box(edge + way * (far - small), small))
		for back: float in [-CROSS_GAP, 0.0, cell * GLASS_INSET * 0.5, cell * GLASS_INSET - CROSS_GAP]:
			out.append(box(edge + way * (small - back), small))
	for turn: float in [1.0, -1.0]:
		out.append(box(inside + side * turn * (half + TOUCH_PX), half))
	out.append_array(_back_along(inside, way, cell, half))
	if far < CROSS_LEAST * 2.0:
		out.append(box(edge + way * (far - CROSS_TIGHT), CROSS_TIGHT))
	return out


## How far a small cross may reach past `edge`, where a stream going `way` (a
## unit vector) leaves the grid, px: to the end of `room` (the window), or to
## the first of `parts` (the HUD's rectangles) that lies in its way.
static func room_past(edge: Vector2, way: Vector2, room: Rect2, parts: Array[Rect2]) -> float:
	var ahead: bool = way.x + way.y > 0.0
	var side: Vector2 = Vector2(absf(way.y), absf(way.x))
	var lane: float = edge.dot(side)
	var far: float = ((room.end if ahead else room.position) - edge).dot(way)
	for part: Rect2 in parts:
		var beside: bool = part.position.dot(side) >= lane + CROSS_LEAST or part.end.dot(side) <= lane - CROSS_LEAST
		if beside or ((part.end if ahead else part.position) - edge).dot(way) <= 0.0:
			continue
		far = minf(far, ((part.position if ahead else part.end) - edge).dot(way))
	return far


## The cross of a stream that an Observer does not take, in the order of the
## header: {&"box", &"on_ring": it stands on the ring, on a disc}, or {} where
## no place is free. `shape`: that cell's ObserverRing.shape(); `center`: its
## centre; `lane`: how far the stream's lane lies off it; `ring`: how far
## from the centre the lane meets the ring's outer edge; `open`: the ring
## takes other particles of the same stream. `is_free`: Callable(Rect2) ->
## bool for a place off the ring; `on_ring`: the same for one on it, the
## strictest first (RING_UNDER).
static func refused_cross(shape: Dictionary, center: Vector2, lane: Vector2, way: Vector2, ring: float, cell: float, half: float, open: bool, is_free: Callable, on_ring: Array[Callable]) -> Dictionary:
	var at_ring: Vector2 = center + lane - way * ring
	var beside: Array[Rect2] = beside_spots(at_ring, way, half)
	var first: Array[Rect2] = beside if open else before_spots(at_ring, way, cell, half)
	var at: int = first_free(first, is_free)
	if at >= 0:
		return {&"box": first[at], &"on_ring": false}
	for sizes: Array in [[minf(ring_reach(cell), half), minf(CROSS_LEAST, half)], [CROSS_TIGHT]]:
		for aside: bool in ([true, false] if open else [false, true]):
			for test: Callable in on_ring:
				for size: float in sizes:
					var on_it: Array[Rect2] = ring_spots(shape, center, lane, way, size, aside)
					at = first_free(on_it, test)
					if at >= 0:
						return {&"box": on_it[at], &"on_ring": true}
	at = -1 if open else first_free(beside, is_free)
	return {&"box": beside[at], &"on_ring": false} if at >= 0 else {}


## Whether a cross in `box` lies off every box of `words` (what an Observer's
## ring says: GridCell.ring_says()).
static func off_words(box: Rect2, words: Array[Rect2]) -> bool:
	for word: Rect2 in words:
		if word.intersects(box):
			return false
	return true


## How far the dark disc under a cross in `box` reaches: DISC_SHARE of the
## cross, but never onto one of `words`.
static func disc_reach(box: Rect2, words: Array[Rect2]) -> float:
	var at: Vector2 = box.get_center()
	var reach: float = box.size.x * 0.5 * DISC_SHARE
	for word: Rect2 in words:
		reach = minf(reach, at.distance_to(at.clamp(word.position, word.end)))
	return reach


## The ends of the four arms of a cross in `box` with lines `line` px wide, as
## boxes: all it has at the sides of its box. A piece's round end reaches in
## between two of them.
static func tips(box: Rect2, line: float) -> Array[Rect2]:
	var tip: Vector2 = Vector2(line, line)
	var far: Vector2 = box.end - tip
	return [Rect2(box.position, tip), Rect2(Vector2(far.x, box.position.y), tip), Rect2(Vector2(box.position.x, far.y), tip), Rect2(far, tip)]


## The boxes for a cross on the free bit of line before a ring, best first:
## `ring` is where the lane meets the ring's outer edge. Against the ring,
## smaller where there is less room, then whole a little further back, never
## past the middle of the cell before it: a piece can stand there, and behind
## it the cross would say "lost before the piece".
static func before_spots(ring: Vector2, way: Vector2, cell: float, half: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for share: float in [1.0, CROSS_SMALL, 0.0]:
		var size: float = _small(half, share)
		out.append(box(ring - way * (size + CROSS_GAP), size))
	out.append_array(_back_along(ring - way * (half + CROSS_GAP), way, cell, half))
	return out


## The boxes for a cross beside the last bit of a line that runs on into the
## ring, best first: its arms at the line's side, whole or smaller.
static func beside_spots(ring: Vector2, way: Vector2, half: float) -> Array[Rect2]:
	var side: Vector2 = Vector2(-way.y, way.x)
	var out: Array[Rect2] = []
	for share: float in [1.0, CROSS_SMALL, 0.0]:
		var size: float = _small(half, share)
		for turn: float in [1.0, -1.0]:
			out.append(box(ring - way * (size + CROSS_GAP) + side * turn * (size + TOUCH_PX), size))
	return out


## The boxes for a cross that reaches `size` px ON the near side of an
## Observer's ring, best first: on the ring's own line where the lane meets
## it; or `aside`: beside that, along the ring to both sides, as far as it
## touches the end of the stream's line. Each also a little further out and
## in (RING_NUDGES).
static func ring_spots(shape: Dictionary, center: Vector2, lane: Vector2, way: Vector2, size: float, aside: bool) -> Array[Rect2]:
	var side: Vector2 = Vector2(-way.y, way.x)
	var out: Array[Rect2] = []
	for turn: float in ([1.0, -1.0] if aside else [0.0]):
		var across: float = lane.dot(side) + turn * (size + TOUCH_PX)
		var depth: float = ObserverRing.line_at(shape, across)
		for nudge: float in RING_NUDGES:
			out.append(box(center + side * across - way * (depth + nudge), size))
	return out


## How far a cross on an Observer's ring reaches on cells of `cell` px.
static func ring_reach(cell: float) -> float:
	return clampf(cell * RING_CROSS, CROSS_LEAST, RING_CROSS_MOST)


# A cross at `share` of its size, never under CROSS_LEAST.
static func _small(half: float, share: float) -> float:
	return maxf(half * share, minf(CROSS_LEAST, half))


# Whole crosses further back along the lane, inside the cell of `at`.
static func _back_along(at: Vector2, way: Vector2, cell: float, half: float) -> Array[Rect2]:
	return [box(at - way * cell * 0.15, half), box(at - way * cell * 0.3, half)]


## The boxes for the cross of a particle that goes round in a loop until the
## pulse ends, best first (THE CROSS in the header): `center` is the middle of
## the cell it ends in, on its lane; `way` the way it came in (ways_into());
## `reach` how far from there what stands in that cell reaches towards it, 0
## in an empty one. `opposed`: the loop comes back on the lane beside this
## one, which the cross keeps off: beside the two it stands on the far side of
## this one, else on the far side of the other. `lean`: 1 when an Emitter
## stands in that cell, -1 when one stands in the cell before it. The last
## one lies over the ends of what stands in the two cells, for both lanes.
static func loop_spots(center: Vector2, way: Vector2, cell: float, half: float, reach: float, opposed: bool, lean: float = 0.0) -> Array[Rect2]:
	var side: Vector2 = Vector2(-way.y, way.x)
	var whole: float = minf(half, lane_offset(cell) * 2.0 - LANE_KEEP_PX) if opposed else half
	var out: Array[Rect2] = []
	if reach > 0.0:
		out = before_spots(center - way * reach, way, cell, whole)
		if lean > 0.0:
			for back: float in PLATE_BACK:
				out.append(box(center - way * (reach + whole + CROSS_GAP + cell * back), whole))
	else:
		out.append(box(center, whole))
		out.append_array(_back_along(center, way, cell, whole))
	var sizes: Array[float] = []
	for share: float in [1.0, CROSS_SMALL, 0.0]:
		if not sizes.has(_small(half, share)):
			sizes.append(_small(half, share))
	for nudge: float in LOOP_NUDGES:
		for shift: float in ([0.0] if is_zero_approx(lean) else [NOTCH_LEAN * lean, 0.0]):
			for size: float in sizes:
				for turn: float in [1.0, -1.0]:
					var past: float = lane_offset(cell) * 2.0 if opposed and turn < 0.0 else 0.0
					out.append(box(center - way * cell * (0.5 - shift) + side * turn * (past + size + TOUCH_PX + nudge), size))
	out.append(box(center - way * cell * (0.5 + BETWEEN_LEAN * lean) - side * (lane_offset(cell) if opposed else 0.0), CROSS_TIGHT))
	return out


## The way (one cell) by which each particle that is there at the end of
## `step`, the events of one step of a TurnResult, came into its cell: its
## own last one, or, when a piece made it in this step, that of the first
## particle that went into the piece. By particle id.
static func ways_into(step: Array) -> Dictionary[int, Vector2i]:
	var out: Dictionary[int, Vector2i] = {}
	for event: Dictionary in step:
		if event["t"] == &"move":
			var path: Array = event["path"]
			var before: Vector2i = path[-2] if path.size() > 1 else event["from"]
			out[event["id"] as int] = (path[-1] as Vector2i) - before
	for event: Dictionary in step:
		if event["t"] == &"operate" and not (event["inputs"] as Array).is_empty():
			for output: Dictionary in event["outputs"] as Array:
				out[output["id"] as int] = out.get(output["id"] as int, out.get((event["inputs"] as Array)[0] as int, Vector2i.ZERO))
	return out


## The index of the first of `spots` that is free (`is_free`:
## Callable(Rect2) -> bool); -1 when none is.
static func first_free(spots: Array[Rect2], is_free: Callable) -> int:
	for i: int in spots.size():
		if is_free.call(spots[i]) as bool:
			return i
	return -1


## CAP LOSS: whether the place of a note in `box` says whose it is: it touches
## its operator's cell (`own`: that cell's glass) and stands clearly nearer to
## it than to any of `others`, the glass of every other cell with a piece, an
## Emitter or an Observer in it. One that does not has a tail. Pure.
static func note_is_own(box: Rect2, own: Rect2, others: Array[Rect2], cell: float) -> bool:
	var off: float = apart(box, own)
	if off > maxf(cell * GLASS_INSET, CROSS_GAP) + 0.01:
		return false
	return not others.any(func(other: Rect2) -> bool: return apart(box, other) < off + cell * NOTE_NEARER)


## The space between two boxes, px; 0 where they touch. Pure.
static func apart(a: Rect2, b: Rect2) -> float:
	return (a.position - b.end).max(b.position - a.end).max(Vector2.ZERO).length()


## CAP LOSS: the tail of a note whose plate is `box` (its corners round by
## `corner` px) to `at`, the operator's pill or its framed cell (`at_corner`):
## [its end on the plate's edge, its end on the other's], the shortest line
## between the two, in the middle of where they face each other. [] where
## less than TAIL_LEAST px lies between them. Pure.
static func note_tail(box: Rect2, corner: float, at: Rect2, at_corner: float) -> PackedVector2Array:
	var a: Rect2 = box.grow(-corner)
	var b: Rect2 = at.grow(-at_corner)
	var from: Vector2 = Vector2.ZERO
	var to: Vector2 = Vector2.ZERO
	for axis: int in 2:
		var first: float = maxf(a.position[axis], b.position[axis])
		var last: float = minf(a.end[axis], b.end[axis])
		if first <= last:
			from[axis] = (first + last) * 0.5
			to[axis] = from[axis]
		else:
			from[axis] = a.end[axis] if a.end[axis] < b.position[axis] else a.position[axis]
			to[axis] = b.position[axis] if a.end[axis] < b.position[axis] else b.end[axis]
	if from.distance_to(to) < corner + at_corner + TAIL_LEAST:
		return PackedVector2Array()
	var way: Vector2 = from.direction_to(to)
	return PackedVector2Array([from + way * corner, to - way * at_corner])


## The boxes for a note of `size` px about the operator in the cell centred
## on `center`, best first: above it, below it, to its sides, shifted along,
## then the same a little further off, at most two cells away. `first` and
## `rings`: only those of these rings (NOTE_RINGS in all), each 0.4 cell
## further off than the one before it. Every second ring ends with the
## places in the next row up and down, beside the operator's own column.
static func note_spots(center: Vector2, cell: float, size: Vector2, first: int = 0, rings: int = NOTE_RINGS) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var up: float = cell * (0.5 - GLASS_INSET) + CROSS_GAP + size.y * 0.5
	var out_x: float = cell * (0.5 - GLASS_INSET) + CROSS_GAP + size.x * 0.5
	for ring: int in range(first, mini(first + rings, NOTE_RINGS)):
		var more: float = cell * 0.4 * float(ring)
		for shift: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			for turn: float in [-1.0, 1.0]:
				out.append(Rect2(center + Vector2(size.x * 0.5 * shift, turn * (up + more)) - size * 0.5, size))
		for turn: float in [1.0, -1.0]:
			for shift: float in [0.0, 0.5, -0.5]:
				out.append(Rect2(center + Vector2(turn * (out_x + more), cell * shift) - size * 0.5, size))
		if ring % 2 == 1:
			for nearer: float in [cell * 0.4, 0.0]:
				for turn: float in [1.0, -1.0]:
					for shift: float in [1.0, -1.0]:
						out.append(Rect2(center + Vector2(turn * (out_x + more - nearer), cell * shift) - size * 0.5, size))
	return out
