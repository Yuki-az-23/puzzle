extends RefCounted
## KeyHints: whether the game shows key hints (key caps, "Shortcut: R."
## tooltips, "Press Esc to go back" lines, the Controls settings tab) right
## now. On a touch phone with no keyboard they name keys the player does not
## have, so they hide there until a key is really pressed (spec 15.23).
##
##     const KeyHints := preload("res://src/ui/key_hints.gd")
##     if KeyHints.shown(): ...                       # draw the cap
##     (KeyHints.shared() as KeyHints).changed.connect(_refresh_hints)
##
## Pure: no scene tree, no autoload. One instance, shared(), is the source
## of truth for every screen. Main (src/main/main.gd) decides once at start
## whether the device is touch only (set_touch_only(detect_touch_only())) and
## feeds every input event to feed() from its _input(), next to the
## InputMode.shared() feed; feed() never consumes the event.
##
## RULES
##   visible() is false only while the device is TOUCH ONLY and no physical
##   key has been pressed in this launch. Everything else shows the hints.
##   TOUCH ONLY (detect_touch_only()): on the web, the page's media queries
##   say the MAIN pointer is coarse (matchMedia('(pointer: coarse)'), the
##   pure touch_only_for()): a phone or a tablet. What else it has does not
##   count. Phones with a pen (Galaxy Ultra, Note) also answer
##   '(any-pointer: fine)'; that used to make them a desktop, with key caps
##   on the screen and, held sideways, the 960x540 layout scaled down to 29 px
##   buttons (audit 2026-12-22). A tablet with a trackpad is touch only until
##   its first key. Natively, OS.has_feature("mobile").
##   A desktop, and the web on a desktop or a laptop with a touch screen
##   (their main pointer is fine), is never touch only.
##   A KEY: an InputEventKey press that is not an echo and names a key
##   (keycode or physical_keycode not KEY_NONE; a phone's virtual keyboard
##   sends key events without one), or a gamepad button press. From then
##   on visible() is true for the rest of the launch; `changed` is emitted
##   when visible() turns from false to true (once).
##   Mouse, touch, releases and echoes change nothing.
## What hides is the screens' business; screen-reader texts never change
## (accessibility_name / accessibility_description keep "Shortcut: R.").
## A screen that shows hints refreshes them on `changed`.
##
## TESTS: `touch_override` (static) forces touch only (1) or not (0) over
## the detection, the way PlayTelemetry.web_override forces the web; put it
## back to -1. Changing it emits nothing, so set it before the screen is
## built, and call shared().reset() so a key pressed by an earlier test does
## not count.

signal changed

const Self := preload("res://src/ui/key_hints.gd")
const WebValue := preload("res://src/systems/web_value.gd")

## -1 = use the detection, 0 = never touch only, 1 = always touch only.
static var touch_override: int = -1

static var _shared: RefCounted = null

var _touch_only: bool = false
var _key_seen: bool = false


## The one instance every screen reads (Main feeds it). It is a KeyHints.
static func shared() -> RefCounted:
	if _shared == null:
		_shared = new()
	return _shared


## shared().visible(): whether key hints show right now.
static func shown() -> bool:
	return (shared() as Self).visible()


## True when a finger is this device's main pointer (see TOUCH ONLY in the
## header). Main calls it once.
static func detect_touch_only() -> bool:
	if OS.has_feature("web"):
		return touch_only_for(_media_query_matches)
	return OS.has_feature("mobile")


## The rule itself, pure: `matches` answers a media query (String -> bool).
static func touch_only_for(matches: Callable) -> bool:
	return bool(matches.call("(pointer: coarse)"))


static func _media_query_matches(query: String) -> bool:
	var result: Variant = JavaScriptBridge.eval("window.matchMedia('%s').matches" % query)
	return WebValue.truthy(result)


## Whether key hints show (see RULES).
func visible() -> bool:
	return not (is_touch_only() and not _key_seen)


## The device counts as touch only (the override first).
func is_touch_only() -> bool:
	if touch_override >= 0:
		return touch_override == 1
	return _touch_only


## A physical key or gamepad button was pressed in this launch.
func key_seen() -> bool:
	return _key_seen


## Sets what the detection found; emits `changed` when visible() changes.
func set_touch_only(value: bool) -> void:
	var before: bool = visible()
	_touch_only = value
	_emit_if(before)


## Looks at `event`; a key or gamepad button press shows the hints (RULES).
## Returns true when visible() changed. Never consumes the event.
func feed(event: InputEvent) -> bool:
	if _key_seen or not is_key_press(event):
		return false
	var before: bool = visible()
	_key_seen = true
	return _emit_if(before)


## Forgets the key seen (tests); emits `changed` when visible() changes.
func reset() -> void:
	var before: bool = visible()
	_key_seen = false
	_emit_if(before)


## True for a press of a physical key (not an echo, not a key event without
## a key) or of a gamepad button.
static func is_key_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		return key.pressed and not key.echo and (key.keycode != KEY_NONE or key.physical_keycode != KEY_NONE)
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


func _emit_if(before: bool) -> bool:
	if visible() == before:
		return false
	changed.emit()
	return true
