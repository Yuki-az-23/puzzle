extends SceneTree
## Headless smoke test of the application shell: Main, the title screen, the
## level select, the settings screen, the result screen and the announcer.
##
##   godot --headless --path . --script res://tests/ui/test_shell_smoke.gd
##
## It instantiates res://src/main/main.tscn with the real autoloads, walks
## through every screen with GameEvents.navigate, keyboard actions and the
## screens' own buttons, and checks that the expected screen node is there
## each time. Any engine or script error logged on the way fails the run.
## The game board is opened only when its scene AND script exist. The result
## screen's first pass is level 1's real result, opened by the board itself
## (stars by pieces: the stars and the par line, no score or best score).
##
## Exit code = number of failed checks (capped at 100; 99 = the run hung).
##
## Keyboard (spec 15.9) is covered with real key events: W A S D next to the
## arrows on every screen, the Controls section of the settings (rebinding by
## keyboard and by pointer, conflicts, reserved keys, add / clear / reset,
## lockout safety, persistence), the key hints that follow the bindings, and
## typing into the debug console while letters are bound to actions.
##
## The play data question (spec 15.21) is shown with web behaviour forced
## (PlayTelemetry.web_override = 1): it opens over the title with the focus
## on its first button, "Not now", keeps the focus among its four buttons,
## fits 1280x720 and 960x540 at font scales 1.0 and 2.0 in both contrast
## modes, stores the answer; Escape is "Not now" (spec 15.37), which stores
## nothing but its count, and it is not asked again in the same launch.
## Spec 15.28, 4.4: Results only or Detailed asks "Are you 16 or older?" first
## (No is the first button and has the focus, Escape is No; "Yes" stores the
## choice, "No" brings the four back with the two disabled and a line on the
## card that says they are for players aged 16 and over); a stored Results
## only with no age answer opens on the age card, whose "No" moves to Level
## counts only and says that what was sent is being deleted, and when that
## delete cannot reach the server, that it is tried again; a stored Detailed
## under terms 1 gets the age card and then the terms card (Keep is the first
## button and has the focus; Keep is final, Share stores terms 2). The cards
## fit 1280x720 and 960x540 at font scales 1.0 and 2.0, and where the card's
## header says the text fits, it does not scroll. Main's PlayTelemetry has a
## recording platform and a scratch queue meanwhile; two attempts wait in that
## queue and a sign-up token is on the page while the age card of a stored
## Detailed is open: asked to send or to link, the sender does neither, and
## the "Yes" sends both.
##
## Nothing of the player's is changed: SaveManager and SettingsManager are
## pointed at scratch files for the run (so the run starts from the default
## keys and whatever it saves lands in the scratch file), the accessibility
## settings are changed in memory only and are put back at the end, and so
## are the mute and the volumes. The run checks at the end that the player's
## settings file is byte for byte what it was.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const SrAnnouncer := preload("res://src/ui/sr_announcer.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const BOARD_SCRIPT: String = "res://src/main/game_board.gd"
const SCRATCH_SAVE: String = "user://test_shell_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_shell_smoke_settings.cfg"
const WATCHDOG_SEC: float = 180.0


## Counts engine errors (not warnings) logged during the run.
class ErrorCatcher:
	extends Logger
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


## Records the play data requests; nothing is sent.
class TelemetryRecorder:
	extends PlayTelemetry.Platform
	var requests: Array[Array] = []
	## The sign-up token the page holds ("" = none).
	var token: String = ""
	## True: no request can be started (offline), so attempts stay queued.
	var refuse: bool = false

	func send(id: int, method: String, path: String, body: String) -> bool:
		if refuse:
			return false
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return token

	func count(path: String) -> int:
		var total: int = 0
		for request: Array in requests:
			if str(request[2]) == path:
				total += 1
		return total


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null

var _events: Node = null
var _settings: Node = null
var _save: Node = null
var _levels: Node = null
var _audio: Node = null
var _audio_init: Node = null
var _main: Control = null
var _bindings: KeyBindings = null

var _pressed_count: int = 0
var _focus_count: int = 0
var _screens_seen: Array[StringName] = []


func _initialize() -> void:
	# This test taps faster than a person can.
	TapGuard.off = true
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds (a script error stopped it?)" % int(WATCHDOG_SEC))
	_print_errors()
	quit(99)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


## Sends an input action (press and release) through the root viewport, the
## way a key press arrives.
func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## Sends a real key press and release (physical key `keycode`; `unicode` is
## the character it types, 0 for none) through the root viewport.
func _key(keycode: Key, unicode: int = 0) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.unicode = unicode if pressed else 0
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## A left click (press and release) at a point of the screen.
func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await _frames(2)


## True when `key` is one of the keys of the InputMap action.
func _map_has(action: StringName, key: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		var key_event: InputEventKey = event as InputEventKey
		if key_event != null and (key_event.physical_keycode == key or key_event.keycode == key):
			return true
	return false


## The text a controls row shows under the action name.
func _row_keys(action: StringName) -> String:
	var row: Node = _find("KeyRow_%s" % action)
	var label: Label = row.find_child("KeysLabel", true, false) as Label if row != null else null
	return label.text if label != null else "(missing row %s)" % action


## The keycap line of a controls row: {text: what it reads as, tokens: the
## text it was filled from, shown: whether it is on screen}.
func _row_caps(action: StringName) -> Dictionary:
	var row: Node = _find("KeyRow_%s" % action)
	var caps: RichTextLabel = row.find_child("KeyCaps", true, false) as RichTextLabel if row != null else null
	if caps == null:
		return {"text": "(missing)", "tokens": "", "shown": false}
	return {"text": caps.accessibility_name, "tokens": str(caps.get_meta(&"keycap_text", "")) if caps.has_meta(&"keycap_text") else "",
		"shown": caps.is_visible_in_tree() and caps.get_parsed_text().length() > 0}


func _last_announcement() -> String:
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	return str(announcer.get(&"last_announcement")) if announcer != null else ""


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(3)


func _screen_id() -> StringName:
	var id: Variant = _main.get(&"current_screen_id")
	return id if id is StringName else &""


func _screen() -> Node:
	var node: Variant = _main.get(&"current_screen")
	return node if node is Node else null


## The current screen is `id`, is the node `node_name` directly under Main,
## and no other screen node is left behind.
func _check_screen(id: StringName, node_name: String) -> void:
	var node: Node = _main.get_node_or_null(node_name)
	_check(_screen_id() == id, "current screen is '%s' (got '%s')" % [id, _screen_id()])
	_check(node != null and node == _screen(), "Main/%s exists and is the current screen" % node_name)
	var leftovers: PackedStringArray = PackedStringArray()
	for other: String in ["TitleScreen", "LevelSelect", "AccessibilitySettings", "LevelComplete", "GameBoard"]:
		if other != node_name and _main.get_node_or_null(other) != null:
			leftovers.append(other)
	for child: Node in _main.get_children():
		if String(child.name).begins_with("Outgoing"):
			leftovers.append(String(child.name))
	_check(leftovers.is_empty(), "no other screen is left in the tree %s" % str(leftovers))


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _focus_name() -> String:
	var owner: Control = root.gui_get_focus_owner()
	return String(owner.name) if owner != null else "(none)"


## The title screen's key hint as screen readers hear it (the plain
## sentence is the accessibility_name of its keycap label).
func _caps_hint_text() -> String:
	var caps: RichTextLabel = _find("KeyHintCaps") as RichTextLabel
	return caps.accessibility_name if caps != null else "(missing KeyHintCaps)"


func _label_text(node_name: String) -> String:
	var label: Label = _find(node_name) as Label
	return label.text if label != null else "(missing %s)" % node_name


## Changes an accessibility setting in memory and tells the listeners, without
## scheduling a save of the player's settings file.
func _set_setting(property: StringName, key: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal(&"setting_changed", key, value)


func _print_errors() -> void:
	if _catcher == null:
		return
	for message: String in _catcher.messages:
		print("        error: %s" % message)


func _run() -> void:
	print("")
	print("=== shell smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)

	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_audio = root.get_node_or_null("AudioManager")
	_audio_init = root.get_node_or_null("AudioInit")
	for pair: Array in [["GameEvents", _events], ["SettingsManager", _settings], ["SaveManager", _save], ["LevelManager", _levels], ["AudioManager", _audio], ["AudioInit", _audio_init]]:
		_check(pair[1] != null, "autoload %s is in the tree" % str(pair[0]))
	if _failures > 0:
		quit(_failures)
		return

	# --- keep the player's data out of it ---------------------------------
	var real_save_path: String = _save.get(&"save_path")
	var real_unlock_all: bool = _save.get(&"unlock_all")
	var real_muted: bool = _audio_init.get(&"user_muted")
	var real_sfx: float = _audio.call(&"get_sfx_volume")
	var real_music: float = _audio.call(&"get_music_volume")
	var real_settings: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode", &"sr_announcements"]:
		real_settings[property] = _settings.get(property)
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(SCRATCH_SAVE)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", false)
	# The settings file too: the run starts from the default keys, and what
	# the Controls tests save goes to the scratch file.
	var real_settings_path: String = _settings.get(&"settings_path")
	var real_settings_exists: bool = FileAccess.file_exists(real_settings_path)
	var real_settings_text: String = FileAccess.get_file_as_string(real_settings_path) if real_settings_exists else ""
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_bindings = _settings.get(&"key_bindings") as KeyBindings
	_check(_bindings != null and _bindings.is_all_default(), "the run starts from the default keys")
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"reduced_motion", false)
	_settings.set(&"color_blind_mode", &"off")
	_settings.set(&"sr_announcements", true)
	_audio_init.set(&"user_muted", false)

	_events.connect(&"ui_pressed", func() -> void: _pressed_count += 1)
	_events.connect(&"ui_focus_moved", func() -> void: _focus_count += 1)

	# -- --captions: the caption passes alone.
	var all_passes: bool = not OS.get_cmdline_user_args().has("--captions") and not OS.get_cmdline_user_args().has("--settings-captions")
	await _test_startup()
	if all_passes:
		await _test_title()
		await _test_level_select()
		await _test_settings()
		await _test_controls()
		await _test_key_hints()
		await _test_text_entry()
		await _test_level_complete()
		await _test_what_went_wrong()
		await _test_fallbacks()
		await _test_announcer()
	var only_settings: bool = OS.get_cmdline_user_args().has("--settings-captions")
	if not only_settings:
		await _test_caption_place()
		await _test_caption_wings()
		await _test_caption_wings_large()
		await _test_caption_cut_again()
		await _test_caption_menus()
		await _test_caption_settings_sideways()
		await _test_caption_newer_value()
		await _test_caption_press()
		await _test_caption_levels()
		await _test_caption_overtaken()
		await _test_caption_turned()
		await _test_caption_many_presses()
		await _test_caption_language()
	if only_settings or not OS.get_cmdline_user_args().has("--captions"):
		await _test_caption_settings_everywhere()
		await _test_caption_stacked()
		await _test_caption_off_the_banner()
	if all_passes:
		await _test_consent()
		await _test_game_board()

	# --- tidy up -------------------------------------------------------------
	_section("teardown")
	_main.queue_free()
	await _frames(2)
	_audio_init.set(&"user_muted", real_muted)
	_audio.call(&"set_sfx_volume", real_sfx)
	_audio.call(&"set_music_volume", real_music)
	for property: StringName in real_settings:
		_settings.set(property, real_settings[property])
	_save.set(&"unlock_all", real_unlock_all)
	# Write what is pending to the scratch file, so no save timer is left
	# running when the real path is back.
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(SCRATCH_SAVE)
	# The same for the settings: pending writes go to the scratch file, then
	# the player's own file is read again.
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	var settings_text_now: String = FileAccess.get_file_as_string(real_settings_path) if FileAccess.file_exists(real_settings_path) else ""
	_check(FileAccess.file_exists(real_settings_path) == real_settings_exists and settings_text_now == real_settings_text, "the player's settings file is untouched")

	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	_print_errors()
	OS.remove_logger(_catcher)

	print("")
	print("screens shown: %s" % str(_screens_seen))
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 100))


func _test_startup() -> void:
	_section("startup")
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_check(packed != null, "main.tscn loads")
	if packed == null:
		return
	_main = packed.instantiate() as Control
	_check(_main != null and String(_main.name) == "Main", "the root node is the Control 'Main'")
	root.add_child(_main)
	_main.connect(&"screen_changed", func(screen: StringName) -> void: _screens_seen.append(screen))
	_screens_seen.append(_screen_id())
	await _frames(3)

	_check_screen(&"title", "TitleScreen")
	var background: ColorRect = _main.get_node_or_null("Background") as ColorRect
	_check(background != null and background.color.is_equal_approx(UiStyle.color_for(&"bg.base", false)), "the background is the bg.base token (#05060a)")
	_check(_main.get_node_or_null("SRAnnouncer") != null, "the screen-reader announcer is a child of Main")
	_check(is_equal_approx(_main.size.x, root.get_visible_rect().size.x), "Main fills the viewport")
	var has_overlay_scene: bool = ResourceLoader.exists("res://src/debug/debug_overlay.tscn")
	var overlay: Variant = _main.get(&"debug_overlay")
	if has_overlay_scene and OS.is_debug_build():
		_check(overlay != null, "the debug overlay is instanced (its scene exists)")
	else:
		_check(overlay == null, "no debug overlay without its scene")


## The title button under Play: Levels once there is a star, else Settings
## (spec "simpler start").
func _below_play() -> String:
	var levels: Control = _find("LevelSelectButton") as Control
	return "LevelSelectButton" if levels != null and levels.visible else "SettingsButton"


func _test_title() -> void:
	_section("title screen")
	_check(_label_text("Title") == "Equilibrium", "the game name is shown")
	_check(_label_text("Subtitle") == "Quantum Equilibrium State of Notion", "the subtitle is shown under it")
	_check(not _label_text("Pitch").is_empty(), "a pitch line is shown")
	_check(_focus_name() == "PlayButton", "initial focus is on Play (got %s)" % _focus_name())
	for button_name: String in ["PlayButton", "LevelSelectButton", "SettingsButton", "QuitButton"]:
		var button: Button = _find(button_name) as Button
		_check(button != null, "%s exists" % button_name)
		if button == null:
			continue
		_check(not button.accessibility_name.is_empty(), "%s has an accessibility name" % button_name)
		if button.visible:
			_check(button.get_combined_minimum_size().y >= 44.0, "%s is at least 44 px tall" % button_name)
	var quit_button: Button = _find("QuitButton") as Button
	if quit_button != null:
		var desktop: bool = not OS.has_feature("web") and not OS.has_feature("mobile")
		_check(quit_button.visible == desktop, "Quit is shown on desktop builds only")
	var note: Control = _find("BrowserNote") as Control
	_check(note != null and not note.visible, "the browser note is hidden outside Safari")
	var title_screen: Node = _screen()
	_check(title_screen.call(&"browser_note", "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15") != "", "Safari gets the browser note")
	_check(title_screen.call(&"browser_note", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36") == "", "Chrome gets no browser note")
	title_screen.call(&"show_browser_note", "test note")
	_check(note != null and note.visible, "the browser note can be shown")
	title_screen.call(&"show_browser_note", "")

	_check(_find("Scroll") is ScrollContainer and (_find("Scroll") as Control).is_ancestor_of(_find("PlayButton")), "the menu scrolls when it does not fit (large text)")
	var stage_view: Control = title_screen.call(&"stage_view") as Control
	_check(bool(title_screen.call(&"stage_running")) and stage_view.is_processing(), "the stage plays: its view processes")
	_set_setting(&"reduced_motion", &"reduced_motion", true)
	_check(not bool(title_screen.call(&"stage_running")), "the stage stands still with reduced motion")
	await _frames(2)
	stage_view.set(&"self_clocked", false)
	stage_view.set_process(false)
	for i: int in 180:
		stage_view.call(&"step", 1.0 / 60.0)
	stage_view.set(&"self_clocked", true)
	stage_view.call(&"step", 0.0)
	_check(bool(stage_view.call(&"settled")) and not stage_view.is_processing(), "with reduced motion the stage view settles and stops processing")
	_set_setting(&"reduced_motion", &"reduced_motion", false)
	await _frames(2)
	_check(stage_view.is_processing(), "motion on again: the stage view processes")

	# The hint names the current keys, and W A S D move like the arrows.
	_check(_caps_hint_text() == "Move with the arrow keys, W A S D or Tab. Select with Enter or Space.", "the key hint names the keys (%s)" % _caps_hint_text())
	# A fresh save: no Levels button (spec "simpler start"), so the icon
	# row starts with Settings.
	_check(not (_find("LevelSelectButton") as Control).visible, "a fresh save shows no Levels button")
	await _key(KEY_S)
	_check(_focus_name() == _below_play(), "S moves focus down (got %s)" % _focus_name())
	await _key(KEY_W)
	_check(_focus_name() == "PlayButton", "W moves focus up (got %s)" % _focus_name())
	await _key(KEY_DOWN)
	await _key(KEY_UP)
	_check(_focus_name() == "PlayButton", "the arrow keys still move (got %s)" % _focus_name())

	# Keyboard only: Down moves to Settings (the first of the icon row on a
	# fresh save), Enter opens it; the level select is then opened directly.
	var focus_before: int = _focus_count
	var pressed_before: int = _pressed_count
	await _tap(&"ui_down")
	_check(_focus_name() == "SettingsButton", "Down moves focus to Settings (got %s)" % _focus_name())
	_check(_focus_count == focus_before + 1, "moving focus emits GameEvents.ui_focus_moved")
	await _tap(&"ui_accept")
	_check(_pressed_count == pressed_before + 1, "activating a button emits GameEvents.ui_pressed")
	_check_screen(&"settings", "AccessibilitySettings")
	await _navigate(&"level_select", {})
	_check_screen(&"level_select", "LevelSelect")


func _test_level_select() -> void:
	_section("level select")
	var count: int = _levels.call(&"get_level_count")
	_check(count == 64, "64 levels")
	var world_titles: int = 0
	for world: int in range(1, 6):
		var section: Node = _find("World_%d" % world)
		if section == null:
			continue
		var title: Label = section.find_child("WorldTitle", true, false) as Label
		var world_name: String = _levels.call(&"world_name", world)
		if title != null and title.text.contains(world_name):
			world_titles += 1
	_check(world_titles == 5, "five worlds with their names (%d)" % world_titles)

	var cards: int = 0
	var states_ok: bool = true
	for n: int in range(1, count + 1):
		var card: Button = _find("Level_%02d" % n) as Button
		if card == null:
			continue
		cards += 1
		var exists: bool = _levels.call(&"has_level", n)
		var unlocked: bool = _save.call(&"is_unlocked", n)
		var spoken: String = card.accessibility_name.to_lower()
		var expected: String = "coming soon" if not exists else ("locked" if not unlocked else "level %d," % n)
		if not spoken.contains(expected) or card.get_combined_minimum_size().y < 44.0:
			states_ok = false
			print("        level %d: '%s' should contain '%s'" % [n, card.accessibility_name, expected])
	_check(cards == count, "one card per level (%d)" % cards)
	_check(states_ok, "every card states open / locked / coming soon correctly")
	_check(_label_text("TotalStars") == "0 of 192 stars", "total stars on a fresh save (got '%s')" % _label_text("TotalStars"))
	_check(_focus_name() == "Level_01", "initial focus is on the highest open level (got %s)" % _focus_name())

	# A level that cannot be opened stays on the level select.
	var blocked: int = 0
	for n: int in range(2, count + 1):
		var exists: bool = _levels.call(&"has_level", n)
		var unlocked: bool = _save.call(&"is_unlocked", n)
		if not exists or not unlocked:
			blocked = n
			break
	if blocked > 0:
		var card: Button = _find("Level_%02d" % blocked) as Button
		card.emit_signal(&"pressed")
		await _frames(2)
		_check(_screen_id() == &"level_select", "pressing level %d (not available) does not open it" % blocked)
		_check(_label_text("DetailLabel").contains("Level %d" % blocked), "it explains why instead")

	# Progress shows up live.
	# Level 1's best play scores 230 (3 stars from 210).
	_save.call(&"record_result", 1, 230, 3)
	await _frames(2)
	_check(_label_text("TotalStars") == "3 of 192 stars", "total stars follow SaveManager (got '%s')" % _label_text("TotalStars"))
	var first: Button = _find("Level_01") as Button
	_check(first != null and first.accessibility_name.contains("3 stars"), "level 1 shows 3 stars")
	# Level 1 counts pieces (Task 5.3): its card shows stars only, no score.
	var first_best: Label = first.find_child("Best", true, false) as Label if first != null else null
	_check(first != null and not first.accessibility_description.contains("230") and first.accessibility_description == "Press to play.",
		"level 1 (stars by pieces) does not say its best score ('%s')" % (first.accessibility_description if first != null else ""))
	_check(first_best != null and first_best.text == "", "level 1's card has no Best line")

	# Large text: the cards stack their lines and grow instead of clipping.
	var height_before: float = first.custom_minimum_size.y
	_set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(2)
	_check(first.custom_minimum_size.y > height_before * 1.5, "cards grow with the font scale (%d -> %d px)" % [int(height_before), int(first.custom_minimum_size.y)])
	_set_setting(&"font_scale", &"font_scale", 1.0)
	await _frames(2)
	_check(is_equal_approx(first.custom_minimum_size.y, height_before), "and shrink back")
	_set_setting(&"high_contrast_mode", &"high_contrast", true)
	var dimmed: Control = (_find("Level_25") as Button).get_node("Content") as Control
	_check(is_equal_approx(dimmed.modulate.a, 1.0), "unavailable levels are not dimmed in high contrast")
	_set_setting(&"high_contrast_mode", &"high_contrast", false)
	# A locked card says so with its plate, lock and words, never with a
	# translucent modulate: its text keeps full contrast (WCAG 1.4.3).
	_check(is_equal_approx(dimmed.modulate.a, 1.0), "nor otherwise: locked text keeps its contrast")

	# W A S D follow the grid like the arrows.
	await _key(KEY_D)
	_check(_focus_name() == "Level_02", "D moves to level 2 (got %s)" % _focus_name())
	await _key(KEY_S)
	_check(_focus_name() == "Level_07", "S moves to level 7 (got %s)" % _focus_name())
	await _key(KEY_W)
	await _key(KEY_A)
	_check(_focus_name() == "Level_01", "W and A move back to level 1 (got %s)" % _focus_name())

	# Arrow keys follow the grid; Up from the first row reaches Back.
	await _tap(&"ui_right")
	_check(_focus_name() == "Level_02", "Right moves to level 2 (got %s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "Level_07", "Down moves to level 7 (got %s)" % _focus_name())
	await _tap(&"ui_up")
	await _tap(&"ui_up")
	_check(_focus_name() == "BackButton", "Up from the first world reaches Back (got %s)" % _focus_name())

	await _tap(&"ui_cancel")
	_check_screen(&"title", "TitleScreen")
	var play: Button = _find("PlayButton") as Button
	_check(play != null and play.text == "Play", "Play always reads Play (got '%s')" % (play.text if play != null else ""))
	var subline: String = String(_screen().call(&"play_subline"))
	_check(subline.begins_with("Level ") and subline.contains(" · "), "its subline names the level it starts (got '%s')" % subline)


func _test_settings() -> void:
	_section("settings")
	await _navigate(&"settings", {"return_to": &"level_select", "return_params": {"level_number": 1}})
	_check_screen(&"settings", "AccessibilitySettings")
	_check(_focus_name() == "HighContrastToggle", "initial focus is on the first setting (got %s)" % _focus_name())

	var names: PackedStringArray = PackedStringArray([
		"BackButton", "HighContrastToggle", "FontScaleSlider", "ReducedMotionToggle", "ColorBlindOption",
		"ScreenReaderToggle", "AnnouncementTextToggle", "MuteToggle", "SfxVolumeSlider", "MusicVolumeSlider",
		"ResetControlsButton", "ResetButton",
	])
	var all_ok: bool = true
	for control_name: String in names:
		var control: Control = _find(control_name) as Control
		if control == null:
			all_ok = false
			print("        missing %s" % control_name)
			continue
		if control.accessibility_name.is_empty() or control.accessibility_description.is_empty():
			all_ok = false
			print("        %s has no accessibility name or description" % control_name)
		if control.get_combined_minimum_size().y < 44.0:
			all_ok = false
			print("        %s is lower than 44 px" % control_name)
		if control.focus_mode != Control.FOCUS_ALL:
			all_ok = false
			print("        %s cannot take keyboard focus" % control_name)
	_check(all_ok, "all %d controls exist, are focusable, >= 44 px and described" % names.size())

	var font_slider: HSlider = _find("FontScaleSlider") as HSlider
	_check(font_slider != null and is_equal_approx(font_slider.min_value, 0.8) and is_equal_approx(font_slider.max_value, 2.0), "font scale runs from 0.8 to 2.0")
	var option: OptionButton = _find("ColorBlindOption") as OptionButton
	var labels: PackedStringArray = PackedStringArray()
	if option != null:
		for i: int in option.item_count:
			labels.append(option.get_item_text(i))
	_check(labels == PackedStringArray(["Off", "Deuteranopia", "Protanopia", "Tritanopia"]), "colour-blind modes %s" % str(labels))

	# Keyboard: Down walks the list, Left/Right change a slider.
	await _tap(&"ui_down")
	_check(_focus_name() == "FontScaleSlider", "Down moves to the font scale (got %s)" % _focus_name())
	await _tap(&"ui_up")
	await _tap(&"ui_up")
	_check(_focus_name() == "DisplayTab", "Up from the first setting reaches its tab (got %s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "BackButton", "Up from the tab bar reaches Back (got %s)" % _focus_name())
	await _tap(&"ui_down")
	await _tap(&"ui_down")

	# Settings changed elsewhere show up live (and restyle the shell).
	var title: Label = _find("Title") as Label
	var background: ColorRect = _main.get_node_or_null("Background") as ColorRect
	_set_setting(&"high_contrast_mode", &"high_contrast", true)
	await _frames(1)
	var hc_toggle: CheckButton = _find("HighContrastToggle") as CheckButton
	_check(hc_toggle != null and hc_toggle.button_pressed and hc_toggle.text == "On", "the high contrast toggle follows the setting")
	_check(background.color.is_equal_approx(Color("1a1a1a")), "high contrast changes the background to #1a1a1a")
	_check(title.get_theme_color(&"font_color").is_equal_approx(Color.WHITE), "high contrast makes the text white")
	_set_setting(&"high_contrast_mode", &"high_contrast", false)
	_check(background.color.is_equal_approx(UiStyle.color_for(&"bg.base", false)), "and back to bg.base (#05060a)")

	var size_before: int = title.get_theme_font_size(&"font_size")
	_set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(2)
	_check(title.get_theme_font_size(&"font_size") == size_before * 2, "font scale 2.0 doubles the text size (%d -> %d)" % [size_before, title.get_theme_font_size(&"font_size")])
	_check(_label_text("FontScaleValue") == "200%", "the font scale value reads 200%% (got '%s')" % _label_text("FontScaleValue"))
	_check(font_slider != null and is_equal_approx(font_slider.value, 2.0), "the slider follows the setting")
	_set_setting(&"font_scale", &"font_scale", 1.0)

	_set_setting(&"color_blind_mode", &"color_blind_mode", &"protanopia")
	_check(option != null and option.selected == 2, "the colour-blind option follows the setting")
	_set_setting(&"color_blind_mode", &"color_blind_mode", &"off")

	# Audio, through the controls.
	var mute: CheckButton = _find("MuteToggle") as CheckButton
	mute.button_pressed = true
	_check(_audio_init.get(&"user_muted") == true, "the mute toggle sets AudioInit.user_muted")
	_check(_save.call(&"get_value", "audio", "muted", null) == true, "mute is stored in SaveManager audio/muted")
	_check(AudioServer.is_bus_mute(0), "the Master bus is muted")
	mute.button_pressed = false
	_check(_audio_init.get(&"user_muted") == false and _save.call(&"get_value", "audio", "muted", null) == false, "and unmuted again")

	var sfx: HSlider = _find("SfxVolumeSlider") as HSlider
	sfx.value = 40.0
	var sfx_now: float = _audio.call(&"get_sfx_volume")
	var sfx_saved: Variant = _save.call(&"get_value", "audio", "sfx_volume", null)
	_check(is_equal_approx(sfx_now, 0.4), "the SFX slider sets AudioManager's volume (%.2f)" % sfx_now)
	_check(sfx_saved is float and is_equal_approx(float(sfx_saved), 0.4), "SFX volume is stored in SaveManager audio/sfx_volume")
	_check(_label_text("SfxVolumeValue") == "40%", "the SFX value reads 40%")
	var music: HSlider = _find("MusicVolumeSlider") as HSlider
	music.value = 15.0
	var music_now: float = _audio.call(&"get_music_volume")
	var music_saved: Variant = _save.call(&"get_value", "audio", "music_volume", null)
	_check(is_equal_approx(music_now, 0.15), "the music slider sets AudioManager's volume (%.2f)" % music_now)
	_check(music_saved is float and is_equal_approx(float(music_saved), 0.15), "music volume is stored in SaveManager audio/music_volume")

	# The announcement text toggle drives the announcer's toast.
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var toast: CheckButton = _find("AnnouncementTextToggle") as CheckButton
	toast.button_pressed = true
	await _frames(3)
	_check(announcer.get(&"toast_enabled") == true and announcer.call(&"is_toast_visible") == true, "the toast toggle shows announcements on screen")
	toast.button_pressed = false
	_check(announcer.get(&"toast_enabled") == false and announcer.call(&"is_toast_visible") == false, "and hides them again")

	# Reset progress asks first; Escape answers "no".
	var reset: Button = _find("ResetButton") as Button
	var confirm_panel: Control = _find("ResetConfirm") as Control
	_check(confirm_panel != null and not confirm_panel.visible, "no confirmation is open at first")
	reset.emit_signal(&"pressed")
	await _frames(2)
	_check(confirm_panel.visible, "Reset progress opens a confirmation")
	_check(_focus_name() == "CancelResetButton", "Cancel has the focus (got %s)" % _focus_name())
	_check(_label_text("ConfirmLabel").contains("3 stars"), "the question says what will be lost")
	await _tap(&"ui_cancel")
	_check(not confirm_panel.visible and _screen_id() == &"settings", "Escape closes the confirmation and stays on the settings")
	_check(_save.call(&"total_stars") == 3, "progress is untouched after cancelling")
	reset.emit_signal(&"pressed")
	await _frames(2)
	await _tap(&"ui_right")
	_check(_focus_name() == "ConfirmResetButton", "Right moves to the confirm button (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(_save.call(&"total_stars") == 0 and _save.call(&"get_best_score", 1) == 0, "confirming erases the progress")
	_check(_save.call(&"get_value", "audio", "sfx_volume", null) != null, "other saved values are kept")
	_check(not confirm_panel.visible and _focus_name() == "ResetButton", "the confirmation closes and focus returns (got %s)" % _focus_name())
	_check(_label_text("StatusLabel").begins_with("Progress reset"), "the status line confirms the reset")

	# Back returns to where the settings were opened from, with its params.
	await _tap(&"ui_cancel")
	_check_screen(&"level_select", "LevelSelect")
	var params: Variant = _main.get(&"current_params")
	_check(params is Dictionary and (params as Dictionary).get("level_number", 0) == 1, "return_params are passed on (%s)" % str(params))

	# Without params Back leads to the title screen.
	await _navigate(&"settings", {})
	_check_screen(&"settings", "AccessibilitySettings")
	var back: Button = _find("BackButton") as Button
	back.emit_signal(&"pressed")
	await _frames(3)
	_check_screen(&"title", "TitleScreen")

	# What the settings stored is applied again at startup.
	_save.call(&"set_value", "audio", "muted", true)
	_save.call(&"set_value", "audio", "sfx_volume", 0.25)
	_main.call(&"_restore_audio_settings")
	var restored_sfx: float = _audio.call(&"get_sfx_volume")
	_check(_audio_init.get(&"user_muted") == true and is_equal_approx(restored_sfx, 0.25), "Main restores mute and volume from SaveManager")
	_audio_init.set(&"user_muted", false)
	_save.call(&"set_value", "audio", "muted", false)


## The Controls section of the settings screen (spec 15.9), by keyboard and
## by pointer.
func _test_controls() -> void:
	_section("settings: controls")
	await _navigate(&"settings", {})
	_check_screen(&"settings", "AccessibilitySettings")
	var screen: Node = _screen()
	_check(_find("ControlsSection") != null and _find("ControlsHelp") != null, "the Controls section and its explanation exist")
	# Settings has one tab per category: show the Controls tab.
	screen.call(&"select_tab", &"controls")
	await _frames(2)

	var actions: Array[StringName] = KeyBindings.action_ids()
	var rows_ok: bool = true
	for action: StringName in actions:
		var row: Control = _find("KeyRow_%s" % action) as Control
		if row == null:
			rows_ok = false
			print("        missing the row of %s" % action)
			continue
		var title: Label = row.find_child("RowTitle", true, false) as Label
		if title == null or title.text != KeyBindings.action_name(action):
			rows_ok = false
			print("        the row of %s is not titled '%s'" % [action, KeyBindings.action_name(action)])
		for prefix: String in ["Change_", "Add_", "Clear_", "Reset_"]:
			var button: Button = _find(prefix + action) as Button
			if button == null:
				rows_ok = false
				print("        missing %s%s" % [prefix, action])
				continue
			if button.focus_mode != Control.FOCUS_ALL or button.get_combined_minimum_size().y < 44.0:
				rows_ok = false
				print("        %s is not focusable or lower than 44 px" % button.name)
			if button.accessibility_name.is_empty() or button.accessibility_description.is_empty() or not button.accessibility_name.contains(KeyBindings.action_spoken_name(action)) or button.accessibility_name.contains("["):
				rows_ok = false
				print("        %s is not described for screen readers" % button.name)
	_check(rows_ok, "one row per action (%d), each with Change, Add, Clear, Reset: focusable, >= 44 px, named and described" % actions.size())
	_check(_row_keys(&"ui_up") == "Up arrow (always) or W", "Move up shows its fixed key and W (%s)" % _row_keys(&"ui_up"))
	_check(_row_keys(&"ui_accept") == "Enter or Space (always)", "Confirm shows its fixed keys (%s)" % _row_keys(&"ui_accept"))
	_check(_row_keys(&"remove_operator") == "X, Delete or Backspace", "Remove piece shows three keys (%s)" % _row_keys(&"remove_operator"))
	var up_caps: Dictionary = _row_caps(&"ui_up")
	var keys_label: Control = _find("KeyRow_ui_up").find_child("KeysLabel", true, false) as Control
	_check(up_caps["shown"] == true and up_caps["tokens"] == "{cap:Up arrow} (always) or {cap:W}" and up_caps["text"] == _row_keys(&"ui_up") and not keys_label.visible,
		"a controls row draws its keys as keycaps and reads them as text (%s / %s)" % [up_caps["tokens"], up_caps["text"]])
	var remove_caps: Dictionary = _row_caps(&"remove_operator")
	_check(remove_caps["tokens"] == "{cap:X}, {cap:Delete} or {cap:Backspace}" and remove_caps["text"] == _row_keys(&"remove_operator"), "each key of a row is its own keycap (%s)" % remove_caps["tokens"])
	_check(_label_text("KeyHint").contains("Up arrow and Down arrow (or W and S) move between settings") and _label_text("KeyHint").contains("Escape goes back"), "the key hint names the current keys (%s)" % _label_text("KeyHint"))
	var hint_caps: RichTextLabel = _find("KeyHintCaps") as RichTextLabel
	var hint_tokens: String = str(hint_caps.get_meta(&"keycap_text", "")) if hint_caps != null else ""
	_check(hint_caps != null and hint_caps.is_visible_in_tree() and not (_find("KeyHint") as Control).visible
		and hint_tokens.begins_with("{cap:Up arrow} and {cap:Down arrow} (or {cap:W} and {cap:S}) move between settings")
		and hint_caps.accessibility_name == _label_text("KeyHint"),
		"the key hint draws its keys as keycaps and reads as the same text (%s)" % hint_tokens)
	var view_width: float = root.get_visible_rect().size.x
	var widest: Control = _find("KeyRow_remove_operator") as Control
	_check(widest.get_global_rect().end.x <= view_width and widest.get_global_rect().position.x >= 0.0, "a controls row fits the screen")

	# --- keyboard only: Enter on Change, then the new key ---------------------
	var change: Button = _find("Change_rotate_operator") as Button
	change.grab_focus()
	await _frames(2)
	_check(change.accessibility_name == "Rotate piece: R. Change key", "the Change button reads '%s'" % change.accessibility_name)
	await _tap(&"ui_accept")
	_check(screen.call(&"is_capturing_key") == true and screen.call(&"capture_action") == &"rotate_operator", "Enter on Change waits for a key")
	_check(_last_announcement() == "Press a key for Rotate piece. Escape cancels.", "it is announced (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "Press a key now. Escape cancels.", "the row says it is waiting (%s)" % _row_keys(&"rotate_operator"))
	_check(_row_caps(&"rotate_operator")["text"] == "Press a key now. Escape cancels.", "the keycap line says it is waiting (%s)" % _row_caps(&"rotate_operator")["tokens"])
	await _key(KEY_Q)
	_check(screen.call(&"is_capturing_key") == false and _bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q], "pressing Q binds it")
	_check(_map_has(&"rotate_operator", KEY_Q) and not _map_has(&"rotate_operator", KEY_R), "the InputMap follows at once")
	_check(_last_announcement() == "Rotate piece is now Q." and _label_text("StatusLabel") == "Rotate piece is now Q.", "it is announced and shown (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "Q" and change.accessibility_name == "Rotate piece: Q. Change key", "the row shows the new key")
	_check(_row_caps(&"rotate_operator")["tokens"] == "{cap:Q}", "the row's keycap shows the new key (%s)" % _row_caps(&"rotate_operator")["tokens"])
	_check(_focus_name() == "Change_rotate_operator" and _screen_id() == &"settings", "focus stays where it was (%s)" % _focus_name())
	_settings.call(&"flush")
	var stored: ConfigFile = ConfigFile.new()
	stored.load(SCRATCH_SETTINGS)
	_check(stored.get_value("controls", "rotate_operator", null) == [KEY_Q], "the binding is saved in the settings file, section 'controls'")

	# --- refused keys keep the capture open; Escape cancels it ----------------
	await _tap(&"ui_accept")
	await _key(KEY_P)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel") == "P is already used by Start pulse. Rotate piece is unchanged. Press another key, or Escape to cancel.", "a key of another action is refused and named (%s)" % _label_text("StatusLabel"))
	_check(_last_announcement() == _label_text("StatusLabel"), "the refusal is announced")
	await _key(KEY_UP)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel").begins_with("Up arrow always works as Move up"), "an arrow key is reserved (%s)" % _label_text("StatusLabel"))
	await _key(KEY_ENTER)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel").begins_with("Enter always works as Confirm"), "Enter is reserved (%s)" % _label_text("StatusLabel"))
	await _key(KEY_TAB)
	_check(screen.call(&"is_capturing_key") == true and _focus_name() == "Change_rotate_operator" and _label_text("StatusLabel").begins_with("Tab is reserved"), "Tab is reserved and does not move the focus (%s)" % _label_text("StatusLabel"))
	await _key(KEY_SHIFT)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel").begins_with("Shift cannot be used on its own"), "a modifier alone is refused (%s)" % _label_text("StatusLabel"))
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q] and _bindings.custom_keys(KeyBindings.PULSE) == [KEY_P], "nothing changed meanwhile")
	await _key(KEY_ESCAPE)
	_check(screen.call(&"is_capturing_key") == false and _screen_id() == &"settings", "Escape cancels the capture and stays on the settings")
	_check(_last_announcement() == "Cancelled. Rotate piece is still Q.", "the cancel is announced (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "Q", "the row shows the key again")

	# --- Right reaches Add, Clear and Reset ------------------------------------
	await _tap(&"ui_right")
	_check(_focus_name() == "Add_rotate_operator", "Right moves to Add (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(screen.call(&"is_capturing_key") == true and _last_announcement() == "Press a key to add for Rotate piece. Escape cancels.", "Add waits for a key (%s)" % _last_announcement())
	await _key(KEY_E)
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q, KEY_E] and _last_announcement() == "Rotate piece is now Q or E.", "a second key is added (%s)" % _last_announcement())
	_check(_map_has(&"rotate_operator", KEY_Q) and _map_has(&"rotate_operator", KEY_E), "both keys are in the InputMap")
	await _tap(&"ui_accept")
	await _key(KEY_E)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel").begins_with("E is already a key for Rotate piece."), "the same key twice is refused (%s)" % _label_text("StatusLabel"))
	await _key(KEY_ESCAPE)
	await _tap(&"ui_right")
	_check(_focus_name() == "Clear_rotate_operator", "Right moves to Clear (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(_bindings.custom_keys(KeyBindings.ROTATE).is_empty() and _last_announcement() == "Rotate piece has no key now.", "Clear removes the keys (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "No key" and InputMap.has_action(&"rotate_operator") and InputMap.action_get_events(&"rotate_operator").is_empty(), "the row reads 'No key' and the action has no key")
	await _tap(&"ui_right")
	_check(_focus_name() == "Reset_rotate_operator", "Right moves to Reset (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_R] and _last_announcement() == "Rotate piece is back to R.", "Reset restores the default (%s)" % _last_announcement())
	await _tap(&"ui_right")
	_check(_focus_name() == "Reset_rotate_operator", "Right on the last button stays (got %s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "Change_remove_operator", "Down leaves the row for the next action (got %s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "Change_rotate_operator", "Up comes back to the row's Change button (got %s)" % _focus_name())

	# --- W A S D move here too, and follow a rebind ----------------------------
	await _key(KEY_S)
	_check(_focus_name() == "Change_remove_operator", "S moves down (got %s)" % _focus_name())
	await _key(KEY_W)
	_check(_focus_name() == "Change_rotate_operator", "W moves up (got %s)" % _focus_name())
	await _key(KEY_D)
	_check(_focus_name() == "Add_rotate_operator", "D moves right (got %s)" % _focus_name())
	await _key(KEY_A)
	_check(_focus_name() == "Change_rotate_operator", "A moves left (got %s)" % _focus_name())
	var font_slider: HSlider = _find("FontScaleSlider") as HSlider
	_check(font_slider.accessibility_description.contains("Left arrow and Right arrow (or A and D) change it"), "a slider names the keys that change it (%s)" % font_slider.accessibility_description)

	(_find("Change_ui_up") as Button).emit_signal(&"pressed")
	await _key(KEY_I)
	_check(_bindings.custom_keys(KeyBindings.MOVE_UP) == [KEY_I] and _row_keys(&"ui_up") == "Up arrow (always) or I", "Move up is rebound to I (%s)" % _row_keys(&"ui_up"))
	_check(_label_text("KeyHint").contains("Up arrow and Down arrow (or I and S)"), "the key hint follows (%s)" % _label_text("KeyHint"))
	(_find("Change_remove_operator") as Button).grab_focus()
	await _frames(1)
	await _key(KEY_W)
	_check(_focus_name() == "Change_remove_operator", "W no longer moves (got %s)" % _focus_name())
	await _key(KEY_I)
	_check(_focus_name() == "Change_rotate_operator", "I moves up now (got %s)" % _focus_name())

	# --- lockout safety ---------------------------------------------------------
	(_find("Change_ui_down") as Button).emit_signal(&"pressed")
	await _key(KEY_DOWN)
	_check(screen.call(&"is_capturing_key") == true and _bindings.custom_keys(KeyBindings.MOVE_DOWN) == [KEY_S], "the Down arrow cannot be moved to another slot")
	await _key(KEY_ESCAPE)
	(_find("Clear_ui_down") as Button).emit_signal(&"pressed")
	(_find("Clear_ui_cancel") as Button).emit_signal(&"pressed")
	_check(_last_announcement() == "Back has no extra key to clear. Escape always works.", "Escape cannot be cleared (%s)" % _last_announcement())
	(_find("Clear_ui_accept") as Button).emit_signal(&"pressed")
	_check(_map_has(&"ui_down", KEY_DOWN) and not _map_has(&"ui_down", KEY_S) and _map_has(&"ui_cancel", KEY_ESCAPE) and _map_has(&"ui_accept", KEY_ENTER) and _map_has(&"ui_accept", KEY_SPACE), "after clearing, the arrows, Enter, Space and Escape are still bound")
	change.grab_focus()
	await _frames(1)
	await _key(KEY_S)
	_check(_focus_name() == "Change_rotate_operator", "S no longer moves down (got %s)" % _focus_name())
	await _key(KEY_DOWN)
	_check(_focus_name() == "Change_remove_operator", "the Down arrow still does (got %s)" % _focus_name())
	await _key(KEY_ENTER)
	_check(screen.call(&"is_capturing_key") == true and screen.call(&"capture_action") == &"remove_operator", "Enter still activates")
	await _key(KEY_ESCAPE)
	_check(screen.call(&"is_capturing_key") == false, "Escape still cancels")

	# --- a refused reset of one action -----------------------------------------
	_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	_bindings.rebind(KeyBindings.HINT, KEY_R)
	(_find("Reset_rotate_operator") as Button).emit_signal(&"pressed")
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q] and _label_text("StatusLabel").begins_with("Cannot reset Rotate piece: R is now used by Show hint."), "resetting onto a key that is in use is refused (%s)" % _label_text("StatusLabel"))

	# --- Reset all controls: press twice ---------------------------------------
	var reset_all: Button = _find("ResetControlsButton") as Button
	reset_all.grab_focus()
	await _frames(2)
	await _tap(&"ui_accept")
	_check(not _bindings.is_all_default() and reset_all.text == "Press again to reset" and _last_announcement().begins_with("Reset every key to its default?"), "the first press asks (%s)" % _last_announcement())
	await _tap(&"ui_up")
	_check(reset_all.text == "Reset all controls" and not _bindings.is_all_default(), "moving away keeps the keys")
	reset_all.grab_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	await _tap(&"ui_accept")
	_check(_bindings.is_all_default() and _last_announcement() == "All controls are back to their default keys.", "the second press resets every key (%s)" % _last_announcement())
	_check(_row_keys(&"ui_up") == "Up arrow (always) or W" and _row_keys(&"rotate_operator") == "R" and _map_has(&"ui_up", KEY_W) and _map_has(&"rotate_operator", KEY_R), "rows and InputMap are back at the defaults")
	await _tap(&"ui_accept")
	_check(_last_announcement() == "All controls already use their default keys.", "nothing left to reset (%s)" % _last_announcement())
	_settings.call(&"flush")
	stored = ConfigFile.new()
	stored.load(SCRATCH_SETTINGS)
	_check(not stored.has_section("controls"), "default keys are not stored")

	# --- pointer ----------------------------------------------------------------
	change.grab_focus()
	await _frames(3)
	await _click(change.get_global_rect().get_center())
	_check(screen.call(&"is_capturing_key") == true and screen.call(&"capture_action") == &"rotate_operator", "a click on Change waits for a key")
	await _click(change.get_global_rect().get_center())
	_check(screen.call(&"is_capturing_key") == false, "a second click on it cancels")
	await _click(change.get_global_rect().get_center())
	await _click((_find("Title") as Control).get_global_rect().get_center())
	_check(screen.call(&"is_capturing_key") == false and _bindings.is_all_default(), "a click elsewhere cancels")
	var add: Button = _find("Add_rotate_operator") as Button
	await _click(add.get_global_rect().get_center())
	_check(screen.call(&"is_capturing_key") == true, "a click on Add waits for a key")
	await _key(KEY_O)
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_R, KEY_O], "the key pressed after the click is added")
	await _click((_find("Reset_rotate_operator") as Control).get_global_rect().get_center())
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_R], "a click on Reset restores the default")

	# --- a capture never survives its button -----------------------------------
	change.emit_signal(&"pressed")
	_check(screen.call(&"is_capturing_key") == true, "capturing again")
	(_find("BackButton") as Button).grab_focus()
	await _frames(1)
	_check(screen.call(&"is_capturing_key") == false, "losing the focus cancels the capture")
	change.grab_focus()
	change.emit_signal(&"pressed")
	_check(screen.call(&"handle_back") == true and screen.call(&"is_capturing_key") == false and _screen_id() == &"settings", "a back request cancels the capture first")

	# --- large text: the four buttons wrap instead of leaving the screen --------
	_set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(3)
	var grid: GridContainer = widest.find_child("Buttons", true, false) as GridContainer
	_check(grid != null and grid.columns == 2, "the buttons stand in two lines at font scale 2.0")
	_check(widest.get_global_rect().end.x <= view_width, "the row still fits the screen (%d of %d px)" % [int(widest.get_global_rect().end.x), int(view_width)])
	_set_setting(&"high_contrast_mode", &"high_contrast", true)
	_set_setting(&"reduced_motion", &"reduced_motion", true)
	await _frames(2)
	change.emit_signal(&"pressed")
	await _key(KEY_Q)
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q], "rebinding works with large text, high contrast and reduced motion")
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_set_setting(&"high_contrast_mode", &"high_contrast", false)
	_set_setting(&"reduced_motion", &"reduced_motion", false)
	await _frames(2)
	_check(grid.columns == 4, "and in one line again at font scale 1.0")
	await _tap(&"ui_cancel")
	_check_screen(&"title", "TitleScreen")


## Hints on the other screens name the keys as they are bound (rotate is Q
## here, left over from _test_controls).
func _test_key_hints() -> void:
	_section("key hints follow the bindings")
	_bindings.rebind(KeyBindings.MOVE_UP, KEY_I)
	_bindings.rebind(KeyBindings.MOVE_LEFT, KEY_J)
	_bindings.rebind(KeyBindings.MOVE_DOWN, KEY_K)
	_bindings.rebind(KeyBindings.MOVE_RIGHT, KEY_L)
	_bindings.add_key(KeyBindings.ACCEPT, KEY_E)
	await _navigate(&"title", {})
	_check(_caps_hint_text() == "Move with the arrow keys, I J K L or Tab. Select with Enter, Space or E.", "the title hint (%s)" % _caps_hint_text())
	await _key(KEY_K)
	var below: String = _below_play()
	_check(_focus_name() == below, "K moves down on the title screen (got %s)" % _focus_name())
	await _key(KEY_S)
	_check(_focus_name() == below, "S does nothing any more (got %s)" % _focus_name())
	await _key(KEY_I)
	_check(_focus_name() == "PlayButton", "I moves up (got %s)" % _focus_name())

	if ResourceLoader.exists(BOARD_SCENE) and ResourceLoader.exists(BOARD_SCRIPT) and bool(_levels.call(&"has_level", 1)):
		_bindings.rebind(KeyBindings.SELECT_OP_1, KEY_U)
		_bindings.clear(KeyBindings.HINT)
		# Not a first-visit pass (spec 15.40: a tutorial opens on a level's
		# first visit): the boards below open with no tutorial over them.
		_save.call(&"mark_all_tutorials_seen")
		await _navigate(&"game", {"level_number": 1})
		var pulse: Button = _find("PulseButton") as Button
		var hint: Button = _find("HintButton") as Button
		var restart: Button = _find("RestartButton") as Button
		var menu: Button = _find("MenuButton") as Button
		var adder: Button = _find("AdderButton") as Button
		# ICON BUTTONS (hud.gd): an icon button draws no keycap; its key is in
		# its tooltip and description. No button stands on the board (audit
		# 2026-12-22): Q still turns and X still removes.
		_check(_find("RotateButton") == null and _find("RemoveButton") == null, "the HUD has no Rotate and no Remove button")
		_check(pulse != null and HudIcons.icon_of(pulse) == &"play" and HudIcons.word_of(pulse) == "Pulse" and pulse.tooltip_text.contains("P") and pulse.accessibility_description.ends_with("Shortcut: P."), "the Pulse button names P")
		var tip: Control = restart.call(&"_make_custom_tooltip", restart.tooltip_text) as Control if restart != null else null
		_check(tip is RichTextLabel and str(tip.accessibility_name).ends_with("Shortcut: F5."), "the Restart tooltip draws its key as a keycap and reads it as text (%s)" % (tip.accessibility_name if tip != null else "none"))
		if tip != null:
			tip.free()
		var adder_tip: Control = adder.call(&"_make_custom_tooltip", adder.tooltip_text) as Control if adder != null else null
		_check(adder_tip != null and str(adder_tip.accessibility_name).begins_with("Kin [+] U:"), "the tray tooltip draws its key as a keycap (%s)" % (adder_tip.accessibility_name if adder_tip != null else "none"))
		if adder_tip != null:
			adder_tip.free()
		_check(hint != null and HudIcons.icon_of(hint) == &"hint" and not hint.accessibility_description.contains("Shortcut") and not hint.tooltip_text.contains("Shortcut"), "an action without a key shows none (%s)" % (hint.tooltip_text if hint != null else ""))
		# KEY LINE (hud.gd): only the shown controls, with the bound keys.
		var hud_one: Control = _find("HUD") as Control
		var line_one: String = Keycap.plain_text(str(hud_one.call(&"key_line_text"))) if hud_one != null else ""
		_check(line_one.begins_with("U pick ") and line_one.contains("T tutorial") and line_one.contains("P pulse") and not line_one.contains("rewind") and not line_one.contains("Q turn") and not line_one.contains("remove"),
			"level 1's key line names only the shown controls (%s)" % line_one)
		_check(restart != null and restart.accessibility_description.ends_with("Shortcut: F5."), "Restart names F5")
		_check(menu != null and menu.accessibility_description.ends_with("Shortcut: Escape."), "Menu names Escape")
		_check(adder != null and adder.tooltip_text.begins_with("Kin [+] (U)") and adder.accessibility_description.ends_with("Shortcut: key U."), "the tray names the key that arms the Adder (%s)" % (adder.tooltip_text if adder != null else ""))
		var board: Control = _screen() as Control
		_check(board.accessibility_description.ends_with("Arrow keys or I J K L move between cells."), "the board says what moves the cursor (%s)" % board.accessibility_description)
		# A level text names keys with tokens; the board fills them in.
		var level_data: LevelData = board.get(&"level") as LevelData
		level_data.hint = "Press {key:rotate_operator}, or {keys:remove_operator}."
		# A change while the board is open reaches its texts as well.
		_bindings.rebind(KeyBindings.ROTATE, KEY_Y)
		var tutorial: Button = _find("TutorialButton") as Button
		_bindings.rebind(KeyBindings.TUTORIAL, KEY_G)
		_check(tutorial != null and tutorial.accessibility_description.ends_with("Shortcut: G.") and tutorial.tooltip_text.contains("G"), "a change while the board is open reaches the HUD tooltip and description (%s)" % (tutorial.accessibility_description if tutorial != null else "none"))
		# The hint is drawn on the board (spec 15.17); the level's hint text
		# is on the Hint button with its {key:...} tokens filled in, and the
		# first press writes it on the status line.
		board.call(&"close_dialog")
		board.call(&"show_hint")
		_check(bool(board.call(&"is_hint_visible")) and not bool(board.call(&"is_dialog_open")), "the hint is drawn on the board, no text panel opens")
		_check(hint != null and hint.accessibility_description.ends_with("Press Y, or X, Delete or Backspace."), "the Hint button reads the level hint with its keys filled in (%s)" % (hint.accessibility_description if hint != null else ""))
		var overlay: Control = board.call(&"get_hint_overlay") as Control
		_check(overlay != null and overlay.accessibility_description == "Press Y, or X, Delete or Backspace.", "the hint overlay describes it the same way (%s)" % (overlay.accessibility_description if overlay != null else "missing"))
		var help: Label = _find("Status") as Label
		_check(help != null and help.text == "Press Y, or X, Delete or Backspace.", "and the first press writes it on the status line ('%s')" % (help.text if help != null else "missing"))
		board.call(&"hide_hint")
		if bool(_levels.call(&"has_level", 32)):
			# Level 32: the first with Rewind (from 30) whose board is
			# stacked at 1280x720 (30 and 31 have the wings, no key line).
			await _navigate(&"game", {"level_number": 32})
			var hud_five: Control = _find("HUD") as Control
			var line_five: String = Keycap.plain_text(str(hud_five.call(&"key_line_text"))) if hud_five != null else ""
			_check(line_five.begins_with("U 2 pick ") and line_five.contains("Y turn") and line_five.contains("B rewind") and line_five.contains("remove"),
				"level 32's key line names its two pieces, turn and rewind with the bound keys (%s)" % line_five)
			var old_size: Vector2i = root.size
			root.size = Vector2i(1280, 720)
			await _frames(4)
			var kl: Control = hud_five.get("key_line") as Control if hud_five != null else null
			_check(kl != null and kl.is_visible_in_tree(), "the key line is visible on a landscape keyboard board")
			# The key line is the first part to give way (BoardLayout's
			# key_line step, spec 15.34) and the wings have none (design B.2):
			# at 960x540 (wings),
			# 390x664 and 390x844 it shows exactly when the plan places it
			# (a &"key_line" rect), as the last row under the control row and
			# Pulse.
			for small: Vector2i in [Vector2i(960, 540), Vector2i(390, 664), Vector2i(390, 844)]:
				root.size = small
				await _frames(8)
				var hud_small: Control = _find("HUD") as Control
				var kl_small: Control = hud_small.get("key_line") as Control if hud_small != null else null
				var pulse_small: Control = hud_small.get("pulse_button") as Control if hud_small != null else null
				var kept: bool = hud_small != null and ((hud_small.call(&"layout_plan") as Dictionary).get(&"rects", {}) as Dictionary).has(&"key_line")
				_check(kl_small != null and kl_small.is_visible_in_tree() == kept
					and (not kept or (pulse_small != null and kl_small.get_global_rect().position.y >= pulse_small.get_global_rect().end.y - 0.5
						and kl_small.get_global_rect().end.y <= hud_small.get_global_rect().end.y + 0.5)),
					"level 32 at %dx%d: the key line shows as the last row exactly when the plan places it (placed: %s, %s)" % [small.x, small.y, str(kept), str((hud_small.call(&"layout_plan") as Dictionary).get(&"arrangement", &"")) if hud_small != null else ""])
			root.size = old_size
			await _frames(2)
	else:
		print("  skip  the game board or level 1 is not there")
	_bindings.reset_all()
	await _navigate(&"title", {})
	_check(_caps_hint_text() == "Move with the arrow keys, W A S D or Tab. Select with Enter or Space.", "and the defaults again after a reset")


## Letters that are bound to actions must still type into a text field: the
## debug console (debug builds).
func _test_text_entry() -> void:
	_section("typing in a text field")
	var overlay_value: Variant = _main.get(&"debug_overlay")
	var overlay: Node = overlay_value as Node
	if overlay == null:
		print("  skip  no debug overlay in this build")
		return
	# The worst case: letters bound to Back and Confirm.
	_bindings.add_key(KeyBindings.BACK, KEY_Q)
	_bindings.add_key(KeyBindings.ACCEPT, KEY_E)
	await _navigate(&"level_select", {})
	overlay.call(&"toggle_console")
	await _frames(2)
	var console: Node = overlay.get(&"console") as Node
	var line: LineEdit = console.call(&"get_line_edit") as LineEdit
	_check(line != null and line.has_focus() and _events.call(&"is_typing") == true, "the console's input line has the focus and GameEvents knows it")
	_check(not _map_has(&"ui_up", KEY_W) and not _map_has(&"ui_cancel", KEY_Q) and not _map_has(&"ui_accept", KEY_E) and not _map_has(&"rotate_operator", KEY_R), "the player's keys are out of the InputMap while typing")
	_check(_map_has(&"ui_up", KEY_UP) and _map_has(&"ui_cancel", KEY_ESCAPE) and _map_has(&"ui_accept", KEY_ENTER), "the fixed keys stay")
	line.clear()
	var typed: String = "wasd qe r1x"
	for index: int in typed.length():
		var character: String = typed[index]
		var code: int = character.to_upper().unicode_at(0)
		await _key(code as Key, character.unicode_at(0))
	_check(line.text == typed, "every letter arrives in the text field ('%s')" % line.text)
	_check(line.has_focus() and _screen_id() == &"level_select" and overlay.call(&"is_console_open") == true, "nothing moved, went back or closed")
	line.clear()
	overlay.call(&"toggle_console")
	await _frames(2)
	_check(_events.call(&"is_typing") == false and _map_has(&"ui_up", KEY_W) and _map_has(&"ui_cancel", KEY_Q), "closing the console brings the player's keys back")
	# Focus released to nothing: the next key press notices.
	overlay.call(&"toggle_console")
	await _frames(2)
	line.release_focus()
	_check(_events.call(&"is_typing") == true and root.gui_get_focus_owner() == null, "focus released without a new owner")
	await _key(KEY_SHIFT)
	_check(_events.call(&"is_typing") == false and _map_has(&"ui_up", KEY_W), "the next key press restores the player's keys")
	overlay.call(&"toggle_console")
	await _frames(1)
	if overlay.call(&"is_console_open") == true:
		overlay.call(&"toggle_console")
	_bindings.reset_all()
	await _navigate(&"title", {})
	_check_screen(&"title", "TitleScreen")


## Plays level 1 with or without its stored solution and returns the summary,
## with the attempt record in it under "record" (_complete_params()).
func _play_level_one(with_solution: bool) -> Dictionary:
	var level: LevelData = _levels.call(&"load_level", 1)
	if level == null:
		return {}
	var session: GameSession = GameSession.create(level)
	if session == null:
		return {}
	var guard: int = 0
	while not session.is_finished and guard < 200:
		guard += 1
		if with_solution:
			session.apply_actions(session.solution_actions_for_current_turn())
		session.resolve_pulse()
	var summary: Dictionary = session.get_summary()
	summary["record"] = session.get_attempt_record()
	return summary


## The density the first collector of level 1 asks for (0 when the level
## cannot be loaded).
func _level_one_required() -> int:
	var level: LevelData = _levels.call(&"load_level", 1)
	if level == null or level.collectors.is_empty():
		return 0
	return level.collectors[0].required


## Plays level 1's stored line on the real board (a scratch save, the
## tutorial closed) and lets the board open its result screen itself; returns
## the board's params for it ({} when the board is not there).
func _real_level_one_result() -> Dictionary:
	_save.call(&"mark_all_tutorials_seen")
	await _navigate(&"game", {"level_number": 1})
	var board: Node = _screen()
	if board == null or not board.has_method(&"level_complete_params"):
		return {}
	board.call(&"close_dialog")
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	await _frames(1)
	var params: Dictionary = board.call(&"level_complete_params")
	# The end banner's time, cut short: the board's own navigation.
	board.call(&"_go_level_complete")
	await _frames(3)
	return params


func _complete_params(level_number: int, summary: Dictionary) -> Dictionary:
	return {
		"level_number": level_number,
		"outcome": summary.get("outcome", &"incomplete"),
		"score": summary.get("score", 0),
		"stars": summary.get("stars", 0),
		"best_score": summary.get("score", 0),
		"summary": summary,
		"attempt_record": summary.get("record", {}),
	}


func _test_level_complete() -> void:
	_section("level complete: level 1's real result (stars by pieces)")
	# The board's own path (final review F2): level 1 stars by pieces, so its
	# result shows the stars and the par line, and no score or best score.
	var real: Dictionary = await _real_level_one_result()
	_check(not real.is_empty() and bool(real.get("by_pieces", false)), "the board's params say the stars count pieces (%s)" % str(real.get("by_pieces", "")))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Level complete", "level 1: the heading reads 'Level complete'")
	var real_stars: Control = _find("Stars") as Control
	_check(real_stars != null and int(real_stars.get(&"earned")) == 3, "level 1: the stored best line earns 3 stars")
	_check(_find("Score") == null and _find("Best") == null, "level 1: no score and no best score")
	_check(_label_text("Par") == "1 piece: that is the best.", "level 1: the par line ('%s')" % _label_text("Par"))
	var real_tabs: Control = _find("Tabs") as Control
	_check((real_tabs == null or not real_tabs.is_visible_in_tree()) and _find("WhatWentWrong") == null and _find("SummaryBody") == null, "level 1: the outcome stands alone, no page")

	_section("level complete: win")
	var win: Dictionary = _play_level_one(true)
	_check(win.get("outcome", &"") == &"win", "level 1 is won with its solution (score %s)" % str(win.get("score", 0)))
	_save.call(&"record_result", 1, int(win.get("score", 0)), int(win.get("stars", 0)))
	await _navigate(&"level_complete", _complete_params(1, win))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Level complete", "the heading reads 'Level complete'")
	_check(_label_text("LevelLine").contains("Level 1"), "the level is named (%s)" % _label_text("LevelLine"))
	# These hand-built params leave "by_pieces" out, so the screen is laid out
	# as for a score level; level 1's real result is checked above.
	_check(_label_text("Best").contains(str(win.get("score", 0))), "the best score is shown (%s)" % _label_text("Best"))
	_check(_find("Points") != null, "the points of the score are shown")
	_check(_find("RetryButton") != null and _find("LevelSelectButton") != null, "Retry and Level select exist")
	var next_n: int = 2
	var has_next: bool = _levels.call(&"has_level", next_n)
	_check((_find("NextButton") != null) == has_next, "Next level is offered only when level %d exists (%s)" % [next_n, str(has_next)])
	# The main action is in the middle (the player asked for Next level there).
	_check(_focus_name() == ("NextButton" if has_next else "RetryButton"), "initial focus is the main button (got %s)" % _focus_name())
	_check_main_button("NextButton" if has_next else "RetryButton", "a win")
	if has_next:
		var screen_now: Node = _screen()
		_check(screen_now.call(&"button_layout") == &"row", "at the default size Retry and Level select sit beside Next level (%s)" % str(screen_now.call(&"button_layout")))
		var next_rect: Rect2 = (_find("NextButton") as Control).get_global_rect()
		var retry_rect: Rect2 = (_find("RetryButton") as Control).get_global_rect()
		var levels_rect: Rect2 = (_find("LevelSelectButton") as Control).get_global_rect()
		_check(retry_rect.end.x <= next_rect.position.x and levels_rect.position.x >= next_rect.end.x, "Retry is left of Next level, Level select right of it")
		_check(absf((next_rect.position.x - retry_rect.end.x) - (levels_rect.position.x - next_rect.end.x)) <= 2.0, "the two gaps beside Next level are equal")
		_check(next_rect.size.y > retry_rect.size.y and next_rect.size.x > retry_rect.size.x, "Next level is larger than the other buttons (%s vs %s)" % [str(next_rect.size), str(retry_rect.size)])
		await _tap(&"ui_left")
		_check(_focus_name() == "RetryButton", "Left from Next level reaches Retry (got %s)" % _focus_name())
		await _tap(&"ui_right")
		await _tap(&"ui_right")
		_check(_focus_name() == "LevelSelectButton", "Right twice reaches Level select (got %s)" % _focus_name())
		# Font scale 2.0: still centred, nothing overflows, the focus stays put.
		_set_setting(&"font_scale", &"font_scale", 2.0)
		await _frames(3)
		_check_main_button("NextButton", "a win at font scale 2.0", false)
		_check(_focus_name() == "LevelSelectButton", "a relayout keeps the focus (got %s)" % _focus_name())
		_set_setting(&"font_scale", &"font_scale", 1.0)
		await _frames(2)
		(_find("NextButton") as Control).grab_focus()
	var stars: Control = _find("Stars") as Control
	var reveal_start: float = stars.get(&"reveal")
	_check(stars != null and int(stars.get(&"earned")) == int(win.get("stars", 0)), "the earned stars are shown")
	_check(reveal_start < 3.0, "the stars animate in (reveal %.2f)" % reveal_start)
	_set_setting(&"reduced_motion", &"reduced_motion", true)
	var reveal_now: float = stars.get(&"reveal")
	_check(is_equal_approx(reveal_now, 3.0), "reduced motion shows them at once")
	_check(_label_text("Score").contains(str(win.get("score", 0))), "the score is shown (%s)" % _label_text("Score"))

	# With reduced motion on, a new result screen never animates.
	await _navigate(&"level_complete", _complete_params(1, win))
	stars = _find("Stars") as Control
	var reveal_reduced: float = stars.get(&"reveal")
	_check(is_equal_approx(reveal_reduced, 3.0), "no star animation with reduced motion")
	_set_setting(&"reduced_motion", &"reduced_motion", false)
	await _tap(&"ui_left")
	await _tap(&"ui_right")
	_check(root.gui_get_focus_owner() is Button, "Left/Right keep the focus on a button (%s)" % _focus_name())
	# A / D do what Left / Right do from the same button.
	var start_button: Control = root.gui_get_focus_owner()
	var same_as_arrows: bool = true
	for pair: Array in [[&"ui_right", KEY_D], [&"ui_left", KEY_A]]:
		var action: StringName = pair[0]
		var key: Key = pair[1]
		start_button.grab_focus()
		await _tap(action)
		var by_arrow: String = _focus_name()
		start_button.grab_focus()
		await _key(key)
		if _focus_name() != by_arrow or not (root.gui_get_focus_owner() is Button):
			same_as_arrows = false
			print("        %s went to %s, the arrow to %s" % [KeyBindings.key_label(key), _focus_name(), by_arrow])
	_check(same_as_arrows, "A / D move between the buttons like Left / Right")
	start_button.grab_focus()

	_section("level complete: the last level")
	await _navigate(&"level_complete", {"level_number": 64, "outcome": &"win", "score": 5000, "stars": 2, "best_score": 5000, "summary": {}})
	_check_screen(&"level_complete", "LevelComplete")
	# "All 64 levels are complete" only when they are: a save from before the
	# first stretch has 2-10 open and never played (R9, 2026-12-24).
	_check(_find("Ending") == null, "with levels never won, no text says that all 64 are complete")
	for n: int in range(1, 65):
		_save.call(&"record_result", n, 100, 1)
	await _navigate(&"level_complete", {"level_number": 64, "outcome": &"win", "score": 5000, "stars": 2, "best_score": 5000, "summary": {}})
	_check(_find("Ending") != null and (_find("Ending") as Label).text.contains("all 64 levels are complete"), "the ending message is shown after level 64 when every level is won")
	_check(_find("NextButton") == null, "there is no Next level after level 64")
	_check(_focus_name() == "RetryButton", "after level 64 Retry has the first focus (got %s)" % _focus_name())
	_check_main_button("RetryButton", "level 64")
	_check(_find("Points") == null and _find("Breakdown") == null, "no points and no breakdown without a record and a summary")

	_section("level complete: incomplete")
	var lost: Dictionary = _play_level_one(false)
	_check(lost.get("outcome", &"") == &"incomplete", "level 1 without operators ends incomplete")
	await _navigate(&"level_complete", _complete_params(1, lost))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Not yet", "the heading reads 'Not yet'")
	# The amount comes from the level file: level 1 has been rebalanced before
	# (7, then 3), and this check is about the sentence, not about the number.
	var needed: int = _level_one_required()
	_check(needed > 0 and _label_text("Reason1") == "The Observer got 0 of %d." % needed,
		"it says what the collector still needed, 0 of %d (%s)" % [needed, _label_text("Reason1")])
	_check(_find("Tip1") != null, "it says what to try")
	_check(_find("NextButton") == null and _find("Stars") == null, "no Next level and no stars on a failure")
	_check(_focus_name() == "RetryButton", "Retry has the focus (got %s)" % _focus_name())
	_check_main_button("RetryButton", "a failure")
	var lone_levels: Control = _find("LevelSelectButton") as Control
	var lone_retry: Control = _find("RetryButton") as Control
	_check(lone_levels.get_global_rect().position.y >= lone_retry.get_global_rect().end.y, "a single other button goes below Retry, not to one side")
	_set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(3)
	_check_main_button("RetryButton", "a failure at font scale 2.0")
	_set_setting(&"font_scale", &"font_scale", 1.0)
	await _frames(2)
	# The arrangement rule itself.
	var complete_script: Script = load("res://src/menus/level_complete.gd")
	_check(complete_script.call(&"choose_button_layout", 240.0, PackedFloat32Array([150.0, 180.0]), 800.0, 16.0) == &"row", "two side buttons that fit go beside the main button")
	_check(complete_script.call(&"choose_button_layout", 240.0, PackedFloat32Array([150.0, 400.0]), 800.0, 16.0) == &"stack", "side buttons that do not fit go below it")
	_check(complete_script.call(&"choose_button_layout", 240.0, PackedFloat32Array([180.0]), 1200.0, 16.0) == &"stack", "a single side button goes below it")

	_section("level complete: overload")
	var overload: Dictionary = {
		"level_number": 21, "level_name": "Test Overlord", "outcome": &"overload", "won": false, "score": 120, "stars": 0,
		"turns_played": 2, "turns_total": 5, "chaos": 97.0, "entropy_enabled": true, "lost_total": 4,
		"collected_total": 1, "turn_scores": [120, 0], "zones": [], "combos": [], "missing_required_combos": [],
	}
	await _navigate(&"level_complete", _complete_params(21, overload))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Overlord", "the heading reads 'Overlord'")
	_check(_label_text("Reason1").contains("97%") and _label_text("Reason1").begins_with("Wave 2: "), "it gives the chaos value and the wave (%s)" % _label_text("Reason1"))
	_check(_find("Tip1") != null and _find("RetryButton") != null and _find("NextButton") == null, "tips, Retry, no Next level")

	_section("level complete: stasis")
	var stasis: Dictionary = overload.duplicate()
	stasis["outcome"] = &"stasis"
	stasis["chaos"] = 3.0
	stasis["lost_total"] = 0
	await _navigate(&"level_complete", _complete_params(21, stasis))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Basis", "the heading reads 'Basis'")
	_check(_label_text("Reason1").contains("3%"), "it gives the chaos value (%s)" % _label_text("Reason1"))
	_check(_find("Tip1") != null and _find("NextButton") == null, "tips, no Next level")

	# Junk params must not break the screen.
	await _navigate(&"level_complete", {"level_number": "x", "outcome": 12, "score": null, "summary": "nope"})
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Not yet", "junk params are treated as an incomplete level")

	# Back: Escape, then the button.
	await _tap(&"ui_cancel")
	_check_screen(&"level_select", "LevelSelect")
	await _navigate(&"level_complete", _complete_params(1, lost))
	var to_levels: Button = _find("LevelSelectButton") as Button
	to_levels.emit_signal(&"pressed")
	await _frames(3)
	_check_screen(&"level_select", "LevelSelect")
	_check(_focus_name() == "Level_01", "the level select focuses the level that was played (got %s)" % _focus_name())
	await _navigate(&"title", {})
	_check_screen(&"title", "TitleScreen")


## The main result button `node_name` exists, is focused (unless not
## `focused`), is the screen's
## primary_button() and is centred in its row and on the panel (2 px).
func _check_main_button(node_name: String, when: String, focused: bool = true) -> void:
	var button: Control = _find(node_name) as Control
	var row: Control = _find("Buttons") as Control
	var panel: Control = _find("Panel") as Control
	var screen: Node = _screen()
	if button == null or row == null or panel == null or screen == null:
		_check(false, "%s: %s, the button row and the panel exist" % [when, node_name])
		return
	_check(screen.call(&"primary_button") == button, "%s: %s is the main button" % [when, node_name])
	if focused:
		_check(_focus_name() == node_name, "%s: %s has the focus (got %s)" % [when, node_name, _focus_name()])
	var centre: float = button.get_global_rect().get_center().x
	var row_centre: float = row.get_global_rect().get_center().x
	_check(absf(centre - row_centre) <= 2.0 and absf(centre - panel.get_global_rect().get_center().x) <= 2.0,
		"%s: %s is centred (%.1f, row %.1f)" % [when, node_name, centre, row_centre])
	var view: Rect2 = root.get_visible_rect()
	var fits: bool = true
	for other: Node in row.find_children("*", "Button", true, false):
		var rect: Rect2 = (other as Control).get_global_rect()
		if rect.position.x < -1.0 or rect.end.x > view.size.x + 1.0:
			fits = false
	_check(fits, "%s: every button is inside the window" % when)


## Plays level `n` with its stored solution, leaving out turn `skip_turn`
## (-1: none) and, when `drop_last`, the last action of every turn.
func _play_session(n: int, skip_turn: int, drop_last: bool) -> GameSession:
	var level: LevelData = _levels.call(&"load_level", n)
	if level == null:
		return null
	var session: GameSession = GameSession.create(level)
	if session == null:
		return null
	var guard: int = 0
	while not session.is_finished and guard < 100:
		guard += 1
		if session.turn_index != skip_turn:
			var actions: Array = session.solution_actions_for_current_turn()
			if drop_last and actions.size() > 1:
				actions = actions.slice(0, actions.size() - 1)
			session.apply_actions(actions)
		session.resolve_pulse()
	return session


## Result params with the analysis, as the board sends them.
func _analysed_params(session: GameSession) -> Dictionary:
	var params: Dictionary = _complete_params(session.level.number, session.get_summary())
	params["analysis"] = AttemptAnalysis.analyse_session(session)
	return params


## A shipped level won with 1 or 2 stars whose analysis lists a mistake and
## a missed pattern (the result screen's "What happened" section), found by
## leaving one turn of its solution out (the combo levels first) or dropping
## its last action, else by adding one spare operator from stock to wave 1
## of the stored solution (as screens/shots.gd's _win_below_three() does).
## null when there is none.
func _two_star_session() -> GameSession:
	var order: Array[int] = [31, 39, 32]
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if not order.has(n):
			order.append(n)
	for n: int in order:
		if not _levels.call(&"has_level", n):
			continue
		for skip: int in range(0, 4):
			for drop: bool in [false, true]:
				var session: GameSession = _play_session(n, skip, drop)
				if _noted_win_below_three(session):
					return session
	for n: int in order:
		if _levels.call(&"has_level", n):
			var spare: GameSession = _spare_operator_session(n)
			if spare != null:
				return spare
	return null


## A win below 3 stars whose analysis has a mistake and a pattern.
func _noted_win_below_three(session: GameSession) -> bool:
	if session == null or session.outcome != GameTypes.OUTCOME_WIN or session.stars >= 3:
		return false
	var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
	var pattern: Dictionary = analysis.get("pattern", {})
	return not (analysis["mistakes"] as Array).is_empty() and not str(pattern.get("name", "")).is_empty() and not (pattern.get("sequence", []) as Array).is_empty()


## The stored solution of level `n` with one more operator placed on wave 1
## and kept, played to its end; null when no placement gives a noted win
## below 3 stars.
func _spare_operator_session(n: int) -> GameSession:
	var level: LevelData = _levels.call(&"load_level", n) as LevelData
	if level == null:
		return null
	var stock: GameSession = GameSession.create(level)
	stock.apply_actions(stock.solution_actions_for_current_turn())
	for op_type: int in GameTypes.OpType.values():
		if stock.stock_remaining(op_type) <= 0:
			continue
		for y: int in level.grid_size.y:
			for x: int in level.grid_size.x:
				var session: GameSession = GameSession.create(level)
				session.apply_actions(session.solution_actions_for_current_turn())
				if not session.place_operator(op_type, Vector2i(x, y), GameTypes.DIR_RIGHT):
					continue
				var turns: int = 0
				while not session.is_finished and turns < 200:
					if turns > 0:
						session.apply_actions(session.solution_actions_for_current_turn())
					session.resolve_pulse()
					turns += 1
				if _noted_win_below_three(session):
					return session
	return null


func _test_what_went_wrong() -> void:
	_section("what went wrong: failure")
	# Level 1 without operators.
	var failed: GameSession = GameSession.create(_levels.call(&"load_level", 1))
	while not failed.is_finished:
		failed.resolve_pulse()
	var params: Dictionary = _analysed_params(failed)
	var analysis: Dictionary = params["analysis"]
	var mistakes: Array = analysis["mistakes"]
	_check(not mistakes.is_empty(), "the analysis lists mistakes for a failure (%d)" % mistakes.size())
	await _navigate(&"level_complete", params)
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Not yet", "the failure heading is kept")
	_check(_find("Lead") != null, "the lead is kept")
	_check(str(_screen().call(&"current_tab")) == "mistakes" or not (_find("Tabs") as Control).visible, "it opens on What happened")
	_check(_find("Reason1") == null and _find("Tip1") == null, "the specific mistakes replace the generic reasons and tips")
	var first: Control = _find("Mistake1") as Control
	_check(first != null and first.focus_mode == Control.FOCUS_ALL, "each mistake is an entry that takes keyboard focus")
	var head: Label = first.find_child("Head", true, false) as Label if first != null else null
	_check(head != null and head.text == str((mistakes[0] as Dictionary)["title"]), "its title is the note's sentence (%s)" % (head.text if head != null else "?"))
	var cost: Label = first.find_child("Cost", true, false) as Label if first != null else null
	_check(cost != null and cost.text == "This cost the win.", "the first one cost the win (%s)" % (cost.text if cost != null else "?"))
	_check(first != null and first.find_child("Pictogram", true, false) != null, "it has a pictogram")
	_check(first != null and str(first.accessibility_name).begins_with("Note 1 of %d." % mistakes.size()), "its accessible name counts it (%s)" % (first.accessibility_name if first != null else ""))
	_check(_find("Mistake%d" % mistakes.size()) != null and _find("Mistake%d" % (mistakes.size() + 1)) == null, "one entry per listed mistake")
	_check(_find("RetryButton") != null, "plain Retry stays")
	var markers: Array = analysis["markers"]
	_check((_find("RetryMistakesButton") != null) == not markers.is_empty(), "'Retry with notes on the board' is offered when there are cells to mark (%d)" % markers.size())
	_check(_focus_name() == "RetryButton", "Retry still has the first focus (got %s)" % _focus_name())
	var screen: Node = _screen()
	var spoken: String = str(screen.call(&"_announcement")) if screen != null else ""
	_check(spoken.contains("What happened, most costly first.") and spoken.contains("1: "), "the announcement reads the mistakes most costly first")
	var first_what: String = str((mistakes[0] as Dictionary)["what"])
	_check(spoken.find(first_what) >= 0 and (mistakes.size() < 2 or spoken.find(first_what) < spoken.find(str((mistakes[1] as Dictionary)["what"]))),
		"the most costly mistake is announced first")

	# The pattern the attempt missed (spec 15.17) sits under the mistakes:
	# pictograms, a name, the points and the kind of change, no cell.
	var pattern: Dictionary = analysis.get("pattern", {})
	_check(not pattern.is_empty(), "the analysis of a failure has a missed pattern")
	var pattern_box: Control = _find("MissedPattern") as Control
	_check(pattern_box != null and pattern_box.focus_mode == Control.FOCUS_ALL, "a 'A pattern to try' entry is shown and takes focus")
	_check(_find("PatternStrip") != null, "it draws the operators in order")
	_check(_label_text("PatternName") == str(pattern.get("name", "")), "it names the pattern (%s)" % _label_text("PatternName"))
	_check(not _label_text("PatternChange").is_empty() and not _label_text("PatternChange").to_lower().contains("row "), "it says the kind of change, naming no cell")
	_check(spoken.contains("A pattern to try"), "the announcement includes the pattern")

	# Keyboard: Up from the buttons goes to the last entry (the pattern), Up
	# again climbs to the mistakes, Down from the last entry comes back to Retry.
	await _tap(&"ui_up")
	_check(_focus_name() == "MissedPattern", "Up from the buttons focuses the missed pattern (got %s)" % _focus_name())
	_check(_last_announcement().begins_with("A pattern to try"), "the focused pattern is announced (%s)" % _last_announcement().left(60))
	await _tap(&"ui_up")
	_check(_focus_name() == "Mistake%d" % mistakes.size(), "Up again focuses the last mistake (got %s)" % _focus_name())
	_check(_last_announcement().begins_with("Note %d of %d" % [mistakes.size(), mistakes.size()]), "a focused mistake is announced (%s)" % _last_announcement().left(60))
	if mistakes.size() > 1:
		await _tap(&"ui_up")
		_check(_focus_name() == "Mistake%d" % (mistakes.size() - 1), "Up moves to the mistake above (got %s)" % _focus_name())
		await _tap(&"ui_down")
	await _tap(&"ui_down")
	_check(_focus_name() == "MissedPattern", "Down from the last mistake goes to the pattern (got %s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "RetryButton", "Down from the last entry goes back to Retry (got %s)" % _focus_name())
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	_check(scroll != null and scroll.follow_focus, "the text scrolls to the focused mistake")

	# Font scale 2.0: everything still fits the width of the screen.
	_set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(3)
	var icon: Control = first.find_child("Pictogram", true, false) as Control if first != null else null
	_check(icon != null and icon.custom_minimum_size.x >= 50.0, "the pictogram grows with the font (%s)" % str(icon.custom_minimum_size if icon != null else Vector2.ZERO))
	var panel: Control = _find("Panel") as Control
	var view: Rect2 = root.get_visible_rect()
	_check(panel != null and panel.get_global_rect().position.x >= -1.0 and panel.get_global_rect().end.x <= view.size.x + 1.0,
		"the result panel fits the screen at font scale 2.0")
	var retry_mistakes: Button = _find("RetryMistakesButton") as Button
	_check(retry_mistakes == null or retry_mistakes.get_global_rect().end.x <= view.size.x + 1.0, "the buttons wrap instead of overflowing")
	_set_setting(&"high_contrast_mode", &"high_contrast", true)
	await _frames(2)
	_check(_find("Mistake1") != null, "high contrast restyles the entries without errors")
	_set_setting(&"high_contrast_mode", &"high_contrast", false)
	_set_setting(&"font_scale", &"font_scale", 1.0)

	if retry_mistakes != null:
		retry_mistakes.emit_signal(&"pressed")
		await _frames(4)
		_check_screen(&"game", "GameBoard")
		var board: Node = _screen()
		_check(board != null and bool(board.call(&"mistakes_shown")), "the board shows the mistakes of the last attempt")
		await _navigate(&"title", {})

	_section("what went wrong: 1-2 star win")
	var partial: GameSession = _two_star_session()
	_check(partial != null, "a shipped level can be won with fewer than 3 stars")
	if partial != null:
		var win_params: Dictionary = _analysed_params(partial)
		await _navigate(&"level_complete", win_params)
		_check_screen(&"level_complete", "LevelComplete")
		_check(_label_text("Heading") == "Level complete", "the win heading (level %d, %d stars)" % [partial.level.number, partial.stars])
		_check(str(_screen().call(&"current_tab")) == "mistakes", "it opens on What happened")
		_check(_label_text("StarLine").ends_with("%d stars." % (partial.stars + 1)), "it says how far the next star is (%s)" % _label_text("StarLine"))
		_check(_find("Mistake1") != null, "at least one mistake is listed")
		_check(_find("NoMistakes") == null, "no 'Nothing to note' line")
		var win_spoken: String = str(_screen().call(&"_announcement"))
		_check(win_spoken.contains("What happened"), "the announcement includes the mistakes")
		var win_analysis: Dictionary = win_params["analysis"]
		var win_pattern: Dictionary = win_analysis.get("pattern", {})
		_check(not win_pattern.is_empty(), "a win below 3 stars misses a pattern")
		_check(_find("MissedPattern") != null and _find("PatternStrip") != null, "the 'A pattern to try' block is shown on a win below 3 stars")
		_check(_label_text("PatternName") == str(win_pattern.get("name", "")), "with the pattern's name (%s)" % _label_text("PatternName"))
		_check(_label_text("PatternPoints").to_lower().contains("points"), "and the points it would add (%s)" % _label_text("PatternPoints"))
		_check(win_spoken.contains("A pattern to try"), "the announcement includes the pattern")
		_set_setting(&"font_scale", &"font_scale", 2.0)
		_set_setting(&"high_contrast_mode", &"high_contrast", true)
		await _frames(3)
		var strip: Control = _find("PatternStrip") as Control
		var win_view: Rect2 = root.get_visible_rect()
		_check(strip != null and strip.get_global_rect().end.x <= win_view.size.x + 1.0 and strip.custom_minimum_size.y >= 70.0,
			"the pattern strip grows with the font and stays on screen (%s)" % str(strip.custom_minimum_size if strip != null else Vector2.ZERO))
		_set_setting(&"high_contrast_mode", &"high_contrast", false)
		_set_setting(&"font_scale", &"font_scale", 1.0)

	_section("what went wrong: 3-star win")
	var perfect: GameSession = _play_session(1, -1, false)
	_check(perfect != null and perfect.outcome == GameTypes.OUTCOME_WIN and perfect.stars == 3, "level 1's solution gets 3 stars")
	if perfect != null:
		await _navigate(&"level_complete", _analysed_params(perfect))
		_check(_label_text("NoMistakes") == "Nothing to note.", "a 3-star win says only 'Nothing to note.'")
		_check(_find("MistakesTitle") == null and _find("Mistake1") == null and _find("RetryMistakesButton") == null, "and nothing else")
		_check(_find("MissedPattern") == null and _find("PatternStrip") == null, "no 'A pattern to try' block on 3 stars")
	await _navigate(&"title", {})
	_check_screen(&"title", "TitleScreen")


func _test_fallbacks() -> void:
	_section("fallbacks and back")
	await _navigate(&"level_select", {})
	await _navigate(&"no_such_screen", {"a": 1})
	_check_screen(&"title", "TitleScreen")
	_check(_main.call(&"handle_back", false) == false, "back on the title screen does nothing (no quit)")
	await _navigate(&"level_select", {})
	_check(_main.call(&"handle_back", false) == true, "Main.handle_back works as the fallback")
	await _frames(3)
	_check_screen(&"title", "TitleScreen")
	# Several requests in one frame: the last one wins, nothing is left over.
	_events.emit_signal(&"navigate", &"level_select", {})
	_events.emit_signal(&"navigate", &"settings", {})
	_events.emit_signal(&"navigate", &"title", {})
	await _frames(3)
	_check_screen(&"title", "TitleScreen")


func _test_announcer() -> void:
	_section("announcer")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	_check(announcer != null and announcer.is_in_group(&"sr_announcer"), "the announcer is in the group 'sr_announcer'")
	if announcer == null:
		return
	_events.emit_signal(&"announce", "Test announcement one.")
	_check(announcer.get(&"last_announcement") == "Test announcement one.", "GameEvents.announce reaches the announcer")
	_check(announcer.call(&"is_toast_visible") == false, "no toast unless it is turned on")
	_set_setting(&"sr_announcements", &"sr_announcements", false)
	_events.emit_signal(&"announce", "Should be dropped.")
	_check(announcer.get(&"last_announcement") == "Test announcement one.", "announcements are dropped while the setting is off")
	_set_setting(&"sr_announcements", &"sr_announcements", true)
	await _frames(3)
	announcer.set(&"toast_enabled", true)
	_events.emit_signal(&"announce", "Test announcement two.")
	await _frames(3)
	var toast_label: Label = announcer.find_child("ToastLabel", true, false) as Label
	var timer: Timer = announcer.find_child("ToastTimer", true, false) as Timer
	_check(announcer.call(&"is_toast_visible") == true and toast_label != null and toast_label.text == "Test announcement two.", "the toast shows the last announcement")
	# CAPTIONS: a press drops what was said before it; what a moment says stands
	# together; and the next moment waits until this one could be read.
	_press_nothing()
	_check(announcer.call(&"is_toast_visible") == false, "a press takes the caption away")
	for line: String in ["Level 2: Downstream.", "New: tap a Kin to turn it.", "You are here: Empty cell, row 2, column 2."]:
		_events.emit_signal(&"announce", line)
	await _frames(3)
	_check(toast_label.text == "Level 2: Downstream. New: tap a Kin to turn it. You are here: Empty cell, row 2, column 2.", "a caption keeps every line of its moment ('%s')" % toast_label.text)
	_events.emit_signal(&"announce", "After this pulse chaos would be 75 percent.")
	await _frames(3)
	_check(toast_label.text.begins_with("Level 2: "), "what is said next waits ('%s')" % toast_label.text)
	timer.timeout.emit()
	_check(toast_label.text == "After this pulse chaos would be 75 percent." and announcer.call(&"is_toast_visible") == true, "and has its turn ('%s')" % toast_label.text)
	_press_nothing()
	_events.emit_signal(&"announce", "Kin placed.")
	await _frames(3)
	_check(toast_label.text == "Kin placed.", "the answer to a press is there at once ('%s')" % toast_label.text)
	var alone: float = timer.time_left
	_events.emit_signal(&"announce", "Kin facing down.")
	await _frames(3)
	_check(toast_label.text == "Kin placed." and alone > 3.0 and timer.time_left <= 2.0, "it goes sooner when something else is said (%.1f s, then %.1f s)" % [alone, timer.time_left])
	timer.timeout.emit()
	timer.timeout.emit()
	_check(announcer.call(&"is_toast_visible") == false, "and goes with its time")
	# The longest there is, on small windows and in large type: part by part, a
	# few lines at a time, nothing left out.
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Goals: O1: Observer for Amplitude and Frequency, row 4, column 7, needs 18 in total. ".repeat(5).strip_edges()
	var was: Vector2i = root.size
	for size: Vector2i in [Vector2i(390, 664), Vector2i(320, 460), Vector2i(1280, 720)]:
		for font_scale: float in [1.0, 2.0]:
			_set_setting(&"font_scale", &"font_scale", font_scale)
			root.size = size
			await _frames(4)
			_press_nothing()
			_events.emit_signal(&"announce", long_text)
			await _frames(4)
			var view: Rect2 = Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size)
			var parts: PackedStringArray = PackedStringArray()
			var wrong: PackedStringArray = PackedStringArray()
			while announcer.call(&"is_toast_visible") and parts.size() < 60:
				await _frames(1)
				var box: Rect2 = plate.get_global_rect()
				parts.append(toast_label.text)
				if not view.encloses(box) or toast_label.get_line_count() > 2 or toast_label.get_visible_line_count() < toast_label.get_line_count():
					wrong.append("'%s' %s, %d lines" % [toast_label.text, str(box), toast_label.get_line_count()])
				timer.timeout.emit()
			_check(wrong.is_empty() and " ".join(parts) == long_text, "a long caption in a window of %d x %d at font scale %.1f: %d parts of two lines at most, inside it (%s)" % [size.x, size.y, font_scale, parts.size(), str(wrong)])
	# The window gets narrower while one shows and more of it waits.
	_set_setting(&"font_scale", &"font_scale", 1.0)
	root.size = Vector2i(600, 900)
	await _frames(4)
	_press_nothing()
	_events.emit_signal(&"announce", long_text)
	await _frames(3)
	var first: String = toast_label.text
	root.size = Vector2i(320, 460)
	await _frames(4)
	var turned: Rect2 = plate.get_global_rect()
	_check(Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size).encloses(turned) and toast_label.get_line_count() <= 2 and first.begins_with(toast_label.text) and toast_label.text != first,
		"a caption fits the window again when that gets narrower ('%s' at %s)" % [toast_label.text, str(turned)])
	var rest: PackedStringArray = PackedStringArray()
	while announcer.call(&"is_toast_visible") and rest.size() < 60:
		rest.append(toast_label.text)
		timer.timeout.emit()
	_check(" ".join(rest).begins_with(long_text), "and the rest of it comes (%s)" % str(rest))
	# A word wider than the box is not cut in two: the type gets smaller.
	_set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(4)
	_press_nothing()
	_events.emit_signal(&"announce", "toegankelijkheidsinstellingen.")
	await _frames(3)
	var wide: float = toast_label.get_theme_font(&"font").get_string_size(toast_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, toast_label.get_theme_font_size(&"font_size")).x
	_check(toast_label.get_line_count() == 1 and wide <= toast_label.size.x and toast_label.get_theme_font_size(&"font_size") >= 12, "the longest word stays whole on the smallest window (%.0f px of %.0f)" % [wide, toast_label.size.x])
	_set_setting(&"font_scale", &"font_scale", 1.0)
	root.size = was
	await _frames(4)
	announcer.set(&"toast_enabled", false)
	_check(announcer.call(&"is_toast_visible") == false, "turning the toast off hides it")


## CAPTIONS: the box stands where it covers least of what can be pressed, so
## never on the button a screen is about, and not on a finger's row of the board.
func _test_caption_place() -> void:
	_section("where captions stand")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	announcer.set(&"toast_enabled", true)
	for size: Vector2i in [Vector2i(390, 664), Vector2i(360, 560), Vector2i(1280, 720)]:
		root.size = size
		await _frames(4)
		for place: Array in [
				[&"splash", ["ContinueButton"]],
				[&"title", ["PlayButton"]],
				[&"settings", ["BackButton", "Tabs"]],
				[&"game", ["HintButton", "TutorialButton", "RestartButton", "PulseButton", "OperatorTray"]],
				[&"lesson", ["SkipButton", "BackButton", "ReplayButton", "NextButton"]]]:
			var lesson: bool = place[0] == &"lesson"
			await _navigate(&"game" if lesson else place[0], {"level_number": 1} if lesson else {"level_number": 14} if place[0] == &"game" else {})
			if lesson:
				_screen().call(&"request_tutorial", &"key")
			elif place[0] == &"game":
				_screen().call(&"close_dialog")
			await _frames(6)
			_press_nothing()
			_events.emit_signal(&"announce", long_text)
			await _frames(4)
			var box: Rect2 = plate.get_global_rect()
			var covered: PackedStringArray = PackedStringArray()
			var within: Node = _screen().call(&"get_tutorial") if lesson else _screen()
			for node_name: String in place[1]:
				var control: Control = within.find_child(node_name, true, false) as Control
				if control == null or not control.is_visible_in_tree():
					covered.append("no %s" % node_name)
				elif control.get_global_rect().intersects(box):
					covered.append("%s %s" % [node_name, str(control.get_global_rect())])
			_check(plate.visible and Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size).encloses(box) and covered.is_empty(),
				"%d x %d, %s: the caption at %s covers none of its buttons (%s)" % [size.x, size.y, place[0], str(box), ", ".join(covered)])
	# The board's own sentence says the same moment in fewer words: it stays free.
	for window: Array in [[320, 460, 0], [360, 560, 0], [375, 553, 0], [390, 664, 0], [960, 540, 0], [1280, 720, 0], [568, 270, 1], [667, 325, 1], [752, 290, 1], [844, 390, 1]]:
		KeyHints.touch_override = window[2]
		(KeyHints.shared() as KeyHints).reset()
		root.size = Vector2i(window[0], window[1])
		await _frames(4)
		var hidden: PackedStringArray = PackedStringArray()
		for level: int in [1, 5, 14, 64]:
			await _navigate(&"game", {"level_number": level})
			_screen().call(&"close_dialog")
			await _frames(4)
			_press_nothing()
			_events.emit_signal(&"announce", long_text)
			await _frames(4)
			var help: Label = (_screen().get(&"_hud") as Node).call(&"help_label") as Label
			var drawn: Rect2 = help.get_global_rect()
			var high: float = 0.0
			for line: int in help.get_line_count():
				high += help.get_line_height(line)
			drawn.position.y += (drawn.size.y - high) * (0.5 if help.vertical_alignment == VERTICAL_ALIGNMENT_CENTER else 0.0)
			drawn.size.y = high
			if not plate.visible or help.text.is_empty() or drawn.intersects(plate.get_global_rect()):
				hidden.append("%d (%s under %s)" % [level, str(drawn), str(plate.get_global_rect())])
		_check(hidden.is_empty(), "%d x %d: the caption leaves the help sentence free (%s)" % [window[0], window[1], ", ".join(hidden)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, THE PLACE a screen names. The board in its wings (a phone held
## sideways, a low desktop window): the box lies on the head of the leading wing
## (the row of Levels and the level's name), in the window, on no cell, on
## nothing that is pressed in the other wing, and at the normal type it leaves
## the help sentence free. Testers on the live game (2026-12-26): a two-line
## caption lay over the board's first row, and a tap there only took it away.
func _test_caption_wings() -> void:
	_section("captions beside the board")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	_save.call(&"mark_all_tutorials_seen")
	announcer.set(&"toast_enabled", true)
	var every: Array = range(1, GameTypes.LEVEL_COUNT + 1)
	var some: Array = [1, 5, 9, 14, 35, 47, 64]
	for case: Array in [
			[568, 270, 1, &"en", every], [752, 290, 1, &"en", every], [870, 350, 1, &"en", every],
			[667, 325, 1, &"en", some], [750, 340, 1, &"en", some], [800, 360, 1, &"en", some], [844, 390, 1, &"en", some],
			[844, 390, 1, &"he", some], [960, 540, 0, &"en", some], [1280, 720, 0, &"en", [9, 35, 64]]]:
		KeyHints.touch_override = case[2]
		(KeyHints.shared() as KeyHints).reset()
		root.size = Vector2i(case[0], case[1])
		_settings.call(&"set_language", case[3])
		await _frames(4)
		var wrong: PackedStringArray = PackedStringArray()
		for level: int in case[4]:
			await _navigate(&"game", {"level_number": level})
			_screen().call(&"close_dialog")
			await _frames(4)
			for lines: int in [2, 1]:
				_press_nothing()
				_events.emit_signal(&"announce", long_text if lines == 2 else "Kin placed.")
				await _frames(4)
				var found: String = _wing_caption_fault(_screen() as Control, plate)
				if not found.is_empty():
					wrong.append("%d, %d line(s): %s" % [level, lines, found])
		_check(wrong.is_empty(), "%d x %d, %s, %d levels: a caption lies on the head of the leading wing, on no cell and no button of the other wing (%s)" % [case[0], case[1], case[3], (case[4] as Array).size(), "; ".join(wrong.slice(0, 6))])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	_settings.call(&"set_language", &"en")
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## What is wrong with the caption `plate` on `board`, laid out in wings ("" when
## nothing is).
func _wing_caption_fault(board: Control, plate: Control) -> String:
	var hud: Control = board.get(&"_hud") as Control
	var plan: Dictionary = hud.call(&"layout_plan")
	if StringName(plan.get(&"arrangement", &"")) != &"wings":
		return "the board is not in wings"
	if not plate.visible:
		return "no caption"
	var box: Rect2 = plate.get_global_rect()
	var view: Rect2 = Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size)
	if not view.encloses(box):
		return "the box %s leaves the window" % str(box)
	var help: Label = hud.call(&"help_label") as Label
	var drawn: Rect2 = _drawn_lines(help)
	var over_help: bool = not help.text.is_empty() and drawn.intersects(box)
	if over_help and box.end.y < drawn.end.y - 0.5 and drawn.end.y <= view.size.y - SrAnnouncer.CAPTION_TOP:
		return "the box %s covers a part of the help sentence %s" % [str(box), str(drawn)]
	# Higher than its share only to end under the help sentence.
	if box.size.y > view.size.y * SrAnnouncer.PLACE_SHARE + 0.5 and not (over_help and box.end.y <= drawn.end.y + 4.0):
		return "the box %s is higher than %.0f px, its share of the window" % [str(box), view.size.y * SrAnnouncer.PLACE_SHARE]
	var to_window: Transform2D = hud.get_global_transform()
	var wing: Rect2 = to_window * ((plan[&"rects"] as Dictionary)[&"wing_left"] as Rect2)
	var parts: Dictionary = plan[&"wing_parts"]
	var head: Rect2 = to_window * (parts[&"levels"] as Rect2)
	if parts.has(&"level_line"):
		head = head.merge(to_window * (parts[&"level_line"] as Rect2))
	head = Rect2(wing.position.x, head.position.y, wing.size.x, head.size.y)
	if not box.grow(0.5).encloses(head) or absf(box.size.x - wing.size.x) > 1.0:
		return "the box %s is not on the wing's head %s" % [str(box), str(head)]
	var level: RefCounted = board.get(&"level") as RefCounted
	var last: Vector2i = (level.get(&"grid_size") as Vector2i) - Vector2i.ONE
	var cells: Rect2 = (board.call(&"get_cell_rect", Vector2i.ZERO) as Rect2).merge(board.call(&"get_cell_rect", last) as Rect2)
	if box.intersects(cells):
		return "the box %s lies on the cells %s" % [str(box), str(cells)]
	var levels: Control = hud.get(&"menu_button") as Control
	for button: Control in board.find_children("*", "BaseButton", true, false):
		if button != levels and button.is_visible_in_tree() and button.get_global_rect().intersects(box):
			return "the box %s lies on %s %s" % [str(box), button.name, str(button.get_global_rect())]
	if is_equal_approx(float(_settings.get(&"font_scale")), 1.0) and over_help:
		return "the box %s lies on the help sentence %s" % [str(box), str(drawn)]
	return ""


## Where `label` draws its lines, in the window's coordinates.
func _drawn_lines(label: Label) -> Rect2:
	var drawn: Rect2 = label.get_global_rect()
	var high: float = 0.0
	for line: int in label.get_line_count():
		high += label.get_line_height(line)
	drawn.position.y += (drawn.size.y - high) * (0.5 if label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER else 0.0)
	drawn.size.y = high
	return drawn


## The parts of the caption on show, as its time goes: [text, type in px, lines].
func _caption_parts_shown(announcer: Node) -> Array[Array]:
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	var timer: Timer = announcer.find_child("ToastTimer", true, false) as Timer
	var parts: Array[Array] = []
	while plate.visible and parts.size() < 80:
		parts.append([words.text, words.get_theme_font_size(&"font_size"), words.get_line_count()])
		timer.timeout.emit()
	return parts


## CAPTIONS in a wing's head above the normal type (A PLACE OF ITS OWN, MORE
## LINES; ONE TYPE FOR ONE TEXT). The head is a narrow column: at font scale 2.0
## a level's opening came two to four words at a time, each part for two seconds
## at least, and the type went from 24 to 32 px and back from part to part
## (sceptic, 2026-12-29). The box has as many lines as its share of the window
## holds, so it reaches down over what the wing only tells; it stays whole in
## the window, on no cell and on no button but Levels, every part of a text has
## one type, and no word is lost.
func _test_caption_wings_large() -> void:
	_section("captions beside the board in large type")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	var timer: Timer = announcer.find_child("ToastTimer", true, false) as Timer
	var was: Vector2i = root.size
	_save.call(&"mark_all_tutorials_seen")
	announcer.set(&"toast_enabled", true)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	var cases: Array[Array] = []
	for size: Vector2i in [Vector2i(568, 270), Vector2i(752, 290), Vector2i(844, 390)]:
		for font_scale: float in [1.5, 2.0]:
			for language: StringName in [&"en", &"ru", &"he"]:
				cases.append([size, font_scale, language, false])
	cases.append([Vector2i(568, 270), 2.0, &"ru", true])
	for case: Array in cases:
		root.size = case[0]
		_set_setting(&"font_scale", &"font_scale", case[1])
		_set_setting(&"high_contrast_mode", &"high_contrast_mode", case[3])
		_settings.call(&"set_language", case[2])
		await _frames(4)
		var wrong: PackedStringArray = PackedStringArray()
		var most_lines: int = 0
		for level: int in [5, 35, 64]:
			await _navigate(&"game", {"level_number": level})
			_screen().call(&"close_dialog")
			await _frames(4)
			var board: Control = _screen() as Control
			# The level's own goal, twice: the language's own long words.
			var goal: String = str(board.call(&"goal_text"))
			_press_nothing()
			_events.emit_signal(&"announce", goal + " " + goal)
			await _frames(4)
			var said: String = str(announcer.get(&"last_announcement"))
			var parts: PackedStringArray = PackedStringArray()
			var types: Dictionary[int, bool] = {}
			while plate.visible and parts.size() < 80:
				await _frames(1)
				var found: String = _wing_caption_fault(board, plate)
				if found.is_empty() and words.get_visible_line_count() < words.get_line_count():
					found = "the box %s shows %d of %d lines" % [str(plate.get_global_rect()), words.get_visible_line_count(), words.get_line_count()]
				if found.is_empty() and not _caption_words_whole(words):
					found = "a word is cut in two at %d px" % words.get_theme_font_size(&"font_size")
				if not found.is_empty():
					wrong.append("%d, '%s': %s" % [level, words.text, found])
				parts.append(words.text)
				types[words.get_theme_font_size(&"font_size")] = true
				most_lines = maxi(most_lines, words.get_line_count())
				timer.timeout.emit()
			if " ".join(parts) != said:
				wrong.append("%d: its parts are not the text (%s)" % [level, " | ".join(parts)])
			if types.size() != 1:
				wrong.append("%d: the parts of one text have the types %s" % [level, str(types.keys())])
		var where: String = "%d x %d, font scale %.1f, %s%s" % [case[0].x, case[0].y, case[1], case[2], ", high contrast" if case[3] else ""]
		_check(wrong.is_empty(), "%s: a caption lies on the head of the leading wing, in the window, on no cell and no button but Levels, in one type, with every word (%s)" % [where, "; ".join(wrong.slice(0, 4))])
		_check(most_lines > SrAnnouncer.CAPTION_LINES and most_lines <= SrAnnouncer.PLACE_LINES_MOST, "%s: it has the lines its share of the window holds (%d at most)" % [where, most_lines])
	# The box gets narrower under a text on show, with no press: the lesson
	# closes over the wing. What is left of the text has a type for that width.
	root.size = Vector2i(568, 270)
	_set_setting(&"font_scale", &"font_scale", 2.0)
	_settings.call(&"set_language", &"ru")
	await _frames(4)
	await _navigate(&"game", {"level_number": 35})
	await _frames(4)
	var under: Control = _screen() as Control
	under.call(&"request_tutorial")
	await _frames(6)
	var long_goal: String = str(under.call(&"goal_text"))
	_press_nothing()
	_events.emit_signal(&"announce", long_goal + " " + long_goal)
	# Past the frames in which the box still asks for its place by itself.
	await _frames(SrAnnouncer.SETTLE_FRAMES + 4)
	var wide: float = words.custom_minimum_size.x
	var cut: PackedStringArray = PackedStringArray()
	var narrower: bool = false
	under.call(&"close_dialog")
	await _frames(4)
	timer.timeout.emit()
	while plate.visible and cut.size() < 80:
		await _frames(1)
		narrower = narrower or words.custom_minimum_size.x < wide - 1.0
		if not _caption_words_whole(words):
			cut.append("'%s' at %d px in %.0f px" % [words.text, words.get_theme_font_size(&"font_size"), words.custom_minimum_size.x])
		timer.timeout.emit()
	_check(narrower and cut.is_empty(), "the lesson closes under a caption: the rest of the text, in the wing, cuts no word in two (%s)" % "; ".join(cut.slice(0, 3)))
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_set_setting(&"high_contrast_mode", &"high_contrast_mode", false)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	_settings.call(&"set_language", &"en")
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## True when every word of the caption in `words` stands whole on a line.
func _caption_words_whole(words: Label) -> bool:
	return BalancedText.words_fit(words.text, words.get_theme_font(&"font"), words.get_theme_font_size(&"font_size"), words.custom_minimum_size.x)


## CAPTIONS, A TEXT CUT AGAIN. The window's width changes a little while a long
## text shows: what is left of it is cut as one text, as if it were said now. The
## part on screen was cut by itself, and its last words came as parts of their
## own: "... needs", "18", "in total." (sceptic, 2026-12-29).
func _test_caption_cut_again() -> void:
	_section("a caption cut again")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	_save.call(&"mark_all_tutorials_seen")
	announcer.set(&"toast_enabled", true)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	for pair: Array in [[Vector2i(752, 290), Vector2i(760, 300)], [Vector2i(844, 390), Vector2i(800, 360)], [Vector2i(760, 300), Vector2i(752, 290)]]:
		root.size = pair[0]
		await _frames(6)
		await _navigate(&"game", {"level_number": 35})
		_screen().call(&"close_dialog")
		await _frames(6)
		var board: Node = _screen()
		_press_nothing()
		_events.emit_signal(&"announce", long_text)
		await _frames(5)
		var width: float = plate.size.x
		root.size = pair[1]
		await _frames(8)
		var changed: bool = plate.visible and not is_equal_approx(plate.size.x, width)
		var again: PackedStringArray = PackedStringArray()
		for part: Array in _caption_parts_shown(announcer):
			again.append(part[0])
		_press_nothing()
		_events.emit_signal(&"announce", long_text)
		await _frames(5)
		var fresh: PackedStringArray = PackedStringArray()
		for part: Array in _caption_parts_shown(announcer):
			fresh.append(part[0])
		_check(_screen() == board and changed and " ".join(again) == long_text and again == fresh,
			"%s -> %s: a text on show is cut to the new width as one text (%s; said anew: %s)" % [str(pair[0]), str(pair[1]), " | ".join(again), " | ".join(fresh)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, THE PLACE a screen names. Settings writes what it says on a status
## line and the level list on a readout, and a caption lay half over them
## (testers on the live game, 2026-12-26). It lies on that line now and covers
## it whole, in the window, on no button that stays in its place.
func _test_caption_menus() -> void:
	_section("captions on a screen's own line")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	_save.set(&"unlock_all", true)
	announcer.set(&"toast_enabled", true)
	# The last ones in large type: these places are wide, so a caption keeps to
	# two lines there too (SRAnnouncer, MORE LINES).
	for case: Array in [[390, 664, 0, &"en", 1.0], [390, 664, 0, &"ru", 1.0], [360, 560, 0, &"en", 1.0], [1280, 720, 0, &"en", 1.0], [960, 540, 0, &"en", 1.0], [752, 290, 1, &"en", 1.0],
			[568, 270, 1, &"ru", 2.0], [752, 290, 1, &"en", 2.0], [390, 664, 0, &"en", 2.0], [960, 540, 0, &"en", 1.5], [960, 540, 0, &"en", 2.0]]:
		KeyHints.touch_override = case[2]
		(KeyHints.shared() as KeyHints).reset()
		root.size = Vector2i(case[0], case[1])
		_set_setting(&"font_scale", &"font_scale", case[4])
		_settings.call(&"set_language", case[3])
		await _frames(4)
		for place: Array in [[&"settings", "Footer"], [&"level_select", "Readout"]]:
			await _navigate(place[0], {})
			await _frames(10)
			var own: Control = _screen().find_child(place[1], true, false) as Control
			var line: Rect2 = own.get_global_rect() if own != null and own.is_visible_in_tree() else Rect2()
			for lines: int in [2, 1]:
				_press_nothing()
				_events.emit_signal(&"announce", long_text if lines == 2 else "Kin placed.")
				await _frames(6)
				var box: Rect2 = plate.get_global_rect()
				var view: Rect2 = Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size)
				var where: String = "%d x %d, %s, font scale %.1f, %s, %d line(s)" % [case[0], case[1], case[3], case[4], place[0], lines]
				var rows: int = (announcer.find_child("ToastLabel", true, false) as Label).get_line_count()
				_check(rows <= SrAnnouncer.CAPTION_LINES, "%s: two lines at most on a wide place (%d)" % [where, rows])
				var fixed: PackedStringArray = PackedStringArray()
				for button: Control in _screen().find_children("*", "BaseButton", true, false):
					if button.is_visible_in_tree() and not _on_a_page(button) and button.get_global_rect().intersects(box):
						fixed.append(String(button.name))
				_check(plate.visible and view.encloses(box) and fixed.is_empty(), "%s: the caption at %s is in the window and on no button that stays in its place (%s)" % [where, str(box), ", ".join(fixed)])
				if line.size.y >= 1.0:
					_check(box.grow(0.5).encloses(line) or not box.intersects(line), "%s: it covers the screen's own line whole or not at all (%s on %s)" % [where, str(box), str(line)])
				else:
					_check(case[1] < case[0], "%s: the screen has its own line (%s)" % [where, place[1]])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	_settings.call(&"set_language", &"en")
	_save.set(&"unlock_all", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, THE PLACE in Settings on a phone held sideways. Its footer has no
## height while it says nothing, and the box fell to the window's end, over five
## of the seven flags (sceptic, 2026-12-29). It lies on what a row only tells:
## on no control of any tab, in the window.
func _test_caption_settings_sideways() -> void:
	_section("captions in Settings on a phone held sideways")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	announcer.set(&"toast_enabled", true)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	for case: Array in [[844, 390, &"en", 1.0], [844, 390, &"he", 1.0], [844, 390, &"ru", 1.0], [870, 350, &"en", 1.0], [752, 290, &"en", 1.0], [667, 325, &"en", 1.0], [568, 270, &"en", 1.0],
			[844, 390, &"en", 2.0], [844, 390, &"he", 2.0], [752, 290, &"en", 1.5], [667, 325, &"ru", 2.0], [568, 270, &"en", 1.5], [568, 270, &"en", 2.0]]:
		root.size = Vector2i(case[0], case[1])
		_set_setting(&"font_scale", &"font_scale", case[3])
		_settings.call(&"set_language", case[2])
		await _frames(4)
		await _navigate(&"settings", {})
		await _frames(10)
		var wrong: PackedStringArray = PackedStringArray()
		for tab: StringName in [&"display", &"motion", &"sound", &"screen_reader", &"progress"]:
			_screen().call(&"select_tab", tab)
			await _frames(6)
			_press_nothing()
			_events.emit_signal(&"announce", long_text)
			await _frames(SrAnnouncer.SETTLE_FRAMES + 4)
			var box: Rect2 = plate.get_global_rect()
			var page: Rect2 = (_screen().get(&"_scroll") as Control).get_global_rect()
			if not plate.visible or not Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size).encloses(box):
				wrong.append("%s: no box in the window (%s)" % [tab, str(box)])
			for control: Control in _screen().find_children("*", "Control", true, false):
				if control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree() or control is ScrollContainer or control is ScrollBar:
					continue
				var seen: Rect2 = control.get_global_rect()
				if _on_a_page(control):
					seen = seen.intersection(page)
				if seen.intersection(box).get_area() > 1.0:
					wrong.append("%s: %s %s under %s" % [tab, control.name, str(seen), str(box)])
		_check(wrong.is_empty(), "%d x %d, %s, font scale %.1f: a caption covers no control of Settings (%s)" % [case[0], case[1], case[2], case[3], "; ".join(wrong)])
	# The first row a page shows stands right under the tabs, also when a finger
	# has moved the page: a box higher than the row reached up into them.
	for case: Array in [[568, 270, &"en", 1.0, &"motion"], [667, 325, &"en", 2.0, &"display"], [752, 290, &"en", 1.5, &"progress"], [752, 290, &"he", 1.5, &"progress"]]:
		root.size = Vector2i(case[0], case[1])
		_set_setting(&"font_scale", &"font_scale", case[3])
		_settings.call(&"set_language", case[2])
		await _frames(4)
		await _navigate(&"settings", {})
		await _frames(10)
		_screen().call(&"select_tab", case[4])
		await _frames(6)
		(_screen().get(&"_scroll") as ScrollContainer).scroll_vertical = 90
		await _frames(4)
		_press_nothing()
		_events.emit_signal(&"announce", long_text)
		await _frames(SrAnnouncer.SETTLE_FRAMES + 4)
		var over: PackedStringArray = PackedStringArray()
		var shown: Rect2 = (_screen().get(&"_scroll") as Control).get_global_rect()
		for button: Control in (_screen().get(&"_tab_buttons") as Array) + [_screen().get(&"_back_button")]:
			var seen: Rect2 = button.get_global_rect().intersection(shown) if _on_a_page(button) else button.get_global_rect()
			if button.is_visible_in_tree() and seen.intersection(plate.get_global_rect()).get_area() > 1.0:
				over.append("%s %s under %s" % [button.name, str(seen), str(plate.get_global_rect())])
		_check(plate.visible and over.is_empty(), "%d x %d, %s, font scale %.1f, %s, the page moved: a caption leaves the tabs and Back free (%s)" % [case[0], case[1], case[2], case[3], case[4], "; ".join(over)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	_settings.call(&"set_language", &"en")
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, THE PLACE in Settings, on every tab, on phones held sideways and
## upright and in a low window, at every type, with the page at its top, half way and at its end, with and
## without a status line: the box covers nothing that is pressed.
## `-- --settings-captions` runs this pass alone.
func _test_caption_settings_everywhere() -> void:
	_section("captions in Settings: no control is ever covered")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	announcer.set(&"toast_enabled", true)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	for window: Vector2i in [Vector2i(568, 270), Vector2i(667, 325), Vector2i(752, 290), Vector2i(844, 390), Vector2i(320, 460), Vector2i(360, 560), Vector2i(390, 664), Vector2i(960, 540)]:
		for scale: float in [1.0, 1.5, 2.0]:
			for code: StringName in [&"en", &"he", &"ru"]:
				root.size = window
				_set_setting(&"font_scale", &"font_scale", scale)
				_settings.call(&"set_language", code)
				await _frames(3)
				await _navigate(&"settings", {})
				await _frames(8)
				var wrong: PackedStringArray = PackedStringArray()
				for tab: StringName in [&"display", &"motion", &"sound", &"screen_reader", &"progress"]:
					_screen().call(&"select_tab", tab)
					await _frames(5)
					var scroll: ScrollContainer = _screen().get(&"_scroll") as ScrollContainer
					for status: String in ["", "Text size 1.5."]:
						(_screen().get(&"_status_label") as Label).text = status
						_screen().call(&"_status_room")
						await _frames(4)
						var last: float = scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page
						for share: float in [-1.0, 0.0, 0.5, 1.0]:
							if share >= 0.0:
								scroll.scroll_vertical = roundi(last * share)
							await _frames(2)
							_press_nothing()
							_events.emit_signal(&"announce", long_text)
							await _frames(SrAnnouncer.WAIT_FRAMES + 3)
							var hidden: PackedStringArray = _under_box(plate)
							if not hidden.is_empty():
								wrong.append("%s at %.1f%s: %s" % [tab, share, " with a status line" if status != "" else "", ", ".join(hidden)])
				_check(wrong.is_empty(), "%d x %d, %s, font scale %.1f: a caption covers no control (%d: %s)" % [window.x, window.y, code, scale, wrong.size(), " | ".join(wrong)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	_settings.call(&"set_language", &"en")
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, THE PLACE on a stacked board: on every level and every upright
## phone, at every type, the box lies on no button, on no cell, and at the normal
## type off the help sentence. Part of `-- --settings-captions`.
func _test_caption_stacked() -> void:
	_section("captions over the stacked board")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var long_text: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4).strip_edges()
	var was: Vector2i = root.size
	_save.call(&"mark_all_tutorials_seen")
	announcer.set(&"toast_enabled", true)
	for case: Array in [[320, 460, 1], [360, 560, 1], [375, 553, 1], [390, 664, 1], [430, 740, 1], [768, 1024, 1], [820, 1180, 1], [1280, 720, 0], [1024, 768, 0]]:
		KeyHints.touch_override = case[2]
		(KeyHints.shared() as KeyHints).reset()
		for scale: float in [1.0, 1.5, 2.0]:
			root.size = Vector2i(case[0], case[1])
			_set_setting(&"font_scale", &"font_scale", scale)
			await _frames(4)
			var wrong: PackedStringArray = PackedStringArray()
			for level: int in range(1, 65) if scale == 1.0 and case[1] != 720 and case[1] != 768 else [1, 5, 14, 35, 44, 60, 64]:
				await _navigate(&"game", {"level_number": level})
				_screen().call(&"close_dialog")
				await _frames(3)
				var hud: Control = _screen().get(&"_hud") as Control
				if hud.call(&"arrangement") != &"stacked":
					continue
				_press_nothing()
				_events.emit_signal(&"announce", long_text)
				await _frames(SrAnnouncer.WAIT_FRAMES + 3)
				var box: Rect2 = plate.get_global_rect()
				if not plate.visible or not Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size).encloses(box):
					wrong.append("%d: no box in the window" % level)
				var layer: Control = _screen().get(&"_path_layer") as Control
				if layer.get_global_rect().intersection(box).get_area() > 1.0:
					wrong.append("%d: on the cells" % level)
				for button: Control in hud.find_children("*", "BaseButton", true, false):
					if button.is_visible_in_tree() and button.get_global_rect().intersection(box).get_area() > 1.0:
						wrong.append("%d: on %s" % [level, button.name])
				var gauge: Control = hud.get(&"entropy_gauge") as Control
				if gauge != null and gauge.is_visible_in_tree() and gauge.get_global_rect().intersection(box).get_area() > 1.0:
					wrong.append("%d: on the gauge" % level)
				if scale == 1.0 and (hud.call(&"help_lines") as Rect2).intersection(box).get_area() > 1.0:
					wrong.append("%d: on the help sentence" % level)
			_check(wrong.is_empty(), "%d x %d, font scale %.1f: a caption over the board covers nothing that is pressed (%d: %s)" % [case[0], case[1], scale, wrong.size(), ", ".join(wrong)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## The board's banner (a wave's points, a combo) stands over the same lines: a
## caption that is there goes out of its way. Part of `-- --settings-captions`.
func _test_caption_off_the_banner() -> void:
	_section("captions and the wave's banner")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var was: Vector2i = root.size
	announcer.set(&"toast_enabled", true)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	for window: Vector2i in [Vector2i(320, 460), Vector2i(360, 560), Vector2i(375, 635), Vector2i(390, 664), Vector2i(402, 679), Vector2i(768, 1024)]:
		for scale: float in [1.0, 1.5]:
			root.size = window
			_set_setting(&"font_scale", &"font_scale", scale)
			await _frames(4)
			var wrong: PackedStringArray = PackedStringArray()
			for level: int in [14, 29, 38, 44]:
				await _navigate(&"game", {"level_number": level})
				var board: Control = _screen() as Control
				board.call(&"close_dialog")
				await _frames(3)
				_press_nothing()
				_events.emit_signal(&"announce", "Wave 1 of 4 finished in 5 seconds. Score 430. Observer: 9 of 40.")
				await _frames(SrAnnouncer.WAIT_FRAMES + SrAnnouncer.SETTLE_FRAMES + 3)
				board.call(&"_show_banner", PackedStringArray(["Wave 1: +430", "PERFECT WAVE"]), Color.WHITE, 5.0)
				await _frames(4)
				var banner: Control = board.get(&"_banner_holder") as Control
				var box: Rect2 = plate.get_global_rect()
				var over: Rect2 = banner.get_global_rect()
				if not banner.visible or not plate.visible or not Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size).encloses(box):
					wrong.append("%d: banner %s, box %s %s" % [level, banner.visible, plate.visible, str(box)])
				elif over.intersection(box).get_area() > over.get_area() * 0.2:
					wrong.append("%d: %s lies under %s" % [level, str(over), str(box)])
			_check(wrong.is_empty(), "%d x %d, font scale %.1f: a caption leaves the wave's banner to be read (%s)" % [window.x, window.y, scale, "; ".join(wrong)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## What of the screen's controls, as far as they show, lies under the box; "no
## box in the window" where it does not stand whole.
func _under_box(plate: Control) -> PackedStringArray:
	var hidden: PackedStringArray = PackedStringArray()
	var box: Rect2 = plate.get_global_rect()
	if not plate.visible or not Rect2(Vector2.ZERO, plate.get_viewport().get_visible_rect().size).encloses(box):
		hidden.append("no box in the window")
	var page: Rect2 = (_screen().get(&"_scroll") as Control).get_global_rect()
	for control: Control in _screen().find_children("*", "Control", true, false):
		if control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree() or control is ScrollContainer or control is ScrollBar:
			continue
		var seen: Rect2 = control.get_global_rect()
		if _on_a_page(control):
			seen = seen.intersection(page)
		if seen.intersection(box).get_area() > 1.0:
			hidden.append("%s %s" % [control.name, str(seen)])
	return hidden


## OVERTAKEN, A NEWER VALUE. Every step of a held arrow says the slider's value;
## the captions of the old ones waited in line and played for 30 s (sceptic,
## 2026-12-29). The newest takes the place of the one before it, and the lines
## of others stay.
func _test_caption_newer_value() -> void:
	_section("a slider's newer value")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	announcer.set(&"toast_enabled", true)
	await _navigate(&"settings", {})
	for pair: Array in [["MusicSlider", &"sound"], ["FontScaleSlider", &"display"]]:
		_screen().call(&"select_tab", pair[1])
		await _frames(3)
		var slider: HSlider = _screen().get(&"_music_slider" if pair[1] == &"sound" else &"_font_slider") as HSlider
		slider.value = slider.min_value
		await _frames(3)
		_press_nothing()
		var heard: Array[String] = []
		var listen: Callable = func(text: String) -> void: heard.append(text)
		announcer.connect(&"announced", listen)
		for gap: int in [1, 4]:
			for step: int in 5:
				slider.value += slider.step
				await _frames(gap)
		await _frames(3)
		announcer.disconnect(&"announced", listen)
		var shown: PackedStringArray = PackedStringArray()
		for part: Array in _caption_parts_shown(announcer):
			shown.append(part[0])
		_check(heard.size() >= 6 and " ".join(shown) == heard[-1], "%s: of %d steps, all spoken, the caption has the newest value alone (%s; the last said '%s')" % [pair[0], heard.size(), " | ".join(shown), heard[-1] if not heard.is_empty() else ""])
		# Behind another line only the value changes.
		_press_nothing()
		_events.emit_signal(&"announce", "Kin placed.")
		await _frames(3)
		for step: int in 3:
			slider.value -= slider.step
			await _frames(4)
		var last: String = String(announcer.get(&"last_announcement"))
		shown.clear()
		for part: Array in _caption_parts_shown(announcer):
			shown.append(part[0])
		_check(" ".join(shown) == "Kin placed. " + last and not plate.visible, "%s: another line keeps its turn before it (%s)" % [pair[0], " | ".join(shown)])
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	words.text = ""
	await _frames(3)
	await _navigate(&"title", {})


## True for a control on a page that scrolls.
func _on_a_page(control: Control) -> bool:
	var holder: Node = control.get_parent()
	while holder != null:
		if holder is ScrollContainer:
			return true
		holder = holder.get_parent()
	return false


## CAPTIONS: the box hides what lies under it, so a press on it only takes it
## away. One as quick as the next tap of a row was meant for what stood there
## before the box did.
func _test_caption_press() -> void:
	_section("a press on a caption")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var was: Vector2i = root.size
	root.size = Vector2i(390, 664)
	await _navigate(&"game", {"level_number": 14})
	_screen().call(&"close_dialog")
	await _frames(4)
	announcer.set(&"toast_enabled", true)
	var button: BaseButton = _screen().find_child("SettingsButton", true, false) as BaseButton
	# The board names a place off every button; without it the box lies at the
	# window's end, on this one (as in a lesson).
	_screen().remove_from_group(&"caption_place")
	for by_finger: bool in [true, false]:
		_press_nothing()
		_events.emit_signal(&"announce", "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4))
		await create_timer(0.7).timeout
		var under: Rect2 = button.get_global_rect().intersection(plate.get_global_rect())
		await _press_at(under.get_center(), by_finger)
		_check(under.has_area() and not plate.visible and _screen_id() == &"game",
			"a press (%s) on a caption over Settings only takes it away (the box %s, screen '%s')" % ["finger" if by_finger else "mouse", "shows" if plate.visible else "is gone", _screen_id()])
		if _screen_id() != &"game":
			break
	if _screen_id() == &"game":
		_press_nothing()
		_events.emit_signal(&"announce", "Kin placed on row 2, column 2, facing right. 0 left. Observer: 2 of 2 after the pulse.")
		await _frames(3)
		var there: bool = plate.visible and plate.get_global_rect().intersects(button.get_global_rect())
		await _press_at(button.get_global_rect().intersection(plate.get_global_rect()).get_center(), true)
		_check(there and _screen_id() == &"settings", "the next tap of a row goes to what stood there before the caption (screen '%s')" % _screen_id())
	# A cell takes the finger's own press, not the mouse's that the engine makes.
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	root.size = Vector2i(752, 290)
	await _frames(4)
	await _navigate(&"game", {"level_number": 5})
	# A board in its wings keeps captions off its cells (A PLACE OF ITS OWN).
	# These rules must hold wherever a box does lie on one, so this board
	# names no place and the box stands at the window's end, over its first row.
	_screen().remove_from_group(&"caption_place")
	await _frames(4)
	var board: Control = _screen()
	var grid: RefCounted = (board.get(&"session") as RefCounted).get(&"grid") as RefCounted
	var cell: Vector2i = Vector2i(-1, -1)
	for later: bool in [false, true]:
		_press_nothing()
		_events.emit_signal(&"announce", "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4))
		await create_timer(0.7).timeout
		if cell.x < 0:
			for x: int in (board.get(&"level") as RefCounted).get(&"grid_size").x:
				if bool(grid.call(&"is_free", Vector2i(x, 0))) and plate.get_global_rect().has_point((board.call(&"get_cell_rect", Vector2i(x, 0)) as Rect2).get_center()):
					cell = Vector2i(x, 0)
		if later:
			_press_nothing()
			await create_timer(0.4).timeout
		await _press_at((board.call(&"get_cell_rect", cell) as Rect2).get_center(), true)
		_check(cell.x >= 0 and int(grid.call(&"operator_count")) == (1 if later else 0),
			"a finger on %s places %s (cell %s)" % ["the cell itself" if later else "a caption over a cell", "a piece" if later else "nothing", str(cell)])
	# A finger that rests on the box takes nothing from another one.
	var two_lines: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(4)
	var at: Vector2 = (board.call("get_cell_rect", cell) as Rect2).get_center()
	var facing: Callable = func() -> Vector2i: return (grid.call(&"get_operator", cell) as RefCounted).get(&"dir")
	var turned: Vector2i = facing.call()
	_press_nothing()
	_events.emit_signal(&"announce", two_lines)
	await create_timer(0.7).timeout
	await _finger(at + Vector2(30.0, 0.0), true, 0)
	await create_timer(0.4).timeout
	await _finger(at, true, 1)
	await _finger(at, false, 1)
	await _finger(at + Vector2(30.0, 0.0), false, 0)
	_check(facing.call() != turned, "a finger that rests where the caption was leaves the cell to another one")
	# The box went by itself, and a tap beside it brought another one: the next
	# tap of the row goes to what stood there before.
	turned = facing.call()
	_events.emit_signal(&"announce", two_lines)
	await create_timer(0.7).timeout
	while plate.visible:
		(announcer.find_child("ToastTimer", true, false) as Timer).timeout.emit()
	_press_nothing()
	_events.emit_signal(&"announce", two_lines)
	await _frames(3)
	var over: bool = plate.visible and plate.get_global_rect().has_point(at)
	await _press_at(at, true)
	_check(over and facing.call() != turned, "the next tap of a row acts under a caption that came after another one went")
	# The right button takes a piece away; twice on the box it takes nothing.
	_press_nothing()
	_events.emit_signal(&"announce", two_lines)
	await create_timer(0.7).timeout
	over = plate.get_global_rect().has_point(at)
	for click: int in 2:
		await _press_at(at, false, MOUSE_BUTTON_RIGHT)
	_check(over and not plate.visible and grid.call(&"get_operator", cell) != null, "a double right click on a caption over a piece leaves the piece there")
	# The wheel moves what is under the box: no press on it.
	_events.emit_signal(&"announce", "Observer for Amplitude, row 4, column 7, needs 18 in total.")
	await create_timer(0.7).timeout
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = plate.get_global_rect().get_center()
	var taken: bool = bool(announcer.call(&"player_acts", wheel))
	await _frames(1)
	_check(not taken and not plate.visible, "the wheel over a caption takes it away and still turns the page")
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, A PRESS, where the game itself puts the box over something that is
## pressed: on a board in its wings it lies on the Levels button. One that was
## seen is taken away by the first press, and the board stays; the next press
## opens the level list. A press on one that has only just come goes to Levels.
func _test_caption_levels() -> void:
	_section("a press on a caption over Levels")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var was: Vector2i = root.size
	_save.call(&"mark_all_tutorials_seen")
	announcer.set(&"toast_enabled", true)
	for window: Array in [[752, 290, true], [960, 540, false]]:
		var by_finger: bool = window[2]
		KeyHints.touch_override = 1 if by_finger else 0
		(KeyHints.shared() as KeyHints).reset()
		root.size = Vector2i(window[0], window[1])
		await _frames(4)
		for seen: bool in [true, false]:
			await _navigate(&"game", {"level_number": 5})
			_screen().call(&"close_dialog")
			await _frames(6)
			var board: Control = _screen() as Control
			var hud: Control = board.get(&"_hud") as Control
			var levels: Control = hud.get(&"menu_button") as Control
			var at: Vector2 = levels.get_global_rect().get_center()
			var where: String = "%d x %d, %s" % [window[0], window[1], "finger" if by_finger else "mouse"]
			_press_nothing()
			await _frames(2)
			_events.emit_signal(&"announce", "Kin placed. Tap it to turn.")
			await _frames(5)
			var over: bool = StringName((hud.call(&"layout_plan") as Dictionary).get(&"arrangement", &"")) == &"wings" and plate.visible and plate.get_global_rect().has_point(at)
			_check(over, "%s: the caption %s lies on Levels %s" % [where, str(plate.get_global_rect()), str(levels.get_global_rect())])
			if not seen:
				await _press_at(at, by_finger)
				_check(_screen_id() == &"level_select", "%s: a press on a caption that has only just come goes to Levels (screen '%s')" % [where, _screen_id()])
				continue
			await create_timer(SrAnnouncer.BOX_SEEN_SEC + 0.2).timeout
			await _press_at(at, by_finger)
			_check(not plate.visible and _screen() == board, "%s: the first press on a caption that was seen only takes it away (the box %s, screen '%s')" % [where, "shows" if plate.visible else "is gone", _screen_id()])
			await create_timer(0.5).timeout
			if _screen() == board:
				await _press_at(at, by_finger)
			_check(_screen_id() == &"level_select", "%s: the next press opens the level list (screen '%s')" % [where, _screen_id()])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS: what the game has left behind is not shown any more: another
## screen's words, those of a wave that is over, and a time that has passed.
## And a list that is open is a window of its own: a press in it counts too.
func _test_caption_overtaken() -> void:
	_section("captions the game has overtaken")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	var timer: Timer = announcer.find_child("ToastTimer", true, false) as Timer
	var old: String = "Observer for Amplitude, row 4, column 7, needs 18 in total. ".repeat(6).strip_edges()
	var was: Vector2i = root.size
	announcer.set(&"toast_enabled", true)
	_events.emit_signal(&"announce", old)
	await _frames(3)
	await _navigate(&"level_select")
	await _frames(3)
	_check(plate.visible and String(announcer.get(&"last_announcement")).begins_with(words.text), "a new screen's own words come at once ('%s')" % words.text)
	for at_once: bool in [false, true]:
		_press_nothing()
		_events.emit_signal(&"announce", old)
		if not at_once:
			await _frames(3)
		_events.emit_signal(&"pulse_started", 0)
		_events.emit_signal(&"announce", "Pulse started.")
		await _frames(3)
		var now: String = words.text
		timer.timeout.emit()
		_check(now == "Pulse started." and not plate.visible, "a pulse leaves what was said %s it behind ('%s', then '%s')" % ["in the frame of" if at_once else "before", now, words.text if plate.visible else ""])
	# The countdown's last seconds: at once or not at all.
	for other: String in ["on the screen", "of the same moment", ""]:
		await _navigate(&"game", {"level_number": 15})
		_screen().call(&"close_dialog")
		await _frames(3)
		var pacer: Node = _screen().get_node(^"WavePacer")
		pacer.set_process(false)
		_press_nothing()
		if not other.is_empty():
			_events.emit_signal(&"announce", "Kin placed.")
		if other == "on the screen":
			await _frames(3)
		pacer.call(&"step", 0.1)
		pacer.call(&"step", float((pacer.get(&"clock") as RefCounted).call(&"seconds_left")) - 10.0)
		await _frames(3)
		var said: String = String(pacer.get(&"last_spoken"))
		var shown: String = words.text if plate.visible else ""
		timer.timeout.emit()
		var later: String = words.text if plate.visible else ""
		_check(said.contains("left before") and shown == (said if other.is_empty() else "Kin placed.") and later.is_empty(),
			"'%s' %s ('%s', then '%s')" % [said, "shows at once when nothing else does" if other.is_empty() else "does not wait for another line %s" % other, shown, later])
	# A held key's repeats leave its answer there.
	_events.emit_signal(&"announce", "Kin facing down.")
	await _frames(3)
	var held: InputEventKey = InputEventKey.new()
	held.keycode = KEY_F13
	held.physical_keycode = KEY_F13
	held.pressed = true
	held.echo = true
	root.push_input(held)
	_check(plate.visible, "the repeats of a held key leave the answer to it there")
	# A press in an open list, on the board and in Settings.
	held.echo = false
	held.keycode = KEY_DOWN
	held.physical_keycode = KEY_DOWN
	for list: String in ["LanguagePicker", "ColorBlindOption"]:
		if list == "ColorBlindOption":
			await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
		_press_nothing()
		var holder: Control = _find(list) as Control
		holder.call(&"show_popup" if holder is OptionButton else &"open_popup")
		await _frames(2)
		_events.emit_signal(&"announce", "The list is open.")
		await _frames(3)
		var there: bool = plate.visible and not root.get_embedded_subwindows().is_empty()
		root.push_input(held)
		_check(there and not plate.visible, "a key in an open list (%s) takes the caption away" % list)
		for window: Window in root.get_embedded_subwindows():
			window.hide()
	# In Hebrew a caption runs right to left whatever its first letter is.
	_settings.call(&"set_language", &"he")
	await _frames(4)
	_press_nothing()
	_events.emit_signal(&"announce", "Kin \u05d1\u05e9\u05d5\u05e8\u05d4 3.")
	await _frames(3)
	_check(words.text_direction == Control.TEXT_DIRECTION_RTL, "a Hebrew caption that begins with a Latin name runs right to left")
	_settings.call(&"set_language", &"en")
	await _frames(4)
	_press_nothing()
	_events.emit_signal(&"announce", "Kin placed.")
	await _frames(3)
	_check(words.text_direction == Control.TEXT_DIRECTION_LTR, "an English one left to right")
	# The result screen fits itself for a few frames; the box then stands where
	# the way on is free.
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 2.0)
	root.size = Vector2i(752, 290)
	await _frames(4)
	await _navigate(&"game", {"level_number": 14})
	_screen().call(&"close_dialog")
	var tries: int = 0
	while _screen_id() == &"game" and tries < 20:
		tries += 1
		if not bool(_screen().call(&"is_replaying")) and not bool(_screen().call(&"is_ending")):
			_screen().call(&"start_pulse")
		else:
			_screen().call(&"skip_replay")
		await _frames(1)
	await _frames(14)
	var retry: Control = _find("RetryButton") as Control
	_check(_screen_id() == &"level_complete" and plate.visible and retry != null and not plate.get_global_rect().intersects(retry.get_global_rect()),
		"752 x 290, large type: the first caption of a lost level (%s) leaves Retry free (%s)" % [str(plate.get_global_rect()), str(retry.get_global_rect()) if retry != null else "no Retry"])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS: a window that turns opens its screen again, and that says itself
## anew. What was said before it is over; but a goal nobody could read to its
## end comes again.
func _test_caption_turned() -> void:
	_section("captions when the phone turns")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	var timer: Timer = announcer.find_child("ToastTimer", true, false) as Timer
	var was: Vector2i = root.size
	_save.call(&"mark_tutorial_seen", 64)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	announcer.set(&"toast_enabled", true)
	for goal: String in ["waits", "is on the screen", "was read", "was cut by a press"]:
		root.size = Vector2i(752, 290)
		await _frames(4)
		_press_nothing()
		await _navigate(&"game", {"level_number": 64})
		await _frames(6)
		var sideways: Node = _screen()
		var advised: bool = bool(sideways.call(&"is_upright_line_shown"))
		while plate.visible and (goal == "was read" or goal == "is on the screen" and not words.text.contains("percent")):
			timer.timeout.emit()
		var there: bool = words.text.contains("percent") if goal == "is on the screen" else plate.visible == (goal == "waits")
		if goal == "was cut by a press":
			# The first part is on the screen and the goal still waits.
			there = plate.visible and not words.text.contains("Goal:")
			_press_nothing()
			await _frames(2)
			there = there and not plate.visible
		_events.emit_signal(&"announce", "One more tap sends the wave.")
		await _frames(3)
		root.size = Vector2i(390, 664)
		await _frames(6)
		_events.emit_signal(&"announce", "Follow me.")
		await _frames(3)
		var after: PackedStringArray = PackedStringArray()
		while plate.visible and after.size() < 40:
			after.append(words.text)
			timer.timeout.emit()
		var all: String = " ".join(after)
		var where: String = "the goal %s" % goal
		_check(there and advised and _screen() != sideways and all.begins_with("Level 64: ") and all.count("Level 64: ") == 1, "%s: the board that opens again says itself (%s)" % [where, " | ".join(after)])
		var times: int = 0 if goal == "was read" else 1
		_check(all.count("Goal: Observer") == times and all.count("Chaos must end in the Equilibrium zone") == times, "%s: it comes %s" % [where, "again" if times == 1 else "no second time"])
		_check(not all.contains("Turn your phone") and not all.contains("One more tap"), "%s: nothing that was said before the turn" % where)
		_check(all.contains("Follow me."), "%s: and what the board says right after it" % where)
	# With the captions off a press cuts nothing: the goal was heard.
	announcer.set(&"toast_enabled", false)
	root.size = Vector2i(752, 290)
	await _frames(4)
	await _navigate(&"game", {"level_number": 64})
	await _frames(6)
	_press_nothing()
	await _frames(2)
	var heard: PackedStringArray = PackedStringArray()
	var listen: Callable = func(text: String) -> void: heard.append(text)
	announcer.connect(&"announced", listen)
	root.size = Vector2i(390, 664)
	await _frames(8)
	announcer.disconnect(&"announced", listen)
	_check(not heard.is_empty() and not " ".join(heard).contains("Goal:"), "captions off: the board that opens again does not say its goal twice (%s)" % " | ".join(heard))
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS, A PRESS: the goal that the first tap cut comes again after a turn of
## the phone however many taps followed. One round of the tap cycle on a cell,
## four more taps, pushed it out of what was remembered (sceptic, 2026-12-29).
func _test_caption_many_presses() -> void:
	_section("a goal cut by a press, then more presses, then a turn")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	var was: Vector2i = root.size
	_save.call(&"mark_all_tutorials_seen")
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	announcer.set(&"toast_enabled", true)
	for case: Array in [[20, 5], [20, 6], [64, 5], [20, 13]]:
		var level: int = case[0]
		var taps: int = case[1]
		root.size = Vector2i(752, 290)
		await _frames(4)
		_press_nothing()
		await _navigate(&"game", {"level_number": level})
		await _frames(6)
		var board: Control = _screen() as Control
		var goal: String = str(board.call(&"goal_text"))
		var waits: bool = plate.visible and not words.text.contains(goal.left(12))
		var grid: RefCounted = (board.get(&"session") as RefCounted).get(&"grid") as RefCounted
		var size: Vector2i = (board.get(&"level") as RefCounted).get(&"grid_size")
		var cell: Vector2i = Vector2i(-1, -1)
		for y: int in size.y:
			for x: int in size.x:
				if cell.x < 0 and bool(grid.call(&"is_free", Vector2i(x, y))):
					cell = Vector2i(x, y)
		var at: Vector2 = (board.call(&"get_cell_rect", cell) as Rect2).get_center()
		# A person's pace: what each tap says has only just come when the next
		# one takes it away.
		for tap: int in taps:
			await _finger(at, true, 0)
			await _finger(at, false, 0)
			await create_timer(0.3).timeout
		await create_timer(0.6).timeout
		root.size = Vector2i(390, 664)
		await _frames(8)
		var after: PackedStringArray = PackedStringArray()
		for part: Array in _caption_parts_shown(announcer):
			after.append(part[0])
		var all: String = " ".join(after)
		_check(waits and cell.x >= 0 and _screen() != board and all.count(goal) == 1,
			"level %d, %d taps on a cell, then a turn: the goal the first tap cut is said again (%s)" % [level, taps, all.left(220)])
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## CAPTIONS: a change of language opens the board again, as a turn does. A goal
## that a press cut comes again, in the new language; the board asked for it in
## the new words while the old ones had been cut (sceptic, 2026-12-29). One that
## was read to its end is not said twice.
func _test_caption_language() -> void:
	_section("a goal cut by a press, then another language")
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	var plate: Control = announcer.find_child("Toast", true, false) as Control
	var words: Label = announcer.find_child("ToastLabel", true, false) as Label
	var timer: Timer = announcer.find_child("ToastTimer", true, false) as Timer
	var was: Vector2i = root.size
	_save.call(&"mark_tutorial_seen", 64)
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	announcer.set(&"toast_enabled", true)
	root.size = Vector2i(752, 290)
	await _frames(4)
	for goal: String in ["was cut by a press", "was read"]:
		_press_nothing()
		await _navigate(&"game", {"level_number": 64})
		await _frames(6)
		var english: Node = _screen()
		var english_goal: String = str(english.call(&"goal_text"))
		var there: bool = plate.visible and not words.text.contains("Goal:")
		if goal == "was read":
			while plate.visible:
				timer.timeout.emit()
		else:
			_press_nothing()
			await _frames(2)
		there = there and not plate.visible
		# The real path: SettingsManager -> Main._reload_for_language().
		_settings.call(&"set_language", &"nl")
		await _frames(10)
		var dutch_goal: String = str(_screen().call(&"goal_text"))
		var after: PackedStringArray = PackedStringArray()
		for part: Array in _caption_parts_shown(announcer):
			after.append(part[0])
		var all: String = " ".join(after)
		var times: int = 1 if goal == "was cut by a press" else 0
		_check(there and _screen() != english and dutch_goal != english_goal and dutch_goal.begins_with("Doel") and all.count(dutch_goal) == times and not all.contains("Goal:"),
			"the goal %s, then Dutch: the board that opens again says its goal %s (%s)" % [goal, "in Dutch" if times == 1 else "no second time", all.left(260)])
		_check(all.contains("Taal: Nederlands"), "the goal %s: and the language is named" % goal)
		_settings.call(&"set_language", &"en")
		await _frames(10)
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_press_nothing()
	announcer.set(&"toast_enabled", false)
	root.size = was
	await _frames(4)
	await _navigate(&"title", {})


## A press at `at` of the view and its lift, by a finger or by a button of the
## mouse.
func _press_at(at: Vector2, by_finger: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		if by_finger:
			await _finger(at, down, 0)
			continue
		var mouse: InputEventMouseButton = InputEventMouseButton.new()
		mouse.button_index = button
		mouse.pressed = down
		mouse.position = at
		mouse.global_position = at
		mouse.button_mask = (1 << (button - 1)) if down else 0
		root.push_input(mouse, true)
		await _frames(2)
	await _frames(4)


## The finger `index` goes down or up at `at` of the view. The engine makes the
## mouse's events from the first one, as on a phone.
func _finger(at: Vector2, down: bool, index: int) -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = root.get_final_transform() * at
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await _frames(2)


## A key no screen has a use for.
func _press_nothing() -> void:
	for down: bool in [true, false]:
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = KEY_F13
		key.keycode = KEY_F13
		key.pressed = down
		root.push_input(key)


## The consent dialog fits `view`: the panel and every button are on screen,
## the buttons are 44 px tall and the text is not cut.
func _consent_fits(dialog: Control, view: Rect2, where: String) -> void:
	var panel: Control = dialog.find_child("ConsentPanel", true, false) as Control
	var inside: bool = panel != null and view.grow(0.5).encloses(panel.get_global_rect())
	var whole: bool = true
	for text_name: String in ["ConsentBody", "ConsentDetail", "ConsentLink"]:
		var text: Label = dialog.find_child(text_name, true, false) as Label
		if text == null or (text.is_visible_in_tree() and text.size.y + 0.5 < text.get_combined_minimum_size().y):
			whole = false
	var tall: bool = not (dialog.get(&"buttons") as Array).is_empty()
	for button: Button in dialog.get(&"buttons"):
		if button == null or button.size.y < 44.0 or not view.grow(0.5).encloses(button.get_global_rect()) \
				or not panel.get_global_rect().grow(0.5).encloses(button.get_global_rect()):
			tall = false
	_check(inside and whole and tall, "%s: the question fits (panel %s, text whole %s, buttons %s)" % [where, str(panel.get_global_rect() if panel != null else Rect2()), str(whole), str(tall)])


## The names of the card's buttons, in the order drawn.
func _button_names(dialog: Control) -> Array:
	var names: Array = []
	for button: Button in dialog.get(&"buttons"):
		names.append(String(button.name))
	return names


## The consent buttons, from least to most data.
const CONSENT_BUTTONS: Array[String] = ["NotNowButton", "CountsOnlyButton", "ShareResultsButton", "ShareDetailedButton"]


## What a button looks like as drawn: its normal box (class, fill, border)
## and its font, so two buttons of one look give the same text.
func _button_look(button: Button) -> String:
	var box: StyleBox = button.get_theme_stylebox(&"normal")
	var parts: Array[String] = [box.get_class() if box != null else "none"]
	if box != null and box.get_script() != null:
		parts.append(str(box.get_script().resource_path))
	for property: StringName in [&"bg_color", &"border_color", &"border_width"]:
		if box != null and property in box:
			parts.append(str(box.get(property)))
	var font: Font = button.get_theme_font(&"font")
	parts.append(str(font.get_instance_id()) if font != null else "nofont")
	parts.append(str(button.get_theme_font_size(&"font_size")))
	parts.append(str(button.get_theme_color(&"font_color")))
	return "|".join(parts)


func _test_consent() -> void:
	_section("play data question (spec 15.21)")
	await _navigate(&"title")
	_check(_find("PlayDataConsent") == null, "off the web the title asks nothing")
	# The requests are recorded and the queue is a scratch file: nothing goes out.
	var telemetry: PlayTelemetry = _main.get_node_or_null("PlayTelemetry") as PlayTelemetry
	var recorder := TelemetryRecorder.new()
	var real_queue: String = telemetry.queue_path if telemetry != null else ""
	if telemetry != null:
		telemetry.use_platform(recorder)
		telemetry.queue_path = "user://test_shell_smoke_queue.json"
		_remove_scratch_queue(telemetry)
	PlayTelemetry.web_override = 1
	_settings.call(&"set_share_play_data", &"off")
	_settings.call(&"set_play_data_asked", false)
	_reset_play_data()
	await _navigate(&"title")
	await _frames(2)
	var dialog: Control = _find("PlayDataConsent") as Control
	_check(dialog != null, "the web version asks on the title")
	if dialog == null:
		PlayTelemetry.web_override = -1
		_reset_play_data()
		_remove_scratch_queue(telemetry)
		if telemetry != null:
			telemetry.queue_path = real_queue
		return
	_check((dialog.find_child("ConsentTitle", true, false) as Label).text == "Help test Equilibrium?", "the question names the game")
	_check(_focus_name() == "NotNowButton", "the focus starts on Not now, which shares nothing (%s)" % _focus_name())
	_check(_last_announcement().begins_with("Help test Equilibrium?"), "the question is announced")
	var body: String = (dialog.find_child("ConsentBody", true, false) as Label).text
	_check(not body.contains("Nothing names you") and body.contains("sign-up"), "the text says when play is linked to a sign-up")
	var counts_button: Button = dialog.find_child("CountsOnlyButton", true, false) as Button
	_check(body.contains("Turn it off in Settings"), "the question says where to turn it off")
	_check(counts_button != null and counts_button.accessibility_description.contains("Settings"),
		"the Level counts description points to Settings")
	var described: bool = true
	for button_name: String in CONSENT_BUTTONS:
		var described_button: Button = dialog.find_child(button_name, true, false) as Button
		if described_button == null or described_button.text.contains("Sends nothing") or described_button.accessibility_description.contains("Sends nothing"):
			described = false
	_check(described and not body.contains("Sends nothing"), "no button says it sends nothing")
	var looks: Array[String] = []
	for button_name: String in CONSENT_BUTTONS:
		var button: Button = dialog.find_child(button_name, true, false) as Button
		_check(button != null and not button.accessibility_name.is_empty() and not button.accessibility_description.is_empty(), "%s has a name and a description" % button_name)
		if button != null:
			looks.append(_button_look(button))
	_check(looks.size() == 4 and looks[0] == looks[1] and looks[1] == looks[2] and looks[2] == looks[3], "the four buttons look alike, none is the main one (%s)" % str(looks))
	var title_screen: Node = _screen()
	var play: Button = _find("PlayButton") as Button
	_check(play != null and play.disabled and play.focus_mode == Control.FOCUS_NONE, "the menu under the question is disabled and out of the focus chain")
	if play != null:
		play.emit_signal(&"pressed")
		await _frames(2)
	_check(_screen_id() == &"title" and _find("PlayDataConsent") != null, "Play pressed from behind the question (a screen reader's copy) does nothing")
	_check(title_screen != null and bool(title_screen.call(&"menu_blocked")), "the title says its menu is blocked")
	await _tap(&"ui_right")
	_check(_focus_name() == "CountsOnlyButton", "Right moves to the next answer (%s)" % _focus_name())
	await _tap(&"ui_down")
	await _tap(&"ui_down")
	await _tap(&"ui_down")
	_check(_focus_name() == "NotNowButton", "the focus stays among the four (%s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "ShareDetailedButton", "Up from the first goes to the last (%s)" % _focus_name())
	await _tap(&"ui_focus_next")
	_check(_focus_name() == "NotNowButton", "Tab from the last wraps to the first (%s)" % _focus_name())
	await _tap(&"ui_focus_prev")
	_check(_focus_name() == "ShareDetailedButton", "Shift+Tab from the first wraps to the last (%s)" % _focus_name())
	await _tap(&"ui_focus_prev")
	_check(_focus_name() == "ShareResultsButton", "Shift+Tab walks back (%s)" % _focus_name())
	(dialog.find_child("NotNowButton", true, false) as Button).grab_focus()

	await _check_consent_fits(dialog, "the choices")
	_check(not bool(dialog.call(&"body_scrolls")), "at 1280x720 the choices' text does not scroll")
	(dialog.find_child("NotNowButton", true, false) as Button).grab_focus()

	await _tap(&"ui_cancel")
	await _frames(2)
	_check(_find("PlayDataConsent") == null, "Escape closes the question")
	_check(_settings.get(&"share_play_data") == &"off" and not bool(_settings.get(&"play_data_asked")) and int(_settings.get(&"play_data_not_now")) == 1,
		"Escape is Not now: sharing stays off, the question is not marked answered, one Not now is counted")
	_check(_screen_id() == &"title" and _focus_name() == "PlayButton", "the title is still there with Play focused (%s)" % _focus_name())
	await _navigate(&"title")
	await _frames(2)
	_check(_find("PlayDataConsent") == null, "it is not asked again in this launch")

	# Share results only asks the age first (spec 15.28, 4.4).
	_reset_play_data()
	await _navigate(&"title")
	await _frames(2)
	dialog = _find("PlayDataConsent") as Control
	(dialog.find_child("ShareResultsButton", true, false) as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(_find("PlayDataConsent") == dialog and StringName(dialog.call(&"view")) == &"age", "Share results only with no age answer asks the age on the same card")
	_check((dialog.find_child("ConsentTitle", true, false) as Label).text == "Are you 16 or older?", "the card asks Are you 16 or older?")
	_check(_focus_name() == "AgeNoButton", "the focus is on No (%s)" % _focus_name())
	_check(_button_names(dialog) == ["AgeNoButton", "AgeYesButton"], "No, the least data, is the first button (%s)" % str(_button_names(dialog)))
	_check(_last_announcement() == "Are you 16 or older? Two choices: No, Yes.", "the age question is announced, No first (%s)" % _last_announcement())
	_check(_settings.get(&"share_play_data") == &"off" and not bool(_settings.get(&"play_data_asked")), "nothing is stored before the answer")
	await _tap(&"ui_right")
	_check(_focus_name() == "AgeYesButton", "Right reaches Yes (%s)" % _focus_name())
	await _check_consent_fits(dialog, "the age card")
	(dialog.find_child("AgeYesButton", true, false) as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(_settings.get(&"share_play_data") == &"anonymous" and bool(_settings.get(&"play_data_asked")) and int(_settings.get(&"play_data_age_ok")) == 1,
		"Yes stores the age and then Results only")
	_check(int(_settings.get(&"play_data_terms")) == 2 and int(_settings.get(&"play_data_terms_seen")) == 2, "the answer stores the terms 2")
	_check(_find("PlayDataConsent") == null and _focus_name() == "PlayButton", "the answer closes it and Play has the focus")
	play = _find("PlayButton") as Button
	_check(play != null and not play.disabled and play.focus_mode == Control.FOCUS_ALL, "the menu works again after the answer")

	# No (Escape): the four choices again, the two that send attempts disabled.
	_reset_play_data()
	await _navigate(&"title")
	await _frames(2)
	dialog = _find("PlayDataConsent") as Control
	(dialog.find_child("ShareDetailedButton", true, false) as Button).emit_signal(&"pressed")
	await _frames(2)
	await _tap(&"ui_cancel")
	await _frames(2)
	_check(_find("PlayDataConsent") == dialog and StringName(dialog.call(&"view")) == &"choices", "Escape on the age question is No, and the four choices come back")
	_check(int(_settings.get(&"play_data_age_ok")) == 0 and _settings.get(&"share_play_data") == &"off" and not bool(_settings.get(&"play_data_asked")),
		"No is stored; no level yet")
	var shut: bool = true
	for button_name: String in ["ShareResultsButton", "ShareDetailedButton"]:
		var button: Button = dialog.find_child(button_name, true, false) as Button
		if button == null or not button.disabled or button.tooltip_text != "For players aged 16 and over" \
				or not button.accessibility_description.begins_with("For players aged 16 and over. Sends the level counts"):
			shut = false
	_check(shut, "Results only and Detailed are disabled, and say they are for players aged 16 and over and still what they would send")
	# A touch player has no tooltip: the reason is a line on the card.
	var note: Label = dialog.find_child("ConsentDetail", true, false) as Label
	_check(note != null and note.is_visible_in_tree() and note.text == "Results only and Detailed are for players aged 16 and over.",
		"the card says in a visible line why the two cannot be chosen (%s)" % (note.text if note != null else "-"))
	_check(_last_announcement().contains("Results only and Detailed are for players aged 16 and over.")
		and _last_announcement().ends_with("Two choices: Not now, Level counts only.") and not _last_announcement().contains("Four choices"),
		"and it is announced with the two choices left (%s)" % _last_announcement())
	_consent_fits(dialog, root.get_visible_rect(), "the choices after a No")
	_check(_focus_name() == "NotNowButton", "the focus is on Not now (%s)" % _focus_name())
	await _tap(&"ui_right")
	_check(_focus_name() == "CountsOnlyButton", "Right reaches Level counts only (%s)" % _focus_name())
	await _tap(&"ui_accept")
	await _frames(2)
	_check(_find("PlayDataConsent") == null and _settings.get(&"share_play_data") == &"counts", "Level counts only is still open to a No")

	# Confirm pressed by habit right after the question opens sends nothing.
	_reset_play_data()
	await _navigate(&"title")
	await _frames(2)
	_check(_find("PlayDataConsent") != null, "asked again")
	await _tap(&"ui_accept")
	await _frames(2)
	_check(_find("PlayDataConsent") == null and _settings.get(&"share_play_data") == &"off" and not bool(_settings.get(&"play_data_asked"))
		and int(_settings.get(&"play_data_not_now")) == 1,
		"Confirm at once answers Not now: nothing is shared (%s)" % str(_settings.get(&"share_play_data")))
	_reset_play_data()
	await _navigate(&"title")
	await _frames(2)
	await _tap(&"ui_right")
	await _tap(&"ui_right")
	await _tap(&"ui_right")
	_check(_focus_name() == "ShareDetailedButton", "Right three times reaches Share detailed play (%s)" % _focus_name())
	await _tap(&"ui_accept")
	await _frames(2)
	_check(_focus_name() == "AgeNoButton", "Confirm on it asks the age, focus on No (%s)" % _focus_name())
	await _tap(&"ui_right")
	await _tap(&"ui_accept")
	await _frames(2)
	_check(_settings.get(&"share_play_data") == &"detailed", "Yes then stores the focused answer (%s)" % str(_settings.get(&"share_play_data")))
	_check(_find("PlayDataConsent") == null, "no second card after a fresh Detailed")

	# A stored Results only with no age answer: the title asks the age alone.
	_reset_play_data()
	_settings.set(&"share_play_data", &"anonymous")
	_settings.set(&"play_data_asked", true)
	_settings.set(&"play_data_terms", 2)
	await _navigate(&"title")
	await _frames(2)
	dialog = _find("PlayDataConsent") as Control
	_check(dialog != null and StringName(dialog.call(&"view")) == &"age" and _focus_name() == "AgeNoButton",
		"Results only with no age answer opens on the age question, focus on No (%s)" % _focus_name())
	play = _find("PlayButton") as Button
	_check(play != null and play.disabled, "the menu waits for the answer")
	await _tap(&"ui_cancel")
	await _frames(2)
	_check(_find("PlayDataConsent") == null and _settings.get(&"share_play_data") == &"counts" and int(_settings.get(&"play_data_age_ok")) == 0,
		"No moves the player to Level counts only")
	_check(_last_announcement() == "Play data: Level counts only. What this browser sent before is being deleted.",
		"the card says the new level and that what was sent is being deleted (%s)" % _last_announcement())
	_check(_focus_name() == "PlayButton", "then Play has the focus (%s)" % _focus_name())
	# The DELETE gets no answer (offline): the title says it is tried again,
	# and the id stays owed (PlayTelemetry sends it again by itself).
	var deletes: Array[Array] = []
	for request: Array in recorder.requests:
		if str(request[1]) == "DELETE":
			deletes.append(request)
	_check(deletes.size() == 1, "the No asked the server to delete what this browser sent (%d)" % deletes.size())
	if not deletes.is_empty():
		recorder.on_done.call(int(deletes[0][0]), 0)
		deletes[0].append(&"answered")
		await _frames(2)
		_check(_last_announcement() == "The test server did not confirm the delete. The delete is tried again the next time you play.",
			"a delete that could not reach the server is said, with what happens next (%s)" % _last_announcement())
		_check(telemetry.deletes_pending().size() == 1, "and it is still owed")
		_check(telemetry.retry_deletes() == 1, "the sender tries it again")
	_answer_deletes(recorder)
	_check(telemetry.deletes_pending().is_empty(), "until the server confirms")

	# A stored Detailed under terms 1: the age, then the terms card. Two
	# attempts wait in the queue (made while offline) and the page holds a
	# sign-up token, so there is something the age gate has to hold back.
	_reset_play_data()
	_settings.set(&"play_data_age_ok", 1)
	_settings.set(&"share_play_data", &"detailed")
	_settings.set(&"play_data_asked", true)
	_settings.set(&"play_data_terms", 1)
	recorder.refuse = true
	for level: int in [1, 2]:
		telemetry.record({"level_number": level, "outcome": &"win", "stars": 2, "score": 300,
			"turns_played": 1, "turns_total": 1, "entropy_enabled": false,
			"timing": {"total": 12.0, "plan_total": 10.0, "replay_total": 2.0},
			"attempt_no": 1, "rewinds_used": 0, "attempt_record": {"turns": []}})
	recorder.refuse = false
	# The "No" above declined linking (as Delete my play data does); Detailed
	# picked again allows it. No token yet, so nothing is sent by this.
	telemetry.detailed_picked_again()
	recorder.token = "t".repeat(32)
	_settings.set(&"play_data_age_ok", -1)
	var before_card: int = recorder.requests.size()
	_check(telemetry.queued_count() == 2, "two attempts wait in the queue (%d)" % telemetry.queued_count())
	await _navigate(&"title")
	await _frames(2)
	dialog = _find("PlayDataConsent") as Control
	_check(dialog != null and StringName(dialog.call(&"view")) == &"age", "Detailed under terms 1 asks the age first")
	# What the start of a level does (PlayTelemetry._on_level_started()).
	var sent_early: bool = telemetry.send_queued()
	var linked_early: bool = telemetry.try_link()
	_check(not sent_early and not linked_early and recorder.requests.size() == before_card and telemetry.queued_count() == 2,
		"a Detailed player with no age answer: asked to send and to link while the title asks, the sender does neither (%s)" % str(recorder.requests.slice(before_card)))
	(dialog.find_child("AgeYesButton", true, false) as Button).emit_signal(&"pressed")
	await _frames(3)
	_check(recorder.count(PlayTelemetry.PATH_ATTEMPTS) == 1 and recorder.count(PlayTelemetry.PATH_LINK) == 1,
		"the Yes sends what waited, and the link (%d attempt requests, %d link requests)" % [recorder.count(PlayTelemetry.PATH_ATTEMPTS), recorder.count(PlayTelemetry.PATH_LINK)])
	var sent_body: Variant = JSON.parse_string(str(recorder.requests[before_card][3])) if recorder.requests.size() > before_card else null
	_check(sent_body is Dictionary and ((sent_body as Dictionary).get("attempts", []) as Array).size() == 2, "both queued attempts are in it")
	dialog = _find("PlayDataConsent") as Control
	_check(dialog != null and StringName(dialog.call(&"view")) == &"terms", "then the terms card")
	if dialog != null:
		_check((dialog.find_child("ConsentTitle", true, false) as Label).text == "New in Detailed", "the terms card says what is new")
		_check(_focus_name() == "KeepButton", "the focus is on Keep what I share now (%s)" % _focus_name())
		_check(_button_names(dialog) == ["KeepButton", "ShareNewButton"], "Keep, the least data, is the first button (%s)" % str(_button_names(dialog)))
		var detail: Label = dialog.find_child("ConsentDetail", true, false) as Label
		_check(detail != null and detail.visible and detail.text.contains("each replay you skip") and detail.text.contains("show or hide your mistakes")
			and detail.text.contains("each hint you close") and detail.text.contains("what each wave collected and lost"),
			"the terms card shows the whole Detailed text")
		var link: Label = dialog.find_child("ConsentLink", true, false) as Label
		_check(link != null and link.visible and link.text == "Full details: equilibrium.solorpunk.com/#privacy", "and the privacy link last")
		_check(_last_announcement().begins_with("New in Detailed New in Detailed:") and _last_announcement().ends_with("Two choices: Keep what I share now, Share everything, with the new data."),
			"the terms card is announced whole")
		await _check_consent_fits(dialog, "the terms card")
		await _tap(&"ui_cancel")
		await _frames(2)
	_check(_find("PlayDataConsent") == null and int(_settings.get(&"play_data_terms")) == 1 and int(_settings.get(&"play_data_terms_seen")) == 2,
		"Escape is Keep: the terms stay at 1, and the question was answered")
	await _navigate(&"title")
	await _frames(2)
	_check(_find("PlayDataConsent") == null, "Keep is final: not asked again")
	_settings.set(&"play_data_terms_seen", 0)
	await _navigate(&"title")
	await _frames(2)
	dialog = _find("PlayDataConsent") as Control
	_check(dialog != null and StringName(dialog.call(&"view")) == &"terms", "with an age Yes only the terms card is asked")
	if dialog != null:
		(dialog.find_child("ShareNewButton", true, false) as Button).emit_signal(&"pressed")
		await _frames(2)
	_check(int(_settings.get(&"play_data_terms")) == 2 and _settings.get(&"share_play_data") == &"detailed", "Share everything stores the terms 2")
	_check(_find("PlayDataConsent") == null and _focus_name() == "PlayButton", "and the title is free again")

	# Nothing went out but that one batch after the "Yes" (the rule itself:
	# tests/unit/test_play_telemetry.gd, test_nothing_goes_out_while_the_age_is_unknown).
	_check(recorder.count(PlayTelemetry.PATH_ATTEMPTS) == 1, "no other attempt request went out while the questions were asked (%d)" % recorder.count(PlayTelemetry.PATH_ATTEMPTS))
	_answer_deletes(recorder)
	PlayTelemetry.web_override = -1
	_reset_play_data()
	_remove_scratch_queue(telemetry)
	# The recorder stays: nothing can go out for the rest of the run.
	if telemetry != null:
		telemetry.queue_path = real_queue


## Every play data setting back to a new file's (the age has no setter back to
## unknown), and no card shown yet in this launch.
func _reset_play_data() -> void:
	_settings.set(&"share_play_data", &"off")
	_settings.set(&"play_data_asked", false)
	_settings.set(&"play_data_age_ok", -1)
	_settings.set(&"play_data_terms", 0)
	_settings.set(&"play_data_terms_seen", 0)
	_settings.set(&"play_data_not_now", 0)
	PlayDataConsent.asked_this_launch = false


## Answers the recorded DELETE requests, as the server would.
func _answer_deletes(recorder: TelemetryRecorder) -> void:
	for request: Array in recorder.requests:
		if str(request[1]) == "DELETE" and not request.has(&"answered"):
			recorder.on_done.call(int(request[0]), 204)
			request.append(&"answered")


func _remove_scratch_queue(telemetry: PlayTelemetry) -> void:
	if telemetry == null or telemetry.queue_path == PlayTelemetry.QUEUE_PATH:
		return
	if FileAccess.file_exists(telemetry.queue_path):
		DirAccess.remove_absolute(telemetry.queue_path)
	var events: String = telemetry.events_path()
	if DirAccess.dir_exists_absolute(events):
		for file: String in DirAccess.get_files_at(events):
			DirAccess.remove_absolute(events.path_join(file))
		DirAccess.remove_absolute(events)


## The card fits 1280x720 and 960x540 at font scales 1.0 and 2.0 (in both
## contrast modes at 960x540, font 2.0); back to 1280x720, font 1.0 after.
func _check_consent_fits(dialog: Control, what: String) -> void:
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		root.size = frame
		for scale: float in [1.0, 2.0]:
			for hc: bool in [false, true]:
				_set_setting(&"font_scale", &"font_scale", scale)
				_set_setting(&"high_contrast_mode", &"high_contrast", hc)
				await _frames(4)
				var where: String = "%s %dx%d font %.1f%s" % [what, frame.x, frame.y, scale, " high contrast" if hc else ""]
				var scrolls: bool = bool(dialog.call(&"body_scrolls"))
				_consent_fits(dialog, root.get_visible_rect(), where + (", its text scrolls" if scrolls else ""))
				# The card's header (FIT): the age card never scrolls; the
				# choices only at 960x540 above font scale 1.0.
				var view_name: StringName = StringName(dialog.call(&"view"))
				if view_name == &"age" or (view_name == &"choices" and (frame.x >= 1280 or scale <= 1.0)):
					_check(not scrolls, "%s: the text does not scroll" % where)
	_set_setting(&"font_scale", &"font_scale", 1.0)
	_set_setting(&"high_contrast_mode", &"high_contrast", false)
	root.size = Vector2i(1280, 720)
	await _frames(3)


func _test_game_board() -> void:
	_section("game board")
	if not ResourceLoader.exists(BOARD_SCENE) or not ResourceLoader.exists(BOARD_SCRIPT):
		print("  skip  the game board (%s and its script) is not there yet" % BOARD_SCENE)
		return
	await _navigate(&"game", {"level_number": 1})
	_check_screen(&"game", "GameBoard")
	await _navigate(&"title", {})
	_check_screen(&"title", "TitleScreen")
