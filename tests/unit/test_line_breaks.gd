extends "res://tests/test_base.gd"
## Unit tests for LINE BREAKS (src/ui/hud.gd's header): where the HUD's two
## written lines break. A level's name on two lines breaks after its colon
## ("Level 6:" over "Add Up", never "Level 6: Add" over "Up"), and the help
## sentence never leaves its last word alone on a line.
##
## Pure functions only: Hud.title_fit()'s &"written", Hud.name_broken() and
## BalancedText.sentence_width(). What is on screen: test_hud_layout_smoke.

const Hud := preload("res://src/ui/hud.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")

const NBSP: String = "\u00A0"
## Names whose second half is one line of a phone's wing (134 px and more).
const NAMES: Array = [
	["Level 6:", "Add Up"], ["Level 14:", "On the Clock"], ["Level 27:", "The Fork"],
	["Level 22:", "After the Turn"], ["Level 53:", "Count the Clusters"],
	["Уровень 14:", "На время"], ["שלב 14:", "נגד השעון"],
	# One long word: after a hard break the engine lets it stand out instead
	# of breaking it, so a line count alone does not see it.
	["Level 2:", "Downstream"], ["Level 16:", "Switchback"], ["Level 21:", "Crossroads"],
	["Уровень 24:", "Собственный"],
]
const SENTENCES: Array[String] = [
	"New: two streams can add up.",
	"New: after up, a tap takes it away.",
	"Kin armed, facing right. Tap an empty cell to place it.",
	"Pick a piece, place it, then press Pulse.",
	"Follow me: tap the framed cell to place Kin" + NBSP + "[+].",
	"New: too much chaos ends the try. The Tutorial button shows how it works.",
	"Выберите оператор, поставьте его и нажмите «Пульс».",
	"לבחור אופרטור, להציב וללחוץ על פולס.",
]


func _width(text: String, font: Font, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## True when `text` wrapped at `width` leaves its last word alone on a line.
func _lone(text: String, font: Font, px: int, width: float) -> bool:
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE \
			| TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	paragraph.add_string(text, font, px)
	paragraph.width = width
	var lines: int = paragraph.get_line_count()
	return lines > 1 and paragraph.get_line_range(lines - 1).x > text.rfind(" ")


## True when some narrower width takes a word down to the last one with no
## line more and no word cut: every width is tried.
func _can_be_helped(text: String, font: Font, px: int, width: int) -> bool:
	var lines: int = BalancedText.line_count(text, font, px, float(width))
	for narrower: int in range(width - 1, 20, -1):
		if BalancedText.line_count(text, font, px, float(narrower)) != lines or not BalancedText.words_fit(text, font, px, float(narrower)):
			return false
		if not _lone(text, font, px, float(narrower)):
			return true
	return false


func test_a_name_on_two_lines_breaks_after_its_colon() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	for halves: Array in NAMES:
		var head: String = halves[0]
		var rest: String = halves[1]
		var full: String = "%s %s" % [head, rest]
		var least: float = ceilf(maxf(_width(head, font, 18), _width(rest, font, 18)))
		# From as wide as the longer half to nearly the whole name.
		for width: float in [least, lerpf(least, _width(full, font, 18), 0.5), _width(full, font, 18) * 0.94] as Array[float]:
			var fit: Dictionary = Hud.title_fit(full, full, font, 18, floorf(maxf(width, least)), 48.0, 0.92)
			var label: String = "'%s' in %.0f: %s" % [full, width, fit]
			assert_eq(String(fit[&"text"]), full, label)
			if int(fit[&"lines"]) == 1:
				assert_eq(String(fit[&"written"]), full, "on one line it is written as it is; %s" % label)
				continue
			assert_eq(String(fit[&"written"]), "%s\n%s" % [head, rest], label)
			var size: Vector2 = fit[&"size"]
			var px: int = fit[&"px"]
			assert_true(size.x >= maxf(_width(head, font, px), _width(rest, font, px)) and size.x <= width + 1.0, "its block holds both halves; %s" % label)


func test_a_name_that_is_longer_than_a_line_wraps_where_it_must() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	var full: String = "Level 55: Fragment, Gather, Resolve"
	var fit: Dictionary = Hud.title_fit(full, "Lv 55: Fragment, Gather, Resolve", font, 18, 186.0, 48.0, 0.92)
	assert_eq(int(fit[&"lines"]), 2, str(fit))
	assert_eq(String(fit[&"written"]), String(fit[&"text"]), "no break after the colon: the rest would not fit on one line")
	assert_eq(Hud.name_broken("Level", font, 18, 186.0), "Level", "no colon, no break")
	assert_eq(Hud.name_broken("Level 6: Add Up", font, 18, 40.0), "Level 6: Add Up", "too narrow for either half")


func test_the_last_word_of_a_sentence_stands_alone_only_where_no_wrap_helps() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_MEDIUM)
	var saved: int = 0
	var lost: int = 0
	for text: String in SENTENCES:
		for px: int in [15, 21]:
			for width: int in range(150, 420, 6):
				var at: float = BalancedText.sentence_width(text, font, px, float(width))
				var label: String = "'%s' %d px in %d: %.0f" % [text, px, width, at]
				if not _lone(text, font, px, float(width)):
					assert_near(at, float(width), "a sentence that breaks well is left as it is; %s" % label)
				elif not _can_be_helped(text, font, px, width):
					lost += 1
					assert_near(at, float(width), "no narrower wrap helps; %s" % label)
				else:
					saved += 1
					assert_true(at < float(width), label)
					assert_eq(BalancedText.line_count(text, font, px, at), BalancedText.line_count(text, font, px, float(width)), "no line more; %s" % label)
					assert_false(_lone(text, font, px, at), label)
	assert_true(saved > 20 and lost * 5 < saved, "%d such sentences helped, %d not" % [saved, lost])


## "Tap an / operator / first." in a small window's wing at font scale 2.0:
## narrowing the wrap until "r first." stands on the last line cuts a word.
func test_no_word_is_cut_to_keep_the_last_one_company() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_MEDIUM)
	var checked: int = 0
	for text: String in SENTENCES + (["Tap a piece first."] as Array[String]):
		for px: int in [15, 21, 34] as Array[int]:
			for width: int in range(90, 420, 5):
				if not BalancedText.words_fit(text, font, px, float(width)):
					continue
				checked += 1
				var at: float = BalancedText.sentence_width(text, font, px, float(width))
				assert_true(BalancedText.words_fit(text, font, px, at), "'%s' %d px in %d: %.0f" % [text, px, width, at])
	assert_true(checked > 500, "%d sentences" % checked)


func test_words_fit_a_line_as_wide_as_the_longest() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_MEDIUM)
	var longest: float = _width("piece", font, 34)
	assert_true(BalancedText.words_fit("Tap a piece first.", font, 34, ceilf(longest) + 1.0))
	assert_false(BalancedText.words_fit("Tap a piece first.", font, 34, floorf(longest) - 2.0), "it is cut in two")
	assert_true(BalancedText.words_fit("", font, 34, 10.0), "nothing to cut")


func test_a_sentence_of_one_word_or_one_line_is_left_alone() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_MEDIUM)
	assert_near(BalancedText.sentence_width("", font, 15, 200.0), 200.0)
	assert_near(BalancedText.sentence_width("Pulse", font, 15, 200.0), 200.0)
	assert_near(BalancedText.sentence_width("Press Pulse.", font, 15, 200.0), 200.0)
	# A last word as wide as the line cannot be helped: no line more for it.
	var long: String = "Needs Fragment-Gather-Resolve-and-Fragment."
	var width: float = _width("Fragment-Gather-Resolve-and-Fragment.", font, 15) + 2.0
	assert_eq(BalancedText.line_count(long, font, 15, BalancedText.sentence_width(long, font, 15, width)), 2)
