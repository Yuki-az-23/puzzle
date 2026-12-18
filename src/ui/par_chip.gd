extends Control
## The par chip of the HUD's count line (spec 15.38, design
## docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md Part E,
## "Par chip"; node "ParChip", HudReveal shows it from level 14; on a level whose stars count
## pieces, only once the level has been won, Task 4.1 / 5.3):
##
##     Kin 2 · best 1        operators used / the stored solution's count
##
## Display only: on score levels stars stay score-based. The counts come from the board
## (GameBoard: ParCount.used_so_far() over its wave peaks, and
## ParCount.of_solution()); the texts from ParCount.
##
##     const ParChip := preload("res://src/ui/par_chip.gd")
##     chip.set_par(ParCount.label_for(level), used, best, level.total_stock())
##     chip.reset_reserve()                       # a new level
##
## SIZE. One line, mono at 12 px (ThemePalette.font_size(TEXT_PX)), like the
## Observers readout. Its width is reserved per level and only grows: the
## text with the level's whole stock as the count, so a placement never
## moves the count line. reset_reserve() (the HUD calls it for a new level)
## starts again.
##
## GIVE-WAY (controller ruling, Task 24). The chip never adds a header
## line: it takes room the count line's other parts leave, in three forms,
## the longest that fits (the HUD picks it, Hud._fit_par_chip()); where the
## other parts fill one whole line, the HUD puts it away at that size
## (hidden; Hud.par_chip_put_away()):
##
##     FORM_FULL     "Kin 2 · best 1"
##     FORM_COUNTS   "2 · best 1"
##     FORM_SHORT    "2/1"            (numbers only; no catalog key)
##
## It sits before the stars and score, which close the line (never
## before the wave readout). set_form() sets
## the form; width_for(form) is that form's reserved width.
## The accessible name and the tooltip stay the full sentence in every form.
##
## BASELINE. In a row taller than one line the text is drawn on the row's
## baseline (row_baseline, set by the HUD: the score's), not on the middle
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

## GIVE-WAY: the three forms, longest first.
const FORM_FULL: int = 0
const FORM_COUNTS: int = 1
const FORM_SHORT: int = 2
const FORMS: Array[int] = [FORM_FULL, FORM_COUNTS, FORM_SHORT]

## ROW BASELINE (src/ui/row_baseline.gd): where the row this part sits in
## draws its text, from the part's top; below 0 (the default) the part
## centres its text on its own height. The HUD sets it for the count line.
var row_baseline: float = -1.0:
	set(value):
		if is_equal_approx(row_baseline, value):
			return
		row_baseline = value
		queue_redraw()

var _label: String = ""
var _used: int = 0
var _best: int = 0
var _most: int = 0
var _has_par: bool = false
var _reserve_w: Array[float] = [0.0, 0.0, 0.0]
var _reserve_fresh: bool = false
var _form: int = FORM_FULL


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


## The chip's counts: `label` the first word (ParCount.label_for()), `used`
## the count so far, `best` the solution's, `most` the largest count the
## level can show (its whole stock; it sets the reserved width).
func set_par(label: String, used: int, best: int, most: int = 0) -> void:
	_label = label
	_used = maxi(0, used)
	_best = maxi(0, best)
	_most = maxi(maxi(most, _used), _best)
	_has_par = true
	if _reserve_fresh:
		_reserve_fresh = false
		_reserve_w = [0.0, 0.0, 0.0] as Array[float]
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
	return form_text(_form, _used, _best) if _has_par else ""


## The text of `form` with the counts `used` and `best`.
func form_text(form: int, used_count: int, best_count: int) -> String:
	match form:
		FORM_COUNTS:
			return I18n.t("%d · best %d") % [used_count, best_count]
		FORM_SHORT:
			return "%d/%d" % [used_count, best_count]
	return I18n.t("%s %d · best %d") % [_label, used_count, best_count]


## GIVE-WAY: the form shown (FORM_*).
func form() -> int:
	return _form


## GIVE-WAY: shows `form` (FORM_*); its reserved width is the minimum width.
func set_form(new_form: int) -> void:
	new_form = clampi(new_form, FORM_FULL, FORM_SHORT)
	if new_form == _form:
		return
	_form = new_form
	update_minimum_size()
	queue_redraw()


## GIVE-WAY: the reserved width of `form` (0 before set_par()).
func width_for(of_form: int) -> float:
	if not _has_par:
		return 0.0
	return _reserve_w[clampi(of_form, FORM_FULL, FORM_SHORT)]


## Re-reads font scale, colours and the language.
func apply_theme() -> void:
	_refresh()


## The size the chip needs in a line at most `max_width` wide (the HUD's
## header lines): the reserved width of the form shown, on one line.
func strip_size(max_width: float) -> Vector2:
	if not _has_par:
		return Vector2.ZERO
	var size_now: Vector2 = _get_minimum_size()
	return Vector2(minf(size_now.x, max_width), size_now.y)


func _get_minimum_size() -> Vector2:
	if not _has_par:
		return Vector2.ZERO
	return Vector2(_reserve_w[_form], _line_height())


func _refresh() -> void:
	accessibility_name = ParCount.spoken_text(_used, _best) if _has_par else ""
	tooltip_text = accessibility_name
	for each: int in FORMS:
		_reserve_w[each] = maxf(_reserve_w[each], _widest(each))
	update_minimum_size()
	queue_redraw()


func _font_px() -> int:
	return ThemePalette.font_size(TEXT_PX)


func _face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _line_height() -> float:
	return ceilf(maxf(_face().get_height(_font_px()), float(_font_px()) * 1.4))


## The widest text of `form` the level can show: its largest count in
## both slots.
func _widest(of_form: int) -> float:
	if not _has_par:
		return 0.0
	var text: String = form_text(of_form, _most, _most)
	return ceilf(_face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _font_px()).x + 2.0)


## The baseline the text is drawn on (ROW BASELINE): the row's, or centred
## on the chip's own height.
func text_baseline() -> float:
	return RowBaseline.resolve(row_baseline, size.y, _face(), _font_px())


func _draw() -> void:
	if not _has_par:
		return
	var face: Font = _face()
	var px: int = _font_px()
	var text: String = shown_text()
	var text_w: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var baseline: float = text_baseline()
	var x: float = size.x - text_w if is_layout_rtl() else 0.0
	draw_string(face, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ThemePalette.text())
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
