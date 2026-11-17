extends "res://tests/test_base.gd"
## Unit tests of the layout measurer of the screenshot script
## (screens/layout_measurer.gd, visual style spec 5.4): page overflow, scroll
## regions (allowed to scroll down or not, never sideways) and cut text.
## Plain Controls with set rects are added to the test tree and freed again.

const LayoutMeasurer := preload("res://screens/layout_measurer.gd")

const VIEW: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)

var _screen: Control = null


func before_each() -> void:
	_screen = Control.new()
	_screen.name = "Screen"
	_screen.position = Vector2.ZERO
	_screen.size = VIEW.size
	tree.root.add_child(_screen)


func after_each() -> void:
	if _screen != null:
		_screen.free()


func _box(node_name: String, rect: Rect2, parent: Node = null) -> Control:
	var control: Control = Control.new()
	control.name = node_name
	(parent if parent != null else _screen).add_child(control)
	control.position = rect.position
	control.size = rect.size
	return control


func _row(rows: Array[Dictionary], region: String) -> Dictionary:
	for row: Dictionary in rows:
		if row["region"] == region:
			return row
	return {}


func _scroll(node_name: String, rect: Rect2, content: Vector2) -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = node_name
	_screen.add_child(scroll)
	scroll.position = rect.position
	scroll.size = rect.size
	var inner: Control = Control.new()
	inner.name = "Content"
	inner.custom_minimum_size = content
	scroll.add_child(inner)
	return scroll


func test_overflow_is_zero_inside_and_the_largest_side_outside() -> void:
	assert_eq(LayoutMeasurer.overflow(Rect2(10, 10, 100, 100), VIEW), 0.0)
	assert_eq(LayoutMeasurer.overflow(Rect2(0, 0, 1280, 720), VIEW), 0.0)
	assert_eq(LayoutMeasurer.overflow(Rect2(1200, 700, 100, 40), VIEW), 20.0)
	assert_eq(LayoutMeasurer.overflow(Rect2(-12, 5, 50, 50), VIEW), 12.0)


func test_a_screen_that_fits_is_short_by_zero_everywhere() -> void:
	_box("Header", Rect2(0, 0, 1280, 80))
	_box("Footer", Rect2(0, 660, 1280, 60))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_eq(LayoutMeasurer.worst(rows), 0.0)
	assert_eq(_row(rows, "page")["short_by"], 0.0)
	assert_eq(_row(rows, "text")["short_by"], 0.0)


func test_a_control_below_the_window_makes_the_page_short() -> void:
	_box("Footer", Rect2(0, 690, 400, 64))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_eq(_row(rows, "page")["short_by"], 34.0)
	assert_true(String(_row(rows, "page")["detail"]).contains("Footer"), "the detail names the worst control")


func test_hidden_and_scrolled_controls_do_not_count_for_the_page() -> void:
	var hidden: Control = _box("Hidden", Rect2(0, 900, 100, 100))
	hidden.visible = false
	var scroll: ScrollContainer = _scroll("List", Rect2(0, 0, 400, 300), Vector2(380, 900))
	_box("FarDown", Rect2(0, 800, 100, 100), scroll.get_node("Content"))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray(["List"]))
	assert_eq(_row(rows, "page")["short_by"], 0.0)
	assert_eq(_row(rows, "scroll List")["short_by"], 0.0)


func test_a_scroll_not_allowed_to_scroll_is_short_by_its_extra_height() -> void:
	_scroll("Menu", Rect2(0, 0, 1280, 720), Vector2(900, 804))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_eq(_row(rows, "scroll Menu")["short_by"], 84.0)
	var allowed: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray(["Menu"]))
	assert_eq(_row(allowed, "scroll Menu")["short_by"], 0.0)


func test_a_scroll_never_may_be_too_wide() -> void:
	_scroll("Page", Rect2(0, 0, 600, 400), Vector2(640, 100))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray(["Page"]))
	assert_eq(_row(rows, "scroll Page")["short_by"], 40.0)


func test_an_elided_label_is_cut_unless_a_tooltip_has_the_text() -> void:
	var holder: Control = _box("Card", Rect2(10, 10, 300, 60))
	var label: Label = Label.new()
	label.name = "Name"
	label.text = "A rather long level name that cannot fit here"
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	holder.add_child(label)
	label.position = Vector2.ZERO
	label.size = Vector2(60, 30)
	assert_true(LayoutMeasurer.label_cut(label) > 50.0, "the cut is about the hidden width (%.0f)" % LayoutMeasurer.label_cut(label))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_true(float(_row(rows, "text")["short_by"]) > 50.0, "the text row reports it")
	holder.tooltip_text = label.text
	assert_eq(LayoutMeasurer.label_cut(label), 0.0)


func test_a_label_that_fits_or_does_not_trim_is_not_cut() -> void:
	var label: Label = Label.new()
	label.text = "Play"
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_screen.add_child(label)
	label.size = Vector2(400, 30)
	assert_eq(LayoutMeasurer.label_cut(label), 0.0)
	var plain: Label = Label.new()
	plain.text = "A plain label grows with its text and is never cut"
	_screen.add_child(plain)
	assert_eq(LayoutMeasurer.label_cut(plain), 0.0)
