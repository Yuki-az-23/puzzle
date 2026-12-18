extends RefCounted
## The checks behind tests/verify_levels.gd, as plain functions so they can be
## unit-tested and reused (tests/unit/test_level_verifier.gd).
##
##     const LevelVerifier := preload("res://tests/level_verifier.gd")
##     var report: Dictionary = LevelVerifier.verify_file(path, 7)
##     for line: String in LevelVerifier.report_lines(report): print(line)
##
## A level PASSES when report["problems"] is empty. The checks:
##   1. the file validates with zero errors and says the expected level number;
##   2. playing the stored "solution" wins the level, and every solution action
##      can be applied (legal cell, operator in stock, level not over yet);
##   3. the solution's score reaches the level's 3_star threshold (not on a
##      level that stars by pieces: its stars follow the pieces, and the
##      stored line's own count is the best, so it always earns 3);
##   4. playing with NO operators at all does not win
##      (unless the level sets "allow_trivial": true);
##   5. every demo of the level's "tutorial" plays through the real simulation
##      exactly as written: each shown action can be applied and each cue
##      happens (tutorial_problems());
##   6. ESCALATION (spec 15.12): keeping the stored solution's round-1
##      arrangement unchanged for every round (static play, play_static())
##      must NOT reach 3 stars, unless the level sets "allow_static": true
##      (level 1 only). Skipped on a one-wave level ("turns": 1; first-world
##      design Part B): there the round-1 arrangement IS the solution, so
##      "allow_static" changes nothing and draws no warning either way
##      (report["static_skipped"]);
##   7. PAR (spec 15.38, never a failure): a score level that shows the par
##      chip (from level 14) has its 3_star above the solution's score - 50
##      (par_star_warning()). A warning on every level that shows par
##      (14-64; owner, 2026-12-01: stars fit par everywhere, so a full run
##      prints none). Not on a level that stars by pieces: there the stars
##      are the par itself, and check 10 holds its best true instead;
##   9. EXACT DEMOS (2026-12-17, first world): a tutorial demo that ends with
##      any Observer holding more than its "required" fails
##      (demo_over_problems()); a demo shows what an Observer asks, exactly.
##   8. EVERY WAVE ASKS FOR A MOVE (spec 15.12, amended 2026-12-02): for each
##      round after the first, holding the round before's arrangement for it
##      (every other round as the solution) must NOT reach 3 stars
##      (idle_rounds(); no exception, "allow_static" does not excuse it).
##  10. FEWEST PIECES (first-world design Part G): on a level with
##      "stars_by": "pieces", no layout with fewer pieces than the stored
##      solution's best (ParCount.of_solution()) wins, proven by an exhaustive
##      search (tests/piece_prover.gd, PieceProver.DEADLINE_MS = 60 s per
##      level). A winner found, a time-out, more than one wave or no stored
##      solution (its best would be 0) fails the level (pieces_problems());
##      the report line is "fewest pieces: best N proven (...)".
##  11. SHARED KINS (first world, Task 6.2): on a level with "stars_by":
##      "pieces", no Kin of the stored solution's run is reached by the
##      streams of two or more Emitters (shared_kin_cells() is empty;
##      report["shared_kins"]). Sharing one Kin is the lesson of level 19
##      ("Together"); a board before it keeps sharing from being shorter, and
##      its stored line never shares.
## Things that look wrong but do not fail the level are in report["warnings"].
## Plain information is in report["notes"] ("note: ..."; never a failure, never
## a warning, no exit code): a waiting collector (spec 15.29) that never holds
## a waiting mark in the solution's run (waiting_notes()), because the rule is
## pressure on a player who leaves it out, not on the stored line. A waiting
## collector's need is printed as base + marks ("got 1 of 4+2 density
## (2 waiting marks)", "zone 1 1/4+2").
##
## ESCALATION MEASUREMENT (all by simulation; report keys in verify_level()):
##   demand per round   round_demand(): particles and density emitted, sources
##                      and colours that emit, plus (entropy levels) the chaos
##                      right after the pulse in the stored solution's run.
##   strictly more      escalation_verdict(): round r asks strictly more than
##   demanding          round r-1 when it is
##                        NEW      a source or a colour emits for the first
##                                 time in the level, or
##                        MORE     none of particles, density, sources and
##                                 colours is lower and at least one is
##                                 higher, or
##                        SHIFTED  those four are equal but some source emits
##                                 more than before (a differently shaped
##                                 wave), or
##                        TIGHTER  those four and the shape are equal, and the
##                                 chaos after the pulse is higher (less
##                                 headroom before Overload).
##                      Otherwise it is FLAT, which is a WARNING.
##   static play        the round-1 arrangement held for all rounds: outcome,
##                      score, stars. 3 stars = FAILURE (unless allow_static);
##                      a static win below 3 stars = warning. Every other
##                      arrangement the solution uses is also held from
##                      round 1; one that reaches 3 stars = warning. Not
##                      measured on a one-wave level ("skipped (one wave)").
##   re-planned rounds  rounds of the stored solution whose arrangement differs
##                      from the round before (count_replans()).
##   idle rounds        rounds whose move can be skipped at 3 stars
##                      (idle_rounds(), play_schedule()); any = FAILURE.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const PieceProver := preload("res://tests/piece_prover.gd")

## Spec 15.6 (renumbered by spec 15.40 and the first world design, Part A,
## 64 levels): levels 1-34 have "entropy": null (Hum and Clean Cut 32-34);
## the gauge starts at 35 (Pressure).
const LAST_LEVEL_WITHOUT_ENTROPY: int = 34
## Spec 15.12: "allow_static" is meant for level 1 only (amended 2026-12-02:
## levels 2 and 3, now 11 and 12, ask for a move in every wave too). It excuses only the
## static-play check: idle_rounds() has no exception.
const LAST_LEVEL_ALLOWED_STATIC: int = 1

## escalation_verdict() results.
const VERDICT_FIRST: StringName = &"first"
const VERDICT_NEW: StringName = &"new"
const VERDICT_MORE: StringName = &"more"
const VERDICT_SHIFTED: StringName = &"shifted"
const VERDICT_TIGHTER: StringName = &"tighter"
const VERDICT_FLAT: StringName = &"flat"
## PAR (spec 15.38): a level with the par chip keeps 3_star above the
## solution's score minus this.
const PAR_STAR_MARGIN: int = 50
## Chaos differences smaller than this count as equal.
const CHAOS_EPSILON: float = 0.001


## Loads `path` and runs every check. `expected_number` is the level number the
## file name stands for (0 = do not check it). See verify_level() for the result.
static func verify_file(path: String, expected_number: int = 0) -> Dictionary:
	return verify_level(LevelData.load_from_file(path), expected_number)


## Levels whose stored solution may only place facing right.
const RIGHT_ONLY_LAST: int = 13


## The tap cycle (first-world design Part B): the first levels place facing
## right only; a facing other than right is taught by the tap cycle later
## (levels 1-13 since the first world's renumbering, Part A: level 14, the
## old 5 "Turn", now "On the Clock", the countdown step, keeps that board and
## its stored solution places facing down; the design's "levels 1-14 place facing right" is the rule for their
## tutorial DEMOS, which tests/unit/test_tutorial.gd holds). Run by
## verify_levels.gd on the shipped files, not by
## verify_level(), whose test fixtures place facing down at level number 1.
## Problems for a level up to RIGHT_ONLY_LAST whose solution places an
## operator facing anything but right.
static func right_only_problems(level: LevelData) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if level.number < 1 or level.number > RIGHT_ONLY_LAST:
		return out
	for turn: int in level.turns:
		for entry: Variant in level.solution_actions(turn):
			var action: Dictionary = entry
			if str(action.get("op", "")) == "place" and str(action.get("dir", "right")) != "right":
				out.append("turn %d: places %s facing %s; levels 1-%d place facing right only (tap cycle)" % [
					turn, str(action.get("type")), str(action.get("dir")), RIGHT_ONLY_LAST])
	return out


## Runs every check on a loaded level. Returns
## {name: String, number: int, problems: PackedStringArray,
##  warnings: PackedStringArray, notes: PackedStringArray (information only),
##  played: bool (the solution was run),
##  outcome: StringName, score: int, stars: int, star_2: int, star_3: int,
##  turn_scores: Array[int], chaos: String, used: String,
##  trivial_outcome: StringName, trivial_score: int,
##  and the escalation measurement (filled in when played is true):
##  demand: Array[Dictionary] (demand_profile(), with "verdict" per round),
##  flat_rounds: int, static_outcome: StringName, static_score: int,
##  static_stars: int, static_skipped: bool (a one-wave level: no static
##  play, the static keys stay empty), replans: int (re-planned rounds of the
##  solution), replan_rounds: int (rounds after the first that the solution
##  played), idle_rounds: Array[int] (1-based rounds that ask for no move),
##  proof: Dictionary (PieceProver.prove_minimum() on a level that stars by
##  pieces and has a stored solution; empty otherwise),
##  shared_kins: Array[Vector2i] (shared_kin_cells() on a level that stars by
##  pieces; empty otherwise)}.
static func verify_level(level: LevelData, expected_number: int = 0) -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()
	var notes: PackedStringArray = PackedStringArray()
	var report: Dictionary = {
		"name": "?", "number": 0, "problems": problems, "warnings": warnings, "notes": notes, "played": false,
		"outcome": &"", "score": 0, "stars": 0, "star_2": 0, "star_3": 0,
		"turn_scores": [], "chaos": "-", "used": "", "trivial_outcome": &"", "trivial_score": 0,
		"demand": [], "flat_rounds": 0, "static_outcome": &"", "static_score": 0, "static_stars": 0,
		"static_skipped": false, "replans": 0, "replan_rounds": 0, "idle_rounds": [], "proof": {},
		"shared_kins": [] as Array[Vector2i],
	}
	if level == null:
		problems.append("validation: no level")
		return report

	# 1. Validation.
	for warning: String in level.warnings:
		warnings.append(warning)
	if not level.name.is_empty():
		report["name"] = level.name
	report["number"] = level.number
	if not level.is_valid():
		for error: String in level.errors:
			problems.append("validation: %s" % error)
		return report
	if expected_number > 0 and level.number != expected_number:
		problems.append("validation: the file is level_%02d.json but \"number\" is %d" % [expected_number, level.number])
	report["star_2"] = level.star_2
	report["star_3"] = level.star_3

	if level.entropy_enabled and level.number <= LAST_LEVEL_WITHOUT_ENTROPY:
		warnings.append("levels 1-%d should have \"entropy\": null (spec 15.6), but this level has an entropy gauge" % LAST_LEVEL_WITHOUT_ENTROPY)
	elif not level.entropy_enabled and level.number > LAST_LEVEL_WITHOUT_ENTROPY:
		warnings.append("levels after %d should have an entropy gauge (spec 15.6), but \"entropy\" is null" % LAST_LEVEL_WITHOUT_ENTROPY)
	if level.intro.strip_edges().is_empty():
		warnings.append("\"intro\" is empty")
	if level.hint.strip_edges().is_empty():
		warnings.append("\"hint\" is empty")

	# 4. No operators at all must not win.
	var trivial: Dictionary = play(level, false)
	var trivial_outcome: StringName = trivial["outcome"]
	var trivial_score: int = trivial["score"]
	report["trivial_outcome"] = trivial_outcome
	report["trivial_score"] = trivial_score
	if trivial_outcome == GameTypes.OUTCOME_WIN and not level.allow_trivial:
		problems.append("the level is won without placing any operator (score %d); add \"allow_trivial\": true if that is intended" % trivial_score)

	# 2. The stored solution must win.
	if not level.has_solution:
		if level.stars_by_pieces:
			# Its best (ParCount.of_solution()) would be 0: check 10 cannot run.
			problems.append("no \"solution\" in the level file; a level with \"stars_by\": \"pieces\" needs one: its best count is the solution's, and without it the best is 0, so no win with a piece on the board gets 3 stars")
		else:
			problems.append("no \"solution\" in the level file")
		return report
	var run: Dictionary = play(level, true)
	var run_outcome: StringName = run["outcome"]
	var run_score: int = run["score"]
	report["played"] = true
	report["outcome"] = run_outcome
	report["score"] = run_score
	report["stars"] = run["stars"]
	report["turn_scores"] = run["turn_scores"]
	report["chaos"] = run["chaos"]
	report["used"] = run["used"]
	var run_problems: PackedStringArray = run["problems"]
	for problem: String in run_problems:
		problems.append(problem)
	var run_warnings: PackedStringArray = run["warnings"]
	for warning: String in run_warnings:
		warnings.append(warning)

	for note: String in waiting_notes(level, run["results"]):
		notes.append(note)

	if run_outcome != GameTypes.OUTCOME_WIN:
		problems.append("the solution does not win: outcome is '%s'%s" % [run_outcome, str(run["why"])])
	# 3. ... with a 3-star score. Not on a level that stars by pieces: its
	# stars follow the pieces on the board, not the score (a "stars" block kept
	# there is never read for stars), and the stored line's own count is the
	# best (ParCount.of_solution()), so a winning solution always earns 3.
	elif not level.stars_by_pieces and run_score < level.star_3:
		problems.append("the solution scores %d, below the 3_star threshold %d (per-turn scores %s)" % [
			run_score, level.star_3, str(run["turn_scores"]),
		])

	# 7. Par (spec 15.38): a level that shows the par chip keeps its 3_star
	# above the solution's score - 50; a warning on every level with par.
	var par_warning: String = par_star_warning(level, run_score)
	if not par_warning.is_empty():
		warnings.append(par_warning)

	# 6. Escalation (spec 15.12).
	_check_escalation(level, run, report)

	# 9. Tutorial demos deliver exactly what their Observers ask.
	for problem: String in demo_over_problems(level):
		problems.append(problem)

	# 10. Fewest pieces: nothing with fewer pieces than the stored line wins.
	if level.stars_by_pieces:
		var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
		report["proof"] = proof
		for problem: String in pieces_problems(proof):
			problems.append(problem)
		# 11. Shared Kins: each Kin of the stored line serves one stream.
		var shared: Array[Vector2i] = shared_kin_cells(level)
		report["shared_kins"] = shared
		for cell: Vector2i in shared:
			problems.append("shared Kins: the stored solution's Kin at %s is reached by the streams of more than one Emitter; a level that stars by pieces keeps each Kin to one stream, so its best never asks for a shared Kin (first world, Task 6.2)" % _pos(cell))
	return report


## SHARED KINS: the cells (sorted by row, then column) where one operator of
## the stored solution's run is reached by particles that came from two or
## more Emitters, in any wave. A particle carries the Emitters it came from
## (its "spawn" event's source_index); a particle an operator makes carries
## those of the particles that went into it (the operate event's actions).
## Empty with no stored solution.
static func shared_kin_cells(level: LevelData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if level == null or not level.has_solution:
		return out
	var reached: Dictionary = {}  # Vector2i -> {source_index: true}
	for result_value: Variant in play(level, true)["results"]:
		var result: TurnResult = result_value
		var origins: Dictionary = {}  # particle id -> {source_index: true}
		for step: Array in result.steps:
			for event: Dictionary in step:
				var kind: StringName = event["t"]
				if kind == &"spawn":
					origins[int(event["id"])] = {int(event["source_index"]): true}
				elif kind == &"operate":
					var pos: Vector2i = event["pos"]
					var here: Dictionary = reached.get(pos, {})
					for input: Variant in event["inputs"]:
						here.merge(origins.get(int(input), {}))
					reached[pos] = here
					for action: Dictionary in event["actions"]:
						var made: Dictionary = {}
						for input: Variant in action["inputs"]:
							made.merge(origins.get(int(input), {}))
						for output: Variant in action["outputs"]:
							if not origins.has(int(output)):
								origins[int(output)] = made.duplicate()
	for cell: Vector2i in reached:
		if (reached[cell] as Dictionary).size() >= 2:
			out.append(cell)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


## FEWEST PIECES: the problem lines for a PieceProver.prove_minimum() result
## (none when it is proven, or for an empty Dictionary: not a pieces level).
static func pieces_problems(proof: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if proof.is_empty() or bool(proof.get("proven", false)):
		return out
	var best: int = int(proof.get("best", 0))
	if bool(proof.get("found", false)):
		var counterexample: Array = proof.get("counterexample", [])
		var wins: String = "no piece at all also wins"
		if not counterexample.is_empty():
			var parts: PackedStringArray = PackedStringArray()
			for action: Variant in counterexample:
				parts.append(_actions_text([action]))
			wins = "%d also wins: %s" % [counterexample.size(), ", ".join(parts)]
		out.append("fewest pieces: the stored solution uses %d, but %s; store that line, or change the board so it no longer wins (first-world design Part G)" % [best, wins])
	elif bool(proof.get("timed_out", false)):
		out.append("fewest pieces: the proof that %d is the fewest timed out after %d ms (%d layouts played); make the board or the stock smaller (first-world design Part G)" % [
			best, int(proof.get("ms", 0)), int(proof.get("searched", 0)),
		])
	else:
		out.append("fewest pieces: not proven: %s" % str(proof.get("why", "")))
	return out


## EXACT DEMOS: one problem line per tutorial demo whose last beat leaves an
## Observer with more density delivered than its "required".
static func demo_over_problems(level: LevelData) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if level.tutorial == null:
		return out
	for step_index: int in level.tutorial.steps.size():
		var step: TutorialData.Step = level.tutorial.steps[step_index]
		if step.demo == null:
			continue
		var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
		if run.beats.is_empty():
			continue
		var delivered: PackedInt32Array = run.beats[run.beats.size() - 1].delivered_after
		var mini: LevelData = run.level
		for zone: int in mini.collectors.size():
			if zone < delivered.size() and delivered[zone] > mini.collectors[zone].required:
				out.append("tutorial step %d: the demo delivers %d to Observer %d, which asks %d (set its \"required\" to what it delivers)" % [
					step_index + 1, delivered[zone], zone + 1, mini.collectors[zone].required,
				])
	return out


## PAR (spec 15.38): the warning for a score level that shows the par chip
## (HudReveal, from level 14) and whose 3_star is at or under the solution's
## score - PAR_STAR_MARGIN, because then par and the stars could disagree
## ("" when there is nothing to say). Never on a level that stars by pieces:
## there the stars ARE the par (ScoreManager.stars_for_pieces() against
## ParCount.of_solution()), and the fewest-pieces proof (check 10,
## tests/piece_prover.gd) holds the par's best true in its place.
static func par_star_warning(level: LevelData, solution_score: int) -> String:
	if level == null or level.stars_by_pieces:
		return ""
	# The chip as a player who has won the level sees it: show_all off, the
	# timer on, won_before true (won_before changes only a pieces level's
	# chip, and those returned above).
	if not HudReveal.shown(&"ParChip", level, false, false, true):
		return ""
	if level.star_3 > solution_score - PAR_STAR_MARGIN:
		return ""
	return "3_star %d is not above the solution's score %d - %d: par (best %d) and the stars could disagree; raise 3_star (spec 15.38)" % [
		level.star_3, solution_score, PAR_STAR_MARGIN, ParCount.of_solution(level),
	]


## "level 1" or "levels 1-3": the levels that may set "allow_static".
static func _allowed_static_text() -> String:
	return "level 1" if LAST_LEVEL_ALLOWED_STATIC == 1 else "levels 1-%d" % LAST_LEVEL_ALLOWED_STATIC


## The escalation part of verify_level(): fills the escalation keys of
## `report` and adds its problems and warnings. `run` is play(level, true).
static func _check_escalation(level: LevelData, run: Dictionary, report: Dictionary) -> void:
	var problems: PackedStringArray = report["problems"]
	var warnings: PackedStringArray = report["warnings"]

	# Demand per round, and every round that asks no more than the one before.
	var run_results: Array = run["results"]
	var demand: Array[Dictionary] = demand_profile(level, run_results)
	report["demand"] = demand
	var flat: int = 0
	for i: int in range(1, demand.size()):
		var round_entry: Dictionary = demand[i]
		if round_entry["verdict"] != VERDICT_FLAT:
			continue
		flat += 1
		warnings.append("round %d asks no more than round %d (%s -> %s); give it a bigger or differently shaped wave, a source that wakes later, a new colour or a tighter chaos budget (spec 15.12)" % [
			i + 1, i, demand_text(demand[i - 1]), demand_text(round_entry),
		])
	report["flat_rounds"] = flat

	# Re-planned rounds of the stored solution.
	var arrangements: Array = run["arrangements"]
	report["replans"] = count_replans(arrangements)
	report["replan_rounds"] = maxi(0, arrangements.size() - 1)

	# Every wave asks for a move: no round's move can be skipped at 3 stars.
	var idle: Array[int] = idle_rounds(level, arrangements)
	report["idle_rounds"] = idle
	for round_number: int in idle:
		problems.append("round %d asks for no move: holding the round-%d arrangement for it (every other round as the solution) still reaches 3 stars; change its wave so the board must change (spec 15.12)" % [
			round_number, round_number - 1,
		])

	# Static play: the round-1 arrangement held for every round. Not on a
	# one-wave level (first-world design Part B): there the round-1
	# arrangement IS the solution, so the check would only repeat it, and
	# "allow_static" means nothing there (no warning either way).
	if level.turns == 1:
		report["static_skipped"] = true
		return
	var first: Array = arrangements[0] if not arrangements.is_empty() else []
	var static_run: Dictionary = play_static(level, first)
	var static_outcome: StringName = static_run["outcome"]
	var static_score: int = static_run["score"]
	var static_stars: int = static_run["stars"]
	report["static_outcome"] = static_outcome
	report["static_score"] = static_score
	report["static_stars"] = static_stars
	if static_stars >= 3:
		if not level.allow_static:
			problems.append("the round-1 arrangement left in place for all %d rounds reaches 3 stars (score %d, 3-star %d); later rounds must ask for a re-plan (spec 15.12), or set \"allow_static\": true (%s only)" % [
				level.turns, static_score, level.star_3, _allowed_static_text(),
			])
	elif level.allow_static:
		warnings.append("\"allow_static\" is set but the round-1 arrangement left in place does not reach 3 stars (%s, score %d); remove it" % [
			static_outcome, static_score,
		])
	elif static_outcome == GameTypes.OUTCOME_WIN:
		warnings.append("the round-1 arrangement left in place still wins (%d star%s, score %d); a later round should defeat it (spec 15.12)" % [
			static_stars, "" if static_stars == 1 else "s", static_score,
		])
	if level.allow_static and level.number > LAST_LEVEL_ALLOWED_STATIC:
		warnings.append("\"allow_static\" is meant for %s only (spec 15.12)" % _allowed_static_text())

	# Every later arrangement of the solution, held from round 1.
	if level.allow_static:
		return
	var tried: Array = [first]
	for i: int in range(1, arrangements.size()):
		var arrangement: Array = arrangements[i]
		if tried.has(arrangement):
			continue
		tried.append(arrangement)
		var held: Dictionary = play_static(level, arrangement)
		if int(held["stars"]) >= 3:
			warnings.append("the round-%d arrangement of the solution, held from round 1 for every round, also reaches 3 stars (score %d); later rounds should defeat any single arrangement" % [
				i + 1, int(held["score"]),
			])


## Plays the level to the end, with or without its stored solution. Returns
## {outcome: StringName, score: int, stars: int, turn_scores: Array[int],
##  chaos: String, used: String ("+ 2/3 - 1/1": most on the board / stock),
##  why: String (why it was not won, "" on a win), problems: PackedStringArray,
##  warnings: PackedStringArray, results: Array (the TurnResults),
##  arrangements: Array (per played round, the operators on the board at its
##  pulse: GameSession turn_records "arrangement", [[op_type, x, y, dx, dy]...])}.
static func play(level: LevelData, use_solution: bool) -> Dictionary:
	return _play(level, use_solution, false, [])


## STATIC PLAY: places `arrangement` (turn_records format, [[op_type, x, y,
## dir_x, dir_y], ...]) before round 1 and changes nothing afterwards. Same
## result as play(); an operator that cannot be placed is listed in problems.
static func play_static(level: LevelData, arrangement: Array) -> Dictionary:
	return _play(level, false, true, arrangement)


## SCHEDULED PLAY: before each round `r` the board is set to `schedule[r]`
## (turn_records format, as play_static()); a round past the end of the
## schedule keeps the board as it is. Same result as play(); an operator that
## cannot be placed is listed in problems. Operators keep no state between
## rounds, so setting the board equals the moves that lead to it.
static func play_schedule(level: LevelData, schedule: Array) -> Dictionary:
	return _play(level, false, false, [], schedule)


## EVERY WAVE ASKS FOR A MOVE (spec 15.12, amended 2026-12-02, owner: "if the
## wave is same it should not even be"): the 1-based rounds after the first in
## which the stored solution's move can be skipped, that is, holding the round
## before's arrangement for that one round (every other round as the solution
## plays it) still reaches 3 stars. `arrangements` is play()["arrangements"].
## Empty when every round after the first needs its move.
static func idle_rounds(level: LevelData, arrangements: Array) -> Array[int]:
	var idle: Array[int] = []
	for r: int in range(1, arrangements.size()):
		var schedule: Array = arrangements.duplicate(true)
		schedule[r] = (arrangements[r - 1] as Array).duplicate(true)
		var held: Dictionary = play_schedule(level, schedule)
		if int(held["stars"]) >= 3:
			idle.append(r + 1)
	return idle


static func _play(level: LevelData, use_solution: bool, use_fixed: bool, fixed: Array, schedule: Array = []) -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()
	var results: Array = []
	var session: GameSession = GameSession.create(level)
	var peak: Dictionary = {}
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		peak[op_type] = 0

	for turn: int in level.turns:
		if session.is_finished:
			break
		if use_fixed and turn == 0:
			for entry: Variant in fixed:
				var op: Array = entry
				var op_type: int = op[0]
				var pos: Vector2i = Vector2i(int(op[1]), int(op[2]))
				var dir: Vector2i = Vector2i(int(op[3]), int(op[4]))
				if not session.place_operator(op_type, pos, dir):
					problems.append("static play: cannot place %s at [%d, %d]: %s" % [
						GameTypes.op_type_key(op_type), pos.x, pos.y, session.placement_problem(op_type, pos),
					])
		if turn < schedule.size():
			session.begin_plan()
			for placed_op: OperatorBase in session.operators_placed():
				session.remove_operator(placed_op.pos)
			for entry: Variant in schedule[turn]:
				var op: Array = entry
				var op_type: int = op[0]
				var pos: Vector2i = Vector2i(int(op[1]), int(op[2]))
				var dir: Vector2i = Vector2i(int(op[3]), int(op[4]))
				if not session.place_operator(op_type, pos, dir):
					problems.append("scheduled play round %d: cannot place %s at [%d, %d]: %s" % [
						turn + 1, GameTypes.op_type_key(op_type), pos.x, pos.y, session.placement_problem(op_type, pos),
					])
		if use_solution:
			var actions: Array = level.solution_actions(turn)
			if not session.apply_actions(actions):
				problems.append("solution turn %d: %s" % [turn, session.last_action_error])
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			var placed: int = session.grid.placed_count(op_type)
			var before: int = peak[op_type]
			peak[op_type] = maxi(before, placed)
			if placed > level.stock_of(op_type):
				problems.append("solution turn %d: %d %s on the board but the stock is %d" % [
					turn, placed, GameTypes.op_type_key(op_type), level.stock_of(op_type),
				])
		var result: TurnResult = session.resolve_pulse()
		results.append(result)
		if use_solution and result.timed_out:
			warnings.append("solution turn %d: the cascade was cut off by the %d-step / %d-particle cap" % [
				turn, GameTypes.MAX_CASCADE_STEPS, GameTypes.MAX_LIVE_PARTICLES,
			])

	if use_solution:
		for entry: Dictionary in level.solution:
			var entry_turn: int = entry["turn"]
			if entry_turn >= session.turn_index:
				problems.append("solution turn %d was never reached (the level ended after turn %d)" % [entry_turn, session.turn_index - 1])

	var used_parts: PackedStringArray = PackedStringArray()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var used: int = peak[op_type]
		if used > 0 or level.stock_of(op_type) > 0:
			used_parts.append("%s %d/%d" % [GameTypes.op_symbol(op_type), used, level.stock_of(op_type)])

	var arrangements: Array = []
	for record: Dictionary in session.turn_records:
		var arrangement: Array = record["arrangement"]
		arrangements.append(arrangement.duplicate(true))

	return {
		"arrangements": arrangements,
		"outcome": session.outcome,
		"score": session.score,
		"stars": session.stars,
		"turn_scores": session.scoring.turn_scores.duplicate(),
		"chaos": chaos_text(session),
		"used": " ".join(used_parts),
		"why": why_not_won(session),
		"problems": problems,
		"warnings": warnings,
		"results": results,
	}


# ----------------------------------------------------------------------------
# Escalation (spec 15.12)
# ----------------------------------------------------------------------------

## What round `turn` (0-based) asks of the player, read from the level's waves
## (exactly what the pulse emits): {round: int (1-based), particles: int,
## density: int (sum of count x density), sources: int (sources that emit),
## colours: int (distinct particle types emitted), source_list: Array[int]
## (indices of the emitting sources), colour_list: Array[int] (types),
## per_source: Array[int] (particles emitted by each source, by index)}.
static func round_demand(level: LevelData, turn: int) -> Dictionary:
	var particles: int = 0
	var density: int = 0
	var source_list: Array[int] = []
	var colour_list: Array[int] = []
	var per_source: Array[int] = []
	for source: LevelData.SourceDef in level.sources:
		var count: int = source.count_for_turn(turn)
		per_source.append(maxi(0, count))
		if count <= 0:
			continue
		particles += count
		density += count * source.density
		source_list.append(source.index)
		if not colour_list.has(source.type):
			colour_list.append(source.type)
	colour_list.sort()
	return {
		"round": turn + 1, "particles": particles, "density": density,
		"sources": source_list.size(), "colours": colour_list.size(),
		"source_list": source_list, "colour_list": colour_list, "per_source": per_source,
	}


## Chaos right after the pulse of a resolved turn (the entropy reading of
## step 0, i.e. chaos before the turn plus the emission), or -1.0 when the
## level has no entropy gauge or `result` is null.
static func pulse_chaos(result: TurnResult) -> float:
	if result == null or result.steps.is_empty():
		return -1.0
	var pulse_step: Array = result.steps[0]
	var chaos: float = -1.0
	for event: Dictionary in pulse_step:
		if event["t"] == &"entropy":
			chaos = float(event["chaos"])
	return chaos


## round_demand() of every round of the level, each with
##   surge: float          pulse_chaos() of that round in `results` (the
##                         TurnResults of a run, normally the stored
##                         solution's); -1.0 when unknown or no gauge
##   new_sources: Array[int], new_colours: Array[int]
##                         sources / colours emitting for the first time
##   verdict: StringName   escalation_verdict() against the round before
##                         (VERDICT_FIRST for round 1).
static func demand_profile(level: LevelData, results: Array = []) -> Array[Dictionary]:
	var profile: Array[Dictionary] = []
	var seen_sources: Array[int] = []
	var seen_colours: Array[int] = []
	for turn: int in level.turns:
		var demand: Dictionary = round_demand(level, turn)
		var surge: float = -1.0
		if turn < results.size() and results[turn] is TurnResult:
			var result: TurnResult = results[turn]
			surge = pulse_chaos(result)
		demand["surge"] = surge
		var new_sources: Array[int] = []
		var new_colours: Array[int] = []
		var source_list: Array[int] = demand["source_list"]
		for index: int in source_list:
			if not seen_sources.has(index):
				new_sources.append(index)
				seen_sources.append(index)
		var colour_list: Array[int] = demand["colour_list"]
		for colour: int in colour_list:
			if not seen_colours.has(colour):
				new_colours.append(colour)
				seen_colours.append(colour)
		# Round 1 is the baseline: nothing in it is "new".
		if turn == 0:
			new_sources.clear()
			new_colours.clear()
		demand["new_sources"] = new_sources
		demand["new_colours"] = new_colours
		demand["verdict"] = VERDICT_FIRST if profile.is_empty() else escalation_verdict(profile[profile.size() - 1], demand)
		profile.append(demand)
	return profile


## Whether round `current` asks strictly more than round `previous` (both
## demand_profile() entries). Returns
##   VERDICT_NEW      `current` has a source or a colour that emits for the
##                    first time in the level (new_sources / new_colours);
##   VERDICT_MORE     none of particles, density, sources, colours is lower
##                    than in `previous` and at least one is higher;
##   VERDICT_SHIFTED  those four totals are all equal, but the wave has a
##                    different shape: some source emits more particles than
##                    in `previous` (and so another one fewer);
##   VERDICT_TIGHTER  those four totals are all equal, the shape is the same,
##                    and the chaos after the pulse (surge, both known) is
##                    higher, so the chaos budget is tighter;
##   VERDICT_FLAT     anything else: the round asks no more than the one before.
static func escalation_verdict(previous: Dictionary, current: Dictionary) -> StringName:
	var new_sources: Array = current.get("new_sources", [])
	var new_colours: Array = current.get("new_colours", [])
	if not new_sources.is_empty() or not new_colours.is_empty():
		return VERDICT_NEW
	var higher: bool = false
	for key: String in ["particles", "density", "sources", "colours"]:
		var before: int = previous[key]
		var now: int = current[key]
		if now < before:
			return VERDICT_FLAT
		if now > before:
			higher = true
	if higher:
		return VERDICT_MORE
	var shape_before: Array = previous.get("per_source", [])
	var shape_now: Array = current.get("per_source", [])
	for i: int in mini(shape_before.size(), shape_now.size()):
		if int(shape_now[i]) > int(shape_before[i]):
			return VERDICT_SHIFTED
	var surge_before: float = previous.get("surge", -1.0)
	var surge_now: float = current.get("surge", -1.0)
	if surge_before >= 0.0 and surge_now >= 0.0 and surge_now > surge_before + CHAOS_EPSILON:
		return VERDICT_TIGHTER
	return VERDICT_FLAT


## Number of rounds whose arrangement differs from the round before.
## `arrangements` is play()["arrangements"] (one entry per played round).
static func count_replans(arrangements: Array) -> int:
	var count: int = 0
	for i: int in range(1, arrangements.size()):
		var before: Array = arrangements[i - 1]
		var now: Array = arrangements[i]
		if before != now:
			count += 1
	return count


## "6/8/2/2" = particles / density / sources / colours, then "/62" (chaos
## after the pulse) when known.
static func demand_text(demand: Dictionary) -> String:
	var text: String = "%d/%d/%d/%d" % [
		int(demand["particles"]), int(demand["density"]), int(demand["sources"]), int(demand["colours"]),
	]
	var surge: float = demand.get("surge", -1.0)
	if surge >= 0.0:
		text += "/%s" % number_text(surge)
	return text


## One round in the "demand per round" line: "r2 6/8/2/2 more",
## "r3 4/4/2/2 new: blue, source 1", "r4 4/4/2/2 FLAT".
static func round_text(demand: Dictionary) -> String:
	var text: String = "r%d %s" % [int(demand["round"]), demand_text(demand)]
	var verdict: StringName = demand.get("verdict", VERDICT_FIRST)
	match verdict:
		VERDICT_MORE:
			text += " more"
		VERDICT_SHIFTED:
			text += " shifted"
		VERDICT_TIGHTER:
			text += " tighter"
		VERDICT_FLAT:
			text += " FLAT"
		VERDICT_NEW:
			var parts: PackedStringArray = PackedStringArray()
			var new_colours: Array = demand.get("new_colours", [])
			for colour: Variant in new_colours:
				parts.append(GameTypes.particle_type_key(int(colour)))
			var new_sources: Array = demand.get("new_sources", [])
			for index: Variant in new_sources:
				parts.append("source %d" % int(index))
			text += " new: %s" % ", ".join(parts)
	return text


## One line per level for the summary table of verify_levels.gd, e.g.
## "level 07  rounds 3  flat 1  re-planned 1/2  static: win 3 stars (1410)  FAIL".
static func escalation_summary_line(label: String, report: Dictionary) -> String:
	if not report["played"]:
		return "%s  (not played)" % label
	var demand: Array = report["demand"]
	var static_stars: int = report["static_stars"]
	var static_outcome: StringName = report["static_outcome"]
	var verdict: String = "ok"
	var static_text: String = "%s %d star%s (%d)" % [
		str(static_outcome), static_stars, "" if static_stars == 1 else "s", int(report["static_score"]),
	]
	if bool(report.get("static_skipped", false)):
		static_text = "skipped (one wave)"
	elif static_stars >= 3:
		verdict = "STATIC 3 STARS"
	elif static_outcome == GameTypes.OUTCOME_WIN:
		verdict = "static wins"
	var idle: Array = report.get("idle_rounds", [])
	if not idle.is_empty():
		verdict = "IDLE ROUNDS" if verdict == "ok" else "%s, IDLE ROUNDS" % verdict
	if int(report["flat_rounds"]) > 0:
		verdict += ", flat rounds"
	return "%s  rounds %d  flat %d  re-planned %d/%d  idle %d  static: %s  %s" % [
		label, demand.size(), int(report["flat_rounds"]), int(report["replans"]), int(report["replan_rounds"]), idle.size(),
		static_text, verdict,
	]


## The lines verify_levels.gd prints under a level's PASS / FAIL line.
static func report_lines(report: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if report["played"]:
		lines.append("    outcome: %s   score: %d   stars: %d   (2-star %d, 3-star %d)" % [
			str(report["outcome"]), int(report["score"]), int(report["stars"]),
			int(report["star_2"]), int(report["star_3"]),
		])
		lines.append("    per-turn score: %s" % str(report["turn_scores"]))
		lines.append("    final chaos: %s   operators used: %s   no-operator run: %s (score %d)" % [
			str(report["chaos"]), str(report["used"]), str(report["trivial_outcome"]), int(report["trivial_score"]),
		])
		var round_parts: PackedStringArray = PackedStringArray()
		var demand: Array = report["demand"]
		for entry: Dictionary in demand:
			round_parts.append(round_text(entry))
		lines.append("    demand per round (particles/density/sources/colours[/chaos after pulse]): %s" % " | ".join(round_parts))
		var static_stars: int = report["static_stars"]
		if bool(report.get("static_skipped", false)):
			lines.append("    static play: skipped (one wave: the round-1 arrangement is the solution)   re-planned rounds: %d of %d" % [
				int(report["replans"]), int(report["replan_rounds"]),
			])
		else:
			lines.append("    static play (round-1 arrangement kept): %s, score %d, %d star%s   re-planned rounds: %d of %d" % [
				str(report["static_outcome"]), int(report["static_score"]), static_stars, "" if static_stars == 1 else "s",
				int(report["replans"]), int(report["replan_rounds"]),
			])
		var idle: Array = report.get("idle_rounds", [])
		var idle_parts: PackedStringArray = PackedStringArray()
		for round_number: Variant in idle:
			idle_parts.append("r%d" % int(round_number))
		lines.append("    every wave asks for a move: %s" % ("yes" if idle.is_empty() else "no, idle %s" % ", ".join(idle_parts)))
		var proof: Dictionary = report.get("proof", {})
		if not proof.is_empty():
			var searched: int = int(proof.get("searched", 0))
			lines.append("    fewest pieces: best %d %s (%d layout%s of fewer pieces played, %d ms)" % [
				int(proof.get("best", 0)), "proven" if bool(proof.get("proven", false)) else "NOT proven",
				searched, "" if searched == 1 else "s", int(proof.get("ms", 0)),
			])
	var warnings: PackedStringArray = report["warnings"]
	for warning: String in warnings:
		lines.append("    warning: %s" % warning)
	var notes: PackedStringArray = report.get("notes", PackedStringArray())
	for note: String in notes:
		lines.append("    note: %s" % note)
	var problems: PackedStringArray = report["problems"]
	for problem: String in problems:
		lines.append("    FAILED: %s" % problem)
	return lines


## "off", or "53 (zone 30-70)".
static func chaos_text(session: GameSession) -> String:
	if not session.entropy_enabled:
		return "off"
	return "%s (zone %s-%s)" % [
		number_text(session.chaos), number_text(session.entropy.equilibrium_min), number_text(session.entropy.equilibrium_max),
	]


## Explains a finished session that was not won ("" for a win). Starts with
## " - " so it can be appended to a sentence.
static func why_not_won(session: GameSession) -> String:
	var reasons: PackedStringArray = PackedStringArray()
	if session.outcome == GameTypes.OUTCOME_OVERLOAD or session.outcome == GameTypes.OUTCOME_STASIS:
		reasons.append("after turn %d of %d chaos was %s (overload at >= %s, stasis at <= %s)" % [
			session.turn_index - 1, session.turns_total, number_text(session.chaos),
			number_text(session.entropy.overload_threshold), number_text(session.entropy.stagnation_threshold),
		])
	if session.outcome == GameTypes.OUTCOME_INCOMPLETE:
		for zone: Dictionary in session.zone_progress():
			if zone["state"] != GameTypes.ZONE_EXACT:
				var pos: Vector2i = zone["pos"]
				var marks: int = int(zone["waiting"])
				var marks_text: String = ""
				if marks > 0:
					marks_text = " (%d waiting mark%s)" % [marks, "" if marks == 1 else "s"]
				var verdict: String = " (too many: more than it asks)" if zone["state"] == GameTypes.ZONE_OVER else ""
				reasons.append("collector %d at [%d, %d] got %d of %s density%s%s" % [
					int(zone["zone_index"]), pos.x, pos.y, int(zone["delivered"]), need_text(session.level, zone), marks_text, verdict,
				])
		for combo_id: StringName in session.missing_required_combos():
			reasons.append("required combo '%s' was never triggered" % combo_id)
		if session.entropy_enabled and not session.entropy.in_equilibrium():
			reasons.append("chaos ended at %s, outside the equilibrium zone %s-%s" % [
				number_text(session.chaos), number_text(session.entropy.equilibrium_min), number_text(session.entropy.equilibrium_max),
			])
	if reasons.is_empty():
		return ""
	return " - " + "; ".join(reasons)


## What a zone_progress() entry asks for (spec 15.29): "5" for a plain
## collector, base + waiting marks ("4+1") for a waiting one.
static func need_text(level: LevelData, zone: Dictionary) -> String:
	var index: int = int(zone["zone_index"])
	if index < 0 or index >= level.collectors.size() or not level.collectors[index].waiting:
		return str(int(zone["need"]))
	return "%d+%d" % [int(zone["required"]), int(zone["waiting"])]


## Notes (information, not warnings; spec 15.29 section 9) for waiting
## collectors that never hold a waiting mark after any wave of the stored
## solution, so the rule never shows itself in the stored line: it is
## pressure on a player who leaves that Observer out. This covers a collector fed in every wave, one left
## unfed only on the last wave (no mark then, spec 4.2) and one left unfed
## only when none of its accepted types was emitted (spec 4.3).
## `results` are the solution's TurnResults.
static func waiting_notes(level: LevelData, results: Array) -> PackedStringArray:
	var notes: PackedStringArray = PackedStringArray()
	if results.is_empty():
		return notes
	for collector: LevelData.CollectorDef in level.collectors:
		if not collector.waiting:
			continue
		var ever_marked: bool = false
		for value: Variant in results:
			var result: TurnResult = value
			if collector.index < result.waiting_after.size() and result.waiting_after[collector.index] > 0:
				ever_marked = true
				break
		if not ever_marked:
			notes.append("collector %d is waiting but never holds a waiting mark in the solution, so its waiting never shows (spec 15.29)" % collector.index)
	return notes


# ----------------------------------------------------------------------------
# Trace
# ----------------------------------------------------------------------------

## The full event log of the level's solution, turn by turn, as text lines.
static func trace_lines(level: LevelData) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("")
	lines.append("--- trace of level %02d \"%s\" ---" % [level.number, level.name])
	if not level.is_valid():
		lines.append("  (the level is invalid; nothing to trace)")
		return lines
	lines.append("  legend: #id type dDensity State   . empty  # wall  S source  C collector  +-*/ operators")
	lines.append("  positions are [x,y] = [column,row] from 0; arrows ^ > v < are directions")
	var session: GameSession = GameSession.create(level)
	for turn: int in level.turns:
		if session.is_finished:
			break
		var actions: Array = level.solution_actions(turn)
		lines.append("")
		lines.append("  TURN %d   actions: %s" % [turn, _actions_text(actions)])
		if not session.apply_actions(actions):
			lines.append("    ! %s" % session.last_action_error)
		for row: String in session.grid.to_ascii().split("\n"):
			lines.append("      %s" % row)
		var op_parts: PackedStringArray = PackedStringArray()
		var stock_parts: PackedStringArray = PackedStringArray()
		for op: OperatorBase in session.operators_placed():
			op_parts.append("[%s]@%s%s" % [op.get_symbol(), _pos(op.pos), GameTypes.dir_arrow(op.dir)])
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			if level.stock_of(op_type) > 0:
				stock_parts.append("%s %d" % [GameTypes.op_symbol(op_type), session.stock_remaining(op_type)])
		lines.append("    operators: %s   left in stock: %s" % [
			"none" if op_parts.is_empty() else " ".join(op_parts),
			"-" if stock_parts.is_empty() else ", ".join(stock_parts),
		])
		var result: TurnResult = session.resolve_pulse()
		for step_index: int in result.steps.size():
			var step: Array = result.steps[step_index]
			_append_step(lines, step_index, step)
		lines.append("    => %+d  (collected %d pts x%d, combo bonus %d, perfect %d, efficiency %d, near-miss %d%s)" % [
			result.score_gained, result.collected_points, result.multiplier, result.combo_bonus,
			result.perfect_bonus, result.efficiency_bonus, result.near_miss_bonus,
			"" if result.care_points == 0 else ", care %+d" % result.care_points,
		])
		lines.append("       collected %d, lost %d, chaos %s -> %s, total score %d%s" % [
			result.collected_count, result.lost_count, number_text(result.chaos_before), number_text(result.chaos_after),
			result.score_after, "" if result.outcome == &"" else ", outcome: %s" % result.outcome,
		])
		var zone_parts: PackedStringArray = PackedStringArray()
		for zone: Dictionary in session.zone_progress():
			zone_parts.append("zone %d %d/%s" % [int(zone["zone_index"]), int(zone["delivered"]), need_text(session.level, zone)])
		lines.append("       progress: %s" % ", ".join(zone_parts))
	if session.is_finished and session.outcome != GameTypes.OUTCOME_WIN:
		lines.append("  not won%s" % why_not_won(session))
	lines.append("--- end of trace ---")
	return lines


static func _append_step(lines: PackedStringArray, step_index: int, step: Array) -> void:
	var spawns: Dictionary = {}
	var moves: Dictionary = {}
	var body: PackedStringArray = PackedStringArray()
	var chaos: String = ""
	for event: Dictionary in step:
		var kind: StringName = event["t"]
		match kind:
			&"spawn":
				var spawn_pos: Vector2i = event["pos"]
				var spawn_dir: Vector2i = event["dir"]
				var spawn_key: String = "%s d%d @%s%s" % [
					GameTypes.particle_type_key(int(event["type"])), int(event["density"]),
					_pos(spawn_pos), GameTypes.dir_arrow(spawn_dir),
				]
				_group(spawns, spawn_key, int(event["id"]))
			&"move":
				var from: Vector2i = event["from"]
				var to: Vector2i = event["to"]
				_group(moves, "%s->%s" % [_pos(from), _pos(to)], int(event["id"]))
			&"operate":
				var op_pos: Vector2i = event["pos"]
				var op_dir: Vector2i = event["dir"]
				var out_parts: PackedStringArray = PackedStringArray()
				var outputs: Array = event["outputs"]
				for snapshot: Dictionary in outputs:
					out_parts.append(_particle_text(snapshot))
				var inputs: Array = event["inputs"]
				body.append("operate [%s]@%s%s %s  in: %s  out: %s" % [
					GameTypes.op_symbol(int(event["op"])), _pos(op_pos), GameTypes.dir_arrow(op_dir),
					str(event["kind"]), _ids(inputs),
					"nothing" if out_parts.is_empty() else ", ".join(out_parts),
				])
			&"collect":
				var collect_pos: Vector2i = event["pos"]
				body.append("collect #%d %s d%d%s -> zone %d @%s  +%d pts" % [
					int(event["id"]), GameTypes.particle_type_key(int(event["type"])), int(event["density"]),
					" Refined" if event["refined"] else "", int(event["zone_index"]), _pos(collect_pos), int(event["points"]),
				])
			&"lost":
				var lost_pos: Vector2i = event["pos"]
				body.append("lost    #%d @%s (%s)" % [int(event["id"]), _pos(lost_pos), str(event["reason"])])
			&"combo":
				var combo_pos: Vector2i = event["pos"]
				body.append("combo   %s x%d +%d @%s" % [str(event["name"]), int(event["multiplier"]), int(event["bonus"]), _pos(combo_pos)])
			&"entropy":
				chaos = "   chaos %s" % number_text(float(event["chaos"]))

	lines.append("    step %d%s" % [step_index, chaos])
	for key: String in spawns:
		var spawn_ids: Array = spawns[key]
		lines.append("      spawn   %s  %s" % [_ids(spawn_ids), key])
	if not moves.is_empty():
		var move_parts: PackedStringArray = PackedStringArray()
		for key: String in moves:
			var move_ids: Array = moves[key]
			move_parts.append("%s %s" % [_ids(move_ids), key])
		lines.append("      move    %s" % "   ".join(move_parts))
	for line: String in body:
		lines.append("      %s" % line)


static func _group(groups: Dictionary, key: String, id: int) -> void:
	if not groups.has(key):
		groups[key] = []
	var ids: Array = groups[key]
	ids.append(id)


static func _ids(ids: Array) -> String:
	if ids.is_empty():
		return "-"
	var parts: PackedStringArray = PackedStringArray()
	for id: Variant in ids:
		parts.append("#%d" % int(id))
	return ",".join(parts)


static func _particle_text(snapshot: Dictionary) -> String:
	return "#%d %s d%d %s" % [
		int(snapshot["id"]), GameTypes.particle_type_key(int(snapshot["type"])),
		int(snapshot["density"]), GameTypes.state_name(int(snapshot["state"])),
	]


static func _actions_text(actions: Array) -> String:
	if actions.is_empty():
		return "none"
	var parts: PackedStringArray = PackedStringArray()
	for action: Variant in actions:
		if typeof(action) != TYPE_DICTIONARY:
			parts.append(str(action))
			continue
		var entry: Dictionary = action
		match str(entry.get("op", "?")):
			"place":
				parts.append("place %s %s %s" % [str(entry.get("type")), _raw_pos(entry.get("pos")), str(entry.get("dir"))])
			"remove":
				parts.append("remove %s" % _raw_pos(entry.get("pos")))
			"rotate":
				parts.append("rotate %s %s" % [_raw_pos(entry.get("pos")), str(entry.get("dir", "clockwise"))])
			"move":
				parts.append("move %s -> %s" % [_raw_pos(entry.get("from")), _raw_pos(entry.get("to"))])
			_:
				parts.append(str(entry))
	return "; ".join(parts)


static func _pos(pos: Vector2i) -> String:
	return "[%d,%d]" % [pos.x, pos.y]


## Position as written in an action ([x, y] array or Vector2i) -> "[x,y]".
static func _raw_pos(value: Variant) -> String:
	var parsed: Variant = LevelData.parse_pos(value)
	if parsed == null:
		return str(value)
	var pos: Vector2i = parsed
	return _pos(pos)


## 53.0 -> "53", 52.5 -> "52.5".
static func number_text(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return str(snappedf(value, 0.01))
