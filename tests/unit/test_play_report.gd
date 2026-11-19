extends "res://tests/test_base.gd"
## The play report (src/systems/play_report.gd, spec 15.21): one attempt in
## the server's shape, the caps, the anonymous / detailed split, the batch
## envelope and the UUIDs.

const PlayReport := preload("res://src/systems/play_report.gd")

const ID: String = "00000000-0000-4000-8000-000000000000"
const AT: String = "2026-11-19T10:00:00Z"


func _summary(overrides: Dictionary = {}) -> Dictionary:
	var summary: Dictionary = {
		"level_number": 7,
		"outcome": GameTypes.OUTCOME_WIN,
		"won": true,
		"score": 820,
		"stars": 2,
		"turns_played": 3,
		"turns_total": 3,
		"chaos": 41.234,
		"entropy_enabled": true,
		"lost_total": 4,
		"hints_used": 1,
		"timing": {"total": 75.456, "plan_total": 60.0, "replay_total": 15.456},
		"rewinds_used": 2,
		"attempt_no": 5,
		"attempt_record": {"turns": [
			{
				"turn": 0,
				"arrangement": [[ADDER, 2, 3, 1, 0], [DIVIDER, 4, 1, 0, -1]],
				"collected": 5, "lost": 3, "chaos_after": 30.5,
				"losses": [
					{"reason": "wall", "cell": [1, 1], "type": 0, "count": 1},
					{"reason": "wall", "cell": [1, 1], "type": 1, "count": 1},
					{"reason": "wrong_collector", "cell": [5, 2], "type": 0, "count": 1},
				],
			},
		]},
	}
	summary.merge(overrides, true)
	return summary


func test_attempt_has_every_field_of_the_contract() -> void:
	var item: Dictionary = PlayReport.attempt(_summary(), PlayReport.DETAIL_ANONYMOUS, ID, AT)
	for key: String in ["client_id", "level", "attempt_no", "outcome", "stars", "score", "turns_played",
			"turns_total", "chaos", "hints_used", "rewinds_used", "lost_total", "time_total", "time_plan",
			"time_replay", "finished_at"]:
		assert_true(item.has(key), "missing " + key)
	assert_eq(item["client_id"], ID)
	assert_eq(item["level"], 7)
	assert_eq(item["attempt_no"], 5)
	assert_eq(item["outcome"], "win")
	assert_eq(item["stars"], 2)
	assert_eq(item["rewinds_used"], 2)
	assert_near(float(item["chaos"]), 41.23)
	assert_near(float(item["time_total"]), 75.46)
	assert_near(float(item["time_replay"]), 15.46)
	assert_eq(item["finished_at"], AT)


func test_anonymous_has_no_turns_and_detailed_has_them() -> void:
	assert_false(PlayReport.attempt(_summary(), PlayReport.DETAIL_ANONYMOUS, ID, AT).has("turns"))
	var item: Dictionary = PlayReport.attempt(_summary(), PlayReport.DETAIL_DETAILED, ID, AT)
	var turns: Array = item["turns"]
	assert_eq(turns.size(), 1)
	var turn: Dictionary = turns[0]
	assert_eq(turn["wave"], 1, "waves count from 1")
	assert_eq(turn["collected"], 5)
	assert_near(float(turn["chaos_after"]), 30.5)
	assert_eq(turn["layout"], [{"type": "adder", "cell": [2, 3], "dir": 1}, {"type": "divider", "cell": [4, 1], "dir": 0}])


func test_layout_uses_internal_ids() -> void:
	var rows: Array = []
	for t: int in GameTypes.OP_TYPE_COUNT:
		rows.append([t, t, 0, 0, 1])
	var types: Array = []
	for item: Dictionary in PlayReport.layout(rows):
		types.append(item["type"])
		assert_eq(item["dir"], 2)
	assert_eq(types, ["adder", "subtractor", "multiplier", "divider"])


func test_losses_merge_over_particle_types_most_first() -> void:
	var item: Dictionary = PlayReport.attempt(_summary(), PlayReport.DETAIL_DETAILED, ID, AT)
	var losses: Array = item["turns"][0]["losses"]
	assert_eq(losses, [
		{"reason": "wall", "cell": [1, 1], "count": 2},
		{"reason": "wrong_collector", "cell": [5, 2], "count": 1},
	])


func test_losses_without_a_cell_send_null() -> void:
	var losses: Array = PlayReport.losses([{"reason": "decay", "count": 3}])
	assert_eq(losses.size(), 1)
	assert_null(losses[0]["cell"])
	assert_eq(losses[0]["count"], 3)


func test_caps_turns_losses_and_layout() -> void:
	var records: Array = []
	for i: int in 50:
		records.append({"turn": i, "arrangement": [], "losses": []})
	assert_eq(PlayReport.turns(records, false).size(), PlayReport.MAX_TURNS)
	var losses: Array = []
	for i: int in 45:
		losses.append({"reason": "wall", "cell": [i, 0], "count": 1 + (i % 3)})
	var capped: Array[Dictionary] = PlayReport.losses(losses)
	assert_eq(capped.size(), PlayReport.MAX_LOSSES)
	assert_eq(capped[0]["count"], 3)
	assert_eq(capped[0]["cell"], [2, 0], "equal counts keep the record's order")
	assert_false(capped[0].has("_i"), "no sort key left behind")
	var rows: Array = []
	for i: int in 100:
		rows.append([ADDER, i, 0, 1, 0])
	assert_eq(PlayReport.layout(rows).size(), PlayReport.MAX_LAYOUT)


func test_no_chaos_without_entropy() -> void:
	var item: Dictionary = PlayReport.attempt(_summary({"entropy_enabled": false}), PlayReport.DETAIL_DETAILED, ID, AT)
	assert_null(item["chaos"])
	assert_null(item["turns"][0]["chaos_after"])


func test_sparse_or_odd_summaries() -> void:
	assert_eq(PlayReport.attempt({}, PlayReport.DETAIL_DETAILED, ID, AT), {}, "no level, no attempt")
	assert_eq(PlayReport.attempt({"level_number": 26}, PlayReport.DETAIL_ANONYMOUS, ID, AT), {})
	var item: Dictionary = PlayReport.attempt({"level_number": 1, "outcome": &"strange", "stars": 9}, PlayReport.DETAIL_DETAILED, ID, AT)
	assert_eq(item["outcome"], "incomplete")
	assert_eq(item["stars"], 3)
	assert_eq(item["attempt_no"], 1)
	assert_eq(item["time_total"], 0.0)
	assert_eq(item["turns"], [])
	assert_eq(PlayReport.layout([[9, 0, 0, 0, 1], "x", [0, 1]]), [], "unknown type and short rows are skipped")


func test_outcomes_map_to_their_text() -> void:
	for outcome: StringName in [GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS, GameTypes.OUTCOME_INCOMPLETE]:
		var item: Dictionary = PlayReport.attempt(_summary({"outcome": outcome}), PlayReport.DETAIL_ANONYMOUS, ID, AT)
		assert_eq(item["outcome"], String(outcome))


func test_envelope() -> void:
	var items: Array = []
	for i: int in 25:
		items.append(PlayReport.attempt(_summary(), PlayReport.DETAIL_DETAILED, ID, AT))
	var body: Dictionary = PlayReport.envelope(ID, "a".repeat(60), PlayReport.DETAIL_ANONYMOUS, items)
	assert_eq(body["tester_id"], ID)
	assert_eq(String(body["build"]).length(), PlayReport.MAX_BUILD)
	assert_eq(body["platform"], "web")
	assert_eq(body["detail"], "anonymous")
	assert_eq((body["attempts"] as Array).size(), PlayReport.BATCH_MAX)
	assert_false((body["attempts"][0] as Dictionary).has("turns"), "an anonymous batch drops turns")
	assert_true((items[0] as Dictionary).has("turns"), "the caller's items are not changed")
	var detailed: Dictionary = PlayReport.envelope(ID, "dev", PlayReport.DETAIL_DETAILED, items.slice(0, 2))
	assert_eq(detailed["detail"], "detailed")
	assert_true((detailed["attempts"][0] as Dictionary).has("turns"))
	var parsed: Variant = JSON.parse_string(JSON.stringify(detailed))
	assert_true(parsed is Dictionary, "the body is JSON")


func test_uuids() -> void:
	var a: String = PlayReport.new_uuid()
	var b: String = PlayReport.new_uuid()
	assert_true(PlayReport.is_uuid(a), a)
	assert_ne(a, b)
	assert_eq(a[14], "4", "version 4")
	assert_true("89ab".contains(a[19]), "RFC 4122 variant")
	assert_eq(PlayReport.uuid_from_bytes(PackedByteArray()), "00000000-0000-4000-8000-000000000000")
	assert_false(PlayReport.is_uuid("not-a-uuid"))
	assert_false(PlayReport.is_uuid(12))


func test_detail_levels_and_build() -> void:
	assert_true(PlayReport.is_detail("off"))
	assert_true(PlayReport.is_detail(&"detailed"))
	assert_false(PlayReport.is_detail("all"))
	assert_false(PlayReport.is_detail(null))
	assert_false(PlayReport.build_id().is_empty())
	assert_ne(PlayReport.build_id(), PlayReport.BUILD_FALLBACK, "project.godot names the build (application/config/version)")
	assert_true(PlayReport.iso_now().ends_with("Z"))


func test_from_a_real_session() -> void:
	var session: GameSession = make_session()
	session.resolve_pulse()
	var summary: Dictionary = session.get_summary()
	summary["attempt_record"] = session.get_attempt_record()
	var item: Dictionary = PlayReport.attempt(summary, PlayReport.DETAIL_DETAILED, ID, AT)
	assert_eq(item["level"], summary["level_number"])
	assert_eq((item["turns"] as Array).size(), int(summary["turns_played"]))
	assert_true(JSON.parse_string(JSON.stringify(item)) is Dictionary)


func test_count_has_exactly_five_fields() -> void:
	var item: Dictionary = PlayReport.count(_summary({"first_win": true}), "b1")
	var keys: Array = item.keys()
	keys.sort()
	assert_eq(keys, ["build", "first_win", "level", "outcome", "stars"])
	assert_eq(item["level"], 7)
	assert_eq(item["outcome"], "win")
	assert_eq(item["stars"], 2)
	assert_eq(item["first_win"], true)
	assert_eq(item["build"], "b1")


func test_count_rejects_bad_level() -> void:
	assert_eq(PlayReport.count(_summary({"level_number": 0}), "b"), {})
	assert_eq(PlayReport.count(_summary({"level_number": 26}), "b"), {})


func test_count_rejects_unknown_outcome() -> void:
	assert_eq(PlayReport.count(_summary({"outcome": "weird"}), "b"), {})


func test_count_first_win_only_on_a_win() -> void:
	assert_eq(PlayReport.count(_summary({"first_win": true}), "b")["first_win"], true)
	for outcome: StringName in [&"overload", &"stasis", &"incomplete"]:
		var item: Dictionary = PlayReport.count(_summary({"first_win": true, "outcome": outcome}), "b")
		assert_eq(item["first_win"], false, String(outcome))


func test_count_missing_first_win_is_false() -> void:
	assert_eq(PlayReport.count(_summary(), "b")["first_win"], false)


func test_count_clamps_stars_0_to_3() -> void:
	assert_eq(PlayReport.count(_summary({"stars": 9}), "b")["stars"], 3)
	assert_eq(PlayReport.count(_summary({"stars": -2}), "b")["stars"], 0)


func test_count_truncates_build_to_MAX_BUILD() -> void:
	var item: Dictionary = PlayReport.count(_summary(), "x".repeat(60))
	assert_eq((item["build"] as String).length(), PlayReport.MAX_BUILD)


func test_sends_attempts() -> void:
	assert_false(PlayReport.sends_attempts(PlayReport.DETAIL_OFF))
	assert_false(PlayReport.sends_attempts(PlayReport.DETAIL_COUNTS))
	assert_true(PlayReport.sends_attempts(PlayReport.DETAIL_ANONYMOUS))
	assert_true(PlayReport.sends_attempts(PlayReport.DETAIL_DETAILED))


func test_detail_levels_order() -> void:
	assert_eq(PlayReport.DETAIL_LEVELS, [&"off", &"counts", &"anonymous", &"detailed"])
	assert_true(PlayReport.is_detail("counts"))
