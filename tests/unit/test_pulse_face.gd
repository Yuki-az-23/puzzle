extends "res://tests/test_base.gd"
## The Pulse face (src/ui/pulse_face.gd, spec 15.34 / 15.36, Part D):
## the countdown's pure rules (state(), the time line's text) and
## that the time and its mark fit the bare Pulse face (no word) at its
## narrowest, 96 px, in every language. The last test took over the rule of
## test_pulse_timer_cue's test_cue_slot_fits_every_planning_line_in_every_language
## (the timer's line was never cut): the countdown is now on Pulse.

const PulseFace := preload("res://src/ui/pulse_face.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")


func test_warn_seconds_is_ten() -> void:
	assert_eq(PulseFace.WARN_SECONDS, 10.0)


func test_running_shows_the_time_and_no_mark() -> void:
	var s: Dictionary = PulseFace.state(42.0, 60.0, false, false, false, false)
	assert_eq(s[&"time"], "0:42")
	assert_eq(s[&"mark"], "")
	assert_false(bool(s[&"warn"]))
	assert_near(float(s[&"line"]), 42.0 / 60.0)
	assert_eq(s[&"word"], "Pulse")


func test_last_ten_seconds_warn_with_a_mark() -> void:
	var s: Dictionary = PulseFace.state(8.0, 60.0, false, false, false, false)
	assert_eq(s[&"time"], "0:08")
	assert_eq(s[&"mark"], "!")
	assert_true(bool(s[&"warn"]), "the warning is on")
	var edge: Dictionary = PulseFace.state(10.0, 60.0, false, false, false, false)
	assert_true(bool(edge[&"warn"]) and edge[&"mark"] == "!", "10 s left is in the warning")
	var before: Dictionary = PulseFace.state(10.5, 60.0, false, false, false, false)
	assert_false(bool(before[&"warn"]), "10.5 s left (shown 0:11) is not")
	assert_eq(before[&"time"], "0:11")


func test_held_shows_the_held_mark() -> void:
	var s: Dictionary = PulseFace.state(42.0, 60.0, true, false, false, false)
	assert_eq(s[&"mark"], "‖")
	assert_eq(s[&"time"], "0:42")
	var late: Dictionary = PulseFace.state(6.0, 60.0, true, false, false, false)
	assert_eq(late[&"mark"], "‖", "held beats the warning mark")
	assert_true(bool(late[&"warn"]), "the warning shape stays while held")


## Audit A6: held in the last 10 s the line is "‖ 0:08" and the warning
## triangle is drawn before it (held wins the mark, the shape stays). Its
## width counts the triangle, so the line is centred and reserved as drawn.
func test_held_in_the_last_seconds_counts_the_triangle() -> void:
	var late: Dictionary = PulseFace.state(8.0, 60.0, true, false, false, false)
	assert_eq(PulseFace.time_line(late), "‖ 0:08")
	var shape: float = PulseFace.warn_shape_side() + PulseFace.warn_shape_gap()
	assert_near(PulseFace.face_width(late), PulseFace.time_width("‖ 0:08") + shape, "the triangle is part of the width")
	assert_near(PulseFace.face_width(late), PulseFace.time_width("‖ 0:08", true))
	var running: Dictionary = PulseFace.state(42.0, 60.0, true, false, false, false)
	assert_near(PulseFace.face_width(running), PulseFace.time_width("‖ 0:42"), "held with no warning: no triangle")
	var held_warn: bool = false
	for sample: Dictionary in PulseFace.time_samples():
		if sample[&"mark"] == PulseFace.MARK_HELD and bool(sample[&"warn"]):
			held_warn = true
	assert_true(held_warn, "the samples hold a held line in the warning")
	assert_true(PulseFace.face_width(late) <= PulseFace.time_size().x + 0.5, "and it fits the reserved width")


func test_replay_is_skip_with_no_time() -> void:
	var s: Dictionary = PulseFace.state(42.0, 60.0, false, true, false, false)
	assert_eq(s[&"word"], "Skip")
	assert_eq(s[&"time"], "")
	assert_eq(s[&"mark"], "")
	assert_near(float(s[&"line"]), -1.0)


func test_timer_off_has_no_time_and_no_line() -> void:
	var s: Dictionary = PulseFace.state(42.0, 60.0, false, false, true, false)
	assert_eq(s[&"time"], "")
	assert_near(float(s[&"line"]), -1.0)
	assert_eq(s[&"word"], "Pulse")
	var no_limit: Dictionary = PulseFace.state(0.0, 0.0, false, false, false, false)
	assert_eq(no_limit[&"time"], "", "no countdown without a limit")
	assert_near(float(no_limit[&"line"]), -1.0)


func test_reduced_motion_steps_in_whole_seconds() -> void:
	var s: Dictionary = PulseFace.state(41.6, 60.0, false, false, false, true)
	assert_near(float(s[&"line"]), 42.0 / 60.0)
	assert_eq(s[&"time"], "0:42")
	var smooth: Dictionary = PulseFace.state(41.6, 60.0, false, false, false, false)
	assert_near(float(smooth[&"line"]), 41.6 / 60.0)


func test_minutes_and_bounds() -> void:
	assert_eq(PulseFace.state(90.0, 90.0, false, false, false, false)[&"time"], "1:30")
	assert_near(float(PulseFace.state(90.0, 90.0, false, false, false, false)[&"line"]), 1.0)
	var zero: Dictionary = PulseFace.state(0.0, 60.0, false, false, false, false)
	assert_eq(zero[&"time"], "0:00")
	assert_near(float(zero[&"line"]), 0.0)


func test_time_line_text() -> void:
	assert_eq(PulseFace.time_line(PulseFace.state(42.0, 60.0, false, false, false, false)), "0:42")
	assert_eq(PulseFace.time_line(PulseFace.state(8.0, 60.0, false, false, false, false)), "0:08!")
	assert_eq(PulseFace.time_line(PulseFace.state(42.0, 60.0, true, false, false, false)), "‖ 0:42")
	assert_eq(PulseFace.time_line(PulseFace.state(42.0, 60.0, false, true, false, false)), "")


## Pulse's word is as large as its place allows: smaller in a smaller Pulse,
## at its least WORD_MIN_PX, and gone (0) where even that does not fit; the
## place it asks for (pulse_size()) always has room for it.
func test_the_word_takes_the_type_its_place_allows() -> void:
	var wide: int = PulseFace.word_px("Pulse", Vector2(300.0, 80.0), 1.0, true)
	assert_eq(wide, UiStyle.type_px_at(&"heading", 1.0), "the heading's type where there is room")
	var last: int = wide
	for width: float in [150.0, 120.0, 110.0, 100.0, 90.0, 80.0, 60.0] as Array[float]:
		var px: int = PulseFace.word_px("Pulse", Vector2(width, 56.0), 1.0, true)
		assert_true(px <= last, "%.0f wide: %d after %d" % [width, px, last])
		assert_true(px == 0 or px >= PulseFace.WORD_MIN_PX, "%.0f wide: %d" % [width, px])
		last = px
	assert_eq(last, 0, "60 wide: the icon alone")
	for scale: float in [0.8, 1.0, 1.5, 2.0] as Array[float]:
		for timed: bool in [true, false] as Array[bool]:
			assert_true(PulseFace.word_px("Pulse", PulseFace.pulse_size("Pulse", scale, timed), scale, timed) >= PulseFace.WORD_MIN_PX,
				"scale %.1f, time %s: what it asks for is enough" % [scale, timed])


func test_look_level_decides_the_line() -> void:
	assert_eq(LookLevel.pulse_line(LookLevel.FULL), LookLevel.PULSE_LINE_DRAIN)
	assert_eq(LookLevel.pulse_line(LookLevel.LIGHT), LookLevel.PULSE_LINE_DRAIN)
	assert_eq(LookLevel.pulse_line(LookLevel.REDUCED), LookLevel.PULSE_LINE_STEP)
	assert_eq(LookLevel.pulse_line(LookLevel.CONTRAST), LookLevel.PULSE_LINE_OUTLINED)


func test_the_time_and_mark_fit_the_pulse_face_in_every_language_at_96_px() -> void:
	var theme: Theme = UiStyle.build_theme()
	var box: StyleBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_PULSE)
	var margins: float = box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var reserve: Vector2 = PulseFace.time_size()
		assert_true(reserve.x > 0.0 and reserve.y > 0.0, "%s: the time line has a size" % code)
		for sample: Dictionary in PulseFace.time_samples():
			assert_true(PulseFace.face_width(sample) <= reserve.x + 0.5,
				"%s: \"%s\" fits the reserved %.0f px" % [code, PulseFace.time_line(sample), reserve.x])
		assert_true(reserve.x + margins <= float(BoardLayout.PULSE_MIN_W) + 0.5,
			"%s: the bare face (time %.0f + margins %.0f) fits %d px" % [code, reserve.x, margins, BoardLayout.PULSE_MIN_W])
	I18n.apply(I18n.ENGLISH)
	I18n.clear_cache()


## Spec Part D asks for a line.control outline; in high contrast line.control
## and Pulse's fill (stage.fill) are both white, so the outline falls back to
## Pulse's own ink (on.stage) and always reaches 3:1 on the fill.
func test_track_outline_reaches_three_to_one_on_pulse() -> void:
	for hc: bool in [false, true]:
		var fill: Color = UiStyle.color_for(&"stage.fill", hc, UiStyle.color_blind_mode())
		var edge: Color = PulseFace.outline_color(fill, hc)
		assert_true(UiStyle.contrast_ratio(edge, fill) >= 3.0,
			"hc %s: the outline is %.2f:1 on Pulse" % [str(hc), UiStyle.contrast_ratio(edge, fill)])
	var dark: Color = Color("#202020")
	assert_eq(PulseFace.outline_color(dark, true), UiStyle.color_for(&"line.control", true, UiStyle.color_blind_mode()),
		"line.control where it shows")
