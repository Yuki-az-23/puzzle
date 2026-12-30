extends RefCounted
## ParCount: the par chip's count (spec 15.38, design
## docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md Part E,
## "Par chip"). Pure: no scene tree, no autoloads. On a score level it is
## display only: no rule, score, star, sound, action log or play data field
## reads it. On a level that stars by pieces (levels 1-10, spec 15.41) the
## same count is the star rule (ScoreManager.stars_for_pieces(), below);
## still no rule of play, score, sound or action log event reads it.
##
##     const ParCount := preload("res://src/systems/par_count.gd")
##     var best: int = ParCount.of_solution(level)
##     var used: int = ParCount.used_so_far(pulse_counts, board_now)
##     ParCount.chip_text(used, best)                # "Used 2 · best 1"
##
## HOW "USED" IS COUNTED (Task 5.1, first-world design): the pieces
## (operators) on the board at each pulse, and "used" is the most of them over
## the pulses of the try, counted the same way for the player and for
## of_solution() (the stored line). A piece placed and cleared again before
## the pulse does not count, and a move or a turn costs nothing. While a wave
## is planned the count is the pulses so far and the number on the board now
## (`board_now`), so it never drops below what was sent. Piece stars
## ("stars_by": "pieces") read the same number (GameSession.pieces_at_pulse /
## pieces_used(), par_best = of_solution()). On such a level the result
## screen has no score: under the stars it says stars_text() and
## next_star_text(), and the chip shows only after the level's first win.
##
## TEXTS (every one through I18n): chip_text() "Used 2 · best 1" (the same
## words on every level, mobile audit design 2026-12-22, E6; label_for() is
## kept for its callers and is no longer drawn), spoken_text() its accessible
## name ("2 operators used; the best solution uses 1."), result_text() a
## score level's line on the result screen's Summary ("You used 2 pieces. The
## best is 1."). On a level that stars by pieces: stars_text() ("You used 3
## pieces. The best is 2.", at the best "2 pieces: that is the best.") and
## next_star_text() ("Win with 2 pieces for the next star."). None of them
## names a cell, place or direction of the solution.
##
## BEATEN (0.43.3): on a score level the stored line is the best by score, and
## a try can win with fewer pieces (beaten()). Its count is then never called
## the best: the chip says beaten_text() ("Used 1"), is heard as
## beaten_spoken(), and result_text() is "". On levels 1-10 the stored line is
## proven to be the fewest, so it cannot be beaten there.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")


## The largest number in `per_wave_counts` (0 for none): the most operators
## on the board at any pulse.
static func peak(per_wave_counts: Array[int]) -> int:
	var most: int = 0
	for count: int in per_wave_counts:
		most = maxi(most, count)
	return most


## The stored solution's count: its actions played in turn order, a place
## adds one, a remove takes one away, a move or a turn changes nothing
## (operators stay between waves); the board is counted at each turn's pulse,
## after that turn's actions. 0 without a level or a solution.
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


## The count now: the most pieces at any pulse so far (`pulse_counts`) and
## `board_now`, the pieces on the board in the wave being planned.
static func used_so_far(pulse_counts: Array[int], board_now: int) -> int:
	return maxi(peak(pulse_counts), board_now)


## The operator types `level` offers (stock above 0).
static func offered_types(level: LevelData) -> Array[int]:
	var types: Array[int] = []
	if level == null:
		return types
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if level.stock_of(op_type) > 0:
			types.append(op_type)
	return types


## What the level's pieces are called: the display name of its one operator
## type, "Pieces" when it offers two or more (or none).
static func label_for(level: LevelData) -> String:
	var types: Array[int] = offered_types(level)
	if types.size() == 1:
		return Names.operator(types[0])
	return I18n.t("Pieces")


## "Used 2 · best 1".
static func chip_text(used: int, best: int) -> String:
	return I18n.t("Used %d · best %d") % [used, best]


## True when `used` is fewer than the stored line's count (BEATEN).
static func beaten(used: int, best: int) -> bool:
	return used < best


## The chip once a try was won with fewer pieces than the stored line.
static func beaten_text(used: int) -> String:
	return I18n.t("Used %d") % used


## Its accessible name and tooltip then.
static func beaten_spoken(used: int) -> String:
	return I18n.tn("%d piece used.", "%d pieces used.", used) % used


## The chip's accessible name and tooltip.
static func spoken_text(used: int, best: int) -> String:
	return I18n.tn("%d piece used; the best solution uses %d.", "%d pieces used; the best solution uses %d.", used) % [used, best]


## The result screen's Summary line on a score level; "" with fewer pieces than
## the stored line (BEATEN).
static func result_text(used: int, best: int) -> String:
	if beaten(used, best):
		return ""
	return I18n.tn("You used %d piece. The best is %d.", "You used %d pieces. The best is %d.", used) % [used, best]


## Under the stars of a won level that stars by pieces: what was used and the
## best there is.
static func stars_text(used: int, best: int) -> String:
	if used <= best:
		return I18n.tn("%d piece: that is the best.", "%d pieces: that is the best.", used) % used
	return I18n.tn("You used %d piece. The best is %d.", "You used %d pieces. The best is %d.", used) % [used, best]


## The most pieces that bring one star more than `stars` on a level that
## stars by pieces (ScoreManager.stars_for_pieces()); 0 when there is none to
## name (3 stars, or no win yet).
static func next_star_pieces(stars: int, best: int) -> int:
	match stars:
		1:
			return best + 1
		2:
			return best
	return 0


## What brings the next star there, "" when there is none to name.
static func next_star_text(stars: int, best: int) -> String:
	var need: int = next_star_pieces(stars, best)
	if need <= 0:
		return ""
	return I18n.tn("Win with %d piece for the next star.", "Win with %d pieces for the next star.", need) % need
