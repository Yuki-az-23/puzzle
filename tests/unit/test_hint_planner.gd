extends "res://tests/test_base.gd"
## HintPlanner (spec 15.17): every tier, ranking by measured gain, SOLVED,
## each kind of correction, determinism, that planning never changes the
## session, and the cost bound on the largest shipped level.
## And its promise: a goal is only shown after the rest of the level was
## played and won (a board that out-scores the stored turn but loses later
## is not "ready"), a level that can no longer be won is reported as LOST,
## every change shown can be made with the stock at hand, and a player who
## only follows the hints wins every shipped level (tests/hint_follower.gd),
## also from a spoilt board.
##
## Levels come from the shipped data at run time (whatever files exist, each
## with its stored solution), so no test depends on one level's numbers.

const HintPlanner := preload("res://src/systems/hint_planner.gd")
const HintFollower := preload("res://tests/hint_follower.gd")


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## Every shipped level that loads and has a solution.
func _levels() -> Array[LevelData]:
	var found: Array[LevelData] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if level.is_valid() and level.has_solution:
			found.append(level)
	return found


## The shipped level with the most cells (ties: the later one).
func _largest() -> LevelData:
	var best: LevelData = null
	for level: LevelData in _levels():
		if best == null or level.grid_size.x * level.grid_size.y >= best.grid_size.x * best.grid_size.y:
			best = level
	return best


## A session on `level` with the stored solution played for `turns` turns.
func _played(level: LevelData, turns: int) -> GameSession:
	var session: GameSession = GameSession.create(level)
	for t: int in turns:
		if session.is_finished:
			break
		session.apply_actions(level.solution_actions(session.turn_index))
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


func _arrangement_text(session: GameSession) -> String:
	return str(HintPlanner.arrangement_of(session))


# ----------------------------------------------------------------------------
# Tiers
# ----------------------------------------------------------------------------

func test_empty_board_on_turn_1_gets_a_hint_on_every_level() -> void:
	var levels: Array[LevelData] = _levels()
	assert_true(levels.size() > 0, "shipped levels with solutions exist")
	for level: LevelData in levels:
		var session: GameSession = GameSession.create(level)
		var plan: Dictionary = HintPlanner.plan(session)
		assert_true(plan["ok"], "level %d: a plan" % level.number)
		assert_false(plan["solved"], "level %d: an empty board is not the best known play" % level.number)
		var top: Dictionary = plan["top"]
		assert_false(top.is_empty(), "level %d: a top correction" % level.number)
		var first: int = HintPlanner.first_tier(plan)
		assert_true(first == HintPlanner.TIER_BROAD or first == HintPlanner.TIER_CELL, "level %d: the first tier is BROAD or CELL (%d)" % [level.number, first])
		var region: Dictionary = plan["region"]
		var rect: Rect2i = region["rect"]
		assert_true(rect.has_point(top["pos"]), "level %d: the region contains the hinted cell" % level.number)
		assert_true(Rect2i(Vector2i.ZERO, level.grid_size).encloses(rect), "level %d: the region is inside the grid" % level.number)


func test_each_press_goes_one_tier_further_and_stops_at_exact() -> void:
	var level: LevelData = _levels()[0]
	var plan: Dictionary = HintPlanner.plan(GameSession.create(level))
	var tier: int = HintPlanner.first_tier(plan)
	var seen: Array[int] = [tier]
	for i: int in 5:
		tier = HintPlanner.next_tier(plan, tier)
		seen.append(tier)
	assert_eq(seen[seen.size() - 1], HintPlanner.TIER_EXACT, "ends at EXACT")
	for i: int in range(1, seen.size()):
		assert_true(seen[i] >= seen[i - 1], "never less specific (%s)" % str(seen))
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_BROAD), HintPlanner.TIER_CELL)
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_CELL), HintPlanner.TIER_EXACT)
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_NONE), HintPlanner.first_tier(plan), "from hidden: the first tier")


func test_first_tier_follows_the_distance() -> void:
	var far: Dictionary = HintPlanner.empty_plan()
	far["ok"] = true
	far["target_score"] = 100
	far["distance"] = 90
	far["corrections"] = [{}]
	assert_eq(HintPlanner.first_tier(far), HintPlanner.TIER_BROAD, "most of the score missing: BROAD")
	var close: Dictionary = far.duplicate(true)
	close["distance"] = 20
	assert_eq(HintPlanner.first_tier(close), HintPlanner.TIER_CELL, "one small correction: CELL")
	var many: Dictionary = close.duplicate(true)
	many["corrections"] = [{}, {}, {}]
	assert_eq(HintPlanner.first_tier(many), HintPlanner.TIER_BROAD, "many corrections: BROAD")
	var solved: Dictionary = close.duplicate(true)
	solved["solved"] = true
	assert_eq(HintPlanner.first_tier(solved), HintPlanner.TIER_SOLVED)
	assert_eq(HintPlanner.first_tier(HintPlanner.empty_plan()), HintPlanner.TIER_NONE, "no plan: NONE")
	assert_eq(HintPlanner.next_tier(solved, HintPlanner.TIER_SOLVED), HintPlanner.TIER_SOLVED, "SOLVED stays")


func test_the_solution_arrangement_is_solved() -> void:
	for level: LevelData in _levels():
		var session: GameSession = GameSession.create(level)
		session.apply_actions(level.solution_actions(0))
		var plan: Dictionary = HintPlanner.plan(session)
		assert_true(plan["ok"], "level %d: a plan" % level.number)
		assert_true(plan["solved"], "level %d: the stored solution is solved" % level.number)
		assert_eq(HintPlanner.first_tier(plan), HintPlanner.TIER_SOLVED, "level %d" % level.number)
		assert_eq(int(plan["distance"]), 0, "level %d: no distance" % level.number)
		assert_true(HintPlanner.describe(plan, HintPlanner.TIER_SOLVED).begins_with("Hint: nothing to change for this wave. Send the pulse"), "level %d: says so" % level.number)
		assert_eq(plan["route"], HintPlanner.ROUTE_SOLUTION, "level %d: the stored line is the route" % level.number)
		assert_true(plan["winnable"], "level %d: winnable" % level.number)


func test_later_turns_are_planned_from_the_played_session() -> void:
	var checked: int = 0
	for level: LevelData in _levels():
		if level.turns < 2:
			continue
		var session: GameSession = _played(level, 1)
		if session.is_finished:
			continue
		var plan: Dictionary = HintPlanner.plan(session)
		assert_true(plan["ok"], "level %d turn 2: a plan" % level.number)
		assert_eq(int(plan["turn"]), 1, "level %d: planned for turn 2" % level.number)
		session.apply_actions(level.solution_actions(1))
		var after: Dictionary = HintPlanner.plan(session)
		assert_true(after["solved"], "level %d turn 2: the solution's next step is solved" % level.number)
		checked += 1
	assert_true(checked > 0, "some level has a second turn")


# ----------------------------------------------------------------------------
# Corrections
# ----------------------------------------------------------------------------

func test_corrections_are_ranked_by_measured_gain() -> void:
	var ranked: int = 0
	for level: LevelData in _levels():
		var plan: Dictionary = HintPlanner.plan(GameSession.create(level))
		var corrections: Array = plan["corrections"]
		for i: int in range(1, corrections.size()):
			var a: Dictionary = corrections[i - 1]
			var b: Dictionary = corrections[i]
			assert_true(int(a["gain"]) >= int(b["gain"]), "level %d: gain %d before %d" % [level.number, int(a["gain"]), int(b["gain"])])
			ranked += 1
		var top: Dictionary = plan["top"]
		for correction: Dictionary in corrections:
			assert_true(int(top["gain"]) >= int(correction["gain"]), "level %d: the top correction has the largest gain" % level.number)
	assert_true(ranked > 0, "some plan has more than one correction")


func test_correction_kinds() -> void:
	var session: GameSession = make_session()
	var target: Array[Dictionary] = [
		{"type": GameTypes.OpType.ADDER, "pos": Vector2i(1, 1), "dir": GameTypes.DIR_RIGHT, "order": 1},
		{"type": GameTypes.OpType.MULTIPLIER, "pos": Vector2i(2, 1), "dir": GameTypes.DIR_DOWN, "order": 2},
		{"type": GameTypes.OpType.SUBTRACTOR, "pos": Vector2i(3, 1), "dir": GameTypes.DIR_RIGHT, "order": 3},
		{"type": GameTypes.OpType.DIVIDER, "pos": Vector2i(4, 1), "dir": GameTypes.DIR_UP, "order": 4},
	]
	var current: Array[Dictionary] = [
		{"type": GameTypes.OpType.ADDER, "pos": Vector2i(1, 1), "dir": GameTypes.DIR_DOWN, "order": 0},      # wrong direction
		{"type": GameTypes.OpType.ADDER, "pos": Vector2i(2, 1), "dir": GameTypes.DIR_DOWN, "order": 0},      # wrong type
		{"type": GameTypes.OpType.SUBTRACTOR, "pos": Vector2i(3, 4), "dir": GameTypes.DIR_RIGHT, "order": 0}, # wrong cell
	]
	var corrections: Array[Dictionary] = HintPlanner.corrections_between(current, target, session)
	var kinds: Dictionary = {}
	for correction: Dictionary in corrections:
		var at: Vector2i = correction["pos"]
		kinds["%s@%d,%d" % [correction["kind"], at.x, at.y]] = correction
	assert_true(kinds.has("rotate@1,1"), "wrong direction: rotate (%s)" % str(kinds.keys()))
	assert_true(kinds.has("replace@2,1"), "wrong type: replace")
	assert_true(kinds.has("move@3,1"), "wrong cell: move")
	assert_eq(kinds["move@3,1"]["from"], Vector2i(3, 4), "the move starts where the operator is")
	assert_true(kinds.has("place@4,1"), "missing: place")
	assert_true(kinds.has("remove@3,4"), "extra: remove")
	assert_false(kinds.has("remove@1,1"), "a kept cell is not removed")
	# Applying a correction changes only its own cells.
	var rotated: Array[Dictionary] = HintPlanner.apply_correction(current, kinds["rotate@1,1"])
	assert_eq(rotated.size(), current.size())
	assert_eq(rotated[0]["dir"], GameTypes.DIR_RIGHT)
	var moved: Array[Dictionary] = HintPlanner.apply_correction(current, kinds["move@3,1"])
	assert_eq(moved.size(), current.size(), "a move keeps the count")
	var removed: Array[Dictionary] = HintPlanner.apply_correction(current, kinds["remove@3,4"])
	assert_eq(removed.size(), current.size() - 1)
	assert_eq(current[0]["dir"], GameTypes.DIR_DOWN, "the input is not changed")


func test_describe_names_the_cell_type_and_direction_only_when_asked() -> void:
	var level: LevelData = _levels()[0]
	var plan: Dictionary = HintPlanner.plan(GameSession.create(level))
	var top: Dictionary = plan["top"]
	var pos: Vector2i = top["pos"]
	var cell_text: String = HintPlanner.describe(plan, HintPlanner.TIER_CELL)
	var exact_text: String = HintPlanner.describe(plan, HintPlanner.TIER_EXACT)
	var broad_text: String = HintPlanner.describe(plan, HintPlanner.TIER_BROAD)
	assert_true(cell_text.begins_with("Hint: row %d, column %d" % [pos.y + 1, pos.x + 1]), cell_text)
	assert_true(cell_text.contains(GameTypes.op_name(int(top["type"]))), cell_text)
	assert_false(cell_text.contains("facing"), "CELL leaves the direction out: " + cell_text)
	assert_true(exact_text.contains("facing %s" % GameTypes.dir_name(top["dir"])), exact_text)
	assert_true(broad_text.begins_with("Hint: look"), broad_text)
	assert_false(broad_text.contains("column %d," % (pos.x + 1)) and broad_text.contains("row %d," % (pos.y + 1)), "BROAD does not give the exact cell: " + broad_text)
	assert_eq(HintPlanner.describe(HintPlanner.empty_plan(), HintPlanner.TIER_NONE), "No hint for this turn.")


# ----------------------------------------------------------------------------
# Purity, determinism, cost
# ----------------------------------------------------------------------------

func test_planning_is_deterministic_and_leaves_the_session_alone() -> void:
	for level: LevelData in _levels():
		var session: GameSession = _played(level, 1)
		if session.is_finished:
			continue
		var changes: Array[int] = [0]
		session.operators_changed.connect(func() -> void: changes[0] += 1)
		var before: String = _arrangement_text(session)
		var score: int = session.score
		var turn: int = session.turn_index
		var phase: StringName = session.phase
		var first: Dictionary = HintPlanner.plan(session)
		var second: Dictionary = HintPlanner.plan(session)
		assert_eq(str(first), str(second), "level %d: the same plan twice" % level.number)
		assert_eq(_arrangement_text(session), before, "level %d: the arrangement is unchanged" % level.number)
		assert_eq(session.score, score, "level %d: the score is unchanged" % level.number)
		assert_eq(session.turn_index, turn)
		assert_eq(session.phase, phase)
		assert_eq(session.hints_used, 0, "planning is not a hint use")
		assert_eq(changes[0], 0, "level %d: operators_changed is not emitted" % level.number)


func test_cost_is_bounded_on_the_largest_level() -> void:
	var level: LevelData = _largest()
	assert_not_null(level, "a largest level")
	if level == null:
		return
	var sessions: Array[GameSession] = [GameSession.create(level), _played(level, 1)]
	# A messy arrangement: every operator in stock on the first free cells.
	var messy: GameSession = GameSession.create(level)
	for y: int in level.grid_size.y:
		for x: int in level.grid_size.x:
			for op_type: int in GameTypes.OP_TYPE_COUNT:
				if messy.grid.stock_remaining(op_type) > 0 and messy.grid.cell_kind(Vector2i(x, y)) == GameTypes.CellKind.EMPTY and messy.get_operator(Vector2i(x, y)) == null:
					messy.place_operator(op_type, Vector2i(x, y), GameTypes.DIR_RIGHT)
	sessions.append(messy)
	for session: GameSession in sessions:
		if session.is_finished:
			continue
		var start: int = Time.get_ticks_usec()
		var plan: Dictionary = HintPlanner.plan(session)
		var elapsed_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
		assert_true(plan["ok"], "a plan")
		assert_true(int(plan["simulations"]) <= HintPlanner.MAX_SIMULATIONS + 2, "at most %d previews (%d)" % [HintPlanner.MAX_SIMULATIONS + 2, int(plan["simulations"])])
		var line_bound: int = 2 * level.turns + HintPlanner.MAX_LINE_SIMULATIONS
		assert_true(int(plan["line_simulations"]) <= line_bound, "at most %d turns played to find the route (%d)" % [line_bound, int(plan["line_simulations"])])
		# Generous for slow CI machines; on a desktop it takes a few ms.
		assert_true(elapsed_ms < 250.0, "level %d planned in %.1f ms" % [level.number, elapsed_ms])


func test_no_plan_without_a_solution_or_after_the_end() -> void:
	var session: GameSession = make_session()
	assert_false(session.level.has_solution, "the synthetic level has no solution")
	var plan: Dictionary = HintPlanner.plan(session)
	assert_false(plan["ok"])
	assert_eq(HintPlanner.first_tier(plan), HintPlanner.TIER_NONE)
	assert_false(HintPlanner.plan(null)["ok"], "null session")
	var level: LevelData = _levels()[0]
	var ended: GameSession = _played(level, level.turns + 1)
	assert_true(ended.is_finished, "the solution ends the level")
	assert_false(HintPlanner.plan(ended)["ok"], "no hint once the level is over")


func test_hints_used_is_counted_and_free() -> void:
	var level: LevelData = _levels()[0]
	var session: GameSession = GameSession.create(level)
	var score: int = session.score
	session.note_hint_used()
	session.note_hint_used()
	assert_eq(session.hints_used, 2)
	assert_eq(session.get_summary()["hints_used"], 2, "reported in the summary")
	assert_eq(session.score, score, "free")
	session.apply_actions(level.solution_actions(0))
	session.resolve_pulse()
	assert_eq(session.get_summary()["hints_used"], 2, "kept through the pulse")


# ----------------------------------------------------------------------------
# The promise: the goal still wins from here
# ----------------------------------------------------------------------------

## Three waves down row 3 to the collector on the right, which needs two of
## them; the collector at the bottom needs one. The stored solution sends
## the SECOND wave down with an Adder and takes it away again. Both ways
## score the same on that wave, so only playing the level to its end tells
## them apart.
func _detour_level() -> LevelData:
	return make_level({
		"sources": [source([0, 3], "red", "right", [1, 1, 1])],
		"collection_zones": [collector([6, 3], ["red"], 2), collector([3, 6], ["red"], 1)],
		"solution": [
			{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]},
			{"turn": 2, "actions": [{"op": "remove", "pos": [3, 3]}]},
		],
	})


func test_a_board_that_scores_as_much_but_loses_later_is_not_ready() -> void:
	var level: LevelData = _detour_level()
	var session: GameSession = GameSession.create(level)
	var first: Dictionary = HintPlanner.plan(session)
	assert_true(first["solved"], "wave 1: the empty board is the stored arrangement")
	assert_true(first["next_changes"], "wave 1: the next wave needs a change")
	assert_true(HintPlanner.describe(first, HintPlanner.TIER_SOLVED).contains("ask for the hint again"), "and the hint says so")
	session.resolve_pulse()
	session.begin_plan()
	# Wave 2 with the board still empty: the same points, but no win at the end.
	var plan: Dictionary = HintPlanner.plan(session)
	assert_true(plan["ok"], "a plan")
	assert_eq(int(plan["current_score"]), int(plan["target_score"]), "the empty board scores as much on this wave")
	assert_false(plan["solved"], "but it is not ready: the level would not be won")
	assert_eq(plan["route"], HintPlanner.ROUTE_SOLUTION)
	var top: Dictionary = plan["top"]
	assert_eq(top["kind"], HintPlanner.KIND_PLACE, "the hint shows the missing operator")
	assert_eq(top["pos"], Vector2i(3, 3))
	assert_eq(HintFollower.perform(session, top), "", "the player can do it")
	var after: Dictionary = HintPlanner.plan(session)
	assert_true(after["solved"], "then it is ready")
	assert_true(after["next_changes"], "and the wave after it needs a change again")
	session.resolve_pulse()
	session.begin_plan()
	var last: Dictionary = HintPlanner.plan(session)
	assert_false(last["solved"], "wave 3: the Adder must go")
	assert_eq(last["top"]["kind"], HintPlanner.KIND_REMOVE)
	assert_eq(HintFollower.perform(session, last["top"]), "")
	var done: Dictionary = HintPlanner.plan(session)
	assert_true(done["solved"])
	assert_false(done["next_changes"], "the last wave: nothing comes after it")
	session.resolve_pulse()
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "following the hints wins")


func test_a_missed_step_is_recovered_with_another_stored_arrangement() -> void:
	var level: LevelData = _detour_level()
	var session: GameSession = GameSession.create(level)
	# Waves 1 and 2 with an empty board: the detour was missed.
	session.resolve_pulse()
	session.resolve_pulse()
	session.begin_plan()
	var plan: Dictionary = HintPlanner.plan(session)
	assert_true(plan["ok"])
	assert_false(plan["lost"], "the last wave can still take the detour")
	assert_eq(plan["route"], HintPlanner.ROUTE_RECOVERY, "the stored line no longer wins; another order of its arrangements does")
	assert_false(plan["solved"])
	assert_eq(plan["top"]["kind"], HintPlanner.KIND_PLACE)
	assert_eq(plan["top"]["pos"], Vector2i(3, 3))
	assert_eq(HintFollower.perform(session, plan["top"]), "")
	assert_true(HintPlanner.plan(session)["solved"], "ready after the change")
	session.resolve_pulse()
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "the recovery wins")


func test_the_board_as_it_is_can_be_the_route() -> void:
	var level: LevelData = _detour_level()
	var session: GameSession = GameSession.create(level)
	# The detour one wave early: afterwards the stored line (detour on wave 2)
	# would starve the right collector, the empty board would not.
	session.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 3), GameTypes.DIR_DOWN)
	session.resolve_pulse()
	session.begin_plan()
	session.remove_operator(Vector2i(3, 3))
	var plan: Dictionary = HintPlanner.plan(session)
	assert_true(plan["ok"])
	assert_eq(plan["route"], HintPlanner.ROUTE_CURRENT, "the empty board now, the stored arrangement afterwards")
	assert_true(plan["solved"], "nothing to change")
	assert_eq(HintPlanner.first_tier(plan), HintPlanner.TIER_SOLVED)


func test_a_level_that_cannot_be_won_any_more_is_lost() -> void:
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"collection_zones": [collector([6, 3], ["red"], 2)],
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [1, 1], "dir": "right"}]}],
	})
	var session: GameSession = GameSession.create(level)
	# The first particle is sent off the grid: only one of the two is left.
	session.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 3), GameTypes.DIR_DOWN)
	session.resolve_pulse()
	session.begin_plan()
	var plan: Dictionary = HintPlanner.plan(session)
	assert_true(plan["ok"], "a plan")
	assert_true(plan["lost"], "no line wins any more")
	assert_false(plan["winnable"])
	assert_false(plan["solved"], "lost is not ready")
	assert_eq(plan["route"], HintPlanner.ROUTE_NONE)
	assert_true((plan["top"] as Dictionary).is_empty(), "it points at nothing")
	assert_eq(HintPlanner.first_tier(plan), HintPlanner.TIER_LOST)
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_LOST), HintPlanner.TIER_LOST, "LOST stays")
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_EXACT), HintPlanner.TIER_LOST, "a tier shown before goes to LOST")
	var text: String = HintPlanner.describe(plan, HintPlanner.TIER_LOST)
	assert_true(text.contains("no known way to win") and text.contains("Restart"), text)
	# In god mode nothing is ever lost.
	session.god_mode = true
	var god: Dictionary = HintPlanner.plan(session)
	assert_true(god["ok"] and not god["lost"], "god mode: the stored line is the route")


func test_a_replace_without_stock_is_a_remove_first() -> void:
	var session: GameSession = make_session({"operators_available": {"adder": 1, "subtractor": 1}})
	session.place_operator(GameTypes.OpType.ADDER, Vector2i(3, 1), GameTypes.DIR_RIGHT)
	session.place_operator(GameTypes.OpType.SUBTRACTOR, Vector2i(5, 5), GameTypes.DIR_RIGHT)
	var target: Array[Dictionary] = [
		{"type": GameTypes.OpType.SUBTRACTOR, "pos": Vector2i(3, 1), "dir": GameTypes.DIR_RIGHT, "order": 1},
	]
	var corrections: Array[Dictionary] = HintPlanner.corrections_between(HintPlanner.arrangement_of(session), target, session)
	var kinds: PackedStringArray = PackedStringArray()
	for correction: Dictionary in corrections:
		var at: Vector2i = correction["pos"]
		kinds.append("%s@%d,%d" % [correction["kind"], at.x, at.y])
		assert_ne(correction["kind"], HintPlanner.KIND_REPLACE, "no Subtractor in stock: no replace")
		assert_ne(correction["kind"], HintPlanner.KIND_PLACE, "no Subtractor in stock: no place")
	assert_true(kinds.has("remove@3,1"), "the Adder goes first (%s)" % str(kinds))
	assert_true(kinds.has("remove@5,5"), "the stray Subtractor is listed too (%s)" % str(kinds))
	# With the Adder gone, the Subtractor on the board is moved there.
	session.remove_operator(Vector2i(3, 1))
	corrections = HintPlanner.corrections_between(HintPlanner.arrangement_of(session), target, session)
	assert_eq(corrections[0]["kind"], HintPlanner.KIND_MOVE, str(corrections))
	assert_eq(corrections[0]["pos"], Vector2i(3, 1))
	assert_eq(corrections[0]["from"], Vector2i(5, 5))
	assert_eq(HintFollower.perform(session, corrections[0]), "", "and the player can make that move")
	assert_true(HintPlanner.corrections_between(HintPlanner.arrangement_of(session), target, session).is_empty(), "nothing is left to correct")


func test_a_fork_plays_on_exactly_like_its_original() -> void:
	var checked: int = 0
	for level: LevelData in _levels():
		for turns: int in mini(level.turns, 3):
			var session: GameSession = _played(level, turns)
			if session.is_finished:
				continue
			session.note_hint_used()
			var before: String = str(session.get_attempt_record())
			var fork: GameSession = HintPlanner.fork_session(session)
			assert_not_null(fork, "level %d after %d turns: a fork" % [level.number, turns])
			if fork == null:
				continue
			assert_eq(fork.phase, GameSession.PHASE_PLAN, "a fork is in its Plan phase")
			assert_eq(HintPlanner.arrangement_key(HintPlanner.arrangement_of(fork)), HintPlanner.arrangement_key(HintPlanner.arrangement_of(session)), "same operators")
			# Play the fork to its end with the stored solution.
			while not fork.is_finished:
				HintPlanner.set_arrangement(fork, HintPlanner.target_arrangement(level, fork.turn_index))
				fork.resolve_pulse()
			assert_eq(str(session.get_attempt_record()), before, "level %d: playing the fork leaves the original alone" % level.number)
			while not session.is_finished:
				session.apply_actions(level.solution_actions(session.turn_index))
				session.resolve_pulse()
			var want: Dictionary = session.get_summary()
			var got: Dictionary = fork.get_summary()
			# Stock is ignored on a fork, so the unused-operator count is the
			# only part of a summary that may differ; scores must not.
			assert_eq(str(got["turn_scores"]), str(want["turn_scores"]), "level %d forked after %d turns: the same scores" % [level.number, turns])
			assert_eq(got["outcome"], want["outcome"], "level %d: the same outcome" % level.number)
			assert_eq(got["score"], want["score"], "level %d: the same final score" % level.number)
			assert_near(float(got["chaos"]), float(want["chaos"]), "level %d: the same chaos" % level.number)
			assert_eq(str(got["zones"]), str(want["zones"]), "level %d: the same deliveries" % level.number)
			assert_eq(str(got["combo_ids"]), str(want["combo_ids"]), "level %d: the same combos" % level.number)
			assert_eq(got["hints_used"], want["hints_used"])
			assert_eq(str(fork.get_attempt_record()["turns"]), str(session.get_attempt_record()["turns"]), "level %d: the same attempt record" % level.number)
			checked += 1
	assert_true(checked > 0, "some level was forked")


func test_fork_copies_waiting() -> void:
	# Spec 15.29: two Observers, the second waiting; a fork taken after a wave
	# that left it waiting plays on with the same marks and score.
	var waiting_zone: Dictionary = collector([6, 5], ["red"], 3)
	waiting_zone["waiting"] = true
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [1, 1, 1, 1]), source([0, 5], "red", "right", [0, 0, 1, 2])],
		"collection_zones": [collector([6, 3], ["red"], 1), waiting_zone],
		"operators_available": {},
	})
	var session: GameSession = GameSession.create(level)
	session.resolve_pulse()
	session.begin_plan()
	assert_eq(session.zone_waiting(1), 1)
	var fork: GameSession = HintPlanner.fork_session(session)
	assert_not_null(fork)
	if fork == null:
		return
	assert_eq(fork.zone_waiting(1), 1, "the fork starts with the same marks")
	var fork_marks: Array[int] = []
	var marks: Array[int] = []
	while not session.is_finished:
		session.resolve_pulse()
		marks.append(session.zone_waiting(1))
	while not fork.is_finished:
		fork.resolve_pulse()
		fork_marks.append(fork.zone_waiting(1))
	assert_eq(fork_marks, marks, "the same marks wave by wave")
	assert_eq(fork.score, session.score, "the same score")
	assert_eq(fork.outcome, session.outcome)
	assert_eq(str(fork.get_summary()["zones"]), str(session.get_summary()["zones"]))


func test_line_wins_plays_the_rest_of_the_level() -> void:
	for level: LevelData in _levels():
		var session: GameSession = GameSession.create(level)
		var stored: Array = HintPlanner.target_arrangements(level, 0, level.turns - 1)
		assert_eq(stored.size(), level.turns, "level %d: one stored arrangement per turn" % level.number)
		var played: Array[int] = [0]
		assert_true(HintPlanner.line_wins(session, stored, played), "level %d: the stored line wins from the start" % level.number)
		assert_eq(played[0], level.turns, "level %d: every turn was played" % level.number)
		assert_eq(session.turn_index, 0, "level %d: the session is untouched" % level.number)
		var nothing: Array[Dictionary] = []
		if not level.allow_trivial:
			assert_false(HintPlanner.line_wins(session, [nothing]), "level %d: an empty board for every turn does not win" % level.number)


func test_following_the_hints_wins_every_level() -> void:
	var levels: Array[LevelData] = _levels()
	assert_true(levels.size() > 0, "shipped levels with solutions exist")
	for level: LevelData in levels:
		var report: Dictionary = HintFollower.play(level)
		assert_true(report["won"], "level %d: %s" % [level.number, HintFollower.summary_line(report)])


func test_following_the_hints_wins_from_a_spoilt_board_too() -> void:
	for level: LevelData in _levels():
		for seed_value: int in [1, 2]:
			var report: Dictionary = HintFollower.play(level, {"scramble": true, "seed": seed_value})
			assert_true(report["won"], "level %d, seed %d: %s" % [level.number, seed_value, HintFollower.summary_line(report)])


## Exact rule (2026-12-17): two waves down row 3 (two particles, then one) to a
## collector that asks for exactly two. The stored solution sends the second
## wave away with an Adder (it leaves the grid). The empty board on wave 2 would
## bring the collector to three of two, too many and not a win, so it is not
## "ready", the hint shows the missing Adder, and its path says where it would
## get too many.
func test_hint_ready_means_exact_win() -> void:
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [2, 1])],
		"collection_zones": [collector([6, 3], ["red"], 2)],
		"solution": [{"turn": 1, "actions": [{"op": "place", "type": "adder", "pos": [3, 3], "dir": "down"}]}],
	})
	assert_true(level.is_valid() and level.has_solution, "the level loads")
	var session: GameSession = GameSession.create(level)
	session.resolve_pulse()
	session.begin_plan()
	var plan: Dictionary = HintPlanner.plan(session)
	assert_true(plan["ok"], "a plan")
	assert_false(plan["solved"], "the empty board would deliver three of two: not ready")
	assert_eq(plan["route"], HintPlanner.ROUTE_SOLUTION)
	var top: Dictionary = plan["top"]
	assert_eq(top["kind"], HintPlanner.KIND_PLACE, "the hint shows the missing operator")
	var path: Dictionary = plan["path"]
	assert_true(bool(path["over"]), "the path ends in an Observer that would get too many")
	var text: String = HintPlanner._broad_text("row 4", path)
	assert_true(text.contains("would get too many") and not text.contains("score more"), text)
	assert_false(bool(path["pieces"]), "a score level")
	var collect: Dictionary = {"cells": [Vector2i(3, 3)], "end": &"collect", "type": 0, "over": false, "pieces": false}
	assert_true(HintPlanner._broad_text("row 4", collect).contains("could score more"))
	collect["pieces"] = true
	var pieces_text: String = HintPlanner._broad_text("row 4", collect)
	assert_eq(pieces_text, "Hint: row 4, where Amplitude circle particles could take another way.",
		"a level that stars by pieces names no score")
	assert_eq(HintFollower.perform(session, top), "", "the player can do it")
	assert_true(HintPlanner.plan(session)["solved"], "then it is ready")
	var with_adder: Array[Dictionary] = HintPlanner.arrangement_of(session)
	var empty: Array[Dictionary] = []
	assert_true(HintPlanner.line_wins(session, [with_adder] as Array), "the line with the Adder wins")
	assert_false(HintPlanner.line_wins(session, [empty] as Array), "the empty line delivers too many and does not")
	session.resolve_pulse()
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "ready means a win")


func test_the_hints_never_promise_a_win_they_cannot_keep() -> void:
	# A player who spoils the first waves (random boards, no hints) and then
	# follows the hints either wins or is told that no way to win is known.
	for level: LevelData in _levels():
		for late: int in [1, 2]:
			if late >= level.turns:
				continue
			var report: Dictionary = HintFollower.play(level, {"scramble": true, "seed": 3, "late": late})
			assert_true(bool(report["won"]) or bool(report["told_lost"]), "level %d, hints from wave %d: %s" % [level.number, late + 1, HintFollower.summary_line(report)])


## Spec 15.39 (Part F): the broad hint names where a path ends, never that
## an Observer is wrong.
func test_broad_text_never_calls_an_observer_wrong() -> void:
	for end: StringName in [&"collect", &"exit", &"wall", &"rejected", &"timeout"]:
		var text: String = HintPlanner._broad_text("row 2", {"cells": [[1, 1]], "type": 0, "end": end})
		assert_false(text.to_lower().contains("wrong"), text)
	var rejected: String = HintPlanner._broad_text("row 2", {"cells": [[1, 1]], "type": 0, "end": &"rejected"})
	assert_true(rejected.ends_with("of another type."), rejected)
