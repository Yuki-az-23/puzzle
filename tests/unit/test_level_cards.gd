extends "res://tests/test_base.gd"
## The pure rules of level select's cards (src/menus/level_select.gd, NAMES,
## LOCKED and PROGRESS in its header; phone audit 2026-12-22, #193): a name is
## always whole (the lines it takes, the type at which two lines hold it), a
## locked card says what opens it in the longest words that fit its card, and
## an open level that was tried is never called "not played" (0.43.1).

const LevelSelect := preload("res://src/menus/level_select.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const PX: int = 16
const CAPTION_PX: int = 14


func _face() -> Font:
	return UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)


func _width(face: Font, px: int, text: String) -> float:
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


func test_a_name_takes_the_lines_its_words_need() -> void:
	assert_eq(LevelSelect.lines_at(_face(), PX, "Echo", 200.0), 1)
	assert_eq(LevelSelect.lines_at(_face(), PX, "Quantum Collapse", 200.0), 1)
	assert_eq(LevelSelect.lines_at(_face(), PX, "Quantum Collapse", 120.0), 2)
	assert_eq(LevelSelect.lines_at(_face(), PX, "Fragment, Gather, Resolve", 100.0), 3)
	assert_eq(LevelSelect.lines_at(_face(), PX, "Fragment, Gather, Resolve", 160.0), 2)
	assert_eq(LevelSelect.lines_at(_face(), PX, "", 120.0), 1, "an empty name keeps its line")


func test_a_name_keeps_its_type_while_two_lines_hold_it() -> void:
	assert_eq(LevelSelect.name_px(_face(), PX, "Echo", 120.0), PX)
	assert_eq(LevelSelect.name_px(_face(), PX, "Quantum Collapse", 120.0), PX, "two lines are its own size")
	assert_eq(LevelSelect.name_px(_face(), PX, "Fragment, Gather, Resolve", 160.0), PX)


func test_a_longer_name_gets_smaller_only_as_far_as_two_lines_need() -> void:
	var text: String = "Fragment, Gather, Resolve"
	var room: float = _width(_face(), PX - 1, "Gather, Resolve") + 1.0
	assert_eq(LevelSelect.lines_at(_face(), PX, text, room), 3, "three lines at its own size")
	var px: int = LevelSelect.name_px(_face(), PX, text, room)
	assert_eq(px, PX - 1, "one step smaller holds it in two")
	assert_eq(LevelSelect.lines_at(_face(), px, text, room), 2)
	assert_eq(LevelSelect.name_px(_face(), PX, text, 60.0), UiStyle.MIN_TEXT_PX, "never under the smallest type")


func test_a_word_wider_than_the_card_gets_smaller_instead_of_breaking() -> void:
	var room: float = _width(_face(), 28, "Equilibrium") + 1.0
	var px: int = LevelSelect.name_px(_face(), 32, "Hold Equilibrium", room)
	assert_eq(px, 28, "the word fits its line")


func test_an_open_level_never_finished_is_new() -> void:
	assert_eq(LevelSelect.progress_of(0, 0, 0, true), LevelSelect.Progress.NEW)
	assert_eq(LevelSelect.progress_of(0, 0, 0, false), LevelSelect.Progress.NEW)


func test_a_level_missed_is_tried_not_new() -> void:
	assert_eq(LevelSelect.progress_of(0, 0, 1, true), LevelSelect.Progress.TRIED, "stars by pieces: one miss")
	assert_eq(LevelSelect.progress_of(0, 120, 3, true), LevelSelect.Progress.TRIED, "a pieces level never tells its score")
	assert_eq(LevelSelect.progress_of(0, 0, 1, false), LevelSelect.Progress.TRIED, "a miss that scored nothing")


func test_a_score_level_tells_its_best_score() -> void:
	assert_eq(LevelSelect.progress_of(0, 120, 1, false), LevelSelect.Progress.SCORED, "also before its first star")
	assert_eq(LevelSelect.progress_of(2, 410, 5, false), LevelSelect.Progress.SCORED)
	assert_eq(LevelSelect.progress_of(2, 410, 0, false), LevelSelect.Progress.SCORED, "a save older than the count of tries")


func test_a_star_always_means_won() -> void:
	assert_eq(LevelSelect.progress_of(1, 390, 0, true), LevelSelect.Progress.WON, "stars by pieces: no score told")
	assert_eq(LevelSelect.progress_of(3, 0, 1, true), LevelSelect.Progress.WON)
	assert_eq(LevelSelect.progress_of(1, 0, 2, false), LevelSelect.Progress.WON, "a win whose score is 0")


func test_a_locked_card_says_its_rule() -> void:
	assert_eq(LevelSelect.lock_text(47, false), "Win level 46 first")
	assert_eq(LevelSelect.lock_text(47, true), "Win 46 first")


func test_the_longest_words_that_fit_every_locked_card() -> void:
	var face: Font = UiStyle.font()
	var levels: Array[int] = [7, 64]
	var whole: float = _width(face, CAPTION_PX, "Win level 63 first") + 2.0
	assert_eq(LevelSelect.lock_form(face, CAPTION_PX, levels, whole), {"brief": false, "px": CAPTION_PX}, "room for the whole sentence")
	var smaller: float = _width(face, UiStyle.MIN_TEXT_PX, "Win level 63 first") + 2.0
	assert_eq(LevelSelect.lock_form(face, CAPTION_PX, levels, smaller), {"brief": false, "px": UiStyle.MIN_TEXT_PX}, "a smaller type before fewer words")
	var brief: Dictionary = LevelSelect.lock_form(face, CAPTION_PX, levels, smaller - 6.0)
	assert_true(brief["brief"], "one sentence that does not fit makes all of them brief")
	assert_eq(brief["px"], CAPTION_PX, "at their own type again")
