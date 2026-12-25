extends RefCounted
## What the HUD's open list of languages must be on the screen (mobile audit
## design 2026-12-22, faults 191 and 192), shared by the smoke tests that open
## it (test_hud_layout_smoke, test_language_smoke).
##
##     const LanguageListChecks := preload("res://tests/ui/language_list_checks.gd")
##     picker.open_popup()   # then a few frames
##     var wrong: PackedStringArray = LanguageListChecks.problems(picker, view)
##
## problems() is empty when the list stands inside the window with 8 px to
## spare, lined up with its button; every language has a line of its own at
## least 44 px high with its flag and its whole name in 12 px or more; the
## chosen one is marked; and the lines are really in sight: all of them, or
## the list takes the room beside its button (less than a line apart) and
## scrolls, with three lines or more to be seen, the chosen one among them,
## and a line seen in part at an edge, which shows that the list goes on.

const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const EDGE: float = 8.0


static func problems(picker: Control, view: Vector2) -> PackedStringArray:
	var wrong: PackedStringArray = PackedStringArray()
	var popup: Window = picker.find_child("LanguagePopup", true, false) as Window
	var scroll: ScrollContainer = popup.find_child("Scroll", true, false) as ScrollContainer if popup != null else null
	if popup == null or not popup.visible or scroll == null:
		return PackedStringArray(["no open list"])
	var rect: Rect2 = Rect2(Vector2(popup.position), Vector2(popup.size))
	var button: Rect2 = (picker.call(&"opener") as Control).get_global_rect()
	if not Rect2(Vector2.ZERO, view).grow(0.5 - EDGE).encloses(rect):
		wrong.append("%s keeps no 8 px to the edges of %s" % [rect, view])
	if rect.intersects(button.grow(-0.5)):
		wrong.append("%s covers its button %s" % [rect, button])
	# Its outer edge on the button's, unless the window is too narrow for it.
	if button.get_center().x < view.x * 0.5:
		if absf(rect.position.x - button.position.x) > 1.5 and rect.end.x < view.x - EDGE - 1.5:
			wrong.append("%s not lined up with %s" % [rect, button])
	elif absf(rect.end.x - button.end.x) > 1.5 and rect.position.x > EDGE + 1.5:
		wrong.append("%s not lined up with %s" % [rect, button])
	var flags: Array = picker.call(&"flag_buttons")
	if flags.size() != I18n.LANGUAGES.size():
		wrong.append("%d lines" % flags.size())
	var pane: Rect2 = scroll.get_global_rect()
	var in_sight: int = 0
	var in_part: int = 0
	var chosen: int = 0
	for flag: LanguagePicker.FlagButton in flags:
		var line: Rect2 = flag.get_global_rect()
		var whole: bool = pane.grow(0.5).encloses(line)
		in_sight += 1 if whole else 0
		var seen: float = pane.intersection(line).size.y
		in_part += 1 if seen >= 10.0 and line.size.y - seen >= 10.0 else 0
		if line.size.y < 44.0 - 0.5 or line.size.x < 44.0 - 0.5:
			wrong.append("%s is %s" % [flag.name, line.size])
		if line.position.x < pane.position.x - 0.5 or line.end.x > pane.end.x + 0.5:
			wrong.append("%s %s sticks out of %s" % [flag.name, line, pane])
		if flag.is_layout_rtl() != I18n.is_rtl():
			wrong.append("%s does not follow the language's direction" % flag.name)
		if flag.label != I18n.native_name(flag.code):
			wrong.append("%s says '%s'" % [flag.name, flag.label])
		var px: int = flag.list_px()
		if px < UiStyle.MIN_TEXT_PX or LanguagePicker.FlagButton.list_width(flag.flag_size, flag.label, px) > line.size.x + 0.5:
			wrong.append("%s: its name in %d px has no room in %.0f" % [flag.name, px, line.size.x])
		if flag.active:
			chosen += 1
			if not whole:
				wrong.append("the chosen %s is out of sight (%s in %s)" % [flag.name, line, pane])
	if chosen != 1:
		wrong.append("%d lines are marked as chosen" % chosen)
	if in_sight < flags.size():
		var room: float = maxf(view.y - EDGE - button.end.y, button.position.y - EDGE)
		if in_sight < 3 or rect.size.y < room - (flags[0] as Control).size.y:
			wrong.append("only %d of %d languages in sight (%s, room %.0f)" % [in_sight, flags.size(), rect, room])
		if in_part == 0:
			wrong.append("nothing shows that the list goes on (%d of %d lines in sight, none in part)" % [in_sight, flags.size()])
	return wrong
