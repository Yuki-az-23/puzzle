extends "res://tests/test_base.gd"
## SettingsManager.show_all_controls (simpler start, Task 8): default off, the
## setter's signal, the round trip through settings.cfg section "display", and
## a value of the wrong type read back as off. Scratch settings file only.

const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SETTINGS_PATH: String = "user://test_settings_show_all.cfg"

var _nodes: Array[Node] = []


func before_each() -> void:
	_delete_file()


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	_delete_file()


func _delete_file() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(SETTINGS_PATH)


func _settings() -> SettingsScript:
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = SETTINGS_PATH
	settings.load_from_disk()
	_nodes.append(settings)
	return settings


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_default_is_off() -> void:
	assert_false(_settings().show_all_controls)


func test_setter_emits_once_and_round_trips() -> void:
	var settings: SettingsScript = _settings()
	var heard: Array = []
	settings.setting_changed.connect(func(key: StringName, value: Variant) -> void: heard.append([key, value]))
	settings.set_show_all_controls(true)
	settings.set_show_all_controls(true)
	assert_eq(heard, [[&"show_all_controls", true]], "setting_changed once")
	settings.flush()
	var again: SettingsScript = _settings()
	assert_true(again.show_all_controls, "read back on")
	again.set_show_all_controls(false)
	again.flush()
	assert_false(_settings().show_all_controls, "read back off")


func test_stored_in_section_display() -> void:
	var settings: SettingsScript = _settings()
	settings.set_show_all_controls(true)
	settings.flush()
	var config := ConfigFile.new()
	assert_eq(config.load(SETTINGS_PATH), OK)
	assert_true(config.get_value("display", "show_all_controls", false) == true)


func test_non_bool_reads_as_off() -> void:
	_write("[display]\nshow_all_controls=\"yes\"\n")
	assert_false(_settings().show_all_controls)
	_write("[display]\nshow_all_controls=1\n")
	assert_false(_settings().show_all_controls)
