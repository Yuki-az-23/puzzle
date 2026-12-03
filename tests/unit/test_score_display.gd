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
