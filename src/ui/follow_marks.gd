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
##         FollowMarks.draw_pose(layer, FollowPlan.pose_at(steps, time), steps, _cell_size, form, ghost_cell, _place_dir)
##     else:
##         FollowMarks.draw_still(layer, marks, _cell_size, form, ghost_cell, _place_dir)
##
## `cell` is the cell size in pixels and `origin` the pixel of cell (0, 0)
## (cell_rect(), the board's own mapping). `form` is LookLevel.follow_ghost():
## GHOST_GLASS or GHOST_OUTLINE. Whether anything is drawn at all, and
## whether it moves, is the board's question to LookLevel
## (follow_motion()); nothing here reads a setting.
##
## THE STILL PICTURE: draw_still(canvas, marks, ...) draws FollowPlan.marks()
## at FollowPlan.STILL_ALPHA. What a mark is made of is mark_parts() (pure):
##   STATE_EMPTY  the dashed edge of the cell (PART_EDGE), a ghost pill of
##                the wanted operator with the target chevron (PART_PILL)
##                and the facing tick on the cell's own edge (PART_TICK).
##                When the operator comes from another cell (`from` != `pos`,
##                a move) also a dim dashed edge on that cell (PART_SOURCE)
##                and a dashed arrow from it (PART_ARROW), so the still
##                picture, which is all of the demo under reduced motion,
##                says where the operator comes from.
##   STATE_TURN   the turn glyph (PART_GLYPH) and the facing tick; no pill,
##                the real operator is there.
##   STATE_EXTRA  a dim dashed edge (PART_DIM_EDGE): the operator there is
##                not wanted, the demo removes it (FollowPlan.KIND_REMOVE).
##   THE SWAP CELL: a STATE_EMPTY mark that `waits` (FollowPlan MARKS: the
##                cell still holds an operator of another type that leaves
##                first) has no parts. Its cell shows only that operator
##                leaving (its extra mark, or the source edge and arrow of its
##                move), and the wanted operator's edge, pill and tick come
##                once the cell is empty, so "remove it first" is the one
##                thing the cell says (2026-12-12: the place mark used to be
##                drawn over the operator that had to go).
## ONE FRAME A CELL: on the cell of the "now" frame (`frame_cell`, THE NOW
## FRAME below) a mark leaves out its own dashed edge (PART_EDGE, the dim
## PART_DIM_EDGE, and a move's PART_SOURCE when the frame is on the source):
## the frame is that cell's edge. The hand-over is eased, never cut: while
## the frame rises on a cell (or, after a glide, settles there) the edge it
## replaces falls over the same UiStyle.LIGHT_EASE_MIN (frame_edge_share(),
## pure; draw_still() `frame_edge`), so no light of the demo falls from
## whole to nothing in one frame (2026-12-12 review).
## ONE PILL, ONE CHEVRON: where the board's own placement ghost sits on an
## empty target cell (`ghost_cell`), the follow pill is left out and the
## cell shows the turn form instead: its edge, the tick, and the turn glyph
## unless the ghost already faces the wanted way (`ghost_dir`; Vector2i.ZERO
## = not known, which reads as a turn).
##
## THE PLAYED PICTURE: draw_pose(canvas, pose, steps, ...) draws one
## FollowPlan.pose_at(steps, t). `steps` are the same steps the pose was
## made from.
##   - Every finished step (pose.done_steps) is drawn as the still mark it
##     leaves (mark_of_step()) at pose.alpha; a finished REMOVE leaves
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
##   - The step being played (pose.ghost not empty) shows its mark without
##     the pill at the ghost's own strength (so edge, tick and a move's
##     arrow ease in with the ghost and the arrow stays through the taps),
##     then the ghost pill at pose.ghost.at (fractional while it slides)
##     facing pose.ghost.dir, then the tap ring of pose.tap
##     (BoardMarks.tap_ring()). pose.arrow is not read: the step's kind
##     says the same and lasts longer.
##   - A REMOVE being played: its extra mark (the dim edge) and the ghost
##     pill over the real operator at the ghost's strength, then the board's
##     own hold ring round it (pose.hold, BoardMarks.hold_ring(): the
##     gesture the player makes, hold to remove), which fills and then
##     fades out with the ghost. Under reduced motion there is no pose: the
##     still picture's extra mark says it.
##   - A pose that is `done` draws every step as its still mark; the board
##     then usually switches to draw_still() with the live marks, which is
##     the same picture.
##
## THE NOW FRAME (2026-12-12): the cell the guide line calls "the framed
## cell" (GameBoard.follow_frame_cell(): the next step's cell, a move's
## source) gets a SOLID rounded frame of its own, drawn whatever has the
## focus: draw_frame(canvas, state, cell, form, cursor_width, reduced).
## The board draws it at the end of its path layer, under the operator
## pills, so a pill on the framed cell (and its facing chevron) is always
## whole over the frame's dark backing. It lies on the keyboard cursor's ring (BoardMarks.ring_points(), the
## same outer edge) but is thicker (frame_width()), so where the cursor is
## on the same cell the two are one frame, and elsewhere they differ by
## shape, never by colour alone: glass form, a light.solus line with a glow
## band under it (frame_glow(): none under reduced motion); outline form
## (high contrast), a focus.ring line with a second, inner line
## (frame_inner()). The later steps' marks are dashed and at STILL_ALPHA:
## only the next step is solid and lit. No red.
## Its motion is step_frame() (pure; the board calls it every frame with
## the cell it wants, NO_CELL for none): from nothing it rises over
## UiStyle.LIGHT_EASE_MIN (frame_rise()); to another cell it glides at full
## strength over FRAME_GLIDE_SEC (under reduced motion it jumps: still);
## when the guide ends (the board is the stored wave, a pulse, a hint, the
## demo not active) it leaves at once with the marks it belongs to, a
## pointer mark like the cursor ring (the stated exception to the light
## rule, as the tap ring is), so it is never drawn on a ready board.
##
## THE FORMS. GHOST_GLASS: the pill is OperatorView.draw_operator() at the
## given strength and every line is light.solus (the guide's colour, so the
## marks do not read as the accent-coloured hint), a little stronger than
## the pill (LINE_GAIN). GHOST_OUTLINE (high contrast): every line is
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
## exceptions are the tap ring (BoardMarks.tap_ring()) and a removal's hold
## ring (BoardMarks.hold_ring()): pointer marks, not lights, as the cursor
## ring is; the hold ring leaves with the ghost's fade, never faster. No red:
## a removal is the dim edge and the ring, never a cross or a warning.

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
const PART_GLYPH: StringName = &"glyph"
const PART_TICK: StringName = &"tick"
const PARTS: Array[StringName] = [PART_EDGE, PART_DIM_EDGE, PART_SOURCE, PART_ARROW, PART_PILL, PART_GLYPH, PART_TICK]

## Glass form: a line is this much stronger than the pill beside it.
const LINE_GAIN: float = 1.5
## Glass form: the line width in pixels.
const GLASS_LINE_WIDTH: float = 2.0
## A dim edge (an extra, a move's source) against a full one, glass form.
const DIM_SHARE: float = 0.6
## Outline form: the pill's strength under its outline.
const OUTLINE_PILL_ALPHA: float = 0.6
## How far a dashed edge sits inside its cell, and a dim one, in pixels (the
## hint's own insets).
const EDGE_INSET: float = 3.0
const DIM_EDGE_INSET: float = 6.0
## THE NOW FRAME: seconds of a glide to the next cell; the frame's width as
## a share of the cell at most (never under the cursor ring's width + 1);
## the glow band's alpha share.
const FRAME_GLIDE_SEC: float = 0.2
const FRAME_WIDTH_SHARE: float = 0.07
const FRAME_GLOW: float = 0.3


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
## `frame_cell`: the cell of the now frame (ONE FRAME A CELL), NO_CELL for
## none.
static func mark_parts(mark: Dictionary, ghost_cell: Vector2i = NO_CELL, ghost_dir: Vector2i = Vector2i.ZERO, frame_cell: Vector2i = NO_CELL) -> Array[StringName]:
	var parts: Array[StringName] = []
	var state: StringName = StringName(mark.get("state", &""))
	var pos: Vector2i = mark.get("pos", NO_CELL)
	if int(mark.get("waits", -1)) >= 0:
		return parts  # THE SWAP CELL: the operator there leaves first
	var framed: bool = frame_cell != NO_CELL and pos == frame_cell
	if state == FollowPlan.STATE_EXTRA:
		if not framed:
			parts.append(PART_DIM_EDGE)
	elif state == FollowPlan.STATE_TURN:
		parts.append(PART_GLYPH)
		parts.append(PART_TICK)
	elif state == FollowPlan.STATE_EMPTY:
		var from: Vector2i = mark.get("from", pos)
		var dir: Vector2i = mark.get("dir", Vector2i.ZERO)
		if from != pos:
			if frame_cell == NO_CELL or from != frame_cell:
				parts.append(PART_SOURCE)
			parts.append(PART_ARROW)
		if not framed:
			parts.append(PART_EDGE)
		if ghost_cell == pos and pos != NO_CELL:
			if ghost_dir != dir:
				parts.append(PART_GLYPH)
		else:
			parts.append(PART_PILL)
		parts.append(PART_TICK)
	return parts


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
## line_alpha()).
static func pill_alpha(form: StringName, alpha: float, played: bool = false) -> float:
	if form == LookLevel.GHOST_OUTLINE:
		return OUTLINE_PILL_ALPHA * _outline_share(alpha, played)
	return clampf(alpha, 0.0, 1.0)


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

## THE STILL PICTURE: `marks` (FollowPlan.marks()) at strength `alpha`.
## `frame_cell`: the now frame's cell (ONE FRAME A CELL).
## `frame_edge`: the share (0..1, frame_edge_share()) at which the parts the
## frame replaces on its cell are still drawn while it hands over.
static func draw_still(
		canvas: CanvasItem, marks: Array, cell: float, form: StringName,
		ghost_cell: Vector2i = NO_CELL, ghost_dir: Vector2i = Vector2i.ZERO,
		origin: Vector2 = Vector2.ZERO, alpha: float = FollowPlan.STILL_ALPHA,
		frame_cell: Vector2i = NO_CELL, frame_edge: float = 0.0) -> void:
	if canvas == null or cell <= 0.0:
		return
	for mark: Dictionary in marks:
		var parts: Array[StringName] = mark_parts(mark, ghost_cell, ghost_dir, frame_cell)
		if frame_cell != NO_CELL and frame_edge > 0.0:
			# ONE FRAME A CELL, eased: what the frame replaces, fading out.
			var leaving: Array[StringName] = handed_over(mark, ghost_cell, ghost_dir, frame_cell)
			_draw_mark(canvas, mark, leaving, cell, origin, form, alpha, false, frame_edge)
		_draw_mark(canvas, mark, parts, cell, origin, form, alpha)


## ONE FRAME A CELL (pure): the parts of `mark` that the now frame on
## `frame_cell` replaces (mark_parts() without the frame, less those with
## it), in drawing order: its dashed edge, dim edge or a move's source edge.
static func handed_over(mark: Dictionary, ghost_cell: Vector2i, ghost_dir: Vector2i, frame_cell: Vector2i) -> Array[StringName]:
	var kept: Array[StringName] = mark_parts(mark, ghost_cell, ghost_dir, frame_cell)
	var out: Array[StringName] = []
	for part: StringName in mark_parts(mark, ghost_cell, ghost_dir, NO_CELL):
		if not kept.has(part):
			out.append(part)
	return out


## ONE FRAME A CELL (pure): the share (0..1) at which a mark's own edge on
## `cell`, and level 1's high-contrast guide edge there, is still drawn
## under the now frame `state` (step_frame()): 1 while the frame does not
## stand on `cell` (none, another cell, gliding), then 1 - its `settled`,
## which rises from 0 over UiStyle.LIGHT_EASE_MIN once the frame stands
## there; so the edge falls while the frame rises, never in one frame.
static func frame_edge_share(state: Dictionary, cell: Vector2i) -> float:
	if cell == NO_CELL or state.is_empty() or state.get("cell", NO_CELL) != cell:
		return 1.0
	if float(state.get("level", 0.0)) <= 0.0 or state.get("at", Vector2(-1.0, -1.0)) != Vector2(cell):
		return 1.0
	return clampf(1.0 - float(state.get("settled", 0.0)), 0.0, 1.0)


# ----------------------------------------------------------------------------
# The now frame
# ----------------------------------------------------------------------------

## THE NOW FRAME: the state before any frame: {cell: NO_CELL, at: the
## cell it is drawn on (in cells, fractional while it glides), level: 0..1,
## speed: cells a second of the glide under way, settled: 0..1, how far the
## frame has taken over its cell's edge since it came to stand there
## (frame_edge_share())}.
static func frame_none() -> Dictionary:
	return {"cell": NO_CELL, "at": Vector2(-1.0, -1.0), "level": 0.0, "speed": 0.0, "settled": 0.0}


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
## while the frame stands on its cell.
static func step_frame(state: Dictionary, target: Vector2i, delta: float, reduced: bool) -> Dictionary:
	if target == NO_CELL:
		return frame_none()
	var out: Dictionary = state.duplicate()
	if not out.has("cell") or out["cell"] == NO_CELL:
		out = frame_none()
		out["cell"] = target
		out["at"] = Vector2(target)
	var goal: Vector2 = Vector2(target)
	var at: Vector2 = out["at"]
	if out["cell"] != target:
		out["cell"] = target
		out["speed"] = at.distance_to(goal) / FRAME_GLIDE_SEC
		out["settled"] = 0.0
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


## THE NOW FRAME: its line width for a cell of `cell` px, the keyboard
## cursor ring being `cursor_width` px: thicker than the cursor, at most
## FRAME_WIDTH_SHARE of the cell.
static func frame_width(cursor_width: float, cell: float) -> float:
	return maxf(cursor_width + 1.0, minf(cursor_width * 2.0, cell * FRAME_WIDTH_SHARE))


## THE NOW FRAME: whether it has its glow band (the glass form, not under
## reduced motion).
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
	var glow: float = FRAME_GLOW if frame_glow(form, reduced) else 0.0
	BoardMarks.solid_frame(canvas, rect, frame_width(cursor_width, cell), Color(mark_color(form), level), glow, frame_inner(form))


## THE PLAYED PICTURE: one `pose` of FollowPlan.pose_at(steps, t). `still`:
## the board's live marks (FollowPlan.marks()) for THE HAND-OVER, null for
## none.
static func draw_pose(
		canvas: CanvasItem, pose: Dictionary, steps: Array, cell: float, form: StringName,
		ghost_cell: Vector2i = NO_CELL, ghost_dir: Vector2i = Vector2i.ZERO,
		origin: Vector2 = Vector2.ZERO, still: Variant = null) -> void:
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
		var mark: Dictionary = mark_of_step(step)
		var keep: float = 1.0 - settled if plan["fade_out"].has(i) else 1.0
		_draw_mark(canvas, mark, mark_parts(mark, ghost_cell, ghost_dir), cell, origin, form, alpha, false, keep)
		if StringName(mark["state"]) == FollowPlan.STATE_TURN and turn_pill > 0.0:
			var turned: Vector2i = mark["pos"]
			var turned_dir: Vector2i = mark["dir"]
			_draw_pill(canvas, cell_rect(Vector2(turned), cell, origin), int(mark["type"]), turned_dir, form, turn_pill, line_alpha(form, alpha) * (1.0 - settled))
	if settled > 0.0:
		for arriving: Dictionary in plan["fade_in"]:
			_draw_mark(canvas, arriving, mark_parts(arriving, ghost_cell, ghost_dir), cell, origin, form, alpha, false, settled)

	var ghost: Dictionary = pose.get("ghost", {})
	if not ghost.is_empty():
		var strength: float = float(ghost.get("alpha", alpha))
		if done_steps < steps.size():
			var playing: Dictionary = mark_of_step(steps[done_steps])
			var parts: Array[StringName] = mark_parts(playing)
			parts.erase(PART_PILL)
			_draw_mark(canvas, playing, parts, cell, origin, form, strength, true)
		var at: Vector2 = ghost.get("at", Vector2.ZERO)
		var facing: Vector2i = ghost.get("dir", Vector2i.ZERO)
		_draw_pill(canvas, cell_rect(at, cell, origin), int(ghost.get("type", 0)), facing, form, pill_alpha(form, strength, true), line_alpha(form, strength, true))

	var tap: Dictionary = pose.get("tap", {})
	if not tap.is_empty():
		var tap_cell: Vector2i = tap.get("pos", NO_CELL)
		BoardMarks.tap_ring(canvas, cell_rect(Vector2(tap_cell), cell, origin).get_center(), cell, float(tap.get("t", 0.0)))

	var hold: Dictionary = pose.get("hold", {})
	if not hold.is_empty():
		var hold_cell: Vector2i = hold.get("pos", NO_CELL)
		BoardMarks.hold_ring(canvas, cell_rect(Vector2(hold_cell), cell, origin).get_center(), cell, float(hold.get("t", 0.0)), float(hold.get("alpha", 1.0)))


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


## The `parts` of `mark` at picture strength `alpha` (`played` as
## line_alpha(): the mark of the step being played, at its ghost's strength),
## all of it at `share` of that (THE HAND-OVER's fades).
static func _draw_mark(canvas: CanvasItem, mark: Dictionary, parts: Array[StringName], cell: float, origin: Vector2, form: StringName, alpha: float, played: bool = false, share: float = 1.0) -> void:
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
	# In the outline form a dim line would lose its contrast: it is whole.
	var dim: Color = ink if form == LookLevel.GHOST_OUTLINE else Color(ink, strength * DIM_SHARE)
	for part: StringName in parts:
		match part:
			PART_SOURCE:
				BoardMarks.dashed_rect(canvas, from_rect.grow(-DIM_EDGE_INSET), dim, width * 0.8, cell)
			PART_ARROW:
				BoardMarks.dashed_arrow(canvas, from_rect.get_center(), rect.get_center(), ink, width, cell)
			PART_EDGE:
				BoardMarks.dashed_rect(canvas, rect.grow(-EDGE_INSET), ink, width, cell)
			PART_DIM_EDGE:
				BoardMarks.dashed_rect(canvas, rect.grow(-DIM_EDGE_INSET), dim, width * 0.8, cell)
			PART_PILL:
				_draw_pill(canvas, rect, int(mark.get("type", 0)), dir, form, pill_alpha(form, alpha, played) * clampf(share, 0.0, 1.0), strength)
			PART_GLYPH:
				BoardMarks.turn_glyph(canvas, rect, ink, width)
			PART_TICK:
				BoardMarks.facing_tick(canvas, rect, dir, ink, width)


## The ghost pill in `rect`: the real operator drawing at `alpha`, and in
## the outline form its outline in focus.ring at `outline_alpha` over it.
static func _draw_pill(canvas: CanvasItem, rect: Rect2, op_type: int, dir: Vector2i, form: StringName, alpha: float, outline_alpha: float) -> void:
	if alpha <= 0.0:
		return
	OperatorView.draw_operator(canvas, rect, op_type, dir, alpha)
	if form != LookLevel.GHOST_OUTLINE or outline_alpha <= 0.0:
		return
	var outline: PackedVector2Array = OperatorView.pill_points(rect, dir)
	if outline.size() < 3:
		return
	outline.append(outline[0])
	canvas.draw_polyline(outline, Color(mark_color(form), outline_alpha), line_width(form), true)
