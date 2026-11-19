extends "res://tests/test_base.gd"
## The play data sender (src/systems/play_telemetry.gd, spec 15.21) with a
## recording platform, and the play data settings of SettingsManager. Nothing
## is sent: the driver's `platform` is a recorder, the answers are given by
## the test with answer().

const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SETTINGS_PATH: String = "user://test_play_telemetry_settings.cfg"
const QUEUE_PATH: String = "user://test_play_telemetry_queue.json"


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


func _settings() -> SettingsScript:
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = SETTINGS_PATH
	settings.load_from_disk()
	_nodes.append(settings)
	return settings


func _clock() -> int:
	return _now


## A sender with a recorder, on `settings` (sharing `share`).
func _telemetry(settings: SettingsScript, share: StringName = PlayReport.DETAIL_DETAILED) -> PlayTelemetry:
	settings.set_share_play_data(share)
	var telemetry: PlayTelemetry = PlayTelemetry.new()
	telemetry.settings = settings
	telemetry.queue_path = QUEUE_PATH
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
	assert_true(old_id in telemetry.sent_testers(), "a failed id stays for the next try")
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
	recorder.answer(404, 3)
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


func test_delete_without_a_tester_id_or_off_the_web() -> void:
	var settings: SettingsScript = _settings()
	var telemetry: PlayTelemetry = _telemetry(settings)
	var recorder: Recorder = telemetry.platform
	var results: Array[bool] = []
	telemetry.delete_finished.connect(func(ok: bool) -> void: results.append(ok))
	assert_true(telemetry.delete_my_data())
	assert_eq(recorder.requests.size(), 0, "never made an id: nothing to ask")
	assert_eq(results, [true])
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
