extends "res://tests/test_base.gd"
## ParCount: the par chip's count (spec 15.38, design Part E "Par chip").
## "Used" is the most pieces on the board when a wave is sent, counted the
## same way for the player and for the stored solution (Task 5.1).

const ParCount := preload("res://src/systems/par_count.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const ParChip := preload("res://src/ui/par_chip.gd")


func after_each() -> void:
	I18n.apply(I18n.ENGLISH)


func _file_level(n: int) -> LevelData:
	var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
	var level: LevelData = LevelData.load_from_file(path)
	assert_true(level.is_valid(), "level %d loads" % n)
	return level


func test_peak() -> void:
	assert_eq(ParCount.peak([1, 3, 2] as Array[int]), 3)
	assert_eq(ParCount.peak([] as Array[int]), 0)


func test_move_or_turn_keeps_the_count() -> void:
	# A wave with one operator, moved and turned: still one.
	assert_eq(ParCount.used_so_far([1] as Array[int], 1), 1)
	assert_eq(ParCount.used_so_far([] as Array[int], 1), 1)
	var level: LevelData = make_level({
		"operators_available": {"adder": 2},
		"turns": 2,
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"solution": [
			{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]},
			{"turn": 1, "actions": [
				{"op": "move", "from": [3, 3], "to": [2, 3]},
				{"op": "rotate", "pos": [2, 3], "dir": "left"},
			]},
		],
	})
	assert_eq(ParCount.of_solution(level), 1, "a move and a turn cost nothing")


func test_par_counts_pieces_at_the_pulse() -> void:
	# The count of an earlier pulse stays; the board now can raise it.
	assert_eq(ParCount.used_so_far([2] as Array[int], 1), 2)
	assert_eq(ParCount.used_so_far([1] as Array[int], 3), 3)
	# Two placed and one removed before wave 1's pulse: one piece was sent.
	var level: LevelData = make_level({
		"operators_available": {"adder": 2},
		"turns": 2,
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"solution": [
			{"turn": 0, "actions": [
				{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
				{"op": "place", "type": "adder", "pos": [1, 1], "dir": "down"},
				{"op": "remove", "pos": [1, 1]},
			]},
		],
	})
	assert_eq(ParCount.of_solution(level), 1, "a piece cleared before the pulse does not count")
	var later: LevelData = make_level({
		"operators_available": {"adder": 2},
		"turns": 2,
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"solution": [
			{"turn": 0, "actions": [
				{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
				{"op": "place", "type": "adder", "pos": [1, 1], "dir": "down"},
			]},
			{"turn": 1, "actions": [{"op": "remove", "pos": [1, 1]}]},
		],
	})
	assert_eq(ParCount.of_solution(later), 2, "the most at any pulse")


func test_of_solution_level_fourteen() -> void:
	assert_eq(ParCount.of_solution(_file_level(14)), 2)


func test_of_solution_without_solution() -> void:
	assert_eq(ParCount.of_solution(null), 0)
	assert_eq(ParCount.of_solution(make_level({})), 0)


func test_chip_texts() -> void:
	var level: LevelData = _file_level(14)
	assert_eq(ParCount.label_for(level), Names.operator(ADDER), "one type: its display name")
	assert_eq(ParCount.chip_text(2, 1), "Used 2 · best 1", "the same words on every level (E6)")
	var mixed: LevelData = make_level({"operators_available": {"adder": 1, "subtractor": 1}})
	assert_eq(ParCount.label_for(mixed), "Pieces", "two or more types")
	assert_eq(ParCount.spoken_text(3, 2), "3 pieces used; the best solution uses 2.")
	assert_eq(ParCount.spoken_text(1, 1), "1 piece used; the best solution uses 1.")
	assert_eq(ParCount.result_text(3, 2), "You used 3 pieces. The best is 2.")


## The chip's two GIVE-WAY forms: both say which number is the best (fault
## M20: "Used 0/4" read as a limit of four), the short one is narrower; the
## accessible name and tooltip stay the full sentence in both.
func test_chip_forms_give_way() -> void:
	var chip: ParChip = ParChip.new()
	chip.set_par(Names.operator(ADDER), 2, 1, 3)
	assert_eq(chip.form(), ParChip.FORM_FULL)
	assert_eq(chip.shown_text(), "Used 2 · best 1")
	chip.set_form(ParChip.FORM_SHORT)
	assert_eq(chip.shown_text(), "2 · best 1")
	assert_eq(chip.accessibility_name, "2 pieces used; the best solution uses 1.")
	assert_eq(chip.tooltip_text, chip.accessibility_name)
	assert_true(chip.width_for(ParChip.FORM_FULL) > chip.width_for(ParChip.FORM_SHORT), "the short form is narrower")
	assert_eq(chip.strip_size(1000.0).x, chip.width_for(ParChip.FORM_SHORT), "the form shown sets the width")
	chip.free()


## A try won with fewer pieces than the stored line: the chip keeps its count
## and calls nothing the best, in both forms and in the room it had; while a
## wave is planned, and on a win with as many, it compares as always.
func test_chip_of_a_beaten_line() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var chip: ParChip = ParChip.new()
		chip.set_par("", 1, 2, 4, true)
		for form: int in ParChip.FORMS:
			chip.set_form(form)
			assert_eq(chip.shown_text(), ParCount.beaten_text(1), "%s, form %d" % [code, form])
			assert_true(chip.drawn_rect().size.x <= chip.width_for(form), "%s, form %d: it fits its room" % [code, form])
		assert_eq(chip.accessibility_name, ParCount.beaten_spoken(1), "%s, heard" % code)
		chip.free()
	I18n.apply(I18n.ENGLISH)
	assert_eq(ParCount.beaten_text(1), "Used 1")
	assert_eq(ParCount.beaten_spoken(2), "2 pieces used.")
	var plain: ParChip = ParChip.new()
	plain.set_par("", 1, 2, 4)
	assert_eq(plain.shown_text(), "Used 1 · best 2", "planning")
	plain.set_par("", 2, 2, 4, true)
	assert_eq(plain.shown_text(), "Used 2 · best 2", "won with as many")
	plain.free()


## The word "best" stands between the two numbers in every language and in
## both forms (the short one is the full one without "Used"), never a stroke,
## which reads as a limit; the short form fits a phone's narrowest side column
## in 12 px, the type it goes down to there at font scale 2.0.
func test_chip_keeps_its_word_in_every_language() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var chip: ParChip = ParChip.new()
		chip.set_par("", 2, 1, 12)
		var full: String = chip.form_text(ParChip.FORM_FULL, 2, 1)
		var short: String = chip.form_text(ParChip.FORM_SHORT, 2, 1)
		assert_true(full.ends_with(" " + short), "%s: '%s' and '%s'" % [code, full, short])
		assert_true(short.begins_with("2 · ") and short.ends_with(" 1") and not short.contains("/"), "%s: '%s'" % [code, short])
		assert_true(short.trim_prefix("2 · ").trim_suffix(" 1").length() >= 4, "%s: '%s' says which one is the best" % [code, short])
		assert_true(chip.width_for(ParChip.FORM_SHORT) <= 186.0, "%s: '%s' in 12 px (%.0f)" % [code, short, chip.width_for(ParChip.FORM_SHORT)])
		chip.free()
