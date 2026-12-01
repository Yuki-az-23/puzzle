extends "res://tests/test_base.gd"
## ContextButtons' placement rules (spec 15.34 draft, design B.3; ruling F4):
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
