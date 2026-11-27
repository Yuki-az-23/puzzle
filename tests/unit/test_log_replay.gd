extends "res://tests/test_base.gd"
## LogReplay (src/particles/log_replay.gd, entry-menu plan T4a): the one
## replay loop of the tutorial stage and the title's stage. Checks, on the
## title's own takes (TitleStage.play(), real GameSession turns):
## - a whole self-clocked take plays every event once (spawns, operates,
##   collects; one landing per step, in order), and after finish() no
##   particle is left and nothing of the looks remains (no sign, every look
##   value neutral);
## - finish() mid-take puts every bead back to neutral at once;
## - the beads show the operators' looks while it plays (so "neutral after"
##   means something);
## - step(a); step(b) puts the beads where step(a + b) does;
## - duration_of() and is_done();
## - the tutorial stage drives this loop (it has no slide or landing of its
##   own left), and the loop names nothing outside the particle layer.

const TitleStage := preload("res://src/systems/title_stage.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const LogReplay := preload("res://src/particles/log_replay.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")

const CELL: float = 60.0
const DT: float = 1.0 / 60.0


func _take(direction: int = TitleStage.RIGHT, type: int = GameTypes.ParticleType.RED) -> TitleStage.Take:
	var start: Array = TitleStage.DECK_RIGHT[3] if direction == TitleStage.RIGHT else TitleStage.DECK_LEFT[12]
	var take: TitleStage.Take = TitleStage.play(direction, type, int(start[0]), int(start[1]))
	assert_not_null(take.result, "the take plays: %s" % [take.errors])
	return take


func _spawner() -> ParticleSpawner:
	var layer: ParticleSpawner = ParticleSpawner.new()
	layer.cell_size = CELL
	tree.root.add_child(layer)
	return layer


func _drop(layer: ParticleSpawner) -> void:
	layer.clear(true)
	tree.root.remove_child(layer)
	layer.free()


func _with_motion(body: Callable) -> void:
	var settings: Node = ThemePalette.settings()
	if settings == null:
		body.call()
		return
	var was_contrast: bool = settings.get("high_contrast_mode")
	var was_reduced: bool = settings.get("reduced_motion")
	var was_graphics: String = str(settings.get("graphics"))
	settings.set("high_contrast_mode", false)
	settings.set("reduced_motion", false)
	settings.set("graphics", "full")
	body.call()
	settings.set("high_contrast_mode", was_contrast)
	settings.set("reduced_motion", was_reduced)
	settings.set("graphics", was_graphics)


func _count(result: TurnResult, kind: StringName) -> int:
	return result.events_of(kind).size()


func _all_neutral(layer: ParticleSpawner) -> bool:
	for particle: Particle in layer.all_particles():
		if not particle.look_is_neutral():
			return false
	return true


func test_a_whole_take_plays_every_event_and_leaves_nothing() -> void:
	_with_motion(func() -> void:
		for direction: int in [TitleStage.RIGHT, TitleStage.LEFT]:
			var take: TitleStage.Take = _take(direction)
			var layer: ParticleSpawner = _spawner()
			var replay: LogReplay = LogReplay.new(layer, TitleStage.STEP_SECONDS)
			var seen: Dictionary = {"spawn": 0, "operate": 0, "collect": 0, "lost": 0, "landed": [] as Array[int]}
			replay.on_spawn = func(particle: Particle, _event: Dictionary) -> void:
				assert_not_null(particle, "the spawned particle is handed over")
				seen["spawn"] = int(seen["spawn"]) + 1
			replay.on_operate = func(_event: Dictionary) -> void: seen["operate"] = int(seen["operate"]) + 1
			replay.on_collect = func(_event: Dictionary) -> void: seen["collect"] = int(seen["collect"]) + 1
			replay.on_lost = func(_event: Dictionary, _at: Vector2) -> void: seen["lost"] = int(seen["lost"]) + 1
			replay.on_landed = func(step: int) -> void: (seen["landed"] as Array[int]).append(step)
			var looked: bool = false
			var most: int = 0
			replay.play(take.result)
			var frames: int = 0
			while not replay.is_done() and frames < 4000:
				replay.step(DT)
				layer.call("_process", DT)
				frames += 1
				most = maxi(most, layer.count())
				if not _all_neutral(layer):
					looked = true
			var label: String = "direction %d" % direction
			assert_true(replay.is_done(), "%s: the take ends (%d frames)" % [label, frames])
			assert_eq(int(seen["spawn"]), _count(take.result, &"spawn"), "%s: every spawn once" % label)
			assert_eq(int(seen["operate"]), _count(take.result, &"operate"), "%s: every operate once" % label)
			assert_eq(int(seen["collect"]), _count(take.result, &"collect"), "%s: every collect once" % label)
			assert_eq(int(seen["lost"]), 0, "%s: nothing lost" % label)
			var landed: Array[int] = seen["landed"]
			var expected: Array[int] = []
			for i: int in take.result.steps.size():
				expected.append(i)
			assert_eq(landed, expected, "%s: one landing per step, in order" % label)
			assert_true(most > 0 and most <= TitleStage.MAX_BEADS, "%s: beads on screen (%d)" % [label, most])
			assert_true(looked, "%s: the beads show what the operators do" % label)
			replay.finish()
			assert_eq(layer.count(), 0, "%s: no particle is left" % label)
			assert_true(layer.signs().is_empty(), "%s: no sign is left" % label)
			assert_false(replay.has_plan(), "%s: the looks have ended" % label)
			assert_false(replay.is_running(), "%s: nothing runs" % label)
			_drop(layer)
	)


func test_finish_mid_take_puts_every_bead_back_to_neutral() -> void:
	_with_motion(func() -> void:
		var take: TitleStage.Take = _take()
		var layer: ParticleSpawner = _spawner()
		var replay: LogReplay = LogReplay.new(layer, TitleStage.STEP_SECONDS)
		replay.play(take.result)
		var caught: bool = false
		var frames: int = 0
		while not replay.is_done() and frames < 4000:
			replay.step(DT)
			frames += 1
			if layer.count() > 0 and not _all_neutral(layer):
				caught = true
				break
		assert_true(caught, "a moment with a bead in an operator's look")
		replay.finish()
		assert_true(layer.count() > 0, "the particles stay (the owner clears them)")
		assert_true(_all_neutral(layer), "every look value is neutral at once")
		assert_true(layer.signs().is_empty(), "no sign is drawn")
		# A frame after finish() writes nothing.
		replay.step(DT)
		replay.feed()
		assert_true(_all_neutral(layer), "and stays neutral")
		_drop(layer)
	)


func test_split_steps_put_the_beads_where_one_step_does() -> void:
	var take: TitleStage.Take = _take(TitleStage.LEFT, GameTypes.ParticleType.BLUE)
	for until: float in [0.3, 2.05, 4.4, 6.75]:
		var fine_layer: ParticleSpawner = _spawner()
		var fine: LogReplay = LogReplay.new(fine_layer, TitleStage.STEP_SECONDS)
		fine.play(take.result)
		var t: float = 0.0
		while t + DT < until:
			fine.step(DT)
			t += DT
		fine.step(until - t)
		var whole_layer: ParticleSpawner = _spawner()
		var whole: LogReplay = LogReplay.new(whole_layer, TitleStage.STEP_SECONDS)
		whole.play(take.result)
		whole.step(until)
		assert_eq(whole.current_step(), fine.current_step(), "at %.2f s: the same step" % until)
		assert_near(whole.step_time(), fine.step_time(), "at %.2f s: the same time in it" % until, 0.0005)
		assert_eq(whole_layer.count(), fine_layer.count(), "at %.2f s: the same beads" % until)
		for particle: Particle in fine_layer.all_particles():
			var other: Particle = whole_layer.get_particle(particle.particle_id)
			assert_not_null(other, "at %.2f s: bead %d on both" % [until, particle.particle_id])
			if other != null:
				assert_true(other.position.distance_to(particle.position) < 0.05,
					"at %.2f s: bead %d at %s and %s" % [until, particle.particle_id, other.position, particle.position])
				assert_eq(other.density, particle.density, "at %.2f s: bead %d's density" % [until, particle.particle_id])
		_drop(fine_layer)
		_drop(whole_layer)


func test_duration_and_done() -> void:
	var take: TitleStage.Take = _take()
	var layer: ParticleSpawner = _spawner()
	var replay: LogReplay = LogReplay.new(layer, TitleStage.STEP_SECONDS)
	var steps: int = take.result.steps.size()
	var length: float = replay.duration_of(take.result)
	assert_near(length, (float(steps) + LogReplay.TAIL_STEPS) * TitleStage.STEP_SECONDS, "steps plus the tail")
	assert_near(LogReplay.TAIL_STEPS, OperatorEffectPlan.OUT_STEPS, "the tail is an output's longest window")
	replay.play(take.result)
	assert_true(replay.is_running(), "it runs from play()")
	replay.step(length - 0.01)
	assert_false(replay.is_done(), "not done a little before its length")
	assert_eq(replay.current_step(), steps - 1, "in the tail it stays on the last step")
	replay.step(0.02)
	assert_true(replay.is_done(), "done after its length")
	assert_false(replay.is_running(), "and no longer running")
	assert_eq(replay.duration_of(null), 0.0, "nothing to play lasts nothing")
	replay.play(null)
	assert_true(replay.is_done(), "a missing turn is done at once")
	_drop(layer)


## Risk "three replay copies" (plan T4a): the tutorial stage has no slide,
## landing or restack of its own left; it drives LogReplay, which makes the
## board's ReplayLooks calls. The loop names nothing outside its layer.
func test_the_tutorial_stage_drives_this_loop() -> void:
	var stage_source: String = FileAccess.get_file_as_string("res://src/ui/tutorial_stage.gd")
	var replay_source: String = FileAccess.get_file_as_string("res://src/particles/log_replay.gd")
	assert_true(stage_source.contains("LogReplay.new("), "the stage makes a LogReplay")
	for call: String in ["_replay.begin(", "_replay.start_step(", "_replay.advance_step(", "_replay.begin_tail(", "_replay.advance_tail(", "_replay.feed(", "_replay.finish("]:
		assert_true(stage_source.contains(call), "the stage calls %s" % call)
	for gone: String in ["func _start_step(", "func _land_step(", "func _restack(", "func _show_operate(", "var _looks", "_looks.frame(", "move_from.lerp("]:
		assert_false(stage_source.contains(gone), "the stage has no %s of its own" % gone)
	for call: String in ["_looks.begin(", "_looks.start_step(", "_looks.land_step(", "_looks.frame(", "_looks.finish(", "_looks.light_up("]:
		assert_true(replay_source.contains(call), "the loop calls %s" % call)
	var code: String = ""
	for line: String in replay_source.split("\n"):
		if not line.strip_edges().begins_with("#"):
			code += line + "\n"
	for word: String in ["GameEvents", "SaveManager", "PlayTelemetry", "ActionLog", "Haptics", "AudioManager", "get_tree", "Time.", "randf(", "randi("]:
		assert_false(code.contains(word), "the loop names no %s" % word)
