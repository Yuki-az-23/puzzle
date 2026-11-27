extends "res://tests/test_base.gd"
## BeadTextures (spec 15.33): the one atlas every glass bead is drawn from.
## The layout (every tile inside the atlas, none on another, a clear border
## round each), what the tiles hold (the BODY ramp, closed RING and RIM
## outlines, the halo's falloff), that the committed file is what the code
## bakes, and how it is loaded (one texture, the plain file when there is no
## import).

const BeadTextures := preload("res://src/ui/look/bead_textures.gd")
const Particle := preload("res://src/particles/particle.gd")

const PARTS: Array[int] = [
	BeadTextures.Part.BODY, BeadTextures.Part.SHEEN, BeadTextures.Part.RING,
	BeadTextures.Part.RIM, BeadTextures.Part.FACETS,
]

static var _file: Image = null


func _atlas() -> Image:
	if _file == null:
		_file = BeadTextures.read_image()
	return _file


func _all_rects() -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	for shape: StringName in BeadTextures.SHAPES:
		for part: int in PARTS:
			rects.append(BeadTextures.tile_rect(shape, part, false))
			rects.append(BeadTextures.tile_rect(shape, part, true))
	rects.append(BeadTextures.halo_rect())
	return rects


func test_every_tile_is_inside_the_atlas_and_none_overlap() -> void:
	var rects: Array[Rect2i] = _all_rects()
	assert_eq(rects.size(), 41, "20 big tiles, 20 small tiles and the halo")
	var whole: Rect2i = Rect2i(Vector2i.ZERO, BeadTextures.ATLAS_SIZE)
	assert_eq(BeadTextures.ATLAS_SIZE, Vector2i(704, 512))
	for i: int in rects.size():
		assert_true(whole.encloses(rects[i]), "%s is inside the atlas" % rects[i])
		assert_true(rects[i].size.x == rects[i].size.y and rects[i].size.x > 0, "%s is a square" % rects[i])
		for j: int in range(i + 1, rects.size()):
			assert_false(rects[i].intersects(rects[j]), "%s and %s overlap" % [rects[i], rects[j]])
	assert_eq(BeadTextures.tile_rect(&"circle", BeadTextures.Part.BODY, false).size, Vector2i(128, 128))
	assert_eq(BeadTextures.tile_rect(&"circle", BeadTextures.Part.BODY, true).size, Vector2i(32, 32))


func test_an_unknown_shape_gets_the_circle() -> void:
	assert_eq(BeadTextures.tile_rect(&"hexagon", BeadTextures.Part.RING, false),
		BeadTextures.tile_rect(&"circle", BeadTextures.Part.RING, false))


func test_the_file_is_the_atlas() -> void:
	var image: Image = _atlas()
	assert_not_null(image, "assets/look/beads.png was read")
	if image == null:
		return
	assert_eq(image.get_size(), BeadTextures.ATLAS_SIZE)
	assert_eq(image.get_format(), Image.FORMAT_RGBA8)
	assert_false(image.has_mipmaps(), "no mipmaps: the two tile sizes do that job")


func test_every_tile_border_is_clear() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for rect: Rect2i in _all_rects():
		var worst: float = 0.0
		for i: int in rect.size.x:
			worst = maxf(worst, image.get_pixel(rect.position.x + i, rect.position.y).a)
			worst = maxf(worst, image.get_pixel(rect.position.x + i, rect.end.y - 1).a)
			worst = maxf(worst, image.get_pixel(rect.position.x, rect.position.y + i).a)
			worst = maxf(worst, image.get_pixel(rect.end.x - 1, rect.position.y + i).a)
		assert_eq(worst, 0.0, "alpha on the border of %s" % rect)


# The gutter: 8 clear texels inside a big tile, 2 inside a small one, so a
# linear filter never reads a neighbour's ink.
func test_the_gutter_is_clear() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for shape: StringName in BeadTextures.SHAPES:
		for part: int in PARTS:
			for small: bool in [false, true]:
				var rect: Rect2i = BeadTextures.tile_rect(shape, part, small)
				var gutter: int = BeadTextures.gutter(small)
				var inner: Rect2i = rect.grow(-gutter)
				var worst: float = 0.0
				for y: int in range(rect.position.y, rect.end.y):
					for x: int in range(rect.position.x, rect.end.x):
						if not inner.has_point(Vector2i(x, y)):
							worst = maxf(worst, image.get_pixel(x, y).a)
				assert_eq(worst, 0.0, "ink in the gutter of %s part %d small %s" % [shape, part, small])
	assert_eq(BeadTextures.gutter(false), 8)
	assert_eq(BeadTextures.gutter(true), 2)


func test_body_ramp_falls_from_top_to_bottom() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for shape: StringName in BeadTextures.SHAPES:
		for small: bool in [false, true]:
			var rect: Rect2i = BeadTextures.tile_rect(shape, BeadTextures.Part.BODY, small)
			var x: int = rect.position.x + rect.size.x / 2
			var last: float = 2.0
			var first: float = -1.0
			var solid: int = 0
			for y: int in range(rect.position.y, rect.end.y):
				var texel: Color = image.get_pixel(x, y)
				if texel.a < 0.99:
					continue
				solid += 1
				if first < 0.0:
					first = texel.r
				assert_true(texel.r <= last + 0.001, "%s: the ramp never gets lighter downwards (row %d)" % [shape, y - rect.position.y])
				assert_true(is_equal_approx(texel.r, texel.g) and is_equal_approx(texel.g, texel.b), "the ramp is grey: the colour is the vertex colour")
				last = texel.r
			assert_true(solid >= rect.size.x / 3, "%s: a solid body down the middle (%d rows)" % [shape, solid])
			assert_true(first - last >= 0.4, "%s: light top (%.2f), dark bottom (%.2f)" % [shape, first, last])
			# The body is opaque at the particle's centre, where the digit sits.
			assert_near(image.get_pixel(x, rect.position.y + rect.size.y / 2).a, 1.0, "opaque centre")


# The silhouette's size: a quad of half side radius x half_side(part) draws
# the shape at `radius`.
func test_half_side_gives_the_shape_radius() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for small: bool in [false, true]:
		var rect: Rect2i = BeadTextures.tile_rect(&"circle", BeadTextures.Part.BODY, small)
		var y: int = rect.position.y + rect.size.y / 2
		var width: float = 0.0
		for x: int in range(rect.position.x, rect.end.x):
			width += image.get_pixel(x, y).a
		var expected: float = float(rect.size.x) / BeadTextures.half_side(BeadTextures.Part.BODY)
		assert_near(width, expected, "the circle is 2 r wide (small %s)" % small, 1.0)
	assert_true(BeadTextures.half_side(BeadTextures.Part.FACETS) > BeadTextures.half_side(BeadTextures.Part.BODY),
		"the facets' outer edge needs more room")
	for part: int in [BeadTextures.Part.SHEEN, BeadTextures.Part.RING, BeadTextures.Part.RIM]:
		assert_eq(BeadTextures.half_side(part), BeadTextures.half_side(BeadTextures.Part.BODY))


func test_ring_and_rim_are_closed_outlines() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for shape: StringName in BeadTextures.SHAPES:
		for part: int in [BeadTextures.Part.RING, BeadTextures.Part.RIM]:
			for small: bool in [false, true]:
				var rect: Rect2i = BeadTextures.tile_rect(shape, part, small)
				var what: String = "%s part %d small %s" % [shape, part, small]
				var centre: Vector2i = rect.position + rect.size / 2
				assert_eq(image.get_pixel(centre.x, centre.y).a, 0.0, "%s: hollow" % what)
				assert_false(_leaks(image, rect, centre, 0.35), "%s: the outline is closed" % what)
				# White: the colour is the vertex colour.
				var ink: Color = _strongest(image, rect)
				assert_true(ink.a >= 0.9, "%s: a full-strength line (%.2f)" % [what, ink.a])
				assert_true(ink.r > 0.99 and ink.g > 0.99 and ink.b > 0.99, "%s: white" % what)


# The ring is a thin line, the Dense rim a heavy one.
func test_rim_is_heavier_than_ring() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for shape: StringName in BeadTextures.SHAPES:
		var ring: float = _ink(image, BeadTextures.tile_rect(shape, BeadTextures.Part.RING, false))
		var rim: float = _ink(image, BeadTextures.tile_rect(shape, BeadTextures.Part.RIM, false))
		assert_true(rim > ring * 1.3, "%s: rim %.0f, ring %.0f" % [shape, rim, ring])


func test_sheen_is_brightest_top_left() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	var rect: Rect2i = BeadTextures.tile_rect(&"circle", BeadTextures.Part.SHEEN, false)
	var r: float = float(rect.size.x) / 2.0 / BeadTextures.half_side(BeadTextures.Part.SHEEN)
	var centre: Vector2 = Vector2(rect.position) + Vector2(rect.size) / 2.0
	var spot: Color = image.get_pixelv(Vector2i(centre + Vector2(-0.34, -0.52) * r))
	var low: Color = image.get_pixelv(Vector2i(centre + Vector2(0.3, 0.3) * r))
	assert_true(spot.a >= 0.7, "the sheen spot (%.2f)" % spot.a)
	assert_true(low.a <= 0.1, "clear glass lower right (%.2f)" % low.a)
	# The thin light rim: the top edge is lit.
	var top: float = 0.0
	for dy: int in range(-3, 4):
		top = maxf(top, image.get_pixelv(Vector2i(centre + Vector2(0.0, -r)) + Vector2i(0, dy)).a)
	assert_true(top >= 0.6, "a light rim at the top (%.2f)" % top)


func test_facets_have_lines_and_an_outer_edge() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	for shape: StringName in BeadTextures.SHAPES:
		var rect: Rect2i = BeadTextures.tile_rect(shape, BeadTextures.Part.FACETS, false)
		var centre: Vector2i = rect.position + rect.size / 2
		assert_eq(image.get_pixel(centre.x, centre.y).a, 0.0, "%s: the middle stays clear for the digit" % shape)
		# The outer edge is closed and outside the body (1.26 r).
		assert_false(_leaks(image, rect, centre, 0.35), "%s: the outer edge is closed" % shape)
		assert_true(_ink(image, rect) > 0.0)


func test_halo_falls_from_the_centre() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	var rect: Rect2i = BeadTextures.halo_rect()
	assert_eq(rect.size, Vector2i(64, 64))
	var y: int = rect.position.y + rect.size.y / 2
	var last: float = 2.0
	for x: int in range(rect.position.x + rect.size.x / 2, rect.end.x):
		var a: float = image.get_pixel(x, y).a
		assert_true(a <= last, "the halo only falls outwards")
		last = a
	assert_true(image.get_pixel(rect.position.x + rect.size.x / 2, y).a > 0.9, "bright centre")
	assert_eq(last, 0.0, "nothing at the edge")


# Code and file cannot drift: tiles baked now are the file's.
func test_baked_tiles_equal_the_file() -> void:
	var image: Image = _atlas()
	assert_not_null(image)
	if image == null:
		return
	var cases: Array = [
		[&"triangle", BeadTextures.Part.SHEEN, false],
		[&"diamond", BeadTextures.Part.FACETS, true],
		[&"square", BeadTextures.Part.BODY, true],
		[&"circle", BeadTextures.Part.RING, true],
	]
	for case: Array in cases:
		var baked: Image = BeadTextures.bake_tile(case[0], case[1], case[2])
		var rect: Rect2i = BeadTextures.tile_rect(case[0], case[1], case[2])
		assert_eq(baked.get_size(), rect.size)
		assert_eq(_worst_difference(baked, image, rect), 0, "%s part %d small %s" % case)
	assert_eq(_worst_difference(BeadTextures.bake_halo(), image, BeadTextures.halo_rect()), 0, "the halo")


func test_one_texture_object_every_time() -> void:
	var first: Texture2D = BeadTextures.texture()
	assert_not_null(first)
	assert_true(first == BeadTextures.texture(), "the same object")
	assert_eq(Vector2i(first.get_size()), BeadTextures.ATLAS_SIZE)
	assert_true(first is ImageTexture, "one ImageTexture made from the file")


# A fresh checkout has no .godot/ import cache.
func test_the_plain_file_loads_without_the_import() -> void:
	var plain: Image = BeadTextures.read_image(false)
	assert_not_null(plain, "the PNG read as a plain file")
	if plain == null:
		return
	assert_eq(plain.get_size(), BeadTextures.ATLAS_SIZE)
	assert_eq(plain.get_format(), Image.FORMAT_RGBA8)
	var usual: Image = _atlas()
	assert_true(usual != null and plain.get_data() == usual.get_data(), "both ways give the same texels")
	var import: ConfigFile = ConfigFile.new()
	assert_eq(import.load(BeadTextures.PATH + ".import"), OK)
	assert_eq(str(import.get_value("remap", "importer", "")), "image", "the image importer: the PNG's own bytes")


func test_tile_picks_the_small_tile_under_12_px() -> void:
	assert_eq(BeadTextures.SMALL_BELOW, 12.0)
	for shape: StringName in BeadTextures.SHAPES:
		for part: int in PARTS:
			var big: Rect2 = BeadTextures.uv(BeadTextures.tile_rect(shape, part, false))
			var small: Rect2 = BeadTextures.uv(BeadTextures.tile_rect(shape, part, true))
			assert_eq(BeadTextures.tile(shape, part, 12.0), big)
			assert_eq(BeadTextures.tile(shape, part, 40.0), big)
			assert_eq(BeadTextures.tile(shape, part, 11.9), small)
			assert_eq(BeadTextures.tile(shape, part, 3.0), small)
	var unit: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
	assert_true(unit.encloses(BeadTextures.halo_uv()))
	assert_eq(BeadTextures.uv(Rect2i(Vector2i.ZERO, BeadTextures.ATLAS_SIZE)), unit)


# The silhouettes are Particle.shape_points(): BeadTextures keeps its own
# copy of the numbers (particle.gd will preload this script), so they are
# compared here.
func test_silhouettes_are_the_particles() -> void:
	for shape: StringName in [&"square", &"triangle", &"diamond"]:
		assert_eq(BeadTextures.shape_points(shape), Particle.shape_points(shape, 1.0), "%s" % shape)
	assert_eq(BeadTextures.shape_points(&"circle"), PackedVector2Array(), "a circle has no corners")
	for type: int in 4:
		assert_true(BeadTextures.SHAPES.has(GameTypes.particle_shape(type)), "type %d has a tile" % type)


# The corner radii of the mock: 0.30 r square, 0.18 r triangle, 0.22 r
# diamond; 0.14 r on the small tiles.
func test_corner_radii() -> void:
	assert_eq(BeadTextures.corner_radius(&"square", false), 0.30)
	assert_eq(BeadTextures.corner_radius(&"triangle", false), 0.18)
	assert_eq(BeadTextures.corner_radius(&"diamond", false), 0.22)
	for shape: StringName in [&"square", &"triangle", &"diamond"]:
		assert_eq(BeadTextures.corner_radius(shape, true), 0.14)
	assert_eq(BeadTextures.corner_radius(&"circle", false), 0.0)


# True when the clear texels (alpha under `threshold`) round `from` reach
# the tile's border.
func _leaks(image: Image, rect: Rect2i, from: Vector2i, threshold: float) -> bool:
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		if at.x == rect.position.x or at.y == rect.position.y or at.x == rect.end.x - 1 or at.y == rect.end.y - 1:
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = at + step
			if not seen.has(next) and image.get_pixel(next.x, next.y).a < threshold:
				seen[next] = true
				open.append(next)
	return false


func _strongest(image: Image, rect: Rect2i) -> Color:
	var best: Color = Color(0.0, 0.0, 0.0, 0.0)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var texel: Color = image.get_pixel(x, y)
			if texel.a > best.a:
				best = texel
	return best


func _ink(image: Image, rect: Rect2i) -> float:
	var total: float = 0.0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			total += image.get_pixel(x, y).a
	return total


# The largest difference of any channel, in 8-bit levels.
func _worst_difference(tile: Image, atlas: Image, rect: Rect2i) -> int:
	var a: PackedByteArray = tile.get_data()
	var b: PackedByteArray = atlas.get_region(rect).get_data()
	if a.size() != b.size():
		return 255
	var worst: int = 0
	for i: int in a.size():
		worst = maxi(worst, absi(a[i] - b[i]))
	return worst
