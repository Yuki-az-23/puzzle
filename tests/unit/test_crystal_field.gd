extends "res://tests/test_base.gd"
## The perfect wave's pattern and the last level's (src/ui/crystal_field.gd;
## phone audit 2026-12-22, F7): a cell's light never rises or falls faster
## than LIGHT_EASE_MIN, the pattern starts in the middle and is over when it
## said it would be, a wave too short for it has none, a cell that holds
## something gets no lines, the whole of it is a handful of draw commands,
## and what reduced motion and high contrast leave of it.
## The board's part (when it starts, that it lies under the pieces and is
## gone when planning opens) is in tests/ui/test_board_look_smoke.gd.

const CrystalField := preload("res://src/ui/crystal_field.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const STEP: float = 1.0 / 60.0


# ----------------------------------------------------------------------------
# One cell's light
# ----------------------------------------------------------------------------

func test_the_light_starts_in_the_middle() -> void:
	var cells: Vector2i = Vector2i(5, 5)
	assert_near(CrystalField.cell_delay(Vector2i(2, 2), cells), 0.0, "the middle first")
	assert_near(CrystalField.cell_delay(Vector2i(0, 0), cells), 1.0, "a corner last")
	assert_true(CrystalField.cell_delay(Vector2i(1, 2), cells) < CrystalField.cell_delay(Vector2i(0, 2), cells))
	assert_near(CrystalField.cell_delay(Vector2i.ZERO, Vector2i.ONE), 0.0, "a 1x1 grid")
	var last: int = -1
	for i: int in 11:
		var ring: int = CrystalField.ring_of(float(i) / 10.0)
		assert_true(ring >= last and ring < CrystalField.RINGS, "ring %d after %d" % [ring, last])
		last = ring
	assert_eq(CrystalField.ring_of(0.0), 0)
	assert_eq(last, CrystalField.RINGS - 1, "the corner is in the last ring")


func test_no_cell_rises_or_falls_faster_than_the_eye_may_take() -> void:
	var limit: float = STEP / UiStyle.LIGHT_EASE_MIN + 0.0001
	for kind: StringName in [CrystalField.MODE_PERFECT, CrystalField.MODE_FINALE]:
		for seconds: float in [CrystalField.LEAST_SECONDS, 1.15, CrystalField.PERFECT_SECONDS]:
			for delay: float in [0.0, 0.4, 1.0]:
				var last: float = 0.0
				var peak: float = 0.0
				var falling: bool = false
				for i: int in 140:
					var light: float = CrystalField.cell_light(kind, delay, float(i) * STEP, seconds, false)
					assert_true(absf(light - last) <= limit, "%s, %.2f s, delay %.1f: %.3f after %.3f" % [kind, seconds, delay, light, last])
					if light < last - 0.0001:
						falling = true
					assert_true(not falling or light <= last + 0.0001, "one swell, no second rise")
					peak = maxf(peak, light)
					last = light
				assert_true(peak > 0.96, "%s, %.2f s, delay %.1f: it does get lit (%.2f)" % [kind, seconds, delay, peak])
				if kind == CrystalField.MODE_PERFECT:
					assert_near(last, 0.0, "a perfect wave's light is gone")
				else:
					assert_near(last, 1.0, "the finale's stays")


func test_a_perfect_wave_is_dark_at_its_start_and_at_its_end() -> void:
	for seconds: float in [CrystalField.LEAST_SECONDS, 1.15, CrystalField.PERFECT_SECONDS]:
		for delay: float in [0.0, 0.5, 1.0]:
			assert_near(CrystalField.cell_light(CrystalField.MODE_PERFECT, delay, 0.0, seconds, false), 0.0, "dark at the start")
			assert_near(CrystalField.cell_light(CrystalField.MODE_PERFECT, delay, seconds, seconds, false), 0.0, "dark at %.2f s" % seconds)
	assert_near(CrystalField.LEAST_SECONDS, 2.0 * UiStyle.LIGHT_EASE_MIN, "one rise and one fall")


func test_reduced_motion_has_a_still_picture() -> void:
	for delay: float in [0.0, 1.0]:
		for age: float in [0.0, 0.4, 1.0]:
			assert_near(CrystalField.cell_light(CrystalField.MODE_PERFECT, delay, age, 1.3, true), 1.0, "no wave: every cell at once")
	assert_near(CrystalField.cell_light(CrystalField.MODE_NONE, 0.0, 0.5, 1.3, false), 0.0)


func test_no_fill_under_reduced_motion_or_in_high_contrast() -> void:
	for kind: StringName in [CrystalField.MODE_PERFECT, CrystalField.MODE_FINALE]:
		assert_true(CrystalField.fill_peak(kind, false, false) > 0.0, "%s: the cells fill with light" % kind)
		assert_near(CrystalField.fill_peak(kind, true, false), 0.0, "%s: reduced motion: no fill" % kind)
		assert_near(CrystalField.fill_peak(kind, false, true), 0.0, "%s: high contrast: no glow" % kind)
		assert_true(CrystalField.facet_peak(kind, false) > 0.0 and CrystalField.facet_peak(kind, true) > 0.0, "%s: its lines stay" % kind)
	assert_near(CrystalField.fill_peak(CrystalField.MODE_NONE, false, false), 0.0)
	assert_near(CrystalField.facet_peak(CrystalField.MODE_NONE, false), 0.0)


# ----------------------------------------------------------------------------
# How long it has
# ----------------------------------------------------------------------------

func test_a_wave_too_short_has_no_pattern() -> void:
	assert_near(CrystalField.seconds_for(5.0), CrystalField.PERFECT_SECONDS, "never longer than it needs")
	assert_near(CrystalField.seconds_for(1.1), 1.1, "a shorter way out when there is less time")
	assert_near(CrystalField.seconds_for(CrystalField.LEAST_SECONDS), CrystalField.LEAST_SECONDS)
	assert_near(CrystalField.seconds_for(0.99), 0.0, "no time to rise and fall: none")
	assert_near(CrystalField.seconds_for(-1.0), 0.0)


func _field() -> CrystalField:
	var field: CrystalField = CrystalField.new()
	tree.root.add_child(field)
	field.set_process(false)
	return field


func _strongest(field: CrystalField) -> float:
	var most: float = 0.0
	for node: Node in field.get_children():
		if (node as Node2D).visible:
			most = maxf(most, (node as Node2D).modulate.a)
	return most


func test_the_field_ends_when_it_said() -> void:
	var field: CrystalField = _field()
	assert_false(field.is_active())
	field.play(CrystalField.MODE_PERFECT, Vector2i(6, 4), 40.0, Color.GREEN, {}, 1.1)
	field.set_process(false)
	assert_true(field.is_active())
	assert_eq(field.get_state().get("mode"), CrystalField.MODE_PERFECT)
	assert_near(_strongest(field), 0.0, "dark at the start")
	field.step(0.55)
	assert_near(field.progress(), 0.5, "halfway", 0.01)
	assert_true(_strongest(field) > 0.9, "lit in the middle of its time (%.2f)" % _strongest(field))
	field.step(0.5)
	assert_true(field.is_active() and _strongest(field) < 0.2, "nearly gone (%.2f)" % _strongest(field))
	field.step(0.06)
	assert_false(field.is_active(), "gone after 1.1 s")
	field.play(CrystalField.MODE_PERFECT, Vector2i(6, 4), 40.0, Color.GREEN, {}, 0.4)
	assert_false(field.is_active(), "no time for it: nothing starts")
	field.free()


func test_the_finale_holds() -> void:
	var field: CrystalField = _field()
	field.play(CrystalField.MODE_FINALE, Vector2i(4, 4), 40.0, Color.GREEN)
	field.set_process(false)
	field.step(CrystalField.FINALE_SECONDS * 3.0)
	assert_true(field.is_active(), "the finale holds")
	assert_near(field.progress(), 1.0)
	assert_near(_strongest(field), 1.0, "crystallized")
	assert_true(CrystalField.FINALE_SECONDS > CrystalField.PERFECT_SECONDS)
	field.stop()
	assert_false(field.is_active())
	assert_near(_strongest(field), 0.0)
	field.free()


# ----------------------------------------------------------------------------
# What is drawn, and at what price
# ----------------------------------------------------------------------------

func test_a_cell_that_holds_something_has_no_lines() -> void:
	# A free cell's glass fills and grows its facets; where an Emitter, a
	# piece, an Observer or a Barrier stands only the light is there, so no
	# line crosses a number or a sign.
	for cell_px: float in [24.0, 47.0, 104.0]:
		var free_cell: Dictionary = CrystalField.cell_shape(cell_px, true, 0.3, 0.8, false, 0.5)
		var held: Dictionary = CrystalField.cell_shape(cell_px, false, 0.3, 0.8, false, 0.5)
		assert_true((free_cell["points"] as PackedVector2Array).size() > (held["points"] as PackedVector2Array).size(), "%d px: the lines are only in the free cell" % cell_px)
		assert_eq((free_cell["points"] as PackedVector2Array).size() % 3, 0, "a triangle list")
		var glass: Rect2 = GridCell.glass_rect(Vector2(cell_px, cell_px)).grow(0.01)
		for shape: Dictionary in [free_cell, held]:
			for point: Vector2 in (shape["points"] as PackedVector2Array):
				assert_true(glass.has_point(point), "%d px: %s inside the glass %s" % [cell_px, point, glass])
		for tint: Color in (held["colors"] as PackedColorArray):
			assert_near(tint.a, 0.3, "only the fill", 0.001)
		var none: Dictionary = CrystalField.cell_shape(cell_px, false, 0.0, 0.8, true, 0.5)
		assert_true((none["points"] as PackedVector2Array).is_empty(), "no fill and no lines: nothing at all")


func test_the_whole_pattern_is_a_handful_of_draw_commands() -> void:
	var field: CrystalField = _field()
	for size: Vector2i in [Vector2i(3, 3), Vector2i(8, 10), Vector2i(12, 12)]:
		field.play(CrystalField.MODE_PERFECT, size, 24.0, Color.GREEN, {Vector2i.ZERO: true})
		field.set_process(false)
		assert_true(field.get_child_count() <= CrystalField.RINGS, "%s: %d rings" % [size, field.get_child_count()])
		var cells: int = 0
		for ring: int in CrystalField.RINGS:
			cells += field.cells_in_ring(ring).size()
		assert_eq(cells, size.x * size.y, "%s: every cell is in one ring" % size)
	assert_true(CrystalField.RINGS <= 10)
	field.free()


func test_the_board_can_change_its_cell_size_while_it_shows() -> void:
	var field: CrystalField = _field()
	field.play(CrystalField.MODE_FINALE, Vector2i(4, 4), 40.0, Color.GREEN)
	field.step(CrystalField.FINALE_SECONDS)
	field.set_process(false)
	field.cell_size = 60.0
	assert_near(_strongest(field), 1.0, "the picture stays lit")
	assert_near(field.cell_size, 60.0)
	field.free()


# ----------------------------------------------------------------------------
# Fading out and changed settings
# ----------------------------------------------------------------------------

func test_fade_out_never_cuts_it() -> void:
	var field: CrystalField = _field()
	field.play(CrystalField.MODE_PERFECT, Vector2i(5, 5), 64.0, Color.WHITE)
	field.set_process(false)
	field.step(0.5)
	var before: float = field.get_state()["flood_alpha"]
	assert_true(before > CrystalField.FLOOD_PEAK * 0.9, "the light is up (%.2f)" % before)
	field.fade_out()
	assert_true(field.is_active() and field.is_fading(), "fade_out() does not cut it")
	assert_near(float(field.get_state()["flood_alpha"]), before, "it starts from what was showing")
	var last: float = before
	var last_facets: float = field.get_state()["facet_alpha"]
	var last_shown: float = _strongest(field)
	for _index: int in 3:
		field.step(0.05)
		var now: float = field.get_state()["flood_alpha"]
		var facets: float = field.get_state()["facet_alpha"]
		assert_true(field.is_active() and now < last and now > 0.0, "it only gets weaker (%.3f after %.3f)" % [now, last])
		assert_true(facets < last_facets, "the lines too")
		assert_true(_strongest(field) < last_shown, "and on screen")
		last = now
		last_facets = facets
		last_shown = _strongest(field)
	field.step(0.06)
	assert_false(field.is_active(), "gone after %.2f s" % CrystalField.FADE_SECONDS)
	assert_near(CrystalField.FADE_SECONDS, 0.2)
	field.fade_out()
	assert_false(field.is_active(), "fading nothing is nothing")
	# play() during a fade starts a whole new effect.
	field.play(CrystalField.MODE_PERFECT, Vector2i(5, 5), 64.0, Color.WHITE)
	field.set_process(false)
	field.step(0.3)
	field.fade_out()
	field.play(CrystalField.MODE_PERFECT, Vector2i(5, 5), 64.0, Color.WHITE)
	field.set_process(false)
	assert_false(field.is_fading())
	# Reduced motion and high contrast have no fill: the stop stays instant.
	# (No SettingsManager here: the field's captured flags stand in for it.)
	field.reduced = true
	field.fade_out()
	assert_false(field.is_active(), "reduced motion: at once")
	field.play(CrystalField.MODE_PERFECT, Vector2i(5, 5), 64.0, Color.WHITE)
	field.set_process(false)
	field.high_contrast = true
	field.fade_out()
	assert_false(field.is_active(), "high contrast: at once")
	field.free()


func test_restyle_changes_what_is_showing() -> void:
	var field: CrystalField = CrystalField.new()
	tree.root.add_child(field)
	field.play(CrystalField.MODE_FINALE, Vector2i(4, 4), 40.0, Color.GREEN)
	field.step(CrystalField.FINALE_SECONDS * 2.0)
	assert_false(field.is_processing(), "the held finale stops processing")
	field.restyle(Color.YELLOW)
	assert_eq(field.color, Color.YELLOW, "the new colour is used at once")
	assert_eq(field.get_state().get("mode"), CrystalField.MODE_FINALE, "the effect keeps playing")
	assert_false(field.is_processing(), "a held finale stays still")
	field.play(CrystalField.MODE_PERFECT, Vector2i(4, 4), 40.0, Color.GREEN)
	field.step(0.1)
	field.restyle(Color.WHITE)
	assert_true(field.is_processing(), "a running wave keeps going")
	field.free()
