extends "res://tests/test_base.gd"
## The result screen's lines that count pieces (phone audit 2026-12-22, rule
## G5, faults #200 and #202): what a level that stars by pieces says in place
## of a score, and the par line of a score level. ParCount writes them.

const ParCount := preload("res://src/systems/par_count.gd")
const ScoreManager := preload("res://src/systems/score_manager.gd")


func test_a_score_level_says_pieces() -> void:
	assert_eq(ParCount.result_text(2, 2), "You used 2 pieces. The best is 2.")
	assert_eq(ParCount.result_text(3, 2), "You used 3 pieces. The best is 2.")
	assert_eq(ParCount.result_text(1, 1), "You used 1 piece. The best is 1.", "one piece has its own form")
	assert_eq(ParCount.result_text(1, 2), "", "fewer than the stored line: 2 is not the best")


func test_a_pieces_level_says_what_was_used_and_the_best() -> void:
	assert_eq(ParCount.stars_text(3, 2), "You used 3 pieces. The best is 2.")
	assert_eq(ParCount.stars_text(2, 1), "You used 2 pieces. The best is 1.")
	assert_eq(ParCount.stars_text(2, 2), "2 pieces: that is the best.")
	assert_eq(ParCount.stars_text(1, 1), "1 piece: that is the best.")
	assert_eq(ParCount.stars_text(1, 2), "1 piece: that is the best.", "never sends the player up to a worse number")


func test_the_next_star_is_a_number_of_pieces() -> void:
	assert_eq(ParCount.next_star_text(2, 1), "Win with 1 piece for the next star.")
	assert_eq(ParCount.next_star_text(2, 3), "Win with 3 pieces for the next star.")
	assert_eq(ParCount.next_star_text(1, 3), "Win with 4 pieces for the next star.")
	assert_eq(ParCount.next_star_text(3, 1), "", "no star is left")
	assert_eq(ParCount.next_star_text(0, 1), "", "no win yet")


## The number the line names really brings the next star, and one piece more
## does not (ScoreManager.stars_for_pieces()).
func test_the_next_star_agrees_with_the_star_rule() -> void:
	for best: int in range(1, 6):
		for used: int in range(best + 1, best + 5):
			var stars: int = ScoreManager.stars_for_pieces(true, used, best)
			var need: int = ParCount.next_star_pieces(stars, best)
			assert_eq(ScoreManager.stars_for_pieces(true, need, best), stars + 1, "best %d, used %d: %d pieces" % [best, used, need])
			assert_true(ScoreManager.stars_for_pieces(true, need + 1, best) <= stars, "best %d, used %d: one more does not" % [best, used])
