extends "res://tests/test_base.gd"
## ParticleMeetings (src/ui/look/particle_meetings.gd, particles plan T10,
## spec 15.33 "Meetings are a look, never a rule"): which pairs of particles
## of different types meet in one cascade step, and the spawner's list that
## shows them. Hand-written moves for the rules (same type never, a pair
## once, the closest approach of a crossing and a head-on pass, the cap and
## `busy`, linear work), the 25 stored solutions for a count per level
## (printed; only levels 17, 20 and 25 are asserted), the spawner's list
## and drawing values, and the purity rules of the plan's section 4.

const ParticleMeetings := preload("res://src/ui/look/particle_meetings.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const Particle := preload("res://src/particles/particle.gd")
const ReplayLooks := preload("res://src/particles/replay_looks.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")

const REACH: float = ParticleMeetings.REACH


# A move from the centre of cell `from` to the centre of cell `to`.
func _move(id: int, type: int, from: Vector2i, to: Vector2i) -> Dictionary:
	return {"id": id, "type": type, "from": Vector2(from) + Vector2(0.5, 0.5), "to": Vector2(to) + Vector2(0.5, 0.5)}


func _find(moves: Array[Dictionary], cap: int = 99, busy: Dictionary[int, bool] = {}, met: Dictionary[Vector2i, bool] = {}, stats: Dictionary = {}) -> Array[Dictionary]:
	return ParticleMeetings.find(moves, REACH, cap, busy, met, stats)


# ----------------------------------------------------------------------------
# The rules
# ----------------------------------------------------------------------------

func test_same_type_never_meets() -> void:
	var moves: Array[Dictionary] = [
		_move(1, RED, Vector2i(0, 0), Vector2i(1, 0)),
		_move(2, RED, Vector2i(1, 0), Vector2i(0, 0)),
		_move(3, RED, Vector2i(1, 1), Vector2i(1, 0)),
	]
	var met: Dictionary[Vector2i, bool] = {}
	assert_eq(_find(moves, 99, {}, met).size(), 0, "one type never meets itself")
	assert_true(met.is_empty(), "and nothing is remembered")


func test_head_on_pass_is_found_at_the_middle() -> void:
	var moves: Array[Dictionary] = [
		_move(4, BLUE, Vector2i(3, 2), Vector2i(2, 2)),
		_move(1, RED, Vector2i(2, 2), Vector2i(3, 2)),
	]
	var found: Array[Dictionary] = _find(moves)
	assert_eq(found.size(), 1, "one pair")
	var pair: Dictionary = found[0]
	assert_eq(int(pair["a"]), 1, "a is the lower id")
	assert_eq(int(pair["b"]), 4)
	assert_eq(int(pair["type_a"]), RED, "each end keeps its own type")
	assert_eq(int(pair["type_b"]), BLUE)
	assert_near(float(pair["t"]), 0.5, "they pass in the middle of the step")
	assert_near(float(pair["gap"]), 0.0, "and touch there")
	assert_true((pair["at"] as Vector2).is_equal_approx(Vector2(3.0, 2.5)), "on the border between the two cells: %s" % pair["at"])


func test_crossing_is_found_at_the_landing() -> void:
	# Both arrive on (1, 1): one from the left, one from above.
	var moves: Array[Dictionary] = [
		_move(1, RED, Vector2i(0, 1), Vector2i(1, 1)),
		_move(2, GREEN, Vector2i(1, 0), Vector2i(1, 1)),
	]
	var found: Array[Dictionary] = _find(moves)
	assert_eq(found.size(), 1)
	assert_near(float(found[0]["t"]), 1.0, "closest when both have landed")
	assert_near(float(found[0]["gap"]), 0.0)
	assert_true((found[0]["at"] as Vector2).is_equal_approx(Vector2(1.5, 1.5)))


func test_too_far_apart_is_no_meeting() -> void:
	# Two lanes two cells apart, side by side.
	var moves: Array[Dictionary] = [
		_move(1, RED, Vector2i(0, 0), Vector2i(1, 0)),
		_move(2, BLUE, Vector2i(0, 2), Vector2i(1, 2)),
	]
	assert_eq(_find(moves).size(), 0, "2 cells is outside the reach of %.2f" % REACH)
	# One cell apart is inside it.
	moves[1] = _move(2, BLUE, Vector2i(0, 1), Vector2i(1, 1))
	var found: Array[Dictionary] = _find(moves)
	assert_eq(found.size(), 1, "neighbouring lanes are within reach")
	assert_near(float(found[0]["gap"]), 1.0)
	assert_near(float(found[0]["t"]), 0.0, "side by side all step: the first moment counts")


func test_an_excited_move_is_found_on_the_cell_between() -> void:
	# The Excited one flies (0,0) -> (2,0); the other crosses (1,0) late.
	var moves: Array[Dictionary] = [
		_move(1, RED, Vector2i(0, 0), Vector2i(2, 0)),
		_move(2, YELLOW, Vector2i(1, 3), Vector2i(1, 2)),
	]
	var found: Array[Dictionary] = _find(moves)
	assert_eq(found.size(), 0, "the nearest they come is over 1.5 cells")
	moves[1] = _move(2, YELLOW, Vector2i(1, 2), Vector2i(1, 1))
	found = _find(moves)
	assert_eq(found.size(), 1, "found through the cell between")
	assert_true(float(found[0]["gap"]) < REACH)


func test_a_pair_meets_only_once() -> void:
	# A Prism's two types leave it together and travel on, step after step.
	var met: Dictionary[Vector2i, bool] = {}
	var first: Array[Dictionary] = [
		_move(7, GREEN, Vector2i(2, 0), Vector2i(3, 0)),
		_move(8, YELLOW, Vector2i(2, 0), Vector2i(3, 0)),
	]
	var found: Array[Dictionary] = _find(first, 99, {}, met)
	assert_eq(found.size(), 1, "found as they leave")
	assert_true(met.has(Vector2i(7, 8)), "remembered under (lower id, higher id)")
	var second: Array[Dictionary] = [
		_move(8, YELLOW, Vector2i(3, 0), Vector2i(4, 0)),
		_move(7, GREEN, Vector2i(3, 0), Vector2i(4, 0)),
	]
	assert_eq(_find(second, 99, {}, met).size(), 0, "not again on the next step")
	assert_eq(met.size(), 1)


func test_one_meeting_per_particle_and_the_nearest_wins() -> void:
	# 1 passes 2 head on (gap 0) and runs beside 3 (gap 1).
	var moves: Array[Dictionary] = [
		_move(1, RED, Vector2i(0, 0), Vector2i(1, 0)),
		_move(2, BLUE, Vector2i(1, 0), Vector2i(0, 0)),
		_move(3, GREEN, Vector2i(0, 1), Vector2i(1, 1)),
	]
	var met: Dictionary[Vector2i, bool] = {}
	var found: Array[Dictionary] = _find(moves, 99, {}, met)
	assert_eq(found.size(), 1, "a particle is in one meeting at a time")
	assert_eq([int(found[0]["a"]), int(found[0]["b"])], [1, 2], "the nearest pair")
	# Its moment has passed: every pair that came within reach is remembered.
	assert_true(met.has(Vector2i(1, 3)) and met.has(Vector2i(2, 3)), "the pairs left out do not come back: %s" % met)


func test_busy_particles_are_left_out() -> void:
	var moves: Array[Dictionary] = [
		_move(1, RED, Vector2i(0, 0), Vector2i(1, 0)),
		_move(2, BLUE, Vector2i(1, 0), Vector2i(0, 0)),
	]
	var busy: Dictionary[int, bool] = {2: true}
	var met: Dictionary[Vector2i, bool] = {}
	assert_eq(_find(moves, 99, busy, met).size(), 0, "2 is in a meeting already")
	assert_true(met.has(Vector2i(1, 2)), "and the pair's moment has passed")
	assert_eq(busy.size(), 1, "find() does not change busy")


func test_the_cap() -> void:
	# Five head-on pairs in five rows.
	var moves: Array[Dictionary] = []
	for row: int in 5:
		moves.append(_move(row * 2 + 1, RED, Vector2i(0, row * 3), Vector2i(1, row * 3)))
		moves.append(_move(row * 2 + 2, BLUE, Vector2i(1, row * 3), Vector2i(0, row * 3)))
	assert_eq(_find(moves, 99).size(), 5)
	assert_eq(_find(moves, 3).size(), 3, "at most the cap")
	assert_eq(_find(moves, 0).size(), 0, "no room, no meeting")
	var found: Array[Dictionary] = _find(moves, 99)
	for index: int in range(1, found.size()):
		assert_true(float(found[index]["gap"]) >= float(found[index - 1]["gap"]), "sorted by gap")
	assert_eq(ParticleMeetings.cap_for(LookLevel.FULL), 6, "6 at Full")
	assert_eq(ParticleMeetings.cap_for(LookLevel.LIGHT), 3, "3 at Light")
	assert_eq(ParticleMeetings.cap_for(LookLevel.REDUCED), 0, "none under reduced motion")
	assert_eq(ParticleMeetings.cap_for(LookLevel.CONTRAST), 0, "none in high contrast")


func test_a_stack_meets_through_one_of_each_type() -> void:
	# Twelve Amplitude and twelve Frequency arrive on one cell from two sides.
	var moves: Array[Dictionary] = []
	for index: int in 12:
		moves.append(_move(index + 1, RED, Vector2i(0, 1), Vector2i(1, 1)))
	for index: int in 12:
		moves.append(_move(index + 21, BLUE, Vector2i(1, 0), Vector2i(1, 1)))
	var stats: Dictionary = {}
	var found: Array[Dictionary] = _find(moves, 99, {}, {}, stats)
	assert_true(found.size() >= 1, "the two stacks meet")
	assert_eq([int(found[0]["a"]), int(found[0]["b"])], [1, 21], "through the first of each (the caller lists leads first)")
	assert_true(int(stats["pair_tests"]) <= 12 * moves.size(), "pair tests %d" % int(stats["pair_tests"]))


func test_the_work_is_linear() -> void:
	for count: int in [60, 200]:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 1234 + count
		var moves: Array[Dictionary] = []
		var dirs: Array[Vector2i] = [RIGHT, LEFT, UP, DOWN]
		for id: int in count:
			var from: Vector2i = Vector2i(rng.randi_range(0, 9), rng.randi_range(0, 9))
			var reach: int = 2 if rng.randf() < 0.2 else 1
			moves.append(_move(id + 1, rng.randi_range(0, 3), from, from + dirs[rng.randi_range(0, 3)] * reach))
		var stats: Dictionary = {}
		var found: Array[Dictionary] = _find(moves, 6, {}, {}, stats)
		assert_true(found.size() <= 6)
		assert_true(int(stats["pair_tests"]) > 0, "something was tested")
		assert_true(int(stats["pair_tests"]) <= 12 * count, "%d moves: %d pair tests, at most %d" % [count, int(stats["pair_tests"]), 12 * count])
		assert_true(int(stats["looked"]) <= ParticleMeetings.look_max(REACH) * count, "%d moves: %d bucket entries looked at" % [count, int(stats["looked"])])
	# Twelve in one cell.
	var stack: Array[Dictionary] = []
	for id: int in 12:
		stack.append(_move(id + 1, id % 4, Vector2i(2, 2), Vector2i(3, 2)))
	var stack_stats: Dictionary = {}
	_find(stack, 6, {}, {}, stack_stats)
	assert_true(int(stack_stats["pair_tests"]) <= 12 * 12, "12 in one cell: %d pair tests" % int(stack_stats["pair_tests"]))


func test_find_is_the_same_each_time() -> void:
	var moves: Array[Dictionary] = [
		_move(3, GREEN, Vector2i(0, 1), Vector2i(1, 1)),
		_move(1, RED, Vector2i(0, 0), Vector2i(1, 0)),
		_move(2, BLUE, Vector2i(1, 0), Vector2i(0, 0)),
		_move(5, YELLOW, Vector2i(4, 4), Vector2i(4, 5)),
		_move(6, RED, Vector2i(4, 5), Vector2i(4, 4)),
	]
	var first: Array[Dictionary] = _find(moves)
	var again: Array[Dictionary] = _find(moves)
	assert_eq(str(first), str(again), "no clock, no random number")
	assert_eq(first.size(), 2)


# ----------------------------------------------------------------------------
# The stored solutions
# ----------------------------------------------------------------------------

# The moves of cascade step `step` of `result`, with `types` (id -> type)
# kept up to date from the spawns and the operators' outputs.
func _moves_of(result: TurnResult, step: int, types: Dictionary[int, int]) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var events: Array = result.steps[step]
	for event: Dictionary in events:
		var kind: StringName = event["t"]
		if kind == &"move" and types.has(int(event["id"])):
			moves.append(_move(int(event["id"]), types[int(event["id"])], event["from"], event["to"]))
	for event: Dictionary in events:
		var kind: StringName = event["t"]
		if kind == &"spawn":
			types[int(event["id"])] = int(event["type"])
		elif kind == &"operate":
			var outputs: Array = event["outputs"]
			for output: Dictionary in outputs:
				types[int(output["id"])] = int(output["type"])
	return moves


func test_the_stored_solutions() -> void:
	var counts: Dictionary[int, int] = {}
	var together: Dictionary[int, int] = {}
	var worst_tests: float = 0.0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if not level.is_valid() or not level.has_solution:
			continue
		var session: GameSession = GameSession.create(level)
		var guard: int = 0
		counts[n] = 0
		together[n] = 0
		while not session.is_finished and guard < 50:
			guard += 1
			session.apply_actions(level.solution_actions(session.turn_index))
			var result: TurnResult = session.resolve_pulse()
			var types: Dictionary[int, int] = {}
			var met: Dictionary[Vector2i, bool] = {}
			for step: int in result.steps.size():
				var moves: Array[Dictionary] = _moves_of(result, step, types)
				if moves.is_empty():
					continue
				var stats: Dictionary = {}
				var found: Array[Dictionary] = ParticleMeetings.find(moves, REACH, 1000, {}, met, stats)
				worst_tests = maxf(worst_tests, float(stats["pair_tests"]) / float(moves.size()))
				counts[n] += found.size()
				for pair: Dictionary in found:
					if float(pair["gap"]) < 0.01 and is_zero_approx(float(pair["t"])):
						together[n] += 1
			if session.is_finished:
				break
			session.begin_plan()
	var line: String = ""
	for n: int in counts:
		line += "%d:%d(%d) " % [n, counts[n], together[n]]
	print("    meetings per level at reach %.2f, level:pairs(of them leaving a cell together): %s" % [REACH, line])
	print("    most pair tests per move in a step: %.2f" % worst_tests)
	assert_true(worst_tests <= 12.0, "linear on the real levels too")
	assert_true(counts.get(20, 0) >= 1, "level 20 has meetings")
	assert_true(counts.get(25, 0) >= 1, "level 25 has meetings")
	assert_true(together.get(17, 0) >= 1, "level 17: a Prism's types leave together")


# ----------------------------------------------------------------------------
# The spawner's list
# ----------------------------------------------------------------------------

func _spawner() -> ParticleSpawner:
	var layer: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(layer)
	return layer


func _snap(id: int, type: int, pos: Vector2i) -> Dictionary:
	return {"id": id, "type": type, "density": 2, "state": DRIFTING, "pos": pos, "dir": RIGHT}


func _with_settings(high_contrast: bool, reduced: bool, graphics: String, body: Callable) -> void:
	var settings: Node = ThemePalette.settings()
	if settings == null:
		body.call()
		return
	var was_contrast: bool = settings.get("high_contrast_mode")
	var was_reduced: bool = settings.get("reduced_motion")
	var was_graphics: String = str(settings.get("graphics"))
	settings.set("high_contrast_mode", high_contrast)
	settings.set("reduced_motion", reduced)
	settings.set("graphics", graphics)
	body.call()
	settings.set("high_contrast_mode", was_contrast)
	settings.set("reduced_motion", was_reduced)
	settings.set("graphics", was_graphics)


func test_the_spawner_keeps_meetings_apart_from_effects() -> void:
	var layer: ParticleSpawner = _spawner()
	layer.spawn(_snap(1, RED, Vector2i(0, 0)))
	layer.spawn(_snap(2, BLUE, Vector2i(1, 0)))
	layer.spawn(_snap(3, GREEN, Vector2i(2, 0)))
	assert_eq(layer.meeting_room(), ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings())), "all the room at first")
	assert_true(layer.add_meeting(1, 2), "added")
	assert_eq(layer.meeting_count(), 1)
	assert_eq(layer.effect_count(), 0, "a meeting is not an effect")
	assert_true(layer.dropped_effects().is_empty(), "and never a dropped one")
	assert_false(layer.add_meeting(2, 3), "2 is busy")
	assert_false(layer.add_meeting(3, 3), "not with itself")
	assert_false(layer.add_meeting(3, 99), "not with a particle that is not there")
	assert_eq(layer.meeting_busy(), {1: true, 2: true} as Dictionary[int, bool])
	var entry: Dictionary = layer.meetings()[0]
	assert_eq(int(entry["type_a"]), RED)
	assert_eq(int(entry["type_b"]), BLUE)
	assert_near(ParticleSpawner.meeting_alpha(entry), 0.0, "it starts dark")
	# It follows the two beads, rises over 0.5 s, falls over 0.5 s, and ends.
	var last: float = 0.0
	var peak: float = 0.0
	var steepest: float = 0.0
	var dt: float = 1.0 / 60.0
	layer.get_particle(1).position += Vector2(10.0, 0.0)
	for frame: int in 70:
		layer.call("_process", dt)
		if layer.meeting_count() == 0:
			break
		var now: float = ParticleSpawner.meeting_alpha(layer.meetings()[0])
		steepest = maxf(steepest, absf(now - last))
		peak = maxf(peak, now)
		last = now
		if frame == 0:
			assert_true((layer.meetings()[0]["pos_a"] as Vector2).is_equal_approx(layer.get_particle(1).position), "its end follows the bead")
	assert_near(peak, 1.0, "it reaches its strength", 0.05)
	assert_true(steepest <= dt / UiStyle.LIGHT_EASE_MIN + 0.001, "never faster than a light may: %.4f a frame" % steepest)
	assert_eq(layer.meeting_count(), 0, "gone after %.1f s" % StageLight.effect_seconds(ParticleSpawner.MEETING_SECONDS))
	assert_true(layer.meeting_busy().is_empty())
	layer.queue_free()


func test_a_meeting_outlives_its_particles_and_keeps_its_place() -> void:
	var layer: ParticleSpawner = _spawner()
	layer.spawn(_snap(1, RED, Vector2i(0, 0)))
	layer.spawn(_snap(2, BLUE, Vector2i(1, 0)))
	assert_true(layer.add_meeting(1, 2))
	layer.call("_process", 0.3)
	var where: Vector2 = layer.meetings()[0]["pos_b"]
	layer.remove(2)
	layer.call("_process", 0.1)
	assert_eq(layer.meeting_count(), 1, "the light finishes its fall")
	assert_true((layer.meetings()[0]["pos_b"] as Vector2).is_equal_approx(where), "its end stays where the bead was")
	layer.clear()
	assert_eq(layer.meeting_count(), 1, "clear() leaves lights to end")
	layer.clear(true)
	assert_eq(layer.meeting_count(), 0, "clear(true) cuts them")
	layer.queue_free()


func test_the_thread_eases_when_the_beads_jump() -> void:
	var layer: ParticleSpawner = _spawner()
	var a: Particle = layer.spawn(_snap(1, RED, Vector2i(0, 0)))
	var b: Particle = layer.spawn(_snap(2, BLUE, Vector2i(1, 0)))
	assert_true(layer.add_meeting(1, 2))
	var dt: float = 1.0 / 60.0
	# Two lights in one (the envelope and the nearness) may each move at the
	# light rate: never faster than twice it, and never a cut.
	var most: float = ParticleSpawner.MEETING_THREAD_ALPHA * 2.0 * dt / UiStyle.LIGHT_EASE_MIN + 0.0005
	var last: float = ParticleSpawner.meeting_thread_alpha(layer.meetings()[0])
	var steepest: float = 0.0
	var thread_seen: float = 0.0
	for frame: int in 70:
		# Half way through the beads jump apart (a restack, a collect), then
		# one passes right through the other.
		if frame == 30:
			b.position = a.position + Vector2(layer.cell_size * 1.8, 0.0)
		if frame == 40:
			b.position = a.position
		layer.call("_process", dt)
		if layer.meeting_count() == 0:
			break
		var now: float = ParticleSpawner.meeting_thread_alpha(layer.meetings()[0])
		steepest = maxf(steepest, absf(now - last))
		thread_seen = maxf(thread_seen, now)
		last = now
	assert_true(thread_seen > 0.1, "the thread shows (%.2f)" % thread_seen)
	assert_true(steepest <= most, "the thread never jumps: %.4f a frame, at most %.4f" % [steepest, most])
	layer.queue_free()


func test_the_cap_in_the_spawner() -> void:
	var layer: ParticleSpawner = _spawner()
	for id: int in 20:
		layer.spawn(_snap(id + 1, id % 2, Vector2i(id, 0)))
	var cap: int = ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings()))
	var added: int = 0
	for pair: int in 10:
		if layer.add_meeting(pair * 2 + 1, pair * 2 + 2):
			added += 1
	assert_eq(added, cap, "no more than the cap")
	assert_eq(layer.meeting_room(), 0)
	layer.queue_free()


func test_the_rings_lean_only_while_they_meet() -> void:
	var layer: ParticleSpawner = _spawner()
	var a: Particle = layer.spawn(_snap(1, RED, Vector2i(0, 0)))
	layer.spawn(_snap(2, BLUE, Vector2i(1, 0)))
	assert_near(a.ring_lean.a, 0.0, "no lean before")
	layer.add_meeting(1, 2)
	layer.call("_process", 0.5)
	if LookLevel.meeting_thread(LookLevel.of_settings(ThemePalette.settings())):
		assert_near(a.ring_lean.a, 1.0, "at the meeting's peak the lean is whole", 0.05)
		var blue: Color = ThemePalette.particle_color(BLUE)
		assert_true(Color(a.ring_lean, 1.0).is_equal_approx(Color(blue, 1.0)), "towards the other's colour")
	layer.call("_process", 0.6)
	assert_near(a.ring_lean.a, 0.0, "and none after")
	layer.queue_free()


func test_ring_quads_lean_halfway() -> void:
	var on: Array[bool] = [true, true, true]
	var plain: Particle.Quads = Particle.Quads.new()
	Particle.ring_quads(plain, Vector2.ZERO, 16.0, RED, DRIFTING, 1.0, Vector2.RIGHT, LookLevel.FULL, on, 0.25, 5, 9.0, 64.0)
	var leaning: Particle.Quads = Particle.Quads.new()
	var other: Color = ThemePalette.particle_color(BLUE)
	Particle.ring_quads(leaning, Vector2.ZERO, 16.0, RED, DRIFTING, 1.0, Vector2.RIGHT, LookLevel.FULL, on, 0.25, 5, 9.0, 64.0, 0.0, Color(other, 1.0))
	assert_eq(leaning.count(), plain.count(), "no new ring")
	assert_true(plain.count() > 0)
	var own: Color = plain.colors[0]
	var want: Color = own.lerp(Color(other.lightened(0.32), own.a), Particle.RING_LEAN)
	assert_true(leaning.colors[0].is_equal_approx(want), "halfway to the other's ring colour: %s, wanted %s" % [leaning.colors[0], want])
	assert_near(leaning.colors[0].a, own.a, "the alpha is the ring's own")
	assert_near(Particle.RING_LEAN, 0.5)


func test_nothing_under_reduced_motion_or_high_contrast() -> void:
	if ThemePalette.settings() == null:
		assert_eq(ParticleMeetings.cap_for(LookLevel.REDUCED), 0)
		return
	for mode: Array in [[true, false], [false, true]]:
		_with_settings(mode[0], mode[1], "full", func() -> void:
			var layer: ParticleSpawner = _spawner()
			layer.spawn(_snap(1, RED, Vector2i(0, 0)))
			layer.spawn(_snap(2, BLUE, Vector2i(1, 0)))
			assert_eq(layer.meeting_room(), 0, "no room at %s" % str(mode))
			assert_false(layer.add_meeting(1, 2), "none is added")
			layer.free())


# ----------------------------------------------------------------------------
# The driver
# ----------------------------------------------------------------------------

func test_the_driver_finds_meetings_once_per_step() -> void:
	var layer: ParticleSpawner = _spawner()
	var a: Particle = layer.spawn(_snap(1, RED, Vector2i(0, 0)))
	var b: Particle = layer.spawn(_snap(2, BLUE, Vector2i(1, 0)))
	a.move_to = layer.cell_center(Vector2i(1, 0))
	b.move_to = layer.cell_center(Vector2i(0, 0))
	var looks: ReplayLooks = ReplayLooks.new()
	looks.begin(OperatorEffectPlan.build(null), layer, 0.6)
	var wanted: int = 1 if ParticleMeetings.cap_for(LookLevel.of_settings(ThemePalette.settings())) > 0 else 0
	looks.start_step(1)
	assert_eq(layer.meeting_count(), wanted, "the head-on pair meets")
	looks.start_step(2)
	assert_eq(layer.meeting_count(), wanted, "and only once")
	for frame: int in 4:
		layer.call("_process", 0.5)
	assert_eq(layer.meeting_count(), 0, "its light is over")
	looks.start_step(3)
	assert_eq(layer.meeting_count(), 0, "the pair is remembered for the whole replay")
	# A new replay forgets.
	looks.begin(OperatorEffectPlan.build(null), layer, 0.6)
	ReplayLooks.meetings_enabled = false
	looks.start_step(1)
	assert_eq(layer.meeting_count(), 0, "switched off: none")
	ReplayLooks.meetings_enabled = true
	looks.start_step(1)
	assert_eq(layer.meeting_count(), wanted, "a new replay may show the pair again")
	looks.finish()
	layer.queue_free()


# ----------------------------------------------------------------------------
# Purity (plan section 4)
# ----------------------------------------------------------------------------

func _preloads_from_systems(path: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		if line.contains("preload(") and line.contains("res://src/systems/"):
			var name: String = line.get_slice("res://src/systems/", 1).get_slice("\"", 0)
			# A script may preload itself (const Self).
			if "res://src/systems/" + name != path:
				found.append(name)
	return found


func test_the_look_files_know_no_rule() -> void:
	for path: String in ["res://src/ui/look/particle_meetings.gd", "res://src/ui/look/particle_rings.gd", "res://src/particles/stack_line.gd"]:
		assert_true(FileAccess.file_exists(path), path)
		for name: String in _preloads_from_systems(path):
			assert_eq(name, "game_types.gd", "%s preloads only game_types.gd from src/systems" % path)
	for name: String in _preloads_from_systems("res://src/particles/replay_looks.gd"):
		assert_true(name in ["game_types.gd", "turn_result.gd", "operator_effect_plan.gd"], "replay_looks.gd preloads %s" % name)
	for name: String in _preloads_from_systems("res://src/systems/operator_effect_plan.gd"):
		assert_true(name in ["game_types.gd", "turn_result.gd", "replay_light_plan.gd"], "operator_effect_plan.gd preloads %s" % name)
	var source: String = FileAccess.get_file_as_string("res://src/ui/look/particle_meetings.gd")
	assert_true(source.begins_with("extends RefCounted"))
	for word: String in ["randf", "randi", "Time.", "particle.gd", "particle_spawner.gd"]:
		assert_false(source.contains(word), "particle_meetings.gd is pure: no %s" % word)


# The script without its comment lines (a comment may point at the look).
func _code_of(path: String) -> String:
	var code: PackedStringArray = PackedStringArray()
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		if not line.strip_edges().begins_with("#"):
			code.append(line)
	return "\n".join(code)


func test_no_rule_knows_the_look_files() -> void:
	var new_files: PackedStringArray = PackedStringArray([
		"particle_meetings", "particle_rings", "stack_line", "replay_looks", "bead_textures", "ParticleMeetings", "ReplayLooks",
	])
	var checked: int = 0
	var dir: DirAccess = DirAccess.open("res://src/systems")
	assert_not_null(dir)
	for file: String in dir.get_files():
		if not file.ends_with(".gd"):
			continue
		var source: String = _code_of("res://src/systems/" + file)
		for word: String in new_files:
			assert_false(source.contains(word), "src/systems/%s names %s" % [file, word])
		if file != "operator_effect_plan.gd":
			assert_false(source.contains("operator_effect_plan") or source.contains("OperatorEffectPlan"), "src/systems/%s names the effect plan" % file)
		checked += 1
	assert_true(checked > 20, "the rule files were read (%d)" % checked)
	for path: String in ["res://src/systems/play_report.gd", "res://src/systems/play_telemetry.gd", "res://src/systems/action_log.gd",
			"res://src/systems/game_session.gd", "res://src/systems/cascade_resolver.gd", "res://src/levels/save_manager.gd"]:
		assert_true(FileAccess.file_exists(path), path)
		assert_false(FileAccess.get_file_as_string(path).to_lower().contains("meeting"), "%s knows nothing of meetings" % path)
