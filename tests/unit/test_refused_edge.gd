extends "res://tests/test_base.gd"
## The refused edge on the cells that say something (phone audit 2026-12-22,
## F1; GridCell LIGHT, refused()). An Observer's ring and number say how full
## it is, so a particle it turns away colours only the quarter of the ring
## that particle came in at, and never lies on the number; a refused edit on
## an Observer runs round the whole ring. On an Emitter the square opens at
## its "x2", and so does the board's cursor ring. The edge itself and its
## light: test_board_visuals.gd (test_refused_shows_a_red_edge()), its end:
## test_refused_cell.gd.

const GridCell := preload("res://src/grid/grid_cell.gd")
const LogReplay := preload("res://src/particles/log_replay.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const STEP: float = 1.0 / 60.0
const EXTENTS: Array[float] = [15.0, 18.0, 20.0, 22.0, 24.0, 28.0, 30.0, 34.0, 36.0, 45.0, 50.0, 64.0, 65.0, 72.0, 104.0]


func _observer(extent: float, delivered: int, need: int) -> GridCell:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(1, 1))
	var accepts: Array[int] = [GameTypes.ParticleType.BLUE]
	cell.set_collector(0, accepts, need)
	cell.size = Vector2(extent, extent)
	tree.root.add_child(cell)
	cell.set_delivered(delivered)
	return cell


func _set_reduced(on: bool) -> bool:
	var settings: Node = tree.root.get_node_or_null(^"SettingsManager")
	if settings == null:
		return false
	var before: bool = settings.get(&"reduced_motion")
	settings.set(&"reduced_motion", on)
	return before


func test_the_side_a_particle_came_from() -> void:
	assert_eq(GridCell.refused_side(Vector2(0.0, -1.0)), 0, "from above")
	assert_eq(GridCell.refused_side(Vector2(1.0, 0.0)), 1, "from the right")
	assert_eq(GridCell.refused_side(Vector2(0.0, 1.0)), 2, "from below")
	assert_eq(GridCell.refused_side(Vector2(-1.0, 0.0)), 3, "from the left")
	assert_eq(GridCell.refused_side(Vector2(-6.0, -20.0)), 0, "a cross beside the stream still stands above")
	assert_eq(GridCell.refused_side(Vector2.ZERO), GridCell.REFUSED_ALL, "no side: all round")


func test_the_edge_keeps_to_the_ring_and_off_the_number() -> void:
	for extent: float in EXTENTS:
		for hc: bool in [false, true]:
			var ring: Dictionary = ObserverRing.shape(extent, hc)
			var stroke: float = ring[&"stroke"]
			for side: int in [GridCell.REFUSED_ALL, 0, 1, 2, 3]:
				var lines: Array[Dictionary] = GridCell.refused_ring_lines(ring, extent, side, 1.0, hc, false)
				var red: float = 0.0
				for line: Dictionary in lines:
					var what: String = "%.0f px, high contrast %s, side %d, %s" % [extent, hc, side, line]
					assert_true(float(line[&"inset"]) + float(line[&"width"]) * 0.5 <= stroke + 0.001, "never nearer to the number than the ring itself: %s" % what)
					var turn: float = float(line[&"to"]) - float(line[&"from"])
					if side == GridCell.REFUSED_ALL:
						assert_near(turn, TAU, "all round: %s" % what, 0.001)
					else:
						assert_true(turn <= PI * 0.5 + 0.001, "a quarter at most: %s" % what)
						var middle: float = (float(line[&"to"]) + float(line[&"from"])) * 0.5
						assert_near(middle, -PI * 0.5 + PI * 0.5 * float(side), "round the side it came from: %s" % what, 0.001)
					if line[&"paint"] == &"red" and float(line[&"alpha"]) >= 0.999:
						red = maxf(red, float(line[&"width"]))
					elif line[&"paint"] == &"red":
						assert_true(float(line[&"alpha"]) <= GridCell.REFUSED_GLOW_MAX + 0.0001, "a glow line is faint: %s" % what)
						assert_true(-(float(line[&"inset"]) - float(line[&"width"]) * 0.5) <= maxf(extent * GridCell.REFUSED_RING_REACH, GridCell.REFUSED_MIN_WIDTH) + 0.001, "and stays by the ring: %s" % what)
				assert_true(red >= GridCell.REFUSED_MIN_WIDTH, "%.0f px: the edge keeps its 3 px (%.1f)" % [extent, red])
	# The number itself, as it is drawn.
	for extent: float in EXTENTS:
		for count: Vector2i in [Vector2i(0, 3), Vector2i(2, 2), Vector2i(29, 29), Vector2i(18, 63)]:
			var cell: GridCell = _observer(extent, count.x, count.y)
			var number: Rect2 = cell.number_rect()
			var shape: Dictionary = ObserverRing.shape(extent, false)
			for line: Dictionary in GridCell.refused_ring_lines(shape, extent, GridCell.REFUSED_ALL, 1.0, false, false):
				for at: Vector2 in ObserverRing.path(shape, line[&"inset"], line[&"from"], line[&"to"]):
					var point: Vector2 = at + cell.size * 0.5
					var near: Vector2 = Vector2(clampf(point.x, number.position.x, number.end.x), clampf(point.y, number.position.y, number.end.y))
					assert_true(point.distance_to(near) >= float(line[&"width"]) * 0.5 - 0.05, "%.0f px, %d of %d: the edge at %s is off the number %s" % [extent, count.x, count.y, point, number])
			cell.free()


func test_no_glow_under_reduced_motion_and_a_white_line_in_high_contrast() -> void:
	var ring: Dictionary = ObserverRing.shape(40.0, false)
	var still: Array[Dictionary] = GridCell.refused_ring_lines(ring, 40.0, 0, 1.0, false, true)
	assert_eq(still.filter(func(line: Dictionary) -> bool: return line[&"paint"] == &"red").size(), 1, "one still line")
	var strong: Array[Dictionary] = GridCell.refused_ring_lines(ObserverRing.shape(40.0, true), 40.0, 0, 1.0, true, false)
	assert_eq(strong.filter(func(line: Dictionary) -> bool: return line[&"paint"] == &"white").size(), 1, "a white line beside the red one: not colour alone")
	assert_true(GridCell.refused_ring_lines(ring, 40.0, 0, 0.0, false, false).is_empty(), "nothing when it is dark")


## Two particles turned away on two sides, one after the other: each side has
## a light of its own, and none jumps to where the other one is.
func test_every_side_rises_on_its_own() -> void:
	var before: bool = _set_reduced(false)
	var cell: GridCell = _observer(40.0, 0, 3)
	assert_true(cell.refused_sides().is_empty(), "nothing yet")
	cell.refused(Vector2(0.0, -1.0))
	for i: int in 18:
		cell._process(STEP)
	var first: float = cell.refused_sides()[0]
	assert_true(first > 0.4 and first < 0.8, "the top is on its way up (%.2f)" % first)
	cell.refused(Vector2(-1.0, 0.0))
	assert_near(float(cell.refused_sides().get(3, 0.0)), 0.0, "the left starts from dark", 0.001)
	assert_near(cell.refused_level(), first, "the level is the brighter one's", 0.001)
	var last: Dictionary = cell.refused_sides()
	for i: int in 120:
		cell._process(STEP)
		var now: Dictionary = cell.refused_sides()
		for side: int in [0, 3]:
			var change: float = float(now.get(side, 0.0)) - float(last.get(side, 0.0))
			assert_true(change <= STEP / StageLight.RISE_SECONDS + 0.001 and change >= -STEP / StageLight.FALL_SECONDS - 0.001, "side %d never jumps (%.3f)" % [side, change])
		last = now
	assert_near(cell.refused_level(), 0.0, "and both are gone")
	assert_true(cell.refused_sides().is_empty(), "nothing is kept")
	cell.free()
	_set_reduced(before)


func test_other_cells_keep_their_whole_edge() -> void:
	var before: bool = _set_reduced(false)
	var barrier: GridCell = GridCell.new()
	barrier.configure(Vector2i(0, 0))
	barrier.set_wall()
	barrier.size = Vector2(40.0, 40.0)
	tree.root.add_child(barrier)
	barrier.refused(Vector2(0.0, -1.0))
	barrier._process(STEP)
	assert_eq(barrier.refused_sides().keys(), [GridCell.REFUSED_ALL], "a Barrier's own square, all round")
	barrier.free()
	_set_reduced(before)


func test_a_line_is_cut_where_a_text_stands() -> void:
	var square: PackedVector2Array = PackedVector2Array([Vector2(0.0, 0.0), Vector2(40.0, 0.0), Vector2(40.0, 40.0), Vector2(0.0, 40.0), Vector2(0.0, 0.0)])
	var none: Array[Rect2] = []
	assert_eq(LineMesh.pieces_off(square, none).size(), 1, "nothing in the way: the line as it is")
	assert_eq(LineMesh.pieces_off(square, none)[0], square, "and still closed")
	# A text on the first corner, one in the middle of the right side.
	var boxes: Array[Rect2] = [Rect2(-5.0, -5.0, 15.0, 10.0), Rect2(35.0, 15.0, 10.0, 8.0)]
	var pieces: Array[PackedVector2Array] = LineMesh.pieces_off(square, boxes)
	assert_eq(pieces.size(), 2, "two gaps, two pieces: %s" % [pieces])
	var length: float = 0.0
	for piece: PackedVector2Array in pieces:
		for i: int in piece.size() - 1:
			length += piece[i].distance_to(piece[i + 1])
			for step: int in 21:
				var at: Vector2 = piece[i].lerp(piece[i + 1], float(step) / 20.0)
				for box: Rect2 in boxes:
					assert_false(box.grow(-0.01).has_point(at), "%s is off %s" % [at, box])
	assert_near(length, 160.0 - 10.0 - 5.0 - 8.0, "all the rest of the line is there", 0.01)
	var all: Array[Rect2] = [Rect2(-1.0, -1.0, 50.0, 50.0)]
	assert_true(LineMesh.pieces_off(square, all).is_empty(), "nothing is left where the text is all over it")


func test_the_square_opens_at_an_emitters_texts() -> void:
	for extent: float in [24.0, 30.0, 40.0, 50.0, 72.0, 104.0]:
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var cell: GridCell = GridCell.new()
			cell.configure(Vector2i(1, 1))
			cell.set_source(0, GameTypes.ParticleType.RED, dir, 4)
			cell.show_index = true
			cell.source_next_count = 2
			cell.size = Vector2(extent, extent)
			tree.root.add_child(cell)
			var texts: Array[Rect2] = []
			for label: Dictionary in cell.drawn_labels():
				texts.append(label["rect"] as Rect2)
			assert_false(texts.is_empty(), "%.0f px: the Emitter says something" % extent)
			var drawn: float = 0.0
			for line: Dictionary in GridCell.refused_lines(cell.size, 1.0, false, false):
				var half: float = float(line["width"]) * 0.5
				for piece: PackedVector2Array in cell.refused_pieces(line):
					for i: int in piece.size() - 1:
						drawn += piece[i].distance_to(piece[i + 1])
						for step: int in 9:
							var at: Vector2 = piece[i].lerp(piece[i + 1], float(step) / 8.0)
							for text: Rect2 in texts:
								assert_true(at.distance_to(at.clamp(text.position, text.end)) >= half - 0.01, "%.0f px, facing %s: the edge at %s is off the text %s" % [extent, dir, at, text])
			assert_true(drawn > extent * 2.0, "%.0f px, facing %s: most of the square is still there (%.0f px)" % [extent, dir, drawn])
			cell.free()


## The board's cursor ring opens there too, in both contrast modes (A11, M5);
## round any other cell it is whole.
func test_the_cursors_ring_opens_there_too() -> void:
	for extent: float in [22.0, 30.0, 40.0, 50.0, 72.0, 104.0]:
		for width: float in [float(UiStyle.BORDER_FOCUS), float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST)]:
			var ring: PackedVector2Array = BoardMarks.ring_points(Rect2(Vector2.ZERO, Vector2(extent, extent)), width)
			var cell: GridCell = GridCell.new()
			cell.configure(Vector2i(1, 1))
			cell.size = Vector2(extent, extent)
			tree.root.add_child(cell)
			assert_eq(cell.open_at_texts(ring, width), [ring] as Array[PackedVector2Array], "%.0f px: whole round an empty cell" % extent)
			cell.set_source(0, GameTypes.ParticleType.RED, Vector2i.DOWN, 1)
			cell.source_next_count = 2
			var drawn: float = 0.0
			for piece: PackedVector2Array in cell.open_at_texts(ring, width):
				for i: int in piece.size() - 1:
					drawn += piece[i].distance_to(piece[i + 1])
					for step: int in 9:
						var at: Vector2 = piece[i].lerp(piece[i + 1], float(step) / 8.0)
						for label: Dictionary in cell.drawn_labels():
							var text: Rect2 = label["rect"]
							assert_true(at.distance_to(at.clamp(text.position, text.end)) >= width * 0.5 + 1.0, "%.0f px: the ring at %s is off %s" % [extent, at, label["text"]])
			assert_true(drawn > extent * (2.0 if extent >= 40.0 else 1.0), "%.0f px: the rest of it is still there (%.0f px)" % [extent, drawn])
			cell.free()


## The shared replay (the lesson card's, the title's) says which way a lost
## particle was going, so an Observer there shows the same side as on the
## board.
func test_the_shared_replay_knows_which_way_a_lost_particle_went() -> void:
	for way: String in ["right", "left", "down", "up"]:
		var dir: Vector2i = {"right": Vector2i.RIGHT, "left": Vector2i.LEFT, "down": Vector2i.DOWN, "up": Vector2i.UP}[way]
		var at: Vector2i = Vector2i(2, 2) - dir * 2
		var session: GameSession = make_session({
			"grid_size": [5, 5],
			"sources": [source([at.x, at.y], "red", way, [1])],
			"collection_zones": [collector([2, 2], ["blue"])],
		})
		var result: TurnResult = session.resolve_pulse()
		assert_eq(events_of(result, &"lost").size(), 1, "%s: the Observer turns it away" % way)
		var layer: ParticleSpawner = ParticleSpawner.new()
		layer.cell_size = 60.0
		tree.root.add_child(layer)
		var replay: LogReplay = LogReplay.new(layer, 0.2)
		var seen: Array[Vector2i] = []
		replay.on_lost = func(_event: Dictionary, _at: Vector2) -> void: seen.append(replay.lost_dir)
		replay.play(result)
		var frames: int = 0
		while not replay.is_done() and frames < 600:
			replay.step(STEP)
			frames += 1
		assert_eq(seen, [dir] as Array[Vector2i], "%s: on_lost can ask which way it went" % way)
		assert_eq(GridCell.refused_side(-Vector2(seen[0] if not seen.is_empty() else Vector2i.ZERO)), {"right": 3, "left": 1, "down": 0, "up": 2}[way], "%s: and that is the side it came in at" % way)
		replay.finish()
		layer.clear(true)
		layer.free()
