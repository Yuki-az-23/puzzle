extends "res://tests/test_base.gd"
## The Web export preset (export_presets.cfg). The unit tests cannot see the
## exported page, so they read the preset instead: its head include must keep
## asking iOS Safari for "playback" audio, or a phone on silent plays nothing
## (spec 15.24); its PWA orientation must be "any", so a phone held upright
## gets the portrait layout (spec 15.25); its exclude filter must leave the
## npm and build folders (deploy/, services/, build/) out of index.pck.


func test_web_head_include_asks_for_playback_audio() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each + ".options"
	assert_true(section != "", "a Web preset")
	var head: String = str(cfg.get_value(section, "html/head_include", ""))
	assert_true(head.contains("if(navigator.audioSession)"), "guarded on audioSession")
	assert_true(head.contains("navigator.audioSession.type=\"playback\""), "asks for playback")
	assert_true(head.contains("try{") and head.contains("catch(e){}"), "can never stop the page")


func test_pwa_orientation_any() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each + ".options"
	assert_true(section != "", "a Web preset")
	# Godot 4.6's enum: 0 = Any, 1 = Landscape, 2 = Portrait.
	assert_eq(int(cfg.get_value(section, "progressive_web_app/orientation", -1)), 0, "any orientation")


# Godot exports every .json file it finds, so the npm folders of the site
# Worker and the API (node_modules, package files: about 7 MB) went into
# index.pck until the preset excluded them.
func test_web_export_leaves_out_tool_folders() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each
	assert_true(section != "", "a Web preset")
	var excluded: PackedStringArray = str(cfg.get_value(section, "exclude_filter", "")).split(",", false)
	for i: int in excluded.size():
		excluded[i] = excluded[i].strip_edges()
	for folder: String in ["deploy/*", "services/*", "build/*"]:
		assert_true(excluded.has(folder), "exclude_filter has %s" % folder)


# The look port (plan 2026-11-24 T2): the Web preset leaves screens/ out, so
# nothing the game draws with may come from there, and the baked grain tiles
# must go into the export.
func test_game_draws_nothing_from_screens() -> void:
	var offenders: PackedStringArray = PackedStringArray()
	var files: PackedStringArray = PackedStringArray()
	_collect("res://src", files)
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("res://screens/"):
			offenders.append(path)
	assert_eq(offenders, PackedStringArray(), "src/ refers to res://screens/")
	assert_true(files.size() > 100, "src/ was read (%d files)" % files.size())


func test_grain_tiles_are_exported() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each
	assert_true(section != "", "a Web preset")
	var excluded: String = str(cfg.get_value(section, "exclude_filter", ""))
	for pattern: String in excluded.split(",", false):
		var each: String = pattern.strip_edges()
		for tile: String in ["assets/look/grain/grain_220.png", "assets/look/grain/stats.json"]:
			assert_false(tile.matchn(each), "%s is not excluded by %s" % [tile, each])
	var included: String = str(cfg.get_value(section, "include_filter", ""))
	assert_true(included.contains("assets/look/grain/stats.json"), "the grain stats are included")
	for side: int in [220, 440, 660]:
		var path: String = "res://assets/look/grain/grain_%d.png" % side
		assert_true(ResourceLoader.exists(path, "Image"), "%s is an imported Image" % path)
		var import: ConfigFile = ConfigFile.new()
		assert_eq(import.load(path + ".import"), OK)
		assert_eq(str(import.get_value("remap", "importer", "")), "image", "%s uses the image importer" % path)


func _collect(dir_path: String, out: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if file.get_extension() in ["gd", "gdshader", "gdshaderinc", "tscn", "tres"]:
			out.append(dir_path.path_join(file))
