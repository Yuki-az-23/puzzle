extends "res://tests/test_base.gd"
## The board's wave-end texts for waiting Observers (spec 15.29): marks
## gained and lost counted apart (so two Observers that change in opposite
## ways still show both lines), the written care line, its spoken form, and
## the gain shown on the wave that ends the level (the change of the shown,
## floored score).

const GameBoard := preload("res://src/main/game_board.gd")


func test_care_marks_counts_gains_and_losses_apart() -> void:
	var before: PackedInt32Array = PackedInt32Array([0, 2, 1])
	var after: PackedInt32Array = PackedInt32Array([1, 1, 1])
	assert_eq(GameBoard.care_marks(before, after), Vector2i(1, 1), "one mark gained on O1, one lost on O2")
	assert_eq(GameBoard.care_marks(PackedInt32Array([0, 0]), PackedInt32Array([2, 0])), Vector2i(2, 0))
	assert_eq(GameBoard.care_marks(PackedInt32Array([3]), PackedInt32Array([1])), Vector2i(0, 2))
	assert_eq(GameBoard.care_marks(PackedInt32Array([1]), PackedInt32Array([1])), Vector2i.ZERO)


func test_care_marks_reads_a_short_before_as_zero() -> void:
	assert_eq(GameBoard.care_marks(PackedInt32Array(), PackedInt32Array([1, 0])), Vector2i(1, 0))


func test_care_line_shows_both_when_both_change() -> void:
	var points: int = GameTypes.CARE_POINTS
	assert_eq(GameBoard.care_line(1, 1), "Waiting: -%d   Care: +%d" % [points, points])
	assert_eq(GameBoard.care_line(2, 0), "Waiting: -%d" % (2 * points))
	assert_eq(GameBoard.care_line(0, 1), "Care: +%d" % points)
	assert_eq(GameBoard.care_line(0, 0), "")


func test_care_spoken_is_whole_sentences() -> void:
	var points: int = GameTypes.CARE_POINTS
	assert_eq(GameBoard.care_spoken(1, 0), "Waiting cost %d points." % points)
	assert_eq(GameBoard.care_spoken(0, 2), "Care gave back %d points." % (2 * points))
	assert_eq(GameBoard.care_spoken(1, 1), "Waiting cost %d points. Care gave back %d points." % [points, points])
	assert_eq(GameBoard.care_spoken(0, 0), "")


func test_shown_gain_is_the_wave_while_the_level_runs() -> void:
	assert_eq(GameBoard.shown_gain(-20, -50, false), -50, "mid-level the raw score shows, so the wave's points do too")
	assert_eq(GameBoard.shown_gain(300, 120, true), 120, "a level ending above 0 is not floored")


func test_shown_gain_follows_the_floor_on_the_last_wave() -> void:
	# Shown -100 before the last wave, which earns +30: the raw -70 is floored
	# to 0, so the score on screen rose by 100.
	assert_eq(GameBoard.shown_gain(-70, 30, true), 100)
	# Shown 0 before a last wave that adds nothing: still 0.
	assert_eq(GameBoard.shown_gain(0, 0, true), 0)
