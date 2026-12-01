extends "res://tests/test_base.gd"
## entropy_gauge.gd (spec 15.34 draft, B.3): the thin board-wide gauge's pure
## rules (HEIGHT, when the three words show, the touch readout) and what its
## draw puts on screen.

const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")

const DIRECTIONS: Array[int] = [EntropyMood.PUSH_NONE, EntropyMood.PUSH_ORDER, EntropyMood.PUSH_CHAOS]


func test_height_is_18() -> void:
	assert_eq(EntropyGauge.HEIGHT, 18.0)


func test_words_shown_from_360() -> void:
	assert_false(EntropyGauge.words_shown(359.0), "no words at 359")
	assert_true(EntropyGauge.words_shown(360.0), "words at 360")
	assert_true(EntropyGauge.words_shown(1000.0), "words when wide")


func test_readout_text_uses_the_advice_text() -> void:
	for direction: int in DIRECTIONS:
		assert_eq(EntropyGauge.readout_text(45, 52, direction), "Chaos 45% · next 52% · " + EntropyGauge.advice_text(direction))


func test_advice_words_are_public() -> void:
	assert_eq(EntropyGauge.advice_words(EntropyMood.PUSH_ORDER), "more order")
	assert_eq(EntropyGauge.advice_words(EntropyMood.PUSH_CHAOS), "more chaos")
	assert_eq(EntropyGauge.advice_words(EntropyMood.PUSH_NONE), "in balance")


func test_step_exists_and_settles_a_gauge_outside_the_tree() -> void:
	var gauge: Control = EntropyGauge.new()
	gauge.set_chaos(60.0, false)
	gauge.step(1.0)
	assert_eq(gauge.get_chaos(), 60.0)
	gauge.free()


func test_words_need_more_width_at_a_larger_font_scale() -> void:
	assert_false(EntropyGauge.words_shown(360.0, 2.0), "360 px is too narrow at font scale 2.0")
	assert_false(EntropyGauge.words_shown(719.0, 2.0), "719 px is too narrow at font scale 2.0")
	assert_true(EntropyGauge.words_shown(720.0, 2.0), "720 px holds them at font scale 2.0")
	assert_true(EntropyGauge.words_shown(360.0, 0.8), "a smaller scale needs no less than 360")
	assert_false(EntropyGauge.words_shown(359.0, 0.8))


## Every case the board meets: [width, height, font size]; height and font
## size follow the font scale as BoardLayout's row and ThemePalette do.
const LAYOUT_CASES: Array = [
	[360.0, 18.0, 12], [359.0, 18.0, 12], [1000.0, 18.0, 12], [240.0, 18.0, 12],
	[720.0, 36.0, 24], [360.0, 36.0, 24], [1000.0, 36.0, 24], [540.0, 27.0, 18],
]


func test_thin_layout_keeps_the_words_off_the_bar_band_and_diamond() -> void:
	for case: Array in LAYOUT_CASES:
		var width: float = case[0]
		var height: float = case[1]
		var font: int = case[2]
		for predicted: float in [0.0, 30.0, 50.0, 70.0, 100.0]:
			var plan: Dictionary = EntropyGauge.thin_layout(width, height, font, true, 30.0, 70.0, predicted)
			var tag: String = "%dx%d font %d prediction %d" % [width, height, font, predicted]
			assert_eq(plan[&"words"], EntropyGauge.words_shown(width, float(font) / 12.0), tag + ": words when wide enough")
			var zone_top: float = plan[&"zone_top"]
			var bar: Rect2 = plan[&"bar"]
			var band_ink: Rect2 = plan[&"band_ink"]
			var diamond: Rect2 = plan[&"diamond_ink"]
			assert_true(bar.position.y >= zone_top and bar.end.y <= height, tag + ": bar in the bar zone")
			assert_true(band_ink.position.y >= zone_top and band_ink.end.y <= height, tag + ": band in the bar zone")
			assert_true(float(plan[&"tick_top"]) >= zone_top and float(plan[&"tick_bottom"]) <= height, tag + ": ticks in the bar zone")
			assert_true(diamond.position.y >= -0.5 and diamond.end.y <= height + 0.5, tag + ": diamond in the row")
			var rects: Array = plan[&"word_rects"]
			for i: int in rects.size():
				var word: Rect2 = rects[i]
				assert_true(word.position.y >= 0.0 and word.end.y < zone_top, tag + ": word %d above the bar zone" % i)
				assert_false(word.intersects(bar), tag + ": word %d off the bar" % i)
				assert_false(word.intersects(band_ink), tag + ": word %d off the band" % i)
				assert_false(word.intersects(diamond), tag + ": word %d off the diamond" % i)
				assert_true(word.position.x >= float(plan[&"left"]) - 0.5 and word.end.x <= float(plan[&"left"]) + float(plan[&"bar_w"]) + 0.5, tag + ": word %d over the bar's span" % i)
				for j: int in range(i + 1, rects.size()):
					assert_false(word.grow(2.0).intersects(rects[j] as Rect2), tag + ": words %d and %d apart" % [i, j])
			if not plan[&"words"]:
				assert_true(diamond.end.y <= zone_top + 0.5, tag + ": without words the diamond is above the bar")


func test_thin_layout_shows_words_at_360_font_1_and_720_font_2() -> void:
	assert_true(EntropyGauge.thin_layout(360.0, 18.0, 12, true, 30.0, 70.0, 50.0)[&"words"], "360 px, font 1.0")
	assert_true(EntropyGauge.thin_layout(720.0, 36.0, 24, true, 30.0, 70.0, 50.0)[&"words"], "720 px, font 2.0")
	assert_false(EntropyGauge.thin_layout(360.0, 36.0, 24, true, 30.0, 70.0, 50.0)[&"words"], "360 px, font 2.0")
