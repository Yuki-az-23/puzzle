extends "res://tests/test_base.gd"
## TutorialPolicy (spec 15.30): what a fresh level start shows.

const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")


func test_no_level_opens_on_the_first_visit() -> void:
	for n: int in [1, 2, 3, 5, 25]:
		assert_eq(TutorialPolicy.open_reason(n, false, 0, false, true), TutorialPolicy.REASON_NONE, "level %d" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d at_start" % n)


func test_level_three_on_opens_on_the_board() -> void:
	for n: int in [3, 4, 5, 8, 25]:
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d" % n)


func test_a_cue_level_shows_its_cue() -> void:
	assert_eq(TutorialPolicy.at_start(6, false, 0, false, true, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.at_start(6, true, 1, false, true, true), TutorialPolicy.SHOW_CUE, "one fail is not enough")


func test_two_fails_open_it_once() -> void:
	assert_eq(TutorialPolicy.at_start(8, false, 1, false, true, false), TutorialPolicy.SHOW_NONE, "1 fail")
	assert_eq(TutorialPolicy.at_start(8, false, 2, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "2 fails")
	assert_eq(TutorialPolicy.open_reason(8, true, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "seen does not matter")
	assert_eq(TutorialPolicy.at_start(8, false, 5, true, true, false), TutorialPolicy.SHOW_NONE, "popped: never again")
	assert_eq(TutorialPolicy.at_start(6, false, 5, true, true, true), TutorialPolicy.SHOW_CUE, "popped cue level: the cue again")


func test_after_fails_opens_level_one_once() -> void:
	assert_eq(TutorialPolicy.open_reason(1, false, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS)
	assert_eq(TutorialPolicy.open_reason(1, false, 2, true, true), TutorialPolicy.REASON_NONE)


func test_a_level_without_a_tutorial_never_opens_one() -> void:
	assert_eq(TutorialPolicy.at_start(1, false, 9, false, false, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.at_start(1, false, 9, false, false, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.open_reason(1, false, 9, false, false), TutorialPolicy.REASON_NONE)


func test_negative_fails_count_as_none() -> void:
	assert_eq(TutorialPolicy.at_start(8, false, -3, false, true, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.open_reason(8, false, -3, false, true), TutorialPolicy.REASON_NONE)


## The follow-me demo (spec 15.30 as amended: levels 1 to FOLLOW_LAST_LEVEL
## play the wave's moves after one finished try that was not won, until the
## first star).
func test_follow_constants() -> void:
	assert_eq(TutorialPolicy.FOLLOW_LAST_LEVEL, 4)
	assert_eq(TutorialPolicy.FAILS_TO_FOLLOW, 1)


func test_follow_never_on_a_first_visit() -> void:
	for n: int in [1, 2, 3, 4]:
		assert_false(TutorialPolicy.follow_at_start(n, 0, 0, true), "level %d, no fail" % n)
		assert_false(TutorialPolicy.follow_at_start(n, -1, 0, true), "level %d, a negative fail count" % n)


func test_follow_after_a_fail_with_no_star() -> void:
	for n: int in [1, 2, 3, 4]:
		assert_true(TutorialPolicy.follow_at_start(n, 1, 0, true), "level %d, 1 fail" % n)
		assert_true(TutorialPolicy.follow_at_start(n, 3, 0, true), "level %d, 3 fails" % n)


func test_follow_ends_with_the_first_star() -> void:
	for n: int in [1, 4]:
		for fails: int in [-1, 0, 1, 3]:
			assert_false(TutorialPolicy.follow_at_start(n, fails, 1, true), "level %d, %d fails, 1 star" % [n, fails])
		assert_false(TutorialPolicy.follow_at_start(n, 3, 3, true), "level %d, 3 stars" % n)


func test_follow_only_on_levels_one_to_four() -> void:
	for n: int in [0, -1, 5, 6, 25]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				assert_false(TutorialPolicy.follow_at_start(n, fails, stars, true), "level %d, %d fails, %d stars" % [n, fails, stars])


func test_follow_needs_a_stored_solution() -> void:
	for n: int in [1, 4]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				assert_false(TutorialPolicy.follow_at_start(n, fails, stars, false), "level %d, %d fails, %d stars, no solution" % [n, fails, stars])


func test_follow_table() -> void:
	for n: int in [0, 1, 4, 5]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				for has_solution: bool in [true, false]:
					var expected: bool = n >= 1 and n <= 4 and fails >= 1 and stars == 0 and has_solution
					assert_eq(TutorialPolicy.follow_at_start(n, fails, stars, has_solution), expected,
						"level %d, %d fails, %d stars, solution %s" % [n, fails, stars, has_solution])
