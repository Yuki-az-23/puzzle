extends "res://tests/test_base.gd"
## Words that are one thing stay on one line of a wrapped label
## (src/ui/held_text.gd): which words those are, and the line breaks that
## held_lines() writes in front of them. The web export breaks a line at a
## no-break space like at any other; the editor's binary, which runs this
## test, does not.

const HeldText := preload("res://src/ui/held_text.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const PX: int = 16


func _font() -> Font:
	return UiStyle.font_for(&"body")


func _width(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, PX).x


func _held(text: String, width: float) -> String:
	return HeldText.held_lines(text, _font(), PX, width)


func _words(text: String) -> Array:
	return Array(HeldText.words(text))


func test_which_words_are_held() -> void:
	assert_eq(_words("You never placed a Kin [+]."), ["You", "never", "placed", "a", "Kin [+]."], "a piece and its sign")
	assert_eq(_words("Echoes [*] and Prisms [/] raise it."), ["Echoes [*]", "and", "Prisms [/]", "raise", "it."])
	assert_eq(_words("The Observer got 0 of 3."), ["The", "Observer", "got", "0 of 3."], "a count")
	assert_eq(_words("Observer O1 получил 12 из 16."), ["Observer", "O1", "получил", "12 из 16."], "in Russian")
	assert_eq(_words("ה־Observer קיבל 0 מתוך 3."), ["ה־Observer", "קיבל", "0 מתוך 3."], "in Hebrew")
	assert_eq(_words("Wave 1: a Kin was given 11. It keeps 9; 2 were lost."),
			["Wave", "1:", "a", "Kin", "was", "given", "11.", "It", "keeps", "9;", "2", "were", "lost."], "numbers that are no count")
	assert_eq(_words("from 30% to 80% of it"), ["from", "30%", "to", "80%", "of", "it"])
	assert_eq(_words("Combos: Full Spectrum (5 times), Perfect Loop"), ["Combos:", "Full", "Spectrum", "(5 times),", "Perfect", "Loop"], "how often, in brackets")
	assert_eq(_words("Full Spectrum (5 раз)"), ["Full", "Spectrum", "(5 раз)"], "in Russian")
	assert_eq(_words("Full Spectrum (5 פעמים)"), ["Full", "Spectrum", "(5 פעמים)"], "in Hebrew")
	assert_eq(_words("(and 5 more)"), ["(and", "5", "more)"], "another bracket")
	assert_eq(_words("You used 3 pieces; the best is 2."), ["You", "used", "3", "pieces;", "the", "best", "is 2."], "the number that ends the text")
	assert_eq(_words("The level ends at 95%."), ["The", "level", "ends", "at 95%."], "also of a hundred")
	assert_eq(_words("Вы использовали 1 оператор; в лучшем решении 2."), ["Вы", "использовали", "1", "оператор;", "в", "лучшем", "решении 2."], "in Russian")
	assert_eq(_words("Wave 3"), ["Wave 3"])
	assert_eq(_words("Echo. 1 of 3 stars. Best score 1,234."), ["Echo.", "1 of 3", "stars.", "Best", "score 1,234."], "a last number of thousands")
	for separator: String in I18n.DIGIT_GROUP_SEPARATORS.values():
		assert_eq(_words("Best score 1%s234." % separator), ["Best", "score 1%s234." % separator], "grouped with '%s'" % separator)
	assert_eq(_words("Звёзд: 1 из 3. Рекорд: 1\u00a0234."), ["Звёзд:", "1 из 3.", "Рекорд: 1\u00a0234."], "after a colon")
	assert_eq(_words("Wave 2: 1,234 points"), ["Wave", "2:", "1,234", "points"], "not one in the middle")


## "You never placed a Kin" on one line and "[+]" on the next: the name goes
## down to its sign. The text holds nothing new but the line break.
func test_a_name_goes_to_the_line_of_its_sign() -> void:
	var text: String = "You never placed a Kin [+]. The best play does."
	assert_eq(_held(text, _width("You never placed a Kin") + 6.0), "You never placed a\nKin [+]. The best play does.")
	assert_eq(_held(text, _width("You never placed a Kin [+].") + 6.0), text, "there is room for both")
	assert_eq(_held(text, _width("You never") + 6.0), "You never placed a\nKin [+]. The best play does.", "the first line breaks by itself")
	assert_eq(_held("The Observer got 0 of 3.", _width("The Observer got 0 of") + 4.0), "The Observer got\n0 of 3.")


## Russian, Polish and Ukrainian group digits with a no-break space.
func test_a_number_is_not_cut_in_two() -> void:
	var text: String = "Рекорд: 11\u00a0550. Это ваш лучший результат."
	assert_eq(_held(text, _width("Рекорд: 11") + 6.0), "Рекорд:\n11\u00a0550. Это ваш лучший результат.")
	assert_eq(_held(text, _width("Рекорд: 11 550.") + 6.0), text)


## A last line that is only "2." says nothing: its word goes down with it.
func test_a_last_number_is_not_left_alone() -> void:
	var text: String = "Вы использовали 1 оператор; в лучшем решении 2."
	assert_eq(_held(text, _width("Вы использовали 1 оператор; в лучшем решении") + 6.0), "Вы использовали 1 оператор; в лучшем\nрешении 2.")
	assert_eq(_held(text, _width(text) + 6.0), text)


## The words after a break of ours are counted from the new line, and a break
## that was in the text stays.
func test_every_line_is_counted_from_its_own_start() -> void:
	var text: String = "Pass a Kin [+] then a Tide [-], in that order."
	var width: float = _width("Pass a Kin") + 6.0
	assert_true(width < _width("Kin [+] then"), "the text fits the test")
	assert_eq(_held(text, width), "Pass a\nKin [+] then a\nTide [-], in that order.")
	assert_eq(_held("Score 0.\nBest 11\u00a0550.", _width("Best 11 550.") + 6.0), "Score 0.\nBest 11\u00a0550.")


## Nothing to hold, no width yet, and held words longer than the line.
func test_what_it_leaves_alone() -> void:
	assert_eq(_held("Wave 2: 3 particles hit a Barrier.", 60.0), "Wave 2: 3 particles hit a Barrier.")
	assert_eq(_held("A Kin [+].", 0.0), "A Kin [+].")
	assert_eq(_held("Kin [+]", 5.0), "Kin [+]", "no empty line in front of the first word")
	assert_eq(_held("", 50.0), "")


## balanced_width(): a text that fits its column is one line, and a longer one
## is shared out evenly with its held words whole.
func test_the_smallest_width_that_keeps_the_lines() -> void:
	var text: String = "You used 2 pieces. The best is 1."
	assert_near(HeldText.balanced_width(text, _font(), PX, 346.0), ceilf(_width(text)), "one line: as wide as the text")
	var two: float = HeldText.balanced_width(text, _font(), PX, _width(text) - 6.0)
	assert_true(two < _width(text) * 0.7, "two lines: about half of it (%.0f of %.0f)" % [two, _width(text)])
	assert_eq(_held(text, two + 1.0), text, "and no break of ours is needed in it")
	# At the smallest width for its words alone the last line was "2.".
	var russian: String = "Лучший результат 2."
	var wide: float = HeldText.balanced_width(russian, _font(), PX, _width(russian) - 6.0)
	assert_true(wide >= _width("результат 2."), "the last number has room beside its word (%.0f, %.0f)" % [wide, _width("результат 2.")])
	assert_eq(HeldText.balanced_width("", _font(), PX, 200.0), 200.0, "nothing to share out")
	assert_eq(HeldText.balanced_width(text, null, PX, 200.0), 200.0)


## watch(): the breaks follow the label's width, and a text that is set later
## is the new text.
func test_a_label_follows_its_width() -> void:
	var label := Label.new()
	label.add_theme_font_override(&"font", _font())
	label.add_theme_font_size_override(&"font_size", PX)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var text: String = "You never placed a Kin [+]."
	label.text = text
	HeldText.watch(label)
	_give_width(label, _width("You never placed a Kin") + 6.0)
	assert_eq(label.text, "You never placed a\nKin [+].", "narrow")
	assert_eq(HeldText.whole(label), text, "whole() gives the text without its breaks")
	_give_width(label, _width(text) + 20.0)
	assert_eq(label.text, text, "wide again")
	_give_width(label, _width("You never placed a Kin") + 6.0)
	label.text = "A Tide [-]"
	assert_eq(HeldText.whole(label), "A Tide [-]", "a new text is the whole text")
	HeldText.hold(label)
	assert_eq(label.text, "A Tide [-]")
	label.text = text
	HeldText.hold(label)
	assert_eq(label.text, "You never placed a\nKin [+].")
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	HeldText.hold(label)
	assert_eq(label.text, text, "a label that does not wrap has no break")
	label.free()


## The headless runner's tree is not running yet, so nothing tells a control
## that its size changed.
func _give_width(label: Label, width: float) -> void:
	label.size = Vector2(width, 100.0)
	assert_near(label.size.x, width, "the label took the width")
	label.resized.emit()
