extends "res://tests/test_base.gd"
## ScoreDisplay's stars: EQUAL PITCH. The three stars stand the same
## distance apart whatever their marks ("win", "1,040", "11,550"), the
## marks stay clear of each other, and the block fits its reserved size,
## left to right and right to left.

const ScoreDisplay := preload("res://src/ui/score_display.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")


func _built(star_2: int, star_3: int) -> ScoreDisplay:
	var score: ScoreDisplay = ScoreDisplay.new()
	score.theme = UiStyle.build_theme()
	tree.root.add_child(score)
	# The headless runner's tree is not running yet, so nothing calls
	# _ready() on what a test adds.
	if not score.is_node_ready():
		score._ready()
	score.set_thresholds(star_2, star_3)
	return score


func test_stars_stand_an_equal_pitch_apart() -> void:
	for marks: Array in [[1040, 1490], [7750, 11550], [90, 120], [100, 99990]]:
		var score: ScoreDisplay = _built(marks[0], marks[1])
		var widths: Array[float] = score._slot_widths()
		var size: Vector2 = score._stars_size()
		for rtl: bool in [false, true]:
			for area: float in [size.x, size.x + 40.0]:
				var c: Array[float] = score.star_centres(area, rtl)
				var where: String = "%s rtl %s area %.0f" % [str(marks), str(rtl), area]
				assert_near(absf(c[1] - c[0]), absf(c[2] - c[1]), "%s: one pitch between the stars (%s)" % [where, str(c)], 0.001)
				assert_eq(c[1] > c[0], not rtl, "%s: the stars run from the leading side" % where)
				var low: float = INF
				var high: float = -INF
				for i: int in 3:
					low = minf(low, c[i] - widths[i] * 0.5)
					high = maxf(high, c[i] + widths[i] * 0.5)
					if i > 0:
						assert_true(absf(c[i] - c[i - 1]) + 0.001 >= (widths[i] + widths[i - 1]) * 0.5,
							"%s: marks %d and %d stay apart" % [where, i - 1, i])
				assert_true(low >= -0.001 and high <= area + 0.001, "%s: the block stays in the control (%.1f..%.1f)" % [where, low, high])
				if rtl:
					assert_near(low, 0.0, "%s: right to left the block starts on the left edge" % where, 1.0)
				else:
					assert_near(high, area, "%s: the block ends on the right edge" % where, 1.0)
		score.queue_free()


## STRIP: the three forms. A row too narrow for the gain beside the score
## but wide enough for the stars beside the wider of the two is measured
## as what the flow does there: the gain under the score, both beside the
## stars (not the taller "stars under the score"). That the container
## agrees is checked on the real HUD (test_hud_layout_smoke: the count line
## is as tall as its parts).
func test_strip_size_follows_the_three_forms() -> void:
	var score: ScoreDisplay = _built(7750, 11550)
	var stars: Vector2 = score._stars_size()
	var gap: float = float(score.get_theme_constant(&"h_separation"))
	var one_line: float = score.stable_width() + gap + stars.x
	var narrow: float = ceilf(maxf(score._score_width(), score._gain_width())) + gap + stars.x
	var score_h: float = score._score_label.get_combined_minimum_size().y
	var gain_h: float = score._gain_label.get_combined_minimum_size().y
	assert_true(narrow < one_line, "the gain under the score needs less width (%.0f < %.0f)" % [narrow, one_line])
	assert_eq(score.strip_size(one_line), Vector2(one_line, maxf(maxf(score_h, gain_h), stars.y)), "wide: one line")
	assert_eq(score.strip_size(narrow), Vector2(narrow, maxf(score_h + gain_h, stars.y)), "between: the gain under the score, beside the stars")
	assert_eq(score.strip_size(one_line - 1.0).y, maxf(score_h + gain_h, stars.y), "just under one line: the same form")
	assert_true(score.strip_size(narrow - 1.0).y >= score_h + stars.y, "narrower: the stars under the score")
	score.queue_free()


## TRAILING ROOM: the reserve beyond the 3-star score while the gain is
## beside the score; none in the other forms; the same whatever the score.
func test_trailing_room() -> void:
	var score: ScoreDisplay = _built(440, 680)
	var stars: Vector2 = score._stars_size()
	var one_line: float = score.stable_width() + float(score.get_theme_constant(&"h_separation")) + stars.x
	var room: float = score.trailing_room(one_line)
	assert_true(room >= score._gain_width() and room < score.stable_width(), "the gain's slot and the digits a longer score needs (%.0f of %.0f)" % [room, score.stable_width()])
	score.set_score(9999)
	assert_eq(score.trailing_room(one_line), room, "the score does not change it")
	assert_eq(score.trailing_room(one_line - 1.0), 0.0, "none when the gain is not beside the score")
	score.gain_under = true
	assert_eq(score.trailing_room(one_line), 0.0, "none with the gain under the score")
	score.queue_free()
