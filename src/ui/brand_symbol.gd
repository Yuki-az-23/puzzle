extends Control
## The game's symbol, the "balance" capsule (assets/brand/symbol.svg: a
## capsule outline, two small dots and one large dot between them), drawn in
## code from the colour tokens so it follows high contrast and the
## colour-blind modes; the SVG has fixed colours and would not (entry menu
## plan T3a, used by the title screen).
##
##     const BrandSymbol := preload("res://src/ui/brand_symbol.gd")
##     var symbol: Control = BrandSymbol.new()   # named "Symbol"
##     symbol.base_width = 104.0                 # width at font scale 1.0
##     column.add_child(symbol)
##
## The control is as big as the SVG's crop (VIEW, the mock's viewBox) at
## `base_width` x the font scale (size_for()); the drawing is centred in it
## and keeps the crop's aspect. Parts (parts(), pure, tested): the capsule's
## outline in stage.ink, the two side dots in stage.muted, the large middle
## dot in light.solus (the light between two dim ends). Decoration: no
## focus, no pointer, no accessible name (the game name next to it says it).
## Redraws and resizes on a setting change (ThemePalette.connect_changed).

const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")

## The part of the SVG's 200 x 200 view that the symbol covers (the mock's
## viewBox "14 60 172 80").
const VIEW: Rect2 = Rect2(14.0, 60.0, 172.0, 80.0)
## The width at font scale 1.0 (the mock's Stage desktop and Quiet phone).
const BASE_WIDTH: float = 84.0
## The SVG's shapes in its own view units.
const CAPSULE: Rect2 = Rect2(22.0, 72.0, 156.0, 56.0)
const STROKE: float = 5.0
const DOT_SIDE_RADIUS: float = 6.0
const DOT_CENTRE_RADIUS: float = 15.0
const DOT_LEFT_X: float = 50.0
const DOT_RIGHT_X: float = 150.0
const DOT_CENTRE_X: float = 100.0
const DOT_Y: float = 100.0

## The width at font scale 1.0.
var base_width: float = BASE_WIDTH:
	set(value):
		base_width = value
		_resize()


func _init() -> void:
	name = "Symbol"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resize()


func _ready() -> void:
	ThemePalette.connect_changed(_on_setting_changed)


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


## The control's size for `width` at font scale 1.0 and `scale`, in whole
## pixels, with the crop's aspect.
static func size_for(width: float, scale: float) -> Vector2:
	var w: float = roundf(width * scale)
	return Vector2(w, roundf(w * VIEW.size.y / VIEW.size.x))


## The parts in `rect`, the crop fitted and centred in it. Each is a
## Dictionary: {name, token} and either {rect, width} (the capsule's
## outline, stroke centred on the rect) or {centre, radius} (a dot).
static func parts(rect: Rect2) -> Array[Dictionary]:
	var k: float = minf(rect.size.x / VIEW.size.x, rect.size.y / VIEW.size.y)
	var origin: Vector2 = rect.position + (rect.size - VIEW.size * k) * 0.5 - VIEW.position * k
	var out: Array[Dictionary] = []
	out.append({"name": &"capsule", "token": &"stage.ink",
		"rect": Rect2(origin + CAPSULE.position * k, CAPSULE.size * k), "width": STROKE * k})
	out.append({"name": &"dot_left", "token": &"stage.muted",
		"centre": origin + Vector2(DOT_LEFT_X, DOT_Y) * k, "radius": DOT_SIDE_RADIUS * k})
	out.append({"name": &"dot_right", "token": &"stage.muted",
		"centre": origin + Vector2(DOT_RIGHT_X, DOT_Y) * k, "radius": DOT_SIDE_RADIUS * k})
	out.append({"name": &"dot_centre", "token": &"light.solus",
		"centre": origin + Vector2(DOT_CENTRE_X, DOT_Y) * k, "radius": DOT_CENTRE_RADIUS * k})
	return out


## The capsule's closed line in `rect`. No point stands in it twice: where two
## arcs meet at the left and the right end the renderer left a small notch
## (phone audit, 24 December).
static func outline(rect: Rect2) -> PackedVector2Array:
	var points: PackedVector2Array = GlassPillBox.capsule_points(rect)
	points.append(points[0])
	return GlassPillBox.without_repeats(points)


## The colour a part's token is drawn in, for a contrast mode and a
## colour-blind mode.
static func color_of(token: StringName, hc: bool, mode: StringName) -> Color:
	return UiStyle.color_for(token, hc, mode)


func _draw() -> void:
	var hc: bool = UiStyle.high_contrast()
	var mode: StringName = UiStyle.color_blind_mode()
	for part: Dictionary in parts(Rect2(Vector2.ZERO, size)):
		var tint: Color = color_of(part["token"], hc, mode)
		if part.has("rect"):
			draw_polyline(outline(part["rect"]), tint, float(part["width"]), true)
		else:
			draw_circle(part["centre"], float(part["radius"]), tint, true, -1.0, true)


func _resize() -> void:
	custom_minimum_size = size_for(base_width, UiStyle.font_scale())
	queue_redraw()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_resize()
