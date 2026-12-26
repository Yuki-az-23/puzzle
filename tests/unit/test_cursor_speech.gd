extends "res://tests/test_base.gd"
## CursorSpeech (src/ui/cursor_speech.gd): on the web the board speaks the
## cell the keyboard cursor moves to, because godot-aria does not mirror the
## grid cells; never off the web, where Godot reads the focused cell itself.
## The first move after a quiet speaks at once; quick moves wait, and only
## the cell where the cursor settles is spoken (THE SETTLE).

const CursorSpeech := preload("res://src/ui/cursor_speech.gd")

const SETTLE: float = CursorSpeech.SETTLE_SEC


func after_each() -> void:
	CursorSpeech.web_override = -1
	super.after_each()


# --- where it speaks ----------------------------------------------------

func test_it_speaks_on_the_web_only() -> void:
	CursorSpeech.web_override = 1
	assert_true(CursorSpeech.on_web(), "forced web")
	CursorSpeech.web_override = 0
	assert_false(CursorSpeech.on_web(), "forced desktop")
	CursorSpeech.web_override = -1
	assert_eq(CursorSpeech.on_web(), OS.has_feature("web"), "otherwise the platform decides")


# --- the line -----------------------------------------------------------

func test_the_line_is_the_cell_name() -> void:
	assert_eq(CursorSpeech.line_for("Empty cell, row 1, column 2", ""), "Empty cell, row 1, column 2")


func test_notes_follow_the_name_in_one_line() -> void:
	assert_eq(CursorSpeech.line_for("Empty cell, row 1, column 2", "A particle was lost here."),
		"Empty cell, row 1, column 2: A particle was lost here.")


func test_a_cell_with_no_name_says_nothing() -> void:
	assert_eq(CursorSpeech.line_for("  ", ""), "")
	assert_eq(CursorSpeech.line_for("", "A note."), "", "a note alone is not said without its cell")


func test_the_line_is_trimmed() -> void:
	assert_eq(CursorSpeech.line_for(" Barrier, row 2, column 3 ", " "), "Barrier, row 2, column 3")


# --- the settle ---------------------------------------------------------

func test_a_first_move_speaks_at_once() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	assert_true(speech.moved(), "nothing was said before: the first move is spoken now")
	assert_false(speech.step(SETTLE * 2.0), "and nothing waits after it")


func test_a_move_after_a_quiet_speaks_at_once() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	speech.moved()
	assert_false(speech.step(SETTLE), "nothing waits")
	assert_true(speech.moved(), "a quiet SETTLE_SEC after the last move: spoken now")


func test_quick_moves_wait_for_the_cursor_to_settle() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	speech.moved()
	speech.step(SETTLE * 0.4)
	assert_false(speech.moved(), "a move soon after the last waits")
	speech.step(SETTLE * 0.4)
	assert_false(speech.moved(), "so does the next")
	assert_false(speech.step(SETTLE * 0.5), "the settle counts from the last move")
	assert_true(speech.step(SETTLE * 0.6), "the cursor has settled: its cell is due")
	assert_false(speech.step(SETTLE), "once")


func test_a_held_arrow_says_its_first_cell_and_its_last() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	var spoken: int = 0
	# 30 key repeats a second for a second, a frame of 1/60 s between them.
	for i: int in 30:
		if speech.moved():
			spoken += 1
		for frame: int in 2:
			if speech.step(1.0 / 60.0):
				spoken += 1
	assert_eq(spoken, 1, "while the key is held only its first cell is said")
	if speech.step(SETTLE):
		spoken += 1
	assert_eq(spoken, 2, "and the cell it stops on")


func test_another_line_takes_the_waiting_line_s_place() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	speech.moved()
	speech.moved()
	speech.heard()
	assert_false(speech.step(SETTLE * 2.0), "a line the game said meanwhile replaces it")


func test_heard_leaves_the_settle_alone() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	speech.moved()
	speech.heard()
	assert_false(speech.moved(), "a move soon after the last still waits")
	assert_true(speech.step(SETTLE), "and is said when the cursor settles")


func test_cancel_drops_the_waiting_line() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	speech.moved()
	speech.moved()
	speech.cancel()
	assert_false(speech.step(SETTLE * 2.0), "the focus left the board: nothing is due")
	assert_true(speech.moved(), "and the next move after a quiet speaks at once")


func test_a_negative_delta_does_not_count() -> void:
	var speech: CursorSpeech = CursorSpeech.new()
	speech.moved()
	speech.moved()
	assert_false(speech.step(-5.0), "time never runs backwards")
	assert_true(speech.step(SETTLE), "the settle still ends on time")


## A ready Observer's name is two sentences: a note after it is a third.
func test_a_name_that_ends_in_a_full_stop_takes_no_colon() -> void:
	assert_eq(
		CursorSpeech.line_for("Observer for Amplitude, 2 of 2 after the pulse, row 3, column 3. Ready: tap or press Enter to pulse.", "Too many came here."),
		"Observer for Amplitude, 2 of 2 after the pulse, row 3, column 3. Ready: tap or press Enter to pulse. Too many came here.")


## A look at a cell: its name, then all that is known of it, as sentences.
func test_a_look_is_the_name_and_the_description() -> void:
	assert_eq(CursorSpeech.look_for("Barrier, row 4, column 3", "A Barrier: a particle that runs into it is lost."),
		"Barrier, row 4, column 3. A Barrier: a particle that runs into it is lost.")
	assert_eq(CursorSpeech.look_for("Observer, row 1, column 1. Ready: tap or press Enter to pulse.", "Needs 2 in total."),
		"Observer, row 1, column 1. Ready: tap or press Enter to pulse. Needs 2 in total.")
	assert_eq(CursorSpeech.look_for("Empty cell, row 1, column 2", " "), "Empty cell, row 1, column 2.")
	assert_eq(CursorSpeech.look_for("", "Something."), "", "a cell with no name says nothing")
