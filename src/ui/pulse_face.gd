extends RefCounted
## PulseFace: the wave countdown on the Pulse button (spec 15.34 / 15.36
## draft, design docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md
## Part D). It took over from the HUD's separate wave timer (PulseTimer):
## the time left and a thin line that drains are part of Pulse itself.
##
##     const PulseFace := preload("res://src/ui/pulse_face.gd")
##     var face: PulseFace = PulseFace.new()
##     face.attach(pulse_button)      # after HudIcons.attach_with_word()
##     face.revealed = true           # HudReveal's &"PulseTimer"
##     face.clock = pacer.clock       # the board's WavePacer sets it ...
##     face.refresh()                 # ... and calls this every frame (cheap)
##
## PURE RULES (static, plain values)
##   state(seconds_left, limit, held, replay, timer_off, reduced_motion)
##     -> {&"time": "0:42" ("" when off, with no limit or in the replay),
##         &"mark": "" / "!" in the last WARN_SECONDS / "‖" while held (held
##                  wins; the warning shape stays),
##         &"warn": true in the last WARN_SECONDS,
##         &"line": the fraction of the countdown left, 0-1; under reduced
##                  motion in whole seconds (41.6 of 60 -> 42/60); -1 for no
##                  line,
##         &"word": "Pulse", or "Skip" in the replay (English; the view
##                  translates it)}
##   time_line(state)  the time line as drawn: "0:42", "0:08!", "‖ 0:42", ""
##   time_size() / time_width() / face_width() / time_samples()  the
##                     reserved line's size: the widest time line Pulse can
##                     show ("‖ 10:00", "10:00!" and "‖ 0:10" with the
##                     warning triangle) in TIME_PX mono, plus the gap and
##                     the line under it. The triangle is part of a line's
##                     width whenever the state warns (face_width()), held
##                     too, exactly as _paint() draws it
##   Every size takes a control scale (BoardLayout, E1: the controls are held
##   back at a large font scale before one would leave the screen); without
##   one, or with 0, it follows the font scale. pulse_size() is what Pulse
##   needs at a scale for its icon, its word and the time, and word_px() the
##   largest type of its word that fits a given Pulse (0: none does, the icon
##   stands alone over the time, which is the information)
##
## THE VIEW (an instance; not a node; `control_scale` is its scale, set by
## the HUD). attach() connects to the button's
## `draw` signal after HudIcons, which draws the icon and the word, and
## reserves the time line under them with HudIcons.set_sub_line(): its width
## counts in Pulse's minimum width whether the time shows or not, so Pulse
## keeps its width between planning and the replay; while the time shows the
## icon and the word move up. It draws, in the button's own ink
## (HudIcons.ink_of(), on.stage on the filled pill):
##   - the time line in mono, centred, in the reserved line;
##   - in the last WARN_SECONDS a small warning triangle before it and "!"
##     after it, and the line drawn heavier: shape, never colour alone. The
##     warn colour is not used on the pill: status.warn on stage.fill is
##     under 3:1;
##   - the line along the pill's bottom edge, inset from the round ends: a
##     faint track and the part left over it. LookLevel.pulse_line() decides
##     its look: it drains (Full, Light), steps in whole seconds (reduced
##     motion; the step comes from the setting itself, so it also steps in
##     high contrast), and in high contrast the track has a TRACK_OUTLINE px
##     line.control outline (outline_color(): Pulse's own ink where
##     line.control would not reach 3:1 on Pulse's fill, as in high contrast,
##     where both are white). No pulsing, no flashing.
## Nothing is drawn while `revealed` is false (HudReveal: on every level
## unless the timer setting is Off), with the timer setting Off (no time, no
## line: Pulse shows its word only), once the level is over, and in the
## replay (Pulse is "Skip" there, set by the HUD).
## The break between waves shows the full time and a full line.
##
## SPEECH: Pulse's accessible name never changes with the seconds; WavePacer
## speaks the countdown at the wave start and at 10 and 5 s, as before.
##
## TEST HOOK: with `record_draws` on, each redraw fills `draw_log`:
## {"kind": "time", "text", "pos", "px", "width"}, {"kind": "warn_shape",
## "rect"}, {"kind": "track", "rect", "color"}, {"kind": "line", "rect",
## "color"} and, in high contrast, {"kind": "track_edge", "rect", "color"}
## (one per outline side). Off by default.

const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")

## The warning starts with this many seconds left (shown time 0:10).
const WARN_SECONDS: float = 10.0
## Text size of the time before the font scale (mono).
const TIME_PX: int = 12
## The side padding of Pulse's box (UiStyle, BUTTON_PULSE).
const SIDE_PAD: float = 16.0
## The line's height, its gap under the time and its distance from the
## pill's bottom edge, before the font scale (small_px(): never floored at
## 8 like UiStyle.px(), whose floor made 2 + 3 + 4 into 24 and pushed the
## word above the pill).
const LINE_PX: int = 3
const LINE_GAP_PX: int = 2
const LINE_BOTTOM_PX: int = 4
## The line keeps this share of the pill's height away from each round end.
const LINE_INSET_SHARE: float = 0.45
## Width of the track's outline in high contrast.
const TRACK_OUTLINE: int = UiStyle.BORDER_CONTROL
## The track of a quiet Pulse in high contrast (3:1 on black).
const BAR_ALPHA: float = 0.42
## The marks.
const MARK_WARN: String = "!"
const MARK_HELD: String = "‖"
## The least type of Pulse's word: smaller, and the icon stands alone.
const WORD_MIN_PX: int = 14
## The meta on the Pulse button that holds its face (read by tests and by
## the pseudo-locale sweep).
const META: StringName = &"pulse_face"

## Emitted when the time line is reserved or freed (its width counts in
## Pulse's minimum width): the HUD lays itself out again.
signal reserve_changed

## Set by the HUD from HudReveal (&"PulseTimer").
var revealed: bool = false:
	set(value):
		if revealed != value:
			revealed = value
			_shown_key = "-"
## The scale of the time and its line (see THE VIEW); 0: the font scale.
var control_scale: float = 0.0:
	set(value):
		if not is_equal_approx(control_scale, value):
			control_scale = value
			_shown_key = "-"
var clock: WaveClock = null
var button: Button = null
var record_draws: bool = false
var draw_log: Array[Dictionary] = []

var _shown_key: String = "-"
var _reserve: Vector2 = Vector2.ZERO
var _state: Dictionary = {}


# ----------------------------------------------------------------------------
# Pure rules
# ----------------------------------------------------------------------------

## What the face shows (header, PURE RULES).
static func state(seconds_left: float, limit: float, held: bool, replay: bool, timer_off: bool, reduced_motion: bool) -> Dictionary:
	var out: Dictionary = {&"time": "", &"mark": "", &"warn": false, &"line": -1.0, &"word": "Skip" if replay else "Pulse"}
	if replay or timer_off or limit <= 0.0 or not is_finite(seconds_left):
		return out
	var left: float = clampf(seconds_left, 0.0, limit)
	var whole: int = ceili(left - 0.0001)
	var warn: bool = float(whole) <= WARN_SECONDS
	out[&"time"] = WaveClock.clock_text(float(whole))
	out[&"warn"] = warn
	out[&"mark"] = MARK_HELD if held else (MARK_WARN if warn else "")
	out[&"line"] = clampf((float(whole) if reduced_motion else left) / limit, 0.0, 1.0)
	return out


## The time line as drawn ("0:42", "0:08!", "‖ 0:42"; "" for no time).
static func time_line(face_state: Dictionary) -> String:
	var time: String = String(face_state.get(&"time", ""))
	if time.is_empty():
		return ""
	var mark: String = String(face_state.get(&"mark", ""))
	if mark == MARK_HELD:
		return "%s %s" % [MARK_HELD, time]
	return time + mark


## The widest time lines Pulse can show (minutes up to 10), as face states
## ({time, mark, warn}): held, warning, and held in the warning (the line
## "‖ 0:10" with the triangle).
static func time_samples() -> Array[Dictionary]:
	return [
		{&"time": "10:00", &"mark": MARK_HELD, &"warn": false},
		{&"time": "10:00", &"mark": MARK_WARN, &"warn": true},
		{&"time": "0:10", &"mark": MARK_HELD, &"warn": true},
		{&"time": "0:00", &"mark": MARK_HELD, &"warn": true},
		{&"time": "0:00", &"mark": MARK_WARN, &"warn": true},
	]


## The scale a size is asked at: `scale`, or the font scale with 0.
static func _at(scale: float) -> float:
	return scale if scale > 0.0 else UiStyle.font_scale()


static func time_px(scale: float = 0.0) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, roundi(float(TIME_PX) * _at(scale)))


static func time_font() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_BOLD)


## The side of the warning triangle and its gap before the time.
static func warn_shape_side(scale: float = 0.0) -> float:
	return roundf(float(time_px(scale)) * 0.8)


static func warn_shape_gap(scale: float = 0.0) -> float:
	return roundf(float(time_px(scale)) * 0.3)


## Width of `line` as drawn, the warning triangle included when `warn` is
## true or the line ends with the warning mark.
static func time_width(line: String, warn: bool = false, scale: float = 0.0) -> float:
	var width: float = ceilf(time_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, time_px(scale)).x)
	if warn or line.ends_with(MARK_WARN):
		width += warn_shape_side(scale) + warn_shape_gap(scale)
	return width


## Width of a face state's time line as _paint() draws it: the triangle
## whenever the state warns, also while held ("‖ 0:08").
static func face_width(face_state: Dictionary, scale: float = 0.0) -> float:
	return time_width(time_line(face_state), bool(face_state.get(&"warn", false)), scale)


## The reserved line under Pulse's icon and word: the widest sample, and the
## time's height plus the line under it.
static func time_size(scale: float = 0.0) -> Vector2:
	var widest: float = 0.0
	for sample: Dictionary in time_samples():
		widest = maxf(widest, face_width(sample, scale))
	var tall: float = ceilf(time_font().get_height(time_px(scale))) + float(small_px(LINE_GAP_PX, scale) + small_px(LINE_PX, scale) + small_px(LINE_BOTTOM_PX, scale))
	return Vector2(widest, tall)


## The type of Pulse's `word` in a Pulse `size` large (pure): the heading
## step at the control scale, smaller where the width or the height (with
## the time under it, `with_time`) asks for it; 0 when even WORD_MIN_PX does
## not fit and the icon stands alone.
static func word_px(word: String, size: Vector2, scale: float, with_time: bool) -> int:
	var px: int = maxi(WORD_MIN_PX, UiStyle.type_px_at(&"heading", scale))
	while px >= WORD_MIN_PX:
		var need: Vector2 = _need(word, px, scale, with_time)
		if need.x <= size.x + 0.5 and need.y <= size.y + 0.5:
			return px
		px -= 1
	return 0


## What Pulse needs at a control scale (pure) for its icon, `word` and the
## time, as large as word_px() may make the word at least.
static func pulse_size(word: String, scale: float, with_time: bool = true) -> Vector2:
	return _need(word, WORD_MIN_PX if scale <= 1.0 else roundi(float(WORD_MIN_PX) * scale), scale, with_time)


## The room of the icon and `word` in `px` (HudIcons' word form), the time
## under them and the button's side padding.
static func _need(word: String, px: int, scale: float, with_time: bool) -> Vector2:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	var icon: float = roundf(float(px) * HudIcons.WORD_ICON_SHARE)
	var line: float = icon + roundf(float(px) * HudIcons.WORD_GAP_SHARE) + ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	var time: Vector2 = time_size(scale) if with_time else Vector2.ZERO
	return Vector2(ceilf(maxf(line, time.x)) + 2.0 * SIDE_PAD, maxf(icon, ceilf(font.get_height(px))) + time.y)


# ----------------------------------------------------------------------------
# The view
# ----------------------------------------------------------------------------

## Draws on `p_button` from now on (after HudIcons' own drawing).
func attach(p_button: Button) -> void:
	button = p_button
	button.set_meta(META, self)
	button.draw.connect(_paint)
	_shown_key = "-"


## Re-reads the clock; reserves or frees the time line, redraws on a change.
func refresh() -> void:
	if button == null or not is_instance_valid(button):
		return
	_state = current_state()
	var reserve: Vector2 = time_size(control_scale) if has_time() else Vector2.ZERO
	var shown: bool = not String(_state[&"time"]).is_empty()
	var key: String = "%s|%s|%s|%s" % [str(reserve), time_line(_state), str(_state[&"warn"]), _line_key()]
	if key == _shown_key:
		return
	_shown_key = key
	var moved: bool = not _reserve.is_equal_approx(reserve)
	_reserve = reserve
	HudIcons.set_sub_line(button, reserve, shown)
	button.queue_redraw()
	if moved:
		reserve_changed.emit()


## Re-reads the font scale (the reserved size) on a theme change.
func apply_theme() -> void:
	_shown_key = "-"
	refresh()


## True while the countdown has its place on Pulse: revealed, the timer
## setting on and the level not over (also during the replay, so Pulse
## keeps its width).
func has_time() -> bool:
	return revealed and is_auto()


## True when the clock counts down to an auto-pulse.
func is_auto() -> bool:
	return clock != null and clock.is_auto() and clock.phase != WaveClock.PHASE_ENDED


## The face's state now (state() over the clock); no time while not
## has_time().
func current_state() -> Dictionary:
	var replay: bool = clock != null and clock.phase == WaveClock.PHASE_REPLAY
	if clock == null or not has_time():
		return state(0.0, 0.0, false, replay, true, false)
	return state(clock.time_left(), clock.limit, clock.held, replay, false, ThemePalette.reduced_motion())


## The time line on Pulse now ("" when none).
func time_line_text() -> String:
	return time_line(current_state())


## Texts the face draws (the pseudo-locale sweep reads them): Pulse's word
## (drawn by HudIcons) and the time line.
func drawn_texts() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if button != null:
		out.append(HudIcons.word_of(button))
	out.append(time_line_text())
	return out


## Where the line (its track) is drawn on the button; Rect2() without one.
func track_rect() -> Rect2:
	if button == null or float(current_state()[&"line"]) < 0.0:
		return Rect2()
	var area: Vector2 = button.size
	var inset: float = roundf(area.y * LINE_INSET_SHARE)
	var tall: float = float(small_px(LINE_PX, control_scale))
	return Rect2(inset, area.y - float(small_px(LINE_BOTTOM_PX, control_scale)) - tall, maxf(0.0, area.x - inset * 2.0), tall)


## The colour of the track's outline on a Pulse filled with `fill`:
## line.control (spec Part D), or Pulse's ink (on.stage) where line.control
## would be under 3:1 on the fill (high contrast: both are white).
static func outline_color(fill: Color, hc: bool) -> Color:
	var mode: StringName = UiStyle.color_blind_mode()
	var edge: Color = UiStyle.color_for(&"line.control", hc, mode)
	if UiStyle.contrast_ratio(edge, fill) >= 3.0:
		return edge
	return UiStyle.color_for(&"on.stage", hc, mode)


## The line's look for the current settings (LookLevel.pulse_line()).
static func line_look() -> StringName:
	return LookLevel.pulse_line(LookLevel.of_settings(ThemePalette.settings()))


## The fill the face stands on: the filled pill's light, or the black glass of
## a quiet Pulse (Hud, QUIET PULSE).
func _ground() -> Color:
	var box: GlassPillBox = button.get_theme_stylebox(&"normal") as GlassPillBox
	return box.fill if box != null else UiStyle.color(&"stage.fill")


func _line_key() -> String:
	var line: float = float(_state.get(&"line", -1.0))
	if line < 0.0:
		return "none"
	# The line moves smoothly: about 240 steps over the whole countdown.
	return "%d|%s" % [roundi(line * 240.0), line_look()]


func _paint() -> void:
	if record_draws:
		draw_log.clear()
	var face: Dictionary = current_state()
	var text: String = time_line(face)
	if text.is_empty():
		return
	var ink: Color = HudIcons.ink_of(button)
	var sub: Rect2 = HudIcons.sub_rect(button)
	var font: Font = time_font()
	var px: int = time_px(control_scale)
	var warn: bool = bool(face[&"warn"])
	var width: float = face_width(face, control_scale)
	var x: float = roundf((button.size.x - width) * 0.5)
	if warn:
		var side: float = warn_shape_side(control_scale)
		var top: float = sub.position.y + roundf((font.get_height(px) - side) * 0.5)
		var tri: PackedVector2Array = PackedVector2Array([
			Vector2(x + side * 0.5, top), Vector2(x + side, top + side), Vector2(x, top + side)])
		button.draw_colored_polygon(tri, ink)
		_log({"kind": "warn_shape", "rect": Rect2(x, top, side, side)})
		x += side + warn_shape_gap(control_scale)
	var pos: Vector2 = Vector2(x, sub.position.y + font.get_ascent(px)).round()
	button.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
	_log({"kind": "time", "text": text, "pos": pos, "px": px,
		"width": font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x})
	var track: Rect2 = track_rect()
	if not track.has_area():
		return
	var look: StringName = line_look()
	# On a quiet Pulse, whose own edge is as white as the frame would be, the
	# high contrast track is a grey bar with no frame.
	var framed: bool = look == LookLevel.PULSE_LINE_OUTLINED and _ground() == UiStyle.color(&"stage.fill")
	var track_color: Color = Color(ink, 0.18 if framed or look != LookLevel.PULSE_LINE_OUTLINED else BAR_ALPHA)
	button.draw_rect(track, track_color)
	_log({"kind": "track", "rect": track, "color": track_color})
	var left: Rect2 = Rect2(track.position, Vector2(roundf(track.size.x * float(face[&"line"])), track.size.y))
	var line_color: Color = Color(ink, 0.95 if warn else 0.6)
	if look == LookLevel.PULSE_LINE_OUTLINED:
		line_color = Color(ink, 1.0)
	if left.has_area():
		button.draw_rect(left, line_color)
		_log({"kind": "line", "rect": left, "color": line_color})
	if framed:
		var edge: Color = outline_color(_ground(), UiStyle.high_contrast())
		var t: float = float(TRACK_OUTLINE)
		var outer: Rect2 = track.grow(t)
		for side_rect: Rect2 in [
				Rect2(outer.position, Vector2(outer.size.x, t)),
				Rect2(outer.position.x, outer.end.y - t, outer.size.x, t),
				Rect2(outer.position.x, outer.position.y + t, t, outer.size.y - t * 2.0),
				Rect2(outer.end.x - t, outer.position.y + t, t, outer.size.y - t * 2.0)]:
			button.draw_rect(side_rect, edge)
			_log({"kind": "track_edge", "rect": side_rect, "color": edge})


func _log(entry: Dictionary) -> void:
	if record_draws:
		draw_log.append(entry)


## A small size of the face (gap, line, bottom distance) at a scale, never
## below 1.
static func small_px(base: int, scale: float = 0.0) -> int:
	return maxi(1, roundi(float(base) * _at(scale)))
