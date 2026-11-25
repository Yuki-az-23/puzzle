extends Control
## Visual for one placed operator (Dark Stage look): a glass capsule with the
## operator symbol and a facing chevron, that fills with light and throws an
## aura only when the operator acts. Lives in the board's OperatorLayer; it
## never takes input (the board handles pointer and keys).
##
##     const OperatorView := preload("res://src/operators/operator_view.gd")
##
## Light: `light_up()` (the board calls it where the operator acts on a
## particle, never on a pass-through) makes the light rise over
## StageLight.RISE_SECONDS and fall over FALL_SECONDS (src/ui/stage_light.gd);
## `fade_light()` stops a rise so it only falls (the board calls it on every
## view when it rewinds); `light_level()` is the light 0..1. The lights run
## on the real seconds of `_process`, never on the cascade speed.
## `appear()` fades a placed operator in from alpha 0 over
## UiStyle.LIGHT_EASE_MIN, with no scale, under reduced motion too.
##
## Aura: a child Node2D named "Aura" with LightTextures.additive_material(),
## drawn behind the pill (show_behind_parent). It draws
## LightTextures.aura(op_type) over AURA_SCALE x the cell, centred, tinted by
## ThemePalette.operator_color(op_type) at alpha light_level(). It is visible
## only while `aura_visible()`: lit, not in debug wireframe, not in high
## contrast and not under reduced motion. Both settings are read through ThemePalette every frame
## the light runs and again in the Aura's own _draw, so a setting that flips
## mid-replay hides it on the next frame while the light keeps its level.
## The pill's fill of light stays in every mode.
##
## The static draw_operator() draws the same pill on any CanvasItem (the
## placement ghost, the lifted operator, the tray buttons, hints, tutorial
## captions, the result screen); they leave `lit` at 0 and draw no aura.
## `pill_points()` and `edge_width()` are its pure geometry.

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")

## The capsule's length and width as shares of the cell.
const PILL_LENGTH: float = 0.86
const PILL_WIDTH: float = 0.56
## Alpha of the operator colour on the idle pill's trailing half.
const IDLE_TINT: float = 0.35
## The aura's side as a share of the cell.
const AURA_SCALE: float = 2.4
## Points per half circle of the capsule.
const CAP_SEGMENTS: int = 8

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
			if _aura != null:
				_update_aura()
			queue_redraw()
## Drawn half transparent while it is being dragged.
var lifted: bool = false:
	set(value):
		if lifted != value:
			lifted = value
			queue_redraw()

var _light: StageLight = StageLight.new()
var _appear_left: float = 0.0
var _aura: AuraGlow = null


## The aura picture behind the pill. Its tint and alpha are its modulate;
## it draws nothing in high contrast or under reduced motion.
class AuraGlow:
	extends Node2D

	var texture: Texture2D = null

	func _draw() -> void:
		if texture == null or modulate.a <= 0.0:
			return
		if ThemePalette.high_contrast() or ThemePalette.reduced_motion():
			return
		var host: Control = get_parent() as Control
		if host == null:
			return
		var cell: Vector2 = host.size
		var side: float = minf(cell.x, cell.y) * AURA_SCALE
		if side <= 0.0:
			return
		var rect: Rect2 = Rect2(cell * 0.5 - Vector2(side, side) * 0.5, Vector2(side, side))
		draw_texture_rect(texture, rect, false)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(false)
	_aura = AuraGlow.new()
	_aura.name = "Aura"
	_aura.material = LightTextures.additive_material()
	_aura.show_behind_parent = true
	_aura.visible = false
	add_child(_aura)
	resized.connect(_on_resized)


## Sets what the pill shows.
func configure(p_type: int, p_dir: Vector2i, p_pos: Vector2i) -> void:
	op_type = p_type
	dir = p_dir
	grid_pos = p_pos
	_aura.texture = LightTextures.aura(op_type)
	_aura.queue_redraw()
	_update_aura()
	queue_redraw()


## The operator acts on a particle: the light rises, then falls.
func light_up() -> void:
	_light.hit()
	set_process(true)
	queue_redraw()


## A placed operator fades in over LIGHT_EASE_MIN (no scale), in every mode.
func appear() -> void:
	_appear_left = UiStyle.LIGHT_EASE_MIN
	modulate.a = 0.0
	set_process(true)


## Stops any rise: the light only falls from where it is (never cut).
func fade_light() -> void:
	_light.fade_out()


## The light, 0..1.
func light_level() -> float:
	return _light.level


## Whether the aura shows: lit, not in debug wireframe, and neither high
## contrast nor reduced motion.
func aura_visible() -> bool:
	return _light.level > 0.0 and not wireframe \
		and not ThemePalette.high_contrast() and not ThemePalette.reduced_motion()


func _process(delta: float) -> void:
	_light.step(delta)
	if _appear_left > 0.0:
		_appear_left = maxf(0.0, _appear_left - delta)
		modulate.a = 1.0 - _appear_left / UiStyle.LIGHT_EASE_MIN
	_update_aura()
	queue_redraw()
	# A hit with no time stepped yet has level 0 but still rises: only a
	# real step that leaves the light dark ends it.
	if delta > 0.0 and _light.level <= 0.0 and _appear_left <= 0.0:
		set_process(false)


func _update_aura() -> void:
	var shown: bool = aura_visible()
	_aura.visible = shown
	if shown:
		var tint: Color = ThemePalette.operator_color(op_type)
		_aura.modulate = Color(tint.r, tint.g, tint.b, _light.level)
		_aura.queue_redraw()


func _on_resized() -> void:
	_aura.queue_redraw()


func _draw() -> void:
	draw_operator(self, Rect2(Vector2.ZERO, size), op_type, dir, 0.6 if lifted else 1.0, selected, wireframe, _light.level)


## The capsule's outline inside `rect` (closed, not repeated): its long
## axis follows `p_dir`, vertical when `p_dir` is zero; PILL_LENGTH x
## PILL_WIDTH of the cell's shorter side, centred.
static func pill_points(rect: Rect2, p_dir: Vector2i) -> PackedVector2Array:
	var extent: float = minf(rect.size.x, rect.size.y)
	var center: Vector2 = rect.get_center()
	var along: Vector2 = _axis(p_dir)
	var radius: float = extent * PILL_WIDTH * 0.5
	var straight: float = maxf(0.0, extent * PILL_LENGTH * 0.5 - radius)
	var base_angle: float = along.angle()
	var points: PackedVector2Array = PackedVector2Array()
	# Leading cap, from one side round the front to the other.
	var front: Vector2 = center + along * straight
	for i: int in CAP_SEGMENTS + 1:
		var angle: float = base_angle - PI * 0.5 + PI * float(i) / float(CAP_SEGMENTS)
		points.append(front + Vector2(cos(angle), sin(angle)) * radius)
	# Trailing cap, round the back.
	var back: Vector2 = center - along * straight
	for i: int in CAP_SEGMENTS + 1:
		var angle: float = base_angle + PI * 0.5 + PI * float(i) / float(CAP_SEGMENTS)
		points.append(back + Vector2(cos(angle), sin(angle)) * radius)
	return points


## The axis-aligned box of the capsule pill_points() draws inside `rect`:
## PILL_LENGTH along `p_dir` (vertical when zero), PILL_WIDTH across, of the
## cell's shorter side, centred. The stage (EntropyBackdrop.set_pills())
## lights and reflects this box; wider than tall means a pill on its side.
static func pill_box(rect: Rect2, p_dir: Vector2i) -> Rect2:
	var extent: float = minf(rect.size.x, rect.size.y)
	var along: Vector2 = _axis(p_dir)
	var lying: bool = absf(along.x) > absf(along.y)
	var half: Vector2 = Vector2(PILL_LENGTH, PILL_WIDTH) if lying else Vector2(PILL_WIDTH, PILL_LENGTH)
	half *= extent * 0.5
	return Rect2(rect.get_center() - half, half * 2.0)


## The pill's edge width at a cell of `extent` px: at least 3 px and 7 % of
## the cell when selected (as before Dark Stage, so that in high contrast,
## where every edge is white, it still stands out), else 1-2 px.
static func edge_width(extent: float, p_selected: bool) -> float:
	if p_selected:
		return maxf(3.0, extent * 0.07)
	return clampf(extent * 0.04, 1.0, 2.0)


static func _axis(p_dir: Vector2i) -> Vector2:
	if p_dir == Vector2i.ZERO:
		return Vector2(0.0, 1.0)
	return Vector2(p_dir).normalized()


## Draws an operator pill inside `rect` on `canvas` (call it from that item's
## _draw). A zero `p_dir` draws no chevron (tray buttons). `lit` 0..1 fills
## the pill with light (the board's views; every other caller leaves it 0).
static func draw_operator(
		canvas: CanvasItem, rect: Rect2, p_type: int, p_dir: Vector2i, alpha: float = 1.0,
		p_selected: bool = false, p_wireframe: bool = false, lit: float = 0.0) -> void:
	var extent: float = minf(rect.size.x, rect.size.y)
	if extent < 6.0:
		return
	var center: Vector2 = rect.get_center()
	var color: Color = ThemePalette.operator_color(p_type)
	var facing: Vector2 = Vector2(p_dir)

	if p_wireframe:
		var tile: Rect2 = Rect2(center - Vector2(extent, extent) * 0.43, Vector2(extent, extent) * 0.86)
		canvas.draw_rect(tile, Color(color.r, color.g, color.b, alpha), false, 1.5)
		var wire_text: String = GameTypes.op_symbol(p_type)
		if p_dir != Vector2i.ZERO:
			wire_text += GameTypes.dir_arrow(p_dir)
		ThemePalette.draw_text_centered(canvas, center, wire_text, maxi(8, roundi(extent * 0.34)), Color(1.0, 1.0, 1.0, alpha))
		return

	var high_contrast: bool = ThemePalette.high_contrast()
	var amount: float = clampf(lit, 0.0, 1.0)
	var along: Vector2 = _axis(p_dir)
	var half_length: float = extent * PILL_LENGTH * 0.5
	var points: PackedVector2Array = pill_points(rect, p_dir)
	var solus: Color = ThemePalette.solus()
	var glass: Color = UiStyle.color(&"surface.glass")
	var colors: PackedColorArray = PackedColorArray()
	for point: Vector2 in points:
		# -1 at the trailing end, +1 at the leading end.
		var t: float = clampf((point - center).dot(along) / half_length, -1.0, 1.0)
		var idle: Color
		if high_contrast:
			idle = Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, 1.0)
		else:
			idle = glass.lerp(Color(color.r, color.g, color.b, IDLE_TINT), clampf((0.2 - t) / 0.4, 0.0, 1.0))
		var light: Color = color.lerp(solus, (t + 1.0) * 0.5)
		light.a = 1.0
		var fill: Color = idle.lerp(light, amount)
		fill.a *= alpha
		colors.append(fill)
	canvas.draw_polygon(points, colors)

	# The glass's highlight along its upper (or left) side.
	var highlight: Color = UiStyle.color(&"glass.highlight")
	if highlight.a > 0.0 and not high_contrast:
		var side: Vector2 = Vector2(-along.y, along.x)
		if side.y > 0.0 or (is_zero_approx(side.y) and side.x > 0.0):
			side = -side
		var radius: float = extent * PILL_WIDTH * 0.5
		var straight: float = maxf(0.0, half_length - radius)
		var inset: float = maxf(1.0, extent * 0.06)
		var offset: Vector2 = side * maxf(0.0, radius - inset)
		highlight.a *= alpha * (1.0 - 0.5 * amount)
		canvas.draw_line(center - along * straight + offset, center + along * straight + offset,
			highlight, maxf(1.0, extent * 0.03))

	var edge: Color
	if p_selected or high_contrast:
		edge = Color(1.0, 1.0, 1.0, alpha)
	else:
		edge = Color(color.lightened(0.4), 0.7 * alpha)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	canvas.draw_polyline(outline, edge, edge_width(extent, p_selected))

	var dark_ink: bool = amount > 0.5
	var ink: Color = Color(ThemePalette.board_background(), alpha) if dark_ink else Color(1.0, 1.0, 1.0, alpha)
	var shadow: Color = Color(solus, 0.5 * alpha) if dark_ink else Color(0.0, 0.0, 0.0, 0.85 * alpha)
	# The symbol sits a little behind the centre so the chevron has room.
	var symbol_center: Vector2 = center - facing * extent * 0.11
	var arm: float = extent * (0.16 if p_dir != Vector2i.ZERO else 0.2)
	var stroke: float = maxf(minf(2.5, extent * 0.15), extent * 0.075)
	var shadow_extra: float = minf(3.0, extent * 0.12)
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
		canvas.draw_line(symbol_center + line[0], symbol_center + line[1], shadow, stroke + shadow_extra)
	for line: PackedVector2Array in strokes:
		canvas.draw_line(symbol_center + line[0], symbol_center + line[1], ink, stroke)

	if p_dir != Vector2i.ZERO:
		# White chevron with a dark outline (at least 3:1 against the cell).
		var tip: Vector2 = center + facing * extent * 0.4
		var chevron_dark: Color = Color(0.0, 0.0, 0.0, 0.85 * alpha)
		var chevron_ink: Color = Color(1.0, 1.0, 1.0, alpha)
		ThemePalette.draw_arrow_head(canvas, tip + facing * 2.0, facing, extent * 0.2 + 3.0, extent * 0.4 + 5.0, chevron_dark)
		ThemePalette.draw_arrow_head(canvas, tip, facing, extent * 0.18, extent * 0.34, chevron_ink)
