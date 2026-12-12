extends "res://tests/test_base.gd"
## Follow me (spec 15.30 as amended 2026-12-11 and 2026-12-12; FollowPlan's
## header): the pure model of the demo that levels 1-19 play after a try that
## was not won and that levels 1-3 and the teaching levels play on a first
## visit (55-level numbering, spec 15.40 amended 2026-12-12).
##
## The shipped waves are read from the REAL level files (1-19 and the
## teaching levels 20, 23, 26, 29, 32, 36, 39, 42, 45, 48) through
## LevelData.load_from_file() and HintPlanner.target_arrangement(), and
## _play_level() is a truthful model of the player: a place appears facing the
## place direction, one tap turns one step clockwise, a move keeps its facing,
## and a step that turned its operator leaves the place direction on that
## facing (GameBoard._place_dir). The pinned table of the teaching levels 1,
## 5, 10, 15 is the one of the design, section 5; the practice levels 2-4,
## 6-9, 11-14 and 16-19 (2026-12-12) are pinned from what FollowPlan computes,
## checked by hand against each file's "solution" and "_design" (4, 8, 9, 13,
## 14, 18 and 19 in _practice_pins()); so are the
## teaching levels from 20 on (TEACH, _teach_pins(), 2026-12-12), the first
## waves the demo plays with removals, other types on target cells and THE
## FIT.

const FollowPlan := preload("res://src/systems/follow_plan.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")

const LEVEL_FILE: String = "res://src/levels/data/world_%d/level_%02d.json"
## Waves per level with the demo, 1 to TutorialPolicy.FOLLOW_LAST_LEVEL: the
## teaching levels 1, 5, 10, 15 (the old 1-4, spec 15.40) and the practice
## levels 2-4, 6-9, 11-14, 16-19. test_waves_cover_every_follow_level holds it
## to the level files.
const WAVES: Dictionary[int, int] = {
	1: 1, 2: 2, 3: 3, 4: 3, 5: 2, 6: 2, 7: 3, 8: 2, 9: 2,
	10: 2, 11: 2, 12: 3, 13: 2, 14: 2, 15: 2, 16: 3, 17: 3, 18: 2, 19: 2,
}
## The teaching levels after 19 (the CUE_LEVELS of
## test_level_progression_format from 20 on), whose first visit plays the
## demo too (owner 2026-12-12), with their waves. With WAVES they are every
## level the demo is pinned on.
const TEACH: Dictionary[int, int] = {
	20: 3, 23: 2, 26: 4, 29: 3, 32: 3, 36: 3, 39: 3, 42: 3, 45: 2, 48: 4,
}


func _level(number: int) -> LevelData:
	var level: LevelData = LevelData.load_from_file(LEVEL_FILE % [GameTypes.world_of(number), number])
	assert_true(level.is_valid(), "level %d loads" % number)
	return level


func _entry(pos: Vector2i, dir: Vector2i, order: int = 0, type: int = ADDER) -> Dictionary:
	return {"type": type, "pos": pos, "dir": dir, "order": order}


## The waves of `number` the demo is pinned on (WAVES, then TEACH).
func _waves(number: int) -> int:
	return int(WAVES[number]) if WAVES.has(number) else int(TEACH[number])


## Every level the demo is pinned on: 1-19, then the teaching levels.
func _pinned_levels() -> Array[int]:
	var out: Array[int] = []
	for number: int in WAVES:
		out.append(number)
	for number: int in TEACH:
		out.append(number)
	return out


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
		elif kind == FollowPlan.KIND_REMOVE:
			assert_eq(from, pos, "a removal has from == pos")
			assert_eq(step["taps"], 0, "a removal has no tap")
			var removed: OperatorBase = session.get_operator(pos)
			assert_not_null(removed, "a removal has an operator on %s" % pos)
			if removed == null:
				continue
			assert_eq(removed.type, step["type"], "a removal names the type on its cell")
			assert_eq(step["dir_from"], removed.dir, "a removal shows the facing on the board")
			assert_eq(step["dir"], removed.dir)
			assert_true(session.remove_operator(pos), "remove %s" % pos)
			continue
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
	for turn: int in _waves(number):
		var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
		assert_false(target.is_empty() and FollowPlan.matches(HintPlanner.arrangement_of(session), target), "level %d wave %d asks for something" % [number, turn + 1])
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


func test_level_5_wave_1_places_the_right_facing_one_first() -> void:
	var waves: Array = _play_level(5)
	var steps: Array[Dictionary] = waves[0]
	assert_eq(steps.size(), 2)
	_check_step(steps[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0, "5.1 a")
	_check_step(steps[1], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), RIGHT, DOWN, 1, "5.1 b")
	assert_near(FollowPlan.duration(steps), 3.25)


func test_level_5_wave_2_moves_then_turns_three_times() -> void:
	var waves: Array = _play_level(5)
	var steps: Array[Dictionary] = waves[1]
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(2, 2), RIGHT, UP, 3, "5.2")
	assert_near(FollowPlan.duration(steps), 3.95)


func test_level_10_waves() -> void:
	var waves: Array = _play_level(10)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(3, 1), Vector2i(3, 1), RIGHT, LEFT, 2, "10.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(3, 1), LEFT, LEFT, 0, "10.2")
	assert_near(FollowPlan.duration(second), 2.6)


func test_level_15_waves() -> void:
	var waves: Array = _play_level(15)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, UP, 3, "15.1")
	assert_near(FollowPlan.duration(first), 3.25)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), UP, RIGHT, 1, "15.2")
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
func test_level_6_waves() -> void:
	var waves: Array = _play_level(6)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, DOWN, 1, "6.1")
	assert_near(FollowPlan.duration(first), 2.35)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(1, 3), Vector2i(2, 1), DOWN, RIGHT, 3, "6.2")
	assert_near(FollowPlan.duration(second), 3.95)


## Switchback: the Z ([3,2] right first, no tap, then [3,0] turned down: 1 tap
## against 4 in the file's order); the top Kin moved to [3,3] and turned up;
## then moved to [1,2] and turned right.
func test_level_7_waves() -> void:
	var waves: Array = _play_level(7)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 2)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(3, 2), Vector2i(3, 2), RIGHT, RIGHT, 0, "7.1 a")
	_check_step(first[1], FollowPlan.KIND_PLACE, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1, "7.1 b")
	assert_near(FollowPlan.duration(first), 3.25)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(3, 0), DOWN, UP, 2, "7.2")
	assert_near(FollowPlan.duration(second), 3.5)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(1, 2), Vector2i(3, 3), UP, RIGHT, 1, "7.3")
	assert_near(FollowPlan.duration(third), 3.05)


## Meeting Point: a Kin at [2,2] turned down; then moved up to [2,1].
func test_level_11_waves() -> void:
	var waves: Array = _play_level(11)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, DOWN, 1, "11.1")
	assert_near(FollowPlan.duration(first), 2.35)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(2, 2), DOWN, DOWN, 0, "11.2")
	assert_near(FollowPlan.duration(second), 2.6)


## Crossroads: a Kin at [2,2] turned left (the place direction is left from
## then on); moved to [3,2]; then moved to [4,2] and a second Kin placed at
## [2,2], already facing left (the file's order, a tie at no tap).
func test_level_12_waves() -> void:
	var waves: Array = _play_level(12)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, LEFT, 2, "12.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(2, 2), LEFT, LEFT, 0, "12.2")
	assert_near(FollowPlan.duration(second), 2.6)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 2)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(4, 2), Vector2i(3, 2), LEFT, LEFT, 0, "12.3 a")
	_check_step(third[1], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), LEFT, LEFT, 0, "12.3 b")
	assert_near(FollowPlan.duration(third), 3.5)


## Either Way: a Kin at [2,1] facing right; turned half round to the left;
## turned back to the right.
func test_level_16_waves() -> void:
	var waves: Array = _play_level(16)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, RIGHT, 0, "16.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), RIGHT, LEFT, 2, "16.2")
	assert_near(FollowPlan.duration(second), 2.8)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), LEFT, RIGHT, 2, "16.3")
	assert_near(FollowPlan.duration(third), 2.8)


## Separate Ways: the corner Kin [2,0] turned left; then a Kin at [2,1]
## (placed from left, one tap up) before the corner Kin turns right (3 taps
## against 5 the other way round); then the column Kin moved to [3,2] (still
## up), a Kin placed at [3,0] (already right) and the corner Kin turned back
## left. The longest demo of levels 1-17.
func test_level_17_waves() -> void:
	var waves: Array = _play_level(17)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), RIGHT, LEFT, 2, "17.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 2)
	_check_step(second[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), LEFT, UP, 1, "17.2 a")
	_check_step(second[1], FollowPlan.KIND_TURN, Vector2i(2, 0), Vector2i(2, 0), LEFT, RIGHT, 2, "17.2 b")
	assert_near(FollowPlan.duration(second), 4.15)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 3)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(2, 1), UP, UP, 0, "17.3 a")
	_check_step(third[1], FollowPlan.KIND_PLACE, Vector2i(3, 0), Vector2i(3, 0), RIGHT, RIGHT, 0, "17.3 b")
	_check_step(third[2], FollowPlan.KIND_TURN, Vector2i(2, 0), Vector2i(2, 0), RIGHT, LEFT, 2, "17.3 c")
	assert_near(FollowPlan.duration(third), 5.3)


# The practice levels added on 2026-12-12 (spec 15.40 amended: rule 1 has
# 4 levels, rules 2-4 have 5). Each a Kin only; the rows as in _teach_pins(),
# checked by hand against each file's "solution": 4 Top Shelf, a Kin hopping
# along the top row; 8 Upstream, turned left, then moved across and turned
# right; 9 Hairpin, turned down in the corner, then a second Kin turned left
# and the first moved under the Observer and turned up; 13 After the Turn,
# the corner Kin and the merging Kin, which moves two cells down; 14 Head On,
# a Kin facing up where the streams meet, moved two cells up; 18 The Fork,
# the fork Kin turned half round and a Kin that leads the other type on; 19
# Swap Sides, both Kins turned when the type changes.
func _practice_pins() -> Dictionary:
	var place: StringName = FollowPlan.KIND_PLACE
	var move: StringName = FollowPlan.KIND_MOVE
	var turn: StringName = FollowPlan.KIND_TURN
	return {
		4: [
			[1.9, [[place, ADDER, Vector2i(2, 0), Vector2i(2, 0), RIGHT, RIGHT, 0]]],
			[2.6, [[move, ADDER, Vector2i(0, 0), Vector2i(2, 0), RIGHT, RIGHT, 0]]],
			[2.6, [[move, ADDER, Vector2i(3, 0), Vector2i(0, 0), RIGHT, RIGHT, 0]]],
		],
		8: [
			[2.8, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, LEFT, 2]]],
			[3.5, [[move, ADDER, Vector2i(0, 1), Vector2i(3, 1), LEFT, RIGHT, 2]]],
		],
		9: [
			[2.35, [[place, ADDER, Vector2i(0, 0), Vector2i(0, 0), RIGHT, DOWN, 1]]],
			[4.85, [[place, ADDER, Vector2i(1, 2), Vector2i(1, 2), DOWN, LEFT, 1], [move, ADDER, Vector2i(0, 2), Vector2i(0, 0), DOWN, UP, 2]]],
		],
		13: [
			[3.25, [[place, ADDER, Vector2i(4, 0), Vector2i(4, 0), RIGHT, DOWN, 1], [place, ADDER, Vector2i(4, 1), Vector2i(4, 1), DOWN, DOWN, 0]]],
			[2.6, [[move, ADDER, Vector2i(4, 3), Vector2i(4, 1), DOWN, DOWN, 0]]],
		],
		14: [
			[3.25, [[place, ADDER, Vector2i(2, 3), Vector2i(2, 3), RIGHT, UP, 3]]],
			[2.6, [[move, ADDER, Vector2i(2, 1), Vector2i(2, 3), UP, UP, 0]]],
		],
		18: [
			[2.35, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, DOWN, 1]]],
			[4.15, [[turn, ADDER, Vector2i(3, 1), Vector2i(3, 1), DOWN, UP, 2], [place, ADDER, Vector2i(1, 1), Vector2i(1, 1), UP, RIGHT, 1]]],
		],
		19: [
			[4.15, [[place, ADDER, Vector2i(1, 1), Vector2i(1, 1), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, UP, 3]]],
			[5.5, [[turn, ADDER, Vector2i(3, 1), Vector2i(3, 1), UP, LEFT, 3], [turn, ADDER, Vector2i(1, 1), Vector2i(1, 1), RIGHT, UP, 3]]],
		],
	}


func _check_pins(pins: Dictionary) -> void:
	for number: int in pins:
		var waves: Array = _play_level(number)
		var pinned: Array = pins[number]
		assert_eq(waves.size(), pinned.size(), "level %d: one pin per wave" % number)
		for w: int in mini(waves.size(), pinned.size()):
			var steps: Array[Dictionary] = waves[w]
			var pin: Array = pinned[w]
			var want: Array = pin[1]
			var what: String = "%d.%d" % [number, w + 1]
			assert_near(FollowPlan.duration(steps), float(pin[0]), what + " seconds", 0.0005)
			assert_eq(steps.size(), want.size(), what + " steps")
			for i: int in mini(steps.size(), want.size()):
				var step: Dictionary = steps[i]
				var row: Array = want[i]
				var label: String = "%s step %d" % [what, i + 1]
				assert_eq(step["kind"], row[0], label + " kind")
				assert_eq(step["type"], row[1], label + " type")
				assert_eq(step["pos"], row[2], label + " pos")
				assert_eq(step["from"], row[3], label + " from")
				assert_eq(step["dir_from"], row[4], label + " dir_from")
				assert_eq(step["dir"], row[5], label + " dir")
				assert_eq(step["taps"], row[6], label + " taps")


func test_new_practice_levels_are_won_by_following_and_pinned() -> void:
	var pins: Dictionary = _practice_pins()
	assert_eq(pins.keys(), [4, 8, 9, 13, 14, 18, 19], "the practice levels added on 2026-12-12")
	_check_pins(pins)


# The teaching levels from 20 on (2026-12-12): their first visit plays the
# demo too. Each wave is [duration, [[kind, type, pos, from, dir_from, dir,
# taps], ...]], pinned from what FollowPlan computes and checked by hand
# against each file's "solution": 26 wave 2 and 32 wave 2 remove; 36 wave 2
# moves both Echoes out before the Kin takes [2,2] (the file removes them
# and places three: two moves and a place cost fewer taps) and plays at THE
# FIT's tempo; 36 wave 3, 48 waves 2-4 remove what holds a target cell
# first; 48 wave 4 is the trade untied (a removal, a move, a place).
func _teach_pins() -> Dictionary:
	var place: StringName = FollowPlan.KIND_PLACE
	var move: StringName = FollowPlan.KIND_MOVE
	var remove: StringName = FollowPlan.KIND_REMOVE
	return {
		20: [
			[1.9, [[place, ADDER, Vector2i(1, 2), Vector2i(1, 2), RIGHT, RIGHT, 0]]],
			[3.95, [[move, ADDER, Vector2i(1, 0), Vector2i(1, 2), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1]]],
			[1.9, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), DOWN, DOWN, 0]]],
		],
		23: [
			[2.35, [[place, ADDER, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1]]],
			[3.25, [[place, SUBTRACTOR, Vector2i(2, 0), Vector2i(2, 0), DOWN, RIGHT, 3]]],
		],
		26: [
			[5.05, [[place, ADDER, Vector2i(1, 0), Vector2i(1, 0), RIGHT, DOWN, 1], [place, ADDER, Vector2i(3, 0), Vector2i(3, 0), DOWN, LEFT, 1], [place, ADDER, Vector2i(3, 3), Vector2i(3, 3), LEFT, UP, 1]]],
			[5.15, [[remove, ADDER, Vector2i(3, 0), Vector2i(3, 0), LEFT, LEFT, 0], [place, SUBTRACTOR, Vector2i(3, 0), Vector2i(3, 0), UP, LEFT, 3]]],
			[2.8, [[place, SUBTRACTOR, Vector2i(0, 1), Vector2i(0, 1), LEFT, RIGHT, 2]]],
			[3.25, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, UP, 3]]],
		],
		29: [
			[2.8, [[place, ADDER, Vector2i(1, 4), Vector2i(1, 4), RIGHT, RIGHT, 0], [place, SUBTRACTOR, Vector2i(3, 4), Vector2i(3, 4), RIGHT, RIGHT, 0]]],
			[5.1, [[move, ADDER, Vector2i(4, 1), Vector2i(1, 4), RIGHT, DOWN, 1], [move, SUBTRACTOR, Vector2i(4, 3), Vector2i(3, 4), RIGHT, DOWN, 1]]],
			[3.95, [[move, ADDER, Vector2i(1, 3), Vector2i(4, 1), DOWN, RIGHT, 3]]],
		],
		32: [
			[1.9, [[place, SUBTRACTOR, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0]]],
			[2.9, [[remove, SUBTRACTOR, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0]]],
			[1.9, [[place, SUBTRACTOR, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0]]],
		],
		36: [
			[3.25, [[place, MULTIPLIER, Vector2i(1, 2), Vector2i(1, 2), RIGHT, RIGHT, 0], [place, MULTIPLIER, Vector2i(2, 2), Vector2i(2, 2), RIGHT, DOWN, 1]]],
			[5.8, [[move, MULTIPLIER, Vector2i(6, 2), Vector2i(2, 2), DOWN, LEFT, 1], [move, MULTIPLIER, Vector2i(5, 2), Vector2i(1, 2), RIGHT, UP, 3], [place, ADDER, Vector2i(2, 2), Vector2i(2, 2), UP, DOWN, 2]]],
			[5.8, [[remove, ADDER, Vector2i(2, 2), Vector2i(2, 2), DOWN, DOWN, 0], [move, MULTIPLIER, Vector2i(2, 2), Vector2i(6, 2), LEFT, DOWN, 3]]],
		],
		39: [
			[5.05, [[place, ADDER, Vector2i(2, 4), Vector2i(2, 4), RIGHT, RIGHT, 0], [place, SUBTRACTOR, Vector2i(6, 4), Vector2i(6, 4), RIGHT, RIGHT, 0], [place, MULTIPLIER, Vector2i(6, 6), Vector2i(6, 6), RIGHT, UP, 3]]],
			[4.65, [[move, ADDER, Vector2i(3, 4), Vector2i(2, 4), RIGHT, RIGHT, 0], [move, MULTIPLIER, Vector2i(2, 4), Vector2i(6, 6), UP, RIGHT, 1]]],
			[5.55, [[move, MULTIPLIER, Vector2i(6, 6), Vector2i(2, 4), RIGHT, UP, 3], [move, ADDER, Vector2i(2, 4), Vector2i(3, 4), RIGHT, RIGHT, 0]]],
		],
		42: [
			[2.35, [[place, DIVIDER, Vector2i(6, 1), Vector2i(6, 1), RIGHT, DOWN, 1]]],
			[3.5, [[move, DIVIDER, Vector2i(4, 7), Vector2i(6, 1), DOWN, UP, 2]]],
			[2.8, [[place, ADDER, Vector2i(6, 1), Vector2i(6, 1), UP, DOWN, 2]]],
		],
		45: [
			[2.35, [[place, DIVIDER, Vector2i(6, 2), Vector2i(6, 2), RIGHT, DOWN, 1]]],
			[4.85, [[place, ADDER, Vector2i(5, 0), Vector2i(5, 0), DOWN, LEFT, 1], [move, DIVIDER, Vector2i(5, 6), Vector2i(6, 2), DOWN, UP, 2]]],
		],
		48: [
			[4.15, [[place, SUBTRACTOR, Vector2i(1, 1), Vector2i(1, 1), RIGHT, UP, 3], [place, MULTIPLIER, Vector2i(4, 7), Vector2i(4, 7), UP, UP, 0]]],
			[5.4, [[remove, SUBTRACTOR, Vector2i(1, 1), Vector2i(1, 1), UP, UP, 0], [move, MULTIPLIER, Vector2i(1, 1), Vector2i(4, 7), UP, UP, 0], [place, DIVIDER, Vector2i(4, 7), Vector2i(4, 7), UP, UP, 0]]],
			[5.4, [[remove, DIVIDER, Vector2i(4, 7), Vector2i(4, 7), UP, UP, 0], [move, MULTIPLIER, Vector2i(4, 7), Vector2i(1, 1), UP, UP, 0], [place, SUBTRACTOR, Vector2i(1, 1), Vector2i(1, 1), UP, UP, 0]]],
			[5.4, [[remove, MULTIPLIER, Vector2i(4, 7), Vector2i(4, 7), UP, UP, 0], [move, SUBTRACTOR, Vector2i(4, 7), Vector2i(1, 1), UP, UP, 0], [place, MULTIPLIER, Vector2i(1, 1), Vector2i(1, 1), UP, UP, 0]]],
		],
	}


func test_teaching_levels_are_won_by_following_and_pinned() -> void:
	var pins: Dictionary = _teach_pins()
	assert_eq(pins.size(), TEACH.size(), "every teaching level is pinned")
	for number: int in TEACH:
		assert_true(pins.has(number), "level %d is pinned" % number)
	_check_pins(pins)


## TEACH is the teaching levels from 20 on, read from the level files' cue
## ("New: ..."), and each pin covers every wave of its file.
func test_teach_covers_every_teaching_level() -> void:
	for number: int in range(TutorialPolicy.FOLLOW_LAST_LEVEL + 1, GameTypes.LEVEL_COUNT + 1):
		var level: LevelData = _level(number)
		assert_eq(TEACH.has(number), level.has_cue(), "level %d: pinned exactly when it teaches" % number)
		if TEACH.has(number):
			assert_eq(TEACH[number], level.turns, "level %d: one demo per wave" % number)


## Applying the steps reaches the stored arrangement on every wave of levels
## 1-3 and of every teaching level, and the level is won (_play_level()
## checks both); a removal shows only where the file's solution removes.
func test_following_wins_every_first_visit_level() -> void:
	var levels: Array[int] = [1, 2, 3, 5, 10, 15]
	for number: int in TEACH:
		levels.append(number)
	for number: int in levels:
		_play_level(number)
	var removing: Array[int] = []
	for number: int in _pinned_levels():
		for steps: Array[Dictionary] in _play_level(number):
			for step: Dictionary in steps:
				if StringName(step["kind"]) == FollowPlan.KIND_REMOVE and not removing.has(number):
					removing.append(number)
	assert_eq(removing, [26, 32, 36, 48] as Array[int], "the levels whose solution removes")


func test_waves_cover_every_follow_level() -> void:
	for number: int in range(1, TutorialPolicy.FOLLOW_LAST_LEVEL + 1):
		assert_true(WAVES.has(number), "level %d has the demo and is pinned here" % number)
		if WAVES.has(number):
			assert_eq(WAVES[number], _level(number).turns, "level %d: one demo per wave" % number)
	assert_eq(WAVES.size(), TutorialPolicy.FOLLOW_LAST_LEVEL, "no level past the demo's last")


## Levels 1-19 never need a removal (the demo can remove since 2026-12-12,
## for the teaching levels from 20 on): every step of every wave of
## levels 1-19 is a place, a move or a turn, and the wave before a level's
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
	for number: int in _pinned_levels():
		for steps: Array[Dictionary] in _play_level(number):
			assert_true(FollowPlan.duration(steps) > 0.0)
			assert_true(FollowPlan.duration(steps) < FollowPlan.MAX_SEC, "level %d: %.2f s" % [number, FollowPlan.duration(steps)])


# ----------------------------------------------------------------------------
# The order of the steps
# ----------------------------------------------------------------------------

func test_level_5_wave_1_costs_one_tap_against_four_in_stored_order() -> void:
	var level: LevelData = _level(5)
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
	var level: LevelData = _level(5)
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
	var level: LevelData = _level(5)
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
	assert_eq(steps.size(), 2)
	assert_eq(steps[0]["kind"], FollowPlan.KIND_MOVE)
	assert_eq(steps[0]["from"], Vector2i(3, 2))
	assert_eq(steps[1]["kind"], FollowPlan.KIND_REMOVE, "the far one is not needed")
	assert_eq(steps[1]["pos"], Vector2i(0, 0))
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


## An operator the target does not want at all is an EXTRA mark and a
## removal step (2026-12-12: the demo removes since the teaching levels from
## 20 on ask for it).
func test_an_extra_blocks_matches_and_is_a_mark_and_a_removal() -> void:
	var level: LevelData = _level(5)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	for entry: Dictionary in target:
		assert_true(session.place_operator(int(entry["type"]), entry["pos"], entry["dir"]))
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target))
	var extra: Vector2i = _free_cell(session, [])
	assert_true(session.place_operator(ADDER, extra, LEFT))
	var current: Array[Dictionary] = HintPlanner.arrangement_of(session)
	assert_false(FollowPlan.matches(current, target))
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, session, RIGHT)
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_REMOVE, extra, extra, LEFT, LEFT, 0, "the removal")
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, session)
	assert_eq(marks.size(), 1)
	assert_eq(marks[0]["state"], FollowPlan.STATE_EXTRA)
	assert_eq(marks[0]["pos"], extra)
	assert_eq(marks[0]["type"], ADDER)
	assert_eq(marks[0]["have_dir"], LEFT)
	assert_eq(_apply(session, steps, RIGHT), RIGHT, "a removal leaves the place direction alone")
	var after: Array[Dictionary] = HintPlanner.arrangement_of(session)
	assert_true(FollowPlan.matches(after, target))
	assert_eq(FollowPlan.marks(after, target, session).size(), 0, "no extra mark is left once it is removed")


## A move is preferred to a removal: a spare of the wanted type moves, and
## only what no move takes is removed, after the targets (a removal that
## empties nothing a later step needs comes last).
func test_moves_first_and_only_the_rest_is_removed() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT), _entry(Vector2i(4, 4), RIGHT)])
	var target: Array[Dictionary] = _list([_entry(Vector2i(1, 0), RIGHT, 1)])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null, RIGHT)
	assert_eq(steps.size(), 2)
	_check_step(steps[0], FollowPlan.KIND_MOVE, Vector2i(1, 0), Vector2i(0, 0), RIGHT, RIGHT, 0, "the near one moves")
	_check_step(steps[1], FollowPlan.KIND_REMOVE, Vector2i(4, 4), Vector2i(4, 4), RIGHT, RIGHT, 0, "the far one goes")
	var none: Array[Dictionary] = []
	var all_gone: Array[Dictionary] = FollowPlan.steps(current, none, null, RIGHT)
	assert_eq(all_gone.size(), 2, "an empty target removes everything")
	assert_eq(all_gone[0]["pos"], Vector2i(0, 0), "row-major")
	assert_eq(all_gone[1]["pos"], Vector2i(4, 4))


## Levels 29 and 32, wave 2, before 2026-12-12: a target cell held by an
## operator of ANOTHER type got no step at all (the diff skipped the cell),
## although that operator was a spare that moved away; the cell was left
## empty and the wave never matched. Now the cell is filled after the step
## that empties it, whichever comes first in stored order.
func test_a_target_cell_held_by_another_type_is_filled_after_it_leaves() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT, 0, MULTIPLIER)])
	var target: Array[Dictionary] = _list([
		_entry(Vector2i(0, 0), RIGHT, 1, ADDER),
		_entry(Vector2i(2, 0), RIGHT, 2, MULTIPLIER),
	])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null, RIGHT)
	assert_eq(steps.size(), 2)
	assert_eq(steps[0]["kind"], FollowPlan.KIND_MOVE, "the Echo leaves first")
	assert_eq(steps[0]["from"], Vector2i(0, 0))
	assert_eq(steps[0]["pos"], Vector2i(2, 0))
	assert_eq(steps[1]["kind"], FollowPlan.KIND_PLACE, "then the Kin takes its cell")
	assert_eq(steps[1]["pos"], Vector2i(0, 0))
	assert_eq(steps[1]["type"], ADDER)
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, null)
	assert_eq(marks.size(), 2, "the still picture shows both cells")
	assert_eq(marks[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(marks[0]["pos"], Vector2i(0, 0))
	assert_eq(marks[0]["type"], ADDER)
	# Held by another type that nothing wants: removed, then placed on.
	var held: Array[Dictionary] = _list([_entry(Vector2i(0, 0), DOWN, 0, MULTIPLIER)])
	var only_kin: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT, 1, ADDER)])
	var swap: Array[Dictionary] = FollowPlan.steps(held, only_kin, null, RIGHT)
	assert_eq(swap.size(), 2)
	assert_eq(swap[0]["kind"], FollowPlan.KIND_REMOVE, "the removal comes first: it empties the cell")
	assert_eq(swap[0]["type"], MULTIPLIER)
	assert_eq(swap[0]["dir_from"], DOWN)
	assert_eq(swap[1]["kind"], FollowPlan.KIND_PLACE)


## THE SWAP CELL (2026-12-12): a target cell that still holds an operator of
## another type that must go shows that operator leaving first; the wanted
## operator's mark waits (its `waits` is the type there) until the cell is
## empty, and then no longer waits.
func test_a_swap_cell_shows_the_removal_first() -> void:
	var held: Array[Dictionary] = _list([_entry(Vector2i(0, 0), DOWN, 0, MULTIPLIER)])
	var only_kin: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT, 1, ADDER)])
	var marks: Array[Dictionary] = FollowPlan.marks(held, only_kin, null)
	assert_eq(marks.size(), 2)
	assert_eq(marks[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(marks[0]["type"], ADDER)
	assert_eq(marks[0]["waits"], MULTIPLIER, "the Kin's mark waits for the Echo to go")
	assert_eq(marks[1]["state"], FollowPlan.STATE_EXTRA)
	assert_eq(marks[1]["pos"], Vector2i(0, 0))
	assert_eq(marks[1]["waits"], -1)
	var steps: Array[Dictionary] = FollowPlan.steps(held, only_kin, null, RIGHT)
	assert_eq(steps[0]["kind"], FollowPlan.KIND_REMOVE, "the steps agree: the removal first")
	var emptied: Array[Dictionary] = []
	var after: Array[Dictionary] = FollowPlan.marks(emptied, only_kin, null)
	assert_eq(after.size(), 1)
	assert_eq(after[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(after[0]["waits"], -1, "once the cell is empty the Kin's mark shows")


## THE SWAP CELL, a move: the operator on the cell moves to a free cell, so
## the wanted operator's mark waits for that move.
func test_a_swap_cell_waits_for_a_move_away() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT, 0, MULTIPLIER)])
	var target: Array[Dictionary] = _list([
		_entry(Vector2i(0, 0), RIGHT, 1, ADDER),
		_entry(Vector2i(2, 0), RIGHT, 2, MULTIPLIER),
	])
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, null)
	assert_eq(marks.size(), 2)
	assert_eq(marks[0]["pos"], Vector2i(0, 0))
	assert_eq(marks[0]["waits"], MULTIPLIER, "the Kin waits for the Echo to move")
	assert_eq(marks[1]["pos"], Vector2i(2, 0))
	assert_eq(marks[1]["from"], Vector2i(0, 0))
	assert_eq(marks[1]["waits"], -1, "the move to a free cell leads")


## THE TRADE: two types trading cells would wait for each other in a ring;
## the marks are untied as the steps are (the first stuck move, the Echo's,
## becomes a place on (1, 1) and an extra on (4, 7)), so the one mark drawn
## is the Echo's removal, and the other two wait for it.
func test_marks_of_a_trade_are_untied_like_the_steps() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(4, 7), UP, 0, MULTIPLIER), _entry(Vector2i(1, 1), UP, 0, SUBTRACTOR)])
	var target: Array[Dictionary] = _list([
		_entry(Vector2i(1, 1), UP, 1, MULTIPLIER),
		_entry(Vector2i(4, 7), UP, 2, SUBTRACTOR),
	])
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, null)
	assert_eq(marks.size(), 3)
	assert_eq(marks[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(marks[0]["pos"], Vector2i(1, 1))
	assert_eq(marks[0]["from"], Vector2i(1, 1), "the Echo is placed, not moved")
	assert_eq(marks[0]["waits"], SUBTRACTOR, "the Echo's place waits for the Tide to go")
	assert_eq(marks[1]["from"], Vector2i(1, 1), "the Tide moves")
	assert_eq(marks[1]["waits"], MULTIPLIER, "the Tide waits for the Echo's removal")
	assert_eq(marks[2]["state"], FollowPlan.STATE_EXTRA)
	assert_eq(marks[2]["pos"], Vector2i(4, 7))
	assert_eq(marks[2]["type"], MULTIPLIER)
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null, UP)
	assert_eq(steps[0]["kind"], FollowPlan.KIND_REMOVE, "the steps begin with the same removal")
	assert_eq(steps[0]["pos"], marks[2]["pos"])
	# A chain into an extra: the Echo goes to a cell held by a Tide that is
	# removed, so both marks wait.
	var chain: Array[Dictionary] = _list([_entry(Vector2i(0, 0), UP, 0, MULTIPLIER), _entry(Vector2i(1, 0), UP, 0, SUBTRACTOR)])
	var wants: Array[Dictionary] = _list([
		_entry(Vector2i(0, 0), UP, 1, ADDER),
		_entry(Vector2i(1, 0), UP, 2, MULTIPLIER),
	])
	var chained: Array[Dictionary] = FollowPlan.marks(chain, wants, null)
	assert_eq(chained[0]["waits"], MULTIPLIER, "the Kin waits for the Echo")
	assert_eq(chained[1]["waits"], SUBTRACTOR, "the Echo waits for the Tide")
	assert_eq(chained[2]["state"], FollowPlan.STATE_EXTRA, "the Tide's removal is what shows")


## Two types trading cells: each move would wait for the other, so the first
## is played as a removal and a place, and the removal (which also gives its
## stock back) comes before the place (level 48 wave 4, with no stock left).
func test_two_types_trading_cells_are_untied() -> void:
	var level: LevelData = _level(48)
	var session: GameSession = GameSession.create(level)
	assert_true(session.place_operator(MULTIPLIER, Vector2i(4, 7), UP))
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(1, 1), UP))
	var current: Array[Dictionary] = HintPlanner.arrangement_of(session)
	var target: Array[Dictionary] = _list([
		_entry(Vector2i(1, 1), UP, 1, MULTIPLIER),
		_entry(Vector2i(4, 7), UP, 2, SUBTRACTOR),
	])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, session, UP)
	_apply(session, steps, UP)
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target), "the trade is reached on the real rules")
	var swap: Array[Dictionary] = FollowPlan.steps(_list([_entry(Vector2i(4, 7), UP, 0, MULTIPLIER), _entry(Vector2i(1, 1), UP, 0, SUBTRACTOR)]), target, null, UP)
	var kinds: Array[StringName] = []
	for step: Dictionary in swap:
		kinds.append(step["kind"])
	assert_eq(kinds, [FollowPlan.KIND_REMOVE, FollowPlan.KIND_MOVE, FollowPlan.KIND_PLACE] as Array[StringName], "removal, move, place")
	assert_eq(swap[0]["pos"], Vector2i(4, 7))
	assert_eq(swap[1]["from"], Vector2i(1, 1))
	assert_eq(swap[2]["pos"], Vector2i(1, 1))
	assert_eq(swap[2]["type"], MULTIPLIER)


## Level 48 wave 4, followed from the start: on every wave the first step
## and the still picture agree. A removal's cell has an extra mark of the
## same type and no mark moves the operator away from it; a move's source
## is a drawn move mark; a place or a turn has its own drawn mark. Wave 4
## is the trade: its first step removes the Echo on (4, 7), and the marks
## show that removal, not the Echo moving to (1, 1).
func test_level_48_steps_and_marks_agree_on_every_wave() -> void:
	var level: LevelData = _level(48)
	var session: GameSession = GameSession.create(level)
	var place_dir: Vector2i = RIGHT
	var saw_trade: bool = false
	for turn: int in level.turns:
		var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
		var now: Array[Dictionary] = HintPlanner.arrangement_of(session)
		while not FollowPlan.matches(now, target):
			var steps: Array[Dictionary] = FollowPlan.steps(now, target, session, place_dir)
			var marks: Array[Dictionary] = FollowPlan.marks(now, target, session)
			assert_false(steps.is_empty(), "48.%d: a step while the marks show" % (turn + 1))
			if steps.is_empty():
				return
			var first: Dictionary = steps[0]
			var what: String = "48.%d %s %s" % [turn + 1, first["kind"], first["pos"]]
			var drawn: bool = false
			for mark: Dictionary in marks:
				var state: StringName = mark["state"]
				if int(mark["waits"]) >= 0:
					continue
				match StringName(first["kind"]):
					FollowPlan.KIND_REMOVE:
						if state == FollowPlan.STATE_EXTRA and mark["pos"] == first["pos"] and int(mark["type"]) == int(first["type"]):
							drawn = true
						assert_false(state == FollowPlan.STATE_EMPTY and mark["from"] == first["pos"] and mark["pos"] != first["pos"], what + ": no mark moves what the step removes")
					FollowPlan.KIND_MOVE:
						if state == FollowPlan.STATE_EMPTY and mark["from"] == first["from"] and mark["pos"] == first["pos"]:
							drawn = true
					FollowPlan.KIND_TURN:
						if state == FollowPlan.STATE_TURN and mark["pos"] == first["pos"]:
							drawn = true
					_:
						if state == FollowPlan.STATE_EMPTY and mark["pos"] == first["pos"] and mark["from"] == first["pos"]:
							drawn = true
			assert_true(drawn, what + ": the first step is a drawn mark")
			if turn == 3 and now.size() == 2:
				assert_eq(first["kind"], FollowPlan.KIND_REMOVE, "48.4 begins with the removal")
				assert_eq(first["pos"], Vector2i(4, 7))
				saw_trade = true
			var one: Array[Dictionary] = [first]
			place_dir = _apply(session, one, place_dir)
			now = HintPlanner.arrangement_of(session)
		session.resolve_pulse()
		if not session.is_finished:
			assert_true(session.begin_plan())
	assert_true(saw_trade, "wave 4 starts on the trade")
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "level 48 is won by following one step at a time")


func test_marks_of_the_shipped_waves() -> void:
	var level: LevelData = _level(5)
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
	var level: LevelData = _level(5)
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
	assert_true(FollowPlan.REMOVE_FADE_SEC >= UiStyle.LIGHT_EASE_MIN)
	assert_true(FollowPlan.FIT_SEC < FollowPlan.MAX_SEC)
	assert_true(FollowPlan.MIN_TEMPO > 0.0 and FollowPlan.MIN_TEMPO <= 1.0)
	assert_true(FollowPlan.STILL_ALPHA < FollowPlan.PLAY_ALPHA)


## The light rule over the real timeline of every shipped wave, not only on
## the constants: each ghost takes at least UiStyle.LIGHT_EASE_MIN from
## nothing to its played strength, and the settle takes as long from the
## played strength to the still one.
func test_every_shipped_wave_eases_its_lights() -> void:
	const DT: float = 1.0 / 240.0
	for number: int in _pinned_levels():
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
	for number: int in _pinned_levels():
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
			assert_near(ring_time, float(taps) * FollowPlan.TAP_SEC * FollowPlan.tempo(steps), "level %d: each ring lives one beat" % number, 3.0 * DT * float(maxi(taps, 1)))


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
	var steps: Array[Dictionary] = _play_level(15)[1]
	var beat: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC
	var before: Dictionary = FollowPlan.pose_at(steps, beat + FollowPlan.TAP_SEC * 0.25)
	assert_eq(before["tap"]["pos"], Vector2i(2, 1))
	assert_near(float(before["tap"]["t"]), 0.25)
	assert_eq(before["ghost"]["dir"], UP)
	var after: Dictionary = FollowPlan.pose_at(steps, beat + FollowPlan.TAP_SEC * 0.75)
	assert_near(float(after["tap"]["t"]), 0.75)
	assert_eq(after["ghost"]["dir"], RIGHT)
	# Three beats, each one clockwise step (level 15 wave 1: down, left, up).
	var three: Array[Dictionary] = _play_level(15)[0]
	var seen: Array[Vector2i] = []
	for i: int in 3:
		var pose: Dictionary = FollowPlan.pose_at(three, beat + FollowPlan.TAP_SEC * (float(i) + 0.75))
		seen.append(pose["ghost"]["dir"])
	assert_eq(seen, [DOWN, LEFT, UP])


func test_pose_slides_a_move_along_its_arrow() -> void:
	var steps: Array[Dictionary] = _play_level(10)[1]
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
	var place: Array[Dictionary] = _play_level(10)[0]
	assert_true((FollowPlan.pose_at(place, FollowPlan.LEAD_SEC + 0.1)["arrow"] as Dictionary).is_empty())


func test_pose_counts_the_steps_done() -> void:
	var steps: Array[Dictionary] = _play_level(5)[0]
	var first_end: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + FollowPlan.REST_SEC
	assert_eq(FollowPlan.pose_at(steps, first_end - 0.01)["done_steps"], 0)
	var second: Dictionary = FollowPlan.pose_at(steps, first_end + 0.01)
	assert_eq(second["done_steps"], 1)
	assert_eq(second["ghost"]["at"], Vector2(2.0, 0.0), "the second ghost is the second step's")
	assert_near(float(second["alpha"]), FollowPlan.PLAY_ALPHA, "the steps done wait at the playing strength")


func test_pose_ends_on_the_still_picture() -> void:
	for number: int in _pinned_levels():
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


# ----------------------------------------------------------------------------
# A removal on the timeline, and THE FIT
# ----------------------------------------------------------------------------

func _removal() -> Array[Dictionary]:
	var current: Array[Dictionary] = _list([_entry(Vector2i(2, 2), LEFT)])
	var none: Array[Dictionary] = []
	return FollowPlan.steps(current, none, null, RIGHT)


func test_a_removal_appears_holds_and_fades() -> void:
	var steps: Array[Dictionary] = _removal()
	assert_eq(steps.size(), 1)
	var lead: float = FollowPlan.LEAD_SEC
	var appear: float = FollowPlan.APPEAR_SEC
	var hold: float = FollowPlan.REMOVE_HOLD_SEC
	var fade: float = FollowPlan.REMOVE_FADE_SEC
	assert_near(FollowPlan.duration(steps), lead + appear + hold + fade + FollowPlan.REST_SEC + FollowPlan.SETTLE_SEC)
	assert_near(FollowPlan.tempo(steps), 1.0)
	var rising: Dictionary = FollowPlan.pose_at(steps, lead + appear * 0.5)
	assert_eq(rising["ghost"]["at"], Vector2(2.0, 2.0), "the ghost lies over the operator")
	assert_eq(rising["ghost"]["dir"], LEFT)
	assert_true(float(rising["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA)
	assert_true((rising["hold"] as Dictionary).is_empty(), "no ring before the ghost is whole")
	assert_true((rising["arrow"] as Dictionary).is_empty() and (rising["tap"] as Dictionary).is_empty())
	var holding: Dictionary = FollowPlan.pose_at(steps, lead + appear + hold * 0.5)
	assert_near(float(holding["ghost"]["alpha"]), FollowPlan.PLAY_ALPHA)
	assert_eq(holding["hold"]["pos"], Vector2i(2, 2))
	assert_near(float(holding["hold"]["t"]), 0.5, "the ring fills over the hold")
	assert_near(float(holding["hold"]["alpha"]), 1.0)
	var fading: Dictionary = FollowPlan.pose_at(steps, lead + appear + hold + fade * 0.5)
	assert_near(float(fading["hold"]["t"]), 1.0, "a full ring while it fades")
	assert_true(float(fading["ghost"]["alpha"]) > 0.0 and float(fading["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA)
	assert_near(float(fading["hold"]["alpha"]) * FollowPlan.PLAY_ALPHA, float(fading["ghost"]["alpha"]), "the ring leaves with the ghost")
	var gone: Dictionary = FollowPlan.pose_at(steps, lead + appear + hold + fade + FollowPlan.REST_SEC * 0.5)
	assert_true((gone["ghost"] as Dictionary).is_empty(), "the rest after a removal shows nothing")
	assert_true((gone["hold"] as Dictionary).is_empty())
	assert_eq(gone["done_steps"], 0)


## A removal's fade is a light falling from whole to nothing: it takes at
## least UiStyle.LIGHT_EASE_MIN, on every shipped wave that removes.
func test_every_removal_fades_no_faster_than_the_stage_allows() -> void:
	const DT: float = 1.0 / 240.0
	var seen: int = 0
	for number: int in _pinned_levels():
		for steps: Array[Dictionary] in _play_level(number):
			var whole_at: float = -1.0
			var total: float = FollowPlan.duration(steps)
			var t: float = 0.0
			while t < total:
				var pose: Dictionary = FollowPlan.pose_at(steps, t)
				var hold: Dictionary = pose["hold"]
				var ghost: Dictionary = pose["ghost"]
				if not hold.is_empty() and is_equal_approx(float(hold["t"]), 1.0) and whole_at < 0.0:
					whole_at = t
				if whole_at >= 0.0 and ghost.is_empty():
					assert_true(t - whole_at >= UiStyle.LIGHT_EASE_MIN - 2.0 * DT, "level %d: a removal faded in %.3f s" % [number, t - whole_at])
					seen += 1
					whole_at = -1.0
				t += DT
	assert_eq(seen, 6, "26.2, 25.2, 29.3, 41.2, 41.3, 41.4")


func test_the_fit_plays_long_waves_faster_and_never_the_short_ones() -> void:
	for number: int in WAVES:
		for steps: Array[Dictionary] in _play_level(number):
			assert_near(FollowPlan.tempo(steps), 1.0, "level %d plays at tempo 1" % number)
	var fitted: int = 0
	for number: int in _pinned_levels():
		for steps: Array[Dictionary] in _play_level(number):
			var scale: float = FollowPlan.tempo(steps)
			assert_true(scale >= FollowPlan.MIN_TEMPO and scale <= 1.0)
			if scale < 1.0:
				fitted += 1
				assert_near(FollowPlan.duration(steps), FollowPlan.FIT_SEC, "level %d: a fitted wave lasts FIT_SEC" % number, 0.0005)
	assert_eq(fitted, 2, "36.2 and 29.3")
	var long_wave: Array[Dictionary] = _play_level(36)[1]
	assert_true(FollowPlan.tempo(long_wave) < 0.7, "36.2 plays its beats at %.2f" % FollowPlan.tempo(long_wave))
	# The beats THE FIT never changes: the appear stays whole.
	var at_appear: Dictionary = FollowPlan.pose_at(long_wave, FollowPlan.LEAD_SEC * FollowPlan.tempo(long_wave) + FollowPlan.APPEAR_SEC * 0.5)
	assert_true(float(at_appear["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA, "still easing in half way through APPEAR_SEC")
	# Many steps never go under MIN_TEMPO, so they may run past FIT_SEC.
	var entries: Array = []
	for i: int in 8:
		entries.append(_entry(Vector2i(i, 0), LEFT, i + 1))
	var none: Array[Dictionary] = []
	var many: Array[Dictionary] = FollowPlan.steps(none, _list(entries), null, RIGHT)
	assert_near(FollowPlan.tempo(many), FollowPlan.MIN_TEMPO)
	assert_true(FollowPlan.duration(many) > FollowPlan.FIT_SEC)
