extends "res://tests/test_base.gd"
## Stacks on the board (spec 15.33 "one baseline", plan task T6b): the
## ParticleSpawner places the particles of one cell with StackLine, and the
## board and the tutorial stage both go through it.
## Checks: ParticleSpawner.line_up() gives each particle of a group the
## offset, lead, last, digit and draw order StackLine.slots() names (a short
## line, a string of 12, two axes in a cell); stack_scale()'s table; a
## particle whose digit is hidden writes none, except in the debug
## wireframe; and that game_board.gd and tutorial_stage.gd have no ring fan
## of their own left (no _stack_offset). The board calls line_up() itself;
## the tutorial stage lines its stacks up through its replay loop,
## LogReplay (src/particles/log_replay.gd), which calls line_up().

const StackLine := preload("res://src/particles/stack_line.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")

const CELL: float = 64.0
const HOME: Vector2i = Vector2i(2, 1)


func _layer() -> ParticleSpawner:
	var layer: ParticleSpawner = ParticleSpawner.new()
	layer.cell_size = CELL
	return layer


func _spawn(layer: ParticleSpawner, id: int, dir: Vector2i, density: int = 1, state: int = GameTypes.ParticleState.DRIFTING) -> Particle:
	return layer.spawn({
		"id": id, "type": GameTypes.ParticleType.RED, "density": density, "state": state,
		"pos": HOME, "dir": dir,
	})


func _slots_of(group: Array[Particle], scale: float) -> Array[Dictionary]:
	var dirs: Array[Vector2i] = []
	var densities: Array[int] = []
	for particle: Particle in group:
		dirs.append(particle.dir)
		densities.append(particle.density)
	return StackLine.slots(dirs, densities, CELL, scale)


func _check_group(layer: ParticleSpawner, group: Array[Particle], label: String) -> void:
	var dirs: Array[Vector2i] = []
	var densities: Array[int] = []
	for particle: Particle in group:
		dirs.append(particle.dir)
		densities.append(particle.density)
	var scale: Vector2 = Vector2.ONE * StackLine.fit_scale(dirs, densities, CELL, ParticleSpawner.stack_scale(group.size()).x)
	assert_true(scale.x <= ParticleSpawner.stack_scale(group.size()).x, "%s: never larger than the stack's scale" % label)
	var slots: Array[Dictionary] = _slots_of(group, scale.x)
	for index: int in group.size():
		var particle: Particle = group[index]
		var slot: Dictionary = slots[index]
		var offset: Vector2 = slot["offset"]
		assert_true(particle.stack_offset.is_equal_approx(offset), "%s: offset of %d (%s, wanted %s)" % [label, index, particle.stack_offset, offset])
		assert_eq(particle.scale, scale, "%s: scale of %d" % [label, index])
		assert_eq(particle.ring_lead, slot["lead"], "%s: lead of %d" % [label, index])
		assert_eq(particle.show_droplets, slot["last"], "%s: droplets of %d" % [label, index])
		assert_eq(particle.show_digit, slot["digit"], "%s: digit of %d" % [label, index])
	# The draw order: a higher `order` is a later child.
	for a: int in group.size():
		for b: int in group.size():
			var order_a: int = slots[a]["order"]
			var order_b: int = slots[b]["order"]
			if order_a < order_b:
				assert_true(group[a].get_index() < group[b].get_index(), "%s: %d is drawn before %d" % [label, a, b])
	layer.free()


func test_a_short_line_is_on_the_travel_axis() -> void:
	var layer: ParticleSpawner = _layer()
	var group: Array[Particle] = []
	for id: int in 3:
		group.append(_spawn(layer, id + 1, GameTypes.DIR_DOWN, 2, GameTypes.ParticleState.EXCITED))
	layer.line_up(group)
	for particle: Particle in group:
		assert_near(particle.stack_offset.x, 0.0, "on the vertical line")
		assert_true(particle.show_digit, "up to 4 every digit is drawn")
	assert_true(group[0].stack_offset.y > group[2].stack_offset.y, "the lead is in front")
	_check_group(layer, group, "three going down")


func test_a_string_of_twelve_shows_one_number() -> void:
	var layer: ParticleSpawner = _layer()
	var group: Array[Particle] = []
	for id: int in 12:
		group.append(_spawn(layer, id + 1, GameTypes.DIR_RIGHT, 1))
	layer.line_up(group)
	var digits: int = 0
	var leads: int = 0
	for particle: Particle in group:
		digits += 1 if particle.show_digit else 0
		leads += 1 if particle.ring_lead else 0
		assert_near(particle.stack_offset.y, 0.0, "on the horizontal line")
	assert_eq(digits, 1, "one number for twelve equal particles")
	assert_eq(leads, 1, "one lead")
	assert_true(group[0].show_digit and group[0].ring_lead, "both on the first to arrive")
	assert_eq(group[0].get_index(), layer.get_child_count() - 1, "the lead is drawn last, so it is whole")
	_check_group(layer, group, "twelve going right")


func test_two_axes_keep_two_lines() -> void:
	var layer: ParticleSpawner = _layer()
	var group: Array[Particle] = []
	group.append(_spawn(layer, 1, GameTypes.DIR_RIGHT, 3))
	group.append(_spawn(layer, 2, GameTypes.DIR_UP, 1))
	group.append(_spawn(layer, 3, GameTypes.DIR_RIGHT, 3))
	group.append(_spawn(layer, 4, GameTypes.DIR_UP, 1))
	layer.line_up(group)
	assert_near(group[0].stack_offset.y, 0.0)
	assert_near(group[2].stack_offset.y, 0.0)
	assert_near(group[1].stack_offset.x, 0.0)
	assert_near(group[3].stack_offset.x, 0.0)
	assert_true(group[0].ring_lead and group[1].ring_lead, "each line has its lead")
	assert_false(group[2].ring_lead or group[3].ring_lead)
	_check_group(layer, group, "two axes")


func test_one_particle_is_put_back_to_the_centre() -> void:
	var layer: ParticleSpawner = _layer()
	var particle: Particle = _spawn(layer, 1, GameTypes.DIR_LEFT, 4)
	particle.stack_offset = Vector2(9.0, 9.0)
	particle.scale = Vector2(0.62, 0.62)
	particle.ring_lead = false
	particle.show_droplets = false
	particle.show_digit = false
	var group: Array[Particle] = [particle]
	layer.line_up(group)
	assert_eq(particle.stack_offset, Vector2.ZERO)
	assert_eq(particle.scale, Vector2.ONE)
	assert_true(particle.ring_lead and particle.show_droplets and particle.show_digit, "alone it leads, trails and shows its digit")
	var none: Array[Particle] = []
	layer.line_up(none)
	layer.free()


func test_stack_scale_table() -> void:
	assert_eq(ParticleSpawner.stack_scale(0), Vector2.ONE)
	assert_eq(ParticleSpawner.stack_scale(1), Vector2.ONE)
	assert_eq(ParticleSpawner.stack_scale(2), Vector2(0.9, 0.9))
	assert_eq(ParticleSpawner.stack_scale(3), Vector2(0.78, 0.78))
	assert_eq(ParticleSpawner.stack_scale(4), Vector2(0.78, 0.78))
	assert_eq(ParticleSpawner.stack_scale(5), Vector2(0.62, 0.62))
	assert_eq(ParticleSpawner.stack_scale(12), Vector2(0.62, 0.62))


func test_a_hidden_digit_writes_nothing() -> void:
	var particle: Particle = Particle.new()
	particle.density = 7
	assert_true(particle.show_digit, "a particle shows its digit unless a stack hides it")
	assert_eq(particle.digit_label(), "7")
	particle.show_digit = false
	assert_eq(particle.digit_label(), "", "hidden in a string of beads")
	particle.wireframe = true
	assert_eq(particle.digit_label(), "7", "the debug wireframe always writes it")
	assert_eq(particle.describe().find("7") >= 0, true, "the spoken text keeps the density")
	particle.free()


func test_board_and_tutorial_have_no_fan_of_their_own() -> void:
	# The tutorial stage replays through LogReplay (entry-menu plan T4a),
	# which lines the stacks up for it.
	for path: String in ["res://src/main/game_board.gd", "res://src/ui/tutorial_stage.gd", "res://src/particles/log_replay.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		assert_false(source.is_empty(), "%s can be read" % path)
		assert_eq(source.find("_stack_offset("), -1, "%s has no ring fan" % path)
		assert_eq(source.find("func _stack_scale("), -1, "%s has no scale table of its own" % path)
		if not path.ends_with("tutorial_stage.gd"):
			assert_true(source.find(".line_up(") >= 0, "%s lines its stacks up with the ParticleSpawner" % path)
	# The still picture's beads stand where TutorialPicture puts them (audit
	# design 2026-12-22, section C), which asks StackLine.
	var stage: String = FileAccess.get_file_as_string("res://src/ui/tutorial_stage.gd")
	assert_true(stage.find("TutorialPicture.plan(") >= 0, "the tutorial's still picture is TutorialPicture's")
	var picture: String = FileAccess.get_file_as_string("res://src/ui/tutorial_picture.gd")
	assert_true(picture.find("StackLine.slots(") >= 0, "the tutorial's still picture uses StackLine too")
	assert_eq(picture.find("_stack_offset("), -1, "and has no ring fan of its own")
