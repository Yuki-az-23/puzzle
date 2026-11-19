extends "res://tests/test_base.gd"
## InputMode (src/ui/input_mode.gd): keyboard / pointer mode from input
## events: what switches at once, mouse motion that must add up past the
## jitter threshold inside a sliding time window, zero motion, releases, a
## gamepad axis that counts once per push, the time the keyboard holds the
## mode (a held key with a moving mouse never alternates), start_as(),
## shared(), reset.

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
	# Pauses longer than the window, and a steady drift inside it: one pixel
	# every 0.4 s never has more than two movements in the window.
	for gap: float in [InputMode.JITTER_WINDOW_SEC + 0.1, 0.4, 0.2]:
		var mode: InputMode = InputMode.new()
		for i: int in 60:
			assert_false(mode.feed(_motion(Vector2(1, 0)), float(i) * gap), "1 px every %.1f s" % gap)
		assert_eq(mode.mode, InputMode.KEYBOARD)
	# The same travel inside the window is the mouse being used.
	var quick: InputMode = InputMode.new()
	var switched: bool = false
	for i: int in 8:
		switched = quick.feed(_motion(Vector2(1, 0)), float(i) * 0.05) or switched
	assert_true(switched, "8 px in 0.4 s")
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
	mode.feed(_key(KEY_DOWN, false), 0.02)
	var later: float = 0.02 + InputMode.KEY_HOLD_SEC
	assert_false(mode.feed(_motion(Vector2(5, 0)), later), "the 5 px before the key do not count")
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_true(mode.feed(_motion(Vector2(5, 0)), later + 0.01))


func test_the_keyboard_holds_after_a_key() -> void:
	var mode: InputMode = InputMode.new()
	mode.feed(_key(KEY_TAB), 1.0)
	mode.feed(_key(KEY_TAB, false), 1.05)
	assert_true(mode.keyboard_holds(1.2))
	assert_false(mode.feed(_motion(Vector2(40, 0)), 1.2), "mouse motion right after a key")
	assert_false(mode.feed(_button(MOUSE_BUTTON_LEFT), 1.3), "a click right after a key")
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_false(mode.feed(_motion(Vector2(3, 0)), 1.0 + InputMode.KEY_HOLD_SEC + 0.01), "the ignored travel was not kept")
	assert_true(mode.feed(_button(MOUSE_BUTTON_LEFT), 1.0 + InputMode.KEY_HOLD_SEC + 0.02), "after the hold a click switches")
	# Without a clock the keyboard does not hold.
	var clockless: InputMode = InputMode.new()
	clockless.feed(_key(KEY_TAB))
	assert_false(clockless.keyboard_holds(-1.0))
	assert_true(clockless.feed(_button(MOUSE_BUTTON_LEFT)))


func test_a_held_key_keeps_the_keyboard_while_the_mouse_moves() -> void:
	# A key held (echo every 32 ms after a long first delay) while the mouse
	# moves 3 px every 4 ms: the mode must never go back and forth.
	var mode: InputMode = InputMode.new()
	var changes: int = 0
	mode.feed(_key(KEY_DOWN), 0.0)
	var now: float = 0.0
	var next_echo: float = 1.2
	while now < 4.0:
		now += 0.004
		if mode.feed(_motion(Vector2(3, 0)), now):
			changes += 1
		if now >= next_echo:
			next_echo += 0.032
			if mode.feed(_key(KEY_DOWN, true, true), now):
				changes += 1
	assert_eq(changes, 0, "mode changes while the key is held")
	assert_eq(mode.mode, InputMode.KEYBOARD)
	# Released: after the hold the mouse takes over, once.
	mode.feed(_key(KEY_DOWN, false), now)
	var end: float = now + 1.0
	while now < end:
		now += 0.004
		if mode.feed(_motion(Vector2(3, 0)), now):
			changes += 1
	assert_eq(changes, 1)
	assert_eq(mode.mode, InputMode.POINTER)


func test_a_key_that_does_not_repeat_and_a_lost_release() -> void:
	# Shift held (no echo), or a release that never arrived: the hold ends
	# HELD_MAX_SEC after the last keyboard event.
	var mode: InputMode = InputMode.new()
	mode.feed(_key(KEY_SHIFT), 10.0)
	assert_false(mode.feed(_motion(Vector2(40, 0)), 10.0 + InputMode.HELD_MAX_SEC - 0.1))
	assert_true(mode.keyboard_holds(10.0 + InputMode.HELD_MAX_SEC - 0.1))
	assert_true(mode.feed(_motion(Vector2(40, 0)), 10.0 + InputMode.HELD_MAX_SEC + 0.1))
	assert_eq(mode.mode, InputMode.POINTER)
	# A gamepad button is held the same way.
	var pad_mode: InputMode = InputMode.new()
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	pad_mode.feed(pad, 0.0)
	assert_false(pad_mode.feed(_button(MOUSE_BUTTON_LEFT), 1.0), "the button is still down")
	pad = pad.duplicate() as InputEventJoypadButton
	pad.pressed = false
	pad_mode.feed(pad, 1.1)
	assert_true(pad_mode.feed(_button(MOUSE_BUTTON_LEFT), 1.2))


func _axis(value: float, axis: JoyAxis = JOY_AXIS_TRIGGER_LEFT, device: int = 0) -> InputEventJoypadMotion:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


func test_an_axis_counts_once_per_push() -> void:
	var mode: InputMode = _pointer_mode()
	assert_false(mode.feed(_axis(0.2), 0.0), "an axis at rest")
	assert_true(mode.feed(_axis(0.9), 0.1), "pushed past the deadzone")
	mode.feed(_button(MOUSE_BUTTON_LEFT), 0.1 + InputMode.KEY_HOLD_SEC)
	assert_eq(mode.mode, InputMode.POINTER)
	# It rests there and sends noise (also across the deadzone): nothing.
	for i: int in 40:
		var noise: float = 0.9 + 0.05 * sin(float(i)) if i % 5 != 0 else 0.45
		assert_false(mode.feed(_axis(noise), 1.0 + 0.01 * float(i)), "noise on a resting axis")
	assert_eq(mode.mode, InputMode.POINTER)
	# Another axis, or another device, is its own push.
	assert_true(mode.feed(_axis(-0.8, JOY_AXIS_LEFT_X), 2.0))
	mode.feed(_button(MOUSE_BUTTON_LEFT), 3.0)
	assert_true(mode.feed(_axis(0.8, JOY_AXIS_TRIGGER_LEFT, 1), 3.5))
	mode.feed(_button(MOUSE_BUTTON_LEFT), 4.5)
	# Let go and pushed again: counts again.
	assert_false(mode.feed(_axis(0.1), 5.0))
	assert_true(mode.feed(_axis(0.7), 5.1))


func test_a_resting_axis_with_a_moving_mouse_does_not_alternate() -> void:
	# A throttle past the deadzone that reports noise while the mouse moves.
	var mode: InputMode = InputMode.new()
	var changes: int = 0
	for frame: int in 240:
		var now: float = float(frame) / 60.0
		var event: InputEvent = _motion(Vector2(8, 0))
		if frame % 6 == 0:
			event = _axis(0.9 + 0.03 * sin(float(frame)))
		if mode.feed(event, now):
			changes += 1
	assert_eq(changes, 1, "keyboard to pointer once, never back")
	assert_eq(mode.mode, InputMode.POINTER)


func test_start_as_and_shared() -> void:
	var mode: InputMode = InputMode.new()
	mode.feed(_key(KEY_TAB), 1.0)
	mode.start_as(InputMode.POINTER)
	assert_eq(mode.mode, InputMode.POINTER)
	assert_false(mode.keyboard_holds(1.1), "start_as() counts nothing from before")
	mode.start_as(&"something else")
	assert_eq(mode.mode, InputMode.KEYBOARD)
	var shared: InputMode = InputMode.shared() as InputMode
	assert_true(shared != null and shared == InputMode.shared(), "shared() is one instance")
	assert_true(shared != InputMode.new())


func test_one_large_movement_switches() -> void:
	var mode: InputMode = InputMode.new()
	assert_true(mode.feed(_motion(Vector2(0, -30)), 5.0))
	assert_eq(mode.mode, InputMode.POINTER)


func test_reset() -> void:
	var mode: InputMode = _pointer_mode()
	mode.reset()
	assert_eq(mode.mode, InputMode.KEYBOARD)
	assert_false(mode.feed(_motion(Vector2(4, 0)), 0.0))
	mode.feed(_key(KEY_TAB), 1.0)
	mode.reset()
	assert_false(mode.keyboard_holds(1.1))
