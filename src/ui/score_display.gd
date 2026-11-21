extends HFlowContainer
## Score, combo multiplier and star progress, in two blocks side by side:
##   ScoreColumn   "Score 3,279" and under it, smaller, the ComboLine with the
##                 combo multiplier ("x5 combo") and the last gain ("+4175")
##   Stars         the three stars with their score marks under them
## The ComboLine keeps its height while it is empty, so the display has the
## same height whether a combo is shown or not: the HUD below it never jumps
## during a replay. The two blocks wrap onto two rows only when a large font
## scale makes them wider than the HUD panel.
##
##     const ScoreDisplay := preload("res://src/ui/score_display.gd")
##     score_display.set_thresholds(level.star_2, level.star_3)
##     score_display.set_score(session.score)
##     score_display.set_multiplier(result.multiplier)
##
## The three stars fill as the score passes the level's 2-star and 3-star
## thresholds (the first star is earned by completing the level, so it shows
## as an outline until then). Under each star its mark is written small:
## "win" for the first, then the 2-star and 3-star scores ("1,900"), so the
## player sees during play what each star needs (right to left, Hebrew, the
## stars run from the right and sit at the left edge). A star that is earned
## and its mark light in light.solus (Dark Stage Phase 2), the others are
## stage.muted outlines; the filled star shape tells them apart without
## colour. The score, the combo line and the marks are JetBrains Mono
## readouts.
## The labels use UiStyle type variations (LABEL_NUMERIC_LARGE for the
## score, LABEL_READOUT_ACCENT / LABEL_READOUT_GOOD for the combo line), so
## they need the UiStyle Theme above them (the HUD sets it).
## COMPACT (`compact`, set by the HUD's compact layout): the score is a
## LABEL_NUMERIC readout (16 px) instead of LABEL_NUMERIC_LARGE.
## STRIP (the HUD's portrait info strip): strip_size(max_width) is the size
## the display needs in a row at most `max_width` wide. Its width is that of
## the widest score the level can show (stable_width()), so the strip does
## not move while the score counts up.
## Focusable; accessibility_name reads the score, the description the
## three marks (star_marks_text()). Every text is in the active language
## (I18n, spec 15.22).

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")

## How long the score takes to count up to a new value.
const COUNT_SECONDS: float = 0.6
## Base font size of the star marks under the stars.
const MARK_FONT: int = 11

var _score: int = 0
var _shown: float = 0.0
var _count_from: float = 0.0
var _count_left: float = 0.0
var _multiplier: int = 1
var _star_2: int = 0
var _star_3: int = 0
var _won: bool = false
var _gain_text: String = ""

var _score_label: Label = null
var _combo_line: HBoxContainer = null
var _multiplier_label: Label = null
var _gain_label: Label = null
var _stars: Control = null
## The compact form (see the header).
var compact: bool = false:
	set(value):
		compact = value
		if _score_label != null:
			_score_label.theme_type_variation = UiStyle.LABEL_NUMERIC if compact else UiStyle.LABEL_NUMERIC_LARGE


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"h_separation", 10)
	add_theme_constant_override(&"v_separation", 2)
	set_process(false)


func _ready() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ScoreColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 0)
	add_child(column)
	_score_label = Label.new()
	_score_label.text = I18n.t("Score %s") % "0"
	_score_label.name = "ScoreLabel"
	_score_label.theme_type_variation = UiStyle.LABEL_NUMERIC if compact else UiStyle.LABEL_NUMERIC_LARGE
	column.add_child(_score_label)
	_combo_line = HBoxContainer.new()
	_combo_line.name = "ComboLine"
	_combo_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_line.add_theme_constant_override(&"separation", 8)
	column.add_child(_combo_line)
	_multiplier_label = Label.new()
	_multiplier_label.name = "MultiplierLabel"
	_multiplier_label.theme_type_variation = UiStyle.LABEL_READOUT_ACCENT
	_combo_line.add_child(_multiplier_label)
	_gain_label = Label.new()
	_gain_label.name = "GainLabel"
	_gain_label.theme_type_variation = UiStyle.LABEL_READOUT_GOOD
	_combo_line.add_child(_gain_label)
	_stars = Control.new()
	_stars.name = "Stars"
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	add_child(_stars)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	apply_theme()
	_refresh()


## Shows `value`. With `animate` the number counts up (not with reduced motion).
func set_score(value: int, animate: bool = false) -> void:
	_score = value
	if animate and not ThemePalette.reduced_motion() and is_inside_tree() and not is_equal_approx(_shown, float(value)):
		_count_from = _shown
		_count_left = COUNT_SECONDS
		set_process(true)
	else:
		_shown = float(value)
		_count_left = 0.0
		set_process(false)
	_refresh()


## Shows the combo multiplier of the current turn ("x3 combo"); 1 hides it.
func set_multiplier(value: int) -> void:
	_multiplier = maxi(1, value)
	_refresh()


## Short text next to the score, e.g. "+130" after a turn ("" hides it).
func set_gain_text(text: String) -> void:
	_gain_text = text
	_refresh()


## Score needed for 2 and 3 stars.
func set_thresholds(star_2: int, star_3: int) -> void:
	_star_2 = star_2
	_star_3 = star_3
	_refresh()


## Marks the level as won (fills the first star).
func set_won(won: bool) -> void:
	_won = won
	_refresh()


## The marks written under the three stars: ["win", "1,900", "2,650"].
func star_marks() -> PackedStringArray:
	return PackedStringArray([I18n.t("win"), I18n.group_digits(_star_2), I18n.group_digits(_star_3)])


## The marks as a sentence: "1 star for completing the level, 2 stars at
## 1900 points, 3 stars at 2650 points."
func star_marks_text() -> String:
	return I18n.t("1 star for completing the level, 2 stars at %s, 3 stars at %s.") % [
		I18n.tn("%d point", "%d points", _star_2) % _star_2, I18n.tn("%d point", "%d points", _star_3) % _star_3]


## The score being shown (the target of the count-up).
func get_score() -> int:
	return _score


## Re-reads font scale and colours.
func apply_theme() -> void:
	if _stars == null:
		return
	_stars.custom_minimum_size = _stars_size()
	# The combo line is one line tall even while it is empty.
	_combo_line.custom_minimum_size = Vector2(0.0, UiStyle.font_for(&"numeric.small").get_height(UiStyle.type_px(&"numeric.small")))
	_stars.queue_redraw()


## Width of the score column for the widest score this level shows: digits
## for at least 9,999 (or twice the 3-star score), the longest combo line.
## Stable while the score counts.
func stable_width() -> float:
	if _score_label == null:
		return 0.0
	var widest: int = maxi(9999, _star_3 * 2)
	var face: Font = _score_label.get_theme_font(&"font")
	var px: int = _score_label.get_theme_font_size(&"font_size")
	var score_w: float = face.get_string_size(I18n.t("Score %s") % I18n.group_digits(widest), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var line_face: Font = _multiplier_label.get_theme_font(&"font")
	var line_px: int = _multiplier_label.get_theme_font_size(&"font_size")
	var combo_w: float = line_face.get_string_size(I18n.t("x%d combo") % 99, HORIZONTAL_ALIGNMENT_LEFT, -1.0, line_px).x \
		+ float(_combo_line.get_theme_constant(&"separation")) \
		+ line_face.get_string_size("+%s" % I18n.group_digits(widest), HORIZONTAL_ALIGNMENT_LEFT, -1.0, line_px).x
	return ceilf(maxf(score_w, combo_w))


## Size the display needs in a row at most `max_width` wide (STRIP in the
## header): the score column beside the stars, or the stars under it.
func strip_size(max_width: float) -> Vector2:
	if _stars == null:
		return Vector2.ZERO
	var column: Control = _score_label.get_parent() as Control
	var column_h: float = column.get_combined_minimum_size().y
	var stars: Vector2 = _stars_size()
	var gap: float = float(get_theme_constant(&"h_separation"))
	var one_line: float = stable_width() + gap + stars.x
	if one_line <= max_width + 0.5:
		return Vector2(one_line, maxf(column_h, stars.y))
	return Vector2(max_width, column_h + float(get_theme_constant(&"v_separation")) + stars.y)


## Size of the stars with their marks: three slots, each as wide as its star
## or its mark, whichever is wider.
func _stars_size() -> Vector2:
	var star: float = float(ThemePalette.font_size(20))
	var face: Font = _mark_face()
	var mark_px: int = ThemePalette.font_size(MARK_FONT)
	var width: float = 0.0
	for slot: float in _slot_widths():
		width += slot
	return Vector2(width, star * 1.1 + face.get_height(mark_px))


func _slot_widths() -> Array[float]:
	var star: float = float(ThemePalette.font_size(20))
	var face: Font = _mark_face()
	var mark_px: int = ThemePalette.font_size(MARK_FONT)
	var widths: Array[float] = []
	for mark: String in star_marks():
		widths.append(maxf(star * 1.1, face.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1.0, mark_px).x + 8.0))
	return widths


func _process(delta: float) -> void:
	_count_left = maxf(0.0, _count_left - delta)
	var t: float = 1.0 - _count_left / COUNT_SECONDS
	_shown = lerpf(_count_from, float(_score), t)
	if _count_left <= 0.0:
		_shown = float(_score)
		set_process(false)
	_refresh()


func _refresh() -> void:
	if _score_label == null:
		return
	_score_label.text = I18n.t("Score %s") % I18n.group_digits(roundi(_shown))
	_multiplier_label.text = I18n.t("x%d combo") % _multiplier if _multiplier > 1 else ""
	_multiplier_label.visible = _multiplier > 1
	_gain_label.text = _gain_text
	_gain_label.visible = not _gain_text.is_empty()
	_stars.queue_redraw()
	var text: String = I18n.t("Score %d.") % _score
	if _multiplier > 1:
		text = I18n.t("Score %d. Combo multiplier %d.") % [_score, _multiplier]
	accessibility_name = text
	accessibility_description = star_marks_text()
	tooltip_text = I18n.t("Stars: %s") % star_marks_text()
	if not _stars_size().is_equal_approx(_stars.custom_minimum_size):
		_stars.custom_minimum_size = _stars_size()


func _draw_stars() -> void:
	var area: Vector2 = _stars.size
	var star: float = float(ThemePalette.font_size(20))
	var radius: float = star * 0.5
	if radius < 3.0:
		return
	var face: Font = _mark_face()
	var mark_px: int = ThemePalette.font_size(MARK_FONT)
	# Dark Stage Phase 2: an earned star and its mark light in light.solus;
	# the others are stage.muted outlines.
	var gold: Color = UiStyle.color(&"light.solus")
	var dim: Color = UiStyle.color(&"stage.muted")
	# Star 1 fills when the level is won; stars 2 and 3 fill as soon as the
	# score passes their thresholds.
	var passed: Array[bool] = [_won, _star_2 > 0 and _score >= _star_2, _star_3 > 0 and _score >= _star_3]
	var marks: PackedStringArray = star_marks()
	var widths: Array[float] = _slot_widths()
	var total_width: float = 0.0
	for slot: float in widths:
		total_width += slot
	# Right-aligned in the space the flow container gives. Right to left
	# (Hebrew) they are left-aligned and run leftwards: the first star,
	# "win", is on the right.
	var rtl: bool = _stars.is_layout_rtl()
	var x: float = maxf(0.0, area.x - total_width)
	var mark_baseline: float = star * 1.1 + face.get_ascent(mark_px)
	for i: int in 3:
		if rtl:
			x = minf(total_width, area.x)
			for k: int in i + 1:
				x -= widths[k]
		var center: Vector2 = Vector2(x + widths[i] * 0.5, star * 0.55)
		var points: PackedVector2Array = PackedVector2Array()
		for k: int in 10:
			var angle: float = -PI * 0.5 + TAU * float(k) / 10.0
			var reach: float = radius if k % 2 == 0 else radius * 0.45
			points.append(center + Vector2(cos(angle), sin(angle)) * reach)
		var closed: PackedVector2Array = points.duplicate()
		closed.append(points[0])
		if passed[i]:
			_stars.draw_colored_polygon(points, gold)
			_stars.draw_polyline(closed, UiStyle.color(&"text.primary"), 1.5, true)
		else:
			_stars.draw_polyline(closed, dim, 1.5, true)
		_stars.draw_string(face, Vector2(x, mark_baseline), marks[i], HORIZONTAL_ALIGNMENT_CENTER, widths[i], mark_px,
			gold if passed[i] else dim)
		x += widths[i]


## The face of the star marks: JetBrains Mono (they are numbers).
static func _mark_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _draw() -> void:
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
