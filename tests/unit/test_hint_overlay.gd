extends "res://tests/test_base.gd"
## What the hint draws in the marked cell (src/ui/hint_overlay.gd), phone
## audit 2026-12-22, D4: one ghost with one arrow, in the look of the
## follow-me marks, and for a move the arrow the follow-me demo and the lesson
## card draw too, where the board says it stands (its geometry:
## test_board_marks).

const FollowMarks := preload("res://src/ui/follow_marks.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const HintOverlay := preload("res://src/ui/hint_overlay.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const CELL: float = 50.0


func _plan(kind: StringName, dir: Vector2i = LEFT, from: Vector2i = Vector2i(1, 1)) -> Dictionary:
	var plan: Dictionary = HintPlanner.empty_plan()
	plan["ok"] = true
	plan["top"] = {"kind": kind, "type": SUBTRACTOR, "pos": Vector2i(1, 1), "dir": dir, "from": from,
		"current_type": ADDER, "have_dir": UP, "gain": 0, "measured": false, "order": 0}
	plan["corrections"] = [plan["top"]]
	return plan


func test_a_place_shows_the_piece_then_its_arrow() -> void:
	var place: Dictionary = HintOverlay.mark_of(_plan(HintPlanner.KIND_PLACE), HintPlanner.TIER_CELL)
	assert_eq(place["state"], FollowPlan.STATE_EMPTY)
	assert_eq(place["type"], SUBTRACTOR)
	assert_eq(place["pos"], Vector2i(1, 1))
	assert_eq(place["dir"], Vector2i.ZERO, "the second press says the place, not the facing")
	var exact: Dictionary = HintOverlay.mark_of(_plan(HintPlanner.KIND_PLACE), HintPlanner.TIER_EXACT)
	assert_eq(exact["dir"], LEFT, "the third its facing too")
	# The frame is the cell's one edge: no dashed edge inside it.
	var parts: Array[StringName] = FollowMarks.mark_parts(exact, FollowMarks.NO_CELL, Vector2i.ZERO, Vector2i(1, 1))
	assert_true(parts.has(FollowMarks.PART_PILL) and not parts.has(FollowMarks.PART_EDGE), str(parts))


func test_a_move_shows_the_piece_where_it_goes() -> void:
	var move: Dictionary = HintOverlay.mark_of(_plan(HintPlanner.KIND_MOVE, LEFT, Vector2i(3, 1)), HintPlanner.TIER_EXACT)
	assert_eq(move["pos"], Vector2i(1, 1), "the ghost stands on the cell it goes to")
	assert_eq(move["dir"], LEFT)
	var parts: Array[StringName] = FollowMarks.mark_parts(move, FollowMarks.NO_CELL, Vector2i.ZERO, Vector2i(3, 1))
	assert_true(parts.has(FollowMarks.PART_PILL) and parts.has(FollowMarks.PART_EDGE), "a dashed edge there: %s" % str(parts))
	assert_true(parts.has(FollowMarks.PART_ARROW), "and the arrow from the framed piece")
	assert_eq(move["from"], Vector2i(3, 1), "which stands here")
	assert_false(parts.has(FollowMarks.PART_SOURCE), "the frame is that cell's one edge")


func test_a_turn_shows_the_turn_and_a_removal_only_the_frame() -> void:
	var turn: Dictionary = HintOverlay.mark_of(_plan(HintPlanner.KIND_ROTATE), HintPlanner.TIER_EXACT)
	assert_eq(turn["state"], FollowPlan.STATE_TURN)
	assert_eq(turn["dir"], LEFT)
	for kind: StringName in [HintPlanner.KIND_REMOVE, HintPlanner.KIND_REPLACE]:
		for tier: int in [HintPlanner.TIER_CELL, HintPlanner.TIER_EXACT]:
			assert_true(HintOverlay.mark_of(_plan(kind), tier).is_empty(), "%s: the frame says which piece, no ghost over it" % kind)
	for tier: int in [HintPlanner.TIER_NONE, HintPlanner.TIER_BROAD, HintPlanner.TIER_SOLVED, HintPlanner.TIER_LOST]:
		assert_true(HintOverlay.mark_of(_plan(HintPlanner.KIND_PLACE), tier).is_empty(), "tier %d marks no cell" % tier)
	assert_true(HintOverlay.mark_of({}, HintPlanner.TIER_EXACT).is_empty())


## The arrow of a move is the one the board gives (set_board()): asked for the
## framed cell and the cell its piece goes to, on both presses that mark them.
## No other hint has one, and where the board finds no free side there is none.
func test_the_arrow_of_a_move_is_the_board_s() -> void:
	var line: PackedVector2Array = [Vector2(170.0, 45.0), Vector2(70.0, 45.0)]
	var given: Array[PackedVector2Array] = [line]
	var asked: Array[Array] = []
	var overlay: HintOverlay = HintOverlay.new()
	overlay.set_board({} as Dictionary[Vector2i, bool], func(from: Vector2i, to: Vector2i) -> PackedVector2Array:
		asked.append([from, to])
		return given[0], Vector2.INF, 0.0, {} as Dictionary[Vector2i, bool])
	for tier: int in [HintPlanner.TIER_CELL, HintPlanner.TIER_EXACT]:
		overlay.show_plan(_plan(HintPlanner.KIND_MOVE, LEFT, Vector2i(3, 1)), tier, Vector2i(5, 5))
		assert_eq(overlay.move_arrow(), line, "tier %d" % tier)
		assert_eq(asked.pop_back(), [Vector2i(3, 1), Vector2i(1, 1)], "tier %d: from the framed piece to its new cell" % tier)
	given[0] = PackedVector2Array()
	assert_true(overlay.move_arrow().is_empty(), "no side free: none")
	given[0] = line
	asked.clear()
	for tier: int in [HintPlanner.TIER_BROAD, HintPlanner.TIER_SOLVED, HintPlanner.TIER_LOST]:
		overlay.show_plan(_plan(HintPlanner.KIND_MOVE, LEFT, Vector2i(3, 1)), tier, Vector2i(5, 5))
		assert_true(overlay.move_arrow().is_empty(), "tier %d marks no cell" % tier)
	for kind: StringName in [HintPlanner.KIND_PLACE, HintPlanner.KIND_ROTATE, HintPlanner.KIND_REMOVE, HintPlanner.KIND_REPLACE]:
		overlay.show_plan(_plan(kind), HintPlanner.TIER_EXACT, Vector2i(5, 5))
		assert_true(overlay.move_arrow().is_empty(), "%s moves nothing" % kind)
	overlay.clear()
	assert_true(overlay.move_arrow().is_empty(), "no hint, no arrow")
	assert_true(asked.is_empty(), "and the board is not asked for one")
	overlay.free()


## The light goes round a piece only where the first press speaks of one that
## stands in the lit stream ("turn a Kin in the lit stream"), and then round
## every piece there: which one it is, is the second press's word. A piece to
## put there, or to bring there from elsewhere, is none of those that stand.
func test_the_light_goes_round_the_pieces_the_words_speak_of() -> void:
	var stands: Dictionary[Vector2i, bool] = {Vector2i(1, 1): true, Vector2i(3, 1): true, Vector2i(0, 4): true}
	var way: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	var path: Dictionary = {"cells": way, "links": [[Vector2i(0, 1), Vector2i(1, 1)], [Vector2i(1, 1), Vector2i(2, 1)], [Vector2i(2, 1), Vector2i(3, 1)]],
		"end": &"exit", "into": false}
	var on_it: Array = [Vector2i(1, 1), Vector2i(3, 1)]
	for kind: StringName in [HintPlanner.KIND_ROTATE, HintPlanner.KIND_REMOVE, HintPlanner.KIND_REPLACE, HintPlanner.KIND_MOVE]:
		var plan: Dictionary = _plan(kind)
		plan["path"] = path.duplicate()
		assert_eq(HintOverlay.lit_pieces(plan, stands).keys(), on_it, "%s: both, not the one off the stream" % kind)
		plan["path"]["into"] = true
		assert_true(HintOverlay.lit_pieces(plan, stands).is_empty(), "%s into the stream: the piece stands elsewhere" % kind)
	var place: Dictionary = _plan(HintPlanner.KIND_PLACE)
	place["path"] = path
	assert_true(HintOverlay.lit_pieces(place, stands).is_empty(), "a piece to put there")
	assert_true(HintOverlay.lit_pieces(HintPlanner.empty_plan(), stands).is_empty())
	assert_true(HintOverlay.lit_pieces({}, stands).is_empty())


## Phones' small cells (levels 45 to 64): the frame is a line one can see.
func test_the_frame_is_seen_on_small_cells() -> void:
	for cell: int in range(22, 31):
		for cursor: int in [UiStyle.BORDER_FOCUS, UiStyle.BORDER_FOCUS_HIGH_CONTRAST]:
			for form: StringName in [LookLevel.GHOST_GLASS, LookLevel.GHOST_OUTLINE]:
				assert_true(FollowMarks.frame_width(form, float(cursor), float(cell)) >= 2.0, "%d px, %s: at least 2 px" % [cell, form])
	assert_true(FollowMarks.frame_inner(LookLevel.GHOST_OUTLINE), "high contrast: a second line inside it")
