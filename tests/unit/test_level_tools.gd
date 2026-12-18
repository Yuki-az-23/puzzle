extends "res://tests/test_base.gd"
## The headless level tools: level selection on the command line
## (tests/level_args.gd) and the slack measurements behind
## tests/level_slack.gd (tests/slack_analyzer.gd). The hint-following player
## (tests/hint_follower.gd) is covered by test_hint_planner.gd.
##
## Every level here is a small synthetic one whose winning layouts can be
## counted by hand, so nothing depends on the shipped levels.

const LevelArgs := preload("res://tests/level_args.gd")
const SlackAnalyzer := preload("res://tests/slack_analyzer.gd")

## Direction indices of a layout (SlackAnalyzer.DIRS).
const FACE_UP: int = 0
const FACE_RIGHT: int = 1
const FACE_DOWN: int = 2
const FACE_LEFT: int = 3


## 3x3: a red source in the top left corner going right, two waves of one;
## the collector in the middle of the bottom row needs both. One Adder in
## stock. The only layout that wins is the Adder on [1, 0] facing down.
func _corner_level(overrides: Dictionary = {}) -> LevelData:
	var data: Dictionary = {
		"grid_size": [3, 3],
		"operators_available": {"adder": 1},
		"sources": [source([0, 0], "red", "right", [1, 1])],
		"collection_zones": [collector([1, 2], ["red"], 2)],
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [1, 0], "dir": "down"}]}],
	}
	for key: Variant in overrides:
		data[key] = overrides[key]
	return make_level(data)


## Three waves along row 3; the right collector needs two of them, the
## bottom one needs one. One Adder. No layout that is never touched wins.
func _detour_level() -> LevelData:
	return make_level({
		"operators_available": {"adder": 1},
		"sources": [source([0, 3], "red", "right", [1, 1, 1])],
		"collection_zones": [collector([6, 3], ["red"], 2), collector([3, 6], ["red"], 1)],
		"solution": [
			{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]},
			{"turn": 2, "actions": [{"op": "remove", "pos": [3, 3]}]},
		],
	})


func _layout(ops: Array) -> PackedInt32Array:
	var layout: PackedInt32Array = PackedInt32Array()
	for op: Array in ops:
		layout.append_array(PackedInt32Array([int(op[0]), int(op[1]), int(op[2]), int(op[3])]))
	return layout


func _rng() -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	return rng


# ----------------------------------------------------------------------------
# Level arguments
# ----------------------------------------------------------------------------

func test_level_arguments() -> void:
	var flags: Array[String] = ["--verbose"]
	var valued: Array[String] = ["--samples"]
	var parsed: Dictionary = LevelArgs.parse(PackedStringArray(["world_3", "level_16", "12", "--verbose", "--samples", "500"]), flags, valued)
	assert_eq(parsed["numbers"], [12, 16, 45, 46, 47, 48, 49, 50], "a world, a level_NN and a number, sorted, no repeats")
	assert_true((parsed["errors"] as PackedStringArray).is_empty(), str(parsed["errors"]))
	assert_true((parsed["flags"] as Dictionary).has("--verbose"))
	assert_eq(LevelArgs.int_value(parsed, "--samples", 6000, 1), 500)
	assert_eq(LevelArgs.int_value(parsed, "--seconds", 40, 1), 40, "an absent option gives the fallback")
	assert_false(parsed["all"])
	var entries: Array[Dictionary] = LevelArgs.entries(parsed)
	assert_eq(entries.size(), 8)
	assert_eq(entries[0]["path"], "res://src/levels/data/world_1/level_12.json")
	assert_eq(entries[7]["label"], "L50")
	assert_eq(entries[7]["path"], "res://src/levels/data/world_3/level_50.json")

	var everything: Dictionary = LevelArgs.parse(PackedStringArray(), flags, valued)
	assert_true(everything["all"], "no level argument: all levels")
	assert_eq((everything["numbers"] as Array).size(), GameTypes.LEVEL_COUNT)

	var with_file: Dictionary = LevelArgs.parse(PackedStringArray(["--file", "user://draft.json"]), flags, valued)
	assert_eq((with_file["numbers"] as Array).size(), 0, "a file alone selects no numbered level")
	assert_eq(LevelArgs.entries(with_file)[0]["path"], "user://draft.json")

	var bad: Dictionary = LevelArgs.parse(PackedStringArray(["world_9", "99", "--what", "--samples"]), flags, valued)
	assert_eq((bad["errors"] as PackedStringArray).size(), 4, str(bad["errors"]))
	var not_a_number: Dictionary = LevelArgs.parse(PackedStringArray(["--samples", "many"]), flags, valued)
	assert_eq(LevelArgs.int_value(not_a_number, "--samples", 6000, 1), 6000)
	assert_eq((not_a_number["errors"] as PackedStringArray).size(), 1, "a value that is not a number is an error")


# ----------------------------------------------------------------------------
# Layouts
# ----------------------------------------------------------------------------

func test_layout_key_and_distance() -> void:
	var a: PackedInt32Array = _layout([[0, 1, 0, FACE_DOWN], [1, 2, 2, FACE_RIGHT]])
	var same: PackedInt32Array = _layout([[1, 2, 2, FACE_RIGHT], [0, 1, 0, FACE_DOWN]])
	var turned: PackedInt32Array = _layout([[0, 1, 0, FACE_LEFT], [1, 2, 2, FACE_RIGHT]])
	var moved: PackedInt32Array = _layout([[0, 1, 1, FACE_DOWN], [1, 2, 2, FACE_RIGHT]])
	assert_eq(SlackAnalyzer.layout_key(a), SlackAnalyzer.layout_key(same), "the order of the operators does not matter")
	assert_ne(SlackAnalyzer.layout_key(a), SlackAnalyzer.layout_key(turned))
	assert_near(SlackAnalyzer.layout_distance(a, same), 0.0)
	assert_near(SlackAnalyzer.layout_distance(a, turned), 0.25, "another facing")
	assert_near(SlackAnalyzer.layout_distance(a, moved), 2.0, "one operator on another cell")
	assert_near(SlackAnalyzer.layout_distance(a, PackedInt32Array()), 2.0, "two operators against none")
	var actions: Array = SlackAnalyzer.layout_actions(a)
	assert_eq(actions.size(), 2)
	assert_eq(actions[0], {"op": "place", "type": "adder", "pos": [1, 0], "dir": "down"}, "row-major, in the solution format")


func test_play_respects_the_stock_and_the_cells() -> void:
	var level: LevelData = _corner_level()
	var win: Dictionary = SlackAnalyzer.play(level, _layout([[0, 1, 0, FACE_DOWN]]))
	assert_true(win["valid"] and win["won"], "the Adder on [1, 0] facing down wins")
	assert_true(float(win["fitness"]) >= 1.0, "a win has fitness 1 or more")
	var miss: Dictionary = SlackAnalyzer.play(level, _layout([[0, 2, 0, FACE_DOWN]]))
	assert_true(miss["valid"] and not miss["won"], "one cell further it does not")
	assert_true(float(miss["fitness"]) < 1.0 and float(miss["fitness"]) >= 0.0)
	assert_false(SlackAnalyzer.play(level, _layout([[0, 1, 0, FACE_DOWN], [0, 1, 1, FACE_DOWN]]))["valid"], "two Adders with one in stock")
	assert_false(SlackAnalyzer.play(level, _layout([[0, 0, 0, FACE_DOWN]]))["valid"], "an operator on the source")
	assert_eq(SlackAnalyzer.stored_layout(level, 0), _layout([[0, 1, 0, FACE_DOWN]]), "the stored arrangement as a layout")
	# A change before the second wave: the Adder turned away loses that wave.
	var changed: Dictionary = SlackAnalyzer.play(level, _layout([[0, 1, 0, FACE_DOWN]]), 1, _layout([[0, 1, 0, FACE_UP]]))
	assert_true(changed["valid"] and not changed["won"], "a layout changed on turn 2 is played as changed")


# ----------------------------------------------------------------------------
# (a) The stored solution
# ----------------------------------------------------------------------------

func test_solution_slack_measures_the_gauge() -> void:
	# Per wave: one particle emitted (+3) and collected (-2); a lone particle
	# through an Adder changes nothing. Chaos 50 -> 51 -> 52.
	var level: LevelData = _corner_level({"entropy": entropy_dict()})
	var slack: Dictionary = SlackAnalyzer.solution_slack(level)
	assert_true(slack["played"] and slack["won"], str(slack))
	assert_eq(slack["chaos"], [51.0, 52.0], "chaos at the end of every turn")
	assert_near(float(slack["to_min"]), 22.0, "52 is 22 above the zone minimum 30")
	assert_near(float(slack["to_max"]), 18.0, "and 18 below its maximum 70")
	assert_near(float(slack["to_overload"]), 43.0, "closest to overload (95): 52")
	assert_near(float(slack["to_stagnation"]), 46.0, "closest to stagnation (5): 51")
	assert_eq(slack["zones"], [{"delivered": 2, "required": 2, "need": 2}])
	assert_eq(int(slack["replans"]), 0)
	assert_eq(int(SlackAnalyzer.solution_slack(_detour_level())["replans"]), 2, "the detour solution changes the board on both later turns")
	assert_false(SlackAnalyzer.solution_slack(make_level())["played"], "a level without a solution is not played")


# ----------------------------------------------------------------------------
# (b) Static layouts
# ----------------------------------------------------------------------------

func test_a_small_level_is_searched_exactly() -> void:
	var level: LevelData = _corner_level()
	var found: Dictionary = SlackAnalyzer.search_static(level, 100, Time.get_ticks_msec() + 20000, _rng())
	# 7 free cells x 4 facings.
	assert_true(found["exact"], "28 layouts fit: all are played")
	assert_near(float(found["space"]), 28.0)
	assert_eq(int(found["sampled"]), 28)
	assert_eq(int(found["winners"]), 1, "exactly one layout wins")
	var examples: Array = found["examples"]
	assert_eq(examples.size(), 1)
	assert_eq(examples[0]["layout"], _layout([[0, 1, 0, FACE_DOWN]]))
	assert_near(float(examples[0]["from_stored"]), 0.0, "it is the stored arrangement")
	assert_eq(int(found["best"]), int(found["lowest"]))
	assert_true((found["stored_static"] as Dictionary)["won"], "the stored arrangement held all level wins here")


func test_the_space_size_counts_every_layout() -> void:
	var level: LevelData = _corner_level({"operators_available": {"adder": 1, "subtractor": 1}})
	var found: Dictionary = SlackAnalyzer.search_static(level, 1000, Time.get_ticks_msec() + 20000, _rng())
	# One operator: 7 cells x 4 facings x 2 types = 56. Two: 21 pairs of
	# cells x 16 facings x 2 ways to give them the two types = 672.
	assert_near(float(found["space"]), 728.0)
	assert_true(found["exact"])
	assert_eq(int(found["sampled"]), 728, "and that many are played")
	assert_true(int(found["winners"]) >= 1)


func test_a_large_space_is_sampled_and_the_search_finds_the_winner() -> void:
	# 7x7 with three operators in stock: about three million layouts.
	var level: LevelData = make_level({
		"operators_available": {"adder": 2, "subtractor": 1},
		"sources": [source([0, 0], "red", "right", [1, 1])],
		"collection_zones": [collector([3, 6], ["red"], 2)],
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 0], "dir": "down"}]}],
	})
	var found: Dictionary = SlackAnalyzer.search_static(level, 300, Time.get_ticks_msec() + 30000, _rng())
	assert_false(found["exact"], "sampled, not enumerated")
	assert_true(float(found["space"]) > 1.0e6)
	assert_true(int(found["sampled"]) > 0 and int(found["sampled"]) <= 300, "at most `samples` layouts are sampled (%d)" % int(found["sampled"]))
	assert_true(int(found["winners"]) > 0, "an operator on the path, facing the collector, is found")
	assert_true(int(found["near"]) > 0 and int(found["near"]) <= 75, "a quarter as many layouts near the stored arrangement (%d)" % int(found["near"]))
	assert_eq(int(found["sampled_wins"]) + int(found["climbed_wins"]) + int(found["near_wins"]), int(found["winners"]), "the three parts add up")
	var examples: Array = found["examples"]
	for example: Dictionary in examples:
		var layout: PackedInt32Array = example["layout"]
		assert_true(SlackAnalyzer.play(level, layout)["won"], "every printed example really wins")
	# The same seed gives the same search.
	var again: Dictionary = SlackAnalyzer.search_static(level, 300, Time.get_ticks_msec() + 30000, _rng())
	assert_eq(int(again["winners"]), int(found["winners"]), "deterministic for a seed")
	assert_eq(int(again["sampled"]), int(found["sampled"]))


# ----------------------------------------------------------------------------
# (c) One move, and the whole report
# ----------------------------------------------------------------------------

func test_one_move_is_searched_when_no_static_layout_wins() -> void:
	var level: LevelData = _detour_level()
	var report: Dictionary = SlackAnalyzer.analyze(level, {"samples": 400, "seconds": 30, "seed": 3})
	assert_true(report["valid"])
	var found: Dictionary = report["static"]
	assert_true(found["exact"], "184 layouts: all played")
	assert_eq(int(found["winners"]), 0, "no layout that is never touched wins")
	var moved: Dictionary = report["one_move"]
	assert_false(moved.is_empty(), "so the one-move search runs")
	assert_true(int(moved["winners"]) > 0, "and one action before a later wave wins (%d lines played)" % int(moved["tried"]))
	# Every printed line is a real solution: play it as one.
	var examples: Array = moved["examples"]
	assert_true(examples.size() >= 1)
	for example: Dictionary in examples:
		var layout: PackedInt32Array = example["layout"]
		var session: GameSession = GameSession.create(level)
		assert_true(session.apply_actions(SlackAnalyzer.layout_actions(layout)), session.last_action_error)
		while not session.is_finished:
			if session.turn_index == int(example["turn"]):
				assert_true(session.apply_actions([example["action"]]), session.last_action_error)
			session.resolve_pulse()
		assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "the line wins when played through the session")
		assert_eq(session.score, int(example["score"]), "with the score the search reported")
	assert_true(int(report["best_known"]) >= int((report["solution"] as Dictionary)["score"]), "best known is at least the stored score")
	# The text report and the table line mention the findings.
	var text: String = "\n".join(SlackAnalyzer.report_lines(report))
	assert_true(text.contains("NO static layout wins"), text)
	assert_true(text.contains("one move") and text.contains("\"op\":\"place\""), text)
	assert_true(text.contains("F4 stars"), text)
	assert_true(SlackAnalyzer.table_line(report).contains("NONE"), SlackAnalyzer.table_line(report))


func test_the_report_flags_a_tight_zone() -> void:
	# Ends at 52: with a zone of 30-55 that is only 3 below the maximum.
	var tight: LevelData = _corner_level({"entropy": entropy_dict({"equilibrium_max": 55})})
	var report: Dictionary = SlackAnalyzer.analyze(tight, {"search": false})
	var text: String = "\n".join(SlackAnalyzer.report_lines(report))
	assert_true(text.contains("3 below its maximum") and text.contains("TOO TIGHT"), text)
	assert_true(SlackAnalyzer.table_line(report).contains("!!"), SlackAnalyzer.table_line(report))
	assert_true((report["static"] as Dictionary).is_empty(), "search: false measures the solution only")
	var roomy: Dictionary = SlackAnalyzer.analyze(_corner_level({"entropy": entropy_dict()}), {"search": false})
	var roomy_text: String = "\n".join(SlackAnalyzer.report_lines(roomy))
	assert_false(roomy_text.contains("TOO TIGHT") or roomy_text.contains("TOO CLOSE"), roomy_text)
