extends "res://tests/test_base.gd"
## UPRIGHT LINE (GameBoard): "Turn your phone upright for a bigger board." is
## said only where the upright board is really bigger. The cells below were
## measured on the real board in both forms (2026-12-30).

const GameBoard := preload("res://src/main/game_board.gd")


func test_a_phone_that_gains_is_told() -> void:
	# 360 x 800, held sideways in a browser (752 x 290): 30 px, upright 36.
	assert_true(GameBoard.upright_is_bigger(Vector2(360, 800), Vector2i(10, 10), 30.0))
	assert_true(GameBoard.upright_is_bigger(Vector2(360, 800), Vector2i(12, 12), 22.0))


func test_a_phone_that_loses_is_not() -> void:
	# 390 x 844 with no browser bars: 41 px sideways, 39 upright.
	assert_false(GameBoard.upright_is_bigger(Vector2(390, 844), Vector2i(10, 10), 41.0))
	# 375 x 667: 29 px sideways, 25 upright.
	assert_false(GameBoard.upright_is_bigger(Vector2(375, 667), Vector2i(10, 10), 29.0))


func test_the_same_size_is_no_reason() -> void:
	assert_false(GameBoard.upright_is_bigger(Vector2(360, 800), Vector2i(10, 10), 34.0))
