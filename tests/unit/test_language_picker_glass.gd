extends "res://tests/test_base.gd"
## The title's collapsible language picker in glass (entry menu plan T3a):
## the folded toggle is a black-glass pill; the open bar is one glass pill
## ("FlagBar", a GlassPillBox with BAR_PAD padding) holding the seven flags;
## the active flag carries a light.solus ring and its LED bar (a shape, not
## colour alone); every flag stays at least 44 x 44 and inside the bar's
## round ends; the bar fits a 360 px wide window upright. The Settings row
## and the HUD popup keep their look.

const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")

var _picker: LanguagePicker = null


func after_each() -> void:
	if _picker != null and is_instance_valid(_picker):
		_picker.free()
	_picker = null


func _make(collapsible: bool, max_width: float = 0.0) -> LanguagePicker:
	_picker = LanguagePicker.new()
	_picker.collapsible = collapsible
	_picker.max_row_width = max_width
	_add(_picker)
	_picker.set_process(false)
	return _picker


## The test runner's tree does not call _ready() on what a test adds.
func _add(picker: LanguagePicker) -> void:
	tree.root.add_child(picker)
	if not picker.is_node_ready():
		picker._ready()


func test_folded_toggle_is_a_glass_pill() -> void:
	var picker: LanguagePicker = _make(true)
	var toggle: LanguagePicker.FlagButton = picker.toggle_button()
	assert_not_null(toggle, "folded: one toggle")
	assert_true(toggle.glass, "a black-glass pill, as the HUD's opener")
	assert_true(toggle.size.x >= 43.5 or toggle.custom_minimum_size.x >= 43.5, "at least 44 wide")
	assert_true(toggle.custom_minimum_size.y >= UiStyle.SIZE_TARGET - 0.5, "at least 44 tall")


## NAMED: with toggle_name the folded toggle shows the active language's
## own name and grows to hold the flag, the name and the caret; without it
## it is the flag alone. The title's pills use the neutral stage edge.
func test_named_toggle() -> void:
	var picker: LanguagePicker = _make(true)
	var toggle: LanguagePicker.FlagButton = picker.toggle_button()
	assert_eq(toggle.label, "", "no name by default")
	var plain: float = toggle.custom_minimum_size.x
	picker.toggle_name = true
	assert_eq(toggle.label, I18n.native_name(I18n.language()), "the language's own name")
	assert_true(toggle.named(), "drawn with its name")
	assert_true(toggle.custom_minimum_size.x > plain + 20.0, "wider, to hold the name")
	assert_near(toggle.custom_minimum_size.x, picker.toggle_width(true), "toggle_width() measures it", 0.5)
	assert_near(plain, picker.toggle_width(false), "and without the name", 0.5)
	assert_true(toggle.flag_rect().end.x + LanguagePicker.FlagButton.NAME_GAP + LanguagePicker.FlagButton.label_width(toggle.label)
		<= toggle.custom_minimum_size.x - LanguagePicker.FlagButton.NAME_PAD_END, "the name stays inside the pill")
	assert_true(toggle.custom_minimum_size.y >= UiStyle.SIZE_TARGET - 0.5, "still 44 tall")
	picker.toggle_name = false
	assert_eq(toggle.label, "", "the name off again")
	assert_near(toggle.custom_minimum_size.x, plain, "and the flag-only width back", 0.5)
	assert_eq(toggle.edge_token, UiStyle.PILL_EDGE_STAGE, "the title's neutral edge")


func test_open_bar_is_one_glass_pill() -> void:
	var picker: LanguagePicker = _make(true)
	var bar: PanelContainer = picker.get_node_or_null(^"FlagBar") as PanelContainer
	assert_not_null(bar, "the flags sit on one bar")
	if bar == null:
		return
	assert_false(bar.visible, "hidden while folded")
	picker.open_row(false)
	assert_true(bar.visible, "shown when open")
	assert_null(picker.toggle_button(), "the toggle is folded away")
	var box: StyleBox = bar.get_theme_stylebox(&"panel")
	assert_true(box is GlassPillBox, "a glass pill, not a chamfered panel")
	var pill: GlassPillBox = box as GlassPillBox
	assert_eq(pill.fill, UiStyle.color(&"glass.black"), "black glass")
	assert_true(pill.max_radius < 0.0, "a capsule")
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_eq(pill.get_margin(side), LanguagePicker.BAR_PAD, "padded by BAR_PAD")
	var flags: Array[LanguagePicker.FlagButton] = picker.flag_buttons()
	assert_eq(flags.size(), I18n.LANGUAGES.size(), "seven flags")
	for flag: LanguagePicker.FlagButton in flags:
		assert_eq(flag.get_parent().get_parent(), bar, "%s is on the bar" % flag.code)
		assert_true(flag.bar_item, "%s is drawn as a bar item" % flag.code)
		assert_false(flag.glass, "the bar is the pill, not each flag")
		assert_true(flag.custom_minimum_size.x >= 43.5 and flag.custom_minimum_size.y >= 43.5, "%s at least 44 x 44" % flag.code)
	picker.collapse(false)
	assert_false(bar.visible, "folded again")


func test_active_flag_has_a_ring_and_an_led() -> void:
	var size: Vector2 = Vector2(44.0, 44.0)
	var ring: Rect2 = LanguagePicker.FlagButton.ring_rect(size)
	assert_true(Rect2(Vector2.ZERO, size).encloses(ring.grow(LanguagePicker.FlagButton.RING_WIDTH * 0.5)), "the ring inside the button")
	var flag: Rect2 = LanguagePicker.FlagButton.bar_flag_rect(size, Vector2(30.0, 20.0))
	var led: Rect2 = LanguagePicker.FlagButton.led_rect(flag)
	var inner: PackedVector2Array = GlassPillBox.rounded_points(ring.grow(-LanguagePicker.FlagButton.RING_WIDTH * 0.5), LanguagePicker.FlagButton.RING_RADIUS - LanguagePicker.FlagButton.RING_WIDTH * 0.5)
	for corner: Vector2 in [flag.position, Vector2(flag.end.x, flag.position.y), flag.end, Vector2(flag.position.x, flag.end.y), led.end, Vector2(led.position.x, led.end.y)]:
		assert_true(Geometry2D.is_point_in_polygon(corner, inner), "%s clears the ring" % str(corner))
	assert_true(led.position.y > flag.end.y, "the LED under the flag")
	var picker: LanguagePicker = _make(true)
	picker.open_row(false)
	var marked: Array[StringName] = []
	for button: LanguagePicker.FlagButton in picker.flag_buttons():
		if button.active:
			marked.append(button.code)
	assert_eq(marked, [I18n.language()], "only the active language")
	assert_eq(LanguagePicker.FlagButton.ring_color(false), UiStyle.color_for(&"light.solus", false, UiStyle.color_blind_mode()), "a light.solus ring")
	assert_eq(LanguagePicker.FlagButton.ring_color(true), UiStyle.color_for(&"light.solus", true, UiStyle.color_blind_mode()), "in high contrast too")


func test_end_flags_stay_inside_the_round_ends() -> void:
	for scale_flag: Vector2 in [Vector2(30.0, 20.0), Vector2(36.0, 24.0)]:
		var item: Vector2 = Vector2(maxf(44.0, scale_flag.x + 14.0), maxf(44.0, scale_flag.y + 20.0))
		var count: int = I18n.LANGUAGES.size()
		var width: float = LanguagePicker.bar_width(item.x, count, LanguagePicker.BAR_GAP)
		var bar: Rect2 = Rect2(Vector2.ZERO, Vector2(width, item.y + 2.0 * LanguagePicker.BAR_PAD))
		for hc: bool in [false, true]:
			var pill: GlassPillBox = UiStyle.pill_box_for(&"normal", hc, false)
			var inside: PackedVector2Array = pill.shape_points(bar, -pill.edge_width)
			for index: int in [0, count - 1]:
				var origin: Vector2 = Vector2(LanguagePicker.BAR_PAD + float(index) * (item.x + LanguagePicker.BAR_GAP), LanguagePicker.BAR_PAD)
				var ring: Rect2 = LanguagePicker.FlagButton.ring_rect(item)
				ring.position += origin
				var outer: PackedVector2Array = GlassPillBox.rounded_points(ring.grow(LanguagePicker.FlagButton.RING_WIDTH * 0.5), LanguagePicker.FlagButton.RING_RADIUS + LanguagePicker.FlagButton.RING_WIDTH * 0.5)
				for point: Vector2 in outer:
					assert_true(Geometry2D.is_point_in_polygon(point, inside) or _near_outline(point, inside), "flag %d, hc %s: %s inside the bar's edge" % [index, str(hc), str(point)])


func _near_outline(point: Vector2, polygon: PackedVector2Array) -> bool:
	for i: int in polygon.size():
		if Geometry2D.get_closest_point_to_segment(point, polygon[i], polygon[(i + 1) % polygon.size()]).distance_to(point) <= 0.5:
			return true
	return false


func test_open_bar_fits_a_phone_upright() -> void:
	# The title gives the bar the window's width less 16 px (360 -> 344).
	var picker: LanguagePicker = _make(true, 344.0)
	picker.open_row(false)
	var flags: Array[LanguagePicker.FlagButton] = picker.flag_buttons()
	var width: float = LanguagePicker.bar_width(flags[0].custom_minimum_size.x, flags.size(), LanguagePicker.BAR_GAP)
	assert_true(width <= 344.0, "the open bar fits 344 px (%.0f)" % width)
	assert_true(flags[0].custom_minimum_size.x >= 43.5, "flags still 44 wide")


func test_settings_row_and_hud_keep_their_look() -> void:
	var row: LanguagePicker = _make(false)
	assert_null(row.get_node_or_null(^"FlagBar"), "the Settings row has no bar")
	for flag: LanguagePicker.FlagButton in row.flag_buttons():
		assert_false(flag.bar_item, "%s: the Settings row's flag" % flag.code)
	row.free()
	_picker = null
	var hud: LanguagePicker = LanguagePicker.new()
	hud.compact = true
	_add(hud)
	_picker = hud
	assert_true(hud.opener().glass, "the HUD's opener stays a glass pill")
	assert_null(hud.get_node_or_null(^"FlagBar"), "and has no bar")


## The HUD's opener (audit 2026-12-03): its pill is the whole 44 px button,
## the height of the round Settings button beside it, a whole number of
## pixels wide; the title's toggle keeps its inset pill.
func test_hud_opener_pill_is_the_whole_button() -> void:
	var hud: LanguagePicker = LanguagePicker.new()
	hud.compact = true
	_add(hud)
	_picker = hud
	var opener: LanguagePicker.FlagButton = hud.opener()
	assert_true(opener.glass and opener.full_pill, "a glass pill that fills its button")
	var least: Vector2 = opener.custom_minimum_size
	assert_eq(least.y, UiStyle.icon_button_side(), "as tall as a round icon button")
	assert_eq(least.x, ceilf(least.x), "a whole width (%.2f)" % least.x)
	assert_eq(LanguagePicker.FlagButton.pill_rect_in(least, opener.full_pill), Rect2(Vector2.ZERO, least), "the pill is the button")
	hud.free()
	var title: LanguagePicker = _make(true)
	var toggle: LanguagePicker.FlagButton = title.toggle_button()
	assert_false(toggle.full_pill, "the title's toggle keeps its inset pill")
	assert_eq(toggle.custom_minimum_size.x, ceilf(toggle.custom_minimum_size.x), "a whole width too")
	assert_eq(title.toggle_width(false), toggle.custom_minimum_size.x, "toggle_width() says the same")
