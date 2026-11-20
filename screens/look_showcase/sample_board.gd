extends Control
## SampleBoard: the look showcase's small board (5 x 4 glass cells) in the
## landing page's language. It is a picture of a board, not the game: no
## GameSession, no rules, no player texts. Nothing in the game uses it.
##
## On it: the four operators as glass pills (glass_pill.gdshader, the page's
## CSS pill), each with its own landing aura (aura_kin / tide / echo / prism
## .gdshader on an additive quad behind the pill), an Emitter, an Observer, a
## Barrier, two resting particles and two that travel a fixed path on
## `pulse()`. A travelling particle that reaches an operator lights it.
##
## TIMING is the game's: no light goes from 0 to full, or from full to 0, in
## under UiStyle.LIGHT_EASE_MIN (0.5 s). Three things keep that true:
##   - Every light is a StageLight (rise 0.5 s, fall 0.8 s): the operators,
##     the refused-move edge, the stress field. The Observer's halo has its
##     own level at the same rates (`_observer_glow`). The aura shaders get
##     the page's smoothstep of the level (index.html 1318).
##   - A SETTING never cuts or shows a light in one frame. Each family of
##     lights has a gate 0..1 that moves at the same rates and multiplies
##     every light of the family: `_shader_gate` (aura shaders, and through
##     stage_act() the stage's tint wash and reflection), `_glow_gate` (the
##     halos and the refused glow) and `_texture_gate` (the Light level's
##     aura textures). Turning reduced motion or high contrast on or off, or
##     changing the graphics level, moves the gates; lights already lit fall
##     over 0.8 s or rise over 0.5 s. A gate snaps only while its family has
##     nothing lit.
##   - The stress count changes only in the dark: a new count first lets the
##     stress light fall to 0 (the old count, strength and places are drawn
##     meanwhile), then the new one rises (`_stress_shown`).
## Pieces that are not lights (a particle, the Observer's ring, the still
## refused edge of reduced motion: a 3 px line on one cell) may appear at once.
##
## The owner sets the modes, then calls `step(delta)` every frame and
## `set_shader_frame()` with the shared shader values:
##   full           the aura shaders; false = the Light level: the game's
##                  cheap aura textures (LightTextures) instead. The aura
##                  shaders are loaded, and their quads made, the first time
##                  they are shown: at the Light level they are never loaded
##   reduced        no aura, no halo, no breath, particles step cell to cell,
##                  the refused edge is a still edge for REFUSED_STILL_SECONDS
##   high_contrast  no glow of any kind, opaque cells, white edges
##   exact          the stage shader draws the operators' auras itself (the
##                  page's single pass); their quads are then hidden
##   stress         extra auras lit over the board (0, 4, 12, 24, 48); they
##                  are dimmed as they multiply so the board never whites out,
##                  which does not change their cost
## A layer is drawn again only when something it shows changed, and a shader
## value is sent only when it changed (Widgets.send()).
## `pulse()` fires the sample pulse, `refuse()` the refused-move signal on the
## Barrier's cell. `hold_ops` / `hold_refused` keep those lights at full (for
## a screenshot). `operator_count()`, `stage_pill(kind)`, `stage_act(kind)`,
## `floor_y()`, `wash()` and `shader_gate()` are what the stage shader needs,
## in this control's own coordinates.
##
## Colours are the page's (Widgets.OP_RGB, the CSS fills); particle colours
## and shapes are the game's (GameTypes). High contrast and reduced motion
## are this node's own flags: the player's settings are never read.

const StageLight := preload("res://src/ui/stage_light.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const Particle := preload("res://src/particles/particle.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const Widgets := preload("res://screens/look_showcase/look_widgets.gd")

## Loaded on demand (_ensure_auras): the Light level never loads them.
const AURA_SHADER_PATHS: PackedStringArray = [
	"res://screens/look_showcase/aura_kin.gdshader",
	"res://screens/look_showcase/aura_tide.gdshader",
	"res://screens/look_showcase/aura_echo.gdshader",
	"res://screens/look_showcase/aura_prism.gdshader",
]
const PILL_SHADER: Shader = preload("res://screens/look_showcase/glass_pill.gdshader")

const COLS: int = 5
const ROWS: int = 4
## The page's pill is 1 : 1.6 (index.html 202, 214), so a = 0.625.
const PILL_HEIGHT: float = 0.86
const PILL_RATIO: float = 0.625
## Half the aura quad, in pill units (every aura ends by d = 3.0).
const AURA_HALF: Vector2 = Vector2(3.7, 4.1)
const PILL_PAD: float = 2.0
## Seconds a travelling particle takes per cell (the game's replay step).
const STEP_SECONDS: float = 0.35
const PARTICLE_GAP_SECONDS: float = 1.05
const AUTO_PAUSE_SECONDS: float = 3.0
const REFUSED_STILL_SECONDS: float = 1.3
const REQUIRED: int = 4
const STRESS_MAX: int = 48

## Operator cells by kind: Kin, Tide, Echo, Prism (GameTypes.OpType order).
const OP_CELLS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(3, 0), Vector2i(1, 3), Vector2i(3, 3)]
const EMITTER_CELL: Vector2i = Vector2i(0, 0)
const OBSERVER_CELL: Vector2i = Vector2i(0, 3)
const BARRIER_CELL: Vector2i = Vector2i(2, 1)
## Resting particles: [cell, GameTypes.ParticleType].
const RESTING: Array = [[Vector2i(2, 2), 2], [Vector2i(0, 2), 3]]
const TRAVELLERS: Array[int] = [0, 1]
const PATH: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(4, 1),
	Vector2i(4, 2), Vector2i(4, 3), Vector2i(3, 3), Vector2i(2, 3), Vector2i(1, 3), Vector2i(0, 3),
]

# The page's pill fills (index.html 45-48, 201-204): five stops, two sheens,
# the idle glow.
const FILL_STOPS: Array = [
	["#ffb590", "#fb7d55", "#d9483a", "#a3262f", "#5e1022"],
	["#aaf6dc", "#4fd9ae", "#1f9f80", "#0d6b58", "#063f38"],
	["#ccd3ff", "#8f9bff", "#5b62e6", "#3b2fae", "#1e1466"],
	["#ffc6e4", "#ff7fc0", "#e0408f", "#a31c6b", "#5a0f45"],
]
const SHEENS: Array = [["#cda2ff", "#ffd96e"], ["#eaffc4", "#93daff"], ["#f3baff", "#93eaff"], ["#a4f2ff", "#ffe28e"]]
const IDLE_GLOW: Array[Color] = [
	Color(0.769, 0.204, 0.157, 0.44), Color(0.063, 0.549, 0.408, 0.44),
	Color(0.259, 0.259, 0.839, 0.46), Color(0.769, 0.157, 0.486, 0.44),
]

var full: bool = true
var reduced: bool = false
var high_contrast: bool = false
var exact: bool = false
var stress: int = 0
var auto_demo: bool = true
var hold_ops: bool = false
var hold_refused: bool = false

var cell: float = 104.0

var _lights: Array[StageLight] = []
var _refused: StageLight = StageLight.new()
var _refused_still: float = 0.0
var _stress_light: StageLight = StageLight.new()
## The stress count that is drawn; it follows `stress` only in the dark.
var _stress_shown: int = 0
## The gates of the three families of lights (see TIMING), 0..1.
var _shader_gate: float = 0.0
var _glow_gate: float = 0.0
var _texture_gate: float = 0.0
var _gates_set: bool = false
var _observer_glow: float = 0.0
var _breath_time: float = 0.0
var _pulse_time: float = -1.0
var _progress: Array[float] = [-1.0, -1.0]
var _delivered: int = 0
var _observer_fill: float = 0.0
var _auto_wait: float = 1.0
var _warm_frames: int = 0
var _sent: Dictionary = {}
var _sent_lit: PackedFloat32Array = PackedFloat32Array()
var _pieces_seen: PackedFloat32Array = PackedFloat32Array()
var _moving_seen: PackedFloat32Array = PackedFloat32Array()
var _glow_was_live: bool = true

var _aura_materials: Array[ShaderMaterial] = []
var _pill_materials: Array[ShaderMaterial] = []
var _aura_quads: Array[ColorRect] = []
var _stress_quads: Array[ColorRect] = []
var _pills: Array[ColorRect] = []
var _aura_layer: Control = null
var _glow_layer: Layer = null
var _piece_layer: Layer = null
var _moving_layer: Layer = null


## A child that draws through a callable of its owner.
class Layer extends Control:
	var painter: Callable = Callable()

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)


## The shared pill material of an operator kind (also for the HUD tray).
static func make_pill_material(kind: int) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = PILL_SHADER
	var stops: PackedVector4Array = PackedVector4Array()
	for hex: String in FILL_STOPS[kind]:
		stops.append(_v4(Color(hex)))
	material.set_shader_parameter(&"u_stops", stops)
	material.set_shader_parameter(&"u_sheen_a", _v4(Color(SHEENS[kind][0] as String)))
	material.set_shader_parameter(&"u_sheen_b", _v4(Color(SHEENS[kind][1] as String)))
	material.set_shader_parameter(&"u_idle", _v4(IDLE_GLOW[kind]))
	material.set_shader_parameter(&"u_flat", _v4(Widgets.OP_RGB[kind]))
	material.set_shader_parameter(&"u_pad", PILL_PAD)
	material.set_shader_parameter(&"u_hc", 0.0)
	return material


## A pill of `half` size in layout points (a ColorRect with `material`),
## centred on `center` in its parent. The shader gets the size per pill
## (`half_size`); `set_instance_shader_parameter(&"lit", level)` lights it.
static func make_pill(material: ShaderMaterial, center: Vector2, half: Vector2) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = Color(0, 0, 0, 0)
	rect.material = material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_pill(rect, center, half)
	return rect


static func place_pill(rect: ColorRect, center: Vector2, half: Vector2) -> void:
	var pad: Vector2 = Vector2(PILL_PAD, PILL_PAD)
	rect.position = center - half - pad
	rect.size = (half + pad) * 2.0
	rect.set_instance_shader_parameter(&"half_size", half)


## The drawn sign of an operator: plus, minus, three spokes, slash (as the
## game draws them: lines, never a glyph).
static func draw_symbol(canvas: CanvasItem, kind: int, center: Vector2, arm: float, width: float, color: Color) -> void:
	var lines: Array[PackedVector2Array] = []
	match kind:
		GameTypes.OpType.ADDER:
			lines.append(PackedVector2Array([Vector2(-arm, 0), Vector2(arm, 0)]))
			lines.append(PackedVector2Array([Vector2(0, -arm), Vector2(0, arm)]))
		GameTypes.OpType.SUBTRACTOR:
			lines.append(PackedVector2Array([Vector2(-arm, 0), Vector2(arm, 0)]))
		GameTypes.OpType.MULTIPLIER:
			for i: int in 3:
				var dir: Vector2 = Vector2.from_angle(PI / 2.0 + float(i) * PI / 3.0) * arm
				lines.append(PackedVector2Array([-dir, dir]))
		_:
			lines.append(PackedVector2Array([Vector2(-0.6 * arm, arm), Vector2(0.6 * arm, -arm)]))
	for pass_index: int in 2:
		for line: PackedVector2Array in lines:
			if pass_index == 0:
				canvas.draw_line(center + line[0] + Vector2(0, 1), center + line[1] + Vector2(0, 1), Color(0, 0, 0, 0.45 * color.a), width + 2.0, true)
			else:
				canvas.draw_line(center + line[0], center + line[1], color, width, true)


static func _v4(color: Color) -> Vector4:
	return Vector4(color.r, color.g, color.b, color.a)


static func page_ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for kind: int in OP_CELLS.size():
		_lights.append(StageLight.new())
		_pill_materials.append(make_pill_material(kind))
		_sent_lit.append(-1.0)
	_aura_layer = Control.new()
	_aura_layer.name = "Auras"
	_aura_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aura_layer)
	_glow_layer = Layer.new()
	_glow_layer.name = "Glow"
	_glow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_layer.material = LightTextures.additive_material()
	_glow_layer.painter = _draw_glow
	add_child(_glow_layer)
	var pill_layer: Control = Control.new()
	pill_layer.name = "Pills"
	pill_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pill_layer)
	for kind: int in OP_CELLS.size():
		var pill: ColorRect = make_pill(_pill_materials[kind], Vector2.ZERO, Vector2.ONE)
		pill_layer.add_child(pill)
		_pills.append(pill)
	_piece_layer = Layer.new()
	_piece_layer.name = "Pieces"
	_piece_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_piece_layer.painter = _draw_pieces
	add_child(_piece_layer)
	_moving_layer = Layer.new()
	_moving_layer.name = "Moving"
	_moving_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moving_layer.painter = _draw_moving
	add_child(_moving_layer)
	# Made now, not in the first lit frame (about 16 000 pixels each).
	for kind: int in OP_CELLS.size():
		LightTextures.aura(kind)
	LightTextures.halo()
	set_cell(cell)


## Loads the four aura shaders and makes their quads, once, the first time
## an aura shader is to be shown. The warm frames then draw each quad dark so
## that its program is compiled before its light rises.
func _ensure_auras() -> void:
	if not _aura_materials.is_empty():
		return
	for kind: int in OP_CELLS.size():
		var aura: ShaderMaterial = ShaderMaterial.new()
		aura.shader = load(AURA_SHADER_PATHS[kind]) as Shader
		_aura_materials.append(aura)
		_aura_quads.append(_make_aura_quad(kind))
	_warm_frames = 6
	_place_auras()
	_place_stress()


func auras_loaded() -> bool:
	return not _aura_materials.is_empty()


func _make_aura_quad(kind: int) -> ColorRect:
	var quad: ColorRect = ColorRect.new()
	# A shader that fails to compile draws this colour: nothing.
	quad.color = Color(0, 0, 0, 0)
	quad.material = _aura_materials[kind]
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura_layer.add_child(quad)
	return quad


## Sets the cell size (made even, so cell centres are whole pixels: a quad
## at a half pixel is moved by the engine's pixel snapping, and the auras'
## thin lines would then sit beside the pill instead of on it).
func set_cell(value: float) -> void:
	cell = maxf(floorf(value * 0.5) * 2.0, 8.0)
	custom_minimum_size = Vector2(cell * float(COLS), cell * float(ROWS))
	size = custom_minimum_size
	for kind: int in OP_CELLS.size():
		place_pill(_pills[kind], cell_center(OP_CELLS[kind]), pill_half())
	_place_auras()
	_place_stress()
	_redraw_all()


func _place_auras() -> void:
	var ratio: float = pill_half().x / pill_half().y
	for material: ShaderMaterial in _aura_materials:
		Widgets.send(_sent, material, &"u_a", ratio)
		Widgets.send(_sent, material, &"u_half", _aura_half_px() / pill_half().y)
	for kind: int in _aura_quads.size():
		_place_aura(_aura_quads[kind], cell_center(OP_CELLS[kind]))


func _redraw_all() -> void:
	queue_redraw()
	_pieces_seen = PackedFloat32Array()
	_moving_seen = PackedFloat32Array()
	_glow_was_live = true


func cell_center(at: Vector2i) -> Vector2:
	return (Vector2(at) + Vector2(0.5, 0.5)) * cell


## Half the pill, in whole pixels (the page's 1 : 1.6, rounded).
func pill_half() -> Vector2:
	var half_height: float = roundf(cell * PILL_HEIGHT * 0.5)
	return Vector2(roundf(half_height * PILL_RATIO), half_height)


## Half the aura quad, in whole pixels.
func _aura_half_px() -> Vector2:
	return (AURA_HALF * pill_half().y).ceil()


func floor_y() -> float:
	return cell * float(ROWS) + cell * 0.06


func operator_count() -> int:
	return OP_CELLS.size()


## Centre and half size of an operator's pill, in this control's coordinates.
func stage_pill(kind: int) -> Rect2:
	return Rect2(cell_center(OP_CELLS[kind]), pill_half())


## The eased light of an operator as the stage shader takes it (tint wash,
## reflection, the single pass's aura), through the shader gate.
func stage_act(kind: int) -> float:
	return page_ease(_lights[kind].level) * _shader_gate


## The gate of the aura shaders and of the stage's operator lights, 0..1.
func shader_gate() -> float:
	return _shader_gate


## The reflection weight (index.html 1322): 1 for the lowest row, else 0.3.
func stage_reflection_weight(kind: int) -> float:
	return 1.0 if OP_CELLS[kind].y == ROWS - 1 else 0.3


## Scales the page's constant full-screen tint so that several lit operators
## tint the screen no more than one does.
func wash() -> float:
	var total: float = 0.0
	for kind: int in OP_CELLS.size():
		total += stage_act(kind)
	return 1.0 / maxf(1.0, total)


func aura_shown() -> bool:
	return full and not reduced and not high_contrast


func glow_shown() -> bool:
	return not reduced and not high_contrast


func light_level(kind: int) -> float:
	return _lights[kind].level


## The colour of an operator's drawn sign: the page's #cfd4d8 to white as it
## lights; in high contrast white on the dark pill and black on the lit one.
func sign_color(kind: int) -> Color:
	var lit: float = _lights[kind].level
	if high_contrast:
		return Color.BLACK if lit > 0.5 else Color.WHITE
	return Color("#cfd4d8").lerp(Color.WHITE, lit)


func refused_level() -> float:
	return maxf(_refused.level, 1.0 if _refused_still > 0.0 else 0.0)


func _any_light() -> bool:
	if _stress_light.level > 0.0:
		return true
	for light: StageLight in _lights:
		if light.level > 0.0:
			return true
	return false


## A gate's next value: towards 1 over the rise time or towards 0 over the
## fall time; at once only while its family has nothing lit.
func _ease_gate(value: float, open: bool, delta: float, lit: bool) -> float:
	var target: float = 1.0 if open else 0.0
	if not lit or not _gates_set:
		return target
	return move_toward(value, target, delta / (StageLight.RISE_SECONDS if open else StageLight.FALL_SECONDS))


## How many aura quads are lit by their shader right now.
func lit_shader_auras() -> int:
	var count: int = 0
	for quad: ColorRect in _aura_quads:
		if quad.visible:
			count += 1
	for quad: ColorRect in _stress_quads:
		if quad.visible:
			count += 1
	return count


func pulse() -> void:
	if _pulse_time >= 0.0:
		return
	_pulse_time = 0.0
	_progress = [-1.0, -1.0]
	if _delivered >= REQUIRED:
		_delivered = 0


func refuse() -> void:
	if reduced:
		_refused_still = REFUSED_STILL_SECONDS
	else:
		_refused.hit()


func light_all() -> void:
	for light: StageLight in _lights:
		light.hit()


## Call after changing a mode. Nothing is cut here: the gates move in step().
func modes_changed() -> void:
	if reduced:
		# a rising edge stops and falls; its glow goes with the glow gate
		_refused.fade_out()
	elif _refused_still > 0.0:
		# the still edge of reduced motion leaves as a light does
		_refused.level = 1.0
		_refused.fade_out()
		_refused_still = 0.0
	for material: ShaderMaterial in _pill_materials:
		Widgets.send(_sent, material, &"u_hc", 1.0 if high_contrast else 0.0)
	_redraw_all()


## The shared values of this frame's shaders: seconds, the grain step
## (floor(t * 14) % 251, 0 when still) and the window's height in pixels.
func set_shader_frame(time_sec: float, grain: float, window_height: float) -> void:
	if _shader_gate <= 0.0 and _warm_frames <= 0:
		return
	var tint_scale: float = wash()
	for material: ShaderMaterial in _aura_materials:
		Widgets.send(_sent, material, &"u_time", time_sec)
		Widgets.send(_sent, material, &"u_grain", grain)
		Widgets.send(_sent, material, &"u_res_y", window_height)
		Widgets.send(_sent, material, &"u_wash", tint_scale)


func step(delta: float) -> void:
	if hold_ops:
		light_all()
	if hold_refused:
		refuse()
	for light: StageLight in _lights:
		light.step(delta)
	_refused.step(delta)
	_refused_still = maxf(_refused_still - delta, 0.0)
	if stress != _stress_shown:
		if _stress_light.level <= 0.0:
			_stress_shown = stress
			_place_stress()
		else:
			_stress_light.fade_out()
	if _stress_shown > 0 and stress == _stress_shown:
		_stress_light.hit()
	_stress_light.step(delta)
	if aura_shown():
		_ensure_auras()
	var lit: bool = _any_light()
	_shader_gate = _ease_gate(_shader_gate, aura_shown(), delta, lit)
	# the Emitter's halo is always lit, so the glow gate never snaps
	_glow_gate = _ease_gate(_glow_gate, glow_shown(), delta, true)
	_texture_gate = _ease_gate(_texture_gate, glow_shown() and not full, delta, lit)
	_gates_set = true
	if not reduced:
		_breath_time += delta
	_step_pulse(delta)
	var target: float = StageLight.observer_fill(_delivered, REQUIRED)
	if reduced:
		_observer_fill = target
	else:
		_observer_fill = move_toward(_observer_fill, target, delta / StageLight.RISE_SECONDS)
	# the halo of a full Observer: its own level, 0.5 s up and 0.8 s down
	var glow_on: bool = _delivered >= REQUIRED
	_observer_glow = move_toward(_observer_glow, 1.0 if glow_on else 0.0,
		delta / (StageLight.RISE_SECONDS if glow_on else StageLight.FALL_SECONDS))
	_update_quads()
	_queue_changed_layers()
	if _warm_frames > 0:
		_warm_frames -= 1


## Asks a layer to draw again only when what it shows changed.
func _queue_changed_layers() -> void:
	var glow_live: bool = _glow_gate > 0.0 or _texture_gate > 0.0
	if glow_live or _glow_was_live:
		_glow_layer.queue_redraw()
	_glow_was_live = glow_live
	var pieces: PackedFloat32Array = PackedFloat32Array([_observer_fill])
	for light: StageLight in _lights:
		pieces.append(light.level)
	if pieces != _pieces_seen:
		_pieces_seen = pieces
		_piece_layer.queue_redraw()
	var moving: PackedFloat32Array = PackedFloat32Array([refused_level(), _glow_gate])
	for i: int in TRAVELLERS.size():
		var alpha: float = _traveller_alpha(i)
		moving.append(alpha)
		if alpha > 0.0:
			var at: Vector2 = _traveller_point(i)
			moving.append(at.x)
			moving.append(at.y)
	if moving != _moving_seen:
		_moving_seen = moving
		_moving_layer.queue_redraw()


func _step_pulse(delta: float) -> void:
	if _pulse_time < 0.0:
		if auto_demo:
			_auto_wait -= delta
			if _auto_wait <= 0.0:
				pulse()
		return
	_pulse_time += delta
	var last: float = float(PATH.size() - 1)
	var all_done: bool = true
	for i: int in TRAVELLERS.size():
		var before: float = _progress[i]
		var now: float = (_pulse_time - float(i) * PARTICLE_GAP_SECONDS) / STEP_SECONDS
		_progress[i] = now
		if now < last:
			all_done = false
		for kind: int in OP_CELLS.size():
			var at: float = float(PATH.find(OP_CELLS[kind]))
			if before < at and now >= at:
				_lights[kind].hit()
		if before < last and now >= last:
			_delivered = mini(_delivered + 1, REQUIRED)
	if all_done:
		_pulse_time = -1.0
		_auto_wait = AUTO_PAUSE_SECONDS


func _place_aura(quad: ColorRect, center: Vector2) -> void:
	var half: Vector2 = _aura_half_px()
	quad.position = center - half
	quad.size = half * 2.0
	quad.set_instance_shader_parameter(&"floor_dep", (floor_y() - center.y) / pill_half().y)


func _stress_point(index: int) -> Vector2:
	var across: int = maxi(1, ceili(sqrt(float(_stress_shown) * 1.25)))
	var down: int = maxi(1, ceili(float(_stress_shown) / float(across)))
	var column: int = index % across
	var line: int = index / across
	return Vector2((float(column) + 0.5) / float(across) * size.x, (float(line) + 0.5) / float(down) * size.y).round()


## Makes and places the quads of the shown stress count (only once the aura
## shaders are loaded; the Light level draws textures at the same points).
func _place_stress() -> void:
	if _aura_materials.is_empty():
		return
	while _stress_quads.size() < mini(_stress_shown, STRESS_MAX):
		var quad: ColorRect = _make_aura_quad(_stress_quads.size() % OP_CELLS.size())
		quad.visible = false
		_stress_quads.append(quad)
	for i: int in _stress_quads.size():
		if i < _stress_shown:
			_place_aura(_stress_quads[i], _stress_point(i))


## The stress auras are dimmer the more there are (the same cost per pixel).
func _stress_gain() -> float:
	return minf(1.0, 5.0 / float(maxi(_stress_shown, 1)))


func _update_quads() -> void:
	var gated: bool = _shader_gate > 0.0
	var warm: bool = _warm_frames > 0
	for kind: int in OP_CELLS.size():
		var level: float = _lights[kind].level
		var eased: float = page_ease(level)
		if kind < _aura_quads.size():
			var quad: ColorRect = _aura_quads[kind]
			quad.visible = (gated and level > 0.0 and not exact) or warm
			if quad.visible:
				quad.set_instance_shader_parameter(&"act", eased * _shader_gate)
		if _sent_lit[kind] != eased:
			_sent_lit[kind] = eased
			_pills[kind].set_instance_shader_parameter(&"lit", eased)
	var field: float = page_ease(_stress_light.level) * _stress_gain() * _shader_gate
	for i: int in _stress_quads.size():
		var quad: ColorRect = _stress_quads[i]
		quad.visible = gated and i < _stress_shown and _stress_light.level > 0.0
		if quad.visible:
			quad.set_instance_shader_parameter(&"act", field)


func _cell_rect(at: Vector2i) -> Rect2:
	var glass: Rect2 = GridCell.glass_rect(Vector2(cell, cell))
	glass.position += Vector2(at) * cell
	return glass


func _draw() -> void:
	for y: int in ROWS:
		for x: int in COLS:
			var at: Vector2i = Vector2i(x, y)
			var points: PackedVector2Array = GridCell.rounded_points(_cell_rect(at), cell * 0.16)
			if at == BARRIER_CELL:
				_draw_barrier(points, _cell_rect(at))
				continue
			if high_contrast:
				draw_colored_polygon(points, Color("#26262b"))
				draw_polyline(Widgets.closed(points), Color.WHITE, 2.0, true)
				continue
			# glass: white at 5 %, the page's 1 px inner edge and top light
			draw_colored_polygon(points, Color(1, 1, 1, 0.05))
			draw_polyline(Widgets.closed(points), Color(1, 1, 1, 0.07), 1.0, true)
			draw_polyline(points.slice(0, 14), Color(1, 1, 1, 0.12), 1.0, true)


func _draw_barrier(points: PackedVector2Array, rect: Rect2) -> void:
	var fill: Color = Color("#3a3a40") if high_contrast else Color(Widgets.INK, 0.1)
	var ink: Color = Color.WHITE if high_contrast else Color(Widgets.INK, 0.3)
	draw_colored_polygon(points, fill)
	for i: int in 2:
		var y: float = rect.position.y + rect.size.y * float(i + 1) / 3.0
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), ink, 2.0)
	for i: int in 3:
		var x: float = rect.position.x + rect.size.x * (0.33 if i != 1 else 0.66)
		var top: float = rect.position.y + rect.size.y * float(i) / 3.0
		draw_line(Vector2(x, top), Vector2(x, top + rect.size.y / 3.0), ink, 2.0)
	draw_polyline(Widgets.closed(points), Color.WHITE if high_contrast else Color(Widgets.INK, 0.4), 2.0, true)


## The cheap lights: additive textures (the game's own), one draw each.
func _draw_glow(canvas: CanvasItem) -> void:
	if _glow_gate > 0.0:
		var gate: float = _glow_gate
		var halo: Texture2D = LightTextures.halo()
		var emitter_color: Color = GameTypes.particle_color(TRAVELLERS[0])
		var emitter_alpha: float = 0.25 + 0.15 * StageLight.breath(_breath_time)
		_glow_quad(canvas, halo, cell_center(EMITTER_CELL), cell, Color(emitter_color, emitter_alpha * gate))
		_glow_quad(canvas, halo, cell_center(OBSERVER_CELL), cell, Color(Widgets.SOLUS, 0.5 * _observer_glow * gate))
		for entry: Array in RESTING:
			_glow_quad(canvas, halo, cell_center(entry[0] as Vector2i), cell * 0.7, Color(GameTypes.particle_color(entry[1] as int), 0.35 * gate))
		for i: int in TRAVELLERS.size():
			var alpha: float = _traveller_alpha(i)
			if alpha > 0.0:
				_glow_quad(canvas, halo, _traveller_point(i), cell * 0.7, Color(GameTypes.particle_color(TRAVELLERS[i]), 0.35 * alpha * gate))
		var refused: float = _refused.level
		if refused > 0.0:
			_glow_quad(canvas, halo, cell_center(BARRIER_CELL), cell * 1.9, Color(Widgets.REFUSED, 0.4 * refused * gate))
	if _texture_gate <= 0.0:
		return
	# The Light level: the game's aura textures instead of the shaders.
	for kind: int in OP_CELLS.size():
		var level: float = _lights[kind].level
		if level > 0.0:
			_glow_quad(canvas, LightTextures.aura(kind), cell_center(OP_CELLS[kind]), cell * 2.4, Color(Widgets.OP_RGB[kind], level * _texture_gate))
	var field: float = _stress_light.level * _stress_gain() * _texture_gate
	if field > 0.0:
		for i: int in mini(_stress_shown, STRESS_MAX):
			var kind: int = i % OP_CELLS.size()
			_glow_quad(canvas, LightTextures.aura(kind), _stress_point(i), cell * 2.4, Color(Widgets.OP_RGB[kind], field))


func _glow_quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, side: float, color: Color) -> void:
	if color.a <= 0.0:
		return
	canvas.draw_texture_rect(texture, Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), false, color)


func _traveller_alpha(index: int) -> float:
	var progress: float = _progress[index]
	var last: float = float(PATH.size() - 1)
	if _pulse_time < 0.0 or progress < 0.0 or progress >= last:
		return 0.0
	if reduced:
		return 1.0
	# Appears and goes over half a second each (STEP_SECONDS per cell).
	var ease_cells: float = StageLight.RISE_SECONDS / STEP_SECONDS
	return clampf(minf(progress, last - progress) / ease_cells, 0.0, 1.0)


func _traveller_point(index: int) -> Vector2:
	var progress: float = clampf(_progress[index], 0.0, float(PATH.size() - 1))
	if reduced:
		progress = floorf(progress)
	var from: int = mini(int(progress), PATH.size() - 2)
	return cell_center(PATH[from]).lerp(cell_center(PATH[from + 1]), progress - float(from))


func _draw_pieces(canvas: CanvasItem) -> void:
	var tag_font: Font = Widgets.spaced_font(true, 500, 12, 0.1)
	var tag_color: Color = Widgets.dim(high_contrast)
	# Emitter: an orb in its particle's colour, the particle inside
	var emitter: Vector2 = cell_center(EMITTER_CELL)
	var emitter_color: Color = GameTypes.particle_color(TRAVELLERS[0])
	canvas.draw_circle(emitter, cell * 0.3, Color(emitter_color, 0.3 if high_contrast else 0.22))
	canvas.draw_arc(emitter, cell * 0.3, 0.0, TAU, 48, Color(emitter_color, 1.0 if high_contrast else 0.7), maxf(1.5, cell * 0.03), true)
	_draw_particle(canvas, emitter, cell * 0.11, TRAVELLERS[0], 1.0)
	canvas.draw_string(tag_font, _cell_rect(EMITTER_CELL).position + Vector2(6, 16), Names.emitter_tag(0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, tag_color)
	# Observer: a ring that fills clockwise from the top
	var observer: Vector2 = cell_center(OBSERVER_CELL)
	var track: Color = Color.WHITE if high_contrast else Color(Widgets.SOLUS, 0.22)
	canvas.draw_arc(observer, cell * 0.34, 0.0, TAU, 64, track, maxf(2.0, cell * 0.05), true)
	canvas.draw_arc(observer, cell * 0.22, 0.0, TAU, 48, Color(emitter_color, 0.55), maxf(1.5, cell * 0.025), true)
	if _observer_fill > 0.0:
		var fill_color: Color = Color("#ffe14d") if high_contrast else Widgets.SOLUS
		canvas.draw_arc(observer, cell * 0.34, -PI * 0.5, -PI * 0.5 + TAU * _observer_fill, 64, fill_color, maxf(3.0, cell * 0.08), true)
	canvas.draw_string(tag_font, _cell_rect(OBSERVER_CELL).position + Vector2(6, 16), Names.observer_tag(0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, tag_color)
	# the operators' signs, over their pills
	for kind: int in OP_CELLS.size():
		draw_symbol(canvas, kind, cell_center(OP_CELLS[kind]), cell * 0.12, maxf(2.0, cell * 0.03), sign_color(kind))
	for entry: Array in RESTING:
		_draw_particle(canvas, cell_center(entry[0] as Vector2i), cell * 0.13, entry[1] as int, 1.0)


## What moves: the travelling particles and the refused edge, over the pieces.
func _draw_moving(canvas: CanvasItem) -> void:
	for i: int in TRAVELLERS.size():
		var alpha: float = _traveller_alpha(i)
		if alpha > 0.0:
			_draw_particle(canvas, _traveller_point(i), cell * 0.13, TRAVELLERS[i], alpha)
	_draw_refused(canvas)


func _draw_particle(canvas: CanvasItem, center: Vector2, radius: float, type: int, alpha: float) -> void:
	var color: Color = GameTypes.particle_color(type)
	var points: PackedVector2Array = Particle.shape_points(GameTypes.particle_shape(type), radius, center)
	canvas.draw_colored_polygon(points, Color(color, alpha))
	var edge: Color = Color.WHITE if high_contrast else color.lightened(0.45)
	canvas.draw_polyline(Widgets.closed(points), Color(edge, alpha), 2.0 if high_contrast else 1.5, true)
	if not high_contrast:
		canvas.draw_circle(center, radius * 0.3, Color(Widgets.SOLUS, 0.9 * alpha))


## The refused-move signal: a red edge on the cell's own rounded square. A
## shape on the cell, never a dot, so it cannot be read as the red Amplitude
## particle. Its level is a StageLight (0.5 s up, 0.8 s down); its soft glow
## is in _draw_glow() and its soft edge lines go with the glow gate. Reduced
## motion: a still edge, no glow. High contrast: a wider edge with a white
## line inside it, no glow.
func _draw_refused(canvas: CanvasItem) -> void:
	var level: float = refused_level()
	if level <= 0.0:
		return
	var rect: Rect2 = _cell_rect(BARRIER_CELL)
	var radius: float = cell * 0.16
	var width: float = maxf(3.0, cell * 0.04)
	if high_contrast:
		canvas.draw_polyline(Widgets.closed(GridCell.rounded_points(rect, radius)), Color(Widgets.REFUSED, level), width + 2.0, true)
		canvas.draw_polyline(Widgets.closed(GridCell.rounded_points(rect.grow(-width - 1.0), radius - width)), Color(1, 1, 1, level), 2.0, true)
		return
	if _glow_gate > 0.0:
		# a soft edge: wider, fainter lines inside and outside the main one
		for i: int in 4:
			var grow: float = float(i + 1) * width * 0.6
			var fade: float = 0.22 * (1.0 - float(i) / 4.0) * level * _glow_gate
			canvas.draw_polyline(Widgets.closed(GridCell.rounded_points(rect.grow(grow), radius + grow)), Color(Widgets.REFUSED, fade), width * 0.7, true)
			canvas.draw_polyline(Widgets.closed(GridCell.rounded_points(rect.grow(-grow), maxf(radius - grow, 1.0))), Color(Widgets.REFUSED, fade), width * 0.7, true)
	canvas.draw_polyline(Widgets.closed(GridCell.rounded_points(rect, radius)), Color(Widgets.REFUSED, level), width, true)
