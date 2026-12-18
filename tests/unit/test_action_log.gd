extends "res://tests/test_base.gd"
## ActionLog (src/systems/action_log.gd, spec 15.28): the timed list of board
## actions of one visit to a level. Time in half-second steps, the shape of
## each event, the 2,000 limit, what a rewind and a restart keep, the
## questions about the tutorial and the player's own actions, to_data() and a
## restore() that reads anything, the tables against the server's schema
## (services/equilibrium-api/src/schemas.js: every kind's keys, words and
## ranges, and the context's), the Detailed texts against KINDS, and the
## input kind of an event.

const ActionLog := preload("res://src/systems/action_log.gd")
const I18n := preload("res://src/systems/i18n.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const GridManager := preload("res://src/grid/grid_manager.gd")

## One valid set of extra keys per kind (the table of spec 4.1).
const SAMPLES: Dictionary = {
	"plan": {},
	"select": {"op": "adder"},
	"pick": {"cell": [1, 2]},
	"clear": {"how": "tray"},
	"place": {"op": "adder", "cell": [1, 2], "dir": 3},
	"move": {"op": "divider", "from": [1, 2], "cell": [3, 2]},
	"rotate": {"cell": [1, 2], "dir": 0},
	"remove": {"cell": [1, 2], "how": "hold"},
	"refuse": {"what": "place", "why": "occupied", "on": "operator", "cell": [1, 2]},
	"press": {"on": "observer", "cell": [4, 0], "how": "tap"},
	"pulse": {"auto": false},
	"skip": {"step": 3, "steps": 12},
	"hint": {"tier": 1},
	"hint_close": {"by": "player"},
	"rewind": {"to": 1},
	"rewind_refuse": {"why": "no_stamina"},
	"restart": {},
	"tut_open": {"again": false},
	"tut_step": {"step": 0},
	"tut_close": {"skipped": true},
	"marks": {"on": true},
	"lang": {"code": "he"},
	"flip": {"form": "portrait"},
	"leave": {"to": "settings"},
}


func _kinds(actions: ActionLog) -> Array:
	return actions.events().map(func(e: Dictionary) -> String: return e["k"])


func test_time_is_in_half_second_steps() -> void:
	var actions: ActionLog = ActionLog.new()
	actions.advance(0.49)
	actions.add("plan", 1)
	actions.advance(0.02)
	actions.add("select", 1, {"op": "adder"})
	actions.advance(1.3)
	actions.add("pulse", 1, {"auto": false})
	assert_eq(actions.events().map(func(e: Dictionary) -> float: return e["t"]), [0.0, 0.5, 1.5])
	actions.advance(-3.0)
	actions.advance(NAN)
	actions.advance(INF)
	assert_eq(actions.now(), 1.5, "a delta that is no time is ignored")


func test_event_shape_and_via() -> void:
	var actions: ActionLog = ActionLog.new()
	assert_true(actions.add("place", 2, {"op": "adder", "cell": ActionLog.cell(Vector2i(1, 2)), "dir": 3}))
	assert_eq(actions.events()[0], {"k": "place", "t": 0.0, "w": 2, "op": "adder", "cell": [1, 2], "dir": 3})
	assert_false(actions.events()[0].has("via"), "unknown input kind: no key")
	actions.via = "touch"
	assert_true(actions.add("pulse", 2, {"auto": true}))
	assert_eq(actions.events()[1], {"k": "pulse", "t": 0.0, "w": 2, "via": "touch", "auto": true})
	assert_eq(actions.events()[1].keys(), ["k", "t", "w", "via", "auto"], "always in this order")
	assert_eq(typeof(actions.events()[0]["w"]), TYPE_INT)
	assert_eq(typeof(actions.events()[0]["t"]), TYPE_FLOAT)
	# What events() gives is a copy.
	var copy: Array[Dictionary] = actions.events()
	copy[0]["cell"][0] = 9
	copy.clear()
	assert_eq(actions.events()[0]["cell"], [1, 2])
	assert_eq(actions.size(), 2)
	# The caller's own Dictionary is not kept either.
	var extra: Dictionary = {"cell": [3, 3]}
	actions.add("pick", 2, extra)
	extra["cell"][0] = 8
	assert_eq(actions.events()[2]["cell"], [3, 3])
	# A wave nobody can name is "unknown", not a lost event.
	assert_true(actions.add("plan", 99))
	assert_true(actions.add("plan", -1))
	assert_eq(actions.events()[3]["w"], 0)
	assert_eq(actions.events()[4]["w"], 0)


func test_every_sample_is_accepted() -> void:
	var actions: ActionLog = ActionLog.new()
	for kind: String in ActionLog.KINDS:
		assert_true(actions.add(kind, 1, SAMPLES[kind]), kind)
	assert_eq(_kinds(actions), ActionLog.KINDS)
	# The optional keys may be left out.
	assert_true(actions.add("remove", 1, {"cell": [0, 0]}))
	assert_true(actions.add("refuse", 1, {"what": "select", "why": "no_stock"}))


func test_unknown_kind_and_bad_extras_are_refused() -> void:
	var actions: ActionLog = ActionLog.new()
	assert_false(actions.add("dance", 1))
	assert_false(actions.add("", 1))
	assert_false(actions.add("refuse", 1, {"what": "place", "why": "a sentence"}))
	assert_false(actions.add("place", 1, {"op": "adder", "cell": [1, 2], "dir": 7}))
	assert_false(actions.add("place", 1, {"op": "adder", "cell": [1, 2]}), "a key is missing")
	assert_false(actions.add("place", 1, {"op": "Kin", "cell": [1, 2], "dir": 0}))
	assert_false(actions.add("plan", 1, {"note": "hi"}), "a key the kind does not have")
	assert_false(actions.add("plan", 1, {"t": 3.0}), "the log's own keys are not the caller's")
	assert_false(actions.add("plan", 1, {"via": "mouse"}))
	assert_false(actions.add("pick", 1, {"cell": [1]}))
	assert_false(actions.add("pick", 1, {"cell": [1, 2, 3]}))
	assert_false(actions.add("pick", 1, {"cell": [1.5, 2]}))
	assert_false(actions.add("pick", 1, {"cell": ["1", 2]}))
	assert_false(actions.add("pick", 1, {"cell": [1, 5000]}))
	assert_false(actions.add("pick", 1, {"cell": Vector2i(1, 2)}))
	assert_false(actions.add("pulse", 1, {"auto": 1}), "a number is not a yes or no")
	assert_false(actions.add("marks", 1, {"on": "operator"}))
	assert_false(actions.add("press", 1, {"on": true, "cell": [0, 0], "how": "tap"}))
	assert_false(actions.add("hint", 1, {"tier": 6}))
	assert_false(actions.add("rewind", 1, {"to": 0}))
	assert_false(actions.add("lang", 1, {"code": "xx"}))
	assert_false(actions.add("skip", 1, {"step": 1, "steps": "many"}))
	actions.via = "pen"
	assert_false(actions.add("plan", 1), "an input kind the list does not have")
	assert_eq(actions.size(), 0)
	assert_eq(actions.overflow(), {})


func test_stops_at_max_events() -> void:
	var actions: ActionLog = ActionLog.new()
	var refused: int = 0
	for i: int in 2005:
		if not actions.add("press", 1, SAMPLES["press"]):
			refused += 1
	assert_eq(ActionLog.MAX_EVENTS, 2000)
	assert_eq(actions.size(), 2000)
	assert_eq(refused, 5)
	assert_eq(actions.overflow(), {"press": 5})
	assert_false(actions.add("pulse", 1, {"auto": false}))
	assert_false(actions.add("dance", 1), "an unknown kind is never counted")
	assert_false(actions.add("pulse", 1, {"auto": "no"}), "nor an event that is refused")
	assert_eq(actions.overflow(), {"press": 5, "pulse": 1})
	assert_eq(actions.size(), 2000)
	# overflow() is a copy.
	actions.overflow()["press"] = 0
	assert_eq(actions.overflow()["press"], 5)


func test_clock_stops_at_a_day() -> void:
	var actions: ActionLog = ActionLog.new()
	actions.advance(86399.7)
	assert_eq(actions.now(), 86399.5)
	actions.advance(100.0)
	assert_eq(actions.now(), 86400.0)
	actions.advance(1.0e12)
	assert_eq(actions.now(), ActionLog.MAX_SECONDS)
	assert_true(actions.add("plan", 1))
	assert_eq(actions.events()[0]["t"], 86400.0)


func test_rewind_and_restart_keep_what_came_before() -> void:
	var actions: ActionLog = ActionLog.new()
	actions.add("place", 1, SAMPLES["place"])
	actions.add("pulse", 1, {"auto": false})
	actions.add("rewind", 2, {"to": 1})
	actions.add("plan", 1)
	actions.add("restart", 1)
	actions.add("plan", 1)
	assert_eq(_kinds(actions), ["place", "pulse", "rewind", "plan", "restart", "plan"])


func test_tutorial_questions() -> void:
	var actions: ActionLog = ActionLog.new()
	assert_false(actions.tutorial_opened())
	assert_false(actions.tutorial_open())
	assert_eq(actions.last_tutorial_step(), -1)
	actions.add("plan", 1)
	actions.add("tut_open", 1, {"again": false})
	assert_true(actions.tutorial_opened())
	assert_true(actions.tutorial_open())
	assert_eq(actions.last_tutorial_step(), -1)
	actions.add("tut_step", 1, {"step": 0})
	assert_eq(actions.last_tutorial_step(), 0)
	actions.add("tut_step", 1, {"step": 1})
	assert_eq(actions.last_tutorial_step(), 1)
	actions.add("tut_close", 1, {"skipped": true})
	assert_true(actions.tutorial_opened())
	assert_false(actions.tutorial_open())
	actions.add("tut_open", 1, {"again": true})
	assert_true(actions.tutorial_open())
	assert_eq(actions.last_tutorial_step(), -1, "a new opening has shown no step yet")
	actions.add("tut_step", 1, {"step": 2})
	assert_eq(actions.last_tutorial_step(), 2)


func test_what_the_game_does_by_itself_is_no_player_action() -> void:
	var actions: ActionLog = ActionLog.new()
	assert_false(actions.has_player_action())
	actions.add("plan", 1)
	actions.add("tut_open", 1, {"again": false})
	actions.add("tut_step", 1, {"step": 0})
	assert_false(actions.has_player_action())
	actions.add("pulse", 1, {"auto": true})
	actions.add("hint_close", 1, {"by": "auto"})
	actions.add("lang", 1, {"code": "nl"})
	actions.add("flip", 1, {"form": "landscape"})
	actions.add("leave", 1, {"to": "menu"})
	assert_false(actions.has_player_action())


func test_each_own_doing_is_a_player_action() -> void:
	var own: Array[Array] = [
		["tut_step", {"step": 1}],
		["tut_close", {"skipped": true}],
		["tut_open", {"again": true}],
		["pulse", {"auto": false}],
		["hint_close", {"by": "player"}],
	]
	for kind: String in ActionLog.PLAYER_KINDS:
		own.append([kind, SAMPLES[kind]])
	for entry: Array in own:
		var actions: ActionLog = ActionLog.new()
		actions.add("plan", 1)
		actions.add("tut_open", 1, {"again": false})
		actions.add("tut_step", 1, {"step": 0})
		assert_false(actions.has_player_action())
		assert_true(actions.add(entry[0], 1, entry[1]), entry[0])
		assert_true(actions.has_player_action(), entry[0])
	# The first step of a tutorial the player opened again is the game's; the
	# opening itself was the player's.
	var again: ActionLog = ActionLog.new()
	again.add("tut_step", 1, {"step": 3})
	assert_false(again.has_player_action(), "a first step, whatever its number")
	again.add("tut_step", 1, {"step": 3})
	assert_true(again.has_player_action())


func test_to_data_and_restore_round_trip() -> void:
	var actions: ActionLog = ActionLog.new()
	actions.via = "mouse"
	actions.language = "he"
	actions.form = "portrait"
	for kind: String in ActionLog.KINDS:
		actions.advance(0.7)
		actions.add(kind, 3, SAMPLES[kind])
	actions.advance(0.3)
	var data: Dictionary = actions.to_data()
	assert_eq(data["v"], ActionLog.VERSION)
	assert_eq(data.keys(), ["v", "clock", "events", "overflow", "via", "language", "form"])
	var back: ActionLog = ActionLog.restore(data)
	assert_eq(back.to_data(), data)
	assert_eq(back.events(), actions.events())
	assert_eq(back.now(), actions.now())
	assert_eq(back.via, "mouse")
	assert_eq(back.language, "he")
	assert_eq(back.form, "portrait")
	# The clock goes on from where it was.
	back.advance(0.5)
	back.add("plan", 4)
	assert_eq(back.events()[-1]["t"], actions.now() + 0.5)
	# to_data() is a copy.
	data["events"].clear()
	assert_eq(actions.size(), 24)
	# Through text (whole numbers come back as floats).
	var parsed: Variant = JSON.parse_string(JSON.stringify(actions.to_data()))
	var from_text: ActionLog = ActionLog.restore(parsed)
	assert_eq(from_text.events(), actions.events())
	assert_eq(from_text.now(), actions.now())
	assert_eq([from_text.via, from_text.language, from_text.form], ["mouse", "he", "portrait"])
	assert_eq(typeof(from_text.events()[4]["dir"]), TYPE_INT)
	assert_eq(typeof(from_text.events()[4]["cell"][0]), TYPE_INT)
	assert_eq(typeof(from_text.events()[4]["w"]), TYPE_INT)


func test_overflow_survives_a_round_trip() -> void:
	var actions: ActionLog = ActionLog.new()
	for i: int in 2003:
		actions.add("plan", 1)
	var back: ActionLog = ActionLog.restore(JSON.parse_string(JSON.stringify(actions.to_data())))
	assert_eq(back.size(), 2000)
	assert_eq(back.overflow(), {"plan": 3})
	assert_eq(typeof(back.overflow()["plan"]), TYPE_INT)
	# More events than the limit in the data: the first 2,000 stay, the rest is counted.
	var data: Dictionary = actions.to_data()
	data["events"].append({"k": "restart", "t": 0.0, "w": 1})
	var cut: ActionLog = ActionLog.restore(data)
	assert_eq(cut.size(), 2000)
	assert_eq(cut.overflow(), {"plan": 3, "restart": 1})


func test_restore_reads_defensively() -> void:
	var unreadable: Array = [
		null, "x", 7, [], {}, {"events": "no"}, {"clock": -5}, {"clock": NAN}, {"clock": INF},
		{"clock": "late"}, {"v": 2, "events": [{"k": "plan", "t": 1.0, "w": 1}]},
		{"v": "one", "events": [{"k": "plan", "t": 1.0, "w": 1}]},
		{"overflow": [1, 2]}, {"via": 3, "language": [], "form": {}},
	]
	for data: Variant in unreadable:
		var empty: ActionLog = ActionLog.restore(data)
		assert_not_null(empty, str(data))
		assert_eq(empty.size(), 0, str(data))
		assert_eq(empty.now(), 0.0, str(data))
		assert_eq(empty.overflow(), {}, str(data))
		assert_eq([empty.via, empty.language, empty.form], ["", "", ""], str(data))
		assert_true(empty.add("plan", 1), "a log that works: %s" % str(data))
	var mixed: ActionLog = ActionLog.restore({
		"clock": 4.2,
		"events": [
			{"k": "plan", "t": "soon"},
			7,
			{"k": "plan", "t": 1.0, "w": 1},
			{"k": "plan", "t": 1.0, "w": 1, "note": "hello"},
			{"k": "plan", "t": 1.25, "w": 1},
			{"k": "plan", "t": -1.0, "w": 1},
			{"k": "plan", "t": NAN, "w": 1},
			{"k": "plan", "t": 1.0, "w": 1.5},
			{"k": "plan", "t": 1.0, "w": 21},
			{"k": "plan", "t": 1.0, "w": 1, "via": "pen"},
			{"k": "dance", "t": 1.0, "w": 1},
			{"k": 4, "t": 1.0, "w": 1},
			{"t": 1.0, "w": 1},
			{"k": "refuse", "t": 1.0, "w": 1, "what": "place", "why": "you were too slow"},
		],
		"overflow": {"press": 4.0, "dance": 3, "plan": -1, "pulse": "many", "skip": 2.5, 7: 1},
		"via": "pen",
		"language": "klingon",
		"form": "round",
	})
	assert_eq(mixed.events(), [{"k": "plan", "t": 1.0, "w": 1}], "only the good event is kept")
	assert_eq(mixed.overflow(), {"press": 4})
	assert_eq(mixed.now(), 4.0)
	assert_eq([mixed.via, mixed.language, mixed.form], ["", "", ""])
	# A clock behind its own events is moved up to the last one.
	var behind: ActionLog = ActionLog.restore({"clock": 1.0, "events": [{"k": "plan", "t": 9.5, "w": 1}]})
	assert_eq(behind.now(), 9.5)
	var far: ActionLog = ActionLog.restore({"clock": 1.0e9})
	assert_eq(far.now(), ActionLog.MAX_SECONDS)


func test_clean_event() -> void:
	assert_eq(ActionLog.clean_event(null), {})
	assert_eq(ActionLog.clean_event("plan"), {})
	assert_eq(ActionLog.clean_event({}), {})
	assert_eq(
		ActionLog.clean_event({"dir": 2.0, "cell": [1.0, 2.0], "w": 3.0, "t": 2, "k": &"rotate", "via": &"key"}),
		{"k": "rotate", "t": 2.0, "w": 3, "via": "key", "cell": [1, 2], "dir": 2},
	)
	var clean: Dictionary = ActionLog.clean_event({"k": "move", "t": 0.5, "w": 1, "op": &"adder", "from": [0, 0], "cell": [1, 0]})
	assert_eq(typeof(clean["op"]), TYPE_STRING)
	assert_eq(typeof(clean["k"]), TYPE_STRING)
	assert_eq(clean.keys(), ["k", "t", "w", "op", "from", "cell"])
	assert_eq(ActionLog.clean_event({"k": "plan", "t": 86400.5, "w": 1}), {}, "past a day")
	assert_eq(ActionLog.clean_event({"k": "plan", "t": 1.0, "w": true}), {})
	assert_eq(ActionLog.clean_event({"k": "plan", "t": true, "w": 1}), {})


func test_every_kind_has_a_shape_and_tables_match_the_spec() -> void:
	assert_eq(ActionLog.KINDS, [
		"plan", "select", "pick", "clear", "place", "move", "rotate", "remove", "refuse", "press",
		"pulse", "skip", "hint", "hint_close", "rewind", "rewind_refuse", "restart", "tut_open",
		"tut_step", "tut_close", "marks", "lang", "flip", "leave",
	])
	assert_eq(ActionLog.KINDS.size(), 24)
	assert_eq(ActionLog.SHAPES.size(), 24)
	for kind: String in ActionLog.KINDS:
		assert_true(ActionLog.SHAPES.has(kind), kind)
		assert_true(SAMPLES.has(kind), "a sample for %s" % kind)
	assert_eq(ActionLog.KEEP_KINDS, ["plan", "pulse", "rewind", "restart"])
	assert_eq(ActionLog.PLAYER_KINDS, [
		"select", "pick", "clear", "place", "move", "rotate", "remove", "refuse", "press", "skip",
		"hint", "rewind", "rewind_refuse", "restart", "marks", "tut_close",
	])
	for kind: String in ActionLog.KEEP_KINDS + ActionLog.PLAYER_KINDS:
		assert_true(ActionLog.KINDS.has(kind), kind)
	assert_eq(ActionLog.MAX_EVENTS, 2000)
	assert_eq(ActionLog.TIME_STEP, 0.5)
	assert_eq(ActionLog.MAX_SECONDS, 86400.0)
	assert_eq(ActionLog.VERSION, 1)
	assert_eq(ActionLog.VIAS, ["touch", "mouse", "key"])
	assert_eq(ActionLog.WHYS, [
		"locked", "dialog", "outside", "occupied", "blocked", "no_stock", "unavailable",
		"nothing_selected", "no_operator", "other",
	])
	assert_eq(ActionLog.REWIND_WHYS, ["not_planning", "first_wave", "no_stamina", "other"])
	assert_eq(ActionLog.ONS, ["empty", "emitter", "observer", "barrier", "operator", "outside"])
	assert_eq([ActionLog.ON_EMPTY, ActionLog.ON_EMITTER, ActionLog.ON_OBSERVER, ActionLog.ON_BARRIER,
		ActionLog.ON_OPERATOR, ActionLog.ON_OUTSIDE], ActionLog.ONS, "a constant per word, for the board")
	assert_eq(ActionLog.FORMS, ["portrait", "landscape"])
	assert_eq(ActionLog.WHATS, ["place", "move", "rotate", "remove", "select"])
	assert_eq(ActionLog.CLEAR_HOWS, ["tray", "back", "secondary"])
	assert_eq(ActionLog.REMOVE_HOWS, ["button", "key", "secondary", "hold", "cycle"])
	assert_eq(ActionLog.PRESS_HOWS, ["tap", "hold"])
	assert_eq(ActionLog.CLOSE_BYS, ["player", "auto"])
	assert_eq(ActionLog.LEAVE_TOS, ["settings", "menu"])
	assert_eq(ActionLog.OPS, ["adder", "subtractor", "multiplier", "divider"])
	assert_eq(ActionLog.LANGS, ["en", "nl", "he", "ru", "pl", "rm", "uk"])
	# Every language the game has can be written in a "lang" event.
	assert_eq(ActionLog.LANGS.size(), I18n.LANGUAGES.size())
	for code: StringName in I18n.LANGUAGES:
		assert_true(ActionLog.LANGS.has(String(code)), String(code))


## The server's schema is the other half of the contract: its lists must be
## the game's lists, word for word.
func test_tables_match_the_servers_schema() -> void:
	var text: String = _schema_text()
	assert_false(text.is_empty(), "the schema can be read")
	var lists: Dictionary = {
		"VIAS": ActionLog.VIAS, "WHYS": ActionLog.WHYS, "REWIND_WHYS": ActionLog.REWIND_WHYS,
		"ONS": ActionLog.ONS, "LANGS": ActionLog.LANGS, "FORMS": ActionLog.FORMS,
	}
	for name: String in lists:
		assert_eq(_schema_list(text, name), lists[name], name)
	# The kinds, in the order of the schema's EVENT_KEYS block.
	var sorted_kinds: Array = _schema_shapes(text).keys()
	sorted_kinds.sort()
	var own: Array = ActionLog.KINDS.duplicate()
	own.sort()
	assert_eq(sorted_kinds, own)


## Each server event is strict: a key, a word or a range that only one side
## has makes the server answer 400, and the game then drops the attempt. So
## every kind's keys (in order), each key's check, its words, its range and
## whether it may be left out are compared with ActionLog.SHAPES.
func test_every_kind_has_the_servers_keys_words_and_ranges() -> void:
	var text: String = _schema_text()
	var theirs: Dictionary = _schema_shapes(text)
	assert_eq(theirs.size(), ActionLog.SHAPES.size(), "as many kinds")
	for kind: String in ActionLog.SHAPES:
		assert_true(theirs.has(kind), "the schema has \"%s\"" % kind)
		if not theirs.has(kind):
			continue
		var ours: Dictionary = {}
		var shape: Dictionary = ActionLog.SHAPES[kind]
		for key: String in shape:
			ours[key] = _own_check(shape[key])
		assert_eq((theirs[kind] as Dictionary).keys(), ours.keys(), "%s: the same keys, in the same order" % kind)
		for key: String in ours:
			assert_eq((theirs[kind] as Dictionary).get(key), ours[key], "%s.%s" % [kind, key])
	# What every event carries: t, w and via.
	var own_keys: RegExMatch = RegEx.create_from_string("t: z\\.number\\(\\)\\.min\\(0\\)\\.max\\((\\d+)\\)").search(text)
	assert_not_null(own_keys, "t")
	if own_keys != null:
		assert_eq(float(own_keys.get_string(1)), ActionLog.MAX_SECONDS, "t ends at the same second")
	assert_true(text.contains("Number.isInteger(t * 2)"), "t is in half seconds")
	assert_eq(ActionLog.TIME_STEP, 0.5)
	assert_true(text.contains("w: int(0, %d)," % ActionLog.MAX_WAVE), "w has the same range")
	assert_true(text.contains("via: z.enum(VIAS).optional(),"), "via is one of VIAS, or left out")
	assert_true(text.contains("export const MAX_EVENTS = %d;" % ActionLog.MAX_EVENTS), "the same most events")
	assert_true(text.contains("export const MAX_EVENTS_BYTES = %d;" % PlayReport.EVENTS_MAX_BYTES), "the same most bytes")


## The context of an attempt (PlayReport.context()) against the server's.
func test_the_context_has_the_servers_keys_and_words() -> void:
	var text: String = _schema_text()
	var block: RegExMatch = RegEx.create_from_string("(?s)const context = z\\s*\\.object\\(\\{(.*?)\\}\\)\\s*\\.strict\\(\\)").search(text)
	assert_not_null(block, "context")
	if block == null:
		return
	var theirs: Dictionary = _parse_keys(text, block.get_string(1))
	var sample: Dictionary = PlayReport.context({"lang": "en", "form": "landscape", "compact": false, "font_scale": 1.0,
		"touch_only": false, "reduced_motion": false, "timer": "standard", "tutorial": "none"})
	assert_eq(theirs.keys(), sample.keys(), "the same keys, in the same order")
	assert_eq(theirs.get("lang"), {"is": "word", "of": ActionLog.LANGS})
	assert_eq(theirs.get("form"), {"is": "word", "of": ActionLog.FORMS})
	assert_eq(theirs.get("timer"), {"is": "word", "of": PlayReport.CONTEXT_TIMERS})
	assert_eq(theirs.get("tutorial"), {"is": "word", "of": PlayReport.CONTEXT_TUTORIALS})
	for key: String in ["compact", "touch_only", "reduced_motion"]:
		assert_eq(theirs.get(key), {"is": "bool"}, key)
	assert_eq(theirs.get("font_scale"), {"is": "number", "min": PlayReport.FONT_SCALE_LOW, "max": PlayReport.FONT_SCALE_HIGH})


func _schema_text() -> String:
	return FileAccess.get_file_as_string("res://services/equilibrium-api/src/schemas.js")


## The words of the schema's exported list `name`.
func _schema_list(text: String, name: String) -> Array:
	var found: RegExMatch = RegEx.create_from_string("export const %s = \\[([^\\]]*)\\]" % name).search(text)
	assert_not_null(found, name)
	return _words(found.get_string(1)) if found != null else []


func _words(inside: String) -> Array:
	var words: Array = []
	for word: RegExMatch in RegEx.create_from_string("\"([a-z_]+)\"").search_all(inside):
		words.append(word.get_string(1))
	return words


## The schema's EVENT_KEYS as {kind: {key: check}}, each check in the form of
## _own_check().
func _schema_shapes(text: String) -> Dictionary:
	var block: RegExMatch = RegEx.create_from_string("(?s)const EVENT_KEYS = \\{(.*?)\\n\\};").search(text)
	assert_not_null(block, "EVENT_KEYS")
	var shapes: Dictionary = {}
	if block == null:
		return shapes
	for kind: RegExMatch in RegEx.create_from_string("(?s)\\n  ([a-z_]+): \\{(.*?)\\},(?=\\n  [a-z_]+: \\{|$)").search_all(block.get_string(1) + "\n"):
		shapes[kind.get_string(1)] = _parse_keys(text, kind.get_string(2))
	return shapes


## The `key: check, ...` entries of one object literal of the schema.
func _parse_keys(text: String, inside: String) -> Dictionary:
	var keys: Dictionary = {}
	var depth: int = 0
	var part: String = ""
	var parts: PackedStringArray = PackedStringArray()
	for i: int in inside.length():
		var c: String = inside[i]
		if c in "([{":
			depth += 1
		elif c in ")]}":
			depth -= 1
		if c == "," and depth == 0:
			parts.append(part)
			part = ""
		else:
			part += c
	parts.append(part)
	for entry: String in parts:
		var item: String = entry.strip_edges()
		if item.is_empty():
			continue
		var colon: int = item.find(":")
		# `op` alone is `op: op`.
		var key: String = item if colon < 0 else item.substr(0, colon).strip_edges()
		var check: String = item if colon < 0 else item.substr(colon + 1).strip_edges()
		keys[key] = _their_check(text, check)
	return keys


## One check of the schema (`z.enum([...])`, `int(0, 5)`, `cell.optional()`,
## ...) in the form of _own_check(); {"is": "?"} for one this test cannot read.
func _their_check(text: String, check: String) -> Dictionary:
	var out: Dictionary = {}
	var core: String = check
	if core.ends_with(".optional()"):
		core = core.trim_suffix(".optional()")
		out["optional"] = true
	var whole: RegExMatch = RegEx.create_from_string("^int\\((-?\\d+), (-?\\d+)\\)$").search(core)
	var words: RegExMatch = RegEx.create_from_string("^z\\.enum\\(\\[(.*)\\]\\)$").search(core)
	var named: RegExMatch = RegEx.create_from_string("^z\\.enum\\(([A-Z_]+)\\)$").search(core)
	var number: RegExMatch = RegEx.create_from_string("^z\\.number\\(\\)\\.min\\(([0-9.]+)\\)\\.max\\(([0-9.]+)\\)$").search(core)
	if core == "op" or core == "dir":
		var alias: RegExMatch = RegEx.create_from_string("(?m)^const %s = (.*);$" % core).search(text)
		assert_not_null(alias, core)
		out.merge(_their_check(text, alias.get_string(1)) if alias != null else {"is": "?"})
	elif core == "cell":
		var tuple: RegExMatch = RegEx.create_from_string("(?m)^const cell = z\\.tuple\\(\\[int\\(-(\\d+), (\\d+)\\), int\\(-(\\d+), (\\d+)\\)\\]\\);$").search(text)
		assert_not_null(tuple, "cell")
		out["is"] = "cell"
		if tuple != null:
			for group: int in [1, 2, 3, 4]:
				assert_eq(int(tuple.get_string(group)), ActionLog.CELL_LIMIT, "a cell coordinate's range")
	elif core == "z.boolean()":
		out["is"] = "bool"
	elif whole != null:
		out["is"] = "int"
		out["min"] = int(whole.get_string(1))
		out["max"] = int(whole.get_string(2))
	elif words != null:
		out["is"] = "word"
		out["of"] = _words(words.get_string(1))
	elif named != null:
		out["is"] = "word"
		out["of"] = _schema_list(text, named.get_string(1))
	elif number != null:
		out["is"] = "number"
		out["min"] = float(number.get_string(1))
		out["max"] = float(number.get_string(2))
	else:
		out["is"] = "?"
		out["text"] = check
	return out


## One check of ActionLog.SHAPES as plain data: {"is", then "of" (the words,
## an untyped Array), or "min" and "max"; "optional": true when it is}.
func _own_check(check: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if bool(check.get("optional", false)):
		out["optional"] = true
	out["is"] = check["is"]
	if check.has("of"):
		out["of"] = Array(check["of"])
	if check.has("min"):
		out["min"] = int(check["min"])
		out["max"] = int(check["max"])
	return out


func test_every_refusal_code_is_in_the_log_table() -> void:
	# The simulation gives a refused edit a code and knows nothing of the log;
	# the board writes that code as a "refuse" event's `why`, so each must be a
	# word of the table (and so of the server's schema).
	var codes: Array[StringName] = [
		GridManager.CODE_OUTSIDE, GridManager.CODE_OCCUPIED, GridManager.CODE_BLOCKED,
		GridManager.CODE_NO_STOCK, GridManager.CODE_NO_OPERATOR, GridManager.CODE_OTHER,
		GameSession.CODE_LOCKED,
	]
	for code: StringName in codes:
		assert_true(ActionLog.WHYS.has(String(code)), "\"%s\" is a reason of the log" % code)
		var actions: ActionLog = ActionLog.new()
		assert_true(
			actions.add("refuse", 1, {"what": "place", "why": String(code)}),
			"a refusal for \"%s\" is accepted" % code,
		)
	assert_eq(GridManager.CODE_NONE, &"")
	assert_false(ActionLog.WHYS.has(""), "no reason is not a reason")
	# No constant was left out of the list above.
	var grid_codes: int = 0
	for name: String in (GridManager as Script).get_script_constant_map():
		if name.begins_with("CODE_"):
			grid_codes += 1
	assert_eq(grid_codes, 7, "six codes and CODE_NONE")


func test_cell() -> void:
	assert_eq(ActionLog.cell(Vector2i(3, -1)), [3, -1])
	assert_eq(typeof(ActionLog.cell(Vector2i(3, 4))[0]), TYPE_INT)


func test_via_of() -> void:
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	assert_eq(ActionLog.via_of(touch), "touch")
	assert_eq(ActionLog.via_of(InputEventScreenDrag.new()), "touch")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	assert_eq(ActionLog.via_of(click), "mouse")
	var emulated: InputEventMouseButton = InputEventMouseButton.new()
	emulated.pressed = true
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	assert_eq(ActionLog.via_of(emulated), "", "a mouse press made from a touch says nothing")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	assert_eq(ActionLog.via_of(key), "key")
	var released: InputEventKey = InputEventKey.new()
	released.keycode = KEY_R
	assert_eq(ActionLog.via_of(released), "")
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.pressed = true
	assert_eq(ActionLog.via_of(pad), "key", "keyboard and gamepad together")
	assert_eq(ActionLog.via_of(InputEventJoypadButton.new()), "")
	assert_eq(ActionLog.via_of(InputEventMouseMotion.new()), "")
	assert_eq(ActionLog.via_of(InputEventJoypadMotion.new()), "")
	assert_eq(ActionLog.via_of(null), "")


## The words of the game's Detailed text that name each kind of event (spec
## 15.28, 4.4: the text names everything that is recorded). The Privacy page
## has the same table (deploy/site/test/landing.test.ts, ACTION_KIND_WORDS).
## A new kind fails this test until the texts name it.
const KIND_WORDS: Dictionary = {
	"plan": "every pulse",
	"select": "every operator you pick",
	"pick": "every operator you pick",
	"clear": "let go of",
	"place": "place,",
	"move": "move,",
	"rotate": "turn or remove",
	"remove": "turn or remove",
	"refuse": "every press the game does not accept",
	"press": "every press on the board that does nothing",
	"pulse": "every pulse",
	"skip": "each replay you skip",
	"hint": "hint, rewind",
	"hint_close": "each hint you close",
	"rewind": "rewind, restart",
	"rewind_refuse": "every press the game does not accept",
	"restart": "restart and tutorial step",
	"tut_open": "tutorial step",
	"tut_step": "tutorial step",
	"tut_close": "tutorial step",
	"marks": "each time you show or hide your mistakes",
	"lang": "each change of language",
	"flip": "of upright or landscape",
	"leave": "each time you open Settings",
}


func test_the_detailed_texts_name_every_kind_of_event() -> void:
	var own: Array = ActionLog.KINDS.duplicate()
	own.sort()
	var named: Array = KIND_WORDS.keys()
	named.sort()
	assert_eq(named, own, "a phrase for every kind")
	# The Settings help is too heavy to preload here: its text is read.
	var settings_text: String = FileAccess.get_file_as_string("res://src/ui/accessibility_settings.gd")
	var help: RegExMatch = RegEx.create_from_string("(?m)^const SHARE_HELP: String = \"(.*)\"$").search(settings_text)
	assert_not_null(help, "SHARE_HELP")
	var texts: Dictionary = {
		"the Detailed button's description": PlayDataConsent.CHOICE_DESCRIPTIONS[2],
		"the Settings help": help.get_string(1) if help != null else "",
	}
	for where: String in texts:
		var text: String = texts[where]
		for kind: String in KIND_WORDS:
			assert_true(text.contains(KIND_WORDS[kind]), "%s names \"%s\" (%s)" % [where, kind, KIND_WORDS[kind]])
		# The per-wave digests (PlayReport's turns) and a try that was left.
		assert_true(text.contains("what you placed on each wave and what each wave collected and lost"), "%s names the per-wave results" % where)
		assert_true(text.contains("A try you leave for the menu is sent too."), "%s names a try that was left" % where)
		assert_true(text.contains("with the time of each and whether you used touch, a mouse or keys"), "%s names the time and the input kind" % where)
