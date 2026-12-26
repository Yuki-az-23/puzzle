extends "res://tests/test_base.gd"
## SrAnnouncer (src/ui/sr_announcer.gd), ONE TEXT A MOMENT: on the web what the
## game says within one moment reaches the page as one text, because the live
## region has no queue and some screen readers drop lines that come together.

const SrAnnouncer := preload("res://src/ui/sr_announcer.gd")
const I18n := preload("res://src/systems/i18n.gd")


## The announcer with the page's end replaced by a list.
class Heard:
	extends "res://src/ui/sr_announcer.gd"
	var told: Array[Array] = []

	func _tell_page(text: String, language: StringName) -> void:
		told.append([text, language])


var _announcer: Heard = null


func before_each() -> void:
	super.before_each()
	_announcer = Heard.new()


func after_each() -> void:
	_announcer.free()
	I18n.clear_cache()
	I18n.apply(I18n.ENGLISH)
	super.after_each()


## `count` frames of the announcer's own clock.
func _frames(count: int) -> void:
	for i: int in count:
		if _announcer.is_processing():
			_announcer._process(0.016)


func test_lines_of_one_moment_are_one_text() -> void:
	_announcer._add_to_moment("Level 2: Downstream.")
	_announcer._add_to_moment("New: tap a Kin to turn it.")
	assert_eq(_announcer.told, [], "it waits for what else this moment says")
	_frames(1)
	_announcer._add_to_moment("You are here: Empty cell, row 2, column 2.")
	_frames(1)
	assert_eq(_announcer.told, [["Level 2: Downstream. New: tap a Kin to turn it. You are here: Empty cell, row 2, column 2.", I18n.ENGLISH]])


func test_a_line_waits_two_frames_at_most() -> void:
	_announcer._add_to_moment("One.")
	_frames(2)
	assert_eq(_announcer.told.size(), 1, "told")
	_frames(5)
	assert_eq(_announcer.told.size(), 1, "and only once")
	_announcer._add_to_moment("Two.")
	_frames(2)
	assert_eq(_announcer.told[1][0], "Two.", "a later line is a text of its own")


func test_it_rests_between_two_moments() -> void:
	assert_false(_announcer.is_processing(), "nothing said yet")
	_announcer._add_to_moment("One.")
	assert_true(_announcer.is_processing())
	_frames(2)
	assert_false(_announcer.is_processing(), "it costs no frame while nothing waits")


func test_each_text_has_its_own_language() -> void:
	_announcer._add_to_moment("One.")
	I18n.apply(&"nl")
	_announcer._add_to_moment("Twee.")
	_frames(2)
	assert_eq(_announcer.told, [["One.", I18n.ENGLISH], ["Twee.", &"nl"]], "a voice reads one language at a time")


## A cell's line has no full stop of its own: run together with the next line
## its last number is read as part of that ("column 3 10 seconds left").
func test_each_line_ends_before_the_next_begins() -> void:
	_announcer._add_to_moment("Empty cell, row 3, column 3")
	_announcer._add_to_moment("10 seconds left before the auto-pulse.")
	_frames(2)
	assert_eq(_announcer.told[0][0], "Empty cell, row 3, column 3. 10 seconds left before the auto-pulse.")
	assert_eq(SrAnnouncer.joined(PackedStringArray(["Ready?", "Go!", "Notes:", "one", "two"])), "Ready? Go! Notes: one. two", "only where a mark is missing, and nothing after the last")
	assert_eq(SrAnnouncer.joined(PackedStringArray(["\u05e9\u05e4\u05d4: \u05e2\u05d1\u05e8\u05d9\u05ea", "One."])), "\u05e9\u05e4\u05d4: \u05e2\u05d1\u05e8\u05d9\u05ea. One.", "in any script")
	assert_eq(SrAnnouncer.joined(PackedStringArray()), "")


## CAPTIONS: how long one stays (the box itself: tests/ui/test_shell_smoke.gd).
func test_a_caption_stays_long_enough_to_read() -> void:
	assert_eq(SrAnnouncer.caption_seconds("Kin placed.", false), SrAnnouncer.TOAST_SEC, "a few seconds")
	assert_eq(SrAnnouncer.caption_seconds("Kin placed.", true), SrAnnouncer.CAPTION_LEAST_SEC, "less where the next one waits")
	for more: bool in [false, true]:
		assert_eq(SrAnnouncer.caption_seconds("x".repeat(150), more), 10.0, "15 letters a second")


## What a held key or a tilted stick goes on sending is no new press: it would
## take away the answer that the press has just brought.
func test_only_a_new_press_takes_a_caption_away() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	assert_true(_announcer.is_new_press(key), "a key")
	key.echo = true
	assert_false(_announcer.is_new_press(key), "its repeats")
	key.echo = false
	key.pressed = false
	assert_false(_announcer.is_new_press(key), "its lift")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	assert_true(_announcer.is_new_press(wheel), "the wheel")
	assert_false(_announcer.is_new_press(InputEventMouseMotion.new()), "a movement")
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	var counted: Array[bool] = []
	for push: float in [0.3, 0.6, 0.9, 0.4, 0.8, 0.1, -0.7, -1.0]:
		stick.axis_value = push
		counted.append(_announcer.is_new_press(stick))
	assert_eq(counted, [false, true, false, false, false, false, true, false] as Array[bool], "a stick once a push")
	stick.axis = JOY_AXIS_LEFT_Y
	assert_true(_announcer.is_new_press(stick), "each way of it by itself")


## A level says its goal again after a turn of the window, but not one whose end
## has been on the screen.
func test_a_text_is_unread_until_its_end_was_shown() -> void:
	var goal: String = "Goal: Observer for Amplitude, row 3, column 3, needs 3 in total."
	assert_false(_announcer.is_unread(goal), "nothing waits")
	_announcer._moment_shown = PackedStringArray(["Level 12: Same Stream.", goal])
	assert_true(_announcer.is_unread(goal), "said a moment ago")
	_announcer._moment_shown.clear()
	_announcer._captions = PackedStringArray(["column 3, needs 3 in total. You are here: Empty cell, row 2, column 2."])
	assert_true(_announcer.is_unread(goal), "its end still waits")
	_announcer._captions = PackedStringArray(["total. You are here: Empty cell, row 2, column 2."])
	assert_true(_announcer.is_unread(goal), "its last word too")
	_announcer._captions = PackedStringArray(["You are here: Empty cell, row 2, column 2."])
	assert_false(_announcer.is_unread(goal), "its end was shown")
	# Another sentence may end in the same words, as in Hebrew and Romansh.
	_announcer._captions = PackedStringArray(["Pulse finished. 3 particles lost, worth 3 in total. Score 0."])
	assert_false(_announcer.is_unread(goal), "what waits is about something else")


## What comes next need not wait for the few seconds of a short one, only until
## it could be read.
func test_the_next_caption_waits_only_until_this_one_could_be_read() -> void:
	assert_eq(SrAnnouncer.caption_left("Kin placed.", 0.5), 1.5)
	assert_eq(SrAnnouncer.caption_left("Kin placed.", 3.0), 0.0)
	assert_eq(SrAnnouncer.caption_left("x".repeat(90), 2.0), 4.0)


## The box stands at the end where it covers less of what can be pressed, and
## where that is the same, at the bottom, as subtitles do.
func test_the_box_covers_as_little_of_the_buttons_as_it_can() -> void:
	var top: Rect2 = Rect2(0.0, 0.0, 300.0, 100.0)
	var bottom: Rect2 = Rect2(0.0, 500.0, 300.0, 100.0)
	var low: Array[Rect2] = [Rect2(0.0, 40.0, 50.0, 50.0), Rect2(0.0, 500.0, 300.0, 60.0)]
	assert_true(SrAnnouncer.covers_less_on_top(low, top, bottom), "a small button rather than a large one")
	var high: Array[Rect2] = [Rect2(0.0, 10.0, 300.0, 40.0), Rect2(0.0, 580.0, 300.0, 60.0)]
	assert_false(SrAnnouncer.covers_less_on_top(high, top, bottom), "of a button only the part under the box counts")
	assert_false(SrAnnouncer.covers_less_on_top([] as Array[Rect2], top, bottom), "nothing to press: the bottom")


## A long moment comes part by part, like subtitles: whole sentences while they
## fit, and never a word less than was said.
func test_a_long_caption_comes_in_parts() -> void:
	var fits: Callable = func(text: String) -> bool: return text.length() <= 66
	assert_eq(SrAnnouncer.caption_parts("Kin placed.", fits), PackedStringArray(["Kin placed."]))
	assert_eq(SrAnnouncer.caption_parts("", fits), PackedStringArray())
	assert_eq(SrAnnouncer.caption_parts("Level 2: Downstream. New: tap a Kin to turn it. Goal: Observer for Amplitude, row 3, column 3, needs 3 in total. Ready? You are here: Empty cell, row 2, column 2.", fits),
		PackedStringArray(["Level 2: Downstream. New: tap a Kin to turn it.", "Goal: Observer for Amplitude, row 3, column 3, needs 3 in total.", "Ready? You are here: Empty cell, row 2, column 2."]))


func test_a_sentence_longer_than_a_part_breaks_between_words() -> void:
	var fits: Callable = func(text: String) -> bool: return text.length() <= 20
	var text: String = "One. Goals: O1: Observer for Amplitude, row 7, column 3, needs 16 in total; O2: more. Two."
	var parts: PackedStringArray = SrAnnouncer.caption_parts(text, fits)
	assert_eq(" ".join(parts), text)
	for part: String in parts:
		assert_true(fits.call(part), "'%s'" % part)
	assert_eq(SrAnnouncer.caption_parts("Aufmerksamkeitsschwelle now", fits), PackedStringArray(["Aufmerksamkeitsschwelle", "now"]), "a word that never fits stands alone")
