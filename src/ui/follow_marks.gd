extends RefCounted
## FollowMarks: the painter of the follow-me demo (spec 15.30 as amended
## 2026-12-11 and 2026-12-12). Static functions
## only, no state and no clock: the board owns the demo (its FOLLOW block),
## src/systems/follow_plan.gd (FollowPlan) says WHAT to show, and this
## script draws it on the canvas it is given, in that canvas's coordinates.
##
##     const FollowMarks := preload("res://src/ui/follow_marks.gd")
##     # In GameBoard._draw_overlay(), first, under the placement ghost and
##     # the cursor ring (cells map as _cell_rect(): pos * cell size):
##     var form: StringName = LookLevel.follow_ghost(level_now)
##     if playing:
##         FollowMarks.draw_pose(layer, FollowPlan.pose_at(steps, time), steps, _cell_size, form, ghost_cell, place_facing(), Vector2.ZERO, marks, move_arrow_at)
##     else:
##         FollowMarks.draw_still(layer, marks, _cell_size, form, ghost_cell, place_facing(), frame_state, Vector2.ZERO, FollowPlan.STILL_ALPHA, move_arrow_at)
##
## `cell` is the cell size in pixels and `origin` the pixel of cell (0, 0)
## (cell_rect(), the board's own mapping). `form` is LookLevel.follow_ghost():
## GHOST_GLASS or GHOST_OUTLINE. Whether anything is drawn at all, and
## whether it moves, is the board's question to LookLevel
## (follow_motion()); nothing here reads a setting.
##
## THE STILL PICTURE: draw_still(canvas, marks, ...) draws FollowPlan.marks()
## at FollowPlan.STILL_ALPHA. What a mark is made of is mark_parts() (pure):
##   STATE_EMPTY  a ghost pill of the wanted operator with the target chevron
##                (PART_PILL), alone. ONE ARROW (phone audit 2026-12-22, F3):
##                that chevron is the cell's only arrow; until then a facing
##                tick stood beside it and the two read as a double arrow.
##                ONE MOVE AT A TIME (second phone round, r17_32-08): only the
##                NEXT step, the one whose cell has the now frame, says more
##                when its operator comes from another cell (`from` != `pos`,
##                a move): a dashed edge round the cell it goes to
##                (PART_EDGE) and THE MOVE ARROW beside the pieces
##                (PART_ARROW). Until then every move had an arrow and every
##                target an edge, and nobody could tell which ghost belonged
##                to the framed operator.
##   STATE_TURN   the turn sign beside the piece (PART_GLYPH) and the head to
##                come on the cell's own edge (PART_WANTED: the way it must
##                face), an outline: the filled head is the piece's own. No
##                pill, the real piece is there and still faces another way.
##                Both show in the now frame too, there as clear as the frame
##                (FRAMED_LINE_ALPHA; second phone round, r17_32-02).
##   STATE_EXTRA  a dim dashed edge (PART_DIM_EDGE): the operator there is
##                not wanted, the demo removes it (FollowPlan.KIND_REMOVE).
##   THE SWAP CELL: a STATE_EMPTY mark that `waits` (FollowPlan MARKS: the
##                cell still holds an operator of another type that leaves
##                first) has no parts. Its cell shows only that operator
##                leaving (its extra mark, or the now frame of its
##                move), and the wanted operator's pill comes
##                once the cell is empty, so "remove it first" is the one
##                thing the cell says (2026-12-12: the place mark used to be
##                drawn over the operator that had to go).
## THE MOVE ARROW is BoardMarks.move_arrow(), the one the hint and the lesson
## card draw too. Where it stands depends on everything else on the board, so
## the board says it: `arrow_of` (from: Vector2i, to: Vector2i) ->
## PackedVector2Array (GameBoard.move_arrow_at()), empty where no side is
## free: then the frame and the ghost say it.
## ONE FRAME A CELL: on the cell of the "now" frame (`frame_cell`, THE NOW
## FRAME below) an operator that goes has no dim edge of its own
## (PART_DIM_EDGE): the frame is that cell's edge. The ghost pill of the framed
## step, in the frame or where the framed operator goes, is the piece to set
## down now, so it is drawn clearly (framed_pill_alpha(), up to
## FRAMED_PILL_ALPHA; phone audit F3) while the later steps' ghosts keep the
## still strength. The hand-over is eased, never cut, both ways: while the
## frame rises on a cell (or, after a glide, settles there) what it replaces
## falls and its ghost rises over the same UiStyle.LIGHT_EASE_MIN, and on the
## cell the frame has left they go back the same way (framed_share(),
## frame_edge_share(), pure); a move's edge and arrow come and go with it too
## (next_share(), pure), so no light of the demo falls from whole to nothing
## in one frame (2026-12-12 review).
## ONE PILL, ONE CHEVRON: where the board's own placement ghost sits on an
## empty target cell (`ghost_cell`), the follow pill is left out and the
## cell shows, unless the ghost already faces the wanted way,
## the turn sign and the head to come (`ghost_dir`; Vector2i.ZERO = not known,
## which reads as a turn).
##
## THE PLAYED PICTURE: draw_pose(canvas, pose, steps, ...) draws one
## FollowPlan.pose_at(steps, t). `steps` are the same steps the pose was
## made from.
##   - Every finished step (pose.done_steps) is drawn as the still mark it
##     leaves (mark_of_step()) at pose.alpha. What it had besides while it
##     played (its cells' dashed edges, a move's arrow) falls while the next
##     step's ghost comes up, the last step's over the settle, and over the
##     settle too the first step's come back when it is a move, the still
##     picture's next step (played_share(), pure). A finished REMOVE leaves
##     nothing (the cell it emptied is either empty in the picture or the
##     target of a later step's mark). THE HAND-OVER: when the board's live
##     marks are given (`still`), the settle also eases the picture onto
##     them: a finished step whose mark is not among the still picture's
##     drawn marks (a place on a swap cell, whose still mark waits) fades
##     out with settle_share(), and a drawn still mark that no finished step
##     leaves (the extra mark of a removal, the operator being still there)
##     fades in, so the end of the demo never cuts a mark. A finished TURN also keeps its
##     ghost pill on the real operator, and that pill fades out over the
##     settle (settle_share()), so the picture arrives on the still one
##     with no cut. `ghost_cell` applies to the finished steps.
##   - The step being played (pose.ghost not empty) shows played_parts()
##     without the pill at the ghost's own strength (its cell's dashed edge,
##     for a move also a dim one on the cell it left, PART_SOURCE, and the
##     arrow: they ease in with the ghost and stay through the taps),
##     then the ghost pill at pose.ghost.at (fractional while it slides)
##     facing pose.ghost.dir, over it the turn sign (whole also once the
##     ghost has turned; the ghost's own head covers the head to come then),
##     then the tap ring of pose.tap
##     (BoardMarks.tap_ring()), one per tap of THE TAP CYCLE
##     (FollowPlan's header). pose.arrow is not read: the step's kind says
##     the same and lasts longer. A turn through up fades its ghost (and its
##     mark with it) after the tap on up, shows the next tap's ring on the
##     empty cell (pose.ghost empty, so nothing else of the step is drawn)
##     and eases the ghost in again facing right.
##   - A REMOVE being played: its extra mark (the dim edge) and the ghost
##     pill over the real operator at the ghost's strength, and a tap ring
##     for each tap until the cell is empty (the gesture the player makes:
##     turns, then the tap on up); after the last one the ghost fades out
##     with its mark. Under reduced motion there is no pose: the still
##     picture's extra mark says it.
##   - A pose that is `done` draws every step as its still mark; the board
##     then usually switches to draw_still() with the live marks, which is
##     the same picture.
##
## THE PATH UNDER A DEMO (pose_cells(), pure; phone audit 2026-12-22): the
## path preview is not drawn through a ghost, as it is not through a piece.
## While the animation plays it opens in a cell only once the ghost of its
## step has come up there: a hole with nothing in it reads as a broken path.
## A lost stream's cross goes earlier, as soon as the cell's mark begins to
## show (marked_cells(), pure), so that no edge is ever drawn over it.
##
## THE NOW FRAME (2026-12-12): the cell the guide line calls "the framed
## cell" (GameBoard.follow_frame_cell(): the next step's cell, a move's
## source) gets a SOLID rounded frame of its own, drawn whatever has the
## focus: draw_frame(canvas, state, cell, form, cursor_width, reduced).
## The board draws it at the end of its path layer, under the operator
## pills, so a pill on the framed cell (and its facing chevron) is always
## whole over it. In the glass form it is ONE THIN LINE of light.solus
## (frame_width(): FRAME_WIDTH_SHARE of the cell, 2 to 3 px) in the gutter
## round the cell's glass, with a soft glow OUTSIDE it
## (BoardMarks.lit_frame(); frame_glow(): none under reduced motion), and
## nothing dark or lit inside it, so the ghost in it is what the eye lands
## on (phone audit 2026-12-22, F3: on a phone the old frame, twice the
## cursor's width with a dark band inside, was a pale block that hid the
## piece). In the outline form (high contrast) it keeps its strong
## focus.ring line with a second, inner line (frame_inner(),
## BoardMarks.solid_frame()). The keyboard cursor's ring is not drawn on the
## same cell (GameBoard, ONE OUTLINE). The later steps' marks are dashed and
## at STILL_ALPHA: only the next step is solid and lit. No red.
## Its motion is step_frame() (pure; the board calls it every frame with
## the cell it wants, NO_CELL for none): from nothing it rises over
## UiStyle.LIGHT_EASE_MIN (frame_rise()); to another cell it glides at full
## strength over FRAME_GLIDE_SEC (under reduced motion it jumps: still);
## when the guide ends (the board is the stored wave, a pulse, a hint, the
## demo not active) it leaves at once with the marks it belongs to, a
## pointer mark like the cursor ring (the stated exception to the light
## rule, as the tap ring is), so it is never drawn on a ready board.
##
## A GHOST'S HEAD (OperatorView, A GHOST): in the still picture an outline, for
## a piece that is not there yet. The ghost being played stands for the piece,
## so its head is full; a finished step's goes over to the outline with the
## settle.
##
## THE FORMS. GHOST_GLASS: the pill is OperatorView.draw_operator() at the
## given strength, the ghost being played stronger (PLAYED_PILL_ALPHA at
## PLAY_ALPHA, so the piece reads while it moves), and every line is
## light.solus (the guide's colour, so the marks do not read as the
## accent-coloured hint), a little stronger than a still pill (LINE_GAIN). GHOST_OUTLINE (high contrast): every line is
## focus.ring at full strength and the cursor ring's high-contrast width,
## and the pill is drawn at OUTLINE_PILL_ALPHA with its outline in
## focus.ring over it. Both still ease in from nothing (line_alpha(),
## pill_alpha()). No red, no drawn text: shapes carry the meaning, and the
## words are the board's cell notes and announcement.
##
## THE LIGHT RULE (spec 15.30 as amended: nothing of the demo rises from
## nothing to whole in less than UiStyle.LIGHT_EASE_MIN). The ghost being
## played is drawn at its own strength, which FollowPlan eases from nothing
## to PLAY_ALPHA over APPEAR_SEC; line_alpha() and pill_alpha() take
## `played` for it, and in the outline form such a ghost is whole only at
## PLAY_ALPHA, the end of its appear (a still picture is whole from
## STILL_ALPHA up, so the settle does not dim an outline). The unit test
## measures the rise of both forms over the real timeline. The one stated
## exception is the tap ring (BoardMarks.tap_ring()): a pointer mark, not a
## light, as the cursor ring is. No red: a removal is the dim edge and the
## tap rings, never a cross or a warning.

const BoardMarks := preload("res://src/ui/board_marks.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## "No placement ghost on the board" (GameBoard.NO_CELL).
const NO_CELL: Vector2i = Vector2i(-1, -1)

## The parts a mark can be made of (mark_parts()).
const PART_EDGE: StringName = &"edge"
const PART_DIM_EDGE: StringName = &"dim_edge"
const PART_SOURCE: StringName = &"source"
const PART_ARROW: StringName = &"arrow"
const PART_PILL: StringName = &"pill"
const PART_WANTED: StringName = &"wanted"
const PART_GLYPH: StringName = &"glyph"
const PARTS: Array[StringName] = [PART_EDGE, PART_DIM_EDGE, PART_SOURCE, PART_ARROW, PART_PILL, PART_WANTED, PART_GLYPH]

## Glass form: a line is this much stronger than the pill beside it.
const LINE_GAIN: float = 1.5
## Glass form: the line width in pixels.
const GLASS_LINE_WIDTH: float = 2.0
## A dim edge (an extra, a move's source) against a full one, glass form.
const DIM_SHARE: float = 0.6
## Outline form: the pill's strength under its outline.
const OUTLINE_PILL_ALPHA: float = 0.6
## Glass form: the ghost pill at PLAY_ALPHA (played, or just played), and in
## the now frame. Clear at a glance, and still no placed piece.
const PLAYED_PILL_ALPHA: float = 0.85
const FRAMED_PILL_ALPHA: float = 0.8
## Glass form: the turn sign and the head to come in the now frame.
const FRAMED_LINE_ALPHA: float = 0.95
## How far a dashed edge sits inside its cell, and a dim one, in pixels (the
## hint's own insets).
const EDGE_INSET: float = 3.0
const DIM_EDGE_INSET: float = 6.0
## THE PATH UNDER A DEMO: the share of its strength from which a ghost coming
## up takes the path's place.
const COVER_FROM: float = 0.5
## THE NOW FRAME: seconds of a glide to the next cell; the widest and the
## thinnest line of the glass form in px, and between them its share of the
## cell; the outline form's line as a
## share of the cell and its least; the alpha share of the glow at the line.
const FRAME_GLIDE_SEC: float = 0.2
const FRAME_WIDTH_MOST: float = 3.0
const FRAME_WIDTH_LEAST: float = 2.0
const FRAME_WIDTH_SHARE: float = 0.06
const FRAME_OUTLINE_SHARE: float = 0.08
const FRAME_OUTLINE_LEAST: float = 2.0
const FRAME_GLOW: float = 0.4


# ----------------------------------------------------------------------------
# The pure rules
# ----------------------------------------------------------------------------

## The rect of the cell at `at` (in cells; fractional while a ghost slides)
## for cells of `cell` pixels, cell (0, 0) at `origin`.
static func cell_rect(at: Vector2, cell: float, origin: Vector2 = Vector2.ZERO) -> Rect2:
	return Rect2(origin + at * cell, Vector2(cell, cell))


## What the mark `mark` (FollowPlan.marks()) is made of, in drawing order
## (THE STILL PICTURE and ONE PILL, ONE CHEVRON in the header). `ghost_cell`:
## the cell of the board's own placement ghost, `ghost_dir` its facing.
## `frame_cell`: the cell of the now frame (ONE MOVE AT A TIME, ONE FRAME A
## CELL), NO_CELL for none.
static func mark_parts(mark: Dictionary, ghost_cell: Vector2i = NO_CELL, ghost_dir: Vector2i = Vector2i.ZERO, frame_cell: Vector2i = NO_CELL) -> Array[StringName]:
	var parts: Array[StringName] = []
	var state: StringName = StringName(mark.get("state", &""))
	var pos: Vector2i = mark.get("pos", NO_CELL)
	var from: Vector2i = mark.get("from", pos)
	if int(mark.get("waits", -1)) >= 0:
		return parts  # THE SWAP CELL: the operator there leaves first
	var next: bool = frame_cell != NO_CELL and from == frame_cell
	if state == FollowPlan.STATE_EXTRA:
		if not next:
			parts.append(PART_DIM_EDGE)
	elif state == FollowPlan.STATE_TURN:
		parts.append(PART_WANTED)
		parts.append(PART_GLYPH)
	elif state == FollowPlan.STATE_EMPTY:
		if next and from != pos:
			parts.append(PART_EDGE)
		if ghost_cell == pos and pos != NO_CELL:
			if ghost_dir != mark.get("dir", Vector2i.ZERO):
				parts.append(PART_WANTED)
				parts.append(PART_GLYPH)
		else:
			parts.append(PART_PILL)
		if next and from != pos:
			parts.append(PART_ARROW)
	return parts


## THE PLAYED PICTURE: what the mark of the step being played is made of
## (mark_of_step()): the still mark, and what shows only then, the dashed edge
## of its cell and, for a move, the dim one of the cell it leaves and its
## arrow.
static func played_parts(mark: Dictionary) -> Array[StringName]:
	var pos: Vector2i = mark.get("pos", NO_CELL)
	var parts: Array[StringName] = mark_parts(mark, NO_CELL, Vector2i.ZERO, mark.get("from", pos) if mark.get("from", pos) != pos else NO_CELL)
	if StringName(mark.get("state", &"")) != FollowPlan.STATE_EMPTY or parts.is_empty():
		return parts
	if mark.get("from", pos) != pos:
		parts.push_front(PART_SOURCE)
	else:
		parts.push_front(PART_EDGE)
	return parts


## THE PLAYED PICTURE (pure): how much (0..1) of the edges and the arrow it had
## while it played the finished step `index` still has in `pose`
## (FollowPlan.pose_at(steps, t)): the last one's fall as the next ghost comes
## up or the picture settles (pose.passed); the first one's come back over
## the settle when it is a move.
static func played_share(index: int, steps: Array, pose: Dictionary) -> float:
	var share: float = 0.0
	if index == int(pose.get("done_steps", 0)) - 1:
		share = 1.0 - float(pose.get("passed", 0.0))
	if index == 0 and StringName((steps[0] as Dictionary).get("kind", &"")) == FollowPlan.KIND_MOVE:
		share += settle_share(float(pose.get("alpha", FollowPlan.PLAY_ALPHA)))
	return clampf(share, 0.0, 1.0)


## The mark of a played step (FollowPlan.steps()): a place or a move wants
## an operator on its target cell, a turn wants the one there turned, a
## removal marks the operator that is not wanted (the extra mark, drawn
## while it plays; once done it leaves nothing, draw_pose()).
static func mark_of_step(step: Dictionary) -> Dictionary:
	var kind: StringName = StringName(step.get("kind", FollowPlan.KIND_PLACE))
	var pos: Vector2i = step.get("pos", NO_CELL)
	var state: StringName = FollowPlan.STATE_EMPTY
	if kind == FollowPlan.KIND_TURN:
		state = FollowPlan.STATE_TURN
	elif kind == FollowPlan.KIND_REMOVE:
		state = FollowPlan.STATE_EXTRA
	return {
		"state": state,
		"type": int(step.get("type", 0)),
		"pos": pos,
		"dir": step.get("dir", Vector2i.ZERO),
		"have_dir": step.get("dir_from", Vector2i.ZERO),
		"from": step.get("from", pos),
	}


## THE HAND-OVER: what identifies a mark between the played picture and the
## still one (its state, type and cell).
static func mark_key(mark: Dictionary) -> String:
	return "%s|%d|%s" % [str(mark.get("state", &"")), int(mark.get("type", -1)), str(mark.get("pos", NO_CELL))]


## How far the picture has settled from the played strength
## (FollowPlan.PLAY_ALPHA, 0) to the still one (STILL_ALPHA, 1).
static func settle_share(alpha: float) -> float:
	var span: float = FollowPlan.PLAY_ALPHA - FollowPlan.STILL_ALPHA
	if span <= 0.0:
		return 1.0
	return clampf((FollowPlan.PLAY_ALPHA - alpha) / span, 0.0, 1.0)


## The colour of every line of `form`: light.solus, or focus.ring for the
## high-contrast outline.
static func mark_color(form: StringName) -> Color:
	return ThemePalette.focus() if form == LookLevel.GHOST_OUTLINE else ThemePalette.solus()


## The line width of `form` in pixels (outline: the cursor ring's width in
## high contrast).
static func line_width(form: StringName) -> float:
	return float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST) if form == LookLevel.GHOST_OUTLINE else GLASS_LINE_WIDTH


## The share of full strength an outline has at picture strength `alpha`.
## A STILL picture (the marks, the finished steps: STILL_ALPHA up to
## PLAY_ALPHA) is whole. The ghost being PLAYED (`played`: its own strength,
## nothing up to PLAY_ALPHA over FollowPlan.APPEAR_SEC) is whole only at the
## end of its appear, so the outline rises over the whole appear and no
## faster than UiStyle.LIGHT_EASE_MIN.
static func _outline_share(alpha: float, played: bool) -> float:
	var whole_at: float = FollowPlan.PLAY_ALPHA if played else FollowPlan.STILL_ALPHA
	if whole_at <= 0.0:
		return 1.0
	return clampf(alpha / whole_at, 0.0, 1.0)


## A line's alpha at picture strength `alpha` (a FollowPlan alpha). `played`:
## `alpha` is the strength of the ghost being played (pose.ghost.alpha), not
## of a still picture; the two differ in the outline form only.
static func line_alpha(form: StringName, alpha: float, played: bool = false) -> float:
	if form == LookLevel.GHOST_OUTLINE:
		return _outline_share(alpha, played)
	return clampf(alpha * LINE_GAIN, 0.0, 1.0)


## The ghost pill's alpha at picture strength `alpha` (`played` as
## line_alpha()). Glass: the ghost being played rises to PLAYED_PILL_ALPHA
## with its appear; a still one goes from STILL_ALPHA (the still marks) up to
## the same at PLAY_ALPHA (a step just played), so neither the end of a step
## nor the settle jumps.
static func pill_alpha(form: StringName, alpha: float, played: bool = false) -> float:
	if form == LookLevel.GHOST_OUTLINE:
		return OUTLINE_PILL_ALPHA * _outline_share(alpha, played)
	if played:
		return PLAYED_PILL_ALPHA * clampf(alpha / FollowPlan.PLAY_ALPHA, 0.0, 1.0)
	if alpha <= FollowPlan.STILL_ALPHA:
		return clampf(alpha, 0.0, 1.0)
	return lerpf(FollowPlan.STILL_ALPHA, PLAYED_PILL_ALPHA, 1.0 - settle_share(alpha))


## The still ghost pill's alpha on a cell that has the now frame's look by
## `share` (framed_share()): the still strength, rising to
## FRAMED_PILL_ALPHA.
static func framed_pill_alpha(form: StringName, share: float, alpha: float = FollowPlan.STILL_ALPHA) -> float:
	var still: float = pill_alpha(form, alpha)
	return lerpf(still, maxf(still, FRAMED_PILL_ALPHA), clampf(share, 0.0, 1.0))


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

## THE STILL PICTURE: `marks` (FollowPlan.marks()) at strength `alpha`.
## `frame`: the now frame's state (step_frame(); ONE FRAME A CELL), {} for
## none: on its cell, and while it falls on the cell it has left, a mark
## hands over by framed_share(). `arrow_of`: THE MOVE ARROW in the header.
static func draw_still(
		canvas: CanvasItem, marks: Array, cell: float, form: StringName,
		ghost_cell: Vector2i = NO_CELL, ghost_dir: Vector2i = Vector2i.ZERO,
		frame: Dictionary = {}, origin: Vector2 = Vector2.ZERO, alpha: float = FollowPlan.STILL_ALPHA,
		arrow_of: Callable = Callable()) -> void:
	if canvas == null or cell <= 0.0:
		return
	for each: Dictionary in marks:
		var mark: Dictionary = under_ghost(each, ghost_cell, ghost_dir)
		var frame_cell: Vector2i = framed_cell_of(mark, frame)
		var parts: Array[StringName] = mark_parts(mark, ghost_cell, ghost_dir, frame_cell)
		if frame_cell == NO_CELL:
			_draw_mark(canvas, mark, parts, cell, origin, form, alpha)
			continue
		# ONE FRAME A CELL, eased: what the frame replaces fades out while
		# the frame settles, and comes back once it has left; a move's edge
		# and arrow come and go with the frame.
		var share: float = framed_share(frame, frame_cell)
		var next: float = next_share(frame, frame_cell)
		_draw_mark(canvas, mark, handed_over(mark, ghost_cell, ghost_dir, frame_cell), cell, origin, form, alpha, false, 1.0 - share)
		_draw_mark(canvas, mark, _only(parts, [PART_EDGE]), cell, origin, form, alpha, false, next, share)
		_draw_mark(canvas, mark, _without(parts, [PART_EDGE, PART_ARROW]), cell, origin, form, alpha, false, 1.0, share)
		_draw_mark(canvas, mark, _only(parts, [PART_ARROW]), cell, origin, form, alpha, false, next, share, arrow_of)


## ONE PILL, ONE CHEVRON (pure): `mark` as it stands under the board's own
## placement ghost: the piece its turn sign turns is that ghost, facing
## `ghost_dir`. `mark` itself without one on its cell.
static func under_ghost(mark: Dictionary, ghost_cell: Vector2i, ghost_dir: Vector2i) -> Dictionary:
	if ghost_cell == NO_CELL or mark.get("pos", NO_CELL) != ghost_cell or StringName(mark.get("state", &"")) != FollowPlan.STATE_EMPTY:
		return mark
	return mark.merged({"have_dir": ghost_dir}, true)


## ONE FRAME A CELL (pure): the cell of `mark` (a step's: a move's source) when
## it has the now frame's look by `frame` (step_frame()): the cell the frame
## stands on, or the one it has just left; NO_CELL for none.
static func framed_cell_of(mark: Dictionary, frame: Dictionary) -> Vector2i:
	var from: Vector2i = mark.get("from", mark.get("pos", NO_CELL))
	return from if next_share(frame, from) > 0.0 else NO_CELL


## ONE FRAME A CELL (pure): the parts of `mark` that the now frame on
## `frame_cell` replaces (mark_parts() without the frame, less those with
## it), in drawing order: the dim edge of an operator that goes.
static func handed_over(mark: Dictionary, ghost_cell: Vector2i, ghost_dir: Vector2i, frame_cell: Vector2i) -> Array[StringName]:
	var kept: Array[StringName] = mark_parts(mark, ghost_cell, ghost_dir, frame_cell)
	var out: Array[StringName] = []
	for part: StringName in mark_parts(mark, ghost_cell, ghost_dir, NO_CELL):
		if not kept.has(part):
			out.append(part)
	return out


## ONE FRAME A CELL (pure): how far (0..1) `cell` has the look of the now
## frame `state` (step_frame()): 0 while the frame does not stand there
## (none, another cell, gliding), then its `settled`, which rises from 0 over
## UiStyle.LIGHT_EASE_MIN once the frame stands there; on the cell the frame
## has just left, `was_settled`, which falls the same way.
static func framed_share(state: Dictionary, cell: Vector2i) -> float:
	if cell == NO_CELL or state.is_empty() or float(state.get("level", 0.0)) <= 0.0:
		return 0.0
	if state.get("cell", NO_CELL) == cell and state.get("at", Vector2(-1.0, -1.0)) == Vector2(cell):
		return clampf(float(state.get("settled", 0.0)), 0.0, 1.0)
	if state.get("was", NO_CELL) == cell:
		return clampf(float(state.get("was_settled", 0.0)), 0.0, 1.0)
	return 0.0


## ONE MOVE AT A TIME (pure): how much (0..1) of a move's dashed edge and arrow
## shows, its operator standing on `cell`, by the now frame `state`
## (step_frame()): whole with a frame that came up there from nothing (they
## stood there already, the played picture ends on them), rising with its
## `settled` after a glide, falling on the cell the frame has just left.
static func next_share(state: Dictionary, cell: Vector2i) -> float:
	if cell == NO_CELL or state.is_empty():
		return 0.0
	if bool(state.get("fresh", false)) and state.get("cell", NO_CELL) == cell:
		return 1.0
	return framed_share(state, cell)


## ONE FRAME A CELL (pure): the share (0..1) at which a mark's own edge on
## `cell`, and level 1's high-contrast guide edge there, is still drawn
## under the now frame `state`: 1 - framed_share(), so the edge falls while
## the frame rises, never in one frame.
static func frame_edge_share(state: Dictionary, cell: Vector2i) -> float:
	return 1.0 - framed_share(state, cell)


# ----------------------------------------------------------------------------
# The now frame
# ----------------------------------------------------------------------------

## THE NOW FRAME: the state before any frame: {cell: NO_CELL, at: the
## cell it is drawn on (in cells, fractional while it glides), level: 0..1,
## speed: cells a second of the glide under way, settled: 0..1, how far the
## frame has taken over its cell's look since it came to stand there, was /
## was_settled: the cell it left last and how much of that look is still
## there (framed_share()), fresh: it came up from nothing on this cell
## (next_share())}.
static func frame_none() -> Dictionary:
	return {"cell": NO_CELL, "at": Vector2(-1.0, -1.0), "level": 0.0, "speed": 0.0, "settled": 0.0, "was": NO_CELL, "was_settled": 0.0, "fresh": false}


## THE NOW FRAME: the state of a frame that stands whole on `cell` (a hint's
## mark, which rises by itself); frame_none() for NO_CELL.
static func frame_on(cell: Vector2i) -> Dictionary:
	var state: Dictionary = frame_none()
	if cell != NO_CELL:
		state.merge({"cell": cell, "at": Vector2(cell), "level": 1.0, "settled": 1.0}, true)
	return state


## THE NOW FRAME: how far the frame rises in `delta` seconds (a share of
## full): from nothing to whole over UiStyle.LIGHT_EASE_MIN.
static func frame_rise(delta: float) -> float:
	return maxf(delta, 0.0) / maxf(UiStyle.LIGHT_EASE_MIN, 0.001)


## THE NOW FRAME (pure): `state` (frame_none() or an earlier result) moved
## on by `delta` seconds towards the frame on `target` (NO_CELL: none).
## None: it leaves at once (frame_none()). A new frame starts on its cell
## at level 0 and rises (frame_rise()); a frame that changes cell keeps its
## level and glides there over FRAME_GLIDE_SEC, or jumps when `reduced`.
## `settled` starts again at 0 on every new cell and rises at frame_rise()
## while the frame stands on its cell; what the last cell had falls as fast
## (`was_settled`).
static func step_frame(state: Dictionary, target: Vector2i, delta: float, reduced: bool) -> Dictionary:
	if target == NO_CELL:
		return frame_none()
	var out: Dictionary = state.duplicate()
	if not out.has("cell") or out["cell"] == NO_CELL:
		out = frame_none()
		out["cell"] = target
		out["at"] = Vector2(target)
		out["fresh"] = true
	var goal: Vector2 = Vector2(target)
	var at: Vector2 = out["at"]
	if out["cell"] != target:
		# Back on the cell it is just leaving: it takes up what is left there.
		var back: bool = out["was"] == target
		var left: Vector2i = out["cell"]
		var left_with: float = framed_share(out, left)
		out["settled"] = float(out["was_settled"]) if back else 0.0
		out["was"] = left
		out["was_settled"] = left_with
		out["cell"] = target
		out["fresh"] = false
		out["speed"] = at.distance_to(goal) / FRAME_GLIDE_SEC
	if out["was"] != NO_CELL:
		out["was_settled"] = maxf(0.0, float(out["was_settled"]) - frame_rise(delta))
		if float(out["was_settled"]) <= 0.0:
			out["was"] = NO_CELL
	if reduced:
		at = goal
	else:
		var speed: float = maxf(float(out["speed"]), 0.001)
		at = at.move_toward(goal, speed * maxf(delta, 0.0))
	out["at"] = at
	if at == goal:
		out["speed"] = 0.0
		out["settled"] = minf(1.0, float(out.get("settled", 0.0)) + frame_rise(delta))
	out["level"] = minf(1.0, float(out["level"]) + frame_rise(delta))
	return out


## THE NOW FRAME: its line width for a cell of `cell` px. Glass:
## FRAME_WIDTH_SHARE of the cell, 2 to 3 px. Outline (high contrast): one px
## more than the keyboard cursor's ring (`cursor_width`), never more than
## FRAME_OUTLINE_SHARE of the cell (its second line stands inside it), never
## under 2 px.
static func frame_width(form: StringName, cursor_width: float, cell: float) -> float:
	if form == LookLevel.GHOST_OUTLINE:
		return clampf(cell * FRAME_OUTLINE_SHARE, FRAME_OUTLINE_LEAST, maxf(FRAME_OUTLINE_LEAST, cursor_width + 1.0))
	return clampf(cell * FRAME_WIDTH_SHARE, FRAME_WIDTH_LEAST, FRAME_WIDTH_MOST)


## THE NOW FRAME: whether it has its glow (the glass form, not under reduced
## motion).
static func frame_glow(form: StringName, reduced: bool) -> bool:
	return form != LookLevel.GHOST_OUTLINE and not reduced


## THE NOW FRAME: whether it has its inner line (the outline form, high
## contrast, where it has no glow).
static func frame_inner(form: StringName) -> bool:
	return form == LookLevel.GHOST_OUTLINE


## THE NOW FRAME: draws `state` (step_frame()) for cells of `cell` px:
## nothing while its cell is NO_CELL or its level 0.
static func draw_frame(canvas: CanvasItem, state: Dictionary, cell: float, form: StringName, cursor_width: float, reduced: bool, origin: Vector2 = Vector2.ZERO) -> void:
	if canvas == null or cell <= 0.0 or state.is_empty():
		return
	var level: float = clampf(float(state.get("level", 0.0)), 0.0, 1.0)
	if state.get("cell", NO_CELL) == NO_CELL or level <= 0.0:
		return
	var rect: Rect2 = cell_rect(state.get("at", Vector2.ZERO), cell, origin)
	var width: float = frame_width(form, cursor_width, cell)
	var ink: Color = Color(mark_color(form), level)
	if frame_inner(form):
		BoardMarks.solid_frame(canvas, rect, width, ink)
	else:
		BoardMarks.lit_frame(canvas, rect, width, ink, FRAME_GLOW if frame_glow(form, reduced) else 0.0)


## THE PLAYED PICTURE: one `pose` of FollowPlan.pose_at(steps, t). `still`:
## the board's live marks (FollowPlan.marks()) for THE HAND-OVER, null for
## none. `arrow_of`: THE MOVE ARROW in the header.
static func draw_pose(
		canvas: CanvasItem, pose: Dictionary, steps: Array, cell: float, form: StringName,
		ghost_cell: Vector2i = NO_CELL, ghost_dir: Vector2i = Vector2i.ZERO,
		origin: Vector2 = Vector2.ZERO, still: Variant = null, arrow_of: Callable = Callable()) -> void:
	if canvas == null or cell <= 0.0 or pose.is_empty():
		return
	var done_steps: int = clampi(int(pose.get("done_steps", 0)), 0, steps.size())
	var alpha: float = float(pose.get("alpha", FollowPlan.PLAY_ALPHA))
	var settled: float = settle_share(alpha)
	var turn_pill: float = pill_alpha(form, alpha) * (1.0 - settled)
	var plan: Dictionary = hand_over(steps, done_steps, still)
	for i: int in done_steps:
		var step: Dictionary = steps[i]
		if StringName(step.get("kind", &"")) == FollowPlan.KIND_REMOVE:
			continue
		var mark: Dictionary = under_ghost(mark_of_step(step), ghost_cell, ghost_dir)
		var keep: float = 1.0 - settled if plan["fade_out"].has(i) else 1.0
		var left: Array[StringName] = mark_parts(mark, ghost_cell, ghost_dir)
		var own: Array[StringName] = _only(played_parts(mark), [PART_SOURCE, PART_EDGE, PART_ARROW])
		var own_share: float = keep * played_share(i, steps, pose)
		_draw_mark(canvas, mark, _without(own, [PART_ARROW]), cell, origin, form, alpha, false, own_share)
		_draw_mark(canvas, mark, _without(left, [PART_GLYPH]), cell, origin, form, alpha, false, keep, 0.0, Callable(), 1.0 - settled)
		_draw_mark(canvas, mark, _only(own, [PART_ARROW]), cell, origin, form, alpha, false, own_share, 0.0, arrow_of)
		if StringName(mark["state"]) == FollowPlan.STATE_TURN and turn_pill > 0.0:
			var turned: Vector2i = mark["pos"]
			var turned_dir: Vector2i = mark["dir"]
			_draw_pill(canvas, cell_rect(Vector2(turned), cell, origin), int(mark["type"]), turned_dir, form, turn_pill, line_alpha(form, alpha) * (1.0 - settled), 1.0)
		if left.has(PART_GLYPH):
			_draw_mark(canvas, mark, [PART_GLYPH], cell, origin, form, alpha, false, keep)
	if settled > 0.0:
		for arriving: Dictionary in plan["fade_in"]:
			_draw_mark(canvas, arriving, mark_parts(arriving, ghost_cell, ghost_dir), cell, origin, form, alpha, false, settled)

	var ghost: Dictionary = pose.get("ghost", {})
	if not ghost.is_empty():
		var strength: float = float(ghost.get("alpha", alpha))
		var playing: Dictionary = mark_of_step(steps[done_steps]) if done_steps < steps.size() else {}
		var parts: Array[StringName] = played_parts(playing)
		_draw_mark(canvas, playing, _without(parts, [PART_PILL, PART_GLYPH, PART_ARROW]), cell, origin, form, strength, true)
		var at: Vector2 = ghost.get("at", Vector2.ZERO)
		var facing: Vector2i = ghost.get("dir", Vector2i.ZERO)
		_draw_pill(canvas, cell_rect(at, cell, origin), int(ghost.get("type", 0)), facing, form, pill_alpha(form, strength, true), line_alpha(form, strength, true), 1.0)
		_draw_mark(canvas, playing, _only(parts, [PART_GLYPH, PART_ARROW]), cell, origin, form, strength, true, 1.0, 0.0, arrow_of)

	var tap: Dictionary = pose.get("tap", {})
	if not tap.is_empty():
		var tap_cell: Vector2i = tap.get("pos", NO_CELL)
		BoardMarks.tap_ring(canvas, cell_rect(Vector2(tap_cell), cell, origin).get_center(), cell, float(tap.get("t", 0.0)))


## THE PATH UNDER A DEMO (pure): the cells in which the ghosts of `pose`
## stand: every finished step's (a removal leaves none), and the playing
## step's once its ghost has arrived there and is at least COVER_FROM up. A
## ghost on its way over other cells opens none of them.
static func pose_cells(pose: Dictionary, steps: Array) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	var done_steps: int = clampi(int(pose.get("done_steps", 0)), 0, steps.size())
	for i: int in mini(done_steps + 1, steps.size()):
		var step: Dictionary = steps[i]
		if StringName(step.get("kind", &"")) == FollowPlan.KIND_REMOVE:
			continue
		var pos: Vector2i = step["pos"]
		if i == done_steps:
			var ghost: Dictionary = pose.get("ghost", {})
			if ghost.is_empty() or Vector2i((ghost["at"] as Vector2).round()) != pos or float(ghost["alpha"]) < FollowPlan.PLAY_ALPHA * COVER_FROM:
				continue
		cells[pos] = true
	return cells


## THE PATH UNDER A DEMO (pure): the cells on which draw_pose() draws a mark
## of `pose`: every finished step's (a removal leaves none), and the playing
## step's from the moment its ghost begins to come up, a move's source too. A
## lost stream's cross keeps off them.
static func marked_cells(pose: Dictionary, steps: Array) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	var done_steps: int = clampi(int(pose.get("done_steps", 0)), 0, steps.size())
	var playing: bool = not (pose.get("ghost", {}) as Dictionary).is_empty()
	for i: int in mini(done_steps + int(playing), steps.size()):
		var step: Dictionary = steps[i]
		if i < done_steps and StringName(step.get("kind", &"")) == FollowPlan.KIND_REMOVE:
			continue
		var pos: Vector2i = step["pos"]
		var from: Vector2i = step.get("from", pos)
		cells[pos] = true
		cells[from] = true
	return cells


## THE HAND-OVER (pure): {fade_out: Array[int], the indices of finished
## steps (below `done_steps`, removals left out) whose mark the still picture
## does not draw; fade_in: Array[Dictionary], the still picture's drawn
## marks that no finished step leaves}. Both empty when `still` is null.
static func hand_over(steps: Array, done_steps: int, still: Variant) -> Dictionary:
	var fade_out: Array[int] = []
	var fade_in: Array[Dictionary] = []
	if not (still is Array):
		return {"fade_out": fade_out, "fade_in": fade_in}
	var still_marks: Array = still
	var drawn: Dictionary[String, bool] = {}
	for mark: Dictionary in still_marks:
		if not mark_parts(mark).is_empty():
			drawn[mark_key(mark)] = true
	var left: Dictionary[String, bool] = {}
	for i: int in clampi(done_steps, 0, steps.size()):
		var step: Dictionary = steps[i]
		if StringName(step.get("kind", &"")) == FollowPlan.KIND_REMOVE:
			continue
		var key: String = mark_key(mark_of_step(step))
		left[key] = true
		if not drawn.has(key):
			fade_out.append(i)
	for mark: Dictionary in still_marks:
		if mark_parts(mark).is_empty() or left.has(mark_key(mark)):
			continue
		fade_in.append(mark)
	return {"fade_out": fade_out, "fade_in": fade_in}


static func _without(parts: Array[StringName], left_out: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	for part: StringName in parts:
		if not left_out.has(part):
			out.append(part)
	return out


static func _only(parts: Array[StringName], wanted: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	for part: StringName in parts:
		if wanted.has(part):
			out.append(part)
	return out


## The `parts` of `mark` at picture strength `alpha` (`played` as
## line_alpha(): the mark of the step being played, at its ghost's strength),
## all of it at `share` of that (THE HAND-OVER's fades). `framed`: how far
## its ghost pill (framed_pill_alpha()), its turn sign and its arrow have the
## now frame's look. `mark`'s `goal`, where it is given, is the way the turn
## sign runs round to when `dir` is not shown yet (HintOverlay.mark_of()).
## `piece`: how far its ghost plays the piece (A GHOST'S HEAD).
static func _draw_mark(canvas: CanvasItem, mark: Dictionary, parts: Array[StringName], cell: float, origin: Vector2, form: StringName, alpha: float, played: bool = false, share: float = 1.0, framed: float = 0.0, arrow_of: Callable = Callable(), piece: float = 0.0) -> void:
	var strength: float = line_alpha(form, alpha, played) * clampf(share, 0.0, 1.0)
	if strength <= 0.0 or parts.is_empty():
		return
	var pos: Vector2i = mark.get("pos", NO_CELL)
	var from: Vector2i = mark.get("from", pos)
	var dir: Vector2i = mark.get("dir", Vector2i.ZERO)
	var rect: Rect2 = cell_rect(Vector2(pos), cell, origin)
	var from_rect: Rect2 = cell_rect(Vector2(from), cell, origin)
	var width: float = line_width(form)
	var ink: Color = Color(mark_color(form), strength)
	# In the now frame a turn's sign and a move's arrow are as clear as the frame.
	var framed_line: float = lerpf(strength, maxf(strength, FRAMED_LINE_ALPHA * clampf(share, 0.0, 1.0)), framed)
	# In the outline form a dim line would lose its contrast: it is whole.
	var dim: Color = ink if form == LookLevel.GHOST_OUTLINE else Color(ink, strength * DIM_SHARE)
	for part: StringName in parts:
		match part:
			PART_SOURCE:
				BoardMarks.dashed_rect(canvas, from_rect.grow(-DIM_EDGE_INSET), dim, width * 0.8, cell)
			PART_ARROW:
				if arrow_of.is_valid():
					var line: PackedVector2Array = arrow_of.call(from, pos)
					BoardMarks.draw_move_arrow(canvas, Transform2D(0.0, origin) * line, cell, Color(ink, framed_line))
			PART_EDGE:
				BoardMarks.dashed_rect(canvas, rect.grow(-EDGE_INSET), ink, width, cell)
			PART_DIM_EDGE:
				BoardMarks.dashed_rect(canvas, rect.grow(-DIM_EDGE_INSET), dim, width * 0.8, cell)
			PART_PILL:
				var pill: float = framed_pill_alpha(form, framed, alpha) if framed > 0.0 else pill_alpha(form, alpha, played)
				_draw_pill(canvas, rect, int(mark.get("type", 0)), dir, form, pill * clampf(share, 0.0, 1.0), strength, piece)
			PART_WANTED:
				BoardMarks.draw_wanted_head(canvas, rect, dir, Color(ink, framed_line))
			PART_GLYPH:
				BoardMarks.turn_glyph(canvas, rect, mark.get("have_dir", Vector2i.ZERO), mark.get("goal", dir), Color(ink, framed_line))


## The ghost pill in `rect`: the real operator drawing at `alpha` with a
## ghost's dashed rim (OperatorView, A GHOST), and in the outline form that
## rim in focus.ring at `outline_alpha` over it. `piece`: how far it plays the
## piece (A GHOST'S HEAD).
static func _draw_pill(canvas: CanvasItem, rect: Rect2, op_type: int, dir: Vector2i, form: StringName, alpha: float, outline_alpha: float, piece: float) -> void:
	if alpha <= 0.0:
		return
	OperatorView.draw_operator(canvas, rect, op_type, dir, alpha, false, false, 0.0, true, piece)
	if form == LookLevel.GHOST_OUTLINE and outline_alpha > 0.0:
		OperatorView.draw_ghost_rim(canvas, rect, dir, 0.0, Color(mark_color(form), outline_alpha), line_width(form))
