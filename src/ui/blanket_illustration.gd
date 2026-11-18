extends Control
## The creator splash's picture: a small figure sitting under a blanket that
## drapes over its head like a tent, wearing large headphones, holding a
## small glowing screen, eyes closed. An original black-and-white cartoon
## drawn in code (flat shapes, thick lines, a big head on a small body); no
## image file.
##
##     const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
##     var picture: BlanketIllustration = BlanketIllustration.new()
##     picture.side = 240.0          # its square minimum size, in px
##
## TWO COLOURS
##   Every shape is drawn in one of two UiStyle tokens (palette_tokens()):
##   INK (text.primary, the light ink) or DARK (surface.panel, the dark of
##   the panel it sits on). The only other thing drawn is the GLOW role: the
##   ink at a low alpha, a soft half-halo around the screen. High contrast
##   therefore needs no code of its own: the tokens change, and the glow is
##   left out.
##
## THE PICTURE AS DATA
##   shapes(glow_alpha) is pure: the whole picture as a list of plain shapes
##   in a 100 x 100 unit square, back to front. _draw() scales that square to
##   the control's smaller side, centres it, and draws each shape with
##   draw_colored_polygon / draw_polyline / draw_circle / draw_arc. Tests
##   read shapes() to check the roles and that nothing leaves the square.
##   A shape: {kind: &"polygon" | &"line" | &"circle" | &"arc", role: INK |
##   DARK | GLOW, points (polygon, line), center + radius (circle, arc),
##   from + to in radians (arc), width in units (line, arc)}.
##
## MOTION (the game promises a gentle experience)
##   The only motion is a slow breath of the screen's glow: its alpha moves
##   between UiStyle.GLOW_ALPHA_MIN and GLOW_ALPHA_MAX on a cosine of
##   BREATH_PERIOD seconds. Nothing flashes and nothing else moves. Under
##   reduced motion and in high contrast there is no glow and the control
##   does not process (glow_alpha() is 0, is_breathing() false), as for every
##   other glow in the game (UiStyle.glow_color()). It follows the settings
##   live. Tests drive the breath with advance(delta) after
##   set_process(false).
##
## ACCESSIBILITY
##   The picture is decoration with a description in words:
##   accessibility_name / accessibility_description are set to DESCRIPTION.
##   It takes no focus and no mouse input.

const UiStyle := preload("res://src/ui/ui_style.gd")

const DESCRIPTION: String = "Drawing: a small figure under a blanket wearing headphones, lit by a screen."

## Shape roles (see TWO COLOURS).
const INK: StringName = &"ink"
const DARK: StringName = &"dark"
const GLOW: StringName = &"glow"
## Role -> UiStyle token. GLOW is the ink token at glow_alpha().
const ROLE_TOKENS: Dictionary = {
	INK: &"text.primary",
	DARK: &"surface.panel",
	GLOW: &"text.primary",
}

## The picture's coordinate square.
const UNIT: float = 100.0
## One breath of the glow, in seconds (slow: never under 4 s).
const BREATH_PERIOD: float = 6.0
## Thinnest line drawn, in px, however small the picture is.
const MIN_STROKE_PX: float = 1.5
## Line widths in units: outlines, and the finer face lines.
const STROKE: float = 2.4
const STROKE_FINE: float = 1.6

## The square minimum size in px.
var side: float = 240.0:
	set(value):
		side = maxf(8.0, value)
		update_minimum_size()
		queue_redraw()

## Seconds of breath played so far (advance()).
var breath_time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	accessibility_name = DESCRIPTION
	accessibility_description = DESCRIPTION


func _ready() -> void:
	var settings_node: Node = UiStyle.settings()
	if settings_node != null and settings_node.has_signal(&"setting_changed"):
		settings_node.connect(&"setting_changed", _on_setting_changed)
	_apply_settings()


func _process(delta: float) -> void:
	advance(delta)


func _get_minimum_size() -> Vector2:
	return Vector2(side, side)


func _draw() -> void:
	var extent: float = minf(size.x, size.y)
	if extent < 8.0:
		return
	var unit: float = extent / UNIT
	var origin: Vector2 = (size - Vector2(extent, extent)) * 0.5
	var alpha: float = glow_alpha()
	var colors: Dictionary = palette(UiStyle.high_contrast(), UiStyle.color_blind_mode(), alpha)
	for shape: Dictionary in shapes(alpha):
		var role: StringName = shape["role"]
		var tint: Color = colors[role]
		var kind: StringName = shape["kind"]
		match kind:
			&"polygon":
				draw_colored_polygon(_placed(shape["points"], origin, unit), tint)
			&"line":
				draw_polyline(_placed(shape["points"], origin, unit), tint, _stroke_px(shape["width"], unit), true)
			&"circle":
				var center: Vector2 = shape["center"]
				var radius: float = shape["radius"]
				draw_circle(origin + center * unit, maxf(0.75, radius * unit), tint)
			&"arc":
				var arc_center: Vector2 = shape["center"]
				var arc_radius: float = shape["radius"]
				var from: float = shape["from"]
				var to: float = shape["to"]
				draw_arc(origin + arc_center * unit, arc_radius * unit, from, to, 24, tint, _stroke_px(shape["width"], unit), true)


## The UiStyle tokens the picture is drawn with: the light ink and the dark.
static func palette_tokens() -> Array[StringName]:
	var tokens: Array[StringName] = [ROLE_TOKENS[INK], ROLE_TOKENS[DARK]]
	return tokens


## Role -> Color for contrast mode `hc` and colour-blind mode `mode`; GLOW is
## the ink at `glow` alpha. Pure.
static func palette(hc: bool, mode: StringName = &"off", glow: float = 0.0) -> Dictionary:
	var ink: Color = UiStyle.color_for(ROLE_TOKENS[INK], hc, mode)
	return {
		INK: ink,
		DARK: UiStyle.color_for(ROLE_TOKENS[DARK], hc, mode),
		GLOW: Color(ink, clampf(glow, 0.0, 1.0)),
	}


## The glow's alpha `seconds` into the breath: a cosine between
## UiStyle.GLOW_ALPHA_MIN and GLOW_ALPHA_MAX with period BREATH_PERIOD. Pure.
static func breath_alpha(seconds: float) -> float:
	var level: float = 0.5 - 0.5 * cos(TAU * seconds / BREATH_PERIOD)
	return lerpf(UiStyle.GLOW_ALPHA_MIN, UiStyle.GLOW_ALPHA_MAX, level)


## The glow's alpha right now: 0 in high contrast and under reduced motion.
func glow_alpha() -> float:
	if UiStyle.high_contrast() or UiStyle.reduced_motion():
		return 0.0
	return breath_alpha(breath_time)


## True while the glow breathes (motion on, normal contrast).
func is_breathing() -> bool:
	return not UiStyle.high_contrast() and not UiStyle.reduced_motion()


## Moves the breath on by `delta` seconds (nothing happens while it is off).
func advance(delta: float) -> void:
	if not is_breathing():
		return
	breath_time = fmod(breath_time + maxf(0.0, delta), BREATH_PERIOD)
	queue_redraw()


## The whole picture, back to front, in the UNIT square (see THE PICTURE AS
## DATA). The GLOW shapes are left out when `glow` is 0. Pure.
static func shapes(glow: float = 0.0) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	# The blanket: one big light mound with its peak over the figure's head.
	list.append(_polygon(INK, _mound(Vector2(50, 90), 44.0, 76.0, 1.5)))
	# Folds running down from the peak, and a stripe along each hem.
	list.append(_line(DARK, [Vector2(45, 20), Vector2(36, 33), Vector2(27, 50), Vector2(21, 70)], STROKE_FINE))
	list.append(_line(DARK, [Vector2(55, 20), Vector2(64, 33), Vector2(73, 50), Vector2(79, 70)], STROKE_FINE))
	list.append(_line(DARK, [Vector2(11, 83), Vector2(17, 81), Vector2(23, 83)], STROKE_FINE))
	list.append(_line(DARK, [Vector2(77, 83), Vector2(83, 81), Vector2(89, 83)], STROKE_FINE))
	# The opening of the tent: the dark inside.
	list.append(_polygon(DARK, _mound(Vector2(50, 90), 24.0, 51.0, 2.2)))
	# The screen's light on the inside of the tent: two soft half-discs.
	if glow > 0.0:
		list.append(_polygon(GLOW, _half_disc(Vector2(50, 90), 20.0)))
		list.append(_polygon(GLOW, _half_disc(Vector2(50, 90), 14.0)))
	# A small body under a big head.
	list.append(_polygon(INK, [
		Vector2(41, 90), Vector2(42, 79), Vector2(46, 73), Vector2(54, 73), Vector2(58, 79), Vector2(59, 90),
	]))
	list.append(_circle(INK, Vector2(50, 61), 11.0))
	list.append(_arc(DARK, Vector2(50, 61), 11.0, PI * 0.22, PI * 0.78, STROKE_FINE))
	# Large headphones: the band over the head, and a tall padded cup on each
	# ear (a dark rim, a light cup, a dark seam down the pad).
	list.append(_arc(INK, Vector2(50, 61), 13.6, PI * 1.12, PI * 1.88, STROKE + 0.6))
	for x: float in [37.0, 63.0]:
		list.append(_polygon(DARK, _capsule(Vector2(x, 62.5), 4.1, 7.6)))
		list.append(_polygon(INK, _capsule(Vector2(x, 62.5), 2.9, 6.4)))
		list.append(_line(DARK, [Vector2(x, 59.5), Vector2(x, 65.5)], STROKE_FINE * 0.6))
	# A calm face: closed eyes and a small smile.
	list.append(_arc(DARK, Vector2(46, 60), 2.3, PI * 0.12, PI * 0.88, STROKE_FINE))
	list.append(_arc(DARK, Vector2(54, 60), 2.3, PI * 0.12, PI * 0.88, STROKE_FINE))
	list.append(_arc(DARK, Vector2(50, 65), 2.0, PI * 0.15, PI * 0.85, STROKE_FINE))
	# The screen, held in front: a dark case around a lit face, two hands.
	list.append(_polygon(DARK, [Vector2(41, 78.5), Vector2(59, 78.5), Vector2(60, 90), Vector2(40, 90)]))
	list.append(_polygon(INK, [Vector2(43.5, 81), Vector2(56.5, 81), Vector2(57, 88), Vector2(43, 88)]))
	list.append(_circle(INK, Vector2(40.5, 85), 2.2))
	list.append(_circle(INK, Vector2(59.5, 85), 2.2))
	# The floor.
	list.append(_line(INK, [Vector2(3, 91), Vector2(97, 91)], STROKE))
	# The sound: two notes and three small stars around the tent.
	list.append_array(_note(Vector2(82, 24), 1.0))
	list.append_array(_note(Vector2(14, 34), 0.8))
	list.append(_polygon(INK, _star(Vector2(90, 44), 2.6)))
	list.append(_polygon(INK, _star(Vector2(22, 12), 2.2)))
	list.append(_polygon(INK, _star(Vector2(70, 8), 1.9)))
	return list


## The smallest rect (in units) that holds every shape of `list`, line widths
## included. Pure; tests use it to check the picture stays inside the square.
static func bounds(list: Array[Dictionary]) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for shape: Dictionary in list:
		var reach: float = float(shape.get("width", 0.0)) * 0.5
		var points: PackedVector2Array = PackedVector2Array()
		if shape.has("points"):
			points = shape["points"]
		else:
			var center: Vector2 = shape["center"]
			var radius: float = shape["radius"]
			points = PackedVector2Array([center - Vector2(radius, radius), center + Vector2(radius, radius)])
		for point: Vector2 in points:
			low = low.min(point - Vector2(reach, reach))
			high = high.max(point + Vector2(reach, reach))
	if low.x > high.x:
		return Rect2()
	return Rect2(low, high - low)


static func _polygon(role: StringName, points: Array) -> Dictionary:
	return {"kind": &"polygon", "role": role, "points": PackedVector2Array(points)}


static func _line(role: StringName, points: Array, width: float) -> Dictionary:
	return {"kind": &"line", "role": role, "points": PackedVector2Array(points), "width": width}


static func _circle(role: StringName, center: Vector2, radius: float) -> Dictionary:
	return {"kind": &"circle", "role": role, "center": center, "radius": radius}


static func _arc(role: StringName, center: Vector2, radius: float, from: float, to: float, width: float) -> Dictionary:
	return {"kind": &"arc", "role": role, "center": center, "radius": radius, "from": from, "to": to, "width": width}


## A mound standing on the horizontal line through `base`: `half_width` to
## each side, `height` tall, its top rounder the larger `power` is.
static func _mound(base: Vector2, half_width: float, height: float, power: float) -> Array:
	var points: Array = []
	for i: int in 33:
		var d: float = -1.0 + 2.0 * float(i) / 32.0
		points.append(base + Vector2(d * half_width, -height * (1.0 - pow(absf(d), power))))
	return points


## An upright capsule: `half_width` wide each way with round ends,
## `half_height` tall each way.
static func _capsule(center: Vector2, half_width: float, half_height: float) -> Array:
	var points: Array = []
	var reach: float = maxf(0.0, half_height - half_width)
	for i: int in 9:
		var angle: float = PI + PI * float(i) / 8.0
		points.append(center + Vector2(0.0, -reach) + Vector2(cos(angle), sin(angle)) * half_width)
	for i: int in 9:
		var angle: float = PI * float(i) / 8.0
		points.append(center + Vector2(0.0, reach) + Vector2(cos(angle), sin(angle)) * half_width)
	return points


## The upper half of a disc standing on the horizontal line through `center`.
static func _half_disc(center: Vector2, radius: float) -> Array:
	var points: Array = []
	for i: int in 13:
		var angle: float = PI + PI * float(i) / 12.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


## A four-point star.
static func _star(center: Vector2, radius: float) -> Array:
	var points: Array = []
	for i: int in 8:
		var reach: float = radius if i % 2 == 0 else radius * 0.38
		var angle: float = -PI * 0.5 + PI * 0.25 * float(i)
		points.append(center + Vector2(cos(angle), sin(angle)) * reach)
	return points


## A music note with its head at `at`: head, stem and flag.
static func _note(at: Vector2, scale_by: float) -> Array[Dictionary]:
	var top: Vector2 = at + Vector2(2.2, -11.0) * scale_by
	var parts: Array[Dictionary] = [
		_circle(INK, at, 2.6 * scale_by),
		_line(INK, [at + Vector2(2.2, 0.0) * scale_by, top], STROKE_FINE),
		_line(INK, [top, top + Vector2(5.0, 3.0) * scale_by], STROKE_FINE),
	]
	return parts


static func _placed(points: PackedVector2Array, origin: Vector2, unit: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		out.append(origin + point * unit)
	return out


static func _stroke_px(width: float, unit: float) -> float:
	return maxf(MIN_STROKE_PX, width * unit)


func _apply_settings() -> void:
	set_process(is_breathing())
	queue_redraw()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply_settings()
