extends "res://tests/test_base.gd"
## SMALL CELLS (GridCell's header; owner, 2026-12-03): no text inside a board
## cell is drawn under UiStyle.MIN_TEXT_PX and no two texts of a cell
## overlap, at every cell size from a phone's 22 px to a desktop's 140 px.
## The pure rules: GridCell.emitter_labels() (the count behind the arrow, off
## the orb) and GridCell.observer_layout() (one line, or delivered over need,
## inside the ring at every size), with GridCell.tagged_kind(), which carries
## the tag in words where it is not drawn (an Emitter's never is). ThemePalette.fitted_font_size() itself keeps its 8 px floor for
## its other callers (particles, the tutorial stage, the cap label).
## FORECAST AND READY (first world, Parts D and E): a planned Observer's
## forecast count keeps the form and size of its count now
## (count_reserve()), and the ready triangle has its own room.

const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")

const EXTENTS: Array[float] = [14.0, 15.0, 16.0, 18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 31.0, 36.0, 40.0, 44.0, 48.0, 56.0, 60.0, 64.0, 96.0, 140.0]
const FACINGS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
## The cell sizes of a planned board (a phone's 24 px to a desktop's 104 px).
const FORECAST_EXTENTS: Array[float] = [24.0, 26.0, 28.0, 31.0, 32.0, 36.0, 40.0, 44.0, 48.0, 56.0, 60.0, 64.0, 96.0, 104.0]


func test_fitted_font_size_keeps_its_floor_for_other_callers() -> void:
	assert_eq(ThemePalette.fitted_font_size(28.0, 0.2, 0.26), 8, "the shared helper is unchanged")
	assert_eq(ThemePalette.fitted_font_size(96.0, 0.2, 0.26), 19, "and so is a roomy cell's size")


## An Emitter's layout is worked out once for what it shows: placing a lost
## cross beside it asks for it about a hundred times, which held a tap up by a
## tenth of a second on a slow phone.
func test_an_emitters_layout_is_kept() -> void:
	var cell: GridCell = GridCell.new()
	cell.size = Vector2(28.0, 28.0)
	cell.source_next_count = 3
	cell.set_source(1, 2, Vector2i.DOWN, 6)
	var last: Dictionary = cell.call("_emitter_layout", 28.0)
	assert_true(is_same(last, cell.call("_emitter_layout", 28.0)), "asked twice: worked out once")
	var changes: Dictionary[String, Callable] = {
		"the count": func() -> void: cell.source_next_count = 12,
		"no count": func() -> void: cell.source_next_count = -1,
		"the count again": func() -> void: cell.source_next_count = 3,
		"a stream that carries it": func() -> void: cell.stream_plate = true,
		"the facing": func() -> void: cell.source_dir = Vector2i.LEFT,
		"the density": func() -> void: cell.source_density = 1,
	}
	for what: String in changes:
		changes[what].call()
		var now: Dictionary = cell.call("_emitter_layout", 28.0)
		assert_eq(now, GridCell.emitter_labels(28.0, Vector2(cell.source_dir), cell.call("_emitter_count", 28.0), cell.source_density), "%s: up to date" % what)
		assert_false(is_same(last, now), "%s: worked out again" % what)
		last = now
	assert_eq(cell.call("_emitter_layout", 60.0), GridCell.emitter_labels(60.0, Vector2.LEFT, cell.call("_emitter_count", 60.0), 1), "another size")
	cell.free()


func test_emitter_texts_hold_the_floor_and_never_overlap() -> void:
	for extent: float in EXTENTS:
		var cell: Rect2 = Rect2(0.0, 0.0, extent, extent)
		for facing: Vector2 in FACINGS:
			for count: String in ["", "x0", "x3", "x12"]:
				for density: int in [1, 9]:
					var what: String = "%dpx facing %s %s density %d" % [extent, facing, count, density]
					var labels: Dictionary = GridCell.emitter_labels(extent, facing, count, density)
					assert_true((labels[&"size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the count holds the floor" % what)
					var rects: Array[Rect2] = []
					var count_rect: Rect2 = labels[&"count_rect"] as Rect2
					assert_eq(count_rect.has_area(), not count.is_empty(), "%s: a count is always drawn" % what)
					if count_rect.has_area():
						rects.append(count_rect)
					if density == 1 or extent >= 22.0 or not count_rect.has_area():
						assert_eq(labels[&"digit_shown"], density > 1, "%s: the density digit is drawn on every phone cell" % what)
					if extent < 22.0:
						# Only a small phone held sideways has such cells
						# (15 to 21 px; test_small_cells): not all of the
						# texts fit, and the digit goes before it lies on
						# the count.
						if labels[&"digit_shown"] as bool and count_rect.has_area():
							assert_false((labels[&"digit_rect"] as Rect2).intersects(count_rect), "%s: the digit is off the count" % what)
						continue
					if labels[&"digit_shown"] as bool:
						var digit: int = labels[&"digit_size"] as int
						if digit == 0:
							assert_true(roundi((labels[&"icon_radius"] as float) * 1.15) >= UiStyle.MIN_TEXT_PX, "%s: the icon's own digit holds the floor" % what)
						else:
							assert_eq(digit, UiStyle.MIN_TEXT_PX, "%s: the digit at the floor" % what)
						rects.append(labels[&"digit_rect"] as Rect2)
					else:
						assert_eq(labels[&"digit_size"], 0, "%s: density 1 has no digit" % what)
					for i: int in rects.size():
						assert_true(cell.grow(0.01).encloses(rects[i]), "%s: text %d stays on its cell (%s)" % [what, i, rects[i]])
						for k: int in i:
							assert_true(not rects[i].intersects(rects[k]), "%s: texts %d and %d overlap (%s, %s)" % [what, k, i, rects[k], rects[i]])


## An Emitter's particle knows of its number at every size, so nothing is
## drawn under it (0.43.3: on small cells the cell wrote the number itself and
## told the icon it had none; in high contrast its core and pattern stood
## under the digit). The number is as high as emitter_labels() planned it.
func test_an_emitters_particle_knows_of_its_number() -> void:
	for extent: float in EXTENTS:
		for facing: Vector2 in FACINGS:
			for count: String in ["", "x0", "x3"]:
				for density: int in [1, 4, 9]:
					var what: String = "%dpx facing %s %s density %d" % [extent, facing, count, density]
					var labels: Dictionary = GridCell.emitter_labels(extent, facing, count, density)
					var shown: bool = labels[&"digit_shown"] as bool
					assert_eq(GridCell.icon_label(labels, density), str(density) if shown else "", what)
					var planned: int = labels[&"digit_size"] as int
					if shown:
						assert_true((labels[&"icon_radius"] as float) >= 2.0, "%s: the icon is drawn" % what)
					if shown and planned > 0:
						assert_eq(BeadNumbers.text_px(labels[&"icon_radius"] as float), planned, "%s: the icon writes it at the planned size" % what)


## A small cell keeps its count at the floor; a roomy one draws the orb, the
## bead, the arrow and the count's size as it always did, with the count moved
## towards its corner only as far as the orb asks (phone audit #94).
func test_emitter_small_cell_keeps_its_count_and_a_roomy_cell_its_picture() -> void:
	for facing: Vector2 in FACINGS:
		for extent: float in [24.0, 28.0, 31.0]:
			var small: Dictionary = GridCell.emitter_labels(extent, facing, "x3", 1)
			assert_eq(small[&"size"], UiStyle.MIN_TEXT_PX, "%d px: its count is at the floor" % extent)
			assert_true(Rect2(0.0, 0.0, extent, extent).encloses(small[&"count_rect"] as Rect2), "the count stays on the cell")
		var extent_big: float = 96.0
		var roomy: Dictionary = GridCell.emitter_labels(extent_big, facing, "x3", 9)
		var center: Vector2 = Vector2(extent_big, extent_big) * 0.5
		assert_eq(roomy[&"size"], ThemePalette.fitted_font_size(extent_big, 0.2, 0.26), "a roomy cell keeps its size")
		assert_near(roomy[&"picture"] as float, extent_big, "the picture is the cell's own")
		assert_true((roomy[&"orb_at"] as Vector2).is_equal_approx(center), "the orb in the middle")
		assert_near(roomy[&"orb_radius"] as float, extent_big * 0.3, "at its size")
		assert_eq(roomy[&"digit_size"], 0, "the icon's own digit")
		assert_true((roomy[&"icon_at"] as Vector2).is_equal_approx(center - facing * extent_big * 0.14), "the icon's place")
		assert_near(roomy[&"icon_radius"] as float, extent_big * 0.17, "and size")
		assert_true((roomy[&"arrow"][&"tip"] as Vector2).is_equal_approx(center + facing * extent_big * 0.4), "the arrow's place")
		var at: Vector2 = (roomy[&"count_rect"] as Rect2).get_center() - center
		var corner: Vector2 = (-facing + Vector2(absf(facing.y), absf(facing.x))).sign()
		assert_true(at.x * corner.x > 0.0 and at.y * corner.y > 0.0, "the count is in its corner behind the arrow (%s)" % at)
		var moved: Vector2 = at - corner * extent_big * 0.27
		assert_true(moved.length() <= extent_big * 0.14, "the count moved no further than the orb asks (%s)" % moved)


## High contrast draws every cell's edge as a thick white line, and the texts
## in its corners are nearly white too: a solid dark patch takes the line away
## under each of them.
func test_high_contrast_takes_the_line_away_under_a_corner_text() -> void:
	for extent: float in EXTENTS:
		var cell: Rect2 = Rect2(0.0, 0.0, extent, extent)
		for text: Rect2 in [Rect2(0.5, 0.5, 13.0, 9.0), Rect2(extent - 14.0, extent - 9.5, 13.5, 9.0)]:
			var patch: Rect2 = GridCell.text_patch(text, extent)
			assert_true(cell.encloses(patch), "%d px: it stays on the cell (%s)" % [extent, patch])
			assert_true(patch.encloses(text), "%d px: under the whole text" % extent)
			var inside: Rect2 = text.grow(GridCell.PATCH_PX).intersection(cell)
			assert_true(patch.is_equal_approx(inside), "%d px: and a little round it" % extent)
	# On the cells: one for the count of an Emitter, one for the tag of an
	# Observer, none for the number in its middle; none in the normal look,
	# whose cell edge is faint.
	var cell: GridCell = GridCell.new()
	cell.show_index = true
	cell.source_next_count = 3
	for extent: float in [24.0, 39.0, 88.0]:
		cell.size = Vector2(extent, extent)
		cell.set_source(1, 2, Vector2i.RIGHT, 6)
		var patches: Array[Rect2] = cell.text_patches(true)
		assert_eq(patches.size(), 1, "%d px: the count" % extent)
		for label: Dictionary in cell.drawn_labels():
			if label[&"text"] != "6":
				assert_true(patches.any(func(patch: Rect2) -> bool: return patch.encloses(label[&"rect"] as Rect2)), "%d px: %s is read" % [extent, label[&"text"]])
		assert_true(cell.text_patches(false).is_empty(), "not in the normal look")
	cell.set_collector(1, [0] as Array[int], 3)
	assert_eq(cell.text_patches(true).size(), 1, "an Observer's tag")
	assert_true(cell.text_patches(false).is_empty(), "not in the normal look")
	cell.free()


## The count of an Emitter never lies on its orb, at any size (phone audit
## #94, #131, #155, #156, #209).
func test_an_emitter_s_count_keeps_off_the_orb() -> void:
	for extent: float in EXTENTS:
		if extent < 22.0:
			continue
		for facing: Vector2 in FACINGS:
			for count: String in ["x0", "x3", "x12"]:
				for density: int in [1, 9]:
					var labels: Dictionary = GridCell.emitter_labels(extent, facing, count, density)
					var at: Vector2 = labels[&"orb_at"] as Vector2
					var orb: float = (labels[&"orb_radius"] as float) + (labels[&"orb_line"] as float) * 0.5
					var box: Rect2 = labels[&"count_rect"] as Rect2
					var nearest: Vector2 = Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
					assert_true(nearest.distance_to(at) >= orb + 0.3, "%dpx facing %s %s density %d: the count keeps off the orb (%.2f of %.2f)" % [extent, facing, count, density, nearest.distance_to(at), orb])


## An Emitter's tag ("E2") is not drawn: no written line of the game says one,
## and two new players asked what it is (2026-12-22). Its spoken name keeps it.
func test_an_emitter_draws_no_tag() -> void:
	var cell: GridCell = GridCell.new()
	cell.show_index = true
	cell.source_next_count = 3
	for extent: float in [24.0, 39.0, 60.0, 104.0]:
		cell.size = Vector2(extent, extent)
		cell.set_source(1, 2, Vector2i.RIGHT, 6)
		var texts: Array[String] = []
		for label: Dictionary in cell.drawn_labels():
			texts.append(label[&"text"])
		assert_eq(texts, ["x3", "6"] as Array[String], "%d px: the count and the density" % extent)
	assert_true(cell.tagged_kind().begins_with("E2: "), "spoken: %s" % cell.tagged_kind())
	cell.free()


## An Observer's tag ("O2") is drawn only where another Observer of the level
## asks for the same number: else the number tells them apart, and the tag is
## one more thing to read. Its spoken name always has it (audit design, F13).
func test_an_observer_s_tag_is_drawn_where_the_numbers_do_not_tell() -> void:
	assert_true(GridCell.names_needed([3, 3] as Array[int]), "two ask for 3")
	assert_true(GridCell.names_needed([4, 2, 4] as Array[int]), "two of three ask for 4")
	for needs: Array[int] in [[] as Array[int], [3] as Array[int], [2, 3] as Array[int]]:
		assert_false(GridCell.names_needed(needs), "%s: the numbers tell them apart" % [needs])
	var cell: GridCell = GridCell.new()
	cell.show_index = true
	cell.size = Vector2(104.0, 104.0)
	cell.set_collector(1, [0] as Array[int], 3)
	for drawn: bool in [true, false]:
		cell.draw_index = drawn
		var texts: Array[String] = []
		for label: Dictionary in cell.drawn_labels():
			texts.append(label[&"text"])
		assert_eq(texts.has("O2"), drawn, "drawn: %s" % [texts])
		assert_eq(cell.tag_rect().has_area(), drawn, "its box, for what keeps off it")
		assert_eq(cell.text_patches(true).size(), 1 if drawn else 0, "its dark patch in high contrast")
		assert_true(cell.tagged_kind().begins_with("O2: "), "spoken: %s" % cell.tagged_kind())
	cell.free()


## An Observer's type mark says which stream belongs there: on a phone's cells
## it is a shape, not a dot (a new player could not tell level 24's two
## Observers apart).
func test_an_observer_s_type_mark_is_no_dot() -> void:
	for pair: Array in [[44.0, 10.0], [56.0, 12.5], [78.0, 16.0], [104.0, 21.0]]:
		for types: int in [1, 2]:
			for count: String in ["0/3", "0/15"]:
				var layout: Dictionary = GridCell.observer_layout(pair[0], types, 0, count)
				assert_eq((layout[&"icons"] as Array).size(), types, "%d px: a mark for each type" % pair[0])
				assert_true((layout[&"icon_radius"] as float) * 2.0 >= pair[1], "%d px, %d types, %s: %.1f px wide, at least %.1f" % [pair[0], types, count, (layout[&"icon_radius"] as float) * 2.0, pair[1]])


## The glyph boxes of what a layout draws inside its ring: the count's lines
## and the word.
func _text_boxes(layout: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = _line_boxes(layout)
	if layout[&"any_word"] as bool:
		var px: int = layout[&"any_size"] as int
		var half: Vector2 = Vector2(ThemePalette.font().get_string_size("ANY", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, float(px) * GridCell.GLYPH_HALF_EM * 2.0) * 0.5
		out.append(Rect2(Vector2(0.0, layout[&"any_y"] as float) - half, half * 2.0))
	return out


func test_observer_texts_hold_the_floor_and_never_overlap() -> void:
	for hc: bool in [false, true]:
		for extent: float in EXTENTS:
			if extent < 22.0:
				continue
			var half: float = extent * 0.5
			var cell: Rect2 = Rect2(-half, -half, extent, extent)
			for accepts: int in [0, 1, 2, 3]:
				for text: String in ["0/4", "0/36", "12/50", "41/41", "100/120"]:
					var layout: Dictionary = GridCell.observer_layout(extent, accepts, 0, text, "ANY" if accepts == 0 else "", hc)
					var form: StringName = layout[&"form"]
					var what: String = "%dpx hc=%s accepts=%d %s (%s)" % [extent, hc, accepts, text, form]
					assert_true((layout[&"count_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the count holds the floor" % what)
					assert_true((layout[&"any_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the word holds the floor" % what)
					assert_true((layout[&"tag_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the tag holds the floor" % what)
					if extent < 60.0:
						assert_false(layout[&"tag_shown"] as bool, "%s: no tag on a cell under 60 px" % what)
					var lines: Array[Dictionary] = layout[&"lines"] as Array[Dictionary]
					var joined: String = ""
					for line: Dictionary in lines:
						joined += line[&"text"] as String
					assert_eq(joined, text.replace("/", "") if lines.size() > 1 else text, "%s: the whole count is drawn" % what)
					assert_eq(lines.size(), 1 if form == GridCell.FORM_RING else 2, "%s: lines" % what)
					var ring: Dictionary = layout[&"ring"] as Dictionary
					var plate: Rect2 = layout[&"plate"] as Rect2
					assert_eq(plate.has_area(), form == GridCell.FORM_PLATE, "%s: a plate only in its form" % what)
					if text != "100/120":
						assert_ne(form, GridCell.FORM_PLATE, "%s: two digits never need the plate" % what)
					var boxes: Array[Rect2] = _text_boxes(layout)
					for i: int in boxes.size():
						if form == GridCell.FORM_PLATE:
							if extent >= 24.0:
								assert_true(plate.grow(0.01).encloses(boxes[i]), "%s: a row stays on the plate (%s in %s)" % [what, boxes[i], plate])
								assert_true(cell.grow(0.01).encloses(boxes[i]), "%s: and on its cell" % what)
						else:
							assert_true(ObserverRing.clears(ring, boxes[i]), "%s: a text is inside the ring (%s)" % [what, boxes[i]])
						for k: int in i:
							assert_false(boxes[i].intersects(boxes[k]), "%s: two texts overlap" % what)
					var icons: Array[Vector2] = layout[&"icons"] as Array[Vector2]
					var radius: float = layout[&"icon_radius"] as float
					var told: bool = layout[&"any_word"] as bool
					assert_eq(layout[&"type_ring"], not told and radius < GridCell.TYPE_ICON_PLAIN, "%s: the ring tells the types too where the icons are small or have no room (radius %.2f)" % [what, radius])
					if not icons.is_empty():
						assert_false(told, "%s: the word or the icons, not both" % what)
						assert_eq(icons.size(), accepts if accepts > 0 else GameTypes.PARTICLE_TYPE_COUNT, "%s: every type has its icon" % what)
						assert_true(radius >= GridCell.TYPE_ICON_LEAST, "%s: an icon that is seen (radius %.2f)" % [what, radius])
					for i: int in icons.size():
						assert_true(ObserverRing.clears_disc(ring, icons[i], radius), "%s: an icon is inside the ring (%s)" % [what, icons[i]])
						var icon: Rect2 = Rect2(icons[i] - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
						for box: Rect2 in boxes:
							assert_false(icon.intersects(box), "%s: an icon clears the texts" % what)
						for k: int in i:
							assert_true(icons[i].distance_to(icons[k]) >= radius * 2.0, "%s: two icons apart" % what)


func test_observer_forms_by_cell_size() -> void:
	assert_eq(GridCell.observer_layout(96.0, 1, 0, "0/36")[&"form"], GridCell.FORM_RING, "a roomy cell holds the count on one line")
	assert_eq(GridCell.observer_layout(57.0, 1, 0, "0/36", "", false, "00/36")[&"form"], GridCell.FORM_RING, "a phone's 6 x 6 board too")
	assert_eq(GridCell.observer_layout(28.0, 1, 0, "0/36")[&"form"], GridCell.FORM_STACKED, "28 px: 0/36 is delivered over need")
	assert_eq(GridCell.observer_layout(28.0, 1, 0, "0/4", "", false, "00/4")[&"form"], GridCell.FORM_STACKED, "28 px: so is a short count that can grow to two digits")
	assert_eq(GridCell.observer_layout(38.0, 1, 0, "0/4", "", false, "00/4")[&"form"], GridCell.FORM_RING, "38 px: that one is on one line again")
	assert_eq(GridCell.observer_layout(22.0, 1, 0, "108/63")[&"form"], GridCell.FORM_PLATE, "three digits on the least cell")
	var any: Dictionary = GridCell.observer_layout(28.0, 0, 0, "0/36", "ANY")
	assert_false(any[&"any_word"] as bool, "28 px: no room for the word")
	assert_true(any[&"type_ring"] as bool, "28 px: the ring takes the four types' colours")
	var some: Dictionary = GridCell.observer_layout(43.0, 0, 0, "0/36", "ANY", false, "00/36")
	assert_eq((some[&"icons"] as Array[Vector2]).size(), GameTypes.PARTICLE_TYPE_COUNT, "43 px: any type is all four shapes, beside the digits")
	for extent: float in [48.0, 50.0, 57.0]:
		var waiting: Dictionary = GridCell.observer_layout(extent, 1, 3, "15/18")
		var outer: float = (waiting[&"mark_radius"] as float) + GridCell.MARK_RIM_PX
		for at: Vector2 in waiting[&"marks"] as Array[Vector2]:
			for box: Rect2 in _text_boxes(waiting):
				assert_true(not box.intersects(Rect2(at - Vector2(outer, outer), Vector2(outer, outer) * 2.0)), "%d px: a waiting mark clears the count" % extent)


func test_tagged_kind_carries_the_tag_in_words() -> void:
	var cell: GridCell = GridCell.new()
	cell.set_source(1, GameTypes.ParticleType.BLUE, Vector2i.DOWN, 1)
	cell.source_next_count = 3
	assert_eq(cell.tagged_kind(), cell.describe_kind(), "one Emitter: no tag")
	cell.show_index = true
	assert_eq(cell.tagged_kind(), "E2: " + cell.describe_kind(), "several: the tag in front")
	cell.size = Vector2(28.0, 28.0)
	var texts: Array[Dictionary] = cell.drawn_labels()
	assert_eq(texts.size(), 1, "28 px: the count only")
	assert_eq(texts[0][&"text"], "x3", "the count")
	assert_eq(texts[0][&"size"], UiStyle.MIN_TEXT_PX, "at the floor")
	cell.free()



## The glyph boxes of a layout's count lines, relative to the centre.
func _line_boxes(layout: Dictionary) -> Array[Rect2]:
	var size: int = layout[&"count_size"] as int
	var glyph: float = float(size) * GridCell.GLYPH_HALF_EM
	var out: Array[Rect2] = []
	for line: Dictionary in layout[&"lines"] as Array[Dictionary]:
		var width: float = ThemePalette.font().get_string_size(line[&"text"] as String, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		out.append(Rect2((line[&"at"] as Vector2) - Vector2(width * 0.5, glyph), Vector2(width, glyph * 2.0)))
	return out


## FORECAST (GridCell's header; first world, Part D): a planned Observer's
## count shows its forecast, every count from "0/1" to "12/9", in the form
## and at the size the cell had with no forecast. The layout reserves the
## widest count the forecast can take (count_reserve()), so the count never
## moves between forms in the middle of an edit, not even from "9/9" to
## "10/9", and the forecast's text fits that form: inside the rings, or on
## the plate.
func test_observer_forecast_keeps_the_form() -> void:
	for hc: bool in [false, true]:
		for extent: float in FORECAST_EXTENTS:
			for accepts: int in [0, 1, 2]:
				var any: String = "ANY" if accepts == 0 else ""
				for need: int in range(1, 10):
					var now_text: String = "0/%d" % need
					var first: Dictionary = {}
					for after: int in range(0, 13):
						var forecast_text: String = "%d/%d" % [after, need]
						var reserve: String = GridCell.count_reserve(0, need, after, need)
						var still: Dictionary = GridCell.observer_layout(extent, accepts, 0, now_text, any, hc, reserve)
						var ahead: Dictionary = GridCell.observer_layout(extent, accepts, 0, forecast_text, any, hc, reserve)
						var what: String = "%dpx hc=%s accepts=%d %s -> %s (%s)" % [extent, hc, accepts, now_text, forecast_text, still[&"form"]]
						assert_eq(ahead[&"form"], still[&"form"], "%s: the form does not change between now and forecast" % what)
						assert_eq(ahead[&"count_size"], still[&"count_size"], "%s: nor the count's size" % what)
						assert_eq(ahead[&"icons"], still[&"icons"], "%s: nor the types" % what)
						if first.is_empty():
							first = still
						assert_eq(still[&"form"], first[&"form"], "%s: nor from one forecast to the next" % what)
						assert_eq(still[&"count_size"], first[&"count_size"], "%s: at one size" % what)
						var size: int = ahead[&"count_size"] as int
						assert_true(size >= UiStyle.MIN_TEXT_PX, "%s: the count holds the floor" % what)
						for box: Rect2 in _line_boxes(ahead):
							assert_true(ObserverRing.clears(ahead[&"ring"] as Dictionary, box), "%s: the forecast stays inside the ring (%s)" % [what, box])


## count_reserve(): the widest of the count now, the forecast, and two digits
## over the need (the most a planned wave delivers), so a forecast up to 99
## never widens it.
func test_count_reserve_is_the_widest() -> void:
	var face: Font = ThemePalette.font()
	for need: int in [1, 4, 9, 18, 99]:
		var reserve: String = GridCell.count_reserve(0, need, need + 1, need)
		var width: float = face.get_string_size(reserve, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x
		for after: int in 100:
			var text: String = "%d/%d" % [after, need]
			assert_true(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x <= width + 0.01, "need %d: %s fits the reserve %s" % [need, text, reserve])
	assert_eq(GridCell.count_reserve(0, 9, 123, 9), "123/9", "a forecast wider than the reserve is its own")


## READY (first world, Part E): the play triangle takes the type icons'
## place: above the count on one line (FORM_RING), left of the digits in two
## rows (FORM_STACKED). It never touches the count or the ring and is drawn
## at PLAY_MIN_SIDE or more, else not at all: the number never gives way to
## it (phone audit F1), and the green ring and the ready line say it too.
func test_observer_play_triangle_has_its_own_room() -> void:
	for hc: bool in [false, true]:
		for extent: float in FORECAST_EXTENTS:
			for accepts: int in [0, 1, 2, 3]:
				var any: String = "ANY" if accepts == 0 else ""
				for pair: Array in [["0/4", "00/4"], ["4/4", "00/4"], ["0/9", "00/9"], ["0/36", "00/36"], ["12/50", "00/50"], ["100/120", "100/120"]]:
					var layout: Dictionary = GridCell.observer_layout(extent, accepts, 0, pair[0], any, hc, pair[1])
					var what: String = "%dpx hc=%s accepts=%d %s (%s)" % [extent, hc, accepts, pair[0], layout[&"form"]]
					var play: Rect2 = layout[&"play"] as Rect2
					var ink: Rect2 = layout[&"play_ink"] as Rect2
					if extent >= 40.0 and (pair[0] as String).length() <= 4:
						assert_true(play.has_area(), "%s: room for the triangle" % what)
					if not play.has_area():
						assert_false(ink.has_area(), "%s: no ink without a box" % what)
						continue
					assert_near(play.size.x, play.size.y, "%s: the triangle's box is square" % what, 0.001)
					assert_true(play.size.x >= GridCell.PLAY_MIN_SIDE - 0.001, "%s: not under PLAY_MIN_SIDE (%.1f)" % [what, play.size.x])
					var stroke: float = HudIcons.stroke_width(play.size.x)
					assert_true(ink.grow(0.01).encloses(HudIcons.ink_box(&"play", play).grow(stroke * 0.5)), "%s: the ink box holds the strokes" % what)
					for box: Rect2 in _line_boxes(layout):
						assert_false(ink.intersects(box), "%s: the triangle clears the count (%s, %s)" % [what, ink, box])
					assert_true(ObserverRing.clears(layout[&"ring"] as Dictionary, ink), "%s: inside the ring (%s)" % [what, ink])
