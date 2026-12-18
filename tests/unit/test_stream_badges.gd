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
	assert_eq(GameBoard.stream_badges(wave, segments, far).size(), 1, "an operator further on does not matter")


func test_the_stream_is_easier_to_see_than_before() -> void:
	assert_true(GameBoard.STREAM_WIDTH >= 3.0 and GameBoard.STREAM_WIDTH_HC > GameBoard.STREAM_WIDTH)
	assert_true(GameBoard.STREAM_ALPHA >= 0.85, "the stream's colour is nearly solid")
	assert_true(GameBoard.STREAM_UNDER_ALPHA >= 0.5, "a dark line lies under it")


## LOST MARKS (GameBoard's header): on an Emitter or Observer the cross sits
## on the entry edge, half a cell back along the stream; elsewhere, and for
## a particle that never moved, on the cell's centre.
func test_a_lost_mark_on_a_piece_sits_on_its_entry_edge() -> void:
	var cell: float = 40.0
	var center: Vector2 = Vector2(100.0, 60.0)
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var from: Vector2 = center - dir * cell
		assert_true(GameBoard.lost_mark_at(center, from, cell, true).is_equal_approx(center - dir * cell * 0.5), "entering towards %s: half a cell back" % dir)
		assert_true(GameBoard.lost_mark_at(center, from, cell, false).is_equal_approx(center), "an empty cell or a Barrier keeps the centre")
	# A fast particle that came from two cells away: still this cell's edge.
	assert_true(GameBoard.lost_mark_at(center, center - Vector2(80.0, 0.0), cell, true).is_equal_approx(center - Vector2(20.0, 0.0)), "the edge of this cell, whatever the distance")
	assert_true(GameBoard.lost_mark_at(center, center, cell, true).is_equal_approx(center), "a particle that never moved keeps the centre")
	# The cross (LOST_MARK_ARM) stays clear of the middle of the cell, where
	# an Observer's count is written.
	assert_true(0.5 - GameBoard.LOST_MARK_ARM >= 0.36, "the cross ends well before the cell's middle")


## LOST MARKS: a cross is moved the least way that keeps it whole in its room.
func test_a_lost_mark_is_kept_whole_in_its_room() -> void:
	var room: Rect2 = Rect2(0.0, 10.0, 300.0, 200.0)
	assert_eq(GameBoard.keep_mark_in(Vector2(150.0, 100.0), 6.0, room), Vector2(150.0, 100.0), "a cross inside stays")
	assert_eq(GameBoard.keep_mark_in(Vector2(150.0, 4.0), 6.0, room), Vector2(150.0, 16.0), "above the room: down, whole")
	assert_eq(GameBoard.keep_mark_in(Vector2(303.0, 214.0), 6.0, room), Vector2(294.0, 204.0), "past a corner: both ways")
	assert_eq(GameBoard.keep_mark_in(Vector2(-20.0, 100.0), 6.0, room), Vector2(6.0, 100.0), "left of the room")
	assert_eq(GameBoard.keep_mark_in(Vector2(5.0, 100.0), 6.0, Rect2(0.0, 0.0, 8.0, 200.0)), Vector2(4.0, 100.0), "a room too small: its middle")



## LOST MARKS: a cross that would touch a cell's text steps back along its
## stream first, then beside it; with nothing in the way it stays.
func test_a_lost_mark_steps_off_a_cells_text() -> void:
	var at: Vector2 = Vector2(100.0, 100.0)
	var room: Rect2 = Rect2(0.0, 0.0, 400.0, 400.0)
	var none: Array[Rect2] = []
	assert_eq(GameBoard.clear_mark_at(at, Vector2.UP, 6.0, none, room), at, "nothing in the way")
	# A plate that starts 3 px below the edge the cross sits on.
	var below: Array[Rect2] = [Rect2(90.0, 103.0, 20.0, 20.0)]
	assert_eq(GameBoard.clear_mark_at(at, Vector2.UP, 6.0, below, room), Vector2(100.0, 97.0), "half a step back along the stream")
	# Texts on both sides of the edge: the cross goes beside the stream.
	var both: Array[Rect2] = [Rect2(96.0, 103.0, 20.0, 20.0), Rect2(96.0, 80.0, 20.0, 15.0)]
	var beside: Vector2 = GameBoard.clear_mark_at(at, Vector2.UP, 6.0, both, room)
	assert_true(beside != at, "a free place is found")
	for rect: Rect2 in both:
		assert_true(not Rect2(beside - Vector2(6.0, 6.0), Vector2(12.0, 12.0)).intersects(rect), "and it touches no text")
	var all_over: Array[Rect2] = [Rect2(0.0, 0.0, 300.0, 300.0)]
	assert_eq(GameBoard.clear_mark_at(at, Vector2.UP, 6.0, all_over, room), at, "no free place: it stays")
	assert_eq(GameBoard.clear_mark_at(at, Vector2.ZERO, 6.0, below, room), at, "a particle that never moved: it stays")
	# A cross just outside the grid, beside an Emitter whose plate reaches
	# the edge: back is into the grid and onto the plate, so it goes on.
	var edge: Array[Rect2] = [Rect2(70.0, 80.0, 27.0, 40.0)]
	assert_eq(GameBoard.clear_mark_at(at, Vector2.LEFT, 6.0, edge, room), Vector2(103.0, 100.0), "on along the stream")
	# ... but never out of its room.
	var tight: Rect2 = Rect2(0.0, 0.0, 108.0, 400.0)
	var kept: Vector2 = GameBoard.clear_mark_at(at, Vector2.LEFT, 6.0, edge, tight)
	assert_true(tight.encloses(Rect2(kept - Vector2(6.0, 6.0), Vector2(12.0, 12.0))), "kept whole in the room (%s)" % kept)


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
	assert_eq(GameBoard.stream_badges(wave, long, ops, {pos + dir: true}).size(), 0, "never past an operator")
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
	assert_eq(GameBoard.stream_badges(wave, segments, {}, avoid).size(), 1, "without the pieces it moved onto the Observer's edge (the bug)")
	assert_eq(GameBoard.stream_badges(wave, segments, {}, avoid, pieces).size(), 0, "with them it is left out")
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


func test_pieces_change_nothing_without_avoid() -> void:
	# No follow marks: the rule as before, even beside a piece.
	var pos: Vector2i = Vector2i(0, 2)
	var dir: Vector2i = Vector2i(1, 0)
	var wave: Array[Dictionary] = [_entry(0, pos, dir, 3)]
	var pieces: Dictionary[Vector2i, bool] = {pos: true, Vector2i(2, 2): true}
	var badges: Array[Dictionary] = GameBoard.stream_badges(wave, _straight(pos, dir, 2), {}, {}, pieces)
	assert_eq(badges.size(), 1)
	assert_eq(badges[0]["at"], Vector2(2.0, 2.5))


# OFF THE OBSERVER'S COUNT (THE STREAM): a stream line stops on an
# Observer's collect ring and starts there again past it, so no dash runs
# over the count drawn in the Observer's middle.
func test_a_stream_line_stops_on_the_observer_ring() -> void:
	var cell: float = 100.0
	var stop: float = cell * GameBoard.OBSERVER_STREAM_STOP
	var into: PackedVector2Array = GameBoard.stream_line_ends(Vector2(50, 50), Vector2(150, 50), cell, false, true)
	assert_eq(into.size(), 2)
	assert_true(into[0].is_equal_approx(Vector2(50, 50)), "the start is the cell centre")
	assert_true(into[1].is_equal_approx(Vector2(150.0 - stop, 50)), "the end is on the ring (%s)" % into[1])
	var out_of: PackedVector2Array = GameBoard.stream_line_ends(Vector2(150, 50), Vector2(150, 150), cell, true, false)
	assert_true(out_of[0].is_equal_approx(Vector2(150, 50.0 + stop)), "a line leaving an Observer starts on its ring")
	assert_true(out_of[1].is_equal_approx(Vector2(150, 150)))
	var plain: PackedVector2Array = GameBoard.stream_line_ends(Vector2(0, 0), Vector2(0, 100), cell, false, false)
	assert_true(plain[0].is_equal_approx(Vector2(0, 0)) and plain[1].is_equal_approx(Vector2(0, 100)), "no Observer: centre to centre")
	assert_true(_ring_clears_count(stop, cell), "the stop leaves the cell's middle free")


func test_a_stream_line_between_two_observers_keeps_the_gap() -> void:
	var line: PackedVector2Array = GameBoard.stream_line_ends(Vector2(50, 50), Vector2(150, 50), 100.0, true, true)
	assert_eq(line.size(), 2)
	assert_true(line[0].x < line[1].x, "a short dash is left between the rings")
	assert_eq(GameBoard.stream_line_ends(Vector2(0, 0), Vector2(0, 0), 100.0, false, true).size(), 0, "no length, no line")
	assert_eq(GameBoard.stream_line_ends(Vector2(0, 0), Vector2(0, 60), 100.0, true, true).size(), 0, "nothing left between the rings")


func _ring_clears_count(stop: float, cell: float) -> bool:
	return stop >= cell * 0.4 and stop < cell * 0.5
