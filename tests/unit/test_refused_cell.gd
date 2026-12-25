extends "res://tests/test_base.gd"
## The red edge of a refused edit goes with the next action (phone audit
## 2026-12-22, G3; GridCell.end_refused(), called by the board through
## _let_refused_cell_go()): it falls from where it is, over its own time, and
## is never cut. Its rise, its look and its own fall: test_board_visuals.gd
## (test_refused_shows_a_red_edge()).

const GridCell := preload("res://src/grid/grid_cell.gd")
const StageLight := preload("res://src/ui/stage_light.gd")

const STEP: float = 1.0 / 60.0


func _cell() -> GridCell:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(1, 1))
	cell.size = Vector2(64.0, 64.0)
	tree.root.add_child(cell)
	return cell


func _set_reduced(on: bool) -> bool:
	var settings: Node = tree.root.get_node_or_null(^"SettingsManager")
	if settings == null:
		return false
	var before: bool = settings.get(&"reduced_motion")
	settings.set(&"reduced_motion", on)
	return before


func test_the_edge_only_falls_once_the_refusal_is_over() -> void:
	var before: bool = _set_reduced(false)
	var cell: GridCell = _cell()
	cell.refused()
	for i: int in 12:
		cell._process(STEP)
	var lit: float = cell.refused_level()
	assert_true(lit > 0.1 and lit < 0.9, "still rising after 0.2 s (%.2f)" % lit)
	cell.end_refused()
	assert_near(cell.refused_level(), lit, "never cut", 0.001)
	var last: float = lit
	var elapsed: float = 0.0
	while cell.refused_level() > 0.0 and elapsed < 2.0:
		cell._process(STEP)
		elapsed += STEP
		assert_true(cell.refused_level() <= last + 0.0001, "it never rises again (%.3f after %.3f)" % [cell.refused_level(), last])
		assert_true(last - cell.refused_level() <= STEP / StageLight.FALL_SECONDS + 0.001, "it falls over its own time")
		last = cell.refused_level()
	assert_near(cell.refused_level(), 0.0, "and is gone")
	assert_true(elapsed < StageLight.RISE_SECONDS + StageLight.FALL_SECONDS, "sooner than a refusal left alone (%.2f s)" % elapsed)
	cell.free()
	_set_reduced(before)


func test_the_still_edge_of_reduced_motion_goes_at_once() -> void:
	var before: bool = _set_reduced(true)
	var cell: GridCell = _cell()
	cell.refused()
	cell._process(STEP)
	assert_true(cell.refused_level() > 0.0, "it shows (%.2f)" % cell.refused_level())
	cell.end_refused()
	assert_near(cell.refused_level(), 0.0, "gone")
	cell.free()
	_set_reduced(before)


func test_a_cell_that_was_not_refused_shows_nothing() -> void:
	var cell: GridCell = _cell()
	cell.end_refused()
	cell._process(STEP)
	assert_near(cell.refused_level(), 0.0, "nothing to end")
	cell.free()
