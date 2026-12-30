extends "res://tests/test_base.gd"
## Board visuals that are pure: particle glow and weight (Particle), the
## glass bead (spec 15.33: bead_detail() sizes, bead_quads() per state and
## look level, droplets, no core outside high contrast; the settings
## preview draws it through Particle.draw_icon() at a size that shows
## everything), the
## halo rules (no glow under reduced motion or in high contrast, the Dense
## ring instead), the cell role descriptions (GridCell, spec 14.1) and the
## operators as glass pills that light up (OperatorView: the light rises
## and falls, a placed operator fades in, no aura in high contrast or under
## reduced motion, the pill's shape at small sizes, a fade never cuts) and
## the glass cells (GridCell: the Observer's light eases and jumps under
## reduced motion, collected() never flashes, no flash() at all, halos off
## in high contrast, reduced motion and wireframe, the Emitter's breath, the
## rounded glass square, refused() shows a rose-red edge on it; first world
## Parts D and E: the board's Observer forecast, its ghost count and arc
## held as a light, a calm spill in light.solus per look level, the ready
## triangle from HudIcons and the breath at Full and Light only), and
## the softened effects (Dark Stage Task 7: every effect's light eases in
## over LIGHT_EASE_MIN on real seconds, the board has no shake), and the
## board's stage (EntropyBackdrop, look port T3: the pills it keeps, bottom
## row first and at most 8, the violet glow off, the grain that steps 14
## times a second at Full and stands still under reduced motion, the eased
## high-contrast ground) and its film layer (FilmLayer: eased out over 0.8 s),
## and what operators show on the bead (spec 15.33, particles plan T8a): the
## particle's look values (neutral by default, drawing only; the bead in the
## glass never wider than the pill; the state's mark eases in) and their
## driver ReplayLooks, stepped by hand over hand-written logs (neutral
## before In, after Out and after finish(); a chained window ends on the
## next landing; a merge counts through real partial sums; a split fans out
## and is back on the line; the spawner's signs).

const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const Names := preload("res://src/systems/names.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const GameBoard := preload("res://src/main/game_board.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const FilmLayer := preload("res://src/ui/look/film_layer.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const BeadTextures := preload("res://src/ui/look/bead_textures.gd")
const AccessibilitySettings := preload("res://src/ui/accessibility_settings.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const ReplayLooks := preload("res://src/particles/replay_looks.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")

const SETTINGS_PATH: String = "user://test_board_visuals_settings.cfg"


# ----------------------------------------------------------------------------
# Particle: density glow and weight
# ----------------------------------------------------------------------------

func test_glow_grows_with_density() -> void:
	assert_near(Particle.glow_alpha(1, DRIFTING), 0.0, "no halo at density 1")
	var last: float = -1.0
	for density: int in range(1, GameTypes.MAX_DENSITY + 1):
		var alpha: float = Particle.glow_alpha(density, DRIFTING)
		assert_true(alpha > last, "density %d glows more than %d" % [density, density - 1])
		last = alpha
	assert_near(Particle.glow_alpha(9, DRIFTING), Particle.DENSITY_GLOW_MAX)
	assert_near(Particle.glow_alpha(40, DRIFTING), Particle.DENSITY_GLOW_MAX, "clamped to density 9")


func test_dense_glows_brighter_than_drifting() -> void:
	for density: int in [1, 5, 9]:
		assert_true(Particle.glow_alpha(density, DENSE) > Particle.glow_alpha(density, DRIFTING), "density %d" % density)
	assert_true(Particle.glow_alpha(1, DENSE) >= Particle.DENSE_GLOW_BASE, "Dense always glows")
	assert_true(Particle.glow_alpha(9, DENSE) > Particle.glow_alpha(2, DENSE), "a denser Dense particle glows more")
	assert_true(Particle.glow_alpha(9, DENSE) < 1.0)


func test_no_halo_under_reduced_motion_or_high_contrast() -> void:
	for state: int in [DRIFTING, DENSE]:
		for density: int in [0, 1, 5, 9]:
			assert_near(Particle.halo_alpha(density, state, true, false), 0.0, "reduced motion: no glow (state %d, density %d)" % [state, density])
			assert_near(Particle.halo_alpha(density, state, false, true), 0.0, "high contrast: no glow (state %d, density %d)" % [state, density])
	assert_near(Particle.halo_alpha(7, DRIFTING, false, false), Particle.glow_alpha(7, DRIFTING), "normal look: the density halo")
	assert_near(Particle.halo_alpha(0, DRIFTING, false, false), 0.0, "an icon has no density halo")
	assert_near(Particle.halo_alpha(0, DENSE, false, false), Particle.glow_alpha(5, DENSE), "a Dense icon glows as at density 5")


func test_dense_reads_without_glow() -> void:
	assert_true(Particle.dense_ring(DENSE, true, false), "reduced motion: Dense gets its ring")
	assert_true(Particle.dense_ring(DENSE, false, true), "high contrast: Dense gets its ring")
	assert_false(Particle.dense_ring(DENSE, false, false), "normal look: the halo is the cue")
	assert_false(Particle.dense_ring(DRIFTING, true, true), "only Dense has a ring")


func test_travel_ease_endpoints() -> void:
	for state: int in [DRIFTING, GameTypes.ParticleState.EXCITED, DENSE, GameTypes.ParticleState.REFINED]:
		for density: int in [1, 5, 9]:
			assert_near(Particle.travel_ease(0.0, state, density), 0.0, "state %d density %d starts at 0" % [state, density])
			assert_near(Particle.travel_ease(1.0, state, density), 1.0, "state %d density %d ends at 1" % [state, density])
			assert_near(Particle.travel_ease(-1.0, state, density), 0.0, "clamped below")
			assert_near(Particle.travel_ease(2.0, state, density), 1.0, "clamped above")


func test_dense_moves_heavier() -> void:
	var drifting: float = Particle.travel_ease(0.4, DRIFTING, 5)
	var dense: float = Particle.travel_ease(0.4, DENSE, 5)
	assert_true(dense < drifting, "a Dense particle lags behind (%.3f < %.3f)" % [dense, drifting])
	assert_true(Particle.travel_ease(0.4, DENSE, 9) < Particle.travel_ease(0.4, DENSE, 2), "denser is heavier")
	var previous: float = 0.0
	for i: int in range(1, 21):
		var at: float = Particle.travel_ease(float(i) / 20.0, DENSE, 9)
		assert_true(at >= previous, "never moves backwards")
		previous = at


func test_pulse_scale() -> void:
	assert_near(Particle.pulse_scale(GameTypes.ParticleState.REFINED, 5, 1.3), 1.0, "Refined holds still")
	var deepest_dense: float = 0.0
	var deepest_drift: float = 0.0
	for i: int in 200:
		var phase: float = float(i) * 0.05
		deepest_dense = maxf(deepest_dense, absf(Particle.pulse_scale(DENSE, 5, phase) - 1.0))
		deepest_drift = maxf(deepest_drift, absf(Particle.pulse_scale(DRIFTING, 5, phase) - 1.0))
	assert_true(deepest_dense > deepest_drift, "Dense breathes deeper")
	assert_true(deepest_dense < 0.1, "but stays subtle")


func test_particle_has_no_crystal_of_its_own() -> void:
	# The Prism's split is a fan (spec 15.33): a particle is never hidden and
	# never wears crystal facets. The perfect wave's are CrystalField's.
	var particle: Particle = Particle.new()
	for gone: StringName in [&"crystallize", &"is_crystallized", &"reveal_delay"]:
		assert_false(particle.has_method(gone), "Particle.%s() is gone" % gone)
	particle.free()
	var board_script: Script = GameBoard
	var constants: Dictionary = board_script.get_script_constant_map()
	for gone: String in ["FRAGMENT_CRYSTAL_SECONDS", "FRAGMENT_FORM_SECONDS", "FRAGMENT_FORM_PART", "FRAGMENT_SHATTER_SECONDS"]:
		assert_false(gone in constants, "GameBoard.%s is gone" % gone)
	var spawner_script: Script = ParticleSpawner
	assert_false("EFFECT_FRAGMENT" in spawner_script.get_script_constant_map(), "no crystal-then-shards effect")
	assert_false("FRAGMENT_CRYSTAL_PART" in spawner_script.get_script_constant_map())


# ----------------------------------------------------------------------------
# ParticleSpawner: the operators' light, what is left behind
# ----------------------------------------------------------------------------

func test_nothing_crystallizes_over_an_observer() -> void:
	# Phone audit 2026-12-22, F7: a crystal grew over the Observer's number.
	# The perfect wave's light lies under the pieces (CrystalField).
	var spawner_script: Script = ParticleSpawner
	assert_false("EFFECT_CRYSTAL" in spawner_script.get_script_constant_map(), "no crystal in the particle layer")


const OPERATOR_EFFECTS: Array[StringName] = [
	ParticleSpawner.EFFECT_GATHER, ParticleSpawner.EFFECT_SHED, ParticleSpawner.EFFECT_ECHO, ParticleSpawner.EFFECT_SPLIT,
]


func test_operator_effects_live_one_and_a_half_seconds_on_the_envelope() -> void:
	assert_near(ParticleSpawner.OPERATOR_EFFECT_SECONDS, 1.5, "rise 0.5 s to the landing, hold 0.5 s, fall 0.5 s")
	var step: float = 1.0 / 60.0
	var limit: float = step / UiStyle.LIGHT_EASE_MIN + 0.001
	for kind: StringName in OPERATOR_EFFECTS:
		var spawner: ParticleSpawner = ParticleSpawner.new()
		tree.root.add_child(spawner)
		spawner.time_scale = 8.0
		spawner.add_operator_effect(kind, Vector2(32, 32), Color.WHITE, "3:1", {}, StageLight.RISE_SECONDS, 0.35)
		var effect: Dictionary = spawner.effects_of(kind)[0]
		assert_near(float(effect["dur"]), 1.5, "%s lives 1.5 s" % kind)
		var acts: Array = effect["acts"]
		assert_eq(acts.size(), 1, "%s: one act" % kind)
		assert_eq(acts[0]["key"], "3:1")
		assert_near(float(acts[0]["u"]), -StageLight.RISE_SECONDS / 0.35, "%s: the landing is 0.5 s away, in steps" % kind)
		assert_near(ParticleSpawner.act_alpha(acts[0]), 0.0, "%s: its shape starts dark" % kind)
		var last: float = 0.0
		var worst_rise: float = 0.0
		var worst_fall: float = 0.0
		var at_landing: float = -1.0
		var at_one: float = -1.0
		var dark_at: float = -1.0
		for i: int in 120:
			spawner._process(step)
			var alpha: float = _only_effect_alpha(spawner)
			var shape: float = 0.0
			if spawner.effect_count() > 0:
				var now: Array = spawner.effects_of(kind)[0]["acts"]
				shape = ParticleSpawner.act_alpha(now[0]) if not now.is_empty() else 0.0
			assert_near(shape, alpha, "%s: its shape is lit as its halo is (frame %d)" % [kind, i], 0.001)
			worst_rise = maxf(worst_rise, alpha - last)
			worst_fall = maxf(worst_fall, last - alpha)
			last = alpha
			if i == 29:
				at_landing = alpha
			if i == 59:
				at_one = alpha
			if alpha <= 0.0 and dark_at < 0.0:
				dark_at = float(i + 1) * step
		assert_true(worst_rise <= limit and worst_fall <= limit, "%s: never faster than LIGHT_EASE_MIN (%.4f up, %.4f down)" % [kind, worst_rise, worst_fall])
		assert_near(at_landing, 1.0, "%s peaks on the landing, 0.5 s after the hit" % kind, 0.02)
		assert_near(at_one, 1.0, "%s still holds at 1.0 s (a 1.0 s life would be dark)" % kind, 0.02)
		assert_true(dark_at >= 1.5 - 0.001, "%s goes dark at 1.5 s (%.3f), at any replay speed" % [kind, dark_at])
		assert_eq(spawner.effect_count(), 0, "%s has ended" % kind)
		spawner.free()


func test_operator_effect_hit_again_is_one_effect_with_an_act_per_hit() -> void:
	var step: float = 1.0 / 60.0
	for kind: StringName in OPERATOR_EFFECTS:
		var spawner: ParticleSpawner = ParticleSpawner.new()
		tree.root.add_child(spawner)
		spawner.add_operator_effect(kind, Vector2(32, 32), Color.WHITE, "1:0", {}, 0.5, 0.35)
		var last: float = 0.0
		var worst_dip: float = 0.0
		for i: int in 21:
			spawner._process(step)
			last = _only_effect_alpha(spawner)
		var first_age: float = float(spawner.effects_of(kind)[0]["acts"][0]["age"])
		spawner.add_operator_effect(kind, Vector2(32, 32), Color.WHITE, "2:0", {}, 0.5, 0.35)
		spawner.add_operator_effect(kind, Vector2(32, 32), Color.WHITE, "2:0", {}, 0.5, 0.35)
		assert_eq(spawner.effects_of(kind).size(), 1, "%s: one effect on one spot" % kind)
		var acts: Array = spawner.effects_of(kind)[0]["acts"]
		assert_eq(acts.size(), 2, "%s: each act has its own shape, a key only once" % kind)
		assert_near(float(acts[0]["age"]), first_age, "%s: the first act's shape is not started over" % kind)
		assert_near(float(acts[1]["age"]), 0.0, "%s: the second starts dark" % kind)
		assert_eq(spawner.act_keys(), ["1:0", "2:0"] as Array[String])
		for i: int in 60:
			spawner._process(step)
			var alpha: float = _only_effect_alpha(spawner)
			worst_dip = maxf(worst_dip, last - alpha)
			last = alpha
		assert_near(worst_dip, 0.0, "%s: a new hit never dips the light" % kind)
		# More hits than ACTS_MAX: the light rises on, no further shape is added.
		for i: int in ParticleSpawner.ACTS_MAX + 2:
			spawner.add_operator_effect(kind, Vector2(32, 32), Color.WHITE, "9:%d" % i, {}, 0.5, 0.35)
		acts = spawner.effects_of(kind)[0]["acts"]
		assert_eq(acts.size(), ParticleSpawner.ACTS_MAX, "%s: at most %d shapes on one spot" % [kind, ParticleSpawner.ACTS_MAX])
		spawner.add_operator_effect(kind, Vector2(96, 32), Color.WHITE, "1:1", {}, 0.5, 0.35)
		assert_eq(spawner.effects_of(kind).size(), 2, "%s: another spot gets its own" % kind)
		spawner.free()


func test_operator_effect_progress_runs_in_steps_and_can_be_set() -> void:
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	spawner.add_operator_effect(ParticleSpawner.EFFECT_SPLIT, Vector2(32, 32), Color.WHITE, "1:0", {}, 0.5, 0.25)
	for i: int in 30:
		spawner._process(1.0 / 60.0)
	var act: Dictionary = spawner.effects_of(ParticleSpawner.EFFECT_SPLIT)[0]["acts"][0]
	assert_near(float(act["u"]), 0.0, "after the lead the landing is now (u in steps since the landing)", 0.001)
	spawner.set_act_progress("1:0", 0.75)
	spawner.set_act_progress("7:7", 0.2)
	act = spawner.effects_of(ParticleSpawner.EFFECT_SPLIT)[0]["acts"][0]
	assert_near(float(act["u"]), 0.75, "the replay's driver sets the exact place")
	spawner._process(0.125)
	act = spawner.effects_of(ParticleSpawner.EFFECT_SPLIT)[0]["acts"][0]
	assert_near(float(act["u"]), 0.75, "the frame it was told its place, it keeps it")
	spawner._process(0.125)
	act = spawner.effects_of(ParticleSpawner.EFFECT_SPLIT)[0]["acts"][0]
	assert_near(float(act["u"]), 1.25, "and it runs on from there, a step every 0.25 s")
	spawner.free()


func test_operator_effects_wait_behind_the_dozen() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", false)
	node.set(&"reduced_motion", false)
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	for i: int in ParticleSpawner.MAX_LIT_EFFECTS:
		spawner.add_effect(ParticleSpawner.EFFECT_COLLECT, Vector2(32.0 * i, 32.0), Color.WHITE)
	for index: int in OPERATOR_EFFECTS.size():
		spawner.add_operator_effect(OPERATOR_EFFECTS[index], Vector2(32.0 * index, 96.0), Color.WHITE, "1:%d" % index, {}, 0.5, 0.35)
	assert_eq(spawner.waiting_count(), OPERATOR_EFFECTS.size(), "over the dozen a piece's light waits")
	assert_true(spawner.dropped_effects().is_empty(), "none is left out")
	for i: int in 30:
		spawner._process(1.0 / 60.0)
	for kind: StringName in OPERATOR_EFFECTS:
		var waiting: Dictionary = spawner.effects_of(kind)[0]
		assert_true(bool(waiting["waiting"]) and is_zero_approx(ParticleSpawner.effect_alpha(waiting)), "%s waits dark" % kind)
		assert_near(float(waiting["acts"][0]["age"]), 0.0, "%s: and its shape waits with it" % kind)
	for i: int in 45:
		spawner._process(1.0 / 60.0)
	for kind: StringName in OPERATOR_EFFECTS:
		var playing: Dictionary = spawner.effects_of(kind)[0]
		assert_true(not bool(playing["waiting"]) and ParticleSpawner.effect_alpha(playing) > 0.0, "%s plays once the dozen has ended" % kind)
	spawner.drop_waiting()
	assert_eq(spawner.effect_count(), OPERATOR_EFFECTS.size())
	spawner.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)


func _ghost(at: Vector2) -> Dictionary:
	return {"kind": ParticleSpawner.REMAINS_GHOST, "pos": at, "drift": Vector2(20.0, 0.0), "type": 1, "radius": 12.0}


func test_remains_are_added_never_restarted() -> void:
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	assert_true(spawner.add_remains("1:0:5", _ghost(Vector2(32, 32))))
	assert_near(ParticleSpawner.remains_alpha(spawner.remains()[0]), Particle.GLASS_ALPHA, "it starts at the alpha the bead had in the glass")
	for i: int in 24:
		spawner._process(1.0 / 60.0)
	assert_near(float(spawner.remains()[0]["age"]), 0.4, "on real seconds")
	assert_near(ParticleSpawner.remains_alpha(spawner.remains()[0]), Particle.GLASS_ALPHA * 0.5, "half gone at half of FALL_SECONDS")
	assert_false(spawner.add_remains("1:0:5", _ghost(Vector2(32, 32))), "the same act's remains are not added twice")
	assert_true(spawner.add_remains("2:0:6", _ghost(Vector2(32, 32))), "a second hit on the same spot adds its own")
	assert_eq(spawner.remains_count(), 2)
	assert_near(float(spawner.remains()[0]["age"]), 0.4, "and restarts none")
	assert_near(float(spawner.remains()[1]["age"]), 0.0)
	assert_true(spawner.add_remains("2:0:7", {"kind": ParticleSpawner.REMAINS_SKIN, "pos": Vector2(32, 32), "drift": Vector2(-10.0, 0.0), "type": 2, "radius": 12.0}))
	assert_eq(spawner.effect_count(), 0, "remains are not effects: the dozen and effects_of() do not count them")
	spawner.time_scale = 64.0
	for i: int in 23:
		spawner._process(1.0 / 60.0)
	assert_eq(spawner.remains_count(), 3, "0.78 s: all still there, whatever the replay speed")
	for i: int in 3:
		spawner._process(1.0 / 60.0)
	assert_eq(spawner.remains_count(), 2, "the first is gone after FALL_SECONDS (%.1f s)" % StageLight.FALL_SECONDS)
	for entry: Dictionary in spawner.remains():
		assert_true(ParticleSpawner.remains_alpha(entry) < Particle.GLASS_ALPHA and ParticleSpawner.remains_alpha(entry) > 0.0)
	spawner.clear(true)
	assert_eq(spawner.remains_count(), 0, "a skip clears them with the effects")
	spawner.free()


func test_at_most_eight_remains() -> void:
	assert_eq(ParticleSpawner.REMAINS_MAX, 8)
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	for i: int in ParticleSpawner.REMAINS_MAX:
		assert_true(spawner.add_remains("1:0:%d" % i, _ghost(Vector2(32.0 * i, 32.0))))
	assert_false(spawner.add_remains("1:0:99", _ghost(Vector2(0.0, 96.0))), "a ninth is not drawn")
	assert_eq(spawner.remains_count(), ParticleSpawner.REMAINS_MAX)
	spawner.set_cell_size(spawner.cell_size * 2.0)
	var grown: Dictionary = spawner.remains()[1]
	assert_true((grown["pos"] as Vector2).is_equal_approx(Vector2(64.0, 64.0)) and is_equal_approx(float(grown["radius"]), 24.0) and (grown["drift"] as Vector2).is_equal_approx(Vector2(40.0, 0.0)), "they follow a resize")
	for i: int in 50:
		spawner._process(1.0 / 60.0)
	assert_eq(spawner.remains_count(), 0)
	assert_true(spawner.add_remains("2:0:1", _ghost(Vector2(32, 32))), "room again once they have gone")
	spawner.free()


# ----------------------------------------------------------------------------
# GridCell: the debug wireframe's labels (spec 15.27: Emitter, Observer)
# ----------------------------------------------------------------------------

func test_wireframe_labels_use_the_new_letters() -> void:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(0, 0))
	cell.set_source(0, GameTypes.ParticleType.GREEN, GameTypes.DIR_RIGHT, 1)
	assert_eq(cell.wireframe_text(), "ER%s" % GameTypes.dir_arrow(GameTypes.DIR_RIGHT), "an Emitter of Resonance facing right")
	cell.configure(Vector2i(1, 0))
	var accepts: Array[int] = [GameTypes.ParticleType.RED]
	cell.set_collector(0, accepts, 4)
	cell.set_delivered(1)
	assert_eq(cell.wireframe_text(), "O 1/4", "an Observer with 1 of 4")
	cell.free()


func test_index_tags_name_the_pieces() -> void:
	# Spec 15.27: the drawn tags are the pieces' English initials in every
	# language, from Names, never a catalog key.
	assert_eq(Names.emitter_tag(0), "E1")
	assert_eq(Names.observer_tag(1), "O2")
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(0, 0))
	cell.set_source(0, GameTypes.ParticleType.RED, GameTypes.DIR_RIGHT, 1)
	assert_eq(cell.index_tag(), Names.emitter_tag(0), "an Emitter cell draws E1")
	cell.configure(Vector2i(1, 0))
	var accepts: Array[int] = [GameTypes.ParticleType.RED]
	cell.set_collector(1, accepts, 4)
	assert_eq(cell.index_tag(), "O2", "an Observer cell draws O2")
	cell.configure(Vector2i(2, 0))
	assert_eq(cell.index_tag(), "", "an empty cell has no tag")
	cell.free()


# ----------------------------------------------------------------------------
# GridCell: role descriptions (spec 14.1)
# ----------------------------------------------------------------------------

## A board with a single wave (levels 1 to 10): the Emitter says how many it
## emits and names no wave (waves are taught on level 11).
func test_an_emitter_names_no_wave_on_a_board_that_has_one() -> void:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(0, 0))
	cell.only_wave = true
	cell.set_source(0, GameTypes.ParticleType.RED, GameTypes.DIR_DOWN, 1)
	cell.set_next_count(2)
	assert_eq(cell.describe_kind(), "Amplitude Emitter facing down, emits 2")
	assert_eq(cell.describe_role(), "Particles pass over it. No piece can be placed here.")
	cell.set_source(0, GameTypes.ParticleType.RED, GameTypes.DIR_DOWN, 3)
	assert_eq(cell.describe_kind(), "Amplitude Emitter facing down, each particle worth 3, emits 2")
	# Once the pulse has played (0.43.1): what it is, not "nothing next wave".
	cell.set_next_count(-1)
	assert_eq(cell.describe_kind(), "Amplitude Emitter facing down, each particle worth 3")
	cell.set_source(0, GameTypes.ParticleType.RED, GameTypes.DIR_DOWN, 1)
	cell.set_next_count(-1)
	assert_eq(cell.describe_kind(), "Amplitude Emitter facing down")
	cell.free()


func test_cell_roles() -> void:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(2, 3))
	assert_eq(cell.describe_role(), "", "an empty cell: the board writes the instructions")

	cell.set_wall()
	assert_true(cell.describe_role().contains("lost"), "a wall says what it does")

	# The name comes first wherever the role is said (WHAT A CELL SAYS in
	# GameBoard): what it has is not said twice, and a silent Emitter is not
	# said to emit "when you pulse".
	cell.configure(Vector2i(0, 0))
	cell.set_source(0, GameTypes.ParticleType.BLUE, GameTypes.DIR_DOWN, 3)
	for count: int in [2, 0]:
		cell.set_next_count(count)
		assert_eq(cell.describe_role(), "Particles pass over it. No piece can be placed here.", "%d next wave" % count)
	cell.set_next_count(2)
	assert_eq(cell.describe_kind(), "Frequency Emitter facing down, each particle worth 3, emits 2 next wave", "the name says the rest")

	cell.configure(Vector2i(1, 1))
	var accepts: Array[int] = [GameTypes.ParticleType.RED]
	cell.set_collector(0, accepts, 7)
	cell.set_delivered(3)
	var collector_text: String = cell.describe_role()
	assert_true(collector_text.begins_with("Needs 7 in total: "), "what it takes is in its name: " + collector_text)
	assert_true(collector_text.contains("3 delivered, 4 to go"), collector_text)
	assert_true(collector_text.contains("another type is lost"), collector_text)
	cell.set_delivered(7)
	assert_true(cell.describe_role().contains("Done: 7 of 7"), cell.describe_role())
	cell.set_delivered(9)
	assert_true(cell.describe_role().contains("9 of 7: 2 more than it asks"), cell.describe_role())
	assert_false(cell.describe_role().contains("Done"), "too many is not done")
	cell.set_delivered(8)
	assert_true(cell.describe_role().contains("8 of 7: one more than it asks"), cell.describe_role())
	var any: Array[int] = [0, 1, 2, 3]
	cell.set_collector(1, any, 2)
	assert_false(cell.describe_role().contains("another type"), "any type: nothing is rejected")
	assert_true(cell.describe_kind().begins_with("Observer for any type"), "its name says so: " + cell.describe_kind())
	cell.free()


# ----------------------------------------------------------------------------
# OperatorView: glass pills that light up (Dark Stage)
# ----------------------------------------------------------------------------

func _operator_view() -> OperatorView:
	var view: OperatorView = OperatorView.new()
	view.configure(ADDER, RIGHT, Vector2i(1, 1))
	view.size = Vector2(64.0, 64.0)
	tree.root.add_child(view)
	return view


## The SettingsManager that ThemePalette reads (the autoload when it is in
## the tree, else a scratch one on a scratch file), and whether it was added
## here. Values are changed in memory only.
func _theme_settings() -> Array:
	var node: Node = tree.root.get_node_or_null(^"SettingsManager")
	if node != null:
		return [node, false]
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = SETTINGS_PATH
	settings.load_from_disk()
	settings.name = "SettingsManager"
	tree.root.add_child(settings)
	return [settings, true]


func _drop_theme_settings(entry: Array, contrast: bool, reduced: bool) -> void:
	var node: Node = entry[0]
	node.set(&"high_contrast_mode", contrast)
	node.set(&"reduced_motion", reduced)
	if entry[1]:
		tree.root.remove_child(node)
		node.free()
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(SETTINGS_PATH)


func test_light_up_rises_and_falls() -> void:
	var view: OperatorView = _operator_view()
	assert_near(view.light_level(), 0.0, "unlit at rest")
	view.light_up()
	view._process(0.5)
	assert_near(view.light_level(), 1.0, "full after RISE_SECONDS", 0.01)
	view._process(0.8)
	assert_eq(view.light_level(), 0.0, "dark again after FALL_SECONDS")
	assert_false(view.is_processing(), "stops processing once dark")
	view.free()


func test_appear_fades_in_without_scaling() -> void:
	var view: OperatorView = _operator_view()
	view.appear()
	assert_near(view.modulate.a, 0.0, "starts invisible")
	view._process(0.25)
	assert_near(view.modulate.a, 0.5, "half way after half of LIGHT_EASE_MIN", 0.05)
	assert_eq(view.scale, Vector2.ONE, "no grow-in")
	view._process(UiStyle.LIGHT_EASE_MIN)
	assert_near(view.modulate.a, 1.0, "fully shown")
	assert_eq(view.scale, Vector2.ONE)
	view.free()


func test_appear_fades_in_under_reduced_motion_too() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	settings.set(&"reduced_motion", true)
	var view: OperatorView = _operator_view()
	view.appear()
	view._process(0.25)
	assert_near(view.modulate.a, 0.5, "an alpha fade, not a cut", 0.05)
	assert_eq(view.scale, Vector2.ONE)
	view.free()
	_drop_theme_settings(entry, contrast, reduced)


func test_aura_is_a_child_behind_the_pill() -> void:
	var view: OperatorView = _operator_view()
	var aura: Node2D = view.get_node_or_null(^"Aura") as Node2D
	assert_not_null(aura, "an Aura child")
	if aura != null:
		assert_true(aura.material == OperatorView.LightTextures.additive_material(), "additive")
		assert_true(aura.show_behind_parent, "drawn behind the pill")
		assert_false(aura.visible, "hidden while unlit")
	assert_false(view.aura_visible())
	view.free()


func test_no_aura_in_high_contrast_or_reduced_motion() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var aura: Node2D = null
	for mode: Array in [[false, false], [true, false], [false, true]]:
		settings.set(&"high_contrast_mode", mode[0])
		settings.set(&"reduced_motion", mode[1])
		var view: OperatorView = _operator_view()
		aura = view.get_node_or_null(^"Aura") as Node2D
		view.light_up()
		view._process(0.3)
		assert_true(view.light_level() > 0.0, "lit in mode %s" % [mode])
		var shown: bool = not mode[0] and not mode[1]
		assert_eq(view.aura_visible(), shown, "aura in mode %s" % [mode])
		if aura != null:
			assert_eq(aura.visible, shown, "Aura node in mode %s" % [mode])
		view.free()
	# A setting that flips mid-light hides the aura on the next frame; the
	# light keeps its level.
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	var flipped: OperatorView = _operator_view()
	aura = flipped.get_node_or_null(^"Aura") as Node2D
	flipped.light_up()
	flipped._process(0.2)
	assert_true(flipped.aura_visible())
	settings.set(&"reduced_motion", true)
	var before: float = flipped.light_level()
	flipped._process(1.0 / 60.0)
	assert_false(flipped.aura_visible(), "hidden on the next frame")
	if aura != null:
		assert_false(aura.visible, "Aura node hidden on the next frame")
	assert_true(flipped.light_level() > before, "the light still rises")
	flipped.free()
	# Debug wireframe: no glow, so no aura either.
	settings.set(&"reduced_motion", false)
	var wire: OperatorView = _operator_view()
	aura = wire.get_node_or_null(^"Aura") as Node2D
	wire.wireframe = true
	wire.light_up()
	wire._process(0.3)
	assert_true(wire.light_level() > 0.0, "wireframe: still lit")
	assert_false(wire.aura_visible(), "wireframe: no aura")
	if aura != null:
		assert_false(aura.visible, "wireframe: Aura node hidden")
	wire.free()
	_drop_theme_settings(entry, contrast, reduced)


func test_draw_operator_at_small_sizes_and_unlit_defaults() -> void:
	# The drawing itself runs in test_board_smoke (draw calls need a frame);
	# here the pill's shape is checked at every size the board can reach.
	var dirs: Array[Vector2i] = [Vector2i.ZERO, UP, RIGHT, DOWN, LEFT]
	for side: float in [64.0, 24.0, 16.0, 10.0]:
		var rect: Rect2 = Rect2(Vector2(3.0, 5.0), Vector2(side, side))
		for dir: Vector2i in dirs:
			var points: PackedVector2Array = OperatorView.pill_points(rect, dir)
			assert_true(points.size() >= 8, "%s px %s: a capsule outline" % [side, dir])
			assert_false(Geometry2D.triangulate_polygon(points).is_empty(), "%s px %s: a fillable polygon" % [side, dir])
			var bounds: Rect2 = Rect2(points[0], Vector2.ZERO)
			for point: Vector2 in points:
				bounds = bounds.expand(point)
			var along: Vector2 = Vector2(dir) if dir != Vector2i.ZERO else Vector2(0.0, 1.0)
			var length: float = absf(bounds.size.dot(along.abs()))
			var width: float = absf(bounds.size.dot(Vector2(along.y, along.x).abs()))
			assert_near(length, side * OperatorView.PILL_LENGTH, "%s px %s: long axis follows the facing" % [side, dir], 0.05 * side)
			assert_near(width, side * OperatorView.PILL_WIDTH, "%s px %s: width" % [side, dir], 0.05 * side)
			assert_true(rect.grow(0.5).encloses(bounds), "%s px %s: inside the cell" % [side, dir])
		assert_true(OperatorView.edge_width(side, true) >= 3.0 and OperatorView.edge_width(side, true) >= side * 0.07 - 0.01, "%s px: the selection outline is at least 3 px and 7 %%" % side)
		assert_true(OperatorView.edge_width(side, true) >= OperatorView.edge_width(side, false) + 1.0, "%s px: selected is clearly wider than unselected" % side)
		assert_true(OperatorView.edge_width(side, false) >= 1.0, "%s px: an edge of at least 1 px" % side)


func test_fade_light_never_cuts() -> void:
	var view: OperatorView = _operator_view()
	view.light_up()
	view._process(0.3)
	var before: float = view.light_level()
	view.fade_light()
	view._process(1.0 / 60.0)
	assert_true(view.light_level() > 0.0, "still lit one frame after the fade starts")
	assert_true(view.light_level() < before, "and lower than before")
	view._process(OperatorView.StageLight.FALL_SECONDS)
	assert_eq(view.light_level(), 0.0, "dark after the whole fall")
	view.free()


## The operator's aura shader quad (look port T4): it is a child of the
## Aura node, which turns with the pill to the facing, and its floor depth
## is the distance to the board floor in units of the pill's long half,
## measured along the world's down in the turned quad.
func test_aura_turns_with_pill() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var graphics: StringName = settings.get(&"graphics")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	settings.set(&"graphics", LookLevel.FULL)
	var angles: Dictionary = {UP: 0.0, RIGHT: PI * 0.5, DOWN: PI, LEFT: -PI * 0.5}
	for dir: Vector2i in [UP, RIGHT, DOWN, LEFT]:
		var view: OperatorView = OperatorView.new()
		view.configure(ADDER, dir, Vector2i(1, 1))
		view.size = Vector2(64.0, 64.0)
		tree.root.add_child(view)
		view.floor_below = 100.0
		view.light_up()
		view._process(0.3)
		var want: float = angles[dir]
		assert_near(angle_difference(OperatorView.facing_angle(dir), want), 0.0, "%s: the facing angle" % dir)
		assert_near(angle_difference(view.aura_rotation(), want), 0.0, "%s: the aura turns with the pill" % dir)
		var aura: Node2D = view.get_node_or_null(^"Aura") as Node2D
		var pill: Node2D = view.get_node_or_null(^"Pill") as Node2D
		assert_not_null(pill, "%s: a Pill child" % dir)
		if aura != null and pill != null:
			assert_near(angle_difference(aura.rotation, pill.rotation), 0.0, "%s: Aura and Pill turn alike" % dir)
			assert_true(aura.position.is_equal_approx(view.size * 0.5), "%s: the aura is centred on the cell" % dir)
		var quad: Node2D = view.aura_quad()
		assert_not_null(quad, "%s: an aura quad at Full" % dir)
		if quad != null:
			assert_true(quad.get_parent() == aura, "%s: the quad turns with the Aura node" % dir)
			assert_true(quad.visible, "%s: the quad shows while lit" % dir)
			assert_true(quad.position.is_zero_approx(), "%s: the quad is centred on the pill" % dir)
		if pill != null:
			assert_true(pill.position.is_equal_approx(view.size * 0.5), "%s: the pill is centred on the cell" % dir)
		var long_half: float = 64.0 * OperatorView.PILL_LENGTH * 0.5
		assert_near(view.aura_floor_depth(), 100.0 / long_half, "%s: floor depth in pill units" % dir, 0.001)
		# The world's down, seen from the turned quad (its p has y up).
		var down: Vector2 = OperatorView.pill_down(dir)
		var world: Vector2 = Vector2(down.x, -down.y).rotated(want)
		assert_true(world.is_equal_approx(Vector2(0.0, 1.0)), "%s: pill_down is the world's down (%s)" % [dir, world])
		# The shader's depth (aura_quad.gdshaderinc: dot(p, down_dir) -
		# floor_dep, p in pill units with y up in the turned quad) is 0 on
		# the board's floor and -1 one long half above it, for any point
		# along the floor, whichever way the pill faces; the turned pill's
		# real lowest point (long half standing, half width lying) is above
		# the floor, so its own light is never past the fade.
		for x: float in [-40.0, 0.0, 40.0]:
			for above: float in [0.0, long_half]:
				var world_at: Vector2 = Vector2(x, view.floor_below - above)
				var local: Vector2 = world_at.rotated(-view.aura_rotation())
				var p: Vector2 = Vector2(local.x, -local.y) / long_half
				var dep: float = p.dot(OperatorView.pill_down(dir)) - view.aura_floor_depth()
				assert_near(dep, -above / long_half, "%s: the depth at (%.0f, %.0f) follows the world's floor" % [dir, x, world_at.y], 0.001)
		var lying: bool = dir == LEFT or dir == RIGHT
		var lowest: float = OperatorView.pill_box(Rect2(Vector2.ZERO, view.size), dir).end.y - 32.0
		assert_near(lowest, long_half * (OperatorView.PILL_RATIO if lying else 1.0), "%s: the turned pill's real extent below its centre" % dir, 0.001)
		assert_true(lowest < view.floor_below, "%s: the turned pill stands above the floor" % dir)
		view.free()
	settings.set(&"graphics", graphics)
	_drop_theme_settings(entry, contrast, reduced)


## The aura shader's `act` is the page's ease of the StageLight level: it
## rises over the light's 0.5 s and falls over its 0.8 s, never 0 -> 1 or
## 1 -> 0 faster; the quad's instance value is the same number.
func test_aura_level_follows_stage_light() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var graphics: StringName = settings.get(&"graphics")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	settings.set(&"graphics", LookLevel.FULL)
	var view: OperatorView = _operator_view()
	view.light_up()
	var step: float = 1.0 / 60.0
	var elapsed: float = 0.0
	var last: float = 0.0
	var full_at: float = -1.0
	while elapsed < StageLight.RISE_SECONDS - step * 0.5:
		view._process(step)
		elapsed += step
		var act: float = view.aura_act()
		assert_near(act, OperatorView.PillColors.page_ease(view.light_level()), "act is the eased light at %.3f s" % elapsed, 0.0001)
		assert_true(act >= last - 0.0001, "act never falls while rising (%.3f s)" % elapsed)
		if act >= 0.999 and full_at < 0.0:
			full_at = elapsed
		last = act
	assert_true(full_at >= StageLight.RISE_SECONDS - step * 0.5, "full no sooner than 0.5 s (%.3f)" % full_at)
	var quad: Node2D = view.aura_quad()
	if quad != null:
		assert_near(float(quad.get_instance_shader_parameter(&"act")), view.aura_act(), "the quad's instance act", 0.0001)
	# The fall: from the peak, never dark sooner than FALL_SECONDS.
	var peak_at: float = elapsed
	var dark_at: float = -1.0
	while elapsed < peak_at + StageLight.FALL_SECONDS + 0.1:
		view._process(step)
		elapsed += step
		if view.aura_act() <= 0.0 and dark_at < 0.0:
			dark_at = elapsed - peak_at
	assert_true(dark_at >= StageLight.FALL_SECONDS - step * 0.5, "dark no sooner than 0.8 s after the peak (%.3f)" % dark_at)
	view.free()
	settings.set(&"graphics", graphics)
	_drop_theme_settings(entry, contrast, reduced)


## The Light picture costs a pixel loop to make, so a view asks for it only
## once its Light gate opens: a lit operator at Full has none, one at Light
## has its type's picture.
func test_aura_texture_is_asked_for_only_at_light() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var graphics: StringName = settings.get(&"graphics")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	settings.set(&"graphics", LookLevel.FULL)
	var full: OperatorView = _operator_view()
	full.light_up()
	full._process(0.3)
	assert_true(full.aura_visible(), "Full: lit")
	assert_null(full.aura_texture(), "Full: no Light picture asked for")
	full.free()
	settings.set(&"graphics", LookLevel.LIGHT)
	var light: OperatorView = _operator_view()
	assert_null(light.aura_texture(), "Light, dark: not yet")
	light.light_up()
	light._process(0.3)
	assert_true(light.aura_texture() == OperatorView.LightTextures.aura(light.op_type), "Light: its type's picture")
	light.free()
	settings.set(&"graphics", graphics)
	_drop_theme_settings(entry, contrast, reduced)


## At the Light level the aura is the LightTextures picture (no shader is
## loaded for it), and a change of level while lit eases the one out and
## the other in, never a cut.
func test_light_level_keeps_texture_aura() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var graphics: StringName = settings.get(&"graphics")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	settings.set(&"graphics", LookLevel.LIGHT)
	var view: OperatorView = _operator_view()
	view.light_up()
	view._process(0.3)
	var aura: Node2D = view.get_node_or_null(^"Aura") as Node2D
	assert_true(view.aura_visible(), "Light: an aura")
	assert_true(aura != null and aura.visible, "Light: the Aura node shows")
	assert_true(view.aura_texture_alpha() > 0.0, "Light: the texture aura is drawn")
	var quad: Node2D = view.aura_quad()
	assert_true(quad == null or not quad.visible, "Light: no aura shader quad")
	# Light -> Full while lit: the texture falls, the shader rises.
	var texture_before: float = view.aura_texture_alpha()
	settings.set(&"graphics", LookLevel.FULL)
	view._process(1.0 / 60.0)
	assert_true(view.aura_texture_alpha() > 0.0, "the texture is not cut")
	assert_true(view.aura_act() > 0.0 and view.aura_act() < OperatorView.PillColors.page_ease(view.light_level()) * 0.2,
		"the shader rises from 0 (%.3f)" % view.aura_act())
	assert_true(view.aura_texture_alpha() < texture_before + 0.2, "the texture does not jump")
	view.free()
	# A dark operator takes the new level at once.
	settings.set(&"graphics", LookLevel.LIGHT)
	var fresh: OperatorView = _operator_view()
	fresh.light_up()
	fresh._process(0.1)
	assert_true(fresh.aura_texture_alpha() > 0.0 and fresh.aura_act() == 0.0, "a light that starts at Light is the texture only")
	fresh.free()
	settings.set(&"graphics", graphics)
	_drop_theme_settings(entry, contrast, reduced)


## The glass cell and the Barrier take the sample board's values (look port
## T4): white 5 % / 7 % / 12 %, ink 10 % / 30 % / 40 %; high contrast
## #26262b with white edges, a #7a7a80 Barrier (3:1 against the cell), the Observer's fill #ffe14d.
func test_cell_glass_tokens() -> void:
	var ink: Color = Color("#f1f3f1")
	var normal: Dictionary = {
		&"cell.glass": Color(1, 1, 1, 0.05), &"cell.edge": Color(1, 1, 1, 0.07), &"cell.top": Color(1, 1, 1, 0.12),
		&"wall.fill": Color(ink, 0.1), &"wall.hatch": Color(ink, 0.3), &"wall.edge": Color(ink, 0.4),
		&"collector.ring": Color(UiStyle.color_for(&"light.solus", false, &"off"), 0.45),
		&"collector.fill": UiStyle.color_for(&"light.solus", false, &"off"),
	}
	var contrast: Dictionary = {
		&"cell.glass": Color("#26262b"), &"cell.edge": Color.WHITE,
		&"wall.fill": Color("#7a7a80"), &"wall.hatch": Color.WHITE, &"wall.edge": Color.WHITE,
		&"collector.ring": Color.WHITE, &"collector.fill": Color("#ffe14d"),
	}
	for token: StringName in normal:
		assert_true(UiStyle.color_for(token, false, &"off").is_equal_approx(normal[token]), "%s: %s" % [token, UiStyle.color_for(token, false, &"off")])
	for token: StringName in contrast:
		assert_true(UiStyle.color_for(token, true, &"off").is_equal_approx(contrast[token]), "%s in high contrast: %s" % [token, UiStyle.color_for(token, true, &"off")])
	assert_eq(UiStyle.color_for(&"cell.top", true, &"off").a, 0.0, "no top light in high contrast")
	var roomy: Dictionary = ObserverRing.shape(96.0)
	assert_true((roomy[&"half"] as float) - (roomy[&"stroke"] as float) > (roomy[&"inner"] as float), "the track outside the inner ring")
	assert_true((roomy[&"half"] as float) <= 96.0 * (0.5 - GridCell.GLASS_INSET + 0.005), "the fill arc stays on the glass")


## An Observer's ring never crosses what it holds (look port T4 review,
## phone audit F2): at every drawn size, in both contrast modes, with 1-3
## accepted types or "ANY", any count and 0-3 waiting marks, the icons and
## the count's glyph box lie in the ring's clear region (ObserverRing,
## test_cell_labels), the count is never under 12 px and keeps its normal
## size on a roomy cell, and each mark lies outside what the Observer holds,
## inside the window the ring and the arc leave round the bottom, and on its
## cell with its bezel; the beads sit in the glass's bottom edge and never
## overlap each other.
func test_observer_rings_clear_the_text_icons_and_marks() -> void:
	for hc: bool in [false, true]:
		for extent: float in [28.0, 44.0, 48.0, 64.0, 96.0, 140.0]:
			for accepts: int in [0, 1, 2, 3]:
				for text: String in ["0/4", "0/15", "15/15", "18/18"]:
					for marks: int in ([0, 1, 2, 3] if extent >= GridCell.MARKS_MIN_EXTENT else [0]):
						var layout: Dictionary = GridCell.observer_layout(extent, accepts, marks, text, "ANY" if accepts == 0 else "", hc)
						var what: String = "%dpx hc=%s accepts=%d %s marks=%d" % [extent, hc, accepts, text, marks]
						assert_true((layout[&"count_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the count is at least 12 px" % what)
						assert_ne(layout[&"form"], GridCell.FORM_PLATE, "%s: no plate over the ring" % what)
						var ring: Dictionary = layout[&"ring"] as Dictionary
						var held: Array[Rect2] = []
						var count_size: int = layout[&"count_size"] as int
						for line: Dictionary in layout[&"lines"] as Array[Dictionary]:
							held.append(_digit_box(line[&"text"] as String, count_size, line[&"at"] as Vector2))
						for box: Rect2 in held:
							assert_true(ObserverRing.clears(ring, box), "%s: the count %s is inside the ring" % [what, box])
						var icon: float = layout[&"icon_radius"] as float
						for at: Vector2 in layout[&"icons"] as Array[Vector2]:
							assert_true(ObserverRing.clears_disc(ring, at, icon), "%s: an icon is inside the ring" % what)
							held.append(Rect2(at - Vector2(icon, icon), Vector2(icon, icon) * 2.0))
						var radius: float = layout[&"mark_radius"]
						var gap: float = layout[&"gap"]
						for at: Vector2 in layout[&"marks"] as Array[Vector2]:
							var outer: float = radius + GridCell.MARK_RIM_PX
							for box: Rect2 in held:
								var near: Vector2 = Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
								assert_true(near.distance_to(at) >= outer - 0.01, "%s: a mark clears the count and icons (%.1f)" % [what, near.distance_to(at)])
							var bezel: float = outer + (layout[&"bezel_width"] as float) * 0.5
							assert_true(at.length() + bezel <= extent * 0.5, "%s: a mark and its bezel stay on its cell" % what)
							assert_eq(layout[&"bezel_width"], 2.0 if hc else 1.0, "%s: the bezel is as wide as the glass outline" % what)
							var off: float = absf(wrapf(at.angle() - PI * 0.5, -PI, PI))
							assert_true(off + outer / at.length() <= gap + 0.0001, "%s: a mark lies in the rings' window" % what)
						# The beads sit in the glass's bottom edge: the outline
						# runs into each bezel (so the bezel carries it round).
						var marks_at: Array[Vector2] = layout[&"marks"] as Array[Vector2]
						if not marks_at.is_empty():
							var glass_edge: float = extent * (0.5 - GridCell.GLASS_INSET)
							var middle: Vector2 = marks_at[marks_at.size() / 2]
							assert_true(middle.y + radius + GridCell.MARK_RIM_PX > glass_edge, "%s: the middle bead's bezel crosses the glass edge" % what)
						for k: int in range(1, marks_at.size()):
							var apart: float = marks_at[k].distance_to(marks_at[k - 1])
							var needed: float = 2.0 * (radius + GridCell.MARK_RIM_PX) + (layout[&"bezel_width"] as float)
							assert_true(apart >= needed - 0.01, "%s: neighbouring beads and their bezels stay apart (%.1f apart, %.1f needed)" % [what, apart, needed])
		var roomy: Dictionary = GridCell.observer_layout(96.0, 1, 0, "0/15", "", hc)
		assert_eq(roomy[&"count_size"], ThemePalette.fitted_font_size(96.0, 0.22, 0.28), "a roomy cell keeps the count's size (hc=%s)" % hc)
	# The window: every ring piece stays out of it, the rest is drawn.
	var gap: float = 0.4
	var pieces: Array[Vector2] = GridCell.arc_pieces(-PI * 0.5, -PI * 0.5 + TAU, PI * 0.5, gap)
	var drawn: float = 0.0
	for piece: Vector2 in pieces:
		drawn += piece.y - piece.x
		for k: int in 11:
			var angle: float = lerpf(piece.x, piece.y, float(k) / 10.0)
			assert_true(absf(wrapf(angle - PI * 0.5, -PI, PI)) >= gap - 0.0001, "a ring piece at %.3f is outside the window" % angle)
	assert_near(drawn, TAU - 2.0 * gap, "the whole ring but the window", 0.0001)
	assert_eq(GridCell.arc_pieces(-PI * 0.5, 0.0, PI * 0.5, gap).size(), 1, "a fill short of the window is one piece")
	assert_eq(GridCell.arc_pieces(-PI * 0.5, 0.0, PI * 0.5, 0.0).size(), 1, "no window, one piece")


# ----------------------------------------------------------------------------
# GridCell: glass cells, Observers that keep light (Dark Stage)
# ----------------------------------------------------------------------------

## The glyph box of `text` at `px` centred on `at`.
func _digit_box(text: String, px: int, at: Vector2) -> Rect2:
	var half: Vector2 = Vector2(ThemePalette.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, float(px) * GridCell.GLYPH_HALF_EM * 2.0) * 0.5
	return Rect2(at - half, half * 2.0)


func _observer_cell(required_density: int) -> GridCell:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(2, 2))
	var accepts: Array[int] = [GameTypes.ParticleType.RED]
	cell.set_collector(0, accepts, required_density)
	cell.size = Vector2(64.0, 64.0)
	tree.root.add_child(cell)
	return cell


func test_only_an_exact_observer_gets_the_full_halo() -> void:
	var cell: GridCell = _observer_cell(4)
	cell.set_delivered(4)
	cell._process(2.0)
	assert_eq(cell._glow_level, 1.0, "exactly 4 of 4: the full halo")
	cell.set_delivered(5)
	cell._process(2.0)
	assert_near(cell.observer_light(), 1.0, "too many keeps the ring full")
	assert_eq(cell._glow_level, 0.0, "but the halo goes: calm, not done")
	cell.free()


func test_observer_light_eases_and_jumps_under_reduced_motion() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	var cell: GridCell = _observer_cell(4)
	assert_near(cell.observer_light(), 0.0, "an empty Observer is dark")
	cell.set_delivered(2)
	assert_near(cell.observer_light(), 0.0, "no jump on delivery")
	cell._process(0.1)
	var early: float = cell.observer_light()
	assert_true(early > 0.0 and early < 0.5, "rising after 0.1 s (%.3f)" % early)
	assert_true(early <= 0.1 / UiStyle.LIGHT_EASE_MIN + 0.0001, "no faster than 1 / LIGHT_EASE_MIN per second")
	cell._process(0.15)
	var fill: float = cell.observer_light()
	assert_true(fill > early and fill <= 0.5 + 0.0001, "between 0 and 0.5 after 0.25 s (%.3f)" % fill)
	cell._process(1.0)
	assert_near(cell.observer_light(), 0.5, "settles at 2 of 4")
	# It falls the same way (a rewind), never cut.
	cell.set_delivered(0)
	cell._process(0.1)
	assert_true(cell.observer_light() > 0.0 and cell.observer_light() < 0.5, "falls gently")
	cell.free()

	settings.set(&"reduced_motion", true)
	var still: GridCell = _observer_cell(4)
	still.set_delivered(2)
	assert_near(still.observer_light(), 0.5, "reduced motion: the fill is there at once")
	still._process(0.016)
	assert_near(still.observer_light(), 0.5, "and stays")
	still.free()
	_drop_theme_settings(entry, contrast, reduced)


## Spec 15.29: a waiting mark raises the need; the ring then eases down to
## the new share, never drops in one frame, and the count reads the need.
## The marks are shapes, kept in high contrast and under reduced motion.
func test_observer_need_eases_the_ring_and_keeps_marks() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	var cell: GridCell = _observer_cell(4)
	cell.set_delivered(2)
	cell._process(2.0)
	assert_near(cell.observer_light(), 0.5, "2 of 4")
	assert_eq(cell.waiting_marks(), 0)
	cell.set_need(6, 2)
	assert_eq(cell.waiting_marks(), 2)
	assert_eq(cell.need, 6)
	assert_near(cell.observer_light(), 0.5, "no drop on the frame the need rises")
	cell._process(0.1)
	var step: float = 0.5 - cell.observer_light()
	assert_true(step > 0.0 and step <= 0.1 / UiStyle.LIGHT_EASE_MIN + 0.0001, "eases down (%.3f)" % step)
	cell._process(2.0)
	assert_near(cell.observer_light(), 2.0 / 6.0, "settles at 2 of 6")
	assert_true(cell.describe_kind().contains("2 of 6"), "the description counts against the need (%s)" % cell.describe_kind())
	assert_true(cell.describe_role().contains("has waited 2 waves"), "and says how long it waited (%s)" % cell.describe_role())
	assert_true(cell.wireframe_text().ends_with("2/6"), cell.wireframe_text())
	cell.set_need(6, 5)
	assert_eq(cell.waiting_marks(), GameTypes.WAITING_CAP, "never more than the cap")
	settings.set(&"high_contrast_mode", true)
	settings.set(&"reduced_motion", true)
	assert_true(cell.marks_shown(), "high contrast and reduced motion keep the marks")
	cell.size = Vector2(30.0, 30.0)
	assert_false(cell.marks_shown(), "a small cell leaves them to the HUD")
	cell.free()
	_drop_theme_settings(entry, contrast, reduced)


func test_collected_only_nudges_the_fill() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	settings.set(&"reduced_motion", false)
	var cell: GridCell = _observer_cell(2)
	cell.collected()
	cell.set_delivered(1)
	assert_near(cell.observer_light(), 0.0, "collected() does not light the ring at once")
	cell._process(0.2)
	assert_true(cell.observer_light() > 0.0, "the ring rises")
	cell.free()
	_drop_theme_settings(entry, contrast, reduced)


## The forecast's ops (GridCell.forecast_ops()) of `part`.
func _ops_of(cell: GridCell, part: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for op: Dictionary in cell.forecast_ops():
		if op[&"part"] == part:
			out.append(op)
	return out


## Sets high contrast and reduced motion on the SettingsManager of `entry`.
func _look(entry: Array, contrast: bool, reduced: bool) -> void:
	var settings: Node = entry[0]
	settings.set(&"high_contrast_mode", contrast)
	settings.set(&"reduced_motion", reduced)


## FORECAST (first world, Part D; phone audit F1): a planned Observer's
## count shows what it will hold after the pulse, at once, as strong as a
## count of now; the ghost arc is a held light that rises over 0.5 s and
## falls over 0.8 s, and jumps under reduced motion. Off on a cell that does
## not show forecasts (the tutorial's and the title's).
func test_forecast_ghost_eases_as_a_light() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	_look(entry, false, false)
	var quiet: GridCell = _observer_cell(4)
	quiet.set_forecast(3, 4, GameTypes.ZONE_SHORT)
	assert_eq(quiet.shown_count_text(), "0/4", "a cell that shows no forecast keeps its count")
	assert_true(quiet.forecast_ops().is_empty(), "and adds nothing")
	quiet.free()
	var cell: GridCell = _observer_cell(4)
	cell.forecast_shown = true
	cell.set_delivered(1)
	cell._process(2.0)
	cell.set_forecast(3, 4, GameTypes.ZONE_SHORT)
	assert_true(cell.forecast_differs(), "3 of 4 after the pulse, 1 now")
	assert_eq(cell.shown_count_text(), "3/4", "the count changes at once")
	assert_eq(cell.count_token(), &"text.primary", "as strong as a count of now")
	assert_near(cell.ghost_level(), 0.0, "the ghost arc does not jump on")
	cell._process(0.25)
	assert_near(cell.ghost_level(), 0.5, "half lit after 0.25 s", 0.01)
	cell._process(0.25)
	assert_near(cell.ghost_level(), 1.0, "lit after 0.5 s", 0.01)
	var arcs: Array[Dictionary] = _ops_of(cell, &"ghost")
	assert_false(arcs.is_empty(), "the ghost arc is drawn")
	for op: Dictionary in arcs:
		assert_true((op[&"from"] as float) >= -PI * 0.5 + TAU * 0.25 - 0.01, "it starts where the fill is now (%.3f)" % op[&"from"])
		assert_true((op[&"to"] as float) <= -PI * 0.5 + TAU * 0.75 + 0.01, "and ends at 3 of 4 (%.3f)" % op[&"to"])
		assert_eq(op[&"token"], &"collector.fill", "in the fill's own colour")
	cell.set_forecast(1, 4, GameTypes.ZONE_SHORT)
	assert_false(cell.forecast_differs(), "nothing more arrives: no forecast to show")
	assert_eq(cell.shown_count_text(), "1/4", "the count is now's at once")
	assert_eq(cell.count_token(), &"text.primary")
	cell._process(0.4)
	assert_near(cell.ghost_level(), 0.5, "the ghost falls over 0.8 s", 0.01)
	cell.set_forecast(3, 4, GameTypes.ZONE_SHORT)
	cell._process(1.0)
	cell.set_forecast(-1, 0, &"")
	assert_eq(cell.shown_count_text(), "1/4", "cleared")
	cell._process(2.0)
	assert_near(cell.ghost_level(), 0.0, "and gone")
	cell.free()
	_look(entry, false, true)
	var still: GridCell = _observer_cell(4)
	still.forecast_shown = true
	still.set_forecast(2, 4, GameTypes.ZONE_SHORT)
	assert_near(still.ghost_level(), 1.0, "reduced motion: the ghost is there at once")
	still.set_forecast(-1, 0, &"")
	assert_near(still.ghost_level(), 0.0, "and gone at once")
	still.free()
	_drop_theme_settings(entry, contrast, reduced)


## FORECAST (first world, Part D; phone audit F1): too many is calm. An over
## forecast's count is light.solus and nothing the forecast draws is
## status.good or a red token; the spill sits in the ring's own light
## (collector.fill: light.solus, yellow in high contrast) clear outside
## the ring (test_observer_states: on a small cell the ring draws in for it),
## on the cell, as a glow at Full and Light, plain under reduced motion and an
## outline in high contrast, with an exclamation mark in the types' place.
## Exact now still gets the good colour (it is not a forecast).
func test_over_forecast_is_calm() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var never: Array[StringName] = [&"status.good", &"board.refused", &"status.danger", &"status.warn", &"stage.chaos"]
	for mode: Array in [[false, false, &"glow"], [false, true, &"plain"], [true, false, &"outline"], [true, true, &"outline"]]:
		_look(entry, mode[0], mode[1])
		var cell: GridCell = _observer_cell(4)
		cell.forecast_shown = true
		cell.set_forecast(5, 4, GameTypes.ZONE_OVER)
		cell._process(2.0)
		var what: String = "hc=%s reduced=%s" % [mode[0], mode[1]]
		assert_eq(cell.shown_count_text(), "5/4", what)
		assert_eq(cell.count_token(), &"light.solus", "%s: the over count is the spill's, not good" % what)
		var spills: Array[Dictionary] = _ops_of(cell, &"spill")
		assert_false(spills.is_empty(), "%s: the spill is drawn" % what)
		assert_eq(cell.spill_style(), mode[2], "%s: the spill's style" % what)
		var half: float = ObserverRing.shape(64.0, mode[0])[&"half"] as float
		for op: Dictionary in spills:
			assert_eq(op[&"token"], &"collector.fill", "%s: the spill is the ring's light" % what)
			if op[&"op"] != &"arc":
				continue
			var inner_edge: float = half - (op[&"inset"] as float) - (op[&"width"] as float) * 0.5
			var outer_edge: float = half - (op[&"inset"] as float) + (op[&"width"] as float) * 0.5
			assert_true(inner_edge >= half + 1.49, "%s: a gap outside the ring (%.2f, %.2f)" % [what, inner_edge, half])
			assert_true(outer_edge <= 32.0 + 0.01, "%s: on the cell (%.2f)" % [what, outer_edge])
		if mode[2] == &"outline":
			assert_true(spills.size() >= 2, "%s: an outline is two edges" % what)
		elif mode[2] == &"plain":
			assert_eq(spills.size(), 1, "%s: plain is one arc, no glow" % what)
		else:
			assert_true(spills.size() > 1, "%s: the glow adds softer arcs" % what)
		assert_eq(_ops_of(cell, &"over").size(), 1, "%s: and its exclamation mark" % what)
		for op: Dictionary in cell.forecast_ops():
			assert_false(op[&"token"] in never, "%s: the forecast never draws %s" % [what, op[&"token"]])
		cell.free()
	_look(entry, false, false)
	var exact: GridCell = _observer_cell(4)
	exact.forecast_shown = true
	exact.set_delivered(4)
	exact.set_forecast(4, 4, GameTypes.ZONE_EXACT)
	assert_false(exact.forecast_differs(), "exact now, nothing more")
	assert_eq(exact.count_token(), &"status.good", "exact now keeps the good colour")
	assert_true(_ops_of(exact, &"spill").is_empty() and _ops_of(exact, &"over").is_empty(), "and spills nothing")
	exact.free()
	_drop_theme_settings(entry, contrast, reduced)


## READY (first world, Part E): a ready Observer draws HudIcons' play
## strokes where its type icons were, in light.solus, in every mode (the
## meaning is the shape); it comes and goes over the light's ease, at once
## under reduced motion. Not ready: no triangle.
func test_ready_cell_draws_the_triangle() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	for mode: Array in [[false, false], [false, true], [true, false]]:
		_look(entry, mode[0], mode[1])
		var what: String = "hc=%s reduced=%s" % [mode[0], mode[1]]
		var cell: GridCell = _observer_cell(4)
		cell.forecast_shown = true
		cell.set_forecast(4, 4, GameTypes.ZONE_EXACT)
		assert_true(_ops_of(cell, &"play").is_empty(), "%s: not ready, no triangle" % what)
		cell.set_ready(true)
		assert_true(cell.is_ready(), what)
		cell._process(0.6)
		var plays: Array[Dictionary] = _ops_of(cell, &"play")
		assert_eq(plays.size(), 1, "%s: one triangle" % what)
		if plays.size() == 1:
			var op: Dictionary = plays[0]
			var rect: Rect2 = op[&"rect"] as Rect2
			assert_eq(op[&"id"], &"play", "%s: the play icon" % what)
			assert_eq(op[&"token"], &"light.solus", "%s: in light.solus" % what)
			assert_near(op[&"alpha"] as float, 1.0, "%s: whole" % what)
			var strokes: Array[PackedVector2Array] = HudIcons.strokes(&"play", rect)
			assert_eq(op[&"strokes"], strokes, "%s: HudIcons' play strokes" % what)
			assert_near(op[&"width"] as float, HudIcons.stroke_width(rect.size.x), "%s: at the icons' stroke" % what)
		cell.set_ready(false)
		cell._process(2.0)
		assert_true(_ops_of(cell, &"play").is_empty(), "%s: not ready again, gone" % what)
		cell.free()
	_look(entry, false, false)
	var easing: GridCell = _observer_cell(4)
	easing.forecast_shown = true
	easing.set_ready(true)
	easing._process(0.25)
	assert_near(easing.ready_level(), 0.5, "the triangle comes in over 0.5 s", 0.01)
	easing.free()
	_look(entry, false, true)
	var at_once: GridCell = _observer_cell(4)
	at_once.forecast_shown = true
	at_once.set_ready(true)
	assert_near(at_once.ready_level(), 1.0, "reduced motion: at once")
	at_once.free()
	_drop_theme_settings(entry, contrast, reduced)


## READY (first world, Part E): the ready Observer breathes in its own
## light.solus halo over StageLight.BREATH_PERIOD at Full and Light
## (LookLevel.observer_breath()); under reduced motion and in high contrast
## there is no breath and the triangle stays.
func test_ready_breath_follows_the_look_level() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	var graphics: Variant = settings.get(&"graphics")
	for graphics_level: StringName in [LookLevel.FULL, LookLevel.LIGHT]:
		_look(entry, false, false)
		settings.set(&"graphics", graphics_level)
		var cell: GridCell = _observer_cell(4)
		cell.forecast_shown = true
		cell.set_ready(true)
		cell._process(0.5)
		assert_true(cell.glow_shown(), "%s: the ready Observer's halo shows" % graphics_level)
		var glow: Node2D = cell.get_node(^"Glow") as Node2D
		var solus: Color = ThemePalette.solus()
		assert_true(Color(glow.modulate, 1.0).is_equal_approx(Color(solus, 1.0)), "%s: in light.solus" % graphics_level)
		var low: float = glow.modulate.a
		cell._process(StageLight.BREATH_PERIOD * 0.5 - 0.5)
		var high: float = glow.modulate.a
		assert_true(high > low + 0.05, "%s: it breathes (%.3f -> %.3f)" % [graphics_level, low, high])
		assert_true(high <= GridCell.OBSERVER_GLOW_ALPHA + 0.001, "%s: never above a full Observer's halo" % graphics_level)
		cell._process(StageLight.BREATH_PERIOD * 0.5 + 0.5)
		assert_near(glow.modulate.a, low, "%s: one breath is the period" % graphics_level, 0.001)
		assert_false(_ops_of(cell, &"play").is_empty(), "%s: with the triangle" % graphics_level)
		cell.set_ready(false)
		cell._process(2.0)
		assert_false(cell.glow_shown(), "%s: not ready, no halo" % graphics_level)
		cell.free()
	settings.set(&"graphics", graphics)
	for mode: Array in [[true, false], [false, true]]:
		_look(entry, mode[0], mode[1])
		var calm: GridCell = _observer_cell(4)
		calm.forecast_shown = true
		calm.set_ready(true)
		calm._process(1.0)
		assert_false(calm.glow_shown(), "hc=%s reduced=%s: no breath" % [mode[0], mode[1]])
		assert_false(_ops_of(calm, &"play").is_empty(), "hc=%s reduced=%s: the triangle stays" % [mode[0], mode[1]])
		calm.free()
	_drop_theme_settings(entry, contrast, reduced)


func test_cells_have_no_flash_method() -> void:
	var cell: GridCell = GridCell.new()
	assert_false(cell.has_method("flash"), "cells never flash")
	assert_true(cell.has_method("collected") and cell.has_method("refused"))
	cell.free()


func test_cell_glow_hidden_in_high_contrast_reduced_motion_and_wireframe() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	for mode: Array in [[false, false, false], [true, false, false], [false, true, false], [false, false, true]]:
		settings.set(&"high_contrast_mode", mode[0])
		settings.set(&"reduced_motion", mode[1])
		var shown: bool = not mode[0] and not mode[1] and not mode[2]
		var source: GridCell = GridCell.new()
		source.configure(Vector2i(0, 0))
		source.set_source(0, GameTypes.ParticleType.BLUE, RIGHT, 1)
		source.wireframe = mode[2]
		source.size = Vector2(64.0, 64.0)
		tree.root.add_child(source)
		source._process(0.5)
		assert_eq(source.glow_shown(), shown, "Emitter halo in mode %s" % [mode])
		source.free()
		var observer: GridCell = _observer_cell(1)
		observer.wireframe = mode[2]
		observer.set_delivered(1)
		observer._process(2.0)
		assert_near(observer.observer_light(), 1.0, "the Observer fill stays in mode %s" % [mode])
		assert_eq(observer.glow_shown(), shown, "full Observer halo in mode %s" % [mode])
		observer.free()
	_drop_theme_settings(entry, contrast, reduced)


## The halo sits behind the content: on an Emitter and an Observer the Glow
## child comes before the Content child, which is the cell's last child and
## takes no input. An empty cell has neither.
func test_glow_draws_behind_the_content() -> void:
	var source: GridCell = GridCell.new()
	source.configure(Vector2i(0, 0))
	source.set_source(0, GameTypes.ParticleType.BLUE, RIGHT, 1)
	var observer: GridCell = _observer_cell(2)
	for cell: GridCell in [source, observer]:
		var glow: Node = cell.get_node_or_null(^"Glow")
		var content: Node = cell.get_node_or_null(^"Content")
		assert_true(glow != null and content != null, "an Emitter or Observer has Glow and Content children")
		if glow != null and content != null:
			assert_true(glow.get_index() < content.get_index(), "the halo draws before the content")
			assert_eq(content.get_index(), cell.get_child_count() - 1, "the content is drawn last")
			assert_true(content is Node2D, "the content is a Node2D (no input, no layout)")
	var empty: GridCell = GridCell.new()
	empty.configure(Vector2i(1, 1))
	assert_eq(empty.get_child_count(), 0, "an empty cell has no light children")
	source.free()
	observer.free()
	empty.free()


func test_emitter_breath_is_alpha_only() -> void:
	assert_near(GridCell.emitter_glow_alpha(0.0), 0.25, "0.25 at the start of a breath")
	assert_near(GridCell.emitter_glow_alpha(3.0), 0.40, "0.40 at its peak")
	for i: int in 13:
		var alpha: float = GridCell.emitter_glow_alpha(float(i) * 0.5)
		assert_true(alpha >= 0.25 - 0.0001 and alpha <= 0.40 + 0.0001, "within 0.25..0.40")


func test_glass_shape() -> void:
	var rect: Rect2 = GridCell.glass_rect(Vector2(100.0, 100.0))
	assert_near(rect.position.x, 7.0, "inset 7 % of the cell")
	assert_near(rect.size.x, 86.0)
	var points: PackedVector2Array = GridCell.rounded_points(rect, 16.0)
	assert_false(Geometry2D.triangulate_polygon(points).is_empty(), "a fillable rounded square")
	for point: Vector2 in points:
		assert_true(rect.grow(0.01).has_point(point), "inside the inset")


func test_only_the_high_contrast_drawing_has_a_core() -> void:
	assert_near(Particle.core_radius(20.0), 4.4, "22 % of the shape radius", 0.01)
	assert_eq(Particle.core_radius(2.0), 1.5)
	assert_true(Particle.core_shown(20.0, false, false), "the high contrast drawing keeps its core")
	assert_false(Particle.core_shown(20.0, false, true), "a bead has no core: the sheen is its light (spec 15.33)")
	assert_false(Particle.core_shown(40.0, false, true), "none on a big bead either")


## In high contrast a small mark (the types inside an Observer, a bead on a
## late board) is mostly its type's colour. Phone audit, 2026-12-22: the
## black outline was 2 to 3 px wide at any size and the pattern's dots ran
## together, so a mark 7 px across was a black blob with a speck of colour.
func test_a_small_mark_in_high_contrast_shows_its_colour() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", true)
	for type: int in GameTypes.PARTICLE_TYPE_COUNT:
		var shape: StringName = GameTypes.particle_shape(type)
		for radius: float in [2.4, 3.6, 5.4, 7.0, 8.0, 12.0, 24.0]:
			# Half of the outline lies inside the shape. The fill left is the
			# shape again, smaller by that half on every side.
			var whole: PackedVector2Array = Particle.shape_points(shape, radius)
			var inner: float = _inradius(whole)
			var share: float = pow((inner - Particle.flat_outline_width(shape, radius) * 0.5) / inner, 2.0)
			assert_true(share >= 0.6, "%s of %.1f px: %.0f %% of it is its colour" % [shape, radius, share * 100.0])
			if radius >= Particle.FLAT_PLAIN_BELOW:
				assert_true(Particle.flat_outline_width(shape, radius) >= 2.0, "%s of %.1f px keeps its 2 px outline" % [shape, radius])
	assert_near(Particle.flat_outline_width(&"square", Particle.FLAT_PLAIN_BELOW - 0.01), Particle.flat_outline_width(&"square", Particle.FLAT_PLAIN_BELOW), "no jump at the threshold", 0.01)
	assert_false(Particle.flat_pattern_shown(5.4), "a mark in an Observer: no room for a pattern")
	assert_true(Particle.flat_pattern_shown(Particle.FLAT_PLAIN_BELOW), "from 8 px the pattern is read")
	_drop_theme_settings(entry, was_contrast, was_reduced)


## A number on a flat particle stands on plain colour (0.43.3: a 2 tangled
## with a square's hatching, a 4 with a diamond's stripes). Shape and colour
## tell the type; a particle with no number keeps its pattern.
func test_a_number_in_high_contrast_stands_on_plain_colour() -> void:
	for radius: float in [8.0, 12.0, 16.0, 22.0, 40.0]:
		assert_false(Particle.flat_pattern_shown(radius, true), "%.0f px: no pattern under a number" % radius)
		assert_false(Particle.core_shown(radius, true), "%.0f px: and no core" % radius)
		assert_true(Particle.flat_pattern_shown(radius, false), "%.0f px: the pattern without one" % radius)


## A broken-off part in high contrast shows its type (0.43.3: the shards' dark
## rims lay over their colour, and a part of 5 px radius was a black blob).
## Under TINY_BELOW px it is the plain mark; from there on its shards keep
## SHARD_COLOUR_LEAST of the mark's area in its colour.
func test_a_broken_off_part_in_high_contrast_shows_its_colour() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", true)
	for radius: float in [2.4, 4.0, 5.0, 5.9]:
		assert_false(Particle.shards_shown(radius), "%.1f px: no room for shards, the plain mark" % radius)
	for type: int in GameTypes.PARTICLE_TYPE_COUNT:
		var shape: StringName = GameTypes.particle_shape(type)
		for radius: float in [6.0, 6.5, 7.0, 7.9, 8.0, 12.0, 24.0]:
			assert_true(Particle.shards_shown(radius), "%.1f px: in shards" % radius)
			var mark: PackedVector2Array = Particle.shape_points(shape, radius)
			var core: float = Particle.core_radius(radius) + Particle.CORE_RIM
			var disc: PackedVector2Array = Particle.shape_points(&"circle", core)
			var seen: float = 0.0
			for shard: PackedVector2Array in Particle.shards(mark, Vector2.ZERO, radius):
				for part: PackedVector2Array in Geometry2D.clip_polygons(shard, disc):
					seen += _area(part)
			var share: float = seen / _area(mark)
			assert_true(share >= Particle.SHARD_COLOUR_LEAST, "%s of %.1f px: %.0f %% of it is its colour" % [shape, radius, share * 100.0])
			assert_true(share < 0.8, "%s of %.1f px: the gaps show, so it is no whole particle (%.0f %%)" % [shape, radius, share * 100.0])
	_drop_theme_settings(entry, was_contrast, was_reduced)
	# The colour is drawn over its dark rim, or the rim would cover half of it.
	var source: String = FileAccess.get_file_as_string("res://src/particles/particle.gd")
	var body: String = source.substr(source.find("static func _draw_shards("), 900)
	assert_true(body.find("draw_polyline(") < body.find("draw_colored_polygon("), "the rim first, then the colour")


func _area(points: PackedVector2Array) -> float:
	var twice: float = 0.0
	for i: int in points.size():
		twice += points[i].cross(points[(i + 1) % points.size()])
	return absf(twice) * 0.5


## The distance from the middle (the origin) to the nearest side of `points`.
func _inradius(points: PackedVector2Array) -> float:
	var least: float = INF
	for i: int in points.size():
		least = minf(least, Geometry2D.get_closest_point_to_segment(Vector2.ZERO, points[i], points[(i + 1) % points.size()]).length())
	return least


func test_bead_detail_thresholds() -> void:
	assert_eq(Particle.bead_detail(40.0), Particle.DETAIL_FULL)
	assert_eq(Particle.bead_detail(12.0), Particle.DETAIL_FULL, "from 12 px: the big tiles, everything")
	assert_eq(Particle.bead_detail(11.9), Particle.DETAIL_SMALL)
	assert_eq(Particle.bead_detail(9.0), Particle.DETAIL_SMALL, "9 to 12 px: the small tiles, everything")
	assert_eq(Particle.bead_detail(8.9), Particle.DETAIL_PLAIN)
	assert_eq(Particle.bead_detail(6.0), Particle.DETAIL_PLAIN, "6 to 9 px: the sheen stays")
	assert_eq(Particle.bead_detail(5.9), Particle.DETAIL_TINY, "under 6 px: body and a thin rim")
	assert_eq(Particle.bead_detail(2.0), Particle.DETAIL_TINY)
	assert_eq(Particle.SMALL_TILE_BELOW, BeadTextures.SMALL_BELOW, "the detail and the atlas agree on the small tiles")


## Quads of one bead per layer: [light, bead].
func _bead_counts(radius: float, state: int, look: StringName, dir: Vector2 = Vector2.RIGHT, density: int = 0, droplets: bool = true) -> Array[int]:
	var quads: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(quads, Vector2(50.0, 50.0), radius, GameTypes.ParticleType.BLUE, state, 1.0, dir, Particle.bead_detail(radius), look, density, droplets)
	assert_eq(quads.points.size(), quads.count() * 4, "four points a quad")
	assert_eq(quads.uvs.size(), quads.count() * 4, "four UVs a quad")
	assert_eq(quads.colors.size(), quads.count() * 4, "one colour a quad, on each corner")
	assert_eq(quads.layers.size(), quads.count(), "one layer id a quad")
	for uv: Vector2 in quads.uvs:
		assert_true(uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0, "UVs inside the atlas")
	return [quads.count_in(Particle.LAYER_LIGHT), quads.count_in(Particle.LAYER_BEAD)]


func test_bead_quads_per_state() -> void:
	var states: Dictionary[int, int] = {
		GameTypes.ParticleState.DRIFTING: 2,    # BODY, SHEEN
		GameTypes.ParticleState.EXCITED: 4,     # two droplets, BODY, SHEEN
		GameTypes.ParticleState.DENSE: 3,       # RIM, BODY, SHEEN
		GameTypes.ParticleState.REFINED: 3,     # BODY, SHEEN, FACETS
		GameTypes.ParticleState.FRAGMENTED: 8,  # BODY and SHEEN in quarters
	}
	for look: StringName in [LookLevel.FULL, LookLevel.LIGHT, LookLevel.REDUCED]:
		for state: int in states:
			for radius: float in [20.0, 10.0]:
				assert_eq(_bead_counts(radius, state, look)[1], states[state], "%s, state %d at %.0f px" % [look, state, radius])
	for state: int in states:
		assert_eq(_bead_counts(20.0, state, LookLevel.CONTRAST), [0, 0] as Array[int], "high contrast draws no bead (state %d)" % state)
		assert_eq(_bead_counts(5.0, state, LookLevel.FULL)[1], 2, "under 6 px every state is a body and a thin rim (state %d)" % state)
	assert_eq(_bead_counts(7.0, DRIFTING, LookLevel.FULL)[1], 2, "6 to 9 px keeps the sheen")


func test_bead_halo_is_the_only_light() -> void:
	assert_eq(_bead_counts(20.0, DRIFTING, LookLevel.FULL, Vector2.RIGHT, 0)[0], 0, "an icon has no halo")
	assert_eq(_bead_counts(20.0, DRIFTING, LookLevel.FULL, Vector2.RIGHT, 1)[0], 0, "none at density 1")
	assert_eq(_bead_counts(20.0, DRIFTING, LookLevel.FULL, Vector2.RIGHT, 6)[0], 1, "one halo")
	assert_eq(_bead_counts(20.0, DENSE, LookLevel.LIGHT, Vector2.RIGHT, 0)[0], 1, "a Dense icon glows")
	assert_eq(_bead_counts(20.0, GameTypes.ParticleState.EXCITED, LookLevel.FULL, Vector2.RIGHT, 9)[0], 1, "Excited: one halo, the droplets are not light")
	assert_eq(_bead_counts(20.0, DENSE, LookLevel.REDUCED, Vector2.RIGHT, 9)[0], 0, "no glow under reduced motion")


func test_only_excited_has_droplets() -> void:
	var excited: int = GameTypes.ParticleState.EXCITED
	assert_eq(Particle.DROPLETS, 2)
	assert_eq(Particle.droplet_count(excited, Vector2.RIGHT, Particle.DETAIL_FULL), 2)
	assert_eq(Particle.droplet_count(excited, Vector2.RIGHT, Particle.DETAIL_PLAIN), 2)
	assert_eq(Particle.droplet_count(excited, Vector2.RIGHT, Particle.DETAIL_TINY), 0, "none under 6 px")
	assert_eq(Particle.droplet_count(excited, Vector2.ZERO, Particle.DETAIL_FULL), 0, "none without a direction")
	assert_eq(Particle.droplet_count(excited, Vector2.RIGHT, Particle.DETAIL_FULL, false), 0, "none when the caller says so (a stack: only its last bead)")
	for state: int in [DRIFTING, DENSE, GameTypes.ParticleState.REFINED, GameTypes.ParticleState.FRAGMENTED]:
		assert_eq(Particle.droplet_count(state, Vector2.RIGHT, Particle.DETAIL_FULL), 0, "state %d" % state)
	assert_eq(_bead_counts(20.0, excited, LookLevel.FULL, Vector2.ZERO)[1], 2, "an Excited icon with no direction is a plain bead")
	assert_eq(_bead_counts(20.0, excited, LookLevel.FULL, Vector2.RIGHT, 0, false)[1], 2)
	# The droplets are behind the bead: drawn first, and on the side it came from.
	var quads: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(quads, Vector2(50.0, 50.0), 20.0, GameTypes.ParticleType.BLUE, excited, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL)
	for i: int in 8:
		assert_true(quads.points[i].x < 50.0, "droplet corner %d is behind the centre" % i)
	assert_true(quads.colors[0].a < quads.colors[4].a, "the far droplet is fainter")


func test_excited_keeps_a_solid_trail_in_high_contrast() -> void:
	var excited: int = GameTypes.ParticleState.EXCITED
	assert_true(Particle.solid_trail(excited, false, true), "high contrast, no reduced motion")
	assert_false(Particle.solid_trail(excited, false, false), "glow trail instead")
	assert_false(Particle.solid_trail(excited, true, true), "reduced motion: the EX label is the cue")
	assert_false(Particle.solid_trail(GameTypes.ParticleState.DRIFTING, false, true), "only Excited")


# ----------------------------------------------------------------------------
# Softened effects (Dark Stage Task 7)
# ----------------------------------------------------------------------------

const EFFECT_KINDS: Array[StringName] = [
	ParticleSpawner.EFFECT_RING, ParticleSpawner.EFFECT_COLLECT,
	ParticleSpawner.EFFECT_LOST, ParticleSpawner.EFFECT_SPAWN, ParticleSpawner.EFFECT_FLASH,
	ParticleSpawner.EFFECT_TEXT,
	ParticleSpawner.EFFECT_GATHER, ParticleSpawner.EFFECT_SHED, ParticleSpawner.EFFECT_ECHO, ParticleSpawner.EFFECT_SPLIT,
]


## The alpha of the only effect playing, 0 once it has ended.
func _only_effect_alpha(spawner: ParticleSpawner) -> float:
	if spawner.effect_count() == 0:
		return 0.0
	var effect: Dictionary = spawner._effects[0]
	return spawner.effect_alpha(effect)


func test_effects_never_rise_faster_than_light_ease_min() -> void:
	var step: float = 1.0 / 60.0
	var limit: float = step / UiStyle.LIGHT_EASE_MIN + 0.001
	for kind: StringName in EFFECT_KINDS:
		var spawner: ParticleSpawner = ParticleSpawner.new()
		tree.root.add_child(spawner)
		spawner.add_effect(kind, Vector2(32, 32), Color.WHITE, "x", 0.12)
		var last: float = _only_effect_alpha(spawner)
		assert_near(last, 0.0, "%s starts dark" % kind)
		var worst: float = 0.0
		var elapsed: float = 0.0
		var zero_at: float = -1.0
		for i: int in 120:
			spawner._process(step)
			elapsed += step
			var alpha: float = _only_effect_alpha(spawner)
			worst = maxf(worst, alpha - last)
			last = alpha
			if alpha <= 0.0 and zero_at < 0.0:
				zero_at = elapsed
		assert_true(worst <= limit, "%s rises by at most %.4f a frame (%.4f)" % [kind, limit, worst])
		assert_true(zero_at >= 1.0 - 0.001, "%s goes dark only after 1.0 s (%.3f s)" % [kind, zero_at])
		spawner.free()


func test_effects_ignore_replay_speed_for_light() -> void:
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	spawner.time_scale = 4.0
	spawner.add_effect(ParticleSpawner.EFFECT_RING, Vector2(32, 32), Color.WHITE, "", 0.12)
	for i: int in 5:
		spawner._process(0.05)
	assert_near(_only_effect_alpha(spawner), 0.5, "half lit after 0.25 real seconds at 4x", 0.02)
	var effect: Dictionary = spawner.effects_of(ParticleSpawner.EFFECT_RING)[0]
	assert_near(float(effect["age"]), 0.25, "age is real seconds")
	assert_near(float(effect["motion"]), 1.0, "the motion runs at the replay speed")
	spawner.free()


func test_effect_on_the_same_spot_is_hit_again_not_stacked() -> void:
	var step: float = 1.0 / 60.0
	for kind: StringName in EFFECT_KINDS:
		var spawner: ParticleSpawner = ParticleSpawner.new()
		tree.root.add_child(spawner)
		spawner.time_scale = 64.0
		spawner.add_effect(kind, Vector2(32, 32), Color.WHITE, "x", 0.12)
		var last: float = 0.0
		var worst_dip: float = 0.0
		for i: int in 90:
			spawner._process(step)
			if i % 10 == 9:
				spawner.add_effect(kind, Vector2(32, 32), Color.WHITE, "y", 0.12)
			var alpha: float = _only_effect_alpha(spawner)
			if i > 0:
				worst_dip = maxf(worst_dip, last - alpha)
			last = alpha
		assert_eq(spawner.effects_of(kind).size(), 1, "%s: one effect on one spot" % kind)
		assert_near(worst_dip, 0.0, "%s: a new hit never dips the light" % kind)
		assert_near(last, 1.0, "%s: hit again and again it stays lit" % kind, 0.02)
		spawner.add_effect(kind, Vector2(96, 32), Color.WHITE, "x", 0.12)
		assert_eq(spawner.effects_of(kind).size(), 2, "%s: another spot gets its own" % kind)
		spawner.free()


func test_over_the_dozen_effects_wait_only_a_spawn_gives_way() -> void:
	assert_eq(ParticleSpawner.MAX_LIT_EFFECTS, 12, "the light budget's dozen")
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	for mode: Array in [[false, false], [true, false], [false, true]]:
		node.set(&"high_contrast_mode", mode[0])
		node.set(&"reduced_motion", mode[1])
		var glow_on: bool = not mode[0] and not mode[1]
		var spawner: ParticleSpawner = ParticleSpawner.new()
		tree.root.add_child(spawner)
		var asked: int = 0
		for kind: StringName in EFFECT_KINDS:
			if kind == ParticleSpawner.EFFECT_SPAWN:
				continue
			for i: int in 3:
				spawner.add_effect(kind, Vector2(32.0 * asked, 32.0), Color.WHITE, "x")
				asked += 1
		assert_eq(spawner.effect_count(), asked, "%s: every meaningful effect is kept (%d)" % [str(mode), asked])
		assert_eq(spawner.waiting_count(), asked - ParticleSpawner.MAX_LIT_EFFECTS if glow_on else 0, "%s: over the dozen they wait only while the light is on" % str(mode))
		var lit: int = 0
		for kind: StringName in EFFECT_KINDS:
			for effect: Dictionary in spawner.effects_of(kind):
				if ParticleSpawner.effect_alpha(effect) > 0.0 or not effect.get("waiting", false):
					lit += 1
		assert_true(not glow_on or lit <= ParticleSpawner.MAX_LIT_EFFECTS, "%s: at most a dozen play (%d)" % [str(mode), lit])
		spawner.add_effect(ParticleSpawner.EFFECT_SPAWN, Vector2(32.0 * asked, 96.0), Color.WHITE)
		var spawns: int = spawner.effects_of(ParticleSpawner.EFFECT_SPAWN).size()
		assert_eq(spawns, 0 if glow_on else 1, "%s: a spawn over the dozen gives way only while the light is on" % str(mode))
		assert_eq(spawner.dropped_effects().get(ParticleSpawner.EFFECT_SPAWN, 0), 1 if glow_on else 0, "%s: dropped_effects() counts it" % str(mode))
		assert_eq(spawner.dropped_effects().size(), 1 if glow_on else 0, "%s: nothing else is dropped" % str(mode))
		var seen: Dictionary[Vector2, bool] = {}
		for i: int in 600:
			spawner._process(1.0 / 60.0)
			assert_true(spawner.effect_count() - spawner.waiting_count() <= (ParticleSpawner.MAX_LIT_EFFECTS if glow_on else asked + 1), "%s: never more than a dozen play" % str(mode))
			for kind: StringName in EFFECT_KINDS:
				for effect: Dictionary in spawner.effects_of(kind):
					if ParticleSpawner.effect_alpha(effect) > 0.0:
						seen[effect["pos"]] = true
		assert_eq(seen.size(), asked + (0 if glow_on else 1), "%s: every kept effect lit up in its turn" % str(mode))
		assert_eq(spawner.effect_count(), 0, "%s: and all have ended" % str(mode))
		spawner.free()
	var under: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(under)
	node.set(&"high_contrast_mode", false)
	node.set(&"reduced_motion", false)
	for i: int in ParticleSpawner.MAX_LIT_EFFECTS - 1:
		under.add_effect(ParticleSpawner.EFFECT_RING, Vector2(32.0 * i, 32.0), Color.WHITE)
	under.add_effect(ParticleSpawner.EFFECT_SPAWN, Vector2(0.0, 96.0), Color.WHITE)
	assert_eq(under.effects_of(ParticleSpawner.EFFECT_SPAWN).size(), 1, "under the dozen a spawn plays")
	under.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)


func test_board_has_no_shake() -> void:
	var board_script: Script = GameBoard
	var constants: Dictionary = board_script.get_script_constant_map()
	assert_false("SHAKE_SECONDS" in constants, "no SHAKE_SECONDS")
	var names: Array[String] = []
	for property: Dictionary in board_script.get_script_property_list():
		names.append(String(property["name"]))
	assert_false("_shake_left" in names or "_shake_offset" in names, "no shake state")


func test_refused_shows_a_red_edge() -> void:
	var entry: Array = _theme_settings()
	var settings: Node = entry[0]
	var contrast: bool = settings.get(&"high_contrast_mode")
	var reduced: bool = settings.get(&"reduced_motion")
	settings.set(&"high_contrast_mode", false)
	settings.set(&"reduced_motion", false)
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(1, 1))
	cell.size = Vector2(64.0, 64.0)
	tree.root.add_child(cell)
	var at: Vector2 = cell.position
	assert_near(cell.refused_level(), 0.0, "not refused yet")
	cell.refused()
	var step: float = 1.0 / 60.0
	var last: float = 0.0
	var worst_rise: float = 0.0
	var worst_fall: float = 0.0
	var peak: float = 0.0
	var elapsed: float = 0.0
	var full_at: float = -1.0
	var dark_at: float = -1.0
	for i: int in 120:
		cell._process(step)
		elapsed += step
		var level: float = cell.refused_level()
		worst_rise = maxf(worst_rise, level - last)
		worst_fall = maxf(worst_fall, last - level)
		peak = maxf(peak, level)
		if level < last and full_at < 0.0:
			full_at = elapsed
		if level <= 0.0 and dark_at < 0.0 and peak > 0.0:
			dark_at = elapsed
		last = level
	assert_true(worst_rise <= step / StageLight.RISE_SECONDS + 0.001, "rises over 0.5 s (%.4f a frame)" % worst_rise)
	assert_true(worst_fall <= step / StageLight.FALL_SECONDS + 0.001, "falls over 0.8 s (%.4f a frame)" % worst_fall)
	assert_true(full_at >= StageLight.RISE_SECONDS, "full no sooner than 0.5 s (falls from %.3f)" % full_at)
	assert_near(peak, 1.0, "reaches full", 0.03)
	assert_true(dark_at >= StageLight.RISE_SECONDS + StageLight.FALL_SECONDS - 0.02, "fades out over FALL_SECONDS (%.3f s)" % dark_at)
	assert_eq(cell.position, at, "no shake: the cell never moves")
	var overlay: Node = cell.get_node_or_null(^"Refused")
	assert_true(overlay != null and overlay.get_index() == cell.get_child_count() - 1, "drawn above everything in the cell")
	cell.free()

	# The edge: board.refused on the glass square itself, a line (never a
	# dot or a fill); its glow lines at most 40 % and inside the cell.
	var red: Color = UiStyle.color(&"board.refused")
	assert_eq(red, Color("#ff4d6a"), "the rose red of the port design")
	assert_false(&"board.refused" in UiStyle.CHROME_ACCENTS, "not a chrome accent")
	var size: Vector2 = Vector2(64.0, 64.0)
	var glass: Rect2 = GridCell.glass_rect(size)
	var lines: Array[Dictionary] = GridCell.refused_lines(size, 1.0, false, false)
	var main: Dictionary = lines[lines.size() - 1]
	assert_eq(main["rect"], glass, "the edge is the cell's own rounded square")
	assert_near(float(main["radius"]), 64.0 * GridCell.GLASS_RADIUS, "with the glass radius")
	assert_true(float(main["width"]) >= 3.0 and float(main["width"]) < 8.0, "a line of a few px, not a fill (%.1f)" % float(main["width"]))
	assert_true(lines.size() > 1, "a soft glow round it")
	for line: Dictionary in lines:
		var rect: Rect2 = line["rect"]
		assert_true(Rect2(Vector2.ZERO, size).grow(0.01).encloses(rect), "inside the cell (%s)" % rect)
		assert_true(rect.size.x >= glass.size.x * 0.5, "an edge round the square, never a dot (%s)" % rect)
		assert_false(line["white"], "no white line outside high contrast")
		if line != main:
			assert_true(float(line["alpha"]) <= GridCell.REFUSED_GLOW_MAX + 0.0001, "glow at most 40 %% (%.2f)" % float(line["alpha"]))

	# Reduced motion: one still edge, no glow, for 1.3 s.
	var still: Array[Dictionary] = GridCell.refused_lines(size, 1.0, false, true)
	assert_eq(still.size(), 1, "no glow under reduced motion")
	settings.set(&"reduced_motion", true)
	var calm: GridCell = GridCell.new()
	calm.configure(Vector2i(0, 0))
	calm.size = size
	tree.root.add_child(calm)
	calm.refused()
	assert_near(calm.refused_level(), 1.0, "a still edge at once (a 3 px line, not a light)")
	var shown: float = 0.0
	while calm.refused_level() >= 1.0 and shown < 3.0:
		calm._process(step)
		shown += step
	assert_near(shown, GridCell.REFUSED_STILL_SECONDS, "for 1.3 s", step + 0.001)
	calm.free()

	# High contrast: a wider edge with a white line inside it, no glow.
	var strong: Array[Dictionary] = GridCell.refused_lines(size, 1.0, true, false)
	assert_eq(strong.size(), 2, "edge and inner line only")
	assert_true(float(strong[0]["width"]) > float(main["width"]), "wider than the normal edge")
	assert_false(strong[0]["white"], "the edge is red")
	assert_true(strong[1]["white"], "a white line inside it")
	assert_true((strong[1]["rect"] as Rect2).size.x < (strong[0]["rect"] as Rect2).size.x, "inside the edge")
	_drop_theme_settings(entry, contrast, reduced)

	var observer: GridCell = _observer_cell(2)
	observer.refused()
	var top: Node = observer.get_node_or_null(^"Refused")
	var content: Node = observer.get_node_or_null(^"Content")
	assert_true(top != null and content != null and top.get_index() > content.get_index(), "an Observer's refusal reads above its content")
	observer.free()


## T5 review: every refused line's whole stroke (its rect grown by half its
## width) stays inside the cell, on the smallest portrait cells too, in
## every mode, so a neighbour drawn later never cuts it.
func test_refused_strokes_stay_inside_small_cells() -> void:
	for extent: float in [24.0, 28.0, 44.0, 48.0, 64.0, 96.0]:
		var size: Vector2 = Vector2(extent, extent)
		var cell_rect: Rect2 = Rect2(Vector2.ZERO, size).grow(0.001)
		for mode: Array in [[false, false], [false, true], [true, false]]:
			var lines: Array[Dictionary] = GridCell.refused_lines(size, 1.0, mode[0], mode[1])
			assert_false(lines.is_empty(), "%.0f px %s: an edge" % [extent, mode])
			for line: Dictionary in lines:
				var rect: Rect2 = line["rect"]
				var stroke: Rect2 = rect.grow(float(line["width"]) * 0.5)
				assert_true(cell_rect.encloses(stroke), "%.0f px %s: stroke %s inside the cell" % [extent, mode, stroke])
				assert_true(rect.size.x >= GridCell.glass_rect(size).size.x * 0.5 - 0.001, "%.0f px %s: still an edge round the square, never a dot (%s)" % [extent, mode, rect])
		var normal: Array[Dictionary] = GridCell.refused_lines(size, 1.0, false, false)
		assert_true(float(normal[normal.size() - 1]["width"]) >= GridCell.REFUSED_MIN_WIDTH, "%.0f px: the edge keeps its 3 px" % extent)


func test_core_is_not_drawn_over_a_label_or_a_small_pattern() -> void:
	# The high contrast drawing (the only one with a core since spec 15.33).
	assert_false(Particle.core_shown(20.0, true), "no core under a density number")
	assert_false(Particle.core_shown(40.0, true), "none under a number on a big icon either")
	assert_true(Particle.core_shown(20.0, false), "a big icon without a label has its core")
	assert_false(Particle.core_shown(2.5, false), "a tiny icon (an Observer's accepted type) has no core")
	assert_false(Particle.core_shown(Particle.CORE_MIN_ICON - 0.1, false), "none just under the threshold")
	assert_true(Particle.core_shown(Particle.CORE_MIN_ICON, false), "from the threshold up")
	assert_true(Particle.core_radius(Particle.CORE_MIN_ICON) < Particle.CORE_MIN_ICON * 0.5, "the core leaves most of a small icon's pattern visible")
	for radius: float in [2.5, 6.0, 20.0, 40.0]:
		for has_label: bool in [false, true]:
			assert_false(Particle.core_shown(radius, has_label, true), "never on a bead (%.1f px, label %s)" % [radius, has_label])


## The colour-blind preview in Settings shows what the board shows (spec
## 15.33): the real bead, or the high contrast drawing, through
## Particle.draw_icon(), never a flat shape of its own.
func test_settings_preview_draws_the_real_bead() -> void:
	var path: String = "res://src/ui/accessibility_settings.gd"
	var source: String = FileAccess.get_file_as_string(path)
	assert_true(source.contains("Particle.draw_icon("), "the preview draws with Particle.draw_icon()")
	assert_false(source.contains("draw_particle("), "and no longer with the menus' flat shape")
	var count: int = GameTypes.PARTICLE_TYPE_COUNT
	var cell: float = AccessibilitySettings.PREVIEW_CELL
	var radius: float = AccessibilitySettings.preview_radius(Vector2(cell * float(count), cell), count)
	assert_eq(Particle.bead_detail(radius), Particle.DETAIL_FULL, "at its own size the preview shows the whole bead (%.2f px)" % radius)
	assert_true(radius * 2.0 <= cell, "a bead stays inside its place")
	# Each bead's tile (sheen and rim) keeps clear of its neighbour's shape.
	assert_true(radius * BeadTextures.half_side(BeadTextures.Part.BODY) <= cell - radius, "a bead's tile does not reach the next bead")
	assert_near(AccessibilitySettings.preview_radius(Vector2(400.0, 20.0), count), AccessibilitySettings.preview_radius(Vector2(80.0, 20.0), count), "the shorter side decides")
	assert_near(AccessibilitySettings.preview_radius(Vector2(100.0, 34.0), 0), 0.0, "no types, nothing to size")


## The core is drawn in high contrast only (spec 15.33); the rule is kept
## for both contrast modes, as the tokens are.
func test_core_rim_keeps_three_to_one_against_every_particle_fill() -> void:
	var modes: Array = [&"off"]
	modes.append_array(UiStyle.COLOR_BLIND_OVERRIDES.keys())
	for hc: bool in [false, true]:
		for mode: StringName in modes:
			var rim: Color = UiStyle.color_for(&"board.bg", hc, mode)
			var solus: Color = UiStyle.color_for(&"light.solus", hc, mode)
			assert_true(UiStyle.contrast_ratio(rim, solus) >= 3.0, "%s %s: core against its rim" % [str(mode), hc])
			for type: int in GameTypes.PARTICLE_TYPE_COUNT:
				# A light fill is outlined by the dark rim, a dark fill by the cream core.
				var fill: Color = GameTypes.particle_color(type, mode)
				var ratio: float = maxf(UiStyle.contrast_ratio(rim, fill), UiStyle.contrast_ratio(solus, fill))
				assert_true(ratio >= 3.0, "%s hc=%s type %d: the core's edge against the fill is %.2f" % [str(mode), hc, type, ratio])


func test_drop_waiting_ends_the_queue_but_not_what_plays() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", false)
	node.set(&"reduced_motion", false)
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	for i: int in ParticleSpawner.MAX_LIT_EFFECTS + 8:
		spawner.add_effect(ParticleSpawner.EFFECT_RING, Vector2(32.0 * i, 32.0), Color.WHITE)
	assert_eq(spawner.waiting_count(), 8, "eight wait behind the dozen")
	spawner.drop_waiting()
	assert_eq(spawner.waiting_count(), 0, "none waits after the replay ends")
	assert_eq(spawner.effect_count(), ParticleSpawner.MAX_LIT_EFFECTS, "the dozen that play keep playing")
	assert_true(spawner.dropped_effects().is_empty(), "the cut queue is not counted as dropped")
	spawner.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)


## The wave's banner and the end plate take the floating texts away that lie
## under them now or on their way up, and nothing else.
func test_end_texts_takes_the_words_under_a_plate() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", false)
	node.set(&"reduced_motion", false)
	var spawner: ParticleSpawner = ParticleSpawner.new()
	tree.root.add_child(spawner)
	spawner.add_effect(ParticleSpawner.EFFECT_TEXT, Vector2(100.0, 300.0), Color.WHITE, "+20", 0.9, 14)
	spawner.add_effect(ParticleSpawner.EFFECT_TEXT, Vector2(400.0, 300.0), Color.WHITE, "+30", 0.9, 14)
	spawner.add_effect(ParticleSpawner.EFFECT_RING, Vector2(100.0, 300.0), Color.WHITE)
	var now: Rect2 = spawner.text_rect(spawner.effects_of(ParticleSpawner.EFFECT_TEXT)[0])
	spawner.end_texts(Rect2(0.0, now.end.y + 1.0, 800.0, 200.0))
	assert_eq(spawner.effects_of(ParticleSpawner.EFFECT_TEXT).size(), 2, "a plate under the words leaves them")
	# Just over the first word: it is not there yet, but it rises into it.
	spawner.end_texts(Rect2(now.position - Vector2(0.0, 6.0), Vector2(now.size.x, 4.0)))
	var left: Array[Dictionary] = spawner.effects_of(ParticleSpawner.EFFECT_TEXT)
	assert_eq(left.size(), 1, "the word that rises into the plate goes")
	assert_eq(left[0]["text"], "+30", "the other one stays")
	assert_eq(spawner.effects_of(ParticleSpawner.EFFECT_RING).size(), 1, "and so does what is no word")
	spawner.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)


# ----------------------------------------------------------------------------
# The stage (EntropyBackdrop) and the film layer (look port T3)
# ----------------------------------------------------------------------------

func test_stage_uniforms() -> void:
	var stage: EntropyBackdrop = EntropyBackdrop.new()
	stage.set_graphics(LookLevel.FULL)
	stage.set_floor(400.0, 50.0, 100.0)
	# Ten pills on a 5 x 4 grid of 50 px cells, given top row first.
	var rects: Array[Rect2] = []
	var levels: PackedFloat32Array = PackedFloat32Array()
	var kinds: PackedInt32Array = PackedInt32Array()
	for i: int in 10:
		var row: int = i / 5
		var col: int = 4 - i % 5
		var center: Vector2 = Vector2(col * 50.0 + 25.0, 225.0 + row * 50.0 * 3.0)
		var lying: bool = i % 2 == 0
		var half: Vector2 = Vector2(21.5, 14.0) if lying else Vector2(14.0, 21.5)
		rects.append(Rect2(center - half, half * 2.0))
		levels.append(0.1 * float(i))
		kinds.append(i % 4)
	stage.set_pills(rects, levels, kinds)
	var kept: Array[Dictionary] = stage.stage_pills()
	assert_eq(kept.size(), EntropyBackdrop.STAGE_PILLS, "at most 8 pills")
	for i: int in range(1, kept.size()):
		var above: Rect2 = kept[i - 1]["rect"]
		var here: Rect2 = kept[i]["rect"]
		assert_true(above.end.y > here.end.y + 0.01 or (is_equal_approx(above.end.y, here.end.y) and above.position.x <= here.position.x),
			"pill %d: bottom row first, then left to right" % i)
	var bottom: Rect2 = kept[0]["rect"]
	assert_near(bottom.get_center().y, 375.0, "the bottom row comes first")
	for pill: Dictionary in kept:
		var rect: Rect2 = pill["rect"]
		var near_floor: bool = 400.0 - rect.end.y < 50.0
		assert_near(float(pill["refw"]), 1.0 if near_floor else EntropyBackdrop.REFLECTION_UPPER_ROWS,
			"reflection weight 1 on the bottom row, 0.3 above")
	assert_near(stage.violet_strength(), 0.0, "u_violet is 0 by default (a call: the page has none)")
	stage.free()


## A lit pill that leaves the set (an operator removed, or dropped by a
## rewind) fades out on the stage over StageLight.FALL_SECONDS: no frame
## lowers its light by more than dt / LIGHT_EASE_MIN, and it is dropped
## only at 0. An unlit pill, or one with no key, leaves at once.
func test_stage_removed_lit_pill_fades_out() -> void:
	var stage: EntropyBackdrop = EntropyBackdrop.new()
	stage.set_graphics(LookLevel.FULL)
	stage.set_floor(400.0, 50.0, 100.0)
	stage.set_process(false)
	var lit_key: int = EntropyBackdrop.pill_key(Vector2i(1, 7))
	var dark_key: int = EntropyBackdrop.pill_key(Vector2i(2, 7))
	var rects: Array[Rect2] = [Rect2(36.0, 354.0, 28.0, 43.0), Rect2(86.0, 354.0, 28.0, 43.0)]
	stage.set_pills(rects, PackedFloat32Array([1.0, 0.0]), PackedInt32Array([0, 1]),
		PackedFloat32Array([1.0, 1.0]), PackedInt32Array([lit_key, dark_key]))
	var before: float = stage.pill_act(lit_key)
	assert_near(before, 1.0, "the lit pill sends its full light")
	var none: Array[Rect2] = []
	stage.set_pills(none, PackedFloat32Array(), PackedInt32Array(), PackedFloat32Array(), PackedInt32Array())
	assert_eq(stage.ghost_count(), 1, "the lit pill stays as a ghost; the dark one leaves at once")
	assert_eq(stage.pill_act(dark_key), -1.0, "the dark pill is gone")
	assert_near(stage.pill_act(lit_key), before, "no light is cut on the frame of the removal")
	var dt: float = 1.0 / 60.0
	var most: float = dt / UiStyle.LIGHT_EASE_MIN + 0.000001
	var last: float = before
	var frames: int = 0
	while frames < 200 and stage.ghost_count() > 0:
		stage.step(dt)
		var now: float = maxf(stage.pill_act(lit_key), 0.0)
		assert_true(last - now <= most, "frame %d: the ghost's light falls no faster than LIGHT_EASE_MIN (%.3f -> %.3f)" % [frames, last, now])
		last = now
		frames += 1
	assert_eq(stage.ghost_count(), 0, "the ghost is dropped")
	assert_true(frames >= roundi(StageLight.FALL_SECONDS / dt) - 1, "over FALL_SECONDS (%d frames)" % frames)
	# No key: no identity, so no ghost.
	stage.set_pills(rects, PackedFloat32Array([1.0, 1.0]), PackedInt32Array([0, 1]))
	stage.set_pills(none, PackedFloat32Array(), PackedInt32Array())
	assert_eq(stage.ghost_count(), 0, "pills given without keys leave no ghost")
	stage.free()


## Only the lights moved: set_pill_levels() updates the kept pills in place
## (the same dictionaries, no new set_pills()).
func test_stage_pill_levels_in_place() -> void:
	var stage: EntropyBackdrop = EntropyBackdrop.new()
	stage.set_graphics(LookLevel.FULL)
	var rects: Array[Rect2] = [Rect2(0.0, 0.0, 28.0, 43.0), Rect2(50.0, 0.0, 28.0, 43.0)]
	var keys: PackedInt32Array = PackedInt32Array([EntropyBackdrop.pill_key(Vector2i(0, 0)), EntropyBackdrop.pill_key(Vector2i(1, 0))])
	stage.set_pills(rects, PackedFloat32Array([0.0, 0.0]), PackedInt32Array([0, 1]), PackedFloat32Array([1.0, 1.0]), keys)
	var sets: int = stage.pill_set_count()
	var first: Dictionary = stage.stage_pills()[0]
	stage.set_pill_levels(PackedFloat32Array([0.5, 1.0]), PackedFloat32Array([1.0, 0.25]))
	assert_eq(stage.pill_set_count(), sets, "no new set of pills")
	assert_true(is_same(stage.stage_pills()[0], first), "the same pill entries, updated in place")
	assert_near(stage.pill_act(keys[0]), 0.5, "the first pill's light (smoothstep of 0.5)")
	assert_near(stage.pill_act(keys[1]), 0.25, "the second pill's light times its weight")
	stage.free()


func test_stage_grain_steps_at_full_only() -> void:
	var stage: EntropyBackdrop = EntropyBackdrop.new()
	stage.set_graphics(LookLevel.FULL)
	assert_true(stage.grain_shown() and stage.grain_steps(), "Full: the grain shows and steps")
	var changes: int = 0
	var last: int = stage.grain_value()
	for i: int in 120:
		stage.step(1.0 / 60.0)
		if stage.grain_value() != last:
			changes += 1
			last = stage.grain_value()
	assert_true(changes >= 27 and changes <= 29, "14 steps a second at Full (%d in 2 s)" % changes)
	assert_eq(EntropyBackdrop.grain_step_at(1.0), 14, "the step after one second")
	for level: StringName in [LookLevel.REDUCED, LookLevel.LIGHT]:
		stage.set_graphics(level)
		var held: int = stage.grain_value()
		for i: int in 120:
			stage.step(1.0 / 60.0)
		assert_eq(stage.grain_value(), held, "%s: the grain stands still where it was" % level)
		assert_true(stage.grain_shown() and not stage.grain_steps(), "%s: the grain is shown and still" % level)
	stage.set_graphics(LookLevel.CONTRAST)
	assert_false(stage.grain_shown(), "high contrast: no grain")
	stage.free()


func test_stage_eases_into_and_out_of_high_contrast() -> void:
	var stage: EntropyBackdrop = EntropyBackdrop.new()
	stage.set_graphics(LookLevel.FULL)
	assert_near(stage.flat_level(), 0.0, "the stage, not the flat ground")
	assert_near(stage.operator_gate(), 1.0, "Full: the operators light the stage")
	stage.set_graphics(LookLevel.CONTRAST)
	var dt: float = 1.0 / 60.0
	var most: float = dt / UiStyle.LIGHT_EASE_MIN + 0.000001
	var last_flat: float = stage.flat_level()
	var last_gate: float = stage.operator_gate()
	var frames: int = 0
	while frames < 200 and (stage.flat_level() < 1.0 or stage.operator_gate() > 0.0):
		stage.step(dt)
		assert_true(absf(stage.flat_level() - last_flat) <= most and absf(stage.operator_gate() - last_gate) <= most,
			"frame %d: no level changes faster than over LIGHT_EASE_MIN" % frames)
		last_flat = stage.flat_level()
		last_gate = stage.operator_gate()
		frames += 1
	assert_true(frames >= roundi(StageLight.FALL_SECONDS / dt) - 1, "into high contrast over 0.8 s (%d frames)" % frames)
	assert_near(stage.flat_level(), 1.0, "flat bg.base in high contrast")
	stage.set_graphics(LookLevel.LIGHT)
	frames = 0
	while frames < 200 and stage.flat_level() > 0.0:
		stage.step(dt)
		frames += 1
	assert_true(frames >= roundi(StageLight.RISE_SECONDS / dt) - 1, "back over 0.5 s (%d frames)" % frames)
	assert_near(stage.operator_gate(), 0.0, "Light: the stage does no work per operator")
	stage.free()


func test_stage_reflection_needs_full_landscape_and_room() -> void:
	var stage: EntropyBackdrop = EntropyBackdrop.new()
	stage.set_graphics(LookLevel.FULL)
	stage.set_floor(400.0, 50.0, 100.0)
	assert_true(stage.reflection_wanted(), "Full, a floor and two cells of room")
	stage.set_floor(400.0, 50.0, 20.0)
	assert_false(stage.reflection_wanted(), "less than half a cell of room")
	stage.set_floor(EntropyBackdrop.NO_FLOOR, 50.0, 300.0)
	assert_false(stage.reflection_wanted(), "no floor (upright)")
	stage.set_floor(400.0, 50.0, 100.0)
	for level: StringName in [LookLevel.LIGHT, LookLevel.REDUCED, LookLevel.CONTRAST]:
		stage.set_graphics(level)
		assert_false(stage.reflection_wanted(), "%s: no reflection" % level)
	stage.set_graphics(LookLevel.FULL)
	var last: float = stage.reflection_level()
	for i: int in 60:
		stage.step(1.0 / 60.0)
		assert_true(stage.reflection_level() - last <= 1.0 / 60.0 / UiStyle.LIGHT_EASE_MIN + 0.000001, "the reflection eases in")
		last = stage.reflection_level()
	assert_near(stage.reflection_level(), 1.0, "and arrives")
	stage.free()


func test_film_layer_eases_out_for_high_contrast() -> void:
	var film: FilmLayer = FilmLayer.new()
	film.set_graphics(LookLevel.REDUCED)
	assert_near(film.level(), 1.0, "reduced motion: the film stays")
	assert_true(film.visible)
	film.set_graphics(LookLevel.CONTRAST)
	var dt: float = 1.0 / 60.0
	var last: float = film.level()
	var frames: int = 0
	while frames < 200 and film.level() > 0.0:
		film.step(dt)
		assert_true(last - film.level() <= dt / UiStyle.LIGHT_EASE_MIN + 0.000001, "frame %d: never cut" % frames)
		last = film.level()
		frames += 1
	assert_true(frames >= roundi(StageLight.FALL_SECONDS / dt) - 1, "out over 0.8 s (%d frames)" % frames)
	assert_false(film.visible, "hidden once out")
	film.set_graphics(LookLevel.FULL)
	film.step(dt)
	assert_true(film.visible and film.level() > 0.0 and film.level() <= dt / StageLight.RISE_SECONDS + 0.000001, "back in, softly")
	assert_eq(FilmLayer.baked_scale(1.0), 1)
	assert_eq(FilmLayer.baked_scale(1.5), 2)
	assert_eq(FilmLayer.baked_scale(2.0), 2)
	assert_eq(FilmLayer.baked_scale(4.0), 3, "the largest baked tile")
	film.free()


func test_pill_box_follows_the_facing() -> void:
	var cell: Rect2 = Rect2(Vector2(10.0, 20.0), Vector2(100.0, 100.0))
	var up: Rect2 = OperatorView.pill_box(cell, GameTypes.DIR_UP)
	var right: Rect2 = OperatorView.pill_box(cell, GameTypes.DIR_RIGHT)
	assert_near(up.size.y, 86.0, "standing: PILL_LENGTH tall")
	assert_near(up.size.x, 100.0 * OperatorView.PILL_WIDTH, "and PILL_WIDTH wide")
	assert_near(OperatorView.PILL_WIDTH / OperatorView.PILL_LENGTH, 0.625, "the page's 1 : 1.6")
	assert_near(right.size.x, 86.0, "lying: PILL_LENGTH wide")
	assert_true(up.get_center().is_equal_approx(cell.get_center()) and right.get_center().is_equal_approx(cell.get_center()), "centred")
	for dir: Vector2i in [GameTypes.DIR_UP, GameTypes.DIR_RIGHT, GameTypes.DIR_DOWN, GameTypes.DIR_LEFT]:
		var box: Rect2 = OperatorView.pill_box(cell, dir)
		var points: PackedVector2Array = OperatorView.pill_points(cell, dir)
		var bounds: Rect2 = Rect2(points[0], Vector2.ZERO)
		for point: Vector2 in points:
			bounds = bounds.expand(point)
		assert_true(bounds.grow(0.01).encloses(box) and box.grow(0.01).encloses(bounds), "%s: the box of the drawn capsule" % dir)


# ----------------------------------------------------------------------------
# What operators show on the bead (spec 15.33, plan T8a)
# ----------------------------------------------------------------------------

func _log_spawn(id: int, type: int, density: int, pos: Vector2i, state: int = DRIFTING) -> Dictionary:
	return {"t": &"spawn", "id": id, "type": type, "density": density, "state": state, "pos": pos, "dir": RIGHT, "source_index": 0}


func _log_move(id: int, from: Vector2i, to: Vector2i) -> Dictionary:
	return {"t": &"move", "id": id, "from": from, "to": to, "path": [to]}


func _log_snap(id: int, type: int, density: int, state: int, pos: Vector2i) -> Dictionary:
	return {"id": id, "type": type, "density": density, "state": state, "pos": pos, "dir": RIGHT, "chain": PackedInt32Array(), "speed": 1, "source_index": 0}


func _log_operate(pos: Vector2i, op: int, kind: StringName, inputs: Array[int], removed: Array[int], outputs: Array[Dictionary], actions: Array[Dictionary]) -> Dictionary:
	return {"t": &"operate", "pos": pos, "op": op, "dir": RIGHT, "kind": kind, "inputs": inputs, "removed": removed, "outputs": outputs, "actions": actions}


func _log_result(steps: Array) -> TurnResult:
	var turn: TurnResult = TurnResult.new()
	turn.steps = steps
	turn.step_count = steps.size() - 1
	return turn


## A Resonance 4 refined by a Tide at (1,0) on step 1, which then runs free
## and leaves the grid on step 4.
func _free_turn() -> TurnResult:
	return _log_result([
		[_log_spawn(1, 2, 4, Vector2i(0, 0))],
		[_log_move(1, Vector2i(0, 0), Vector2i(1, 0)), _log_operate(Vector2i(1, 0), GameTypes.OpType.SUBTRACTOR, &"refine", [1], [], [_log_snap(1, 2, 4, REFINED, Vector2i(1, 0))], [{"kind": &"refine", "inputs": [1], "outputs": [1]}])],
		[_log_move(1, Vector2i(1, 0), Vector2i(2, 0))],
		[_log_move(1, Vector2i(2, 0), Vector2i(3, 0))],
		[_log_move(1, Vector2i(3, 0), Vector2i(4, 0)), {"t": &"lost", "id": 1, "pos": Vector2i(4, 0), "reason": &"exit"}],
	])


## Kin at (1,0): Amplitude 3 + 4 merge to 7 (Dense), which goes straight
## into a Tide at (2,0) (collapse to 4, Refined) and is collected at (3,0).
func _chained_turn() -> TurnResult:
	return _log_result([
		[_log_spawn(1, 0, 3, Vector2i(0, 0)), _log_spawn(2, 0, 4, Vector2i(0, 0))],
		[
			_log_move(1, Vector2i(0, 0), Vector2i(1, 0)), _log_move(2, Vector2i(0, 0), Vector2i(1, 0)),
			_log_operate(Vector2i(1, 0), GameTypes.OpType.ADDER, &"merge", [1, 2], [1, 2],
				[_log_snap(5, 0, 7, DENSE, Vector2i(1, 0))], [{"kind": &"merge", "inputs": [1, 2], "outputs": [5], "discarded": 0}]),
		],
		[
			_log_move(5, Vector2i(1, 0), Vector2i(2, 0)),
			_log_operate(Vector2i(2, 0), GameTypes.OpType.SUBTRACTOR, &"collapse", [5], [],
				[_log_snap(5, 0, 4, REFINED, Vector2i(2, 0))], [{"kind": &"collapse", "inputs": [5], "outputs": [5]}]),
		],
		[
			_log_move(5, Vector2i(2, 0), Vector2i(3, 0)),
			{"t": &"collect", "id": 5, "pos": Vector2i(3, 0), "zone_index": 0, "points": 150, "density": 4, "refined": true, "type": 0},
		],
	])


## A Prism at (1,0) splits a Frequency 6 into three of density 2 (ids 2, 3,
## 4; the middle one takes the next type), which run on.
func _split_turn() -> TurnResult:
	var fragmented: int = GameTypes.ParticleState.FRAGMENTED
	return _log_result([
		[_log_spawn(1, 1, 6, Vector2i(0, 0))],
		[
			_log_move(1, Vector2i(0, 0), Vector2i(1, 0)),
			_log_operate(Vector2i(1, 0), GameTypes.OpType.DIVIDER, &"fragment", [1], [1],
				[_log_snap(2, 1, 2, fragmented, Vector2i(1, 0)), _log_snap(3, 2, 2, fragmented, Vector2i(1, 0)), _log_snap(4, 1, 2, fragmented, Vector2i(1, 0))],
				[{"kind": &"fragment", "inputs": [1], "outputs": [2, 3, 4]}]),
		],
		[_log_move(2, Vector2i(1, 0), Vector2i(2, 0)), _log_move(3, Vector2i(1, 0), Vector2i(2, 0)), _log_move(4, Vector2i(1, 0), Vector2i(2, 0))],
		[_log_move(2, Vector2i(2, 0), Vector2i(3, 0)), _log_move(3, Vector2i(2, 0), Vector2i(3, 0)), _log_move(4, Vector2i(2, 0), Vector2i(3, 0))],
	])


func test_a_breathing_bead_keeps_one_drawing() -> void:
	# A density 1 Excited bead on a 32 px cell (a portrait board) breathes
	# across TINY_BELOW: its detail and its tiles must not switch with it.
	var particle: Particle = Particle.new()
	particle.cell_size = 32.0
	particle.density = 1
	particle.state = GameTypes.ParticleState.EXCITED
	var lowest: float = INF
	var highest: float = 0.0
	var details: Dictionary[int, bool] = {}
	var drawings: Dictionary[String, bool] = {}
	for i: int in 60:
		particle._phase = TAU / 14.0 * float(i) / 60.0
		var radii: Vector2 = particle.bead_radii()
		lowest = minf(lowest, radii.x)
		highest = maxf(highest, radii.x)
		assert_near(radii.y, Particle.radius_for(1, 32.0), "the steady radius has no pulse")
		var detail: int = Particle.bead_detail(radii.y)
		details[detail] = true
		var quads: Particle.Quads = Particle.Quads.new()
		Particle.bead_quads(quads, Vector2.ZERO, radii.x, particle.type, particle.state, 1.0, Vector2.RIGHT, detail, LookLevel.FULL, 1, true, 1.0, Color(0.0, 0.0, 0.0, 0.0), radii.y)
		drawings["%d %s" % [quads.count(), str(quads.uvs)]] = true
	assert_true(lowest < Particle.TINY_BELOW and highest > Particle.TINY_BELOW, "the breath crosses the threshold (%.2f-%.2f px)" % [lowest, highest])
	assert_eq(details.size(), 1, "one detail through the breath")
	assert_eq(drawings.size(), 1, "the same quads and tiles through the breath")
	particle.free()


func test_look_values_are_neutral_by_default_and_only_drawn() -> void:
	var particle: Particle = Particle.new()
	particle.density = 7
	particle.state = DENSE
	assert_true(particle.look_is_neutral(), "a new particle has neutral looks")
	assert_eq(particle.digit_label(), "7")
	particle.set_look(0.8, 3, 0.5, Color.RED, 0.25, Vector2(4.0, 0.0))
	assert_false(particle.look_is_neutral())
	assert_eq(particle.digit_label(), "3", "the counting digit is drawn")
	assert_eq(particle.density, 7, "the real density is untouched")
	assert_eq(particle.describe(), GameTypes.describe_particle(particle.type, 7, DENSE), "describe() tells the real particle")
	assert_near(particle.radius(), Particle.radius_for(7, particle.cell_size), "radius() is the real one")
	particle.wireframe = true
	assert_eq(particle.digit_label(), "7", "the wireframe writes the real density")
	particle.wireframe = false
	particle.show_digit = false
	assert_eq(particle.digit_label(), "", "a hidden digit stays hidden")
	particle.clear_look()
	assert_true(particle.look_is_neutral(), "clear_look() puts them back")
	particle.free()


func test_digit_fades_in_the_glass() -> void:
	# Particles polish: under the pill's sign a digit made the cell hard to
	# read. Outside the glass it is whole, half way in it is still read, and
	# deep in the glass only the sign is.
	assert_near(Particle.glass_digit_alpha(0.0), 1.0, "outside: whole")
	assert_near(Particle.glass_digit_alpha(Particle.GLASS_DIGIT_FROM), lerpf(1.0, Particle.GLASS_ALPHA, Particle.GLASS_DIGIT_FROM), "until it fades: the bead's own alpha")
	assert_near(Particle.glass_digit_alpha(Particle.GLASS_DIGIT_GONE), 0.0, "deep in: gone")
	assert_near(Particle.glass_digit_alpha(1.0), 0.0, "in the glass: gone")
	var before: float = 2.0
	for step: int in 21:
		var alpha: float = Particle.glass_digit_alpha(float(step) / 20.0)
		assert_true(alpha <= before + 0.000001, "it only fades as the bead goes in (%d)" % step)
		before = alpha
	assert_near(Particle.glass_digit_alpha(-1.0), 1.0, "clamped")


func test_digit_and_sign_take_turns_in_the_glass() -> void:
	# Phone audit #212: a digit under the pill's sign read as neither.
	var most: float = 0.0
	for step: int in 101:
		var inside: float = float(step) / 100.0
		assert_near(Particle.glass_digit_alpha(inside) * Particle.glass_sign_alpha(inside), 0.0, "never both (immerse %.2f)" % inside)
		assert_true(Particle.glass_sign_alpha(inside) >= most - 0.000001, "the sign only rises as the bead goes in")
		most = Particle.glass_sign_alpha(inside)
	assert_near(Particle.glass_sign_alpha(0.0), 0.0)
	assert_near(Particle.glass_sign_alpha(1.0), 1.0, "in the glass the sign reads alone")


func test_what_an_operator_made_stands_whole_over_it() -> void:
	# Phone audit #212: the outputs came out of the glass over 1.35 steps, so
	# they left the operator under its sign and glow. Now they are out of it
	# GLASS_OUT_STEPS after the landing, still on the operator's cell (the
	# next slide starts 0.4 step after it), with the size and the mark still
	# easing.
	assert_true(ReplayLooks.GLASS_OUT_STEPS < 1.0 - GameBoard.MOVE_FRACTION, "before they leave the cell")
	for turn: TurnResult in [_free_turn(), _chained_turn(), _split_turn()]:
		var plan: OperatorEffectPlan = OperatorEffectPlan.build(turn)
		var looks: ReplayLooks = ReplayLooks.new()
		looks.begin(plan, null, GameBoard.MOVE_FRACTION)
		for entry: Dictionary in plan.entries:
			var step: int = entry["step"]
			var at: Dictionary = looks.values(step, GameBoard.MOVE_FRACTION, true)
			var out: Dictionary = looks.values(step, GameBoard.MOVE_FRACTION + ReplayLooks.GLASS_OUT_STEPS, true)
			var before: float = 1.0
			for tick: int in 7:
				var now: Dictionary = looks.values(step, GameBoard.MOVE_FRACTION + ReplayLooks.GLASS_OUT_STEPS * float(tick) / 6.0, true)
				for part: Dictionary in entry["parts"]:
					for record: Dictionary in part["outputs"]:
						var id: int = record["id"]
						assert_true(float(now[id]["immerse"]) <= before + 0.000001, "%s: it only comes out" % entry["key"])
						before = maxf(0.0, now[id]["immerse"])
			for part: Dictionary in entry["parts"]:
				for record: Dictionary in part["outputs"]:
					var id: int = record["id"]
					assert_near(at[id]["immerse"], 1.0, "%s: in the glass at the landing" % entry["key"])
					assert_near(out[id]["immerse"], 0.0, "%s: whole over the sign" % entry["key"])
					assert_true(float(out[id]["mark"]) < 1.0, "%s: its mark still grows" % entry["key"])


func test_bead_in_the_glass_fits_the_pill() -> void:
	var cell: float = 64.0
	for density: int in range(1, GameTypes.MAX_DENSITY + 1):
		for count: int in [1, 2, 4, 12]:
			for look_scale: float in [0.6, 1.0, 1.6]:
				var drawn: float = Particle.radius_for(density, cell) * ParticleSpawner.stack_scale(count).x * look_scale
				assert_near(Particle.glass_scale(drawn, cell, 0.0), 1.0, "outside the glass the bead keeps its size")
				var inside: float = drawn * Particle.glass_scale(drawn, cell, 1.0)
				assert_true(inside * 2.0 <= OperatorView.PILL_WIDTH * cell, "density %d x%d x%.1f: %.1f px across in a pill %.1f px wide" % [density, count, look_scale, inside * 2.0, OperatorView.PILL_WIDTH * cell])
				assert_true(inside <= drawn * Particle.GLASS_FIT_MAX + 0.001, "it always shrinks a little")
				var half: float = Particle.glass_scale(drawn, cell, 0.5)
				assert_true(half < 1.0 and half > Particle.glass_scale(drawn, cell, 1.0), "half way in is in between")
	assert_true(Particle.GLASS_FIT_CELL * 2.0 < OperatorView.PILL_WIDTH, "the glass radius is inside the pill's width")


func test_state_mark_eases_in() -> void:
	var blue: int = GameTypes.ParticleType.BLUE
	var plain: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(plain, Vector2(50.0, 50.0), 20.0, blue, DRIFTING, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL)
	# Dense (a halo quad first, then RIM, BODY, SHEEN): the rim is clear and
	# the body is the Drifting one at mark 0.
	var dense: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(dense, Vector2(50.0, 50.0), 20.0, blue, DENSE, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 0, true, 0.0)
	assert_eq(dense.layers[0], Particle.LAYER_LIGHT, "the halo is the first quad")
	assert_eq(dense.count_in(Particle.LAYER_BEAD), 3, "the quads stay: RIM, BODY, SHEEN")
	assert_near(dense.colors[4].a, 0.0, "no rim at mark 0")
	assert_true(dense.colors[8].is_equal_approx(plain.colors[0]), "the body is not darker yet")
	var half: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(half, Vector2(50.0, 50.0), 20.0, blue, DENSE, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 0, true, 0.5)
	assert_near(half.colors[4].a, 0.5, "half a rim at mark 0.5")
	var whole: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(whole, Vector2(50.0, 50.0), 20.0, blue, DENSE, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL)
	assert_near(whole.colors[4].a, 1.0, "the whole rim by default")
	assert_true(whole.colors[8].is_equal_approx(Particle.body_tint(ThemePalette.particle_color(blue), DENSE)), "and the darker body")
	# Refined: the facets by alpha.
	var refined: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(refined, Vector2(50.0, 50.0), 20.0, blue, REFINED, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 0, true, 0.25)
	assert_near(refined.colors[8].a, 0.25, "the facets at a quarter")
	# Excited: the droplets by alpha, none at 0.
	assert_eq(_bead_counts(20.0, GameTypes.ParticleState.EXCITED, LookLevel.FULL)[1], 4)
	var excited: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(excited, Vector2(50.0, 50.0), 20.0, blue, GameTypes.ParticleState.EXCITED, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 0, true, 0.0)
	assert_eq(excited.count_in(Particle.LAYER_BEAD), 2, "no droplets at mark 0")
	# Fragmented: at mark 0 the four quarters make the whole tile.
	var joined: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(joined, Vector2(50.0, 50.0), 20.0, blue, GameTypes.ParticleState.FRAGMENTED, 1.0, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 0, true, 0.0)
	assert_eq(joined.count_in(Particle.LAYER_BEAD), 8)
	assert_true(joined.points[0].is_equal_approx(plain.points[0]), "the first quarter starts at the tile's corner")
	assert_true(joined.points[2].is_equal_approx(Vector2(50.0, 50.0)), "and ends at its centre")
	assert_true(joined.points[14].is_equal_approx(plain.points[2]), "the last quarter ends at the tile's far corner")
	# In the glass: the body leans to the operator colour, the halo does not.
	var glass: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(glass, Vector2(50.0, 50.0), 20.0, blue, DRIFTING, 0.55, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 9, true, 1.0, Color(1.0, 0.0, 0.0, 0.5))
	var halo: Particle.Quads = Particle.Quads.new()
	Particle.bead_quads(halo, Vector2(50.0, 50.0), 20.0, blue, DRIFTING, 0.55, Vector2.RIGHT, Particle.DETAIL_FULL, LookLevel.FULL, 9)
	assert_true(glass.colors[0].is_equal_approx(halo.colors[0]), "the halo keeps the particle's colour")
	assert_true(glass.colors[4].r > halo.colors[4].r, "the body leans to the glass colour")
	assert_near(glass.colors[4].a, 0.55, "at the alpha asked for")


## A spawner outside the tree with the particles of a log's first step.
func _looks_layer(turn: TurnResult) -> ParticleSpawner:
	var layer: ParticleSpawner = ParticleSpawner.new()
	var first: Array = turn.steps[0]
	for event: Dictionary in first:
		layer.spawn(event)
	return layer


func test_replay_looks_are_neutral_outside_the_window() -> void:
	var turn: TurnResult = _free_turn()
	var layer: ParticleSpawner = _looks_layer(turn)
	var particle: Particle = layer.get_particle(1)
	var looks: ReplayLooks = ReplayLooks.new()
	looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
	looks.start_step(0)
	looks.frame(0, 0.9, true)
	assert_true(particle.look_is_neutral(), "nothing on the step before")
	looks.start_step(1)
	looks.frame(1, GameBoard.MOVE_FRACTION - OperatorEffectPlan.IN_STEPS - 0.02, false)
	assert_true(particle.look_is_neutral() and layer.signs().is_empty(), "nothing before In")
	looks.frame(1, GameBoard.MOVE_FRACTION - OperatorEffectPlan.IN_STEPS * 0.5, false)
	assert_true(particle.immerse > 0.0 and particle.immerse < 1.0, "going into the glass (%.2f)" % particle.immerse)
	assert_near(particle.mark, 1.0, "nothing else changes on the way in")
	assert_eq(particle.shown_density, -1)
	assert_true(layer.signs().is_empty(), "no sign while the bead's centre is not on the operator's cell yet")
	particle.position = layer.cell_center(Vector2i(1, 0)) - Vector2(layer.cell_size * 0.2, 0.0)
	looks.frame(1, GameBoard.MOVE_FRACTION - OperatorEffectPlan.IN_STEPS * 0.5, false)
	assert_eq(layer.signs().size(), 1, "the sign is drawn over the bead")
	var sign: Dictionary = layer.signs()[0]
	assert_eq(sign["cell"], Vector2i(1, 0))
	assert_eq(sign["op"], GameTypes.OpType.SUBTRACTOR)
	assert_eq(sign["dir"], RIGHT)
	assert_near(sign["alpha"], Particle.glass_sign_alpha(particle.immerse), "it rises once the bead's digit has gone")
	assert_true(particle.immerse_color.is_equal_approx(ThemePalette.operator_color(GameTypes.OpType.SUBTRACTOR)), "tinted by the operator colour")
	# The landing: the board applies the output, then the looks.
	particle.apply_snapshot(turn.steps[1][1]["outputs"][0])
	particle.position = layer.cell_center(Vector2i(1, 0))
	looks.land_step(1)
	looks.frame(1, GameBoard.MOVE_FRACTION, true)
	assert_near(particle.immerse, 1.0, "in the glass at the landing")
	assert_near(particle.mark, 0.0, "the facets have not grown yet")
	assert_eq(particle.shown_density, -1, "a refine does not count")
	assert_eq(layer.signs().size(), 1)
	looks.start_step(2)
	particle.position = layer.cell_center(Vector2i(2, 0))
	looks.frame(2, 0.2, false)
	assert_true(particle.mark > 0.0 and particle.mark < 1.0, "its mark is still growing")
	assert_near(particle.immerse, 0.0, "it left the glass long ago (GLASS_OUT_STEPS)")
	assert_true(layer.signs().is_empty(), "a bead that has slid on covers no sign")
	var last: float = GameBoard.MOVE_FRACTION + OperatorEffectPlan.OUT_STEPS
	looks.frame(2, last - 1.0 - 0.01, true)
	assert_false(particle.look_is_neutral(), "still changing just before Out ends")
	looks.frame(2, last - 1.0 + 0.01, true)
	assert_true(particle.look_is_neutral() and layer.signs().is_empty(), "neutral after Out")
	# finish() from the middle of a window.
	looks.frame(1, GameBoard.MOVE_FRACTION, true)
	assert_false(particle.look_is_neutral())
	looks.finish()
	assert_true(particle.look_is_neutral() and layer.signs().is_empty(), "neutral after finish()")
	looks.frame(1, GameBoard.MOVE_FRACTION, true)
	assert_true(particle.look_is_neutral(), "and nothing after it")
	layer.free()


func test_reduced_motion_keeps_the_beads_still_in_high_contrast_too() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	var turn: TurnResult = _free_turn()
	# [high contrast, reduced motion, looks shown]
	for mode: Array in [[false, false, true], [true, false, true], [false, true, false], [true, true, false]]:
		node.set(&"high_contrast_mode", mode[0])
		node.set(&"reduced_motion", mode[1])
		var layer: ParticleSpawner = _looks_layer(turn)
		var particle: Particle = layer.get_particle(1)
		var looks: ReplayLooks = ReplayLooks.new()
		looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
		particle.apply_snapshot(turn.steps[1][1]["outputs"][0])
		particle.position = layer.cell_center(Vector2i(1, 0))
		looks.land_step(1)
		looks.frame(1, GameBoard.MOVE_FRACTION, true)
		var label: String = "contrast %s, reduced %s" % [mode[0], mode[1]]
		assert_eq(not particle.look_is_neutral(), mode[2], "%s: the bead's look" % label)
		assert_eq(not layer.signs().is_empty(), mode[2], "%s: the sign over it" % label)
		looks.finish()
		layer.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)


func test_chained_look_window_ends_on_the_next_landing() -> void:
	var turn: TurnResult = _chained_turn()
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(turn)
	var looks: ReplayLooks = ReplayLooks.new()
	looks.begin(plan, null, GameBoard.MOVE_FRACTION)
	var land: float = GameBoard.MOVE_FRACTION
	# The merge counts through real partial sums and grows from its largest input.
	var at_landing: Dictionary = looks.values(1, land, true)
	assert_true(at_landing.has(5) and not at_landing.has(1), "the output, not the removed inputs")
	assert_eq(at_landing[5]["density"], 3, "the count starts on the first input")
	assert_near(at_landing[5]["scale"], Particle.radius_for(4, 1.0) / Particle.radius_for(7, 1.0), "the size of the largest input")
	assert_near(at_landing[5]["immerse"], 1.0)
	assert_near(at_landing[5]["mark"], 0.0)
	for fraction: float in [land, 0.8, 0.99]:
		var shown: int = looks.values(1, fraction, true)[5]["density"]
		assert_true(shown == -1 or (shown >= 3 and shown <= 7), "never above the real 7 (%d)" % shown)
	assert_eq(looks.values(2, land + OperatorEffectPlan.COUNT_STEPS - 1.0, false)[5]["density"], -1, "the real digit from COUNT_STEPS on")
	# Just before the next landing both operators hold it: still not whole
	# from the Kin, going into the Tide.
	var before: Dictionary = looks.values(2, land - 0.001, false)[5]
	assert_true(before["mark"] < 1.0 and before["mark"] > 0.9, "the Kin's change is almost done (%.3f)" % before["mark"])
	assert_near(before["immerse"], 1.0, "in the Tide's glass", 0.01)
	assert_eq(before["op"], GameTypes.OpType.SUBTRACTOR, "under the Tide's sign")
	assert_eq(before["cell"], Vector2i(2, 0))
	# On the landing the Kin's window is over: only the Tide's values.
	var after: Dictionary = looks.values(2, land, true)[5]
	assert_near(after["mark"], 0.0, "the Tide's mark starts")
	assert_eq(after["density"], 7, "the collapse counts down from 7")
	assert_near(after["scale"], Particle.radius_for(7, 1.0) / Particle.radius_for(4, 1.0), "from the old size")
	assert_eq(looks.values(3, land - OperatorEffectPlan.IN_STEPS, false).get(5, {}).get("density", -1), -1)
	assert_true(looks.values(3, land, true).is_empty(), "the Tide's window ends on the collect")
	assert_true(looks.values(0, 0.5, true).is_empty(), "nothing before the first operator")
	# In: the inputs go into the glass, nothing else.
	var going_in: Dictionary = looks.values(1, land - OperatorEffectPlan.IN_STEPS * 0.5, false)
	assert_true(going_in.has(1) and going_in.has(2) and not going_in.has(5))
	assert_near(going_in[1]["scale"], 1.0)
	assert_near(going_in[1]["mark"], 1.0)
	assert_true(going_in[1]["immerse"] > 0.0 and going_in[1]["immerse"] < 1.0)


func test_split_fans_out_and_is_back_on_the_line() -> void:
	var turn: TurnResult = _split_turn()
	var layer: ParticleSpawner = _looks_layer(turn)
	var looks: ReplayLooks = ReplayLooks.new()
	looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
	var land: float = GameBoard.MOVE_FRACTION
	# The landing, as the board does it: input removed, outputs spawned and lined up.
	layer.remove(1)
	var group: Array[Particle] = []
	for snapshot: Dictionary in turn.steps[1][1]["outputs"]:
		group.append(layer.spawn(snapshot))
	layer.line_up(group)
	for particle: Particle in group:
		particle.position = layer.cell_center(particle.cell) + particle.stack_offset
	looks.land_step(1)
	looks.frame(1, land, true)
	for particle: Particle in group:
		var drawn: Vector2 = particle.position + particle.nudge
		assert_true(drawn.is_equal_approx(layer.cell_center(Vector2i(1, 0))), "particle %d starts on the pill's centre (%s)" % [particle.particle_id, particle.nudge])
		assert_eq(particle.shown_density, -1, "each in its real density from the first frame")
	# Half way: fanned out sideways, the outer two to opposite sides.
	looks.frame(1, land + OperatorEffectPlan.PLACE_STEPS * 0.5, true)
	assert_true(group[0].nudge.y * group[2].nudge.y < 0.0, "the outer two fan to opposite sides (%s, %s)" % [group[0].nudge, group[2].nudge])
	assert_near(group[1].nudge.y, 0.0, "the middle one stays on the line")
	for particle: Particle in group:
		assert_true(absf(particle.nudge.y) <= ReplayLooks.FAN_SPREAD * layer.cell_size + 0.01, "inside the fan")
	# From PLACE_STEPS on every output sits on the line, in its slot.
	looks.frame(2, land + OperatorEffectPlan.PLACE_STEPS - 1.0, false)
	for particle: Particle in group:
		assert_true(particle.nudge.is_zero_approx(), "particle %d is back on the line (%s)" % [particle.particle_id, particle.nudge])
		assert_false(particle.look_is_neutral(), "its mark still eases")
	layer.free()


# ----------------------------------------------------------------------------
# The operators' light and what is left behind (spec 15.33, plan T8b)
# ----------------------------------------------------------------------------

## A Tide at (1,0) shatters three Amplitude 1 (ids 1, 2, 3) on step 1 and
## refines nothing; nothing leaves.
func _shatter_turn() -> TurnResult:
	var actions: Array[Dictionary] = []
	for id: int in [1, 2, 3]:
		actions.append({"kind": &"shatter", "inputs": [id], "outputs": []})
	return _log_result([
		[_log_spawn(1, 0, 1, Vector2i(0, 0)), _log_spawn(2, 0, 1, Vector2i(0, 0)), _log_spawn(3, 0, 2, Vector2i(0, 0))],
		[
			_log_move(1, Vector2i(0, 0), Vector2i(1, 0)), _log_move(2, Vector2i(0, 0), Vector2i(1, 0)), _log_move(3, Vector2i(0, 0), Vector2i(1, 0)),
			_log_operate(Vector2i(1, 0), GameTypes.OpType.SUBTRACTOR, &"shatter", [1, 2, 3], [1, 2, 3], [], actions),
		],
	])


func test_each_operator_has_its_own_light() -> void:
	assert_eq(ReplayLooks.effect_kind(GameTypes.OpType.ADDER), ParticleSpawner.EFFECT_GATHER)
	assert_eq(ReplayLooks.effect_kind(GameTypes.OpType.SUBTRACTOR), ParticleSpawner.EFFECT_SHED)
	assert_eq(ReplayLooks.effect_kind(GameTypes.OpType.MULTIPLIER), ParticleSpawner.EFFECT_ECHO)
	assert_eq(ReplayLooks.effect_kind(GameTypes.OpType.DIVIDER), ParticleSpawner.EFFECT_SPLIT)
	# The split: a ray per output, in that output's own colour, fanned
	# round the way out; the line comes in from the entry side.
	var split: Dictionary = OperatorEffectPlan.build(_split_turn()).entries[0]
	var spec: Dictionary = ReplayLooks.effect_spec(split)
	var rays: Array = spec["rays"]
	assert_eq(rays.size(), 3, "a ray per output")
	assert_eq(rays[0]["color"], ThemePalette.particle_color(1))
	assert_eq(rays[1]["color"], ThemePalette.particle_color(2), "the odd output's changed type")
	assert_near((rays[1]["dir"] as Vector2).angle(), 0.0, "the middle ray goes straight out")
	assert_true((rays[0]["dir"] as Vector2).y * (rays[2]["dir"] as Vector2).y < 0.0, "the outer rays to both sides")
	for ray: Dictionary in rays:
		assert_near((ray["dir"] as Vector2).length(), 1.0)
		assert_true((ray["dir"] as Vector2).x > 0.7, "all towards the way out")
	assert_eq(spec["from"], Vector2.LEFT, "the particle came in from the left")
	# The merge: the output's colour and type, motes from where the inputs came.
	var merge: Dictionary = OperatorEffectPlan.build(_chained_turn()).entries[0]
	var gather: Dictionary = ReplayLooks.effect_spec(merge)
	assert_eq(gather["color"], ThemePalette.particle_color(0), "the halo in the particle type's colour")
	assert_eq(gather["type"], 0)
	assert_eq(gather["motes"], 2, "a mote per input, at most %d" % ReplayLooks.MOTES_MAX)
	assert_eq(gather["sides"], [Vector2.LEFT] as Array[Vector2], "from the side the inputs came from")
	var tide: Dictionary = ReplayLooks.effect_spec(OperatorEffectPlan.build(_free_turn()).entries[0])
	assert_true((tide["color"] as Color).get_luminance() > ThemePalette.operator_color(GameTypes.OpType.SUBTRACTOR).get_luminance(), "a pale halo of the operator's colour")


func test_replay_looks_start_the_operators_light() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", false)
	node.set(&"reduced_motion", false)
	var turn: TurnResult = _chained_turn()
	var plan: OperatorEffectPlan = OperatorEffectPlan.build(turn)
	var layer: ParticleSpawner = _looks_layer(turn)
	tree.root.add_child(layer)
	var looks: ReplayLooks = ReplayLooks.new()
	looks.begin(plan, layer, GameBoard.MOVE_FRACTION)
	var kin: String = plan.entries[0]["key"]
	var tide: String = plan.entries[1]["key"]
	looks.light_up("9:9", 0.5, 0.35)
	assert_eq(layer.effect_count(), 0, "no light for a key the plan does not hold")
	looks.light_up(kin, 0.5, 0.35)
	var gathers: Array[Dictionary] = layer.effects_of(ParticleSpawner.EFFECT_GATHER)
	assert_eq(gathers.size(), 1, "the Kin's light starts with its hit")
	assert_true((gathers[0]["pos"] as Vector2).is_equal_approx(layer.cell_center(Vector2i(1, 0))), "on the operator's cell")
	assert_near(float(gathers[0]["dur"]), ParticleSpawner.OPERATOR_EFFECT_SECONDS)
	assert_eq(gathers[0]["acts"][0]["key"], kin)
	looks.light_up(tide, 0.5, 0.35)
	assert_eq(layer.effects_of(ParticleSpawner.EFFECT_SHED).size(), 1)
	# The replay position sets each shape's place: steps since its landing.
	looks.frame(1, GameBoard.MOVE_FRACTION + 0.25, true)
	assert_near(float(layer.effects_of(ParticleSpawner.EFFECT_GATHER)[0]["acts"][0]["u"]), 0.25, "0.25 step after the Kin's landing")
	assert_near(float(layer.effects_of(ParticleSpawner.EFFECT_SHED)[0]["acts"][0]["u"]), -0.75, "0.75 step before the Tide's")
	# finish() leaves the lights to fall on their own.
	looks.finish()
	assert_eq(layer.effect_count(), 2, "a skip or the end cuts no light")
	layer.clear(true)
	# No light under reduced motion or in high contrast.
	for mode: Array in [[true, false], [false, true]]:
		node.set(&"high_contrast_mode", mode[0])
		node.set(&"reduced_motion", mode[1])
		looks.begin(plan, layer, GameBoard.MOVE_FRACTION)
		looks.light_up(kin, 0.5, 0.35)
		assert_eq(layer.effect_count(), 0, "no operator light with contrast %s, reduced %s" % [mode[0], mode[1]])
		looks.finish()
	layer.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)


func test_tide_leaves_remains_at_the_landing() -> void:
	var entry: Array = _theme_settings()
	var node: Node = entry[0]
	var was_contrast: bool = node.get(&"high_contrast_mode")
	var was_reduced: bool = node.get(&"reduced_motion")
	node.set(&"high_contrast_mode", false)
	node.set(&"reduced_motion", false)
	var cell: float = 64.0
	# Refine: a skin ring slips off backwards.
	var turn: TurnResult = _free_turn()
	var layer: ParticleSpawner = _looks_layer(turn)
	tree.root.add_child(layer)
	var looks: ReplayLooks = ReplayLooks.new()
	looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
	var particle: Particle = layer.get_particle(1)
	particle.position = layer.cell_center(Vector2i(1, 0))
	looks.land_step(0)
	assert_eq(layer.remains_count(), 0, "nothing where no operator acts")
	looks.land_step(1)
	assert_eq(layer.remains_count(), 1)
	var skin: Dictionary = layer.remains()[0]
	assert_eq(skin["kind"], ParticleSpawner.REMAINS_SKIN)
	assert_eq(skin["type"], 2)
	assert_true((skin["pos"] as Vector2).is_equal_approx(particle.position), "round the bead")
	assert_true((skin["drift"] as Vector2).x < 0.0 and is_zero_approx((skin["drift"] as Vector2).y), "it slips off backwards along the line")
	looks.land_step(1)
	assert_eq(layer.remains_count(), 1, "one landing, one skin")
	looks.finish()
	assert_eq(layer.remains_count(), 1, "what is left behind plays on after the replay")
	layer.free()
	# Collapse: a ghost of what was lost, floor(7 / 2) = 3, going back.
	turn = _chained_turn()
	layer = _looks_layer(turn)
	tree.root.add_child(layer)
	looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
	layer.remove(1)
	layer.remove(2)
	var merged: Particle = layer.spawn(turn.steps[2][1]["outputs"][0])
	looks.land_step(1)
	assert_eq(layer.remains_count(), 0, "a Kin leaves nothing behind")
	looks.land_step(2)
	assert_eq(layer.remains_count(), 1)
	var ghost: Dictionary = layer.remains()[0]
	assert_eq(ghost["kind"], ParticleSpawner.REMAINS_GHOST)
	assert_true((ghost["pos"] as Vector2).is_equal_approx(merged.position))
	assert_near(float(ghost["radius"]), Particle.radius_for(3, cell), "sized for the density that was lost")
	assert_near((ghost["drift"] as Vector2).x, -ReplayLooks.GHOST_BACK * cell, "0.4 cell back along the line")
	assert_eq(ghost["cell"], Vector2i(2, 0))
	layer.free()
	# Shatter: ghosts of the beads that are gone, drifting on; a stack shows
	# a few, never one per bead.
	turn = _shatter_turn()
	layer = _looks_layer(turn)
	tree.root.add_child(layer)
	looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
	layer.clear()
	looks.land_step(1)
	assert_eq(layer.remains_count(), 3, "three shattered, three ghosts")
	assert_true(ReplayLooks.GHOSTS_MAX >= 3 and ReplayLooks.GHOSTS_MAX < ParticleSpawner.REMAINS_MAX, "one act never fills the list")
	var centre: Vector2 = layer.cell_center(Vector2i(1, 0))
	for left: Dictionary in layer.remains():
		assert_eq(left["kind"], ParticleSpawner.REMAINS_GHOST)
		assert_near((left["drift"] as Vector2).x, ReplayLooks.GHOST_ON * cell, "0.35 cell on along the stream")
		assert_true(float(left["radius"]) * 2.0 <= OperatorView.PILL_WIDTH * cell, "as big as the bead was in the glass")
		assert_near((left["pos"] as Vector2).y, centre.y, "on the line")
		var from_x: float = (left["pos"] as Vector2).x - centre.x
		assert_true(absf(from_x) <= 0.5 * cell and absf(from_x + (left["drift"] as Vector2).x) <= 0.5 * cell, "it stays within half a cell of the pill")
	layer.free()
	# High contrast leaves the same things (drawn as a fading outline, no
	# fill); reduced motion leaves nothing, with high contrast or without.
	# [high contrast, reduced motion, remains]
	for mode: Array in [[true, false, 3], [false, true, 0], [true, true, 0]]:
		node.set(&"high_contrast_mode", mode[0])
		node.set(&"reduced_motion", mode[1])
		layer = _looks_layer(turn)
		tree.root.add_child(layer)
		looks.begin(OperatorEffectPlan.build(turn), layer, GameBoard.MOVE_FRACTION)
		layer.clear()
		looks.land_step(1)
		var label: String = "contrast %s, reduced %s" % [mode[0], mode[1]]
		assert_eq(layer.remains_count(), mode[2], "%s: what is left behind" % label)
		assert_eq(ParticleSpawner.remains_shown_at(LookLevel.of_settings(node), node.get(&"reduced_motion")), mode[2] > 0, "%s: drawn" % label)
		layer.free()
	_drop_theme_settings(entry, was_contrast, was_reduced)
	assert_false(ParticleSpawner.remains_outline(LookLevel.FULL), "a bead ghost at Full")
	assert_false(ParticleSpawner.remains_outline(LookLevel.LIGHT), "a bead ghost at Light")
	assert_true(ParticleSpawner.remains_outline(LookLevel.CONTRAST), "an outline in high contrast")
	var ghost_line: PackedVector2Array = ParticleSpawner.remains_outline_points({"kind": ParticleSpawner.REMAINS_GHOST, "type": 1, "radius": 10.0, "pos": Vector2(40.0, 20.0), "age": 0.0})
	assert_eq(ghost_line.size(), Particle.shape_points(GameTypes.particle_shape(1), 10.0).size() + 1, "the type's shape, closed")
	assert_true(ghost_line[0].is_equal_approx(ghost_line[ghost_line.size() - 1]), "a closed outline")


func test_drifting_has_no_tag() -> void:
	var drifting: Particle = Particle.new()
	drifting.set_static_labels(true)
	drifting.state = GameTypes.ParticleState.DRIFTING
	assert_eq(drifting.sub_label_text(), "", "a Drifting particle under reduced motion has no tag")
	var excited: Particle = Particle.new()
	excited.set_static_labels(true)
	excited.state = GameTypes.ParticleState.EXCITED
	assert_eq(excited.sub_label_text(), GameTypes.state_abbreviation(GameTypes.ParticleState.EXCITED), "an Excited one keeps its letter")
	var moving: Particle = Particle.new()
	moving.state = GameTypes.ParticleState.EXCITED
	assert_eq(moving.sub_label_text(), "", "no tag when the bead breathes")
	drifting.free()
	excited.free()
	moving.free()
