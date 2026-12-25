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
## Making a tile costs about a third of a second at 1x, four times that at 2x
## and nine times at 3x, too long for a frame. So the tiles of 1x, 2x and 3x
## are BAKED: grain_220.png, grain_440.png, grain_660.png and stats.json,
## written by `bake()` (run screens/look_showcase/bake_grain.gd). The game
## reads them from BAKED_DIR (assets/look/grain/), where the PNGs use the
## "image" importer: an Image resource holding the PNG's own bytes, so no
## compression, no mipmaps and no alpha-border fix touch the premultiplied
## values, and the export carries them (the Web preset's include filter adds
## stats.json; it leaves the 3x tile out, since its page tells the engine at
## most 2 pixels a point). SMALL FILES (audit 2026-12-22): noise cannot be packed, and
## with every shade the three files were 1954 KB, a third of the game's
## download. So white and black specks have STEPS (16) even steps of
## strength, which leaves the light a tile adds and takes as it was (within
## 1%), and the files are palette PNGs (`palette_png()`, one byte a texel
## before packing): 390 KB together. The bake tool also writes a copy into the showcase's own
## grain folder (with a .gdignore: plain PNGs to open from Finder).
## `baked_image()` takes the imported Image when there is one, else reads the
## PNG as a plain file; both are lossless.
##
## `request(dpr)` is what a frame calls: the cached texture, else the baked
## one (read once, a few milliseconds), else null while a worker thread
## (WorkerThreadPool) makes it; a later call returns it once it is ready, so
## the caller eases the grain in then. `tile(dpr)` makes it at once (the bake
## tool). Tiles are premultiplied RGBA, to be drawn at 0.42. `stats(dpr)`
## gives what one adds at 0.42, or {} while it is not made: {"lift": mean
## brightness added to black, "peak": the brightest speck on black, "dark":
## mean share of light taken from white}. No scene tree, no autoloads, no
## random numbers beyond the specification's own generator.

const TILE: int = 220
const OPACITY: float = 0.42

const _BSIZE: int = 0x100
const _BM: int = 0xff
const _PERLIN_N: int = 0x1000
const _RAND_M: int = 2147483647
const _RAND_A: int = 16807
const _RAND_Q: int = 127773
const _RAND_R: int = 2836

const BAKED_DIR: String = "res://assets/look/grain/"
const BAKED_SIDES: Array[int] = [220, 440, 660]
## Shades of a speck, clear and full included (SMALL FILES in the header).
const STEPS: int = 16

## Texel count -> ImageTexture, texel count -> stats, and texel count ->
## [task id, result Array] of a tile being made on a worker thread.
static var _textures: Dictionary = {}
static var _stats: Dictionary = {}
static var _pending: Dictionary = {}
static var _baked_stats: Dictionary = {}
static var _baked_read: bool = false


## The side of the tile in texels (= window pixels) at `dpr` window pixels
## per CSS pixel.
static func texels(dpr: float = 1.0) -> int:
	return maxi(roundi(float(TILE) * maxf(dpr, 0.25)), 8)


## The tile at once: cached, baked, or made now (blocking).
static func tile(dpr: float = 1.0) -> Texture2D:
	var side: int = texels(dpr)
	if not _textures.has(side) and not _load_baked(side):
		_keep(side, _make(side))
	return _textures[side]


## The tile without blocking: cached or baked, else null while a worker
## thread makes it (ask again in a later frame).
static func request(dpr: float = 1.0) -> Texture2D:
	var side: int = texels(dpr)
	if _textures.has(side) or _load_baked(side):
		return _textures[side]
	if not _pending.has(side):
		var result: Array = []
		var task: int = WorkerThreadPool.add_task(func() -> void: result.append(_make(side)), false, "film grain tile")
		_pending[side] = [task, result]
		return null
	var job: Array = _pending[side]
	if not WorkerThreadPool.is_task_completed(job[0]):
		return null
	WorkerThreadPool.wait_for_task_completion(job[0])
	_pending.erase(side)
	_keep(side, job[1][0])
	return _textures[side]


static func is_baked(dpr: float = 1.0) -> bool:
	return ResourceLoader.exists(_baked_path(texels(dpr))) or FileAccess.file_exists(_baked_path(texels(dpr)))


static func stats(dpr: float = 1.0) -> Dictionary:
	return _stats.get(texels(dpr), {})


## Writes the baked tiles and their stats into `dir` (an absolute or res://
## folder). Returns the first error, or OK.
static func bake(dir: String = BAKED_DIR) -> Error:
	var all: Dictionary = {}
	for side: int in BAKED_SIDES:
		var made: Dictionary = _make(side)
		var tile_file: FileAccess = FileAccess.open(dir.path_join("grain_%d.png" % side), FileAccess.WRITE)
		if tile_file == null:
			return FileAccess.get_open_error()
		tile_file.store_buffer(palette_png(made["image"]))
		tile_file.close()
		all[str(side)] = made["stats"]
	var file: FileAccess = FileAccess.open(dir.path_join("stats.json"), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(all, "\t") + "\n")
	file.close()
	return OK


## `image` (RGBA8, at most 256 different colours) as the bytes of a palette
## PNG with alpha. Godot's own save_png() writes four bytes a texel, which
## for noise packs to three times the size. Empty when there are more colours.
static func palette_png(image: Image) -> PackedByteArray:
	var side: Vector2i = image.get_size()
	var texels_in: PackedInt32Array = image.get_data().to_int32_array()
	var index_of: Dictionary[int, int] = {}
	var palette: PackedByteArray = PackedByteArray()
	var alphas: PackedByteArray = PackedByteArray()
	var rows: PackedByteArray = PackedByteArray()
	rows.resize((side.x + 1) * side.y)
	for y: int in side.y:
		for x: int in side.x:
			var texel: int = texels_in[y * side.x + x]
			if not index_of.has(texel):
				if index_of.size() == 256:
					return PackedByteArray()
				index_of[texel] = index_of.size()
				for shift: int in [0, 8, 16]:
					palette.append((texel >> shift) & 0xff)
				alphas.append((texel >> 24) & 0xff)
			# Each row starts with its filter byte, 0: none.
			rows[y * (side.x + 1) + x + 1] = index_of[texel]
	var head: PackedByteArray = PackedByteArray()
	head.resize(13)
	_put_big_endian(head, 0, side.x)
	_put_big_endian(head, 4, side.y)
	head[8] = 8
	head[9] = 3
	var out: PackedByteArray = PackedByteArray([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])
	out.append_array(_png_chunk("IHDR", head))
	out.append_array(_png_chunk("PLTE", palette))
	out.append_array(_png_chunk("tRNS", alphas))
	# COMPRESSION_DEFLATE is a zlib stream, as IDAT wants it.
	out.append_array(_png_chunk("IDAT", rows.compress(FileAccess.COMPRESSION_DEFLATE)))
	out.append_array(_png_chunk("IEND", PackedByteArray()))
	return out


static func _png_chunk(type: String, data: PackedByteArray) -> PackedByteArray:
	var body: PackedByteArray = type.to_ascii_buffer()
	body.append_array(data)
	var crc: int = 0xffffffff
	for byte: int in body:
		crc ^= byte
		for bit: int in 8:
			crc = (crc >> 1) ^ (0xedb88320 if crc & 1 else 0)
	var out: PackedByteArray = PackedByteArray()
	out.resize(4)
	_put_big_endian(out, 0, data.size())
	out.append_array(body)
	out.resize(out.size() + 4)
	_put_big_endian(out, out.size() - 4, crc ^ 0xffffffff)
	return out


static func _put_big_endian(bytes: PackedByteArray, at: int, value: int) -> void:
	for i: int in 4:
		bytes[at + i] = (value >> (24 - 8 * i)) & 0xff


## The image a bake wrote for `side` in `dir`: the imported Image resource
## when the folder is imported (BAKED_DIR), else the PNG read as a plain file
## (the showcase's copy, or a fresh bake not yet imported); null if none.
static func baked_image(side: int, dir: String = BAKED_DIR) -> Image:
	var path: String = _baked_path(side, dir)
	var image: Image = null
	if ResourceLoader.exists(path, "Image"):
		var loaded: Image = load(path) as Image
		if loaded != null:
			image = loaded.duplicate() as Image
	if image == null:
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			return null
		image = Image.new()
		if image.load_png_from_buffer(bytes) != OK:
			return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image


static func _baked_path(side: int, dir: String = BAKED_DIR) -> String:
	return dir.path_join("grain_%d.png" % side)


static func _load_baked(side: int) -> bool:
	if not _baked_read:
		_baked_read = true
		var text: String = FileAccess.get_file_as_string(BAKED_DIR.path_join("stats.json"))
		var parsed: Variant = JSON.parse_string(text) if text != "" else null
		if parsed is Dictionary:
			_baked_stats = parsed
	if not _baked_stats.has(str(side)):
		return false
	var image: Image = baked_image(side)
	if image == null or image.get_width() != side:
		return false
	_keep(side, {"image": image, "stats": _baked_stats[str(side)]})
	return true


static func _keep(side: int, made: Dictionary) -> void:
	_textures[side] = ImageTexture.create_from_image(made["image"])
	_stats[side] = made["stats"]


## Makes one tile: {"image": Image, "stats": Dictionary}. Touches no shared
## state, so a worker thread may run it.
static func _make(side: int) -> Dictionary:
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
			# SMALL FILES: STEPS even shades. value never passes alpha.
			var last: float = float(STEPS - 1)
			var value: float = roundf(white * (1.0 - black) * last) / last
			var alpha: float = roundf((1.0 - (1.0 - white) * (1.0 - black)) * last) / last
			image.set_pixel(x, y, Color(value, value, value, alpha))
			lift += value * OPACITY
			peak = maxf(peak, value * OPACITY)
			taken += (alpha - value) * OPACITY
	var count: float = float(side * side)
	return {"image": image, "stats": {"lift": lift / count, "peak": peak, "dark": taken / count}}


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
