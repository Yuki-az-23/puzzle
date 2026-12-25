extends "res://tests/test_base.gd"
## The tab line of Settings on a phone held sideways (THE HEAD LINE in the
## header of src/ui/accessibility_settings.gd): tab_line() gives the type and
## the widths at which every tab stands beside the others with its whole name.

const SettingsScreen := preload("res://src/ui/accessibility_settings.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const NAMES: PackedStringArray = ["Display", "Motion & time", "Sound", "Screen reader", "Progress"]


func _face() -> Font:
	return UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)


func _width(text: String, px: int) -> float:
	return _face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## The height of two lines of text at `px`, as a button lays them out.
func _two_lines(px: int) -> float:
	return _face().get_multiline_string_size("Screen\nreader", HORIZONTAL_ALIGNMENT_CENTER, -1.0, px).y


func _sum(px: int) -> float:
	var total: float = 0.0
	for text: String in NAMES:
		total += ceilf(_width(text, px)) + 1.0
	return total


func test_room_enough_gives_the_tabs_own_type_on_one_line() -> void:
	var line: Dictionary = SettingsScreen.tab_line(_face(), 18, 14, NAMES, _sum(18), 40.0)
	assert_eq(line["px"], 18, "the tab's own type")
	assert_eq(line["lines"], 1, "each name on one line")
	var widths: PackedFloat32Array = line["widths"]
	assert_eq(widths.size(), NAMES.size(), "a width for each tab")
	for i: int in NAMES.size():
		assert_true(widths[i] >= _width(NAMES[i], 18), "'%s' has room for its whole name" % NAMES[i])


func test_less_room_gives_a_smaller_type_before_a_second_line() -> void:
	var line: Dictionary = SettingsScreen.tab_line(_face(), 18, 14, NAMES, _sum(18) - 1.0, 40.0)
	assert_eq(line["px"], 17, "the next smaller type")
	assert_eq(line["lines"], 1, "still one line")
	line = SettingsScreen.tab_line(_face(), 18, 14, NAMES, _sum(14), 40.0)
	assert_eq([line["px"], line["lines"]], [14, 1], "down to the smallest type of a one-line name")


func test_a_narrow_line_breaks_the_names_between_words() -> void:
	var room: float = _sum(14) - 1.0
	var line: Dictionary = SettingsScreen.tab_line(_face(), 18, 14, NAMES, room, 40.0)
	assert_eq(line["lines"], 2, "two lines of text")
	var px: int = line["px"]
	assert_true(px >= UiStyle.MIN_TEXT_PX and px <= 18, "a readable type (%d)" % px)
	assert_true(_two_lines(px) <= 40.0, "two lines of it are no higher than the tab")
	var widths: PackedFloat32Array = line["widths"]
	var total: float = 0.0
	for i: int in NAMES.size():
		total += widths[i]
		for word: String in NAMES[i].split(" "):
			assert_true(widths[i] >= _width(word, px), "no word of '%s' breaks" % NAMES[i])
		assert_true(widths[i] < _width(NAMES[i], px) + 2.0, "'%s' takes no more than its name" % NAMES[i])
	assert_true(total <= room, "all of them fit the line")


func test_a_low_line_keeps_two_lines_of_text_inside_the_tab() -> void:
	var line: Dictionary = SettingsScreen.tab_line(_face(), 18, 14, NAMES, 270.0, 34.0)
	assert_true(int(line["px"]) == 0 or _two_lines(int(line["px"])) <= 34.0, "never higher than the tab (%s)" % str(line))


func test_no_room_says_so() -> void:
	var line: Dictionary = SettingsScreen.tab_line(_face(), 18, 14, NAMES, 60.0, 40.0)
	assert_eq(line["px"], 0, "the tabs do not fit: another line is needed")


func test_two_lines_are_never_wider_than_the_best_break() -> void:
	# "Motion & time" breaks into "Motion &" and "time" or "Motion" and "& time": the narrower pair counts.
	var width: float = SettingsScreen.two_line_width(_face(), "Motion & time", 16)
	var first: float = maxf(_width("Motion &", 16), _width("time", 16))
	var second: float = maxf(_width("Motion", 16), _width("& time", 16))
	assert_near(width, minf(first, second), "the better break", 0.01)
	assert_near(SettingsScreen.two_line_width(_face(), "Sound", 16), _width("Sound", 16), "one word stays whole", 0.01)
