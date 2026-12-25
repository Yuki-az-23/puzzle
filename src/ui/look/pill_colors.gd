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
## showcase draws it (screens/look_showcase/sample_board.gd). They are the
## page's shape of the colour, not the colour itself: the game's operator
## colour is the recorded one (GameTypes.op_color(kind, mode), look port T1,
## each >= dE 15 from every particle in its colour vision), so every value
## is rebased onto it (`rebase()`): its hue, saturation and value are taken
## relative to the page's body stop (FILL_STOPS[kind][2]) and applied to the
## mode's operator colour. The body stop of the lit pill is therefore exactly
## the operator colour in every mode (Kin an orange, never the page's red),
## and the other stops keep the page's gradient round it. Where a rebased
## value still lands within dE 15 of a particle in that colour vision, the
## nearest passing value in its hue family (within 15 degrees, the stops'
## order of brightness kept) is recorded in NEAREST_PASSING (look port T4
## review); tests/unit/test_ui_style.gd checks every stop, sheen and idle
## glow of every kind in every mode. Kinds are GameTypes.OpType: Kin, Tide,
## Echo, Prism.
##
## THE RIM (phone audit 2026-12-22, F5): an idle pill is black glass, and on
## the black board a placed piece lost the colour its tray tile had taught.
## `rim(kind, mode)` is a thin line just inside its edge in the operator's
## own colour (GameTypes.op_color(), opaque: made paler, Kin's comes too near
## a particle under tritanopia, and dimmed over the black glass Echo's and
## Tide's do), `rim_width(long_half)` its width.
## The board's shader and the drawn pill (OperatorView.draw_operator()) take
## both from here, so a piece looks like its tile. It belongs to the idle
## glass: as the pill lights, the fill covers it. tests/unit/test_pill_rim.gd
## holds its contrast and its distance from particles and other rims.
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
## The slot names of the five stops in NEAREST_PASSING.
const STOP_SLOTS: Array[StringName] = [&"stop0", &"stop1", &"stop2", &"stop3", &"stop4"]
## The nearest passing values (look port T4 review, measured with the rules
## of test_ui_style: CIE76, Machado simulation, >= dE 16 to every particle of
## the mode, within 15 degrees of hue of the rebased value, a stop between
## its neighbours' brightness), mode -> OpType -> slot -> hex. Only where the
## rebased value fails: normal Kin's light stop (dE 9.4 from Decay), Echo's
## idle glow under deuteranopia (9.3) and protanopia (7.7) from Frequency,
## and under tritanopia Kin's light stop (11.6) and violet sheen (8.3) and
## Tide's idle glow (9.5), far sheen (14.8) and shadow stop (4.4).
const NEAREST_PASSING: Dictionary = {
	&"off": {0: {&"stop1": "#ffb03d"}},
	&"deuteranopia": {2: {&"glow": "#9270e0"}},
	&"protanopia": {2: {&"glow": "#997fdb"}},
	&"tritanopia": {
		0: {&"stop1": "#f0a81d", &"sheen0": "#d98fff"},
		1: {&"glow": "#3ce69e", &"sheen1": "#8fe5ff", &"stop4": "#003d2d"},
	},
}
## The idle pill's black glass (#020203).
const IDLE_GLASS: Color = Color(0.008, 0.008, 0.012, 1.0)
## The rim's width as a share of the pill's half length, and its least and
## most in layout points.
const RIM_SHARE: float = 0.116
const RIM_LEAST: float = 1.25
const RIM_MOST: float = 2.5
## The sign's colour, idle and lit (the page's #cfd4d8 -> white).
const SIGN_IDLE: Color = Color("#cfd4d8")
const SIGN_LIT: Color = Color(1.0, 1.0, 1.0, 1.0)

static var _materials: Array[ShaderMaterial] = []
## The mode and high contrast each material was last set for.
static var _material_modes: Array[StringName] = []
static var _material_hc: Array[int] = []


## `page` (one of this kind's page values) rebased onto the operator colour
## of `kind` in `mode`: its hue, saturation and value relative to the page's
## body stop are applied to GameTypes.op_color(kind, mode). Alpha is kept.
static func rebase(page: Color, kind: int, mode: StringName = &"off") -> Color:
	var index: int = _index(kind)
	var body: Color = Color(FILL_STOPS[index][2] as String)
	var shown: Color = GameTypes.op_color(index, mode)
	var turn: float = wrapf(page.h - body.h, -0.5, 0.5)
	var sat: float = page.s
	if body.s > 0.001:
		sat = clampf(page.s * shown.s / body.s, 0.0, 1.0)
	var value: float = clampf(page.v * shown.v / maxf(body.v, 0.001), 0.0, 1.0)
	return Color.from_hsv(fposmod(shown.h + turn, 1.0), sat, value, page.a)


## The recorded value of `slot` (&"stop0".. &"stop4", &"sheen0", &"sheen1",
## &"glow") of `kind` in `mode`, or the rebased page value.
static func _value(kind: int, mode: StringName, slot: StringName, page: Color) -> Color:
	var by_mode: Dictionary = NEAREST_PASSING.get(mode, {}) as Dictionary
	var by_kind: Dictionary = by_mode.get(_index(kind), {}) as Dictionary
	if by_kind.has(slot):
		var recorded: Color = Color(by_kind[slot] as String)
		recorded.a = page.a
		return recorded
	return rebase(page, kind, mode)


## The five fill stops of `kind`, from the leading end to the trailing one.
static func stops(kind: int, mode: StringName = &"off") -> Array[Color]:
	var out: Array[Color] = []
	var page: Array = FILL_STOPS[_index(kind)]
	for i: int in page.size():
		out.append(_value(kind, mode, STOP_SLOTS[i], Color(page[i] as String)))
	return out


## The two sheens of `kind` (a: the leading corner, b: the far side).
static func sheens(kind: int, mode: StringName = &"off") -> Array[Color]:
	var pair: Array = SHEENS[_index(kind)]
	return [_value(kind, mode, &"sheen0", Color(pair[0] as String)), _value(kind, mode, &"sheen1", Color(pair[1] as String))]


## The idle glow of `kind` (its alpha is the glow's strength).
static func idle_glow(kind: int, mode: StringName = &"off") -> Color:
	return _value(kind, mode, &"glow", IDLE_GLOW[_index(kind)])


## The idle pill's rim: the operator's own colour in `mode`.
static func rim(kind: int, mode: StringName = &"off") -> Color:
	return GameTypes.op_color(_index(kind), mode)


## The rim's width for a pill whose half length is `long_half` (the shader
## computes the same from u_rim_width).
static func rim_width(long_half: float) -> float:
	return clampf(long_half * RIM_SHARE, RIM_LEAST, RIM_MOST)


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
			made.set_shader_parameter(&"u_rim_width", Vector3(RIM_SHARE, RIM_LEAST, RIM_MOST))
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
		shared.set_shader_parameter(&"u_rim", _v4(rim(index, mode)))
		shared.set_shader_parameter(&"u_flat", _v4(GameTypes.op_color(index, mode)))
		shared.set_shader_parameter(&"u_hc", 1.0 if high_contrast else 0.0)
	return shared


static func _index(kind: int) -> int:
	return clampi(kind, 0, GameTypes.OP_TYPE_COUNT - 1)


static func _v4(color: Color) -> Vector4:
	return Vector4(color.r, color.g, color.b, color.a)
