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
## own antialiased polyline (LineMesh.add_line()). That it gives the same
## pixels was checked once by hand (2026-11-26, a screenshot diff against
## draw_polyline() in a SubViewport); no test repeats it, because a headless
## run has no renderer. tests/unit/test_grid_glass.gd guards only the geometry (the
## feather's reach, the mitres, the ends, the parts and their colours), so a
## change to FEATHER, the mitre clamp or the ends needs that screenshot
## check again. Nothing of it moves, glows or changes in a frame: the board
## builds it again only when the cell size, the board, the contrast mode or
## the colours change (`key()`), never per frame.
##
## Pure: static functions, no scene tree. The colours come from UiStyle.

const GridCell := preload("res://src/grid/grid_cell.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The antialiasing feather of a line, in px on each side.
const FEATHER: float = LineMesh.FEATHER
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
		LineMesh.add_fan(points, colors, shape, UiStyle.color(&"wall.fill"))
		var hatch: Color = UiStyle.color(&"wall.hatch")
		var step: float = inner.size.y / 3.0
		for row: int in range(1, 3):
			var y: float = inner.position.y + step * float(row)
			LineMesh.add_segment(points, colors, Vector2(inner.position.x, y), Vector2(inner.end.x, y), hatch, 2.0)
		for row: int in 3:
			var shift: float = 0.33 if row % 2 == 0 else 0.66
			var x: float = inner.position.x + inner.size.x * shift
			var top: float = inner.position.y + step * float(row)
			LineMesh.add_segment(points, colors, Vector2(x, top), Vector2(x, top + step), hatch, 2.0)
		add_line(points, colors, outline, UiStyle.color(&"wall.edge"), 2.0)
		return {"points": points, "colors": colors}
	LineMesh.add_fan(points, colors, shape, UiStyle.color(&"cell.glass"))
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
## color, width, true) (LineMesh.add_line(), which holds the geometry).
static func add_line(points: PackedVector2Array, colors: PackedColorArray, path: PackedVector2Array, color: Color, width: float) -> void:
	LineMesh.add_line(points, colors, path, color, width, FEATHER)


static func _add_rect(points: PackedVector2Array, colors: PackedColorArray, rect: Rect2, color: Color) -> void:
	var a: Vector2 = rect.position
	var b: Vector2 = Vector2(rect.end.x, rect.position.y)
	var c: Vector2 = rect.end
	var d: Vector2 = Vector2(rect.position.x, rect.end.y)
	points.append_array([a, b, c, a, c, d])
	for k: int in 6:
		colors.append(color)
