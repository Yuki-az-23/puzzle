extends "res://tests/test_base.gd"
## ContextButtons' placement rules (spec 15.34, design B.3; ruling F4):
## trailing, else leading, else above; right to left swaps the sides; the
## rect never covers the operator or another operator, stays inside the
## view, and "above" is clamped into the view (below the operator when the
## operator sits at the view's top edge).

const ContextButtons := preload("res://src/ui/context_buttons.gd")

const CELL: float = 60.0
## Turn and Remove side by side: two 44 px buttons and their gap.
const PAIR: Vector2 = Vector2(96.0, 44.0)
const VIEW: Rect2 = Rect2(0.0, 0.0, 800.0, 600.0)


func _cell(board: Rect2, x: int, y: int) -> Rect2:
	return Rect2(board.position + Vector2(x, y) * CELL, Vector2(CELL, CELL))


func test_free_board_takes_the_trailing_side() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 1, 2)
	var blocked: Array[Rect2] = []
	assert_eq(ContextButtons.side_for(op, board, VIEW, blocked, PAIR), ContextButtons.SIDE_TRAILING)
	var rect: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_TRAILING, op, PAIR, false, VIEW)
	assert_true(rect.position.x >= op.end.x, "trailing is right of the operator %s" % rect)
	assert_near(rect.get_center().y, op.get_center().y, "centred on the operator's row", 0.01)


func test_operator_at_the_right_edge_takes_the_leading_side() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 4, 1)
	var blocked: Array[Rect2] = []
	assert_eq(ContextButtons.side_for(op, board, VIEW, blocked, PAIR), ContextButtons.SIDE_LEADING)
	var rect: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_LEADING, op, PAIR, false, VIEW)
	assert_true(rect.end.x <= op.position.x, "leading is left of the operator %s" % rect)


func test_operators_on_both_sides_take_above() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 2, 2)
	var blocked: Array[Rect2] = [_cell(board, 1, 2), _cell(board, 3, 2)]
	assert_eq(ContextButtons.side_for(op, board, VIEW, blocked, PAIR), ContextButtons.SIDE_ABOVE)
	var rect: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_ABOVE, op, PAIR, false, VIEW)
	assert_true(rect.end.y <= op.position.y, "above is over the operator %s" % rect)
	assert_near(rect.get_center().x, op.get_center().x, "centred on the operator's column", 0.01)
	for other: Rect2 in blocked:
		assert_false(rect.intersects(other), "above touches no other operator %s" % rect)


func test_right_to_left_trails_on_the_left() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 2, 2)
	var blocked: Array[Rect2] = []
	assert_eq(ContextButtons.side_for(op, board, VIEW, blocked, PAIR, true), ContextButtons.SIDE_TRAILING)
	var rect: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_TRAILING, op, PAIR, true, VIEW)
	assert_true(rect.end.x <= op.position.x, "right to left, trailing is left of the operator %s" % rect)
	# At the left edge in right to left, the free side is the right one.
	var edge: Rect2 = _cell(board, 0, 2)
	assert_eq(ContextButtons.side_for(edge, board, VIEW, blocked, PAIR, true), ContextButtons.SIDE_LEADING)
	var lead: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_LEADING, edge, PAIR, true, VIEW)
	assert_true(lead.position.x >= edge.end.x, "right to left, leading is right of the operator %s" % lead)


func test_above_is_clamped_into_the_view() -> void:
	# An operator at the view's top edge with no side free: the rect stays
	# inside the view and off the operator (it goes below).
	var board: Rect2 = Rect2(0.0, 0.0, 120.0, 60.0)
	var view: Rect2 = Rect2(0.0, 0.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 0, 0)
	var blocked: Array[Rect2] = [_cell(board, 1, 0)]
	var chosen: StringName = ContextButtons.side_for(op, board, view, blocked, PAIR)
	assert_eq(chosen, ContextButtons.SIDE_ABOVE)
	var rect: Rect2 = ContextButtons.rect_for(chosen, op, PAIR, false, view)
	assert_true(view.encloses(rect), "inside the view %s" % rect)
	assert_false(rect.intersects(op), "off the operator %s" % rect)
	# Off to the side of the view: clamped in from the left edge too.
	var corner: Rect2 = Rect2(0.0, 200.0, 60.0, 60.0)
	var above: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_ABOVE, corner, PAIR, false, view)
	assert_true(view.encloses(above) and not above.intersects(corner), "clamped above the corner %s" % above)


func test_every_position_of_a_board_is_inside_the_view_and_apart() -> void:
	var board: Rect2 = Rect2(200.0, 150.0, 300.0, 300.0)
	var counts: Dictionary = {}
	for rtl: bool in [false, true]:
		for y: int in 5:
			for x: int in 5:
				var op: Rect2 = _cell(board, x, y)
				# The operators left and right of it, where the board has them.
				var blocked: Array[Rect2] = []
				if (x + y) % 2 == 0:
					if x > 0:
						blocked.append(_cell(board, x - 1, y))
					if x < 4:
						blocked.append(_cell(board, x + 1, y))
				var chosen: StringName = ContextButtons.side_for(op, board, VIEW, blocked, PAIR, rtl)
				counts[chosen] = int(counts.get(chosen, 0)) + 1
				var rect: Rect2 = ContextButtons.rect_for(chosen, op, PAIR, rtl, VIEW)
				var where: String = "(%d, %d) rtl %s: %s %s" % [x, y, rtl, chosen, rect]
				assert_true(VIEW.encloses(rect), "inside the view " + where)
				assert_false(rect.intersects(op), "off the operator " + where)
				for other: Rect2 in blocked:
					assert_false(rect.intersects(other), "apart from the other operators " + where)
	for chosen: StringName in [ContextButtons.SIDE_TRAILING, ContextButtons.SIDE_LEADING, ContextButtons.SIDE_ABOVE]:
		assert_true(int(counts.get(chosen, 0)) > 0, "the sweep uses %s (%s)" % [chosen, counts])


## PIECES: an Observer two cells to the right (the pair is wider than a
## cell) and an Emitter on the left: the buttons go above, off both.
func test_pieces_block_a_side_like_operators() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 1, 2)
	var blocked: Array[Rect2] = []
	var pieces: Array[Rect2] = [_cell(board, 0, 2), _cell(board, 3, 2)]
	assert_eq(ContextButtons.side_for(op, board, VIEW, blocked, PAIR), ContextButtons.SIDE_TRAILING, "without pieces the pair trails")
	var chosen: StringName = ContextButtons.side_for(op, board, VIEW, blocked, PAIR, false, pieces)
	assert_eq(chosen, ContextButtons.SIDE_ABOVE)
	var rect: Rect2 = ContextButtons.rect_for(chosen, op, PAIR, false, VIEW)
	for piece: Rect2 in pieces:
		assert_false(rect.intersects(piece), "off the piece %s (%s)" % [piece, rect])


## PIECES: with a piece above too, the pair goes below the operator.
func test_pieces_all_round_but_below_take_below() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var op: Rect2 = _cell(board, 1, 2)
	var blocked: Array[Rect2] = []
	var pieces: Array[Rect2] = [_cell(board, 0, 2), _cell(board, 3, 2), _cell(board, 1, 1)]
	var chosen: StringName = ContextButtons.side_for(op, board, VIEW, blocked, PAIR, false, pieces)
	assert_eq(chosen, ContextButtons.SIDE_BELOW)
	var rect: Rect2 = ContextButtons.rect_for(chosen, op, PAIR, false, VIEW)
	assert_true(rect.position.y >= op.end.y, "below is under the operator %s" % rect)
	assert_near(rect.get_center().x, op.get_center().x, "centred on the operator's column", 0.01)
	for piece: Rect2 in pieces:
		assert_false(rect.intersects(piece), "off the piece %s (%s)" % [piece, rect])


## PIECES give way, operators never: on a 3x3 board with pieces on every
## side the pair takes a side clear of the other operators, inside the view
## and off its own operator.
func test_pieces_give_way_when_no_side_is_clear() -> void:
	var board: Rect2 = Rect2(100.0, 100.0, 180.0, 180.0)
	var op: Rect2 = _cell(board, 1, 1)
	var pieces: Array[Rect2] = [_cell(board, 0, 1), _cell(board, 2, 1), _cell(board, 1, 0), _cell(board, 1, 2)]
	var none: Array[Rect2] = []
	# The pair (96 px) does not fit beside the middle cell of a 180 px board,
	# so no side is free at all: above, as without pieces.
	assert_eq(ContextButtons.side_for(op, board, VIEW, none, PAIR, false, pieces), ContextButtons.SIDE_ABOVE)
	var wide: Rect2 = Rect2(100.0, 100.0, 300.0, 300.0)
	var mid: Rect2 = _cell(wide, 2, 2)
	var round_it: Array[Rect2] = [_cell(wide, 1, 2), _cell(wide, 3, 2), _cell(wide, 2, 1), _cell(wide, 2, 3)]
	var other: Array[Rect2] = [_cell(wide, 3, 2)]
	var chosen: StringName = ContextButtons.side_for(mid, wide, VIEW, other, PAIR, false, round_it)
	assert_eq(chosen, ContextButtons.SIDE_LEADING, "the piece on the left gives way, the operator on the right does not")
	var rect: Rect2 = ContextButtons.rect_for(chosen, mid, PAIR, false, VIEW)
	assert_false(rect.intersects(other[0]) or rect.intersects(mid), "off both operators %s" % rect)


## "below" is clamped into the view, and goes above when the clamp would
## push it onto the operator.
func test_below_is_clamped_into_the_view() -> void:
	var view: Rect2 = Rect2(0.0, 0.0, 300.0, 300.0)
	var bottom: Rect2 = Rect2(120.0, 240.0, 60.0, 60.0)
	var rect: Rect2 = ContextButtons.rect_for(ContextButtons.SIDE_BELOW, bottom, PAIR, false, view)
	assert_true(view.encloses(rect) and not rect.intersects(bottom), "inside the view and off the operator %s" % rect)


## KEEP OFF THE HUD (level 35, then 19 of 48, on an upright phone): an operator on the top
## row with no side free on the board used to take "above" clamped into the
## view, over the help sentence. With the HUD's parts kept off, the pair
## stays in the view, off the operators, and touches no part.
func test_the_pair_never_covers_the_hud() -> void:
	var view: Rect2 = Rect2(0.0, 0.0, 390.0, 664.0)
	var board: Rect2 = Rect2(30.0, 190.0, 330.0, 330.0)
	var help: Rect2 = Rect2(20.0, 136.0, 350.0, 20.0)
	var gauge: Rect2 = Rect2(20.0, 162.0, 350.0, 20.0)
	var keep_off: Array[Rect2] = [help, gauge]
	var op: Rect2 = Rect2(board.position + Vector2(3, 0) * 66.0, Vector2(66.0, 66.0))
	var blocked: Array[Rect2] = [Rect2(board.position + Vector2(1, 0) * 66.0, Vector2(66.0, 66.0))]
	var pieces: Array[Rect2] = [Rect2(board.position + Vector2(2, 1) * 66.0, Vector2(66.0, 66.0)), Rect2(board.position + Vector2(4, 1) * 66.0, Vector2(66.0, 66.0))]
	var side: StringName = ContextButtons.side_for(op, board, view, blocked, PAIR, false, pieces)
	var before: Rect2 = ContextButtons.rect_for(side, op, PAIR, false, view)
	assert_true(before.intersects(help) or before.intersects(gauge), "the old rule covered the HUD %s" % before)
	var rect: Rect2 = ContextButtons.rescue_rect(before, op, board, view, blocked, PAIR, false, pieces, keep_off)
	for part: Rect2 in keep_off:
		assert_false(rect.intersects(part), "off the HUD part %s (%s)" % [part, rect])
	assert_false(rect.intersects(op), "off its operator %s" % rect)
	assert_true(view.encloses(rect), "inside the view %s" % rect)
	for other: Rect2 in blocked:
		assert_false(rect.intersects(other), "off the other operator %s" % rect)
	# With the whole view's free room taken by the HUD, the pair goes inside
	# the board, still off the HUD and its operator.
	var walls: Array[Rect2] = keep_off.duplicate()
	walls.append(Rect2(0.0, 0.0, board.position.x, view.size.y))
	walls.append(Rect2(board.end.x, 0.0, view.size.x - board.end.x, view.size.y))
	walls.append(Rect2(0.0, 0.0, view.size.x, board.position.y))
	var inside: Rect2 = ContextButtons.rescue_rect(before, op, board, view, blocked, PAIR, false, pieces, walls)
	assert_true(board.grow(0.5).encloses(inside), "inside the board %s" % inside)
	assert_false(inside.intersects(op), "off its operator %s" % inside)
	# A rect that touches no kept-off part is kept as it is.
	var free: Rect2 = Rect2(200.0, 400.0, 96.0, 44.0)
	assert_eq(ContextButtons.rescue_rect(free, op, board, view, blocked, PAIR, false, pieces, keep_off), free)
