extends RefCounted
## LookWidgets: the landing page's visual language as Godot controls, for the
## look showcase only (screens/look_showcase). Nothing in the game uses it.
##
## The values are the page's CSS (docs/landing/index.html): the custom
## properties of lines 12-54 as constants, the type of 58-66 and 173-187, the
## quiet button (304-309), the call-to-action button (370-379), the gauge
## (286-299), the slider thumb (143-162, the model for the switch) and the
## focus ring (64). Everything is round (radius 99), lines are 1 px of the
## ink at 14 %, mono labels are uppercase with wide letter spacing.
##
## What CSS draws with gradients and box-shadows is drawn by small fragments
## that follow the CSS maths, each one draw call and still:
## cta_fill.gdshader (the button's three gradients and four shadows),
## css_glow.gdshader (the gauge's two glows), gauge_band.gdshader (the band's
## one gradient over its whole capsule), chrome_thumb.gdshader (the thumb's
## radial gradient, ring and glow). Lines, flat fills and text are canvas
## drawing. Every glow has a `u_glow` gate 0..1 (glow_materials() finds them)
## so that its owner can ease it out before a high-contrast rebuild and in
## after one: a glow never shows or goes in one frame.
##
## The page's layers: its film grain and vignette lie OVER the title, the
## pills, the slider and the call-to-action button, and UNDER reading text
## (index.html 78-88). So Cta and Switch keep their look in a `face` node
## that an owner can put under its grain layer.
##
## Fonts are the game's bundled ones through UiStyle.font() / mono_font().
## No function here reads SettingsManager: high contrast is the `hc` argument
## (the showcase's own toggle), so the player's settings are never read or
## written. Texts are English only and are not player texts.
##
## Use: `const Widgets := preload(".../look_widgets.gd")`, then the statics
## (`label()`, `quiet_button()`, `segment()`, `row()`, `line()`) and the inner
## controls `Widgets.Cta`, `Widgets.Switch`, `Widgets.Gauge`, `Widgets.Pips`.
## `glow_rect()` / `place_glow()` make one still CSS glow.

const UiStyle := preload("res://src/ui/ui_style.gd")

const CTA_SHADER: Shader = preload("res://screens/look_showcase/cta_fill.gdshader")
const GLOW_SHADER: Shader = preload("res://screens/look_showcase/css_glow.gdshader")
const THUMB_SHADER: Shader = preload("res://screens/look_showcase/chrome_thumb.gdshader")
const BAND_SHADER: Shader = preload("res://screens/look_showcase/gauge_band.gdshader")
## The shaders whose glows have the `u_glow` gate (0..1): an owner eases it
## before a setting change rebuilds them (see glow_materials()).
const GLOW_SHADERS: Array[Shader] = [CTA_SHADER, GLOW_SHADER, THUMB_SHADER]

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
## The page's own values, kept as the reference picture. The game itself uses
## GameTypes.OP_COLORS, the nearest set that passes the accessibility rules
## (with a set of its own per colour-blind mode, GameTypes.op_color(op, mode))
## (spec 15.30; look port design section 10, answer 1).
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


## Sets a shader parameter only when its value changed since the last call
## through the same `sent` (the caller's own cache: {material: {name: value}}).
## A packed array is kept as a copy, so the caller may reuse its array.
static func send(sent: Dictionary, material: ShaderMaterial, name: StringName, value: Variant) -> void:
	if not sent.has(material):
		sent[material] = {}
	var known: Dictionary = sent[material]
	if known.has(name) and typeof(known[name]) == typeof(value) and known[name] == value:
		return
	known[name] = value.duplicate() if typeof(value) >= TYPE_PACKED_BYTE_ARRAY else value
	material.set_shader_parameter(name, value)


## One still CSS glow (css_glow.gdshader): the outer box-shadow
## "0 0 `blur` `spread` `color`" of a box with corner `radius` (`turned`: a
## square turned 45 degrees). place_glow() gives it its place and the box's
## half size.
static func glow_rect(radius: float, blur: float, spread: float, color: Color, turned: bool = false) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter(&"u_radius", radius)
	material.set_shader_parameter(&"u_blur", blur)
	material.set_shader_parameter(&"u_spread", spread)
	material.set_shader_parameter(&"u_color", color)
	material.set_shader_parameter(&"u_turned", 1.0 if turned else 0.0)
	# the shadow is under 1 % of its colour beyond the spread plus the blur
	material.set_shader_parameter(&"u_pad", ceilf(blur + spread) + 2.0)
	rect.material = material
	return rect


## Every material under `root` whose shader has the `u_glow` gate.
static func glow_materials(root: Node) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var item: CanvasItem = node as CanvasItem
		if item != null:
			var material: ShaderMaterial = item.material as ShaderMaterial
			if material != null and GLOW_SHADERS.has(material.shader):
				found.append(material)
		stack.append_array(node.get_children())
	return found


## Centres a glow_rect() on `center` (in its parent) for a shape of `half` size.
static func place_glow(rect: ColorRect, center: Vector2, half: Vector2) -> void:
	var material: ShaderMaterial = rect.material as ShaderMaterial
	var pad: float = material.get_shader_parameter(&"u_pad") as float
	material.set_shader_parameter(&"u_half", half)
	rect.position = center - half - Vector2(pad, pad)
	rect.size = (half + Vector2(pad, pad)) * 2.0


## The page's call-to-action button (370-386): 56 high, the bright fill of
## three CSS gradients, dark bold text, the page's arrow after it (its svg:
## 18 px, viewBox 24, "M5 12h14M13 6l6 6-6 6", stroke 2.2, round, 12 px
## gap), its still glow (cta_fill.gdshader; high contrast: a flat white fill,
## no glow).
##
## The button itself draws only its focus ring. What it looks like is `face`
## (the fill and the text), a child that covers it. On the page the button is
## UNDER the film grain and the vignette, so an owner with such a layer moves
## `face` there (remove it from the button, add it under the layer) and keeps
## its position and size equal to the button's.
class Cta extends Button:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")
	const GLOW_PAD: float = 64.0

	var high_contrast: bool = false
	var face: Control = null
	var _fill: ColorRect = null

	func _init(label_text: String = "", hc: bool = false, height: float = 56.0, arrow: bool = true) -> void:
		text = label_text
		high_contrast = hc
		custom_minimum_size = Vector2(TAP, maxf(height, TAP))
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		empty.content_margin_left = 28.0
		# the arrow and its gap are part of the button's width
		empty.content_margin_right = 28.0 + (CtaInk.GAP + CtaInk.ICON if arrow else 0.0)
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override(&"focus", Look.focus_box())
		var font: Font = UiStyle.font(700)
		add_theme_font_override(&"font", font)
		add_theme_font_size_override(&"font_size", 17)
		# the button keeps its text (its size, a screen reader); the face shows it
		for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
			add_theme_color_override(state, Color(0, 0, 0, 0))
		face = Control.new()
		face.name = "Face"
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fill = ColorRect.new()
		_fill.color = Color(0, 0, 0, 0)
		_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = CTA_SHADER
		material.set_shader_parameter(&"u_pad", GLOW_PAD)
		material.set_shader_parameter(&"u_hc", 1.0 if hc else 0.0)
		_fill.material = material
		face.add_child(_fill)
		var caption: CtaInk = CtaInk.new()
		caption.caption = label_text
		caption.font = font
		caption.arrow = arrow
		caption.ink = Color.BLACK if hc else CTA_INK
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.add_child(caption)
		face.resized.connect(_fit_face)
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(face)

	func _fit_face() -> void:
		var half: Vector2 = face.size * 0.5
		var pad: Vector2 = Vector2(GLOW_PAD, GLOW_PAD)
		_fill.position = -pad
		_fill.size = face.size + pad * 2.0
		(_fill.material as ShaderMaterial).set_shader_parameter(&"u_half", half)


## The call-to-action's ink: its text and the page's arrow, centred together
## as the page's inline-flex does (gap 12 px).
class CtaInk extends Control:
	const GAP: float = 12.0
	const ICON: float = 18.0
	const SIZE_PX: int = 17

	var caption: String = ""
	var font: Font = null
	var arrow: bool = true
	var ink: Color = CTA_INK

	func _draw() -> void:
		if font == null:
			return
		var text_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SIZE_PX).x
		var group: float = text_w + (GAP + ICON if arrow else 0.0)
		var x: float = roundf((size.x - group) * 0.5)
		var height: float = font.get_height(SIZE_PX)
		var baseline: float = roundf((size.y - height) * 0.5 + font.get_ascent(SIZE_PX))
		draw_string(font, Vector2(x, baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SIZE_PX, ink)
		if not arrow:
			return
		# the svg's 24 units in 18 px: 0.75 px each, the stroke 2.2 units
		var unit: float = ICON / 24.0
		var origin: Vector2 = Vector2(x + text_w + GAP, roundf(size.y * 0.5 - ICON * 0.5))
		var width: float = 2.2 * unit
		var paths: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(5, 12), Vector2(19, 12)]),
			PackedVector2Array([Vector2(13, 6), Vector2(19, 12), Vector2(13, 18)]),
		]
		for path: PackedVector2Array in paths:
			var points: PackedVector2Array = PackedVector2Array()
			for point: Vector2 in path:
				points.append(origin + point * unit)
			draw_polyline(points, ink, width, true)
			# stroke-linecap / -linejoin: round
			for point: Vector2 in points:
				draw_circle(point, width * 0.5, ink, true, -1.0, true)


## A switch in the page's slider language (143-162): a thin round track, the
## filled part cyan to amber, the page's chrome thumb with its ring and glow
## (chrome_thumb.gdshader). On and off differ by the thumb's place and by a
## drawn mark (a bar when on, a ring when off), never by colour alone. Click,
## tap, Space or Enter toggles; `toggled(on)`.
##
## The control itself draws only its focus ring; the rest is `face`, which an
## owner may move under a grain layer (see Cta: the page's slider is under it).
class Switch extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")
	const THUMB_R: float = 9.0
	const THUMB_PAD: float = 14.0

	signal toggled(on: bool)

	var on: bool = false
	var high_contrast: bool = false
	## Seconds the thumb takes to slide (layout motion, not light); 0 = at once.
	var slide_seconds: float = 0.18
	var face: SwitchFace = null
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
		face = SwitchFace.new()
		face.name = "Face"
		face.owner_switch = self
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(face)

	func place() -> float:
		return _place

	func set_on(value: bool, emit: bool = false) -> void:
		if on == value:
			return
		on = value
		if slide_seconds <= 0.0:
			_place = 1.0 if on else 0.0
		else:
			set_process(true)
		face.refresh()
		if emit:
			toggled.emit(on)

	func _process(delta: float) -> void:
		var target: float = 1.0 if on else 0.0
		if slide_seconds <= 0.0:
			_place = target
		else:
			_place = move_toward(_place, target, delta / slide_seconds)
		if is_equal_approx(_place, target):
			_place = target
			set_process(false)
		face.refresh()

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
		if has_focus():
			var track: Rect2 = Rect2(Vector2(4.0, size.y * 0.5 - 12.0), Vector2(size.x - 8.0, 24.0))
			draw_polyline(Look.closed(Look.capsule_points(track.grow(5.0))), Color.WHITE, 3.0, true)


## The look of a Switch: the track (drawn), the thumb (a shader quad, or a
## flat disc in high contrast) and the mark over it.
class SwitchFace extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")

	var owner_switch: Switch = null
	var _thumb: ColorRect = null
	var _mark: SwitchMark = null

	func _init() -> void:
		_thumb = ColorRect.new()
		_thumb.color = Color(0, 0, 0, 0)
		_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = THUMB_SHADER
		material.set_shader_parameter(&"u_r", Switch.THUMB_R)
		material.set_shader_parameter(&"u_pad", Switch.THUMB_PAD)
		_thumb.material = material
		var side: float = (Switch.THUMB_R + Switch.THUMB_PAD) * 2.0
		_thumb.size = Vector2(side, side)
		add_child(_thumb)
		_mark = SwitchMark.new()
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_mark)
		resized.connect(refresh)

	func _track() -> Rect2:
		return Rect2(Vector2(4.0, size.y * 0.5 - 12.0), Vector2(size.x - 8.0, 24.0))

	func _center() -> Vector2:
		var track: Rect2 = _track()
		return Vector2(lerpf(track.position.x + 12.0, track.end.x - 12.0, owner_switch.place()), size.y * 0.5)

	## Moves the thumb and the mark to the switch's place and redraws the track.
	func refresh() -> void:
		if owner_switch == null:
			return
		var center: Vector2 = _center()
		var reach: float = Switch.THUMB_R + Switch.THUMB_PAD
		_thumb.visible = not owner_switch.high_contrast
		_thumb.position = center - Vector2(reach, reach)
		_mark.position = center
		if _mark.on != owner_switch.on or _mark.high_contrast != owner_switch.high_contrast:
			_mark.on = owner_switch.on
			_mark.high_contrast = owner_switch.high_contrast
			_mark.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		if owner_switch == null:
			return
		var track: Rect2 = _track()
		var is_on: bool = owner_switch.on
		var center: Vector2 = _center()
		if owner_switch.high_contrast:
			draw_colored_polygon(Look.capsule_points(track), Color.WHITE if is_on else Color.BLACK)
			draw_polyline(Look.closed(Look.capsule_points(track)), Color.WHITE, 2.0, true)
			draw_circle(center, Switch.THUMB_R, Color.BLACK if is_on else Color.WHITE)
			return
		draw_colored_polygon(Look.capsule_points(track), Color(BG, 0.6))
		draw_polyline(Look.closed(Look.capsule_points(track)), Color(INK, 0.55 if is_on else 0.24), 1.0, true)
		# the filled part: linear-gradient(90deg, guilt, grief), 3 px
		var y: float = size.y * 0.5
		draw_line(Vector2(track.position.x + 12.0, y), Vector2(track.end.x - 12.0, y), Color(INK, 0.24), 3.0, true)
		var place: float = owner_switch.place()
		if place > 0.0:
			# the page's background-size: var(--v): the whole gradient over
			# whatever part is filled
			draw_polyline_colors(
				PackedVector2Array([Vector2(track.position.x + 12.0, y), center]),
				PackedColorArray([GUILT, GRIEF]), 3.0, true)


## The switch's state without colour: a bar when on, a ring when off.
class SwitchMark extends Control:
	var on: bool = false
	var high_contrast: bool = false

	func _draw() -> void:
		var mark: Color = Color("#1a1d24")
		if high_contrast:
			mark = Color.WHITE if on else Color.BLACK
		if on:
			draw_line(Vector2(0.0, -3.5), Vector2(0.0, 3.5), mark, 2.0, true)
		else:
			draw_arc(Vector2.ZERO, 3.0, 0.0, TAU, 16, mark, 1.5, true)


## The page's gauge (286-299): a 2 px track from order through the middle to
## chaos, the wide middle band with its still glow, a diamond mark with its
## glow, the three names under it (the glows: css_glow.gdshader, the page's
## box-shadows; the band: gauge_band.gdshader, one gradient over the whole
## capsule). Paint order is the page's: the track (this control's _draw), the
## band's glow, the band, the mark (children in that order). Setting `value`
## only moves the mark: nothing is drawn again.
class Gauge extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")
	const Names := preload("res://src/systems/names.gd")
	const TRACK_Y: float = 14.0

	## Where the mark is, 0 (order) .. 1 (chaos).
	var value: float = 0.5:
		set(v):
			value = clampf(v, 0.0, 1.0)
			_place_mark()
	var high_contrast: bool = false
	var _band_glow: ColorRect = null
	var _band: ColorRect = null
	var _mark: GaugeMark = null

	func _init(hc: bool = false) -> void:
		high_contrast = hc
		custom_minimum_size = Vector2(160.0, 58.0)
		if not hc:
			# box-shadow: 0 0 26px rgba(solus, 0.24), over the track as on the page
			_band_glow = Look.glow_rect(9.0, 26.0, 0.0, Color(SOLUS, 0.24))
			add_child(_band_glow)
			_band = ColorRect.new()
			_band.color = Color(0, 0, 0, 0)
			_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var material: ShaderMaterial = ShaderMaterial.new()
			material.shader = BAND_SHADER
			_band.material = material
			add_child(_band)
		_mark = GaugeMark.new(hc)
		add_child(_mark)
		resized.connect(_fit)

	func _fit() -> void:
		if _band_glow != null:
			Look.place_glow(_band_glow, Vector2(size.x * 0.5, TRACK_Y), Vector2(size.x * 0.2, 9.0))
		if _band != null:
			# the band 30 %..70 %, 18 px high
			_band.position = Vector2(size.x * 0.3, TRACK_Y - 9.0)
			_band.size = Vector2(size.x * 0.4, 18.0)
			(_band.material as ShaderMaterial).set_shader_parameter(&"u_half", _band.size * 0.5)
		_place_mark()
		queue_redraw()

	func _place_mark() -> void:
		if _mark != null:
			_mark.position = Vector2(size.x * value, TRACK_Y)

	func _draw() -> void:
		var y: float = TRACK_Y
		var w: float = size.x
		if high_contrast:
			draw_line(Vector2(0.0, y), Vector2(w, y), Color.WHITE, 2.0)
			draw_rect(Rect2(Vector2(w * 0.3, y - 9.0), Vector2(w * 0.4, 18.0)), Color.WHITE, false, 2.0)
		else:
			# the track (the band, a child, is drawn over it): order 0-24 %, guilt 36 %, solus 50 %, grief 64 %, chaos 76-100 %
			var stops: Array = [[0.0, ORDER], [0.24, ORDER], [0.36, GUILT], [0.5, SOLUS],
				[0.64, GRIEF], [0.76, CHAOS], [1.0, CHAOS]]
			var points: PackedVector2Array = PackedVector2Array()
			var colors: PackedColorArray = PackedColorArray()
			for stop: Array in stops:
				points.append(Vector2(w * float(stop[0]), y))
				colors.append(stop[1] as Color)
			draw_polyline_colors(points, colors, 2.0)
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


## The gauge's mark: the page's 12 px square turned 45 degrees (295), drawn
## round its own origin, with its glow behind it.
class GaugeMark extends Control:
	const Look := preload("res://screens/look_showcase/look_widgets.gd")

	var high_contrast: bool = false

	func _init(hc: bool = false) -> void:
		high_contrast = hc
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not hc:
			# box-shadow: 0 0 12px 2px rgba(solus, 0.6)
			var glow: ColorRect = Look.glow_rect(0.0, 12.0, 2.0, Color(SOLUS, 0.6), true)
			glow.show_behind_parent = true
			Look.place_glow(glow, Vector2.ZERO, Vector2(6.0, 6.0))
			add_child(glow)

	func _draw() -> void:
		# half the diagonal of a 12 px square
		var d: float = 8.5
		var diamond: PackedVector2Array = PackedVector2Array([Vector2(0, -d), Vector2(d, 0), Vector2(0, d), Vector2(-d, 0)])
		if high_contrast:
			draw_colored_polygon(diamond, Color.WHITE)
			draw_polyline(Look.closed(diamond), Color.BLACK, 2.0, true)
		else:
			draw_colored_polygon(diamond, SOLUS)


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
