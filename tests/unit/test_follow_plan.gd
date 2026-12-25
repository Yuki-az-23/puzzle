extends "res://tests/test_base.gd"
## Follow me (spec 15.30 as amended 2026-12-11 and 2026-12-12; FollowPlan's
## header): the pure model of the demo that levels 1-28 play after a try that
## was not won and that levels 1 and 11-13 and the teaching levels play on a
## first visit (64-level numbering, first world Task 6.1: the 55-level
## numbers of spec 15.40 amended 2026-12-12, 2 and later, plus 9).
##
## The shipped waves are read from the REAL level files (1-28 and the
## teaching levels 29, 32, 35, 38, 41, 45, 48, 51, 54, 57) through
## LevelData.load_from_file() and HintPlanner.target_arrangement(), and
## _play_level() is a truthful model of the player under THE TAP CYCLE
## (first world Part C, 2026-12-17; GameBoard._activate_cell()): a tap on an
## empty cell places the armed type facing right, a tap on an operator turns
## it one step clockwise, the tap on one facing up clears its cell, and a
## drag keeps the facing (_tap(), _apply()). The pinned tables of the
## teaching levels 1, 14, 19, 24, of the first stretch 2-10 (_stretch_pins()),
## of the practice levels 11-13, 15-18, 20-23 and 25-28 and of the teaching
## levels from 29 on (TEACH, _teach_pins()) were
## measured again for the cycle on 2026-12-17 from what FollowPlan
## computes and checked by hand against each file's "solution" (the steps in
## the file's order, every place from right, a turn through up as the taps
## to up, the clear, the place and the turns from right).

const FollowPlan := preload("res://src/systems/follow_plan.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")

const LEVEL_FILE: String = "res://src/levels/data/world_%d/level_%02d.json"
## Waves per level with the demo, 1 to TutorialPolicy.FOLLOW_LAST_LEVEL: the
## teaching levels 1, 14, 19, 24 (the 25-level 1-4, spec 15.40), the first
## stretch's boards 2-10 (first world Part B, one wave each) and the
## practice levels 11-13, 15-18, 20-23, 25-28. test_waves_cover_every_follow_level
## holds it to the level files.
const WAVES: Dictionary[int, int] = {
	1: 1, 2: 1, 3: 1, 4: 1, 5: 1, 6: 1, 7: 1, 8: 1, 9: 1, 10: 1, 11: 2, 12: 3, 13: 3, 14: 2, 15: 2, 16: 3, 17: 2, 18: 2,
	19: 2, 20: 2, 21: 3, 22: 2, 23: 2, 24: 2, 25: 3, 26: 3, 27: 2, 28: 2,
}
## The teaching levels after 28 (the CUE_LEVELS of
## test_level_progression_format from 29 on), whose first visit plays the
## demo too (owner 2026-12-12), with their waves; 46, 55 and 58 since the
## audit of 2026-12-22 (H). Not 47 (TutorialPolicy.DEMO_TOO_LONG). With WAVES
## they are every level the demo is pinned on.
const TEACH: Dictionary[int, int] = {
	29: 3, 32: 2, 35: 4, 38: 3, 41: 3, 45: 3, 46: 2, 48: 3, 51: 3, 54: 2, 55: 3, 57: 4, 58: 3,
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


## Every level the demo is pinned on: 1-28 (WAVES), then the teaching levels.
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


## One tap of THE TAP CYCLE on `pos`, as the board does it
## (GameBoard._activate_cell()): an empty cell gets `type` facing right
## (GameBoard.place_facing()), an operator facing up is cleared (its stock
## comes back), any other operator turns one step clockwise.
func _tap(session: GameSession, pos: Vector2i, type: int) -> bool:
	var op: OperatorBase = session.get_operator(pos)
	if op == null:
		return session.place_operator(type, pos, RIGHT)
	if op.dir == UP:
		return session.remove_operator(pos)
	return session.rotate_operator(pos)


## True when `pos` holds `type` facing `dir`; with `dir` ZERO, when it is
## empty.
func _holds(session: GameSession, pos: Vector2i, type: int, dir: Vector2i) -> bool:
	var op: OperatorBase = session.get_operator(pos)
	if dir == Vector2i.ZERO:
		return op == null
	return op != null and op.type == type and op.dir == dir


## Does `steps` on `session` as the player would, by THE TAP CYCLE: a place
## is the tap that places (facing right), a move a drag, then _tap() until
## the cell holds the step's facing (a removal: until it is empty). Fails the
## test when a step cannot be done, lies about the facing its operator
## starts with, or counts other taps than the cycle needs.
func _apply(session: GameSession, steps: Array[Dictionary]) -> void:
	for step: Dictionary in steps:
		var pos: Vector2i = step["pos"]
		var from: Vector2i = step["from"]
		var kind: StringName = step["kind"]
		var type: int = step["type"]
		var want: Vector2i = step["dir"]
		if kind == FollowPlan.KIND_PLACE:
			assert_eq(from, pos, "a place has from == pos")
			assert_eq(step["dir_from"], RIGHT, "a place appears facing right")
			assert_true(session.place_operator(type, pos, RIGHT), "place on %s" % pos)
		elif kind == FollowPlan.KIND_REMOVE:
			assert_eq(from, pos, "a removal has from == pos")
			var removed: OperatorBase = session.get_operator(pos)
			assert_not_null(removed, "a removal has a piece on %s" % pos)
			if removed == null:
				continue
			assert_eq(removed.type, type, "a removal names the type on its cell")
			assert_eq(step["dir_from"], removed.dir, "a removal shows the facing on the board")
			assert_eq(step["dir"], removed.dir)
			want = Vector2i.ZERO
		elif kind == FollowPlan.KIND_MOVE:
			var moved: OperatorBase = session.get_operator(from)
			assert_not_null(moved, "a move has a piece on its source %s" % from)
			if moved == null:
				continue
			assert_eq(step["dir_from"], moved.dir, "a move keeps its source's facing")
			assert_true(session.move_operator(from, pos), "move %s -> %s" % [from, pos])
		else:
			assert_eq(kind, FollowPlan.KIND_TURN)
			assert_eq(from, pos, "a turn has from == pos")
			var turned: OperatorBase = session.get_operator(pos)
			assert_not_null(turned, "a turn has a piece on %s" % pos)
			if turned == null:
				continue
			assert_eq(step["dir_from"], turned.dir, "a turn starts from the facing on the board")
		var done: int = 0
		while done < 8 and not _holds(session, pos, type, want):
			assert_true(_tap(session, pos, type), "tap %d on %s" % [done + 1, pos])
			done += 1
		assert_eq(int(step["taps"]), done, "%s on %s: the taps the cycle needs" % [kind, pos])
		assert_true(done <= 4, "a step is at most four taps")
		assert_true(_holds(session, pos, type, want), "the taps end on the step's facing")


## Plays level `number` by doing only what FollowPlan.steps() says, wave by
## wave. Returns the steps of each wave.
func _play_level(number: int) -> Array:
	var level: LevelData = _level(number)
	var session: GameSession = GameSession.create(level)
	var waves: Array = []
	for turn: int in _waves(number):
		var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
		assert_false(target.is_empty() and FollowPlan.matches(HintPlanner.arrangement_of(session), target), "level %d wave %d asks for something" % [number, turn + 1])
		var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), target, session)
		waves.append(steps)
		_apply(session, steps)
		var now: Array[Dictionary] = HintPlanner.arrangement_of(session)
		assert_true(FollowPlan.matches(now, target), "level %d wave %d: the steps reach the target exactly" % [number, turn + 1])
		assert_eq(FollowPlan.marks(now, target, session).size(), 0, "no mark is left once matched")
		assert_eq(FollowPlan.steps(now, target, session).size(), 0, "no step is left once matched")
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
# THE TAP CYCLE
# ----------------------------------------------------------------------------

func test_a_place_faces_right() -> void:
	assert_eq(FollowPlan.PLACE_DIR, RIGHT, "GameBoard.place_facing()")


## One tap: right, down, left, up, then the cell is cleared, then placed
## again facing right.
func test_cycle_tap_goes_round_and_clears_on_up() -> void:
	assert_eq(FollowPlan.cycle_tap(RIGHT), DOWN)
	assert_eq(FollowPlan.cycle_tap(DOWN), LEFT)
	assert_eq(FollowPlan.cycle_tap(LEFT), UP)
	assert_eq(FollowPlan.cycle_tap(UP), Vector2i.ZERO, "the tap on up clears the cell")
	assert_eq(FollowPlan.cycle_tap(Vector2i.ZERO), RIGHT, "the tap on an empty cell places facing right")


## The sixteen ways: the turns that do not pass up are R's, the others clear
## the cell and place it again (from up: 2 to right, 3 to down, 4 to left;
## from left: 3 to right, 4 to down; from down: 4 to right). At most four.
func test_cycle_taps_all_sixteen_pairs() -> void:
	var table: Dictionary = {
		RIGHT: {RIGHT: 0, DOWN: 1, LEFT: 2, UP: 3},
		DOWN: {DOWN: 0, LEFT: 1, UP: 2, RIGHT: 4},
		LEFT: {LEFT: 0, UP: 1, RIGHT: 3, DOWN: 4},
		UP: {UP: 0, RIGHT: 2, DOWN: 3, LEFT: 4},
	}
	for from: Vector2i in table:
		var row: Dictionary = table[from]
		for to: Vector2i in row:
			assert_eq(FollowPlan.cycle_taps(from, to), int(row[to]), "%s -> %s" % [from, to])
			assert_eq(FollowPlan.crosses_up(from, to), int(row[to]) != FollowPlan.cw_taps(from, to), "%s -> %s crosses up" % [from, to])


## cycle_taps() is the fewest cycle_tap() presses from one facing to the
## other, counted by the cycle itself.
func test_cycle_taps_agree_with_the_cycle() -> void:
	for from: Vector2i in GameTypes.DIRECTIONS:
		for to: Vector2i in GameTypes.DIRECTIONS:
			var at: Vector2i = from
			var count: int = 0
			while at != to and count < 8:
				at = FollowPlan.cycle_tap(at)
				count += 1
			assert_eq(FollowPlan.cycle_taps(from, to), count, "%s -> %s" % [from, to])


## A cell is empty after the turns to up and the tap on up: 1-4 taps.
func test_clear_taps() -> void:
	assert_eq(FollowPlan.clear_taps(UP), 1)
	assert_eq(FollowPlan.clear_taps(LEFT), 2)
	assert_eq(FollowPlan.clear_taps(DOWN), 3)
	assert_eq(FollowPlan.clear_taps(RIGHT), 4)
	for facing: Vector2i in GameTypes.DIRECTIONS:
		var at: Vector2i = facing
		for i: int in FollowPlan.clear_taps(facing):
			assert_ne(at, Vector2i.ZERO, "not empty before its last tap")
			at = FollowPlan.cycle_tap(at)
		assert_eq(at, Vector2i.ZERO, "%s: empty after its taps" % facing)


func test_cycle_of_no_direction_is_zero() -> void:
	assert_eq(FollowPlan.cycle_taps(Vector2i.ZERO, UP), 0)
	assert_eq(FollowPlan.cycle_taps(UP, Vector2i.ZERO), 0)
	assert_eq(FollowPlan.clear_taps(Vector2i.ZERO), 0)
	assert_false(FollowPlan.crosses_up(Vector2i.ZERO, UP))
	assert_false(FollowPlan.crosses_up(UP, Vector2i.ZERO))


# ----------------------------------------------------------------------------
# The shipped waves (design section 5)
# ----------------------------------------------------------------------------

func test_level_1_wave_1() -> void:
	var waves: Array = _play_level(1)
	var steps: Array[Dictionary] = waves[0]
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_PLACE, Vector2i(0, 2), Vector2i(0, 2), RIGHT, RIGHT, 0, "1.1")
	assert_near(FollowPlan.duration(steps), 1.9)


## The file's order: [2,0] turned down (1 tap), then [2,2], already right.
## Every place appears facing right, so no order costs fewer taps.
func test_level_14_wave_1_in_the_files_order() -> void:
	var waves: Array = _play_level(14)
	var steps: Array[Dictionary] = waves[0]
	assert_eq(steps.size(), 2)
	_check_step(steps[0], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), RIGHT, DOWN, 1, "14.1 a")
	_check_step(steps[1], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0, "14.1 b")
	assert_near(FollowPlan.duration(steps), 3.25)


## Right to up is three turns (down, left, up): it never passes up.
func test_level_14_wave_2_moves_then_turns_three_times() -> void:
	var waves: Array = _play_level(14)
	var steps: Array[Dictionary] = waves[1]
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(2, 2), RIGHT, UP, 3, "14.2")
	assert_near(FollowPlan.duration(steps), 3.95)


func test_level_19_waves() -> void:
	var waves: Array = _play_level(19)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(3, 1), Vector2i(3, 1), RIGHT, LEFT, 2, "19.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(3, 1), LEFT, LEFT, 0, "19.2")
	assert_near(FollowPlan.duration(second), 2.6)


## Wave 2 turns the Kin from up to right: the tap on up clears the cell and
## the next tap places it again facing right (2 taps, the fade and the
## second appear on the timeline).
func test_level_24_waves() -> void:
	var waves: Array = _play_level(24)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, UP, 3, "24.1")
	assert_near(FollowPlan.duration(first), 3.25)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), UP, RIGHT, 2, "24.2")
	assert_true(FollowPlan.crosses_up(UP, RIGHT))
	assert_near(FollowPlan.duration(second), 3.9)


# The practice levels (2026-12-12). Each a Kin only; the comment is the
# file's solution as the player repeats it.

## Next Column: a Kin at [0,2]; then moved one column to [1,2].
func test_level_11_waves() -> void:
	var waves: Array = _play_level(11)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(0, 2), Vector2i(0, 2), RIGHT, RIGHT, 0, "11.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(1, 2), Vector2i(0, 2), RIGHT, RIGHT, 0, "11.2")
	assert_near(FollowPlan.duration(second), 2.6)


## Three Streams: a Kin at [1,1], moved to [2,1], then to [0,1], facing right.
func test_level_12_waves() -> void:
	var waves: Array = _play_level(12)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(1, 1), Vector2i(1, 1), RIGHT, RIGHT, 0, "12.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(1, 1), RIGHT, RIGHT, 0, "12.2")
	assert_near(FollowPlan.duration(second), 2.6)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(0, 1), Vector2i(2, 1), RIGHT, RIGHT, 0, "12.3")
	assert_near(FollowPlan.duration(third), 2.6)


## Down, Then Right: a Kin at [2,1] turned down; then moved to [1,3] (still
## facing down) and turned right through up: left, up, cleared, placed
## facing right (4 taps).
func test_level_15_waves() -> void:
	var waves: Array = _play_level(15)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, DOWN, 1, "15.1")
	assert_near(FollowPlan.duration(first), 2.35)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(1, 3), Vector2i(2, 1), DOWN, RIGHT, 4, "15.2")
	assert_near(FollowPlan.duration(second), 5.5)


## Switchback: the Z in the file's order ([3,0] turned down, then [3,2],
## already right); the top Kin moved to [3,3] and turned up; then moved to
## [1,2] and turned right through up (cleared, placed again: 2 taps).
func test_level_16_waves() -> void:
	var waves: Array = _play_level(16)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 2)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1, "16.1 a")
	_check_step(first[1], FollowPlan.KIND_PLACE, Vector2i(3, 2), Vector2i(3, 2), RIGHT, RIGHT, 0, "16.1 b")
	assert_near(FollowPlan.duration(first), 3.25)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(3, 0), DOWN, UP, 2, "16.2")
	assert_near(FollowPlan.duration(second), 3.5)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(1, 2), Vector2i(3, 3), UP, RIGHT, 2, "16.3")
	assert_near(FollowPlan.duration(third), 4.6)


## Meeting Point: a Kin at [2,2] turned down; then moved up to [2,1].
func test_level_20_waves() -> void:
	var waves: Array = _play_level(20)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, DOWN, 1, "20.1")
	assert_near(FollowPlan.duration(first), 2.35)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(2, 1), Vector2i(2, 2), DOWN, DOWN, 0, "20.2")
	assert_near(FollowPlan.duration(second), 2.6)


## Crossroads: a Kin at [2,2] turned left; moved to [3,2]; then moved to
## [4,2] and a second Kin placed at [2,2], from right to left again (no
## remembered direction: 2 taps).
func test_level_21_waves() -> void:
	var waves: Array = _play_level(21)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, LEFT, 2, "21.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(2, 2), LEFT, LEFT, 0, "21.2")
	assert_near(FollowPlan.duration(second), 2.6)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 2)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(4, 2), Vector2i(3, 2), LEFT, LEFT, 0, "21.3 a")
	_check_step(third[1], FollowPlan.KIND_PLACE, Vector2i(2, 2), Vector2i(2, 2), RIGHT, LEFT, 2, "21.3 b")
	assert_near(FollowPlan.duration(third), 4.4)


## Either Way: a Kin at [2,1] facing right; turned half round to the left
## (down, left); turned back to the right through up (up, cleared, placed
## facing right: 3 taps).
func test_level_25_waves() -> void:
	var waves: Array = _play_level(25)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, RIGHT, 0, "25.1")
	assert_near(FollowPlan.duration(first), 1.9)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 1)
	_check_step(second[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), RIGHT, LEFT, 2, "25.2")
	assert_near(FollowPlan.duration(second), 2.8)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 1)
	_check_step(third[0], FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), LEFT, RIGHT, 3, "25.3")
	assert_near(FollowPlan.duration(third), 4.35)


## Separate Ways: the corner Kin [2,0] turned left; then a Kin at [2,1]
## turned up (3 taps) and the corner Kin turned right through up (3 taps),
## played at THE FIT's tempo; then the column Kin moved to [3,2] (still up),
## a Kin placed at [3,0] (already right) and the corner Kin turned back left.
func test_level_26_waves() -> void:
	var waves: Array = _play_level(26)
	var first: Array[Dictionary] = waves[0]
	assert_eq(first.size(), 1)
	_check_step(first[0], FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), RIGHT, LEFT, 2, "26.1")
	assert_near(FollowPlan.duration(first), 2.8)
	var second: Array[Dictionary] = waves[1]
	assert_eq(second.size(), 2)
	_check_step(second[0], FollowPlan.KIND_PLACE, Vector2i(2, 1), Vector2i(2, 1), RIGHT, UP, 3, "26.2 a")
	_check_step(second[1], FollowPlan.KIND_TURN, Vector2i(2, 0), Vector2i(2, 0), LEFT, RIGHT, 3, "26.2 b")
	assert_near(FollowPlan.duration(second), FollowPlan.FIT_SEC)
	assert_true(FollowPlan.tempo(second) < 1.0)
	var third: Array[Dictionary] = waves[2]
	assert_eq(third.size(), 3)
	_check_step(third[0], FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(2, 1), UP, UP, 0, "26.3 a")
	_check_step(third[1], FollowPlan.KIND_PLACE, Vector2i(3, 0), Vector2i(3, 0), RIGHT, RIGHT, 0, "26.3 b")
	_check_step(third[2], FollowPlan.KIND_TURN, Vector2i(2, 0), Vector2i(2, 0), RIGHT, LEFT, 2, "26.3 c")
	assert_near(FollowPlan.duration(third), 5.3)


# The practice levels added on 2026-12-12 (spec 15.40 amended: rule 1 has
# 4 levels, rules 2-4 have 5). Each a Kin only; the rows as in _teach_pins(),
# checked by hand against each file's "solution" (THE TAP CYCLE, 2026-12-17):
# 13 Top Shelf, a Kin hopping along the top row; 17 Upstream, turned left,
# then moved across and turned right through up (3 taps); 18 Hairpin, turned
# down in the corner, then moved under the Observer and turned up, and a
# second Kin turned left; 22 After the Turn, the corner Kin and the merging
# Kin, each turned down, the second moving two cells down; 23 Head On, a Kin
# facing up where the streams meet, moved two cells up; 27 The Fork, a Kin
# that leads the other type on and the fork Kin turned half round (2 taps,
# down to up); 28 Swap Sides, both Kins turned when the type changes, the
# right one from up to left through the clear (4 taps), at THE FIT's tempo.
func _practice_pins() -> Dictionary:
	var place: StringName = FollowPlan.KIND_PLACE
	var move: StringName = FollowPlan.KIND_MOVE
	var turn: StringName = FollowPlan.KIND_TURN
	return {
		13: [
			[1.9, [[place, ADDER, Vector2i(2, 0), Vector2i(2, 0), RIGHT, RIGHT, 0]]],
			[2.6, [[move, ADDER, Vector2i(0, 0), Vector2i(2, 0), RIGHT, RIGHT, 0]]],
			[2.6, [[move, ADDER, Vector2i(3, 0), Vector2i(0, 0), RIGHT, RIGHT, 0]]],
		],
		17: [
			[2.8, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, LEFT, 2]]],
			[5.05, [[move, ADDER, Vector2i(0, 1), Vector2i(3, 1), LEFT, RIGHT, 3]]],
		],
		18: [
			[2.35, [[place, ADDER, Vector2i(0, 0), Vector2i(0, 0), RIGHT, DOWN, 1]]],
			[5.3, [[move, ADDER, Vector2i(0, 2), Vector2i(0, 0), DOWN, UP, 2], [place, ADDER, Vector2i(1, 2), Vector2i(1, 2), RIGHT, LEFT, 2]]],
		],
		22: [
			[3.7, [[place, ADDER, Vector2i(4, 0), Vector2i(4, 0), RIGHT, DOWN, 1], [place, ADDER, Vector2i(4, 1), Vector2i(4, 1), RIGHT, DOWN, 1]]],
			[2.6, [[move, ADDER, Vector2i(4, 3), Vector2i(4, 1), DOWN, DOWN, 0]]],
		],
		23: [
			[3.25, [[place, ADDER, Vector2i(2, 3), Vector2i(2, 3), RIGHT, UP, 3]]],
			[2.6, [[move, ADDER, Vector2i(2, 1), Vector2i(2, 3), UP, UP, 0]]],
		],
		27: [
			[2.35, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, DOWN, 1]]],
			[3.7, [[place, ADDER, Vector2i(1, 1), Vector2i(1, 1), RIGHT, RIGHT, 0], [turn, ADDER, Vector2i(3, 1), Vector2i(3, 1), DOWN, UP, 2]]],
		],
		28: [
			[4.15, [[place, ADDER, Vector2i(1, 1), Vector2i(1, 1), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, UP, 3]]],
			[5.8, [[turn, ADDER, Vector2i(3, 1), Vector2i(3, 1), UP, LEFT, 4], [turn, ADDER, Vector2i(1, 1), Vector2i(1, 1), RIGHT, UP, 3]]],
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
	assert_eq(pins.keys(), [13, 17, 18, 22, 23, 27, 28], "the practice levels added on 2026-12-12")
	_check_pins(pins)


# The teaching levels from 29 on (2026-12-12): their first visit plays the
# demo too. Each wave is [duration, [[kind, type, pos, from, dir_from, dir,
# taps], ...]], measured again for THE TAP CYCLE (2026-12-17) from what
# FollowPlan computes and checked by hand against each file's "solution":
# every step in the file's order (35 wave 1: [3,3], [3,0], [1,0]), every
# place from right; 35 wave 2 and 41 wave 2 remove by tapping until the cell
# is empty (left: 2 taps, right: 4); 45 wave 2 moves both Echoes out and
# places the Kin between them (the file removes them and places three: two
# moves and a place cost fewer taps); 45 wave 3, 57 waves 2-4 remove what
# holds a target cell first; 45 wave 3 turns the Echo from left to down
# through up (4 taps) and plays at MIN_TEMPO, so it lasts 6.31 s, past
# FIT_SEC and under MAX_SEC (the ruling of 2026-12-17: MIN_TEMPO stays the
# owner's 0.6, MAX_SEC goes to 6.5); 57 wave 4 is the trade untied (a
# removal, a move, a place). The waves at 5.8 s play at THE FIT's tempo.
func _teach_pins() -> Dictionary:
	var place: StringName = FollowPlan.KIND_PLACE
	var move: StringName = FollowPlan.KIND_MOVE
	var remove: StringName = FollowPlan.KIND_REMOVE
	return {
		29: [
			[1.9, [[place, ADDER, Vector2i(1, 2), Vector2i(1, 2), RIGHT, RIGHT, 0]]],
			[3.95, [[move, ADDER, Vector2i(1, 0), Vector2i(1, 2), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1]]],
			[2.35, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, DOWN, 1]]],
		],
		32: [
			[2.35, [[place, ADDER, Vector2i(3, 0), Vector2i(3, 0), RIGHT, DOWN, 1]]],
			[1.9, [[place, SUBTRACTOR, Vector2i(2, 0), Vector2i(2, 0), RIGHT, RIGHT, 0]]],
		],
		35: [
			[5.8, [[place, ADDER, Vector2i(3, 3), Vector2i(3, 3), RIGHT, UP, 3], [place, ADDER, Vector2i(3, 0), Vector2i(3, 0), RIGHT, LEFT, 2], [place, ADDER, Vector2i(1, 0), Vector2i(1, 0), RIGHT, DOWN, 1]]],
			[5.1, [[remove, ADDER, Vector2i(3, 0), Vector2i(3, 0), LEFT, LEFT, 2], [place, SUBTRACTOR, Vector2i(3, 0), Vector2i(3, 0), RIGHT, LEFT, 2]]],
			[1.9, [[place, SUBTRACTOR, Vector2i(0, 1), Vector2i(0, 1), RIGHT, RIGHT, 0]]],
			[3.25, [[place, ADDER, Vector2i(3, 1), Vector2i(3, 1), RIGHT, UP, 3]]],
		],
		38: [
			[2.8, [[place, ADDER, Vector2i(1, 4), Vector2i(1, 4), RIGHT, RIGHT, 0], [place, SUBTRACTOR, Vector2i(3, 4), Vector2i(3, 4), RIGHT, RIGHT, 0]]],
			[5.1, [[move, ADDER, Vector2i(4, 1), Vector2i(1, 4), RIGHT, DOWN, 1], [move, SUBTRACTOR, Vector2i(4, 3), Vector2i(3, 4), RIGHT, DOWN, 1]]],
			[5.5, [[move, ADDER, Vector2i(1, 3), Vector2i(4, 1), DOWN, RIGHT, 4]]],
		],
		41: [
			[1.9, [[place, SUBTRACTOR, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0]]],
			[4.2, [[remove, SUBTRACTOR, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 4]]],
			[1.9, [[place, SUBTRACTOR, Vector2i(2, 2), Vector2i(2, 2), RIGHT, RIGHT, 0]]],
		],
		45: [
			[3.25, [[place, MULTIPLIER, Vector2i(1, 2), Vector2i(1, 2), RIGHT, RIGHT, 0], [place, MULTIPLIER, Vector2i(2, 2), Vector2i(2, 2), RIGHT, DOWN, 1]]],
			[5.8, [[move, MULTIPLIER, Vector2i(6, 2), Vector2i(2, 2), DOWN, LEFT, 1], [place, ADDER, Vector2i(2, 2), Vector2i(2, 2), RIGHT, DOWN, 1], [move, MULTIPLIER, Vector2i(5, 2), Vector2i(1, 2), RIGHT, UP, 3]]],
			[6.31, [[remove, ADDER, Vector2i(2, 2), Vector2i(2, 2), DOWN, DOWN, 3], [move, MULTIPLIER, Vector2i(2, 2), Vector2i(6, 2), LEFT, DOWN, 4]]],
		],
		46: [
			[4.6, [[place, MULTIPLIER, Vector2i(2, 0), Vector2i(2, 0), RIGHT, DOWN, 1], [place, ADDER, Vector2i(2, 5), Vector2i(2, 5), RIGHT, DOWN, 1], [place, SUBTRACTOR, Vector2i(2, 7), Vector2i(2, 7), RIGHT, RIGHT, 0]]],
			[2.6, [[move, ADDER, Vector2i(2, 3), Vector2i(2, 5), DOWN, DOWN, 0]]],
		],
		48: [
			[5.05, [[place, ADDER, Vector2i(2, 4), Vector2i(2, 4), RIGHT, RIGHT, 0], [place, MULTIPLIER, Vector2i(6, 6), Vector2i(6, 6), RIGHT, UP, 3], [place, SUBTRACTOR, Vector2i(6, 4), Vector2i(6, 4), RIGHT, RIGHT, 0]]],
			[5.8, [[move, ADDER, Vector2i(3, 4), Vector2i(2, 4), RIGHT, RIGHT, 0], [move, MULTIPLIER, Vector2i(2, 4), Vector2i(6, 6), UP, RIGHT, 2]]],
			[5.55, [[move, MULTIPLIER, Vector2i(6, 6), Vector2i(2, 4), RIGHT, UP, 3], [move, ADDER, Vector2i(2, 4), Vector2i(3, 4), RIGHT, RIGHT, 0]]],
		],
		51: [
			[2.35, [[place, DIVIDER, Vector2i(6, 1), Vector2i(6, 1), RIGHT, DOWN, 1]]],
			[3.5, [[move, DIVIDER, Vector2i(4, 7), Vector2i(6, 1), DOWN, UP, 2]]],
			[2.35, [[place, ADDER, Vector2i(6, 1), Vector2i(6, 1), RIGHT, DOWN, 1]]],
		],
		54: [
			[2.35, [[place, DIVIDER, Vector2i(6, 2), Vector2i(6, 2), RIGHT, DOWN, 1]]],
			[5.3, [[move, DIVIDER, Vector2i(5, 6), Vector2i(6, 2), DOWN, UP, 2], [place, ADDER, Vector2i(5, 0), Vector2i(5, 0), RIGHT, LEFT, 2]]],
		],
		55: [
			[5.05, [[place, DIVIDER, Vector2i(4, 6), Vector2i(4, 6), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(8, 6), Vector2i(8, 6), RIGHT, UP, 3], [place, SUBTRACTOR, Vector2i(8, 5), Vector2i(8, 5), RIGHT, RIGHT, 0]]],
			[2.6, [[move, DIVIDER, Vector2i(5, 6), Vector2i(4, 6), RIGHT, RIGHT, 0]]],
			[5.8, [[move, DIVIDER, Vector2i(7, 4), Vector2i(5, 6), RIGHT, DOWN, 1], [move, ADDER, Vector2i(7, 5), Vector2i(8, 6), UP, RIGHT, 2]]],
		],
		57: [
			[5.5, [[place, SUBTRACTOR, Vector2i(1, 1), Vector2i(1, 1), RIGHT, UP, 3], [place, MULTIPLIER, Vector2i(4, 7), Vector2i(4, 7), RIGHT, UP, 3]]],
			[5.8, [[remove, SUBTRACTOR, Vector2i(1, 1), Vector2i(1, 1), UP, UP, 1], [move, MULTIPLIER, Vector2i(1, 1), Vector2i(4, 7), UP, UP, 0], [place, DIVIDER, Vector2i(4, 7), Vector2i(4, 7), RIGHT, UP, 3]]],
			[5.8, [[remove, DIVIDER, Vector2i(4, 7), Vector2i(4, 7), UP, UP, 1], [move, MULTIPLIER, Vector2i(4, 7), Vector2i(1, 1), UP, UP, 0], [place, SUBTRACTOR, Vector2i(1, 1), Vector2i(1, 1), RIGHT, UP, 3]]],
			[5.8, [[remove, MULTIPLIER, Vector2i(4, 7), Vector2i(4, 7), UP, UP, 1], [move, SUBTRACTOR, Vector2i(4, 7), Vector2i(1, 1), UP, UP, 0], [place, MULTIPLIER, Vector2i(1, 1), Vector2i(1, 1), RIGHT, UP, 3]]],
		],
		58: [
			[5.8, [[place, MULTIPLIER, Vector2i(8, 1), Vector2i(8, 1), RIGHT, UP, 3], [place, DIVIDER, Vector2i(4, 4), Vector2i(4, 4), RIGHT, DOWN, 1], [place, ADDER, Vector2i(4, 6), Vector2i(4, 6), RIGHT, DOWN, 1], [place, SUBTRACTOR, Vector2i(4, 8), Vector2i(4, 8), RIGHT, DOWN, 1]]],
			[5.05, [[move, MULTIPLIER, Vector2i(4, 7), Vector2i(8, 1), UP, DOWN, 3]]],
			[3.5, [[move, MULTIPLIER, Vector2i(8, 1), Vector2i(4, 7), DOWN, UP, 2]]],
		],
	}


# The first stretch (first world, Task 6.2): one wave each, every Kin placed
# facing right and tapped round to its facing in the file's order (2 one
# tap to down, 3 and 5 three taps to up, 6 and 8 two taps to left; 9 is the
# longest at 5.5 s, under FIT_SEC). Measured from what FollowPlan computes on
# 2026-12-17 and checked by hand against each file's "solution".
func _stretch_pins() -> Dictionary:
	var place: StringName = FollowPlan.KIND_PLACE
	return {
		2: [[2.35, [[place, ADDER, Vector2i(2, 1), Vector2i(2, 1), RIGHT, DOWN, 1]]]],
		3: [[3.25, [[place, ADDER, Vector2i(2, 3), Vector2i(2, 3), RIGHT, UP, 3]]]],
		4: [[3.25, [[place, ADDER, Vector2i(0, 2), Vector2i(0, 2), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(3, 2), Vector2i(3, 2), RIGHT, DOWN, 1]]]],
		5: [[3.25, [[place, ADDER, Vector2i(3, 3), Vector2i(3, 3), RIGHT, UP, 3]]]],
		6: [[3.7, [[place, ADDER, Vector2i(0, 1), Vector2i(0, 1), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(4, 1), Vector2i(4, 1), RIGHT, LEFT, 2]]]],
		7: [[3.25, [[place, ADDER, Vector2i(1, 0), Vector2i(1, 0), RIGHT, DOWN, 1], [place, ADDER, Vector2i(1, 3), Vector2i(1, 3), RIGHT, RIGHT, 0]]]],
		8: [[3.7, [[place, ADDER, Vector2i(1, 2), Vector2i(1, 2), RIGHT, RIGHT, 0], [place, ADDER, Vector2i(2, 3), Vector2i(2, 3), RIGHT, LEFT, 2]]]],
		9: [[5.5, [[place, ADDER, Vector2i(4, 2), Vector2i(4, 2), RIGHT, DOWN, 1], [place, ADDER, Vector2i(2, 0), Vector2i(2, 0), RIGHT, DOWN, 1], [place, ADDER, Vector2i(2, 5), Vector2i(2, 5), RIGHT, LEFT, 2]]]],
		10: [[5.05, [[place, ADDER, Vector2i(2, 2), Vector2i(2, 2), RIGHT, LEFT, 2], [place, ADDER, Vector2i(0, 4), Vector2i(0, 4), RIGHT, UP, 3]]]],
	}


func test_first_stretch_is_won_by_following_and_pinned() -> void:
	var pins: Dictionary = _stretch_pins()
	for number: int in range(2, GameTypes.FIRST_STRETCH_LAST + 1):
		assert_true(pins.has(number), "first stretch level %d is pinned" % number)
	_check_pins(pins)


func test_teaching_levels_are_won_by_following_and_pinned() -> void:
	var pins: Dictionary = _teach_pins()
	assert_eq(pins.size(), TEACH.size(), "every teaching level is pinned")
	for number: int in TEACH:
		assert_true(pins.has(number), "level %d is pinned" % number)
	_check_pins(pins)


## A teaching level without a first-visit demo is one whose demo would play
## longer than MAX_SEC in some wave, and no other (audit 2026-12-22, H).
func test_only_a_demo_that_is_too_long_is_left_out() -> void:
	for number: int in TutorialPolicy.DEMO_TOO_LONG:
		var level: LevelData = _level(number)
		assert_true(level.has_cue(), "level %d is a teaching level" % number)
		var session: GameSession = GameSession.create(level)
		var longest: float = 0.0
		for turn: int in level.turns:
			var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
			var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), target, session)
			longest = maxf(longest, FollowPlan.duration(steps))
			_apply(session, steps)
			session.resolve_pulse()
			if not session.is_finished:
				session.begin_plan()
		assert_true(longest > FollowPlan.MAX_SEC, "level %d: its longest wave plays %.2f s" % [number, longest])


## TEACH is the teaching levels from 29 on, read from the level files' cue
## ("New: ..."), and each pin covers every wave of its file.
func test_teach_covers_every_teaching_level() -> void:
	for number: int in range(TutorialPolicy.FOLLOW_LAST_LEVEL + 1, GameTypes.LEVEL_COUNT + 1):
		var level: LevelData = _level(number)
		var plays: bool = level.has_cue() and not TutorialPolicy.DEMO_TOO_LONG.has(number)
		assert_eq(TEACH.has(number), plays, "level %d: pinned exactly when it teaches" % number)
		if TEACH.has(number):
			assert_eq(TEACH[number], level.turns, "level %d: one demo per wave" % number)


## Applying the steps reaches the stored arrangement on every wave of levels
## 1-12 (the first stretch's boards, Task 6.2, have no first-visit demo since
## Task 6.4, but the second miss of a visit and two finished misses play it)
## and of every teaching level, and the level is won (_play_level()
## checks both); a removal shows only where the file's solution removes.
func test_following_wins_every_first_visit_level() -> void:
	var levels: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 19, 24]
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
	assert_eq(removing, [35, 41, 45, 57] as Array[int], "the levels whose solution removes")


func test_waves_cover_every_follow_level() -> void:
	var follow: Array[int] = []
	for number: int in shipped_levels():
		if number <= TutorialPolicy.FOLLOW_LAST_LEVEL:
			follow.append(number)
	for number: int in follow:
		assert_true(WAVES.has(number), "level %d has the demo and is pinned here" % number)
		if WAVES.has(number):
			assert_eq(WAVES[number], _level(number).turns, "level %d: one demo per wave" % number)
	assert_eq(WAVES.size(), follow.size(), "no level past the demo's last")
	for number: int in WAVES:
		assert_true(number <= TutorialPolicy.FOLLOW_LAST_LEVEL, "level %d is a follow level" % number)


## Levels 1-28 never need a removal (the demo can remove since 2026-12-12,
## for the teaching levels from 29 on): every step of every wave of
## levels 1-28 is a place, a move or a turn, and the wave before a level's
## next one leaves no spare behind, so no stored solution of these levels
## asks for a removal (an EXTRA mark before or after the steps would mean
## one). Under THE TAP CYCLE (2026-12-17) a turn through up empties its cell
## on the way and places the operator there again, which is no removal: the
## operator ends on its cell. Those turns are pinned: the waves of levels
## 1-28 whose taps clear a cell and place it again. _apply() checks that the
## steps reach the stored arrangement with the cycle's own taps.
func test_no_follow_level_needs_a_removal() -> void:
	var kinds: Array[StringName] = [FollowPlan.KIND_PLACE, FollowPlan.KIND_MOVE, FollowPlan.KIND_TURN]
	var through_up: Array[String] = []
	for number: int in WAVES:
		var level: LevelData = _level(number)
		var session: GameSession = GameSession.create(level)
		for turn: int in int(WAVES[number]):
			var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
			var before: Array[Dictionary] = HintPlanner.arrangement_of(session)
			for mark: Dictionary in FollowPlan.marks(before, target, session):
				assert_ne(mark["state"], FollowPlan.STATE_EXTRA, "level %d wave %d: %s is not wanted" % [number, turn + 1, mark["pos"]])
			var steps: Array[Dictionary] = FollowPlan.steps(before, target, session)
			assert_false(steps.is_empty(), "level %d wave %d asks for a move" % [number, turn + 1])
			for step: Dictionary in steps:
				assert_true(kinds.has(StringName(step["kind"])), "level %d wave %d: %s" % [number, turn + 1, step["kind"]])
				if FollowPlan.crosses_up(step["dir_from"], step["dir"]):
					through_up.append("%d.%d" % [number, turn + 1])
					assert_eq(int(step["taps"]), FollowPlan.cycle_taps(step["dir_from"], step["dir"]))
					assert_true(int(step["taps"]) >= 2, "a turn through up is 2 or more taps: the clear and the place")
			_apply(session, steps)
			assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target), "level %d wave %d reaches the stored board" % [number, turn + 1])
			session.resolve_pulse()
			if not session.is_finished:
				assert_true(session.begin_plan())
	assert_eq(through_up, ["15.2", "16.3", "17.2", "24.2", "25.3", "26.2", "28.2"] as Array[String], "the waves of levels 1-28 that turn through up")


func test_every_shipped_wave_is_under_the_longest_demo() -> void:
	for number: int in _pinned_levels():
		for steps: Array[Dictionary] in _play_level(number):
			assert_true(FollowPlan.duration(steps) > 0.0)
			assert_true(FollowPlan.duration(steps) < FollowPlan.MAX_SEC, "level %d: %.2f s" % [number, FollowPlan.duration(steps)])


# ----------------------------------------------------------------------------
# The order of the steps
# ----------------------------------------------------------------------------

## Every place appears facing right (no remembered direction), so every
## order that keeps the dependencies costs the same taps, and the steps keep
## the file's order: level 14 places [2,0] first.
func test_every_order_costs_the_same_taps_so_the_files_order_stays() -> void:
	var level: LevelData = _level(14)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	assert_eq(target[0]["pos"], Vector2i(2, 0), "the file places [2,0] first")
	assert_eq(target[1]["pos"], Vector2i(2, 2))
	var none: Array[Dictionary] = []
	var steps: Array[Dictionary] = FollowPlan.steps(none, target, session)
	assert_eq(steps.size(), 2)
	assert_eq(steps[0]["pos"], Vector2i(2, 0))
	assert_eq(steps[1]["pos"], Vector2i(2, 2))
	assert_eq(_taps(steps), 1)
	# The other order, by the same player: [2,2] from right (0 taps), then
	# [2,0] from right again (1 tap).
	assert_eq(FollowPlan.cycle_taps(RIGHT, RIGHT) + FollowPlan.cycle_taps(RIGHT, DOWN), 1)


## A step that turned leaves nothing behind: the next place is from right
## again.
func test_a_place_after_a_turn_still_appears_facing_right() -> void:
	var target: Array[Dictionary] = _list([_entry(Vector2i(1, 1), UP, 1), _entry(Vector2i(0, 0), UP, 2)])
	var none: Array[Dictionary] = []
	var steps: Array[Dictionary] = FollowPlan.steps(none, target, null)
	assert_eq(steps.size(), 2)
	assert_eq(steps[0]["pos"], Vector2i(1, 1), "the stored order")
	assert_eq(steps[0]["dir_from"], RIGHT)
	assert_eq(steps[0]["taps"], 3)
	assert_eq(steps[1]["pos"], Vector2i(0, 0))
	assert_eq(steps[1]["dir_from"], RIGHT, "no remembered direction")
	assert_eq(steps[1]["taps"], 3)


func test_many_steps_keep_the_stored_order() -> void:
	var entries: Array = []
	for i: int in 6:
		entries.append(_entry(Vector2i(i, 0), DOWN if i == 0 else RIGHT, i + 1))
	var none: Array[Dictionary] = []
	var steps: Array[Dictionary] = FollowPlan.steps(none, _list(entries), null)
	assert_eq(steps.size(), 6)
	for i: int in steps.size():
		assert_eq(steps[i]["pos"], Vector2i(i, 0))
		assert_eq(steps[i]["taps"], 1 if i == 0 else 0)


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
	var level: LevelData = _level(14)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	var spare: Vector2i = _free_cell(session, [Vector2i(2, 0), Vector2i(2, 2)])
	assert_true(session.place_operator(ADDER, spare, RIGHT))
	var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), target, session)
	assert_eq(steps.size(), 2)
	# Compared as text: Godot sorts StringNames by their address, not by
	# their letters, so a sort() of the kinds themselves is in no fixed order.
	var kinds: PackedStringArray = PackedStringArray()
	for step: Dictionary in steps:
		kinds.append(String(step["kind"]))
		assert_ne(step["pos"], spare, "no step lands on or removes the spare's cell")
		if step["kind"] == FollowPlan.KIND_MOVE:
			assert_eq(step["from"], spare)
	kinds.sort()
	assert_eq(kinds, PackedStringArray([String(FollowPlan.KIND_MOVE), String(FollowPlan.KIND_PLACE)]), "one move for the one spare, one place from stock")
	_apply(session, steps)
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target))


func test_a_move_takes_the_nearest_spare() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT), _entry(Vector2i(3, 2), RIGHT)])
	var target: Array[Dictionary] = _list([_entry(Vector2i(3, 3), RIGHT, 1)])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null)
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
	assert_eq(FollowPlan.steps(current, target, session).size(), 0, "nothing in stock, nothing spare: no step")
	assert_false(FollowPlan.matches(current, target))
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, session)
	assert_eq(marks.size(), 1, "the cell still shows where a piece is wanted")
	assert_eq(marks[0]["state"], FollowPlan.STATE_EMPTY)
	assert_eq(marks[0]["pos"], other)
	assert_eq(marks[0]["from"], other)


## An operator the target does not want at all is an EXTRA mark and a
## removal step (2026-12-12: the demo removes since the teaching levels from
## 29 on ask for it).
func test_an_extra_blocks_matches_and_is_a_mark_and_a_removal() -> void:
	var level: LevelData = _level(14)
	var session: GameSession = GameSession.create(level)
	var target: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	for entry: Dictionary in target:
		assert_true(session.place_operator(int(entry["type"]), entry["pos"], entry["dir"]))
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target))
	var extra: Vector2i = _free_cell(session, [])
	assert_true(session.place_operator(ADDER, extra, LEFT))
	var current: Array[Dictionary] = HintPlanner.arrangement_of(session)
	assert_false(FollowPlan.matches(current, target))
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, session)
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_REMOVE, extra, extra, LEFT, LEFT, 2, "the removal: left, up, cleared")
	var marks: Array[Dictionary] = FollowPlan.marks(current, target, session)
	assert_eq(marks.size(), 1)
	assert_eq(marks[0]["state"], FollowPlan.STATE_EXTRA)
	assert_eq(marks[0]["pos"], extra)
	assert_eq(marks[0]["type"], ADDER)
	assert_eq(marks[0]["have_dir"], LEFT)
	_apply(session, steps)
	var after: Array[Dictionary] = HintPlanner.arrangement_of(session)
	assert_true(FollowPlan.matches(after, target))
	assert_eq(FollowPlan.marks(after, target, session).size(), 0, "no extra mark is left once it is removed")


## A move is preferred to a removal: a spare of the wanted type moves, and
## only what no move takes is removed, after the targets (a removal that
## empties nothing a later step needs comes last).
func test_moves_first_and_only_the_rest_is_removed() -> void:
	var current: Array[Dictionary] = _list([_entry(Vector2i(0, 0), RIGHT), _entry(Vector2i(4, 4), RIGHT)])
	var target: Array[Dictionary] = _list([_entry(Vector2i(1, 0), RIGHT, 1)])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null)
	assert_eq(steps.size(), 2)
	_check_step(steps[0], FollowPlan.KIND_MOVE, Vector2i(1, 0), Vector2i(0, 0), RIGHT, RIGHT, 0, "the near one moves")
	_check_step(steps[1], FollowPlan.KIND_REMOVE, Vector2i(4, 4), Vector2i(4, 4), RIGHT, RIGHT, 4, "the far one goes: four taps from right")
	var none: Array[Dictionary] = []
	var all_gone: Array[Dictionary] = FollowPlan.steps(current, none, null)
	assert_eq(all_gone.size(), 2, "an empty target removes everything")
	assert_eq(all_gone[0]["pos"], Vector2i(0, 0), "row-major")
	assert_eq(all_gone[1]["pos"], Vector2i(4, 4))


## Levels 45 and 48 (29 and 32 in the 48-level numbering of that day),
## wave 2, before 2026-12-12: a target cell held by an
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
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null)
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
	var swap: Array[Dictionary] = FollowPlan.steps(held, only_kin, null)
	assert_eq(swap.size(), 2)
	assert_eq(swap[0]["kind"], FollowPlan.KIND_REMOVE, "the removal comes first: it empties the cell")
	assert_eq(swap[0]["type"], MULTIPLIER)
	assert_eq(swap[0]["dir_from"], DOWN)
	assert_eq(swap[0]["taps"], 3, "down, left, up: three taps empty the cell")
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
	var steps: Array[Dictionary] = FollowPlan.steps(held, only_kin, null)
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
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null)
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
## stock back) comes before the place (level 57 wave 4, with no stock left).
func test_two_types_trading_cells_are_untied() -> void:
	var level: LevelData = _level(57)
	var session: GameSession = GameSession.create(level)
	assert_true(session.place_operator(MULTIPLIER, Vector2i(4, 7), UP))
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(1, 1), UP))
	var current: Array[Dictionary] = HintPlanner.arrangement_of(session)
	var target: Array[Dictionary] = _list([
		_entry(Vector2i(1, 1), UP, 1, MULTIPLIER),
		_entry(Vector2i(4, 7), UP, 2, SUBTRACTOR),
	])
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, session)
	_apply(session, steps)
	assert_true(FollowPlan.matches(HintPlanner.arrangement_of(session), target), "the trade is reached on the real rules")
	var swap: Array[Dictionary] = FollowPlan.steps(_list([_entry(Vector2i(4, 7), UP, 0, MULTIPLIER), _entry(Vector2i(1, 1), UP, 0, SUBTRACTOR)]), target, null)
	var kinds: Array[StringName] = []
	for step: Dictionary in swap:
		kinds.append(step["kind"])
	assert_eq(kinds, [FollowPlan.KIND_REMOVE, FollowPlan.KIND_MOVE, FollowPlan.KIND_PLACE] as Array[StringName], "removal, move, place")
	assert_eq(swap[0]["pos"], Vector2i(4, 7))
	assert_eq(swap[1]["from"], Vector2i(1, 1))
	assert_eq(swap[2]["pos"], Vector2i(1, 1))
	assert_eq(swap[2]["type"], MULTIPLIER)
	assert_eq(swap[0]["taps"], 1, "the Echo faces up: one tap empties its cell")
	assert_eq(swap[2]["dir_from"], RIGHT, "the Echo is placed again from right")
	assert_eq(swap[2]["taps"], 3)


## Level 57 wave 4, followed from the start: on every wave the first step
## and the still picture agree. A removal's cell has an extra mark of the
## same type and no mark moves the operator away from it; a move's source
## is a drawn move mark; a place or a turn has its own drawn mark. Wave 4
## is the trade: its first step removes the Echo on (4, 7), and the marks
## show that removal, not the Echo moving to (1, 1).
func test_level_57_steps_and_marks_agree_on_every_wave() -> void:
	var level: LevelData = _level(57)
	var session: GameSession = GameSession.create(level)
	var saw_trade: bool = false
	for turn: int in level.turns:
		var target: Array[Dictionary] = HintPlanner.target_arrangement(level, turn)
		var now: Array[Dictionary] = HintPlanner.arrangement_of(session)
		while not FollowPlan.matches(now, target):
			var steps: Array[Dictionary] = FollowPlan.steps(now, target, session)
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
				assert_eq(first["kind"], FollowPlan.KIND_REMOVE, "57.4 begins with the removal")
				assert_eq(first["pos"], Vector2i(4, 7))
				saw_trade = true
			var one: Array[Dictionary] = [first]
			_apply(session, one)
			now = HintPlanner.arrangement_of(session)
		session.resolve_pulse()
		if not session.is_finished:
			assert_true(session.begin_plan())
	assert_true(saw_trade, "wave 4 starts on the trade")
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN, "level 57 is won by following one step at a time")


func test_marks_of_the_shipped_waves() -> void:
	var level: LevelData = _level(14)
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
	var level: LevelData = _level(14)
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
## beat (TAP_SEC at the wave's tempo) each, on the step's own cell, over a
## ghost that is whole there, or over no ghost at all for the tap that
## places again after a clear (THE TAP CYCLE: only in a turn through up);
## never over a ghost that rises or fades, never during the lead, an
## appear, a slide, a rest or the settle; and a step is at most four taps.
func test_the_tap_ring_is_the_one_stated_exception() -> void:
	const DT: float = 1.0 / 240.0
	for number: int in _pinned_levels():
		for steps: Array[Dictionary] in _play_level(number):
			var taps: int = 0
			for step: Dictionary in steps:
				assert_true(int(step["taps"]) <= 4, "level %d: a step is at most four taps" % number)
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
					var step: Dictionary = steps[int(pose["done_steps"])]
					var tap_t: float = float(tap["t"])
					assert_true(tap_t >= 0.0 and tap_t <= 1.0, "a ring's age is a share of its beat")
					assert_eq(tap["pos"], step["pos"], "level %d: on the step's own cell" % number)
					if ghost.is_empty():
						assert_true(StringName(step["kind"]) != FollowPlan.KIND_REMOVE and FollowPlan.crosses_up(step["dir_from"], step["dir"]),
							"level %d: a ring with no ghost only places again in a turn through up" % number)
					else:
						assert_true(is_equal_approx(float(ghost["alpha"]), FollowPlan.PLAY_ALPHA), "level %d: a ring shows only over a whole ghost" % number)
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
	# Level 25 wave 2: right to left, two turns (down, left).
	var steps: Array[Dictionary] = _play_level(25)[1]
	var beat: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC
	var before: Dictionary = FollowPlan.pose_at(steps, beat + FollowPlan.TAP_SEC * 0.25)
	assert_eq(before["tap"]["pos"], Vector2i(2, 1))
	assert_near(float(before["tap"]["t"]), 0.25)
	assert_eq(before["ghost"]["dir"], RIGHT)
	var after: Dictionary = FollowPlan.pose_at(steps, beat + FollowPlan.TAP_SEC * 0.75)
	assert_near(float(after["tap"]["t"]), 0.75)
	assert_eq(after["ghost"]["dir"], DOWN)
	# Three beats, each one clockwise step (level 24 wave 1: down, left, up).
	var three: Array[Dictionary] = _play_level(24)[0]
	var seen: Array[Vector2i] = []
	for i: int in 3:
		var pose: Dictionary = FollowPlan.pose_at(three, beat + FollowPlan.TAP_SEC * (float(i) + 0.75))
		seen.append(pose["ghost"]["dir"])
	assert_eq(seen, [DOWN, LEFT, UP])


## THE TAP CYCLE on the timeline, level 24 wave 2 (up to right, 2 taps): the
## tap on up is a beat over the whole ghost, which stays facing up; the
## ghost then fades (REMOVE_FADE_SEC); the next tap is a beat on the empty
## cell (a ring, no ghost); the ghost appears again facing right
## (APPEAR_SEC); then the rest.
func test_a_turn_through_up_clears_and_places_again() -> void:
	var steps: Array[Dictionary] = _play_level(24)[1]
	assert_near(FollowPlan.tempo(steps), 1.0)
	var lead: float = FollowPlan.LEAD_SEC
	var appear: float = FollowPlan.APPEAR_SEC
	var tap: float = FollowPlan.TAP_SEC
	var fade: float = FollowPlan.REMOVE_FADE_SEC
	assert_near(FollowPlan.duration(steps), lead + appear + tap + fade + tap + appear + FollowPlan.REST_SEC + FollowPlan.SETTLE_SEC)
	var on_up: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap * 0.75)
	assert_eq(on_up["tap"]["pos"], Vector2i(2, 1))
	assert_eq(on_up["ghost"]["dir"], UP, "the tap on up does not turn: it clears")
	assert_near(float(on_up["ghost"]["alpha"]), FollowPlan.PLAY_ALPHA)
	var fading: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap + fade * 0.5)
	assert_true((fading["tap"] as Dictionary).is_empty(), "no ring while it fades")
	assert_eq(fading["ghost"]["dir"], UP)
	assert_true(float(fading["ghost"]["alpha"]) > 0.0 and float(fading["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA)
	var empty: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap + fade + tap * 0.5)
	assert_true((empty["ghost"] as Dictionary).is_empty(), "the cell is empty for the tap that places")
	assert_eq(empty["tap"]["pos"], Vector2i(2, 1))
	assert_near(float(empty["tap"]["t"]), 0.5)
	var rising: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap + fade + tap + appear * 0.5)
	assert_true((rising["tap"] as Dictionary).is_empty())
	assert_eq(rising["ghost"]["dir"], RIGHT, "placed again facing right")
	assert_eq(rising["ghost"]["at"], Vector2(2.0, 1.0))
	assert_true(float(rising["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA)
	var rest: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap + fade + tap + appear + FollowPlan.REST_SEC * 0.5)
	assert_eq(rest["ghost"]["dir"], RIGHT)
	assert_near(float(rest["ghost"]["alpha"]), FollowPlan.PLAY_ALPHA)


func test_pose_slides_a_move_along_its_arrow() -> void:
	var steps: Array[Dictionary] = _play_level(19)[1]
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
	var place: Array[Dictionary] = _play_level(19)[0]
	assert_true((FollowPlan.pose_at(place, FollowPlan.LEAD_SEC + 0.1)["arrow"] as Dictionary).is_empty())


func test_pose_counts_the_steps_done() -> void:
	# Level 14 wave 1: [2,0] turned down (1 tap), then [2,2].
	var steps: Array[Dictionary] = _play_level(14)[0]
	var first_end: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + FollowPlan.TAP_SEC + FollowPlan.REST_SEC
	assert_eq(FollowPlan.pose_at(steps, first_end - 0.01)["done_steps"], 0)
	var second: Dictionary = FollowPlan.pose_at(steps, first_end + 0.01)
	assert_eq(second["done_steps"], 1)
	assert_eq(second["ghost"]["at"], Vector2(2.0, 2.0), "the second ghost is the second step's")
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
	return FollowPlan.steps(current, none, null)


## A removal under THE TAP CYCLE (2026-12-17): the ghost appears over the
## operator, a tap turns it from left to up (the facing snaps mid-beat), the
## tap on up is a beat over the whole ghost facing up, then the ghost fades
## (REMOVE_FADE_SEC) and the rest shows nothing. Tap rings, no hold ring.
func test_a_removal_taps_until_it_is_gone() -> void:
	var steps: Array[Dictionary] = _removal()
	assert_eq(steps.size(), 1)
	_check_step(steps[0], FollowPlan.KIND_REMOVE, Vector2i(2, 2), Vector2i(2, 2), LEFT, LEFT, 2, "left: up, then cleared")
	var lead: float = FollowPlan.LEAD_SEC
	var appear: float = FollowPlan.APPEAR_SEC
	var tap: float = FollowPlan.TAP_SEC
	var fade: float = FollowPlan.REMOVE_FADE_SEC
	assert_near(FollowPlan.duration(steps), lead + appear + 2.0 * tap + fade + FollowPlan.REST_SEC + FollowPlan.SETTLE_SEC)
	assert_near(FollowPlan.tempo(steps), 1.0)
	var rising: Dictionary = FollowPlan.pose_at(steps, lead + appear * 0.5)
	assert_eq(rising["ghost"]["at"], Vector2(2.0, 2.0), "the ghost lies over the operator")
	assert_eq(rising["ghost"]["dir"], LEFT)
	assert_true(float(rising["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA)
	assert_true((rising["arrow"] as Dictionary).is_empty() and (rising["tap"] as Dictionary).is_empty(), "no ring before the ghost is whole")
	assert_false(rising.has("hold"), "no hold ring: the demo taps")
	var turning: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap * 0.75)
	assert_eq(turning["tap"]["pos"], Vector2i(2, 2))
	assert_eq(turning["ghost"]["dir"], UP, "left to up, mid-beat")
	var clearing: Dictionary = FollowPlan.pose_at(steps, lead + appear + tap + tap * 0.75)
	assert_eq(clearing["tap"]["pos"], Vector2i(2, 2))
	assert_near(float(clearing["tap"]["t"]), 0.75)
	assert_eq(clearing["ghost"]["dir"], UP, "the tap on up clears, it does not turn")
	assert_near(float(clearing["ghost"]["alpha"]), FollowPlan.PLAY_ALPHA)
	var fading: Dictionary = FollowPlan.pose_at(steps, lead + appear + 2.0 * tap + fade * 0.5)
	assert_true((fading["tap"] as Dictionary).is_empty(), "the ring has gone with its beat")
	assert_true(float(fading["ghost"]["alpha"]) > 0.0 and float(fading["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA)
	var gone: Dictionary = FollowPlan.pose_at(steps, lead + appear + 2.0 * tap + fade + FollowPlan.REST_SEC * 0.5)
	assert_true((gone["ghost"] as Dictionary).is_empty(), "the rest after a removal shows nothing")
	assert_true((gone["tap"] as Dictionary).is_empty())
	assert_eq(gone["done_steps"], 0)


## Every fall of a ghost from whole to nothing (a removal's last tap, the
## clear of a turn through up) takes at least UiStyle.LIGHT_EASE_MIN, on
## every shipped wave.
func test_every_ghost_fades_no_faster_than_the_stage_allows() -> void:
	const DT: float = 1.0 / 240.0
	var seen: Array[String] = []
	for number: int in _pinned_levels():
		var waves: Array = _play_level(number)
		for w: int in waves.size():
			var steps: Array[Dictionary] = waves[w]
			var whole_at: float = -1.0
			var whole_step: int = -1
			var total: float = FollowPlan.duration(steps)
			var t: float = 0.0
			while t < total:
				var pose: Dictionary = FollowPlan.pose_at(steps, t)
				var ghost: Dictionary = pose["ghost"]
				var alpha: float = float(ghost.get("alpha", 0.0))
				var step: int = int(pose["done_steps"])
				if not ghost.is_empty() and alpha >= FollowPlan.PLAY_ALPHA - 0.0001:
					whole_at = t
					whole_step = step
				elif whole_at >= 0.0 and step == whole_step and (ghost.is_empty() or alpha <= 0.0001):
					assert_true(t - whole_at >= UiStyle.LIGHT_EASE_MIN - 2.0 * DT, "level %d: a ghost faded in %.3f s" % [number, t - whole_at])
					seen.append("%d.%d" % [number, w + 1])
					whole_at = -1.0
				t += DT
	assert_eq(seen, ["15.2", "16.3", "17.2", "24.2", "25.3", "26.2", "28.2", "35.2", "38.3", "41.2", "45.3", "45.3", "48.2", "55.3", "57.2", "57.3", "57.4", "58.2"] as Array[String],
		"the turns through up and the removals of the pinned waves")


## THE FIT (2026-12-17, THE TAP CYCLE): a wave over FIT_SEC plays its lead,
## slides, taps and rests faster and lasts FIT_SEC; the rest play at tempo
## 1. Pinned: the waves THE FIT plays faster, and the one shipped wave that
## MIN_TEMPO stops short of FIT_SEC (45.3: the ruling of 2026-12-17 keeps
## the owner's MIN_TEMPO 0.6 and raises MAX_SEC to 6.5, so it lasts 6.31 s).
func test_the_fit_plays_long_waves_faster_and_never_the_short_ones() -> void:
	var fitted: Array[String] = []
	var held: Array[String] = []
	for number: int in _pinned_levels():
		var waves: Array = _play_level(number)
		for w: int in waves.size():
			var steps: Array[Dictionary] = waves[w]
			var scale: float = FollowPlan.tempo(steps)
			assert_true(scale >= FollowPlan.MIN_TEMPO and scale <= 1.0)
			assert_true(FollowPlan.duration(steps) < FollowPlan.MAX_SEC, "level %d.%d is under MAX_SEC" % [number, w + 1])
			if scale < 1.0:
				fitted.append("%d.%d" % [number, w + 1])
			if is_equal_approx(scale, FollowPlan.MIN_TEMPO):
				held.append("%d.%d" % [number, w + 1])
				assert_true(FollowPlan.duration(steps) > FollowPlan.FIT_SEC, "level %d: held at MIN_TEMPO, it runs past FIT_SEC" % number)
			else:
				assert_true(FollowPlan.duration(steps) <= FollowPlan.FIT_SEC + 0.0005, "level %d.%d fits FIT_SEC" % [number, w + 1])
				if scale < 1.0:
					assert_near(FollowPlan.duration(steps), FollowPlan.FIT_SEC, "level %d: a fitted wave lasts FIT_SEC" % number, 0.0005)
	assert_eq(fitted, ["26.2", "28.2", "35.1", "45.2", "45.3", "48.2", "55.3", "57.2", "57.3", "57.4", "58.1"] as Array[String], "the waves THE FIT plays faster")
	assert_eq(held, ["45.3"] as Array[String], "the waves held at MIN_TEMPO")
	assert_near(FollowPlan.MIN_TEMPO, 0.6, "the owner's MIN_TEMPO (ruling of 2026-12-17)")
	var long_wave: Array[Dictionary] = _play_level(45)[1]
	assert_true(FollowPlan.tempo(long_wave) < 0.7, "45.2 plays its beats at %.2f" % FollowPlan.tempo(long_wave))
	var longest: Array[Dictionary] = _play_level(45)[2]
	assert_near(FollowPlan.duration(longest), 6.31, "45.3, the longest shipped wave, at MIN_TEMPO", 0.001)
	# The beats THE FIT never changes: the appear stays whole.
	var at_appear: Dictionary = FollowPlan.pose_at(long_wave, FollowPlan.LEAD_SEC * FollowPlan.tempo(long_wave) + FollowPlan.APPEAR_SEC * 0.5)
	assert_true(float(at_appear["ghost"]["alpha"]) < FollowPlan.PLAY_ALPHA, "still easing in half way through APPEAR_SEC")
	# Many steps never go under MIN_TEMPO, so they may run past FIT_SEC.
	var entries: Array = []
	for i: int in 8:
		entries.append(_entry(Vector2i(i, 0), LEFT, i + 1))
	var none: Array[Dictionary] = []
	var many: Array[Dictionary] = FollowPlan.steps(none, _list(entries), null)
	assert_near(FollowPlan.tempo(many), FollowPlan.MIN_TEMPO)
	assert_true(FollowPlan.duration(many) > FollowPlan.FIT_SEC)
