extends "res://tests/test_base.gd"
## The wings of the board screen (BoardLayout, WINGS; mobile audit design
## 2026-12-22, E1-E5): a phone held sideways. The leading wing is read, the
## trailing one is pressed. Pure: the parts are measured by small stand-ins
## with the sizes of the real ones at font scale 1.0 (HUD, _wing_info() and
## _measure_wing_controls()); the real ones are on the screen of
## tests/ui/test_controls_in_reach.gd.

const BoardLayout := preload("res://src/ui/board_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const PHONE: Vector2 = Vector2(752.0, 290.0)
## The lowest phone (UiStyle.SIDEWAYS_MIN_H).
const LOWEST: Vector2 = Vector2(589.0, 280.0)
const SIDEWAYS: StringName = UiStyle.FORM_SIDEWAYS
const READ: Array[StringName] = [&"levels", &"level_line", &"help", &"count_line", &"combo_line", &"gauge"]
const PRESSED: Array[StringName] = [&"settings", &"flag", &"tray", &"row", &"pulse"]

## What the leading wing holds: heights at font scale 1.0 (o: overrides).
## name_h is the name on two lines; the name beside Levels is held to the
## height it is given.
func _info(o: Dictionary = {}) -> Callable:
	return func(width: float, levels_width: float, name_height: float) -> Dictionary:
		var fs: float = o.get(&"fs", 1.0)
		var name_h: float = o.get(&"name", 48.0)
		return {
			&"level_line": Vector2(maxf(1.0, width - levels_width - 8.0), minf(name_h, name_height)), &"rank": 0,
			&"help_line": float(o.get(&"line", 19.0)) * fs, &"help_least": float(o.get(&"help_least", 0.0)),
			&"count_line": Vector2(width, float(o.get(&"count", 60.0)) * fs) if o.get(&"count", 60.0) > 0.0 else Vector2.ZERO,
			&"combo_line": Vector2(150.0, float(o.get(&"combo", 0.0)) * fs) if o.get(&"combo", 0.0) > 0.0 else Vector2.ZERO,
			&"gauge": Vector2(width, float(o.get(&"gauge", 0.0)) * fs) if o.get(&"gauge", 0.0) > 0.0 else Vector2.ZERO,
			&"gauge_tall": Vector2(width, float(o.get(&"gauge_tall", 0.0)) * fs) if o.get(&"gauge_tall", 0.0) > 0.0 else Vector2.ZERO,
			&"pane_least": 19.0 * fs,
		}


## The trailing wing: `tiles` tiles, `round_ones` round buttons and, with
## `rewind`, the rewind buttons on a line of their own; Pulse with `pulse`.
## With their words the round buttons are 58 px wide, without 44; nothing is
## under the 44 px target at a font scale under 1.0.
func _controls(tiles: int = 4, round_ones: int = 3, rewind: bool = true, pulse: bool = true) -> Callable:
	return func(asked: float, words: int, room: float) -> Dictionary:
		var scale: float = maxf(1.0, asked)
		var wide: float = (58.0 if words != BoardLayout.WORDS_NONE else 44.0) * scale
		var most: float = maxf(186.0, room)
		var line: float = wide * float(round_ones) + 8.0 * float(round_ones - 1)
		var lines: int = 1 if line <= most else 2
		var row_h: float = 44.0 * scale * float(lines) + 8.0 * float(lines - 1) + (44.0 * scale + 8.0 if rewind else 0.0)
		var out: Dictionary = {&"width": maxf(110.0 * scale, 44.0 * float(tiles) + 3.0 * float(tiles - 1)), &"want": clampf(line, 186.0, most), &"row": Vector2(minf(line, most), row_h)}
		if tiles > 0:
			out[&"tray"] = Vector2(56.0 * float(tiles), 66.0 * scale)
			out[&"tray_least"] = 48.0 * scale
		if pulse:
			out[&"pulse"] = Vector2(186.0, 56.0 * scale)
			out[&"pulse_least"] = 52.0 * scale
		return out


func _parts(info: Callable, wing_controls: Callable) -> Dictionary:
	return {
		&"level_line": Vector2(300.0, 25.0), &"count_line": Vector2(400.0, 44.0), &"help": Vector2(600.0, 38.0), &"help_one": Vector2(600.0, 19.0),
		&"controls": func(asked: float, corner_words: bool, _row_words: int) -> Dictionary:
			var scale: float = maxf(1.0, asked)
			return {&"levels": Vector2(52.0 if corner_words else 44.0, 44.0) * scale, &"settings": Vector2(60.0 if corner_words else 44.0, 44.0) * scale, &"corners": Vector2(58.0, 44.0) * scale, &"row": Vector2(400.0, 66.0)},
		&"wing_info": info, &"wing_controls": wing_controls,
	}


func _plan(view: Vector2, grid: Vector2i, font_scale: float, info: Dictionary = {}, controls: Callable = _controls()) -> Dictionary:
	var measured: Dictionary = info.duplicate()
	measured[&"fs"] = font_scale
	return BoardLayout.plan(view, SIDEWAYS, grid, 35, font_scale, _parts(_info(measured), controls))


## E1: everything that is pressed is whole in the trailing wing, apart, on
## every phone at every font scale; nothing pressed is in the leading wing
## but Levels.
func test_everything_pressed_is_whole_in_the_trailing_wing() -> void:
	for view: Vector2 in [PHONE, LOWEST, Vector2(740.0, 300.0), Vector2(870.0, 350.0)] as Array[Vector2]:
		for grid: Vector2i in [Vector2i(3, 3), Vector2i(6, 6), Vector2i(12, 8)] as Array[Vector2i]:
			for font_scale: float in [0.8, 1.0, 1.5, 2.0] as Array[float]:
				var plan: Dictionary = _plan(view, grid, font_scale, {&"gauge": 24.0, &"combo": 20.0})
				var label: String = "%s, %s, font %.1f" % [view, grid, font_scale]
				assert_eq(plan[&"arrangement"], BoardLayout.WINGS, label)
				var wing: Rect2 = plan[&"rects"][&"wing_right"]
				var parts: Dictionary = plan[&"wing_parts"]
				assert_true(Rect2(Vector2.ZERO, view).encloses(wing), label)
				for i: int in PRESSED.size():
					var part: Rect2 = parts[PRESSED[i]]
					assert_true(wing.grow(0.01).encloses(part), "%s: %s %s in %s" % [label, PRESSED[i], part, wing])
					for j: int in range(i + 1, PRESSED.size()):
						assert_false(part.grow(-0.01).intersects(parts[PRESSED[j]]), "%s: %s over %s" % [label, PRESSED[i], PRESSED[j]])
				# The order from the top: Settings, the tiles, the round buttons, Pulse.
				assert_true((parts[&"settings"] as Rect2).position.y < (parts[&"tray"] as Rect2).position.y and (parts[&"tray"] as Rect2).position.y < (parts[&"row"] as Rect2).position.y
					and (parts[&"row"] as Rect2).position.y < (parts[&"pulse"] as Rect2).position.y, label)
				assert_eq((parts[&"pulse"] as Rect2).end.y, wing.end.y, label + ": Pulse at the bottom")
				assert_true((parts[&"levels"] as Rect2).size.y >= UiStyle.SIZE_TARGET, label)
				# The two corner buttons stand on one line, also beside a name
				# on two lines, which is higher than Levels.
				assert_eq((parts[&"levels"] as Rect2).position.y, (parts[&"settings"] as Rect2).position.y, label + ": Levels and Settings on one line")
				assert_eq((parts[&"levels"] as Rect2).position.y, wing.position.y, label + ": at the wing's top")


## E5: a word says what a button is, so it stays before the button grows with
## the text; the largest scale with words is taken, and only where no scale
## has room for them the round icons grow alone.
func test_words_before_growth() -> void:
	# 3 x 58 + 16 = 190 at 1.0, 233 at 1.25, 277 at 1.5, 364 at 2.0.
	var three: Callable = _controls(1, 3, false, false)
	var plan: Dictionary = _plan(PHONE, Vector2i(3, 3), 2.0, {}, three)
	assert_eq(int(plan[&"row_words"]), BoardLayout.WORDS_ALL)
	var scale: float = plan[&"control_scale"]
	assert_true(scale > 1.0 and scale < 2.0, "the largest scale the words have room at (%s)" % scale)
	var bare: Callable = func(at: float, words: int, room: float) -> Dictionary:
		var out: Dictionary = (three.call(at, words, room) as Dictionary)
		if words != BoardLayout.WORDS_NONE:
			out[&"width"] = 4000.0
		return out
	plan = _plan(PHONE, Vector2i(3, 3), 2.0, {}, bare)
	assert_eq(int(plan[&"row_words"]), BoardLayout.WORDS_NONE)
	assert_true(float(plan[&"control_scale"]) >= scale, "without words they may grow (%s)" % plan[&"control_scale"])


## A long word on Rewind (Romansh: "Turnar enavos") with Notes in the row
## asks for a third line of buttons, and the lowest wings have room for two:
## then, and only then, Rewind goes without its word as well, before a tile
## would stand on the flag.
func test_rewinds_word_goes_before_anything_leaves_the_wing() -> void:
	var long_word: Callable = func(asked: float, words: int, room: float) -> Dictionary:
		var out: Dictionary = _controls().call(asked, words, room) as Dictionary
		var lines: float = 2.0 if words == BoardLayout.WORDS_BARE else 3.0
		out[&"row"] = Vector2(186.0, (44.0 * lines + 8.0 * (lines - 1.0)) * maxf(1.0, asked))
		return out
	for view: Vector2 in [PHONE, LOWEST, Vector2(740.0, 300.0)] as Array[Vector2]:
		for font_scale: float in [1.0, 2.0] as Array[float]:
			var label: String = "%s, font %.1f" % [view, font_scale]
			var plan: Dictionary = _plan(view, Vector2i(6, 6), font_scale, {}, long_word)
			assert_eq(int(plan[&"row_words"]), BoardLayout.WORDS_BARE, label)
			var parts: Dictionary = plan[&"wing_parts"]
			assert_true((parts[&"tray"] as Rect2).position.y >= (parts[&"settings"] as Rect2).end.y + float(BoardLayout.GAP_TIGHT) - 0.01, "%s: the tiles %s under Settings %s" % [label, parts[&"tray"], parts[&"settings"]])
	var high: Dictionary = _plan(Vector2(863.0, 355.0), Vector2i(6, 6), 1.0, {}, long_word)
	assert_eq(int(high[&"row_words"]), BoardLayout.WORDS_ALL, "a wing with room for three lines keeps every word")
	assert_true(int(_plan(PHONE, Vector2i(6, 6), 1.0)[&"row_words"]) > BoardLayout.WORDS_BARE, "and two lines keep Rewind's")


## A name lower than Levels stands beside its middle.
func test_a_low_name_stands_beside_the_middle_of_levels() -> void:
	var parts: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, {&"name": 24.0})[&"wing_parts"]
	assert_eq((parts[&"level_line"] as Rect2).get_center().y, (parts[&"levels"] as Rect2).get_center().y)


## What is read: the name and the help sentence at the wing's head, the
## readouts together at its foot, level with the last row of what is pressed.
func test_the_readouts_stand_at_the_wings_foot() -> void:
	for info: Dictionary in [{&"count": 20.0}, {&"count": 60.0, &"gauge": 24.0}, {&"count": 60.0, &"combo": 20.0, &"gauge": 24.0}] as Array[Dictionary]:
		var plan: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, info)
		var parts: Dictionary = plan[&"wing_parts"]
		var wing: Rect2 = plan[&"rects"][&"wing_left"]
		assert_false(plan.has(&"pane"), str(info))
		var last: StringName = &"gauge" if parts.has(&"gauge") else (&"combo_line" if parts.has(&"combo_line") else &"count_line")
		assert_true(absf((parts[last] as Rect2).end.y - wing.end.y) <= 0.01, "%s: %s ends at %s of %s" % [info, last, (parts[last] as Rect2).end.y, wing.end.y])
		# A name on two lines is higher than Levels: both start at the wing's top.
		assert_eq((parts[&"level_line"] as Rect2).position.y, wing.position.y, "the name beside Levels")
		assert_true((parts[&"help"] as Rect2).position.y - (parts[&"levels"] as Rect2).end.y <= float(BoardLayout.GAP) + 4.0, "%s: the help sentence right under the name" % info)
		assert_true((parts[&"help"] as Rect2).end.y <= (parts[&"count_line"] as Rect2).position.y, str(info))


## E1, E3: the gaps give way, then every gap is GAP_LEAST and the name no
## higher than Levels, before a single readout scrolls; the help sentence
## keeps two lines all the way.
func test_the_gaps_give_way_before_the_readouts_scroll() -> void:
	# 274 high: name 48, help 2 x 19 = 38, gauge 24, three gaps: 128 are left
	# with gaps of 12, 140 with 8, 150 with 6 and the name 44 high.
	var cases: Array = [
		[126.0, [], false], [128.0, [], false], [130.0, [&"gaps"], false], [140.0, [&"gaps"], false], [142.0, [&"gaps", &"tight_lines"], false],
		[150.0, [&"gaps", &"tight_lines"], false], [152.0, [&"gaps", &"tight_lines", &"wing_scroll"], true],
	]
	for case: Array in cases:
		var plan: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, {&"count": case[0], &"gauge": 24.0})
		var label: String = "readouts %.0f high: %s" % [case[0], plan[&"steps"]]
		assert_eq(plan[&"steps"], case[1], label)
		assert_eq(plan.has(&"pane"), case[2], label)
		var parts: Dictionary = plan[&"wing_parts"]
		var wing: Rect2 = plan[&"rects"][&"wing_left"]
		assert_true((parts[&"help"] as Rect2).size.y >= 38.0, label + ": two lines of help")
		if not case[2]:
			for id: StringName in READ:
				if parts.has(id):
					assert_true(wing.grow(0.01).encloses(parts[id]), "%s: %s %s in %s" % [label, id, parts[id], wing])


## THE HIGH GAUGE: a row for the gauge's numbers in height that only the gaps
## had: the help sentence keeps its lines, or three, nothing scrolls for it,
## and the board and what is pressed stay where they are.
func test_the_high_gauge_takes_the_gaps_and_no_line() -> void:
	# 274 high: name 48, three gaps of 12, gauge 24: 166 for the readouts and
	# the sentence, 152 with the high gauge (38), 170 with that and gaps of 6.
	var cases: Array = [
		[60.0, 0.0, 4, 38.0, 12.0, "room for four lines of help and for it"],
		[80.0, 0.0, 3, 38.0, 12.0, "it takes the fourth line's place, three stay"],
		[102.0, 0.0, 3, 38.0, 8.0, "the gaps had closed for a fourth line"],
		[106.0, 0.0, 3, 38.0, 8.0, "the gaps close for it"],
		[113.0, 0.0, 3, 38.0, 6.0, "they are the least there are"],
		[114.0, 0.0, 3, 24.0, 8.0, "three lines need the height"],
		[80.0, 76.0, 4, 38.0, 8.0, "a long sentence keeps its four lines"],
		[95.0, 76.0, 4, 24.0, 8.0, "and they need the height"],
		[150.0, 0.0, 2, 24.0, 6.0, "the gaps have closed for two lines"],
		[152.0, 0.0, 2, 24.0, 6.0, "the readouts scroll"],
	]
	for case: Array in cases:
		var low: Dictionary = {&"count": case[0], &"help_least": case[1], &"gauge": 24.0}
		var high: Dictionary = low.duplicate()
		high[&"gauge_tall"] = 38.0
		var plan: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, high)
		var still: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, low)
		var parts: Dictionary = plan[&"wing_parts"]
		var label: String = "readouts %.0f high, %s: %s" % [case[0], case[5], str(parts)]
		assert_eq((parts[&"gauge"] as Rect2).size.y, float(case[3]), label)
		assert_eq(roundi((parts[&"help"] as Rect2).size.y / 19.0), int(case[2]), label)
		# The smaller gaps are the one step it may cost.
		var steps: Array[StringName] = (still[&"steps"] as Array[StringName]).duplicate()
		if (parts[&"gauge"] as Rect2).size.y > 24.0 and float(case[4]) < 12.0 and not steps.has(&"gaps"):
			steps.append(&"gaps")
		assert_eq(plan[&"steps"], steps, label)
		assert_eq(plan.has(&"pane"), still.has(&"pane"), label)
		assert_eq(plan[&"rects"], still[&"rects"], label)
		for id: StringName in PRESSED + [&"levels"] as Array[StringName]:
			assert_eq(parts[id], still[&"wing_parts"][id], "%s: %s does not move" % [label, id])
		if not plan.has(&"pane"):
			var wing: Rect2 = plan[&"rects"][&"wing_left"]
			assert_near((parts[&"gauge"] as Rect2).end.y, wing.end.y, label + ": at the wing's foot", 0.01)
			assert_near((parts[&"gauge"] as Rect2).position.y - (parts[&"count_line"] as Rect2).end.y, float(case[4]), label + ": the gap over it", 0.01)
			assert_true((parts[&"count_line"] as Rect2).position.y - (parts[&"help"] as Rect2).end.y > float(case[4]) - 0.01, label + ": the gap under the sentence")


## E3: a sentence that needs more than the lines the wing has for it (the HUD
## asks for its height, &"help_least") takes the same steps, the last of them
## the pane the HUD then lets it grow over; the board, the tiles and every
## control stay where they are.
func test_a_long_sentence_makes_the_readouts_scroll() -> void:
	var readouts: Dictionary = {&"count": 130.0, &"gauge": 24.0}
	var still: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, readouts)
	assert_false(still.has(&"pane"), "two lines of help and the readouts have room (%s)" % str(still[&"steps"]))
	var has: float = (still[&"wing_parts"][&"help"] as Rect2).size.y
	assert_eq(has, 38.0)
	var asked: Dictionary = readouts.duplicate()
	asked[&"help_least"] = has
	assert_eq(_plan(PHONE, Vector2i(6, 6), 1.0, asked), still, "no more than it has: the same plan")
	asked[&"help_least"] = 64.0
	var long: Dictionary = _plan(PHONE, Vector2i(6, 6), 1.0, asked)
	assert_true(long.has(&"pane"), str(long[&"steps"]))
	assert_true((long[&"wing_parts"][&"help"] as Rect2).size.y + (long[&"pane"] as Rect2).size.y >= 64.0 + 19.0, "room for the sentence and a row of the readouts")
	assert_eq(long[&"rects"], still[&"rects"], "the board and the wings do not move")
	for id: StringName in [&"tray", &"row", &"pulse", &"flag", &"settings", &"levels"] as Array[StringName]:
		assert_eq(long[&"wing_parts"][id], still[&"wing_parts"][id], "%s does not move" % id)


## THE READOUTS SCROLL: only they. The needed combos lead the pane, so what
## the level asks for is seen without a finger; the score is what waits below.
func test_the_needed_combos_lead_the_scrolling_pane() -> void:
	var plan: Dictionary = _plan(PHONE, Vector2i(6, 6), 2.0, {&"count": 60.0, &"combo": 20.0, &"gauge": 12.0})
	assert_true(plan.has(&"pane"), str(plan[&"steps"]))
	var parts: Dictionary = plan[&"wing_parts"]
	var pane: Rect2 = plan[&"pane"]
	assert_eq((parts[&"combo_line"] as Rect2).position.y, pane.position.y, "the needed combos at the pane's top")
	assert_true((parts[&"count_line"] as Rect2).position.y >= (parts[&"combo_line"] as Rect2).end.y, "the count line under them")
	assert_true((parts[&"help"] as Rect2).end.y <= pane.position.y, "the help sentence stays above it")
	assert_true(plan[&"rects"][&"wing_left"].grow(0.01).encloses(pane), str(pane))
	assert_true(float(plan[&"pane_page"]) > pane.size.y, "there is something to scroll to")
	if not bool(plan[&"gauge_in_pane"]):
		assert_true((parts[&"gauge"] as Rect2).position.y >= pane.end.y, "the gauge under it")
	# Nothing scrolls: the count line first, as upright.
	plan = _plan(PHONE, Vector2i(6, 6), 1.0, {&"count": 60.0, &"combo": 20.0, &"gauge": 24.0})
	parts = plan[&"wing_parts"]
	assert_true((parts[&"count_line"] as Rect2).position.y < (parts[&"combo_line"] as Rect2).position.y, "in the usual order while all of it shows")


## E4, E5: the words under Levels and Settings are worth a second line of the
## level's name, which costs no height beside Levels, and a pixel of its
## type, never more.
func test_the_corner_words_are_worth_a_second_line() -> void:
	var most: int = BoardLayout.RANK_SECOND_LINE + BoardLayout.RANK_ONE_PX
	for rank: int in [0, BoardLayout.RANK_SECOND_LINE, most, most + 1] as Array[int]:
		var info: Callable = _info({&"name": 24.0})
		var ranked: Callable = func(width: float, levels_width: float, name_height: float) -> Dictionary:
			var out: Dictionary = info.call(width, levels_width, name_height)
			if levels_width > 44.0:
				out[&"rank"] = rank
				(out as Dictionary)[&"level_line"] = Vector2(maxf(1.0, width - levels_width - 8.0), minf(48.0, name_height))
			return out
		var plan: Dictionary = BoardLayout.plan(PHONE, SIDEWAYS, Vector2i(6, 6), 42, 1.0, _parts(ranked, _controls()))
		assert_eq(bool(plan[&"corner_words"]), rank <= most, "a name of rank %d beside the words" % rank)


## A lost particle's cross stands up to LOST_MARK_OUT of a cell past the
## grid. While the wings have width to give, neither comes nearer than that
## (level 5 at 752x290: the cross lay on the Hint button).
func test_a_lost_mark_has_room_beside_the_board() -> void:
	for view: Vector2 in [PHONE, Vector2(863.0, 355.0), Vector2(667.0, 325.0)] as Array[Vector2]:
		for grid: Vector2i in [Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(6, 6), Vector2i(9, 9), Vector2i(12, 10)] as Array[Vector2i]:
			for controls: Callable in [_controls(), _controls(1, 3, false, false)] as Array[Callable]:
				var plan: Dictionary = _plan(view, grid, 1.0, {}, controls)
				var board: Rect2 = plan[&"rects"][&"board"]
				var left: Rect2 = plan[&"rects"][&"wing_left"]
				var right: Rect2 = plan[&"rects"][&"wing_right"]
				var need: float = BoardLayout.LOST_MARK_OUT * float(plan[&"cell"]) + float(BoardLayout.GAP_LEAST)
				var label: String = "%s %s: board %s, wings %s and %s" % [view, grid, board, left, right]
				if left.size.x > BoardLayout.WING_W or right.size.x > BoardLayout.WING_W:
					assert_true(board.position.x - left.end.x >= need - 1.0, "%s: %.0f px free" % [label, need])
					assert_true(right.position.x - board.end.x >= need - 1.0, "%s: %.0f px free" % [label, need])


## E2: no wing costs the board a pixel: the cell is what the board has
## between two wings of WING_W at every font scale, whatever they hold.
func test_the_wings_never_cost_the_board_a_pixel() -> void:
	for grid: Vector2i in [Vector2i(3, 3), Vector2i(6, 6), Vector2i(10, 8), Vector2i(12, 8)] as Array[Vector2i]:
		var cells: Array[float] = []
		for font_scale: float in [1.0, 1.5, 2.0] as Array[float]:
			for controls: Callable in [_controls(4), _controls(1, 3, false, false)] as Array[Callable]:
				var plan: Dictionary = _plan(PHONE, grid, font_scale, {&"count": 90.0, &"combo": 40.0, &"gauge": 24.0}, controls)
				cells.append(float(plan[&"cell"]))
				var board: Rect2 = (plan[&"rects"][&"board"] as Rect2).grow(float(plan[&"margin"]) - 0.01)
				assert_false(board.intersects(plan[&"rects"][&"wing_left"]) or board.intersects(plan[&"rects"][&"wing_right"]), "%s at %.1f" % [grid, font_scale])
		for cell: float in cells:
			assert_eq(cell, cells[0], "%s: %s" % [grid, cells])
