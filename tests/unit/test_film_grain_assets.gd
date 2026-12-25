extends "res://tests/test_base.gd"
## The baked film grain tiles (assets/look/grain/, imported with the "image"
## importer) are exactly the tiles FilmGrain makes: for each baked side, the
## imported Image equals a tile made again from the SVG specification's noise,
## texel for texel, so no import step (compression, mipmaps, an alpha-border
## fix) has touched the premultiplied values the film layer draws. Making the
## three tiles takes a few seconds. They are small: noise cannot be packed, so
## the three files were a third of what a phone downloads for the game
## (audit 2026-12-22) until their brightness got FilmGrain.STEPS steps.

const FilmGrain := preload("res://src/ui/look/film_grain.gd")
## What the three files may weigh together (they weighed 1954 KB).
const MAX_BYTES: int = 420 * 1024


func test_each_imported_tile_equals_a_made_tile() -> void:
	for side: int in FilmGrain.BAKED_SIDES:
		var baked: Image = FilmGrain.baked_image(side)
		assert_not_null(baked, "grain_%d.png is baked and imported" % side)
		if baked == null:
			continue
		assert_true(ResourceLoader.exists(FilmGrain.BAKED_DIR.path_join("grain_%d.png" % side), "Image"),
			"grain_%d.png is imported as an Image resource" % side)
		var made: Image = FilmGrain._make(side)["image"]
		assert_eq(baked.get_width(), side, "%d: width" % side)
		assert_eq(baked.get_height(), side, "%d: height" % side)
		assert_eq(baked.get_format(), made.get_format(), "%d: the same format" % side)
		var same: bool = baked.get_data() == made.get_data()
		if not same:
			var first: Vector2i = Vector2i(-1, -1)
			for y: int in side:
				for x: int in side:
					if baked.get_pixel(x, y) != made.get_pixel(x, y):
						first = Vector2i(x, y)
						break
				if first.x >= 0:
					break
			fail("%d: the imported tile differs from a made one, first at %s" % [side, first])
		else:
			assert_true(same, "%d: texel for texel" % side)


func test_the_files_are_small() -> void:
	var total: int = 0
	for side: int in FilmGrain.BAKED_SIDES:
		total += FileAccess.get_file_as_bytes(FilmGrain.BAKED_DIR.path_join("grain_%d.png" % side)).size()
	assert_true(total > 0 and total <= MAX_BYTES, "the three tiles weigh %d KB together" % (total / 1024))


## The steps leave the look alone: the tile adds and takes the same light as
## the noise with every shade did (stats.json before: lift 0.0469, dark
## 0.0257, peak 0.3202).
func test_the_steps_keep_the_look() -> void:
	for side: int in [220, 440]:
		var made: Dictionary = FilmGrain._make(side)
		var stats: Dictionary = made["stats"]
		assert_near(stats["lift"], 0.0469, "%d: light added" % side, 0.0004)
		assert_near(stats["dark"], 0.0257, "%d: light taken" % side, 0.0004)
		assert_near(stats["peak"], 0.3202, "%d: the brightest speck" % side, 0.015)
		var shades: Dictionary = {}
		var bytes: PackedByteArray = (made["image"] as Image).get_data()
		for i: int in range(0, bytes.size(), 4):
			assert_true(bytes[i] <= bytes[i + 3], "premultiplied") if bytes[i] > bytes[i + 3] else null
			shades[bytes[i + 3]] = true
		assert_true(shades.size() <= FilmGrain.STEPS, "%d: %d shades" % [side, shades.size()])


## The file format the bake writes: a palette PNG that Godot reads back as the
## same RGBA texels.
func test_palette_png_reads_back() -> void:
	var image: Image = Image.create(5, 3, false, Image.FORMAT_RGBA8)
	for y: int in 3:
		for x: int in 5:
			image.set_pixel(x, y, Color8(17 * x, 17 * x, 17 * x, 17 * (x + y)))
	var bytes: PackedByteArray = FilmGrain.palette_png(image)
	var back := Image.new()
	assert_eq(back.load_png_from_buffer(bytes), OK, "it is a PNG")
	back.convert(Image.FORMAT_RGBA8)
	assert_eq(back.get_data(), image.get_data(), "texel for texel")
	assert_eq(bytes[25], 3, "colour type 3: a palette")


func test_tiles_follow_the_display_scale() -> void:
	assert_eq(FilmGrain.texels(1.0), 220)
	assert_eq(FilmGrain.texels(2.0), 440)
	assert_eq(FilmGrain.texels(3.0), 660)
	for dpr: float in [1.0, 2.0, 3.0]:
		assert_true(FilmGrain.is_baked(dpr), "the %dx tile is baked" % int(dpr))
