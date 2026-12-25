extends Container
## Score, its last gain and star progress, on two lines (spec 15.34, the
## count line, design B.3; the marks since the mobile audit design
## 2026-12-22, E6, faults 51 and 76):
##
##     ★ ★ ★  Score 3,279  +4,175      the stars ("Stars"), the score
##                                     ("ScoreLabel"), its last gain
##     ★★ 940   ★★★ 1,400              what two and three stars ask
##                                     ("StarMarks")
##
## The gain ("+4,175", GainLabel) shows for GAIN_SECONDS after a change. Its
## slot is reserved (as wide as the widest gain the level can show), so
## nothing moves when it appears or leaves. It appears at once and
## leaves after GAIN_SECONDS: with motion it fades out over GAIN_FADE (alpha
## only, never its place), under reduced motion it just goes. There is no
## combo line any more: the combo's name is in the spoken announcement and
## the banner, and the multiplier only in the accessible name.
##
## PLACES. places(max_width) (it depends on the level, the font scale and
## the width only, never on the score) says where each part stands in a row
## at most `max_width` wide, in the first of three forms that fits: the gain
## beside the score; the gain at the end of the marks' line (a phone's side
## column); the gain in the marks' place, which wait while it shows (SWAP:
## five-digit scores in a side column). Where the stars and the score, or the
## marks, are wider than the row themselves, the type gives way, never under
## UiStyle.MIN_TEXT_PX. Right to left everything is mirrored.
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
## The three stars fill from the leading side (stars_lit()): two as the score
## passes the level's 2-star mark, all three at the 3-star mark; a level won
## under both lights one (completing it earns the first star, and the tooltip
## and the description say so). The
## marks under them say what the others ask, as the thing itself: two small
## stars and their score, three small stars and theirs ("1,900",
## I18n.group_digits()). They are written in stage.ink, the help sentence's
## ink, at 12 px or more; a mark that is reached lights in light.solus with
## its star. The filled star shape tells an earned star without colour. The
## score, the gain and the marks are JetBrains Mono readouts.
## The labels use UiStyle type variations (LABEL_NUMERIC_LARGE for the
## score, LABEL_READOUT_GOOD for the gain), so they need the UiStyle Theme
## above them (the HUD sets it).
## COMPACT (`compact`, set by the HUD's compact layout): the score is a
## LABEL_NUMERIC readout (16 px) instead of LABEL_NUMERIC_LARGE.
## STRIP (the HUD's header lines): strip_size(max_width) is the size the
## display needs in a row at most `max_width` wide (PLACES), with room for the
## widest score and gain the level can show, so the line does not move while
## the score counts up.
## Focusable; accessibility_name reads the score (and the multiplier while
## it is above 1), the description what each star needs (star_marks_text()).
## Every text is in the active language (I18n, spec 15.22).

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")

## How long the score takes to count up to a new value.
const COUNT_SECONDS: float = 0.6
## Base font size of the marks under the stars.
const MARK_FONT: int = 12
## Against the score's type: the stars' width, the distance between two of
## them (of a star), and the largest marks and gain.
const STAR_SHARE: float = 1.25
const STAR_PITCH: float = 1.1
const MARK_SHARE: float = 0.8
const GAIN_SHARE: float = 0.85
## The small stars of a mark, of the marks' type; the gap to their score and
## between the two marks.
const SMALL_STAR: float = 0.75
const MARK_GAP: float = 3.0
const MARKS_GAP: float = 12.0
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
var _marks: Control = null
## The places drawn now (PLACES, not mirrored).
var _plan: Dictionary = {}
## The compact form (see the header).
var compact: bool = false:
	set(value):
		if compact == value:
			return
		compact = value
		if _score_label != null:
			apply_theme()


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	set_process(false)


func _ready() -> void:
	_stars = Control.new()
	_stars.name = "Stars"
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	add_child(_stars)
	_score_label = Label.new()
	_score_label.text = I18n.t("Score %s") % "0"
	_score_label.name = "ScoreLabel"
	_score_label.theme_type_variation = UiStyle.LABEL_NUMERIC
	add_child(_score_label)
	_marks = Control.new()
	_marks.name = "StarMarks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_gain_label = Label.new()
	_gain_label.name = "GainLabel"
	_gain_label.theme_type_variation = UiStyle.LABEL_READOUT_GOOD
	_gain_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# A sign before a number stays before it, also in Hebrew.
	_gain_label.text_direction = Control.TEXT_DIRECTION_LTR
	add_child(_gain_label)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	apply_theme()
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_place_parts()
	elif what == NOTIFICATION_LAYOUT_DIRECTION_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_sort()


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
	apply_theme()


## Marks the level as won (at least one star is filled).
func set_won(won: bool) -> void:
	_won = won
	_refresh()


## The scores written under the stars, after two and three small stars:
## ["1,900", "2,650"].
func star_marks() -> PackedStringArray:
	return PackedStringArray([I18n.group_digits(_star_2), I18n.group_digits(_star_3)])


## The colour of a mark, reached or not.
static func mark_color(reached: bool) -> Color:
	return UiStyle.color(&"light.solus" if reached else &"stage.ink")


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
	update_minimum_size()
	queue_sort()
	_stars.queue_redraw()
	_marks.queue_redraw()


## ROW BASELINE (src/ui/row_baseline.gd): the baseline of the score's text
## from the display's top (-1 before the display is built). The HUD gives it
## to the count line's other parts, so "NEXT WAVE 1 of 3", "0/1", "Used 0 ·
## best 3" and "Score 0" stand on one line.
func text_baseline() -> float:
	if _score_label == null:
		return -1.0
	var plan: Dictionary = places(_width_now())
	return (plan[&"score"] as Rect2).position.y + _score_face().get_ascent(int(plan[&"px"]))


## The widest score this level shows: at least 9,999, or twice the 3-star
## score.
func _widest_score() -> int:
	return maxi(9999, _star_3 * 2)


## PLACES (in the header) in a row at most `max_width` wide: &"form"
## (FORM_*), the sizes &"px" (score), &"mark_px" and &"gain_px", &"star" (a
## star's width), the Rect2s &"stars", &"score", &"marks" and &"gain" from
## the leading edge, and &"size".
func places(max_width: float) -> Dictionary:
	var px: int = UiStyle.type_px(&"numeric" if compact else &"numeric.large")
	var plan: Dictionary = _places_at(px, max_width)
	while px > UiStyle.MIN_TEXT_PX and (plan[&"size"] as Vector2).x > max_width + 0.5:
		px -= 1
		plan = _places_at(px, max_width)
	return plan


## The gain beside the score, at the end of the marks' line, or in the
## marks' place (SWAP).
const FORM_LINE: int = 0
const FORM_UNDER: int = 1
const FORM_SWAP: int = 2


func _places_at(px: int, max_width: float) -> Dictionary:
	var mark_px: int = mini(UiStyle.text_px(MARK_FONT), maxi(UiStyle.MIN_TEXT_PX, roundi(float(px) * MARK_SHARE)))
	var gain_px: int = mini(UiStyle.type_px(&"numeric.small"), maxi(UiStyle.MIN_TEXT_PX, roundi(float(px) * GAIN_SHARE)))
	var star: float = roundf(float(px) * STAR_SHARE)
	var stars: Vector2 = Vector2(ceilf(star * (1.0 + 2.0 * STAR_PITCH)), star)
	var face: Font = _score_face()
	var score: Vector2 = Vector2(_text_width(face, I18n.t("Score %s") % I18n.group_digits(_widest_score()), px), ceilf(face.get_height(px)))
	var gain_face: Font = _gain_label.get_theme_font(&"font")
	var gain: Vector2 = _gain_size(gain_face, gain_px)
	var marks: Vector2 = Vector2(_marks_width(mark_px), ceilf(_mark_face().get_height(mark_px)))
	var line: float = maxf(stars.y, score.y)
	var first: float = stars.x + roundf(float(px) * 0.5) + score.x
	var form: int = FORM_LINE
	var width: float = maxf(first + float(GAIN_GAP) + gain.x, marks.x)
	if width > max_width + 0.5:
		# On the marks' line the gain is no larger than they are.
		form = FORM_UNDER
		gain_px = mini(gain_px, mark_px)
		gain = _gain_size(gain_face, gain_px)
		width = maxf(first, marks.x + float(GAIN_GAP) + gain.x)
	if width > max_width + 0.5:
		form = FORM_SWAP
		width = maxf(first, maxf(marks.x, gain.x))
	var score_at: Rect2 = Rect2(first - score.x, floorf((line - score.y) * 0.5), score.x, score.y)
	var gain_at: Vector2 = Vector2(0.0, line + floorf((marks.y - gain.y) * 0.5))
	if form == FORM_LINE:
		# On the score's baseline.
		gain_at = Vector2(first + float(GAIN_GAP), score_at.position.y + roundf(face.get_ascent(px) - gain_face.get_ascent(gain_px)))
	elif form == FORM_UNDER:
		gain_at.x = width - gain.x
	return {
		&"form": form, &"px": px, &"mark_px": mark_px, &"gain_px": gain_px, &"star": star,
		&"stars": Rect2(Vector2(0.0, floorf((line - stars.y) * 0.5)), stars),
		&"score": score_at,
		&"marks": Rect2(Vector2(0.0, line), marks),
		&"gain": Rect2(gain_at, gain),
		&"size": Vector2(ceilf(width), line + marks.y),
	}


## The gain's reserved slot: its widest text this level ("+19,998").
func _gain_size(face: Font, px: int) -> Vector2:
	return Vector2(_text_width(face, gain_text_for(_widest_score()), px) + 2.0, ceilf(face.get_height(px)))


## Size the display needs in a row at most `max_width` wide (STRIP in the
## header).
func strip_size(max_width: float) -> Vector2:
	if _stars == null:
		return Vector2.ZERO
	return places(max_width)[&"size"]


## Where the stars' and the score's line ends: under it stand the marks.
func first_line(max_width: float) -> float:
	return 0.0 if _stars == null else (places(max_width)[&"marks"] as Rect2).position.y


## TRAILING ROOM: the width a display `width` wide keeps free at its
## trailing end for a longer score and the gain, beyond the level's 3-star
## score ("Score 680") and the marks. A row that centres its ink (the HUD's
## stacked count line) moves by half of it. It depends on the level and the
## font only, never on the score, so nothing moves while the score counts.
func trailing_room(width: float) -> float:
	if _score_label == null:
		return 0.0
	var plan: Dictionary = places(width)
	var slot: Rect2 = plan[&"score"]
	var typical: float = _text_width(_score_face(), I18n.t("Score %s") % I18n.group_digits(maxi(0, _star_3)), int(plan[&"px"]))
	var ink: float = maxf(slot.position.x + minf(typical, slot.size.x), (plan[&"marks"] as Rect2).end.x)
	return maxf(0.0, (plan[&"size"] as Vector2).x - ink)


## The width the parts are placed for: the display's own, or the one the HUD
## set before it is laid out.
func _width_now() -> float:
	if size.x > 1.0:
		return size.x
	return custom_minimum_size.x if custom_minimum_size.x > 1.0 else 100000.0


func _get_minimum_size() -> Vector2:
	if _stars == null:
		return Vector2.ZERO
	return Vector2(0.0, (places(_width_now())[&"size"] as Vector2).y)


## Puts the parts in their places, mirrored right to left.
func _place_parts() -> void:
	if _stars == null:
		return
	_plan = places(_width_now())
	_set_px(_score_label, int(_plan[&"px"]))
	_set_px(_gain_label, int(_plan[&"gain_px"]))
	for entry: Array in [[_stars, &"stars"], [_score_label, &"score"], [_marks, &"marks"], [_gain_label, &"gain"]]:
		var place: Rect2 = _plan[entry[1]]
		if is_layout_rtl():
			place.position.x = size.x - place.end.x
		fit_child_in_rect(entry[0] as Control, place)
	_show_gain()
	_stars.queue_redraw()
	_marks.queue_redraw()


static func _set_px(label: Label, px: int) -> void:
	if label.get_theme_font_size(&"font_size") != px:
		label.add_theme_font_size_override(&"font_size", px)
		# The engine asks for the least size before the label knows its new
		# type, and keeps the old answer.
		label.update_minimum_size()


## The width of the two marks: two small stars and their score, three and
## theirs.
func _marks_width(mark_px: int) -> float:
	var width: float = MARKS_GAP * _mark_scale(mark_px)
	var texts: PackedStringArray = star_marks()
	for i: int in texts.size():
		width += _mark_width(texts[i], i + 2, mark_px)
	return ceilf(width)


func _mark_width(text: String, stars: int, mark_px: int) -> float:
	return _small_stars_width(stars, mark_px) + MARK_GAP * _mark_scale(mark_px) + _text_width(_mark_face(), text, mark_px)


static func _small_stars_width(stars: int, mark_px: int) -> float:
	return roundf(float(mark_px) * SMALL_STAR) * (1.0 + float(stars - 1))


static func _mark_scale(mark_px: int) -> float:
	return float(mark_px) / float(UiStyle.MIN_TEXT_PX)


func _score_face() -> Font:
	return _score_label.get_theme_font(&"font")


static func _text_width(face: Font, text: String, px: int) -> float:
	return ceilf(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)


func _process(delta: float) -> void:
	step(delta)


func _refresh() -> void:
	if _score_label == null:
		return
	_score_label.text = I18n.t("Score %s") % I18n.group_digits(roundi(_shown))
	# The gain's slot stays (PLACES); only its text and alpha change, so
	# nothing moves.
	_gain_label.text = _gain_text
	_show_gain()
	_stars.queue_redraw()
	_marks.queue_redraw()
	var text: String = I18n.t("Score %d.") % _score
	if _multiplier > 1:
		text = I18n.t("Score %d. Combo multiplier %d.") % [_score, _multiplier]
	accessibility_name = text
	accessibility_description = star_marks_text()
	tooltip_text = I18n.t("Stars: %s") % star_marks_text()


## The gain's opacity; in the swap form the marks wait while it shows.
func _show_gain() -> void:
	_gain_label.modulate.a = gain_alpha()
	var swapped: bool = int(_plan.get(&"form", FORM_LINE)) == FORM_SWAP
	_marks.modulate.a = 1.0 - gain_alpha() if swapped else 1.0


## A five-pointed star, `width` wide, as a closed outline.
static func _star_points(center: Vector2, width: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for k: int in 11:
		var angle: float = -PI * 0.5 + TAU * float(k % 10) / 10.0
		var reach: float = width * 0.5 if k % 2 == 0 else width * 0.225
		points.append(center + Vector2(cos(angle), sin(angle)) * reach)
	return points


## How many of the three stars are filled, counted from the leading one: what
## `score` reaches of the level's marks (0: it has none), at least one once
## the level is `won`.
static func stars_lit(score: int, star_2: int, star_3: int, won: bool) -> int:
	if star_3 > 0 and score >= star_3:
		return 3
	if star_2 > 0 and score >= star_2:
		return 2
	return 1 if won else 0


## Whether star `count` (1-3) is filled; so is the mark that asks for it.
func _earned(count: int) -> bool:
	return count <= stars_lit(_score, _star_2, _star_3, _won)


func _draw_stars() -> void:
	if _plan.is_empty():
		return
	var star: float = _plan[&"star"]
	# The three stars are one mesh, so one draw call.
	var mesh: LineMesh = LineMesh.new()
	for i: int in 3:
		var x: float = star * (0.5 + STAR_PITCH * float(i))
		if _stars.is_layout_rtl():
			x = _stars.size.x - x
		var middle: Vector2 = Vector2(x, star * 0.55)
		var closed: PackedVector2Array = _star_points(middle, star)
		if _earned(i + 1):
			_fill_star(mesh, middle, closed, UiStyle.color(&"light.solus"))
			mesh.soft_line(closed, UiStyle.color(&"text.primary"), 1.5)
		else:
			mesh.soft_line(closed, UiStyle.color(&"stage.ink"), 1.5)
	mesh.draw(_stars)


## A star's inside as triangles round its `middle` (a star is not convex).
static func _fill_star(mesh: LineMesh, middle: Vector2, closed: PackedVector2Array, color: Color) -> void:
	for k: int in closed.size() - 1:
		mesh.shape(PackedVector2Array([middle, closed[k], closed[k + 1]]), color)


func _draw_marks() -> void:
	if _plan.is_empty():
		return
	var face: Font = _mark_face()
	var px: int = _plan[&"mark_px"]
	var side: float = roundf(float(px) * SMALL_STAR)
	var baseline: float = face.get_ascent(px)
	# The small stars stand on the digits' middle; all of them are one mesh.
	var middle: float = baseline - float(px) * 0.36
	var mesh: LineMesh = LineMesh.new()
	var rtl: bool = _marks.is_layout_rtl()
	var x: float = 0.0
	var texts: PackedStringArray = star_marks()
	for i: int in texts.size():
		var tint: Color = mark_color(_earned(i + 2))
		for k: int in i + 2:
			var at: float = x + side * (0.5 + float(k))
			var centre: Vector2 = Vector2(_marks.size.x - at if rtl else at, middle)
			_fill_star(mesh, centre, _star_points(centre, side), tint)
		var text_w: float = _text_width(face, texts[i], px)
		var text_x: float = x + _small_stars_width(i + 2, px) + MARK_GAP * _mark_scale(px)
		_marks.draw_string(face, Vector2(_marks.size.x - text_x - text_w if rtl else text_x, baseline), texts[i], HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, tint)
		x += _mark_width(texts[i], i + 2, px) + MARKS_GAP * _mark_scale(px)
	mesh.draw(_marks)


## The face of the star marks: JetBrains Mono (they are numbers).
static func _mark_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _draw() -> void:
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
