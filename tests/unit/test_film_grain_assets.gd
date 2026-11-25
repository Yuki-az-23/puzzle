extends "res://tests/test_base.gd"
## The baked film grain tiles (assets/look/grain/, imported with the "image"
## importer) are exactly the tiles FilmGrain makes: for each baked side, the
## imported Image equals a tile made again from the SVG specification's noise,
## texel for texel, so no import step (compression, mipmaps, an alpha-border
## fix) has touched the premultiplied values the film layer draws. Making the
## three tiles takes a few seconds.

const FilmGrain := preload("res://src/ui/look/film_grain.gd")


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


func test_tiles_follow_the_display_scale() -> void:
	assert_eq(FilmGrain.texels(1.0), 220)
	assert_eq(FilmGrain.texels(2.0), 440)
	assert_eq(FilmGrain.texels(3.0), 660)
	for dpr: float in [1.0, 2.0, 3.0]:
		assert_true(FilmGrain.is_baked(dpr), "the %dx tile is baked" % int(dpr))
