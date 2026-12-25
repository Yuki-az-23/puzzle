extends "res://tests/test_base.gd"
## Where a lost particle's slide ends (phone audit 2026-12-22, fault 135;
## ParticleSpawner.stop_short(), used by the board and by LogReplay for the
## lesson card): with the front of its line at the far edge of its cross. It
## never runs over an Observer that turns it away, nor past its own cross,
## and never backwards; and it stops already in the step before the one it is
## lost in when that would take it past the cross.

const LogReplay := preload("res://src/particles/log_replay.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")

const CELL: float = 60.0
const HALF: float = 7.0
const STEP: float = 1.0 / 60.0
const WAYS: Dictionary[String, Vector2i] = {"right": Vector2i.RIGHT, "left": Vector2i.LEFT, "down": Vector2i.DOWN, "up": Vector2i.UP}


func _layer() -> ParticleSpawner:
	var layer: ParticleSpawner = ParticleSpawner.new()
	layer.cell_size = CELL
	tree.root.add_child(layer)
	return layer


## The cross beside an Observer that turns a particle away: `out` px from the
## middle of its cell, on the side the particle comes from.
func _spot(layer: ParticleSpawner, particle: Particle, out: float) -> Rect2:
	return Rect2(layer.cell_center(particle.cell) - Vector2(particle.dir) * out - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0)


func _turned_away(way: String, count: int) -> TurnResult:
	var dir: Vector2i = WAYS[way]
	var at: Vector2i = Vector2i(2, 2) - dir * 2
	return make_session({
		"grid_size": [5, 5],
		"sources": [source([at.x, at.y], "red", way, [count])],
		"collection_zones": [collector([2, 2], ["blue"])],
	}).resolve_pulse()


func test_the_shared_replay_stops_a_lost_particle_at_its_cross() -> void:
	for way: String in WAYS:
		for count: int in [1, 3]:
			var label: String = "%d going %s" % [count, way]
			var result: TurnResult = _turned_away(way, count)
			var layer: ParticleSpawner = _layer()
			var replay: LogReplay = LogReplay.new(layer, 0.4)
			var crosses: Array[Vector2] = []
			var dir: Vector2 = Vector2(WAYS[way])
			var observer: Vector2 = layer.cell_center(Vector2i(2, 2))
			replay.lost_spot = func(particle: Particle) -> Rect2: return _spot(layer, particle, 40.0)
			replay.on_lost = func(_event: Dictionary, at: Vector2) -> void:
				crosses.append(at)
				assert_eq(replay.lost_box.size, Vector2(HALF, HALF) * 2.0, "%s: and its box" % label)
			replay.play(result)
			var frames: int = 0
			var furthest: float = -INF
			while not replay.is_done() and frames < 900:
				replay.step(STEP)
				frames += 1
				for particle: Particle in layer.all_particles():
					furthest = maxf(furthest, (particle.position - observer).dot(dir) + particle.drawn_radius())
			assert_eq(crosses.size(), count, "%s: all are lost" % label)
			for at: Vector2 in crosses:
				assert_near(at.distance_to(observer - dir * 40.0), 0.0, "%s: on_lost gets the middle of the cross (%s)" % [label, at], 0.01)
			assert_true(furthest > -80.0, "%s: they do come near (%.1f)" % [label, furthest])
			assert_true(furthest <= -40.0 + HALF + 0.5, "%s: no bead goes past its cross (%.1f)" % [label, furthest])
			replay.finish()
			layer.clear(true)
			layer.free()


func test_without_a_spot_a_lost_particle_goes_to_the_middle_as_before() -> void:
	var layer: ParticleSpawner = _layer()
	var replay: LogReplay = LogReplay.new(layer, 0.4)
	var crosses: Array[Vector2] = []
	replay.on_lost = func(_event: Dictionary, at: Vector2) -> void: crosses.append(at)
	replay.play(_turned_away("right", 1))
	var frames: int = 0
	while not replay.is_done() and frames < 900:
		replay.step(STEP)
		frames += 1
	assert_eq(crosses.size(), 1, "it is lost")
	assert_near(crosses[0].distance_to(layer.cell_center(Vector2i(2, 2))), 0.0, "in the middle of the cell", 0.01)
	replay.finish()
	layer.clear(true)
	layer.free()


func test_a_slide_never_goes_backwards() -> void:
	var layer: ParticleSpawner = _layer()
	var particle: Particle = layer.spawn({"id": 1, "pos": Vector2i(1, 2), "type": GameTypes.ParticleType.RED, "density": 1, "dir": Vector2i.RIGHT})
	particle.cell = Vector2i(2, 2)
	particle.move_from = layer.cell_center(Vector2i(1, 2))
	particle.move_to = layer.cell_center(Vector2i(2, 2))
	# The cross stands a whole cell back, behind the bead.
	layer.stop_short([particle] as Array[Particle], func(one: Particle) -> Rect2: return _spot(layer, one, 70.0))
	assert_eq(particle.move_to, particle.move_from, "it waits where it is")
	# A cross beside the lane (it found no place on it): the cell's edge.
	particle.move_to = layer.cell_center(Vector2i(2, 2))
	layer.stop_short([particle] as Array[Particle], func(one: Particle) -> Rect2: return Rect2(layer.cell_center(one.cell) + Vector2(-20.0, 20.0), Vector2(HALF, HALF) * 2.0))
	assert_near((particle.move_to - layer.cell_center(Vector2i(2, 2))).x + particle.drawn_radius(), -CELL * 0.5, "it stops at the edge of the cell", 0.01)
	layer.clear(true)
	layer.free()


## Out through an Emitter at the board's edge, where the cross stands before
## that Emitter: the step into its cell, or into the one before it, already
## ends at the cross.
func test_a_slide_stops_a_step_ahead() -> void:
	var layer: ParticleSpawner = _layer()
	var particle: Particle = layer.spawn({"id": 1, "pos": Vector2i(1, 2), "type": GameTypes.ParticleType.RED, "density": 1, "dir": Vector2i.RIGHT})
	particle.cell = Vector2i(2, 2)
	particle.move_from = layer.cell_center(Vector2i(1, 2))
	var middle: Vector2 = layer.cell_center(Vector2i(2, 2))
	# How far before the middle of the cell its cross stands, how far beside
	# the lane, and where its front then stops: before the cell, in it, not
	# that far anyway, beside the lane.
	for case: Array in [[32.0, 0.0, -32.0 + HALF], [-2.0, 0.0, 2.0 + HALF], [-40.0, 0.0, particle.drawn_radius()], [30.0, 12.0, -30.0 + HALF]]:
		particle.move_to = middle
		layer.stop_short([particle] as Array[Particle], func(one: Particle) -> Rect2: return Rect2(_spot(layer, one, case[0] as float).position + Vector2(0.0, case[1] as float), Vector2(HALF, HALF) * 2.0), true)
		assert_near((particle.move_to - middle).x + particle.drawn_radius(), case[2] as float, "%s: its front" % [case], 0.01)
	layer.clear(true)
	layer.free()
