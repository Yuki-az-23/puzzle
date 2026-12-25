extends "res://tests/test_base.gd"
## ObserverRing (src/grid/observer_ring.gd; phone audit F1, F2, F6): the
## Observer's ring at every cell size. It stays on its cell, it is a circle
## wherever a circle holds two rows of digits, its full line never touches
## them, and a share of its length is a share of the ring on every shape.

const ObserverRing := preload("res://src/grid/observer_ring.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const EXTENTS: Array[float] = [22.0, 23.0, 24.0, 25.0, 26.0, 27.0, 28.0, 30.0, 32.0, 34.0, 38.0, 43.0, 45.0, 50.0, 57.0, 64.0, 65.0, 75.0, 104.0]


func test_the_ring_stays_on_its_cell() -> void:
	for hc: bool in [false, true]:
		for extent: float in EXTENTS:
			var ring: Dictionary = ObserverRing.shape(extent, hc)
			var half: float = ring[&"half"]
			assert_true(half <= extent * 0.5 - ObserverRing.EDGE_PX + 0.001, "%d px: the ring's outer edge is on the cell" % extent)
			assert_true((ring[&"clear_half"] as float) > 0.0, "%d px: it leaves room inside" % extent)
			for point: Vector2 in ObserverRing.path(ring, (ring[&"stroke"] as float) * 0.5, -PI * 0.5, PI * 1.5):
				assert_true(maxf(absf(point.x), absf(point.y)) + (ring[&"stroke"] as float) * 0.5 <= extent * 0.5 + 0.001, "%d px: no point of the line leaves the cell" % extent)


## The line is as thick as the delivered ring always was (7 % of the cell,
## at least 3 px) from 36 px up; under that it gives way to the digits.
func test_the_full_line_keeps_its_width_where_it_fits() -> void:
	for extent: float in EXTENTS:
		var stroke: float = ObserverRing.shape(extent)[&"stroke"]
		var before: float = maxf(3.0, extent * 0.07)
		if extent >= 36.0:
			assert_near(stroke, before, "%d px: the delivered ring's width" % extent)
		else:
			assert_true(stroke < before and stroke >= 1.0, "%d px: %.2f px" % [extent, stroke])
		assert_true((ring_thin(extent)) < stroke + 0.0001, "%d px: the quiet ring is never thicker" % extent)


func ring_thin(extent: float) -> float:
	return ObserverRing.shape(extent)[&"thin"]


## Two rows of two digits never touch the full line: measured here from
## the digits' own box, not from the helper's.
func test_two_rows_of_digits_clear_the_full_line() -> void:
	var face: Font = ThemePalette.font()
	var wide: float = face.get_string_size("00", HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x * 0.5
	for extent: float in EXTENTS:
		var ring: Dictionary = ObserverRing.shape(extent)
		var tall: float = float(UiStyle.MIN_TEXT_PX) * GridCell.GLYPH_HALF_EM * 2.0 + ObserverRing.row_half_gap(extent)
		var box: Rect2 = Rect2(-wide, -tall, wide * 2.0, tall * 2.0)
		assert_true(ObserverRing.clears(ring, box), "%d px: the two rows are in the clear region" % extent)
		# The distance from every corner of the box to the line's inner edge.
		var inner: PackedVector2Array = ObserverRing.path(ring, ring[&"stroke"] as float, -PI * 0.5, PI * 1.5)
		var nearest: float = INF
		for corner: Vector2 in [box.position, box.end]:
			for i: int in range(1, inner.size()):
				nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(corner, inner[i - 1], inner[i]).distance_to(corner))
		assert_true(nearest >= 0.65, "%d px: %.2f px between the digits and the line" % [extent, nearest])


## The late boards on a small phone held sideways have cells of 15 to 21 px
## (568x270, 667x325). Two rows of 12 px digits are higher than such a cell,
## so there the ring stops getting smaller: it stands a little over the
## cell's edge, whole round its number (before, a dark plate cut it to
## slivers at the sides, and at 15 px the number hung on the board alone).
func test_on_the_smallest_cells_the_ring_stands_over_the_edge() -> void:
	var last_over: float = 0.0
	for extent: float in [21.0, 20.0, 19.0, 18.0, 17.0, 16.0, 15.0]:
		for hc: bool in [false, true]:
			var ring: Dictionary = ObserverRing.shape(extent, hc)
			var box: Vector2 = ObserverRing.rows_box(extent)
			assert_true(ObserverRing.clears(ring, Rect2(-box, box * 2.0)), "%d px: the two rows are in the clear region" % extent)
			assert_true((ring[&"stroke"] as float) >= 1.0, "%d px: a line that is seen" % extent)
			assert_true((ring[&"corner"] as float) >= 1.5 and (ring[&"corner"] as float) <= (ring[&"half"] as float), "%d px: round corners" % extent)
			var over: float = ObserverRing.over_cell(extent, hc)
			assert_near(over, maxf((ring[&"half"] as float) - extent * 0.5, 0.0), "%d px: how far it stands over" % extent)
			assert_true(over >= last_over - 0.001, "%d px: more on a smaller cell" % extent)
			assert_true(over <= 3.0, "%d px: never more than 3 px (%.2f)" % [extent, over])
			last_over = over
	for extent: float in EXTENTS:
		assert_near(ObserverRing.over_cell(extent), 0.0, "%d px: on its cell" % extent)


func test_it_is_a_circle_where_a_circle_holds_the_number() -> void:
	for extent: float in [36.0, 38.0, 43.0, 50.0, 57.0, 64.0, 75.0, 104.0]:
		var ring: Dictionary = ObserverRing.shape(extent)
		assert_near(ring[&"corner"] as float, ring[&"half"] as float, "%d px: a circle" % extent)
	for extent: float in [22.0, 24.0, 28.0]:
		var ring: Dictionary = ObserverRing.shape(extent)
		assert_true((ring[&"corner"] as float) < (ring[&"half"] as float), "%d px: its sides flatten" % extent)
		assert_true((ring[&"corner"] as float) >= extent * 0.12, "%d px: its corners stay round (%.1f px)" % [extent, ring[&"corner"]])


## Angles are shares of the length: a quarter turn is a quarter of the way
## round, starts at the top and runs clockwise, on a circle and on a
## rounded square alike.
func test_a_share_of_the_turn_is_a_share_of_the_length() -> void:
	for extent: float in [22.0, 28.0, 43.0, 104.0]:
		var ring: Dictionary = ObserverRing.shape(extent)
		var whole: PackedVector2Array = ObserverRing.path(ring, 1.0, -PI * 0.5, PI * 1.5)
		assert_true(whole[0].is_equal_approx(whole[whole.size() - 1]), "%d px: a whole turn is closed" % extent)
		assert_true(absf(whole[0].x) < 0.01 and whole[0].y < 0.0, "%d px: it starts at the top" % extent)
		var total: float = _length(whole)
		for share: float in [0.125, 0.25, 0.5, 0.8]:
			var part: PackedVector2Array = ObserverRing.path(ring, 1.0, -PI * 0.5, -PI * 0.5 + TAU * share)
			assert_near(_length(part) / total, share, "%d px: %.3f of a turn" % [extent, share], 0.01)
		var quarter: PackedVector2Array = ObserverRing.path(ring, 1.0, -PI * 0.5, 0.0)
		var end: Vector2 = quarter[quarter.size() - 1]
		assert_true(end.x > 0.0 and absf(end.y) < 0.01, "%d px: a quarter turn ends on the right" % extent)


func _length(points: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, points.size()):
		sum += points[i].distance_to(points[i - 1])
	return sum


## The light of a particle that arrives closes from outside and ends beside
## the ring: at every size and at every moment no part of it lies on the
## ring's line or on the room of the number (before, a green ring fell
## through the count of a fed Observer: faults 206, 208).
func test_the_fed_light_stays_off_the_ring_and_the_number() -> void:
	for hc: bool in [false, true]:
		for extent: float in EXTENTS:
			var ring: Dictionary = ObserverRing.shape(extent, hc)
			var width: float = ObserverRing.closing_width(ring)
			assert_true(width > 0.9 and width <= ObserverRing.CLOSE_WIDTH, "%d px: a line that is seen (%.1f)" % [extent, width])
			var outline: PackedVector2Array = ObserverRing.path(ring, 0.0, -PI * 0.5, PI * 1.5)
			var before: float = INF
			for share: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
				var loop: PackedVector2Array = ObserverRing.closing_path(ring, extent, share)
				assert_true(loop[0].is_equal_approx(loop[loop.size() - 1]), "%d px: a closed loop" % extent)
				var nearest: float = INF
				for point: Vector2 in loop:
					assert_false(Geometry2D.is_point_in_polygon(point, outline), "%d px at %.2f: outside the ring" % [extent, share])
					for i: int in range(1, outline.size()):
						nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(point, outline[i - 1], outline[i]).distance_to(point))
				assert_true(nearest >= width * 0.5 - 0.1, "%d px at %.2f: %.2f px off the ring" % [extent, share, nearest])
				assert_true(nearest <= before + 0.01, "%d px: it only closes" % extent)
				before = nearest


func test_what_is_outside_and_what_clears() -> void:
	var ring: Dictionary = ObserverRing.shape(80.0)
	assert_true(ObserverRing.clears(ring, Rect2(-10, -5, 20, 10)))
	assert_false(ObserverRing.clears(ring, Rect2(-40, -5, 80, 10)))
	assert_true(ObserverRing.clears_disc(ring, Vector2(0, -10), 5.0))
	assert_false(ObserverRing.clears_disc(ring, Vector2(0, -24), 5.0))
	assert_true(ObserverRing.outside(ring, Rect2(-39, -39, 12, 9), 1.0), "a tag in the corner")
	assert_false(ObserverRing.outside(ring, Rect2(-30, -30, 12, 9), 1.0), "a tag on the ring")
	assert_near(ObserverRing.reach_at(ring, 0.0), ring[&"clear_half"] as float, "across the middle")
	assert_near(ObserverRing.reach_at(ring, 500.0), 0.0, "past the ring")


## LineMesh gathers lines, dashes, arrows and shapes in one list.
func test_line_mesh_is_one_plain_triangle_list() -> void:
	var mesh: LineMesh = LineMesh.new(0.5)
	assert_true(mesh.is_empty())
	mesh.line(PackedVector2Array([Vector2(0, 0), Vector2(20, 0)]), Color.WHITE, 2.0)
	var lines: int = mesh.points.size()
	assert_true(lines > 0 and lines % 3 == 0)
	mesh.dashes(Vector2(0, 10), Vector2(20, 10), Color.RED, 2.0, 5.0, 3.0)
	# Dashes at 0..5, 8..13, 16..20: two triangles each.
	assert_eq(mesh.points.size() - lines, 18, "three dashes")
	mesh.arrow(Vector2(20, 20), Vector2.RIGHT, 6.0, 8.0, Color.RED)
	mesh.shape(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), Color.BLUE)
	assert_eq(mesh.points.size(), mesh.colors.size(), "one colour a point")
	assert_eq(mesh.points.size() % 3, 0)
	var before: int = mesh.points.size()
	mesh.dashes(Vector2(0, 0), Vector2(0.1, 0), Color.RED, 2.0, 5.0, 3.0)
	mesh.arrow(Vector2.ZERO, Vector2.ZERO, 6.0, 8.0, Color.RED)
	mesh.shape(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]), Color(1, 1, 1, 0))
	assert_eq(mesh.points.size(), before, "nothing for nothing")


## The outline the board's ready halo goes round (GridCell.outline_box()): the
## ring wherever it is the Observer's outermost line, the glass square on a
## roomy cell, whose rings are inside it.
func test_the_outline_of_an_observer_holds_its_ring() -> void:
	for extent: float in [15.0, 18.0, 21.0, 24.0, 30.0, 45.0, 64.0, 65.0, 104.0]:
		var cell: GridCell = GridCell.new()
		cell.size = Vector2(extent, extent)
		cell.set_collector(1, [0] as Array[int], 3)
		var out: Dictionary = cell.outline_box()
		var box: Rect2 = out[&"rect"]
		var ring: Dictionary = ObserverRing.shape(extent)
		var half: float = ring[&"half"]
		assert_true(box.grow(0.01).encloses(Rect2(Vector2(extent, extent) * 0.5 - Vector2(half, half), Vector2(half, half) * 2.0)), "%d px: the ring is inside it" % extent)
		if extent < ObserverRing.ROOMY_EXTENT:
			assert_near(box.size.x, half * 2.0, "%d px: it is the ring" % extent)
			assert_near(out[&"radius"] as float, ring[&"corner"] as float, "%d px: with the ring's corners" % extent)
		else:
			assert_eq(box, GridCell.glass_rect(cell.size), "%d px: the glass square" % extent)
		assert_false(cell.tag_rect().has_area(), "%d px: no tag asked for" % extent)
		cell.show_index = true
		var tag: Rect2 = cell.tag_rect()
		var drawn: bool = false
		for label: Dictionary in cell.drawn_labels():
			drawn = drawn or label[&"text"] == cell.index_tag()
		assert_eq(tag.has_area(), drawn, "%d px: the tag's box where the tag is drawn" % extent)
		cell.free()


## A lost cross stands on the ring's line (StreamPaths.ring_spots()): between
## the two circles of a roomy ring, on the one line of a smaller one, on the
## flat sides of the smallest.
func test_the_ring_line_beside_a_lane() -> void:
	for hc: bool in [false, true]:
		for extent: float in [15.0, 22.0, 28.0, 40.0, 57.0, 64.0, 82.0, 104.0]:
			var ring: Dictionary = ObserverRing.shape(extent, hc)
			var most: float = ring[&"half"]
			var roomy: bool = ring[&"roomy"]
			var least: float = ring[&"inner"] if roomy else ring[&"clear_half"]
			var straight: float = ObserverRing.line_at(ring, 0.0)
			assert_true(straight < most and straight > least, "%d px: in the ring's band (%.1f of %.1f to %.1f)" % [extent, straight, least, most])
			var last: float = straight
			for step: int in 9:
				var off: float = float(step) * straight / 10.0
				var at: float = ObserverRing.line_at(ring, off)
				assert_true(at <= last + 0.001 and at > 0.0, "%d px: it bends away beside the lane" % extent)
				assert_near(ObserverRing.line_at(ring, -off), at, "%d px: the same on both sides" % extent)
				last = at
			assert_eq(ObserverRing.line_at(ring, most + 1.0), 0.0, "%d px: past its side there is none" % extent)
