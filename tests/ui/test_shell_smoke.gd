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
## Nothing of the player's is changed: SaveManager is pointed at a scratch
## file for the run, the accessibility settings are changed in memory only
## (never through the set_* methods, which would schedule a save) and are
## put back at the end, and so are the mute and the volumes.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const BOARD_SCRIPT: String = "res://src/main/game_board.gd"
const SCRATCH_SAVE: String = "user://test_shell_smoke_save.cfg"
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
		"ScreenReaderToggle", "AnnouncementTextToggle", "MuteToggle", "SfxVolumeSlider", "MusicVolumeSlider", "ResetButton",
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
	_check(_label_text("Reason1").contains("0 of 7"), "it says what the collector still needed (%s)" % _label_text("Reason1"))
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
