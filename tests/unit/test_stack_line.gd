extends "res://tests/test_base.gd"
## StackLine (src/particles/stack_line.gd, spec 15.33 "one baseline"): the
## pure rule that puts the particles of one cell on their own travel line.
## Checks: one particle sits on the centre; n on one axis are on the line,
## centred, evenly spaced, the lead in front; the spacing table; a short line
## is a row of whole beads (BEAD_GAP apart, centred, the digits clear) at
## fit_scale(), and fit_scale()'s values; two travel
## axes keep two lines that do not sit on each other; two directions on one
## axis face each other; no bead leaves the cell for 1 to 16 particles of any
## density; which digits are drawn (4, 12 equal, 12 with two densities, a
## strip too narrow for a digit); the draw order (the lead last, so whole);
## which bead is the last of its line; an unknown direction; that its copy of
## the radius rule equals Particle.radius_for(); and that the file is pure.

const StackLine := preload("res://src/particles/stack_line.gd")
const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const Particle := preload("res://src/particles/particle.gd")

const CELL: float = 64.0


func _dirs(dir: Vector2i, count: int) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = []
	for i: int in count:
		dirs.append(dir)
	return dirs


func _all(density: int, count: int) -> Array[int]:
	var densities: Array[int] = []
	for i: int in count:
		densities.append(density)
	return densities


## The scale the board draws a stack of `count` with (GameBoard._stack_scale()).
func _scale(count: int) -> float:
	return 1.0 if count <= 1 else (0.9 if count == 2 else (0.78 if count <= 4 else 0.62))


## The scale ParticleSpawner.line_up() draws these with: the stack's scale,
## made smaller where a short line would not fit as a row of whole beads.
func _drawn(dirs: Array[Vector2i], densities: Array[int]) -> float:
	return StackLine.fit_scale(dirs, densities, CELL, _scale(dirs.size()))


func _offset(slot: Dictionary) -> Vector2:
	var offset: Vector2 = slot["offset"]
	return offset


func _digits(slots: Array[Dictionary]) -> Array[bool]:
	var digits: Array[bool] = []
	for slot: Dictionary in slots:
		var digit: bool = slot["digit"]
		digits.append(digit)
	return digits


func test_one_particle_sits_on_the_centre() -> void:
	for dir: Vector2i in GameTypes.DIRECTIONS:
		var slots: Array[Dictionary] = StackLine.slots(_dirs(dir, 1), _all(3, 1), CELL)
		assert_eq(slots.size(), 1)
		assert_eq(_offset(slots[0]), Vector2.ZERO, "dir %s" % dir)
		assert_true(slots[0]["lead"], "a lone particle leads")
		assert_true(slots[0]["last"], "and is the last of its line")
		assert_true(slots[0]["digit"], "and shows its digit")
		assert_eq(slots[0]["order"], 0)
	assert_eq(StackLine.slots(_dirs(RIGHT, 0), _all(1, 0), CELL).size(), 0, "nothing for an empty cell")


func test_spacing_table() -> void:
	assert_near(StackLine.spacing(1), 0.0)
	assert_near(StackLine.spacing(2), 0.3)
	assert_near(StackLine.spacing(3), 0.8 / 3.0)
	assert_near(StackLine.spacing(4), 0.2)
	assert_near(StackLine.spacing(5), 0.2, "the string starts where the short line ends")
	assert_near(StackLine.spacing(12), 0.8 / 11.0)
	assert_eq(StackLine.STRING_FROM, 5)
	for count: int in range(5, 17):
		assert_near(StackLine.spacing(count) * float(count - 1), StackLine.LINE_CELLS, "a string of %d is the whole line" % count)


func test_n_on_one_axis_are_on_the_line_centred_lead_first() -> void:
	for dir: Vector2i in GameTypes.DIRECTIONS:
		for count: int in range(2, 13):
			var scale: float = _drawn(_dirs(dir, count), _all(1, count))
			var slots: Array[Dictionary] = StackLine.slots(_dirs(dir, count), _all(1, count), CELL, scale)
			assert_eq(slots.size(), count)
			var along: Vector2 = Vector2(dir)
			var sum: float = 0.0
			var before: float = INF
			var step: float = (_offset(slots[0]) - _offset(slots[1])).dot(along)
			if count < StackLine.STRING_FROM:
				var whole: float = 2.0 * StackLine.radius(1, CELL, scale) + StackLine.BEAD_GAP * CELL
				assert_near(step, whole, "a short line of %d is a row of whole beads" % count, 0.001)
			else:
				assert_true(step > 0.0 and step <= StackLine.spacing(count) * CELL + 0.001, "never wider than the table: %d" % count)
			for index: int in count:
				var offset: Vector2 = _offset(slots[index])
				var t: float = offset.dot(along)
				assert_near((offset - along * t).length(), 0.0, "on the line: dir %s, %d of %d" % [dir, index, count])
				assert_true(t < before, "each one behind the one before it: dir %s, %d of %d" % [dir, index, count])
				if index > 0:
					assert_near(before - t, step, "evenly spaced", 0.001)
				before = t
				sum += t
				assert_eq(slots[index]["lead"], index == 0, "only the first leads")
				assert_eq(slots[index]["last"], index == count - 1, "only the last is the end of the line")
			assert_near(sum, 0.0, "centred on the cell centre: dir %s, %d" % [dir, count], 0.001)
			assert_true(_offset(slots[0]).dot(along) > 0.0, "the lead is in front")


func test_two_axes_keep_two_lines() -> void:
	var dirs: Array[Vector2i] = [RIGHT, DOWN, RIGHT, DOWN, DOWN]
	var slots: Array[Dictionary] = StackLine.slots(dirs, _all(2, 5), CELL)
	assert_eq(slots.size(), 5)
	for index: int in dirs.size():
		var offset: Vector2 = _offset(slots[index])
		if dirs[index] == RIGHT:
			assert_near(offset.y, 0.0, "the horizontal ones stay on the horizontal line")
		else:
			assert_near(offset.x, 0.0, "the vertical ones stay on the vertical line")
	assert_true(slots[0]["lead"] and slots[1]["lead"], "each line has its lead")
	assert_false(slots[2]["lead"] or slots[3]["lead"] or slots[4]["lead"])
	assert_true(slots[2]["last"] and slots[4]["last"], "each line has its last")
	assert_false(slots[3]["last"])
	assert_true(_offset(slots[0]).x > _offset(slots[2]).x, "the horizontal lead is in front")
	assert_true(_offset(slots[1]).y > _offset(slots[3]).y and _offset(slots[3]).y > _offset(slots[4]).y, "the vertical lead is in front")
	# No two beads on the same spot, and the two lines keep clear of each
	# other where they would cross.
	for a: int in slots.size():
		for b: int in range(a + 1, slots.size()):
			var apart: float = _offset(slots[a]).distance_to(_offset(slots[b]))
			assert_true(apart > 0.5, "%d and %d are not on one spot" % [a, b])
			if dirs[a] != dirs[b]:
				assert_true(apart > CELL * 0.2, "%d and %d, on two lines, are apart" % [a, b])
	assert_true(_offset(slots[0]).x < 0.0 and _offset(slots[1]).y < 0.0, "neither lead has reached the centre")


func test_two_lone_particles_that_cross_are_not_on_top_of_each_other() -> void:
	var dirs: Array[Vector2i] = [LEFT, UP]
	var slots: Array[Dictionary] = StackLine.slots(dirs, _all(1, 2), CELL)
	var first: Vector2 = _offset(slots[0])
	var second: Vector2 = _offset(slots[1])
	assert_near(first.y, 0.0, "on its own line")
	assert_near(second.x, 0.0, "on its own line")
	assert_true(first.x > 0.0, "the one going left has not reached the centre")
	assert_true(second.y > 0.0, "the one going up has not reached the centre")
	assert_true(first.distance_to(second) >= CELL * StackLine.CROSS_BACK, "apart")
	assert_true(slots[0]["lead"] and slots[1]["lead"])
	assert_true(slots[0]["digit"] and slots[1]["digit"])


func test_two_directions_on_one_axis_face_each_other() -> void:
	var dirs: Array[Vector2i] = [RIGHT, LEFT, RIGHT, LEFT]
	var slots: Array[Dictionary] = StackLine.slots(dirs, _all(1, 4), CELL)
	for slot: Dictionary in slots:
		assert_near(_offset(slot).y, 0.0, "one line")
	# Each group stays on the side it came from, its lead nearest the other.
	assert_true(_offset(slots[2]).x < _offset(slots[0]).x and _offset(slots[0]).x < 0.0, "going right: left of the centre, lead in front")
	assert_true(_offset(slots[3]).x > _offset(slots[1]).x and _offset(slots[1]).x > 0.0, "going left: right of the centre, lead in front")
	assert_true(slots[0]["lead"] and slots[1]["lead"])
	assert_true(slots[2]["last"] and slots[3]["last"])
	var sum: float = 0.0
	for slot: Dictionary in slots:
		sum += _offset(slot).x
	assert_near(sum, 0.0, "centred", 0.001)


func test_never_outside_the_cell() -> void:
	for cell: float in [18.0, 24.0, 32.0, 64.0, 96.0]:
		for count: int in range(1, 17):
			var scale: float = _scale(count)
			for density: int in [1, 4, 9]:
				for mixed: bool in [false, true]:
					var dirs: Array[Vector2i] = []
					for index: int in count:
						dirs.append(DOWN if mixed and index % 3 == 1 else (LEFT if mixed and index % 3 == 2 else RIGHT))
					var slots: Array[Dictionary] = StackLine.slots(dirs, _all(density, count), cell, scale)
					for slot: Dictionary in slots:
						var offset: Vector2 = _offset(slot)
						var reach: float = maxf(absf(offset.x), absf(offset.y)) + StackLine.radius(density, cell, scale)
						assert_true(reach <= cell * 0.5 + 0.001, "cell %d, %d of density %d (mixed %s): reaches %.1f px" % [cell, count, density, mixed, reach])


func test_small_beads_keep_the_planned_spacing() -> void:
	# The cell bound shortens a line of big beads. A string of density 1
	# loses under 4 % (its end beads touch the cell's edge), and a string of
	# density 9 is still a line. (Short lines: the row tests below.)
	for count: int in range(StackLine.STRING_FROM, 13):
		var slots: Array[Dictionary] = StackLine.slots(_dirs(RIGHT, count), _all(1, count), CELL, _scale(count))
		var step: float = _offset(slots[0]).x - _offset(slots[1]).x
		assert_true(step >= StackLine.spacing(count) * CELL * 0.96, "%d: %.2f px" % [count, step])
	var big: Array[Dictionary] = StackLine.slots(_dirs(RIGHT, 5), _all(9, 5), CELL, _scale(5))
	assert_true(_offset(big[0]).x - _offset(big[4]).x >= CELL * 0.5, "five of density 9 still spread over half a cell")


func test_a_short_line_is_a_row_of_whole_beads() -> void:
	# Particles polish: two beads of 9 going one way drew "9 9" with one digit
	# cut off, and four small beads read as one blue bar. Up to 4 on one axis
	# (no other axis in the cell), drawn at fit_scale(), are whole beads
	# BEAD_GAP apart, centred, every digit clear of its neighbour.
	var cases: Array = [[9, 9], [1, 1, 1, 1], [9, 1], [1, 9, 4], [5, 5, 5], [2, 9, 2, 9], [4, 4]]
	for densities_raw: Array in cases:
		var densities: Array[int] = []
		for density: int in densities_raw:
			densities.append(density)
		for dir: Vector2i in GameTypes.DIRECTIONS:
			var dirs: Array[Vector2i] = _dirs(dir, densities.size())
			var scale: float = _drawn(dirs, densities)
			var slots: Array[Dictionary] = StackLine.slots(dirs, densities, CELL, scale)
			var along: Vector2 = Vector2(dir)
			var front: float = _offset(slots[0]).dot(along) + StackLine.radius(densities[0], CELL, scale)
			var last: int = densities.size() - 1
			var back: float = _offset(slots[last]).dot(along) - StackLine.radius(densities[last], CELL, scale)
			if scale > StackLine.FIT_SCALE_MIN:
				assert_near(front + back, 0.0, "%s %s: the row is centred" % [densities, dir], 0.001)
			assert_true(back >= -CELL * 0.5 - 0.001, "%s %s: inside the cell behind" % [densities, dir])
			assert_true(front <= CELL * 0.5 + 0.001, "%s %s: inside the cell" % [densities, dir])
			for index: int in range(1, densities.size()):
				var apart: float = (_offset(slots[index - 1]) - _offset(slots[index])).dot(along)
				var edges: float = StackLine.radius(densities[index - 1], CELL, scale) + StackLine.radius(densities[index], CELL, scale)
				var digits: float = (StackLine.digit_width(densities[index - 1], CELL, scale) + StackLine.digit_width(densities[index], CELL, scale)) * 0.5
				if scale > StackLine.FIT_SCALE_MIN:
					assert_near(apart - edges, StackLine.BEAD_GAP * CELL, "%s %s: %d and %d just apart" % [densities, dir, index - 1, index], 0.001)
				assert_true(apart > digits, "%s %s: the digits of %d and %d are clear" % [densities, dir, index - 1, index])
				assert_true(slots[index]["digit"], "%s: every digit of a short line is drawn" % [densities])


func test_fit_scale() -> void:
	var one: float = StackLine.radius(1, 1.0)
	var nine: float = StackLine.radius(9, 1.0)
	var pair: Array[int] = [9, 9]
	assert_near(StackLine.fit_scale(_dirs(RIGHT, 2), pair, CELL, 0.9), (1.0 - StackLine.BEAD_GAP) / (4.0 * nine), "two of 9")
	assert_near(StackLine.fit_scale(_dirs(UP, 4), _all(1, 4), CELL, 0.78), (1.0 - 3.0 * StackLine.BEAD_GAP) / (8.0 * one), "four of 1")
	assert_near(StackLine.fit_scale(_dirs(RIGHT, 2), _all(1, 2), CELL, 0.9), 0.9, "two small beads fit at the stack's scale")
	assert_near(StackLine.fit_scale(_dirs(RIGHT, 4), _all(9, 4), CELL, 0.78), StackLine.FIT_SCALE_MIN, "never below the floor")
	assert_near(StackLine.fit_scale(_dirs(RIGHT, 1), _all(9, 1), CELL, 1.0), 1.0, "one particle keeps its size")
	assert_near(StackLine.fit_scale(_dirs(RIGHT, 5), _all(9, 5), CELL, 0.62), 0.62, "a string keeps the stack's scale")
	var crossed: Array[Vector2i] = [RIGHT, DOWN, RIGHT]
	assert_near(StackLine.fit_scale(crossed, _all(9, 3), CELL, 0.78), 0.78, "a crossed cell keeps the stack's scale")
	var meeting: Array[Vector2i] = [RIGHT, LEFT]
	assert_near(StackLine.fit_scale(meeting, pair, CELL, 0.9), (1.0 - StackLine.BEAD_GAP) / (4.0 * nine), "a head-on pair is a row too")
	assert_near(StackLine.fit_scale(_dirs(RIGHT, 2), pair, CELL, 0.5), 0.5, "never larger than asked")


func test_digits_up_to_four_are_all_drawn() -> void:
	for count: int in range(1, 5):
		var digits: Array[bool] = _digits(StackLine.slots(_dirs(RIGHT, count), _all(1, count), CELL, 0.78))
		for digit: bool in digits:
			assert_true(digit, "every digit of %d" % count)


func test_digits_of_twelve_equal() -> void:
	var digits: Array[bool] = _digits(StackLine.slots(_dirs(RIGHT, 12), _all(1, 12), CELL, 0.62))
	assert_true(digits[0], "the lead shows the number")
	for index: int in range(1, 12):
		assert_false(digits[index], "bead %d shows none: one number, not twelve" % index)


func test_digits_of_a_string_with_two_densities() -> void:
	# Five on a 96 px cell: the strip behind each bead is wide enough for a digit.
	var densities: Array[int] = [2, 2, 3, 3, 3]
	var digits: Array[bool] = _digits(StackLine.slots(_dirs(RIGHT, 5), densities, 96.0, 0.62))
	assert_eq(digits, [true, false, true, false, false] as Array[bool], "the lead, and the first bead that differs")
	# Twelve on a 64 px cell: the strip is 4.7 px, narrower than a digit, so
	# only the lead shows one; the cell's text still tells every density.
	var twelve: Array[int] = [1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2]
	var slots: Array[Dictionary] = StackLine.slots(_dirs(RIGHT, 12), twelve, CELL, 0.62)
	var strip: float = _offset(slots[5]).x - _offset(slots[6]).x
	assert_true(strip < StackLine.digit_width(2, CELL, 0.62), "the strip is narrower than the digit")
	digits = _digits(slots)
	assert_true(digits[0])
	for index: int in range(1, 12):
		assert_false(digits[index], "bead %d: no room for a digit" % index)
	# Seven on the same cell have the room: a digit is never under 12 px high
	# (7.4 px wide), so a string of up to seven can show a second number here
	# (before the phone audit eight could, with a digit of 8 px).
	var seven: Array[int] = [1, 1, 1, 1, 2, 2, 2]
	digits = _digits(StackLine.slots(_dirs(RIGHT, 7), seven, CELL, 0.62))
	for index: int in 7:
		assert_eq(digits[index], index == 0 or index == 4, "bead %d of seven" % index)


func test_draw_order_leaves_the_lead_whole() -> void:
	var dirs: Array[Vector2i] = [RIGHT, DOWN, RIGHT, RIGHT, DOWN]
	var slots: Array[Dictionary] = StackLine.slots(dirs, _all(1, 5), CELL)
	var seen: Dictionary[int, bool] = {}
	for slot: Dictionary in slots:
		var order: int = slot["order"]
		assert_true(order >= 0 and order < 5 and not seen.has(order), "orders are 0..n-1, each once")
		seen[order] = true
	assert_true(int(slots[0]["order"]) > int(slots[2]["order"]) and int(slots[2]["order"]) > int(slots[3]["order"]), "the back is drawn first, the lead last")
	assert_true(int(slots[1]["order"]) > int(slots[4]["order"]))


func test_an_unknown_direction_is_read_as_right() -> void:
	var dirs: Array[Vector2i] = [Vector2i.ZERO, RIGHT]
	var slots: Array[Dictionary] = StackLine.slots(dirs, _all(1, 2), CELL)
	assert_near(_offset(slots[0]).y, 0.0)
	assert_true(_offset(slots[0]).x > _offset(slots[1]).x, "it leads the line going right")
	assert_true(slots[0]["lead"])
	assert_false(slots[1]["lead"])
	# A missing density is read as 1, so a caller's short list cannot crash it.
	var short: Array[int] = [3]
	assert_eq(StackLine.slots(_dirs(RIGHT, 3), short, CELL).size(), 3)


func test_radius_rule_is_the_particles() -> void:
	for density: int in range(0, 12):
		for cell: float in [18.0, 32.0, 64.0]:
			assert_near(StackLine.radius(density, cell, 1.0), Particle.radius_for(density, cell), "density %d, cell %d" % [density, cell])
	assert_near(StackLine.radius(4, 64.0, 0.5), Particle.radius_for(4, 64.0) * 0.5)
	# The digit's size is BeadNumbers.text_px(), as it is drawn: at least
	# 12 px whatever the stack's scale (before the phone audit 8 px times it).
	for density: int in range(1, 10):
		for cell: float in [24.0, 34.0, 64.0, 96.0]:
			for scale: float in [1.0, 0.62]:
				var drawn: float = StackLine.radius(density, cell, scale)
				assert_near(StackLine.digit_width(density, cell, scale), float(BeadNumbers.text_px(drawn)) * StackLine.DIGIT_ASPECT, "density %d, cell %d, x%.2f" % [density, cell, scale])


func test_the_rules_are_pure() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/particles/stack_line.gd")
	assert_true(source.begins_with("extends RefCounted"))
	for line: String in source.split("\n"):
		if not line.contains("preload(") or line.strip_edges().begins_with("#"):
			continue
		assert_true(line.contains("game_types.gd"), "it preloads game_types.gd only: " + line)
