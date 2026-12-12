extends "res://tests/test_base.gd"
## Follow me (spec 15.30 as amended 2026-12-11; FollowPlan's header): the pure
## model of the demo that levels 1-12 play after a try that was not won.
##
## The shipped waves are read from the REAL level files 1-12 through
## LevelData.load_from_file() and HintPlanner.target_arrangement(), and
## _play_level() is a truthful model of the player: a place appears facing the
## place direction, one tap turns one step clockwise, a move keeps its facing,
## and a step that turned its operator leaves the place direction on that
## facing (GameBoard._place_dir). The pinned table of the teaching levels 1,
## 4, 7, 10 is the one of the design, section 5; the practice levels 2-3,
## 5-6, 8-9 and 11-12 (2026-12-12) are pinned from what FollowPlan computes,
## checked by hand against each file's "solution" and "_design".

const FollowPlan := preload("res://src/systems/follow_plan.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")

const LEVEL_FILE: String = "res://src/levels/data/world_1/level_%02d.json"
## Waves per level with the demo, 1 to TutorialPolicy.FOLLOW_LAST_LEVEL: the
## teaching levels 1, 4, 7, 10 (the old 1-4, spec 15.40) and the practice
## levels 2-3, 5-6, 8-9, 11-12. test_waves_cover_every_follow_level holds it
## to the level files.
const WAVES: Dictionary[int, int] = {
	1: 1, 2: 2, 3: 3, 4: 2, 5: 2, 6: 3,
	7: 2, 8: 2, 9: 3, 10: 2, 11: 3, 12: 3,
}


func _level(number: int) -> LevelData:
	var level: LevelData = LevelData.load_from_file(LEVEL_FILE % number)
	assert_true(level.is_valid(), "level %d loads" % number)
	return level


func _entry(pos: Vector2i, dir: Vector2i, order: int = 0, type: int = ADDER) -> Dictionary:
	return {"type": type, "pos": pos, "dir": dir, "order": order}


func _list(entries: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in entries:
		out.append(entry)
	return out


## Does `steps` on `session` as the player would. Returns the place direction
## afterwards. Fails the test when a step cannot be done or lies about the
## facing its operator starts with.
func _apply(session: GameSession, steps: Array[Dictionary], place_dir: Vector2i) -> Vector2i:
	var facing: Vector2i = place_dir
	for step: Dictionary in steps:
		var pos: Vector2i = step["pos"]
		var from: Vector2i = step["from"]
		var kind: StringName = step["kind"]
		if kind == FollowPlan.KIND_PLACE:
			assert_eq(from, pos, "a place has from == pos")
			assert_eq(step["dir_from"], facing, "a place appears facing the place direction")
			assert_true(session.place_operator(int(step["type"]), pos, facing), "place on %s" % pos)
		elif kind == FollowPlan.KIND_MOVE:
			var moved: OperatorBase = session.get_operator(from)
			assert_not_null(moved, "a move has an operator on its source %s" % from)
			if moved == null:
				continue
			assert_eq(step["dir_from"], moved.dir, "a move keeps its source's facing")
			assert_true(session.move_operator(from, pos), "move %s -> %s" % [from, pos])
		else:
			assert_eq(kind, FollowPlan.KIND_TURN)
			assert_eq(from, pos, "a turn has from == pos")
			var turned: OperatorBase = session.get_operator(pos)
			assert_not_null(turned, "a turn has an operator on %s" % pos)
			if turned == null:
				continue
			assert_eq(step["dir_from"], turned.dir, "a turn starts from the facing on the board")
		var taps: int = step["taps"]
		for i: int in taps:
			assert_true(session.rotate_operator(pos), "tap %d on %s" % [i + 1, pos])
		var op: OperatorBase = session.get_operator(pos)
		assert_not_null(op)
		if op == null:
			continue
		assert_eq(op.dir, step["dir"], "the taps end on the step's facing")
		assert_eq(op.type, step["type"])
		if taps > 0:
			facing = op.dir
	return facing


## Plays level `number` by doing only what FollowPlan.steps() says, wave by
## wave, facing starting right. Returns the steps of each wave.
func _play_level(number: int) -> Array:
	var level: LevelData = _level(number)
	var session: GameSession = GameSession.create(level)
	var place_dir: Vector2i = RIGHT
	var waves: Array = []
	for turn: int in int(WAVES[number]):
		var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
		assert_false(target.is_empty(), "level %d wave %d has a stored arrangement" % [number, turn + 1])
		var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), target, session, place_dir)
		waves.append(steps)
		place_dir = _apply(session, steps, place_dir)
		var now: Array[Dictionary] = HintPlanner.arrangement_of(session)
		assert_true(FollowPlan.matches(now, target), "level %d wave %d: the steps reach the target exactly" % [number, turn + 1])
		assert_eq(FollowPlan.marks(now, target, session).size(), 0, "no mark is left once matched")
		assert_eq(FollowPlan.steps(now, target, session, place_dir).size(), 0, "no step is left once matched")
		session.resolve_pulse()
		if not session.is_finished:
			assert_true(session.begin_plan())
	assert_true(session.is_finished, "level %d ends after its waves" % number)
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "level %d is won by following" % number)
	return waves


func _check_step(step: Dictionary, kind: StringName, pos: Vector2i, from: Vector2i, dir_from: Vector2i, dir: Vector2i, taps: int, what: String) -> void:
	assert_eq(step["kind"], kind, what + " kind")
	assert_eq(step["type"], ADDER, what + " type")
	assert_eq(step["pos"], pos, what + " pos")
	assert_eq(step["from"], from, what + " from")
	assert_eq(step["dir_from"], dir_from, what + " dir_from")
	assert_eq(step["dir"], dir, what + " dir")
	assert_eq(step["taps"], taps, what + " taps")


func _taps(steps: Array[Dictionary]) -> int:
	var total: int = 0
	for step: Dictionary in steps:
		total += int(step["taps"])
	return total


# ----------------------------------------------------------------------------
# cw_taps
# ----------------------------------------------------------------------------

func test_cw_taps_all_sixteen_pairs() -> void:
	var dirs: Array[Vector2i] = [UP, RIGHT, DOWN, LEFT]
	for a: int in 4:
		for b: int in 4:
			assert_eq(FollowPlan.cw_taps(dirs[a], dirs[b]), (b - a + 4) % 4, "%s -> %s" % [dirs[a], dirs[b]])


func test_cw_taps_agrees_with_the_games_rotation() -> void:
	for from: Vector2i in GameTypes.DIRECTIONS:
		for to: Vector2i in GameTypes.DIRECTIONS:
			var dir: Vector2i = from
			for i: int in FollowPlan.cw_taps(from, to):
				dir = GameTypes.rotate_cw(dir)
			assert_eq(dir, to)


func test_cw_taps_of_no_direction_is_zero() -> void:
	assert_eq(FollowPlan.cw_taps(Vector2i.ZERO, UP), 0)
	assert_eq(FollowPlan.cw_taps(UP, Vector2i.ZERO), 0)


# ----------------------------------------------------------------------------
# The shipped waves (design section 5)
# ----------------------------------------------------------------------------

func test_level_1_wave_1() -> void:
	var waves: Array = _play_level(1)
	var steps: Array[Dictionary] = waves[0]
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_PLACE, Vector2i(0, 2), Vector2i(0, 2), RIGHT, RIGHT, 0, "1.1")
	assert_near(FollowPlan.duration(steps), 1.9)


func test_level_4_wave_1_places_the_right_facing_one_first() -> void:
	var waves: Array = _play_level(4)
	var steps: Array[Dictionary] = waves[0]
	assert_eq(steps.size(), 2)
	_check_step(steps[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0, "4.1 a")
	_check_step(steps[1], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), RIGHT, DOWN, 1, "4.1 b")
	assert_near(FollowPlan.duration(steps), 3.25)


func test_level_4_wave_2_moves_then_turns_three_times() -> void:
	var waves: Array = _play_level(4)
	var steps: Array[Dictionary] = waves[1]
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(2, 2), RIGHT, UP, 3, "4.2")
	assert_near(FollowPlan.duration(steps), 3.95)


func test_level_7_waves() -> void:
	var waves: Array = _play_level(7)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(3, 1), Vector2i(3, 1), RIGHT, LEFT, 2, "7.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(3, 1), LEFT, LEFT, 0, "7.2")
	assert_near(FollowPlan.duration(second), 2.6)


func test_level_10_waves() -> void:
	var waves: Array = _play_level(10)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, UP, 3, "10.1")
	assert_near(FollowPlan.duration(first), 3.25)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), UP, RIGHT, 1, "10.2")
	assert_near(FollowPlan.duration(second), 2.35)


# The practice levels (2026-12-12). Each a Kin only; the comment is the
# file's solution as the player repeats it.

## Next Column: a Kin at [0,2]; then moved one column to [1,2].
func test_level_2_waves() -> void:
	var waves: Array = _play_level(2)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(0, 2), Vector2i(0, 2), RIGHT, RIGHT, 0, "2.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(1, 2), Vector2i(0, 2), RIGHT, RIGHT, 0, "2.2")
	assert_near(FollowPlan.duration(second), 2.6)


## Three Streams: a Kin at [1,1], moved to [2,1], then to [0,1], facing right.
func test_level_3_waves() -> void:
	var waves: Array = _play_level(3)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(1, 1), Vector2i(1, 1), RIGHT, RIGHT, 0, "3.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(1, 1), RIGHT, RIGHT, 0, "3.2")
	assert_near(FollowPlan.duration(second), 2.6)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(0, 1), Vector2i(2, 1), RIGHT, RIGHT, 0, "3.3")
	assert_near(FollowPlan.duration(third), 2.6)


## Down, Then Right: a Kin at [2,1] turned down; then moved to [1,3] (still
## facing down) and turned right, three taps.
func test_level_5_waves() -> void:
	var waves: Array = _play_level(5)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, DOWN, 1, "5.1")
	assert_near(FollowPlan.duration(first), 2.35)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(1, 3), Vector2i(2, 1), DOWN, RIGHT, 3, "5.2")
	assert_near(FollowPlan.duration(second), 3.95)


## Switchback: the Z ([3,2] right first, no tap, then [3,0] turned down: 1 tap
## against 4 in the file's order); the top Kin moved to [3,3] and turned up;
## then moved to [1,2] and turned right.
func test_level_6_waves() -> void:
	var waves: Array = _play_level(6)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 2)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(3, 2), Vector2i(3, 2), RIGHT, RIGHT, 0, "6.1 a")
	_check_step(first[1], FollowPlan.KIND_PLACE, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1, "6.1 b")
	assert_near(FollowPlan.duration(first), 3.25)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(3, 0), DOWN, UP, 2, "6.2")
	assert_near(FollowPlan.duration(second), 3.5)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(1, 2), Vector2i(3, 3), UP, RIGHT, 1, "6.3")
	assert_near(FollowPlan.duration(third), 3.05)


## Meeting Point: a Kin at [2,2] turned down; then moved up to [2,1].
func test_level_8_waves() -> void:
	var waves: Array = _play_level(8)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, DOWN, 1, "8.1")
	assert_near(FollowPlan.duration(first), 2.35)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(2, 2), DOWN, DOWN, 0, "8.2")
	assert_near(FollowPlan.duration(second), 2.6)


## Crossroads: a Kin at [2,2] turned left (the place direction is left from
## then on); moved to [3,2]; then moved to [4,2] and a second Kin placed at
## [2,2], already facing left (the file's order, a tie at no tap).
func test_level_9_waves() -> void:
	var waves: Array = _play_level(9)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, LEFT, 2, "9.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(2, 2), LEFT, LEFT, 0, "9.2")
	assert_near(FollowPlan.duration(second), 2.6)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 2)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(4, 2), Vector2i(3, 2), LEFT, LEFT, 0, "9.3 a")
	_check_step(third[1], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), LEFT, LEFT, 0, "9.3 b")
	assert_near(FollowPlan.duration(third), 3.5)


## Either Way: a Kin at [2,1] facing right; turned half round to the left;
## turned back to the right.
func test_level_11_waves() -> void:
	var waves: Array = _play_level(11)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, RIGHT, 0, "11.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), RIGHT, LEFT, 2, "11.2")
	assert_near(FollowPlan.duration(second), 2.8)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), LEFT, RIGHT, 2, "11.3")
	assert_near(FollowPlan.duration(third), 2.8)


## Separate Ways: the corner Kin [2,0] turned left; then a Kin at [2,1]
## (placed from left, one tap up) before the corner Kin turns right (3 taps
## against 5 the other way round); then the column Kin moved to [3,2] (still
## up), a Kin placed at [3,0] (already right) and the corner Kin turned back
## left. The longest demo of levels 1-12.
func test_level_12_waves() -> void:
	var waves: Array = _play_level(12)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), RIGHT, LEFT, 2, "12.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 2)
	_check_step(second[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), LEFT, UP, 1, "12.2 a")
	_check_step(second[1], FollowPlan.KIND_TURN, Vector2i(2, 0), Vector2i(2, 0), LEFT, RIGHT, 2, "12.2 b")
	assert_near(FollowPlan.duration(second), 4.15)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 3)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(2, 1), UP, UP, 0, "12.3 a")
	_check_step(third[1], FollowPlan.KIND_PLACE, Vector2i(3, 0), Vector2i(3, 0), RIGHT, RIGHT, 0, "12.3 b")
	_check_step(third[2], FollowPlan.KIND_TURN, Vector2i(2, 0), Vector2i(2, 0), RIGHT, LEFT, 2, "12.3 c")
	assert_near(FollowPlan.duration(third), 5.3)


func test_waves_cover_every_follow_level() -> void:
	for number: int in range(1, TutorialPolicy.FOLLOW_LAST_LEVEL + 1):
		assert_true(WAVES.has(number), "level %d has the demo and is pinned here" % number)
		if WAVES.has(number):
			assert_eq(WAVES[number], _level(number).turns, "level %d: one demo per wave" % number)
	assert_eq(WAVES.size(), TutorialPolicy.FOLLOW_LAST_LEVEL, "no level past the demo's last")


## The demo never removes (FollowPlan's header): every step of every wave of
## levels 1-12 is a place, a move or a turn, and the wave before a level's
## next one leaves no spare behind, so no stored solution of these levels
## asks for a removal (an EXTRA mark before or after the steps would mean
## one). _play_level() checks that the steps reach the stored arrangement.
func test_no_follow_level_needs_a_removal() -> void:
	var kinds: Array[StringName] = [FollowPlan.KIND_PLACE, FollowPlan.KIND_MOVE, FollowPlan.KIND_TURN]
	for number: int in WAVES:
		var level: LevelData = _level(number)
		var session: GameSession = GameSession.create(level)
		var place_dir: Vector2i = RIGHT
		for turn: int in int(WAVES[number]):
			var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
			var before: Array[Dictionary] = HintPlanner.arrangement_of(session)
			for mark: Dictionary in FollowPlan.marks(before, target, session):
				assert_ne(mark["state"], FollowPlan.STATE_EXTRA, "level %d wave %d: %s is not wanted" % [number, turn + 1, mark["pos"]])
			var steps: Array[Dictionary] = FollowPlan.steps(before, target, session, place_dir)
			assert_false(steps.is_empty(), "level %d wave %d asks for a move" % [number, turn + 1])
			for step: Dictionary in steps:
				assert_true(kinds.has(StringName(step["kind"])), "level %d wave %d: %s" % [number, turn + 1, step["kind"]])
			place_dir = _apply(session, steps, place_dir)
			assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target), "level %d wave %d reaches the stored board" % [number, turn + 1])
			session.resolve_pulse()
			if not session.is_finished:
				assert_true(session.begin_plan())


func test_every_shipped_wave_is_under_the_longest_demo() -> void:
	for number: int in WAVES:
		for steps: Array[Dictionary] in _play_level(number):
			assert_true(FollowPlan.duration(steps) > 0.0)
			assert_true(FollowPlan.duration(steps) < FollowPlan.MAX_SEC, "level %d: %.2f s" % [number, FollowPlan.duration(steps)])


# ----------------------------------------------------------------------------
# The order of the steps
# ----------------------------------------------------------------------------

func test_level_4_wave_1_costs_one_tap_against_four_in_stored_order() -> void:
	var level: LevelData = _level(4)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	assert_eq(target[0]["pos"], Vector2i(2, 0), "the file places [2,0] first")
	assert_eq(target[1]["pos"], Vector2i(2, 2))
	var none: Array[Dictionary] = []
	assert_eq(_taps(FollowPlan.steps(none, target, session, RIGHT)), 1)
	# The stored order, by the same player: [2,0] appears facing right and
	# takes 1 tap to face down; then [2,2] appears facing down and takes 3.
	assert_eq(FollowPlan.cw_taps(RIGHT, DOWN) + FollowPlan.cw_taps(DOWN, RIGHT), 4)


func test_place_dir_down_flips_that_order() -> void:
	var level: LevelData = _level(4)
	var session: GameSession = GameSession.create(level)
	var none: Array[Dictionary] = []
	var steps: Array[Dictionary] = FollowPlan.steps(none, HintPlanner.target_arrangement(level, 0), session, DOWN)
	assert_eq(steps.size(), 2)
	_check_step(steps[0], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), DOWN, DOWN, 0, "a")
	# No tap was needed, so the place direction is still down.
	_check_step(steps[1], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), DOWN, RIGHT, 3, "b")
	assert_eq(_apply(session, steps, DOWN), RIGHT)


func test_a_tie_keeps_the_stored_order() -> void:
	var target: Array[Dictionary] = _list([_entry(Vector2i(1, 1), UP, 1), _entry(Vector2i(0, 0), UP, 2)])
	var none: Array[Dictionary] = []
	var steps: Array[Dictionary] = FollowPlan.steps(none, target, null, RIGHT)
	assert_eq(steps.size(), 2)
	assert_eq(steps[0]["pos"], Vector2i(1, 1))
	assert_eq(steps[0]["taps"], 3)
	assert_eq(steps[1]["pos"], Vector2i(0, 0))
	assert_eq(steps[1]["taps"], 0, "the place direction followed the first turn")


func test_more_steps_than_the_search_takes_keep_the_stored_order() -> void:
	var entries: Array = []
	for i: int in FollowPlan.PERMUTE_MAX + 1:
		entries.append(_entry(Vector2i(i, 0), DOWN if i == 0 else RIGHT, i + 1))
	var none: Array[Dictionary] = []
	var steps: Array[Dictionary] = FollowPlan.steps(none, _list(entries), null, RIGHT)
	assert_eq(steps.size(), FollowPlan.PERMUTE_MAX + 1)
	for i: int in steps.size():
		assert_eq(steps[i]["pos"], Vector2i(i, 0))


# ----------------------------------------------------------------------------
# Spares, stock, extras
# ----------------------------------------------------------------------------

## A cell of `session` that takes a Kin and is none of `taken`.
func _free_cell(session: GameSession, taken: Array[Vector2i]) -> Vector2i:
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if not taken.has(cell) and session.can_place(ADDER, cell):
				return cell
	fail("no free cell")
	return Vector2i(-1, -1)


func test_one_spare_feeds_one_move() -> void:
	var level: LevelData = _level(4)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	var spare: Vector2i = _free_cell(session, [Vector2i(2, 0), Vector2i(2, 2)])
	assert_true(session.place_operator(ADDER, spare, RIGHT))
	var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), target, session, RIGHT)
	assert_eq(steps.size(), 2)
	var kinds: Array[StringName] = []
	for step: Dictionary in steps:
		kinds.append(step["kind"])
		assert_ne(step["pos"], spare, "no step lands on or removes the spare's cell")
		if step["kind"] == FollowPlan.KIND_MOVE:
			assert_eq(step["from"], spare)
	kinds.sort()
	assert_eq(kinds, [FollowPlan.KIND_MOVE, FollowPlan.KIND_PLACE], "one move for the one spare, one place from stock")
	_apply(session, steps, RIGHT)
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target))


func test_a_move_takes_the_nearest_spare() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT), _entry(Vector2i(3, 2), RIGHT)])
	var target: Array[Dictionary] = _list([_entry(Vector2i(3, 3), RIGHT, 1)])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null, RIGHT)
	assert_eq(steps.size(), 1)
	assert_eq(steps[0]["kind"], FollowPlan.KIND_MOVE)
	assert_eq(steps[0]["from"], Vector2i(3, 2))
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, null)
	assert_eq(marks.size(), 2)
	assert_eq(marks[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(marks[0]["pos"], Vector2i(3, 3))
	assert_eq(marks[0]["from"], Vector2i(3, 2))
	assert_eq(marks[1]["state"], FollowPlan.STATE_EXTRA)
	assert_eq(marks[1]["pos"], Vector2i(0, 0))


func test_no_place_without_stock() -> void:
	var level: LevelData = _level(1)
	var session: GameSession = GameSession.create(level)
	# Asked while the one Kin is still in stock (can_place() needs stock).
	var other: Vector2i = _free_cell(session, [Vector2i(0, 2)])
	assert_true(session.place_operator(ADDER, Vector2i(0, 2), RIGHT))
	assert_eq(session.stock_remaining(ADDER), 0)
	var target: Array[Dictionary] = _list([_entry(Vector2i(0, 2), RIGHT, 1), _entry(other, RIGHT, 2)])
	var current: Array[Dictionary] = HintPlanner.arrangement_of(session)
	assert_eq(FollowPlan.steps(current, target, session, RIGHT).size(), 0, "nothing in stock, nothing spare: no step")
	assert_false(FollowPlan.matches(current, target))
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, session)
	assert_eq(marks.size(), 1, "the cell still shows where an operator is wanted")
	assert_eq(marks[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(marks[0]["pos"], other)
	assert_eq(marks[0]["from"], other)


func test_an_extra_blocks_matches_and_is_a_mark_not_a_step() -> void:
	var level: LevelData = _level(4)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	for entry: Dictionary in target:
		assert_true(session.place_operator(int(entry["type"]), entry["pos"], entry["dir"]))
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target))
	var extra: Vector2i = _free_cell(session, [])
	assert_true(session.place_operator(ADDER, extra, LEFT))
	var current: Array[Dictionary] = HintPlanner.arrangement_of(session)
	assert_false(FollowPlan.matches(current, target))
	assert_eq(FollowPlan.steps(current, target, session, RIGHT).size(), 0)
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, session)
	assert_eq(marks.size(), 1)
	assert_eq(marks[0]["state"], FollowPlan.STATE_EXTRA)
	assert_eq(marks[0]["pos"], extra)
	assert_eq(marks[0]["type"], ADDER)
	assert_eq(marks[0]["have_dir"], LEFT)


func test_marks_of_the_shipped_waves() -> void:
	var level: LevelData = _level(4)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	var marks: Array[Dictionary] = FollowPlan.marks(HintPlanner.arrangement_of(session), target, session)
	assert_eq(marks.size(), 2)
	for i: int in 2:
		assert_eq(marks[i]["state"], FollowPlan.STATE_EMPTY)
		assert_eq(marks[i]["type"], ADDER)
		assert_eq(marks[i]["pos"], target[i]["pos"], "marks keep the stored order")
		assert_eq(marks[i]["dir"], target[i]["dir"])
		assert_eq(marks[i]["from"], target[i]["pos"])
	# A Kin on a target cell facing another way: a turn mark.
	assert_true(session.place_operator(ADDER, Vector2i(2, 0), RIGHT))
	marks = FollowPlan.marks(HintPlanner.arrangement_of(session), target, session)
	assert_eq(marks.size(), 2)
	assert_eq(marks[0]["state"], FollowPlan.STATE_TURN)
	assert_eq(marks[0]["pos"], Vector2i(2, 0))
	assert_eq(marks[0]["dir"], DOWN)
	assert_eq(marks[0]["have_dir"], RIGHT)
	assert_eq(marks[1]["state"], FollowPlan.STATE_EMPTY)


func test_matches_ignores_the_order_of_the_entries() -> void:
	var a: Array[Dictionary] = _list([_entry(Vector2i(0, 0), UP, 1), _entry(Vector2i(1, 0), DOWN, 2)])
	var b: Array = [{"type": ADDER, "pos": Vector2i(1, 0), "dir": DOWN}, {"type": ADDER, "pos": Vector2i(0, 0), "dir": UP}]
	assert_true(FollowPlan.matches(a, b), "a board snapshot (no order key) matches too")
	b[0]["dir"] = LEFT
	assert_false(FollowPlan.matches(a, b))
	assert_true(FollowPlan.matches([], []))


# ----------------------------------------------------------------------------
# on_line
# ----------------------------------------------------------------------------

func test_on_line() -> void:
	var level: LevelData = _level(4)
	var stored: Array = HintPlanner.target_arrangements(level, 0, 1)
	assert_eq(stored.size(), 2)
	assert_true(FollowPlan.on_line([], stored), "nothing fired yet")
	# A fired wave as the board keeps it: OperatorBase.snapshot() dictionaries.
	var fired: Array = []
	for entry: Dictionary in stored[0]:
		fired.append({"type": entry["type"], "pos": entry["pos"], "dir": entry["dir"]})
	fired.reverse()
	assert_true(FollowPlan.on_line([fired], stored))
	var off: Array = fired.duplicate(true)
	off[0]["dir"] = GameTypes.rotate_cw(off[0]["dir"])
	assert_false(FollowPlan.on_line([off], stored))
	assert_false(FollowPlan.on_line([fired, []], stored), "the second fired wave is not the stored one")
	assert_false(FollowPlan.on_line([fired], []), "more waves fired than stored")


# ----------------------------------------------------------------------------
# The timeline
# ----------------------------------------------------------------------------

func test_lights_are_never_faster_than_the_stage_allows() -> void:
	assert_true(FollowPlan.APPEAR_SEC >= UiStyle.LIGHT_EASE_MIN)
	assert_true(FollowPlan.SETTLE_SEC >= UiStyle.LIGHT_EASE_MIN)
	assert_true(FollowPlan.STILL_ALPHA < FollowPlan.PLAY_ALPHA)


## The light rule over the real timeline of every shipped wave, not only on
## the constants: each ghost takes at least UiStyle.LIGHT_EASE_MIN from
## nothing to its played strength, and the settle takes as long from the
## played strength to the still one.
func test_every_shipped_wave_eases_its_lights() -> void:
	const DT: float = 1.0 / 240.0
	for number: int in WAVES:
		for steps: Array[Dictionary] in _play_level(number):
			var total: float = FollowPlan.duration(steps)
			var dark_at: float = -1.0
			var settle_from: float = -1.0
			var t: float = 0.0
			while t < total:
				var pose: Dictionary = FollowPlan.pose_at(steps, t)
				var ghost: Dictionary = pose["ghost"]
				var alpha: float = float(ghost.get("alpha", 0.0))
				if ghost.is_empty() or alpha <= 0.0001:
					dark_at = t
				elif alpha >= FollowPlan.PLAY_ALPHA - 0.0001 and dark_at >= 0.0:
					assert_true(t - dark_at >= UiStyle.LIGHT_EASE_MIN - 2.0 * DT,
						"level %d: a ghost rose from nothing to whole in %.3f s" % [number, t - dark_at])
					dark_at = -1.0
				if int(pose["done_steps"]) == steps.size() and ghost.is_empty() and settle_from < 0.0:
					settle_from = t
				t += DT
			assert_true(settle_from >= 0.0 and total - settle_from >= UiStyle.LIGHT_EASE_MIN - 2.0 * DT,
				"level %d: the settle takes %.3f s" % [number, total - settle_from])


## The one part of the demo outside the light rule is the tap ring (spec
## 15.30 as amended 2026-12-11: a pointer mark in the focus colour, the
## tutorial stage's own, not a light). Its limits: one ring per tap and one
## beat (TAP_SEC) each, only over a ghost that is already whole and on its
## target cell, never during the lead, an appear, a slide, a rest or the
## settle, and at most three in a row (a turn is at most three taps).
func test_the_tap_ring_is_the_one_stated_exception() -> void:
	const DT: float = 1.0 / 240.0
	for number: int in WAVES:
		for steps: Array[Dictionary] in _play_level(number):
			var taps: int = 0
			for step: Dictionary in steps:
				assert_true(int(step["taps"]) <= 3, "level %d: a turn is at most three taps" % number)
				taps += int(step["taps"])
			var rings: int = 0
			var ring_time: float = 0.0
			var last_t: float = 2.0
			var total: float = FollowPlan.duration(steps)
			var t: float = 0.0
			while t < total:
				var pose: Dictionary = FollowPlan.pose_at(steps, t)
				var tap: Dictionary = pose["tap"]
				if tap.is_empty():
					last_t = 2.0
				else:
					var ghost: Dictionary = pose["ghost"]
					var tap_t: float = float(tap["t"])
					assert_true(tap_t >= 0.0 and tap_t <= 1.0, "a ring's age is a share of its beat")
					assert_true(not ghost.is_empty() and is_equal_approx(float(ghost["alpha"]), FollowPlan.PLAY_ALPHA), "level %d: a ring shows only over a whole ghost" % number)
					assert_eq(Vector2(tap["pos"]), ghost["at"], "level %d: on the ghost's own cell" % number)
					assert_true((pose["arrow"] as Dictionary).is_empty(), "level %d: never while it appears or slides" % number)
					if tap_t < last_t:
						rings += 1
					last_t = tap_t
					ring_time += DT
				t += DT
			assert_eq(rings, taps, "level %d: one ring per tap" % number)
			assert_near(ring_time, float(taps) * FollowPlan.TAP_SEC, "level %d: each ring lives one beat" % number, 3.0 * DT * float(maxi(taps, 1)))


func test_no_steps_no_time() -> void:
	var none: Array[Dictionary] = []
	assert_near(FollowPlan.duration(none), 0.0)
	var pose: Dictionary = FollowPlan.pose_at(none, 0.0)
	assert_true(pose["done"])
	assert_eq(pose["done_steps"], 0)


func test_pose_starts_dark_and_the_ghost_eases_in() -> void:
	var steps: Array[Dictionary] = _play_level(1)[0]
	var pose: Dictionary = FollowPlan.pose_at(steps, 0.0)
	assert_false(pose["done"])
	assert_eq(pose["done_steps"], 0)
	assert_true((pose["ghost"] as Dictionary).is_empty(), "nothing during the lead")
	assert_true((pose["ghost"] as Dictionary).is_empty() and (FollowPlan.pose_at(steps, FollowPlan.LEAD_SEC * 0.9)["ghost"] as Dictionary).is_empty())
	var early: Dictionary = FollowPlan.pose_at(steps, FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC * 0.25)["ghost"]
	var late: Dictionary = FollowPlan.pose_at(steps, FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC * 0.75)["ghost"]
	assert_eq(early["type"], ADDER)
	assert_eq(early["at"], Vector2(0.0, 2.0))
	assert_eq(early["dir"], RIGHT)
	assert_true(float(early["alpha"]) > 0.0)
	assert_true(float(early["alpha"]) < float(late["alpha"]))
	assert_true(float(late["alpha"]) < FollowPlan.PLAY_ALPHA)
	var rest: Dictionary = FollowPlan.pose_at(steps, FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + FollowPlan.REST_SEC * 0.5)
	assert_near(float(rest["ghost"]["alpha"]), FollowPlan.PLAY_ALPHA)
	assert_eq(rest["done_steps"], 0)
	assert_true((rest["tap"] as Dictionary).is_empty())
	assert_true((rest["arrow"] as Dictionary).is_empty())


func test_pose_taps_snap_the_facing_mid_beat() -> void:
	var steps: Array[Dictionary] = _play_level(10)[1]
	var beat: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC
	var before: Dictionary = FollowPlan.pose_at(steps, beat + FollowPlan.TAP_SEC * 0.25)
	assert_eq(before["tap"]["pos"], Vector2i(2, 1))
	assert_near(float(before["tap"]["t"]), 0.25)
	assert_eq(before["ghost"]["dir"], UP)
	var after: Dictionary = FollowPlan.pose_at(steps, beat + FollowPlan.TAP_SEC * 0.75)
	assert_near(float(after["tap"]["t"]), 0.75)
	assert_eq(after["ghost"]["dir"], RIGHT)
	# Three beats, each one clockwise step (level 10 wave 1: down, left, up).
	var three: Array[Dictionary] = _play_level(10)[0]
	var seen: Array[Vector2i] = []
	for i: int in 3:
		var pose: Dictionary = FollowPlan.pose_at(three, beat + FollowPlan.TAP_SEC * (float(i) + 0.75))
		seen.append(pose["ghost"]["dir"])
	assert_eq(seen, [DOWN, LEFT, UP])


func test_pose_slides_a_move_along_its_arrow() -> void:
	var steps: Array[Dictionary] = _play_level(7)[1]
	var appear: Dictionary = FollowPlan.pose_at(steps, FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC * 0.5)
	assert_eq(appear["ghost"]["at"], Vector2(3.0, 1.0), "the ghost lifts from the source")
	assert_eq(appear["arrow"]["from"], Vector2i(3, 1))
	assert_eq(appear["arrow"]["to"], Vector2i(2, 1))
	var slide: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC
	var mid: Dictionary = FollowPlan.pose_at(steps, slide + FollowPlan.SLIDE_SEC * 0.5)
	assert_near(float((mid["ghost"]["at"] as Vector2).x), 2.5)
	assert_near(float((mid["ghost"]["at"] as Vector2).y), 1.0)
	assert_eq(mid["ghost"]["dir"], LEFT, "a move keeps its facing")
	var arrived: Dictionary = FollowPlan.pose_at(steps, slide + FollowPlan.SLIDE_SEC + FollowPlan.REST_SEC * 0.5)
	assert_eq(arrived["ghost"]["at"], Vector2(2.0, 1.0))
	# A place has no arrow.
	var place: Array[Dictionary] = _play_level(7)[0]
	assert_true((FollowPlan.pose_at(place, FollowPlan.LEAD_SEC + 0.1)["arrow"] as Dictionary).is_empty())


func test_pose_counts_the_steps_done() -> void:
	var steps: Array[Dictionary] = _play_level(4)[0]
	var first_end: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + FollowPlan.REST_SEC
	assert_eq(FollowPlan.pose_at(steps, first_end - 0.01)["done_steps"], 0)
	var second: Dictionary = FollowPlan.pose_at(steps, first_end + 0.01)
	assert_eq(second["done_steps"], 1)
	assert_eq(second["ghost"]["at"], Vector2(2.0, 0.0), "the second ghost is the second step's")
	assert_near(float(second["alpha"]), FollowPlan.PLAY_ALPHA, "the steps done wait at the playing strength")


func test_pose_ends_on_the_still_picture() -> void:
	for number: int in WAVES:
		for steps: Array[Dictionary] in _play_level(number):
			var total: float = FollowPlan.duration(steps)
			var settling: Dictionary = FollowPlan.pose_at(steps, total - FollowPlan.SETTLE_SEC * 0.5)
			assert_false(settling["done"])
			assert_eq(settling["done_steps"], steps.size())
			assert_true((settling["ghost"] as Dictionary).is_empty())
			assert_true(float(settling["alpha"]) < FollowPlan.PLAY_ALPHA)
			assert_true(float(settling["alpha"]) > FollowPlan.STILL_ALPHA)
			for t: float in [total, total + 5.0]:
				var last: Dictionary = FollowPlan.pose_at(steps, t)
				assert_true(last["done"])
				assert_eq(last["done_steps"], steps.size())
				assert_near(float(last["alpha"]), FollowPlan.STILL_ALPHA)
				assert_true((last["ghost"] as Dictionary).is_empty())
				assert_true((last["arrow"] as Dictionary).is_empty())
				assert_true((last["tap"] as Dictionary).is_empty())
