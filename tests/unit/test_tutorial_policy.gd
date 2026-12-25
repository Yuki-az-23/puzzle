extends "res://tests/test_base.gd"
## TutorialPolicy (spec 15.30, 15.40): what a fresh level start shows.

const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")


## Spec 15.40 ("all tutorials should be shown"): every level that has a
## tutorial opens it on the first visit, the cue levels too.
func test_every_level_opens_on_the_first_visit() -> void:
	for n: int in [1, 11, 12, 13, 14, 25, 43, 57]:
		assert_eq(TutorialPolicy.open_reason(n, false, 0, false, true), TutorialPolicy.REASON_FIRST_VISIT, "level %d" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "level %d at_start" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d with a cue" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 1, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d, one fail, never seen" % n)


func test_a_seen_level_opens_on_the_board() -> void:
	for n: int in [1, 12, 17, 34, 57]:
		assert_eq(TutorialPolicy.at_start(n, true, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d" % n)
		assert_eq(TutorialPolicy.open_reason(n, true, 0, false, true), TutorialPolicy.REASON_NONE, "level %d" % n)


func test_a_cue_level_shows_its_cue_once_seen() -> void:
	assert_eq(TutorialPolicy.at_start(25, true, 0, false, true, true), TutorialPolicy.SHOW_CUE)
	assert_eq(TutorialPolicy.at_start(25, true, 1, false, true, true), TutorialPolicy.SHOW_CUE, "one fail is not enough")


func test_two_fails_open_it_once() -> void:
	assert_eq(TutorialPolicy.at_start(31, true, 1, false, true, false), TutorialPolicy.SHOW_NONE, "1 fail")
	assert_eq(TutorialPolicy.at_start(31, true, 2, false, true, false), TutorialPolicy.SHOW_TUTORIAL, "2 fails")
	assert_eq(TutorialPolicy.open_reason(31, true, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "seen does not matter")
	assert_eq(TutorialPolicy.open_reason(31, false, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "two fails win over a first visit")
	assert_eq(TutorialPolicy.at_start(31, true, 5, true, true, false), TutorialPolicy.SHOW_NONE, "popped: never again")
	assert_eq(TutorialPolicy.at_start(25, true, 5, true, true, true), TutorialPolicy.SHOW_CUE, "popped cue level: the cue again")
	assert_eq(TutorialPolicy.open_reason(31, false, 5, true, true), TutorialPolicy.REASON_FIRST_VISIT, "popped but never seen: the first visit")


func test_after_fails_opens_level_one_once() -> void:
	assert_eq(TutorialPolicy.open_reason(1, false, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS)
	assert_eq(TutorialPolicy.open_reason(1, true, 2, true, true), TutorialPolicy.REASON_NONE)


## 0.43.1: the lesson after two misses is for a player who is stuck. On the
## first stretch both misses and the win come in one visit, so without this
## Retry after the win opened it.
func test_a_won_level_owes_no_lesson_for_its_misses() -> void:
	for n: int in [1, 2, 5, 10, 14, 31, 57]:
		for stars: int in [1, 2, 3]:
			assert_eq(TutorialPolicy.open_reason(n, true, 2, false, true, stars), TutorialPolicy.REASON_NONE, "level %d, 2 fails, %d stars" % [n, stars])
			assert_eq(TutorialPolicy.at_start(n, true, 4, false, true, true, stars), TutorialPolicy.SHOW_CUE, "level %d, 4 fails, %d stars: its cue" % [n, stars])
			assert_eq(TutorialPolicy.at_start(n, true, 4, false, true, false, stars), TutorialPolicy.SHOW_NONE, "level %d, 4 fails, %d stars, no cue: the board" % [n, stars])
		assert_eq(TutorialPolicy.open_reason(n, true, 2, false, true, 0), TutorialPolicy.REASON_AFTER_FAILS, "level %d, 2 fails, no star: it is owed" % n)
	assert_eq(TutorialPolicy.open_reason(31, false, 2, false, true, 1), TutorialPolicy.REASON_FIRST_VISIT, "a lesson never opened still opens on a first visit")


func test_a_level_without_a_tutorial_never_opens_one() -> void:
	for fails: int in [0, 9]:
		assert_eq(TutorialPolicy.at_start(1, false, fails, false, false, false), TutorialPolicy.SHOW_NONE)
		assert_eq(TutorialPolicy.at_start(1, false, fails, false, false, true), TutorialPolicy.SHOW_CUE)
		assert_eq(TutorialPolicy.open_reason(1, false, fails, false, false), TutorialPolicy.REASON_NONE)


func test_negative_fails_count_as_none() -> void:
	assert_eq(TutorialPolicy.at_start(31, true, -3, false, true, false), TutorialPolicy.SHOW_NONE)
	assert_eq(TutorialPolicy.open_reason(31, true, -3, false, true), TutorialPolicy.REASON_NONE)


## The follow-me demo (spec 15.30 as amended, 15.40: levels 1 to
## FOLLOW_LAST_LEVEL (28, teaching levels 1, 14, 19, 24 and their practice;
## 64-level numbering, first world Task 6.1: old 19 + 9) play the wave's
## moves after one finished try that was not won, until the first star).
func test_follow_constants() -> void:
	assert_eq(TutorialPolicy.FOLLOW_LAST_LEVEL, 28)
	assert_eq(TutorialPolicy.FAILS_TO_FOLLOW, 1)
	assert_eq(TutorialPolicy.FAILS_TO_FOLLOW_STRETCH, 2)


func test_follow_never_on_a_first_visit() -> void:
	for n: int in [1, 11, 12, 13, 14, 19, 24, 28]:
		assert_false(TutorialPolicy.follow_at_start(n, 0, 0, true), "level %d, no fail" % n)
		assert_false(TutorialPolicy.follow_at_start(n, -1, 0, true), "level %d, a negative fail count" % n)


func test_follow_after_a_fail_with_no_star() -> void:
	for n: int in [1, 11, 12, 13, 14, 19, 24, 25, 28]:
		assert_true(TutorialPolicy.follow_at_start(n, 1, 0, true), "level %d, 1 fail" % n)
		assert_true(TutorialPolicy.follow_at_start(n, 3, 0, true), "level %d, 3 fails" % n)


func test_follow_ends_with_the_first_star() -> void:
	for n: int in [1, 14, 28]:
		for fails: int in [-1, 0, 1, 3]:
			assert_false(TutorialPolicy.follow_at_start(n, fails, 1, true), "level %d, %d fails, 1 star" % [n, fails])
		assert_false(TutorialPolicy.follow_at_start(n, 3, 3, true), "level %d, 3 stars" % n)


func test_follow_only_on_levels_one_to_twenty_eight() -> void:
	for n: int in [0, -1, 29, 32, 64]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				assert_false(TutorialPolicy.follow_at_start(n, fails, stars, true), "level %d, %d fails, %d stars" % [n, fails, stars])


func test_follow_needs_a_stored_solution() -> void:
	for n: int in [1, 14, 28]:
		for fails: int in [-1, 0, 1, 3]:
			for stars: int in [0, 1]:
				assert_false(TutorialPolicy.follow_at_start(n, fails, stars, false), "level %d, %d fails, %d stars, no solution" % [n, fails, stars])


func test_follow_table() -> void:
	for n: int in [0, 1, 2, GameTypes.FIRST_STRETCH_LAST, GameTypes.FIRST_STRETCH_LAST + 1, 14, 28, 29]:
		for fails: int in [-1, 0, 1, 2, 3]:
			for stars: int in [0, 1]:
				for has_solution: bool in [true, false]:
					var stretch: bool = n >= 2 and n <= GameTypes.FIRST_STRETCH_LAST
					var needed: int = 2 if stretch else 1
					var expected: bool = n >= 1 and n <= 28 and fails >= needed and stars == 0 and has_solution
					assert_eq(TutorialPolicy.follow_at_start(n, fails, stars, has_solution), expected,
						"level %d, %d fails, %d stars, solution %s" % [n, fails, stars, has_solution])


## The first-visit demo (spec 15.30 amended 2026-12-12, owner): levels 1 and
## 11-13 (old 1-4; level 4, now 13, added 2026-12-15, owner) and every
## teaching level (a level with a cue) above the first stretch play the demo
## while the level has no finished try; the practice levels from 15 and
## level 44 never on a first visit. The first stretch's boards (2-10, Task
## 6.2) each carry a cue, but the demo plays the stored best line, so they
## have none on a first visit (first world design Part I, Task 6.4).
const FIRST_VISIT_FOLLOW: Array[int] = [1, 11, 12, 13, 14, 19, 24, 29, 32, 35, 38, 41, 45, 46, 48, 51, 54, 55, 57, 58]


## First world design Part I (Task 6.4): every board of the first stretch
## has its "New: ..." cue, and that cue no longer turns the first-visit demo
## on there (the demo would hand over the 3-star line before a try).
func test_first_visit_constant() -> void:
	assert_eq(TutorialPolicy.FIRST_VISIT_PLAIN, [1, 11, 12, 13] as Array[int])
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		var data: LevelData = LevelData.load_from_file(level_path(n))
		assert_true(data.has_cue() and data.has_solution, "first stretch level %d has its cue and a stored solution" % n)
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 0, true, true), "first stretch level %d: no first-visit demo" % n)
		assert_false(TutorialPolicy.follow_on(n, 0, 0, 0, true, true), "first stretch level %d: follow_on is off on the first visit" % n)
		assert_true(TutorialPolicy.is_first_stretch(n), "level %d is on the first stretch" % n)
	for n: int in [-1, 0, 1, GameTypes.FIRST_STRETCH_LAST + 1, 14, 64]:
		assert_false(TutorialPolicy.is_first_stretch(n), "level %d is not on the first stretch" % n)


## Task 6.4: on the first stretch the first visit opens no tutorial: the cue
## shows on the status line (at_start() SHOW_CUE). The after-fails opening
## (two finished tries not won) stays, once per level, as everywhere.
func test_first_stretch_opens_on_the_board() -> void:
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		assert_eq(TutorialPolicy.open_reason(n, false, 0, false, true), TutorialPolicy.REASON_NONE, "level %d, first visit: no reason to open" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, true), TutorialPolicy.SHOW_CUE, "level %d, first visit: the cue" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 1, false, true, true), TutorialPolicy.SHOW_CUE, "level %d, one fail: the cue" % n)
		assert_eq(TutorialPolicy.at_start(n, true, 0, false, true, true), TutorialPolicy.SHOW_CUE, "level %d, seen: the cue" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, false), TutorialPolicy.SHOW_NONE, "level %d with no cue: the board" % n)
		# Two finished tries not won: the tutorial opens once.
		assert_eq(TutorialPolicy.open_reason(n, false, 2, false, true), TutorialPolicy.REASON_AFTER_FAILS, "level %d, two fails" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 2, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d, two fails: the tutorial" % n)
		assert_eq(TutorialPolicy.at_start(n, true, 3, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d, three fails, seen: the tutorial" % n)
		assert_eq(TutorialPolicy.at_start(n, false, 5, true, true, true), TutorialPolicy.SHOW_CUE, "level %d, popped: the cue again" % n)
		assert_eq(TutorialPolicy.open_reason(n, false, 5, true, true), TutorialPolicy.REASON_NONE, "level %d, popped and never seen: no first visit" % n)
	# Its neighbours keep the first-visit opening.
	for n: int in [1, GameTypes.FIRST_STRETCH_LAST + 1]:
		assert_eq(TutorialPolicy.at_start(n, false, 0, false, true, true), TutorialPolicy.SHOW_TUTORIAL, "level %d, first visit: the tutorial" % n)


## Task 6.4: the first-visit demo runs on level 1, on the waves step 11-13
## (FIRST_VISIT_PLAIN, cue or not) and on every level with a cue above the
## first stretch; never on 2 to FIRST_STRETCH_LAST, cue or not.
func test_first_visit_demo_skips_the_first_stretch() -> void:
	for n: int in TutorialPolicy.FIRST_VISIT_PLAIN:
		assert_true(TutorialPolicy.follow_first_visit(n, 0, 0, true, false), "level %d, no cue: the first-visit demo" % n)
		assert_true(TutorialPolicy.follow_first_visit(n, 0, 0, true, true), "level %d, a cue: the first-visit demo" % n)
	for n: int in [GameTypes.FIRST_STRETCH_LAST + 1, 14, 19, 29, 57]:
		assert_true(TutorialPolicy.follow_first_visit(n, 0, 0, true, true), "level %d with a cue: the first-visit demo" % n)
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		for has_cue: bool in [true, false]:
			assert_false(TutorialPolicy.follow_first_visit(n, 0, 0, true, has_cue), "level %d (cue %s): no first-visit demo" % [n, has_cue])


## Task 6.4: on the first stretch the demo at a fresh start needs
## FAILS_TO_FOLLOW_STRETCH (2) finished tries not won, matching the in-visit
## rule (the second miss of a visit, GameBoard RETRY); elsewhere one.
func test_follow_after_two_fails_on_the_first_stretch() -> void:
	for n: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		assert_false(TutorialPolicy.follow_at_start(n, 1, 0, true), "level %d, one fail: no demo" % n)
		assert_true(TutorialPolicy.follow_at_start(n, 2, 0, true), "level %d, two fails: the demo" % n)
		assert_true(TutorialPolicy.follow_at_start(n, 5, 0, true), "level %d, five fails: the demo" % n)
		assert_false(TutorialPolicy.follow_at_start(n, 2, 1, true), "level %d, two fails and a star: no demo" % n)
		assert_false(TutorialPolicy.follow_at_start(n, 2, 0, false), "level %d, two fails and no solution: no demo" % n)
		assert_false(TutorialPolicy.follow_on(n, 1, 1, 0, true, true), "level %d, follow_on after one try not won" % n)
		assert_true(TutorialPolicy.follow_on(n, 2, 2, 0, true, true), "level %d, follow_on after two tries not won" % n)
		assert_false(TutorialPolicy.follow_on(n, 3, 2, 1, true, true), "level %d, follow_on with a star" % n)
	for n: int in [1, GameTypes.FIRST_STRETCH_LAST + 1, 28]:
		assert_true(TutorialPolicy.follow_at_start(n, 1, 0, true), "level %d, one fail: the demo" % n)


func test_first_visit_follow_on_the_listed_levels() -> void:
	for n: int in shipped_levels():
		var data: LevelData = LevelData.load_from_file(level_path(n))
		assert_true(data.is_valid(), "level %d loads" % n)
		var expected: bool = FIRST_VISIT_FOLLOW.has(n)
		assert_eq(TutorialPolicy.follow_first_visit(n, 0, 0, data.has_solution, data.has_cue()), expected, "level %d, first visit" % n)
		assert_eq(TutorialPolicy.follow_on(n, 0, 0, 0, data.has_solution, data.has_cue()), expected, "level %d, follow_on, first visit" % n)


func test_first_visit_ends_with_the_first_finished_try() -> void:
	for n: int in [1, 11, 12, 13]:
		for attempts: int in [1, 2, 5]:
			assert_false(TutorialPolicy.follow_first_visit(n, attempts, 0, true, n == 1), "level %d, %d tries" % [n, attempts])
		assert_true(TutorialPolicy.follow_first_visit(n, -1, 0, true, false), "level %d, a negative count is 0" % n)
	for n: int in [29, 35, 57]:
		assert_true(TutorialPolicy.follow_first_visit(n, 0, 0, true, true), "teaching level %d, no try" % n)
		assert_false(TutorialPolicy.follow_first_visit(n, 1, 0, true, true), "teaching level %d, one try" % n)
		# Past level 28 a try not won does not bring it back.
		assert_false(TutorialPolicy.follow_on(n, 1, 1, 0, true, true), "teaching level %d, one try not won" % n)
	# Levels 1-28 keep the old rule after a try not won.
	assert_true(TutorialPolicy.follow_on(15, 1, 1, 0, true, false), "level 15, one try not won")
	assert_true(TutorialPolicy.follow_on(28, 1, 1, 0, true, false), "level 28, one try not won")
	assert_true(TutorialPolicy.follow_on(14, 1, 1, 0, true, true), "level 14, one try not won")
	assert_false(TutorialPolicy.follow_on(14, 1, 0, 0, true, true), "level 14, one try won")


func test_first_visit_needs_no_star_and_a_solution() -> void:
	for n: int in [1, 12, 13, 14, 57]:
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 1, true, true), "level %d, a star" % n)
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 0, false, true), "level %d, no solution" % n)
	assert_false(TutorialPolicy.follow_first_visit(0, 0, 0, true, true), "level 0")
	for n: int in [15, 16, 36, 44, 60, 64]:
		assert_false(TutorialPolicy.follow_first_visit(n, 0, 0, true, false), "level %d, no cue" % n)
