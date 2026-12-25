extends "res://tests/test_base.gd"
## TapGuard (src/ui/tap_guard.gd): a tap never acts on something the player
## has not seen yet. NEW: a press right after a change does nothing anywhere;
## TWICE: a little longer at the place of the last tap; the time counts from
## the first frame that shows the change; the lift goes with its press; keys,
## the wheel and everything without a change pass.

const TapGuard := preload("res://src/ui/tap_guard.gd")

const HERE: Vector2 = Vector2(200.0, 600.0)
const FAR: Vector2 = Vector2(60.0, 100.0)


func _mouse(at: Vector2, down: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	return event


func _touch(at: Vector2, down: bool, index: int = 0) -> InputEventScreenTouch:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = at
	return event


## A guard after a tap at HERE that changed something at `now`, shown at once.
func _after_a_change(now: float) -> TapGuard:
	var guard: TapGuard = TapGuard.new()
	assert_false(guard.feed(_mouse(HERE, true), now - 0.05))
	assert_false(guard.feed(_mouse(HERE, false), now))
	guard.note_change()
	for frame: int in TapGuard.SETTLE_FRAMES:
		guard.tick(now)
	return guard


func test_without_a_change_every_tap_passes() -> void:
	var guard: TapGuard = TapGuard.new()
	for i: int in 5:
		assert_false(guard.feed(_mouse(HERE, true), 1.0 + 0.05 * i))
		assert_false(guard.feed(_mouse(HERE, false), 1.02 + 0.05 * i))


func test_the_second_tap_of_a_double_tap_does_nothing() -> void:
	var guard: TapGuard = _after_a_change(10.0)
	var at: float = 10.0 + TapGuard.TWICE_SEC - 0.05
	assert_true(guard.feed(_mouse(HERE + Vector2(9.0, -6.0), true), at), "the press")
	assert_true(guard.feed(_mouse(HERE + Vector2(9.0, -6.0), false), at + 0.05), "and its lift")
	assert_false(guard.feed(_mouse(HERE, true), 10.0 + TapGuard.TWICE_SEC + 0.01), "a tap after that acts")
	assert_false(guard.feed(_mouse(HERE, false), 10.5))


func test_nobody_aims_at_something_new_at_once() -> void:
	var guard: TapGuard = _after_a_change(10.0)
	assert_true(guard.feed(_mouse(FAR, true), 10.0 + TapGuard.NEW_SEC - 0.05), "wherever it lands")
	assert_true(guard.feed(_mouse(FAR, false), 10.3))
	guard = _after_a_change(20.0)
	assert_false(guard.feed(_mouse(FAR, true), 20.0 + TapGuard.NEW_SEC + 0.02), "another place is free sooner than the same one")


func test_the_time_counts_from_the_first_frame_that_shows_it() -> void:
	# A phone needs a while to build the board; taps made meanwhile arrive
	# after it, with the time of their arrival.
	var guard: TapGuard = TapGuard.new()
	guard.note_change()
	guard.tick(5.0)
	assert_true(guard.feed(_mouse(FAR, true), 5.9), "still being built")
	assert_true(guard.feed(_mouse(FAR, false), 5.9))
	guard.tick(5.9)
	assert_true(guard.feed(_mouse(FAR, true), 6.0), "just shown")
	assert_true(guard.feed(_mouse(FAR, false), 6.0))
	assert_false(guard.feed(_mouse(FAR, true), 5.9 + TapGuard.TWICE_SEC + 0.01))


func test_a_press_from_before_the_change_keeps_its_lift() -> void:
	# A held Rewind goes back while the finger is still down.
	var guard: TapGuard = TapGuard.new()
	assert_false(guard.feed(_mouse(HERE, true), 1.0))
	guard.note_change()
	for frame: int in TapGuard.SETTLE_FRAMES:
		guard.tick(1.7)
	assert_false(guard.feed(_mouse(HERE, false), 1.75), "its lift is not swallowed")


func test_a_finger_and_the_mouse_made_from_it_go_together() -> void:
	var guard: TapGuard = _after_a_change(10.0)
	assert_true(guard.feed(_mouse(HERE, true), 10.1))
	assert_true(guard.feed(_touch(HERE, true), 10.1))
	assert_true(guard.feed(_mouse(HERE, false), 10.6), "both lifts too, however late")
	assert_true(guard.feed(_touch(HERE, false), 10.6))
	assert_true(guard.feed(_touch(FAR, true, 1), 10.1), "a second finger is no way round")
	assert_true(guard.feed(_touch(FAR, false, 1), 10.7))


func test_only_presses_are_held_back() -> void:
	var guard: TapGuard = _after_a_change(10.0)
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	assert_false(guard.feed(key, 10.05), "a key")
	var wheel: InputEventMouseButton = _mouse(HERE, true)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	assert_false(guard.feed(wheel, 10.05), "the wheel")
	assert_false(guard.feed(InputEventMouseMotion.new(), 10.05), "a move")


func test_an_answered_tap_is_guarded_at_its_own_place_only() -> void:
	# A tray tile picks its piece: the second tap of a double tap would put it
	# down again, but the next tap may already place it on a cell.
	var guard: TapGuard = TapGuard.new()
	assert_false(guard.feed(_mouse(HERE, true), 1.0))
	assert_false(guard.feed(_mouse(HERE, false), 1.05))
	guard.note_answer()
	assert_true(guard.feed(_mouse(HERE, true), 1.1), "the same place, in the same frame still")
	assert_true(guard.feed(_mouse(HERE, false), 1.1))
	assert_false(guard.feed(_mouse(FAR, true), 1.12), "a cell at once")
	assert_false(guard.feed(_mouse(FAR, false), 1.14))
	guard = TapGuard.new()
	assert_false(guard.feed(_mouse(HERE, true), 5.0))
	assert_false(guard.feed(_mouse(HERE, false), 5.0))
	guard.note_answer()
	for frame: int in TapGuard.SETTLE_FRAMES:
		guard.tick(5.0)
	assert_true(guard.feed(_mouse(HERE, true), 5.0 + TapGuard.TWICE_SEC - 0.05))
	assert_true(guard.feed(_mouse(HERE, false), 5.4))
	assert_false(guard.feed(_mouse(HERE, true), 5.0 + TapGuard.TWICE_SEC + 0.01))


func test_an_answer_holds_back_no_later_tap_elsewhere() -> void:
	# Tile, cell, cell: the third tap turns the piece the second one placed.
	# It is near the last lift but not near the tap that was answered. A phone
	# that showed the tile late swallowed the turn (played by finger on a busy
	# computer, 2026-12-25: level 45 was lost by it).
	for settled: bool in [false, true]:
		var guard: TapGuard = TapGuard.new()
		assert_false(guard.feed(_mouse(HERE, true), 1.0))
		assert_false(guard.feed(_mouse(HERE, false), 1.05))
		guard.note_answer()
		for frame: int in TapGuard.SETTLE_FRAMES if settled else 0:
			guard.tick(1.08)
		for tap: int in 2:
			assert_false(guard.feed(_mouse(FAR, true), 1.1 + 0.09 * tap), "tap %d on the cell (%s)" % [tap + 1, settled])
			assert_false(guard.feed(_mouse(FAR, false), 1.14 + 0.09 * tap))
		assert_true(guard.feed(_mouse(HERE, true), 1.3), "the tile itself is still guarded (%s)" % settled)


func test_an_answer_takes_nothing_from_a_change() -> void:
	var guard: TapGuard = TapGuard.new()
	guard.note_change()
	guard.note_answer()
	assert_true(guard.feed(_mouse(FAR, true), 1.0), "a new screen stays guarded everywhere")
	assert_true(guard.feed(_mouse(FAR, false), 1.0))
	for frame: int in TapGuard.SETTLE_FRAMES:
		guard.tick(1.0)
	assert_true(guard.feed(_mouse(FAR, true), 1.1))


func test_the_shared_one() -> void:
	assert_true(TapGuard.shared() == TapGuard.shared())
	TapGuard.changed()
	assert_true((TapGuard.shared() as TapGuard).feed(_mouse(HERE, true), 1.0e6))
	(TapGuard.shared() as TapGuard).reset()
	assert_false((TapGuard.shared() as TapGuard).feed(_mouse(HERE, true), 1.0e6), "reset() forgets it")
	(TapGuard.shared() as TapGuard).reset()
