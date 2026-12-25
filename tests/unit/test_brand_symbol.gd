extends "res://tests/test_base.gd"
## The game's symbol drawn in code (src/ui/brand_symbol.gd, entry menu plan
## T3a): the shape of assets/brand/symbol.svg (a capsule outline, two small
## dots, one large dot between them) in the tokens stage.ink, stage.muted
## and light.solus, so it follows high contrast and the colour-blind modes;
## its size follows the font scale; it takes no focus and no pointer.

const UiStyle := preload("res://src/ui/ui_style.gd")
const BrandSymbol := preload("res://src/ui/brand_symbol.gd")

const MODES: Array[StringName] = [&"off", &"deuteranopia", &"protanopia", &"tritanopia"]


func _by_name(parts: Array[Dictionary], part: StringName) -> Dictionary:
	for entry: Dictionary in parts:
		if entry["name"] == part:
			return entry
	return {}


func test_size_keeps_the_svg_crop_and_follows_the_scale() -> void:
	var one: Vector2 = BrandSymbol.size_for(BrandSymbol.BASE_WIDTH, 1.0)
	assert_near(one.x, BrandSymbol.BASE_WIDTH, "base width at scale 1")
	assert_near(one.x / one.y, BrandSymbol.VIEW.size.x / BrandSymbol.VIEW.size.y, "the crop's aspect", 0.03)
	var two: Vector2 = BrandSymbol.size_for(BrandSymbol.BASE_WIDTH, 2.0)
	assert_true(two.x > one.x * 1.9, "grows with the font scale")
	assert_eq(one, one.round(), "whole pixels")


func test_parts_are_the_svg_shapes() -> void:
	var rect: Rect2 = Rect2(Vector2(10.0, 20.0), BrandSymbol.size_for(BrandSymbol.BASE_WIDTH, 1.0))
	var parts: Array[Dictionary] = BrandSymbol.parts(rect)
	assert_eq(parts.size(), 4, "a capsule and three dots")
	var capsule: Dictionary = _by_name(parts, &"capsule")
	var left: Dictionary = _by_name(parts, &"dot_left")
	var right: Dictionary = _by_name(parts, &"dot_right")
	var centre: Dictionary = _by_name(parts, &"dot_centre")
	assert_false(capsule.is_empty() or left.is_empty() or right.is_empty() or centre.is_empty(), "every part named")
	var outline: Rect2 = capsule["rect"]
	var width: float = capsule["width"]
	assert_true(width >= 2.0, "the outline is at least 2 px at the base size (%.2f)" % width)
	assert_true(rect.grow(0.01).encloses(outline.grow(width * 0.5)), "the outline and its stroke stay inside the control")
	assert_near(outline.get_center().x, rect.get_center().x, "centred", 0.01)
	assert_near(outline.size.x / outline.size.y, 156.0 / 56.0, "the SVG's capsule", 0.01)
	var y: float = outline.get_center().y
	for dot: Dictionary in [left, right, centre]:
		assert_near((dot["centre"] as Vector2).y, y, "%s on the centre line" % dot["name"], 0.01)
		assert_true(outline.has_point(dot["centre"]), "%s inside the capsule" % dot["name"])
	assert_near((centre["centre"] as Vector2).x, outline.get_center().x, "the large dot in the middle", 0.01)
	assert_near((left["centre"] as Vector2).x + (right["centre"] as Vector2).x, 2.0 * outline.get_center().x, "the small dots symmetric", 0.01)
	assert_true(float(centre["radius"]) > 2.0 * float(left["radius"]), "the middle one is the light")
	assert_near(float(left["radius"]), float(right["radius"]), "the side dots alike")


## A point that stands twice in a line leaves a notch where the arcs meet, at
## the left and the right end.
func test_the_outline_is_one_closed_line_with_no_point_twice() -> void:
	for width: float in [84.0, 104.0, 156.0]:
		var capsule: Dictionary = _by_name(BrandSymbol.parts(Rect2(Vector2.ZERO, BrandSymbol.size_for(width, 1.0))), &"capsule")
		var points: PackedVector2Array = BrandSymbol.outline(capsule["rect"])
		assert_true(points.size() > 40 and points[0].is_equal_approx(points[-1]), "closed, and round (%d points)" % points.size())
		for i: int in points.size() - 1:
			assert_false(points[i].is_equal_approx(points[i + 1]), "%.0f wide: point %d stands twice" % [width, i])


func test_tokens_follow_high_contrast() -> void:
	var parts: Array[Dictionary] = BrandSymbol.parts(Rect2(Vector2.ZERO, Vector2(86.0, 40.0)))
	var tokens: Dictionary = {}
	for entry: Dictionary in parts:
		tokens[entry["name"]] = entry["token"]
	assert_eq(tokens, {&"capsule": &"stage.ink", &"dot_left": &"stage.muted", &"dot_right": &"stage.muted", &"dot_centre": &"light.solus"})
	for hc: bool in [false, true]:
		for mode: StringName in MODES:
			for entry: Dictionary in parts:
				assert_eq(BrandSymbol.color_of(entry["token"], hc, mode), UiStyle.color_for(entry["token"], hc, mode), "%s from the token" % entry["name"])
				for ground: StringName in [&"board.bg", &"bg.base"]:
					var drawn: Array[Color] = UiStyle.pair_as_drawn(entry["token"], ground, hc, mode)
					assert_true(UiStyle.contrast_ratio(drawn[0], drawn[1]) >= 3.0, "%s on %s (hc %s, %s)" % [entry["name"], ground, str(hc), mode])


func test_node_is_decoration() -> void:
	var symbol: Control = BrandSymbol.new()
	assert_eq(symbol.focus_mode, Control.FOCUS_NONE, "no focus")
	assert_eq(symbol.mouse_filter, Control.MOUSE_FILTER_IGNORE, "no pointer")
	assert_eq(symbol.name, &"Symbol")
	assert_eq(symbol.custom_minimum_size, BrandSymbol.size_for(BrandSymbol.BASE_WIDTH, UiStyle.font_scale()), "sized at once")
	symbol.set(&"base_width", 104.0)
	assert_eq(symbol.custom_minimum_size, BrandSymbol.size_for(104.0, UiStyle.font_scale()), "a new base width resizes it")
	symbol.free()
