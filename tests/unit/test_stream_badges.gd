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
