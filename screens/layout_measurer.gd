extends RefCounted
## The layout measurer of the screenshot script (visual style spec 5.4).
##
## measure(screen, view, scroll_ok) looks at one laid-out screen and returns
## one row per fixed region, each saying how many pixels it is "short by":
##   - "page": every visible Control that is not inside a ScrollContainer must
##     lie inside `view` (no clipped edge, no page-level scroll). short_by is
##     the largest distance any of them sticks out, `detail` names the worst.
##   - "scroll <Name>": every visible ScrollContainer. Its content may never be
##     wider than the scroll (no horizontal scroll, nothing cut off at the
##     side). It may be taller only when its name is in `scroll_ok` (the
##     scroll regions spec section 4 names); any other scroll is a fixed
##     region and short by the height its content needs beyond its size.
##   - "text": every visible Label (outside or inside a scroll) whose text is
##     cut: an elided or clipped single line, or a wrapped label showing fewer
##     lines than it has. short_by is the widest such cut (px). A label whose
##     tooltip, or the tooltip of a parent up to TOOLTIP_DEPTH levels up,
##     carries the full text is elided by design (a level name on its card,
##     spec 15.16) and is not counted.
## A row: {region: String, short_by: float, detail: String}. A screen that
## fits gives short_by 0 on every row. Nodes under a Viewport (a SubViewport
## picture) and invisible or zero-size Controls are not measured. Visibility
## is read node by node while walking down from `screen` (a hidden parent
## hides its subtree), so it also works on a tree not yet inside a SceneTree.
##
## Pure measuring on an existing tree: it changes nothing, so the unit test
## (tests/unit/test_layout_measurer.gd) builds plain Controls with set rects.

const SLACK: float = 0.5
## How many parents up a tooltip may carry an elided label's full text.
const TOOLTIP_DEPTH: int = 5


## Measures `screen` against `view` (global coordinates). `scroll_ok` lists
## the ScrollContainer names allowed to scroll vertically.
static func measure(screen: Control, view: Rect2, scroll_ok: PackedStringArray) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var page: Dictionary = {"region": "page", "short_by": 0.0, "detail": ""}
	var text: Dictionary = {"region": "text", "short_by": 0.0, "detail": ""}
	var scrolls: Array[ScrollContainer] = []
	_walk(screen, false, view, page, text, scrolls)
	rows.append(page)
	for scroll: ScrollContainer in scrolls:
		rows.append(_measure_scroll(scroll, scroll_ok))
	rows.append(text)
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


## How many pixels `label`'s text is cut by (0 when the whole text shows, or
## when the tooltip carries the full text).
static func label_cut(label: Label) -> float:
	if label.text.strip_edges().is_empty() or label.size.x < 1.0:
		return 0.0
	if _tooltip_carries(label, label.text.strip_edges()):
		return 0.0
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	if font == null:
		return 0.0
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var trims: bool = label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
		if not trims:
			return 0.0
		var widest: float = 0.0
		for line: String in label.text.split("\n"):
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
		var style: StyleBox = label.get_theme_stylebox(&"normal")
		var room: float = label.size.x - (style.get_minimum_size().x if style != null else 0.0)
		return maxf(0.0, widest - room - 1.0)
	var hidden: int = label.get_line_count() - label.get_visible_line_count()
	if hidden <= 0:
		return 0.0
	return float(hidden) * font.get_height(font_size)


## True when the tooltip of `label` or of one of its nearest Control parents
## (a card button) holds `text`.
static func _tooltip_carries(label: Label, text: String) -> bool:
	var node: Node = label
	for depth: int in TOOLTIP_DEPTH:
		if not (node is Control):
			return false
		if (node as Control).tooltip_text.contains(text):
			return true
		node = node.get_parent()
	return false


static func _walk(node: Node, in_scroll: bool, view: Rect2, page: Dictionary, text: Dictionary, scrolls: Array[ScrollContainer]) -> void:
	if node is Viewport:
		return
	var inside: bool = in_scroll
	if node is Control:
		var control: Control = node as Control
		if not control.visible:
			return
		var rect: Rect2 = control.get_global_rect()
		if rect.size.x >= 1.0 and rect.size.y >= 1.0:
			if not in_scroll:
				var out: float = overflow(rect, view)
				if out > float(page["short_by"]) + SLACK:
					page["short_by"] = out
					page["detail"] = "%s at %s" % [_path(control), str(rect)]
			if control is Label:
				var cut: float = label_cut(control as Label)
				if cut > float(text["short_by"]) + SLACK:
					text["short_by"] = cut
					text["detail"] = "%s '%s'" % [_path(control), (control as Label).text.left(40)]
		if control is ScrollContainer:
			scrolls.append(control as ScrollContainer)
			inside = true
	elif node is CanvasItem and not (node as CanvasItem).visible:
		return
	elif node is CanvasLayer and not (node as CanvasLayer).visible:
		return
	for child: Node in node.get_children():
		_walk(child, inside, view, page, text, scrolls)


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
