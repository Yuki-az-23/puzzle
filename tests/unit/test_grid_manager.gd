extends "res://tests/test_base.gd"
## GridManager: cell kinds, placement rules, stock accounting.

const GridManager := preload("res://src/grid/grid_manager.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")


func _grid(overrides: Dictionary = {}) -> GridManager:
	var base: Dictionary = {
		"operators_available": {"adder": 2, "subtractor": 1},
		"obstacles": [{"position": [3, 1], "type": "wall"}],
	}
	for key: Variant in overrides:
		base[key] = overrides[key]
	return GridManager.create(make_level(base))


func test_cell_kinds() -> void:
	var grid: GridManager = _grid()
	assert_eq(grid.size, Vector2i(7, 7))
	assert_eq(grid.cell_kind(Vector2i(1, 1)), GameTypes.CellKind.EMPTY)
	assert_eq(grid.cell_kind(Vector2i(3, 1)), GameTypes.CellKind.WALL)
	assert_eq(grid.cell_kind(Vector2i(0, 3)), GameTypes.CellKind.SOURCE)
	assert_eq(grid.cell_kind(Vector2i(6, 3)), GameTypes.CellKind.COLLECTOR)
	assert_eq(grid.cell_kind(Vector2i(-1, 0)), GameTypes.CellKind.WALL, "outside reports wall")
	assert_true(grid.is_wall(Vector2i(3, 1)))
	assert_false(grid.is_wall(Vector2i(-1, 0)), "is_wall is only true inside the grid")
	assert_true(grid.in_bounds(Vector2i(6, 6)))
	assert_false(grid.in_bounds(Vector2i(7, 6)))
	assert_false(grid.in_bounds(Vector2i(0, -1)))


func test_source_and_collector_lookup() -> void:
	var grid: GridManager = _grid()
	assert_eq(grid.source_index_at(Vector2i(0, 3)), 0)
	assert_eq(grid.source_index_at(Vector2i(1, 3)), -1)
	assert_eq(grid.collector_index_at(Vector2i(6, 3)), 0)
	assert_eq(grid.collector_index_at(Vector2i(0, 3)), -1)
	assert_not_null(grid.source_at(Vector2i(0, 3)))
	assert_null(grid.source_at(Vector2i(2, 2)))
	assert_eq(grid.collector_at(Vector2i(6, 3)).required, 1)
	assert_null(grid.collector_at(Vector2i(2, 2)))
	assert_eq(grid.wall_positions(), [Vector2i(3, 1)])


func test_can_place_only_on_free_empty_cells() -> void:
	var grid: GridManager = _grid()
	assert_true(grid.can_place(ADDER, Vector2i(1, 1)))
	assert_false(grid.can_place(ADDER, Vector2i(3, 1)), "wall")
	assert_false(grid.can_place(ADDER, Vector2i(0, 3)), "source")
	assert_false(grid.can_place(ADDER, Vector2i(6, 3)), "collector")
	assert_false(grid.can_place(ADDER, Vector2i(7, 0)), "outside")
	assert_false(grid.can_place(ADDER, Vector2i(0, -1)), "outside")
	assert_false(grid.can_place(9, Vector2i(1, 1)), "unknown type")
	assert_false(grid.can_place(MULTIPLIER, Vector2i(1, 1)), "no stock")
	assert_true(grid.place(ADDER, Vector2i(1, 1), UP))
	assert_false(grid.can_place(SUBTRACTOR, Vector2i(1, 1)), "occupied")


func test_placement_problem_messages() -> void:
	var grid: GridManager = _grid()
	assert_eq(grid.placement_problem(ADDER, Vector2i(1, 1)), "")
	assert_eq(grid.placement_problem(ADDER, Vector2i(3, 1)), "cell is a Barrier")
	assert_eq(grid.placement_problem(ADDER, Vector2i(0, 3)), "cell is an Emitter")
	assert_eq(grid.placement_problem(ADDER, Vector2i(6, 3)), "cell is an Observer")
	assert_eq(grid.placement_problem(ADDER, Vector2i(9, 9)), "outside the grid")
	assert_eq(grid.placement_problem(DIVIDER, Vector2i(1, 1)), "no Prism left in stock")
	grid.place(ADDER, Vector2i(1, 1), UP)
	assert_eq(grid.placement_problem(ADDER, Vector2i(1, 1)), "This cell is taken. Pick an empty cell, or move the operator first.")


func test_placement_code_agrees_with_placement_problem() -> void:
	var grid: GridManager = _grid({"operators_available": {"adder": 1, "subtractor": 1}})
	assert_true(grid.place(ADDER, Vector2i(1, 1), UP))
	# Every cell (and a ring outside the grid) and every operator type, with
	# one that does not exist: a code exactly where there is a problem.
	for op_type: int in [ADDER, SUBTRACTOR, MULTIPLIER, DIVIDER, 99]:
		for y: int in range(-1, grid.size.y + 1):
			for x: int in range(-1, grid.size.x + 1):
				var pos: Vector2i = Vector2i(x, y)
				assert_eq(
					grid.placement_code(op_type, pos) == GridManager.CODE_NONE,
					grid.placement_problem(op_type, pos) == "",
					"type %d at %s" % [op_type, pos],
				)
				assert_eq(
					grid.placement_code(op_type, pos) == GridManager.CODE_NONE,
					grid.can_place(op_type, pos),
					"can_place, type %d at %s" % [op_type, pos],
				)
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(2, 2)), &"")
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(9, 9)), &"outside")
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(0, -1)), &"outside")
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(1, 1)), &"occupied")
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(3, 1)), &"blocked", "a wall")
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(0, 3)), &"blocked", "a source")
	assert_eq(grid.placement_code(SUBTRACTOR, Vector2i(6, 3)), &"blocked", "a collector")
	assert_eq(grid.placement_code(ADDER, Vector2i(2, 2)), &"no_stock", "the one in stock is placed")
	assert_eq(grid.placement_code(MULTIPLIER, Vector2i(2, 2)), &"no_stock", "the level has none")
	assert_eq(grid.placement_code(99, Vector2i(2, 2)), &"other")
	# The order of placement_problem(): the type, the cell, then the stock.
	assert_eq(grid.placement_code(99, Vector2i(9, 9)), &"other")
	assert_eq(grid.placement_code(ADDER, Vector2i(9, 9)), &"outside")
	assert_eq(grid.placement_code(ADDER, Vector2i(1, 1)), &"occupied")
	assert_eq(grid.placement_code(ADDER, Vector2i(3, 1)), &"blocked")
	grid.ignore_stock = true
	assert_eq(grid.placement_code(ADDER, Vector2i(2, 2)), &"", "stock is not counted")
	assert_eq(grid.placement_code(ADDER, Vector2i(3, 1)), &"blocked")


func test_move_code() -> void:
	var grid: GridManager = _grid({"operators_available": {"adder": 1, "subtractor": 1}})
	assert_true(grid.place(ADDER, Vector2i(1, 1), UP))
	assert_true(grid.place(SUBTRACTOR, Vector2i(4, 4), UP))
	assert_eq(grid.stock_remaining(ADDER), 0)
	assert_eq(grid.move_code(Vector2i(2, 2), Vector2i(2, 3)), &"no_operator", "an empty cell")
	assert_eq(grid.move_code(Vector2i(3, 1), Vector2i(2, 3)), &"no_operator", "a wall")
	assert_eq(grid.move_code(Vector2i(9, 9), Vector2i(2, 3)), &"no_operator", "outside")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(3, 1)), &"blocked", "onto a wall")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(0, 3)), &"blocked", "onto a source")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(6, 3)), &"blocked", "onto a collector")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(4, 4)), &"occupied")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(-1, 1)), &"outside")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(2, 2)), &"", "stock 0 does not stop a move")
	assert_eq(grid.move_code(Vector2i(1, 1), Vector2i(1, 1)), &"", "onto its own cell, as move()")
	# A code exactly where move() refuses.
	for target: Vector2i in [Vector2i(3, 1), Vector2i(4, 4), Vector2i(-1, 1), Vector2i(1, 1)]:
		assert_eq(
			grid.move_code(Vector2i(1, 1), target) == GridManager.CODE_NONE,
			grid.move(Vector2i(1, 1), target),
			"move to %s" % target,
		)
	assert_false(grid.move(Vector2i(2, 2), Vector2i(2, 3)))
	assert_true(grid.move(Vector2i(1, 1), Vector2i(2, 2)))


func test_stock_accounting() -> void:
	var grid: GridManager = _grid()
	assert_eq(grid.stock_total(ADDER), 2)
	assert_eq(grid.stock_remaining(ADDER), 2)
	assert_true(grid.place(ADDER, Vector2i(1, 1), UP))
	assert_eq(grid.stock_remaining(ADDER), 1)
	assert_eq(grid.placed_count(ADDER), 1)
	assert_true(grid.place(ADDER, Vector2i(2, 1), UP))
	assert_eq(grid.stock_remaining(ADDER), 0)
	assert_false(grid.place(ADDER, Vector2i(4, 1), UP), "stock exhausted")
	assert_eq(grid.operator_count(), 2)
	assert_eq(grid.stock_remaining(SUBTRACTOR), 1, "other types are unaffected")
	assert_true(grid.remove(Vector2i(1, 1)))
	assert_eq(grid.stock_remaining(ADDER), 1, "removing returns the operator to stock")
	assert_true(grid.place(ADDER, Vector2i(4, 1), UP))
	assert_eq(grid.stock_remaining(ADDER), 0)
	assert_false(grid.remove(Vector2i(5, 5)), "nothing to remove")
	assert_eq(grid.stock_remaining(ADDER), 0)


func test_place_rejects_invalid_direction() -> void:
	var grid: GridManager = _grid()
	assert_false(grid.place(ADDER, Vector2i(1, 1), Vector2i.ZERO))
	assert_false(grid.place(ADDER, Vector2i(1, 1), Vector2i(1, 1)))
	assert_eq(grid.stock_remaining(ADDER), 2, "a failed placement uses no stock")
	assert_null(grid.get_operator(Vector2i(1, 1)))


func test_get_operator_and_rotate() -> void:
	var grid: GridManager = _grid()
	grid.place(SUBTRACTOR, Vector2i(2, 4), LEFT)
	var op: OperatorBase = grid.get_operator(Vector2i(2, 4))
	assert_not_null(op)
	assert_eq(op.type, SUBTRACTOR)
	assert_eq(op.pos, Vector2i(2, 4))
	assert_eq(op.dir, LEFT)
	assert_true(grid.has_operator(Vector2i(2, 4)))
	assert_true(grid.rotate(Vector2i(2, 4), DOWN))
	assert_eq(grid.get_operator(Vector2i(2, 4)).dir, DOWN)
	assert_false(grid.rotate(Vector2i(2, 4), Vector2i(2, 0)), "invalid direction")
	assert_false(grid.rotate(Vector2i(5, 5), DOWN), "no operator")
	assert_eq(grid.stock_remaining(SUBTRACTOR), 0, "rotating does not touch stock")
	assert_eq(grid.cell_kind(Vector2i(2, 4)), GameTypes.CellKind.EMPTY, "an operator cell is still an EMPTY cell")
	assert_false(grid.is_free(Vector2i(2, 4)))


func test_move_keeps_direction_and_stock() -> void:
	var grid: GridManager = _grid()
	grid.place(ADDER, Vector2i(1, 1), LEFT)
	grid.place(ADDER, Vector2i(2, 2), UP)
	assert_true(grid.move(Vector2i(1, 1), Vector2i(5, 5)))
	assert_null(grid.get_operator(Vector2i(1, 1)))
	var moved: OperatorBase = grid.get_operator(Vector2i(5, 5))
	assert_eq(moved.dir, LEFT)
	assert_eq(moved.pos, Vector2i(5, 5))
	assert_eq(grid.stock_remaining(ADDER), 0)
	assert_false(grid.move(Vector2i(5, 5), Vector2i(2, 2)), "occupied target")
	assert_false(grid.move(Vector2i(5, 5), Vector2i(3, 1)), "wall target")
	assert_false(grid.move(Vector2i(5, 5), Vector2i(0, 3)), "source target")
	assert_false(grid.move(Vector2i(5, 5), Vector2i(6, 3)), "collector target")
	assert_false(grid.move(Vector2i(5, 5), Vector2i(9, 9)), "outside target")
	assert_false(grid.move(Vector2i(4, 4), Vector2i(4, 5)), "no operator on the source cell")
	assert_true(grid.move(Vector2i(5, 5), Vector2i(5, 5)), "moving onto itself succeeds")
	assert_eq(grid.get_operator(Vector2i(5, 5)).pos, Vector2i(5, 5))
	assert_eq(grid.operator_count(), 2)


func test_operators_row_major_order() -> void:
	var grid: GridManager = _grid({"operators_available": {"adder": 9}})
	for pos: Vector2i in [Vector2i(5, 5), Vector2i(2, 0), Vector2i(4, 2), Vector2i(1, 2), Vector2i(6, 0), Vector2i(0, 5)]:
		assert_true(grid.place(ADDER, pos, UP))
	var order: Array[Vector2i] = []
	for op: OperatorBase in grid.operators_row_major():
		order.append(op.pos)
	assert_eq(order, [Vector2i(2, 0), Vector2i(6, 0), Vector2i(1, 2), Vector2i(4, 2), Vector2i(0, 5), Vector2i(5, 5)])


func test_ignore_stock() -> void:
	var grid: GridManager = _grid()
	grid.ignore_stock = true
	assert_true(grid.place(MULTIPLIER, Vector2i(1, 1), UP), "no stock needed")
	assert_true(grid.place(MULTIPLIER, Vector2i(2, 1), UP))
	assert_eq(grid.stock_remaining(MULTIPLIER), -2)
	assert_false(grid.place(MULTIPLIER, Vector2i(3, 1), UP), "walls still block")


func test_clear_operators() -> void:
	var grid: GridManager = _grid()
	grid.place(ADDER, Vector2i(1, 1), UP)
	grid.place(SUBTRACTOR, Vector2i(2, 1), UP)
	assert_eq(grid.clear_operators(), 2)
	assert_eq(grid.operator_count(), 0)
	assert_eq(grid.stock_remaining(ADDER), 2)
	assert_eq(grid.stock_remaining(SUBTRACTOR), 1)


func test_ascii_picture() -> void:
	var grid: GridManager = _grid({"grid_size": [7, 4]})
	grid.place(ADDER, Vector2i(1, 0), UP)
	assert_eq(grid.to_ascii(), ".+.....\n...#...\n.......\nS.....C")
