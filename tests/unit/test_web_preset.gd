extends "res://tests/test_base.gd"
## The Web export preset (export_presets.cfg). The unit tests cannot see the
## exported page, so they read the preset instead: its head include must keep
## asking iOS Safari for "playback" audio, or a phone on silent plays nothing
## (spec 15.24).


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
