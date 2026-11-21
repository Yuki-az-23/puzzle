extends Control
## SampleBoard: the look showcase's small board (5 x 4 glass cells) in the
## landing page's language. No player texts. Nothing in the game uses it.
##
## On it: the four operators as glass pills (glass_pill.gdshader, the page's
## CSS pill), each with its own landing aura (aura_kin / tide / echo / prism
## .gdshader on an additive quad behind the pill), an Emitter, an Observer and
## a Barrier. `pulse()` plays ONE pulse of a real miniature level through the
## game's GameSession (ShowcaseWave, showcase_wave.gd): the particles move
## cell to cell as its event log says and merge, refine, split, change type
## and are copied exactly as the rules made them. Each operator's light is
## driven by the known arrival times so that it PEAKS when the particle
## arrives (it starts rising 0.5 s before), and each operation sends a
## forward wave of light in the operator's colour along the way its particles
## leave, to the edge of the board (wave.gdshader on one board-sized additive
## rect; at the Light level a texture-free soft band drawn with vertex
## colours). The wave's timing and safety rules are ShowcaseWave's.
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
##     nothing lit; a live forward wave counts as lit (`_any_light()`), and
##     while the graphics level changes the wave shader (falling with the
##     shader gate) and the Light level's bands (rising with the texture
##     gate) are both drawn, so no front is cut or shown in one frame.
##   - The stress count changes only in the dark: a new count first lets the
##     stress light fall to 0 (the old count, strength and places are drawn
##     meanwhile), then the new one rises (`_stress_shown`).
## Pieces that are not lights (a particle, the Observer's ring, the still
## refused edge of reduced motion: a 3 px line on one cell) may appear at once.
##
## THE PILL follows the page's CSS, not the aura's curve: a pill is "on" while
## its light rises (the page's `.pill.on`), and its parts move as the page's
## transitions do (index.html 220-229): the fill's opacity over 0.85 s
## (`ease`), the pill's scale to 1.02 over 0.8 s (cubic-bezier(.2,.7,.2,1);
## none under reduced motion, as the page's reduced-motion rule drops the
## transform's transition and this scene keeps the pill still), the sign's
## colour #cfd4d8 -> white over 0.8 s (`ease`). A transition turned back
## midway takes the share of its time that it has to undo (CSS's reversing
## rule). `fill_level(kind)`, `pill_scale(kind)` and `sign_color(kind)` give
## them to the HUD's tray.
##
## The owner sets the modes, then calls `step(delta)` every frame and
## `set_shader_frame()` with the shared shader values:
##   full           the aura shaders; false = the Light level: the game's
##                  cheap aura textures (LightTextures) instead. The aura
##                  shaders are loaded, and their quads made, the first time
##                  they are shown: at the Light level they are never loaded
##   reduced        no aura, no wave, no halo, no breath, particles step cell
##                  to cell (and still change as the rules say); the pills'
##                  lights still ease; the refused edge is a still edge for
##                  REFUSED_STILL_SECONDS
##   high_contrast  no glow of any kind (no aura, no wave), opaque cells,
##                  white edges
##   exact          the stage shader draws the operators' auras itself (the
##                  page's single pass); their quads are then hidden
##   stress         extra auras lit over the board (0, 4, 12, 24, 48); they
##                  are dimmed as they multiply so the board never whites out,
##                  which does not change their cost
## A layer is drawn again only when something it shows changed, and a shader
## value is sent only when it changed (Widgets.send()).
## `pulse()` fires the sample pulse, `refuse()` the refused-move signal on the
## Barrier's cell. `hold_ops` / `hold_refused` keep those lights at full (for
## a screenshot); `pulse_hold` >= 0 stops the pulse's clock at that many
## seconds (a screenshot mid-wave); `wave_stress` fills all WAVE_SLOTS fronts
## and holds them (to measure the wave shader's cost). `operator_count()`, `stage_pill(kind)`, `stage_act(kind)`,
## `floor_y()`, `wash()` and `shader_gate()` are what the stage shader needs,
## in this control's own coordinates. `set_calm()` takes the page's calm
## backings (ellipses round text where an aura dims) for the aura quads.
## `lit_shader_auras()` counts the aura shaders at work: quads, or in the
## single pass the operators the stage shader lights (`stage_auras()`).
##
## Colours are the page's (Widgets.OP_RGB, the CSS fills); particle colours
## and shapes are the game's (GameTypes). High contrast and reduced motion
## are this node's own flags: the player's settings are never read.

const StageLight := preload("res://src/ui/stage_light.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const Particle := preload("res://src/particles/particle.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const Widgets := preload("res://screens/look_showcase/look_widgets.gd")
const ShowcaseWave := preload("res://screens/look_showcase/showcase_wave.gd")
const WAVE_SHADER_PATH: String = "res://screens/look_showcase/wave.gdshader"
## Linear light of one front's peak in the wave shader, and of the Light
## level's band (drawn with normal additive blending, no tone curve).
const WAVE_GAIN: float = 0.2
const BAND_GAIN: float = 0.22
## Samples along a Light-level band.
const BAND_STEPS: int = 16
## Vertices across a band, in half widths (the Gaussian's -2 .. 2).
const BAND_ACROSS: PackedFloat32Array = [-2.0, -1.0, 0.0, 1.0, 2.0]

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
## Seconds a particle takes per cell (the game's replay step).
const STEP_SECONDS: float = ShowcaseWave.STEP_SECONDS
const AUTO_PAUSE_SECONDS: float = 3.0
const REFUSED_STILL_SECONDS: float = 1.3
const REQUIRED: int = ShowcaseWave.REQUIRED
const STRESS_MAX: int = 48

## Operator cells by kind: Kin, Tide, Echo, Prism (GameTypes.OpType order),
## and the other pieces: the sample level's own (ShowcaseWave).
const OP_CELLS: Array[Vector2i] = ShowcaseWave.OP_CELLS
const EMITTER_CELL: Vector2i = ShowcaseWave.EMITTER_CELL
const OBSERVER_CELL: Vector2i = ShowcaseWave.OBSERVER_CELL
const BARRIER_CELL: Vector2i = ShowcaseWave.BARRIER_CELL
const EMITTER_TYPE: int = ShowcaseWave.EMITTER_TYPE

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

## A CSS transition of one value (0..1) with a cubic-bezier timing function.
class CssTransition extends RefCounted:
	var value: float = 0.0
	var seconds: float = 0.8
	var x1: float = 0.25
	var y1: float = 0.1
	var x2: float = 0.25
	var y2: float = 1.0
	var _from: float = 0.0
	var _to: float = 0.0
	var _elapsed: float = 0.0
	var _duration: float = 0.0

	func _init(full_seconds: float, a: float, b: float, c: float, d: float) -> void:
		seconds = full_seconds
		x1 = a
		y1 = b
		x2 = c
		y2 = d

	## Starts a transition to `target` from where the value is now; it takes
	## the share of the full time that the distance is (CSS's rule for a
	## transition turned back midway; from rest it is the full time).
	func set_target(target: float) -> void:
		if is_equal_approx(target, _to):
			return
		_from = value
		_to = target
		_elapsed = 0.0
		_duration = seconds * absf(_to - _from)

	func snap(target: float) -> void:
		value = target
		_from = target
		_to = target
		_duration = 0.0

	func step(delta: float) -> void:
		if _duration <= 0.0 or value == _to:
			value = _to
			return
		_elapsed = minf(_elapsed + delta, _duration)
		value = lerpf(_from, _to, bezier(_elapsed / _duration))

	## y at x of the cubic-bezier (0,0) (x1,y1) (x2,y2) (1,1), as CSS solves it.
	func bezier(x: float) -> float:
		if x <= 0.0:
			return 0.0
		if x >= 1.0:
			return 1.0
		var t: float = x
		for i: int in 8:
			var bx: float = _curve(t, x1, x2) - x
			var slope: float = _slope(t, x1, x2)
			if absf(bx) < 0.00001 or absf(slope) < 0.000001:
				break
			t = clampf(t - bx / slope, 0.0, 1.0)
		return _curve(t, y1, y2)

	static func _curve(t: float, a: float, b: float) -> float:
		var u: float = 1.0 - t
		return 3.0 * u * u * t * a + 3.0 * u * t * t * b + t * t * t

	static func _slope(t: float, a: float, b: float) -> float:
		var u: float = 1.0 - t
		return 3.0 * u * u * a + 6.0 * u * t * (b - a) + 3.0 * t * t * (1.0 - b)


var full: bool = true
var reduced: bool = false
var high_contrast: bool = false
var exact: bool = false
var stress: int = 0
var auto_demo: bool = true
var hold_ops: bool = false
var hold_refused: bool = false
var pulse_hold: float = -1.0
var wave_stress: bool = false

var cell: float = 104.0

## The sample pulse, resolved once by the game's rules.
var _plan: ShowcaseWave = ShowcaseWave.build()
## This frame's particles (ShowcaseWave.fill_pieces()) and fronts, filled in
## place: a frame makes no new array or dictionary for them.
var _shown: Array[Dictionary] = []
var _fronts: Array[Dictionary] = []
var _stress_wave_fronts: Array[Dictionary] = []
var _band_indices: PackedInt32Array = PackedInt32Array()
## Per front slot: its reach in cells (to skip far fronts), and the Light
## level's band vertices and colours, written in place each frame (a packed
## array is shared by reference, so the local names in _draw_bands() write
## these very buffers).
var _band_reach: Array[Rect2] = []
var _band_points: Array[PackedVector2Array] = []
var _band_tints: Array[PackedColorArray] = []
var _delivered_base: int = 0
var _wave_material: ShaderMaterial = null
var _wave_rect: ColorRect = null
## The wave shader's slots, written in place (a packed array is shared by
## reference, so this makes no new array) and sent again each frame.
var _wave_a: PackedVector4Array = PackedVector4Array()
var _wave_b: PackedVector4Array = PackedVector4Array()
var _wave_time: float = 0.0

var _lights: Array[StageLight] = []
## Per operator: the light's level last frame (to see it rise) and the pill's
## three CSS transitions (see THE PILL).
var _was_level: PackedFloat32Array = PackedFloat32Array()
var _fills: Array[CssTransition] = []
var _scales: Array[CssTransition] = []
var _signs: Array[CssTransition] = []
## The last `act` sent to each aura quad, then each stress quad (-1: none).
var _quad_act: PackedFloat32Array = PackedFloat32Array()
var _stress_act: PackedFloat32Array = PackedFloat32Array()
## This frame's values of what two layers show, filled in place.
var _pieces_now: PackedFloat32Array = PackedFloat32Array()
var _moving_now: PackedFloat32Array = PackedFloat32Array()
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
	rect.pivot_offset = rect.size * 0.5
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
		_was_level.append(0.0)
		# index.html 220: opacity .85s ease; 219: transform .8s
		# cubic-bezier(.2,.7,.2,1); 226: color .8s ease
		_fills.append(CssTransition.new(0.85, 0.25, 0.1, 0.25, 1.0))
		_scales.append(CssTransition.new(0.8, 0.2, 0.7, 0.2, 1.0))
		_signs.append(CssTransition.new(0.8, 0.25, 0.1, 0.25, 1.0))
	_pieces_now.resize(1 + 2 * OP_CELLS.size())
	if not _plan.is_ok():
		push_error("SampleBoard: the sample level did not play: %s" % ", ".join(_plan.problems))
	_wave_a.resize(ShowcaseWave.WAVE_SLOTS)
	_wave_b.resize(ShowcaseWave.WAVE_SLOTS)
	_band_reach.resize(ShowcaseWave.WAVE_SLOTS)
	for i: int in ShowcaseWave.WAVE_SLOTS:
		var points: PackedVector2Array = PackedVector2Array()
		points.resize((BAND_STEPS + 1) * BAND_ACROSS.size())
		_band_points.append(points)
		var tints: PackedColorArray = PackedColorArray()
		tints.resize(points.size())
		_band_tints.append(tints)
	_aura_layer = Control.new()
	_aura_layer.name = "Auras"
	_aura_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aura_layer)
	_wave_rect = ColorRect.new()
	_wave_rect.name = "Waves"
	# a shader that fails to compile draws this colour: nothing
	_wave_rect.color = Color(0, 0, 0, 0)
	_wave_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_rect.visible = false
	add_child(_wave_rect)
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
		_quad_act.append(-1.0)
	_wave_material = ShaderMaterial.new()
	_wave_material.shader = load(WAVE_SHADER_PATH) as Shader
	_wave_material.set_shader_parameter(&"u_cells", Vector2(ShowcaseWave.COLS, ShowcaseWave.ROWS))
	_wave_material.set_shader_parameter(&"u_shape", Vector4(ShowcaseWave.WAVE_SPEED, ShowcaseWave.WAVE_RISE, ShowcaseWave.WAVE_FALL, ShowcaseWave.WAVE_HALF))
	_wave_material.set_shader_parameter(&"u_shape2", Vector4(ShowcaseWave.WAVE_WIDEN, ShowcaseWave.WAVE_FADE, ShowcaseWave.WAVE_BACK, 0.0))
	_wave_material.set_shader_parameter(&"u_cap", Vector2(ShowcaseWave.OVERLAP_KNEE, ShowcaseWave.OVERLAP_CAP))
	var colors: PackedVector4Array = PackedVector4Array()
	for color: Color in ShowcaseWave.WAVE_COLORS:
		colors.append(_v4(color))
	colors.append(_v4(ShowcaseWave.WAVE_PRISM_B))
	_wave_material.set_shader_parameter(&"u_colors", colors)
	_wave_material.set_shader_parameter(&"u_gain", WAVE_GAIN)
	_wave_rect.material = _wave_material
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
	_wave_rect.position = Vector2.ZERO
	_wave_rect.size = size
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
	_pieces_seen.clear()
	_moving_seen.clear()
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


## The pill's fill opacity (its CSS transition, see THE PILL).
func fill_level(kind: int) -> float:
	return _fills[kind].value


## The pill's scale, 1 .. 1.02 (its CSS transition; 1 under reduced motion).
func pill_scale(kind: int) -> float:
	return 1.0 + 0.02 * _scales[kind].value


## The colour of an operator's drawn sign: the page's #cfd4d8 to white as it
## lights (its own 0.8 s transition); in high contrast white on the dark pill
## and black on the lit one.
func sign_color(kind: int) -> Color:
	if high_contrast:
		return Color.BLACK if _fills[kind].value > 0.5 else Color.WHITE
	return Color("#cfd4d8").lerp(Color.WHITE, _signs[kind].value)


func refused_level() -> float:
	return maxf(_refused.level, 1.0 if _refused_still > 0.0 else 0.0)


## Whether any light of the board is lit: an operator, the stress field, or
## a live forward wave (a front outlives its operator's light: Prism's lives
## until 4.15 s, its light ends at 3.40 s and Echo's starts at 3.50 s).
func _any_light() -> bool:
	if _stress_light.level > 0.0 or wave_stress:
		return true
	if _pulse_time >= 0.0 and _plan.any_front_alive(_pulse_time):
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


## How many aura shaders are at work right now: the visible quads, and in the
## single pass (`exact`, where the operators' quads are hidden) the operators
## that the stage shader lights over the whole window.
func lit_shader_auras() -> int:
	var count: int = stage_auras()
	for quad: ColorRect in _aura_quads:
		if quad.visible:
			count += 1
	for quad: ColorRect in _stress_quads:
		if quad.visible:
			count += 1
	return count


## The operators whose aura the stage shader itself computes (single pass).
func stage_auras() -> int:
	if not exact:
		return 0
	var count: int = 0
	for kind: int in OP_CELLS.size():
		if stage_act(kind) > 0.002:
			count += 1
	return count


## The page's calm backings, for the aura quads: up to two ellipses (centre
## and half size in window pixels, y up; z <= 1 = none).
func set_calm(calm: PackedVector4Array) -> void:
	for material: ShaderMaterial in _aura_materials:
		Widgets.send(_sent, material, &"u_calm", calm)


func pulse() -> void:
	if _pulse_time >= 0.0:
		return
	_pulse_time = 0.0
	if _delivered >= REQUIRED:
		_delivered = 0
	_delivered_base = _delivered


## Density the Observer holds (the plan's collects so far).
func delivered() -> int:
	return _delivered


## Seconds into the running pulse (-1 when none runs).
func pulse_time() -> float:
	return _pulse_time


## The fronts lit this frame (0 under reduced motion and in high contrast,
## once the gates have closed).
func lit_fronts() -> int:
	return _fronts.size() if wave_gate() > 0.0 else 0


## The gate of the waves: the higher of the shader gate (the wave shader) and
## the texture gate (the Light level's bands). While the graphics level
## changes both draw, one falling and one rising.
func wave_gate() -> float:
	return maxf(_shader_gate, _texture_gate)


## The wave shader's gate and the Light level's band gate.
func wave_gates() -> Vector2:
	return Vector2(_shader_gate, _texture_gate)


## Whether the wave shader's rect is drawn this frame.
func wave_shader_drawn() -> bool:
	return _wave_rect.visible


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
	_step_pulse(delta)
	for light: StageLight in _lights:
		light.step(delta)
	if _pulse_time >= 0.0:
		# in sync with the particles: the plan's light peaks at each arrival
		for kind: int in OP_CELLS.size():
			_lights[kind].level = maxf(_lights[kind].level, _plan.light_level(kind, _pulse_time))
	_step_pills(delta)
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
		_wave_time += delta
	if _pulse_time >= 0.0:
		_plan.fill_pieces(_pulse_time, reduced, _shown)
	else:
		_shown.clear()
	_update_waves()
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


## The pills' CSS transitions: "on" while the light rises (or is held).
func _step_pills(delta: float) -> void:
	for kind: int in OP_CELLS.size():
		var level: float = _lights[kind].level
		var on: bool = hold_ops or level > _was_level[kind]
		_was_level[kind] = level
		var target: float = 1.0 if on else 0.0
		_fills[kind].set_target(target)
		_signs[kind].set_target(target)
		if reduced:
			_scales[kind].snap(0.0)
		else:
			_scales[kind].set_target(target)
		_fills[kind].step(delta)
		_signs[kind].step(delta)
		_scales[kind].step(delta)
		var grow: float = pill_scale(kind)
		if _pills[kind].scale.x != grow:
			_pills[kind].scale = Vector2(grow, grow)


## Asks a layer to draw again only when what it shows changed. The values are
## written into two arrays kept for it and copied into the two kept for the
## last drawn values, so this makes no new array (a resize to more particles
## than before may grow one). The draw calls themselves still build their
## polygons.
func _queue_changed_layers() -> void:
	var glow_live: bool = _glow_gate > 0.0 or _texture_gate > 0.0
	if glow_live or _glow_was_live:
		_glow_layer.queue_redraw()
	_glow_was_live = glow_live
	_pieces_now[0] = _observer_fill
	for kind: int in OP_CELLS.size():
		_pieces_now[1 + 2 * kind] = _signs[kind].value
		_pieces_now[2 + 2 * kind] = _fills[kind].value
	if _pieces_now != _pieces_seen:
		_copy_floats(_pieces_now, _pieces_seen)
		_piece_layer.queue_redraw()
	_moving_now.resize(2 + 4 * _shown.size())
	_moving_now[0] = refused_level()
	_moving_now[1] = _glow_gate
	for i: int in _shown.size():
		var piece: Dictionary = _shown[i]
		var at: Vector2 = piece["at"]
		_moving_now[2 + 4 * i] = piece["alpha"]
		_moving_now[3 + 4 * i] = at.x
		_moving_now[4 + 4 * i] = at.y
		_moving_now[5 + 4 * i] = float(int(piece["type"]) * 1000 + int(piece["density"]) * 10 + int(piece["state"]))
	if _moving_now != _moving_seen:
		_copy_floats(_moving_now, _moving_seen)
		_moving_layer.queue_redraw()


## Copies `from` into `into` element by element (no new array).
static func _copy_floats(from: PackedFloat32Array, into: PackedFloat32Array) -> void:
	into.resize(from.size())
	for i: int in from.size():
		into[i] = from[i]


## The pulse's clock. What happens at each moment is the plan's (the real
## rules' event log, ShowcaseWave): the particles, the operators' lights, the
## fronts and the delivered density are all read from it at _pulse_time.
func _step_pulse(delta: float) -> void:
	if _pulse_time < 0.0:
		# no pulse starts by itself under reduced motion (one by hand still plays)
		if auto_demo and not reduced:
			_auto_wait -= delta
			if _auto_wait <= 0.0:
				pulse()
		return
	_pulse_time += delta
	if pulse_hold >= 0.0:
		_pulse_time = minf(_pulse_time, pulse_hold)
	_delivered = mini(_delivered_base + _plan.delivered_at(_pulse_time), REQUIRED)
	if pulse_hold < 0.0 and _pulse_time >= _plan.duration:
		_pulse_time = -1.0
		_auto_wait = AUTO_PAUSE_SECONDS


## This frame's fronts and the wave shader's slots. At the Full level the
## shader draws them; at the Light level _draw_glow() draws bands.
func _update_waves() -> void:
	if wave_stress:
		_fronts.clear()
		_fronts.append_array(_stress_fronts())
	elif _pulse_time >= 0.0:
		_plan.fill_active_fronts(_pulse_time, _fronts)
	else:
		_fronts.clear()
	for i: int in _fronts.size():
		var front: Dictionary = _fronts[i]
		var origin: Vector2 = front["origin"]
		var dir: Vector2 = front["dir"]
		var wide: float = 2.0 * ShowcaseWave.half_width(front["length"])
		var box: Rect2 = Rect2(origin - dir * ShowcaseWave.WAVE_BACK, Vector2.ZERO).expand(origin + dir * float(front["length"]))
		_band_reach[i] = box.grow(wide)
	var warm: bool = _warm_frames > 0
	# not only at the Full level: after a change to Light the shader's fronts
	# fall with the shader gate while the bands rise
	var shader_on: bool = _wave_material != null and ((_shader_gate > 0.0 and not _fronts.is_empty()) or warm)
	if _wave_rect.visible != shader_on:
		_wave_rect.visible = shader_on
	if not shader_on:
		return
	for i: int in ShowcaseWave.WAVE_SLOTS:
		if i < _fronts.size() and not warm:
			var front: Dictionary = _fronts[i]
			var origin: Vector2 = front["origin"]
			var dir: Vector2 = front["dir"]
			_wave_a[i] = Vector4(origin.x, origin.y, dir.x, dir.y)
			_wave_b[i] = Vector4(_front_clock(front), front["length"], float(front["kind"]), 1.0)
		else:
			_wave_b[i] = Vector4.ZERO
	_wave_material.set_shader_parameter(&"u_wa", _wave_a)
	_wave_material.set_shader_parameter(&"u_wb", _wave_b)
	_wave_material.set_shader_parameter(&"u_time", _wave_time)
	_wave_material.set_shader_parameter(&"u_gain", WAVE_GAIN * _shader_gate)


## Seconds since the front's crest left its operator (a stress front holds
## its crest still in the middle of its way).
func _front_clock(front: Dictionary) -> float:
	if front.has("hold"):
		return front["hold"]
	return _pulse_time - float(front["t_crest"])


## The wave stress view: all eight slots lit and held still, four fronts
## along the rows and four down the columns, so every pixel of the board
## runs the shader's loop and the crossings test the overlap cap.
func _stress_fronts() -> Array[Dictionary]:
	if _stress_wave_fronts.is_empty():
		for i: int in 4:
			_stress_wave_fronts.append({
				"origin": Vector2(0.0, float(i) + 0.5), "dir": Vector2(1, 0), "length": float(COLS), "kind": i, "t_crest": 0.0,
				"hold": float(COLS) * 0.5 / ShowcaseWave.WAVE_SPEED,
			})
		for x: int in [0, 1, 3, 4]:
			_stress_wave_fronts.append({
				"origin": Vector2(float(x) + 0.5, 0.0), "dir": Vector2(0, 1), "length": float(ROWS), "kind": (x + 1) % 4, "t_crest": 0.0,
				"hold": float(ROWS) * 0.5 / ShowcaseWave.WAVE_SPEED,
			})
	return _stress_wave_fronts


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
		_stress_act.append(-1.0)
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
			var act: float = eased * _shader_gate
			if quad.visible and _quad_act[kind] != act:
				_quad_act[kind] = act
				quad.set_instance_shader_parameter(&"act", act)
		var fill: float = _fills[kind].value
		if _sent_lit[kind] != fill:
			_sent_lit[kind] = fill
			_pills[kind].set_instance_shader_parameter(&"lit", fill)
	var field: float = page_ease(_stress_light.level) * _stress_gain() * _shader_gate
	for i: int in _stress_quads.size():
		var quad: ColorRect = _stress_quads[i]
		quad.visible = gated and i < _stress_shown and _stress_light.level > 0.0
		if quad.visible and _stress_act[i] != field:
			_stress_act[i] = field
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
		var emitter_color: Color = GameTypes.particle_color(EMITTER_TYPE)
		var emitter_alpha: float = 0.25 + 0.15 * StageLight.breath(_breath_time)
		_glow_quad(canvas, halo, cell_center(EMITTER_CELL), cell, Color(emitter_color, emitter_alpha * gate))
		_glow_quad(canvas, halo, cell_center(OBSERVER_CELL), cell, Color(Widgets.SOLUS, 0.5 * _observer_glow * gate))
		for piece: Dictionary in _shown:
			var glow: float = 0.3 + 0.04 * float(piece["density"])
			_glow_quad(canvas, halo, (piece["at"] as Vector2) * cell, cell * 0.7, Color(GameTypes.particle_color(piece["type"]), glow * float(piece["alpha"]) * gate))
		var refused: float = _refused.level
		if refused > 0.0:
			_glow_quad(canvas, halo, cell_center(BARRIER_CELL), cell * 1.9, Color(Widgets.REFUSED, 0.4 * refused * gate))
	if _texture_gate <= 0.0:
		return
	# The Light level: the game's aura textures instead of the shaders, and
	# the fronts as bands of vertex colour.
	_draw_bands(canvas)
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


## The Light level's fronts: each a strip of BAND_STEPS x 4 quads along its
## way, coloured per vertex by the same front_value() the shader uses, with
## the overlap cap applied per vertex (`band_light()`: the sum of every front
## there, capped as the shader and ShowcaseWave.brightness() cap it, a lone
## front too), drawn as ONE triangle array per front. No shader.
func _draw_bands(canvas: CanvasItem) -> void:
	if _fronts.is_empty() or _texture_gate <= 0.0:
		return
	var lanes: int = BAND_ACROSS.size()
	if _band_indices.is_empty():
		for n: int in BAND_STEPS:
			for k: int in lanes - 1:
				var a: int = n * lanes + k
				var b: int = a + lanes
				_band_indices.append_array(PackedInt32Array([a, a + 1, b + 1, a, b + 1, b]))
	var gain: float = BAND_GAIN * _texture_gate
	for index: int in _fronts.size():
		var front: Dictionary = _fronts[index]
		var origin: Vector2 = front["origin"]
		var dir: Vector2 = front["dir"]
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var length: float = front["length"]
		var color: Color = ShowcaseWave.WAVE_COLORS[int(front["kind"])]
		var points: PackedVector2Array = _band_points[index]
		var tints: PackedColorArray = _band_tints[index]
		var any: bool = false
		var vertex: int = 0
		for n: int in BAND_STEPS + 1:
			var d: float = lerpf(-ShowcaseWave.WAVE_BACK, length, float(n) / float(BAND_STEPS))
			var half: float = ShowcaseWave.half_width(d)
			for k: float in BAND_ACROSS:
				var point: Vector2 = origin + dir * d + side * k * half
				var own: float = band_light(index, point)
				any = any or own > 0.001
				points[vertex] = point * cell
				tints[vertex] = Color(color, own * gain)
				vertex += 1
		if any:
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _band_indices, points, tints)


## Front `index`'s share of the capped wave light at `point` (cells), before
## the gain: its value times soft_cap(sum) / sum, the sum taken over every
## front that reaches the point. The shares of all fronts add up to the
## capped sum, as in the shader and ShowcaseWave.brightness(); a lone front
## is capped too.
func band_light(index: int, point: Vector2) -> float:
	var own: float = _front_value(_fronts[index], point)
	if own <= 0.0:
		return 0.0
	var sum: float = own
	for other: int in _fronts.size():
		if other != index and _band_reach[other].has_point(point):
			sum += _front_value(_fronts[other], point)
	return own * ShowcaseWave.soft_cap(sum) / sum


## The fronts drawn this frame (for band_light()).
func front_count() -> int:
	return _fronts.size()


## A front's value now: front_value() at its own clock (t - t_crest).
func _front_value(front: Dictionary, point: Vector2) -> float:
	return ShowcaseWave.front_value(front, point, float(front["t_crest"]) + _front_clock(front))


func _draw_pieces(canvas: CanvasItem) -> void:
	var tag_font: Font = Widgets.spaced_font(true, 500, 12, 0.1)
	var tag_color: Color = Widgets.dim(high_contrast)
	# Emitter: an orb in its particle's colour, the particle inside
	var emitter: Vector2 = cell_center(EMITTER_CELL)
	var emitter_color: Color = GameTypes.particle_color(EMITTER_TYPE)
	canvas.draw_circle(emitter, cell * 0.3, Color(emitter_color, 0.3 if high_contrast else 0.22))
	canvas.draw_arc(emitter, cell * 0.3, 0.0, TAU, 48, Color(emitter_color, 1.0 if high_contrast else 0.7), maxf(1.5, cell * 0.03), true)
	_draw_particle(canvas, emitter, cell * 0.11, EMITTER_TYPE, 1.0)
	canvas.draw_string(tag_font, _cell_rect(EMITTER_CELL).position + Vector2(6, 16), Names.emitter_tag(0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, tag_color)
	# Observer: a ring that fills clockwise from the top
	var observer: Vector2 = cell_center(OBSERVER_CELL)
	var track: Color = Color.WHITE if high_contrast else Color(Widgets.SOLUS, 0.22)
	canvas.draw_arc(observer, cell * 0.34, 0.0, TAU, 64, track, maxf(2.0, cell * 0.05), true)
	# its inner ring: neutral Solus, as it takes every particle type; in high
	# contrast white, whole and wider
	if high_contrast:
		canvas.draw_arc(observer, cell * 0.22, 0.0, TAU, 48, Color.WHITE, maxf(2.0, cell * 0.035), true)
	else:
		canvas.draw_arc(observer, cell * 0.22, 0.0, TAU, 48, Color(Widgets.SOLUS, 0.45), maxf(1.5, cell * 0.025), true)
	if _observer_fill > 0.0:
		var fill_color: Color = Color("#ffe14d") if high_contrast else Widgets.SOLUS
		canvas.draw_arc(observer, cell * 0.34, -PI * 0.5, -PI * 0.5 + TAU * _observer_fill, 64, fill_color, maxf(3.0, cell * 0.08), true)
	canvas.draw_string(tag_font, _cell_rect(OBSERVER_CELL).position + Vector2(6, 16), Names.observer_tag(0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, tag_color)
	# the operators' signs, over their pills
	for kind: int in OP_CELLS.size():
		draw_symbol(canvas, kind, cell_center(OP_CELLS[kind]), cell * 0.12, maxf(2.0, cell * 0.03), sign_color(kind))


## What moves: the pulse's particles as the event log has them (type,
## density, state, place), and the refused edge, over the pieces.
func _draw_moving(canvas: CanvasItem) -> void:
	for piece: Dictionary in _shown:
		var density: int = piece["density"]
		var dir: Vector2i = piece["dir"]
		_draw_particle(canvas, (piece["at"] as Vector2) * cell, Particle.radius_for(density, cell) * 0.75,
			piece["type"], piece["alpha"], piece["state"], str(density), Vector2(dir))
	_draw_refused(canvas)


## A particle marked by its state as the game marks it (Particle.draw_icon's
## rules, kept here because the showcase has its own modes): Dense a ring
## round it, Refined a pale outer outline, Fragmented a dark crack, Excited a
## solid trail (none under reduced motion or in high contrast); its density
## in the middle when `label` is given, else the Solus core.
func _draw_particle(canvas: CanvasItem, center: Vector2, radius: float, type: int, alpha: float,
		state: int = GameTypes.ParticleState.DRIFTING, label: String = "", dir: Vector2 = Vector2.ZERO) -> void:
	var color: Color = GameTypes.particle_color(type)
	var shape: StringName = GameTypes.particle_shape(type)
	var points: PackedVector2Array = Particle.shape_points(shape, radius, center)
	if state == GameTypes.ParticleState.EXCITED and dir != Vector2.ZERO and not reduced and not high_contrast:
		for i: int in range(3, 0, -1):
			var ghost: PackedVector2Array = Particle.shape_points(shape, radius * (1.0 - 0.17 * float(i)), center - dir * radius * 0.75 * float(i))
			canvas.draw_colored_polygon(ghost, Color(color, 0.3 * alpha / float(i)))
	if state == GameTypes.ParticleState.DENSE:
		canvas.draw_polyline(Widgets.closed(Particle.shape_points(shape, radius * 1.32, center)), Color(color, alpha), maxf(2.0, radius * 0.12), true)
	canvas.draw_colored_polygon(points, Color(color, alpha))
	var edge: Color = Color.WHITE if high_contrast else color.lightened(0.45)
	canvas.draw_polyline(Widgets.closed(points), Color(edge, alpha), 2.0 if high_contrast else 1.5, true)
	if state == GameTypes.ParticleState.FRAGMENTED:
		var crack: PackedVector2Array = PackedVector2Array([
			center + Vector2(-0.75, -0.55) * radius, center + Vector2(-0.1, 0.05) * radius,
			center + Vector2(0.15, -0.3) * radius, center + Vector2(0.7, 0.5) * radius])
		canvas.draw_polyline(crack, Color(color.darkened(0.6), alpha), maxf(1.5, radius * 0.12), true)
	if state == GameTypes.ParticleState.REFINED:
		canvas.draw_polyline(Widgets.closed(Particle.shape_points(shape, radius * 1.24, center)), Color(0.82, 0.96, 1.0, alpha), 1.5, true)
	if not label.is_empty():
		var text_size: int = maxi(12, roundi(radius * 0.95))
		ThemePalette.draw_text_centered(canvas, center, label, text_size, Color(1, 1, 1, alpha), 3, Color(0, 0, 0, alpha))
	elif not high_contrast:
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
