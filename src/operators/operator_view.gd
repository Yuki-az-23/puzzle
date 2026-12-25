extends Control
## Visual for one placed operator (the landing page's look, look port T4):
## the page's glass pill with the operator's sign and a facing chevron, that
## fills with light and throws its aura only when the operator acts. Lives
## in the board's OperatorLayer (and the tutorial's stage); it never takes
## input (the board handles pointer and keys).
##
##     const OperatorView := preload("res://src/operators/operator_view.gd")
##
## Light: `light_up()` (the board calls it where the operator acts on a
## particle, never on a pass-through) makes the light rise over
## StageLight.RISE_SECONDS and fall over FALL_SECONDS (src/ui/stage_light.gd);
## `fade_light()` stops a rise so it only falls (the board calls it on every
## view when it rewinds); `light_level()` is the light 0..1;
## `set_still_light()` holds it at a level (a still picture's lit pill). The lights run
## on the real seconds of `_process`, never on the cascade speed.
## `appear()` fades a placed operator in from alpha 0 over
## UiStyle.LIGHT_EASE_MIN, with no scale, under reduced motion too.
##
## THE PILL: a child Node2D "Pill" (a ShaderQuad: one rect centred on its
## origin, so a turned pill never reads as a Control outside its cell; drawn
## behind this node's own drawing)
## with the page's pill shader (src/ui/look/glass_pill.gdshader, its colours
## from PillColors, the operator colour of the colour-blind mode, a flat fill
## and a white edge in high contrast). Idle, its black glass has a rim in the
## operator's own colour (PillColors.rim(), edge_width()), so a placed piece
## keeps the colour of its tray tile (phone audit 2026-12-22, F5). It is
## PILL_LENGTH of the cell long and
## PILL_RATIO as wide (the page's 1 : 1.6), turned to the facing
## (`facing_angle()`: the pill's bright top end leads). Its instance `lit` is
## the page's ease of the light (PillColors.page_ease). This node draws over
## it the sign (PillColors.sign_color(): #cfd4d8 -> white as it lights, with
## a dark shadow), the chevron and, when `selected` (the board's current
## piece), ONE thin white line round the pill: outside the rim with a hair
## of dark between (outline_points()), so the piece keeps its colour. Until
## the phone audit it was a heavy white edge over the rim, inside the
## cursor's ring; the board now shows one outline a cell
## (BoardMarks.outline_on()), and while the keyboard's cursor stands on the
## piece the line is its focus mark (`focus_width`: focus.ring, as heavy as
## the ring). Lifted (dragged): the pill at 0.6 alpha. Debug wireframe:
## no pill, the old outline, symbol and arrow character.
##
## THE AURA: a child Node2D named "Aura" (LightTextures.additive_material(),
## show_behind_parent, before the Pill so it is under it), centred on the cell
## and turned with the pill (`aura_rotation()`). Two pictures, by the
## Graphics setting (LookLevel):
##   Full   a child ShaderQuad of the Aura, `aura_quad()`, with the operator's
##          own landing aura shader (aura_kin / tide / echo / prism), AURA_HALF
##          x the pill's long half in size. Its instance `act` is
##          `aura_act()` = PillColors.page_ease(light_level()) x the shader
##          gate; its `floor_dep` is `aura_floor_depth()` = floor_below / the
##          pill's long half, and `down_dir` the world's down seen from the
##          turned quad (`pill_down()`). The shader measures each pixel's
##          depth along that world down, so the fade line is the board's
##          floor itself whichever way the pill faces, and the turned
##          pill's real extent (long half standing, half width lying) is
##          what stands above it; no upright height is assumed. The shaders are loaded the
##          first time an aura is shown at Full (never at Light).
##   Light  the LightTextures.aura(op_type) picture over AURA_SCALE x the cell,
##          in ThemePalette.operator_color() at alpha light_level() x the
##          texture gate (`aura_texture_alpha()`). The picture is asked for
##          the first time that gate opens (`aura_texture()`; never at Full).
## A change of level while lit never cuts a light: the two gates move like
## a StageLight (rise 0.5 s, fall 0.8 s) and snap only while the light is
## dark. `aura_visible()` (lit, not in debug wireframe, not in high contrast
## and not under reduced motion) shows or hides the whole Aura node; both
## settings are read every frame the light runs and in the Aura's own _draw,
## so a setting that flips mid-replay hides it on the next frame while the
## light keeps its level. The pill's fill of light stays in every mode.
## `floor_below` is the distance in px from the cell's centre down to the
## board's floor (the board sets it in _place_view(); NO_FLOOR: none).
##
## The aura shaders' shared values (u_time: real seconds while an aura runs,
## u_grain: the stage's grain step at that time, u_res_y: the window's
## height in pixels) are sent once per frame by the first view that runs.
##
## The static draw_operator() draws the same pill on any CanvasItem without
## a shader (the placement ghost, the lifted operator, the tray buttons,
## hints, tutorial captions, the result screen): the page's black glass with
## its glow from the trailing end and the board's rim in the operator colour,
## the five-stop fill as `lit` rises, the sign and the chevron, and the same
## line round it when selected (the tray's armed tile, a dragged piece); they
## draw no aura. `pill_points()`, `pill_box()`, `outline_points()`,
## `outline_width()`, `edge_width()`, `ghost_rim()`, `facing_angle()` and
## `pill_down()` are its pure geometry.
##
## A GHOST (`ghost`: the moves of follow me, a hint's piece, the placement
## ghost) is a piece that is not there yet: its rim is dashed (ghost_rim()),
## like every other mark on the board of something that is not there yet, and
## its head is an outline (outlined_head(); BoardMarks, THE HEAD TO COME, has
## the same one): a full white head is a piece that stands. Only a ghost that
## plays the piece, follow me's demo, has a full head, and hands it over to
## the outline as it settles (head_shares()).

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const PillColors := preload("res://src/ui/look/pill_colors.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")

## The pill's length as a share of the cell, and its width to length (the
## page's 1 : 1.6).
const PILL_LENGTH: float = 0.86
const PILL_RATIO: float = 0.625
const PILL_WIDTH: float = PILL_LENGTH * PILL_RATIO
## The sign: how far behind the middle of the cell it sits. The white arrow
## head: how far its tip lies from that middle, its length and its width. All
## as shares of the cell.
const SIGN_BACK: float = 0.11
const HEAD_TIP: float = 0.4
const HEAD_LENGTH: float = 0.18
const HEAD_WIDTH: float = 0.34
## A GHOST's rim: how many dashes go round it, and a dash's share of the way
## from one to the next.
const GHOST_DASHES: int = 8
const GHOST_DASH_SHARE: float = 0.62
## AN OUTLINED HEAD (its tip is where a full head has it, HEAD_TIP), as shares
## of the cell: its length and the width of its base, and its line; the least
## length and the least line in px, so that it stays hollow on a small cell.
const OUTLINED_HEAD: Vector2 = Vector2(0.15, 0.34)
const OUTLINED_HEAD_LEAST: float = 4.4
const OUTLINED_WIDTH: float = 0.04
const OUTLINED_WIDTH_LEAST: float = 1.25
## The texture aura's side as a share of the cell (Light).
const AURA_SCALE: float = 2.4
## Half the aura shader's quad, in units of the pill's long half (every
## aura ends by 3.0 of them).
const AURA_HALF: Vector2 = Vector2(3.7, 4.1)
const AURA_SHADER_PATHS: Array[String] = [
	"res://src/ui/look/aura_kin.gdshader",
	"res://src/ui/look/aura_tide.gdshader",
	"res://src/ui/look/aura_echo.gdshader",
	"res://src/ui/look/aura_prism.gdshader",
]
## No floor under the pill (portrait, the tutorial): the aura never fades.
const NO_FLOOR: float = 1.0e6
## The shader's floor depth for "no floor", in pill units.
const FLOOR_DEP_NONE: float = 100.0
## Points per half circle of the capsule.
const CAP_SEGMENTS: int = 16
## The line round the current piece: its width as a share of the cell, its
## least and most in px, the most a focus mark may take of the cell; and the
## dark between it and the rim, the same way.
const OUTLINE_SHARE: float = 0.06
const OUTLINE_LEAST: float = 1.5
const OUTLINE_MOST: float = 3.0
const OUTLINE_FOCUS_SHARE: float = 0.1
const OUTLINE_GAP_SHARE: float = 0.02
const OUTLINE_GAP_LEAST: float = 0.6
const OUTLINE_GAP_MOST: float = 1.5

## GameTypes.OpType.
var op_type: int = GameTypes.OpType.ADDER
## Facing direction (unit Vector2i).
var dir: Vector2i = GameTypes.DIR_RIGHT
## Grid cell.
var grid_pos: Vector2i = Vector2i.ZERO
## The current piece: draws the line round the pill.
var selected: bool = false:
	set(value):
		if selected != value:
			selected = value
			queue_redraw()
## The keyboard cursor stands on this current piece: its line is the focus
## mark, focus.ring and at least this many px (0: the cursor is elsewhere).
var focus_width: float = 0.0:
	set(value):
		if focus_width != value:
			focus_width = value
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
## The sign's size and stroke as a share of the board's (draw_marks()
## `sign_scale`): 1 on the board; the title's smaller upright pills.
var sign_scale: float = 1.0:
	set(value):
		if sign_scale != value:
			sign_scale = value
			queue_redraw()
## Px from the cell's centre down to the board's floor (NO_FLOOR: none).
var floor_below: float = NO_FLOOR:
	set(value):
		if floor_below != value:
			floor_below = value
			_send_floor()

var _light: StageLight = StageLight.new()
var _appear_left: float = 0.0
var _aura: AuraGlow = null
var _pill: ShaderQuad = null
var _quad: ShaderQuad = null
var _shader_gate: float = 0.0
var _texture_gate: float = 0.0
var _act: float = 0.0
var _sent_act: float = -1.0
var _sent_lit: float = -1.0

static var _aura_materials: Array[ShaderMaterial] = []
static var _shared_frame: int = -1
static var _shared_time: float = 0.0


## One rect of `quad_size` centred on the node's origin, for a shader
## (the pill, the aura quad). A Node2D, not a Control: turned, it is never
## measured as a box outside its cell. UV runs 0..1 across the rect, as on
## a ColorRect.
class ShaderQuad:
	extends Node2D

	var quad_size: Vector2 = Vector2.ZERO:
		set(value):
			if quad_size != value:
				quad_size = value
				queue_redraw()

	func _draw() -> void:
		if quad_size.x <= 0.0 or quad_size.y <= 0.0:
			return
		# A shader that fails to compile draws this colour: nothing.
		draw_rect(Rect2(-quad_size * 0.5, quad_size), Color(0.0, 0.0, 0.0, 0.0))


## The texture aura behind the pill (Light). Its tint and alpha are its
## self_modulate (so the shader quad under it keeps its own colours); it
## draws nothing in high contrast or under reduced motion.
class AuraGlow:
	extends Node2D

	var texture: Texture2D = null
	var side: float = 0.0

	func _draw() -> void:
		if texture == null or self_modulate.a <= 0.0 or side <= 0.0:
			return
		if ThemePalette.high_contrast() or ThemePalette.reduced_motion():
			return
		draw_texture_rect(texture, Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), false)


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
	_pill = ShaderQuad.new()
	_pill.name = "Pill"
	_pill.show_behind_parent = true
	add_child(_pill)
	resized.connect(_on_resized)


## Sets what the pill shows.
func configure(p_type: int, p_dir: Vector2i, p_pos: Vector2i) -> void:
	op_type = p_type
	dir = p_dir
	grid_pos = p_pos
	# The Light picture is made (or fetched) only once its gate opens
	# (_update_aura), so a board at Full never builds one.
	_aura.texture = null
	if _quad != null:
		_quad.queue_free()
		_quad = null
		_sent_act = -1.0
	_place()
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


## Holds the light at `level` (0..1) with no rise and no fall: a still
## picture's lit pill (the title's still stage). The pill's fill shows it in
## every mode; the aura only where aura_visible(). The next light_up(),
## fade_light() or stepped frame moves the light again.
func set_still_light(level: float) -> void:
	_light.reset()
	_light.level = clampf(level, 0.0, 1.0)
	_update_aura()
	queue_redraw()


## The light, 0..1.
func light_level() -> float:
	return _light.level


## Whether the aura shows: lit, not in debug wireframe, and neither high
## contrast nor reduced motion.
func aura_visible() -> bool:
	return _light.level > 0.0 and not wireframe \
		and not ThemePalette.high_contrast() and not ThemePalette.reduced_motion()


## The aura shader's `act` now (0 while it is not shown).
func aura_act() -> float:
	return _act


## The texture aura's alpha now (0 while it is not shown).
## The Light picture the Aura node draws; null until the Light gate first
## opened (a view that has only ever been at Full has none).
func aura_texture() -> Texture2D:
	return _aura.texture


func aura_texture_alpha() -> float:
	if not aura_visible():
		return 0.0
	return _light.level * _texture_gate


## The Aura node's turn: the pill's facing_angle().
func aura_rotation() -> float:
	return _aura.rotation


## The aura shader's floor depth: floor_below in units of the pill's long
## half (FLOOR_DEP_NONE with no floor).
func aura_floor_depth() -> float:
	var long_half: float = _long_half()
	if floor_below >= NO_FLOOR * 0.5 or long_half <= 0.0:
		return FLOOR_DEP_NONE
	return floor_below / long_half


## The aura shader's quad (made the first time an aura shows at Full).
func aura_quad() -> ShaderQuad:
	return _quad


func _process(delta: float) -> void:
	_light.step(delta)
	if _appear_left > 0.0:
		_appear_left = maxf(0.0, _appear_left - delta)
		modulate.a = 1.0 - _appear_left / UiStyle.LIGHT_EASE_MIN
	_step_gates(delta)
	_update_aura()
	if _quad != null and _quad.visible:
		_feed_shared(delta)
	queue_redraw()
	# A hit with no time stepped yet has level 0 but still rises: only a
	# real step that leaves the light dark ends it.
	if delta > 0.0 and _light.level <= 0.0 and _appear_left <= 0.0:
		set_process(false)


## Moves the Full and Light gates towards the Graphics level: like a light
## while lit, at once while dark.
func _step_gates(delta: float) -> void:
	var look: StringName = LookLevel.of_settings(ThemePalette.settings())
	var want_shader: float = 1.0 if LookLevel.aura_shader(look) else 0.0
	var want_texture: float = 1.0 if look == LookLevel.LIGHT else 0.0
	if _light.level <= 0.0:
		_shader_gate = want_shader
		_texture_gate = want_texture
		return
	_shader_gate = _gate_toward(_shader_gate, want_shader, delta)
	_texture_gate = _gate_toward(_texture_gate, want_texture, delta)


static func _gate_toward(value: float, target: float, delta: float) -> float:
	if target > value:
		return minf(target, value + delta / StageLight.RISE_SECONDS)
	return maxf(target, value - delta / StageLight.FALL_SECONDS)


func _update_aura() -> void:
	var shown: bool = aura_visible()
	_aura.visible = shown
	if _light.level <= 0.0:
		_step_gates(0.0)
	if shown and _texture_gate > 0.0 and _aura.texture == null:
		_aura.texture = LightTextures.aura(op_type)
	var tint: Color = ThemePalette.operator_color(op_type)
	_aura.self_modulate = Color(tint.r, tint.g, tint.b, _light.level * _texture_gate if shown else 0.0)
	_aura.queue_redraw()
	_act = PillColors.page_ease(_light.level) * _shader_gate if shown else 0.0
	if shown and _shader_gate > 0.0 and _quad == null:
		_make_quad()
	if _quad != null:
		_quad.visible = shown and _shader_gate > 0.0
		if _quad.visible and _sent_act != _act:
			_sent_act = _act
			_quad.set_instance_shader_parameter(&"act", _act)
	var lit: float = PillColors.page_ease(_light.level)
	if lit != _sent_lit:
		_sent_lit = lit
		_pill.set_instance_shader_parameter(&"lit", lit)


func _make_quad() -> void:
	_quad = ShaderQuad.new()
	_quad.name = "AuraQuad"
	_quad.material = aura_material(op_type)
	_aura.add_child(_quad)
	_sent_act = -1.0
	_place()


## The shared aura shader material of `kind` (loaded on first use).
static func aura_material(kind: int) -> ShaderMaterial:
	if _aura_materials.is_empty():
		for path: String in AURA_SHADER_PATHS:
			var made: ShaderMaterial = ShaderMaterial.new()
			made.shader = load(path) as Shader
			made.set_shader_parameter(&"u_a", PILL_RATIO)
			made.set_shader_parameter(&"u_half", AURA_HALF)
			_aura_materials.append(made)
	return _aura_materials[clampi(kind, 0, _aura_materials.size() - 1)]


## Sends the aura shaders' shared values once per frame.
func _feed_shared(delta: float) -> void:
	var frame: int = Engine.get_process_frames()
	if frame == _shared_frame:
		return
	_shared_frame = frame
	_shared_time += delta
	var grain: float = float(EntropyBackdrop.grain_step_at(_shared_time))
	var res_y: float = size.y
	var viewport: Viewport = get_viewport()
	if viewport is Window:
		res_y = float((viewport as Window).size.y)
	elif viewport is SubViewport:
		res_y = float((viewport as SubViewport).size.y)
	for made: ShaderMaterial in _aura_materials:
		made.set_shader_parameter(&"u_time", _shared_time)
		made.set_shader_parameter(&"u_grain", grain)
		made.set_shader_parameter(&"u_res_y", res_y)


func _on_resized() -> void:
	_place()


## Places and turns the pill and the aura for the cell size and facing.
func _place() -> void:
	var angle: float = facing_angle(dir)
	var long_half: float = _long_half()
	var half: Vector2 = Vector2(long_half * PILL_RATIO, long_half)
	var pad: Vector2 = Vector2(PillColors.PILL_PAD, PillColors.PILL_PAD)
	_pill.quad_size = (half + pad) * 2.0
	_pill.position = size * 0.5
	_pill.rotation = angle
	_pill.set_instance_shader_parameter(&"half_size", half)
	_aura.position = size * 0.5
	_aura.rotation = angle
	_aura.side = minf(size.x, size.y) * AURA_SCALE
	_aura.queue_redraw()
	if _quad != null:
		var quad_half: Vector2 = AURA_HALF * long_half
		_quad.position = Vector2.ZERO
		_quad.quad_size = quad_half * 2.0
		_quad.set_instance_shader_parameter(&"down_dir", pill_down(dir))
		_send_floor()


func _send_floor() -> void:
	if _quad != null:
		_quad.set_instance_shader_parameter(&"floor_dep", aura_floor_depth())


func _long_half() -> float:
	return minf(size.x, size.y) * PILL_LENGTH * 0.5


func _draw() -> void:
	var alpha: float = 0.6 if lifted else 1.0
	_pill.visible = not wireframe and minf(size.x, size.y) >= 6.0
	_pill.material = PillColors.material(op_type, ThemePalette.color_blind_mode(), ThemePalette.high_contrast())
	_pill.modulate.a = alpha
	if wireframe:
		draw_operator(self, Rect2(Vector2.ZERO, size), op_type, dir, alpha, selected, true)
		return
	var extent: float = minf(size.x, size.y)
	if extent < 6.0:
		return
	if selected:
		draw_outline(self, Rect2(Vector2.ZERO, size), dir, alpha, focus_width)
	draw_marks(self, Rect2(Vector2.ZERO, size), op_type, dir, alpha, PillColors.page_ease(_light.level), sign_scale)


## The pill's turn for `p_dir`: 0 standing (UP, or no facing), PI / 2 for
## RIGHT, PI for DOWN, -PI / 2 for LEFT (the pill's bright end leads).
static func facing_angle(p_dir: Vector2i) -> float:
	if p_dir == Vector2i.ZERO:
		return 0.0
	return wrapf(atan2(float(p_dir.y), float(p_dir.x)) + PI * 0.5, -PI, PI)


## The world's down as the turned aura quad sees it (its p has y up): the
## shader's `down_dir`, so the floor fade is under the board whichever way
## the pill faces.
static func pill_down(p_dir: Vector2i) -> Vector2:
	var angle: float = facing_angle(p_dir)
	return Vector2(sin(angle), -cos(angle))


## The capsule's outline inside `rect` (closed, not repeated): its long
## axis follows `p_dir`, vertical when `p_dir` is zero; PILL_LENGTH x
## PILL_WIDTH of the cell's shorter side, centred, grown by `grow` px on
## every side (a line that runs round it, or inside its edge).
static func pill_points(rect: Rect2, p_dir: Vector2i, grow: float = 0.0) -> PackedVector2Array:
	var extent: float = minf(rect.size.x, rect.size.y)
	var center: Vector2 = rect.get_center()
	var along: Vector2 = _axis(p_dir)
	var radius: float = extent * PILL_WIDTH * 0.5
	var straight: float = maxf(0.0, extent * PILL_LENGTH * 0.5 - radius)
	radius = maxf(0.0, radius + grow)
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


## Whether `box`, in the coordinates of a cell of `extent` px, lies off the
## pill that faces `p_dir`, and off the line round it when it is the current
## piece, with `gap` px between (LOST MARKS in the board's header).
static func clear_of(extent: float, p_dir: Vector2i, box: Rect2, gap: float = 1.0) -> bool:
	var pill: Rect2 = pill_box(Rect2(Vector2.ZERO, Vector2(extent, extent)), p_dir)
	var radius: float = minf(pill.size.x, pill.size.y) * 0.5
	# The capsule is everything within `radius` of its middle line.
	var middle: Rect2 = pill.grow(-radius)
	var apart: Vector2 = (box.position - middle.end).max(middle.position - box.end).max(Vector2.ZERO)
	return apart.length() >= radius + _outline_gap(extent) + outline_width(extent) + gap


## Whether a cross drawn over the pill of a piece, in `box` in the coordinates
## of a cell of `extent` px, leaves all the piece says to be seen: it is off
## its sign, and off its white arrow head, or that head points in between two
## of its arms (LineMesh.arrow_between()).
static func sign_clear_of(extent: float, p_type: int, p_dir: Vector2i, box: Rect2) -> bool:
	var facing: Vector2 = Vector2(p_dir)
	var middle: Vector2 = Vector2(extent, extent) * 0.5
	if box.intersects(Rect2(middle - facing * extent * SIGN_BACK, Vector2.ZERO).grow(sign_arm(extent, p_type, true) + sign_stroke(extent, p_type) * 0.5)):
		return false
	var tip: Vector2 = middle + facing * extent * HEAD_TIP
	return LineMesh.arrow_between(tip, facing, box) or not LineMesh.arrow_meets(tip, facing, extent * HEAD_LENGTH, extent * HEAD_WIDTH, box)


## The rim's width at a cell of `extent` px (PillColors.rim_width(), 1.25-2.5
## px, inside the capsule's edge); `p_selected`: how much wider the line round
## the current piece makes the drawn pill, both sides together (the room a
## tray tile keeps for it).
static func edge_width(extent: float, p_selected: bool) -> float:
	if p_selected:
		return 2.0 * (_outline_gap(extent) + outline_width(extent))
	return PillColors.rim_width(extent * PILL_LENGTH * 0.5)


## A GHOST's rim: the dashes along pill_points(rect, p_dir, grow), all of one
## length and evenly round it.
static func ghost_rim(rect: Rect2, p_dir: Vector2i, grow: float = 0.0) -> Array[PackedVector2Array]:
	var outline: PackedVector2Array = pill_points(rect, p_dir, grow)
	var perimeter: float = 0.0
	for i: int in outline.size():
		perimeter += outline[i].distance_to(outline[(i + 1) % outline.size()])
	var period: float = perimeter / float(GHOST_DASHES)
	return GlassPillBox.dash_runs(outline, period * GHOST_DASH_SHARE, period * (1.0 - GHOST_DASH_SHARE))


## Draws that rim on `canvas`, `width` px wide: one command.
static func draw_ghost_rim(canvas: CanvasItem, rect: Rect2, p_dir: Vector2i, grow: float, ink: Color, width: float) -> void:
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	for run: PackedVector2Array in ghost_rim(rect, p_dir, grow):
		mesh.line(run, ink, width)
	mesh.draw(canvas)


## AN OUTLINED HEAD in the cell `rect`: the tip, then the two corners of its
## base; empty for no facing. Pure.
static func outlined_head(rect: Rect2, p_dir: Vector2i) -> PackedVector2Array:
	var extent: float = minf(rect.size.x, rect.size.y)
	if p_dir == Vector2i.ZERO or extent <= 0.0:
		return PackedVector2Array()
	var facing: Vector2 = Vector2(p_dir).normalized()
	var wing: Vector2 = facing.orthogonal() * OUTLINED_HEAD.y * 0.5 * extent
	var tip: Vector2 = rect.get_center() + facing * HEAD_TIP * extent
	var foot: Vector2 = tip - facing * maxf(OUTLINED_HEAD_LEAST, OUTLINED_HEAD.x * extent)
	return PackedVector2Array([tip, foot + wing, foot - wing])


## The line of an outlined head in a cell of `extent` px.
static func outlined_width(extent: float) -> float:
	return maxf(OUTLINED_WIDTH_LEAST, extent * OUTLINED_WIDTH)


## How strong the full head (x) and the outlined one (y) of a facing are, as
## shares of the piece's own strength: a piece that stands has the full one, a
## `ghost` the outline, and one that plays the piece the full one by `played`
## (0..1). Pure.
static func head_shares(ghost: bool, played: float) -> Vector2:
	var full: float = clampf(played, 0.0, 1.0) if ghost else 1.0
	return Vector2(full, 1.0 - full)


## The width of the line round the current piece at a cell of `extent` px.
## `ring_width`: as a focus mark it is at least that wide, as far as the cell
## has the room (OUTLINE_FOCUS_SHARE).
static func outline_width(extent: float, ring_width: float = 0.0) -> float:
	var width: float = clampf(extent * OUTLINE_SHARE, OUTLINE_LEAST, OUTLINE_MOST)
	return maxf(width, minf(ring_width, extent * OUTLINE_FOCUS_SHARE))


static func _outline_gap(extent: float) -> float:
	return clampf(extent * OUTLINE_GAP_SHARE, OUTLINE_GAP_LEAST, OUTLINE_GAP_MOST)


## The middle of the line of `width` px round the current piece in the cell
## `rect`, closed: outside the pill, so its coloured rim stays whole.
static func outline_points(rect: Rect2, p_dir: Vector2i, width: float) -> PackedVector2Array:
	var points: PackedVector2Array = pill_points(rect, p_dir, _outline_gap(minf(rect.size.x, rect.size.y)) + width * 0.5)
	points.append(points[0])
	return points


## Draws that line on `canvas`: one command. `ring_width` over 0: the
## keyboard's focus mark, in focus.ring.
static func draw_outline(canvas: CanvasItem, rect: Rect2, p_dir: Vector2i, alpha: float, ring_width: float = 0.0) -> void:
	var ink: Color = ThemePalette.focus() if ring_width > 0.0 else Color.WHITE
	ink.a *= alpha
	var width: float = outline_width(minf(rect.size.x, rect.size.y), ring_width)
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	mesh.line(outline_points(rect, p_dir, width), ink, width)
	mesh.draw(canvas)


## THE SIGN's half length on a cell of `extent` px. Echo's star has longer,
## thinner strokes than the other signs: its six points were a blob on a
## phone's small cells.
static func sign_arm(extent: float, p_type: int, facing: bool) -> float:
	return extent * (0.16 if facing and p_type != GameTypes.OpType.MULTIPLIER else 0.2)


## The width of the sign's strokes on a cell of `extent` px.
static func sign_stroke(extent: float, p_type: int) -> float:
	if p_type == GameTypes.OpType.MULTIPLIER:
		return maxf(1.5, extent * 0.06)
	return maxf(minf(2.5, extent * 0.15), extent * 0.075)


static func _axis(p_dir: Vector2i) -> Vector2:
	if p_dir == Vector2i.ZERO:
		return Vector2(0.0, 1.0)
	return Vector2(p_dir).normalized()


## Draws an operator pill inside `rect` on `canvas` (call it from that item's
## _draw). A zero `p_dir` draws a standing pill and no chevron (tray
## buttons). `lit` 0..1 fills the pill with light (the tray's armed pill;
## the board's views draw their pill with the shader instead). `ghost`: a
## piece that is not there yet (A GHOST in the header); `played`: how far it
## plays one that is (head_shares()).
static func draw_operator(
		canvas: CanvasItem, rect: Rect2, p_type: int, p_dir: Vector2i, alpha: float = 1.0,
		p_selected: bool = false, p_wireframe: bool = false, lit: float = 0.0, ghost: bool = false, played: float = 0.0) -> void:
	var extent: float = minf(rect.size.x, rect.size.y)
	if extent < 6.0:
		return
	var center: Vector2 = rect.get_center()
	var color: Color = ThemePalette.operator_color(p_type)

	if p_wireframe:
		var tile: Rect2 = Rect2(center - Vector2(extent, extent) * 0.43, Vector2(extent, extent) * 0.86)
		canvas.draw_rect(tile, Color(color.r, color.g, color.b, alpha), false, 1.5)
		var wire_text: String = GameTypes.op_symbol(p_type)
		if p_dir != Vector2i.ZERO:
			wire_text += GameTypes.dir_arrow(p_dir)
		ThemePalette.draw_text_centered(canvas, center, wire_text, maxi(8, roundi(extent * 0.34)), Color(1.0, 1.0, 1.0, alpha))
		return

	var high_contrast: bool = ThemePalette.high_contrast()
	var mode: StringName = ThemePalette.color_blind_mode()
	var amount: float = clampf(lit, 0.0, 1.0)
	# The bright end leads; a standing pill (no facing) is bright on top.
	var lead: Vector2 = Vector2(0.0, -1.0) if p_dir == Vector2i.ZERO else Vector2(p_dir).normalized()
	var side: Vector2 = Vector2(-lead.y, lead.x)
	var half_length: float = extent * PILL_LENGTH * 0.5
	var half_width: float = extent * PILL_WIDTH * 0.5
	var points: PackedVector2Array = pill_points(rect, p_dir)
	var stops: Array[Color] = PillColors.stops(p_type, mode)
	var glow: Color = PillColors.idle_glow(p_type, mode)
	var colors: PackedColorArray = PackedColorArray()
	for point: Vector2 in points:
		# u: 0 at the leading end, 1 at the trailing end; x: 0..1 across.
		var u: float = clampf(0.5 - 0.5 * (point - center).dot(lead) / half_length, 0.0, 1.0)
		var x: float = clampf(0.5 + 0.5 * (point - center).dot(side) / maxf(half_width, 0.001), 0.0, 1.0)
		var fill: Color
		if high_contrast:
			fill = Color(color.r * 0.55, color.g * 0.55, color.b * 0.55, 1.0).lerp(Color(color, 1.0), amount)
		else:
			# The page's idle glass: #020203 and the glow from the trailing end.
			var reach: float = Vector2((x - 0.5) / 1.3, (u - 1.12) / 0.58).length()
			var idle: Color = PillColors.IDLE_GLASS.lerp(Color(glow, 1.0), glow.a * clampf(1.0 - reach / 0.72, 0.0, 1.0))
			fill = idle.lerp(PillColors.fill_at(stops, u), amount)
		fill.a = alpha
		colors.append(fill)
	canvas.draw_polygon(points, colors)

	# The board's rim, inside the pill's edge as the shader draws it, so a dark
	# pill reads on any ground (a tray button, the placement ghost) and a tile
	# looks like the piece it places.
	var edge: Color = Color.WHITE if high_contrast else PillColors.rim(p_type, mode)
	edge.a *= alpha
	var rim: float = edge_width(extent, false)
	if ghost:
		draw_ghost_rim(canvas, rect, p_dir, -rim * 0.5, edge, rim)
	else:
		var outline: PackedVector2Array = pill_points(rect, p_dir, -rim * 0.5)
		outline.append(outline[0])
		canvas.draw_polyline(outline, edge, rim, true)
	if p_selected:
		draw_outline(canvas, rect, p_dir, alpha)
	draw_marks(canvas, rect, p_type, p_dir, alpha, amount, 1.0, head_shares(ghost, played))


## The sign (PillColors.sign_color(), with a dark shadow) and, for a
## facing, the white chevron with its dark outline, in the cell `rect`.
## Public: the particle layer draws it again over a bead that is in the
## pill's glass (ParticleSpawner SIGNS), so the sign is never a copy.
## `sign_scale` shrinks the sign and its stroke (not the chevron); `heads`:
## head_shares().
static func draw_marks(canvas: CanvasItem, rect: Rect2, p_type: int, p_dir: Vector2i, alpha: float, lit: float, sign_scale: float = 1.0, heads: Vector2 = Vector2(1.0, 0.0)) -> void:
	var extent: float = minf(rect.size.x, rect.size.y)
	var center: Vector2 = rect.get_center()
	var facing: Vector2 = Vector2(p_dir)
	var ink: Color = PillColors.sign_color(lit)
	ink.a = alpha
	var shadow: Color = Color(0.0, 0.0, 0.0, 0.85 * alpha)
	# The symbol sits a little behind the centre so the chevron has room.
	var symbol_center: Vector2 = center - facing * extent * SIGN_BACK
	var arm: float = sign_arm(extent, p_type, p_dir != Vector2i.ZERO) * sign_scale
	var stroke: float = sign_stroke(extent, p_type) * sign_scale
	var shadow_extra: float = minf(3.0, extent * 0.12) * sign_scale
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
		var tip: Vector2 = center + facing * extent * HEAD_TIP
		var chevron_dark: Color = Color(0.0, 0.0, 0.0, 0.85 * alpha)
		var chevron_ink: Color = Color(1.0, 1.0, 1.0, alpha)
		ThemePalette.draw_arrow_head(canvas, tip + facing * 2.0, facing, extent * 0.2 + 3.0, extent * 0.4 + 5.0, chevron_dark)
		if heads.x > 0.0:
			ThemePalette.draw_arrow_head(canvas, tip, facing, extent * HEAD_LENGTH, extent * HEAD_WIDTH, Color(chevron_ink, alpha * heads.x))
		if heads.y > 0.0:
			var head: PackedVector2Array = outlined_head(rect, p_dir)
			head.append(head[0])
			var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
			mesh.line(head, Color(chevron_ink, alpha * heads.y), outlined_width(extent))
			mesh.draw(canvas)
