extends RefCounted
## Marks drawn over the board's cells, shared by everything that points at a
## cell: the hint (src/ui/hint_overlay.gd), the follow-me demo's marks and
## whatever comes next. Static helpers only, no state; each draws on the
## canvas it is given, in that canvas's own coordinates.
##
##     const BoardMarks := preload("res://src/ui/board_marks.gd")
##     BoardMarks.dashed_rect(self, rect.grow(-3.0), color, width, cell_size)
##     var way: PackedVector2Array = BoardMarks.move_arrow(from, to, cell, reach, is_free, lines)
##     BoardMarks.draw_move_arrow(self, way, cell, color)
##     BoardMarks.turn_glyph(self, rect, have_dir, want_dir, color)
##     BoardMarks.draw_wanted_head(self, rect, want_dir, color)
##     BoardMarks.tap_ring(self, center, cell_size, t)      # t 0..1
##     BoardMarks.hold_ring(self, center, cell_size, t, alpha)  # t 0..1
##     BoardMarks.ring_points(cell_rect, width)             # the cursor's ring
##     BoardMarks.lit_frame(self, cell_rect, width, color, glow)
##     BoardMarks.add_halo(mesh, box, radius, width, color, keep_off)
##     BoardMarks.solid_frame(self, cell_rect, width, color)
##     BoardMarks.outline_on(cell, frame, piece, cursor)    # OUTLINE_...
##
## ONE OUTLINE A CELL (phone audit 2026-12-22, F4): three things can mark a
## whole cell, the follow-me demo's now frame, the current piece's own line
## (OperatorView, `selected`) and the keyboard cursor's ring. A cell shows
## one of them, the first in that order, and while the now frame stands
## anywhere no piece has a line (fourth phone round, R3-06: two Kins looked
## like "the framed Kin"): outline_on() is the rule, and the
## board asks it for the piece's look and for the cursor's ring alike.
##
## The hint and the follow-me demo draw with the same functions, so a change
## here changes both pictures: look at a shot of each before and after.
##
##   dashed_rect   a dashed outline on a dark backing line ("this cell")
##   move_arrow    THE MOVE ARROW ("move it from there to here"), the one
##                 arrow of a move: the hint, the follow-me demo (still and
##                 played) and the lesson card ask this one function (second
##                 phone round, A07: each had its own, and they ran over
##                 Emitters, along streams and against a piece's own head).
##                 Pure: {its tail, its tip}. Along a row or a column it runs
##                 beside the pieces, from
##                 a side of the old cell to the same side of the new one, so
##                 it is as long as the way itself, a cell at the least:
##                 above a row, right of a column, else at the other side,
##                 off the frame round the old cell (`reach`: how far that
##                 stands from its middle). A SLANTED WAY has its arrow
##                 between the two cells, from the frame round the old one to
##                 the edge of the new one (beside the way both its ends would
##                 stand in other cells: fourth phone round, R3-01), a little
##                 aside where something stands on it; two cells that touch at
##                 a corner leave no room for one. `is_free` says of a box whether
##                 nothing is drawn there; of `lines`, the streams drawn (two
##                 ends each), it never runs along one, lies across one only
##                 where no side is clear of them, and has its head on one
##                 only where every other place is taken. No side free:
##                 empty, and the frame and the ghost say it. `keep`: where
##                 the arrow stands now; it stays there while that is free,
##                 so it does not jump. move_arrow_head() is its head,
##                 move_arrow_boxes() all of it in small boxes.
##                 draw_move_arrow() draws it, one solid line and a filled
##                 head on a dark backing: one command
##   turn_glyph    THE TURN SIGN: a round arrow beside the piece, inside its
##                 cell, that runs the way a tap turns a piece, clockwise
##                 ("turn it"). turn_sign() is its geometry (pure). Half a
##                 turn has it on the side the piece turns over, from its own
##                 head round to the one to come; a quarter turn on the side
##                 across from the head to come. So it lies on neither head
##                 and on no frame, and is drawn in the now frame too (second
##                 phone round, r17_32-02: a framed piece had two arrow heads
##                 of one size and no sign, like a piece that sends two ways)
##   draw_wanted_head  THE HEAD TO COME ("it must face this way"): an arrow
##                 head on the cell's own edge, never filled, so it cannot be
##                 taken for the piece's own white one. wanted_head() is its
##                 geometry (pure): the tip, then the two corners of its base.
##                 Nothing for a zero direction or an empty rect.
##   tap_ring      the tutorial stage's tap ring (tutorial_stage.gd
##                 _draw_top()): a dot that fades and a ring that grows from
##                 0.16 to 0.5 of a cell while it fades, in the focus colour.
##                 `t` is the tap's age as a share of its life, held to 0..1.
##                 tap_ring_radius(), tap_ring_alpha() and tap_ring_width()
##                 are its numbers (pure); its line gets thinner with a small
##                 cell, so it stays a ring there and does not cover the
##                 piece it taps. It is a pointer mark, the picture of a tap, like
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
##   ring_points   the rounded ring just inside a cell's glass square
##                 (GridCell.glass_rect(), GridCell.GLASS_RADIUS), its outer
##                 edge on the glass edge, closed (the first point again at
##                 the end), `inset` px further in. The board's keyboard
##                 cursor ring is ring_points(cell_rect, cursor width), so a
##                 mark drawn on the same points with the same width lies
##                 exactly on it. Pure.
##   lit_frame     a rounded frame of ONE line round the cell's glass, in
##                 the gutter between the cells (lit_frame_points(): a hair
##                 of dark, then the line) and, at `glow` alpha (0: none), a
##                 soft band of the same light round it, falling to nothing
##                 lit_glow_reach() px off the glass. Nothing dark and
##                 nothing on the glass: what stands in the cell has the
##                 whole cell and never touches the line
##                 (phone audit 2026-12-22, F3: the old frame was a thick
##                 line on a dark backing with a dark square inside it, and
##                 its wide lines ran over themselves in the corners). The
##                 follow-me demo's "now" frame in the glass form
##                 (FollowMarks draw_frame()). lit_frame_mesh() is its
##                 geometry, one triangle list (one draw call).
##   add_halo      light round a rounded box, none on it, falling to nothing
##                 `width` px out: the ready Observer's halo (GameBoard
##                 OBSERVER TAP) round GridCell.outline_box(). It fades out
##                 round `keep_off`, a text in that corner (the "O2" tag), so
##                 it never lies under or over the text (phone audit
##                 2026-12-22, #5). Appended to a LineMesh: all the
##                 Observers' halos are one draw call.
##   solid_frame   the high-contrast frame: a dark backing line, the line on
##                 ring_points(), a dark gap and a second, thinner line
##                 inside it, which tells it from the keyboard cursor's ring
##                 where nothing glows. solid_frame_lines() is its plan
##                 (pure). One triangle list too.
##
## The caller picks the colour (a token, never a literal; no red) and decides
## whether a mark is drawn at all (LookLevel); nothing here reads a setting
## except the backing line's strength in high contrast, as the hint had it.
## Shapes carry the meaning, never colour alone. Nothing here moves by
## itself: tap_ring() draws the moment it is asked for.

const GameTypes := preload("res://src/systems/game_types.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## backing_color(): the alpha of a mark's line from which the dark under it is
## whole: just under the dimmest mark that stands still.
const BACKING_WHOLE_FROM: float = 0.32

## The tap ring's radius at its start and its end, as shares of a cell.
const TAP_RING_START: float = 0.16
const TAP_RING_END: float = 0.5
## The tap ring's centre dot, as a share of a cell.
const TAP_DOT: float = 0.12
## The tap ring's line, as a share of the cell: TAP_WIDTH_MOST px from a
## 60 px cell up, at least 1 px; its dark backing is twice as wide.
const TAP_WIDTH: float = 0.05
const TAP_WIDTH_MOST: float = 3.0

## add_halo(): how far (px) round a text its light takes to come back, how
## far off the text it is none, and the length of its pieces near the text.
const HALO_CLEAR: float = 6.0
const HALO_OFF: float = 1.5
const HALO_PIECE: float = 2.5

## THE TURN SIGN, in shares of the cell's shorter side from its middle: how far
## out the arc's own middle is, and its two ends (along its side, out); its
## line, and its head's length and width, each with a least size in px.
const TURN_MIDDLE: float = 0.36
const TURN_END: Vector2 = Vector2(0.32, 0.24)
const TURN_WIDTH: float = 0.05
const TURN_WIDTH_LEAST: float = 2.0
const TURN_HEAD: Vector2 = Vector2(0.17, 0.21)
const TURN_HEAD_LEAST: Vector2 = Vector2(4.2, 4.8)
const TURN_PIECES: int = 20
## The dark round both, in px: this share of the cell, between these.
const MARK_BACKING: float = 0.05
const MARK_BACKING_LEAST: float = 1.5
const MARK_BACKING_MOST: float = 2.5

## THE MOVE ARROW, in shares of a cell: its line and its head's length and
## width, each with a least size in px; the dark between it and the frame's
## line, held to these px; how much further out it may stand; and where its
## two ends may be, the tail (x) and the tip (y) so far back from the middles
## of their cells: its head then stands clear of a stream that crosses the new
## cell. The last pair starts it later, past a neighbour of the old cell, for a
## way that leaves it a cell long.
## Its line is asked for room every MOVE_PIECE px, with MOVE_AIR px round it;
## a stream whose end stands MOVE_CLEAR px off it or nearer crosses it.
const MOVE_WIDTH: float = 0.045
const MOVE_WIDTH_LEAST: float = 2.0
const MOVE_HEAD: float = 0.2
const MOVE_HEAD_LEAST: Vector2 = Vector2(7.0, 8.0)
const MOVE_GAP: float = 0.05
const MOVE_GAP_LEAST: float = 1.5
const MOVE_GAP_MOST: float = 3.5
const MOVE_OUT: Array[float] = [0.0, 0.08]
const MOVE_ENDS: Array[Vector2] = [Vector2(0.16, 0.16), Vector2(0.3, 0.3), Vector2(-0.25, 0.16)]
## A SLANTED WAY: how far aside its arrow may run, the middle first; how much
## later it may start (x) and sooner end (y), where a sign stands at a corner;
## and the least length of one: all in shares of a cell.
const MOVE_ASIDE: Array[float] = [0.0, 0.15, -0.15, 0.3, -0.3]
const MOVE_SHORT: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, 0.2), Vector2(0.2, 0.0), Vector2(0.2, 0.2)]
const MOVE_ASLANT_LEAST: float = 0.6
const MOVE_PIECE: float = 3.0
const MOVE_AIR: float = 1.0
const MOVE_CLEAR: float = 3.0
## THE MOVE ARROW: what _move_blocked() answers, the better place first.
const MOVE_FREE: int = 0
const MOVE_CROSSES: int = 1
const MOVE_HEAD_ON_A_LINE: int = 2
const MOVE_TAKEN: int = 3

## ONE OUTLINE A CELL: what outline_on() answers.
const OUTLINE_NONE: StringName = &""
const OUTLINE_FRAME: StringName = &"frame"
const OUTLINE_PIECE: StringName = &"piece"
const OUTLINE_CURSOR: StringName = &"cursor"
## outline_on(): "that mark is nowhere" (GameBoard.NO_CELL).
const NO_CELL: Vector2i = Vector2i(-1, -1)

## The lit frame: the dark between the glass edge and its line, as a share of
## the cell and at most, in px; how far its glow reaches out of the glass
## edge, as a share of the cell, held to these px; and how much of its
## strength is left a third of the way out (a glow falls fast, then slowly).
const LIT_FRAME_GAP: float = 0.02
const LIT_FRAME_GAP_MOST: float = 1.0
const LIT_GLOW_REACH: float = 0.2
const LIT_GLOW_LEAST: float = 5.0
const LIT_GLOW_MOST: float = 14.0
const LIT_GLOW_KNEE: float = 0.35
const LIT_GLOW_KNEE_SHARE: float = 0.45
## The solid frame: the inner line's width and the dark gap before it, as
## shares of the line's width (the inner line never thinner than 1.5 px).
const FRAME_INNER_SHARE: float = 0.5
const FRAME_GAP_SHARE: float = 0.75


## ONE OUTLINE A CELL (header): the outline `cell` shows when the now frame
## stands on `frame`, the current piece on `piece` and the cursor on
## `cursor` (each NO_CELL for nowhere).
static func outline_on(cell: Vector2i, frame: Vector2i, piece: Vector2i, cursor: Vector2i) -> StringName:
	if cell == NO_CELL:
		return OUTLINE_NONE
	if cell == frame:
		return OUTLINE_FRAME
	if cell == piece and frame == NO_CELL:
		return OUTLINE_PIECE
	return OUTLINE_CURSOR if cell == cursor else OUTLINE_NONE


## The dark under a mark's line: `strength` under one that stands, less while
## the mark comes or goes (`alpha`: its line's own), and none with it. Pure.
static func backing_color(strength: float, alpha: float) -> Color:
	return Color(UiStyle.color(&"bg.base"), strength * clampf(alpha / BACKING_WHOLE_FROM, 0.0, 1.0))


static func dashed_rect(canvas: CanvasItem, rect: Rect2, color: Color, width: float, cell_size: float) -> void:
	var dark: Color = backing_color(0.85 if ThemePalette.high_contrast() else 0.6, color.a)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var dash: float = maxf(5.0, cell_size * 0.12)
	for i: int in 4:
		canvas.draw_line(corners[i], corners[(i + 1) % 4], dark, width + 2.5)
		canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], color, width, dash)


## THE MOVE ARROW (header; pure) from the cell `from` to the cell `to` on
## cells of `cell` px, cell (0, 0) at the origin: its tail and its tip.
static func move_arrow(from: Vector2i, to: Vector2i, cell: float, reach: float, is_free: Callable, lines: Array[PackedVector2Array] = [], keep: PackedVector2Array = PackedVector2Array()) -> PackedVector2Array:
	if from == to or cell <= 0.0:
		return PackedVector2Array()
	if keep.size() == 2 and _move_blocked(keep, cell, is_free, lines) == MOVE_FREE:
		return keep
	if from.x != to.x and from.y != to.y:
		return _move_aslant(from, to, cell, reach, is_free, lines)
	var forward: Vector2 = Vector2(to - from).normalized()
	var side: Vector2 = Vector2.UP if from.y == to.y else Vector2.RIGHT if from.x == to.x else Vector2(forward.y, -forward.x)
	var middle: Vector2 = Vector2(0.5, 0.5)
	var best: PackedVector2Array = PackedVector2Array()
	var rank: int = MOVE_TAKEN
	for out: float in MOVE_OUT:
		for back: Vector2 in MOVE_ENDS:
			if Vector2(to - from).length() + back.x - back.y < 1.0 - 0.001:
				continue
			for beside: Vector2 in [side, -side]:
				var off: Vector2 = beside * (_move_off(cell, reach, beside) + out * cell)
				var line: PackedVector2Array = PackedVector2Array([
					(Vector2(from) + middle) * cell + off - forward * back.x * cell,
					(Vector2(to) + middle) * cell + off - forward * back.y * cell])
				if _move_head_on_frame(line, (Vector2(from) + middle) * cell, cell, reach):
					continue
				var blocked: int = _move_blocked(line, cell, is_free, lines)
				if blocked == MOVE_FREE:
					return line
				if blocked < rank:
					rank = blocked
					best = line
	return best


## THE MOVE ARROW of A SLANTED WAY (header).
static func _move_aslant(from: Vector2i, to: Vector2i, cell: float, reach: float, is_free: Callable, lines: Array[PackedVector2Array]) -> PackedVector2Array:
	var forward: Vector2 = Vector2(to - from).normalized()
	var start: Vector2 = (Vector2(from) + Vector2(0.5, 0.5)) * cell
	var goal: Vector2 = (Vector2(to) + Vector2(0.5, 0.5)) * cell
	var gap: float = clampf(cell * MOVE_GAP, MOVE_GAP_LEAST, MOVE_GAP_MOST)
	var best: PackedVector2Array = PackedVector2Array()
	var rank: int = MOVE_TAKEN
	for short: Vector2 in MOVE_SHORT:
		for share: float in MOVE_ASIDE:
			var off: Vector2 = forward.orthogonal() * share * cell
			var line: PackedVector2Array = PackedVector2Array([
				start + off + forward * (_way_out(off, forward, reach + gap + move_width(cell) * 0.5, cell * GridCell.GLASS_RADIUS) + short.x * cell),
				goal + off - forward * (_way_out(off, -forward, cell * 0.5 + MOVE_AIR, 0.0) + short.y * cell)])
			if (line[1] - line[0]).dot(forward) < cell * MOVE_ASLANT_LEAST:
				continue
			var blocked: int = _move_blocked(line, cell, is_free, lines)
			if blocked == MOVE_FREE:
				return line
			if blocked < rank:
				rank = blocked
				best = line
	return best


## How far the point `at` in a square of `half` px to each side of its middle,
## with corners of `radius` px, is from the square's edge, going `forward`
## (aslant).
static func _way_out(at: Vector2, forward: Vector2, half: float, radius: float) -> float:
	var outside: float = minf((half - at.x * signf(forward.x)) / absf(forward.x), (half - at.y * signf(forward.y)) / absf(forward.y))
	var inside: float = maxf(0.0, outside - radius)
	for i: int in 8 if radius > 0.0 else 0:
		var between: float = (inside + outside) * 0.5
		if ((at + forward * between).abs() - Vector2(half - radius, half - radius)).max(Vector2.ZERO).length() < radius:
			inside = between
		else:
			outside = between
	return outside


## THE MOVE ARROW: how far (px) its middle line runs from the line between the
## middles of its cells, on the side `beside`: off a rounded frame that
## reaches `reach` px from the middle of the old cell.
static func _move_off(cell: float, reach: float, beside: Vector2) -> float:
	var wide: float = absf(beside.x) + absf(beside.y)
	var round_by: float = cell * GridCell.GLASS_RADIUS
	return (reach - round_by) * wide + round_by + clampf(cell * MOVE_GAP, MOVE_GAP_LEAST, MOVE_GAP_MOST) + move_width(cell) * 0.5


## THE MOVE ARROW: whether the head of `line` touches the frame round the old
## cell, whose middle is `at`: on a small cell its wings are wider than the
## dark beside the frame.
static func _move_head_on_frame(line: PackedVector2Array, at: Vector2, cell: float, reach: float) -> bool:
	var round_by: float = cell * GridCell.GLASS_RADIUS
	var middle: Vector2 = Vector2(1.0, 1.0) * (reach - round_by)
	for point: Vector2 in move_arrow_head(line, cell):
		if ((point - at).abs() - middle).max(Vector2.ZERO).length() < round_by + 0.5:
			return true
	return false


## THE MOVE ARROW: whether `line` may stand there: MOVE_FREE, MOVE_TAKEN, or
## that a stream crosses it, its shaft alone (MOVE_CROSSES) or its head too
## (MOVE_HEAD_ON_A_LINE).
static func _move_blocked(line: PackedVector2Array, cell: float, is_free: Callable, lines: Array[PackedVector2Array]) -> int:
	for box: Rect2 in move_arrow_boxes(line, cell):
		if not bool(is_free.call(box)):
			return MOVE_TAKEN
	var forward: Vector2 = (line[1] - line[0]).normalized()
	var head: PackedVector2Array = move_arrow_head(line, cell)
	var found: int = MOVE_FREE
	for stream: PackedVector2Array in lines:
		if stream.size() != 2 or stream[0] == stream[1]:
			continue
		if absf((stream[1] - stream[0]).normalized().dot(forward)) > 0.9:
			var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(stream[0], stream[1], line[0], line[1])
			if near[0].distance_to(near[1]) < head[1].distance_to(head[2]) * 0.5 + MOVE_AIR:
				return MOVE_TAKEN
		else:
			var shaft: PackedVector2Array = Geometry2D.get_closest_points_between_segments(stream[0], stream[1], line[0], line[1])
			if shaft[0].distance_to(shaft[1]) < move_width(cell) * 0.5 + MOVE_CLEAR:
				found = maxi(found, MOVE_CROSSES)
			for i: int in 3:
				var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(stream[0], stream[1], head[i], head[(i + 1) % 3])
				if near[0].distance_to(near[1]) < MOVE_AIR + 0.5:
					found = MOVE_HEAD_ON_A_LINE
	return found


## THE MOVE ARROW: its line in a cell of `cell` px.
static func move_width(cell: float) -> float:
	return maxf(MOVE_WIDTH_LEAST, cell * MOVE_WIDTH)


## THE MOVE ARROW: the head of the arrow `line`: its tip, then the two corners
## of its base.
static func move_arrow_head(line: PackedVector2Array, cell: float) -> PackedVector2Array:
	if line.size() != 2:
		return PackedVector2Array()
	var size: Vector2 = (Vector2(MOVE_HEAD, MOVE_HEAD) * cell).max(MOVE_HEAD_LEAST)
	var forward: Vector2 = (line[1] - line[0]).normalized()
	var foot: Vector2 = line[1] - forward * size.x
	var wing: Vector2 = forward.orthogonal() * size.y * 0.5
	return PackedVector2Array([line[1], foot + wing, foot - wing])


## THE MOVE ARROW: the arrow `line` in small boxes, MOVE_AIR px round what is
## drawn: along its shaft, then its head from the tip back.
static func move_arrow_boxes(line: PackedVector2Array, cell: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if line.size() != 2:
		return out
	var pieces: int = maxi(1, ceili(line[0].distance_to(line[1]) / MOVE_PIECE))
	for i: int in pieces + 1:
		out.append(Rect2(line[0].lerp(line[1], float(i) / float(pieces)), Vector2.ZERO).grow(move_width(cell) * 0.5 + MOVE_AIR))
	var head: PackedVector2Array = move_arrow_head(line, cell)
	for i: int in 5:
		var share: float = float(i) / 4.0
		out.append(Rect2(head[0].lerp(head[1], share), Vector2.ZERO).expand(head[0].lerp(head[2], share)).grow(MOVE_AIR))
	return out


## THE MOVE ARROW `line` (move_arrow()) on `canvas`: one command.
static func draw_move_arrow(canvas: CanvasItem, line: PackedVector2Array, cell: float, color: Color) -> void:
	if line.size() != 2 or color.a <= 0.0:
		return
	var head: PackedVector2Array = move_arrow_head(line, cell)
	var foot: Vector2 = (head[1] + head[2]) * 0.5
	var shaft: PackedVector2Array = PackedVector2Array([line[0], foot.lerp(line[1], 0.25)])
	var width: float = move_width(cell)
	var around: float = _mark_backing(cell)
	var dark: Color = backing_color(0.85, color.a)
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	mesh.line(shaft, dark, width + around)
	mesh.line(_closed(head), dark, around)
	mesh.shape(head, dark)
	mesh.line(shaft, color, width)
	mesh.shape(head, color)
	mesh.draw(canvas)


## THE TURN SIGN (header; pure) for a piece that faces `have` in the cell
## `rect` and must face `want` (Vector2i.ZERO: not said): {line: the arc, up
## into its head; head: the tip, then the two corners of its base; width: the
## line's, px}. {} for an empty rect.
static func turn_sign(rect: Rect2, have: Vector2i, want: Vector2i) -> Dictionary:
	var extent: float = minf(rect.size.x, rect.size.y)
	if extent <= 0.0:
		return {}
	var over: Vector2i = GameTypes.rotate_cw(have if have != Vector2i.ZERO else Vector2i.UP)
	var out: Vector2 = Vector2(-over if want == over else over)
	var along: Vector2 = Vector2(-out.y, out.x)
	# The circle through the arc's middle and its two ends.
	var rise: float = TURN_MIDDLE - TURN_END.y
	var radius: float = (TURN_END.x * TURN_END.x + rise * rise) / (2.0 * rise)
	var half: float = asin(TURN_END.x / radius)
	var center: Vector2 = rect.get_center()
	var at: Callable = func(angle: float) -> Vector2:
		return center + (along * sin(angle) * radius + out * (TURN_MIDDLE - radius + cos(angle) * radius)) * extent
	var size: Vector2 = (TURN_HEAD * extent).max(TURN_HEAD_LEAST)
	var base: float = half - size.x / (radius * extent)
	var tip: Vector2 = at.call(half)
	var foot: Vector2 = at.call(base)
	var wing: Vector2 = (tip - foot).normalized().orthogonal() * size.y * 0.5
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in TURN_PIECES + 1:
		line.append(at.call(lerpf(-half, lerpf(base, half, 0.25), float(i) / float(TURN_PIECES))))
	return {"line": line, "head": PackedVector2Array([tip, foot + wing, foot - wing]), "width": maxf(TURN_WIDTH_LEAST, extent * TURN_WIDTH)}


## THE HEAD TO COME (header; pure) in the cell `rect`: the tip, then the two
## corners of its base.
static func wanted_head(rect: Rect2, dir: Vector2i) -> PackedVector2Array:
	return OperatorView.outlined_head(rect, dir)


## The line of the head to come in a cell of `cell` px.
static func wanted_width(cell: float) -> float:
	return OperatorView.outlined_width(cell)


static func _mark_backing(cell: float) -> float:
	return clampf(cell * MARK_BACKING, MARK_BACKING_LEAST, MARK_BACKING_MOST)


## THE TURN SIGN on `canvas`, on its dark backing: one command.
static func turn_glyph(canvas: CanvasItem, rect: Rect2, have: Vector2i, want: Vector2i, color: Color) -> void:
	var plan: Dictionary = turn_sign(rect, have, want)
	if plan.is_empty():
		return
	var head: PackedVector2Array = plan["head"]
	var width: float = plan["width"]
	var around: float = _mark_backing(minf(rect.size.x, rect.size.y))
	var dark: Color = backing_color(0.85, color.a)
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	mesh.line(plan["line"], dark, width + around)
	mesh.line(_closed(head), dark, around)
	mesh.shape(head, dark)
	mesh.line(plan["line"], color, width)
	mesh.shape(head, color)
	mesh.draw(canvas)


## THE HEAD TO COME on `canvas`: its outline, dark inside and round it. One
## command.
static func draw_wanted_head(canvas: CanvasItem, rect: Rect2, dir: Vector2i, color: Color) -> void:
	var head: PackedVector2Array = wanted_head(rect, dir)
	if head.is_empty():
		return
	var extent: float = minf(rect.size.x, rect.size.y)
	var dark: Color = backing_color(0.85, color.a)
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	mesh.shape(head, dark)
	mesh.line(_closed(head), dark, wanted_width(extent) + _mark_backing(extent))
	mesh.line(_closed(head), color, wanted_width(extent))
	mesh.draw(canvas)


static func _closed(outline: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = outline.duplicate()
	out.append(outline[0])
	return out


## The tap ring's radius for a cell of `cell` pixels at age `t` (0..1).
static func tap_ring_radius(cell: float, t: float) -> float:
	return cell * lerpf(TAP_RING_START, TAP_RING_END, clampf(t, 0.0, 1.0))


## The tap ring's alpha at age `t` (0..1): full at the tap, gone at the end.
static func tap_ring_alpha(t: float) -> float:
	var held: float = clampf(t, 0.0, 1.0)
	return 1.0 - held * held


## The tap ring's line in a cell of `cell` pixels.
static func tap_ring_width(cell: float) -> float:
	return clampf(cell * TAP_WIDTH, 1.0, TAP_WIDTH_MOST)


## The tutorial stage's tap ring at `center`: a dot that fades and a ring
## that grows while it fades. `t` is the tap's age, 0..1.
static func tap_ring(canvas: CanvasItem, center: Vector2, cell: float, t: float) -> void:
	var held: float = clampf(t, 0.0, 1.0)
	var ring: Color = ThemePalette.focus()
	var radius: float = tap_ring_radius(cell, held)
	var width: float = tap_ring_width(cell)
	canvas.draw_circle(center, cell * TAP_DOT, Color(ring.r, ring.g, ring.b, 0.9 * (1.0 - held)))
	canvas.draw_arc(center, radius, 0.0, TAU, 32, Color(UiStyle.color(&"bg.base"), 0.7 * (1.0 - held)), width * 2.0, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 32, Color(ring.r, ring.g, ring.b, tap_ring_alpha(held)), width, true)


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


## How far (px) the lit frame's glow reaches out of the glass edge of a cell
## of `cell` px.
static func lit_glow_reach(cell: float) -> float:
	return clampf(cell * LIT_GLOW_REACH, LIT_GLOW_LEAST, LIT_GLOW_MOST)


## How far (px) the middle of the lit frame's line of `width` px stands off
## the glass edge of a cell of `cell` px.
static func _lit_frame_off(cell: float, width: float) -> float:
	return minf(cell * LIT_FRAME_GAP, LIT_FRAME_GAP_MOST) + width * 0.5


## The lit frame's line (its middle, closed) round the glass of the cell in
## `cell_rect`. Pure.
static func lit_frame_points(cell_rect: Rect2, width: float) -> PackedVector2Array:
	var extent: float = minf(cell_rect.size.x, cell_rect.size.y)
	var glass: Rect2 = GridCell.glass_rect(cell_rect.size)
	glass.position += cell_rect.position
	var off: float = _lit_frame_off(extent, width)
	var points: PackedVector2Array = GridCell.rounded_points(glass.grow(off), extent * GridCell.GLASS_RADIUS + off)
	if not points.is_empty():
		points.append(points[0])
	return points


## How far (px) from the middle of a cell of `cell` px its lit frame's line of
## `width` px reaches: a stream stops outside it.
static func lit_frame_reach(cell: float, width: float) -> float:
	return cell * (0.5 - GridCell.GLASS_INSET) + _lit_frame_off(cell, width) + width * 0.5


## The lit frame of the cell in `cell_rect` as one triangle list (pure): the
## glow band round the glass (`glow`: its alpha share at the line's inner
## edge), then the one closed line of `width` px (lit_frame_points()), both
## in `color` (its alpha is the frame's strength).
static func lit_frame_mesh(cell_rect: Rect2, width: float, color: Color, glow: float, feather: float = LineMesh.FEATHER) -> LineMesh:
	var mesh: LineMesh = LineMesh.new(feather)
	var ring: PackedVector2Array = lit_frame_points(cell_rect, width)
	if ring.size() < 4 or color.a <= 0.0:
		return mesh
	if glow > 0.0:
		var extent: float = minf(cell_rect.size.x, cell_rect.size.y)
		var glass: Rect2 = GridCell.glass_rect(cell_rect.size)
		glass.position += cell_rect.position
		var near: float = _lit_frame_off(extent, width) - width * 0.5
		var reach: float = lit_glow_reach(extent)
		var steps: Array[Vector2] = [Vector2(near / reach, 1.0), Vector2(LIT_GLOW_KNEE, LIT_GLOW_KNEE_SHARE), Vector2(1.0, 0.0)]
		for i: int in steps.size() - 1:
			_glow_band(mesh, glass, extent * GridCell.GLASS_RADIUS, reach * steps[i].x, reach * steps[i + 1].x,
				Color(color, color.a * glow * steps[i].y), Color(color, color.a * glow * steps[i + 1].y))
	mesh.line(ring, color, width)
	return mesh


## One band of the glow round `glass` (corners of `radius` px): from `near` px
## out of its edge in the colour `inner` to `far` px out in `outer`.
static func _glow_band(mesh: LineMesh, glass: Rect2, radius: float, near: float, far: float, inner: Color, outer: Color) -> void:
	var a: PackedVector2Array = GridCell.rounded_points(glass.grow(near), radius + near)
	var b: PackedVector2Array = GridCell.rounded_points(glass.grow(far), radius + far)
	var count: int = mini(a.size(), b.size())
	for i: int in count:
		var j: int = (i + 1) % count
		mesh.points.append_array([a[i], a[j], b[j], a[i], b[j], b[i]])
		mesh.colors.append_array([inner, inner, outer, inner, outer, outer])


## The lit frame (lit_frame_mesh()) on `canvas`: one command.
static func lit_frame(canvas: CanvasItem, cell_rect: Rect2, width: float, color: Color, glow: float = 0.0) -> void:
	lit_frame_mesh(cell_rect, width, color, glow, LineMesh.feather_for(canvas)).draw(canvas)


## A halo round the rounded box `box` (corners of `radius` px), appended to
## `mesh`: `color` at its edge, nothing `width` px out, nothing on the box.
## Round `keep_off` (no area: none) it fades out: no light within HALO_OFF px
## of it, whole again HALO_CLEAR px further away.
static func add_halo(mesh: LineMesh, box: Rect2, radius: float, width: float, color: Color, keep_off: Rect2 = Rect2()) -> void:
	if not box.has_area() or width <= 0.0 or color.a <= 0.0:
		return
	var held: bool = keep_off.has_area()
	var edge: PackedVector2Array = GridCell.rounded_points(box, radius)
	var far: PackedVector2Array = GridCell.rounded_points(box.grow(width), radius + width)
	var inner: PackedVector2Array = PackedVector2Array()
	var outer: PackedVector2Array = PackedVector2Array()
	var reach: float = width + HALO_OFF + HALO_CLEAR
	for i: int in edge.size():
		var j: int = (i + 1) % edge.size()
		inner.append(edge[i])
		outer.append(far[i])
		var pieces: int = 1
		if held and keep_off.grow(reach).intersects(Rect2(edge[i], Vector2.ZERO).expand(edge[j]).grow(0.01)):
			pieces = clampi(ceili(maxf(edge[i].distance_to(edge[j]), far[i].distance_to(far[j])) / HALO_PIECE), 1, 64)
		for piece: int in range(1, pieces):
			var share: float = float(piece) / float(pieces)
			inner.append(edge[i].lerp(edge[j], share))
			outer.append(far[i].lerp(far[j], share))
	var steps: int = clampi(ceili(width / HALO_PIECE), 1, 8) if held else 1
	var count: int = inner.size()
	var near_points: PackedVector2Array = inner
	var near_tints: PackedColorArray = _halo_tints(inner, 0.0, color, keep_off)
	for step: int in range(1, steps + 1):
		var share: float = float(step) / float(steps)
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in count:
			points.append(inner[i].lerp(outer[i], share))
		var tints: PackedColorArray = _halo_tints(points, share, color, keep_off)
		for i: int in count:
			var j: int = (i + 1) % count
			if near_tints[i].a + near_tints[j].a + tints[i].a + tints[j].a <= 0.0:
				continue
			mesh.points.append_array([points[i], points[j], near_points[j], points[i], near_points[j], near_points[i]])
			mesh.colors.append_array([tints[i], tints[j], near_tints[j], tints[i], near_tints[j], near_tints[i]])
		near_points = points
		near_tints = tints


## The light of add_halo() at `points`, `share` (0..1) of its width out.
static func _halo_tints(points: PackedVector2Array, share: float, color: Color, keep_off: Rect2) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	for point: Vector2 in points:
		var alpha: float = color.a * (1.0 - share)
		if keep_off.has_area():
			var off: float = point.distance_to(point.clamp(keep_off.position, keep_off.end))
			alpha *= smoothstep(HALO_OFF, HALO_OFF + HALO_CLEAR, off)
		out.append(Color(color, alpha))
	return out


## The lines of solid_frame() in drawing order (pure): each {part: &"backing"
## / &"line" / &"gap" / &"inner", width: float, inset: float (px in from the
## glass edge, ring_points()), alpha: float (a share of the caller's colour
## alpha; the backing and the gap are bg.base)}.
static func solid_frame_lines(width: float) -> Array[Dictionary]:
	var w: float = maxf(1.0, width)
	var gap: float = maxf(1.0, w * FRAME_GAP_SHARE)
	var inner: float = maxf(1.5, w * FRAME_INNER_SHARE)
	var lines: Array[Dictionary] = []
	lines.append({"part": &"backing", "width": w * 2.0, "inset": -w * 0.5, "alpha": 0.7})
	lines.append({"part": &"line", "width": w, "inset": 0.0, "alpha": 1.0})
	lines.append({"part": &"gap", "width": gap, "inset": w, "alpha": 1.0})
	lines.append({"part": &"inner", "width": inner, "inset": w + gap, "alpha": 1.0})
	return lines


## The high-contrast frame inside the glass square of `cell_rect`
## (solid_frame_lines()): `color` for its two lines (its alpha is the frame's
## strength). One command.
static func solid_frame(canvas: CanvasItem, cell_rect: Rect2, width: float, color: Color) -> void:
	if color.a <= 0.0:
		return
	var dark: Color = UiStyle.color(&"bg.base")
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	for line: Dictionary in solid_frame_lines(width):
		var part: StringName = line["part"]
		var w: float = line["width"]
		var points: PackedVector2Array = ring_points(cell_rect, w, float(line["inset"]))
		if points.size() < 3:
			continue
		var share: float = float(line["alpha"]) * color.a
		mesh.line(points, Color(dark, share) if part == &"backing" or part == &"gap" else Color(color, share), w)
	mesh.draw(canvas)
