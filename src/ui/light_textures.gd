extends RefCounted
## The light textures of the Dark Stage board (spec 13). Each is 128 x 128,
## white RGB with its shape in alpha, so the caller tints it with `modulate`
## and draws it as an additive quad (`additive_material()`).
##
## - `aura(op_type)`: the picture an operator throws when it acts at the Light
##   graphics level, one per `GameTypes.OpType`: a still frame (FROZEN_T) of
##   the same landing aura shader the Full level runs (src/ui/look/aura_*),
##   worked out once per pixel in the shader's pill space around an upright
##   pill (the Aura node turns it with the pill), so both levels read alike:
##   Kin (ADDER): a warm core and a burst of thin radial spark streaks.
##   Tide (SUBTRACTOR): dashed streamlines flowing round the pill.
##   Echo (MULTIPLIER): rings rippling out and ghost copies left and right.
##   Prism (DIVIDER): a few short rays out of the leading end, a thin white beam
##   in on the other.
##   Lines finer than a texture pixel are widened to LINE_SIGMA_PX; detail
##   finer than that (Tide's fine lines, Echo's dust) is left out. For Kin
##   every term is (its spark heads along and across, the tails' onset, the
##   rim core; test_light_textures checks its steepest change per pixel);
##   the other three keep a few of their shader's sharp steps.
##   An unknown type gets `halo()`.
## - `halo()`: a soft radial falloff for particles and Emitters.
##
## Every texture is made once on the CPU, its alpha written into a byte
## array per pixel and turned into an Image with `Image.create_from_data`
## (never in a shader), cached in a static Dictionary, never changes
## afterwards, and has alpha exactly 0 on every border pixel and no hard
## edge: all shapes are multiplied by `_edge()`, which reaches 0 well inside
## the border. The four auras take about 140 ms together on a desktop (Kin
## the most), the halo almost nothing, so they are made only where they are
## drawn: the board makes the auras when it is built at the Light level or
## when GraphicsGuard switches to Light (`_warm_light_textures()`), and an
## OperatorView asks for its aura only once its Light gate opens. At Full
## no aura texture is ever made. Echo is mirror symmetric, so `_make()`
## works out its left half only.

const GameTypes := preload("res://src/systems/game_types.gd")

## Side of every texture, in pixels. At most 128 for phones (spec 13).
const SIZE: int = 128

## Radius, as a share of half the side, where every shape has faded to 0.
const EDGE_END: float = 0.94
## Radius where the fade starts.
const EDGE_START: float = 0.70

const HALO_KEY: int = -1

static var _cache: Dictionary = {}
## Kin's four noises that depend on the angle only, ANGLE_BINS + 1 samples
## each (`_kin_noise()`), so the pixel loop reads them instead of working
## out 4 value noises per pixel.
static var _kin_table: PackedFloat32Array = PackedFloat32Array()
## Echo's six ghost copies at FROZEN_T, six numbers each (`_echo()`).
static var _echo_ghosts: PackedFloat32Array = PackedFloat32Array()
static var _material: CanvasItemMaterial = null


## The aura texture of an operator type. An unknown type returns `halo()`.
static func aura(op_type: int) -> Texture2D:
	match op_type:
		GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR, \
		GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER:
			return _texture(op_type)
	return halo()


## A soft radial falloff, brightest in the centre.
static func halo() -> Texture2D:
	return _texture(HALO_KEY)


## One shared additive material for every light quad.
static func additive_material() -> CanvasItemMaterial:
	if _material == null:
		_material = CanvasItemMaterial.new()
		_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _material


static func _texture(key: int) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(_make(key))
	return _cache[key]


static func _make(key: int) -> Image:
	var data: PackedByteArray = PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	data.fill(255)
	var half: float = SIZE * 0.5
	# Echo is the same mirrored left to right: its right half is copied.
	var mirrored: bool = key == GameTypes.OpType.MULTIPLIER
	for y: int in SIZE:
		for x: int in SIZE:
			if mirrored and x >= SIZE / 2:
				data[(y * SIZE + x) * 4 + 3] = data[(y * SIZE + SIZE - 1 - x) * 4 + 3]
				continue
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var edge: float = _edge(d)
			var a: float = 0.0
			if edge > 0.0:
				# The shaders' pill space: y up, 1 = the pill's long half.
				var p: Vector2 = Vector2(dx, -dy) / PILL_HALF
				match key:
					GameTypes.OpType.ADDER:
						a = _tone(_kin(p))
					GameTypes.OpType.SUBTRACTOR:
						a = _tone(_tide(p))
					GameTypes.OpType.MULTIPLIER:
						a = _tone(_echo(p))
					GameTypes.OpType.DIVIDER:
						a = _tone(_prism(p))
					_:
						a = pow(maxf(0.0, 1.0 - d), 2.0)
			a = clampf(a, 0.0, 1.0) * edge
			data[(y * SIZE + x) * 4 + 3] = roundi(a * 255.0)
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)


## 1 inside, easing to exactly 0 at EDGE_END, 0 beyond.
static func _edge(d: float) -> float:
	return 1.0 - smoothstep(EDGE_START, EDGE_END, d)


# ---------------------------------------------------------------------------
# THE FOUR AURAS: one still frame (FROZEN_T) of each landing aura shader
# (src/ui/look/aura_*.gdshaderinc), worked out once per pixel here. `p` is
# the shader's pill space: origin the pill centre, 1 = the pill's long half,
# y up; the pill stands upright (the Aura node turns the texture with it).
# Colours become their luminance (the texture is tinted by the caller), and
# every line thinner than one texture pixel is widened to LINE_SIGMA_PX
# (`_soft_gauss()`, `_soft_exp()`), with its strength lowered so the wider
# line does not carry much more light. Returns linear light; `_make()`
# applies `_tone()`.
# ---------------------------------------------------------------------------

## The pill's long half as a share of the texture's half side:
## OperatorView.PILL_LENGTH * 0.5 / (OperatorView.AURA_SCALE * 0.5)
## (0.43 / 1.2; test_light_textures checks it against OperatorView).
const PILL_HALF: float = 0.43 / 1.2
## The pill's half width / half height (OperatorView.PILL_RATIO).
const PILL_A: float = 0.625
## The shader time of the still frame, in seconds (the showcase's --freeze 3).
const FROZEN_T: float = 3.0
## Samples of the angle in Kin's noise table (one turn).
const ANGLE_BINS: int = 2048
## One texture pixel in pill units.
const PX: float = 2.0 / float(SIZE) / PILL_HALF
## The narrowest line, as a Gaussian sigma in texture pixels.
const LINE_SIGMA_PX: float = 0.85
## Light -> alpha: 1 - exp(-TONE_GAIN x light), the shaders' tone curve
## (1 - exp(-1.3 x)) with the composite's gain.
const TONE_GAIN: float = 2.2
## Kin's spark streaks, widened to LINE_SIGMA_PX, read as bright as the
## Full shader's only with this much more light.
const KIN_STREAK_BOOST: float = 1.6
## The shortest rise of a Kin streak's tail, in texture pixels (a smoothstep
## this long is no steeper than a LINE_SIGMA_PX Gaussian).
const KIN_ONSET_PX: float = 2.0 * LINE_SIGMA_PX
## exp(-4.5): where the tail of a Kin streak ends, just before it wraps.
const KIN_TAIL_END: float = 0.011109

# Luminance of the shaders' colours (Rec. 709).
const LUM_GOLD: float = 0.600     # Kin gold (1, .52, .22)
const LUM_HOT: float = 0.908      # Kin hot (1, .90, .72)
const LUM_TEAL: float = 0.642     # Tide teal (.06, .82, .60)
const LUM_FOAM: float = 0.934     # Tide foam (.72, 1, .92)
const LUM_DEEP: float = 0.472     # Echo deep (.40, .44, 1)
const LUM_PALE: float = 0.866     # Echo pale (.84, .86, 1)
const LUM_CYAN: float = 0.751     # Prism cyan (.30, .86, 1)
const LUM_PINK: float = 0.551     # Prism pink (1, .40, .72)
const LUM_WHITE: float = 0.952    # Prism white (.94, .95, 1)


static func _tone(light: float) -> float:
	return 1.0 - exp(-TONE_GAIN * maxf(light, 0.0))


static func _fract(x: float) -> float:
	return x - floorf(x)


## landing_lib.gdshaderinc hash11.
static func _hash11(p: float) -> float:
	p = _fract(p * 0.1031)
	p *= p + 33.33
	p *= p + p
	return _fract(p)


## landing_lib.gdshaderinc hash21.
static func _hash21(p: Vector2) -> float:
	var p3: Vector3 = Vector3(_fract(p.x * 0.1031), _fract(p.y * 0.1031), _fract(p.x * 0.1031))
	var dot3: float = p3.dot(Vector3(p3.y, p3.z, p3.x) + Vector3(33.33, 33.33, 33.33))
	p3 += Vector3(dot3, dot3, dot3)
	return _fract((p3.x + p3.y) * p3.z)


## landing_lib.gdshaderinc vnoise.
static func _vnoise(p: Vector2) -> float:
	var i: Vector2 = Vector2(floorf(p.x), floorf(p.y))
	var f: Vector2 = p - i
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a: float = lerpf(_hash21(i), _hash21(i + Vector2(1.0, 0.0)), f.x)
	var b: float = lerpf(_hash21(i + Vector2(0.0, 1.0)), _hash21(i + Vector2(1.0, 1.0)), f.x)
	return lerpf(a, b, f.y)


## landing_lib.gdshaderinc sdPill: an upright capsule, half height 1, radius a.
static func _sd_pill(p: Vector2, a: float) -> float:
	var q: Vector2 = p.abs()
	return Vector2(q.x, maxf(q.y - (1.0 - a), 0.0)).length() - a


## exp(-w^2 k), never narrower than LINE_SIGMA_PX: a wider line is dimmer by
## sqrt(k_eff / k).
static func _soft_gauss(w: float, k: float) -> float:
	var sigma: float = LINE_SIGMA_PX * PX
	var k_max: float = 1.0 / (2.0 * sigma * sigma)
	var k_eff: float = minf(k, k_max)
	return exp(-w * w * k_eff) * sqrt(k_eff / k)


## exp(-x rate) for x >= 0 in pill units, its decay at least one pixel long.
static func _soft_exp(x: float, rate: float) -> float:
	var r_eff: float = minf(rate, 1.0 / (LINE_SIGMA_PX * PX))
	return exp(-x * r_eff) * sqrt(r_eff / rate)


## Kin's noise `which` (0: r1, 1: r2, 2: fr, 3: fr2 of aura_kin) at the angle
## `ang`, read from the table with a linear step between samples.
static func _kin_noise(which: int, ang: float) -> float:
	var stride: int = ANGLE_BINS + 1
	if _kin_table.is_empty():
		var t: float = FROZEN_T
		_kin_table.resize(stride * 4)
		for i: int in stride:
			var a: float = -PI + TAU * float(i) / float(ANGLE_BINS)
			var cs: Vector2 = Vector2(cos(a), sin(a))
			_kin_table[i] = _vnoise(cs * 3.6 + Vector2(t * 0.06, 0.0))
			_kin_table[stride + i] = _vnoise(cs * 11.0 + Vector2(0.0, -t * 0.09))
			_kin_table[stride * 2 + i] = _vnoise(cs * 16.0 + Vector2(t * 0.3, -t * 0.2))
			_kin_table[stride * 3 + i] = _vnoise(cs * 41.0 + Vector2(-t * 0.4, t * 0.25))
	var u: float = clampf((ang + PI) / TAU, 0.0, 1.0) * float(ANGLE_BINS)
	var i0: int = mini(int(u), ANGLE_BINS - 1)
	var base: int = which * stride + i0
	return lerpf(_kin_table[base], _kin_table[base + 1], u - float(i0))


## Kin [+] (aura_kin): a warm core at the pill's rim, a soft gold glow with
## noisy rays, and two rings of thin radial spark streaks (22 and 38
## sectors), each a bright drop with a tail that fades outwards.
static func _kin(p: Vector2) -> float:
	var t: float = FROZEN_T
	var d: float = _sd_pill(p, PILL_A)
	if d > 2.8 or d < -0.12:
		return 0.0
	var dd: float = maxf(d, 0.0)
	# As aura_kin (particles polish): the sparks keep within `near`, and
	# fewer are lit.
	var near: float = 1.0 - smoothstep(0.7, 1.5, dd)
	var ang: float = atan2(p.y, p.x)
	var r1: float = _kin_noise(0, ang)
	var r2: float = _kin_noise(1, ang)
	var rays: float = r1 * r1 * r1 * 1.5 + r2 * r2 * r2 * r2 * 1.2
	var light: float = LUM_HOT * exp(-dd * 26.0) * 1.1 + LUM_GOLD * exp(-dd * 4.2) * 0.5
	light += LUM_GOLD * rays * exp(-dd * 1.3) * 0.45 * near
	var fr: float = _kin_noise(2, ang)
	var fr2: float = _kin_noise(3, ang)
	light += lerpf(LUM_GOLD, LUM_HOT, 0.45) * _soft_exp(dd, 7.0 + 20.0 * fr) * 0.55 \
		+ LUM_HOT * _soft_exp(dd, 14.0 + 40.0 * fr2) * 0.35
	var sa: float = ang + 0.45 * dd
	var rad: float = p.length() + 0.15
	var acc: float = 0.0
	for k: int in 2:
		var fk: float = float(k)
		var n: float = 22.0 + fk * 16.0
		var cu: float = _fract(sa / TAU + 0.5 + fk * 0.37) * n
		var ci: float = floorf(cu)
		var cf: float = _fract(cu) - 0.5
		var h: float = _hash11(ci + fk * 57.0)
		if h < 0.5:
			continue
		var h2: float = _hash11(ci * 1.73 + 9.1 + fk * 13.0)
		var fq: float = 0.55 + 0.6 * h2
		var x: float = _fract(dd * fq + t * (0.16 + 0.2 * h) + h * 7.0)
		var w_abs: float = cf * (TAU / n) * rad
		var line: float = _soft_gauss(w_abs, 700.0 + 500.0 * fk)
		# x runs fq to a pill unit and wraps at 1. The tail's onset is at least
		# KIN_ONSET_PX long and its end is lowered to 0, and the drop's
		# distance hx (pill units) is taken across the wrap, so the widened
		# drop is not cut in half there.
		var tail: float = (exp(-x * 4.5) - KIN_TAIL_END) / (1.0 - KIN_TAIL_END) \
			* smoothstep(0.0, maxf(0.03, KIN_ONSET_PX * PX * fq), x)
		var hx: float = (_fract(x - 0.035 + 0.5) - 0.5) / fq
		var drop: float = _soft_gauss(hx, 1500.0) * _soft_gauss(w_abs, 1500.0)
		acc += (tail * line * 0.8 + drop * 1.6) * exp(-dd * 0.95)
	# KIN_STREAK_BOOST gives the widened streaks back the light they lost.
	light += (LUM_GOLD * 0.7 + LUM_HOT * 0.5) * acc * near * 0.8 * KIN_STREAK_BOOST
	return light


## Tide [-] (aura_tide): streamlines of water flowing round the pill (the
## page's potential flow), dashed along the flow, with a soft teal glow.
## Only the page's coarse set of lines: its fine set (15 a unit) is closer
## than a texture pixel.
static func _tide(p: Vector2) -> float:
	var t: float = FROZEN_T
	var d: float = _sd_pill(p, PILL_A)
	if d > 2.6 or d < -0.12:
		return 0.0
	var dd: float = maxf(d, 0.0)
	var u: float = 1.0 + dd / 0.5
	var k: float = 1.0 / (u * u)
	var psi: float = p.y * (1.0 - k) + 0.30 * log(u)
	var phi: float = p.x * (1.0 + k)
	var light: float = LUM_FOAM * exp(-dd * 30.0) * 0.75 + LUM_TEAL * exp(-dd * 5.0) * 0.5
	var de: float = maxf(_sd_pill(Vector2(p.x * 0.70, p.y), PILL_A), 0.0)
	var env: float = exp(-de * 2.3) * (1.0 - smoothstep(1.4, 2.5, dd))
	var n: float = 7.0
	var ln: float = psi * n + 0.45 * _vnoise(Vector2(phi * 0.9 + t * 0.12, psi * 2.0))
	var li: float = floorf(ln)
	var lf: float = _fract(ln) - 0.5
	var h: float = _hash11(li + 40.0)
	var s: float = _fract(phi * (0.45 + 0.4 * h) + t * (0.16 + 0.22 * h) + h * 13.0)
	var dash: float = smoothstep(0.0, 0.10, s) * (1.0 - smoothstep(0.35, 0.85, s))
	# lf is in line spacings (1 / n pill units): the widths in pill units.
	var soft: float = exp(-lf * lf * 14.0)
	var thin: float = _soft_gauss(lf / n, lerpf(170.0, 40.0, k) * n * n)
	var acc_s: float = soft * (0.35 + 0.65 * dash) * 0.6
	var acc: float = thin * dash * (0.4 + 0.6 * h)
	light += LUM_TEAL * acc_s * env * 0.45
	light += LUM_FOAM * acc * env * 1.25
	return light


## Echo [*] (aura_echo): rings rippling out from the pill and, to its left
## and right, three ghost copies of the pill drifting apart, each a faint
## fill with a bright rim. The page's fine dust is left out (it is finer
## than a texture pixel).
static func _echo(p: Vector2) -> float:
	var t: float = FROZEN_T
	var a: float = PILL_A
	var d: float = _sd_pill(p, a)
	if d > 2.6 or d < -0.12:
		return 0.0
	var dd: float = maxf(d, 0.0)
	var fade: float = 1.0 - smoothstep(1.5, 2.5, dd)
	var light: float = LUM_PALE * exp(-dd * 28.0) + LUM_DEEP * exp(-dd * 4.0) * 0.5
	var f: float = _fract(dd * 2.4 - t * 0.30)
	# f runs 2.4 to a pill unit: the rates in pill units are x 2.4.
	var ring: float = _soft_exp(f / 2.4, 46.0 * 2.4) + _soft_exp((1.0 - f) / 2.4, 6.5 * 2.4) * 0.8
	light += (LUM_DEEP * 0.7 + LUM_PALE * 0.3) * ring * exp(-dd * 1.35) * 0.8 \
		* smoothstep(0.0, 0.05, dd) * fade
	# Per ghost (FROZEN_T is fixed): [sg * off, ph, sc, cos, sin, al].
	if _echo_ghosts.is_empty():
		for j: int in 3:
			var ph: float = _fract(t * 0.085 + float(j) / 3.0)
			var al: float = sin(ph * PI)
			for s: int in 2:
				var sg: float = -1.0 if s == 0 else 1.0
				var th: float = -sg * 0.42 * ph
				_echo_ghosts.append_array([sg * (0.35 + 1.55 * ph) * a * 2.0, ph,
					1.0 - 0.22 * ph, cos(th), sin(th), al * al])
	for g: int in 6:
		var off: float = _echo_ghosts[g * 6]
		var ph: float = _echo_ghosts[g * 6 + 1]
		var sc: float = _echo_ghosts[g * 6 + 2]
		var ca: float = _echo_ghosts[g * 6 + 3]
		var sn: float = _echo_ghosts[g * 6 + 4]
		var al: float = _echo_ghosts[g * 6 + 5]
		var q: Vector2 = p - Vector2(off, -0.12 * ph)
		# Far from this ghost (its turn moves it at most 0.42 of a unit): its
		# rim and halo add under 1/1000 there.
		if q.length() - sc - 0.45 > 0.8:
			continue
		q.y += 1.0
		q = Vector2(ca * q.x + sn * q.y, -sn * q.x + ca * q.y)
		q.y -= 1.0
		var dg: float = _sd_pill(q / sc, a) * sc
		var inside: float = 1.0 - smoothstep(-0.015, 0.015, dg)
		var shell: float = exp(minf(dg, 0.0) * 7.0)
		var lift: float = 0.65 + 0.5 * smoothstep(-1.0, 1.0, q.y)
		var fill: float = inside * (0.03 + 0.36 * shell) * lift
		var rim: float = _soft_exp(absf(dg), 42.0)
		var halo: float = (1.0 - inside) * exp(-maxf(dg, 0.0) * 9.0) * 0.10
		light += (LUM_DEEP * fill * 1.1 + LUM_PALE * rim * 0.5 + LUM_DEEP * halo) \
			* al * (1.0 - 0.45 * ph)
	return light


## Prism [/] (aura_prism, the game's frame): a few short rays fanning out
## of the pill's leading end (the top of the upright pill; two sets, 2.6 and
## 13 to a radian, the second faint), a soft glow, and one thin white beam
## coming in from behind. The page lays its fan and beam across a standing
## pill (its light runs sideways); the board's pill lies along its facing, so
## the frame is turned (q = (p.y, p.x)) and the reach shortened, so the rays
## lead the way the outputs go and stay off the cells beside the pill
## (particles polish, spec 15.33). The shader does the same.
static func _prism(p: Vector2) -> float:
	var t: float = FROZEN_T
	var d: float = _sd_pill(p, PILL_A)
	if d > 3.0 or d < -0.12:
		return 0.0
	p = Vector2(p.y, p.x)
	var dd: float = maxf(d, 0.0)
	var fade: float = 1.0 - smoothstep(0.8, 1.5, dd)
	var ang: float = atan2(p.y, p.x)
	var r: float = maxf(p.length(), PX)
	var fan: float = 1.0 - smoothstep(0.45, 0.8, absf(ang))
	var light: float = LUM_WHITE * exp(-dd * 28.0) \
		+ (LUM_PINK * 0.5 + LUM_CYAN * 0.2 + LUM_WHITE * 0.2) * exp(-dd * 4.5) * 0.3
	light += lerpf(LUM_CYAN, LUM_PINK, 0.5 + 0.5 * sin(ang * 3.0 + t * 0.2)) * exp(-dd * 7.0) * 0.3 * fan
	if fan > 0.0:
		# cf is in sectors (1 / 2.6 radian): a width in pill units is cf / 2.6 x r.
		var cu: float = ang * 2.6 + 0.25 * sin(t * 0.17) + 100.0
		var ci: float = floorf(cu)
		var cf: float = _fract(cu) - 0.5
		var h: float = _hash11(ci + 11.0)
		var rc: float = lerpf(LUM_CYAN, LUM_PINK, fmod(ci, 2.0))
		var length: float = 0.45 + 0.6 * h
		var shim: float = 0.78 + 0.22 * sin(t * (0.35 + 0.5 * h) + h * 40.0)
		var sector: float = r / 2.6
		var core: float = _soft_gauss(cf * sector, 280.0 / (sector * sector))
		var soft: float = _soft_gauss(cf * sector, 28.0 / (sector * sector))
		light += rc * (core * 0.6 + soft * 0.12) * fan * exp(-dd * 1.7 / length) * shim \
			* smoothstep(0.0, 0.04, dd) * fade
		light += LUM_WHITE * core * fan * exp(-dd * 5.0) * 0.3
		var cu2: float = ang * 13.0 - 0.2 * sin(t * 0.13) + 50.0
		var ci2: float = floorf(cu2)
		var cf2: float = _fract(cu2) - 0.5
		var h3: float = _hash11(ci2 + 71.0)
		var sector2: float = r / 13.0
		light += lerpf(LUM_CYAN, LUM_PINK, fmod(ci2, 2.0)) \
			* _soft_gauss(cf2 * sector2, 40.0 / (sector2 * sector2)) * fan * exp(-dd * (2.2 + 2.5 * h3)) * 0.08 * fade
	var b: Vector2 = Vector2(-1.0, 0.2).normalized()
	var along_b: float = p.dot(b)
	var perp: float = p.dot(Vector2(-b.y, b.x))
	var in_b: float = smoothstep(0.0, 0.3, along_b) * (1.0 - smoothstep(0.9, 1.5, along_b))
	var pulse: float = 0.75 + 0.25 * sin(along_b * 8.0 + t * 1.6)
	light += LUM_WHITE * (_soft_gauss(perp, 260.0) * 0.5 * pulse + exp(-perp * perp * 26.0) * 0.08) * in_b
	return light
