extends "res://tests/test_base.gd"
## PulseWords (src/systems/pulse_words.gd): what is said aloud of a pulse, and
## the worths it is told (TurnResult.emitted_worth(), collected_worth(),
## lost_worth(), turned_away()).

const PulseWords := preload("res://src/systems/pulse_words.gd")

const LEVELS: int = 64


## The result of one pulse on a 5 x 5 board: the Emitters of `sources`, an
## Observer at (4, 2) for 9 red, and Kins facing right on `kins`.
func _pulse(sources: Array, kins: Array[Vector2i], turns: int = 1) -> TurnResult:
	var level: LevelData = make_level({
		"grid_size": [5, 5], "operators_available": {"adder": 9}, "turns": turns,
		"sources": sources, "collection_zones": [collector([4, 2], ["red"], 9)]})
	var session: GameSession = GameSession.create(level)
	for pos: Vector2i in kins:
		assert_true(session.place_operator(GameTypes.OpType.ADDER, pos, GameTypes.DIR_RIGHT), "a Kin on %s" % pos)
	return session.resolve_pulse()


func test_three_that_meet_arrive_as_one_worth_three() -> void:
	var result: TurnResult = _pulse([source([0, 2], "red", "right", [3])], [Vector2i(2, 2)] as Array[Vector2i])
	assert_eq([result.emitted_count, result.collected_count, result.lost_count], [3, 1, 0], "the counts alone do not add up")
	assert_eq([result.emitted_worth(), result.collected_worth(), result.lost_worth()], [3, 3, 0], "the worths do")
	assert_eq(PulseWords.started(result, 1), "Pulse started. 3 particles enter the grid.")
	assert_eq(PulseWords.finished(result, 1, false), "Pulse finished. 1 particle collected, worth 3 in all. Nothing was lost.")


func test_a_merged_particle_that_is_lost_says_what_it_was_worth() -> void:
	# Merged on (2, 1), and out of the grid on the right.
	var result: TurnResult = _pulse([source([0, 1], "red", "right", [2])], [Vector2i(2, 1)] as Array[Vector2i])
	assert_eq([result.emitted_worth(), result.collected_worth(), result.lost_worth()], [2, 0, 2])
	assert_eq(PulseWords.finished(result, 1, false), "Pulse finished. Nothing reached an Observer. 1 particle lost, worth 2 in all.")


## Where an Observer turned particles away, "Nothing reached an Observer." would
## be untrue, and why they are lost is what level 24 is about.
func test_what_an_observer_turns_away_is_said() -> void:
	var one: TurnResult = _pulse([source([0, 2], "blue", "right", [1])], [] as Array[Vector2i])
	assert_eq([one.collected_count, one.turned_away()], [0, 1])
	assert_eq(PulseWords.finished(one, 1, false),
		"Pulse finished. Nothing was collected. 1 particle lost, worth 1 in all. It ran into an Observer that does not take its type.")
	var two: TurnResult = _pulse([source([0, 2], "blue", "right", [2])], [] as Array[Vector2i])
	assert_eq(PulseWords.finished(two, 1, false),
		"Pulse finished. Nothing was collected. 2 particles lost, worth 2 in all. They ran into an Observer that does not take their type.")
	# Two reds leave the grid: they are lost, but no Observer saw them.
	var some: TurnResult = _pulse([source([0, 2], "blue", "right", [1]), source([0, 0], "red", "right", [2])], [] as Array[Vector2i])
	assert_eq([some.lost_count, some.turned_away()], [3, 1])
	assert_eq(PulseWords.finished(some, 1, false),
		"Pulse finished. Nothing was collected. 3 particles lost, worth 3 in all. 1 of them ran into an Observer that does not take its type.")
	var most: TurnResult = _pulse([source([0, 2], "blue", "right", [2]), source([0, 0], "red", "right", [1])], [] as Array[Vector2i])
	assert_true(PulseWords.finished(most, 1, false).ends_with(" 2 of them ran into an Observer that does not take their type."), PulseWords.finished(most, 1, false))
	# Beside what was collected it says why the rest was not.
	var both: TurnResult = _pulse([source([0, 2], "red", "right", [1]), source([4, 0], "blue", "down", [1])], [] as Array[Vector2i])
	assert_eq([both.collected_count, both.turned_away()], [1, 1])
	assert_eq(PulseWords.finished(both, 1, false),
		"Pulse finished. 1 particle collected, worth 1 in all. 1 particle lost, worth 1 in all. It ran into an Observer that does not take its type.")


func test_particles_worth_more_than_one_say_so_as_they_enter() -> void:
	var result: TurnResult = _pulse([source([0, 2], "red", "right", [2], 3)], [] as Array[Vector2i])
	assert_eq(PulseWords.started(result, 1), "Pulse started. 2 particles enter the grid, worth 6 in all.")


func test_one_particle_is_one() -> void:
	var result: TurnResult = _pulse([source([0, 2], "red", "right", [1])], [] as Array[Vector2i])
	assert_eq(PulseWords.started(result, 1), "Pulse started. 1 particle enters the grid.")


func test_a_wave_is_named_and_so_are_its_points() -> void:
	var result: TurnResult = _pulse([source([0, 2], "red", "right", [2, 2])], [] as Array[Vector2i], 2)
	assert_eq(PulseWords.started(result, 2), "Pulse started. Wave 1 of 2. 2 particles enter the grid.")
	assert_eq(PulseWords.finished(result, 2, false), "Wave 1 of 2 finished. 2 particles collected, worth 2 in all. Nothing was lost.",
		"stars that count pieces: no points")
	result.score_gained = 120
	assert_eq(PulseWords.finished(result, 2, true), "Wave 1 of 2 finished. 2 particles collected, worth 2 in all. Nothing was lost. Plus 120 points.")
	result.score_gained = -1
	assert_eq(PulseWords.finished(result, 2, true), "Wave 1 of 2 finished. 2 particles collected, worth 2 in all. Nothing was lost. Minus 1 point.")
	result.score_gained = 1
	result.multiplier = 4
	assert_eq(PulseWords.finished(result, 2, true), "Wave 1 of 2 finished. 2 particles collected, worth 2 in all. Nothing was lost. Plus 1 point. Combo multiplier 4.")


## What waiting cost or care gave back is a sentence of its own right after
## (GameBoard.care_spoken()), so the points do not have it in them too: heard
## one after the other, 270 less 50 is the 220 the score grows by.
func test_the_points_leave_out_what_waiting_cost_or_gave_back() -> void:
	var result: TurnResult = _pulse([source([0, 2], "red", "right", [2, 2])], [] as Array[Vector2i], 2)
	for look: Array in [[220, -50, " Plus 270 points."], [180, 50, " Plus 130 points."], [-50, -50, " Plus 0 points."], [-20, 50, " Minus 70 points."]]:
		result.score_gained = look[0]
		result.care_points = look[1]
		assert_true(PulseWords.finished(result, 2, true).ends_with(look[2]), "%s: %s" % [str(look), PulseWords.finished(result, 2, true)])


## A Kin that is given more than it keeps destroys the rest: no particle is
## lost, but "Nothing was lost." beside it would be untrue.
func test_what_a_full_kin_destroys_is_said_and_not_called_nothing() -> void:
	var result: TurnResult = _pulse([source([0, 2], "red", "right", [6], 2)], [Vector2i(2, 2)] as Array[Vector2i])
	assert_eq([result.collected_worth(), result.lost_count, result.capped_density], [9, 0, 3])
	assert_eq(PulseWords.finished(result, 1, false), "Pulse finished. 1 particle collected, worth 9 in all. A particle holds at most 9, so 3 is destroyed.")


## What an Echo adds and a Tide takes away on purpose is said too.
func test_what_echo_adds_and_tide_takes_away_is_said() -> void:
	var added: TurnResult = _pulse_with("multiplier", GameTypes.OpType.MULTIPLIER, 1)
	assert_true(added.changed_worth(GameTypes.OpType.MULTIPLIER) > 0, "the Echo made copies")
	assert_true(PulseWords.finished(added, 1, false).contains(" Echo added %d." % added.changed_worth(GameTypes.OpType.MULTIPLIER)), PulseWords.finished(added, 1, false))
	var taken: TurnResult = _pulse_with("subtractor", GameTypes.OpType.SUBTRACTOR, 1)
	assert_eq(PulseWords.finished(taken, 1, false), "Pulse finished. Nothing reached an Observer. Nothing was lost. Tide took away 2.")
	var halved: TurnResult = _pulse_with("subtractor", GameTypes.OpType.SUBTRACTOR, 8)
	assert_eq(PulseWords.finished(halved, 1, false), "Pulse finished. 2 particles collected, worth 8 in all. Nothing was lost. Tide took away 8.")


## The result of one pulse of 2 particles worth `density` through one piece.
func _pulse_with(id: String, type: int, density: int) -> TurnResult:
	var level: LevelData = make_level({
		"grid_size": [5, 5], "operators_available": {id: 1}, "turns": 1,
		"sources": [source([0, 2], "red", "right", [2], density)], "collection_zones": [collector([4, 2], ["red"], 9)]})
	var session: GameSession = GameSession.create(level)
	assert_true(session.place_operator(type, Vector2i(2, 2), GameTypes.DIR_RIGHT), "the piece stands")
	return session.resolve_pulse()


## THE NUMBERS ADD UP, as a listener hears them: on every level, in every wave
## of the stored solution, with an empty board and with the pieces of the
## first wave left standing, what is said to enter and what an Echo adds is
## what is said to be collected, lost, destroyed and taken away.
func test_what_is_said_adds_up_on_every_level() -> void:
	var waves: int = 0
	var turned: int = 0
	for n: int in range(1, LEVELS + 1):
		var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n])
		for way: String in ["stored", "empty", "left standing"]:
			var session: GameSession = GameSession.create(level)
			while not session.is_finished:
				if way == "stored" or (way == "left standing" and session.turn_index == 0):
					session.apply_actions(session.solution_actions_for_current_turn())
				var result: TurnResult = session.resolve_pulse()
				waves += 1
				var before: String = PulseWords.started(result, session.turns_total)
				var after: String = PulseWords.finished(result, session.turns_total, true)
				var entered: int = _number(before, "worth (\\d+) in all")
				if entered < 0:
					entered = _number(before, "(\\d+) particles? enters? the grid")
				var given: int = entered + maxi(0, _number(after, "Echo added (\\d+)"))
				var gone: int = 0
				for part: String in ["collected, worth (\\d+) in all", "lost, worth (\\d+) in all", "so (\\d+) is destroyed", "Tide took away (\\d+)"]:
					gone += maxi(0, _number(after, part))
				if given != gone:
					fail("level %d, wave %d, %s: %d in, %d out: %s %s" % [n, result.turn + 1, way, given, gone, before, after])
				if result.turned_away() > 0 and after.contains("Nothing reached an Observer"):
					fail("level %d, wave %d, %s: an Observer turned some away: %s" % [n, result.turn + 1, way, after])
				turned += result.turned_away()
				if result.capped_density > 0 and after.contains("Nothing was lost"):
					fail("level %d, wave %d, %s: something was destroyed: %s" % [n, result.turn + 1, way, after])
				if not session.is_finished:
					session.begin_plan()
	assert_true(waves > 400, "waves played: %d" % waves)
	assert_true(turned > 20, "particles an Observer turned away: %d" % turned)


## The number `pattern` finds in `text`, -1 for none.
func _number(text: String, pattern: String) -> int:
	var found: RegExMatch = RegEx.create_from_string(pattern).search(text)
	return -1 if found == null else found.get_string(1).to_int()
