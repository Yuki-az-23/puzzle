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
##   runs, "Time 1:23" once the level is over. Dim text (stage.ink, the
##   stage's ink; Dark Stage Phase 2), small font. The auto-pulse ring and
##   bar light in light.solus over a stage.muted track.
##   Auto-pulse level: still ONE line of the same height as the quiet line,
##   so a timed level costs the HUD no extra height (levels 21-25 are timed
##   and must fit 1280x720 and 960x540 like the rest). A ring the height of
##   the line drains as the planning time runs out, with the pulse pictogram
##   in its middle. By design the seconds left are never drawn inside the
##   ring, at any size: they are the number in the text BESIDE the ring: "Auto-pulse in 0:23" / "Next wave in 2" (the break) / "Pulse
##   running". After the text comes the timer setting in dim small print
##   ("Standard timer"), only when the row has room for it beside the text
##   (shows_setting_label(); at font scale 1.0 on the 1280x720 rail it has).
##   In the last WARN_SECONDS the ring and text switch to the warning colour
##   AND a warning triangle replaces the pictogram and the text says "Pulse
##   in 0:08!", so the warning never rests on colour alone. "Paused" is added
##   (except in the compact cue slot, see CUE SLOT) while the clock is held (a menu, the tutorial, a hint or the debug
##   console). Reduced motion: no ring; the pictogram, the same text with the
##   number, and a static bar under the text (bar_rect(), BAR_HEIGHT tall: a
##   BAR_OUTLINE px line.control outline around the track, so the empty
##   track meets 3:1 in every mode), stepping in whole seconds only. The bar
##   sits in the 6 px under the text, so the line keeps its height.
##
## STRIP: in the full form the HUD's header count line gives it the width of
## strip_size() (the widest line it can show, the same all level long), and
## _update_min_size() keeps that width.
##
## COMPACT FORM (`compact`, set by the HUD in its compact layout, where the
## timer sits left of the Pulse button in one 44 px row): one line at
## COMPACT_FONT, with a small ring (or the stopwatch / pictogram) before it and
## never the timer setting; reduced motion draws the same outlined bar under
## the line. The ring, the pictograms and the warning triangle stay. The
## minimum width fits the widest line the timer can show (COMPACT_SAMPLES), so
## the text is never cut; compact_width() tells the HUD that width before it
## chooses between one row and two.
## CUE SLOT (`cue_slot`, portrait HUD, spec 15.30 amendment 2026-11-25):
## while the level's start cue is on the status line, the HUD asks for a
## narrower compact form so the cue gets more of the row. Its minimum width
## then fits only the lines planning shows (cue_samples(): "Planning 00:00";
## on an auto-pulse level "Auto-pulse in 0:00", "Pulse in 0:00!" and the
## break's "Next wave in 9"), not the "(paused)" ones, and a held clock
## leaves "(paused)" out of the compact line (main_text(true) still has
## it). Same text size and line height; the text is still never cut. The
## HUD turns it off when the cue goes. line_layout() / text_rect() report where
## the text, the setting and the bar are drawn (tests check they fit).
## `width_limit` (portrait HUD, 0 = none): when the widest compact line does
## not fit that many px, the compact text gets a smaller size that fits, never
## under UiStyle.MIN_TEXT_PX (360 px wide at font scale 2.0), so the line is
## never cut and never widens the control panel.
##
## TEST HOOK: with `record_draws` on, each redraw fills `draw_log` with what
## _draw() drew for the text and the reduced-motion bar, one Dictionary per
## call: {"kind": "text", "text", "pos", "px", "width"} (width = the measured
## string width), {"kind": "bar_edge", "rect", "color"} (one per outline
## side) and {"kind": "bar_track", "rect", "color"}. Off by default.
##
## Not focusable (the WaveIndicator above the score carries the same facts in
## its accessible text). mouse_filter IGNORE. Sizes follow the font scale;
## call apply_theme() after a settings change. Every text is in the active
## language (I18n, spec 15.22); the compact minimum width is measured on the
## translated sample lines. Right to left (is_layout_rtl(), Hebrew) the line
## is mirrored: the ring / stopwatch leads at the right edge, the bar fills
## from the right.

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const I18n := preload("res://src/systems/i18n.gd")

## Text size of the full form, quiet or counting down.
const SMALL_FONT: int = 13
## Text size of the compact form (UiStyle.MIN_TEXT_PX at font scale 1.0).
const COMPACT_FONT: int = 12
## The countdown turns into a warning from here on (seconds).
const WARN_SECONDS: int = 10
## Reduced motion: height of the static bar, outline included (2 + 2 + 2),
## and the width of its line.control outline (UiStyle.BORDER_CONTROL).
const BAR_HEIGHT: float = 6.0
const BAR_OUTLINE: float = float(UiStyle.BORDER_CONTROL)

## The clock shown (null = nothing shown).
var clock: WaveClock = null
## Compact form: the widest the timer may be (0 = no limit; see the header).
var width_limit: float = 0.0:
	set(value):
		if not is_equal_approx(width_limit, value):
			width_limit = value
			_update_min_size()
			queue_redraw()
## Compact form, portrait: the narrower slot of the cue (see the header).
var cue_slot: bool = false:
	set(value):
		if cue_slot != value:
			cue_slot = value
			_shown_key = ""
			_update_min_size()
			queue_redraw()
## The one-line compact form (see the header).
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			_shown_key = ""
			_update_min_size()
			queue_redraw()

## Test hook (see the header): record the drawn text and bar in draw_log.
var record_draws: bool = false
var draw_log: Array[Dictionary] = []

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
	tooltip_text = main_text(true)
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
## In the cue slot a held clock's line has no "(paused)" unless `full`.
func main_text(full: bool = false) -> String:
	if clock == null:
		return ""
	var text: String = ""
	if is_auto():
		match clock.phase:
			WaveClock.PHASE_BREAK:
				text = I18n.t("Next wave in %d") % maxi(1, clock.break_seconds_left())
			WaveClock.PHASE_PLAN:
				if is_warning():
					text = I18n.t("Pulse in %s!") % WaveClock.clock_text(float(clock.seconds_left()))
				else:
					text = I18n.t("Auto-pulse in %s") % WaveClock.clock_text(float(clock.seconds_left()))
			WaveClock.PHASE_REPLAY:
				text = I18n.t("Pulse running")
			_:
				text = I18n.t("Auto-pulse %s") % WaveClock.clock_text(clock.limit)
	else:
		match clock.phase:
			WaveClock.PHASE_REPLAY:
				text = I18n.t("Replay %s") % WaveClock.clock_text(clock.replay_elapsed)
			WaveClock.PHASE_ENDED:
				text = I18n.t("Time %s") % WaveClock.clock_text(float(clock.totals()["total"]))
			_:
				text = I18n.t("Planning %s") % WaveClock.clock_text(clock.plan_elapsed)
	if clock.held and clock.phase != WaveClock.PHASE_ENDED and (full or not (compact and cue_slot)):
		text = I18n.t("%s (paused)") % text
	return text


## The seconds left as a number ("23"; during the break the length of the
## coming countdown); "" when not counting down. The line shows it in
## main_text() ("Auto-pulse in 0:23"), beside the ring or above the bar.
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


## The widest lines of the compact form (its minimum width fits them all),
## in English; compact_samples() gives them in the active language.
const COMPACT_SAMPLES: Array[String] = [
	"Auto-pulse in 0:00 (paused)", "Next wave in 9 (paused)",
	"Planning 00:00 (paused)", "Replay 00:00 (paused)", "Time 00:00",
]


## COMPACT_SAMPLES in the active language (the same templates as main_text()).
static func compact_samples() -> Array[String]:
	var paused: String = I18n.t("%s (paused)")
	return [
		paused % (I18n.t("Auto-pulse in %s") % "0:00"), paused % (I18n.t("Next wave in %d") % 9),
		paused % (I18n.t("Planning %s") % "00:00"), paused % (I18n.t("Replay %s") % "00:00"),
		I18n.t("Time %s") % "00:00",
	]


## The lines planning shows (the cue slot, see the header), in the active
## language: `auto` an auto-pulse level's, else a quiet level's.
static func cue_samples(auto: bool) -> Array[String]:
	if auto:
		# The break before wave 1 (WaveClock.BREAK_SECONDS) is shown while
		# the cue is up, too.
		return [I18n.t("Auto-pulse in %s") % "0:00", I18n.t("Pulse in %s!") % "0:00", I18n.t("Next wave in %d") % 9]
	return [I18n.t("Planning %s") % "00:00"]


## The width the compact form needs at the current font scale.
func compact_width() -> float:
	return _compact_width_at(_compact_px())


## The compact form's width with its text at `px`.
func _compact_width_at(px: int) -> float:
	var face: Font = ThemePalette.font()
	var widest: float = 0.0
	var samples: Array[String] = compact_samples()
	if cue_slot:
		samples = cue_samples(true) + cue_samples(false) if clock == null else cue_samples(clock.is_auto())
	for sample: String in samples:
		widest = maxf(widest, face.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	return ceilf(_lead_at(px) + 8.0 + widest + 2.0)


func _compact_lead() -> float:
	return _lead_at(_compact_px())


func _lead_at(px: int) -> float:
	return maxf(_ring_at(px), float(px) * 1.1)


func _update_min_size() -> void:
	var face: Font = ThemePalette.font()
	if compact:
		custom_minimum_size = Vector2(compact_width(), _compact_height(face))
		return
	# One line in every state: the countdown costs the HUD no more height
	# than the quiet stopwatch line (the HUD fits every level at 1280x720
	# and 960x540 with either).
	# The HUD's count line sets the width (strip_size()); keep it.
	custom_minimum_size = Vector2(custom_minimum_size.x, ceilf(_line_height()))


## STRIP: the size of the full form on one line of the header's count line
## (Hud's layout): the lead, then the widest line it can show this level
## (compact_samples() / cue_samples() and the line shown now), on an
## auto-pulse level in the full form also the timer setting beside it, at
## most `max_width` (the setting gives way first). The width stays the same all level long, so the line never
## rewraps when the countdown starts. In the compact form it is that form's
## own size (compact_width(), the ring's height), the size it really takes.
func strip_size(max_width: float) -> Vector2:
	var face: Font = ThemePalette.font()
	if compact:
		return Vector2(minf(ceilf(compact_width()), max_width), _compact_height(face))
	var px: int = _small_px()
	var samples: Array[String] = compact_samples() + cue_samples(true) + cue_samples(false)
	samples.append(main_text())
	var widest: float = 0.0
	for sample: String in samples:
		widest = maxf(widest, face.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	var width: float = _lead_at(px) + 8.0 + widest + 2.0
	if not compact and clock != null and is_auto():
		# The timer setting ("Standard timer") beside the text, as
		# _line_layout() places it; cut by `max_width`, it gives way.
		var small: int = maxi(UiStyle.MIN_TEXT_PX, px - 1)
		width += 12.0 + face.get_string_size(_setting_label(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x
	return Vector2(minf(ceilf(width), max_width), ceilf(_line_height()))


## Height of the compact form: its text line, on an auto-pulse level at
## least the ring, or the line plus the reduced-motion bar.
func _compact_height(face: Font) -> float:
	var tall: float = face.get_height(_compact_px()) + 4.0
	if is_auto():
		tall = maxf(_compact_ring(), tall + (BAR_HEIGHT if uses_bar() else 0.0))
	return ceilf(tall)


## Height of the full (non-compact) form, the same with and without auto-pulse:
## the text line plus BAR_HEIGHT, the room the reduced-motion bar takes.
func _line_height() -> float:
	return ThemePalette.font().get_height(_small_px()) + BAR_HEIGHT


func _draw() -> void:
	draw_log.clear()
	if clock == null:
		return
	if compact:
		_draw_compact()
	elif not is_auto():
		_draw_quiet()
	else:
		_draw_line(_small_px(), _full_lead(), size.y, _setting_label())


## The ring of the compact form: 26 px at font scale 1.0, and no taller than
## the line (plus 4) at larger scales, so the countdown keeps the row height.
func _compact_ring() -> float:
	return _ring_at(_compact_px())


func _ring_at(px: int) -> float:
	return maxf(26.0, ThemePalette.font().get_height(px) + 4.0)


## The compact text size: COMPACT_FONT at the font scale, or the largest size
## down to UiStyle.MIN_TEXT_PX whose widest line fits `width_limit`.
func _compact_px() -> int:
	var px: int = ThemePalette.font_size(COMPACT_FONT)
	if width_limit <= 0.0:
		return px
	while px > UiStyle.MIN_TEXT_PX and _compact_width_at(px) > width_limit + 0.5:
		px -= 1
	return px


## Compact: a ring (or the stopwatch / pictogram) at the left, then one
## small line; reduced motion draws a thin bar under it.
func _draw_compact() -> void:
	_draw_line(_compact_px(), _compact_lead(), _compact_ring(), "")


## Where the parts of one auto-pulse line go (local coordinates):
## "text" (the rect of main_text() as drawn), "sub" (the timer setting, ""
## when it is not drawn), "sub_rect", "bar" (the outer rect of the
## reduced-motion bar including its outline; Rect2() without one).
func _line_layout(px: int, lead: float, sub: String) -> Dictionary:
	var face: Font = ThemePalette.font()
	var line_h: float = face.get_height(px)
	var bar_on: bool = is_auto() and uses_bar()
	var top: float = (size.y - line_h) * 0.5
	if bar_on:
		top = maxf(0.0, (size.y - line_h - BAR_HEIGHT) * 0.5)
	var x: float = lead + 8.0
	var text_rect: Rect2 = Rect2(x, top, face.get_string_size(main_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, line_h)
	var shown_sub: String = ""
	var sub_rect: Rect2 = Rect2()
	if not sub.is_empty():
		var small: int = maxi(UiStyle.MIN_TEXT_PX, px - 1)
		var after: float = text_rect.end.x + 12.0
		var sub_w: float = face.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x
		# The setting is shown only when the row has room for it (header).
		if after + sub_w <= size.x:
			shown_sub = sub
			sub_rect = Rect2(after, top, sub_w, line_h)
	var bar: Rect2 = Rect2()
	if bar_on:
		bar = Rect2(x, size.y - BAR_HEIGHT, maxf(10.0, size.x - x - 2.0), BAR_HEIGHT)
	if is_layout_rtl():
		# Right to left (Hebrew): the ring leads at the right edge.
		text_rect.position.x = size.x - text_rect.end.x
		if sub_rect.has_area():
			sub_rect.position.x = size.x - sub_rect.end.x
		if bar.has_area():
			bar.position.x = size.x - bar.end.x
	return {"text": text_rect, "sub": shown_sub, "sub_rect": sub_rect, "bar": bar}


## The layout of the auto-pulse line as drawn now (see _line_layout); {} on
## the quiet line or without a clock.
func line_layout() -> Dictionary:
	if clock == null or not (compact or is_auto()):
		return {}
	if compact:
		return _line_layout(_compact_px(), _compact_lead(), "")
	return _line_layout(_small_px(), _full_lead(), _setting_label())


## True when the timer setting ("Standard timer") is drawn beside the text.
func shows_setting_label() -> bool:
	return not String(line_layout().get("sub", "")).is_empty()


## The outer rect of the reduced-motion bar, outline included (Rect2() when
## there is none).
func bar_rect() -> Rect2:
	return line_layout().get("bar", Rect2()) as Rect2


## The colour of the reduced-motion bar's outline (the line.control token).
func bar_outline_color() -> Color:
	return UiStyle.color(&"line.control")


## The rect of main_text() as drawn on the auto-pulse line (Rect2() on the
## quiet line).
func text_rect() -> Rect2:
	return line_layout().get("text", Rect2()) as Rect2


## "Standard timer", "Long timer", ... for the current timer setting.
func _setting_label() -> String:
	return I18n.t("%s timer") % WaveClock.timer_label(clock.timer_mode)


## Width of the ring slot of the full form (the ring is as tall as the line).
func _full_lead() -> float:
	return maxf(size.y, float(_small_px()) * 1.1)


## One line: a ring of diameter `ring` (or the pictogram / stopwatch) in a
## lead of width `lead`, then main_text() at `px`, then `sub` in dim small
## print when it fits. Used by the compact form and by the full form on an
## auto-pulse level. The ring holds the pulse pictogram (the warning triangle
## in the last WARN_SECONDS); the seconds left are in the text beside it.
## Reduced motion: no ring, the pictogram, and the outlined static bar along
## the bottom.
func _draw_line(px: int, lead: float, ring: float, sub: String) -> void:
	var face: Font = ThemePalette.font()
	var warn: bool = is_warning()
	var auto: bool = is_auto()
	var color: Color = (ThemePalette.danger() if warn else UiStyle.color(&"light.solus")) if auto else UiStyle.color(&"stage.ink")
	var center: Vector2 = Vector2(size.x - lead * 0.5 if is_layout_rtl() else lead * 0.5, size.y * 0.5)
	if auto and not uses_bar():
		var radius: float = ring * 0.5 - 2.0
		var width: float = maxf(2.5, radius * 0.2) * (1.5 if warn else 1.0)
		draw_arc(center, radius, 0.0, TAU, 40, UiStyle.color(&"stage.muted"), maxf(2.0, width * 0.5), true)
		var fraction: float = shown_fraction()
		if fraction > 0.0:
			var start: float = -PI * 0.5
			draw_arc(center, radius, start, start + TAU * fraction, maxi(8, roundi(56.0 * fraction)), color, width, true)
		# The warning is never colour alone: the triangle replaces the pictogram.
		_draw_pictogram(center, radius * 0.55, color, warn)
	elif auto:
		_draw_pictogram(center, lead * 0.4, color, warn)
	else:
		_draw_stopwatch(center + Vector2(0.0, 1.0), lead * 0.38, color)
	var layout: Dictionary = _line_layout(px, lead, sub)
	var rect: Rect2 = layout["text"] as Rect2
	var ink: Color = ThemePalette.danger() if warn else (ThemePalette.text() if auto else UiStyle.color(&"stage.ink"))
	var base: float = rect.position.y + face.get_ascent(px)
	draw_string(face, Vector2(rect.position.x, base), main_text(), HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - rect.position.x), px, ink)
	_log_text(face, main_text(), Vector2(rect.position.x, base), px)
	var shown_sub: String = String(layout["sub"])
	if not shown_sub.is_empty():
		var sub_rect: Rect2 = layout["sub_rect"] as Rect2
		var small: int = maxi(UiStyle.MIN_TEXT_PX, px - 1)
		draw_string(face, Vector2(sub_rect.position.x, base), shown_sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - sub_rect.position.x, small, UiStyle.color(&"stage.ink"))
		_log_text(face, shown_sub, Vector2(sub_rect.position.x, base), small)
	var bar: Rect2 = layout["bar"] as Rect2
	if bar.has_area():
		_draw_bar(bar, color)


## The reduced-motion bar: a BAR_OUTLINE px line.control frame (>= 3:1 on
## the panel in every mode, so the empty track is visible) around a
## signal.off track, filled to shown_fraction() in `color`.
func _draw_bar(bar: Rect2, color: Color) -> void:
	var edge: Color = bar_outline_color()
	var o: float = BAR_OUTLINE
	var sides: Array[Rect2] = [
		Rect2(bar.position, Vector2(bar.size.x, o)),
		Rect2(bar.position.x, bar.end.y - o, bar.size.x, o),
		Rect2(bar.position.x, bar.position.y + o, o, bar.size.y - o * 2.0),
		Rect2(bar.end.x - o, bar.position.y + o, o, bar.size.y - o * 2.0),
	]
	for side: Rect2 in sides:
		draw_rect(side, edge, true)
		if record_draws:
			draw_log.append({"kind": "bar_edge", "rect": side, "color": edge})
	var track: Rect2 = bar.grow(-o)
	draw_rect(track, UiStyle.color(&"signal.off"), true)
	if record_draws:
		draw_log.append({"kind": "bar_track", "rect": track, "color": UiStyle.color(&"signal.off")})
	var fraction: float = shown_fraction()
	if fraction > 0.0:
		var filled: float = track.size.x * fraction
		var start: float = track.end.x - filled if is_layout_rtl() else track.position.x
		draw_rect(Rect2(start, track.position.y, filled, track.size.y), color, true)


## Test hook: logs one drawn string (see the header).
func _log_text(face: Font, text: String, pos: Vector2, px: int) -> void:
	if record_draws:
		draw_log.append({"kind": "text", "text": text, "pos": pos, "px": px,
			"width": face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x})


## Normal levels: stopwatch + one dim line.
func _draw_quiet() -> void:
	var face: Font = ThemePalette.font()
	var px: int = _small_px()
	var icon: float = float(px) * 1.1
	var mid: float = size.y * 0.5
	# Right to left (Hebrew) the stopwatch leads at the right edge and the
	# text ends left of it.
	var rtl: bool = is_layout_rtl()
	var icon_x: float = size.x - icon * 0.5 - 1.0 if rtl else icon * 0.5 + 1.0
	_draw_stopwatch(Vector2(icon_x, mid + 1.0), icon * 0.42, UiStyle.color(&"stage.ink"))
	var base: float = mid + (face.get_ascent(px) - face.get_descent(px)) * 0.5
	draw_string(face, Vector2(0.0 if rtl else icon + 8.0, base), main_text(),
		HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - icon - 8.0), px, UiStyle.color(&"stage.ink"))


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
