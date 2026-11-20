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
