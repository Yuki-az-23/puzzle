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


## A step as FollowPlan.steps() gives it, its taps by THE TAP CYCLE.
func _step(kind: StringName, pos: Vector2i, from: Vector2i, dir_from: Vector2i, dir: Vector2i) -> Dictionary:
	var taps: int = FollowPlan.clear_taps(dir_from) if kind == FollowPlan.KIND_REMOVE else FollowPlan.cycle_taps(dir_from, dir)
	return {"kind": kind, "type": KIN, "pos": pos, "from": from, "dir_from": dir_from, "dir": dir, "taps": taps}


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


## THE SWAP CELL: a mark that waits for the operator on its cell to leave
## draws nothing; the cell shows that operator's extra mark alone.
func test_a_waiting_mark_has_no_parts() -> void:
	var waiting: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(1, 1), Vector2i.UP, Vector2i.ZERO, Vector2i(1, 1))
	waiting["waits"] = GameTypes.OpType.SUBTRACTOR
	assert_eq(FollowMarks.mark_parts(waiting), [] as Array[StringName])
	waiting["waits"] = -1
	assert_true(FollowMarks.mark_parts(waiting).has(FollowMarks.PART_PILL), "waits -1: the place mark")
	var held: Array = [{"type": GameTypes.OpType.SUBTRACTOR, "pos": Vector2i(1, 1), "dir": Vector2i.DOWN}]
	var target: Array = [{"type": KIN, "pos": Vector2i(1, 1), "dir": Vector2i.UP, "order": 1}]
	var drawn: Array[Dictionary] = []
	for mark: Dictionary in FollowPlan.marks(held, target, null):
		if not FollowMarks.mark_parts(mark).is_empty():
			drawn.append(mark)
	assert_eq(drawn.size(), 1, "one mark is drawn on the swap cell")
	assert_eq(drawn[0]["state"], FollowPlan.STATE_EXTRA, "and it is the removal's")


## THE HAND-OVER: at the end of the demo of a swap cell the place mark the
## played picture leaves fades out and the still picture's extra mark fades
## in; marks both pictures share are kept.
func test_the_hand_over_eases_onto_the_still_marks() -> void:
	var held: Array = [
		{"type": GameTypes.OpType.SUBTRACTOR, "pos": Vector2i(1, 1), "dir": Vector2i.DOWN},
		{"type": KIN, "pos": Vector2i(0, 0), "dir": Vector2i.RIGHT},
	]
	var target: Array = [
		{"type": KIN, "pos": Vector2i(1, 1), "dir": Vector2i.RIGHT, "order": 1},
		{"type": KIN, "pos": Vector2i(0, 0), "dir": Vector2i.DOWN, "order": 2},
		{"type": KIN, "pos": Vector2i(2, 2), "dir": Vector2i.RIGHT, "order": 3},
	]
	var steps: Array[Dictionary] = FollowPlan.steps(held, target, null)
	var still: Array[Dictionary] = FollowPlan.marks(held, target, null)
	var plan: Dictionary = FollowMarks.hand_over(steps, steps.size(), still)
	var faded: Array[Vector2i] = []
	for i: int in plan["fade_out"]:
		faded.append(steps[i]["pos"])
	assert_eq(faded, [Vector2i(1, 1)] as Array[Vector2i], "only the swap cell's place fades out")
	var arriving: Array = plan["fade_in"]
	assert_eq(arriving.size(), 1)
	assert_eq(arriving[0]["state"], FollowPlan.STATE_EXTRA, "the Tide's extra mark fades in")
	assert_eq(arriving[0]["pos"], Vector2i(1, 1))
	var none: Dictionary = FollowMarks.hand_over(steps, steps.size(), null)
	assert_eq(none["fade_out"].size() + none["fade_in"].size(), 0, "no still marks given: no hand-over")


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
	var steps: Array[Dictionary] = FollowPlan.steps(current, target, null)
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


## A removal being played marks the operator that goes with the extra mark
## (the dim edge), the still picture's own; a finished one leaves nothing
## (draw_pose() skips it), and no part of it is red or text.
func test_a_removal_marks_the_operator_that_goes() -> void:
	var step: Dictionary = _step(FollowPlan.KIND_REMOVE, Vector2i(2, 2), Vector2i(2, 2), Vector2i.LEFT, Vector2i.LEFT)
	assert_eq(step["taps"], 2, "left, up, cleared")
	var mark: Dictionary = FollowMarks.mark_of_step(step)
	assert_eq(mark["state"], FollowPlan.STATE_EXTRA)
	assert_eq(mark["pos"], Vector2i(2, 2))
	assert_eq(mark["have_dir"], Vector2i.LEFT)
	assert_eq(FollowMarks.mark_parts(mark), [FollowMarks.PART_DIM_EDGE] as Array[StringName])
	# The still picture of the same board (reduced motion) says it with the
	# same mark.
	var current: Array = [{"type": KIN, "pos": Vector2i(2, 2), "dir": Vector2i.LEFT}]
	var marks: Array[Dictionary] = FollowPlan.marks(current, [], null)
	assert_eq(marks.size(), 1)
	assert_eq(FollowMarks.mark_parts(marks[0]), FollowMarks.mark_parts(mark))


## The removal's ghost falls from whole to nothing over REMOVE_FADE_SEC
## after the tap on up (THE TAP CYCLE: tap rings, no hold ring), in either
## form, no faster than the light rule, and no ring shows while it falls.
func test_a_removal_fades_after_its_last_tap() -> void:
	var steps: Array = [_step(FollowPlan.KIND_REMOVE, Vector2i(1, 1), Vector2i(1, 1), Vector2i.UP, Vector2i.UP)]
	assert_eq(steps[0]["taps"], 1, "up: one tap clears it")
	var fade_from: float = FollowPlan.LEAD_SEC + FollowPlan.APPEAR_SEC + FollowPlan.TAP_SEC
	for form: StringName in LookLevel.FOLLOW_GHOSTS:
		var whole_until: float = -1.0
		var dark_from: float = -1.0
		var t: float = fade_from - 0.1
		while t <= fade_from + FollowPlan.REMOVE_FADE_SEC + 0.1:
			var pose: Dictionary = FollowPlan.pose_at(steps, t)
			var ghost: Dictionary = pose["ghost"]
			var line: float = FollowMarks.line_alpha(form, float(ghost.get("alpha", 0.0)), true)
			assert_false(pose.has("hold"), "no hold ring")
			if t > fade_from + 0.001:
				assert_true((pose["tap"] as Dictionary).is_empty(), "%s: the ring has gone with its beat" % form)
			if line >= FollowMarks.line_alpha(form, FollowPlan.PLAY_ALPHA, true) - 0.0001:
				whole_until = t
			elif line <= 0.0001 and dark_from < 0.0:
				dark_from = t
			t += 1.0 / 240.0
		assert_true(whole_until >= 0.0 and dark_from > whole_until, "%s: whole, then gone" % form)
		assert_true(dark_from - whole_until >= UiStyle.LIGHT_EASE_MIN - 0.01, "%s: the fade takes %.3f s" % [form, dark_from - whole_until])


## ONE FRAME A CELL: on the now frame's cell a mark leaves out its dashed
## edge (the frame is that cell's edge); elsewhere nothing changes.
func test_the_frame_cell_has_no_second_edge() -> void:
	var cell: Vector2i = Vector2i(2, 1)
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.ZERO, cell)
	assert_eq(FollowMarks.mark_parts(place, FollowMarks.NO_CELL, Vector2i.ZERO, cell), [FollowMarks.PART_PILL, FollowMarks.PART_TICK] as Array[StringName], "a place: the pill and the tick in the frame")
	assert_eq(FollowMarks.mark_parts(place, FollowMarks.NO_CELL, Vector2i.ZERO, Vector2i(0, 0)), FollowMarks.mark_parts(place), "a frame elsewhere changes nothing")
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, cell, Vector2i.LEFT, Vector2i.LEFT, cell)
	assert_true(FollowMarks.mark_parts(extra, FollowMarks.NO_CELL, Vector2i.ZERO, cell).is_empty(), "a removal: the frame alone")
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(4, 1), Vector2i.DOWN, Vector2i.RIGHT, cell)
	var moved: Array[StringName] = FollowMarks.mark_parts(move, FollowMarks.NO_CELL, Vector2i.ZERO, cell)
	assert_true(not moved.has(FollowMarks.PART_SOURCE) and moved.has(FollowMarks.PART_ARROW) and moved.has(FollowMarks.PART_EDGE) and moved.has(FollowMarks.PART_PILL),
		"a move framed on its source: the arrow and the dashed target stay, the source edge is the frame")


## THE SWAP CELL under the frame: nothing of the wanted operator is drawn
## over the one that goes first.
func test_a_framed_swap_cell_shows_only_the_operator_that_goes() -> void:
	var cell: Vector2i = Vector2i(3, 0)
	var waits: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.LEFT, Vector2i.ZERO, cell)
	waits["waits"] = KIN
	waits["type"] = GameTypes.OpType.SUBTRACTOR
	for ghost: Vector2i in [FollowMarks.NO_CELL, cell]:
		assert_true(FollowMarks.mark_parts(waits, ghost, Vector2i.LEFT, cell).is_empty(), "no pill, edge or glyph of the wanted Tide (ghost %s)" % ghost)


## THE NOW FRAME's motion (pure): it rises from nothing over the light rule,
## glides to another cell at full strength (jumps under reduced motion), and
## leaves at once with the marks.
func test_the_now_frame_rises_glides_and_leaves() -> void:
	var state: Dictionary = FollowMarks.frame_none()
	assert_eq(state["cell"], FollowMarks.NO_CELL)
	state = FollowMarks.step_frame(state, Vector2i(1, 2), 0.0, false)
	assert_eq(state["cell"], Vector2i(1, 2))
	assert_eq(state["at"], Vector2(1.0, 2.0), "a new frame starts on its cell")
	assert_eq(float(state["level"]), 0.0, "and from nothing")
	var seconds: float = 0.0
	var dt: float = 1.0 / 60.0
	while float(state["level"]) < 1.0 and seconds < 5.0:
		state = FollowMarks.step_frame(state, Vector2i(1, 2), dt, false)
		seconds += dt
	assert_true(seconds >= UiStyle.LIGHT_EASE_MIN - 0.02, "it rises no faster than the light rule (%.2f s)" % seconds)
	state = FollowMarks.step_frame(state, Vector2i(3, 2), dt, false)
	assert_eq(state["cell"], Vector2i(3, 2), "the next step's cell at once")
	assert_true(Vector2(state["at"]).x > 1.0 and Vector2(state["at"]).x < 3.0, "gliding there (%s)" % state["at"])
	assert_eq(float(state["level"]), 1.0, "at full strength")
	var glide: float = dt
	while Vector2(state["at"]) != Vector2(3.0, 2.0) and glide < 2.0:
		state = FollowMarks.step_frame(state, Vector2i(3, 2), dt, false)
		glide += dt
	assert_true(glide <= FollowMarks.FRAME_GLIDE_SEC + dt * 2.0, "the glide takes FRAME_GLIDE_SEC (%.2f s)" % glide)
	var still: Dictionary = FollowMarks.step_frame(state, Vector2i(0, 0), dt, true)
	assert_eq(still["at"], Vector2(0.0, 0.0), "reduced motion: it jumps")
	assert_eq(FollowMarks.step_frame(state, FollowMarks.NO_CELL, dt, false), FollowMarks.frame_none(), "the guide ends: it leaves at once")
	for i: int in 60:
		state = FollowMarks.step_frame(state, Vector2i(3, 2), dt, false)
	assert_eq(float(state["settled"]), 1.0, "settled on its cell")
	assert_eq(FollowMarks.step_frame(state, Vector2i(3, 2), dt, false), state, "at rest it does not change (no redraw)")


## ONE FRAME A CELL, eased (2026-12-12 review): the edge the frame replaces
## falls while the frame rises, over the light rule, never in one frame; a
## frame that glides to a cell hands over only once it stands there.
func test_the_frame_hands_over_the_edge_with_eased_alphas() -> void:
	var cell: Vector2i = Vector2i(2, 1)
	var dt: float = 1.0 / 60.0
	var state: Dictionary = FollowMarks.frame_none()
	assert_eq(FollowMarks.frame_edge_share(state, cell), 1.0, "no frame: the edge is whole")
	state = FollowMarks.step_frame(state, cell, dt, false)
	var share: float = FollowMarks.frame_edge_share(state, cell)
	assert_true(share > 0.9, "the first frame of the frame: the edge is still nearly whole (%.3f)" % share)
	assert_near(share + float(state["level"]), 1.0, "the edge falls exactly as the frame rises")
	assert_eq(FollowMarks.frame_edge_share(state, Vector2i(0, 0)), 1.0, "another cell's edge is untouched")
	var seconds: float = dt
	var last: float = share
	while FollowMarks.frame_edge_share(state, cell) > 0.0 and seconds < 5.0:
		state = FollowMarks.step_frame(state, cell, dt, false)
		seconds += dt
		var now: float = FollowMarks.frame_edge_share(state, cell)
		assert_true(last - now <= dt / UiStyle.LIGHT_EASE_MIN + 0.0001, "no faster than the light rule (%.3f -> %.3f)" % [last, now])
		last = now
	assert_true(seconds >= UiStyle.LIGHT_EASE_MIN - 0.02, "it falls over LIGHT_EASE_MIN (%.2f s)" % seconds)
	# A glide: the new cell's edge stays whole until the frame stands there.
	var other: Vector2i = Vector2i(4, 1)
	state = FollowMarks.step_frame(state, other, dt, false)
	assert_eq(FollowMarks.frame_edge_share(state, other), 1.0, "gliding: the target's edge is whole")
	while Vector2(state["at"]) != Vector2(other):
		state = FollowMarks.step_frame(state, other, dt, false)
	assert_true(FollowMarks.frame_edge_share(state, other) > 0.9, "arrived: the hand-over starts, not a cut (%.3f)" % FollowMarks.frame_edge_share(state, other))
	# What is handed over: exactly the parts the frame leaves out.
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.ZERO, cell)
	assert_eq(FollowMarks.handed_over(place, FollowMarks.NO_CELL, Vector2i.ZERO, cell), [FollowMarks.PART_EDGE] as Array[StringName])
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, cell, Vector2i.LEFT, Vector2i.LEFT, cell)
	assert_eq(FollowMarks.handed_over(extra, FollowMarks.NO_CELL, Vector2i.ZERO, cell), [FollowMarks.PART_DIM_EDGE] as Array[StringName])
	assert_true(FollowMarks.handed_over(place, FollowMarks.NO_CELL, Vector2i.ZERO, Vector2i(0, 0)).is_empty(), "a frame elsewhere hands nothing over")


func test_the_now_frame_differs_from_the_cursor_by_shape() -> void:
	for cell: float in [24.0, 40.0, 64.0, 104.0]:
		for cursor: float in [float(UiStyle.BORDER_FOCUS), float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST)]:
			var width: float = FollowMarks.frame_width(cursor, cell)
			assert_true(width >= cursor + 1.0, "cell %.0f: thicker than the cursor ring (%.1f > %.1f)" % [cell, width, cursor])
	assert_true(FollowMarks.frame_glow(LookLevel.GHOST_GLASS, false), "glass: lit")
	assert_false(FollowMarks.frame_glow(LookLevel.GHOST_GLASS, true), "reduced motion: no glow")
	assert_false(FollowMarks.frame_glow(LookLevel.GHOST_OUTLINE, false), "high contrast: no glow")
	assert_true(FollowMarks.frame_inner(LookLevel.GHOST_OUTLINE) and not FollowMarks.frame_inner(LookLevel.GHOST_GLASS), "high contrast: the inner line instead")
	assert_eq(FollowMarks.mark_color(LookLevel.GHOST_OUTLINE), ThemePalette.focus(), "high contrast: focus.ring")
	assert_eq(FollowMarks.mark_color(LookLevel.GHOST_GLASS), ThemePalette.solus(), "glass: light.solus, never red")
