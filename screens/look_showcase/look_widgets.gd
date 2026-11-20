extends RefCounted
## LookWidgets: the landing page's visual language as Godot controls, for the
## look showcase only (screens/look_showcase). Nothing in the game uses it.
##
## The values are the page's CSS (docs/landing/index.html): the custom
## properties of lines 12-54 as constants, the type of 58-66 and 173-187, the
## quiet button (304-309), the call-to-action button (370-385), the gauge
## (286-299), the slider thumb (143-162, the model for the switch) and the
## focus ring (64). Everything is round (radius 99), lines are 1 px of the
## ink at 14 %, mono labels are uppercase with wide letter spacing.
##
## Fonts are the game's bundled ones through UiStyle.font() / mono_font().
## No function here reads SettingsManager: high contrast is the `hc` argument
## (the showcase's own toggle), so the player's settings are never read or
## written. Texts are English only and are not player texts.
##
## Use: `const Widgets := preload(".../look_widgets.gd")`, then the statics
## (`label()`, `quiet_button()`, `segment()`, `row()`, `line()`) and the inner
## controls `Widgets.Cta`, `Widgets.Switch`, `Widgets.Gauge`, `Widgets.Pips`.

const UiStyle := preload("res://src/ui/ui_style.gd")

# docs/landing/index.html 14-43
const BG: Color = Color("#040405")
const INK: Color = Color("#f1f3f1")
const MUTE: Color = Color("#b8bfc3")
const DIM: Color = Color("#8f979c")
const GUILT: Color = Color("#6fdcea")
const GRIEF: Color = Color("#f3b65c")
const ORDER: Color = Color("#d6ae72")
const CHAOS: Color = Color("#b9a0ff")
const SOLUS: Color = Color("#fff4e0")
const ORDER_SOFT: Color = Color("#e0bb82")
const CHAOS_SOFT: Color = Color("#c6b2ff")
const CTA_INK: Color = Color("#06090b")
## --kin-rgb, --tide-rgb, --echo-rgb, --prism-rgb: the operators' light.
const OP_RGB: Array[Color] = [Color8(255, 112, 72), Color8(40, 226, 170), Color8(124, 138, 255), Color8(255, 96, 176)]
## --kin-ink ...: the operators' colours for text on dark.
const OP_INK: Array[Color] = [Color("#ffb8a2"), Color("#93f1d2"), Color("#bdc5ff"), Color("#ffb4da")]
## The refused-move red (not on the page; the owner's request). A rose red:
## away from Kin's orange light and from the Amplitude particle's #ef4444.
const REFUSED: Color = Color("#ff4d6a")

const TAP: float = 44.0
const MIN_TEXT: int = 12

static var _spaced: Dictionary = {}


## A font with letter spacing in em (the page's letter-spacing) at `px`.
static func spaced_font(mono: bool, weight: int, px: int, em: float) -> Font:
	var spacing: int = roundi(em * float(px))
	var key: String = "%s/%d/%d" % [mono, weight, spacing]
	if not _spaced.has(key):
		# A copy of the game's own variation (weight axis, fallbacks) with the
		# spacing added; a variation of a variation would lose the weight.
		var base: Font = UiStyle.mono_font(weight) if mono else UiStyle.font(weight)
		var variation: FontVariation = null
		if base is FontVariation:
			variation = (base as FontVariation).duplicate() as FontVariation
		else:
			variation = FontVariation.new()
			variation.base_font = base
		variation.spacing_glyph = spacing
		_spaced[key] = variation
	return _spaced[key]


static func ink(hc: bool) -> Color:
	return Color.WHITE if hc else INK


static func mute(hc: bool) -> Color:
	return Color.WHITE if hc else MUTE


static func dim(hc: bool) -> Color:
	return Color("#e6e6e6") if hc else DIM


static func line_color(hc: bool) -> Color:
	return Color.WHITE if hc else Color(INK, 0.14)


## A text in one of the page's styles: &"eyebrow" (mono 500 12, 0.22em,
## uppercase, dim), &"sub" (mono 500 12, 0.2em, uppercase, mute), &"legend"
## (mono 500 12, 0.1em, mute), &"mono" (mono 400 12, 0.06em, dim), &"body"
## (17, ink), &"h2" (700, -0.02em), &"h1" (700, -0.035em). `px` overrides the
## size; it never goes under 12.
static func label(text: String, style: StringName, hc: bool, px: int = 0) -> Label:
	var node: Label = Label.new()
	var size: int = 12
	var color: Color = ink(hc)
	var font: Font = null
	var shown: String = text
	match style:
		&"eyebrow":
			font = spaced_font(true, 500, 12, 0.22)
			color = dim(hc)
			shown = text.to_upper()
		&"sub":
			font = spaced_font(true, 500, 12, 0.2)
			color = mute(hc)
			shown = text.to_upper()
		&"legend":
			font = spaced_font(true, 500, 12, 0.1)
			color = mute(hc)
		&"mono":
			font = spaced_font(true, 400, 12, 0.06)
			color = dim(hc)
		&"h1":
			size = 46
			font = spaced_font(false, 700, maxi(px, size), -0.035)
		&"h2":
			size = 28
			font = spaced_font(false, 700, maxi(px, size), -0.02)
		_:
			size = 17
			font = UiStyle.font(400)
	if px > 0:
		size = px
	node.text = shown
	node.add_theme_font_override(&"font", font)
	node.add_theme_font_size_override(&"font_size", maxi(size, MIN_TEXT))
	node.add_theme_color_override(&"font_color", color)
	return node


## A capsule box: radius 99, an optional 1 px (or wider) border.
static func pill_box(fill: Color, border: Color, border_px: int = 1) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_px)
	box.set_corner_radius_all(99)
	box.corner_detail = 12
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.anti_aliasing = true
	return box


## The page's focus ring: 3 px white, 4 px away from the control.
static func focus_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = pill_box(Color(0, 0, 0, 0), Color.WHITE, 3)
	box.draw_center = false
	box.set_expand_margin_all(7.0)
	return box


## The page's quiet button (304-309): 44 high, 1 px ink border at 55 %, the
## ground at 60 % inside. Hover takes the page's cyan border; the page's hover
## glow is left out (a glow that appears with the pointer would be a light
## that rises in no time). `toggle`: a segment of a choice; the chosen one is
## filled with the ink at 14 % and has a 2 px ink border, so the choice is
## never colour alone.
static func quiet_button(text: String, hc: bool, toggle: bool = false) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.toggle_mode = toggle
	button.custom_minimum_size = Vector2(TAP, TAP)
	button.focus_mode = Control.FOCUS_ALL
	var border: Color = Color.WHITE if hc else Color(INK, 0.55)
	var fill: Color = Color.BLACK if hc else Color(BG, 0.6)
	var normal: StyleBoxFlat = pill_box(fill, border)
	var hover: StyleBoxFlat = pill_box(fill, Color.WHITE if hc else GUILT, 2 if hc else 1)
	var pressed: StyleBoxFlat = pill_box(Color.WHITE if hc else Color(INK, 0.14), Color.WHITE if hc else INK, 2)
	if toggle:
		for box: StyleBoxFlat in [normal, hover, pressed]:
			box.content_margin_left = 10.0
			box.content_margin_right = 10.0
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"hover_pressed", pressed)
	button.add_theme_stylebox_override(&"disabled", normal)
	button.add_theme_stylebox_override(&"focus", focus_box())
	button.add_theme_font_override(&"font", UiStyle.font(500))
	button.add_theme_font_size_override(&"font_size", 16 if not toggle else 14)
	var text_color: Color = ink(hc)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color"]:
		button.add_theme_color_override(state, text_color)
	var on_color: Color = Color.BLACK if hc else text_color
	for state: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(state, on_color)
	return button


## A row of toggle buttons, one chosen. `chosen(index)` is called on a press.
## The returned row has the buttons as children in order (set_segment()
## changes the choice without calling back).
static func segment(texts: PackedStringArray, selected: int, hc: bool, chosen: Callable) -> HBoxContainer:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 6)
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in texts.size():
		var button: Button = quiet_button(texts[i], hc, true)
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_pressed_no_signal(i == selected)
		button.pressed.connect(chosen.bind(i))
		bar.add_child(button)
	return bar


static func set_segment(bar: HBoxContainer, selected: int) -> void:
	for i: int in bar.get_child_count():
		(bar.get_child(i) as Button).set_pressed_no_signal(i == selected)


## A settings row: the text on the left, `control` on the right, 44 high.
static func row(text: String, control: Control, hc: bool) -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.custom_minimum_size = Vector2(0.0, TAP)
	var name_label: Label = label(text, &"body", hc, 16)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(name_label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(control)
	return box


## The page's 1 px row separator (280).
static func line(hc: bool) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = line_color(hc)
	rect.custom_minimum_size = Vector2(0.0, 2.0 if hc else 1.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## The outline of a capsule that fills `rect` (its shorter side is the
## diameter), clockwise from the top left, `steps` points per half circle.
static func capsule_points(rect: Rect2, steps: int = 12) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var r: float = minf(rect.size.x, rect.size.y) * 0.5
	if rect.size.x >= rect.size.y:
		var left: Vector2 = rect.position + Vector2(r, r)
		var right: Vector2 = rect.position + Vector2(rect.size.x - r, r)
		for i: int in steps + 1:
			var angle: float = -PI * 0.5 + PI * float(i) / float(steps)
			points.append(right + Vector2(cos(angle), sin(angle)) * r)
		for i: int in steps + 1:
			var angle: float = PI * 0.5 + PI * float(i) / float(steps)
			points.append(left + Vector2(cos(angle), sin(angle)) * r)
	else:
		var top: Vector2 = rect.position + Vector2(r, r)
		var bottom: Vector2 = rect.position + Vector2(r, rect.size.y - r)
		for i: int in steps + 1:
			var angle: float = PI + PI * float(i) / float(steps)
			points.append(top + Vector2(cos(angle), sin(angle)) * r)
		for i: int in steps + 1:
			var angle: float = PI * float(i) / float(steps)
			points.append(bottom + Vector2(cos(angle), sin(angle)) * r)
	return points


static func closed(points: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = points.duplicate()
	if out.size() > 0:
		out.append(out[0])
	return out


## The page's call-to-action button (370-385): 56 high, the bright
## cyan-to-amber fill, dark bold text. Its fill is drawn by a child behind it.
## The page's static glow round it is kept (it never changes); high contrast
## has a flat white fill and no glow.
class Cta extends Button:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")

	var high_contrast: bool = false

	func _init(label_text: String = "", hc: bool = false, height: float = 56.0) -> void:
		text = label_text
		high_contrast = hc
		custom_minimum_size = Vector2(TAP, maxf(height, TAP))
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		empty.content_margin_left = 28.0
		empty.content_margin_right = 28.0
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override(&"focus", Look.focus_box())
		add_theme_font_override(&"font", UiStyle.font(700))
		add_theme_font_size_override(&"font_size", 17)
		for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
			add_theme_color_override(state, Color.BLACK if hc else CTA_INK)
		var fill: Fill = Fill.new()
		fill.owner_button = self
		fill.show_behind_parent = true
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(fill)

	class Fill extends Control:
		const Look := preload("res://screens/look_showcase/look_widgets.gd")

		var owner_button: Button = null

		func _draw() -> void:
			var rect: Rect2 = Rect2(Vector2.ZERO, size)
			var hc: bool = owner_button != null and (owner_button as Cta).high_contrast
			var outline: PackedVector2Array = Look.capsule_points(rect, 14)
			if hc:
				draw_colored_polygon(outline, Color.WHITE)
				return
			# 0 0 22px rgba(guilt,.22), 0 0 60px rgba(grief,.16): a still glow
			for i: int in 8:
				var grow: float = 2.0 + float(i) * 2.6
				var fade: float = 1.0 - float(i) / 8.0
				var ring: PackedVector2Array = Look.closed(Look.capsule_points(rect.grow(grow), 14))
				draw_polyline(ring, Color(GUILT.lerp(GRIEF, float(i) / 8.0), 0.05 * fade * fade), 3.0, true)
			# linear-gradient(100deg, #8fe6f2, #f6e9cc 52%, #f6bd6a), in columns
			var stops: Array[Color] = [Color("#8fe6f2"), Color("#f6e9cc"), Color("#f6bd6a")]
			var r: float = size.y * 0.5
			var columns: int = 28
			for i: int in columns:
				var x0: float = size.x * float(i) / float(columns)
				var x1: float = size.x * float(i + 1) / float(columns)
				var h0: float = _half_height(x0, r)
				var h1: float = _half_height(x1, r)
				var c0: Color = _ramp(stops, x0 / size.x)
				var c1: Color = _ramp(stops, x1 / size.x)
				# inset 0 -10px 18px -10px rgba(120,60,0,.35): a warm shade below
				var shade: Color = Color(0.47, 0.235, 0.0)
				draw_polygon(
					PackedVector2Array([Vector2(x0, r - h0), Vector2(x1, r - h1), Vector2(x1, r + h1), Vector2(x0, r + h0)]),
					PackedColorArray([c0, c1, c1.lerp(shade, 0.2), c0.lerp(shade, 0.2)]))
			# inset 0 0 0 1px rgba(255,255,255,.45)
			draw_polyline(Look.closed(Look.capsule_points(rect.grow(-0.5), 14)), Color(1, 1, 1, 0.45), 1.0, true)

		func _half_height(x: float, r: float) -> float:
			var dx: float = 0.0
			if x < r:
				dx = r - x
			elif x > size.x - r:
				dx = x - (size.x - r)
			# never 0: a quad with two points in one place is not drawn
			return maxf(sqrt(maxf(r * r - dx * dx, 0.0)), 0.75)

		func _ramp(stops: Array[Color], t: float) -> Color:
			if t < 0.52:
				return stops[0].lerp(stops[1], t / 0.52)
			return stops[1].lerp(stops[2], (t - 0.52) / 0.48)


## A switch in the page's slider language (143-162): a thin round track, the
## filled part cyan to amber, a chrome thumb. On and off differ by the
## thumb's place and by a drawn mark (a bar when on, a ring when off), never
## by colour alone. Click, tap, Space or Enter toggles; `toggled(on)`.
class Switch extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")

	signal toggled(on: bool)

	var on: bool = false
	var high_contrast: bool = false
	## Seconds the thumb takes to slide (layout motion, not light); 0 = at once.
	var slide_seconds: float = 0.18
	var _place: float = 0.0

	func _init(start_on: bool = false, hc: bool = false) -> void:
		on = start_on
		high_contrast = hc
		_place = 1.0 if on else 0.0
		custom_minimum_size = Vector2(60.0, TAP)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		set_process(false)

	func set_on(value: bool, emit: bool = false) -> void:
		if on == value:
			return
		on = value
		if slide_seconds <= 0.0:
			_place = 1.0 if on else 0.0
		else:
			set_process(true)
		queue_redraw()
		if emit:
			toggled.emit(on)

	func _process(delta: float) -> void:
		var target: float = 1.0 if on else 0.0
		_place = move_toward(_place, target, delta / maxf(slide_seconds, 0.01))
		if is_equal_approx(_place, target):
			_place = target
			set_process(false)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			grab_focus()
			set_on(not on, true)
			accept_event()
		elif event.is_action_pressed(&"ui_accept"):
			set_on(not on, true)
			accept_event()

	func _draw() -> void:
		var track: Rect2 = Rect2(Vector2(4.0, size.y * 0.5 - 12.0), Vector2(size.x - 8.0, 24.0))
		var r: float = 9.0
		var x: float = lerpf(track.position.x + 12.0, track.end.x - 12.0, _place)
		var center: Vector2 = Vector2(x, size.y * 0.5)
		if high_contrast:
			draw_colored_polygon(Look.capsule_points(track), Color.WHITE if on else Color.BLACK)
			draw_polyline(Look.closed(Look.capsule_points(track)), Color.WHITE, 2.0, true)
			draw_circle(center, r, Color.BLACK if on else Color.WHITE)
		else:
			draw_colored_polygon(Look.capsule_points(track), Color(BG, 0.6))
			draw_polyline(Look.closed(Look.capsule_points(track)), Color(INK, 0.55 if on else 0.24), 1.0, true)
			# the filled part: linear-gradient(90deg, guilt, grief), 3 px
			var y: float = size.y * 0.5
			draw_line(Vector2(track.position.x + 12.0, y), Vector2(track.end.x - 12.0, y), Color(INK, 0.24), 3.0, true)
			if _place > 0.0:
				draw_polyline_colors(
					PackedVector2Array([Vector2(track.position.x + 12.0, y), center]),
					PackedColorArray([GUILT, GUILT.lerp(GRIEF, _place)]), 3.0, true)
			# the chrome thumb: radial-gradient(circle at 35% 30%, #fff, #bcc3cf 45%, #4d5362)
			draw_circle(center, r, Color("#4d5362"))
			draw_circle(center + Vector2(-1.0, -1.2), r * 0.78, Color("#bcc3cf"))
			draw_circle(center + Vector2(-2.6, -3.2), r * 0.34, Color.WHITE)
			draw_arc(center, r + 0.5, 0.0, TAU, 32, Color(1, 1, 1, 0.55), 1.0, true)
		# on: a bar; off: a ring (the state without colour)
		var mark: Color = Color("#1a1d24")
		if high_contrast:
			mark = Color.WHITE if on else Color.BLACK
		if on:
			draw_line(center + Vector2(0.0, -3.5), center + Vector2(0.0, 3.5), mark, 2.0, true)
		else:
			draw_arc(center, 3.0, 0.0, TAU, 16, mark, 1.5, true)
		if has_focus():
			draw_polyline(Look.closed(Look.capsule_points(track.grow(5.0))), Color.WHITE, 3.0, true)


## The page's gauge (286-299): a 2 px track from order through the middle to
## chaos, the wide middle band, a diamond mark, the three names under it.
class Gauge extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")
	const Names := preload("res://src/systems/names.gd")

	## Where the mark is, 0 (order) .. 1 (chaos).
	var value: float = 0.5:
		set(v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()
	var high_contrast: bool = false

	func _init(hc: bool = false) -> void:
		high_contrast = hc
		custom_minimum_size = Vector2(160.0, 58.0)

	func _draw() -> void:
		var y: float = 14.0
		var w: float = size.x
		if high_contrast:
			draw_line(Vector2(0.0, y), Vector2(w, y), Color.WHITE, 2.0)
			draw_rect(Rect2(Vector2(w * 0.3, y - 9.0), Vector2(w * 0.4, 18.0)), Color.WHITE, false, 2.0)
		else:
			# the band 30 %..70 %, 18 px, with its soft glow (it never changes)
			var band: Rect2 = Rect2(Vector2(w * 0.3, y - 9.0), Vector2(w * 0.4, 18.0))
			for i: int in 5:
				draw_polyline(Look.closed(Look.capsule_points(band.grow(2.0 + float(i) * 3.0))),
					Color(SOLUS, 0.035 * (1.0 - float(i) / 5.0)), 3.0, true)
			var half: float = band.size.x * 0.5
			draw_polygon(_band_part(band, 0.0, 0.5),
				PackedColorArray([Color(GUILT, 0.22), Color(SOLUS, 0.2), Color(SOLUS, 0.2), Color(GUILT, 0.22)]))
			draw_polygon(_band_part(band, 0.5, 1.0),
				PackedColorArray([Color(SOLUS, 0.2), Color(GRIEF, 0.22), Color(GRIEF, 0.22), Color(SOLUS, 0.2)]))
			if half > 0.0:
				draw_circle(Vector2(band.position.x + 9.0, y), 9.0, Color(GUILT, 0.22))
				draw_circle(Vector2(band.end.x - 9.0, y), 9.0, Color(GRIEF, 0.22))
			# the track: order 0-24 %, guilt 36 %, solus 50 %, grief 64 %, chaos 76-100 %
			var stops: Array = [[0.0, ORDER], [0.24, ORDER], [0.36, GUILT], [0.5, SOLUS],
				[0.64, GRIEF], [0.76, CHAOS], [1.0, CHAOS]]
			var points: PackedVector2Array = PackedVector2Array()
			var colors: PackedColorArray = PackedColorArray()
			for stop: Array in stops:
				points.append(Vector2(w * float(stop[0]), y))
				colors.append(stop[1] as Color)
			draw_polyline_colors(points, colors, 2.0)
		# the mark: a 12 px square turned 45 degrees
		var c: Vector2 = Vector2(w * value, y)
		var d: float = 8.5
		var diamond: PackedVector2Array = PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
		if high_contrast:
			draw_colored_polygon(diamond, Color.WHITE)
			draw_polyline(Look.closed(diamond), Color.BLACK, 2.0, true)
		else:
			for i: int in 4:
				draw_circle(c, d + 2.0 + float(i) * 2.5, Color(SOLUS, 0.06 * (1.0 - float(i) / 4.0)))
			draw_colored_polygon(diamond, SOLUS)
		# the names: mono 500 12, 0.14em, uppercase
		var font: Font = Look.spaced_font(true, 500, 12, 0.14)
		var base: float = 50.0
		var left: String = Names.BASIS.to_upper()
		var mid: String = Names.EQUILIBRIUM.to_upper()
		var right: String = Names.OVERLORD.to_upper()
		draw_string(font, Vector2(0.0, base), left, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color.WHITE if high_contrast else ORDER_SOFT)
		var mid_w: float = font.get_string_size(mid, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
		draw_string(font, Vector2((w - mid_w) * 0.5, base), mid, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Look.ink(high_contrast))
		var right_w: float = font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
		draw_string(font, Vector2(w - right_w, base), right, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color.WHITE if high_contrast else CHAOS_SOFT)

	func _band_part(band: Rect2, from: float, to: float) -> PackedVector2Array:
		var x0: float = lerpf(band.position.x + 9.0, band.end.x - 9.0, from)
		var x1: float = lerpf(band.position.x + 9.0, band.end.x - 9.0, to)
		return PackedVector2Array([Vector2(x0, band.position.y), Vector2(x1, band.position.y), Vector2(x1, band.end.y), Vector2(x0, band.end.y)])


## Wave pips: `total` small capsules, the first `done` filled, the next one
## ringed in the ink (the wave being planned).
class Pips extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")

	var total: int = 5
	var done: int = 1
	var high_contrast: bool = false

	func _init(hc: bool = false) -> void:
		high_contrast = hc
		custom_minimum_size = Vector2(120.0, 12.0)

	func _draw() -> void:
		var gap: float = 6.0
		var w: float = minf(28.0, (size.x - gap * float(total - 1)) / float(total))
		for i: int in total:
			var rect: Rect2 = Rect2(Vector2(float(i) * (w + gap), size.y * 0.5 - 3.0), Vector2(w, 6.0))
			var outline: PackedVector2Array = Look.capsule_points(rect, 6)
			if i < done:
				draw_colored_polygon(outline, Color.WHITE if high_contrast else GRIEF)
			elif i == done:
				draw_polyline(Look.closed(outline), Look.ink(high_contrast), 2.0, true)
			else:
				draw_polyline(Look.closed(outline), Look.line_color(high_contrast) if high_contrast else Color(INK, 0.3), 1.0, true)
