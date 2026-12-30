extends "res://tests/test_base.gd"
## Unit tests for the numbers of the particles while a wave plays (phone
## audit 2026-12-22, #174 and #211): src/particles/bead_numbers.gd (a number
## is readable or not drawn; a line of beads too small for theirs carries one
## plate), how Particle and ParticleSpawner use it, and src/ui/look/plate.gd
## (the plate itself).

const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const StackLine := preload("res://src/particles/stack_line.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Plate := preload("res://src/ui/look/plate.gd")

## The cells of the late levels on a phone, and of the early ones.
const CELLS: Array[float] = [22.0, 26.0, 28.0, 34.0, 38.0, 47.0, 62.0, 87.0]
const PX: int = 12


static func _width(text: String) -> float:
	return float(text.length()) * 7.4


func _bead(at: Vector2, radius: float, dir: Vector2i, text: String, lead: bool = true, alpha: float = 1.0, cell: Vector2i = Vector2i(3, 3)) -> Dictionary:
	return {"at": at, "radius": radius, "dir": dir, "cell": cell, "text": text, "alpha": alpha, "type": 1, "lead": lead}


func _plates(beads: Array[Dictionary], room: Rect2 = Rect2()) -> Array[Dictionary]:
	return BeadNumbers.plates(beads, PX, room, _width)


## A layer (outside the tree) with one cell's stack, lined up as the board
## does it.
func _stack(cell_px: float, densities: Array[int], dir: Vector2i, at: Vector2i = Vector2i(3, 3)) -> ParticleSpawner:
	var layer: ParticleSpawner = ParticleSpawner.new()
	layer.cell_size = cell_px
	var group: Array[Particle] = []
	for index: int in densities.size():
		group.append(layer.spawn({"id": index + 1, "type": 1, "density": densities[index], "state": 0, "dir": dir, "pos": at}))
	layer.line_up(group)
	for particle: Particle in group:
		particle.position = layer.cell_center(at) + particle.stack_offset
	return layer


func test_a_number_is_readable_or_not_drawn() -> void:
	assert_true(BeadNumbers.FITS_FROM * 2.0 > 12.0, "a 12 px number stands inside the bead that carries it")
	assert_false(BeadNumbers.fits(BeadNumbers.FITS_FROM - 0.01))
	assert_true(BeadNumbers.fits(BeadNumbers.FITS_FROM))
	assert_eq(BeadNumbers.text_px(BeadNumbers.FITS_FROM), UiStyle.MIN_TEXT_PX, "never under the least text size")
	assert_eq(BeadNumbers.text_px(20.0), 23, "and growing with the bead, as before (1.15 of its radius)")


func test_a_lead_always_shows_its_number() -> void:
	# Every line a level can send, on every cell: the number of the bead in
	# front is on that bead, or on the one plate of its line.
	for cell_px: float in CELLS:
		for count: int in [1, 2, 3, 4, 5, 7, 12]:
			for density: int in [1, 2, 5, 9]:
				var densities: Array[int] = []
				densities.resize(count)
				densities.fill(density)
				for dir: Vector2i in [RIGHT, UP]:
					var label: String = "%d of density %d going %s on a %.0f px cell" % [count, density, dir, cell_px]
					var layer: ParticleSpawner = _stack(cell_px, densities, dir)
					var lead: Particle = layer.get_particle(1)
					var plates: Array[Dictionary] = layer.numbers_now()
					if BeadNumbers.fits(lead.drawn_radius()):
						assert_true(plates.is_empty(), label + ": the beads carry theirs")
					else:
						assert_eq(plates.size(), 1, label + ": one plate")
						if plates.size() == 1:
							assert_eq(plates[0]["text"], str(density), label)
					layer.free()


func test_a_plate_stands_beside_its_line() -> void:
	# Above a line that runs sideways, to the right of one that runs up or
	# down; it touches no bead of its line and is as large as a stream's.
	for dir: Vector2i in [RIGHT, LEFT, UP, DOWN]:
		var layer: ParticleSpawner = _stack(28.0, [1, 1, 1, 1] as Array[int], dir)
		var plate: Dictionary = layer.numbers_now()[0]
		var rect: Rect2 = plate["rect"]
		var center: Vector2 = layer.cell_center(Vector2i(3, 3))
		for particle: Particle in layer.all_particles():
			var body: Rect2 = Rect2(particle.position, Vector2.ZERO).grow(particle.drawn_radius())
			assert_false(rect.intersects(body), "going %s: off bead %d" % [dir, particle.particle_id])
		if dir.y == 0:
			assert_near(rect.get_center().x, center.x, "over the middle of the line", 0.01)
			assert_true(rect.end.y < center.y, "above it")
		else:
			assert_near(rect.get_center().y, center.y, "at the middle of the line", 0.01)
			assert_true(rect.position.x > center.x, "to its right")
		assert_true(rect.size.y >= 12.0, "room for a 12 px number")
		assert_true(maxf(absf(rect.position.y - center.y), absf(rect.end.x - center.x)) < 28.0, "near its line")
		layer.free()


func test_a_plate_turns_to_the_other_side_at_the_edge() -> void:
	var room: Rect2 = Rect2(0.0, 0.0, 280.0, 280.0)
	var top: Array[Dictionary] = [_bead(Vector2(100.0, 14.0), 5.0, RIGHT, "2")]
	assert_true((_plates(top, room)[0]["rect"] as Rect2).position.y > 14.0, "under a line in the top row")
	assert_true((_plates(top)[0]["rect"] as Rect2).end.y < 14.0, "above it where nothing limits it")
	var right: Array[Dictionary] = [_bead(Vector2(266.0, 100.0), 5.0, DOWN, "2")]
	assert_true((_plates(right, room)[0]["rect"] as Rect2).end.x < 266.0, "left of a line in the last column")
	var middle: Array[Dictionary] = [_bead(Vector2(100.0, 100.0), 5.0, DOWN, "2")]
	assert_true((_plates(middle, room)[0]["rect"] as Rect2).position.x > 100.0)


func test_equal_beads_show_one_number_others_theirs() -> void:
	var beads: Array[Dictionary] = [
		_bead(Vector2(110.0, 50.0), 5.0, RIGHT, "3"),
		_bead(Vector2(100.0, 50.0), 5.0, RIGHT, "2", false),
		_bead(Vector2(90.0, 50.0), 5.0, RIGHT, "2", false),
	]
	assert_eq(_plates(beads)[0]["text"], "2 2 3", "in the order they are seen, the lead in front")
	beads[0]["text"] = "2"
	assert_eq(_plates(beads)[0]["text"], "2", "one number for equal beads")
	# Beads behind that hide theirs (a string) leave the lead's.
	beads[0]["text"] = "3"
	beads[1]["text"] = ""
	beads[2]["text"] = ""
	assert_eq(_plates(beads)[0]["text"], "3")
	# Four that differ are too long for a plate: the lead speaks for them.
	var four: Array[Dictionary] = []
	for index: int in 4:
		four.append(_bead(Vector2(110.0 - 8.0 * float(index), 50.0), 4.0, RIGHT, str(index + 1), index == 0))
	assert_eq(_plates(four)[0]["text"], "1")


func test_a_bead_that_carries_its_number_is_not_on_the_plate() -> void:
	var beads: Array[Dictionary] = [
		_bead(Vector2(110.0, 50.0), 9.0, RIGHT, "9"),
		_bead(Vector2(90.0, 50.0), 5.0, RIGHT, "1", false),
	]
	var plates: Array[Dictionary] = _plates(beads)
	assert_eq(plates.size(), 1)
	assert_eq(plates[0]["text"], "1")
	assert_near((plates[0]["rect"] as Rect2).get_center().x, 90.0, "over the bead it speaks for", 0.01)


func test_two_leads_have_two_plates_apart() -> void:
	# A head-on pair, and a crossing.
	var layer: ParticleSpawner = ParticleSpawner.new()
	layer.cell_size = 28.0
	var group: Array[Particle] = [
		layer.spawn({"id": 1, "type": 0, "density": 1, "state": 0, "dir": RIGHT, "pos": Vector2i(3, 3)}),
		layer.spawn({"id": 2, "type": 1, "density": 2, "state": 0, "dir": LEFT, "pos": Vector2i(3, 3)}),
	]
	layer.line_up(group)
	for particle: Particle in group:
		particle.position = layer.cell_center(Vector2i(3, 3)) + particle.stack_offset
	var plates: Array[Dictionary] = layer.numbers_now()
	assert_eq(plates.size(), 2, "two leads, two numbers")
	assert_false((plates[0]["rect"] as Rect2).intersects(plates[1]["rect"] as Rect2), "apart (%s, %s)" % [plates[0]["rect"], plates[1]["rect"]])
	layer.free()


func test_two_plates_side_by_side_do_not_read_as_one_number() -> void:
	# A 6 and, half a pixel past its plate, a 2 read "62": the second plate
	# goes to the other side of its line.
	var wide: float = (_plates([_bead(Vector2(100, 100), 4.0, RIGHT, "6")])[0]["rect"] as Rect2).size.x
	var plates: Array[Dictionary] = _plates([
		_bead(Vector2(100, 100), 4.0, RIGHT, "6"),
		_bead(Vector2(100.0 + wide + 0.5, 100), 4.0, LEFT, "2"),
	])
	assert_eq(plates.size(), 2, "two lines, two plates")
	assert_false((plates[0]["rect"] as Rect2).grow(BeadNumbers.GAP - 0.01).intersects(plates[1]["rect"] as Rect2), "a gap between them (%s, %s)" % [plates[0]["rect"], plates[1]["rect"]])


func test_two_plates_that_meet_on_their_way_never_heap() -> void:
	# Level 62 on the smallest phone: one bead comes down into the Tide's
	# cell while a string of three leaves it to the right. Where their plates
	# land they are apart; in between they would lie on each other.
	var met: int = 0
	for cell_px: float in CELLS:
		var before: Array[float] = []
		for step: int in 101:
			var way: float = float(step) * 0.01
			var beads: Array[Dictionary] = [_bead(Vector2(0.0, (way - 1.0) * cell_px), 3.0, Vector2i.DOWN, "4", true, 1.0, Vector2i(3, 3))]
			for index: int in 3:
				beads.append(_bead(Vector2((way + float(index - 1) * 0.3) * cell_px, 0.0), 3.0, Vector2i.RIGHT, "3", index == 2, 1.0, Vector2i(4, 3)))
			for bead: Dictionary in beads:
				bead["side"] = 0
			var plates: Array[Dictionary] = _plates(beads)
			assert_eq(plates.size(), 2)
			assert_eq(plates[0]["alpha"], 1.0, "the first one stays")
			var both: Rect2 = (plates[0]["rect"] as Rect2).intersection(plates[1]["rect"] as Rect2)
			var depth: float = minf(both.size.x, both.size.y)
			if depth >= BeadNumbers.YIELD_PX:
				met += 1
				assert_eq(plates[1]["alpha"], 0.0, "cell %d, %.2f of the way: %.1f px on the other" % [roundi(cell_px), way, depth])
			elif depth <= 0.0:
				assert_eq(plates[1]["alpha"], 1.0, "apart again: whole")
			for i: int in before.size():
				assert_true(absf(float(plates[i]["alpha"]) - before[i]) < 0.7, "it fades, it is not cut")
			before = [plates[0]["alpha"], plates[1]["alpha"]]
	assert_true(met > 0, "the case is real")


func test_the_plates_of_two_cells_are_settled_together() -> void:
	# A bead right under a string's cell: its plate would stand in the string's
	# row, where that one's plate is, so it takes the other side.
	for cell_px: float in [22.0, 28.0]:
		var layer: ParticleSpawner = _stack(cell_px, [1, 1, 1] as Array[int], RIGHT)
		var other: Particle = layer.spawn({"id": 9, "type": 0, "density": 4, "state": 0, "dir": DOWN, "pos": Vector2i(2, 2)})
		layer.line_up([other] as Array[Particle])
		other.position = layer.cell_center(Vector2i(2, 2))
		var plates: Array[Dictionary] = layer.numbers_now(true)
		assert_eq(plates.size(), 2)
		assert_false((plates[0]["rect"] as Rect2).intersects(plates[1]["rect"] as Rect2), "cell %d: apart where they land (%s, %s)" % [roundi(cell_px), plates[0]["rect"], plates[1]["rect"]])
		assert_eq(layer.numbers_now().size(), 2, "both are read")
		layer.free()


func test_a_plate_never_covers_a_number_of_the_board() -> void:
	# A string that lands in an Observer: its beads go in, its plate fades
	# before the Observer's own number.
	for cell_px: float in CELLS:
		var number: Rect2 = Rect2(-7.0, -8.0, 14.0, 16.0)
		for way: float in [0.0, 0.5, 0.8, 1.0]:
			var beads: Array[Dictionary] = [_bead(Vector2(0.0, (1.0 - way) * cell_px), 3.0, Vector2i.UP, "1")]
			var plate: Dictionary = BeadNumbers.plates(beads, PX, Rect2(), _width, Callable(), [number])[0]
			var both: Rect2 = (plate["rect"] as Rect2).intersection(number.grow(BeadNumbers.GAP))
			var depth: float = minf(both.size.x, both.size.y)
			assert_near(float(plate["alpha"]), clampf(1.0 - depth / BeadNumbers.YIELD_PX, 0.0, 1.0), "cell %d at %.1f" % [roundi(cell_px), way], 0.001)
			if way == 1.0:
				assert_eq(plate["alpha"], 0.0, "in the Observer: gone")
	# A yielded plate is not drawn, and is in nobody's way.
	var layer: ParticleSpawner = _stack(22.0, [1, 1, 1, 1] as Array[int], UP)
	assert_eq(layer.numbers_now().size(), 1)
	layer.number_keep_off = [Rect2(layer.cell_center(Vector2i(3, 3)) - Vector2(7.0, 8.0), Vector2(14.0, 16.0))]
	assert_eq(layer.numbers_now().size(), 0, "not drawn over the Observer's number")
	assert_eq(layer.numbers_now(true).size(), 1, "but known")
	layer.set_cell_size(44.0)
	assert_near((layer.number_keep_off[0] as Rect2).size.x, 28.0, "it grows with the board", 0.01)
	layer.free()


func test_a_bead_in_the_glass_has_no_number_on_a_plate() -> void:
	# Deep in an operator's glass only the operator's sign is read.
	var layer: ParticleSpawner = _stack(28.0, [1, 1] as Array[int], RIGHT)
	for particle: Particle in layer.all_particles():
		particle.set_look(1.0, -1, 1.0, Color.WHITE, 1.0, Vector2.ZERO)
	assert_true(layer.numbers_now().is_empty())
	for particle: Particle in layer.all_particles():
		particle.set_look(1.0, 5, 0.0, Color.WHITE, 1.0, Vector2(4.0, 0.0))
	var plates: Array[Dictionary] = layer.numbers_now()
	assert_eq(plates[0]["text"], "5", "the number that counts is the one drawn")
	assert_near((plates[0]["rect"] as Rect2).get_center().x, layer.cell_center(Vector2i(3, 3)).x + 4.0, "it goes with its beads", 0.01)
	layer.number_plates = false
	assert_true(layer.numbers_now().is_empty(), "a stage that wants none has none")
	layer.free()


func test_a_strings_digits_need_room_for_a_readable_one() -> void:
	# StackLine measures the digit as it is drawn: never under 12 px, whatever
	# the stack's scale.
	assert_near(StackLine.digit_width(1, 64.0, 1.0), 13.0 * StackLine.DIGIT_ASPECT, "density 1 at 64 px: a 13 px digit")
	assert_near(StackLine.digit_width(1, 24.0, 0.5), 12.0 * StackLine.DIGIT_ASPECT, "the 12 px floor")
	assert_near(StackLine.DIGIT_MIN_PX, float(UiStyle.MIN_TEXT_PX))
	assert_near(StackLine.DIGIT_PER_RADIUS, BeadNumbers.PER_RADIUS)


func test_the_plate() -> void:
	var face: Font = ThemePalette.mono_font(UiStyle.WEIGHT_BOLD)
	var small: Vector2 = Plate.size_of(face, "2", 12)
	assert_true(small.y >= 12.0 and small.y <= 15.0, "a slim plate (%s)" % small)
	assert_true(Plate.size_of(face, "x12", 12).x > small.x, "as wide as its text")
	assert_near(Plate.size_of(face, "2", 24).y / small.y, 2.0, "it grows with the text", 0.25)


func test_a_signed_number_is_written_left_to_right_in_every_language() -> void:
	for text: String in ["+20", "-50", "12", "9 1", "+1,300"]:
		assert_eq(Plate.direction_of(text), TextServer.DIRECTION_LTR, text)
	for text: String in ["x3", "\u05dc\u05db\u05dc \u05d4\u05d9\u05d5\u05ea\u05e8 9: 3", "9 at most: 3 lost", "\u0412\u0441\u0435\u0433\u043e 9"]:
		assert_eq(Plate.direction_of(text), TextServer.DIRECTION_AUTO, text)


func test_the_rules_are_pure() -> void:
	for path: String in ["res://src/particles/bead_numbers.gd", "res://src/ui/look/plate.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		assert_true(source.begins_with("extends RefCounted"), path)
		assert_false(source.contains("get_node") or source.contains("get_tree"), path + ": no scene tree")
