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
##   3. the solution's score reaches the level's 3_star threshold;
##   4. playing with NO operators at all does not win
##      (unless the level sets "allow_trivial": true);
##   5. every demo of the level's "tutorial" plays through the real simulation
##      exactly as written: each shown action can be applied and each cue
##      happens (tutorial_problems()).
## Things that look wrong but do not fail the level are in report["warnings"].

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")

## Spec 15.6: levels 1-6 have "entropy": null.
const LAST_LEVEL_WITHOUT_ENTROPY: int = 6


## Loads `path` and runs every check. `expected_number` is the level number the
## file name stands for (0 = do not check it). See verify_level() for the result.
static func verify_file(path: String, expected_number: int = 0) -> Dictionary:
	return verify_level(LevelData.load_from_file(path), expected_number)


## Runs every check on a loaded level. Returns
## {name: String, number: int, problems: PackedStringArray,
##  warnings: PackedStringArray, played: bool (the solution was run),
##  outcome: StringName, score: int, stars: int, star_2: int, star_3: int,
##  turn_scores: Array[int], chaos: String, used: String,
##  trivial_outcome: StringName, trivial_score: int}.
static func verify_level(level: LevelData, expected_number: int = 0) -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	var warnings: PackedStringArray = PackedStringArray()
	var report: Dictionary = {
		"name": "?", "number": 0, "problems": problems, "warnings": warnings, "played": false,
		"outcome": &"", "score": 0, "stars": 0, "star_2": 0, "star_3": 0,
		"turn_scores": [], "chaos": "-", "used": "", "trivial_outcome": &"", "trivial_score": 0,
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

	if run_outcome != GameTypes.OUTCOME_WIN:
		problems.append("the solution does not win: outcome is '%s'%s" % [run_outcome, str(run["why"])])
	# 3. ... with a 3-star score.
	elif run_score < level.star_3:
		problems.append("the solution scores %d, below the 3_star threshold %d (per-turn scores %s)" % [
			run_score, level.star_3, str(run["turn_scores"]),
		])
	return report


## Plays the level to the end, with or without its stored solution. Returns
## {outcome: StringName, score: int, stars: int, turn_scores: Array[int],
##  chaos: String, used: String ("+ 2/3 - 1/1": most on the board / stock),
##  why: String (why it was not won, "" on a win), problems: PackedStringArray,
##  warnings: PackedStringArray, results: Array (the TurnResults)}.
static func play(level: LevelData, use_solution: bool) -> Dictionary:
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

	return {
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
	var warnings: PackedStringArray = report["warnings"]
	for warning: String in warnings:
		lines.append("    warning: %s" % warning)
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
			if not zone["met"]:
				var pos: Vector2i = zone["pos"]
				reasons.append("collector %d at [%d, %d] got %d of %d density" % [
					int(zone["zone_index"]), pos.x, pos.y, int(zone["delivered"]), int(zone["required"]),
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
		lines.append("    => +%d  (collected %d pts x%d, combo bonus %d, perfect %d, efficiency %d, near-miss %d)" % [
			result.score_gained, result.collected_points, result.multiplier, result.combo_bonus,
			result.perfect_bonus, result.efficiency_bonus, result.near_miss_bonus,
		])
		lines.append("       collected %d, lost %d, chaos %s -> %s, total score %d%s" % [
			result.collected_count, result.lost_count, number_text(result.chaos_before), number_text(result.chaos_after),
			result.score_after, "" if result.outcome == &"" else ", outcome: %s" % result.outcome,
		])
		var zone_parts: PackedStringArray = PackedStringArray()
		for zone: Dictionary in session.zone_progress():
			zone_parts.append("zone %d %d/%d" % [int(zone["zone_index"]), int(zone["delivered"]), int(zone["required"])])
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
