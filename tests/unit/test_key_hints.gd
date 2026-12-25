extends "res://tests/test_base.gd"
## KeyHints (src/ui/key_hints.gd): whether key hints show. Visible on a
## desktop (and on the desktop web); hidden on a touch-only device until a
## physical key or a gamepad button is pressed, then visible for the rest of
## the launch, with `changed` emitted once. Echoes, releases, mouse and touch
## change nothing. The test override (touch_override) wins over detection.

const KeyHints := preload("res://src/ui/key_hints.gd")

var _changes: int = 0


func before_each() -> void:
	KeyHints.touch_override = -1
	_changes = 0


func after_each() -> void:
	KeyHints.touch_override = -1


func _on_changed() -> void:
	_changes += 1


func _hints() -> KeyHints:
	var hints: KeyHints = KeyHints.new()
	hints.changed.connect(_on_changed)
	return hints


func _key(keycode: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.echo = echo
	return event


func test_visible_by_default_on_desktop() -> void:
	var hints: KeyHints = _hints()
	assert_false(hints.is_touch_only())
	assert_true(hints.visible())


func test_detected_touch_only_hides() -> void:
	var hints: KeyHints = _hints()
	hints.set_touch_only(true)
	assert_true(hints.is_touch_only())
	assert_false(hints.visible())
	assert_eq(_changes, 1, "hiding is a change")
	hints.set_touch_only(true)
	assert_eq(_changes, 1, "the same value again is no change")


func test_override_touch_only_hides() -> void:
	var hints: KeyHints = _hints()
	KeyHints.touch_override = 1
	assert_false(hints.visible())
	KeyHints.touch_override = 0
	hints.set_touch_only(true)
	assert_true(hints.visible(), "the override wins over detection")


func test_key_press_shows_and_emits_once() -> void:
	KeyHints.touch_override = 1
	var hints: KeyHints = _hints()
	assert_false(hints.visible())
	assert_true(hints.feed(_key(KEY_R)), "the first key press changes the hints")
	assert_true(hints.visible())
	assert_eq(_changes, 1)
	assert_false(hints.feed(_key(KEY_X)), "a second key press changes nothing")
	assert_eq(_changes, 1, "emitted once")
	assert_true(hints.key_seen())


func test_echo_release_and_pointer_do_nothing() -> void:
	KeyHints.touch_override = 1
	var hints: KeyHints = _hints()
	assert_false(hints.feed(_key(KEY_R, true, true)), "an echo")
	assert_false(hints.feed(_key(KEY_R, false)), "a release")
	var unknown: InputEventKey = _key(KEY_NONE)
	assert_false(hints.feed(unknown), "a key event without a key (a virtual keyboard)")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_false(hints.feed(click), "a mouse click")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(40, 0)
	assert_false(hints.feed(motion), "mouse motion")
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	assert_false(hints.feed(touch), "a touch")
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.relative = Vector2(20, 0)
	assert_false(hints.feed(drag), "a drag")
	assert_false(hints.feed(null), "nothing")
	assert_false(hints.visible())
	assert_eq(_changes, 0)


func test_gamepad_button_shows() -> void:
	KeyHints.touch_override = 1
	var hints: KeyHints = _hints()
	var release: InputEventJoypadButton = InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_A
	release.pressed = false
	assert_false(hints.feed(release), "a gamepad release")
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	assert_true(hints.feed(press))
	assert_true(hints.visible())
	assert_eq(_changes, 1)


func test_key_on_desktop_emits_nothing() -> void:
	var hints: KeyHints = _hints()
	assert_false(hints.feed(_key(KEY_R)), "visible before and after")
	assert_eq(_changes, 0)
	assert_true(hints.key_seen())
	# A key seen before the device turns out touch-only still counts.
	hints.set_touch_only(true)
	assert_true(hints.visible())
	assert_eq(_changes, 0)


func test_reset_forgets_the_key() -> void:
	KeyHints.touch_override = 1
	var hints: KeyHints = _hints()
	hints.feed(_key(KEY_R))
	assert_true(hints.visible())
	hints.reset()
	assert_false(hints.visible())
	assert_eq(_changes, 2, "shown, then hidden again")


func test_shared_is_one_instance() -> void:
	assert_true(KeyHints.shared() == KeyHints.shared())
	assert_true(KeyHints.shared() is KeyHints)


func test_static_visible_reads_the_shared_instance() -> void:
	var shared: KeyHints = KeyHints.shared() as KeyHints
	var saved_seen: bool = shared.key_seen()
	shared.reset()
	assert_true(KeyHints.shown())
	KeyHints.touch_override = 1
	assert_false(KeyHints.shown())
	KeyHints.touch_override = -1
	if saved_seen:
		shared.feed(_key(KEY_R))
	assert_true(KeyHints.shown())


func test_detect_is_false_off_the_web_on_desktop() -> void:
	# Headless desktop: neither the web nor a mobile OS.
	assert_false(KeyHints.detect_touch_only())


## What each kind of device answers to the page's media queries, and whether
## it is touch only. The main pointer decides: a phone with a pen (Galaxy
## Ultra, Note) has a fine pointer too, and used to get the desktop layout
## scaled down with key caps on it (audit 2026-12-22).
const DEVICES: Array[Dictionary] = [
	{"name": "a phone", "coarse": true, "any_fine": false, "touch_only": true},
	{"name": "a phone with a pen", "coarse": true, "any_fine": true, "touch_only": true},
	{"name": "a tablet with a trackpad", "coarse": true, "any_fine": true, "touch_only": true},
	{"name": "a laptop with a touch screen", "coarse": false, "any_fine": true, "touch_only": false},
	{"name": "a desktop", "coarse": false, "any_fine": true, "touch_only": false},
]


func test_the_main_pointer_decides_touch_only() -> void:
	for device: Dictionary in DEVICES:
		var answers: Dictionary = {"(pointer: coarse)": device["coarse"], "(any-pointer: fine)": device["any_fine"]}
		var matches: Callable = func(query: String) -> bool: return bool(answers.get(query, false))
		assert_eq(KeyHints.touch_only_for(matches), device["touch_only"], str(device["name"]))
