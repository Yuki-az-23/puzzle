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
##     HudIcons.attach_labelled(hint_button, &"hint", I18n.t("Hint"), 1.0)  # the HUD's low pill
##     HudIcons.set_pill(hint_button, "", 1.0)             # round again
##
## IDS        menu (three lines), restart (a ring open on the right that
##            turns clockwise into an arrowhead), settings (two slider
##            tracks, each with a filled knob at a different place; the
##            owner's choice over the gear, 2026-12-03), hint (a bulb), tutorial (a "?": hook, stem and a dot;
##            no ring, the pill is one), rewind (an arrow up, over the top
##            and down on the left), to_first (a bar and a triangle pointing
##            back), skip (a triangle pointing forward and
##            a bar), play (a triangle), levels (2 x 2 dots), quit (a door
##            with an arrow leaving it), notes (a page with a cut corner and
##            two written lines; the board's Notes toggle, spec 15.34; it
##            means no time, and like every icon it is never mirrored).
## strokes()  the pure picture: polylines inside the largest square centred
##            in `rect`, from the rect alone. It ignores layout direction on
##            purpose: arrows that mean time (play, skip, rewind, to_first)
##            point the same way in Hebrew.
## dots()     the picture's filled dots (x, y, radius), placed the same way;
##            an icon may be dots only (levels).
## draw_icon() draws both: each polyline with round ends and round joints
##            (round_points()), each dot filled.
## ink_box()  the box round both (centre lines and dot discs), placed the
##            same way; a caller adds half the stroke. The Observer's ready
##            triangle (GridCell READY) is the play strokes, fitted by it.
## THE BOX (tests/unit/test_hud_icons.gd holds it for every id but the one
##            in its BOX_EXCEPTIONS, hint: the owner keeps the bulb as it
##            is, 2026-12-03): a stroke is STROKE_SHARE (9%) of the side. No detail is
##            finer than the stroke: two strokes that do not meet keep 2.2
##            strokes between their centre lines, and strokes that meet do
##            so at 37 degrees or more. Every icon is the same optical size:
##            the box round its centre lines and dots has its middle within
##            0.04 of (0.5, 0.5) and its longer side from 0.56 to 0.72.
## THE FORMS (one per call; attaching again changes the id or the word)
##   attach()            text "", the round BUTTON_ICON pill, 44 px square at
##                       least, SIZE_SHRINK_CENTER; the icon in the middle 60%
##                       of the button. With a control scale it is that scale's
##                       size (pill_side()); without one it follows the font
##                       scale (UiStyle.icon_button_side()).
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
##                       share_labelled_width(buttons) makes a row of them
##                       one width, the widest word's.
##   attach_labelled() with a control scale: THE LOW PILL of the board
##                       screen (E5, mobile audit design 2026-12-22): a
##                       BUTTON_ICON pill exactly as high as the round button
##                       of that scale, the icon smaller at its top and the
##                       word small under it, as wide as the word asks
##                       (pill_size()). set_pill(button, word, scale) changes
##                       the word and the scale; with no word it is the round
##                       button. The word is drawn by a child Control named
##                       IconWord (never a Label: the page's screen reader
##                       layer would read the button twice). Nothing depends
##                       on whether that child is visible, and HudIcons never
##                       shows or hides it: its user may hide it and draw
##                       something else in its place (the hint's pips).
## Every word is drawn by HudIcons, so the caller passes it translated
## (I18n.t()); the button's `text` stays "" and its accessibility_name is
## never touched: the caller keeps the name, and puts the key into the
## tooltip and accessibility_description (an icon button carries no keycap,
## and Button.icon is never used here, because Keycap.set_button_key()
## writes it).
## INK  ink_of(): the button's own font colour for its state (disabled,
##      pressed, hover, focus, normal), so high contrast, the colour-blind
##      modes and a disabled button follow the theme.

const UiStyle := preload("res://src/ui/ui_style.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")

## The most icon meshes kept (icon_mesh()): a screen has about a dozen, each
## in one or two inks.
const KEEP: int = 48
static var _kept: Dictionary[int, LineMesh] = {}

## The ids, in the order of the brief.
const IDS: Array[StringName] = [&"menu", &"restart", &"settings", &"hint", &"tutorial", &"rewind", &"to_first", &"skip", &"play", &"levels", &"quit", &"notes"]
## settings: the two tracks' heights, each knob's place along its track
## and the knobs' radius (unit square; a knob is filled, over its track).
const SETTINGS_TRACKS: Array[float] = [0.34, 0.66]
const SETTINGS_KNOBS: Array[float] = [0.37, 0.63]
const SETTINGS_KNOB_R: float = 0.13
## The meta that marks an icon button (it holds the button's Painter).
const META: StringName = &"hud_icon"
## The part of an icon button's smaller side the icon takes.
const ICON_SHARE: float = 0.6
## Icon side of the word forms, as a share of the button's font size.
const WORD_ICON_SHARE: float = 0.9
## Gap between the icon and the word, as a share of the font size.
const WORD_GAP_SHARE: float = 0.4
## A stroke's width as a share of the icon's side: the brand capsule's weight.
const STROKE_SHARE: float = 0.09
## Length of an arrowhead's arm in the unit square.
const ARROW_ARM: float = 0.16
## A joint that turns by more than this is rounded (round_points()).
const ROUND_TURN_DEG: float = 20.0
## Text size of the labelled form's word before the font scale.
const LABEL_PX: int = 12
## THE LOW PILL, as shares of its height: the icon's side and top, the word's
## baseline; and the word's side padding at control scale 1.0 (it keeps the
## word inside the pill's round ends).
const PILL_ICON_SHARE: float = 0.46
const PILL_ICON_TOP: float = 0.1
const PILL_BASELINE: float = 0.8
const PILL_WORD_PAD: float = 8.0
## The name of the low pill's child that draws the word.
const WORD_NODE: StringName = &"IconWord"

const FORM_ICON: StringName = &"icon"
const FORM_WORD: StringName = &"word"
const FORM_LABELLED: StringName = &"labelled"
const FORM_PILL: StringName = &"pill"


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
	## The labelled form's row (share_labelled_width()): weak references to
	## the buttons whose widest word sets this button's width.
	var peers: Array[WeakRef] = []
	## The control scale of a round button or a low pill; 0 = the font scale.
	var scale: float = 0.0

	func refit() -> void:
		if button != null:
			HudIconsScript.refit(button)

	func paint() -> void:
		if button == null:
			return
		var ink: Color = HudIconsScript.ink_of(button)
		var area: Rect2 = Rect2(Vector2.ZERO, button.size)
		if form == FORM_ICON or form == FORM_PILL:
			var rect: Rect2 = HudIconsScript.pill_icon_rect(area.size, form == FORM_PILL)
			HudIconsScript.draw_icon(button, id, rect, ink, HudIconsScript.stroke_width(rect.size.x))
			var child: Control = button.get_node_or_null(NodePath(WORD_NODE)) as Control
			if child != null:
				child.queue_redraw()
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


## Draws the low pill's word (THE LOW PILL in the header), in the ink of its
## button's state; the painter asks for a redraw whenever the button draws.
class IconWord extends Control:
	var button: Button = null

	func _init(p_button: Button = null) -> void:
		button = p_button
		name = WORD_NODE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if button == null or not button.has_meta(META):
			return
		var painter: Painter = button.get_meta(META) as Painter
		if painter.form != FORM_PILL or painter.word.is_empty():
			return
		var place: Rect2 = HudIconsScript.pill_word_rect(painter.word, painter.scale, size)
		draw_string(HudIconsScript.pill_font(), Vector2(place.position.x, place.end.y).round(), painter.word,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, HudIconsScript.pill_word_px(painter.scale), HudIconsScript.ink_of(button))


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


## The filled dots of icon `id` inside `rect`: each a Vector3 (x, y, radius),
## placed like strokes(). Most icons have none; [] for an unknown id.
static func dots(id: StringName, rect: Rect2) -> Array[Vector3]:
	var side: float = minf(absf(rect.size.x), absf(rect.size.y))
	var origin: Vector2 = rect.abs().position + (rect.abs().size - Vector2(side, side)) * 0.5
	var out: Array[Vector3] = []
	for dot: Vector3 in _unit_dots(id):
		out.append(Vector3(origin.x + dot.x * side, origin.y + dot.y * side, dot.z * side))
	return out


## The box round the centre lines and dots of icon `id` placed in `rect`
## (strokes(), dots(); a dot counts as its disc). Half the stroke is the
## caller's to add. Rect2() for an unknown id. Pure.
static func ink_box(id: StringName, rect: Rect2) -> Rect2:
	var box: Rect2 = Rect2()
	var started: bool = false
	for line: PackedVector2Array in strokes(id, rect):
		for point: Vector2 in line:
			box = box.expand(point) if started else Rect2(point, Vector2.ZERO)
			started = true
	for dot: Vector3 in dots(id, rect):
		var disc: Rect2 = Rect2(dot.x - dot.z, dot.y - dot.z, dot.z * 2.0, dot.z * 2.0)
		box = box.merge(disc) if started else disc
		started = true
	return box


## Draws icon `id` in `rect` on `canvas` with lines `width` px wide.
static func draw_icon(canvas: CanvasItem, id: StringName, rect: Rect2, ink: Color, width: float) -> void:
	icon_mesh(id, rect, ink, width).draw(canvas)


## That icon as one triangle list, so one draw call (audit 2026-12-22; it
## was three a stroke and two a round end). The last KEEP icons are kept.
static func icon_mesh(id: StringName, rect: Rect2, ink: Color, width: float) -> LineMesh:
	var key: int = hash([id, rect, ink, width])
	if _kept.has(key):
		return _kept[key]
	var mesh: LineMesh = LineMesh.new()
	for line: PackedVector2Array in strokes(id, rect):
		mesh.soft_line(line, ink, width)
		# Round ends and joints, so a thick stroke has no notches.
		for point: Vector2 in round_points(line):
			mesh.disc(point, width * 0.5, ink)
	for dot: Vector3 in dots(id, rect):
		mesh.disc(Vector2(dot.x, dot.y), dot.z, ink)
	if _kept.size() >= KEEP:
		_kept.clear()
	_kept[key] = mesh
	return mesh


## The points of polyline `line` that draw_icon() rounds with a circle as
## wide as the stroke: both ends, and every joint that turns by more than
## ROUND_TURN_DEG (the gentle steps of an arc need none).
static func round_points(line: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	if line.is_empty():
		return out
	out.append(line[0])
	for index: int in range(1, line.size() - 1):
		var before: Vector2 = line[index] - line[index - 1]
		var after: Vector2 = line[index + 1] - line[index]
		if before.is_zero_approx() or after.is_zero_approx() or absf(rad_to_deg(before.angle_to(after))) > ROUND_TURN_DEG:
			out.append(line[index])
	if line.size() > 1:
		out.append(line[line.size() - 1])
	return out


## The line width for an icon `side` px square (STROKE_SHARE of it, the
## brand capsule's weight).
static func stroke_width(side: float) -> float:
	return maxf(1.5, roundf(side * STROKE_SHARE * 2.0) * 0.5)


## The strokes of `id` in the unit square (y down). THE BOX in the header
## says where they may lie.
static func _unit_strokes(id: StringName) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match id:
		&"menu":
			for y: float in [0.25, 0.5, 0.75]:
				out.append(PackedVector2Array([Vector2(0.15, y), Vector2(0.85, y)]))
		&"restart":
			# A ring open on the right, turning clockwise into its arrowhead.
			out.append_array(_turning_arrow())
		&"settings":
			# Two slider tracks, edge to edge; their knobs are dots
			# (_unit_dots()) at different places, so it reads as settings
			# and not as the menu's lines.
			for y: float in SETTINGS_TRACKS:
				out.append(PackedVector2Array([Vector2(0.18, y), Vector2(0.82, y)]))
		&"hint":
			# A bulb: a round top open at the bottom, its neck, two base
			# lines. Its neck and base lines are finer than THE BOX allows;
			# the owner keeps it as it is (2026-12-03).
			var bulb: PackedVector2Array = _arc(Vector2(0.5, 0.4), 0.27, 135.0, 405.0)
			var glass: PackedVector2Array = PackedVector2Array([Vector2(0.4, 0.68)])
			glass.append_array(bulb)
			glass.append(Vector2(0.6, 0.68))
			out.append(glass)
			out.append(PackedVector2Array([Vector2(0.39, 0.76), Vector2(0.61, 0.76)]))
			out.append(PackedVector2Array([Vector2(0.43, 0.86), Vector2(0.57, 0.86)]))
		&"tutorial":
			# The hook and stem of a "?"; its point is a dot (_unit_dots()).
			# No ring: the button's pill is the ring.
			var hook: PackedVector2Array = _arc(Vector2(0.5, 0.36), 0.16, 180.0, 405.0)
			hook.append(Vector2(0.5, 0.57))
			out.append(hook)
		&"rewind":
			# An arrow that goes up on the right, over the top and comes
			# down on the left: back in time.
			var center: Vector2 = Vector2(0.555, 0.5)
			var line: PackedVector2Array = PackedVector2Array([center + Vector2(0.26, 0.26)])
			line.append_array(_arc(center, 0.26, 0.0, -180.0))
			var tip: Vector2 = center + Vector2(-0.26, 0.26)
			line.append(tip)
			out.append(line)
			out.append(_chevron(tip, Vector2.DOWN))
		&"to_first":
			out.append(PackedVector2Array([Vector2(0.18, 0.25), Vector2(0.18, 0.75)]))
			out.append(PackedVector2Array([Vector2(0.8, 0.25), Vector2(0.4, 0.5), Vector2(0.8, 0.75), Vector2(0.8, 0.25)]))
		&"skip":
			out.append(PackedVector2Array([Vector2(0.2, 0.25), Vector2(0.6, 0.5), Vector2(0.2, 0.75), Vector2(0.2, 0.25)]))
			out.append(PackedVector2Array([Vector2(0.82, 0.25), Vector2(0.82, 0.75)]))
		&"play":
			out.append(PackedVector2Array([Vector2(0.27, 0.2), Vector2(0.79, 0.5), Vector2(0.27, 0.8), Vector2(0.27, 0.2)]))
		&"levels":
			# Four dots only (_unit_dots()).
			pass
		&"notes":
			# A page whose top right corner is cut, and two written lines.
			out.append(PackedVector2Array([Vector2(0.68, 0.15), Vector2(0.18, 0.15), Vector2(0.18, 0.85), Vector2(0.82, 0.85), Vector2(0.82, 0.29), Vector2(0.68, 0.15)]))
			for y: float in [0.43, 0.64]:
				out.append(PackedVector2Array([Vector2(0.38, y), Vector2(0.62, y)]))
		&"quit":
			# A door open to the right (its jambs short, so the arrow has
			# room) and an arrow leaving through it.
			out.append(PackedVector2Array([Vector2(0.52, 0.28), Vector2(0.52, 0.18), Vector2(0.16, 0.18), Vector2(0.16, 0.82), Vector2(0.52, 0.82), Vector2(0.52, 0.72)]))
			out.append(PackedVector2Array([Vector2(0.38, 0.5), Vector2(0.86, 0.5)]))
			out.append(_chevron(Vector2(0.86, 0.5), Vector2.RIGHT))
	return out


## The filled dots of `id` in the unit square: Vector3 (x, y, radius).
static func _unit_dots(id: StringName) -> Array[Vector3]:
	var out: Array[Vector3] = []
	match id:
		&"levels":
			for y: float in [0.31, 0.69]:
				for x: float in [0.31, 0.69]:
					out.append(Vector3(x, y, 0.1))
		&"tutorial":
			out.append(Vector3(0.5, 0.8, 0.055))
		&"settings":
			for index: int in SETTINGS_TRACKS.size():
				out.append(Vector3(SETTINGS_KNOBS[index], SETTINGS_TRACKS[index], SETTINGS_KNOB_R))
	return out


## An arrowhead: two ARROW_ARM arms from `tip`, 45 degrees either side of
## the way back from `heading` (a unit vector).
static func _chevron(tip: Vector2, heading: Vector2) -> PackedVector2Array:
	var back: Vector2 = -heading * ARROW_ARM
	return PackedVector2Array([tip + back.rotated(deg_to_rad(-45.0)), tip, tip + back.rotated(deg_to_rad(45.0))])


## A ring of radius 0.30 round the middle, open on one side, that turns
## clockwise and leaves the circle straight along its tangent into an
## arrowhead (so the head stands clear of the ring), open on the right.
static func _turning_arrow() -> Array[PackedVector2Array]:
	var center: Vector2 = Vector2(0.5, 0.5)
	var ring: PackedVector2Array = _arc(center, 0.3, 35.0, 315.0)
	var heading: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(45.0))
	var tip: Vector2 = ring[ring.size() - 1] + heading * 0.21
	ring.append(tip)
	return [ring, _chevron(tip, heading)]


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

## Makes `button` a round icon button showing `id` (FORMS in the header), as
## large as `control_scale` asks (0: as the font scale does).
static func attach(button: Button, id: StringName, control_scale: float = 0.0) -> void:
	var painter: Painter = _painter(button)
	painter.id = id
	painter.word = ""
	painter.form = FORM_ICON
	painter.scale = control_scale
	button.text = ""
	button.theme_type_variation = UiStyle.BUTTON_ICON
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	refit(button)
	button.queue_redraw()


## The icon, then `word` (already translated), on one line.
static func attach_with_word(button: Button, id: StringName, word: String) -> void:
	var painter: Painter = _painter(button)
	painter.id = id
	painter.form = FORM_WORD
	button.text = ""
	set_word(button, word)


## The icon over one small `word` (already translated). With a
## `control_scale` over 0 it is THE LOW PILL of the board screen.
static func attach_labelled(button: Button, id: StringName, word: String, control_scale: float = 0.0) -> void:
	if control_scale > 0.0:
		attach(button, id, control_scale)
		set_pill(button, word, control_scale)
		return
	var painter: Painter = _painter(button)
	painter.id = id
	painter.form = FORM_LABELLED
	button.text = ""
	set_word(button, word)


## Changes the word and the control scale of a round button or low pill: with
## a word it is the low pill, with "" the round button.
static func set_pill(button: Button, word: String, control_scale: float) -> void:
	if not button.has_meta(META):
		return
	var painter: Painter = button.get_meta(META) as Painter
	painter.word = word
	painter.form = FORM_ICON if word.is_empty() else FORM_PILL
	painter.scale = control_scale
	if not word.is_empty() and not button.has_node(NodePath(WORD_NODE)):
		button.add_child(IconWord.new(button))
	refit(button)
	button.queue_redraw()


## The height, and the least width, of a round button or low pill at
## `control_scale` (pure): the 44 px target grown with it, never smaller.
static func pill_side(control_scale: float) -> float:
	return maxf(UiStyle.SIZE_TARGET, roundf(UiStyle.SIZE_TARGET * control_scale))


## The size of a low pill with `word`, or of the round button with "" (pure).
static func pill_size(word: String, control_scale: float) -> Vector2:
	var side: float = pill_side(control_scale)
	if word.is_empty():
		return Vector2(side, side)
	return Vector2(maxf(side, ceilf(_pill_word_width(word, control_scale)) + 2.0 * roundf(PILL_WORD_PAD * maxf(1.0, control_scale))), side)


## The text size of a low pill's word (pure).
static func pill_word_px(control_scale: float) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, roundi(float(LABEL_PX) * control_scale))


## The font of a low pill's word: the weight of every button.
static func pill_font() -> Font:
	return UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)


## Where the word of a low pill `size` large stands (pure): its width, from
## the top of its capitals to its baseline.
static func pill_word_rect(word: String, control_scale: float, size: Vector2) -> Rect2:
	var width: float = _pill_word_width(word, control_scale)
	var capitals: float = float(pill_word_px(control_scale)) * 0.7
	var baseline: float = roundf(size.y * PILL_BASELINE)
	return Rect2((size.x - width) * 0.5, baseline - capitals, width, capitals)


## Where the icon stands in a round button or low pill `size` large (pure):
## in the middle, or smaller at the top over a word.
static func pill_icon_rect(size: Vector2, with_word: bool) -> Rect2:
	if with_word:
		var side: float = roundf(size.y * PILL_ICON_SHARE)
		return Rect2(roundf((size.x - side) * 0.5), roundf(size.y * PILL_ICON_TOP), side, side)
	var alone: float = minf(size.x, size.y) * ICON_SHARE
	return Rect2((size - Vector2(alone, alone)) * 0.5, Vector2(alone, alone))


## Where `button`, a round button or low pill, draws its icon now.
static func icon_rect(button: Button) -> Rect2:
	return pill_icon_rect(button.size, button.has_meta(META) and (button.get_meta(META) as Painter).form == FORM_PILL)


static func _pill_word_width(word: String, control_scale: float) -> float:
	return pill_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, pill_word_px(control_scale)).x


## Changes the word of a word or labelled form ("" leaves the icon alone) and
## the button's minimum width (its height too in the labelled form).
static func set_word(button: Button, word: String) -> void:
	if not button.has_meta(META):
		return
	var painter: Painter = button.get_meta(META) as Painter
	painter.word = word
	refit(button)
	button.queue_redraw()


## Sets a button's minimum size. A round button and a low pill have theirs
## from their control scale; the word and labelled forms from their theme:
## out of the tree that is not the window's (the sizes would be the engine's
## defaults), so they wait. The painter fits every form again when the button
## enters the tree and when its theme changes.
static func refit(button: Button) -> void:
	if not button.has_meta(META):
		return
	var painter: Painter = button.get_meta(META) as Painter
	if painter.form == FORM_ICON or painter.form == FORM_PILL:
		# These sizes come from their own scale, not from the theme.
		var scale: float = painter.scale if painter.scale > 0.0 else UiStyle.font_scale()
		button.custom_minimum_size = pill_size(painter.word if painter.form == FORM_PILL else "", scale)
		return
	if not button.is_inside_tree():
		return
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


## True for a round icon button (attach()), false for the forms with a word.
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


## Makes `buttons` (labelled forms) one row of one width: each is as wide as
## the widest word of them all needs, whichever of them are shown. Call it
## again with the same buttons after their words change.
static func share_labelled_width(buttons: Array[Button]) -> void:
	var peers: Array[WeakRef] = []
	for button: Button in buttons:
		if button != null and button.has_meta(META):
			peers.append(weakref(button))
	for button: Button in buttons:
		if button != null and button.has_meta(META):
			(button.get_meta(META) as Painter).peers = peers
			refit(button)


## Size the labelled form needs: the icon over the word (the widest word of
## its row, share_labelled_width()), with room round them.
static func labelled_size(button: Button) -> Vector2:
	var font: Font = button.get_theme_font(&"font")
	var px: int = UiStyle.text_px(LABEL_PX)
	var words: PackedStringArray = PackedStringArray([word_of(button)])
	for peer: WeakRef in (button.get_meta(META) as Painter).peers if button.has_meta(META) else []:
		var other: Button = peer.get_ref() as Button
		if other != null and other != button:
			words.append(word_of(other))
	var width: float = 0.0
	for word: String in words:
		if not word.is_empty():
			width = maxf(width, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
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
