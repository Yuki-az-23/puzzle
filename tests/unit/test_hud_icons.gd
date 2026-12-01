extends "res://tests/test_base.gd"
## HudIcons (src/ui/hud_icons.gd): the HUD's icons drawn in code. Every id
## gives at least one polyline inside its rect, an unknown id gives nothing
## (and no error), the strokes never depend on where the rect is (a rect and
## its twin mirrored across a view give the same picture, never a flipped
## one: arrows that mean time are not mirrored in Hebrew), and attach() makes
## a plain button an icon button that keeps its accessible name.

const HudIcons := preload("res://src/ui/hud_icons.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const RECTS: Array[Rect2] = [Rect2(0.0, 0.0, 24.0, 24.0), Rect2(10.0, 7.0, 40.0, 40.0), Rect2(3.5, 2.0, 26.0, 18.0)]


func test_every_id_draws_inside_its_rect() -> void:
	for id: StringName in HudIcons.IDS:
		for rect: Rect2 in RECTS:
			var lines: Array[PackedVector2Array] = HudIcons.strokes(id, rect)
			assert_true(lines.size() >= 1, "%s gives at least one polyline" % id)
			for line: PackedVector2Array in lines:
				assert_true(line.size() >= 2, "%s: a polyline has two points or more" % id)
				for point: Vector2 in line:
					assert_true(rect.grow(0.01).has_point(point), "%s: %s inside %s" % [id, str(point), str(rect)])


func test_ids_are_the_fourteen() -> void:
	# The thirteen of the simpler start's brief and the board's Notes toggle
	# (spec 15.34 draft, design B.3).
	assert_eq(HudIcons.IDS.size(), 14)
	for id: StringName in [&"menu", &"restart", &"settings", &"hint", &"tutorial", &"rewind", &"to_first", &"rotate", &"remove", &"skip", &"play", &"levels", &"quit", &"notes"]:
		assert_true(HudIcons.IDS.has(id), "%s is an id" % id)


func test_notes_has_strokes() -> void:
	var lines: Array[PackedVector2Array] = HudIcons.strokes(&"notes", Rect2(0.0, 0.0, 40.0, 40.0))
	assert_true(lines.size() >= 2, "notes draws a page and its lines (%d polylines)" % lines.size())


func test_unknown_id_gives_nothing() -> void:
	assert_eq(HudIcons.strokes(&"no_such_icon", Rect2(0.0, 0.0, 24.0, 24.0)).size(), 0)
	assert_eq(HudIcons.strokes(&"", Rect2(0.0, 0.0, 24.0, 24.0)).size(), 0)


func test_mirrored_twin_draws_the_same_picture() -> void:
	# A rect on the left of a 360 px view and its twin mirrored to the right:
	# the twin's strokes are the same strokes moved, never flipped.
	var view_width: float = 360.0
	for id: StringName in HudIcons.IDS:
		var rect: Rect2 = Rect2(12.0, 30.0, 28.0, 28.0)
		var twin: Rect2 = Rect2(view_width - rect.end.x, rect.position.y, rect.size.x, rect.size.y)
		var shift: Vector2 = twin.position - rect.position
		var lines: Array[PackedVector2Array] = HudIcons.strokes(id, rect)
		var twin_lines: Array[PackedVector2Array] = HudIcons.strokes(id, twin)
		assert_eq(twin_lines.size(), lines.size(), "%s: same number of polylines" % id)
		for index: int in mini(lines.size(), twin_lines.size()):
			assert_eq(twin_lines[index].size(), lines[index].size(), "%s: same points" % id)
			for point: int in mini(lines[index].size(), twin_lines[index].size()):
				assert_true(twin_lines[index][point].is_equal_approx(lines[index][point] + shift), "%s: point %d moved, not flipped" % [id, point])


func test_time_arrows_point_their_own_way() -> void:
	# Play and Skip point forward (right), Rewind and To wave 1 back (left),
	# whatever the language's direction.
	var rect: Rect2 = Rect2(0.0, 0.0, 40.0, 40.0)
	assert_true(_tip_x(HudIcons.strokes(&"play", rect)) > rect.get_center().x, "play points right")
	assert_true(_tip_x(HudIcons.strokes(&"skip", rect)) > rect.get_center().x, "skip points right")
	assert_true(_left_x(HudIcons.strokes(&"to_first", rect)) < rect.get_center().x - 8.0, "to wave 1 reaches left")


func test_attach_makes_an_icon_button() -> void:
	var button: Button = Button.new()
	button.text = "Menu"
	button.accessibility_name = "Menu"
	HudIcons.attach(button, &"menu")
	assert_eq(button.text, "", "no word on the button")
	assert_eq(button.accessibility_name, "Menu", "the accessible name stays")
	assert_eq(button.theme_type_variation, UiStyle.BUTTON_ICON)
	assert_eq(HudIcons.icon_of(button), &"menu")
	assert_true(button.has_meta(HudIcons.META), "marked as an icon button")
	assert_eq(button.size_flags_horizontal, Control.SIZE_SHRINK_CENTER)
	assert_true(button.icon == null, "Button.icon is left alone")
	# Attaching again only changes the id (one draw connection).
	HudIcons.attach(button, &"restart")
	assert_eq(HudIcons.icon_of(button), &"restart")
	button.free()


func test_attach_with_word_keeps_the_word_and_takes_it_off() -> void:
	var button: Button = Button.new()
	HudIcons.attach_with_word(button, &"play", "Pulse")
	assert_eq(button.text, "", "the button draws the word itself")
	assert_eq(HudIcons.word_of(button), "Pulse")
	var with_word: float = HudIcons.content_width(button)
	HudIcons.set_word(button, "")
	assert_eq(HudIcons.word_of(button), "")
	assert_true(HudIcons.content_width(button) < with_word, "the icon alone is narrower")
	button.free()


func test_attach_labelled_keeps_one_small_word() -> void:
	var button: Button = Button.new()
	button.accessibility_name = "Levels"
	HudIcons.attach_labelled(button, &"levels", "Levels")
	assert_eq(button.text, "")
	assert_eq(HudIcons.word_of(button), "Levels")
	assert_eq(button.accessibility_name, "Levels")
	assert_eq(HudIcons.icon_of(button), &"levels")
	button.free()


func test_ink_follows_the_state() -> void:
	var button: Button = Button.new()
	HudIcons.attach(button, &"menu")
	button.add_theme_color_override(&"font_color", Color.RED)
	button.add_theme_color_override(&"font_disabled_color", Color.BLUE)
	assert_eq(HudIcons.ink_of(button), Color.RED)
	button.disabled = true
	assert_eq(HudIcons.ink_of(button), Color.BLUE, "disabled ink")
	button.free()


static func _tip_x(lines: Array[PackedVector2Array]) -> float:
	var out: float = -INF
	for line: PackedVector2Array in lines:
		for point: Vector2 in line:
			out = maxf(out, point.x)
	return out


static func _left_x(lines: Array[PackedVector2Array]) -> float:
	var out: float = INF
	for line: PackedVector2Array in lines:
		for point: Vector2 in line:
			out = minf(out, point.x)
	return out
