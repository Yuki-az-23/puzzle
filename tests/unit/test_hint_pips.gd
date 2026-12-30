extends "res://tests/test_base.gd"
## The Hint button's pips (src/ui/hint_pips.gd) and the lit look of a HUD
## button the hint speaks of (src/ui/lit_mark.gd), phone audit 2026-12-22,
## D1 and D2: the presses there are and the ones done stand on the bulb, and
## the button that is the way back is lit.

const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const HintPips := preload("res://src/ui/hint_pips.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const LitMark := preload("res://src/ui/lit_mark.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")


## The Hint button's sides: 44 px, and at font scale 1.5 and 2.0.
const SIDES: Array[float] = [44.0, 66.0, 88.0]


## The round button: the pips stand on its lower edge, under the bulb, on a
## small dark plate of their own, so neither the bulb nor the lit ring runs
## into them. The plate stays clear of the row below (rows stand 8 px apart).
func test_the_pips_stand_on_the_round_button_s_lower_edge() -> void:
	for side: float in SIDES:
		var size: Vector2 = Vector2(side, side)
		var unit: float = side / 44.0
		var glyph: float = side * HudIcons.ICON_SHARE
		var icon: Rect2 = HudIcons.ink_box(&"hint", Rect2((size - Vector2(glyph, glyph)) * 0.5, Vector2(glyph, glyph)))
		var bulb_end: float = icon.end.y + HudIcons.stroke_width(glyph) * 0.5
		for count: int in [1, 2, 3]:
			var rects: Array[Rect2] = HintPips.rects(size, count, false)
			var plate: Rect2 = HintPips.plate(size, count)
			assert_eq(rects.size(), count, "%d pips" % count)
			assert_true(plate.position.y >= bulb_end, "the plate is under the bulb (%.1f): %s" % [bulb_end, str(plate)])
			assert_true(plate.end.y <= side + 4.0 * unit and plate.position.x >= 0.0 and plate.end.x <= side, "the plate keeps to its button: %s" % str(plate))
			_check_pips(rects, side, unit)
			for pip: Rect2 in rects:
				assert_true(pip.end.y <= side, "inside the button's box: %s" % str(pip))
				assert_true(plate.grow(-2.0 * unit).encloses(pip), "dark all round: %s in %s" % [str(pip), str(plate)])
	assert_true(HintPips.rects(Vector2(44.0, 44.0), 0, false).is_empty())
	assert_true(HintPips.rects(Vector2.ZERO, 3, false).is_empty())
	assert_eq(HintPips.plate(Vector2(44.0, 44.0), 0), Rect2())


## The low pill, a small word under a smaller icon (HudIcons, E5): the pips
## stand in the word's line, inside the round end, with no plate.
func test_the_pips_stand_in_the_word_s_line() -> void:
	for side: float in SIDES:
		for width: float in [side, side * 1.6]:
			var size: Vector2 = Vector2(width, side)
			var unit: float = side / 44.0
			for count: int in [2, 3]:
				var rects: Array[Rect2] = HintPips.rects(size, count, true)
				_check_pips(rects, width, unit)
				for pip: Rect2 in rects:
					# The icon ends at half the height, the word's baseline is at 0.8.
					assert_true(pip.position.y >= side * 0.58 and pip.end.y <= side * 0.82, "in the word's line: %s of %d" % [str(pip), int(side)])
					var box: Array[Vector2] = [Vector2(side * 0.5, side * 0.5), Vector2(width - side * 0.5, side * 0.5)]
					for point: Vector2 in GlassPillBox.capsule_points(pip):
						var near: float = point.distance_to(Vector2(clampf(point.x, box[0].x, box[1].x), side * 0.5))
						assert_true(near <= side * 0.5 - 2.0 * unit, "inside the pill's edge: %s" % str(pip))


## Large enough to read, apart, and centred on a button `width` wide.
func _check_pips(rects: Array[Rect2], width: float, unit: float) -> void:
	for index: int in rects.size():
		var pip: Rect2 = rects[index]
		assert_true(pip.size.x >= 7.0 * unit and pip.size.y >= 5.0 * unit, "large enough to see: %s" % str(pip))
		if index > 0:
			assert_true(pip.position.x - rects[index - 1].end.x >= 2.5 * unit, "apart: %s" % str(pip))
	var middle: float = (rects[0].position.x + rects[rects.size() - 1].end.x) * 0.5
	assert_true(absf(middle - width * 0.5) <= 0.75, "centred (%d pips, %.0f px)" % [rects.size(), width])


## The pips take the place of a word under the icon, and the word comes back
## when they go. A word node with nothing to say leaves the button round.
func test_the_pips_take_the_word_s_place() -> void:
	var button: Button = Button.new()
	button.size = Vector2(52.0, 44.0)
	HudIcons.attach_labelled(button, &"hint", "Hint")
	var word: Control = Control.new()
	word.name = "IconWord"
	button.add_child(word)
	var pips: HintPips = HintPips.new()
	button.add_child(pips)
	assert_eq(String(pips.name), "HintPips")
	assert_false(pips.visible, "nothing before a hint")
	assert_true(word.visible)
	pips.set_pips(Vector2i(3, 1))
	assert_true(pips.visible and not word.visible, "the pips are there, the word is not")
	assert_eq(pips.pips, Vector2i(3, 1))
	assert_true(pips.in_word_line(), "they stand in its line")
	pips.set_pips(Vector2i.ZERO)
	assert_true(not pips.visible and word.visible, "the word is back")
	# A row with no room for words has none after a hint either.
	word.visible = false
	pips.set_pips(Vector2i(3, 2))
	pips.set_pips(Vector2i.ZERO)
	assert_false(word.visible, "a word the layout left out stays out")
	# A word that is made while the pips stand there waits for them.
	word.free()
	pips.set_pips(Vector2i(2, 1))
	assert_false(pips.in_word_line(), "no word, no line")
	var late: Control = Control.new()
	late.name = "IconWord"
	button.add_child(late)
	assert_false(late.visible, "a word that comes later is out too")
	pips.set_pips(Vector2i.ZERO)
	assert_true(late.visible, "and comes when they go")
	assert_eq(pips.mouse_filter, Control.MOUSE_FILTER_IGNORE, "a press goes to the button")
	# The same button with no word is the round one: the icon is large.
	HudIcons.set_word(button, "")
	pips.set_pips(Vector2i(3, 1))
	assert_false(pips.in_word_line(), "an empty word leaves the round button")
	button.free()


## The lit look eases in and out like every light of the Dark Stage, and is
## there at once where nothing moves.
func test_the_lit_look_eases() -> void:
	var level: float = 0.0
	var seconds: float = 0.0
	while level < 1.0 and seconds < 3.0:
		level = LitMark.level_after(level, true, 0.05, false)
		seconds += 0.05
	assert_true(seconds >= UiStyle.LIGHT_EASE_MIN - 0.001, "rises over %.2f s" % seconds)
	assert_true(LitMark.level_after(1.0, false, 0.05, false) > 0.9, "falls slowly too")
	assert_eq(LitMark.level_after(0.0, true, 0.0, true), 1.0, "still: at once")
	assert_eq(LitMark.level_after(1.0, false, 0.0, true), 0.0)


func test_a_button_has_one_lit_mark() -> void:
	var button: Button = Button.new()
	button.size = Vector2(44.0, 44.0)
	var mark: LitMark = LitMark.of(button)
	assert_true(mark != null and mark.get_parent() == button)
	assert_eq(LitMark.of(button), mark, "asked again: the same one")
	# It lies under what stands on the button (the hint's pips).
	var pips: HintPips = HintPips.new()
	var other: Button = Button.new()
	other.add_child(pips)
	assert_true(LitMark.of(other).get_index() < pips.get_index(), "the ring runs under the pips")
	other.free()
	assert_eq(mark.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(mark.lit)
	assert_false(mark.visible, "nothing to draw yet")
	mark.set_lit(true)
	assert_true(mark.lit and mark.visible)
	mark.step(StageLight.RISE_SECONDS)
	assert_eq(mark.level, 1.0)
	mark.set_lit(false)
	mark.step(StageLight.FALL_SECONDS * 0.5)
	assert_true(mark.visible and mark.level > 0.0, "it falls, it is not cut")
	mark.step(StageLight.FALL_SECONDS)
	assert_false(mark.visible, "dark again")
	button.free()


## In high contrast the ring is wider than the button's own edge: the extra
## width lies outside the button, never on the word under its icon.
func test_the_heavy_ring_grows_outward() -> void:
	var size: Vector2 = Vector2(60, 44)
	assert_eq(LitMark.ring_rect(size, false), Rect2(Vector2.ZERO, size))
	var heavy: Rect2 = LitMark.ring_rect(size, true)
	assert_eq(heavy.grow(-float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST)), Rect2(Vector2.ZERO, size).grow(-LitMark.EDGE_WIDTH), "its inner edge is the light ring's")
