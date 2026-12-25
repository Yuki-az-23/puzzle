extends RefCounted
## A headless player that only follows the hints (the check behind
## tests/hint_player.gd, and reused by tests/unit/test_hint_planner.gd).
##
##     const HintFollower := preload("res://tests/hint_follower.gd")
##     var report: Dictionary = HintFollower.play(level)
##     for line: String in HintFollower.report_lines(report, false): print(line)
##
## WHAT IT DOES. On every turn it asks HintPlanner.plan() what to do, exactly
## as the board does when the player presses Hint until the hint is as
## specific as it gets (HintPlanner.TIER_EXACT: a cell, an operator and a
## direction). It makes that one change with the moves a player has (place
## from stock, remove, rotate, move; a "replace" is a remove and a place), and
## asks again. When the hint says "nothing to change, send the pulse"
## (TIER_SOLVED) it pulses. It never looks at the stored solution itself.
##
## A level PASSES when this player wins it (report["won"]). It fails when
##   - the hint says no way to win is known (TIER_LOST), or there is no hint;
##   - the hint shows a change the player cannot make (no stock, cell taken);
##   - the hints do not come to "ready" within MAX_CHANGES_PER_TURN changes;
##   - a "ready" hint said the next wave needs a change and the next wave's
##     first hint (on a board the scramble left alone) says "ready" again;
##   - the hints were followed to the end and the level is still not won.
## After a failure it keeps pulsing without changes so the report still has
## a final outcome, score and chaos.
##
## play() options:
##   scramble: bool   before asking for the first hint of each turn, mess the
##                    board up (see scramble_board()), to check that the hints
##                    also lead to a win from a board the player spoilt
##   seed: int        the seed of that mess (default 1)
##   late: int        the player pulses this many waves with an untouched
##                    board (with `scramble`: a randomly spoilt one) before
##                    the first hint is asked (default 0). The
##                    level may then be beyond saving: when the hint SAYS so
##                    (TIER_LOST) the report has told_lost = true, which is
##                    the hint doing its job, not a broken promise. The same
##                    when the level ends inside the late start.
##
## REPORT (plain data):
##   {number: int, name: String, won: bool, outcome: StringName, stars: int,
##    score: int, chaos: float, entropy_enabled: bool, equilibrium_min: float,
##    equilibrium_max: float, turns_played: int, turns_total: int,
##    failed_turn: int (0-based turn where it first went wrong, -1 = never),
##    reason: String ("" when won), told_lost: bool (the hint said that no
##    way to win is known), hints: int (plans asked for),
##    changes: int (changes made), pieces: int (the most pieces on the board
##    at a pulse), best: int (the stored line's, ParCount), log:
##    PackedStringArray (every hint, change and pulse, in order), attempt:
##    Dictionary (the session's get_attempt_record() at the end; missing when
##    the level never started)}

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const ParCount := preload("res://src/systems/par_count.gd")

## More changes than this on one turn means the hints go in circles.
const MAX_CHANGES_PER_TURN: int = 80


## Plays `level` by following hints only. See the class description.
static func play(level: LevelData, options: Dictionary = {}) -> Dictionary:
	var report: Dictionary = {
		"number": 0, "name": "", "won": false, "outcome": GameTypes.OUTCOME_NONE, "stars": 0,
		"score": 0, "chaos": 0.0, "entropy_enabled": false, "equilibrium_min": 0.0,
		"equilibrium_max": 0.0, "turns_played": 0, "turns_total": 0, "failed_turn": -1,
		"reason": "", "told_lost": false, "hints": 0, "changes": 0, "pieces": 0, "best": 0,
		"log": PackedStringArray(),
	}
	if level == null or not level.is_valid():
		report["reason"] = "the level is missing or invalid"
		report["failed_turn"] = 0
		return report
	report["number"] = level.number
	report["name"] = level.name
	report["turns_total"] = level.turns
	report["entropy_enabled"] = level.entropy_enabled
	report["equilibrium_min"] = level.equilibrium_min
	report["equilibrium_max"] = level.equilibrium_max
	report["best"] = ParCount.of_solution(level)
	var session: GameSession = GameSession.create(level)
	if session == null:
		report["reason"] = "the level cannot be started"
		report["failed_turn"] = 0
		return report
	var log: PackedStringArray = PackedStringArray()
	var scramble: bool = bool(options.get("scramble", false))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(options.get("seed", 1)) + level.number * 7919
	var late: int = int(options.get("late", 0))
	var following: bool = true
	# The last "ready" hint said the next wave needs a change (next_changes).
	var promised_change: bool = false

	while not session.is_finished:
		var turn: int = session.turn_index
		if turn < late:
			if scramble:
				scramble_board(session, rng)
			var idle: TurnResult = session.resolve_pulse()
			log.append("  turn %d: pulse without asking for a hint, %s: +%d points%s" % [
				turn + 1, _board_text(session, 0), idle.score_gained,
				", chaos %.1f" % session.chaos if session.entropy_enabled else ""])
			if not session.is_finished:
				session.begin_plan()
			continue
		var board_before: String = HintPlanner.arrangement_key(HintPlanner.arrangement_of(session))
		if following and scramble:
			log.append("  turn %d: board scrambled to %s" % [turn + 1, _board_text(session, scramble_board(session, rng))])
		var scrambled: bool = HintPlanner.arrangement_key(HintPlanner.arrangement_of(session)) != board_before
		var changes: int = 0
		while following:
			var plan: Dictionary = HintPlanner.plan(session)
			report["hints"] = int(report["hints"]) + 1
			var tier: int = HintPlanner.first_tier(plan)
			var problem: String = ""
			if tier == HintPlanner.TIER_SOLVED and promised_change and changes == 0 and not scrambled:
				problem = "the last wave's hint said this wave needs a change, and this wave's hint asks for none"
			elif tier == HintPlanner.TIER_SOLVED:
				log.append("  turn %d: %s" % [turn + 1, HintPlanner.describe(plan, tier)])
				promised_change = bool(plan.get("next_changes", false))
				break
			elif tier == HintPlanner.TIER_NONE:
				problem = "there is no hint"
			elif tier == HintPlanner.TIER_LOST:
				problem = "the hint says no way to win is known from here"
				report["told_lost"] = true
				if turn == 0 and changes == 0:
					problem += " (the stored solution does not win this level)"
			elif changes >= MAX_CHANGES_PER_TURN:
				problem = "the hints did not come to 'ready' after %d changes" % changes
			else:
				var top: Dictionary = plan["top"]
				var text: String = HintPlanner.describe(plan, HintPlanner.TIER_EXACT)
				problem = perform(session, top)
				if problem.is_empty():
					changes += 1
					report["changes"] = int(report["changes"]) + 1
					log.append("  turn %d: %s  [%s, route %s]" % [turn + 1, text, top["kind"], plan["route"]])
				else:
					problem = "the hint shows a change the player cannot make: %s (%s)" % [text, problem]
			if not problem.is_empty():
				following = false
				report["failed_turn"] = turn
				report["reason"] = problem
				log.append("  turn %d: WRONG HERE: %s" % [turn + 1, problem])
		var result: TurnResult = session.resolve_pulse()
		log.append("  turn %d: pulse with %s: +%d points, %d collected, %d lost%s%s" % [
			turn + 1, _board_text(session, 0), result.score_gained, result.collected_count, result.lost_count,
			", chaos %.1f" % session.chaos if session.entropy_enabled else "",
			"" if result.outcome == GameTypes.OUTCOME_NONE else ", outcome %s" % result.outcome])
		if not session.is_finished:
			session.begin_plan()

	report["outcome"] = session.outcome
	report["won"] = session.outcome == GameTypes.OUTCOME_WIN and following
	report["stars"] = session.stars
	report["score"] = session.score
	report["chaos"] = session.chaos
	report["turns_played"] = session.turn_index
	report["pieces"] = session.pieces_used()
	if following and session.outcome != GameTypes.OUTCOME_WIN:
		report["failed_turn"] = session.turn_index - 1
		if int(report["hints"]) == 0:
			# It ended inside the late start: no hint was ever asked.
			report["told_lost"] = true
			report["reason"] = "the level ended with '%s' during the late start, before a hint was asked" % session.outcome
		else:
			report["reason"] = "every hint was followed and the level still ended with '%s'" % session.outcome
		log.append("  WRONG: %s" % report["reason"])
	report["log"] = log
	report["attempt"] = session.get_attempt_record()
	return report


## Makes the change of one correction (HintPlanner CORRECTION) on `session`
## the way a player can. Returns "" when done, otherwise why it is impossible
## (nothing is changed then, except that a failed "replace" may have removed
## the old operator).
static func perform(session: GameSession, correction: Dictionary) -> String:
	var pos: Vector2i = correction["pos"]
	var op_type: int = int(correction["type"])
	match StringName(correction["kind"]):
		HintPlanner.KIND_ROTATE:
			var turned: OperatorBase = session.get_operator(pos)
			if turned == null or turned.type != op_type:
				return "no %s on that cell" % GameTypes.op_name(op_type)
			if not session.rotate_operator(pos, correction["dir"]):
				return "it cannot be turned"
		HintPlanner.KIND_MOVE:
			var from: Vector2i = correction["from"]
			var moved: OperatorBase = session.get_operator(from)
			if moved == null or moved.type != op_type:
				return "no %s on the source cell" % GameTypes.op_name(op_type)
			if not session.move_operator(from, pos):
				return "the target cell is not free"
		HintPlanner.KIND_REPLACE:
			if session.stock_remaining(op_type) <= 0:
				return "no %s left in stock" % GameTypes.op_name(op_type)
			if not session.remove_operator(pos):
				return "no operator on that cell"
			if not session.place_operator(op_type, pos, correction["dir"]):
				return session.placement_problem(op_type, pos)
		HintPlanner.KIND_PLACE:
			if not session.place_operator(op_type, pos, correction["dir"]):
				return session.placement_problem(op_type, pos)
		HintPlanner.KIND_REMOVE:
			if not session.remove_operator(pos):
				return "no operator on that cell"
		_:
			return "unknown kind '%s'" % correction["kind"]
	return ""


## Spoils the board the way a careless player might, with legal moves only:
## every operator on the board is moved to a random free cell and turned at
## random, about one in three is taken off, and about half of what is then
## in stock is put on random free cells. Returns the number of operators on
## the board afterwards.
static func scramble_board(session: GameSession, rng: RandomNumberGenerator) -> int:
	var free: Array[Vector2i] = []
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if session.grid.is_free(cell):
				free.append(cell)
	var dirs: Array[Vector2i] = [GameTypes.DIR_UP, GameTypes.DIR_RIGHT, GameTypes.DIR_DOWN, GameTypes.DIR_LEFT]
	for op: OperatorBase in session.operators_placed():
		if free.is_empty():
			break
		var from: Vector2i = op.pos
		if rng.randi_range(0, 2) == 0:
			session.remove_operator(from)
			free.append(from)
			continue
		var index: int = rng.randi_range(0, free.size() - 1)
		var to: Vector2i = free[index]
		if session.move_operator(from, to):
			free[index] = from
			session.rotate_operator(to, dirs[rng.randi_range(0, 3)])
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		for i: int in session.stock_remaining(op_type):
			if free.is_empty() or rng.randi_range(0, 1) == 0:
				continue
			var index: int = rng.randi_range(0, free.size() - 1)
			if session.place_operator(op_type, free[index], dirs[rng.randi_range(0, 3)]):
				free.remove_at(index)
	return session.operators_placed().size()


## The one-line result of a report, e.g.
##   "L10 Balance Act           WIN   3 stars  score 2670  chaos 66.0 [30-70]  hints 10  changes 6  pieces 3 (best 3)"
##   "L10 Balance Act           FAIL  incomplete  0 stars  score 2380  chaos 74.0 [30-70]  wrong at turn 3: ..."
## LOST instead of FAIL when the hint itself said that no way to win is known.
static func summary_line(report: Dictionary) -> String:
	var chaos: String = "no gauge"
	if bool(report["entropy_enabled"]):
		chaos = "chaos %.1f [%d-%d]" % [float(report["chaos"]), roundi(float(report["equilibrium_min"])), roundi(float(report["equilibrium_max"]))]
	var head: String = "L%02d %-26s" % [int(report["number"]), str(report["name"]).left(26)]
	if bool(report["won"]):
		return "%s WIN   %d stars  score %d  %s  hints %d  changes %d  pieces %d (best %d)" % [
			head, int(report["stars"]), int(report["score"]), chaos, int(report["hints"]), int(report["changes"]),
			int(report["pieces"]), int(report["best"])]
	return "%s %s  %s  %d stars  score %d  %s  wrong at turn %d: %s" % [
		head, "LOST" if bool(report["told_lost"]) else "FAIL",
		str(report["outcome"]) if not str(report["outcome"]).is_empty() else "not played", int(report["stars"]),
		int(report["score"]), chaos, int(report["failed_turn"]) + 1, str(report["reason"])]


## summary_line(), followed by the log when the level failed or `verbose`.
static func report_lines(report: Dictionary, verbose: bool) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	lines.append(summary_line(report))
	if verbose or not bool(report["won"]):
		var log: PackedStringArray = report["log"]
		lines.append_array(log)
	return lines


## "3 operators: Kin [5,5] down, ..." (`count` < 0 hides nothing; it is only
## there so scramble_board()'s result can be passed straight in).
static func _board_text(session: GameSession, _count: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op: OperatorBase in session.operators_placed():
		parts.append("%s [%d,%d] %s" % [GameTypes.op_name(op.type), op.pos.x, op.pos.y, GameTypes.dir_name(op.dir)])
	if parts.is_empty():
		return "an empty board"
	return ", ".join(parts)
