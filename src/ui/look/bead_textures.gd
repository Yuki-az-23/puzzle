extends RefCounted
## BeadTextures: the one atlas every glass bead is drawn from (spec 15.33).
##
## A particle outside high contrast is a glass bead: a few textured quads
## from this atlas, tinted by the vertex colour, so the colour-blind modes
## need no second atlas. No shader, no loop. The atlas is the committed file
## assets/look/beads.png (PATH), written by `bake()` (run
## screens/make_bead_atlas.gd); baking 41 tiles at start would cost seconds
## on a phone. tests/unit/test_bead_textures.gd bakes some tiles again and
## compares them with the file, so this code and the file cannot drift:
## after ANY change to the baking below, run the tool and commit the PNG.
##
## THE TILES. Per shape (SHAPES: the silhouettes of Particle.shape_points(),
## kept here as numbers because particle.gd preloads this script; a test
## compares them), with the corners rounded as `corner_radius()` says:
##
##   Part.BODY    a grey ramp from top to bottom (BODY_STOPS), alpha = the
##                silhouette. Tint: the particle colour.
##   Part.SHEEN   the bead's light: a white sheen top left, a warm tint top
##                right, light caught at the bottom edge, and a thin light
##                rim on the silhouette's edge. Its own colours: draw it
##                white, with the bead's alpha.
##   Part.RING    the silhouette as a thin white line (RING_TEXELS wide,
##                inside the silhouette's edge). For the additive rings, and
##                as the 1 px rim of a bead too small for its sheen.
##   Part.RIM     the silhouette as a heavier white line (Dense): RIM_WIDTH
##                of the radius, so 0.13 r when the quad is drawn RIM_SCALE
##                (1.3) times the bead's size.
##   Part.FACETS  white lines from each corner 0.7 of the way in, and a
##                second edge at FACETS_EDGE (1.26) r (Refined). Tint pale.
##
## and one shared tile, the HALO: the falloff of LightTextures.halo(), so
## halos and rings share one texture and one additive batch.
##
## TWO SIZES, NO MIPMAPS. A mipmap filter belongs to the canvas item that
## draws, and icons are drawn on other scripts' canvases, which filter
## linearly. So every tile is in the atlas twice: BIG (128 px, 8 clear
## texels inside its edge) for a drawn radius of SMALL_BELOW (12 px) and
## more, SMALL (32 px, 2 clear texels) below. `tile(shape, part, radius_px)`
## picks and returns the UV rect.
##
## SIZES. In every tile the particle's centre is the tile's centre. A quad
## that shows a whole tile with the shape at radius r has the half side
## r x `half_side(part)`: the same number for both tile sizes (1.3 r of
## room plus the gutter; the facets' outer edge needs 1.7 r).
##
## LAYOUT (ATLAS_SIZE 704 x 512): big tiles in five columns (one per part)
## and four rows (one per shape); a 64 px strip on the right with the small
## tiles in two columns (part x shape, row by row) and the halo under them.
##
## LOADING follows FilmGrain.baked_image(): the PNG uses the "image"
## importer (the PNG's own bytes: no compression, no mipmaps, no alpha
## border fix), `read_image()` takes the imported Image when there is one,
## else reads the PNG as a plain file (.godot/ is git-ignored, so a fresh
## checkout has no import), and `texture()` makes ONE ImageTexture from it
## and returns that object every time. Should the file be missing, the atlas
## is baked on the spot (slow, with a warning) rather than leaving every
## particle invisible. Straight (not premultiplied) alpha.
##
## No scene tree, no autoloads, no random numbers, no clock.

const PATH: String = "res://assets/look/beads.png"

enum Part { BODY, SHEEN, RING, RIM, FACETS }
const PART_COUNT: int = 5

## The row order of the atlas. An unknown shape gets the circle.
const SHAPES: Array[StringName] = [&"circle", &"square", &"triangle", &"diamond"]

const ATLAS_SIZE: Vector2i = Vector2i(704, 512)
const BIG: int = 128
const SMALL: int = 32
const BIG_GUTTER: int = 8
const SMALL_GUTTER: int = 2
const HALO_SIZE: int = 64
## A drawn radius under this many pixels uses the small tiles.
const SMALL_BELOW: float = 12.0

## Shape radii from a tile's centre to the start of its gutter.
const ROOM: float = 1.3
const ROOM_FACETS: float = 1.7

## The BODY ramp: [position 0..1 from 1.2 r above the centre to 1.2 r under
## it, grey].
const BODY_STOPS: Array[Vector2] = [
	Vector2(0.0, 1.0), Vector2(0.2, 0.88), Vector2(0.42, 0.62), Vector2(0.68, 0.40), Vector2(1.0, 0.22),
]
## The light rim of SHEEN: its width as a share of the radius (at least
## RIM_LIGHT_MIN texels) and its alpha down the bead.
const RIM_LIGHT_WIDTH: float = 0.07
const RIM_LIGHT_MIN: float = 1.0
const RIM_LIGHT_STOPS: Array[Vector2] = [Vector2(0.0, 0.85), Vector2(0.5, 0.22), Vector2(1.0, 0.34)]
## The sheen spot (top left): centre and reach in radii, alpha stops.
const SHEEN_AT: Vector2 = Vector2(-0.34, -0.52)
const SHEEN_REACH: float = 0.8
const SHEEN_STOPS: Array[Vector2] = [Vector2(0.0, 0.85), Vector2(0.35, 0.3), Vector2(1.0, 0.0)]
## The warm tint (top right).
const WARM_AT: Vector2 = Vector2(0.6, -0.28)
const WARM_REACH: float = 0.7
const WARM_COLOR: Color = Color(1.0, 0.886, 0.588)
const WARM_ALPHA: float = 0.5
## Light caught at the bottom edge: from 0.45 r under the centre (0) to
## 1.15 r under it (BOTTOM_ALPHA). The mock tints it with the particle
## colour at 0.42; here it is white, so it is weaker.
const BOTTOM_FROM: float = 0.45
const BOTTOM_TO: float = 1.15
const BOTTOM_ALPHA: float = 0.2

## Width of the RING line in texels: [big, small].
const RING_TEXELS: Array[float] = [2.5, 1.5]
## The Dense rim: its width in the tile as a share of the radius (at least
## RIM_MIN texels), and how much larger than the bead its quad is drawn.
const RIM_WIDTH: float = 0.10
const RIM_MIN: float = 1.5
const RIM_SCALE: float = 1.3
## Refined: the facet lines start at FACETS_FROM of the way to each corner
## and end at FACETS_TO; the second edge is the shape at FACETS_EDGE radii.
const FACETS_FROM: float = 0.92
const FACETS_TO: float = 0.276
const FACETS_LINE: float = 0.06
const FACETS_EDGE: float = 1.26
const FACETS_EDGE_LINE: float = 0.07
const FACETS_EDGE_CORNER: float = 0.18
const FACETS_ALPHA: float = 0.85
const FACETS_MIN: float = 1.0

## The halo's falloff, as LightTextures: (1 - d)^2, eased to 0 between
## these shares of the half side.
const HALO_EDGE_START: float = 0.70
const HALO_EDGE_END: float = 0.94

static var _texture: ImageTexture = null


# ---------------------------------------------------------------------------
# LAYOUT
# ---------------------------------------------------------------------------

## The texel rect of a tile.
static func tile_rect(shape: StringName, part: int, small: bool) -> Rect2i:
	var row: int = maxi(SHAPES.find(shape), 0)
	var column: int = clampi(part, 0, PART_COUNT - 1)
	if not small:
		return Rect2i(column * BIG, row * BIG, BIG, BIG)
	var index: int = row * PART_COUNT + column
	return Rect2i(PART_COUNT * BIG + (index % 2) * SMALL, (index / 2) * SMALL, SMALL, SMALL)


## The texel rect of the shared halo tile.
static func halo_rect() -> Rect2i:
	return Rect2i(PART_COUNT * BIG, SHAPES.size() * PART_COUNT / 2 * SMALL, HALO_SIZE, HALO_SIZE)


## A texel rect as a UV rect (0..1 of the atlas).
static func uv(rect: Rect2i) -> Rect2:
	var size: Vector2 = Vector2(ATLAS_SIZE)
	return Rect2(Vector2(rect.position) / size, Vector2(rect.size) / size)


## The UV rect of the tile to draw `part` of `shape` with at a radius of
## `radius_px` pixels: the big tile from SMALL_BELOW up, else the small one.
static func tile(shape: StringName, part: int, radius_px: float) -> Rect2:
	return uv(tile_rect(shape, part, radius_px < SMALL_BELOW))


static func halo_uv() -> Rect2:
	return uv(halo_rect())


## Clear texels inside a tile's edge.
static func gutter(small: bool) -> int:
	return SMALL_GUTTER if small else BIG_GUTTER


## Half the side of the quad that shows a whole tile of `part`, for a shape
## of radius 1 (multiply by the radius). The same for both tile sizes.
static func half_side(part: int) -> float:
	var room: float = ROOM_FACETS if part == Part.FACETS else ROOM
	return room * float(BIG) / float(BIG - 2 * BIG_GUTTER)


## The corner radius of a shape's silhouette, as a share of its radius.
static func corner_radius(shape: StringName, small: bool) -> float:
	if shape == &"circle" or not SHAPES.has(shape):
		return 0.0
	if small:
		return 0.14
	match shape:
		&"square":
			return 0.30
		&"triangle":
			return 0.18
	return 0.22


## The corners of a shape of radius 1 around the origin, y down: the points
## of Particle.shape_points(). Empty for the circle.
static func shape_points(shape: StringName) -> PackedVector2Array:
	match shape:
		&"square":
			return PackedVector2Array([Vector2(-0.86, -0.86), Vector2(0.86, -0.86), Vector2(0.86, 0.86), Vector2(-0.86, 0.86)])
		&"triangle":
			return PackedVector2Array([Vector2(0.0, -1.2), Vector2(1.05, 0.62), Vector2(-1.05, 0.62)])
		&"diamond":
			return PackedVector2Array([Vector2(0.0, -1.15), Vector2(1.05, 0.0), Vector2(0.0, 1.15), Vector2(-1.05, 0.0)])
	return PackedVector2Array()


# ---------------------------------------------------------------------------
# LOADING
# ---------------------------------------------------------------------------

## The atlas as one texture: the same object every time.
static func texture() -> Texture2D:
	if _texture == null:
		var image: Image = read_image()
		if image == null or image.get_size() != ATLAS_SIZE:
			push_warning("BeadTextures: %s is missing or has another size; baking it now" % PATH)
			image = bake()
		_texture = ImageTexture.create_from_image(image)
	return _texture


## The committed atlas as an RGBA8 Image, or null if it cannot be read: the
## imported Image when there is one (and `use_import`), else the PNG read as
## a plain file. Both are lossless.
static func read_image(use_import: bool = true) -> Image:
	var image: Image = null
	if use_import and ResourceLoader.exists(PATH, "Image"):
		var loaded: Image = load(PATH) as Image
		if loaded != null:
			image = loaded.duplicate() as Image
	if image == null:
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
		if bytes.is_empty():
			return null
		image = Image.new()
		if image.load_png_from_buffer(bytes) != OK:
			return null
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image


# ---------------------------------------------------------------------------
# BAKING (the tool and the test; never a frame)
# ---------------------------------------------------------------------------

## The whole atlas, made now (seconds).
static func bake() -> Image:
	var atlas: Image = Image.create_empty(ATLAS_SIZE.x, ATLAS_SIZE.y, false, Image.FORMAT_RGBA8)
	for shape: StringName in SHAPES:
		for part: int in PART_COUNT:
			for small: bool in [false, true]:
				var made: Image = bake_tile(shape, part, small)
				atlas.blit_rect(made, Rect2i(Vector2i.ZERO, made.get_size()), tile_rect(shape, part, small).position)
	atlas.blit_rect(bake_halo(), Rect2i(0, 0, HALO_SIZE, HALO_SIZE), halo_rect().position)
	return atlas


## Bakes the atlas and writes it to `path` (absolute or res://).
static func bake_to(path: String = PATH) -> Error:
	return bake().save_png(path)


static func bake_halo() -> Image:
	var data: PackedByteArray = PackedByteArray()
	data.resize(HALO_SIZE * HALO_SIZE * 4)
	data.fill(255)
	var half: float = float(HALO_SIZE) * 0.5
	for y: int in HALO_SIZE:
		for x: int in HALO_SIZE:
			var d: float = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var a: float = pow(maxf(0.0, 1.0 - d), 2.0) * (1.0 - smoothstep(HALO_EDGE_START, HALO_EDGE_END, d))
			data[(y * HALO_SIZE + x) * 4 + 3] = roundi(clampf(a, 0.0, 1.0) * 255.0)
	return Image.create_from_data(HALO_SIZE, HALO_SIZE, false, Image.FORMAT_RGBA8, data)


## One tile, made now.
static func bake_tile(shape: StringName, part: int, small: bool) -> Image:
	var side: int = SMALL if small else BIG
	var clear: int = gutter(small)
	var half: float = float(side) * 0.5
	# Texels per shape radius.
	var r: float = half / half_side(part)
	var corner: float = corner_radius(shape, small)
	var core: PackedVector2Array = _inset(shape_points(shape), corner)
	var data: PackedByteArray = PackedByteArray()
	data.resize(side * side * 4)
	data.fill(0)

	# What the outline parts need once, not per texel.
	var edge_core: PackedVector2Array = PackedVector2Array()
	var edge_corner: float = 0.0
	var spokes: PackedVector2Array = PackedVector2Array()
	if part == Part.FACETS:
		edge_corner = minf(FACETS_EDGE_CORNER, corner) / FACETS_EDGE if corner > 0.0 else 0.0
		edge_core = _inset(shape_points(shape), edge_corner)
		spokes = shape_points(shape)
		if spokes.is_empty():
			for i: int in 6:
				var angle: float = TAU * float(i) / 6.0 - PI * 0.5
				spokes.append(Vector2(cos(angle), sin(angle)))

	for y: int in range(clear, side - clear):
		for x: int in range(clear, side - clear):
			var p: Vector2 = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half) / r
			# Signed distance to the silhouette, in texels (under 0 inside).
			var sd: float = _distance(core, corner, p) * r
			var down: float = clampf((p.y + 1.2) / 2.4, 0.0, 1.0)
			var texel: Color = Color(1.0, 1.0, 1.0, 0.0)
			match part:
				Part.BODY:
					var grey: float = _stops(BODY_STOPS, down)
					texel = Color(grey, grey, grey, clampf(0.5 - sd, 0.0, 1.0))
				Part.SHEEN:
					texel = _sheen(p, sd, down, r)
				Part.RING:
					var width: float = RING_TEXELS[1 if small else 0]
					texel.a = _line(sd + width * 0.5, width)
				Part.RIM:
					texel.a = _line(sd, maxf(RIM_WIDTH * r, RIM_MIN))
				Part.FACETS:
					var a: float = 0.0
					var line: float = maxf(FACETS_LINE * r, FACETS_MIN)
					for corner_at: Vector2 in spokes:
						var gap: float = _segment_distance(p, corner_at * FACETS_FROM, corner_at * FACETS_TO) * r
						a = maxf(a, clampf(line * 0.5 + 0.5 - gap, 0.0, 1.0))
					var outer: float = _distance(edge_core, edge_corner, p / FACETS_EDGE) * FACETS_EDGE * r
					a = maxf(a, _line(outer, maxf(FACETS_EDGE_LINE * r, FACETS_MIN)))
					texel.a = a * FACETS_ALPHA
			if texel.a <= 0.0:
				continue
			var at: int = (y * side + x) * 4
			data[at] = roundi(clampf(texel.r, 0.0, 1.0) * 255.0)
			data[at + 1] = roundi(clampf(texel.g, 0.0, 1.0) * 255.0)
			data[at + 2] = roundi(clampf(texel.b, 0.0, 1.0) * 255.0)
			data[at + 3] = roundi(clampf(texel.a, 0.0, 1.0) * 255.0)
	return Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, data)


## The SHEEN texel at `p` (radii from the centre): the sheen spot, the warm
## tint and the bottom light inside the silhouette, the light rim on its
## edge, laid over each other. Straight alpha.
static func _sheen(p: Vector2, sd: float, down: float, r: float) -> Color:
	var inside: float = clampf(0.5 - sd, 0.0, 1.0)
	var out: Color = Color(1.0, 1.0, 1.0, 0.0)
	out = _over(out, Color.WHITE, inside * _stops(SHEEN_STOPS, p.distance_to(SHEEN_AT) / SHEEN_REACH))
	out = _over(out, WARM_COLOR, inside * WARM_ALPHA * clampf(1.0 - p.distance_to(WARM_AT) / WARM_REACH, 0.0, 1.0))
	out = _over(out, Color.WHITE, inside * BOTTOM_ALPHA * clampf((p.y - BOTTOM_FROM) / (BOTTOM_TO - BOTTOM_FROM), 0.0, 1.0))
	out = _over(out, Color.WHITE, _line(sd, maxf(RIM_LIGHT_WIDTH * r, RIM_LIGHT_MIN)) * _stops(RIM_LIGHT_STOPS, down))
	return out


## `color` at `alpha` laid over `under` (straight alpha both).
static func _over(under: Color, color: Color, alpha: float) -> Color:
	var a: float = alpha + under.a * (1.0 - alpha)
	if a <= 0.0:
		return under
	var k: float = alpha / a
	return Color(lerpf(under.r, color.r, k), lerpf(under.g, color.g, k), lerpf(under.b, color.b, k), a)


## Coverage of a line `width` texels wide whose middle is `distance` texels
## away.
static func _line(distance: float, width: float) -> float:
	return clampf(width * 0.5 + 0.5 - absf(distance), 0.0, 1.0)


## The value of a list of [position, value] stops at `t`.
static func _stops(stops: Array[Vector2], t: float) -> float:
	if t <= stops[0].x:
		return stops[0].y
	for i: int in range(1, stops.size()):
		if t <= stops[i].x:
			return lerpf(stops[i - 1].y, stops[i].y, (t - stops[i - 1].x) / (stops[i].x - stops[i - 1].x))
	return stops[stops.size() - 1].y


## A convex polygon with every edge moved `amount` inwards. Rounding a
## polygon's corners with radius c is this polygon grown by c again.
static func _inset(points: PackedVector2Array, amount: float) -> PackedVector2Array:
	var count: int = points.size()
	if count < 3 or amount <= 0.0:
		return points
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in points:
		middle += point / float(count)
	var starts: PackedVector2Array = PackedVector2Array()
	var dirs: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var a: Vector2 = points[i]
		var dir: Vector2 = (points[(i + 1) % count] - a).normalized()
		var normal: Vector2 = Vector2(-dir.y, dir.x)
		if normal.dot(middle - a) < 0.0:
			normal = -normal
		starts.append(a + normal * amount)
		dirs.append(dir)
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in count:
		var before: int = (i + count - 1) % count
		var hit: Variant = Geometry2D.line_intersects_line(starts[before], dirs[before], starts[i], dirs[i])
		out.append(hit as Vector2 if hit != null else starts[i])
	return out


## Signed distance (in radii, under 0 inside) from `p` to a silhouette:
## `core` is its polygon inset by `corner` (empty: the unit circle).
static func _distance(core: PackedVector2Array, corner: float, p: Vector2) -> float:
	var count: int = core.size()
	if count < 3:
		return p.length() - 1.0
	var nearest: float = p.distance_squared_to(core[0])
	var inside: bool = false
	var j: int = count - 1
	for i: int in count:
		var edge: Vector2 = core[j] - core[i]
		var to_p: Vector2 = p - core[i]
		var along: Vector2 = to_p - edge * clampf(to_p.dot(edge) / edge.length_squared(), 0.0, 1.0)
		nearest = minf(nearest, along.length_squared())
		var above: bool = p.y >= core[i].y
		var below: bool = p.y < core[j].y
		var side: bool = edge.x * to_p.y > edge.y * to_p.x
		if (above and below and side) or (not above and not below and not side):
			inside = not inside
		j = i
	return (-sqrt(nearest) if inside else sqrt(nearest)) - corner


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var edge: Vector2 = b - a
	return p.distance_to(a + edge * clampf((p - a).dot(edge) / edge.length_squared(), 0.0, 1.0))
