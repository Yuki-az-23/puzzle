extends Control
## The entropy gauge (spec 6.1, 15.13): ONE THERMOMETER, on the board and in
## the lesson alike (mobile audit design 2026-12-22, E4 and H7). A thin bar
## runs from cold on the left (blue: Basis) over the Equilibrium zone (green)
## to hot on the right (red: Overlord), with the three names over it. A filled
## dot is the chaos now, a hollow diamond the chaos after the planned pulse,
## and the numbers beside the bar say both (THE NUMBERS).
## Hidden by the HUD on levels without entropy.
##
##     const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
##     gauge.balance_hints = true      # the HUD's gauge; off in the lesson
##     gauge.configure(session.entropy)
##     gauge.size = gauge.strip_size(width)   # its least width, its height
##     gauge.size = gauge.tall_size(width)    # with THE NUMBERS' own row
##     gauge.set_running(chaos)        # a pulse in motion
##     gauge.set_chaos(chaos)          # where a wave ended
##     gauge.set_predicted(turn.chaos_after)  # while planning; clear_predicted()
##
## Focusable; accessibility_name is kept as
## "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70."
## The description and the tooltip name the two ends that lose the level
## ("Overlord at 95 and above, Basis at 5 and below.").
##
## BALANCE HINTS (spec 15.13; only with `balance_hints`): the predicted chaos
## (the diamond and the second number), and the words that go with it:
## - accessibility_description carries the prediction and the advice;
## - the screen reader hears (GameEvents.announce) when the current value
##   leaves or re-enters the zone and when the prediction moves across it,
##   with the way to push. Each is said once the value has settled for
##   ANNOUNCE_SETTLE_SEC, so a replay sweeping through the zone or a run of
##   edits is not read out step by step. configure() starts silently.
## Every text is in the active language (I18n, spec 15.22); the names
## (Equilibrium, Basis, Overlord) come from Names and stay as they are.
##
## THE ROW (spec 15.34; faults 91, 113, 144 and 171: a bare bar told nobody
## what it measures). The names are always written, at 12 px or more.
## thin_fit() picks the form for a width, strip_size() is the size the HUD and
## the lesson give the gauge, and thin_layout() places every part, so a test
## can measure it:
## - FORM_OVER, 24 px tall at type 12: the names over the bar's span
##   (Equilibrium centred over the band, kept between the other two), and
##   "Chaos" over THE NUMBERS before the bar.
## - FORM_ABOVE, a phone's side column, as tall: the same without the numbers,
##   whose room the bar takes. (With a number before a bar this short the
##   names stood over the number too, and it read "Basis 47%".) A tap on the
##   gauge says them (readout()), and so do its accessible texts.
## - FORM_UNDER, the same column where nothing else needs the height
##   (tall_size(); BoardLayout's &"gauge_tall"): a row more, under the bar:
##   "Chaos 50% -> 35%".
## - FORM_BARE, a row lower than strip_size() or narrower than least_width():
##   no names, the diamond above the bar.
## The type is the wanted one, or the largest under it that fits the width.
## THE NUMBERS (fault M6: nothing said what the diamond is; numbers(),
## number_places()): while a planned pulse changes the number, both, "50% ->
## 35%", now first in the reading direction and a drawn arrow from it to what
## comes after the pulse, which has the diamond's colour; else, and while a
## pulse runs, the one number. Their room is as wide as the widest pair, so
## the bar never moves. A lesson (no hints) has the one number.
## A PULSE IN MOTION (set_running(), held_value(); fault F4): only where a
## wave ends does chaos end the try, but on its way a pulse may pass an end's
## line and come back. The gauge then stops one short of the line, marker,
## number and spoken texts alike, so nothing seems to have ended; it passes a
## line only at the wave's end (set_chaos()), together with that end's banner.
## THE SCALE (scale_parts()): what lies beyond an end's line is as bright as
## its colour gets, the way there is darker.
## THE SIGN (sign_for(), draw_sign()) is a lesson's: its captions show the
## arrows beside "heats" and "cools". On the board nothing stands at the bar's
## end: an arrow there said where chaos should go, against the diamond, which
## says where it goes (fault M6); the advice is in the accessible description
## and in the tapped sentence.
##
## readout_text() is what a tap on touch writes into the help sentence; step()
## drives the gauge's own clock. drawn_marks() tells what the last draw put on
## screen, for tests.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const I18n := preload("res://src/systems/i18n.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")

## Gauge speed in chaos points per second while animating.
const ANIMATION_SPEED: float = 45.0
## Seconds a value must stay put before its zone change is announced.
const ANNOUNCE_SETTLE_SEC: float = 0.6
## The row's height at font scale 1.0 without its names (THE ROW, FORM_BARE).
const HEIGHT: float = 18.0
## THE ROW: its forms, and the height of the two that write the names at type
## 12 (it grows with it).
const FORM_OVER: StringName = &"over"
const FORM_ABOVE: StringName = &"above"
const FORM_UNDER: StringName = &"under"
const FORM_BARE: StringName = &"bare"
const NAMES_HEIGHT: float = 24.0
## THE NUMBERS' own row under the bar (FORM_UNDER), at type 12.
const NUMBERS_HEIGHT: float = 14.0
## The numbers stay down to this share of the wanted type; under it the names
## are worth more in a larger type without them. A phone held upright keeps
## the numbers at font scale 2.0 (15 of 24 px on one 320 px wide).
const OVER_SHARE: float = 0.62
## THE NUMBERS: the arrow's length and the gap on each side of it, as shares
## of the type.
const ARROW_SHARE: float = 0.9
const ARROW_GAP: float = 0.35
## Between THE NUMBERS and the bar, and between "Chaos" and them on a row of
## their own, at type 12.
const NUMBER_GAP: float = 8.0
const CAPTION_GAP: float = 6.0
## What the bar leaves free at its end.
const BAR_END: float = 4.0
## Space Grotesk's cap height and the depth of its "q" over its size.
const CAP_RATIO: float = 0.7
const DESCENT_RATIO: float = 0.2
## The smallest gap between two of the names, at type 12, with the number and
## without it.
const WORDS_GAP: float = 8.0
const WORDS_GAP_LEAST: float = 6.5
## Width of the dark outline round the diamond.
const DIAMOND_OUTLINE: float = 3.0
## THE SCALE: its parts from the cold end to the hot one (scale_parts()).
const PART_BASIS: StringName = &"basis"
const PART_COLD: StringName = &"cold"
const PART_ZONE: StringName = &"zone"
const PART_HOT: StringName = &"hot"
const PART_OVERLORD: StringName = &"overlord"
## How far the colour of the stretch between the zone and an end is darkened:
## the ends that lose the try stand out from it.
const BETWEEN_DARKER: float = 0.55
## The least radius of the dot that marks the chaos now.
const DOT_LEAST: float = 3.5

var equilibrium_min: float = GameTypes.DEFAULT_EQUILIBRIUM_MIN
var equilibrium_max: float = GameTypes.DEFAULT_EQUILIBRIUM_MAX
var overload_threshold: float = GameTypes.DEFAULT_OVERLOAD_THRESHOLD
var stagnation_threshold: float = GameTypes.DEFAULT_STAGNATION_THRESHOLD

## Shows the predicted value (the diamond, the second number), and announces
## zone changes.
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
## What the last _draw() put on screen (drawn_marks()).
var _marks: Dictionary = {}


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	# A touch arrives here itself and again as an emulated mouse press: the
	# emulated one is not a second tap.
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and button.device != InputEvent.DEVICE_ID_EMULATION:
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


## Shows the chaos `value` of a pulse in motion (A PULSE IN MOTION).
func set_running(value: float, animate: bool = true) -> void:
	set_chaos(held_value(value, stagnation_threshold, overload_threshold), animate)


## `value` kept one short of the two ends' lines, `low` and `high`.
static func held_value(value: float, low: float, high: float) -> float:
	return clampf(value, low + 1.0, high - 1.0)


## The chaos value the gauge is heading to.
func get_chaos() -> float:
	return _target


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
## balance."
static func advice_text(direction: int) -> String:
	match direction:
		EntropyMood.PUSH_ORDER:
			return I18n.t("More order needed.")
		EntropyMood.PUSH_CHAOS:
			return I18n.t("More chaos needed.")
	return I18n.t("In balance.")


## THE SIGN: the EntropyMood.PUSH_* direction it shows for chaos at `marker`
## and a planned pulse's `next` (NAN: none), with the zone `zone_min` to
## `zone_max`.
static func sign_for(marker: float, next: float, zone_min: float, zone_max: float) -> int:
	var ahead: int = EntropyMood.push(next, zone_min, zone_max)
	return ahead if ahead != EntropyMood.PUSH_NONE else EntropyMood.push(marker, zone_min, zone_max)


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


## Re-reads font scale and colours. Whoever places the gauge gives it its
## size (strip_size()).
func apply_theme() -> void:
	# The HUD gives its gauge the size it measured (strip_size()): any minimum
	# over that would push it out of its row. One without hints is as high as
	# its number.
	custom_minimum_size = Vector2(120.0, HEIGHT if balance_hints else maxf(HEIGHT, float(ThemePalette.font_size(12)) * 1.5))
	queue_redraw()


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
	# The pointer reads the ends' limits here.
	tooltip_text = I18n.t("%s zone %d to %d. %s") % [Names.EQUILIBRIUM, roundi(equilibrium_min), roundi(equilibrium_max), ends]


## What the last draw showed: &"bar", &"marker", &"diamond" and &"words"
## (bools) and &"numbers" (Array[int]: THE NUMBERS it wrote, none where the
## row has no room for them). Empty before the first draw.
func drawn_marks() -> Dictionary:
	return _marks.duplicate()


## THE SIGN's arrow, icon * 1.6 wide from `left`, centred on `mid_y`: to the
## left (more order, cooler), to the right (more chaos, hotter) or "=".
static func draw_sign(canvas: CanvasItem, left: float, mid_y: float, icon: float, direction: int, tint: Color) -> void:
	var shaft_from: Vector2 = Vector2(left, mid_y)
	var shaft_to: Vector2 = Vector2(left + icon * 1.6, mid_y)
	var line_width: float = maxf(2.0, icon * 0.14)
	if direction == EntropyMood.PUSH_ORDER:
		canvas.draw_line(shaft_from + Vector2(icon * 0.5, 0.0), shaft_to, tint, line_width)
		ThemePalette.draw_arrow_head(canvas, shaft_from, Vector2.LEFT, icon * 0.6, icon * 0.8, tint)
	elif direction == EntropyMood.PUSH_CHAOS:
		canvas.draw_line(shaft_from, shaft_to - Vector2(icon * 0.5, 0.0), tint, line_width)
		ThemePalette.draw_arrow_head(canvas, shaft_to, Vector2.RIGHT, icon * 0.6, icon * 0.8, tint)
	else:
		var bar: float = icon * 0.18
		canvas.draw_line(shaft_from + Vector2(icon * 0.2, -bar), shaft_to - Vector2(icon * 0.2, bar), tint, line_width)
		canvas.draw_line(shaft_from + Vector2(icon * 0.2, bar), shaft_to - Vector2(icon * 0.2, -bar), tint, line_width)


## The names' widths at `px`, in the bar's order.
static func _name_widths(px: int) -> Array[float]:
	var widths: Array[float] = []
	for text: String in [Names.BASIS, Names.EQUILIBRIUM, Names.OVERLORD]:
		widths.append(ceilf(ThemePalette.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x))
	return widths


## THE NUMBERS written for chaos `now` and, after the planned pulse, `next`
## (NAN: no plan): both while they differ as they are written, else the one.
static func numbers(now: float, next: float) -> Array[int]:
	var out: Array[int] = [roundi(now)]
	if not is_nan(next) and roundi(next) != out[0]:
		out.append(roundi(next))
	return out


static func _percent(value: int) -> String:
	return I18n.t_noted("%d%% (a percentage)") % value


static func _text_width(text: String, px: int) -> float:
	return ThemePalette.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## Where THE NUMBERS `values` stand in `slot` (their capitals' box) at type
## `px`: &"boxes" (Array[Rect2], in the order of `values`), &"arrow" (its
## box, no area with one number) and &"way" (from now to next). Now stands at
## the leading edge: the left one, or with `rtl` the right one.
static func number_places(values: Array[int], slot: Rect2, px: int, rtl: bool) -> Dictionary:
	var gap: float = float(px) * ARROW_GAP
	var widths: Array[float] = []
	for value: int in values:
		widths.append(_text_width(_percent(value), px))
	var boxes: Array[Rect2] = [Rect2(0.0, slot.position.y, widths[0], slot.size.y)]
	var arrow: Rect2 = Rect2()
	if values.size() > 1:
		arrow = Rect2(widths[0] + gap, slot.position.y, float(px) * ARROW_SHARE, slot.size.y)
		boxes.append(Rect2(arrow.end.x + gap, slot.position.y, widths[1], slot.size.y))
	# Measured from the leading edge; then put there.
	for i: int in boxes.size():
		boxes[i].position.x = slot.end.x - boxes[i].end.x if rtl else slot.position.x + boxes[i].position.x
	if arrow.has_area():
		arrow.position.x = slot.end.x - arrow.end.x if rtl else slot.position.x + arrow.position.x
	return {&"boxes": boxes, &"arrow": arrow, &"way": Vector2.LEFT if rtl else Vector2.RIGHT}


## The room of THE NUMBERS at `px`: the widest pair with its arrow, or
## without `hints` the widest number.
static func _numbers_width(px: int, hints: bool) -> float:
	var width: float = _text_width(_percent(100), px)
	if hints:
		width += float(px) * (ARROW_SHARE + 2.0 * ARROW_GAP) + _text_width(_percent(88), px)
	return ceilf(width)


## What stands left of the bar at `px`: THE NUMBERS and, with `caption`, the
## word over them.
static func _number_width(px: int, caption: bool, hints: bool) -> float:
	var width: float = _numbers_width(px, hints)
	return maxf(width, ceilf(_text_width(I18n.t("Chaos"), px))) if caption else width


## THE ROW: the form for `width` px with type `wanted` (px): &"form",
## &"px" (the type), &"height" of the row and &"least", the least width that
## form needs. FORM_BARE only where even the smallest type is wider than the
## row.
static func thin_fit(width: float, wanted: int, hints: bool) -> Dictionary:
	for px: int in range(maxi(wanted, UiStyle.MIN_TEXT_PX), UiStyle.MIN_TEXT_PX - 1, -1):
		var over: float = _names_width(px, WORDS_GAP) + _number_width(px, true, hints) + NUMBER_GAP + BAR_END
		if over <= width + 0.5 and float(px) >= float(wanted) * OVER_SHARE:
			return {&"form": FORM_OVER, &"px": px, &"height": roundf(NAMES_HEIGHT * float(px) / 12.0), &"least": ceilf(over)}
	for px: int in range(maxi(wanted, UiStyle.MIN_TEXT_PX), UiStyle.MIN_TEXT_PX - 1, -1):
		var above: float = _names_width(px, WORDS_GAP_LEAST) + BAR_END
		if above <= width + 0.5:
			return {&"form": FORM_ABOVE, &"px": px, &"height": roundf(NAMES_HEIGHT * float(px) / 12.0), &"least": ceilf(above)}
	return {&"form": FORM_BARE, &"px": UiStyle.MIN_TEXT_PX, &"height": HEIGHT, &"least": 120.0}


## The three names side by side at `px`, `gap` (at type 12) apart.
static func _names_width(px: int, gap: float) -> float:
	var total: float = 2.0 * gap * float(px) / 12.0
	for width: float in _name_widths(px):
		total += width
	return total


## The least width in which the names are written at all.
static func least_width() -> float:
	return ceilf(_names_width(UiStyle.MIN_TEXT_PX, WORDS_GAP_LEAST) + BAR_END)


## The size to give the gauge in a row at most `max_width` wide: the least
## width its names need at the type that fits there, and its height.
func strip_size(max_width: float) -> Vector2:
	var fit: Dictionary = thin_fit(max_width, ThemePalette.font_size(12), balance_hints)
	return Vector2(minf(float(fit[&"least"]), max_width), float(fit[&"height"]))


## The size with THE NUMBERS on a row of their own (FORM_UNDER) in a row at
## most `max_width` wide; zero where they stand beside the bar anyway, and
## for a lesson.
func tall_size(max_width: float) -> Vector2:
	var fit: Dictionary = thin_fit(max_width, ThemePalette.font_size(12), balance_hints)
	if not balance_hints or fit[&"form"] != FORM_ABOVE:
		return Vector2.ZERO
	return Vector2(minf(float(fit[&"least"]), max_width), _tall_height(fit[&"px"]))


static func _tall_height(px: int) -> float:
	return roundf((NAMES_HEIGHT + NUMBERS_HEIGHT) * float(px) / 12.0)


## Where the gauge (THE ROW in the header) puts its parts in a row `width`
## x `height` px with type `wanted` (px). `balance_hints` keeps room for the
## pair of THE NUMBERS; `band_min` / `band_max` are the Equilibrium zone,
## `predicted` the diamond's chaos value (NAN: none) and `rtl` the reading
## direction of the numbers (the bar runs from cold to hot in every
## language). Keys:
## &"form", &"px" (the type), &"number_rect" (the box THE NUMBERS' capitals
## stand in, number_places(); no area where the form has none), &"caption"
## ("Chaos" over or before them, or "") and &"caption_rect" (its capitals),
## &"left" / &"bar_w" (the bar's
## span), &"zone_top" (the bar zone's top), &"bar" / &"band" (Rect2, drawn
## rects), &"band_ink" (the band with its outline), &"tick_top" /
## &"tick_bottom" (the ticks and the now tick), &"diamond" (bool),
## &"diamond_center", &"diamond_radius", &"diamond_ink" (Rect2 with the
## outline), &"words" (bool),
## &"word_texts" (Array of String), &"word_pos" (Array of Vector2, their
## baselines' left ends) and &"word_rects" (Array of Rect2, their ink).
static func thin_layout(width: float, height: float, wanted: int, balance_hints: bool, band_min: float, band_max: float, predicted: float, rtl: bool = false) -> Dictionary:
	var fit: Dictionary = thin_fit(width, wanted, balance_hints)
	var form: StringName = fit[&"form"]
	var px: int = fit[&"px"]
	# The bottom of the names and the bar: the row's, or over the numbers' row.
	var foot: float = height
	if height + 0.5 < float(fit[&"height"]):
		# A row nobody measured for the names.
		form = FORM_BARE
		px = clampi(floori(height / 1.5), UiStyle.MIN_TEXT_PX, maxi(wanted, UiStyle.MIN_TEXT_PX))
	elif form == FORM_ABOVE and balance_hints and height + 0.5 >= _tall_height(px):
		form = FORM_UNDER
		foot = height - roundf(NUMBERS_HEIGHT * float(px) / 12.0)
	var words: bool = form != FORM_BARE
	var beside: bool = form == FORM_OVER or form == FORM_BARE
	var caption: String = I18n.t("Chaos") if form == FORM_OVER or form == FORM_UNDER else ""
	var number_w: float = _number_width(px, form == FORM_OVER, balance_hints) if beside else 0.0
	var left: float = number_w + NUMBER_GAP if beside else 0.0
	var bar_w: float = maxf(width - BAR_END - left, 10.0)
	var band_left: float = left + bar_w * band_min / GameTypes.CHAOS_MAX
	var band_right: float = left + bar_w * band_max / GameTypes.CHAOS_MAX
	var cap: float = float(px) * CAP_RATIO
	var out: Dictionary = {
		&"form": form, &"px": px, &"left": left, &"bar_w": bar_w,
		&"words": words, &"word_texts": [], &"word_pos": [], &"word_rects": [], &"caption": caption,
	}

	# The names, over the bar's span.
	var word_base: float = ceilf(0.5 + cap)
	if words:
		var from: float = left
		var to: float = left + bar_w
		var gap: float = (WORDS_GAP if form == FORM_OVER else WORDS_GAP_LEAST) * float(px) / 12.0
		var widths: Array[float] = _name_widths(px)
		var zone_x: float = clampf((band_left + band_right - widths[1]) * 0.5, from + widths[0] + gap, to - widths[2] - gap - widths[1])
		var xs: Array[float] = [from, zone_x, to - widths[2]]
		for i: int in 3:
			out[&"word_pos"].append(Vector2(xs[i], word_base))
			out[&"word_rects"].append(Rect2(xs[i], word_base - cap, widths[i], cap + (float(px) * DESCENT_RATIO if i == 1 else 0.0)))
		out[&"word_texts"] = [Names.BASIS, Names.EQUILIBRIUM, Names.OVERLORD]

	# The top strip (the names, or the diamond) and the bar zone under it.
	var radius: float = clampf(foot * 0.17, 2.5, 4.5)
	var ink: float = radius + DIAMOND_OUTLINE * 0.5
	var zone_top: float = ceilf(word_base + float(px) * DESCENT_RATIO) if words else ceilf(ink * 2.0)
	var zone_h: float = maxf(foot - zone_top, 4.0)
	if words:
		# As tall as the zone, so the dot always stands inside it.
		radius = maxf(zone_h * 0.5 - DIAMOND_OUTLINE * 0.5, 2.0)
		ink = radius + DIAMOND_OUTLINE * 0.5
	var bar_h: float = maxf(2.0, roundf(zone_h * (0.6 if words else 0.5)))
	out[&"zone_top"] = zone_top
	out[&"bar"] = Rect2(left, zone_top + (zone_h - bar_h) * 0.5, bar_w, bar_h)
	# The band's 2 px outline is drawn inside the zone: its rect is inset by 1.
	var band: Rect2 = Rect2(band_left, zone_top + 1.0, band_right - band_left, zone_h - 2.0)
	out[&"band"] = band
	out[&"band_ink"] = band.grow(1.0)
	out[&"tick_top"] = zone_top + 1.0
	out[&"tick_bottom"] = zone_top + zone_h - 1.0
	out[&"dot_radius"] = maxf(DOT_LEAST, zone_h * 0.3)
	# THE NUMBERS stand on the bar's middle, in a low row on the row's, under
	# the bar at the foot. (The digits are as tall as the capitals.)
	var middle: float = zone_top + zone_h * 0.5 if words else height * 0.5
	var number_base: float = minf(middle + cap * 0.5, height - 0.5)
	var caption_w: float = ceilf(_text_width(caption, px)) if not caption.is_empty() else 0.0
	out[&"number_rect"] = Rect2()
	out[&"caption_rect"] = Rect2(number_w - caption_w if rtl else 0.0, word_base - cap, caption_w, cap)
	if beside:
		out[&"number_rect"] = Rect2(0.0, number_base - cap, number_w, cap)
	elif form == FORM_UNDER:
		number_base = height - 1.0
		var pair_w: float = _numbers_width(px, balance_hints)
		var word_w: float = caption_w + CAPTION_GAP * float(px) / 12.0
		out[&"number_rect"] = Rect2(width - word_w - pair_w if rtl else word_w, number_base - cap, pair_w, cap)
		out[&"caption_rect"] = Rect2(width - caption_w if rtl else 0.0, number_base - cap, caption_w, cap)
	var has_prediction: bool = balance_hints and not is_nan(predicted)
	out[&"diamond"] = has_prediction
	if has_prediction:
		# Whole on the bar at 0 and at 100 too, off the numbers.
		var center: Vector2 = Vector2(clampf(left + bar_w * predicted / GameTypes.CHAOS_MAX, left + ink, left + bar_w - ink), zone_top + zone_h * 0.5 if words else zone_top * 0.5)
		out[&"diamond_center"] = center
		out[&"diamond_radius"] = radius
		out[&"diamond_ink"] = Rect2(center - Vector2(ink, ink), Vector2(ink, ink) * 2.0)
	return out


## THE SCALE: a bar `bar_w` wide from `left`, cut at the level's numbers, from
## cold to hot: &"role" (PART_*), &"from" and &"to" (x). A part with no width
## is left out (no Basis at 0, no Overlord at 100).
static func scale_parts(left: float, bar_w: float, basis: float, zone_min: float, zone_max: float, overlord: float) -> Array[Dictionary]:
	var cuts: Array[float] = [0.0, minf(basis, zone_min), zone_min, zone_max, maxf(overlord, zone_max), GameTypes.CHAOS_MAX]
	var roles: Array[StringName] = [PART_BASIS, PART_COLD, PART_ZONE, PART_HOT, PART_OVERLORD]
	var parts: Array[Dictionary] = []
	for i: int in roles.size():
		if cuts[i + 1] - cuts[i] < 0.01:
			continue
		parts.append({
			&"role": roles[i],
			&"from": left + bar_w * cuts[i] / GameTypes.CHAOS_MAX,
			&"to": left + bar_w * cuts[i + 1] / GameTypes.CHAOS_MAX,
		})
	return parts


## The colour of a part of the scale: cold is the order colour, hot the
## chaos colour, darker on the way to an end than in it.
static func part_color(role: StringName) -> Color:
	match role:
		PART_BASIS:
			return ThemePalette.order_color()
		PART_COLD:
			return ThemePalette.order_color().darkened(BETWEEN_DARKER)
		PART_HOT:
			return ThemePalette.chaos_color().darkened(BETWEEN_DARKER)
		PART_OVERLORD:
			return ThemePalette.chaos_color()
	return ThemePalette.good()


## Where the dot of `chaos` stands on the bar of `plan` (thin_layout()): whole
## on it, also at 0 and at 100.
static func dot_x(plan: Dictionary, chaos: float) -> float:
	var left: float = plan[&"left"]
	var bar_w: float = plan[&"bar_w"]
	var radius: float = plan[&"dot_radius"]
	return clampf(left + bar_w * chaos / GameTypes.CHAOS_MAX, left + radius, left + bar_w - radius)


## The parts at the gauge's own size.
func _thin_plan() -> Dictionary:
	return thin_layout(size.x, size.y, ThemePalette.font_size(12), balance_hints, equilibrium_min, equilibrium_max, _predicted, _numbers_rtl())


## Whether THE NUMBERS run from right to left (a lesson's one number stands
## where it does in every language).
func _numbers_rtl() -> bool:
	return balance_hints and I18n.is_rtl()


## The names the gauge writes at its own size: all three wherever the HUD or
## a lesson shows it.
func names_drawn() -> PackedStringArray:
	return PackedStringArray(_thin_plan()[&"word_texts"])


## Where those names stand, in the gauge's own pixels.
func name_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	out.assign(_thin_plan()[&"word_rects"])
	return out


## Where the dot stands for `chaos` at the gauge's own size.
func marker_x(chaos: float) -> float:
	return dot_x(_thin_plan(), chaos)


## The gauge, placed by thin_layout().
func _draw() -> void:
	_marks = {}
	if size.x < 20.0:
		return
	var face: Font = ThemePalette.font()
	var good: Color = ThemePalette.good()
	var plan: Dictionary = _thin_plan()
	var px: int = plan[&"px"]
	var left: float = plan[&"left"]
	var bar_w: float = plan[&"bar_w"]
	var ink: Color = UiStyle.color(&"stage.ink")
	var has_prediction: bool = plan[&"diamond"]
	var predicted_in: bool = has_prediction and _predicted >= equilibrium_min and _predicted <= equilibrium_max
	# What comes after the pulse has one colour: the diamond and its number.
	var after: Color = good.lightened(0.2) if predicted_in else ink

	# THE NUMBERS with their word, where there is room for them.
	var caption: String = plan[&"caption"]
	if not caption.is_empty():
		var over: Rect2 = plan[&"caption_rect"]
		draw_string(face, Vector2(over.position.x, over.end.y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
	var slot: Rect2 = plan[&"number_rect"]
	var written: Array[int] = []
	var arrow: Rect2 = Rect2()
	if slot.has_area():
		written = numbers(_shown, _predicted if has_prediction else NAN)
		var places: Dictionary = number_places(written, slot, px, _numbers_rtl())
		var boxes: Array[Rect2] = places[&"boxes"]
		for i: int in written.size():
			draw_string(face, Vector2(boxes[i].position.x, slot.end.y), _percent(written[i]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink if i == 0 else after)
		arrow = places[&"arrow"]

	# THE SCALE: cold, the zone, hot; what lies beyond an end's line is as
	# bright as its colour gets.
	var bar: Rect2 = plan[&"bar"]
	var parts: Array[Dictionary] = scale_parts(left, bar_w, stagnation_threshold, equilibrium_min, equilibrium_max, overload_threshold)
	for part: Dictionary in parts:
		if part[&"role"] != PART_ZONE:
			draw_rect(Rect2(part[&"from"], bar.position.y, float(part[&"to"]) - float(part[&"from"]), bar.size.y), part_color(part[&"role"]), true)
	if ThemePalette.high_contrast():
		draw_rect(bar, UiStyle.color(&"text.primary"), false, 2.0)
	var band: Rect2 = plan[&"band"]
	draw_rect(band, Color(good.r, good.g, good.b, 0.22), true)
	draw_rect(band, good, false, 2.0)
	var tick_top: float = plan[&"tick_top"]
	var tick_bottom: float = plan[&"tick_bottom"]
	for part: Dictionary in parts:
		var at: float = part[&"to"] if part[&"role"] == PART_BASIS else part[&"from"]
		if part[&"role"] == PART_BASIS or part[&"role"] == PART_OVERLORD:
			draw_line(Vector2(at, tick_top), Vector2(at, tick_bottom), part_color(part[&"role"]).lightened(0.35), 2.0)

	# The three names (text tokens with a CONTRAST_PAIRS entry on board.bg:
	# stage.ink, and status.good for the zone's).
	var words: bool = plan[&"words"]
	if words:
		var texts: Array = plan[&"word_texts"]
		var spots: Array = plan[&"word_pos"]
		for i: int in texts.size():
			var tint: Color = good if i == 1 else UiStyle.color(&"stage.ink")
			draw_string(face, spots[i] as Vector2, texts[i] as String, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, tint)

	# NOW is a filled dot, AFTER THE PULSE a hollow diamond, and a line goes
	# from one to the other while they are apart. The diamond
	# goes over the dot: a plan that changes nothing shows the dot inside it.
	var dark: Color = Color(UiStyle.color(&"bg.base"), 0.85)
	var middle: float = bar.get_center().y
	var now_at: Vector2 = Vector2(dot_x(plan, _shown), middle)
	if has_prediction:
		var ahead: Vector2 = plan[&"diamond_center"]
		var reach: float = float(plan[&"diamond_radius"]) + float(plan[&"dot_radius"])
		if absf(ahead.x - now_at.x) > reach and is_equal_approx(ahead.y, middle):
			draw_line(now_at, Vector2(ahead.x - signf(ahead.x - now_at.x) * float(plan[&"diamond_radius"]), middle), dark, 4.0)
			draw_line(now_at, Vector2(ahead.x - signf(ahead.x - now_at.x) * float(plan[&"diamond_radius"]), middle), ink, 1.5)
	draw_circle(now_at, float(plan[&"dot_radius"]) + 1.5, dark)
	draw_circle(now_at, plan[&"dot_radius"], ink)
	if has_prediction:
		_draw_diamond(plan[&"diamond_center"], plan[&"diamond_radius"], after, DIAMOND_OUTLINE)
	if arrow.has_area():
		_draw_number_arrow(arrow, _numbers_rtl(), ink)
	_marks = {&"bar": true, &"marker": true, &"diamond": has_prediction, &"numbers": written, &"words": words}

	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


## THE NUMBERS' arrow in `box`, from now to next: one mesh, one draw call.
func _draw_number_arrow(box: Rect2, rtl: bool, tint: Color) -> void:
	var middle: float = box.get_center().y
	var tip: Vector2 = Vector2(box.position.x if rtl else box.end.x, middle)
	var way: Vector2 = Vector2.LEFT if rtl else Vector2.RIGHT
	var head: float = box.size.x * 0.45
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(self))
	mesh.line(PackedVector2Array([tip - way * box.size.x, tip - way * head]), tint, maxf(1.5, box.size.x * 0.14))
	mesh.arrow(tip, way, head, head * 1.4, tint)
	mesh.draw(self)


func _draw_diamond(center: Vector2, radius: float, tint: Color, outline: float = 4.0) -> void:
	var points: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius), center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius), center + Vector2(-radius, 0.0), center + Vector2(0.0, -radius),
	])
	draw_polyline(points, Color(UiStyle.color(&"bg.base"), 0.6), outline)
	draw_polyline(points, tint, 2.0)
