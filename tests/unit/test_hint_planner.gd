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
## And THE WAVE'S MOVES: the hint names the moves follow me plays, so a piece
## that stands idle goes to its cell before a new one comes from stock, and a
## player who follows the hints uses no more pieces than the stored line.
##
## Levels come from the shipped data at run time (whatever files exist, each
## with its stored solution), so no test depends on one level's numbers.

const HintPlanner := preload("res://src/systems/hint_planner.gd")
const HintFollower := preload("res://tests/hint_follower.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const ParCount := preload("res://src/systems/par_count.gd")

## More hints than this in one wave means they go in circles.
const HINTS_MOST: int = 40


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


## Phone audit 2026-12-22 (D2): the press after the last tier hides the hint
## (before, every further press stayed at EXACT).
func test_each_press_goes_one_tier_further_and_the_last_one_hides() -> void:
	var level: LevelData = _levels()[0]
	var plan: Dictionary = HintPlanner.plan(GameSession.create(level))
	var tier: int = HintPlanner.first_tier(plan)
	var seen: Array[int] = [tier]
	while tier != HintPlanner.TIER_NONE and seen.size() < 9:
		tier = HintPlanner.next_tier(plan, tier)
		seen.append(tier)
	assert_eq(seen[seen.size() - 1], HintPlanner.TIER_NONE, "the press after the last one hides it (%s)" % str(seen))
	assert_eq(seen[seen.size() - 2], HintPlanner.TIER_EXACT, "the last one is EXACT (%s)" % str(seen))
	for i: int in range(1, seen.size() - 1):
		assert_eq(seen[i], seen[i - 1] + 1, "one step more specific (%s)" % str(seen))
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_BROAD), HintPlanner.TIER_CELL)
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_CELL), HintPlanner.TIER_EXACT)
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_NONE), HintPlanner.first_tier(plan), "from hidden: the first tier")


func test_first_tier_follows_the_distance() -> void:
	var far: Dictionary = HintPlanner.empty_plan()
	far["ok"] = true
	far["target_score"] = 100
	far["distance"] = 90
	far["corrections"] = [{}]
	# BROAD lights a stream, so there must be one (phone audit, D3).
	far["path"]["cells"] = [Vector2i(0, 0), Vector2i(1, 0)]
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
	assert_eq(HintPlanner.next_tier(solved, HintPlanner.TIER_SOLVED), HintPlanner.TIER_NONE, "SOLVED has one thing to say: the next press hides it")


## A hint remembered from a board that was given up (a turn of the phone) is
## shown again only at a press that its plan has.
func test_the_presses_a_plan_has() -> void:
	const NONE: int = HintPlanner.TIER_NONE
	const SOLVED: int = HintPlanner.TIER_SOLVED
	const LOST: int = HintPlanner.TIER_LOST
	var steps: Array[int] = [HintPlanner.TIER_BROAD, HintPlanner.TIER_CELL, HintPlanner.TIER_EXACT]
	var to_do: Dictionary = HintPlanner.empty_plan()
	to_do["ok"] = true
	to_do["target_score"] = 100
	to_do["distance"] = 90
	to_do["corrections"] = [{}]
	var wins: Dictionary = to_do.duplicate(true)
	wins["wins"] = true
	var solved: Dictionary = HintPlanner.empty_plan()
	solved["ok"] = true
	solved["solved"] = true
	var lost: Dictionary = HintPlanner.empty_plan()
	lost["ok"] = true
	lost["lost"] = true
	for entry: Array in [["moves left", to_do, steps], ["wins already", wins, steps + [SOLVED]], ["solved", solved, [SOLVED]],
			["lost", lost, [LOST]], ["no plan", HintPlanner.empty_plan(), []]]:
		for tier: int in [NONE, HintPlanner.TIER_BROAD, HintPlanner.TIER_CELL, HintPlanner.TIER_EXACT, SOLVED, LOST, 9, -1]:
			assert_eq(HintPlanner.has_tier(entry[1], tier), (entry[2] as Array).has(tier), "%s, press %d" % [entry[0], tier])


func test_the_solution_arrangement_is_solved() -> void:
	for level: LevelData in _levels():
		var session: GameSession = GameSession.create(level)
		session.apply_actions(level.solution_actions(0))
		var plan: Dictionary = HintPlanner.plan(session)
		assert_true(plan["ok"], "level %d: a plan" % level.number)
		assert_true(plan["solved"], "level %d: the stored solution is solved" % level.number)
		assert_eq(HintPlanner.first_tier(plan), HintPlanner.TIER_SOLVED, "level %d" % level.number)
		assert_eq(int(plan["distance"]), 0, "level %d: no distance" % level.number)
		assert_true(HintPlanner.describe(plan, HintPlanner.TIER_SOLVED).begins_with("Hint: nothing to change. Send the pulse" if level.turns == 1 else "Hint: nothing to change for this wave. Send the pulse"), "level %d: says so" % level.number)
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
			# The wave's moves first, of them those on a running stream
			# (test_hint_light), then by gain.
			assert_true(bool(a["needed"]) or not bool(b["needed"]), "level %d: a move of the wave after another way" % level.number)
			if a["needed"] != b["needed"]:
				continue
			assert_true(bool(a["on_stream"]) or not bool(b["on_stream"]), "level %d: a change on a stream after one off it" % level.number)
			if a["on_stream"] == b["on_stream"]:
				assert_true(int(a["gain"]) >= int(b["gain"]), "level %d: gain %d before %d" % [level.number, int(a["gain"]), int(b["gain"])])
			ranked += 1
		var top: Dictionary = plan["top"]
		assert_true(bool(top["needed"]), "level %d: the top correction is a move of the wave" % level.number)
		for correction: Dictionary in corrections:
			if correction["needed"] == top["needed"] and correction["on_stream"] == top["on_stream"]:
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
	assert_eq(HintPlanner.describe(HintPlanner.empty_plan(), HintPlanner.TIER_NONE), "No hint for this wave.")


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
# The wave's moves: no piece too many
# ----------------------------------------------------------------------------

## Wave 2 of a level whose wave 1 runs in row 1, where a Kin on (4, 1) turned
## it down to the Observer; row 1 is an empty lane now and row 3 runs, and
## with `both` a second stream in row 6, to an Observer of its own.
func _after_wave_1(wave_2: Array, both: bool = false) -> GameSession:
	var sources: Array = [source([0, 1], "red", "right", [1, 0]), source([0, 3], "red", "right", [0, 1])]
	var collectors: Array = [collector([4, 5], ["red"], 2)]
	if both:
		sources.append(source([6, 6], "red", "left", [0, 1]))
		collectors.append(collector([5, 0], ["red"], 1))
	var level: LevelData = make_level({
		"sources": sources, "collection_zones": collectors, "operators_available": {"adder": 3},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [4, 1], "dir": "down"}]}, {"turn": 1, "actions": wave_2}],
	})
	assert_true(level.is_valid() and level.has_solution, "the level loads: %s" % str(level.errors))
	return _played(level, 1)


## Second round of the phone audit: the hint asked for a second Kin on the
## running stream while the first one stood idle in the lane before. The move
## and the placement fill the same cell, and only the move is a move of the
## wave: a new piece leaves the old one over.
func test_an_idle_piece_moves_before_a_new_one_comes() -> void:
	var session: GameSession = _after_wave_1([{"op": "move", "from": [4, 1], "to": [4, 3]}])
	assert_true(session.stock_remaining(ADDER) > 0, "a new Kin could be placed")
	var plan: Dictionary = HintPlanner.plan(session)
	var top: Dictionary = plan["top"]
	assert_eq([top["kind"], top["from"], top["pos"]], [HintPlanner.KIND_MOVE, Vector2i(4, 1), Vector2i(4, 3)], "the idle Kin goes to the running stream")
	assert_true(plan["path"]["into"] and plan["path"]["idle"], "no stream runs where it stands: the one it goes into is lit")
	assert_eq(HintFollower.perform(session, top), "")
	assert_true(HintPlanner.plan(session)["solved"], "one move, and the wave is ready")
	assert_eq(session.operators_placed().size(), 1, "with one piece on the board")


## A wave that needs one piece more than the board has: the new one is a move
## of the wave too, and it lies on a running stream, so it comes first; the
## idle piece then goes to the cell that is left for it.
func test_a_new_piece_comes_first_only_where_the_wave_needs_one_more() -> void:
	var session: GameSession = _after_wave_1([{"op": "move", "from": [4, 1], "to": [5, 6]}, {"op": "rotate", "pos": [5, 6], "dir": "up"},
		{"op": "place", "type": "adder", "pos": [4, 3], "dir": "down"}], true)
	var said: Array = []
	for step: int in HINTS_MOST:
		var plan: Dictionary = HintPlanner.plan(session)
		if bool(plan["solved"]):
			break
		assert_true(HintPlanner.has_stream(plan), "a stream is lit")
		said.append([plan["top"]["kind"], plan["top"]["pos"], plan["path"]["into"]])
		assert_eq(HintFollower.perform(session, plan["top"]), "")
		assert_true(session.operators_placed().size() <= 2, "never more than the two of the goal")
	assert_eq(said, [[HintPlanner.KIND_PLACE, Vector2i(4, 3), false], [HintPlanner.KIND_MOVE, Vector2i(5, 6), true],
		[HintPlanner.KIND_ROTATE, Vector2i(5, 6), false]])


## A goal cell that holds another type, with a piece of the right type idle
## elsewhere: the wrong one goes, the idle one comes. A swap from stock would
## leave the idle one over.
func test_an_idle_piece_goes_before_a_swap_from_stock() -> void:
	var session: GameSession = make_session({"operators_available": {"adder": 2, "subtractor": 2}})
	session.place_operator(ADDER, Vector2i(3, 1), RIGHT)
	session.place_operator(SUBTRACTOR, Vector2i(5, 5), RIGHT)
	var target: Array[Dictionary] = [{"type": SUBTRACTOR, "pos": Vector2i(3, 1), "dir": RIGHT, "order": 1}]
	var said: Array = []
	for step: int in HINTS_MOST:
		var moves: Array[Dictionary] = _moves_of(HintPlanner.corrections_between(HintPlanner.arrangement_of(session), target, session))
		if moves.is_empty():
			break
		said.append([moves[0]["kind"], moves[0]["from"], moves[0]["pos"]])
		assert_eq(HintFollower.perform(session, moves[0]), "")
	assert_eq(said, [[HintPlanner.KIND_REMOVE, Vector2i(3, 1), Vector2i(3, 1)], [HintPlanner.KIND_MOVE, Vector2i(5, 5), Vector2i(3, 1)]])


## The corrections that are moves of the wave.
func _moves_of(corrections: Array[Dictionary]) -> Array[Dictionary]:
	return corrections.filter(func(correction: Dictionary) -> bool: return bool(correction["needed"]))


## True when `correction` is one of `steps` (FollowPlan.steps()): a turn is a
## rotate there, and a swap is a removal and a placement.
func _is_a_step(correction: Dictionary, steps: Array[Dictionary]) -> bool:
	var kind: StringName = correction["kind"]
	var wanted: Array[StringName] = [kind]
	if kind == HintPlanner.KIND_ROTATE:
		wanted = [FollowPlan.KIND_TURN]
	elif kind == HintPlanner.KIND_REPLACE:
		wanted = [FollowPlan.KIND_REMOVE, FollowPlan.KIND_PLACE]
	for want: StringName in wanted:
		var found: bool = false
		for step: Dictionary in steps:
			found = found or (step["kind"] == want and step["pos"] == correction["pos"] and step["from"] == correction["from"])
		if not found:
			return false
	return true


## Every level, every wave of its stored line, every hint until the wave is
## ready: the change the hint names is one that follow me plays on the same
## board, so the two never say different things of one piece.
func test_the_hint_names_the_moves_follow_me_plays() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var checked: int = 0
	for level: LevelData in _levels():
		var session: GameSession = GameSession.create(level)
		while not session.is_finished:
			var goal: Array[Dictionary] = HintPlanner.target_arrangement(level, session.turn_index)
			for step: int in HINTS_MOST:
				var plan: Dictionary = HintPlanner.plan(session)
				if bool(plan["solved"]) or bool(plan["lost"]) or not bool(plan["ok"]):
					break
				var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), goal, session)
				if not _is_a_step(plan["top"], steps):
					problems.append("L%d wave %d, hint %d: %s %s to %s" % [level.number, session.turn_index + 1, step + 1, plan["top"]["kind"], plan["top"]["from"], plan["top"]["pos"]])
				checked += 1
				if not HintFollower.perform(session, plan["top"]).is_empty():
					problems.append("L%d wave %d, hint %d cannot be done" % [level.number, session.turn_index + 1, step + 1])
					break
			session.resolve_pulse()
			if not session.is_finished:
				session.begin_plan()
	assert_true(checked > 300, "%d hints were looked at" % checked)
	assert_true(problems.is_empty(), "%d: %s" % [problems.size(), "; ".join(problems.slice(0, 12))])


## How many pieces of each type `arrangement` has (index = OpType).
func _type_counts(arrangement: Array[Dictionary]) -> Array[int]:
	var counts: Array[int] = [0, 0, 0, 0]
	for entry: Dictionary in arrangement:
		counts[int(entry["type"])] += 1
	return counts


## Spoilt boards of every level, on a wave of its stored line: whichever of the
## wave's moves is made next, it is one of follow me's, the last one ends on
## the goal, and on the way there are never more pieces of a type than the
## board had or the goal has.
func test_the_wave_s_moves_end_on_the_goal_in_any_order() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var made: int = 0
	for level: LevelData in _levels():
		for seed_value: int in [1, 2, 3]:
			rng.seed = level.number * 100 + seed_value
			var session: GameSession = _played(level, rng.randi_range(0, level.turns - 1))
			HintFollower.scramble_board(session, rng)
			var goal: Array[Dictionary] = HintPlanner.target_arrangement(level, session.turn_index)
			var had: Array[int] = _type_counts(HintPlanner.arrangement_of(session))
			var wanted: Array[int] = _type_counts(goal)
			var where: String = "level %d, wave %d, seed %d" % [level.number, session.turn_index + 1, seed_value]
			for step: int in HINTS_MOST:
				var corrections: Array[Dictionary] = HintPlanner.corrections_between(HintPlanner.arrangement_of(session), goal, session)
				if corrections.is_empty():
					break
				var moves: Array[Dictionary] = _moves_of(corrections)
				assert_false(moves.is_empty(), "%s: no move among %d corrections" % [where, corrections.size()])
				if moves.is_empty():
					break
				var move: Dictionary = moves[rng.randi_range(0, moves.size() - 1)]
				assert_true(_is_a_step(move, FollowPlan.steps(HintPlanner.arrangement_of(session), goal, session)), "%s: the %s %s to %s is none of follow me's" % [where, move["kind"], move["from"], move["pos"]])
				assert_eq(HintFollower.perform(session, move), "", where)
				var now: Array[int] = _type_counts(HintPlanner.arrangement_of(session))
				for op_type: int in GameTypes.OP_TYPE_COUNT:
					assert_true(now[op_type] <= maxi(had[op_type], wanted[op_type]), "%s: a %s too many" % [where, GameTypes.op_name(op_type)])
				made += 1
			assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), goal), "%s: the goal is reached" % where)
	assert_true(made > 500, "%d moves were made" % made)


## Levels 1-10 star by pieces. The stored board with any one of its pieces on
## any wrong cell: the hints are followed until the board is ready (the
## Observer then says "tap me"), and the try still ends with every star.
func test_a_piece_on_a_wrong_cell_costs_no_star() -> void:
	var starts: int = 0
	var problems: PackedStringArray = PackedStringArray()
	for level: LevelData in _levels():
		if not level.stars_by_pieces:
			continue
		var goal: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
		for off: int in goal.size():
			for index: int in level.grid_size.x * level.grid_size.y:
				var at: Vector2i = Vector2i(index % level.grid_size.x, index / level.grid_size.x)
				var session: GameSession = GameSession.create(level)
				var stands: bool = true
				for i: int in goal.size():
					stands = stands and session.place_operator(int(goal[i]["type"]), at if i == off else goal[i]["pos"], goal[i]["dir"])
				if not stands or session.would_win(session.preview_pulse()):
					continue
				starts += 1
				var said: PackedStringArray = PackedStringArray()
				for step: int in HINTS_MOST:
					var plan: Dictionary = HintPlanner.plan(session)
					if session.would_win(session.preview_pulse()) or bool(plan["solved"]) or bool(plan["lost"]):
						break
					said.append("%s %s to %s" % [plan["top"]["kind"], plan["top"]["from"], plan["top"]["pos"]])
					assert_eq(HintFollower.perform(session, plan["top"]), "")
				session.resolve_pulse()
				if session.stars != 3:
					problems.append("L%d, piece on %s: %s: %d stars with %d pieces" % [level.number, at, ", ".join(said), session.stars, session.pieces_used()])
	assert_true(starts > 200, "%d starts" % starts)
	assert_true(problems.is_empty(), "%d of %d: %s" % [problems.size(), starts, "; ".join(problems.slice(0, 8))])


## The stored board with one piece too many on any free cell: the hint takes
## it away before it says that the wave is ready.
func test_a_piece_too_many_is_taken_away_before_ready() -> void:
	var starts: int = 0
	for level: LevelData in _levels():
		if not level.stars_by_pieces:
			continue
		var goal: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
		for index: int in level.grid_size.x * level.grid_size.y:
			var at: Vector2i = Vector2i(index % level.grid_size.x, index / level.grid_size.x)
			var session: GameSession = GameSession.create(level)
			for entry: Dictionary in goal:
				session.place_operator(int(entry["type"]), entry["pos"], entry["dir"])
			if not session.place_operator(ADDER, at, RIGHT):
				continue
			starts += 1
			for step: int in HINTS_MOST:
				var plan: Dictionary = HintPlanner.plan(session)
				if bool(plan["solved"]) or bool(plan["lost"]):
					break
				assert_eq(HintFollower.perform(session, plan["top"]), "")
			session.resolve_pulse()
			assert_eq(session.stars, 3, "level %d, one more on %s: 3 stars" % [level.number, at])
	assert_true(starts > 80, "%d starts" % starts)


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
	assert_eq(HintPlanner.next_tier(plan, HintPlanner.TIER_LOST), HintPlanner.TIER_NONE, "LOST has one thing to say: the next press hides it")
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


## With every star, and never with more pieces on the board at a pulse than
## the stored line has (levels 12, 13 and 16 had one more, second round of the
## phone audit).
func test_following_the_hints_wins_every_level() -> void:
	var levels: Array[LevelData] = _levels()
	assert_true(levels.size() > 0, "shipped levels with solutions exist")
	for level: LevelData in levels:
		var report: Dictionary = HintFollower.play(level)
		assert_true(report["won"], "level %d: %s" % [level.number, HintFollower.summary_line(report)])
		assert_eq(int(report["stars"]), 3, "level %d: 3 stars" % level.number)
		assert_true(int(report["pieces"]) <= ParCount.of_solution(level), "level %d: %s" % [level.number, HintFollower.summary_line(report)])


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
