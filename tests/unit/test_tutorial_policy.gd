extends "res://tests/test_base.gd"
## TutorialPolicy (spec 15.30, 15.40): what a fresh level start shows.

const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")


## Spec 15.40 ("all tutorials should be shown"): every level that has a
## tutorial opens it on the first visit, the cue levels too.
func test_every_level_opens_on_the_first_visit() -> void:
	for n: int in [1, 2, 3, 4, 5, 16, 34, 48]:
		assert_eq(TutorialPolicy.open_reason(n, false, 0, false, true), TutorialPolicy.REASON_FIRST_VISIT, "level %d" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "level %d at_start" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d with a cue" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 1, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d, one fail, never seen" % n)


func test_a_seen_level_opens_on_the_board() -> void:
	for n: int in [1, 3, 8, 25, 48]:
		assert_eq(TutorialPolicy.at_start(n, true, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d" % n)
		assert_eq(TutorialPolicy.open_reason(n, true, 0, false, true), TutorialPolicy.REASON_NONE, "level %d" % n)


func test_a_cue_level_shows_its_cue_once_seen() -> void:
	assert_eq(TutorialPolicy.at_start(16, true, 0, false, true, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.at_start(16, true, 1, false, true, true), TutorialPolicy.SHOW_CUE, "one fail is not enough")


func test_two_fails_open_it_once() -> void:
	assert_eq(TutorialPolicy.at_start(22, true, 1, false, true, false), TutorialPolicy.SHOW_NONE, "1 fail")
	assert_eq(TutorialPolicy.at_start(22, true, 2, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "2 fails")
	assert_eq(TutorialPolicy.open_reason(22, true, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "seen does not matter")
	assert_eq(TutorialPolicy.open_reason(22, false, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "two fails win over a first visit")
	assert_eq(TutorialPolicy.at_start(22, true, 5, true, true, false), TutorialPolicy.SHOW_NONE, "popped: never again")
	assert_eq(TutorialPolicy.at_start(16, true, 5, true, true, true), TutorialPolicy.SHOW_CUE, "popped cue level: the cue again")
	assert_eq(TutorialPolicy.open_reason(22, false, 5, true, true), TutorialPolicy.REASON_FIRST_VISIT, "popped but never seen: the first visit")


func test_after_fails_opens_level_one_once() -> void:
	assert_eq(TutorialPolicy.open_reason(1, false, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS)
	assert_eq(TutorialPolicy.open_reason(1, true, 2, true, true), TutorialPolicy.REASON_NONE)


func test_a_level_without_a_tutorial_never_opens_one() -> void:
	for fails: int in [0, 9]:
		assert_eq(TutorialPolicy.at_start(1, false, fails, false, false, false), TutorialPolicy.SHOW_NONE)
		assert_eq(TutorialPolicy.at_start(1, false, fails, false, false, true), TutorialPolicy.SHOW_CUE)
		assert_eq(TutorialPolicy.open_reason(1, false, fails, false, false), TutorialPolicy.REASON_NONE)


func test_negative_fails_count_as_none() -> void:
	assert_eq(TutorialPolicy.at_start(22, true, -3, false, true, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.open_reason(22, true, -3, false, true), TutorialPolicy.REASON_NONE)


## The follow-me demo (spec 15.30 as amended, 15.40: levels 1 to
## FOLLOW_LAST_LEVEL (19, teaching levels 1, 5, 10, 15 and their practice; 55-level numbering) play the wave's moves after one finished try that was not won, until the
## first star).
func test_follow_constants() -> void:
	assert_eq(TutorialPolicy.FOLLOW_LAST_LEVEL, 19)
	assert_eq(TutorialPolicy.FAILS_TO_FOLLOW, 1)


func test_follow_never_on_a_first_visit() -> void:
	for n: int in [1, 2, 3, 4, 5, 10, 15, 19]:
		assert_false(TutorialPolicy.follow_at_start(n, 0, 0, true), "level %d, no fail" % n)
		assert_false(TutorialPolicy.follow_at_start(n, -1, 0, true), "level %d, a negative fail count" % n)


func test_follow_after_a_fail_with_no_star() -> void:
	for n: int in [1, 2, 3, 4, 5, 10, 15, 16, 19]:
		assert_true(TutorialPolicy.follow_at_start(n, 1, 0, true), "level %d, 1 fail" % n)
		assert_true(TutorialPolicy.follow_at_start(n, 3, 0, true), "level %d, 3 fails" % n)


func test_follow_ends_with_the_first_star() -> void:
	for n: int in [1, 5, 19]:
		for fails: int in [-1, 0, 1, 3]:
			assert_false(TutorialPolicy.follow_at_start(n, fails, 1, true), "level %d, %d fails, 1 star" % [n, fails])
		assert_false(TutorialPolicy.follow_at_start(n, 3, 3, true), "level %d, 3 stars" % n)


func test_follow_only_on_levels_one_to_nineteen() -> void:
	for n: int in [0, -1, 20, 23, 55]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				assert_false(TutorialPolicy.follow_at_start(n, fails, stars, true), "level %d, %d fails, %d stars" % [n, fails, stars])


func test_follow_needs_a_stored_solution() -> void:
	for n: int in [1, 5, 19]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				assert_false(TutorialPolicy.follow_at_start(n, fails, stars, false), "level %d, %d fails, %d stars, no solution" % [n, fails, stars])


func test_follow_table() -> void:
	for n: int in [0, 1, 5, 19, 20]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				for has_solution: bool in [true, false]:
					var expected: bool = n >= 1 and n <= 19 and fails >= 1 and stars == 0 and has_solution
					assert_eq(TutorialPolicy.follow_at_start(n, fails, stars, has_solution), expected,
						"level %d, %d fails, %d stars, solution %s" % [n, fails, stars, has_solution])


## The first-visit demo (spec 15.30 amended 2026-12-12, owner): levels 1-4
## (level 4 added 2026-12-15, owner) and every teaching level (a level with a
## cue) play the demo while the level has no finished try; the practice
## levels from 6 and level 35 never on a first visit.
const FIRST_VISIT_FOLLOW: Array[int] = [1, 2, 3, 4, 5, 10, 15, 20, 23, 26, 29, 32, 36, 39, 42, 45, 48]


func test_first_visit_constant() -> void:
	assert_eq(TutorialPolicy.FIRST_VISIT_PLAIN_LAST, 4)


func test_first_visit_follow_on_the_listed_levels() -> void:
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var data: LevelData = LevelData.load_from_file(path)
		assert_true(data.is_valid(), "level %d loads" % n)
		var expected: bool = FIRST_VISIT_FOLLOW.has(n)
		assert_eq(TutorialPolicy.follow_first_visit(n, 0, 0, data.has_solution, data.has_cue()), expected, "level %d, first visit" % n)
		assert_eq(TutorialPolicy.follow_on(n, 0, 0, 0, data.has_solution, data.has_cue()), expected, "level %d, follow_on, first visit" % n)


func test_first_visit_ends_with_the_first_finished_try() -> void:
	for n: int in [1, 2, 3, 4]:
		for attempts: int in [1, 2, 5]:
			assert_false(TutorialPolicy.follow_first_visit(n, attempts, 0, true, n == 1), "level %d, %d tries" % [n, attempts])
		assert_true(TutorialPolicy.follow_first_visit(n, -1, 0, true, false), "level %d, a negative count is 0" % n)
	for n: int in [20, 26, 48]:
		assert_true(TutorialPolicy.follow_first_visit(n, 0, 0, true, true), "teaching level %d, no try" % n)
		assert_false(TutorialPolicy.follow_first_visit(n, 1, 0, true, true), "teaching level %d, one try" % n)
		# Past level 19 a try not won does not bring it back.
		assert_false(TutorialPolicy.follow_on(n, 1, 1, 0, true, true), "teaching level %d, one try not won" % n)
	# Levels 1-19 keep the old rule after a try not won.
	assert_true(TutorialPolicy.follow_on(6, 1, 1, 0, true, false), "level 6, one try not won")
	assert_true(TutorialPolicy.follow_on(19, 1, 1, 0, true, false), "level 19, one try not won")
	assert_true(TutorialPolicy.follow_on(5, 1, 1, 0, true, true), "level 5, one try not won")
	assert_false(TutorialPolicy.follow_on(5, 1, 0, 0, true, true), "level 5, one try won")


func test_first_visit_needs_no_star_and_a_solution() -> void:
	for n: int in [1, 3, 4, 5, 48]:
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 1, true, true), "level %d, a star" % n)
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 0, false, true), "level %d, no solution" % n)
	assert_false(TutorialPolicy.follow_first_visit(0, 0, 0, true, true), "level 0")
	for n: int in [6, 7, 27, 35, 51, 55]:
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 0, true, false), "level %d, no cue" % n)
