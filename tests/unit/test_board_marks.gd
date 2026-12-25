extends "res://tests/test_base.gd"
## The shared board marks (src/ui/board_marks.gd): the pure geometry behind
## the move arrow, the turn sign, the head to come and the tap ring. The arrow
## runs beside the pieces, never over anything, and is a cell long at the
## least; the sign and the head stay
## on the glass of their own cell, off the piece's own head, for every turn;
## the ring must grow from
## the tutorial stage's start radius to its end radius and fade to nothing;
## the hold ring is the board's own. Pure geometry: nothing is drawn.

const BoardMarks := preload("res://src/ui/board_marks.gd")
const FollowMarks := preload("res://src/ui/follow_marks.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const CELLS: Array[float] = [24.0, 36.0, 60.0, 104.0]
const WIDTHS: Array[float] = [1.0, 2.0, 3.0, 5.0]
## From the smallest cell of a phone to the largest.
const SIGN_CELLS: Array[float] = [22.0, 26.0, 30.0, 44.0, 62.0, 90.0, 104.0]


func _rect(cell: float) -> Rect2:
	return Rect2(Vector2(3.0, 2.0) * cell, Vector2(cell, cell))


func _inside(rect: Rect2, point: Vector2) -> bool:
	return point.x >= rect.position.x - 0.001 and point.x <= rect.end.x + 0.001 \
		and point.y >= rect.position.y - 0.001 and point.y <= rect.end.y + 0.001


## The turns of a piece that are not none: [the way it faces, the way it must].
func _turns() -> Array[Array]:
	var out: Array[Array] = []
	for have: Vector2i in DIRS:
		for want: Vector2i in DIRS:
			if want != have:
				out.append([have, want])
	return out


## The piece's own white arrow head on the board (OperatorView.draw_marks()).
func _own_head(rect: Rect2, dir: Vector2i) -> PackedVector2Array:
	var facing: Vector2 = Vector2(dir)
	var side: Vector2 = Vector2(-facing.y, facing.x)
	var center: Vector2 = rect.get_center()
	var base: Vector2 = center + facing * rect.size.x * 0.22
	return PackedVector2Array([center + facing * rect.size.x * 0.4, base + side * rect.size.x * 0.17, base - side * rect.size.x * 0.17])


## The least distance between two outlines, 0 where they cross.
func _apart(a: PackedVector2Array, a_closed: bool, b: PackedVector2Array) -> float:
	var least: float = INF
	for i: int in (a.size() if a_closed else a.size() - 1):
		for j: int in b.size():
			var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a[i], a[(i + 1) % a.size()], b[j], b[(j + 1) % b.size()])
			least = minf(least, near[0].distance_to(near[1]))
	for point: Vector2 in a:
		if Geometry2D.is_point_in_polygon(point, b):
			return 0.0
	return least


## THE TURN SIGN: a piece that must turn has a round arrow beside it, inside
## its cell, that runs the way a tap turns a piece (clockwise), with a head
## that reads on a phone. It lies off the piece's own white head and off the
## outline of the head to come, so nothing reads as a piece that sends two
## ways (r17_32-02).
func test_the_turn_sign_runs_round_inside_its_cell() -> void:
	for cell: float in SIGN_CELLS:
		var rect: Rect2 = _rect(cell)
		var glass: Rect2 = Rect2(rect.position + Vector2(cell, cell) * GridCell.GLASS_INSET, Vector2(cell, cell) * (1.0 - 2.0 * GridCell.GLASS_INSET))
		for turn: Array in _turns():
			var have: Vector2i = turn[0]
			var want: Vector2i = turn[1]
			var what: String = "%d px, %s to %s" % [cell, have, want]
			var plan: Dictionary = BoardMarks.turn_sign(rect, have, want)
			var line: PackedVector2Array = plan["line"]
			var head: PackedVector2Array = plan["head"]
			var width: float = plan["width"]
			assert_true(width >= 2.0, "%s: a line of %.1f px" % [what, width])
			var length: float = 0.0
			for i: int in line.size() - 1:
				length += line[i].distance_to(line[i + 1])
				var spin: float = (line[i] - rect.get_center()).cross(line[i + 1] - rect.get_center())
				assert_true(spin > 0.0, "%s: clockwise all along" % what)
			assert_true(length >= cell * 0.4, "%s: a line of %.1f px and its head" % [what, length])
			for point: Vector2 in line:
				assert_true(glass.grow(-width * 0.5).has_point(point), "%s: the line stays on the glass (%s)" % [what, point])
			for point: Vector2 in head:
				assert_true(glass.grow(0.01).has_point(point), "%s: the head stays on the glass (%s in %s)" % [what, point, glass])
			var middle: Vector2 = (head[1] + head[2]) * 0.5
			assert_true(head[0].distance_to(middle) >= 4.0 and head[1].distance_to(head[2]) >= 4.5, "%s: a head of %.1f x %.1f px" % [what, head[0].distance_to(middle), head[1].distance_to(head[2])])
			assert_true((head[0] - middle).normalized().dot((line[line.size() - 1] - line[line.size() - 2]).normalized()) > 0.85, "%s: the head points on along the line" % what)
			var own: PackedVector2Array = _own_head(rect, have)
			var wanted: PackedVector2Array = BoardMarks.wanted_head(rect, want)
			for other: PackedVector2Array in [own, wanted]:
				# Dark between them, half a pixel at the least (the head to
				# come is a line itself).
				var off: float = 0.5 + (BoardMarks.wanted_width(cell) * 0.5 if other == wanted else 0.0)
				assert_true(_apart(line, false, other) >= width * 0.5 + off, "%s: the line keeps off a head (%.1f px)" % [what, _apart(line, false, other)])
				assert_true(_apart(head, true, other) >= off, "%s: its head keeps off one (%.1f px)" % [what, _apart(head, true, other)])


## Half a turn runs from the piece's own head round to the one to come: on the
## side a tap turns it over. A quarter keeps clear of the head to come.
func test_the_turn_sign_stands_on_the_free_side() -> void:
	var rect: Rect2 = _rect(60.0)
	for turn: Array in _turns():
		var have: Vector2i = turn[0]
		var want: Vector2i = turn[1]
		var line: PackedVector2Array = BoardMarks.turn_sign(rect, have, want)["line"]
		var middle: Vector2 = line[line.size() / 2] - rect.get_center()
		if want == -have:
			var next: Vector2i = GameTypes.rotate_cw(have)
			assert_true(middle.dot(Vector2(next)) > 15.0, "%s to %s: over %s" % [have, want, next])
			assert_true((line[line.size() - 1] - line[0]).normalized().dot(Vector2(want)) > 0.8, "%s to %s: it runs there" % [have, want])
		else:
			assert_true(middle.dot(Vector2(want)) < -15.0, "%s to %s: across from the head to come" % [have, want])
	# Not known yet which way (the hint's second press): it stands beside the
	# piece, over the side a tap turns it to.
	var open: PackedVector2Array = BoardMarks.turn_sign(rect, Vector2i.RIGHT, Vector2i.ZERO)["line"]
	assert_true(open[open.size() / 2].y > rect.get_center().y + 15.0, "a turn to anywhere")
	assert_true(BoardMarks.turn_sign(Rect2(), Vector2i.RIGHT, Vector2i.DOWN).is_empty(), "no cell, no sign")


## Moves to a neighbour and along a row or a column; aslant; and to the next
## cell over a corner.
const MOVES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i(3, 0), Vector2i(0, -4), Vector2i(-5, 0)]
const ASLANT: Array[Vector2i] = [Vector2i(-1, 2), Vector2i(2, -1), Vector2i(2, 2), Vector2i(-3, -2), Vector2i(4, 5), Vector2i(-1, 4)]
const CORNERS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
const MOVE_FROM: Vector2i = Vector2i(6, 6)


## THE MOVE ARROW on cells of `cell` px with the now frame round its old cell,
## everything free but `things` and the drawn streams `lines`.
func _arrow(way: Vector2i, cell: float, things: Array[Rect2] = [], lines: Array[PackedVector2Array] = [], keep: PackedVector2Array = PackedVector2Array()) -> PackedVector2Array:
	var free: Callable = func(box: Rect2) -> bool:
		for thing: Rect2 in things:
			if thing.intersects(box):
				return false
		return true
	return BoardMarks.move_arrow(MOVE_FROM, MOVE_FROM + way, cell, _reach(cell), free, lines, keep)


func _reach(cell: float) -> float:
	return BoardMarks.lit_frame_reach(cell, FollowMarks.frame_width(LookLevel.GHOST_GLASS, 0.0, cell))


func _middle(pos: Vector2i, cell: float) -> Vector2:
	return (Vector2(pos) + Vector2(0.5, 0.5)) * cell


## THE MOVE ARROW (A07, r17_32-08, 33-48-3): it runs beside the pieces, from a
## side of the old cell to the same side of the new one: at least a cell long,
## also between two neighbours, off the now frame's line and off both pieces
## whichever way they face.
func test_the_move_arrow_runs_beside_both_cells() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in SIGN_CELLS:
		for way: Vector2i in MOVES:
			var what: String = "%.0f px, %s" % [cell, way]
			var line: PackedVector2Array = _arrow(way, cell)
			if line.size() != 2:
				problems.append("%s: no arrow" % what)
				continue
			var forward: Vector2 = Vector2(way).normalized()
			if (line[1] - line[0]).normalized().dot(forward) < 0.999:
				problems.append("%s: it points another way" % what)
			if line[0].distance_to(line[1]) < cell - 0.01:
				problems.append("%s: only %.0f px long" % [what, line[0].distance_to(line[1])])
			# It starts beside the old cell and ends beside the new one.
			for end: Array in [[line[0], MOVE_FROM], [line[1], MOVE_FROM + way]]:
				var off: Vector2 = (end[0] as Vector2) - _middle(end[1], cell)
				if absf(off.dot(forward)) > cell * 0.35 or absf(off.cross(forward)) > cell * 1.0:
					problems.append("%s: an end %s off its cell" % [what, off])
			var frame: PackedVector2Array = BoardMarks.lit_frame_points(Rect2(Vector2(MOVE_FROM) * cell, Vector2(cell, cell)), FollowMarks.frame_width(LookLevel.GHOST_GLASS, 0.0, cell))
			var dark: float = _apart(line, false, frame) - FollowMarks.frame_width(LookLevel.GHOST_GLASS, 0.0, cell) * 0.5 - BoardMarks.move_width(cell) * 0.5
			if dark < 1.4:
				problems.append("%s: %.1f px from the frame's line" % [what, dark])
			var head: PackedVector2Array = BoardMarks.move_arrow_head(line, cell)
			for pos: Vector2i in [MOVE_FROM, MOVE_FROM + way]:
				for dir: Vector2i in DIRS:
					var pill: PackedVector2Array = OperatorView.pill_points(Rect2(Vector2(pos) * cell, Vector2(cell, cell)), dir)
					var off: float = minf(_apart(line, false, pill) - BoardMarks.move_width(cell) * 0.5, _apart(head, true, pill))
					if off < 1.4:
						problems.append("%s: %.1f px from the piece at %s facing %s" % [what, off, pos, dir])
	assert_true(problems.is_empty(), "%s (%d)" % ["; ".join(problems.slice(0, 6)), problems.size()])
	assert_true(_arrow(Vector2i.ZERO, 50.0).is_empty(), "no way, no arrow")


## Its head is a head on the smallest cells of a phone, and the line a line.
func test_the_move_arrow_reads_on_small_cells() -> void:
	for cell: float in SIGN_CELLS:
		var line: PackedVector2Array = _arrow(Vector2i.RIGHT, cell)
		var head: PackedVector2Array = BoardMarks.move_arrow_head(line, cell)
		assert_eq(head.size(), 3, "%.0f px: a triangle" % cell)
		assert_eq(head[0], line[1], "%.0f px: its tip is the arrow's end" % cell)
		var foot: Vector2 = (head[1] + head[2]) * 0.5
		assert_true(head[0].distance_to(foot) >= 7.0 and head[1].distance_to(head[2]) >= 8.0, "%.0f px: a head of %.0f x %.0f px" % [cell, head[0].distance_to(foot), head[1].distance_to(head[2])])
		assert_true(line[0].distance_to(foot) >= cell * 0.5, "%.0f px: and a shaft of %.0f px" % [cell, line[0].distance_to(foot)])
		assert_true(BoardMarks.move_width(cell) >= 2.0, "%.0f px: a line of %.1f px" % [cell, BoardMarks.move_width(cell)])


## Above a row and right of a column, else on the other side: where nothing
## stands. With one side taken and a small thing at its tip on the other, it
## moves back a little along its way.
func test_the_move_arrow_takes_the_free_side() -> void:
	var cell: float = 60.0
	var way: Vector2i = Vector2i(2, 0)
	var above: PackedVector2Array = _arrow(way, cell)
	assert_true(above[0].y < _middle(MOVE_FROM, cell).y, "above the row")
	var thing: Array[Rect2] = [Rect2(Vector2(MOVE_FROM + Vector2i(1, -1)) * cell, Vector2(cell, cell))]
	var under: PackedVector2Array = _arrow(way, cell, thing)
	assert_true(under.size() == 2 and under[0].y > _middle(MOVE_FROM, cell).y, "a Barrier over the way: under the row")
	var right: PackedVector2Array = _arrow(Vector2i(0, 2), cell)
	assert_true(right[0].x > _middle(MOVE_FROM, cell).x, "right of a column")
	var tag: Array[Rect2] = [Rect2(above[1] - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Rect2(Vector2(MOVE_FROM + Vector2i(1, 1)) * cell, Vector2(cell, cell))]
	var shifted: PackedVector2Array = _arrow(way, cell, tag)
	assert_true(shifted.size() == 2 and shifted[0].y < _middle(MOVE_FROM, cell).y, "a small thing under its tip, a Barrier on the other side: still above")
	assert_true(absf(shifted[0].distance_to(shifted[1]) - cell * 2.0) < 0.01, "and as long")
	for box: Rect2 in BoardMarks.move_arrow_boxes(shifted, cell):
		assert_false(box.intersects(tag[0]), "off it")


## THE SLANTED WAY (fourth phone round, R3-01 and N11): beside the way, as a
## straight one's, both ends of its arrow stood in other cells: on level 14 it
## ended in the empty cell next to the goal, and the piece was dropped there; on
## level 38 it began at an Emitter. It leaves the frame round the old cell and
## ends at the edge of the new one.
func test_a_slanted_arrow_runs_from_the_frame_to_the_goal() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in SIGN_CELLS:
		for way: Vector2i in ASLANT:
			var what: String = "%.0f px, %s" % [cell, way]
			var small: Array[Rect2] = [Rect2((_middle(MOVE_FROM, cell) + _middle(MOVE_FROM + way, cell)) * 0.5 - Vector2(1.0, 1.0), Vector2(2.0, 2.0))]
			for things: Array[Rect2] in [[] as Array[Rect2], small]:
				var line: PackedVector2Array = _arrow(way, cell, things)
				if line.size() != 2:
					problems.append("%s: no arrow" % what)
					continue
				if (line[1] - line[0]).normalized().dot(Vector2(way).normalized()) < 0.999:
					problems.append("%s: it points another way" % what)
				if line[0].distance_to(line[1]) < cell * 0.6:
					problems.append("%s: only %.0f px long" % [what, line[0].distance_to(line[1])])
				for end: Array in [[line[0], MOVE_FROM], [line[1], MOVE_FROM + way]]:
					var square: Rect2 = Rect2(Vector2(end[1] as Vector2i) * cell, Vector2(cell, cell))
					var at: Vector2 = end[0]
					var off: float = at.distance_to(at.clamp(square.position, square.end))
					if off > (maxf(5.0, cell * 0.1) if things.is_empty() else cell * 0.3):
						problems.append("%s: an end %.1f px off its own cell" % [what, off])
				if things.is_empty() and absf((line[0] - _middle(MOVE_FROM, cell)).cross(Vector2(way).normalized())) > 0.01:
					problems.append("%s: not on the line between the two cells" % what)
				for box: Rect2 in BoardMarks.move_arrow_boxes(line, cell):
					if not things.is_empty() and box.intersects(things[0]):
						problems.append("%s: it lies on the thing in its way" % what)
						break
	assert_true(problems.is_empty(), "%s (%d)" % ["; ".join(problems.slice(0, 6)), problems.size()])


## Two cells that touch at a corner leave no room between them: no arrow, and
## the words send the player to the dashed one.
func test_no_arrow_over_a_corner() -> void:
	for cell: float in SIGN_CELLS:
		for way: Vector2i in CORNERS:
			assert_true(_arrow(way, cell).is_empty(), "%.0f px, %s" % [cell, way])


## Where something stands over the near half of the old cell, the arrow of a
## longer way starts past it. A move to the next cell has no such room to give.
func test_the_move_arrow_starts_past_a_neighbour() -> void:
	for cell: float in SIGN_CELLS:
		var things: Array[Rect2] = []
		for side: float in [-0.95, 1.05]:
			things.append(Rect2((Vector2(MOVE_FROM) + Vector2(0.0, side)) * cell, Vector2(0.55, 0.9) * cell))
		var line: PackedVector2Array = _arrow(Vector2i(2, 0), cell, things)
		assert_eq(line.size(), 2, "%.0f px: an arrow past it" % cell)
		assert_true(line[0].distance_to(line[1]) >= cell - 0.01, "%.0f px: a cell long (%.1f px)" % [cell, line[0].distance_to(line[1])])
		var tail: Array[Rect2] = []
		var glass: Rect2 = Rect2(Vector2(cell, cell) * GridCell.GLASS_INSET, Vector2(cell, cell) * (1.0 - 2.0 * GridCell.GLASS_INSET))
		for beside: Vector2i in [Vector2i(-1, -1), Vector2i(-1, 1)]:
			tail.append(Rect2(Vector2(MOVE_FROM + beside) * cell + glass.position, glass.size))
		for next: PackedVector2Array in [_arrow(Vector2i.RIGHT, cell, tail), _arrow(Vector2i.RIGHT, cell)]:
			assert_near(next[0].distance_to(next[1]), cell, "%.0f px: to the next cell it is always a cell long" % cell, 0.01)


## Both sides taken: no arrow. The frame and the ghost say it.
func test_no_move_arrow_where_no_side_is_free() -> void:
	var cell: float = 40.0
	for way: Vector2i in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]:
		var things: Array[Rect2] = []
		var forward: Vector2 = Vector2(way).normalized()
		var middle: Vector2 = (_middle(MOVE_FROM, cell) + _middle(MOVE_FROM + way, cell)) * 0.5
		if way.x != 0 and way.y != 0:
			assert_true(_arrow(way, cell, [Rect2(middle - Vector2(cell, cell) * 0.45, Vector2(cell, cell) * 0.9)]).is_empty(), "%s: a piece between them" % way)
			continue
		for side: float in [-1.0, 1.0]:
			things.append(Rect2(middle + forward.orthogonal() * side * cell * 0.85 - Vector2(cell, cell) * 0.45, Vector2(cell, cell) * 0.9))
		assert_true(_arrow(way, cell, things).is_empty(), "%s: none" % way)


## It never runs along a stream. A stream that crosses its way it may cross,
## with its shaft: its head stands clear of the line where it can.
func test_the_move_arrow_does_not_lie_along_a_stream() -> void:
	for cell: float in SIGN_CELLS:
		var way: Vector2i = Vector2i(3, 0)
		var free: PackedVector2Array = _arrow(way, cell)
		var stream: PackedVector2Array = PackedVector2Array([free[1] + Vector2(cell, 1.0), free[0] + Vector2(-cell, 1.0)])
		var under: PackedVector2Array = _arrow(way, cell, [], [stream])
		assert_true(under.size() == 2 and under[0].y > _middle(MOVE_FROM, cell).y, "%.0f px: a stream runs there, so the other side" % cell)
		var other: PackedVector2Array = PackedVector2Array([Vector2(stream[0].x, under[0].y), Vector2(stream[1].x, under[0].y)])
		assert_true(_arrow(way, cell, [], [stream, other]).is_empty(), "%.0f px: one on each side: none" % cell)
		var goal: Vector2 = _middle(MOVE_FROM + way, cell)
		var across: PackedVector2Array = PackedVector2Array([goal - Vector2(0.0, cell * 2.0), goal + Vector2(0.0, cell * 2.0)])
		var head: PackedVector2Array = BoardMarks.move_arrow_head(_arrow(way, cell, [], [across]), cell)
		assert_eq(head.size(), 3, "%.0f px: a stream across the new cell takes no arrow away" % cell)
		assert_true(head[0].x < goal.x - 1.5 or head[1].x > goal.x + 1.5, "%.0f px: its head stands beside that line" % cell)


## Where one side is clear of every stream it takes that one: on level 48 its
## shaft lay on the end of the stream that comes down to the framed piece, and
## the side below was empty. Streams on both sides: the usual side.
func test_the_move_arrow_takes_the_side_no_stream_crosses() -> void:
	for cell: float in SIGN_CELLS:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i(3, 0)]:
			var from: Vector2 = _middle(MOVE_FROM, cell)
			var down: PackedVector2Array = PackedVector2Array([from - Vector2(0.0, cell * 3.0), from - Vector2(0.0, _reach(cell) + 1.5)])
			var up: PackedVector2Array = PackedVector2Array([from + Vector2(0.0, cell * 3.0), from + Vector2(0.0, _reach(cell) + 1.5)])
			var under: PackedVector2Array = _arrow(way, cell, [], [down])
			assert_true(under.size() == 2 and under[0].y > from.y, "%.0f px, %s: a stream comes from above, so it runs below" % [cell, way])
			assert_true(_arrow(way, cell, [], [up])[0].y < from.y, "%.0f px, %s: one from below: above, as ever" % [cell, way])
			assert_true(_arrow(way, cell, [], [down, up])[0].y < from.y, "%.0f px, %s: one from each side: above" % [cell, way])


## Its head has a least size: on a small cell it is wider than the dark beside
## the frame, so it may only stand where the frame's corner is round (level 55
## wave 2 on the smallest phone: a stream on each side, and the head on the
## frame's line).
func test_the_head_of_the_move_arrow_is_off_the_frame() -> void:
	for cell: float in SIGN_CELLS:
		var round_by: float = cell * GridCell.GLASS_RADIUS
		var from: Vector2 = _middle(MOVE_FROM, cell)
		for way: Vector2i in MOVES + ASLANT:
			var goal: Vector2 = _middle(MOVE_FROM + way, cell)
			var beside: Vector2 = Vector2(way).normalized().orthogonal() * cell * 3.0
			for streams: Array[PackedVector2Array] in [[] as Array[PackedVector2Array], [PackedVector2Array([from - beside, from + beside])] as Array[PackedVector2Array], [PackedVector2Array([goal - beside, goal + beside])] as Array[PackedVector2Array]]:
				for point: Vector2 in BoardMarks.move_arrow_head(_arrow(way, cell, [], streams), cell):
					var out: Vector2 = ((point - from).abs() - Vector2(1.0, 1.0) * (_reach(cell) - round_by)).max(Vector2.ZERO)
					assert_true(out.length() >= round_by, "%.0f px, %s: off the frame by %.1f px" % [cell, way, out.length() - round_by])


## The arrow stays where it is while that place is free: a cross that moves
## elsewhere does not make it jump.
func test_the_move_arrow_stays_while_its_place_is_free() -> void:
	var cell: float = 60.0
	var way: Vector2i = Vector2i(2, 0)
	var above: PackedVector2Array = _arrow(way, cell)
	var thing: Array[Rect2] = [Rect2(above[1] - Vector2(20.0, 20.0), Vector2(40.0, 40.0))]
	var under: PackedVector2Array = _arrow(way, cell, thing)
	assert_true(under[0].y > above[0].y)
	assert_eq(_arrow(way, cell, [], [], under), under, "free again above: it stays under the row")
	assert_eq(_arrow(way, cell, thing, [], above), under, "its place is taken: the other side")



## THE HEAD TO COME is an outline: dark inside, on the side the piece must
## face, whole on the glass of its cell.
func test_the_head_to_come_is_an_outline() -> void:
	for cell: float in SIGN_CELLS:
		var rect: Rect2 = _rect(cell)
		var glass: Rect2 = Rect2(rect.position + Vector2(cell, cell) * GridCell.GLASS_INSET, Vector2(cell, cell) * (1.0 - 2.0 * GridCell.GLASS_INSET))
		for dir: Vector2i in DIRS:
			var head: PackedVector2Array = BoardMarks.wanted_head(rect, dir)
			assert_eq(head.size(), 3, "a triangle (%d px, %s)" % [cell, dir])
			var facing: Vector2 = Vector2(dir)
			var tip: float = (head[0] - rect.get_center()).dot(facing)
			var base_a: float = (head[1] - rect.get_center()).dot(facing)
			var base_b: float = (head[2] - rect.get_center()).dot(facing)
			assert_true(tip > base_a and tip > base_b, "the tip leads in %s" % dir)
			assert_near(base_a, base_b, "the base is square to the facing", 0.001)
			assert_near((head[0] - rect.get_center()).cross(facing), 0.0, "the tip is on the cell's axis", 0.001)
			assert_true(tip > cell * 0.35, "at the cell's own edge (%s)" % dir)
			for point: Vector2 in head:
				assert_true(glass.grow(-BoardMarks.wanted_width(cell) * 0.5).has_point(point), "on the glass (%d px, %s)" % [cell, dir])
			# Dark inside: the middle of the triangle is farther from its
			# sides than the line covers, by a pixel (three on a phone).
			var heart: Vector2 = (head[0] + head[1] + head[2]) / 3.0
			var open: float = INF
			for i: int in 3:
				open = minf(open, heart.distance_to(Geometry2D.get_closest_point_to_segment(heart, head[i], head[(i + 1) % 3])))
			assert_true(open - BoardMarks.wanted_width(cell) * 0.5 >= 0.8, "%d px: hollow (%.1f px)" % [cell, open - BoardMarks.wanted_width(cell) * 0.5])
	assert_eq(BoardMarks.wanted_head(_rect(60.0), Vector2i.ZERO).size(), 0, "no facing, no head")


## Half a turn puts it on the side where the piece's sign stands: more than
## half of that arm of the Kin's plus stays in sight, else the framed piece
## reads as another sign (from the 30 px cells of a small phone up; on the
## smallest the head's own dark middle comes first).
func test_the_head_to_come_leaves_the_sign_readable() -> void:
	for cell: float in SIGN_CELLS:
		if cell < 30.0:
			continue
		var rect: Rect2 = _rect(cell)
		for dir: Vector2i in DIRS:
			var head: PackedVector2Array = BoardMarks.wanted_head(rect, dir)
			var inner: float = (head[1] - rect.get_center()).dot(Vector2(dir)) - (BoardMarks.wanted_width(cell) + BoardMarks._mark_backing(cell)) * 0.5
			# The sign stands a little behind the middle (OperatorView.draw_marks()).
			var middle: float = cell * 0.11
			var seen: float = (inner - middle) / OperatorView.sign_arm(cell, GameTypes.OpType.ADDER, true)
			assert_true(seen > 0.55, "%.0f px, %s: %d%% of the arm" % [cell, dir, roundi(seen * 100.0)])


func test_no_head_to_come_without_a_cell() -> void:
	assert_eq(BoardMarks.wanted_head(_rect(60.0), Vector2i.ZERO).size(), 0, "no facing, no head")
	assert_eq(BoardMarks.wanted_head(Rect2(), Vector2i.RIGHT).size(), 0, "no cell, no head")


func test_tap_ring_grows_and_fades() -> void:
	assert_near(BoardMarks.tap_ring_radius(60.0, 0.0), 60.0 * 0.16, "the tutorial stage's start radius")
	assert_near(BoardMarks.tap_ring_radius(60.0, 1.0), 60.0 * 0.5, "the tutorial stage's end radius")
	assert_near(BoardMarks.tap_ring_radius(60.0, 4.0), 60.0 * 0.5, "t is held to 0..1")
	assert_near(BoardMarks.tap_ring_radius(60.0, -1.0), 60.0 * 0.16, "t is held to 0..1")
	assert_near(BoardMarks.tap_ring_alpha(0.0), 1.0, "full at the tap")
	assert_near(BoardMarks.tap_ring_alpha(1.0), 0.0, "gone at the end")
	var last: float = 2.0
	for i: int in 11:
		var alpha: float = BoardMarks.tap_ring_alpha(float(i) / 10.0)
		assert_true(alpha < last, "the ring only fades (t %s)" % (float(i) / 10.0))
		last = alpha


## Its lines get thinner with the cell: 3 px on a 30 px cell made a white disc
## of it, over the sign and the arrow of the very piece the tap turns.
func test_the_tap_ring_is_a_ring_on_a_small_cell_too() -> void:
	for cell: float in [60.0, 75.0, 104.0]:
		assert_near(BoardMarks.tap_ring_width(cell), 3.0, "%d px: as it was" % cell)
	for cell: float in [15.0, 22.0, 30.0, 44.0]:
		var width: float = BoardMarks.tap_ring_width(cell)
		assert_true(width >= 1.0 and width < 3.0, "%d px: %.2f px" % [cell, width])
		assert_true(width <= cell * 0.07, "%d px: a thin line (%.2f px)" % [cell, width])
		# At the tap itself there is dark between the dot and the ring.
		var inside: float = BoardMarks.tap_ring_radius(cell, 0.0) - width * 0.5
		assert_true(inside >= cell * BoardMarks.TAP_DOT, "%d px: the ring starts outside the dot (%.2f, %.2f)" % [cell, inside, cell * BoardMarks.TAP_DOT])


## The ready halo (GameBoard OBSERVER TAP): light round an Observer's
## outline, none on the Observer, falling to nothing; round a text in its
## corner ("O2") it fades out (phone audit #5: the glow lay over the tag).
func test_the_halo_is_outside_its_box_and_off_a_text() -> void:
	var color: Color = Color(1.0, 0.95, 0.85, 0.6)
	for cell: float in [15.0, 30.0, 60.0, 104.0]:
		for radius: float in [cell * 0.16, cell * 0.43]:
			for tag: Rect2 in [Rect2(), Rect2(cell * 0.03, cell * 0.04, cell * 0.24, cell * 0.14)]:
				var what: String = "%d px, corners %.1f, tag %s" % [cell, radius, tag]
				var box: Rect2 = Rect2(cell * 0.07, cell * 0.07, cell * 0.86, cell * 0.86)
				var mesh: LineMesh = LineMesh.new(0.5)
				BoardMarks.add_halo(mesh, box, radius, 8.0, color, tag)
				assert_true(mesh.points.size() > 0 and mesh.points.size() % 3 == 0 and mesh.points.size() == mesh.colors.size(), "%s: a triangle list" % what)
				var outline: PackedVector2Array = GridCell.rounded_points(box.grow(-0.1), maxf(radius - 0.1, 0.0))
				var most: float = 0.0
				for i: int in mesh.points.size():
					var at: Vector2 = mesh.points[i]
					var alpha: float = mesh.colors[i].a
					most = maxf(most, alpha)
					assert_false(Geometry2D.is_point_in_polygon(at, outline), "%s: nothing on the Observer (%s)" % [what, at])
					assert_true(box.grow(8.01).has_point(at), "%s: 8 px out at most (%s)" % [what, at])
					assert_true(alpha <= color.a + 0.001, "%s: never brighter than it was given" % what)
					if tag.has_area() and tag.grow(1.0).has_point(at):
						assert_near(alpha, 0.0, "%s: no light on the text (%s)" % [what, at])
				assert_near(most, color.a, "%s: full elsewhere" % what)
				# Whole triangles stay off the text: their light at its corners.
				if tag.has_area():
					for corner: Vector2 in [tag.position, tag.end, Vector2(tag.position.x, tag.end.y), Vector2(tag.end.x, tag.position.y), tag.get_center()]:
						assert_true(_light_at(mesh, corner) <= color.a * 0.12, "%s: %.3f of light at %s" % [what, _light_at(mesh, corner), corner])


## The alpha of the triangle list `mesh` at `at` (0 outside it).
func _light_at(mesh: LineMesh, at: Vector2) -> float:
	var out: float = 0.0
	for i: int in range(0, mesh.points.size(), 3):
		var a: Vector2 = mesh.points[i]
		var b: Vector2 = mesh.points[i + 1]
		var c: Vector2 = mesh.points[i + 2]
		var area: float = (b - a).cross(c - a)
		if absf(area) < 0.0001:
			continue
		var u: float = (b - at).cross(c - at) / area
		var v: float = (c - at).cross(a - at) / area
		var w: float = 1.0 - u - v
		if u >= -0.0001 and v >= -0.0001 and w >= -0.0001:
			out = maxf(out, mesh.colors[i].a * u + mesh.colors[i + 1].a * v + mesh.colors[i + 2].a * w)
	return out


func test_a_halo_with_no_light_or_no_room_is_nothing() -> void:
	var mesh: LineMesh = LineMesh.new(0.5)
	BoardMarks.add_halo(mesh, Rect2(0, 0, 40, 40), 6.0, 8.0, Color(1, 1, 1, 0))
	BoardMarks.add_halo(mesh, Rect2(0, 0, 40, 40), 6.0, 0.0, Color.WHITE)
	BoardMarks.add_halo(mesh, Rect2(), 6.0, 8.0, Color.WHITE)
	assert_true(mesh.is_empty())


## BoardMarks' hold ring is the board's own hold-to-remove ring
## (GameBoard._hold_ring_width() / hold_ring_rect()): the same stroke and
## radius, and its stroke stays inside the cell. (The board draws that ring
## on every hold with its own code; the follow-me demo drew this copy round
## a removal until THE TAP CYCLE, 2026-12-17, and now taps.)
func test_hold_ring_is_the_boards_and_stays_in_its_cell() -> void:
	const UiStyle := preload("res://src/ui/ui_style.gd")
	for cell: float in CELLS:
		var width: float = BoardMarks.hold_ring_width(cell)
		assert_near(width, minf(float(UiStyle.px(3)), maxf(1.0, cell * 0.1)), "the board's stroke at %s px" % cell)
		var radius: float = BoardMarks.hold_ring_radius(cell)
		assert_near(radius, minf(cell * 0.46, cell * 0.5 - width * 0.5), "the board's radius at %s px" % cell)
		assert_true(radius + width * 0.5 <= cell * 0.5 + 0.001, "the stroke stays inside a %s px cell" % cell)
		assert_true(radius > 0.0)


func test_ring_points_lie_on_the_cursor_ring_inside_the_glass() -> void:
	for cell: float in CELLS:
		var rect: Rect2 = Rect2(Vector2(cell * 2.0, cell), Vector2(cell, cell))
		var glass: Rect2 = GridCell.glass_rect(rect.size)
		glass.position += rect.position
		for width: float in WIDTHS:
			var points: PackedVector2Array = BoardMarks.ring_points(rect, width)
			assert_true(points.size() > 4, "cell %.0f width %.0f: a ring" % [cell, width])
			assert_eq(points[0], points[points.size() - 1], "closed")
			for point: Vector2 in points:
				assert_true(glass.grow(-width * 0.5 + 0.01).has_point(point), "cell %.0f width %.0f: its outer edge on the glass edge (%s)" % [cell, width, point])
			var inner: PackedVector2Array = BoardMarks.ring_points(rect, width, width)
			for point: Vector2 in inner:
				assert_true(glass.grow(-width * 1.5 + 0.01).has_point(point), "an inset ring lies further in")


## THE LIT FRAME (phone audit F3): the now frame's glass form is ONE line in
## ONE colour just inside the glass edge and a glow outside it: nothing dark,
## nothing inside the line (the old frame's backing and inner band read as a
## second square), and nowhere more ink than one coat (its wide lines ran
## over themselves in the corners and read as scratches).
func test_a_lit_frame_is_one_line_with_its_glow_outside() -> void:
	const FEATHER: float = 0.5
	var ink: Color = Color(1.0, 0.95, 0.88, 1.0)
	for cell: float in [22.0, 30.0, 50.0, 104.0]:
		var rect: Rect2 = Rect2(Vector2(cell * 2.0, cell), Vector2(cell, cell))
		var glass: Rect2 = GridCell.glass_rect(rect.size)
		glass.position += rect.position
		var width: float = minf(3.0, cell * 0.06)
		for glow: float in [0.0, 0.3]:
			var mesh: LineMesh = BoardMarks.lit_frame_mesh(rect, width, ink, glow, FEATHER)
			assert_false(mesh.is_empty(), "cell %.0f: drawn" % cell)
			# The line stands off the glass (phone audit 2026-12-22, F4: a piece
			# in the cell never touches it), the glow runs out from it.
			var line_to: float = BoardMarks.lit_frame_reach(cell, width) - glass.size.x * 0.5
			var reach: float = BoardMarks.lit_glow_reach(cell) if glow > 0.0 else line_to + FEATHER
			assert_true(line_to > width and line_to < BoardMarks.lit_glow_reach(cell), "cell %.0f: the line off the glass (%.2f), inside its glow" % [cell, line_to - width])
			var farthest: float = 0.0
			for i: int in mesh.points.size():
				var point: Vector2 = mesh.points[i]
				var tint: Color = mesh.colors[i]
				assert_true(is_equal_approx(tint.r, ink.r) and is_equal_approx(tint.g, ink.g) and is_equal_approx(tint.b, ink.b), "cell %.0f: one colour, nothing dark" % cell)
				var out: float = _out_of_glass(glass, cell * GridCell.GLASS_RADIUS, point)
				assert_true(out >= line_to - width - FEATHER - 0.05, "cell %.0f: nothing inside the line (%.2f px off the glass)" % [cell, out])
				assert_true(out <= reach + 0.25, "cell %.0f: the glow ends at its reach (%.2f px out)" % [cell, out])
				farthest = maxf(farthest, maxf(glass.position.x - point.x, point.x - glass.end.x))
				if out > line_to + FEATHER + 0.25:
					assert_true(tint.a <= glow * 0.7, "cell %.0f: the glow is softer than the line (%.2f)" % [cell, tint.a])
			assert_near(farthest, reach, "cell %.0f: it reaches %.1f px out" % [cell, reach], 0.1)
			var most: float = _most_ink(mesh, rect.grow(reach))
			assert_true(most <= 1.0 + glow + 0.05, "cell %.0f glow %.1f: one coat of ink, also in the corners (%.2f)" % [cell, glow, most])


## How far (px) `point` is outside the glass square `glass` with corners of
## `radius` (negative: inside).
func _out_of_glass(glass: Rect2, radius: float, point: Vector2) -> float:
	var half: Vector2 = glass.size * 0.5
	var q: Vector2 = (point - glass.get_center()).abs() - half + Vector2(radius, radius)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius


## The most ink a point of `area` gets from `mesh`: the summed alpha of the
## triangles over it, over a fine grid of points off the triangles' edges.
func _most_ink(mesh: LineMesh, area: Rect2) -> float:
	var most: float = 0.0
	var step: float = maxf(area.size.x / 61.0, 0.7)
	var y: float = area.position.y + 0.137
	while y < area.end.y:
		var x: float = area.position.x + 0.173
		while x < area.end.x:
			var ink: float = 0.0
			var point: Vector2 = Vector2(x, y)
			for i: int in range(0, mesh.points.size(), 3):
				var a: Vector2 = mesh.points[i]
				var b: Vector2 = mesh.points[i + 1]
				var c: Vector2 = mesh.points[i + 2]
				if maxf(a.x, maxf(b.x, c.x)) < x or minf(a.x, minf(b.x, c.x)) > x or maxf(a.y, maxf(b.y, c.y)) < y or minf(a.y, minf(b.y, c.y)) > y:
					continue
				var whole: float = (b - a).cross(c - a)
				if absf(whole) < 0.000001:
					continue
				var u: float = (b - point).cross(c - point) / whole
				var v: float = (c - point).cross(a - point) / whole
				var w: float = 1.0 - u - v
				if u > 0.0001 and v > 0.0001 and w > 0.0001:
					ink += mesh.colors[i].a * u + mesh.colors[i + 1].a * v + mesh.colors[i + 2].a * w
			most = maxf(most, ink)
			x += step
		y += step
	return most


## High contrast keeps two lines, told from the cursor's ring by shape.
func test_a_solid_frame_is_solid_and_differs_by_shape() -> void:
	var contrast: Array[Dictionary] = BoardMarks.solid_frame_lines(6.0)
	var parts: Array[StringName] = []
	for line: Dictionary in contrast:
		parts.append(line["part"])
	assert_eq(parts, [&"backing", &"line", &"gap", &"inner"] as Array[StringName], "high contrast: a second inner line")
	for line: Dictionary in contrast:
		if line["part"] == &"line":
			assert_eq(line["inset"], 0.0, "the line's outer edge on the glass edge, as the cursor ring's")
		if line["part"] == &"inner":
			assert_true(float(line["width"]) >= 1.5 and float(line["inset"]) > 6.0, "the inner line inside, apart from the line")


## The dark line under a mark comes and goes with the mark: one that stood at
## once in full drew a black square round a cell whose dashes were not there
## yet, and over the cross beside it.
func test_the_dark_line_under_a_mark_comes_and_goes_with_it() -> void:
	for strength: float in [0.6, 0.7, 0.85]:
		assert_near(BoardMarks.backing_color(strength, 0.0).a, 0.0, "no mark, nothing dark")
		var last: float = 0.0
		for i: int in range(1, 21):
			var dark: float = BoardMarks.backing_color(strength, float(i) / 20.0).a
			assert_true(dark >= last and dark <= strength + 0.0001, "%.2f: it only grows (%.2f after %.2f)" % [strength, dark, last])
			last = dark
		var least: float = FollowPlan.STILL_ALPHA * FollowMarks.LINE_GAIN * FollowMarks.DIM_SHARE
		assert_near(BoardMarks.backing_color(strength, least).a, strength, "whole under the dimmest mark that stands (%.2f)" % least)
		assert_true(BoardMarks.backing_color(strength, least * 0.5).a < strength * 0.6, "and half under one half way up")
