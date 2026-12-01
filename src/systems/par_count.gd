extends RefCounted
## ParCount: the par chip's count (spec 15.38, design
## docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md Part E,
## "Par chip"). Pure: no scene tree, no autoloads. Display only: no rule,
## score, star, sound, action log or play data field reads it.
##
##     const ParCount := preload("res://src/systems/par_count.gd")
##     var best: int = ParCount.of_solution(level)
##     var used: int = ParCount.used_so_far(history_peaks, wave_peak_now)
##     chip.text = ParCount.chip_text(level, used, best)   # "Kin 2 · best 1"
##
## HOW "USED" IS COUNTED: the most operators on the board at once in any
## wave of the try (the peak), the same way for the player and for the
## stored solution. A move or a turn costs nothing; an operator placed and
## later removed still counts, because it was used. While a wave is planned
## the count is the peak so far: the finished waves' peaks and the peak of
## the wave being planned (the board keeps that one; it is at least the
## number on the board now).
##
## TEXTS (every one through I18n): chip_text() "Kin 2 · best 1" (the display
## name of the level's one operator type, or "Operators" on a level that
## offers two or more types), spoken_text() its accessible name
## ("2 operators used; the best solution uses 1."), result_text() the result
## screen's Summary line ("You used 2; best is 1."). None of them names a
## cell, place or direction of the solution.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")


## The largest number in `per_wave_counts` (0 for none): the most operators
## on the board in any wave.
static func peak(per_wave_counts: Array[int]) -> int:
	var most: int = 0
	for count: int in per_wave_counts:
		most = maxi(most, count)
	return most


## The stored solution's peak: its actions played in turn order, a place
## adds one, a remove takes one away, a move or a turn changes nothing
## (operators stay between waves). 0 without a level or a solution.
static func of_solution(level: LevelData) -> int:
	if level == null or not level.has_solution:
		return 0
	# Sorted by turn only: LevelData refuses a solution that lists a turn
	# twice, so the order is total and the sort's stability does not matter.
	var entries: Array[Dictionary] = level.solution.duplicate()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("turn", 0)) < int(b.get("turn", 0)))
	var on_board: int = 0
	var most: int = 0
	for entry: Dictionary in entries:
		var actions: Array = entry.get("actions", [])
		for action: Variant in actions:
			if not (action is Dictionary):
				continue
			match str((action as Dictionary).get("op", "")):
				"place":
					on_board += 1
				"remove":
					on_board = maxi(0, on_board - 1)
			most = maxi(most, on_board)
	return most


## The count the chip shows now: the peak of the finished waves
## (`history_peaks`) and `board_now` (the wave being planned: the most on
## the board in it so far).
static func used_so_far(history_peaks: Array[int], board_now: int) -> int:
	return maxi(peak(history_peaks), board_now)


## The operator types `level` offers (stock above 0).
static func offered_types(level: LevelData) -> Array[int]:
	var types: Array[int] = []
	if level == null:
		return types
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if level.stock_of(op_type) > 0:
			types.append(op_type)
	return types


## The chip's first word: the display name of the level's one operator type,
## "Operators" when it offers two or more (or none).
static func label_for(level: LevelData) -> String:
	var types: Array[int] = offered_types(level)
	if types.size() == 1:
		return Names.operator(types[0])
	return I18n.t("Operators")


## "Kin 2 · best 1".
static func chip_text(level: LevelData, used: int, best: int) -> String:
	return I18n.t("%s %d · best %d") % [label_for(level), used, best]


## The chip's accessible name and tooltip.
static func spoken_text(used: int, best: int) -> String:
	return I18n.tn("%d operator used; the best solution uses %d.", "%d operators used; the best solution uses %d.", used) % [used, best]


## The result screen's Summary line.
static func result_text(used: int, best: int) -> String:
	return I18n.t("You used %d; best is %d.") % [used, best]
