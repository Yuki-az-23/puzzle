extends Control
## Root of the game ("Main"): the application shell.
##
## Owns the active screen. Screens never reference each other; they ask for a
## change with GameEvents.navigate(screen, params) (or GameEvents.go_to()).
## Main then retires the current screen, instantiates the requested scene,
## calls its optional setup(params) BEFORE it enters the tree, and adds it as
## a direct child (so the game board sits at Main/GameBoard as in spec 11.1).
##
## Screens and their params:
##   &"title"           {}
##   &"level_select"    {level_number: int}  optional: the level to focus
##   &"game"            {level_number: int}  optional: resume (the board's
##                       get_resume_state(), back from Settings) and mistakes
##                       (AttemptAnalysis markers, "Retry with notes on the board");
##                       resume.timing carries the wave times (WavePacer)
##   &"level_complete"  {level_number, outcome: StringName, score, stars,
##                       best_score, summary: Dictionary, analysis: Dictionary
##                       (AttemptAnalysis result, for "What happened"),
##                       timing: Dictionary (WaveClock.summary(), spec 15.14),
##                       rewinds_used: int (spec 15.19)}
##   &"settings"        {return_to: StringName, return_params: Dictionary}
##   &"splash"          {}  the creator's note (src/menus/creator_splash.gd)
## An unknown screen, or one whose scene is missing or broken, logs a warning
## and shows the title screen instead.
##
## The cover fade (FADE_SEC, none under reduced motion) is the screen's
## ground colour: the token `background` (bg.base), or what the screen's
## optional ground_color() gives (the title: board.bg, pure black in high
## contrast), so the cover never lays another ground over a screen.
##
## The splash: the first screen is start_screen(). It is the creator splash
## when Main was launched as the game, that is when Main is the tree's
## current scene (the project's main scene, or a change_scene_to_file() to
## main.tscn), and `show_splash` is true (the default). A Main that a test
## or tool instantiates and adds to the tree itself is not the current
## scene and starts on the title screen, as it always did. Nothing navigates
## to the splash afterwards, so it is shown once per launch. Its Continue leads
## to level 1 on a save with no star (spec 15.37, first run) and to the
## title otherwise; "back" on it is the same as Continue.
##
## While the splash is read, ScreenWarmer (src/main/screen_warmer.gd) loads
## the scripts of the next screens in small steps: the splash says which one
## comes next (`next_screen() -> StringName`), and a screen says when it stands
## still (the optional `calm_now() -> bool`), so nothing stutters.
##
## The switch itself is synchronous: when navigate returns, the new screen is
## in the tree and `current_screen` points at it. The old screen is hidden,
## disabled and renamed "Outgoing<n>", and freed at the end of the frame, so
## code of the old screen that is still running stays valid.
##
## Back (Escape, Android back, browser back): screens handle Escape
## themselves. Main is the fallback: when nobody consumed ui_cancel, or the
## system sends a back request, Main calls the screen's optional
## `handle_back() -> bool`; when that is missing or returns false it goes to
## the parent screen (see BACK_TARGETS). On the title screen a system back
## request quits a native build.
##
## Main applies the UiStyle Theme (src/ui/ui_style.gd) to itself and to the
## window at startup, and rebuilds it when high contrast, font scale or the
## colour-blind mode change, so every screen and popup follows the settings
## live.
##
## Main also owns the window's logical size (Window.content_scale_size): it
## sets it from UiStyle.content_base_size() at startup and whenever the
## window's size or DPI changes (_fit_window()), measuring the window in
## points, so windows between 960x540 and 1280x720 points get the compact
## layout at scale 1 (spec 15.16).
##
## Forms (spec 15.25, 15.35 C.3): Main also keeps the layout form,
## landscape, upright or the sideways phone form (UiStyle.form_for() of the
## window in points, the form it is in now and
## KeyHints.shared().is_touch_only(), each with hysteresis; published as
## UiStyle.form() / UiStyle.portrait_form()), and gives the window the base
## of that form. A desktop window is never sideways, however low.
## When the form flips, Main opens the current screen again
## (_reload_for_layout(), the reload_params() contract of a language change)
## so it can build its tree for the new form, and then calls the screen's
## optional `focus_default()`. A size change within one form only re-fits.
## The sideways form lays out every screen at the phone's own size (the
## board and, since 2026-12-03, the menus; base_form_for()), which Main sets
## before each screen enters the tree.
## A flip waits while the screen's optional `layout_flip_blocked() -> bool`
## is true (the board: a replay, the end banner, a pointer press or a
## rewind hold): the window keeps the old form's base until then, and Main
## checks again every frame (_process) while a flip is pending.
##
## Main also tells the shared InputMode (src/ui/input_mode.gd, shared())
## about every input event, without consuming any, so a screen that hides
## its keyboard-only decoration for the pointer can open in the mode the
## player is already in. Main itself shows and hides nothing with it.
## The same way it feeds KeyHints (src/ui/key_hints.gd, shared(), spec
## 15.23), after telling it once in _ready() whether the device is touch
## only (KeyHints.detect_touch_only()): on a touch phone the screens hide
## their key hints until the first real key press. A screen can consume a
## key in its own _input() (the tutorial's arrows, Ctrl+Tab in settings and
## on the result screen), and Godot calls _input() on children before Main,
## so Main does not rely on its own _input() for that: while it is in the
## tree it keeps a small node, "KeyHintsFeed" (KeyFeed), as the LAST child
## of the root. Godot calls _input() in reverse tree order, so that node sees
## every event before any screen can consume it. It measures a finger's
## movements afresh (FingerScroll.OwnWay: the web engine gets them wrong with
## a second finger down), and it feeds KeyHints, which only
## looks (Main's own _input() feeds it too, harmless: a second key changes
## nothing), and TapGuard, which stops the second tap of a double tap when the
## first one has just put something new under the finger. show_screen() tells
## TapGuard of every new screen. Every press that goes on takes the caption of
## what was said before it away, and one on that caption goes no further
## (CAPTIONS in sr_announcer.gd); its lift does, but nothing here acts on a lift
## without its press.
##
## The second half of this file is the shared look of the shell screens
## (colours, styled buttons, the star row), built from UiStyle tokens. The menus use it through
##     const Shell := preload("res://src/main/main.gd")
## All of it is static, so a screen also works when it is run on its own.

## The active screen changed. `screen` is the id that is now shown (the title
## id when a fallback happened).
signal screen_changed(screen: StringName)

const GameTypes := preload("res://src/systems/game_types.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const SrAnnouncer := preload("res://src/ui/sr_announcer.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const Haptics := preload("res://src/systems/haptics.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const GraphicsGuard := preload("res://src/main/graphics_guard.gd")
const ScreenWarmer := preload("res://src/main/screen_warmer.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const I18n := preload("res://src/systems/i18n.gd")
# The autoload scripts, used as types. The singletons themselves are looked
# up in the tree (see "Autoload access" below) instead of by their global
# names, so this file also compiles where autoloads are not registered
# (godot --check-only, bare unit tests).
const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const SaveScript := preload("res://src/levels/save_manager.gd")
const LevelsScript := preload("res://src/levels/level_manager.gd")
const AudioInitScript := preload("res://src/autoload/audio_init.gd")

const SCREEN_TITLE: StringName = &"title"
const SCREEN_LEVEL_SELECT: StringName = &"level_select"
const SCREEN_GAME: StringName = &"game"
const SCREEN_LEVEL_COMPLETE: StringName = &"level_complete"
const SCREEN_SETTINGS: StringName = &"settings"
const SCREEN_SPLASH: StringName = &"splash"

## Screen id -> scene path. Scenes are loaded at runtime with load(), so a
## scene another owner has not written yet is not a parse error here.
const SCREEN_SCENES: Dictionary = {
	&"splash": "res://src/menus/creator_splash.tscn",
	&"title": "res://src/menus/title_screen.tscn",
	&"level_select": "res://src/menus/level_select.tscn",
	&"game": "res://src/main/game_board.tscn",
	&"level_complete": "res://src/menus/level_complete.tscn",
	&"settings": "res://src/ui/accessibility_settings.tscn",
}

## Where "back" leads when the screen does not handle it itself.
const BACK_TARGETS: Dictionary = {
	&"splash": &"title",
	&"level_select": &"title",
	&"settings": &"title",
	&"game": &"level_select",
	&"level_complete": &"level_select",
}

## Settings that change the Theme (UiStyle.theme() rebuilds for them).
const THEME_SETTINGS: Array[StringName] = [
	SettingsScript.SETTING_HIGH_CONTRAST, SettingsScript.SETTING_FONT_SCALE,
	SettingsScript.SETTING_COLOR_BLIND_MODE,
]

const DEBUG_OVERLAY_PATH: String = "res://src/debug/debug_overlay.tscn"
const FADE_SEC: float = 0.18

## SaveManager section and keys of the audio preferences (written by the
## settings screen, restored here at startup).
const AUDIO_SECTION: String = "audio"
const AUDIO_KEY_MUTED: String = "muted"
const AUDIO_KEY_SFX: String = "sfx_volume"
const AUDIO_KEY_MUSIC: String = "music_volume"

## The screen being shown (null only before _ready).
var current_screen: Node = null
## Its id: one of the SCREEN_* constants.
var current_screen_id: StringName = &""
## The params it was opened with.
var current_params: Dictionary = {}
## The debug overlay instance (debug builds, when its scene exists), or null.
var debug_overlay: Node = null
## The screen-reader announcer (always present after _ready).
var announcer: SrAnnouncer = null
## The godot-aria bridge (web builds with the addon only), or null.
var aria_support: Node = null
## False: never start on the creator splash. Read once, in _ready(), so set
## it before Main enters the tree (see "The splash" in the header).
var show_splash: bool = true

var _background: ColorRect = null
var _fade: ColorRect = null
var _fade_tween: Tween = null
var _outgoing_serial: int = 0
var _web_back_callback: JavaScriptObject = null
## The node that feeds KeyHints before any screen's _input() (see the header).
var _key_feed: Node = null
var _web_history_armed: bool = false
## A form flip waits for the screen (see the header).
var _flip_pending: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_restore_audio_settings()
	# Before the first screen is built: a touch phone hides its key hints.
	(KeyHints.shared() as KeyHints).set_touch_only(KeyHints.detect_touch_only())
	_build()
	set_process(false)
	# The first form is decided from the window alone (no screen to reopen).
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_fit_window()
	var window: Window = get_window()
	if window != null and not window.size_changed.is_connected(_fit_window):
		window.size_changed.connect(_fit_window)
		# Moving the window to a screen of another scale changes its size in points.
		window.dpi_changed.connect(_fit_window)
	events().navigate.connect(_on_navigate)
	settings().setting_changed.connect(_on_setting_changed)
	# Main decides what "back" does, per screen.
	get_tree().quit_on_go_back = false
	_setup_web_back()
	show_screen(start_screen(), {})
	_warm_next_screens()


## Launched as the game: the next screens are loaded in small steps while the
## player reads the splash (screen_warmer.gd), the one Continue leads to first.
func _warm_next_screens() -> void:
	if current_screen_id != SCREEN_SPLASH or current_screen == null or not current_screen.has_method(&"next_screen"):
		return
	var warmer: ScreenWarmer = ScreenWarmer.new()
	add_child(warmer)
	warmer.begin(StringName(current_screen.call(&"next_screen")))


## The screen Main opens first: the creator splash when the game was
## launched (Main is the tree's current scene) and `show_splash` is true,
## the title screen otherwise.
func start_screen() -> StringName:
	if show_splash and is_inside_tree() and get_tree().current_scene == self:
		return SCREEN_SPLASH
	return SCREEN_TITLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		handle_back(true)


func _enter_tree() -> void:
	# The root may be busy adding Main itself; add the feed afterwards.
	_attach_key_feed.call_deferred()


func _exit_tree() -> void:
	if _key_feed != null and is_instance_valid(_key_feed):
		_key_feed.queue_free()
	_key_feed = null
	# The form belongs to this Main; the next one decides again.
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## Puts KeyFeed at the end of the root (see the header), once.
func _attach_key_feed() -> void:
	if not is_inside_tree() or (_key_feed != null and is_instance_valid(_key_feed)):
		return
	_key_feed = KeyFeed.new()
	_key_feed.name = "KeyHintsFeed"
	get_tree().root.add_child(_key_feed)


## The node that sees every input event first, for KeyHints and TapGuard
## (see the header).
func key_feed() -> Node:
	return _key_feed


class KeyFeed:
	extends Node

	## A finger's movements are as long as its own way (finger_scroll.gd).
	var _finger: FingerScroll.OwnWay = FingerScroll.OwnWay.new()

	func _input(event: InputEvent) -> void:
		_finger.feed(event)
		(KeyHints.shared() as KeyHints).feed(event)
		if (TapGuard.shared() as TapGuard).feed(event, _now()):
			get_viewport().set_input_as_handled()
			return
		var announcer: SrAnnouncer = get_tree().get_first_node_in_group(SrAnnouncer.GROUP) as SrAnnouncer
		if announcer != null and announcer.player_acts(event):
			get_viewport().set_input_as_handled()

	func _process(_delta: float) -> void:
		(TapGuard.shared() as TapGuard).tick(_now())

	func _now() -> float:
		return float(Time.get_ticks_msec()) / 1000.0


func _input(event: InputEvent) -> void:
	# Keyboard or pointer, for the screens that ask (InputMode.shared()).
	# The event is only looked at.
	(InputMode.shared() as InputMode).feed(event, float(Time.get_ticks_msec()) / 1000.0)
	# A real key on a touch phone brings the key hints back (spec 15.23).
	(KeyHints.shared() as KeyHints).feed(event)


func _unhandled_input(event: InputEvent) -> void:
	# Fallback only: a screen that handles Escape consumes the event first.
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		if handle_back(false):
			get_viewport().set_input_as_handled()


## Shows `screen` now. Same as emitting GameEvents.navigate.
func show_screen(screen: StringName, params: Dictionary = {}) -> void:
	var shown: StringName = screen
	var shown_params: Dictionary = params
	var instance: Node = _instantiate(screen)
	if instance == null:
		if screen != SCREEN_TITLE:
			push_warning("Main: cannot show screen '%s', showing the title screen instead" % screen)
			shown = SCREEN_TITLE
			shown_params = {}
			instance = _instantiate(SCREEN_TITLE)
		if instance == null:
			push_error("Main: the title screen scene could not be loaded")
			return

	_retire_current()
	announcer.drop_captions()
	if instance.has_method(&"setup"):
		instance.call(&"setup", shown_params)
	current_screen = instance
	current_screen_id = shown
	current_params = shown_params
	_apply_base(shown)
	add_child(instance)
	move_child(instance, _background.get_index() + 1)
	_play_fade()
	_arm_web_history()
	TapGuard.changed()
	screen_changed.emit(shown)


## Performs "back" for the current screen. Returns true when something
## happened. `may_quit`: a back request on the title screen quits the game
## (native builds only).
func handle_back(may_quit: bool) -> bool:
	if current_screen != null and is_instance_valid(current_screen) and current_screen.has_method(&"handle_back"):
		var handled: Variant = current_screen.call(&"handle_back")
		if handled is bool and handled:
			return true
	if not BACK_TARGETS.has(current_screen_id):
		if may_quit and not OS.has_feature("web"):
			quit_game()
			return true
		return false
	var target: StringName = BACK_TARGETS[current_screen_id]
	var params: Dictionary = {}
	if current_params.has("level_number"):
		params["level_number"] = current_params["level_number"]
	show_screen(target, params)
	return true


## Writes pending saves and closes the game (no effect on web).
func quit_game() -> void:
	flush_saves()
	if not OS.has_feature("web"):
		get_tree().quit()


## Writes pending progress and settings to disk now.
static func flush_saves() -> void:
	var save_node: SaveScript = saves()
	if save_node != null:
		save_node.flush()
	var settings_node: SettingsScript = settings()
	if settings_node != null:
		settings_node.flush()


func _build() -> void:
	_apply_theme()
	_background = ColorRect.new()
	_background.name = "Background"
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.color = color(&"background")
	add_child(_background)
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(_background.color, 0.0)
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	announcer = SrAnnouncer.new()
	announcer.name = "SRAnnouncer"
	add_child(announcer)

	# Web build with godot-aria: give its HTML elements our button names.
	if AriaSupport.is_wanted():
		aria_support = AriaSupport.new()
		add_child(aria_support)

	# Vibration on a phone or a game controller (spec 15.18); child "Haptics".
	add_child(Haptics.new())
	# Play data for the test server (spec 15.21): web only, and only when the
	# player said yes; child "PlayTelemetry".
	add_child(PlayTelemetry.new())
	# The one automatic switch to Light graphics after sustained slow frames
	# (look port design section 5); child "GraphicsGuard".
	add_child(GraphicsGuard.new())

	if OS.is_debug_build() and ResourceLoader.exists(DEBUG_OVERLAY_PATH):
		var packed: PackedScene = load(DEBUG_OVERLAY_PATH) as PackedScene
		if packed != null:
			debug_overlay = packed.instantiate()
			if debug_overlay != null:
				add_child(debug_overlay)
		else:
			push_warning("Main: %s could not be loaded" % DEBUG_OVERLAY_PATH)


## Gives Main and its window the UiStyle Theme for the current settings, so
## every screen, popup and tooltip inherits the fonts, type variations and
## chamfered boxes. UiStyle.theme() rebuilds only when a setting it depends on
## changed.
func _apply_theme() -> void:
	var look: Theme = UiStyle.theme()
	theme = look
	var window: Window = get_window()
	if window != null:
		window.theme = look


## Sets the window's logical size for its size in points
## (UiStyle.content_base_size() of the pixel size and the screen's scale, so
## a Retina or high-DPR window gets the compact layout at the same size in
## points as any other); nothing changes when it already matches. It also
## keeps the layout form (spec 15.25, 15.35, see the header): any
## change of form (upright, sideways, landscape) is a flip, which sets the
## form and the base and reopens the screen, unless the screen blocks it;
## then the old form's base stays and the flip is pending.
func _fit_window() -> void:
	var window: Window = get_window()
	if window == null:
		return
	var screen_scale: float = DisplayServer.screen_get_scale(window.current_screen)
	var points: Vector2 = Vector2(window.size) / maxf(1.0, screen_scale)
	var was: StringName = UiStyle.form()
	var wanted: StringName = UiStyle.form_for(points, was, (KeyHints.shared() as KeyHints).is_touch_only())
	var flipped: bool = false
	if wanted == was:
		_flip_pending = false
	elif _flip_blocked():
		_flip_pending = true
	else:
		_flip_pending = false
		UiStyle.set_form(wanted)
		flipped = current_screen != null and is_instance_valid(current_screen)
	set_process(_flip_pending)
	_apply_base(current_screen_id)
	if flipped:
		_reload_for_layout.call_deferred()


## Gives the window the base of the form for `screen` (base_form_for()).
## Called by _fit_window() and by show_screen() before the new screen enters
## the tree, so it lays out at its own base from its first frame.
func _apply_base(screen: StringName) -> void:
	var window: Window = get_window()
	if window == null:
		return
	var screen_scale: float = DisplayServer.screen_get_scale(window.current_screen)
	var base: Vector2i = UiStyle.content_base_size(Vector2(window.size), screen_scale, base_form_for(UiStyle.form(), screen))
	if window.content_scale_size != base:
		window.content_scale_size = base


## The form whose base `screen` is laid out on: the window's form for
## every screen. The sideways phone form (spec 15.35, amended 2026-12-03)
## lays out the board screen and every menu (splash, title, level select,
## settings, result) at the phone's own size, down to SIDEWAYS_MIN_H points
## high; each menu fits it with its compact layout and scrolls its page
## inside itself. `screen` is kept for callers that ask per screen.
static func base_form_for(form: StringName, _screen: StringName) -> StringName:
	return form


## True while the current screen asks a form flip to wait
## (`layout_flip_blocked()`).
func _flip_blocked() -> bool:
	if current_screen == null or not is_instance_valid(current_screen):
		return false
	if not current_screen.has_method(&"layout_flip_blocked"):
		return false
	return bool(current_screen.call(&"layout_flip_blocked"))


## Only while a form flip is pending: try it again.
func _process(_delta: float) -> void:
	if not _flip_pending:
		set_process(false)
		return
	_fit_window()


func _instantiate(screen: StringName) -> Node:
	if not SCREEN_SCENES.has(screen):
		return null
	var path: String = SCREEN_SCENES[screen]
	if not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	return packed.instantiate()


func _retire_current() -> void:
	var old: Node = current_screen
	current_screen = null
	if old == null or not is_instance_valid(old):
		return
	_outgoing_serial += 1
	old.name = "Outgoing%d" % _outgoing_serial
	if old is CanvasItem:
		(old as CanvasItem).hide()
	old.process_mode = Node.PROCESS_MODE_DISABLED
	old.queue_free()


func _play_fade() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	var base: Color = _cover_color()
	# The splash has its own ground (the loading screen's near black) and its
	# own arrival, with Continue whole from the first frame: no cover over it.
	if is_reduced_motion() or current_screen_id == SCREEN_SPLASH:
		_fade.color = Color(base, 0.0)
		return
	_fade.color = Color(base, 1.0)
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, ^"color:a", 0.0, FADE_SEC)


# The cover fade's colour: the current screen's ground (see the header).
func _cover_color() -> Color:
	if current_screen != null and current_screen.has_method(&"ground_color"):
		var ground: Variant = current_screen.call(&"ground_color")
		if ground is Color:
			return ground
	return color(&"background")


func _on_navigate(screen: StringName, params: Dictionary) -> void:
	show_screen(screen, params)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key in THEME_SETTINGS:
		_apply_theme()
	if key == SettingsScript.SETTING_HIGH_CONTRAST or key == SettingsScript.SETTING_COLOR_BLIND_MODE:
		_background.color = color(&"background")
		_fade.color = Color(_cover_color(), _fade.color.a)
	elif key == SettingsScript.SETTING_REDUCED_MOTION and is_reduced_motion():
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_fade.color = Color(_fade.color, 0.0)
	if key == SettingsScript.SETTING_LANGUAGE:
		_reload_for_language.call_deferred()


## Language (spec 15.22): the language is already applied (I18n.apply(), by
## SettingsManager.set_language()). Static texts follow by themselves, but
## composed ones were made in the old language, so the current screen is
## opened again with the same params; a screen that holds state it would
## lose gives its params from `reload_params() -> Dictionary` (the board:
## its resume state, as for Settings). When that screen should not come back
## (the board after its level ended), reload_params() returns
## {"screen": id, "params": {...}} and that screen opens instead (the
## board's result screen). Afterwards the screen's optional
## `focus_language_picker()` puts the focus back on the picker, and the new
## language is announced in that language.
func _reload_for_language() -> void:
	if not _reopen_current():
		return
	if current_screen.has_method(&"focus_language_picker"):
		current_screen.call_deferred(&"focus_language_picker")
	var code: StringName = I18n.language()
	events().announce.emit(I18n.t("Language: %s") % I18n.native_name(code))


## Layout form (spec 15.25): the form flipped (UiStyle.portrait_form() is
## already the new one), so the current screen is opened again with the
## same reload_params() contract as a language change, and builds its tree
## for the new form. Afterwards the screen's optional `focus_default()`
## puts the focus on its default control. Nothing is announced.
func _reload_for_layout() -> void:
	if not _reopen_current():
		return
	if current_screen.has_method(&"focus_default"):
		current_screen.call_deferred(&"focus_default")


## Opens the current screen again with its reload_params() (see
## _reload_for_language()). False when there is no screen.
func _reopen_current() -> bool:
	if current_screen == null or not is_instance_valid(current_screen):
		return false
	var screen_id: StringName = current_screen_id
	var params: Dictionary = current_params
	if current_screen.has_method(&"reload_params"):
		var given: Variant = current_screen.call(&"reload_params")
		if given is Dictionary:
			params = given
			var other: Variant = params.get("screen", null)
			var other_params: Variant = params.get("params", null)
			if (other is StringName or other is String) and other_params is Dictionary:
				screen_id = StringName(str(other))
				params = other_params
	show_screen(screen_id, params)
	return current_screen != null and is_instance_valid(current_screen)


## Applies the audio preferences the settings screen stored. Values that were
## never stored are left alone, so AudioInit and AudioManager keep their own
## defaults.
func _restore_audio_settings() -> void:
	var save_node: SaveScript = saves()
	if save_node == null:
		return
	var muted: Variant = save_node.get_value(AUDIO_SECTION, AUDIO_KEY_MUTED, null)
	if muted is bool:
		var muted_flag: bool = muted
		set_muted(muted_flag)
	var sfx: Variant = save_node.get_value(AUDIO_SECTION, AUDIO_KEY_SFX, null)
	if sfx is float or sfx is int:
		var sfx_volume: float = sfx
		if is_finite(sfx_volume):
			set_volume(&"sfx", sfx_volume)
	var music: Variant = save_node.get_value(AUDIO_SECTION, AUDIO_KEY_MUSIC, null)
	if music is float or music is int:
		var music_volume: float = music
		if is_finite(music_volume):
			set_volume(&"music", music_volume)


# ----------------------------------------------------------------------------
# Browser back button (web only)
# ----------------------------------------------------------------------------

## The browser's back button cannot be cancelled, so while a screen other
## than the title or the splash is open Main keeps one extra history entry;
## going "back" pops that entry (the page stays) and Main treats it as a back
## request.
func _setup_web_back() -> void:
	if not OS.has_feature("web"):
		return
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window == null:
		return
	_web_back_callback = JavaScriptBridge.create_callback(_on_web_popstate)
	window.addEventListener("popstate", _web_back_callback)


func _arm_web_history() -> void:
	if not OS.has_feature("web") or _web_back_callback == null:
		return
	if _web_history_armed or current_screen_id == SCREEN_TITLE or current_screen_id == SCREEN_SPLASH:
		return
	_web_history_armed = true
	JavaScriptBridge.eval("try { history.pushState({operatorMatrix: 1}, ''); } catch (e) {}", true)


func _on_web_popstate(_args: Array) -> void:
	_web_history_armed = false
	handle_back(false)
	_arm_web_history()


# ============================================================================
# Autoload access (static)
# ============================================================================

## The autoload node called `node_name`, or null when it is not in the tree.
static func autoload_node(node_name: String) -> Node:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop
		if tree.root != null:
			return tree.root.get_node_or_null(NodePath(node_name))
	return null


static func settings() -> SettingsScript:
	return autoload_node("SettingsManager") as SettingsScript


static func events() -> GameEventsScript:
	return autoload_node("GameEvents") as GameEventsScript


static func saves() -> SaveScript:
	return autoload_node("SaveManager") as SaveScript


static func levels() -> LevelsScript:
	return autoload_node("LevelManager") as LevelsScript


static func audio_init() -> AudioInitScript:
	return autoload_node("AudioInit") as AudioInitScript


## Asks Main to switch screens (GameEvents.navigate).
static func go_to(screen: StringName, params: Dictionary = {}) -> void:
	var bus: GameEventsScript = events()
	if bus != null:
		bus.navigate.emit(screen, params)


## Requests a screen-reader announcement (GameEvents.announce).
static func announce(text: String) -> void:
	var bus: GameEventsScript = events()
	if bus != null:
		bus.announce.emit(text)


## The player's mute (AudioInit.user_muted).
static func is_muted() -> bool:
	var node: AudioInitScript = audio_init()
	return node != null and node.user_muted


static func set_muted(muted: bool) -> void:
	var node: AudioInitScript = audio_init()
	if node != null:
		node.user_muted = muted


## AudioManager volume, linear 0-1. `channel` is &"sfx" or &"music". The
## AudioManager is called by method name because its script is still being
## replaced by its owner; a missing method reads as full volume.
static func get_volume(channel: StringName) -> float:
	var node: Node = autoload_node("AudioManager")
	var method: StringName = StringName("get_%s_volume" % channel)
	if node == null or not node.has_method(method):
		return 1.0
	var value: Variant = node.call(method)
	if value is float or value is int:
		var volume: float = value
		return clampf(volume, 0.0, 1.0)
	return 1.0


static func set_volume(channel: StringName, linear: float) -> void:
	var node: Node = autoload_node("AudioManager")
	var method: StringName = StringName("set_%s_volume" % channel)
	if node != null and node.has_method(method):
		node.call(method, clampf(linear, 0.0, 1.0))


# ============================================================================
# Shared look of the shell screens (static)
# ============================================================================

## The look comes from UiStyle (src/ui/ui_style.gd, spec 15.15), the single
## token source that ThemePalette (board, HUD) reads too, so menus and the
## board share background, panels, text, accent, focus ring and danger in
## every contrast and colour-blind mode. color() roles -> UiStyle tokens:
const ROLE_TOKENS: Dictionary = {
	&"background": &"bg.base",
	&"grid": &"bg.grid",
	&"panel": &"surface.panel",
	&"panel_raised": &"surface.raised",
	&"panel_hover": &"surface.hover",
	&"border": &"line.control",
	&"text": &"text.primary",
	&"muted": &"text.secondary",
	&"accent": &"accent",
	&"on_accent": &"on.accent",
	&"focus": &"focus.ring",
	&"danger": &"status.danger",
	&"danger_border": &"status.danger",
	&"stasis": &"status.stasis",
	&"gold": &"star.fill",
}

## Metadata keys read by style_tree().
const META_FONT: StringName = &"om_font_size"    # int: font size at scale 1.0
const META_COLOR: StringName = &"om_color"       # StringName: colour role of the text
const META_KIND: StringName = &"om_kind"         # StringName: see _style_control()
const META_ACTIVE: StringName = &"om_active"     # bool: highlighted variant (rows)

const BASE_FONT_SIZE: int = 18
## Smallest side of anything the player can press (touch target).
const MIN_TARGET: float = 44.0

## Set while focus is moved by code, so no focus tick is played for it.
static var _silent_focus: bool = false


static func is_high_contrast() -> bool:
	var node: SettingsScript = settings()
	return node != null and node.high_contrast_mode


static func is_reduced_motion() -> bool:
	var node: SettingsScript = settings()
	return node != null and node.reduced_motion


static func font_scale() -> float:
	var node: SettingsScript = settings()
	return node.font_scale if node != null else 1.0


static func color_blind_mode() -> StringName:
	var node: SettingsScript = settings()
	return node.color_blind_mode if node != null else &"off"


## Font size in pixels for a size given at scale 1.0.
static func font_px(base_size: int) -> int:
	return maxi(8, roundi(float(base_size) * font_scale()))


## Colour of a named role (ROLE_TOKENS) for the current settings. Any
## UiStyle token name works too (&"signal", &"status.warn", ...). An unknown
## name is white.
static func color(role: StringName) -> Color:
	if ROLE_TOKENS.has(role):
		return UiStyle.color(ROLE_TOKENS[role])
	if UiStyle.has_token(role):
		return UiStyle.color(role)
	return Color.WHITE


## "1240" -> "1,240" (the active language's separator, I18n.group_digits()).
static func format_score(value: int) -> String:
	return I18n.group_digits(value)


## The outline drawn around the control that has keyboard focus: the
## focus.ring colour with a focus.gap band inside, outside the control.
## `ring` replaces the ring colour (a transparent colour keeps it).
static func make_focus_box(radius: int = 8, ring: Color = Color(0, 0, 0, 0)) -> ChamferStyleBox:
	var box: ChamferStyleBox = UiStyle.focus_box(UiStyle.CUT_L if radius >= 10 else UiStyle.CUT_M)
	if ring.a > 0.0:
		box.border_color = ring
	return box


## A text label. `role` is a colour role of color(); the size follows the
## font-scale setting once style_tree() has run.
static func make_label(text: String, base_size: int = BASE_FONT_SIZE, role: StringName = &"text") -> Label:
	var label: Label = Label.new()
	label.text = text
	label.set_meta(META_FONT, base_size)
	label.set_meta(META_COLOR, role)
	return label


## A styled button. `kind`: &"button", &"primary", &"pulse", &"danger",
## &"quiet", &"card", &"card_dim" or &"tab" (UiStyle.button_box kinds). It is
## wired to the UI sounds and is at least 44 px tall (56 for &"primary").
static func make_button(text: String, kind: StringName = &"button", description: String = "") -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(MIN_TARGET, UiStyle.SIZE_BUTTON_PRIMARY if kind == &"primary" else 48.0)
	button.set_meta(META_FONT, BASE_FONT_SIZE + 2)
	button.set_meta(META_KIND, kind)
	button.accessibility_name = text
	button.accessibility_description = description
	if not description.is_empty():
		button.tooltip_text = description
	wire_feedback(button)
	return button


## A bordered panel. `kind`: &"panel", &"row" or &"note" (any
## UiStyle.panel_box kind works: &"rail", &"inset", &"chip").
static func make_panel(kind: StringName = &"panel") -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.set_meta(META_KIND, kind)
	return panel


## Applies fonts, colours and style boxes to `root` and everything below it,
## for the current settings. Call it after building a screen and again when
## SettingsManager.setting_changed fires.
static func style_tree(root: Node) -> void:
	if root is Control:
		restyle(root as Control)
	for child: Node in root.get_children():
		style_tree(child)


## Applies the look to one control (see style_tree()).
static func restyle(control: Control) -> void:
	if control.has_meta(META_FONT):
		var base_size: int = control.get_meta(META_FONT)
		control.add_theme_font_size_override(&"font_size", font_px(base_size))
		if control is Label:
			control.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_BOLD if base_size >= 28 else (UiStyle.WEIGHT_SEMIBOLD if base_size >= 20 else UiStyle.WEIGHT_REGULAR)))
	if control.has_meta(META_COLOR):
		var role: StringName = control.get_meta(META_COLOR)
		control.add_theme_color_override(&"font_color", color(role))
	if control is StarRow:
		(control as StarRow).refresh(font_scale(), is_high_contrast())
	if not control.has_meta(META_KIND):
		return
	var kind: StringName = control.get_meta(META_KIND)
	match kind:
		&"button", &"primary", &"pulse", &"danger", &"quiet", &"card", &"card_dim", &"tab":
			if control is Button:
				_style_button(control as Button, kind)
		&"toggle":
			if control is Button:
				_style_toggle(control as Button)
		&"slider":
			if control is Slider:
				_style_slider(control as Slider)
		&"row":
			var active: bool = control.get_meta(META_ACTIVE, false)
			control.add_theme_stylebox_override(&"panel", UiStyle.panel_box(&"row_active" if active else &"row"))
		_:
			if control is PanelContainer or control is Panel:
				control.add_theme_stylebox_override(&"panel", UiStyle.panel_box(kind))


static func _style_button(button: Button, kind: StringName) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(state, UiStyle.button_box(kind, state))
	if button is OptionButton:
		# Right to left an OptionButton draws its *_mirrored boxes.
		for state: StringName in UiStyle.MIRRORED_BUTTON_STATES:
			button.add_theme_stylebox_override(UiStyle.mirrored_state(state), UiStyle.button_box(kind, state))
	var colors: Dictionary = UiStyle.button_font_colors(kind)
	for key: StringName in colors.keys():
		button.add_theme_color_override(key, colors[key])
	button.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_BOLD if kind == &"primary" or kind == &"pulse" else UiStyle.WEIGHT_SEMIBOLD))


static func _style_toggle(button: Button) -> void:
	var clear: ChamferStyleBox = UiStyle.panel_box(&"clear")
	clear.content_margin_left = 8.0
	clear.content_margin_right = 8.0
	clear.content_margin_top = 6.0
	clear.content_margin_bottom = 6.0
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, clear)
	button.add_theme_stylebox_override(&"focus", make_focus_box(8))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(state, color(&"text"))
	button.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_SEMIBOLD))


static func _style_slider(slider: Slider) -> void:
	var track: ChamferStyleBox = UiStyle.box(color(&"panel_hover"), color(&"border"), 1, 2.0, 0.0, 4.0)
	var filled: ChamferStyleBox = UiStyle.box(color(&"accent"), color(&"accent"), 0, 2.0, 0.0, 4.0)
	var filled_focus: ChamferStyleBox = UiStyle.box(color(&"focus"), color(&"text"), 1, 2.0, 0.0, 4.0)
	slider.add_theme_stylebox_override(&"slider", track)
	slider.add_theme_stylebox_override(&"grabber_area", filled)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", filled_focus)
	slider.add_theme_stylebox_override(&"focus", make_focus_box(4))


## Connects a control to the UI sounds: GameEvents.ui_focus_moved when it gets
## keyboard focus, GameEvents.ui_pressed when it is activated.
static func wire_feedback(control: Control) -> void:
	control.focus_entered.connect(func() -> void: notify_focus())
	if control is OptionButton:
		(control as OptionButton).item_selected.connect(func(_index: int) -> void: notify_pressed())
		# Its open list is a window of its own, which KeyFeed does not see.
		(control as OptionButton).get_popup().window_input.connect(func(event: InputEvent) -> void:
			control.get_tree().call_group(SrAnnouncer.GROUP, &"player_acts", event))
	elif control is BaseButton:
		(control as BaseButton).pressed.connect(func() -> void: notify_pressed())
	elif control is Slider:
		(control as Slider).drag_ended.connect(func(changed: bool) -> void:
			if changed:
				notify_pressed())


static func notify_pressed() -> void:
	var bus: GameEventsScript = events()
	if bus != null:
		bus.ui_pressed.emit()


## Emits GameEvents.ui_focus_moved unless focus was moved by code
## (focus_silently) or by a click, which already has its own sound.
static func notify_focus() -> void:
	if _silent_focus or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	var bus: GameEventsScript = events()
	if bus != null:
		bus.ui_focus_moved.emit()


## Gives `control` keyboard focus without the focus tick (initial focus).
static func focus_silently(control: Control) -> void:
	if control == null or not is_instance_valid(control) or not control.is_inside_tree():
		return
	_silent_focus = true
	control.grab_focus()
	_silent_focus = false


## Up/Down focus order for a vertical list. Left/Right stay on the control.
static func link_column(controls: Array[Control], wrap: bool = true) -> void:
	var count: int = controls.size()
	for i: int in count:
		var control: Control = controls[i]
		var above: Control = controls[(i - 1 + count) % count] if (wrap or i > 0) else control
		var below: Control = controls[(i + 1) % count] if (wrap or i < count - 1) else control
		control.focus_neighbor_top = control.get_path_to(above)
		control.focus_neighbor_bottom = control.get_path_to(below)
		control.focus_neighbor_left = control.get_path_to(control)
		control.focus_neighbor_right = control.get_path_to(control)


## Left/Right focus order for a horizontal row, `controls` in their order in
## the row's container. Up/Down are left to Godot. A mirrored row (right to
## left, Hebrew: the first control is drawn on the right) swaps them, so
## Right always moves to the control drawn on the right (spec 15.22).
static func link_row(controls: Array[Control], wrap: bool = true) -> void:
	var count: int = controls.size()
	if count == 0:
		return
	var mirrored: bool = controls[0].is_layout_rtl()
	for i: int in count:
		var control: Control = controls[i]
		var before: Control = controls[(i - 1 + count) % count] if (wrap or i > 0) else control
		var after: Control = controls[(i + 1) % count] if (wrap or i < count - 1) else control
		control.focus_neighbor_left = control.get_path_to(after if mirrored else before)
		control.focus_neighbor_right = control.get_path_to(before if mirrored else after)


## Focus links for a row that wraps into visual lines (spec 15.25):
## `lines` holds the lines top to bottom, each an Array of Controls in
## container order. Left/Right move along each line as link_row(line, false)
## (mirrored in right to left); Up/Down move to the control of the line
## above / below whose centre is nearest in x (global rects), and stay on the
## control in the first / last line.
static func link_lines(lines: Array) -> void:
	var typed: Array = []
	for line: Variant in lines:
		var row: Array[Control] = []
		if line is Array:
			for each: Variant in line:
				if each is Control:
					row.append(each)
		typed.append(row)
	for row: Array[Control] in typed:
		link_row(row, false)
	for i: int in typed.size():
		var row: Array[Control] = typed[i]
		var above: Array[Control] = typed[i - 1] if i > 0 else ([] as Array[Control])
		var below: Array[Control] = typed[i + 1] if i < typed.size() - 1 else ([] as Array[Control])
		for control: Control in row:
			var up: Control = _nearest_in_x(control, above)
			var down: Control = _nearest_in_x(control, below)
			control.focus_neighbor_top = control.get_path_to(up if up != null else control)
			control.focus_neighbor_bottom = control.get_path_to(down if down != null else control)


## The control of `line` whose global centre is nearest in x to `from`'s
## (the first of equals), or null for an empty line.
static func _nearest_in_x(from: Control, line: Array[Control]) -> Control:
	var x: float = from.get_global_rect().get_center().x
	var best: Control = null
	var best_distance: float = INF
	for each: Control in line:
		var distance: float = absf(each.get_global_rect().get_center().x - x)
		if distance < best_distance - 0.001:
			best = each
			best_distance = distance
	return best


## Fill colour of a particle type for the current colour-blind mode.
static func particle_color(type: int) -> Color:
	return GameTypes.particle_color(type, color_blind_mode())


## A row of stars drawn in code (the default font has no star glyph that is
## safe on every platform). `earned` of `total` are filled; `reveal` animates
## them in (0 = none shown yet, `total` = all shown).
class StarRow:
	extends Control

	var total: int = 3:
		set(value):
			total = maxi(1, value)
			update_minimum_size()
			queue_redraw()
	var earned: int = 0:
		set(value):
			earned = clampi(value, 0, total)
			queue_redraw()
	## Star size in pixels at font scale 1.0.
	var base_size: float = 20.0:
		set(value):
			base_size = value
			update_minimum_size()
			queue_redraw()
	var reveal: float = 99.0:
		set(value):
			reveal = value
			queue_redraw()
	## Draw the unearned stars as outlines (false: leave them out).
	var show_empty: bool = true:
		set(value):
			show_empty = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Set by refresh(): the font-scale and high-contrast settings.
	var ui_scale: float = 1.0
	var high_contrast: bool = false

	## Where star `index` of a row begins, in a row `width` wide of stars `side`
	## wide with `gap` between them: the first at the side reading starts from.
	static func place(index: int, side: float, gap: float, width: float, rtl: bool) -> float:
		var x: float = (side + gap) * float(index)
		return width - x - side if rtl else x

	func star_px() -> float:
		return base_size * ui_scale

	func gap_px() -> float:
		return star_px() * 0.22

	## Takes over the current settings (size and colours). Shell.restyle()
	## calls this, so a StarRow inside a styled tree needs no extra code.
	func refresh(p_scale: float, p_high_contrast: bool) -> void:
		ui_scale = p_scale
		high_contrast = p_high_contrast
		update_minimum_size()
		queue_redraw()

	func _get_minimum_size() -> Vector2:
		var px: float = star_px()
		return Vector2(px * total + gap_px() * (total - 1), px)

	func _draw() -> void:
		var hc: bool = high_contrast
		var fill: Color = UiStyle.color_for(&"star.fill", hc)
		var outline: Color = UiStyle.color_for(&"star.empty", hc)
		var px: float = star_px()
		var top: float = (size.y - px) * 0.5
		for i: int in total:
			var center: Vector2 = Vector2(place(i, px, gap_px(), size.x, is_layout_rtl()) + px * 0.5, top + px * 0.5)
			var shown: float = clampf(reveal - float(i), 0.0, 1.0)
			if i < earned and shown > 0.0:
				# Overshoot a little while the star pops in.
				var grow: float = 1.0 if shown >= 1.0 else shown * (1.0 + 0.35 * sin(shown * PI))
				# No outline on a filled star: at small sizes it would eat
				# the points, and the fill already stands out on its own.
				# A star that has only just started to appear is too small to
				# triangulate (the renderer logs an error for it): skip it.
				if px * 0.5 * grow >= 1.5:
					draw_colored_polygon(_star_points(center, px * 0.5 * grow), fill)
			elif show_empty:
				_draw_outline(center, px * 0.5, outline, 2.0 if hc else 1.5)

	func _draw_outline(center: Vector2, radius: float, line_color: Color, width: float) -> void:
		var points: PackedVector2Array = _star_points(center, radius)
		points.append(points[0])
		draw_polyline(points, line_color, width, true)

	static func _star_points(center: Vector2, radius: float) -> PackedVector2Array:
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in 10:
			var r: float = radius if i % 2 == 0 else radius * 0.42
			var angle: float = -PI * 0.5 + PI * 0.2 * float(i)
			points.append(center + Vector2(cos(angle), sin(angle)) * r)
		return points
