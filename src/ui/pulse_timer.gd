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
##   Auto-pulse level: a ring that drains as the planning time runs out with
##   the seconds left in its middle, a pulse pictogram, and "Auto-pulse in
##   0:23" / "Next wave in 2" (the break) / "Pulse running". In the last
##   WARN_SECONDS the ring and text switch to the warning colour AND the
##   pictogram becomes a warning triangle and the text says "Pulse in 0:08!",
##   so the warning never rests on colour alone. "Paused" is added while the
##   clock is held (a menu, the tutorial, a hint or the debug console).
##   Reduced motion: no ring. The number and a static bar instead, updated in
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

const BASE_FONT: int = 15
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


func _font_px() -> int:
	return ThemePalette.font_size(BASE_FONT)


func _small_px() -> int:
	return ThemePalette.font_size(SMALL_FONT)


func _ring_size() -> float:
	return maxf(40.0, float(_font_px()) * 2.9)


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
	var height: float = face.get_height(_small_px()) + 6.0
	if is_auto():
		height = maxf(_ring_size(), face.get_height(_font_px()) * 2.0 + 10.0)
		if uses_bar():
			height = face.get_height(_font_px()) * 1.2 + 14.0
	custom_minimum_size = Vector2(0.0, ceilf(height))


func _draw() -> void:
	if clock == null:
		return
	if compact:
		_draw_compact()
	elif not is_auto():
		_draw_quiet()
	elif uses_bar():
		_draw_bar()
	else:
		_draw_ring()


## The ring of the compact form.
func _compact_ring() -> float:
	return maxf(26.0, float(_compact_px()) * 2.0)


func _compact_px() -> int:
	return ThemePalette.font_size(COMPACT_FONT)


## Compact: a ring (or the stopwatch / pictogram) at the left, then one
## small line; reduced motion draws a thin bar under it.
func _draw_compact() -> void:
	var face: Font = ThemePalette.font()
	var small: int = _compact_px()
	var warn: bool = is_warning()
	var auto: bool = is_auto()
	var color: Color = (ThemePalette.danger() if warn else ThemePalette.accent()) if auto else ThemePalette.text_dim()
	var lead: float = _compact_lead()
	var center: Vector2 = Vector2(lead * 0.5, size.y * 0.5)
	if auto and not uses_bar():
		var radius: float = _compact_ring() * 0.5 - 2.0
		var width: float = maxf(2.5, radius * 0.2) * (1.5 if warn else 1.0)
		draw_arc(center, radius, 0.0, TAU, 40, ThemePalette.panel_border(), maxf(2.0, width * 0.5), true)
		var fraction: float = shown_fraction()
		if fraction > 0.0:
			var start: float = -PI * 0.5
			draw_arc(center, radius, start, start + TAU * fraction, maxi(8, roundi(56.0 * fraction)), color, width, true)
		var number: String = number_text()
		if warn:
			# The warning is never colour alone: the triangle replaces the number.
			_draw_pictogram(center, radius * 0.55, color, true)
		elif not number.is_empty():
			ThemePalette.draw_text_centered(self, center, number, small, ThemePalette.text())
		else:
			_draw_pictogram(center, radius * 0.55, color, false)
	elif auto:
		_draw_pictogram(center, lead * 0.4, color, warn)
	else:
		_draw_stopwatch(center + Vector2(0.0, 1.0), lead * 0.38, color)
	var line_h: float = face.get_height(small)
	var top: float = (size.y - line_h) * 0.5
	if auto and uses_bar():
		top = (size.y - line_h - 6.0) * 0.5
	var x: float = lead + 8.0
	var ink: Color = ThemePalette.danger() if warn else (ThemePalette.text() if auto else ThemePalette.text_dim())
	draw_string(face, Vector2(x, top + face.get_ascent(small)), main_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x - x, small, ink)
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


## Auto-pulse: a draining ring with the number inside, then pictogram + text.
func _draw_ring() -> void:
	var face: Font = ThemePalette.font()
	var ring: float = _ring_size()
	var warn: bool = is_warning()
	var color: Color = ThemePalette.danger() if warn else ThemePalette.accent()
	var center: Vector2 = Vector2(ring * 0.5, size.y * 0.5)
	var radius: float = ring * 0.5 - 3.0
	var width: float = maxf(3.0, ring * 0.09) * (1.5 if warn else 1.0)
	draw_arc(center, radius, 0.0, TAU, 48, ThemePalette.panel_border(), maxf(2.0, width * 0.5), true)
	var fraction: float = shown_fraction()
	if fraction > 0.0:
		var start: float = -PI * 0.5
		draw_arc(center, radius, start, start + TAU * fraction, maxi(8, roundi(64.0 * fraction)), color, width, true)
	var number: String = number_text()
	if not number.is_empty():
		ThemePalette.draw_text_centered(self, center, number, _font_px(), ThemePalette.text())
	elif clock.phase == WaveClock.PHASE_REPLAY:
		ThemePalette.draw_arrow_head(self, center + Vector2(radius * 0.3, 0.0), Vector2.RIGHT, radius * 0.7, radius * 0.8, color)
	var x: float = ring + 10.0
	_draw_text_block(face, x, color, warn)


## Reduced motion: pictogram, number and a static bar.
func _draw_bar() -> void:
	var face: Font = ThemePalette.font()
	var warn: bool = is_warning()
	var color: Color = ThemePalette.danger() if warn else ThemePalette.accent()
	var px: int = _font_px()
	var line_h: float = face.get_height(px)
	var icon: float = float(px) * 1.2
	var mid: float = line_h * 0.6
	_draw_pictogram(Vector2(icon * 0.5 + 1.0, mid), icon * 0.45, color, warn)
	var base: float = mid + (face.get_ascent(px) - face.get_descent(px)) * 0.5
	draw_string(face, Vector2(icon + 8.0, base), main_text(), HORIZONTAL_ALIGNMENT_LEFT, size.x - icon - 8.0, px, ThemePalette.danger() if warn else ThemePalette.text())
	var bar: Rect2 = Rect2(icon + 8.0, line_h * 1.2 + 2.0, maxf(10.0, size.x - icon - 10.0), 8.0)
	draw_rect(bar, UiStyle.color(&"signal.off"), true)
	var fraction: float = shown_fraction()
	if fraction > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y)), color, true)
	draw_rect(bar, ThemePalette.panel_border(), false, 1.0)


func _draw_text_block(face: Font, x: float, color: Color, warn: bool) -> void:
	var px: int = _font_px()
	var small: int = _small_px()
	var line_h: float = face.get_height(px)
	var small_h: float = face.get_height(small)
	var top: float = (size.y - line_h - small_h - 2.0) * 0.5
	var icon: float = float(px) * 1.1
	_draw_pictogram(Vector2(x + icon * 0.5, top + line_h * 0.5), icon * 0.45, color, warn)
	draw_string(face, Vector2(x + icon + 6.0, top + face.get_ascent(px)), main_text(), HORIZONTAL_ALIGNMENT_LEFT,
		size.x - x - icon - 6.0, px, ThemePalette.danger() if warn else ThemePalette.text())
	var sub: String = "%s timer" % String(WaveClock.TIMER_LABELS.get(clock.timer_mode, "Standard"))
	draw_string(face, Vector2(x, top + line_h + 2.0 + face.get_ascent(small)), sub, HORIZONTAL_ALIGNMENT_LEFT,
		size.x - x, small, ThemePalette.text_dim())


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
