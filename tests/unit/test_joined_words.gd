extends "res://tests/test_base.gd"
## JoinedWords (src/ui/joined_words.gd): where a wrapping label breaks its
## lines on the web. Words joined by a no-break space stay on one line, also
## where the text engine parts them; a break comes after a sentence before it
## comes inside one; no line is left with one lone word. One character is one
## px wide here.

const JoinedWords := preload("res://src/ui/joined_words.gd")

## The no-break space, written as "~" in these tests; "/" is a line's end.
const NBSP: String = "\u00a0"


func _lines(text: String, width: float) -> String:
	return JoinedWords.shared_out(text.replace("~", NBSP), width, func(part: String) -> float: return float(part.length())).replace(NBSP, "~").replace("\n", " / ")


func after_each() -> void:
	JoinedWords.parts_override = -1


func test_a_text_that_fits_is_left_alone() -> void:
	assert_eq(_lines("Turned. All~set? Go.", 20.0), "Turned. All~set? Go.")
	assert_eq(_lines("", 10.0), "")


func test_a_joined_piece_is_never_parted() -> void:
	# 12 characters a line: "Turned. All" fits, "Turned. All set?" does not.
	assert_eq(_lines("Turned. All~set? Go.", 12.0), "Turned. / All~set? Go.")
	assert_eq(_lines("Tap a cell to place Kin~[+].", 24.0), "Tap a cell to / place Kin~[+].")


func test_a_break_comes_after_a_sentence_where_it_can() -> void:
	# The miss line on a phone held upright, about 55 characters a line.
	assert_eq(_lines("2 of 3: one short. Change the board, then tap the Observer.", 55.0),
		"2 of 3: one short. / Change the board, then tap the Observer.")
	assert_eq(_lines("The Kin faces up. One more tap takes it back. All~set? Tap the Observer.", 55.0),
		"The Kin faces up. One more tap takes it back. / All~set? Tap the Observer.")


func test_no_line_is_left_with_one_lone_word() -> void:
	# Beside the board, about 27 characters a line.
	assert_eq(_lines("Tap an empty cell to place Kin~[+].", 27.0), "Tap an empty cell / to place Kin~[+].")
	assert_eq(_lines("Keep holding to take it back.", 27.0), "Keep holding to / take it back.")
	assert_eq(_lines("New: exactly the number, no more.", 27.0), "New: exactly the / number, no more.")


func test_it_takes_no_line_more_than_the_words_need() -> void:
	# Three sentences, but two lines hold them.
	assert_eq(_lines("Kin placed. Tap it to turn. All~set? Tap the Observer.", 27.0), "Kin placed. Tap it to turn. / All~set? Tap the Observer.")
	# A break after "back." would need three lines, two are enough.
	assert_eq(_lines("Kin taken back. Tap an empty cell to place Kin~[+].", 28.0), "Kin taken back. Tap an / empty cell to place Kin~[+].")


func test_three_lines_break_between_the_sentences_too() -> void:
	assert_eq(_lines("The Kin faces up. One more tap takes it back. All~set? Tap the Observer.", 28.0),
		"The Kin faces up. / One more tap takes it back. / All~set? Tap the Observer.")


func test_no_line_begins_or_ends_with_a_space() -> void:
	# BannerPlace.JOIN is three spaces: a line that breaks there keeps none.
	assert_eq(_lines("Wave 2: +1,865   PERFECT~WAVE", 20.0), "Wave 2: +1,865 / PERFECT~WAVE")
	assert_eq(_lines("Wave 2: +1,865   PERFECT~WAVE", 40.0), "Wave 2: +1,865   PERFECT~WAVE", "one line stays as it was written")


func test_a_piece_wider_than_a_line_is_the_labels_to_part() -> void:
	assert_eq(_lines("Take Fragment~Gather~Resolve.", 9.0), "Take Fragment~Gather~Resolve.")


func test_a_name_with_hyphens_breaks_after_one_where_it_does_not_fit() -> void:
	# Level 62's combo on a small phone held sideways.
	assert_eq(_lines("The combo Fragment-Gather-Resolve did not come.", 20.0), "The combo Fragment- / Gather-Resolve / did not come.")
	assert_eq(_lines("Fragment-Gather-Resolve", 16.0), "Fragment- / Gather-Resolve")
	assert_eq(_lines("The combo Fragment-Gather-Resolve did not come.", 25.0), "The combo / Fragment-Gather-Resolve / did not come.", "where it fits it stays whole")
	assert_eq(_lines("Fragment-Gather-Resolve", 5.0), "Fragment-Gather-Resolve", "a part wider than a line: the label has to part it")


func test_a_break_that_is_there_stays() -> void:
	assert_eq(_lines("One.\nTurned. All~set?", 12.0), "One. / Turned. / All~set?")


func test_the_engine_is_asked_once_and_a_test_can_answer_for_it() -> void:
	# The editor's own text engine has the line breaking data.
	JoinedWords.parts_override = -1
	assert_false(JoinedWords.engine_parts_them(ThemeDB.fallback_font))
	JoinedWords.parts_override = 1
	assert_true(JoinedWords.engine_parts_them(ThemeDB.fallback_font))


func test_a_label_is_looked_after_only_where_the_engine_needs_it() -> void:
	var label: Label = Label.new()
	assert_true(JoinedWords.attach(label) == null and label.get_child_count() == 0, "the editor's engine keeps them itself")
	JoinedWords.parts_override = 1
	var keeper: Node = JoinedWords.attach(label)
	assert_true(keeper != null and keeper.get_parent() == label)
	label.free()
