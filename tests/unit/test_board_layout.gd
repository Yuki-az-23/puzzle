extends "res://tests/test_base.gd"
## BoardLayout (spec 15.34 / 15.35s, design 2026-11-30 Part B.2, C.4):
## the one plan for every size. The rule (stacked when its cell keeps the
## floor or beats wings, ties stacked), the cell bounds and floors, the
## margins, the board centred, both give-way orders and the upright rows,
## the spare height upright, every rect inside the view and apart, absent
## parts, the right to left mirror, and the constants hud.gd and
## game_board.gd alias. Views come from UiStyle.content_base_size(size, 1.0,
## form) (ruling F6), the sideways phone sizes too (Task 17: wings always,
## a 12-row board at the cell that fits, ruling F7).
##
## The PARTS_* fixtures are natural sizes measured on the HUD of Task 9 (a
## scratch script, not committed, calling Hud._measure_parts() on level 9 at
## 1280x720, 960x540 and 390x664; level 25 and 360x664 / 320x540 were
## measured too): the flag pill 61x44, the level and count lines, the help
## sentence, the control row, the upright row and tray, the key line. Still
## the mock's values (.superpowers/mocks/2026-11-30/board-clean.html): the
## gauge's width (the plan gives it the board's), the wings (Task 14) and
## the bare tray of a touch phone.

const BoardLayout := preload("res://src/ui/board_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GameBoard := preload("res://src/main/game_board.gd")
const Hud := preload("res://src/ui/hud.gd")

const PARTS_LANDSCAPE: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(190, 29), &"count_line": Vector2(549, 48),
	&"help": Vector2(640, 38), &"help_one": Vector2(640, 19), &"gauge": Vector2(200, 18),
	&"row": Vector2(489, 66), &"key_line": Vector2(475, 21),
	&"wing_left": Vector2(180, 315), &"wing_right": Vector2(150, 224), &"tray_types": 2,
}
const PARTS_COMPACT: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(156, 24), &"count_line": Vector2(530, 40),
	&"help": Vector2(640, 38), &"help_one": Vector2(640, 19), &"gauge": Vector2(200, 18),
	&"row": Vector2(489, 66), &"key_line": Vector2(475, 21),
	&"wing_left": Vector2(180, 315), &"wing_right": Vector2(150, 224), &"tray_types": 2,
}
const PARTS_UPRIGHT: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(156, 24), &"count_line": Vector2(262, 67),
	&"help": Vector2(370, 38), &"help_one": Vector2(370, 19), &"gauge": Vector2(200, 18),
	&"tray": Vector2(120, 66), &"tray_bare": Vector2(124, 56), &"row_upright": Vector2(361, 44), &"tray_types": 2,
}

## C.4 sizes by form. 1000x1100 is the hysteresis edge
## kept landscape; 673x841 (Fold inner) is upright.
const UPRIGHT_SIZES: Array[Vector2] = [
	Vector2(320, 460), Vector2(360, 560), Vector2(360, 664), Vector2(360, 712), Vector2(375, 553),
	Vector2(375, 635), Vector2(390, 664), Vector2(390, 750), Vector2(390, 797), Vector2(402, 679),
	Vector2(412, 795), Vector2(430, 740), Vector2(344, 780), Vector2(768, 1024), Vector2(673, 841),
]
const LANDSCAPE_SIZES: Array[Vector2] = [
	Vector2(960, 540), Vector2(1024, 600), Vector2(1280, 720), Vector2(1024, 768), Vector2(1366, 1024), Vector2(1000, 1100),
]
## The sideways phone sizes (C.4, touch only: UiStyle.form_for()).
const SIDEWAYS_SIZES: Array[Vector2] = [
	Vector2(568, 270), Vector2(667, 325), Vector2(750, 340), Vector2(752, 290), Vector2(800, 360),
	Vector2(844, 390), Vector2(870, 350),
]
const GRIDS: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 5), Vector2i(8, 8), Vector2i(10, 10), Vector2i(12, 10), Vector2i(12, 12)]


func _view(size: Vector2, form: StringName) -> Vector2:
	return Vector2(UiStyle.content_base_size(size, 1.0, form))


func _parts_for(view: Vector2, form: StringName) -> Dictionary:
	if form == UiStyle.FORM_UPRIGHT:
		return PARTS_UPRIGHT
	if form == UiStyle.FORM_SIDEWAYS:
		return _wing_inputs(PARTS_COMPACT, 4)
	return PARTS_LANDSCAPE if not UiStyle.is_compact(view) else PARTS_COMPACT


## Every (label, view, form) of the C.4 sizes.
func _cases() -> Array:
	var out: Array = []
	for size: Vector2 in UPRIGHT_SIZES:
		out.append(["%dx%d upright" % [roundi(size.x), roundi(size.y)], _view(size, UiStyle.FORM_UPRIGHT), UiStyle.FORM_UPRIGHT])
	for size: Vector2 in LANDSCAPE_SIZES:
		out.append(["%dx%d landscape" % [roundi(size.x), roundi(size.y)], _view(size, UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE])
	for size: Vector2 in SIDEWAYS_SIZES:
		out.append(["%dx%d sideways" % [roundi(size.x), roundi(size.y)], _view(size, UiStyle.FORM_SIDEWAYS), UiStyle.FORM_SIDEWAYS])
	return out


func _is_prefix(steps: Array, order: Array) -> bool:
	if steps.size() > order.size():
		return false
	for i: int in steps.size():
		if steps[i] != order[i]:
			return false
	return true


func _without_rescue(steps: Array) -> Array:
	return steps.filter(func(s: StringName) -> bool: return not BoardLayout.RESCUE_STEPS.has(s))


func test_stacked_when_it_meets_the_floor() -> void:
	var view: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 5, 1.0, PARTS_LANDSCAPE)
	assert_eq(result[&"arrangement"], BoardLayout.STACKED)
	var cell: float = float(result[&"cell"])
	assert_true(cell >= 44.0 and cell <= 104.0, "1280x720 5x5: a %.0f px cell" % cell)
	assert_eq((result[&"rects"][&"board"] as Rect2).size, Vector2(5, 5) * cell, "the board rect is the grid")


func test_twelve_rows_at_960_keep_44() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 25, 1.0, PARTS_COMPACT)
	assert_eq(result[&"arrangement"], BoardLayout.WINGS, "level 25 at 960x540 goes to the wings")
	assert_eq(float(result[&"cell"]), 44.0, "and keeps 44 px cells")
	assert_eq((result[&"rects"][&"board"] as Rect2).size.y, 528.0, "540 less two 6 px margins")
	assert_true(result[&"rects"].has(&"wing_left") and result[&"rects"].has(&"wing_right"), "both wings")


## The wings' measured inputs (Task 14) on `base`: the left wing's items
## top to bottom ([id, natural, tight]), the right wing's button row and
## Pulse, both wings BoardLayout.WING_W wide; `types` tray tiles 2 a line
## (56x66 tall tiles, 80x44 compact, OperatorTray.SEPARATION 8 apart).
func _wing_inputs(base: Dictionary, types: int, help_lines: int = 2) -> Dictionary:
	var parts: Dictionary = base.duplicate()
	var w: float = float(BoardLayout.WING_W)
	var lines: int = ceili(float(types) / 2.0)
	var per: int = mini(types, 2)
	var tray: Vector2 = Vector2(56.0 * per + 8.0 * (per - 1), 66.0 * lines + 8.0 * (lines - 1))
	var tray_44: Vector2 = Vector2(80.0 * per + 8.0 * (per - 1), 44.0 * lines + 8.0 * (lines - 1))
	var items: Array = [
		[&"levels", Vector2(44, 44)],
		[&"level_line", Vector2(w, 24)],
		[&"count_line", Vector2(w, 66)],
		[&"gauge", Vector2(w, 18)],
		[&"help", Vector2(w, 19.0 * help_lines), Vector2(w, 19)],
		[&"tray", tray, tray_44],
	]
	if base.has(&"combo_line"):
		items.insert(3, [&"combo_line", Vector2(w, 30), Vector2(w, 18)])
	parts[&"wing_left_items"] = items
	parts[&"wing_left"] = Vector2(w, 1)
	parts[&"wing_right"] = Vector2(w, 1)
	parts[&"wing_row"] = Vector2(w, 96)
	parts[&"wing_pulse"] = Vector2(w, 56)
	parts[&"tray_types"] = types
	return parts


## Spec B.2's table with the measured wing inputs: the big grids on short
## windows go to the wings and keep their 44 px cells; tall windows stay
## stacked.
func test_big_grids_on_short_windows_take_the_wings() -> void:
	var compact: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var l25: Dictionary = BoardLayout.plan(compact, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 25, 1.0, _wing_inputs(PARTS_COMPACT, 4))
	assert_eq(l25[&"arrangement"], BoardLayout.WINGS, "960x540 level 25 (12x12): wings")
	assert_eq(float(l25[&"cell"]), 44.0, "960x540 level 25: 44 px cells")
	for level: int in [23, 24]:
		for size: Vector2 in [Vector2(960, 540), Vector2(1024, 600)]:
			var view: Vector2 = _view(size, UiStyle.FORM_LANDSCAPE)
			# grid_size is [width, height]: 12 wide, 10 tall.
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 10), level, 1.0, _wing_inputs(PARTS_COMPACT, 4))
			assert_eq(result[&"arrangement"], BoardLayout.WINGS, "%s level %d (12x10): wings" % [str(size), level])
			assert_true(float(result[&"cell"]) >= 44.0, "%s level %d: a %.0f px cell" % [str(size), level, float(result[&"cell"])])
	var wide: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var ten: Dictionary = BoardLayout.plan(wide, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 20, 1.0, _wing_inputs(PARTS_LANDSCAPE, 4))
	assert_eq(ten[&"arrangement"], BoardLayout.WINGS, "1280x720 10x10: wings (stacked %.0f, wings %.0f)" % [float(ten[&"stacked_cell"]), float(ten[&"wings_cell"])])
	var tall: Vector2 = _view(Vector2(1280, 960), UiStyle.FORM_LANDSCAPE)
	var twelve: Dictionary = BoardLayout.plan(tall, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 25, 1.0, _wing_inputs(PARTS_LANDSCAPE, 4))
	assert_eq(twelve[&"arrangement"], BoardLayout.STACKED, "1280x960 12x12: stacked (a %.0f px cell)" % float(twelve[&"cell"]))
	assert_true(float(twelve[&"cell"]) >= 44.0, "1280x960 12x12 keeps the floor")


## The wings' parts (wing_parts): the left wing top to bottom in its order,
## the right wing with Settings at its top, Pulse at its bottom and the row
## on top of Pulse; every part inside its wing, none over another or over
## the board; mirrored() flips them with the wings.
func test_wing_parts_inside_their_wings() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = _wing_inputs(PARTS_COMPACT, 4)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 25, 1.0, parts)
	for flip: bool in [false, true]:
		var plan: Dictionary = BoardLayout.mirrored(result, view.x) if flip else result
		var where: String = "mirrored" if flip else "left to right"
		var rects: Dictionary = plan[&"rects"]
		var wing_parts: Dictionary = plan[&"wing_parts"]
		var left: Rect2 = rects[&"wing_left"]
		var right: Rect2 = rects[&"wing_right"]
		var board: Rect2 = rects[&"board"]
		assert_false(left.intersects(board) or right.intersects(board), "%s: the wings are beside the board" % where)
		var order: Array = [&"levels", &"level_line", &"count_line", &"gauge", &"help", &"tray"]
		var last_y: float = -1.0
		for id: StringName in order:
			assert_true(wing_parts.has(id), "%s: the left wing has %s" % [where, id])
			var r: Rect2 = wing_parts[id]
			assert_true(left.grow(0.5).encloses(r), "%s: %s inside the left wing (%s in %s)" % [where, id, str(r), str(left)])
			assert_true(r.position.y > last_y, "%s: %s under the part before it" % [where, id])
			last_y = r.position.y
		for id: StringName in [&"settings", &"flag", &"row", &"pulse"]:
			var r: Rect2 = wing_parts[id]
			assert_true(right.grow(0.5).encloses(r), "%s: %s inside the right wing (%s in %s)" % [where, id, str(r), str(right)])
		assert_near((wing_parts[&"pulse"] as Rect2).end.y, view.y - float(BoardLayout.EDGE), "%s: Pulse at the right wing's bottom" % where, 0.5)
		assert_true((wing_parts[&"row"] as Rect2).end.y <= (wing_parts[&"pulse"] as Rect2).position.y, "%s: the row on top of Pulse" % where)
		var ids: Array = wing_parts.keys()
		for i: int in ids.size():
			var a: Rect2 = wing_parts[ids[i]]
			assert_false(a.grow(-0.5).intersects(board), "%s: %s apart from the board" % [where, ids[i]])
			for j: int in range(i + 1, ids.size()):
				assert_false(a.grow(-0.5).intersects((wing_parts[ids[j]] as Rect2).grow(-0.5)), "%s: %s and %s apart" % [where, ids[i], ids[j]])
		var levels: Rect2 = wing_parts[&"levels"]
		if flip:
			assert_near(levels.end.x, view.x - float(BoardLayout.EDGE), "mirrored: Levels at the top right", 0.5)
			assert_near((wing_parts[&"settings"] as Rect2).position.x, float(BoardLayout.EDGE), "mirrored: Settings at the top left", 0.5)
		else:
			assert_eq(levels.position, Vector2(BoardLayout.EDGE, BoardLayout.EDGE), "Levels at the top left")
		assert_eq(plan[&"rects"][&"board"], result[&"rects"][&"board"], "%s: the board stays where it is (centred)" % where)


## A wing taller than the view scrolls inside itself (wing_scroll), in
## landscape too since Task 17 draws it (the HUD's WingScroll): the wing's
## rect stays the view's height less two edges, &"wing_pages" holds its
## content's height, and Pulse sits at the end of that content.
func test_scrolling_wing() -> void:
	var parts: Dictionary = _wing_inputs(PARTS_COMPACT, 4)
	parts[&"wing_row"] = Vector2(186, 600)
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var land: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 25, 1.0, parts)
	assert_eq(land[&"arrangement"], BoardLayout.WINGS, "960x540 12x12 with a tall right wing: wings, its wing scrolls")
	for case: Array in [[view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), land],
			[Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), BoardLayout.plan(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 9, 1.0, parts)]]:
		var v: Vector2 = case[0]
		var result: Dictionary = case[3]
		var where: String = "%s %s" % [case[1], str(v)]
		assert_eq(result[&"arrangement"], BoardLayout.WINGS, "%s: wings" % where)
		assert_true((result[&"steps"] as Array).has(&"wing_scroll"), "%s: its wing scrolls" % where)
		var edge: float = float(BoardLayout.EDGE_SIDEWAYS if case[1] == UiStyle.FORM_SIDEWAYS else BoardLayout.EDGE)
		var right: Rect2 = result[&"rects"][&"wing_right"]
		assert_near(right.size.y, v.y - 2.0 * edge, "%s: the right wing is the view less two edges" % where, 0.5)
		var pages: Dictionary = result[&"wing_pages"]
		assert_true(pages.has(&"wing_right"), "%s: the right wing has a page" % where)
		var page: float = float(pages.get(&"wing_right", 0.0))
		assert_true(page > right.size.y, "%s: its page (%.0f) is taller than the wing" % [where, page])
		var pulse: Rect2 = result[&"wing_parts"][&"pulse"]
		assert_near(pulse.end.y, right.position.y + page, "%s: Pulse at the end of the page" % where, 0.5)
		assert_true((result[&"wing_parts"][&"row"] as Rect2).end.y <= pulse.position.y, "%s: the row on top of Pulse" % where)
	var fits: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 25, 1.0, _wing_inputs(PARTS_COMPACT, 4))
	assert_true((fits[&"wing_pages"] as Dictionary).is_empty(), "a wing that fits has no page")


## The sideways phone form (spec 15.35, ruling F7): always wings; a
## 12-row board at 752x290 takes the cell that fits (22, under CELL_MIN) and
## the step cell_to_fit; a 5x5 board at 750x340 keeps 44 px cells.
func test_sideways_cells() -> void:
	var low: Vector2 = _view(Vector2(752, 290), UiStyle.FORM_SIDEWAYS)
	assert_eq(low, Vector2(752, 290), "752x290 is laid out at its own size")
	var l25: Dictionary = BoardLayout.plan(low, UiStyle.FORM_SIDEWAYS, Vector2i(12, 12), 25, 1.0, _wing_inputs(PARTS_COMPACT, 4))
	assert_eq(l25[&"arrangement"], BoardLayout.WINGS, "752x290 12x12: wings")
	var cell: float = float(l25[&"cell"])
	var fit: float = floorf((low.y - 2.0 * float(BoardLayout.EDGE_SIDEWAYS)) / 12.0)
	assert_true(cell >= minf(BoardLayout.CELL_MIN, fit), "752x290 12x12: %.0f px, at least min(24, fit %.0f)" % [cell, fit])
	assert_true(cell >= BoardLayout.CELL_MIN_SIDEWAYS, "and never under CELL_MIN_SIDEWAYS")
	assert_true(cell < BoardLayout.CELL_MIN, "the rows do not fit at 24 (%.0f)" % cell)
	assert_true((l25[&"steps"] as Array).has(BoardLayout.SIDEWAYS_FIT_STEP), "the plan says it took the cell that fits")
	assert_true(Vector2(12, 12) * cell <= low - Vector2(0, 2.0 * float(BoardLayout.EDGE_SIDEWAYS)) + Vector2(1, 1) * 0.5, "the board fits the height")
	var mid: Vector2 = _view(Vector2(750, 340), UiStyle.FORM_SIDEWAYS)
	var l5: Dictionary = BoardLayout.plan(mid, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 5, 1.0, _wing_inputs(PARTS_COMPACT, 1))
	assert_eq(l5[&"arrangement"], BoardLayout.WINGS, "750x340 5x5: wings")
	assert_true(float(l5[&"cell"]) >= 44.0, "750x340 5x5: a %.0f px cell" % float(l5[&"cell"]))
	assert_false((l5[&"steps"] as Array).has(BoardLayout.SIDEWAYS_FIT_STEP), "5x5 needs no smaller cell")


## Wings leave the board a middle column at least WINGS_MIDDLE_MIN wide
## (scaled with the font): at font scale 2.0 on 960x540 the wings are ~372
## px each and the column between them could not hold the hint chip, so
## landscape stays stacked; with narrower wings the same grid takes them.
func test_landscape_keeps_a_middle_column() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = _wing_inputs(PARTS_COMPACT, 2)
	var narrow: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 20, 1.0, parts)
	assert_eq(narrow[&"arrangement"], BoardLayout.WINGS, "186 px wings leave room: wings (stacked %.0f, wings %.0f)" % [float(narrow[&"stacked_cell"]), float(narrow[&"wings_cell"])])
	var wide: float = 2.0 * float(BoardLayout.WING_W)
	parts[&"wing_left"] = Vector2(wide, 1)
	parts[&"wing_right"] = Vector2(wide, 1)
	parts[&"wing_row"] = Vector2(wide, 96)
	parts[&"wing_pulse"] = Vector2(wide, 56)
	var items: Array = parts[&"wing_left_items"] as Array
	for item: Array in items:
		if (item[1] as Vector2).x >= float(BoardLayout.WING_W):
			item[1] = Vector2(wide, (item[1] as Vector2).y)
	# A tall stacked header, as at font scale 2.0: on its own the stacked
	# cell is under the floor and smaller than the wings cell.
	parts[&"help"] = Vector2(440, 160)
	parts[&"help_one"] = Vector2(440, 80)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 3), 1, 2.0, parts)
	assert_true(float(result[&"stacked_cell"]) < float(result[&"floor"]), "the stacked cell is under the floor (%.0f)" % float(result[&"stacked_cell"]))
	var middle: float = view.x - 2.0 * wide
	assert_true(middle < float(BoardLayout.WINGS_MIDDLE_MIN) * 2.0, "the column between the wings is narrow (%.0f)" % middle)
	assert_eq(result[&"arrangement"], BoardLayout.STACKED, "372 px wings at font 2.0: stacked")
	var sideways: Dictionary = BoardLayout.plan(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 9, 2.0, parts)
	assert_eq(sideways[&"arrangement"], BoardLayout.STACKED, "sideways refuses 372 px wings at 752 too: stacked")
	var steps: Array[StringName] = sideways[&"steps"] as Array[StringName]
	assert_true(not steps.is_empty() and steps[0] == BoardLayout.WINGS_REFUSED_STEP, "the sideways fallback says so first (%s)" % str(steps))
	var normal: Dictionary = BoardLayout.plan(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 9, 1.0, _wing_inputs(PARTS_COMPACT, 2))
	assert_eq(normal[&"arrangement"], BoardLayout.WINGS, "sideways at font 1.0 keeps its wings")
	assert_true(not (normal[&"steps"] as Array[StringName]).has(BoardLayout.WINGS_REFUSED_STEP), "and takes no refusal step")


func test_rule_prefers_stacked_on_ties() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var ties: int = 0
	for wing_w: int in range(200, 340, 4):
		for help_h: int in range(4, 200, 4):
			var parts: Dictionary = PARTS_COMPACT.duplicate()
			parts[&"wing_left"] = Vector2(wing_w, 315)
			parts[&"wing_right"] = Vector2(wing_w, 224)
			parts[&"help"] = Vector2(440, help_h)
			parts[&"help_one"] = Vector2(440, ceilf(float(help_h) / 2.0))
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 20, 1.0, parts)
			var s: float = float(result[&"stacked_cell"])
			var w: float = float(result[&"wings_cell"])
			if s == w and s < float(result[&"floor"]):
				ties += 1
				assert_eq(result[&"arrangement"], BoardLayout.STACKED, "a tie at %.0f px (wings %d, help %d) is stacked" % [s, wing_w, help_h])
			elif s < float(result[&"floor"]):
				assert_eq(result[&"arrangement"], BoardLayout.STACKED if s > w else BoardLayout.WINGS,
					"under the floor the larger cell wins (stacked %.0f, wings %.0f)" % [s, w])
	assert_true(ties > 0, "the sweep found ties under the floor (%d)" % ties)


## Ruling F7, width (awaits the controller's ratification): the sideways
## boards whose column between the wings sets a cell under CELL_MIN
## (the step cell_to_width), with the least cell each may take. Every other
## sideways board is at least CELL_MIN_SIDEWAYS (cell_to_fit) or CELL_MIN.
const SIDEWAYS_WIDTH_FLOORS: Dictionary = {
	"568x270 sideways (8, 8)": 23.0,
	"568x270 sideways (10, 10)": 18.0,
	"568x270 sideways (12, 10)": 15.0,
	"568x270 sideways (12, 12)": 15.0,
	"667x325 sideways (12, 10)": 21.0,
	"667x325 sideways (12, 12)": 21.0,
}


func test_sideways_step_names_what_set_the_cell() -> void:
	# Review fix round 2, minor 1: rows 20 and width 21 give 21, set by the width.
	assert_eq(BoardLayout.sideways_cell(21.0, 20.0), 21.0, "rows 20, width 21: a 21 px cell")
	assert_eq(BoardLayout.sideways_step(21.0, 20.0), BoardLayout.SIDEWAYS_WIDTH_STEP, "rows 20, width 21: the width set it")
	assert_eq(BoardLayout.sideways_cell(30.0, 20.0), 22.0, "rows 20, width 30: CELL_MIN_SIDEWAYS")
	assert_eq(BoardLayout.sideways_step(30.0, 20.0), BoardLayout.SIDEWAYS_FIT_STEP, "rows 20, width 30: the rows set it")
	assert_eq(BoardLayout.sideways_cell(15.0, 23.0), 15.0, "rows 23, width 15: the width's cell")
	assert_eq(BoardLayout.sideways_step(15.0, 23.0), BoardLayout.SIDEWAYS_WIDTH_STEP, "rows 23, width 15: the width set it")
	assert_eq(BoardLayout.sideways_cell(40.0, 23.0), 23.0, "rows 23, width 40: the rows' cell")
	assert_eq(BoardLayout.sideways_step(40.0, 23.0), BoardLayout.SIDEWAYS_FIT_STEP, "rows 23, width 40: the rows set it")


func test_cell_bounds() -> void:
	var seen: Dictionary = {}
	for case: Array in _cases():
		for grid: Vector2i in GRIDS:
			for level: int in [1, 13, 25]:
				var view: Vector2 = case[1]
				var result: Dictionary = BoardLayout.plan(view, case[2], grid, level, 1.0, _parts_for(view, case[2]))
				var cell: float = float(result[&"cell"])
				var steps: Array = result[&"steps"] as Array
				var key: String = "%s %s" % [case[0], str(grid)]
				# Sideways, a board whose rows do not fit at CELL_MIN takes
				# the cell that fits, never under CELL_MIN_SIDEWAYS (F7); one
				# whose width sets the cell keeps the width's cell, at least
				# its SIDEWAYS_WIDTH_FLOORS entry (it never runs under a wing).
				var least: float = BoardLayout.CELL_MIN
				if steps.has(BoardLayout.SIDEWAYS_FIT_STEP):
					assert_eq(case[2], UiStyle.FORM_SIDEWAYS, "%s: only sideways takes the cell that fits" % key)
					least = BoardLayout.CELL_MIN_SIDEWAYS
				if steps.has(BoardLayout.SIDEWAYS_WIDTH_STEP):
					assert_eq(case[2], UiStyle.FORM_SIDEWAYS, "%s: only sideways takes the width's cell" % key)
					assert_true(SIDEWAYS_WIDTH_FLOORS.has(key), "%s: a %.0f px cell set by the width is listed" % [key, cell])
					least = float(SIDEWAYS_WIDTH_FLOORS.get(key, BoardLayout.CELL_MIN))
					seen[key] = true
				assert_true(cell >= least and cell <= BoardLayout.MAX_CELL,
					"%s level %d: a %.0f px cell (least %.0f)" % [key, level, cell, least])
	for key: String in SIDEWAYS_WIDTH_FLOORS:
		assert_true(seen.has(key), "%s: listed, so its width sets the cell" % key)


func test_cell_floor() -> void:
	var up: StringName = UiStyle.FORM_UPRIGHT
	for form: StringName in [UiStyle.FORM_LANDSCAPE, UiStyle.FORM_SIDEWAYS]:
		for level: int in [1, 13, 25]:
			assert_eq(BoardLayout.cell_floor(Vector2(960, 540), form, level), 44.0, "%s level %d" % [form, level])
			assert_eq(BoardLayout.cell_floor(Vector2(752, 290), form, level), 44.0, "%s small, level %d" % [form, level])
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 1), 44.0, "360x664 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 12), 44.0, "360x664 level 12")
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 13), 28.0, "360x664 level 13")
	assert_eq(BoardLayout.cell_floor(Vector2(375, 553), up, 1), 24.0, "375x553 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(320, 460), up, 1), 24.0, "320x460 level 1")
	# Ruling F13: test_hud_strip::test_small_phone_rule's cases, kept here.
	assert_eq(BoardLayout.cell_floor(Vector2(360, 612), up, 1), 44.0, "360x612 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(375, 635), up, 1), 44.0, "375x635 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(390, 664), up, 13), 28.0, "390x664 level 13")
	assert_eq(BoardLayout.cell_floor(Vector2(359, 664), up, 1), 24.0, "under 360 wide is a small phone")
	assert_eq(BoardLayout.cell_floor(Vector2(390, 599), up, 1), 24.0, "under 600 tall is a small phone")
	# Hud.portrait_floor() asks it.
	for level: int in [1, 12, 13, 25]:
		for view: Vector2 in [Vector2(390, 664), Vector2(360, 560), Vector2(375, 635)]:
			assert_eq(Hud.portrait_floor(view, level), BoardLayout.cell_floor(view, up, level), "%s level %d" % [str(view), level])


## The round corner buttons keep their 44 px target at every font scale,
## and the plan puts Settings inside the view with that size (at font 0.8
## the plan once gave 35 px, and the real 44 px button ran past the edge).
func test_round_corners_keep_the_target() -> void:
	for fs: float in [0.8, 1.0, 1.5, 2.0]:
		assert_true(BoardLayout.round_size(fs) >= UiStyle.SIZE_TARGET, "round size at font %.1f is at least 44 (%.0f)" % [fs, BoardLayout.round_size(fs)])
	for case: Array in _cases():
		var view: Vector2 = case[1]
		var result: Dictionary = BoardLayout.plan(view, case[2], Vector2i(5, 5), 9, 0.8, _parts_for(view, case[2]))
		var rects: Dictionary = result[&"wing_parts"] if result[&"arrangement"] == BoardLayout.WINGS else result[&"rects"]
		var settings: Rect2 = rects[&"settings"]
		assert_true(settings.size.x >= UiStyle.SIZE_TARGET and settings.size.y >= UiStyle.SIZE_TARGET, "%s font 0.8: Settings is 44 px (%s)" % [case[0], str(settings)])
		assert_true(settings.end.x <= view.x + 0.5, "%s font 0.8: Settings inside the view (%s)" % [case[0], str(settings)])


func test_margin() -> void:
	var land: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	assert_eq(BoardLayout.margin(land, UiStyle.FORM_LANDSCAPE, 60.0), 16.0, "1280x720")
	var compact: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	assert_eq(BoardLayout.margin(compact, UiStyle.FORM_LANDSCAPE, 44.0), UiStyle.COMPACT_BOARD_MARGIN, "960x540")
	assert_eq(UiStyle.COMPACT_BOARD_MARGIN, 6.0)
	var tall: Vector2 = _view(Vector2(1366, 1024), UiStyle.FORM_LANDSCAPE)
	assert_true(UiStyle.is_tall_landscape(tall), "1366x1024 is tall landscape (%s)" % str(tall))
	assert_near(BoardLayout.margin(tall, UiStyle.FORM_LANDSCAPE, 80.0), 0.45 * 80.0, "1366x1024 tall")
	var phone: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	assert_near(BoardLayout.margin(phone, UiStyle.FORM_UPRIGHT, 40.0), 0.45 * 40.0, "390x664 upright")
	assert_eq(BoardLayout.margin(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, 30.0), 8.0, "sideways")


func test_board_centred_in_width() -> void:
	for case: Array in _cases():
		for grid: Vector2i in GRIDS:
			var view: Vector2 = case[1]
			var result: Dictionary = BoardLayout.plan(view, case[2], grid, 9, 1.0, _parts_for(view, case[2]))
			if result[&"arrangement"] != BoardLayout.STACKED:
				continue
			var board: Rect2 = result[&"rects"][&"board"]
			assert_true(absf(board.get_center().x - view.x / 2.0) <= 1.0, "%s %s: the board is centred (%s)" % [case[0], str(grid), str(board)])


## THE TEXT COLUMN (owner 2026-12-02): stacked, the level line, the count
## and combo lines and the help sentence share one leading edge: the
## board's when none is wider than the board, else the block is centred on
## the view (equal margins, never past the form's edge); mirrored() turns it
## to the right.
func test_header_lines_lead_on_the_board_edge() -> void:
	var checked: int = 0
	for case: Array in _cases():
		for grid: Vector2i in GRIDS:
			var view: Vector2 = case[1]
			if _check_text_column(BoardLayout.plan(view, case[2], grid, 9, 1.0, _parts_for(view, case[2])), view, "%s %s" % [case[0], str(grid)]):
				checked += 1
	assert_true(checked > 0, "some stacked plans were checked")


## The count line wider than the help sentence (levels 3-10 at 960x540):
## it, not the help sentence, decides where the centred block starts, and every
## size stays as measured (only x moves).
func test_wide_count_line_moves_the_whole_column() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = PARTS_COMPACT.duplicate()
	var narrow: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 9, 1.0, parts)
	parts[&"count_line"] = Vector2(700, 40)
	var wide: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 9, 1.0, parts)
	assert_eq(wide[&"arrangement"], BoardLayout.STACKED, "960x540 5x5 stays stacked")
	assert_true(_check_text_column(wide, view, "wide count line"), "the plan was checked")
	var rects: Dictionary = wide[&"rects"]
	var count: Rect2 = rects[&"count_line"]
	assert_true(count.position.x < (rects[&"board"] as Rect2).position.x, "the column left the board's edge (%s)" % str(count))
	assert_near(count.position.x, floorf((view.x - 700.0) * 0.5), "the block is centred on the view", 0.5)
	assert_near((rects[&"help"] as Rect2).position.x, count.position.x, "the help sentence follows the count line's column", 0.5)
	for id: StringName in BoardLayout.LEAD_LINES:
		if (narrow[&"rects"] as Dictionary).has(id) and id != &"count_line":
			assert_eq(((narrow[&"rects"] as Dictionary)[id] as Rect2).size, (rects[id] as Rect2).size, "%s keeps its size" % id)


## Checks one plan's text column; false when it is not a stacked plan with help.
## The lines other than help share one column (decided by the widest of them);
## help starts on it, or as near as the view allows.
func _check_text_column(result: Dictionary, view: Vector2, where: String) -> bool:
	if result[&"arrangement"] != BoardLayout.STACKED:
		return false
	var rects: Dictionary = result[&"rects"]
	if not rects.has(&"help"):
		return false
	var board: Rect2 = rects[&"board"]
	var help: Rect2 = rects[&"help"]
	var column: float = NAN
	var widest: Rect2 = Rect2()
	for id: StringName in BoardLayout.LEAD_LINES:
		if id == &"help" or not rects.has(id) or _in_corner_row(rects, id):
			continue
		var r: Rect2 = rects[id]
		if is_nan(column):
			column = r.position.x
		assert_near(r.position.x, column, "%s: %s shares the column" % [where, id], 0.5)
		if r.size.x > widest.size.x:
			widest = r
	if is_nan(column):
		column = board.position.x
	# On the board's edge, or on the form's margin where the board spills
	# past it (upright with no margin left).
	var on_board: bool = absf(column - board.position.x) <= 0.5 \
		or (board.position.x < float(BoardLayout.EDGE) and column > board.position.x and column <= float(BoardLayout.EDGE) + 0.5)
	# The form's edge is EDGE at most (upright and sideways it is smaller), so
	# a line that fits at EDGE must stay on the board, and one that does not
	# fit even at the smallest edge must start at the form's edge.
	var centred: bool = absf(column - floorf((view.x - widest.size.x) * 0.5)) <= 0.5
	var at_edge: bool = column <= float(BoardLayout.EDGE) + 0.5 and widest.size.x > view.x - 2.0 * float(BoardLayout.EDGE_SIDEWAYS)
	assert_true(on_board if widest.size.x <= board.size.x + 0.5 else (centred or at_edge),
		"%s: the column starts on the board's leading edge, or the block is centred when a line is wider than the board (column %.1f, widest %s, board %s)" % [where, column, str(widest), str(board)])
	var help_ok: bool = absf(help.position.x - column) <= 0.5 or (help.position.x < column and help.end.x >= view.x - float(BoardLayout.EDGE) - 0.5)
	assert_true(help_ok, "%s: the help sentence starts on the column or as near as the view allows (help %s, column %.1f)" % [where, str(help), column])
	var mirrored: Dictionary = BoardLayout.mirrored(result, view.x)
	if absf(column - board.position.x) <= 0.5 and absf(help.position.x - column) <= 0.5:
		assert_near((mirrored[&"rects"][&"help"] as Rect2).end.x, (mirrored[&"rects"][&"board"] as Rect2).end.x, "%s: right to left the help sentence ends on the board's right edge" % where, 0.5)
	return true


## Whether the line `id` sits in the corner row (level_line_in_corners or
## combo_in_corners taken, and the line fit there: a step is listed when
## tried, even when the line was too wide to join the row).
static func _in_corner_row(rects: Dictionary, id: StringName) -> bool:
	return (id == &"level_line" or id == &"combo_line") and rects.has(&"levels") \
		and (rects[id] as Rect2).position.y < (rects[&"levels"] as Rect2).end.y


## A small board at 1280x720 (level 1's 3x3): the header lines are narrower
## than the board, so they sit on its edge, and the help sentence's wide box
## does not pull the column off it.
func test_small_board_keeps_the_lines_on_its_edge() -> void:
	var view: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = PARTS_COMPACT.duplicate()
	parts[&"level_line"] = Vector2(200, 30)
	parts[&"count_line"] = Vector2(220, 30)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(3, 3), 1, 1.0, parts)
	assert_eq(result[&"arrangement"], BoardLayout.STACKED, "1280x720 3x3 is stacked")
	var rects: Dictionary = result[&"rects"]
	var board: Rect2 = rects[&"board"]
	assert_true((rects[&"help"] as Rect2).size.x > board.size.x, "the help box is wider than the board (%s, %s)" % [str(rects[&"help"]), str(board)])
	for id: StringName in [&"level_line", &"count_line"]:
		if rects.has(id):
			assert_near((rects[id] as Rect2).position.x, board.position.x, "%s sits on the board's edge" % id, 0.5)
	assert_true(_check_text_column(result, view, "1280x720 3x3"), "the plan was checked")


func test_give_way_order_stacked() -> void:
	var view: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	var seen: Dictionary = {}
	for help_h: int in range(19, 400, 9):
		for row_h: int in range(44, 300, 16):
			var parts: Dictionary = PARTS_UPRIGHT.duplicate()
			parts[&"help"] = Vector2(360, help_h)
			parts[&"row_upright"] = Vector2(277, row_h)
			parts[&"row"] = Vector2(514, row_h)
			for grid: Vector2i in [Vector2i(5, 5), Vector2i(8, 8), Vector2i(12, 12)]:
				var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, grid, 13, 1.0, parts)
				var steps: Array = (result[&"steps"] as Array).filter(func(s: StringName) -> bool: return not BoardLayout.UPRIGHT_STEPS.has(s))
				# The RESCUE steps are taken only where they apply (in their
				# order, test_rescue_only_where_the_page_would_scroll); the
				# others are a prefix of the order.
				assert_true(_is_prefix(_without_rescue(steps), _without_rescue(BoardLayout.STACKED_STEPS)) and _in_order(steps, BoardLayout.STACKED_STEPS), "help %d row %d %s: %s" % [help_h, row_h, str(grid), str(steps)])
				for s: StringName in steps:
					seen[s] = true
	assert_true(seen.has(&"page_scroll") and seen.has(&"cell_to_floor") and seen.has(&"board_margins"), "the sweep reaches the last steps (%s)" % str(seen.keys()))
	# Landscape stacked follows the same order.
	var land: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	for help_h: int in range(20, 400, 10):
		var parts: Dictionary = PARTS_LANDSCAPE.duplicate()
		parts[&"help"] = Vector2(480, help_h)
		parts.erase(&"wing_left")
		parts.erase(&"wing_right")
		var result: Dictionary = BoardLayout.plan(land, UiStyle.FORM_LANDSCAPE, Vector2i(8, 8), 9, 1.0, parts)
		if result[&"arrangement"] == BoardLayout.STACKED:
			assert_true(_is_prefix(result[&"steps"], _without_rescue(BoardLayout.STACKED_STEPS)), "1280x720 help %d: %s" % [help_h, str(result[&"steps"])])
	# The key line is the first to go.
	var parts_k: Dictionary = PARTS_COMPACT.duplicate()
	var near: Dictionary = BoardLayout.plan(_view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE, Vector2i(5, 6), 6, 1.0, parts_k)
	if not (near[&"steps"] as Array).is_empty():
		assert_eq((near[&"steps"] as Array)[0], &"key_line")


func test_give_way_order_wings() -> void:
	# Ruling F6: the sideways view itself (content_base_size() gives it its
	# own size in Task 17).
	var view: Vector2 = Vector2(752, 290)
	var seen: Dictionary = {}
	for left_h: int in range(200, 500, 10):
		var parts: Dictionary = PARTS_COMPACT.duplicate()
		parts[&"tray_types"] = 3
		parts[&"wing_left"] = Vector2(180, left_h + 56)
		parts[&"combo_line"] = Vector2(160, 30)
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 9, 1.0, parts)
		assert_eq(result[&"arrangement"], BoardLayout.WINGS, "sideways is always wings")
		assert_true(_is_prefix(result[&"steps"], BoardLayout.WINGS_STEPS), "wing %d: %s" % [left_h, str(result[&"steps"])])
		for s: StringName in result[&"steps"]:
			seen[s] = true
		var wing: Rect2 = result[&"rects"][&"wing_left"]
		assert_true(wing.size.y <= view.y - 16.0 + 0.5, "wing %d: inside the height (%s)" % [left_h, str(wing)])
	assert_eq(seen.size(), BoardLayout.WINGS_STEPS.size(), "every wings step is reached (%s)" % str(seen.keys()))
	# The same with the measured items (Task 14) on a 3-type tray: each step
	# is taken only while a wing is still too tall.
	var measured: Dictionary = {}
	for help_lines: int in range(1, 12):
		for count_h: int in range(20, 260, 12):
			var base: Dictionary = PARTS_COMPACT.duplicate()
			base[&"combo_line"] = Vector2(160, 30)
			var parts: Dictionary = _wing_inputs(base, 3, help_lines)
			(parts[&"wing_left_items"] as Array)[2] = [&"count_line", Vector2(186, count_h)]
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 9, 1.0, parts)
			var steps: Array = result[&"steps"]
			var where: String = "help %d lines, count %d" % [help_lines, count_h]
			assert_true(_is_prefix(steps, BoardLayout.WINGS_STEPS), "%s: %s" % [where, str(steps)])
			var wing: Rect2 = result[&"rects"][&"wing_left"]
			assert_true(wing.size.y <= view.y - 16.0 + 0.5, "%s: inside the height (%s)" % [where, str(wing)])
			if steps.has(&"tray_44"):
				var tray: Rect2 = result[&"wing_parts"][&"tray"]
				assert_eq(tray.size.y, 44.0 * 2.0 + 8.0, "%s: three tiles, two lines of 44" % where)
			for step: StringName in steps:
				measured[step] = true
	assert_eq(measured.size(), BoardLayout.WINGS_STEPS.size(), "measured: every wings step is reached (%s)" % str(measured.keys()))


func test_upright_rows() -> void:
	var view: Vector2 = _view(Vector2(320, 540), UiStyle.FORM_UPRIGHT)
	assert_eq(view, Vector2(320, 540))
	var edge: float = float(BoardLayout.EDGE_UPRIGHT)
	for types: int in [1, 2, 3, 4, 5]:
		var parts: Dictionary = PARTS_UPRIGHT.duplicate()
		parts[&"tray"] = Vector2(76 * types + 12 * (types - 1), 56)
		parts[&"tray_bare"] = Vector2(56 * types + 12 * (types - 1), 56)
		parts[&"tray_types"] = types
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 9, 1.0, parts)
		var rects: Dictionary = result[&"rects"]
		var pulse: Rect2 = rects[&"pulse"]
		var where: String = "320x540, %d tray types" % types
		assert_true(pulse.size.x >= 96.0 and pulse.size.x <= 150.0, "%s: Pulse %.0f wide" % [where, pulse.size.x])
		# With the measured header (Task 9) four and five tiles at 320x540
		# leave the board under its floor and the page scrolls (until the
		# header shrinks, Tasks 10 and 16): Pulse is then the page's last
		# part, EDGE_UPRIGHT above its end, still the bottom trailing corner.
		var page_end: float = view.y
		if (result[&"steps"] as Array).has(&"page_scroll"):
			for rect: Variant in rects.values():
				page_end = maxf(page_end, (rect as Rect2).end.y + edge)
		assert_near(pulse.end.y, page_end - edge, "%s: Pulse touches the bottom edge (of the page when it scrolls)" % where, 0.5)
		assert_near(pulse.end.x, view.x - edge, "%s: Pulse touches the trailing edge" % where, 0.5)
		var rows: int = 0
		for id: StringName in [&"row", &"row_2", &"row_3"]:
			if rects.has(id):
				rows = maxi(rows, [&"row", &"row_2", &"row_3"].find(id) + 1)
		assert_true(rows <= 3, "%s: at most 3 rows" % where)
		var steps: Array = result[&"steps"]
		if steps.has(&"tray_row"):
			assert_true(steps.has(&"tray_words") and steps.find(&"tray_words") < steps.find(&"tray_row"), "%s: words go before the row (%s)" % [where, str(steps)])
		var holds: Dictionary = result[&"row_holds"]
		assert_true(holds.values().has(&"tray"), "%s: a row holds the tray (%s)" % [where, str(holds)])
		if types == 4:
			assert_true(steps.has(&"tray_row"), "%s: four tiles take their own row" % where)
		if types == 3:
			assert_true(steps.has(&"tray_words") and not steps.has(&"tray_row"), "%s: three tiles drop their words (%s)" % [where, str(steps)])
	var tablet: Vector2 = _view(Vector2(768, 1024), UiStyle.FORM_UPRIGHT)
	var big: Dictionary = BoardLayout.plan(tablet, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 9, 1.0, PARTS_UPRIGHT)
	assert_true((big[&"rects"][&"pulse"] as Rect2).size.x <= BoardLayout.TABLET_PULSE_MAX, "768x1024: Pulse at most 220 wide")


func test_spare_height() -> void:
	# 360x712 had room to spare with the mock's parts; with the measured
	# header (Task 9) it gives way, so the case is a taller phone of the
	# same width.
	var view: Vector2 = _view(Vector2(360, 800), UiStyle.FORM_UPRIGHT)
	assert_eq(view, Vector2(360, 800))
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 5, 1.0, PARTS_UPRIGHT)
	var rects: Dictionary = result[&"rects"]
	assert_eq((rects[&"levels"] as Rect2).position.y, 10.0, "the header starts 10 from the top")
	var last: float = 0.0
	var first_row: float = INF
	for id: StringName in [&"row", &"row_2", &"row_3", &"pulse"]:
		if rects.has(id):
			last = maxf(last, (rects[id] as Rect2).end.y)
			first_row = minf(first_row, (rects[id] as Rect2).position.y)
	assert_eq(last, view.y - 10.0, "the last row ends 10 from the bottom")
	var header_bottom: float = 0.0
	for id: StringName in [&"levels", &"flag", &"settings", &"level_line", &"count_line", &"combo_line", &"help"]:
		if rects.has(id):
			header_bottom = maxf(header_bottom, (rects[id] as Rect2).end.y)
	var cell: float = float(result[&"cell"])
	var width_limit: float = floorf(360.0 / (5.0 + 2.0 * BoardLayout.LOST_MARK_REACH))
	assert_eq(cell, width_limit, "the cell is the width limit")
	var board: Rect2 = rects[&"board"]
	var m: float = BoardLayout.margin(view, UiStyle.FORM_UPRIGHT, cell)
	var block_top: float = (rects[&"gauge"] as Rect2).position.y
	var block_bottom: float = board.end.y + m
	var above: float = block_top - header_bottom
	var below: float = first_row - block_bottom
	assert_near(above, below, "the board is centred between header and rows (%.1f / %.1f)" % [above, below], 1.0)
	assert_true(result[&"steps"].is_empty(), "nothing gives way (%s)" % str(result[&"steps"]))


func test_rects_inside_and_apart() -> void:
	for case: Array in _cases():
		for grid: Vector2i in GRIDS:
			for level: int in [1, 13, 25]:
				var view: Vector2 = case[1]
				var result: Dictionary = BoardLayout.plan(view, case[2], grid, level, 1.0, _parts_for(view, case[2]))
				_check_rects(result, view, "%s %s level %d" % [case[0], str(grid), level])
				_check_rects(BoardLayout.mirrored(result, view.x), view, "%s %s level %d mirrored" % [case[0], str(grid), level])


func _check_rects(result: Dictionary, view: Vector2, where: String) -> void:
	var rects: Dictionary = result[&"rects"]
	var scroll: bool = (result[&"steps"] as Array).has(&"page_scroll")
	var bounds: Rect2 = Rect2(Vector2.ZERO, view).grow(0.5)
	var ids: Array = rects.keys()
	var outside: PackedStringArray = PackedStringArray()
	var overlaps: PackedStringArray = PackedStringArray()
	for i: int in ids.size():
		var r: Rect2 = rects[ids[i]]
		var inside: bool = bounds.encloses(r) if not scroll else (r.position.x >= -0.5 and r.end.x <= view.x + 0.5 and r.position.y >= -0.5)
		if not inside:
			outside.append("%s %s" % [ids[i], str(r)])
		for j: int in range(i + 1, ids.size()):
			var other: Rect2 = rects[ids[j]]
			if r.grow(-0.5).intersects(other.grow(-0.5)):
				overlaps.append("%s/%s" % [ids[i], ids[j]])
	assert_true(outside.is_empty(), "%s: rects inside the view: %s" % [where, ", ".join(outside)])
	assert_true(overlaps.is_empty(), "%s: no rects overlap: %s" % [where, ", ".join(overlaps)])


func test_absent_parts_take_no_space() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var without: Dictionary = PARTS_COMPACT.duplicate()
	without.erase(&"key_line")
	var zero: Dictionary = PARTS_COMPACT.duplicate()
	zero[&"key_line"] = Vector2.ZERO
	for grid: Vector2i in [Vector2i(4, 4), Vector2i(5, 5), Vector2i(6, 6)]:
		var a: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, grid, 3, 1.0, without)
		var b: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, grid, 3, 1.0, zero)
		assert_false(b[&"rects"].has(&"key_line"), "%s: a zero key line has no rect" % str(grid))
		assert_eq(b[&"cell"], a[&"cell"], "%s: the same cell as with no key line" % str(grid))
		assert_eq(b[&"rects"], a[&"rects"], "%s: the same rects" % str(grid))
	# A level with no chaos: no gauge rect; no combo goals: no combo line.
	var plain: Dictionary = PARTS_COMPACT.duplicate()
	plain.erase(&"gauge")
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(4, 4), 1, 1.0, plain)
	assert_false(result[&"rects"].has(&"gauge"), "no gauge rect")
	assert_false(result[&"rects"].has(&"combo_line"), "no combo line rect")
	# The key line shown when there is room.
	var roomy: Dictionary = BoardLayout.plan(_view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE, Vector2i(4, 4), 3, 1.0, PARTS_LANDSCAPE)
	assert_true(roomy[&"rects"].has(&"key_line"), "1280x720 4x4 shows the key line")


func test_mirrored() -> void:
	var view: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 9, 1.0, PARTS_UPRIGHT)
	var flipped: Dictionary = BoardLayout.mirrored(result, view.x)
	var edge: float = float(BoardLayout.EDGE_UPRIGHT)
	var levels: Rect2 = flipped[&"rects"][&"levels"]
	assert_near(levels.end.x, view.x - edge, "Levels at the top right", 0.5)
	assert_eq(levels.position.y, edge)
	var pulse: Rect2 = flipped[&"rects"][&"pulse"]
	assert_near(pulse.position.x, edge, "Pulse at the bottom left", 0.5)
	assert_near(pulse.end.y, view.y - edge, "Pulse at the bottom", 0.5)
	assert_eq(flipped[&"rects"][&"board"], result[&"rects"][&"board"], "the board rect is unchanged")
	assert_eq((result[&"rects"][&"levels"] as Rect2).position.x, edge, "the plan itself is left to right")


func test_aliases() -> void:
	assert_eq(GameBoard.MAX_CELL_SIZE, BoardLayout.MAX_CELL)
	assert_eq(GameBoard.LOST_MARK_REACH, BoardLayout.LOST_MARK_REACH)
	assert_eq(Hud.TABLET_PULSE_MAX, BoardLayout.TABLET_PULSE_MAX)
	assert_eq(BoardLayout.MAX_CELL, 104.0)
	assert_eq(BoardLayout.CELL_MIN, 24.0)
	assert_eq(BoardLayout.STACKED_STEPS, [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line", &"board_margins", &"cell_to_floor", &"tray_beside_pulse", &"gain_under", &"tight_lines", &"combo_in_corners", &"gauge_thin", &"cell_to_least", &"page_scroll"] as Array[StringName])
	assert_eq(BoardLayout.WINGS_STEPS, [&"help_one_line", &"tray_44", &"combo_icons", &"gaps", &"wing_scroll"] as Array[StringName])
	assert_eq(BoardLayout.UPRIGHT_STEPS, [&"tray_words", &"tray_row"] as Array[StringName])
	# Aliases, not copies of the numbers.
	var board_src: String = FileAccess.get_file_as_string("res://src/main/game_board.gd")
	assert_true(board_src.contains("const MAX_CELL_SIZE: float = BoardLayout.MAX_CELL"), "game_board.gd aliases MAX_CELL")
	assert_true(board_src.contains("const LOST_MARK_REACH: float = BoardLayout.LOST_MARK_REACH"), "game_board.gd aliases LOST_MARK_REACH")
	var hud_src: String = FileAccess.get_file_as_string("res://src/ui/hud.gd")
	assert_true(hud_src.contains("const TABLET_PULSE_MAX: float = BoardLayout.TABLET_PULSE_MAX"), "hud.gd aliases TABLET_PULSE_MAX")
	assert_true(hud_src.contains("BoardLayout.cell_floor("), "Hud.portrait_floor() asks BoardLayout")
	# BoardLayout preloads only ui_style.gd (hud.gd and game_board.gd preload it).
	var source: String = FileAccess.get_file_as_string("res://src/ui/board_layout.gd")
	var preloads: PackedStringArray = PackedStringArray()
	for line: String in source.split("\n"):
		if line.contains("preload(\"") and not line.strip_edges().begins_with("#"):
			preloads.append(line.strip_edges())
	assert_eq(preloads, PackedStringArray(["const UiStyle := preload(\"res://src/ui/ui_style.gd\")"]), "only ui_style.gd")


## Pulse's face (PulseFace, spec Part D) keeps its time at 12 px however small
## the font scale, so at 0.8 its least width can be over PULSE_MIN_W scaled:
## the plan takes &"pulse_least" as Pulse's least width.
func test_upright_pulse_takes_its_least_width() -> void:
	var view: Vector2 = _view(Vector2(360, 560), UiStyle.FORM_UPRIGHT)
	var parts: Dictionary = PARTS_UPRIGHT.duplicate()
	parts[&"tray"] = Vector2(76 * 4 + 12 * 3, 56)
	parts[&"tray_bare"] = Vector2(56 * 4 + 12 * 3, 56)
	parts[&"tray_types"] = 4
	# At 0.8 the edge is 8 and the gap 10: 254 px of buttons leave Pulse 80,
	# over PULSE_MIN_W scaled (77) but under the face's 90.
	parts[&"row_upright"] = Vector2(254, 44)
	parts[&"pulse_least"] = Vector2(90, 44)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 25, 0.8, parts)
	var pulse: Rect2 = result[&"rects"][&"pulse"]
	assert_true(pulse.size.x >= 90.0 - 0.5, "Pulse is at least its face's width (%.0f)" % pulse.size.x)
	assert_true(pulse.end.x <= view.x - 8.0 + 0.5, "and inside the view (%s)" % str(pulse))
	for id: StringName in [&"row", &"row_2", &"row_3"]:
		if result[&"rects"].has(id):
			assert_false((result[&"rects"][id] as Rect2).intersects(pulse), "%s does not overlap Pulse" % id)


## A tray wider than the room beside Pulse (font 2.0 on a phone held
## sideways, the wings refused): the row takes its own line and Pulse goes
## under it at its end; nothing overlaps.
func test_row_alone_puts_pulse_under_the_row() -> void:
	var view: Vector2 = Vector2(568, 270)
	var parts: Dictionary = PARTS_COMPACT.duplicate()
	parts[&"row"] = Vector2(201, 335)
	parts[&"row_alone"] = Vector2(480, 180)
	var result: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 13, 2.0, parts)
	var rects: Dictionary = result[&"rects"] as Dictionary
	var row: Rect2 = rects[&"row"]
	var pulse: Rect2 = rects[&"pulse"]
	assert_true(is_equal_approx(row.size.x, 480.0) and is_equal_approx(row.size.y, 180.0), "the row has its whole width (%s)" % str(row))
	assert_true(pulse.position.y >= row.end.y, "Pulse is under the row (%s, %s)" % [str(row), str(pulse)])
	assert_true(is_equal_approx(pulse.end.x, row.end.x), "Pulse ends where the row ends")
	assert_false(row.intersects(pulse), "row and Pulse do not overlap")


## row_alone is the sideways form's only (no landscape window measured ever
## needs it): in landscape the plan ignores it and Pulse stays beside the
## row, on its line, where it is without it.
func test_row_alone_is_sideways_only() -> void:
	var view: Vector2 = Vector2(960, 540)
	var parts: Dictionary = PARTS_COMPACT.duplicate()
	parts[&"row"] = Vector2(400, 44)
	var plain: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 13, 1.0, parts)
	parts[&"row_alone"] = Vector2(700, 44)
	var result: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 13, 1.0, parts)
	var rects: Dictionary = result[&"rects"] as Dictionary
	var row: Rect2 = rects[&"row"]
	var pulse: Rect2 = rects[&"pulse"]
	assert_true(is_equal_approx(row.size.x, (plain[&"rects"][&"row"] as Rect2).size.x), "the row keeps its width beside Pulse (%s)" % str(row))
	assert_true(pulse.position.x >= row.end.x, "Pulse is beside the row (%s, %s)" % [str(row), str(pulse)])
	assert_true(absf(pulse.get_center().y - row.get_center().y) < 0.5, "on the row's line")
	assert_true(pulse.is_equal_approx(plain[&"rects"][&"pulse"] as Rect2), "Pulse is where it is without row_alone")


## The tight tray tile (the wings' tray_44 step) keeps the 44 px target at
## every font scale, as the tray's compact buttons do (OperatorTray
## compact_button_size()); it grows above it with the font scale.
func test_tray_tile_tight_keeps_the_44_px_floor() -> void:
	for scale: float in [0.8, 0.9, 1.0]:
		assert_eq(BoardLayout.tray_tile_tight(scale), 44.0, "font %.1f: 44 px" % scale)
	assert_eq(BoardLayout.tray_tile_tight(2.0), 88.0, "font 2.0 grows with the font")


## BOARD MARGINS (R3 pre-fix): upright, after the header has given way, the
## board's free margin above and below (LOST_MARK_REACH cells) gives way
## before the cell does, only as far as needed and never below 0; the page
## scrolls only when the floor does not fit with no margin. The plan says
## the margin it used (&"margin"); the block gauge + margins + board stays
## between the header and the rows.
func test_upright_board_margins_give_way_before_the_cell() -> void:
	var view: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	var taken: int = 0
	var saved: int = 0
	for help_h: int in range(19, 260, 3):
		var parts: Dictionary = PARTS_UPRIGHT.duplicate()
		parts[&"help"] = Vector2(360, help_h)
		parts[&"help_one"] = Vector2(360, help_h)
		for grid: Vector2i in [Vector2i(7, 7), Vector2i(10, 10), Vector2i(12, 12)]:
			var level: int = 18 if grid.x >= 10 else 5
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, grid, level, 1.0, parts)
			var steps: Array = result[&"steps"] as Array
			var cell: float = float(result[&"cell"])
			var m: float = float(result[&"margin"])
			var where: String = "help %d %s: %s cell %.0f margin %.1f" % [help_h, str(grid), str(steps), cell, m]
			assert_true(m >= 0.0 and m <= BoardLayout.LOST_MARK_REACH * cell + 0.01, "%s: the margin is 0 to 0.45 cell" % where)
			if not steps.has(&"board_margins"):
				assert_near(m, BoardLayout.LOST_MARK_REACH * cell, "%s: the whole margin without the step" % where, 0.01)
				continue
			taken += 1
			# Once the cell gives way only the whole-pixel remainder of the
			# floored cell is left (under 1 px per row, split in two).
			assert_false(steps.has(&"cell_to_floor") and m >= float(grid.y) / 2.0, "%s: the cell gives way only once the margin is gone" % where)
			if steps.has(&"page_scroll"):
				assert_near(m, 0.0, "%s: no margin on a page that scrolls" % where, 0.01)
			if not steps.has(&"page_scroll"):
				var rects: Dictionary = result[&"rects"] as Dictionary
				var board: Rect2 = rects[&"board"]
				var top: float = (rects[&"gauge"] as Rect2).end.y if rects.has(&"gauge") else 0.0
				var bottom: float = view.y
				for id: StringName in [&"row_1", &"row_2", &"row_3", &"pulse"]:
					if rects.has(id):
						bottom = minf(bottom, (rects[id] as Rect2).position.y)
				assert_true(board.position.y - m >= top - 0.5 and board.end.y + m <= bottom + 0.5, "%s: board and margins fit between the gauge and the rows (%s, %.0f-%.0f)" % [where, str(board), top, bottom])
				# The case the step saves: at the floor with the whole margin
				# the board would not have fit.
				if cell <= BoardLayout.cell_floor(view, UiStyle.FORM_UPRIGHT, level) + 0.5:
					saved += 1
	assert_true(taken > 0, "the sweep takes board_margins (%d)" % taken)
	assert_true(saved > 0, "and it keeps a floor cell that would otherwise scroll (%d)" % saved)
	# Landscape and the sideways form keep their margins.
	for form: StringName in [UiStyle.FORM_LANDSCAPE, UiStyle.FORM_SIDEWAYS]:
		var v: Vector2 = _view(Vector2(960, 540) if form == UiStyle.FORM_LANDSCAPE else Vector2(752, 290), form)
		for help_h: int in range(20, 300, 20):
			var parts_l: Dictionary = _parts_for(v, form).duplicate()
			parts_l[&"help"] = Vector2(400, help_h)
			var r: Dictionary = BoardLayout.plan(v, form, Vector2i(8, 8), 9, 1.0, parts_l)
			assert_false((r[&"steps"] as Array).has(&"board_margins"), "%s help %d: no board_margins" % [form, help_h])
			assert_near(float(r[&"margin"]), BoardLayout.margin(v, form, float(r[&"cell"])), "%s help %d: the form's margin" % [form, help_h], 0.01)


# --- RESCUE (amendment 2026-12-01) ------------------------------------------

## 360x664 level 25 and 375x635 level 23 as the HUD measured them before the
## rescue (page-scroll/measure.md), with the two rescue parts: the tray
## beside Pulse (4 x 53 + 3 x 8) and the count line with the gain under the
## score (two lines instead of three).
const PARTS_360_L25: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(223, 24), &"count_line": Vector2(311, 87),
	&"count_line_gain_under": Vector2(300, 66), &"combo_line": Vector2(141, 18),
	&"help": Vector2(340, 38), &"help_one": Vector2(340, 19), &"gauge": Vector2(1, 18),
	&"row_upright": Vector2(257, 44), &"pulse_least": Vector2(90, 44),
	&"tray": Vector2(248, 66), &"tray_beside": Vector2(236, 63), &"key_line": Vector2(336, 42),
}
const PARTS_375_L23: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(193, 24), &"count_line": Vector2(345, 66),
	&"count_line_gain_under": Vector2(300, 66), &"combo_line": Vector2(355, 36),
	&"help": Vector2(355, 38), &"help_one": Vector2(355, 19), &"gauge": Vector2(1, 18),
	&"row_upright": Vector2(257, 44), &"pulse_least": Vector2(90, 44),
	&"tray": Vector2(248, 66), &"tray_beside": Vector2(248, 66), &"key_line": Vector2(342, 42),
}


## True when `steps` keeps STACKED_STEPS' order (each once, none out of order).
func _in_order(steps: Array, order: Array) -> bool:
	var at: int = -1
	for s: Variant in steps:
		var i: int = order.find(s)
		if i <= at:
			return false
		at = i
	return true


func test_rescue_steps_sit_between_cell_to_floor_and_page_scroll() -> void:
	assert_eq(BoardLayout.RESCUE_STEPS, [&"tray_beside_pulse", &"gain_under", &"tight_lines", &"combo_in_corners", &"gauge_thin", &"cell_to_least"] as Array[StringName])
	var at: int = BoardLayout.STACKED_STEPS.find(&"cell_to_floor")
	for i: int in BoardLayout.RESCUE_STEPS.size():
		assert_eq(BoardLayout.STACKED_STEPS[at + 1 + i], BoardLayout.RESCUE_STEPS[i], "rescue step %d" % i)
	assert_eq(BoardLayout.STACKED_STEPS[BoardLayout.STACKED_STEPS.size() - 1], &"page_scroll", "page_scroll stays last")


## 360x664 level 25: today a page scroll at 27 px; the rescue ends it with
## the tray beside Pulse, the gain under the score, the tight lines and the
## combo goals in the corner row, the cell still at its width limit.
func test_rescue_ends_the_scroll_at_360x664_level_25() -> void:
	var view: Vector2 = _view(Vector2(360, 664), UiStyle.FORM_UPRIGHT)
	var before: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 12), 25, 1.0, PARTS_360_L25, false)
	assert_true((before[&"steps"] as Array).has(&"page_scroll"), "without the rescue the page scrolls (%s)" % str(before[&"steps"]))
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 12), 25, 1.0, PARTS_360_L25)
	var steps: Array = result[&"steps"] as Array
	assert_false(steps.has(&"page_scroll"), "no page scroll (%s)" % str(steps))
	for s: StringName in [&"tray_beside_pulse", &"gain_under", &"tight_lines", &"combo_in_corners"]:
		assert_true(steps.has(s), "%s taken (%s)" % [s, str(steps)])
	assert_false(steps.has(&"cell_to_least"), "the cell keeps its least (%s)" % str(steps))
	assert_true(float(result[&"cell"]) >= 27.0, "cell %.0f" % float(result[&"cell"]))
	var rects: Dictionary = result[&"rects"]
	for id: Variant in rects:
		var r: Rect2 = rects[id]
		assert_true(r.position.y >= 0.0 and r.end.y <= view.y + 0.01 and r.position.x >= 0.0 and r.end.x <= view.x + 0.01, "%s inside the view (%s)" % [id, str(r)])
	# The tray beside Pulse on the bottom line, the buttons above: 2 lines.
	assert_false(rects.has(&"row_3"), "two control lines")
	var pulse: Rect2 = rects[&"pulse"]
	var tray: Rect2 = rects[&"row"]
	assert_eq(StringName(result[&"row_holds"][&"row"]), &"tray", "the bottom line holds the tray")
	assert_true(pulse.size.x >= 96.0, "Pulse keeps 96 px (%s)" % str(pulse))
	assert_near(pulse.position.x - tray.end.x, 8.0, "8 px between the tray and Pulse", 0.01)
	# The combo goals in the corner row, between Levels and the flag.
	var combo: Rect2 = rects[&"combo_line"]
	assert_true(combo.position.x >= (rects[&"levels"] as Rect2).end.x and combo.end.x <= (rects[&"flag"] as Rect2).position.x, "the combo goals between Levels and the flag (%s)" % str(combo))
	assert_true(combo.position.y >= (rects[&"levels"] as Rect2).position.y and combo.end.y <= (rects[&"levels"] as Rect2).end.y, "in the corner row")
	# The tight line gap: 6 px between the count line and the help sentence.
	assert_near((rects[&"help"] as Rect2).position.y - (rects[&"count_line"] as Rect2).end.y, 6.0, "line gap 6", 0.01)
	assert_near((rects[&"count_line"] as Rect2).size.y, 66.0, "the count line with the gain under the score", 0.01)


## 375x635 level 23: the cell gives way under the 28 px floor (cell_to_least)
## once the other steps are not enough; the gauge is slim and the top and
## bottom edges 8.
func test_rescue_gives_the_cell_to_24_on_late_levels_only() -> void:
	var view: Vector2 = _view(Vector2(375, 635), UiStyle.FORM_UPRIGHT)
	var parts: Dictionary = PARTS_375_L23.duplicate()
	parts[&"tray_beside"] = Vector2(248, 66)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 10), 23, 1.0, parts)
	var steps: Array = result[&"steps"] as Array
	assert_false(steps.has(&"page_scroll"), "no page scroll (%s)" % str(steps))
	assert_true(steps.has(&"cell_to_least") and steps.has(&"gauge_thin"), "%s" % str(steps))
	var cell: float = float(result[&"cell"])
	assert_true(cell >= BoardLayout.CELL_MIN and cell < 28.0, "a cell under the 28 floor, never under 24 (%.0f)" % cell)
	var rects: Dictionary = result[&"rects"]
	assert_near((rects[&"levels"] as Rect2).position.y, 8.0, "the top edge 8", 0.01)
	assert_near((rects[&"gauge"] as Rect2).size.y, 10.0, "the slim gauge", 0.01)
	assert_near((rects[&"levels"] as Rect2).position.x, 10.0, "the sides keep 10", 0.01)
	# An early level never takes cell_to_least: the same parts at level 12.
	var early: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 10), 12, 1.0, parts)
	assert_false((early[&"steps"] as Array).has(&"cell_to_least"), "level 12: %s" % str(early[&"steps"]))
	assert_true((early[&"steps"] as Array).has(&"page_scroll"), "level 12 still scrolls, with no rescue step (%s)" % str(early[&"steps"]))
	for s: StringName in BoardLayout.RESCUE_STEPS:
		assert_false((early[&"steps"] as Array).has(s), "level 12: no %s once the page scrolls" % s)


## No size that fits without the rescue changes, a plan with rescue steps
## would scroll without them, and a plan that still scrolls is the plan of
## before (the steps are kept only when they end the scroll). The steps keep
## STACKED_STEPS' order.
func test_rescue_only_where_the_page_would_scroll() -> void:
	var rescued: int = 0
	var fixtures: Array[Dictionary] = [PARTS_UPRIGHT, PARTS_360_L25, PARTS_375_L23]
	for size: Vector2 in UPRIGHT_SIZES:
		var view: Vector2 = _view(size, UiStyle.FORM_UPRIGHT)
		for parts: Dictionary in fixtures:
			for grid: Vector2i in GRIDS:
				for level: int in [5, 13, 25]:
					for scale: float in [1.0, 2.0]:
						var where: String = "%s %s L%d @%.1f" % [str(size), str(grid), level, scale]
						var base: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_UPRIGHT, grid, level, scale, parts, false)
						var full: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, grid, level, scale, parts)
						var steps: Array = full[&"steps"] as Array
						assert_true(_in_order(steps.filter(func(s: StringName) -> bool: return not BoardLayout.UPRIGHT_STEPS.has(s)), BoardLayout.STACKED_STEPS), "%s: order %s" % [where, str(steps)])
						var rescue: bool = steps.any(func(s: StringName) -> bool: return BoardLayout.RESCUE_STEPS.has(s))
						if not (base[&"steps"] as Array).has(&"page_scroll") or steps.has(&"page_scroll"):
							assert_false(rescue, "%s: no rescue step (%s)" % [where, str(steps)])
							assert_eq(steps, base[&"steps"], "%s: the same steps" % where)
							assert_eq(full[&"rects"], base[&"rects"], "%s: the same rects" % where)
							assert_eq(float(full[&"cell"]), float(base[&"cell"]), "%s: the same cell" % where)
						else:
							rescued += 1
							assert_true(rescue and steps.has(&"cell_to_floor"), "%s: rescued after cell_to_floor (%s)" % [where, str(steps)])
	assert_true(rescued > 0, "the sweep has rescued plans (%d)" % rescued)


## Landscape left wing (owner 2026-12-02): it grows to the one-line title
## and wave readout, never past WING_W_WIDE_MAX scaled, never under
## wing_width().
func test_left_wing_grows_to_its_title_up_to_the_cap() -> void:
	assert_eq(BoardLayout.left_wing_width(1.0, 0.0, 100.0), float(BoardLayout.WING_W), "a short title keeps the plain wing")
	assert_eq(BoardLayout.left_wing_width(1.0, 0.0, 247.3), 248.0, "a longer title widens the wing to fit it")
	assert_eq(BoardLayout.left_wing_width(1.0, 0.0, 900.0), float(BoardLayout.WING_W_WIDE_MAX), "never past the cap")
	assert_eq(BoardLayout.left_wing_width(2.0, 0.0, 900.0), float(BoardLayout.WING_W_WIDE_MAX * 2), "the cap scales with the font")
	assert_eq(BoardLayout.left_wing_width(1.0, 340.0, 100.0), 340.0, "a part that cannot wrap still wins")
