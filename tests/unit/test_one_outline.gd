extends "res://tests/test_base.gd"
## One outline at most on a cell (phone audit 2026-12-22, F4). A placed piece
## that was just tapped wore three: the white line on its pill (which hid the
## pill's colour), the keyboard cursor's square ring and, in the follow-me
## demo, the now frame. Now a cell shows one of them: the now frame, else the
## current piece's own line, else the cursor's ring
## (BoardMarks.outline_on()). Here: that order, and the geometry that keeps
## each of them clear of the piece: the current piece's line runs OUTSIDE its
## coloured rim (OperatorView.outline_points()), the now frame in the gutter
## round the cell's glass (BoardMarks.lit_frame_points()), and neither lies on
## a neighbour's glass. tests/ui/test_board_look_smoke.gd holds it on the
## real board.

const BoardMarks := preload("res://src/ui/board_marks.gd")
const FollowMarks := preload("res://src/ui/follow_marks.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const HERE: Vector2i = Vector2i(1, 1)
const THERE: Vector2i = Vector2i(2, 1)
const NOWHERE: Vector2i = Vector2i(-1, -1)
const CELLS: Array[float] = [22.0, 26.0, 30.0, 40.0, 50.0, 72.0, 104.0]
const DIRS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]


func test_a_cell_shows_the_first_of_frame_piece_and_cursor() -> void:
	assert_eq(BoardMarks.outline_on(HERE, HERE, HERE, HERE), BoardMarks.OUTLINE_FRAME, "all three: the now frame")
	assert_eq(BoardMarks.outline_on(HERE, NOWHERE, HERE, HERE), BoardMarks.OUTLINE_PIECE, "the current piece under the cursor: its own line")
	# Fourth phone round, R3-06: "the framed Kin", and two Kins had a white line.
	assert_eq(BoardMarks.outline_on(HERE, THERE, HERE, NOWHERE), BoardMarks.OUTLINE_NONE, "the frame stands on another cell: the current piece has no line")
	assert_eq(BoardMarks.outline_on(HERE, THERE, HERE, HERE), BoardMarks.OUTLINE_CURSOR, "and with keys the cursor on it is a ring")
	assert_eq(BoardMarks.outline_on(HERE, HERE, THERE, HERE), BoardMarks.OUTLINE_FRAME, "the cursor on the framed cell: the frame")
	assert_eq(BoardMarks.outline_on(HERE, NOWHERE, THERE, HERE), BoardMarks.OUTLINE_CURSOR, "the cursor alone: its ring")
	assert_eq(BoardMarks.outline_on(HERE, NOWHERE, THERE, NOWHERE), BoardMarks.OUTLINE_NONE, "none of them here")
	assert_eq(BoardMarks.outline_on(NOWHERE, NOWHERE, NOWHERE, NOWHERE), BoardMarks.OUTLINE_NONE, "no cell, no outline")


## The line of the current piece: outside the rim with a dark gap, so the
## piece keeps its colour; thin; off the neighbours' glass.
func test_the_current_pieces_line_leaves_its_rim_free() -> void:
	for cell: float in CELLS:
		var rect: Rect2 = Rect2(Vector2(cell, cell), Vector2(cell, cell))
		for ring_width: float in [0.0, float(UiStyle.BORDER_FOCUS), float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST)]:
			var width: float = OperatorView.outline_width(cell, ring_width)
			assert_true(width >= 1.5, "cell %.0f: a line that shows (%.2f)" % [cell, width])
			assert_true(width <= maxf(1.5, cell * 0.1) and width <= maxf(3.0, ring_width), "cell %.0f ring %.0f: a thin line (%.2f)" % [cell, ring_width, width])
			for dir: Vector2i in DIRS:
				var pill: PackedVector2Array = OperatorView.pill_points(rect, dir)
				var line: PackedVector2Array = OperatorView.outline_points(rect, dir, width)
				assert_eq(line[0], line[line.size() - 1], "a closed line")
				var gap: float = INF
				for point: Vector2 in line:
					assert_false(Geometry2D.is_point_in_polygon(point, pill), "cell %.0f %s: never on the pill" % [cell, dir])
					gap = minf(gap, _to_edge(point, pill) - width * 0.5)
					var reach: Vector2 = (point - rect.get_center()).abs() + Vector2(width, width) * 0.5
					assert_true(maxf(reach.x, reach.y) <= cell * (0.5 + GridCell.GLASS_INSET) + 0.05, "cell %.0f %s: off the neighbour's glass (%s)" % [cell, dir, reach])
				assert_true(gap >= 0.4, "cell %.0f %s: a dark gap before it (%.2f px)" % [cell, dir, gap])


## With the keyboard's cursor on it the piece's line is the focus mark: at
## least as heavy as the cursor's ring wherever the cell has the room.
func test_the_focused_pieces_line_is_as_heavy_as_the_ring() -> void:
	for ring_width: int in [UiStyle.BORDER_FOCUS, UiStyle.BORDER_FOCUS_HIGH_CONTRAST]:
		assert_true(OperatorView.outline_width(50.0, float(ring_width)) >= float(ring_width), "50 px: %d px" % ring_width)
		assert_true(OperatorView.outline_width(26.0, float(ring_width)) >= OperatorView.outline_width(26.0), "never thinner for having the focus")


## The now frame in the glass form: outside the glass, so a piece in the cell
## (0.86 of it long) never touches the line.
func test_the_now_frame_runs_round_the_glass() -> void:
	for cell: float in CELLS:
		var rect: Rect2 = Rect2(Vector2(cell, 0.0), Vector2(cell, cell))
		var width: float = FollowMarks.frame_width(LookLevel.GHOST_GLASS, 3.0, cell)
		var glass: Rect2 = GridCell.glass_rect(rect.size)
		glass.position += rect.position
		var line: PackedVector2Array = BoardMarks.lit_frame_points(rect, width)
		assert_eq(line[0], line[line.size() - 1], "a closed line")
		for point: Vector2 in line:
			assert_true(_out_of(glass, cell * GridCell.GLASS_RADIUS, point) - width * 0.5 >= 0.3, "cell %.0f: outside the glass, corners too (%s)" % [cell, point])
		var box: Rect2 = Rect2(line[0], Vector2.ZERO)
		for point: Vector2 in line:
			box = box.expand(point)
		assert_true(box.grow(-width * 0.5).encloses(glass.grow(0.3)), "cell %.0f: a gap between the glass and the line" % cell)
		assert_true(rect.grow(cell * GridCell.GLASS_INSET).encloses(box.grow(width * 0.5)), "cell %.0f: off the neighbours' glass" % cell)


## How far (px) `point` is outside `glass`, whose corners have `radius`.
static func _out_of(glass: Rect2, radius: float, point: Vector2) -> float:
	var q: Vector2 = (point - glass.get_center()).abs() - glass.size * 0.5 + Vector2(radius, radius)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius


static func _to_edge(point: Vector2, outline: PackedVector2Array) -> float:
	var best: float = INF
	for i: int in outline.size():
		best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()])))
	return best
