extends "res://tests/test_base.gd"
## MissedPattern (spec 15.17): the "A pattern to try" block of the result
## screen. An attempt that does nothing misses a pattern on every level; a
## 3-star play misses none; the texts name operators, combos and waves but
## never a cell or a direction; AttemptAnalysis carries the result.
##
## Levels come from the shipped data at run time. The broad checks play many
## spoilt versions of every level's stored solution (_spoilt_attempts()) and
## ask every 1- or 2-star WIN and every FAILURE for its pattern; a few tests
## use the exact spoilt plays of fixed boards that once had no pattern (the
## corner board and the old boards of levels 7-9, _old_boards())
## (the fallback kinds: perfect turn, denser particles, fewer operators) and
## the plans of levels 46 and 57 (the old 12 and 19) that their _design notes describe.

const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const HintFollower := preload("res://tests/hint_follower.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")

## Levels where no spoilt play of the generator below wins with 1 or 2 stars.
## A level that stops yielding one must be added here, with its reason, by
## hand.
## 1 First Pulse: it requires every particle (3 of 3), so its only win is
## the full line, 3 stars; a Kin one pulse late fails. (46 Double Time was here: its 1-star win, its _design's "one
## synced turn plus 2 from an unsynced turn", needs a turn arrangement the
## stored solution never uses, so the generator now also plays each level's
## _design_note_plans(). 57 Hot and Cold (the old 19) was here until the generator learnt
## to exchange two operators for one turn; since its redesign of 2026-12-02
## its 2-star win is the _design's line that holds a board, in
## _design_note_plans().)
## 32 Clean Cut (the old 6; spec 15.38): par 2 = stock, so no spare operator, and its
## only wins are the Kin-Tide chain in either of two rows, both 340 points,
## 3 stars (its _design's slack: 7 one-move wins, all 340).
## 2 Downstream, 3 Full Circle and 7 Shortcut (the first stretch, first world
## Task 6.2; stars by pieces): the stock is the best count (1, 1 and 2 Kins),
## so no win can use a spare Kin and every win is 3 stars.
## The practice levels 18, 21, 22, 26, 27, 28, 30, 33, 42 and 43 (spec 15.40,
## 2026-12-12; 64-level numbering, first world Task 6.1): small
## boards built so that a board one move off the stored line loses (their
## _design's slack: 0 or 1 static or one-move winners), so the generator's
## spoilt attempts reach no 1- or 2-star win there. The wins it does find on
## them all have a pattern (the loop above).
## 2026-12-17 (first world, task 1.5): levels 38-64 now ask exactly what the stored
## line delivers (required = delivered), so a line that delivers less no longer
## wins and the sub-three-star wins of 41, 44, 45, 46, 48, 50, 53 and 64 are gone
## (46's _design 1-star plan too). Their redesign, and these entries, go with project 2.
## 59 and 61 joined on 2026-12-17 (their spoilt wins delivered surplus too); 57 keeps
## its design-note win, see _design_note_plans(). (64-level numbering, Task 6.1.)
const NO_SUB_THREE_STAR_WIN: Array[int] = [1, 2, 3, 7, 18, 21, 22, 26, 27, 28, 30, 32, 33, 41, 42, 43, 44, 45, 46, 48, 50, 53, 59, 61, 64]
## The generator's failures that get no pattern ({}, MissedPattern header
## "WHEN {} IS STILL POSSIBLE"), as "level N, how". None today: the old level 7
## failures that tie every turn and lose only on the final chaos get the
## "balance" pattern (test_a_chaos_only_failure_gets_the_balance_pattern).
## A failure that lands here needs its reason, by hand.
## 2026-12-17 (exact rule): two level 57 failures play every turn as well as the
## best known play and keep chaos inside the zone, and lose only because the
## waiting Observer got 25 of 19, too many. No pattern of the best known play
## shows that; the "too_many" mistake row says why, so {} is the honest answer.
## The first stretch (first world Task 6.2) has three such failures, for the
## same reason: on 8 Two Homes the second Kin one cell up keeps facing right
## and sends the 2 into the Observer that asks 3 (5 of 3); on 9 Open Field
## the bottom Kin not turned to the left sends the 2 on to the Observer that
## asks 3 (5 of 3). One wave, no combo and no gauge: no pattern shows it.
const EMPTY_PATTERN_FAILURES: Array[String] = [
	"level 8, action 1 of turn 0 moved by (0, -1)",
	"level 9, drop action 5 of turn 0",
	"level 9, action 5 of turn 0 facing right",
	"level 57, action 2 of turn 3 as divider",
	"level 57, turn 3 played with the arrangement of turn 1",
]
## Levels where some spoilt FAILURE gets a pattern without points: the
## attempt outscored the best known play on the turns where the pattern is
## short (MissedPattern header, "0 points"). 61 High Water (the old 22): wave 1 played
## with wave 2's board (the Tide in front of the red Emitter, not the blue
## one) keeps the twelve Frequency, scores more than the best known play on
## that wave and ends one past the zone. (57 Hot and Cold was here until its
## redesign of 2026-12-02; its line that never moves the Echo onto Frequency
## still is such a failure, test_a_failure_that_outscored_the_best_play_gets_a_pattern_without_points,
## but the generator no longer makes it.) A new level here needs its reason,
## by hand.
## 45 joined on 2026-12-17 (required = delivered, task 1.5).
const ZERO_POINT_FAILURE_LEVELS: Array[int] = [45, 61]
## At most this many wins of the "spare operator" kind are kept per level
## (there are hundreds on some levels, all of the same kind).
const MAX_SPARE_WINS: int = 4
const DIRECTIONS: Array[String] = ["up", "right", "down", "left"]
const TYPES: Array[String] = ["adder", "subtractor", "multiplier", "divider"]


func _levels() -> Array[LevelData]:
	var found: Array[LevelData] = []
	for n: int in shipped_levels():
		var path: String = level_path(n)
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if level.is_valid() and level.has_solution:
			found.append(level)
	return found


## Pulses with an empty board until the level ends.
func _idle(level: LevelData) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## Plays the stored solution to the end.
func _solved(level: LevelData) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		session.apply_actions(level.solution_actions(session.turn_index))
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## No cell ("row 3", "column 5", "cell", "[2, 4]", "x=2") and no direction
## in `text`.
func _assert_no_spoiler(text: String, context: String) -> void:
	var lower: String = text.to_lower()
	for word: String in ["row ", "column ", "facing", " left", " right", " up.", " down", "(", "[", "x=", "y="]:
		assert_false(lower.contains(word), "%s: no '%s' in '%s'" % [context, word.strip_edges(), text])
	# Nor a word a newcomer does not know (mobile audit G6).
	for word: String in ["turn ", "turns", "density", "operator", "best known", "attempt", "arrangement"]:
		assert_false(lower.contains(word), "%s: no '%s' in '%s'" % [context, word.strip_edges(), text])
	var cells: RegEx = RegEx.create_from_string("\\b(rows?|columns?|cells?|north|south|east|west)\\b|[\\[(]\\s*\\d")
	var found: RegExMatch = cells.search(lower)
	assert_true(found == null, "%s: no '%s' in '%s'" % [context, found.get_string() if found != null else "", text])


# ----------------------------------------------------------------------------
# Spoilt plays of the stored solution
# ----------------------------------------------------------------------------

## The stored solution as {turn: Array of actions} (turns without actions
## left out).
func _base_plan(level: LevelData) -> Dictionary:
	var plan: Dictionary = {}
	for turn: int in level.turns:
		var actions: Array = level.solution_actions(turn)
		if not actions.is_empty():
			plan[turn] = actions.duplicate(true)
	return plan


## Plays `plan`; an action that no longer fits the board is skipped, the
## others are made (a player who misses one step still makes the rest).
func _play_plan(level: LevelData, plan: Dictionary) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		var actions: Array = plan.get(session.turn_index, [])
		for action: Variant in actions:
			session.apply_action(action)
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## Spoilt versions of the stored solution: [[how: String, plan: Dictionary]].
## Each single action dropped; all actions of one turn dropped (no re-plan:
## the turn keeps the arrangement before it); one turn's actions made a turn
## late; each placed or turned operator facing each other way; each placed
## operator of each other type, and moved one cell each way; every pair of
## dropped actions.
func _spoilt_plans(level: LevelData) -> Array:
	var base: Dictionary = _base_plan(level)
	var out: Array = []
	var singles: Array = []
	for turn: int in base:
		var actions: Array = base[turn]
		for i: int in actions.size():
			singles.append([turn, i])
			var dropped: Dictionary = base.duplicate(true)
			(dropped[turn] as Array).remove_at(i)
			out.append(["drop action %d of turn %d" % [i, turn], dropped])
			var action: Dictionary = actions[i]
			if action.has("dir"):
				for dir: String in DIRECTIONS:
					if dir != str(action["dir"]):
						var turned: Dictionary = base.duplicate(true)
						(turned[turn][i] as Dictionary)["dir"] = dir
						out.append(["action %d of turn %d facing %s" % [i, turn, dir], turned])
			if str(action.get("op", "")) == "place":
				for type_name: String in TYPES:
					if type_name != str(action["type"]):
						var retyped: Dictionary = base.duplicate(true)
						(retyped[turn][i] as Dictionary)["type"] = type_name
						out.append(["action %d of turn %d as %s" % [i, turn, type_name], retyped])
				var pos: Array = action["pos"]
				for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var moved: Dictionary = base.duplicate(true)
					(moved[turn][i] as Dictionary)["pos"] = [int(pos[0]) + offset.x, int(pos[1]) + offset.y]
					out.append(["action %d of turn %d moved by %s" % [i, turn, offset], moved])
		var skipped: Dictionary = base.duplicate(true)
		skipped.erase(turn)
		out.append(["no re-plan on turn %d" % turn, skipped])
		var late: Dictionary = base.duplicate(true)
		late.erase(turn)
		var later: Array = (late.get(turn + 1, []) as Array).duplicate(true)
		var merged: Array = actions.duplicate(true)
		merged.append_array(later)
		late[turn + 1] = merged
		out.append(["turn %d re-planned a turn late" % turn, late])
	for a: int in singles.size():
		for b: int in range(a + 1, singles.size()):
			var both: Dictionary = base.duplicate(true)
			var first: Array = singles[a]
			var second: Array = singles[b]
			# Remove the later index first so the earlier one still points right.
			(both[second[0]] as Array).remove_at(int(second[1]))
			(both[first[0]] as Array).remove_at(int(first[1]))
			out.append(["drop actions %s and %s" % [str(first), str(second)], both])
	return out


## The stored solution's arrangement on each turn it plays, as
## GameSession turn records give them ([[op_type, x, y, dir_x, dir_y], ...]).
func _base_arrangements(level: LevelData) -> Array:
	var arrangements: Array = []
	for record: Dictionary in _solved(level).turn_records:
		arrangements.append((record["arrangement"] as Array).duplicate(true))
	return arrangements


## Plays turn by turn towards `arrangements` (one per turn; later turns keep
## the last one): before each pulse, removes every operator that is not in
## that turn's arrangement and places every one that is missing. An action
## that does not fit is skipped.
func _play_arrangements(level: LevelData, arrangements: Array) -> GameSession:
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		if session.turn_index < arrangements.size():
			var target: Array = arrangements[session.turn_index]
			var wanted: Array[String] = []
			for entry: Variant in target:
				wanted.append(str(entry))
			var have: Array[String] = []
			for op: OperatorBase in session.operators_placed():
				var entry: Array = [op.type, op.pos.x, op.pos.y, op.dir.x, op.dir.y]
				have.append(str(entry))
				if not wanted.has(str(entry)):
					session.apply_action({"op": "remove", "pos": [op.pos.x, op.pos.y]})
			for entry_value: Variant in target:
				var entry: Array = entry_value
				if not have.has(str(entry)):
					session.apply_action({"op": "place", "type": int(entry[0]), "pos": [int(entry[1]), int(entry[2])],
						"dir": Vector2i(int(entry[3]), int(entry[4]))})
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## Spoilt plays built from whole arrangements: [[how, arrangements]]. Two
## operators of one turn exchanged (type and facing) for that turn only, back
## on the next; and one turn's arrangement replaced by another turn's (a
## synced turn played unsynced, or the other way round).
func _spoilt_arrangements(level: LevelData) -> Array:
	var base: Array = _base_arrangements(level)
	var out: Array = []
	for turn: int in base.size():
		var arrangement: Array = base[turn]
		for a: int in arrangement.size():
			for b: int in range(a + 1, arrangement.size()):
				var first: Array = arrangement[a]
				var second: Array = arrangement[b]
				if int(first[0]) == int(second[0]) and int(first[3]) == int(second[3]) and int(first[4]) == int(second[4]):
					continue
				var swapped: Array = arrangement.duplicate(true)
				swapped[a] = [second[0], first[1], first[2], second[3], second[4]]
				swapped[b] = [first[0], second[1], second[2], first[3], first[4]]
				var plan: Array = base.duplicate(true)
				plan[turn] = swapped
				out.append(["operators %d and %d exchanged on turn %d" % [a, b, turn], plan])
		for other: int in base.size():
			if other != turn and str(base[other]) != str(arrangement):
				var plan: Array = base.duplicate(true)
				plan[turn] = (base[other] as Array).duplicate(true)
				out.append(["turn %d played with the arrangement of turn %d" % [turn, other], plan])
	return out


## Plans a level's own _design note describes as a 1- or 2-star win, which
## no single-action change of the stored solution reaches:
## [[how: String, plan: Dictionary, stars: int]] ([] for other levels).
## _spoilt_attempts() plays them too, so the generator covers them.
func _design_note_plans(level: LevelData) -> Array:
	if level.number == 57:
		# Hot and Cold: its _design's "A B A B" line: Tide + Prism, Echo + Prism,
		# Tide + Prism, Echo + Prism (1200 points, 2 stars). 2026-12-17 (exact
		# rule): the earlier note plan ("Echo on Frequency for pulse 3 only")
		# delivered more blue than the Observer now asks and so no longer wins;
		# this line delivers exactly 30 and 19 (found by playing every
		# arrangement of the two cells).
		return [["the design-note plan (Tide and Prism, Echo and Prism, alternating)", {
			0: [{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"},
				{"op": "place", "type": "divider", "pos": [4, 7], "dir": "up"}],
			1: [{"op": "remove", "pos": [1, 1]},
				{"op": "place", "type": "multiplier", "pos": [1, 1], "dir": "up"}],
			2: [{"op": "remove", "pos": [1, 1]},
				{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"}],
			3: [{"op": "remove", "pos": [1, 1]},
				{"op": "place", "type": "multiplier", "pos": [1, 1], "dir": "up"}],
		}, 2]]
	# 37 Double Time's "one synced turn plus 2" 1-star plan won only while the Observer
	# asked less than the line delivers; since 2026-12-17 (required = delivered) it
	# does not win, so it is no longer played.
	return []


## Every attempt the generator makes from the stored solution:
## [{how: String, attempt: get_attempt_record()}]: the _spoilt_plans(), the
## _spoilt_arrangements(), then a spare operator on turn 0 (any type, any
## cell where it can be placed, kept to MAX_SPARE_WINS wins), and, when all
## of those find no 1- or 2-star win, a hint follower that starts a wave late
## on a spoilt board (HintFollower, three seeds); last, the level's
## _design_note_plans().
func _spoilt_attempts(level: LevelData) -> Array[Dictionary]:
	var attempts: Array[Dictionary] = []
	for entry: Variant in _spoilt_plans(level):
		var spoilt: Array = entry
		attempts.append({"how": str(spoilt[0]), "attempt": _play_plan(level, spoilt[1]).get_attempt_record()})
	for entry: Variant in _spoilt_arrangements(level):
		var spoilt: Array = entry
		attempts.append({"how": str(spoilt[0]), "attempt": _play_arrangements(level, spoilt[1]).get_attempt_record()})
	var wins: Array[Dictionary] = []
	for found: Dictionary in attempts:
		_keep_win(wins, str(found["how"]), found["attempt"])
	var base: Dictionary = _base_plan(level)
	var spare_wins: int = 0
	for type_name: String in TYPES:
		for y: int in level.grid_size.y:
			for x: int in level.grid_size.x:
				if spare_wins >= MAX_SPARE_WINS:
					break
				var plan: Dictionary = base.duplicate(true)
				var first_turn: Array = (plan.get(0, []) as Array).duplicate(true)
				first_turn.append({"op": "place", "type": type_name, "pos": [x, y], "dir": "right"})
				plan[0] = first_turn
				# Only cells and types where the spare can be placed at all.
				var probe: GameSession = GameSession.create(level)
				if not probe.apply_actions(first_turn):
					continue
				var record: Dictionary = _play_plan(level, plan).get_attempt_record()
				if _keep_win(wins, "a spare %s on turn 0" % type_name, record):
					attempts.append(wins[wins.size() - 1])
					spare_wins += 1
	if wins.is_empty():
		for seed_value: int in [1, 2, 3]:
			var report: Dictionary = HintFollower.play(level, {"late": 1, "scramble": true, "seed": seed_value})
			if report.has("attempt"):
				attempts.append({"how": "hints after a late, spoilt start, seed %d" % seed_value, "attempt": report["attempt"]})
	for entry: Variant in _design_note_plans(level):
		var note: Array = entry
		attempts.append({"how": str(note[0]), "attempt": _play_plan(level, note[1]).get_attempt_record()})
	return attempts


## The 1- or 2-star wins among `attempts`.
func _wins(attempts: Array[Dictionary]) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	for found: Dictionary in attempts:
		_keep_win(wins, str(found["how"]), found["attempt"])
	return wins


func _keep_win(wins: Array[Dictionary], how: String, attempt: Dictionary) -> bool:
	var stars: int = int(attempt.get("stars", 0))
	if not bool(attempt.get("won", false)) or stars < 1 or stars >= 3:
		return false
	wins.append({"how": how, "attempt": attempt})
	return true


## The level's solution with `turn`'s action `index` dropped (-1: every
## action of that turn, so it keeps the arrangement before it).
func _spoilt(level: LevelData, turn: int, index: int) -> GameSession:
	var plan: Dictionary = _base_plan(level)
	if index < 0:
		plan.erase(turn)
	else:
		(plan[turn] as Array).remove_at(index)
	return _play_plan(level, plan)


## The stored solution played one pulse late: each turn's actions on the
## next turn, the last turn's dropped.
func _late(level: LevelData) -> GameSession:
	var plan: Dictionary = {}
	var base: Dictionary = _base_plan(level)
	for turn: int in base:
		if turn + 1 < level.turns:
			plan[turn + 1] = base[turn]
	return _play_plan(level, plan)


func _level(number: int) -> LevelData:
	return LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(number), number])


## The board of level 2 before spec 15.38 (World 1 rebuilt): one Kin turns a
## row down into a corner Observer. 2026-12-17 (exact rule): the Observer asks
## exactly what the stored line delivers (3), so a late Kin no longer wins; the
## spoilt win that is not perfect is now a dropped Tide: a blue particle crosses
## row 3 on turn 1, the Tide absorbs it in the stored line (no loss, the turn is
## perfect) and without it the particle leaves the grid (a loss, no perfect
## turn), while the Observer, which takes red only, gets the same 3. The
## fallback tests keep this board here.
func _corner_board() -> LevelData:
	return make_level({
		"number": 2, "name": "Corner", "grid_size": [5, 5],
		"operators_available": {"adder": 1, "subtractor": 1, "multiplier": 0, "divider": 0},
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "density": 1, "wave": [1, 2]},
			{"position": [0, 3], "type": "blue", "direction": "right", "density": 1, "wave": [1, 0]}],
		"collection_zones": [{"position": [3, 4], "accepts": ["red"], "required": 3}],
		"turns": 2,
		"stars": {"1_star": 90, "2_star": 160, "3_star": 210},
		"allow_static": true,
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [3, 1], "dir": "down"},
			{"op": "place", "type": "subtractor", "pos": [2, 3], "dir": "right"}]}],
	})


## The boards of levels 7, 8 and 9 before spec 15.38 (levels 6-10 rebuilt).
## The new levels have no line like these, so the tests of the kinds below
## keep them here: Pressure (7 x 7, four waves) has the two chaos-only
## failures, the late near-miss escape and endings shared by two waves;
## Wave Collapse (8 x 8) has a Perfect Loop that two waves carry; Close Call
## (8 x 8) has the spoilt third turns that give the perfect-turn, denser
## particles and fewer operators fallbacks. Each keeps its old number and
## says "(old board)" in its name; _cached_attempts() keys by both.
## 2026-12-17 (exact rule): the old boards' Observers asked 21 and 20 while the
## stored lines delivered 26 and 31, which wins only while surplus is free; they
## now ask exactly what the stored line delivers (old 8: 26, old 9: 31).
func _pressure_board() -> LevelData:
	return make_level({
		"number": 7,
		"name": "Pressure (old board)",
		"grid_size": [7, 7],
		"operators_available": {"adder": 2, "subtractor": 1, "multiplier": 0, "divider": 0},
		"sources": [{"position": [0, 2], "type": "red", "direction": "right", "density": 1, "wave": [3, 4, 4, 4]}, {"position": [2, 0], "type": "blue", "direction": "down", "density": 1, "wave": [2, 0, 2, 2]}, {"position": [6, 5], "type": "blue", "direction": "left", "density": 1, "wave": [0, 3, 3, 3]}],
		"collection_zones": [{"position": [6, 2], "accepts": ["red"], "required": 15}],
		"entropy": {"equilibrium_min": 30, "equilibrium_max": 70, "overload_threshold": 95, "stagnation_threshold": 5, "start": 38},
		"turns": 4,
		"stars": {"1_star": 620, "2_star": 1000, "3_star": 1390},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [2, 1], "dir": "right"}, {"op": "place", "type": "adder", "pos": [2, 2], "dir": "up"}, {"op": "place", "type": "subtractor", "pos": [6, 1], "dir": "down"}]}, {"turn": 1, "actions": [{"op": "move", "from": [2, 2], "to": [1, 2]}, {"op": "rotate", "pos": [1, 2], "dir": "right"}, {"op": "move", "from": [6, 1], "to": [2, 2]}, {"op": "rotate", "pos": [2, 2], "dir": "right"}, {"op": "move", "from": [2, 1], "to": [1, 5]}, {"op": "rotate", "pos": [1, 5], "dir": "up"}]}, {"turn": 2, "actions": [{"op": "rotate", "pos": [1, 5], "dir": "right"}]}],
	})


func _collapse_board() -> LevelData:
	return make_level({
		"number": 8,
		"name": "Wave Collapse (old board)",
		"grid_size": [8, 8],
		"operators_available": {"adder": 2, "subtractor": 1, "multiplier": 0, "divider": 0},
		"sources": [{"position": [0, 2], "type": "red", "direction": "right", "density": 1, "wave": [2, 4, 8, 5]}, {"position": [5, 7], "type": "red", "direction": "up", "density": 1, "wave": [2, 4, 2, 3]}, {"position": [0, 5], "type": "blue", "direction": "right", "density": 1, "wave": [0, 0, 0, 4]}],
		"collection_zones": [{"position": [7, 5], "accepts": ["red", "blue"], "required": 26}],
		"entropy": {"equilibrium_min": 30, "equilibrium_max": 70, "overload_threshold": 95, "stagnation_threshold": 5, "start": 42},
		"turns": 4,
		"required_combos": ["perfect_loop"],
		"stars": {"1_star": 950, "2_star": 1600, "3_star": 2130},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [5, 2], "dir": "right"}, {"op": "place", "type": "adder", "pos": [6, 2], "dir": "down"}, {"op": "place", "type": "subtractor", "pos": [6, 5], "dir": "right"}]}, {"turn": 1, "actions": [{"op": "rotate", "pos": [5, 2], "dir": "down"}, {"op": "move", "from": [6, 2], "to": [5, 5]}, {"op": "rotate", "pos": [5, 5], "dir": "right"}]}],
	})


func _close_call_board() -> LevelData:
	return make_level({
		"number": 9,
		"name": "Close Call (old board)",
		"grid_size": [8, 8],
		"operators_available": {"adder": 2, "subtractor": 1, "multiplier": 0, "divider": 0},
		"sources": [{"position": [3, 0], "type": "red", "direction": "down", "density": 6, "wave": [1, 1, 1, 1]}, {"position": [0, 5], "type": "red", "direction": "right", "density": 1, "wave": [3, 3, 3, 4]}],
		"collection_zones": [{"position": [6, 7], "accepts": ["red"], "required": 31}],
		"entropy": {"equilibrium_min": 30, "equilibrium_max": 70, "overload_threshold": 95, "stagnation_threshold": 5, "start": 44},
		"turns": 4,
		"stars": {"1_star": 900, "2_star": 1500, "3_star": 2000},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [2, 5], "dir": "right"}, {"op": "place", "type": "subtractor", "pos": [6, 5], "dir": "down"}, {"op": "place", "type": "adder", "pos": [3, 7], "dir": "right"}]}, {"turn": 2, "actions": [{"op": "remove", "pos": [3, 7]}, {"op": "move", "from": [2, 5], "to": [3, 5]}]}],
	})


## The old boards above, for the generator's broad checks.
func _old_boards() -> Array[LevelData]:
	return [_pressure_board(), _collapse_board(), _close_call_board()] as Array[LevelData]


## The checks every found pattern must pass.
func _assert_pattern(pattern: Dictionary, context: String) -> void:
	assert_false(pattern.is_empty(), "%s: a pattern" % context)
	if pattern.is_empty():
		return
	var kind: String = str(pattern["kind"])
	assert_true(kind == MissedPattern.KIND_COMBO or kind == MissedPattern.KIND_SEQUENCE or MissedPattern.FALLBACK_KINDS.has(kind), "%s: a known kind '%s'" % [context, kind])
	assert_false(str(pattern["name"]).is_empty(), "%s: a name" % context)
	assert_false(str(pattern["change"]).is_empty(), "%s: the kind of change" % context)
	assert_true(int(pattern["points"]) > 0, "%s: it would have added points (%s)" % [context, kind])
	assert_true(str(pattern["points_text"]).begins_with("about "), "%s: '%s'" % [context, pattern["points_text"]])
	assert_true(str(pattern["text"]).begins_with("A pattern to try: %s" % pattern["name"]), "%s: spoken text '%s'" % [context, pattern["text"]])
	var sequence: Array = pattern["sequence"]
	assert_eq(sequence.is_empty(), MissedPattern.FALLBACK_KINDS.has(kind), "%s: operators only for combos and sequences" % context)
	_assert_no_spoiler(str(pattern["name"]), context)
	_assert_no_spoiler(str(pattern["change"]), context)
	_assert_no_spoiler(str(pattern["text"]), context)


func test_doing_nothing_misses_a_pattern_on_every_level() -> void:
	var levels: Array[LevelData] = _levels()
	assert_true(levels.size() > 0, "shipped levels with solutions exist")
	for level: LevelData in levels:
		var session: GameSession = _idle(level)
		var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
		var context: String = "level %d" % level.number
		assert_false(pattern.is_empty(), "%s: a pattern" % context)
		if pattern.is_empty():
			continue
		assert_true(pattern["kind"] == MissedPattern.KIND_COMBO or pattern["kind"] == MissedPattern.KIND_SEQUENCE, context)
		assert_false(str(pattern["name"]).is_empty(), "%s: a name" % context)
		var sequence: Array = pattern["sequence"]
		assert_true(sequence.size() > 0, "%s: operators in order" % context)
		for op_type: Variant in sequence:
			assert_true(int(op_type) >= 0 and int(op_type) < GameTypes.OP_TYPE_COUNT, "%s: real operator types" % context)
		assert_true(pattern["never"], "%s: an idle attempt never completed it" % context)
		assert_true(int(pattern["points"]) > 0, "%s: it would have added points" % context)
		assert_true(str(pattern["points_text"]).begins_with("about "), "%s: '%s'" % [context, pattern["points_text"]])
		assert_false(str(pattern["change"]).is_empty(), "%s: the kind of change" % context)
		assert_true(str(pattern["text"]).begins_with("A pattern to try: "), "%s: spoken text" % context)
		var turns: Array = pattern["turns"]
		assert_true(turns.size() > 0 and int(turns[0]) >= 1, "%s: 1-based turns" % context)
		_assert_no_spoiler(str(pattern["change"]), context)
		_assert_no_spoiler(str(pattern["text"]), context)


func test_a_three_star_play_misses_nothing() -> void:
	for level: LevelData in _levels():
		var session: GameSession = _solved(level)
		assert_eq(session.stars, 3, "level %d: the solution reaches 3 stars" % level.number)
		assert_eq(MissedPattern.find(level, session.get_attempt_record()), {}, "level %d: no pattern on 3 stars" % level.number)


func test_find_is_deterministic() -> void:
	var level: LevelData = _levels()[0]
	var record: Dictionary = _idle(level).get_attempt_record()
	assert_eq(str(MissedPattern.find(level, record)), str(MissedPattern.find(level, record)))


func test_no_pattern_without_a_reference() -> void:
	var level: LevelData = make_level()
	assert_false(level.has_solution)
	assert_eq(MissedPattern.find(level, {"won": false, "stars": 0, "turns": []}), {})
	assert_eq(MissedPattern.find(null, {}), {})
	assert_false(MissedPattern.reference_patterns(level)["ok"])


func test_reference_patterns_come_from_the_solution() -> void:
	for level: LevelData in _levels():
		var reference: Dictionary = MissedPattern.reference_patterns(level)
		assert_true(reference["ok"], "level %d: the solution plays" % level.number)
		var patterns: Array = reference["patterns"]
		assert_true(patterns.size() > 0, "level %d: the solution completes some pattern" % level.number)
		var seen_sequence: bool = false
		for pattern_value: Variant in patterns:
			var pattern: Dictionary = pattern_value
			if pattern["kind"] == MissedPattern.KIND_SEQUENCE:
				seen_sequence = true
			elif seen_sequence:
				fail("level %d: combos are listed before plain sequences" % level.number)


func test_attempt_analysis_carries_the_pattern() -> void:
	var level: LevelData = _levels()[0]
	var idle: Dictionary = AttemptAnalysis.analyse_session(_idle(level))
	assert_true(idle.has("pattern"), "the analysis has a pattern key")
	var pattern: Dictionary = idle["pattern"]
	assert_false(pattern.is_empty(), "an idle attempt misses a pattern")
	var best: Dictionary = AttemptAnalysis.analyse_session(_solved(level))
	assert_eq(best["pattern"], {}, "none on 3 stars")
	assert_eq(AttemptAnalysis.empty_result()["pattern"], {}, "the empty result has one too")


# ----------------------------------------------------------------------------
# Every result below 3 stars that wins has a pattern
# ----------------------------------------------------------------------------

## _spoilt_attempts() per level number, shared by the tests below (each test
## runs on a fresh instance, so the cache is static).
static var _attempt_cache: Dictionary = {}


func _cached_attempts(level: LevelData) -> Array[Dictionary]:
	var key: String = "%d %s" % [level.number, level.name]
	if not _attempt_cache.has(key):
		_attempt_cache[key] = _spoilt_attempts(level)
	var cached: Array[Dictionary] = _attempt_cache[key]
	return cached


## The attempt's points behind the best known play per turn, summed as the
## "Points behind the best known play" row does (AttemptAnalysis turn_gaps:
## raw score_gained, unplayed turns count 0).
func _turn_gap_sum(reference: Dictionary, attempt: Dictionary) -> int:
	var total: int = 0
	var turns: Array = attempt.get("turns", [])
	var reference_turns: Array = reference["turns"]
	for index: int in reference_turns.size():
		var best: int = int((reference_turns[index] as Dictionary).get("score_gained", 0))
		var scored: int = int((turns[index] as Dictionary).get("score_gained", 0)) if index < turns.size() else 0
		total += maxi(0, best - scored)
	return total


func test_every_sub_three_star_win_has_a_pattern() -> void:
	var levels: Array[LevelData] = _levels()
	assert_eq(levels.size(), shipped_levels().size(), "every level has a stored solution")
	var without: Array[int] = []
	var total: int = 0
	var kinds: Dictionary = {}
	# The old boards of levels 7-9 too: their spoilt wins are where the
	# 'value' kind shows (no shipped level has such a win since spec 15.38).
	var boards: Array[LevelData] = levels.duplicate()
	boards.append_array(_old_boards())
	for level: LevelData in boards:
		var reference: Dictionary = MissedPattern.reference_patterns(level)
		var wins: Array[Dictionary] = _wins(_cached_attempts(level))
		if wins.is_empty() and levels.has(level):
			without.append(level.number)
		for win: Dictionary in wins:
			total += 1
			var attempt: Dictionary = win["attempt"]
			var context: String = "level %d, %s, %d stars" % [level.number, win["how"], int(attempt["stars"])]
			var pattern: Dictionary = MissedPattern.find(level, attempt)
			_assert_pattern(pattern, context)
			if pattern.is_empty():
				continue
			kinds[pattern["kind"]] = int(kinds.get(pattern["kind"], 0)) + 1
			# The points never promise more than the attempt is behind in total,
			# so never more than the turn-gap row on the same tab.
			var deficit: int = int(reference["score"]) - int(attempt["score"])
			assert_true(int(pattern["points"]) <= deficit, "%s: %d points, but only %d behind the best known play" % [context, int(pattern["points"]), deficit])
			assert_true(int(pattern["points"]) <= _turn_gap_sum(reference, attempt), "%s: no more than the turn gaps" % context)
	assert_eq(without, NO_SUB_THREE_STAR_WIN,
			"levels without a 1- or 2-star win from the generator (%d wins found, kinds %s)" % [total, str(kinds)])
	# 2026-12-17 (exact rule): every emitted particle's turn is fixed, so a win that
	# delivers exactly what the Observer asks collects the same density on each
	# turn as the best known play: no win shows the 'value' kind any more.
	# test_denser_particles_when_the_patterns_and_perfect_turns_match keeps it
	# on a failure.
	for kind: String in [MissedPattern.KIND_COMBO, MissedPattern.KIND_SEQUENCE, MissedPattern.KIND_PERFECT,
			MissedPattern.KIND_EFFICIENCY]:
		assert_true(int(kinds.get(kind, 0)) > 0, "the wins show the '%s' kind too (%s)" % [kind, str(kinds)])


## Every FAILURE of the generator: a pattern with a name, a change and a
## spoken text, no spoiler, only turns it played, and points except on the
## documented ZERO_POINT_FAILURE_LEVELS (where the attempt outscored the best
## known play on every turn the pattern names); no pattern only for exactly
## the EMPTY_PATTERN_FAILURES.
func test_every_failure_has_a_pattern() -> void:
	var failures: int = 0
	var zero_levels: Array[int] = []
	var empty: Array[String] = []
	var kinds: Dictionary = {}
	for level: LevelData in _levels():
		var reference: Dictionary = MissedPattern.reference_patterns(level)
		var reference_turns: Array = reference["turns"]
		for found: Dictionary in _cached_attempts(level):
			var attempt: Dictionary = found["attempt"]
			if bool(attempt.get("won", false)):
				continue
			failures += 1
			var context: String = "level %d, %s, lost (%s)" % [level.number, found["how"], str(attempt.get("outcome", ""))]
			var pattern: Dictionary = MissedPattern.find(level, attempt)
			if pattern.is_empty():
				empty.append("level %d, %s" % [level.number, found["how"]])
				# The honest reason: every turn played, none scored less, the
				# last one ended with chaos outside the zone.
				var played_turns: Array = attempt.get("turns", [])
				assert_eq(played_turns.size(), reference_turns.size(), "%s: every turn played" % context)
				for index: int in mini(played_turns.size(), reference_turns.size()):
					assert_true(MissedPattern.play_score(played_turns[index]) >= MissedPattern.play_score(reference_turns[index]), "%s: turn %d scored as well" % [context, index + 1])
				if not played_turns.is_empty():
					# Lost on chaos, or (exact rule, 2026-12-17) on an Observer that got too many.
					var lost_on_chaos: bool = not bool((played_turns[played_turns.size() - 1] as Dictionary).get("in_equilibrium", true))
					var too_many: bool = false
					for zone: Dictionary in attempt.get("zones", []):
						too_many = too_many or int(zone.get("delivered", 0)) > int(zone.get("need", 0))
					assert_true(lost_on_chaos or too_many, "%s: lost on chaos or on too many" % context)
				continue
			kinds[pattern["kind"]] = int(kinds.get(pattern["kind"], 0)) + 1
			assert_false(str(pattern["name"]).is_empty(), "%s: a name" % context)
			assert_false(str(pattern["change"]).is_empty(), "%s: a change" % context)
			assert_true(str(pattern["text"]).begins_with("A pattern to try: %s" % pattern["name"]), "%s: spoken '%s'" % [context, pattern["text"]])
			_assert_no_spoiler(str(pattern["change"]), context)
			_assert_no_spoiler(str(pattern["text"]), context)
			var played: int = (attempt.get("turns", []) as Array).size()
			for turn: Variant in pattern["turns"]:
				assert_true(int(turn) >= 1 and int(turn) <= played, "%s: turn %d was played (%d played)" % [context, int(turn), played])
			if int(pattern["points"]) > 0:
				assert_true(str(pattern["points_text"]).begins_with("about "), context)
				continue
			assert_eq(str(pattern["points_text"]), "", "%s: no points text without points" % context)
			if bool(pattern.get("unplayed", false)):
				assert_eq(pattern["turns"], [], "%s: the last resort names no turn" % context)
				continue
			if str(pattern["kind"]) == MissedPattern.KIND_BALANCE:
				# Only when nothing else applies: every turn played, the last
				# one ended with chaos outside the zone.
				var all_turns: Array = attempt.get("turns", [])
				assert_eq(all_turns.size(), reference_turns.size(), "%s: balance only after every turn" % context)
				assert_eq(pattern["turns"], [all_turns.size()], "%s: balance names the last turn" % context)
				assert_false(bool((all_turns[all_turns.size() - 1] as Dictionary).get("in_equilibrium", true)), "%s: lost on chaos" % context)
				continue
			if not zero_levels.has(level.number):
				zero_levels.append(level.number)
			# 0 points only because the attempt scored at least as well there.
			for turn: Variant in pattern["turns"]:
				var index: int = int(turn) - 1
				var scored: int = MissedPattern.play_score((attempt["turns"] as Array)[index])
				var best: int = MissedPattern.play_score(reference_turns[index])
				assert_true(scored >= best, "%s: 0 points but turn %d scored %d < %d" % [context, int(turn), scored, best])
	assert_true(failures > 100, "the generator makes failures too (%d, kinds %s)" % [failures, str(kinds)])
	zero_levels.sort()
	assert_eq(zero_levels, ZERO_POINT_FAILURE_LEVELS, "levels where a failure gets a pattern without points")
	assert_eq(empty, EMPTY_PATTERN_FAILURES, "failures without a pattern")


## The old level 7 board's failures that play every turn with the turn-0 layout tie the
## best known play on every turn's score and patterns and lose only on the
## final chaos: the block names that ("Chaos in balance"), and on the result
## screen it points at the "Chaos out of balance" mistake row instead of
## saying it twice.
func test_a_chaos_only_failure_gets_the_balance_pattern() -> void:
	var level: LevelData = _pressure_board()
	var seen: Array[String] = []
	for found: Dictionary in _cached_attempts(level):
		var how: String = str(found["how"])
		if not ["turn 2 played with the arrangement of turn 0", "turn 3 played with the arrangement of turn 0"].has(how):
			continue
		var attempt: Dictionary = found["attempt"]
		assert_false(bool(attempt.get("won", false)), "%s: a failure" % how)
		seen.append(how)
		var pattern: Dictionary = MissedPattern.find(level, attempt)
		assert_eq(str(pattern.get("kind", "")), MissedPattern.KIND_BALANCE, "%s: balance" % how)
		assert_eq(int(pattern.get("points", -1)), 0, "%s: no points" % how)
		assert_eq(pattern.get("sequence", [0]), [], "%s: no operators" % how)
		assert_true(str(pattern.get("change", "")).begins_with("End wave %d with chaos inside the Equilibrium zone, from " % level.turns), "%s: %s" % [how, str(pattern.get("change", ""))])
		_assert_no_spoiler(str(pattern["change"]), how)
		var result: Dictionary = AttemptAnalysis.analyse(level, attempt)
		var shown: Dictionary = result["pattern"]
		var number: int = int(shown.get("mistake", 0))
		assert_true(number >= 1, "%s: points at a mistake row" % how)
		if number >= 1:
			assert_eq(str((result["mistakes"] as Array)[number - 1].get("kind", "")), AttemptAnalysis.KIND_BALANCE, "%s: the chaos row" % how)
	assert_eq(seen.size(), 2, "the generator still makes both old level 7 chaos-only failures")
	# Not on a win, not without entropy, not when the best known play's last
	# turn is outside the zone too.
	var reference: Dictionary = MissedPattern.reference_patterns(level)
	var record: Dictionary = {"won": false, "entropy_enabled": true, "turns_played": level.turns, "chaos": 90.0,
		"turns": [{"turn": level.turns - 1, "in_equilibrium": false, "chaos_after": 90.0}]}
	assert_eq(str(MissedPattern.balance_pattern(level, reference, record).get("change", "")),
		MissedPattern.balance_text(level.turns, true, level.equilibrium_min, level.equilibrium_max), "the plain case")
	var won: Dictionary = record.duplicate(true)
	won["won"] = true
	assert_eq(MissedPattern.balance_pattern(level, reference, won), {}, "not on a win")
	var calm: Dictionary = record.duplicate(true)
	calm["entropy_enabled"] = false
	assert_eq(MissedPattern.balance_pattern(level, reference, calm), {}, "not without entropy")
	var early: Dictionary = record.duplicate(true)
	early["turns_played"] = level.turns - 1
	assert_eq(MissedPattern.balance_pattern(level, reference, early), {}, "not before the last turn")
	var both_out: Dictionary = reference.duplicate(true)
	for turn_record: Dictionary in both_out["turns"]:
		turn_record["in_equilibrium"] = false
	assert_eq(MissedPattern.balance_pattern(level, both_out, record), {}, "not when the best known play ends outside too")


## Plans the levels' own _design notes describe as 1- or 2-star wins, which
## no single-action change of the solution reaches.
func test_design_note_wins_have_a_pattern() -> void:
	var played: int = 0
	for level: LevelData in [_level(57)]:
		for entry: Variant in _design_note_plans(level):
			var note: Array = entry
			played += 1
			var session: GameSession = _play_plan(level, note[1])
			var context: String = "level %d, %s" % [level.number, str(note[0])]
			assert_true(session.outcome == GameTypes.OUTCOME_WIN, "%s wins (%s)" % [context, str(session.outcome)])
			assert_eq(session.stars, int(note[2]), "%s: stars" % context)
			var attempt: Dictionary = session.get_attempt_record()
			var pattern: Dictionary = MissedPattern.find(level, attempt)
			_assert_pattern(pattern, context)
			var reference: Dictionary = MissedPattern.reference_patterns(level)
			assert_true(int(pattern.get("points", 0)) <= int(reference["score"]) - session.score, "%s: points within the deficit" % context)
	assert_eq(played, 1, "the design-note plan of level 57")


## Level 57 (the old 19) played without ever moving the Echo onto Frequency (its _design's
## boards A, Tide + Prism, A, A: the Echo on Amplitude, a Prism there for
## wave 2) loses on blue while scoring more than the best known play: its
## pattern has no points and no points text, and still a change.
func test_a_failure_that_outscored_the_best_play_gets_a_pattern_without_points() -> void:
	var level: LevelData = _level(57)
	var plan: Dictionary = {
		0: [{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"},
			{"op": "place", "type": "multiplier", "pos": [4, 7], "dir": "up"}],
		1: [{"op": "remove", "pos": [4, 7]}, {"op": "place", "type": "divider", "pos": [4, 7], "dir": "up"}],
		2: [{"op": "remove", "pos": [4, 7]}, {"op": "place", "type": "multiplier", "pos": [4, 7], "dir": "up"}],
	}
	var session: GameSession = _play_plan(level, plan)
	assert_false(session.outcome == GameTypes.OUTCOME_WIN, "the line that never moves the Echo loses")
	assert_true(session.score > int(MissedPattern.reference_patterns(level)["score"]), "and outscores the best known play")
	var blue_zone: Dictionary = (session.get_attempt_record()["zones"] as Array)[0]
	assert_true(int(blue_zone["delivered"]) < int(blue_zone["need"]), "Frequency is short (%s)" % str(blue_zone))
	var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
	assert_false(pattern.is_empty(), "a pattern")
	assert_eq(int(pattern.get("points", -1)), 0, "no points")
	assert_eq(str(pattern.get("points_text", "?")), "", "no points text")
	assert_false(str(pattern.get("change", "")).is_empty(), "a change")
	assert_eq(str(pattern.get("text", "")), "A pattern to try: %s. %s" % [pattern["name"], pattern["change"]], "spoken without points")
	# It loses on blue: the shortfall is the blue wave through a Multiplier
	# (its _design: the Echo must take Frequency), not the red wave's Prism
	# that a chain-only match once named.
	assert_eq(int(pattern.get("wave", -1)), int(GameTypes.ParticleType.BLUE), "the blue wave")
	assert_eq(pattern.get("sequence"), [int(GameTypes.OpType.MULTIPLIER)], "through a Multiplier")


## A sequence is one chain on one wave: particles of another wave do not
## complete it, an ending without a wave split (an older record) still does.
func test_a_sequence_counts_only_endings_of_its_wave() -> void:
	var multiplier: int = GameTypes.OpType.MULTIPLIER
	var pattern: Dictionary = {"kind": MissedPattern.KIND_SEQUENCE, "id": "", "sequence": [multiplier], "wave": 1}
	var red: Dictionary = {"endings": [{"chain": [multiplier], "end": "collect", "count": 3, "waves": {0: 3}}]}
	var blue: Dictionary = {"endings": [{"chain": [multiplier], "end": "collect", "count": 2, "waves": {1: 2}}]}
	var both: Dictionary = {"endings": [{"chain": [multiplier], "end": "collect", "count": 5, "waves": {"0": 3, "1": 2}}]}
	var unknown: Dictionary = {"endings": [{"chain": [multiplier], "end": "collect", "count": 4}]}
	assert_eq(MissedPattern._record_count(red, pattern), 0, "the red wave does not count for blue")
	assert_eq(MissedPattern._record_count(blue, pattern), 2, "the blue wave counts")
	assert_eq(MissedPattern._record_count(both, pattern), 2, "only the blue part of a shared ending (String keys after JSON)")
	assert_eq(MissedPattern._record_count(unknown, pattern), 4, "an ending without a wave split counts")
	assert_eq(MissedPattern._attempt_chains([red, blue], 1), [[multiplier]], "blue chains only")
	assert_eq(MissedPattern._attempt_chains([red], 1), [], "no blue chain")


## A failure is compared only on the turns it played: the block never names a
## turn the player did not see. The solution's first turn, then nothing.
func test_a_failure_names_only_turns_it_played() -> void:
	var checked: int = 0
	for level: LevelData in _levels():
		var plan: Dictionary = {0: level.solution_actions(0).duplicate(true)}
		for turn: int in range(1, level.turns):
			plan[turn] = [] as Array
		var session: GameSession = _play_plan(level, plan)
		if session.outcome == GameTypes.OUTCOME_WIN:
			continue
		checked += 1
		var attempt: Dictionary = session.get_attempt_record()
		var played: int = (attempt["turns"] as Array).size()
		var pattern: Dictionary = MissedPattern.find(level, attempt)
		var context: String = "level %d, only the first turn, lost after %d" % [level.number, played]
		assert_false(pattern.is_empty(), "%s: a pattern" % context)
		for turn: Variant in pattern.get("turns", []):
			assert_true(int(turn) <= played, "%s: turn %d was played" % [context, int(turn)])
	assert_true(checked > 0, "some level loses after its first turn")


## Level 11: the best known play's first turn exactly, then a loss. The turns
## after it were never played, so the pattern of them names no turn and adds
## no points (it once cited turn 2 with 200 points).
func test_the_last_resort_names_no_turn() -> void:
	var reference: Dictionary = {"ok": true, "turn_scores": {0: 50, 1: 300}, "turns": [_turn(0, true, 50), _turn(1, true, 300)],
		"operators_unused": 0, "score": 350, "near_miss_bonus": 0,
		"patterns": [{"kind": MissedPattern.KIND_SEQUENCE, "id": "", "name": "Through a Kin",
			"sequence": [GameTypes.OpType.ADDER], "wave": 0, "counts": {1: 2}}]}
	var attempt_turns: Array = [_turn(0, true, 50)]
	assert_eq(MissedPattern._candidates(reference, attempt_turns, true), [] as Array[Dictionary], "nothing missed on the played turn")
	var unplayed: Array[Dictionary] = MissedPattern._candidates(reference, attempt_turns, false)
	assert_eq(unplayed.size(), 1, "the unplayed turn has one")
	assert_eq(unplayed[0]["turns"], [], "no turn number")
	assert_eq(int(unplayed[0]["points"]), 0, "no points")
	assert_true(bool(unplayed[0]["unplayed"]))
	var text: String = MissedPattern.unplayed_text(unplayed[0])
	assert_true(text.begins_with("The level ended too early"), text)
	_assert_no_spoiler(text, "last resort")


## The old level 7 board's stored line lets the right-hand junk escape from turn 3 (1-based) to end
## at 65, inside the top edge, for the near-miss bonus (1500). The same line
## that waits until turn 4 to do it plays every turn at least as well but
## ends at 63: 1350, 2 stars. Its pattern is "Near miss", worth the deficit
## (150), not the full +200, and AttemptAnalysis points it at the near-miss
## mistake row.
func test_a_missed_near_miss_gets_its_pattern() -> void:
	var level: LevelData = _pressure_board()
	var reference: Dictionary = MissedPattern.reference_patterns(level)
	assert_eq(int(reference["near_miss_bonus"]), GameTypes.NEAR_MISS_BONUS, "the stored line earns the near-miss bonus")
	var plan: Dictionary = {0: level.solution_actions(0), 1: level.solution_actions(1), 3: level.solution_actions(2)}
	var session: GameSession = _play_plan(level, plan)
	assert_true(session.outcome == GameTypes.OUTCOME_WIN and session.stars == 2, "a 2-star win (%d)" % session.score)
	assert_eq(int(session.get_summary()["near_miss_bonus"]), 0, "no near-miss bonus")
	var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
	_assert_pattern(pattern, "old level 7, late escape")
	assert_eq(pattern.get("kind"), MissedPattern.KIND_NEAR_MISS)
	assert_eq(pattern.get("name"), MissedPattern.NAME_NEAR_MISS)
	assert_eq(int(pattern.get("points", 0)), int(reference["score"]) - session.score, "capped at the deficit")
	assert_eq(pattern.get("sequence"), [], "no operators")
	assert_eq(pattern.get("turns"), [], "no turn number")
	assert_eq(str(pattern.get("change", "")), MissedPattern.near_miss_text())
	var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
	var shown: Dictionary = analysis.get("pattern", {})
	assert_eq(shown.get("kind"), MissedPattern.KIND_NEAR_MISS, "the result screen shows it")
	var row: int = int(shown.get("mistake", 0))
	var mistakes: Array = analysis.get("mistakes", [])
	assert_true(row >= 1 and row <= mistakes.size(), "points at a mistake row (%d)" % row)
	if row >= 1 and row <= mistakes.size():
		assert_eq((mistakes[row - 1] as Dictionary).get("kind"), AttemptAnalysis.KIND_NEAR_MISS, "the near-miss row")


# ----------------------------------------------------------------------------
# The kinds without operators (fallbacks)
# ----------------------------------------------------------------------------

## The corner board without its Tide (a blue particle leaves the grid): the same operator
## chain as the best known play, but turn 1 loses its particle, so it is not
## a perfect turn. (No late or dropped action of the shipped World 1 wins
## below 3 stars: its Observers ask for every particle, spec 15.38.)
func test_perfect_turn_when_the_chains_match() -> void:
	var level: LevelData = _corner_board()
	var session: GameSession = _spoilt(level, 0, 1)
	var context: String = "level %d" % level.number
	assert_true(session.outcome == GameTypes.OUTCOME_WIN and session.stars < 3, "%s: a win below 3 stars" % context)
	var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
	_assert_pattern(pattern, context)
	assert_eq(pattern.get("kind"), MissedPattern.KIND_PERFECT, context)
	assert_eq(pattern.get("name"), MissedPattern.NAME_PERFECT, context)
	assert_eq(pattern.get("turns"), [1], "%s: turn 1" % context)
	var reference: Dictionary = MissedPattern.reference_patterns(level)
	var deficit: int = int(reference["score"]) - session.score
	assert_true(int(pattern.get("points", 0)) > 0 and int(pattern.get("points", 0)) <= deficit, "%s: capped at the deficit %d" % [context, deficit])
	assert_true(int(pattern.get("points", 0)) <= _turn_gap_sum(reference, session.get_attempt_record()), "%s: no more than the turn gaps" % context)
	var change: String = str(pattern.get("change", ""))
	assert_true(change.begins_with("Make wave 1 perfect. A wave is perfect when something reaches an Observer, no particle is lost and no Kin is given more than 9. It earns 100 points."), "%s: '%s'" % [context, change])
	assert_true(change.ends_with("Some particles were lost."), "%s: says why: '%s'" % [context, change])
	assert_eq(pattern.get("sequence"), [], "%s: no operators" % context)


## The corner board without its Tide is 100 points behind on turn 1 (the
## perfect bonus), but only 50 behind in total, since the spare Tide in stock
## earns the unused-operator bonus back (2026-12-17, exact rule: before, the
## Kin a pulse late was 110 behind, all on turn 1, and the two agreed). The
## pattern never promises more than the whole deficit, so it says 50 and stays
## within the "Points behind" row's 100.
func test_pattern_points_agree_with_the_turn_gaps() -> void:
	var level: LevelData = _corner_board()
	var analysis: Dictionary = AttemptAnalysis.analyse_session(_spoilt(level, 0, 1))
	var gap_sum: int = 0
	for gap: Dictionary in analysis["turn_gaps"]:
		gap_sum += int(gap["gap"])
	var pattern: Dictionary = analysis["pattern"]
	assert_eq(gap_sum, 100, "the turn gaps: " + str(analysis["turn_gap_text"]))
	assert_eq(int(pattern.get("points", 0)), GameTypes.UNUSED_OPERATOR_BONUS, "the pattern's points: the deficit")
	assert_true(int(pattern.get("points", 0)) <= gap_sum, "no more than the turn gaps")
	assert_eq(str(pattern.get("points_text", "")), "about 50 more points")


## A fallback whose advice is already a mistake row on the same tab points to
## that row instead of repeating it (the corner board without its Tide and the old
## level 9 board without its second third-turn action: perfect turn; without the
## first: an extra operator), and keeps its name and points.
func test_a_fallback_does_not_repeat_a_mistake_row() -> void:
	var cases: Array = [
		[_corner_board(), _spoilt(_corner_board(), 0, 1), MissedPattern.KIND_PERFECT],
		[_close_call_board(), _spoilt(_close_call_board(), 2, 1), MissedPattern.KIND_PERFECT],
		[_close_call_board(), _spoilt(_close_call_board(), 2, 0), MissedPattern.KIND_EFFICIENCY],
	]
	for case: Array in cases:
		var level: LevelData = case[0] if case[0] is LevelData else _level(int(case[0]))
		var analysis: Dictionary = AttemptAnalysis.analyse_session(case[1])
		var context: String = "level %d" % level.number
		var pattern: Dictionary = analysis["pattern"]
		assert_eq(pattern.get("kind"), case[2], context)
		var mistakes: Array = analysis["mistakes"]
		var number: int = int(pattern.get("mistake", 0))
		assert_true(number >= 1 and number <= mistakes.size(), "%s: points to a mistake row (%d)" % [context, number])
		if number < 1 or number > mistakes.size():
			continue
		var row: Dictionary = mistakes[number - 1]
		assert_eq(str(row["kind"]), str(AttemptAnalysis.PATTERN_MISTAKE_KINDS[case[2]]), "%s: the row of the same kind" % context)
		var change: String = str(pattern["change"])
		assert_eq(change, "Note %d above is this pattern: try that one first." % number, context)
		assert_false(change.contains(str(row["try"])) or str(pattern["text"]).contains(str(row["try"])), "%s: the row's advice is not repeated" % context)
		assert_true(str(pattern["text"]).begins_with("A pattern to try: %s, about " % pattern["name"]), "%s: name and points stay: %s" % [context, pattern["text"]])
	# Denser particles has no mistake row of its own: it keeps its change.
	var value: Dictionary = AttemptAnalysis.analyse(_close_call_board(), _short_value_attempt(_close_call_board()))["pattern"]
	assert_eq(value.get("kind"), MissedPattern.KIND_VALUE)
	assert_false(value.has("mistake"), "no row to point to")
	assert_true(str(value["change"]).begins_with("On waves 3 and 4 the best play brings particles worth "), str(value["change"]))


## The record of the old level 9 board played without its re-plan before turn 3
## (the same combos and chains, every turn perfect, less density on turns 3 and
## 4), with its Observer's count set short. 2026-12-17 (exact rule): the played
## try now delivers 37 of 31, too many, and "Denser particles" is rightly not
## offered to it (test_no_advice_to_send_more_when_over); no spoilt play of the
## board is both short and denser on the reference turns, so the record's
## "delivered" is set to 20 (turn records untouched) to keep the kind's text and
## turns tested against real turn records.
func _short_value_attempt(level: LevelData) -> Dictionary:
	var record: Dictionary = _spoilt(level, 2, -1).get_attempt_record()
	for zone: Dictionary in record["zones"]:
		zone["delivered"] = 20
	return record


## The old level 9 board without its re-plan before turn 3: the same combos and chains,
## every turn perfect, but less density reaches the collectors.
func test_denser_particles_when_the_patterns_and_perfect_turns_match() -> void:
	var level: LevelData = _close_call_board()
	var record: Dictionary = _short_value_attempt(level)
	assert_false(bool(record["won"]), "a try that fell short")
	var pattern: Dictionary = MissedPattern.find(level, record)
	_assert_pattern(pattern, "old level 9, no re-plan")
	assert_eq(pattern.get("kind"), MissedPattern.KIND_VALUE)
	assert_eq(pattern.get("name"), MissedPattern.NAME_VALUE)
	assert_eq(pattern.get("turns"), [3, 4])
	var change: String = str(pattern.get("change", ""))
	assert_true(change.begins_with("On waves 3 and 4 the best play brings particles worth "), change)
	assert_true(change.ends_with("The best play moves its pieces before wave 3; this try did not."), change)
	assert_true(int(pattern["reference_count"]) > int(pattern["attempt_count"]), "more density in the best known play")


## The old level 9 board without its first third-turn change: everything matches turn by
## turn, the attempt only ends with one operator fewer in stock.
func test_fewer_operators_when_only_the_end_bonus_differs() -> void:
	var level: LevelData = _close_call_board()
	var session: GameSession = _spoilt(level, 2, 0)
	assert_true(session.outcome == GameTypes.OUTCOME_WIN and session.stars < 3, "a win below 3 stars")
	var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
	_assert_pattern(pattern, "old level 9, a spare operator")
	assert_eq(pattern.get("kind"), MissedPattern.KIND_EFFICIENCY)
	assert_eq(pattern.get("name"), MissedPattern.NAME_EFFICIENCY)
	assert_eq(int(pattern.get("points", 0)), GameTypes.UNUSED_OPERATOR_BONUS)
	assert_eq(pattern.get("turns"), [])
	assert_eq(str(MissedPattern.fallback_pattern(MissedPattern.reference_patterns(level), session.get_attempt_record())["change"]), MissedPattern.efficiency_text())


## Exact rule (2026-12-17): "Denser particles" says to bring more density, so it
## is not offered when it would push an Observer over: one that already has what
## it asks (or more) in the attempt. A short one still gets it.
func test_no_advice_to_send_more_when_over() -> void:
	var level: LevelData = _close_call_board()
	var short_attempt: Dictionary = _short_value_attempt(level)
	assert_false(MissedPattern.zones_full(short_attempt), "the short try is not full")
	# The real play of that board delivers 37 of 31, which is over: no advice.
	var played: Dictionary = _spoilt(level, 2, -1).get_attempt_record()
	assert_true(MissedPattern.zones_full(played), "the played try is over")
	assert_ne(MissedPattern.find(level, played).get("kind"), MissedPattern.KIND_VALUE, "so it is not told to bring more")
	assert_eq(MissedPattern.find(level, short_attempt).get("kind"), MissedPattern.KIND_VALUE, "so it is told to bring more")
	var reference: Dictionary = MissedPattern.reference_patterns(level)
	for state: Array in [[40, "over"], [31, "exact"]]:
		var full: Dictionary = short_attempt.duplicate(true)
		for zone: Dictionary in full["zones"]:
			zone["delivered"] = int(state[0])
		assert_true(MissedPattern.zones_full(full), "%s is full" % str(state[1]))
		var fallback: Dictionary = MissedPattern.fallback_pattern(reference, full)
		assert_ne(fallback.get("kind"), MissedPattern.KIND_VALUE, "no 'Denser particles' when %s" % str(state[1]))
		assert_false(str(MissedPattern.find(level, full).get("kind", "")) == MissedPattern.KIND_VALUE, "find() either: %s" % str(state[1]))
	assert_false(MissedPattern.zones_full({}), "a record with no zones is not full")


func test_combos_and_sequences_come_before_the_fallbacks() -> void:
	var both: int = 0
	for level: LevelData in _levels():
		var record: Dictionary = _idle(level).get_attempt_record()
		var reference: Dictionary = MissedPattern.reference_patterns(level)
		if MissedPattern.fallback_pattern(reference, record).is_empty():
			continue
		both += 1
		var kind: String = str(MissedPattern.find(level, record)["kind"])
		assert_true(kind == MissedPattern.KIND_COMBO or kind == MissedPattern.KIND_SEQUENCE,
				"level %d: a missed combo or sequence wins over a fallback (got %s)" % [level.number, kind])
	assert_true(both > 0, "some idle attempt also has a fallback")


## Synthetic records: one reference turn and one attempt turn.
func _turn(turn: int, perfect: bool, collected_points: int, extra: Dictionary = {}) -> Dictionary:
	var record: Dictionary = {
		"turn": turn, "perfect": perfect, "collected": 1, "lost": 0, "in_equilibrium": true,
		"collected_points": collected_points, "multiplier": 1, "arrangement": [], "capped": [],
		"score_gained": collected_points + (GameTypes.PERFECT_TURN_BONUS if perfect else 0),
	}
	record.merge(extra, true)
	return record


func test_fallback_order_and_points() -> void:
	var reference: Dictionary = {"turns": [_turn(0, true, 50), _turn(1, true, 80)], "operators_unused": 2, "near_miss_bonus": GameTypes.NEAR_MISS_BONUS}
	var won: Dictionary = {"won": true, "stars": 2, "entropy_enabled": true, "operators_unused": 2, "near_miss_bonus": GameTypes.NEAR_MISS_BONUS}
	# Perfect before value, even when the value gap is larger.
	var attempt: Dictionary = won.duplicate(true)
	attempt["turns"] = [_turn(0, false, 50, {"lost": 1}), _turn(1, true, 10)]
	var pattern: Dictionary = MissedPattern.fallback_pattern(reference, attempt)
	assert_eq(pattern.get("kind"), MissedPattern.KIND_PERFECT, "perfect first")
	assert_eq(int(pattern.get("points", 0)), GameTypes.PERFECT_TURN_BONUS, "the turn-score gap, at least the bonus")
	assert_eq(pattern.get("turns"), [1])
	# Then value: the summed gap of collected points x multiplier.
	attempt["turns"] = [_turn(0, true, 30), _turn(1, true, 60, {"multiplier": 1})]
	pattern = MissedPattern.fallback_pattern(reference, attempt)
	assert_eq(pattern.get("kind"), MissedPattern.KIND_VALUE, "then value")
	assert_eq(int(pattern.get("points", 0)), 40)
	assert_eq(pattern.get("turns"), [1, 2])
	# Then the end bonuses, the larger first.
	attempt["turns"] = reference["turns"].duplicate(true)
	attempt["near_miss_bonus"] = 0
	attempt["operators_unused"] = 1
	assert_eq(MissedPattern.fallback_pattern(reference, attempt).get("kind"), MissedPattern.KIND_NEAR_MISS, "200 for the near miss beats 50")
	attempt["operators_unused"] = 0
	assert_eq(MissedPattern.fallback_pattern(reference, attempt).get("kind"), MissedPattern.KIND_NEAR_MISS, "200 for the near miss beats 100 for two operators")
	reference["operators_unused"] = 6
	assert_eq(MissedPattern.fallback_pattern(reference, attempt).get("kind"), MissedPattern.KIND_EFFICIENCY, "six operators beat the near miss")
	for text: String in [MissedPattern.near_miss_text(), MissedPattern.efficiency_text()]:
		_assert_no_spoiler(text, "end bonus text")


## The one case without a pattern below 3 stars: a failure that matched the
## best known play on every turn it played (the rest it never played).
func test_no_fallback_for_a_failure_that_matched_every_played_turn() -> void:
	var reference: Dictionary = {"turns": [_turn(0, true, 50), _turn(1, true, 80)], "operators_unused": 1, "near_miss_bonus": 0}
	var failed: Dictionary = {"won": false, "stars": 0, "entropy_enabled": true, "operators_unused": 0, "near_miss_bonus": 0, "turns": [_turn(0, true, 50)]}
	assert_eq(MissedPattern.fallback_pattern(reference, failed), {}, "unplayed turns and end bonuses are not compared on a failure")
	failed["won"] = true
	failed["turns"] = reference["turns"].duplicate(true)
	assert_eq(MissedPattern.fallback_pattern(reference, failed).get("kind"), MissedPattern.KIND_EFFICIENCY, "a win compares the end bonuses")


## The rule of a perfect wave names a Kin only where the level gives one. Every
## level without a gauge does, so there is no form for one with neither.
func test_every_level_without_a_gauge_gives_a_kin() -> void:
	var without: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n])
		if level.stock_of(GameTypes.OpType.ADDER) == 0:
			without.append(n)
			assert_true(level.entropy_enabled, "level %d has a gauge" % n)
	assert_eq(without, [41, 57] as Array[int], "the levels with no Kin")


func test_fallback_texts() -> void:
	# The words of the card (mobile audit G6): whole sentences, "wave", "piece",
	# and the number on a particle instead of "density".
	var lost: Array[String] = ["Some particles were lost."]
	assert_eq(MissedPattern.perfect_text([3], lost, false),
			"Make wave 3 perfect. A wave is perfect when something reaches an Observer, no particle is lost and no Kin is given more than 9. It earns 100 points. Some particles were lost.")
	var both: Array[String] = ["Nothing reached an Observer.", "Chaos ended outside the Equilibrium zone."]
	var text: String = MissedPattern.perfect_text([1, 2], both, true)
	assert_eq(text, "Make waves 1 and 2 perfect. A wave is perfect when something reaches an Observer, no particle is lost, no Kin is given more than 9 and chaos ends in the Equilibrium zone. It earns 100 points. Nothing reached an Observer. Chaos ended outside the Equilibrium zone.")
	assert_eq(MissedPattern.value_text([2], 18, 15, ""), "On wave 2 the best play brings particles worth 18 to the Observers; this try brought 15.")
	assert_eq(MissedPattern.efficiency_text(), "End with fewer pieces on the board, as the best play does. Each piece you keep in the tray earns 50 points. Look for one that does not change where the particles go.")
	assert_eq(MissedPattern.near_miss_text(), "End the last wave with chaos inside the Equilibrium zone, at most 5 from an edge. That earns 200 points.")
	assert_eq(MissedPattern.balance_text(4, true, 30.0, 70.0), "End wave 4 with chaos inside the Equilibrium zone, from 30% to 70%. The best play does; this try ended above it.")
	assert_eq(MissedPattern.balance_text(4, false, 30.0, 70.0), "End wave 4 with chaos inside the Equilibrium zone, from 30% to 70%. The best play does; this try ended below it.")
	for sample: String in [text, MissedPattern.value_text([2, 4], 18, 15, "Let more particles of one type meet at a Kin before they are collected.")]:
		_assert_no_spoiler(sample, "fallback text")
	# The spoiler check itself catches cell words.
	var cells: RegEx = RegEx.create_from_string("\\b(rows?|columns?|cells?)\\b|[\\[(]\\s*\\d")
	assert_true(cells.search("the cell at the top") != null and cells.search("[3, 4]") != null and cells.search("arrow") == null, "the pattern")


# ----------------------------------------------------------------------------
# Texts
# ----------------------------------------------------------------------------

func test_change_text_kinds() -> void:
	var adder: int = GameTypes.OpType.ADDER
	var multiplier: int = GameTypes.OpType.MULTIPLIER
	var subtractor: int = GameTypes.OpType.SUBTRACTOR
	var base: Dictionary = {"sequence": [multiplier, subtractor], "wave": 0, "never": true, "short": true, "turns": [2], "reference_count": 2, "attempt_count": 0}
	assert_eq(MissedPattern.change_text(base, [[subtractor, multiplier]]), "Same pieces, new order: send the Amplitude circle particles through an Echo and then a Tide, in that order.", "the same operators, swapped")
	assert_eq(MissedPattern.change_text(base, [[multiplier]]), "After the Echo, send the Amplitude circle particles on through a Tide.", "half done")
	assert_eq(MissedPattern.change_text(base, [[adder]]), "Send the Amplitude circle particles through two pieces, not one: an Echo and then a Tide.", "one operator short")
	assert_eq(MissedPattern.change_text(base, []), "Send the Amplitude circle particles through two pieces on their way to an Observer: an Echo and then a Tide.", "nothing collected")
	# A combo fires where its last operator acts, not at a collector: level
	# 23's Full Spectrum ends in a shatter, so its advice names no Observer.
	var combo: Dictionary = base.duplicate(true)
	combo["kind"] = MissedPattern.KIND_COMBO
	assert_eq(MissedPattern.change_text(combo, []), "Send %s through two pieces: an Echo and then a Tide." % MissedPattern.particles_text(0), "a combo is not about collecting")
	combo["sequence"] = [multiplier]
	assert_false(MissedPattern.change_text(combo, []).contains("Observer"), "a one-step combo either")
	var fewer: Dictionary = base.duplicate(true)
	fewer["never"] = false
	fewer["attempt_count"] = 1
	assert_true(MissedPattern.change_text(fewer, []).begins_with("Do it more often"), "completed fewer times")
	var late: Dictionary = base.duplicate(true)
	late["never"] = false
	late["short"] = false
	late["turns"] = [3]
	assert_true(MissedPattern.change_text(late, []).begins_with("Keep it going on wave 3"), "same total, missing on one turn")
	for text: String in [MissedPattern.change_text(base, [[subtractor, multiplier]]), MissedPattern.change_text(base, [[multiplier]])]:
		_assert_no_spoiler(text, "change text")
		assert_true(text.contains(MissedPattern.particles_text(0)), "names the particles by type and shape: " + text)


func test_names_and_words() -> void:
	var adder: int = GameTypes.OpType.ADDER
	var multiplier: int = GameTypes.OpType.MULTIPLIER
	assert_eq(MissedPattern.sequence_name([adder]), "Through a Kin")
	assert_eq(MissedPattern.sequence_name([adder, multiplier]), "Kin then Echo")
	assert_eq(MissedPattern.sequence_words([adder, multiplier]), "a Kin and then an Echo")
	assert_eq(MissedPattern.waves_text([3]), "wave 3")
	assert_eq(MissedPattern.waves_text([1, 2, 4]), "waves 1, 2 and 4")
	assert_eq(MissedPattern.particles_text(-1), "the particles")
	var stream: String = MissedPattern.particles_text(1)
	assert_true(stream.contains(GameTypes.particle_type_name(1)) and stream.contains(GameTypes.PARTICLE_SHAPE_NAMES[1]), "type and shape: " + stream)
	assert_eq(MissedPattern.spoken({}), "")


## The attempt record groups endings by end + chain + last operator cell
## only: the wave is a split of the count, never a second row (two rows
## doubled the "Combo left half done" cost in AttemptAnalysis). The old level 7 board's
## solution without its first action sends two waves out past one Adder.
func test_endings_split_their_count_by_wave_without_new_rows() -> void:
	var level: LevelData = _pressure_board()
	var first: Array = level.solution_actions(0).duplicate(true)
	first.remove_at(0)
	var session: GameSession = _play_plan(level, {0: first})
	var shared: int = 0
	for record: Dictionary in session.get_attempt_record()["turns"]:
		var seen: Dictionary = {}
		for ending: Dictionary in record["endings"]:
			var key: String = "%s|%s|%s" % [ending["end"], str(ending["chain"]), str(ending["cell"])]
			assert_false(seen.has(key), "turn %d: one row for %s" % [int(record["turn"]), key])
			seen[key] = true
			var waves: Dictionary = ending["waves"]
			var total: int = 0
			for wave: Variant in waves:
				total += int(waves[wave])
			assert_eq(total, int(ending["count"]), "turn %d: the wave split adds up to the count" % int(record["turn"]))
			if waves.size() > 1:
				shared += 1
	assert_true(shared > 0, "some ending carries two waves")


## A debug spawn has no source: its wave is its type at spawn, and the shards
## a Divider makes from it (new particles, some of another type) inherit it.
func test_divider_shards_of_a_debug_spawn_keep_its_wave() -> void:
	var level: LevelData = make_level({"sources": [{"position": [0, 3], "type": "red", "direction": "right", "wave": [1, 1]}]})
	var session: GameSession = GameSession.create(level)
	assert_true(session.apply_action({"op": "place", "type": "divider", "pos": [3, 2], "dir": "down"}), "the Divider is placed")
	assert_true(session.debug_queue_spawn(GameTypes.ParticleType.RED, 5, Vector2i(3, 0), Vector2i.DOWN), "the debug spawn is queued")
	session.resolve_pulse()
	var checked: int = 0
	for ending: Dictionary in session.get_attempt_record()["turns"][0]["endings"]:
		if not (ending["chain"] as Array).has(int(GameTypes.OpType.DIVIDER)):
			continue
		checked += 1
		assert_eq((ending["waves"] as Dictionary).keys(), [int(GameTypes.ParticleType.RED)], "the shards stay on the red wave: %s" % str(ending))
	assert_true(checked > 0, "the shards were recorded")


## Two debug spawns split by one Divider in the same step: each shard keeps
## the wave of the particle it came from, not the first input's.
func test_shards_of_two_debug_spawns_keep_their_own_waves() -> void:
	var level: LevelData = make_level({"sources": [{"position": [0, 3], "type": "red", "direction": "right", "wave": [1, 1]}]})
	var session: GameSession = GameSession.create(level)
	assert_true(session.apply_action({"op": "place", "type": "divider", "pos": [3, 2], "dir": "down"}), "the Divider is placed")
	assert_true(session.debug_queue_spawn(GameTypes.ParticleType.RED, 5, Vector2i(3, 0), Vector2i.DOWN), "red queued")
	assert_true(session.debug_queue_spawn(GameTypes.ParticleType.BLUE, 5, Vector2i(3, 0), Vector2i.DOWN), "blue queued")
	session.resolve_pulse()
	var per_wave: Dictionary = {}
	for ending: Dictionary in session.get_attempt_record()["turns"][0]["endings"]:
		if not (ending["chain"] as Array).has(int(GameTypes.OpType.DIVIDER)):
			continue
		var waves: Dictionary = ending["waves"]
		for wave: Variant in waves:
			per_wave[int(wave)] = int(per_wave.get(int(wave), 0)) + int(waves[wave])
	assert_eq(per_wave.get(int(GameTypes.ParticleType.RED), 0), per_wave.get(int(GameTypes.ParticleType.BLUE), 0), "as many red shards as blue: %s" % str(per_wave))
	assert_true(int(per_wave.get(int(GameTypes.ParticleType.BLUE), 0)) > 0, "the blue shards are on the blue wave")


## A combo's wave is the wave of the particles its operation acted on, and
## a combo that two waves trigger names none. Traced by hand on the stored
## solutions: the old level 8 board's Perfect Loop is once carried by blue
## ("old 8"), level 47's Quantum Collapse once by blue, level 61's Full
## Spectrum and level 63's Quantum Collapse by another wave on a later turn;
## level 62's Perfect Loop is always red (a chain-based guess once said
## green), and so are the Perfect Loops of levels 38 and 44, whose
## particles are all Amplitude (64-level numbering, first world Task 6.1).
func test_a_combo_names_a_wave_only_when_one_wave_carries_it() -> void:
	var waves: Dictionary = {}
	var boards: Array[LevelData] = _levels()
	boards.append(_collapse_board())
	for level: LevelData in boards:
		var prefix: String = ("old %d" if level.name.ends_with("(old board)") else "%d") % level.number
		var reference: Dictionary = MissedPattern.reference_patterns(level)
		for pattern: Dictionary in reference["patterns"]:
			if String(pattern["kind"]) == MissedPattern.KIND_COMBO:
				waves["%s %s" % [prefix, pattern["id"]]] = int(pattern["wave"])
	for unnamed: String in ["old 8 perfect_loop", "47 quantum_collapse", "61 full_spectrum", "63 quantum_collapse"]:
		assert_eq(waves.get(unnamed, -2), -1, "%s names no wave" % unnamed)
	for red_loop: String in ["38 perfect_loop", "44 perfect_loop", "62 perfect_loop"]:
		assert_eq(waves.get(red_loop, -2), int(GameTypes.ParticleType.RED), "%s is red" % red_loop)
	# Bystander inputs of the same Merger (the other wave's particle, or a
	# pass-through) do not trigger the combo, so they must not clear its wave.
	assert_eq(waves.get("55 fragment_gather_resolve", -2), int(GameTypes.ParticleType.BLUE), "level 55's is blue")
	# Level 58's Adder merges blue with red shards; the merged particle keeps
	# the red shards' history (Divider first), so the combo is red's.
	for red: String in ["58 fragment_gather_resolve", "58 full_spectrum"]:
		assert_eq(waves.get(red, -2), int(GameTypes.ParticleType.RED), "%s is red" % red)


## A merged particle takes the wave of the input whose history it keeps (the
## Adder's donor), not the wave of its first member: level 58's advice must
## never tell the blue wave to pass the Divider that only red passes.
func test_a_merge_takes_the_wave_of_the_history_it_keeps() -> void:
	var adder: int = GameTypes.OpType.ADDER
	var divider: int = GameTypes.OpType.DIVIDER
	var event: Dictionary = {"t": &"operate", "op": adder, "inputs": [1, 2, 3],
		"outputs": [{"id": 9, "chain": [divider, adder]}],
		"actions": [{"kind": GameTypes.KIND_MERGE, "inputs": [1, 2, 3], "outputs": [9]}]}
	var waves: Dictionary = {1: 1, 2: 1, 3: 0}
	var chains: Dictionary = {1: [], 2: [], 3: [divider]}
	assert_eq(GameSession.operate_output_waves(event, waves, chains), {9: 0}, "the donor's wave")
	chains[3] = []
	event["outputs"] = [{"id": 9, "chain": [adder]}]
	assert_eq(GameSession.operate_output_waves(event, waves, chains), {9: 1}, "equal histories: the first input")
	waves[9] = 2
	assert_eq(GameSession.operate_output_waves(event, waves, chains), {}, "a surviving id keeps its wave")
	var pattern: Dictionary = MissedPattern.find(_level(58), _idle(_level(58)).get_attempt_record())
	assert_eq(int(pattern.get("wave", -1)), int(GameTypes.ParticleType.RED), "level 58 names red: %s" % str(pattern.get("change", "")))


## The advice names the pattern's wave, so its counts and half-done steps
## come from that wave's chains only. Level 60's Fragment-Gather-Resolve is
## blue; with its first Divider swapped for an Adder only a red [Adder]
## chain is collected, which must not become "through three operators, not
## one" on the blue wave.
func test_combo_advice_reads_only_its_own_waves_chains() -> void:
	var level: LevelData = _level(60)
	var first: Array = level.solution_actions(0).duplicate(true)
	(first[0] as Dictionary)["type"] = "adder"
	var session: GameSession = _play_plan(level, {0: first})
	var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
	assert_eq(str(pattern.get("id", "")), "fragment_gather_resolve", "the combo is the pattern")
	assert_eq(int(pattern.get("wave", -1)), int(GameTypes.ParticleType.BLUE), "it is blue")
	assert_false(str(pattern.get("change", "")).contains("not one"), "no count from the red chain: %s" % str(pattern.get("change", "")))
