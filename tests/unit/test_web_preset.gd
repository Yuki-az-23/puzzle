extends "res://tests/test_base.gd"
## The Web export preset (export_presets.cfg). The unit tests cannot see the
## exported page, so they read the preset instead: its head include must keep
## asking iOS Safari for "playback" audio, or a phone on silent plays nothing
## (spec 15.24); its PWA orientation must be "any", so a phone held upright
## gets the portrait layout (spec 15.25); its exclude filter must leave the
## npm and build folders (deploy/, services/, build/) out of index.pck; the
## baked look textures (grain tiles, the glass bead atlas) must go in.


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


# The glass bead atlas (spec 15.33) is one imported Image: the preset exports
# every imported resource, so it needs no include line, but it must not be
# excluded, and it must keep the "image" importer (the PNG's own bytes).
func test_bead_atlas_is_exported() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each
	assert_true(section != "", "a Web preset")
	assert_eq(str(cfg.get_value(section, "export_filter", "")), "all_resources", "every imported resource is exported")
	var path: String = "res://assets/look/beads.png"
	for pattern: String in str(cfg.get_value(section, "exclude_filter", "")).split(",", false):
		var each: String = pattern.strip_edges()
		assert_false(path.trim_prefix("res://").matchn(each), "%s is not excluded by %s" % [path, each])
	assert_true(FileAccess.file_exists(path), "%s is in the project" % path)
	assert_true(ResourceLoader.exists(path, "Image"), "%s is an imported Image" % path)
	var import: ConfigFile = ConfigFile.new()
	assert_eq(import.load(path + ".import"), OK)
	assert_eq(str(import.get_value("remap", "importer", "")), "image", "%s uses the image importer" % path)
	# Nothing the game draws with comes from screens/, which is left out.
	assert_false(FileAccess.get_file_as_string("res://src/ui/look/bead_textures.gd").contains("res://screens/"))


func _collect(dir_path: String, out: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_collect(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if file.get_extension() in ["gd", "gdshader", "gdshaderinc", "tscn", "tres"]:
			out.append(dir_path.path_join(file))


# The loading screen: the game's symbol (the "balance" capsule) on the
# stage's near black, never the engine's logo on grey. The symbol is the boot
# splash image (the web shell shows the same picture as index.png), and the
# Web preset's head include restyles the shell's loading overlay, because
# the shell itself is the godot-aria addon's and is never edited.
func test_loading_screen_shows_the_symbol_on_the_stage() -> void:
	var image_path: String = str(ProjectSettings.get_setting("application/boot_splash/image", ""))
	assert_eq(image_path, "res://assets/brand/boot_splash.png", "the boot splash is the symbol")
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(image_path))
	assert_true(image != null and image.get_width() == image.get_height() and image.get_width() >= 256, "a square picture of at least 256 px")
	# Transparent corners (it sits on the background colour), light in the middle.
	assert_true(image.get_pixel(2, 2).a < 0.01, "the picture has no ground of its own")
	var centre: Color = image.get_pixel(image.get_width() / 2, image.get_height() / 2)
	assert_true(centre.a > 0.99 and centre.get_luminance() > 0.8, "the light in the middle of the capsule")
	var ground: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.WHITE)
	assert_true(ground.get_luminance() < 0.03, "a near-black ground (%s)" % ground.to_html(false))
	# Godot 4.6: stretch_mode 0 is Disabled (4.5's fullsize = false).
	assert_eq(int(ProjectSettings.get_setting("application/boot_splash/stretch_mode", -1)), 0, "the symbol is not stretched over the window")

	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each + ".options"
	assert_true(section != "", "a Web preset")
	var head: String = str(cfg.get_value(section, "html/head_include", ""))
	assert_true(head.contains("#status{background-color:#%s}" % ground.to_html(false)), "the overlay has the boot splash's ground")
	assert_true(head.contains("#status-splash{width:min(46vmin,240px)"), "the symbol is sized to the window")
	assert_true(head.contains("#status-progress{appearance:none;-webkit-appearance:none;") and head.contains("height:3px"), "the loading line is thin and unstyled by the browser")
	assert_true(head.contains("#status-progress::-webkit-progress-value{background:#fff4e0}") and head.contains("#status-progress::-moz-progress-bar{background:#fff4e0}"), "the line's light in every browser")
	assert_true(head.contains("#status-progress:indeterminate::-moz-progress-bar{background:transparent}"), "Firefox shows no full line before the first progress")
	assert_true(head.contains("#status-splash[data-hidden=\"true\"],#status-progress[data-hidden=\"true\"]{display:none}"), "a hidden part stays hidden")
	# The include restyles the addon's shell by id: the shell must still have
	# those parts, and put the include after its own style sheet.
	var shell: String = FileAccess.get_file_as_string(str(cfg.get_value(section, "html/custom_html_shell", "")))
	for id: String in ["id=\"status\"", "id=\"status-splash\"", "id=\"status-progress\""]:
		assert_true(shell.contains(id), "the shell has %s" % id)
	assert_true(shell.find("</style>") >= 0 and shell.find("$GODOT_HEAD_INCLUDE") > shell.find("</style>"), "the include comes after the shell's styles")
	var pwa_ground: Color = cfg.get_value(section, "progressive_web_app/background_color", Color.WHITE)
	assert_true(pwa_ground.is_equal_approx(ground), "the installed app opens on the same ground")


# The project icon (window, browser tab, installed app) is the symbol too.
func test_icon_is_the_symbol_not_the_engine_logo() -> void:
	var icon: String = FileAccess.get_file_as_string("res://icon.svg")
	assert_true(icon.contains("#fff4e0") and icon.contains("#030304"), "the symbol's light on the stage's ground")
	assert_true(icon.contains("width=\"512\""), "drawn at 512 px, so the installed app's icons are not scaled up")
	assert_false(icon.contains("#478cbf"), "not the engine's blue logo")


# The page behind the canvas is the stage's near black, so the strip a phone
# shows around the canvas (rounded corners, Safari's bars) is not white.
# No viewport-fit=cover: the canvas stays inside the safe area.
func test_page_ground_is_the_stage_colour() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	var section: String = ""
	for each: String in cfg.get_sections():
		if each.begins_with("preset.") and not each.ends_with(".options") and cfg.get_value(each, "name", "") == "Web":
			section = each + ".options"
	assert_true(section != "", "a Web preset")
	var head: String = str(cfg.get_value(section, "html/head_include", ""))
	assert_true(head.contains("html,body{background:#030304}"), "page ground")
	assert_false(head.contains("viewport-fit"), "no viewport-fit")
