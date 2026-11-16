extends Node
## Accessibility settings.
##
## Values start from system preferences (web media queries). Only settings the
## player has explicitly changed are written to disk, so untouched settings keep
## following the system preference on later launches.
## Change values through the set_* methods so listeners and the save stay in sync.

signal setting_changed(key: StringName, value: Variant)

const SETTINGS_PATH: String = "user://settings.cfg"
const SECTION: String = "accessibility"
const SAVE_DEBOUNCE_SEC: float = 0.5
const FONT_SCALE_MIN: float = 0.8
const FONT_SCALE_MAX: float = 2.0
const COLOR_BLIND_MODES: Array[StringName] = [
	&"off", &"deuteranopia", &"protanopia", &"tritanopia",
]

const SETTING_HIGH_CONTRAST: StringName = &"high_contrast"
const SETTING_FONT_SCALE: StringName = &"font_scale"
const SETTING_REDUCED_MOTION: StringName = &"reduced_motion"
const SETTING_COLOR_BLIND_MODE: StringName = &"color_blind_mode"
const SETTING_SR_ANNOUNCEMENTS: StringName = &"sr_announcements"

var high_contrast_mode: bool = false
var font_scale: float = 1.0
var reduced_motion: bool = false
var color_blind_mode: StringName = &"off"
var sr_announcements: bool = true

## Settings the player has explicitly chosen; only these are persisted.
var _overrides: Dictionary[StringName, bool] = {}
var _save_pending: bool = false
var _save_timer: Timer


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SEC
	_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS  # save from a pause menu too
	_save_timer.timeout.connect(_save_settings)
	add_child(_save_timer)

	_detect_system_preferences()
	_load_settings()


func _notification(what: int) -> void:
	# Don't lose a debounced save when the window closes or the tab is hidden.
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			flush()


func set_high_contrast(enabled: bool) -> void:
	var changed: bool = high_contrast_mode != enabled
	high_contrast_mode = enabled
	_commit(SETTING_HIGH_CONTRAST, enabled, changed)


func set_font_scale(scale: float) -> void:
	if not is_finite(scale):
		push_warning("SettingsManager: ignoring non-finite font scale")
		return
	var clamped: float = clampf(scale, FONT_SCALE_MIN, FONT_SCALE_MAX)
	var changed: bool = not is_equal_approx(font_scale, clamped)
	font_scale = clamped
	_commit(SETTING_FONT_SCALE, clamped, changed)


func set_reduced_motion(enabled: bool) -> void:
	var changed: bool = reduced_motion != enabled
	reduced_motion = enabled
	_commit(SETTING_REDUCED_MOTION, enabled, changed)


func set_color_blind_mode(mode: StringName) -> void:
	if mode not in COLOR_BLIND_MODES:
		push_warning("SettingsManager: unknown color blind mode '%s'" % mode)
		return
	var changed: bool = color_blind_mode != mode
	color_blind_mode = mode
	_commit(SETTING_COLOR_BLIND_MODE, mode, changed)


func set_sr_announcements(enabled: bool) -> void:
	var changed: bool = sr_announcements != enabled
	sr_announcements = enabled
	_commit(SETTING_SR_ANNOUNCEMENTS, enabled, changed)


## Writes any pending save immediately.
func flush() -> void:
	if _save_pending:
		_save_settings()


func _commit(key: StringName, value: Variant, changed: bool) -> void:
	var newly_overridden: bool = not _overrides.has(key)
	_overrides[key] = true
	if changed:
		setting_changed.emit(key, value)
	if changed or newly_overridden:
		_save_pending = true
		_save_timer.start()


func _detect_system_preferences() -> void:
	if not OS.has_feature("web"):
		return
	reduced_motion = _media_query_matches("(prefers-reduced-motion: reduce)")
	high_contrast_mode = _media_query_matches("(prefers-contrast: more)")


func _media_query_matches(query: String) -> bool:
	var result: Variant = JavaScriptBridge.eval("window.matchMedia('%s').matches" % query)
	return result is bool and result


func _save_settings() -> void:
	_save_timer.stop()
	_save_pending = false

	var values: Dictionary[StringName, Variant] = {
		SETTING_HIGH_CONTRAST: high_contrast_mode,
		SETTING_FONT_SCALE: font_scale,
		SETTING_REDUCED_MOTION: reduced_motion,
		SETTING_COLOR_BLIND_MODE: String(color_blind_mode),
		SETTING_SR_ANNOUNCEMENTS: sr_announcements,
	}
	var config := ConfigFile.new()
	for key: StringName in _overrides:
		config.set_value(SECTION, String(key), values[key])

	var err: Error = config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("SettingsManager: could not save settings (%s)" % error_string(err))


func _load_settings() -> void:
	var config := ConfigFile.new()
	var err: Error = config.load(SETTINGS_PATH)
	if err == ERR_FILE_NOT_FOUND:
		return
	if err != OK:
		push_warning("SettingsManager: could not read settings (%s), using defaults" % error_string(err))
		return

	var value: Variant = _read(config, SETTING_HIGH_CONTRAST, [TYPE_BOOL])
	if value != null:
		high_contrast_mode = value
		_overrides[SETTING_HIGH_CONTRAST] = true

	value = _read(config, SETTING_FONT_SCALE, [TYPE_FLOAT, TYPE_INT])
	if value != null and is_finite(float(value)):
		font_scale = clampf(float(value), FONT_SCALE_MIN, FONT_SCALE_MAX)
		_overrides[SETTING_FONT_SCALE] = true

	value = _read(config, SETTING_REDUCED_MOTION, [TYPE_BOOL])
	if value != null:
		reduced_motion = value
		_overrides[SETTING_REDUCED_MOTION] = true

	value = _read(config, SETTING_COLOR_BLIND_MODE, [TYPE_STRING, TYPE_STRING_NAME])
	if value != null:
		var mode := StringName(value)
		if mode in COLOR_BLIND_MODES:
			color_blind_mode = mode
			_overrides[SETTING_COLOR_BLIND_MODE] = true
		else:
			push_warning("SettingsManager: ignoring unknown color blind mode '%s'" % mode)

	value = _read(config, SETTING_SR_ANNOUNCEMENTS, [TYPE_BOOL])
	if value != null:
		sr_announcements = value
		_overrides[SETTING_SR_ANNOUNCEMENTS] = true


## Returns the stored value, or null when it is missing or has the wrong type.
func _read(config: ConfigFile, key: StringName, allowed_types: Array[int]) -> Variant:
	if not config.has_section_key(SECTION, String(key)):
		return null
	var value: Variant = config.get_value(SECTION, String(key))
	if typeof(value) not in allowed_types:
		push_warning("SettingsManager: ignoring '%s' with unexpected type" % key)
		return null
	return value
