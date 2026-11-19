extends RefCounted
## Flag pictures for the language picker (spec 15.22), drawn in code: no
## emoji, no font glyph, no image file, so they look the same on every
## platform and in the web export.
##
##   LanguageFlags.draw_flag(canvas, &"nl", rect)
##
## draws the flag of a language (I18n.LANGUAGES) filling `rect` (best at
## 3:2). English: the United Kingdom; Dutch: the Netherlands; Hebrew: Israel;
## Russian: Russia; Polish: Poland; Romansh: Switzerland (Romansh is a
## national language of Switzerland and has no flag of its own). The Swiss
## flag is square; in a 3:2 tile its red field fills the tile and the cross
## keeps the official proportions of the square's height.
##
## The colours are each country's official flag colours. They are picture
## content, like the operator colours, not UI chrome, so they are constants
## here and not UiStyle tokens, and they do not change in high contrast or a
## colour-blind mode. A flag never carries meaning alone: every flag button
## has the language's name (I18n.native_name()) as its accessible name and
## tooltip, and the selected one is marked by shape (LanguagePicker).
##
## Geometry is plain polygons clipped to `rect` (Geometry2D), so a diagonal
## never pokes out of the tile at any size.

const UK_BLUE := Color("#012169")
const UK_RED := Color("#c8102e")
const NL_RED := Color("#ae1c28")
const NL_BLUE := Color("#21468b")
const IL_BLUE := Color("#0038b8")
const RU_BLUE := Color("#0039a6")
const RU_RED := Color("#d52b1e")
const PL_RED := Color("#dc143c")
const CH_RED := Color("#da291c")
const WHITE := Color("#ffffff")

## The flag's own country (for tests and descriptions), by language.
const COUNTRY: Dictionary[StringName, String] = {
	&"en": "United Kingdom",
	&"nl": "Netherlands",
	&"he": "Israel",
	&"ru": "Russia",
	&"pl": "Poland",
	&"rm": "Switzerland",
}


## Draws the flag of `code` into `rect`. An unknown code draws nothing.
static func draw_flag(canvas: CanvasItem, code: StringName, rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	match code:
		&"en":
			_draw_uk(canvas, rect)
		&"nl":
			_draw_stripes(canvas, rect, [NL_RED, WHITE, NL_BLUE])
		&"he":
			_draw_israel(canvas, rect)
		&"ru":
			_draw_stripes(canvas, rect, [WHITE, RU_BLUE, RU_RED])
		&"pl":
			_draw_stripes(canvas, rect, [WHITE, PL_RED])
		&"rm":
			_draw_swiss(canvas, rect)


## The colours a flag uses, for tests (every flag must draw something).
static func colors(code: StringName) -> Array[Color]:
	match code:
		&"en":
			return [UK_BLUE, WHITE, UK_RED]
		&"nl":
			return [NL_RED, WHITE, NL_BLUE]
		&"he":
			return [WHITE, IL_BLUE]
		&"ru":
			return [WHITE, RU_BLUE, RU_RED]
		&"pl":
			return [WHITE, PL_RED]
		&"rm":
			return [CH_RED, WHITE]
	return []


## Horizontal bands of equal height, top to bottom.
static func _draw_stripes(canvas: CanvasItem, rect: Rect2, bands: Array) -> void:
	var h: float = rect.size.y / float(bands.size())
	for i: int in bands.size():
		var top: float = rect.position.y + h * i
		# Round the joins so no hairline of the background shows between bands.
		var bottom: float = rect.end.y if i == bands.size() - 1 else rect.position.y + h * (i + 1) + 0.5
		canvas.draw_rect(Rect2(rect.position.x, top, rect.size.x, bottom - top), bands[i])


## United Kingdom, 2:1 design scaled into `rect`: the counterchanged red
## saltire (on the anticlockwise side of each arm, seen from the centre),
## then the St George's cross with its white border.
static func _draw_uk(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, UK_BLUE)
	var unit: float = rect.size.y / 30.0  # the flag is 30 units tall
	var centre: Vector2 = rect.get_center()
	var corners: Array[Vector2] = [
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
	]
	for corner: Vector2 in corners:
		var quadrant: Rect2 = Rect2(centre, Vector2.ZERO).expand(corner)
		var quad_poly: PackedVector2Array = _rect_polygon(quadrant)
		var direction: Vector2 = (corner - centre).normalized()
		# Anticlockwise as seen on screen (y grows downwards).
		var side: Vector2 = Vector2(direction.y, -direction.x)
		var length: float = centre.distance_to(corner) + unit * 6.0
		_fill_clipped(canvas, _band(centre, direction, side, -3.0 * unit, 3.0 * unit, length), quad_poly, WHITE)
		_fill_clipped(canvas, _band(centre, direction, side, 0.0, 2.0 * unit, length), quad_poly, UK_RED)
	# The cross: white 10 units, red 6 units.
	for pair: Array in [[10.0, WHITE], [6.0, UK_RED]]:
		var w: float = float(pair[0]) * unit
		var color: Color = pair[1]
		canvas.draw_rect(Rect2(rect.position.x, centre.y - w / 2.0, rect.size.x, w), color)
		canvas.draw_rect(Rect2(centre.x - w / 2.0, rect.position.y, w, rect.size.y), color)


## Israel: two blue stripes and the Star of David (two outlined triangles),
## after the official 160 x 220 design.
static func _draw_israel(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, WHITE)
	var unit: float = rect.size.y / 160.0
	var stripe: float = 25.0 * unit
	var gap: float = 15.0 * unit
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y + gap, rect.size.x, stripe), IL_BLUE)
	canvas.draw_rect(Rect2(rect.position.x, rect.end.y - gap - stripe, rect.size.x, stripe), IL_BLUE)
	var centre: Vector2 = rect.get_center()
	var radius: float = 30.0 * unit  # the star's outer radius
	var line: float = maxf(5.5 * unit, 1.0)
	for start: float in [-PI / 2.0, PI / 2.0]:
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in 4:
			var angle: float = start + TAU * float(i % 3) / 3.0
			points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
		canvas.draw_polyline(points, IL_BLUE, line, true)


## Switzerland: a red field and the white cross (arms 6 wide and 7 long
## around a 6 x 6 centre, on a 32-unit square of the tile's height).
static func _draw_swiss(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, CH_RED)
	var unit: float = rect.size.y / 32.0
	var centre: Vector2 = rect.get_center()
	var arm: float = 6.0 * unit
	var span: float = 20.0 * unit
	canvas.draw_rect(Rect2(centre.x - arm / 2.0, centre.y - span / 2.0, arm, span), WHITE)
	canvas.draw_rect(Rect2(centre.x - span / 2.0, centre.y - arm / 2.0, span, arm), WHITE)


## A band along `direction` from `origin`, between `from` and `to` along `side`.
static func _band(origin: Vector2, direction: Vector2, side: Vector2, from: float, to: float, length: float) -> PackedVector2Array:
	return PackedVector2Array([
		origin + side * from,
		origin + side * from + direction * length,
		origin + side * to + direction * length,
		origin + side * to,
	])


static func _fill_clipped(canvas: CanvasItem, polygon: PackedVector2Array, clip: PackedVector2Array, color: Color) -> void:
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(polygon, clip):
		# intersect_polygons() can also return holes (clockwise); a convex
		# band clipped by a rectangle never has one, but skip them anyway.
		if piece.size() >= 3 and not Geometry2D.is_polygon_clockwise(piece):
			canvas.draw_colored_polygon(piece, color)


static func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
