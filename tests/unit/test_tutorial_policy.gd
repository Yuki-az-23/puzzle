extends "res://tests/test_base.gd"
## TutorialPolicy (spec 15.30): what a fresh level start shows.

const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")


func test_level_one_and_two_open_on_the_first_visit_only() -> void:
	for n: int in [1, 2]:
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "level %d unseen" % n)
		assert_eq(TutorialPolicy.open_reason(n, false, 0, false, true), TutorialPolicy.REASON_FIRST_VISIT)
		assert_eq(TutorialPolicy.at_start(n, true, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d seen" % n)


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


func test_first_visit_wins_over_after_fails() -> void:
	assert_eq(TutorialPolicy.open_reason(1, false, 3, false, true), TutorialPolicy.REASON_FIRST_VISIT)
	assert_eq(TutorialPolicy.open_reason(2, true, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS)


func test_a_level_without_a_tutorial_never_opens_one() -> void:
	assert_eq(TutorialPolicy.at_start(1, false, 9, false, false, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.at_start(1, false, 9, false, false, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.open_reason(1, false, 9, false, false), TutorialPolicy.REASON_NONE)


func test_negative_fails_count_as_none() -> void:
	assert_eq(TutorialPolicy.at_start(8, false, -3, false, true, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.open_reason(8, false, -3, false, true), TutorialPolicy.REASON_NONE)
