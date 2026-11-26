extends "res://tests/test_base.gd"
## LookLevel (src/ui/look/look_level.gd): the table of the look port design,
## section 8, row by row, and the order high contrast > reduced motion >
## Light > Full.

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


func test_labels() -> void:
	assert_eq(LookLevel.graphics_label(F), "Full")
	assert_eq(LookLevel.graphics_label(L), "Light")
