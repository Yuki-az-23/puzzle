extends RefCounted
## InputMode: tells whether the player is using the keyboard (or a gamepad)
## or a pointer (mouse, touch) right now, so a screen can fade its
## keyboard-only decoration (key caps, the focus ring) while the pointer is
## in use and bring it back with the next key.
##
##     const InputMode := preload("res://src/ui/input_mode.gd")
##     var _input_mode: InputMode = InputMode.new()
##
##     func _ready() -> void:
##         _input_mode.start_as((InputMode.shared() as InputMode).mode)
##
##     func _input(event: InputEvent) -> void:
##         if _input_mode.feed(event, my_clock_in_seconds):
##             ...  # _input_mode.mode changed: KEYBOARD or POINTER
##
## Pure: no scene tree, no autoload, no clock of its own (the caller passes
## the time). feed() never consumes the event; call it from _input() so a key
## that brings the hints back still does its normal action.
##
## SCOPE: only the result screen (src/menus/level_complete.gd) shows or hides
## anything with it today. Each screen owns its own instance and its own
## clock. So that a screen can open in the mode the player is already in,
## Main (src/main/main.gd) feeds every input event of the game to one more
## instance, shared(), which nothing else changes; a screen copies its mode
## once with start_as() when it opens. Main only keeps that instance up to
## date; it shows and hides nothing. Other screens can adopt the rule later
## the same way.
##
## RULES (kind_of() names the kind of an event)
##   KEYBOARD  a key press (echo included), a gamepad button press, a pressed
##             InputEventAction, and a gamepad axis at the moment it is
##             pushed past AXIS_DEADZONE. An axis counts once per push: it
##             must come back under AXIS_RELEASE before it counts again, so
##             a throttle, a pedal or a held trigger that rests past the
##             deadzone and sends noise says nothing. Switches at once.
##   POINTER   a mouse button press (the wheel too), a touch press, a touch
##             drag that moves, a trackpad pan or magnify gesture. Switches
##             at once.
##   MOTION    mouse motion with a relative movement. It switches to the
##             pointer only when the movements of the last JITTER_WINDOW_SEC
##             add up (as a vector, so a shake back and forth cancels out)
##             to more than JITTER_PX: a bumped desk changes nothing, and
##             neither does a sensor that drifts a pixel now and then,
##             however long it goes on. Motion without a relative movement
##             (the page scrolled under a resting pointer, a synthetic
##             event) is ignored.
##   Releases and everything else change nothing.
##   THE KEYBOARD HOLDS: the pointer cannot take the mode over within
##             KEY_HOLD_SEC of the last keyboard input, nor while a key or a
##             gamepad button is held down (a hold is believed for
##             HELD_MAX_SEC after the last keyboard event, in case its
##             release never arrives). Pointer input in that time is
##             ignored, mouse travel included. So a held key with the mouse
##             moving (a palm on the trackpad) cannot make the mode, and
##             what a screen draws from it, go back and forth: the two can
##             alternate at most once per KEY_HOLD_SEC, far below any flash
##             rate.
## Without a clock (now_sec < 0) the rules that need time are off: mouse
## movements simply add up and the keyboard does not hold.
## A new instance starts in KEYBOARD mode: the hints show until a pointer is
## really used (or start_as() says otherwise).

const KEYBOARD: StringName = &"keyboard"
const POINTER: StringName = &"pointer"
## kind_of(): mouse motion that still has to add up, and "not an input that
## says anything".
const MOTION: StringName = &"motion"
const NONE: StringName = &""

## Mouse travel (px, summed as a vector) that counts as using the mouse.
const JITTER_PX: float = 6.0
## Only the mouse movements of the last this many seconds are summed.
const JITTER_WINDOW_SEC: float = 0.5
## How far a gamepad axis must be pushed (0-1) to count as input, and how
## far it must come back before its next push counts.
const AXIS_DEADZONE: float = 0.5
const AXIS_RELEASE: float = 0.3
## After a keyboard input the pointer cannot take over for this long.
const KEY_HOLD_SEC: float = 0.5
## A key or button whose release never came counts as held this long after
## the last keyboard event (longer than the slowest key-repeat delay).
const HELD_MAX_SEC: float = 2.5

## KEYBOARD or POINTER.
var mode: StringName = KEYBOARD

## Mouse travel without a clock, and the timed movements (x, y, time).
var _travel: Vector2 = Vector2.ZERO
var _moves: Array[Vector3] = []
## The time of the last keyboard input (-1: none, or no clock).
var _last_key_sec: float = -1.0
## Keys and gamepad buttons that are down (id -> true).
var _held: Dictionary = {}
## Gamepad axes that are pushed (Vector2i(device, axis) -> true).
var _axes: Dictionary = {}

static var _shared: RefCounted = null


## The one instance that follows every input event of the game (Main feeds
## it; see SCOPE). It is an InputMode. Read its `mode`; a screen never feeds
## or resets it.
static func shared() -> RefCounted:
	if _shared == null:
		_shared = new()
	return _shared


## What `event` says about the input device: KEYBOARD, POINTER, MOTION (mouse
## motion with a relative movement) or NONE. A gamepad axis is KEYBOARD
## whenever it is past AXIS_DEADZONE; feed() counts it only when it gets
## there.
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
## changed. `now_sec` is the caller's clock in seconds (any clock that only
## goes forward); a negative value turns the timed rules off.
func feed(event: InputEvent, now_sec: float = -1.0) -> bool:
	var kind: StringName = kind_of(event)
	_note_held(event)
	if event is InputEventJoypadMotion and not _axis_pushed(event as InputEventJoypadMotion):
		return false
	if kind == NONE:
		return false
	if kind == KEYBOARD:
		_last_key_sec = now_sec if now_sec >= 0.0 else -1.0
		_forget_travel()
		if mode == KEYBOARD:
			return false
		mode = KEYBOARD
		return true
	# The pointer.
	if mode == POINTER:
		return false
	if keyboard_holds(now_sec):
		_forget_travel()
		return false
	if kind == MOTION and not _travelled((event as InputEventMouseMotion).relative, now_sec):
		return false
	_forget_travel()
	mode = POINTER
	return true


## True while the pointer cannot take the mode over (THE KEYBOARD HOLDS).
## Always false without a clock.
func keyboard_holds(now_sec: float) -> bool:
	if now_sec < 0.0 or _last_key_sec < 0.0:
		return false
	var since: float = now_sec - _last_key_sec
	if since < KEY_HOLD_SEC:
		return true
	return not _held.is_empty() and since < HELD_MAX_SEC


## True in KEYBOARD mode.
func is_keyboard() -> bool:
	return mode == KEYBOARD


## Starts in `p_mode` (KEYBOARD or POINTER; anything else is KEYBOARD) with
## nothing counted: for a screen that opens in the mode of shared().
func start_as(p_mode: StringName) -> void:
	reset()
	mode = POINTER if p_mode == POINTER else KEYBOARD


## Back to a new instance's state (KEYBOARD, nothing counted or held).
func reset() -> void:
	mode = KEYBOARD
	_forget_travel()
	_last_key_sec = -1.0
	_held.clear()
	_axes.clear()


func _forget_travel() -> void:
	_travel = Vector2.ZERO
	_moves.clear()


## Adds one mouse movement and returns true when the movements that count
## add up to more than JITTER_PX.
func _travelled(relative: Vector2, now_sec: float) -> bool:
	if now_sec < 0.0:
		_travel += relative
		return _travel.length() > JITTER_PX
	while not _moves.is_empty() and now_sec - _moves[0].z > JITTER_WINDOW_SEC:
		_moves.pop_front()
	_moves.append(Vector3(relative.x, relative.y, now_sec))
	var sum: Vector2 = Vector2.ZERO
	for move: Vector3 in _moves:
		sum += Vector2(move.x, move.y)
	return sum.length() > JITTER_PX


## Keeps the list of keys and gamepad buttons that are down.
func _note_held(event: InputEvent) -> void:
	var id: String = ""
	var pressed: bool = false
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		id = "k%d:%d" % [key.physical_keycode, key.keycode]
		pressed = key.pressed
	elif event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event as InputEventJoypadButton
		id = "b%d:%d" % [button.device, button.button_index]
		pressed = button.pressed
	else:
		return
	if pressed:
		_held[id] = true
	else:
		_held.erase(id)


## True only for the event with which an axis gets past AXIS_DEADZONE. It
## counts again after it came back under AXIS_RELEASE.
func _axis_pushed(event: InputEventJoypadMotion) -> bool:
	var id: Vector2i = Vector2i(event.device, event.axis)
	var value: float = absf(event.axis_value)
	if _axes.has(id):
		if value < AXIS_RELEASE:
			_axes.erase(id)
		return false
	if value < AXIS_DEADZONE:
		return false
	_axes[id] = true
	return true
