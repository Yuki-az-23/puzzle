extends "res://tests/test_base.gd"
## SettingsManager's play_data_terms (spec 15.28, 4.4): the version of the
## Detailed text the player agreed to, in settings.cfg section "play_data";
## play_data_terms_seen and the 16-and-over answer (play_data_age_ok) with
## their rules, and PlayDataConsent.mode_to_ask().
## Every test uses a scratch settings file, never the player's.

const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayReport := preload("res://src/systems/play_report.gd")

const SETTINGS_PATH: String = "user://test_settings_play_data.cfg"

var _nodes: Array[Node] = []


func before_each() -> void:
	_delete_file()


func after_each() -> void:
	PlayTelemetry.web_override = -1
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
	settings.set_play_data_age_ok(true)
	settings.set_share_play_data(&"anonymous")
	settings.flush()
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	assert_false(config.has_section_key("play_data", "play_data_terms"))


# --- terms seen and the age answer (spec 15.28, 4.4; plan Task 8) -------------

func test_terms_seen_and_age_round_trip() -> void:
	var settings: SettingsScript = _settings()
	assert_eq(settings.play_data_terms_seen, 0, "a new file: no terms seen")
	assert_eq(settings.play_data_age_ok, SettingsScript.AGE_UNKNOWN, "a new file: the age is unknown")
	var seen: Array = []
	settings.setting_changed.connect(func(key: StringName, value: Variant) -> void: seen.append([key, value]))
	settings.set_play_data_terms_seen(2)
	settings.set_play_data_age_ok(true)
	assert_eq(seen, [[&"play_data_terms_seen", 2], [&"play_data_age_ok", true]], "setting_changed for each")
	settings.set_play_data_terms_seen(2)
	settings.set_play_data_age_ok(true)
	assert_eq(seen.size(), 2, "not again for the same values")
	settings.flush()
	var config := ConfigFile.new()
	assert_eq(config.load(SETTINGS_PATH), OK)
	assert_eq(config.get_value("play_data", "play_data_terms_seen", 0), 2, "terms seen is in section play_data")
	assert_eq(config.get_value("play_data", "play_data_age_ok", null), true, "the age answer is a bool in section play_data")
	settings.load_from_disk()
	assert_eq(settings.play_data_terms_seen, 2, "terms seen is read back")
	assert_eq(settings.play_data_age_ok, SettingsScript.AGE_YES, "the age answer is read back")
	settings.set_play_data_age_ok(false)
	settings.flush()
	settings.load_from_disk()
	assert_eq(settings.play_data_age_ok, SettingsScript.AGE_NO, "a no is read back")
	settings.set_play_data_age_ok(true)
	assert_eq(settings.play_data_age_ok, SettingsScript.AGE_YES, "the answer can be given again (owner's ruling)")
	_delete_file()
	settings.load_from_disk()
	assert_eq(settings.play_data_terms_seen, 0, "load_from_disk() resets terms seen")
	assert_eq(settings.play_data_age_ok, SettingsScript.AGE_UNKNOWN, "load_from_disk() resets the age")


func test_age_unknown_writes_no_key() -> void:
	var settings: SettingsScript = _settings()
	settings.set_share_play_data(&"counts")
	settings.flush()
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	assert_false(config.has_section_key("play_data", "play_data_age_ok"), "no age key while unknown")
	assert_false(config.has_section_key("play_data", "play_data_terms_seen"), "no terms seen key while 0")
	_write("[play_data]\n\nshare_play_data=\"anonymous\"\nplay_data_age_ok=\"yes\"\n")
	settings = _settings()
	assert_eq(settings.play_data_age_ok, SettingsScript.AGE_UNKNOWN, "a broken age value is ignored")
	assert_eq(settings.share_play_data, &"anonymous", "an unknown age leaves the level as it is")


func test_stored_detailed_with_age_no_loads_as_counts() -> void:
	_write("[play_data]\n\nshare_play_data=\"detailed\"\nplay_data_age_ok=false\n")
	assert_eq(_settings().share_play_data, &"counts", "detailed with a no reads as level counts only")
	_write("[play_data]\n\nshare_play_data=\"anonymous\"\nplay_data_age_ok=false\n")
	assert_eq(_settings().share_play_data, &"counts", "results only with a no reads as level counts only")
	_write("[play_data]\n\nshare_play_data=\"detailed\"\nplay_data_age_ok=true\n")
	assert_eq(_settings().share_play_data, &"detailed", "a yes keeps detailed")
	_write("[play_data]\n\nshare_play_data=\"off\"\nplay_data_age_ok=false\n")
	assert_eq(_settings().share_play_data, &"off", "off stays off")


func test_age_no_moves_a_results_or_detailed_player_to_counts() -> void:
	for level: StringName in [&"anonymous", &"detailed"]:
		_delete_file()
		var settings: SettingsScript = _settings()
		# A level stored before the age question existed.
		settings.share_play_data = level
		var seen: Array = []
		settings.setting_changed.connect(func(key: StringName, value: Variant) -> void: seen.append([key, value]))
		settings.set_play_data_age_ok(false)
		assert_eq(settings.share_play_data, &"counts", "%s moves to level counts only" % level)
		assert_eq(seen, [[&"play_data_age_ok", false], [&"share_play_data", &"counts"]], "the age change is emitted first (%s)" % level)
	for level: StringName in [&"off", &"counts"]:
		_delete_file()
		var settings: SettingsScript = _settings()
		settings.set_share_play_data(level)
		settings.set_play_data_age_ok(false)
		assert_eq(settings.share_play_data, level, "%s is not changed by a no" % level)


func test_mode_to_ask() -> void:
	PlayTelemetry.web_override = 1
	var settings: SettingsScript = _settings()
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_CHOICES, "never asked -> the choices card")
	settings.set_play_data_asked(true)
	# Levels stored before the age question existed.
	settings.share_play_data = &"anonymous"
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_AGE, "results only, age unknown -> the age")
	settings.share_play_data = &"detailed"
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_AGE, "detailed, age unknown -> the age")
	settings.set_play_data_age_ok(true)
	settings.set_play_data_terms(1)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_TERMS, "detailed, age yes, terms 1 -> the terms")
	settings.set_play_data_terms(2)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "detailed under terms 2 -> nothing")
	settings.set_share_play_data(&"anonymous")
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "results only with a yes -> nothing")
	settings.set_share_play_data(&"counts")
	settings.set_play_data_terms(0)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "level counts only -> nothing")
	PlayTelemetry.web_override = 0
	settings.set_play_data_asked(false)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "off the web -> nothing")
	PlayTelemetry.web_override = -1


func test_keep_is_not_asked_again() -> void:
	PlayTelemetry.web_override = 1
	var settings: SettingsScript = _settings()
	settings.set_play_data_asked(true)
	settings.set_play_data_age_ok(true)
	settings.set_share_play_data(&"detailed")
	settings.set_play_data_terms(1)
	settings.set_play_data_terms_seen(2)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "Keep what I share now is final")
	settings.flush()
	settings.load_from_disk()
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "also after a new launch")
	PlayTelemetry.web_override = -1


# --- the age rule (spec 15.28, 4.4; plan Task 9) --------------------------------

func test_results_and_detailed_need_age_yes() -> void:
	var settings: SettingsScript = _settings()
	for level: StringName in [&"anonymous", &"detailed"]:
		settings.set_share_play_data(level)
		assert_eq(settings.share_play_data, &"off", "%s is refused while the age is unknown" % level)
	settings.set_play_data_age_ok(false)
	for level: StringName in [&"anonymous", &"detailed"]:
		settings.set_share_play_data(level)
		assert_eq(settings.share_play_data, &"off", "%s is refused after a no" % level)
	for level: StringName in [&"counts", &"off"]:
		settings.set_share_play_data(level)
		assert_eq(settings.share_play_data, level, "%s never needs an answer" % level)
	settings.set_play_data_age_ok(true)
	for level: StringName in [&"anonymous", &"detailed"]:
		settings.set_share_play_data(level)
		assert_eq(settings.share_play_data, level, "%s is stored after a yes" % level)


# --- "Not now" (spec 15.37, first run; owner item 6) -----------------------------

## Records every request a PlayTelemetry would send: none is expected.
class Recorder:
	extends PlayTelemetry.Platform
	var requests: Array[Array] = []

	func send(id: int, method: String, path: String, body: String) -> bool:
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return ""


## A new launch: the card was not shown yet, the file is read again.
func _launch(settings: SettingsScript) -> void:
	settings.flush()
	PlayDataConsent.asked_this_launch = false
	settings.load_from_disk()


func test_not_now_stores_only_the_counter() -> void:
	PlayTelemetry.web_override = 1
	PlayDataConsent.asked_this_launch = false
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = PlayTelemetry.new()
	telemetry.settings = settings
	telemetry.queue_path = "user://test_settings_play_data_queue.json"
	var recorder: Recorder = Recorder.new()
	telemetry.use_platform(recorder)
	settings.setting_changed.connect(telemetry._on_setting_changed)
	_nodes.append(telemetry)
	var age_before: int = settings.play_data_age_ok
	var terms_before: int = settings.play_data_terms
	PlayDataConsent.say_not_now(settings)
	assert_eq(settings.play_data_not_now, 1, "one Not now counts one")
	assert_eq(settings.share_play_data, &"off", "sharing stays off")
	assert_false(settings.play_data_asked, "the question is not answered")
	assert_eq(settings.play_data_age_ok, age_before, "the age answer is not touched")
	assert_eq(settings.play_data_terms, terms_before, "the terms are not touched")
	assert_false(telemetry.record({"level_number": 1, "outcome": "win", "stars": 3}), "an attempt after Not now is not queued")
	telemetry.send_count({"level_number": 1, "outcome": "win", "stars": 3})
	assert_eq(recorder.requests, [], "nothing is sent")
	_launch(settings)
	assert_eq(settings.play_data_not_now, 1, "the counter is read back")
	assert_eq(settings.share_play_data, &"off", "and sharing is still off")
	PlayDataConsent.asked_this_launch = false
	if FileAccess.file_exists(telemetry.queue_path):
		DirAccess.remove_absolute(telemetry.queue_path)


func test_not_now_asks_at_most_three_launches() -> void:
	PlayTelemetry.web_override = 1
	var settings: SettingsScript = _settings()
	assert_eq(PlayDataConsent.NOT_NOW_MAX, 3, "three Not now answers end the title's question")
	for launch: int in 3:
		_launch(settings)
		assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_CHOICES, "launch %d asks" % (launch + 1))
		PlayDataConsent.say_not_now(settings)
		assert_eq(settings.share_play_data, &"off", "launch %d: sharing stays off" % (launch + 1))
	_launch(settings)
	assert_eq(settings.play_data_not_now, 3, "three Not now answers are kept")
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "launch 4 does not ask")
	assert_false(settings.play_data_asked, "the question was never answered: it lives in Settings, Progress")
	assert_eq(settings.share_play_data, &"off", "sharing is still off")
	PlayDataConsent.asked_this_launch = false


func test_not_now_once_per_launch() -> void:
	PlayTelemetry.web_override = 1
	PlayDataConsent.asked_this_launch = false
	var settings: SettingsScript = _settings()
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_CHOICES, "asked")
	PlayDataConsent.say_not_now(settings)
	assert_true(PlayDataConsent.asked_this_launch, "the card was shown this launch")
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "not again in the same launch")
	PlayDataConsent.asked_this_launch = false


func test_answer_after_not_now_ends_the_question() -> void:
	PlayTelemetry.web_override = 1
	var settings: SettingsScript = _settings()
	_launch(settings)
	PlayDataConsent.say_not_now(settings)
	_launch(settings)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_CHOICES, "the next launch asks again")
	# What the card's "Level counts only" stores (PlayDataConsent._store()).
	settings.set_play_data_terms(PlayReport.TERMS_VERSION)
	settings.set_play_data_terms_seen(PlayReport.TERMS_VERSION)
	settings.set_share_play_data(PlayReport.DETAIL_COUNTS)
	settings.set_play_data_asked(true)
	assert_true(settings.play_data_asked, "the question is answered")
	_launch(settings)
	assert_eq(PlayDataConsent.mode_to_ask(settings), PlayDataConsent.MODE_NONE, "and not asked again")
	PlayDataConsent.asked_this_launch = false


func test_not_now_counter_read_back_defensively() -> void:
	assert_eq(_settings().play_data_not_now, 0, "a new file: 0")
	_write("[play_data]\n\nplay_data_not_now=-4\n")
	assert_eq(_settings().play_data_not_now, 0, "a negative count reads as 0")
	_write("[play_data]\n\nplay_data_not_now=9\n")
	assert_eq(_settings().play_data_not_now, 3, "a count above 3 reads as 3")
	_write("[play_data]\n\nplay_data_not_now=\"two\"\n")
	assert_eq(_settings().play_data_not_now, 0, "a string reads as 0")
	_write("[play_data]\n\nplay_data_not_now=2\n")
	var settings: SettingsScript = _settings()
	assert_eq(settings.play_data_not_now, 2, "a count is read back")
	settings.set_play_data_not_now(0)
	settings.flush()
	assert_eq(_settings().play_data_not_now, 0, "set back to 0 (Reset progress)")
