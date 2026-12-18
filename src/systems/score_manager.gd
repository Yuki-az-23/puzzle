extends RefCounted
## Scoring rules (spec 15.5) and the running score of one level.
##
##     const ScoreManager := preload("res://src/systems/score_manager.gd")
##
## The static functions are the rules; an instance holds the running total and
## the level's star thresholds.
## - Collected particle: density x 10, tripled if Refined.
## - Turn score: collected points x turn multiplier + combo bonuses
##   (+100 for a perfect turn).
## - End of a WON level: +50 per operator left in stock, +200 near-miss bonus.
## - Pieces levels ("stars_by": "pieces"): stars_for_pieces() counts the most
##   pieces on the board at a pulse against the stored solution's.
## - Stars: 0 unless the level was won; a win is always at least 1 star;
##   score >= 2_star gives 2; score >= 3_star gives 3.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const Self := preload("res://src/systems/score_manager.gd")

## Running score for the level.
var score: int = 0
## Score needed for 2 stars.
var star_2: int = 0
## Score needed for 3 stars.
var star_3: int = 0
## Score gained on each resolved turn, in order (end-of-level bonuses are
## included in the last entry).
var turn_scores: Array[int] = []


## Score state at the start of `level`.
static func from_level(level: LevelData) -> Self:
	var manager: Self = Self.new()
	manager.star_2 = level.star_2
	manager.star_3 = level.star_3
	return manager


## Points for one collected particle.
static func particle_points(density: int, refined: bool) -> int:
	var points: int = density * GameTypes.POINTS_PER_DENSITY
	if refined:
		points *= GameTypes.REFINED_MULTIPLIER
	return points


## Score for one turn, without end-of-level bonuses.
static func turn_score(collected_points: int, multiplier: int, combo_bonus: int, perfect: bool) -> int:
	var total: int = collected_points * maxi(1, multiplier) + combo_bonus
	if perfect:
		total += GameTypes.PERFECT_TURN_BONUS
	return total


## End-of-level bonus for `unused_operators` operators left in stock.
static func efficiency_bonus(unused_operators: int) -> int:
	return maxi(0, unused_operators) * GameTypes.UNUSED_OPERATOR_BONUS


## Stars for a final score: 0 when the level was not won.
static func stars_for_score(final_score: int, won: bool, two_star: int, three_star: int) -> int:
	if not won:
		return 0
	if final_score >= three_star:
		return 3
	if final_score >= two_star:
		return 2
	return 1


## Stars on a "stars_by": "pieces" level: 0 unless won; 3 for `used` at or
## under `best`, 2 for one more, else 1.
static func stars_for_pieces(won: bool, used: int, best: int) -> int:
	if not won:
		return 0
	if used <= best:
		return 3
	if used == best + 1:
		return 2
	return 1


## Adds one turn's points to the running score and records it in turn_scores.
func add_turn(points: int) -> void:
	score += points
	turn_scores.append(points)


## Stars for the current score.
func stars(won: bool) -> int:
	return stars_for_score(score, won, star_2, star_3)
