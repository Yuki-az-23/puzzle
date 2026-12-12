extends SceneTree
## Headless smoke test of the REAL autoload singletons (the unit tests only
## instantiate their scripts): after one frame it checks that GameEvents,
## SettingsManager, SaveManager, LevelManager and AudioManager are in the tree
## under their contract names, expose the contract API, that the keyboard
## actions are in the InputMap with their default keys (spec 15.9: the game
## keys, and W A S D next to the arrows), and that level 1 loads and can be
## played through GameSession.
##
##   godot --headless --path . --script res://tests/smoke_autoloads.gd
##
## Exit code = number of failed checks. Nothing is written to user://. For
## the default-key checks and the LevelManager checks SettingsManager is
## pointed at a settings file that does not exist (so the player's own
## bindings and language do not decide the result: world names are English)
## and reads the player's file again at the end; neither step writes anything.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

## Never created: reading it gives the default settings.
const NO_SETTINGS_FILE: String = "user://smoke_autoloads_no_such_settings.cfg"

const SIGNALS: Array[String] = [
	"navigate", "level_started", "operator_placed", "operator_removed", "operator_rotated",
	"placement_rejected", "pulse_started", "cascade_event", "turn_finished", "level_finished",
	"ui_pressed", "ui_focus_moved", "announce",
]
const METHODS: Dictionary = {
	"GameEvents": ["go_to", "register_input_actions", "key_label", "key_text", "is_typing"],
	"SettingsManager": ["flush", "load_from_disk", "set_font_scale"],
	"SaveManager": [
		"is_unlocked", "get_stars", "get_best_score", "record_result", "total_stars",
		"reset_progress", "get_value", "set_value", "flush",
	],
	"LevelManager": [
		"get_level_count", "get_level_path", "has_level", "load_level", "get_level_meta",
		"world_of", "world_name",
	],
	"AudioManager": ["play", "set_sfx_volume", "get_sfx_volume", "set_music_volume", "get_music_volume"],
}
const ACTIONS: Array[StringName] = [
	&"rotate_operator", &"start_pulse", &"remove_operator", &"select_op_1", &"select_op_2",
	&"select_op_3", &"select_op_4", &"show_hint", &"restart_level", &"rewind_wave",
	&"open_tutorial",
	&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel",
]
## Default keys per action: fixed keys first, then the rebindable ones.
const DEFAULT_KEYS: Dictionary = {
	&"ui_up": [KEY_UP, KEY_W],
	&"ui_down": [KEY_DOWN, KEY_S],
	&"ui_left": [KEY_LEFT, KEY_A],
	&"ui_right": [KEY_RIGHT, KEY_D],
	&"ui_accept": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE],
	&"ui_cancel": [KEY_ESCAPE],
	&"rotate_operator": [KEY_R],
	&"start_pulse": [KEY_P],
	&"remove_operator": [KEY_X, KEY_DELETE, KEY_BACKSPACE],
	&"select_op_1": [KEY_1],
	&"select_op_2": [KEY_2],
	&"select_op_3": [KEY_3],
	&"select_op_4": [KEY_4],
	&"show_hint": [KEY_H],
	&"restart_level": [KEY_F5],
	&"rewind_wave": [KEY_B],
	&"open_tutorial": [KEY_T],
}

var _failures: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(condition: bool, what: String) -> void:
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


## The keys of an InputMap action, in order.
func _map_keys(action: StringName) -> Array:
	var keys: Array = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event
			keys.append(key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode)
	return keys


func _run() -> void:
	print("")
	print("=== autoload smoke test ===")
	for autoload_name: String in METHODS:
		var node: Node = root.get_node_or_null(autoload_name)
		_check(node != null, "autoload %s is in the tree" % autoload_name)
		if node == null:
			continue
		var methods: Array = METHODS[autoload_name]
		for method: String in methods:
			_check(node.has_method(method), "%s.%s()" % [autoload_name, method])

	var events: Node = root.get_node_or_null("GameEvents")
	if events != null:
		for signal_name: String in SIGNALS:
			_check(events.has_signal(signal_name), "GameEvents.%s" % signal_name)
		_check("current_session" in events and "current_board" in events, "GameEvents.current_session / current_board")
		_check(events.has_signal("key_bindings_changed"), "GameEvents.key_bindings_changed")
	for action: StringName in ACTIONS:
		_check(InputMap.has_action(action) and InputMap.action_get_events(action).size() > 0, "InputMap action %s" % action)

	# Key bindings: one object shared by SettingsManager, GameEvents and the
	# static shortcuts, and the default keys in the InputMap.
	var settings: Node = root.get_node_or_null("SettingsManager")
	var real_path: String = ""
	if settings != null and events != null:
		_check(settings.has_signal("key_bindings_changed"), "SettingsManager.key_bindings_changed")
		var bindings: KeyBindings = settings.get("key_bindings") as KeyBindings
		_check(bindings != null, "SettingsManager.key_bindings is a KeyBindings")
		_check(bindings != null and events.get("key_bindings") == bindings, "GameEvents follows the same bindings object")
		_check(bindings != null and KeyBindings.active() == bindings, "KeyBindings.active() is that object too")
		_check(ACTIONS.size() == KeyBindings.action_ids().size(), "every rebindable action is checked here (%d)" % KeyBindings.action_ids().size())
		real_path = settings.get("settings_path")
		settings.set("settings_path", NO_SETTINGS_FILE)
		settings.call("load_from_disk")
		for action: StringName in DEFAULT_KEYS:
			_check(_map_keys(action) == DEFAULT_KEYS[action], "default keys of %s: %s" % [action, KeyBindings.keys_text(action)])
		_check(events.call("key_label", &"rotate_operator") == "R", "GameEvents.key_label(rotate_operator) is R")
		_check(events.call("key_text", &"remove_operator") == "X, Delete or Backspace", "GameEvents.key_text(remove_operator)")
		_check(KeyBindings.label(&"ui_up") == "W" and KeyBindings.keys_text(&"ui_up") == "Up arrow or W", "KeyBindings.label / keys_text for Move up")
		_check(events.call("is_typing") == false, "no text field has the focus")

	var save: Node = root.get_node_or_null("SaveManager")
	if save != null:
		_check("unlock_all" in save, "SaveManager.unlock_all")
		_check(save.call("is_unlocked", 1) == true, "SaveManager: level 1 is unlocked")

	var levels: Node = root.get_node_or_null("LevelManager")
	if levels != null:
		_check(levels.call("get_level_count") == 48, "LevelManager.get_level_count() == 48")
		_check(levels.call("get_level_path", 16) == "res://src/levels/data/world_2/level_16.json", "LevelManager.get_level_path(16)")
		_check(levels.call("world_name", 3) == "Feedback", "LevelManager.world_name(3)")
		var meta: Dictionary = levels.call("get_level_meta", 1)
		_check(meta.has("number") and meta.has("name") and meta.has("world") and meta.has("id"), "LevelManager.get_level_meta(1) keys")
		_check(levels.call("has_level", 1) == true, "LevelManager.has_level(1)")
		var level: LevelData = levels.call("load_level", 1)
		_check(level != null, "LevelManager.load_level(1)")
		if level != null:
			var session: GameSession = GameSession.create(level)
			_check(session != null, "GameSession.create(level 1)")
			while session != null and not session.is_finished:
				session.apply_actions(session.solution_actions_for_current_turn())
				session.resolve_pulse()
			_check(session != null and session.outcome == &"win", "level 1 solution wins through the autoloads")

	# The player's own settings (and language) again; nothing was written.
	if settings != null and not real_path.is_empty():
		settings.set("settings_path", real_path)
		settings.call("load_from_disk")
		_check(not FileAccess.file_exists(NO_SETTINGS_FILE), "nothing was written to user://")

	print("")
	print("=== %d check(s) failed ===" % _failures)
	quit(mini(_failures, 100))
