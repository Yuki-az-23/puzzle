extends Control
## The HUD's wave timer (spec 15.14), right above the Pulse button. It only
## shows a WaveClock (src/systems/wave_clock.gd); the board's WavePacer
## (src/main/wave_pacer.gd) owns the clock and calls refresh().
##
##     const PulseTimer := preload("res://src/ui/pulse_timer.gd")
##     var view: PulseTimer = PulseTimer.new()
##     view.clock = pacer.clock
##     view.refresh()          # every frame (cheap: redraws only on change)
##
## WHAT IT SHOWS
##   Normal level (no auto-pulse, or the timer setting is Off): one quiet line,
##   a stopwatch pictogram and "Planning 0:12", "Replay 0:04" while the pulse
##   runs, "Time 1:23" once the level is over. Dim text, small font.
##   Auto-pulse level: still ONE line of the same height as the quiet line,
##   so a timed level costs the HUD no extra height (levels 21-25 are timed
##   and must fit 1280x720 and 960x540 like the rest). A ring the height of
##   the line drains as the planning time runs out, with the seconds left in
##   its middle when the number fits inside it (else the pulse pictogram),
##   then "Auto-pulse in 0:23" / "Next wave in 2" (the break) / "Pulse
##   running" and, when the row is wide enough, the timer setting in dim
##   small print ("Standard timer"). In the last WARN_SECONDS the ring and
##   text switch to the warning colour AND a warning triangle replaces the
##   number and the text says "Pulse in 0:08!", so the warning never rests on
##   colour alone. "Paused" is added while the clock is held (a menu, the
##   tutorial, a hint or the debug console). Reduced motion: no ring; the
##   pictogram and a thin static bar along the bottom of the line, updated in
##   whole seconds only.
##
## COMPACT FORM (`compact`, set by the HUD in its compact layout, where the
## timer sits left of the Pulse button in one 44 px row): one line at
## COMPACT_FONT, with a small ring (or the stopwatch / pictogram) before it and
## no "Standard timer" line; reduced motion draws a thin bar under the line.
## The ring, the pictograms and the warning triangle stay. The minimum width
## fits the widest line the timer can show (COMPACT_SAMPLES), so the text is
## never cut; compact_width() tells the HUD that width before it chooses
## between one row and two.
##
## Not focusable (the WaveIndicator above the score carries the same facts in
## its accessible text). mouse_filter IGNORE. Sizes follow the font scale;
## call apply_theme() after a settings change.

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")

## Text size of the full form, quiet or counting down.
const SMALL_FONT: int = 13
## Text size of the compact form (UiStyle.MIN_TEXT_PX at font scale 1.0).
const COMPACT_FONT: int = 12
## The countdown turns into a warning from here on (seconds).
const WARN_SECONDS: int = 10

## The clock shown (null = nothing shown).
var clock: WaveClock = null
## The one-line compact form (see the header).
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			_shown_key = ""
			_update_min_size()
			queue_redraw()

## The last drawn state, so refresh() only redraws on a change.
var _shown_key: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_update_min_size()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Re-reads the clock; redraws when what is shown changed.
func refresh() -> void:
	var key: String = _state_key()
	if key == _shown_key:
		return
	var was_auto: bool = _shown_key.begins_with("A")
	_shown_key = key
	tooltip_text = main_text()
	if was_auto != is_auto() or custom_minimum_size.y <= 0.0:
		_update_min_size()
	queue_redraw()


## Re-reads font scale and colours.
func apply_theme() -> void:
	_shown_key = ""
	_update_min_size()
	refresh()
	queue_redraw()


## True when the clock counts down to an auto-pulse.
func is_auto() -> bool:
	return clock != null and clock.is_auto() and clock.phase != WaveClock.PHASE_ENDED


## True in the last WARN_SECONDS of a running countdown.
func is_warning() -> bool:
	return is_auto() and clock.phase == WaveClock.PHASE_PLAN and clock.is_counting() and clock.seconds_left() <= WARN_SECONDS


## True when the ring is replaced by the static bar (reduced motion).
func uses_bar() -> bool:
	return ThemePalette.reduced_motion()


## The line of text as shown, e.g. "Auto-pulse in 0:23" or "Planning 0:12".
func main_text() -> String:
	if clock == null:
		return ""
	var text: String = ""
	if is_auto():
		match clock.phase:
			WaveClock.PHASE_BREAK:
				text = "Next wave in %d" % maxi(1, clock.break_seconds_left())
			WaveClock.PHASE_PLAN:
				if is_warning():
					text = "Pulse in %s!" % WaveClock.clock_text(float(clock.seconds_left()))
				else:
					text = "Auto-pulse in %s" % WaveClock.clock_text(float(clock.seconds_left()))
			WaveClock.PHASE_REPLAY:
				text = "Pulse running"
			_:
				text = "Auto-pulse %s" % WaveClock.clock_text(clock.limit)
	else:
		match clock.phase:
			WaveClock.PHASE_REPLAY:
				text = "Replay %s" % WaveClock.clock_text(clock.replay_elapsed)
			WaveClock.PHASE_ENDED:
				text = "Time %s" % WaveClock.clock_text(float(clock.totals()["total"]))
			_:
				text = "Planning %s" % WaveClock.clock_text(clock.plan_elapsed)
	if clock.held and clock.phase != WaveClock.PHASE_ENDED:
		text += " (paused)"
	return text


## The number in the ring / next to the bar ("23"); "" when none is shown.
func number_text() -> String:
	if not is_auto():
		return ""
	match clock.phase:
		WaveClock.PHASE_BREAK:
			return str(maxi(0, clock.seconds_left()))
		WaveClock.PHASE_PLAN:
			return str(maxi(0, clock.seconds_left()))
	return ""


## Fraction of the countdown left as drawn (1 during the break). The bar of
## reduced motion moves in whole seconds.
func shown_fraction() -> float:
	if not is_auto():
		return 0.0
	if clock.phase == WaveClock.PHASE_BREAK:
		return 1.0
	if clock.phase != WaveClock.PHASE_PLAN:
		return 0.0
	if uses_bar():
		return clampf(float(clock.seconds_left()) / maxf(1.0, clock.limit), 0.0, 1.0)
	return clock.fraction_left()


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

func _state_key() -> String:
	if clock == null:
		return ""
	var key: String = "%s|%s|%s|%s" % ["A" if is_auto() else "N", clock.phase, main_text(), number_text()]
	if is_auto() and not uses_bar() and clock.phase == WaveClock.PHASE_PLAN:
		# The ring moves smoothly: about 60 steps over the whole countdown.
		key += "|%d" % roundi(clock.fraction_left() * 240.0)
	return key + ("|bar" if uses_bar() else "")


func _small_px() -> int:
	return ThemePalette.font_size(SMALL_FONT)


## The widest lines of the compact form (its minimum width fits them all).
const COMPACT_SAMPLES: Array[String] = [
	"Auto-pulse in 0:00 (paused)", "Next wave in 9 (paused)",
	"Planning 00:00 (paused)", "Replay 00:00 (paused)", "Time 00:00",
]


## The width the compact form needs at the current font scale.
func compact_width() -> float:
	var face: Font = ThemePalette.font()
	var small: int = _compact_px()
	var widest: float = 0.0
	for sample: String in COMPACT_SAMPLES:
		widest = maxf(widest, face.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x)
	return ceilf(_compact_lead() + 8.0 + widest + 2.0)


func _compact_lead() -> float:
	return maxf(_compact_ring(), float(_compact_px()) * 1.1)


func _update_min_size() -> void:
	var face: Font = ThemePalette.font()
	if compact:
		var small: int = _compact_px()
		var tall: float = face.get_height(small) + 4.0
		if is_auto():
			tall = maxf(_compact_ring(), tall + (6.0 if uses_bar() else 0.0))
		custom_minimum_size = Vector2(compact_width(), ceilf(tall))
		return
	# One line in every state: the countdown costs the HUD no more height
	# than the quiet stopwatch line (the HUD fits every level at 1280x720
	# and 960x540 with either).
	custom_minimum_size = Vector2(0.0, ceilf(_line_height()))


## Height of the full (non-compact) form, the same with and without auto-pulse.
func _line_height() -> float:
	return ThemePalette.font().get_height(_small_px()) + 6.0


func _draw() -> void:
	if clock == null:
		return
	if compact:
		_draw_compact()
	elif not is_auto():
		_draw_quiet()
	else:
		var ring: float = size.y
		_draw_line(_small_px(), maxf(ring, float(_small_px()) * 1.1), ring,
			"%s timer" % String(WaveClock.TIMER_LABELS.get(clock.timer_mode, "Standard")))


## The ring of the compact form: 26 px at font scale 1.0, and no taller than
## the line (plus 4) at larger scales, so the countdown keeps the row height.
func _compact_ring() -> float:
	return maxf(26.0, ThemePalette.font().get_height(_compact_px()) + 4.0)


func _compact_px() -> int:
	return ThemePalette.font_size(COMPACT_FONT)


## Compact: a ring (or the stopwatch / pictogram) at the left, then one
## small line; reduced motion draws a thin bar under it.
func _draw_compact() -> void:
	_draw_line(_compact_px(), _compact_lead(), _compact_ring(), "")


## One line: a ring of diameter `ring` (or the pictogram / stopwatch) in a
## lead of width `lead`, then main_text() at `px`, then `sub` in dim small
## print when it fits. Used by the compact form and by the full form on an
## auto-pulse level. Reduced motion: no ring, the pictogram and a thin bar
## along the bottom. The number sits in the ring only when it fits inside;
## otherwise the pulse pictogram does (the text always says the time).
func _draw_line(px: int, lead: float, ring: float, sub: String) -> void:
	var face: Font = ThemePalette.font()
	var warn: bool = is_warning()
	var auto: bool = is_auto()
	var color: Color = (ThemePalette.danger() if warn else ThemePalette.accent()) if auto else ThemePalette.text_dim()
	var center: Vector2 = Vector2(lead * 0.5, size.y * 0.5)
	if auto and not uses_bar():
		var radius: float = ring * 0.5 - 2.0
		var width: float = maxf(2.5, radius * 0.2) * (1.5 if warn else 1.0)
		draw_arc(center, radius, 0.0, TAU, 40, ThemePalette.panel_border(), maxf(2.0, width * 0.5), true)
		var fraction: float = shown_fraction()
		if fraction > 0.0:
			var start: float = -PI * 0.5
			draw_arc(center, radius, start, start + TAU * fraction, maxi(8, roundi(56.0 * fraction)), color, width, true)
		var number: String = number_text()
		var inside: float = (radius - width) * 2.0 - 1.0
		if warn:
			# The warning is never colour alone: the triangle replaces the number.
			_draw_pictogram(center, radius * 0.55, color, true)
		elif not number.is_empty() and face.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= inside:
			ThemePalette.draw_text_centered(self, center, number, px, ThemePalette.text())
		else:
			_draw_pictogram(center, radius * 0.55, color, false)
	elif auto:
		_draw_pictogram(center, lead * 0.4, color, warn)
	else:
		_draw_stopwatch(center + Vector2(0.0, 1.0), lead * 0.38, color)
	var line_h: float = face.get_height(px)
	var top: float = (size.y - line_h) * 0.5
	if auto and uses_bar():
		top = maxf(0.0, (size.y - line_h - 6.0) * 0.5)
	var x: float = lead + 8.0
	var ink: Color = ThemePalette.danger() if warn else (ThemePalette.text() if auto else ThemePalette.text_dim())
	var text: String = main_text()
	var base: float = top + face.get_ascent(px)
	draw_string(face, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - x, px, ink)
	if not sub.is_empty():
		var after: float = x + face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 12.0
		var small: int = maxi(UiStyle.MIN_TEXT_PX, px - 1)
		if after + face.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x <= size.x:
			draw_string(face, Vector2(after, base), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - after, small, ThemePalette.text_dim())
	if auto and uses_bar():
		var bar: Rect2 = Rect2(x, size.y - 4.0, maxf(10.0, size.x - x - 2.0), 3.0)
		draw_rect(bar, UiStyle.color(&"signal.off"), true)
		var fraction: float = shown_fraction()
		if fraction > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y)), color, true)


## Normal levels: stopwatch + one dim line.
func _draw_quiet() -> void:
	var face: Font = ThemePalette.font()
	var px: int = _small_px()
	var icon: float = float(px) * 1.1
	var mid: float = size.y * 0.5
	_draw_stopwatch(Vector2(icon * 0.5 + 1.0, mid + 1.0), icon * 0.42, ThemePalette.text_dim())
	var base: float = mid + (face.get_ascent(px) - face.get_descent(px)) * 0.5
	draw_string(face, Vector2(icon + 8.0, base), main_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x - icon - 8.0, px, ThemePalette.text_dim())


## The pulse pictogram (three rising waves), or a warning triangle with "!".
func _draw_pictogram(center: Vector2, radius: float, color: Color, warn: bool) -> void:
	if warn:
		var top: Vector2 = center + Vector2(0.0, -radius)
		var left: Vector2 = center + Vector2(-radius, radius * 0.85)
		var right: Vector2 = center + Vector2(radius, radius * 0.85)
		draw_colored_polygon(PackedVector2Array([top, right, left]), color)
		var on: Color = ThemePalette.contrast_on(color)
		var w: float = maxf(2.0, radius * 0.22)
		draw_line(center + Vector2(0.0, -radius * 0.35), center + Vector2(0.0, radius * 0.25), on, w, true)
		draw_circle(center + Vector2(0.0, radius * 0.55), w * 0.6, on, true, -1.0, true)
		return
	var w2: float = maxf(1.6, radius * 0.2)
	draw_circle(center + Vector2(-radius * 0.55, 0.0), radius * 0.22, color, true, -1.0, true)
	for index: int in 2:
		var r: float = radius * (0.55 + 0.45 * float(index))
		draw_arc(center + Vector2(-radius * 0.55, 0.0), r, -PI * 0.3, PI * 0.3, 10, color, w2, true)


## A stopwatch: a ring, a crown and one hand.
func _draw_stopwatch(center: Vector2, radius: float, color: Color) -> void:
	var w: float = maxf(1.4, radius * 0.22)
	draw_arc(center, radius, 0.0, TAU, 24, color, w, true)
	draw_line(center + Vector2(0.0, -radius), center + Vector2(0.0, -radius * 1.35), color, w, true)
	draw_line(center + Vector2(-radius * 0.3, -radius * 1.4), center + Vector2(radius * 0.3, -radius * 1.4), color, w, true)
	draw_line(center, center + Vector2(radius * 0.45, -radius * 0.45), color, w, true)
