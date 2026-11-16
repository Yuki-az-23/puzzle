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
## The game board is opened only when its scene AND script exist.
##
## Exit code = number of failed checks (capped at 100; 99 = the run hung).
##
## Keyboard (spec 15.9) is covered with real key events: W A S D next to the
## arrows on every screen, the Controls section of the settings (rebinding by
## keyboard and by pointer, conflicts, reserved keys, add / clear / reset,
## lockout safety, persistence), the key hints that follow the bindings, and
## typing into the debug console while letters are bound to actions.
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

const MAIN_SCENE: String = "res://src/main/main.tscn"
const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const BOARD_SCRIPT: String = "res://src/main/game_board.gd"
const SCRATCH_SAVE: String = "user://test_shell_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_shell_smoke_settings.cfg"
const WATCHDOG_SEC: float = 90.0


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

	await _test_startup()
	await _test_title()
	await _test_level_select()
	await _test_settings()
	await _test_controls()
	await _test_key_hints()
	await _test_text_entry()
	await _test_level_complete()
	await _test_fallbacks()
	await _test_announcer()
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
	_check(background != null and background.color.is_equal_approx(Color("0a0a1a")), "the background is #0a0a1a")
	_check(_main.get_node_or_null("SRAnnouncer") != null, "the screen-reader announcer is a child of Main")
	_check(is_equal_approx(_main.size.x, root.get_visible_rect().size.x), "Main fills the viewport")
	var has_overlay_scene: bool = ResourceLoader.exists("res://src/debug/debug_overlay.tscn")
	var overlay: Variant = _main.get(&"debug_overlay")
	if has_overlay_scene and OS.is_debug_build():
		_check(overlay != null, "the debug overlay is instanced (its scene exists)")
	else:
		_check(overlay == null, "no debug overlay without its scene")


func _test_title() -> void:
	_section("title screen")
	_check(_label_text("Title") == "The Operator Matrix", "the game name is shown")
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
	_check(title_screen.is_processing(), "the background animates")
	_set_setting(&"reduced_motion", &"reduced_motion", true)
	_check(not title_screen.is_processing(), "the background stands still with reduced motion")
	_set_setting(&"reduced_motion", &"reduced_motion", false)

	# The hint names the current keys, and W A S D move like the arrows.
	_check(_label_text("KeyHint") == "Move with the arrow keys, W A S D or Tab. Select with Enter or Space.", "the key hint names the keys (%s)" % _label_text("KeyHint"))
	await _key(KEY_S)
	_check(_focus_name() == "LevelSelectButton", "S moves focus down (got %s)" % _focus_name())
	await _key(KEY_W)
	_check(_focus_name() == "PlayButton", "W moves focus up (got %s)" % _focus_name())
	await _key(KEY_DOWN)
	await _key(KEY_UP)
	_check(_focus_name() == "PlayButton", "the arrow keys still move (got %s)" % _focus_name())

	# Keyboard only: Down moves to Level Select, Enter opens it.
	var focus_before: int = _focus_count
	var pressed_before: int = _pressed_count
	await _tap(&"ui_down")
	_check(_focus_name() == "LevelSelectButton", "Down moves focus to Level Select (got %s)" % _focus_name())
	_check(_focus_count == focus_before + 1, "moving focus emits GameEvents.ui_focus_moved")
	await _tap(&"ui_accept")
	_check(_pressed_count == pressed_before + 1, "activating a button emits GameEvents.ui_pressed")
	_check_screen(&"level_select", "LevelSelect")


func _test_level_select() -> void:
	_section("level select")
	var count: int = _levels.call(&"get_level_count")
	_check(count == 25, "25 levels")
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
	_check(_label_text("TotalStars") == "0 of 75 stars", "total stars on a fresh save (got '%s')" % _label_text("TotalStars"))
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
	_save.call(&"record_result", 1, 390, 3)
	await _frames(2)
	_check(_label_text("TotalStars") == "3 of 75 stars", "total stars follow SaveManager (got '%s')" % _label_text("TotalStars"))
	var first: Button = _find("Level_01") as Button
	_check(first != null and first.accessibility_name.contains("3 stars"), "level 1 shows 3 stars")
	_check(first != null and first.accessibility_description.contains("390"), "level 1 shows its best score")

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
	_check(dimmed.modulate.a < 1.0 or bool(_levels.call(&"has_level", 25)) and bool(_save.call(&"is_unlocked", 25)), "and dimmed otherwise")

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
	_check(play != null and play.text.begins_with("Continue"), "Play turns into Continue once there is progress (got '%s')" % (play.text if play != null else ""))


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
	_check(_focus_name() == "BackButton", "Up from the first setting reaches Back (got %s)" % _focus_name())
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
	_check(background.color.is_equal_approx(Color("0a0a1a")), "and back to #0a0a1a")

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
			if button.accessibility_name.is_empty() or button.accessibility_description.is_empty() or not button.accessibility_name.contains(KeyBindings.action_name(action)):
				rows_ok = false
				print("        %s is not described for screen readers" % button.name)
	_check(rows_ok, "one row per action (%d), each with Change, Add, Clear, Reset: focusable, >= 44 px, named and described" % actions.size())
	_check(_row_keys(&"ui_up") == "Up arrow (always) or W", "Move up shows its fixed key and W (%s)" % _row_keys(&"ui_up"))
	_check(_row_keys(&"ui_accept") == "Enter or Space (always)", "Confirm shows its fixed keys (%s)" % _row_keys(&"ui_accept"))
	_check(_row_keys(&"remove_operator") == "X, Delete or Backspace", "Remove operator shows three keys (%s)" % _row_keys(&"remove_operator"))
	_check(_label_text("KeyHint").contains("Up arrow and Down arrow (or W and S) move between settings") and _label_text("KeyHint").contains("Escape goes back"), "the key hint names the current keys (%s)" % _label_text("KeyHint"))
	var view_width: float = root.get_visible_rect().size.x
	var widest: Control = _find("KeyRow_remove_operator") as Control
	_check(widest.get_global_rect().end.x <= view_width and widest.get_global_rect().position.x >= 0.0, "a controls row fits the screen")

	# --- keyboard only: Enter on Change, then the new key ---------------------
	var change: Button = _find("Change_rotate_operator") as Button
	change.grab_focus()
	await _frames(2)
	_check(change.accessibility_name == "Rotate operator: R. Change key", "the Change button reads '%s'" % change.accessibility_name)
	await _tap(&"ui_accept")
	_check(screen.call(&"is_capturing_key") == true and screen.call(&"capture_action") == &"rotate_operator", "Enter on Change waits for a key")
	_check(_last_announcement() == "Press a key for Rotate operator. Escape cancels.", "it is announced (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "Press a key now. Escape cancels.", "the row says it is waiting (%s)" % _row_keys(&"rotate_operator"))
	await _key(KEY_Q)
	_check(screen.call(&"is_capturing_key") == false and _bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q], "pressing Q binds it")
	_check(_map_has(&"rotate_operator", KEY_Q) and not _map_has(&"rotate_operator", KEY_R), "the InputMap follows at once")
	_check(_last_announcement() == "Rotate operator is now Q." and _label_text("StatusLabel") == "Rotate operator is now Q.", "it is announced and shown (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "Q" and change.accessibility_name == "Rotate operator: Q. Change key", "the row shows the new key")
	_check(_focus_name() == "Change_rotate_operator" and _screen_id() == &"settings", "focus stays where it was (%s)" % _focus_name())
	_settings.call(&"flush")
	var stored: ConfigFile = ConfigFile.new()
	stored.load(SCRATCH_SETTINGS)
	_check(stored.get_value("controls", "rotate_operator", null) == [KEY_Q], "the binding is saved in the settings file, section 'controls'")

	# --- refused keys keep the capture open; Escape cancels it ----------------
	await _tap(&"ui_accept")
	await _key(KEY_P)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel") == "P is already used by Start pulse. Rotate operator is unchanged. Press another key, or Escape to cancel.", "a key of another action is refused and named (%s)" % _label_text("StatusLabel"))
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
	_check(_last_announcement() == "Cancelled. Rotate operator is still Q.", "the cancel is announced (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "Q", "the row shows the key again")

	# --- Right reaches Add, Clear and Reset ------------------------------------
	await _tap(&"ui_right")
	_check(_focus_name() == "Add_rotate_operator", "Right moves to Add (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(screen.call(&"is_capturing_key") == true and _last_announcement() == "Press a key to add for Rotate operator. Escape cancels.", "Add waits for a key (%s)" % _last_announcement())
	await _key(KEY_E)
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q, KEY_E] and _last_announcement() == "Rotate operator is now Q or E.", "a second key is added (%s)" % _last_announcement())
	_check(_map_has(&"rotate_operator", KEY_Q) and _map_has(&"rotate_operator", KEY_E), "both keys are in the InputMap")
	await _tap(&"ui_accept")
	await _key(KEY_E)
	_check(screen.call(&"is_capturing_key") == true and _label_text("StatusLabel").begins_with("E is already a key for Rotate operator."), "the same key twice is refused (%s)" % _label_text("StatusLabel"))
	await _key(KEY_ESCAPE)
	await _tap(&"ui_right")
	_check(_focus_name() == "Clear_rotate_operator", "Right moves to Clear (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(_bindings.custom_keys(KeyBindings.ROTATE).is_empty() and _last_announcement() == "Rotate operator has no key now.", "Clear removes the keys (%s)" % _last_announcement())
	_check(_row_keys(&"rotate_operator") == "No key" and InputMap.has_action(&"rotate_operator") and InputMap.action_get_events(&"rotate_operator").is_empty(), "the row reads 'No key' and the action has no key")
	await _tap(&"ui_right")
	_check(_focus_name() == "Reset_rotate_operator", "Right moves to Reset (got %s)" % _focus_name())
	await _tap(&"ui_accept")
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_R] and _last_announcement() == "Rotate operator is back to R.", "Reset restores the default (%s)" % _last_announcement())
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
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_Q] and _label_text("StatusLabel").begins_with("Cannot reset Rotate operator: R is now used by Show hint."), "resetting onto a key that is in use is refused (%s)" % _label_text("StatusLabel"))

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
	await _key(KEY_T)
	_check(_bindings.custom_keys(KeyBindings.ROTATE) == [KEY_R, KEY_T], "the key pressed after the click is added")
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
	_check(_label_text("KeyHint") == "Move with the arrow keys, I J K L or Tab. Select with Enter, Space or E.", "the title hint (%s)" % _label_text("KeyHint"))
	await _key(KEY_K)
	_check(_focus_name() == "LevelSelectButton", "K moves down on the title screen (got %s)" % _focus_name())
	await _key(KEY_S)
	_check(_focus_name() == "LevelSelectButton", "S does nothing any more (got %s)" % _focus_name())
	await _key(KEY_I)
	_check(_focus_name() == "PlayButton", "I moves up (got %s)" % _focus_name())

	if ResourceLoader.exists(BOARD_SCENE) and ResourceLoader.exists(BOARD_SCRIPT) and bool(_levels.call(&"has_level", 1)):
		_bindings.rebind(KeyBindings.SELECT_OP_1, KEY_U)
		_bindings.clear(KeyBindings.HINT)
		await _navigate(&"game", {"level_number": 1})
		var rotate: Button = _find("RotateButton") as Button
		var remove: Button = _find("RemoveButton") as Button
		var pulse: Button = _find("PulseButton") as Button
		var hint: Button = _find("HintButton") as Button
		var restart: Button = _find("RestartButton") as Button
		var menu: Button = _find("MenuButton") as Button
		var adder: Button = _find("AdderButton") as Button
		_check(rotate != null and rotate.text == "Rotate (Q)" and rotate.accessibility_description.ends_with("Shortcut: Q."), "the Rotate button names Q (%s)" % (rotate.text if rotate != null else ""))
		_check(remove != null and remove.text == "Remove (X)" and remove.accessibility_description.ends_with("Shortcut: X, Delete or Backspace."), "the Remove button names its three keys")
		_check(pulse != null and pulse.text == "Pulse (P)" and pulse.tooltip_text.ends_with("Shortcut: P."), "the Pulse button names P")
		_check(hint != null and hint.text == "Hint" and not hint.accessibility_description.contains("Shortcut"), "an action without a key shows none (%s)" % (hint.text if hint != null else ""))
		_check(restart != null and restart.accessibility_description.ends_with("Shortcut: F5."), "Restart names F5")
		_check(menu != null and menu.accessibility_description.ends_with("Shortcut: Escape."), "Menu names Escape")
		_check(adder != null and adder.tooltip_text.begins_with("Adder (U)") and adder.accessibility_description.ends_with("Shortcut: key U."), "the tray names the key that arms the Adder (%s)" % (adder.tooltip_text if adder != null else ""))
		var board: Control = _screen() as Control
		_check(board.accessibility_description.ends_with("Arrow keys or I J K L move between cells."), "the board says what moves the cursor (%s)" % board.accessibility_description)
		# A change while the board is open reaches its texts as well.
		_bindings.rebind(KeyBindings.ROTATE, KEY_Y)
		_check(rotate.text == "Rotate (Y)", "a change while the board is open reaches the HUD (%s)" % rotate.text)
		# A level text names keys with tokens; the board fills them in.
		var level_data: LevelData = board.get(&"level") as LevelData
		level_data.hint = "Press {key:rotate_operator}, or {keys:remove_operator}."
		board.call(&"close_dialog")
		board.call(&"show_hint")
		var dialog_text: Label = board.get_node("Dialog").find_child("Text", true, false) as Label
		_check(dialog_text != null and dialog_text.text == "Press Y, or X, Delete or Backspace.", "the hint dialog fills in {key:...} tokens (%s)" % (dialog_text.text if dialog_text != null else ""))
		board.call(&"close_dialog")
	else:
		print("  skip  the game board or level 1 is not there")
	_bindings.reset_all()
	await _navigate(&"title", {})
	_check(_label_text("KeyHint") == "Move with the arrow keys, W A S D or Tab. Select with Enter or Space.", "and the defaults again after a reset")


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


## Plays level 1 with or without its stored solution and returns the summary.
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
	return session.get_summary()


## The density the first collector of level 1 asks for (0 when the level
## cannot be loaded).
func _level_one_required() -> int:
	var level: LevelData = _levels.call(&"load_level", 1)
	if level == null or level.collectors.is_empty():
		return 0
	return level.collectors[0].required


func _complete_params(level_number: int, summary: Dictionary) -> Dictionary:
	return {
		"level_number": level_number,
		"outcome": summary.get("outcome", &"incomplete"),
		"score": summary.get("score", 0),
		"stars": summary.get("stars", 0),
		"best_score": summary.get("score", 0),
		"summary": summary,
	}


func _test_level_complete() -> void:
	_section("level complete: win")
	var win: Dictionary = _play_level_one(true)
	_check(win.get("outcome", &"") == &"win", "level 1 is won with its solution (score %s)" % str(win.get("score", 0)))
	_save.call(&"record_result", 1, int(win.get("score", 0)), int(win.get("stars", 0)))
	await _navigate(&"level_complete", _complete_params(1, win))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Level complete", "the heading reads 'Level complete'")
	_check(_label_text("LevelLine").contains("Level 1"), "the level is named (%s)" % _label_text("LevelLine"))
	_check(_label_text("Best").contains(str(win.get("score", 0))), "the best score is shown (%s)" % _label_text("Best"))
	_check(_find("Breakdown") != null, "the summary breakdown is shown")
	_check(_find("RetryButton") != null and _find("LevelSelectButton") != null, "Retry and Level select exist")
	var has_next: bool = _levels.call(&"has_level", 2)
	_check((_find("NextButton") != null) == has_next, "Next level is offered only when level 2 exists (%s)" % str(has_next))
	_check(_focus_name() == ("NextButton" if has_next else "LevelSelectButton"), "initial focus (got %s)" % _focus_name())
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
	await _navigate(&"level_complete", {"level_number": 25, "outcome": &"win", "score": 5000, "stars": 2, "best_score": 5000, "summary": {}})
	_check_screen(&"level_complete", "LevelComplete")
	_check(_find("Ending") != null, "the ending message is shown after level 25")
	_check(_find("NextButton") == null, "there is no Next level after level 25")
	_check(_find("Breakdown") == null, "no breakdown without a summary")

	_section("level complete: incomplete")
	var lost: Dictionary = _play_level_one(false)
	_check(lost.get("outcome", &"") == &"incomplete", "level 1 without operators ends incomplete")
	await _navigate(&"level_complete", _complete_params(1, lost))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Level not completed", "the heading reads 'Level not completed'")
	# The amount comes from the level file: level 1 has been rebalanced before
	# (7, then 3), and this check is about the sentence, not about the number.
	var needed: int = _level_one_required()
	_check(needed > 0 and _label_text("Reason1").contains("received 0 of %d density" % needed),
		"it says what the collector still needed, 0 of %d (%s)" % [needed, _label_text("Reason1")])
	_check(_find("Tip1") != null, "it says what to try")
	_check(_find("NextButton") == null and _find("Stars") == null, "no Next level and no stars on a failure")
	_check(_focus_name() == "RetryButton", "Retry has the focus (got %s)" % _focus_name())

	_section("level complete: overload")
	var overload: Dictionary = {
		"level_number": 9, "level_name": "Test Overload", "outcome": &"overload", "won": false, "score": 120, "stars": 0,
		"turns_played": 2, "turns_total": 5, "chaos": 97.0, "entropy_enabled": true, "lost_total": 4,
		"collected_total": 1, "turn_scores": [120, 0], "zones": [], "combos": [], "missing_required_combos": [],
	}
	await _navigate(&"level_complete", _complete_params(9, overload))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Overload", "the heading reads 'Overload'")
	_check(_label_text("Reason1").contains("97%") and _label_text("Reason1").contains("turn 2 of 5"), "it gives the chaos value and the turn (%s)" % _label_text("Reason1"))
	_check(_find("Tip1") != null and _find("RetryButton") != null and _find("NextButton") == null, "tips, Retry, no Next level")

	_section("level complete: stasis")
	var stasis: Dictionary = overload.duplicate()
	stasis["outcome"] = &"stasis"
	stasis["chaos"] = 3.0
	stasis["lost_total"] = 0
	await _navigate(&"level_complete", _complete_params(9, stasis))
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Stasis", "the heading reads 'Stasis'")
	_check(_label_text("Reason1").contains("3%"), "it gives the chaos value (%s)" % _label_text("Reason1"))
	_check(_find("Tip1") != null and _find("NextButton") == null, "tips, no Next level")

	# Junk params must not break the screen.
	await _navigate(&"level_complete", {"level_number": "x", "outcome": 12, "score": null, "summary": "nope"})
	_check_screen(&"level_complete", "LevelComplete")
	_check(_label_text("Heading") == "Level not completed", "junk params are treated as an incomplete level")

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
	announcer.set(&"toast_enabled", true)
	_events.emit_signal(&"announce", "Test announcement two.")
	var toast_label: Label = announcer.find_child("ToastLabel", true, false) as Label
	_check(announcer.call(&"is_toast_visible") == true and toast_label != null and toast_label.text == "Test announcement two.", "the toast shows the last announcement")
	announcer.set(&"toast_enabled", false)
	_check(announcer.call(&"is_toast_visible") == false, "turning the toast off hides it")


func _test_game_board() -> void:
	_section("game board")
	if not ResourceLoader.exists(BOARD_SCENE) or not ResourceLoader.exists(BOARD_SCRIPT):
		print("  skip  the game board (%s and its script) is not there yet" % BOARD_SCENE)
		return
	await _navigate(&"game", {"level_number": 1})
	_check_screen(&"game", "GameBoard")
	await _navigate(&"title", {})
	_check_screen(&"title", "TitleScreen")
