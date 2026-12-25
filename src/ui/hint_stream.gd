extends Control
## HintStream: the light on one stream of the board, the hint's first press
## (phone audit 2026-12-22, D3: one mark for one fact). A soft band in
## light.solus along the line the path preview already draws, from its Emitter
## through every piece to its end, and a glow under the cross that already
## stands there. Nothing is drawn a second time: no cross, no bead, no box.
##
##     const HintStream := preload("res://src/ui/hint_stream.gd")
##     var stream: HintStream = HintStream.new()
##     path_layer.add_child(stream)              # under the preview's dashes
##     stream.show_line(HintStream.mesh(path, counts, cell, color, flat, pieces), cross, radius, still)
##     stream.leave()                            # it falls and frees itself
##
## THE BAND (mesh(), pure). `path` is HintPlanner's {cells, links}: the
## stream's cells and its steps from one to the next, with every arm behind a
## Prism. Every cell of it is a middle square and one arm to each cell the
## stream comes from or goes on to, each once, so a stream that turns, splits
## or crosses itself has one strength everywhere; a step off the board is an
## arm to its edge. A cell in `counts` (an Emitter, an Observer) is left
## out whole: its bead, its number and its ring stay as they are, and in the
## cell beside it the band fades out towards their common edge. Across, the
## light falls from the line to nothing at BAND_SHARE of a cell. `flat` (high
## contrast, which has no glow): a strip of one strength, BAND_SHARE_FLAT wide
## and at least FLAT_LEAST px (band_width()), so that on a small cell it is
## seen on both sides of the preview's line.
## ROUND A PIECE. A pill covers the band of its own cell, so the one empty cell
## before it looked like the lit thing (a new reader of "turn a Kin in the lit
## stream": "no Kin sits in the lit stream"). A cell in `pieces` is lit all
## round its pill: whole up to PIECE_CORE of a cell from the centre, dark at
## the cell's edge; `flat`: one square of PIECE_FLAT_SHARE of the cell.
## THE GLOW under the cross: a disc of `radius` px that fades outwards;
## glow_radius() keeps it off the counts near it. None when `still`.
## TIME: the light rises over StageLight.RISE_SECONDS, breathes slowly
## (BREATH_SECONDS) and falls over FALL_SECONDS when it leaves. `still` (reduced
## motion, high contrast): it is there at once, does not move and leaves at
## once. step() is its clock, for tests.

const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The band's whole width as a share of a cell, soft and flat.
const BAND_SHARE: float = 0.62
const BAND_SHARE_FLAT: float = 0.3
## The flat strip's least width in px (the line and its dark line are 6).
const FLAT_LEAST: float = 14.0
## ROUND A PIECE: how far from the centre it is whole (a little past a pill's
## long side), and the flat square's width, as shares of a cell.
const PIECE_CORE: float = 0.3
const PIECE_FLAT_SHARE: float = 0.92
## Its strength on the line, and the flat strip's.
const BAND_ALPHA: float = 0.55
const FLAT_ALPHA: float = 0.45
## The glow under the cross: its reach as a share of a cell, its strength.
const GLOW_SHARE: float = 0.42
const GLOW_ALPHA: float = 0.6
const GLOW_POINTS: int = 28
## One slow breath, and how far it dims the light.
const BREATH_SECONDS: float = 2.4
const BREATH_DEPTH: float = 0.25

const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## 0 dark .. 1 whole.
var level: float = 0.0
## True once leave() was called.
var leaving: bool = false

var _mesh: Dictionary = {}
var _cross: Vector2 = Vector2.INF
var _radius: float = 0.0
var _still: bool = false
var _time: float = 0.0


func _init() -> void:
	name = "HintStream"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_process(false)


## The light on `line` (mesh()) and the glow of `radius` px round `cross`
## (Vector2.INF: the stream ends without one).
func show_line(line: Dictionary, cross: Vector2, radius: float, still: bool) -> void:
	_mesh = line
	_cross = cross
	_radius = radius
	_still = still
	set_process(not still)
	step(0.0)
	queue_redraw()


## The light goes out and the node with it.
func leave() -> void:
	leaving = true
	if _still or level <= 0.0:
		queue_free()


func _process(delta: float) -> void:
	step(delta)
	if leaving and level <= 0.0:
		queue_free()


## Moves the light on by `delta` seconds.
func step(delta: float) -> void:
	_time += maxf(delta, 0.0)
	level = 1.0 if _still else StageLight.toward(level, not leaving, delta)
	var breath: float = 1.0 if _still else 1.0 - BREATH_DEPTH * (0.5 + 0.5 * sin(TAU * _time / BREATH_SECONDS))
	self_modulate.a = level * breath


# ----------------------------------------------------------------------------
# The picture (pure)
# ----------------------------------------------------------------------------

## THE BAND: triangles {points: PackedVector2Array, colors: PackedColorArray}
## in cells of `cell` px, `color` at the band's strength, and ROUND A PIECE for
## every cell in `pieces`.
static func mesh(path: Dictionary, counts: Dictionary[Vector2i, bool], cell: float, color: Color, flat: bool, pieces: Dictionary[Vector2i, bool] = {}) -> Dictionary:
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var cells: Array = path.get("cells", [])
	if cells.size() < 2 or cell <= 0.0:
		return {"points": points, "colors": colors}
	var ways: Dictionary[Vector2i, Array] = {}
	for link: Array in path["links"]:
		_join(ways, link[0], link[1])
	var half: float = band_width(cell, flat) * 0.5
	var lit: Color = Color(color, FLAT_ALPHA if flat else BAND_ALPHA)
	var edge: Color = lit if flat else Color(color, 0.0)
	for at: Vector2i in cells:
		if counts.has(at):
			continue
		var fading: Array[Vector2i] = []
		for side: Vector2i in SIDES:
			if not flat and counts.has(at + side):
				fading.append(side)
		var center: Vector2 = (Vector2(at) + Vector2(0.5, 0.5)) * cell
		if not pieces.has(at):
			_add_cell(points, colors, center, ways[at], fading, half, cell * 0.5, lit, edge)
		elif flat:
			_add_cell(points, colors, center, ways[at], fading, cell * PIECE_FLAT_SHARE * 0.5, cell * 0.5, lit, edge)
		else:
			_add_round(points, colors, center, ways[at], fading, cell * PIECE_CORE, cell * 0.5, lit, edge)
	return {"points": points, "colors": colors}


## The band's whole width on cells of `cell` px.
static func band_width(cell: float, flat: bool) -> float:
	var soft: float = cell * BAND_SHARE
	return minf(maxf(cell * BAND_SHARE_FLAT, FLAT_LEAST), soft) if flat else soft


## Notes that the stream goes from the cell `a` to its neighbour `b`.
static func _join(ways: Dictionary[Vector2i, Array], a: Vector2i, b: Vector2i) -> void:
	for pair: Array in [[a, b - a], [b, a - b]]:
		var at: Vector2i = pair[0]
		var side: Vector2i = pair[1]
		if not ways.has(at):
			ways[at] = []
		if not ways[at].has(side):
			ways[at].append(side)


## One cell of the band: its middle square, a fan from the centre, and its
## arms to the cell's edge (`reach` px from the centre). `lit` on the line,
## `edge` at `half` px beside it, and at the end of an arm on a `fading` side.
static func _add_cell(points: PackedVector2Array, colors: PackedColorArray, center: Vector2, sides: Array, fading: Array[Vector2i], half: float, reach: float, lit: Color, edge: Color) -> void:
	for index: int in SIDES.size():
		var side: Vector2 = Vector2(SIDES[index])
		var next: Vector2 = Vector2(SIDES[(index + 1) % SIDES.size()])
		var open: bool = sides.has(SIDES[index])
		var next_open: bool = sides.has(SIDES[(index + 1) % SIDES.size()])
		var corner: Vector2 = center + (side + next) * half
		_add_triangle(points, colors, center, center + side * half, corner, lit, lit if open else edge, edge)
		_add_triangle(points, colors, center, corner, center + next * half, lit, edge, lit if next_open else edge)
		if not open:
			continue
		var near: Vector2 = center + side * half
		var far: Vector2 = center + side * reach
		var end: Color = edge if fading.has(SIDES[index]) else lit
		for across: Vector2 in [next * half, -next * half]:
			_add_triangle(points, colors, near, far, far + across, lit, end, edge)
			_add_triangle(points, colors, near, far + across, near + across, lit, edge, edge)


## ROUND A PIECE, soft: a square of `core` px to each side, whole, and from it
## a slope to `edge` at the cell's edge (`reach` px from the centre), but on
## the line towards every side the stream goes on to (not a `fading` one).
static func _add_round(points: PackedVector2Array, colors: PackedColorArray, center: Vector2, sides: Array, fading: Array[Vector2i], core: float, reach: float, lit: Color, edge: Color) -> void:
	for index: int in SIDES.size():
		var side: Vector2 = Vector2(SIDES[index])
		var next: Vector2 = Vector2(SIDES[(index + 1) % SIDES.size()])
		var near: Array[Vector2] = [center + (side - next) * core, center + (side + next) * core]
		var far: Array[Vector2] = [center + (side - next) * reach, center + (side + next) * reach]
		var out: Vector2 = center + side * reach
		var end: Color = lit if sides.has(SIDES[index]) and not fading.has(SIDES[index]) else edge
		_add_triangle(points, colors, center, near[0], near[1], lit, lit, lit)
		_add_triangle(points, colors, near[0], far[0], out, lit, edge, end)
		_add_triangle(points, colors, near[0], out, near[1], lit, end, lit)
		_add_triangle(points, colors, near[1], out, far[1], lit, end, edge)


static func _add_triangle(points: PackedVector2Array, colors: PackedColorArray, a: Vector2, b: Vector2, c: Vector2, color_a: Color, color_b: Color, color_c: Color) -> void:
	points.append_array([a, b, c])
	colors.append_array([color_a, color_b, color_c])


## THE GLOW's radius round a cross at `at`: `wanted`, or less where one of the
## `avoid` rects (the counts the cells draw) is nearer.
static func glow_radius(at: Vector2, wanted: float, avoid: Array[Rect2]) -> float:
	var radius: float = wanted
	for rect: Rect2 in avoid:
		radius = minf(radius, at.distance_to(at.clamp(rect.position, rect.end)))
	return maxf(radius, 0.0)


func _draw() -> void:
	var points: PackedVector2Array = (_mesh.get("points", PackedVector2Array()) as PackedVector2Array).duplicate()
	var colors: PackedColorArray = (_mesh.get("colors", PackedColorArray()) as PackedColorArray).duplicate()
	if not _still and _radius >= 1.0 and _cross != Vector2.INF:
		var ink: Color = UiStyle.color(&"light.solus")
		for index: int in GLOW_POINTS:
			var from: Vector2 = Vector2.from_angle(TAU * float(index) / float(GLOW_POINTS)) * _radius
			var to: Vector2 = Vector2.from_angle(TAU * float(index + 1) / float(GLOW_POINTS)) * _radius
			_add_triangle(points, colors, _cross, _cross + from, _cross + to, Color(ink, GLOW_ALPHA), Color(ink, 0.0), Color(ink, 0.0))
	if not points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(range(points.size())), points, colors)
