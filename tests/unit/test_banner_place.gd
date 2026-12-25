extends "res://tests/test_base.gd"
## BannerPlace (phone audit 2026-12-22, G4): where the wave banner and the
## end-of-level plate stand. Pure: the layout plans are written here by hand
## (BoardLayout.plan()'s shape), a letter is 0.6 of its size wide.

const BannerPlace := preload("res://src/ui/banner_place.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")

const PHONE: Rect2 = Rect2(0.0, 0.0, 402.0, 679.0)
const SIDE: Rect2 = Rect2(0.0, 0.0, 752.0, 290.0)
const PAD: Vector2 = Vector2(28.0, 20.0)
const SIZES: Array[int] = [20, 18, 16, 14, 12]


static func _wide(text: String, px: int) -> float:
	return float(text.length()) * float(px) * 0.6


static func _line(px: int) -> float:
	return float(px) * 1.25


func _stacked(board: Rect2) -> Dictionary:
	return {&"arrangement": BoardLayout.STACKED, &"margin": 10.0, &"rects": {
		&"levels": Rect2(8.0, 6.0, 44.0, 44.0), &"flag": Rect2(300.0, 6.0, 44.0, 44.0), &"settings": Rect2(350.0, 6.0, 44.0, 44.0),
		&"level_line": Rect2(120.0, 18.0, 160.0, 20.0), &"count_line": Rect2(60.0, 60.0, 280.0, 62.0),
		&"help": Rect2(20.0, 130.0, 362.0, 40.0), &"board": board, &"row": Rect2(8.0, 560.0, 386.0, 50.0)}}


func _wings(board: Rect2) -> Dictionary:
	return {&"arrangement": BoardLayout.WINGS, &"margin": 14.0, &"rects": {
		&"wing_left": Rect2(8.0, 4.0, 190.0, 282.0), &"wing_right": Rect2(560.0, 4.0, 184.0, 282.0), &"board": board},
		&"wing_parts": {&"levels": Rect2(8.0, 4.0, 44.0, 44.0), &"count_line": Rect2(8.0, 90.0, 190.0, 60.0)}}


func _fit(parts: Array, rooms: Array[BannerPlace.Room], over: Array[BannerPlace.Part] = []) -> Dictionary:
	return BannerPlace.fit(PackedStringArray(parts), rooms, over, SIZES, 16, PAD, _wide, _line)


func _part(rect: Rect2, weight: float) -> BannerPlace.Part:
	return BannerPlace.Part.new(rect, weight)


# ---- rooms -----------------------------------------------------------------

func test_upright_the_rooms_are_the_header_and_what_is_under_the_grid() -> void:
	var grid: Rect2 = Rect2(20.0, 190.0, 360.0, 360.0)
	var rooms: Array[BannerPlace.Room] = BannerPlace.rooms(_stacked(grid), PHONE, grid)
	assert_eq(rooms.size(), 2)
	assert_true(rooms[0].rect.end.y <= 190.0 and rooms[0].rect.position.y <= 6.0, "the whole header (%s)" % rooms[0].rect)
	assert_eq(rooms[0].at, Vector2(201.0, 28.0), "wants the middle of the corner row")
	assert_true(rooms[1].rect.position.y >= grid.end.y and rooms[1].price > rooms[0].price, "under the grid only when the header has no good place")
	for room: BannerPlace.Room in rooms:
		assert_false(room.rect.intersects(grid), "%s meets no cell" % room.rect)
		assert_true(PHONE.encloses(room.rect), "%s is in the window" % room.rect)


func test_a_page_that_scrolls_has_only_what_is_on_screen() -> void:
	var grid: Rect2 = Rect2(20.0, 190.0, 360.0, 200.0)
	# The header has scrolled away but for a strip too low for a line.
	var window: Rect2 = Rect2(0.0, 175.0, 402.0, 460.0)
	var rooms: Array[BannerPlace.Room] = BannerPlace.rooms(_stacked(grid), window, grid)
	for room: BannerPlace.Room in rooms:
		assert_true(window.encloses(room.rect), "%s is on screen" % room.rect)
		assert_false(room.rect.intersects(grid), "%s meets no cell" % room.rect)
	var fit: Dictionary = _fit(["Wave 1: +170"], rooms)
	assert_true((fit[&"rect"] as Rect2).position.y >= grid.end.y, "then it stands under the board (%s)" % fit[&"rect"])


func test_sideways_the_strip_over_the_board_comes_first_when_it_is_high_enough() -> void:
	var grid: Rect2 = Rect2(245.0, 80.0, 262.0, 200.0)
	var rooms: Array[BannerPlace.Room] = BannerPlace.rooms(_wings(grid), SIDE, grid)
	var fit: Dictionary = _fit(["Wave 1: +170"], rooms)
	var rect: Rect2 = fit[&"rect"]
	assert_true(rect.end.y <= 80.0 and rect.position.x >= 198.0 and rect.end.x <= 560.0, "between the wings, over the board (%s)" % rect)


func test_sideways_with_no_strip_it_stands_beside_levels() -> void:
	var grid: Rect2 = Rect2(245.0, 4.0, 262.0, 282.0)
	var rooms: Array[BannerPlace.Room] = BannerPlace.rooms(_wings(grid), SIDE, grid)
	var levels: Rect2 = Rect2(8.0, 4.0, 44.0, 44.0)
	var over: Array[BannerPlace.Part] = [_part(levels, BannerPlace.BUTTON), _part(Rect2(8.0, 58.0, 186.0, 24.0), 0.1), _part(Rect2(8.0, 90.0, 190.0, 23.0), 1.0)]
	for text: Array in [["Wave 1: +170"], ["Wave 1: +170", "PERFECT WAVE"]]:
		var rect: Rect2 = _fit(text, rooms, over)[&"rect"]
		assert_true(SIDE.encloses(rect), "%s: in the window (%s)" % [text, rect])
		assert_true(rect.end.x <= 245.0, "%s: beside the board (%s)" % [text, rect])
		assert_false(rect.intersects(levels), "%s: off the Levels button (%s)" % [text, rect])
	var short: Rect2 = _fit(["Wave 1: +170"], rooms, over)[&"rect"]
	assert_true(short.end.y <= 58.0 and short.position.x >= 52.0, "the points alone stand beside Levels and cover nothing (%s)" % short)


func test_right_to_left_the_leading_wing_is_on_the_right() -> void:
	var grid: Rect2 = Rect2(245.0, 4.0, 262.0, 282.0)
	var plan: Dictionary = BoardLayout.mirrored(_wings(grid), 752.0)
	var mirrored_grid: Rect2 = plan[&"rects"][&"board"]
	var rect: Rect2 = _fit(["Wave 1: +170"], BannerPlace.rooms(plan, SIDE, mirrored_grid))[&"rect"]
	assert_true(SIDE.encloses(rect) and rect.position.x >= mirrored_grid.end.x, "beside the board, on the right (%s)" % rect)


# ---- the form --------------------------------------------------------------

func _room(rect: Rect2) -> Array[BannerPlace.Room]:
	return [BannerPlace.Room.new(rect, rect.get_center(), 0.0)]


func test_one_line_when_it_fits() -> void:
	var fit: Dictionary = _fit(["Wave 1: +170", "PERFECT WAVE"], _room(Rect2(0.0, 0.0, 400.0, 60.0)))
	assert_eq(fit[&"lines"], PackedStringArray(["Wave 1: +170" + BannerPlace.JOIN + "PERFECT WAVE"]))
	assert_eq(fit[&"px"], 20)


func test_one_line_in_smaller_letters_before_a_second_line() -> void:
	# 27 letters: 324 at 20, 292 at 18, 259 at 16; the room holds 272.
	var fit: Dictionary = _fit(["Wave 1: +170", "PERFECT WAVE"], _room(Rect2(0.0, 0.0, 300.0, 90.0)))
	assert_eq((fit[&"lines"] as PackedStringArray).size(), 1)
	assert_eq(fit[&"px"], 16)


func test_two_lines_when_one_would_be_too_small() -> void:
	var fit: Dictionary = _fit(["Wave 1: +170", "PERFECT WAVE"], _room(Rect2(0.0, 0.0, 200.0, 90.0)))
	assert_eq(fit[&"lines"], PackedStringArray(["Wave 1: +170", "PERFECT WAVE"]))
	assert_eq(fit[&"px"], 20)


func test_the_lines_are_shared_out_evenly() -> void:
	var fit: Dictionary = _fit(["Wave 1: +170", "Care: +50", "PERFECT WAVE"], _room(Rect2(0.0, 0.0, 320.0, 90.0)))
	var lines: PackedStringArray = fit[&"lines"]
	assert_eq(lines.size(), 2, str(lines))
	assert_eq(" ".join(lines).replace(BannerPlace.JOIN, " "), "Wave 1: +170 Care: +50 PERFECT WAVE", "nothing is lost")


func test_a_part_wider_than_the_room_breaks_at_a_space() -> void:
	var fit: Dictionary = _fit(["COMBO", "Perfect Loop Cascade", "x2"], _room(Rect2(0.0, 0.0, 190.0, 140.0)))
	assert_eq(fit[&"px"], 20)
	for line: String in fit[&"lines"]:
		assert_true(_wide(line, 20) + PAD.x <= 190.0, "'%s' fits" % line)


## The ways to write `parts` in `width`, a letter being 10 px wide.
func _ways(parts: Array, width: float) -> Array[PackedStringArray]:
	return BannerPlace.forms(PackedStringArray(parts), width, func(text: String) -> float: return float(text.length()) * 10.0)


func test_a_long_part_breaks_after_its_colon() -> void:
	# Never "Wave / 1: +3,100": what the number is about stays with its name.
	assert_eq(_ways(["Wave 1: +3,100"], 120.0)[0], PackedStringArray(["Wave 1:", "+3,100"]))
	assert_eq(_ways(["Wave 1: +3,100", "9 at most: 3 lost"], 140.0)[0], PackedStringArray(["Wave 1: +3,100", "9 at most:", "3 lost"]))
	# With no colon, or where a half is still too wide, at any space.
	assert_eq(_ways(["PERFECT WAVE"], 80.0)[0], PackedStringArray(["PERFECT", "WAVE"]))
	assert_eq(_ways(["9 at most: 3 lost"], 60.0)[0], PackedStringArray(["9 at", "most:", "3 lost"]))


func test_a_part_that_is_broken_shares_no_line_with_another() -> void:
	# Never "+3,100   9 at": each line belongs to one of them.
	assert_eq(_ways(["Wave 1: +3,100", "9 at most: 3 lost"], 120.0)[0], PackedStringArray(["Wave 1:", "+3,100", "9 at most:", "3 lost"]))
	assert_eq(_ways(["Wave 1: +180", "Care: +50", "PERFECT WAVE"], 110.0)[0], PackedStringArray(["Wave 1:", "+180", "Care: +50", "PERFECT", "WAVE"]))
	# Whole parts still share one.
	assert_eq(_ways(["Wave 1: +180", "Care: +50"], 400.0)[0], PackedStringArray(["Wave 1: +180   Care: +50"]))


func test_a_room_that_needs_tiny_letters_gives_way_to_the_next() -> void:
	# The first room only takes it in 12 px letters; the second at full size.
	var rooms: Array[BannerPlace.Room] = [
		BannerPlace.Room.new(Rect2(0.0, 60.0, 402.0, 36.0), Vector2(201.0, 78.0), 0.0),
		BannerPlace.Room.new(Rect2(0.0, 300.0, 402.0, 92.0), Vector2(201.0, 300.0), 1.5)]
	var fit: Dictionary = _fit(["Wave 1: +170"], rooms)
	assert_eq(fit[&"px"], 20)
	var alone: Array[BannerPlace.Room] = [rooms[0]]
	assert_eq(_fit(["Wave 1: +170"], alone)[&"px"], 12, "with no other room the small letters have to do")


func test_with_nothing_in_the_way_it_stands_in_the_middle_of_its_room() -> void:
	var rooms: Array[BannerPlace.Room] = [BannerPlace.Room.new(Rect2(0.0, 50.0, 402.0, 60.0), Vector2(201.0, 60.0), 0.0)]
	var rect: Rect2 = _fit(["Wave 1: +170"], rooms)[&"rect"]
	assert_near(rect.get_center().y, 80.0, "as much air above it as under it", 1.0)
	assert_near(rect.get_center().x, 201.0, "in the middle", 1.0)


func test_when_nothing_fits_it_still_stays_in_the_window_and_says_so() -> void:
	var fit: Dictionary = _fit(["Wave 1: +170"], _room(Rect2(10.0, 10.0, 60.0, 12.0)))
	assert_false(bool(fit[&"fits"]))
	assert_eq(fit[&"px"], 12)
	assert_true(bool(_fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 400.0, 60.0)))[&"fits"]))


# ---- what it stands on -----------------------------------------------------

## A phone's header over a grid at `grid_top`: the corner buttons, the
## level's name between them, the waves, the stars, the help sentence.
func _header(grid_top: float) -> Array[BannerPlace.Room]:
	return [BannerPlace.Room.new(Rect2(4.0, 4.0, 394.0, grid_top - 4.0 - 4.0), Vector2(201.0, 32.0), 0.0)]


const LEVELS: Rect2 = Rect2(10.0, 10.0, 44.0, 44.0)
const FLAG: Rect2 = Rect2(282.0, 10.0, 58.0, 44.0)
const SETTINGS: Rect2 = Rect2(348.0, 10.0, 44.0, 44.0)
const LEVEL_NAME: Rect2 = Rect2(83.0, 20.0, 191.0, 24.0)
const WAVES: Rect2 = Rect2(18.0, 62.0, 366.0, 23.0)
const STARS: Rect2 = Rect2(18.0, 89.0, 366.0, 39.0)
const HELP: Rect2 = Rect2(10.0, 136.0, 382.0, 19.0)
const BUTTONS: Array[Rect2] = [LEVELS, FLAG, SETTINGS]


func _lines() -> Array[BannerPlace.Part]:
	return [_part(LEVELS, BannerPlace.BUTTON), _part(FLAG, BannerPlace.BUTTON), _part(SETTINGS, BannerPlace.BUTTON),
		_part(LEVEL_NAME, 0.1), _part(WAVES, 1.0), _part(STARS, 1.2), _part(HELP, 4.0)]


func test_the_points_take_the_place_of_the_levels_name() -> void:
	for grid_top: float in [160.0, 200.0, 300.0]:
		var fit: Dictionary = _fit(["Wave 1: +170"], _header(grid_top), _lines())
		var rect: Rect2 = fit[&"rect"]
		assert_eq(fit[&"px"], 20, "grid at %d: in large letters" % roundi(grid_top))
		assert_true(rect.encloses(LEVEL_NAME), "grid at %d: over the name, all of it (%s)" % [roundi(grid_top), rect])
		for part: Rect2 in BUTTONS + [WAVES, STARS, HELP]:
			assert_false(rect.intersects(part), "grid at %d: %s off %s" % [roundi(grid_top), rect, part])


func test_a_text_too_long_for_that_takes_a_free_gap() -> void:
	# 65 free px between the help sentence and the cells.
	var fit: Dictionary = _fit(["Wave 1: +170", "PERFECT WAVE"], _header(224.0), _lines())
	var rect: Rect2 = fit[&"rect"]
	assert_true(rect.position.y > HELP.end.y and rect.end.y < 224.0, "between the help sentence and the grid (%s)" % rect)
	assert_true(rect.position.y - HELP.end.y >= 5.0 and 224.0 - rect.end.y >= 5.0, "with air on both sides (%s)" % rect)
	assert_eq((fit[&"lines"] as PackedStringArray).size(), 1)


func test_with_no_gap_it_takes_the_place_of_whole_lines() -> void:
	var fit: Dictionary = _fit(["Wave 1: +170", "PERFECT WAVE"], _header(160.0), _lines())
	var rect: Rect2 = fit[&"rect"]
	assert_false(rect.intersects(HELP), "the help sentence stays readable (%s)" % rect)
	assert_true(rect.encloses(STARS), "one line is replaced, not cut (%s)" % rect)
	for part: Rect2 in BUTTONS + [LEVEL_NAME, WAVES]:
		assert_false(rect.intersects(part), "and only that one (%s, %s)" % [rect, part])
	assert_near(rect.get_center().x, 201.0, "still on the header's axis", 1.0)
	assert_eq((fit[&"lines"] as PackedStringArray).size(), 1)


func test_no_line_is_ever_cut_and_no_button_covered() -> void:
	for grid_top: int in range(110, 260, 5):
		for text: Array in [["Wave 1: +170"], ["Wave 1: +170", "PERFECT WAVE"], ["Wave 1: +1,240", "Care: +50", "PERFECT WAVE"]]:
			var rooms: Array[BannerPlace.Room] = _header(float(grid_top))
			var rect: Rect2 = _fit(text, rooms, _lines())[&"rect"]
			# The strip around the room is for lines that reach into it.
			var around: Rect2 = rooms[0].rect.grow(BannerPlace.GAP)
			assert_true(around.encloses(rect), "grid at %d: over the grid and in the window (%s)" % [grid_top, rect])
			for line: Rect2 in [LEVEL_NAME, WAVES, STARS, HELP]:
				if rect.intersects(line) and around.encloses(line):
					assert_true(rect.encloses(line), "grid at %d %s: %s covers all of %s or nothing" % [grid_top, text, rect, line])
			for button: Rect2 in BUTTONS:
				assert_false(rect.intersects(button), "grid at %d %s: %s off the button %s" % [grid_top, text, rect, button])


func test_the_plate_reaches_a_little_over_what_it_covers() -> void:
	# A star's tip is drawn a little outside its box.
	var over: Array[BannerPlace.Part] = [_part(Rect2(100.0, 40.0, 200.0, 60.0), 1.0)]
	var rect: Rect2 = _fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 402.0, 140.0)), over)[&"rect"]
	if rect.intersects(over[0].rect):
		assert_true(rect.encloses(over[0].rect.grow(2.0)), "%s over all of %s and its edge" % [rect, over[0].rect])
	var only: Rect2 = _fit(["Wave 1: +170"], _room(Rect2(0.0, 30.0, 402.0, 80.0)), over)[&"rect"]
	assert_true(only.encloses(over[0].rect.grow(2.0)), "%s over all of %s and its edge" % [only, over[0].rect])


func test_readouts_side_by_side_are_one_line() -> void:
	var button: BannerPlace.Part = _part(Rect2(0.0, 0.0, 44.0, 44.0), BannerPlace.BUTTON)
	var rows: Array[BannerPlace.Part] = BannerPlace.rows([button, _part(Rect2(60.0, 10.0, 80.0, 20.0), 0.6), _part(Rect2(150.0, 12.0, 40.0, 24.0), 0.4),
		_part(Rect2(60.0, 40.0, 100.0, 20.0), 0.5)] as Array[BannerPlace.Part])
	assert_eq(rows.size(), 3, "the button, two readouts as one line, the line under them")
	assert_eq(rows[1].rect, Rect2(60.0, 10.0, 130.0, 26.0))
	assert_near(rows[1].weight, 1.0, "both are missed", 0.001)
	assert_eq(rows[2].rect, Rect2(60.0, 40.0, 100.0, 20.0))


func test_a_button_is_covered_only_when_there_is_no_other_place() -> void:
	var button: BannerPlace.Part = _part(Rect2(100.0, 10.0, 200.0, 44.0), BannerPlace.BUTTON)
	var tight: Array[BannerPlace.Part] = [button]
	var fit: Dictionary = _fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 402.0, 60.0)), tight)
	assert_true(bool(fit[&"fits"]) and (fit[&"rect"] as Rect2).encloses(button.rect), "nowhere else: over the button, all of it (%s)" % fit[&"rect"])
	fit = _fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 402.0, 92.0)), tight)
	assert_false((fit[&"rect"] as Rect2).intersects(button.rect), "36 px free under it: smaller letters first (%s)" % fit[&"rect"])
	assert_eq(fit[&"px"], 12)


func test_small_letters_before_the_help_sentence_is_covered() -> void:
	# 30 px over the sentence, which says what to do next: too low for good
	# letters (16 px and up), high enough for small ones.
	var help: Rect2 = Rect2(10.0, 34.0, 382.0, 40.0)
	var fit: Dictionary = _fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 402.0, 74.0)), [_part(help, 4.0)] as Array[BannerPlace.Part])
	assert_true((fit[&"rect"] as Rect2).encloses(help), "no letters go into 32 px here, so it has to (%s)" % fit[&"rect"])
	help.position.y += 6.0
	fit = _fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 402.0, 80.0)), [_part(help, 4.0)] as Array[BannerPlace.Part])
	assert_false((fit[&"rect"] as Rect2).intersects(help), "small letters fit over it (%s)" % fit[&"rect"])
	# A line that is missed less gives way to good letters.
	fit = _fit(["Wave 1: +170"], _room(Rect2(0.0, 0.0, 402.0, 80.0)), [_part(help, 0.4)] as Array[BannerPlace.Part])
	assert_true(int(fit[&"px"]) >= 16, "%d px" % int(fit[&"px"]))


func test_a_scroll_bar_goes_under_with_what_it_stands_beside() -> void:
	var pane: Rect2 = Rect2(8.0, 60.0, 200.0, 60.0)
	var over: Array[BannerPlace.Part] = [_part(Rect2(8.0, 4.0, 200.0, 50.0), BannerPlace.BUTTON), _part(pane, 1.0), _part(Rect2(210.0, 60.0, 3.0, 60.0), 0.0)]
	var rooms: Array[BannerPlace.Room] = [BannerPlace.Room.new(Rect2(4.0, 4.0, 212.0, 120.0), Vector2(110.0, 30.0), 0.0)]
	var rect: Rect2 = _fit(["Wave 1: +170"], rooms, over)[&"rect"]
	assert_true(rect.encloses(pane), "in the pane's place (%s)" % rect)
	assert_true(rect.end.x >= 213.0, "and no strip of its bar looks out (%s)" % rect)
	# A bar longer than the plate is high cuts nothing: it goes on behind it.
	over[2].rect = Rect2(210.0, 4.0, 3.0, 120.0)
	rect = _fit(["Wave 1: +170"], rooms, over)[&"rect"]
	assert_true(rect.encloses(pane) and rect.end.x >= 213.0 and rect.position.y > 54.0, "as high as before (%s)" % rect)


func test_it_keeps_off_a_lost_cross() -> void:
	# The cross of the next wave, over the grid's edge in the gap.
	var over: Array[BannerPlace.Part] = _lines()
	over.append(_part(Rect2(190.0, 208.0, 22.0, 22.0), 0.5))
	var rect: Rect2 = _fit(["Wave 1: +170", "PERFECT WAVE"], _header(234.0), over)[&"rect"]
	assert_false(rect.intersects(over.back().rect), "%s off the cross" % rect)
	assert_false(rect.intersects(HELP), "%s off the help sentence" % rect)
	# A cross at the side of the gap is not in its way.
	over.back().rect.position.x = 20.0
	rect = _fit(["Wave 1: +170"], _room(Rect2(4.0, 160.0, 394.0, 70.0)), over)[&"rect"]
	assert_near(rect.get_center().y, 195.0, "beside it (%s)" % rect, 3.0)


func test_what_reaches_up_to_the_grid_is_covered_whole() -> void:
	# The room ends GAP before the grid; the gauge ends at the grid itself.
	var gauge: Rect2 = Rect2(14.0, 60.0, 373.0, 40.0)
	var over: Array[BannerPlace.Part] = [_part(Rect2(10.0, 10.0, 382.0, 44.0), BannerPlace.BUTTON), _part(gauge, 2.0)]
	var rect: Rect2 = _fit(["Wave 1: +170"], _header(100.0), over)[&"rect"]
	assert_true(rect.encloses(gauge), "no strip of it looks out (%s over %s)" % [rect, gauge])
	assert_true(rect.end.y <= 100.0, "and no cell is covered (%s)" % rect)
	# With nothing at the grid the plate keeps its distance.
	rect = _fit(["Wave 1: +170"], _header(100.0), [over[0]] as Array[BannerPlace.Part])[&"rect"]
	assert_true(rect.end.y <= 100.0 - BannerPlace.GAP, "free of the grid (%s)" % rect)


func test_a_cross_between_the_wing_and_the_grid_is_covered_whole() -> void:
	# Sideways, large letters: the readouts' place is the only one, and the
	# lost cross stands beside the grid (at 278) over its edge.
	var cross: Rect2 = Rect2(266.5, 225.0, 10.0, 10.0)
	var readouts: Rect2 = Rect2(8.0, 138.0, 262.0, 104.0)
	var over: Array[BannerPlace.Part] = [_part(Rect2(8.0, 8.0, 262.0, 44.0), BannerPlace.BUTTON), _part(Rect2(8.0, 58.0, 262.0, 74.0), 4.0),
		_part(readouts, 1.0), _part(Rect2(8.0, 248.0, 262.0, 36.0), 2.0), _part(cross, 0.5)]
	var rect: Rect2 = _fit(["Wave 3: +370", "PERFECT WAVE"], [BannerPlace.Room.new(Rect2(4.0, 4.0, 270.0, 282.0), Vector2(139.0, 26.0), 0.1)] as Array[BannerPlace.Room], over)[&"rect"]
	assert_true(rect.encloses(readouts), "in the readouts' place (%s)" % rect)
	assert_true(rect.encloses(cross), "over all of the cross or nothing of it (%s over %s)" % [rect, cross])
	assert_true(rect.end.x <= 278.0, "and on no cell (%s)" % rect)


# ---- the end plate ---------------------------------------------------------

const PLATES: Array[Vector2] = [Vector2(300.0, 90.0), Vector2(260.0, 70.0), Vector2(200.0, 50.0)]
const BOARD: Rect2 = Rect2(20.0, 200.0, 360.0, 300.0)


func test_the_end_plate_stands_in_the_middle_of_the_board() -> void:
	var place: Dictionary = BannerPlace.plate(PLATES, PHONE, BOARD, [])
	assert_eq(place[&"index"], 0)
	assert_eq(place[&"position"], Vector2(50.0, 305.0))


func test_the_end_plate_leaves_the_observer_free() -> void:
	var observer: Rect2 = Rect2(300.0, 300.0, 60.0, 60.0)
	var place: Dictionary = BannerPlace.plate(PLATES, PHONE, BOARD, [[observer]])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])
	assert_eq(place[&"index"], 0, "the large letters still find a band")
	assert_false(rect.intersects(observer), "%s off the Observer" % rect)
	assert_true(rect.intersects(BOARD), "still on the board (%s)" % rect)


func test_the_end_plate_takes_smaller_letters_when_only_they_find_a_band() -> void:
	# Observers in two rows with 60 px between them, and nothing else free.
	var window: Rect2 = Rect2(0.0, 0.0, 402.0, 260.0)
	var board: Rect2 = Rect2(20.0, 0.0, 360.0, 260.0)
	var observers: Array[Rect2] = [Rect2(180.0, 40.0, 60.0, 60.0), Rect2(180.0, 160.0, 60.0, 60.0)]
	var place: Dictionary = BannerPlace.plate(PLATES, window, board, [observers])
	assert_eq(place[&"index"], 2)
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, PLATES[2])
	for observer: Rect2 in observers:
		assert_false(rect.intersects(observer), "%s off %s" % [rect, observer])


func test_the_end_plate_covers_the_fewest_when_there_is_no_band_and_stays_inside() -> void:
	var window: Rect2 = Rect2(0.0, 0.0, 402.0, 200.0)
	var board: Rect2 = Rect2(20.0, 0.0, 360.0, 200.0)
	var observers: Array[Rect2] = [Rect2(180.0, 0.0, 60.0, 60.0), Rect2(180.0, 60.0, 60.0, 60.0), Rect2(180.0, 130.0, 60.0, 60.0)]
	var place: Dictionary = BannerPlace.plate(PLATES, window, board, [observers])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])
	assert_true(window.encloses(rect), "in the window (%s)" % rect)
	var covered: int = 0
	for observer: Rect2 in observers:
		covered += 1 if rect.intersects(observer) else 0
	assert_eq(covered, 1)


func test_the_end_plate_leaves_the_buttons_free_where_it_can() -> void:
	# The only band off the Observer: 84 px over the buttons, too low for the largest.
	var observer: Rect2 = Rect2(180.0, 330.0, 60.0, 60.0)
	var buttons: Rect2 = Rect2(8.0, 474.0, 386.0, 44.0)
	var place: Dictionary = BannerPlace.plate(PLATES, Rect2(0.0, 300.0, 402.0, 300.0), Rect2(20.0, 320.0, 360.0, 150.0), [[observer], [buttons]])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])
	assert_false(rect.intersects(observer), "%s off the Observer" % rect)
	assert_false(rect.intersects(buttons), "%s off the buttons" % rect)
	assert_eq(place[&"index"], 1, "one step smaller is enough")


func test_the_observer_matters_more_than_the_buttons() -> void:
	var observer: Rect2 = Rect2(20.0, 300.0, 360.0, 120.0)
	var buttons: Array[Rect2] = [Rect2(8.0, 440.0, 190.0, 44.0), Rect2(204.0, 440.0, 190.0, 44.0)]
	var place: Dictionary = BannerPlace.plate(PLATES, Rect2(0.0, 290.0, 402.0, 210.0), Rect2(20.0, 300.0, 360.0, 130.0), [[observer], buttons])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])
	assert_false(rect.intersects(observer), "%s off the Observer, over the buttons" % rect)


func test_the_end_plate_finds_a_band_that_fits_exactly() -> void:
	# 162 px between the window's edge and the Observer, for a plate as high.
	var place: Dictionary = BannerPlace.plate([Vector2(159.0, 162.0)] as Array[Vector2], Rect2(0.0, 0.0, 589.0, 280.0), Rect2(204.0, 48.0, 183.0, 183.0),
		[[Rect2(326.0, 170.0, 61.0, 61.0)]])
	assert_eq(place[&"position"], Vector2(216.0, 8.0))


func test_the_end_plate_moves_only_as_far_as_it_must() -> void:
	var observer: Rect2 = Rect2(180.0, 300.0, 60.0, 60.0)
	var place: Dictionary = BannerPlace.plate([Vector2(300.0, 90.0)] as Array[Vector2], PHONE, BOARD, [[observer]])
	assert_eq(place[&"position"], Vector2(50.0, 360.0), "right under the Observer, which stands a little over the middle")


func test_an_observer_matters_more_than_the_edge_of_a_line() -> void:
	# The one band off both Observers; the plate, wider than the board, meets
	# the gauge beside it by 1 px there.
	var observers: Array[Rect2] = [Rect2(267.0, 50.0, 20.0, 20.0), Rect2(367.0, 150.0, 20.0, 20.0)]
	var lines: Array[Rect2] = [Rect2(8.0, 64.0, 191.0, 76.0), Rect2(8.0, 248.0, 191.0, 24.0)]
	var place: Dictionary = BannerPlace.plate([Vector2(197.0, 100.0)] as Array[Vector2], Rect2(0.0, 0.0, 589.0, 280.0), Rect2(207.0, 50.0, 180.0, 180.0), [observers, lines])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, Vector2(197.0, 100.0))
	assert_false(rect.intersects(observers[0]) or rect.intersects(observers[1]), "at %s" % rect)


func test_the_end_plate_leaves_the_help_sentence_free_where_it_can() -> void:
	# An Observer in the board's middle: as much room over it as under it, but
	# over it stands the sentence that says how the try ended.
	var observer: Rect2 = Rect2(170.0, 320.0, 60.0, 60.0)
	var help: Array[Rect2] = [Rect2(10.0, 240.0, 382.0, 40.0)]
	var place: Dictionary = BannerPlace.plate(PLATES, PHONE, BOARD, [[observer], help])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])
	assert_false(rect.intersects(help[0]), "%s off the sentence" % rect)
	assert_false(rect.intersects(observer), "%s off the Observer" % rect)
	assert_eq(place[&"index"], 0)


func test_the_end_plate_rather_stays_on_the_board_than_over_the_header() -> void:
	# Large text on a small phone: in two lines the plate finds room only over
	# the header's lines or the buttons, in one line on the board, over the
	# Observer.
	var sizes: Array[Vector2] = [Vector2(220.0, 160.0), Vector2(300.0, 90.0)]
	var others: Array[Rect2] = [Rect2(10.0, 60.0, 340.0, 30.0), Rect2(10.0, 100.0, 340.0, 60.0), Rect2(10.0, 500.0, 340.0, 44.0), Rect2(10.0, 552.0, 340.0, 56.0)]
	var help: Array[Rect2] = [Rect2(10.0, 230.0, 340.0, 34.0)]
	var observer: Array[Rect2] = [Rect2(240.0, 380.0, 56.0, 56.0)]
	var place: Dictionary = BannerPlace.plate(sizes, Rect2(0.0, 0.0, 360.0, 640.0), Rect2(68.0, 268.0, 224.0, 224.0), [observer, help, others])
	var rect: Rect2 = Rect2(place[&"position"] as Vector2, sizes[int(place[&"index"])])
	assert_eq(place[&"index"], 1)
	assert_true(rect.position.y >= 264.0 and rect.end.y <= 380.0, "on the board, over the Observer (%s)" % rect)


func test_an_observer_that_explains_nothing_matters_least() -> void:
	# A board of 90 px between the header and the buttons, its Observer in the
	# middle: the plate stands on it when the try was won, and cuts no line.
	var board: Rect2 = Rect2(20.0, 200.0, 360.0, 92.0)
	var others: Array[Rect2] = [Rect2(10.0, 8.0, 382.0, 188.0), Rect2(8.0, 296.0, 190.0, 180.0), Rect2(204.0, 296.0, 190.0, 180.0)]
	var observer: Array[Rect2] = [Rect2(180.0, 220.0, 60.0, 60.0)]
	var window: Rect2 = Rect2(0.0, 0.0, 402.0, 484.0)
	var place: Dictionary = BannerPlace.plate(PLATES, window, board, [[], [], others, observer])
	assert_true(Rect2(8.0, 196.0, 386.0, 100.0).encloses(Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])), "on the board (%s)" % place[&"position"])
	# The one that missed counts for more than all of them.
	place = BannerPlace.plate(PLATES, window, board, [observer, [], others])
	assert_false(Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])]).intersects(observer[0]), "off it (%s)" % place[&"position"])


func test_the_end_plate_is_as_wide_as_the_free_column() -> void:
	# Between the wings, the same on both sides of the grid's middle; with no
	# wings the whole window.
	var plan: Dictionary = {&"arrangement": BoardLayout.WINGS, &"rects": {
		&"wing_left": Rect2(8.0, 0.0, 180.0, 280.0), &"wing_right": Rect2(400.0, 0.0, 181.0, 280.0)}}
	var window: Rect2 = Rect2(0.0, 0.0, 589.0, 280.0)
	assert_eq(BannerPlace.plate_width(plan, window, 294.0), 2.0 * (400.0 - BannerPlace.GAP - 294.0))
	assert_eq(BannerPlace.plate_width(plan, window, 290.0), 2.0 * (290.0 - 188.0 - BannerPlace.GAP), "the wing nearer to the middle counts")
	# Right to left the wings change sides.
	var mirrored: Dictionary = {&"arrangement": BoardLayout.WINGS, &"rects": {
		&"wing_left": Rect2(401.0, 0.0, 180.0, 280.0), &"wing_right": Rect2(8.0, 0.0, 181.0, 280.0)}}
	assert_eq(BannerPlace.plate_width(mirrored, window, 295.0), 2.0 * (401.0 - BannerPlace.GAP - 295.0))
	assert_eq(BannerPlace.plate_width({&"arrangement": BoardLayout.STACKED, &"rects": {}}, window, 294.0), 589.0 - 2.0 * BannerPlace.PLATE_EDGE)


func test_the_end_plate_never_leaves_the_window() -> void:
	# A board pushed off the window's edge (a page that scrolls).
	for y: float in [-200.0, 0.0, 500.0]:
		var place: Dictionary = BannerPlace.plate(PLATES, PHONE, Rect2(20.0, y, 360.0, 300.0), [])
		assert_true(PHONE.encloses(Rect2(place[&"position"] as Vector2, PLATES[int(place[&"index"])])), "board at %d" % roundi(y))
