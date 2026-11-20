extends "res://tests/test_base.gd"
## LightTextures (src/ui/light_textures.gd): the aura and halo textures of the
## Dark Stage. Checks size, that every border pixel is transparent, caching,
## that each aura has a visible shape, the fallback and the additive material.

const LightTextures := preload("res://src/ui/light_textures.gd")

const OPS: Array[int] = [
	GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR,
	GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER,
]


func test_every_operator_has_an_aura() -> void:
	for op: int in OPS:
		var tex: Texture2D = LightTextures.aura(op)
		assert_eq(tex.get_size(), Vector2(128, 128))
		var image: Image = tex.get_image()
		assert_eq(image.get_pixel(0, 64).a, 0.0)
		assert_eq(image.get_pixel(64, 0).a, 0.0)


func test_every_border_pixel_is_transparent() -> void:
	var textures: Array[Texture2D] = [LightTextures.halo()]
	for op: int in OPS:
		textures.append(LightTextures.aura(op))
	for tex: Texture2D in textures:
		var image: Image = tex.get_image()
		var worst: float = 0.0
		for i: int in 128:
			worst = maxf(worst, image.get_pixel(i, 0).a)
			worst = maxf(worst, image.get_pixel(i, 127).a)
			worst = maxf(worst, image.get_pixel(0, i).a)
			worst = maxf(worst, image.get_pixel(127, i).a)
		assert_eq(worst, 0.0)


func test_auras_are_white_with_a_shape_in_alpha() -> void:
	for op: int in OPS:
		var image: Image = LightTextures.aura(op).get_image()
		var total: float = 0.0
		for y: int in range(0, 128, 2):
			for x: int in range(0, 128, 2):
				var c: Color = image.get_pixel(x, y)
				total += c.a
				if c.a > 0.0:
					assert_true(c.r > 0.99 and c.g > 0.99 and c.b > 0.99)
		assert_true(total > 40.0, "aura %d has a visible shape" % op)


func test_auras_differ() -> void:
	var sums: Array[float] = []
	for op: int in OPS:
		var image: Image = LightTextures.aura(op).get_image()
		var s: float = 0.0
		for y: int in range(0, 128, 2):
			for x: int in range(0, 128, 2):
				s += image.get_pixel(x, y).a * float((x * 7 + y * 3) % 11)
		sums.append(s)
	for i: int in sums.size():
		for j: int in range(i + 1, sums.size()):
			assert_true(absf(sums[i] - sums[j]) > 1.0, "auras %d and %d differ" % [i, j])


func test_textures_are_cached() -> void:
	assert_true(LightTextures.aura(GameTypes.OpType.ADDER) == LightTextures.aura(GameTypes.OpType.ADDER))
	assert_true(LightTextures.halo() == LightTextures.halo())


func test_unknown_type_returns_the_halo() -> void:
	assert_true(LightTextures.aura(99) == LightTextures.halo())


func test_halo_fades_from_the_centre() -> void:
	var image: Image = LightTextures.halo().get_image()
	assert_true(image.get_pixel(64, 64).a > image.get_pixel(96, 64).a)
	assert_eq(image.get_pixel(127, 64).a, 0.0)


func test_material_adds() -> void:
	assert_eq(LightTextures.additive_material().blend_mode, CanvasItemMaterial.BLEND_MODE_ADD)
	assert_true(LightTextures.additive_material() == LightTextures.additive_material())
