extends "res://tests/test_base.gd"
## The portrait info strip's pure rules (spec 15.25, amendment 2026-11-21):
## flow_lines() matches HFlowContainer, strip_plan() gives the strip's
## heights line by line, portrait_floor() the cell floor the strip gives way
## to, and strip_cut() shows the whole strip whenever the cell keeps that
## floor; strip_keep() (the cue's lines, spec 15.30) drops the board's
## margins before the cell goes under the floor it is given; status_second_line() never takes the strip's lines or the 24 px
## minimum for the status line's second line; the wave list's strip size
## only grows (one line or wrapped) until reset_strip_size(). Also the Dark
## Stage Phase 2 boxes of the strip: UiStyle.calm_box() (never bordered, a
## soft edge no wider than its padding, flat in high contrast) and
## UiStyle.pill_box() (the glass pill, focus ring with a gap, no halo in
## high contrast or under reduced motion), and the language button's glass
## width (the flag inside the pill's round ends).

const Hud := preload("res://src/ui/hud.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const WavePreview := preload("res://src/ui/wave_preview.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")


func test_flow_lines_wrap_like_hflowcontainer() -> void:
	var widths: Array[float] = [100.0, 100.0, 100.0]
	assert_eq(Hud.flow_lines(widths, 320.0, 10.0), [0, 0, 0] as Array[int], "100 + 10 + 100 + 10 + 100 = 320 fits")
	assert_eq(Hud.flow_lines(widths, 319.0, 10.0), [0, 0, 1] as Array[int], "one pixel less wraps the last")
	assert_eq(Hud.flow_lines(widths, 319.6, 10.0), [0, 0, 0] as Array[int], "half a pixel of rounding fits")
	var wide: Array[float] = [400.0, 50.0]
	assert_eq(Hud.flow_lines(wide, 300.0, 10.0), [0, 1] as Array[int], "a line's first part always goes on it")
	assert_eq(Hud.flow_lines([] as Array[float], 300.0, 10.0), [] as Array[int])


func test_strip_plan_heights_line_by_line() -> void:
	var items: Array[Vector2] = [Vector2(150.0, 28.0), Vector2(200.0, 40.0), Vector2(150.0, 24.0), Vector2(150.0, 18.0)]
	var plan: Dictionary = Hud.strip_plan(44.0, items, 374.0, 10.0, 4.0, 12.0)
	assert_eq(plan[&"lines"], [0, 0, 1, 1] as Array[int])
	assert_eq(plan[&"heights"], [40.0, 24.0] as Array[float], "a line is as tall as its tallest part")
	assert_eq(plan[&"bottoms"], [56.0, 100.0, 128.0] as Array[float], "box + title, then + gap + each line")
	assert_eq(plan[&"full"], 128.0)


func test_strip_plan_clamps_a_part_to_the_width() -> void:
	var items: Array[Vector2] = [Vector2(900.0, 20.0), Vector2(10.0, 20.0)]
	var plan: Dictionary = Hud.strip_plan(30.0, items, 300.0, 10.0, 4.0, 0.0)
	assert_eq(plan[&"lines"], [0, 1] as Array[int], "a too wide part takes the whole line")
	assert_eq(plan[&"full"], 30.0 + 24.0 + 24.0)


func test_strip_plan_without_parts_is_the_title_line() -> void:
	var plan: Dictionary = Hud.strip_plan(44.0, [] as Array[Vector2], 374.0, 10.0, 4.0, 8.0)
	assert_eq(plan[&"bottoms"], [52.0] as Array[float])
	assert_eq(plan[&"full"], 52.0)


func test_portrait_floor_by_phone_and_level() -> void:
	var phone: Vector2 = Vector2(390.0, 664.0)
	for level: int in [1, 7, 12]:
		assert_eq(Hud.portrait_floor(phone, level), 44.0, "level %d keeps 44 px cells" % level)
	for level: int in [13, 21, 25]:
		assert_eq(Hud.portrait_floor(phone, level), 28.0, "level %d keeps 28 px cells" % level)
	for small: Vector2 in [Vector2(360.0, 560.0), Vector2(375.0, 553.0), Vector2(320.0, 460.0)]:
		for level: int in [1, 25]:
			assert_eq(Hud.portrait_floor(small, level), UiStyle.PORTRAIT_MIN_CELL, "%s level %d" % [str(small), level])
	assert_eq(UiStyle.PORTRAIT_MIN_CELL, 24.0)


# Small-phone rule (spec 15.35 draft): small is under 360 wide or under 600
# tall. A 360-wide Android, and a 375x635 iPhone with Safari's bars, keep 44.
func test_small_phone_rule() -> void:
	assert_eq(Hud.portrait_floor(Vector2(360.0, 664.0), 1), 44.0, "360x664 level 1")
	assert_eq(Hud.portrait_floor(Vector2(360.0, 612.0), 1), 44.0, "360x612 level 1")
	assert_eq(Hud.portrait_floor(Vector2(375.0, 553.0), 1), 24.0, "375x553 level 1")
	assert_eq(Hud.portrait_floor(Vector2(320.0, 460.0), 1), 24.0, "320x460 level 1")
	assert_eq(Hud.portrait_floor(Vector2(390.0, 664.0), 13), 28.0, "390x664 level 13")
	assert_eq(Hud.portrait_floor(Vector2(375.0, 635.0), 1), 44.0, "375x635 level 1")


func test_strip_cut_shows_everything_while_the_floor_holds() -> void:
	var bottoms: Array[float] = [56.0, 100.0, 128.0]
	# 600 high, 8 rows, margin 16: (600 - 32 - 128) / 8 = 55.
	var result: Dictionary = Hud.strip_cut(bottoms, 600.0, 8.0, 60.0, 16.0, 44.0)
	assert_eq(result[&"cut"], 2, "the whole strip")
	assert_eq(result[&"strip_h"], 128.0)
	assert_eq(result[&"margin_v"], 16.0)
	assert_eq(result[&"cell"], 55.0)
	# The width allows only 40: the cell is 40 whatever the strip.
	var narrow: Dictionary = Hud.strip_cut(bottoms, 600.0, 8.0, 40.0, 16.0, 44.0)
	assert_eq(narrow[&"cut"], 2, "a floor above what the width allows is lowered, the strip shows")
	assert_eq(narrow[&"cell"], 40.0)


func test_strip_cut_drops_the_margin_before_any_line() -> void:
	var bottoms: Array[float] = [56.0, 100.0, 128.0]
	# With margins: (512 - 32 - 128) / 8 = 44; one pixel less needs margin 0.
	var result: Dictionary = Hud.strip_cut(bottoms, 511.0, 8.0, 60.0, 16.0, 44.0)
	assert_eq(result[&"cut"], 2, "still the whole strip")
	assert_eq(result[&"margin_v"], 0.0, "without the margin")
	assert_true(float(result[&"cell"]) >= 44.0)


func test_strip_cut_hides_last_lines_only_below_the_floor() -> void:
	var bottoms: Array[float] = [56.0, 100.0, 128.0]
	# Margin 0: whole strip (470 - 128) / 8 = 42 < 44; up to line 1
	# (470 - 100) / 8 = 46.
	var result: Dictionary = Hud.strip_cut(bottoms, 470.0, 8.0, 60.0, 16.0, 44.0)
	assert_eq(result[&"cut"], 1, "the last line scrolls")
	assert_eq(result[&"strip_h"], 100.0)
	assert_true(float(result[&"cell"]) >= 44.0, "the floor holds (%s)" % str(result))
	# The same at the late floor (28) shows everything.
	var late: Dictionary = Hud.strip_cut(bottoms, 470.0, 8.0, 60.0, 16.0, 28.0)
	assert_eq(late[&"cut"], 2)


func test_strip_cut_never_goes_under_the_title_line() -> void:
	var bottoms: Array[float] = [56.0, 100.0, 128.0]
	# Even the title line alone gives (300 - 56) / 12 = 20 < 24.
	var result: Dictionary = Hud.strip_cut(bottoms, 300.0, 12.0, 60.0, 16.0, 44.0)
	assert_eq(result[&"cut"], 0)
	assert_eq(result[&"strip_h"], 56.0)
	assert_eq(result[&"cell"], 20.0, "the cell it leaves, under the minimum (the board keeps 24)")
	assert_true(float(result[&"margin_v"]) >= 0.0 and float(result[&"margin_v"]) <= 16.0)


func test_strip_keep_drops_the_margins_when_they_would_take_the_cell_under_the_floor() -> void:
	var bottoms: Array[float] = [56.0, 100.0, 128.0]
	# 8 rows, margin 6: (480 - 12 - 128) / 8 = 42.5 -> 42 < 44; at margin 0
	# (480 - 128) / 8 = 44 keeps the floor.
	var result: Dictionary = Hud.strip_keep(bottoms, 2, 480.0, 8.0, 60.0, 6.0, 44.0)
	assert_eq(result[&"margin_v"], 0.0, "the margins give way first")
	assert_eq(result[&"cell"], 44.0)
	assert_eq(result[&"cut"], 2, "the strip keeps every line")
	# Where the margins keep the floor they stay.
	var roomy: Dictionary = Hud.strip_keep(bottoms, 2, 500.0, 8.0, 60.0, 6.0, 44.0)
	assert_eq(roomy[&"margin_v"], 6.0)
	assert_eq(roomy[&"cell"], 45.0)
	# A floor that cannot be kept: margin 0 and the cell it leaves.
	var tight: Dictionary = Hud.strip_keep(bottoms, 1, 300.0, 8.0, 60.0, 6.0, 44.0)
	assert_eq(tight[&"margin_v"], 0.0)
	assert_eq(tight[&"cell"], 25.0)
	assert_eq(tight[&"strip_h"], 100.0)
	# Without a floor it is PORTRAIT_MIN_CELL (24).
	var low: Dictionary = Hud.strip_keep(bottoms, 2, 480.0, 8.0, 60.0, 6.0)
	assert_eq(low[&"margin_v"], 6.0)
	assert_eq(low[&"cell"], 42.0)


func test_strip_cut_reports_the_floor_it_kept_and_the_whole_strips_cell() -> void:
	var bottoms: Array[float] = [56.0, 100.0, 128.0]
	var result: Dictionary = Hud.strip_cut(bottoms, 470.0, 8.0, 60.0, 16.0, 44.0)
	assert_eq(result[&"floor"], 44.0)
	assert_eq(result[&"whole"], 42.0, "(470 - 128) / 8: under the floor, so the cut was needed")
	var narrow: Dictionary = Hud.strip_cut(bottoms, 600.0, 8.0, 40.0, 16.0, 44.0)
	assert_eq(narrow[&"floor"], 40.0, "lowered to what the width allows")


func test_status_second_line_never_costs_the_strip() -> void:
	var one: Dictionary = {&"cut": 3, &"cell": 50.0}
	assert_false(Hud.status_second_line(one, {&"cut": 2, &"cell": 52.0}, true, 44.0), "never a strip line, even on touch")
	assert_false(Hud.status_second_line(one, {&"cut": 2, &"cell": 52.0}, false, 44.0))
	assert_true(Hud.status_second_line(one, {&"cut": 3, &"cell": 50.0}, false, 44.0), "free: taken with key hints too")
	assert_false(Hud.status_second_line(one, {&"cut": 3, &"cell": 48.0}, false, 44.0), "key hints: not for a smaller cell")
	assert_true(Hud.status_second_line(one, {&"cut": 3, &"cell": 46.0}, true, 44.0), "touch: the board gives way to its floor")
	assert_false(Hud.status_second_line(one, {&"cut": 3, &"cell": 43.0}, true, 44.0), "touch: never under the floor")
	var low: Dictionary = {&"cut": 0, &"cell": 30.0}
	assert_true(Hud.status_second_line(low, {&"cut": 0, &"cell": 30.0}, true, 44.0), "under the floor already: only for free")
	assert_false(Hud.status_second_line(low, {&"cut": 0, &"cell": 29.0}, true, 44.0))
	var late: Dictionary = {&"cut": 3, &"cell": 31.0}
	assert_true(Hud.status_second_line(late, {&"cut": 3, &"cell": 26.0}, true, 28.0),
		"touch, a floor under the touch target: the help line wins down to the minimum cell")
	assert_false(Hud.status_second_line(late, {&"cut": 3, &"cell": 26.0}, false, 28.0))
	assert_true(Hud.status_second_line(one, {&"cut": 2, &"cell": 50.0}, true, 44.0, false),
		"touch, a strip that already scrolls: one more strip line for the help line")
	assert_false(Hud.status_second_line(one, {&"cut": 2, &"cell": 50.0}, false, 44.0, false), "key hints: never a strip line")
	assert_false(Hud.status_second_line(one, {&"cut": 2, &"cell": 40.0}, true, 44.0, false), "nor under the floor")
	var last: Dictionary = {&"cut": 0, &"cell": 22.0}
	assert_false(Hud.status_second_line(last, {&"cut": 0, &"cell": 22.0}, true, 44.0),
		"never under UiStyle.PORTRAIT_MIN_CELL: the page height counts one line")


func _wave(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in count:
		out.append({"source_index": i, "type": i % 4, "count": 3, "density": 1, "pos": Vector2i(0, i), "dir": GameTypes.DIR_RIGHT})
	return out


## The tests run before the tree processes, so a node added to it does not
## get _ready(): build the preview by hand and rebuild its chips.
func _show_wave(preview: WavePreview, entries: Array[Dictionary], caption: String = WavePreview.DEFAULT_CAPTION, empty: String = WavePreview.EMPTY_TEXT) -> void:
	preview.set_wave(entries, caption, empty)
	preview._rebuild()


func test_wave_list_strip_size_only_grows_until_reset() -> void:
	var preview: WavePreview = WavePreview.new()
	preview._ready()
	_show_wave(preview, _wave(4))
	var wrapped: Vector2 = preview.strip_size(130.0)
	_show_wave(preview, _wave(1))
	var one_chip: Vector2 = preview.strip_size(130.0)
	assert_true(wrapped.y > 30.0, "four chips in 130 px wrap (%s)" % str(wrapped))
	assert_true(one_chip.y >= wrapped.y and one_chip.x >= wrapped.x,
		"a wave after a wrapped one keeps its size (%s, then %s)" % [str(wrapped), str(one_chip)])
	_show_wave(preview, [] as Array[Dictionary], "Waves", "No more waves.")
	assert_true(preview.strip_size(130.0).y >= wrapped.y, "nor does the end of the waves shrink it")
	var other: Vector2 = preview.strip_size(1000.0)
	assert_true(other.y < wrapped.y, "kept per width: at another width it is its own size (%s)" % str(other))
	preview.reset_strip_size()
	_show_wave(preview, _wave(1))
	assert_true(preview.strip_size(130.0).y < wrapped.y, "a new level forgets it")
	preview.free()


func test_calm_box_is_never_bordered() -> void:
	var box: CalmShadeBox = UiStyle.calm_box_for(8.0, 6.0, false)
	assert_near(box.get_margin(SIDE_LEFT), 8.0, "its padding")
	assert_near(box.get_margin(SIDE_TOP), 6.0)
	assert_true(box.feather > 0.0, "a soft edge")
	assert_true(box.feather <= 6.0 + 0.001, "no wider than the padding: text sits on the full shade")
	assert_true(box.shade.a < 1.0, "a shade, not a panel")
	assert_eq(box.shade, UiStyle.color_for(&"calm.shade", false), "in calm.shade")
	assert_false("border_width" in box, "a CalmShadeBox has no border at all")
	var small: CalmShadeBox = UiStyle.calm_box_for(4.0, 3.0, false)
	assert_near(small.feather, 3.0, "the padding caps the soft edge")


func test_calm_box_in_high_contrast_is_flat_calm_shade() -> void:
	var box: CalmShadeBox = UiStyle.calm_box_for(4.0, 4.0, true)
	assert_eq(box.feather, 0.0, "no soft edge")
	assert_eq(box.shade, UiStyle.color_for(&"calm.shade", true), "calm.shade, the colour the contrast pairs check (calm.ground)")
	assert_eq(UiStyle.color_for(&"calm.shade", true), UiStyle.color_for(&"calm.ground", true))


func test_calm_shade_outline_stays_in_the_rect() -> void:
	var rect: Rect2 = Rect2(Vector2(0.0, 0.0), Vector2(300.0, 80.0))
	var points: PackedVector2Array = CalmShadeBox.rounded_points(rect, 8.0)
	assert_eq(points.size(), 4 * (CalmShadeBox.ARC_POINTS + 1), "same count at any radius (bands join)")
	for point: Vector2 in points:
		assert_true(rect.grow(0.01).has_point(point), "%s inside %s" % [str(point), str(rect)])
	assert_false(points.has(Vector2.ZERO), "round corners: the corner itself is not on the outline")


func test_pill_box_has_no_halo_in_high_contrast_or_reduced_motion() -> void:
	var lit: GlassPillBox = UiStyle.pill_box_for(&"focus", false, false)
	assert_true(lit.halo.a > 0.0 and lit.halo_width > 0.0, "a halo in the normal mode")
	for case: Array in [[true, false], [false, true], [true, true]]:
		var box: GlassPillBox = UiStyle.pill_box_for(&"focus", case[0], case[1])
		assert_eq(box.halo.a, 0.0, "no halo (high contrast %s, reduced motion %s)" % [str(case[0]), str(case[1])])
		assert_true(box.ring.a > 0.0, "the focus ring stays")
	var hc: GlassPillBox = UiStyle.pill_box_for(&"normal", true, false)
	assert_eq(hc.fill.a, 1.0, "an opaque fill in high contrast")
	assert_eq(hc.edge_width, float(UiStyle.BORDER_CONTROL))


func test_glass_flag_stays_inside_the_pill() -> void:
	# The HUD's language button: a 30 x 20 flag and its chevron (14 px), 44 high.
	var content: Vector2 = Vector2(44.0, 20.0)
	var height: float = 44.0
	var width: float = LanguagePicker.FlagButton.glass_width(content, height)
	var size: Vector2 = Vector2(width, height)
	var pill: Rect2 = Rect2(Vector2(2.0, LanguagePicker.FlagButton.GLASS_INSET), size - Vector2(4.0, LanguagePicker.FlagButton.GLASS_INSET * 2.0))
	var shape: PackedVector2Array = GlassPillBox.capsule_points(pill)
	var origin: Vector2 = ((size - content) * 0.5).round()
	var rim: Rect2 = Rect2(origin, Vector2(30.0, 20.0)).grow(LanguagePicker.FlagButton.GLASS_RIM)
	for corner: Vector2 in [rim.position, Vector2(rim.end.x, rim.position.y), Vector2(rim.position.x, rim.end.y)]:
		assert_true(Geometry2D.is_point_in_polygon(corner, shape), "flag corner %s inside the pill %s" % [str(corner), str(pill)])
	assert_true(width > 58.0, "wider than the old 58 px button (%.1f)" % width)


func test_pill_box_rings_focus_with_a_gap() -> void:
	var normal: GlassPillBox = UiStyle.pill_box(&"normal")
	var focus: GlassPillBox = UiStyle.pill_box(&"focus")
	assert_eq(normal.ring.a, 0.0, "no ring without focus")
	assert_true(focus.ring_width >= float(UiStyle.BORDER_FOCUS), "a focus ring")
	assert_eq(focus.ring, UiStyle.color(&"focus.ring"), "in focus.ring")
	assert_eq(focus.gap_color, UiStyle.color(&"focus.gap"), "with focus.gap inside it")
	assert_true(focus.ring_gap > 0.0)
	assert_true(normal.edge_width >= 1.0, "an edge on the pill")
	assert_eq(normal.fill, UiStyle.color(&"glass.black"), "black glass")


func test_capsule_points_stay_in_the_rect() -> void:
	var rect: Rect2 = Rect2(Vector2(2.0, 4.0), Vector2(60.0, 36.0))
	var points: PackedVector2Array = GlassPillBox.capsule_points(rect)
	assert_true(points.size() > 8)
	for point: Vector2 in points:
		assert_true(rect.grow(0.01).has_point(point), "%s inside %s" % [str(point), str(rect)])


func test_box_margins_are_the_content_margins_not_the_cut() -> void:
	# The StripFlow's width is the strip's minus the panel's content margins:
	# a chamfered box's minimum size also counts its cut (12 px here), which
	# made the plan 4 px narrower than the real flow and wrap a line too many.
	var box: ChamferStyleBox = UiStyle.box(Color.BLACK, Color(0, 0, 0, 0), 0, UiStyle.CUT_L, 4.0, 3.0)
	assert_eq(Hud.box_margins(box), Vector2(8.0, 6.0))
	assert_true(box.get_minimum_size().x > Hud.box_margins(box).x, "the minimum is wider")
	assert_eq(Hud.box_margins(null), Vector2.ZERO)


## One zone entry as the board gives it to Hud.set_zones() (spec 15.29:
## `waits` marks a waiting Observer, `waiting` its marks, `need` required +
## marks).
func _zone(required: int, marks: int, waits: bool, delivered: int = 0) -> Dictionary:
	var accepts: Array[int] = [0]
	return {
		"zone_index": 0, "pos": Vector2i(1, 1), "accepts": accepts, "delivered": delivered,
		"required": required, "waiting": marks, "need": required + marks,
		"met": delivered >= required + marks, "waits": waits,
	}


## A landscape HUD, built by hand (the test runner's tree does not call
## _ready() on what a test adds).
func _built_hud() -> Hud:
	var hud: Hud = Hud.new()
	tree.root.add_child(hud)
	if not hud.is_node_ready():
		hud._ready()
	return hud


func test_waiting_row_never_widens() -> void:
	var hud: Hud = _built_hud()
	hud.set_level_title(16, "Test")
	hud.set_zones([_zone(9, 0, true)] as Array[Dictionary])
	var first: Vector2 = hud._zones_strip_size(1000.0)
	assert_eq(hud.zone_waiting_marks(0), 0)
	for marks: int in [1, 2, 3, 2, 1, 0, 3]:
		hud.set_zones([_zone(9, marks, true, marks)] as Array[Dictionary])
		assert_eq(hud.zone_waiting_marks(0), marks, "the row keeps the marks it was given")
		assert_eq(hud._zones_strip_size(1000.0), first, "need %d with %d marks keeps the first wave's size" % [9 + marks, marks])
	# A waiting row reserves "12/12" and three marks from the start: wider
	# than the same Observer when it does not wait.
	hud.set_level_title(17, "Plain")
	hud.set_zones([_zone(9, 0, false)] as Array[Dictionary])
	var plain: Vector2 = hud._zones_strip_size(1000.0)
	assert_true(first.x > plain.x, "a waiting row is wider than a plain one (%s vs %s)" % [str(first), str(plain)])
	# A new level starts its reserve again.
	hud.set_level_title(18, "Small")
	hud.set_zones([_zone(2, 0, true)] as Array[Dictionary])
	assert_true(hud._zones_strip_size(1000.0).x < first.x, "a new level forgets the last one's reserve")
	hud.free()


func test_waiting_row_says_how_long_it_waited() -> void:
	var hud: Hud = _built_hud()
	hud.set_level_title(16, "Test")
	hud.set_zones([_zone(4, 0, true)] as Array[Dictionary])
	var row: Control = hud.info_last_focus().get_child(0) as Control
	assert_false(row.accessibility_description.contains("waited"), "no marks, no waiting sentence")
	hud.set_zones([_zone(4, 2, true, 1)] as Array[Dictionary])
	assert_eq(row.accessibility_description, "O1 has waited 2 waves; it now asks for 6.")
	assert_true(row.accessibility_name.contains("1 of 6"), "the row counts against the need (%s)" % row.accessibility_name)
	assert_true(hud.info_last_focus().accessibility_name.contains("has waited 2 waves"), "the list says it too")
	hud.set_zones([_zone(4, 1, true, 3)] as Array[Dictionary])
	assert_eq(row.accessibility_description, "O1 has waited 1 wave; it now asks for 5.")
	hud.free()
