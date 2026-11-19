extends CanvasLayer
## Screen-reader announcer.
##
## Listens to GameEvents.announce(text). While
## SettingsManager.sr_announcements is on, each announcement is made
## reachable by assistive technology:
##   - web: through the godot-aria live region when its shell is loaded,
##     otherwise through an aria-live element this script creates in the page;
##   - elsewhere: spoken with DisplayServer.tts_speak(), but only when the
##     project enables text-to-speech, the platform supports it and a voice is
##     installed, in a voice of the game's language (I18n.language(), English
##     when it has none). Otherwise nothing happens.
## Announcements made while the setting is off are dropped.
##
## Every announcement goes through Names.spoken_text() first, so an operator
## written with its sign ("Kin [+]", as level intros and the Controls list
## write it) is heard as "Kin, plus": no caller has to remember that, and no
## screen reader is handed a bracket or a bare sign. `last_announcement`, the
## toast and `announced` carry the spoken form.
##
## For testing, `toast_enabled` shows every announcement as text at the
## bottom of the screen for a few seconds, on a UiStyle note plate (tokens
## and type scale; restyled when contrast, colour-blind mode or font scale
## change). The choice is stored in
## SaveManager ("accessibility" / "announcement_toast"). Other code finds this
## node through the group "sr_announcer".

## An announcement was delivered (after the settings check).
signal announced(text: String)

const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const SaveScript := preload("res://src/levels/save_manager.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")

const GROUP: StringName = &"sr_announcer"
const SAVE_SECTION: String = "accessibility"
const SAVE_KEY_TOAST: String = "announcement_toast"
const TOAST_SEC: float = 4.0

## Creates the hidden live region once, then swaps its text. Clearing first
## makes screen readers repeat a message that is identical to the last one.
## The placeholders are replaced by JSON string literals: the text and the
## game's language (I18n.language()), which the region carries as its lang
## so the screen reader picks the right voice (the page's own lang follows
## too, I18n.apply()).
const LIVE_REGION_JS: String = """(function (text, lang) {
	var id = 'operator-matrix-sr-live';
	var region = document.getElementById(id);
	if (!region) {
		region = document.createElement('div');
		region.id = id;
		region.setAttribute('role', 'status');
		region.setAttribute('aria-live', 'polite');
		region.setAttribute('aria-atomic', 'true');
		region.style.cssText = 'position:absolute;width:1px;height:1px;margin:-1px;padding:0;border:0;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap;';
		document.body.appendChild(region);
	}
	region.lang = lang;
	region.textContent = '';
	window.setTimeout(function () { region.textContent = text; }, 60);
})(__TEXT__, __LANG__);"""

## Show announcements on screen (testing aid, also usable as captions).
var toast_enabled: bool = false:
	set(value):
		toast_enabled = value
		if not value:
			_hide_toast()
## The last delivered announcement ("" before the first).
var last_announcement: String = ""
## Number of delivered announcements.
var announcement_count: int = 0

var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_timer: Timer = null
var _settings: SettingsScript = null
var _saves: SaveScript = null
var _tts_checked: bool = false
var _tts_voice: String = ""
## The game language _tts_voice was picked for (picked again on a change).
var _tts_language: StringName = &""


func _ready() -> void:
	layer = 100
	add_to_group(GROUP)
	# Autoloads are looked up in the tree instead of by their global names, so
	# this script also compiles in tools that do not register autoloads
	# (godot --check-only).
	_settings = get_node_or_null(^"/root/SettingsManager") as SettingsScript
	_saves = get_node_or_null(^"/root/SaveManager") as SaveScript
	var events: GameEventsScript = get_node_or_null(^"/root/GameEvents") as GameEventsScript
	_build_toast()
	if _saves != null:
		var stored: Variant = _saves.get_value(SAVE_SECTION, SAVE_KEY_TOAST, false)
		if stored is bool:
			var stored_flag: bool = stored
			toast_enabled = stored_flag
	if events != null:
		events.announce.connect(announce)
	if _settings != null:
		_settings.setting_changed.connect(_on_setting_changed)


## Delivers `text` as an announcement (same as emitting GameEvents.announce).
func announce(text: String) -> void:
	var clean: String = Names.spoken_text(text.strip_edges())
	if clean.is_empty() or not _announcements_on():
		return
	last_announcement = clean
	announcement_count += 1
	_speak(clean)
	if toast_enabled:
		_show_toast(clean)
	announced.emit(clean)


## Turns the on-screen toast on or off and remembers the choice.
func set_toast_enabled(enabled: bool) -> void:
	toast_enabled = enabled
	if _saves != null:
		_saves.set_value(SAVE_SECTION, SAVE_KEY_TOAST, enabled)


## SettingsManager.sr_announcements (on when the autoload is missing).
func _announcements_on() -> bool:
	return _settings == null or _settings.sr_announcements


## True while the toast is on screen.
func is_toast_visible() -> bool:
	return _toast_panel != null and _toast_panel.visible


func _speak(text: String) -> void:
	if OS.has_feature("web"):
		_speak_web(text)
	else:
		_speak_tts(text)


func _speak_web(text: String) -> void:
	# Prefer godot-aria's own live region when its HTML shell is in use.
	var aria: Node = get_node_or_null(^"/root/GodotARIA")
	if aria != null and aria.has_method(&"notify_screen_reader") and aria.get(&"aria_proxy") != null:
		aria.call(&"notify_screen_reader", text, true, String(I18n.language()))
		return
	JavaScriptBridge.eval(live_region_js(text), true)


## LIVE_REGION_JS filled for `text` in the active language.
static func live_region_js(text: String) -> String:
	return LIVE_REGION_JS.replace("__TEXT__", JSON.stringify(text)).replace("__LANG__", JSON.stringify(String(I18n.language())))


func _speak_tts(text: String) -> void:
	if not _tts_available():
		return
	DisplayServer.tts_speak(text, _tts_voice)


## Checks once whether speech can work at all, and picks a voice.
func _tts_available() -> bool:
	if _tts_checked and _tts_language == I18n.language():
		return not _tts_voice.is_empty()
	_tts_checked = true
	_tts_language = I18n.language()
	_tts_voice = ""
	# The DisplayServer logs an error for every TTS call when the project
	# setting is off, so ask the setting first.
	if not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	# The game's language (spec 15.22), not the system's: the texts are in it.
	var language: String = String(_tts_language)
	var preferred: PackedStringArray = DisplayServer.tts_get_voices_for_language(language)
	if preferred.is_empty() and language != "en":
		preferred = DisplayServer.tts_get_voices_for_language("en")
	if not preferred.is_empty():
		_tts_voice = preferred[0]
		return true
	var voices: Array[Dictionary] = DisplayServer.tts_get_voices()
	if voices.is_empty():
		return false
	var first_id: Variant = voices[0].get("id", "")
	_tts_voice = str(first_id)
	return not _tts_voice.is_empty()


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "Toast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	add_child(_toast_panel)
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_panel.offset_bottom = -16.0
	_toast_panel.offset_top = -16.0

	_toast_label = Label.new()
	_toast_label.name = "ToastLabel"
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.custom_minimum_size = Vector2(560.0, 0.0)
	_toast_panel.add_child(_toast_label)

	_toast_timer = Timer.new()
	_toast_timer.name = "ToastTimer"
	_toast_timer.one_shot = true
	_toast_timer.wait_time = TOAST_SEC
	_toast_timer.timeout.connect(_hide_toast)
	add_child(_toast_timer)
	_style_toast()


## The toast in the Synth Console look: a UiStyle "note" plate (chamfered,
## accent edge, its own values in high contrast and the colour-blind modes),
## Space Grotesk at the body step of the type scale (never under 12 px).
func _style_toast() -> void:
	var plate: StyleBox = UiStyle.panel_box(&"note")
	plate.content_margin_left = float(UiStyle.SPACE_4)
	plate.content_margin_right = float(UiStyle.SPACE_4)
	_toast_panel.add_theme_stylebox_override(&"panel", plate)
	_toast_label.add_theme_color_override(&"font_color", UiStyle.color(&"text.primary"))
	_toast_label.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_MEDIUM))
	_toast_label.add_theme_font_size_override(&"font_size", UiStyle.type_px(&"label"))


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_panel.visible = true
	# Shrink back to the new text before growing from the bottom edge again.
	_toast_panel.size = Vector2.ZERO
	_toast_timer.start()


func _hide_toast() -> void:
	if _toast_timer != null:
		_toast_timer.stop()
	if _toast_panel != null:
		_toast_panel.visible = false


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == SettingsScript.SETTING_HIGH_CONTRAST or key == SettingsScript.SETTING_FONT_SCALE or key == SettingsScript.SETTING_COLOR_BLIND_MODE:
		_style_toast()
	elif key == SettingsScript.SETTING_SR_ANNOUNCEMENTS and not _announcements_on():
		_hide_toast()
