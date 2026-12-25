extends RefCounted
## BalancedText: balanced wrapping of a label's text, shared by the creator
## splash (src/menus/creator_splash.gd), the title screen and the HUD's two
## written lines (src/ui/hud.gd, LINE BREAKS). Pure: static functions over a
## text, a font and widths; no scene tree, no autoloads.
##
##     const BalancedText := preload("res://src/ui/balanced_text.gd")
##     var width: float = BalancedText.balanced_width(text, font, font_size, column)
##
## THE RULE. A wrapped label is never left at its column's width when a
## narrower one keeps the same number of lines: it gets balanced_width(),
## the smallest whole width that wraps the text to the number of lines it
## has at the column width, so no line ends in one orphaned word where the
## text could be shared out evenly. smallest_width() is the pure search
## (over any "lines at this width" Callable), line_count() the number of
## lines a text shapes to at a width. The text is shaped as a Label with
## AUTOWRAP_WORD_SMART shapes it; a caller whose label shapes otherwise
## keeps the column width (creator_splash.gd _size_label()).
##
## THE LAST WORD. A line that must not be drawn in, because it shares its box
## with other texts (the HUD's help sentence), is only kept from leaving its
## last word alone: sentence_width() is the widest width that takes one more
## word down to it, needs no line more and cuts no word in two (words_fit();
## tests/unit/test_line_breaks.gd).
##
## Moved out of creator_splash.gd unchanged (entry menu plan T2); the unit
## tests are in tests/unit/test_splash_layout.gd.


## The smallest whole width from 1 to `column` at which `lines_at` (a
## Callable: width in px -> number of lines) gives the same number of lines
## as at `column`; `column` itself when it is under 1. `lines_at` must never
## give more lines for a wider width. Pure: this is the whole rule.
static func smallest_width(column: float, lines_at: Callable) -> float:
	var high: int = floori(column)
	if high < 1:
		return column
	var lines: int = int(lines_at.call(float(high)))
	var low: int = 1
	while low < high:
		@warning_ignore("integer_division")
		var middle: int = (low + high) / 2
		if int(lines_at.call(float(middle))) <= lines:
			high = middle
		else:
			low = middle + 1
	return float(high)


## A paragraph of `text` shaped as a Label with AUTOWRAP_WORD_SMART shapes it.
static func _paragraph(text: String, font: Font, font_size: int) -> TextParagraph:
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE \
			| TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	paragraph.add_string(text, font, font_size)
	return paragraph


## The number of lines `text` wraps to at `width` px.
static func line_count(text: String, font: Font, font_size: int, width: float) -> int:
	var paragraph: TextParagraph = _paragraph(text, font, font_size)
	paragraph.width = width
	return paragraph.get_line_count()


## True when every word of `text` stands whole on a line `width` px wide; a
## longer one is cut in two there.
static func words_fit(text: String, font: Font, font_size: int, width: float) -> bool:
	if font == null:
		return true
	var paragraph: TextParagraph = _paragraph(text, font, font_size)
	return _words_whole(text, paragraph, width)


## words_fit() of a _paragraph() of `text`, at any width.
static func _words_whole(text: String, paragraph: TextParagraph, width: float) -> bool:
	var smart: int = paragraph.break_flags
	# Without the cut a word that is too long stands out of its line.
	paragraph.break_flags = smart & ~TextServer.BREAK_ADAPTIVE
	paragraph.width = width
	var whole: bool = true
	for line: int in paragraph.get_line_count():
		whole = whole and paragraph.get_line_width(line) <= width + 0.5
	paragraph.break_flags = smart
	return whole


## The width to give a wrapping label of `text` in a column `column` px
## wide: the smallest width that keeps the number of lines it has at
## `column` (see THE RULE), never more than `column`.
static func balanced_width(text: String, font: Font, font_size: int, column: float) -> float:
	if font == null or text.is_empty() or column < 1.0:
		return column
	var paragraph: TextParagraph = _paragraph(text, font, font_size)
	var lines_at: Callable = func(width: float) -> int:
		paragraph.width = width
		return paragraph.get_line_count()
	return minf(smallest_width(column, lines_at), column)


## True when the last of several lines of `paragraph` (a _paragraph() of
## `text`) holds one word only.
static func _last_word_alone(text: String, paragraph: TextParagraph) -> bool:
	var lines: int = paragraph.get_line_count()
	if lines < 2:
		return false
	var last: Vector2i = paragraph.get_line_range(lines - 1)
	return not text.substr(last.x, last.y - last.x).strip_edges().contains(" ")


## The width to wrap `text` at in a column `column` px wide so that its last
## word does not stand alone on the last line (see THE LAST WORD): the widest
## that needs no line more and cuts no word, and `column` itself where the
## text breaks well already or no width helps.
static func sentence_width(text: String, font: Font, font_size: int, column: float) -> float:
	if font == null or column < 1.0 or not text.contains(" "):
		return column
	var paragraph: TextParagraph = _paragraph(text, font, font_size)
	paragraph.width = column
	var lines: int = paragraph.get_line_count()
	var width: float = column
	while _last_word_alone(text, paragraph):
		# One pixel at a time: a break moves where a line and the space after
		# it stop fitting, not where the line's own width says.
		width = ceilf(width) - 1.0
		if width < 1.0:
			return column
		paragraph.width = width
		if paragraph.get_line_count() != lines:
			return column
	# Not at the price of a longer word cut in two ("operato / r first.").
	return width if width == column or _words_whole(text, paragraph, width) else column
