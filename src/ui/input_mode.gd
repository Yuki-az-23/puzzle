extends RefCounted
## InputMode: tells whether the player is using the keyboard (or a gamepad)
## or a pointer (mouse, touch) right now, so a screen can fade its
## keyboard-only decoration (key caps, the focus ring) while the pointer is
## in use and bring it back with the next key.
##
##     const InputMode := preload("res://src/ui/input_mode.gd")
##     var _input_mode: InputMode = InputMode.new()
##
##     func _input(event: InputEvent) -> void:
##         if _input_mode.feed(event, Time.get_ticks_msec() / 1000.0):
##             ...  # _input_mode.mode changed: KEYBOARD or POINTER
##
## Pure: no scene tree, no autoload, no clock of its own (the caller passes
## the time). feed() never consumes the event; call it from _input() so a key
## that brings the hints back still does its normal action.
##
## SCOPE: only the result screen (src/menus/level_complete.gd) uses it today.
## Each screen owns its own instance; there is no shared or global mode.
## Other screens can adopt it later the same way.
##
## RULES (kind_of() names the kind of an event)
##   KEYBOARD  a key press (echo included), a gamepad button press, a gamepad
##             axis pushed to AXIS_DEADZONE or further, a pressed
##             InputEventAction. Switches at once.
##   POINTER   a mouse button press (the wheel too), a touch press, a touch
##             drag that moves, a trackpad pan or magnify gesture. Switches
##             at once.
##   MOTION    mouse motion with a relative movement. It switches to the
##             pointer only when the movements add up (as a vector, so a
##             shake back and forth cancels out) to more than JITTER_PX
##             within JITTER_WINDOW_SEC of each other: a bumped desk or a
##             sensor that drifts one pixel now and then changes nothing.
##             Motion without a relative movement (the page scrolled under a
##             resting pointer, a synthetic event) is ignored.
##   Releases and everything else change nothing.
## A new instance starts in KEYBOARD mode: the hints show until a pointer is
## really used.

const KEYBOARD: StringName = &"keyboard"
const POINTER: StringName = &"pointer"
## kind_of(): mouse motion that still has to add up, and "not an input that
## says anything".
const MOTION: StringName = &"motion"
const NONE: StringName = &""

## Mouse travel (px, summed as a vector) that counts as using the mouse.
const JITTER_PX: float = 6.0
## A pause longer than this between two mouse movements starts the sum again.
const JITTER_WINDOW_SEC: float = 0.5
## How far a gamepad axis must be pushed (0-1) to count as input.
const AXIS_DEADZONE: float = 0.5

## KEYBOARD or POINTER.
var mode: StringName = KEYBOARD

var _travel: Vector2 = Vector2.ZERO
var _last_motion_sec: float = -1.0


## What `event` says about the input device: KEYBOARD, POINTER, MOTION (mouse
## motion with a relative movement) or NONE.
static func kind_of(event: InputEvent) -> StringName:
	if event == null:
		return NONE
	if event is InputEventMouseMotion:
		return MOTION if not (event as InputEventMouseMotion).relative.is_zero_approx() else NONE
	if event is InputEventMouseButton:
		return POINTER if (event as InputEventMouseButton).pressed else NONE
	if event is InputEventScreenTouch:
		return POINTER if (event as InputEventScreenTouch).pressed else NONE
	if event is InputEventScreenDrag:
		return POINTER if not (event as InputEventScreenDrag).relative.is_zero_approx() else NONE
	if event is InputEventGesture:
		return POINTER
	if event is InputEventKey:
		return KEYBOARD if (event as InputEventKey).pressed else NONE
	if event is InputEventJoypadButton:
		return KEYBOARD if (event as InputEventJoypadButton).pressed else NONE
	if event is InputEventJoypadMotion:
		return KEYBOARD if absf((event as InputEventJoypadMotion).axis_value) >= AXIS_DEADZONE else NONE
	if event is InputEventAction:
		return KEYBOARD if (event as InputEventAction).pressed else NONE
	return NONE


## Takes one input event (never consumes it) and returns true when `mode`
## changed. `now_sec` is the caller's clock in seconds; it only matters for
## mouse motion (JITTER_WINDOW_SEC). Without it (a negative value) the mouse
## movements simply add up until a key is pressed.
func feed(event: InputEvent, now_sec: float = -1.0) -> bool:
	var kind: StringName = kind_of(event)
	if kind == NONE:
		return false
	if kind == MOTION:
		if mode == POINTER:
			return false
		if now_sec >= 0.0 and _last_motion_sec >= 0.0 and now_sec - _last_motion_sec > JITTER_WINDOW_SEC:
			_travel = Vector2.ZERO
		if now_sec >= 0.0:
			_last_motion_sec = now_sec
		_travel += (event as InputEventMouseMotion).relative
		if _travel.length() <= JITTER_PX:
			return false
		kind = POINTER
	_travel = Vector2.ZERO
	_last_motion_sec = -1.0
	if mode == kind:
		return false
	mode = kind
	return true


## True in KEYBOARD mode.
func is_keyboard() -> bool:
	return mode == KEYBOARD


## Back to a new instance's state (KEYBOARD, no mouse travel counted).
func reset() -> void:
	mode = KEYBOARD
	_travel = Vector2.ZERO
	_last_motion_sec = -1.0
