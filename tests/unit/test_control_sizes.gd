extends "res://tests/test_base.gd"
## The sizes of what a player presses on the board screen (mobile audit
## design 2026-12-22, E1 and E5). The controls have a scale of their own, the
## control scale (BoardLayout, THE CONTROLS GIVE WAY FIRST), so a large font
## scale never pushes one of them off the screen: at control scale 1.0 every
## button is 44 px high whatever the font scale is, and its small word is at
## least 12 px. Pure sizes only; the reach test
## (tests/ui/test_controls_in_reach.gd) checks them on the real screen.

const HudIcons := preload("res://src/ui/hud_icons.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const PulseFace := preload("res://src/ui/pulse_face.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")

## The words under the HUD's round icons, as they are translated.
const WORDS: Array[String] = ["Levels", "Settings", "Hint", "Tutorial", "Restart", "Notes", "To wave 1"]


func after_each() -> void:
	I18n.apply("en")


# --- HudIcons: the low pill ------------------------------------------------

func test_pill_size_follows_the_control_scale_only() -> void:
	assert_eq(HudIcons.pill_size("", 1.0), Vector2(44.0, 44.0), "no word: round, the 44 px target")
	assert_eq(HudIcons.pill_size("", 0.8), Vector2(44.0, 44.0), "never under the target")
	assert_eq(HudIcons.pill_size("", 2.0), Vector2(88.0, 88.0), "it grows with the control scale")
	var word: Vector2 = HudIcons.pill_size("Tutorial", 1.0)
	assert_eq(word.y, 44.0, "a word does not make the button higher")
	assert_true(word.x > 44.0 and word.x < 70.0, "only as wide as the word asks (%s)" % word.x)
	assert_eq(HudIcons.pill_size("I", 1.0).x, 44.0, "never narrower than the target")


func test_pill_words_are_readable_and_inside_the_round_ends() -> void:
	for code: String in ["en", "nl", "he", "ru", "pl", "uk", "rm"]:
		I18n.apply(code)
		for scale: float in [1.0, 1.25, 1.5, 2.0] as Array[float]:
			var px: int = HudIcons.pill_word_px(scale)
			assert_true(px >= UiStyle.MIN_TEXT_PX, "%s: %d px" % [scale, px])
			for english: String in WORDS:
				var word: String = I18n.t(english)
				var size: Vector2 = HudIcons.pill_size(word, scale)
				var place: Rect2 = HudIcons.pill_word_rect(word, scale, size)
				# The word's box from its capitals' top to its baseline, and
				# the round ends of the pill at that height.
				for y: float in [place.position.y, place.end.y] as Array[float]:
					var from_middle: float = absf(y - size.y * 0.5)
					var radius: float = size.y * 0.5
					var inset: float = radius - sqrt(maxf(0.0, radius * radius - from_middle * from_middle))
					assert_true(place.position.x >= inset + 1.0 and place.end.x <= size.x - inset - 1.0,
						"%s '%s' at %s: the word %s stays inside the pill's round ends (%s)" % [code, word, scale, place, inset])


func test_pill_icon_and_word_do_not_touch() -> void:
	for scale: float in [1.0, 1.5, 2.0] as Array[float]:
		for id: StringName in [&"menu", &"settings", &"hint", &"tutorial", &"restart", &"notes", &"to_first"] as Array[StringName]:
			var size: Vector2 = HudIcons.pill_size("Tutorial", scale)
			var icon: Rect2 = HudIcons.pill_icon_rect(size, true)
			var ink: Rect2 = HudIcons.ink_box(id, icon).grow(HudIcons.stroke_width(icon.size.x) * 0.5)
			var word: Rect2 = HudIcons.pill_word_rect("Tutorial", scale, size)
			assert_true(ink.position.y >= 2.0, "%s at %s: the icon is inside the pill (%s)" % [id, scale, ink])
			assert_true(word.position.y - ink.end.y >= 1.5, "%s at %s: a clear line between icon and word (%s, %s)" % [id, scale, ink, word])


func test_word_is_a_child_that_changes_nothing_when_it_hides() -> void:
	# The hint's pips take the word's place under the bulb (area H): the
	# button keeps its size and the icon its place while the word is hidden.
	var button: Button = Button.new()
	button.accessibility_name = "Hint"
	HudIcons.attach_labelled(button, &"hint", "Hint", 1.0)
	assert_eq(button.text, "")
	assert_eq(button.accessibility_name, "Hint", "the accessible name stays")
	assert_eq(button.theme_type_variation, UiStyle.BUTTON_ICON, "a HUD pill keeps the round button's look")
	var word: Control = button.get_node_or_null("IconWord") as Control
	assert_true(word != null and word.visible, "the word is a child named IconWord")
	if word == null:
		button.free()
		return
	assert_false(word is Label, "not a label: the page's screen reader layer would read it twice")
	assert_eq(word.mouse_filter, Control.MOUSE_FILTER_IGNORE, "the whole pill stays the target")
	var size: Vector2 = button.custom_minimum_size
	var icon: Rect2 = HudIcons.icon_rect(button)
	word.visible = false
	assert_eq(button.custom_minimum_size, size)
	assert_eq(HudIcons.icon_rect(button), icon)
	HudIcons.set_pill(button, "Hint", 1.0)
	assert_false(word.visible, "HudIcons never shows a word that its user hid")
	button.free()


func test_set_pill_changes_word_and_scale() -> void:
	var button: Button = Button.new()
	HudIcons.attach(button, &"restart", 1.0)
	assert_true(HudIcons.is_icon_only(button), "round")
	assert_eq(button.custom_minimum_size, Vector2(44.0, 44.0))
	HudIcons.set_pill(button, "Restart", 1.0)
	assert_eq(HudIcons.word_of(button), "Restart")
	assert_false(HudIcons.is_icon_only(button))
	assert_eq(button.custom_minimum_size, HudIcons.pill_size("Restart", 1.0))
	HudIcons.set_pill(button, "", 1.5)
	assert_true(HudIcons.is_icon_only(button), "no word: round again")
	assert_eq(HudIcons.word_of(button), "")
	assert_eq(button.custom_minimum_size, Vector2(66.0, 66.0))
	assert_eq(button.find_children("IconWord*", "", false, false).size(), 1, "one word child, however often it changes")
	button.free()


func test_the_round_box_never_forces_a_larger_button() -> void:
	# The box's own least size stays the target, so a button held back at
	# control scale 1.0 is 44 px at every font scale.
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"] as Array[StringName]:
		assert_eq(UiStyle.icon_button_box(state).get_minimum_size(), Vector2(44.0, 44.0), "%s" % state)


# --- the operator tiles ----------------------------------------------------

func test_tiles_fit_their_room_and_stay_a_finger_wide() -> void:
	for count: int in [1, 2, 3, 4] as Array[int]:
		for scale: float in [0.8, 1.0, 1.25, 1.5, 2.0] as Array[float]:
			# 186: a sideways wing; 212: a 360 px phone beside Pulse.
			for room: float in [186.0, 200.0, 212.0, 236.0, 248.0, 340.0] as Array[float]:
				var row: Dictionary = OperatorTray.row_for(count, scale, room)
				var tile: Vector2 = row[&"tile"]
				var gap: float = row[&"gap"]
				var label: String = "%d tiles at %s in %s px: %s, gap %s" % [count, scale, room, tile, gap]
				assert_true(tile.x >= 44.0 and tile.y >= 44.0, label + ": a finger's target")
				assert_true(float(count) * tile.x + float(count - 1) * gap <= room + 0.001, label + ": inside the room")
				assert_true(gap >= 3.0, label + ": the tiles stay apart")
				assert_eq(row[&"size"], Vector2(float(count) * tile.x + float(count - 1) * gap, tile.y), label)


func test_tiles_keep_their_size_where_there_is_room() -> void:
	# Font scale 1.0, a 402 px phone: the tiles of today.
	var row: Dictionary = OperatorTray.row_for(4, 1.0, 278.0)
	assert_eq(row[&"tile"], Vector2(56.0, 66.0))
	assert_eq(row[&"gap"], 8.0)
	assert_eq(OperatorTray.row_for(4, 1.0, INF, 48.0)[&"tile"], Vector2(56.0, 48.0), "a height that is asked for")
	assert_true((OperatorTray.row_for(2, 1.5)[&"tile"] as Vector2).x > 56.0, "larger with a larger control scale")


func test_tile_face_shows_sign_count_and_key() -> void:
	for area: Vector2 in [Vector2(44.0, 48.0), Vector2(44.0, 56.0), Vector2(44.0, 66.0), Vector2(53.0, 63.0), Vector2(56.0, 48.0), Vector2(56.0, 56.0), Vector2(56.0, 66.0), Vector2(78.0, 88.0)] as Array[Vector2]:
		for count_px: int in [15, 23, 30] as Array[int]:
			for key: String in ["", "1"] as Array[String]:
				var face: Dictionary = OperatorTray.face(area, "x4", count_px, key, 12)
				var label: String = "%s, count %d px, key '%s'" % [area, count_px, key]
				var whole: Rect2 = Rect2(Vector2.ZERO, area).grow(-1.0)
				var pill: Rect2 = OperatorView.pill_box(face[&"tile"], Vector2i.ZERO)
				assert_true(pill.size.y >= 24.0, "%s: the sign is large enough to read (%s)" % [label, pill])
				assert_true(whole.encloses(pill), "%s: the pill %s is inside the tile" % [label, pill])
				var count: Rect2 = face[&"count"]
				assert_true(int(face[&"count_px"]) >= UiStyle.MIN_TEXT_PX and int(face[&"count_px"]) <= count_px, "%s: count %s px" % [label, face[&"count_px"]])
				assert_true(whole.encloses(count), "%s: the count %s is inside the tile" % [label, count])
				# The digits themselves: from their top to the baseline.
				var digits: float = float(face[&"count_px"]) * 0.72
				var ink: Rect2 = Rect2(count.position.x, count.position.y + UiStyle.font(UiStyle.WEIGHT_REGULAR).get_ascent(int(face[&"count_px"])) - digits, count.size.x, digits)
				assert_false(pill.grow(-0.5).intersects(ink), "%s: pill %s and count %s apart" % [label, pill, ink])
				var cap: Rect2 = face[&"cap"]
				if key.is_empty():
					assert_eq(cap, Rect2(), "%s: no key, no cap" % label)
				elif cap.has_area():
					assert_true(whole.encloses(cap), "%s: the cap %s is inside the tile" % [label, cap])
					assert_false(cap.grow(-0.5).intersects(count), "%s: cap %s and count %s apart" % [label, cap, count])


func test_tile_face_of_today_at_font_scale_one() -> void:
	# 56 x 66 with a 15 px count: the sign over the count, 39 px.
	var face: Dictionary = OperatorTray.face(Vector2(56.0, 66.0), "x4", 15, "", 12)
	assert_false(face[&"beside"])
	assert_eq((face[&"tile"] as Rect2).size, Vector2(39.0, 39.0))
	assert_eq(int(face[&"count_px"]), 15)
	# The sideways phone's 44 x 48: the count beside the sign.
	assert_true(OperatorTray.face(Vector2(44.0, 48.0), "x4", 15, "", 12)[&"beside"])


## A tile that is taller than wide reads as a sign with its count under it at
## every font scale; the count beside the sign is for the low tiles only.
func test_an_upright_tile_keeps_its_count_under_the_sign() -> void:
	for area: Vector2 in [Vector2(44.0, 66.0), Vector2(53.0, 63.0), Vector2(56.0, 66.0), Vector2(67.0, 77.0), Vector2(78.0, 88.0)] as Array[Vector2]:
		for count_px: int in [15, 19, 23, 30] as Array[int]:
			for text: String in ["x1", "x12"] as Array[String]:
				var face: Dictionary = OperatorTray.face(area, text, count_px, "", 12)
				var label: String = "%s, %s in %d px" % [area, text, count_px]
				assert_false(face[&"beside"], label)
				assert_true((face[&"tile"] as Rect2).size.x >= OperatorTray.SIGN_LEAST, "%s: the sign %s" % [label, face[&"tile"]])
				assert_true(int(face[&"count_px"]) >= mini(count_px, 15), "%s: the count %d px" % [label, face[&"count_px"]])
				assert_eq((face[&"tile"] as Rect2).get_center().x, area.x * 0.5, label + ": on the tile's axis")


## One tray, one face: every tile draws its count at the same place and in the
## same type, whatever the number, and a sign beside its count keeps off the
## tile's edge.
func test_the_tiles_of_one_tray_share_one_face() -> void:
	for area: Vector2 in [Vector2(44.0, 48.0), Vector2(54.0, 58.0), Vector2(56.0, 56.0), Vector2(56.0, 58.0), Vector2(56.0, 66.0)] as Array[Vector2]:
		for count_px: int in [12, 15, 23, 30] as Array[int]:
			# The largest stock of the 64 levels is under ten.
			var texts: Array[String] = ["x1", "x2", "x9", "x0"]
			var style: Dictionary = OperatorTray.tray_style(area, texts, count_px, ["", "", "", ""] as Array[String], 12)
			var signs: Dictionary = {}
			for text: String in texts:
				var face: Dictionary = OperatorTray.face(area, text, count_px, "", 12, style)
				var label: String = "%s, %s in %d px (%s)" % [area, text, count_px, style]
				assert_eq(face[&"beside"], style[&"beside"], label)
				signs[face[&"tile"]] = true
				assert_eq(int(face[&"count_px"]), int(style[&"count_px"]), label + ": one type")
				var sign: Rect2 = face[&"tile"]
				assert_true(sign.size.x >= OperatorTray.SIGN_LEAST - 0.5, "%s: the sign %s" % [label, sign])
				var pill_w: float = sign.size.x * OperatorView.PILL_WIDTH
				var off: float = 4.5 if area.x >= 48.0 else 2.5
				assert_true(sign.get_center().x - pill_w * 0.5 >= off and (face[&"count"] as Rect2).end.x <= area.x - off, "%s: off the edges (sign %s, count %s)" % [label, sign, face[&"count"]])
			assert_eq(signs.size(), 1, "%s in %d px: the signs at one place, in one size: %s" % [area, count_px, signs.keys()])


## The chosen piece has a line round its pill (OperatorView.outline_points()):
## it keeps off the count, off the key and inside the tile.
func test_the_line_round_the_chosen_piece_touches_nothing() -> void:
	for area: Vector2 in [Vector2(44.0, 48.0), Vector2(48.0, 48.0), Vector2(53.0, 63.0), Vector2(54.0, 58.0), Vector2(56.0, 48.0), Vector2(56.0, 56.0), Vector2(56.0, 66.0), Vector2(78.0, 88.0)] as Array[Vector2]:
		for count_px: int in [12, 15, 23, 30] as Array[int]:
			for key: String in ["", "1"] as Array[String]:
				for text: String in ["x1", "x4", "x9"] as Array[String]:
					var face: Dictionary = OperatorTray.face(area, text, count_px, key, 12)
					var label: String = "%s, %s in %d px, key '%s'" % [area, text, count_px, key]
					var tile: Rect2 = face[&"tile"]
					var line: Rect2 = OperatorView.pill_box(tile, Vector2i.ZERO).grow(OperatorView.edge_width(tile.size.x, true) * 0.5)
					assert_true(Rect2(Vector2.ZERO, area).encloses(line), "%s: the line %s is inside the tile" % [label, line])
					var px: int = int(face[&"count_px"])
					var count: Rect2 = face[&"count"]
					var digits: Rect2 = Rect2(count.position.x, count.position.y + UiStyle.font(UiStyle.WEIGHT_REGULAR).get_ascent(px) - float(px) * 0.72, count.size.x, float(px) * 0.72)
					assert_false(line.grow(1.0).intersects(digits), "%s: the line %s keeps off the count %s" % [label, line, digits])
					if (face[&"cap"] as Rect2).has_area():
						# Clear to the eye: with less, the white line, the white
						# outline and the white cap of high contrast run into one.
						assert_false(line.grow(1.4).intersects(face[&"cap"] as Rect2), "%s: the line %s keeps off the key %s" % [label, line, face[&"cap"]])
						assert_true(Rect2(Vector2.ZERO, area).grow(-(UiStyle.BORDER_CONTROL + 0.9)).encloses(line), "%s: the line %s is clear of the outline" % [label, line])


## THE KEY GIVES WAY (OperatorTray): the piece is what the player picks, its
## key a hint. The piece keeps SIGN_LEAST in every tile; a cap is no longer
## than three quarters of the pill, 12 px letters at the least, 3 px clear of
## the tile's outline (2 px at its heaviest) as the pill is; where that
## cannot be, the tile looks as one with no key.
func test_the_key_gives_way_to_the_piece() -> void:
	var with_cap: int = 0
	for area: Vector2 in [Vector2(44.0, 48.0), Vector2(44.0, 66.0), Vector2(44.0, 88.0), Vector2(48.0, 58.0), Vector2(53.0, 63.0), Vector2(56.0, 48.0), Vector2(56.0, 56.0), Vector2(56.0, 66.0), Vector2(67.0, 77.0), Vector2(78.0, 64.0), Vector2(78.0, 88.0)] as Array[Vector2]:
		for scale: float in [1.0, 1.5, 2.0] as Array[float]:
			var count_px: int = roundi(15.0 * scale)
			var key_px: int = maxi(12, roundi(10.0 * scale))
			var texts: Array[String] = ["x1", "x4"]
			var bare: Dictionary = OperatorTray.face(area, "x4", count_px, "", key_px, OperatorTray.tray_style(area, texts, count_px, ["", ""] as Array[String], key_px))
			var style: Dictionary = OperatorTray.tray_style(area, texts, count_px, ["1", "2"] as Array[String], key_px)
			var face: Dictionary = OperatorTray.face(area, "x4", count_px, "1", key_px, style)
			var label: String = "%s at font scale %s" % [area, scale]
			var pill: Rect2 = OperatorView.pill_box(face[&"tile"], Vector2i.ZERO)
			var cap: Rect2 = face[&"cap"]
			assert_true((face[&"tile"] as Rect2).size.x >= OperatorTray.SIGN_LEAST - 0.5, "%s: the piece keeps its size (%s)" % [label, pill])
			if not cap.has_area():
				assert_eq(face[&"tile"], bare[&"tile"], label + ": without its key the tile looks as on a touch phone")
				assert_eq(face[&"count"], bare[&"count"], label + ": and its count")
				continue
			with_cap += 1
			var clear: Rect2 = Rect2(Vector2.ZERO, area).grow(-4.99)
			assert_true(clear.encloses(cap), "%s: the cap %s is clear of the outline" % [label, cap])
			assert_true(clear.encloses(pill), "%s: the pill %s is clear of the outline" % [label, pill])
			assert_true(cap.size.y <= pill.size.y * 0.75 + 0.01, "%s: the cap %s is smaller than the pill %s" % [label, cap, pill])
			assert_true(cap.size.y >= 21.0, "%s: the cap's letter is 12 px at the least (%s)" % [label, cap])
			assert_false(cap.intersects(pill) or cap.intersects(face[&"count"] as Rect2), label + ": the parts are apart")
	assert_true(with_cap >= 18, "tiles from 56 px on keep their key (%d)" % with_cap)
	# The tile of a desktop window keeps its key at every font scale.
	for scale: float in [1.0, 1.5, 2.0] as Array[float]:
		assert_true((OperatorTray.face(Vector2(56.0, 66.0), "x3", roundi(15.0 * scale), "1", maxi(12, roundi(10.0 * scale)))[&"cap"] as Rect2).has_area(), "56 x 66 at %s" % scale)


## A key with a long name has no cap where it does not fit, and takes no
## other tile's cap away.
func test_a_long_key_costs_only_its_own_cap() -> void:
	var area: Vector2 = Vector2(56.0, 66.0)
	var style: Dictionary = OperatorTray.tray_style(area, ["x1", "x1"] as Array[String], 15, ["Space", "2"] as Array[String], 12)
	var long: Dictionary = OperatorTray.face(area, "x1", 15, "Space", 12, style)
	var short: Dictionary = OperatorTray.face(area, "x1", 15, "2", 12, style)
	assert_false((long[&"cap"] as Rect2).has_area(), "no cap for the long key (%s)" % long[&"cap"])
	assert_true((short[&"cap"] as Rect2).has_area(), "the other tile keeps its cap")
	assert_eq(long[&"tile"], short[&"tile"], "the signs stand at one place")
	assert_true((long[&"tile"] as Rect2).size.x >= OperatorTray.SIGN_LEAST - 0.5, "and keep their size")


# --- Rewind and To wave 1 --------------------------------------------------

func test_rewind_buttons_follow_the_control_scale() -> void:
	for code: String in ["en", "nl", "he", "ru", "pl", "uk", "rm"]:
		I18n.apply(code)
		var small: Vector2 = RewindControl.size_at(1.0)
		assert_eq(small.y, HudIcons.pill_side(1.0), "%s: as high as the round buttons" % code)
		assert_true(small.x >= 44.0 and small.x <= 112.0, "%s: no wider than its word asks (%s)" % [code, small.x])
		assert_true(RewindControl.size_at(1.5).y >= 66.0 and RewindControl.size_at(1.5).x > small.x, "%s: larger at a larger scale" % code)
	I18n.apply("en")
	var control: RewindControl = RewindControl.new()
	control.set_controls(1.0, true)
	assert_eq(control.rewind_button.custom_minimum_size, RewindControl.size_at(1.0))
	assert_eq(HudIcons.word_of(control.first_button), "To wave 1", "the word under the icon")
	assert_eq(control.first_button.accessibility_name, "To wave 1")
	assert_eq(control.first_button.custom_minimum_size, HudIcons.pill_size("To wave 1", 1.0))
	control.set_controls(1.0, false)
	assert_eq(HudIcons.word_of(control.first_button), "", "no word where there is no room")
	assert_eq(control.first_button.custom_minimum_size, Vector2(44.0, 44.0))
	assert_eq(control.first_button.accessibility_name, "To wave 1", "its name stays")
	control.set_controls(1.0, false, 6)
	assert_eq(control.get_theme_constant(&"separation"), 6, "the row's gap between the two")
	control.free()


## Rewind stands in a row of low pills with a word: it is one of them, with
## the same room beside its word and the same round ends.
func test_rewind_is_a_pill_like_its_neighbours() -> void:
	for scale: float in [1.0, 1.5, 2.0] as Array[float]:
		var size: Vector2 = RewindControl.size_at(scale)
		var word: float = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD).get_string_size("Rewind", HORIZONTAL_ALIGNMENT_LEFT, -1.0, HudIcons.pill_word_px(scale)).x
		assert_true(size.x - word <= 2.0 * HudIcons.PILL_WORD_PAD + 1.0, "at %s: %s px for a word of %s" % [scale, size.x, word])
		var control: RewindControl = RewindControl.new()
		control.set_controls(scale, true)
		var box: StyleBox = control.rewind_button.get_theme_stylebox(&"normal")
		assert_near(float(box.call(&"corner_radius", Rect2(Vector2.ZERO, size))), size.y * 0.5, "at %s: round ends" % scale)
		control.free()


## Where a row has no room for the word on Rewind either, it is a round
## button like its neighbours: its icon over the pips, and under them the bar
## of the hold, all inside the round shape and apart. Its name stays.
func test_rewind_without_its_word() -> void:
	for scale: float in [0.8, 1.0, 1.25, 1.5, 2.0] as Array[float]:
		var size: Vector2 = RewindControl.size_at(scale, false)
		assert_eq(size, HudIcons.pill_size("", scale), "at %s: the round buttons' size" % scale)
		var places: Dictionary = RewindControl.bare_places(scale)
		var middle: Vector2 = size * 0.5
		for id: StringName in [&"icon", &"pips", &"bar"] as Array[StringName]:
			var place: Rect2 = places[id]
			for corner: Vector2 in [place.position, place.end, Vector2(place.position.x, place.end.y), Vector2(place.end.x, place.position.y)] as Array[Vector2]:
				assert_true(corner.distance_to(middle) <= size.x * 0.5 - 1.0, "at %s: %s %s inside the round shape" % [scale, id, place])
		assert_true((places[&"icon"] as Rect2).size.x >= 18.0, "at %s: the icon can be read (%s)" % [scale, places[&"icon"]])
		assert_true((places[&"icon"] as Rect2).end.y + 2.0 <= (places[&"pips"] as Rect2).position.y, "at %s: the pips under the icon" % scale)
		assert_true((places[&"pips"] as Rect2).end.y + 1.0 <= (places[&"bar"] as Rect2).position.y, "at %s: the bar under the pips" % scale)
		assert_true((places[&"bar"] as Rect2).size.x >= 20.0, "at %s: the bar is long enough to see it fill (%s)" % [scale, places[&"bar"]])
	var control: RewindControl = RewindControl.new()
	control.set_controls(1.0, false, 8, false)
	assert_eq(control.rewind_button.custom_minimum_size, Vector2(44.0, 44.0))
	assert_eq(control.rewind_button.accessibility_name, "Rewind", "its name stays")
	var box: StyleBox = control.rewind_button.get_theme_stylebox(&"normal")
	assert_near(float(box.call(&"corner_radius", Rect2(Vector2.ZERO, Vector2(44.0, 44.0)))), 22.0, "round")
	control.set_controls(1.0, false, 8, true)
	assert_eq(control.rewind_button.custom_minimum_size, RewindControl.size_at(1.0), "the word comes back")
	control.free()


# --- the flag and Pulse ----------------------------------------------------

func test_flag_button_is_as_high_as_settings() -> void:
	for scale: float in [1.0, 1.25, 1.5, 2.0] as Array[float]:
		var size: Vector2 = LanguagePicker.opener_size(scale)
		assert_eq(size.y, HudIcons.pill_side(scale), "at %s" % scale)
		assert_true(size.x >= size.y or size.x >= 56.0, "wide enough for the flag and its chevron (%s)" % size)
	assert_eq(LanguagePicker.opener_size(1.0), Vector2(58.0, 44.0), "the size it had at font scale 1.0")


func test_pulse_face_at_a_control_scale() -> void:
	# The countdown line under Pulse's word: at control scale 1.0 it is the
	# size of font scale 1.0 whatever the font scale, never under 12 px.
	assert_eq(PulseFace.time_px(1.0), 12)
	assert_eq(PulseFace.time_px(1.5), 18)
	var small: Vector2 = PulseFace.time_size(1.0)
	var large: Vector2 = PulseFace.time_size(2.0)
	assert_true(large.x > small.x * 1.8 and large.y > small.y * 1.8, "it grows with the scale (%s, %s)" % [small, large])
	# Word and time line, in the 52 px that a phone held sideways leaves.
	for code: String in ["en", "nl", "he", "ru", "pl", "uk", "rm"]:
		I18n.apply(code)
		for word: String in ["Pulse", "Skip"]:
			var need: Vector2 = PulseFace.pulse_size(I18n.t(word), 1.0)
			assert_true(need.y <= 52.0, "%s '%s': %s high" % [code, word, need.y])
			assert_true(need.x <= 186.0, "%s '%s': %s wide" % [code, word, need.x])
