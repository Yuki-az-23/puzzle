extends HFlowContainer
## Score, its last gain and star progress, in two blocks side by side (spec
## 15.34, the count line, design B.3), the stars first (owner 2026-12-02:
## the score's reserved room is then at the count line's trailing end):
##   Stars         the three stars with their score marks under them
##   ScoreRow      "Score 3,279" and beside it, smaller, the last gain
##                 ("+4,175", GainLabel) for GAIN_SECONDS after a change
## The gain's slot is reserved (as wide as the widest gain the level can
## show), so nothing moves when it appears or leaves. It appears at once and
## leaves after GAIN_SECONDS: with motion it fades out over GAIN_FADE (alpha
## only, never its place), under reduced motion it just goes. There is no
## combo line any more: the combo's name is in the spoken announcement and
## the banner, and the multiplier only in the accessible name. The two blocks
## wrap onto two rows only when a large font scale makes them wider than the
## line.
##
##     const ScoreDisplay := preload("res://src/ui/score_display.gd")
##     score_display.set_thresholds(level.star_2, level.star_3)
##     score_display.set_score(session.score)
##     score_display.set_multiplier(result.multiplier)   # spoken only
##     score_display.set_gain(4175)                       # "+4,175" for 1.5 s
##     score_display.clear_gain()
##
## TIME. _process(delta) calls step(delta), which drives the count-up and
## the gain's clock; a test calls set_process(false) and step() itself.
##
## The three stars fill as the score passes the level's 2-star and 3-star
## thresholds (the first star is earned by completing the level, so it shows
## as an outline until then). Under each star its mark is written small:
## "win" for the first, then the 2-star and 3-star scores ("1,900",
## I18n.group_digits()), so the player sees during play what each star
## needs (right to left, Hebrew, the stars run from the right and sit at the
## left edge). EQUAL PITCH: the three stars stand the same distance apart
## (_star_pitch(), star_centres()), whatever the width of each mark, and
## each mark is centred under its star. A star that is earned and its mark light in light.solus (Dark
## Stage Phase 2), the others are stage.muted outlines; the filled star
## shape tells them apart without colour. The score, the gain and the marks
## are JetBrains Mono readouts.
## The labels use UiStyle type variations (LABEL_NUMERIC_LARGE for the
## score, LABEL_READOUT_GOOD for the gain), so they need the UiStyle Theme
## above them (the HUD sets it).
## COMPACT (`compact`, set by the HUD's compact layout): the score is a
## LABEL_NUMERIC readout (16 px) instead of LABEL_NUMERIC_LARGE.
## STRIP (the HUD's header lines): strip_size(max_width) is the size the
## display needs in a row at most `max_width` wide. Its width is that of the
## widest score and gain the level can show (stable_width()), so the line
## does not move while the score counts up.
## Focusable; accessibility_name reads the score (and the multiplier while
## it is above 1), the description the three marks (star_marks_text()).
## Every text is in the active language (I18n, spec 15.22).

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")

## How long the score takes to count up to a new value.
const COUNT_SECONDS: float = 0.6
## Base font size of the star marks under the stars.
const MARK_FONT: int = 11
## The least room between two neighbouring star marks.
const MARK_AIR: float = 6.0
## How long a gain stays beside the score.
const GAIN_SECONDS: float = 1.5
## With motion, the last part of GAIN_SECONDS in which the gain fades out.
const GAIN_FADE: float = 0.3
## Gap between the score and its gain.
const GAIN_GAP: int = 8

var _score: int = 0
var _shown: float = 0.0
var _count_from: float = 0.0
var _count_left: float = 0.0
var _multiplier: int = 1
var _star_2: int = 0
var _star_3: int = 0
var _won: bool = false
var _gain_text: String = ""
## Seconds the gain still shows (0: none).
var _gain_left: float = 0.0

var _score_label: Label = null
var _gain_label: Label = null
var _stars: Control = null
## GAIN UNDER (the HUD's upright rescue step gain_under): the gain is
## always under the score, so the display is only as wide as the wider of
## the two beside the stars (strip_size()). The HUD sets it before it
## measures and lays out the count line.
var gain_under: bool = false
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
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "ScoreRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"h_separation", GAIN_GAP)
	row.add_theme_constant_override(&"v_separation", 0)
	add_child(row)
	_score_label = Label.new()
	_score_label.text = I18n.t("Score %s") % "0"
	_score_label.name = "ScoreLabel"
	_score_label.theme_type_variation = UiStyle.LABEL_NUMERIC if compact else UiStyle.LABEL_NUMERIC_LARGE
	row.add_child(_score_label)
	_gain_label = Label.new()
	_gain_label.name = "GainLabel"
	_gain_label.theme_type_variation = UiStyle.LABEL_READOUT_GOOD
	_gain_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_gain_label)
	_stars = Control.new()
	_stars.name = "Stars"
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	add_child(_stars)
	# The stars first, then the score: the score's reserved room (a four-digit
	# score and the gain) is at the end, the count line's trailing end.
	move_child(_stars, 0)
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
	else:
		_shown = float(value)
		_count_left = 0.0
	_update_process()
	_refresh()


## The combo multiplier of the current turn: spoken in the accessible name
## while above 1 ("Score 120. Combo multiplier 3."), never drawn.
func set_multiplier(value: int) -> void:
	_multiplier = maxi(1, value)
	_refresh()


## Shows `points` beside the score ("+4,175", "-50") for GAIN_SECONDS; a
## new gain starts the time again. 0 shows nothing.
func set_gain(points: int) -> void:
	if points == 0:
		clear_gain()
		return
	_gain_text = gain_text_for(points)
	_gain_left = GAIN_SECONDS
	_update_process()
	_refresh()


## Takes the gain away at once.
func clear_gain() -> void:
	_gain_text = ""
	_gain_left = 0.0
	_update_process()
	_refresh()


## "+4,175" / "-50": a signed gain with grouped digits.
static func gain_text_for(points: int) -> String:
	return ("+%s" if points >= 0 else "-%s") % I18n.group_digits(absi(points))


## The gain shown now ("" when none).
func gain_text() -> String:
	return _gain_text


## The gain's opacity now (1 while it shows, fading with motion at the end).
func gain_alpha() -> float:
	if _gain_text.is_empty():
		return 0.0
	if ThemePalette.reduced_motion() or _gain_left >= GAIN_FADE:
		return 1.0
	return clampf(_gain_left / GAIN_FADE, 0.0, 1.0)


## TIME: advances the count-up and the gain's clock by `delta` seconds.
func step(delta: float) -> void:
	if _count_left > 0.0:
		_count_left = maxf(0.0, _count_left - delta)
		var t: float = 1.0 - _count_left / COUNT_SECONDS
		_shown = lerpf(_count_from, float(_score), t)
		if _count_left <= 0.0:
			_shown = float(_score)
	if _gain_left > 0.0:
		_gain_left = maxf(0.0, _gain_left - delta)
		if _gain_left <= 0.0:
			_gain_text = ""
	_update_process()
	_refresh()


func _update_process() -> void:
	set_process(_count_left > 0.0 or _gain_left > 0.0)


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
	_gain_label.custom_minimum_size = Vector2(_gain_width(), 0.0)
	_score_label.custom_minimum_size = Vector2(_score_width(), 0.0)
	_stars.queue_redraw()


## ROW BASELINE (src/ui/row_baseline.gd): the baseline of the score's text
## from the display's top, while the score row is on the display's first
## line (-1 before the display is built). The HUD gives it to the count
## line's other parts, so "NEXT WAVE 1 of 3", "0/1", "Kin 0 · best 3" and
## "Score 0" stand on one line.
func text_baseline() -> float:
	if _score_label == null:
		return -1.0
	var style: StyleBox = _score_label.get_theme_stylebox(&"normal")
	var top: float = style.get_margin(SIDE_TOP) if style != null else 0.0
	var face: Font = _score_label.get_theme_font(&"font")
	return top + face.get_ascent(_score_label.get_theme_font_size(&"font_size"))


## The widest score this level shows: at least 9,999, or twice the 3-star
## score.
func _widest_score() -> int:
	return maxi(9999, _star_3 * 2)


## Width of the score row for the widest score and gain this level shows.
## Stable while the score counts and a gain comes and goes.
func stable_width() -> float:
	if _score_label == null:
		return 0.0
	return ceilf(_score_width() + float(GAIN_GAP) + _gain_width())


## The score's reserved slot: its widest text this level ("Score 19,998").
func _score_width() -> float:
	if _score_label == null:
		return 0.0
	var face: Font = _score_label.get_theme_font(&"font")
	var px: int = _score_label.get_theme_font_size(&"font_size")
	return ceilf(face.get_string_size(I18n.t("Score %s") % I18n.group_digits(_widest_score()), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)


## The gain's reserved slot: its widest text this level ("+19,998").
func _gain_width() -> float:
	if _gain_label == null:
		return 0.0
	var face: Font = _gain_label.get_theme_font(&"font")
	var px: int = _gain_label.get_theme_font_size(&"font_size")
	return ceilf(face.get_string_size(gain_text_for(_widest_score()), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0)


## Size the display needs in a row at most `max_width` wide (STRIP in the
## header), the three forms this flow takes: the score with its gain beside
## the stars; in a row too narrow for that but wide enough for the stars
## beside the wider of the score and the gain, the gain under the score and
## both beside the stars (the score row is a flow of its own, so that is
## what the container does; measured as the taller "stars under the score"
## it left an empty row under the count line of a wide wing); else the
## stars under the score. With `gain_under` the gain is under the score at
## every width, and the score column is as wide as the wider of the two.
func strip_size(max_width: float) -> Vector2:
	if _stars == null:
		return Vector2.ZERO
	var column_h: float = maxf(_score_label.get_combined_minimum_size().y, _gain_label.get_combined_minimum_size().y)
	var column_w: float = stable_width()
	if gain_under:
		column_w = ceilf(maxf(_score_width(), _gain_width()))
	if gain_under or stable_width() > max_width + 0.5:
		column_h = _score_label.get_combined_minimum_size().y + _gain_label.get_combined_minimum_size().y
	var stars: Vector2 = _stars_size()
	var gap: float = float(get_theme_constant(&"h_separation"))
	var one_line: float = column_w + gap + stars.x
	if one_line <= max_width + 0.5:
		return Vector2(one_line, maxf(column_h, stars.y))
	var two_lines: float = _score_label.get_combined_minimum_size().y + _gain_label.get_combined_minimum_size().y
	if ceilf(maxf(_score_width(), _gain_width())) + gap + stars.x <= max_width + 0.5:
		return Vector2(max_width, maxf(two_lines, stars.y))
	return Vector2(max_width, column_h + float(get_theme_constant(&"v_separation")) + stars.y)


## TRAILING ROOM: the width a display `width` wide keeps free at its
## trailing end for a longer score and the gain, beyond the level's 3-star
## score ("Score 680"), while the gain is beside the score on the stars'
## line; 0 in the other forms. A row that centres its ink (the HUD's stacked
## count line) moves by half of it. It depends on the level and the font
## only, never on the score, so nothing moves while the score counts.
func trailing_room(width: float) -> float:
	if _score_label == null or _stars == null or gain_under:
		return 0.0
	var gap: float = float(get_theme_constant(&"h_separation"))
	if stable_width() + gap + _stars_size().x > width + 0.5:
		return 0.0
	var face: Font = _score_label.get_theme_font(&"font")
	var px: int = _score_label.get_theme_font_size(&"font_size")
	var typical: float = ceilf(face.get_string_size(I18n.t("Score %s") % I18n.group_digits(maxi(0, _star_3)), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	return maxf(0.0, stable_width() - minf(typical, _score_width()))


## Size of the stars with their marks (EQUAL PITCH): half the first slot,
## two pitches, half the last slot.
func _stars_size() -> Vector2:
	var star: float = float(ThemePalette.font_size(20))
	var face: Font = _mark_face()
	var mark_px: int = ThemePalette.font_size(MARK_FONT)
	var widths: Array[float] = _slot_widths()
	return Vector2(ceilf(widths[0] * 0.5 + 2.0 * _star_pitch() + widths[2] * 0.5), star * 1.1 + face.get_height(mark_px))


## What each star needs: its own width or its mark's (with MARK_AIR),
## whichever is wider.
func _slot_widths() -> Array[float]:
	var star: float = float(ThemePalette.font_size(20))
	var face: Font = _mark_face()
	var mark_px: int = ThemePalette.font_size(MARK_FONT)
	var widths: Array[float] = []
	for mark: String in star_marks():
		widths.append(maxf(star * 1.1, face.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1.0, mark_px).x + MARK_AIR))
	return widths


## EQUAL PITCH: the distance between two neighbouring stars, the same for
## both pairs (so the third star never stands apart): the smallest that
## keeps every mark, centred under its star, clear of its neighbour's.
func _star_pitch() -> float:
	var widths: Array[float] = _slot_widths()
	return maxf(widths[0] + widths[1], widths[1] + widths[2]) * 0.5


## EQUAL PITCH: the x of the three stars' centres in a Stars control
## `area_width` wide. Left to right the block ends on the control's right
## edge; right to left it starts on the left edge and runs leftwards (the
## first star, "win", on the right).
func star_centres(area_width: float, rtl: bool) -> Array[float]:
	var widths: Array[float] = _slot_widths()
	var pitch: float = _star_pitch()
	var total: float = widths[0] * 0.5 + 2.0 * pitch + widths[2] * 0.5
	var centres: Array[float] = []
	for i: int in 3:
		if rtl:
			centres.append(minf(total, area_width) - widths[0] * 0.5 - float(i) * pitch)
		else:
			centres.append(maxf(0.0, area_width - total) + widths[0] * 0.5 + float(i) * pitch)
	return centres


func _process(delta: float) -> void:
	step(delta)


func _refresh() -> void:
	if _score_label == null:
		return
	_score_label.text = I18n.t("Score %s") % I18n.group_digits(roundi(_shown))
	# The gain's slot stays (its reserved width); only its text and alpha
	# change, so nothing moves.
	_gain_label.text = _gain_text
	_gain_label.modulate.a = gain_alpha()
	var gain_w: float = _gain_width()
	if not is_equal_approx(_gain_label.custom_minimum_size.x, gain_w):
		_gain_label.custom_minimum_size = Vector2(gain_w, 0.0)
	var score_w: float = _score_width()
	if not is_equal_approx(_score_label.custom_minimum_size.x, score_w):
		_score_label.custom_minimum_size = Vector2(score_w, 0.0)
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
	# EQUAL PITCH: right-aligned in the space the flow container gives;
	# right to left (Hebrew) left-aligned and running leftwards.
	var centres: Array[float] = star_centres(area.x, _stars.is_layout_rtl())
	var mark_baseline: float = star * 1.1 + face.get_ascent(mark_px)
	for i: int in 3:
		var center: Vector2 = Vector2(centres[i], star * 0.55)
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
		_stars.draw_string(face, Vector2(centres[i] - widths[i] * 0.5, mark_baseline), marks[i], HORIZONTAL_ALIGNMENT_CENTER, widths[i], mark_px,
			gold if passed[i] else dim)


## The face of the star marks: JetBrains Mono (they are numbers).
static func _mark_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _draw() -> void:
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
