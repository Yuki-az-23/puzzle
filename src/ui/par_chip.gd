extends Control
## The par chip of the HUD's count line (spec 15.38, design
## docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md Part E,
## "Par chip"; node "ParChip", HudReveal shows it on score levels from level 15
## and on level 10; on 1-9, where the stars count pieces too, only once the
## level has been won, Task 4.1 / 5.3, phone audit H):
##
##     Used 2 · best 1       pieces used / the stored solution's count
##
## The best always has its word (E6 of the mobile audit design, 2026-12-22,
## faults 92, 122 and 143, and M20: "Used 0/4" read as a limit): the same
## words for one type of operator or several.
##
## It shows and never counts: on score levels the stars stay score-based. The counts come from the board
## (GameBoard: ParCount.used_so_far() over its wave peaks, and
## ParCount.of_solution()); the texts from ParCount.
##
##     const ParChip := preload("res://src/ui/par_chip.gd")
##     chip.set_par("", used, best, level.total_stock())
##     chip.reset_reserve()                       # a new level
##
## SIZE. One line, mono at 12 px (ThemePalette.font_size(TEXT_PX)), like the
## Observers readout. Its width is reserved per level: the text with the
## level's whole stock as the count (_most, which only grows within a level),
## so a placement never moves the count line. reset_reserve() (the HUD calls
## it for a new level) starts again.
##
## FORMS. Two, longest first:
##
##     FORM_FULL     "Used 2 · best 1"
##     FORM_SHORT    "2 · best 1"
##
## Where even that needs a line more than the row has (a phone's side column
## at a large font scale) the type gives way, never under
## UiStyle.MIN_TEXT_PX, and never the word. choices(max_width) is all of it,
## best first; the HUD takes the first that saves a line (Hud.count_place())
## and gives the chip that width as custom_minimum_size.x, and the chip draws
## in the type that was measured with it (drawn_px()).
## It sits before the stars and score, which close the line (never
## before the wave readout). set_form() sets the form.
## The accessible name and the tooltip stay the full sentence in both forms.
## Once a try is won with fewer pieces than the stored line, both forms are
## the count alone, "Used 1" (ParCount, BEATEN).
##
## BASELINE. In a row taller than one line the text is drawn on the row's
## baseline (row_baseline, set by the HUD), not on the middle
## of the chip's height; see src/ui/row_baseline.gd.
##
## SCREEN READERS. Focusable (an info control of the HUD, after the combo
## goals in the Tab order). accessibility_name and the tooltip are
## ParCount.spoken_text() ("2 operators used; the best solution uses 1.").
## Right to left the text follows the locale.

const ParCount := preload("res://src/systems/par_count.gd")
const I18n := preload("res://src/systems/i18n.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const RowBaseline := preload("res://src/ui/row_baseline.gd")

## The text size (before the font scale): the count line's mono 12 px.
const TEXT_PX: int = 12

## FORMS, longest first.
const FORM_FULL: int = 0
const FORM_SHORT: int = 1
const FORMS: Array[int] = [FORM_FULL, FORM_SHORT]

## ROW BASELINE (src/ui/row_baseline.gd): where the row this part sits in
## draws its text, from the part's top; below 0 (the default) the part
## centres its text on its own height. The HUD sets it for the count line.
var row_baseline: float = -1.0:
	set(value):
		if is_equal_approx(row_baseline, value):
			return
		row_baseline = value
		queue_redraw()

var _used: int = 0
var _best: int = 0
var _most: int = 0
var _has_par: bool = false
var _beaten: bool = false
var _reserve_fresh: bool = false
var _form: int = FORM_FULL


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## The chip's counts: `used` the count so far, `best` the solution's, `most`
## the largest count the level can show (its whole stock; it sets the
## reserved width). The first argument is no longer drawn: the count's word
## is "Used" on every level. `won`: the try is over and won.
func set_par(_unused_label: String, used: int, best: int, most: int = 0, won: bool = false) -> void:
	_used = maxi(0, used)
	_best = maxi(0, best)
	_beaten = won and ParCount.beaten(_used, _best)
	if _reserve_fresh:
		_reserve_fresh = false
		_most = 0
	_most = maxi(_most, maxi(maxi(most, _used), _best))
	_has_par = true
	_refresh()


## A new level: the next set_par() sets the reserved width again (SIZE).
func reset_reserve() -> void:
	_reserve_fresh = true


## The count shown now (tests).
func used() -> int:
	return _used


## The solution's count shown now (tests).
func best() -> int:
	return _best


## The text drawn in the form shown now ("" before set_par()).
func shown_text() -> String:
	if _has_par and _beaten:
		return ParCount.beaten_text(_used)
	return form_text(_form, _used, _best) if _has_par else ""


## The text of `form` with the counts `used` and `best`.
func form_text(form: int, used_count: int, best_count: int) -> String:
	if form == FORM_SHORT:
		return I18n.t("%d · best %d") % [used_count, best_count]
	return ParCount.chip_text(used_count, best_count)


## The form shown (FORM_*).
func form() -> int:
	return _form


## Shows `form` (FORM_*).
func set_form(new_form: int) -> void:
	new_form = clampi(new_form, FORM_FULL, FORM_SHORT)
	if new_form == _form:
		return
	_form = new_form
	update_minimum_size()
	queue_redraw()


## The reserved width of `of_form` in the wanted type (0 before set_par()).
func width_for(of_form: int) -> float:
	return _width_at(of_form, _font_px())


## The type `of_form` has in a row `width` wide: the wanted one, or the
## largest under it whose reserved text fits, never under UiStyle.MIN_TEXT_PX.
func px_in(of_form: int, width: float) -> int:
	var px: int = _font_px()
	while px > UiStyle.MIN_TEXT_PX and _width_at(of_form, px) > width + 0.5:
		px -= 1
	return px


## The type the text is drawn in now: the one that fits the width the HUD
## gave the chip.
func drawn_px() -> int:
	return px_in(_form, custom_minimum_size.x if custom_minimum_size.x > 0.0 else INF)


## Re-reads font scale, colours and the language.
func apply_theme() -> void:
	_refresh()


## What the chip can be in a row at most `max_width` wide, best first: in
## full, shortened, then shortened in an ever smaller type (FORMS), each as
## {&"form", &"size"}. Never empty: the last one is in the smallest type,
## however narrow the row.
func choices(max_width: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wanted: int = _font_px()
	for each: int in FORMS:
		for px: int in range(wanted, (UiStyle.MIN_TEXT_PX if each == FORM_SHORT else wanted) - 1, -1):
			if _width_at(each, px) <= max_width + 0.5 or (each == FORM_SHORT and px == UiStyle.MIN_TEXT_PX):
				out.append({&"form": each, &"size": Vector2(_width_at(each, px), _line_height(px))})
	return out


## The size `of_form` (-1: the form shown) needs in a row at most `max_width`
## wide (the HUD's header lines).
func strip_size(max_width: float, of_form: int = -1) -> Vector2:
	if not _has_par:
		return Vector2.ZERO
	var asked: int = _form if of_form < 0 else clampi(of_form, FORM_FULL, FORM_SHORT)
	var px: int = px_in(asked, max_width)
	return Vector2(_width_at(asked, px), _line_height(px))


func _get_minimum_size() -> Vector2:
	return strip_size(custom_minimum_size.x if custom_minimum_size.x > 0.0 else INF)


func _refresh() -> void:
	accessibility_name = ""
	if _has_par:
		accessibility_name = ParCount.beaten_spoken(_used) if _beaten else ParCount.spoken_text(_used, _best)
	tooltip_text = accessibility_name
	update_minimum_size()
	queue_redraw()


func _font_px() -> int:
	return ThemePalette.font_size(TEXT_PX)


func _face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _line_height(px: int) -> float:
	return ceilf(maxf(_face().get_height(px), float(px) * 1.4))


## The widest text of `of_form` the level can show (its largest count in both
## slots) in type `px`.
func _width_at(of_form: int, px: int) -> float:
	if not _has_par:
		return 0.0
	var text: String = form_text(clampi(of_form, FORM_FULL, FORM_SHORT), _most, _most)
	return ceilf(_face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0)


## The baseline of the text on a line of its own height (ROW BASELINE).
func own_baseline() -> float:
	return RowBaseline.centred(_line_height(drawn_px()), _face(), drawn_px())


## The baseline the text is drawn on (ROW BASELINE): the row's, or centred
## on the chip's own height.
func text_baseline() -> float:
	return RowBaseline.resolve(row_baseline, size.y, _face(), drawn_px())


## What the chip draws now, in its own pixels: its words on their one line.
## The chip itself is as high as its row and as wide as the level's largest
## count needs. A frame round the count goes round this
## (TutorialPlayer.shown_rect()).
func drawn_rect() -> Rect2:
	if not _has_par:
		return Rect2()
	var face: Font = _face()
	var px: int = drawn_px()
	var words: float = minf(ceilf(face.get_string_size(shown_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x), size.x)
	var above: float = face.get_ascent(px)
	return Rect2(size.x - words if is_layout_rtl() else 0.0, text_baseline() - above, words, above + face.get_descent(px))


func _draw() -> void:
	if not _has_par:
		return
	var face: Font = _face()
	var px: int = drawn_px()
	var text: String = shown_text()
	var text_w: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var baseline: float = text_baseline()
	var x: float = size.x - text_w if is_layout_rtl() else 0.0
	draw_string(face, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ThemePalette.text())
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
