extends "res://tests/test_base.gd"
## The follow-me demo's painter (src/ui/follow_marks.gd): the pure rules of
## what a mark is made of (its parts), the form's colour and strengths, the
## settle from the played picture to the still one, and the mark a played
## step leaves. The drawing itself needs a frame and is seen in the board's
## smoke test and shots.

const FollowMarks := preload("res://src/ui/follow_marks.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const KIN: int = GameTypes.OpType.ADDER


func _mark(state: StringName, pos: Vector2i, dir: Vector2i, have_dir: Vector2i, from: Vector2i) -> Dictionary:
	return {"state": state, "type": KIN, "pos": pos, "dir": dir, "have_dir": have_dir, "from": from}


func _step(kind: StringName, pos: Vector2i, from: Vector2i, dir_from: Vector2i, dir: Vector2i) -> Dictionary:
	return {"kind": kind, "type": KIN, "pos": pos, "from": from, "dir_from": dir_from, "dir": dir, "taps": FollowPlan.cw_taps(dir_from, dir)}


func test_cell_rect_maps_cells_like_the_board() -> void:
	assert_eq(FollowMarks.cell_rect(Vector2(2.0, 1.0), 64.0), Rect2(128.0, 64.0, 64.0, 64.0), "pos * cell, one cell large")
	assert_eq(FollowMarks.cell_rect(Vector2(2.5, 1.0), 40.0), Rect2(100.0, 40.0, 40.0, 40.0), "a sliding ghost sits between cells")
	assert_eq(FollowMarks.cell_rect(Vector2(1.0, 1.0), 40.0, Vector2(7.0, 9.0)), Rect2(47.0, 49.0, 40.0, 40.0), "an origin moves it")


func test_parts_of_an_empty_target() -> void:
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(2, 2), Vector2i.DOWN, Vector2i.ZERO, Vector2i(2, 2))
	var parts: Array[StringName] = FollowMarks.mark_parts(place)
	assert_eq(parts, [FollowMarks.PART_EDGE, FollowMarks.PART_PILL, FollowMarks.PART_TICK] as Array[StringName], "dashed edge, ghost pill, facing tick")


func test_parts_of_a_move_add_the_way_there() -> void:
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(3, 3), Vector2i.UP, Vector2i.RIGHT, Vector2i(2, 2))
	var parts: Array[StringName] = FollowMarks.mark_parts(move)
	assert_true(parts.has(FollowMarks.PART_SOURCE) and parts.has(FollowMarks.PART_ARROW), "the source's edge and the arrow (%s)" % str(parts))
	assert_true(parts.has(FollowMarks.PART_EDGE) and parts.has(FollowMarks.PART_PILL) and parts.has(FollowMarks.PART_TICK))
	assert_false(parts.has(FollowMarks.PART_GLYPH))


func test_parts_of_a_turn_have_no_pill() -> void:
	var turn: Dictionary = _mark(FollowPlan.STATE_TURN, Vector2i(2, 1), Vector2i.RIGHT, Vector2i.UP, Vector2i(2, 1))
	assert_eq(FollowMarks.mark_parts(turn), [FollowMarks.PART_GLYPH, FollowMarks.PART_TICK] as Array[StringName], "turn glyph and facing tick")


func test_parts_of_an_extra_are_a_dim_edge() -> void:
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, Vector2i(0, 0), Vector2i.RIGHT, Vector2i.RIGHT, Vector2i(0, 0))
	assert_eq(FollowMarks.mark_parts(extra), [FollowMarks.PART_DIM_EDGE] as Array[StringName])


## One pill never has two chevrons: where the board's own placement ghost
## sits on a target cell the follow pill is left out. The ghost facing the
## wanted way needs no turn glyph; any other facing (or an unknown one) does.
func test_the_boards_ghost_replaces_the_pill() -> void:
	var cell: Vector2i = Vector2i(2, 0)
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.ZERO, cell)
	var other: Array[StringName] = FollowMarks.mark_parts(place, Vector2i(1, 1), Vector2i.RIGHT)
	assert_true(other.has(FollowMarks.PART_PILL), "a ghost on another cell changes nothing")
	var turned: Array[StringName] = FollowMarks.mark_parts(place, cell, Vector2i.RIGHT)
	assert_eq(turned, [FollowMarks.PART_EDGE, FollowMarks.PART_GLYPH, FollowMarks.PART_TICK] as Array[StringName], "the turn form on the empty cell")
	var unknown: Array[StringName] = FollowMarks.mark_parts(place, cell)
	assert_true(unknown.has(FollowMarks.PART_GLYPH) and not unknown.has(FollowMarks.PART_PILL), "an unknown facing reads as a turn")
	var facing: Array[StringName] = FollowMarks.mark_parts(place, cell, Vector2i.DOWN)
	assert_eq(facing, [FollowMarks.PART_EDGE, FollowMarks.PART_TICK] as Array[StringName], "already facing the wanted way: no glyph")
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.RIGHT, Vector2i(0, 0))
	var moved: Array[StringName] = FollowMarks.mark_parts(move, cell, Vector2i.DOWN)
	assert_true(moved.has(FollowMarks.PART_ARROW) and not moved.has(FollowMarks.PART_PILL), "a move keeps its arrow")
	var turn: Dictionary = _mark(FollowPlan.STATE_TURN, cell, Vector2i.DOWN, Vector2i.UP, cell)
	assert_eq(FollowMarks.mark_parts(turn, cell, Vector2i.RIGHT), FollowMarks.mark_parts(turn), "a turn mark is on a taken cell: no ghost there")


func test_no_part_is_text_and_every_part_is_known() -> void:
	for state: StringName in [FollowPlan.STATE_EMPTY, FollowPlan.STATE_TURN, FollowPlan.STATE_EXTRA]:
		for from: Vector2i in [Vector2i(1, 1), Vector2i(0, 0)]:
			for part: StringName in FollowMarks.mark_parts(_mark(state, Vector2i(1, 1), Vector2i.LEFT, Vector2i.UP, from)):
				assert_true(FollowMarks.PARTS.has(part), "%s is a listed part" % part)
	assert_eq(FollowMarks.mark_parts({"state": &"nonsense", "pos": Vector2i.ZERO}), [] as Array[StringName], "an unknown state draws nothing")


func test_a_played_step_leaves_the_still_mark() -> void:
	var place: Dictionary = FollowMarks.mark_of_step(_step(FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), Vector2i.RIGHT, Vector2i.DOWN))
	assert_eq(place["state"], FollowPlan.STATE_EMPTY)
	assert_eq(place["pos"], Vector2i(2, 0))
	assert_eq(place["dir"], Vector2i.DOWN, "the target facing")
	assert_eq(place["from"], Vector2i(2, 0))
	var move: Dictionary = FollowMarks.mark_of_step(_step(FollowPlan.KIND_MOVE, Vector2i(3, 3), Vector2i(2, 2), Vector2i.RIGHT, Vector2i.UP))
	assert_eq(move["state"], FollowPlan.STATE_EMPTY)
	assert_eq(move["from"], Vector2i(2, 2), "the source of the move")
	assert_true(FollowMarks.mark_parts(move).has(FollowMarks.PART_ARROW))
	var turn: Dictionary = FollowMarks.mark_of_step(_step(FollowPlan.KIND_TURN, Vector2i(2, 1), Vector2i(2, 1), Vector2i.UP, Vector2i.RIGHT))
	assert_eq(turn["state"], FollowPlan.STATE_TURN)
	assert_eq(turn["have_dir"], Vector2i.UP)
	assert_eq(turn["dir"], Vector2i.RIGHT)
	assert_eq(turn["type"], KIN)


## The marks FollowPlan gives for a real diff are the marks its played steps
## leave: the picture does not change when the demo ends.
func test_played_steps_end_on_the_plans_marks() -> void:
	var current: Array = [{"type": KIN, "pos": Vector2i(2, 2), "dir": Vector2i.RIGHT}, {"type": KIN, "pos": Vector2i(0, 1), "dir": Vector2i.UP}]
	var target: Array = [
		{"type": KIN, "pos": Vector2i(3, 3), "dir": Vector2i.UP, "order": 0},
		{"type": KIN, "pos": Vector2i(0, 1), "dir": Vector2i.DOWN, "order": 1},
		{"type": KIN, "pos": Vector2i(1, 0), "dir": Vector2i.RIGHT, "order": 2},
	]
	var by_cell: Dictionary = {}
	for mark: Dictionary in FollowPlan.marks(current, target, null):
		by_cell[mark["pos"]] = mark
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null, Vector2i.RIGHT)
	assert_eq(steps.size(), 3)
	for step: Dictionary in steps:
		var left: Dictionary = FollowMarks.mark_of_step(step)
		var planned: Dictionary = by_cell[left["pos"]]
		assert_eq(left["state"], planned["state"], "state on %s" % str(left["pos"]))
		assert_eq(left["dir"], planned["dir"])
		assert_eq(left["from"], planned["from"])
		assert_eq(FollowMarks.mark_parts(left), FollowMarks.mark_parts(planned), "the same parts on %s" % str(left["pos"]))


func test_settle_share_runs_from_played_to_still() -> void:
	assert_eq(FollowMarks.settle_share(FollowPlan.PLAY_ALPHA), 0.0, "playing")
	assert_eq(FollowMarks.settle_share(FollowPlan.STILL_ALPHA), 1.0, "still")
	assert_near(FollowMarks.settle_share((FollowPlan.PLAY_ALPHA + FollowPlan.STILL_ALPHA) * 0.5), 0.5)
	assert_eq(FollowMarks.settle_share(1.0), 0.0, "held to 0..1")
	assert_eq(FollowMarks.settle_share(0.0), 1.0)


func test_forms_colours_and_strengths() -> void:
	var glass: StringName = LookLevel.GHOST_GLASS
	var outline: StringName = LookLevel.GHOST_OUTLINE
	assert_eq(FollowMarks.mark_color(glass), ThemePalette.solus(), "glass: the guide's light.solus")
	assert_eq(FollowMarks.mark_color(outline), ThemePalette.focus(), "outline: focus.ring")
	# Glass: the lines are faint but never fainter than the pill.
	assert_eq(FollowMarks.pill_alpha(glass, FollowPlan.STILL_ALPHA), FollowPlan.STILL_ALPHA)
	assert_true(FollowMarks.line_alpha(glass, FollowPlan.STILL_ALPHA) >= FollowPlan.STILL_ALPHA)
	assert_true(FollowMarks.line_alpha(glass, FollowPlan.STILL_ALPHA) < FollowMarks.line_alpha(glass, FollowPlan.PLAY_ALPHA), "the still marks are fainter than the played ones")
	assert_true(FollowMarks.line_alpha(glass, 1.0) <= 1.0)
	assert_eq(FollowMarks.line_alpha(glass, 0.0), 0.0, "a mark eases in from nothing")
	# Outline (high contrast): whole lines at the still strength, the pill at 0.6.
	assert_eq(FollowMarks.line_alpha(outline, FollowPlan.STILL_ALPHA), 1.0, "full lines in high contrast")
	assert_eq(FollowMarks.line_alpha(outline, FollowPlan.PLAY_ALPHA), 1.0)
	assert_eq(FollowMarks.line_alpha(outline, 0.0), 0.0, "and still eased in")
	assert_near(FollowMarks.pill_alpha(outline, FollowPlan.STILL_ALPHA), FollowMarks.OUTLINE_PILL_ALPHA)
	assert_eq(FollowMarks.OUTLINE_PILL_ALPHA, 0.6)
	assert_eq(FollowMarks.line_width(outline), float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST), "the cursor ring's width in high contrast")
	assert_true(FollowMarks.line_width(glass) >= 2.0)
	# No red: neither colour leans to red.
	for form: StringName in LookLevel.FOLLOW_GHOSTS:
		var color: Color = FollowMarks.mark_color(form)
		assert_true(color.g >= color.r * 0.8, "%s is not a red (%s)" % [form, color.to_html()])


## The played ghost over the real timeline: the time from the last moment
## `value` is nothing to the first moment it is whole, sampled every 1/240 s
## through one step's appear. `drawn` maps a ghost strength to what is drawn.
func _rise_seconds(drawn: Callable) -> float:
	var steps: Array = [_step(FollowPlan.KIND_PLACE, Vector2i(2, 0), Vector2i(2, 0), Vector2i.RIGHT, Vector2i.RIGHT)]
	var full: float = float(drawn.call(FollowPlan.PLAY_ALPHA))
	var last_dark: float = FollowPlan.LEAD_SEC
	var first_full: float = -1.0
	var t: float = FollowPlan.LEAD_SEC
	while t <= FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + 0.0001:
		var ghost: Dictionary = FollowPlan.pose_at(steps, t)["ghost"]
		var value: float = float(drawn.call(float(ghost.get("alpha", 0.0))))
		if value <= 0.0001:
			last_dark = t
		elif value >= full - 0.0001 and first_full < 0.0:
			first_full = t
		t += 1.0 / 240.0
	return first_full - last_dark


## No light of the demo rises from nothing to full in less than
## UiStyle.LIGHT_EASE_MIN (spec 15.30 as amended), in either form: the played
## ghost's lines and its pill, over the timeline FollowPlan gives. (The
## outline form once was whole at the still strength, a third of a second in.)
func test_the_played_ghost_rises_no_faster_than_the_light_rule() -> void:
	for form: StringName in LookLevel.FOLLOW_GHOSTS:
		var line: Callable = func(alpha: float) -> float: return FollowMarks.line_alpha(form, alpha, true)
		var pill: Callable = func(alpha: float) -> float: return FollowMarks.pill_alpha(form, alpha, true)
		assert_true(float(line.call(FollowPlan.PLAY_ALPHA)) > 0.0 and float(pill.call(FollowPlan.PLAY_ALPHA)) > 0.0, "%s: the played ghost is drawn" % form)
		assert_eq(float(line.call(0.0)), 0.0, "%s: its lines start from nothing" % form)
		assert_eq(float(pill.call(0.0)), 0.0, "%s: its pill starts from nothing" % form)
		var line_rise: float = _rise_seconds(line)
		var pill_rise: float = _rise_seconds(pill)
		assert_true(line_rise >= UiStyle.LIGHT_EASE_MIN - 0.005, "%s: the lines take %.3f s from nothing to whole" % [form, line_rise])
		assert_true(pill_rise >= UiStyle.LIGHT_EASE_MIN - 0.005, "%s: the pill takes %.3f s from nothing to whole" % [form, pill_rise])
	# The played ghost arrives on the strength a finished step is drawn at, so
	# the picture does not jump when a step ends.
	for form: StringName in LookLevel.FOLLOW_GHOSTS:
		assert_near(FollowMarks.line_alpha(form, FollowPlan.PLAY_ALPHA, true), FollowMarks.line_alpha(form, FollowPlan.PLAY_ALPHA))
		assert_near(FollowMarks.pill_alpha(form, FollowPlan.PLAY_ALPHA, true), FollowMarks.pill_alpha(form, FollowPlan.PLAY_ALPHA))
	# The outline form is whole only at the end of the appear.
	assert_true(FollowMarks.line_alpha(LookLevel.GHOST_OUTLINE, FollowPlan.STILL_ALPHA, true) < 0.75, "outline: the still strength on the way up is not yet whole")
	assert_eq(FollowMarks.line_alpha(LookLevel.GHOST_OUTLINE, FollowPlan.PLAY_ALPHA, true), 1.0, "outline: whole at the played strength")
