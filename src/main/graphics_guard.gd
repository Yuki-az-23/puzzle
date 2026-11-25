extends Node
## GraphicsGuard: the one automatic switch from Full to Light graphics after
## sustained slow frames (look port design section 5; plan 2026-11-24 T2).
##
##     const GraphicsGuard := preload("res://src/main/graphics_guard.gd")
##     add_child(GraphicsGuard.new())   # Main does this once; not an autoload
##
## A child of Main named "GraphicsGuard", in the group GROUP. Each frame it
## feeds the frame's length to a FrameBudget (src/systems/frame_budget.gd,
## which holds the rules: a 3 s window, median over 25 ms, nothing counted
## within 2 s of a settle), but only while it is WATCHING: the stored
## setting is Full, the window has focus and is not minimised, and the
## display is not headless (the --script test runs; a test drives step()
## itself). Anything that makes frames slow for a moment without the device
## being slow settles the count: the guard's own start, Main's
## screen_changed (a load, a screen change, a language change and a layout
## flip all open a screen), the window's size changing, the window or the
## application regaining focus, and a frame longer than HITCH_SEC (a tab that
## was hidden).
##
## When FrameBudget.should_switch() answers true it calls
## SettingsManager.set_graphics(&"light", false) once, announces TEXT to
## screen readers (GameEvents.announce) and emits switched_to_light(TEXT);
## the board writes it on its status line. It never switches back, and it
## is disarmed for the rest of the launch once it switched or once the
## player has chosen Full (SettingsManager.graphics_chosen_full_this_launch).

signal switched_to_light(text: String)

const FrameBudget := preload("res://src/systems/frame_budget.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const I18n := preload("res://src/systems/i18n.gd")

const GROUP: StringName = &"graphics_guard"
const NODE_NAME: String = "GraphicsGuard"
## A frame this long is a hidden tab coming back, not a slow device.
const HITCH_SEC: float = 1.0

## The rules; a test may replace it.
var budget: FrameBudget = FrameBudget.new()
## Tests: 1 watches even headless, 0 never watches, -1 (the default) decides.
var watch_override: int = -1
## Tests: a SettingsManager to use instead of the autoload.
var settings_override: Node = null

var _switched: bool = false


func _init() -> void:
	name = NODE_NAME


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	settle()
	var main: Node = get_parent()
	if main != null and main.has_signal(&"screen_changed"):
		main.connect(&"screen_changed", _on_screen_changed)
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.size_changed.connect(settle)
	var settings: Node = _settings()
	if settings != null and settings.has_signal(&"setting_changed"):
		settings.connect(&"setting_changed", _on_setting_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		settle()


func _process(delta: float) -> void:
	step(delta, _now(), _watching())


## One frame: feeds the budget and switches when it says so. Returns true
## on the frame it switched.
func step(delta: float, now: float, watching: bool) -> bool:
	if _switched:
		return false
	var settings: Node = _settings()
	if settings != null and bool(settings.get(&"graphics_chosen_full_this_launch")):
		budget.disarm()
		return false
	if delta > HITCH_SEC:
		budget.settle(now)
		return false
	budget.feed(delta, now, watching and _is_full())
	if not budget.should_switch():
		return false
	_switched = true
	if settings != null and settings.has_method(&"set_graphics"):
		settings.call(&"set_graphics", LookLevel.LIGHT, false)
	var text: String = I18n.t("Graphics set to Light: the game was running slowly. You can change this in Settings.")
	var events: Node = get_node_or_null(^"/root/GameEvents") if is_inside_tree() else null
	if events != null and events.has_signal(&"announce"):
		events.emit_signal(&"announce", text)
	switched_to_light.emit(text)
	return true


## Starts the count again (see the header).
func settle() -> void:
	budget.settle(_now())


## True once the guard has switched to Light in this launch.
func has_switched() -> bool:
	return _switched


func _watching() -> bool:
	if watch_override >= 0:
		return watch_override == 1
	if DisplayServer.get_name() == "headless":
		return false
	var window: Window = get_window()
	if window == null or not window.visible or not window.has_focus():
		return false
	return window.mode != Window.MODE_MINIMIZED


func _is_full() -> bool:
	var settings: Node = _settings()
	return settings == null or StringName(str(settings.get(&"graphics"))) == LookLevel.FULL


func _settings() -> Node:
	if settings_override != null:
		return settings_override
	return get_node_or_null(^"/root/SettingsManager") if is_inside_tree() else null


func _now() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0


func _on_screen_changed(_screen: StringName) -> void:
	settle()


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	# A language change or a new look rebuilds what is drawn.
	if key != &"graphics":
		settle()
