extends RefCounted
## ROW BASELINE (pure): one text baseline for the parts of one row that
## draw their own text at different sizes (the HUD's count line: the wave
## readout at 15 px, the Observers readout and the par chip at 12 px, next
## to the score, a Label at the row's top).
##
## A part that centres its text on its own height sits lower than its
## neighbours as soon as the row is taller than one line (the stars with
## their marks make the count line 39 px tall), and two sizes centred on
## one middle never share a baseline. So the row's owner gives every part
## the same `row_baseline` (the distance from the part's top to the
## baseline; the HUD takes the score label's, ScoreDisplay.text_baseline(),
## and in a row without the score the lowest of its parts' own_baseline(),
## Hud._share_count_baseline()) and each part draws its text there:
##
##     const RowBaseline := preload("res://src/ui/row_baseline.gd")
##     var baseline: float = RowBaseline.resolve(row_baseline, size.y, face, px)
##     var mid: float = RowBaseline.middle(baseline, face, px)   # for signs beside the text
##
## resolve() falls back to the part's own middle when no row baseline was
## given (below 0) or when the text would leave the part there (its
## descent under the part's bottom: a part alone on a line of its own
## height), so a part never draws outside itself.


## The baseline of text of `face` at `px` centred on a part `height` tall.
static func centred(height: float, face: Font, px: int) -> float:
	return height * 0.5 + (face.get_ascent(px) - face.get_descent(px)) * 0.5


## Where a part `height` tall draws its text of `face` at `px`: on
## `row_baseline`, or centred on its own height (see the header).
static func resolve(row_baseline: float, height: float, face: Font, px: int) -> float:
	if row_baseline < 0.0 or row_baseline + face.get_descent(px) > height + 0.5:
		return centred(height, face, px)
	return row_baseline


## The middle of text of `face` at `px` drawn on `baseline` (where a sign
## beside the text is centred).
static func middle(baseline: float, face: Font, px: int) -> float:
	return baseline - (face.get_ascent(px) - face.get_descent(px)) * 0.5
