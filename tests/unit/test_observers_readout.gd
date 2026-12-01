extends "res://tests/test_base.gd"
## ObserversReadout (spec 15.34 draft, design Part B.3): the count line's
## "◎ 1/2" readout, its spoken text and the wait chip of levels 19-20.

const ObserversReadout := preload("res://src/ui/observers_readout.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")


## One zone entry as the board gives it to Hud.set_zones() (spec 15.29).
func _zone(index: int, required: int, marks: int, waits: bool, delivered: int = 0) -> Dictionary:
	var accepts: Array[int] = [index % 4]
	return {
		"zone_index": index, "pos": Vector2i(index, 1), "accepts": accepts, "delivered": delivered,
		"required": required, "waiting": marks, "need": required + marks,
		"met": delivered >= required + marks, "waits": waits,
	}


func _built() -> ObserversReadout:
	var readout: ObserversReadout = ObserversReadout.new()
	tree.root.add_child(readout)
	return readout


func test_text_for() -> void:
	assert_eq(ObserversReadout.text_for(1, 2), "◎ 1/2")
	assert_eq(ObserversReadout.text_for(0, 3), "◎ 0/3")


func test_satisfied_counts_met_zones() -> void:
	var zones: Array[Dictionary] = [_zone(0, 4, 0, false, 4), _zone(1, 4, 2, true, 4)]
	assert_eq(ObserversReadout.satisfied(zones), 1, "the second needs 6 (4 + 2 marks), so it is not met")


func test_spoken_for_reads_each_observer_and_its_need() -> void:
	var zones: Array[Dictionary] = [_zone(0, 3, 0, false, 1), _zone(1, 4, 2, true, 1)]
	var spoken: String = ObserversReadout.spoken_for(zones)
	assert_true(spoken.contains("Observer 1"), spoken)
	assert_true(spoken.contains("Observer 2"), spoken)
	assert_true(spoken.contains("1 of 3"), "the first counts against its need (%s)" % spoken)
	assert_true(spoken.contains("1 of 6"), "the second against required + marks, never required (%s)" % spoken)
	assert_true(spoken.contains(GridCell.waited_text(1, 2, 6)), "the waiting sentence of the 2 marks (%s)" % spoken)
	assert_false(spoken.contains("1 of 4"), "never the bare required")


func test_wait_chip_below_is_the_cell_marks_floor() -> void:
	assert_eq(ObserversReadout.WAIT_CHIP_BELOW, GridCell.MARKS_MIN_EXTENT)
	assert_eq(ObserversReadout.WAIT_CHIP_BELOW, 48.0)


func test_chip_form_needs_a_waiting_level_and_a_small_cell() -> void:
	var plain: Array[Dictionary] = [_zone(0, 3, 0, false)]
	var waiting: Array[Dictionary] = [_zone(0, 3, 0, false), _zone(1, 4, 0, true)]
	assert_false(ObserversReadout.chip_form_for(plain, 30.0), "no waiting Observer: never")
	assert_false(ObserversReadout.chip_form_for(waiting, 48.0), "a 48 px cell draws the marks itself")
	assert_true(ObserversReadout.chip_form_for(waiting, 47.0), "under 48 px the chip carries them")


func test_chip_text_names_each_waiting_observer() -> void:
	var zones: Array[Dictionary] = [_zone(0, 3, 0, false), _zone(1, 4, 2, true)]
	assert_eq(ObserversReadout.chip_parts(zones), [{"text": "O2 waits", "marks": 2}] as Array[Dictionary])
	var none: Array[Dictionary] = [_zone(0, 3, 0, false), _zone(1, 4, 0, true)]
	assert_true(ObserversReadout.chip_parts(none).is_empty(), "no marks, no chip")


func test_node_shows_and_speaks() -> void:
	var readout: ObserversReadout = _built()
	var zones: Array[Dictionary] = [_zone(0, 3, 0, false, 3), _zone(1, 4, 2, true, 1)]
	readout.set_zones(zones)
	assert_eq(readout.focus_mode, Control.FOCUS_ALL, "focusable")
	assert_eq(readout.accessibility_description, ObserversReadout.spoken_for(zones))
	assert_eq(readout.shown_text(), "◎ 1/2")
	readout.set_chip_form(true)
	assert_true(readout.chip_form())
	assert_eq(readout.shown_text(), "O2 waits ◔◔", "the chip in place of the count")
	assert_eq(readout.accessibility_description, ObserversReadout.spoken_for(zones), "the spoken text stays whole")
	readout.free()


## The readout's own size (strip_size(); Godot refreshes the cached
## combined minimum size a frame later).
func _width(readout: ObserversReadout) -> float:
	return readout.strip_size(1.0e6).x


func test_width_never_grows_within_a_level() -> void:
	var readout: ObserversReadout = _built()
	readout.set_zones([_zone(0, 3, 0, false), _zone(1, 9, 0, true)] as Array[Dictionary])
	var first: float = _width(readout)
	for marks: int in [1, 2, 3, 2, 0, 3]:
		readout.set_zones([_zone(0, 3, 0, false), _zone(1, 9, marks, true, marks)] as Array[Dictionary])
		assert_eq(_width(readout), first, "%d marks keep the first wave's width" % marks)
		readout.set_chip_form(marks % 2 == 1)
		assert_eq(_width(readout), first, "%d marks: a change of form keeps it too" % marks)
	readout.reset_reserve()
	readout.set_chip_form(false)
	assert_eq(_width(readout), first, "the reserve holds until the new level's zones come")
	readout.set_zones([_zone(0, 3, 0, false)] as Array[Dictionary])
	assert_true(_width(readout) < first, "a new level forgets the last one's reserve (%.1f, %.1f)" % [_width(readout), first])
	readout.free()
