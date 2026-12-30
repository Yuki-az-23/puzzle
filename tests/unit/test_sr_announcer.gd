extends "res://tests/test_base.gd"
## SrAnnouncer (src/ui/sr_announcer.gd), ONE TEXT A MOMENT: on the web what the
## game says within one moment reaches the page as one text, because the live
## region has no queue and some screen readers drop lines that come together.
## And the pure rules of its CAPTIONS: how long one stays, its parts, its type,
## its lines on a place of its own, what a press cut, a text cut again. The box
## itself, in a window, is tests/ui/test_shell_smoke.gd's (-- --captions).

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


## A press takes away what waits, unseen. A level whose goal went that way says
## it again when the window turns (testers on the live game, 2026-12-26: a tap on
## the opening caption, then a turn, and the goal never came).
func test_a_press_remembers_what_it_took_away_unseen() -> void:
	var waiting: PackedStringArray = PackedStringArray(["Goal: Observer needs 3.", "You are here: Empty cell."])
	assert_eq(SrAnnouncer.cut_by_press("Level 12: Same Stream.", 1.2, waiting), "Goal: Observer needs 3. You are here: Empty cell.", "what waited")
	assert_eq(SrAnnouncer.cut_by_press("Level 12: Same Stream.", 0.2, waiting), "Level 12: Same Stream. Goal: Observer needs 3. You are here: Empty cell.", "and what had only just come")
	assert_eq(SrAnnouncer.cut_by_press("Level 12: Same Stream.", 1.2, PackedStringArray()), "", "nothing where all of it was seen")
	assert_eq(SrAnnouncer.cut_by_press("Kin placed.", 0.1, PackedStringArray()), "Kin placed.", "a line that had only just come")


func test_a_text_that_a_press_cut_is_unread() -> void:
	var goal: String = "Goal: Observer for Amplitude, row 3, column 3, needs 3 in total."
	_announcer._cut = PackedStringArray(["Kin placed.", "column 3, needs 3 in total. You are here: Empty cell, row 2, column 2."])
	assert_true(_announcer.is_unread(goal), "a press took its end away")
	_announcer._cut = PackedStringArray(["Level 12: Same Stream. " + goal + " You are here: Empty cell."])
	assert_true(_announcer.is_unread(goal), "or all of it")
	_announcer._cut = PackedStringArray(["You are here: Empty cell, row 2, column 2."])
	assert_false(_announcer.is_unread(goal), "its end was shown before the press")
	_announcer._cut = PackedStringArray(["Pulse finished. 3 particles lost, worth 3 in total. Score 0."])
	assert_false(_announcer.is_unread(goal), "what was cut is about something else")
	# What is over is over: a pulse, a screen that opens.
	_announcer._cut = PackedStringArray(["column 3, needs 3 in total."])
	_announcer.drop_captions()
	assert_false(_announcer.is_unread(goal), "a pulse ends it")
	# With the captions off nothing is remembered.
	_announcer._cut = PackedStringArray(["column 3, needs 3 in total."])
	_announcer.toast_enabled = false
	assert_false(_announcer.is_unread(goal), "captions off: nothing was cut")


## The memory holds every press since what was said was last over. It held the
## last four, and one round of the tap cycle on a cell (four more taps) pushed
## the goal's cut out: the turn of the phone then brought no goal (sceptic,
## 2026-12-29).
func test_a_cut_is_remembered_however_many_presses_follow() -> void:
	var goal: String = "Goal: Observer for Amplitude, row 3, column 3, needs 3 in total."
	for more: int in [5, 40]:
		_announcer._cut = SrAnnouncer.with_cut(PackedStringArray(), "Wave 1 of 2. " + goal + " You are here: Empty cell.")
		for press: int in more:
			_announcer._cut = SrAnnouncer.with_cut(_announcer._cut, "Kin placed. Line %d of its answers." % press)
		assert_true(_announcer.is_unread(goal), "%d cuts after the goal's: it is still unread" % more)
		_announcer.drop_captions()
		assert_false(_announcer.is_unread(goal), "until what was said is over")


func test_the_cut_memory_holds_no_text_twice_and_has_an_end() -> void:
	var kept: PackedStringArray = PackedStringArray()
	for round: int in 3:
		for line: String in ["Kin placed.", "Kin faces down.", "Kin faces left.", "Kin faces up.", "Kin taken back."]:
			kept = SrAnnouncer.with_cut(kept, line)
	assert_eq(kept.size(), 5, "three rounds of the tap cycle: each answer once")
	assert_eq(SrAnnouncer.with_cut(kept, ""), kept, "a press that cut nothing adds nothing")
	# The backstop, only against endless growth.
	kept = PackedStringArray()
	for press: int in SrAnnouncer.CUT_KEPT + 3:
		kept = SrAnnouncer.with_cut(kept, "line %d" % press)
	assert_true(SrAnnouncer.CUT_KEPT >= 64, "far more than a level's presses (%d)" % SrAnnouncer.CUT_KEPT)
	assert_eq(kept.size(), SrAnnouncer.CUT_KEPT)
	assert_eq(kept[0], "line 3", "the oldest go")
	assert_eq(kept[-1], "line %d" % (SrAnnouncer.CUT_KEPT + 2), "the newest stays")


## THE PLACE a screen names (the head of the board's leading wing, the status
## line of Settings, the readout of the level list): the box lies on it and
## covers it whole, and stays in the window.
func test_the_box_lies_on_the_place_a_screen_names() -> void:
	var phone: Vector2 = Vector2(752.0, 290.0)
	assert_eq(SrAnnouncer.box_on_place(Rect2(8.0, 8.0, 186.0, 48.0), 33.0, phone), Rect2(8.0, 8.0, 186.0, 48.0), "a text lower than the place: the place itself")
	assert_eq(SrAnnouncer.box_on_place(Rect2(8.0, 8.0, 186.0, 48.0), 54.0, phone), Rect2(8.0, 5.0, 186.0, 54.0), "a higher one grows from the place's middle")
	assert_eq(SrAnnouncer.box_on_place(Rect2(8.0, 8.0, 186.0, 44.0), 96.0, phone), Rect2(8.0, SrAnnouncer.CAPTION_TOP, 186.0, 96.0), "and stays in the window at the top")
	assert_eq(SrAnnouncer.box_on_place(Rect2(16.0, 635.0, 358.0, 21.0), 54.0, Vector2(390.0, 664.0)), Rect2(16.0, 664.0 - SrAnnouncer.CAPTION_TOP - 54.0, 358.0, 54.0), "and at the bottom")
	assert_eq(SrAnnouncer.box_on_place(Rect2(100.0, 300.0, 400.0, 20.0), 60.0, Vector2(800.0, 700.0)), Rect2(100.0, 280.0, 400.0, 60.0), "its middle on the place's")
	for place: Rect2 in [Rect2(8.0, 8.0, 186.0, 48.0), Rect2(16.0, 635.0, 358.0, 21.0), Rect2(48.0, 434.0, 864.0, 94.0)]:
		for text_height: float in [33.0, 54.0, 96.0]:
			var box: Rect2 = SrAnnouncer.box_on_place(place, text_height, Vector2(960.0, 700.0))
			assert_true(box.encloses(place), "the place is covered whole (%s on %s)" % [str(box), str(place)])
			assert_true(box.size.y >= text_height, "and the text has its height")


func test_a_place_too_narrow_to_read_in_is_none() -> void:
	assert_true(SrAnnouncer.is_place(Rect2(8.0, 8.0, 186.0, 48.0)), "a wing's head")
	assert_false(SrAnnouncer.is_place(Rect2()), "no place given")
	assert_false(SrAnnouncer.is_place(Rect2(8.0, 8.0, SrAnnouncer.PLACE_LEAST_WIDTH - 1.0, 48.0)), "too narrow")
	assert_false(SrAnnouncer.is_place(Rect2(8.0, 8.0, 300.0, 0.0)), "a line with no height (an empty status line)")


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


## A PLACE OF ITS OWN, MORE LINES: above the normal type a caption on a place of
## its own has as many whole lines as keep its box within PLACE_SHARE of the
## window's height. At 2.0 the wing's column held two to four words a part, and
## a level's opening took twice as long as before the place was named.
func test_a_place_has_more_lines_where_the_window_has_room() -> void:
	assert_eq(SrAnnouncer.place_lines(280.0, 42.0, 12.0), 3, "568 x 270 at font scale 2.0")
	assert_eq(SrAnnouncer.place_lines(280.0, 32.0, 12.0), 4, "at 1.5")
	assert_eq(SrAnnouncer.place_lines(290.0, 42.0, 12.0), 3, "752 x 290 at 2.0")
	assert_eq(SrAnnouncer.place_lines(390.0, 42.0, 12.0), 4, "844 x 390 at 2.0")
	assert_eq(SrAnnouncer.place_lines(720.0, 21.0, 12.0), SrAnnouncer.PLACE_LINES_MOST, "never more than these")
	assert_eq(SrAnnouncer.place_lines(280.0, 90.0, 12.0), SrAnnouncer.CAPTION_LINES, "never fewer than everywhere else")
	assert_eq(SrAnnouncer.place_lines(280.0, 42.0, 30.0), 2, "the plate's own edges count")
	for view: float in [270.0, 280.0, 290.0, 325.0, 350.0, 390.0, 540.0]:
		for line: float in [16.0, 21.0, 27.0, 32.0, 37.0, 42.0]:
			var lines: int = SrAnnouncer.place_lines(view, line, 12.0)
			assert_true(lines >= SrAnnouncer.CAPTION_LINES and lines <= SrAnnouncer.PLACE_LINES_MOST, "%d lines" % lines)
			assert_true(lines * line + 12.0 <= view * SrAnnouncer.PLACE_SHARE, "%d lines of %.0f px in %.0f px" % [lines, line, view])
			if lines < SrAnnouncer.PLACE_LINES_MOST:
				assert_true((lines + 1) * line + 12.0 > view * SrAnnouncer.PLACE_SHARE, "one more would not fit (%d of %.0f px in %.0f px)" % [lines, line, view])


## MORE LINES are for a narrow column only: a wing's head. The lines of the menus
## are as wide as a caption needs, and there the higher box hid rows and cards.
func test_only_a_narrow_place_has_more_lines() -> void:
	assert_true(SrAnnouncer.is_narrow(154.0, 525.0), "a wing's head at 568 x 270")
	assert_true(SrAnnouncer.is_narrow(268.0, 560.0), "the widest one, at 1280 x 720")
	assert_false(SrAnnouncer.is_narrow(832.0, 560.0), "Settings' footer at 960 x 540")
	assert_false(SrAnnouncer.is_narrow(326.0, 326.0), "the same on an upright phone")
	assert_false(SrAnnouncer.is_narrow(415.0, 525.0), "the level list's readout at 568 x 270 in large type")


## WHOLE OR NOT AT ALL: a box that reaches into the help sentence ends under it.
func test_a_box_covers_a_kept_text_whole_or_not_at_all() -> void:
	var view: Vector2 = Vector2(844.0, 390.0)
	var box: Rect2 = Rect2(8.0, 4.0, 186.0, 168.0)
	assert_eq(SrAnnouncer.cover_whole(box, Rect2(8.0, 97.0, 186.0, 111.0), view), Rect2(8.0, 4.0, 186.0, 204.0 + SrAnnouncer.KEEP_GAP), "down to its last line")
	assert_eq(SrAnnouncer.cover_whole(box, Rect2(8.0, 180.0, 186.0, 56.0), view), box, "it does not reach the text")
	assert_eq(SrAnnouncer.cover_whole(box, Rect2(8.0, 75.0, 186.0, 56.0), view), box, "it covers it already")
	assert_eq(SrAnnouncer.cover_whole(box, Rect2(8.0, 97.0, 186.0, 300.0), view), box, "a text that leaves the window: as it was")
	assert_eq(SrAnnouncer.cover_whole(box, Rect2(), view), box, "no text named")


## ONE TYPE FOR ONE TEXT: a word too wide for the box made its part smaller and
## the next part large again, and the box's height went up and down with it. The
## type is chosen for the whole text: the largest at which its longest word
## stays whole (the box itself: tests/ui/test_shell_smoke.gd).
func test_a_text_has_the_type_its_longest_word_allows() -> void:
	var face: Font = SrAnnouncer.UiStyle.font(SrAnnouncer.UiStyle.WEIGHT_MEDIUM)
	var text: String = "Level 35: Pressure. Wave 1 of 4. Goal: Observer for Amplitude, row 2, column 2, needs 40 in total. Chaos must end in the Equilibrium zone, 40 to 60 percent."
	assert_eq(SrAnnouncer.caption_type("Kin placed. Tap it to turn.", face, 32, 154.0), 32, "short words: the wanted type")
	assert_eq(SrAnnouncer.caption_type(text, face, 16, 154.0), 16, "the normal type in a wing's head")
	var px: int = SrAnnouncer.caption_type(text, face, 32, 154.0)
	assert_true(px < 32 and px >= SrAnnouncer.UiStyle.MIN_TEXT_PX, "smaller for a long word (%d px)" % px)
	assert_true(SrAnnouncer.BalancedText.words_fit(text, face, px, 154.0), "at which every word stays whole")
	assert_false(SrAnnouncer.BalancedText.words_fit(text, face, px + 1, 154.0), "and none larger does that")
	# One type for all of it: the smallest any of its sentences would have alone.
	var least: int = 32
	var types: Dictionary[int, bool] = {}
	for sentence: String in text.split(". ", false):
		var own: int = SrAnnouncer.caption_type(sentence, face, 32, 154.0)
		types[own] = true
		least = mini(least, own)
	assert_true(types.size() > 1, "its sentences alone would differ (%s)" % str(types.keys()))
	assert_eq(px, least, "the text has the smallest of them")
	assert_eq(SrAnnouncer.caption_type("Rindfleischetikettierungsueberwachungsaufgabenuebertragungsgesetz", face, 32, 154.0), SrAnnouncer.UiStyle.MIN_TEXT_PX, "never under the smallest text")


## What the box shows of `waiting` at a width at which `fits` holds: one round
## of _next_caption(). Returns the part; `waiting` and `rest_follows[0]` change.
func _next_part(waiting: PackedStringArray, fits: Callable, rest_follows: Array[bool]) -> String:
	var parts: PackedStringArray = SrAnnouncer.caption_parts(waiting[0], fits)
	rest_follows[0] = parts.size() > 1
	if parts.size() > 1:
		waiting[0] = " ".join(parts.slice(1))
	else:
		waiting.remove_at(0)
	return parts[0]


## A TEXT CUT AGAIN: the part on screen went back as a caption of its own, so
## after a small change of the window's width its last words were parts by
## themselves ("... needs", "18", "in total."). It goes back in front of the rest
## of its own text, and all of that is cut as one text.
func test_a_text_cut_again_is_cut_as_one_text() -> void:
	# No sentence ends in it: every part but the last is as full as it can be.
	var words: PackedStringArray = PackedStringArray()
	for i: int in 60:
		words.append(["one", "two", "three", "four", "five", "six", "seven"][i % 7] + str(i))
	var text: String = " ".join(words)
	var wide: Callable = func(part: String) -> bool: return part.length() <= 48
	for by: int in [1, 2, 5, 9, 14]:
		var narrow: Callable = func(part: String) -> bool: return part.length() <= 48 - by
		var waiting: PackedStringArray = PackedStringArray([text, "Kin placed."])
		var rest_follows: Array[bool] = [false]
		var before: PackedStringArray = PackedStringArray([_next_part(waiting, wide, rest_follows)])
		var shown: String = _next_part(waiting, wide, rest_follows)
		# The window gets narrower while `shown` is on screen.
		waiting = SrAnnouncer.back_in_line(shown, waiting, rest_follows[0])
		rest_follows[0] = false
		var after: PackedStringArray = PackedStringArray()
		while not waiting.is_empty() and after.size() < 80:
			after.append(_next_part(waiting, narrow, rest_follows))
		assert_eq(" ".join(before + after), text + " Kin placed.", "narrower by %d: no word lost, none twice" % by)
		assert_eq(after, SrAnnouncer.caption_parts(shown + " " + " ".join(SrAnnouncer.caption_parts(text, wide).slice(2)), narrow) + PackedStringArray(["Kin placed."]), "what is left of the text is cut as one text, and what waited behind it is still its own")
		var fragments: PackedStringArray = PackedStringArray()
		for at: int in after.size() - 2:
			if after[at].split(" ", false).size() <= 2:
				fragments.append(after[at])
		assert_eq(fragments, PackedStringArray(), "narrower by %d: no part of a word or two in the middle of the text" % by)
	# The last part of a text has no rest: it is cut by itself, and so is the next.
	assert_eq(SrAnnouncer.back_in_line("in total.", PackedStringArray(["Kin placed."]), false), PackedStringArray(["in total.", "Kin placed."]))
	assert_eq(SrAnnouncer.back_in_line("needs 18", PackedStringArray(["in total.", "Kin placed."]), true), PackedStringArray(["needs 18 in total.", "Kin placed."]))
	assert_eq(SrAnnouncer.back_in_line("Kin placed.", PackedStringArray(), false), PackedStringArray(["Kin placed."]))
	assert_eq(SrAnnouncer.back_in_line("Kin placed.", PackedStringArray(), true), PackedStringArray(["Kin placed."]), "nothing waits: nothing follows")


## A PLACE OF ITS OWN: free_place() finds the place with the most text that
## touches nothing that is pressed, and says how many lines it holds.
func test_free_place_touches_nothing_that_is_pressed() -> void:
	var area: Rect2 = Rect2(0.0, 0.0, 400.0, 200.0)
	var heights: Array[float] = [30.0, 50.0]
	var top: Rect2 = Rect2(0.0, 0.0, 400.0, 44.0)
	var side: Rect2 = Rect2(300.0, 60.0, 100.0, 140.0)
	var taken: Array[Rect2] = [top, side]
	var found: Array = SrAnnouncer.free_place(area, taken, heights)
	assert_eq(found, [Rect2(0.0, 150.0, 300.0, 50.0), 2], "beside the control, the lowest")
	assert_eq(SrAnnouncer.free_place(area, taken, heights, true), [Rect2(0.0, 44.0, 300.0, 50.0), 2], "or the highest")
	taken.append(Rect2(0.0, 80.0, 300.0, 120.0))
	assert_eq(SrAnnouncer.free_place(area, taken, heights), [Rect2(0.0, 50.0, 300.0, 30.0), 1], "one line where two have no room")
	assert_eq(SrAnnouncer.free_place(area, taken, heights, false, 2), [Rect2(), 2], "none with the lines asked for")
	taken.append(Rect2(0.0, 44.0, 400.0, 36.0))
	assert_eq(SrAnnouncer.free_place(area, taken, heights), [Rect2(), 2], "none at all")
