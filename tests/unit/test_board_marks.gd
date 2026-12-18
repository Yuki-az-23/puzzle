extends "res://tests/test_base.gd"
## The shared board marks (src/ui/board_marks.gd): the pure geometry behind
## the facing tick and the tap ring. The tick must stay inside its own cell
## in all four directions (the hint's bold arrow reaches into the next cell;
## this one must not), point the way it says, and the ring must grow from
## the tutorial stage's start radius to its end radius and fade to nothing;
## the hold ring is the board's own. Pure geometry: nothing is drawn.

const BoardMarks := preload("res://src/ui/board_marks.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")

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


func test_a_solid_frame_is_solid_and_differs_by_shape() -> void:
	var glass: Array[Dictionary] = BoardMarks.solid_frame_lines(6.0, 0.3, false)
	var parts: Array[StringName] = []
	for line: Dictionary in glass:
		parts.append(line["part"])
	assert_eq(parts, [&"backing", &"glow", &"line"] as Array[StringName], "glass: backing, glow, line")
	var contrast: Array[Dictionary] = BoardMarks.solid_frame_lines(6.0, 0.0, true)
	parts.clear()
	for line: Dictionary in contrast:
		parts.append(line["part"])
	assert_eq(parts, [&"backing", &"line", &"gap", &"inner"] as Array[StringName], "high contrast: no glow, a second inner line")
	for line: Dictionary in contrast:
		if line["part"] == &"line":
			assert_eq(line["inset"], 0.0, "the line's outer edge on the glass edge, as the cursor ring's")
		if line["part"] == &"inner":
			assert_true(float(line["width"]) >= 1.5 and float(line["inset"]) > 6.0, "the inner line inside, apart from the line")


## The path preview's collect ring stays inside the glass square, is a
## whole circle with nothing in its way, and leaves a gap where its stroke
## would cross the Observer's "O2" tag (2026-12-12: a 0.46 circle spilled
## past the glass and ran over the tag).
func test_collect_ring_stays_in_the_glass_and_clears_the_tag() -> void:
	var none: Array[Rect2] = []
	for cell: float in CELLS:
		for width: float in WIDTHS:
			var radius: float = BoardMarks.collect_ring_radius(cell, width)
			assert_true(radius + width * 0.5 <= cell * (0.5 - GridCell.GLASS_INSET) + 0.001 or radius <= cell * 0.1 + 0.001,
				"cell %.0f width %.0f: the stroke stays inside the glass" % [cell, width])
			var center: Vector2 = Vector2(cell, cell) * 0.5
			var whole: Vector2 = BoardMarks.collect_ring_span(center, radius, width, none)
			assert_near(whole.y - whole.x, TAU, "nothing in the way: a whole circle")
			# The Observer's tag in the top left corner (GridCell._draw_collector()).
			var tag: Rect2 = Rect2(Vector2(cell * 0.15, cell * 0.13) - Vector2(cell * 0.1, cell * 0.07), Vector2(cell * 0.2, cell * 0.14))
			var avoid: Array[Rect2] = [tag]
			var span: Vector2 = BoardMarks.collect_ring_span(center, radius, width, avoid)
			assert_true(span.y > span.x and span.y - span.x < TAU, "cell %.0f width %.0f: a gap at the tag" % [cell, width])
			var grown: Rect2 = tag.grow(width * 0.5)
			for i: int in 65:
				var angle: float = lerpf(span.x, span.y, float(i) / 64.0)
				var point: Vector2 = center + Vector2.from_angle(angle) * radius
				assert_false(grown.has_point(point), "cell %.0f width %.0f: the arc clears the tag at %.2f rad" % [cell, width, angle])
	var far: Array[Rect2] = [Rect2(Vector2(500.0, 500.0), Vector2(10.0, 10.0))]
	var span_far: Vector2 = BoardMarks.collect_ring_span(Vector2(30.0, 30.0), 25.0, 2.0, far)
	assert_near(span_far.y - span_far.x, TAU, "a box out of reach leaves no gap")
