extends "res://tests/test_base.gd"
## LightTextures (src/ui/light_textures.gd): the aura and halo textures of the
## Dark Stage. Checks size, that every border pixel is transparent, caching,
## that each aura has a visible shape, the fallback and the additive material;
## that the auras are made the same every time, sit on the same pill as
## OperatorView's, fade outwards, and keep the structure of their Full
## shader: Kin's many thin spark streaks (angular variance on rings, not a
## few round drops) with no detail finer than a texture pixel, Tide's many
## streamlines, Echo's ghost copies beside the pill (mirror symmetric, as
## `_make()` assumes), Prism's fan of rays on one side.

const LightTextures := preload("res://src/ui/light_textures.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")

## test_kin_has_no_detail_finer_than_a_pixel: the steepest change allowed,
## per pixel, as a share of the brightest alpha within a pixel, and the
## alpha (about 13 of 255) below which a change is not looked at.
const KIN_MAX_SLOPE: float = 1.3
const KIN_SEEN_ALPHA: float = 0.05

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


func test_auras_are_made_the_same_every_time() -> void:
	for op: int in OPS:
		var first: PackedByteArray = LightTextures._make(op).get_data()
		assert_eq(first.size(), 128 * 128 * 4)
		assert_true(first == LightTextures._make(op).get_data(), "aura %d is deterministic" % op)
		assert_true(first == LightTextures.aura(op).get_image().get_data(), "aura %d cached as made" % op)


func test_auras_use_the_board_pill() -> void:
	assert_near(LightTextures.PILL_HALF,
		OperatorView.PILL_LENGTH * 0.5 / (OperatorView.AURA_SCALE * 0.5))
	assert_near(LightTextures.PILL_A, OperatorView.PILL_RATIO)


func test_auras_fade_outwards_to_zero() -> void:
	for op: int in OPS:
		var image: Image = LightTextures.aura(op).get_image()
		var inner: float = _mean(_ring(image, 0.45))
		var outer: float = _mean(_ring(image, 0.85))
		assert_true(inner > outer * 2.0, "aura %d: %.3f at 0.45, %.3f at 0.85" % [op, inner, outer])
		# Past EDGE_END nothing is left, on any ray.
		var beyond: PackedFloat32Array = _ring(image, LightTextures.EDGE_END + 0.03)
		var worst: float = 0.0
		for a: float in beyond:
			worst = maxf(worst, a)
		assert_eq(worst, 0.0, "aura %d is 0 past the edge" % op)


## Kin reads as a spark burst: on every ring many thin streaks cross it
## (the old round drops gave 8 on the middle ring), with strong angular
## variance, and its warm core is brighter than the burst's outer part.
func test_kin_is_a_burst_of_thin_streaks() -> void:
	var image: Image = LightTextures.aura(GameTypes.OpType.ADDER).get_image()
	for r: float in [0.45, 0.6, 0.85]:
		var ring: PackedFloat32Array = _ring(image, r)
		# Particles polish: half the page's sparks are lit (step(.5, h)), so a
		# burst, not a crowd: at least 10 streaks round the ring.
		assert_true(_crossings(ring) >= 10, "Kin ring %.2f: %d streaks" % [r, _crossings(ring)])
		assert_true(_cv(ring) >= 0.35, "Kin ring %.2f: variance %.2f" % [r, _cv(ring)])
	var near_rim: float = image.get_pixel(64 + 17, 64).a
	assert_true(near_rim > _mean(_ring(image, 0.6)), "Kin: warm core at the pill's rim")


## No part of Kin is finer than a texture pixel (the doc's LINE_SIGMA_PX
## rule): wherever the light can be seen, its alpha changes by at most
## KIN_MAX_SLOPE x the brightest alpha within one pixel, per pixel. A
## LINE_SIGMA_PX Gaussian gives 0.71, an exp(-x / (LINE_SIGMA_PX px)) 1.18;
## a spark head or core 0.4 px wide, a sub-pixel tail onset or a drop cut
## where the streak wraps give 2 to 3. Sampled every half pixel outside
## the pill, with the gradient taken over a sixteenth of a pixel.
func test_kin_has_no_detail_finer_than_a_pixel() -> void:
	var px: float = LightTextures.PX
	var step: float = px * 0.5
	var h: float = px / 16.0
	var lim: float = 0.9 / LightTextures.PILL_HALF
	var n: int = int(2.0 * lim / step)
	var alpha: PackedFloat32Array = PackedFloat32Array()
	var slope: PackedFloat32Array = PackedFloat32Array()
	alpha.resize(n * n)
	slope.resize(n * n)
	for j: int in n:
		for i: int in n:
			var p: Vector2 = Vector2(-lim + i * step, -lim + j * step)
			if LightTextures._sd_pill(p, LightTextures.PILL_A) < h * 2.0:
				alpha[j * n + i] = -1.0
				continue
			alpha[j * n + i] = _kin_alpha(p)
			var gx: float = _kin_alpha(p + Vector2(h, 0.0)) - _kin_alpha(p - Vector2(h, 0.0))
			var gy: float = _kin_alpha(p + Vector2(0.0, h)) - _kin_alpha(p - Vector2(0.0, h))
			slope[j * n + i] = Vector2(gx, gy).length() / (2.0 * h) * px
	var worst: float = 0.0
	var worst_at: Vector2 = Vector2.ZERO
	for j: int in range(2, n - 2):
		for i: int in range(2, n - 2):
			if alpha[j * n + i] < 0.0:
				continue
			var near: float = 0.0
			for b: int in range(-2, 3):
				for a: int in range(-2, 3):
					near = maxf(near, alpha[(j + b) * n + i + a])
			if near < KIN_SEEN_ALPHA:
				continue
			if slope[j * n + i] / near > worst:
				worst = slope[j * n + i] / near
				worst_at = Vector2(-lim + i * step, -lim + j * step)
	assert_true(worst <= KIN_MAX_SLOPE, "Kin: %.2f x the light per pixel at %s" % [worst, worst_at])


func test_tide_has_many_streamlines() -> void:
	var image: Image = LightTextures.aura(GameTypes.OpType.SUBTRACTOR).get_image()
	var ring: PackedFloat32Array = _ring(image, 0.45)
	assert_true(_crossings(ring) >= 20, "Tide: %d lines" % _crossings(ring))


func test_echo_has_ghosts_beside_the_pill() -> void:
	var image: Image = LightTextures.aura(GameTypes.OpType.MULTIPLIER).get_image()
	var sides: float = _box(image, Rect2i(10, 50, 26, 28)) + _box(image, Rect2i(92, 50, 26, 28))
	var ends: float = _box(image, Rect2i(50, 4, 28, 14)) + _box(image, Rect2i(50, 110, 28, 14))
	assert_true(sides > ends * 2.0, "Echo: ghosts beside (%.3f) over the ends (%.3f)" % [sides, ends])


## `_make()` copies Echo's right half from its left: the shape is mirror
## symmetric, so the copy is what the pixel loop would have worked out.
func test_echo_is_mirror_symmetric() -> void:
	var worst: float = 0.0
	for j: int in 64:
		for i: int in 32:
			var p: Vector2 = Vector2(0.03 + float(i) * 0.085, -2.7 + float(j) * 0.085)
			worst = maxf(worst, absf(LightTextures._echo(p) - LightTextures._echo(Vector2(-p.x, p.y))))
	assert_true(worst < 0.0001, "Echo mirrored differs by %.6f" % worst)
	var image: Image = LightTextures.aura(GameTypes.OpType.MULTIPLIER).get_image()
	assert_true(image.get_pixel(40, 70).a > 0.0 and image.get_pixel(40, 70).a == image.get_pixel(87, 70).a,
		"the right half is the left mirrored")


## The game's Prism (particles polish): the fan leaves the pill's leading
## end (the top of the upright texture: the Aura node turns it to the
## facing) and the white beam comes in from behind, so neither crosses the
## neighbouring cells beside the pill; a few short rays, not a sunburst.
func test_prism_fans_out_of_the_leading_end() -> void:
	var image: Image = LightTextures.aura(GameTypes.OpType.DIVIDER).get_image()
	var ahead: float = _box(image, Rect2i(49, 2, 30, 22))
	var behind: float = _box(image, Rect2i(49, 104, 30, 22))
	var left: float = _box(image, Rect2i(2, 49, 22, 30))
	var right: float = _box(image, Rect2i(104, 49, 22, 30))
	assert_true(ahead > behind * 2.0, "Prism: fan %.3f over the beam side %.3f" % [ahead, behind])
	assert_true(ahead > (left + right) * 2.0, "Prism: fan %.3f over the sides %.3f + %.3f" % [ahead, left, right])
	# The upper half of a ring round the pill (image y down: sin < 0).
	var ring: PackedFloat32Array = _ring(image, 0.7)
	var arc: PackedFloat32Array = ring.slice(360, 720)
	var rays: int = _crossings(arc)
	assert_true(rays >= 2 and rays <= 6, "Prism: %d rays" % rays)


## Kin's alpha at `p` in pill space, as `_make()` writes it.
func _kin_alpha(p: Vector2) -> float:
	return LightTextures._tone(LightTextures._kin(p)) \
		* LightTextures._edge((p * LightTextures.PILL_HALF).length())


func _ring(image: Image, r: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in 720:
		var a: float = TAU * float(i) / 720.0
		var x: int = clampi(int(64.0 + cos(a) * r * 64.0), 0, 127)
		var y: int = clampi(int(64.0 + sin(a) * r * 64.0), 0, 127)
		out.append(image.get_pixel(x, y).a)
	return out


func _mean(values: PackedFloat32Array) -> float:
	var total: float = 0.0
	for v: float in values:
		total += v
	return total / float(maxi(values.size(), 1))


## Coefficient of variation (standard deviation / mean).
func _cv(values: PackedFloat32Array) -> float:
	var m: float = _mean(values)
	var total: float = 0.0
	for v: float in values:
		total += (v - m) * (v - m)
	return sqrt(total / float(values.size())) / maxf(m, 0.000001)


## Upward crossings of the mean round a closed ring: one per bright streak.
func _crossings(values: PackedFloat32Array) -> int:
	var m: float = _mean(values)
	var count: int = 0
	for i: int in values.size():
		if values[i - 1] < m and values[i] >= m:
			count += 1
	return count


func _box(image: Image, rect: Rect2i) -> float:
	var total: float = 0.0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			total += image.get_pixel(x, y).a
	return total / float(rect.get_area())
