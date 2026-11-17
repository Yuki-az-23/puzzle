extends Control
## Debug drawings on top of the board (spec 10.1 particle tracker, spec 10.3
## operator range circles). A child of the debug overlay, covering the whole
## viewport, that never takes the mouse.
##
##     const DebugMarks := preload("res://src/debug/debug_marks.gd")
##     marks.context = overlay.context      # the console's DebugCommands.Context
##
## What it draws comes from the Context, which the console commands set:
##   - context.show_ranges ("ranges on"): for every operator a ring on its cell
##     and a dot on every cell of DebugCommands.operator_range(), joined by a
##     line, in the operator's colour;
##   - context.track ("track ..."): the tracked particle's path as a polyline
##     with a ring where it started, a square on every operator it met and a
##     cross (lost) or ring (collected) where it ended. A track is drawn only
##     while context.track_result is still the session's last TurnResult, so
##     it disappears once the next turn is resolved.
## Cells are placed with the board's get_cell_rect(pos) (viewport rect); with
## no board, or a board without that method, nothing is drawn.
##
## It redraws every frame while it has something to show and hides itself
## otherwise, so it costs nothing while both tools are off.
## Read-outs for tests: range_cell_count() and track_cell_count() are the
## numbers of cells drawn by the last _draw().

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const DebugCommands := preload("res://src/debug/debug_commands.gd")

const COLOR_TRACK: Color = Color("f472b6")
const COLOR_TRACK_END: Color = Color("fde047")
const LINE_WIDTH: float = 3.0

## The console's context (set by the overlay).
var context: DebugCommands.Context = null

var _range_cells: int = 0
var _track_cells: int = 0


func _ready() -> void:
	name = "Marks"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func _process(_delta: float) -> void:
	var wanted: bool = has_something_to_draw()
	if wanted != visible:
		visible = wanted
	if visible:
		queue_redraw()
	else:
		_range_cells = 0
		_track_cells = 0


## True when ranges are on or a current track exists, and a board can place
## cells.
func has_something_to_draw() -> bool:
	if context == null or _board() == null or context.session == null:
		return false
	return context.show_ranges or _current_track_cells().size() > 0


## Cells drawn as ranges by the last _draw() (operator cells included).
func range_cell_count() -> int:
	return _range_cells


## Cells of the particle path drawn by the last _draw().
func track_cell_count() -> int:
	return _track_cells


func _board() -> Node:
	if context == null or context.board == null or not is_instance_valid(context.board):
		return null
	if not context.board.has_method(&"get_cell_rect"):
		return null
	return context.board


## The tracked path, or [] when there is no track for the last turn.
func _current_track_cells() -> Array:
	if context == null or context.track.is_empty() or context.session == null:
		return []
	if context.track_result == null or context.track_result != context.session.last_result:
		return []
	var cells: Variant = context.track.get("cells", [])
	return cells if cells is Array else []


func _cell_rect(pos: Vector2i) -> Rect2:
	var board: Node = _board()
	var value: Variant = board.call(&"get_cell_rect", pos)
	if value is Rect2:
		var rect: Rect2 = value
		# Viewport coordinates -> this control's coordinates.
		return Rect2(get_global_transform_with_canvas().affine_inverse() * rect.position, rect.size / get_global_transform_with_canvas().get_scale())
	return Rect2()


func _draw() -> void:
	_range_cells = 0
	_track_cells = 0
	if not has_something_to_draw():
		return
	if context.show_ranges:
		_draw_ranges()
	_draw_track()


func _draw_ranges() -> void:
	var session: GameSession = context.session
	for op: OperatorBase in session.grid.operators_row_major():
		var cells: Array[Vector2i] = DebugCommands.operator_range(session.grid, op)
		if cells.is_empty():
			continue
		var color: Color = op.get_color()
		var home: Rect2 = _cell_rect(cells[0])
		var radius: float = home.size.x * 0.46
		draw_arc(home.get_center(), radius, 0.0, TAU, 40, color, 2.0, true)
		_range_cells += 1
		var previous: Vector2 = home.get_center()
		for i: int in range(1, cells.size()):
			var rect: Rect2 = _cell_rect(cells[i])
			var centre: Vector2 = rect.get_center()
			draw_line(previous, centre, Color(color, 0.45), 1.5, true)
			draw_circle(centre, rect.size.x * 0.1, Color(color, 0.85))
			draw_arc(centre, rect.size.x * 0.3, 0.0, TAU, 24, Color(color, 0.5), 1.0, true)
			previous = centre
			_range_cells += 1


func _draw_track() -> void:
	var cells: Array = _current_track_cells()
	if cells.is_empty():
		return
	var points: PackedVector2Array = PackedVector2Array()
	var size_now: float = 0.0
	for cell: Vector2i in cells:
		var rect: Rect2 = _cell_rect(cell)
		points.append(rect.get_center())
		size_now = rect.size.x
	_track_cells = points.size()
	if points.size() >= 2:
		draw_polyline(points, Color(COLOR_TRACK, 0.9), LINE_WIDTH, true)
	draw_arc(points[0], size_now * 0.22, 0.0, TAU, 24, COLOR_TRACK, 2.0, true)
	var stops: Variant = context.track.get("stops", [])
	if stops is Array:
		for stop: Dictionary in (stops as Array):
			var stop_pos: Vector2i = stop.get("pos", Vector2i.ZERO)
			var rect: Rect2 = _cell_rect(stop_pos)
			draw_rect(rect.grow(-rect.size.x * 0.12), COLOR_TRACK, false, 2.0)
	var end: Vector2 = points[points.size() - 1]
	var fate: String = str(context.track.get("fate", ""))
	var arm: float = size_now * 0.18
	if fate.begins_with("collected"):
		draw_arc(end, arm, 0.0, TAU, 24, COLOR_TRACK_END, 3.0, true)
	else:
		draw_line(end - Vector2(arm, arm), end + Vector2(arm, arm), COLOR_TRACK_END, 3.0, true)
		draw_line(end + Vector2(-arm, arm), end + Vector2(arm, -arm), COLOR_TRACK_END, 3.0, true)
