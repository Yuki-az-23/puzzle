extends "res://tests/test_base.gd"
## StreamPaths (src/main/stream_paths.gd; phone audit F8): lanes for streams
## that run against each other, lines that stop at what their cells draw and
## at their cross, and the places a cross or a note tries.

const StreamPaths := preload("res://src/main/stream_paths.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")

const R: Vector2i = Vector2i(1, 0)
const L: Vector2i = Vector2i(-1, 0)
const D: Vector2i = Vector2i(0, 1)


func _run(from: Vector2i, dir: Vector2i, cells: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in cells:
		out.append({"from": from + dir * i, "to": from + dir * (i + 1), "type": 0, "exit": false})
	return out


## Two streams against each other on one row run side by side, each on the
## right of its own way, over the whole of their straight runs (#74, #134).
func test_streams_against_each_other_have_their_own_lanes() -> void:
	var segments: Array[Dictionary] = _run(Vector2i(0, 2), R, 6)
	segments.append_array(_run(Vector2i(6, 2), L, 3))
	segments.append_array(_run(Vector2i(4, 0), D, 5))
	var sides: Array[Vector2] = StreamPaths.lanes(segments)
	assert_eq(sides.size(), segments.size())
	for i: int in 6:
		assert_eq(sides[i], Vector2(0.0, 1.0), "to the right: every cell of the run shifts down, also where nothing meets it (%d)" % i)
	for i: int in range(6, 9):
		assert_eq(sides[i], Vector2(0.0, -1.0), "to the left: up")
	for i: int in range(9, 14):
		assert_eq(sides[i], Vector2.ZERO, "a stream that only crosses them keeps the middle")
	for cell: float in [22.0, 28.0, 50.0, 104.0]:
		var apart: float = StreamPaths.lane_offset(cell) * 2.0
		assert_true(apart >= 6.0, "%d px: two 3 px lines with their dark lines stay apart (%.1f)" % [cell, apart])
		assert_true(StreamPaths.lane_offset(cell) <= cell * 0.16, "%d px: and near the middle of their cells" % cell)


func test_a_lone_stream_and_one_that_turns_back_beside_itself_keep_the_middle() -> void:
	assert_eq(StreamPaths.lanes(_run(Vector2i(0, 0), R, 3)), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2])
	var there_and_back: Array[Dictionary] = _run(Vector2i(0, 0), R, 3)
	there_and_back.append_array(_run(Vector2i(3, 1), L, 3))
	for side: Vector2 in StreamPaths.lanes(there_and_back):
		assert_eq(side, Vector2.ZERO, "another row is another line")


## The segments come in the order the particles moved: a run is found from
## any of its cells.
func test_lanes_do_not_depend_on_the_order() -> void:
	var segments: Array[Dictionary] = _run(Vector2i(0, 0), R, 5)
	segments.append_array(_run(Vector2i(5, 0), L, 1))
	var turned: Array[Dictionary] = segments.duplicate()
	turned.reverse()
	var sides: Array[Vector2] = StreamPaths.lanes(turned)
	for i: int in turned.size():
		var dir: Vector2i = (turned[i]["to"] as Vector2i) - (turned[i]["from"] as Vector2i)
		assert_eq(sides[i], Vector2(0.0, float(dir.x)), "segment %d" % i)


## A line stops at what its two cells draw (#120, #133).
func test_a_line_is_cut_back_at_both_ends() -> void:
	assert_eq(StreamPaths.line_ends(Vector2(0, 0), Vector2(50, 0), 12.0, 0.0), PackedVector2Array([Vector2(12, 0), Vector2(50, 0)]))
	assert_eq(StreamPaths.line_ends(Vector2(0, 50), Vector2(0, 0), 10.0, 15.0), PackedVector2Array([Vector2(0, 40), Vector2(0, 15)]))
	assert_eq(StreamPaths.line_ends(Vector2(0, 0), Vector2(28, 0), 14.0, 13.5).size(), 0, "nothing left between two pieces side by side")
	assert_eq(StreamPaths.line_ends(Vector2(3, 3), Vector2(3, 3), 0.0, 0.0).size(), 0, "no length, no line")


## A path never runs on past its cross (#15, #67).
func test_a_line_ends_at_its_cross() -> void:
	var line: PackedVector2Array = PackedVector2Array([Vector2(10, 5), Vector2(60, 5)])
	assert_eq(StreamPaths.cut_at(line, Vector2.RIGHT, Vector2(40, 5)), PackedVector2Array([Vector2(10, 5), Vector2(40, 5)]))
	assert_eq(StreamPaths.cut_at(line, Vector2.RIGHT, Vector2(70, 5)), line, "a cross further on leaves it whole")
	assert_eq(StreamPaths.cut_at(line, Vector2.RIGHT, Vector2(4, 5)).size(), 0, "a cross before it: no line")
	assert_eq(StreamPaths.cut_at(PackedVector2Array([Vector2(0, 90), Vector2(0, 20)]), Vector2.UP, Vector2(0, 50)), PackedVector2Array([Vector2(0, 90), Vector2(0, 50)]))
	assert_eq(StreamPaths.cut_at(PackedVector2Array(), Vector2.UP, Vector2.ZERO).size(), 0)


func test_the_arrow_head_stands_on_what_is_left_of_its_line() -> void:
	var start: Vector2 = Vector2(0, 0)
	var end: Vector2 = Vector2(100, 0)
	assert_eq(StreamPaths.arrow_middle(PackedVector2Array([start, end]), start, end, 12.0), Vector2(62, 0), "its usual place")
	assert_eq(StreamPaths.arrow_middle(PackedVector2Array([start, Vector2(40, 0)]), start, end, 12.0), Vector2(20, 0), "cut before it: the middle")
	assert_eq(StreamPaths.arrow_middle(PackedVector2Array([start, Vector2(10, 0)]), start, end, 12.0), Vector2.INF, "too short: none")
	assert_eq(StreamPaths.arrow_middle(PackedVector2Array(), start, end, 12.0), Vector2.INF)


func test_a_cross_is_seen_on_every_cell() -> void:
	for cell: float in [20.0, 22.0, 28.0, 50.0, 68.0, 104.0]:
		assert_true(StreamPaths.cross_arm(cell) >= 4.0, "%d px: arms of 4 px and more" % cell)
		assert_true(StreamPaths.cross_line(cell) >= 2.0 and StreamPaths.cross_line(cell) <= StreamPaths.cross_arm(cell) * 0.55, "%d px: lines, not a blot" % cell)
		assert_true(StreamPaths.cross_reach(cell) * 2.0 <= cell * 0.5, "%d px: at most half a cell wide" % cell)


## The cross of a stream that leaves the board: first wholly outside, then
## wholly inside the last cell, never first half on its edge (#15, #68).
func test_an_exit_cross_is_whole_outside_or_whole_inside() -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var cell: float = 50.0
		var half: float = StreamPaths.cross_reach(cell)
		var edge: Vector2 = Vector2(200, 100)
		var last: Rect2 = StreamPaths.box(edge - way * cell * 0.5, cell * 0.5)
		var spots: Array[Rect2] = StreamPaths.exit_spots(edge, way, cell, half)
		assert_false(spots[0].grow(1.0).intersects(last), "outside, with a gap")
		assert_near((spots[0].get_center() - edge).cross(way), 0.0, "on its lane")
		assert_true(last.grow(-0.7).encloses(spots[1]), "then whole in the last cell (%s in %s)" % [spots[1], last])
		for i: int in 2:
			assert_near(spots[i].size.x, half * 2.0, "spot %d: a whole cross" % i)
		for spot: Rect2 in spots:
			assert_true(spot.get_center().distance_to(edge) <= cell * 0.75, "never far from where the stream leaves (%s)" % spot)
			assert_true(spot.size.x >= StreamPaths.CROSS_LEAST * 2.0 - 0.01, "never too small to see (%s)" % spot)


## r17_32-01, M7 (2026-12-22): a cross on the corner between four cells, with no
## line that leads to it, says nothing. Every place a cross may take is on its
## stream's line or touches its side.
func test_a_cross_is_on_its_stream_or_touches_it() -> void:
	for cell: float in [15.0, 22.0, 28.0, 44.0, 57.0, 82.0, 104.0]:
		var half: float = StreamPaths.cross_reach(cell)
		var center: Vector2 = Vector2(300, 300)
		var ring: Dictionary = ObserverRing.shape(cell)
		for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var at_ring: Vector2 = center - way * (ring[&"half"] as float)
			var places: Dictionary[String, Array] = {
				"exit": StreamPaths.exit_spots(center, way, cell, half),
				"before the ring": StreamPaths.before_spots(at_ring, way, cell, half),
				"beside the line": StreamPaths.beside_spots(at_ring, way, half),
				"on the ring": StreamPaths.ring_spots(ring, center, Vector2.ZERO, way, StreamPaths.ring_reach(cell), false),
				"on the ring, beside the line": StreamPaths.ring_spots(ring, center, Vector2.ZERO, way, StreamPaths.ring_reach(cell), true),
			}
			for name: String in places:
				assert_true(places[name].size() > 0, "%s: there is one" % name)
				for spot: Rect2 in places[name]:
					var reach: float = spot.size.x * 0.5
					var aside: float = absf((spot.get_center() - center).cross(way))
					assert_true(aside <= reach + 1.01, "%d px, %s: %.1f px beside a line of 3 px, reach %.1f" % [cell, name, aside, reach])
					assert_true(reach >= StreamPaths.CROSS_LEAST - 0.01, "%d px, %s: arms of 4 px and more" % [cell, name])
					if name.contains("beside"):
						assert_true(aside >= reach + 0.5, "%d px, %s: the line runs on past it" % [cell, name])


## A stream that leaves through the now frame or a piece at the window's edge
## (level 1 held sideways: 14 px under the board) keeps its cross there,
## smaller, and not a cell back, which would say "lost before the frame".
func test_an_exit_cross_grows_small_before_it_moves_back() -> void:
	var cell: float = 90.0
	var half: float = StreamPaths.cross_reach(cell)
	var edge: Vector2 = Vector2(45.0, 270.0)
	var room: Rect2 = Rect2(-100.0, -10.0, 600.0, 294.0)
	var framed: Rect2 = Rect2(0.0, 180.0, 90.0, 90.0)
	var spots: Array[Rect2] = StreamPaths.exit_spots(edge, Vector2.DOWN, cell, half)
	var free: Callable = func(at: Rect2) -> bool: return room.encloses(at) and not framed.intersects(at)
	var found: Rect2 = spots[StreamPaths.first_free(spots, free)]
	assert_true(found.position.y > 270.0, "still outside, under the framed cell (%s)" % found)
	assert_true(found.size.x >= StreamPaths.CROSS_LEAST * 2.0 - 0.01)


## A piece in the last row that turns its stream out of the board: its cross
## is at its tip, small if it must be, not beside it in the corner of its cell
## and not under the piece. A board held sideways has 8 to 11 px of window
## under it, an upright one as little as 6 px down to the buttons, and in the
## top row, under the gauge, none: there is no cross there then.
func test_an_exit_cross_stays_at_the_tip() -> void:
	for cell: float in [22.0, 24.0, 34.0, 38.0, 45.0, 50.0, 57.0, 68.0, 87.0, 91.0, 104.0]:
		var half: float = StreamPaths.cross_reach(cell)
		for way: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var last: Rect2 = Rect2(cell, cell, cell, cell)
			var edge: Vector2 = last.get_center() + Vector2(way) * cell * 0.5
			for far: float in [0.0, 2.0, 4.0, 6.0, 8.0, 9.0, 10.0, 12.0, 14.0, 40.0]:
				var what: String = "%d px facing %s, %d px of room" % [cell, way, far]
				# The window ends `far` px past the grid's edge.
				var room: Rect2 = last.grow(cell).intersection(Rect2(edge + Vector2(way) * far, Vector2.ZERO).expand(edge - Vector2(way) * cell).grow_individual(
					cell * absi(way.y), cell * absi(way.x), cell * absi(way.y), cell * absi(way.x)))
				var spots: Array[Rect2] = StreamPaths.exit_spots(edge, Vector2(way), cell, half, StreamPaths.room_past(edge, Vector2(way), room, [] as Array[Rect2]))
				var index: int = StreamPaths.first_free(spots, func(at: Rect2) -> bool:
					return room.grow(0.01).encloses(at) and StreamPaths.tips(at, 1.0).all(func(tip: Rect2) -> bool:
						return OperatorView.clear_of(cell, way, Rect2(tip.position - last.position, tip.size), -StreamPaths.TIP_UNDER)))
				if far <= 2.0:
					assert_true(index < 0, "%s: none" % what)
					continue
				if far <= 4.0 and index < 0:
					# From about 90 px up the piece leaves enough of its own cell.
					assert_true(cell < 90.0, "%s: there is a place" % what)
					continue
				assert_true(index >= 0, "%s: there is a place" % what)
				if index < 0:
					continue
				var found: Rect2 = spots[index]
				var past: Vector2 = found.get_center() - edge
				assert_near(past.cross(Vector2(way)), 0.0, "%s: at the tip (%s)" % [what, found])
				assert_true(past.dot(Vector2(way)) >= 0.0, "%s: not back over the piece (%s)" % [what, found])
				assert_true(found.size.x >= 2.0 * (StreamPaths.CROSS_LEAST if far >= 9.0 else StreamPaths.CROSS_TIGHT) - 0.01, "%s: %.1f px is large enough to see" % [what, found.size.x])
				if far >= 40.0:
					assert_near(found.size.x, half * 2.0, "%s: whole where there is room" % what)


## How far a cross may reach past the grid's edge: to the window's end or the
## first part of the HUD in its way, whichever is nearer.
func test_the_room_past_the_edge() -> void:
	var room: Rect2 = Rect2(-50.0, -8.0, 400.0, 120.0)
	var edges: Dictionary[Vector2, Vector2] = {Vector2.RIGHT: Vector2(300, 50), Vector2.LEFT: Vector2(0, 50), Vector2.UP: Vector2(150, 0), Vector2.DOWN: Vector2(150, 100)}
	var ends: Dictionary[Vector2, float] = {Vector2.RIGHT: 50.0, Vector2.LEFT: 50.0, Vector2.UP: 8.0, Vector2.DOWN: 12.0}
	for way: Vector2 in edges:
		var edge: Vector2 = edges[way]
		var side: Vector2 = Vector2(-way.y, way.x)
		assert_near(StreamPaths.room_past(edge, way, room, [] as Array[Rect2]), ends[way], "%s: to the window's end" % way)
		var part: Callable = func(ahead: float, beside: float) -> Rect2:
			var near: Vector2 = edge + way * ahead + side * beside
			return Rect2(near, Vector2.ZERO).expand(near + way * 30.0 + side * 10.0).abs()
		assert_near(StreamPaths.room_past(edge, way, room, [part.call(6.0, -5.0)] as Array[Rect2]), 6.0, "%s: to a part in the way" % way)
		assert_near(StreamPaths.room_past(edge, way, room, [part.call(6.0, 12.0), part.call(6.0, -30.0)] as Array[Rect2]), ends[way], "%s: parts beside the way take nothing" % way)
		assert_near(StreamPaths.room_past(edge, way, room, [part.call(-60.0, -5.0)] as Array[Rect2]), ends[way], "%s: nor does one behind it" % way)


## A particle that goes round in a loop until the pulse ends (two pieces that
## face each other): its cross stands on the loop's line or touches it, off
## the lane that comes back beside it, and never in a corner between cells.
func test_a_loop_s_cross_is_on_its_line() -> void:
	for cell: float in [22.0, 24.0, 36.0, 57.0, 68.0, 82.0, 104.0]:
		var half: float = StreamPaths.cross_reach(cell)
		for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var side: Vector2 = Vector2(-way.y, way.x)
			for opposed: bool in [false, true]:
				var center: Vector2 = Vector2(300, 300) + (side * StreamPaths.lane_offset(cell) if opposed else Vector2.ZERO)
				for reach: float in [0.0, cell * OperatorView.PILL_LENGTH * 0.5]:
					var what: String = "%d px going %s, %s, %.0f px taken" % [cell, way, "two lanes" if opposed else "one lane", reach]
					var spots: Array[Rect2] = StreamPaths.loop_spots(center, way, cell, half, reach, opposed)
					var first: Vector2 = spots[0].get_center() - center
					assert_near(first.cross(way), 0.0, "%s: first on the line" % what)
					if reach == 0.0:
						assert_near(first.length(), 0.0, "%s: in the middle of an empty cell" % what)
					else:
						assert_near(-first.dot(way) - spots[0].size.x * 0.5, reach + StreamPaths.CROSS_GAP, "%s: right before the piece" % what)
					if not opposed:
						assert_near(spots[0].size.x, half * 2.0, "%s: whole" % what)
					# Last of all, the smallest cells: right between two pieces, one
					# for both lanes.
					var between: Rect2 = spots.pop_back()
					assert_near(between.size.x, StreamPaths.CROSS_TIGHT * 2.0, "%s: small" % what)
					assert_near(between.get_center().distance_to(Vector2(300, 300) - way * cell * 0.5), 0.0, "%s: between the two cells" % what)
					for spot: Rect2 in spots:
						var off: Vector2 = spot.get_center() - center
						var size: float = spot.size.x * 0.5
						# How far off this lane or, on its other side, the one back.
						var back: float = StreamPaths.lane_offset(cell) * 2.0 if opposed else 0.0
						var beside: float = maxf(off.dot(side), -off.dot(side) - back)
						if beside > size + StreamPaths.TOUCH_PX + StreamPaths.LOOP_NUDGES[-1] + 0.01 or off.dot(way) > 0.01 or off.dot(way) < -cell - 1.0:
							fail("%s: %s stands off the line" % [what, spot])
						if opposed and absf(off.dot(side) + back) < size + 1.49 - 0.5:
							fail("%s: %s lies on the lane back" % [what, spot])


## Two pieces side by side leave no line between them; their round ends leave
## room beside it at every cell a board has, also round the current piece.
func test_a_loop_between_two_pieces_has_room_for_its_cross() -> void:
	for cell: float in [22.0, 24.0, 28.0, 36.0, 45.0, 57.0, 68.0, 82.0, 104.0]:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			for before: Vector2i in [way, Vector2i(way.y, way.x)]:
				var here: Rect2 = Rect2(cell * 5.0, cell * 5.0, cell, cell)
				var from: Rect2 = Rect2(here.position - Vector2(way) * cell, here.size)
				var lane: Vector2 = Vector2(-way.y, way.x) * StreamPaths.lane_offset(cell)
				var reach: float = StreamPaths.pill_reach(OperatorView.pill_box(Rect2(Vector2.ZERO, here.size), way).size, Vector2(way), lane.length()) + OperatorView.edge_width(cell, true) * 0.5
				var spots: Array[Rect2] = StreamPaths.loop_spots(here.get_center() + lane, Vector2(way), cell, StreamPaths.cross_reach(cell), reach, true)
				var index: int = StreamPaths.first_free(spots, func(at: Rect2) -> bool:
					return StreamPaths.tips(at, 1.0).all(func(tip: Rect2) -> bool:
						return OperatorView.clear_of(cell, -way, Rect2(tip.position - here.position, tip.size), -StreamPaths.TIP_UNDER) \
							and OperatorView.clear_of(cell, before, Rect2(tip.position - from.position, tip.size), -StreamPaths.TIP_UNDER)))
				assert_true(index >= 0, "%d px going %s out of a piece facing %s: there is a place" % [cell, way, before])


## An Emitter's cell with its arrow, `cell` px wide.
func _emitter(cell: float, facing: Vector2i) -> GridCell:
	var view: GridCell = GridCell.new()
	view.size = Vector2(cell, cell)
	view.kind = GameTypes.CellKind.SOURCE
	view.source_dir = facing
	view.source_density = 4
	view.source_next_count = 1
	tree.root.add_child(view)
	return view


## r35 wave 2: a loop that ends between a piece and an Emitter that faces it,
## the Emitter in the last cell or in the one before. There is room in the
## notch between the piece's end and the arrow, up to the largest cells.
func test_a_loop_beside_an_emitter_has_room_for_its_cross() -> void:
	for cell: float in [24.0, 28.0, 34.0, 39.0, 45.0, 57.0, 67.0, 82.0, 104.0]:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			for last: bool in [true, false]:
				var here: Rect2 = Rect2(cell * 5.0, cell * 5.0, cell, cell)
				var from: Rect2 = Rect2(here.position - Vector2(way) * cell, here.size)
				var lane: Vector2 = Vector2(-way.y, way.x) * StreamPaths.lane_offset(cell)
				var view: GridCell = _emitter(cell, -way if last else way)
				var piece: Rect2 = from if last else here
				var spots: Array[Rect2] = StreamPaths.loop_spots(here.get_center() + lane, Vector2(way), cell, StreamPaths.cross_reach(cell), cell * 0.45, true, 1.0 if last else -1.0)
				var index: int = StreamPaths.first_free(spots, func(at: Rect2) -> bool:
					return StreamPaths.tips(at, 1.0).all(func(tip: Rect2) -> bool:
						return OperatorView.clear_of(cell, way if last else -way, Rect2(tip.position - piece.position, tip.size), -StreamPaths.TIP_UNDER) \
							and view.clear_of(Rect2(tip.position - (here if last else from).position, tip.size), -StreamPaths.TIP_UNDER)))
				assert_true(index >= 0, "%d px going %s, the Emitter %s: there is a place" % [cell, way, "last" if last else "before it"])
				if cell <= 34.0 and way.x == 0:
					# Where the orb leaves none: right between the two arrows (one
					# that points sideways makes room for the count, off the middle).
					var over: Rect2 = spots[-1]
					assert_true(view.arrow_between(Rect2(over.position - (here if last else from).position, over.size)), "%d px going %s: before the Emitter's arrow" % [cell, way])
					assert_true(OperatorView.sign_clear_of(cell, GameTypes.OpType.ADDER, way if last else -way, Rect2(over.position - piece.position, over.size)), "%d px going %s: and the piece's" % [cell, way])
				view.free()


## A stream turned back into an Emitter at the board's edge ends in the cell
## before it, or behind the count that stands there.
func test_a_loop_s_cross_may_stand_behind_the_count() -> void:
	var cell: float = 45.0
	var half: float = StreamPaths.cross_reach(cell)
	for way: Vector2 in [Vector2.UP, Vector2.LEFT]:
		var center: Vector2 = Vector2(300, 300)
		var with: Array[Rect2] = StreamPaths.loop_spots(center, way, cell, half, cell * 0.45, true, 1.0)
		var without: Array[Rect2] = StreamPaths.loop_spots(center, way, cell, half, cell * 0.45, true)
		var furthest: Callable = func(spots: Array[Rect2]) -> float:
			return spots.map(func(at: Rect2) -> float: return (center - at.get_center()).dot(way) if absf((center - at.get_center()).cross(way)) < 0.01 else 0.0).max()
		assert_true(float(furthest.call(with)) > float(furthest.call(without)) + cell * 0.2, "%s: further back on the lane" % way)
		assert_true(float(furthest.call(with)) < cell * 1.5, "%s: in the cell before it" % way)


## On the smallest cells a cross lies over the end of a piece: never over its
## sign, and its arrow head points in between two of the arms.
func test_a_cross_over_a_piece_leaves_its_sign() -> void:
	for cell: float in [22.0, 24.0, 27.0, 34.0, 57.0]:
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
				var what: String = "%d px, %s going %s" % [cell, op_type, way]
				var middle: Vector2 = Vector2(cell, cell) * 0.5
				var tip: Vector2 = middle + Vector2(way) * cell * OperatorView.HEAD_TIP
				var clear: Callable = func(at: Vector2) -> bool: return OperatorView.sign_clear_of(cell, op_type, way, Rect2(at, Vector2.ZERO).grow(StreamPaths.CROSS_TIGHT))
				assert_true(clear.call(tip + Vector2(way) * 0.6), "%s: right before its tip" % what)
				assert_false(clear.call(tip - Vector2(way) * 0.6), "%s: on its tip" % what)
				assert_false(clear.call(middle), "%s: on its sign" % what)
				assert_false(clear.call(middle + Vector2(way.y, way.x) * 4.0), "%s: over the end of its sign" % what)
				assert_true(clear.call(middle - Vector2(way) * (cell * 0.45 + 2.0)), "%s: over its other end" % what)


## Which way a particle came into the cell it ends in, also one that a piece
## made in that very step.
func test_the_way_into_the_last_cell() -> void:
	var step: Array = [
		{"t": &"move", "id": 3, "from": Vector2i(1, 1), "to": Vector2i(2, 1), "path": [Vector2i(2, 1)] as Array[Vector2i]},
		{"t": &"move", "id": 5, "from": Vector2i(4, 4), "to": Vector2i(4, 2), "path": [Vector2i(4, 3), Vector2i(4, 2)] as Array[Vector2i]},
		{"t": &"operate", "pos": Vector2i(2, 1), "inputs": [3] as Array[int], "outputs": [{"id": 8}, {"id": 9}]},
		{"t": &"lost", "id": 8, "pos": Vector2i(2, 1), "reason": &"timeout"},
	]
	var ways: Dictionary[int, Vector2i] = StreamPaths.ways_into(step)
	assert_eq(ways[3], Vector2i.RIGHT, "its last cell")
	assert_eq(ways[5], Vector2i.UP, "the last of two cells")
	assert_eq(ways[8], Vector2i.RIGHT, "made by a piece: as what went into it")
	assert_eq(ways[9], Vector2i.RIGHT, "both of them")
	assert_false(ways.has(7), "one that did not move")


## The cross of a particle an Observer does not take: before the ring and
## clear of it; beside the line and touching it when the ring takes others
## from the same stream, so their line still reaches it (#135, M7).
func test_a_refused_particle_is_crossed_before_the_ring() -> void:
	var cell: float = 57.0
	var half: float = StreamPaths.cross_reach(cell)
	var shape: Dictionary = ObserverRing.shape(cell)
	var center: Vector2 = Vector2(300, 300)
	var anywhere: Callable = func(_at: Rect2) -> bool: return true
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var ring: float = shape[&"half"]
		var closed: Dictionary = StreamPaths.refused_cross(shape, center, Vector2.ZERO, way, ring, cell, half, false, anywhere, [anywhere])
		var cross: Rect2 = closed[&"box"]
		assert_false(closed[&"on_ring"] as bool, "a free line: not on the ring")
		assert_near(cross.size.x, half * 2.0, "whole")
		assert_true((center - way * ring - cross.get_center()).dot(way) >= half + 1.0, "wholly before the ring")
		assert_near((cross.get_center() - center).cross(way), 0.0, "on the lane")
		var open: Dictionary = StreamPaths.refused_cross(shape, center, Vector2.ZERO, way, ring, cell, half, true, anywhere, [anywhere])
		cross = open[&"box"]
		assert_false(open[&"on_ring"] as bool, "a mixed stream: not on the ring either")
		assert_near(absf((cross.get_center() - center).cross(way)), half + StreamPaths.TOUCH_PX, "beside the lane, its arms at the 3 px line")
		assert_true((center - way * ring - cross.get_center()).dot(way) >= half + 1.0, "and before the ring")


## An Observer's cell as the board has it: `types` it takes, `count` "4/9".
func _observer(cell: float, types: int, count: String) -> GridCell:
	var view: GridCell = GridCell.new()
	view.size = Vector2(cell, cell)
	view.kind = GameTypes.CellKind.COLLECTOR
	var accepts: Array[int] = []
	for type: int in types:
		accepts.append(type)
	view.collector_accepts = accepts
	view.delivered = int(count.get_slice("/", 0))
	view.need = int(count.get_slice("/", 1))
	view.forecast_shown = true
	tree.root.add_child(view)
	return view


## r17_32-01: between a piece and the Observer it points at there is no room
## for a cross. It stands ON the ring then, small, where the stream comes in:
## off all the ring says, its outer tips at most 3 px over the piece's edge and
## off its arrow head (which no cell under 24 px has the room for); on the
## smallest cells with arms of 4 px.
func test_a_cross_goes_onto_the_ring_where_a_piece_leaves_no_line() -> void:
	var nowhere: Callable = func(_at: Rect2) -> bool: return false
	for cell: float in [19.0, 22.0, 24.0, 27.0, 34.0, 44.0, 57.0, 82.0]:
		var half: float = StreamPaths.cross_reach(cell)
		var shape: Dictionary = ObserverRing.shape(cell)
		var center: Vector2 = Vector2(cell, cell) * 0.5
		for count: String in ["4/9", "13/16"]:
			for types: int in [1, 3]:
				var view: GridCell = _observer(cell, types, count)
				var words: Array[Rect2] = view.ring_says()
				for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
					for open: bool in [false, true]:
						var what: String = "%d px, %s, %d types, going %s%s" % [cell, count, types, way, ", mixed" if open else ""]
						var tests: Array[Callable] = []
						for under: float in StreamPaths.RING_UNDER:
							tests.append(func(at: Rect2) -> bool:
								var over: Rect2 = Rect2(at.position + Vector2(way) * cell, at.size)
								return StreamPaths.off_words(at, words) and (cell < 24.0 or OperatorView.sign_clear_of(cell, GameTypes.OpType.MULTIPLIER, way, over)) and StreamPaths.tips(over, 1.0).all(
									func(tip: Rect2) -> bool: return OperatorView.clear_of(cell, way, tip, -under - OperatorView.edge_width(cell, true) * 0.5)))
						var found: Dictionary = StreamPaths.refused_cross(shape, center, Vector2.ZERO, Vector2(way), shape[&"half"], cell, half, open, nowhere, tests)
						assert_true(found.get(&"on_ring", false) as bool, "%s: on the ring" % what)
						if found.is_empty():
							continue
						var cross: Rect2 = found[&"box"]
						var reach: float = cross.size.x * 0.5
						var off: Vector2 = center - cross.get_center()
						assert_true(reach >= (StreamPaths.CROSS_LEAST if cell >= 27.0 else StreamPaths.CROSS_TIGHT) - 0.01 and reach <= StreamPaths.RING_CROSS_MOST + 0.01, "%s: small, but seen (%.1f)" % [what, reach])
						assert_true(absf(off.cross(Vector2(way))) <= reach + 1.01, "%s: on its line or touching its end" % what)
						assert_true(off.dot(Vector2(way)) > 0.0, "%s: on the near side" % what)
						var line: float = ObserverRing.line_at(shape, off.cross(Vector2(way)))
						assert_true(absf(off.dot(Vector2(way)) - line) <= reach, "%s: over the ring's line" % what)
						var disc: float = StreamPaths.disc_reach(cross, words)
						for word: Rect2 in words:
							assert_false(word.grow(-0.01).intersects(cross), "%s: off all it says (%s)" % [what, word])
							var near: Vector2 = cross.get_center().clamp(word.position, word.end)
							assert_true(near.distance_to(cross.get_center()) >= disc - 0.01, "%s: its disc too" % what)
				view.free()


## What an Observer says, for such a cross: its number, all its types, and the
## triangle's place while something stands there.
func test_what_a_ring_says() -> void:
	var view: GridCell = _observer(82.0, 2, "4/9")
	var words: Array[Rect2] = view.ring_says()
	var number: Rect2 = view.number_rect()
	assert_true(words.any(func(word: Rect2) -> bool: return word.grow(0.01).encloses(number)), "the number")
	assert_eq(words.size(), 3, "and a box for each type")
	assert_true(view.ring_says(true).any(func(word: Rect2) -> bool: return word.size.x > number.size.x + 1.0), "while a pulse runs, the widest number it may come to")
	view.set_ready(true)
	assert_eq(view.ring_says().size(), 4, "ready: the triangle's place")
	view.free()
	var bare: GridCell = GridCell.new()
	bare.size = Vector2(82.0, 82.0)
	assert_eq(bare.ring_says().size(), 0, "an empty cell says nothing")
	bare.free()


## F5: two types that run the same way in one lane are both seen: their
## dashes take strict turns, as many of each and at least two of each on a
## line of one cell of 22 px, all of one length, and the arrow heads between
## them take turns too.
func test_types_in_one_lane_take_turns() -> void:
	for types: int in [2, 3, 4]:
		for cell: float in [22.0, 30.0, 39.0, 57.0, 104.0]:
			for cells: int in [1, 2, 3, 6]:
				var length: float = cell * cells
				var head: float = maxf(cell * StreamPaths.ARROW_LENGTH, StreamPaths.ARROW_LENGTH_LEAST)
				var dash: float = maxf(3.0, cell * 0.07)
				var what: String = "%d types on %d cells of %d px" % [types, cells, cell]
				var bits: Array[Dictionary] = StreamPaths.shared_lane(length, cells, head, types, dash)
				var dashes: Array[int] = []
				var heads: Array[int] = []
				dashes.resize(types)
				heads.resize(types)
				var last: Dictionary = {}
				for bit: Dictionary in bits:
					var from: float = bit[&"from"]
					var to: float = bit[&"to"]
					var is_head: bool = bit[&"head"]
					var turn: int = bit[&"turn"]
					assert_true(from >= -0.01 and to <= length + 0.01, "%s: on its line" % what)
					assert_near(to - from, head if is_head else float(bits[0][&"to"]), "%s: all dashes alike, all heads alike" % what, 0.01)
					if is_head:
						heads[turn] += 1
					else:
						dashes[turn] += 1
						assert_true(to - from >= StreamPaths.SHARED_DASH_LEAST - 0.01 and to - from <= dash * 1.6, "%s: a dash of %.1f px" % [what, to - from])
					if not last.is_empty():
						assert_eq(turn, (int(last[&"turn"]) + 1) % types, "%s: strict turns" % what)
						assert_true(from - float(last[&"to"]) >= StreamPaths.SHARED_DASH_LEAST - 0.01, "%s: a gap between two" % what)
					last = bit
				assert_near(float(bits[0][&"from"]), 0.0, "%s: from its start" % what, 0.01)
				assert_near(float(bits[-1][&"to"]), length, "%s: to its end" % what, 0.01)
				for type: int in types:
					assert_eq(dashes[type], dashes[0], "%s: as many dashes of each" % what)
					assert_true(absi(heads[type] - heads[0]) <= 1, "%s: the heads in turn (%s)" % [what, heads])
				assert_true(dashes[0] >= 2, "%s: two of each at least (%d)" % [what, dashes[0]])
				if types == 2:
					assert_true(heads[0] + heads[1] >= 1, "%s: it says which way" % what)
	# Between two pieces side by side hardly anything shows: one of each.
	for length: float in [3.0, 5.0, 9.0]:
		var short: Array[Dictionary] = StreamPaths.shared_lane(length, 1, 5.5, 2, 3.0)
		assert_eq(short.size(), 2, "%.0f px: one dash of each" % length)
		assert_true(int(short[0][&"turn"]) != int(short[1][&"turn"]), "%.0f px: of two types" % length)
	assert_eq(StreamPaths.shared_lane(0.0, 1, 5.5, 2, 3.0).size(), 0, "no line, no dash")


## A shared lane runs on over all its cells, so the turns do too; it ends
## where a line is cut (a piece, a ring), where the stream turns and where
## other types run.
func test_a_shared_lane_runs_as_far_as_its_line() -> void:
	var segments: Array[Dictionary] = _run(Vector2i(0, 0), R, 5)
	var ends: Array[PackedVector2Array] = []
	for i: int in 5:
		segments[i]["types"] = [0, 1] as Array[int]
		ends.append(PackedVector2Array([Vector2(i * 30.0 + 15.0, 15.0), Vector2(i * 30.0 + 45.0, 15.0)]))
	segments[3]["types"] = [1, 0] as Array[int]
	assert_eq(StreamPaths.shared_runs(segments, ends), [PackedInt32Array([0, 1, 2, 3, 4])] as Array[PackedInt32Array], "one lane, whichever came first")
	ends[1][1].x -= 10.0
	assert_eq(StreamPaths.shared_runs(segments, ends), [PackedInt32Array([0, 1]), PackedInt32Array([2, 3, 4])] as Array[PackedInt32Array], "a piece in the third cell")
	segments[3]["types"] = [1] as Array[int]
	assert_eq(StreamPaths.shared_runs(segments, ends), [PackedInt32Array([0, 1]), PackedInt32Array([2]), PackedInt32Array([4])] as Array[PackedInt32Array], "one type alone has its own dashes")
	ends[4] = PackedVector2Array()
	assert_eq(StreamPaths.shared_runs(segments, ends), [PackedInt32Array([0, 1]), PackedInt32Array([2])] as Array[PackedInt32Array], "a line that is not drawn is none")


## A line stops at a piece's edge, on its lane, whichever way the piece faces.
func test_a_line_stops_at_a_piece() -> void:
	for cell: float in [22.0, 39.0, 82.0]:
		for facing: Vector2i in [Vector2i.RIGHT, Vector2i.UP]:
			var pill: Rect2 = OperatorView.pill_box(Rect2(Vector2.ZERO, Vector2(cell, cell)), facing)
			for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				var middle: float = StreamPaths.pill_reach(pill.size, way, 0.0)
				assert_near(middle, absf((pill.size * 0.5).dot(way)), "%d px: through the middle" % cell, 0.01)
				var lane: float = StreamPaths.pill_reach(pill.size, way, StreamPaths.lane_offset(cell))
				assert_true(lane > 0.0 and lane <= middle + 0.01, "%d px: beside it no further" % cell)


## A box is off a piece when it is off the pill it draws: its round ends
## leave the corners of its cell free, its sides the room beside them.
func test_a_box_is_off_a_piece_by_its_real_shape() -> void:
	for cell: float in [22.0, 30.0, 57.0, 104.0]:
		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var line: PackedVector2Array = OperatorView.outline_points(Rect2(0.0, 0.0, cell, cell), dir, OperatorView.outline_width(cell))
			var px: Vector2 = Vector2(4.0, 4.0)
			for y: int in 12:
				for x: int in 12:
					var at: Rect2 = Rect2(Vector2(float(x), float(y)) / 11.0 * (cell - px.x), px)
					var touches: bool = false
					for corner: Vector2 in [at.position, at.end, Vector2(at.position.x, at.end.y), Vector2(at.end.x, at.position.y)]:
						touches = touches or Geometry2D.is_point_in_polygon(corner, line)
					if touches:
						assert_false(OperatorView.clear_of(cell, dir, at), "%d px %s: %s is on the piece" % [cell, dir, at])
			assert_true(OperatorView.clear_of(cell, dir, Rect2(0.0, 0.0, cell * 0.12, cell * 0.12)), "%d px %s: its cell's corner is free" % [cell, dir])


func test_the_first_free_place_is_taken() -> void:
	var spots: Array[Rect2] = [Rect2(4, 4, 12, 12), Rect2(44, 4, 12, 12), Rect2(84, 4, 12, 12)]
	var taken: Rect2 = Rect2(0, 0, 40, 40)
	assert_eq(StreamPaths.first_free(spots, func(at: Rect2) -> bool: return not taken.intersects(at)), 1)
	assert_eq(StreamPaths.first_free(spots, func(at: Rect2) -> bool: return not taken.intersects(at.grow(5.0))), 2, "one that needs more room")
	assert_eq(StreamPaths.first_free(spots, func(_at: Rect2) -> bool: return false), -1)


## CAP LOSS (M4): a note says whose it is by its place only where it touches
## its operator's cell and nothing else is as near.
func test_a_note_is_its_operator_s_or_not() -> void:
	for cell: float in [22.0, 35.0, 57.0, 104.0]:
		var glass: Callable = func(column: int, row: int) -> Rect2: return Rect2(Vector2(column, row) * cell, Vector2(cell, cell)).grow(-cell * StreamPaths.GLASS_INSET)
		var own: Rect2 = glass.call(2, 2)
		var size: Vector2 = Vector2(cell * 0.9, minf(cell * 0.5, 18.0))
		var none: Array[Rect2] = []
		var what: String = "%d px" % cell
		var right: Rect2 = Rect2(Vector2(own.end.x + 1.5, own.get_center().y - size.y * 0.5), size)
		assert_true(StreamPaths.note_is_own(right, own, none, cell), "%s: beside its operator" % what)
		var far: Array[Rect2] = [glass.call(5, 2), glass.call(2, 0)]
		assert_true(StreamPaths.note_is_own(right, own, far, cell), "%s: the others are further off" % what)
		for step: float in [-1.0, 1.0]:
			var next: Array[Rect2] = [Rect2(Vector2(right.end.x + 1.5 + cell * StreamPaths.NOTE_NEARER + step, own.position.y), own.size)]
			assert_eq(StreamPaths.note_is_own(right, own, next, cell), step > 0.0, "%s: another %.1f px off its end" % [what, next[0].position.x - right.end.x])
		var on_it: Array[Rect2] = [glass.call(3, 2)]
		assert_false(StreamPaths.note_is_own(right, own, on_it, cell), "%s: in another's cell" % what)
		assert_false(StreamPaths.note_is_own(Rect2(right.position + Vector2(0.0, cell), size), own, none, cell), "%s: a row away" % what)
		assert_false(StreamPaths.note_is_own(Rect2(right.position + Vector2(cell * 0.4, 0.0), size), own, none, cell), "%s: a gap away" % what)


## Its tail: the shortest line from the plate's edge to the operator's pill,
## straight where it can be, and none where the two all but touch.
func test_a_note_s_tail_leads_to_its_operator() -> void:
	var pill: Rect2 = Rect2(80.0, 70.0, 30.0, 60.0)
	var beside: PackedVector2Array = StreamPaths.note_tail(Rect2(140.0, 80.0, 60.0, 16.0), 6.0, pill, 15.0)
	assert_eq(beside.size(), 2)
	assert_near(beside[0].x, 140.0, "from the plate's side")
	assert_near(beside[1].x, 110.0, "to the pill's")
	assert_near(beside[0].y, beside[1].y, "straight across")
	assert_true(beside[0].y > 86.0 - 0.01 and beside[0].y < 90.01, "off the plate's round corners (%.1f)" % beside[0].y)
	var above: PackedVector2Array = StreamPaths.note_tail(Rect2(60.0, 30.0, 120.0, 16.0), 6.0, pill, 15.0)
	assert_near(above[0].x, 95.0, "above: straight down on the pill's middle")
	assert_near(above[1].x, 95.0)
	assert_near(above[0].y, 46.0)
	assert_near(above[1].y, 70.0)
	var corner: PackedVector2Array = StreamPaths.note_tail(Rect2(130.0, 20.0, 60.0, 16.0), 6.0, pill, 15.0)
	var inner: Vector2 = Vector2(136.0, 30.0)
	assert_near(corner[0].distance_to(inner), 6.0, "from the round corner's own edge", 0.01)
	assert_near(corner[1].distance_to(Vector2(95.0, 85.0)), 15.0, "to the pill's round end", 0.01)
	assert_near((corner[0] - corner[1]).angle_to(inner - Vector2(95.0, 85.0)), 0.0, "along the shortest way", 0.001)
	assert_true(StreamPaths.note_tail(Rect2(60.0, 50.0, 120.0, 18.0), 6.0, pill, 15.0).is_empty(), "2 px: no line to see")
	assert_true(StreamPaths.note_tail(Rect2(60.0, 80.0, 120.0, 18.0), 6.0, pill, 15.0).is_empty(), "on it: none")


## CAP LOSS: the note about an operator never lies on it, and stays near it.
func test_a_note_stands_beside_its_operator() -> void:
	for cell: float in [22.0, 28.0, 57.0, 104.0]:
		for size: Vector2 in [Vector2(102, 18), Vector2(44, 18)]:
			var center: Vector2 = Vector2(400, 400)
			var glass: Rect2 = Rect2(center - Vector2(cell, cell) * 0.43, Vector2(cell, cell) * 0.86)
			var spots: Array[Rect2] = StreamPaths.note_spots(center, cell, size)
			assert_true(spots.size() >= 40, "many places to try")
			assert_near(spots[0].get_center().x, center.x, "first right above it")
			assert_true(spots[0].get_center().y < center.y)
			for spot: Rect2 in spots:
				assert_false(spot.intersects(glass), "%d px %s: off its operator (%s)" % [cell, size, spot])
				var near: Vector2 = Vector2(clampf(center.x, spot.position.x, spot.end.x), clampf(center.y, spot.position.y, spot.end.y))
				assert_true(near.distance_to(center) <= cell * 2.3 + 2.0, "%d px: near it (%.0f)" % [cell, near.distance_to(center)])
			# The near half of them, which a note tries first in every size.
			var first: Array[Rect2] = StreamPaths.note_spots(center, cell, size, 0, 2)
			assert_true(first.size() * 2 == spots.size(), "half of the places")
			assert_eq(first, spots.slice(0, first.size()), "the first of them")
			assert_eq(StreamPaths.note_spots(center, cell, size, 2, 2), spots.slice(first.size()), "and then the others")
			for spot: Rect2 in first:
				var near: Vector2 = Vector2(clampf(center.x, spot.position.x, spot.end.x), clampf(center.y, spot.position.y, spot.end.y))
				assert_true(near.distance_to(center) <= cell * 1.4 + 2.0, "%d px: beside it (%.0f)" % [cell, near.distance_to(center)])
			# A free row above or below is reached too, beside the operator's
			# own column: only after every place at the operator itself, since
			# another piece may stand in that row.
			var next_row: Callable = func(spot: Rect2) -> bool: return spot.position.x > center.x + cell * 0.4 and absf(spot.get_center().y - center.y - cell) < 1.0
			assert_true(first.any(next_row), "%d px: the next row, beside its column" % cell)
			assert_false(StreamPaths.note_spots(center, cell, size, 0, 1).any(next_row), "%d px: not at first" % cell)
