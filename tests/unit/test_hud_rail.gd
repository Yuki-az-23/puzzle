extends "res://tests/test_base.gd"
## The HUD rail's pure rules (style spec 3.3 / 4.3, spec 15.16): its width
## from the UiStyle tokens at each font scale, the compact width, and the
## level line's short form ("Lv 25: ...") only when the full one does not fit.

const Hud := preload("res://src/ui/hud.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")


func test_rail_is_size_rail_at_font_scale_one() -> void:
	assert_eq(Hud.rail_width_at(1280.0, 720.0, 1.0), UiStyle.SIZE_RAIL)
	assert_eq(UiStyle.SIZE_RAIL, 392.0, "the token is 392")
	assert_eq(Hud.rail_width_at(1280.0, 720.0, 0.8), UiStyle.SIZE_RAIL, "small font scales do not narrow it")


func test_rail_grows_with_font_scale_up_to_size_rail_max() -> void:
	var last: float = 0.0
	for step: int in range(0, 11):
		var scale: float = 1.0 + 0.1 * float(step)
		var width: float = Hud.rail_width_at(1280.0, 720.0, scale)
		assert_true(width >= last - 0.001, "never narrower at a larger scale (%.1f: %.0f)" % [scale, width])
		assert_true(width <= UiStyle.SIZE_RAIL_MAX + 0.001, "at most SIZE_RAIL_MAX (%.1f: %.0f)" % [scale, width])
		last = width
	assert_eq(Hud.rail_width_at(1280.0, 720.0, 1.5), UiStyle.SIZE_RAIL_MAX, "480 from 1.5")
	assert_eq(Hud.rail_width_at(1280.0, 720.0, 2.0), UiStyle.SIZE_RAIL_MAX, "480 at 2.0")
	assert_true(Hud.rail_width_at(1280.0, 720.0, 1.25) > UiStyle.SIZE_RAIL, "wider between")


func test_compact_rail_keeps_its_own_width_at_every_scale() -> void:
	for view: Vector2 in [Vector2(960.0, 540.0), Vector2(1024.0, 600.0), Vector2(1279.0, 719.0)]:
		for scale: float in [0.8, 1.0, 1.5, 2.0]:
			assert_eq(Hud.rail_width_at(view.x, view.y, scale), UiStyle.COMPACT_RAIL_MIN, "%s at %.1f" % [str(view), scale])


func test_rail_never_takes_more_than_half_the_screen() -> void:
	assert_true(Hud.rail_width_at(600.0, 720.0, 1.0) <= 300.0)


func test_level_title_shortens_only_when_it_does_not_fit() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	var px: int = 24
	var name_text: String = "Fragment, Gather, Resolve"
	var full: String = "Level 25: %s" % name_text
	var full_width: float = font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	assert_eq(Hud.short_level_title(25, name_text, font, px, full_width + 10.0), full, "fits: full form")
	assert_eq(Hud.short_level_title(25, name_text, font, px, full_width - 10.0), "Lv 25: %s" % name_text, "too wide: short form")
	assert_eq(Hud.short_level_title(25, name_text, font, px, 20.0), "Lv 25: %s" % name_text, "far too wide: short form (the label adds ...)")
	assert_eq(Hud.short_level_title(3, "Two Gaps", null, px, 10.0), "Level 3: Two Gaps", "no font yet: full form")
	assert_eq(Hud.short_level_title(3, "Two Gaps", font, px, 0.0), "Level 3: Two Gaps", "not laid out yet: full form")
