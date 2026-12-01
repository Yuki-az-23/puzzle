extends Control
## The entropy gauge (spec 6.1): a CHAOS bar growing from the left and an
## ORDER bar growing from the right that meet at the current chaos value, with
## the Equilibrium zone as a green band, the Overlord / Basis thresholds as
## ticks, and numeric labels. Hidden by the HUD on levels without entropy.
##
##     const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
##     gauge.balance_hints = true      # the HUD's gauge; off in the tutorial
##     gauge.configure(session.entropy)
##     gauge.set_chaos(chaos)          # the replayed value
##     gauge.set_predicted(turn.chaos_after)  # while planning; clear_predicted()
##
## Focusable; accessibility_name is kept as
## "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70."
## The description and the tooltip name the two ends that lose the level
## ("Overlord at 95 and above, Basis at 5 and below."); the bars themselves
## carry no names, only the ticks.
##
## BALANCE HINTS (spec 15.13; only with `balance_hints`, which also makes the
## gauge taller: room for the diamond, and the advice row when it does not
## fit on the zone legend's line):
## - the PREDICTED chaos after the planned pulse is a hollow diamond above
##   the bars (the current value is a line with a solid arrow head: the two
##   differ in shape, not only colour) and "next n%" beside the zone legend;
## - the advice: a left arrow + "more order" when the predicted (or, with
##   no prediction, the current) chaos is above the zone, a right arrow +
##   "more chaos" below it (the marker moves right as chaos rises), and an
##   "=" sign + "in balance" inside it. It sits centred on the legend line,
##   between "zone 30-70" and "next n%", when all three fit the width (the
##   HUD at font scale 1.0), else on a row of its own (advice_inline());
## - accessibility_description carries the prediction and the advice;
## - the screen reader hears (GameEvents.announce) when the current value
##   leaves or re-enters the zone and when the prediction moves across it,
##   with the way to push. Each is said once the value has settled for
##   ANNOUNCE_SETTLE_SEC, so a replay sweeping through the zone or a run of
##   edits is not read out step by step. configure() starts silently.
## Every text is in the active language (I18n, spec 15.22); the names
## (Equilibrium, Basis, Overlord) come from Names and stay as they are.
##
## THIN (spec 15.25; the clean board's gauge, spec 15.34 draft): `thin =
## true` draws one row HEIGHT px tall at font scale 1.0, BoardLayout's
## GAUGE_H, growing with the font scale as the plan's row does: "45%" in the chaos colour, then a single bar (chaos fill from
## the left over the order track) with the band, the two ticks, the
## prediction diamond above it and the current value's arrow head under it,
## and at the end the advice pictogram alone (its words are in the
## description and the tooltip). On a board WORDS_MIN_WIDTH px wide or more
## the words BASIS / EQUILIBRIUM / OVERLORD (Names) take the row's top and
## the bar its bottom (words_shown()). readout_text() is what a tap on touch
## writes into the help sentence; step() drives the gauge's own clock. The accessible texts, the announcements
## and the settling are the same as in the full form. drawn_marks() tells
## what the last draw put on screen (both forms), for tests.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const I18n := preload("res://src/systems/i18n.gd")

## Gauge speed in chaos points per second while animating.
const ANIMATION_SPEED: float = 45.0
## Seconds a value must stay put before its zone change is announced.
const ANNOUNCE_SETTLE_SEC: float = 0.6
## Extra space above the bars with balance hints, for the prediction diamond.
const PREDICTION_GAP: float = 8.0
## Height of each bar and the gap between them; compact sizes after them.
const BAR: float = 13.0
const BAR_GAP: float = 4.0
const COMPACT_BAR: float = 10.0
const COMPACT_BAR_GAP: float = 3.0
## The thin form's row height at font scale 1.0 (BoardLayout.GAUGE_H) and
## its bar's thickness.
const HEIGHT: float = 18.0
const THIN_BAR: float = 7.0
## The board width from which the three words (Basis, Equilibrium, Overlord)
## are drawn in the row (words_shown()).
const WORDS_MIN_WIDTH: float = 360.0
## The bar's thickness and the tick overhang while the words are shown (the
## words take the row's top, the bar the bottom).
const WORDS_BAR: float = 5.0

var equilibrium_min: float = GameTypes.DEFAULT_EQUILIBRIUM_MIN
var equilibrium_max: float = GameTypes.DEFAULT_EQUILIBRIUM_MAX
var overload_threshold: float = GameTypes.DEFAULT_OVERLOAD_THRESHOLD
var stagnation_threshold: float = GameTypes.DEFAULT_STAGNATION_THRESHOLD

## Shows the predicted value, the advice row and announces zone changes.
var balance_hints: bool = false:
	set(value):
		balance_hints = value
		apply_theme()
		_update_accessibility()

var _target: float = GameTypes.DEFAULT_CHAOS_START
var _shown: float = GameTypes.DEFAULT_CHAOS_START
var _predicted: float = NAN

# Announcements: the push direction (EntropyMood.PUSH_*) last spoken for the
# current and the predicted value, and the countdowns until the next check.
var _spoken_current: int = EntropyMood.PUSH_NONE
var _spoken_predicted: int = EntropyMood.PUSH_NONE
var _settle_current: float = -1.0
var _settle_predicted: float = -1.0
## advice_inline() as of the last layout.
var _inline_laid_out: bool = false
## What the last _draw() put on screen (drawn_marks()).
var _marks: Dictionary = {}
## The portrait form (THIN in the header).
var thin: bool = false:
	set(value):
		if thin != value:
			thin = value
			apply_theme()

## The compact form (set by the HUD's compact layout): thinner bars
## (COMPACT_BAR px, COMPACT_BAR_GAP apart), the same labels, ticks and marks.
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			apply_theme()


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		tapped.emit()


func _ready() -> void:
	apply_theme()
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_update_accessibility()


## Copies the thresholds and the current chaos from a level's EntropyManager
## (no animation, no announcement, no prediction).
func configure(entropy: EntropyManager) -> void:
	if entropy == null:
		return
	equilibrium_min = entropy.equilibrium_min
	equilibrium_max = entropy.equilibrium_max
	overload_threshold = entropy.overload_threshold
	stagnation_threshold = entropy.stagnation_threshold
	_predicted = NAN
	# A level that starts outside the zone says so (once settled); one that
	# starts inside says nothing.
	_spoken_current = EntropyMood.PUSH_NONE
	_spoken_predicted = EntropyMood.PUSH_NONE
	_settle_predicted = -1.0
	set_chaos(entropy.chaos, false)


## Shows `value` (0-100). With `animate` the bars glide there, unless reduced
## motion is on.
func set_chaos(value: float, animate: bool = true) -> void:
	if is_nan(value):
		return
	_target = clampf(value, GameTypes.CHAOS_MIN, GameTypes.CHAOS_MAX)
	if not animate or ThemePalette.reduced_motion() or not is_inside_tree():
		_shown = _target
	if balance_hints:
		_settle_current = ANNOUNCE_SETTLE_SEC
	_update_processing()
	_update_accessibility()
	queue_redraw()


## The chaos value the gauge is heading to.
func get_chaos() -> float:
	return _target


## The value on screen now (differs from get_chaos() while it glides).
func get_shown() -> float:
	return _shown


## Shows where the planned pulse would leave chaos (0-100). NaN clears it.
func set_predicted(value: float) -> void:
	var cleaned: float = NAN if is_nan(value) else clampf(value, GameTypes.CHAOS_MIN, GameTypes.CHAOS_MAX)
	if is_same_value(cleaned, _predicted):
		return
	_predicted = cleaned
	if balance_hints and not is_nan(cleaned):
		_settle_predicted = ANNOUNCE_SETTLE_SEC
	_update_processing()
	_update_accessibility()
	queue_redraw()


## Removes the predicted marker (during a replay, or with nothing to show).
func clear_predicted() -> void:
	set_predicted(NAN)
	_settle_predicted = -1.0


## The predicted chaos, or NaN when there is none.
func get_predicted() -> float:
	return _predicted


## True when the shown value is inside the Equilibrium zone.
func in_equilibrium() -> bool:
	return _target >= equilibrium_min and _target <= equilibrium_max


## Which way the player should push chaos now (EntropyMood.PUSH_*), judged
## on the prediction when there is one, else on the current value.
func advice() -> int:
	var value: float = _target if is_nan(_predicted) else _predicted
	return EntropyMood.push(value, equilibrium_min, equilibrium_max)


## "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70."
func describe() -> String:
	return I18n.t("Chaos %d percent, Order %d percent. %s zone %d to %d.") % [
		roundi(_target), roundi(GameTypes.CHAOS_MAX - _target), Names.EQUILIBRIUM, roundi(equilibrium_min), roundi(equilibrium_max),
	]


## The advice in words: "More order needed.", "More chaos needed.", "In
## balance." (the arrow row says the same with a shape).
static func advice_text(direction: int) -> String:
	match direction:
		EntropyMood.PUSH_ORDER:
			return I18n.t("More order needed.")
		EntropyMood.PUSH_CHAOS:
			return I18n.t("More chaos needed.")
	return I18n.t("In balance.")


## True when a board `width` px wide has room for the three words.
static func words_shown(width: float) -> bool:
	return width >= WORDS_MIN_WIDTH


## The touch readout the HUD writes into the help sentence: "Chaos 45% ·
## next 52% · More order needed." `direction` is an EntropyMood.PUSH_* value
## (advice()); the last part is advice_text(), the one advice vocabulary.
static func readout_text(chaos: int, next: int, direction: int) -> String:
	return I18n.t("Chaos %d%% · next %d%% · %s") % [chaos, next, advice_text(direction)]


## The readout of the gauge as it stands now (readout_text()); the next value
## is the prediction, or the current value when there is none.
func readout() -> String:
	var next: float = _target if is_nan(_predicted) else _predicted
	return readout_text(roundi(_target), roundi(next), advice())


## A tap or click on the gauge (the HUD writes readout() into the help
## sentence on touch).
signal tapped

## Re-reads font scale and colours.
func apply_theme() -> void:
	if thin:
		custom_minimum_size = Vector2(120.0, maxf(HEIGHT, float(ThemePalette.font_size(12)) * 1.5))
		queue_redraw()
		return
	var label_size: int = ThemePalette.font_size(14)
	var small: int = ThemePalette.font_size(12)
	var height: float = float(label_size) + float(small) * 1.4 + 52.0 + (_bars_height() - (BAR * 2.0 + BAR_GAP))
	if balance_hints:
		height += PREDICTION_GAP
		if not advice_inline():
			height += float(small) * 1.5 + 6.0
	custom_minimum_size = Vector2(200.0, height)
	queue_redraw()


## The two bars with the gap between them.
func _bars_height() -> float:
	return COMPACT_BAR * 2.0 + COMPACT_BAR_GAP if compact else BAR * 2.0 + BAR_GAP


## True when the advice fits on the zone legend's line at the current width
## (the widest advice and the widest "next" value are measured, so the
## height does not change with the value).
func advice_inline() -> bool:
	if thin or not balance_hints or size.x < 20.0:
		return false
	var face: Font = ThemePalette.font()
	var small: int = ThemePalette.font_size(12)
	var legend_w: float = face.get_string_size(_legend_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x
	var next_w: float = face.get_string_size(I18n.t("next %d%%") % 100, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x
	var advice_w: float = _advice_width(advice_words(EntropyMood.PUSH_ORDER), small)
	# The advice is centred: each side needs room for the wider neighbour.
	return advice_w + 2.0 * (maxf(legend_w, next_w) + 10.0) <= size.x


## The zone legend under the bars: "zone 30-70".
func _legend_text() -> String:
	return I18n.t("zone %d-%d") % [roundi(equilibrium_min), roundi(equilibrium_max)]


## The words of the advice row (public: tests and the readout read them): "more order", "more chaos", "in balance".
static func advice_words(direction: int) -> String:
	if direction == EntropyMood.PUSH_ORDER:
		return I18n.t("more order")
	if direction == EntropyMood.PUSH_CHAOS:
		return I18n.t("more chaos")
	return I18n.t("in balance")


func _advice_width(words: String, font_size: int) -> float:
	var icon: float = float(font_size)
	return icon * 1.6 + 6.0 + ThemePalette.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and balance_hints:
		var inline: bool = advice_inline()
		if inline != _inline_laid_out:
			_inline_laid_out = inline
			apply_theme()


func is_same_value(a: float, b: float) -> bool:
	if is_nan(a) or is_nan(b):
		return is_nan(a) and is_nan(b)
	return is_equal_approx(a, b)


func _process(delta: float) -> void:
	step(delta)


## Advances the gauge's own clock by `delta` seconds (the glide and the
## announcement settling); _process() calls it, a test calls it directly.
func step(delta: float) -> void:
	if not is_equal_approx(_shown, _target):
		_shown = move_toward(_shown, _target, ANIMATION_SPEED * delta * maxf(1.0, absf(_target - _shown) / 10.0))
		if is_equal_approx(_shown, _target):
			_shown = _target
		queue_redraw()
	if _settle_current >= 0.0:
		_settle_current -= delta
		if _settle_current < 0.0:
			_announce_current()
	if _settle_predicted >= 0.0:
		_settle_predicted -= delta
		if _settle_predicted < 0.0:
			_announce_predicted()
	_update_processing()


func _update_processing() -> void:
	var animating: bool = not is_equal_approx(_shown, _target)
	var waiting: bool = balance_hints and (_settle_current >= 0.0 or _settle_predicted >= 0.0)
	set_process(animating or waiting)


func _announce_current() -> void:
	var direction: int = EntropyMood.push(_target, equilibrium_min, equilibrium_max)
	if direction == _spoken_current:
		return
	_spoken_current = direction
	var text: String = ""
	match direction:
		EntropyMood.PUSH_ORDER:
			text = I18n.t("Chaos %d percent, above the %s zone. More order needed.") % [roundi(_target), Names.EQUILIBRIUM]
		EntropyMood.PUSH_CHAOS:
			text = I18n.t("Chaos %d percent, below the %s zone. More chaos needed.") % [roundi(_target), Names.EQUILIBRIUM]
		_:
			text = I18n.t("Chaos %d percent, back inside the %s zone.") % [roundi(_target), Names.EQUILIBRIUM]
	_say(text)


func _announce_predicted() -> void:
	if is_nan(_predicted):
		return
	var direction: int = EntropyMood.push(_predicted, equilibrium_min, equilibrium_max)
	if direction == _spoken_predicted:
		return
	_spoken_predicted = direction
	var text: String = ""
	match direction:
		EntropyMood.PUSH_ORDER:
			text = I18n.t("After this pulse chaos would be %d percent, above the %s zone. More order needed.") % [roundi(_predicted), Names.EQUILIBRIUM]
		EntropyMood.PUSH_CHAOS:
			text = I18n.t("After this pulse chaos would be %d percent, below the %s zone. More chaos needed.") % [roundi(_predicted), Names.EQUILIBRIUM]
		_:
			text = I18n.t("After this pulse chaos would be %d percent, inside the %s zone.") % [roundi(_predicted), Names.EQUILIBRIUM]
	_say(text)


func _say(text: String) -> void:
	# A hidden gauge (a level without entropy) says nothing.
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var events: Node = get_tree().root.get_node_or_null(^"GameEvents")
	if events != null and events.has_signal(&"announce"):
		events.emit_signal(&"announce", text)


func _update_accessibility() -> void:
	var state: String = I18n.t("Inside the %s zone.") % Names.EQUILIBRIUM if in_equilibrium() else I18n.t("Outside the %s zone.") % Names.EQUILIBRIUM
	accessibility_name = describe()
	var description: String = state
	if balance_hints:
		if not is_nan(_predicted):
			description += " " + I18n.t("After this pulse: chaos %d percent.") % roundi(_predicted)
		description += " " + advice_text(advice())
	var ends: String = Names.gauge_ends(roundi(overload_threshold), roundi(stagnation_threshold))
	accessibility_description = "%s %s" % [description, ends]
	# The pointer reads the three names here: the bars have no room for them.
	tooltip_text = I18n.t("%s zone %d to %d. %s") % [Names.EQUILIBRIUM, roundi(equilibrium_min), roundi(equilibrium_max), ends]


## What the last draw showed: &"bar", &"marker", &"diamond" and &"words" (bools) and
## &"advice" (the EntropyMood.PUSH_* direction of the advice pictogram, or
## -99 when none was drawn). Empty before the first draw.
func drawn_marks() -> Dictionary:
	return _marks.duplicate()


func _draw() -> void:
	var width: float = size.x
	_marks = {}
	if width < 20.0:
		return
	if thin:
		_draw_thin()
		return
	var high_contrast: bool = ThemePalette.high_contrast()
	var label_size: int = ThemePalette.font_size(14)
	var face: Font = ThemePalette.font()
	var text_color: Color = ThemePalette.text()
	var chaos_color: Color = ThemePalette.chaos_color()
	var order_color: Color = ThemePalette.order_color()

	# Labels with numeric values.
	var baseline: float = face.get_ascent(label_size)
	var chaos_text: String = (I18n.t("Chaos %d%%") % roundi(_shown)).to_upper()
	var order_text: String = (I18n.t("Order %d%%") % roundi(GameTypes.CHAOS_MAX - _shown)).to_upper()
	draw_string(face, Vector2(0.0, baseline), chaos_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_size, chaos_color.lightened(0.25))
	draw_string(face, Vector2(0.0, baseline), order_text, HORIZONTAL_ALIGNMENT_RIGHT, width, label_size, order_color.lightened(0.3))

	# With hints, room above the bars for the prediction diamond, so it never
	# touches the CHAOS / ORDER labels (at 0 or 100 it sits under them).
	var top: float = float(label_size) + 8.0 + (PREDICTION_GAP if balance_hints else 0.0)
	var bar_height: float = COMPACT_BAR if compact else BAR
	var gap: float = COMPACT_BAR_GAP if compact else BAR_GAP
	var meet: float = width * _shown / GameTypes.CHAOS_MAX
	var chaos_rect: Rect2 = Rect2(0.0, top, width, bar_height)
	var order_rect: Rect2 = Rect2(0.0, top + bar_height + gap, width, bar_height)
	var track: Color = UiStyle.color(&"signal.off")
	draw_rect(chaos_rect, track, true)
	draw_rect(order_rect, track, true)

	# Equilibrium band behind both bars.
	var band_left: float = width * equilibrium_min / GameTypes.CHAOS_MAX
	var band_right: float = width * equilibrium_max / GameTypes.CHAOS_MAX
	var band: Rect2 = Rect2(band_left, top - 3.0, band_right - band_left, bar_height * 2.0 + gap + 6.0)
	var good: Color = ThemePalette.good()
	draw_rect(band, Color(good.r, good.g, good.b, 0.22), true)
	draw_rect(band, good, false, 2.0)

	# The two bars meet at the chaos value.
	if meet > 0.5:
		draw_rect(Rect2(0.0, top, meet, bar_height), chaos_color, true)
	if width - meet > 0.5:
		draw_rect(Rect2(meet, top + bar_height + gap, width - meet, bar_height), order_color, true)
	if high_contrast:
		draw_rect(chaos_rect, UiStyle.color(&"text.primary"), false, 2.0)
		draw_rect(order_rect, UiStyle.color(&"text.primary"), false, 2.0)

	# Threshold ticks: Overlord (red) and Basis (grey).
	var overload_x: float = width * overload_threshold / GameTypes.CHAOS_MAX
	var stasis_x: float = width * stagnation_threshold / GameTypes.CHAOS_MAX
	var tick_top: float = top - 4.0
	var tick_bottom: float = top + bar_height * 2.0 + gap + 4.0
	draw_line(Vector2(overload_x, tick_top), Vector2(overload_x, tick_bottom), ThemePalette.danger(), 3.0)
	draw_line(Vector2(stasis_x, tick_top), Vector2(stasis_x, tick_bottom), ThemePalette.muted().lightened(0.3), 3.0)

	# Predicted value: a hollow diamond above the bars and a dotted line down.
	var has_prediction: bool = balance_hints and not is_nan(_predicted)
	if has_prediction:
		var px: float = clampf(width * _predicted / GameTypes.CHAOS_MAX, 5.0, width - 5.0)
		var predicted_in: bool = _predicted >= equilibrium_min and _predicted <= equilibrium_max
		var predicted_color: Color = good.lightened(0.2) if predicted_in else text_color
		ThemePalette.draw_dotted_line(self, Vector2(px, tick_top), Vector2(px, tick_bottom), predicted_color, 1.5, 3.0, 3.0)
		_draw_diamond(Vector2(px, tick_top - 1.0), 5.5, predicted_color)
	_marks = {&"bar": true, &"marker": true, &"diamond": has_prediction, &"advice": -99}

	# Marker at the current value.
	var marker_color: Color = good if (_shown >= equilibrium_min and _shown <= equilibrium_max) else text_color
	draw_line(Vector2(meet, tick_top), Vector2(meet, tick_bottom), marker_color, 2.0)
	ThemePalette.draw_arrow_head(self, Vector2(meet, tick_bottom - 1.0), Vector2.UP, 8.0, 12.0, marker_color)

	# Zone legend (and, with hints, the predicted value beside it).
	var small: int = ThemePalette.font_size(12)
	var legend_y: float = tick_bottom + 9.0 + face.get_ascent(small)
	var legend: String = _legend_text()
	if not balance_hints:
		draw_string(face, Vector2(0.0, legend_y), legend, HORIZONTAL_ALIGNMENT_CENTER, width, small, good)
	else:
		var next_text: String = I18n.t("next %d%%") % roundi(_predicted) if has_prediction else ""
		var fitted: int = small
		while fitted > 8 and face.get_string_size(legend + "    " + next_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted).x > width:
			fitted -= 1
		draw_string(face, Vector2(0.0, legend_y), legend, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted, good)
		if has_prediction:
			draw_string(face, Vector2(0.0, legend_y), next_text, HORIZONTAL_ALIGNMENT_RIGHT, width, fitted, text_color)
		if advice_inline():
			var icon: float = float(small)
			_draw_advice(legend_y - (face.get_ascent(small) - face.get_descent(small)) * 0.5 - icon * 0.6, small)
		else:
			_draw_advice(legend_y + float(small) * 0.45 + 4.0, small)

	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


# The advice row: a pictogram (arrow left / arrow right / "=") and words.
func _draw_advice(row_top: float, font_size: int) -> void:
	var face: Font = ThemePalette.font()
	var direction: int = advice()
	var words: String = advice_words(direction)
	var tint: Color = ThemePalette.good()
	if direction == EntropyMood.PUSH_ORDER:
		tint = ThemePalette.order_color().lightened(0.35)
	elif direction == EntropyMood.PUSH_CHAOS:
		tint = ThemePalette.chaos_color().lightened(0.3)
	var icon: float = float(font_size)
	var text_width: float = face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var total: float = icon * 1.6 + 6.0 + text_width
	var left: float = maxf(0.0, (size.x - total) * 0.5)
	var mid_y: float = row_top + icon * 0.6
	_draw_advice_icon(left, mid_y, icon, direction, tint)
	var baseline: float = mid_y + (face.get_ascent(font_size) - face.get_descent(font_size)) * 0.5
	draw_string(face, Vector2(left + icon * 1.6 + 6.0, baseline), words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, tint)


## The advice pictogram, icon * 1.6 wide from `left`, centred on `mid_y`:
## an arrow left (more order), an arrow right (more chaos) or "=".
func _draw_advice_icon(left: float, mid_y: float, icon: float, direction: int, tint: Color) -> void:
	var shaft_from: Vector2 = Vector2(left, mid_y)
	var shaft_to: Vector2 = Vector2(left + icon * 1.6, mid_y)
	var line_width: float = maxf(2.0, icon * 0.14)
	if direction == EntropyMood.PUSH_ORDER:
		draw_line(shaft_from + Vector2(icon * 0.5, 0.0), shaft_to, tint, line_width)
		ThemePalette.draw_arrow_head(self, shaft_from, Vector2.LEFT, icon * 0.6, icon * 0.8, tint)
	elif direction == EntropyMood.PUSH_CHAOS:
		draw_line(shaft_from, shaft_to - Vector2(icon * 0.5, 0.0), tint, line_width)
		ThemePalette.draw_arrow_head(self, shaft_to, Vector2.RIGHT, icon * 0.6, icon * 0.8, tint)
	else:
		var bar: float = icon * 0.18
		draw_line(shaft_from + Vector2(icon * 0.2, -bar), shaft_to - Vector2(icon * 0.2, bar), tint, line_width)
		draw_line(shaft_from + Vector2(icon * 0.2, bar), shaft_to - Vector2(icon * 0.2, -bar), tint, line_width)
	_marks[&"advice"] = direction


## The thin form (THIN in the header): "45%", the bar, the advice pictogram.
func _draw_thin() -> void:
	var width: float = size.x
	var height: float = size.y
	var face: Font = ThemePalette.font()
	var small: int = ThemePalette.font_size(12)
	var mid: float = height * 0.5
	var chaos_color: Color = ThemePalette.chaos_color()
	var order_color: Color = ThemePalette.order_color()
	var text_color: Color = ThemePalette.text()
	var good: Color = ThemePalette.good()

	# The chaos number, in a slot as wide as "100%" so the bar never moves.
	var number_w: float = face.get_string_size(I18n.t_noted("%d%% (a percentage)") % 100, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x
	var baseline: float = mid + (face.get_ascent(small) - face.get_descent(small)) * 0.5
	draw_string(face, Vector2(0.0, baseline), I18n.t_noted("%d%% (a percentage)") % roundi(_shown), HORIZONTAL_ALIGNMENT_LEFT, -1.0, small, chaos_color.lightened(0.25))
	var icon: float = float(small)
	var icon_w: float = icon * 1.6 if balance_hints else 0.0
	var left: float = number_w + 8.0
	var right: float = width - (icon_w + 8.0 if balance_hints else 4.0)
	var bar_w: float = maxf(right - left, 10.0)

	# One bar: order track, chaos fill from the left up to the value.
	var words: bool = words_shown(width)
	var bar_h: float = WORDS_BAR if words else THIN_BAR
	var top: float = height - bar_h - 4.0 if words else mid - bar_h * 0.5 + 1.0
	var bar: Rect2 = Rect2(left, top, bar_w, bar_h)
	var meet: float = left + bar_w * _shown / GameTypes.CHAOS_MAX
	draw_rect(bar, order_color.darkened(0.25), true)
	if meet - left > 0.5:
		draw_rect(Rect2(left, top, meet - left, bar_h), chaos_color, true)
	if ThemePalette.high_contrast():
		draw_rect(bar, UiStyle.color(&"text.primary"), false, 2.0)
	var band_left: float = left + bar_w * equilibrium_min / GameTypes.CHAOS_MAX
	var band_right: float = left + bar_w * equilibrium_max / GameTypes.CHAOS_MAX
	var band: Rect2 = Rect2(band_left, top - 2.0, band_right - band_left, bar_h + 4.0)
	draw_rect(band, Color(good.r, good.g, good.b, 0.22), true)
	draw_rect(band, good, false, 2.0)
	var tick_top: float = top - 3.0
	var tick_bottom: float = top + bar_h + 3.0
	for end: Array in [[overload_threshold, ThemePalette.danger()], [stagnation_threshold, ThemePalette.muted().lightened(0.3)]]:
		var x: float = left + bar_w * float(end[0]) / GameTypes.CHAOS_MAX
		draw_line(Vector2(x, tick_top), Vector2(x, tick_bottom), end[1] as Color, 2.0)

	# The three words over the bar, from Names, when the board is wide enough.
	if words:
		var word_color: Color = ThemePalette.muted().lightened(0.2)
		var word_base: float = face.get_ascent(small) - 1.0
		var basis: String = Names.BASIS.to_upper()
		var overlord: String = Names.OVERLORD.to_upper()
		var zone: String = Names.EQUILIBRIUM.to_upper()
		draw_string(face, Vector2(left, word_base), basis, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small, word_color)
		draw_string(face, Vector2(left, word_base), overlord, HORIZONTAL_ALIGNMENT_RIGHT, bar_w, small, word_color)
		var zone_w: float = face.get_string_size(zone, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x
		draw_string(face, Vector2((band_left + band_right - zone_w) * 0.5, word_base), zone, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small, good.lightened(0.2))

	# The prediction: a hollow diamond above the bar.
	var has_prediction: bool = balance_hints and not is_nan(_predicted)
	if has_prediction:
		var px: float = left + bar_w * _predicted / GameTypes.CHAOS_MAX
		var predicted_in: bool = _predicted >= equilibrium_min and _predicted <= equilibrium_max
		var radius: float = clampf(tick_top * 0.5, 3.0, 4.5)
		_draw_diamond(Vector2(px, tick_top - radius + 1.0), radius, good.lightened(0.2) if predicted_in else text_color)

	# The current value: a line through the bar and an arrow head under it.
	var marker_color: Color = good if (_shown >= equilibrium_min and _shown <= equilibrium_max) else text_color
	draw_line(Vector2(meet, tick_top), Vector2(meet, tick_bottom), marker_color, 2.0)
	ThemePalette.draw_arrow_head(self, Vector2(meet, tick_bottom - 1.0), Vector2.UP, 6.0, minf(8.0, height - tick_bottom + 1.0), marker_color)
	_marks = {&"bar": true, &"marker": true, &"diamond": has_prediction, &"advice": -99, &"words": words}

	if balance_hints:
		var direction: int = advice()
		var tint: Color = good
		if direction == EntropyMood.PUSH_ORDER:
			tint = order_color.lightened(0.35)
		elif direction == EntropyMood.PUSH_CHAOS:
			tint = chaos_color.lightened(0.3)
		_draw_advice_icon(width - icon_w, mid, icon, direction, tint)

	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


func _draw_diamond(center: Vector2, radius: float, tint: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius), center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius), center + Vector2(-radius, 0.0), center + Vector2(0.0, -radius),
	])
	draw_polyline(points, Color(UiStyle.color(&"bg.base"), 0.6), 4.0)
	draw_polyline(points, tint, 2.0)
