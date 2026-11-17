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
##                       (AttemptAnalysis markers, "Retry and show my mistakes");
##                       resume.timing carries the wave times (WavePacer)
##   &"level_complete"  {level_number, outcome: StringName, score, stars,
##                       best_score, summary: Dictionary, analysis: Dictionary
##                       (AttemptAnalysis result, for "What went wrong"),
##                       timing: Dictionary (WaveClock.summary(), spec 15.14)}
##   &"settings"        {return_to: StringName, return_params: Dictionary}
## An unknown screen, or one whose scene is missing or broken, logs a warning
## and shows the title screen instead.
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
## The second half of this file is the shared look of the shell screens
## (colours, styled buttons, the star row). The menus use it through
##     const Shell := preload("res://src/main/main.gd")
## All of it is static, so a screen also works when it is run on its own.

## The active screen changed. `screen` is the id that is now shown (the title
## id when a fallback happened).
signal screen_changed(screen: StringName)

const GameTypes := preload("res://src/systems/game_types.gd")
const SrAnnouncer := preload("res://src/ui/sr_announcer.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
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

## Screen id -> scene path. Scenes are loaded at runtime with load(), so a
## scene another owner has not written yet is not a parse error here.
const SCREEN_SCENES: Dictionary = {
	&"title": "res://src/menus/title_screen.tscn",
	&"level_select": "res://src/menus/level_select.tscn",
	&"game": "res://src/main/game_board.tscn",
	&"level_complete": "res://src/menus/level_complete.tscn",
	&"settings": "res://src/ui/accessibility_settings.tscn",
}

## Where "back" leads when the screen does not handle it itself.
const BACK_TARGETS: Dictionary = {
	&"level_select": &"title",
	&"settings": &"title",
	&"game": &"level_select",
	&"level_complete": &"level_select",
}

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

var _background: ColorRect = null
var _fade: ColorRect = null
var _fade_tween: Tween = null
var _outgoing_serial: int = 0
var _web_back_callback: JavaScriptObject = null
var _web_history_armed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_restore_audio_settings()
	_build()
	events().navigate.connect(_on_navigate)
	settings().setting_changed.connect(_on_setting_changed)
	# Main decides what "back" does, per screen.
	get_tree().quit_on_go_back = false
	_setup_web_back()
	show_screen(SCREEN_TITLE, {})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		handle_back(true)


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
	if instance.has_method(&"setup"):
		instance.call(&"setup", shown_params)
	current_screen = instance
	current_screen_id = shown
	current_params = shown_params
	add_child(instance)
	move_child(instance, _background.get_index() + 1)
	_play_fade()
	_arm_web_history()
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

	if OS.is_debug_build() and ResourceLoader.exists(DEBUG_OVERLAY_PATH):
		var packed: PackedScene = load(DEBUG_OVERLAY_PATH) as PackedScene
		if packed != null:
			debug_overlay = packed.instantiate()
			if debug_overlay != null:
				add_child(debug_overlay)
		else:
			push_warning("Main: %s could not be loaded" % DEBUG_OVERLAY_PATH)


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
	var base: Color = color(&"background")
	if is_reduced_motion():
		_fade.color = Color(base, 0.0)
		return
	_fade.color = Color(base, 1.0)
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, ^"color:a", 0.0, FADE_SEC)


func _on_navigate(screen: StringName, params: Dictionary) -> void:
	show_screen(screen, params)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == SettingsScript.SETTING_HIGH_CONTRAST:
		_background.color = color(&"background")
		_fade.color = Color(_background.color, _fade.color.a)
	elif key == SettingsScript.SETTING_REDUCED_MOTION and is_reduced_motion():
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_fade.color = Color(_fade.color, 0.0)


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
## than the title is open Main keeps one extra history entry; going "back"
## pops that entry (the page stays) and Main treats it as a back request.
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
	if _web_history_armed or current_screen_id == SCREEN_TITLE:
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

## Shared palette of the game screens (src/ui/theme_palette.gd). It is loaded
## at runtime when it exists, so the menus use the same colours as the board
## (background, panels, text, accent, focus ring, danger), in both contrast
## modes; without it the local values in color() apply. "on_accent" is then
## the palette's contrast_on(accent).
const PALETTE_PATH: String = "res://src/ui/theme_palette.gd"
## color() role -> static function of the shared palette.
const PALETTE_ROLES: Dictionary = {
	&"background": &"background",
	&"grid": &"grid_line",
	&"panel": &"panel",
	&"border": &"panel_border",
	&"text": &"text",
	&"muted": &"text_dim",
	&"focus": &"focus",
	&"accent": &"accent",
	&"danger_border": &"danger",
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
static var _palette: Script = null
static var _palette_methods: Dictionary = {}
static var _palette_checked: bool = false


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


## Colour of `role` from the shared palette, or null when the palette is
## missing or has no such colour.
static func _palette_color(role: StringName) -> Variant:
	if not _palette_checked:
		_palette_checked = true
		if ResourceLoader.exists(PALETTE_PATH):
			_palette = load(PALETTE_PATH) as Script
		if _palette != null:
			for method: Dictionary in _palette.get_script_method_list():
				_palette_methods[StringName(str(method.get("name", "")))] = true
	if _palette == null or not PALETTE_ROLES.has(role):
		return null
	var method_name: StringName = PALETTE_ROLES[role]
	if not _palette_methods.has(method_name):
		return null
	var value: Variant = _palette.call(method_name)
	if value is Color:
		return value
	return null


## Font size in pixels for a size given at scale 1.0.
static func font_px(base_size: int) -> int:
	return maxi(8, roundi(float(base_size) * font_scale()))


## Colour of a named role, for the current contrast mode (spec 8.1, 14.6).
static func color(role: StringName) -> Color:
	var shared: Variant = _palette_color(role)
	if shared is Color:
		var shared_color: Color = shared
		return shared_color
	if role == &"on_accent" and _palette != null and _palette_methods.has(&"contrast_on"):
		var on_accent: Variant = _palette.call(&"contrast_on", color(&"accent"))
		if on_accent is Color:
			var on_accent_color: Color = on_accent
			return on_accent_color
	var hc: bool = is_high_contrast()
	match role:
		&"background":
			return Color("1a1a1a") if hc else Color("0a0a1a")
		&"grid":
			return Color("3a3a6a") if hc else Color("1a1a3a")
		&"panel":
			return Color("000000") if hc else Color("10102a")
		&"panel_raised":
			return Color("0d0d0d") if hc else Color("15153a")
		&"panel_hover":
			return Color("262626") if hc else Color("1d1d50")
		&"border":
			return Color("ffffff") if hc else Color("2a2a5a")
		&"text":
			return Color("ffffff") if hc else Color("e8eaf2")
		&"muted":
			return Color("e5e5e5") if hc else Color("a3a8c3")
		&"accent":
			return Color("6ee7b7") if hc else Color("34d399")
		&"on_accent":
			return Color("000000") if hc else Color("052e1f")
		&"focus":
			return Color("ffd60a") if hc else Color("34d399")
		&"danger":
			return Color("ff6b6b") if hc else Color("f87171")
		&"danger_border":
			return Color("ff6b6b") if hc else Color("dc2626")
		&"stasis":
			return Color("d1d5db") if hc else Color("9ca3af")
		&"gold":
			return Color("ffd60a") if hc else Color("eab308")
	return Color.WHITE


## "1240" -> "1,240".
static func format_score(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" + out) if value < 0 else out


static func make_box(bg: Color, border: Color, border_width: int = 2, radius: int = 8, pad_h: float = 16.0, pad_v: float = 10.0) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	return box


## The outline drawn around the control that has keyboard focus. `ring`
## replaces the focus colour (a transparent colour keeps it).
static func make_focus_box(radius: int = 8, ring: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var width: int = 4 if is_high_contrast() else 3
	var ring_color: Color = color(&"focus") if ring.a <= 0.0 else ring
	var box: StyleBoxFlat = make_box(Color(0, 0, 0, 0), ring_color, width, radius + 2, 0.0, 0.0)
	box.draw_center = false
	box.set_expand_margin_all(3.0)
	return box


## A text label. `role` is a colour role of color(); the size follows the
## font-scale setting once style_tree() has run.
static func make_label(text: String, base_size: int = BASE_FONT_SIZE, role: StringName = &"text") -> Label:
	var label: Label = Label.new()
	label.text = text
	label.set_meta(META_FONT, base_size)
	label.set_meta(META_COLOR, role)
	return label


## A styled button. `kind`: &"button", &"primary", &"danger", &"card" or
## &"card_dim". It is wired to the UI sounds and is at least 44 px tall.
static func make_button(text: String, kind: StringName = &"button", description: String = "") -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(MIN_TARGET, 48.0)
	button.set_meta(META_FONT, BASE_FONT_SIZE + 2)
	button.set_meta(META_KIND, kind)
	button.accessibility_name = text
	button.accessibility_description = description
	if not description.is_empty():
		button.tooltip_text = description
	wire_feedback(button)
	return button


## A bordered panel. `kind`: &"panel", &"row" or &"note".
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
	if control.has_meta(META_COLOR):
		var role: StringName = control.get_meta(META_COLOR)
		control.add_theme_color_override(&"font_color", color(role))
	if control is StarRow:
		(control as StarRow).refresh(font_scale(), is_high_contrast())
	if not control.has_meta(META_KIND):
		return
	var kind: StringName = control.get_meta(META_KIND)
	match kind:
		&"button", &"primary", &"danger", &"card", &"card_dim":
			if control is Button:
				_style_button(control as Button, kind)
		&"toggle":
			if control is Button:
				_style_toggle(control as Button)
		&"slider":
			if control is Slider:
				_style_slider(control as Slider)
		&"panel":
			control.add_theme_stylebox_override(&"panel", make_box(color(&"panel"), color(&"border"), 2, 12, 24.0, 20.0))
		&"note":
			control.add_theme_stylebox_override(&"panel", make_box(color(&"panel"), color(&"accent"), 2, 8, 14.0, 10.0))
		&"row":
			var active: bool = control.get_meta(META_ACTIVE, false)
			var border: Color = color(&"focus") if active else color(&"border")
			var fill: Color = color(&"panel_raised") if active else color(&"panel")
			var width: int = (3 if active else 1) if not is_high_contrast() else (4 if active else 2)
			control.add_theme_stylebox_override(&"panel", make_box(fill, border, width, 8, 16.0, 10.0))


static func _style_button(button: Button, kind: StringName) -> void:
	var radius: int = 10 if kind == &"card" or kind == &"card_dim" else 8
	var border_width: int = 2
	var bg: Color = color(&"panel_raised")
	var bg_hover: Color = color(&"panel_hover")
	var bg_pressed: Color = color(&"panel_hover").lerp(color(&"accent"), 0.25)
	var border: Color = color(&"border")
	var border_hover: Color = color(&"accent")
	var text: Color = color(&"text")
	var text_hover: Color = color(&"text")
	match kind:
		&"primary":
			bg = color(&"accent")
			bg_hover = color(&"accent").lightened(0.15)
			bg_pressed = color(&"accent").darkened(0.15)
			border = color(&"accent")
			border_hover = color(&"text")
			text = color(&"on_accent")
			text_hover = color(&"on_accent")
		&"danger":
			border = color(&"danger_border")
			border_hover = color(&"danger")
			text = color(&"danger")
			text_hover = color(&"danger")
		&"card_dim":
			bg = color(&"panel")
			bg_hover = color(&"panel")
			bg_pressed = color(&"panel")
			border_hover = color(&"border")
			if not is_high_contrast():
				border = Color(color(&"border"), 0.55)
	button.add_theme_stylebox_override(&"normal", make_box(bg, border, border_width, radius))
	button.add_theme_stylebox_override(&"hover", make_box(bg_hover, border_hover, border_width, radius))
	button.add_theme_stylebox_override(&"pressed", make_box(bg_pressed, border_hover, border_width, radius))
	button.add_theme_stylebox_override(&"disabled", make_box(color(&"panel"), Color(border, 0.5), border_width, radius))
	# A filled button whose fill is the focus colour (the accent in high
	# contrast) gets a ring in the text colour, so focus stays visible.
	var ring: Color = Color(0, 0, 0, 0)
	if kind == &"primary" and bg.is_equal_approx(color(&"focus")):
		ring = color(&"text")
	button.add_theme_stylebox_override(&"focus", make_focus_box(radius, ring))
	button.add_theme_color_override(&"font_color", text)
	button.add_theme_color_override(&"font_hover_color", text_hover)
	button.add_theme_color_override(&"font_pressed_color", text_hover)
	button.add_theme_color_override(&"font_hover_pressed_color", text_hover)
	button.add_theme_color_override(&"font_focus_color", text)
	button.add_theme_color_override(&"font_disabled_color", color(&"muted"))


static func _style_toggle(button: Button) -> void:
	var clear: StyleBoxFlat = make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 8, 8.0, 6.0)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, clear)
	button.add_theme_stylebox_override(&"focus", make_focus_box(8))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(state, color(&"text"))


static func _style_slider(slider: Slider) -> void:
	var track: StyleBoxFlat = make_box(color(&"panel_hover"), color(&"border"), 1, 4, 0.0, 4.0)
	var filled: StyleBoxFlat = make_box(color(&"accent"), color(&"accent"), 0, 4, 0.0, 4.0)
	var filled_focus: StyleBoxFlat = make_box(color(&"focus"), color(&"text"), 1, 4, 0.0, 4.0)
	slider.add_theme_stylebox_override(&"slider", track)
	slider.add_theme_stylebox_override(&"grabber_area", filled)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", filled_focus)


## Connects a control to the UI sounds: GameEvents.ui_focus_moved when it gets
## keyboard focus, GameEvents.ui_pressed when it is activated.
static func wire_feedback(control: Control) -> void:
	control.focus_entered.connect(func() -> void: notify_focus())
	if control is OptionButton:
		(control as OptionButton).item_selected.connect(func(_index: int) -> void: notify_pressed())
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


## Left/Right focus order for a horizontal row. Up/Down are left to Godot.
static func link_row(controls: Array[Control], wrap: bool = true) -> void:
	var count: int = controls.size()
	for i: int in count:
		var control: Control = controls[i]
		var before: Control = controls[(i - 1 + count) % count] if (wrap or i > 0) else control
		var after: Control = controls[(i + 1) % count] if (wrap or i < count - 1) else control
		control.focus_neighbor_left = control.get_path_to(before)
		control.focus_neighbor_right = control.get_path_to(after)


## Fill colour of a particle type for the current colour-blind mode.
static func particle_color(type: int) -> Color:
	return GameTypes.particle_color(type, color_blind_mode())


## Draws the shape of a particle type (circle, square, triangle, diamond:
## shape, not colour, identifies the type) centred on `center`.
static func draw_particle(canvas: CanvasItem, type: int, center: Vector2, radius: float, fill: Color, outline: Color = Color(0, 0, 0, 0), outline_width: float = 0.0) -> void:
	# Nothing to see below half a pixel, and a collapsed polygon makes the
	# renderer log a triangulation error.
	if radius < 0.5:
		return
	var points: PackedVector2Array = PackedVector2Array()
	match GameTypes.particle_shape(type):
		&"circle":
			canvas.draw_circle(center, radius, fill)
			if outline_width > 0.0:
				canvas.draw_arc(center, radius, 0.0, TAU, 32, outline, outline_width, true)
			return
		&"square":
			var half: float = radius * 0.86
			points = PackedVector2Array([
				center + Vector2(-half, -half), center + Vector2(half, -half),
				center + Vector2(half, half), center + Vector2(-half, half),
			])
		&"triangle":
			points = PackedVector2Array([
				center + Vector2(0.0, -radius), center + Vector2(radius * 0.92, radius * 0.72),
				center + Vector2(-radius * 0.92, radius * 0.72),
			])
		_:
			points = PackedVector2Array([
				center + Vector2(0.0, -radius), center + Vector2(radius, 0.0),
				center + Vector2(0.0, radius), center + Vector2(-radius, 0.0),
			])
	canvas.draw_colored_polygon(points, fill)
	if outline_width > 0.0:
		points.append(points[0])
		canvas.draw_polyline(points, outline, outline_width, true)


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
		var fill: Color = Color("ffd60a") if hc else Color("eab308")
		var outline: Color = Color("ffffff") if hc else Color("4b4f7a")
		var px: float = star_px()
		var top: float = (size.y - px) * 0.5
		for i: int in total:
			var center: Vector2 = Vector2(px * 0.5 + (px + gap_px()) * i, top + px * 0.5)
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
