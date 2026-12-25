extends Control
## Draws the visual hint on the board (spec 15.17; phone audit 2026-12-22,
## D3 and D4): one mark for one fact, and never a word. The words are the help
## line's (HintPlanner.words(), GameBoard._hint_words()), the presses
## are counted by the pips on the Hint button (src/ui/hint_pips.gd).
##
##     const HintOverlay := preload("res://src/ui/hint_overlay.gd")
##     var hint: HintOverlay = HintOverlay.new()
##     overlay.add_child(hint)                  # the board's Overlay layer
##     hint.light_layer = path_layer            # where the light goes
##     hint.set_board(counts, move_arrow_at, cross, glow, pieces)
##     hint.show_plan(plan, HintPlanner.TIER_CELL, level.grid_size)
##     hint.clear()
##
## It fills its parent (the board's Overlay, which covers the grid exactly),
## so a cell is size / grid_size pixels. It draws behind the parent's own
## drawing (show_behind_parent) and above the operators.
##
## WHAT EACH TIER SHOWS (HintPlanner.TIER_*)
##   BROAD   the stream the next press is about is lit from its Emitter to
##           its end (HintPlanner, THE LIT STREAM; src/ui/hint_stream.gd): a
##           soft band along the line the path preview draws, and a glow under
##           the cross that already stands at its end. It lies under the
##           preview's dashes and the pieces (light_layer) and on no Emitter
##           and no Observer. Where the words speak of a piece that stands
##           in it ("turn a Kin in the lit stream"), it goes round every
##           piece there (lit_pieces()). Nothing where the change is off
##           every stream:
##           the words say what stands there
##   CELL    the framed cell (HintPlanner.framed_cell()), and in it a ghost of
##           the operator, not facing anywhere yet
##   EXACT   the same with the ghost's facing
##   SOLVED  nothing: the board is ready and the help line says how to send it
##   LOST    nothing: the help line says the way back and the HUD lights its
##           button
## THE FRAME is the board's own now frame, the one the follow-me demo uses:
## GameBoard.follow_frame_cell() answers with the hint's cell while a hint
## shows, so there is never a second frame on the board.
## THE MARK in it is drawn by the follow-me painter (FollowMarks.draw_still(),
## mark_of()): a place has the ghost pill; a turn has the round turn sign
## beside the piece (BoardMarks, THE TURN SIGN), and only at EXACT the outline
## of the head to come on the side the piece must face; a move the ghost on
## the cell it goes to, with a dashed edge, and THE ARROW from the framed
## operator to it. A removal and a replace have the frame alone: the operator
## there must go first. Nothing else is drawn on any other cell.
## THE ARROW (move_arrow()) is the follow-me demo's and the lesson card's too
## (BoardMarks, THE MOVE ARROW): one light line beside the pieces, over
## nothing. Where it finds its place depends on the whole board, so the board
## says it (set_board()'s `arrow_of`: GameBoard.move_arrow_at()). Where no side
## is free there is none: the frame, the ghost and the words say the move.
## High contrast: the outline form (LookLevel.follow_ghost()). The mark rises over
## StageLight.RISE_SECONDS and leaves at once, as the frame does; under
## reduced motion it is there at once and nothing moves.

const FollowMarks := preload("res://src/ui/follow_marks.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const HintStream := preload("res://src/ui/hint_stream.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The strength of the mark (FollowPlan's alphas): the ghost is read at once.
const MARK_ALPHA: float = 0.8

## The plan being shown ({} = nothing).
var plan: Dictionary = {}
## The tier being shown (HintPlanner.TIER_*; TIER_NONE = hidden).
var tier: int = HintPlanner.TIER_NONE
## Grid size in cells.
var grid_size: Vector2i = Vector2i.ONE
## The node the lit stream is added to (the board's path layer); without one
## the first press draws nothing.
var light_layer: Node = null

## The Emitters' and Observers' cells, the cells of the player's pieces, and
## where the board puts THE ARROW (set_board()).
var _counts: Dictionary[Vector2i, bool] = {}
var _pieces: Dictionary[Vector2i, bool] = {}
var _arrow_of: Callable = Callable()
## The board's own lost cross at the end of the hinted stream (Vector2.INF:
## none) and the radius of the glow under it.
var _cross: Vector2 = Vector2.INF
var _glow: float = 0.0

var _stream: HintStream = null
var _stream_key: String = ""
var _mark_key: String = ""
var _shown: float = 0.0


func _init() -> void:
	name = "HintOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	show_behind_parent = true
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemePalette.connect_changed(_on_setting_changed)
	set_process(false)


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


## What the board knows and a plan does not: `counts`, the cells of the
## Emitters and the Observers; `arrow_of` (from: Vector2i, to: Vector2i) ->
## PackedVector2Array, THE ARROW of a move as it stands on the board now,
## empty for none; `cross`, the centre of the lost cross at the end of the
## hinted stream (Vector2.INF without one) and `glow` px, the glow's radius
## (HintStream.glow_radius()); `pieces`, the cells where the player's pieces
## stand. Call it before show_plan() and after every layout change.
func set_board(counts: Dictionary[Vector2i, bool], arrow_of: Callable, cross: Vector2, glow: float, pieces: Dictionary[Vector2i, bool]) -> void:
	_counts = counts
	_pieces = pieces
	_arrow_of = arrow_of
	_cross = cross
	_glow = glow
	if is_showing():
		_light_stream()
		queue_redraw()


## Shows `p_plan` (HintPlanner.plan()) at `p_tier` on a grid of `p_grid_size`
## cells.
func show_plan(p_plan: Dictionary, p_tier: int, p_grid_size: Vector2i) -> void:
	plan = p_plan
	tier = p_tier
	grid_size = Vector2i(maxi(1, p_grid_size.x), maxi(1, p_grid_size.y))
	visible = tier != HintPlanner.TIER_NONE
	_light_stream()
	var mark: Dictionary = mark_of(plan, tier)
	var key: String = "%s %s %s" % [mark.get("state", &""), mark.get("pos", Vector2i.ZERO), HintPlanner.framed_cell(plan, tier)]
	if mark.is_empty():
		_shown = 0.0
	elif key != _mark_key:
		_shown = 1.0 if ThemePalette.reduced_motion() else 0.0
	_mark_key = "" if mark.is_empty() else key
	self_modulate.a = _shown
	set_process(not mark.is_empty() and _shown < 1.0)
	queue_redraw()


## Hides everything: the mark at once, the lit stream by falling (`at_once`:
## a board that is built again takes it with it).
func clear(at_once: bool = false) -> void:
	plan = {}
	tier = HintPlanner.TIER_NONE
	visible = false
	set_process(false)
	_shown = 0.0
	_mark_key = ""
	_drop_stream(at_once)
	queue_redraw()


## True while a hint is shown.
func is_showing() -> bool:
	return visible and tier != HintPlanner.TIER_NONE


## The cell the hint is about: where the change happens (Vector2i(-1, -1)
## when none).
func hinted_cell() -> Vector2i:
	var top: Dictionary = plan.get("top", {})
	if top.is_empty():
		return HintPlanner.NO_CELL
	return top["pos"]


## The lit stream on the board now, null while none is (one that falls does
## not count; for tests).
func lit_stream() -> HintStream:
	return _stream


func _process(delta: float) -> void:
	_shown = StageLight.toward(_shown, true, delta)
	self_modulate.a = _shown
	if _shown >= 1.0:
		set_process(false)


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	if not is_showing():
		return
	_stream_key = ""
	_light_stream()
	if ThemePalette.reduced_motion():
		_shown = 1.0
		self_modulate.a = 1.0
		set_process(false)
	queue_redraw()


# ----------------------------------------------------------------------------
# The lit stream
# ----------------------------------------------------------------------------

## The cells of `pieces` the light goes round: those in the lit stream, where
## the first press speaks of a piece that stands there; none where it asks for
## one to be put or brought there. Pure.
static func lit_pieces(p_plan: Dictionary, pieces: Dictionary[Vector2i, bool]) -> Dictionary[Vector2i, bool]:
	var lit: Dictionary[Vector2i, bool] = {}
	var top: Dictionary = p_plan.get("top", {})
	if top.is_empty() or StringName(top["kind"]) == HintPlanner.KIND_PLACE or not HintPlanner.has_stream(p_plan):
		return lit
	var path: Dictionary = p_plan["path"]
	if bool(path.get("into", false)):
		return lit
	for at: Vector2i in path["cells"]:
		if pieces.has(at):
			lit[at] = true
	return lit


## Puts the light on the plan's stream while the first press shows, and takes
## it off otherwise. The same stream keeps its light when only the cells'
## size or the cross's place changed; one that goes round other pieces is
## another light, so that none is there at once.
func _light_stream() -> void:
	if tier != HintPlanner.TIER_BROAD or not HintPlanner.has_stream(plan) or light_layer == null:
		_drop_stream(false)
		return
	var path: Dictionary = plan["path"]
	var flat: bool = ThemePalette.high_contrast()
	var still: bool = flat or ThemePalette.reduced_motion()
	var lit: Dictionary[Vector2i, bool] = lit_pieces(plan, _pieces)
	var key: String = "%s %s %s %s %s" % [str(path["links"]), path["end"], str(lit.keys()), flat, still]
	if key != _stream_key:
		_drop_stream(false)
		_stream = HintStream.new()
		light_layer.add_child(_stream)
		_stream_key = key
	_stream.show_line(HintStream.mesh(path, _counts, _cell_px(), UiStyle.color(&"light.solus"), flat, lit), _cross, _glow, still)


func _drop_stream(at_once: bool) -> void:
	_stream_key = ""
	if _stream != null and is_instance_valid(_stream):
		if at_once:
			_stream.queue_free()
		else:
			_stream.leave()
	_stream = null


# ----------------------------------------------------------------------------
# The marked cell
# ----------------------------------------------------------------------------

## The follow-me mark (FollowPlan.marks()) that says what `p_plan` wants at
## `p_tier`, {} for none (THE MARK in the header). `from` is the framed cell, a
## move's own. `goal` is the way the piece must face, for the side its turn
## sign stands on, so the sign does not jump when the head to come joins it.
## Pure.
static func mark_of(p_plan: Dictionary, p_tier: int) -> Dictionary:
	var framed: Vector2i = HintPlanner.framed_cell(p_plan, p_tier)
	if framed == HintPlanner.NO_CELL:
		return {}
	var top: Dictionary = p_plan["top"]
	var kind: StringName = StringName(top["kind"])
	if kind == HintPlanner.KIND_REMOVE or kind == HintPlanner.KIND_REPLACE:
		return {}
	return {
		"state": FollowPlan.STATE_TURN if kind == HintPlanner.KIND_ROTATE else FollowPlan.STATE_EMPTY,
		"type": int(top["type"]),
		"pos": top["pos"],
		"dir": top["dir"] if p_tier == HintPlanner.TIER_EXACT else Vector2i.ZERO,
		"have_dir": top.get("have_dir", Vector2i.ZERO),
		"goal": top["dir"],
		"from": framed,
	}


## THE ARROW on the board now: its tail and its tip; empty unless a move is
## marked and one of its sides is free.
func move_arrow() -> PackedVector2Array:
	var mark: Dictionary = mark_of(plan, tier)
	if not is_showing() or mark.is_empty() or mark["from"] == mark["pos"] or not _arrow_of.is_valid():
		return PackedVector2Array()
	return _arrow_of.call(mark["from"], mark["pos"])


func _cell_px() -> float:
	return minf(size.x / float(grid_size.x), size.y / float(grid_size.y))


func _draw() -> void:
	var mark: Dictionary = mark_of(plan, tier)
	if not is_showing() or mark.is_empty():
		return
	var form: StringName = LookLevel.follow_ghost(LookLevel.of_settings(ThemePalette.settings()))
	var framed: Vector2i = mark["from"]
	FollowMarks.draw_still(self, [mark], _cell_px(), form, FollowMarks.NO_CELL, Vector2i.ZERO, FollowMarks.frame_on(framed), Vector2.ZERO, MARK_ALPHA, _arrow_of)
