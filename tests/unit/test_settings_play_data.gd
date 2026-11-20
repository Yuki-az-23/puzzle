extends "res://tests/test_base.gd"
## SettingsManager's play_data_terms (spec 15.28, 4.4): the version of the
## Detailed text the player agreed to, in settings.cfg section "play_data".
## Every test uses a scratch settings file, never the player's.

const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SETTINGS_PATH: String = "user://test_settings_play_data.cfg"

var _nodes: Array[Node] = []


func before_each() -> void:
	_delete_file()


func after_each() -> void:
	for node: Node in _nodes:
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


func test_terms_default_and_legacy_detailed() -> void:
	assert_eq(_settings().play_data_terms, 0, "a new file: no terms")
	_write("[play_data]\n\nshare_play_data=\"detailed\"\n")
	assert_eq(_settings().play_data_terms, 1, "a stored detailed with no terms key read as 1")
	_write("[play_data]\n\nshare_play_data=\"anonymous\"\n")
	assert_eq(_settings().play_data_terms, 0, "results only agreed to no Detailed text")
	_write("[play_data]\n\nshare_play_data=\"detailed\"\nplay_data_terms=\"two\"\n")
	assert_eq(_settings().play_data_terms, 1, "a broken value is ignored")
	_write("[play_data]\n\nshare_play_data=\"detailed\"\nplay_data_terms=-4\n")
	assert_eq(_settings().play_data_terms, 1, "a negative value is ignored")


func test_terms_round_trip() -> void:
	var settings: SettingsScript = _settings()
	var seen: Array = []
	settings.setting_changed.connect(func(key: StringName, value: Variant) -> void: seen.append([key, value]))
	settings.set_play_data_terms(2)
	assert_eq(settings.play_data_terms, 2)
	assert_eq(seen, [[&"play_data_terms", 2]], "setting_changed is emitted")
	settings.set_play_data_terms(2)
	assert_eq(seen.size(), 1, "not again for the same value")
	settings.flush()
	var config := ConfigFile.new()
	assert_eq(config.load(SETTINGS_PATH), OK)
	assert_eq(config.get_value("play_data", "play_data_terms", 0), 2, "the key is in section play_data")
	settings.load_from_disk()
	assert_eq(settings.play_data_terms, 2, "load_from_disk() reads it back")
	_delete_file()
	settings.load_from_disk()
	assert_eq(settings.play_data_terms, 0, "load_from_disk() resets it")


func test_untouched_terms_are_not_written() -> void:
	var settings: SettingsScript = _settings()
	settings.set_share_play_data(&"anonymous")
	settings.flush()
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	assert_false(config.has_section_key("play_data", "play_data_terms"))
