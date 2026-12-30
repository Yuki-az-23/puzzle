extends "res://tests/test_base.gd"
## The play data sender (src/systems/play_telemetry.gd, spec 15.21) with a
## recording platform, and the play data settings of SettingsManager. Nothing
## is sent: the driver's `platform` is a recorder, the answers are given by
## the test with answer(). The path of an attempt (spec 15.28): the new keys
## only at Detailed under terms 2, batches that stay under the keepalive
## limit, a downgrade that strips them, a level left for the menu, and the
## events of a queued attempt kept in a file of their own (spec 15.28, 4.2).
## The age answer (plan Task 8): nothing under a number before a "Yes", and a
## "No" deletes what was sent.

const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SETTINGS_PATH: String = "user://test_play_telemetry_settings.cfg"
const QUEUE_PATH: String = "user://test_play_telemetry_queue.json"
const EVENTS_DIR: String = "user://test_play_telemetry_events"


## Records every request; the test answers them.
class Recorder:
	extends PlayTelemetry.Platform
	## [id, method, path, body]
	var requests: Array[Array] = []
	var token: String = ""
	var refuse: bool = false

	func send(id: int, method: String, path: String, body: String) -> bool:
		if refuse:
			return false
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return token

	func last() -> Array:
		return requests[-1]

	func last_body() -> Dictionary:
		var body: Variant = JSON.parse_string(str(requests[-1][3]))
		return body if body is Dictionary else {}

	func answer(status: int, index: int = -1) -> void:
		on_done.call(int(requests[index][0]), status)

	func count(path: String) -> int:
		var total: int = 0
		for request: Array in requests:
			if request[2] == path:
				total += 1
		return total


var _nodes: Array[Node] = []
var _now: int = 0


func before_each() -> void:
	_delete_files()
	PlayTelemetry.web_override = 1


func after_each() -> void:
	PlayTelemetry.web_override = -1
	for node: Node in _nodes:
		node.free()
	_nodes.clear()
	_delete_files()


func _delete_files() -> void:
	for path: String in [SETTINGS_PATH, QUEUE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	for file_name: String in _events_files():
		DirAccess.remove_absolute(EVENTS_DIR.path_join(file_name))
	if DirAccess.dir_exists_absolute(EVENTS_DIR):
		DirAccess.remove_absolute(EVENTS_DIR)


## The files in the scratch events folder.
func _events_files() -> PackedStringArray:
	if not DirAccess.dir_exists_absolute(EVENTS_DIR):
		return PackedStringArray()
	return DirAccess.get_files_at(EVENTS_DIR)


func _settings() -> SettingsScript:
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = SETTINGS_PATH
	settings.load_from_disk()
	_nodes.append(settings)
	return settings


func _clock() -> int:
	return _now


## A sender with a recorder, on `settings` (sharing `share`). The player
## answered "Yes" to the age question first (Task 8: nothing goes out under a
## number before that), unless `age_yes` is false: the level is then one
## stored before the age question existed (Task 9: the setter refuses Results
## only and Detailed without a "Yes").
func _telemetry(settings: SettingsScript, share: StringName = PlayReport.DETAIL_DETAILED, age_yes: bool = true) -> PlayTelemetry:
	if age_yes:
		settings.set_play_data_age_ok(true)
		settings.set_share_play_data(share)
	else:
		settings.share_play_data = share
	var telemetry: PlayTelemetry = PlayTelemetry.new()
	telemetry.settings = settings
	telemetry.queue_path = QUEUE_PATH
	telemetry.events_dir = EVENTS_DIR
	telemetry.clock = _clock
	telemetry.use_platform(Recorder.new())
	settings.setting_changed.connect(telemetry._on_setting_changed)
	_nodes.append(telemetry)
	return telemetry


func _summary(level: int = 3) -> Dictionary:
	return {
		"level_number": level, "outcome": &"win", "stars": 2, "score": 300,
		"turns_played": 1, "turns_total": 1, "entropy_enabled": false,
		"timing": {"total": 12.0, "plan_total": 10.0, "replay_total": 2.0},
		"attempt_no": 1, "rewinds_used": 0,
		"attempt_record": {"turns": [{"turn": 0, "arrangement": [[ADDER, 1, 1, 1, 0]], "collected": 1, "lost": 0, "losses": []}]},
	}


func test_detailed_attempt_is_posted_with_turns() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	assert_true(telemetry.record(_summary()))
	assert_eq(recorder.requests.size(), 1)
	assert_eq(recorder.last()[1], "POST")
	assert_eq(recorder.last()[2], PlayTelemetry.PATH_ATTEMPTS)
	var body: Dictionary = recorder.last_body()
	assert_eq(body["tester_id"], settings.get_tester_id())
	assert_eq(body["platform"], "web")
	assert_eq(body["detail"], "detailed")
	assert_eq((body["attempts"] as Array).size(), 1)
	assert_true((body["attempts"][0] as Dictionary).has("turns"))
	assert_eq(telemetry.queued_count(), 1, "kept until the server answers")
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)


func test_anonymous_sends_no_turns() -> void:
	var telemetry: PlayTelemetry = _telemetry(_settings(), PlayReport.DETAIL_ANONYMOUS)
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary())
	var body: Dictionary = recorder.last_body()
	assert_eq(body["detail"], "anonymous")
	assert_false((body["attempts"][0] as Dictionary).has("turns"))


func test_nothing_when_off_or_not_web() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_OFF)
	var recorder: Recorder = telemetry.platform
	assert_false(telemetry.record(_summary()), "sharing is off by default")
	assert_eq(recorder.requests.size(), 0)
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	PlayTelemetry.web_override = 0
	assert_false(telemetry.record(_summary()), "desktop never sends")
	assert_false(telemetry.try_link())
	assert_eq(recorder.requests.size(), 0)
	assert_false(FileAccess.file_exists(QUEUE_PATH), "and never writes the queue")
	assert_eq(telemetry.queued_count(), 0)


func test_one_request_at_a_time_and_failures_stay() -> void:
	var telemetry: PlayTelemetry = _telemetry(_settings())
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary(1))
	telemetry.record(_summary(2))
	assert_eq(recorder.requests.size(), 1, "the second waits for the first")
	recorder.answer(0)
	assert_eq(telemetry.queued_count(), 2, "offline: both stay")
	assert_true(telemetry.send_queued())
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 2, "they go together")
	recorder.answer(503)
	assert_eq(telemetry.queued_count(), 2)
	telemetry.send_queued()
	recorder.answer(400)
	assert_eq(telemetry.queued_count(), 2, "a batch refusal: each goes again alone")
	recorder.answer(400)
	recorder.answer(400)
	assert_eq(telemetry.queued_count(), 0, "a schema refusal of one attempt is dropped, never resent")


func test_success_sends_the_next_batch() -> void:
	var telemetry: PlayTelemetry = _telemetry(_settings())
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	for i: int in 25:
		telemetry.record(_summary(1 + i % 25))
	assert_eq(telemetry.queued_count(), 25)
	recorder.refuse = false
	telemetry.send_queued()
	assert_eq((recorder.last_body()["attempts"] as Array).size(), PlayReport.BATCH_MAX)
	recorder.answer(200)
	assert_eq(recorder.requests.size(), 2, "the rest went at once")
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 5)
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)


## THE BUILD THAT PLAYED IT (spec 15.40 amended): a queued attempt keeps
## the build that queued it, a batch carries that build (not the build that
## sends it) and never mixes builds, and an entry queued before builds were
## stamped (before 0.41.0, in the 48-level numbering) is dropped at load
## with its events file.
func test_a_queued_attempt_goes_out_under_the_build_that_played_it() -> void:
	var settings: SettingsScript = _settings()
	var tester: String = settings.get_tester_id()
	var entries: Array = []
	for build: Variant in ["0.40.9", "0.40.9", PlayReport.build_id(), null]:
		var item: Dictionary = PlayReport.attempt(_summary(13), PlayReport.DETAIL_DETAILED,
			PlayReport.new_uuid(), PlayReport.iso_now(), PlayReport.TERMS_VERSION)
		var entry: Dictionary = {"tester_id": tester, "detail": "detailed", "attempt": item}
		if build != null:
			entry["build"] = build
		entries.append(entry)
	var file: FileAccess = FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"linked_tester": "", "link_declined": false, "sent_testers": [], "queue": entries}))
	file.close()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	assert_eq(telemetry.queued_count(), 3, "the entry with no build is dropped")
	recorder.refuse = false
	assert_true(telemetry.send_queued())
	assert_eq(str(recorder.last_body()["build"]), "0.40.9", "the old attempts go out under their own build")
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 2, "and only they")
	recorder.answer(200)
	assert_eq(str(recorder.last_body()["build"]), PlayReport.build_id(), "then the new build's attempt, alone")
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 1)
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)
	telemetry.record(_summary(4))
	assert_eq(telemetry.queued_count(), 1, "the new attempt waits for its answer")
	assert_eq(str(telemetry.queued()[0].get("build", "")), PlayReport.build_id(), "a new attempt is stamped with this build")


func test_queue_is_capped_and_kept_on_disk() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	for i: int in PlayTelemetry.QUEUE_MAX + 5:
		telemetry.record(_summary())
	assert_eq(telemetry.queued_count(), PlayTelemetry.QUEUE_MAX)
	assert_true(FileAccess.file_exists(QUEUE_PATH))
	var again: PlayTelemetry = _telemetry(settings)
	assert_eq(again.queued().size(), PlayTelemetry.QUEUE_MAX, "a new launch reads it back")
	assert_eq(again.queued()[0]["tester_id"], settings.get_tester_id())


func test_a_broken_queue_file_is_ignored() -> void:
	var file: FileAccess = FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	var telemetry: PlayTelemetry = _telemetry(_settings())
	assert_eq(telemetry.queued().size(), 0)
	var good: FileAccess = FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	good.store_string(JSON.stringify({"queue": [{"tester_id": "x", "detail": "detailed", "attempt": {}}, 7]}))
	good.close()
	var other: PlayTelemetry = _telemetry(_settings())
	assert_eq(other.queued().size(), 0, "entries without a UUID tester are skipped")


func test_turning_off_empties_the_queue_and_down_drops_turns() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	telemetry.record(_summary())
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	assert_eq(telemetry.queued()[0]["detail"], "anonymous")
	assert_false((telemetry.queued()[0]["attempt"] as Dictionary).has("turns"))
	settings.set_share_play_data(PlayReport.DETAIL_OFF)
	assert_eq(telemetry.queued_count(), 0)


func test_count_sent_at_every_level_but_off() -> void:
	for level: StringName in [PlayReport.DETAIL_COUNTS, PlayReport.DETAIL_ANONYMOUS, PlayReport.DETAIL_DETAILED]:
		var telemetry: PlayTelemetry = _telemetry(_settings(), level)
		var recorder: Recorder = telemetry.platform
		assert_true(telemetry.send_count(_summary()), String(level))
		assert_eq(recorder.count(PlayTelemetry.COUNT_PATH), 1, String(level))
		assert_eq(recorder.last()[1], "POST")
		var body: Dictionary = recorder.last_body()
		var keys: Array = body.keys()
		keys.sort()
		assert_eq(keys, ["build", "first_win", "level", "outcome", "stars"], String(level))
		assert_eq(body["level"], 3)
		assert_eq(body["outcome"], "win")
		assert_eq(body["stars"], 2)
		assert_true(str(body["build"]).length() > 0)
	var off: PlayTelemetry = _telemetry(_settings(), PlayReport.DETAIL_OFF)
	assert_false(off.send_count(_summary()))
	assert_eq((off.platform as Recorder).requests.size(), 0)


func test_counts_level_queues_no_attempt() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_COUNTS)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	telemetry._on_level_finished(_summary())
	assert_eq(telemetry.queued_count(), 0)
	assert_eq(recorder.count(PlayTelemetry.COUNT_PATH), 1)
	assert_eq(recorder.count(PlayTelemetry.PATH_ATTEMPTS), 0)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), 0)
	assert_false(telemetry.record(_summary()))
	assert_false(telemetry.send_queued())
	assert_false(telemetry.try_link())
	assert_false(FileAccess.file_exists(QUEUE_PATH), "no queue file")


func test_count_not_retried() -> void:
	for level: StringName in [PlayReport.DETAIL_COUNTS, PlayReport.DETAIL_ANONYMOUS]:
		var telemetry: PlayTelemetry = _telemetry(_settings(), level)
		var recorder: Recorder = telemetry.platform
		telemetry._on_level_finished(_summary())
		var count_index: int = -1
		for i: int in recorder.requests.size():
			if recorder.requests[i][2] == PlayTelemetry.COUNT_PATH:
				count_index = i
		assert_true(count_index >= 0, String(level))
		recorder.answer(0, count_index)
		telemetry.send_queued()
		telemetry._on_level_started(null)
		assert_eq(recorder.count(PlayTelemetry.COUNT_PATH), 1, String(level))
		for request: Array in recorder.requests:
			if request[2] == PlayTelemetry.PATH_ATTEMPTS:
				assert_false(str(request[3]).contains("first_win"), "no attempt carries the count")
		if level == PlayReport.DETAIL_COUNTS:
			assert_eq(telemetry.queued_count(), 0)
			assert_false(FileAccess.file_exists(QUEUE_PATH))
		_delete_files()


func test_send_queued_does_nothing_at_counts() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_ANONYMOUS)
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	telemetry.record(_summary())
	assert_eq(telemetry.queued_count(), 1)
	recorder.refuse = false
	# Set the level directly: the setting-changed handler would empty the queue.
	settings.share_play_data = PlayReport.DETAIL_COUNTS
	assert_false(telemetry.send_queued())
	assert_eq(recorder.requests.size(), 0)


func test_down_to_counts_empties_queue_and_unlinks() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	assert_true(telemetry.try_link())
	recorder.answer(204)
	var linked: String = settings.get_tester_id()
	recorder.refuse = true
	telemetry.record(_summary())
	assert_eq(telemetry.queued_count(), 1)
	settings.set_share_play_data(PlayReport.DETAIL_COUNTS)
	assert_eq(telemetry.queued_count(), 0)
	assert_ne(settings.get_tester_id(), linked, "a new, unlinked id")
	assert_true(linked in telemetry.sent_testers(), "the linked id stays deletable")
	recorder.refuse = false
	var before: int = recorder.count(PlayTelemetry.PATH_LINK)
	telemetry._on_level_started(null)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), before)
	assert_eq(recorder.count(PlayTelemetry.PATH_ATTEMPTS), 0)


func test_counts_level_is_saved_and_loaded() -> void:
	var settings: SettingsScript = _settings()
	settings.set_share_play_data(PlayReport.DETAIL_COUNTS)
	settings.flush()
	assert_eq(_settings().share_play_data, PlayReport.DETAIL_COUNTS)


func test_desktop_sends_no_count() -> void:
	var telemetry: PlayTelemetry = _telemetry(_settings(), PlayReport.DETAIL_COUNTS)
	PlayTelemetry.web_override = 0
	assert_false(telemetry.send_count(_summary()))
	assert_eq((telemetry.platform as Recorder).requests.size(), 0)


func test_link_once_when_the_landing_page_left_a_token() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	assert_false(telemetry.try_link(), "no token, nothing to link")
	recorder.token = "t".repeat(32)
	assert_true(telemetry.try_link())
	assert_eq(recorder.last()[2], PlayTelemetry.PATH_LINK)
	assert_eq(recorder.last_body(), {"tester_id": settings.get_tester_id(), "token": recorder.token})
	assert_false(telemetry.try_link(), "one at a time")
	recorder.answer(204)
	assert_false(telemetry.try_link(), "linked")
	telemetry.record(_summary())
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), 1, "once")


func test_link_waits_for_detailed_and_retries_offline() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_OFF)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	assert_false(telemetry.try_link(), "no link while sharing is off")
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), 1, "turning detailed sharing on links")
	recorder.answer(0)
	assert_true(telemetry.try_link(), "offline: tried again later")


func test_results_only_is_never_linked() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_OFF)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	assert_false(telemetry.try_link())
	telemetry.record(_summary())
	telemetry._on_level_started(null)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), 0, "results only sends no link request")
	assert_eq(recorder.count(PlayTelemetry.PATH_ATTEMPTS), 1)


func test_results_sent_before_detailed_are_never_linked() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_ANONYMOUS)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	telemetry.record(_summary())
	var anonymous: String = str(recorder.last_body()["tester_id"])
	assert_eq(recorder.last_body()["detail"], "anonymous")
	recorder.answer(200)
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), 1, "Detailed links")
	assert_eq(recorder.last()[2], PlayTelemetry.PATH_LINK)
	var linked: String = str(recorder.last_body()["tester_id"])
	assert_ne(linked, anonymous, "the link names a new id, not the one the results went under")
	assert_eq(settings.get_tester_id(), linked)
	assert_true(anonymous in telemetry.sent_testers(), "the results-only id stays deletable")


func test_queued_results_stay_unlinked_when_detailed_is_picked() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_ANONYMOUS)
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	telemetry.record(_summary())
	var anonymous: String = settings.get_tester_id()
	recorder.refuse = false
	recorder.token = "t".repeat(32)
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	assert_ne(settings.get_tester_id(), anonymous, "a new id before the link")
	assert_eq(telemetry.queued()[0]["tester_id"], anonymous, "the queued result keeps its unlinked id")
	assert_eq(telemetry.queued()[0]["detail"], "anonymous")
	for request: Array in recorder.requests:
		if request[2] == PlayTelemetry.PATH_LINK:
			assert_ne(str((JSON.parse_string(str(request[3])) as Dictionary)["tester_id"]), anonymous)


func test_a_fresh_id_is_kept_when_detailed_is_picked() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_OFF)
	var id: String = settings.get_tester_id()
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	assert_eq(settings.get_tester_id(), id, "nothing was sent under it: no new id")
	assert_eq(telemetry.queued_count(), 0)


func test_going_below_detailed_unlinks_with_a_new_tester_id() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	assert_true(telemetry.try_link())
	recorder.answer(204)
	var linked: String = settings.get_tester_id()
	recorder.refuse = true
	telemetry.record(_summary())
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	assert_ne(settings.get_tester_id(), linked, "results only goes under a new, unlinked id")
	assert_eq(telemetry.queued()[0]["tester_id"], settings.get_tester_id(), "the queued attempt moved with it")
	recorder.refuse = false
	var before: int = recorder.count(PlayTelemetry.PATH_LINK)
	telemetry._on_level_started(null)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), before, "and it is not linked")
	assert_true(linked in telemetry.sent_testers(), "the linked id stays deletable")


func test_a_refused_batch_goes_again_one_by_one() -> void:
	var telemetry: PlayTelemetry = _telemetry(_settings())
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	for i: int in 3:
		telemetry.record(_summary(1 + i))
	recorder.refuse = false
	telemetry.send_queued()
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 3)
	recorder.answer(400)
	assert_eq(telemetry.queued_count(), 3, "nothing dropped for a batch refusal")
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 1, "each goes again on its own")
	recorder.answer(200)
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 1)
	recorder.answer(400)
	assert_eq(telemetry.queued_count(), 1, "the one refused alone is dropped")
	assert_eq((recorder.last_body()["attempts"] as Array).size(), 1, "and the last goes on its own")
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)


func test_a_lost_answer_does_not_block_forever() -> void:
	var telemetry: PlayTelemetry = _telemetry(_settings())
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary())
	assert_true(telemetry.is_busy())
	assert_false(telemetry.send_queued())
	_now += PlayTelemetry.REQUEST_TIMEOUT_MSEC + 1
	assert_true(telemetry.send_queued())
	assert_eq(recorder.requests.size(), 2)


func test_delete_my_data() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	telemetry.record(_summary())
	recorder.refuse = false
	var old_id: String = settings.get_tester_id()
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	assert_true(telemetry.delete_my_data())
	assert_eq(telemetry.queued_count(), 0, "the queue goes at once")
	assert_eq(recorder.last()[1], "DELETE")
	assert_eq(recorder.last()[2], "/api/testers/" + old_id)
	var new_id: String = settings.get_tester_id()
	assert_ne(new_id, old_id, "a new tester id at once")
	assert_true(PlayReport.is_uuid(new_id))
	recorder.answer(500)
	assert_eq(results, [false])
	assert_true(old_id in telemetry.deletes_pending(), "a failed id stays for the next try")
	var count: int = recorder.requests.size()
	telemetry.delete_my_data()
	var paths: Array[String] = []
	for request: Array in recorder.requests.slice(count):
		paths.append(str(request[1]) + " " + str(request[2]))
	assert_eq(paths, ["DELETE /api/testers/" + old_id, "DELETE /api/testers/" + new_id], "the failed one goes again")
	recorder.answer(204, count)
	recorder.answer(204, count + 1)
	assert_eq(results, [false, true])
	assert_eq(telemetry.sent_testers(), [] as Array[String])


func test_a_level_finished_during_a_delete_goes_under_the_new_id() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary(1))
	var old_id: String = settings.get_tester_id()
	assert_true(telemetry.is_busy(), "an attempts request is on its way")
	telemetry.delete_my_data()
	assert_true(telemetry.deleted_sent_data(), "something had been sent")
	var delete_index: int = recorder.requests.size() - 1
	assert_eq(recorder.requests[delete_index][2], "/api/testers/" + old_id)
	recorder.refuse = true
	telemetry.record(_summary(2))
	assert_eq(telemetry.queued()[0]["tester_id"], settings.get_tester_id(), "queued under the new id")
	assert_ne(settings.get_tester_id(), old_id)
	recorder.refuse = false
	recorder.answer(204, delete_index)
	# The old batch reaches the server after the DELETE: delete again.
	recorder.answer(200, 0)
	assert_eq(recorder.last()[1], "DELETE")
	assert_eq(recorder.last()[2], "/api/testers/" + old_id, "the late batch is deleted too")


func test_a_delete_after_a_reset_reaches_the_old_id() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary())
	recorder.answer(200)
	var first: String = settings.get_tester_id()
	settings.renew_tester_id()   # what Reset progress does
	telemetry.record(_summary())
	recorder.answer(200)
	var second: String = settings.get_tester_id()
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	telemetry.delete_my_data()
	var paths: Array[String] = []
	for request: Array in recorder.requests.slice(2):
		paths.append(str(request[2]))
	assert_eq(paths, ["/api/testers/" + first, "/api/testers/" + second])
	recorder.answer(204, 2)
	assert_eq(results, [], "waits for every answer")
	recorder.answer(204, 3)
	assert_eq(results, [true])
	assert_eq(telemetry.sent_testers(), [] as Array[String], "nothing left to delete")


func test_no_link_again_after_a_delete_until_detailed_is_picked() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	telemetry.try_link()
	recorder.answer(204)
	telemetry.delete_my_data()
	recorder.answer(204)
	var links: int = recorder.count(PlayTelemetry.PATH_LINK)
	telemetry._on_level_started(null)
	assert_false(telemetry.try_link(), "the new id is not linked by itself")
	var again: PlayTelemetry = _telemetry(settings)
	assert_false(again.try_link(), "not after a new launch either")
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), links)
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), links + 1, "picking Detailed again links")


func test_detailed_picked_again_links_after_a_delete() -> void:
	# Settings' Share row: Detailed picked while it is already chosen emits no
	# setting_changed, so the row calls detailed_picked_again().
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	telemetry.try_link()
	recorder.answer(204)
	telemetry.delete_my_data()
	recorder.answer(204)
	var links: int = recorder.count(PlayTelemetry.PATH_LINK)
	assert_false(telemetry.try_link(), "declined after the delete")
	telemetry.detailed_picked_again()
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), links + 1, "Detailed picked again links the new id")
	recorder.answer(204)
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	var count: int = recorder.count(PlayTelemetry.PATH_LINK)
	telemetry.detailed_picked_again()
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), count, "below Detailed it does nothing")


func test_delete_without_a_tester_id_or_off_the_web() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	assert_true(telemetry.delete_my_data())
	assert_eq(recorder.requests.size(), 0, "never made an id: nothing to ask")
	assert_eq(results, [true])
	assert_false(telemetry.deleted_sent_data(), "and nothing was deleted")
	PlayTelemetry.web_override = 0
	assert_false(telemetry.delete_my_data())
	assert_eq(recorder.requests.size(), 0)


func test_settings_play_data_defaults_and_round_trip() -> void:
	var settings: SettingsScript = _settings()
	assert_eq(settings.share_play_data, &"off", "no sharing until asked")
	assert_false(settings.play_data_asked)
	assert_eq(settings.tester_id, "", "no id until needed")
	var id: String = settings.get_tester_id()
	assert_true(PlayReport.is_uuid(id))
	assert_eq(settings.get_tester_id(), id, "kept")
	settings.set_play_data_age_ok(true)
	settings.set_share_play_data(&"anonymous")
	settings.set_play_data_asked(true)
	settings.flush()
	var reloaded: SettingsScript = _settings()
	assert_eq(reloaded.share_play_data, &"anonymous")
	assert_true(reloaded.play_data_asked)
	assert_eq(reloaded.get_tester_id(), id)
	var renewed: String = reloaded.renew_tester_id()
	assert_ne(renewed, id)
	assert_eq(reloaded.get_tester_id(), renewed)


func test_settings_refuse_bad_play_data_values() -> void:
	var settings: SettingsScript = _settings()
	settings.set_share_play_data(&"everything")
	assert_eq(settings.share_play_data, &"off")
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	file.store_string("[play_data]\n\nshare_play_data=\"all\"\nplay_data_asked=3\ntester_id=\"nope\"\n")
	file.close()
	var odd: SettingsScript = _settings()
	assert_eq(odd.share_play_data, &"off")
	assert_false(odd.play_data_asked)
	assert_eq(odd.tester_id, "")


func test_untouched_settings_write_no_play_data() -> void:
	var settings: SettingsScript = _settings()
	settings.set_high_contrast(true)
	settings.flush()
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	assert_false(config.has_section("play_data"))


# ----------------------------------------------------------------------------
# The path of an attempt (spec 15.28)
# ----------------------------------------------------------------------------

const CONTEXT: Dictionary = {
	"lang": "en", "form": "landscape", "compact": false, "font_scale": 1.0, "touch_only": false,
	"reduced_motion": false, "timer": "standard", "tutorial": "none",
}


## A summary whose events take about `event_bytes` bytes as JSON.
func _summary_with_events(event_bytes: int, level: int = 3) -> Dictionary:
	var summary: Dictionary = _summary(level)
	var events: Array[Dictionary] = []
	var size: int = 2
	var i: int = 0
	while size < event_bytes:
		var event: Dictionary = {"k": "refuse", "t": 80000.0 + i * 0.5, "w": 1, "via": "touch", "what": "place",
			"why": "occupied", "on": "operator", "cell": [-1000, -1000]}
		size += JSON.stringify(event).to_utf8_buffer().size() + 1
		events.append(event)
		i += 1
	summary["actions"] = events
	summary["actions_overflow"] = {}
	summary["context"] = CONTEXT.duplicate()
	summary["first_win"] = true
	(summary["timing"] as Dictionary)["waves"] = [{"wave": 1, "plan": 10.0, "replay": 2.0, "auto": false}]
	return summary


## A sender at Detailed under terms 2, with nothing sent while it fills.
func _detailed_terms_2() -> PlayTelemetry:
	var settings: SettingsScript = _settings()
	settings.set_play_data_terms(PlayReport.TERMS_VERSION)
	var telemetry: PlayTelemetry = _telemetry(settings)
	(telemetry.platform as Recorder).refuse = true
	return telemetry


func _body_size(request: Array) -> int:
	return str(request[3]).to_utf8_buffer().size()


func _body_ids(request: Array) -> Array:
	var ids: Array = []
	var body: Variant = JSON.parse_string(str(request[3]))
	for item: Variant in (body as Dictionary)["attempts"]:
		ids.append((item as Dictionary)["client_id"])
	return ids


func _queued_ids(telemetry: PlayTelemetry) -> Array:
	var ids: Array = []
	for entry: Dictionary in telemetry.queued():
		ids.append((entry["attempt"] as Dictionary)["client_id"])
	return ids


func test_an_attempt_with_a_large_log_goes_alone() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary_with_events(500, 1))
	telemetry.record(_summary_with_events(35_000, 2))
	telemetry.record(_summary_with_events(500, 3))
	var ids: Array = _queued_ids(telemetry)
	assert_true((telemetry.queued()[1]["attempt"] as Dictionary).has("events"))
	recorder.refuse = false
	assert_true(telemetry.send_queued())
	assert_eq(recorder.requests.size(), 1)
	assert_eq(_body_ids(recorder.last()), [ids[0], ids[2]], "the large one is passed over")
	recorder.answer(200)
	assert_eq(recorder.requests.size(), 2)
	assert_eq(_body_ids(recorder.last()), [ids[1]], "then it goes alone")
	for request: Array in recorder.requests:
		assert_true(_body_size(request) <= PlayTelemetry.KEEPALIVE_MAX_BYTES, "%d bytes" % _body_size(request))
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)


## Sending must not read back, parse and serialise the events of attempts it
## then passes over: on a phone that is up to 40 kB each, on the main thread,
## at every start of a level while the queue cannot be sent.
func test_a_send_does_not_open_the_logs_it_passes_over() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary_with_events(500, 1))
	for level: int in [2, 3, 4]:
		telemetry.record(_summary_with_events(35_000, level))
	telemetry.record(_summary_with_events(500, 5))
	var ids: Array = _queued_ids(telemetry)
	for entry: Dictionary in _raw_queue():
		assert_true(int(entry.get("events_bytes", 0)) > 0, "the size of the events is kept with the entry")
	recorder.refuse = false
	telemetry.events_reads = 0
	assert_true(telemetry.send_queued())
	assert_eq(_body_ids(recorder.last()), [ids[0], ids[4]], "the two small ones share a batch")
	assert_eq(telemetry.events_reads, 2, "only the logs that are sent were read")
	assert_eq(_body_size(recorder.last()), str(recorder.last()[3]).length(), "plain ASCII: the size is the length")
	# Each large one then goes alone, read once.
	for expected: int in [1, 2, 3]:
		telemetry.events_reads = 0
		recorder.answer(200)
		assert_eq(_body_ids(recorder.last()), [ids[expected]])
		assert_eq(telemetry.events_reads, 1)
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)


## A batch that would pass the keepalive limit is closed from the sizes kept
## with the entries, without opening the log that does not fit.
func test_a_full_batch_is_closed_without_opening_the_next_log() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	for level: int in [1, 2, 3, 4]:
		telemetry.record(_summary_with_events(25_000, level))
	recorder.refuse = false
	telemetry.events_reads = 0
	telemetry.send_queued()
	assert_eq(_body_ids(recorder.last()).size(), 2, "two of 25,000 bytes fit")
	assert_eq(telemetry.events_reads, 2, "the third was not opened")
	assert_true(_body_size(recorder.last()) <= PlayTelemetry.KEEPALIVE_MAX_BYTES)


func test_a_large_log_first_in_the_queue_closes_its_batch() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary_with_events(35_000, 1))
	telemetry.record(_summary_with_events(500, 2))
	var ids: Array = _queued_ids(telemetry)
	recorder.refuse = false
	telemetry.send_queued()
	assert_eq(_body_ids(recorder.last()), [ids[0]])
	recorder.answer(200)
	assert_eq(_body_ids(recorder.last()), [ids[1]])


func test_two_small_logs_share_a_batch() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary_with_events(10_000, 1))
	telemetry.record(_summary_with_events(10_000, 2))
	recorder.refuse = false
	telemetry.send_queued()
	assert_eq(recorder.requests.size(), 1)
	assert_eq(_body_ids(recorder.last()).size(), 2)
	var body: Dictionary = recorder.last_body()
	assert_true((body["attempts"][0] as Dictionary).has("events"))


func test_a_batch_with_events_stays_under_the_keepalive_limit() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	for level: int in [1, 2, 3]:
		telemetry.record(_summary_with_events(25_000, level))
	recorder.refuse = false
	telemetry.send_queued()
	var sizes: Array[int] = []
	while recorder.requests.size() > sizes.size():
		var request: Array = recorder.last()
		sizes.append(_body_ids(request).size())
		assert_true(_body_size(request) <= PlayTelemetry.KEEPALIVE_MAX_BYTES,
			"%d bytes: sent with keepalive" % _body_size(request))
		recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)
	assert_true(sizes.size() >= 2, "never three in one: %s" % str(sizes))
	assert_eq(sizes[0], 2, "two of 25,000 bytes share one")


func test_attempts_without_events_still_batch_to_the_body_limit() -> void:
	# Detailed under terms 1: long per-wave turns but no events.
	var telemetry: PlayTelemetry = _telemetry(_settings())
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	var arrangement: Array = []
	for i: int in 30:
		arrangement.append([ADDER, i, i, 1, 0])
	var turns: Array = []
	for turn: int in 10:
		turns.append({"turn": turn, "arrangement": arrangement, "collected": 1, "lost": 0, "losses": []})
	for level: int in 6:
		var summary: Dictionary = _summary_with_events(20_000, level + 1)
		summary["attempt_record"] = {"turns": turns}
		telemetry.record(summary)
	assert_false((telemetry.queued()[0]["attempt"] as Dictionary).has("events"), "terms 1: no events")
	recorder.refuse = false
	telemetry.send_queued()
	assert_eq(recorder.requests.size(), 1)
	assert_eq(_body_ids(recorder.last()).size(), 6, "all in one batch")
	assert_true(_body_size(recorder.last()) > PlayTelemetry.KEEPALIVE_MAX_BYTES, "%d bytes" % _body_size(recorder.last()))
	assert_true(_body_size(recorder.last()) <= PlayTelemetry.BODY_MAX_BYTES)


func test_downgrade_strips_actions() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var settings: SettingsScript = telemetry.settings
	telemetry.record(_summary_with_events(2_000, 1))
	telemetry.record(_summary_with_events(2_000, 2))
	for entry: Dictionary in telemetry.queued():
		assert_true((entry["attempt"] as Dictionary).has("events"))
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	assert_eq(telemetry.queued_count(), 2)
	for entry: Dictionary in telemetry.queued():
		var item: Dictionary = entry["attempt"]
		assert_false(item.has("turns"))
		for key: String in PlayReport.ACTION_KEYS:
			assert_false(item.has(key), "a downgrade strips " + key)
	var file_text: String = FileAccess.get_file_as_string(QUEUE_PATH)
	assert_false(file_text.contains("\"events\""), "and the queue file no longer holds them")


func test_level_left_queues_an_incomplete_attempt_only_at_detailed_terms_2() -> void:
	var cases: Array[Array] = [
		[PlayReport.DETAIL_DETAILED, 2, true], [PlayReport.DETAIL_DETAILED, 1, false],
		[PlayReport.DETAIL_ANONYMOUS, 2, false], [PlayReport.DETAIL_COUNTS, 2, false],
		[PlayReport.DETAIL_OFF, 2, false],
	]
	for case: Array in cases:
		_delete_files()
		var settings: SettingsScript = _settings()
		settings.set_play_data_terms(case[1])
		var telemetry: PlayTelemetry = _telemetry(settings, case[0])
		var recorder: Recorder = telemetry.platform
		var summary: Dictionary = _summary_with_events(500)
		summary["outcome"] = &"incomplete"
		summary["first_win"] = false
		var label: String = "%s + terms %d" % case.slice(0, 2)
		assert_eq(telemetry.record_left(summary), case[2], label)
		assert_eq(recorder.count(PlayTelemetry.COUNT_PATH), 0, label + ": never a count")
		if case[2]:
			assert_eq(telemetry.queued_count(), 1, label)
			var item: Dictionary = telemetry.queued()[0]["attempt"]
			assert_eq(item["outcome"], "incomplete")
			assert_true(item.has("events"))
			assert_eq(item["first_win"], false)
		else:
			assert_eq(telemetry.queued_count(), 0, label + ": nothing queued")
	PlayTelemetry.web_override = 0
	var desktop: PlayTelemetry = _detailed_terms_2()
	assert_false(desktop.record_left(_summary_with_events(500)), "off the web nothing is queued")


func test_record_passes_the_terms() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	assert_eq(telemetry.terms(), 0, "a new player agreed to no terms")
	telemetry.record(_summary_with_events(500, 1))
	assert_false((recorder.last_body()["attempts"][0] as Dictionary).has("events"), "terms 0: the old keys")
	recorder.answer(200)
	settings.set_play_data_terms(PlayReport.TERMS_VERSION)
	assert_eq(telemetry.terms(), 2)
	telemetry.record(_summary_with_events(500, 2))
	var item: Dictionary = recorder.last_body()["attempts"][0]
	for key: String in ["events", "context", "waves", "first_win"]:
		assert_true(item.has(key), key)
	var bare: PlayTelemetry = PlayTelemetry.new()
	_nodes.append(bare)
	assert_eq(bare.terms(), 1, "no settings: terms 1")


# --- the events of a queued attempt in a file of their own (spec 15.28, 4.2) ---

func _raw_queue() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUEUE_PATH))
	return (data as Dictionary)["queue"] if data is Dictionary else []


func test_events_live_in_their_own_file() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var summary: Dictionary = _summary_with_events(5_000, 1)
	telemetry.record(summary)
	telemetry.record(_summary(2))
	var raw: Array = _raw_queue()
	assert_eq(raw.size(), 2)
	var item: Dictionary = (raw[0] as Dictionary)["attempt"]
	var client_id: String = item["client_id"]
	assert_false(item.has("events"), "the queue file holds no events")
	assert_true(item.has("context") and item.has("waves"), "the rest of the attempt stays in the queue")
	assert_eq((raw[0] as Dictionary).get("events_file"), client_id, "the entry names its file")
	assert_false((raw[1] as Dictionary).has("events_file"), "an attempt without events has no file")
	assert_false(FileAccess.get_file_as_string(QUEUE_PATH).contains("\"events\""))
	assert_eq(_events_files(), PackedStringArray([client_id + ".json"]), "one file, named by the client id")
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(EVENTS_DIR.path_join(client_id + ".json")))
	var queued: Dictionary = telemetry.queued()[0]["attempt"]
	assert_eq(on_disk, queued["events"], "queued() puts the events back")
	assert_true((queued["events"] as Array).size() > 20, "%d events" % (queued["events"] as Array).size())
	var again: PlayTelemetry = _telemetry(telemetry.settings)
	assert_eq(again.queued()[0]["attempt"]["events"], queued["events"], "a new launch reads them back")
	assert_true(FileAccess.get_file_as_string(QUEUE_PATH).length() < 3_000, "the queue file stays small: %d" % FileAccess.get_file_as_string(QUEUE_PATH).length())


func test_a_sent_attempt_removes_its_file() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary_with_events(2_000, 1))
	assert_eq(_events_files().size(), 1)
	recorder.refuse = false
	assert_true(telemetry.send_queued())
	var body: Dictionary = recorder.last_body()
	assert_true((body["attempts"][0] as Dictionary).has("events"), "the events go back into the body")
	assert_eq(((body["attempts"][0] as Dictionary)["events"] as Array).size(),
		(_summary_with_events(2_000, 1)["actions"] as Array).size())
	recorder.answer(503)
	assert_eq(_events_files().size(), 1, "a failed send keeps the file")
	telemetry.send_queued()
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)
	assert_eq(_events_files().size(), 0, "sent: the file is gone")
	telemetry.record(_summary_with_events(2_000, 2))
	recorder.answer(400)
	assert_eq(_events_files().size(), 0, "refused for good: the file is gone too")


func test_downgrade_and_delete_remove_every_events_file() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var settings: SettingsScript = telemetry.settings
	telemetry.record(_summary_with_events(2_000, 1))
	telemetry.record(_summary_with_events(2_000, 2))
	assert_eq(_events_files().size(), 2)
	settings.set_share_play_data(PlayReport.DETAIL_ANONYMOUS)
	assert_eq(telemetry.queued_count(), 2)
	assert_eq(_events_files().size(), 0, "results only: the files go")
	for entry: Variant in _raw_queue():
		assert_false((entry as Dictionary).has("events_file"))
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	telemetry.record(_summary_with_events(2_000, 3))
	assert_eq(_events_files().size(), 1)
	settings.set_share_play_data(PlayReport.DETAIL_COUNTS)
	assert_eq(_events_files().size(), 0, "level counts: the queue and the files go")
	settings.set_share_play_data(PlayReport.DETAIL_DETAILED)
	telemetry.record(_summary_with_events(2_000, 4))
	telemetry.record(_summary_with_events(2_000, 5))
	assert_eq(_events_files().size(), 2)
	telemetry.delete_my_data()
	assert_eq(_events_files().size(), 0, "Delete my play data: the files go")
	for i: int in PlayTelemetry.QUEUE_MAX + 3:
		telemetry.record(_summary_with_events(300, 1 + i % 25))
	assert_eq(telemetry.queued_count(), PlayTelemetry.QUEUE_MAX)
	assert_eq(_events_files().size(), PlayTelemetry.QUEUE_MAX, "the cap drops the oldest file with its entry")


func test_orphan_files_are_removed_at_load() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	telemetry.record(_summary_with_events(2_000, 1))
	var kept: String = _events_files()[0]
	for stray: String in [PlayReport.new_uuid() + ".json", "notes.txt"]:
		var file: FileAccess = FileAccess.open(EVENTS_DIR.path_join(stray), FileAccess.WRITE)
		file.store_string("[]")
		file.close()
	assert_eq(_events_files().size(), 3)
	var again: PlayTelemetry = _telemetry(telemetry.settings)
	assert_eq(again.queued_count(), 1)
	assert_eq(_events_files(), PackedStringArray([kept]), "files with no entry are removed")
	# An entry whose events_file is not its own client id is not trusted.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(QUEUE_PATH))
	((data["queue"] as Array)[0] as Dictionary)["events_file"] = "../../telemetry_queue"
	var file: FileAccess = FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var third: PlayTelemetry = _telemetry(telemetry.settings)
	assert_eq(third.queued_count(), 1)
	assert_false((third.queued()[0]["attempt"] as Dictionary).has("events"), "a bad name reads nothing")
	assert_eq(_events_files().size(), 0, "and its own file is an orphan now")


func test_a_missing_events_file_sends_the_attempt_without_events() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary_with_events(2_000, 1))
	telemetry.record(_summary_with_events(2_000, 2))
	var files: PackedStringArray = _events_files()
	DirAccess.remove_absolute(EVENTS_DIR.path_join(files[0]))
	var broken: FileAccess = FileAccess.open(EVENTS_DIR.path_join(files[1]), FileAccess.WRITE)
	broken.store_string("{not json")
	broken.close()
	recorder.refuse = false
	assert_true(telemetry.send_queued())
	var attempts: Array = recorder.last_body()["attempts"]
	assert_eq(attempts.size(), 2)
	for item: Variant in attempts:
		assert_false((item as Dictionary).has("events"), "sent without events")
		assert_true((item as Dictionary).has("context"), "the rest is sent")
	recorder.answer(200)
	assert_eq(telemetry.queued_count(), 0)
	assert_eq(_events_files().size(), 0)


func test_time_queue_writes_measures_both_files_and_leaves_none() -> void:
	var telemetry: PlayTelemetry = _detailed_terms_2()
	telemetry.record(_summary_with_events(2_000, 1))
	var before: Array[Dictionary] = telemetry.queued()
	var entries: Array = []
	for i: int in 3:
		var item: Dictionary = PlayReport.attempt(_summary_with_events(5_000, i + 1), PlayReport.DETAIL_DETAILED,
			PlayReport.new_uuid(), PlayReport.iso_now(), PlayReport.TERMS_VERSION)
		entries.append({"tester_id": PlayReport.new_uuid(), "detail": "detailed", "attempt": item})
	var result: Dictionary = telemetry.time_queue_writes(entries, 2)
	assert_eq(result["entries"], 3)
	assert_true(result.has("ms") and result.has("events_ms"))
	assert_true(int(result["events_bytes"]) > 4_000, "one events file of about 5,000 bytes")
	assert_true(int(result["bytes"]) < 10_000, "the queue file without events")
	assert_eq(telemetry.queued(), before, "the queue is as it was")
	assert_eq(_events_files().size(), 1, "only the real attempt's file is left")


# ----------------------------------------------------------------------------
# The 16-and-over answer (spec 15.28, 4.4; plan Task 8)
# ----------------------------------------------------------------------------

## Writes a queue file of `count` detailed attempts under `tester`.
func _write_queue(tester: String, count: int, sent: Array = []) -> void:
	var entries: Array = []
	for i: int in count:
		var item: Dictionary = PlayReport.attempt(_summary(i + 1), PlayReport.DETAIL_DETAILED,
			PlayReport.new_uuid(), PlayReport.iso_now(), PlayReport.TERMS_VERSION)
		entries.append({"tester_id": tester, "detail": "detailed", "build": PlayReport.build_id(), "attempt": item})
	var file: FileAccess = FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"linked_tester": "", "link_declined": false, "sent_testers": sent, "queue": entries}))
	file.close()


## A sender started as at a launch: its _ready() runs (called here, since the
## test runner's root is not inside the tree yet).
func _launched(settings: SettingsScript, token: String = "") -> PlayTelemetry:
	var telemetry: PlayTelemetry = PlayTelemetry.new()
	telemetry.settings = settings
	telemetry.queue_path = QUEUE_PATH
	telemetry.events_dir = EVENTS_DIR
	telemetry.clock = _clock
	var recorder: Recorder = Recorder.new()
	recorder.token = token
	telemetry.use_platform(recorder)
	_nodes.append(telemetry)
	telemetry._ready()
	return telemetry


func test_nothing_goes_out_while_the_age_is_unknown() -> void:
	var settings: SettingsScript = _settings()
	# Stored before the age question existed (the setter now refuses it).
	settings.share_play_data = PlayReport.DETAIL_DETAILED
	settings.set_play_data_terms(PlayReport.TERMS_VERSION)
	_write_queue(settings.get_tester_id(), 2)
	var telemetry: PlayTelemetry = _launched(settings, "t".repeat(32))
	var recorder: Recorder = telemetry.platform
	assert_eq(recorder.requests.size(), 0, "a launch sends no queued attempt and no link before the answer")
	assert_eq(telemetry.queued_count(), 2, "the queued attempts stay, unsent")
	assert_false(telemetry.record(_summary()), "no attempt is queued")
	assert_false(telemetry.record_left(_summary()), "no left level is queued")
	assert_false(telemetry.send_queued())
	assert_false(telemetry.try_link())
	assert_eq(telemetry.queued_count(), 2)
	assert_eq(recorder.requests.size(), 0)
	assert_true(telemetry.send_count(_summary()), "a count carries no number: it still goes")
	assert_eq(recorder.count(PlayTelemetry.COUNT_PATH), 1)
	settings.set_play_data_age_ok(true)
	assert_eq(recorder.count(PlayTelemetry.PATH_ATTEMPTS), 1, "a yes sends the queue")
	var attempts: Array = []
	for request: Array in recorder.requests:
		if request[2] == PlayTelemetry.PATH_ATTEMPTS:
			attempts = (JSON.parse_string(str(request[3])) as Dictionary)["attempts"]
	assert_eq(attempts.size(), 2, "both queued attempts go")
	assert_eq(recorder.count(PlayTelemetry.PATH_LINK), 1, "and the link is tried")


func test_results_only_waits_for_the_age_too() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_ANONYMOUS, false)
	var recorder: Recorder = telemetry.platform
	assert_false(telemetry.record(_summary()), "results only queues nothing before the answer")
	assert_eq(telemetry.queued_count(), 0)
	assert_eq(recorder.count(PlayTelemetry.PATH_ATTEMPTS), 0)
	settings.set_share_play_data(PlayReport.DETAIL_COUNTS)
	assert_true(telemetry.send_count(_summary()), "level counts only needs no answer")


func test_age_no_moves_to_counts_and_empties_the_queue() -> void:
	var settings: SettingsScript = _settings()
	settings.set_play_data_terms(PlayReport.TERMS_VERSION)
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.refuse = true
	telemetry.record(_summary_with_events(2_000, 1))
	telemetry.record(_summary(2))
	assert_eq(telemetry.queued_count(), 2)
	settings.set_play_data_age_ok(false)
	assert_eq(settings.share_play_data, PlayReport.DETAIL_COUNTS, "a no moves the player to level counts only")
	assert_eq(telemetry.queued_count(), 0, "the queue is empty")
	assert_eq(_events_files().size(), 0, "with its events files")
	assert_false(telemetry.record(_summary()), "and nothing is queued after it")


func test_age_no_deletes_what_was_sent() -> void:
	var settings: SettingsScript = _settings()
	var older: String = PlayReport.new_uuid()
	_write_queue(PlayReport.new_uuid(), 0, [older])
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	recorder.token = "t".repeat(32)
	var sent_under: String = settings.get_tester_id()
	assert_true(telemetry.record(_summary()))
	recorder.answer(200)
	recorder.answer(200, 0)
	var before: int = recorder.requests.size()
	settings.set_play_data_age_ok(false)
	var deleted: Array[String] = []
	var others: int = 0
	for request: Array in recorder.requests.slice(before):
		if request[1] == "DELETE":
			deleted.append(str(request[2]))
		else:
			others += 1
	assert_true(deleted.has(PlayTelemetry.PATH_TESTER % sent_under), "the id the attempt went under is deleted (%s)" % str(deleted))
	assert_true(deleted.has(PlayTelemetry.PATH_TESTER % older), "and an older id this browser sent")
	assert_ne(settings.get_tester_id(), sent_under, "a new tester id")
	assert_eq(others, 0, "no attempt or link request follows")
	assert_false(telemetry.record(_summary()))
	assert_false(telemetry.try_link())


func test_age_no_with_nothing_sent_asks_the_server_nothing() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings, PlayReport.DETAIL_DETAILED, false)
	var recorder: Recorder = telemetry.platform
	settings.set_play_data_age_ok(false)
	assert_eq(recorder.requests.size(), 0, "nothing was sent: nothing to delete")
	assert_eq(settings.share_play_data, PlayReport.DETAIL_COUNTS)
	assert_eq(telemetry.queued_count(), 0)


## The DELETE requests in `requests`, as their paths.
func _delete_paths(requests: Array) -> Array[String]:
	var paths: Array[String] = []
	for request: Array in requests:
		if request[1] == "DELETE":
			paths.append(str(request[2]))
	return paths


func test_a_failed_delete_after_age_no_goes_again_at_the_next_launch() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	assert_true(telemetry.record(_summary()))
	recorder.answer(200)
	var sent_under: String = settings.get_tester_id()
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	settings.set_play_data_age_ok(false)
	assert_eq(_delete_paths(recorder.requests), [PlayTelemetry.PATH_TESTER % sent_under])
	recorder.answer(0)
	assert_eq(results, [false], "offline: the delete failed")
	assert_eq(telemetry.deletes_pending(), [sent_under] as Array[String], "it is still owed")
	# The next launch, at Level counts only, with nobody pressing anything.
	var later: PlayTelemetry = _launched(settings)
	var later_recorder: Recorder = later.platform
	assert_eq(_delete_paths(later_recorder.requests), [PlayTelemetry.PATH_TESTER % sent_under], "the launch sends the DELETE again")
	assert_eq(later_recorder.requests.size(), 1, "and nothing else")
	later_recorder.answer(503)
	assert_eq(later.deletes_pending(), [sent_under] as Array[String], "a 5xx keeps it")
	# The start of a level tries again too.
	later._on_level_started(null)
	assert_eq(_delete_paths(later_recorder.requests).size(), 2, "a level start sends it again")
	later._on_level_started(null)
	assert_eq(_delete_paths(later_recorder.requests).size(), 2, "not twice while one is on its way")
	later_recorder.answer(204)
	assert_eq(later.deletes_pending(), [] as Array[String], "done once the server confirms")
	assert_eq(later.sent_testers(), [] as Array[String])
	var last: PlayTelemetry = _launched(settings)
	assert_eq((last.platform as Recorder).requests.size(), 0, "nothing is owed at the launch after that")


func test_a_pending_delete_spares_ids_sent_after_it() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary())
	recorder.answer(200)
	var old_id: String = settings.get_tester_id()
	telemetry.delete_my_data()
	recorder.answer(0)
	# Sharing stays Detailed after the button: a new attempt goes under the new id.
	telemetry.record(_summary(2))
	recorder.answer(200)
	var new_id: String = settings.get_tester_id()
	assert_true(new_id in telemetry.sent_testers())
	var before: int = recorder.requests.size()
	assert_eq(telemetry.retry_deletes(), 1)
	assert_eq(_delete_paths(recorder.requests.slice(before)), [PlayTelemetry.PATH_TESTER % old_id], "only the id that was to be deleted")
	# The server answers 204 also for an id it does not know, so a 404 comes
	# from something else (a proxy, a host with no service): nothing is gone.
	recorder.answer(404)
	assert_eq(telemetry.deletes_pending(), [old_id] as Array[String], "a 404 confirms nothing: still owed")
	assert_eq(telemetry.retry_deletes(), 1, "and tried again")
	recorder.answer(204)
	assert_eq(telemetry.deletes_pending(), [] as Array[String], "a 2xx confirms it")
	assert_eq(telemetry.sent_testers(), [new_id] as Array[String])


func test_a_delete_without_an_answer_does_not_block_the_next_one() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary())
	recorder.answer(200)
	var old_id: String = settings.get_tester_id()
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	telemetry.delete_my_data()
	_now += PlayTelemetry.REQUEST_TIMEOUT_MSEC + 1
	assert_eq(telemetry.retry_deletes(), 1, "the lost request is forgotten and the DELETE goes again")
	assert_eq(results, [false], "the first one is reported as failed")
	recorder.answer(204)
	assert_eq(telemetry.deletes_pending(), [] as Array[String])
	assert_false(old_id in telemetry.sent_testers())


## "Delete my play data" answered 404: the player is not told that it is done.
func test_a_404_is_no_confirmed_delete() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	telemetry.record(_summary())
	recorder.answer(200)
	var sent_under: String = settings.get_tester_id()
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	telemetry.delete_my_data()
	recorder.answer(404)
	assert_eq(results, [false], "not confirmed")
	assert_eq(telemetry.deletes_pending(), [sent_under] as Array[String], "still owed")
	assert_eq(telemetry.sent_testers(), [sent_under] as Array[String], "the id is not forgotten")


## A browser that never sent anything asks for its one number too. When that
## delete fails and the player presses again, there is still nothing sent, so
## the second answer must not call anything deleted.
func test_a_number_only_asked_for_is_no_sent_data() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	var never_sent: String = settings.get_tester_id()
	telemetry.delete_my_data()
	recorder.answer(0)
	assert_eq(telemetry.deletes_pending(), [never_sent] as Array[String], "not confirmed: owed")
	assert_eq(telemetry.sent_testers(), [] as Array[String], "but nothing was sent under it")
	var before: int = recorder.requests.size()
	telemetry.delete_my_data()
	assert_false(telemetry.deleted_sent_data(), "the second press deletes no sent data either")
	assert_true(PlayTelemetry.PATH_TESTER % never_sent in _delete_paths(recorder.requests.slice(before)), "the owed delete goes again")
