extends "res://tests/test_base.gd"
## LevelManager, GameEvents and the AudioManager stub, instantiated directly
## (autoload singletons are not ready yet while the test runner runs).

const LevelManagerScript := preload("res://src/levels/level_manager.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const AudioManagerScript := preload("res://src/systems/audio_manager.gd")

var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


func _make(script: GDScript) -> Node:
	var node: Node = script.new()
	_nodes.append(node)
	return node


# --- LevelManager ------------------------------------------------------------

func test_level_count_and_worlds() -> void:
	var levels: Node = _make(LevelManagerScript)
	assert_eq(levels.get_level_count(), 64)
	assert_eq(levels.get_world_count(), 5)
	assert_eq(levels.world_of(1), 1)
	assert_eq(levels.world_of(31), 1)
	assert_eq(levels.world_of(32), 2)
	assert_eq(levels.world_of(45), 3)
	assert_eq(levels.world_of(51), 4)
	assert_eq(levels.world_of(64), 5)
	assert_eq(levels.world_name(1), "Hum")
	assert_eq(levels.world_name(2), "Surge")
	assert_eq(levels.world_name(3), "Feedback")
	assert_eq(levels.world_name(4), "Undertow")
	assert_eq(levels.world_name(5), "Stillness")
	assert_eq(levels.world_name(0), "")
	assert_eq(levels.world_name(6), "")
	assert_eq(levels.levels_in_world(2), [32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44])
	assert_eq(levels.levels_in_world(9), [])
	assert_eq(levels.next_level(1), 2)
	assert_eq(levels.next_level(63), 64)
	assert_eq(levels.next_level(64), 0)


func test_level_paths() -> void:
	var levels: Node = _make(LevelManagerScript)
	assert_eq(levels.get_level_path(1), "res://src/levels/data/world_1/level_01.json")
	assert_eq(levels.get_level_path(16), "res://src/levels/data/world_1/level_16.json")
	assert_eq(levels.get_level_path(32), "res://src/levels/data/world_2/level_32.json")
	assert_eq(levels.get_level_path(50), "res://src/levels/data/world_3/level_50.json")
	assert_eq(levels.get_level_path(64), "res://src/levels/data/world_5/level_64.json")


func test_has_and_load_level() -> void:
	var levels: Node = _make(LevelManagerScript)
	assert_true(levels.has_level(1), "the sample level exists")
	assert_false(levels.has_level(0))
	assert_false(levels.has_level(65))
	var level: LevelData = levels.load_level(1)
	assert_not_null(level)
	assert_true(level.is_valid())
	assert_eq(level.number, 1)
	assert_null(levels.load_level(0))
	assert_null(levels.load_level(65))


func test_level_meta() -> void:
	var levels: Node = _make(LevelManagerScript)
	var meta: Dictionary = levels.get_level_meta(1)
	assert_eq(meta["number"], 1)
	assert_eq(meta["world"], 1)
	assert_eq(meta["id"], "level_01")
	assert_true(String(meta["name"]).length() > 0)
	assert_eq(levels.get_level_meta(1), meta, "cached copy is equal")
	# Meta is available even when the level number has no file at all.
	var missing: Dictionary = levels.get_level_meta(65)
	assert_eq(missing["name"], "Level 65")
	assert_eq(missing["number"], 65)


# --- GameEvents --------------------------------------------------------------

func test_game_events_registers_input_actions() -> void:
	var events: Node = _make(GameEventsScript)
	events.register_input_actions()
	var expected: Dictionary = {
		&"rotate_operator": [KEY_R],
		&"start_pulse": [KEY_P],
		&"remove_operator": [KEY_X, KEY_DELETE, KEY_BACKSPACE],
		&"select_op_1": [KEY_1],
		&"select_op_2": [KEY_2],
		&"select_op_3": [KEY_3],
		&"select_op_4": [KEY_4],
		&"show_hint": [KEY_H],
		&"restart_level": [KEY_F5],
	}
	for action: StringName in expected:
		assert_true(InputMap.has_action(action), str(action))
		var keys: Array = []
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				var key_event: InputEventKey = event
				keys.append(key_event.physical_keycode)
		assert_eq(keys, expected[action], "%s uses physical keycodes" % action)
	# Calling it again must not duplicate events.
	events.register_input_actions()
	assert_eq(InputMap.action_get_events(&"remove_operator").size(), 3)


func test_game_events_signals_exist() -> void:
	var events: Node = _make(GameEventsScript)
	for signal_name: String in [
		"navigate", "level_started", "operator_placed", "operator_removed", "operator_rotated",
		"placement_rejected", "pulse_started", "cascade_event", "turn_finished", "level_finished",
		"ui_pressed", "ui_focus_moved", "announce",
	]:
		assert_true(events.has_signal(signal_name), signal_name)
	assert_null(events.get("current_session"))
	assert_null(events.get("current_board"))


func test_game_events_navigate_helper() -> void:
	var events: Node = _make(GameEventsScript)
	var seen: Array = []
	events.connect("navigate", func(screen: StringName, params: Dictionary) -> void: seen.append([screen, params]))
	events.go_to(&"game", {"level_number": 3})
	assert_eq(seen.size(), 1)
	assert_eq(seen[0][0], &"game")
	assert_eq(seen[0][1], {"level_number": 3})


# --- AudioManager stub -------------------------------------------------------

func test_audio_manager_contract() -> void:
	var audio: Node = _make(AudioManagerScript)
	for method: String in ["play", "set_sfx_volume", "get_sfx_volume", "set_music_volume", "get_music_volume"]:
		assert_true(audio.has_method(method), method)
	audio.play(&"merge")
	audio.set_sfx_volume(0.4)
	audio.set_music_volume(0.7)
	assert_near(audio.get_sfx_volume(), 0.4)
	assert_near(audio.get_music_volume(), 0.7)
