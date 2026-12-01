extends "res://tests/test_base.gd"
## Where the hint chip goes (HintOverlay.choose_chip_rect(), spec 15.17): next
## to the target when that is free, never over a piece when any free spot
## exists, always inside the area, and the least covering spot when nothing
## is free; predicted path cells (clues) are avoided too, but weigh less
## than a piece. Pure geometry: no overlay is made.

const HintOverlay := preload("res://src/ui/hint_overlay.gd")

const CELL: float = 60.0
const GRID: Rect2 = Rect2(0.0, 0.0, 600.0, 600.0)
const CHIP: Vector2 = Vector2(300.0, 60.0)


func _cell(x: int, y: int) -> Rect2:
	return Rect2(Vector2(x, y) * CELL, Vector2(CELL, CELL))


func _covers_any(rect: Rect2, rects: Array[Rect2]) -> bool:
	for other: Rect2 in rects:
		if rect.intersection(other).get_area() > 0.0:
			return true
	return false


func test_free_spot_above_the_target_wins() -> void:
	var target: Rect2 = _cell(4, 5)
	var pieces: Array[Rect2] = []
	var rect: Rect2 = HintOverlay.choose_chip_rect(CHIP, GRID, GRID, target, pieces, [target] as Array[Rect2], 6.0)
	assert_near(rect.end.y, target.position.y - 6.0, "it sits just above the hinted cell", 0.5)
	assert_near(rect.get_center().x, target.get_center().x, "centred on it", 0.5)


func test_hint_next_to_a_top_row_source_does_not_cover_it() -> void:
	# The case that used to happen: a source on the top row, the hint right
	# under it, the chip at the top edge of the grid.
	var source: Rect2 = _cell(4, 0)
	var other_source: Rect2 = _cell(7, 0)
	var target: Rect2 = _cell(4, 1)
	var pieces: Array[Rect2] = [source, other_source]
	var marks: Array[Rect2] = [target, _cell(4, 2)]
	var rect: Rect2 = HintOverlay.choose_chip_rect(CHIP, GRID, GRID, target, pieces, marks, 6.0)
	assert_false(_covers_any(rect, pieces), "the chip covers no source (%s)" % str(rect))
	assert_false(_covers_any(rect, marks), "nor the hinted cell or its arrow")
	assert_true(GRID.encloses(rect), "and stays inside the area")


func test_no_target_uses_the_grid_edges() -> void:
	var pieces: Array[Rect2] = [_cell(0, 0)]
	var rect: Rect2 = HintOverlay.choose_chip_rect(CHIP, GRID, GRID, Rect2(), pieces, [] as Array[Rect2], 6.0)
	assert_near(rect.position.y, 6.0, "top edge first", 0.5)
	assert_false(_covers_any(rect, pieces))


func test_crowded_board_finds_the_one_free_gap() -> void:
	# Pieces on every cell but row 7.
	var pieces: Array[Rect2] = []
	for y: int in 10:
		if y == 7:
			continue
		for x: int in 10:
			pieces.append(_cell(x, y))
	var rect: Rect2 = HintOverlay.choose_chip_rect(CHIP, GRID, GRID, _cell(2, 2), pieces, [] as Array[Rect2], 6.0)
	assert_false(_covers_any(rect, pieces), "the chip lands in the free row (%s)" % str(rect))


func test_full_board_falls_back_to_least_cover_and_avoids_the_hint() -> void:
	var pieces: Array[Rect2] = []
	for y: int in 10:
		for x: int in 10:
			pieces.append(_cell(x, y))
	var target: Rect2 = _cell(5, 5)
	var rect: Rect2 = HintOverlay.choose_chip_rect(CHIP, GRID, GRID, target, pieces, [target] as Array[Rect2], 6.0)
	assert_true(GRID.encloses(rect), "inside the area")
	assert_false(_covers_any(rect, [target] as Array[Rect2]), "it still keeps off the hinted cell")


func test_area_beyond_the_grid_is_used() -> void:
	# Pieces fill the whole grid; the area has room above it.
	var pieces: Array[Rect2] = []
	for y: int in 10:
		for x: int in 10:
			pieces.append(_cell(x, y))
	var area: Rect2 = Rect2(-20.0, -90.0, 640.0, 710.0)
	var rect: Rect2 = HintOverlay.choose_chip_rect(CHIP, area, GRID, _cell(5, 0), pieces, [] as Array[Rect2], 6.0)
	assert_false(_covers_any(rect, pieces), "it goes above the grid (%s)" % str(rect))
	assert_true(area.encloses(rect))


func test_path_clues_are_avoided_when_a_free_spot_exists() -> void:
	# A predicted path runs down column 4; the spot above the target is on it.
	var target: Rect2 = _cell(4, 5)
	var clues: Array[Rect2] = []
	for y: int in 10:
		clues.append(_cell(4, y))
	var rect: Rect2 = HintOverlay.choose_chip_rect(Vector2(100.0, 50.0), GRID, GRID, target,
		[] as Array[Rect2], [target] as Array[Rect2], 6.0, clues)
	assert_false(_covers_any(rect, clues), "the chip keeps off the path line (%s)" % str(rect))


func test_a_piece_still_weighs_more_than_a_path_cell() -> void:
	# Only two spots: one over a piece, one over a path cell.
	var area: Rect2 = Rect2(0.0, 0.0, 120.0, 60.0)
	var piece: Rect2 = Rect2(0.0, 0.0, 60.0, 60.0)
	var clue: Rect2 = Rect2(60.0, 0.0, 60.0, 60.0)
	var rect: Rect2 = HintOverlay.choose_chip_rect(Vector2(60.0, 60.0), area, area, Rect2(),
		[piece] as Array[Rect2], [] as Array[Rect2], 0.0, [clue] as Array[Rect2])
	assert_false(_covers_any(rect, [piece] as Array[Rect2]), "it covers the path cell, not the piece (%s)" % str(rect))


# The chip's area on the board screen (GameBoard.chip_band(), spec 15.34
# draft): the band between the header parts above the board and the control
# parts below it, across the whole width inside `side`, never under a part.
func test_chip_band_is_between_the_parts_above_and_below_the_board() -> void:
	var GameBoard: GDScript = load("res://src/main/game_board.gd") as GDScript
	var rects: Dictionary = {
		&"levels": Rect2(16.0, 16.0, 44.0, 44.0),
		&"gauge": Rect2(100.0, 120.0, 160.0, 20.0),
		&"board": Rect2(100.0, 150.0, 160.0, 160.0),
		&"row_1": Rect2(16.0, 360.0, 300.0, 44.0),
		&"pulse": Rect2(250.0, 420.0, 94.0, 60.0),
	}
	var band: Rect2 = GameBoard.call(&"chip_band", rects, 360.0, 8.0, Rect2(90.0, 140.0, 180.0, 180.0))
	assert_eq(band, Rect2(8.0, 140.0, 344.0, 220.0), "from the gauge's bottom to the row's top, the width less the sides")
	for id: Variant in rects:
		if id != &"board":
			assert_false(band.intersects(rects[id] as Rect2), "the band is under no %s" % String(id))
	assert_eq(GameBoard.call(&"chip_band", {}, 360.0, 8.0, Rect2(1.0, 2.0, 3.0, 4.0)), Rect2(1.0, 2.0, 3.0, 4.0),
		"no plan: the fallback area")


# In wings (spec 15.34 draft B.2) the parts stand beside the board: the band
# is the room between the wings, never over them.
func test_chip_band_keeps_between_the_wings() -> void:
	var GameBoard: GDScript = load("res://src/main/game_board.gd") as GDScript
	var rects: Dictionary = {
		&"wing_left": Rect2(16.0, 16.0, 186.0, 400.0),
		&"board": Rect2(216.0, 6.0, 528.0, 528.0),
		&"wing_right": Rect2(758.0, 16.0, 186.0, 508.0),
	}
	var band: Rect2 = GameBoard.call(&"chip_band", rects, 960.0, 3.0, Rect2(210.0, 0.0, 540.0, 540.0))
	assert_eq(band, Rect2(205.0, 0.0, 550.0, 540.0), "between the wings, top to the fallback's bottom")
	for id: StringName in [&"wing_left", &"wing_right"]:
		assert_false(band.intersects(rects[id] as Rect2), "the band is under no %s" % String(id))


# The room for the stage's floor under the grid (GameBoard.floor_room(),
# spec 15.34 draft): down to the nearest part below the grid's bottom edge,
# the board area's end when none is below it, never negative.
func test_floor_room_reaches_the_nearest_part_below_the_grid() -> void:
	var GameBoard: GDScript = load("res://src/main/game_board.gd") as GDScript
	var rects: Dictionary = {
		&"levels": Rect2(16.0, 16.0, 44.0, 44.0),
		&"board": Rect2(100.0, 150.0, 160.0, 160.0),
		&"key_line": Rect2(16.0, 470.0, 300.0, 16.0),
		&"row_1": Rect2(16.0, 360.0, 300.0, 44.0),
		&"pulse": Rect2(250.0, 420.0, 94.0, 60.0),
	}
	assert_near(float(GameBoard.call(&"floor_room", rects, 310.0, 500.0)), 50.0,
		"from the grid's bottom to the control row's top, the nearest part below", 0.001)
	assert_near(float(GameBoard.call(&"floor_room", {&"board": Rect2(0.0, 0.0, 10.0, 10.0), &"levels": Rect2(0.0, 0.0, 44.0, 44.0)}, 310.0, 500.0)), 190.0,
		"no part below the grid: down to the board area's end", 0.001)
	assert_near(float(GameBoard.call(&"floor_room", {}, 310.0, 300.0)), 0.0,
		"an area that ends above the grid gives no room, never less than 0", 0.001)
	# A part that starts half a pixel above the grid's bottom still counts as
	# below it (rounding of the plan's rects).
	assert_near(float(GameBoard.call(&"floor_room", {&"row_1": Rect2(0.0, 309.7, 10.0, 10.0)}, 310.0, 500.0)), 0.0,
		"a part touching the grid's bottom leaves no room", 0.001)
