extends RefCounted
## The shared checks of the menu screens in the sideways phone form (spec
## 15.35, amended 2026-12-03: on a phone held sideways the splash, the
## title, level select, Settings and the result screen are laid out at the
## phone's own size, like the board, not on the shrunk 960x540 landscape
## base). Used by the sideways passes of test_menus_smoke,
## test_settings_tabs_smoke, test_result_tabs_smoke and test_splash_smoke.
##
##     const SidewaysMenus := preload("res://tests/ui/sideways_menus.gd")
##     SidewaysMenus.begin_touch()            # a touch phone (KeyHints)
##     root.size = SidewaysMenus.SIZES[0]     # Main flips to FORM_SIDEWAYS
##     ...navigate, set the font scale...
##     for problem: String in SidewaysMenus.problems(screen, root.get_visible_rect(),
##             &"settings", "settings_display", 2.0, [back_button, footer]):
##         fail(problem)
##     SidewaysMenus.end_touch()              # and put the window back
##
## problems() lists, as readable lines (empty = all good):
##   - the key hints are shown (a key press brings them back: call
##     begin_touch() again after a key walk);
##   - the form is not UiStyle.FORM_SIDEWAYS, or the window is not laid out
##     at the phone's own size (content_scale_size of the window, given as
##     `base`, against UiStyle.content_base_size() of the sideways form);
##   - every region of screens/shots.gd's layout measurer
##     (Shots.measure_screen(): nothing outside the window or its parent,
##     no squeezed control, no scroll that may not scroll, no cut or
##     collapsed text or button) short by more than 0.5 px;
##   - a visible button (BaseButton) less than 44 px high or wide;
##   - a visible Label or Button text under 12 px (UiStyle.MIN_TEXT_PX);
##   - a control of `must_show` (Back, a footer, Continue) not visible or
##     not wholly inside the window.
## Two checks the measurer cannot make, because a layout can keep every
## rule above and still fail a player (owner, 2026-12-04):
##   - row_problems(screen, kind): the part that scrolls under a fixed
##     header shows at least ONE FULL ROW: level select's world list a
##     whole card row (a card and its focus ring's room above and below),
##     Settings' page the open tab's first row whole. A fixed header that
##     leaves less has failed;
##   - outcome_problems(screen): on the result screen of a win, the stars
##     and the score are wholly inside the outcome column as it shows on
##     entry (OutcomeScroll at its top), not below its fold.
## The sizes are design C.4's sideways phones that the task names; the
## smaller ones are below SIDEWAYS_MIN_H (280) and are laid out at 280 high,
## scaled down.

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const Shots := preload("res://screens/shots.gd")

## The sideways phones of every pass, in window points.
const SIZES: Array[Vector2i] = [Vector2i(568, 270), Vector2i(667, 325), Vector2i(752, 290), Vector2i(844, 390), Vector2i(870, 350)]
## The font scales of every pass.
const SCALES: Array[float] = [1.0, 2.0]
## The size of the Hebrew pass (en and he).
const HEBREW_SIZE: Vector2i = Vector2i(844, 390)
## Slack of the measurer rows, px.
const SLACK: float = 0.5


## A touch phone with no key pressed (KeyHints), so a short window is the
## sideways form.
static func begin_touch() -> void:
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()


## Puts KeyHints back (call after the window is landscape again).
static func end_touch() -> void:
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()


## The problems of `screen` (kind and shot name as screens/shots.gd names
## them) in `view` at font scale `scale`; `window` is the window's size in
## points and `base` its content_scale_size (see the header).
static func problems(screen: Control, view: Rect2, kind: StringName, shot: String, scale: float,
		must_show: Array[Control], window: Vector2i, base: Vector2i) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if screen == null:
		out.append("no screen")
		return out
	if (KeyHints.shared() as KeyHints).visible():
		out.append("the key hints are shown, not a touch phone with no key pressed")
	if UiStyle.form() != UiStyle.FORM_SIDEWAYS:
		out.append("the form is %s, not sideways" % UiStyle.form())
	var wanted: Vector2i = UiStyle.content_base_size(Vector2(window), 1.0, UiStyle.FORM_SIDEWAYS)
	if base != wanted:
		out.append("laid out at %s, not at the phone's own size %s" % [base, wanted])
	for row: Dictionary in Shots.measure_screen(screen, view, kind, shot, scale, false):
		if float(row.get("short_by", 0.0)) > SLACK:
			out.append("measurer: %s short by %.0f (%s)" % [row.get("region", ""), float(row["short_by"]), row.get("detail", "")])
	_walk(screen, out)
	for control: Control in must_show:
		if control == null or not control.is_visible_in_tree():
			out.append("%s is not shown" % (control.name if control != null else "a control"))
			continue
		var rect: Rect2 = control.get_global_rect()
		if not view.grow(SLACK).encloses(rect):
			out.append("%s at %s is not inside the window %s" % [control.name, rect, view])
	return out


## The scrolled part of `screen` (kind &"level_select" or &"settings")
## against one full row (see the header). Empty = all good.
static func row_problems(screen: Control, kind: StringName) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if screen == null:
		out.append("no screen")
		return out
	var scroll: ScrollContainer = screen.find_child("Scroll", true, false) as ScrollContainer
	if scroll == null or not scroll.is_visible_in_tree():
		out.append("no visible Scroll")
		return out
	var view: float = scroll.size.y
	var need: float = 0.0
	var what: String = ""
	if kind == &"level_select":
		var ring: float = float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST + UiStyle.FOCUS_GAP + 1)
		var card: Control = screen.find_child("Level_01", true, false) as Control
		if card == null:
			out.append("no card Level_01")
			return out
		need = card.size.y + 2.0 * ring
		what = "a card row (%.0f px card)" % card.size.y
	elif kind == &"settings":
		var pages: Node = scroll.find_child("Pages", true, false)
		var first: Control = null
		if pages != null:
			for page: Node in pages.get_children():
				if first != null or not (page is VBoxContainer) or not (page as Control).visible or not String(page.name).ends_with("Section"):
					continue
				for row: Node in page.get_children():
					if row is PanelContainer and (row as Control).visible:
						first = row as Control
						break
		if first == null:
			out.append("no settings row on the open page")
			return out
		need = first.size.y
		what = "the open tab's first row %s (%.0f px)" % [first.name, first.size.y]
	else:
		return out
	if view + SLACK < need:
		out.append("one full row: the list shows %.0f px, %s needs %.0f" % [view, what, need])
	return out


## A win's stars and score inside the outcome column on entry (see the
## header). Empty = all good (also on a failure, which has no stars).
static func outcome_problems(screen: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if screen == null:
		out.append("no screen")
		return out
	var column: ScrollContainer = screen.find_child("OutcomeScroll", true, false) as ScrollContainer
	var stars: Control = screen.find_child("Stars", true, false) as Control
	if column == null or stars == null:
		return out
	var shown: Rect2 = column.get_global_rect().grow(SLACK)
	if column.scroll_vertical != 0:
		out.append("the outcome column opens scrolled to %d" % column.scroll_vertical)
	for part: Control in [stars, screen.find_child("Score", true, false) as Control]:
		if part == null or not part.is_visible_in_tree():
			out.append("%s is not shown" % (part.name if part != null else "Score"))
		elif not shown.encloses(part.get_global_rect()):
			out.append("%s at %s is not inside the outcome column %s" % [part.name, part.get_global_rect(), column.get_global_rect()])
	return out


static func _walk(node: Node, out: PackedStringArray) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control:
		var control: Control = node as Control
		if control is BaseButton and control.is_visible_in_tree():
			var size: Vector2 = control.size
			if size.y < UiStyle.SIZE_TARGET - SLACK or size.x < UiStyle.SIZE_TARGET - SLACK:
				out.append("button %s is %s, under 44 px" % [_path(control), size.round()])
		var text: String = ""
		if control is Label:
			text = (control as Label).text
		elif control is Button:
			text = (control as Button).text
		if not text.strip_edges().is_empty() and control.is_visible_in_tree():
			var px: int = control.get_theme_font_size(&"font_size")
			if px < UiStyle.MIN_TEXT_PX:
				out.append("text of %s is %d px, under %d" % [_path(control), px, UiStyle.MIN_TEXT_PX])
	for child: Node in node.get_children():
		_walk(child, out)


static func _path(control: Control) -> String:
	var parent: Node = control.get_parent()
	return "%s/%s" % [parent.name, control.name] if parent != null else String(control.name)
