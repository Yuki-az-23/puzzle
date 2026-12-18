extends "res://tests/test_base.gd"
## LookLevel (src/ui/look/look_level.gd): the table of the look port design,
## section 8, row by row, and the order high contrast > reduced motion >
## Light > Full; and the particle rows of spec 15.33 (bead, rings, meetings).

const LookLevel := preload("res://src/ui/look/look_level.gd")

const F: StringName = LookLevel.FULL
const L: StringName = LookLevel.LIGHT
const R: StringName = LookLevel.REDUCED
const C: StringName = LookLevel.CONTRAST


class FakeSettings:
	extends RefCounted
	var graphics: StringName = &"full"
	var reduced_motion: bool = false
	var high_contrast_mode: bool = false


func test_order_contrast_reduced_light_full() -> void:
	assert_eq(LookLevel.effective(F, false, false), F)
	assert_eq(LookLevel.effective(L, false, false), L)
	assert_eq(LookLevel.effective(F, true, false), R, "reduced motion beats Full")
	assert_eq(LookLevel.effective(L, true, false), R, "reduced motion beats Light")
	assert_eq(LookLevel.effective(F, false, true), C, "high contrast beats Full")
	assert_eq(LookLevel.effective(L, true, true), C, "high contrast beats reduced motion")
	assert_eq(LookLevel.effective(&"ultra", false, false), F, "unknown reads as Full")
	assert_eq(LookLevel.GRAPHICS_DEFAULT, F, "Full is the default")
	assert_eq(LookLevel.GRAPHICS_LEVELS, [F, L] as Array[StringName])


func test_of_settings() -> void:
	var settings: FakeSettings = FakeSettings.new()
	assert_eq(LookLevel.of_settings(settings), F)
	settings.graphics = L
	assert_eq(LookLevel.of_settings(settings), L)
	settings.reduced_motion = true
	assert_eq(LookLevel.of_settings(settings), R)
	settings.high_contrast_mode = true
	assert_eq(LookLevel.of_settings(settings), C)
	assert_eq(LookLevel.of_settings(null), F, "no settings: Full")


## Each row: query -> [Full, Light, Reduced, Contrast].
func _row(query: Callable, expected: Array[bool], name: String) -> void:
	var levels: Array[StringName] = [F, L, R, C]
	for i: int in levels.size():
		assert_eq(query.call(levels[i]), expected[i], "%s at %s" % [name, levels[i]])


func test_aura_row() -> void:
	_row(LookLevel.aura_shown, [true, true, false, false], "aura shown")
	_row(LookLevel.aura_shader, [true, false, false, false], "aura shader (else texture)")


func test_grain_row() -> void:
	_row(LookLevel.grain_shown, [true, true, true, false], "grain shown (still under reduced motion)")
	_row(LookLevel.grain_steps, [true, false, false, false], "grain steps")
	_row(LookLevel.film_shown, [true, true, true, false], "film grain and vignette")


func test_reflection_wash_and_halos_rows() -> void:
	_row(LookLevel.reflection_shown, [true, false, false, false], "floor reflection")
	_row(LookLevel.wash_shown, [true, false, false, false], "tint wash")
	_row(LookLevel.halos_shown, [true, true, false, false], "Emitter breath, halos")


func test_wave_and_stage_rows() -> void:
	_row(LookLevel.wave_shader, [true, false, false, false], "wave shader (else bands)")
	_row(LookLevel.stage_shader, [true, true, true, false], "stage shader (else flat)")
	_row(LookLevel.stage_time_held, [false, false, true, false], "stage time held")
	_row(LookLevel.stage_operators, [true, false, false, false], "stage lights operators")


## Spec 15.33: glass beads everywhere but high contrast, which keeps the
## flat shape with its fill pattern.
func test_bead_row() -> void:
	_row(LookLevel.bead_shown, [true, true, true, false], "glass bead (else the flat shape)")


## Spec 15.33: 3 rings at Full, 1 at Light, none otherwise (a ring is light).
func test_rings_row() -> void:
	var levels: Array[StringName] = [F, L, R, C]
	var expected: Array[int] = [3, 1, 0, 0]
	for i: int in levels.size():
		assert_eq(LookLevel.rings_per_particle(levels[i]), expected[i],
			"rings per particle at %s" % levels[i])
	assert_eq(LookLevel.rings_per_particle(F), LookLevel.RINGS_FULL)
	assert_eq(LookLevel.rings_per_particle(L), LookLevel.RINGS_LIGHT)
	assert_true(LookLevel.RINGS_LIGHT < LookLevel.RINGS_FULL, "Light draws fewer rings")
	assert_eq(LookLevel.rings_per_particle(&"ultra"), 0, "an unknown level draws no ring")


## Spec 15.33: a meeting is a thread, a tint and a ring colour at Full, the
## tint only at Light, nothing under reduced motion or in high contrast.
func test_meeting_rows() -> void:
	_row(LookLevel.meeting_thread, [true, false, false, false], "meeting thread")
	_row(LookLevel.meeting_tint, [true, true, false, false], "meeting tint")
	for level: StringName in LookLevel.LEVELS:
		if LookLevel.meeting_thread(level):
			assert_true(LookLevel.meeting_tint(level), "a thread never without the tint at %s" % level)
		if LookLevel.meeting_tint(level) or LookLevel.rings_per_particle(level) > 0:
			assert_true(LookLevel.halos_shown(level), "rings and meetings are light: only where halos are, at %s" % level)


## The guide glow on a guided level's first cell (simpler start): a breath
## at Full and Light, a steady light under reduced motion, an edge in high
## contrast.
func test_guide_glow() -> void:
	var expected: Array[StringName] = [&"breath", &"breath", &"steady", &"edge"]
	for i: int in LookLevel.LEVELS.size():
		assert_eq(LookLevel.guide_glow(LookLevel.LEVELS[i]), expected[i], "guide glow at %s" % LookLevel.LEVELS[i])
	assert_eq(LookLevel.guide_glow(&"unknown"), &"breath", "an unknown level reads as Full")


## The follow-me demo's motion (follow design 4.4): it plays at Full and
## Light and stands still under reduced motion. High contrast wins over
## reduced motion in the level, so the setting itself is asked there.
func test_follow_motion_row() -> void:
	assert_eq(LookLevel.follow_motion(F, false), LookLevel.FOLLOW_PLAY)
	assert_eq(LookLevel.follow_motion(L, false), LookLevel.FOLLOW_PLAY)
	assert_eq(LookLevel.follow_motion(R, true), LookLevel.FOLLOW_STILL)
	assert_eq(LookLevel.follow_motion(C, false), LookLevel.FOLLOW_PLAY, "high contrast alone still plays")
	assert_eq(LookLevel.follow_motion(C, true), LookLevel.FOLLOW_STILL, "high contrast with reduced motion on")
	assert_eq(LookLevel.follow_motion(R, false), LookLevel.FOLLOW_STILL, "the REDUCED level is still whatever the flag says")
	assert_eq(LookLevel.follow_motion(F, true), LookLevel.FOLLOW_STILL, "the setting alone is enough")
	assert_eq(LookLevel.follow_motion(L, true), LookLevel.FOLLOW_STILL)
	assert_eq(LookLevel.follow_motion(&"unknown", false), LookLevel.FOLLOW_PLAY, "an unknown level reads as Full")
	assert_eq(LookLevel.FOLLOW_MOTIONS, [&"play", &"still"] as Array[StringName])


## The follow-me demo's ghost pill: glass, an outline in high contrast.
func test_follow_ghost_row() -> void:
	var expected: Array[StringName] = [&"glass", &"glass", &"glass", &"outline"]
	for i: int in LookLevel.LEVELS.size():
		assert_eq(LookLevel.follow_ghost(LookLevel.LEVELS[i]), expected[i], "follow ghost at %s" % LookLevel.LEVELS[i])
	assert_eq(LookLevel.follow_ghost(&"unknown"), LookLevel.GHOST_GLASS, "an unknown level reads as Full")
	assert_eq(LookLevel.GHOST_OUTLINE, &"outline")
	assert_eq(LookLevel.FOLLOW_GHOSTS, [&"glass", &"outline"] as Array[StringName])


func test_labels() -> void:
	assert_eq(LookLevel.graphics_label(F), "Full")
	assert_eq(LookLevel.graphics_label(L), "Light")


## The title's stage (entry menu plan 1.2): living at Full, none at Light
## (the centred Quiet layout), the one still picture under reduced motion
## and in high contrast.
func test_title_stage_row() -> void:
	assert_eq(LookLevel.title_stage(F), LookLevel.TITLE_LIVING)
	assert_eq(LookLevel.title_stage(L), LookLevel.TITLE_NONE)
	assert_eq(LookLevel.title_stage(R), LookLevel.TITLE_STILL)
	assert_eq(LookLevel.title_stage(C), LookLevel.TITLE_STILL)
	assert_eq(LookLevel.title_stage(&"ultra"), LookLevel.TITLE_LIVING, "unknown reads as Full")
	assert_eq(LookLevel.TITLE_STAGES, [LookLevel.TITLE_LIVING, LookLevel.TITLE_NONE, LookLevel.TITLE_STILL] as Array[StringName])


## The Observer's forecast and ready look (first world, Parts D and E;
## GridCell FORECAST AND READY): the ready Observer's breath at Full and
## Light only (a light: off under reduced motion and in high contrast, where
## the triangle carries the meaning); the forecast's ghost arc glass, an
## outline in high contrast; the spill of too many a glow, plain under
## reduced motion, an outline in high contrast.
func test_observer_rows() -> void:
	_row(LookLevel.observer_breath, [true, true, false, false], "ready Observer's breath")
	var ghosts: Array[StringName] = [&"glass", &"glass", &"glass", &"outline"]
	var spills: Array[StringName] = [&"glow", &"glow", &"plain", &"outline"]
	for i: int in LookLevel.LEVELS.size():
		var level: StringName = LookLevel.LEVELS[i]
		assert_eq(LookLevel.observer_ghost(level), ghosts[i], "Observer ghost at %s" % level)
		assert_eq(LookLevel.observer_spill(level), spills[i], "Observer spill at %s" % level)
		if LookLevel.observer_breath(level):
			assert_true(LookLevel.halos_shown(level), "the breath is light: only where halos are, at %s" % level)
	assert_false(LookLevel.observer_breath(&"unknown"), "an unknown level does not breathe")
	assert_eq(LookLevel.observer_ghost(&"unknown"), LookLevel.GHOST_GLASS, "an unknown level reads as Full")
	assert_eq(LookLevel.observer_spill(&"unknown"), LookLevel.SPILL_GLOW, "an unknown level reads as Full")
	assert_eq(LookLevel.OBSERVER_SPILLS, [&"glow", &"plain", &"outline"] as Array[StringName])
