extends "res://tests/test_base.gd"
## ParticleRings (src/ui/look/particle_rings.gd, spec 15.33): the pure rules
## of the thin rings a lead particle sends out. Checks the periods, that a
## ring is dark at both ends of its turn and on a new bead, that no ring
## rises from dark to its peak in under UiStyle.LIGHT_EASE_MIN (inside a turn
## and at birth), that a ring stays inside its cell bound, the count table
## (level, size, crowd, only the lead), the seed, the slot rule that changes
## a count only where a ring is dark, and that the file stays pure. Then the
## drawing: Particle.ring_quads() and what a Particle node shows.

const ParticleRings := preload("res://src/ui/look/particle_rings.gd")
const Particle := preload("res://src/particles/particle.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BeadTextures := preload("res://src/ui/look/bead_textures.gd")

const STATES: Array[int] = [
	GameTypes.ParticleState.DRIFTING, GameTypes.ParticleState.EXCITED, GameTypes.ParticleState.DENSE,
	GameTypes.ParticleState.REFINED, GameTypes.ParticleState.FRAGMENTED,
]


func test_periods() -> void:
	assert_near(ParticleRings.period(GameTypes.ParticleState.DRIFTING), 3.0)
	assert_near(ParticleRings.period(GameTypes.ParticleState.EXCITED), 1.7)
	assert_near(ParticleRings.period(GameTypes.ParticleState.DENSE), 4.2)
	assert_near(ParticleRings.period(GameTypes.ParticleState.REFINED), 3.0)
	assert_near(ParticleRings.period(GameTypes.ParticleState.FRAGMENTED), 3.0)


func test_alpha_is_zero_at_both_ends_and_at_birth() -> void:
	assert_near(ParticleRings.alpha(0.0, 10.0), 0.0, "dark where a ring starts")
	assert_near(ParticleRings.alpha(1.0, 10.0), 0.0, "dark where it ends")
	for i: int in 21:
		var p: float = float(i) / 20.0
		assert_near(ParticleRings.alpha(p, 0.0), 0.0, "dark on a new bead at p %.2f" % p)
		var a: float = ParticleRings.alpha(p, 10.0)
		assert_true(a >= 0.0 and a <= ParticleRings.PEAK + 0.0001, "0..PEAK at p %.2f" % p)
	assert_true(ParticleRings.alpha(0.3, 10.0) > 0.2, "a ring shows in the middle of its turn")
	assert_near(ParticleRings.alpha(0.3, 0.25), ParticleRings.alpha(0.3, 10.0) * 0.5, "half way in after half the birth time")
	assert_near(ParticleRings.alpha(0.3, ParticleRings.BIRTH_SECONDS), ParticleRings.alpha(0.3, 10.0), "all there after it")


func test_no_ring_rises_faster_than_the_light_rule() -> void:
	assert_true(ParticleRings.BIRTH_SECONDS >= UiStyle.LIGHT_EASE_MIN, "the birth ramp takes the minimum ease")
	for state: int in STATES:
		var rise: float = ParticleRings.rise_seconds(state)
		assert_true(rise >= UiStyle.LIGHT_EASE_MIN, "state %d: dark to peak inside a turn takes %.2f s" % [state, rise])
		# Sampled: from the start of a turn, the peak is not reached before 0.5 s.
		var top: float = 0.0
		for i: int in 1001:
			top = maxf(top, ParticleRings.alpha(float(i) / 1000.0, 10.0))
		var steps: int = 200
		for i: int in steps:
			var t: float = UiStyle.LIGHT_EASE_MIN * float(i) / float(steps)
			assert_true(ParticleRings.alpha(t / ParticleRings.period(state), 10.0) < top, "state %d: below the peak at %.3f s" % [state, t])
	# A new bead: whatever the phase, nothing is at its strength before the birth time.
	for i: int in 50:
		var age: float = UiStyle.LIGHT_EASE_MIN * float(i) / 50.0
		for k: int in 11:
			var p: float = float(k) / 10.0
			assert_true(ParticleRings.alpha(p, age) <= ParticleRings.alpha(p, 10.0) * (age / UiStyle.LIGHT_EASE_MIN) + 0.0001)


func test_ring_stays_inside_the_cell_bound() -> void:
	for cell: float in [18.0, 24.0, 32.0, 64.0, 96.0]:
		for density: int in range(1, GameTypes.MAX_DENSITY + 1):
			var radius: float = Particle.radius_for(density, cell)
			for state: int in STATES:
				for i: int in 11:
					var p: float = float(i) / 10.0
					var spread: float = ParticleRings.scale(p, state, radius, cell)
					assert_true(spread >= ParticleRings.SCALE_START - 0.0001, "a ring starts just outside the bead")
					assert_true(radius * spread <= cell * 0.5 + cell / 3.0 + 0.001,
						"cell %d density %d state %d p %.1f: radius %.1f" % [int(cell), density, state, p, radius * spread])
	assert_near(ParticleRings.scale(0.0, GameTypes.ParticleState.DRIFTING, 10.0, 64.0), 1.18)
	assert_near(ParticleRings.scale(1.0, GameTypes.ParticleState.DRIFTING, 10.0, 64.0), 1.18 + 1.35)
	assert_near(ParticleRings.scale(1.0, GameTypes.ParticleState.DENSE, 10.0, 64.0), 1.18 + 0.75, "a Dense ring stays closer")
	assert_near(ParticleRings.scale(1.0, GameTypes.ParticleState.DRIFTING, 20.0, 40.0), 1.18 + 0.68, "held by the cell")


func test_lag_falls_behind_only_when_moving_or_excited() -> void:
	assert_near(ParticleRings.lag(0.5, GameTypes.ParticleState.DRIFTING, 10.0, 0.0), 0.0, "a bead at rest keeps its rings round it")
	assert_near(ParticleRings.lag(0.5, GameTypes.ParticleState.DRIFTING, 10.0, 1.0), 0.5 * 10.0 * 1.3)
	assert_near(ParticleRings.lag(0.5, GameTypes.ParticleState.EXCITED, 10.0, 1.0), 0.5 * 10.0 * 2.6)
	assert_near(ParticleRings.lag(0.0, GameTypes.ParticleState.EXCITED, 10.0, 1.0), 0.0, "a new ring starts on the bead")


func test_count_table() -> void:
	# Level: 3 at Full, 1 at Light, none otherwise.
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 1, 20.0, true), 3)
	assert_eq(ParticleRings.count_for(LookLevel.LIGHT, 1, 20.0, true), 1)
	assert_eq(ParticleRings.count_for(LookLevel.REDUCED, 1, 20.0, true), 0)
	assert_eq(ParticleRings.count_for(LookLevel.CONTRAST, 1, 20.0, true), 0)
	# Only the lead of a stack.
	for level: StringName in LookLevel.LEVELS:
		assert_eq(ParticleRings.count_for(level, 1, 20.0, false), 0, "%s: a bead behind the lead has none" % level)
	# Size: under 9 px one, under 6 px none.
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 1, 9.0, true), 3)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 1, 8.9, true), 1)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 1, 6.0, true), 1)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 1, 5.9, true), 0)
	assert_eq(ParticleRings.count_for(LookLevel.LIGHT, 1, 5.9, true), 0)
	assert_eq(ParticleRings.ONE_BELOW, Particle.PLAIN_BELOW, "the bead's own sizes")
	assert_eq(ParticleRings.NONE_BELOW, Particle.TINY_BELOW)
	# Crowd: up to 20 three, up to 36 two, more one.
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 20, 20.0, true), 3)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 21, 20.0, true), 2)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 36, 20.0, true), 2)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 37, 20.0, true), 1)
	assert_eq(ParticleRings.count_for(LookLevel.FULL, 60, 20.0, true), 1)
	assert_eq(ParticleRings.count_for(LookLevel.LIGHT, 60, 20.0, true), 1)
	# Never more than the level's own.
	for level: StringName in LookLevel.LEVELS:
		for crowd: int in [1, 25, 40]:
			for radius: float in [4.0, 7.0, 12.0, 30.0]:
				var count: int = ParticleRings.count_for(level, crowd, radius, true)
				assert_true(count >= 0 and count <= LookLevel.rings_per_particle(level))
	assert_eq(ParticleRings.SLOTS, LookLevel.RINGS_FULL, "one slot per ring of the fullest level")


func test_seed_depends_only_on_the_id() -> void:
	var seen: Dictionary[int, bool] = {}
	for id: int in 40:
		var seed_value: float = ParticleRings.seed_of(id)
		assert_true(seed_value >= 0.0 and seed_value < 1.0, "0..1 for id %d" % id)
		assert_near(ParticleRings.seed_of(id), seed_value, "the same every time")
		seen[roundi(seed_value * 1000.0)] = true
	assert_true(seen.size() >= 30, "ids do not share one phase (%d different of 40)" % seen.size())
	var source: String = FileAccess.get_file_as_string("res://src/ui/look/particle_rings.gd")
	for word: String in ["randf", "randi", "Time.", "RandomNumberGenerator", "get_ticks"]:
		assert_false(source.contains(word), "no %s in the rules" % word)


func test_phase_is_the_mock_formula() -> void:
	var seed_value: float = ParticleRings.seed_of(7)
	for state: int in STATES:
		for k: int in ParticleRings.SLOTS:
			var t: float = 12.34
			var want: float = fposmod(t / ParticleRings.period(state) + float(k) / float(ParticleRings.SLOTS) + seed_value, 1.0)
			assert_near(ParticleRings.phase(t / ParticleRings.period(state), k, 7), want)
	var start: float = 1.0 - ParticleRings.seed_of(0)  # where slot 0 of id 0 starts a turn
	assert_true(ParticleRings.wrapped(start - 0.05, start + 0.02, 0, 0), "slot 0 starts again where its phase passes 1")
	assert_true(ParticleRings.phase(start + 0.02, 0, 0) < 0.03 and ParticleRings.phase(start - 0.05, 0, 0) > 0.9)
	assert_false(ParticleRings.wrapped(start + 0.1, start + 0.2, 0, 0))
	assert_false(ParticleRings.wrapped(start - 0.05, start - 0.05, 0, 0), "no time, no wrap")


func test_slots_change_only_where_a_ring_is_dark() -> void:
	# All three on; the count falls to 1: each slot goes dark only at its own wrap.
	var on: Array[bool] = [true, true, true]
	var turn: float = 0.0
	var id: int = 3
	var cuts: int = 0
	for frame: int in 400:
		var before: float = turn
		turn += (1.0 / 60.0) / 3.0
		var was: Array[bool] = on.duplicate()
		on = ParticleRings.settle(on, 1, before, turn, id)
		for k: int in ParticleRings.SLOTS:
			if was[k] != on[k]:
				cuts += 1
				assert_true(ParticleRings.wrapped(before, turn, k, id), "slot %d changes at its wrap" % k)
				assert_true(ParticleRings.alpha(ParticleRings.phase(turn, k, id), 10.0) < 0.05, "and is dark there")
	assert_eq(on, [true, false, false] as Array[bool], "after a turn only the first slot is left")
	assert_eq(cuts, 2)
	# Back up to 3: again each at its wrap.
	for frame: int in 400:
		var before: float = turn
		turn += (1.0 / 60.0) / 3.0
		on = ParticleRings.settle(on, 3, before, turn, id)
	assert_eq(on, [true, true, true] as Array[bool])
	assert_eq(ParticleRings.born(2), [true, true, false] as Array[bool], "a new bead starts with its count (the birth ramp darkens it)")
	assert_eq(ParticleRings.born(0), [false, false, false] as Array[bool])


func test_tint() -> void:
	var red: Color = Color(0.8, 0.2, 0.2)
	assert_eq(ParticleRings.tint(red, GameTypes.ParticleState.DRIFTING), red.lightened(0.32))
	assert_eq(ParticleRings.tint(red, GameTypes.ParticleState.REFINED), Color(0.88, 0.97, 1.0), "Refined rings are pale")


func test_the_rules_are_pure() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/ui/look/particle_rings.gd")
	assert_true(source.begins_with("extends RefCounted"))
	for line: String in source.split("\n"):
		if line.contains("preload(") and line.contains("res://src/systems/"):
			assert_true(line.contains("game_types.gd"), "only game_types.gd from src/systems: " + line)
		assert_false(line.contains("preload(") and line.contains("particle.gd"), "the rules do not know the node")


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

func _ring_quads(look: StringName, on: Array[bool], age: float, state: int = GameTypes.ParticleState.DRIFTING, lag: float = 0.0) -> Particle.Quads:
	var quads: Particle.Quads = Particle.Quads.new()
	Particle.ring_quads(quads, Vector2(100.0, 100.0), 16.0, GameTypes.ParticleType.BLUE, state, 1.0, Vector2.RIGHT,
		look, on, 0.25, 5, age, 64.0, lag)
	return quads


func test_ring_quads_are_light_and_one_each() -> void:
	var all_on: Array[bool] = [true, true, true]
	var quads: Particle.Quads = _ring_quads(LookLevel.FULL, all_on, 10.0)
	assert_eq(quads.count(), 3, "three rings, one quad each")
	assert_eq(quads.count_in(Particle.LAYER_LIGHT), 3, "rings are additive light")
	assert_eq(_ring_quads(LookLevel.FULL, [true, false, false], 10.0).count(), 1)
	assert_eq(_ring_quads(LookLevel.FULL, all_on, 0.0).count(), 0, "a new bead draws none yet (alpha 0)")
	assert_eq(_ring_quads(LookLevel.REDUCED, all_on, 10.0).count(), 0, "no ring under reduced motion")
	assert_eq(_ring_quads(LookLevel.CONTRAST, all_on, 10.0).count(), 0, "none in high contrast")
	assert_eq(_ring_quads(LookLevel.LIGHT, all_on, 10.0).count(), 1, "Light never draws more than its one")
	# Each quad shows the RING tile of the shape, in the ring tint, at the ring's alpha.
	var ring_uv: Rect2 = BeadTextures.tile(&"square", BeadTextures.Part.RING, 64.0)
	for quad: int in quads.count():
		assert_true(ring_uv.grow(0.0001).has_point(quads.uvs[quad * 4]) and ring_uv.grow(0.0001).has_point(quads.uvs[quad * 4 + 2]),
			"the big RING tile of the square")
		var color: Color = quads.colors[quad * 4]
		assert_true(color.a > 0.0 and color.a <= ParticleRings.PEAK + 0.0001)
		var center: Vector2 = (quads.points[quad * 4] + quads.points[quad * 4 + 2]) * 0.5
		assert_near(center.x, 100.0, "a bead at rest keeps its rings round it", 0.01)
		var half: float = (quads.points[quad * 4 + 1].x - quads.points[quad * 4].x) * 0.5
		assert_true(half >= 16.0 * ParticleRings.SCALE_START * BeadTextures.half_side(BeadTextures.Part.RING) - 0.01, "outside the bead")
	# Moving: the rings fall behind (to the left of a bead that travels right).
	var moving: Particle.Quads = _ring_quads(LookLevel.FULL, all_on, 10.0, GameTypes.ParticleState.DRIFTING, 1.0)
	var behind: int = 0
	for quad: int in moving.count():
		var center: Vector2 = (moving.points[quad * 4] + moving.points[quad * 4 + 2]) * 0.5
		assert_true(center.x <= 100.0 + 0.001)
		assert_near(center.y, 100.0, "on the line", 0.01)
		if center.x < 99.0:
			behind += 1
	assert_true(behind >= 2, "the rings of a moving bead fall behind (%d)" % behind)


func test_icons_have_no_rings() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/particles/particle.gd")
	var start: int = source.find("static func draw_icon(")
	var end: int = source.find("\nstatic func ", start + 10)
	assert_true(start > 0 and end > start)
	assert_false(source.substr(start, end - start).contains("ring_quads"), "draw_icon() draws no rings")


func _make_particle(density: int = 5) -> Particle:
	var particle: Particle = Particle.new()
	particle.particle_id = 4
	particle.density = density
	particle.cell_size = 64.0
	return particle


func test_a_particle_counts_its_rings() -> void:
	var settings: Object = Particle.ThemePalette.settings()
	var look: StringName = LookLevel.of_settings(settings)
	var particle: Particle = _make_particle()
	assert_true(particle.ring_lead, "a particle alone is its own lead")
	assert_eq(particle.ring_count(), 0, "nothing before its first frame")
	particle.step_rings(0.0)
	assert_eq(particle.rings_on(), ParticleRings.count_for(look, 1, particle.radius(), true), "born with its count")
	assert_eq(particle.ring_count(), 0, "but dark: a new bead's rings start at 0")
	assert_near(particle.ring_light(), 0.0, "no light at birth")
	for i: int in 60:
		particle.step_rings(1.0 / 60.0)
	assert_near(particle.ring_age(), 1.0, "one second old", 0.001)
	assert_true(particle.ring_count() <= LookLevel.rings_per_particle(look))
	if LookLevel.rings_per_particle(look) > 0:
		assert_true(particle.ring_count() >= 1, "after a second its rings show")
		assert_true(particle.ring_light() > Particle.RING_MIN_ALPHA and particle.ring_light() <= ParticleRings.PEAK)
	# Behind a lead: its rings go out one by one, each at its wrap, never at once.
	particle.ring_lead = false
	var last: int = particle.rings_on()
	for i: int in 400:
		particle.step_rings(1.0 / 60.0)
		assert_true(particle.rings_on() >= last - 1 and particle.rings_on() <= last, "one at a time")
		last = particle.rings_on()
	assert_eq(particle.rings_on(), 0, "a bead behind the lead has none after a turn")
	assert_eq(particle.ring_count(), 0)
	particle.free()


func test_a_small_or_crowded_particle_has_fewer() -> void:
	var look: StringName = LookLevel.of_settings(Particle.ThemePalette.settings())
	var small: Particle = _make_particle(1)
	small.cell_size = 24.0  # radius 4.4 px
	small.step_rings(0.0)
	assert_eq(small.rings_on(), 0, "under 6 px: none")
	small.free()
	var stacked: Particle = _make_particle(1)
	stacked.cell_size = 64.0  # radius 11.6 px
	stacked.scale = Vector2(0.62, 0.62)  # drawn at 7.2 px
	stacked.step_rings(0.0)
	assert_eq(stacked.rings_on(), mini(1, LookLevel.rings_per_particle(look)), "the drawn size counts: under 9 px one")
	stacked.free()
	var crowded: Particle = _make_particle()
	crowded.ring_crowd = 40
	crowded.step_rings(0.0)
	assert_eq(crowded.rings_on(), mini(1, LookLevel.rings_per_particle(look)), "more than 36 on the board: one")
	crowded.free()
