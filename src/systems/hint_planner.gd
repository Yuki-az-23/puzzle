extends RefCounted
## Plans the visual hint for the upcoming turn (spec 15.17): the next single
## change that brings the board toward an arrangement that STILL WINS from
## here, or the plain statement that no way to win is known any more. Pure
## and deterministic: no scene tree, no autoloads, no GameEvents, and it
## never changes the session it is given.
##
##     const HintPlanner := preload("res://src/systems/hint_planner.gd")
##     var plan: Dictionary = HintPlanner.plan(session)
##     var tier: int = HintPlanner.first_tier(plan)        # BROAD or CELL (or SOLVED / LOST / NONE)
##     tier = HintPlanner.next_tier(plan, tier)            # one step more specific
##     GameEvents.announce(HintPlanner.describe(plan, tier))
##
## THE PROMISE (checked on every level by tests/hint_player.gd)
##   A player who, on every turn, does what the hint shows until it says
##   "ready", and then pulses, wins the level. The planner keeps this by
##   construction: it only points at a goal after it has PLAYED the rest of
##   the level from the session's real state (chaos, collector progress,
##   combos) and seen that line win; it says "ready" only when pulsing with
##   the board as it is leaves such a line; and every change it shows is one
##   the player can make (stock is respected).
##
## KNOWN ARRANGEMENTS. The planner knows the level's stored solution: its
## arrangement for turn T is the solution's actions for turns 0..T applied to
## an empty grid (operators stay on the board between turns, so the actions
## are changes, not a list). target_arrangements() gives one per turn.
##
## HOW THE PLAN IS MADE
##   1. A copy of the session is forked (fork_session(): same turn, chaos,
##      collector progress, combos and score; stock ignored).
##   2. ROUTE. A line is one arrangement per remaining turn. The planner
##      plays, in this order, and takes the first line that wins:
##        &"solution"  the stored arrangements for this turn and every later
##                     one (the normal case);
##        &"current"   the board as it is for this turn, the stored
##                     arrangements afterwards;
##        &"recovery"  for each remaining turn one of: the stored arrangement
##                     of that turn, the board as it is, or the stored
##                     arrangement of another turn. Lines that differ from
##                     the stored line on fewer turns are tried first; at
##                     most MAX_LINE_SIMULATIONS turns are played.
##      No winning line: the plan is LOST (`lost` = true, no correction).
##      The GOAL is the route's arrangement for this turn.
##   3. The copy previews the board (current_score) and the goal
##      (target_score). distance = target_score - current_score (never below
##      0): the points this turn is missing.
##   4. Board and goal are compared cell by cell. Every difference is one
##      CORRECTION:
##        &"rotate"      right type on the right cell, wrong direction
##        &"move"        the right type is on a wrong cell: move it here
##        &"replace"     the right cell holds the wrong type (and the right
##                       type is in stock)
##        &"place"       the right cell is empty (and stock is left)
##        &"remove"      an operator the goal does not use (or a wrong type
##                       on a goal cell while the right type is not in stock:
##                       the next hint then moves the right one there)
##   5. Each correction is applied ALONE to the board on the copy and
##      previewed; its `gain` is the score change it measures. Corrections
##      are ranked by gain, then by the order the solution introduces their
##      cell, then kind (KIND_ORDER), then row-major cell. At most
##      MAX_SIMULATIONS corrections are measured (the rest keep gain 0 and
##      rank after them), so the cost is bounded by the number of simulated
##      turns, never by a clock: the result stays deterministic.
##   6. SOLVED ("ready, pulse") when no correction is left, or when the board
##      differs from the stored arrangement but the &"current" line wins too
##      and FINISHES with at least the stored line's final score (bonuses
##      included). A board that out-scores the goal this turn but loses the
##      level later, or finishes lower (say, by missing the near-miss bonus
##      the stored line earns with a weaker turn), is NOT solved.
##      next_changes on a solved plan is true only when the next turn's plan
##      will ask for a change: this turn is played with the board as it is on
##      a fork, and plan() for the next turn (no further look-ahead) is not
##      solved. On any route, so "the next wave needs a change" is never a
##      promise the next hint breaks.
## In god mode nothing can win or lose, so the stored line is the route.
##
## TIERS (what the board draws; each Hint press goes one tier further):
##   TIER_BROAD   a soft region (a row, a column or a 3x3 area) around the top
##                correction, plus the particle path that goes wrong there
##   TIER_CELL    the cell, with a dashed ghost of the operator type
##   TIER_EXACT   the ghost with its direction arrow
##   TIER_SOLVED  nothing to change this turn: send the pulse
##   TIER_LOST    no known way to win from here: restart
##   TIER_NONE    no hint (no stored solution, or the level is over)
## first_tier(): BROAD when the arrangement is far (distance above
## FAR_FRACTION of the target score, or FAR_CORRECTIONS or more corrections),
## CELL when it is close.
##
## PLAN (plain data; positions and directions are Vector2i):
##   {ok: bool, solved: bool, lost: bool, winnable: bool,
##    route: StringName (&"solution", &"current", &"recovery", &"none"),
##    next_changes: bool (on a solved plan: the next turn's plan will ask for
##                  a change; otherwise the route re-arranges the board then),
##    turn: int, current_score: int, target_score: int, distance: int,
##    corrections: Array[Dictionary],
##    top: Dictionary (the first correction, {} when none),
##    region: {kind: &"row" | &"column" | &"area", rect: Rect2i, cell: Vector2i},
##    path: {cells: Array[Vector2i], end: StringName (&"collect" or the loss
##           reason, &"" while it is still moving), type: int, end_cell: Vector2i,
##           over: bool (exact rule, 2026-12-17: the path ends in an Observer
##           that this wave would take past what it asks; end stays &"collect"),
##           pieces: bool (the level stars by pieces, 1-10: the broad text of a
##           path that ends in an Observer names no score)},
##    simulations: int (previews run, including the two baselines),
##    line_simulations: int (turns played to find the route)}
## CORRECTION: {kind: StringName, type: int (OpType to put there, or the
##   type to remove), pos: Vector2i, dir: Vector2i (ZERO for remove),
##   from: Vector2i (the move's source; = pos otherwise), current_type: int
##   (what is on `pos` now, -1 when empty), gain: int, measured: bool,
##   order: int}
## A &"move" keeps the operator's facing, as moving it on the board does; if
## the facing is then wrong, the next plan shows a &"rotate".
##
## Hints are free (spec 15.17): nothing here touches score or stars.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const I18n := preload("res://src/systems/i18n.gd")

const TIER_NONE: int = 0
const TIER_BROAD: int = 1
const TIER_CELL: int = 2
const TIER_EXACT: int = 3
const TIER_SOLVED: int = 4
const TIER_LOST: int = 5

const ROUTE_NONE: StringName = &"none"
const ROUTE_SOLUTION: StringName = &"solution"
const ROUTE_CURRENT: StringName = &"current"
const ROUTE_RECOVERY: StringName = &"recovery"

const KIND_ROTATE: StringName = &"rotate"
const KIND_MOVE: StringName = &"move"
const KIND_REPLACE: StringName = &"replace"
const KIND_PLACE: StringName = &"place"
const KIND_REMOVE: StringName = &"remove"
## Tie-break order of correction kinds (smallest edit first).
const KIND_ORDER: Array[StringName] = [KIND_ROTATE, KIND_MOVE, KIND_REPLACE, KIND_PLACE, KIND_REMOVE]

## At most this many corrections are previewed per plan (plus 2 baselines).
const MAX_SIMULATIONS: int = 16
## The recovery search plays at most this many turns (see ROUTE above).
const MAX_LINE_SIMULATIONS: int = 160
## The recovery search tries at most this many arrangements per turn.
const MAX_CANDIDATES: int = 6
## The arrangement is "far" when it misses more than this share of the
## target score...
const FAR_FRACTION: float = 0.5
## ... or needs at least this many corrections.
const FAR_CORRECTIONS: int = 3

const REGION_ROW: StringName = &"row"
const REGION_COLUMN: StringName = &"column"
const REGION_AREA: StringName = &"area"


## The plan for `session`'s upcoming turn. See the class description.
## `look_ahead` false leaves next_changes as the plain arrangement comparison
## (used by the look-ahead itself, so it plans one turn ahead, never more).
static func plan(session: GameSession, look_ahead: bool = true) -> Dictionary:
	var result: Dictionary = empty_plan()
	if session == null or session.level == null or session.is_finished:
		return result
	var level: LevelData = session.level
	if not level.has_solution:
		return result
	var turn: int = session.turn_index
	result["turn"] = turn
	var last_turn: int = maxi(turn, session.turns_total - 1)
	var stored: Array = target_arrangements(level, 0, last_turn)
	if stored.size() != last_turn + 1:
		return result
	var current: Array[Dictionary] = arrangement_of(session)
	var base: GameSession = fork_session(session)
	if base == null:
		return result

	# The route: a line of arrangements that wins from here (class description).
	var stored_now: Array[Dictionary] = stored[turn]
	var line: Array = stored.slice(turn)
	var goal: Array[Dictionary] = stored_now
	var route: StringName = ROUTE_SOLUTION
	var current_line_wins: bool = true
	var current_holds: bool = false
	var played: Array[int] = [0]
	if not session.god_mode:
		var current_is_stored: bool = arrangement_key(current) == arrangement_key(stored_now)
		var current_line: Array = line.duplicate()
		current_line[0] = current
		var stored_score: int = line_score(base, line, played)
		var stored_wins: bool = stored_score >= 0
		var current_line_score: int = stored_score if current_is_stored else line_score(base, current_line, played)
		current_line_wins = current_line_score >= 0
		current_holds = stored_wins and current_line_wins and current_line_score >= stored_score
		if stored_wins:
			route = ROUTE_SOLUTION
		elif current_line_wins:
			route = ROUTE_CURRENT
			line = current_line
			goal = current
		else:
			line = _find_recovery(base, current, stored, turn, played)
			route = ROUTE_NONE if line.is_empty() else ROUTE_RECOVERY
			if not line.is_empty():
				goal = line[0]
	result["route"] = route
	result["winnable"] = route != ROUTE_NONE
	result["line_simulations"] = played[0]

	var simulations: int = 0
	var current_preview: TurnResult = _preview(base, current)
	simulations += 1
	if current_preview == null:
		return result
	var current_score: int = current_preview.score_gained
	result["current_score"] = current_score
	result["simulations"] = simulations
	if route == ROUTE_NONE:
		result["ok"] = true
		result["lost"] = true
		return result
	var target_preview: TurnResult = _preview(base, goal)
	simulations += 1
	if target_preview == null:
		return result
	var target_score: int = target_preview.score_gained
	result["ok"] = true
	result["target_score"] = target_score
	result["distance"] = maxi(0, target_score - current_score)

	var corrections: Array[Dictionary] = corrections_between(current, goal, session)
	for correction: Dictionary in corrections:
		if simulations - 2 >= MAX_SIMULATIONS:
			break
		var patched: Array[Dictionary] = apply_correction(current, correction)
		var preview: TurnResult = _preview(base, patched)
		simulations += 1
		if preview == null:
			continue
		correction["gain"] = preview.score_gained - current_score
		correction["measured"] = true
	corrections.sort_custom(_ranks_before)
	result["corrections"] = corrections
	result["simulations"] = simulations
	var solved: bool = corrections.is_empty() or (route == ROUTE_SOLUTION and current_holds)
	result["solved"] = solved
	if line.size() > 1:
		var after: Array[Dictionary] = line[1]
		var next_changes: bool = arrangement_key(current if solved else goal) != arrangement_key(after)
		if next_changes and solved and look_ahead:
			next_changes = not _held_next_turn(base, current)
		result["next_changes"] = next_changes
	if corrections.is_empty():
		return result
	var top: Dictionary = corrections[0]
	result["top"] = top
	result["path"] = _wrong_path(current_preview, top["pos"], session)
	result["region"] = _region(top["pos"], result["path"], level.grid_size)
	return result


## A plan with nothing in it (ok = false).
static func empty_plan() -> Dictionary:
	return {
		"ok": false, "solved": false, "lost": false, "winnable": false, "route": ROUTE_NONE,
		"next_changes": false, "turn": 0, "current_score": 0, "target_score": 0,
		"distance": 0, "corrections": [], "top": {},
		"region": {"kind": REGION_AREA, "rect": Rect2i(), "cell": Vector2i.ZERO},
		"path": {"cells": [], "end": &"", "type": 0, "end_cell": Vector2i.ZERO, "over": false, "pieces": false},
		"simulations": 0, "line_simulations": 0,
	}


## The tier the first Hint press shows: BROAD when far, CELL when close.
static func first_tier(p_plan: Dictionary) -> int:
	if not bool(p_plan.get("ok", false)):
		return TIER_NONE
	if bool(p_plan.get("lost", false)):
		return TIER_LOST
	if bool(p_plan.get("solved", false)):
		return TIER_SOLVED
	var target_score: int = int(p_plan.get("target_score", 0))
	var distance: int = int(p_plan.get("distance", 0))
	var corrections: Array = p_plan.get("corrections", [])
	if corrections.size() >= FAR_CORRECTIONS:
		return TIER_BROAD
	if target_score > 0 and float(distance) > float(target_score) * FAR_FRACTION:
		return TIER_BROAD
	if target_score <= 0 and corrections.size() > 1:
		return TIER_BROAD
	return TIER_CELL


## The tier after `tier` for the same plan: one step more specific, at most
## EXACT. NONE, SOLVED and LOST stay as they are.
static func next_tier(p_plan: Dictionary, tier: int) -> int:
	if tier == TIER_NONE:
		return first_tier(p_plan)
	if tier == TIER_SOLVED or tier == TIER_LOST or not bool(p_plan.get("ok", false)) \
			or bool(p_plan.get("solved", false)) or bool(p_plan.get("lost", false)):
		return first_tier(p_plan)
	return mini(TIER_EXACT, maxi(TIER_BROAD, tier + 1))


## The short screen-reader sentence for `tier` of `p_plan`, e.g.
## "Hint: row 3, column 5, an Echo facing right."
static func describe(p_plan: Dictionary, tier: int) -> String:
	match tier:
		TIER_SOLVED:
			if bool(p_plan.get("next_changes", false)):
				return I18n.t("Hint: nothing to change for this wave. Send the pulse, then ask for the hint again: the next wave needs a change.")
			return I18n.t("Hint: nothing to change for this wave. Send the pulse.")
		TIER_LOST:
			return I18n.t("Hint: no known way to win from here. Restart the level and follow the hints from the first wave.")
		TIER_NONE:
			return I18n.t("No hint for this turn.")
	var top: Dictionary = p_plan.get("top", {})
	if top.is_empty():
		return I18n.t("No hint for this turn.")
	if tier == TIER_BROAD:
		var region: Dictionary = p_plan.get("region", {})
		var rect: Rect2i = region.get("rect", Rect2i())
		var where: String = ""
		match StringName(region.get("kind", REGION_AREA)):
			REGION_ROW:
				where = I18n.t("look along row %d") % (rect.position.y + 1)
			REGION_COLUMN:
				where = I18n.t("look along column %d") % (rect.position.x + 1)
			_:
				where = I18n.t("look at rows %d to %d, columns %d to %d") % [
					rect.position.y + 1, rect.end.y, rect.position.x + 1, rect.end.x]
		var path: Dictionary = p_plan.get("path", {})
		return _broad_text(where, path)
	var pos: Vector2i = top["pos"]
	var row: int = pos.y + 1
	var column: int = pos.x + 1
	var op_type: int = int(top["type"])
	var dir: Vector2i = top["dir"]
	var faces: bool = tier == TIER_EXACT and dir != Vector2i.ZERO
	match StringName(top["kind"]):
		KIND_REMOVE:
			return I18n.t("Hint: row %d, column %d, take away the %s.") % [row, column, GameTypes.op_name(op_type)]
		KIND_ROTATE:
			if tier == TIER_EXACT:
				return I18n.t("Hint: row %d, column %d, turn the %s to face %s.") % [row, column, GameTypes.op_name(op_type), GameTypes.dir_word(dir)]
			return I18n.t("Hint: row %d, column %d, turn the %s.") % [row, column, GameTypes.op_name(op_type)]
		KIND_MOVE:
			var from: Vector2i = top["from"]
			if faces:
				return I18n.t("Hint: row %d, column %d, the %s from row %d, column %d facing %s.") % [
					row, column, GameTypes.op_name(op_type), from.y + 1, from.x + 1, GameTypes.dir_word(dir)]
			return I18n.t("Hint: row %d, column %d, the %s from row %d, column %d.") % [
				row, column, GameTypes.op_name(op_type), from.y + 1, from.x + 1]
		KIND_REPLACE:
			var current: String = GameTypes.op_name(int(top["current_type"]))
			if faces:
				return I18n.t("Hint: row %d, column %d, %s facing %s instead of the %s.") % [
					row, column, _with_article(op_type), GameTypes.dir_word(dir), current]
			return I18n.t("Hint: row %d, column %d, %s instead of the %s.") % [
				row, column, _with_article(op_type), current]
	if faces:
		return I18n.t("Hint: row %d, column %d, %s facing %s.") % [row, column, _with_article(op_type), GameTypes.dir_word(dir)]
	return I18n.t("Hint: row %d, column %d, %s.") % [row, column, _with_article(op_type)]


## The stored solution's arrangement before the pulse of `turn` (see the class
## description): [{type: int, pos: Vector2i, dir: Vector2i, order: int}],
## sorted by `order` (when the solution last placed, moved or turned it).
## Empty when the level has no solution or it cannot be applied.
static func target_arrangement(level: LevelData, turn: int) -> Array[Dictionary]:
	var all: Array = target_arrangements(level, turn, turn)
	var empty: Array[Dictionary] = []
	if all.is_empty():
		return empty
	var arrangement: Array[Dictionary] = all[0]
	return arrangement


## The stored solution's arrangement for every turn from `from_turn` to
## `to_turn` (both included), one Array[Dictionary] per turn as
## target_arrangement() describes. Empty when the level has no solution or
## one of its actions cannot be applied.
static func target_arrangements(level: LevelData, from_turn: int, to_turn: int) -> Array:
	var out: Array = []
	if level == null or not level.is_valid() or not level.has_solution or to_turn < from_turn:
		return out
	var scratch: GameSession = GameSession.create(level)
	if scratch == null:
		return out
	scratch.ignore_stock = true
	var touched: Dictionary[Vector2i, int] = {}
	var counter: int = 0
	for t: int in range(0, to_turn + 1):
		for action_value: Variant in level.solution_actions(t):
			if typeof(action_value) != TYPE_DICTIONARY:
				continue
			var action: Dictionary = action_value
			if not scratch.apply_action(action):
				return []
			counter += 1
			var key: String = "to" if str(action.get("op", "")) == "move" else "pos"
			var pos_value: Variant = LevelData.parse_pos(action.get(key))
			if pos_value != null:
				var touched_pos: Vector2i = pos_value
				touched[touched_pos] = counter
		if t < from_turn:
			continue
		var arrangement: Array[Dictionary] = []
		for op: OperatorBase in scratch.grid.operators_row_major():
			arrangement.append({"type": op.type, "pos": op.pos, "dir": op.dir, "order": touched.get(op.pos, 0)})
		arrangement.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["order"]) != int(b["order"]):
				return int(a["order"]) < int(b["order"])
			return _row_major(a["pos"], b["pos"]))
		out.append(arrangement)
	return out


## The session's operators as [{type, pos, dir, order: 0}], row-major.
static func arrangement_of(session: GameSession) -> Array[Dictionary]:
	var arrangement: Array[Dictionary] = []
	for op: OperatorBase in session.grid.operators_row_major():
		arrangement.append({"type": op.type, "pos": op.pos, "dir": op.dir, "order": 0})
	return arrangement


## A fresh session in the same state as `session` (same turn, chaos,
## collector progress and combos), rebuilt by replaying its attempt record.
## Null when the replay does not reproduce the turn (it always does for
## sessions that were played through their public methods).
static func clone_session(session: GameSession) -> GameSession:
	var copy: GameSession = GameSession.create(session.level)
	if copy == null:
		return null
	copy.god_mode = session.god_mode
	copy.ignore_stock = true
	for record: Dictionary in session.turn_records:
		if copy.is_finished:
			return null
		copy.grid.clear_operators()
		var entries: Array = record.get("arrangement", [])
		for entry: Array in entries:
			copy.grid.place(int(entry[0]), Vector2i(int(entry[1]), int(entry[2])), Vector2i(int(entry[3]), int(entry[4])))
		copy.resolve_pulse()
	if copy.turn_index != session.turn_index or copy.is_finished:
		return null
	copy.begin_plan()
	return copy


## An independent copy of `session` in its Plan phase: same level, turn,
## chaos, score, collector progress and waiting marks (spec 15.29), combos,
## attempt record and operators.
## Stock is ignored on the copy (it is only used to simulate). Null when the
## session is over. Unlike clone_session() it replays nothing, so it is cheap
## enough to branch on, and it also carries state set by the debug tools.
## It copies GameSession's fields one by one (tests/unit/test_hint_planner.gd
## checks that a fork plays on exactly like its original): a new field of
## GameSession that a pulse reads must be copied here too.
static func fork_session(session: GameSession) -> GameSession:
	if session == null or session.is_finished:
		return null
	var copy: GameSession = GameSession.create(session.level)
	if copy == null:
		return null
	copy.god_mode = session.god_mode
	copy.ignore_stock = true
	copy.entropy = session.entropy.clone()
	copy.scoring.score = session.scoring.score
	copy.scoring.turn_scores = session.scoring.turn_scores.duplicate()
	copy.turn_index = session.turn_index
	copy.combos_triggered = session.combos_triggered.duplicate()
	copy.combo_ids_triggered = session.combo_ids_triggered.duplicate()
	copy.collected_total = session.collected_total
	copy.lost_total = session.lost_total
	copy.perfect_turns = session.perfect_turns
	copy.last_result = session.last_result
	copy.turn_records = session.turn_records.duplicate()
	copy.hints_used = session.hints_used
	copy._delivered = session._delivered.duplicate()
	copy._waiting = session._waiting.duplicate()
	copy._queued_spawns = session._queued_spawns.duplicate(true)
	for op: OperatorBase in session.grid.operators_row_major():
		copy.grid.place(op.type, op.pos, op.dir)
	return copy


## Replaces the operators of `session` (a fork: stock ignored) with
## `arrangement`.
static func set_arrangement(session: GameSession, arrangement: Array[Dictionary]) -> void:
	session.grid.clear_operators()
	for entry: Dictionary in arrangement:
		session.grid.place(int(entry["type"]), entry["pos"], entry["dir"])


## One text per arrangement, the same for the same operators on the same
## cells with the same facings, whatever their order in the array.
static func arrangement_key(arrangement: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in arrangement:
		var pos: Vector2i = entry["pos"]
		var dir: Vector2i = entry["dir"]
		parts.append("%03d,%03d:%d:%d,%d" % [pos.y, pos.x, int(entry["type"]), dir.x, dir.y])
	parts.sort()
	return ";".join(parts)


## True when playing `line` from the state of `base` wins the level. `line`
## holds one arrangement per turn, starting with the upcoming one; its last
## arrangement is kept for any turns after it. `base` is not changed.
## `played[0]` (when given) is raised by the number of turns played.
static func line_wins(base: GameSession, line: Array, played: Array[int] = []) -> bool:
	return line_score(base, line, played) >= 0


## The final score of playing `line` from the state of `base` (as line_wins()),
## floored at 0, or -1 when the line does not win. The score includes the
## end-of-level bonuses, so a line that gives up points on one turn to earn the near-miss
## bonus at the end is weighed by what it finishes with.
static func line_score(base: GameSession, line: Array, played: Array[int] = []) -> int:
	if base == null or base.is_finished or base.god_mode or line.is_empty():
		return -1
	var copy: GameSession = fork_session(base)
	if copy == null:
		return -1
	var index: int = 0
	while not copy.is_finished:
		var arrangement: Array[Dictionary] = line[mini(index, line.size() - 1)]
		set_arrangement(copy, arrangement)
		copy.resolve_pulse()
		if not played.is_empty():
			played[0] += 1
		index += 1
	# A win's score is floored at 0 like the level's shown score: care points
	# (spec 15.29) can take a running score below 0, and -1 means "lost".
	return maxi(0, copy.score) if copy.outcome == GameTypes.OUTCOME_WIN else -1


## True when the next turn's plan() says "ready" for `current` kept as it
## is: `current` is played from `base` on a fork, then plan() is asked about
## the next turn with no look-ahead of its own. The level ending on this turn
## counts as held (nothing comes next).
static func _held_next_turn(base: GameSession, current: Array[Dictionary]) -> bool:
	var next: GameSession = fork_session(base)
	if next == null:
		return false
	set_arrangement(next, current)
	next.resolve_pulse()
	if next.is_finished:
		return true
	next.begin_plan()
	return bool(plan(next, false).get("solved", false))


## Every difference between `current` and `target` as a correction (gain 0,
## measured false), in the order the target introduces its cells, then the
## removals row-major. `session` gives the stock left for &"place" and
## &"replace" (see the class description), so the player can make every
## correction listed.
static func corrections_between(current: Array[Dictionary], target: Array[Dictionary], session: GameSession) -> Array[Dictionary]:
	var corrections: Array[Dictionary] = []
	var current_at: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		current_at[entry_pos] = entry
	var target_at: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in target:
		var entry_pos: Vector2i = entry["pos"]
		target_at[entry_pos] = entry
	# Operators on cells the target does not use, per type, row-major.
	var spare: Dictionary[int, Array] = {}
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		var spare_type: int = entry["type"]
		if target_at.has(entry_pos) and int(target_at[entry_pos]["type"]) == spare_type:
			continue
		if not spare.has(spare_type):
			spare[spare_type] = []
		spare[spare_type].append(entry_pos)

	var stock_left: Dictionary[int, int] = {}
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		stock_left[op_type] = session.grid.stock_remaining(op_type) if session != null else 0

	for wanted: Dictionary in target:
		var pos: Vector2i = wanted["pos"]
		var want_type: int = wanted["type"]
		var want_dir: Vector2i = wanted["dir"]
		var order: int = wanted["order"]
		if current_at.has(pos):
			var have: Dictionary = current_at[pos]
			var have_type: int = have["type"]
			var have_dir: Vector2i = have["dir"]
			if have_type == want_type:
				if have_dir != want_dir:
					corrections.append(_correction(KIND_ROTATE, want_type, pos, want_dir, pos, have_type, order))
				continue
			# A replace needs the right type in stock. Without it the wrong
			# operator goes first, and the next plan moves the right one here.
			if int(stock_left.get(want_type, 0)) > 0 or session == null:
				corrections.append(_correction(KIND_REPLACE, want_type, pos, want_dir, pos, have_type, order))
			else:
				corrections.append(_correction(KIND_REMOVE, have_type, pos, Vector2i.ZERO, pos, have_type, order))
			continue
		var sources: Array = spare.get(want_type, [])
		if not sources.is_empty():
			var from: Vector2i = _nearest(sources, pos)
			corrections.append(_correction(KIND_MOVE, want_type, pos, want_dir, from, -1, order))
		if int(stock_left.get(want_type, 0)) > 0 or sources.is_empty():
			corrections.append(_correction(KIND_PLACE, want_type, pos, want_dir, pos, -1, order))

	var removal_order: int = target.size() + 1
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		if target_at.has(entry_pos):
			continue
		corrections.append(_correction(KIND_REMOVE, int(entry["type"]), entry_pos, Vector2i.ZERO, entry_pos, int(entry["type"]), removal_order))
		removal_order += 1
	return corrections


## `arrangement` with `correction` applied (a new array; the input is kept).
static func apply_correction(arrangement: Array[Dictionary], correction: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pos: Vector2i = correction["pos"]
	var from: Vector2i = correction["from"]
	var kind: StringName = correction["kind"]
	for entry: Dictionary in arrangement:
		var entry_pos: Vector2i = entry["pos"]
		if entry_pos == pos and kind != KIND_ROTATE:
			continue
		if kind == KIND_MOVE and entry_pos == from:
			continue
		var copy: Dictionary = entry.duplicate()
		if kind == KIND_ROTATE and entry_pos == pos:
			copy["dir"] = correction["dir"]
		out.append(copy)
	if kind != KIND_REMOVE and kind != KIND_ROTATE:
		out.append({"type": int(correction["type"]), "pos": pos, "dir": correction["dir"], "order": 0})
	return out


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

static func _correction(kind: StringName, op_type: int, pos: Vector2i, dir: Vector2i, from: Vector2i, current_type: int, order: int) -> Dictionary:
	return {
		"kind": kind, "type": op_type, "pos": pos, "dir": dir, "from": from,
		"current_type": current_type, "gain": 0, "measured": false, "order": order,
	}


## Puts `arrangement` on the copy's grid (stock ignored) and previews it.
static func _preview(copy: GameSession, arrangement: Array[Dictionary]) -> TurnResult:
	set_arrangement(copy, arrangement)
	return copy.preview_pulse()


## The first winning line the recovery search finds from `base` (class
## description, ROUTE): one arrangement per remaining turn. Empty when it
## finds none within MAX_LINE_SIMULATIONS played turns. `stored` holds the
## stored arrangement of every turn from 0; `turn` is the upcoming turn.
static func _find_recovery(base: GameSession, current: Array[Dictionary], stored: Array, turn: int, played: Array[int]) -> Array:
	var per_turn: Array = []
	var current_key: String = arrangement_key(current)
	for t: int in range(turn, stored.size()):
		var options: Array = [stored[t]]
		var seen: Dictionary[String, bool] = {}
		var stored_t: Array[Dictionary] = stored[t]
		seen[arrangement_key(stored_t)] = true
		if not seen.has(current_key):
			seen[current_key] = true
			options.append(current)
		# The stored arrangements of the other turns, nearest turn first.
		for distance: int in range(1, stored.size()):
			for other: int in [t - distance, t + distance]:
				if other < 0 or other >= stored.size() or options.size() >= MAX_CANDIDATES:
					continue
				var candidate: Array[Dictionary] = stored[other]
				var key: String = arrangement_key(candidate)
				if seen.has(key):
					continue
				seen[key] = true
				options.append(candidate)
		per_turn.append(options)
	var budget: int = played[0] + MAX_LINE_SIMULATIONS
	for deviations: int in range(1, per_turn.size() + 1):
		var line: Array = []
		if _search(base, per_turn, 0, deviations, played, budget, line):
			return line
		if played[0] >= budget:
			break
	return []


## Depth-first: plays turn `index` of `per_turn` from `state` with each
## option that the `deviations` left allow (option 0 is the stored
## arrangement and costs none; every other option costs one, and all of them
## must be spent). On a win `line` holds the arrangements played.
static func _search(state: GameSession, per_turn: Array, index: int, deviations: int, played: Array[int], budget: int, line: Array) -> bool:
	var options: Array = per_turn[index]
	var turns_after: int = per_turn.size() - index - 1
	for i: int in options.size():
		var cost: int = 0 if i == 0 else 1
		if cost > deviations or deviations - cost > turns_after:
			continue
		if played[0] >= budget:
			return false
		var next: GameSession = fork_session(state)
		if next == null:
			return false
		var arrangement: Array[Dictionary] = options[i]
		set_arrangement(next, arrangement)
		next.resolve_pulse()
		played[0] += 1
		if next.is_finished:
			if next.outcome == GameTypes.OUTCOME_WIN and deviations - cost == 0:
				line.append(arrangement)
				return true
			continue
		if turns_after <= 0:
			continue
		next.begin_plan()
		if _search(next, per_turn, index + 1, deviations - cost, played, budget, line):
			line.push_front(arrangement)
			return true
	return false


static func _ranks_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["gain"]) != int(b["gain"]):
		return int(a["gain"]) > int(b["gain"])
	if int(a["order"]) != int(b["order"]):
		return int(a["order"]) < int(b["order"])
	var kind_a: int = KIND_ORDER.find(StringName(a["kind"]))
	var kind_b: int = KIND_ORDER.find(StringName(b["kind"]))
	if kind_a != kind_b:
		return kind_a < kind_b
	return _row_major(a["pos"], b["pos"])


static func _row_major(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x


## The cell of `cells` (Vector2i) nearest to `to` (Manhattan; row-major ties).
static func _nearest(cells: Array, to: Vector2i) -> Vector2i:
	var best: Vector2i = cells[0]
	var best_distance: int = absi(best.x - to.x) + absi(best.y - to.y)
	for cell: Vector2i in cells:
		var distance: int = absi(cell.x - to.x) + absi(cell.y - to.y)
		if distance < best_distance or (distance == best_distance and _row_major(cell, best)):
			best = cell
			best_distance = distance
	return best


## The particle path in `preview` that passes nearest to `cell`, preferring
## particles that are lost, then the lowest id. Cells outside the grid are cut.
static func _wrong_path(preview: TurnResult, cell: Vector2i, session: GameSession) -> Dictionary:
	var out: Dictionary = {"cells": [], "end": &"", "type": 0, "end_cell": Vector2i.ZERO, "over": false,
		"pieces": session.level != null and session.level.stars_by_pieces}
	var ends: Dictionary[int, StringName] = {}
	var end_cells: Dictionary[int, Vector2i] = {}
	var types: Dictionary[int, int] = {}
	for event: Dictionary in preview.all_events():
		var kind: StringName = event["t"]
		match kind:
			&"spawn":
				types[int(event["id"])] = int(event["type"])
			&"operate":
				var outputs: Array = event["outputs"]
				for snapshot: Dictionary in outputs:
					types[int(snapshot["id"])] = int(snapshot["type"])
			&"collect":
				ends[int(event["id"])] = &"collect"
				end_cells[int(event["id"])] = event["pos"]
			&"lost":
				ends[int(event["id"])] = StringName(event["reason"])
				end_cells[int(event["id"])] = event["pos"]
	var paths: Dictionary = preview.particle_paths()
	var ids: Array = paths.keys()
	ids.sort()
	var best_id: int = -1
	var best_score: int = 1 << 30
	for id_value: Variant in ids:
		var id: int = int(id_value)
		var trail: Array = paths[id]
		var nearest: int = 1 << 20
		for step: Vector2i in trail:
			if not session.grid.in_bounds(step):
				continue
			nearest = mini(nearest, absi(step.x - cell.x) + absi(step.y - cell.y))
		if nearest >= (1 << 20):
			continue
		var lost_rank: int = 0 if ends.get(id, &"") != &"collect" else 1
		var rank: int = nearest * 4 + lost_rank
		if rank < best_score:
			best_score = rank
			best_id = id
	if best_id < 0:
		return out
	var cells: Array[Vector2i] = []
	var best_trail: Array = paths[best_id]
	for step: Vector2i in best_trail:
		if session.grid.in_bounds(step) and (cells.is_empty() or cells[cells.size() - 1] != step):
			cells.append(step)
	out["cells"] = cells
	out["end"] = ends.get(best_id, &"")
	out["type"] = types.get(best_id, 0)
	out["end_cell"] = end_cells.get(best_id, cells[cells.size() - 1] if not cells.is_empty() else Vector2i.ZERO)
	out["over"] = out["end"] == &"collect" and _takes_over(preview, session, out["end_cell"])
	return out


## True when the Observer on `cell` would hold more than it asks once
## `preview` (a wave planned on `session`) is delivered.
static func _takes_over(preview: TurnResult, session: GameSession, cell: Vector2i) -> bool:
	for zone: Dictionary in session.zone_progress():
		var pos: Vector2i = zone["pos"]
		if pos != cell:
			continue
		var index: int = int(zone["zone_index"])
		var added: int = preview.zone_delivered[index] if index < preview.zone_delivered.size() else 0
		return GameTypes.zone_state(int(zone["delivered"]) + added, int(zone["need"])) == GameTypes.ZONE_OVER
	return false


## The BROAD region around `cell`: its row or column when the wrong path runs
## along it there, otherwise the 3x3 area around it (clamped to the grid).
static func _region(cell: Vector2i, path: Dictionary, grid_size: Vector2i) -> Dictionary:
	var cells: Array = path.get("cells", [])
	var kind: StringName = REGION_AREA
	var best: int = 1 << 20
	var nearest_index: int = -1
	for i: int in cells.size():
		var step: Vector2i = cells[i]
		var distance: int = absi(step.x - cell.x) + absi(step.y - cell.y)
		if distance < best:
			best = distance
			nearest_index = i
	if nearest_index >= 0:
		var near: Vector2i = cells[nearest_index]
		var neighbour: Vector2i = cells[nearest_index - 1] if nearest_index > 0 else (cells[1] if cells.size() > 1 else near)
		var horizontal: bool = neighbour.y == near.y and neighbour.x != near.x
		var vertical: bool = neighbour.x == near.x and neighbour.y != near.y
		if near.y == cell.y and (horizontal or near == cell):
			kind = REGION_ROW
		elif near.x == cell.x and (vertical or near == cell):
			kind = REGION_COLUMN
	var rect: Rect2i
	match kind:
		REGION_ROW:
			rect = Rect2i(0, cell.y, grid_size.x, 1)
		REGION_COLUMN:
			rect = Rect2i(cell.x, 0, 1, grid_size.y)
		_:
			var start: Vector2i = Vector2i(clampi(cell.x - 1, 0, maxi(0, grid_size.x - 3)), clampi(cell.y - 1, 0, maxi(0, grid_size.y - 3)))
			rect = Rect2i(start, Vector2i(mini(3, grid_size.x), mini(3, grid_size.y)))
	return {"kind": kind, "rect": rect, "cell": cell}


## The broad hint: "Hint: <where>." and, when the plan has a wrong path,
## where it goes wrong, as one sentence (one catalog key per ending).
static func _broad_text(where: String, path: Dictionary) -> String:
	var cells: Array = path.get("cells", [])
	if cells.is_empty():
		return I18n.t("Hint: %s.") % where
	var particle_type: int = int(path.get("type", 0))
	var particle: String = GameTypes.particle_phrase(particle_type)
	match StringName(path.get("end", &"")):
		&"collect":
			if bool(path.get("over", false)):
				# Exact rule (2026-12-17): it would get too many, never "score more".
				return I18n.t("Hint: %s, where %s particles reach an %s that would get too many.") % [where, particle, Names.OBSERVER]
			if bool(path.get("pieces", false)):
				# A level that stars by pieces hides its score (spec 15.41).
				return I18n.t("Hint: %s, where %s particles could take another way.") % [where, particle]
			return I18n.t("Hint: %s, where %s particles could score more.") % [where, particle]
		&"exit":
			return I18n.t("Hint: %s, where %s particles leave the grid.") % [where, particle]
		&"wall":
			return I18n.t("Hint: %s, where %s particles hit a %s.") % [where, particle, Names.BARRIER]
		&"rejected":
			return I18n.t("Hint: %s, where %s particles reach an %s of another type.") % [where, particle, Names.OBSERVER]
		&"timeout":
			return I18n.t("Hint: %s, where %s particles never arrive.") % [where, particle]
	return I18n.t("Hint: %s.") % where


static func _with_article(op_type: int) -> String:
	return Names.with_article(op_type)
