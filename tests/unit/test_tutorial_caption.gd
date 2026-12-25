extends "res://tests/test_base.gd"
## The caption of a tutorial step (src/ui/tutorial_caption.gd; audit design
## 2026-12-22, C8 and T.md "Words", "A new caption mark"): no word of any
## caption in any language runs out of its line, a word that is wider than
## the line breaks after its hyphen (or at a space), a line ends where the
## sentence breathes when that costs no line more, and the marks [pulse:]
## and [gauge:] name a control: their own small icon in the light of the
## stage, never the tick or the red triangle.

const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialCaption := preload("res://src/ui/tutorial_caption.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The widths a phone's card gives the caption: upright (320 to 412 wide
## windows) and the words beside the picture on a sideways phone.
const WIDTHS: Array[float] = [280.0, 296.0, 320.0, 350.0, 362.0, 372.0]
## The least caption (audit design C1): 18 upright, 16 sideways.
const LEAST_FONT: int = 16


func after_each() -> void:
	I18n.apply("en")


static func _words_of(caption: String, touch: String = "") -> Array[TutorialData.Word]:
	var tutorial: TutorialData = TutorialData.parse([{"caption": caption, "caption_touch": touch} if not touch.is_empty() else {"caption": caption}])
	return tutorial.steps[0].words if tutorial.has_steps() else [] as Array[TutorialData.Word]


## The texts of the pieces, line by line.
static func _lines(laid: Dictionary) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var last: float = -1.0
	for box: Dictionary in laid["boxes"]:
		var rect: Rect2 = box["rect"]
		if out.is_empty() or not is_equal_approx(rect.position.y, last):
			out.append(PackedStringArray())
			last = rect.position.y
		out[out.size() - 1].append(String(box["pre"]) + String(box["text"]) + String(box["post"]))
	return out


# ----------------------------------------------------------------------------
# Words stay inside (C8)
# ----------------------------------------------------------------------------

func test_a_long_name_breaks_after_its_hyphen() -> void:
	var words: Array[TutorialData.Word] = _words_of("Together: | [combo:Fragment-Gather-Resolve]")
	var laid: Dictionary = TutorialCaption.lay_out(words, 280.0, 30)
	assert_true(laid["fits"], "it fits 280 px at 30 px once it breaks")
	var lines: Array[PackedStringArray] = _lines(laid)
	assert_eq(lines.size(), 3, str(lines))
	assert_eq(lines[1], PackedStringArray(["Fragment-"]))
	assert_eq(lines[2], PackedStringArray(["Gather-Resolve"]))
	var icons: int = 0
	for box: Dictionary in laid["boxes"]:
		if float(box["icon"]) > 0.0:
			icons += 1
	assert_eq(icons, 1, "the star stands in front of the name once")
	# Where the whole name fits its line it stays in one piece.
	assert_eq(_lines(TutorialCaption.lay_out(words, 440.0, 30)).size(), 2)


func test_a_run_of_words_breaks_at_its_space() -> void:
	var words: Array[TutorialData.Word] = _words_of("End inside the ([good:Equilibrium zone]).")
	var laid: Dictionary = TutorialCaption.lay_out(words, 230.0, 30)
	assert_true(laid["fits"])
	assert_eq(_lines(laid), [PackedStringArray(["End", "inside", "the"]), PackedStringArray(["(Equilibrium"]), PackedStringArray(["zone)."])] as Array[PackedStringArray])


func test_a_word_that_cannot_break_does_not_fit() -> void:
	var words: Array[TutorialData.Word] = _words_of("Kwantuminstortingsgevaar")
	assert_false(TutorialCaption.lay_out(words, 200.0, 30)["fits"])
	assert_true(TutorialCaption.lay_out(words, 200.0, 12)["fits"])


## Every caption of every level in every language: at each width there is a
## font of at least LEAST_FONT at which every word stays on the card, and
## whenever lay_out() says it fits, it does.
func test_no_word_of_any_caption_leaves_its_line() -> void:
	var captions: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for language: StringName in I18n.LANGUAGES:
		I18n.apply(language)
		for n: int in shipped_levels():
			var level: LevelData = LevelData.load_from_file(level_path(n))
			for step: TutorialData.Step in level.tutorial.steps:
				for touch: bool in ([true, false] if step.has_touch_caption() else [false]) as Array[bool]:
					var words: Array[TutorialData.Word] = step.shown_words(touch)
					captions += 1
					for width: float in WIDTHS:
						var fitted: bool = false
						for font_px: int in [60, 45, 30, 24, 18, LEAST_FONT]:
							var laid: Dictionary = TutorialCaption.lay_out(words, width, font_px, I18n.is_rtl())
							if not bool(laid["fits"]):
								continue
							fitted = true
							for box: Dictionary in laid["boxes"]:
								var rect: Rect2 = box["rect"]
								if rect.position.x < -0.5 or rect.end.x > width + 0.5:
									problems.append("%s L%d.%d %d px in %.0f: '%s' %s" % [language, n, step.index + 1, font_px, width, box["text"], rect])
						if not fitted:
							problems.append("%s L%d.%d in %.0f: no font fits" % [language, n, step.index + 1, width])
	assert_true(captions > 800, "%d captions" % captions)
	assert_true(problems.is_empty(), "%d problems, first %s" % [problems.size(), problems.slice(0, 4)])


## Right to left the lines run from the right edge, the broken pieces too.
func test_broken_pieces_are_mirrored() -> void:
	var words: Array[TutorialData.Word] = _words_of("Together: | [combo:Fragment-Gather-Resolve]")
	var laid: Dictionary = TutorialCaption.lay_out(words, 280.0, 30, true)
	for box: Dictionary in laid["boxes"]:
		var rect: Rect2 = box["rect"]
		assert_true(rect.position.x >= -0.5 and rect.end.x <= 280.5, "%s %s" % [box["text"], rect])
	assert_near((laid["boxes"][1]["rect"] as Rect2).end.x, 280.0, "the piece starts at the right edge", 0.5)


# ----------------------------------------------------------------------------
# Where a line ends
# ----------------------------------------------------------------------------

## Level 48 step 4 read "Small: merge. Big: / split.": "Big:" stood alone at
## the end of its line.
func test_a_line_ends_where_the_sentence_breathes() -> void:
	var words: Array[TutorialData.Word] = _words_of("Small: [adder:merge]. Big: [multiplier:split]. | Then [subtractor:refine]")
	assert_eq(_lines(TutorialCaption.lay_out(words, 310.0, 30)), [
		PackedStringArray(["Small:", "merge."]), PackedStringArray(["Big:", "split."]), PackedStringArray(["Then", "refine"]),
	] as Array[PackedStringArray])
	# A full stop or a colon before a comma, and a comma before nothing.
	assert_eq(_lines(TutorialCaption.lay_out(_words_of("Tap, tap, tap: down, left, up"), 330.0, 30)), [
		PackedStringArray(["Tap,", "tap,", "tap:"]), PackedStringArray(["down,", "left,", "up"]),
	] as Array[PackedStringArray])
	assert_eq(_lines(TutorialCaption.lay_out(_words_of("One turns, the next one joins"), 360.0, 30)), [
		PackedStringArray(["One", "turns,"]), PackedStringArray(["the", "next", "one", "joins"]),
	] as Array[PackedStringArray])


## With no such place the lines are as even as they can be: no word is left
## alone under a long line.
func test_no_word_is_left_alone_under_a_long_line() -> void:
	assert_eq(_lines(TutorialCaption.lay_out(_words_of("Every second piece shifts to another"), 480.0, 30)), [
		PackedStringArray(["Every", "second", "piece"]), PackedStringArray(["shifts", "to", "another"]),
	] as Array[PackedStringArray])


## A better line end never costs a line, over every caption of every level.
func test_better_line_ends_cost_no_line() -> void:
	var wrapped: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for language: StringName in [&"en", &"ru", &"he"] as Array[StringName]:
		I18n.apply(language)
		for n: int in shipped_levels():
			var level: LevelData = LevelData.load_from_file(level_path(n))
			for step: TutorialData.Step in level.tutorial.steps:
				var words: Array[TutorialData.Word] = step.shown_words(true)
				for width: float in WIDTHS:
					for font_px: int in [30, 24, 18] as Array[int]:
						var laid: Dictionary = TutorialCaption.lay_out(words, width, font_px)
						var filled: int = _filled_lines(words, laid, width, font_px)
						wrapped += 1 if filled > 1 else 0
						if int(laid["lines"]) != filled:
							problems.append("%s L%d.%d %d px in %.0f: %d lines, filled %d" % [language, n, step.index + 1, font_px, width, laid["lines"], filled])
	assert_true(problems.is_empty(), "%d problems, first %s" % [problems.size(), problems.slice(0, 4)])
	assert_true(wrapped > 1000, "%d wrapped captions" % wrapped)


## The lines the same pieces take when every line is filled to its end.
static func _filled_lines(words: Array[TutorialData.Word], laid: Dictionary, width: float, font_px: int) -> int:
	var space: float = float(font_px) * TutorialCaption.SPACE_SHARE
	var boxes: Array = laid["boxes"]
	var one_line: float = -space
	for box: Dictionary in boxes:
		one_line += space + (box["rect"] as Rect2).size.x
	var wraps: bool = boxes.size() > words.size() or one_line > width
	var lines: int = 0
	var x: float = 0.0
	var last: int = -1
	for box: Dictionary in boxes:
		var word: int = box["word"]
		var total: float = (box["rect"] as Rect2).size.x
		var part: bool = last >= 0 and words[word].segment != words[last].segment
		if last < 0 or word == last or (part and wraps) or x + space + total > width:
			lines += 1
			x = total
		else:
			x += space + total
		last = word
	return lines


## The caption is drawn at the font it is given, and asks for that height.
func test_the_caption_keeps_its_given_font() -> void:
	var words: Array[TutorialData.Word] = _words_of("Lost particles | push [chaos:chaos] up")
	var caption: TutorialCaption = TutorialCaption.new()
	caption.set_words(words)
	caption.fit_width(300.0)
	assert_eq(caption.font_pixels(), 30, "the base size until it is told another")
	caption.font_px = 22
	assert_eq(caption.font_pixels(), 22)
	assert_eq(caption.custom_minimum_size.y, float(TutorialCaption.lay_out(words, 300.0, 22)["height"]))
	caption.free()


# ----------------------------------------------------------------------------
# [pulse:] and [gauge:]
# ----------------------------------------------------------------------------

func test_pulse_and_gauge_are_marks_of_their_own() -> void:
	for kind: StringName in [&"pulse", &"gauge"]:
		assert_true(TutorialData.EMPHASIS_KINDS.has(kind), "%s is a caption mark" % kind)
		var tutorial: TutorialData = TutorialData.parse([{"caption": "Each wave has a clock | on [%s:it now]" % kind}])
		assert_true(tutorial.errors.is_empty(), str(tutorial.errors))
		var step: TutorialData.Step = tutorial.steps[0]
		assert_eq(step.emphasis_kinds(), [kind] as Array[StringName])
		# Spoken: just the words.
		assert_eq(step.plain_caption(), "Each wave has a clock on it now.")
		assert_ne(TutorialCaption.kind_color(kind), TutorialCaption.kind_color(&"good"), "%s is not the tick" % kind)
		assert_ne(TutorialCaption.kind_color(kind), TutorialCaption.kind_color(&"chaos"), "%s is not the red triangle" % kind)
		assert_eq(TutorialCaption.kind_color(kind), UiStyle.color(&"light.solus"))
		assert_true(float(TutorialCaption.lay_out(step.words, 600.0, 30)["boxes"][6]["icon"]) > 0.0, "%s has an icon in front" % kind)


## The two marks are words on the card: 4.5:1 in every mode.
func test_a_control_s_mark_can_be_read() -> void:
	for high_contrast: bool in [false, true]:
		for mode: StringName in [&"off", &"protanopia", &"deuteranopia", &"tritanopia"]:
			var ink: Color = UiStyle.color_for(&"light.solus", high_contrast, mode)
			var card: Color = UiStyle.color_for(&"surface.panel", high_contrast, mode)
			var ratio: float = UiStyle.contrast_ratio(ink, card)
			assert_true(ratio >= 4.5, "%s %s: %.1f" % ["high contrast" if high_contrast else "normal", mode, ratio])


## A step can point at the Rewind button (fault 71).
func test_rewind_is_a_point_target() -> void:
	assert_true(TutorialData.POINT_TARGETS.has(&"rewind"))
	var tutorial: TutorialData = TutorialData.parse([{"caption": "Rewind takes back | a wave", "point": "rewind"}])
	assert_true(tutorial.errors.is_empty(), str(tutorial.errors))
	assert_eq(tutorial.steps[0].point, &"rewind")
