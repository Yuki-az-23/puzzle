extends "res://tests/test_base.gd"
## ONE MESH (audit 2026-12-22): a glass pill, an icon and the score's stars
## are each one triangle list, so one draw call. The renderer cannot join a
## polygon or a line with the next one, and a soft line is three commands
## (its core and its two feathers): one greyed-out button, whose edge is
## twenty dashes, was more than 60 draw calls, and the HUD's buttons were
## half of a phone's frame. A headless run has no draw calls to count, so
## these tests hold the meshes, and that no line is drawn past them.

const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const RECT: Rect2 = Rect2(0, 0, 90, 44)
const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled", &"focus"]


func _box_of(mesh: LineMesh) -> Rect2:
	var box: Rect2 = Rect2(mesh.points[0], Vector2.ZERO)
	for point: Vector2 in mesh.points:
		box = box.expand(point)
	return box


func test_a_pill_is_one_mesh_in_every_state() -> void:
	for kind: StringName in [&"glass", &"filled"]:
		for state: StringName in STATES:
			for hc: bool in [false, true]:
				var pill: GlassPillBox = UiStyle.pill_box_for(state, hc, false, kind)
				var mesh: LineMesh = pill.mesh(RECT)
				var what: String = "%s %s hc %s" % [kind, state, hc]
				assert_true(mesh.points.size() >= 3 and mesh.points.size() % 3 == 0, "%s: whole triangles" % what)
				assert_eq(mesh.colors.size(), mesh.points.size(), "%s: one colour per point" % what)
				var reach: Rect2 = pill._get_draw_rect(RECT).grow(GlassPillBox.FEATHER)
				assert_true(reach.encloses(_box_of(mesh)), "%s: nothing outside the box and its reach" % what)


## The parts lie over each other in the order they were drawn in before:
## the glass, then the dashes. The dashes are all there.
func test_a_greyed_pill_keeps_every_dash() -> void:
	var pill: GlassPillBox = UiStyle.pill_box_for(&"disabled", false, false, &"glass")
	var mesh: LineMesh = pill.mesh(RECT)
	var runs: int = GlassPillBox.dash_runs(pill.shape_points(RECT, -pill.edge_width * 0.5), pill.edge_dash, GlassPillBox.EDGE_GAP).size()
	assert_true(runs > 20, "%d dashes" % runs)
	var ink: int = 0
	var first: int = -1
	var last_fill: int = -1
	for i: int in mesh.colors.size():
		if mesh.colors[i].is_equal_approx(pill.edge):
			ink += 1
			first = i if first < 0 else first
		elif mesh.colors[i].is_equal_approx(pill.fill):
			last_fill = i
	assert_true(ink >= runs * 6, "the edge's ink is in it (%d points)" % ink)
	assert_true(last_fill >= 0 and last_fill < first, "the glass lies under the edge")


## A mesh is made once for a size and a look: a redraw makes nothing.
func test_a_mesh_is_kept_until_the_look_changes() -> void:
	var pill: GlassPillBox = UiStyle.pill_box_for(&"normal", false, false, &"glass")
	var mesh: LineMesh = pill.mesh(RECT)
	assert_true(pill.mesh(RECT) == mesh, "the same size and look: the same mesh")
	assert_false(pill.mesh(Rect2(0, 0, 44, 44)) == mesh, "another size: another mesh")
	assert_true(pill.mesh(RECT) == mesh, "and the first one is still kept")
	pill.fill = Color(0.1, 0.2, 0.3, 0.5)
	var after: LineMesh = pill.mesh(RECT)
	assert_false(after == mesh, "another colour: another mesh")
	assert_true(after.colors.has(pill.fill), "in the new colour")
	for i: int in 100:
		pill.halo = Color(1, 1, 1, float(i) / 100.0)
		pill.mesh(RECT)
	assert_true(pill.kept() <= GlassPillBox.KEEP, "an animated colour does not pile meshes up (%d)" % pill.kept())


func test_an_icon_is_one_mesh() -> void:
	var rect: Rect2 = Rect2(10, 10, 26, 26)
	for id: StringName in HudIcons.IDS:
		var mesh: LineMesh = HudIcons.icon_mesh(id, rect, Color.WHITE, HudIcons.stroke_width(26.0))
		assert_true(mesh.points.size() >= 3 and mesh.points.size() % 3 == 0, "%s: whole triangles" % id)
		assert_eq(mesh.colors.size(), mesh.points.size(), "%s: one colour per point" % id)
		# A triangle's mitred tips reach past half a stroke.
		var ink: Rect2 = HudIcons.ink_box(id, rect).grow(HudIcons.stroke_width(26.0) * 1.2 + LineMesh.FEATHER * 2.5)
		assert_true(ink.encloses(_box_of(mesh)), "%s: in its box" % id)
		assert_true(HudIcons.icon_mesh(id, rect, Color.WHITE, HudIcons.stroke_width(26.0)) == mesh, "%s: kept" % id)
	var other: LineMesh = HudIcons.icon_mesh(&"menu", rect, Color.RED, HudIcons.stroke_width(26.0))
	assert_true(other.colors.has(Color.RED), "another ink is another mesh")


## A box beside an arrow head's tip is off it: it is a triangle, not a box.
func test_a_box_meets_an_arrow_as_it_is_drawn() -> void:
	var tip: Vector2 = Vector2(50, 50)
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var side: Vector2 = Vector2(-way.y, way.x)
		var wrong: int = 0
		var met: int = 0
		for ahead: float in [-16.0, -13.0, -9.0, -6.0, -3.5, -1.0, 1.0, 2.5, 4.0]:
			for beside: float in [0.0, 1.5, 3.0, 4.5, 6.0, 8.0, 9.5, 11.5]:
				var box: Rect2 = Rect2(tip + way * ahead + side * beside, Vector2.ZERO).grow(2.0)
				# Whether one of its points lies in the head, 10 long, 16 wide.
				var inside: bool = false
				for i: int in 41:
					for j: int in 41:
						var off: Vector2 = tip - (box.position + box.size * Vector2(i / 40.0, j / 40.0))
						var back: float = off.dot(way)
						inside = inside or (back > 0.0 and back < 10.0 and absf(off.dot(side)) < 8.0 * back / 10.0)
				met += 1 if inside else 0
				wrong += 1 if LineMesh.arrow_meets(tip, way, 10.0, 16.0, box) != inside else 0
		assert_true(met > 20, "%s: some reach into it (%d)" % [way, met])
		assert_eq(wrong, 0, "%s: as the drawn head has it" % way)


func test_a_disc_is_round_and_soft() -> void:
	var mesh: LineMesh = LineMesh.new()
	mesh.disc(Vector2(20, 20), 5.0, Color.WHITE)
	var farthest: float = 0.0
	var solid: float = 0.0
	for i: int in mesh.points.size():
		var away: float = mesh.points[i].distance_to(Vector2(20, 20))
		farthest = maxf(farthest, away)
		if mesh.colors[i].a > 0.99:
			solid = maxf(solid, away)
	assert_near(solid, 5.0, "solid to its radius", 0.001)
	assert_near(farthest, 5.0 + LineMesh.FEATHER, "and a feather outside it", 0.001)
	assert_true(LineMesh.new().is_empty(), "an empty mesh draws nothing")


## No line, arc, circle or polygon is drawn past the mesh in these scripts.
func test_nothing_is_drawn_past_the_mesh() -> void:
	for path: String in ["res://src/ui/glass_pill_box.gd", "res://src/ui/hud_icons.gd", "res://src/ui/score_display.gd"]:
		var code: String = ""
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if not line.strip_edges().begins_with("#"):
				code += line + "\n"
		for call: String in ["add_polyline", "draw_polyline", "draw_circle", "draw_arc", "draw_line", "draw_colored_polygon", "canvas_item_add_circle"]:
			assert_false(code.contains(call), "%s has no %s" % [path.get_file(), call])
