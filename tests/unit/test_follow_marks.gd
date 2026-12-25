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
	assert_eq(parts, [FollowMarks.PART_PILL] as Array[StringName], "the ghost pill alone; its own chevron is the one arrow (phone audit F3)")


## ONE MOVE AT A TIME (r17_32-08): only the next step's move, the one whose
## piece has the now frame, shows its way and the edge of the cell it goes to.
## A later one is its ghost alone, so nobody asks which ghost belongs to the
## framed piece.
func test_only_the_framed_move_shows_its_way() -> void:
	var from: Vector2i = Vector2i(2, 2)
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(3, 3), Vector2i.UP, Vector2i.RIGHT, from)
	for elsewhere: Vector2i in [FollowMarks.NO_CELL, Vector2i(0, 0), Vector2i(3, 3)]:
		assert_eq(FollowMarks.mark_parts(move, FollowMarks.NO_CELL, Vector2i.ZERO, elsewhere), [FollowMarks.PART_PILL] as Array[StringName], "the frame at %s: a later move is its ghost" % elsewhere)
	var next: Array[StringName] = FollowMarks.mark_parts(move, FollowMarks.NO_CELL, Vector2i.ZERO, from)
	assert_eq(next, [FollowMarks.PART_EDGE, FollowMarks.PART_PILL, FollowMarks.PART_ARROW] as Array[StringName], "its piece framed: the dashed cell, the ghost, the arrow over them")
	# One arrow at a time, whatever the wave asks for.
	var other: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(0, 3), Vector2i.UP, Vector2i.RIGHT, Vector2i(0, 1))
	var arrows: int = 0
	for mark: Dictionary in [move, other]:
		arrows += int(FollowMarks.mark_parts(mark, FollowMarks.NO_CELL, Vector2i.ZERO, from).has(FollowMarks.PART_ARROW))
	assert_eq(arrows, 1, "two moves left: one arrow")


## The framed step's ghost is clearer than the later ones', in both forms of
## a step that sets a piece down.
func test_the_framed_ghost_is_clearer_than_the_later_ones() -> void:
	for form: StringName in [LookLevel.GHOST_GLASS, LookLevel.GHOST_OUTLINE]:
		var later: float = FollowMarks.pill_alpha(form, FollowPlan.STILL_ALPHA)
		var framed: float = FollowMarks.framed_pill_alpha(form, 1.0)
		assert_true(framed >= later + 0.15, "%s: %.2f in the frame, %.2f later" % [form, framed, later])


func test_parts_of_a_turn_have_no_pill() -> void:
	var turn: Dictionary = _mark(FollowPlan.STATE_TURN, Vector2i(2, 1), Vector2i.RIGHT, Vector2i.UP, Vector2i(2, 1))
	assert_eq(FollowMarks.mark_parts(turn), [FollowMarks.PART_WANTED, FollowMarks.PART_GLYPH] as Array[StringName], "the head to come and the turn sign")


func test_parts_of_an_extra_are_a_dim_edge() -> void:
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, Vector2i(0, 0), Vector2i.RIGHT, Vector2i.RIGHT, Vector2i(0, 0))
	assert_eq(FollowMarks.mark_parts(extra), [FollowMarks.PART_DIM_EDGE] as Array[StringName])


## THE PLAYED PICTURE: the step being played says more than its still mark: the
## dashed edge of its cell, and for a move the dim edge of the cell it leaves
## and its arrow.
func test_the_played_step_shows_its_cells() -> void:
	var cell: Vector2i = Vector2i(3, 3)
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.ZERO, cell)
	assert_eq(FollowMarks.played_parts(place), [FollowMarks.PART_EDGE, FollowMarks.PART_PILL] as Array[StringName], "a place")
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.RIGHT, Vector2i(2, 2))
	assert_eq(FollowMarks.played_parts(move), [FollowMarks.PART_SOURCE, FollowMarks.PART_EDGE, FollowMarks.PART_PILL, FollowMarks.PART_ARROW] as Array[StringName], "a move")
	var turn: Dictionary = _mark(FollowPlan.STATE_TURN, cell, Vector2i.DOWN, Vector2i.RIGHT, cell)
	assert_eq(FollowMarks.played_parts(turn), FollowMarks.mark_parts(turn), "a turn: its still mark")
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, cell, Vector2i.DOWN, Vector2i.DOWN, cell)
	assert_eq(FollowMarks.played_parts(extra), FollowMarks.mark_parts(extra), "a removal: its still mark")


## What only the played picture has goes without a cut: a finished step's edges
## and arrow fall while the next ghost comes up, the last one's over the
## settle; and when the first step is a move, its own come back over the
## settle, because it is the still picture's framed step. At no time does the
## demo show more than one arrow whole, and nothing jumps.
func test_a_finished_step_gives_up_its_arrow_slowly() -> void:
	var steps: Array = [
		_step(FollowPlan.KIND_MOVE, Vector2i(3, 0), Vector2i(1, 0), RIGHT, DOWN),
		_step(FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(1, 2), RIGHT, RIGHT),
		_step(FollowPlan.KIND_PLACE, Vector2i(0, 3), Vector2i(0, 3), RIGHT, RIGHT),
	]
	var dt: float = 1.0 / 60.0
	var last: Array[float] = [0.0, 0.0, 0.0]
	var t: float = 0.0
	var most: float = 0.0
	while t < FollowPlan.duration(steps) + dt:
		var pose: Dictionary = FollowPlan.pose_at(steps, minf(t, FollowPlan.duration(steps)))
		var whole: int = 0
		for index: int in int(pose["done_steps"]):
			var share: float = FollowMarks.played_share(index, steps, pose)
			if last[index] > 0.0 or index == 0:
				most = maxf(most, last[index] - share)
			whole += int(share >= 0.999)
			last[index] = share
		assert_true(whole <= 1, "%.2f s: %d finished steps show their way whole" % [t, whole])
		t += dt
	assert_true(most <= dt / UiStyle.LIGHT_EASE_MIN + 0.01, "no fall faster than the light rule (%.3f in a frame)" % most)
	assert_eq(last, [1.0, 0.0, 0.0] as Array[float], "at the end: the first step's way alone, as the still picture has it")
	var place_first: Array = [steps[2], steps[0]]
	var end: Dictionary = FollowPlan.pose_at(place_first, FollowPlan.duration(place_first))
	assert_eq(FollowMarks.played_share(0, place_first, end), 0.0, "a first step that places a piece: its ghost alone, in the frame")
	assert_eq(FollowMarks.played_share(1, place_first, end), 0.0, "and the later move's arrow is gone")


## A move's edge and arrow come and go with the now frame: whole with a frame
## that came up from nothing (the played picture ended on them), rising as a
## frame that glided there settles, falling on the cell it has left.
func test_a_move_s_way_comes_and_goes_with_the_frame() -> void:
	var dt: float = 1.0 / 60.0
	var first: Vector2i = Vector2i(1, 1)
	var second: Vector2i = Vector2i(4, 2)
	assert_eq(FollowMarks.next_share(FollowMarks.frame_none(), first), 0.0, "no frame, no way")
	assert_eq(FollowMarks.next_share(FollowMarks.frame_on(first), first), 1.0, "a hint's frame has it at once")
	var state: Dictionary = FollowMarks.step_frame(FollowMarks.frame_none(), first, dt, false)
	assert_eq(FollowMarks.next_share(state, first), 1.0, "a frame that comes up from nothing")
	assert_eq(FollowMarks.next_share(state, second), 0.0, "and no other step's")
	for i: int in 60:
		state = FollowMarks.step_frame(state, first, dt, false)
	state = FollowMarks.step_frame(state, second, dt, false)
	var falling: float = FollowMarks.next_share(state, first)
	var rising: float = FollowMarks.next_share(state, second)
	assert_true(falling > 0.9 and rising < 0.1, "the frame just left: %.2f there, %.2f on the new cell" % [falling, rising])
	for i: int in 90:
		state = FollowMarks.step_frame(state, second, dt, false)
		var now_first: float = FollowMarks.next_share(state, first)
		var now_second: float = FollowMarks.next_share(state, second)
		assert_true(absf(now_first - falling) <= dt / UiStyle.LIGHT_EASE_MIN + 0.001 and absf(now_second - rising) <= dt / UiStyle.LIGHT_EASE_MIN + 0.001, "frame %d: %.2f and %.2f, no jump" % [i, now_first, now_second])
		falling = now_first
		rising = now_second
	assert_eq([falling, rising], [0.0, 1.0], "at rest: the framed step's way alone")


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
	assert_eq(turned, [FollowMarks.PART_WANTED, FollowMarks.PART_GLYPH] as Array[StringName], "the turn form on the empty cell")
	var unknown: Array[StringName] = FollowMarks.mark_parts(place, cell)
	assert_true(unknown.has(FollowMarks.PART_GLYPH) and not unknown.has(FollowMarks.PART_PILL), "an unknown facing reads as a turn")
	var facing: Array[StringName] = FollowMarks.mark_parts(place, cell, Vector2i.DOWN)
	assert_true(facing.is_empty(), "already facing the wanted way: the board's ghost says it all")
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.RIGHT, Vector2i(0, 0))
	var moved: Array[StringName] = FollowMarks.mark_parts(move, cell, Vector2i.DOWN, Vector2i(0, 0))
	assert_true(moved.has(FollowMarks.PART_ARROW) and not moved.has(FollowMarks.PART_PILL), "the framed move keeps its arrow")
	var turn: Dictionary = _mark(FollowPlan.STATE_TURN, cell, Vector2i.DOWN, Vector2i.UP, cell)
	assert_eq(FollowMarks.mark_parts(turn, cell, Vector2i.RIGHT), FollowMarks.mark_parts(turn), "a turn mark is on a taken cell: no ghost there")


## The turn sign on a cell with the board's own ghost turns that ghost: it
## starts from the way the ghost faces, not from the piece of the plan.
func test_the_sign_turns_the_boards_ghost() -> void:
	var cell: Vector2i = Vector2i(2, 0)
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.ZERO, cell)
	assert_eq(FollowMarks.under_ghost(place, cell, Vector2i.RIGHT)["have_dir"], Vector2i.RIGHT)
	assert_eq(FollowMarks.under_ghost(place, Vector2i(1, 1), Vector2i.RIGHT), place, "a ghost elsewhere")
	assert_eq(FollowMarks.under_ghost(place, FollowMarks.NO_CELL, Vector2i.RIGHT), place, "no ghost")
	var turn: Dictionary = _mark(FollowPlan.STATE_TURN, cell, Vector2i.DOWN, Vector2i.UP, cell)
	assert_eq(FollowMarks.under_ghost(turn, cell, Vector2i.RIGHT), turn, "a piece stands there: no ghost")


## ONE ARROW (phone audit F3: a ghost had its chevron and a tick beside it,
## read as two arrows): a cell with a pill that already faces the wanted way
## never has the head to come too; that stands only where the piece there
## still faces another way, always with the turn sign.
func test_a_cell_never_shows_two_arrows_the_same_way() -> void:
	var cell: Vector2i = Vector2i(1, 1)
	for state: StringName in [FollowPlan.STATE_EMPTY, FollowPlan.STATE_TURN, FollowPlan.STATE_EXTRA]:
		for from: Vector2i in [cell, Vector2i(0, 0)]:
			for ghost: Vector2i in [FollowMarks.NO_CELL, cell]:
				for ghost_dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
					for frame: Vector2i in [FollowMarks.NO_CELL, cell]:
						var parts: Array[StringName] = FollowMarks.mark_parts(_mark(state, cell, Vector2i.LEFT, Vector2i.UP, from), ghost, ghost_dir, frame)
						var what: String = "%s from %s ghost %s %s frame %s: %s" % [state, from, ghost, ghost_dir, frame, parts]
						assert_false(parts.has(FollowMarks.PART_PILL) and parts.has(FollowMarks.PART_WANTED), what)
						if state == FollowPlan.STATE_EMPTY and ghost == cell and ghost_dir == Vector2i.LEFT:
							assert_false(parts.has(FollowMarks.PART_WANTED), what)
						if state == FollowPlan.STATE_TURN:
							assert_true(parts.has(FollowMarks.PART_WANTED), what)
						assert_eq(parts.has(FollowMarks.PART_WANTED), parts.has(FollowMarks.PART_GLYPH), what)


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
	assert_true(FollowMarks.played_parts(move).has(FollowMarks.PART_ARROW), "while it plays it shows its way")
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
	assert_eq(FollowMarks.pill_alpha(glass, 0.0), 0.0)
	# The piece being shown reads at once (phone audit F3): played, and in
	# the now frame.
	assert_true(FollowMarks.pill_alpha(glass, FollowPlan.PLAY_ALPHA) >= 0.8, "a played ghost is clear (%.2f)" % FollowMarks.pill_alpha(glass, FollowPlan.PLAY_ALPHA))
	assert_true(FollowMarks.framed_pill_alpha(glass, 1.0) >= 0.75, "the ghost in the now frame is clear (%.2f)" % FollowMarks.framed_pill_alpha(glass, 1.0))
	assert_true(FollowMarks.framed_pill_alpha(glass, 1.0) < 1.0, "and still no placed piece")
	assert_eq(FollowMarks.framed_pill_alpha(glass, 0.0), FollowMarks.pill_alpha(glass, FollowPlan.STILL_ALPHA), "it rises with the frame from the still strength")
	assert_true(FollowMarks.framed_pill_alpha(outline, 1.0) >= FollowMarks.OUTLINE_PILL_ALPHA)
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
	assert_eq(FollowMarks.mark_parts(place, FollowMarks.NO_CELL, Vector2i.ZERO, cell), [FollowMarks.PART_PILL] as Array[StringName], "a place: the pill alone in the frame, its chevron the one arrow")
	assert_eq(FollowMarks.mark_parts(place, FollowMarks.NO_CELL, Vector2i.ZERO, Vector2i(0, 0)), FollowMarks.mark_parts(place), "a frame elsewhere changes nothing")
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, cell, Vector2i.LEFT, Vector2i.LEFT, cell)
	assert_true(FollowMarks.mark_parts(extra, FollowMarks.NO_CELL, Vector2i.ZERO, cell).is_empty(), "a removal: the frame alone")
	var move: Dictionary = _mark(FollowPlan.STATE_EMPTY, Vector2i(4, 1), Vector2i.DOWN, Vector2i.RIGHT, cell)
	var moved: Array[StringName] = FollowMarks.mark_parts(move, FollowMarks.NO_CELL, Vector2i.ZERO, cell)
	assert_true(not moved.has(FollowMarks.PART_SOURCE) and moved.has(FollowMarks.PART_ARROW) and moved.has(FollowMarks.PART_EDGE) and moved.has(FollowMarks.PART_PILL),
		"a move framed on its source: the arrow and the dashed target stay, the source edge is the frame")
	# A turn keeps its sign and the head to come in the frame: both stand
	# inside the cell, off the frame's line (r17_32-02; until then the head
	# alone, filled, beside the piece's own).
	for want: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var turn: Dictionary = _mark(FollowPlan.STATE_TURN, cell, want, Vector2i.UP, cell)
		assert_eq(FollowMarks.mark_parts(turn, FollowMarks.NO_CELL, Vector2i.ZERO, cell), [FollowMarks.PART_WANTED, FollowMarks.PART_GLYPH] as Array[StringName], "a turn in the frame, to %s" % want)
		assert_true(FollowMarks.handed_over(turn, FollowMarks.NO_CELL, Vector2i.ZERO, cell).is_empty(), "nothing of it goes when the frame comes")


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
	# The cell the frame left: its edge comes back and its ghost dims the
	# same way, never in one frame.
	assert_near(FollowMarks.framed_share(state, other), 1.0 - FollowMarks.frame_edge_share(state, other), "the two shares are one")
	for i: int in 60:
		state = FollowMarks.step_frame(state, other, dt, false)
	state = FollowMarks.step_frame(state, cell, dt, false)
	var left: float = FollowMarks.framed_share(state, other)
	assert_true(left > 0.9 and left < 1.0, "just left: the old cell still has the frame's look, falling (%.3f)" % left)
	seconds = dt
	while FollowMarks.framed_share(state, other) > 0.0 and seconds < 5.0:
		state = FollowMarks.step_frame(state, cell, dt, false)
		seconds += dt
	assert_true(seconds >= UiStyle.LIGHT_EASE_MIN - 0.02, "it falls over LIGHT_EASE_MIN too (%.2f s)" % seconds)
	assert_eq(FollowMarks.framed_share(FollowMarks.frame_none(), cell), 0.0, "no frame: no cell has its look")
	# What is handed over: exactly the parts the frame leaves out.
	var place: Dictionary = _mark(FollowPlan.STATE_EMPTY, cell, Vector2i.DOWN, Vector2i.ZERO, cell)
	assert_true(FollowMarks.handed_over(place, FollowMarks.NO_CELL, Vector2i.ZERO, cell).is_empty(), "a place has no edge of its own to hand over")
	var extra: Dictionary = _mark(FollowPlan.STATE_EXTRA, cell, Vector2i.LEFT, Vector2i.LEFT, cell)
	assert_eq(FollowMarks.handed_over(extra, FollowMarks.NO_CELL, Vector2i.ZERO, cell), [FollowMarks.PART_DIM_EDGE] as Array[StringName])
	assert_true(FollowMarks.handed_over(extra, FollowMarks.NO_CELL, Vector2i.ZERO, Vector2i(0, 0)).is_empty(), "a frame elsewhere hands nothing over")


## THE NOW FRAME (phone audit F3): one thin line, 2 to 3 px and between them
## 6 % of the cell, with a soft glow outside it. It
## differs from the keyboard cursor's ring by that glow and by being warm, in
## high contrast by its second line, never by colour alone.
func test_the_now_frame_is_one_thin_line() -> void:
	for cell: float in [22.0, 24.0, 30.0, 40.0, 50.0, 64.0, 104.0]:
		for cursor: float in [float(UiStyle.BORDER_FOCUS), float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST)]:
			var width: float = FollowMarks.frame_width(LookLevel.GHOST_GLASS, cursor, cell)
			assert_true(width <= maxf(2.0, cell * 0.06) + 0.001 and width <= 3.0, "cell %.0f: at most 6 %% of the cell and 3 px (%.2f)" % [cell, width])
			assert_true(width >= 2.0, "cell %.0f: at least 2 px, so a phone's small cells show it (%.2f)" % [cell, width])
			var contrast: float = FollowMarks.frame_width(LookLevel.GHOST_OUTLINE, cursor, cell)
			assert_true(contrast >= 2.0 and contrast <= cursor + 1.0, "cell %.0f: high contrast keeps a strong line (%.2f)" % [cell, contrast])
			assert_true(contrast <= maxf(2.0, cell * 0.08) + 0.001, "cell %.0f: and leaves the piece its room (%.2f)" % [cell, contrast])


func test_the_now_frame_differs_from_the_cursor_by_shape() -> void:
	assert_true(FollowMarks.frame_glow(LookLevel.GHOST_GLASS, false), "glass: lit")
	assert_false(FollowMarks.frame_glow(LookLevel.GHOST_GLASS, true), "reduced motion: no glow")
	assert_false(FollowMarks.frame_glow(LookLevel.GHOST_OUTLINE, false), "high contrast: no glow")
	assert_true(FollowMarks.frame_inner(LookLevel.GHOST_OUTLINE) and not FollowMarks.frame_inner(LookLevel.GHOST_GLASS), "high contrast: the inner line instead")
	assert_eq(FollowMarks.mark_color(LookLevel.GHOST_OUTLINE), ThemePalette.focus(), "high contrast: focus.ring")
	assert_eq(FollowMarks.mark_color(LookLevel.GHOST_GLASS), ThemePalette.solus(), "glass: light.solus, never red")


## THE PATH UNDER A DEMO (phone audit): the path preview opens in a cell only
## when the ghost of its step stands there. Before that the hole would show
## nothing and read as a broken path.
func test_a_demo_opens_the_path_only_where_its_ghost_stands() -> void:
	var first: Vector2i = Vector2i(2, 1)
	var second: Vector2i = Vector2i(4, 3)
	var steps: Array = [
		_step(FollowPlan.KIND_PLACE, first, first, RIGHT, RIGHT),
		_step(FollowPlan.KIND_PLACE, second, second, RIGHT, DOWN),
	]
	assert_true(FollowMarks.pose_cells(FollowPlan.pose_at(steps, 0.0), steps).is_empty(), "at the start the path is whole")
	var most: int = 0
	var t: float = 0.0
	while t < FollowPlan.duration(steps):
		var pose: Dictionary = FollowPlan.pose_at(steps, t)
		var cells: Dictionary[Vector2i, bool] = FollowMarks.pose_cells(pose, steps)
		assert_true(cells.size() >= most, "%.2f s: a cell that has opened stays open" % t)
		most = maxi(most, cells.size())
		var ghost: Dictionary = pose["ghost"]
		for index: int in steps.size():
			var pos: Vector2i = steps[index]["pos"]
			var strength: float = 0.0
			if index < int(pose["done_steps"]):
				strength = 1.0
			elif index == int(pose["done_steps"]) and not ghost.is_empty():
				strength = float(ghost["alpha"]) / FollowPlan.PLAY_ALPHA
			if strength <= 0.0:
				assert_false(cells.has(pos), "%.2f s: nothing is drawn at %s yet, so the path runs on" % [t, pos])
			elif strength >= 1.0:
				assert_true(cells.has(pos), "%.2f s: the path does not run through the ghost at %s" % [t, pos])
		t += 0.02
	assert_eq(FollowMarks.pose_cells(FollowPlan.pose_at(steps, FollowPlan.duration(steps)), steps).size(), 2, "at the end both")


## A move's ghost slides over other cells: the path under it stays whole and
## opens in the cell where the piece comes to rest.
func test_a_sliding_ghost_opens_the_path_where_it_arrives() -> void:
	var from: Vector2i = Vector2i(0, 2)
	var to: Vector2i = Vector2i(3, 2)
	var steps: Array = [_step(FollowPlan.KIND_MOVE, to, from, RIGHT, RIGHT)]
	var opened: bool = false
	var t: float = 0.0
	while t <= FollowPlan.duration(steps):
		var pose: Dictionary = FollowPlan.pose_at(steps, t)
		var cells: Dictionary[Vector2i, bool] = FollowMarks.pose_cells(pose, steps)
		var ghost: Dictionary = pose["ghost"]
		if not ghost.is_empty() and Vector2i((ghost["at"] as Vector2).round()) != to:
			assert_true(cells.is_empty(), "%.2f s: the ghost is on its way at %s, no cell is open" % [t, ghost["at"]])
		opened = opened or cells.has(to)
		t += 0.02
	assert_true(opened, "the target opens once the ghost is there")


## The cells whose marks show (a lost stream's cross keeps off them): none
## while nothing is drawn yet, a step's from the moment its mark begins to
## come up, a finished step's for good; every open cell is one of them.
func test_a_cell_is_marked_from_the_first_moment_its_mark_shows() -> void:
	var steps: Array = [
		_step(FollowPlan.KIND_PLACE, Vector2i(1, 1), Vector2i(1, 1), Vector2i.ZERO, DOWN),
		_step(FollowPlan.KIND_MOVE, Vector2i(3, 2), Vector2i(0, 2), RIGHT, RIGHT),
	]
	assert_true(FollowMarks.marked_cells(FollowPlan.pose_at(steps, 0.0), steps).is_empty(), "nothing is drawn at the start")
	var seen: Array[int] = []
	var t: float = 0.0
	while t < FollowPlan.duration(steps):
		var pose: Dictionary = FollowPlan.pose_at(steps, t)
		var cells: Dictionary[Vector2i, bool] = FollowMarks.marked_cells(pose, steps)
		var ghost: Dictionary = pose["ghost"]
		var started: int = int(pose["done_steps"]) + int(not ghost.is_empty())
		assert_eq(cells.has(Vector2i(1, 1)), started >= 1, "%.2f s: the first step's cell" % t)
		for at: Vector2i in [Vector2i(3, 2), Vector2i(0, 2)]:
			assert_eq(cells.has(at), started >= 2, "%.2f s: the move's cell %s" % [t, at])
		for at: Vector2i in FollowMarks.pose_cells(pose, steps):
			assert_true(cells.has(at), "%.2f s: %s is open and marked" % [t, at])
		if not seen.has(cells.size()):
			seen.append(cells.size())
		t += 0.02
	assert_eq(seen, [0, 1, 3] as Array[int], "one after the other")
	var gone: Array = [_step(FollowPlan.KIND_REMOVE, Vector2i(1, 1), Vector2i(1, 1), DOWN, Vector2i.ZERO)]
	assert_true(FollowMarks.marked_cells(FollowPlan.pose_at(gone, FollowPlan.duration(gone)), gone).is_empty(), "a finished removal leaves no mark")


## A removal takes a piece away: its cell gets no hole of its own.
func test_a_removal_opens_no_path() -> void:
	var at: Vector2i = Vector2i(1, 1)
	var steps: Array = [_step(FollowPlan.KIND_REMOVE, at, at, DOWN, Vector2i.ZERO)]
	assert_true(FollowMarks.pose_cells(FollowPlan.pose_at(steps, FollowPlan.duration(steps)), steps).is_empty())


## A hint's frame (HintOverlay): whole on its cell from the start, so the
## mark there has no edge of its own.
func test_a_whole_frame_has_its_cells_look() -> void:
	var state: Dictionary = FollowMarks.frame_on(Vector2i(2, 1))
	assert_eq(FollowMarks.framed_share(state, Vector2i(2, 1)), 1.0)
	assert_eq(FollowMarks.framed_share(state, Vector2i(1, 1)), 0.0)
	assert_eq(FollowMarks.frame_on(FollowMarks.NO_CELL), FollowMarks.frame_none())
	assert_eq(state.keys(), FollowMarks.frame_none().keys(), "the state has the keys step_frame() works on")
