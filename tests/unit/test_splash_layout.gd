extends "res://tests/test_base.gd"
## The pure rules of the creator splash's layout (src/menus/creator_splash.gd):
## balanced wrapping (src/ui/balanced_text.gd, which the splash calls:
## smallest_width(), balanced_width(), line_count(): a
## wrapped label gets the smallest width that keeps its number of lines, so
## no line ends in one orphaned word where the text can be shared out; in
## English and Hebrew, at every font scale), the room at the window's edges
## (edge_px()), the gaps (gaps(): the hierarchy of the note), the order the
## arrangements are tried in (_candidates()), the arrival's curve and
## length (arrival_alpha_at(), ARRIVAL_SEC against UiStyle.LIGHT_EASE_MIN),
## the tokens the splash and its drawing use and their contrast on the
## ground, and that the splash's constant texts and the order of its
## announcement are unchanged.

const UiStyle := preload("res://src/ui/ui_style.gd")
const CreatorSplash := preload("res://src/menus/creator_splash.gd")
const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")

const HE_CATALOG: String = "res://locale/he.json"
const SCALES: Array[float] = [0.8, 1.0, 1.5, 2.0]
## Column widths a phone, a tablet and a desktop window leave the text.
const COLUMNS: Array[float] = [220.0, 296.0, 318.0, 344.0, 440.0, 604.0, 880.0]


## Greedy word wrap of words `widths` px wide with `space` px between them:
## the number of lines at `width` (what a text shaper does, in miniature).
func _greedy_lines(widths: Array[float], space: float, width: float) -> int:
	var lines: int = 1
	var used: float = 0.0
	for word: float in widths:
		if used > 0.0 and used + space + word > width:
			lines += 1
			used = word
		else:
			used += (space if used > 0.0 else 0.0) + word
	return lines


## The width of the last line of the same greedy wrap.
func _greedy_last(widths: Array[float], space: float, width: float) -> float:
	var used: float = 0.0
	for word: float in widths:
		if used > 0.0 and used + space + word > width:
			used = word
		else:
			used += (space if used > 0.0 else 0.0) + word
	return used


func _hebrew() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HE_CATALOG))
	return parsed if parsed is Dictionary else {}


## Every text of the splash, in English and in Hebrew.
func _texts() -> PackedStringArray:
	var english: PackedStringArray = PackedStringArray([CreatorSplash.HEADING, CreatorSplash.SIGNATURE])
	english.append_array(CreatorSplash.LINES)
	var all: PackedStringArray = PackedStringArray(english)
	var hebrew: Dictionary = _hebrew()
	for text: String in english:
		if hebrew.has(text) and hebrew[text] is String:
			all.append(String(hebrew[text]))
	return all


func test_smallest_width_is_the_smallest_with_the_same_lines() -> void:
	# "aaaa bbbb cc" style: 9 words, the last one short (an orphan at 300).
	var words: Array[float] = [60.0, 40.0, 30.0, 50.0, 30.0, 60.0, 40.0, 30.0, 45.0]
	var space: float = 5.0
	var lines_at: Callable = func(width: float) -> int: return _greedy_lines(words, space, width)
	for column: float in [120.0, 180.0, 300.0, 372.0, 500.0]:
		var lines: int = _greedy_lines(words, space, column)
		var width: float = BalancedText.smallest_width(column, lines_at)
		assert_true(width <= column, "column %.0f: never wider than the column (%.0f)" % [column, width])
		assert_eq(_greedy_lines(words, space, width), lines, "column %.0f: the same %d line(s) at %.0f px" % [column, lines, width])
		if width > 1.0:
			assert_true(_greedy_lines(words, space, width - 1.0) > lines, "column %.0f: one px less (%.0f) needs another line" % [column, width - 1.0])


func test_smallest_width_shares_an_orphan_out() -> void:
	# At 300 px the last word is alone on line 2; balanced, line 2 holds more.
	var words: Array[float] = [60.0, 40.0, 30.0, 50.0, 30.0, 45.0, 28.0]
	var space: float = 5.0
	assert_eq(_greedy_lines(words, space, 300.0), 2)
	assert_near(_greedy_last(words, space, 300.0), 28.0, "the orphan at the column width")
	var width: float = BalancedText.smallest_width(300.0, func(at: float) -> int: return _greedy_lines(words, space, at))
	assert_true(width < 300.0, "the balanced width is narrower (%.0f)" % width)
	assert_true(_greedy_last(words, space, width) > 28.0 + 30.0, "the last line now holds more than the orphan (%.0f px)" % _greedy_last(words, space, width))


func test_smallest_width_edge_cases() -> void:
	var one_line: Callable = func(_width: float) -> int: return 1
	assert_near(BalancedText.smallest_width(200.0, one_line), 1.0, "a text that never wraps: the search goes to its floor")
	assert_near(BalancedText.smallest_width(0.4, one_line), 0.4, "a column under 1 px is returned as it is")
	# A text of one long word: every width gives one line more than fits.
	var calls: Array[int] = [0]
	var counting: Callable = func(width: float) -> int:
		calls[0] += 1
		return 1 if width >= 150.0 else 2
	assert_near(BalancedText.smallest_width(1000.0, counting), 150.0, "the step is found exactly")
	assert_true(calls[0] <= 12, "by a binary search (%d calls)" % calls[0])


func test_balanced_width_holds_for_every_splash_text() -> void:
	var texts: PackedStringArray = _texts()
	assert_true(texts.size() >= 12, "the English and the Hebrew texts are read (%d)" % texts.size())
	var wrapped: int = 0
	for step: StringName in [&"body", &"caption", &"heading", &"title"]:
		var font: Font = UiStyle.font_for(step)
		for scale: float in SCALES:
			var font_size: int = UiStyle.type_px_at(step, scale)
			for column: float in COLUMNS:
				for text: String in texts:
					var lines: int = BalancedText.line_count(text, font, font_size, column)
					var width: float = BalancedText.balanced_width(text, font, font_size, column)
					var where: String = "\"%s\" %s x%.1f in %.0f px" % [text, step, scale, column]
					assert_true(width <= column and width >= 1.0, "%s: within the column (%.0f)" % [where, width])
					assert_eq(BalancedText.line_count(text, font, font_size, width), lines, "%s: the same %d line(s) at %.0f px" % [where, lines, width])
					if width > 1.0:
						assert_true(BalancedText.line_count(text, font, font_size, width - 1.0) > lines, "%s: one px less needs another line" % where)
					if lines > 1:
						wrapped += 1
	assert_true(wrapped > 100, "many of the cases wrap (%d)" % wrapped)


func test_balanced_width_leaves_no_orphan_on_a_phone() -> void:
	# The orphans seen on a phone (a 318 px column, 360x560): "as light.", "you like.", "guilt."
	# alone on the last line of a centred text.
	var font: Font = UiStyle.font_for(&"body")
	var font_size: int = UiStyle.type_px_at(&"body", 1.0)
	for i: int in [0, 2, 3]:
		var text: String = CreatorSplash.LINES[i]
		var column: float = 318.0
		assert_eq(BalancedText.line_count(text, font, font_size, column), 2, "\"%s\" wraps to two lines" % text)
		var width: float = BalancedText.balanced_width(text, font, font_size, column)
		var whole: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		assert_true(width < whole * 0.75, "\"%s\": the two lines are near halves (%.0f of %.0f px in one line)" % [text, width, whole])
		assert_true(whole - width > whole * 0.3, "\"%s\": the last line holds a third of the text or more" % text)


func test_balanced_width_guards() -> void:
	var font: Font = UiStyle.font_for(&"body")
	assert_near(BalancedText.balanced_width("", font, 16, 200.0), 200.0, "no text: the column")
	assert_near(BalancedText.balanced_width("word", null, 16, 200.0), 200.0, "no font: the column")
	assert_near(BalancedText.balanced_width("word", font, 16, 0.0), 0.0, "no room: the column")
	var one: float = BalancedText.balanced_width("Find a quiet spot.", font, 16, 400.0)
	var natural: float = font.get_string_size("Find a quiet spot.", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	assert_true(absf(one - natural) <= 2.0, "a one-line text gets its own width (%.0f of %.0f)" % [one, natural])


func test_edge_room_is_16_px_or_more() -> void:
	for view: Vector2 in [Vector2(360, 560), Vector2(375, 640), Vector2(390, 664), Vector2(402, 679), Vector2(430, 740), Vector2(600, 800), Vector2(668, 890)]:
		var edge: int = CreatorSplash.edge_px(view, true)
		assert_true(edge >= 16 and edge <= CreatorSplash.EDGE_MAX, "upright %s: %d px" % [view, edge])
	assert_true(CreatorSplash.edge_px(Vector2(668, 890), true) > CreatorSplash.edge_px(Vector2(360, 560), true), "a wider upright window leaves more")
	assert_eq(CreatorSplash.edge_px(Vector2(960, 540), false), 16, "compact sideways")
	assert_true(CreatorSplash.edge_px(Vector2(1280, 720), false) > 16, "1280x720 leaves more than 16 px")
	assert_eq(CreatorSplash.EDGE_MIN, 16)


func test_gaps_make_the_hierarchy() -> void:
	for tight: bool in [false, true]:
		var gap: Dictionary = CreatorSplash.gaps(tight)
		var tag: String = "tight" if tight else "roomy"
		assert_true(int(gap[&"head"]) <= int(gap[&"line"]), "%s: the signature sits close over the heading" % tag)
		assert_true(int(gap[&"message"]) > int(gap[&"line"]), "%s: a gap after the heading, larger than between lines" % tag)
		assert_true(int(gap[&"section"]) > int(gap[&"message"]), "%s: a larger gap sets the content note and Continue apart" % tag)
		assert_true(int(gap[&"line"]) > 0, "%s: the lines have a gap" % tag)
	var roomy: Dictionary = CreatorSplash.gaps(false)
	var small: Dictionary = CreatorSplash.gaps(true)
	for key: StringName in roomy:
		assert_true(int(small[key]) < int(roomy[key]), "%s is smaller when tight" % key)


func test_candidates_order() -> void:
	var wide: Array[Array] = CreatorSplash._candidates(Vector2(1280, 720))
	var tall: Array[Array] = CreatorSplash._candidates(Vector2(390, 664))
	var per_group: int = CreatorSplash.ILLUSTRATION_SIDES.size() + CreatorSplash.STACKED_SIDES.size()
	assert_eq(wide.size(), per_group * 4, "heading steps x gaps x sizes")
	assert_eq(tall.size(), wide.size())
	assert_eq(wide[0], [false, CreatorSplash.ILLUSTRATION_SIDES[0], &"title", false], "sideways: the largest drawing beside the text, roomy, first")
	assert_eq(tall[0], [true, CreatorSplash.STACKED_SIDES[0], &"title", false], "upright: the largest stacked drawing, roomy, first")
	assert_eq(wide[per_group][2], &"heading", "then the smaller heading, still roomy")
	assert_false(bool(wide[2 * per_group - 1][3]), "every roomy arrangement comes before the tight ones")
	assert_true(bool(wide[2 * per_group][3]) and wide[2 * per_group][2] == &"title", "then the tight ones, the larger heading first")
	for candidate: Array in wide:
		assert_eq(candidate.size(), 4)
	for sides: Array[float] in [CreatorSplash.ILLUSTRATION_SIDES, CreatorSplash.STACKED_SIDES]:
		for i: int in range(1, sides.size()):
			assert_true(sides[i] < sides[i - 1], "the drawing's sizes go down")


func test_arrival_is_gentle() -> void:
	assert_true(CreatorSplash.ARRIVAL_SEC >= UiStyle.LIGHT_EASE_MIN, "the arrival takes %.2f s, never under %.2f" % [CreatorSplash.ARRIVAL_SEC, UiStyle.LIGHT_EASE_MIN])
	assert_near(CreatorSplash.ARRIVAL_SEC, 0.6)
	assert_near(CreatorSplash.arrival_alpha_at(0.0), 0.0)
	assert_near(CreatorSplash.arrival_alpha_at(CreatorSplash.ARRIVAL_SEC), 1.0)
	assert_near(CreatorSplash.arrival_alpha_at(CreatorSplash.ARRIVAL_SEC * 3.0), 1.0, "it stays whole")
	assert_near(CreatorSplash.arrival_alpha_at(-1.0), 0.0)
	var before: float = 0.0
	var largest: float = 0.0
	for i: int in range(1, 37):
		var alpha: float = CreatorSplash.arrival_alpha_at(CreatorSplash.ARRIVAL_SEC * float(i) / 36.0)
		assert_true(alpha >= before, "it only rises")
		largest = maxf(largest, alpha - before)
		before = alpha
	assert_true(largest < 0.06, "no jump: the largest step per 1/60 s is %.3f" % largest)


func test_tokens_and_contrast_on_the_ground() -> void:
	assert_eq(CreatorSplash.GROUND_TOKEN, &"board.bg", "the note sits on the stage")
	var tokens: Array[StringName] = BlanketIllustration.palette_tokens()
	assert_eq(tokens.size(), 2, "the drawing uses two tokens")
	assert_eq(tokens[0], &"text.primary")
	assert_eq(tokens[1], CreatorSplash.GROUND_TOKEN, "the drawing's dark is the ground it sits on")
	for token: StringName in [&"text.primary", CreatorSplash.SIGNATURE_TOKEN, CreatorSplash.NOTE_TOKEN]:
		var listed: bool = false
		for pair: Array in UiStyle.CONTRAST_PAIRS:
			if pair[0] == token and pair[1] == CreatorSplash.GROUND_TOKEN and float(pair[2]) >= 4.5:
				listed = true
		assert_true(listed, "%s on %s is a 4.5:1 contrast pair" % [token, CreatorSplash.GROUND_TOKEN])
		for hc: bool in [false, true]:
			var ratio: float = UiStyle.contrast_ratio(UiStyle.color_for(token, hc), UiStyle.color_for(CreatorSplash.GROUND_TOKEN, hc))
			assert_true(ratio >= 4.5, "%s on the ground is %.1f:1 (hc=%s)" % [token, ratio, hc])
	# Quieter, not louder: the content note and the eyebrow are dimmer than
	# the body text in normal contrast.
	var ground: Color = UiStyle.color_for(CreatorSplash.GROUND_TOKEN, false)
	var body: float = UiStyle.contrast_ratio(UiStyle.color_for(&"text.primary", false), ground)
	assert_true(UiStyle.contrast_ratio(UiStyle.color_for(CreatorSplash.NOTE_TOKEN, false), ground) < body, "the content note is quieter than the body")
	assert_true(UiStyle.contrast_ratio(UiStyle.color_for(CreatorSplash.SIGNATURE_TOKEN, false), ground) < body, "the signature is quieter than the body")


func test_texts_are_unchanged() -> void:
	assert_eq(CreatorSplash.HEADING, "Best with headphones")
	assert_eq(CreatorSplash.SIGNATURE, "A note from the game's creator")
	assert_eq(CreatorSplash.CONTINUE, "Continue")
	assert_eq(CreatorSplash.LINES.size(), 4)
	assert_eq(CreatorSplash.LINES[CreatorSplash.CONTENT_NOTE], "This game gently touches on grief and guilt.", "the content note, word for word (spec 15.27 A.11)")
	var spoken: String = CreatorSplash.spoken_text()
	var at: int = -1
	var parts: PackedStringArray = PackedStringArray([CreatorSplash.SIGNATURE, CreatorSplash.HEADING])
	parts.append_array(CreatorSplash.LINES)
	parts.append(BlanketIllustration.DESCRIPTION)
	for part: String in parts:
		var found: int = spoken.find(part)
		assert_true(found > at, "the announcement keeps its order: \"%s\"" % part)
		at = found
