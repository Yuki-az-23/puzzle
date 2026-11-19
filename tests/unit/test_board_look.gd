extends "res://tests/test_base.gd"
## The pure parts of the board's Synth Console look: the HUD collector meter's
## segment count (Hud.meter_segments). The drawing itself is checked by the
## board and HUD smoke tests.

const Hud := preload("res://src/ui/hud.gd")


func test_meter_one_segment_per_required_particle() -> void:
	assert_eq(Hud.meter_segments(0, 4), Vector2i(4, 0))
	assert_eq(Hud.meter_segments(3, 4), Vector2i(4, 3))
	assert_eq(Hud.meter_segments(4, 4), Vector2i(4, 4))


func test_meter_overdelivery_stays_full() -> void:
	assert_eq(Hud.meter_segments(9, 4), Vector2i(4, 4))


func test_meter_caps_segments_and_scales_the_lit_ones() -> void:
	var big: Vector2i = Hud.meter_segments(20, 40)
	assert_eq(big.x, Hud.METER_MAX_SEGMENTS)
	assert_eq(big.y, Hud.METER_MAX_SEGMENTS / 2)


func test_meter_any_delivery_lights_one_segment() -> void:
	assert_eq(Hud.meter_segments(1, 40).y, 1, "one of 40 still shows progress")


func test_meter_zero_required_draws_one_segment() -> void:
	assert_eq(Hud.meter_segments(0, 0), Vector2i(1, 0))
