extends "res://tests/test_base.gd"
## The HUD's controls as glass pills (Dark Stage Phase 2, second slice; game
## look spec sections 8, 10 and 11): the shape rules of GlassPillBox
## (rounded corners that keep a padded content rect inside, vertical
## capsules, concentric focus bands), UiStyle.pill_button_box() keeping the
## size of the chamfered box it replaces (so no HUD row changes size), the
## states (focus = ring + gap always, a brighter fill and a warm halo on
## glass, the fill kept on the filled pill, no halo in high contrast or
## under reduced motion; disabled by shape and alpha; pressed by a heavier
## edge), the filled Pulse pill and its ink, and the Theme: the HUD's button
## variations are pills, its rail panels the calm backing.

const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")

const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]
## [pad_h, pad_v] of the HUD's pill buttons: rail, tight row, Pulse,
## compact Pulse, the rewind buttons (narrow, wide), the tray.
const PADS: Array = [[12.0, 6.0], [6.0, 6.0], [16.0, 8.0], [16.0, 4.0], [5.0, 3.0], [8.0, 3.0], [3.0, 3.0]]


func _inside(point: Vector2, polygon: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(point, polygon):
		return true
	# On the outline counts as inside (half a pixel).
	for i: int in polygon.size():
		var a: Vector2 = polygon[i]
		var b: Vector2 = polygon[(i + 1) % polygon.size()]
		if Geometry2D.get_closest_point_to_segment(point, a, b).distance_to(point) <= 0.5:
			return true
	return false


func test_radius_for_pads_keeps_the_content_corner_inside() -> void:
	for pads: Array in PADS:
		var radius: float = GlassPillBox.radius_for_pads(pads[0], pads[1])
		# Exactly on the circle: (r - h)^2 + (r - v)^2 = r^2.
		var h: float = pads[0]
		var v: float = pads[1]
		assert_near((radius - h) * (radius - h) + (radius - v) * (radius - v), radius * radius, "pads %s" % str(pads), 0.01)
		for size: Vector2 in [Vector2(44.0, 44.0), Vector2(120.0, 44.0), Vector2(60.0, 56.0), Vector2(56.0, 66.0), Vector2(200.0, 50.0)]:
			var rect: Rect2 = Rect2(Vector2(3.0, 5.0), size)
			var box: GlassPillBox = UiStyle.pill_button_box(&"glass", &"normal", h, v)
			var shape: PackedVector2Array = box.shape_points(rect)
			var content: Rect2 = rect.grow_individual(-h, -v, -h, -v)
			for corner: Vector2 in [content.position, Vector2(content.end.x, content.position.y), content.end, Vector2(content.position.x, content.end.y)]:
				assert_true(_inside(corner, shape), "pads %s, %s: content corner %s inside the pill" % [str(pads), str(size), str(corner)])
	assert_near(GlassPillBox.radius_for_pads(12.0, 6.0), 30.0, "a 44 px rail button is a full capsule")
	assert_true(GlassPillBox.radius_for_pads(16.0, 8.0) >= 28.0, "Pulse (56 px) too")


func test_rail_and_pulse_buttons_are_capsules() -> void:
	var rail: GlassPillBox = UiStyle.pill_button_box(&"glass", &"normal", 12.0, 6.0)
	assert_near(rail.corner_radius(Rect2(0, 0, 90, 44)), 22.0, "half the height")
	var pulse: GlassPillBox = UiStyle.pill_button_box(&"filled", &"normal", 16.0, 8.0)
	assert_near(pulse.corner_radius(Rect2(0, 0, 160, 56)), 28.0)
	var rewind: GlassPillBox = UiStyle.pill_button_box(&"glass", &"normal", 5.0, 3.0)
	assert_true(rewind.corner_radius(Rect2(0, 0, 48, 52)) < 24.0, "the two-line rewind button is a rounded rectangle")


func test_vertical_capsule_stays_in_its_rect() -> void:
	var rect: Rect2 = Rect2(Vector2(10.0, 20.0), Vector2(40.0, 90.0))
	var points: PackedVector2Array = GlassPillBox.capsule_points(rect)
	assert_eq(points.size(), 4 * (GlassPillBox.ARC_POINTS + 1), "same count at any size (bands join)")
	var top: float = INF
	var bottom: float = -INF
	for point: Vector2 in points:
		assert_true(rect.grow(0.01).has_point(point), "%s inside %s" % [str(point), str(rect)])
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	assert_near(top, rect.position.y, "reaches the top", 0.01)
	assert_near(bottom, rect.end.y, "and the bottom: not a circle in the middle", 0.01)
	assert_true(Geometry2D.is_point_in_polygon(rect.get_center() + Vector2(0.0, 40.0), points), "the straight part is inside")


func test_focus_bands_are_concentric() -> void:
	var box: GlassPillBox = UiStyle.pill_button_box(&"glass", &"focus", 5.0, 3.0)
	var rect: Rect2 = Rect2(0, 0, 48, 52)
	var radius: float = box.corner_radius(rect)
	var outer: PackedVector2Array = box.shape_points(rect, 5.0)
	# The outer band's corner arc is centred where the shape's is.
	var centre: Vector2 = Vector2(rect.end.x - radius, rect.position.y + radius)
	var arc: Vector2 = outer[GlassPillBox.ARC_POINTS / 2]
	assert_near(arc.distance_to(centre), radius + 5.0, "the ring keeps one distance from the pill", 0.01)


func test_pill_buttons_keep_the_size_of_the_box_they_replace() -> void:
	for pads: Array in PADS:
		var chamfer: ChamferStyleBox = UiStyle.box(Color.BLACK, Color.WHITE, UiStyle.BORDER_CONTROL, UiStyle.CUT_M, pads[0], pads[1])
		for state: StringName in STATES:
			var pill: GlassPillBox = UiStyle.pill_button_box(&"glass", state, pads[0], pads[1])
			var filled: GlassPillBox = UiStyle.pill_button_box(&"filled", state, pads[0], pads[1])
			for box: GlassPillBox in [pill, filled]:
				assert_eq(box.get_minimum_size(), chamfer.get_minimum_size(), "pads %s %s " % [str(pads), state])
				for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
					assert_eq(box.get_margin(side), chamfer.get_margin(side), "same padding")


func test_focus_always_rings_with_a_gap() -> void:
	for kind: StringName in [&"glass", &"filled"]:
		for case: Array in [[false, false], [true, false], [false, true], [true, true]]:
			var box: GlassPillBox = UiStyle.pill_box_for(&"focus", case[0], case[1], kind)
			assert_true(box.ring.a > 0.0 and box.ring_width >= float(UiStyle.BORDER_FOCUS), "%s: a ring (hc %s, still %s)" % [kind, str(case[0]), str(case[1])])
			assert_eq(box.ring, UiStyle.color_for(&"focus.ring", case[0]), "in focus.ring")
			assert_true(box.ring_gap > 0.0 and box.gap_color == UiStyle.color_for(&"focus.gap", case[0]), "with focus.gap inside it")
			var halo: bool = not case[0] and not case[1]
			assert_eq(box.halo.a > 0.0, halo, "%s: the warm halo only outside high contrast and reduced motion" % kind)
			if halo:
				assert_eq(Color(box.halo, 1.0), UiStyle.color_for(&"light.solus", false), "warm: light.solus")
	var glass: GlassPillBox = UiStyle.pill_box_for(&"focus", false, false, &"glass")
	var rest: GlassPillBox = UiStyle.pill_box_for(&"normal", false, false, &"glass")
	assert_true(glass.fill.get_luminance() * glass.fill.a > rest.fill.get_luminance() * rest.fill.a, "a focused glass pill brightens")
	var filled: GlassPillBox = UiStyle.pill_box_for(&"focus", false, false, &"filled")
	assert_eq(filled.fill.a, 0.0, "the filled pill's focus box paints no fill: the state box under it keeps its light")


func test_disabled_reads_by_shape_and_alpha() -> void:
	for hc: bool in [false, true]:
		var rest: GlassPillBox = UiStyle.pill_box_for(&"normal", hc, false, &"glass")
		var off: GlassPillBox = UiStyle.pill_box_for(&"disabled", hc, false, &"glass")
		assert_eq(off.highlight.a, 0.0, "no highlight line")
		assert_true(off.edge.a < rest.edge.a, "a faded edge")
		var pulse: GlassPillBox = UiStyle.pill_box_for(&"normal", hc, false, &"filled")
		var pulse_off: GlassPillBox = UiStyle.pill_box_for(&"disabled", hc, false, &"filled")
		assert_eq(pulse.fill, UiStyle.color_for(&"stage.fill", hc), "Pulse is filled with stage.fill")
		assert_false(pulse_off.fill.is_equal_approx(pulse.fill), "a disabled Pulse is hollow")
		assert_true(pulse_off.edge.a < 1.0, "its edge faded")


func test_pressed_has_a_heavier_edge() -> void:
	for hc: bool in [false, true]:
		var rest: GlassPillBox = UiStyle.pill_box_for(&"normal", hc, false)
		for state: StringName in [&"pressed", &"hover_pressed"]:
			var down: GlassPillBox = UiStyle.pill_box_for(state, hc, false)
			assert_true(down.edge_width >= rest.edge_width, "%s edge" % state)
			assert_eq(down.edge_width, float(UiStyle.BORDER_CONTROL))
			assert_eq(down.edge, UiStyle.color_for(&"light.solus", hc), "in light.solus")
	assert_true(UiStyle.pill_box_for(&"pressed", false, false).edge_width > UiStyle.pill_box_for(&"normal", false, false).edge_width,
		"a heavier edge than at rest, not only another colour")


func test_theme_makes_the_hud_float_on_the_stage() -> void:
	var theme: Theme = UiStyle.build_theme()
	for variation: StringName in UiStyle.PILL_BUTTON_VARIATIONS:
		for state: StringName in STATES:
			assert_true(theme.get_stylebox(state, variation) is GlassPillBox, "%s %s is a pill" % [variation, state])
	var rail: GlassPillBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_RAIL) as GlassPillBox
	assert_eq(rail.fill, UiStyle.color(&"glass.black"), "rail buttons are black glass")
	var pulse: GlassPillBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_PULSE) as GlassPillBox
	assert_eq(pulse.fill, UiStyle.color(&"stage.fill"), "Pulse is the filled pill")
	assert_eq(theme.get_color(&"font_color", UiStyle.BUTTON_PULSE), UiStyle.color(&"on.stage"), "with on.stage ink")
	assert_eq(theme.get_color(&"font_color", UiStyle.BUTTON_RAIL), UiStyle.color(&"text.primary"))
	assert_eq(theme.get_color(&"font_disabled_color", UiStyle.BUTTON_PULSE), UiStyle.color(&"text.disabled"), "a hollow disabled Pulse")
	for pair: Array in [[UiStyle.PANEL_RAIL, float(UiStyle.SPACE_4), float(UiStyle.SPACE_4)],
			[UiStyle.PANEL_RAIL_COMPACT, UiStyle.COMPACT_RAIL_PAD, UiStyle.COMPACT_RAIL_PAD_Y]]:
		var panel: StyleBox = theme.get_stylebox(&"panel", pair[0])
		assert_true(panel is CalmShadeBox, "%s: the calm backing, no bordered box" % pair[0])
		assert_near(panel.get_margin(SIDE_LEFT), pair[1], "%s keeps its padding" % pair[0])
		assert_near(panel.get_margin(SIDE_TOP), pair[2])
		var old: ChamferStyleBox = UiStyle.panel_box(&"rail" if pair[0] == UiStyle.PANEL_RAIL else &"rail_compact")
		assert_eq(panel.get_minimum_size(), old.get_minimum_size(), "%s keeps its size" % pair[0])
	assert_eq(theme.get_color(&"font_color", UiStyle.LABEL_STATUS), UiStyle.color(&"stage.ink"), "the status line in the stage's ink")


func test_tray_pill_keeps_the_corner_keycap_inside() -> void:
	var box: GlassPillBox = UiStyle.pill_button_box(&"glass", &"normal", OperatorTray.KEY_INSET, OperatorTray.KEY_INSET)
	var rect: Rect2 = Rect2(0, 0, 56, 66)
	assert_true(_inside(Vector2(OperatorTray.KEY_INSET, OperatorTray.KEY_INSET), box.shape_points(rect)), "the keycap's corner")
	assert_true(box.corner_radius(rect) < 28.0, "a rounded rectangle, not a capsule")
	assert_true(OperatorTray.ARMED_LIGHT > 0.0 and OperatorTray.ARMED_LIGHT < 0.5, "armed: lit, the symbol stays white")
