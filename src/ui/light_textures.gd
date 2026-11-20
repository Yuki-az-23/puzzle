extends RefCounted
## The light textures of the Dark Stage board (spec 13). Each is 128 x 128,
## white RGB with its shape in alpha, so the caller tints it with `modulate`
## and draws it as an additive quad (`additive_material()`).
##
## - `aura(op_type)`: the picture an operator throws when it acts, one per
##   `GameTypes.OpType`, the way the landing page draws them:
##   Kin (ADDER) gathers: soft drops on two rings, brighter towards the centre.
##   Tide (SUBTRACTOR) pulls back: curved streaks that bend in to the centre.
##   Echo (MULTIPLIER) rings: three concentric rings, fainter outwards.
##   Prism (DIVIDER) splits: narrow rays from the centre.
##   An unknown type gets `halo()`.
## - `halo()`: a soft radial falloff for particles and Emitters.
##
## Every texture is made once on the CPU with `Image.set_pixel` (never in a
## shader), cached in a static Dictionary, and has alpha exactly 0 on every
## border pixel and no hard edge: all shapes are multiplied by `_edge()`,
## which reaches 0 well inside the border.

const GameTypes := preload("res://src/systems/game_types.gd")

## Side of every texture, in pixels. At most 128 for phones (spec 13).
const SIZE: int = 128

## Radius, as a share of half the side, where every shape has faded to 0.
const EDGE_END: float = 0.94
## Radius where the fade starts.
const EDGE_START: float = 0.70

const HALO_KEY: int = -1

static var _cache: Dictionary = {}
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
	var image: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var half: float = SIZE * 0.5
	for y: int in SIZE:
		for x: int in SIZE:
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = 0.0
			match key:
				GameTypes.OpType.ADDER:
					a = _kin(dx, dy, d)
				GameTypes.OpType.SUBTRACTOR:
					a = _tide(dx, dy, d)
				GameTypes.OpType.MULTIPLIER:
					a = _echo(d)
				GameTypes.OpType.DIVIDER:
					a = _prism(dx, dy, d)
				_:
					a = pow(maxf(0.0, 1.0 - d), 2.0)
			a = clampf(a, 0.0, 1.0) * _edge(d)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return image


## 1 inside, easing to exactly 0 at EDGE_END, 0 beyond.
static func _edge(d: float) -> float:
	return 1.0 - smoothstep(EDGE_START, EDGE_END, d)


static func _gauss(distance: float, width: float) -> float:
	return exp(-(distance * distance) / (2.0 * width * width))


## Angle difference wrapped to -PI..PI.
static func _angle_diff(a: float, b: float) -> float:
	return wrapf(a - b, -PI, PI)


## Kin: eight drops on an outer ring (dim) and four on an inner ring
## (brighter), over a faint core, so the light reads as gathering inwards.
static func _kin(dx: float, dy: float, d: float) -> float:
	var total: float = 0.25 * _gauss(d, 0.14)
	for i: int in 8:
		var ang: float = TAU * float(i) / 8.0 + PI / 8.0
		var p: Vector2 = Vector2(cos(ang), sin(ang)) * 0.64
		total += 0.55 * _gauss(Vector2(dx, dy).distance_to(p), 0.085)
	for i: int in 4:
		var ang: float = TAU * float(i) / 4.0
		var p: Vector2 = Vector2(cos(ang), sin(ang)) * 0.36
		total += 0.95 * _gauss(Vector2(dx, dy).distance_to(p), 0.075)
	return total


## Tide: five curved streaks; each bends round as it nears the centre, and
## its tail is dim at the rim and bright at the head near the middle.
static func _tide(dx: float, dy: float, d: float) -> float:
	if d < 0.1:
		return 0.0
	var ang: float = atan2(dy, dx)
	var total: float = 0.0
	var bend: float = 2.4 * (1.0 - d)
	for i: int in 5:
		var arm: float = TAU * float(i) / 5.0 + bend
		var across: float = _angle_diff(ang, arm) * d
		total = maxf(total, _gauss(across, 0.045) * (0.35 + 0.65 * (1.0 - d)))
	var head: float = smoothstep(0.1, 0.22, d)
	return total * head


## Echo: three rings, fainter and a little thinner as they go out.
static func _echo(d: float) -> float:
	return 0.95 * _gauss(d - 0.26, 0.035) \
		+ 0.75 * _gauss(d - 0.5, 0.032) \
		+ 0.55 * _gauss(d - 0.74, 0.03)


## Prism: seven narrow rays that start at the centre and widen slightly.
static func _prism(dx: float, dy: float, d: float) -> float:
	var ang: float = atan2(dy, dx)
	var total: float = 0.0
	for i: int in 7:
		var arm: float = TAU * float(i) / 7.0 - PI / 2.0
		var across: float = _angle_diff(ang, arm) * d
		var width: float = 0.018 + 0.03 * d
		total = maxf(total, _gauss(across, width) * (1.0 - 0.55 * d))
	var core: float = 0.6 * _gauss(d, 0.07)
	return maxf(total, core)
