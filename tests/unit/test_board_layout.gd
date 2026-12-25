extends "res://tests/test_base.gd"
## BoardLayout (spec 15.34 / 15.35, mobile audit design 2026-12-22 section E):
## the one plan for every size, stacked: upright phones and tablets, desktop
## windows; the wings of a phone held sideways are in test_layout_wings. The
## first rule (what is pressed is always whole in the window and never
## scrolls), the give-way order, what scrolls when all else has given way
## (the readouts, never the help sentence), the controls that give way before
## the board, THE RULE (stacked or wings), the cell's floors, the axis of the
## header, the right to left mirror, NO PULSE, and the constants hud.gd and
## game_board.gd alias. Views come from UiStyle.content_base_size(). The
## parts are stand-ins (tests/layout_parts.gd) with the real ones' sizes; the
## real ones are on the screen of tests/ui/test_controls_in_reach.gd (phones)
## and test_hud_layout_smoke.gd (every form).

const BoardLayout := preload("res://src/ui/board_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GameBoard := preload("res://src/main/game_board.gd")
const Hud := preload("res://src/ui/hud.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const LayoutParts := preload("res://tests/layout_parts.gd")

const UPRIGHT: StringName = UiStyle.FORM_UPRIGHT
const LAND: StringName = UiStyle.FORM_LANDSCAPE
const SIDEWAYS: StringName = UiStyle.FORM_SIDEWAYS

## The phones of the audit held upright, then small windows and tablets.
const PHONES: Array[Vector2] = [Vector2(402, 679), Vector2(390, 664), Vector2(412, 795), Vector2(360, 640), Vector2(375, 553), Vector2(320, 460)]
const UPRIGHT_SIZES: Array[Vector2] = [
	Vector2(402, 679), Vector2(390, 664), Vector2(412, 795), Vector2(360, 640), Vector2(375, 553), Vector2(320, 460),
	Vector2(360, 560), Vector2(360, 712), Vector2(375, 635), Vector2(430, 740), Vector2(344, 780), Vector2(768, 1024), Vector2(673, 841),
]
const LANDSCAPE_SIZES: Array[Vector2] = [
	Vector2(960, 540), Vector2(1024, 600), Vector2(1280, 720), Vector2(1024, 768), Vector2(1366, 1024), Vector2(1000, 1100),
]
const SIDEWAYS_SIZES: Array[Vector2] = [
	Vector2(568, 270), Vector2(667, 325), Vector2(740, 300), Vector2(752, 290), Vector2(863, 355), Vector2(870, 350),
]
const GRIDS: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 5), Vector2i(8, 8), Vector2i(10, 10), Vector2i(12, 10), Vector2i(12, 12)]
const SCALES: Array[float] = [0.8, 1.0, 1.5, 2.0]
## What is pressed, by rect id (stacked).
const PRESSED: Array[StringName] = [&"levels", &"flag", &"settings", &"row", &"row_2", &"row_3", &"pulse"]


func _view(size: Vector2, form: StringName) -> Vector2:
	return Vector2(UiStyle.content_base_size(size, 1.0, form))


func _plan(size: Vector2, form: StringName, grid: Vector2i, level: int, scale: float = 1.0, o: Dictionary = LayoutParts.LATE) -> Dictionary:
	var view: Vector2 = _view(size, form)
	return BoardLayout.plan(view, form, grid, level, scale, LayoutParts.parts(view, form, scale, o))


## A level like LATE without `without`, or with other values.
func _late(changes: Dictionary) -> Dictionary:
	var out: Dictionary = LayoutParts.LATE.duplicate()
	out.merge(changes, true)
	return out


## Every [size, form] of the matrix.
func _windows() -> Array:
	var out: Array = []
	for size: Vector2 in UPRIGHT_SIZES:
		out.append([size, UPRIGHT])
	for size: Vector2 in LANDSCAPE_SIZES:
		out.append([size, LAND])
	for size: Vector2 in SIDEWAYS_SIZES:
		out.append([size, SIDEWAYS])
	return out


## True when `steps` keeps `order` (each once, none out of order).
func _in_order(steps: Array, order: Array) -> bool:
	var at: int = -1
	for s: Variant in steps:
		var i: int = order.find(s)
		if i <= at:
			return false
		at = i
	return true


func _stacked_order() -> Array:
	return BoardLayout.UPRIGHT_STEPS + BoardLayout.STACKED_STEPS


# --- THE FIRST RULE (E1) ---------------------------------------------------

## What is pressed is whole in the window, a finger's target high, apart from
## everything else, and no pane holds it: at every size, grid and font scale,
## on an early level and on one with everything. Only a phone lower than any
## real one (a 320x460 window) may scroll the page, and there the readouts
## have given all they have.
func test_what_is_pressed_is_whole_in_the_window() -> void:
	for window: Array in _windows():
		var size: Vector2 = window[0]
		var form: StringName = window[1]
		var view: Vector2 = _view(size, form)
		for o: Dictionary in [LayoutParts.EARLY, LayoutParts.LATE] as Array[Dictionary]:
			for grid: Vector2i in GRIDS:
				for scale: float in SCALES:
					var plan: Dictionary = _plan(size, form, grid, 57, scale, o)
					var label: String = "%s %s, %s, font %.1f, %d tiles: %s" % [size, form, grid, scale, o[&"tiles"], plan[&"steps"]]
					assert_false((plan[&"steps"] as Array).has(&"page_scroll"), label)
					_check_rects(plan, view, label)
					_check_rects(BoardLayout.mirrored(plan, view.x), view, label + " mirrored")


func _check_rects(plan: Dictionary, view: Vector2, label: String) -> void:
	var rects: Dictionary = plan[&"rects"]
	if plan[&"arrangement"] == BoardLayout.WINGS:
		rects = (plan[&"wing_parts"] as Dictionary).duplicate()
		rects[&"board"] = plan[&"rects"][&"board"]
	var window: Rect2 = Rect2(Vector2.ZERO, view).grow(0.5)
	var pane: Rect2 = plan.get(&"pane", Rect2())
	var wrong: PackedStringArray = PackedStringArray()
	var ids: Array = rects.keys()
	for i: int in ids.size():
		var id: StringName = ids[i]
		var r: Rect2 = rects[id]
		var scrolls: bool = pane.has_area() and (id == &"count_line" or id == &"combo_line" or (id == &"gauge" and bool(plan.get(&"gauge_in_pane", false))))
		if not scrolls and not window.encloses(r):
			wrong.append("%s %s leaves the window" % [id, r])
		if (PRESSED.has(id) or id == &"tray") and (r.size.y < UiStyle.SIZE_TARGET - 0.01 or r.size.x < UiStyle.SIZE_TARGET - 0.01):
			wrong.append("%s %s is under the target" % [id, r])
		var shown: Rect2 = r.intersection(pane) if scrolls else r
		for j: int in range(i + 1, ids.size()):
			var other: Rect2 = rects[ids[j]]
			var other_scrolls: bool = pane.has_area() and (ids[j] == &"count_line" or ids[j] == &"combo_line" or (ids[j] == &"gauge" and bool(plan.get(&"gauge_in_pane", false))))
			if scrolls and other_scrolls:
				continue
			if other_scrolls:
				other = other.intersection(pane)
			if shown.has_area() and other.has_area() and shown.grow(-0.5).intersects(other.grow(-0.5)):
				wrong.append("%s over %s" % [id, ids[j]])
		if pane.has_area() and not scrolls and pane.grow(-0.5).intersects(r.grow(-0.5)):
			wrong.append("%s in the readouts' pane" % id)
	assert_eq(wrong, PackedStringArray(), label)


## THE CONTROLS GIVE WAY FIRST: the scales tried go down to 1.0, where a
## round button is 44; a font scale at or under 1.0 is the only one tried.
func test_control_scales() -> void:
	assert_eq(BoardLayout.control_scales(1.0), [1.0] as Array[float])
	assert_eq(BoardLayout.control_scales(0.8), [0.8] as Array[float])
	assert_eq(BoardLayout.control_scales(1.5), [1.5, 1.25, 1.0] as Array[float])
	assert_eq(BoardLayout.control_scales(2.0), [2.0, 1.75, 1.5, 1.25, 1.0] as Array[float])
	assert_eq(BoardLayout.control_scales(1.6), [1.6, 1.5, 1.25, 1.0] as Array[float])


## They grow with the text only while nothing else gives way for it: a phone
## with everything on it keeps them at 44 and its board as large as it can;
## a tablet has the room and lets them grow.
func test_the_controls_grow_only_where_it_costs_nothing() -> void:
	for size: Vector2 in PHONES:
		var phone: Dictionary = _plan(size, UPRIGHT, Vector2i(10, 10), 62, 2.0)
		assert_eq(float(phone[&"control_scale"]), 1.0, "%s: %s" % [size, phone[&"steps"]])
	for scale: float in [1.5, 2.0] as Array[float]:
		var tall: Dictionary = _plan(Vector2(430, 932), UPRIGHT, Vector2i(3, 3), 4, scale, LayoutParts.EARLY)
		assert_true(float(tall[&"control_scale"]) > 1.0, "an early level on a tall phone has room for larger ones (%s)" % tall[&"control_scale"])
		assert_true((tall[&"steps"] as Array).all(func(s: StringName) -> bool: return BoardLayout.EASY_STEPS.has(s)), "and nothing else gave way (%s)" % [tall[&"steps"]])
	var tablet: Dictionary = _plan(Vector2(768, 1024), UPRIGHT, Vector2i(3, 3), 4, 2.0, LayoutParts.EARLY)
	assert_eq(float(tablet[&"control_scale"]), 2.0, "a tablet lets them grow whole")


## E5: a word stands under every round icon where that costs nothing, all of
## a row or none; where the words would cost the board a pixel or the name
## more than a pixel of its type, they are not shown. (A second line of the
## name is no cost: test_the_corner_words_are_worth_a_second_line().)
func test_words_under_the_icons_cost_nothing() -> void:
	var worded: int = 0
	for size: Vector2 in UPRIGHT_SIZES:
		for grid: Vector2i in GRIDS:
			for o: Dictionary in [LayoutParts.EARLY, LayoutParts.LATE] as Array[Dictionary]:
				var view: Vector2 = _view(size, UPRIGHT)
				var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0, o)
				var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, grid, 57, 1.0, parts)
				var bare: Dictionary = parts.duplicate()
				bare[&"controls"] = func(scale: float, _corner: bool, _row: int) -> Dictionary: return (parts[&"controls"] as Callable).call(scale, false, BoardLayout.WORDS_NONE)
				var without: Dictionary = BoardLayout.plan(view, UPRIGHT, grid, 57, 1.0, bare)
				var label: String = "%s %s, %d tiles" % [size, grid, o[&"tiles"]]
				assert_eq(plan[&"cell"], without[&"cell"], label + ": the words cost no pixel")
				assert_eq(plan[&"steps"], without[&"steps"], label + ": and no step")
				assert_true(int(plan[&"rank"]) <= maxi(int(without[&"rank"]), BoardLayout.RANK_SECOND_LINE) + BoardLayout.RANK_ONE_PX, label + ": and the name a pixel of its type at most")
				if int(plan[&"row_words"]) == BoardLayout.WORDS_ALL:
					worded += 1
	assert_true(worded > UPRIGHT_SIZES.size(), "most of them have their words (%d)" % worded)


## E5: nor do they cost the readouts. Longer words (Russian, or Notes in the
## row) put the round buttons on two lines, and those plans have the same cell
## and the same steps as the one without words where A WHOLE LINE spent two px
## of the cell to show more of the readouts: the words were taken, and level 55
## on an iPhone SE showed one line of its header instead of three (fourth
## review, 2026-12-24).
func test_words_under_the_icons_never_cost_the_readouts() -> void:
	var bare_only: int = 0
	var scrolled: int = 0
	for size: Vector2 in [Vector2(375.0, 553.0), Vector2(376.0, 540.0), Vector2(360.0, 560.0), Vector2(360.0, 640.0), Vector2(402.0, 679.0)] as Array[Vector2]:
		for grid: Vector2i in GRIDS:
			for scale: float in [1.0, 1.2, 1.5] as Array[float]:
				var parts: Dictionary = LayoutParts.parts(size, UPRIGHT, scale, LayoutParts.LATE)
				var short: Callable = parts[&"controls"]
				parts[&"controls"] = func(side: float, corner: bool, row: int) -> Dictionary:
					var out: Dictionary = (short.call(side, corner, row) as Dictionary).duplicate()
					var line: Vector2 = (short.call(side, corner, BoardLayout.WORDS_NONE) as Dictionary)[&"row_upright"]
					out[&"row_upright"] = line if row == BoardLayout.WORDS_NONE or row == BoardLayout.WORDS_BARE else Vector2(line.x, 2.0 * 44.0 * maxf(1.0, side) + 8.0)
					return out
				var plan: Dictionary = BoardLayout.plan(size, UPRIGHT, grid, 57, scale, parts)
				var bare: Dictionary = parts.duplicate()
				bare[&"controls"] = func(side: float, _corner: bool, _row: int) -> Dictionary: return (parts[&"controls"] as Callable).call(side, false, BoardLayout.WORDS_NONE)
				var without: Dictionary = BoardLayout.plan(size, UPRIGHT, grid, 57, scale, bare)
				var label: String = "%s %s, font %.1f" % [size, grid, scale]
				assert_true(_shown(plan) >= _shown(without) - 0.5, "%s: %.0f of %.0f px of the readouts seen with words" % [label, _shown(plan), _shown(without)])
				assert_true(float(plan[&"cell"]) >= float(without[&"cell"]) - 0.01, "%s: a %.0f px cell of %.0f" % [label, plan[&"cell"], without[&"cell"]])
				scrolled += 1 if without.has(&"pane") else 0
				bare_only += 1 if int(plan[&"row_words"]) == BoardLayout.WORDS_NONE else 0
	assert_true(scrolled > 0 and bare_only > 0, "some of them scroll (%d) and some go without words (%d)" % [scrolled, bare_only])


## The height of the readouts a plan shows; INF where they stand still.
func _shown(plan: Dictionary) -> float:
	return (plan[&"pane"] as Rect2).size.y if BoardLayout.readouts_scroll(plan) else INF


## E5: a row of icons has all its words or none, but for To wave 1: where the
## row is too narrow for its word too, it alone goes without (beside Rewind,
## which says what the pair does).
func test_to_wave_1_is_the_first_to_go_without_its_word() -> void:
	var seen: Dictionary[int, int] = {}
	for width: float in [344.0, 360.0, 375.0, 402.0] as Array[float]:
		var view: Vector2 = _view(Vector2(width, 679.0), UPRIGHT)
		var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0, LayoutParts.LATE)
		var room: float = view.x - 20.0
		var all_w: float = ((parts[&"controls"] as Callable).call(1.0, false, BoardLayout.WORDS_ALL)[&"row_upright"] as Vector2).y
		var main_w: float = ((parts[&"controls"] as Callable).call(1.0, false, BoardLayout.WORDS_MAIN)[&"row_upright"] as Vector2).y
		var expected: int = BoardLayout.WORDS_ALL if all_w <= 44.5 else (BoardLayout.WORDS_MAIN if main_w <= 44.5 else BoardLayout.WORDS_NONE)
		var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(10, 10), 57, 1.0, parts)
		assert_eq(int(plan[&"row_words"]), expected, "%s points of room for the row" % room)
		seen[expected] = int(seen.get(expected, 0)) + 1
	assert_true(seen.has(BoardLayout.WORDS_MAIN) and seen.has(BoardLayout.WORDS_ALL), "both cases are met (%s)" % str(seen))


## E5: Rewind's word goes last, and only where a line of buttons less gives
## the board a larger cell or lets the readouts stand still.
func test_rewinds_word_goes_only_for_the_board() -> void:
	var view: Vector2 = _view(Vector2(360.0, 640.0), UPRIGHT)
	var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0, LayoutParts.LATE)
	var long_word: Dictionary = parts.duplicate()
	long_word[&"controls"] = func(scale: float, corner: bool, words: int) -> Dictionary:
		var out: Dictionary = (parts[&"controls"] as Callable).call(scale, corner, words) as Dictionary
		out[&"row_upright"] = Vector2(330.0, 44.0 if words == BoardLayout.WORDS_BARE else 96.0) * maxf(1.0, scale)
		return out
	# Nine rows: the height sets the cell.
	var tall: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 9), 57, 1.0, long_word)
	var two_lines: Dictionary = long_word.duplicate()
	two_lines[&"controls"] = func(scale: float, corner: bool, words: int) -> Dictionary: return (long_word[&"controls"] as Callable).call(scale, corner, maxi(words, BoardLayout.WORDS_NONE))
	var without: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 9), 57, 1.0, two_lines)
	assert_eq(int(tall[&"row_words"]), BoardLayout.WORDS_BARE)
	assert_true(float(tall[&"cell"]) > float(without[&"cell"]), "the line it saves is the board's (%s, with the word %s)" % [tall[&"cell"], without[&"cell"]])
	# Eleven rows: the cell is at its least either way, and the readouts
	# scroll with two lines of buttons, not with one.
	assert_true(BoardLayout.plan(view, UPRIGHT, Vector2i(8, 11), 57, 1.0, two_lines).has(&"pane"))
	var still: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 11), 57, 1.0, long_word)
	assert_eq(int(still[&"row_words"]), BoardLayout.WORDS_BARE)
	assert_false(still.has(&"pane"), "nothing scrolls")
	# Three rows: the width sets it, and every word stays.
	var low: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 3), 57, 1.0, long_word)
	assert_eq(int(low[&"row_words"]), BoardLayout.WORDS_ALL, "nothing to win: nothing goes")
	# A row that is one line anyway never loses the word.
	var plain: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 11), 57, 1.0, parts)
	assert_true(int(plain[&"row_words"]) >= BoardLayout.WORDS_NONE)


## E4, E5: beside the corner buttons a second line of the level's name costs
## no height, and a pixel less of its type is hard to see, so the words under
## Levels and Settings are worth both, and never more.
func test_the_corner_words_are_worth_a_second_line() -> void:
	assert_near(1.0 - Hud.TWO_LINES_BESIDE, float(BoardLayout.RANK_SECOND_LINE) / 100.0, "the HUD ranks a name on two lines with this", 0.001)
	var most: int = BoardLayout.RANK_SECOND_LINE + BoardLayout.RANK_ONE_PX
	for lines_worth: float in [1.0, Hud.TWO_LINES_BESIDE] as Array[float]:
		var full: int = roundi(100.0 * (1.0 - lines_worth))
		assert_true(roundi(100.0 * (1.0 - lines_worth * 17.0 / 18.0)) <= full + BoardLayout.RANK_ONE_PX, "17 px for 18 is one pixel less")
		assert_true(roundi(100.0 * (1.0 - lines_worth * 16.0 / 18.0)) > full + BoardLayout.RANK_ONE_PX, "16 px for 18 is more than that")
	var view: Vector2 = _view(Vector2(402, 679), UPRIGHT)
	for rank: int in [0, BoardLayout.RANK_SECOND_LINE, most, most + 1] as Array[int]:
		var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0, LayoutParts.LATE)
		# Without the words the name stands on one line.
		var bare_span: float = view.x - 20.0 - 44.0 - 44.0 - 58.0 - 24.0
		parts[&"corner_text"] = func(width: float, _height: float, with_combos: bool) -> Dictionary:
			if with_combos:
				return {}
			return {&"level": Vector2(minf(width, 190.0), 24.0), &"rank": 0} if width >= bare_span - 0.5 else {&"level": Vector2(minf(width, 140.0), 44.0), &"rank": rank}
		var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(10, 10), 57, 1.0, parts)
		assert_true((plan[&"steps"] as Array).has(&"level_line_in_corners"), "the name is in the corner row (%s)" % str(plan[&"steps"]))
		assert_eq(bool(plan[&"corner_words"]), rank <= most, "a name of rank %d beside the words" % rank)


# --- GIVE-WAY --------------------------------------------------------------

func test_the_steps_and_their_order() -> void:
	assert_eq(BoardLayout.STACKED_STEPS, [&"key_line", &"gaps", &"level_line_in_corners", &"combo_in_corners", &"help_one_line", &"board_margins", &"tray_low", &"tight_lines", &"cell_to_floor", &"header_scroll", &"cell_to_least", &"page_scroll"] as Array[StringName])
	assert_eq(BoardLayout.WINGS_STEPS, [&"gaps", &"tight_lines", &"wing_scroll"] as Array[StringName])
	assert_eq(BoardLayout.UPRIGHT_STEPS, [&"tray_row"] as Array[StringName])
	var seen: Dictionary = {}
	var o: Dictionary = _late({&"key_line": true})
	for size: Vector2 in UPRIGHT_SIZES + LANDSCAPE_SIZES:
		var form: StringName = UPRIGHT if UPRIGHT_SIZES.has(size) else LAND
		for grid: Vector2i in GRIDS:
			for level: int in [22, 40, 57]:
				for scale: float in SCALES:
					var plan: Dictionary = _plan(size, form, grid, level, scale, o)
					if plan[&"arrangement"] != BoardLayout.STACKED:
						continue
					var steps: Array = plan[&"steps"]
					assert_true(_in_order(steps, _stacked_order()), "%s %s level %d, font %.1f: %s" % [size, grid, level, scale, steps])
					for step: StringName in steps:
						seen[step] = true
	for step: StringName in BoardLayout.STACKED_STEPS:
		if step != &"page_scroll":
			assert_true(seen.has(step), "%s is taken somewhere (%s)" % [step, seen.keys()])


## The header gives way before the board: at font scale 1.0 on the phones of
## the audit no board under its width limit keeps a gap, a line of its own
## for the name or a free margin.
func test_the_header_gives_way_before_the_board() -> void:
	for size: Vector2 in PHONES:
		var view: Vector2 = _view(size, UPRIGHT)
		for grid: Vector2i in GRIDS:
			var plan: Dictionary = _plan(size, UPRIGHT, grid, 57)
			var width_cell: float = floorf(view.x / (float(grid.x) + 2.0 * BoardLayout.LOST_MARK_REACH))
			var steps: Array = plan[&"steps"]
			if float(plan[&"cell"]) >= minf(width_cell, BoardLayout.MAX_CELL):
				continue
			for step: StringName in [&"gaps", &"level_line_in_corners", &"board_margins", &"cell_to_floor"] as Array[StringName]:
				assert_true(steps.has(step), "%s %s: a %.0f px cell under %.0f after %s" % [size, grid, plan[&"cell"], width_cell, steps])


## E3: the help sentence has its two lines at font scale 1.0 in every window
## of the matrix, whatever else gives way; one line only at a larger scale
## (it is written in its short forms there).
func test_the_help_sentence_has_two_lines_at_font_scale_one() -> void:
	var one_line: int = 0
	for window: Array in _windows():
		for grid: Vector2i in GRIDS:
			for scale: float in SCALES:
				var plan: Dictionary = _plan(window[0], window[1], grid, 62, scale)
				var rects: Dictionary = plan[&"wing_parts"] if plan[&"arrangement"] == BoardLayout.WINGS else plan[&"rects"]
				var high: float = (rects[&"help"] as Rect2).size.y
				var label: String = "%s %s %s, font %.1f: %.0f high, %s" % [window[0], window[1], grid, scale, high, plan[&"steps"]]
				if scale <= 1.0 or plan[&"arrangement"] == BoardLayout.WINGS:
					assert_true(high >= roundf(38.0 * scale) - 1.0, label)
				else:
					assert_true(high >= roundf(19.0 * scale) - 1.0, label)
					one_line += 1 if high < roundf(38.0 * scale) - 1.0 else 0
	assert_true(one_line > 0, "a larger type gives a line back somewhere (%d)" % one_line)


## THE READOUTS SCROLL (header_scroll): only the count line and the needed
## combos, in a pane of at least one row; the help sentence, the gauge, the
## board and everything pressed stand outside it. At font scale 1.0 only
## before the cell would go under CELL_MIN; at a larger one before it goes
## under the level's floor. The combos lead.
func test_only_the_readouts_scroll() -> void:
	var scrolled: int = 0
	for size: Vector2 in PHONES:
		for grid: Vector2i in GRIDS:
			for level: int in [40, 57]:
				for scale: float in SCALES:
					var plan: Dictionary = _plan(size, UPRIGHT, grid, level, scale)
					var label: String = "%s %s level %d, font %.1f: %s, cell %s" % [size, grid, level, scale, plan[&"steps"], plan[&"cell"]]
					assert_eq(BoardLayout.readouts_scroll(plan), (plan[&"steps"] as Array).has(&"header_scroll"), label)
					if not BoardLayout.readouts_scroll(plan):
						continue
					scrolled += 1
					var pane: Rect2 = plan[&"pane"]
					var rects: Dictionary = plan[&"rects"]
					assert_true(pane.size.y >= 23.0 * scale - 0.01, "%s: a row of them shows (%s)" % [label, pane])
					assert_true(float(plan[&"pane_page"]) > pane.size.y, label + ": there is more to scroll to")
					assert_true((rects[&"help"] as Rect2).position.y >= pane.end.y - 0.01, label + ": the help sentence is under the pane")
					assert_true((rects[&"gauge"] as Rect2).position.y >= (rects[&"help"] as Rect2).end.y, label + ": and the gauge under it")
					assert_true(float(plan[&"cell"]) <= (BoardLayout.CELL_MIN if scale <= 1.0 else float(plan[&"floor"])) + 0.01, label + ": only for a board at its floor")
					if rects.has(&"combo_line") and not (plan[&"steps"] as Array).has(&"combo_in_corners"):
						assert_true(plan[&"combo_first"], label)
						assert_eq((rects[&"combo_line"] as Rect2).position.y, pane.position.y, label + ": what the level asks for leads")
						assert_true((rects[&"count_line"] as Rect2).position.y >= (rects[&"combo_line"] as Rect2).end.y, label)
	assert_true(scrolled > 0, "some of them scroll")


## A WHOLE LINE: on an iPhone SE in Safari (375x553) the header of levels 57 to
## 61 and 63 scrolled for 9 px, and level 62's "NEXT WAVE 1 of 2" was cut
## through its middle (fourth phone round). Two px of the cell come first, as
## far as the 22 the sideways form allows too: they show all the readouts and
## nothing scrolls, or the pane ends where a line of them ends.
func test_two_px_of_the_cell_show_whole_lines_of_the_readouts() -> void:
	var still: int = 0
	var whole: int = 0
	for size: Vector2 in [Vector2(375.0, 553.0), Vector2(360.0, 560.0), Vector2(376.0, 540.0), Vector2(360.0, 580.0), Vector2(390.0, 664.0), Vector2(412.0, 795.0)] as Array[Vector2]:
		for grid: Vector2i in GRIDS:
			for scale: float in SCALES:
				for late: Dictionary in [LayoutParts.LATE, LayoutParts.LATE.merged({&"combo": false}, true)] as Array[Dictionary]:
					var parts: Dictionary = LayoutParts.parts(size, UPRIGHT, scale, late)
					var plan: Dictionary = BoardLayout.plan(size, UPRIGHT, grid, 57, scale, parts)
					var label: String = "%s %s, font %.1f: %s, cell %s" % [size, grid, scale, plan[&"steps"], plan[&"cell"]]
					var cell: float = plan[&"cell"]
					# The cell the readouts scroll for.
					var least: float = minf(float(plan[&"floor"]), INF if scale > 1.0 else BoardLayout.CELL_MIN)
					if not BoardLayout.readouts_scroll(plan):
						still += 1 if cell < least and cell >= least - BoardLayout.CELL_GIVES else 0
						continue
					var shown: float = (plan[&"pane"] as Rect2).size.y
					var ends: Array[float] = []
					ends.assign(plan[&"pane_ends"])
					assert_near(ends[ends.size() - 1], float(plan[&"pane_page"]), label + ": the last line ends the page", 0.01)
					if ends.any(func(end: float) -> bool: return absf(end - shown) < 1.0):
						whole += 1
						continue
					# Cut: the next whole line costs more than two px a row, or
					# takes the cell under 22.
					var next: float = INF
					for end: float in ends:
						if end > shown:
							next = minf(next, end)
					var after: float = cell - (next - shown) / float(grid.y)
					assert_true(after < maxf(BoardLayout.CELL_MIN_SIDEWAYS, least - BoardLayout.CELL_GIVES) + 0.01, "%s: a line cut at %.0f of %s, %.1f px a row away" % [label, shown, ends, (next - shown) / float(grid.y)])
	assert_true(still > 0, "the readouts stand still where two px a row are enough (%d)" % still)
	assert_true(whole > 0, "a pane ends where a line ends (%d)" % whole)


## THE SENTENCE BORROWS: at a larger type the help sentence gives its second
## line to the board (help_one_line) and takes it from the readouts while it
## needs it. Where they stood still there was nothing to take: a long sentence
## was written in one line of a smaller type, level 47's opening line at
## 390x664 and font 2.0 in 18 px of 28, level 35's in Russian in 14 (fourth
## review, 2026-12-24). So they stand in a pane there too, whole.
func test_a_sentence_of_one_line_can_borrow_from_the_readouts() -> void:
	var still: int = 0
	var short: int = 0
	for size: Vector2 in [Vector2(375.0, 553.0), Vector2(360.0, 560.0), Vector2(376.0, 540.0), Vector2(360.0, 580.0), Vector2(390.0, 664.0), Vector2(402.0, 679.0), Vector2(412.0, 795.0)] as Array[Vector2]:
		for grid: Vector2i in GRIDS:
			for scale: float in [1.2, 1.5, 2.0] as Array[float]:
				for late: Dictionary in [LayoutParts.LATE, LayoutParts.LATE.merged({&"combo": false}, true)] as Array[Dictionary]:
					var parts: Dictionary = LayoutParts.parts(size, UPRIGHT, scale, late)
					var plan: Dictionary = BoardLayout.plan(size, UPRIGHT, grid, 57, scale, parts)
					var label: String = "%s %s, font %.1f: %s, cell %s" % [size, grid, scale, plan[&"steps"], plan[&"cell"]]
					if not (plan[&"steps"] as Array).has(&"help_one_line"):
						assert_eq(plan.has(&"pane"), BoardLayout.readouts_scroll(plan), label + ": both lines, no pane without need")
						continue
					assert_true(plan.has(&"pane"), label)
					if not plan.has(&"pane"):
						continue
					var gives: float = (plan[&"pane"] as Rect2).size.y - float(parts[&"pane_least"])
					if BoardLayout.readouts_scroll(plan):
						short += 1 if gives < (parts[&"help_one"] as Vector2).y - 1.0 else 0
						continue
					still += 1
					assert_near((plan[&"pane"] as Rect2).size.y, float(plan[&"pane_page"]), label + ": whole", 0.01)
					assert_true(gives >= (parts[&"help_one"] as Vector2).y - 1.0, "%s: %.0f px to take" % [label, gives])
	assert_true(still > 10, "many of them stand still (%d)" % still)
	assert_true(short < still, "only readouts that scroll already have less to give (%d)" % short)


## The cell's last floor (cell_to_least): only once the readouts have given
## all they have, and never under CELL_LEAST; no phone scrolls the page.
func test_the_cell_gives_way_last() -> void:
	var least: int = 0
	for size: Vector2 in UPRIGHT_SIZES:
		for grid: Vector2i in GRIDS:
			for level: int in [4, 40, 57]:
				for scale: float in SCALES:
					var plan: Dictionary = _plan(size, UPRIGHT, grid, level, scale)
					var steps: Array = plan[&"steps"]
					var cell: float = plan[&"cell"]
					var label: String = "%s %s level %d, font %.1f: %s" % [size, grid, level, scale, steps]
					assert_true(cell >= BoardLayout.CELL_LEAST and cell <= BoardLayout.MAX_CELL, "%s: a %.0f px cell" % [label, cell])
					assert_eq(cell < minf(float(plan[&"floor"]), floorf(_view(size, UPRIGHT).x / (float(grid.x) + 0.9))) - 0.01, steps.has(&"cell_to_least"), "%s: a %.0f px cell of %.0f" % [label, cell, plan[&"floor"]])
					if steps.has(&"cell_to_least"):
						least += 1
						assert_false(steps.has(&"page_scroll"), label)
	assert_true(least > 0, "some take it (%d)" % least)
	# A window under any phone's size is the one that scrolls the page.
	var tiny: Dictionary = _plan(Vector2(320, 540), UPRIGHT, Vector2i(12, 12), 62, 2.0)
	var view: Vector2 = Vector2(320, 300)
	tiny = BoardLayout.plan(view, UPRIGHT, Vector2i(12, 12), 62, 2.0, LayoutParts.parts(view, UPRIGHT, 2.0, LayoutParts.LATE))
	assert_true((tiny[&"steps"] as Array).has(&"page_scroll"), str(tiny[&"steps"]))
	assert_eq(float(tiny[&"cell"]), BoardLayout.CELL_LEAST)


## E4: two lines of the name's type are a little taller than a corner button.
## Their ink is not: the block may reach NAME_OVERHANG past the buttons above
## and below, and still nothing is near it.
func test_the_name_may_stand_a_little_past_the_corner_buttons() -> void:
	var view: Vector2 = _view(Vector2(402, 679), UPRIGHT)
	var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0, LayoutParts.LATE)
	var asked: Array[float] = []
	parts[&"corner_text"] = func(width: float, height: float, with_combos: bool) -> Dictionary:
		asked.append(height)
		return {} if with_combos else {&"level": Vector2(minf(width, 130.0), minf(48.0, height)), &"rank": 0}
	var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(10, 10), 57, 1.0, parts)
	assert_true((plan[&"steps"] as Array).has(&"level_line_in_corners"), str(plan[&"steps"]))
	for height: float in asked:
		assert_near(height, 44.0 + 2.0 * BoardLayout.NAME_OVERHANG)
	var rects: Dictionary = plan[&"rects"]
	var level: Rect2 = rects[&"level_line"]
	var levels: Rect2 = rects[&"levels"]
	assert_near(level.size.y, 48.0, "both lines in the name's own type")
	assert_near(level.get_center().y, levels.get_center().y, "on the buttons' middle")
	assert_true(level.position.y >= BoardLayout.EDGE_UPRIGHT - BoardLayout.NAME_OVERHANG - 0.01 and level.end.y <= levels.end.y + BoardLayout.NAME_OVERHANG + 0.01, str(level))
	for id: StringName in rects:
		if id != &"level_line":
			assert_false(level.grow(3.5).intersects(rects[id]), "%s stays clear of the name" % id)


## The needed combos stand under the name in the corner row where both fit
## (combo_in_corners), the first of the readouts to leave the header.
func test_the_combos_join_the_name_where_both_fit() -> void:
	var one: Dictionary = _late({&"name": 120.0})
	var view: Vector2 = _view(Vector2(768, 1024), UPRIGHT)
	var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0, one)
	parts[&"combo_line"] = Vector2(180.0, 18.0)
	parts[&"corner_text"] = func(_width: float, _height: float, with_combos: bool) -> Dictionary:
		var out: Dictionary = {&"level": Vector2(120.0, 24.0), &"rank": 0}
		if with_combos:
			out[&"combo"] = Vector2(180.0, 18.0)
		return out
	var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(12, 12), 62, 1.0, parts)
	var rects: Dictionary = plan[&"rects"]
	assert_true((plan[&"steps"] as Array).has(&"combo_in_corners"), str(plan[&"steps"]))
	assert_true(plan[&"combo_first"], "read before the count line, as it is seen")
	assert_eq((rects[&"combo_line"] as Rect2).position.y, (rects[&"level_line"] as Rect2).end.y, "under the name")
	for id: StringName in [&"level_line", &"combo_line"] as Array[StringName]:
		var r: Rect2 = rects[id]
		assert_true(r.position.x >= (rects[&"levels"] as Rect2).end.x and r.end.x <= (rects[&"flag"] as Rect2).position.x, "%s between Levels and the flag" % id)
		assert_true(r.position.y >= (rects[&"levels"] as Rect2).position.y - 0.01 and r.end.y <= (rects[&"levels"] as Rect2).end.y + 0.01, "%s in the corner row" % id)


## BOARD MARGINS: upright, after the header has given way, the board's free
## margin above and below gives way before the cell does, only as far as
## needed; the plan says what is left of it. Landscape keeps its margins.
func test_the_board_margins_give_way_before_the_cell() -> void:
	var taken: int = 0
	for size: Vector2 in UPRIGHT_SIZES:
		for grid: Vector2i in GRIDS:
			for level: int in [40, 57]:
				var plan: Dictionary = _plan(size, UPRIGHT, grid, level)
				var steps: Array = plan[&"steps"]
				var cell: float = plan[&"cell"]
				var m: float = plan[&"margin"]
				var label: String = "%s %s level %d: %s, cell %.0f, margin %.1f" % [size, grid, level, steps, cell, m]
				if not steps.has(&"board_margins"):
					assert_near(m, BoardLayout.LOST_MARK_REACH * cell, label, 0.01)
					continue
				taken += 1
				assert_true(m >= 0.0 and m <= BoardLayout.LOST_MARK_REACH * cell + 0.01, label)
				assert_false(steps.has(&"cell_to_floor") and m >= float(grid.y) / 2.0, label + ": the cell gives way only once the margin is gone")
	assert_true(taken > 0)
	for size: Vector2 in LANDSCAPE_SIZES:
		for grid: Vector2i in GRIDS:
			var plan: Dictionary = _plan(size, LAND, grid, 57)
			assert_false((plan[&"steps"] as Array).has(&"board_margins"), "%s %s" % [size, grid])
			assert_near(float(plan[&"margin"]), BoardLayout.margin(_view(size, LAND), LAND, float(plan[&"cell"])), "%s %s" % [size, grid], 0.01)


## The tiles are as low as Pulse (tray_low) and every gap is GAP_LEAST
## (tight_lines) only for a cell under FLOOR, a finger's target.
func test_tiles_and_lines_tighten_only_for_a_small_cell() -> void:
	for size: Vector2 in UPRIGHT_SIZES:
		for grid: Vector2i in GRIDS:
			var plan: Dictionary = _plan(size, UPRIGHT, grid, 57)
			var steps: Array = plan[&"steps"]
			if steps.has(&"tray_low") or steps.has(&"tight_lines"):
				assert_true(float(plan[&"cell"]) <= BoardLayout.FLOOR + 0.01 or float(plan[&"margin"]) > 0.0, "%s %s: a %.0f px cell after %s" % [size, grid, plan[&"cell"], steps])
			if steps.has(&"tray_low"):
				var holds: Dictionary = plan[&"row_holds"]
				var tray: Rect2 = plan[&"rects"][holds.find_key(&"tray")]
				assert_eq(tray.size.y, 56.0, "%s %s: as low as Pulse" % [size, grid])


# --- THE RULE --------------------------------------------------------------

## THE RULE (spec 15.34 as amended 2026-12-03, owner): the pure choice.
func test_prefers_wings() -> void:
	assert_eq(BoardLayout.WINGS_CELL_SHARE, 0.8)
	assert_eq(BoardLayout.WINGS_AFTER_STEPS, [&"key_line", &"gaps"] as Array[StringName])
	assert_eq(BoardLayout.WINGS_STEP_GAIN, 1.15)
	var none: Array = []
	var gaps: Array = [&"key_line", &"gaps"]
	var past: Array = [&"key_line", &"gaps", &"level_line_in_corners"]
	assert_true(BoardLayout.prefers_wings(45.0, 62.0, 44.0, none), "level 47 at 1024x768: 45 is under 0.8 x 62")
	assert_true(BoardLayout.prefers_wings(45.0, 56.0, 44.0, [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line"]), "level 48 at 1024x768: steps past gaps")
	assert_false(BoardLayout.prefers_wings(45.0, 48.0, 44.0, past), "a step past gaps with a gain under 1.15 stays stacked")
	assert_false(BoardLayout.prefers_wings(45.0, 46.0, 44.0, past), "1024x768 font 1.5 level 38: 46 against 45 after a step stays stacked")
	assert_true(BoardLayout.prefers_wings(50.0, 60.0, 44.0, past), "a 1.2x gain after a step past gaps: wings")
	assert_false(BoardLayout.prefers_wings(50.0, 60.0, 44.0, gaps), "the same 1.2x gain with key_line and gaps only: stacked")
	assert_true(BoardLayout.prefers_wings(50.0, 57.5, 44.0, past), "exactly 1.15x after a step: wings")
	assert_false(BoardLayout.prefers_wings(50.0, 57.4, 44.0, past), "just under 1.15x after a step: stacked")
	assert_true(BoardLayout.prefers_wings(79.0, 100.0, 44.0, none), "a 0.79 share: wings, no step needed")
	assert_false(BoardLayout.prefers_wings(45.0, 48.0, 44.0, gaps), "key_line and gaps alone do not send it to the wings")
	assert_false(BoardLayout.prefers_wings(55.0, 66.0, 44.0, none), "55 is over 0.8 x 66 (52.8): stacked")
	assert_true(BoardLayout.prefers_wings(52.0, 66.0, 44.0, none), "52 is under 52.8: wings")
	assert_false(BoardLayout.prefers_wings(48.0, 60.0, 44.0, none), "exactly 0.8 of the wings cell: stacked")
	assert_true(BoardLayout.prefers_wings(40.0, 42.0, 44.0, none), "under the floor the larger cell wins, as before")
	assert_true(BoardLayout.prefers_wings(41.0, 42.0, 44.0, past), "under the floor no gain is asked, after a step too (1024x768 font 1.5, levels 47-54)")
	assert_false(BoardLayout.prefers_wings(50.0, 50.0, 44.0, past), "a tie is stacked, steps or not")
	assert_false(BoardLayout.prefers_wings(60.0, 50.0, 44.0, [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line"]), "wings that are smaller are never taken")
	assert_false(BoardLayout.prefers_wings(30.0, 30.0, 44.0, none), "a tie under the floor is stacked")

## THE RULE in plan(): a landscape plan is wings exactly when prefers_wings()
## says so; upright never, sideways always.
func test_plan_follows_the_rule() -> void:
	var seen: Dictionary = {}
	for window: Array in _windows():
		var form: StringName = window[1]
		for grid: Vector2i in GRIDS:
			var plan: Dictionary = _plan(window[0], form, grid, 47)
			var label: String = "%s %s %s" % [window[0], form, grid]
			if form != LAND:
				assert_eq(plan[&"arrangement"], BoardLayout.WINGS if form == SIDEWAYS else BoardLayout.STACKED, label)
				continue
			var view: Vector2 = _view(window[0], form)
			var stacked: Dictionary = BoardLayout._stacked(view, form, grid, 47, 1.0, LayoutParts.parts(view, form, 1.0))
			var want: bool = BoardLayout.prefers_wings(float(plan[&"stacked_cell"]), float(plan[&"wings_cell"]), float(plan[&"floor"]), stacked[&"steps"])
			assert_eq(plan[&"arrangement"], BoardLayout.WINGS if want else BoardLayout.STACKED, "%s: stacked %.0f, wings %.0f" % [label, plan[&"stacked_cell"], plan[&"wings_cell"]])
			assert_true(not want or float(plan[&"cell"]) > float(plan[&"stacked_cell"]), label + ": the wings give the larger board")
			seen[plan[&"arrangement"]] = true
	assert_eq(seen.size(), 2, "both arrangements in landscape")


## The boards of the owner's decisions: level 1 is stacked on a desktop, the
## big grids of the late levels stand between their wings and keep 44 px.
func test_the_rule_on_real_windows() -> void:
	assert_eq(_plan(Vector2(1280, 720), LAND, Vector2i(3, 3), 1, 1.0, LayoutParts.EARLY)[&"arrangement"], BoardLayout.STACKED, "a tie at the cap is stacked")
	assert_eq(float(_plan(Vector2(1280, 720), LAND, Vector2i(3, 3), 1, 1.0, LayoutParts.EARLY)[&"cell"]), BoardLayout.MAX_CELL)
	var twelve: Dictionary = _plan(Vector2(960, 540), LAND, Vector2i(12, 12), 57)
	assert_eq(twelve[&"arrangement"], BoardLayout.WINGS)
	assert_eq(float(twelve[&"cell"]), 44.0, "960x540, 12 rows: 540 less two 6 px margins")
	for size: Vector2 in [Vector2(960, 540), Vector2(1024, 600), Vector2(1280, 720)] as Array[Vector2]:
		var plan: Dictionary = _plan(size, LAND, Vector2i(12, 10), 55)
		assert_eq(plan[&"arrangement"], BoardLayout.WINGS, str(size))
		assert_true(float(plan[&"cell"]) >= 44.0, "%s: %s" % [size, plan[&"cell"]])


## No form takes wings that leave the board's column narrower than
## WINGS_MIDDLE_MIN: a sideways window under any phone's size stays stacked
## and says so.
func test_wings_leave_the_board_a_column() -> void:
	var least: float = 2.0 * float(BoardLayout.EDGE_SIDEWAYS + BoardLayout.WING_W) + float(BoardLayout.WINGS_MIDDLE_MIN)
	assert_true(least < _view(Vector2(568, 270), SIDEWAYS).x, "every phone has it (%.0f)" % least)
	for wide: float in [least - 1.0, least] as Array[float]:
		var view: Vector2 = Vector2(wide, 290.0)
		var plan: Dictionary = BoardLayout.plan(view, SIDEWAYS, Vector2i(3, 3), 1, 1.0, LayoutParts.parts(view, SIDEWAYS, 1.0, LayoutParts.EARLY))
		assert_eq(plan[&"arrangement"], BoardLayout.WINGS if wide >= least else BoardLayout.STACKED, str(wide))
		assert_eq((plan[&"steps"] as Array).has(BoardLayout.WINGS_REFUSED_STEP), wide < least, str(plan[&"steps"]))


# --- the cell --------------------------------------------------------------

func test_cell_floor() -> void:
	var up: StringName = UiStyle.FORM_UPRIGHT
	for form: StringName in [UiStyle.FORM_LANDSCAPE, UiStyle.FORM_SIDEWAYS]:
		for level: int in [1, 47, 64]:
			assert_eq(BoardLayout.cell_floor(Vector2(960, 540), form, level), 44.0, "%s level %d" % [form, level])
			assert_eq(BoardLayout.cell_floor(Vector2(752, 290), form, level), 44.0, "%s small, level %d" % [form, level])
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 1), 44.0, "360x664 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 46), 44.0, "360x664 level 46")
	assert_eq(BoardLayout.cell_floor(Vector2(360, 664), up, 47), 28.0, "360x664 level 47")
	assert_eq(BoardLayout.cell_floor(Vector2(375, 553), up, 1), 24.0, "375x553 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(320, 460), up, 1), 24.0, "320x460 level 1")
	# Ruling F13: test_hud_strip::test_small_phone_rule's cases, kept here.
	assert_eq(BoardLayout.cell_floor(Vector2(360, 612), up, 1), 44.0, "360x612 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(375, 635), up, 1), 44.0, "375x635 level 1")
	assert_eq(BoardLayout.cell_floor(Vector2(390, 664), up, 47), 28.0, "390x664 level 47")
	assert_eq(BoardLayout.cell_floor(Vector2(359, 664), up, 1), 24.0, "under 360 wide is a small phone")
	assert_eq(BoardLayout.cell_floor(Vector2(390, 599), up, 1), 24.0, "under 600 tall is a small phone")
	# Hud.portrait_floor() asks it.
	for level: int in [1, 46, 47, 64]:
		for view: Vector2 in [Vector2(390, 664), Vector2(360, 560), Vector2(375, 635)]:
			assert_eq(Hud.portrait_floor(view, level), BoardLayout.cell_floor(view, up, level), "%s level %d" % [str(view), level])


func test_sideways_step_names_what_set_the_cell() -> void:
	# Review fix round 2, minor 1: rows 20 and width 21 give 21, set by the width.
	assert_eq(BoardLayout.sideways_cell(21.0, 20.0), 21.0, "rows 20, width 21: a 21 px cell")
	assert_eq(BoardLayout.sideways_step(21.0, 20.0), BoardLayout.SIDEWAYS_WIDTH_STEP, "rows 20, width 21: the width set it")
	assert_eq(BoardLayout.sideways_cell(30.0, 20.0), 22.0, "rows 20, width 30: CELL_MIN_SIDEWAYS")
	assert_eq(BoardLayout.sideways_step(30.0, 20.0), BoardLayout.SIDEWAYS_FIT_STEP, "rows 20, width 30: the rows set it")
	assert_eq(BoardLayout.sideways_cell(15.0, 23.0), 15.0, "rows 23, width 15: the width's cell")
	assert_eq(BoardLayout.sideways_step(15.0, 23.0), BoardLayout.SIDEWAYS_WIDTH_STEP, "rows 23, width 15: the width set it")
	assert_eq(BoardLayout.sideways_cell(40.0, 23.0), 23.0, "rows 23, width 40: the rows' cell")
	assert_eq(BoardLayout.sideways_step(40.0, 23.0), BoardLayout.SIDEWAYS_FIT_STEP, "rows 23, width 40: the rows set it")

## Sideways a board whose rows do not fit at CELL_MIN takes the cell that
## fits (cell_to_fit), one too wide for the column between the wings the
## width's cell (cell_to_width): the only plans with a cell under CELL_MIN
## outside upright.
func test_sideways_cells() -> void:
	var low: Dictionary = _plan(Vector2(752, 290), SIDEWAYS, Vector2i(12, 12), 57)
	assert_true((low[&"steps"] as Array).has(BoardLayout.SIDEWAYS_FIT_STEP), str(low[&"steps"]))
	assert_eq(float(low[&"cell"]), floorf((290.0 - 16.0) / 12.0))
	var narrow: Dictionary = _plan(Vector2(568, 270), SIDEWAYS, Vector2i(12, 8), 57)
	assert_true((narrow[&"steps"] as Array).has(BoardLayout.SIDEWAYS_WIDTH_STEP), str(narrow[&"steps"]))
	var board: Rect2 = narrow[&"rects"][&"board"]
	assert_true(board.position.x >= (narrow[&"rects"][&"wing_left"] as Rect2).end.x and board.end.x <= (narrow[&"rects"][&"wing_right"] as Rect2).position.x, "it never runs under a wing")
	for size: Vector2 in SIDEWAYS_SIZES + LANDSCAPE_SIZES:
		for grid: Vector2i in GRIDS:
			var plan: Dictionary = _plan(size, SIDEWAYS if SIDEWAYS_SIZES.has(size) else LAND, grid, 57)
			var steps: Array = plan[&"steps"]
			assert_true(float(plan[&"cell"]) >= BoardLayout.CELL_MIN or steps.has(BoardLayout.SIDEWAYS_FIT_STEP) or steps.has(BoardLayout.SIDEWAYS_WIDTH_STEP), "%s %s: %s %s" % [size, grid, plan[&"cell"], steps])
	assert_eq(float(_plan(Vector2(752, 290), SIDEWAYS, Vector2i(5, 5), 34)[&"cell"]), 54.0, "5 x 5 on that phone")


func test_margin() -> void:
	var land: Vector2 = _view(Vector2(1280, 720), UiStyle.FORM_LANDSCAPE)
	assert_eq(BoardLayout.margin(land, UiStyle.FORM_LANDSCAPE, 60.0), 16.0, "1280x720")
	var compact: Vector2 = _view(Vector2(960, 540), UiStyle.FORM_LANDSCAPE)
	assert_eq(BoardLayout.margin(compact, UiStyle.FORM_LANDSCAPE, 44.0), UiStyle.COMPACT_BOARD_MARGIN, "960x540")
	assert_eq(UiStyle.COMPACT_BOARD_MARGIN, 6.0)
	var tall: Vector2 = _view(Vector2(1366, 1024), UiStyle.FORM_LANDSCAPE)
	assert_true(UiStyle.is_tall_landscape(tall), "1366x1024 is tall landscape (%s)" % str(tall))
	assert_near(BoardLayout.margin(tall, UiStyle.FORM_LANDSCAPE, 80.0), 0.45 * 80.0, "1366x1024 tall")
	var phone: Vector2 = _view(Vector2(390, 664), UiStyle.FORM_UPRIGHT)
	assert_near(BoardLayout.margin(phone, UiStyle.FORM_UPRIGHT, 40.0), 0.45 * 40.0, "390x664 upright")
	assert_eq(BoardLayout.margin(Vector2(752, 290), UiStyle.FORM_SIDEWAYS, 30.0), 8.0, "sideways")

# --- where things stand ----------------------------------------------------

## The round corner buttons keep their 44 px target at every font scale.
func test_round_corners_keep_the_target() -> void:
	for scale: float in SCALES:
		assert_true(BoardLayout.round_size(scale) >= UiStyle.SIZE_TARGET, "font %.1f: %.0f" % [scale, BoardLayout.round_size(scale)])


## THE HEADER LINES (owner 2026-12-03): stacked, the level line, the count
## and combo lines, the help sentence, the gauge and the board stand centred
## on the view's middle, so the screen has one axis; mirrored too. A line in
## the corner row stands as near the middle as the corners let it.
func test_one_axis() -> void:
	var checked: int = 0
	for window: Array in _windows():
		var view: Vector2 = _view(window[0], window[1])
		for grid: Vector2i in GRIDS:
			for scale: float in SCALES:
				var plan: Dictionary = _plan(window[0], window[1], grid, 57, scale)
				if plan[&"arrangement"] != BoardLayout.STACKED:
					continue
				checked += 1
				for flip: bool in [false, true]:
					var rects: Dictionary = (BoardLayout.mirrored(plan, view.x) if flip else plan)[&"rects"]
					for id: StringName in BoardLayout.HEADER_LINES + ([&"gauge", &"board"] as Array[StringName]):
						if not rects.has(id):
							continue
						var r: Rect2 = rects[id]
						var label: String = "%s %s font %.1f%s: %s %s" % [window[0], grid, scale, " mirrored" if flip else "", id, r]
						if r.position.y < (rects[&"levels"] as Rect2).end.y:
							var left: float = minf((rects[&"levels"] as Rect2).end.x, (rects[&"settings"] as Rect2).end.x)
							var right: float = maxf((rects[&"levels"] as Rect2).position.x, (rects[&"settings"] as Rect2).position.x)
							assert_true(r.position.x >= left and r.end.x <= right, label + " stands between the corners")
						else:
							assert_near(r.get_center().x, view.x * 0.5, label, 1.0)
	assert_true(checked > 0)


## A count line wider than the board is centred like every other line and
## moves none of them.
func test_a_wide_count_line_moves_no_other_line() -> void:
	var view: Vector2 = _view(Vector2(1280, 720), LAND)
	var parts: Dictionary = LayoutParts.parts(view, LAND, 1.0, LayoutParts.EARLY)
	var narrow: Dictionary = BoardLayout.plan(view, LAND, Vector2i(3, 3), 1, 1.0, parts)
	parts[&"count_line"] = Vector2(700.0, (parts[&"count_line"] as Vector2).y)
	var wide: Dictionary = BoardLayout.plan(view, LAND, Vector2i(3, 3), 1, 1.0, parts)
	assert_eq(wide[&"arrangement"], BoardLayout.STACKED)
	assert_true((wide[&"rects"][&"count_line"] as Rect2).size.x > (wide[&"rects"][&"board"] as Rect2).size.x)
	for id: StringName in wide[&"rects"]:
		if id != &"count_line":
			assert_eq(wide[&"rects"][id], narrow[&"rects"][id], "%s keeps its place" % id)


## ONE GAP IN THE ROW: the rewind control's two buttons, the row's buttons
## and Pulse (landscape stacked) all stand the same gap apart, and the row and
## Pulse are centred together.
func test_the_control_row_has_one_gap() -> void:
	assert_eq(RewindControl.BUTTON_GAP, Hud.ROW_GAP)
	assert_eq(BoardLayout.ROW_PULSE_GAP, Hud.ROW_GAP)
	var view: Vector2 = _view(Vector2(1366, 1024), LAND)
	var stacked: Dictionary = BoardLayout._stacked(view, LAND, Vector2i(5, 5), 34, 1.0, LayoutParts.parts(view, LAND, 1.0))
	var row: Rect2 = stacked[&"rects"][&"row"]
	var pulse: Rect2 = stacked[&"rects"][&"pulse"]
	assert_near(pulse.position.x - row.end.x, float(Hud.ROW_GAP), "Pulse stands the row's gap from the row", 0.5)
	assert_near((row.position.x + pulse.end.x) * 0.5, view.x * 0.5, "the row and Pulse are centred together", 0.5)


## UPRIGHT ROWS: the tiles share the bottom line with Pulse at every width of
## a phone, narrower tiles before a line of their own (tray_row, which only a
## window under any phone's width needs); Pulse at the trailing edge, 96 to
## 150 px wide (220 on a tablet); the last line ends EDGE_UPRIGHT from the
## window's edge at every font scale.
func test_upright_rows() -> void:
	var edge: float = float(BoardLayout.EDGE_UPRIGHT)
	for size: Vector2 in UPRIGHT_SIZES:
		var view: Vector2 = _view(size, UPRIGHT)
		for tiles: int in [1, 2, 3, 4]:
			for scale: float in SCALES:
				var plan: Dictionary = _plan(size, UPRIGHT, Vector2i(6, 6), 57, scale, _late({&"tiles": tiles}))
				var rects: Dictionary = plan[&"rects"]
				var holds: Dictionary = plan[&"row_holds"]
				var pulse: Rect2 = rects[&"pulse"]
				var label: String = "%s, %d tiles, font %.1f: %s %s" % [size, tiles, scale, plan[&"steps"], holds]
				assert_near(pulse.end.x, view.x - edge, label, 0.5)
				assert_near(pulse.end.y, view.y - edge, label, 0.5)
				assert_true(pulse.size.x >= 90.0 and pulse.size.x <= maxf(BoardLayout.TABLET_PULSE_MAX if view.x > UiStyle.PORTRAIT_MAX_WIDTH else 0.0, 150.0 * float(plan[&"control_scale"])) + 0.01, "%s: Pulse %.0f wide" % [label, pulse.size.x])
				assert_eq(holds.values().count(&"tray"), 1, label)
				if view.x >= 344.0 and float(plan[&"control_scale"]) <= 1.0:
					assert_false((plan[&"steps"] as Array).has(&"tray_row"), label)
					var tray: Rect2 = rects[holds.find_key(&"tray")]
					assert_true(tray.end.x + 7.99 <= pulse.position.x and tray.end.y >= pulse.position.y, "%s: the tiles %s beside Pulse %s" % [label, tray, pulse])


## Pulse's face keeps its time at 12 px however small the font scale: the plan
## takes &"pulse_least" as Pulse's least width.
func test_upright_pulse_takes_its_least_width() -> void:
	var view: Vector2 = _view(Vector2(360, 560), UPRIGHT)
	var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 0.8)
	var measured: Callable = parts[&"controls"]
	parts[&"controls"] = func(scale: float, corner: bool, row: int) -> Dictionary:
		var out: Dictionary = measured.call(scale, corner, row)
		out[&"pulse_least"] = Vector2(120.0, 45.0)
		return out
	var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(5, 5), 57, 0.8, parts)
	var pulse: Rect2 = plan[&"rects"][&"pulse"]
	assert_true(pulse.size.x >= 119.5, "Pulse is at least its face's width (%s)" % pulse)
	_check_rects(plan, view, "a wide Pulse")


## SPARE HEIGHT: the header stays pinned to the top, the rows to the bottom,
## the gauge and the board stand in the middle of what they leave.
func test_spare_height() -> void:
	var view: Vector2 = _view(Vector2(412, 950), UPRIGHT)
	var plan: Dictionary = _plan(Vector2(412, 950), UPRIGHT, Vector2i(5, 5), 57)
	var rects: Dictionary = plan[&"rects"]
	assert_eq(plan[&"steps"], [] as Array[StringName])
	assert_eq((rects[&"levels"] as Rect2).position.y, 10.0)
	assert_eq((rects[&"pulse"] as Rect2).end.y, view.y - 10.0)
	assert_eq(float(plan[&"cell"]), floorf(412.0 / 5.9), "the cell is the width's")
	var first_row: float = INF
	for id: StringName in [&"row", &"row_2", &"row_3", &"pulse"] as Array[StringName]:
		if rects.has(id):
			first_row = minf(first_row, (rects[id] as Rect2).position.y)
	var above: float = (rects[&"gauge"] as Rect2).position.y - (rects[&"help"] as Rect2).end.y
	var below: float = first_row - (rects[&"board"] as Rect2).end.y - float(plan[&"margin"])
	assert_near(above, below, "the board is centred between header and rows", 1.0)


## THE HIGH GAUGE, stacked: a row for the gauge's numbers in the spare height
## only; the board keeps its cell, and no step is taken for it.
func test_the_high_gauge_only_takes_spare_height() -> void:
	for case: Array in [[Vector2(412, 950), true], [Vector2(402, 679), false], [Vector2(320, 460), false]] as Array[Array]:
		var size: Vector2 = case[0]
		var view: Vector2 = _view(size, UPRIGHT)
		var parts: Dictionary = LayoutParts.parts(view, UPRIGHT, 1.0)
		var low: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 8), 57, 1.0, parts)
		parts[&"gauge_tall"] = Vector2(232.0, 38.0)
		var plan: Dictionary = BoardLayout.plan(view, UPRIGHT, Vector2i(8, 8), 57, 1.0, parts)
		var gauge: Rect2 = plan[&"rects"][&"gauge"]
		var board: Rect2 = plan[&"rects"][&"board"]
		assert_eq(gauge.size.y, 38.0 if case[1] else 24.0, "%s: %s" % [size, plan[&"steps"]])
		assert_eq(plan[&"steps"], low[&"steps"], str(size))
		assert_eq(plan[&"cell"], low[&"cell"], str(size))
		assert_near(board.position.y - gauge.end.y, float(plan[&"margin"]), "%s: the board under it" % size, 0.01)
		_check_rects(plan, view, str(size))


func test_absent_parts_take_no_space() -> void:
	var view: Vector2 = _view(Vector2(1280, 720), LAND)
	var without: Dictionary = LayoutParts.parts(view, LAND, 1.0, LayoutParts.EARLY)
	var zero: Dictionary = without.duplicate()
	zero[&"key_line"] = Vector2.ZERO
	zero[&"gauge"] = Vector2.ZERO
	var a: Dictionary = BoardLayout.plan(view, LAND, Vector2i(3, 3), 1, 1.0, without)
	var b: Dictionary = BoardLayout.plan(view, LAND, Vector2i(3, 3), 1, 1.0, zero)
	assert_eq(a[&"rects"], b[&"rects"], "a part of zero size is a part that is not there")
	for id: StringName in [&"key_line", &"gauge", &"combo_line", &"pulse"] as Array[StringName]:
		assert_false((b[&"rects"] as Dictionary).has(id), "no rect for %s" % id)
	var keyed: Dictionary = without.duplicate()
	keyed[&"key_line"] = Vector2(272.0, 21.0)
	assert_true((BoardLayout.plan(view, LAND, Vector2i(3, 3), 1, 1.0, keyed)[&"rects"] as Dictionary).has(&"key_line"), "the key line shows where there is room")


func test_mirrored() -> void:
	var view: Vector2 = _view(Vector2(390, 664), UPRIGHT)
	var plan: Dictionary = _plan(Vector2(390, 664), UPRIGHT, Vector2i(5, 5), 57)
	var flipped: Dictionary = BoardLayout.mirrored(plan, view.x)
	assert_near((flipped[&"rects"][&"levels"] as Rect2).end.x, view.x - 10.0, "Levels at the top right", 0.5)
	assert_near((flipped[&"rects"][&"pulse"] as Rect2).position.x, 10.0, "Pulse at the bottom left", 0.5)
	assert_eq(flipped[&"rects"][&"board"], plan[&"rects"][&"board"], "a centred board stays where it is")
	assert_eq((plan[&"rects"][&"levels"] as Rect2).position.x, 10.0, "the plan itself is left to right")
	var pane: Dictionary = {&"rects": {}, &"pane": Rect2(10.0, 60.0, 100.0, 40.0)}
	assert_eq(BoardLayout.mirrored(pane, 390.0)[&"pane"], Rect2(280.0, 60.0, 100.0, 40.0), "the readouts' pane goes with the rest")


func test_aliases() -> void:
	assert_eq(GameBoard.MAX_CELL_SIZE, BoardLayout.MAX_CELL)
	assert_eq(GameBoard.LOST_MARK_REACH, BoardLayout.LOST_MARK_REACH)
	assert_eq(Hud.TABLET_PULSE_MAX, BoardLayout.TABLET_PULSE_MAX)
	assert_eq(BoardLayout.MAX_CELL, 104.0)
	assert_eq(BoardLayout.CELL_MIN, 24.0)
	# Aliases, not copies of the numbers.
	var board_src: String = FileAccess.get_file_as_string("res://src/main/game_board.gd")
	assert_true(board_src.contains("const MAX_CELL_SIZE: float = BoardLayout.MAX_CELL"), "game_board.gd aliases MAX_CELL")
	assert_true(board_src.contains("const LOST_MARK_REACH: float = BoardLayout.LOST_MARK_REACH"), "game_board.gd aliases LOST_MARK_REACH")
	var hud_src: String = FileAccess.get_file_as_string("res://src/ui/hud.gd")
	assert_true(hud_src.contains("const TABLET_PULSE_MAX: float = BoardLayout.TABLET_PULSE_MAX"), "hud.gd aliases TABLET_PULSE_MAX")
	assert_true(hud_src.contains("BoardLayout.cell_floor("), "Hud.portrait_floor() asks BoardLayout")
	# BoardLayout preloads only ui_style.gd (hud.gd and game_board.gd preload it).
	var preloads: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string("res://src/ui/board_layout.gd").split("\n"):
		if line.contains("preload(\"") and not line.strip_edges().begins_with("#"):
			preloads.append(line.strip_edges())
	assert_eq(preloads, PackedStringArray(["const UiStyle := preload(\"res://src/ui/ui_style.gd\")"]), "only ui_style.gd")


# --- NO PULSE (first world design Part H, 2026-12-17) ----------------------

## A level with no countdown shows no Pulse: no rect for it and no room kept.
## The tiles and the buttons share one line while they fit side by side, the
## tiles a line above them otherwise (tray_row), every line centred on the
## view's axis; the board is never smaller than with Pulse.
func test_no_pulse() -> void:
	var one_line: int = 0
	var two_lines: int = 0
	for window: Array in _windows():
		var size: Vector2 = window[0]
		var form: StringName = window[1]
		var view: Vector2 = _view(size, form)
		for grid: Vector2i in GRIDS:
			for tiles: int in [1, 4]:
				var o: Dictionary = _late({&"pulse": false, &"tiles": tiles})
				var plan: Dictionary = _plan(size, form, grid, 13, 1.0, o)
				var label: String = "%s %s %s, %d tiles, no Pulse: %s" % [size, form, grid, tiles, plan[&"steps"]]
				_check_rects(plan, view, label)
				assert_false((plan[&"rects"] as Dictionary).has(&"pulse") or (plan.get(&"wing_parts", {}) as Dictionary).has(&"pulse"), label)
				if plan[&"arrangement"] == BoardLayout.WINGS:
					var wing: Rect2 = plan[&"rects"][&"wing_right"]
					assert_near((plan[&"wing_parts"][&"row"] as Rect2).end.y, wing.end.y, label + ": the buttons where Pulse would stand", 0.5)
					continue
				# (Four tiles beside Pulse are 3 px lower than on their own line.)
				assert_true(float(plan[&"cell"]) >= float(_plan(size, form, grid, 13, 1.0, _late({&"tiles": tiles}))[&"stacked_cell"]) - (1.0 if tiles > 1 else 0.0), label)
				var lines: Dictionary = _control_lines(plan[&"rects"])
				assert_near(maxf((plan[&"rects"][&"row"] as Rect2).end.y, (plan[&"rects"].get(&"row_2", Rect2()) as Rect2).end.y), view.y - BoardLayout.edge_of(form), label + ": at the window's bottom", 0.5)
				for y: int in lines:
					var span: Vector2 = lines[y]
					assert_near((span.x + span.y) * 0.5, view.x * 0.5, "%s: the line at %d is centred (%s)" % [label, y, span], 0.5)
				if form == UPRIGHT:
					assert_eq((plan[&"steps"] as Array).has(&"tray_row"), lines.size() == 2, label)
					one_line += 1 if lines.size() == 1 else 0
					two_lines += 1 if lines.size() == 2 else 0
	assert_true(one_line > 0 and two_lines > 0, "both ways seen (%d, %d)" % [one_line, two_lines])


## The control lines of a stacked plan: line centre y -> [least x, greatest
## end x].
static func _control_lines(rects: Dictionary) -> Dictionary:
	var lines: Dictionary = {}
	for id: StringName in [&"row", &"row_2", &"row_3"] as Array[StringName]:
		if rects.has(id):
			var r: Rect2 = rects[id]
			var span: Vector2 = lines.get(roundi(r.get_center().y), Vector2(INF, -INF))
			lines[roundi(r.get_center().y)] = Vector2(minf(span.x, r.position.x), maxf(span.y, r.end.x))
	return lines
