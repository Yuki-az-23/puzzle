extends Node
## Accessibility settings and keyboard bindings (autoload "SettingsManager").
##
## Accessibility values start from system preferences (web media queries).
## Only settings the player has explicitly changed are written to disk, so
## untouched settings keep following the system preference on later launches.
## Change values through the set_* methods so listeners and the save stay in sync.
##
## Keyboard bindings: `key_bindings` is the live KeyBindings object (spec
## 15.9; src/systems/key_bindings.gd holds the rules). Change it through its
## own methods (rebind, add_key, clear, reset_action, reset_all); this node
## then saves it and emits key_bindings_changed, and GameEvents copies it into
## the InputMap. Only actions that differ from their defaults are stored.
##
## File: user://settings.cfg (ConfigFile), section "accessibility" plus
## section "controls" (action id = [physical keycodes]). It is read
## defensively: a file that cannot be parsed, a value of the wrong type, an
## unknown action or an unusable key logs a warning and falls back to the
## default, never an error. Saves are debounced by half a second and written
## at once when the window closes or loses focus; flush() writes right away.
## At startup a file made under the game's working name is copied in first,
## once (src/systems/legacy_user_data.gd, spec 15.20).
##
## show_all_controls (simpler start): the HUD controls that come by level
## (HudReveal.BY_LEVEL: Rewind, the score, ...) show from level 1; never what
## follows the level's data (Pulse, the countdown). Off by default;
## stored in section "display"; a non-bool in the file reads as off.
##
## auto_pulse_timer (spec 15.14, WCAG 2.2.1): how long the countdown of an
## auto-pulse level runs, one of WaveClock.TIMER_MODES: &"standard" (the
## level's time, the default), &"long" (x2), &"very_long" (x4) or &"off" (no
## auto-pulse: those levels play like any other). Stored in section
## "accessibility" like the other settings.
##
## haptics (spec 15.18): vibration on a phone or a game controller, one of
## HapticsPlan.LEVELS: &"off", &"soft" (the default) or &"strong". Stored in
## section "accessibility" too. It is its own setting: reduced motion does
## not change it.
##
## graphics (look port design section 5): how much of the landing page's look
## the board draws, one of LookLevel.GRAPHICS_LEVELS: &"full" (the default on
## every device) or &"light" (simpler light and grain, for slower devices).
## Stored in section "accessibility". set_graphics(level, by_player): the
## player's choice in Settings, or (by_player false) the one automatic switch
## to Light of src/main/graphics_guard.gd after sustained slow frames; that
## one is stored too, so Settings shows what is drawn. Reduced motion and
## high contrast win over it (LookLevel.effective()).
## graphics_chosen_full_this_launch (never saved) is set when the player
## picks Full: the guard then never switches again in this launch.
##
## Play data (spec 15.21), section "play_data", written only once one of its
## values exists:
##   share_play_data  what the web version sends to the test server, one of
##                    PlayReport.DETAIL_LEVELS: &"off" (the default, nothing
##                    is sent), &"counts" (one anonymous count per level),
##                    &"anonymous" (results only) or &"detailed" (results
##                    and each wave's layout and losses).
##   play_data_asked  true once the player answered the title screen's
##                    question (any answer, Escape included).
##   tester_id        a random UUID v4 that ties a player's attempts together
##                    and nothing else. Made on first need by get_tester_id(),
##                    kept in the file, replaced by renew_tester_id() (Delete
##                    my play data, Reset progress).
##   play_data_terms  the version of the Detailed text the player agreed to
##                    (spec 15.28, 4.4; PlayReport.TERMS_VERSION is the
##                    current one): 0 = none, the default; written only when
##                    above 0. A stored "detailed" with no terms key reads as
##                    1 (the text before 15.28). set_play_data_terms() stores
##                    it; the new keys of an attempt are sent only at
##                    "detailed" with terms >= PlayReport.TERMS_VERSION.
##   play_data_terms_seen  the newest terms version a question was answered
##                    about (0 = none, the default; written only when above
##                    0), so "Keep what I share now" is final: the terms
##                    question is not asked again (PlayDataConsent.mode_to_ask).
##   play_data_age_ok the answer to "Are you 16 or over?" (spec 15.28, 4.4):
##                    AGE_UNKNOWN (-1, the default; no key in the file),
##                    AGE_NO (0) or AGE_YES (1), stored as a bool. Never sent.
##                    set_play_data_age_ok() stores it (an answer can be
##                    given again, "No" then "Yes" too) and emits
##                    setting_changed(&"play_data_age_ok", ok) first; a "No"
##                    while sharing is "anonymous" or "detailed" then moves
##                    sharing to "counts" (PlayTelemetry deletes what was sent,
##                    empties the queue and cuts the link). A stored
##                    "anonymous" / "detailed" with a stored "No" loads as
##                    "counts"; with no answer it loads as it is (the title
##                    asks; PlayTelemetry sends nothing under a number
##                    meanwhile). set_share_play_data() refuses "anonymous"
##                    and "detailed" (with a warning) unless the answer is
##                    AGE_YES; "off" and "counts" never need one. The title's
##                    card and Settings, Progress ask the question first
##                    (PlayDataConsent, accessibility_settings.gd), and they
##                    are the only places that store terms 2 (both show the
##                    new Detailed text).
##   play_data_not_now how many times the title's card was answered "Not
##                    now" (spec 15.37), 0-PLAY_DATA_NOT_NOW_MAX (3; 0 the
##                    default, written only when above 0; a stored value is
##                    clamped, one of another type reads as 0). It is the only
##                    thing "Not now" stores: note_not_now() adds one. At 3 the
##                    title no longer asks (PlayDataConsent.mode_to_ask());
##                    set_play_data_not_now(0) on Reset progress.
## These are not accessibility settings: no system preference sets them.
##
## language (spec 15.22): the game's language, one of I18n.LANGUAGES, stored
## in section "accessibility" like the others once the player picked one.
## Until then it follows the system: the browser's language on the web, the
## OS locale in an exported build (I18n.language_for_locale()); in the editor
## binary (the --script test runs) it stays English, so tests never depend on
## the machine. Every change (and every load) is applied at once with
## I18n.apply(), before setting_changed is emitted.

signal setting_changed(key: StringName, value: Variant)
## The keys of `action` changed (&"" = several actions, e.g. a reset or a
## reload). Emitted after the bindings object itself has changed.
signal key_bindings_changed(action: StringName)

const KeyBindings := preload("res://src/systems/key_bindings.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const HapticsPlan := preload("res://src/systems/haptics_plan.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const LegacyUserData := preload("res://src/systems/legacy_user_data.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const I18n := preload("res://src/systems/i18n.gd")
const WebValue := preload("res://src/systems/web_value.gd")

const SETTINGS_PATH: String = "user://settings.cfg"
const SECTION: String = "accessibility"
const SECTION_CONTROLS: String = "controls"
const SECTION_DISPLAY: String = "display"
const SECTION_PLAY_DATA: String = "play_data"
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
const SETTING_AUTO_PULSE_TIMER: StringName = &"auto_pulse_timer"
const SETTING_HAPTICS: StringName = &"haptics"
const SETTING_GRAPHICS: StringName = &"graphics"
const SETTING_SHOW_ALL_CONTROLS: StringName = &"show_all_controls"
const SETTING_LANGUAGE: StringName = &"language"
const SETTING_SHARE_PLAY_DATA: StringName = &"share_play_data"
const SETTING_PLAY_DATA_ASKED: StringName = &"play_data_asked"
const SETTING_TESTER_ID: StringName = &"tester_id"
const SETTING_PLAY_DATA_TERMS: StringName = &"play_data_terms"
const SETTING_PLAY_DATA_TERMS_SEEN: StringName = &"play_data_terms_seen"
const SETTING_PLAY_DATA_AGE_OK: StringName = &"play_data_age_ok"
const SETTING_PLAY_DATA_NOT_NOW: StringName = &"play_data_not_now"
## The most "Not now" answers counted (see the header).
const PLAY_DATA_NOT_NOW_MAX: int = 3

## play_data_age_ok values (see the header).
const AGE_UNKNOWN: int = -1
const AGE_NO: int = 0
const AGE_YES: int = 1

## Where the settings live. Tests point this at a scratch file before
## load_from_disk(), so the player's file is never read or written by them.
var settings_path: String = SETTINGS_PATH

var high_contrast_mode: bool = false
var font_scale: float = 1.0
var reduced_motion: bool = false
var color_blind_mode: StringName = &"off"
var sr_announcements: bool = true
## Auto-pulse countdown length (see the header); a WaveClock.TIMER_MODES value.
var auto_pulse_timer: StringName = WaveClock.TIMER_STANDARD
## Vibration strength (see the header); a HapticsPlan.LEVELS value.
var haptics: StringName = HapticsPlan.LEVEL_DEFAULT
## Graphics level (see the header); a LookLevel.GRAPHICS_LEVELS value.
var graphics: StringName = LookLevel.GRAPHICS_DEFAULT
## The player picked Full in this launch (see the header). Never saved.
var graphics_chosen_full_this_launch: bool = false
## "Show controls early" (see the header): the by-level controls from level 1.
var show_all_controls: bool = false
## The game's language (see the header); an I18n.LANGUAGES value.
var language: StringName = I18n.ENGLISH

## The player's keyboard bindings. Always the same object; see the header.
var key_bindings: KeyBindings = KeyBindings.new()
## What the web version shares (spec 15.21): one of PlayReport.DETAIL_LEVELS.
var share_play_data: StringName = PlayReport.DETAIL_OFF
## The player answered the play-data question.
var play_data_asked: bool = false
## Read it through get_tester_id(): empty until first needed.
var tester_id: String = ""
## The version of the Detailed text agreed to (0 = none; see the header).
var play_data_terms: int = 0
## The newest terms version a question was answered about (see the header).
var play_data_terms_seen: int = 0
## AGE_UNKNOWN, AGE_NO or AGE_YES (see the header).
var play_data_age_ok: int = AGE_UNKNOWN
## "Not now" answers on the title's card, 0-PLAY_DATA_NOT_NOW_MAX (see the header).
var play_data_not_now: int = 0

## Settings the player has explicitly chosen; only these are persisted.
var _overrides: Dictionary[StringName, bool] = {}
var _save_pending: bool = false
var _save_timer: Timer
## True while load_from_disk() fills the bindings: nothing to save then.
var _loading: bool = false


func _init() -> void:
	key_bindings.changed.connect(_on_key_bindings_changed)


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SEC
	_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS  # save from a pause menu too
	_save_timer.timeout.connect(_save_settings)
	add_child(_save_timer)

	KeyBindings.set_active(key_bindings)
	# Settings made before the game was renamed live in the old user folder.
	LegacyUserData.adopt_at_startup(SETTINGS_PATH.get_file())
	load_from_disk()


func _exit_tree() -> void:
	if KeyBindings.active() == key_bindings:
		KeyBindings.set_active(null)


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


## One of WaveClock.TIMER_MODES; anything else is refused with a warning.
func set_auto_pulse_timer(mode: StringName) -> void:
	if mode not in WaveClock.TIMER_MODES:
		push_warning("SettingsManager: unknown auto-pulse timer '%s'" % mode)
		return
	var changed: bool = auto_pulse_timer != mode
	auto_pulse_timer = mode
	_commit(SETTING_AUTO_PULSE_TIMER, mode, changed)


## One of HapticsPlan.LEVELS; anything else is refused with a warning.
func set_haptics(level: StringName) -> void:
	if level not in HapticsPlan.LEVELS:
		push_warning("SettingsManager: unknown vibration level '%s'" % level)
		return
	var changed: bool = haptics != level
	haptics = level
	_commit(SETTING_HAPTICS, level, changed)


## One of LookLevel.GRAPHICS_LEVELS; anything else is refused with a warning.
## `by_player` false is the automatic switch (see the header): it does not
## count as the player's choice of Full.
func set_graphics(level: StringName, by_player: bool = true) -> void:
	if level not in LookLevel.GRAPHICS_LEVELS:
		push_warning("SettingsManager: unknown graphics level '%s'" % level)
		return
	if by_player and level == LookLevel.FULL:
		graphics_chosen_full_this_launch = true
	var changed: bool = graphics != level
	graphics = level
	_commit(SETTING_GRAPHICS, level, changed)


## "Show controls early" (simpler start): the HUD shows the by-level
## controls from the first level (HudReveal.shown_controls). Stored in section "display".
func set_show_all_controls(on: bool) -> void:
	var changed: bool = show_all_controls != on
	show_all_controls = on
	_commit(SETTING_SHOW_ALL_CONTROLS, on, changed)


## One of I18n.LANGUAGES; anything else is refused with a warning. Applies
## the language (I18n.apply()) before listeners hear of it.
func set_language(code: StringName) -> void:
	if not I18n.is_language(code):
		push_warning("SettingsManager: unknown language '%s'" % code)
		return
	var changed: bool = language != code
	language = code
	I18n.apply(code)
	_commit(SETTING_LANGUAGE, code, changed)


## One of PlayReport.DETAIL_LEVELS; anything else is refused with a warning.
## "anonymous" and "detailed" are refused with a warning too unless the
## 16-and-over answer is "Yes" (spec 15.28, 4.4); "off" and "counts" never
## need an answer.
func set_share_play_data(level: StringName) -> void:
	if level not in PlayReport.DETAIL_LEVELS:
		push_warning("SettingsManager: unknown play data level '%s'" % level)
		return
	if PlayReport.sends_attempts(level) and play_data_age_ok != AGE_YES:
		push_warning("SettingsManager: play data level '%s' needs a yes to the age question" % level)
		return
	var changed: bool = share_play_data != level
	share_play_data = level
	_commit_play_data(SETTING_SHARE_PLAY_DATA, level, changed)


func set_play_data_asked(asked: bool) -> void:
	var changed: bool = play_data_asked != asked
	play_data_asked = asked
	_commit_play_data(SETTING_PLAY_DATA_ASKED, asked, changed)


## Stores the version of the Detailed text the player agreed to (a negative
## value counts as 0).
func set_play_data_terms(version: int) -> void:
	var value: int = maxi(0, version)
	var changed: bool = play_data_terms != value
	play_data_terms = value
	_commit_play_data(SETTING_PLAY_DATA_TERMS, value, changed)


## Stores the newest terms version a question was answered about (a
## negative value counts as 0).
func set_play_data_terms_seen(version: int) -> void:
	var value: int = maxi(0, version)
	var changed: bool = play_data_terms_seen != value
	play_data_terms_seen = value
	_commit_play_data(SETTING_PLAY_DATA_TERMS_SEEN, value, changed)


## Stores the answer to "Are you 16 or over?" (see the header): emits
## setting_changed(&"play_data_age_ok", ok) first, then a "No" moves
## "anonymous" or "detailed" sharing to "counts".
func set_play_data_age_ok(ok: bool) -> void:
	var value: int = AGE_YES if ok else AGE_NO
	var changed: bool = play_data_age_ok != value
	play_data_age_ok = value
	_commit_play_data(SETTING_PLAY_DATA_AGE_OK, ok, changed)
	if not ok and PlayReport.sends_attempts(share_play_data):
		set_share_play_data(PlayReport.DETAIL_COUNTS)


## Stores the "Not now" count, clamped to 0-PLAY_DATA_NOT_NOW_MAX (see the
## header).
func set_play_data_not_now(count: int) -> void:
	var value: int = clampi(count, 0, PLAY_DATA_NOT_NOW_MAX)
	var changed: bool = play_data_not_now != value
	play_data_not_now = value
	_commit_play_data(SETTING_PLAY_DATA_NOT_NOW, value, changed)


## One more "Not now" on the title's card (spec 15.37), saved; nothing else
## is stored.
func note_not_now() -> void:
	set_play_data_not_now(play_data_not_now + 1)


## The tester id, made (and saved) on first need.
func get_tester_id() -> String:
	if not PlayReport.is_uuid(tester_id):
		tester_id = PlayReport.new_uuid()
		_commit_play_data(SETTING_TESTER_ID, tester_id, true)
	return tester_id


## Replaces the tester id with a new random one and returns it.
func renew_tester_id() -> String:
	var old: String = tester_id
	tester_id = PlayReport.new_uuid()
	_commit_play_data(SETTING_TESTER_ID, tester_id, tester_id != old)
	return tester_id


func _commit_play_data(key: StringName, value: Variant, changed: bool) -> void:
	if changed:
		setting_changed.emit(key, value)
		_request_save()


## Writes any pending save immediately.
func flush() -> void:
	if _save_pending:
		_save_settings()


## (Re)reads `settings_path`: every value goes back to its default (or the
## system preference), then the file is applied on top. Called at startup; a
## test calls it again after changing `settings_path`. A pending save is
## dropped, so flush() first when it matters. Emits key_bindings_changed when
## the bindings differ afterwards, but not setting_changed.
func load_from_disk() -> void:
	if _save_timer != null:
		_save_timer.stop()
	_save_pending = false
	_overrides.clear()
	high_contrast_mode = false
	font_scale = 1.0
	reduced_motion = false
	color_blind_mode = &"off"
	sr_announcements = true
	auto_pulse_timer = WaveClock.TIMER_STANDARD
	haptics = HapticsPlan.LEVEL_DEFAULT
	graphics = LookLevel.GRAPHICS_DEFAULT
	show_all_controls = false
	language = I18n.ENGLISH
	share_play_data = PlayReport.DETAIL_OFF
	play_data_asked = false
	tester_id = ""
	play_data_terms = 0
	play_data_terms_seen = 0
	play_data_age_ok = AGE_UNKNOWN
	play_data_not_now = 0
	_detect_system_preferences()
	_load_settings()
	I18n.apply(language)


func _commit(key: StringName, value: Variant, changed: bool) -> void:
	var newly_overridden: bool = not _overrides.has(key)
	_overrides[key] = true
	if changed:
		setting_changed.emit(key, value)
	if changed or newly_overridden:
		_request_save()


func _request_save() -> void:
	_save_pending = true
	# Outside the tree (unit tests) there is no timer: flush() writes.
	if _save_timer != null:
		_save_timer.start()


func _on_key_bindings_changed(action: StringName) -> void:
	if not _loading:
		_request_save()
	key_bindings_changed.emit(action)


func _detect_system_preferences() -> void:
	# The language follows the system only outside the editor binary: the
	# --script test runs use the editor binary and must not depend on the
	# machine's language.
	if OS.has_feature("web"):
		var browser: Variant = JavaScriptBridge.eval("navigator.language || ''")
		language = I18n.language_for_locale(str(browser) if browser != null else "")
	elif not OS.has_feature("editor"):
		language = I18n.language_for_locale(OS.get_locale())
	if not OS.has_feature("web"):
		return
	reduced_motion = _media_query_matches("(prefers-reduced-motion: reduce)")
	high_contrast_mode = _media_query_matches("(prefers-contrast: more)")


func _media_query_matches(query: String) -> bool:
	var result: Variant = JavaScriptBridge.eval("window.matchMedia('%s').matches" % query)
	return WebValue.truthy(result)


func _save_settings() -> void:
	if _save_timer != null:
		_save_timer.stop()
	_save_pending = false

	var values: Dictionary[StringName, Variant] = {
		SETTING_HIGH_CONTRAST: high_contrast_mode,
		SETTING_FONT_SCALE: font_scale,
		SETTING_REDUCED_MOTION: reduced_motion,
		SETTING_COLOR_BLIND_MODE: String(color_blind_mode),
		SETTING_SR_ANNOUNCEMENTS: sr_announcements,
		SETTING_AUTO_PULSE_TIMER: String(auto_pulse_timer),
		SETTING_HAPTICS: String(haptics),
		SETTING_GRAPHICS: String(graphics),
		SETTING_LANGUAGE: String(language),
		SETTING_SHOW_ALL_CONTROLS: show_all_controls,
	}
	var config := ConfigFile.new()
	for key: StringName in _overrides:
		var section: String = SECTION_DISPLAY if key == SETTING_SHOW_ALL_CONTROLS else SECTION
		config.set_value(section, String(key), values[key])
	var bindings: Dictionary = key_bindings.to_data()
	for action: String in bindings:
		config.set_value(SECTION_CONTROLS, action, bindings[action])
	if share_play_data != PlayReport.DETAIL_OFF:
		config.set_value(SECTION_PLAY_DATA, String(SETTING_SHARE_PLAY_DATA), String(share_play_data))
	if play_data_asked:
		config.set_value(SECTION_PLAY_DATA, String(SETTING_PLAY_DATA_ASKED), true)
	if not tester_id.is_empty():
		config.set_value(SECTION_PLAY_DATA, String(SETTING_TESTER_ID), tester_id)
	if play_data_terms > 0:
		config.set_value(SECTION_PLAY_DATA, String(SETTING_PLAY_DATA_TERMS), play_data_terms)
	if play_data_terms_seen > 0:
		config.set_value(SECTION_PLAY_DATA, String(SETTING_PLAY_DATA_TERMS_SEEN), play_data_terms_seen)
	if play_data_age_ok != AGE_UNKNOWN:
		config.set_value(SECTION_PLAY_DATA, String(SETTING_PLAY_DATA_AGE_OK), play_data_age_ok == AGE_YES)
	if play_data_not_now > 0:
		config.set_value(SECTION_PLAY_DATA, String(SETTING_PLAY_DATA_NOT_NOW), play_data_not_now)

	var err: Error = config.save(settings_path)
	if err != OK:
		push_warning("SettingsManager: could not save settings (%s)" % error_string(err))


func _load_settings() -> void:
	var config := ConfigFile.new()
	var err: Error = config.load(settings_path)
	if err != OK:
		# No file, or one that cannot be read: everything keeps its default.
		_load_key_bindings(null)
		if err != ERR_FILE_NOT_FOUND:
			push_warning("SettingsManager: could not read settings (%s), using defaults" % error_string(err))
		return
	_load_key_bindings(config)
	_load_play_data(config)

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

	value = _read(config, SETTING_AUTO_PULSE_TIMER, [TYPE_STRING, TYPE_STRING_NAME])
	if value != null:
		var timer := StringName(value)
		if timer in WaveClock.TIMER_MODES:
			auto_pulse_timer = timer
			_overrides[SETTING_AUTO_PULSE_TIMER] = true
		else:
			push_warning("SettingsManager: ignoring unknown auto-pulse timer '%s'" % timer)

	value = _read(config, SETTING_HAPTICS, [TYPE_STRING, TYPE_STRING_NAME])
	if value != null:
		var level := StringName(value)
		if level in HapticsPlan.LEVELS:
			haptics = level
			_overrides[SETTING_HAPTICS] = true
		else:
			push_warning("SettingsManager: ignoring unknown vibration level '%s'" % level)

	value = _read(config, SETTING_GRAPHICS, [TYPE_STRING, TYPE_STRING_NAME])
	if value != null:
		var look := StringName(value)
		if look in LookLevel.GRAPHICS_LEVELS:
			graphics = look
			_overrides[SETTING_GRAPHICS] = true
		else:
			push_warning("SettingsManager: ignoring unknown graphics level '%s'" % look)

	if config.has_section_key(SECTION_DISPLAY, String(SETTING_SHOW_ALL_CONTROLS)):
		value = config.get_value(SECTION_DISPLAY, String(SETTING_SHOW_ALL_CONTROLS))
		if value is bool:
			show_all_controls = value
			_overrides[SETTING_SHOW_ALL_CONTROLS] = true
		else:
			push_warning("SettingsManager: ignoring 'show_all_controls' with unexpected type")

	value = _read(config, SETTING_LANGUAGE, [TYPE_STRING, TYPE_STRING_NAME])
	if value != null:
		if I18n.is_language(value):
			language = StringName(value)
			_overrides[SETTING_LANGUAGE] = true
		else:
			push_warning("SettingsManager: ignoring unknown language '%s'" % value)


## Reads section "play_data"; a wrong value is ignored with a warning.
func _load_play_data(config: ConfigFile) -> void:
	var share: Variant = _play_value(config, SETTING_SHARE_PLAY_DATA)
	if share != null:
		if PlayReport.is_detail(share):
			share_play_data = StringName(share)
		else:
			push_warning("SettingsManager: ignoring unknown play data level")
	var age: Variant = _play_value(config, SETTING_PLAY_DATA_AGE_OK)
	if age is bool:
		play_data_age_ok = AGE_YES if bool(age) else AGE_NO
	elif age != null:
		push_warning("SettingsManager: ignoring 'play_data_age_ok' with unexpected type")
	# Under 16: never more than level counts (see the header).
	if play_data_age_ok == AGE_NO and PlayReport.sends_attempts(share_play_data):
		share_play_data = PlayReport.DETAIL_COUNTS
	var asked: Variant = _play_value(config, SETTING_PLAY_DATA_ASKED)
	if asked is bool:
		play_data_asked = asked
	elif asked != null:
		push_warning("SettingsManager: ignoring 'play_data_asked' with unexpected type")
	var id: Variant = _play_value(config, SETTING_TESTER_ID)
	if PlayReport.is_uuid(id):
		tester_id = String(id).to_lower()
	elif id != null:
		push_warning("SettingsManager: ignoring a tester id that is not a UUID")
	var terms: Variant = _play_value(config, SETTING_PLAY_DATA_TERMS)
	if (terms is int or terms is float) and is_finite(float(terms)) and float(terms) >= 0.0 \
			and float(terms) == floorf(float(terms)):
		play_data_terms = int(terms)
	else:
		if terms != null:
			push_warning("SettingsManager: ignoring 'play_data_terms' with unexpected value")
		# A Detailed player from before the terms were kept agreed to text 1.
		if share_play_data == PlayReport.DETAIL_DETAILED:
			play_data_terms = 1
	var seen: Variant = _play_value(config, SETTING_PLAY_DATA_TERMS_SEEN)
	if (seen is int or seen is float) and is_finite(float(seen)) and float(seen) >= 0.0 \
			and float(seen) == floorf(float(seen)):
		play_data_terms_seen = int(seen)
	elif seen != null:
		push_warning("SettingsManager: ignoring 'play_data_terms_seen' with unexpected value")
	var not_now: Variant = _play_value(config, SETTING_PLAY_DATA_NOT_NOW)
	if (not_now is int or not_now is float) and is_finite(float(not_now)):
		play_data_not_now = clampi(int(not_now), 0, PLAY_DATA_NOT_NOW_MAX)
	elif not_now != null:
		push_warning("SettingsManager: ignoring 'play_data_not_now' with unexpected value")


## A value of section "play_data", or null when it is not there (a null
## default would make ConfigFile log an error).
func _play_value(config: ConfigFile, key: StringName) -> Variant:
	if not config.has_section_key(SECTION_PLAY_DATA, String(key)):
		return null
	return config.get_value(SECTION_PLAY_DATA, String(key))


## Fills `key_bindings` from the "controls" section (defaults when `config`
## is null or has no such section). Whatever cannot be used is skipped with a
## warning; see KeyBindings.from_data().
func _load_key_bindings(config: ConfigFile) -> void:
	var data: Dictionary = {}
	if config != null and config.has_section(SECTION_CONTROLS):
		for action: String in config.get_section_keys(SECTION_CONTROLS):
			data[action] = config.get_value(SECTION_CONTROLS, action)
	_loading = true
	var warnings: PackedStringArray = key_bindings.from_data(data)
	_loading = false
	for warning: String in warnings:
		push_warning("SettingsManager: key bindings: %s" % warning)


## Returns the stored value, or null when it is missing or has the wrong type.
func _read(config: ConfigFile, key: StringName, allowed_types: Array[int]) -> Variant:
	if not config.has_section_key(SECTION, String(key)):
		return null
	var value: Variant = config.get_value(SECTION, String(key))
	if typeof(value) not in allowed_types:
		push_warning("SettingsManager: ignoring '%s' with unexpected type" % key)
		return null
	return value
