extends Node2D
## BoardReflection: the Dark Stage's faint floor reflection under the board
## (docs/superpowers/specs/2026-11-20-game-look-design.md). A child of the
## board right after BoardFrame (spec 11.1 names), drawn in the board's own
## coordinates.
##
##     const BoardReflection := preload("res://src/ui/board_reflection.gd")
##     var reflection: BoardReflection = BoardReflection.new()
##     board.add_child(reflection)                     # after BoardFrame
##     reflection.update_board(origin, cell_px, grid_size, room_px)
##     reflection.set_pieces(operator_views, emitter_cells, observer_cells)
##
## WHAT IT DRAWS: mirrored about the grid's bottom edge (origin.y +
## grid_size.y * cell_size, draw_set_transform with a y scale of -1), the
## pieces of the bottom row: each operator pill (OperatorView.draw_operator()
## with the view's light_level(), never an aura), each Emitter orb
## (GridCell.draw_emitter_orb()) and each Observer's rings
## (GridCell.draw_observer_rings() with its observer_light()). A row higher
## up would mirror further than the fade reaches, so only the bottom row is
## drawn. A small canvas shader multiplies everything by ALPHA and fades it
## to 0 over one cell height (or the room, when that is less) below the
## edge: no loops, no texture reads, no screen texture.
##
## WHEN: `shown()` is StageLight.reflection_shown(UiStyle.portrait_form(),
## high contrast, reduced motion, room_px, cell_size): never upright, in
## high contrast, under reduced motion, or with less than half a cell of
## room under the board. The board passes the room between the grid's
## bottom edge and the end of Hud.board_area(), so the reflection never
## reaches the HUD (`reflection_rect()` is what it may cover). A settings
## change re-checks it at once.
##
## COST: it has no _process. It redraws only when the board changes
## (update_board(), set_pieces(), a setting) or when one of its pieces
## redraws (it listens to each piece's `draw` signal: an operator view
## redraws every frame while its light changes, an Observer cell while its
## light eases), so it does no work while everything is still. It is a
## Node2D: it takes no input and changes no layout.

const OperatorView := preload("res://src/operators/operator_view.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The reflection's alpha at the board's edge.
const ALPHA: float = 0.22

const SHADER_CODE: String = """
shader_type canvas_item;

uniform float mirror_y = 0.0;
uniform float fade_px = 48.0;
uniform float strength = 0.22;
varying float edge_distance;

void vertex() {
	// The same distance with or without the mirror transform applied.
	edge_distance = abs(VERTEX.y - mirror_y);
}

void fragment() {
	COLOR.a *= strength * clamp(1.0 - edge_distance / max(fade_px, 1.0), 0.0, 1.0);
}
"""

static var _shared_shader: Shader = null

var _origin: Vector2 = Vector2.ZERO
var _cell_size: float = 0.0
var _grid_size: Vector2i = Vector2i.ZERO
var _room_px: float = 0.0
var _views: Array[OperatorView] = []
var _emitters: Array[GridCell] = []
var _observers: Array[GridCell] = []
var _material: ShaderMaterial = null


func _init() -> void:
	name = "BoardReflection"
	if _shared_shader == null:
		_shared_shader = Shader.new()
		_shared_shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = _shared_shader
	_material.set_shader_parameter(&"strength", ALPHA)
	material = _material
	visible = false


func _enter_tree() -> void:
	ThemePalette.connect_changed(_on_setting_changed)
	_refresh()


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


## The board's grid: its top-left corner (board coordinates), cell size,
## columns and rows, and the room in pixels under its bottom edge.
func update_board(origin: Vector2, cell_size: float, grid_size: Vector2i, room_px: float) -> void:
	if origin.is_equal_approx(_origin) and is_equal_approx(cell_size, _cell_size) \
			and grid_size == _grid_size and is_equal_approx(room_px, _room_px):
		return
	_origin = origin
	_cell_size = cell_size
	_grid_size = grid_size
	_room_px = room_px
	_refresh()


## The pieces to reflect. Only those in the bottom row are kept; the
## reflection follows their redraws.
func set_pieces(views: Array[OperatorView], emitters: Array[GridCell], observers: Array[GridCell]) -> void:
	var bottom: int = _grid_size.y - 1
	var new_views: Array[OperatorView] = []
	for view: OperatorView in views:
		if is_instance_valid(view) and view.grid_pos.y == bottom:
			new_views.append(view)
	var new_emitters: Array[GridCell] = []
	for cell: GridCell in emitters:
		if is_instance_valid(cell) and cell.grid_pos.y == bottom:
			new_emitters.append(cell)
	var new_observers: Array[GridCell] = []
	for cell: GridCell in observers:
		if is_instance_valid(cell) and cell.grid_pos.y == bottom:
			new_observers.append(cell)
	if new_views == _views and new_emitters == _emitters and new_observers == _observers:
		return
	_listen(false)
	_views = new_views
	_emitters = new_emitters
	_observers = new_observers
	_listen(true)
	queue_redraw()


## True while the reflection is drawn.
func shown() -> bool:
	return visible


## The area the reflection may cover (board coordinates): the grid's width,
## from its bottom edge down by the fade length. Empty while it is hidden.
func reflection_rect() -> Rect2:
	if not visible:
		return Rect2()
	return Rect2(Vector2(_origin.x, _mirror_y()), Vector2(float(_grid_size.x) * _cell_size, _fade_px()))


func _mirror_y() -> float:
	return _origin.y + float(_grid_size.y) * _cell_size


func _fade_px() -> float:
	return minf(_cell_size, _room_px)


func _refresh() -> void:
	var wanted: bool = _grid_size.x > 0 and _grid_size.y > 0 and _cell_size > 0.0 \
		and StageLight.reflection_shown(UiStyle.portrait_form(), ThemePalette.high_contrast(),
			ThemePalette.reduced_motion(), _room_px, _cell_size)
	if visible != wanted:
		visible = wanted
	_material.set_shader_parameter(&"mirror_y", _mirror_y())
	_material.set_shader_parameter(&"fade_px", _fade_px())
	queue_redraw()


func _listen(on: bool) -> void:
	var pieces: Array[CanvasItem] = []
	pieces.append_array(_views)
	pieces.append_array(_emitters)
	pieces.append_array(_observers)
	for piece: CanvasItem in pieces:
		if not is_instance_valid(piece):
			continue
		var linked: bool = piece.draw.is_connected(queue_redraw)
		if on and not linked:
			piece.draw.connect(queue_redraw)
		elif not on and linked:
			piece.draw.disconnect(queue_redraw)


func _draw() -> void:
	if not visible or _cell_size <= 0.0:
		return
	var mirror: float = _mirror_y()
	# y -> 2 * mirror - y: the bottom row lands just under the edge.
	draw_set_transform(Vector2(0.0, 2.0 * mirror), 0.0, Vector2(1.0, -1.0))
	var cell: Vector2 = Vector2(_cell_size, _cell_size)
	for view: OperatorView in _views:
		if not is_instance_valid(view) or view.wireframe:
			continue
		var rect: Rect2 = Rect2(_origin + Vector2(view.grid_pos) * _cell_size, cell)
		OperatorView.draw_operator(self, rect, view.op_type, view.dir, view.modulate.a, false, false, view.light_level())
	for emitter: GridCell in _emitters:
		if is_instance_valid(emitter) and not emitter.wireframe:
			GridCell.draw_emitter_orb(self, _center(emitter.grid_pos), _cell_size, emitter.source_type)
	for observer: GridCell in _observers:
		if is_instance_valid(observer) and not observer.wireframe:
			GridCell.draw_observer_rings(self, _center(observer.grid_pos), _cell_size,
				observer.observer_light(), observer.collector_accepts)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _center(pos: Vector2i) -> Vector2:
	return _origin + (Vector2(pos) + Vector2(0.5, 0.5)) * _cell_size


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_refresh()
