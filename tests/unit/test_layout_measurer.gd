extends "res://tests/test_base.gd"
## Unit tests of the layout measurer of the screenshot script
## (screens/layout_measurer.gd, visual style spec 5.4): page overflow,
## squeezed controls, children outside their parent, scroll regions (allowed
## to scroll down or not, never sideways), cut text (labels with uppercase,
## buttons, rich text; tooltips that carry the whole text; settings help text
## above font scale 1.0), buttons collapsed under the width their text needs.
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


func _cut_label(node_name: String, text_value: String, width: float) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text_value
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_screen.add_child(label)
	label.position = Vector2(10, 10)
	label.size = Vector2(width, 30)
	return label


func test_a_control_smaller_than_its_minimum_size_is_squeezed() -> void:
	assert_eq(LayoutMeasurer.shortfall(Vector2(130, 52), Vector2(100, 40)), 30.0, "the worse axis")
	assert_eq(LayoutMeasurer.shortfall(Vector2(100, 60), Vector2(100, 40)), 20.0)
	assert_eq(LayoutMeasurer.shortfall(Vector2(80, 30), Vector2(100, 40)), 0.0, "room to spare")
	# Godot grows a control to its minimum size when its size is set, so a
	# laid-out control reads 0 and the row stays 0.
	var box: Control = Control.new()
	box.name = "Grown"
	box.custom_minimum_size = Vector2(130, 52)
	_screen.add_child(box)
	box.size = Vector2(100, 40)
	assert_eq(LayoutMeasurer.squeeze(box), 0.0)
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_eq(_row(rows, "squeeze")["short_by"], 0.0)


func test_a_child_outside_its_parent_is_reported_with_a_count() -> void:
	var card: Control = _box("Card", Rect2(100, 100, 200, 80))
	_box("Wide", Rect2(0, 0, 213, 80), card)
	_box("Low", Rect2(0, 10, 200, 75), card)
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_eq(_row(rows, "parent")["short_by"], 13.0)
	var detail: String = _row(rows, "parent")["detail"]
	assert_true(detail.contains("Card/Wide") and detail.contains("+1 more"), "the worst is named and the other counted: %s" % detail)
	assert_eq(_row(rows, "page")["short_by"], 0.0, "inside the window, so the page is fine")


func test_parent_overflow_ignores_sub_pixels_scroll_parents_and_top_level() -> void:
	var card: Control = _box("Card", Rect2(100, 100, 200, 80))
	_box("Rounded", Rect2(0, 0, 200, 80.7), card)
	var floating: Control = _box("Floating", Rect2(0, 0, 400, 400), card)
	floating.top_level = true
	_scroll("List", Rect2(0, 300, 400, 100), Vector2(380, 900))
	var holder: Control = _box("Holder", Rect2(500, 10, 0, 0))
	_box("FreeChild", Rect2(0, 0, 50, 50), holder)
	_box("PastTheWindow", Rect2(1200, 0, 100, 50))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray(["List"]))
	assert_eq(_row(rows, "parent")["short_by"], 0.0, "detail: %s" % _row(rows, "parent")["detail"])
	assert_eq(_row(rows, "page")["short_by"], 20.0, "a child of the screen itself is the page row's")


func test_a_child_cut_by_its_parent_inside_a_scroll_still_counts() -> void:
	var scroll: ScrollContainer = _scroll("List", Rect2(0, 0, 400, 300), Vector2(380, 900))
	var row_box: Control = _box("Row", Rect2(0, 0, 300, 40), scroll.get_node("Content"))
	_box("TooWide", Rect2(0, 0, 320, 40), row_box)
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray(["List"]))
	assert_eq(_row(rows, "parent")["short_by"], 20.0)


func test_uppercase_is_measured_as_shown() -> void:
	var text_value: String = "quiet mumbling words"
	var label: Label = _cut_label("Upper", text_value, 10.0)
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var lower: float = font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var upper: float = font.get_string_size(text_value.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	assert_true(upper > lower + 4.0, "the test text is wider in capitals (%.0f vs %.0f)" % [upper, lower])
	label.size = Vector2(lower + 2.0, 30)
	assert_eq(LayoutMeasurer.label_cut(label), 0.0, "fits in lower case")
	label.uppercase = true
	assert_true(LayoutMeasurer.label_cut(label) > 2.0, "cut in capitals (%.1f)" % LayoutMeasurer.label_cut(label))


func test_a_tooltip_must_hold_the_whole_text_as_a_whole() -> void:
	assert_true(LayoutMeasurer.has_whole("Level 2: Twins", "Level 2"))
	assert_true(LayoutMeasurer.has_whole("Level 2", "Level 2"))
	assert_true(LayoutMeasurer.has_whole("(Level 2)", "Level 2"))
	assert_false(LayoutMeasurer.has_whole("Level 25", "Level 2"), "not inside a longer number")
	assert_false(LayoutMeasurer.has_whole("Display", "Play"), "not inside a longer word")
	assert_true(LayoutMeasurer.has_whole("Display, then Play", "Play"), "a later whole match counts")
	assert_false(LayoutMeasurer.has_whole("anything", ""))
	var label: Label = _cut_label("Name", "Level 2 Crossing Paths Again", 40.0)
	label.tooltip_text = "Level 2 Crossing Paths Again and more"
	assert_eq(LayoutMeasurer.label_cut(label), 0.0, "the full text as a whole")
	label.tooltip_text = "Level 2 Crossing Paths Against"
	assert_true(LayoutMeasurer.label_cut(label) > 0.0, "a tooltip where the text runs into a longer word does not carry it")
	label.tooltip_text = "Level 2 Crossing"
	assert_true(LayoutMeasurer.label_cut(label) > 0.0, "a truncated tooltip does not carry it")


func test_settings_help_text_is_not_excused_by_a_tooltip_above_scale_one() -> void:
	# An elided help line (the wrapped case needs a laid-out tree, which the
	# screenshot script has; the rule is the same for both).
	var row_box: Control = _box("Row", Rect2(10, 10, 300, 60))
	var help: Label = Label.new()
	help.name = "RowHelp"
	help.text = "A long help sentence that does not fit in a narrow row"
	help.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row_box.add_child(help)
	help.position = Vector2.ZERO
	help.size = Vector2(80, 30)
	row_box.tooltip_text = help.text
	assert_eq(LayoutMeasurer.label_cut(help, 1.0), 0.0, "at 1.0 the tooltip carries it")
	assert_true(LayoutMeasurer.label_cut(help, 1.5) > 0.0, "above 1.0 the help must wrap, not hide")
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray(), 2.0)
	assert_true(float(_row(rows, "text")["short_by"]) > 0.0, "measure() passes the font scale on")
	help.name = "Caption"
	assert_eq(LayoutMeasurer.label_cut(help, 1.5), 0.0, "other labels keep the tooltip excuse")


func test_a_button_that_clips_its_text_is_cut() -> void:
	var button: Button = Button.new()
	button.name = "Tab"
	button.text = "What went wrong in this attempt"
	button.clip_text = true
	_screen.add_child(button)
	button.position = Vector2(10, 10)
	button.size = Vector2(60, 44)
	assert_true(LayoutMeasurer.button_cut(button) > 40.0, "cut (%.0f)" % LayoutMeasurer.button_cut(button))
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_true(String(_row(rows, "text")["detail"]).contains("Tab"), "the text row names the button")
	button.tooltip_text = button.text
	assert_eq(LayoutMeasurer.button_cut(button), 0.0, "a tooltip with the full text excuses it")
	button.tooltip_text = ""
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	assert_true(LayoutMeasurer.button_cut(button) > 40.0, "trimming cuts too")
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	assert_eq(LayoutMeasurer.button_cut(button), 0.0, "a button that neither clips nor trims grows instead")
	button.text = "Go"
	button.clip_text = true
	button.size = Vector2(200, 44)
	assert_eq(LayoutMeasurer.button_cut(button), 0.0, "fits")


func test_a_rich_text_label_that_does_not_fit_its_content_is_cut() -> void:
	# The content size needs a laid-out tree (the screenshot script has one),
	# so the arithmetic is checked on its own here.
	var box: Vector2 = Vector2(300, 30)
	var margins: Vector2 = Vector2(8, 4)
	assert_eq(LayoutMeasurer.rich_overflow(Vector2(200, 100), box, margins, false), 73.0, "taller than its box (100 - 26 - 1)")
	assert_eq(LayoutMeasurer.rich_overflow(Vector2(200, 20), box, margins, false), 0.0, "fits")
	assert_eq(LayoutMeasurer.rich_overflow(Vector2(350, 20), box, margins, false), 57.0, "too wide with autowrap off (350 - 292 - 1)")
	assert_eq(LayoutMeasurer.rich_overflow(Vector2(350, 20), box, margins, true), 0.0, "a wrapping label is not measured sideways")
	var rich: RichTextLabel = RichTextLabel.new()
	rich.text = "One line.\nTwo lines.\nThree lines."
	rich.fit_content = true
	_screen.add_child(rich)
	rich.size = Vector2(300, 10)
	assert_eq(LayoutMeasurer.rich_cut(rich), 0.0, "fit_content grows with its text")



func test_a_wrapping_button_narrower_than_its_longest_word_is_collapsed() -> void:
	# The settings rows on an upright tablet: a wrapping button beside its
	# row's text got only its margins, one letter per line.
	var button: Button = Button.new()
	button.name = "ResetButton"
	button.text = "Reset progress"
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_screen.add_child(button)
	button.size = Vector2(27, 380)
	var font: Font = button.get_theme_font(&"font")
	var px: int = button.get_theme_font_size(&"font_size")
	var margins: float = button.get_theme_stylebox(&"normal").get_minimum_size().x
	var word: float = font.get_string_size("progress", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	assert_near(LayoutMeasurer.button_need(button), word + margins, "a wrapping button needs its longest word", 0.01)
	assert_near(LayoutMeasurer.button_collapse(button), word + margins - 27.0, "", 0.01)
	var rows: Array[Dictionary] = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_true(float(_row(rows, "collapsed")["short_by"]) > 20.0, "the collapsed row reports it")
	assert_true(String(_row(rows, "collapsed")["detail"]).contains("ResetButton"), "and names the button")
	assert_eq(_row(rows, "squeeze")["short_by"], 0.0, "which squeeze cannot see")
	assert_eq(_row(rows, "text")["short_by"], 0.0, "nor text")
	button.size = Vector2(ceilf(word + margins), 80)
	assert_eq(LayoutMeasurer.button_collapse(button), 0.0, "wide enough for its longest word: wrapped, not collapsed")
	rows = LayoutMeasurer.measure(_screen, VIEW, PackedStringArray())
	assert_eq(_row(rows, "collapsed")["short_by"], 0.0)
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	assert_true(LayoutMeasurer.button_need(button) > word + margins + 10.0, "without wrapping it needs the whole line")
	button.text = ""
	assert_eq(LayoutMeasurer.button_need(button), 0.0, "no text needs nothing")


func test_an_option_button_showing_only_its_arrow_is_collapsed() -> void:
	var option: OptionButton = OptionButton.new()
	option.name = "VibrationOption"
	option.fit_to_longest_item = false
	option.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	option.add_item("Soft")
	option.add_item("Strong")
	option.select(0)
	_screen.add_child(option)
	var font: Font = option.get_theme_font(&"font")
	var px: int = option.get_theme_font_size(&"font_size")
	var word: float = font.get_string_size("Soft", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var arrow: float = float(option.get_theme_icon(&"arrow").get_width()) + float(option.get_theme_constant(&"arrow_margin"))
	var need: float = word + option.get_theme_stylebox(&"normal").get_minimum_size().x + arrow
	assert_near(LayoutMeasurer.button_need(option), need, "the shown item, the margins and the arrow", 0.01)
	option.size = Vector2(need - 20.0, 44)
	assert_near(LayoutMeasurer.button_collapse(option), 20.0, "", 0.01)
	option.size = Vector2(need + 1.0, 44)
	assert_eq(LayoutMeasurer.button_collapse(option), 0.0)
	option.size = Vector2(need - 20.0, 44)
	option.clip_text = true
	assert_eq(LayoutMeasurer.button_collapse(option), 0.0, "a clipping button is the text row's")
