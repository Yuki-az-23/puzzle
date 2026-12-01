extends RefCounted
## HudIcons: the HUD's (and the title's) icons, drawn in code as strokes
## (spec "simpler start", task 9). No image file, no font glyph: every icon is
## a few polylines in a square, so it is sharp at every font scale and takes
## its colour from the button it sits on.
##
##     const HudIcons := preload("res://src/ui/hud_icons.gd")
##     HudIcons.attach(menu_button, &"menu")               # a round icon button
##     HudIcons.attach_with_word(pulse_button, &"play", I18n.t("Pulse"))
##     HudIcons.set_word(pulse_button, "")                 # the icon alone
##     HudIcons.attach_labelled(levels_button, &"levels", I18n.t("Levels"))
##
## IDS        menu (three lines), restart (a circular arrow), settings (a
##            gear with six teeth), hint (a bulb), tutorial (? in a circle),
##            rewind (an arrow turning back), to_first (a bar and a triangle
##            pointing back), rotate (an arrow round a dot), remove (a cross),
##            skip (a triangle pointing forward and a bar), play (a
##            triangle), levels (a 2 x 2 grid), quit (a door with an arrow),
##            notes (a page with a folded corner and three written lines; the
##            board's Notes toggle, spec 15.34 draft; it means no time, and
##            like every icon it is never mirrored).
## strokes()  the pure picture: polylines inside the largest square centred
##            in `rect`, from the rect alone. It ignores layout direction on
##            purpose: arrows that mean time (play, skip, rewind, to_first)
##            point the same way in Hebrew.
## THREE FORMS (one per call; attaching again changes the id or the word)
##   attach()            text "", the round BUTTON_ICON pill (44 px square at
##                       least, UiStyle.icon_button_side()), SIZE_SHRINK_CENTER;
##                       the icon in the middle 60% of the button.
##   attach_with_word()  the icon, then the word, on one line, centred; the
##                       button keeps its own variation (Pulse its filled
##                       pill). The button's minimum width is set to hold both
##                       (fit_width()); set_word(button, "") leaves the icon.
##                       set_sub_line(button, size, shown) reserves a line
##                       of `size` under the icon and the word (Pulse's
##                       countdown, src/ui/pulse_face.gd): its width counts
##                       in fit_width() whether shown or not (so the button
##                       keeps its width), and while shown the icon and word
##                       move up so both lines are centred together;
##                       sub_rect() is where the caller draws it.
##   attach_labelled()   the icon over one small word (the title's icon row);
##                       the button keeps its variation.
## The word is drawn by HudIcons, so the caller passes it translated
## (I18n.t()); the button's `text` stays "" and its accessibility_name is
## never touched: the caller keeps the name, and puts the key into the
## tooltip and accessibility_description (an icon button carries no keycap,
## and Button.icon is never used here, because Keycap.set_button_key()
## writes it).
## INK  ink_of(): the button's own font colour for its state (disabled,
##      pressed, hover, focus, normal), so high contrast, the colour-blind
##      modes and a disabled button follow the theme.

const UiStyle := preload("res://src/ui/ui_style.gd")

## The ids, in the order of the brief.
const IDS: Array[StringName] = [&"menu", &"restart", &"settings", &"hint", &"tutorial", &"rewind", &"to_first", &"rotate", &"remove", &"skip", &"play", &"levels", &"quit", &"notes"]
## The meta that marks an icon button (it holds the button's Painter).
const META: StringName = &"hud_icon"
## The part of an icon button's smaller side the icon takes.
const ICON_SHARE: float = 0.6
## Icon side of the word forms, as a share of the button's font size.
const WORD_ICON_SHARE: float = 0.9
## Gap between the icon and the word, as a share of the font size.
const WORD_GAP_SHARE: float = 0.4
## Text size of the labelled form's word before the font scale.
const LABEL_PX: int = 12

const FORM_ICON: StringName = &"icon"
const FORM_WORD: StringName = &"word"
const FORM_LABELLED: StringName = &"labelled"


## What an attached button draws; kept in the button's META.
class Painter extends RefCounted:
	var button: Button = null
	var id: StringName = &""
	var word: String = ""
	var form: StringName = &"icon"
	## The word form's reserved line under the icon and the word
	## (set_sub_line()); `sub_shown` moves the first line up for it.
	var sub_size: Vector2 = Vector2.ZERO
	var sub_shown: bool = false

	func refit() -> void:
		if button != null and form != FORM_ICON:
			HudIconsScript.refit(button)

	func paint() -> void:
		if button == null:
			return
		var ink: Color = HudIconsScript.ink_of(button)
		var area: Rect2 = Rect2(Vector2.ZERO, button.size)
		if form == FORM_ICON:
			var side: float = minf(area.size.x, area.size.y) * ICON_SHARE
			var rect: Rect2 = Rect2(area.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))
			HudIconsScript.draw_icon(button, id, rect, ink, HudIconsScript.stroke_width(side))
		elif form == FORM_WORD:
			var font: Font = button.get_theme_font(&"font")
			var px: int = button.get_theme_font_size(&"font_size")
			var side: float = HudIconsScript.word_icon_side(button)
			var total: float = HudIconsScript._first_line_width(button)
			var x: float = roundf((area.size.x - total) * 0.5)
			var mid: float = HudIconsScript.word_line_mid(button)
			var rect: Rect2 = Rect2(Vector2(x, roundf(mid - side * 0.5)), Vector2(side, side))
			HudIconsScript.draw_icon(button, id, rect, ink, HudIconsScript.stroke_width(side))
			if not word.is_empty():
				var baseline: float = mid + (font.get_ascent(px) - font.get_descent(px)) * 0.5
				button.draw_string(font, Vector2(x + side + roundf(float(px) * WORD_GAP_SHARE), baseline).round(), word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
		else:
			var font: Font = button.get_theme_font(&"font")
			var px: int = UiStyle.text_px(LABEL_PX)
			var side: float = HudIconsScript.label_icon_side()
			var gap: float = float(UiStyle.px(3))
			var line: float = ceilf(font.get_height(px))
			var top: float = roundf((area.size.y - (side + gap + line)) * 0.5)
			var rect: Rect2 = Rect2(Vector2(roundf((area.size.x - side) * 0.5), top), Vector2(side, side))
			HudIconsScript.draw_icon(button, id, rect, ink, HudIconsScript.stroke_width(side))
			if not word.is_empty():
				var width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
				button.draw_string(font, Vector2((area.size.x - width) * 0.5, top + side + gap + font.get_ascent(px)).round(), word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)


const HudIconsScript := preload("res://src/ui/hud_icons.gd")


# ----------------------------------------------------------------------------
# The pictures
# ----------------------------------------------------------------------------

## The polylines of icon `id` inside `rect` (the largest square centred in
## it); [] for an unknown id. Pure: no node, no layout direction.
static func strokes(id: StringName, rect: Rect2) -> Array[PackedVector2Array]:
	var unit: Array[PackedVector2Array] = _unit_strokes(id)
	var side: float = minf(absf(rect.size.x), absf(rect.size.y))
	var origin: Vector2 = rect.abs().position + (rect.abs().size - Vector2(side, side)) * 0.5
	var out: Array[PackedVector2Array] = []
	for line: PackedVector2Array in unit:
		var placed: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in line:
			placed.append(origin + point * side)
		out.append(placed)
	return out


## Draws icon `id` in `rect` on `canvas` with lines `width` px wide.
static func draw_icon(canvas: CanvasItem, id: StringName, rect: Rect2, ink: Color, width: float) -> void:
	for line: PackedVector2Array in strokes(id, rect):
		canvas.draw_polyline(line, ink, width, true)
		# Round ends and joints, so a thick stroke has no notches.
		for point: Vector2 in [line[0], line[line.size() - 1]]:
			canvas.draw_circle(point, width * 0.5, ink, true, -1.0, true)


## The line width for an icon `side` px square.
static func stroke_width(side: float) -> float:
	return maxf(1.5, roundf(side * 0.09 * 2.0) * 0.5)


## The strokes of `id` in the unit square (y down), kept 0.08 from its edges
## so a thick line stays inside.
static func _unit_strokes(id: StringName) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match id:
		&"menu":
			for y: float in [0.25, 0.5, 0.75]:
				out.append(PackedVector2Array([Vector2(0.15, y), Vector2(0.85, y)]))
		&"restart":
			# A circle open at the top right, its arrowhead at the open end.
			var arc: PackedVector2Array = _arc(Vector2(0.5, 0.52), 0.32, -60.0, 230.0)
			out.append(arc)
			var end: Vector2 = arc[0]
			out.append(PackedVector2Array([end + Vector2(-0.16, -0.04), end, end + Vector2(-0.02, 0.16)]))
		&"settings":
			# Six teeth: each a flat top on the outer circle between two
			# notches on the inner one, and a hub.
			var gear: PackedVector2Array = PackedVector2Array()
			for tooth: int in 6:
				var a: float = float(tooth) * 60.0
				gear.append(_polar(Vector2(0.5, 0.5), 0.29, a - 22.0))
				gear.append(_polar(Vector2(0.5, 0.5), 0.41, a - 13.0))
				gear.append(_polar(Vector2(0.5, 0.5), 0.41, a + 13.0))
				gear.append(_polar(Vector2(0.5, 0.5), 0.29, a + 22.0))
			gear.append(gear[0])
			out.append(gear)
			out.append(_arc(Vector2(0.5, 0.5), 0.12, 0.0, 360.0))
		&"hint":
			# A bulb: a round top open at the bottom, its neck, two base lines.
			var bulb: PackedVector2Array = _arc(Vector2(0.5, 0.4), 0.27, 135.0, 405.0)
			var glass: PackedVector2Array = PackedVector2Array([Vector2(0.4, 0.68)])
			glass.append_array(bulb)
			glass.append(Vector2(0.6, 0.68))
			out.append(glass)
			out.append(PackedVector2Array([Vector2(0.39, 0.76), Vector2(0.61, 0.76)]))
			out.append(PackedVector2Array([Vector2(0.43, 0.86), Vector2(0.57, 0.86)]))
		&"tutorial":
			out.append(_arc(Vector2(0.5, 0.5), 0.42, 0.0, 360.0))
			var hook: PackedVector2Array = _arc(Vector2(0.5, 0.38), 0.12, 180.0, 405.0)
			hook.append(Vector2(0.5, 0.58))
			out.append(hook)
			out.append(PackedVector2Array([Vector2(0.5, 0.7), Vector2(0.5, 0.72)]))
		&"rewind":
			# An arrow over the top from the right, turning back to the left.
			var arc: PackedVector2Array = _arc(Vector2(0.52, 0.56), 0.3, 0.0, -180.0)
			var tail: PackedVector2Array = PackedVector2Array([Vector2(0.82, 0.78)])
			tail.append_array(arc)
			out.append(tail)
			var tip: Vector2 = arc[arc.size() - 1] + Vector2(0.0, 0.08)
			out.append(PackedVector2Array([tip + Vector2(-0.12, -0.12), tip, tip + Vector2(0.12, -0.12)]))
		&"to_first":
			out.append(PackedVector2Array([Vector2(0.2, 0.25), Vector2(0.2, 0.75)]))
			out.append(PackedVector2Array([Vector2(0.78, 0.25), Vector2(0.34, 0.5), Vector2(0.78, 0.75), Vector2(0.78, 0.25)]))
		&"rotate":
			out.append(_arc(Vector2(0.5, 0.5), 0.05, 0.0, 360.0))
			var arc: PackedVector2Array = _arc(Vector2(0.5, 0.5), 0.33, 150.0, 420.0)
			out.append(arc)
			var end: Vector2 = arc[arc.size() - 1]
			out.append(PackedVector2Array([end + Vector2(-0.15, 0.0), end, end + Vector2(0.02, 0.15)]))
		&"remove":
			out.append(PackedVector2Array([Vector2(0.22, 0.22), Vector2(0.78, 0.78)]))
			out.append(PackedVector2Array([Vector2(0.78, 0.22), Vector2(0.22, 0.78)]))
		&"skip":
			out.append(PackedVector2Array([Vector2(0.22, 0.25), Vector2(0.66, 0.5), Vector2(0.22, 0.75), Vector2(0.22, 0.25)]))
			out.append(PackedVector2Array([Vector2(0.8, 0.25), Vector2(0.8, 0.75)]))
		&"play":
			out.append(PackedVector2Array([Vector2(0.28, 0.2), Vector2(0.8, 0.5), Vector2(0.28, 0.8), Vector2(0.28, 0.2)]))
		&"levels":
			for row: float in [0.15, 0.55]:
				for column: float in [0.15, 0.55]:
					out.append(PackedVector2Array([Vector2(column, row), Vector2(column + 0.3, row), Vector2(column + 0.3, row + 0.3), Vector2(column, row + 0.3), Vector2(column, row)]))
		&"notes":
			# A page whose top right corner is folded, and three written lines.
			out.append(PackedVector2Array([Vector2(0.62, 0.14), Vector2(0.22, 0.14), Vector2(0.22, 0.86), Vector2(0.78, 0.86), Vector2(0.78, 0.3), Vector2(0.62, 0.14), Vector2(0.62, 0.3), Vector2(0.78, 0.3)]))
			for y: float in [0.46, 0.6, 0.74]:
				out.append(PackedVector2Array([Vector2(0.33, y), Vector2(0.67 if y < 0.7 else 0.55, y)]))
		&"quit":
			out.append(PackedVector2Array([Vector2(0.55, 0.32), Vector2(0.55, 0.18), Vector2(0.18, 0.18), Vector2(0.18, 0.82), Vector2(0.55, 0.82), Vector2(0.55, 0.68)]))
			out.append(PackedVector2Array([Vector2(0.4, 0.5), Vector2(0.88, 0.5)]))
			out.append(PackedVector2Array([Vector2(0.74, 0.36), Vector2(0.88, 0.5), Vector2(0.74, 0.64)]))
	return out


static func _polar(center: Vector2, radius: float, degrees: float) -> Vector2:
	var a: float = deg_to_rad(degrees)
	return center + Vector2(cos(a), sin(a)) * radius


## Points of an arc from `from` to `to` degrees (0 = right, 90 = down).
static func _arc(center: Vector2, radius: float, from: float, to: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var steps: int = maxi(4, ceili(absf(to - from) / 15.0))
	for index: int in steps + 1:
		out.append(_polar(center, radius, lerpf(from, to, float(index) / float(steps))))
	return out


# ----------------------------------------------------------------------------
# Buttons
# ----------------------------------------------------------------------------

## Makes `button` a round icon button showing `id` (FORMS in the header).
static func attach(button: Button, id: StringName) -> void:
	var painter: Painter = _painter(button)
	painter.id = id
	painter.word = ""
	painter.form = FORM_ICON
	button.text = ""
	button.theme_type_variation = UiStyle.BUTTON_ICON
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2.ZERO
	button.queue_redraw()


## The icon, then `word` (already translated), on one line.
static func attach_with_word(button: Button, id: StringName, word: String) -> void:
	var painter: Painter = _painter(button)
	painter.id = id
	painter.form = FORM_WORD
	button.text = ""
	set_word(button, word)


## The icon over one small `word` (already translated).
static func attach_labelled(button: Button, id: StringName, word: String) -> void:
	var painter: Painter = _painter(button)
	painter.id = id
	painter.form = FORM_LABELLED
	button.text = ""
	set_word(button, word)


## Changes the word of a word or labelled form ("" leaves the icon alone) and
## the button's minimum width (its height too in the labelled form).
static func set_word(button: Button, word: String) -> void:
	if not button.has_meta(META):
		return
	var painter: Painter = button.get_meta(META) as Painter
	painter.word = word
	refit(button)
	button.queue_redraw()


## Sets the word or labelled form's minimum size from its theme. Out of the
## tree the theme is not the window's (the sizes would be the engine's
## defaults), so it waits: the painter fits it again when the button enters
## the tree and when its theme changes.
static func refit(button: Button) -> void:
	if not button.has_meta(META) or not button.is_inside_tree():
		return
	var painter: Painter = button.get_meta(META) as Painter
	if painter.form == FORM_WORD:
		button.custom_minimum_size.x = fit_width(button)
	elif painter.form == FORM_LABELLED:
		button.custom_minimum_size = labelled_size(button)


## Reserves a line of `size` under a word form's icon and word (FORMS in the
## header); `shown` moves the first line up for it. A zero size removes it.
static func set_sub_line(button: Button, size: Vector2, shown: bool) -> void:
	if not button.has_meta(META):
		return
	var painter: Painter = button.get_meta(META) as Painter
	var fit: bool = not painter.sub_size.is_equal_approx(size)
	painter.sub_size = size
	painter.sub_shown = shown and size.y > 0.0
	if fit:
		refit(button)
	button.queue_redraw()


## Where a word form's reserved line is drawn: the button's width, under the
## icon and the word; Rect2() while it is not shown.
static func sub_rect(button: Button) -> Rect2:
	if not button.has_meta(META):
		return Rect2()
	var painter: Painter = button.get_meta(META) as Painter
	if not painter.sub_shown:
		return Rect2()
	var line: float = _word_line_height(button)
	var top: float = roundf((button.size.y - line - painter.sub_size.y) * 0.5)
	return Rect2(0.0, top + line, button.size.x, painter.sub_size.y)


## The vertical middle of a word form's first line (the icon and the word):
## the button's middle, or higher while a reserved line is shown under it.
static func word_line_mid(button: Button) -> float:
	var painter: Painter = button.get_meta(META) as Painter if button.has_meta(META) else null
	if painter == null or not painter.sub_shown:
		return button.size.y * 0.5
	var line: float = _word_line_height(button)
	return roundf((button.size.y - line - painter.sub_size.y) * 0.5) + line * 0.5


static func _word_line_height(button: Button) -> float:
	var font: Font = button.get_theme_font(&"font")
	var px: int = button.get_theme_font_size(&"font_size")
	return maxf(word_icon_side(button), ceilf(font.get_height(px)))


## Changes the icon of an attached button.
static func set_icon(button: Button, id: StringName) -> void:
	if button.has_meta(META):
		(button.get_meta(META) as Painter).id = id
		button.queue_redraw()


## The icon id of `button`, &"" when it is not an icon button.
static func icon_of(button: Control) -> StringName:
	return (button.get_meta(META) as Painter).id if button.has_meta(META) else &""


## The word drawn on `button` ("" for none).
static func word_of(button: Control) -> String:
	return (button.get_meta(META) as Painter).word if button.has_meta(META) else ""


## True for a round icon button (attach()), false for the word forms.
static func is_icon_only(button: Control) -> bool:
	return button.has_meta(META) and (button.get_meta(META) as Painter).form == FORM_ICON


## The ink of `button` for its state: its own theme font colour.
static func ink_of(button: Button) -> Color:
	if button.disabled:
		return button.get_theme_color(&"font_disabled_color")
	match button.get_draw_mode():
		BaseButton.DRAW_PRESSED:
			return button.get_theme_color(&"font_pressed_color")
		BaseButton.DRAW_HOVER_PRESSED:
			return button.get_theme_color(&"font_hover_pressed_color")
		BaseButton.DRAW_HOVER:
			return button.get_theme_color(&"font_hover_color")
	if button.has_focus():
		return button.get_theme_color(&"font_focus_color")
	return button.get_theme_color(&"font_color")


## Icon side of the word form: a little under the button's font size.
static func word_icon_side(button: Button) -> float:
	return roundf(float(button.get_theme_font_size(&"font_size")) * WORD_ICON_SHARE)


## Icon side of the labelled form.
static func label_icon_side() -> float:
	return float(UiStyle.px(22))


## Width of what the word form draws: the icon, the gap and the word, or the
## reserved line under them when that is wider (set_sub_line()).
static func content_width(button: Button) -> float:
	var reserved: float = (button.get_meta(META) as Painter).sub_size.x if button.has_meta(META) else 0.0
	return maxf(_first_line_width(button), reserved)


static func _first_line_width(button: Button) -> float:
	var side: float = word_icon_side(button)
	var word: String = word_of(button)
	if word.is_empty():
		return side
	var px: int = button.get_theme_font_size(&"font_size")
	var font: Font = button.get_theme_font(&"font")
	return side + roundf(float(px) * WORD_GAP_SHARE) + ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)


## Width the word form needs: its content plus the button box's side margins,
## never under UiStyle.SIZE_TARGET.
static func fit_width(button: Button) -> float:
	var box: StyleBox = button.get_theme_stylebox(&"normal")
	var margins: float = 0.0 if box == null else box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	return maxf(UiStyle.SIZE_TARGET, ceilf(content_width(button) + margins))


## Size the labelled form needs: the icon over the word, with room round them.
static func labelled_size(button: Button) -> Vector2:
	var font: Font = button.get_theme_font(&"font")
	var px: int = UiStyle.text_px(LABEL_PX)
	var word: String = word_of(button)
	var width: float = 0.0 if word.is_empty() else font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var side: float = label_icon_side()
	var tall: float = side + float(UiStyle.px(3)) + ceilf(font.get_height(px)) + float(UiStyle.px(6)) * 2.0
	return Vector2(maxf(UiStyle.icon_button_side(), ceilf(maxf(side, width) + float(UiStyle.px(8)) * 2.0)), maxf(UiStyle.icon_button_side(), ceilf(tall)))


static func _painter(button: Button) -> Painter:
	if button.has_meta(META):
		return button.get_meta(META) as Painter
	var painter: Painter = Painter.new()
	painter.button = button
	button.set_meta(META, painter)
	button.draw.connect(painter.paint)
	button.tree_entered.connect(painter.refit)
	button.theme_changed.connect(painter.refit)
	return painter
