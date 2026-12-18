extends "res://tests/test_base.gd"
## BoardLayout (spec 15.34 / 15.35s, design 2026-11-30 Part B.2, C.4):
## the one plan for every size. The rule (landscape: wings when the stacked
## plan is cramped, spec 15.34 as amended 2026-12-03, prefers_wings(); ties
## stacked), the cell bounds and floors, the
## margins, the board centred, both give-way orders and the upright rows,
## the spare height upright, every rect inside the view and apart, absent
## parts, the right to left mirror, and the constants hud.gd and
## game_board.gd alias. Views come from UiStyle.content_base_size(size, 1.0,
## form) (ruling F6), the sideways phone sizes too (Task 17: wings always,
## a 12-row board at the cell that fits, ruling F7).
##
## The PARTS_* fixtures are natural sizes measured on the HUD of Task 9 (a
## scratch script, not committed, calling Hud._measure_parts() on level 25 at
## 1280x720, 960x540 and 390x664; level 48 and 360x664 / 320x540 were
## measured too): the flag pill 61x44, the level and count lines, the help
## sentence, the control row, the upright row and tray, the key line. Still
## the mock's values (.superpowers/mocks/2026-11-30/board-clean.html): the
## gauge's width (the plan gives it the board's), the wings (Task 14) and
## the bare tray of a touch phone. Every fixture shows Pulse (&"pulse", its
## least size; the plan reads only that it is there); _without_pulse() takes
## it out for the NO PULSE tests (a level with no countdown, first world
## design Part H).

const BoardLayout := preload("res://src/ui/board_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GameBoard := preload("res://src/main/game_board.gd")
const Hud := preload("res://src/ui/hud.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")

const PARTS_LANDSCAPE: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(190, 29), &"count_line": Vector2(549, 48),
	&"help": Vector2(640, 38), &"help_one": Vector2(640, 19), &"gauge": Vector2(200, 18),
	&"row": Vector2(489, 66), &"key_line": Vector2(475, 21), &"pulse": Vector2(90, 44),
	&"wing_left": Vector2(180, 315), &"wing_right": Vector2(150, 224), &"tray_types": 2,
}
const PARTS_COMPACT: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(156, 24), &"count_line": Vector2(530, 40),
	&"help": Vector2(640, 38), &"help_one": Vector2(640, 19), &"gauge": Vector2(200, 18),
	&"row": Vector2(489, 66), &"key_line": Vector2(475, 21), &"pulse": Vector2(90, 44),
	&"wing_left": Vector2(180, 315), &"wing_right": Vector2(150, 224), &"tray_types": 2,
}
const PARTS_UPRIGHT: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(156, 24), &"count_line": Vector2(262, 67),
	&"help": Vector2(370, 38), &"help_one": Vector2(370, 19), &"gauge": Vector2(200, 18),
	&"tray": Vector2(120, 66), &"tray_bare": Vector2(124, 56), &"row_upright": Vector2(361, 44), &"tray_types": 2,
	&"pulse": Vector2(90, 44),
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


func test_stacked_when_the_wings_are_no_larger() -> void:
	var view: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(3, 3), 1, 1.0, PARTS_LANDSCAPE)
	assert_eq(result[&"arrangement"], BoardLayout.STACKED, "1280x720 3x3: both arrangements reach the cap, a tie is stacked")
	var cell: float = float(result[&"cell"])
	assert_eq(cell, BoardLayout.MAX_CELL, "1280x720 3x3: a %.0f px cell" % cell)
	assert_eq((result[&"rects"][&"board"] as Rect2).size, Vector2(3, 3) * cell, "the board rect is the grid")


## THE RULE (spec 15.34 as amended 2026-12-03, owner): the pure choice.
func test_prefers_wings() -> void:
	assert_eq(BoardLayout.WINGS_CELL_SHARE, 0.8)
	assert_eq(BoardLayout.WINGS_AFTER_STEPS, [&"key_line", &"gaps"] as Array[StringName])
	assert_eq(BoardLayout.WINGS_STEP_GAIN, 1.15)
	var none: Array = []
	var gaps: Array = [&"key_line", &"gaps"]
	var past: Array = [&"key_line", &"gaps", &"level_line_in_corners"]
	assert_true(BoardLayout.prefers_wings(45.0, 62.0, 44.0, none), "level 47 at 1024x768: 45 is under 0.8 x 62")
	assert_true(BoardLayout.prefers_wings(45.0, 56.0, 44.0, [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line"]), "level 48 at 1024x768: steps past gaps")
	assert_false(BoardLayout.prefers_wings(45.0, 48.0, 44.0, past), "a step past gaps with a gain under 1.15 stays stacked")
	assert_false(BoardLayout.prefers_wings(45.0, 46.0, 44.0, past), "1024x768 font 1.5 level 38: 46 against 45 after a step stays stacked")
	assert_true(BoardLayout.prefers_wings(50.0, 60.0, 44.0, past), "a 1.2x gain after a step past gaps: wings")
	assert_false(BoardLayout.prefers_wings(50.0, 60.0, 44.0, gaps), "the same 1.2x gain with key_line and gaps only: stacked")
	assert_true(BoardLayout.prefers_wings(50.0, 57.5, 44.0, past), "exactly 1.15x after a step: wings")
	assert_false(BoardLayout.prefers_wings(50.0, 57.4, 44.0, past), "just under 1.15x after a step: stacked")
	assert_true(BoardLayout.prefers_wings(79.0, 100.0, 44.0, none), "a 0.79 share: wings, no step needed")
	assert_false(BoardLayout.prefers_wings(45.0, 48.0, 44.0, gaps), "key_line and gaps alone do not send it to the wings")
	assert_false(BoardLayout.prefers_wings(55.0, 66.0, 44.0, none), "55 is over 0.8 x 66 (52.8): stacked")
	assert_true(BoardLayout.prefers_wings(52.0, 66.0, 44.0, none), "52 is under 52.8: wings")
	assert_false(BoardLayout.prefers_wings(48.0, 60.0, 44.0, none), "exactly 0.8 of the wings cell: stacked")
	assert_true(BoardLayout.prefers_wings(40.0, 42.0, 44.0, none), "under the floor the larger cell wins, as before")
	assert_true(BoardLayout.prefers_wings(41.0, 42.0, 44.0, past), "under the floor no gain is asked, after a step too (1024x768 font 1.5, levels 47-54)")
	assert_false(BoardLayout.prefers_wings(50.0, 50.0, 44.0, past), "a tie is stacked, steps or not")
	assert_false(BoardLayout.prefers_wings(60.0, 50.0, 44.0, [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line"]), "wings that are smaller are never taken")
	assert_false(BoardLayout.prefers_wings(30.0, 30.0, 44.0, none), "a tie under the floor is stacked")


## THE RULE in plan(): a landscape plan is wings exactly when prefers_wings()
## says so; upright never, sideways always (with room for the board).
func test_plan_follows_the_rule() -> void:
	var wings_seen: int = 0
	var stacked_seen: int = 0
	for case: Array in _cases():
		var view: Vector2 = case[1]
		var form: StringName = case[2]
		for grid: Vector2i in GRIDS:
			var parts: Dictionary = _parts_for(view, form) if form != UiStyle.FORM_LANDSCAPE else _wing_inputs(_parts_for(view, form), 4)
			var result: Dictionary = BoardLayout.plan(view, form, grid, 47, 1.0, parts)
			var where: String = "%s %s" % [case[0], str(grid)]
			if form == UiStyle.FORM_UPRIGHT:
				assert_eq(result[&"arrangement"], BoardLayout.STACKED, "%s: upright is never wings" % where)
				continue
			if form == UiStyle.FORM_SIDEWAYS:
				assert_eq(result[&"arrangement"], BoardLayout.WINGS, "%s: sideways is wings" % where)
				continue
			var stacked: Dictionary = BoardLayout._stacked(view, form, grid, 47, 1.0, parts)
			var want: bool = BoardLayout.prefers_wings(float(result[&"stacked_cell"]), float(result[&"wings_cell"]), float(result[&"floor"]), stacked[&"steps"] as Array)
			assert_eq(result[&"arrangement"], BoardLayout.WINGS if want else BoardLayout.STACKED,
				"%s: stacked %.0f (%s), wings %.0f" % [where, float(result[&"stacked_cell"]), str(stacked[&"steps"]), float(result[&"wings_cell"])])
			if want:
				wings_seen += 1
				assert_true(float(result[&"cell"]) > float(result[&"stacked_cell"]), "%s: the wings give the larger board" % where)
			else:
				stacked_seen += 1
	assert_true(wings_seen > 0 and stacked_seen > 0, "the sweep saw both arrangements in landscape (%d wings, %d stacked)" % [wings_seen, stacked_seen])
	# The tablet cases of the owner's decision, with the measured wings.
	var tablet: Vector2 = _view(Vector2(1024, 768), UiStyle.FORM_LANDSCAPE)
	var ten: Dictionary = BoardLayout.plan(tablet, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 48, 1.0, _wing_inputs(PARTS_LANDSCAPE, 4))
	assert_eq(ten[&"arrangement"], BoardLayout.WINGS, "1024x768 10x10: wings (stacked %.0f, wings %.0f)" % [float(ten[&"stacked_cell"]), float(ten[&"wings_cell"])])
	assert_true(float(ten[&"stacked_cell"]) >= BoardLayout.FLOOR, "where the stacked cell kept the floor (%.0f)" % float(ten[&"stacked_cell"]))


func test_twelve_rows_at_960_keep_44() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, PARTS_COMPACT)
	assert_eq(result[&"arrangement"], BoardLayout.WINGS, "level 57 at 960x540 goes to the wings")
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
	var l25: Dictionary = BoardLayout.plan(compact, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, _wing_inputs(PARTS_COMPACT, 4))
	assert_eq(l25[&"arrangement"], BoardLayout.WINGS, "960x540 level 57 (12x12): wings")
	assert_eq(float(l25[&"cell"]), 44.0, "960x540 level 57: 44 px cells")
	for level: int in [55, 56]:
		for size: Vector2 in [Vector2(960, 540), Vector2(1024, 600)]:
			var view: Vector2 = _view(size, UiStyle.FORM_LANDSCAPE)
			# grid_size is [width, height]: 12 wide, 10 tall.
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 10), level, 1.0, _wing_inputs(PARTS_COMPACT, 4))
			assert_eq(result[&"arrangement"], BoardLayout.WINGS, "%s level %d (12x10): wings" % [str(size), level])
			assert_true(float(result[&"cell"]) >= 44.0, "%s level %d: a %.0f px cell" % [str(size), level, float(result[&"cell"])])
	var wide: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var ten: Dictionary = BoardLayout.plan(wide, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 51, 1.0, _wing_inputs(PARTS_LANDSCAPE, 4))
	assert_eq(ten[&"arrangement"], BoardLayout.WINGS, "1280x720 10x10: wings (stacked %.0f, wings %.0f)" % [float(ten[&"stacked_cell"]), float(ten[&"wings_cell"])])
	var tall: Vector2 = _view(Vector2(1280, 960), UiStyle.FORM_LANDSCAPE)
	var twelve: Dictionary = BoardLayout.plan(tall, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, _wing_inputs(PARTS_LANDSCAPE, 4))
	# A tall tablet: the stacked board keeps the floor, the wings give far
	# more (spec 15.34 as amended 2026-12-03): wings.
	assert_true(float(twelve[&"stacked_cell"]) >= 44.0, "1280x960 12x12 stacked keeps the floor (%.0f)" % float(twelve[&"stacked_cell"]))
	assert_true(float(twelve[&"stacked_cell"]) < BoardLayout.WINGS_CELL_SHARE * float(twelve[&"wings_cell"]), "but is under 0.8 of the wings cell (%.0f)" % float(twelve[&"wings_cell"]))
	assert_eq(twelve[&"arrangement"], BoardLayout.WINGS, "1280x960 12x12: wings (a %.0f px cell)" % float(twelve[&"cell"]))


## The wings' parts (wing_parts): the left wing top to bottom in its order,
## the right wing with Settings at its top, Pulse at its bottom and the row
## on top of Pulse; every part inside its wing, none over another or over
## the board; mirrored() flips them with the wings.
func test_wing_parts_inside_their_wings() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = _wing_inputs(PARTS_COMPACT, 4)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, parts)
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
	var land: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, parts)
	assert_eq(land[&"arrangement"], BoardLayout.WINGS, "960x540 12x12 with a tall right wing: wings, its wing scrolls")
	for case: Array in [[view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), land],
			[Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), BoardLayout.plan(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 34, 1.0, parts)]]:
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
	var fits: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, _wing_inputs(PARTS_COMPACT, 4))
	assert_true((fits[&"wing_pages"] as Dictionary).is_empty(), "a wing that fits has no page")


## The sideways phone form (spec 15.35, ruling F7): always wings; a
## 12-row board at 752x290 takes the cell that fits (22, under CELL_MIN) and
## the step cell_to_fit; a 5x5 board at 750x340 keeps 44 px cells.
func test_sideways_cells() -> void:
	var low: Vector2 = _view(Vector2(752, 290), UiStyle.FORM_SIDEWAYS)
	assert_eq(low, Vector2(752, 290), "752x290 is laid out at its own size")
	var l25: Dictionary = BoardLayout.plan(low, UiStyle.FORM_SIDEWAYS, Vector2i(12, 12), 57, 1.0, _wing_inputs(PARTS_COMPACT, 4))
	assert_eq(l25[&"arrangement"], BoardLayout.WINGS, "752x290 12x12: wings")
	var cell: float = float(l25[&"cell"])
	var fit: float = floorf((low.y - 2.0 * float(BoardLayout.EDGE_SIDEWAYS)) / 12.0)
	assert_true(cell >= minf(BoardLayout.CELL_MIN, fit), "752x290 12x12: %.0f px, at least min(24, fit %.0f)" % [cell, fit])
	assert_true(cell >= BoardLayout.CELL_MIN_SIDEWAYS, "and never under CELL_MIN_SIDEWAYS")
	assert_true(cell < BoardLayout.CELL_MIN, "the rows do not fit at 24 (%.0f)" % cell)
	assert_true((l25[&"steps"] as Array).has(BoardLayout.SIDEWAYS_FIT_STEP), "the plan says it took the cell that fits")
	assert_true(Vector2(12, 12) * cell <= low - Vector2(0, 2.0 * float(BoardLayout.EDGE_SIDEWAYS)) + Vector2(1, 1) * 0.5, "the board fits the height")
	var mid: Vector2 = _view(Vector2(750, 340), UiStyle.FORM_SIDEWAYS)
	var l5: Dictionary = BoardLayout.plan(mid, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 22, 1.0, _wing_inputs(PARTS_COMPACT, 1))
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
	var narrow: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 51, 1.0, parts)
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
	var sideways: Dictionary = BoardLayout.plan(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 34, 2.0, parts)
	assert_eq(sideways[&"arrangement"], BoardLayout.STACKED, "sideways refuses 372 px wings at 752 too: stacked")
	var steps: Array[StringName] = sideways[&"steps"] as Array[StringName]
	assert_true(not steps.is_empty() and steps[0] == BoardLayout.WINGS_REFUSED_STEP, "the sideways fallback says so first (%s)" % str(steps))
	var normal: Dictionary = BoardLayout.plan(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 34, 1.0, _wing_inputs(PARTS_COMPACT, 2))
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
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 51, 1.0, parts)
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
			for level: int in [1, 47, 64]:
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
		for level: int in [1, 47, 64]:
			assert_eq(BoardLayout.cell_floor(Vector2(960, 540), form, level), 44.0, "%s level %d" % [form, level])
			assert_eq(BoardLayout.cell_floor(Vector2(752, 290), form, level), 44.0, "%s small, level %d" % [form, level])
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 1), 44.0, "360x664 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 46), 44.0, "360x664 level 46")
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 47), 28.0, "360x664 level 47")
	assert_eq(BoardLayout.cell_floor(Vector2(375, 553), up, 1), 24.0, "375x553 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(320, 460), up, 1), 24.0, "320x460 level 1")
	# Ruling F13: test_hud_strip::test_small_phone_rule's cases, kept here.
	assert_eq(BoardLayout.cell_floor(Vector2(360, 612), up, 1), 44.0, "360x612 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(375, 635), up, 1), 44.0, "375x635 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(390, 664), up, 47), 28.0, "390x664 level 47")
	assert_eq(BoardLayout.cell_floor(Vector2(359, 664), up, 1), 24.0, "under 360 wide is a small phone")
	assert_eq(BoardLayout.cell_floor(Vector2(390, 599), up, 1), 24.0, "under 600 tall is a small phone")
	# Hud.portrait_floor() asks it.
	for level: int in [1, 46, 47, 64]:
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
		var parts: Dictionary = _parts_for(view, case[2]) if case[2] != UiStyle.FORM_LANDSCAPE else _wing_inputs(_parts_for(view, case[2]), 2)
		var result: Dictionary = BoardLayout.plan(view, case[2], Vector2i(5, 5), 34, 0.8, parts)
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
			var result: Dictionary = BoardLayout.plan(view, case[2], grid, 34, 1.0, _parts_for(view, case[2]))
			if result[&"arrangement"] != BoardLayout.STACKED:
				continue
			var board: Rect2 = result[&"rects"][&"board"]
			assert_true(absf(board.get_center().x - view.x / 2.0) <= 1.0, "%s %s: the board is centred (%s)" % [case[0], str(grid), str(board)])


## THE HEADER LINES (owner 2026-12-03): stacked, the level line, the count
## and combo lines and the help sentence are each centred on the view's
## middle, as the gauge, the board and the control row are, so the screen
## has one axis; mirrored() keeps them there.
func test_header_lines_are_centred_on_the_view() -> void:
	var checked: int = 0
	for case: Array in _cases():
		for grid: Vector2i in GRIDS:
			var view: Vector2 = case[1]
			if _check_header_centred(BoardLayout.plan(view, case[2], grid, 34, 1.0, _parts_for(view, case[2])), view, "%s %s" % [case[0], str(grid)]):
				checked += 1
	assert_true(checked > 0, "some stacked plans were checked")


## A count line wider than the board (levels 16-37 at 960x540) is centred
## like every other line and moves none of them; every size stays as
## measured.
func test_wide_count_line_moves_no_other_line() -> void:
	# 3x3 at 1280x720: both arrangements reach the cell cap, so it is stacked.
	var view: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = PARTS_LANDSCAPE.duplicate()
	var narrow: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(3, 3), 1, 1.0, parts)
	parts[&"count_line"] = Vector2(700, 48)
	var wide: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(3, 3), 1, 1.0, parts)
	assert_eq(wide[&"arrangement"], BoardLayout.STACKED, "1280x720 3x3 stays stacked")
	assert_true(_check_header_centred(wide, view, "wide count line"), "the plan was checked")
	var rects: Dictionary = wide[&"rects"]
	var count: Rect2 = rects[&"count_line"]
	assert_true(count.position.x < (rects[&"board"] as Rect2).position.x, "the count line is wider than the board (%s)" % str(count))
	for id: StringName in BoardLayout.HEADER_LINES:
		if (narrow[&"rects"] as Dictionary).has(id) and id != &"count_line":
			var before: Rect2 = (narrow[&"rects"] as Dictionary)[id]
			var after: Rect2 = rects[id]
			assert_eq(before.size, after.size, "%s keeps its size" % id)
			assert_near(after.position.x, before.position.x, "%s keeps its place" % id, 0.5)


## Checks one plan's header lines; false when it is not a stacked plan with
## help. Each line outside the corner row is centred on the view's middle
## and stays so mirrored; none leaves the view.
func _check_header_centred(result: Dictionary, view: Vector2, where: String) -> bool:
	if result[&"arrangement"] != BoardLayout.STACKED:
		return false
	var rects: Dictionary = result[&"rects"]
	if not rects.has(&"help"):
		return false
	var mirrored: Dictionary = BoardLayout.mirrored(result, view.x)
	for id: StringName in BoardLayout.HEADER_LINES:
		if not rects.has(id) or _in_corner_row(rects, id):
			continue
		var r: Rect2 = rects[id]
		assert_near(r.get_center().x, view.x * 0.5, "%s: %s is centred on the view (%s)" % [where, id, str(r)], 0.5)
		assert_true(r.position.x >= -0.5 and r.end.x <= view.x + 0.5, "%s: %s stays in the view (%s)" % [where, id, str(r)])
		assert_near((mirrored[&"rects"][id] as Rect2).get_center().x, view.x * 0.5, "%s: %s stays centred right to left" % [where, id], 0.5)
	assert_near((rects[&"board"] as Rect2).get_center().x, view.x * 0.5, "%s: the board shares the axis" % where, 1.0)
	return true


## Whether the line `id` sits in the corner row (level_line_in_corners or
## combo_in_corners taken, and the line fit there: a step is listed when
## tried, even when the line was too wide to join the row).
static func _in_corner_row(rects: Dictionary, id: StringName) -> bool:
	return (id == &"level_line" or id == &"combo_line") and rects.has(&"levels") \
		and (rects[id] as Rect2).position.y < (rects[&"levels"] as Rect2).end.y


## A small board at 1280x720 (level 1's 3x3): the header lines are narrower
## than the board and the help sentence's box is wider; each is centred on
## the board's own axis, so none hangs off one of its edges.
func test_small_board_keeps_the_lines_on_its_axis() -> void:
	var view: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = PARTS_COMPACT.duplicate()
	parts[&"level_line"] = Vector2(200, 30)
	parts[&"count_line"] = Vector2(220, 30)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(3, 3), 1, 1.0, parts)
	assert_eq(result[&"arrangement"], BoardLayout.STACKED, "1280x720 3x3 is stacked")
	var rects: Dictionary = result[&"rects"]
	var board: Rect2 = rects[&"board"]
	assert_true((rects[&"help"] as Rect2).size.x > board.size.x, "the help box is wider than the board (%s, %s)" % [str(rects[&"help"]), str(board)])
	for id: StringName in [&"level_line", &"count_line", &"help"]:
		if rects.has(id):
			assert_near((rects[id] as Rect2).get_center().x, board.get_center().x, "%s sits on the board's axis" % id, 0.5)
	assert_true(_check_header_centred(result, view, "1280x720 3x3"), "the plan was checked")


## ONE GAP IN THE ROW: the rewind control's two buttons, the row's buttons
## and Pulse (landscape stacked) all stand the same gap apart.
func test_control_row_has_one_gap() -> void:
	assert_eq(RewindControl.BUTTON_GAP, Hud.ROW_GAP, "the rewind control's buttons stand the row's gap apart")
	assert_eq(BoardLayout.ROW_PULSE_GAP, Hud.ROW_GAP, "Pulse stands the row's gap from the row")
	for size: Vector2 in [Vector2(1280, 720), Vector2(960, 540), Vector2(1024, 768)]:
		var view: Vector2 = _view(size, UiStyle.FORM_LANDSCAPE)
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 34, 1.0, PARTS_COMPACT.duplicate())
		if result[&"arrangement"] != BoardLayout.STACKED:
			continue
		var rects: Dictionary = result[&"rects"]
		var row: Rect2 = rects[&"row"]
		var pulse: Rect2 = rects[&"pulse"]
		assert_near(pulse.position.x - row.end.x, float(Hud.ROW_GAP), "%s: Pulse is the row's gap from the row" % str(size), 0.5)
		assert_near((row.position.x + pulse.end.x) * 0.5, view.x * 0.5, "%s: the row and Pulse are centred together" % str(size), 0.5)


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
				var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, grid, 40, 1.0, parts)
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
		var result: Dictionary = BoardLayout.plan(land, UiStyle.FORM_LANDSCAPE, Vector2i(8, 8), 34, 1.0, parts)
		if result[&"arrangement"] == BoardLayout.STACKED:
			assert_true(_is_prefix(result[&"steps"], _without_rescue(BoardLayout.STACKED_STEPS)), "1280x720 help %d: %s" % [help_h, str(result[&"steps"])])
	# The key line is the first to go.
	var parts_k: Dictionary = PARTS_COMPACT.duplicate()
	var near: Dictionary = BoardLayout.plan(_view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE, Vector2i(5, 6), 25, 1.0, parts_k)
	if not (near[&"steps"] as Array).is_empty():
		assert_eq((near[&"steps"] as Array)[0], &"key_line")


func test_give_way_order_wings() -> void:
	# Ruling F6: the sideways view itself (content_base_size() gives it its
	# own size in Task 17).
	var view: Vector2 = Vector2(752, 290)
	var seen: Dictionary = {}
	# A level line with no tight size never takes level_one_line: the
	# sideways phone's steps are the others, in order.
	var plain_steps: Array = BoardLayout.WINGS_STEPS.filter(func(s: StringName) -> bool: return s != &"level_one_line")
	for left_h: int in range(200, 500, 10):
		var parts: Dictionary = PARTS_COMPACT.duplicate()
		parts[&"tray_types"] = 3
		parts[&"wing_left"] = Vector2(180, left_h + 56)
		parts[&"combo_line"] = Vector2(160, 30)
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 34, 1.0, parts)
		assert_eq(result[&"arrangement"], BoardLayout.WINGS, "sideways is always wings")
		assert_true(_is_prefix(result[&"steps"], plain_steps), "wing %d: %s" % [left_h, str(result[&"steps"])])
		for s: StringName in result[&"steps"]:
			seen[s] = true
		var wing: Rect2 = result[&"rects"][&"wing_left"]
		assert_true(wing.size.y <= view.y - 16.0 + 0.5, "wing %d: inside the height (%s)" % [left_h, str(wing)])
	assert_eq(seen.size(), plain_steps.size(), "every wings step but level_one_line is reached (%s)" % str(seen.keys()))
	# The same with the measured items (Task 14) on a 3-type tray: each step
	# is taken only while a wing is still too tall.
	var measured: Dictionary = {}
	for help_lines: int in range(1, 12):
		for count_h: int in range(20, 260, 12):
			var base: Dictionary = PARTS_COMPACT.duplicate()
			base[&"combo_line"] = Vector2(160, 30)
			var parts: Dictionary = _wing_inputs(base, 3, help_lines)
			(parts[&"wing_left_items"] as Array)[2] = [&"count_line", Vector2(186, count_h)]
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 34, 1.0, parts)
			var steps: Array = result[&"steps"]
			var where: String = "help %d lines, count %d" % [help_lines, count_h]
			assert_true(_is_prefix(steps, plain_steps), "%s: %s" % [where, str(steps)])
			var wing: Rect2 = result[&"rects"][&"wing_left"]
			assert_true(wing.size.y <= view.y - 16.0 + 0.5, "%s: inside the height (%s)" % [where, str(wing)])
			if steps.has(&"tray_44"):
				var tray: Rect2 = result[&"wing_parts"][&"tray"]
				assert_eq(tray.size.y, 44.0 * 2.0 + 8.0, "%s: three tiles, two lines of 44" % where)
			for step: StringName in steps:
				measured[step] = true
	assert_eq(measured.size(), plain_steps.size(), "measured: every wings step but level_one_line is reached (%s)" % str(measured.keys()))


## The level line on two lines (landscape wings, owner 2026-12-03): a level
## line measured with a tight (one-line) size keeps its two lines while the
## wing fits and gives the second line back first, before the help sentence.
func test_wing_level_line_gives_its_second_line_back_first() -> void:
	var view: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var w: float = float(BoardLayout.WING_W)
	var seen: Dictionary = {}
	for count_h: int in range(20, 400, 6):
		var parts: Dictionary = _wing_inputs(PARTS_COMPACT, 4)
		var items: Array = parts[&"wing_left_items"] as Array
		items[1] = [&"level_line", Vector2(w, 50), Vector2(w, 24)]
		items[2] = [&"count_line", Vector2(w, count_h)]
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, parts)
		assert_eq(result[&"arrangement"], BoardLayout.WINGS)
		var steps: Array = result[&"steps"]
		var where: String = "count %d" % count_h
		assert_true(_is_prefix(steps, BoardLayout.WINGS_STEPS), "%s: the wings' order with level_one_line first (%s)" % [where, str(steps)])
		var line: Rect2 = result[&"wing_parts"][&"level_line"]
		assert_eq(line.size.y, 24.0 if steps.has(&"level_one_line") else 50.0, "%s: the level line's height follows the step" % where)
		var wing: Rect2 = result[&"rects"][&"wing_left"]
		assert_true(wing.size.y <= view.y - 2.0 * float(BoardLayout.EDGE) + 0.5, "%s: the wing inside the height (%s)" % [where, str(wing)])
		seen[steps.size()] = true
		# The same wing with a one-line level line never names the step.
		items[1] = [&"level_line", Vector2(w, 24)]
		var plain: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, parts)
		assert_false((plain[&"steps"] as Array).has(&"level_one_line"), "%s: no tight size, no step" % where)
	assert_true(seen.has(0) and seen.has(1) and seen.has(2), "the sweep saw two lines kept, one line, and the help giving way after it (%s)" % str(seen.keys()))


## wings_spare(): the width a wings plan leaves free beside the board with
## its margin; a wing that grows by it keeps the cell, one px more loses it
## when the width sets the cell.
func test_wings_spare() -> void:
	var view: Vector2 = _view(Vector2(1024, 768), UiStyle.FORM_LANDSCAPE)
	var parts: Dictionary = _wing_inputs(PARTS_LANDSCAPE, 4)
	var least: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 48, 1.0, parts)
	assert_eq(least[&"arrangement"], BoardLayout.WINGS)
	var spare: float = BoardLayout.wings_spare(least)
	assert_true(spare >= 0.0 and spare < float(least[&"cell"]) * 10.9, "a spare of %.0f" % spare)
	var w: float = float(BoardLayout.WING_W)
	for grow: float in [spare, spare + float(least[&"cell"]) * 0.5 + 12.0]:
		var wider: Dictionary = parts.duplicate(true)
		wider[&"wing_left"] = Vector2(w + grow, 1)
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, Vector2i(10, 10), 48, 1.0, wider)
		if grow == spare:
			assert_eq(result[&"arrangement"], BoardLayout.WINGS)
			assert_eq(result[&"cell"], least[&"cell"], "a wing wider by the spare keeps the cell")
			var board: Rect2 = result[&"rects"][&"board"]
			var m: float = float(result[&"margin"])
			assert_true(board.position.x - m >= (result[&"rects"][&"wing_left"] as Rect2).end.x - 0.5, "and the board with its margin stays clear of it")
		elif float(least[&"cell"]) < BoardLayout.MAX_CELL:
			assert_true(result[&"arrangement"] != BoardLayout.WINGS or float(result[&"cell"]) < float(least[&"cell"]), "wider than the spare costs the board")
	assert_eq(BoardLayout.wings_spare({&"arrangement": BoardLayout.STACKED}), 0.0, "a stacked plan has none")


func test_upright_rows() -> void:
	var view: Vector2 = _view(Vector2(320, 540), UiStyle.FORM_UPRIGHT)
	assert_eq(view, Vector2(320, 540))
	var edge: float = float(BoardLayout.EDGE_UPRIGHT)
	for types: int in [1, 2, 3, 4, 5]:
		var parts: Dictionary = PARTS_UPRIGHT.duplicate()
		parts[&"tray"] = Vector2(76 * types + 12 * (types - 1), 56)
		parts[&"tray_bare"] = Vector2(56 * types + 12 * (types - 1), 56)
		parts[&"tray_types"] = types
		var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 34, 1.0, parts)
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
	var big: Dictionary = BoardLayout.plan(tablet, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 34, 1.0, PARTS_UPRIGHT)
	assert_true((big[&"rects"][&"pulse"] as Rect2).size.x <= BoardLayout.TABLET_PULSE_MAX, "768x1024: Pulse at most 220 wide")


func test_spare_height() -> void:
	# 360x712 had room to spare with the mock's parts; with the measured
	# header (Task 9) it gives way, so the case is a taller phone of the
	# same width.
	var view: Vector2 = _view(Vector2(360, 800), UiStyle.FORM_UPRIGHT)
	assert_eq(view, Vector2(360, 800))
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 22, 1.0, PARTS_UPRIGHT)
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
			for level: int in [1, 40, 57]:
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
		var a: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, grid, 16, 1.0, without)
		var b: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, grid, 16, 1.0, zero)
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
	var roomy: Dictionary = BoardLayout.plan(_view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE, Vector2i(3, 3), 16, 1.0, PARTS_LANDSCAPE)
	assert_true(roomy[&"rects"].has(&"key_line"), "1280x720 3x3 shows the key line")


func test_mirrored() -> void:
	var view: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 34, 1.0, PARTS_UPRIGHT)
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
	assert_eq(BoardLayout.WINGS_STEPS, [&"level_one_line", &"help_one_line", &"tray_44", &"combo_icons", &"gaps", &"wing_scroll"] as Array[StringName])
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
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 57, 0.8, parts)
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
	var result: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 40, 2.0, parts)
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
	var plain: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 40, 1.0, parts)
	parts[&"row_alone"] = Vector2(700, 44)
	var result: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 40, 1.0, parts)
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
			var level: int = 27 if grid.x >= 10 else 14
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
			var r: Dictionary = BoardLayout.plan(v, form, Vector2i(8, 8), 34, 1.0, parts_l)
			assert_false((r[&"steps"] as Array).has(&"board_margins"), "%s help %d: no board_margins" % [form, help_h])
			assert_near(float(r[&"margin"]), BoardLayout.margin(v, form, float(r[&"cell"])), "%s help %d: the form's margin" % [form, help_h], 0.01)


# --- RESCUE (amendment 2026-12-01) ------------------------------------------

## 360x664 level 57 and 375x635 level 55 as the HUD measured them before the
## rescue (page-scroll/measure.md), with the two rescue parts: the tray
## beside Pulse (4 x 53 + 3 x 8) and the count line with the gain under the
## score (two lines instead of three).
const PARTS_360_L25: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(223, 24), &"count_line": Vector2(311, 87),
	&"count_line_gain_under": Vector2(300, 66), &"combo_line": Vector2(141, 18),
	&"help": Vector2(340, 38), &"help_one": Vector2(340, 19), &"gauge": Vector2(1, 18),
	&"row_upright": Vector2(257, 44), &"pulse_least": Vector2(90, 44), &"pulse": Vector2(90, 44),
	&"tray": Vector2(248, 66), &"tray_beside": Vector2(236, 63), &"key_line": Vector2(336, 42),
}
const PARTS_375_L23: Dictionary = {
	&"corners": Vector2(61, 44), &"level_line": Vector2(193, 24), &"count_line": Vector2(345, 66),
	&"count_line_gain_under": Vector2(300, 66), &"combo_line": Vector2(355, 36),
	&"help": Vector2(355, 38), &"help_one": Vector2(355, 19), &"gauge": Vector2(1, 18),
	&"row_upright": Vector2(257, 44), &"pulse_least": Vector2(90, 44), &"pulse": Vector2(90, 44),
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


## 360x664 level 57: today a page scroll at 27 px; the rescue ends it with
## the tray beside Pulse, the gain under the score, the tight lines and the
## combo goals in the corner row, the cell still at its width limit.
func test_rescue_ends_the_scroll_at_360x664_level_25() -> void:
	var view: Vector2 = _view(Vector2(360, 664), UiStyle.FORM_UPRIGHT)
	var before: Dictionary = BoardLayout._stacked(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 12), 57, 1.0, PARTS_360_L25, false)
	assert_true((before[&"steps"] as Array).has(&"page_scroll"), "without the rescue the page scrolls (%s)" % str(before[&"steps"]))
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 12), 57, 1.0, PARTS_360_L25)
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


## 375x635 level 55: the cell gives way under the 28 px floor (cell_to_least)
## once the other steps are not enough; the gauge is slim and the top and
## bottom edges 8.
func test_rescue_gives_the_cell_to_24_on_late_levels_only() -> void:
	var view: Vector2 = _view(Vector2(375, 635), UiStyle.FORM_UPRIGHT)
	var parts: Dictionary = PARTS_375_L23.duplicate()
	parts[&"tray_beside"] = Vector2(248, 66)
	var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 10), 55, 1.0, parts)
	var steps: Array = result[&"steps"] as Array
	assert_false(steps.has(&"page_scroll"), "no page scroll (%s)" % str(steps))
	assert_true(steps.has(&"cell_to_least") and steps.has(&"gauge_thin"), "%s" % str(steps))
	var cell: float = float(result[&"cell"])
	assert_true(cell >= BoardLayout.CELL_MIN and cell < 28.0, "a cell under the 28 floor, never under 24 (%.0f)" % cell)
	var rects: Dictionary = result[&"rects"]
	assert_near((rects[&"levels"] as Rect2).position.y, 8.0, "the top edge 8", 0.01)
	assert_near((rects[&"gauge"] as Rect2).size.y, 10.0, "the slim gauge", 0.01)
	assert_near((rects[&"levels"] as Rect2).position.x, 10.0, "the sides keep 10", 0.01)
	# An early level never takes cell_to_least: the same parts at level 30.
	var early: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(12, 10), 39, 1.0, parts)
	assert_false((early[&"steps"] as Array).has(&"cell_to_least"), "level 39: %s" % str(early[&"steps"]))
	assert_true((early[&"steps"] as Array).has(&"page_scroll"), "level 39 still scrolls, with no rescue step (%s)" % str(early[&"steps"]))
	for s: StringName in BoardLayout.RESCUE_STEPS:
		assert_false((early[&"steps"] as Array).has(s), "level 39: no %s once the page scrolls" % s)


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
				for level: int in [22, 40, 57]:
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


# --- NO PULSE (first world design Part H, 2026-12-17) ----------------------

## `parts` with Pulse left out (a level with no countdown: HudReveal's
## PulseButton is a data row): no &"pulse", and none of the parts the HUD
## measures only while Pulse shows (pulse_least, wing_pulse, tray_beside,
## row_alone).
func _without_pulse(parts: Dictionary) -> Dictionary:
	var out: Dictionary = parts.duplicate(true)
	for id: StringName in [&"pulse", &"pulse_least", &"wing_pulse", &"tray_beside", &"row_alone"]:
		out.erase(id)
	return out


## The control lines of a stacked plan (&"row", &"row_2", &"row_3"), grouped
## by line (their vertical centre): line centre y -> [least x, greatest end x].
static func _control_lines(rects: Dictionary) -> Dictionary:
	var lines: Dictionary = {}
	for id: StringName in [&"row", &"row_2", &"row_3"]:
		if not rects.has(id):
			continue
		var r: Rect2 = rects[id]
		var key: int = roundi(r.get_center().y)
		var span: Vector2 = lines.get(key, Vector2(INF, -INF))
		lines[key] = Vector2(minf(span.x, r.position.x), maxf(span.y, r.end.x))
	return lines


## Each control line of `result` is centred on the view's axis.
func _check_lines_centred(result: Dictionary, view: Vector2, where: String) -> void:
	var lines: Dictionary = _control_lines(result[&"rects"] as Dictionary)
	assert_false(lines.is_empty(), "%s: control lines" % where)
	for key: Variant in lines:
		var span: Vector2 = lines[key]
		assert_near((span.x + span.y) * 0.5, view.x * 0.5, "%s: the line at y %d is centred (%.1f-%.1f)" % [where, int(key), span.x, span.y], 0.5)


## NO PULSE, landscape stacked: no Pulse rect and no room kept for it (the
## line is the row's own height, never TRAY_TILE for Pulse); the control row
## (the tray and the round buttons, measured at the whole inner width) is
## centred on the view's axis at the bottom; every rect inside the view and
## apart, mirrored too; the board is never smaller than with Pulse. A
## row_alone part is ignored without Pulse (it is Pulse's give-way).
func test_plan_without_pulse_landscape() -> void:
	var stacked_seen: int = 0
	for size: Vector2 in LANDSCAPE_SIZES:
		var view: Vector2 = _view(size, UiStyle.FORM_LANDSCAPE)
		var base: Dictionary = _parts_for(view, UiStyle.FORM_LANDSCAPE)
		for grid: Vector2i in GRIDS:
			var where: String = "%s %s no Pulse" % [str(size), str(grid)]
			var with_pulse: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, grid, 22, 1.0, base)
			var result: Dictionary = BoardLayout.plan(view, UiStyle.FORM_LANDSCAPE, grid, 22, 1.0, _without_pulse(base))
			var rects: Dictionary = result[&"rects"]
			_check_rects(result, view, where)
			_check_rects(BoardLayout.mirrored(result, view.x), view, where + " mirrored")
			assert_false(rects.has(&"pulse"), "%s: no Pulse rect" % where)
			assert_true(float(result[&"cell"]) >= float(with_pulse[&"cell"]), "%s: the board is never smaller than with Pulse (%.0f, %.0f)" % [where, float(result[&"cell"]), float(with_pulse[&"cell"])])
			if result[&"arrangement"] != BoardLayout.STACKED:
				continue
			stacked_seen += 1
			var row: Rect2 = rects[&"row"]
			var want: Vector2 = base[&"row"]
			assert_near(row.get_center().x, view.x * 0.5, "%s: the row is centred (%s)" % [where, str(row)], 0.5)
			assert_eq(row.size, want, "%s: the row has its measured size" % where)
			assert_eq(StringName(result[&"row_holds"][&"row"]), &"all", "%s: the row holds everything" % where)
			if not (result[&"steps"] as Array).has(&"page_scroll"):
				var bottom: float = (rects[&"key_line"] as Rect2).end.y if rects.has(&"key_line") else row.end.y
				assert_near(bottom, view.y - float(BoardLayout.EDGE), "%s: the row (and key line) at the bottom edge" % where, 0.5)
	assert_true(stacked_seen > 0, "the sweep saw stacked plans (%d)" % stacked_seen)
	# The line is as tall as the row alone: a short row leaves no Pulse-high line.
	var view_c: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var short: Dictionary = _without_pulse(PARTS_COMPACT)
	short[&"row"] = Vector2(400, 44)
	short.erase(&"key_line")
	var flat: Dictionary = BoardLayout._stacked(view_c, UiStyle.FORM_LANDSCAPE, Vector2i(5, 5), 22, 1.0, short)
	assert_near((flat[&"rects"][&"row"] as Rect2).end.y, view_c.y - float(BoardLayout.EDGE), "a 44 px row ends at the bottom edge", 0.5)
	var h: Vector2 = BoardLayout._stack_heights(view_c, UiStyle.FORM_LANDSCAPE, 1.0, short, {}, {&"key_line": true, &"tight": false, &"level_in_corners": false, &"help_one": false})
	assert_near(h.y, float(BoardLayout.EDGE + BoardLayout.ROW_GAP) + 44.0, "the bottom is the edge, the row gap and the 44 px row (no 56 px Pulse line)", 0.01)
	# row_alone is Pulse's give-way: without Pulse the row keeps its line.
	var phone: Dictionary = _without_pulse(PARTS_COMPACT)
	phone[&"row"] = Vector2(480, 44)
	phone[&"row_alone"] = Vector2(480, 180)
	var alone: Dictionary = BoardLayout._stacked(Vector2(568, 270), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 40, 2.0, phone)
	assert_eq((alone[&"rects"][&"row"] as Rect2).size, Vector2(480, 44), "sideways without Pulse: the row keeps its own size, no row_alone line")
	assert_false((alone[&"rects"] as Dictionary).has(&"pulse"), "and no Pulse under it")


## NO PULSE, upright: the tray and the button group share the bottom line,
## centred together, while they fit side by side; else the tray drops its
## words (tray_words), then takes its own line above the buttons (tray_row),
## each line centred. Never a Pulse rect or the rescue tray_beside_pulse;
## every rect inside the view and apart at every C.4 upright size.
func test_plan_without_pulse_upright() -> void:
	var view: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	var edge: float = float(BoardLayout.EDGE_UPRIGHT)
	# One line: 120 + 200 and a gap fit the 370 px inner width.
	var parts: Dictionary = _without_pulse(PARTS_UPRIGHT)
	parts[&"row_upright"] = Vector2(200, 44)
	var one: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 22, 1.0, parts)
	var rects: Dictionary = one[&"rects"]
	var holds: Dictionary = one[&"row_holds"]
	assert_false(rects.has(&"pulse"), "no Pulse rect")
	assert_false(rects.has(&"row_3"), "two parts on one line")
	assert_eq(StringName(holds[&"row"]), &"tray", "the tray leads the line")
	assert_eq(StringName(holds[&"row_2"]), &"buttons", "the buttons follow it")
	var tray: Rect2 = rects[&"row"]
	var buttons: Rect2 = rects[&"row_2"]
	assert_near(tray.get_center().y, buttons.get_center().y, "the tray and the buttons share the line", 0.5)
	assert_true(buttons.position.x >= tray.end.x + 6.0 - 0.01, "a gap between them (%s, %s)" % [str(tray), str(buttons)])
	assert_near((tray.position.x + buttons.end.x) * 0.5, view.x * 0.5, "the line is centred", 0.5)
	assert_near(maxf(tray.end.y, buttons.end.y), view.y - edge, "the line touches the bottom edge", 0.5)
	assert_eq(tray.size, Vector2(120, 66), "the tray keeps its words")
	assert_false((one[&"steps"] as Array).has(&"tray_words") or (one[&"steps"] as Array).has(&"tray_row"), "no row step (%s)" % str(one[&"steps"]))
	# The words go first: 250 + 150 does not fit, the bare 200 + 150 does.
	parts[&"tray"] = Vector2(250, 66)
	parts[&"tray_bare"] = Vector2(200, 56)
	parts[&"row_upright"] = Vector2(150, 44)
	var bare: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 22, 1.0, parts)
	var bare_steps: Array = bare[&"steps"] as Array
	assert_true(bare_steps.has(&"tray_words") and not bare_steps.has(&"tray_row"), "the tray drops its words and keeps the line (%s)" % str(bare_steps))
	assert_eq((bare[&"rects"][&"row"] as Rect2).size, Vector2(200, 56), "the bare tray")
	_check_lines_centred(bare, view, "words dropped")
	# Its own line: the bare 240 + 200 still do not fit.
	parts[&"tray_bare"] = Vector2(240, 56)
	parts[&"row_upright"] = Vector2(200, 44)
	var own: Dictionary = BoardLayout.plan(view, UiStyle.FORM_UPRIGHT, Vector2i(5, 5), 22, 1.0, parts)
	var own_steps: Array = own[&"steps"] as Array
	assert_true(own_steps.has(&"tray_words") and own_steps.has(&"tray_row") and own_steps.find(&"tray_words") < own_steps.find(&"tray_row"), "words, then a row (%s)" % str(own_steps))
	var own_rects: Dictionary = own[&"rects"]
	var own_holds: Dictionary = own[&"row_holds"]
	assert_eq(StringName(own_holds[&"row"]), &"buttons", "the buttons on the bottom line")
	assert_eq(StringName(own_holds[&"row_2"]), &"tray", "the tray on the line above")
	assert_true((own_rects[&"row_2"] as Rect2).end.y <= (own_rects[&"row"] as Rect2).position.y + 0.01, "the tray above the buttons")
	_check_lines_centred(own, view, "tray row")
	# Every C.4 upright size, the fixtures of the rescue too.
	for size: Vector2 in UPRIGHT_SIZES:
		var v: Vector2 = _view(size, UiStyle.FORM_UPRIGHT)
		for fixture: Dictionary in [PARTS_UPRIGHT, PARTS_360_L25, PARTS_375_L23]:
			for grid: Vector2i in GRIDS:
				for level: int in [22, 40, 57]:
					var where: String = "%s %s L%d no Pulse" % [str(size), str(grid), level]
					var result: Dictionary = BoardLayout.plan(v, UiStyle.FORM_UPRIGHT, grid, level, 1.0, _without_pulse(fixture))
					_check_rects(result, v, where)
					_check_rects(BoardLayout.mirrored(result, v.x), v, where + " mirrored")
					assert_false((result[&"rects"] as Dictionary).has(&"pulse"), "%s: no Pulse rect" % where)
					assert_false((result[&"steps"] as Array).has(&"tray_beside_pulse"), "%s: no tray beside Pulse (%s)" % [where, str(result[&"steps"])])
					_check_lines_centred(result, v, where)


## NO PULSE, wings: leaving Pulse out must not drop the measured right wing
## (it is planned from its button block, not from wing_right's size alone):
## the wing is the view's height less two edges, Settings and the flag at
## its top, the button block across the wing at its bottom where Pulse would
## stand; no Pulse rect; every wing part inside its wing, apart from the
## others and from the board, mirrored too; the same cell as with Pulse. A
## block taller than the wing scrolls and ends the page.
func test_plan_without_pulse_wings() -> void:
	var cases: Array = [
		[_view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57],
		[_view(Vector2(1024, 600), UiStyle.FORM_LANDSCAPE), UiStyle.FORM_LANDSCAPE, Vector2i(12, 10), 55],
		[Vector2(752, 290), UiStyle.FORM_SIDEWAYS, Vector2i(5, 5), 34],
		[Vector2(568, 270), UiStyle.FORM_SIDEWAYS, Vector2i(3, 3), 1],
		[Vector2(844, 390), UiStyle.FORM_SIDEWAYS, Vector2i(8, 8), 45],
	]
	for case: Array in cases:
		var view: Vector2 = case[0]
		var form: StringName = case[1]
		var grid: Vector2i = case[2]
		var where: String = "%s %s %s no Pulse" % [form, str(view), str(grid)]
		var edge: float = float(BoardLayout.EDGE_SIDEWAYS if form == UiStyle.FORM_SIDEWAYS else BoardLayout.EDGE)
		var with_pulse: Dictionary = BoardLayout.plan(view, form, grid, int(case[3]), 1.0, _wing_inputs(PARTS_COMPACT, 4))
		var result: Dictionary = BoardLayout.plan(view, form, grid, int(case[3]), 1.0, _without_pulse(_wing_inputs(PARTS_COMPACT, 4)))
		assert_eq(result[&"arrangement"], BoardLayout.WINGS, "%s: wings" % where)
		assert_eq(float(result[&"cell"]), float(with_pulse[&"cell"]), "%s: the cell is the one with Pulse" % where)
		for flip: bool in [false, true]:
			var plan: Dictionary = BoardLayout.mirrored(result, view.x) if flip else result
			var at: String = where + (" mirrored" if flip else "")
			var rects: Dictionary = plan[&"rects"]
			var wing_parts: Dictionary = plan[&"wing_parts"]
			assert_true(rects.has(&"wing_right"), "%s: the right wing is there" % at)
			assert_false(rects.has(&"pulse") or wing_parts.has(&"pulse"), "%s: no Pulse rect" % at)
			var left: Rect2 = rects[&"wing_left"]
			var right: Rect2 = rects[&"wing_right"]
			var board: Rect2 = rects[&"board"]
			assert_near(right.size.y, view.y - 2.0 * edge, "%s: the right wing is the view less two edges" % at, 0.5)
			# A wing that scrolls holds its parts down to its page.
			var pages: Dictionary = plan[&"wing_pages"]
			left.size.y = maxf(left.size.y, float(pages.get(&"wing_left", 0.0)))
			right.size.y = maxf(right.size.y, float(pages.get(&"wing_right", 0.0)))
			for id: StringName in [&"levels", &"level_line", &"count_line", &"gauge", &"help", &"tray"]:
				assert_true(wing_parts.has(id) and left.grow(0.5).encloses(wing_parts[id] as Rect2), "%s: %s in the left wing" % [at, id])
			for id: StringName in [&"settings", &"flag", &"row"]:
				assert_true(wing_parts.has(id) and right.grow(0.5).encloses(wing_parts[id] as Rect2), "%s: %s in the right wing" % [at, id])
			var row: Rect2 = wing_parts[&"row"]
			assert_near(row.end.y, right.end.y, "%s: the button block at the wing's bottom" % at, 0.5)
			assert_near(row.get_center().x, right.get_center().x, "%s: the block centred in its wing (%s in %s)" % [at, str(row), str(right)], 0.5)
			assert_true(row.position.y >= (wing_parts[&"settings"] as Rect2).end.y, "%s: the block under Settings" % at)
			var ids: Array = wing_parts.keys()
			for i: int in ids.size():
				var a: Rect2 = wing_parts[ids[i]]
				assert_false(a.grow(-0.5).intersects(board), "%s: %s apart from the board" % [at, ids[i]])
				for j: int in range(i + 1, ids.size()):
					assert_false(a.grow(-0.5).intersects((wing_parts[ids[j]] as Rect2).grow(-0.5)), "%s: %s and %s apart" % [at, ids[i], ids[j]])
	# A block taller than the wing: the wing scrolls and the block ends its page.
	var tall: Dictionary = _without_pulse(_wing_inputs(PARTS_COMPACT, 4))
	tall[&"wing_row"] = Vector2(186, 600)
	var view_c: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	var scrolled: Dictionary = BoardLayout.plan(view_c, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, tall)
	assert_true((scrolled[&"steps"] as Array).has(&"wing_scroll"), "a tall block: the wing scrolls (%s)" % str(scrolled[&"steps"]))
	var page: float = float((scrolled[&"wing_pages"] as Dictionary).get(&"wing_right", 0.0))
	var wing: Rect2 = scrolled[&"rects"][&"wing_right"]
	assert_true(page > wing.size.y, "its page (%.0f) is taller than the wing" % page)
	assert_near((scrolled[&"wing_parts"][&"row"] as Rect2).end.y, wing.position.y + page, "the block at the end of the page", 0.5)
	# Without Pulse the right wing needs Pulse's height and a gap less.
	var fits: Dictionary = _without_pulse(_wing_inputs(PARTS_COMPACT, 4))
	fits[&"wing_row"] = Vector2(186, view_c.y - 2.0 * float(BoardLayout.EDGE) - BoardLayout.round_size(1.0) - float(BoardLayout.GAP))
	var no_scroll: Dictionary = BoardLayout.plan(view_c, UiStyle.FORM_LANDSCAPE, Vector2i(12, 12), 57, 1.0, fits)
	assert_false((no_scroll[&"wing_pages"] as Dictionary).has(&"wing_right"), "a block that fills the wing without Pulse does not scroll (%s)" % str(no_scroll[&"steps"]))
