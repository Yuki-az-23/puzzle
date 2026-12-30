extends "res://tests/test_base.gd"
## The HUD's controls as glass pills (Dark Stage Phase 2, second slice; game
## look spec sections 8, 10 and 11): the shape rules of GlassPillBox
## (rounded corners that keep a padded content rect inside, vertical
## capsules, concentric focus bands), UiStyle.pill_button_box() keeping the
## size of the chamfered box it replaces (so no HUD row changes size), the
## states (focus = ring + gap always, a brighter fill and a warm halo on
## glass, the fill kept on the filled pill, no halo in high contrast or
## under reduced motion; a focus box that paints nothing hiding the state
## under it; disabled by shape (a dashed edge) and alpha; pressed by a
## heavier edge), the filled Pulse pill and its ink, and the Theme: the HUD's button
## variations are pills, its rail panels the calm backing. The title's menu
## buttons (BUTTON_GLASS, entry menu plan T3a) are the same black glass at
## the label type step.

const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const SCRATCH_SETTINGS: String = "user://test_hud_pills_settings.cfg"

const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]
## [pad_h, pad_v] of the HUD's pill buttons: rail, tight row, Pulse,
## compact Pulse, the rewind buttons (narrow, wide), the tray, the title's
## menu buttons (BUTTON_GLASS).
const PADS: Array = [[12.0, 6.0], [6.0, 6.0], [16.0, 8.0], [16.0, 4.0], [5.0, 3.0], [8.0, 3.0], [3.0, 3.0], [12.0, 8.0]]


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
	assert_true(glass.lift.a > 0.0 and glass.lift.get_luminance() > 0.5, "a focused glass pill brightens (a light lift)")
	assert_eq(UiStyle.pill_box_for(&"focus", true, false, &"glass").lift.a, 0.0, "high contrast: the ring only")
	var filled: GlassPillBox = UiStyle.pill_box_for(&"focus", false, false, &"filled")
	assert_eq(filled.lift.a, 0.0, "the filled pill keeps its own light")


## Godot draws the focus box OVER the state box, so the focus box must not
## paint what tells the state: a fill, an edge or a highlight line. A
## disabled pill with keyboard focus (a rewind button, Rotate with nothing
## selected) keeps its half fill and its dashed faded edge; a pressed
## toggle with focus (the mistakes toggle, an armed tray operator) its
## heavier light.solus edge.
func test_focus_box_hides_no_state() -> void:
	for kind: StringName in [&"glass", &"filled"]:
		for case: Array in [[false, false], [true, false], [false, true], [true, true]]:
			var focus: GlassPillBox = UiStyle.pill_box_for(&"focus", case[0], case[1], kind)
			var what: String = "%s hc %s still %s" % [kind, str(case[0]), str(case[1])]
			assert_eq(focus.fill.a, 0.0, "%s: no fill over the state" % what)
			assert_eq(focus.edge.a, 0.0, "%s: no edge over the state's edge" % what)
			assert_eq(focus.highlight.a, 0.0, "%s: no highlight line (a disabled pill has none)" % what)
			assert_true(focus.lift.a <= 0.12, "%s: at most a faint lift" % what)
	var theme: Theme = UiStyle.build_theme()
	for variation: StringName in UiStyle.PILL_BUTTON_VARIATIONS:
		var box: GlassPillBox = theme.get_stylebox(&"focus", variation) as GlassPillBox
		assert_true(box.fill.a == 0.0 and box.edge.a == 0.0 and box.highlight.a == 0.0, "%s's focus box" % variation)
	for state: StringName in [&"focus"]:
		var tray: GlassPillBox = UiStyle.pill_button_box(&"glass", state, OperatorTray.PILL_PAD, OperatorTray.PILL_PAD, OperatorTray.PILL_RADIUS)
		assert_true(tray.fill.a == 0.0 and tray.edge.a == 0.0, "the tray's focus box")


func test_disabled_reads_by_shape_and_alpha() -> void:
	for hc: bool in [false, true]:
		var rest: GlassPillBox = UiStyle.pill_box_for(&"normal", hc, false, &"glass")
		var off: GlassPillBox = UiStyle.pill_box_for(&"disabled", hc, false, &"glass")
		assert_eq(off.highlight.a, 0.0, "no highlight line")
		assert_true(off.edge.a < rest.edge.a, "a faded edge")
		assert_eq(rest.edge_dash, 0.0, "an enabled pill's edge is whole")
		assert_true(off.edge_dash > 0.0, "a disabled pill's edge is dashed: a shape, not a colour")
		assert_true(UiStyle.pill_box_for(&"disabled", hc, false, &"filled").edge_dash > 0.0, "a disabled Pulse too")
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
	for pair: Array in [[UiStyle.BUTTON_PULSE_QUIET, UiStyle.BUTTON_PULSE], [UiStyle.BUTTON_PULSE_QUIET_COMPACT, UiStyle.BUTTON_PULSE_COMPACT]]:
		var quiet: GlassPillBox = theme.get_stylebox(&"normal", pair[0]) as GlassPillBox
		var filled: GlassPillBox = theme.get_stylebox(&"normal", pair[1]) as GlassPillBox
		assert_eq(quiet.fill, UiStyle.color(&"glass.black"), "%s has no light in it" % pair[0])
		assert_eq(quiet.edge, UiStyle.color(&"stage.fill"), "%s keeps Pulse's light as its edge" % pair[0])
		assert_eq(quiet.get_minimum_size(), filled.get_minimum_size(), "%s is as large" % pair[0])
		assert_eq(theme.get_type_variation_base(pair[0]), UiStyle.BUTTON_PULSE, "%s takes its type from Pulse" % pair[0])
	assert_eq(theme.get_color(&"font_disabled_color", UiStyle.BUTTON_PULSE), UiStyle.color(&"text.disabled"), "a hollow disabled Pulse")
	# No side panel (spec 15.34): the HUD's parts stand straight on
	# the stage, so the theme has no rail panel at all (the board screen's
	# nodes are checked by test_hud_layout_smoke's _test_clean_board()).
	for variation: StringName in [&"PanelRail", &"PanelRailCompact"]:
		assert_false(theme.has_stylebox(&"panel", variation), "no %s panel" % variation)
		assert_false(UiStyle.PANEL_VARIATIONS.has(variation), "no %s variation" % variation)
	assert_eq(theme.get_color(&"font_color", UiStyle.LABEL_STATUS), UiStyle.color(&"stage.ink"), "the status line in the stage's ink")


func test_dashed_edge_runs() -> void:
	var rect: Rect2 = Rect2(0, 0, 90, 44)
	var outline: PackedVector2Array = UiStyle.pill_button_box(&"glass", &"disabled", 12.0, 6.0).shape_points(rect, -0.5)
	var runs: Array[PackedVector2Array] = GlassPillBox.dash_runs(outline, 4.0, GlassPillBox.EDGE_GAP)
	assert_true(runs.size() > 20, "many dashes round a rail pill (%d)" % runs.size())
	for run: PackedVector2Array in runs:
		var length: float = 0.0
		for i: int in run.size() - 1:
			length += run[i].distance_to(run[i + 1])
		assert_true(length <= 4.01, "a dash is at most 4 px (%.2f)" % length)
	assert_true(runs[0][0].distance_to(runs[1][0]) > 4.0, "with a gap between dashes")
	assert_eq(GlassPillBox.dash_runs(outline, 0.0, 3.0).size(), 0, "no dash length: nothing")


## A whole number of dash periods goes round the outline (audit 2026-12-03):
## every dash has one length and every gap one length, also the gap where
## the outline closes, on a circle, a capsule and the two-line rewind box.
func test_dashes_close_evenly() -> void:
	for case: Array in [[Rect2(0, 0, 44, 44), 12.0, 6.0], [Rect2(0, 0, 90, 44), 12.0, 6.0], [Rect2(3, 5, 48, 52), 5.0, 3.0], [Rect2(0, 0, 160, 56), 16.0, 8.0]]:
		var rect: Rect2 = case[0]
		var outline: PackedVector2Array = UiStyle.pill_button_box(&"glass", &"disabled", case[1], case[2]).shape_points(rect, -0.5)
		var perimeter: float = 0.0
		for i: int in outline.size():
			perimeter += outline[i].distance_to(outline[(i + 1) % outline.size()])
		var runs: Array[PackedVector2Array] = GlassPillBox.dash_runs(outline, 4.0, GlassPillBox.EDGE_GAP)
		var fitted: Vector2 = GlassPillBox.fitted_dash(perimeter, 4.0, GlassPillBox.EDGE_GAP)
		var what: String = str(rect.size)
		assert_true(fitted.x <= 4.0 and fitted.x > 3.4, "%s: the dash stays near 4 px, never over (%.2f)" % [what, fitted.x])
		assert_near(fitted.x / fitted.y, 4.0 / GlassPillBox.EDGE_GAP, "%s: dash and gap keep their ratio" % what, 0.001)
		assert_near(float(runs.size()) * (fitted.x + fitted.y), perimeter, "%s: whole periods fill the outline" % what, 0.01)
		for run: PackedVector2Array in runs:
			var length: float = 0.0
			for i: int in run.size() - 1:
				length += run[i].distance_to(run[i + 1])
			assert_near(length, fitted.x, "%s: every dash has one length" % what, 0.01)
		assert_near(outline[0].distance_to(runs[0][0]), 0.0, "%s: the first dash starts the outline" % what, 0.01)
		# The closing joint: the last dash ends one gap before the first starts.
		var last: PackedVector2Array = runs[runs.size() - 1]
		assert_near(last[last.size() - 1].distance_to(runs[0][0]), fitted.y, "%s: the closing gap is a gap like the others" % what, 0.05)


## The edge is a line with soft sides (audit 2026-12-03): stroke_width()
## is the width to give an antialiased polyline so that the line weighs
## what a hard band of `weight` px did, and a dashed and a solid edge of
## one edge_width are drawn with the same stroke.
func test_edge_stroke_keeps_the_weight() -> void:
	for weight: float in [1.0, 2.0, 3.0, 4.0]:
		var stroke: float = GlassPillBox.stroke_width(weight)
		assert_true(stroke > 0.0 and stroke < weight, "a %.0f px edge: the core is thinner than the weight (%.2f)" % [weight, stroke])
		var feather: float = GlassPillBox.FEATHER * minf(1.0, stroke)
		assert_near(stroke + feather, weight, "core plus the two half feathers is the weight")
	assert_true(GlassPillBox.stroke_width(2.0) > GlassPillBox.stroke_width(1.0), "a pressed pill's edge stays heavier")
	assert_eq(GlassPillBox.stroke_width(0.0), 0.0)
	assert_true(GlassPillBox.ARC_POINTS >= 12 and GlassPillBox.ARC_POINTS <= 16, "a fine arc, one fixed count")


## The highlight line is left out where it would be a nick (a round
## button: about 4 px), and fades at its ends where it is drawn.
func test_highlight_is_no_nick_on_a_circle() -> void:
	var box: GlassPillBox = UiStyle.pill_box_for(&"normal", false, false, &"glass")
	assert_eq(box.highlight_line(Rect2(0, 0, 44, 44)).size(), 0, "no line on a 44 px circle")
	assert_eq(box.highlight_line(Rect2(0, 0, 48, 44)).size(), 0, "nor on a nearly round pill")
	var line: PackedVector2Array = box.highlight_line(Rect2(10, 20, 120, 44))
	assert_eq(line.size(), 4, "a rail pill: two faded ends and the middle")
	assert_true(line[3].x - line[0].x >= GlassPillBox.HIGHLIGHT_MIN, "at least HIGHLIGHT_MIN long")
	assert_near(line[0].y, line[3].y, "straight")
	assert_true(line[0].y > 20.0 + box.edge_width and line[0].y < 26.0, "just inside the top edge")
	assert_true(line[1].x > line[0].x and line[2].x < line[3].x and line[2].x >= line[1].x, "the ends fade over part of it")
	assert_eq(box.highlight_line(Rect2(0, 0, 120, 6)).size(), 0, "a box under 8 px high has none")


## The HUD's pips are capsules (audit 2026-12-03): the wave readout's
## current pip (StepProgress.draw_pip() with `lit`) and the rewind button's
## stamina pips share StepProgress.pip_box(). On: filled; off: a hollow
## socket with a rim, so on and off differ by shape, not colour alone.
func test_hud_pips_are_capsules() -> void:
	const StepProgress := preload("res://src/ui/step_progress.gd")
	const RewindControl := preload("res://src/ui/rewind_control.gd")
	var lit: Color = UiStyle.color(&"light.solus")
	for hc: bool in [false, true]:
		var on: GlassPillBox = StepProgress.pip_box(lit, true, hc)
		var off: GlassPillBox = StepProgress.pip_box(lit, false, hc)
		for rect: Rect2 in [Rect2(0, 0, 39, 19.5), Rect2(0, 0, RewindControl.PIP_WIDTH, RewindControl.PIP_HEIGHT)]:
			assert_near(on.corner_radius(rect), rect.size.y * 0.5, "a capsule: round ends of half its height")
			assert_near(off.corner_radius(rect), rect.size.y * 0.5, "the socket too")
		assert_eq(on.fill, lit, "on: filled with its light")
		assert_true(on.fill.a >= GlassPillBox.OPAQUE_FILL, "opaque, so its rim is drawn smooth")
		assert_eq(off.fill, UiStyle.color_for(&"signal.off", hc), "off: an unlit socket")
		assert_eq(off.edge, UiStyle.color_for(&"line.control", hc), "with a rim")
		assert_true(off.edge_width >= 1.0 and on.edge.a == 0.0, "the rim is what tells off from on")
		assert_eq(on.highlight.a, 0.0, "no glass highlight on a pip")
		var current: GlassPillBox = StepProgress.pip_box(lit, true, hc, UiStyle.color_for(&"text.primary", hc))
		assert_eq(current.edge, UiStyle.color_for(&"text.primary", hc), "the current wave's pip has a text.primary rim")
		assert_eq(current.halo.a > 0.0, not hc, "and a faint halo, not in high contrast")
	assert_true(StepProgress.CURRENT_PIP.x > StepProgress.CURRENT_PIP.y * 1.5, "the current pip is wider than the round ones: a shape")


func test_tray_pill_keeps_the_corner_keycap_inside() -> void:
	var rect: Rect2 = Rect2(0, 0, 56, 66)
	for state: StringName in [&"normal", &"pressed", &"focus"]:
		for hc: bool in [false, true]:
			var box: GlassPillBox = UiStyle.pill_box_for(state, hc, false)
			box.max_radius = OperatorTray.PILL_RADIUS
			var width: float = maxf(box.edge_width, float(UiStyle.BORDER_CONTROL))
			# The keycap's corner is inside (or on) the edge's inner outline,
			# so the cap never covers the stroke.
			var inner: PackedVector2Array = box.shape_points(rect, -width)
			assert_true(_inside(Vector2(OperatorTray.KEY_INSET, OperatorTray.KEY_INSET), inner), "%s hc %s: the keycap's corner clears the edge" % [state, str(hc)])
	var box: GlassPillBox = UiStyle.pill_button_box(&"glass", &"normal", OperatorTray.PILL_PAD, OperatorTray.PILL_PAD, OperatorTray.PILL_RADIUS)
	assert_near(box.corner_radius(rect), OperatorTray.PILL_RADIUS, "the tray's own radius", 0.01)
	assert_eq(box.get_minimum_size(), UiStyle.pill_button_box(&"glass", &"normal", 3.0, 3.0).get_minimum_size(), "same size as before")
	assert_true(box.corner_radius(rect) < 28.0, "a rounded rectangle, not a capsule")
	assert_true(OperatorTray.ARMED_LIGHT > 0.0 and OperatorTray.ARMED_LIGHT < 0.5, "armed: lit, the symbol stays white")


## The tray's operators are the board's pill: the page's gradient rebased
## onto the recorded operator colour (look port T4 review), so the lit
## body stop is GameTypes.op_color() in every mode (Kin orange, not the
## page's red), the stops keep their order of brightness, and a light sign
## at the armed light keeps the armed pill's symbol white whatever the
## colours. tests/unit/test_ui_style.gd checks them against the particles.
func test_tray_pills_take_the_page_colours() -> void:
	const PillColors := preload("res://src/ui/look/pill_colors.gd")
	const GameTypes := preload("res://src/systems/game_types.gd")
	for kind: int in GameTypes.OP_TYPE_COUNT:
		for mode: StringName in [&"off", &"deuteranopia", &"protanopia", &"tritanopia"]:
			var stops: Array[Color] = PillColors.stops(kind, mode)
			assert_eq(stops.size(), 5, "%d %s: five stops" % [kind, mode])
			assert_true(stops[2].is_equal_approx(GameTypes.op_color(kind, mode)), "%d %s: the body is the operator colour (%s)" % [kind, mode, stops[2].to_html(false)])
			for i: int in 4:
				assert_true(stops[i].get_luminance() > stops[i + 1].get_luminance() - 0.02,
					"%d %s: the stops darken towards the trailing end" % [kind, mode])
	var kin: Color = PillColors.stops(GameTypes.OpType.ADDER, &"off")[3]
	assert_true(kin.h * 360.0 > 15.0 and kin.h * 360.0 < 60.0, "Kin's shade stays orange (%.0f degrees)" % (kin.h * 360.0))
	var sign: Color = PillColors.sign_color(OperatorTray.ARMED_LIGHT)
	assert_true(sign.get_luminance() > 0.75, "armed: the sign is light (%s)" % sign)
	assert_true(PillColors.sign_color(0.0).get_luminance() > 0.7, "idle: the sign is light")


## The title's menu buttons (entry menu plan T3a): a black-glass pill at
## the label type step, the size of the plain console button it replaces,
## a capsule at 44 px, and every pill rule above (the loops over
## PILL_BUTTON_VARIATIONS cover its focus box and its states).
func test_menu_glass_button() -> void:
	assert_true(UiStyle.PILL_BUTTON_VARIATIONS.has(UiStyle.BUTTON_GLASS), "a pill variation")
	assert_true(UiStyle.BUTTON_VARIATIONS.has(UiStyle.BUTTON_GLASS), "and a Button variation")
	var theme: Theme = UiStyle.build_theme()
	assert_eq(theme.get_type_variation_base(UiStyle.BUTTON_GLASS), &"Button")
	for state: StringName in STATES:
		assert_true(theme.get_stylebox(state, UiStyle.BUTTON_GLASS) is GlassPillBox, "%s is a pill" % state)
	var rest: GlassPillBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_GLASS) as GlassPillBox
	assert_eq(rest.fill, UiStyle.color(&"glass.black"), "black glass, not the filled pill")
	assert_true(rest.ring.a == 0.0 and rest.halo.a == 0.0, "no ring at rest")
	var plain: StyleBox = UiStyle.button_box(&"button", &"normal")
	assert_eq(rest.get_minimum_size(), plain.get_minimum_size(), "the size of the plain button it replaces")
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_eq(rest.get_margin(side), plain.get_margin(side), "same padding")
	assert_near(rest.corner_radius(Rect2(0, 0, 320, UiStyle.SIZE_TARGET)), UiStyle.SIZE_TARGET * 0.5, "a capsule at 44 px")
	assert_eq(theme.get_font_size(&"font_size", UiStyle.BUTTON_GLASS), UiStyle.type_px(&"label"), "the label type step")
	assert_true(theme.get_font_size(&"font_size", UiStyle.BUTTON_GLASS) >= UiStyle.MIN_TEXT_PX, "never under 12 px")
	assert_eq(theme.get_color(&"font_color", UiStyle.BUTTON_GLASS), UiStyle.color(&"text.primary"))
	assert_eq(theme.get_color(&"font_disabled_color", UiStyle.BUTTON_GLASS), UiStyle.color(&"text.disabled"))
	var pulse: GlassPillBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_PULSE) as GlassPillBox
	assert_false(rest.fill.is_equal_approx(pulse.fill), "only Pulse is filled")
	# The title's pills take the mock's neutral grey edge; the HUD's keep
	# line.control (their approved look).
	assert_eq(rest.edge, UiStyle.color(UiStyle.PILL_EDGE_STAGE), "the title's neutral edge")
	var rail: GlassPillBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_RAIL) as GlassPillBox
	assert_eq(rail.edge, UiStyle.color(&"line.control"), "the HUD keeps line.control")
	var hc_rest: GlassPillBox = UiStyle.pill_box_for(&"normal", true, false, &"glass", UiStyle.PILL_EDGE_STAGE)
	assert_eq(hc_rest.edge, Color.WHITE, "white in high contrast")


## The icon buttons (BUTTON_ICON, HudIcons): a round glass pill at least
## 44 px square at every font scale, its box a circle (radius half its
## height), and a pill in every state like the other HUD buttons.
func test_icon_button_is_round_and_44_px() -> void:
	for scale: float in [1.0, 2.0]:
		var entry: Array = _font_scale_settings(scale)
		var side: float = UiStyle.icon_button_side()
		assert_true(side >= 44.0, "icon side %.0f at font %.1f" % [side, scale])
		for state: StringName in STATES:
			var box: GlassPillBox = UiStyle.icon_button_box(state)
			var minimum: Vector2 = box.get_minimum_size()
			assert_true(minimum.x >= 44.0 and minimum.y >= 44.0, "%s minimum %s at font %.1f" % [state, str(minimum), scale])
			assert_near(minimum.x, minimum.y, "%s is square" % state)
			var rect: Rect2 = Rect2(Vector2.ZERO, minimum)
			assert_true(box.corner_radius(rect) >= rect.size.y * 0.5 - 0.01, "%s is round" % state)
		if scale > 1.0:
			assert_true(side >= 88.0 - 0.5, "the icon side grows with the font scale")
		_drop_font_scale_settings(entry)
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	assert_true(UiStyle.PILL_BUTTON_VARIATIONS.has(UiStyle.BUTTON_ICON), "an icon button is a pill variation")
	var theme: Theme = UiStyle.build_theme()
	var normal: StyleBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_ICON)
	assert_true(normal is GlassPillBox, "the theme's icon button is a glass pill")
	assert_true((normal as GlassPillBox).max_radius < 0.0, "a full circle, no corner cap")


## The SettingsManager that UiStyle.font_scale() reads, at font scale
## `scale` in memory only: the autoload when it is in the tree, else a
## scratch one on a scratch file. Returns [node, added here, old scale].
func _font_scale_settings(scale: float) -> Array:
	var node: Node = tree.root.get_node_or_null(^"SettingsManager")
	var added: bool = false
	if node == null:
		node = SettingsScript.new()
		node.set(&"settings_path", SCRATCH_SETTINGS)
		node.call(&"load_from_disk")
		node.name = "SettingsManager"
		tree.root.add_child(node)
		added = true
	var old: float = float(node.get(&"font_scale"))
	node.set(&"font_scale", scale)
	return [node, added, old]


func _drop_font_scale_settings(entry: Array) -> void:
	var node: Node = entry[0]
	node.set(&"font_scale", entry[2])
	if entry[1]:
		tree.root.remove_child(node)
		node.free()


## WANTED: the tile the next tap goes to wears a line of its own, inside its
## edge: warm with a soft halo, wider and in the ring's colour with no halo in
## high contrast, no halo under reduced motion. It rises over LIGHT_EASE_MIN
## and goes at once.
func test_the_wanted_tile_has_a_line_of_its_own() -> void:
	var tray: OperatorTray = OperatorTray.new()
	tray.set_stock([1, 1, 0, 0] as Array[int], [1, 1, 0, 0] as Array[int])
	assert_eq(tray.wanted(), -1)
	tray.step_wanted(1.0)
	assert_eq(tray.wanted_level(), 0.0, "none is wanted")
	tray.set_wanted(GameTypes.OpType.SUBTRACTOR)
	assert_eq(tray.wanted(), GameTypes.OpType.SUBTRACTOR)
	assert_eq(tray.wanted_level(), 0.0, "it rises")
	tray.step_wanted(UiStyle.LIGHT_EASE_MIN * 0.5)
	assert_near(tray.wanted_level(), 0.5, "half way", 0.001)
	tray.set_wanted(GameTypes.OpType.SUBTRACTOR)
	assert_near(tray.wanted_level(), 0.5, "asked again it goes on", 0.001)
	tray.step_wanted(UiStyle.LIGHT_EASE_MIN)
	assert_eq(tray.wanted_level(), 1.0)
	tray.set_wanted(GameTypes.OpType.ADDER)
	assert_eq(tray.wanted_level(), 0.0, "another tile starts again")
	tray.set_wanted(-1)
	assert_eq([tray.wanted(), tray.wanted_level()], [-1, 0.0], "gone at once")
	tray.free()
	var line: GlassPillBox = OperatorTray.wanted_box(1.0, false, false)
	assert_eq(line.edge, UiStyle.color(&"light.solus"), "the now frame's light")
	assert_true(line.edge_width > float(UiStyle.BORDER_CONTROL), "heavier than the edge of the piece in hand")
	assert_true(line.edge_width <= OperatorTray.SIDE_PAD, "it keeps off the sign and the count")
	assert_eq([line.fill.a, line.ring.a], [0.0, 0.0], "a line, no box and no focus ring")
	assert_true(line.halo.a > 0.0)
	assert_near(OperatorTray.wanted_box(0.5, false, false).edge.a, 0.5, "it eases", 0.001)
	assert_eq(OperatorTray.wanted_box(1.0, false, true).halo.a, 0.0, "no glow under reduced motion")
	var strong: GlassPillBox = OperatorTray.wanted_box(1.0, true, false)
	assert_eq(strong.edge, UiStyle.color(&"focus.ring"))
	assert_eq(strong.halo.a, 0.0)
	assert_true(strong.edge_width > line.edge_width, "a shape, not a colour alone")
