extends "res://tests/test_base.gd"
## Where the key bindings live outside the model (spec 15.9):
## SettingsManager stores them in the "controls" section of its settings file
## and reads them back defensively; GameEvents copies them into the InputMap.
##
## SettingsManager is used outside the scene tree and pointed at a scratch
## file, so the player's user://settings.cfg is never read or written. The
## InputMap is global: after_each() puts the default keys back.

const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

const TEST_PATH: String = "user://test_key_binding_storage.cfg"

var _nodes: Array[Node] = []


func before_each() -> void:
	_delete_file()


func after_each() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()
	_delete_file()
	# Leave the InputMap as a fresh start has it.
	var defaults: Node = GameEventsScript.new()
	defaults.register_input_actions()
	defaults.free()


func _delete_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


## A SettingsManager outside the scene tree that uses the scratch file.
func _settings() -> SettingsScript:
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = TEST_PATH
	settings.load_from_disk()
	_nodes.append(settings)
	return settings


func _events() -> GameEventsScript:
	var events: GameEventsScript = GameEventsScript.new()
	_nodes.append(events)
	return events


func _write_file(text: String) -> void:
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## The keys of an InputMap action, in order.
func _map_keys(action: StringName) -> Array:
	var keys: Array = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event
			keys.append(key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode)
	return keys


## A key press as the keyboard sends it.
func _press(physical: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = physical
	event.pressed = true
	return event


# --- SettingsManager: the "controls" section -----------------------------------

func test_tests_use_a_scratch_file() -> void:
	var settings: SettingsScript = _settings()
	assert_eq(settings.settings_path, TEST_PATH)
	assert_ne(settings.settings_path, SettingsScript.SETTINGS_PATH)
	assert_true(settings.key_bindings.is_all_default(), "no file: the defaults")


func test_bindings_are_saved_and_loaded() -> void:
	var first: SettingsScript = _settings()
	first.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	first.key_bindings.add_key(KeyBindings.MOVE_UP, KEY_I)
	first.key_bindings.clear(KeyBindings.HINT)
	assert_false(FileAccess.file_exists(TEST_PATH), "nothing is written before the debounce or flush()")
	first.flush()
	assert_true(FileAccess.file_exists(TEST_PATH))

	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(TEST_PATH), OK)
	assert_eq(config.get_value("controls", "rotate_operator"), [KEY_Q])
	assert_eq(config.get_value("controls", "ui_up"), [KEY_W, KEY_I])
	assert_eq(config.get_value("controls", "show_hint"), [])
	assert_false(config.has_section_key("controls", "start_pulse"), "actions at their default are not stored")

	var second: SettingsScript = _settings()
	assert_eq(second.key_bindings.custom_keys(KeyBindings.ROTATE), [KEY_Q])
	assert_eq(second.key_bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W, KEY_I])
	assert_eq(second.key_bindings.custom_keys(KeyBindings.HINT), [])
	assert_eq(second.key_bindings.custom_keys(KeyBindings.PULSE), [KEY_P])


func test_reset_all_removes_the_section_again() -> void:
	var settings: SettingsScript = _settings()
	settings.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	settings.flush()
	settings.key_bindings.reset_all()
	settings.flush()
	var config: ConfigFile = ConfigFile.new()
	config.load(TEST_PATH)
	assert_false(config.has_section("controls"))
	assert_true(_settings().key_bindings.is_all_default())


func test_bindings_and_accessibility_share_the_file() -> void:
	var first: SettingsScript = _settings()
	first.set_font_scale(1.4)
	first.set_high_contrast(true)
	first.key_bindings.rebind(KeyBindings.PULSE, KEY_G)
	first.flush()
	# Saving again after a key change must keep the accessibility values.
	first.key_bindings.rebind(KeyBindings.HINT, KEY_J)
	first.flush()

	var second: SettingsScript = _settings()
	assert_near(second.font_scale, 1.4)
	assert_true(second.high_contrast_mode)
	assert_eq(second.key_bindings.custom_keys(KeyBindings.PULSE), [KEY_G])
	assert_eq(second.key_bindings.custom_keys(KeyBindings.HINT), [KEY_J])
	# And the other way round.
	second.set_reduced_motion(true)
	second.flush()
	var third: SettingsScript = _settings()
	assert_true(third.reduced_motion)
	assert_eq(third.key_bindings.custom_keys(KeyBindings.PULSE), [KEY_G])


func test_signal_follows_every_change() -> void:
	var settings: SettingsScript = _settings()
	var seen: Array[StringName] = []
	settings.key_bindings_changed.connect(func(action: StringName) -> void: seen.append(action))
	settings.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	settings.key_bindings.rebind(KeyBindings.ROTATE, KEY_P)  # refused
	settings.key_bindings.reset_all()
	assert_eq(seen, [KeyBindings.ROTATE, &""])


func test_loading_does_not_schedule_a_save() -> void:
	_write_file("[controls]\n\nrotate_operator=[81]\n")
	var settings: SettingsScript = _settings()
	assert_eq(settings.key_bindings.custom_keys(KeyBindings.ROTATE), [KEY_Q])
	var modified: int = FileAccess.get_modified_time(TEST_PATH)
	var before: String = FileAccess.get_file_as_string(TEST_PATH)
	settings.flush()
	assert_eq(FileAccess.get_file_as_string(TEST_PATH), before, "flush() after a load writes nothing")
	assert_eq(FileAccess.get_modified_time(TEST_PATH), modified)


func test_load_from_disk_replaces_the_bindings_in_memory() -> void:
	var settings: SettingsScript = _settings()
	settings.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	var seen: Array[StringName] = []
	settings.key_bindings_changed.connect(func(action: StringName) -> void: seen.append(action))
	var same_object: KeyBindings = settings.key_bindings
	settings.load_from_disk()  # the scratch file does not exist: defaults
	assert_true(settings.key_bindings.is_all_default())
	assert_eq(settings.key_bindings, same_object, "the object stays, so listeners stay connected")
	assert_eq(seen, [&""])
	settings.flush()
	assert_false(FileAccess.file_exists(TEST_PATH), "the dropped change is not written afterwards")


func test_bad_entries_fall_back_to_defaults_without_an_error() -> void:
	_write_file("\n".join([
		"[accessibility]",
		"font_scale=1.5",
		"",
		"[controls]",
		"rotate_operator=\"Q\"",
		"start_pulse=[4194320, 4194306]",
		"show_hint=[71, \"x\", 999999999]",
		"remove_operator=[81, 81, 69]",
		"select_op_1=[81]",
		"made_up_action=[70]",
		"restart_level=12",
		"",
	]))
	# Warnings only: an engine error would fail this test.
	var settings: SettingsScript = _settings()
	var bindings: KeyBindings = settings.key_bindings
	assert_near(settings.font_scale, 1.5, "the rest of the file is still read")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R], "wrong type: default")
	assert_eq(bindings.custom_keys(KeyBindings.PULSE), [], "Up arrow and Tab are reserved")
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_G], "junk entries are dropped")
	assert_eq(bindings.custom_keys(KeyBindings.SELECT_OP_1), [KEY_Q], "the first action in the list keeps a doubled key")
	assert_eq(bindings.custom_keys(KeyBindings.REMOVE), [KEY_E], "and the later one loses it")
	assert_eq(bindings.custom_keys(KeyBindings.RESTART), [KEY_F5], "not a list: default")
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W])
	assert_eq(bindings.all_keys(KeyBindings.BACK), [KEY_ESCAPE])


func test_a_file_that_cannot_be_parsed_gives_the_defaults() -> void:
	_write_file("[controls\nrotate_operator=[[[\n\"")
	# ConfigFile itself reports the parse error; SettingsManager only warns.
	expected_errors = 1
	var settings: SettingsScript = _settings()
	assert_true(settings.key_bindings.is_all_default())
	assert_near(settings.font_scale, 1.0)
	# The next save replaces the broken file with a good one.
	settings.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	settings.flush()
	assert_eq(_settings().key_bindings.custom_keys(KeyBindings.ROTATE), [KEY_Q])


# --- GameEvents: the InputMap ---------------------------------------------------

func test_defaults_reach_the_input_map() -> void:
	var events: GameEventsScript = _events()
	events.register_input_actions()
	assert_eq(_map_keys(&"ui_up"), [KEY_UP, KEY_W])
	assert_eq(_map_keys(&"ui_down"), [KEY_DOWN, KEY_S])
	assert_eq(_map_keys(&"ui_left"), [KEY_LEFT, KEY_A])
	assert_eq(_map_keys(&"ui_right"), [KEY_RIGHT, KEY_D])
	assert_eq(_map_keys(&"ui_accept"), [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	assert_eq(_map_keys(&"ui_cancel"), [KEY_ESCAPE])
	assert_eq(_map_keys(&"rotate_operator"), [KEY_R])
	assert_eq(_map_keys(&"remove_operator"), [KEY_X, KEY_DELETE, KEY_BACKSPACE])
	for action: StringName in KeyBindings.action_ids():
		assert_true(InputMap.has_action(action), str(action))
	# Registering again adds nothing.
	events.register_input_actions()
	assert_eq(_map_keys(&"ui_up"), [KEY_UP, KEY_W])
	assert_eq(InputMap.action_get_events(&"remove_operator").size(), 3)


func test_wasd_are_physical_keys_and_act_like_the_arrows() -> void:
	var events: GameEventsScript = _events()
	events.register_input_actions()
	for pair: Array in [[KEY_W, &"ui_up"], [KEY_A, &"ui_left"], [KEY_S, &"ui_down"], [KEY_D, &"ui_right"]]:
		var action: StringName = pair[1]
		var key: Key = pair[0]
		var found: bool = false
		for event: InputEvent in InputMap.action_get_events(action):
			var key_event: InputEventKey = event as InputEventKey
			if key_event != null and key_event.physical_keycode == key:
				found = true
				assert_eq(key_event.keycode, KEY_NONE, "%s is bound by position, not by letter" % KeyBindings.key_label(key))
		assert_true(found, "%s is in %s" % [KeyBindings.key_label(key), action])
		assert_true(_press(key).is_action_pressed(action), "pressing %s is %s" % [KeyBindings.key_label(key), action])
		# The exact match is what Godot's focus navigation asks for.
		assert_true(_press(key).is_action_pressed(action, true, true))
	# The arrows still work, and W A S D trigger nothing else.
	assert_true(_press(KEY_UP).is_action_pressed(&"ui_up"))
	for other: StringName in KeyBindings.action_ids():
		if other != &"ui_up":
			assert_false(_press(KEY_W).is_action_pressed(other), "W is not %s" % other)


func test_a_change_reaches_the_input_map_at_once() -> void:
	var events: GameEventsScript = _events()
	events.register_input_actions()
	var seen: Array[StringName] = []
	events.key_bindings_changed.connect(func(action: StringName) -> void: seen.append(action))
	events.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	assert_eq(_map_keys(&"rotate_operator"), [KEY_Q])
	assert_true(_press(KEY_Q).is_action_pressed(&"rotate_operator"))
	assert_false(_press(KEY_R).is_action_pressed(&"rotate_operator"), "the old key is gone")
	assert_eq(seen, [KeyBindings.ROTATE])
	assert_eq(events.key_label(KeyBindings.ROTATE), "Q")

	events.key_bindings.add_key(KeyBindings.ROTATE, KEY_E)
	assert_eq(_map_keys(&"rotate_operator"), [KEY_Q, KEY_E])
	assert_eq(events.key_text(KeyBindings.ROTATE), "Q or E")
	events.key_bindings.clear(KeyBindings.ROTATE)
	assert_eq(_map_keys(&"rotate_operator"), [])
	assert_true(InputMap.has_action(&"rotate_operator"), "the action stays, without keys")
	assert_eq(events.key_label(KeyBindings.ROTATE), "")
	events.key_bindings.reset_all()
	assert_eq(_map_keys(&"rotate_operator"), [KEY_R])


func test_fixed_keys_never_leave_the_input_map() -> void:
	var events: GameEventsScript = _events()
	events.register_input_actions()
	for action: StringName in KeyBindings.action_ids():
		events.key_bindings.clear(action)
	assert_eq(_map_keys(&"ui_up"), [KEY_UP])
	assert_eq(_map_keys(&"ui_down"), [KEY_DOWN])
	assert_eq(_map_keys(&"ui_left"), [KEY_LEFT])
	assert_eq(_map_keys(&"ui_right"), [KEY_RIGHT])
	assert_eq(_map_keys(&"ui_accept"), [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	assert_eq(_map_keys(&"ui_cancel"), [KEY_ESCAPE])
	# A fixed key that went missing is put back.
	InputMap.action_erase_events(&"ui_cancel")
	events.register_input_actions()
	assert_eq(_map_keys(&"ui_cancel"), [KEY_ESCAPE])
	assert_true(_press(KEY_ESCAPE).is_action_pressed(&"ui_cancel"))


func test_other_input_events_are_left_alone() -> void:
	var events: GameEventsScript = _events()
	events.register_input_actions()
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	InputMap.action_add_event(&"rotate_operator", pad)
	var stray: InputEventKey = InputEventKey.new()
	stray.physical_keycode = KEY_Z
	InputMap.action_add_event(&"rotate_operator", stray)
	events.key_bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	assert_true(InputMap.action_has_event(&"rotate_operator", pad), "a gamepad button stays")
	assert_eq(_map_keys(&"rotate_operator"), [KEY_Q], "a key that is not in the bindings goes")
	InputMap.action_erase_event(&"rotate_operator", pad)


func test_typing_takes_the_custom_keys_out() -> void:
	var events: GameEventsScript = _events()
	events.register_input_actions()
	events.key_bindings.add_key(KeyBindings.BACK, KEY_Q)
	assert_eq(_map_keys(&"ui_cancel"), [KEY_ESCAPE, KEY_Q])
	var line: LineEdit = LineEdit.new()
	_nodes.append(line)
	var button: Button = Button.new()
	_nodes.append(button)

	events.call(&"_on_focus_changed", line)
	assert_true(events.is_typing())
	assert_eq(_map_keys(&"ui_cancel"), [KEY_ESCAPE], "Q types a q instead of going back")
	assert_eq(_map_keys(&"ui_up"), [KEY_UP])
	assert_eq(_map_keys(&"rotate_operator"), [])
	assert_false(_press(KEY_W).is_action_pressed(&"ui_up"))
	assert_true(_press(KEY_UP).is_action_pressed(&"ui_up"), "the fixed keys keep working")
	# A change made meanwhile is not lost.
	events.key_bindings.rebind(KeyBindings.ROTATE, KEY_G)
	assert_eq(_map_keys(&"rotate_operator"), [])

	events.call(&"_on_focus_changed", button)
	assert_false(events.is_typing())
	assert_eq(_map_keys(&"ui_cancel"), [KEY_ESCAPE, KEY_Q])
	assert_eq(_map_keys(&"ui_up"), [KEY_UP, KEY_W])
	assert_eq(_map_keys(&"rotate_operator"), [KEY_G])
