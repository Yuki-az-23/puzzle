extends "res://tests/test_base.gd"
## The portrait info strip's pure rules (spec 15.25, amendment 2026-11-21):
## flow_lines() matches HFlowContainer, strip_plan() gives the strip's
## heights line by line, portrait_floor() the cell floor the strip gives way
## to, and strip_cut() shows the whole strip whenever the cell keeps that
## floor. Also the Dark Stage Phase 2 boxes of the strip: UiStyle.calm_box()
## (never bordered) and UiStyle.pill_box() (the glass pill, focus ring with
## a gap).

const Hud := preload("res://src/ui/hud.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")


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
	for small: Vector2 in [Vector2(360.0, 560.0), Vector2(360.0, 800.0), Vector2(400.0, 600.0)]:
		for level: int in [1, 25]:
			assert_eq(Hud.portrait_floor(small, level), UiStyle.PORTRAIT_MIN_CELL, "%s level %d" % [str(small), level])
	assert_eq(UiStyle.PORTRAIT_MIN_CELL, 24.0)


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


# High contrast comes from SettingsManager, absent in the --script runs:
# these are the normal mode's boxes (the shots and smoke tests cover the
# other mode).
func test_calm_box_is_never_bordered() -> void:
	var box: ChamferStyleBox = UiStyle.calm_box(8.0, 6.0)
	assert_eq(box.border_width, 0, "no border")
	assert_near(box.get_margin(SIDE_LEFT), 8.0, "its padding")
	assert_near(box.get_margin(SIDE_TOP), 6.0)
	assert_true(box.glow_width > 0.0, "a soft edge")
	assert_true(box.expand_margin < 0.0, "the soft edge fades inside the rect")
	assert_true(box.bg_color.a < 1.0, "a shade, not a panel")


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
	var box: ChamferStyleBox = UiStyle.calm_box(4.0, 3.0)
	assert_eq(Hud.box_margins(box), Vector2(8.0, 6.0))
	assert_true(box.get_minimum_size().x > Hud.box_margins(box).x, "the minimum is wider")
	assert_eq(Hud.box_margins(null), Vector2.ZERO)
