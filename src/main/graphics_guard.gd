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
## within 2 s of a settle), but only while it is WATCHING: the window has
## focus and is not minimised and the display is not headless (the --script
## test runs; a test drives step() itself), and while it COUNTS: the
## effective look level (LookLevel.of_settings(): high contrast and reduced
## motion win over the setting) is Full, so a switch changes what is drawn,
## and the screen (Main's screen_changed) is one of WATCHED_SCREENS: the
## board (&"game"), the title (&"title") or the creator splash (&"splash"),
## the screens that draw the Full look (the title's stage, film, pills and
## auras since the entry menu plan, section 2.6, T4c; the splash's ground is
## the same stage with its stepping grain, owner 2026-12-03). Other screens
## draw no Full shader, so slow frames there would switch nothing. Nor does
## it count while AudioManager is still synthesising its sounds (its
## is_synthesis_finished() false; it spends a few milliseconds of every frame
## on that until it is done, so those frames are slow because of the sound,
## not the graphics): such a frame is fed as not watched, which works as a
## settle, so the count starts SETTLE_SEC after the synthesis ends. Once
## finished it is not asked again; with no AudioManager (or none with that
## method) nothing waits.
## The effective level is read again only on setting_changed, never per
## frame. Anything that makes frames slow for a moment without the device
## being slow settles the count: the guard's own start, Main's
## screen_changed (a load, a screen change, a language change and a layout
## flip all open a screen), the window's size changing, the window or the
## application regaining focus, and a frame longer than HITCH_SEC (a tab that
## was hidden).
##
## When FrameBudget.should_switch() answers true it calls
## SettingsManager.set_graphics(&"light", false) once, announces TEXT to
## screen readers (GameEvents.announce) and emits switched_to_light(TEXT);
## the board writes it on its status line. The title and the splash have no
## status line: the announcement is all they say. The splash's grain then
## stands still; the title's stage goes dark through the setting
## change (the title keeps its arrangement and the stage view fades to its
## dark kind, never cuts); the next visit opens QUIET. It never switches back, and it
## is disarmed for the rest of the launch once it switched or once the
## player has chosen Full (SettingsManager.graphics_chosen_full_this_launch).

signal switched_to_light(text: String)

const FrameBudget := preload("res://src/systems/frame_budget.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const I18n := preload("res://src/systems/i18n.gd")

const GROUP: StringName = &"graphics_guard"
## Main's screen id of the board (main.gd SCREEN_GAME).
const BOARD_SCREEN: StringName = &"game"
## Main's screen id of the title (main.gd SCREEN_TITLE).
const TITLE_SCREEN: StringName = &"title"
## Main's screen id of the creator splash (main.gd SCREEN_SPLASH).
const SPLASH_SCREEN: StringName = &"splash"
## The screens the guard counts on (see the header).
const WATCHED_SCREENS: Array[StringName] = [BOARD_SCREEN, TITLE_SCREEN, SPLASH_SCREEN]
const NODE_NAME: String = "GraphicsGuard"
## A frame this long is a hidden tab coming back, not a slow device.
const HITCH_SEC: float = 1.0

## The rules; a test may replace it.
var budget: FrameBudget = FrameBudget.new()
## Tests: 1 watches even headless, 0 never watches, -1 (the default) decides.
var watch_override: int = -1
## Tests: a SettingsManager to use instead of the autoload.
var settings_override: Node = null:
	set(value):
		settings_override = value
		_level_dirty = true
## Tests: an AudioManager to use instead of the autoload.
var audio_override: Node = null
## The screen on screen (Main's screen_changed); tests set it.
var screen: StringName = &""

var _switched: bool = false
## The effective look level, read again after setting_changed.
var _level: StringName = LookLevel.FULL
var _level_dirty: bool = true
## AudioManager answered that its synthesis is finished (never asked again).
var _audio_ready: bool = false


func _init() -> void:
	name = NODE_NAME


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	settle()
	var main: Node = get_parent()
	if main != null and main.has_signal(&"screen_changed"):
		main.connect(&"screen_changed", _on_screen_changed)
		screen = StringName(str(main.get(&"current_screen_id")))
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
	budget.feed(delta, now, watching and WATCHED_SCREENS.has(screen) and _is_full() and not _audio_busy())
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


## The effective look level is Full (read again only after a setting change).
func _is_full() -> bool:
	if _level_dirty:
		_level = LookLevel.of_settings(_settings())
		_level_dirty = false
	return _level == LookLevel.FULL


## AudioManager is still synthesising its sounds (see the header).
func _audio_busy() -> bool:
	if _audio_ready:
		return false
	var audio: Node = audio_override
	if audio == null and is_inside_tree():
		audio = get_node_or_null(^"/root/AudioManager")
	if audio == null or not audio.has_method(&"is_synthesis_finished"):
		return false
	_audio_ready = bool(audio.call(&"is_synthesis_finished"))
	return not _audio_ready


func _settings() -> Node:
	if settings_override != null:
		return settings_override
	return get_node_or_null(^"/root/SettingsManager") if is_inside_tree() else null


func _now() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0


func _on_screen_changed(shown: StringName) -> void:
	screen = shown
	settle()


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	_level_dirty = true
	# A language change or a new look rebuilds what is drawn.
	if key != &"graphics":
		settle()
