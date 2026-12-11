extends "res://tests/test_base.gd"
## The shared board marks (src/ui/board_marks.gd): the pure geometry behind
## the facing tick and the tap ring. The tick must stay inside its own cell
## in all four directions (the hint's bold arrow reaches into the next cell;
## this one must not), point the way it says, and the ring must grow from
## the tutorial stage's start radius to its end radius and fade to nothing.
## Pure geometry: nothing is drawn.

const BoardMarks := preload("res://src/ui/board_marks.gd")

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const CELLS: Array[float] = [24.0, 36.0, 60.0, 104.0]
const WIDTHS: Array[float] = [1.0, 2.0, 3.0, 5.0]


func _rect(cell: float) -> Rect2:
	return Rect2(Vector2(3.0, 2.0) * cell, Vector2(cell, cell))


func _inside(rect: Rect2, point: Vector2) -> bool:
	return point.x >= rect.position.x - 0.001 and point.x <= rect.end.x + 0.001 \
		and point.y >= rect.position.y - 0.001 and point.y <= rect.end.y + 0.001


func test_facing_tick_stays_inside_its_cell() -> void:
	for cell: float in CELLS:
		var rect: Rect2 = _rect(cell)
		for dir: Vector2i in DIRS:
			for width: float in WIDTHS:
				for backing: bool in [false, true]:
					var points: PackedVector2Array = BoardMarks.facing_tick_points(rect, dir, width, backing)
					assert_eq(points.size(), 3, "a triangle (cell %s, dir %s)" % [cell, dir])
					for point: Vector2 in points:
						assert_true(_inside(rect, point),
							"point %s inside %s (dir %s, width %s, backing %s)" % [point, rect, dir, width, backing])


func test_facing_tick_points_the_way_it_faces() -> void:
	var rect: Rect2 = _rect(60.0)
	for dir: Vector2i in DIRS:
		var points: PackedVector2Array = BoardMarks.facing_tick_points(rect, dir, 2.0, false)
		var facing: Vector2 = Vector2(dir)
		var tip: float = (points[0] - rect.get_center()).dot(facing)
		var base_a: float = (points[1] - rect.get_center()).dot(facing)
		var base_b: float = (points[2] - rect.get_center()).dot(facing)
		assert_true(tip > base_a and tip > base_b, "the tip leads in %s" % dir)
		assert_near(base_a, base_b, "the base is square to the facing", 0.001)
		assert_true(base_a > 60.0 * 0.2, "the whole tick is on the cell's own edge, off its middle (%s)" % dir)
		assert_true(tip > 60.0 * 0.4, "the tip is at the edge (%s)" % dir)
		var side: Vector2 = Vector2(-facing.y, facing.x)
		assert_near((points[0] - rect.get_center()).dot(side), 0.0, "the tip is on the cell's axis", 0.001)


func test_facing_tick_backing_holds_the_tick() -> void:
	var rect: Rect2 = _rect(60.0)
	for dir: Vector2i in DIRS:
		var facing: Vector2 = Vector2(dir)
		var side: Vector2 = Vector2(-facing.y, facing.x)
		var ink: PackedVector2Array = BoardMarks.facing_tick_points(rect, dir, 2.0, false)
		var back: PackedVector2Array = BoardMarks.facing_tick_points(rect, dir, 2.0, true)
		assert_true((back[0] - ink[0]).dot(facing) > 0.0, "the backing's tip is past the tick's (%s)" % dir)
		assert_true((back[1] - ink[1]).dot(facing) < 0.0, "the backing's base is behind the tick's (%s)" % dir)
		assert_true(absf((back[1] - rect.get_center()).dot(side)) > absf((ink[1] - rect.get_center()).dot(side)),
			"the backing is wider (%s)" % dir)


func test_facing_tick_without_a_direction_is_nothing() -> void:
	assert_eq(BoardMarks.facing_tick_points(_rect(60.0), Vector2i.ZERO, 2.0, false).size(), 0, "no facing, no tick")
	assert_eq(BoardMarks.facing_tick_points(Rect2(0.0, 0.0, 0.0, 0.0), Vector2i.RIGHT, 2.0, false).size(), 0, "no cell, no tick")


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
