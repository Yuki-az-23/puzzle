extends RefCounted
## FilmGrain: the landing page's fixed grain layer, remade on the CPU.
##
## The page's `.grain` (docs/landing/index.html 78-81) is a 220 x 220 SVG tile
## of two feTurbulence fractal-noise layers: white specks with alpha
## 1.7 n - 0.78 (base frequency 0.85, 2 octaves, seed 0) and over them black
## specks with alpha 0.92 - 2 n (base frequency 0.8, 2 octaves, seed 5), both
## stitched so the tile repeats. This script follows the SVG specification's
## reference code for feTurbulence (the lattice, its random numbers, noise2,
## the stitching), so the specks have the page's statistics; the exact
## pattern may differ from a browser's by its sampling offset.
##
## A browser draws the SVG at the screen's own resolution: on a 2x display
## the noise is worked out for every device pixel, not for every CSS pixel
## and then doubled. So `tile(dpr)` makes the tile at round(220 * dpr) texels
## (`texels(dpr)`), each texel the noise at its own place in the 220 units,
## to be drawn one texel per window pixel (film_overlay.gdshader does, with
## nearest sampling). A speck is then one window pixel on any display.
##
## `tile(dpr)` returns the cached texture of that size (made once: about a
## third of a second at 1x, four times that at 2x): premultiplied RGBA, to be
## drawn at 0.42. `stats(dpr)` gives what it adds at 0.42: {"lift": mean
## brightness added to black, "peak": the brightest speck on black, "dark":
## mean share of light taken from white}. Pure: no scene tree, no autoloads,
## no random numbers beyond the specification's own generator.

const TILE: int = 220
const OPACITY: float = 0.42

const _BSIZE: int = 0x100
const _BM: int = 0xff
const _PERLIN_N: int = 0x1000
const _RAND_M: int = 2147483647
const _RAND_A: int = 16807
const _RAND_Q: int = 127773
const _RAND_R: int = 2836

## Texel count -> ImageTexture, and texel count -> stats.
static var _textures: Dictionary = {}
static var _stats: Dictionary = {}


## The side of the tile in texels (= window pixels) at `dpr` window pixels
## per CSS pixel.
static func texels(dpr: float = 1.0) -> int:
	return maxi(roundi(float(TILE) * maxf(dpr, 0.25)), 8)


static func tile(dpr: float = 1.0) -> Texture2D:
	var side: int = texels(dpr)
	if not _textures.has(side):
		_textures[side] = ImageTexture.create_from_image(_make(side))
	return _textures[side]


static func stats(dpr: float = 1.0) -> Dictionary:
	tile(dpr)
	return _stats[texels(dpr)]


static func _make(side: int) -> Image:
	var light: PackedFloat32Array = _layer(0, 0.85, side)
	var dark: PackedFloat32Array = _layer(5, 0.8, side)
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	var lift: float = 0.0
	var peak: float = 0.0
	var taken: float = 0.0
	for y: int in side:
		for x: int in side:
			var index: int = y * side + x
			var white: float = clampf(1.7 * light[index] - 0.78, 0.0, 1.0)
			var black: float = clampf(0.92 - 2.0 * dark[index], 0.0, 1.0)
			var value: float = white * (1.0 - black)
			var alpha: float = 1.0 - (1.0 - white) * (1.0 - black)
			image.set_pixel(x, y, Color(value, value, value, alpha))
			lift += value * OPACITY
			peak = maxf(peak, value * OPACITY)
			taken += (alpha - value) * OPACITY
	var count: float = float(side * side)
	_stats[side] = {"lift": lift / count, "peak": peak, "dark": taken / count}
	return image


## One fractal-noise layer of the tile: the red channel of
## feTurbulence type=fractalNoise numOctaves=2 stitchTiles=stitch, 0..1,
## sampled at `side` x `side` points spread evenly over the 220 units.
static func _layer(svg_seed: int, base_frequency: float, side: int) -> PackedFloat32Array:
	var lattice: PackedInt32Array = PackedInt32Array()
	lattice.resize(_BSIZE + _BSIZE + 2)
	var grad_x: PackedFloat32Array = PackedFloat32Array()
	var grad_y: PackedFloat32Array = PackedFloat32Array()
	grad_x.resize(_BSIZE + _BSIZE + 2)
	grad_y.resize(_BSIZE + _BSIZE + 2)
	var state: int = _setup_seed(svg_seed)
	# The specification fills four colour channels in turn from one random
	# stream; only the first (red) is used here, but the stream must still
	# run through all four before the lattice is shuffled.
	for channel: int in 4:
		for i: int in _BSIZE:
			lattice[i] = i
			state = _random(state)
			var gx: float = float((state % (_BSIZE + _BSIZE)) - _BSIZE) / float(_BSIZE)
			state = _random(state)
			var gy: float = float((state % (_BSIZE + _BSIZE)) - _BSIZE) / float(_BSIZE)
			if channel == 0:
				var length: float = sqrt(gx * gx + gy * gy)
				grad_x[i] = gx / length if length > 0.0 else 0.0
				grad_y[i] = gy / length if length > 0.0 else 0.0
	var i: int = _BSIZE - 1
	while i > 0:
		var kept: int = lattice[i]
		state = _random(state)
		var j: int = state % _BSIZE
		lattice[i] = lattice[j]
		lattice[j] = kept
		i -= 1
	for k: int in _BSIZE + 2:
		lattice[_BSIZE + k] = lattice[k]
		grad_x[_BSIZE + k] = grad_x[k]
		grad_y[_BSIZE + k] = grad_y[k]

	# Stitching: the frequency becomes a whole number of lattice cells per tile.
	var freq: float = base_frequency
	var lo: float = floorf(float(TILE) * freq) / float(TILE)
	var hi: float = ceilf(float(TILE) * freq) / float(TILE)
	if lo > 0.0:
		freq = lo if freq / lo < hi / freq else hi
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(side * side)
	var unit: float = float(TILE) / float(side)
	for y: int in side:
		for x: int in side:
			var total: float = 0.0
			var vx: float = float(x) * unit * freq
			var vy: float = float(y) * unit * freq
			var ratio: float = 1.0
			var width: int = int(float(TILE) * freq + 0.5)
			var wrap: int = _PERLIN_N + width
			for octave: int in 2:
				total += _noise2(lattice, grad_x, grad_y, vx, vy, width, wrap) / ratio
				vx *= 2.0
				vy *= 2.0
				ratio *= 2.0
				width *= 2
				wrap = 2 * wrap - _PERLIN_N
			out[y * side + x] = clampf((total + 1.0) * 0.5, 0.0, 1.0)
	return out


static func _noise2(lattice: PackedInt32Array, grad_x: PackedFloat32Array, grad_y: PackedFloat32Array,
		vx: float, vy: float, width: int, wrap: int) -> float:
	var t: float = vx + float(_PERLIN_N)
	var bx0: int = int(t)
	var bx1: int = bx0 + 1
	var rx0: float = t - float(int(t))
	var rx1: float = rx0 - 1.0
	t = vy + float(_PERLIN_N)
	var by0: int = int(t)
	var by1: int = by0 + 1
	var ry0: float = t - float(int(t))
	var ry1: float = ry0 - 1.0
	if bx0 >= wrap:
		bx0 -= width
	if bx1 >= wrap:
		bx1 -= width
	if by0 >= wrap:
		by0 -= width
	if by1 >= wrap:
		by1 -= width
	bx0 &= _BM
	bx1 &= _BM
	by0 &= _BM
	by1 &= _BM
	var i: int = lattice[bx0]
	var j: int = lattice[bx1]
	var b00: int = lattice[i + by0]
	var b10: int = lattice[j + by0]
	var b01: int = lattice[i + by1]
	var b11: int = lattice[j + by1]
	var sx: float = rx0 * rx0 * (3.0 - 2.0 * rx0)
	var sy: float = ry0 * ry0 * (3.0 - 2.0 * ry0)
	var u: float = rx0 * grad_x[b00] + ry0 * grad_y[b00]
	var v: float = rx1 * grad_x[b10] + ry0 * grad_y[b10]
	var a: float = lerpf(u, v, sx)
	u = rx0 * grad_x[b01] + ry1 * grad_y[b01]
	v = rx1 * grad_x[b11] + ry1 * grad_y[b11]
	var b: float = lerpf(u, v, sx)
	return lerpf(a, b, sy)


static func _setup_seed(svg_seed: int) -> int:
	var value: int = svg_seed
	if value <= 0:
		value = -(value % (_RAND_M - 1)) + 1
	if value > _RAND_M - 1:
		value = _RAND_M - 1
	return value


static func _random(state: int) -> int:
	var result: int = _RAND_A * (state % _RAND_Q) - _RAND_R * (state / _RAND_Q)
	if result <= 0:
		result += _RAND_M
	return result
