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
##     header shows at least ONE FULL ROW, measured where the row is drawn
##     at the scroll position on entry (a header part that scrolls with
##     the list counts against it): level select's focused card (or card
##     01) whole with its focus ring's room, Settings' open tab's first row
##     whole. A fixed header that leaves less has failed. The one stated
##     exception is Settings' last step, page_scrolls, where Back is in the
##     page: the page must open at its top and hold the row once its head
##     has scrolled away;
##   - outcome_problems(screen): on the result screen, the score (and a
##     win's stars) are wholly inside the outcome column as it shows on
##     entry (OutcomeScroll at its top), not below its fold;
##   - card_problems(screen): every locked card of level select says what
##     opens it, whole, and every card's name is whole and never breaks
##     inside a word;
##   - splash_problems(screen): the splash's heading and first line show
##     on entry;
##   - consent_problems(dialog): the play data card's text shows at least
##     two whole lines;
##   - page_problems(screen): the result screen's open tab page is at least
##     one full line of its body text tall.
## The sizes are design C.4's sideways phones that the task names; the
## smaller ones are below SIDEWAYS_MIN_H (280) and are laid out at 280 high,
## scaled down.

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Shots := preload("res://screens/shots.gd")

## The sideways phones of every pass, in window points.
const SIZES: Array[Vector2i] = [Vector2i(568, 270), Vector2i(667, 325), Vector2i(752, 290), Vector2i(844, 390), Vector2i(870, 350)]
## The font scales of every pass.
const SCALES: Array[float] = [1.0, 1.5, 2.0]
## The size of the Hebrew pass (en and he).
const HEBREW_SIZE: Vector2i = Vector2i(844, 390)
## Slack of the measurer rows, px.
const SLACK: float = 0.5
## LevelSelect.CardState.LOCKED.
const LOCKED: int = 1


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
## against one full row (see the header), at the scroll position the screen
## is in now (call it on entry). The row is measured where it is drawn, so a
## header that scrolls with the page (ListHead, PageHead) counts against
## it. Empty = all good.
static func row_problems(screen: Control, kind: StringName) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if screen == null:
		out.append("no screen")
		return out
	var scroll: ScrollContainer = screen.find_child("Scroll", true, false) as ScrollContainer
	if scroll == null or not scroll.is_visible_in_tree():
		out.append("no visible Scroll")
		return out
	var row: Control = null
	var ring: float = 0.0
	if kind == &"level_select":
		ring = float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST + UiStyle.FOCUS_GAP + 1)
		var focused: Control = screen.get_viewport().gui_get_focus_owner()
		if focused != null and focused is Button and String(focused.name).begins_with("Level_") and scroll.is_ancestor_of(focused):
			row = focused
		else:
			row = screen.find_child("Level_01", true, false) as Control
	elif kind == &"settings":
		var pages: Node = scroll.find_child("Pages", true, false)
		if pages != null:
			for page: Node in pages.get_children():
				if row != null or not (page is VBoxContainer) or not (page as Control).visible or not String(page.name).ends_with("Section"):
					continue
				for child: Node in page.get_children():
					if child is PanelContainer and (child as Control).visible:
						row = child as Control
						break
	else:
		return out
	if row == null:
		out.append("no row to measure")
		return out
	var shown: Rect2 = scroll.get_global_rect().grow(SLACK)
	var need: Rect2 = row.get_global_rect().grow(ring)
	# Settings at page_scrolls: Back and the tabs scroll with the page,
	# nothing is fixed. The page opens at its top (Back in view) and holds
	# the row whole once its head has scrolled away.
	var back: Control = screen.find_child("BackButton", true, false) as Control
	var head: Control = scroll.find_child("PageHead", true, false) as Control
	if back != null and head != null and head.is_visible_in_tree() and head.is_ancestor_of(back):
		if scroll.scroll_vertical != 0:
			out.append("the page holds Back but opens scrolled to %d, not at its top" % scroll.scroll_vertical)
		# As if the page were the first thing in the scroll: the head and
		# its gap scrolled away.
		var page: Control = row.get_parent() as Control
		var pages: Control = page.get_parent() as Control if page != null else null
		if pages != null:
			need.position.y -= page.get_global_rect().position.y - pages.get_global_rect().position.y
	if not shown.encloses(need):
		out.append("one full row: %s at %s (with its ring) is not wholly inside the list %s at scroll %d"
				% [row.name, need, scroll.get_global_rect(), scroll.scroll_vertical])
	return out


## The score (and a win's stars) inside the outcome column on entry (see
## the header). Empty = all good.
static func outcome_problems(screen: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if screen == null:
		out.append("no screen")
		return out
	var column: ScrollContainer = screen.find_child("OutcomeScroll", true, false) as ScrollContainer
	if column == null:
		out.append("no OutcomeScroll")
		return out
	var shown: Rect2 = column.get_global_rect().grow(SLACK)
	if column.scroll_vertical != 0:
		out.append("the outcome column opens scrolled to %d" % column.scroll_vertical)
	var parts: Array[Control] = [screen.find_child("Score", true, false) as Control]
	var stars: Control = screen.find_child("Stars", true, false) as Control
	if stars != null and stars.is_visible_in_tree():
		parts.append(stars)
	for part: Control in parts:
		if part == null or not part.is_visible_in_tree():
			out.append("%s is not shown" % (part.name if part != null else "Score"))
		elif not shown.encloses(part.get_global_rect()):
			out.append("%s at %s is not inside the outcome column %s" % [part.name, part.get_global_rect(), column.get_global_rect()])
	return out


## The result screen's open tab page shows at least one full line of its
## body text (ONE FULL ROW, the page keeps its full type). Empty = all good.
static func page_problems(screen: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var panel: Control = screen.find_child("TabPanel", true, false) as Control if screen != null else null
	if panel == null:
		return out
	var page: ScrollContainer = null
	for child: Node in panel.get_children():
		if child is ScrollContainer and (child as Control).visible:
			page = child as ScrollContainer
	if page == null:
		out.append("no open page")
		return out
	var line: float = UiStyle.font_for(&"body").get_height(UiStyle.type_px(&"body"))
	if page.size.y + SLACK < line:
		out.append("the page is %.0f px, one line of body text is %.0f" % [page.size.y, line])
	return out


## Level select's cards (phone audit 2026-12-22, #193): every locked card says
## what opens it, whole, all of them in the same words; every name is whole
## and never breaks inside a word. Empty = all good.
static func card_problems(screen: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if screen == null:
		out.append("no screen")
		return out
	var forms: Dictionary = {}
	for node: Node in screen.find_children("Level_*", "Button", true, false):
		var number: int = int(String(node.name).trim_prefix("Level_"))
		var caption: Label = node.find_child("LockCaption", true, false) as Label
		if int(screen.call(&"state_of", number)) != LOCKED:
			if caption != null and caption.is_visible_in_tree():
				out.append("%s is not locked and says '%s'" % [node.name, caption.text])
			continue
		if caption == null or not caption.is_visible_in_tree():
			out.append("%s is locked and does not say why" % node.name)
			continue
		var brief: bool = caption.text == I18n.t("Win %d first") % (number - 1)
		forms[brief] = true
		if not brief and caption.text != I18n.t("Win level %d first") % (number - 1):
			out.append("%s says '%s'" % [node.name, caption.text])
		if not _whole(caption):
			out.append("%s: the caption '%s' is cut" % [node.name, caption.text])
		if not (node as Control).get_global_rect().grow(SLACK).encloses(caption.get_global_rect()):
			out.append("%s: the caption leaves its card" % node.name)
	if forms.size() > 1:
		out.append("the locked cards do not all say it in the same words")
	for node: Node in screen.find_children("LevelName", "Label", true, false):
		var label: Label = node as Label
		if not label.is_visible_in_tree():
			continue
		if not _whole(label):
			out.append("the name '%s' is cut (%d of %d lines in %s)" % [label.text, label.get_visible_line_count(), label.get_line_count(), label.size])
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			continue
		for word: String in label.text.split(" ", false):
			var width: float = _text_width(label, word)
			if width > _room(label) + SLACK:
				out.append("name \"%s\": the word \"%s\" (%.0f px) breaks in a %.0f px line" % [label.text, word, width, _room(label)])
	return out


## The label shows all of its text: every line where it wraps, else its one
## line across.
static func _whole(label: Label) -> bool:
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return label.get_visible_line_count() >= label.get_line_count()
	return _text_width(label, label.text) <= _room(label) + SLACK


static func _text_width(label: Label, text: String) -> float:
	var face: Font = label.get_theme_font(&"font")
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")).x if face != null else 0.0


static func _room(label: Label) -> float:
	var style: StyleBox = label.get_theme_stylebox(&"normal")
	return label.size.x - (style.get_minimum_size().x if style != null else 0.0)


## The play data card ("PlayDataConsent"): its text ("Body") shows at least
## two whole lines (or all of it), so what the player agrees to is never a
## sliver over the buttons. Empty = all good.
static func consent_problems(dialog: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if dialog == null:
		out.append("no card")
		return out
	var body: ScrollContainer = dialog.find_child("Body", true, false) as ScrollContainer
	var text: Label = dialog.find_child("ConsentBody", true, false) as Label
	if body == null or text == null or not body.is_visible_in_tree():
		return out
	var face: Font = text.get_theme_font(&"font")
	var line: float = face.get_height(text.get_theme_font_size(&"font_size")) + float(text.get_theme_constant(&"line_spacing"))
	var content: float = body.get_child(0).get_combined_minimum_size().y if body.get_child_count() > 0 else 0.0
	var need: float = minf(content, 2.0 * line)
	if body.size.y + SLACK < need:
		out.append("the card's text shows %.0f px, two whole lines are %.0f" % [body.size.y, 2.0 * line])
	return out


## The creator splash: with its note at the top (as it opens), the heading
## and the first line of text of the note (Line_0's first line) are wholly
## inside "Scroll". Empty = all
## good.
static func splash_problems(screen: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var scroll: ScrollContainer = screen.find_child("Scroll", true, false) as ScrollContainer if screen != null else null
	if scroll == null:
		out.append("no Scroll")
		return out
	if scroll.scroll_vertical != 0:
		out.append("the note opens scrolled to %d" % scroll.scroll_vertical)
	var shown: Rect2 = scroll.get_global_rect().grow(SLACK)
	for part_name: String in ["Heading", "Line_0"]:
		var part: Control = screen.find_child(part_name, true, false) as Control
		if part == null or not part.is_visible_in_tree():
			out.append("%s is not shown" % part_name)
			continue
		var rect: Rect2 = part.get_global_rect()
		if part_name == "Line_0" and part is Label:
			# Its first line of text.
			var label: Label = part as Label
			var face: Font = label.get_theme_font(&"font")
			var box: StyleBox = label.get_theme_stylebox(&"normal")
			if face != null:
				rect.size.y = minf(rect.size.y, face.get_height(label.get_theme_font_size(&"font_size")) + (box.get_margin(SIDE_TOP) if box != null else 0.0))
		if not shown.encloses(rect):
			out.append("%s at %s is not inside the note's view %s" % [part_name, rect, scroll.get_global_rect()])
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
