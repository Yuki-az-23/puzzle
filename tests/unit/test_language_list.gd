extends "res://tests/test_base.gd"
## The HUD's list of languages (mobile audit design 2026-12-22, faults 191
## and 192): one line per language with its flag and its own name, at least
## 44 px high, the chosen one marked by a check mark and not by colour alone;
## the whole list inside the window with 8 px to spare, lined up with the
## button that opened it, and lower than its content (it scrolls) on a phone
## held sideways. The real popup is checked in test_hud_layout_smoke
## (_test_portrait_popup) and test_language_smoke.

const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const FLAG: Vector2 = Vector2(30.0, 20.0)


func test_the_list_stands_under_its_button() -> void:
	var view: Vector2 = Vector2(402.0, 679.0)
	var button: Rect2 = Rect2(284.0, 10.0, 56.0, 44.0)
	var place: Rect2 = LanguagePicker.popup_rect(button, Vector2(210.0, 344.0), view)
	assert_eq(place.size, Vector2(210.0, 344.0), "whole, with no scroll bar")
	assert_near(place.end.x, button.end.x, "lined up with the button's outer edge", 1.0)
	assert_true(place.position.y >= button.end.y and place.position.y <= button.end.y + 8.0, "right under it (%s)" % place)
	_inside(place, view, "402x679")


func test_the_list_follows_a_mirrored_button() -> void:
	# Hebrew: the flag stands at the left, after Settings.
	var view: Vector2 = Vector2(402.0, 679.0)
	var button: Rect2 = Rect2(62.0, 10.0, 56.0, 44.0)
	var place: Rect2 = LanguagePicker.popup_rect(button, Vector2(210.0, 344.0), view)
	assert_near(place.position.x, button.position.x, "lined up with the button's outer edge", 1.0)
	_inside(place, view, "402x679 mirrored")


func test_the_list_scrolls_on_a_low_window() -> void:
	for view: Vector2 in [Vector2(752.0, 290.0), Vector2(589.0, 280.0), Vector2(863.0, 355.0)] as Array[Vector2]:
		var button: Rect2 = Rect2(view.x - 8.0 - 64.0 - 8.0 - 56.0, 8.0, 56.0, 44.0)
		var place: Rect2 = LanguagePicker.popup_rect(button, Vector2(210.0, 344.0), view)
		assert_eq(place.size.x, 210.0, "%s: as wide as its content" % view)
		assert_true(place.size.y >= 200.0, "%s: several languages in sight (%s)" % [view, place.size.y])
		_inside(place, view, str(view))


## A list that scrolls ends in the middle of a line, so that a finger sees it
## goes on (seen on 863x355: five whole lines, and nothing said that two more
## follow but the thin bar).
func test_a_list_that_scrolls_ends_in_the_middle_of_a_line() -> void:
	var frame: float = 18.0
	var step: float = 46.0
	var content: Vector2 = Vector2(210.0, frame + 7.0 * step - 2.0)
	for tall: float in [280.0, 290.0, 300.0, 325.0, 340.0, 350.0, 355.0, 375.0, 390.0] as Array[float]:
		var view: Vector2 = Vector2(800.0, tall)
		var button: Rect2 = Rect2(660.0, 8.0, 56.0, 44.0)
		var place: Rect2 = LanguagePicker.popup_rect(button, content, view, frame, step)
		_inside(place, view, "%.0f high" % tall)
		if place.size.y >= content.y - 0.5:
			continue
		var lines: float = (place.size.y - frame) / step
		assert_true(lines >= 3.0, "%.0f high: three lines or more (%.2f)" % [tall, lines])
		var part: float = lines - floorf(lines)
		assert_true(part >= 0.3 and part <= 0.75, "%.0f high: ends in the middle of a line (%.2f lines)" % [tall, lines])


## The focus ring is drawn round a line's ground, all of it on the line: the
## list's pane cuts what reaches further.
func test_a_lines_focus_ring_stays_on_the_line() -> void:
	var size: Vector2 = Vector2(190.0, 44.0)
	var ground: Rect2 = LanguagePicker.FlagButton.list_ground(size)
	var reach: float = UiStyle.focus_box().expand_margin
	assert_true(reach > 0.0, "the ring reaches past its box")
	assert_true(Rect2(Vector2.ZERO, size).grow(0.01).encloses(ground.grow(reach)), "%s and %.0f round it in %s" % [ground, reach, size])
	assert_true(ground.size.y >= 32.0, "and leaves a ground to see (%s)" % ground)
	var flag: Rect2 = LanguagePicker.FlagButton.list_places(size, FLAG, "English", 16, false)[&"flag"]
	assert_true(ground.grow(-4.0).encloses(flag), "the flag %s stands clear of the ground's edge %s" % [flag, ground])


func test_the_list_opens_above_a_button_at_the_bottom() -> void:
	var view: Vector2 = Vector2(390.0, 664.0)
	var button: Rect2 = Rect2(310.0, 604.0, 56.0, 44.0)
	var place: Rect2 = LanguagePicker.popup_rect(button, Vector2(210.0, 344.0), view)
	assert_true(place.end.y <= button.position.y, "above it (%s)" % place)
	_inside(place, view, "at the bottom")


func test_a_wide_list_stays_inside_a_narrow_window() -> void:
	var view: Vector2 = Vector2(320.0, 540.0)
	var place: Rect2 = LanguagePicker.popup_rect(Rect2(200.0, 10.0, 56.0, 44.0), Vector2(500.0, 344.0), view)
	_inside(place, view, "320")


func test_the_names_take_the_largest_type_that_fits() -> void:
	var flag: Vector2 = FLAG * 1.5
	assert_eq(LanguagePicker.FlagButton.list_px_for(2000.0, flag, 32), 32, "with room, the text size")
	for room: float in [328.0, 280.0, 220.0] as Array[float]:
		var px: int = LanguagePicker.FlagButton.list_px_for(room, flag, 32)
		assert_true(px >= UiStyle.MIN_TEXT_PX, "%.0f: at least %d px (%d)" % [room, UiStyle.MIN_TEXT_PX, px])
		for code: StringName in I18n.LANGUAGES:
			assert_true(LanguagePicker.FlagButton.list_width(flag, I18n.native_name(code), px) <= room, "%.0f: %s fits in %d px" % [room, code, px])
		if px < 32:
			var fits: bool = true
			for code: StringName in I18n.LANGUAGES:
				fits = fits and LanguagePicker.FlagButton.list_width(flag, I18n.native_name(code), px + 1) <= room
			assert_false(fits, "%.0f: no larger type fits than %d px" % [room, px])
	assert_eq(LanguagePicker.FlagButton.list_px_for(40.0, flag, 32), UiStyle.MIN_TEXT_PX, "never under the floor")


func test_a_row_shows_flag_name_and_mark_apart() -> void:
	for scale: float in [1.0, 1.5] as Array[float]:
		var flag: Vector2 = FLAG * scale
		var px: int = roundi(16.0 * scale)
		for code: StringName in I18n.LANGUAGES:
			var name_text: String = I18n.native_name(code)
			var size: Vector2 = Vector2(LanguagePicker.FlagButton.list_width(flag, name_text, px), 44.0 * scale)
			for mirrored: bool in [false, true] as Array[bool]:
				var row: Dictionary = LanguagePicker.FlagButton.list_places(size, flag, name_text, px, mirrored)
				var label: String = "%s at %s, mirrored %s: %s" % [code, scale, mirrored, row]
				var whole: Rect2 = Rect2(Vector2.ZERO, size).grow(-4.0)
				for id: StringName in [&"flag", &"name", &"mark"] as Array[StringName]:
					assert_true(whole.encloses((row[id] as Rect2).grow(-1.0)), "%s: %s inside the row" % [label, id])
				assert_false((row[&"flag"] as Rect2).intersects(row[&"name"]), label)
				assert_false((row[&"mark"] as Rect2).intersects(row[&"name"]), label)
				assert_true(((row[&"flag"] as Rect2).position.x > (row[&"name"] as Rect2).position.x) == mirrored, "%s: the flag leads" % label)
	assert_true(LanguagePicker.FlagButton.list_text_px() >= UiStyle.MIN_TEXT_PX)


func _inside(place: Rect2, view: Vector2, label: String) -> void:
	assert_true(Rect2(Vector2.ZERO, view).grow(-8.0).encloses(place), "%s: %s keeps 8 px to the window's edges" % [label, place])
