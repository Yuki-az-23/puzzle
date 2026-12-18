extends "res://tests/test_base.gd"
## SMALL CELLS (GridCell's header; owner, 2026-12-03): no text inside a board
## cell is drawn under UiStyle.MIN_TEXT_PX and no two texts of a cell
## overlap, at every cell size from a phone's 24 px to a desktop's 140 px.
## The pure rules: GridCell.emitter_labels() (the count's plate, the tag
## that gives way, the icon and density digit that move away from the plate)
## and GridCell.observer_layout() (ring, plate and stacked forms), with
## GridCell.tagged_kind(), which carries the tag in words where it is not
## drawn. ThemePalette.fitted_font_size() itself keeps its 8 px floor for
## its other callers (particles, the tutorial stage, the cap label).
## FORECAST AND READY (first world, Parts D and E): a planned Observer's
## forecast count keeps the form and size of its count now
## (count_reserve()), and the ready triangle has its own room.

const GridCell := preload("res://src/grid/grid_cell.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")

const EXTENTS: Array[float] = [18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 31.0, 36.0, 40.0, 44.0, 48.0, 56.0, 60.0, 64.0, 96.0, 140.0]
const FACINGS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
## The cell sizes of a planned board (a phone's 24 px to a desktop's 104 px).
const FORECAST_EXTENTS: Array[float] = [24.0, 26.0, 28.0, 31.0, 32.0, 36.0, 40.0, 44.0, 48.0, 56.0, 60.0, 64.0, 96.0, 104.0]


func test_fitted_font_size_keeps_its_floor_for_other_callers() -> void:
	assert_eq(ThemePalette.fitted_font_size(28.0, 0.2, 0.26), 8, "the shared helper is unchanged")
	assert_eq(ThemePalette.fitted_font_size(96.0, 0.2, 0.26), 19, "and so is a roomy cell's size")


func test_emitter_texts_hold_the_floor_and_never_overlap() -> void:
	for extent: float in EXTENTS:
		var cell: Rect2 = Rect2(0.0, 0.0, extent, extent)
		for facing: Vector2 in FACINGS:
			for count: String in ["", "x0", "x3", "x12"]:
				for tag: String in ["", "E1", "E4"]:
					for density: int in [1, 9]:
						var what: String = "%dpx facing %s %s %s density %d" % [extent, facing, count, tag, density]
						var labels: Dictionary = GridCell.emitter_labels(extent, facing, count, tag, density)
						assert_true((labels[&"size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the count and tag hold the floor" % what)
						var rects: Array[Rect2] = []
						var plate: Rect2 = labels[&"count_plate"] as Rect2
						assert_eq(plate.has_area(), not count.is_empty(), "%s: a count is always drawn" % what)
						if plate.has_area():
							rects.append(plate)
						if labels[&"tag_shown"] as bool:
							assert_true(not tag.is_empty(), "%s: no tag without a tag text" % what)
							rects.append(labels[&"tag_rect"] as Rect2)
						var digit: int = labels[&"digit_size"] as int
						if extent < 24.0 and count.length() >= 3:
							# A count wider than the cell itself (a sideways phone's
							# 20 px cell and ten particles): nothing to hold it.
							continue
						if extent >= 24.0 and count.length() < 3:
							assert_eq(labels[&"digit_shown"], density > 1, "%s: the density digit is drawn from the least phone cell (24 px) on" % what)
						if labels[&"digit_shown"] as bool:
							if digit == 0:
								assert_true(roundi(extent * 0.17 * 1.15) >= UiStyle.MIN_TEXT_PX, "%s: the icon's own digit holds the floor" % what)
							else:
								assert_eq(digit, UiStyle.MIN_TEXT_PX, "%s: the digit at the floor" % what)
								rects.append(labels[&"digit_rect"] as Rect2)
						else:
							assert_eq(digit, 0, "%s: density 1 has no digit" % what)
						for i: int in rects.size():
							assert_true(cell.grow(0.01).encloses(rects[i]), "%s: text %d stays on its cell (%s)" % [what, i, rects[i]])
							for k: int in i:
								assert_true(not rects[i].intersects(rects[k]), "%s: texts %d and %d overlap (%s, %s)" % [what, k, i, rects[k], rects[i]])


func test_emitter_small_cell_drops_the_tag_and_roomy_cell_is_unchanged() -> void:
	for facing: Vector2 in FACINGS:
		for extent: float in [24.0, 28.0, 31.0]:
			var small: Dictionary = GridCell.emitter_labels(extent, facing, "x3", "E2", 1)
			assert_true(small[&"small"] as bool, "%d px is a small cell" % extent)
			assert_eq(small[&"size"], UiStyle.MIN_TEXT_PX, "its count is at the floor")
			assert_false(small[&"tag_shown"] as bool, "%d px facing %s: no room for the tag beside the count" % [extent, facing])
			var room: Rect2 = Rect2(0.0, 0.0, extent, extent).grow(-1.0)
			assert_true(room.grow(0.01).encloses(small[&"count_plate"] as Rect2), "the plate stays on the cell")
		# The same answer for every facing at one size.
		var here: bool = GridCell.emitter_labels(44.0, facing, "x3", "E2", 1)[&"tag_shown"]
		assert_eq(here, GridCell.emitter_labels(44.0, Vector2.RIGHT, "x3", "E2", 1)[&"tag_shown"] as bool, "the tag does not depend on the facing")
		var extent_big: float = 96.0
		var roomy: Dictionary = GridCell.emitter_labels(extent_big, facing, "x3", "E2", 9)
		var center: Vector2 = Vector2(extent_big, extent_big) * 0.5
		var side: Vector2 = Vector2(absf(facing.y), absf(facing.x))
		var size: int = ThemePalette.fitted_font_size(extent_big, 0.2, 0.26)
		var inside: Rect2 = Rect2(center - Vector2(extent_big, extent_big) * 0.42, Vector2(extent_big, extent_big) * 0.84).grow(-maxf(2.0, extent_big * 0.04))
		assert_false(roomy[&"small"] as bool, "96 px is roomy")
		assert_eq(roomy[&"size"], size, "a roomy cell keeps its size")
		assert_true(roomy[&"tag_shown"] as bool, "and its tag")
		assert_eq(roomy[&"digit_size"], 0, "and the icon's own digit")
		assert_true((roomy[&"icon_at"] as Vector2).is_equal_approx(center - facing * extent_big * 0.14), "and the icon's place")
		var count_at: Vector2 = GridCell.corner_center(center - facing * extent_big * 0.27 + side * extent_big * 0.27, "x3", size, inside)
		assert_true((roomy[&"count_plate"] as Rect2).get_center().is_equal_approx(count_at), "and the count's place")
		var tag_at: Vector2 = GridCell.corner_center(center - facing * extent_big * 0.27 - side * extent_big * 0.27, "E2", size, inside)
		# Its corner place, or a little nearer its corner where that place
		# would touch the bead (test_emitter_tag_keeps_off_the_bead).
		var shift: Vector2 = (roomy[&"tag_at"] as Vector2) - tag_at
		var outward: Vector2 = (tag_at - center).sign()
		assert_true(shift.x * outward.x >= -0.01 and shift.y * outward.y >= -0.01 and shift.length() <= extent_big * 0.12,
			"and the tag's place, or nearer its corner (moved %s)" % shift)


## A shown "E1" tag never lies on the emitted particle's bead (a disc of
## 0.17 of the cell round icon_at, with BEAD_CLEAR_SHARE and _PX), and stays on the glass square; a phone's
## 60 px cell still shows it (2026-12-12: it lay half under the bead).
func test_emitter_tag_keeps_off_the_bead() -> void:
	for extent: float in EXTENTS:
		var glass: Rect2 = Rect2(0.0, 0.0, extent, extent).grow(-extent * GridCell.GLASS_INSET)
		for facing: Vector2 in FACINGS:
			for count: String in ["x0", "x3", "x12"]:
				for density: int in [1, 9]:
					var labels: Dictionary = GridCell.emitter_labels(extent, facing, count, "E1", density)
					if not (labels[&"tag_shown"] as bool) or (labels[&"small"] as bool):
						continue
					var box: Rect2 = labels[&"tag_rect"] as Rect2
					var at: Vector2 = labels[&"icon_at"] as Vector2
					var nearest: Vector2 = Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
					var what: String = "%dpx facing %s %s density %d" % [extent, facing, count, density]
					assert_true(nearest.distance_to(at) >= extent * 0.17 * GridCell.BEAD_CLEAR_SHARE + GridCell.BEAD_CLEAR_PX - 0.01, "%s: the tag keeps off the bead (%s, bead at %s)" % [what, box, at])
					assert_true(glass.grow(0.01).encloses(box), "%s: the tag stays on the glass (%s)" % [what, box])
	for facing: Vector2 in FACINGS:
		assert_true(GridCell.emitter_labels(60.0, facing, "x3", "E1", 1)[&"tag_shown"] as bool, "a 60 px cell facing %s shows its tag" % facing)


func test_observer_texts_hold_the_floor_and_never_overlap() -> void:
	for hc: bool in [false, true]:
		for extent: float in EXTENTS:
			if extent < 24.0:
				# Under the least cell of any phone layout (BoardLayout.CELL_MIN).
				continue
			var half: float = extent * 0.5
			var cell: Rect2 = Rect2(-half, -half, extent, extent)
			for accepts: int in [0, 1, 2, 3]:
				for text: String in ["0/4", "0/36", "12/50", "41/41", "100/120"]:
					var layout: Dictionary = GridCell.observer_layout(extent, accepts, 0, text, "ANY" if accepts == 0 else "", hc)
					var what: String = "%dpx hc=%s accepts=%d %s (%s)" % [extent, hc, accepts, text, layout[&"form"]]
					var size: int = layout[&"count_size"] as int
					assert_true(size >= UiStyle.MIN_TEXT_PX, "%s: the count holds the floor" % what)
					assert_true((layout[&"any_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the word holds the floor" % what)
					assert_true((layout[&"tag_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the tag holds the floor" % what)
					if extent < 60.0:
						assert_false(layout[&"tag_shown"] as bool, "%s: no tag on a cell under 60 px" % what)
					var plate: Rect2 = layout[&"plate"] as Rect2
					var lines: Array[Dictionary] = layout[&"lines"] as Array[Dictionary]
					var icons: Array[Vector2] = layout[&"icons"] as Array[Vector2]
					var radius: float = layout[&"icon_radius"] as float
					var joined: String = ""
					for line: Dictionary in lines:
						joined += line[&"text"] as String
					assert_eq(joined, text.replace("/", "") if lines.size() > 1 else text, "%s: the whole count is drawn" % what)
					if layout[&"form"] == GridCell.FORM_RING:
						assert_true((layout[&"reach"] as float) <= (layout[&"clear"] as float) + 0.01, "%s: inside the rings" % what)
						assert_false(plate.has_area(), "%s: no plate inside the rings" % what)
						assert_eq(icons.size(), accepts, "%s: one icon per type" % what)
						assert_eq(layout[&"any_word"], accepts == 0, "%s: the word for any type" % what)
						continue
					assert_eq(size, UiStyle.MIN_TEXT_PX, "%s: a plate's count is at the floor" % what)
					assert_true(cell.grow(0.01).encloses(plate), "%s: the plate stays on its cell (%s)" % [what, plate])
					assert_eq(lines.size(), 2 if layout[&"form"] == GridCell.FORM_STACKED else 1, "%s: lines" % what)
					var glyph: float = float(size) * GridCell.GLYPH_HALF_EM
					var boxes: Array[Rect2] = []
					for line: Dictionary in lines:
						var width: float = ThemePalette.font().get_string_size(line[&"text"] as String, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
						var box: Rect2 = Rect2((line[&"at"] as Vector2) - Vector2(width * 0.5, glyph), Vector2(width, glyph * 2.0))
						assert_true(plate.grow(0.01).encloses(box), "%s: a line stays on the plate (%s in %s)" % [what, box, plate])
						for other: Rect2 in boxes:
							assert_true(not box.intersects(other), "%s: the two lines overlap" % what)
						boxes.append(box)
					if layout[&"any_word"] as bool:
						var any_width: float = ThemePalette.font().get_string_size("ANY", HORIZONTAL_ALIGNMENT_LEFT, -1.0, layout[&"any_size"] as int).x
						var any_glyph: float = float(layout[&"any_size"] as int) * GridCell.GLYPH_HALF_EM
						var any_box: Rect2 = Rect2(Vector2(-any_width * 0.5, (layout[&"any_y"] as float) - any_glyph), Vector2(any_width, any_glyph * 2.0))
						assert_true(cell.grow(0.01).encloses(any_box), "%s: the word stays on its cell" % what)
						assert_true(not any_box.intersects(plate), "%s: the word clears the plate" % what)
						assert_eq(icons.size(), 0, "%s: the word or the icons, not both" % what)
					elif not icons.is_empty():
						assert_eq(icons.size(), accepts if accepts > 0 else GameTypes.PARTICLE_TYPE_COUNT, "%s: every type has its icon" % what)
						assert_true(radius >= 2.0, "%s: an icon that is drawn (radius %.2f)" % [what, radius])
					for at: Vector2 in icons:
						var icon: Rect2 = Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
						assert_true(cell.grow(0.01).encloses(icon), "%s: an icon stays on its cell (%s)" % [what, icon])
						assert_true(not icon.intersects(plate), "%s: an icon clears the plate" % what)


func test_observer_forms_by_cell_size() -> void:
	assert_eq(GridCell.observer_layout(96.0, 1, 0, "0/36")[&"form"], GridCell.FORM_RING, "a roomy cell holds the count in its rings")
	assert_eq(GridCell.observer_layout(28.0, 1, 0, "0/4")[&"form"], GridCell.FORM_PLATE, "28 px: a short count on one line")
	assert_eq(GridCell.observer_layout(28.0, 1, 0, "0/36")[&"form"], GridCell.FORM_STACKED, "28 px: 0/36 is delivered over need")
	var any: Dictionary = GridCell.observer_layout(28.0, 0, 0, "0/36", "ANY")
	assert_false(any[&"any_word"] as bool, "28 px: no room for the word")
	assert_eq((any[&"icons"] as Array[Vector2]).size(), GameTypes.PARTICLE_TYPE_COUNT, "any type is all four shapes")
	var waiting: Dictionary = GridCell.observer_layout(48.0, 1, 3, "15/18")
	assert_eq(waiting[&"form"], GridCell.FORM_PLATE, "48 px: 15/18 on a plate")
	var plate: Rect2 = waiting[&"plate"] as Rect2
	var outer: float = (waiting[&"mark_radius"] as float) + GridCell.MARK_RIM_PX
	for at: Vector2 in waiting[&"marks"] as Array[Vector2]:
		assert_true(not plate.intersects(Rect2(at - Vector2(outer, outer), Vector2(outer, outer) * 2.0)), "a waiting mark clears the plate")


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
						assert_eq(ahead[&"plate"], still[&"plate"], "%s: nor the plate" % what)
						if first.is_empty():
							first = still
						assert_eq(still[&"form"], first[&"form"], "%s: nor from one forecast to the next" % what)
						assert_eq(still[&"count_size"], first[&"count_size"], "%s: at one size" % what)
						var size: int = ahead[&"count_size"] as int
						assert_true(size >= UiStyle.MIN_TEXT_PX, "%s: the count holds the floor" % what)
						var plate: Rect2 = ahead[&"plate"] as Rect2
						for box: Rect2 in _line_boxes(ahead):
							if ahead[&"form"] == GridCell.FORM_RING:
								var far: float = Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.y), absf(box.end.y))).length()
								assert_true(far <= (ahead[&"clear"] as float) + 0.01, "%s: the forecast stays inside the rings (%.1f > %.1f)" % [what, far, ahead[&"clear"]])
							else:
								assert_true(plate.grow(0.01).encloses(box), "%s: the forecast stays on its plate (%s in %s)" % [what, box, plate])


## count_reserve(): the widest of the count now, the forecast, and two digits
## over the need (the most a planned wave delivers), so a forecast up to 99
## never widens it.
func test_count_reserve_is_the_widest() -> void:
	var face: Font = ThemePalette.font()
	for need: int in [1, 4, 9, 18, 99]:
		var reserve: String = GridCell.count_reserve(0, need, need + 1, need)
		var width: float = face.get_string_size(reserve, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x
		for after: int in [0, 9, 10, 12, 55, 99]:
			var text: String = "%d/%d" % [after, need]
			assert_true(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x <= width + 0.01, "need %d: %s fits the reserve %s" % [need, text, reserve])
	assert_eq(GridCell.count_reserve(0, 9, 123, 9), "123/9", "a forecast wider than the reserve is its own")


## READY (first world, Part E): the play triangle takes the type icons'
## place: in the rings' middle above the count (FORM_RING), above the plate
## (FORM_PLATE) or in the column beside it (FORM_STACKED). It never touches
## the count, the word or the plate, stays inside the rings, on the glass
## (plate) or on the cell (stacked, as the icon column), and is drawn at
## PLAY_MIN_SIDE or more; from 28 px up every cell has room for it.
func test_observer_play_triangle_has_its_own_room() -> void:
	for hc: bool in [false, true]:
		for extent: float in FORECAST_EXTENTS:
			var glass_half: float = extent * (0.5 - GridCell.GLASS_INSET)
			var glass: Rect2 = Rect2(-glass_half, -glass_half, glass_half * 2.0, glass_half * 2.0)
			for accepts: int in [0, 1, 2, 3]:
				var any: String = "ANY" if accepts == 0 else ""
				for pair: Array in [["0/4", "88/4"], ["4/4", "88/4"], ["0/9", "88/9"], ["0/36", "88/36"], ["12/50", "88/50"], ["100/120", "100/120"]]:
					var layout: Dictionary = GridCell.observer_layout(extent, accepts, 0, pair[0], any, hc, pair[1])
					var what: String = "%dpx hc=%s accepts=%d %s (%s)" % [extent, hc, accepts, pair[0], layout[&"form"]]
					var play: Rect2 = layout[&"play"] as Rect2
					var ink: Rect2 = layout[&"play_ink"] as Rect2
					if extent >= 28.0 and (pair[0] as String).length() <= 4:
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
					assert_false(ink.intersects(layout[&"plate"] as Rect2), "%s: and the plate" % what)
					if layout[&"form"] == GridCell.FORM_RING:
						for corner: Vector2 in [ink.position, Vector2(ink.end.x, ink.position.y), ink.end, Vector2(ink.position.x, ink.end.y)]:
							assert_true(corner.length() <= (layout[&"clear"] as float) + 0.01, "%s: inside the rings (%s)" % [what, corner])
					elif layout[&"form"] == GridCell.FORM_PLATE:
						assert_true(glass.grow(0.01).encloses(ink), "%s: on the glass (%s)" % [what, ink])
					else:
						# Stacked: in the type icons' column, on the cell less 1 px.
						var cell: Rect2 = Rect2(-extent * 0.5, -extent * 0.5, extent, extent).grow(-1.0)
						assert_true(cell.grow(0.01).encloses(ink), "%s: on its cell (%s)" % [what, ink])
