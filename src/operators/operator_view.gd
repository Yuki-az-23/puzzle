extends Control
## Visual for one placed operator: a coloured tile with the operator symbol
## and a clear arrow for its facing direction. Lives in the board's
## OperatorLayer; it never takes input (the board handles pointer and keys).
##
##     const OperatorView := preload("res://src/operators/operator_view.gd")
##
## The static draw_operator() draws the same tile on any CanvasItem (used for
## the placement ghost and the tray buttons).

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")

const FLASH_SECONDS: float = 0.3
const POP_SECONDS: float = 0.18

## GameTypes.OpType.
var op_type: int = GameTypes.OpType.ADDER
## Facing direction (unit Vector2i).
var dir: Vector2i = GameTypes.DIR_RIGHT
## Grid cell.
var grid_pos: Vector2i = Vector2i.ZERO
## Draws the selection border.
var selected: bool = false:
	set(value):
		if selected != value:
			selected = value
			queue_redraw()
## Debug wireframe mode: outline, symbol and arrow character only.
var wireframe: bool = false:
	set(value):
		if wireframe != value:
			wireframe = value
			queue_redraw()
## Drawn half transparent while it is being dragged.
var lifted: bool = false:
	set(value):
		if lifted != value:
			lifted = value
			queue_redraw()

var _flash_left: float = 0.0
var _flash_color: Color = Color.WHITE
var _pop_left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(false)


## Sets what the tile shows.
func configure(p_type: int, p_dir: Vector2i, p_pos: Vector2i) -> void:
	op_type = p_type
	dir = p_dir
	grid_pos = p_pos
	queue_redraw()


## Brief highlight when the operator acts during the cascade.
func flash(color: Color = Color.WHITE) -> void:
	_flash_color = color
	_flash_left = FLASH_SECONDS
	set_process(true)
	queue_redraw()


## Brief grow-in when the operator is placed (skipped with reduced motion).
func pop() -> void:
	if ThemePalette.reduced_motion():
		flash(Color.WHITE)
		return
	_pop_left = POP_SECONDS
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	_pop_left = maxf(0.0, _pop_left - delta)
	queue_redraw()
	if _flash_left <= 0.0 and _pop_left <= 0.0:
		set_process(false)


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	if _pop_left > 0.0:
		var grow: float = 1.0 + 0.18 * (_pop_left / POP_SECONDS)
		rect = Rect2(rect.get_center() - rect.size * grow * 0.5, rect.size * grow)
	draw_operator(self, rect, op_type, dir, 0.6 if lifted else 1.0, selected, wireframe)
	if _flash_left > 0.0:
		var strength: float = _flash_left / FLASH_SECONDS
		var inner: Rect2 = rect.grow(-rect.size.x * 0.07)
		draw_rect(inner, Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.55 * strength), true)
		draw_rect(inner.grow(3.0 * strength), Color(_flash_color.r, _flash_color.g, _flash_color.b, strength), false, 3.0)


## Draws an operator tile inside `rect` on `canvas` (call it from that item's
## _draw). A zero `p_dir` draws no arrow (tray buttons).
static func draw_operator(
		canvas: CanvasItem, rect: Rect2, p_type: int, p_dir: Vector2i, alpha: float = 1.0,
		p_selected: bool = false, p_wireframe: bool = false) -> void:
	var extent: float = minf(rect.size.x, rect.size.y)
	if extent < 6.0:
		return
	var center: Vector2 = rect.get_center()
	var tile: Rect2 = Rect2(center - Vector2(extent, extent) * 0.43, Vector2(extent, extent) * 0.86)
	var color: Color = ThemePalette.operator_color(p_type)
	var facing: Vector2 = Vector2(p_dir)

	if p_wireframe:
		canvas.draw_rect(tile, Color(color.r, color.g, color.b, alpha), false, 1.5)
		var wire_text: String = GameTypes.op_symbol(p_type)
		if p_dir != Vector2i.ZERO:
			wire_text += GameTypes.dir_arrow(p_dir)
		ThemePalette.draw_text_centered(canvas, center, wire_text, maxi(8, roundi(extent * 0.34)), Color(1.0, 1.0, 1.0, alpha))
		return

	var high_contrast: bool = ThemePalette.high_contrast()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(color.r, color.g, color.b, alpha) if not high_contrast else Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, alpha)
	box.border_color = Color(1.0, 1.0, 1.0, alpha) if (p_selected or high_contrast) else Color(color.lightened(0.4), alpha)
	box.set_border_width_all(maxi(2, roundi(extent * (0.07 if p_selected else 0.04))))
	box.set_corner_radius_all(maxi(2, roundi(extent * 0.14)))
	box.draw(canvas.get_canvas_item(), tile)

	var ink: Color = Color(1.0, 1.0, 1.0, alpha)
	var shadow: Color = Color(0.0, 0.0, 0.0, 0.85 * alpha)
	# The symbol sits a little behind the centre so the arrow has room.
	var symbol_center: Vector2 = center - facing * extent * 0.11
	var arm: float = extent * (0.16 if p_dir != Vector2i.ZERO else 0.2)
	var stroke: float = maxf(2.5, extent * 0.075)
	var strokes: Array[PackedVector2Array] = []
	match p_type:
		GameTypes.OpType.ADDER:
			strokes.append(PackedVector2Array([Vector2(-arm, 0.0), Vector2(arm, 0.0)]))
			strokes.append(PackedVector2Array([Vector2(0.0, -arm), Vector2(0.0, arm)]))
		GameTypes.OpType.SUBTRACTOR:
			strokes.append(PackedVector2Array([Vector2(-arm, 0.0), Vector2(arm, 0.0)]))
		GameTypes.OpType.MULTIPLIER:
			for i: int in 3:
				var angle: float = PI * 0.5 + PI * float(i) / 3.0
				var spoke: Vector2 = Vector2(cos(angle), sin(angle)) * arm
				strokes.append(PackedVector2Array([-spoke, spoke]))
		_:
			strokes.append(PackedVector2Array([Vector2(-arm * 0.6, arm), Vector2(arm * 0.6, -arm)]))
	for line: PackedVector2Array in strokes:
		canvas.draw_line(symbol_center + line[0], symbol_center + line[1], shadow, stroke + 3.0)
	for line: PackedVector2Array in strokes:
		canvas.draw_line(symbol_center + line[0], symbol_center + line[1], ink, stroke)

	if p_dir != Vector2i.ZERO:
		var tip: Vector2 = center + facing * extent * 0.4
		ThemePalette.draw_arrow_head(canvas, tip + facing * 2.0, facing, extent * 0.2 + 3.0, extent * 0.4 + 5.0, shadow)
		ThemePalette.draw_arrow_head(canvas, tip, facing, extent * 0.18, extent * 0.34, ink)
