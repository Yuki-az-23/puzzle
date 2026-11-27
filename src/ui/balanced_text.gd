extends RefCounted
## BalancedText: balanced wrapping of a label's text, shared by the creator
## splash (src/menus/creator_splash.gd) and the title screen. Pure: static
## functions over a text, a font and widths; no scene tree, no autoloads.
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
