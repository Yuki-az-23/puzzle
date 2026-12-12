extends "res://tests/test_base.gd"
## tests/level_verifier.gd: every check of the level verifier and the exact
## message a level designer gets when it fails.

const LevelVerifier := preload("res://tests/level_verifier.gd")
const SAMPLE_PATH: String = "res://src/levels/data/world_1/level_01.json"


## A level that needs one Adder: red goes right along row 3, the collector is
## at the bottom of column 3. The solution scores 10 + 100 (perfect) = 110.
## It has ONE round, so its round-1 arrangement is the whole solution and
## static play (spec 15.12) reaches 3 stars by definition: "allow_static" keeps
## these checks about the other rules (tests/unit/test_level_escalation.gd
## covers the escalation check).
func _level(overrides: Dictionary = {}) -> Dictionary:
	var data: Dictionary = level_dict({
		"intro": "Intro",
		"hint": "Hint",
		"allow_static": true,
		"operators_available": {"adder": 1},
		"collection_zones": [collector([3, 6], ["red"], 1)],
		"stars": {"1_star": 0, "2_star": 50, "3_star": 110},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]}],
	})
	for key: Variant in overrides:
		data[key] = overrides[key]
	return data


func _verify(overrides: Dictionary = {}, expected_number: int = 1) -> Dictionary:
	return LevelVerifier.verify_level(LevelData.from_dict(_level(overrides)), expected_number)


func _problems(overrides: Dictionary = {}) -> PackedStringArray:
	var problems: PackedStringArray = _verify(overrides)["problems"]
	return problems


func test_good_level_passes() -> void:
	var report: Dictionary = _verify()
	assert_eq(report["problems"], PackedStringArray())
	assert_eq(report["warnings"], PackedStringArray())
	assert_eq(report["name"], "Test Level")
	assert_eq(report["number"], 1)
	assert_true(report["played"])
	assert_eq(report["outcome"], &"win")
	assert_eq(report["score"], 110)
	assert_eq(report["stars"], 3)
	assert_eq(report["star_2"], 50)
	assert_eq(report["star_3"], 110)
	assert_eq(report["turn_scores"], [110])
	assert_eq(report["chaos"], "off")
	assert_eq(report["used"], "+ 1/1")
	assert_eq(report["trivial_outcome"], &"incomplete")
	assert_eq(report["trivial_score"], 0)
	var lines: PackedStringArray = LevelVerifier.report_lines(report)
	assert_eq(lines.size(), 6)
	assert_eq(lines[0], "    outcome: win   score: 110   stars: 3   (2-star 50, 3-star 110)")
	assert_eq(lines[1], "    per-turn score: [110]")
	assert_eq(lines[2], "    final chaos: off   operators used: + 1/1   no-operator run: incomplete (score 0)")
	assert_eq(lines[3], "    demand per round (particles/density/sources/colours[/chaos after pulse]): r1 1/1/1/1")
	assert_eq(lines[4], "    static play (round-1 arrangement kept): win, score 110, 3 stars   re-planned rounds: 0 of 0")
	assert_eq(lines[5], "    every wave asks for a move: yes")


func test_sample_level_passes() -> void:
	# Level 1 is the one level allowed "allow_static" (spec 15.12); it is set
	# here so this test keeps checking the other rules while level 1 is being
	# redesigned. The escalation check itself: tests/unit/test_level_escalation.gd.
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAMPLE_PATH))
	assert_eq(typeof(parsed), TYPE_DICTIONARY, "level 1 is a JSON object")
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	data["allow_static"] = true
	var report: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(data), 1)
	assert_eq(report["problems"], PackedStringArray())
	assert_eq(report["outcome"], &"win")
	assert_eq(report["stars"], 3)


func test_validation_errors_are_listed_and_nothing_is_played() -> void:
	var report: Dictionary = _verify({"grid_size": [2, 2], "name": ""})
	var problems: PackedStringArray = report["problems"]
	assert_false(report["played"])
	assert_any_contains(problems, "validation: grid_size: 2x2 is outside 3-16")
	assert_any_contains(problems, "validation: name: required non-empty string")
	assert_eq(LevelVerifier.report_lines(report).size(), problems.size(), "one FAILED line per problem")
	assert_true(LevelVerifier.report_lines(report)[0].begins_with("    FAILED: validation: "))


func test_missing_file() -> void:
	var report: Dictionary = LevelVerifier.verify_file("res://src/levels/data/world_1/nope.json", 2)
	assert_any_contains(report["problems"], "validation: file not found: res://src/levels/data/world_1/nope.json")


func test_wrong_level_number() -> void:
	var report: Dictionary = _verify({}, 3)
	assert_eq(report["problems"], PackedStringArray(["validation: the file is level_03.json but \"number\" is 1"]))
	assert_eq(_verify({}, 0)["problems"], PackedStringArray(), "0 skips the number check")


func test_no_solution() -> void:
	var data: Dictionary = _level()
	data.erase("solution")
	var report: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(data), 1)
	assert_eq(report["problems"], PackedStringArray(["no \"solution\" in the level file"]))
	assert_false(report["played"])


func test_solution_that_does_not_deliver_enough() -> void:
	var problems: PackedStringArray = _problems({"collection_zones": [collector([3, 6], ["red"], 5)]})
	assert_eq(problems, PackedStringArray([
		"the solution does not win: outcome is 'incomplete' - collector 0 at [3, 6] got 1 of 5 density",
	]))


func test_solution_below_three_stars() -> void:
	var problems: PackedStringArray = _problems({"stars": {"1_star": 0, "2_star": 50, "3_star": 111}})
	assert_eq(problems, PackedStringArray([
		"the solution scores 110, below the 3_star threshold 111 (per-turn scores [110])",
	]))


func test_level_won_without_operators() -> void:
	var straight: Dictionary = {"collection_zones": [collector([6, 3], ["red"], 1)], "solution": []}
	var problems: PackedStringArray = _problems(straight)
	assert_eq(problems.size(), 1)
	assert_eq(problems[0], "the level is won without placing any operator (score 160); add \"allow_trivial\": true if that is intended")
	straight["allow_trivial"] = true
	assert_eq(_problems(straight), PackedStringArray())
	assert_eq(_verify(straight)["trivial_outcome"], &"win")


func test_solution_uses_more_operators_than_the_stock() -> void:
	var problems: PackedStringArray = _problems({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
		{"op": "place", "type": "adder", "pos": [3, 5], "dir": "down"},
	]}]})
	assert_eq(problems, PackedStringArray(["solution turn 0: action 1: place adder at [3, 5]: no Kin left in stock"]))

	var none: PackedStringArray = _problems({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "subtractor", "pos": [3, 3], "dir": "down"},
	]}]})
	assert_any_contains(none, "solution turn 0: action 0: place subtractor at [3, 3]: no Tide left in stock")
	assert_any_contains(none, "the solution does not win")


func test_solution_with_an_illegal_action() -> void:
	var twice: PackedStringArray = _problems({
		"operators_available": {"adder": 2},
		"solution": [{"turn": 0, "actions": [
			{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
			{"op": "place", "type": "adder", "pos": [3, 3], "dir": "left"},
		]}],
	})
	assert_eq(twice, PackedStringArray(["solution turn 0: action 1: place adder at [3, 3]: This cell is taken. Pick an empty cell, or move the operator first."]))

	var nothing_there: PackedStringArray = _problems({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
		{"op": "rotate", "pos": [4, 4], "dir": "up"},
	]}]})
	assert_eq(nothing_there, PackedStringArray(["solution turn 0: action 1: rotate at [4, 4]: no operator there"]))

	# Targets that can never hold an operator are already caught by validation.
	var on_collector: PackedStringArray = _problems({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "adder", "pos": [3, 6], "dir": "down"},
	]}]})
	assert_any_contains(on_collector, "validation: solution[0].actions[0].pos: [3, 6] is not an empty cell (collection_zones[0])")


func test_overload_before_the_last_turn() -> void:
	# Turn 0 loses the particle: 90 + 3 + 2 = 95 = overload.
	var problems: PackedStringArray = _problems({
		"number": 26,
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"entropy": entropy_dict({"start": 90}),
		"solution": [{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]}],
	})
	assert_eq(problems.size(), 3)
	assert_eq(problems[0], "validation: the file is level_01.json but \"number\" is 26")
	assert_eq(problems[1], "solution turn 1 was never reached (the level ended after turn 0)")
	assert_eq(problems[2], "the solution does not win: outcome is 'overload' - after turn 0 of 2 chaos was 95 (overload at >= 95, stasis at <= 5)")


func test_chaos_outside_the_equilibrium_zone() -> void:
	var report: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(_level({
		"number": 26, "entropy": entropy_dict({"start": 75}),
	})), 26)
	assert_eq(report["problems"], PackedStringArray([
		"the solution does not win: outcome is 'incomplete' - chaos ended at 76, outside the equilibrium zone 30-70",
	]))
	assert_eq(report["chaos"], "76 (zone 30-70)")


func test_missing_required_combo() -> void:
	var problems: PackedStringArray = _problems({"required_combos": ["Perfect Loop", "full_spectrum"]})
	assert_eq(problems, PackedStringArray([
		"the solution does not win: outcome is 'incomplete' - required combo 'perfect_loop' was never triggered; required combo 'full_spectrum' was never triggered",
	]))


func test_several_reasons_are_all_reported() -> void:
	var problems: PackedStringArray = _problems({
		"collection_zones": [collector([3, 6], ["red"], 4), collector([6, 6], ["blue"], 2)],
		"required_combos": ["quantum_collapse"],
	})
	assert_eq(problems.size(), 1)
	assert_true(problems[0].contains("collector 0 at [3, 6] got 1 of 4 density"))
	assert_true(problems[0].contains("collector 1 at [6, 6] got 0 of 2 density"))
	assert_true(problems[0].contains("required combo 'quantum_collapse' was never triggered"))


## Two Observers over 3 waves, no operators: collector 0 at [6, 3] takes the
## red Emitter of row 3 (every wave), collector 1 at [6, 5] is waiting and
## gets the red Emitter of row 5 on the waves `feed` lists (required
## `required`).
func _waiting_level(feed: Array, required: int = 1) -> Dictionary:
	var waiting_zone: Dictionary = collector([6, 5], ["red"], required)
	waiting_zone["waiting"] = true
	return {
		"turns": 3,
		"operators_available": {},
		"sources": [source([0, 3], "red", "right", [1, 1, 1]), source([0, 5], "red", "right", feed)],
		"collection_zones": [collector([6, 3], ["red"], 1), waiting_zone],
		"solution": [],
		"stars": {"1_star": 0, "2_star": 5, "3_star": 10},
	}


func test_waiting_shortfall_reason() -> void:
	var problems: PackedStringArray = _problems(_waiting_level([0, 0, 1]))
	assert_any_contains(problems, "the solution does not win: outcome is 'incomplete' - collector 1 at [6, 5] got 1 of 1+2 density (2 waiting marks)")
	var lines: PackedStringArray = LevelVerifier.trace_lines(LevelData.from_dict(_level(_waiting_level([0, 0, 1]))))
	assert_true(lines.has("       progress: zone 0 1/1, zone 1 0/1+1"), "\n".join(lines))
	assert_true(lines.has("       progress: zone 0 3/1, zone 1 1/1+2"), "\n".join(lines))
	# Fed on wave 1, passed by on wave 2 while still short: one mark.
	var one: PackedStringArray = _problems(_waiting_level([1, 0, 0], 2))
	assert_any_contains(one, "collector 1 at [6, 5] got 1 of 2+1 density (1 waiting mark)")


## Spec 15.29 section 9 (owner's ruling 2026-11-22): a waiting collector the
## stored solution never leaves with a mark is an informational NOTE, not a
## warning: the rule is pressure on a player who leaves it out. It never
## fails the level and is printed as "note: ...".
func test_waiting_never_marked_is_a_note() -> void:
	var expected: String = "collector 1 is waiting but never holds a waiting mark in the solution"
	var report: Dictionary = _verify(_waiting_level([1, 1, 1]))
	assert_eq(report["outcome"], &"win")
	assert_any_contains(report["notes"], expected)
	for problem: String in report["problems"]:
		assert_false(problem.contains("is waiting but"), "not a failure: %s" % problem)
	for warning: String in report["warnings"]:
		assert_false(warning.contains("is waiting but"), "not a warning: %s" % warning)
	var lines: PackedStringArray = LevelVerifier.report_lines(report)
	assert_any_contains(lines, "    note: " + expected)
	for line: String in lines:
		assert_false(line.begins_with("    warning:") and line.contains("is waiting but"), line)
	# Unfed only on the last wave, which adds no mark (spec 4.2): still never shows.
	var last_unfed: Dictionary = _verify(_waiting_level([1, 1, 0]))
	assert_any_contains(last_unfed["notes"], expected)
	var late: Dictionary = _verify(_waiting_level([0, 1, 1]))
	assert_eq(late["notes"], PackedStringArray())
	# A level with no waiting collector has no notes.
	assert_eq(_verify()["notes"], PackedStringArray())


func test_warnings_do_not_fail_the_level() -> void:
	var early_gauge: Dictionary = _verify({"entropy": entropy_dict(), "intro": "", "hint": " ", "bogus": 1})
	assert_eq(early_gauge["problems"], PackedStringArray())
	var warnings: PackedStringArray = early_gauge["warnings"]
	assert_any_contains(warnings, "unknown key 'bogus'")
	assert_any_contains(warnings, "levels 1-25 should have \"entropy\": null")
	assert_any_contains(warnings, "\"intro\" is empty")
	assert_any_contains(warnings, "\"hint\" is empty")
	assert_any_contains(LevelVerifier.report_lines(early_gauge), "    warning: \"hint\" is empty")

	var late_no_gauge: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(_level({"number": 26})), 26)
	assert_eq(late_no_gauge["problems"], PackedStringArray())
	assert_any_contains(late_no_gauge["warnings"], "levels after 25 should have an entropy gauge")


func test_cut_off_cascade_is_a_warning() -> void:
	# Two Adders facing each other keep a second particle bouncing for 200 steps.
	var report: Dictionary = _verify({
		"operators_available": {"adder": 3},
		"sources": [source([0, 3], "red", "right", [1]), source([0, 1], "red", "right", [1])],
		"solution": [{"turn": 0, "actions": [
			{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
			{"op": "place", "type": "adder", "pos": [2, 1], "dir": "right"},
			{"op": "place", "type": "adder", "pos": [4, 1], "dir": "left"},
		]}],
		"stars": {"1_star": 0, "2_star": 5, "3_star": 10},
	})
	assert_eq(report["problems"], PackedStringArray())
	assert_any_contains(report["warnings"], "solution turn 0: the cascade was cut off by the 200-step / 256-particle cap")


func test_trace_lists_every_step() -> void:
	var level: LevelData = LevelData.from_dict(_level({
		"number": 26,
		"operators_available": {"adder": 2, "subtractor": 1},
		"sources": [source([0, 3], "red", "right", [3])],
		"collection_zones": [collector([3, 6], ["red"], 3)],
		"entropy": entropy_dict(),
		"solution": [{"turn": 0, "actions": [
			{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
			{"op": "place", "type": "subtractor", "pos": [3, 4], "dir": "down"},
		]}],
	}))
	var lines: PackedStringArray = LevelVerifier.trace_lines(level)
	var expected: Array[String] = [
		"--- trace of level 26 \"Test Level\" ---",
		"  TURN 0   actions: place adder [3,3] down; place subtractor [3,4] down",
		"      S..+...",
		"      ...-...",
		"      ...C...",
		"    operators: [+]@[3,3]v [-]@[3,4]v   left in stock: + 1, - 0",
		"    step 0   chaos 59",
		"      spawn   #1,#2,#3  red d1 @[0,3]>",
		"      move    #1,#2,#3 [2,3]->[3,3]",
		"      operate [+]@[3,3]v merge  in: #1,#2,#3  out: #4 red d3 Dense",
		"    step 4   chaos 53",
		"      operate [-]@[3,4]v refine  in: #4  out: #4 red d3 Refined",
		"      combo   Perfect Loop x2 +50 @[3,4]",
		"      collect #4 red d3 Refined -> zone 0 @[3,6]  +90 pts",
		"    => +380  (collected 90 pts x2, combo bonus 50, perfect 100, efficiency 50, near-miss 0)",
		"       collected 1, lost 0, chaos 50 -> 51, total score 380, outcome: win",
		"       progress: zone 0 3/3",
		"--- end of trace ---",
	]
	for line: String in expected:
		assert_true(lines.has(line), "trace line missing: '%s'" % line)
	assert_eq(lines[lines.size() - 1], "--- end of trace ---")


func test_trace_explains_a_failed_solution() -> void:
	var level: LevelData = LevelData.from_dict(_level({
		"collection_zones": [collector([3, 6], ["blue"], 1)],
		"solution": [{"turn": 0, "actions": [
			{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
			{"op": "remove", "pos": [5, 5]},
		]}],
	}))
	var lines: PackedStringArray = LevelVerifier.trace_lines(level)
	assert_true(lines.has("    ! action 1: remove at [5, 5]: no operator there"))
	assert_true(lines.has("      lost    #1 @[3,6] (rejected)"))
	assert_true(lines.has("  not won - collector 0 at [3, 6] got 0 of 1 density"))


func test_trace_of_an_invalid_level() -> void:
	var lines: PackedStringArray = LevelVerifier.trace_lines(LevelData.from_dict({"number": 3, "name": "Broken"}))
	assert_true(lines.has("--- trace of level 03 \"Broken\" ---"))
	assert_true(lines.has("  (the level is invalid; nothing to trace)"))


## Spec 15.38 (par chip): a level that shows par keeps its 3_star above
## the solution's score - 50, or par and the stars could disagree. A
## warning, never a problem.
func test_par_three_star_warning() -> void:
	var at_limit: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(_level({
		"number": 5, "stars": {"1_star": 0, "2_star": 50, "3_star": 60}})), 5)
	assert_eq(at_limit["problems"], PackedStringArray())
	assert_any_contains(at_limit["warnings"], "3_star 60 is not above the solution's score 110 - 50")
	var above: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(_level({
		"number": 5, "stars": {"1_star": 0, "2_star": 50, "3_star": 61}})), 5)
	for warning: String in above["warnings"]:
		assert_false(warning.contains("3_star"), "no par warning at solution - 49: %s" % warning)
	# Level 1 shows no par chip: no warning.
	var level_one: Dictionary = _verify({"stars": {"1_star": 0, "2_star": 50, "3_star": 60}})
	for warning: String in level_one["warnings"]:
		assert_false(warning.contains("3_star"), "no par chip, no par warning: %s" % warning)
	# Owner, 2026-12-01: stars fit par on levels 5-55 (2-25, then 4-48, before spec 15.40 and its amendment), so the gap is a
	# warning on the later levels too, never a note.
	for number: int in [36, 55]:
		var late: Dictionary = LevelVerifier.verify_level(LevelData.from_dict(_level({
			"number": number, "stars": {"1_star": 0, "2_star": 50, "3_star": 60}})), number)
		assert_eq(late["problems"], PackedStringArray())
		assert_any_contains(late["warnings"], "3_star 60 is not above the solution's score 110 - 50")
		for note: String in late["notes"]:
			assert_false(note.contains("3_star"), "level %d: a warning, not a note: %s" % [number, note])


## Spec 15.38 on the shipped levels: a full verify_levels run prints no par
## warning. Each of the 55 level files plays its stored solution, and its
## 3_star stays above that score - PAR_STAR_MARGIN wherever par is shown.
func test_shipped_levels_have_no_par_warning() -> void:
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(number), number]
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d loads" % number)
		if not level.is_valid():
			continue
		var run: Dictionary = LevelVerifier.play(level, true)
		var score: int = run["score"]
		assert_eq(LevelVerifier.par_star_warning(level, score), "", "level %d (solution %d, 3_star %d)" % [number, score, level.star_3])
