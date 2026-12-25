extends "res://tests/test_base.gd"
## The lit stream of the hint's first press (src/ui/hint_stream.gd), phone
## audit 2026-12-22, D3: a soft band along the stream that is there, with a
## glow under the cross that already stands at its end. It never lies on an
## Emitter's or an Observer's cell, whose counts and beads stay as they are.

const GameBoard := preload("res://src/main/game_board.gd")
const HintStream := preload("res://src/ui/hint_stream.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const CELL: float = 60.0


func _cells(list: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for at: Array in list:
		out.append(Vector2i(int(at[0]), int(at[1])))
	return out


func _set_of(list: Array) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in _cells(list):
		out[cell] = true
	return out


## HintPlanner's path of a stream that takes the cells of `list` in turn and
## ends on `end_cell`: each cell once, and each step.
func _path(list: Array, end: StringName, end_cell: Vector2i) -> Dictionary:
	var cells: Array[Vector2i] = []
	var links: Array = []
	var way: Array[Vector2i] = _cells(list)
	for index: int in way.size():
		if not cells.has(way[index]):
			cells.append(way[index])
		if index > 0:
			links.append([way[index - 1], way[index]])
	if not way.is_empty() and way[-1] != end_cell:
		links.append([way[-1], end_cell])
	return {"cells": cells, "links": links, "end": end, "end_cell": end_cell, "type": RED, "over": false, "pieces": false}


func _bounds(mesh: Dictionary) -> Rect2:
	var points: PackedVector2Array = mesh["points"]
	var box: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		box = box.expand(point)
	return box


## The strength of the light at `at`: the mesh read as a renderer would.
func _light_at(mesh: Dictionary, at: Vector2) -> float:
	var points: PackedVector2Array = mesh["points"]
	var colors: PackedColorArray = mesh["colors"]
	var strongest: float = 0.0
	for i: int in range(0, points.size(), 3):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var c: Vector2 = points[i + 2]
		var area: float = (b - a).cross(c - a)
		if absf(area) < 0.001:
			continue
		var u: float = (b - at).cross(c - at) / area
		var v: float = (c - at).cross(a - at) / area
		var w: float = 1.0 - u - v
		if u < -0.001 or v < -0.001 or w < -0.001:
			continue
		strongest = maxf(strongest, colors[i].a * u + colors[i + 1].a * v + colors[i + 2].a * w)
	return strongest


func _center(x: float, y: float) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * CELL


func test_the_band_follows_the_stream_and_keeps_off_the_emitter() -> void:
	# From the Emitter at (0, 1) right to (2, 1), out of a 3-wide board.
	var mesh: Dictionary = HintStream.mesh(_path([[0, 1], [1, 1], [2, 1]], &"exit", Vector2i(3, 1)), _set_of([[0, 1]]), CELL, Color.WHITE, false)
	var box: Rect2 = _bounds(mesh)
	assert_true(is_equal_approx(box.position.x, CELL), "it starts at the Emitter's edge (%s)" % box)
	assert_true(is_equal_approx(box.end.x, 3.0 * CELL), "and runs to the edge it leaves by (%s)" % box)
	assert_true(box.position.y > 1.0 * CELL and box.end.y < 2.0 * CELL, "inside its own row (%s)" % box)
	assert_true(_light_at(mesh, _center(1, 1)) > 0.3, "lit on the line")
	assert_true(_light_at(mesh, _center(1.5, 1)) > 0.3, "lit between two cells")
	assert_true(_light_at(mesh, _center(1, 1) + Vector2(0.0, CELL * 0.24)) < HintStream.BAND_ALPHA * 0.25, "soft at its edge")
	assert_eq(_light_at(mesh, _center(0, 1)), 0.0, "nothing on the Emitter")


## The band is no box laid on the board: beside an Emitter or an Observer it
## fades out, over a fifth of a cell, so that a stream of one cell is still a
## line; and it stays lit where the stream leaves the board, up to its cross.
func test_the_band_fades_beside_a_count() -> void:
	var out: Dictionary = HintStream.mesh(_path([[0, 1], [1, 1], [2, 1]], &"exit", Vector2i(3, 1)), _set_of([[0, 1]]), CELL, Color.WHITE, false)
	var dark: float = HintStream.BAND_ALPHA * 0.12
	assert_true(_light_at(out, Vector2(1.02 * CELL, 1.5 * CELL)) < dark, "dark at the Emitter's edge (%.2f)" % _light_at(out, Vector2(1.02 * CELL, 1.5 * CELL)))
	var tenth: float = _light_at(out, Vector2(1.1 * CELL, 1.5 * CELL))
	assert_true(tenth > HintStream.BAND_ALPHA * 0.4 and tenth < HintStream.BAND_ALPHA * 0.7, "half lit half way (%.2f)" % tenth)
	assert_true(_light_at(out, Vector2(2.98 * CELL, 1.5 * CELL)) > 0.3, "lit where it leaves the board")
	var into: Dictionary = HintStream.mesh(_path([[0, 1], [1, 1], [2, 1]], &"collect", Vector2i(2, 1)), _set_of([[0, 1], [2, 1]]), CELL, Color.WHITE, false)
	assert_true(_light_at(into, Vector2(1.98 * CELL, 1.5 * CELL)) < dark, "dark at the Observer's edge")
	for x: float in [1.25, 1.5, 1.75]:
		assert_true(_light_at(into, Vector2(x, 1.5) * CELL) > 0.4, "one cell between the two is a lit line (%.2f)" % x)


## No spot is drawn twice, so the light has one strength everywhere, also
## where the stream turns or crosses itself.
func test_the_band_has_one_strength() -> void:
	var crossing: Array = [[0, 1], [1, 1], [2, 1], [2, 0], [1, 0], [1, 1], [1, 2]]
	var mesh: Dictionary = HintStream.mesh(_path(crossing, &"exit", Vector2i(1, 3)), _set_of([[0, 1]]), CELL, Color.WHITE, false)
	var points: PackedVector2Array = mesh["points"]
	var area: float = 0.0
	for i: int in range(0, points.size(), 3):
		area += absf((points[i + 1] - points[i]).cross(points[i + 2] - points[i])) * 0.5
	var width: float = CELL * HintStream.BAND_SHARE
	# Five cells: a middle square each, and an arm towards every neighbour.
	var arms: int = 4 + 2 + 2 + 2 + 2
	var want: float = 5.0 * width * width + float(arms) * width * (CELL - width) * 0.5
	assert_true(absf(area - want) < 0.5, "every part once (%.1f, want %.1f)" % [area, want])
	assert_true(_light_at(mesh, _center(2, 0)) > 0.3, "lit in the turn")


## Behind a piece that splits it the stream has an arm to each side, and both
## are lit to their ends (33-48-2: the light stopped at the first piece).
func test_the_band_runs_along_every_arm() -> void:
	var path: Dictionary = _path([[0, 2], [1, 2], [2, 2], [2, 1], [2, 0]], &"collect", Vector2i(2, 0))
	(path["cells"] as Array[Vector2i]).append_array(_cells([[2, 3], [2, 4]]))
	(path["links"] as Array).append_array([[Vector2i(2, 2), Vector2i(2, 3)], [Vector2i(2, 3), Vector2i(2, 4)], [Vector2i(2, 4), Vector2i(2, 5)]])
	var mesh: Dictionary = HintStream.mesh(path, _set_of([[0, 2], [2, 0]]), CELL, Color.WHITE, false)
	for at: Array in [[1, 2], [2, 2], [2, 1], [2, 3], [2, 4], [2, 4.45]]:
		assert_true(_light_at(mesh, _center(at[0], at[1])) > 0.3, "lit at %s" % str(at))
	assert_eq(_light_at(mesh, _center(3, 2)), 0.0, "and nowhere else")
	assert_true(_light_at(mesh, _center(2.5, 2)) < 0.01, "no arm where nothing goes")


func test_the_band_ends_at_the_observer_s_edge() -> void:
	for end: StringName in [&"collect", &"rejected"]:
		var mesh: Dictionary = HintStream.mesh(_path([[0, 0], [1, 0], [2, 0]], end, Vector2i(2, 0)), _set_of([[0, 0], [2, 0]]), CELL, Color.WHITE, false)
		var box: Rect2 = _bounds(mesh)
		assert_true(is_equal_approx(box.end.x, 2.0 * CELL), "%s: nothing on the Observer's count (%s)" % [end, box])


## A stream that ends at a Barrier is lit up to the cross in it.
func test_the_band_reaches_into_a_barrier() -> void:
	var into: Dictionary = HintStream.mesh(_path([[0, 0], [1, 0], [2, 0]], &"wall", Vector2i(2, 0)), _set_of([[0, 0]]), CELL, Color.WHITE, false)
	assert_true(_light_at(into, _center(2, 0)) > 0.3)
	var before: Dictionary = HintStream.mesh(_path([[0, 0], [1, 0]], &"wall", Vector2i(2, 0)), _set_of([[0, 0]]), CELL, Color.WHITE, false)
	assert_true(is_equal_approx(_bounds(before).end.x, 2.0 * CELL), "or to its edge (%s)" % _bounds(before))


## High contrast has no glow: the band is one flat strip, and it is narrower.
func test_the_flat_form() -> void:
	var path: Dictionary = _path([[0, 0], [1, 0], [2, 0]], &"exit", Vector2i(3, 0))
	var mesh: Dictionary = HintStream.mesh(path, _set_of([[0, 0]]), CELL, Color.WHITE, true)
	var colors: PackedColorArray = mesh["colors"]
	for color: Color in colors:
		assert_true(is_equal_approx(color.a, HintStream.FLAT_ALPHA), "one strength")
	assert_true(_bounds(mesh).size.y < CELL * HintStream.BAND_SHARE)
	# Read against the black board (3:1, as every graphic).
	var seen: Color = UiStyle.TOKENS_HIGH_CONTRAST[&"board.bg"].lerp(UiStyle.TOKENS_HIGH_CONTRAST[&"light.solus"], HintStream.FLAT_ALPHA)
	assert_true(UiStyle.contrast_ratio(seen, UiStyle.TOKENS_HIGH_CONTRAST[&"board.bg"]) >= 3.0, "3:1 on the board")


## On a small cell the flat strip still shows on both sides of the preview's
## own line and the dark line under it, at least 3 px, and stays in its row.
func test_the_flat_form_is_seen_on_small_cells() -> void:
	var line: float = GameBoard.STREAM_WIDTH_HC + 2.0
	for cell: float in [22.0, 26.0, 31.0, 40.0, 60.0, 104.0]:
		var mesh: Dictionary = HintStream.mesh(_path([[0, 0], [1, 0], [2, 0]], &"exit", Vector2i(3, 0)), _set_of([[0, 0]]), cell, Color.WHITE, true)
		var width: float = _bounds(mesh).size.y
		assert_true((width - line) * 0.5 >= 3.0, "%.0f px cell: %.1f px beside the line" % [cell, (width - line) * 0.5])
		assert_true(width <= cell * HintStream.BAND_SHARE + 0.01, "%.0f px cell: no wider than the soft band (%.1f)" % [cell, width])


## A piece in the stream has the light all round it, as far as its cell goes
## (eighth fresh reader, level 24 wave 2: "turn a Kin in the lit stream", and
## the pill hid the light of its own cell, so the one empty cell before it was
## read as the lit thing: "no Kin sits in the lit stream").
func test_a_piece_in_the_stream_is_lit_all_round() -> void:
	var path: Dictionary = _path([[0, 1], [1, 1], [2, 1]], &"exit", Vector2i(3, 1))
	var plain: Dictionary = HintStream.mesh(path, _set_of([[0, 1]]), CELL, Color.WHITE, false)
	var round_it: Dictionary = HintStream.mesh(path, _set_of([[0, 1]]), CELL, Color.WHITE, false, _set_of([[2, 1]]))
	# A pill is about half a cell wide and lies over the middle: what is seen
	# is the light beside it.
	for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
		var beside: Vector2 = _center(2, 1) + side * CELL * 0.3
		assert_true(_light_at(plain, beside) < 0.02, "without: dark beside the line")
		assert_true(_light_at(round_it, beside) > HintStream.BAND_ALPHA * 0.8, "%s of the piece: as light as the line (%.2f)" % [side, _light_at(round_it, beside)])
		assert_true(_light_at(round_it, _center(2, 1) + side * CELL * 0.49) < HintStream.BAND_ALPHA * 0.1, "and dark at its cell's edge")
		assert_true(_light_at(round_it, _center(1, 1) + side * CELL * 0.33) < 0.02, "the empty cell keeps its band")
	assert_true(_light_at(round_it, _center(2.45, 1)) > 0.3, "the line goes on to where it leaves")
	assert_true(_light_at(round_it, _center(1.55, 1)) > 0.3, "and comes in")
	var box: Rect2 = _bounds(round_it)
	assert_true(box.position.y >= CELL - 0.01 and box.end.y <= 2.0 * CELL + 0.01, "never on a neighbour's cell (%s)" % box)
	# Beside a count it fades there as the band does.
	var into: Dictionary = HintStream.mesh(_path([[0, 1], [1, 1], [2, 1]], &"collect", Vector2i(2, 1)), _set_of([[0, 1], [2, 1]]), CELL, Color.WHITE, false, _set_of([[1, 1]]))
	for x: float in [1.02, 1.98]:
		assert_true(_light_at(into, Vector2(x, 1.5) * CELL) < HintStream.BAND_ALPHA * 0.12, "dark at the count's edge (%.2f)" % _light_at(into, Vector2(x, 1.5) * CELL))


## The flat form of it: the cell is one lit square behind the piece, no wider
## than the cell, of the strip's strength.
func test_a_piece_in_the_flat_stream_stands_on_a_lit_cell() -> void:
	var path: Dictionary = _path([[0, 0], [1, 0], [2, 0]], &"exit", Vector2i(3, 0))
	for cell: float in [24.0, 60.0]:
		var mesh: Dictionary = HintStream.mesh(path, _set_of([[0, 0]]), cell, Color.WHITE, true, _set_of([[1, 0]]))
		for color: Color in mesh["colors"] as PackedColorArray:
			assert_true(is_equal_approx(color.a, HintStream.FLAT_ALPHA), "one strength")
		for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
			assert_true(is_equal_approx(_light_at(mesh, Vector2(1.5, 0.5) * cell + side * cell * 0.4), HintStream.FLAT_ALPHA), "%.0f px: lit beside the piece" % cell)
			assert_eq(_light_at(mesh, Vector2(2.5, 0.5) * cell + side * cell * 0.4), 0.0, "%.0f px: a strip in the empty cell" % cell)
		assert_true(_bounds(mesh).size.y <= cell + 0.01, "inside its row")


func test_nothing_to_light() -> void:
	for cells: Array in [[], [[0, 0]]]:
		var mesh: Dictionary = HintStream.mesh(_path(cells, &"exit", Vector2i(1, 0)), _set_of([[0, 0]]), CELL, Color.WHITE, false)
		assert_true((mesh["points"] as PackedVector2Array).is_empty(), "%d cells" % cells.size())


## The glow under the cross keeps off every count near it.
func test_the_glow_keeps_off_a_count() -> void:
	var at: Vector2 = Vector2(100.0, 100.0)
	var none: Array[Rect2] = []
	assert_eq(HintStream.glow_radius(at, 25.0, none), 25.0, "free: as wide as asked")
	var near: Array[Rect2] = [Rect2(112.0, 90.0, 30.0, 20.0), Rect2(300.0, 300.0, 5.0, 5.0)]
	assert_eq(HintStream.glow_radius(at, 25.0, near), 12.0, "it stops at the count")
	var over: Array[Rect2] = [Rect2(95.0, 95.0, 30.0, 20.0)]
	assert_eq(HintStream.glow_radius(at, 25.0, over), 0.0, "a cross on a count has no glow")


## It rises and falls like every light, and is there at once where nothing
## moves.
func test_the_light_eases_and_leaves() -> void:
	var stream: HintStream = HintStream.new()
	stream.show_line({"points": PackedVector2Array(), "colors": PackedColorArray()}, Vector2.INF, 0.0, false)
	assert_eq(stream.level, 0.0, "it starts dark")
	stream.step(UiStyle.LIGHT_EASE_MIN * 0.5)
	assert_true(stream.level > 0.0 and stream.level < 1.0, "half way (%.2f)" % stream.level)
	stream.step(UiStyle.LIGHT_EASE_MIN * 0.5)
	assert_eq(stream.level, 1.0)
	stream.leave()
	stream.step(0.1)
	assert_true(stream.level > 0.8, "it falls, it is not cut (%.2f)" % stream.level)
	assert_true(stream.leaving)
	stream.free()
	var still: HintStream = HintStream.new()
	still.show_line({"points": PackedVector2Array(), "colors": PackedColorArray()}, Vector2.INF, 0.0, true)
	assert_eq(still.level, 1.0, "still: whole at once")
	assert_false(still.is_processing())
	still.free()
