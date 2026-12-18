extends "res://tests/test_base.gd"
## tests/level_verifier.gd, escalation part (spec 15.12): demand per round,
## the "strictly more demanding" rule, static play of the round-1
## arrangement, re-planned rounds, and the exact messages a level designer gets.

const LevelVerifier := preload("res://tests/level_verifier.gd")


## Two rounds, one Adder. Round 1: red along row 3, turned down at [3, 3] into
## the collector at [3, 6]. Round 2: a second red source wakes on row 1, so the
## Adder must MOVE to [3, 1] (and nothing must stand on [3, 3]).
## Solution: 110 + 110 = 220. The round-1 arrangement kept loses round 2.
func _replan_level(overrides: Dictionary = {}) -> Dictionary:
	var data: Dictionary = level_dict({
		"intro": "Intro",
		"hint": "Hint",
		"operators_available": {"adder": 1},
		"sources": [source([0, 3], "red", "right", [1, 0]), source([0, 1], "red", "right", [0, 1])],
		"collection_zones": [collector([3, 6], ["red"], 2)],
		"stars": {"1_star": 0, "2_star": 150, "3_star": 220},
		"solution": [
			{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]},
			{"turn": 1, "actions": [{"op": "move", "from": [3, 3], "to": [3, 1]}]},
		],
	})
	for key: Variant in overrides:
		data[key] = overrides[key]
	return data


## The same row-3 particle on both rounds: the round-1 Adder wins everything
## (110 + 110 = 220) and round 2 asks nothing new.
func _static_level(overrides: Dictionary = {}) -> Dictionary:
	var data: Dictionary = _replan_level({
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"stars": {"1_star": 0, "2_star": 150, "3_star": 200},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]}],
	})
	for key: Variant in overrides:
		data[key] = overrides[key]
	return data


func _verify(data: Dictionary, expected_number: int = 1) -> Dictionary:
	var level: LevelData = LevelData.from_dict(data)
	if not level.is_valid():
		fail("test level is invalid: %s" % str(level.errors))
	return LevelVerifier.verify_level(level, expected_number)


func _demand(particles: int, density: int, sources: int, colours: int, surge: float = -1.0, per_source: Array = []) -> Dictionary:
	return {
		"round": 1, "particles": particles, "density": density, "sources": sources, "colours": colours,
		"surge": surge, "new_sources": [], "new_colours": [], "per_source": per_source,
	}


# ----------------------------------------------------------------------------
# Demand per round
# ----------------------------------------------------------------------------

func test_round_demand_reads_the_waves() -> void:
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [1, 2, 0]), source([3, 0], "blue", "down", [0, 1, 2], 3)],
		"collection_zones": [collector([6, 3], ["red"]), collector([3, 6], ["blue"])],
	})
	var first: Dictionary = LevelVerifier.round_demand(level, 0)
	assert_eq(first["round"], 1)
	assert_eq([first["particles"], first["density"], first["sources"], first["colours"]], [1, 1, 1, 1])
	var second: Dictionary = LevelVerifier.round_demand(level, 1)
	assert_eq([second["particles"], second["density"], second["sources"], second["colours"]], [3, 5, 2, 2])
	assert_eq(second["per_source"], [2, 1])
	var third: Dictionary = LevelVerifier.round_demand(level, 2)
	assert_eq([third["particles"], third["density"], third["sources"], third["colours"]], [2, 6, 1, 1])
	assert_eq(third["source_list"], [1])
	assert_eq(third["colour_list"], [BLUE])


func test_demand_profile_marks_what_is_new() -> void:
	var level: LevelData = make_level({
		"sources": [
			source([0, 3], "red", "right", [1, 1, 1, 1]),
			source([3, 0], "blue", "down", [0, 1, 1, 1]),
			source([0, 5], "red", "right", [0, 0, 1, 1]),
		],
		"collection_zones": [collector([6, 3], ["any"])],
	})
	var profile: Array[Dictionary] = LevelVerifier.demand_profile(level)
	assert_eq(profile.size(), 4)
	assert_eq(profile[0]["verdict"], LevelVerifier.VERDICT_FIRST)
	assert_eq(profile[0]["new_sources"], [], "round 1 is the baseline")
	assert_eq(profile[1]["verdict"], LevelVerifier.VERDICT_NEW)
	assert_eq(profile[1]["new_sources"], [1])
	assert_eq(profile[1]["new_colours"], [BLUE])
	assert_eq(profile[2]["verdict"], LevelVerifier.VERDICT_NEW, "a source that wakes later is new even in an old colour")
	assert_eq(profile[2]["new_sources"], [2])
	assert_eq(profile[2]["new_colours"], [])
	assert_eq(profile[3]["verdict"], LevelVerifier.VERDICT_FLAT)
	assert_eq(profile[3]["surge"], -1.0, "no results: chaos unknown")
	assert_eq(LevelVerifier.round_text(profile[1]), "r2 2/2/2/2 new: blue, source 1")
	assert_eq(LevelVerifier.round_text(profile[2]), "r3 3/3/3/2 new: source 2")
	assert_eq(LevelVerifier.round_text(profile[3]), "r4 3/3/3/2 FLAT")
	assert_eq(LevelVerifier.round_text(profile[0]), "r1 1/1/1/1")


func test_pulse_chaos_is_the_chaos_right_after_the_pulse() -> void:
	var session: GameSession = make_session({
		"number": 7,
		"sources": [source([0, 3], "red", "right", [2])],
		"entropy": entropy_dict({"start": 50}),
	})
	var result: TurnResult = session.resolve_pulse()
	assert_eq(LevelVerifier.pulse_chaos(result), 56.0, "50 + 2 particles x 3")
	var calm: GameSession = make_session()
	assert_eq(LevelVerifier.pulse_chaos(calm.resolve_pulse()), -1.0, "no gauge")
	assert_eq(LevelVerifier.pulse_chaos(null), -1.0)


# ----------------------------------------------------------------------------
# The "strictly more demanding" rule
# ----------------------------------------------------------------------------

func test_more_needs_nothing_lower_and_something_higher() -> void:
	var base: Dictionary = _demand(4, 4, 2, 1)
	assert_eq(LevelVerifier.escalation_verdict(base, _demand(5, 5, 2, 1)), LevelVerifier.VERDICT_MORE)
	assert_eq(LevelVerifier.escalation_verdict(base, _demand(4, 6, 2, 1)), LevelVerifier.VERDICT_MORE, "denser")
	assert_eq(LevelVerifier.escalation_verdict(base, _demand(4, 4, 2, 2)), LevelVerifier.VERDICT_MORE, "more colours")
	assert_eq(LevelVerifier.escalation_verdict(base, _demand(9, 9, 1, 1)), LevelVerifier.VERDICT_FLAT, "bigger but fewer sources")
	assert_eq(LevelVerifier.escalation_verdict(base, _demand(3, 8, 2, 1)), LevelVerifier.VERDICT_FLAT, "denser but fewer particles")
	assert_eq(LevelVerifier.escalation_verdict(base, _demand(4, 4, 2, 1)), LevelVerifier.VERDICT_FLAT, "the same")


func test_new_source_or_colour_always_escalates() -> void:
	var current: Dictionary = _demand(1, 1, 1, 1)
	current["new_sources"] = [3]
	assert_eq(LevelVerifier.escalation_verdict(_demand(6, 6, 2, 2), current), LevelVerifier.VERDICT_NEW)
	var coloured: Dictionary = _demand(1, 1, 1, 1)
	coloured["new_colours"] = [GREEN]
	assert_eq(LevelVerifier.escalation_verdict(_demand(6, 6, 2, 2), coloured), LevelVerifier.VERDICT_NEW)


func test_shifted_wave_escalates() -> void:
	var before: Dictionary = _demand(7, 7, 3, 2, -1.0, [4, 2, 1])
	assert_eq(LevelVerifier.escalation_verdict(before, _demand(7, 7, 3, 2, -1.0, [4, 1, 2])), LevelVerifier.VERDICT_SHIFTED)
	assert_eq(LevelVerifier.escalation_verdict(before, _demand(7, 7, 3, 2, -1.0, [4, 2, 1])), LevelVerifier.VERDICT_FLAT)


func test_tighter_chaos_budget_escalates_only_an_equal_wave() -> void:
	assert_eq(LevelVerifier.escalation_verdict(_demand(4, 4, 2, 1, 60.0), _demand(4, 4, 2, 1, 66.0)), LevelVerifier.VERDICT_TIGHTER)
	assert_eq(LevelVerifier.escalation_verdict(_demand(4, 4, 2, 1, 60.0), _demand(4, 4, 2, 1, 60.0)), LevelVerifier.VERDICT_FLAT)
	assert_eq(LevelVerifier.escalation_verdict(_demand(4, 4, 2, 1, 60.0), _demand(4, 4, 2, 1, 50.0)), LevelVerifier.VERDICT_FLAT)
	assert_eq(LevelVerifier.escalation_verdict(_demand(4, 4, 2, 1, -1.0), _demand(4, 4, 2, 1, 66.0)), LevelVerifier.VERDICT_FLAT, "unknown chaos")
	assert_eq(LevelVerifier.escalation_verdict(_demand(4, 4, 2, 1, 60.0), _demand(3, 3, 2, 1, 90.0)), LevelVerifier.VERDICT_FLAT, "a smaller wave is never tighter")
	var tighter: Dictionary = _demand(4, 4, 2, 1, 66.0)
	tighter["round"] = 2
	tighter["verdict"] = LevelVerifier.VERDICT_TIGHTER
	assert_eq(LevelVerifier.round_text(tighter), "r2 4/4/2/1/66 tighter")


func test_count_replans() -> void:
	var a: Array = [[ADDER, 3, 3, 0, 1]]
	var b: Array = [[ADDER, 3, 1, 0, 1]]
	assert_eq(LevelVerifier.count_replans([]), 0)
	assert_eq(LevelVerifier.count_replans([a]), 0)
	assert_eq(LevelVerifier.count_replans([a, a.duplicate(true), b, b, a]), 2)
	assert_eq(LevelVerifier.count_replans([[], a]), 1)


# ----------------------------------------------------------------------------
# verify_level(): static play and the report
# ----------------------------------------------------------------------------

func test_level_that_needs_a_replan_passes_clean() -> void:
	var report: Dictionary = _verify(_replan_level())
	assert_eq(report["problems"], PackedStringArray())
	assert_eq(report["warnings"], PackedStringArray())
	assert_eq(report["score"], 220)
	assert_eq(report["static_outcome"], &"incomplete")
	assert_eq(report["static_score"], 110)
	assert_eq(report["static_stars"], 0)
	assert_eq(report["replans"], 1)
	assert_eq(report["replan_rounds"], 1)
	assert_eq(report["flat_rounds"], 0)
	var demand: Array = report["demand"]
	assert_eq(demand.size(), 2)
	var lines: PackedStringArray = LevelVerifier.report_lines(report)
	assert_eq(report["idle_rounds"], [])
	assert_eq(lines.size(), 6)
	assert_eq(lines[3], "    demand per round (particles/density/sources/colours[/chaos after pulse]): r1 1/1/1/1 | r2 1/1/1/1 new: source 1")
	assert_eq(lines[4], "    static play (round-1 arrangement kept): incomplete, score 110, 0 stars   re-planned rounds: 1 of 1")
	assert_eq(lines[5], "    every wave asks for a move: yes")
	assert_eq(LevelVerifier.escalation_summary_line("level 01", report),
		"level 01  rounds 2  flat 0  re-planned 1/1  idle 0  static: incomplete 0 stars (110)  ok")


func test_static_three_stars_fails_and_flat_round_warns() -> void:
	var report: Dictionary = _verify(_static_level())
	assert_eq(report["problems"], PackedStringArray([
		"round 2 asks for no move: holding the round-1 arrangement for it (every other round as the solution) still reaches 3 stars; change its wave so the board must change (spec 15.12)",
		"the round-1 arrangement left in place for all 2 rounds reaches 3 stars (score 220, 3-star 200); later rounds must ask for a re-plan (spec 15.12), or set \"allow_static\": true (level 1 only)",
	]))
	assert_eq(report["warnings"], PackedStringArray([
		"round 2 asks no more than round 1 (1/1/1/1 -> 1/1/1/1); give it a bigger or differently shaped wave, a source that wakes later, a new colour or a tighter chaos budget (spec 15.12)",
	]))
	assert_eq(report["static_stars"], 3)
	assert_eq(report["replans"], 0)
	assert_eq(report["flat_rounds"], 1)
	assert_eq(report["idle_rounds"], [2])
	assert_any_contains(LevelVerifier.report_lines(report), "r1 1/1/1/1 | r2 1/1/1/1 FLAT")
	assert_any_contains(LevelVerifier.report_lines(report), "every wave asks for a move: no, idle r2")
	assert_eq(LevelVerifier.escalation_summary_line("level 01", report),
		"level 01  rounds 2  flat 1  re-planned 0/1  idle 1  static: win 3 stars (220)  STATIC 3 STARS, IDLE ROUNDS, flat rounds")


## "allow_static" (level 1 only since 2026-12-02) excuses the static-play
## check, never an idle round: a two-round level whose round 2 asks for no
## move fails on level 1 too.
func test_allow_static_opts_out_on_level_one_only() -> void:
	var report: Dictionary = _verify(_static_level({"allow_static": true}))
	var problems: PackedStringArray = report["problems"]
	assert_eq(problems.size(), 1, "only the idle round: %s" % str(problems))
	assert_any_contains(problems, "round 2 asks for no move")
	for warning: String in report["warnings"]:
		assert_false(warning.contains("level 1 only"), warning)

	var later: Dictionary = _verify(_static_level({"allow_static": true, "number": 2}), 2)
	assert_any_contains(later["warnings"], "\"allow_static\" is meant for level 1 only (spec 15.12)")
	for problem: String in later["problems"]:
		assert_false(problem.contains("left in place for all"), "allow_static still excuses static play: %s" % problem)


func test_allow_static_that_is_not_needed_warns() -> void:
	var report: Dictionary = _verify(_replan_level({"allow_static": true}))
	assert_eq(report["problems"], PackedStringArray())
	assert_eq(report["warnings"], PackedStringArray([
		"\"allow_static\" is set but the round-1 arrangement left in place does not reach 3 stars (incomplete, score 110); remove it",
	]))


func test_static_win_below_three_stars_and_a_later_arrangement_warn() -> void:
	# Round 2 adds a row-1 source and the Observer needs exactly 3. Kept, the
	# round-1 Adder loses the row-1 particle and falls short (incomplete, 120),
	# so the first warning does not apply (an exact Observer cannot be won by
	# surplus). Holding the round-2 arrangement (both Adders) from round 1
	# delivers exactly 3 and scores 230.
	var report: Dictionary = _verify(_replan_level({
		"operators_available": {"adder": 2},
		"sources": [source([0, 3], "red", "right", [1, 1]), source([0, 1], "red", "right", [0, 1])],
		"collection_zones": [collector([3, 6], ["red"], 3)],
		"stars": {"1_star": 0, "2_star": 150, "3_star": 230},
		"solution": [
			{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]},
			{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [3, 1], "dir": "down"}]},
		],
	}))
	assert_eq(report["problems"], PackedStringArray())
	assert_eq(report["score"], 230)
	assert_eq(report["static_outcome"], &"incomplete")
	assert_eq(report["static_score"], 120)
	assert_eq(report["static_stars"], 0)
	assert_eq(report["warnings"], PackedStringArray([
		"the round-2 arrangement of the solution, held from round 1 for every round, also reaches 3 stars (score 230); later rounds should defeat any single arrangement",
	]))


func test_static_exact_win_below_three_stars_warns() -> void:
	# Under the exact rule the kept round-1 layout still wins when it delivers
	# exactly the required 2 (two waves of 1). The solution drops a spare Kin in
	# round 2, so it keeps one more operator unused (+50): 270 against the
	# static 220 (2 stars), and the static win warns.
	var report: Dictionary = _verify(_static_level({
		"operators_available": {"adder": 2},
		"stars": {"1_star": 0, "2_star": 150, "3_star": 270},
		"solution": [
			{"turn": 0, "actions": [
				{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"},
				{"op": "place", "type": "adder", "pos": [5, 5], "dir": "down"},
			]},
			{"turn": 1, "actions": [{"op": "remove", "pos": [5, 5]}]},
		],
	}))
	assert_eq(report["problems"], PackedStringArray())
	assert_eq(report["outcome"], &"win")
	assert_eq(report["score"], 270)
	assert_eq(report["static_outcome"], &"win")
	assert_eq(report["static_score"], 220)
	assert_eq(report["static_stars"], 2)
	assert_any_contains(report["warnings"], "the round-1 arrangement left in place still wins (2 stars, score 220); a later round should defeat it (spec 15.12)")


func test_play_static_reports_an_impossible_arrangement() -> void:
	var level: LevelData = LevelData.from_dict(_replan_level())
	var run: Dictionary = LevelVerifier.play_static(level, [[ADDER, 3, 3, 0, 1], [ADDER, 3, 1, 0, 1]])
	assert_eq(run["problems"], PackedStringArray(["static play: cannot place adder at [3, 1]: no Kin left in stock"]))
	var arrangements: Array = run["arrangements"]
	assert_eq(arrangements.size(), 2)
	assert_eq(arrangements[0], [[ADDER, 3, 3, 0, 1]])
	assert_eq(arrangements[1], arrangements[0], "nothing changes after round 1")


# ----------------------------------------------------------------------------
# Every wave asks for a move (spec 15.12, amended 2026-12-02)
# ----------------------------------------------------------------------------

## play_schedule() sets the board before each round: the solution's own
## arrangements give the solution's result, and an arrangement the stock
## cannot hold is a problem.
func test_play_schedule_follows_the_given_boards() -> void:
	var level: LevelData = LevelData.from_dict(_replan_level())
	var run: Dictionary = LevelVerifier.play(level, true)
	var again: Dictionary = LevelVerifier.play_schedule(level, run["arrangements"])
	assert_eq(again["problems"], PackedStringArray())
	assert_eq(again["score"], run["score"])
	assert_eq(again["stars"], run["stars"])
	assert_eq(again["arrangements"], run["arrangements"])
	var held: Dictionary = LevelVerifier.play_schedule(level, [[[ADDER, 3, 3, 0, 1]], [[ADDER, 3, 3, 0, 1]]])
	assert_eq(held["score"], 110, "round 2 lost with the round-1 board")
	var too_many: Dictionary = LevelVerifier.play_schedule(level, [[[ADDER, 3, 3, 0, 1], [ADDER, 3, 1, 0, 1]]])
	assert_eq(too_many["problems"], PackedStringArray(["scheduled play round 1: cannot place adder at [3, 1]: no Kin left in stock"]))


## A round whose move the 3_star line does not need is idle too, even when
## the solution makes it: round 2 adds a second Adder off every stream (220,
## no stock left), and holding the round-1 board keeps it in stock (220 + 50).
func test_a_move_that_is_not_needed_is_idle() -> void:
	var report: Dictionary = _verify(_static_level({
		"operators_available": {"adder": 2},
		"solution": [
			{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]},
			{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [0, 6], "dir": "right"}]},
		],
	}))
	assert_eq(report["replans"], 1, "the solution does change the board")
	assert_eq(report["idle_rounds"], [2])
	assert_any_contains(report["problems"], "round 2 asks for no move")


## Only the one skipped round holds the old board: a later round that needs
## its own move is not idle because an earlier one is.
func test_idle_rounds_skip_one_round_at_a_time() -> void:
	var level: LevelData = LevelData.from_dict(_replan_level())
	var run: Dictionary = LevelVerifier.play(level, true)
	assert_eq(LevelVerifier.idle_rounds(level, run["arrangements"]), [] as Array[int])
	assert_eq(LevelVerifier.idle_rounds(level, [[[ADDER, 3, 3, 0, 1]]]), [] as Array[int], "one round: nothing to skip")
