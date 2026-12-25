extends "res://tests/test_base.gd"
## The wave written on the stream (GameBoard.stream_badges(), THE STREAM in
## the board's header): one badge per emitting Emitter whose stream runs
## straight for two cells or more, on the edge between its first and second
## cell; none for a silent Emitter, a stream turned or ended in its first
## cell, a stream that leaves the board there, or a queued debug spawn.

const GameBoard := preload("res://src/main/game_board.gd")


func _entry(index: int, pos: Vector2i, dir: Vector2i, count: int, type: int = 0) -> Dictionary:
	return {"source_index": index, "type": type, "count": count, "density": 1, "pos": pos, "dir": dir}


func _segment(from: Vector2i, to: Vector2i, type: int = 0, leaves: bool = false) -> Dictionary:
	return {"from": from, "to": to, "type": type, "exit": leaves}


func _straight(pos: Vector2i, dir: Vector2i, cells: int, type: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in cells:
		out.append(_segment(pos + dir * i, pos + dir * (i + 1), type))
	return out


func test_a_straight_stream_carries_its_count_after_the_first_cell() -> void:
	var wave: Array[Dictionary] = [_entry(0, Vector2i(0, 3), Vector2i(1, 0), 3)]
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, _straight(Vector2i(0, 3), Vector2i(1, 0), 4))
	assert_eq(badges.size(), 1)
	assert_eq(badges[0]["count"], 3)
	assert_eq(badges[0]["at"], Vector2(2.0, 3.5), "the edge between the first and second cell, in cells")


func test_every_direction() -> void:
	for dir: Vector2i in [Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var pos: Vector2i = Vector2i(4, 4)
		var wave: Array[Dictionary] = [_entry(0, pos, dir, 2, 1)]
		var badges: Array[Dictionary] = GameBoard.stream_badges(wave, _straight(pos, dir, 3, 1))
		assert_eq(badges.size(), 1, "direction %s" % dir)
		assert_eq(badges[0]["at"], Vector2(4.5, 4.5) + Vector2(dir) * 1.5)
		assert_eq(badges[0]["type"], 1)


func test_a_silent_emitter_and_a_debug_spawn_get_none() -> void:
	var segments: Array[Dictionary] = _straight(Vector2i(0, 0), Vector2i(1, 0), 4)
	var wave: Array[Dictionary] = [_entry(0, Vector2i(0, 0), Vector2i(1, 0), 0), _entry(-1, Vector2i(0, 0), Vector2i(1, 0), 2)]
	assert_eq(GameBoard.stream_badges(wave, segments).size(), 0)


func test_a_stream_turned_in_its_first_cell_gets_none() -> void:
	var segments: Array[Dictionary] = [
		_segment(Vector2i(0, 0), Vector2i(1, 0)), _segment(Vector2i(1, 0), Vector2i(1, 1)), _segment(Vector2i(1, 1), Vector2i(1, 2)),
	]
	assert_eq(GameBoard.stream_badges([_entry(0, Vector2i(0, 0), Vector2i(1, 0), 3)], segments).size(), 0)


func test_a_stream_that_leaves_after_one_cell_gets_none() -> void:
	var segments: Array[Dictionary] = [_segment(Vector2i(0, 0), Vector2i(1, 0)), _segment(Vector2i(1, 0), Vector2i(2, 0), 0, true)]
	assert_eq(GameBoard.stream_badges([_entry(0, Vector2i(0, 0), Vector2i(1, 0), 3)], segments).size(), 0)


func test_a_shared_line_kept_under_another_type_still_counts() -> void:
	# The board keeps one line per pair of cells, with the type of the first
	# particle that crossed it.
	var segments: Array[Dictionary] = [_segment(Vector2i(0, 0), Vector2i(1, 0)), _segment(Vector2i(1, 0), Vector2i(2, 0), 2)]
	assert_eq(GameBoard.stream_badges([_entry(0, Vector2i(0, 0), Vector2i(1, 0), 3)], segments).size(), 1)


func test_an_operator_in_the_first_or_second_cell_gets_none() -> void:
	var wave: Array[Dictionary] = [_entry(0, Vector2i(0, 3), Vector2i(1, 0), 3)]
	var segments: Array[Dictionary] = _straight(Vector2i(0, 3), Vector2i(1, 0), 4)
	for cell: Vector2i in [Vector2i(1, 3), Vector2i(2, 3)]:
		var operators: Dictionary[Vector2i, bool] = {cell: true}
		assert_eq(GameBoard.stream_badges(wave, segments, operators).size(), 0, "operator at %s" % cell)
	var far: Dictionary[Vector2i, bool] = {Vector2i(3, 3): true}
	assert_eq(GameBoard.stream_badges(wave, segments, far).size(), 1, "a piece further on does not matter")


func test_the_stream_is_easier_to_see_than_before() -> void:
	assert_true(GameBoard.STREAM_WIDTH >= 3.0 and GameBoard.STREAM_WIDTH_HC > GameBoard.STREAM_WIDTH)
	assert_true(GameBoard.STREAM_ALPHA >= 0.85, "the stream's colour is nearly solid")
	assert_true(GameBoard.STREAM_UNDER_ALPHA >= 0.5, "a dark line lies under it")


## LOST MARKS: a cross is moved the least way that keeps it whole in its room.
func test_a_lost_mark_is_kept_whole_in_its_room() -> void:
	var room: Rect2 = Rect2(0.0, 10.0, 300.0, 200.0)
	assert_eq(GameBoard.keep_mark_in(Vector2(150.0, 100.0), 6.0, room), Vector2(150.0, 100.0), "a cross inside stays")
	assert_eq(GameBoard.keep_mark_in(Vector2(150.0, 4.0), 6.0, room), Vector2(150.0, 16.0), "above the room: down, whole")
	assert_eq(GameBoard.keep_mark_in(Vector2(303.0, 214.0), 6.0, room), Vector2(294.0, 204.0), "past a corner: both ways")
	assert_eq(GameBoard.keep_mark_in(Vector2(-20.0, 100.0), 6.0, room), Vector2(6.0, 100.0), "left of the room")
	assert_eq(GameBoard.keep_mark_in(Vector2(5.0, 100.0), 6.0, Rect2(0.0, 0.0, 8.0, 200.0)), Vector2(4.0, 100.0), "a room too small: its middle")


func test_a_badge_keeps_off_the_follow_frame() -> void:
	# KEEP OFF: a badge that would touch an avoided cell moves on along the
	# stream to the first edge whose two cells are both free.
	var pos: Vector2i = Vector2i(0, 3)
	var dir: Vector2i = Vector2i(1, 0)
	var wave: Array[Dictionary] = [_entry(0, pos, dir, 3)]
	var segments: Array[Dictionary] = _straight(pos, dir, 6)
	var avoid: Dictionary[Vector2i, bool] = {Vector2i(2, 3): true}
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, segments, {}, avoid)
	assert_eq(badges.size(), 1)
	assert_eq(badges[0]["at"], Vector2(4.0, 3.5), "between the 3rd and 4th cell, clear of the 2nd")
	avoid = {Vector2i(1, 3): true}
	assert_eq(GameBoard.stream_badges(wave, segments, {}, avoid)[0]["at"], Vector2(3.0, 3.5), "the 1st cell avoided: between the 2nd and 3rd")
	assert_eq(GameBoard.stream_badges(wave, segments, {}, {})[0]["at"], Vector2(2.0, 3.5), "no avoid: the rule as before")


func test_a_badge_with_no_free_edge_is_left_out() -> void:
	var pos: Vector2i = Vector2i(0, 0)
	var dir: Vector2i = Vector2i(0, 1)
	var wave: Array[Dictionary] = [_entry(0, pos, dir, 2)]
	# The stream leaves the board after its second cell, the frame on it.
	var segments: Array[Dictionary] = [_segment(pos, pos + dir), _segment(pos + dir, pos + dir * 2), _segment(pos + dir * 2, pos + dir * 3, 0, true)]
	assert_eq(GameBoard.stream_badges(wave, segments, {}, {pos + dir * 2: true}).size(), 0, "level 1: the frame on the second cell, no room")
	# An operator further on stops it too: after an operator the count may differ.
	var long: Array[Dictionary] = _straight(pos, dir, 6)
	var ops: Dictionary[Vector2i, bool] = {pos + dir * 3: true}
	assert_eq(GameBoard.stream_badges(wave, long, ops, {pos + dir: true}).size(), 0, "never past a piece")
	# A turn further on: none either.
	var turned: Array[Dictionary] = [_segment(pos, pos + dir), _segment(pos + dir, pos + dir * 2), _segment(pos + dir * 2, Vector2i(1, 2))]
	assert_eq(GameBoard.stream_badges(wave, turned, {}, {pos + dir: true}).size(), 0, "never round a turn")


func test_a_moved_badge_never_lies_on_or_touches_a_piece() -> void:
	# KEEP OFF (2026-12-12, level 22 wave 1; 13 before Task 6.1): Emitter at (0,2) sends right,
	# the follow target at (1,2), the Observer at (3,2). Moved on, the badge
	# would sit on the edge between (2,2) and the Observer's ring: no place
	# for it, so it is left out (the Emitter's own plate keeps the count).
	var pos: Vector2i = Vector2i(0, 2)
	var dir: Vector2i = Vector2i(1, 0)
	var wave: Array[Dictionary] = [_entry(0, pos, dir, 3)]
	var segments: Array[Dictionary] = _straight(pos, dir, 3)
	var pieces: Dictionary[Vector2i, bool] = {pos: true, Vector2i(3, 2): true}
	var avoid: Dictionary[Vector2i, bool] = {Vector2i(1, 2): true}
	assert_eq(GameBoard.stream_badges(wave, segments, {}, avoid, pieces).size(), 0, "it is left out")
	# A Barrier or an Observer the stream runs past (a longer stream): the walk
	# goes on past it to an edge of two free cells.
	var long: Array[Dictionary] = _straight(pos, dir, 7)
	var passed: Dictionary[Vector2i, bool] = {pos: true, Vector2i(3, 2): true}
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, long, {}, avoid, passed)
	assert_eq(badges.size(), 1)
	assert_eq(badges[0]["at"], Vector2(5.0, 2.5), "between (4,2) and (5,2): touches no piece and no avoided cell")
	for badge: Dictionary in badges:
		var at: Vector2 = badge["at"]
		for cell: Vector2i in passed:
			var rect: Rect2 = Rect2(Vector2(cell), Vector2.ONE)
			assert_false(rect.grow(0.01).has_point(at), "never on or touching a piece (%s at %s)" % [cell, at])


## OFF THE NUMBERS (phone audit F6, #102 and #103: level 42's "x6" lay on
## the Observer's count): a badge never touches an Emitter, an Observer or a
## Barrier, also with no follow marks on the board.
func test_a_badge_keeps_off_the_pieces_with_no_follow_marks_too() -> void:
	var pos: Vector2i = Vector2i(0, 2)
	var dir: Vector2i = Vector2i(1, 0)
	var wave: Array[Dictionary] = [_entry(0, pos, dir, 6)]
	var pieces: Dictionary[Vector2i, bool] = {pos: true, Vector2i(2, 2): true}
	assert_eq(GameBoard.stream_badges(wave, _straight(pos, dir, 2), {}, {}, pieces).size(), 0, "one free cell before the Observer: no place")
	pieces = {pos: true, Vector2i(3, 2): true}
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, _straight(pos, dir, 3), {}, {}, pieces)
	assert_eq(badges.size(), 1, "two free cells: between them")
	assert_eq(badges[0]["at"], Vector2(2.0, 2.5))


## A plate is wider than a small cell: it is measured, not only its edge.
func test_a_wide_badge_keeps_off_a_piece_beside_its_stream() -> void:
	var pos: Vector2i = Vector2i(3, 0)
	var dir: Vector2i = Vector2i(0, 1)
	var wave: Array[Dictionary] = [_entry(0, pos, dir, 3)]
	var segments: Array[Dictionary] = _straight(pos, dir, 6)
	# An Observer in the next column, beside the stream's first edge.
	var pieces: Dictionary[Vector2i, bool] = {pos: true, Vector2i(4, 1): true}
	assert_eq(GameBoard.stream_badges(wave, segments, {}, {}, pieces, Vector2(0.8, 0.6))[0]["at"], Vector2(3.5, 2.0), "a narrow plate stays in its column")
	assert_eq(GameBoard.stream_badges(wave, segments, {}, {}, pieces, Vector2(1.1, 0.6))[0]["at"], Vector2(3.5, 3.0), "a wide one goes on to the next free edge")
	for badge: Dictionary in GameBoard.stream_badges(wave, segments, {}, {}, pieces, Vector2(1.1, 0.6)):
		var box: Rect2 = Rect2((badge["at"] as Vector2) - Vector2(0.55, 0.3), Vector2(1.1, 0.6))
		for cell: Vector2i in pieces:
			assert_false(Rect2(Vector2(cell), Vector2.ONE).grow(-0.02).intersects(box), "off %s" % cell)


## Two streams in one row or side by side never lie one plate on another.
func test_two_badges_never_lie_on_each_other() -> void:
	var wave: Array[Dictionary] = [_entry(0, Vector2i(0, 0), Vector2i(1, 0), 3), _entry(1, Vector2i(4, 0), Vector2i(-1, 0), 4)]
	var segments: Array[Dictionary] = _straight(Vector2i(0, 0), Vector2i(1, 0), 4)
	segments.append_array(_straight(Vector2i(4, 0), Vector2i(-1, 0), 4))
	var plate: Vector2 = Vector2(0.9, 0.5)
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, segments, {}, {}, {}, plate)
	assert_eq(badges.size(), 2)
	var boxes: Array[Rect2] = []
	for badge: Dictionary in badges:
		boxes.append(Rect2((badge["at"] as Vector2) - plate * 0.5, plate))
	assert_false(boxes[0].intersects(boxes[1]), "%s and %s" % boxes)


## A lane's plate goes with it (LANES in stream_paths.gd).
func test_a_badge_lies_on_its_own_lane() -> void:
	var wave: Array[Dictionary] = [_entry(0, Vector2i(0, 0), Vector2i(1, 0), 3)]
	var shifts: Dictionary[Vector4i, Vector2] = {Vector4i(1, 0, 2, 0): Vector2(0.0, 0.12)}
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, _straight(Vector2i(0, 0), Vector2i(1, 0), 4), {}, {}, {}, Vector2.ZERO, shifts)
	assert_eq(badges[0]["at"], Vector2(2.0, 0.62))
