extends SceneTree
## Headless smoke test of the tap guard (src/ui/tap_guard.gd) through
## main.tscn: a finger that taps twice does what one tap does.
##
##   godot --headless --path . --script res://tests/ui/test_tap_guard_smoke.gd
##
## A finger is what a phone sends: the mouse button the engine makes from the
## touch and the touch itself, at one place, twice, a few frames apart. After
## TapGuard.TWICE_SEC of real time one more tap must act again.
##   THE LESSON   "Got it" on level 16 sends no wave (Pulse lies under it);
##                Next goes one step on.
##   A TILE       picks its piece and does not put it down again; a cell tapped
##                at once after it still takes the piece.
##   THE FLAG     on the title opens the row of flags and picks none.
##   PULSE        does not skip the wave it sends; Skip does not send the next
##                one; an Observer on level 12 does not skip its wave.
##   HELD         a finger (or a key) that stays on Pulse or Skip while the wave
##                goes out or the replay ends lifts from another button than it
##                pressed: it skips nothing and sends nothing; a finger held on
##                an Observer while the clock sends the wave does not skip it.
##   THE LIST     of languages on the board: a double tap on its flag leaves it
##                open; a swipe moves it and picks none; a tap beside it closes
##                it and places, turns, sends nothing; after a finger its flag
##                wears no keyboard ring, after a key it does.
##   A CAPTION    ("Show announcements as text") over Settings: a double tap on it
##                only takes it away, also as it goes by itself and where it has
##                come back at once; a moment later the button is itself again.
##                Held sideways it lies over cells: a finger that rests on it,
##                or slides off it, takes no tap from a cell.
##   SCREENS      "Levels" ends on the level list, not on the title; Back in
##                Settings, held sideways, ends on the board, not on the list.
##   QUESTIONS    an answer of the play data question does not answer the age
##                question; "Reset progress" does not say Yes to itself; a
##                double click on "Reset all controls" only asks.
## SaveManager and SettingsManager are pointed at scratch files. Exit code =
## number of failed checks (99 = the run hung). About 30 s.

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Finger := preload("res://tests/ui/finger.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_tap_guard_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_tap_guard_settings.cfg"
const WATCHDOG_SEC: float = 120.0
const UPRIGHT: Vector2i = Vector2i(402, 679)
const SIDEWAYS: Vector2i = Vector2i(752, 290)


class ErrorCatcher:
	extends Logger
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			messages.append("%s (%s:%d in %s)" % [rationale if not rationale.is_empty() else code, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _saves: Node = null
var _main: Control = null


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(func() -> void:
		print("  FAIL  the run did not finish")
		quit(99))


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
	print("  %s  %s" % ["ok  " if condition else "FAIL", what])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


## Real time, as the guard counts it.
func _pause() -> void:
	await create_timer(TapGuard.TWICE_SEC + 0.1).timeout


func _run() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node("GameEvents")
	_settings = root.get_node("SettingsManager")
	_saves = root.get_node("SaveManager")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	PlayTelemetry.web_override = 0
	await _start(UPRIGHT)
	await _test_the_lesson()
	await _test_the_lesson_steps()
	await _test_a_tile()
	await _test_the_flag()
	await _test_pulse_and_skip()
	await _test_an_observer()
	await _test_held()
	await _test_the_list()
	await _test_a_caption()
	await _test_levels()
	await _test_the_reset_question()
	await _test_the_play_data_question()
	await _start(SIDEWAYS)
	await _test_the_list()
	await _test_fingers_on_a_caption()
	await _test_back_from_settings()
	await _test_reset_all_controls()
	_stop()
	KeyHints.touch_override = -1
	PlayTelemetry.web_override = -1
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(_catcher.messages.is_empty(), "no engine errors %s" % "; ".join(_catcher.messages))
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 98))


## Main anew in a phone's window.
func _start(window: Vector2i, touch: int = 1) -> void:
	_stop()
	KeyHints.touch_override = touch
	(KeyHints.shared() as KeyHints).reset()
	root.size = window
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(_main)
	await _frames(4)


func _stop() -> void:
	if _main != null and is_instance_valid(_main):
		_main.free()
	_main = null


func _screen_id() -> StringName:
	return _main.get("current_screen_id")


func _screen() -> Control:
	return _main.get("current_screen")


func _open(id: StringName, params: Dictionary = {}) -> void:
	_events.call("go_to", id, params)
	await _frames(6)


func _level(n: int, lesson: bool = false) -> void:
	await _open(&"game", {"level_number": n})
	if not lesson:
		_screen().call("close_dialog")
		await _frames(2)
	await _pause()


func _finger(at: Vector2, down: bool, index: int = 0) -> void:
	if index == 0:
		var mouse: InputEventMouseButton = InputEventMouseButton.new()
		mouse.device = InputEvent.DEVICE_ID_EMULATION
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else (0 as MouseButtonMask)
		mouse.pressed = down
		mouse.position = at
		mouse.global_position = at
		root.push_input(mouse, true)
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = at
	root.push_input(touch, true)


## A touch by the engine's own way in (Input makes the mouse button from it),
## which closes an open popup as on a phone.
func _real_finger(at: Vector2, down: bool) -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = down
	touch.position = root.get_final_transform() * at
	Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _real_tap(at: Vector2) -> void:
	_real_finger(at, true)
	await _frames(2)
	_real_finger(at, false)
	await _frames(4)


func _tap(at: Vector2) -> void:
	_finger(at, true)
	await _frames(2)
	_finger(at, false)
	await _frames(3)


func _twice(at: Vector2) -> void:
	await _tap(at)
	await _tap(at + Vector2(3.0, -2.0))
	await _frames(3)


## The middle of the visible button whose name, text or accessible name has `words`.
func _button(words: String) -> Vector2:
	for node: Node in _main.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node as BaseButton
		if button.is_visible_in_tree() and not button.disabled and (String(button.name) + "|" + str(button.get(&"text")) + "|" + button.accessibility_name).containsn(words):
			return button.get_global_rect().get_center()
	_check(false, "a button '%s' is on %s" % [words, _screen_id()])
	return Vector2(-1.0, -1.0)


func _replaying() -> bool:
	return bool(_screen().call("is_replaying"))


func _turn() -> int:
	return int((_screen().get("session") as RefCounted).get("turn_index"))


func _pulse() -> Vector2:
	return ((_screen().get("_hud") as Control).get("pulse_button") as Control).get_global_rect().get_center()


func _test_the_lesson() -> void:
	print("--- the lesson")
	_saves.call("reset_progress")
	await _level(16, true)
	_check(bool(_screen().call("is_tutorial_open")), "level 16 opens with its lesson")
	var lesson: Control = _screen().get("_tutorial")
	while int(lesson.call("step_index")) < int(lesson.call("step_count")) - 1:
		lesson.call("next")
		await _frames(2)
	await _pause()
	await _twice(_button("Got it"))
	_check(not bool(_screen().call("is_tutorial_open")), "'Got it' closes it")
	_check(not _replaying() and _turn() == 0, "a second tap sends no wave")
	await _pause()
	await _tap(_pulse())
	_check(_replaying() or _turn() == 1, "a tap on Pulse after that does")


## Next, twice, is one step on.
func _test_the_lesson_steps() -> void:
	print("--- the lesson's Next")
	_saves.call("reset_progress")
	await _level(14, true)
	var lesson: Control = _screen().get("_tutorial")
	await _twice(_button("NextButton"))
	_check(int(lesson.call("step_index")) == 1, "a double tap goes one step on (step %d)" % (int(lesson.call("step_index")) + 1))
	await _pause()
	await _tap(_button("NextButton"))
	_check(int(lesson.call("step_index")) == 2 or not bool(lesson.call("is_open")), "a tap after that goes on")


## A tile picks its piece and keeps it; the next tap may come at once elsewhere.
func _test_a_tile() -> void:
	print("--- a tray tile")
	_saves.call("mark_all_tutorials_seen")
	await _level(42)
	var board: Control = _screen()
	var tile: Vector2 = _button("SubtractorButton")
	await _twice(tile)
	_check(int(board.get("_armed")) == GameTypes.OpType.SUBTRACTOR, "a double tap picks the piece and does not put it down (%s)" % board.get("_armed"))
	await _pause()
	await _tap(tile)
	_check(int(board.get("_armed")) == -1, "a tap after that puts it down")
	await _pause()
	await _tap(tile)
	await _tap((board.call("get_cell_rect", Vector2i(0, 1)) as Rect2).get_center())
	_check((board.get("session") as RefCounted).call("get_operator", Vector2i(0, 1)) != null, "a cell tapped at once after the tile takes the piece")
	# And tapped again at once it turns: the tile guards only its own place.
	await _tap((board.call("get_cell_rect", Vector2i(0, 1)) as Rect2).get_center())
	var turned: RefCounted = (board.get("session") as RefCounted).call("get_operator", Vector2i(0, 1))
	_check(turned != null and turned.get("dir") == GameTypes.DIR_DOWN, "tile, cell, cell: placed and turned (%s)" % ("nothing there" if turned == null else str(turned.get("dir"))))


## The title's flag opens the row of flags; the second tap picks none.
func _test_the_flag() -> void:
	print("--- the title's flag")
	await _open(&"title")
	await _pause()
	var before: String = String(_settings.get("language"))
	var picker: Control = null
	for node: Node in _main.find_children("*", "BoxContainer", true, false):
		if node.has_method("open_row"):
			picker = node as Control
	await _tap(_button("LanguageToggle"))
	var flags: Array = picker.call("flag_buttons")
	await _tap((flags[0] as Control).get_global_rect().get_center())
	_check(String(_settings.get("language")) == before and bool(picker.call("is_open")), "a second tap that lands on a flag picks none, the row stays open (%s)" % _settings.get("language"))
	await _pause()
	await _tap((flags[1] as Control).get_global_rect().get_center())
	_check(String(_settings.get("language")) != before, "a tap after that picks it (%s)" % _settings.get("language"))
	_settings.call("set_language", StringName(before))
	await _frames(4)


func _test_pulse_and_skip() -> void:
	print("--- Pulse and Skip")
	_saves.call("mark_all_tutorials_seen")
	await _level(14)
	_screen().call("play_solution_step")
	await _twice(_pulse())
	_check(_replaying(), "a double tap on Pulse sends the wave and does not skip it")
	await _pause()
	await _twice(_pulse())
	_check(not _replaying() and _turn() == 1, "a double tap on Skip ends in the next wave, which is not sent (wave %d)" % (_turn() + 1))
	await _pause()
	await _tap(_pulse())
	_check(_replaying(), "a tap after that sends it")


func _test_an_observer() -> void:
	print("--- an Observer")
	await _level(12)
	_screen().call("play_solution_step")
	var board: Control = _screen()
	var cell: Vector2i = ((board.get("level") as RefCounted).get("collectors") as Array)[0].pos
	await _twice((board.call("get_cell_rect", cell) as Rect2).get_center())
	_check(_replaying(), "a double tap on it sends the wave and does not skip it")
	# One with a frame from the last try reads its note first; the second tap of
	# a double tap sent the wave before anyone could read that (fourth review).
	await _level(14)
	cell = ((_screen().get("level") as RefCounted).get("collectors") as Array)[0].pos
	await _open(&"game", {"level_number": 14, "mistakes": [{"turn": 1, "cells": [[cell.x, cell.y]], "kind": "too_few", "title": "The Observer got 0 of 3.", "brief": "It got 0 of 3.", "text": "The Observer got 0 of 3."}]})
	_screen().call("close_dialog")
	await _pause()
	board = _screen()
	var at: Vector2 = (board.call("get_cell_rect", cell) as Rect2).get_center()
	await _twice(at)
	_check(not _replaying() and _turn() == 0 and String(board.call("notes_line_shown")) == "cell", "a double tap on a framed one reads its note and sends nothing (line: %s)" % board.call("notes_line_shown"))
	await _pause()
	await _tap(at)
	_check(_replaying(), "the next tap sends the wave")


## A finger that stays down while Pulse becomes Skip, or Skip Pulse.
func _test_held() -> void:
	print("--- a held Pulse, a held Skip")
	await _level(19)
	var board: Control = _screen()
	board.call("play_solution_step")
	board.call("start_pulse")
	await _pause()
	_check(_replaying(), "level 19's first wave plays")
	_finger(_pulse(), true)
	await _frames(2)
	board.call("skip_replay")
	await _frames(4)
	_check(not _replaying() and _turn() == 1, "it ends while a finger is down on Skip")
	_finger(_pulse(), false)
	await _frames(4)
	_check(not _replaying() and _turn() == 1, "the lift does not send the next wave")
	await _pause()
	await _tap(_pulse())
	_check(_replaying(), "a tap after that does")
	await _level(14)
	board = _screen()
	board.call("play_solution_step")
	await _frames(2)
	_finger(_pulse(), true)
	await _frames(2)
	board.call("start_pulse")
	await _frames(2)
	_finger(_pulse(), false)
	await _frames(4)
	_check(_replaying(), "the clock sends the wave while a finger is down on Pulse: the lift does not skip it")
	# The finger rests there until the wave is over.
	await _level(19)
	board = _screen()
	board.call("play_solution_step")
	await _frames(2)
	_finger(_pulse(), true)
	await _frames(2)
	board.call("start_pulse")
	await _pause()
	board.call("skip_replay")
	await _pause()
	_finger(_pulse(), false)
	await _frames(4)
	_check(not _replaying() and _turn() == 1, "a finger that stays on Pulse through a whole wave does not send the next one")
	await _pause()
	await _tap(_pulse())
	_check(_replaying(), "and a new tap does")
	await _level(14)
	board = _screen()
	board.call("play_solution_step")
	await _frames(2)
	var cell: Vector2i = ((board.get("level") as RefCounted).get("collectors") as Array)[0].pos
	var at: Vector2 = (board.call("get_cell_rect", cell) as Rect2).get_center()
	_finger(at, true)
	await _frames(2)
	board.call("start_pulse")
	await _frames(2)
	_finger(at, false)
	await _frames(4)
	_check(_replaying(), "nor does one that was down on the Observer")
	# A key that is held does the same.
	await _level(19)
	board = _screen()
	board.call("play_solution_step")
	board.call("start_pulse")
	await _pause()
	((board.get("_hud") as Control).get("pulse_button") as Control).grab_focus()
	_key(KEY_ENTER, true)
	await _frames(2)
	board.call("skip_replay")
	await _frames(4)
	_key(KEY_ENTER, false)
	await _frames(4)
	_check(not _replaying() and _turn() == 1, "Enter held on Skip over the end of the wave sends nothing either")
	(KeyHints.shared() as KeyHints).reset()


func _key(code: Key, down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)


func _real_key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## The board's list of languages under a finger.
func _test_the_list() -> void:
	var how: String = "%dx%d" % [root.size.x, root.size.y]
	print("--- the list of languages, %s" % how)
	Finger.begin()
	await _level(2)
	var board: Control = _screen()
	var picker: Control = (board.get("_hud") as Control).get("language_picker")
	var flag: Control = picker.get("_opener")
	var before: String = String(_settings.get("language"))
	await _real_tap(flag.get_global_rect().get_center())
	_check(bool(picker.call("popup_open")), "%s: a tap on the flag opens the list" % how)
	await _real_tap(flag.get_global_rect().get_center())
	_check(bool(picker.call("popup_open")), "%s: a second tap at once leaves it open" % how)
	await _pause()
	await _real_tap(flag.get_global_rect().get_center())
	_check(not bool(picker.call("popup_open")), "%s: a tap after that closes it" % how)
	await _pause()
	await _real_tap(flag.get_global_rect().get_center())
	await _pause()
	var popup: Window = picker.get_node("LanguagePopup")
	var pane: ScrollContainer = popup.get_node("Scroll")
	var bar: VScrollBar = pane.get_v_scroll_bar()
	var most: int = roundi(bar.max_value - bar.page)
	var middle: Vector2 = Vector2(popup.position) + pane.get_global_rect().get_center()
	if root.size == SIDEWAYS:
		_check(most > 0, "%s: the list is higher than its room (%d px)" % [how, most])
	if most > 0:
		var away: Vector2 = Vector2(0.0, pane.size.y * 0.45)
		for i: int in 3:
			Finger.swipe(root, middle - away, middle + away)
			await _frames(3)
		_check(pane.scroll_vertical <= 1, "%s: swipes down bring its first line (%d)" % [how, pane.scroll_vertical])
		for i: int in 3:
			Finger.swipe(root, middle + away, middle - away)
			await _frames(3)
		_check(pane.scroll_vertical >= most - 1, "%s: swipes up bring its last (%d of %d)" % [how, pane.scroll_vertical, most])
		_check(bool(picker.call("popup_open")) and String(_settings.get("language")) == before, "%s: a swipe picks no language" % how)
	await _pause()
	var session: RefCounted = board.get("session")
	var free: Vector2 = Vector2(-1.0, -1.0)
	var kind: Vector2i = Vector2i(-1, -1)
	for y: int in 6:
		for x: int in 6:
			var cell: Vector2i = Vector2i(x, y)
			var grid: RefCounted = session.get("grid")
			if not bool(grid.call("in_bounds", cell)) or int(grid.call("cell_kind", cell)) != GameTypes.CellKind.EMPTY:
				continue
			var at: Vector2 = (board.call("get_cell_rect", cell) as Rect2).get_center()
			if not Rect2(popup.position, popup.size).grow(4.0).has_point(at):
				free = at
				kind = cell
	_check(free.x >= 0.0, "%s: an empty cell lies beside the list" % how)
	await _real_tap(free)
	_check(not bool(picker.call("popup_open")), "%s: a tap beside the list closes it" % how)
	_check(session.call("get_operator", kind) == null, "%s: and places nothing" % how)
	_check(not flag.has_focus(true), "%s: the flag wears no keyboard ring after a finger" % how)
	await _pause()
	await _real_tap(free)
	_check(session.call("get_operator", kind) != null, "%s: the next tap there places the piece" % how)
	# By key: open, close, and the ring is where the keyboard is.
	flag.grab_focus()
	await _frames(2)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await _frames(4)
	_check(bool(picker.call("popup_open")), "%s: Enter opens the list" % how)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(4)
	_check(not bool(picker.call("popup_open")) and flag.has_focus(true), "%s: Escape closes it at once, the ring back on the flag" % how)
	# Opened by a finger, left by a key.
	await _pause()
	await _real_tap(flag.get_global_rect().get_center())
	_real_key(KEY_DOWN)
	_real_key(KEY_ESCAPE)
	await _frames(4)
	_check(not bool(picker.call("popup_open")) and flag.has_focus(true), "%s: opened by a finger and closed by a key: the ring is there for the keyboard" % how)
	# A language chosen by a finger: the board that comes back shows no ring.
	await _pause()
	await _real_tap(flag.get_global_rect().get_center())
	await _pause()
	popup = picker.get_node("LanguagePopup")
	var line: Control = null
	for button: Node in popup.find_children("*", "Button", true, false):
		var box: Rect2 = (button as Control).get_global_rect()
		if (popup.get_node("Scroll") as Control).get_global_rect().encloses(box) and not (button as Button).button_pressed:
			line = button as Control
	_check(line != null, "%s: a line of another language is whole in the list" % how)
	if line != null:
		await _real_tap(Vector2(popup.position) + line.get_global_rect().get_center())
		await _frames(6)
		_check(String(_settings.get("language")) != before, "%s: a tap on it chooses the language (%s)" % [how, _settings.get("language")])
		var now: Control = ((_screen().get("_hud") as Control).get("language_picker") as Control).get("_opener")
		_check(now.has_focus() and not now.has_focus(true), "%s: the flag of the board that comes back has the focus and no ring" % how)
		_settings.call("set_language", before)
		await _frames(6)
	Finger.end()
	(KeyHints.shared() as KeyHints).reset()


func _test_a_caption() -> void:
	var announcer: Node = _main.get_node("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false)
	announcer.set("toast_enabled", true)
	await _level(14)
	# The board keeps captions off its buttons (caption_place()); a lesson's box
	# still lies on one, as this one does without the board's place.
	_screen().remove_from_group(&"caption_place")
	announcer.call("drop_captions")
	var settings: Control = _screen().find_child("SettingsButton", true, false)
	for which: String in ["", " that has just gone by itself", " that has gone and come back"]:
		_events.emit_signal("announce", "Observer for Amplitude, row 4, column 7, needs 18 in total.")
		await create_timer(0.7).timeout
		var under: Rect2 = plate.get_global_rect().intersection(settings.get_global_rect())
		var stood: bool = plate.visible and under.has_area()
		if not which.is_empty():
			(announcer.find_child("ToastTimer", true, false) as Timer).timeout.emit()
			stood = stood and not plate.visible
		if which.ends_with("back"):
			_events.emit_signal("announce", "Observer for Frequency, row 5, column 2, needs 45 in total.")
			await _frames(4)
			stood = stood and plate.visible
		await _twice(under.get_center())
		_check(stood and not plate.visible and _screen_id() == &"game", "a double tap on a caption%s ends on the board ('%s')" % [which, _screen_id()])
		if _screen_id() != &"game":
			announcer.set("toast_enabled", false)
			return
	# A slow double tap: the time counts from the lift, as everywhere.
	await _pause()
	_events.emit_signal("announce", "Observer for Amplitude, row 4, column 7, needs 18 in total.")
	await create_timer(0.7).timeout
	var at: Vector2 = plate.get_global_rect().intersection(settings.get_global_rect()).get_center()
	_finger(at, true)
	await create_timer(0.3).timeout
	_finger(at, false)
	await create_timer(0.1).timeout
	await _tap(at)
	_check(not plate.visible and _screen_id() == &"game", "a slow double tap on a caption too ('%s')" % _screen_id())
	if _screen_id() == &"game":
		await _pause()
		await _tap(settings.get_global_rect().get_center())
		_check(_screen_id() == &"settings", "a moment later the button is itself again ('%s')" % _screen_id())
	announcer.set("toast_enabled", false)


func _test_fingers_on_a_caption() -> void:
	var announcer: Node = _main.get_node("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false)
	announcer.set("toast_enabled", true)
	await _level(5)
	# A board in its wings keeps captions off its cells (SRAnnouncer, A PLACE
	# OF ITS OWN). The fingers' rules must hold wherever a box does lie on one,
	# so this board names no place and the box stands over its first row.
	_screen().remove_from_group(&"caption_place")
	for slides: bool in [true, false]:
		announcer.call("drop_captions")
		_events.emit_signal("announce", "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4))
		await create_timer(0.7).timeout
		var box: Rect2 = plate.get_global_rect()
		var free: Vector2i = _free_cell(box, not slides)
		var cell: Vector2 = (_screen().call("get_cell_rect", free) as Rect2).get_center()
		_check(plate.visible and free.x >= 0, "a free cell %s a caption (%s)" % ["beside" if slides else "under", free])
		_finger(box.position + Vector2(20.0, 20.0), true)
		await _frames(2)
		if slides:
			_finger(cell, false)
			await _frames(3)
			await _tap(cell)
			_check(_facing(free) == GameTypes.DIR_RIGHT, "a finger that slid from a caption to a cell leaves the next tap there to it (%s)" % str(_facing(free)))
		else:
			await _pause()
			for tap: int in 2:
				_finger(cell, true, 1)
				await _frames(2)
				_finger(cell, false, 1)
				await _frames(3)
			_check(_facing(free) == GameTypes.DIR_DOWN, "two quick taps of a finger act both while another one rests on a caption (%s)" % str(_facing(free)))
			_finger(box.position + Vector2(20.0, 20.0), false)
		await _pause()
	announcer.set("toast_enabled", false)


## A cell where a piece can stand, its middle under `box` or not.
func _free_cell(box: Rect2, under: bool) -> Vector2i:
	var session: RefCounted = _screen().get("session")
	var size: Vector2i = (session.get("level") as RefCounted).get("grid_size")
	for y: int in size.y:
		for x: int in size.x:
			var pos: Vector2i = Vector2i(x, y)
			if bool((session.get("grid") as RefCounted).call("is_free", pos)) and box.has_point((_screen().call("get_cell_rect", pos) as Rect2).get_center()) == under:
				return pos
	return Vector2i(-1, -1)


## Which way the piece on `pos` faces, or no way without one.
func _facing(pos: Vector2i) -> Vector2i:
	var piece: RefCounted = (_screen().get("session") as RefCounted).call("get_operator", pos)
	return piece.get("dir") if piece != null else Vector2i.ZERO


func _test_levels() -> void:
	print("--- Levels, where Back lies next")
	await _level(13)
	await _twice(_button("Levels"))
	_check(_screen_id() == &"level_select", "a double tap ends on the level list (%s)" % _screen_id())
	await _pause()
	await _tap(_button("Back"))
	_check(_screen_id() == &"title", "a tap on Back after that goes on")


func _test_back_from_settings() -> void:
	print("--- Back in Settings, held sideways")
	await _level(14)
	await _tap(_button("Settings"))
	_check(_screen_id() == &"settings", "Settings is open")
	await _pause()
	await _twice(_button("Back"))
	_check(_screen_id() == &"game", "a double tap ends on the board (%s)" % _screen_id())


func _test_the_reset_question() -> void:
	print("--- Reset progress")
	_saves.call("record_result", 3, 3, 500)
	await _open(&"settings")
	_screen().call("select_tab", _screen().get("TAB_PROGRESS"))
	await _frames(4)
	var button: Control = _screen().get("_reset_button")
	var scroll: Node = button
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(button)
	await _frames(3)
	await _pause()
	await _twice(button.get_global_rect().get_center())
	_check(bool(_screen().call("is_reset_confirmation_open")), "a double tap asks, and the question stays")
	_check(int(_saves.call("get_stars", 3)) == 3, "nothing is erased")


func _test_reset_all_controls() -> void:
	print("--- Reset all controls (a computer)")
	await _start(Vector2i(1280, 720), 0)
	await _open(&"settings")
	_screen().call("select_tab", _screen().get("TAB_CONTROLS"))
	await _frames(4)
	var bindings: RefCounted = _settings.get("key_bindings")
	bindings.call("clear", &"rotate_operator")
	var button: Control = _screen().get("_reset_keys_button")
	var scroll: Node = button
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(button)
	await _frames(3)
	await _pause()
	await _twice(button.get_global_rect().get_center())
	_check(not bool(bindings.call("is_all_default")), "a double click only asks")
	await _pause()
	await _tap(button.get_global_rect().get_center())
	_check(bool(bindings.call("is_all_default")), "a second click after that resets")


func _test_the_play_data_question() -> void:
	print("--- the play data question")
	PlayTelemetry.web_override = 1
	await _open(&"title")
	_screen().call("show_consent")
	await _frames(4)
	await _pause()
	await _tap(_button("Results only"))
	await _tap(_button("AgeYesButton"))
	_check(int(_settings.get("play_data_age_ok")) == -1, "a second tap that lands on the age question's Yes answers nothing (%s)" % _settings.get("play_data_age_ok"))
	_check(String(_settings.get("share_play_data")) == "off", "and shares nothing yet (%s)" % _settings.get("share_play_data"))
	await _pause()
	await _tap(_button("AgeNoButton"))
	_check(int(_settings.get("play_data_age_ok")) == 0, "a tap after the question was read answers it")
	PlayTelemetry.web_override = 0
