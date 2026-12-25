extends RefCounted
## Plate: the small dark plate a number or a few words stand on over the
## board, so that they are read on any cell, path or glow: a stream's count
## ("x3") and a note ("9 at most: 3 lost") while a wave is planned
## (game_board.gd THE STREAM, CAP LOSS), and, while it plays, a floating word
## and the number of beads too small to carry their own (ParticleSpawner).
## One look for all of them (phone audit 2026-12-22).
##
##     const Plate := preload("res://src/ui/look/plate.gd")
##     var size: Vector2 = Plate.size_of(face, "x3", 12)
##     Plate.add(mesh, Rect2(at - size * 0.5, size), edge_color, high_contrast)
##     mesh.draw(canvas)
##     Plate.write(canvas, face, rect, "x3", 12, ink)
##
## Static functions, no scene tree. The caller gathers every plate in one
## LineMesh (one draw call) and then writes the texts. A plate's triangles
## are made once per size, colour and alpha and kept (_kept), because the
## plates of a replay move with their beads in every frame.

const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## How dark the plate is (in high contrast it is solid).
const FILL_ALPHA: float = 0.88
## The corner as a share of the plate's height, and its straight pieces.
const CORNER: float = 0.4
const CORNER_SEGMENTS: int = 4
## Its edge line, px, and in high contrast.
const EDGE: float = 1.25
const EDGE_HC: float = 2.0
## A digit's middle over the baseline, as a share of the text size.
const DIGIT_MIDDLE: float = 0.365
## Alphas are kept in steps this fine, and at most this many plates are kept.
const ALPHA_STEPS: float = 16.0
const KEEP_MOST: int = 96

# "size, edge, alpha, contrast, feather" -> LineMesh of the plate at the origin.
static var _kept: Dictionary[Array, LineMesh] = {}


## The size of a plate round `text` at `px`.
static func size_of(face: Font, text: String, px: int) -> Vector2:
	return size_for(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, px)


## The size of a plate round a text `wide` px wide at `px`.
static func size_for(wide: float, px: int) -> Vector2:
	return Vector2(wide + float(px) * 0.6, float(px) * 0.72 + maxf(5.0, float(px) * 0.45))


## The radius of the corners of the plate over `rect`, px.
static func corner_of(rect: Rect2) -> float:
	return minf(rect.size.y * CORNER, minf(rect.size.x, rect.size.y) * 0.5)


## Adds a dark plate over `rect` with an edge in `edge` (none where its
## alpha is 0) to `mesh`. `alpha`: the whole plate's.
static func add(mesh: LineMesh, rect: Rect2, edge: Color, high_contrast: bool, alpha: float = 1.0) -> void:
	var shown: float = snappedf(clampf(alpha, 0.0, 1.0), 1.0 / ALPHA_STEPS)
	if shown <= 0.0 or not rect.has_area():
		return
	var key: Array = [rect.size.snappedf(0.01), edge, shown, high_contrast, mesh.feather]
	var plate: LineMesh = _kept.get(key)
	if plate == null:
		if _kept.size() >= KEEP_MOST:
			_kept.clear()
		plate = _make(rect.size, edge, high_contrast, shown, mesh.feather)
		_kept[key] = plate
	mesh.points.append_array(Transform2D(0.0, rect.position) * plate.points)
	mesh.colors.append_array(plate.colors)


## The edge of a plate that counts particles of `type` (never colour alone:
## the number is the news); a quiet one where they are of several (-1).
static func particle_edge(type: int, high_contrast: bool) -> Color:
	if high_contrast:
		return Color.WHITE
	return ThemePalette.particle_color(type).lightened(0.25) if type >= 0 else UiStyle.color(&"stage.muted")


## Writes `text` in the middle of `rect`.
static func write(canvas: CanvasItem, face: Font, rect: Rect2, text: String, px: int, ink: Color) -> void:
	var wide: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	canvas.draw_string(
		face, rect.get_center() + Vector2(-wide * 0.5, float(px) * DIGIT_MIDDLE), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink,
		TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND, direction_of(text))


## Which way `text` is written. A text with no letter takes the language's
## way, and in Hebrew "+20" would then read "20+": a number goes left to
## right in every language.
static func direction_of(text: String) -> TextServer.Direction:
	for at: int in text.length():
		if text.unicode_at(at) >= 0x41:
			return TextServer.DIRECTION_AUTO
	return TextServer.DIRECTION_LTR


static func _make(size: Vector2, edge: Color, high_contrast: bool, alpha: float, feather: float) -> LineMesh:
	var plate: LineMesh = LineMesh.new(feather)
	var points: PackedVector2Array = _outline(size, corner_of(Rect2(Vector2.ZERO, size)))
	plate.shape(points, Color(0.0, 0.0, 0.0, (1.0 if high_contrast else FILL_ALPHA) * alpha))
	if edge.a > 0.0:
		points.append(points[0])
		plate.line(points, Color(edge, edge.a * alpha), EDGE_HC if high_contrast else EDGE)
	return plate


## A rectangle of `size` at the origin with round corners.
static func _outline(size: Vector2, radius: float) -> PackedVector2Array:
	var r: float = clampf(radius, 0.0, minf(size.x, size.y) * 0.5)
	var centers: Array[Vector2] = [Vector2(r, r), Vector2(size.x - r, r), Vector2(size.x - r, size.y - r), Vector2(r, size.y - r)]
	var points: PackedVector2Array = PackedVector2Array()
	for corner: int in 4:
		for i: int in CORNER_SEGMENTS + 1:
			points.append(centers[corner] + Vector2.from_angle(PI * (1.0 + 0.5 * (float(corner) + float(i) / float(CORNER_SEGMENTS)))) * r)
	return points
