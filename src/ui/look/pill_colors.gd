extends RefCounted
## PillColors: the colours of the landing page's operator pill (its CSS,
## docs/landing/index.html 45-48 and 201-244), for the board's pill shader
## (glass_pill.gdshader) and for the drawn pill of OperatorView.draw_operator()
## (tray, tutorial caption, hint overlay, result screen, drag ghost). Pure:
## static functions over plain values, no scene tree, no autoloads.
##
##     const PillColors := preload("res://src/ui/look/pill_colors.gd")
##     var stops: Array[Color] = PillColors.stops(kind, ThemePalette.color_blind_mode())
##     var material: ShaderMaterial = PillColors.material(kind, mode, high_contrast)
##
## The page's values (FILL_STOPS, SHEENS, IDLE_GLOW) are the pill as the
## showcase draws it (screens/look_showcase/sample_board.gd). In normal
## colour vision they are used as they are. In a colour-blind mode whose
## operator colour (GameTypes.op_color(kind, mode), look port T1) differs
## from the normal one, every value is turned in hue by the same angle as
## that flat colour (`shift()`), so the lit pill keeps the page's gradient
## and lands in the mode's own hue family. Kinds are GameTypes.OpType:
## Kin, Tide, Echo, Prism.
##
## `material(kind, mode, high_contrast)` is one shared ShaderMaterial per
## kind, set again only when the mode or high contrast changed; the size
## (`half_size`) and the light (`lit`) are instance uniforms of each pill.

const GameTypes := preload("res://src/systems/game_types.gd")

const PILL_SHADER_PATH: String = "res://src/ui/look/glass_pill.gdshader"
## The quad's padding round the pill, in layout points (u_pad).
const PILL_PAD: float = 2.0

## linear-gradient(180deg, 0%, 20%, 38%, 62%, 100%), from the leading end.
const FILL_STOPS: Array = [
	["#ffb590", "#fb7d55", "#d9483a", "#a3262f", "#5e1022"],
	["#aaf6dc", "#4fd9ae", "#1f9f80", "#0d6b58", "#063f38"],
	["#ccd3ff", "#8f9bff", "#5b62e6", "#3b2fae", "#1e1466"],
	["#ffc6e4", "#ff7fc0", "#e0408f", "#a31c6b", "#5a0f45"],
]
## The two corner sheens of the lit fill.
const SHEENS: Array = [["#cda2ff", "#ffd96e"], ["#eaffc4", "#93daff"], ["#f3baff", "#93eaff"], ["#a4f2ff", "#ffe28e"]]
## The idle pill's glow from its trailing end (rgb and its alpha).
const IDLE_GLOW: Array[Color] = [
	Color(0.769, 0.204, 0.157, 0.44), Color(0.063, 0.549, 0.408, 0.44),
	Color(0.259, 0.259, 0.839, 0.46), Color(0.769, 0.157, 0.486, 0.44),
]
## The idle pill's black glass (#020203).
const IDLE_GLASS: Color = Color(0.008, 0.008, 0.012, 1.0)
## The sign's colour, idle and lit (the page's #cfd4d8 -> white).
const SIGN_IDLE: Color = Color("#cfd4d8")
const SIGN_LIT: Color = Color(1.0, 1.0, 1.0, 1.0)

static var _materials: Array[ShaderMaterial] = []
## The mode and high contrast each material was last set for.
static var _material_modes: Array[StringName] = []
static var _material_hc: Array[int] = []


## The hue turn (0..1 of a circle) of `kind` in `mode`: how far the mode's
## flat operator colour lies from the normal one. 0 in normal vision.
static func hue_turn(kind: int, mode: StringName) -> float:
	var normal: Color = GameTypes.op_color(kind, &"off")
	var shown: Color = GameTypes.op_color(kind, mode)
	if normal.is_equal_approx(shown):
		return 0.0
	return shown.h - normal.h


## `color` turned by `turn` of a circle in hue, its saturation, value and
## alpha kept. A grey stays grey.
static func shift(color: Color, turn: float) -> Color:
	if is_zero_approx(turn) or color.s < 0.001:
		return color
	return Color.from_hsv(fposmod(color.h + turn, 1.0), color.s, color.v, color.a)


## The five fill stops of `kind`, from the leading end to the trailing one.
static func stops(kind: int, mode: StringName = &"off") -> Array[Color]:
	var turn: float = hue_turn(kind, mode)
	var out: Array[Color] = []
	for hex: String in FILL_STOPS[_index(kind)]:
		out.append(shift(Color(hex), turn))
	return out


## The two sheens of `kind` (a: the leading corner, b: the far side).
static func sheens(kind: int, mode: StringName = &"off") -> Array[Color]:
	var turn: float = hue_turn(kind, mode)
	var pair: Array = SHEENS[_index(kind)]
	return [shift(Color(pair[0] as String), turn), shift(Color(pair[1] as String), turn)]


## The idle glow of `kind` (its alpha is the glow's strength).
static func idle_glow(kind: int, mode: StringName = &"off") -> Color:
	return shift(IDLE_GLOW[_index(kind)], hue_turn(kind, mode))


## The fill colour at `t` along the pill (0 the leading end, 1 the
## trailing end), the page's linear-gradient over its five stops.
static func fill_at(colors: Array[Color], t: float) -> Color:
	var x: float = clampf(t, 0.0, 1.0)
	if x < 0.2:
		return colors[0].lerp(colors[1], x / 0.2)
	if x < 0.38:
		return colors[1].lerp(colors[2], (x - 0.2) / 0.18)
	if x < 0.62:
		return colors[2].lerp(colors[3], (x - 0.38) / 0.24)
	return colors[3].lerp(colors[4], (x - 0.62) / 0.38)


## The sign's colour at light `lit` (0..1).
static func sign_color(lit: float) -> Color:
	return SIGN_IDLE.lerp(SIGN_LIT, clampf(lit, 0.0, 1.0))


## The page's ease of a light level (index.html 1318: smoothstep).
static func page_ease(level: float) -> float:
	var x: float = clampf(level, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## The shared pill material of `kind`, set for `mode` and high contrast.
static func material(kind: int, mode: StringName = &"off", high_contrast: bool = false) -> ShaderMaterial:
	var index: int = _index(kind)
	if _materials.is_empty():
		var shader: Shader = load(PILL_SHADER_PATH) as Shader
		for i: int in GameTypes.OP_TYPE_COUNT:
			var made: ShaderMaterial = ShaderMaterial.new()
			made.shader = shader
			made.set_shader_parameter(&"u_pad", PILL_PAD)
			_materials.append(made)
			_material_modes.append(&"")
			_material_hc.append(-1)
	var shared: ShaderMaterial = _materials[index]
	var hc: int = 1 if high_contrast else 0
	if _material_modes[index] != mode or _material_hc[index] != hc:
		_material_modes[index] = mode
		_material_hc[index] = hc
		var packed: PackedVector4Array = PackedVector4Array()
		for color: Color in stops(index, mode):
			packed.append(_v4(color))
		shared.set_shader_parameter(&"u_stops", packed)
		var pair: Array[Color] = sheens(index, mode)
		shared.set_shader_parameter(&"u_sheen_a", _v4(pair[0]))
		shared.set_shader_parameter(&"u_sheen_b", _v4(pair[1]))
		shared.set_shader_parameter(&"u_idle", _v4(idle_glow(index, mode)))
		shared.set_shader_parameter(&"u_flat", _v4(GameTypes.op_color(index, mode)))
		shared.set_shader_parameter(&"u_hc", 1.0 if high_contrast else 0.0)
	return shared


static func _index(kind: int) -> int:
	return clampi(kind, 0, GameTypes.OP_TYPE_COUNT - 1)


static func _v4(color: Color) -> Vector4:
	return Vector4(color.r, color.g, color.b, color.a)
