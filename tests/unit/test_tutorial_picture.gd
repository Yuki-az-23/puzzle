extends "res://tests/test_base.gd"
## The still picture of a tutorial demo (audit design 2026-12-22, rules C5 to
## C7), checked as pure rectangles (src/ui/tutorial_picture.gd) over every
## beat of every demo of every level:
## - C7: a word in the picture (merge, copy, split, lost, "9 at most: 3 lost") is
##   written at 12 points or more and stands on no bead, no count, no piece
##   and no other word; a combo's name has a line of its own outside the
##   grid, never wider than the picture's box;
## - C6: the tick stands on an Observer only when it holds exactly its
##   number, never beside a cross; too many gets the board's spill;
## - C5: the framed piece is the one the step placed, turned or moved, else
##   the first of its type to act;
## - a bead never lies on a piece, and a dotted way never crosses a bead, a
##   count or a word.

const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const TutorialPicture := preload("res://src/ui/tutorial_picture.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")

## The cell sizes checked: the least a phone held upright must reach (44),
## the least of the smallest phone held sideways, and two large ones.
const CELLS: Array[float] = [44.0, 28.0, 36.0, 70.0]
## The width of the picture's box in the checks: a 360 wide phone's card.
const BOX_WIDTH: float = 320.0


static var _demos: Array[Dictionary] = []
static var _plans: Dictionary = {}


## Every demo of every level: [{where, level, step, run, before}] (`before`:
## the run of the demo step before it in the same tutorial, or null).
static func all_demos() -> Array[Dictionary]:
	if not _demos.is_empty():
		return _demos
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n])
		for timer_off: bool in [false, true]:
			var before: TutorialDemo = null
			for step: TutorialData.Step in level.tutorial.steps_for(timer_off):
				if step.demo == null:
					continue
				var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
				if not timer_off or step.timer != &"":
					_demos.append({"where": "L%d.%d" % [n, step.index + 1], "level": n, "step": step, "run": run, "before": before})
				before = run
	return _demos


## The plan of every beat of every demo at `cell` px, made once:
## [{where, run, beat, plan, pieces}].
static func all_plans(cell: float) -> Array[Dictionary]:
	if not _plans.has(cell):
		var made: Array[Dictionary] = []
		for demo: Dictionary in all_demos():
			var run: TutorialDemo = demo["run"]
			for beat: int in run.beats.size():
				made.append({
					"where": "%s wave %d at %d px" % [demo["where"], beat + 1, int(cell)], "run": run, "beat": beat,
					"plan": TutorialPicture.plan(run, beat, cell, BOX_WIDTH), "pieces": TutorialPicture.piece_rects(run, beat, cell),
				})
		_plans[cell] = made
	return _plans[cell]


func _demo_run(overrides: Dictionary) -> TutorialDemo:
	var demo: Dictionary = {
		"grid_size": [5, 3],
		"sources": [{"position": [0, 1], "type": "red", "direction": "right"}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red"]}],
	}
	for key: Variant in overrides:
		demo[key] = overrides[key]
	var data: Dictionary = level_dict({})
	data["intro"] = "The full sentence."
	data["tutorial"] = [{"caption": "Some words", "demo": demo}]
	var level: LevelData = LevelData.from_dict(data)
	assert_true(level.is_valid(), str(level.errors))
	var step: TutorialData.Step = level.tutorial.steps[0]
	return TutorialDemo.run(step.demo, step.cue)


func _circle_rect(at: Vector2, radius: float) -> Rect2:
	return Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


func _overlap(a: Rect2, b: Rect2) -> bool:
	return a.grow(-0.05).intersects(b.grow(-0.05))


## Notes a broken rule (the message is only written for one).
func _note(problems: PackedStringArray, broken: bool, message: String, args: Array) -> void:
	if broken:
		problems.append(message % args)


func _assert_none(problems: PackedStringArray, what: String) -> void:
	assert_true(problems.is_empty(), "%s: %d of them, first %s" % [what, problems.size(), problems.slice(0, 6)])


# ----------------------------------------------------------------------------
# C7: words
# ----------------------------------------------------------------------------

func test_no_word_covers_anything_over_every_demo() -> void:
	var words: int = 0
	var left_out: PackedStringArray = PackedStringArray()
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var plan: Dictionary = entry["plan"]
			var where: String = entry["where"]
			var rects: Array[Rect2] = []
			for label: Dictionary in plan["labels"]:
				words += 1
				var rect: Rect2 = label["rect"]
				var said: Array = [where, label["text"]]
				_note(problems, int(label["px"]) < UiStyle.MIN_TEXT_PX, "%s: '%s' is too small", said)
				for piece: Rect2 in entry["pieces"]:
					_note(problems, _overlap(rect, piece), "%s: '%s' lies on a piece", said)
				for bead: Dictionary in plan["beads"]:
					_note(problems, _overlap(rect, _circle_rect(bead["at"], bead["radius"])), "%s: '%s' lies on a bead", said)
					_note(problems, (bead["count_rect"] as Rect2).has_area() and _overlap(rect, bead["count_rect"]), "%s: '%s' lies on a count", said)
				for lost: Dictionary in plan["lost"]:
					_note(problems, _overlap(rect, _circle_rect(lost["at"], lost["arm"])), "%s: '%s' lies on a cross", said)
				for other: Rect2 in rects:
					_note(problems, _overlap(rect.grow_individual(4.9, 0.0, 4.9, 0.0), other), "%s: '%s' runs into another word", said)
				rects.append(rect)
			if cell == 44.0:
				for text: String in plan["left_out"]:
					left_out.append("%s %s" % [where, text])
	_assert_none(problems, "words that cover something")
	assert_true(words > 200, "the demos have words (%d)" % words)
	# With no free place a word is left out: that must stay the exception.
	assert_true(left_out.size() <= 4, "words left out at 44 px: %s" % [left_out])


## The strokes of a cross reach a pixel out of its arms, and "lost" under it
## touched them (level 5 step 1): 2 px stay clear between the two.
func test_every_word_keeps_clear_of_a_cross() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var crosses: int = 0
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var plan: Dictionary = entry["plan"]
			for lost: Dictionary in plan["lost"]:
				crosses += 1
				var ink: Rect2 = _circle_rect(lost["at"], float(lost["arm"]) + 1.0)
				for label: Dictionary in plan["labels"]:
					_note(problems, _overlap(ink.grow(2.0), label["rect"]), "%s: '%s' at %s, the cross %s", [entry["where"], label["text"], label["rect"], ink])
	assert_true(crosses > 50, "the demos have crosses (%d)" % crosses)
	_assert_none(problems, "words nearer than 2 px to a cross")


## Fault 39 (level 22): "merge" stood by the wrong Kin.
func test_a_word_stands_by_its_own_operator() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var layout: Array[Dictionary] = (entry["run"] as TutorialDemo).frame(entry["beat"]).layout
			for label: Dictionary in (entry["plan"] as Dictionary)["labels"]:
				if label["kind"] == &"lost":
					continue
				var own: Vector2i = label["pos"]
				var near: float = TutorialPicture.distance(label["rect"], Rect2(Vector2(own) * cell, Vector2(cell, cell)))
				for piece: Dictionary in layout:
					var pos: Vector2i = piece["pos"]
					if pos != own:
						var other: float = TutorialPicture.distance(label["rect"], Rect2(Vector2(pos) * cell, Vector2(cell, cell)))
						_note(problems, other < near - 0.6, "%s: '%s' of %s stands nearer to the operator on %s", [entry["where"], label["text"], own, pos])
	_assert_none(problems, "words by the wrong operator")


## "merge" in the cell between two Kins could be the word of either one: a
## word beside its operator (not straight above or under it) keeps a fifth of
## a cell further from every other operator than from its own. Not at 28 px,
## which no phone's card comes down to at font 1.0: there the word beside one
## of two operators in a column (levels 22 and 58) has no such place.
func test_a_word_between_two_operators_is_never_in_doubt() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var beside: int = 0
	for cell: float in CELLS:
		if cell < 36.0:
			continue
		for entry: Dictionary in all_plans(cell):
			var layout: Array[Dictionary] = (entry["run"] as TutorialDemo).frame(entry["beat"]).layout
			var words: Dictionary = {}
			for label: Dictionary in (entry["plan"] as Dictionary)["labels"]:
				if label["kind"] != &"lost":
					words[label["pos"]] = label["text"]
			for label: Dictionary in (entry["plan"] as Dictionary)["labels"]:
				if label["kind"] == &"lost":
					continue
				var own: Vector2i = label["pos"]
				var home: Rect2 = Rect2(Vector2(own) * cell, Vector2(cell, cell))
				var rect: Rect2 = label["rect"]
				if absf(rect.get_center().x - home.get_center().x) <= cell * 0.5 + 0.01:
					continue
				beside += 1
				for piece: Dictionary in layout:
					var pos: Vector2i = piece["pos"]
					# Pieces that all say the same word leave nothing in doubt
					# (level 54: four Prisms, four times "split").
					if pos != own and words.get(pos, "") != label["text"]:
						var other: float = TutorialPicture.distance(rect, Rect2(Vector2(pos) * cell, Vector2(cell, cell)))
						_note(problems, other < TutorialPicture.distance(rect, home) + cell * 0.2 - 0.01,
							"%s: '%s' of %s could be the word of %s", [entry["where"], label["text"], own, pos])
	_assert_none(problems, "words in doubt")
	assert_true(beside > 20, "some words stand beside their operator (%d)" % beside)


## "copy", "x2" and "merge" stood in a heap beside one bead, between the two
## operators, with the middle of a side free at both. (The board is level 46
## step 2's of that day, kept here: a rewritten lesson changes no rule.)
func test_a_word_takes_a_free_middle_before_it_slides() -> void:
	var run: TutorialDemo = _demo_run({
		"grid_size": [7, 5],
		"sources": [{"position": [0, 0], "type": "red", "direction": "right"}, {"position": [5, 2], "type": "red", "direction": "left"}],
		"collection_zones": [{"position": [2, 4], "accepts": ["red"], "required": 3}],
		"operators": [{"type": "multiplier", "pos": [2, 0], "dir": "down"}, {"type": "adder", "pos": [2, 2], "dir": "down"}],
	})
	for cell: float in CELLS:
		var words: Array[Dictionary] = _operator_words(TutorialPicture.plan(run, 0, cell, BOX_WIDTH))
		assert_eq(words.size(), 2, "copy and merge at %d px" % int(cell))
		for word: Dictionary in words:
			var home: float = (float((word["pos"] as Vector2i).y) + 0.5) * cell
			assert_near((word["rect"] as Rect2).get_center().y, home, "'%s' beside its operator at %d px" % [word["text"], int(cell)], 1.0)


## Two Kins in a row in Hebrew: the right one's word stood above the grid and
## the left one's low at its Kin's corner, because a place inside the grid
## comes first. Once a word has opened the strip above the grid, that strip
## costs nothing, so the other word takes its middle there too. (The board is
## level 29 step 2's of that day.)
func test_a_strip_opened_by_one_word_is_free_for_the_next() -> void:
	I18n.apply(&"he")
	var run: TutorialDemo = _demo_run({
		"sources": [{"position": [0, 0], "type": "red", "direction": "right", "wave": [6]}, {"position": [4, 0], "type": "red", "direction": "left", "wave": [6]}],
		"collection_zones": [{"position": [1, 2], "accepts": ["red"], "required": 6}, {"position": [3, 2], "accepts": ["red"], "required": 6}],
		"operators": [{"type": "adder", "pos": [1, 0], "dir": "down"}, {"type": "adder", "pos": [3, 0], "dir": "down"}],
	})
	for cell: float in CELLS:
		var words: Array[Dictionary] = _operator_words(TutorialPicture.plan(run, 0, cell, BOX_WIDTH))
		assert_eq(words.size(), 2, "two words at %d px" % int(cell))
		var lines: Dictionary = {}
		for word: Dictionary in words:
			var home: float = (float((word["pos"] as Vector2i).x) + 0.5) * cell
			assert_near((word["rect"] as Rect2).get_center().x, home, "over the middle of its Kin at %d px" % int(cell), 1.0)
			lines[roundi((word["rect"] as Rect2).position.y)] = true
		assert_eq(lines.size(), 1, "both words on one line at %d px (%s)" % [int(cell), lines.keys()])
	I18n.apply(I18n.ENGLISH)
	I18n.clear_cache()


## Level 29 step 2: "merge" and "merge" stood in one heap in the cell between
## the two Kins. A word beside its operator keeps out of a cell that holds
## another operator's word (one under the upper and one above the lower of
## two operators in a column are clear: level 54 step 2).
func test_two_words_never_heap_between_their_operators() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var pairs: int = 0
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var words: Array[Dictionary] = _operator_words(entry["plan"])
			pairs += words.size() * (words.size() - 1) / 2
			for heap: String in _heaps(words, cell):
				problems.append("%s: %s" % [entry["where"], heap])
	_assert_none(problems, "words in one heap")
	assert_true(pairs > 100, "many pictures have two words (%d)" % pairs)


func _operator_words(plan: Dictionary) -> Array[Dictionary]:
	var words: Array[Dictionary] = []
	for label: Dictionary in plan["labels"]:
		if label["kind"] != &"lost":
			words.append(label)
	return words


## The pairs of words of two operators that stand in one cell, one of them
## beside its operator.
func _heaps(words: Array[Dictionary], cell: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for i: int in words.size():
		for k: int in range(i + 1, words.size()):
			if words[i]["pos"] == words[k]["pos"]:
				continue
			var beside: bool = false
			for word: Dictionary in [words[i], words[k]] as Array[Dictionary]:
				var middle: float = (float((word["pos"] as Vector2i).x) + 0.5) * cell
				beside = beside or absf((word["rect"] as Rect2).get_center().x - middle) > cell * 0.5 + 0.01
			var one: Vector2i = Vector2i(((words[i]["rect"] as Rect2).get_center() / cell).floor())
			if beside and one == Vector2i(((words[k]["rect"] as Rect2).get_center() / cell).floor()):
				out.append("'%s' of %s and '%s' of %s in the cell %s" % [words[i]["text"], words[i]["pos"], words[k]["text"], words[k]["pos"], one])
	return out


## The cross of a particle that a Barrier stopped stands on that Barrier, at
## the side the particle came from, and on no other piece.
func test_a_cross_at_a_barrier_stands_on_the_barrier() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var stopped: int = 0
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var run: TutorialDemo = entry["run"]
			for lost: Dictionary in (entry["plan"] as Dictionary)["lost"]:
				var pos: Vector2i = lost["pos"]
				if not run.level.walls.has(pos):
					continue
				stopped += 1
				var cross: Rect2 = _circle_rect(lost["at"], lost["arm"])
				var wall: Rect2 = Rect2(Vector2(pos) * cell, Vector2(cell, cell))
				_note(problems, not wall.grow(0.05).encloses(cross), "%s: the cross %s is not on the Barrier %s", [entry["where"], cross, wall])
				for piece: Rect2 in entry["pieces"]:
					_note(problems, not wall.grow(0.05).encloses(piece) and _overlap(cross, piece), "%s: the cross lies on another piece", [entry["where"]])
				_note(problems, (lost["at"] as Vector2).distance_to(wall.get_center()) < cell * 0.15, "%s: the cross hides which side it came from", [entry["where"]])
	_assert_none(problems, "crosses at a Barrier")
	assert_true(stopped >= CELLS.size(), "some particles are stopped by a Barrier (%d)" % stopped)


## Fault 169: "Unfed: one more. Fed: one back." is shown as the numbers the
## waiting Observer asked for, one after the other (2, then 3, then 2); the
## raised one has its waiting mark, as on the board.
func test_a_waiting_observer_shows_the_numbers_it_asked_for() -> void:
	var seen: int = 0
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var run: TutorialDemo = entry["run"]
			var trails: Dictionary[int, PackedInt32Array] = run.frame(entry["beat"]).waiting_trail
			var shown: Dictionary = {}
			for trail: Dictionary in (entry["plan"] as Dictionary)["trails"]:
				shown[trail["index"]] = trail
			for index: int in trails:
				if trails[index].size() < 2:
					continue
				assert_true(shown.has(index), "%s: the numbers have a place" % entry["where"])
				if not shown.has(index):
					continue
				seen += 1
				var numbers: PackedStringArray = PackedStringArray()
				var marks: int = 0
				var edge: float = (shown[index]["rect"] as Rect2).position.x
				for part: Dictionary in shown[index]["parts"]:
					var rect: Rect2 = part["rect"]
					assert_true((shown[index]["rect"] as Rect2).grow(0.05).encloses(rect), "%s: %s inside its box" % [entry["where"], part])
					assert_true(rect.position.x >= edge - 0.05, "%s: %s after the part before it" % [entry["where"], part])
					edge = rect.end.x
					if part["is"] == &"number":
						numbers.append(part["text"])
						assert_true(int(part["px"]) >= UiStyle.MIN_TEXT_PX, "%s: %d px" % [entry["where"], part["px"]])
					elif part["is"] == &"mark":
						marks += 1
				var wanted: PackedStringArray = PackedStringArray()
				var raised: int = 0
				for after: int in trails[index]:
					wanted.append(str(run.level.collectors[index].required + after))
					raised += after
				assert_eq(Array(numbers), Array(wanted), entry["where"])
				assert_eq(marks, raised, "%s: one mark per number it waits for" % entry["where"])
	assert_true(seen >= 3 * CELLS.size(), "levels 57, 58 and 59 show it (%d)" % seen)


## The numbers stand on the Observer's own line, beside its count, where the
## grid has the room there, so "2 > 3 > 4" (skipped) and "2 > 3 > 2" (fed)
## stand in the same place; the longer one was wedged between the Observer's
## marks and the bead under it.
func test_the_numbers_of_a_waiting_observer_stand_on_its_line() -> void:
	var board: Dictionary = {
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [1, 1, 1]}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red"], "required": 3}, {"position": [2, 0], "accepts": ["red"], "required": 2, "waiting": true}],
	}
	var skipped: Dictionary = board.merged({"turns": [{"actions": []}, {"actions": []}, {"actions": []}]})
	var fed: Dictionary = board.merged({"turns": [{"actions": []}, {"actions": [{"op": "place", "type": "adder", "pos": [2, 1], "dir": "up"}]}, {"actions": []}]})
	for cell: float in [60.0, 70.0, 84.0] as Array[float]:
		var home: Rect2 = Rect2(Vector2(2.0, 0.0) * cell, Vector2(cell, cell))
		var starts: Dictionary = {}
		for demo: Dictionary in [skipped, fed] as Array[Dictionary]:
			var plan: Dictionary = TutorialPicture.plan(_demo_run(demo), -1, cell, BOX_WIDTH)
			assert_eq((plan["trails"] as Array).size(), 1, "one waiting Observer")
			if (plan["trails"] as Array).is_empty():
				continue
			var rect: Rect2 = plan["trails"][0]["rect"]
			assert_near(rect.get_center().y, home.get_center().y, "on the Observer's line at %d px: %s" % [int(cell), rect], 1.0)
			assert_true(rect.position.x >= home.end.x, "beside it at %d px: %s" % [int(cell), rect])
			starts[roundi(rect.position.x)] = true
		assert_eq(starts.size(), 1, "both in one place at %d px (%s)" % [int(cell), starts.keys()])


func test_a_combo_has_a_line_of_its_own() -> void:
	var combos: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var plan: Dictionary = entry["plan"]
			var grid: Rect2 = Rect2(Vector2.ZERO, plan["grid"])
			var below: float = grid.end.y
			for combo: Dictionary in plan["combos"]:
				combos += 1
				var rect: Rect2 = combo["rect"]
				var said: Array = [entry["where"], combo["text"]]
				_note(problems, _overlap(rect, grid), "%s: '%s' lies on the grid", said)
				_note(problems, rect.size.x > BOX_WIDTH + 0.01, "%s: '%s' is too wide", said)
				_note(problems, int(combo["px"]) < UiStyle.MIN_TEXT_PX, "%s: '%s' is too small", said)
				_note(problems, rect.position.y < below - 0.01, "%s: '%s' lies on the line before it", said)
				below = rect.end.y
				for label: Dictionary in plan["labels"]:
					_note(problems, _overlap(rect, label["rect"]), "%s: '%s' lies on a word", said)
				for lost: Dictionary in plan["lost"]:
					_note(problems, _overlap(rect, _circle_rect(lost["at"], lost["arm"])), "%s: '%s' lies on a cross", said)
	_assert_none(problems, "combo names out of place")
	assert_true(combos > 40, "the demos show combos (%d)" % combos)


func test_everything_fits_the_room_the_plan_asks_for() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var plan: Dictionary = entry["plan"]
			var room: Rect2 = plan["room"]
			var where: String = entry["where"]
			_note(problems, not room.encloses(Rect2(Vector2.ZERO, plan["grid"]).grow(TutorialPicture.RIM)), "%s: the plate's rim", [where])
			for label: Dictionary in plan["labels"]:
				_note(problems, not room.encloses(label["rect"]), "%s: '%s'", [where, label["text"]])
			for combo: Dictionary in plan["combos"]:
				_note(problems, not room.encloses(combo["rect"]), "%s: '%s'", [where, combo["text"]])
			for lost: Dictionary in plan["lost"]:
				_note(problems, not room.encloses(_circle_rect(lost["at"], lost["arm"])), "%s: a cross", [where])
			for bead: Dictionary in plan["beads"]:
				_note(problems, (bead["count_rect"] as Rect2).has_area() and not room.encloses(bead["count_rect"]), "%s: a count", [where])
	_assert_none(problems, "things outside the room")


func test_the_largest_cell_that_fits_a_box() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for demo: Dictionary in all_demos():
		var run: TutorialDemo = demo["run"]
		for box: Vector2 in [Vector2(362.0, 300.0), Vector2(400.0, 230.0)] as Array[Vector2]:
			var best: Dictionary = TutorialPicture.fit(run, box, 72.0)
			var room: Rect2 = best["room"]
			var said: Array = [demo["where"], box, best["cell"], room]
			_note(problems, not bool(best["fits"]) or room.size.x > box.x + 0.01 or room.size.y > box.y + 0.01, "%s in %s at %d: does not fit (%s)", said)
			if float(best["cell"]) < 72.0:
				var wider: Rect2 = TutorialPicture.room_of(run, float(best["cell"]) + 1.0, box.x)
				_note(problems, wider.size.x <= box.x and wider.size.y <= box.y, "%s in %s at %d: one pixel more would fit too (%s)", said)
	_assert_none(problems, "cells that are not the largest")


## fit() keeps the rooms it worked out for the next box: with the kept ones
## it answers as it does without, and it draws up a picture once for each cell
## it tries. Another width costs no new picture, only the line of a combo's
## name where the box is too narrow for it: the card's plan asks for dozens of
## boxes at a large font scale, and a phone is slow.
func test_the_kept_rooms_change_nothing() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for demo: Dictionary in all_demos():
		var run: TutorialDemo = demo["run"]
		var named: bool = false
		for beat: TutorialDemo.Beat in run.beats:
			for label: Dictionary in run.frame(beat.index).labels:
				named = named or label["kind"] == &"combo"
		var rooms: Dictionary = {}
		for width: float in [420.0, 362.0, 300.0, 240.0, 180.0, 130.0] as Array[float]:
			var box: Vector2 = Vector2(width, 230.0)
			var kept: Dictionary = TutorialPicture.fit(run, box, 72.0, 18.0, rooms)
			_note(problems, kept != TutorialPicture.fit(run, box, 72.0, 18.0), "%s in %s: %s", [demo["where"], box, kept])
		var cells: Dictionary = {}
		var kept_rooms: int = 0
		var pictures: int = 0
		for key: Variant in rooms:
			if key is Vector2:
				kept_rooms += 1
				cells[(key as Vector2).x] = true
			elif key is float:
				pictures += 1
		_note(problems, not named and kept_rooms > cells.size(), "%s: %d rooms for %d cells", [demo["where"], kept_rooms, cells.size()])
		_note(problems, pictures != cells.size(), "%s: %d pictures for %d cells", [demo["where"], pictures, cells.size()])
	_assert_none(problems, "answers that differ")


# ----------------------------------------------------------------------------
# Beads and ways
# ----------------------------------------------------------------------------

func test_no_bead_lies_on_a_piece() -> void:
	var beads: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			for bead: Dictionary in (entry["plan"] as Dictionary)["beads"]:
				beads += 1
				var circle: Rect2 = _circle_rect(bead["at"], bead["radius"])
				var said: Array = [entry["where"], bead["count"], bead["density"]]
				for piece: Rect2 in entry["pieces"]:
					_note(problems, _overlap(circle, piece), "%s: a bead x%d of density %d lies on a piece", said)
				if int(bead["count"]) > 1:
					var count_rect: Rect2 = bead["count_rect"]
					_note(problems, not count_rect.has_area(), "%s: the count x%d of density %d has no place", said)
					_note(problems, _overlap(count_rect, circle), "%s: the count x%d of density %d lies on its bead", said)
					for piece: Rect2 in entry["pieces"]:
						_note(problems, _overlap(count_rect, piece), "%s: the count x%d of density %d lies on a piece", said)
	_assert_none(problems, "beads and counts out of place")
	assert_true(beads > 100, "the demos show beads (%d)" % beads)


func test_ways_stop_at_beads_counts_and_words() -> void:
	var ways: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for entry: Dictionary in all_plans(44.0):
		var plan: Dictionary = entry["plan"]
		var said: Array = [entry["where"]]
		for way: Dictionary in plan["ways"]:
			ways += 1
			var line: Rect2 = Rect2(way["from"], Vector2.ZERO).expand(way["to"]).grow(0.1)
			for bead: Dictionary in plan["beads"]:
				_note(problems, line.intersects(_circle_rect(bead["at"], bead["radius"])), "%s: a way crosses a bead", said)
				_note(problems, (bead["count_rect"] as Rect2).has_area() and line.intersects(bead["count_rect"]), "%s: a way crosses a count", said)
			for label: Dictionary in plan["labels"]:
				_note(problems, line.intersects(label["rect"]), "%s: a way crosses a word", said)
	_assert_none(problems, "ways over other things")
	assert_true(ways > 200, "the demos show ways (%d)" % ways)


## Small squares along the arrow of a move, `half` px to each side.
func _arrow_boxes(points: PackedVector2Array, half: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for index: int in points.size() - 1:
		var steps: int = maxi(1, ceili(points[index].distance_to(points[index + 1])))
		for step: int in steps + 1:
			out.append(_circle_rect(points[index].lerp(points[index + 1], float(step) / float(steps)), half))
	return out


## What is wrong with the arrow of `move` (points: its tail and its tip): it
## runs from beside the cell the piece left to beside the one it stands in, at
## least a cell long, aslant from the edge of the one to the edge of the
## other; over nothing, along no way, inside the plate's rim. Two cells that
## touch at a corner have none.
func _arrow_problems(entry: Dictionary, move: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var plan: Dictionary = entry["plan"]
	var cell: float = plan["cell"]
	var points: PackedVector2Array = move["points"]
	var gone: Vector2i = (move["to"] as Vector2i) - (move["from"] as Vector2i)
	var aslant: bool = gone.x != 0 and gone.y != 0
	if absi(gone.x) == 1 and absi(gone.y) == 1:
		_note(problems, not points.is_empty(), "%s: an arrow over a corner", [entry["where"]])
		return problems
	if points.size() != 2:
		problems.append("%s: a move without its arrow" % entry["where"])
		return problems
	var said: Array = ["%s, %s to %s" % [entry["where"], move["from"], move["to"]]]
	var forward: Vector2 = Vector2((move["to"] as Vector2i) - (move["from"] as Vector2i)).normalized()
	_note(problems, (points[1] - points[0]).normalized().dot(forward) < 0.999, "%s: the arrow points another way", said)
	_note(problems, points[0].distance_to(points[1]) < cell * (0.6 if aslant else 1.0) - 0.01, "%s: the arrow is too short", said)
	for end: Array in [[points[0], move["from"]], [points[1], move["to"]]]:
		var at: Vector2 = end[0]
		if aslant:
			var square: Rect2 = Rect2(Vector2(end[1] as Vector2i) * cell, Vector2(cell, cell))
			_note(problems, at.distance_to(at.clamp(square.position, square.end)) > maxf(5.0, cell * 0.3), "%s: an end stands in another cell", said)
			continue
		var off: Vector2 = at - (Vector2(end[1] as Vector2i) + Vector2(0.5, 0.5)) * cell
		_note(problems, absf(off.cross(forward)) < cell * 0.5, "%s: the arrow runs through its cell, not beside it", said)
	var boxes: Array[Rect2] = _arrow_boxes(points, 1.0)
	# The two back corners of the head.
	for turn: float in [-1.0, 1.0]:
		boxes.append(_circle_rect(points[1] - forward * cell * 0.2 + forward.orthogonal() * turn * cell * 0.1, 0.5))
	for box: Rect2 in boxes:
		for piece: Rect2 in entry["pieces"]:
			_note(problems, _overlap(box, piece), "%s: the arrow lies on a piece", said)
		for bead: Dictionary in plan["beads"]:
			_note(problems, _overlap(box, _circle_rect(bead["at"], bead["radius"])), "%s: the arrow lies on a bead", said)
			_note(problems, (bead["count_rect"] as Rect2).has_area() and _overlap(box, bead["count_rect"]), "%s: the arrow lies on a count", said)
		for label: Dictionary in plan["labels"]:
			_note(problems, _overlap(box, label["rect"]), "%s: the arrow lies on the word '%s'", said + [label["text"]])
		for mark: Dictionary in plan["lost"]:
			_note(problems, _overlap(box, _circle_rect(mark["at"], mark["arm"])), "%s: the arrow lies on a cross", said)
		_note(problems, not Rect2(Vector2.ZERO, plan["grid"]).grow(TutorialPicture.RIM).encloses(box), "%s: the arrow lies on the plate's rim", said)
	for way: Dictionary in plan["ways"]:
		var along: Vector2 = ((way["to"] as Vector2) - (way["from"] as Vector2)).normalized()
		if absf(along.dot(forward)) < 0.9:
			continue
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(way["from"], way["to"], points[0], points[1])
		_note(problems, near[0].distance_to(near[1]) < cell * 0.1, "%s: the arrow runs along a stream", said)
	return problems


func _moved_board(overrides: Dictionary, from: Array, to: Array) -> Dictionary:
	var board: Dictionary = {"operators": [{"type": "subtractor", "pos": from, "dir": "right"}],
		"turns": [{"actions": []}, {"actions": [{"op": "move", "from": from, "to": to}]}]}
	board.merge(overrides)
	var run: TutorialDemo = _demo_run(board)
	return {"where": "a board of its own", "run": run, "plan": TutorialPicture.plan(run, -1, 44.0, BOX_WIDTH), "pieces": TutorialPicture.piece_rects(run, -1, 44.0)}


## A moved piece's arrow never runs over a piece, a count or a word, nor along
## a stream (A07: on level 13 it lay on the stream, its head against the Kin's
## own arrow).
func test_the_arrow_of_a_move_covers_nothing_over_every_demo() -> void:
	# On the smallest cells a slanted way may have no room left: the dashed old
	# place and the frame tell it there.
	var bare: Array[String] = ["L52.2 wave 2 at 28 px"]
	var moves: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			for move: Dictionary in (entry["plan"] as Dictionary)["moves"]:
				moves += 1
				if (move["points"] as PackedVector2Array).is_empty() and bare.has(str(entry["where"])):
					continue
				problems.append_array(_arrow_problems(entry, move))
	_assert_none(problems, "arrows of a move")
	assert_true(moves >= 12, "the demos have moves (%d)" % moves)


## Each arrow starts at its own piece's old place: on level 40, where two
## pieces move side by side, the Tide's began on the Kin's dashed cell.
func test_the_arrow_of_a_move_starts_at_its_own_old_place() -> void:
	var pairs: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for cell: float in CELLS:
		for entry: Dictionary in all_plans(cell):
			var moves: Array = (entry["plan"] as Dictionary)["moves"]
			for move: Dictionary in moves:
				for other: Dictionary in moves:
					var points: PackedVector2Array = move["points"]
					if other == move or points.is_empty():
						continue
					pairs += 1
					_note(problems, Rect2(Vector2(other["from"] as Vector2i) * cell, Vector2(cell, cell)).has_point(points[0]), "%s: the arrow from %s starts on %s", [entry["where"], move["from"], other["from"]])
	_assert_none(problems, "arrows from another piece's place")
	assert_true(pairs > 0, "a demo moves two pieces (%d)" % pairs)


## Level 34 (the Tide changes sides): the arrow ran through the Observer and
## struck its number out. With an Emitter over the Observer it runs under it.
func test_an_arrow_runs_beside_what_stands_between() -> void:
	var entry: Dictionary = _moved_board({
		"sources": [{"position": [2, 0], "type": "red", "direction": "down", "wave": [1, 1]}, {"position": [0, 1], "type": "red", "direction": "right", "density": 3, "wave": [1, 0]},
			{"position": [4, 1], "type": "red", "direction": "left", "density": 3, "wave": [0, 1]}],
		"collection_zones": [{"position": [2, 1], "accepts": ["red"], "required": 8}],
		"turns": [{"actions": []}, {"actions": [{"op": "move", "from": [1, 1], "to": [3, 1]}, {"op": "rotate", "pos": [3, 1], "dir": "left"}]}],
	}, [1, 1], [3, 1])
	var move: Dictionary = entry["plan"]["moves"][0]
	var points: PackedVector2Array = move["points"]
	_assert_none(_arrow_problems(entry, move), "an arrow over other things")
	assert_eq(points[0].y, points[1].y, "a straight line")
	assert_true(points[0].y > 88.0 and points[0].y < 97.0, "just under the row of the Observer: %.1f" % points[0].y)
	assert_near(points[0].distance_to(points[1]), 88.0, "as long as the way: two cells")


## Between two neighbours too it is a cell long, and has a head to see.
func test_an_arrow_between_two_neighbours() -> void:
	var entry: Dictionary = _moved_board({
		"sources": [{"position": [0, 2], "type": "red", "direction": "right", "wave": [1, 1]}],
		"collection_zones": [{"position": [4, 2], "accepts": ["red"], "required": 2}],
	}, [2, 1], [3, 1])
	var move: Dictionary = entry["plan"]["moves"][0]
	_assert_none(_arrow_problems(entry, move), "an arrow over other things")
	assert_near((move["points"] as PackedVector2Array)[0].distance_to((move["points"] as PackedVector2Array)[1]), 44.0, "a cell long")


## Over a corner (level 34) there is none; across two cells (level 40) it runs
## from the one to the other.
func test_an_arrow_aslant() -> void:
	var one: Dictionary = _moved_board({
		"grid_size": [3, 4],
		"sources": [{"position": [2, 0], "type": "red", "direction": "down", "wave": [1, 1]}, {"position": [0, 1], "type": "red", "direction": "right", "density": 3, "wave": [1, 0]},
			{"position": [2, 3], "type": "red", "direction": "up", "density": 3, "wave": [0, 1]}],
		"collection_zones": [{"position": [2, 1], "accepts": ["red"], "required": 8}],
		"turns": [{"actions": []}, {"actions": [{"op": "move", "from": [1, 1], "to": [2, 2]}, {"op": "rotate", "pos": [2, 2], "dir": "up"}]}],
	}, [1, 1], [2, 2])
	_assert_none(_arrow_problems(one, one["plan"]["moves"][0]), "to the next cell")
	var two: Dictionary = _moved_board({
		"grid_size": [4, 4],
		"sources": [{"position": [0, 3], "type": "red", "direction": "right", "wave": [1, 1]}, {"position": [3, 0], "type": "red", "direction": "down", "wave": [1, 1]}],
		"collection_zones": [{"position": [3, 3], "accepts": ["red"], "required": 3}],
		"operators": [{"type": "adder", "pos": [1, 3], "dir": "right"}, {"type": "subtractor", "pos": [2, 3], "dir": "right"}],
		"turns": [{"actions": []}, {"actions": [{"op": "move", "from": [1, 3], "to": [3, 1]}, {"op": "move", "from": [2, 3], "to": [3, 2]}]}],
	}, [1, 3], [3, 1])
	for move: Dictionary in two["plan"]["moves"]:
		_assert_none(_arrow_problems(two, move), "from %s" % move["from"])


## With pieces on both sides no arrow is drawn: the dashed old place and the
## frame tell it. Over the plate's rim there is no place either.
func test_no_arrow_where_no_side_is_free() -> void:
	var cell: float = 44.0
	var grid: Rect2 = Rect2(0.0, 0.0, 132.0, 132.0)
	var ways: Array[Dictionary] = []
	var both: Array[Rect2] = [Rect2(46.0, 2.0, 40.0, 40.0), Rect2(46.0, 90.0, 40.0, 40.0)]
	assert_true(TutorialPicture.move_path(Vector2i(0, 1), Vector2i(2, 1), both, ways, cell, grid).is_empty(), "both sides taken")
	assert_eq(TutorialPicture.move_path(Vector2i(0, 1), Vector2i(2, 1), [both[0]] as Array[Rect2], ways, cell, grid).size(), 2, "one side taken")
	var top: PackedVector2Array = TutorialPicture.move_path(Vector2i(0, 0), Vector2i(2, 0), [] as Array[Rect2], ways, cell, grid)
	assert_true(top.size() == 2 and top[0].y > cell, "on the top row it runs under it, not over the rim: %s" % top)
	assert_true(TutorialPicture.move_path(Vector2i(0, 0), Vector2i(2, 0), [Rect2(46.0, 46.0, 40.0, 40.0)] as Array[Rect2], ways, cell, grid).is_empty(), "and nowhere else")


## Fault 40 (level 21): one particle that goes to a Kin and comes back out is
## drawn on its way there and on its way back, not as "x2" on one way.
func test_there_and_back_are_counted_apart() -> void:
	var run: TutorialDemo = _demo_run({
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [1]}],
		"operators": [{"type": "adder", "pos": [4, 1], "dir": "left"}],
		"collection_zones": [{"position": [4, 0], "accepts": ["red"], "required": 1}],
	})
	var dirs: Dictionary = {}
	for ghost: Dictionary in run.frame(0).ghosts:
		assert_eq(ghost["count"], 1, "one particle, never a count: %s" % [ghost])
		dirs[ghost["dir"]] = true
	assert_true(dirs.has(GameTypes.DIR_RIGHT) and dirs.has(GameTypes.DIR_LEFT), "there and back: %s" % [dirs])


# ----------------------------------------------------------------------------
# C6: one verdict for an Observer
# ----------------------------------------------------------------------------

func test_a_tick_only_for_exactly_the_number_over_every_demo() -> void:
	var ticks: int = 0
	var crosses: int = 0
	var kept: int = 0
	for demo: Dictionary in all_demos():
		var run: TutorialDemo = demo["run"]
		for beat: int in run.beats.size():
			var picture: TutorialDemo.Frame = run.frame(beat)
			var refused: Dictionary = {}
			for end: Dictionary in picture.ends:
				if end["kind"] == TutorialDemo.END_LOST:
					refused[end["pos"]] = true
			var verdicts: Dictionary = {}
			for verdict: Dictionary in TutorialPicture.verdicts(run, picture):
				verdicts[verdict["pos"]] = verdict["is"]
			assert_true(verdicts.size() <= run.level.collectors.size())
			for collector: LevelData.CollectorDef in run.level.collectors:
				var need: int = collector.required + (picture.waiting[collector.index] if collector.index < picture.waiting.size() else 0)
				var got: int = picture.delivered[collector.index] if collector.index < picture.delivered.size() else 0
				var said: StringName = verdicts.get(collector.pos, &"")
				var where: String = "%s wave %d %s at %d/%d" % [demo["where"], beat + 1, collector.pos, got, need]
				if refused.has(collector.pos) and not _is_won(run, picture):
					assert_eq(said, TutorialPicture.VERDICT_CROSS, "%s: a refused particle shows the cross alone" % where)
					crosses += 1
				elif got == need:
					kept += 1 if refused.has(collector.pos) else 0
					assert_eq(said, TutorialPicture.VERDICT_TICK, "%s: exactly its number" % where)
					ticks += 1
				elif got > need:
					assert_eq(said, TutorialPicture.VERDICT_OVER, "%s: too many" % where)
				else:
					assert_eq(said, &"", "%s: no tick while it is short" % where)
	assert_true(ticks > 60, "many demos fill an Observer (%d)" % ticks)
	assert_true(crosses > 0, "some demo refuses a particle (%d)" % crosses)
	assert_true(kept > 0, "some step about what arrives keeps its tick (%d)" % kept)


## Whether every Observer of `picture` holds exactly its number.
func _is_won(run: TutorialDemo, picture: TutorialDemo.Frame) -> bool:
	for collector: LevelData.CollectorDef in run.level.collectors:
		var need: int = collector.required + (picture.waiting[collector.index] if collector.index < picture.waiting.size() else 0)
		if collector.index >= picture.delivered.size() or picture.delivered[collector.index] != need:
			return false
	return true


## "Make the note the Observer wants" (level 54 step 4) ends at 2/2, the way
## a board is won: the half of another type that it turned away is no
## mistake, so the tick stands there. Where a particle is refused and the
## board is not won (levels 24, 26 and 44) it is the cross.
func test_a_won_demo_ends_with_the_tick() -> void:
	var seen: Dictionary = {}
	for demo: Dictionary in all_demos():
		var run: TutorialDemo = demo["run"]
		var picture: TutorialDemo.Frame = run.frame(-1)
		for end: Dictionary in picture.ends:
			for collector: LevelData.CollectorDef in run.level.collectors:
				if end["kind"] == TutorialDemo.END_LOST and end["pos"] == collector.pos:
					for verdict: Dictionary in TutorialPicture.verdicts(run, picture):
						if verdict["pos"] == collector.pos:
							seen[demo["where"]] = verdict["is"]
							assert_eq(verdict["is"], TutorialPicture.VERDICT_TICK if _is_won(run, picture) else TutorialPicture.VERDICT_CROSS, demo["where"])
	for where: String in ["L54.3", "L56.2", "L58.2"] as Array[String]:
		assert_eq(seen.get(where, &""), TutorialPicture.VERDICT_TICK, where)
	for where: String in ["L24.3", "L26.1", "L44.1"] as Array[String]:
		assert_eq(seen.get(where, &""), TutorialPicture.VERDICT_CROSS, where)


func test_too_many_shows_the_board_s_spill_and_no_tick() -> void:
	var run: TutorialDemo = _demo_run({
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [3]}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red"], "required": 2}],
	})
	var picture: TutorialDemo.Frame = run.frame(-1)
	assert_eq(picture.delivered[0], 3, "the hand-made demo sends one too many")
	var verdicts: Array[Dictionary] = TutorialPicture.verdicts(run, picture)
	assert_eq(verdicts.size(), 1)
	if verdicts.is_empty():
		return
	assert_eq(verdicts[0]["is"], TutorialPicture.VERDICT_OVER)
	var plan: Dictionary = TutorialPicture.plan(run, -1, 44.0, BOX_WIDTH)
	assert_true((plan["ticks"] as Array).is_empty(), "no tick at 3/2")
	assert_true((plan["refused"] as Array).is_empty(), "and no cross")
	assert_eq((plan["over"] as Array).size(), 1, "the plan says who got too many; the cell's own spill shows it (GridCell, test_grid_cell)")


# ----------------------------------------------------------------------------
# C5: the frame marks the right piece
# ----------------------------------------------------------------------------

func test_the_framed_piece_is_the_one_the_step_is_about() -> void:
	var framed: int = 0
	for demo: Dictionary in all_demos():
		var run: TutorialDemo = demo["run"]
		var step: TutorialData.Step = demo["step"]
		for touch: bool in [false, true]:
			var kinds: Array[StringName] = TutorialPicture.caption_kinds(step.shown_words(touch))
			var last: int = run.beats.size() - 1
			var touched: Array[Vector2i] = TutorialPicture.touched_cells(run, last, demo["before"])
			var shows_action: bool = false
			for beat: TutorialDemo.Beat in run.beats:
				shows_action = shows_action or not beat.actions.is_empty()
			var acting: Array[Dictionary] = TutorialPicture.acting(run)
			var order: Array[Vector2i] = []
			for piece: Dictionary in acting:
				order.append(piece["cell"])
			var subjects: Array[Dictionary] = TutorialPicture.subjects(run, last, kinds, demo["before"])
			var layout: Dictionary = {}
			for entry: Dictionary in run.beats[last].layout:
				layout[entry["pos"]] = entry["type"]
			var about_a_piece: bool = not touched.is_empty() or not order.is_empty() or layout.values().any(func(type: int) -> bool: return kinds.has(StringName(GameTypes.OP_TYPE_KEYS[type])))
			assert_eq(subjects.is_empty(), not about_a_piece, "%s: a step about a piece frames one, a step about a stream none" % demo["where"])
			var cells: Dictionary = {}
			var touched_types: Array[int] = []
			for cell: Vector2i in touched:
				touched_types.append(int(layout[cell]))
			for subject: Dictionary in subjects:
				var cell: Vector2i = subject["cell"]
				var type: int = subject["type"]
				var where: String = "%s framed %s" % [demo["where"], cell]
				framed += 1
				assert_false(cells.has(cell), "%s: once" % where)
				cells[cell] = true
				assert_eq(layout.get(cell, -1), type, "%s: a piece of that type stands there" % where)
				# Placed, turned or moved by the step; else one that acts: of
				# its type when the caption names it, among the first when it
				# names none.
				var acts: bool = false
				var some: bool = false
				for piece: Dictionary in acting:
					var counts: bool = int(piece["type"]) == type or subject["kind"] == &""
					some = some or counts
					acts = acts or (counts and piece["cell"] == cell and (subject["kind"] != &"" or piece["step"] == acting[0]["step"]))
				assert_true(cell in touched or acts or not some, "%s: touched %s, acting in order %s" % [where, touched, order])
				if subject["kind"] == &"":
					assert_true(touched.is_empty() or cell in touched, "%s: the touched pieces come first (%s)" % [where, touched])
					continue
				# A frame comes up with its word: one without a word never shows.
				assert_true(int(subject["nth"]) < kinds.count(subject["kind"]), "%s: the caption has its word" % where)
				if shows_action and type in touched_types and kinds.count(subject["kind"]) == 1:
					assert_true(cell in touched, "%s: the step shows which one it means (%s)" % [where, touched])
			# Every operator the caption names has a frame (fault 167); where
			# the step touches none, all of its type that act alike.
			for kind: StringName in kinds:
				var named: int = GameTypes.OP_TYPE_KEYS.find(String(kind))
				if named < 0 or not layout.values().has(named):
					continue
				var found: bool = false
				for subject: Dictionary in subjects:
					found = found or int(subject["type"]) == named
				assert_true(found, "%s: the %s in the caption has a frame" % [demo["where"], kind])
				if shows_action:
					continue
				var busy: bool = false
				for piece: Dictionary in acting:
					busy = busy or (int(piece["type"]) == named and not bool(piece["turned"]))
				for piece: Dictionary in acting:
					if int(piece["type"]) == named and bool(piece["turned"]) != busy:
						assert_true(cells.has(piece["cell"]), "%s: the %s at %s acts too" % [demo["where"], kind, piece["cell"]])
	assert_true(framed > 150, "the demos have framed pieces (%d)" % framed)


## Fault 62 (level 27) and 39 (level 22): two Kins on the board, and the
## frame stood on the wrong one.
func test_two_kins_frame_the_one_that_turned() -> void:
	var run: TutorialDemo = _demo_run({
		"operators": [{"type": "adder", "pos": [1, 1], "dir": "right"}, {"type": "adder", "pos": [3, 1], "dir": "up"}],
		"turns": [{"actions": [{"op": "rotate", "pos": [3, 1], "dir": "right"}]}],
	})
	var subjects: Array[Dictionary] = TutorialPicture.subjects(run, 0, [&"adder"] as Array[StringName], null)
	assert_eq(subjects.size(), 1)
	if not subjects.is_empty():
		assert_eq(subjects[0]["cell"], Vector2i(3, 1), "the Kin that turned, not the first one on the board")


## "One Kin turns, the next Kin joins" (level 22): two Kins, two frames.
func test_a_type_named_twice_frames_two_pieces() -> void:
	var run: TutorialDemo = _demo_run({
		"grid_size": [5, 3],
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [2]}],
		"operators": [{"type": "adder", "pos": [3, 1], "dir": "right"}, {"type": "adder", "pos": [1, 1], "dir": "right"}],
	})
	var subjects: Array[Dictionary] = TutorialPicture.subjects(run, 0, [&"adder", &"good", &"adder"] as Array[StringName], null)
	assert_eq(subjects.size(), 2)
	if subjects.size() == 2:
		assert_eq(subjects[0]["cell"], Vector2i(1, 1), "the first to act")
		assert_eq(subjects[1]["cell"], Vector2i(3, 1), "then the next")
		assert_eq(subjects[1]["nth"], 1)


## "This works with two Kin" (levels 7 and 10): one word, two frames.
func test_one_word_for_two_new_pieces_frames_both() -> void:
	var board: Dictionary = {"grid_size": [5, 3], "sources": [{"position": [0, 1], "type": "red", "direction": "right"}]}
	var with_two: Dictionary = board.duplicate()
	with_two["operators"] = [{"type": "adder", "pos": [1, 1], "dir": "right"}, {"type": "adder", "pos": [3, 1], "dir": "right"}]
	var subjects: Array[Dictionary] = TutorialPicture.subjects(_demo_run(with_two), 0, [&"adder"] as Array[StringName], _demo_run(board))
	assert_eq(subjects.size(), 2)
	for subject: Dictionary in subjects:
		assert_eq(subject["nth"], 0, "%s comes up with the caption's one word" % subject["cell"])


func test_without_an_action_the_first_to_act_is_framed() -> void:
	# The Kin at [3, 0] comes first in reading order; the one at [2, 1] acts.
	var run: TutorialDemo = _demo_run({
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [2]}],
		"operators": [{"type": "adder", "pos": [3, 0], "dir": "right"}, {"type": "adder", "pos": [2, 1], "dir": "right"}],
	})
	var subjects: Array[Dictionary] = TutorialPicture.subjects(run, 0, [] as Array[StringName], null)
	assert_eq(subjects.size(), 1)
	if not subjects.is_empty():
		assert_eq(subjects[0]["cell"], Vector2i(2, 1))


## "Two Kin make a corner" (level 16), "Give each stream its own Kin" (29):
## one word, and nothing shows that it means only one of them.
func test_one_word_means_every_piece_of_its_type_that_acts() -> void:
	var corner: TutorialDemo = _demo_run({
		"grid_size": [5, 3], "sources": [{"position": [0, 0], "type": "red", "direction": "right"}],
		"collection_zones": [{"position": [4, 2], "accepts": ["red"]}],
		"operators": [{"type": "adder", "pos": [2, 0], "dir": "down"}, {"type": "adder", "pos": [2, 2], "dir": "right"}, {"type": "adder", "pos": [0, 2], "dir": "right"}],
	})
	var cells: Array[Vector2i] = []
	for subject: Dictionary in TutorialPicture.subjects(corner, 0, [&"adder"] as Array[StringName], null):
		cells.append(subject["cell"])
	assert_eq(cells, [Vector2i(2, 0), Vector2i(2, 2)] as Array[Vector2i], "both that turn it, not the one with nothing to do")


## A Kin that merges is what "the Kin" does; one that only turns the stream
## on its way there is not meant.
func test_a_piece_that_only_turns_gives_way_to_one_that_does_more() -> void:
	var run: TutorialDemo = _demo_run({
		"grid_size": [7, 3], "sources": [{"position": [0, 0], "type": "red", "direction": "right"}, {"position": [6, 2], "type": "red", "direction": "left"}],
		"collection_zones": [{"position": [0, 2], "accepts": ["red"], "required": 2}],
		"operators": [{"type": "adder", "pos": [2, 0], "dir": "down"}, {"type": "adder", "pos": [2, 2], "dir": "left"}],
	})
	var turned: Array[bool] = []
	for piece: Dictionary in TutorialPicture.acting(run):
		turned.append(piece["turned"])
	assert_eq(turned, [true, false] as Array[bool], "the first turns one particle, the second merges two")
	var subjects: Array[Dictionary] = TutorialPicture.subjects(run, 0, [&"adder"] as Array[StringName], null)
	assert_eq(subjects.size(), 1)
	if subjects.size() == 1:
		assert_eq(subjects[0]["cell"], Vector2i(2, 2), "the one that merges")


## "Each shift goes one type on" (level 54): four Prisms at the same moment.
func test_all_that_act_first_together_are_framed() -> void:
	var run: TutorialDemo = _demo_run({
		"grid_size": [5, 3],
		"sources": [{"position": [0, 0], "type": "red", "direction": "right", "density": 4}, {"position": [0, 2], "type": "red", "direction": "right", "density": 4}],
		"collection_zones": [{"position": [4, 0], "accepts": ["red", "blue"], "required": 4}, {"position": [4, 2], "accepts": ["red", "blue"], "required": 4}],
		"operators": [{"type": "divider", "pos": [1, 0], "dir": "right"}, {"type": "divider", "pos": [1, 2], "dir": "right"}, {"type": "subtractor", "pos": [3, 2], "dir": "right"}],
	})
	var cells: Array[Vector2i] = []
	for subject: Dictionary in TutorialPicture.subjects(run, 0, [&"red"] as Array[StringName], null):
		cells.append(subject["cell"])
	assert_eq(cells, [Vector2i(1, 0), Vector2i(1, 2)] as Array[Vector2i], "the two Prisms, not the Tide after them")


func test_a_changed_board_frames_what_changed_since_the_step_before() -> void:
	var before: TutorialDemo = _demo_run({"operators": [{"type": "adder", "pos": [1, 1], "dir": "right"}]})
	var now: TutorialDemo = _demo_run({"operators": [
		{"type": "adder", "pos": [1, 1], "dir": "right"}, {"type": "adder", "pos": [3, 1], "dir": "right"}]})
	assert_eq(TutorialPicture.touched_cells(now, 0, before), [Vector2i(3, 1)] as Array[Vector2i])
	assert_true(TutorialPicture.touched_cells(now, 0, null).is_empty(), "no step before: nothing changed")
	var other: TutorialDemo = _demo_run({"grid_size": [6, 3], "operators": [{"type": "adder", "pos": [2, 1], "dir": "right"}]})
	assert_true(TutorialPicture.touched_cells(now, 0, other).is_empty(), "another board: nothing to compare")


# ----------------------------------------------------------------------------
# Languages: the words are longer, the rules are the same
# ----------------------------------------------------------------------------

func test_words_keep_clear_in_every_language() -> void:
	var spoken: StringName = I18n.language()
	var problems: PackedStringArray = PackedStringArray()
	for code: StringName in [&"ru", &"pl", &"uk", &"nl", &"he", &"rm"] as Array[StringName]:
		I18n.apply(code)
		for cell: float in [44.0, 50.0, 70.0] as Array[float]:
			for demo: Dictionary in all_demos():
				var run: TutorialDemo = demo["run"]
				var last: int = run.beats.size() - 1
				var plan: Dictionary = TutorialPicture.plan(run, last, cell, BOX_WIDTH)
				var rects: Array[Rect2] = []
				var pieces: Array[Rect2] = TutorialPicture.piece_rects(run, last, cell)
				for label: Dictionary in plan["labels"]:
					var rect: Rect2 = label["rect"]
					var said: Array = [code, demo["where"], int(cell), label["text"]]
					for piece: Rect2 in pieces:
						_note(problems, _overlap(rect, piece), "%s %s at %d: '%s' lies on a piece", said)
					for bead: Dictionary in plan["beads"]:
						_note(problems, _overlap(rect, _circle_rect(bead["at"], bead["radius"])), "%s %s at %d: '%s' lies on a bead", said)
					for other: Rect2 in rects:
						_note(problems, _overlap(rect.grow_individual(4.9, 0.0, 4.9, 0.0), other), "%s %s at %d: '%s' runs into another word", said)
					rects.append(rect)
				for heap: String in _heaps(_operator_words(plan), cell):
					problems.append("%s %s at %d: %s" % [code, demo["where"], int(cell), heap])
				for combo: Dictionary in plan["combos"]:
					_note(problems, (combo["rect"] as Rect2).size.x > BOX_WIDTH + 0.01, "%s %s at %d: '%s' is too wide", [code, demo["where"], int(cell), combo["text"]])
	I18n.apply(spoken)
	I18n.clear_cache()
	_assert_none(problems, "words out of place in another language")
