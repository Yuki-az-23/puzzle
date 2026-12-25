extends Control
## Required combos of the level (spec 15.4, level key "required_combos"),
## shown in the HUD's header (its own row under the count line, spec 15.34
## draft, design B.3) while the level is played. One line, the sentence
## "Needs: %s" with one entry per required combo in its slot, each the
## combo's name and then its status mark ("Needs: Full Spectrum ○"). The
## words before and after the slot are the template's own (SENTENCE). The
## entries wrap onto more rows, under the first entry, when the line is
## narrow; where one of them is too wide to stand beside the sentence's first
## words (a long name in a wing) every row under the first starts at the
## leading edge, so the rows share one edge. The names are
## always written, whole (E4 of the mobile audit design 2026-12-22, faults 80,
## 128, 158 and 217: rings alone told nobody what is needed): where the
## longest is wider than the line itself, the type gives way (px_for(), never
## under UiStyle.MIN_TEXT_PX), then the name takes two lines (name_lines()).
## cut_names() lists the names a test would find cut. Hidden on levels that
## require no combo.
##
##     const ComboGoals := preload("res://src/ui/combo_goals.gd")
##     goals.set_goals(level.required_combos, session.combo_ids_triggered)
##     goals.mark_done(&"perfect_loop")    # a combo just fired in the replay
##
## THE MARK (never colour alone, spec 14)
##   not yet   a hollow ring, the name in the normal text colour
##   done      a filled "good" disc with a tick cut into it, the name in the
##             "good" colour
##   The same shapes as the done / upcoming pips of the WaveIndicator.
##
## Focusable (an info control of the HUD, after the score). accessibility_name
## reads every combo with its state, e.g. "Required combos: Perfect Loop,
## done; Quantum Collapse, not done yet."; the description and the tooltip
## give the operator order each combo needs ("Perfect Loop: Kin [+], then
## Tide [-]."). Sizes follow the font scale, colours ThemePalette; call
## apply_theme() after a change. The height follows the width it is given.
## COMPACT (`compact`, set by the HUD's compact layout): the names at 12 px
## (UiStyle.MIN_TEXT_PX) and a COMPACT_GAP between entries, so the rows are
## shorter.
## SENTENCE. The template is one catalog key, I18n.t("Needs: %s"); the text
## before its "%s" is drawn before the first entry, the text after it after
## the last (sentence_parts()), in the dim text colour.
## Every text is in the active language (I18n, spec 15.22); the combo and
## operator names come from GameTypes.combo_name() and Names. Right to left
## (is_layout_rtl(), Hebrew) the line is mirrored: the sentence starts at the
## right, each mark left of its name.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const BASE_FONT: int = 14
const GAP: float = 12.0
const COMPACT_FONT: int = 12
const COMPACT_GAP: float = 8.0
## Between a name and its mark.
const NAME_GAP: float = 6.0
## px_for(): the least share of the wanted type before a name takes two lines.
const NAME_SHARE: float = 0.75

## Required combo ids, in level order.
var goals: Array[StringName] = []
## The ids of `goals` that have been triggered.
var done: Array[StringName] = []

var _layout_width: float = -1.0
## The compact form (see the header).
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			_refresh()


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	visible = false
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not is_equal_approx(size.x, _layout_width):
		_update_min_size()
		queue_redraw()


## Shows `required` (combo ids); those in `triggered` are marked done.
## Hidden when `required` is empty.
func set_goals(required: Array[StringName], triggered: Array[StringName] = []) -> void:
	goals = required.duplicate()
	done.clear()
	for combo_id: StringName in goals:
		if triggered.has(combo_id) and not done.has(combo_id):
			done.append(combo_id)
	visible = not goals.is_empty()
	_refresh()


## Marks one required combo as done (no effect for a combo not required).
func mark_done(combo_id: StringName) -> void:
	if goals.has(combo_id) and not done.has(combo_id):
		done.append(combo_id)
		_refresh()


## True when the combo with this id is required and done.
func is_done(combo_id: StringName) -> bool:
	return done.has(combo_id)


## Re-reads font scale and colours.
func apply_theme() -> void:
	_refresh()


## "Required combos: Perfect Loop, done; Quantum Collapse, not done yet."
func describe() -> String:
	if goals.is_empty():
		return I18n.t("No combo required.")
	var parts: PackedStringArray = PackedStringArray()
	for combo_id: StringName in goals:
		if is_done(combo_id):
			parts.append(I18n.t("%s, done") % GameTypes.combo_name(combo_id))
		else:
			parts.append(I18n.t("%s, not done yet") % GameTypes.combo_name(combo_id))
	return I18n.tn("Required combo: %s.", "Required combos: %s.", goals.size()) % "; ".join(parts)


## "Perfect Loop: Kin [+], then Tide [-]." for every required combo: the
## written text (the tooltip).
func recipe_text() -> String:
	return _recipe(false)


## The same for screen readers, with the signs in words (Names.spoken()):
## "Perfect Loop: Kin, plus; then Tide, minus."
func recipe_spoken() -> String:
	return _recipe(true)


func _recipe(spoken: bool) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for combo_id: StringName in goals:
		var combo: Dictionary = GameTypes.combo_by_id(combo_id)
		var names: PackedStringArray = PackedStringArray()
		var sequence: Array = combo.get("sequence", [])
		for op_type: Variant in sequence:
			names.append(Names.spoken(int(op_type)) if spoken else Names.signed(int(op_type)))
		var joint: String = I18n.t("; then ") if spoken else I18n.t(", then ")
		lines.append(I18n.t_noted("%s: %s. (combo name, its operators)") % [GameTypes.combo_name(combo_id), joint.join(names)])
	return " ".join(lines)


# ----------------------------------------------------------------------------
# Layout and drawing
# ----------------------------------------------------------------------------

func _refresh() -> void:
	accessibility_name = describe()
	accessibility_description = I18n.t("Combos this level needs to be won: pieces acting on one particle in this order. %s") % recipe_spoken()
	tooltip_text = "%s\n%s" % [describe(), recipe_text()]
	_update_min_size()
	queue_redraw()


## The type of the display `width` wide: the wanted size, or the largest
## under it, down to NAME_SHARE, that keeps every name and its mark on one
## line; else the largest at which every name fits on two (name_lines()).
func px_for(width: float) -> int:
	var wanted: int = ThemePalette.font_size(COMPACT_FONT if compact else BASE_FONT)
	var px: int = wanted
	while px >= UiStyle.MIN_TEXT_PX and float(px) >= float(wanted) * NAME_SHARE:
		if _names_fit(px, width, 1):
			return px
		px -= 1
	px = wanted
	while px > UiStyle.MIN_TEXT_PX and not _names_fit(px, width, 2):
		px -= 1
	return px


## Whether every name fits `width` in `px` on at most `most` lines.
func _names_fit(px: int, width: float, most: int) -> bool:
	for combo_id: StringName in goals:
		var lines: PackedStringArray = name_lines(GameTypes.combo_name(combo_id), px, width)
		if lines.size() > most or _lines_width(lines, px) > width + 0.5:
			return false
	return true


## A name's lines in `px` in a row `width` wide: one where it fits with its
## mark, else broken after a hyphen or a space ("Расщепление-Слияние-" /
## "Гашение"); the mark follows the last line.
static func name_lines(text: String, px: int, width: float) -> PackedStringArray:
	if _entry_width(text, px) <= width + 0.5:
		return PackedStringArray([text])
	var lines: PackedStringArray = PackedStringArray()
	var line: String = ""
	var piece: String = ""
	for i: int in text.length():
		piece += text[i]
		var last: bool = i == text.length() - 1
		if text[i] != "-" and text[i] != " " and not last:
			continue
		var need: float = _entry_width(line + piece, px) if last else _text_width((line + piece).strip_edges(), px)
		if not line.is_empty() and need > width + 0.5:
			lines.append(line.strip_edges())
			line = ""
		line += piece
		piece = ""
	lines.append(line.strip_edges())
	return lines


static func _text_width(text: String, px: int) -> float:
	return ThemePalette.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## A name (or its last line) with its mark.
static func _entry_width(text: String, px: int) -> float:
	return _text_width(text, px) + NAME_GAP + _mark_size(px)


## The names that are not written whole at the display's own width (tests).
func cut_names() -> PackedStringArray:
	var cut: PackedStringArray = PackedStringArray()
	var layout: Dictionary = _layout(size.x)
	var entries: Array[Rect2] = []
	entries.assign(layout["entries"])
	var lines: Array[PackedStringArray] = []
	lines.assign(layout["lines"])
	for index: int in goals.size():
		var need: float = _lines_width(lines[index], int(layout["px"]))
		var place: Rect2 = entries[index]
		if place.size.x + 0.5 < need or place.position.x < -0.5 or place.end.x > size.x + 0.5 or place.end.y > size.y + 0.5:
			cut.append(GameTypes.combo_name(goals[index]))
	return cut


static func _lines_width(lines: PackedStringArray, px: int) -> float:
	var widest: float = 0.0
	for i: int in lines.size():
		widest = maxf(widest, _entry_width(lines[i], px) if i == lines.size() - 1 else _text_width(lines[i], px))
	return widest


## SENTENCE: the template's text before and after its "%s" (["Needs: ",
## ""] in English).
static func sentence_parts() -> PackedStringArray:
	var template: String = I18n.t("Needs: %s")
	var at: int = template.find("%s")
	if at < 0:
		return PackedStringArray([template + " ", ""])
	return PackedStringArray([template.substr(0, at), template.substr(at + 2)])


## {px (px_for()), line_h, heading_w (the text before the slot), tail_w (after
## it), entries: [Rect2], lines: [PackedStringArray] (name_lines()), height}
## for width `width`. A name of two lines has rows of its own. The last entry's rect
## carries the tail.
func _layout(width: float) -> Dictionary:
	var face: Font = ThemePalette.font()
	var font_px: int = px_for(width)
	var line_h: float = face.get_height(font_px) + 2.0
	var parts: PackedStringArray = sentence_parts()
	var heading_w: float = face.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x
	var tail_w: float = face.get_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x if not parts[1].is_empty() else 0.0
	var entries: Array[Rect2] = []
	var lines: Array[PackedStringArray] = []
	var widths: Array[float] = []
	# Where the rows under the first start: under the first name, or at the
	# leading edge when one of the names has no room there.
	var hang: float = heading_w
	for index: int in goals.size():
		lines.append(name_lines(GameTypes.combo_name(goals[index]), font_px, width))
		widths.append(_lines_width(lines[index], font_px) + (tail_w if index == goals.size() - 1 else 0.0))
		if heading_w + widths[index] > width + 0.5:
			hang = 0.0
	var x: float = heading_w
	var y: float = 0.0
	# Where the current row starts (row 0 after the sentence's first words).
	var row_x: float = heading_w
	for index: int in goals.size():
		var w: float = widths[index]
		if x + w > width + 0.5 and (x > row_x or row_x > hang):
			x = hang
			row_x = hang
			y += line_h
		entries.append(Rect2(x, y, w, line_h * float(lines[index].size())))
		x += w + (COMPACT_GAP if compact else GAP)
		if lines[index].size() > 1:
			y += line_h * float(lines[index].size() - 1)
			x = maxf(x, width)
	if is_layout_rtl():
		# Right to left (Hebrew): the heading at the right, entries leftwards.
		for index: int in entries.size():
			var rect: Rect2 = entries[index]
			rect.position.x = width - rect.end.x
			entries[index] = rect
	return {"px": font_px, "line_h": line_h, "heading_w": heading_w, "tail_w": tail_w, "entries": entries, "lines": lines, "height": y + line_h}


## Size the goals need in a row at most `max_width` wide (the HUD's portrait
## header): the sentence and every goal on one line when they fit, else
## `max_width` with the goals wrapped. Zero while hidden (no goals).
func strip_size(max_width: float) -> Vector2:
	if goals.is_empty():
		return Vector2.ZERO
	var one: Dictionary = _layout(1.0e6)
	var entries: Array[Rect2] = []
	entries.assign(one["entries"])
	var natural: float = float(one["heading_w"])
	if not entries.is_empty():
		natural = entries[entries.size() - 1].end.x
	if is_layout_rtl():
		natural = 1.0e6 - entries[entries.size() - 1].position.x if not entries.is_empty() else natural
	var width: float = minf(ceilf(natural), max_width)
	return Vector2(width, float(_layout(width)["height"]))


## Where the lines end that strip_size(max_width) is high for, from its top.
func line_ends(max_width: float) -> Array[float]:
	var ends: Array[float] = []
	var fit: Dictionary = _layout(strip_size(max_width).x)
	var line_h: float = float(fit["line_h"])
	for row: int in roundi(float(fit["height"]) / line_h):
		ends.append(line_h * float(row + 1))
	return ends


static func _mark_size(px: int) -> float:
	return maxf(12.0, float(px) * 0.85)


func _update_min_size() -> void:
	var width: float = size.x if size.x > 1.0 else 300.0
	_layout_width = size.x
	var height: float = float(_layout(width)["height"]) if not goals.is_empty() else 0.0
	if not is_equal_approx(custom_minimum_size.y, height):
		# The width is the HUD's (its portrait strip sets it); keep it.
		custom_minimum_size = Vector2(custom_minimum_size.x, height)


func _draw() -> void:
	if goals.is_empty():
		return
	var face: Font = ThemePalette.font()
	var layout: Dictionary = _layout(size.x)
	var font_px: int = layout["px"]
	var line_h: float = float(layout["line_h"])
	var baseline: float = line_h * 0.5 + (face.get_ascent(font_px) - face.get_descent(font_px)) * 0.5
	var rtl: bool = is_layout_rtl()
	var parts: PackedStringArray = sentence_parts()
	var heading_w: float = float(layout["heading_w"])
	var tail_w: float = float(layout["tail_w"])
	var heading_x: float = size.x - heading_w if rtl else 0.0
	if not parts[0].is_empty():
		draw_string(face, Vector2(heading_x, baseline), parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, ThemePalette.text_dim())
	var entries: Array[Rect2] = []
	entries.assign(layout["entries"])
	var names: Array[PackedStringArray] = []
	names.assign(layout["lines"])
	var mark: float = _mark_size(font_px)
	for index: int in mini(entries.size(), goals.size()):
		var rect: Rect2 = entries[index]
		var combo_id: StringName = goals[index]
		var finished: bool = is_done(combo_id)
		var last: bool = index == goals.size() - 1
		var ink: Color = ThemePalette.good() if finished else ThemePalette.text()
		var row_y: float = rect.position.y
		for i: int in names[index].size():
			var text: String = names[index][i]
			var name_w: float = _text_width(text, font_px)
			var text_x: float = rect.end.x - name_w if rtl else rect.position.x
			row_y = rect.position.y + line_h * float(i)
			draw_string(face, Vector2(text_x, row_y + baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, ink)
			if i == names[index].size() - 1:
				# The mark after the name (left of it right to left).
				var mark_x: float = text_x - NAME_GAP - mark * 0.5 if rtl else text_x + name_w + NAME_GAP + mark * 0.5
				_draw_mark(Vector2(mark_x, row_y + line_h * 0.5), mark * 0.5, finished)
		if last and tail_w > 0.0:
			var tail_x: float = rect.position.x if rtl else rect.end.x - tail_w
			draw_string(face, Vector2(tail_x, row_y + baseline), parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, ThemePalette.text_dim())
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


func _draw_mark(center: Vector2, radius: float, finished: bool) -> void:
	if finished:
		draw_circle(center, radius * 0.9, UiStyle.color(&"light.solus"), true, -1.0, true)
		var cut: Color = ThemePalette.panel()
		var a: Vector2 = center + Vector2(-radius * 0.42, 0.0)
		var b: Vector2 = center + Vector2(-radius * 0.1, radius * 0.34)
		var c: Vector2 = center + Vector2(radius * 0.46, -radius * 0.36)
		draw_polyline(PackedVector2Array([a, b, c]), cut, maxf(1.6, radius * 0.26), true)
	else:
		draw_arc(center, radius * 0.8, 0.0, TAU, 24, ThemePalette.text_dim(), maxf(2.0, radius * 0.25), true)
