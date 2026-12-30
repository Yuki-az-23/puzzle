extends "res://tests/test_base.gd"
## The play report (src/systems/play_report.gd, spec 15.21): one attempt in
## the server's shape, the caps, the anonymous / detailed split, the batch
## envelope and the UUIDs; and the path of an attempt (spec 15.28): events,
## dropped, context, waves and first_win only at Detailed under terms 2, and
## the byte budget of the events; and that the times sent are the real ones,
## not the whole seconds the screen shows (WaveClock, THE TIMES AS SHOWN).

const PlayReport := preload("res://src/systems/play_report.gd")
const ActionLog := preload("res://src/systems/action_log.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")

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
	assert_eq(PlayReport.MAX_TURNS, 20, "the server has always refused more (spec 15.28, 4.2)")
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
	assert_eq(PlayReport.attempt({"level_number": 65}, PlayReport.DETAIL_ANONYMOUS, ID, AT), {})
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
	assert_eq(PlayReport.count(_summary({"level_number": 65}), "b"), {})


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


# ----------------------------------------------------------------------------
# The path of an attempt (spec 15.28)
# ----------------------------------------------------------------------------

const OLD_KEYS: Array[String] = [
	"attempt_no", "chaos", "client_id", "finished_at", "hints_used", "level", "lost_total", "outcome",
	"rewinds_used", "score", "stars", "time_plan", "time_replay", "time_total", "turns", "turns_played",
	"turns_total",
]
const CONTEXT: Dictionary = {
	"lang": "en", "form": "landscape", "compact": false, "font_scale": 1.0, "touch_only": false,
	"reduced_motion": false, "timer": "standard", "tutorial": "opened",
}


## Six events of a short visit, made by a real ActionLog.
func _actions() -> Array[Dictionary]:
	var log: ActionLog = ActionLog.new()
	log.via = "mouse"
	log.add("plan", 1)
	log.add("select", 1, {"op": "adder"})
	log.advance(1.0)
	log.add("place", 1, {"op": "adder", "cell": [2, 3], "dir": 1})
	log.add("refuse", 1, {"what": "place", "why": "occupied", "on": "operator", "cell": [2, 3]})
	log.advance(2.0)
	log.add("pulse", 1, {"auto": false})
	log.add("plan", 2)
	return log.events()


func _summary_with_actions(overrides: Dictionary = {}) -> Dictionary:
	var summary: Dictionary = _summary({
		"first_win": true,
		"actions": _actions(),
		"actions_overflow": {},
		"context": CONTEXT.duplicate(),
		"timing": {"total": 75.456, "plan_total": 60.0, "replay_total": 15.456, "waves": [
			{"wave": 1, "plan": 30.123, "replay": 5.0, "auto": false},
			{"wave": 2, "plan": 29.877, "replay": 10.456, "auto": true},
		]},
	})
	summary.merge(overrides, true)
	return summary


func _sorted_keys(item: Dictionary) -> Array:
	var keys: Array = item.keys()
	keys.sort()
	return keys


# One "refuse" event with every key at its longest, at time `t`.
func _longest_refuse(t: float) -> Dictionary:
	return {"k": "refuse", "t": t, "w": ActionLog.MAX_WAVE, "via": "touch", "what": "rotate",
		"why": "nothing_selected", "on": "operator", "cell": [-1000, -1000]}


func _serialised_size(events: Array) -> int:
	return JSON.stringify(events).to_utf8_buffer().size()


func test_new_keys_only_at_detailed_with_terms_2() -> void:
	var item: Dictionary = PlayReport.attempt(_summary_with_actions(), PlayReport.DETAIL_DETAILED, ID, AT, PlayReport.TERMS_VERSION)
	for key: String in ["events", "context", "waves", "first_win"]:
		assert_true(item.has(key), "detailed + terms 2 sends " + key)
	assert_false(item.has("dropped"), "nothing dropped: no key")
	assert_eq((item["events"] as Array).size(), 6)
	assert_eq(item["context"], CONTEXT)
	assert_eq(item["first_win"], true)
	assert_eq((item["waves"] as Array).size(), 2)
	for case: Array in [[PlayReport.DETAIL_DETAILED, 1], [PlayReport.DETAIL_ANONYMOUS, PlayReport.TERMS_VERSION]]:
		var other: Dictionary = PlayReport.attempt(_summary_with_actions(), case[0], ID, AT, case[1])
		for key: String in PlayReport.ACTION_KEYS:
			assert_false(other.has(key), "%s + terms %d has no %s" % [case[0], case[1], key])
	assert_eq(PlayReport.TERMS_VERSION, 2)
	assert_eq(PlayReport.ACTION_KEYS, ["events", "dropped", "context", "waves", "first_win"])


func test_terms_1_sends_exactly_the_old_keys() -> void:
	var summary: Dictionary = _summary_with_actions()
	assert_eq(_sorted_keys(PlayReport.attempt(summary, PlayReport.DETAIL_DETAILED, ID, AT)), OLD_KEYS, "the default is terms 1")
	assert_eq(_sorted_keys(PlayReport.attempt(summary, PlayReport.DETAIL_DETAILED, ID, AT, 1)), OLD_KEYS)
	assert_eq(_sorted_keys(PlayReport.attempt(summary, PlayReport.DETAIL_DETAILED, ID, AT, 0)), OLD_KEYS, "no terms at all")


func test_first_win_only_on_a_win() -> void:
	var lost: Dictionary = PlayReport.attempt(_summary_with_actions({"outcome": &"overload"}), PlayReport.DETAIL_DETAILED, ID, AT, 2)
	assert_eq(lost["first_win"], false)
	var plain: Dictionary = _summary_with_actions()
	plain.erase("first_win")
	assert_eq(PlayReport.attempt(plain, PlayReport.DETAIL_DETAILED, ID, AT, 2)["first_win"], false, "a missing one is false")


func test_events_are_cleaned_and_bad_ones_counted() -> void:
	var events: Array = Array(_actions(), TYPE_NIL, &"", null)
	var bad: Dictionary = (events[2] as Dictionary).duplicate()
	bad["note"] = "free text"
	events[2] = bad
	events.append("not an event")
	events.append({"k": "nonsense", "t": 0.0, "w": 1})
	var fitted: Dictionary = PlayReport.fit_events(events)
	assert_eq((fitted["events"] as Array).size(), 5, "the place with an extra key is refused whole")
	assert_eq(fitted["dropped"], {"place": 1}, "counted under its kind; an unknown kind is not counted")
	var item: Dictionary = PlayReport.attempt(_summary_with_actions({"actions": events}), PlayReport.DETAIL_DETAILED, ID, AT, 2)
	assert_eq(item["dropped"], {"place": 1})


func test_worst_case_fits_the_budget() -> void:
	var events: Array[Dictionary] = []
	for i: int in ActionLog.MAX_EVENTS:
		var t: float = 80000.0 + i * ActionLog.TIME_STEP
		if i % 100 == 0:
			events.append({"k": "plan", "t": t, "w": ActionLog.MAX_WAVE, "via": "touch"})
		elif i % 100 == 50:
			events.append({"k": "pulse", "t": t, "w": ActionLog.MAX_WAVE, "via": "touch", "auto": false})
		else:
			events.append(_longest_refuse(t))
	var refuse_times: Array[float] = []
	for event: Dictionary in events:
		if event["k"] == "refuse":
			refuse_times.append(float(event["t"]))
	assert_true(_serialised_size(events) > PlayReport.EVENTS_MAX_BYTES * 2, "the case is well over the budget")
	var fitted: Dictionary = PlayReport.fit_events(events)
	var kept: Array = fitted["events"]
	var real: int = _serialised_size(kept)
	assert_true(real <= PlayReport.EVENTS_MAX_BYTES, "%d bytes" % real)
	assert_eq(int(fitted["bytes"]), real, "the size fit_events worked with is the real serialised size")
	var plans: int = 0
	var pulses: int = 0
	var kept_refuses: Array[float] = []
	for event: Dictionary in kept:
		match String(event["k"]):
			"plan":
				plans += 1
			"pulse":
				pulses += 1
			"refuse":
				kept_refuses.append(float(event["t"]))
	assert_eq(plans, 20, "every plan is still there")
	assert_eq(pulses, 20, "every pulse is still there")
	assert_true(kept_refuses.size() > 0)
	assert_eq(kept_refuses, refuse_times.slice(refuse_times.size() - kept_refuses.size()), "the oldest went")
	assert_eq(fitted["dropped"], {"refuse": refuse_times.size() - kept_refuses.size()})


func test_only_keep_kinds_still_fits_the_budget() -> void:
	var events: Array[Dictionary] = []
	var counts: Dictionary = {}
	for i: int in ActionLog.MAX_EVENTS:
		var t: float = 80000.0 + i * ActionLog.TIME_STEP
		var event: Dictionary = {"t": t, "w": ActionLog.MAX_WAVE, "via": "touch"}
		match i % 4:
			0:
				event["k"] = "restart"
			1:
				event["k"] = "plan"
			2:
				event["k"] = "pulse"
				event["auto"] = false
			3:
				event["k"] = "rewind"
				event["to"] = ActionLog.MAX_WAVE
		events.append(event)
	var fitted: Dictionary = PlayReport.fit_events(events)
	var kept: Array = fitted["events"]
	assert_true(_serialised_size(kept) <= PlayReport.EVENTS_MAX_BYTES)
	assert_true(kept.size() > 0 and kept.size() < events.size())
	assert_eq(kept, events.slice(events.size() - kept.size()), "the newest are kept, in order")
	for event: Dictionary in events.slice(0, events.size() - kept.size()):
		counts[event["k"]] = int(counts.get(event["k"], 0)) + 1
	assert_eq(fitted["dropped"], counts, "the oldest are counted under their own kinds")


## fit_events() never serialises the whole array to learn its size: it adds
## up each event's own size. So the size it reports must be the real one, and
## what it keeps must be the most that fits (one more of the dropped events
## would be over). No time is measured: a busy machine must not fail this.
func test_fit_events_reports_its_real_size_and_keeps_the_most() -> void:
	var events: Array[Dictionary] = []
	for i: int in ActionLog.MAX_EVENTS:
		events.append(_longest_refuse(80000.0 + i * ActionLog.TIME_STEP))
	var fitted: Dictionary = PlayReport.fit_events(events)
	var kept: Array = fitted["events"]
	assert_eq(int(fitted["bytes"]), _serialised_size(kept), "the summed size is the size of the array as JSON")
	assert_true(int(fitted["bytes"]) <= PlayReport.EVENTS_MAX_BYTES)
	assert_true(kept.size() < events.size(), "this log is over the budget")
	var one_more: Array = [events[events.size() - kept.size() - 1]]
	one_more.append_array(kept)
	assert_true(_serialised_size(one_more) > PlayReport.EVENTS_MAX_BYTES, "the newest dropped event would not have fitted")
	# A small budget: the arithmetic holds for any number of commas.
	for budget: int in [2, 150, 1000]:
		var small: Dictionary = PlayReport.fit_events(events.slice(0, 40), {}, budget)
		assert_eq(int(small["bytes"]), _serialised_size(small["events"]), "budget %d" % budget)
		assert_true(int(small["bytes"]) <= budget, "budget %d" % budget)


func test_overflow_is_added_to_dropped() -> void:
	var events: Array = _actions()
	var bad: Dictionary = (events[2] as Dictionary).duplicate()
	bad["dir"] = 9
	events[2] = bad
	var fitted: Dictionary = PlayReport.fit_events(events, {"place": 3, "pulse": 2, "bogus": 4, "plan": "x", "hint": -1})
	assert_eq(fitted["dropped"], {"place": 4, "pulse": 2}, "known kinds with a count only")
	assert_eq(PlayReport.fit_events([], {"plan": ActionLog.MAX_COUNT})["dropped"], {"plan": ActionLog.MAX_COUNT})
	assert_eq(PlayReport.fit_events([bad], {"place": ActionLog.MAX_COUNT})["dropped"], {"place": ActionLog.MAX_COUNT}, "capped")
	assert_eq(PlayReport.fit_events("nothing", "nothing"), {"events": [], "dropped": {}, "bytes": 2})
	var item: Dictionary = PlayReport.attempt(_summary_with_actions({"actions_overflow": {"select": 7}}), PlayReport.DETAIL_DETAILED, ID, AT, 2)
	assert_eq(item["dropped"], {"select": 7})


func test_context_needs_all_eight_keys() -> void:
	assert_eq(PlayReport.context(CONTEXT), CONTEXT)
	var extra: Dictionary = CONTEXT.duplicate()
	extra["width"] = 1280
	assert_eq(PlayReport.context(extra), CONTEXT, "only the eight keys")
	for key: String in CONTEXT:
		var missing: Dictionary = CONTEXT.duplicate()
		missing.erase(key)
		assert_eq(PlayReport.context(missing), {}, "without " + key)
	for wrong: Array in [["compact", "yes"], ["font_scale", "1"], ["lang", "xx"], ["form", "square"],
			["timer", "fast"], ["tutorial", true], ["touch_only", 1], ["font_scale", 9.0]]:
		var odd: Dictionary = CONTEXT.duplicate()
		odd[wrong[0]] = wrong[1]
		assert_eq(PlayReport.context(odd), {}, "%s = %s" % wrong)
	assert_eq(PlayReport.context(null), {})
	var item: Dictionary = PlayReport.attempt(_summary_with_actions({"context": {"lang": "en"}}), PlayReport.DETAIL_DETAILED, ID, AT, 2)
	assert_false(item.has("context"), "a broken context is not sent")


func test_waves_from_timing() -> void:
	var list: Array = []
	for i: int in 25:
		list.append({"wave": i + 1, "plan": 1.234, "replay": 0.5, "auto": i % 2 == 0})
	list.insert(3, "not a wave")
	var waves: Array[Dictionary] = PlayReport.waves({"waves": list})
	assert_eq(waves.size(), PlayReport.MAX_TURNS)
	assert_eq(waves[0], {"wave": 1, "plan": 1.23, "replay": 0.5, "auto": true})
	assert_eq(waves[3]["wave"], 4, "an entry that is not a wave is skipped")
	assert_eq(PlayReport.waves(null), [])
	assert_eq(PlayReport.waves({"waves": "x"}), [])
	assert_eq(PlayReport.waves({"waves": [{"plan": -3.0, "replay": "x"}]}), [{"wave": 1, "plan": 0.0, "replay": 0.0, "auto": false}])


func test_envelope_strips_actions_of_an_anonymous_batch() -> void:
	var item: Dictionary = PlayReport.attempt(_summary_with_actions(), PlayReport.DETAIL_DETAILED, ID, AT, 2)
	var anonymous: Dictionary = PlayReport.envelope(ID, "dev", PlayReport.DETAIL_ANONYMOUS, [item])
	var sent: Dictionary = anonymous["attempts"][0]
	assert_false(sent.has("turns"))
	for key: String in PlayReport.ACTION_KEYS:
		assert_false(sent.has(key), "an anonymous batch drops " + key)
	assert_true(item.has("events"), "the caller's item is not changed")
	var detailed: Dictionary = PlayReport.envelope(ID, "dev", PlayReport.DETAIL_DETAILED, [item])
	assert_true((detailed["attempts"][0] as Dictionary).has("events"))


func test_strip_detail() -> void:
	var item: Dictionary = PlayReport.attempt(_summary_with_actions({"actions_overflow": {"plan": 1}}), PlayReport.DETAIL_DETAILED, ID, AT, 2)
	assert_true(item.has("dropped"))
	PlayReport.strip_detail(item)
	assert_eq(_sorted_keys(item), OLD_KEYS.filter(func(key: String) -> bool: return key != "turns"))


## The screen shows and speaks whole seconds that add up (WaveClock, THE
## TIMES AS SHOWN: 19 + 20 = 39 here, with wave 2's planning of 17.9 s shown
## as 18); the report keeps the real times.
func test_the_times_sent_are_the_real_ones() -> void:
	var clock: WaveClock = WaveClock.new()
	clock.configure(2, 0)
	var times: Array = [[17.6, 1.7], [17.9, 1.9]]
	for index: int in 2:
		clock.begin_wave(index)
		clock.advance(float(times[index][0]))
		clock.mark_pulse(index == 1)
		clock.advance(float(times[index][1]))
		clock.mark_replay_done()
	clock.finish()
	var timing: Dictionary = clock.summary()
	assert_eq(WaveClock.result_rows(timing)[1][1], "0:18 planning + 0:02 replay = 0:20 (auto-pulse)", "what the result screen says of wave 2")
	assert_eq(WaveClock.result_rows(timing)[2][1], "0:39 (planning 0:35, replay 0:04)", "and of the try")
	assert_eq(int(WaveClock.shown_times(timing)["total"]), 39)
	var item: Dictionary = PlayReport.attempt(_summary_with_actions({"timing": timing}), PlayReport.DETAIL_DETAILED, ID, AT, PlayReport.TERMS_VERSION)
	assert_near(float(item["time_total"]), 39.1)
	assert_near(float(item["time_plan"]), 35.5)
	assert_near(float(item["time_replay"]), 3.6)
	# Hundredths of a second, as they were measured (17.9 is not 18).
	var sent: Array = item["waves"]
	assert_eq(sent.size(), 2)
	for index: int in 2:
		assert_eq([sent[index]["wave"], sent[index]["auto"]], [index + 1, index == 1])
		assert_near(float(sent[index]["plan"]), float(times[index][0]))
		assert_near(float(sent[index]["replay"]), float(times[index][1]))
	var plain: Dictionary = PlayReport.attempt(_summary({"timing": timing}), PlayReport.DETAIL_ANONYMOUS, ID, AT)
	assert_near(float(plain["time_total"]), 39.1)
	assert_near(float(plain["time_plan"]), 35.5)
	assert_near(float(plain["time_replay"]), 3.6)
