extends "res://tests/test_base.gd"
## InputMode (src/ui/input_mode.gd): keyboard / pointer mode from input
## events: what switches at once, mouse motion that must add up past the
## jitter threshold, the time window, zero motion, releases, reset.

const InputMode := preload("res://src/ui/input_mode.gd")


func _motion(relative: Vector2) -> InputEventMouseMotion:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = relative
	return event


func _key(keycode: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	event.echo = echo
	return event


func _button(index: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = index
	event.pressed = pressed
	return event


func _pointer_mode() -> InputMode:
	var mode: InputMode = InputMode.new()
	mode.feed(_button(MOUSE_BUTTON_LEFT))
	return mode


func test_starts_in_keyboard_mode() -> void:
	var mode: InputMode = InputMode.new()
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_true(mode.is_keyboard())


func test_kind_of_names_every_event() -> void:
	assert_eq(InputMode.kind_of(null), InputMode.NONE)
	assert_eq(InputMode.kind_of(_motion(Vector2(3, 0))), InputMode.MOTION)
	assert_eq(InputMode.kind_of(_motion(Vector2.ZERO)), InputMode.NONE, "motion without movement")
	assert_eq(InputMode.kind_of(_button(MOUSE_BUTTON_LEFT)), InputMode.POINTER)
	assert_eq(InputMode.kind_of(_button(MOUSE_BUTTON_WHEEL_DOWN)), InputMode.POINTER)
	assert_eq(InputMode.kind_of(_button(MOUSE_BUTTON_LEFT, false)), InputMode.NONE, "a release")
	assert_eq(InputMode.kind_of(_key(KEY_TAB)), InputMode.KEYBOARD)
	assert_eq(InputMode.kind_of(_key(KEY_DOWN, true, true)), InputMode.KEYBOARD, "a held key")
	assert_eq(InputMode.kind_of(_key(KEY_TAB, false)), InputMode.NONE, "a key release")
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	assert_eq(InputMode.kind_of(touch), InputMode.POINTER)
	touch.pressed = false
	assert_eq(InputMode.kind_of(touch), InputMode.NONE)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	assert_eq(InputMode.kind_of(drag), InputMode.NONE, "a drag that does not move")
	drag.relative = Vector2(0, 4)
	assert_eq(InputMode.kind_of(drag), InputMode.POINTER)
	assert_eq(InputMode.kind_of(InputEventPanGesture.new()), InputMode.POINTER)
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.pressed = true
	assert_eq(InputMode.kind_of(pad), InputMode.KEYBOARD)
	pad.pressed = false
	assert_eq(InputMode.kind_of(pad), InputMode.NONE)
	var axis: InputEventJoypadMotion = InputEventJoypadMotion.new()
	axis.axis_value = 0.1
	assert_eq(InputMode.kind_of(axis), InputMode.NONE, "an axis at rest")
	axis.axis_value = -0.8
	assert_eq(InputMode.kind_of(axis), InputMode.KEYBOARD)
	var action: InputEventAction = InputEventAction.new()
	action.action = &"ui_accept"
	action.pressed = true
	assert_eq(InputMode.kind_of(action), InputMode.KEYBOARD)
	action.pressed = false
	assert_eq(InputMode.kind_of(action), InputMode.NONE)


func test_a_mouse_button_or_a_touch_switches_at_once() -> void:
	var mode: InputMode = InputMode.new()
	assert_true(mode.feed(_button(MOUSE_BUTTON_LEFT)), "the press changes the mode")
	assert_eq(mode.mode, InputMode.POINTER)
	assert_false(mode.feed(_button(MOUSE_BUTTON_LEFT)), "already the pointer")
	var touched: InputMode = InputMode.new()
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	assert_true(touched.feed(touch))
	assert_eq(touched.mode, InputMode.POINTER)


func test_a_key_brings_the_keyboard_back_at_once() -> void:
	var mode: InputMode = _pointer_mode()
	assert_false(mode.feed(_key(KEY_TAB, false)), "a release changes nothing")
	assert_eq(mode.mode, InputMode.POINTER)
	assert_true(mode.feed(_key(KEY_TAB)))
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_false(mode.feed(_key(KEY_TAB)), "already the keyboard")


func test_mouse_motion_must_add_up_past_the_jitter() -> void:
	var mode: InputMode = InputMode.new()
	assert_false(mode.feed(_motion(Vector2.ZERO), 0.0), "zero motion")
	assert_false(mode.feed(_motion(Vector2(2, 0)), 0.0))
	assert_false(mode.feed(_motion(Vector2(2, 0)), 0.01))
	assert_eq(mode.mode, InputMode.KEYBOARD, "4 px is jitter")
	assert_false(mode.feed(_motion(Vector2(2, 0)), 0.02), "exactly JITTER_PX is still jitter")
	assert_true(mode.feed(_motion(Vector2(1, 0)), 0.03), "7 px is the mouse being used")
	assert_eq(mode.mode, InputMode.POINTER)
	assert_false(mode.feed(_motion(Vector2(40, 0)), 0.04), "more motion changes nothing")


func test_a_shake_back_and_forth_cancels_out() -> void:
	var mode: InputMode = InputMode.new()
	for i: int in 20:
		mode.feed(_motion(Vector2(3, 0) if i % 2 == 0 else Vector2(-3, 0)), 0.01 * float(i))
	assert_eq(mode.mode, InputMode.KEYBOARD)


func test_slow_drift_never_adds_up() -> void:
	var mode: InputMode = InputMode.new()
	for i: int in 30:
		assert_false(mode.feed(_motion(Vector2(1, 0)), float(i) * (InputMode.JITTER_WINDOW_SEC + 0.1)))
	assert_eq(mode.mode, InputMode.KEYBOARD)
	# Without a clock the movements simply add up.
	var clockless: InputMode = InputMode.new()
	var changed: bool = false
	for i: int in 30:
		changed = clockless.feed(_motion(Vector2(1, 0))) or changed
	assert_true(changed)
	assert_eq(clockless.mode, InputMode.POINTER)


func test_a_key_forgets_the_mouse_travel() -> void:
	var mode: InputMode = InputMode.new()
	mode.feed(_motion(Vector2(5, 0)), 0.0)
	mode.feed(_key(KEY_DOWN), 0.01)
	assert_false(mode.feed(_motion(Vector2(5, 0)), 0.02), "the 5 px before the key do not count")
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_true(mode.feed(_motion(Vector2(5, 0)), 0.03))


func test_one_large_movement_switches() -> void:
	var mode: InputMode = InputMode.new()
	assert_true(mode.feed(_motion(Vector2(0, -30)), 5.0))
	assert_eq(mode.mode, InputMode.POINTER)


func test_reset() -> void:
	var mode: InputMode = _pointer_mode()
	mode.reset()
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_false(mode.feed(_motion(Vector2(4, 0)), 0.0))
