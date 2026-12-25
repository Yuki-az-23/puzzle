extends RefCounted
## The shared checks of THE MOVE ARROW (second phone round, A07; src/ui/
## board_marks.gd) on a real board: of follow me's next step
## (test_board_look_smoke) and of the hint's move (test_hint_smoke). They
## measure what is drawn with their own geometry, not with the free place
## rule the board looks for a place with.
##
##     const MoveArrows := preload("res://tests/ui/move_arrows.gd")
##     for problem: String in MoveArrows.problems(board, from, to, dir):
##         fail(problem)
##
## problems() lists what is wrong with the move from the cell `from` (the
## framed piece) to the cell `to`, whose ghost faces `dir`:
##   an arrow is drawn   it points from the one cell to the other: along a
##           row or a column beside both, a cell long at the least; aslant
##           from the edge of the one to the edge of the other; it lies on no piece, ghost or
##           frame, on nothing an Emitter or an Observer draws, on no
##           Barrier, count plate, cross, note or part of the HUD, is whole
##           in the window and runs along no stream; and the help sentence
##           does not send the player to "the dashed one"
##   none is drawn       something stands on both sides of the way (aslant:
##           between the two cells, or they touch at a corner), and the
##           sentence speaks of no arrow
## An empty list: all good.

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const FollowMarks := preload("res://src/ui/follow_marks.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")

## The parts of the HUD (BoardLayout's ids) an arrow keeps off.
const HUD_PARTS: Array[StringName] = [&"levels", &"settings", &"flag", &"level_line", &"count_line", &"combo_line", &"help", &"gauge", &"pulse", &"key_line"]
## How much clear room counts as a free side, px.
const FREE_AIR: float = 2.0


static func problems(board: Control, from: Vector2i, to: Vector2i, dir: Vector2i) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cell: float = float(board.get("_cell_size"))
	var arrow: PackedVector2Array = board.call("move_arrow_at", from, to)
	var words: String = (board.find_child("Status", true, false) as Label).text
	var way: String = "%s to %s" % [from, to]
	if arrow.is_empty():
		if words.contains("arrow"):
			out.append("%s: no arrow, but the words name one ('%s')" % [way, words])
		for line: PackedVector2Array in _both_sides(from, to, cell):
			if lies_on(board, line, from, to, dir, FREE_AIR).is_empty():
				out.append("%s: no arrow, though a side is free (%s)" % [way, line])
		return out
	if arrow.size() != 2:
		return PackedStringArray(["%s: an arrow of %d points" % [way, arrow.size()]])
	if words.contains("dashed one"):
		out.append("%s: an arrow, but the words do not name it ('%s')" % [way, words])
	var forward: Vector2 = Vector2(to - from).normalized()
	if (arrow[1] - arrow[0]).normalized().dot(forward) < 0.999:
		out.append("%s: the arrow points another way" % way)
	var aslant: bool = from.x != to.x and from.y != to.y
	if arrow[0].distance_to(arrow[1]) < cell * (0.6 if aslant else 1.0) - 0.01:
		out.append("%s: the arrow is %.1f px, a cell %.1f" % [way, arrow[0].distance_to(arrow[1]), cell])
	for i: int in 2:
		var own: Vector2i = from if i == 0 else to
		var middle: Vector2 = (Vector2(own) + Vector2(0.5, 0.5)) * cell
		if aslant:
			var square: Rect2 = Rect2(Vector2(own) * cell, Vector2(cell, cell))
			if arrow[i].distance_to(arrow[i].clamp(square.position, square.end)) > maxf(5.0, cell * 0.3):
				out.append("%s: an end of the arrow stands in another cell" % way)
		elif absf((arrow[i] - middle).cross(forward)) < cell * 0.5:
			out.append("%s: the arrow runs through a cell, not beside it" % way)
	for thing: String in lies_on(board, arrow, from, to, dir, 0.0):
		out.append("%s: the arrow lies on %s" % [way, thing])
	return out


## What the arrow `line` lies on, with `air` px round what is drawn of it.
static func lies_on(board: Control, line: PackedVector2Array, from: Vector2i, to: Vector2i, dir: Vector2i, air: float) -> PackedStringArray:
	var over: Dictionary[String, bool] = {}
	var cell: float = float(board.get("_cell_size"))
	var session: GameSession = board.get("session") as GameSession
	var square: Vector2 = Vector2(cell, cell)
	var boxes: Array[Rect2] = _boxes(line, cell, air)
	var layer: Control = board.get("_path_layer") as Control
	var to_layer: Transform2D = layer.get_global_transform().affine_inverse()
	# The pieces, the ghost of the move and the later steps' ghosts.
	var pills: Dictionary[String, Rect2] = {}
	for operator: OperatorBase in session.grid.operators_row_major():
		pills["the piece on %s" % operator.pos] = OperatorView.pill_box(Rect2(Vector2(operator.pos) * cell, square), operator.dir)
	pills["its ghost"] = OperatorView.pill_box(Rect2(Vector2(to) * cell, square), dir)
	for mark: Dictionary in board.call("follow_marks_now") as Array[Dictionary]:
		var at: Vector2i = mark["pos"]
		if at != to and StringName(mark["state"]) == FollowPlan.STATE_EMPTY and not FollowMarks.mark_parts(mark).is_empty():
			pills["the ghost on %s" % at] = OperatorView.pill_box(Rect2(Vector2(at) * cell, square), mark["dir"])
	# Plates, crosses, notes and the HUD.
	var things: Array[Array] = []
	for plate: Dictionary in board.call("stream_badges_now") as Array[Dictionary]:
		things.append(["a count plate", plate[&"rect"]])
	for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
		things.append(["a cross", cross])
	for note: Dictionary in board.call("cap_notes_now") as Array[Dictionary]:
		things.append(["a note", note[&"rect"]])
	var hud: Control = board.get_node("HUD") as Control
	var rects: Dictionary = (hud.call("layout_plan") as Dictionary).get(&"rects", {})
	for id: Variant in rects:
		if HUD_PARTS.has(StringName(id)):
			var part: Rect2 = rects[id]
			things.append(["the HUD's %s" % id, to_layer * Rect2(hud.global_position + part.position, part.size)])
	# The frame round the piece that moves.
	var reach: float = _frame_reach(cell)
	var framed: Rect2 = Rect2((Vector2(from) + Vector2(0.5, 0.5)) * cell, Vector2.ZERO).grow(reach)
	var window: Rect2 = to_layer * board.get_global_rect()
	var whole: bool = window.encloses(Rect2(Vector2.ZERO, Vector2(session.grid.size) * cell))
	var cells: Dictionary = board.get("_cells")
	for box: Rect2 in boxes:
		for name: String in pills:
			if _on_round(box, pills[name], minf(pills[name].size.x, pills[name].size.y) * 0.5):
				over[name] = true
		if _on_round(box, framed, cell * GridCell.GLASS_RADIUS):
			over["the frame"] = true
		for thing: Array in things:
			if box.intersects(thing[1] as Rect2):
				over[thing[0]] = true
		if whole and not window.encloses(box):
			over["the window's edge"] = true
		for key: Variant in cells:
			var pos: Vector2i = key
			var view: GridCell = cells[key]
			var frame: Rect2 = Rect2(Vector2(pos) * cell, square)
			if view.kind == GameTypes.CellKind.EMPTY or not frame.grow(4.0).intersects(box):
				continue
			if view.kind == GameTypes.CellKind.WALL:
				if box.intersects(frame.grow(-cell * GridCell.GLASS_INSET)):
					over["the Barrier on %s" % pos] = true
				continue
			for label: Dictionary in view.drawn_labels():
				var text: Rect2 = label[&"rect"]
				if box.intersects(Rect2(frame.position + text.position, text.size)):
					over["the text %s of %s" % [label[&"text"], pos]] = true
			if not view.clear_of(Rect2(box.position - frame.position, box.size), 0.0):
				over["the picture of %s" % pos] = true
	# The streams: across one it may go, along one never.
	var forward: Vector2 = (line[1] - line[0]).normalized()
	for stream: Dictionary in board.call("stream_lines_now") as Array[Dictionary]:
		var ends: PackedVector2Array = stream[&"ends"]
		if ends[0] == ends[1] or absf((ends[1] - ends[0]).normalized().dot(forward)) < 0.9:
			continue
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(ends[0], ends[1], line[0], line[1])
		if near[0].distance_to(near[1]) < maxf(3.0, cell * 0.08) + air:
			over["a stream, along it"] = true
	return PackedStringArray(over.keys())


## Plays `step` (FollowPlan.steps()) with the board's own edits; false when
## one was refused.
static func play(board: Control, step: Dictionary) -> bool:
	var pos: Vector2i = step["pos"]
	var dir: Vector2i = step["dir"]
	match StringName(step["kind"]):
		FollowPlan.KIND_PLACE:
			return board.call("place_operator_at", pos, int(step["type"]), dir)
		FollowPlan.KIND_REMOVE:
			return board.call("remove_operator_at", pos)
		FollowPlan.KIND_MOVE:
			if not board.call("move_operator_to", step["from"], pos):
				return false
	var session: GameSession = board.get("session") as GameSession
	for i: int in 4:
		var operator: OperatorBase = session.get_operator(pos)
		if operator == null or operator.dir == dir:
			break
		if not board.call("rotate_operator_at", pos):
			return false
	return session.get_operator(pos) != null and session.get_operator(pos).dir == dir


## The arrow's place on either side of the way; aslant the one between the two
## cells, none where they touch at a corner.
static func _both_sides(from: Vector2i, to: Vector2i, cell: float) -> Array[PackedVector2Array]:
	var line: PackedVector2Array = BoardMarks.move_arrow(from, to, cell, _frame_reach(cell), func(_box: Rect2) -> bool: return true)
	if line.is_empty():
		return []
	if from.x != to.x and from.y != to.y:
		return [line]
	var start: Vector2 = (Vector2(from) + Vector2(0.5, 0.5)) * cell
	var forward: Vector2 = Vector2(to - from).normalized()
	var other: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in line:
		var foot: Vector2 = start + forward * (point - start).dot(forward)
		other.append(foot * 2.0 - point)
	return [line, other]


static func _frame_reach(cell: float) -> float:
	return BoardMarks.lit_frame_reach(cell, FollowMarks.frame_width(LookLevel.GHOST_GLASS, 0.0, cell))


## Small boxes over all of the arrow: its shaft, then the sides of its head.
static func _boxes(line: PackedVector2Array, cell: float, air: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var steps: int = maxi(1, ceili(line[0].distance_to(line[1]) / 2.0))
	for i: int in steps + 1:
		out.append(Rect2(line[0].lerp(line[1], float(i) / float(steps)), Vector2.ZERO).grow(BoardMarks.move_width(cell) * 0.5 + air))
	var head: PackedVector2Array = BoardMarks.move_arrow_head(line, cell)
	for i: int in 3:
		for k: int in 9:
			out.append(Rect2(head[i].lerp(head[(i + 1) % 3], float(k) / 8.0), Vector2.ZERO).grow(0.1 + air))
	return out


## Whether `box` lies on `rect` with corners of `radius` px.
static func _on_round(box: Rect2, rect: Rect2, radius: float) -> bool:
	var middle: Rect2 = rect.grow(-radius)
	var apart: Vector2 = (box.position - middle.end).max(middle.position - box.end).max(Vector2.ZERO)
	return apart.length() < radius - 0.05
