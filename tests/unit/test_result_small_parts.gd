extends "res://tests/test_base.gd"
## Small parts of the result screen (phone audit 2026-12-22, G5 and G6): the
## score line of a try that was not won, the little stars that show what a
## note cost, and the sums of the Summary's times.

const LevelComplete := preload("res://src/menus/level_complete.gd")


func test_a_best_score_of_zero_is_left_out() -> void:
	assert_eq(LevelComplete.fail_score_text(0, 0), "Score 0", "it teaches nothing")
	assert_eq(LevelComplete.fail_score_text(0, 280), "Score 0. Best score 280.")
	assert_eq(LevelComplete.fail_score_text(60, 1400), "Score 60. Best score 1,400.")


func test_a_narrow_score_line_breaks_between_its_sentences() -> void:
	assert_eq(LevelComplete.sentence_lines("Score 0. Best score 1,400."), "Score 0.\nBest score 1,400.")
	assert_eq(LevelComplete.sentence_lines("Score 0"), "Score 0")


func test_the_little_stars_stand_apart_and_in_their_box() -> void:
	for scale: float in [0.8, 1.0, 1.5, 2.0]:
		for high_contrast: bool in [false, true]:
			var stars: LevelComplete.CostStars = LevelComplete.CostStars.new()
			stars.total = 3
			stars.base_size = LevelComplete.COST_STAR_BASE
			stars.refresh(scale, high_contrast)
			var at: String = "font %.1f, high contrast %s" % [scale, high_contrast]
			var box: Rect2 = Rect2(Vector2.ZERO, stars.get_combined_minimum_size())
			assert_true(box.size.y <= 19.0 * scale + 1.0, "%s: no higher than the line of text beside it (%.1f)" % [at, box.size.y])
			var last_right: float = -INF
			for index: int in 3:
				var drawn: Rect2 = _inked(stars.points(index), stars.line_px())
				assert_true(box.grow(0.05).encloses(drawn), "%s: star %d is whole in its box (%s in %s)" % [at, index, drawn, box])
				assert_true(drawn.position.x - last_right >= 1.0, "%s: star %d stands off the one before (%.1f)" % [at, index, drawn.position.x - last_right])
				last_right = drawn.end.x
			var hole: float = stars.points(0)[1].distance_to(stars.middle(0)) - stars.line_px() * 0.5
			assert_true(hole >= stars.line_px(), "%s: a star is open, not a blot (%.1f px)" % [at, hole])
			stars.free()


## The page has no board in sight, so "O1" is a name nobody can look up: an
## Observer has its tag in the Summary only where two ask for the same number
## (its row says the number). A screen reader hears the tag of each of several.
func test_an_observer_has_a_tag_in_the_summary_only_where_its_number_does_not_tell() -> void:
	var alone: Dictionary = {"won": false, "zones": [{"zone_index": 0, "delivered": 0, "required": 3}]}
	assert_eq(LevelComplete.breakdown_rows(alone), [PackedStringArray(["Observer", "0 of 3"])] as Array[PackedStringArray])
	var both: Dictionary = {"won": false, "zones": [{"zone_index": 0, "delivered": 2, "required": 2}, {"zone_index": 1, "delivered": 0, "required": 4}]}
	assert_eq(LevelComplete.breakdown_rows(both), [PackedStringArray(["Observer", "2 of 2"]), PackedStringArray(["Observer", "0 of 4"])] as Array[PackedStringArray])
	assert_eq(LevelComplete.breakdown_rows(both, 0, true), [PackedStringArray(["Observer O1", "2 of 2"]), PackedStringArray(["Observer O2", "0 of 4"])] as Array[PackedStringArray], "heard")
	assert_eq(LevelComplete.breakdown_rows(alone, 0, true), [PackedStringArray(["Observer", "0 of 3"])] as Array[PackedStringArray], "the only one, heard")
	var same: Dictionary = {"won": false, "zones": [{"zone_index": 0, "delivered": 2, "required": 3}, {"zone_index": 1, "delivered": 0, "required": 3}]}
	assert_eq(LevelComplete.breakdown_rows(same), [PackedStringArray(["Observer O1", "2 of 3"]), PackedStringArray(["Observer O2", "0 of 3"])] as Array[PackedStringArray], "two that ask for the same number")


func test_a_time_is_a_sum_on_one_line() -> void:
	var timing: Dictionary = {
		"waves": [{"wave": 1, "plan": 12.0, "replay": 4.0}, {"wave": 2, "plan": 65.0, "replay": 3.0, "auto": true}],
		"plan_total": 77.0, "replay_total": 7.0, "total": 84.0,
	}
	assert_eq(LevelComplete.time_sum(timing, 0), "\u20660:12\u00a0+\u00a00:04\u00a0=\u00a00:16\u2069", "left to right in every language, and held together")
	assert_eq(LevelComplete.time_sum(timing, 1), "\u20661:05\u00a0+\u00a00:03\u00a0=\u00a01:08\u2069 (auto-pulse)", "only the note may go to a line of its own")
	assert_eq(LevelComplete.time_sum(timing, 2), "\u20661:17\u00a0+\u00a00:07\u00a0=\u00a01:24\u2069", "after the waves, the total")
	assert_eq(LevelComplete.time_sum(timing, 0, false), "\u20660:12 + 0:04 = 0:16\u2069", "type too large for one line")


## "[+] Kin" in a Hebrew sentence: the name and its sign are drawn as the tray
## draws them. (They stay on one line in every language: test_held_text.)
func test_an_operator_and_its_sign_are_not_turned_around() -> void:
	assert_eq(LevelComplete.isolated_names("לא הצבת אף Kin [+]. הפתרון"), "לא הצבת אף \u2066Kin [+]\u2069. הפתרון")
	assert_eq(LevelComplete.isolated_names("Tides [-], Echoes [*], Prisms [/]"), "\u2066Tides [-]\u2069, \u2066Echoes [*]\u2069, \u2066Prisms [/]\u2069")
	assert_eq(LevelComplete.isolated_names("גל 1: 2 חלקיקים"), "גל 1: 2 חלקיקים")


## The box of a closed line of `width` px through `points`, its mitred
## corners included.
func _inked(points: PackedVector2Array, width: float) -> Rect2:
	var out: Rect2 = Rect2(points[0], Vector2.ZERO)
	for i: int in points.size():
		var here: Vector2 = points[i]
		var to_last: Vector2 = here.direction_to(points[(i - 1 + points.size()) % points.size()])
		var to_next: Vector2 = here.direction_to(points[(i + 1) % points.size()])
		var out_way: Vector2 = -(to_last + to_next).normalized()
		var half: float = absf(to_last.angle_to(to_next)) * 0.5
		out = out.expand(here + out_way * (width * 0.5 / sin(half)))
	return out
