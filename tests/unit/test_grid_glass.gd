extends "res://tests/test_base.gd"
## GridGlass (src/grid/grid_glass.gd): the board's cells' ground and glass
## as one triangle list (light-perf fix). A plain triangle list (a point
## count that is a multiple of 3, one colour per point), one board.bg quad
## at the start of every cell, row by row, every point inside its own cell,
## a Barrier in its own tokens, no top light in high contrast, nothing
## below MIN_EXTENT, a key that follows what the mesh depends on, and
## antialiased lines drawn as the renderer draws them: open paths with two
## ends, closed outlines as loops without ends.

const GridGlass := preload("res://src/grid/grid_glass.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SETTINGS_PATH: String = "user://test_grid_glass_settings.cfg"
const CELL: float = 64.0


func test_build_is_a_plain_triangle_list() -> void:
	var mesh: Dictionary = GridGlass.build(CELL, Vector2i(3, 2), {}, false)
	var points: PackedVector2Array = mesh["points"]
	var colors: PackedColorArray = mesh["colors"]
	assert_true(points.size() > 0, "something is drawn")
	assert_eq(points.size() % 3, 0, "every three points are one triangle")
	assert_eq(colors.size(), points.size(), "one colour per point")
	var one: int = (GridGlass.cell_template(CELL, false, false)["points"] as PackedVector2Array).size()
	assert_eq(points.size(), one * 6, "six cells of the same template")


func test_every_cell_starts_with_its_ground() -> void:
	var size: Vector2i = Vector2i(3, 2)
	var mesh: Dictionary = GridGlass.build(CELL, size, {}, false)
	var points: PackedVector2Array = mesh["points"]
	var colors: PackedColorArray = mesh["colors"]
	var one: int = points.size() / (size.x * size.y)
	var ground: Color = UiStyle.color(&"board.bg")
	for y: int in size.y:
		for x: int in size.x:
			var start: int = (y * size.x + x) * one
			var cell: Rect2 = Rect2(Vector2(x, y) * CELL, Vector2(CELL, CELL))
			var quad: Rect2 = Rect2(points[start], Vector2.ZERO)
			for k: int in 6:
				quad = quad.expand(points[start + k])
				assert_eq(colors[start + k], ground, "cell %d,%d starts with board.bg" % [x, y])
			assert_true(quad.is_equal_approx(cell), "the ground covers cell %d,%d (%s)" % [x, y, quad])


func test_every_point_stays_inside_its_cell() -> void:
	var size: Vector2i = Vector2i(4, 3)
	var walls: Dictionary = {Vector2i(1, 1): true}
	for contrast: bool in [false, true]:
		var mesh: Dictionary = GridGlass.build(CELL, size, walls, contrast)
		var points: PackedVector2Array = mesh["points"]
		var glass: int = (GridGlass.cell_template(CELL, false, contrast)["points"] as PackedVector2Array).size()
		var wall: int = (GridGlass.cell_template(CELL, true, contrast)["points"] as PackedVector2Array).size()
		var start: int = 0
		var outside: int = 0
		for y: int in size.y:
			for x: int in size.x:
				var count: int = wall if walls.has(Vector2i(x, y)) else glass
				var cell: Rect2 = Rect2(Vector2(x, y) * CELL, Vector2(CELL, CELL)).grow(0.001)
				for k: int in count:
					if not cell.has_point(points[start + k]):
						outside += 1
				start += count
		assert_eq(start, points.size(), "the cells' parts add up (contrast %s)" % contrast)
		assert_eq(outside, 0, "no feather reaches the next cell (contrast %s)" % contrast)


func test_a_barrier_uses_its_own_tokens() -> void:
	var wall: PackedColorArray = GridGlass.cell_template(CELL, true, false)["colors"]
	var glass: PackedColorArray = GridGlass.cell_template(CELL, false, false)["colors"]
	for token: StringName in [&"wall.fill", &"wall.hatch", &"wall.edge"]:
		assert_true(_has_rgb(wall, UiStyle.color(token)), "a Barrier draws %s" % token)
	assert_false(_has_exact(wall, UiStyle.color(&"cell.glass")), "a Barrier has no glass fill")
	assert_true(_has_exact(glass, UiStyle.color(&"cell.glass")), "a cell has its glass fill")
	assert_true(_has_rgb(glass, UiStyle.color(&"cell.edge")), "and its edge")


func test_high_contrast_has_no_top_light() -> void:
	var entry: Array = _settings()
	var settings: Node = entry[0]
	var was: bool = settings.get(&"high_contrast_mode")
	settings.set(&"high_contrast_mode", false)
	var top: Color = UiStyle.color(&"cell.top")
	var normal: PackedColorArray = GridGlass.cell_template(CELL, false, false)["colors"]
	if top.a > 0.0:
		assert_true(_has_exact(normal, top), "the top light is drawn in the normal look")
	var normal_key: String = GridGlass.key(CELL, Vector2i(3, 3), {}, false)
	settings.set(&"high_contrast_mode", true)
	var contrast: PackedColorArray = GridGlass.cell_template(CELL, false, true)["colors"]
	# Only the ground, the glass and the edge show (a feather fades to clear).
	var shown: Array[Color] = [UiStyle.color(&"board.bg"), UiStyle.color(&"cell.glass"), UiStyle.color(&"cell.edge")]
	var stray: int = 0
	for c: Color in contrast:
		if c.a > 0.0 and not shown.has(c):
			stray += 1
	assert_eq(stray, 0, "no top light in high contrast, only ground, glass and edge")
	assert_true(contrast.size() < normal.size() or top.a <= 0.0, "one line fewer than the normal look")
	var contrast_key: String = GridGlass.key(CELL, Vector2i(3, 3), {}, true)
	assert_ne(contrast_key, normal_key, "the key follows the contrast mode and its colours")
	settings.set(&"high_contrast_mode", was)
	_drop_settings(entry)


func test_key_follows_size_board_and_walls() -> void:
	var base: String = GridGlass.key(CELL, Vector2i(3, 3), {}, false)
	assert_eq(GridGlass.key(CELL, Vector2i(3, 3), {}, false), base, "the same board, the same key")
	assert_ne(GridGlass.key(CELL + 1.0, Vector2i(3, 3), {}, false), base, "cell size")
	assert_ne(GridGlass.key(CELL, Vector2i(4, 3), {}, false), base, "board size")
	assert_ne(GridGlass.key(CELL, Vector2i(3, 3), {Vector2i(0, 0): true}, false), base, "a Barrier")
	var two: String = GridGlass.key(CELL, Vector2i(3, 3), {Vector2i(0, 0): true, Vector2i(2, 1): true}, false)
	assert_eq(GridGlass.key(CELL, Vector2i(3, 3), {Vector2i(2, 1): true, Vector2i(0, 0): true}, false), two, "the Barriers' order does not matter")


func test_nothing_below_min_extent() -> void:
	var tiny: Dictionary = GridGlass.build(GridGlass.MIN_EXTENT - 0.5, Vector2i(3, 3), {}, false)
	assert_eq((tiny["points"] as PackedVector2Array).size(), 0, "a cell below MIN_EXTENT draws nothing")
	var empty: Dictionary = GridGlass.build(CELL, Vector2i.ZERO, {}, false)
	assert_eq((empty["points"] as PackedVector2Array).size(), 0, "an empty board draws nothing")


func test_open_lines_have_ends_and_closed_outlines_do_not() -> void:
	var square: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10)])
	var open_points: PackedVector2Array = PackedVector2Array()
	var open_colors: PackedColorArray = PackedColorArray()
	GridGlass.add_line(open_points, open_colors, square, Color.WHITE, 1.0)
	# Three bands of two triangles per segment, and three triangles per end.
	assert_eq(open_points.size(), 3 * 18 + 2 * 12, "an open path: 3 segments and 2 ends")
	var loop: PackedVector2Array = square.duplicate()
	loop.append(square[0])
	var loop_points: PackedVector2Array = PackedVector2Array()
	var loop_colors: PackedColorArray = PackedColorArray()
	GridGlass.add_line(loop_points, loop_colors, loop, Color.WHITE, 1.0)
	assert_eq(loop_points.size(), 4 * 18, "a closed outline: 4 segments and no ends")
	assert_eq(loop_colors.size(), loop_points.size())
	# A loop is mitred at its first point too: the outer feather at the
	# corner (0, 0) sits on the diagonal.
	var reach: float = 0.5 + GridGlass.FEATHER
	var corner: Vector2 = Vector2(-reach, -reach)
	var found: bool = false
	for p: Vector2 in loop_points:
		if p.is_equal_approx(corner):
			found = true
	assert_true(found, "the first corner is mitred (%s)" % corner)


func test_lines_fade_to_clear_at_their_rims() -> void:
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var ink: Color = Color(0.2, 0.4, 0.6, 0.8)
	GridGlass.add_line(points, colors, PackedVector2Array([Vector2(0, 0), Vector2(20, 0)]), ink, 2.0)
	var max_y: float = 0.0
	for i: int in points.size():
		var y: float = absf(points[i].y)
		max_y = maxf(max_y, y)
		if y > 1.0 + 0.001:
			assert_eq(colors[i].a, 0.0, "beyond the core the line is clear (%s)" % points[i])
		else:
			assert_true(colors[i].a == ink.a or colors[i].a == 0.0, "the core keeps the colour's alpha")
	assert_near(max_y, 1.0 + GridGlass.FEATHER, "the feather reaches FEATHER px past the core")
	var nothing: PackedVector2Array = PackedVector2Array()
	GridGlass.add_line(nothing, PackedColorArray(), PackedVector2Array([Vector2(0, 0), Vector2(5, 0)]), Color(1, 1, 1, 0), 1.0)
	assert_eq(nothing.size(), 0, "a clear colour draws nothing")


func _has_exact(colors: PackedColorArray, color: Color) -> bool:
	for c: Color in colors:
		if c.is_equal_approx(color):
			return true
	return false


func _has_rgb(colors: PackedColorArray, color: Color) -> bool:
	for c: Color in colors:
		if c.a > 0.0 and is_equal_approx(c.r, color.r) and is_equal_approx(c.g, color.g) and is_equal_approx(c.b, color.b):
			return true
	return false


func _settings() -> Array:
	var node: Node = tree.root.get_node_or_null(^"SettingsManager")
	if node != null:
		return [node, false]
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = SETTINGS_PATH
	settings.load_from_disk()
	settings.name = "SettingsManager"
	tree.root.add_child(settings)
	return [settings, true]


func _drop_settings(entry: Array) -> void:
	if entry[1]:
		var node: Node = entry[0]
		tree.root.remove_child(node)
		node.free()
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(SETTINGS_PATH)
