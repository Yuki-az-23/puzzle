extends "res://tests/test_base.gd"
## ParCount: the par chip's count (spec 15.38, design Part E "Par chip").
## "Used" is the most pieces on the board when a wave is sent, counted the
## same way for the player and for the stored solution (Task 5.1).

const ParCount := preload("res://src/systems/par_count.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const ParChip := preload("res://src/ui/par_chip.gd")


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
	assert_eq(ParCount.chip_text(level, 2, 1), "%s 2 · best 1" % Names.operator(ADDER))
	var mixed: LevelData = make_level({"operators_available": {"adder": 1, "subtractor": 1}})
	assert_eq(ParCount.label_for(mixed), "Operators", "two or more types")
	assert_eq(ParCount.spoken_text(3, 2), "3 operators used; the best solution uses 2.")
	assert_eq(ParCount.spoken_text(1, 1), "1 operator used; the best solution uses 1.")
	assert_eq(ParCount.result_text(3, 2), "You used 3; best is 2.")


## The chip's GIVE-WAY forms (controller ruling, Task 24): full, without the
## name, numbers only; each narrower than the one before; the accessible
## name and tooltip stay the full sentence in every form.
func test_chip_forms_give_way() -> void:
	var chip: ParChip = ParChip.new()
	chip.set_par(Names.operator(ADDER), 2, 1, 3)
	assert_eq(chip.form(), ParChip.FORM_FULL)
	assert_eq(chip.shown_text(), "%s 2 · best 1" % Names.operator(ADDER))
	chip.set_form(ParChip.FORM_COUNTS)
	assert_eq(chip.shown_text(), "2 · best 1")
	chip.set_form(ParChip.FORM_SHORT)
	assert_eq(chip.shown_text(), "2/1")
	assert_eq(chip.accessibility_name, "2 operators used; the best solution uses 1.")
	assert_eq(chip.tooltip_text, chip.accessibility_name)
	assert_true(chip.width_for(ParChip.FORM_FULL) > chip.width_for(ParChip.FORM_COUNTS), "no name is narrower")
	assert_true(chip.width_for(ParChip.FORM_COUNTS) > chip.width_for(ParChip.FORM_SHORT), "numbers only is narrowest")
	assert_eq(chip.strip_size(1000.0).x, chip.width_for(ParChip.FORM_SHORT), "the form shown sets the width")
	chip.free()
