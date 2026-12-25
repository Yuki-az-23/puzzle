extends "res://tests/test_base.gd"
## Where the marks of the last try's notes stand on a cell (NoteMarks,
## src/ui/note_marks.gd; phone audit 2026-12-22, G7 with #198 and #199): the
## dashed frame at every cell size, and the small pictures on its corners,
## never on an Observer's ring, on a text or outside the room they are given.

const NoteMarks := preload("res://src/ui/note_marks.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const WIDE: Rect2 = Rect2(-500.0, -500.0, 2000.0, 2000.0)


func _cell(extent: float) -> Rect2:
	return Rect2(300.0, 200.0, extent, extent)


func _box(badge: Dictionary) -> Rect2:
	var radius: float = badge[&"radius"] as float
	return Rect2((badge[&"at"] as Vector2) - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


func test_a_small_cell_has_only_the_frame() -> void:
	for extent: float in [20.0, 27.0, 33.0, 33.9]:
		assert_eq(NoteMarks.badges(_cell(extent), 1, false, WIDE).size(), 0, "no picture in a cell of %.1f px" % extent)
		assert_eq(NoteMarks.badges(_cell(extent), 1, true, WIDE).size(), 0, "nor on an Observer of %.1f px" % extent)
	assert_eq(NoteMarks.badges(_cell(34.0), 1, false, WIDE).size(), 1, "from 34 px up there is one")


func test_the_frame_lies_inside_its_cell_and_leaves_room_for_the_content() -> void:
	var last: float = 0.0
	for extent: int in range(20, 131):
		var cell: Rect2 = _cell(float(extent))
		var frame: Rect2 = NoteMarks.frame(cell)
		assert_true(cell.encloses(frame), "%d px: inside its cell" % extent)
		assert_true(frame.size.x >= float(extent) * 0.84, "%d px: not smaller than it must be (%.1f)" % [extent, frame.size.x])
		assert_true(NoteMarks.inset(float(extent)) >= last - 0.001, "%d px: the inset never jumps back" % extent)
		last = NoteMarks.inset(float(extent))


func test_the_frame_is_open_where_a_text_stands_on_it() -> void:
	var frame: Rect2 = NoteMarks.frame(_cell(80.0))
	var whole: PackedVector2Array = NoteMarks.sides(frame)
	assert_eq(whole.size(), 8, "four sides, two ends each")
	assert_eq(whole[0], frame.position)
	assert_eq(whole[1], Vector2(frame.end.x, frame.position.y))
	assert_eq(whole[7], frame.position, "and round to its start")

	# A tag on the top left corner ("O2"): both sides begin after it.
	var tag: Rect2 = Rect2(frame.position - Vector2(1.0, 0.0), Vector2(18.0, 15.0))
	var open: PackedVector2Array = NoteMarks.sides(frame, [tag])
	assert_eq(open.size(), 8, "still four sides")
	assert_true(open[0].x >= tag.end.x and is_equal_approx(open[0].y, frame.position.y), "the top one starts right of it (%s)" % open[0])
	assert_true(open[7].y >= tag.end.y and is_equal_approx(open[7].x, frame.position.x), "the left one ends under it (%s)" % open[7])
	_check_clear(open, tag)

	# A count in the middle of the left side: that side is in two parts.
	var count: Rect2 = Rect2(frame.position.x - 6.0, frame.get_center().y - 8.0, 20.0, 16.0)
	var parted: PackedVector2Array = NoteMarks.sides(frame, [count])
	assert_eq(parted.size(), 10)
	_check_clear(parted, count)

	# A text that takes a whole side leaves the other three, and one that is
	# only near the frame changes nothing.
	assert_eq(NoteMarks.sides(frame, [Rect2(frame.position - Vector2(10.0, 4.0), Vector2(200.0, 8.0))]).size(), 6)
	assert_eq(NoteMarks.sides(frame, [Rect2(frame.get_center(), Vector2(10.0, 10.0))]), whole)


func _check_clear(sides: PackedVector2Array, text: Rect2) -> void:
	for i: int in range(0, sides.size(), 2):
		var line: Rect2 = Rect2(sides[i], Vector2.ZERO).expand(sides[i + 1])
		assert_false(line.grow(1.0).intersects(text), "side %d keeps off %s" % [int(i / 2.0), text])


func test_a_picture_never_lies_on_an_observers_ring() -> void:
	var shown_from: int = 0
	for extent: int in range(34, 131):
		var cell: Rect2 = _cell(float(extent))
		var badges: Array[Dictionary] = NoteMarks.badges(cell, 3, true, WIDE)
		if shown_from == 0 and not badges.is_empty():
			shown_from = extent
		for badge: Dictionary in badges:
			var gap: float = (badge[&"at"] as Vector2).distance_to(cell.get_center()) - (badge[&"radius"] as float)
			assert_true(gap >= NoteMarks.ring_reach(float(extent)), "%d px: %.1f px from the centre, the ring reaches %.1f" % [extent, gap, NoteMarks.ring_reach(float(extent))])
			assert_true((badge[&"radius"] as float) >= NoteMarks.BADGE_LEAST, "%d px: large enough to be a picture" % extent)
	assert_true(shown_from > 0 and shown_from <= 70, "an Observer of a phone's large cells has its picture (from %d px)" % shown_from)


func test_the_ring_it_keeps_off_is_the_observers_own() -> void:
	# The ring's outer edge is the glass square's edge (GridCell, OBSERVER).
	for extent: float in [65.0, 90.0, 120.0]:
		assert_true(NoteMarks.ring_reach(extent) >= extent * (0.5 - GridCell.GLASS_INSET) - 0.001, "%.0f px" % extent)
	assert_true(NoteMarks.ring_reach(45.0) >= 22.0, "a small cell's ring may lie on the cell's edge")


func test_a_picture_goes_to_the_next_corner_when_a_text_stands_in_the_first() -> void:
	var cell: Rect2 = _cell(80.0)
	var free: Array[Dictionary] = NoteMarks.badges(cell, 1, false, WIDE)
	assert_eq(free.size(), 1)
	var at: Vector2 = free[0][&"at"]
	assert_true(at.x > cell.get_center().x and at.y < cell.get_center().y, "the first corner is the top right one (%s)" % at)
	# A count drawn there ("x3" of the cell or of its neighbour).
	var text: Rect2 = Rect2(at - Vector2(9.0, 5.0), Vector2(18.0, 10.0))
	var moved: Array[Dictionary] = NoteMarks.badges(cell, 1, false, WIDE, [text])
	assert_eq(moved.size(), 1)
	assert_false(_box(moved[0]).intersects(text), "off the text")
	var texts: Array[Rect2] = [Rect2(cell.position - Vector2(20.0, 20.0), cell.size + Vector2(40.0, 40.0))]
	assert_eq(NoteMarks.badges(cell, 1, false, WIDE, texts).size(), 0, "no free corner: the frame alone")


func test_a_picture_keeps_off_the_round_things_beside_its_cell() -> void:
	# On a small cell the ring of the Observer next door reaches the edge the
	# two cells share (level 57 on a phone: an Observer left of the cell).
	var cell: Rect2 = _cell(36.0)
	var middle: Vector2 = cell.get_center() + Vector2(36.0, 0.0)
	var ring: Dictionary = {&"at": middle, &"radius": NoteMarks.ring_reach(36.0)}
	var badges: Array[Dictionary] = NoteMarks.badges(cell, 1, false, WIDE, [], [ring])
	assert_eq(badges.size(), 1, "the other side of the cell is free")
	assert_true((badges[0][&"at"] as Vector2).x < cell.get_center().x, "the corner away from the ring")
	assert_true((badges[0][&"at"] as Vector2).distance_to(middle) - (badges[0][&"radius"] as float) >= NoteMarks.ring_reach(36.0))
	# A picture of the cell above, on the corner the two cells share.
	var there: Dictionary = NoteMarks.badges(_cell(80.0), 1, false, WIDE)[0]
	var beside: Array[Dictionary] = NoteMarks.badges(_cell(80.0), 1, false, WIDE, [], [there])
	assert_eq(beside.size(), 1)
	assert_false(_box(beside[0]).intersects(_box(there)), "not on it")


func test_a_picture_stays_whole_in_its_room() -> void:
	# The top right cell of a board that fills its room to the edge.
	for extent: float in [48.0, 60.0, 72.0, 90.0, 104.0]:
		var cell: Rect2 = _cell(extent)
		var room: Rect2 = Rect2(cell.end.x - 5.0 * extent, cell.position.y, 5.0 * extent, 5.0 * extent)
		for on_ring: bool in [false, true]:
			for badge: Dictionary in NoteMarks.badges(cell, 3, on_ring, room):
				assert_true(room.grow(0.01).encloses(_box(badge)), "%.0f px, on a ring %s: %s in %s" % [extent, on_ring, _box(badge), room])
				if on_ring:
					assert_true((badge[&"at"] as Vector2).distance_to(cell.get_center()) - (badge[&"radius"] as float) >= NoteMarks.ring_reach(extent), "%.0f px: still off the ring" % extent)
		assert_eq(NoteMarks.badges(cell, 1, false, room).size(), 1, "%.0f px: an empty cell keeps its picture at the edge" % extent)


func test_several_notes_of_a_cell_have_a_corner_each() -> void:
	var cell: Rect2 = _cell(88.0)
	var badges: Array[Dictionary] = NoteMarks.badges(cell, 5, false, WIDE)
	assert_eq(badges.size(), NoteMarks.BADGES_MAX, "at most %d pictures" % NoteMarks.BADGES_MAX)
	for i: int in badges.size():
		for j: int in range(i + 1, badges.size()):
			assert_false(_box(badges[i]).intersects(_box(badges[j])), "%d and %d apart" % [i, j])
	assert_eq(NoteMarks.badges(cell, 0, false, WIDE).size(), 0)


func test_the_frames_the_texts_call_red_are_red() -> void:
	# "Red frames: notes from your last try." (COLOUR_SENTENCES in
	# test_display_names.gd): true with every contrast and vision setting.
	var modes: Array = [&"off"] + UiStyle.COLOR_BLIND_OVERRIDES.keys()
	for high_contrast: bool in [false, true]:
		for mode: StringName in modes:
			var frame: Color = UiStyle.color_for(&"status.danger", high_contrast, mode)
			var hue: float = frame.h * 360.0
			assert_true(hue <= 12.0 or hue >= 348.0, "%s, high contrast %s: hue %.0f" % [mode, high_contrast, hue])
			assert_true(frame.s >= 0.5, "%s, high contrast %s: saturation %.2f" % [mode, high_contrast, frame.s])
