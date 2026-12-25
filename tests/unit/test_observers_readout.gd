extends "res://tests/test_base.gd"
## ObserversReadout (spec 15.34, design Part B.3): the count line's
## "◎ 1/2" readout, its spoken text and the wait chip of levels 19-20.

const ObserversReadout := preload("res://src/ui/observers_readout.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")


## One zone entry as the board gives it to Hud.set_zones() (spec 15.29).
func _zone(index: int, required: int, marks: int, waits: bool, delivered: int = 0) -> Dictionary:
	var accepts: Array[int] = [index % 4]
	return {
		"zone_index": index, "pos": Vector2i(index, 1), "accepts": accepts, "delivered": delivered,
		"required": required, "waiting": marks, "need": required + marks,
		"state": GameTypes.zone_state(delivered, required + marks), "met": delivered == required + marks, "waits": waits,
	}


func _built() -> ObserversReadout:
	var readout: ObserversReadout = ObserversReadout.new()
	tree.root.add_child(readout)
	return readout


func test_text_for() -> void:
	assert_eq(ObserversReadout.text_for(1, 2), "◎ 1/2")
	assert_eq(ObserversReadout.text_for(0, 3), "◎ 0/3")


## THE WORD (mobile audit 2026-12-22, fault 76): "0/2" alone does not say
## what it counts; where the HUD has room the name of what is counted stands
## between the sign and the count, for one Observer in the singular.
func test_text_for_with_the_word() -> void:
	assert_eq(ObserversReadout.text_for(1, 2, true), "◎ Observers 1/2")
	assert_eq(ObserversReadout.text_for(0, 1, true), "◎ Observer 0/1")
	var readout: ObserversReadout = _built()
	readout.set_zones([_zone(0, 3, 0, false, 3), _zone(1, 4, 0, false)] as Array[Dictionary])
	var bare: Vector2 = readout.strip_size(1.0e6)
	var worded: Vector2 = readout.strip_size(1.0e6, true)
	assert_true(worded.x > bare.x and worded.y == bare.y, "wider, no higher (%s, %s)" % [worded, bare])
	assert_eq(readout.shown_text(), "◎ 1/2", "without the word until the HUD gives it")
	readout.set_worded(true)
	readout.custom_minimum_size.x = worded.x
	assert_eq(readout.shown_text(), "◎ Observers 1/2")
	assert_eq(_least(readout), worded, "its least size is the measured one")
	# A room too narrow for the word: the size without it.
	assert_eq(readout.strip_size(bare.x, true), bare)
	readout.free()


## The word never widens a readout that keeps room for the waiting chips, and
## a chip has its own words.
func test_the_word_beside_the_chips() -> void:
	var readout: ObserversReadout = _built()
	readout.set_zones([_zone(0, 9, 0, true), _zone(1, 9, 1, true)] as Array[Dictionary])
	assert_eq(readout.strip_size(1.0e6, true), readout.strip_size(1.0e6), "the chips' room holds the word")
	readout.set_worded(true)
	assert_eq(readout.shown_text(), "◎ Observers 0/2")
	readout.set_chip_form(true)
	assert_eq(readout.shown_text(), "O2 waits ◔", "two ask for 9: the board draws the tags")
	readout.free()


func test_satisfied_counts_met_zones() -> void:
	var zones: Array[Dictionary] = [_zone(0, 4, 0, false, 4), _zone(1, 4, 2, true, 4)]
	assert_eq(ObserversReadout.satisfied(zones), 1, "the second needs 6 (4 + 2 marks), so it is not met")


func test_too_many_is_not_satisfied() -> void:
	var zones: Array[Dictionary] = [_zone(0, 4, 0, false, 4), _zone(1, 4, 0, false, 6)]
	assert_eq(ObserversReadout.satisfied(zones), 1, "9 of 4 is too many, not done")


func test_too_many_is_spoken_in_words() -> void:
	var over: Dictionary = _zone(1, 7, 0, false, 9)
	assert_eq(ObserversReadout.progress_text(over), "Observer 2 got 9 of 7: 2 more than it asks")
	assert_eq(ObserversReadout.progress_text(_zone(1, 7, 0, false, 8)), "Observer 2 got 8 of 7: one more than it asks")
	assert_true(ObserversReadout.progress_text(_zone(1, 7, 0, false, 7)).ends_with("7 of 7 delivered"), "exact keeps its text")
	var zones: Array[Dictionary] = [_zone(0, 4, 0, false, 1), over]
	assert_true(ObserversReadout.spoken_for(zones).contains("1 of 4 delivered; Observer 2 got 9 of 7: 2 more than it asks"), ObserversReadout.spoken_for(zones))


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


## The chip names an Observer as the board shows it (fault M19: "O2 waits" on
## level 57, whose board draws no O2): by the count its ring draws, by its tag
## only where two Observers ask for the same number.
func test_chip_text_names_each_waiting_observer() -> void:
	var zones: Array[Dictionary] = [_zone(0, 3, 0, false), _zone(1, 4, 2, true, 1)]
	assert_eq(ObserversReadout.chip_parts(zones), [{"text": "1/6 waits", "marks": 2}] as Array[Dictionary])
	var same: Array[Dictionary] = [_zone(0, 4, 0, false), _zone(1, 4, 2, true, 1)]
	assert_eq(ObserversReadout.chip_parts(same), [{"text": "O2 waits", "marks": 2}] as Array[Dictionary], "4 and 4: the board draws the tags")
	var none: Array[Dictionary] = [_zone(0, 3, 0, false), _zone(1, 4, 0, true)]
	assert_true(ObserversReadout.chip_parts(none).is_empty(), "no marks, no chip")


## While a wave is planned the ring draws what its Observer will have after
## the pulse; the chip's count is that one, and the room for it is kept from
## the level's start.
func test_the_chip_reads_as_the_ring_does() -> void:
	var readout: ObserversReadout = _built()
	readout.set_zones([_zone(0, 30, 0, false), _zone(1, 19, 0, true)] as Array[Dictionary])
	var first: Vector2 = readout.strip_size(1.0e6)
	readout.set_chip_form(true)
	readout.set_zones([_zone(0, 30, 0, false, 12), _zone(1, 19, 1, true)] as Array[Dictionary])
	assert_eq(readout.shown_text(), "0/20 waits ◔")
	readout.set_forecast([
		{"zone_index": 0, "delivered_after": 12, "need_after": 30, "state": GameTypes.ZONE_SHORT},
		{"zone_index": 1, "delivered_after": 18, "need_after": 20, "state": GameTypes.ZONE_SHORT}] as Array[Dictionary])
	assert_eq(readout.shown_text(), "18/20 waits ◔")
	assert_true(readout.accessibility_description.contains(GridCell.waited_text(1, 1, 20)), "spoken with its tag (%s)" % readout.accessibility_description)
	readout.set_forecast([] as Array[Dictionary])
	assert_eq(readout.shown_text(), "0/20 waits ◔")
	readout.set_zones([_zone(0, 30, 0, false, 12), _zone(1, 19, 3, true, 18)] as Array[Dictionary])
	assert_eq(readout.shown_text(), "18/22 waits ◔◔◔")
	assert_eq(readout.strip_size(1.0e6), first, "the readout keeps its size")
	readout.free()


## `readout` as the HUD lays it out: with the count's word or without it, and
## the room for the chips' word or without it, on one line.
func _laid_out(readout: ObserversReadout, worded: bool, chip_word: bool) -> Vector2:
	var given: Vector2 = readout.room_size(1.0e6, worded, chip_word)
	readout.set_worded(worded, chip_word)
	readout.custom_minimum_size.x = given.x
	readout.size = given
	assert_eq(readout.strip_size(given.x, worded), given, "it asks for what it was given")
	return given


## THE CHIPS' WORD (level 57 at 375x553: the room for "22/22 waits" and three
## marks broke the header's row, and its score went under the fold). The HUD
## may give the readout the room of the chips without their word: narrower, no
## higher. The word is then written while the chips of now fit that room with
## it, here for one mark and two, and the size never changes.
func test_the_chips_word_gives_way_before_a_row() -> void:
	var readout: ObserversReadout = _built()
	readout.set_zones([_zone(0, 30, 0, false), _zone(1, 19, 0, true)] as Array[Dictionary])
	var full: Vector2 = readout.strip_size(1.0e6)
	var room: Vector2 = _laid_out(readout, true, false)
	assert_true(room.x < full.x and room.y == full.y, "narrower, no higher (%s, %s)" % [room, full])
	assert_eq(_least(readout), room, "its least size is the measured one")
	assert_eq(readout.shown_text(), "◎ Observers 0/2")
	readout.set_chip_form(true)
	var shown: Array[String] = ["◎ Observers 0/2", "0/20 waits ◔", "0/21 waits ◔◔", "0/22 ◔◔◔"]
	for marks: int in [1, 2, 3, 0]:
		readout.set_zones([_zone(0, 30, 0, false), _zone(1, 19, marks, true)] as Array[Dictionary])
		assert_eq(readout.shown_text(), shown[marks], "%d marks" % marks)
		assert_eq(readout.strip_size(1.0e6, true), room, "%d marks: the same room" % marks)
		assert_eq(_least(readout), room, "%d marks: the same least size" % marks)
	readout.free()
	# Without the count's word there is less room, so less of the chips' word.
	readout = _built()
	readout.set_chip_form(true)
	readout.set_zones([_zone(0, 30, 0, false), _zone(1, 19, 1, true)] as Array[Dictionary])
	assert_true(_laid_out(readout, false, false).x < room.x, "narrower still")
	assert_eq(readout.shown_text(), "0/20 ◔")
	readout.free()
	# Where nobody waits both rooms are one.
	readout = _built()
	readout.set_zones([_zone(0, 30, 0, false)] as Array[Dictionary])
	assert_eq(readout.room_size(1.0e6, false, false), readout.room_size(1.0e6, false, true))
	assert_eq(readout.room_size(1.0e6, true, false), readout.room_size(1.0e6, true, true))
	readout.free()


## The chips' word stays as it is while a wave is planned: it goes by the marks
## alone, never by the count, which the forecast changes with every piece.
func test_the_chips_word_never_moves_with_a_plan() -> void:
	var readout: ObserversReadout = _built()
	readout.set_chip_form(true)
	for marks: int in [1, 2, 3]:
		readout.set_zones([_zone(0, 30, 0, false), _zone(1, 19, marks, true)] as Array[Dictionary])
		_laid_out(readout, true, false)
		var said: Array[bool] = []
		for after: int in [0, 9, 10, 22]:
			for need: int in [19 + marks - 1, 19 + marks, 22]:
				readout.set_forecast([{"zone_index": 1, "delivered_after": after, "need_after": need, "state": GameTypes.zone_state(after, need)}] as Array[Dictionary])
				assert_true(readout.shown_text().begins_with("%d/%d " % [after, need]), "the ring's count (%s)" % readout.shown_text())
				said.append(readout.shown_text().contains("waits"))
		assert_true(said.count(said[0]) == said.size(), "%d marks: %s" % [marks, said])
		readout.set_forecast([] as Array[Dictionary])
	readout.free()


## Two Observers that can both wait (level 59) in the room of their chips
## without the word: one that waits is written with it, both without; what is
## written always fits the readout.
func test_two_chips_share_their_word() -> void:
	var readout: ObserversReadout = _built()
	readout.set_chip_form(true)
	readout.set_zones([_zone(0, 42, 1, true), _zone(1, 36, 0, true)] as Array[Dictionary])
	var room: Vector2 = _laid_out(readout, false, false)
	assert_eq(readout.shown_text(), "0/43 waits ◔")
	readout.set_zones([_zone(0, 42, 1, true), _zone(1, 36, 1, true)] as Array[Dictionary])
	assert_eq(readout.shown_text(), "0/43 ◔  0/37 ◔", "both or neither")
	assert_eq(_least(readout), room, "one line, as measured")
	_laid_out(readout, false, true)
	assert_eq(readout.shown_text(), "0/43 waits ◔  0/37 waits ◔", "with its room: always")
	readout.free()
	# The tags where two ask for the same number.
	readout = _built()
	readout.set_chip_form(true)
	readout.set_zones([_zone(0, 9, 3, true), _zone(1, 9, 3, true)] as Array[Dictionary])
	_laid_out(readout, false, false)
	assert_eq(readout.shown_text(), "O1 ◔◔◔  O2 ◔◔◔")
	readout.free()


func test_node_shows_and_speaks() -> void:
	var readout: ObserversReadout = _built()
	var zones: Array[Dictionary] = [_zone(0, 3, 0, false, 3), _zone(1, 4, 2, true, 1)]
	readout.set_zones(zones)
	assert_eq(readout.focus_mode, Control.FOCUS_ALL, "focusable")
	assert_eq(readout.accessibility_description, ObserversReadout.spoken_for(zones))
	assert_eq(readout.shown_text(), "◎ 1/2")
	readout.set_chip_form(true)
	assert_true(readout.chip_form())
	assert_eq(readout.shown_text(), "1/6 waits ◔◔", "the chip in place of the count")
	assert_eq(readout.accessibility_description, ObserversReadout.spoken_for(zones), "the spoken text stays whole")
	readout.free()


## THE FORECAST (fault M2: a green 16/16 on the board beside "Observers
## 0/2"): while a wave is planned the count is of the Observers that have
## exactly their number after the pulse, as their rings show it; with no
## forecast (a pulse runs, the level is over) it is of the zones as they are.
func test_the_count_is_what_the_rings_show() -> void:
	var readout: ObserversReadout = _built()
	var zones: Array[Dictionary] = [_zone(0, 16, 0, false, 8), _zone(1, 16, 0, false, 0)]
	readout.set_zones(zones)
	assert_eq(readout.shown_text(), "◎ 0/2")
	assert_eq(readout.accessibility_name, "Observers: 0 of 2 satisfied.")
	readout.set_forecast([{"zone_index": 0, "state": GameTypes.ZONE_EXACT}, {"zone_index": 1, "state": GameTypes.ZONE_SHORT}] as Array[Dictionary])
	assert_eq(readout.shown_text(), "◎ 1/2", "the first ring is green")
	assert_eq(readout.met_count(), 1)
	assert_eq(readout.accessibility_name, "Observers: 1 of 2 satisfied after the pulse.")
	assert_eq(readout.accessibility_description, ObserversReadout.spoken_for(zones), "what each has now stays in the description")
	readout.set_forecast([{"zone_index": 0, "state": GameTypes.ZONE_OVER}, {"zone_index": 1, "state": GameTypes.ZONE_EXACT}] as Array[Dictionary])
	assert_eq(readout.shown_text(), "◎ 1/2", "too many is not satisfied")
	readout.set_forecast([] as Array[Dictionary])
	readout.set_zones([_zone(0, 16, 0, false, 16), _zone(1, 16, 0, false, 0)] as Array[Dictionary])
	assert_eq(readout.shown_text(), "◎ 1/2", "during the pulse: the running totals")
	assert_eq(readout.accessibility_name, "Observers: 1 of 2 satisfied.")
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


func test_chip_lines_flow() -> void:
	var widths: Array[float] = [100.0, 100.0, 100.0]
	assert_eq(ObserversReadout.chip_lines(widths, 400.0, 12.0), [0, 0, 0] as Array[int], "all on one line")
	assert_eq(ObserversReadout.chip_lines(widths, 212.0, 12.0), [0, 0, 1] as Array[int], "two, then one")
	assert_eq(ObserversReadout.chip_lines(widths, 150.0, 12.0), [0, 1, 2] as Array[int], "one a line")
	assert_eq(ObserversReadout.chip_lines(widths, 50.0, 12.0), [0, 1, 2] as Array[int], "too wide: a line alone each")


## What get_combined_minimum_size() gives in a tree (its cache is not
## refreshed outside one): the readout's own minimum and its custom size.
func _least(readout: ObserversReadout) -> Vector2:
	return readout.get_minimum_size().max(readout.custom_minimum_size)


## LINES (level 43 at 960x540): two waiting Observers whose chips do not fit
## the room wrap whole onto two lines, and the readout's own minimum size is
## the size strip_size() gave, so the count line is drawn as it was planned.
func test_two_chips_wrap_where_one_line_does_not_fit() -> void:
	var readout: ObserversReadout = _built()
	readout.set_zones([_zone(0, 9, 0, true), _zone(1, 9, 0, true)] as Array[Dictionary])
	var one_line: Vector2 = readout.strip_size(1.0e6)
	var least: float = readout.least_width()
	assert_true(least < one_line.x, "one chip is narrower than both (%.1f, %.1f)" % [least, one_line.x])
	var room: float = one_line.x - 9.0
	var wrapped: Vector2 = readout.strip_size(room)
	assert_true(wrapped.x <= room and wrapped.x >= least, "wrapped within the room (%.1f of %.1f)" % [wrapped.x, room])
	assert_eq(wrapped.y, one_line.y * 2.0, "two lines")
	readout.custom_minimum_size.x = wrapped.x
	assert_eq(_least(readout), wrapped, "the minimum size is the measured one")
	readout.custom_minimum_size.x = one_line.x
	assert_eq(_least(readout), one_line, "given the whole width: one line")
	# The marks change, the size does not (SIZE), in both forms.
	readout.custom_minimum_size.x = wrapped.x
	for marks: int in [1, 3, 0]:
		readout.set_zones([_zone(0, 9, marks, true), _zone(1, 9, marks, true)] as Array[Dictionary])
		readout.set_chip_form(marks % 2 == 1)
		assert_eq(readout.strip_size(room), wrapped, "%d marks keep the wrapped size" % marks)
	# Never narrower than its widest chip, however little room there is.
	assert_eq(readout.strip_size(10.0).x, least, "at least its widest chip")
	readout.free()


## A level with one Observer does not show it (HudReveal, ObserversReadout),
## and the zones it is handed after every wave do not bring it back.
func test_it_stays_away_on_a_level_that_does_not_count() -> void:
	var readout: ObserversReadout = _built()
	var zones: Array[Dictionary] = [_zone(0, 3, 0, false, 1)]
	readout.set_zones(zones)
	assert_true(readout.visible, "it shows by itself")
	readout.revealed = false
	assert_false(readout.visible, "the level does not count them")
	readout.set_zones(zones)
	assert_false(readout.visible, "also after the next wave")
	readout.revealed = true
	assert_true(readout.visible)
	readout.set_zones([] as Array[Dictionary])
	assert_false(readout.visible, "no Observer, no readout")
	readout.free()
