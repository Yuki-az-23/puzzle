extends "res://tests/test_base.gd"
## The pure rule that shares a level select's spare height among its card
## rows and the gaps between its worlds (src/menus/level_select.gd,
## fill_spare(); FILL in its header): nothing without spare height, never
## more than the spare (so a list that fits never starts to scroll), a card
## that grows at most FILL_CARD_GROW of its own height, a gap that grows at
## most FILL_GAP_MAX, and whole pixels.

const LevelSelect := preload("res://src/menus/level_select.gd")

const CARD: float = 86.0


func test_no_spare_changes_nothing() -> void:
	assert_eq(LevelSelect.fill_spare(0.0, 5, 4, CARD), Vector2i.ZERO)
	assert_eq(LevelSelect.fill_spare(-40.0, 5, 4, CARD), Vector2i.ZERO, "a list that scrolls")
	assert_eq(LevelSelect.fill_spare(200.0, 0, 0, CARD), Vector2i.ZERO, "no rows")


func test_what_is_shared_never_exceeds_the_spare() -> void:
	for rows: int in [1, 2, 5, 9, 13]:
		for gaps: int in [0, 1, 4]:
			for tenth: int in range(0, 6000, 7):
				var spare: float = float(tenth) / 10.0
				var extra: Vector2i = LevelSelect.fill_spare(spare, rows, gaps, CARD)
				assert_true(extra.x >= 0 and extra.y >= 0, "never negative")
				assert_true(float(extra.x * rows + extra.y * gaps) <= spare + 0.0001,
						"%d rows, %d gaps, spare %.1f: %s fits" % [rows, gaps, spare, str(extra)])


func test_a_tablet_spare_is_used_whole() -> void:
	# 1280x960 (a 4:3 tablet): about 240 px under five worlds.
	var extra: Vector2i = LevelSelect.fill_spare(240.0, 5, 4, CARD)
	assert_eq(extra.x, 24, "half of the spare goes to the five card rows")
	assert_eq(extra.y, 30, "the rest to the four gaps between the worlds")
	assert_eq(extra.x * 5 + extra.y * 4, 240, "all of it is used")


func test_caps() -> void:
	var extra: Vector2i = LevelSelect.fill_spare(5000.0, 5, 4, CARD)
	assert_eq(extra.x, int(floorf(CARD * LevelSelect.FILL_CARD_GROW)), "a card grows by at most FILL_CARD_GROW of its height")
	assert_eq(extra.y, LevelSelect.FILL_GAP_MAX, "a gap grows by at most FILL_GAP_MAX")
	var one: Vector2i = LevelSelect.fill_spare(5000.0, 1, 0, CARD)
	assert_eq(one.y, 0, "one world has no gap to grow")


func test_cards_take_what_the_gaps_cannot() -> void:
	# The gaps are capped; what they leave goes back to the cards, up to the
	# cards' own cap.
	var extra: Vector2i = LevelSelect.fill_spare(360.0, 5, 4, CARD)
	assert_eq(extra.y, LevelSelect.FILL_GAP_MAX)
	assert_eq(extra.x, mini(int(floorf(CARD * LevelSelect.FILL_CARD_GROW)), (360 - 4 * LevelSelect.FILL_GAP_MAX) / 5))
