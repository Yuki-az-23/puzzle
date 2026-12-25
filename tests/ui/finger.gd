extends RefCounted
## A finger on the screen, for the smoke tests: the mouse events the engine
## makes from a touch (device DEVICE_ID_EMULATION), pushed into the root
## window in the view's own points.
##
##     const Finger := preload("res://tests/ui/finger.gd")
##     Finger.begin()                          # before the screen is built
##     Finger.swipe(root, from, to)            # press, move, lift
##     Finger.tap(root, at, Vector2(3, -2))    # a tap that trembles
##     await Finger.flick(root, from, to)      # a swipe over frames: it glides on
##     await Finger.rest(root)                 # until a page counts as still
##     Finger.take_away(root, at)              # the phone takes the touch away
##     Finger.end()
##
## begin() lets the headless display say it has a touch screen
## (DisplayServer.is_touchscreen_available()), which ScrollContainer asks.

const FingerScroll := preload("res://src/ui/finger_scroll.gd")


## Where the page's head script moves a touch that the phone takes away.
const TAKEN: Vector2 = Vector2(-200000.0, -200000.0)


static func begin() -> void:
	Input.emulate_touch_from_mouse = true


static func end() -> void:
	Input.emulate_touch_from_mouse = false


static func press(root: Window, at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else (0 as MouseButtonMask)
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


static func move(root: Window, from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = to
	event.global_position = to
	event.relative = to - from
	root.push_input(event, true)


## The phone takes the touch at `at` away (a call, its own swipe from the
## edge): far off the screen, and lifted there (FingerScroll's header).
static func take_away(root: Window, at: Vector2) -> void:
	move(root, at, TAKEN)
	press(root, TAKEN, false)


static func swipe(root: Window, from: Vector2, to: Vector2, steps: int = 10) -> void:
	press(root, from, true)
	var at: Vector2 = from
	for i: int in steps:
		var next: Vector2 = from.lerp(to, float(i + 1) / float(steps))
		move(root, at, next)
		at = next
	press(root, to, false)


## Waits, in real time, until a page that was swiped counts as still
## (FingerScroll.STILL_SEC): a person's next tap comes later than that.
static func rest(root: Window) -> void:
	await root.get_tree().create_timer(FingerScroll.STILL_SEC + 0.05).timeout


## A quick swipe with a frame between its moves, so that the page has a speed
## and glides on when the finger lifts.
static func flick(root: Window, from: Vector2, to: Vector2, steps: int = 4) -> void:
	press(root, from, true)
	var at: Vector2 = from
	for i: int in steps:
		await root.get_tree().process_frame
		var next: Vector2 = from.lerp(to, float(i + 1) / float(steps))
		move(root, at, next)
		at = next
	await root.get_tree().process_frame
	press(root, to, false)


static func tap(root: Window, at: Vector2, tremble: Vector2 = Vector2.ZERO) -> void:
	press(root, at, true)
	if tremble != Vector2.ZERO:
		move(root, at, at + tremble)
	press(root, at + tremble, false)
