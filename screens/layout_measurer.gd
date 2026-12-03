extends RefCounted
## The layout measurer of the screenshot script (visual style spec 5.4).
##
## measure(screen, view, scroll_ok, font_scale) looks at one laid-out screen
## and returns one row per fixed region, each saying how many pixels it is
## "short by":
##   - "page": every visible Control that is not inside a ScrollContainer must
##     lie inside `view` (no clipped edge, no page-level scroll). short_by is
##     the largest distance any of them sticks out, `detail` names the worst.
##   - "squeeze": every visible Control outside a ScrollContainer must be at
##     least its combined minimum size; short_by is the largest
##     max(0, get_combined_minimum_size() - size) on either axis. Godot grows
##     a Control to its minimum size whenever its size is set, so this
##     catches a minimum that grew after the last layout; a control that is
##     too big for its place shows up in "parent" or "page" instead.
##   - "parent": every visible Control (also inside a scroll's content) must
##     lie inside its parent's rect, unless the parent is a ScrollContainer
##     (that is the "scroll" row), not a Control, has no area, or the child is
##     top_level. `screen` and its direct children are left to "page" (the
##     screen fills the window, so they would be reported twice). short_by is the largest distance one sticks out by more
##     than PARENT_SLACK (sub-pixel rounding of containers).
##   - "scroll <Name>": every visible ScrollContainer. Its content may never be
##     wider than the scroll (no horizontal scroll, nothing cut off at the
##     side). It may be taller only when its name is in `scroll_ok` (the
##     scroll regions spec section 4 names); any other scroll is a fixed
##     region and short by the height its content needs beyond its size.
##   - "text": every visible text that is cut (text_cut()), outside or inside
##     a scroll: a Label (an elided or clipped single line, measured with
##     `uppercase` applied, or a wrapped label showing fewer lines than it
##     has), a Button (clip_text or a text_overrun_behavior that trims, its
##     text wider than the room left by its style margins and icon) and a
##     RichTextLabel that is not fit_content (content taller, or with
##     autowrap off wider, than its box). short_by is the widest such cut.
##     A label or button whose tooltip, or the tooltip of a parent up to
##     TOOLTIP_DEPTH levels up, holds the full untruncated text as a whole
##     (not inside a longer word; has_whole()) is elided by design (a level
##     name on its card, spec 15.16) and is not counted, except the settings
##     help texts (HELP_LABEL_NAMES) above font scale 1.0: spec 5.4 says
##     those rows wrap their help text instead of eliding it.
##   - "collapsed": every visible Button or OptionButton with a text, outside
##     or inside a scroll, must be at least as wide as its own text needs
##     (button_need()): its widest line, or, when it wraps, its longest word
##     (an option's shown item), plus its style margins, its icon and an
##     option's arrow. A wrapping button has no minimum width of its own, so
##     a container can give it only its margins: a strip with one letter per
##     line that "squeeze" and "text" both pass (the settings rows on an
##     upright tablet). short_by is the widest such lack. A button that clips
##     or trims its text is the "text" row's and is not counted here.
## `scrolled` lists controls that scroll inside a region their parent draws
## itself, not a ScrollContainer (the HUD's wing scroll, spec 15.35, which the
## caller passes only where the layout plan took it): each, with what is
## under it, counts as inside an allowed scroll, so it is left out of "page"
## and "squeeze", and its own "parent" check is skipped.
## Every row's `detail` names the worst control, plus "(+N more)" when other
## controls are short in the same region.
## A row: {region: String, short_by: float, detail: String}. A screen that
## fits gives short_by 0 on every row. Nodes under a Viewport (a SubViewport
## picture) and invisible or zero-size Controls are not measured. Visibility
## is read node by node while walking down from `screen` (a hidden parent
## hides its subtree), so it also works on a tree not yet inside a SceneTree.
##
## Pure measuring on an existing tree: it changes nothing, so the unit test
## (tests/unit/test_layout_measurer.gd) builds plain Controls with set rects.

const SLACK: float = 0.5
## The "parent" row ignores overflows up to this many px: containers place
## children whose minimum size has a fraction (a 35.7 px collector row) in a
## parent laid out on whole pixels, which no pixel on screen shows.
const PARENT_SLACK: float = 1.0
## The "collapsed" row ignores a lack up to this many px (rounding of the
## text's width and of a container's whole-pixel placement).
const COLLAPSE_SLACK: float = 1.0
## How many parents up a tooltip may carry an elided label's full text.
const TOOLTIP_DEPTH: int = 5
## Settings help labels (accessibility_settings.gd): above font scale 1.0 a
## tooltip never excuses cutting them (style spec 5.4).
const HELP_LABEL_NAMES: PackedStringArray = ["RowHelp", "ControlsHelp"]


## Measures `screen` against `view` (global coordinates). `scroll_ok` lists
## the ScrollContainer names allowed to scroll vertically; `font_scale` is the
## player's font scale (it decides whether help texts may be elided).
static func measure(screen: Control, view: Rect2, scroll_ok: PackedStringArray, font_scale: float = 1.0, scrolled: Array[Control] = []) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var found: Dictionary = {
		"page": _new_row("page"),
		"squeeze": _new_row("squeeze"),
		"parent": _new_row("parent"),
		"text": _new_row("text"),
		"collapsed": _new_row("collapsed"),
	}
	var scrolls: Array[ScrollContainer] = []
	_walk(screen, screen, false, view, font_scale, found, scrolls, scrolled)
	rows.append(_finish(found["page"]))
	rows.append(_finish(found["squeeze"]))
	rows.append(_finish(found["parent"]))
	for scroll: ScrollContainer in scrolls:
		rows.append(_measure_scroll(scroll, scroll_ok))
	rows.append(_finish(found["text"]))
	rows.append(_finish(found["collapsed"]))
	return rows


## The largest `short_by` of `rows`.
static func worst(rows: Array[Dictionary]) -> float:
	var most: float = 0.0
	for row: Dictionary in rows:
		most = maxf(most, float(row.get("short_by", 0.0)))
	return most


## How far `rect` sticks out of `view` on any side (0 when inside).
static func overflow(rect: Rect2, view: Rect2) -> float:
	return maxf(0.0, maxf(maxf(view.position.x - rect.position.x, view.position.y - rect.position.y),
		maxf(rect.end.x - view.end.x, rect.end.y - view.end.y)))


## How many pixels `control` is smaller than its combined minimum size on its
## worse axis (0 when it has room).
static func squeeze(control: Control) -> float:
	return shortfall(control.get_combined_minimum_size(), control.size)


## max(0, minimum - size) on the worse axis.
static func shortfall(minimum: Vector2, size: Vector2) -> float:
	var need: Vector2 = minimum - size
	return maxf(0.0, maxf(need.x, need.y))


## How many pixels the text of `control` (a Label, Button or RichTextLabel) is
## cut by: 0 when the whole text shows, when a tooltip carries it (see the
## header), or for any other control.
static func text_cut(control: Control, font_scale: float = 1.0) -> float:
	if control is Label:
		return label_cut(control as Label, font_scale)
	if control is Button:
		return button_cut(control as Button)
	if control is RichTextLabel:
		return rich_cut(control as RichTextLabel)
	return 0.0


## How many pixels `label`'s text is cut by (0 when the whole text shows, or
## when a tooltip carries the full text; see the header for help texts).
static func label_cut(label: Label, font_scale: float = 1.0) -> float:
	var full: String = label.text.strip_edges()
	if full.is_empty() or label.size.x < 1.0:
		return 0.0
	var help: bool = HELP_LABEL_NAMES.has(String(label.name)) and font_scale > 1.0 + 0.001
	if not help and tooltip_carries(label, full):
		return 0.0
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	if label.label_settings != null:
		if label.label_settings.font != null:
			font = label.label_settings.font
		font_size = label.label_settings.font_size
	if font == null:
		return 0.0
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var trims: bool = label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
		if not trims:
			return 0.0
		var shown: String = label.text.to_upper() if label.uppercase else label.text
		var widest: float = 0.0
		for line: String in shown.split("\n"):
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
		var style: StyleBox = label.get_theme_stylebox(&"normal")
		var room: float = label.size.x - (style.get_minimum_size().x if style != null else 0.0)
		return maxf(0.0, widest - room - 1.0)
	var hidden: int = label.get_line_count() - label.get_visible_line_count()
	if hidden <= 0:
		return 0.0
	return float(hidden) * font.get_height(font_size)


## How many pixels a Button's text is cut by. Only a button that clips or
## trims its text can cut it (any other grows with its text). The room is its
## width less the style margins and, beside the text, the icon and
## h_separation. 0 when a tooltip carries the full text.
static func button_cut(button: Button) -> float:
	var full: String = button.text.strip_edges()
	if full.is_empty() or button.size.x < 1.0:
		return 0.0
	var trims: bool = button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
	if not trims or tooltip_carries(button, full):
		return 0.0
	var font: Font = button.get_theme_font(&"font")
	var font_size: int = button.get_theme_font_size(&"font_size")
	if font == null:
		return 0.0
	var widest: float = 0.0
	for line: String in button.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	var style: StyleBox = button.get_theme_stylebox(&"normal")
	var room: float = button.size.x - (style.get_minimum_size().x if style != null else 0.0)
	if button.icon != null and not button.expand_icon and button.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		room -= float(button.icon.get_width()) + float(button.get_theme_constant(&"h_separation"))
	return maxf(0.0, widest - room - 1.0)


## The least width `button` needs to show its text: the widest line, or the
## longest word when it wraps (words end at spaces, line breaks and hyphens),
## plus the style margins, an icon beside the text with its h_separation, and
## an OptionButton's arrow with its arrow_margin. 0 for a button with no text.
static func button_need(button: Button) -> float:
	var full: String = TranslationServer.translate(button.text).strip_edges()
	var font: Font = button.get_theme_font(&"font")
	if full.is_empty() or font == null:
		return 0.0
	var font_size: int = button.get_theme_font_size(&"font_size")
	var parts: PackedStringArray = full.split("\n", false)
	if button.autowrap_mode != TextServer.AUTOWRAP_OFF:
		parts = full.replace("\n", " ").replace("-", "- ").split(" ", false)
	var widest: float = 0.0
	for part: String in parts:
		widest = maxf(widest, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	var style: StyleBox = button.get_theme_stylebox(&"normal")
	var need: float = widest + (style.get_minimum_size().x if style != null else 0.0)
	if button.icon != null and not button.expand_icon and button.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		need += float(button.icon.get_width()) + float(button.get_theme_constant(&"h_separation"))
	if button is OptionButton:
		var arrow: Texture2D = button.get_theme_icon(&"arrow")
		need += (float(arrow.get_width()) if arrow != null else 0.0) + float(button.get_theme_constant(&"arrow_margin"))
	return need


## How many pixels `button` is narrower than button_need(). 0 for a button
## that clips or trims its text (button_cut() measures those) and for one
## with no width yet.
static func button_collapse(button: Button) -> float:
	if button.size.x < 1.0 or button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return 0.0
	return maxf(0.0, button_need(button) - button.size.x)


## How many pixels a RichTextLabel cuts. One that is fit_content grows with
## its text (0); any other is cut by the height its content needs beyond its
## box (whether or not it scrolls inside itself), or, with autowrap off, by
## the width.
static func rich_cut(rich: RichTextLabel) -> float:
	if rich.fit_content or rich.size.x < 1.0 or rich.get_parsed_text().strip_edges().is_empty():
		return 0.0
	var style: StyleBox = rich.get_theme_stylebox(&"normal")
	var margins: Vector2 = style.get_minimum_size() if style != null else Vector2.ZERO
	var content: Vector2 = Vector2(float(rich.get_content_width()), float(rich.get_content_height()))
	return rich_overflow(content, rich.size, margins, rich.autowrap_mode != TextServer.AUTOWRAP_OFF)


## The cut of rich text whose `content` needs that size in a `box` with
## style `margins`: the height beyond the box, and, when it does not `wraps`,
## the width beyond it (1 px slack, as for labels).
static func rich_overflow(content: Vector2, box: Vector2, margins: Vector2, wraps: bool) -> float:
	var tall: float = content.y - (box.y - margins.y)
	var wide: float = 0.0 if wraps else content.x - (box.x - margins.x)
	return maxf(0.0, maxf(tall, wide) - 1.0)


## True when the tooltip of `control` or of one of its nearest Control
## parents (a card button) holds `text` as a whole (has_whole()).
static func tooltip_carries(control: Control, text: String) -> bool:
	var node: Node = control
	for depth: int in TOOLTIP_DEPTH:
		if not (node is Control):
			return false
		if has_whole((node as Control).tooltip_text, text):
			return true
		node = node.get_parent()
	return false


## True when `text` occurs in `haystack` with no letter or digit right before
## or after it ("Level 2" is in "Level 2: Twins", not in "Level 25").
static func has_whole(haystack: String, text: String) -> bool:
	if text.is_empty():
		return false
	var at: int = haystack.find(text)
	while at >= 0:
		var before: bool = at > 0 and _is_word_char(haystack[at - 1])
		var end: int = at + text.length()
		var after: bool = end < haystack.length() and _is_word_char(haystack[end])
		if not before and not after:
			return true
		at = haystack.find(text, at + 1)
	return false


static func _is_word_char(c: String) -> bool:
	return c == "_" or c.to_upper() != c.to_lower() or (c >= "0" and c <= "9")


static func _new_row(region: String) -> Dictionary:
	return {"region": region, "short_by": 0.0, "detail": "", "count": 0}


## Records `amount` px on `row`; the worst one names the detail.
static func _note(row: Dictionary, amount: float, detail: String) -> void:
	if amount <= SLACK:
		return
	row["count"] = int(row["count"]) + 1
	if amount > float(row["short_by"]):
		row["short_by"] = amount
		row["detail"] = detail


static func _finish(row: Dictionary) -> Dictionary:
	var count: int = int(row["count"])
	var detail: String = String(row["detail"])
	if count > 1:
		detail += " (+%d more)" % (count - 1)
	return {"region": row["region"], "short_by": float(row["short_by"]), "detail": detail}


static func _walk(node: Node, screen: Control, in_scroll: bool, view: Rect2, font_scale: float, found: Dictionary, scrolls: Array[ScrollContainer], scrolled: Array[Control] = []) -> void:
	if node is Viewport:
		return
	var inside: bool = in_scroll
	if node is Control:
		var control: Control = node as Control
		if not control.visible:
			return
		var wing_part: bool = scrolled.has(control)
		if wing_part:
			in_scroll = true
			inside = true
		var rect: Rect2 = control.get_global_rect()
		if rect.size.x >= 1.0 and rect.size.y >= 1.0:
			if not in_scroll:
				_note(found["page"], overflow(rect, view), "%s at %s" % [_path(control), str(rect)])
				_note(found["squeeze"], squeeze(control), "%s %s, needs %s" % [
					_path(control), str(control.size.round()), str(control.get_combined_minimum_size().round())])
			var parent: Node = control.get_parent()
			if not wing_part and node != screen and parent != screen and parent is Control and not (parent is ScrollContainer) and not control.top_level:
				var parent_rect: Rect2 = (parent as Control).get_global_rect()
				if parent_rect.size.x >= 1.0 and parent_rect.size.y >= 1.0:
					var out: float = overflow(rect, parent_rect)
					_note(found["parent"], out if out > PARENT_SLACK else 0.0, "%s at %s outside %s" % [
						_path(control), str(rect), str(parent_rect)])
			var cut: float = text_cut(control, font_scale)
			if cut > SLACK:
				_note(found["text"], cut, "%s '%s'" % [_path(control), _shown_text(control).left(40)])
			if control is Button:
				var lack: float = button_collapse(control as Button)
				if lack > COLLAPSE_SLACK:
					_note(found["collapsed"], lack, "%s '%s' is %.0f wide, needs %.0f" % [
						_path(control), _shown_text(control).left(40), control.size.x, button_need(control as Button)])
		if control is ScrollContainer:
			scrolls.append(control as ScrollContainer)
			inside = true
	elif node is CanvasItem and not (node as CanvasItem).visible:
		return
	elif node is CanvasLayer and not (node as CanvasLayer).visible:
		return
	for child: Node in node.get_children():
		_walk(child, screen, inside, view, font_scale, found, scrolls, scrolled)


static func _shown_text(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is Button:
		return (control as Button).text
	if control is RichTextLabel:
		return (control as RichTextLabel).get_parsed_text()
	return ""


static func _measure_scroll(scroll: ScrollContainer, scroll_ok: PackedStringArray) -> Dictionary:
	var row: Dictionary = {"region": "scroll %s" % scroll.name, "short_by": 0.0, "detail": ""}
	var content: Control = null
	for child: Node in scroll.get_children():
		if child is Control and not (child is ScrollBar) and (child as Control).visible:
			content = child as Control
			break
	if content == null:
		return row
	var need: Vector2 = content.get_combined_minimum_size()
	var room: Vector2 = scroll.size
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	if bar != null and bar.visible:
		room.x -= bar.size.x
	var wide: float = maxf(0.0, need.x - room.x)
	var tall: float = 0.0 if scroll_ok.has(String(scroll.name)) else maxf(0.0, need.y - scroll.size.y)
	if wide > SLACK or tall > SLACK:
		row["short_by"] = maxf(wide, tall)
		row["detail"] = "content %s in %s%s" % [str(need.round()), str(scroll.size.round()), " (may scroll down)" if scroll_ok.has(String(scroll.name)) else ""]
	return row


static func _path(control: Control) -> String:
	var parent: Node = control.get_parent()
	return "%s/%s" % [parent.name, control.name] if parent != null else String(control.name)
