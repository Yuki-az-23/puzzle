extends RefCounted
## GridGlass: the static part of every board cell (its board.bg ground and
## its glass square, or a Barrier's block) as ONE triangle list, drawn by the
## board's GridContainer itself, under its GridCell children, in a single
## draw command (light-perf fix, 2026-11-26).
##
##     const GridGlass := preload("res://src/grid/grid_glass.gd")
##     var mesh: Dictionary = GridGlass.build(cell_px, grid_size, walls, hc)
##     GridGlass.draw(grid.get_canvas_item(), mesh)   # from grid's `draw`
##
## WHY. Each GridCell drew its ground rect, its glass polygon and two
## antialiased polylines itself. The canvas renderer cannot join a polygon
## or a polyline with the next one, and an antialiased polyline is three
## commands (its line and its two feathers), so a 12 x 12 board spent about
## 1150 of the frame's 2600 draw calls and 41 000 primitives on a picture
## that never moves. That cost is the same at every graphics level, so it
## also hid what Light saves. One list is one draw call.
##
## THE PICTURE is GridCell's own (its LOOK header): the ground over the
## whole cell, then, inset by GridCell.GLASS_INSET, the rounded square
## (GridCell.glass_rect(), rounded_points()) in cell.glass with a 1 px
## cell.edge and a 1 px cell.top along its two top corners; high contrast: a
## 2 px cell.edge and no top line. A Barrier: the same shape in wall.fill,
## its brick hatch (2 px wall.hatch lines) and a 2 px wall.edge. Cells keep
## their order (row by row) and each cell's parts keep the order GridCell
## drew them in, so blending gives the same pixels. An antialiased line is
## its core at full alpha plus FEATHER px on each side fading to 0, mitred
## joints and ends that run on FEATHER px: the geometry of the renderer's
## own antialiased polyline. That it gives the same pixels was checked once
## by hand (2026-11-26, a screenshot diff against draw_polyline() in a
## SubViewport); no test repeats it, because a headless run has no
## renderer. tests/unit/test_grid_glass.gd guards only the geometry (the
## feather's reach, the mitres, the ends, the parts and their colours), so a
## change to FEATHER, the mitre clamp or the ends needs that screenshot
## check again. Nothing of it moves, glows or changes in a frame: the board
## builds it again only when the cell size, the board, the contrast mode or
## the colours change (`key()`), never per frame.
##
## Pure: static functions, no scene tree. The colours come from UiStyle.

const GridCell := preload("res://src/grid/grid_cell.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The antialiasing feather of a line, in px on each side.
const FEATHER: float = 1.25
## A cell smaller than this draws nothing (as GridCell._draw()).
const MIN_EXTENT: float = 4.0


## The mesh of a board of `grid_size` cells of `cell_px`: `walls` holds the
## Barrier cells (any value). Returns {"points": PackedVector2Array,
## "colors": PackedColorArray} (a plain triangle list: every three points
## are one triangle, one colour per point) in the grid's own pixels.
static func build(cell_px: float, grid_size: Vector2i, walls: Dictionary, high_contrast: bool) -> Dictionary:
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	if cell_px < MIN_EXTENT or grid_size.x <= 0 or grid_size.y <= 0:
		return {"points": points, "colors": colors}
	var glass: Dictionary = cell_template(cell_px, false, high_contrast)
	var wall: Dictionary = cell_template(cell_px, true, high_contrast)
	for y: int in grid_size.y:
		for x: int in grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			var template: Dictionary = wall if walls.has(pos) else glass
			var move: Transform2D = Transform2D(0.0, Vector2(pos) * cell_px)
			points.append_array(move * (template["points"] as PackedVector2Array))
			colors.append_array(template["colors"] as PackedColorArray)
	return {"points": points, "colors": colors}


## One cell of `cell_px` at the origin: a Barrier when `is_wall`, else a
## glass cell (the same triangle list as build()). `ground` false leaves
## out the board.bg ground (the title's glass row stands on the stage).
static func cell_template(cell_px: float, is_wall: bool, high_contrast: bool, ground: bool = true) -> Dictionary:
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var size: Vector2 = Vector2(cell_px, cell_px)
	if ground:
		_add_rect(points, colors, Rect2(Vector2.ZERO, size), UiStyle.color(&"board.bg"))
	var inner: Rect2 = GridCell.glass_rect(size)
	var shape: PackedVector2Array = GridCell.rounded_points(inner, cell_px * GridCell.GLASS_RADIUS)
	var outline: PackedVector2Array = shape.duplicate()
	outline.append(shape[0])
	if is_wall:
		_add_fan(points, colors, shape, UiStyle.color(&"wall.fill"))
		var hatch: Color = UiStyle.color(&"wall.hatch")
		var step: float = inner.size.y / 3.0
		for row: int in range(1, 3):
			var y: float = inner.position.y + step * float(row)
			_add_segment(points, colors, Vector2(inner.position.x, y), Vector2(inner.end.x, y), hatch, 2.0)
		for row: int in 3:
			var shift: float = 0.33 if row % 2 == 0 else 0.66
			var x: float = inner.position.x + inner.size.x * shift
			var top: float = inner.position.y + step * float(row)
			_add_segment(points, colors, Vector2(x, top), Vector2(x, top + step), hatch, 2.0)
		add_line(points, colors, outline, UiStyle.color(&"wall.edge"), 2.0)
		return {"points": points, "colors": colors}
	_add_fan(points, colors, shape, UiStyle.color(&"cell.glass"))
	if high_contrast:
		add_line(points, colors, outline, UiStyle.color(&"cell.edge"), 2.0)
		return {"points": points, "colors": colors}
	add_line(points, colors, outline, UiStyle.color(&"cell.edge"), 1.0)
	var top_light: Color = UiStyle.color(&"cell.top")
	if top_light.a > 0.0:
		add_line(points, colors, shape.slice(0, (GridCell.CORNER_SEGMENTS + 1) * 2), top_light, 1.0)
	return {"points": points, "colors": colors}


## What the mesh depends on; the board builds it again when this changes.
static func key(cell_px: float, grid_size: Vector2i, walls: Dictionary, high_contrast: bool) -> String:
	var tokens: PackedStringArray = PackedStringArray()
	for token: StringName in [&"board.bg", &"cell.glass", &"cell.edge", &"cell.top", &"wall.fill", &"wall.hatch", &"wall.edge"]:
		tokens.append(UiStyle.color(token).to_html())
	var wall_cells: Array = walls.keys()
	wall_cells.sort()
	return "%s|%s|%s|%s|%s" % [cell_px, grid_size, high_contrast, str(wall_cells), ",".join(tokens)]


## Draws a mesh from build() onto the canvas item `canvas`: one command.
static func draw(canvas: RID, mesh: Dictionary) -> void:
	var points: PackedVector2Array = mesh.get("points", PackedVector2Array())
	if points.size() < 3:
		return
	RenderingServer.canvas_item_add_triangle_array(canvas, PackedInt32Array(), points, mesh["colors"])


## An antialiased line through `path`, `width` px wide in `color`,
## appended as triangles, the way the renderer draws draw_polyline(path,
## color, width, true): the core at the colour's alpha and FEATHER px on
## each side fading to 0, mitred at every inner point, and at each end
## the line runs on FEATHER px more, fading to 0. A path whose last point
## is its first (a closed outline, as GridCell drew it) is a loop: mitred
## at every point and with no ends, as the renderer draws it.
static func add_line(points: PackedVector2Array, colors: PackedColorArray, path: PackedVector2Array, color: Color, width: float) -> void:
	var count: int = path.size()
	if count < 2 or color.a <= 0.0:
		return
	# A path that ends where it starts is a loop (as the renderer treats
	# it): mitred at every point, the first too, and no ends.
	var closed: bool = count > 3 and path[0].is_equal_approx(path[count - 1])
	if closed:
		path = path.slice(0, count - 1)
		count -= 1
	var half: float = width * 0.5
	var offsets: Array[float] = [-(half + FEATHER), -half, half, half + FEATHER]
	var clear: Color = Color(color.r, color.g, color.b, 0.0)
	var tints: Array[Color] = [clear, color, color, clear]
	var normals: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		normals.append(_miter(path, i, closed))
	for i: int in (count if closed else count - 1):
		var j: int = (i + 1) % count
		for band: int in 3:
			var a0: Vector2 = path[i] + normals[i] * offsets[band]
			var a1: Vector2 = path[i] + normals[i] * offsets[band + 1]
			var b0: Vector2 = path[j] + normals[j] * offsets[band]
			var b1: Vector2 = path[j] + normals[j] * offsets[band + 1]
			var ca0: Color = tints[band]
			var ca1: Color = tints[band + 1]
			points.append_array([a0, b0, b1, a0, b1, a1])
			colors.append_array([ca0, ca0, ca1, ca0, ca1, ca1])
	if closed:
		return
	# The ends: the core runs on FEATHER px, fading out.
	for end: int in [0, count - 1]:
		var inward: int = 1 if end == 0 else count - 2
		var along: Vector2 = path[end] - path[inward]
		if along.length_squared() < 0.000001:
			continue
		# A mitred frame: the core's end fades along the line, its feathers
		# across it, and the two meet on the diagonals.
		var at: Vector2 = path[end]
		var out: Vector2 = along.normalized() * FEATHER
		var core: Vector2 = normals[end] * half
		var rim: Vector2 = normals[end] * (half + FEATHER)
		points.append_array([at - core, at + core, at + out + rim, at - core, at + out + rim, at + out - rim,
			at - core, at - rim, at + out - rim, at + core, at + rim, at + out + rim])
		colors.append_array([color, color, clear, color, clear, clear, color, clear, clear, color, clear, clear])


## The mitred normal at point `i` of `path`, scaled so that a line keeps
## its width through the joint (at most twice the width at a sharp turn);
## at an end of an open path, the end segment's normal. `closed`: the path
## runs on from its last point to its first.
static func _miter(path: PackedVector2Array, i: int, closed: bool = false) -> Vector2:
	var count: int = path.size()
	if not closed and i == 0:
		return _normal(path[0], path[1])
	if not closed and i == count - 1:
		return _normal(path[i - 1], path[i])
	var n_prev: Vector2 = _normal(path[(i - 1 + count) % count], path[i])
	var n_next: Vector2 = _normal(path[i], path[(i + 1) % count])
	var sum: Vector2 = n_prev + n_next
	if sum.length_squared() < 0.000001:
		return n_next
	var miter: Vector2 = sum.normalized()
	return miter / maxf(miter.dot(n_next), 0.5)


static func _normal(a: Vector2, b: Vector2) -> Vector2:
	var d: Vector2 = b - a
	if d.length_squared() < 0.000001:
		return Vector2.ZERO
	return Vector2(-d.y, d.x).normalized()


## A straight line of `width` without antialiasing (as draw_line()).
static func _add_segment(points: PackedVector2Array, colors: PackedColorArray, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var d: Vector2 = b - a
	if d.length_squared() < 0.000001:
		return
	var n: Vector2 = Vector2(-d.y, d.x).normalized() * width * 0.5
	points.append_array([a - n, b - n, b + n, a - n, b + n, a + n])
	for k: int in 6:
		colors.append(color)


static func _add_rect(points: PackedVector2Array, colors: PackedColorArray, rect: Rect2, color: Color) -> void:
	var a: Vector2 = rect.position
	var b: Vector2 = Vector2(rect.end.x, rect.position.y)
	var c: Vector2 = rect.end
	var d: Vector2 = Vector2(rect.position.x, rect.end.y)
	points.append_array([a, b, c, a, c, d])
	for k: int in 6:
		colors.append(color)


## A convex polygon as a fan from its first point.
static func _add_fan(points: PackedVector2Array, colors: PackedColorArray, shape: PackedVector2Array, color: Color) -> void:
	for i: int in range(1, shape.size() - 1):
		points.append_array([shape[0], shape[i], shape[i + 1]])
		colors.append_array([color, color, color])
