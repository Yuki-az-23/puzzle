extends "res://tests/test_base.gd"
## A placed piece keeps its colour (phone audit 2026-12-22, F5): the pill's
## rim (PillColors.rim(), rim_width(); drawn by glass_pill.gdshader on the
## board and by OperatorView.draw_operator() on the tray's tile and in every
## ghost). On the phone a placed pill was black glass on a black board: the
## colour the tray tile taught (Kin orange, Tide green, Echo blue, Prism
## pink) was gone the moment the piece stood. Here: the rim is the operator's
## own colour on the tile and on the board alike, it reads on the black board
## in every colour vision, it is told from every particle and every other
## operator, and it stays a thin line on a small cell.

const OperatorView := preload("res://src/operators/operator_view.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const PillColors := preload("res://src/ui/look/pill_colors.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StyleRules := preload("res://tests/unit/test_ui_style.gd")

const MODES: Array[StringName] = [&"off", &"deuteranopia", &"protanopia", &"tritanopia"]
const CELLS: Array[float] = [22.0, 26.0, 30.0, 40.0, 50.0, 72.0, 104.0]


func test_the_rim_is_the_operators_own_colour() -> void:
	for mode: StringName in MODES:
		for op: int in GameTypes.OP_TYPE_COUNT:
			var rim: Color = PillColors.rim(op, mode)
			assert_eq(Color(rim, 1.0), Color(GameTypes.op_color(op, mode), 1.0), "%s (%s): the operator's colour, not a paler one" % [GameTypes.OP_TYPE_KEYS[op], mode])


## The rim as it stands on the board (at its strength, over the stage's near
## black and over the pill's own black glass).
func test_the_rim_reads_on_the_black_board_in_every_vision_mode() -> void:
	for mode: StringName in MODES:
		for op: int in GameTypes.OP_TYPE_COUNT:
			for ground: Color in [UiStyle.color_for(&"board.bg", false, mode), PillColors.IDLE_GLASS]:
				var rim: Color = PillColors.rim(op, mode)
				var shown: Color = ground.lerp(Color(rim, 1.0), rim.a)
				var ratio: float = UiStyle.contrast_ratio(shown, ground)
				assert_true(ratio >= 4.5, "%s (%s) on %s is %.2f:1" % [GameTypes.OP_TYPE_KEYS[op], mode, ground.to_html(false), ratio])


## As a colour that says which operator stands there, the rim keeps the
## rules of the operator colours: dE 15 from every particle, and from every
## other rim, as each colour vision sees them.
func test_the_rim_is_told_from_particles_and_from_other_rims() -> void:
	var rules: StyleRules = StyleRules.new()
	for mode: StringName in MODES:
		var ground: Color = UiStyle.color_for(&"board.bg", false, mode)
		for op: int in GameTypes.OP_TYPE_COUNT:
			var rim: Color = PillColors.rim(op, mode)
			var seen: Vector3 = rules._simulate(ground.lerp(Color(rim, 1.0), rim.a), mode)
			var name: String = "%s (%s)" % [GameTypes.OP_TYPE_KEYS[op], mode]
			for type: int in GameTypes.PARTICLE_TYPE_COUNT:
				var apart: float = rules._delta_e(seen, rules._simulate(GameTypes.particle_color(type, mode), mode))
				assert_true(apart >= StyleRules.MIN_OP_DELTA_E, "%s is only dE %.1f from particle %d" % [name, apart, type])
			for other: int in range(op + 1, GameTypes.OP_TYPE_COUNT):
				var second: Color = PillColors.rim(other, mode)
				var between: float = rules._delta_e(seen, rules._simulate(ground.lerp(Color(second, 1.0), second.a), mode))
				assert_true(between >= StyleRules.MIN_OP_DELTA_E, "%s is only dE %.1f from %s" % [name, between, GameTypes.OP_TYPE_KEYS[other]])


func test_the_rim_is_a_thin_line_that_still_shows_on_a_small_cell() -> void:
	var last: float = 0.0
	for cell: float in CELLS:
		var width: float = OperatorView.edge_width(cell, false)
		assert_true(width >= 1.25, "cell %.0f: at least 1.25 px (%.2f)" % [cell, width])
		assert_true(width <= 2.5 and width <= cell * 0.06, "cell %.0f: a line, not a band (%.2f)" % [cell, width])
		assert_true(width >= last, "it grows with the cell")
		last = width


## The board's shader pill gets the same colour and the same width.
func test_the_board_pill_gets_the_same_rim() -> void:
	for mode: StringName in MODES:
		for op: int in GameTypes.OP_TYPE_COUNT:
			var made: ShaderMaterial = PillColors.material(op, mode)
			var rim: Color = PillColors.rim(op, mode)
			assert_eq(made.get_shader_parameter(&"u_rim"), Vector4(rim.r, rim.g, rim.b, rim.a), "%s (%s): the shader's rim" % [GameTypes.OP_TYPE_KEYS[op], mode])
			var rule: Vector3 = made.get_shader_parameter(&"u_rim_width")
			for cell: float in CELLS:
				var long_half: float = cell * OperatorView.PILL_LENGTH * 0.5
				assert_near(clampf(long_half * rule.x, rule.y, rule.z), OperatorView.edge_width(cell, false), "cell %.0f: the shader's width is the drawn pill's" % cell, 0.001)
	PillColors.material(GameTypes.OpType.ADDER, &"off")
	var source: String = FileAccess.get_file_as_string(PillColors.PILL_SHADER_PATH)
	assert_true(source.contains("uniform vec4 u_rim;") and source.contains("uniform vec3 u_rim_width"), "the shader declares them")


## THE SIGN on a small cell: Echo's star was a blob, its strokes as thick as
## their gaps. Two neighbouring spokes leave a gap at the tips at least as
## wide as half a stroke, at every cell size.
func test_the_star_stays_a_star_on_a_small_cell() -> void:
	for cell: float in CELLS:
		for facing: bool in [false, true]:
			var arm: float = OperatorView.sign_arm(cell, GameTypes.OpType.MULTIPLIER, facing)
			var stroke: float = OperatorView.sign_stroke(cell, GameTypes.OpType.MULTIPLIER)
			var gap: float = 2.0 * arm * sin(PI / 6.0) - stroke
			assert_true(gap >= stroke * 0.5, "cell %.0f: arm %.1f stroke %.1f leaves %.1f px at the tips" % [cell, arm, stroke, gap])
			assert_true(stroke >= 1.25, "cell %.0f: and is still a line (%.2f)" % [cell, stroke])


## A GHOST (a demo's, a hint's, the placement ghost) is a piece that is not
## there yet, so its rim is dashed as every other such mark on the board is. A
## new player took the hint's ghost for a placed Kin (2026-12-22). The dashes
## go round evenly, on the rim's own line, and stay dashes on a small cell.
func test_a_ghost_has_a_dashed_rim() -> void:
	for cell: float in CELLS:
		for facing: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.UP]:
			var what: String = "cell %.0f facing %s" % [cell, facing]
			var rect: Rect2 = Rect2(3.0, 5.0, cell, cell)
			var outline: PackedVector2Array = OperatorView.pill_points(rect, facing, -0.75)
			var perimeter: float = 0.0
			for i: int in outline.size():
				perimeter += outline[i].distance_to(outline[(i + 1) % outline.size()])
			var runs: Array[PackedVector2Array] = OperatorView.ghost_rim(rect, facing, -0.75)
			assert_true(runs.size() >= 8 and runs.size() % 2 == 0, "%s: %d dashes" % [what, runs.size()])
			var drawn: float = 0.0
			for run: PackedVector2Array in runs:
				var length: float = 0.0
				for i: int in run.size() - 1:
					length += run[i].distance_to(run[i + 1])
				drawn += length
				assert_near(length, perimeter / float(runs.size()) * OperatorView.GHOST_DASH_SHARE, "%s: all of one length" % what, 0.3)
				for point: Vector2 in run:
					var off: float = INF
					for i: int in outline.size():
						off = minf(off, point.distance_to(Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()])))
					assert_true(off < 0.05, "%s: on the rim (%.2f px off)" % [what, off])
			var gap: float = (perimeter - drawn) / float(runs.size())
			assert_true(gap >= 1.9, "%s: %.1f px between two dashes" % [what, gap])


## A GHOST's head is an outline too, the same shape in the same place as the
## head to come that a turn mark shows (BoardMarks, THE HEAD TO COME): a full
## white head says that a piece stands there, and with one the hint's third
## step was still taken for a placed piece (three new readers, 2026-12-24).
## A ghost that plays the piece (follow me's demo) has a full head, and hands
## over to the outline without a cut.
func test_a_ghost_has_a_hollow_head() -> void:
	for cell: float in CELLS:
		var rect: Rect2 = Rect2(3.0, 5.0, cell, cell)
		for facing: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var head: PackedVector2Array = OperatorView.outlined_head(rect, facing)
			assert_eq(head, BoardMarks.wanted_head(rect, facing), "cell %.0f facing %s: one shape for every head to come" % [cell, facing])
			assert_near((head[0] - rect.get_center()).dot(Vector2(facing)), cell * 0.4, "its tip is where a placed piece's is", 0.01)
		assert_eq(OperatorView.outlined_width(cell), BoardMarks.wanted_width(cell), "cell %.0f: and one line" % cell)
	assert_eq(OperatorView.head_shares(false, 0.0), Vector2(1.0, 0.0), "a piece that stands: full")
	assert_eq(OperatorView.head_shares(true, 0.0), Vector2(0.0, 1.0), "a mark: an outline")
	assert_eq(OperatorView.head_shares(true, 1.0), Vector2(1.0, 0.0), "a ghost that plays the piece: full")
	for i: int in 11:
		var shares: Vector2 = OperatorView.head_shares(true, float(i) / 10.0)
		assert_near(shares.x + shares.y, 1.0, "the hand-over never leaves it without a head", 0.001)


## The drawn pill's ends are round at the largest cell on a screen with two
## pixels a point: no straight piece of the outline strays half a pixel from
## the circle (a level 1 cell showed corners).
func test_the_ends_are_round() -> void:
	var cell: float = 104.0
	var points: PackedVector2Array = OperatorView.pill_points(Rect2(0.0, 0.0, cell, cell), Vector2i.RIGHT)
	var radius: float = cell * OperatorView.PILL_WIDTH * 0.5
	var front: Vector2 = Vector2(cell * 0.5 + cell * OperatorView.PILL_LENGTH * 0.5 - radius, cell * 0.5)
	for i: int in OperatorView.CAP_SEGMENTS:
		var middle: Vector2 = (points[i] + points[i + 1]) * 0.5
		assert_true(radius - middle.distance_to(front) < 0.25, "%.2f px inside the circle" % (radius - middle.distance_to(front)))
