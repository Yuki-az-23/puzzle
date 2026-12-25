extends RefCounted
## HeldText: words that are one thing stay on one line of a wrapped label:
## an operator's name and its sign, "Kin [+]"; a count, "0 of 3", and how
## often, "(5 times)", in every language; the number that ends a text and the
## word before it, "the best is 2.", so no last line is only a number; and
## what a no-break space (U+00A0) holds together, such as a number in Russian,
## Polish and Ukrainian ("1 400", I18n.group_digits()).
##
##     const HeldText := preload("res://src/ui/held_text.gd")
##     HeldText.watch(label)     # once, for a wrapped label
##
## HOW. held_lines() (pure) gives the text with a line break of its own in
## front of such words where they do not fit on the rest of their line; every
## other break stays the label's, and the text holds no other new character,
## so whoever reads label.text finds the words as they were written. watch()
## writes it into the label whenever its width or its font changes. The width
## of a wrapped label comes from its container and never from its text, so
## this cannot go round in circles. A label whose text is set later calls
## hold() after it; whole() is its text without the breaks written here, and
## whoever measures the label measures that: a label that gets its width from
## its words takes balanced_width() of whole().
##
## WHY NOT ONLY NO-BREAK SPACES. The web export has no line-breaking data (the
## project setting internationalization/locale/include_text_server_data is
## off: 2.8 MB more to load, compressed), and without it the engine takes a
## no-break space for any other space. The editor's binary has the data built
## in, so a test never sees that; a picture of the web build does.

const BalancedText := preload("res://src/ui/balanced_text.gd")

const NO_BREAK_SPACE: String = "\u00a0"
## Stands for a space inside held words while a text is split at its spaces
## (a private use character: no text has it, and it never reaches a label).
const HELD_SPACE: String = "\ue000"
## On the label: the text it was given, and that text as hold() wrote it.
const META_WHOLE: StringName = &"held_text_whole"
const META_SHOWN: StringName = &"held_text_shown"

## An operator's name and its sign; a count; how often, in brackets; the
## number at the end.
static var _signed_name: RegEx = RegEx.create_from_string("([A-Za-z]+) (\\[[-+*/]\\])")
static var _count: RegEx = RegEx.create_from_string("(?<![\\p{L}\\d])(\\d+) (\\p{L}+) (\\d)")
static var _times: RegEx = RegEx.create_from_string("(\\(\\d+) (\\p{L}+\\))")
static var _last: RegEx = RegEx.create_from_string("([\\p{L}:]) (\\d[\\d.,'" + NO_BREAK_SPACE + "]*%?\\.?)$")


## The words of `text`, which has no line break: split at its spaces, held
## words in one piece. Pure.
static func words(text: String) -> PackedStringArray:
	var marked: String = _signed_name.sub(text, "$1" + HELD_SPACE + "$2", true)
	marked = _count.sub(marked, "$1" + HELD_SPACE + "$2" + HELD_SPACE + "$3", true)
	marked = _times.sub(marked, "$1" + HELD_SPACE + "$2", true)
	marked = _last.sub(marked, "$1" + HELD_SPACE + "$2")
	var out: PackedStringArray = marked.split(" ")
	for index: int in out.size():
		out[index] = out[index].replace(HELD_SPACE, " ")
	return out


## `text` with a line break in front of all held words that do not fit on the
## rest of their line, on lines `width` px wide in `font` at `font_size`. A
## line break in `text` stays. Pure.
static func held_lines(text: String, font: Font, font_size: int, width: float) -> String:
	if font == null or width <= 0.0:
		return text
	var paragraphs: PackedStringArray = []
	for paragraph: String in text.split("\n"):
		var parts: PackedStringArray = words(paragraph)
		var out: String = parts[0]
		var line: String = parts[0]
		for index: int in range(1, parts.size()):
			var word: String = parts[index]
			var longer: String = line + " " + word
			# A label counts the space after a word as well.
			var drawn: String = longer + " " if index < parts.size() - 1 else longer
			var fits: bool = font.get_string_size(drawn, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= width
			var held: bool = word.contains(" ") or word.contains(NO_BREAK_SPACE)
			out += ("\n" if held and not fits else " ") + word
			line = longer if fits else word
		paragraphs.append(out)
	return "\n".join(paragraphs)


## The smallest width that keeps the number of lines `text` has in a column
## `column` px wide (BalancedText), held words in one piece. Pure.
static func balanced_width(text: String, font: Font, font_size: int, column: float) -> float:
	if font == null or text.is_empty() or column < 1.0:
		return column
	var lines_at: Callable = func(width: float) -> int:
		return BalancedText.line_count(held_lines(text, font, font_size, width), font, font_size, width)
	return minf(BalancedText.smallest_width(column, lines_at), column)


## Keeps the held words of `label` whole from now on.
static func watch(label: Label) -> void:
	var again: Callable = hold.bind(label)
	label.resized.connect(again)
	label.theme_changed.connect(again)


## The text of `label` without the line breaks hold() wrote.
static func whole(label: Label) -> String:
	if label.has_meta(META_SHOWN) and str(label.get_meta(META_SHOWN)) == label.text:
		return str(label.get_meta(META_WHOLE))
	return label.text


## Writes the text of `label` for the width it has now (without a break of its
## own while the label does not wrap).
static func hold(label: Label) -> void:
	var given: String = whole(label)
	var shown: String = given
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		shown = held_lines(given, label.get_theme_font(&"font"), label.get_theme_font_size(&"font_size"), label.size.x)
	if label.text == shown:
		return
	label.set_meta(META_WHOLE, given)
	label.set_meta(META_SHOWN, shown)
	label.text = shown
