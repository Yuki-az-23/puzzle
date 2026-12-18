extends "res://tests/test_base.gd"
## The save and the settings survive the game's change of name (spec 15.20):
## src/systems/legacy_user_data.gd copies them from the folder user:// had
## under the working name. Everything here happens in scratch folders under
## user://, never in the player's own files.

const LegacyUserData := preload("res://src/systems/legacy_user_data.gd")
const SaveScript := preload("res://src/levels/save_manager.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const OLD_DIR: String = "user://test_legacy_old"
const NEW_DIR: String = "user://test_legacy_new"


func _clean() -> void:
	for dir_path: String in [OLD_DIR, NEW_DIR]:
		var dir: DirAccess = DirAccess.open(dir_path)
		if dir == null:
			continue
		for file: String in dir.get_files():
			dir.remove(file)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir_path))


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_the_old_save_and_settings_load_under_the_new_name() -> void:
	_clean()
	# A save and settings as the build with the working name wrote them.
	_write(OLD_DIR.path_join("save.cfg"), "[progress]\n\nstars_1=3\nstars_2=2\nbest_1=1900\n")
	_write(OLD_DIR.path_join("settings.cfg"), "[accessibility]\n\nfont_scale=0.8\nhigh_contrast=true\n")
	assert_true(LegacyUserData.adopt("save.cfg", NEW_DIR, OLD_DIR), "the save is copied")
	assert_true(LegacyUserData.adopt("settings.cfg", NEW_DIR, OLD_DIR), "the settings are copied")
	assert_true(FileAccess.file_exists(OLD_DIR.path_join("save.cfg")), "a copy: the old file stays")

	var saves: SaveScript = SaveScript.new()
	saves.save_path = NEW_DIR.path_join("save.cfg")
	saves.load_from_disk()
	assert_eq(saves.get_stars(1), 3)
	# A save of that age has 25 levels: the version 3, 4 and 5 migrations
	# move old level 2 to 4, then 5, then 14, and keep old level 3 open as 7,
	# then 10, then 19 (spec 15.40, first world Task 6.1).
	assert_eq(saves.get_stars(14), 2)
	assert_eq(saves.get_best_score(1), 1900)
	assert_true(saves.is_unlocked(19))
	saves.free()

	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = NEW_DIR.path_join("settings.cfg")
	settings.load_from_disk()
	assert_eq(settings.font_scale, 0.8)
	assert_true(settings.high_contrast_mode)
	settings.free()
	_clean()


func test_a_file_under_the_new_name_is_never_overwritten() -> void:
	_clean()
	_write(OLD_DIR.path_join("save.cfg"), "[progress]\n\nstars_1=3\n")
	_write(NEW_DIR.path_join("save.cfg"), "[progress]\n\nstars_1=1\n")
	assert_false(LegacyUserData.adopt("save.cfg", NEW_DIR, OLD_DIR))
	assert_eq(FileAccess.get_file_as_string(NEW_DIR.path_join("save.cfg")), "[progress]\n\nstars_1=1\n")
	assert_false(LegacyUserData.adopt("settings.cfg", NEW_DIR, OLD_DIR), "no old settings: nothing to copy")
	_clean()


func test_nothing_to_copy_is_not_an_error() -> void:
	_clean()
	assert_false(LegacyUserData.adopt("save.cfg", NEW_DIR, OLD_DIR), "no old folder")
	assert_false(FileAccess.file_exists(NEW_DIR.path_join("save.cfg")))
	assert_false(LegacyUserData.adopt("", NEW_DIR, OLD_DIR))
	assert_false(LegacyUserData.adopt("save.cfg", "", OLD_DIR))
	_write(OLD_DIR.path_join("save.cfg"), "[progress]\n")
	assert_false(LegacyUserData.adopt("save.cfg", OLD_DIR, OLD_DIR), "the same folder")
	_clean()


func test_the_old_folder_is_the_working_name_and_headless_runs_copy_nothing() -> void:
	# The folder name on disk is an id: it keeps the working name for good.
	assert_eq(LegacyUserData.LEGACY_FOLDERS, ["The Operator Matrix"] as Array[String])
	# The tests run headless: the player's files are not touched from here.
	assert_false(LegacyUserData.adopt_at_startup("save.cfg"))
	assert_false(LegacyUserData.adopt_at_startup("settings.cfg"))
