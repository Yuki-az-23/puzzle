extends HFlowContainer
## Score, combo multiplier and star progress. The parts wrap onto a second
## line when a large font scale makes them wider than the HUD panel.
##
##     const ScoreDisplay := preload("res://src/ui/score_display.gd")
##     score_display.set_thresholds(level.star_2, level.star_3)
##     score_display.set_score(session.score)
##     score_display.set_multiplier(result.multiplier)
##
## The three stars fill as the score passes the level's 2-star and 3-star
## thresholds (the first star is earned by completing the level, so it shows
## as an outline until then). Focusable; accessibility_name reads the score.

const ThemePalette := preload("res://src/ui/theme_palette.gd")

## How long the score takes to count up to a new value.
const COUNT_SECONDS: float = 0.6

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
var _multiplier_label: Label = null
var _gain_label: Label = null
var _stars: Control = null


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"h_separation", 10)
	add_theme_constant_override(&"v_separation", 2)
	set_process(false)


func _ready() -> void:
	_score_label = ThemePalette.make_label("Score 0", 20)
	_score_label.name = "ScoreLabel"
	add_child(_score_label)
	_multiplier_label = ThemePalette.make_label("", 18, ThemePalette.accent())
	_multiplier_label.name = "MultiplierLabel"
	add_child(_multiplier_label)
	_gain_label = ThemePalette.make_label("", 14, ThemePalette.good())
	_gain_label.name = "GainLabel"
	_gain_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_gain_label)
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


## The score being shown (the target of the count-up).
func get_score() -> int:
	return _score


## Re-reads font scale and colours.
func apply_theme() -> void:
	if _stars == null:
		return
	var star: float = float(ThemePalette.font_size(20))
	_stars.custom_minimum_size = Vector2(star * 3.3, star * 1.2)
	_stars.queue_redraw()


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
	_score_label.text = "Score %s" % _with_commas(roundi(_shown))
	_multiplier_label.text = "x%d combo" % _multiplier if _multiplier > 1 else ""
	_multiplier_label.visible = _multiplier > 1
	_gain_label.text = _gain_text
	_stars.queue_redraw()
	var text: String = "Score %d." % _score
	if _multiplier > 1:
		text += " Combo multiplier %d." % _multiplier
	accessibility_name = text
	accessibility_description = "2 stars at %d points, 3 stars at %d points." % [_star_2, _star_3]


func _draw_stars() -> void:
	var area: Vector2 = _stars.size
	var radius: float = minf(area.y * 0.46, area.x / 6.6)
	if radius < 3.0:
		return
	var gold: Color = Color("#fbbf24")
	var dim: Color = ThemePalette.text_dim()
	# Star 1 fills when the level is won; stars 2 and 3 fill as soon as the
	# score passes their thresholds.
	var passed: Array[bool] = [_won, _star_2 > 0 and _score >= _star_2, _star_3 > 0 and _score >= _star_3]
	for i: int in 3:
		var center: Vector2 = Vector2(radius * 1.1 + float(i) * radius * 2.2, area.y * 0.5)
		var points: PackedVector2Array = PackedVector2Array()
		for k: int in 10:
			var angle: float = -PI * 0.5 + TAU * float(k) / 10.0
			var reach: float = radius if k % 2 == 0 else radius * 0.45
			points.append(center + Vector2(cos(angle), sin(angle)) * reach)
		var closed: PackedVector2Array = points.duplicate()
		closed.append(points[0])
		if passed[i]:
			_stars.draw_colored_polygon(points, gold)
			_stars.draw_polyline(closed, Color.WHITE, 1.5, true)
		else:
			_stars.draw_polyline(closed, dim, 1.5, true)


func _draw() -> void:
	if has_focus():
		draw_rect(Rect2(Vector2(-3.0, -3.0), size + Vector2(6.0, 6.0)), ThemePalette.focus(), false, 2.0)


static func _with_commas(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	out = digits + out
	return ("-" if value < 0 else "") + out
