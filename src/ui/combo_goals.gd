extends Control
## Required combos of the level (spec 15.4, level key "required_combos"),
## shown in the HUD's header (its own row under the count line, spec 15.34
## draft, design B.3) while the level is played. One line, the sentence
## "Needs: %s" with one entry per required combo in its slot, each the
## combo's name and then its status mark ("Needs: Full Spectrum ○"). The
## words before and after the slot are the template's own (SENTENCE). The
## entries wrap onto more rows, under the first entry, when the line is
## narrow; an entry too wide to stand beside the sentence's first words (a
## long name in a wing) goes under them, from the leading edge. Hidden on levels that require no combo.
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
## ICONS (`icons_only`, set by the HUD when the wings plan took combo_icons,
## design B.2): the sentence and the marks only, one line, no names; the
## names stay in the accessible name, the description and the tooltip, which
## do not change.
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
## The icons form (see ICONS in the header).
var icons_only: bool = false:
	set(value):
		if icons_only != value:
			icons_only = value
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
	accessibility_description = I18n.t("Combos this level needs to be won: operators acting on one particle in this order. %s") % recipe_spoken()
	tooltip_text = "%s\n%s" % [describe(), recipe_text()]
	_update_min_size()
	queue_redraw()


func _font_px() -> int:
	return ThemePalette.font_size(COMPACT_FONT if compact else BASE_FONT)


## SENTENCE: the template's text before and after its "%s" (["Needs: ",
## ""] in English).
static func sentence_parts() -> PackedStringArray:
	var template: String = I18n.t("Needs: %s")
	var at: int = template.find("%s")
	if at < 0:
		return PackedStringArray([template + " ", ""])
	return PackedStringArray([template.substr(0, at), template.substr(at + 2)])


## {line_h, heading_w (the text before the slot), tail_w (after it),
## entries: [Rect2], height} for width `width`. The last entry's rect
## carries the tail.
func _layout(width: float) -> Dictionary:
	var face: Font = ThemePalette.font()
	var font_px: int = _font_px()
	var line_h: float = face.get_height(font_px) + 2.0
	var mark: float = _mark_size()
	var parts: PackedStringArray = sentence_parts()
	var heading_w: float = face.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x
	var tail_w: float = face.get_string_size(parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x if not parts[1].is_empty() else 0.0
	var x: float = heading_w
	var y: float = 0.0
	var entries: Array[Rect2] = []
	# Whether the current row holds nothing yet (row 0 holds the sentence).
	var fresh: bool = false
	for index: int in goals.size():
		var combo_id: StringName = goals[index]
		var w: float = mark
		if not icons_only:
			w += face.get_string_size(GameTypes.combo_name(combo_id), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x + 6.0
		if index == goals.size() - 1:
			w += tail_w
		if x > heading_w and x + w > width:
			x = heading_w
			y += line_h
			fresh = true
		if x + w > width + 0.5 and x > 0.0 and w <= width + 0.5:
			# An entry too wide to stand beside the sentence's first words
			# (a long name in a wing): it goes under them, from the leading
			# edge, so it stays inside the width.
			if not fresh:
				y += line_h
			x = 0.0
		fresh = false
		entries.append(Rect2(x, y, w, line_h))
		x += w + (COMPACT_GAP if compact else GAP)
	if is_layout_rtl():
		# Right to left (Hebrew): the heading at the right, entries leftwards.
		for index: int in entries.size():
			var rect: Rect2 = entries[index]
			rect.position.x = width - rect.end.x
			entries[index] = rect
	return {"line_h": line_h, "heading_w": heading_w, "tail_w": tail_w, "entries": entries, "height": y + line_h}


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


func _mark_size() -> float:
	return maxf(12.0, float(_font_px()) * 0.85)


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
	var font_px: int = _font_px()
	var layout: Dictionary = _layout(size.x)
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
	var mark: float = _mark_size()
	for index: int in mini(entries.size(), goals.size()):
		var rect: Rect2 = entries[index]
		var combo_id: StringName = goals[index]
		var finished: bool = is_done(combo_id)
		var name_text: String = "" if icons_only else GameTypes.combo_name(combo_id)
		var name_w: float = face.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x if not icons_only else 0.0
		var last: bool = index == goals.size() - 1
		# The name leads, its mark after it (left of it right to left); in
		# the icons form the mark alone.
		var text_x: float = rect.end.x - name_w if rtl else rect.position.x
		var mark_x: float = text_x - 6.0 - mark * 0.5 if rtl else text_x + name_w + 6.0 + mark * 0.5
		if icons_only:
			mark_x = rect.end.x - mark * 0.5 if rtl else rect.position.x + mark * 0.5
		else:
			draw_string(face, Vector2(text_x, rect.position.y + baseline), name_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, ThemePalette.good() if finished else ThemePalette.text())
		_draw_mark(Vector2(mark_x, rect.position.y + line_h * 0.5), mark * 0.5, finished)
		if last and tail_w > 0.0:
			var tail_x: float = rect.position.x if rtl else rect.end.x - tail_w
			draw_string(face, Vector2(tail_x, rect.position.y + baseline), parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, ThemePalette.text_dim())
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
