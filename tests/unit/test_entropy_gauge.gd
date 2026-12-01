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
