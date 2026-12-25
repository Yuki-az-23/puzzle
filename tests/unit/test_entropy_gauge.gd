extends "res://tests/test_base.gd"
## entropy_gauge.gd (spec 15.34, B.3; mobile audit design 2026-12-22, E4 and
## H7, faults 91, 113, 114, 144, 170 and 171): the one gauge of the board and
## of the lessons, its pure rules.
## Its three names are written in every width the HUD gives it, nothing it
## draws touches anything else, its numbers say where chaos is and where the
## planned pulse takes it (fault M6), a pulse in motion stops short of an
## end's line (F4), a lesson's sign never says "all is well" while the marker
## stands outside the zone, and the touch readout.

const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")

const DIRECTIONS: Array[int] = [EntropyMood.PUSH_NONE, EntropyMood.PUSH_ORDER, EntropyMood.PUSH_CHAOS]
## From a phone's side column (no wing is narrower) to a large window; type
## sizes from font scale 1.0 to 2.0.
const WIDTHS: Array[float] = [float(BoardLayout.WING_W), 194.0, 230.0, 300.0, 340.0, 382.0, 720.0, 1000.0]
const TYPE_SIZES: Array[int] = [12, 18, 24]
const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const SCRATCH_SETTINGS: String = "user://test_entropy_gauge_settings.cfg"


func after_each() -> void:
	I18n.apply(I18n.ENGLISH)


func test_readout_text_uses_the_advice_text() -> void:
	for direction: int in DIRECTIONS:
		assert_eq(EntropyGauge.readout_text(45, 52, direction), "Chaos 45% · next 52% · " + EntropyGauge.advice_text(direction))


func test_step_exists_and_settles_a_gauge_outside_the_tree() -> void:
	var gauge: Control = EntropyGauge.new()
	gauge.set_chaos(60.0, false)
	gauge.step(1.0)
	assert_eq(gauge.get_chaos(), 60.0)
	gauge.free()


## THE SIGN of a lesson's captions: "=" only with the marker in the zone and
## no plan that leaves it; else an arrow the way chaos has to go.
func test_the_sign_never_says_balance_outside_the_zone() -> void:
	var none: int = EntropyMood.PUSH_NONE
	var order: int = EntropyMood.PUSH_ORDER
	var chaos: int = EntropyMood.PUSH_CHAOS
	assert_eq(EntropyGauge.sign_for(93.0, NAN, 40.0, 60.0), order, "fault 114: the replay's marker at 93 with the zone 40-60")
	assert_eq(EntropyGauge.sign_for(20.0, NAN, 40.0, 60.0), chaos)
	assert_eq(EntropyGauge.sign_for(50.0, NAN, 40.0, 60.0), none, "in the zone")
	assert_eq(EntropyGauge.sign_for(50.0, 55.0, 40.0, 60.0), none, "in the zone, and it stays there")
	assert_eq(EntropyGauge.sign_for(50.0, 70.0, 40.0, 60.0), order, "the planned pulse leaves the zone upwards")
	assert_eq(EntropyGauge.sign_for(50.0, 30.0, 40.0, 60.0), chaos, "or downwards")
	assert_eq(EntropyGauge.sign_for(70.0, 50.0, 40.0, 60.0), order, "outside, and the plan brings it back: still an arrow, the way it goes")
	assert_eq(EntropyGauge.sign_for(70.0, 30.0, 40.0, 60.0), chaos, "from one side past the other: the plan decides")
	for marker: float in [0.0, 5.0, 39.0, 61.0, 100.0] as Array[float]:
		for next: float in [NAN, 0.0, 39.0, 50.0, 61.0, 100.0] as Array[float]:
			assert_true(EntropyGauge.sign_for(marker, next, 40.0, 60.0) != none, "marker %s, next %s" % [marker, next])


## The names in every width a phone or a window gives, in every language: at
## 12 px or more, inside the row, apart from each other and from the bar.
func test_the_three_names_are_written_at_every_width() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		for wanted: int in TYPE_SIZES:
			for width: float in WIDTHS:
				var fit: Dictionary = EntropyGauge.thin_fit(width, wanted, true)
				var label: String = "%s %.0f wide, type %d: %s" % [code, width, wanted, str(fit)]
				assert_true(fit[&"form"] != EntropyGauge.FORM_BARE, label)
				assert_true(int(fit[&"px"]) >= UiStyle.MIN_TEXT_PX and int(fit[&"px"]) <= wanted, label)
				assert_true(float(fit[&"least"]) <= width + 0.5, label)
				for predicted: float in [0.0, 30.0, 50.0, 70.0, 100.0] as Array[float]:
					_check_layout(width, float(fit[&"height"]), wanted, predicted, label)


func _check_layout(width: float, height: float, wanted: int, predicted: float, label: String) -> void:
	var plan: Dictionary = EntropyGauge.thin_layout(width, height, wanted, true, 30.0, 70.0, predicted)
	var tag: String = "%s, prediction %.0f" % [label, predicted]
	var row: Rect2 = Rect2(0.0, 0.0, width, height)
	assert_eq(plan[&"word_texts"], [Names.BASIS, Names.EQUILIBRIUM, Names.OVERLORD], tag)
	var bar: Rect2 = plan[&"bar"]
	var band_ink: Rect2 = plan[&"band_ink"]
	var diamond: Rect2 = plan[&"diamond_ink"]
	for part: Rect2 in [bar, band_ink] as Array[Rect2]:
		assert_true(row.grow(0.5).encloses(part), "%s: %s inside the row" % [tag, part])
	assert_true(diamond.position.y >= -0.5 and diamond.end.y <= height + 0.5, "%s: the diamond %s in the row" % [tag, diamond])
	assert_true(bar.size.y >= 5.0, "%s: a bar one can see (%.1f)" % [tag, bar.size.y])
	assert_true(float(plan[&"tick_top"]) >= 0.0 and float(plan[&"tick_bottom"]) <= height + 0.01, "%s: ticks in the row" % tag)
	var words: Array = plan[&"word_rects"]
	for i: int in words.size():
		var word: Rect2 = words[i]
		assert_true(row.grow(0.5).encloses(word), "%s: name %d %s inside" % [tag, i, word])
		assert_false(word.intersects(bar) or word.intersects(band_ink) or word.intersects(diamond), "%s: name %d %s off the bar, the band and the diamond" % [tag, i, word])
		for j: int in range(i + 1, words.size()):
			assert_false(word.grow(2.0).intersects(words[j] as Rect2), "%s: names %d and %d apart" % [tag, i, j])
	# The names run in the bar's order and stand over it, from end to end: a
	# number in front of the bar never reads as "Basis 47%".
	assert_true((words[0] as Rect2).position.x < (words[1] as Rect2).position.x and (words[1] as Rect2).position.x < (words[2] as Rect2).position.x, tag)
	assert_true(absf((words[0] as Rect2).position.x - bar.position.x) <= 0.5 and absf((words[2] as Rect2).end.x - bar.end.x) <= 0.5,
		"%s: %s and %s over the bar's ends %s" % [tag, words[0], words[2], bar])
	# The numbers, where there is room for them, stand before the bar with the
	# word that says what they count over them; nothing stands after the bar.
	var number: Rect2 = plan[&"number_rect"]
	if number.has_area():
		assert_true(row.grow(0.5).encloses(number) and number.end.x <= bar.position.x, "%s: the numbers %s beside the bar" % [tag, number])
		assert_eq(String(plan[&"caption"]), I18n.t("Chaos"), "%s: the numbers have their word" % tag)
	else:
		assert_eq(bar.position.x, 0.0, "%s: without the numbers the bar takes their place" % tag)
	assert_true(bar.end.x >= width - 4.5, "%s: no sign after the bar, which ends at %.0f" % [tag, bar.end.x])


## At font scale 1.0 a phone held upright has all of it over the board, the
## word "Chaos" over its numbers; a side column has the names and no number,
## and in a row that is higher the numbers with their word under the bar.
func test_the_forms_at_font_scale_one() -> void:
	var upright: Dictionary = EntropyGauge.thin_fit(304.0, 12, true)
	assert_eq(upright[&"form"], EntropyGauge.FORM_OVER, "also on the narrowest phone, 320 px")
	assert_eq(float(upright[&"height"]), 24.0)
	assert_eq(String(EntropyGauge.thin_layout(304.0, 24.0, 12, true, 30.0, 70.0, 50.0)[&"caption"]), "Chaos")
	var wing: Dictionary = EntropyGauge.thin_fit(186.0, 12, true)
	assert_eq(wing[&"form"], EntropyGauge.FORM_ABOVE)
	assert_eq(int(wing[&"px"]), 12)
	assert_eq(float(wing[&"height"]), 24.0, "no higher than upright")
	assert_false((EntropyGauge.thin_layout(186.0, 24.0, 12, true, 30.0, 70.0, 50.0)[&"number_rect"] as Rect2).has_area(), "no number")


## Large text on a phone held upright (the gauge is 304 px wide on a 320 px
## phone, 340 on 360, 355 on 375, 382 on 402): both numbers stay beside the
## bar in the largest type that fits, and the gauge is no higher than the 36
## to 42 px it had with one number, so the board keeps its cells.
func test_large_text_keeps_the_numbers_on_a_phone() -> void:
	for wanted: int in [18, 24] as Array[int]:
		for width: float in [304.0, 324.0, 340.0, 355.0, 382.0] as Array[float]:
			var fit: Dictionary = EntropyGauge.thin_fit(width, wanted, true)
			var label: String = "%.0f wide, type %d: %s" % [width, wanted, str(fit)]
			assert_eq(fit[&"form"], EntropyGauge.FORM_OVER, label)
			assert_true(int(fit[&"px"]) >= 15, label)
			assert_true(float(fit[&"height"]) <= 38.0, label)
			var plan: Dictionary = EntropyGauge.thin_layout(width, float(fit[&"height"]), wanted, true, 30.0, 70.0, 85.0)
			assert_true((plan[&"number_rect"] as Rect2).has_area(), label)
	assert_eq(EntropyGauge.thin_fit(260.0, 24, true)[&"form"], EntropyGauge.FORM_ABOVE, "narrower than a phone: the names in a type one can read")


## THE NUMBERS (fault M6): "50% -> 35%" while a planned pulse changes the
## number that is written, else the one number.
func test_the_numbers_are_now_and_next() -> void:
	assert_eq(EntropyGauge.numbers(50.0, 35.0), [50, 35] as Array[int], "now, then after the pulse")
	assert_eq(EntropyGauge.numbers(35.0, 72.4), [35, 72] as Array[int])
	assert_eq(EntropyGauge.numbers(50.0, NAN), [50] as Array[int], "no plan (a pulse runs): one number")
	assert_eq(EntropyGauge.numbers(50.2, 49.8), [50] as Array[int], "the same number is not written twice")


## Every pair of numbers stands in the room the gauge keeps for them, so the
## bar never moves; now first in the reading direction, the arrow from now to
## next, nothing touching.
func test_the_numbers_fit_their_room_in_the_reading_direction() -> void:
	for code: StringName in [&"en", &"ru", &"he"] as Array[StringName]:
		I18n.apply(code)
		var rtl: bool = code == &"he"
		for px: int in [12, 18, 24] as Array[int]:
			var width: float = 1000.0
			var slot: Rect2 = EntropyGauge.thin_layout(width, float(px) * 2.0, px, true, 30.0, 70.0, 50.0, rtl)[&"number_rect"]
			assert_true(slot.has_area(), "%s %d: there is room" % [code, px])
			for now: int in [0, 8, 46, 88, 100] as Array[int]:
				for next: int in range(0, 101, 4):
					var values: Array[int] = EntropyGauge.numbers(float(now), float(next))
					var places: Dictionary = EntropyGauge.number_places(values, slot, px, rtl)
					var boxes: Array = places[&"boxes"]
					var label: String = "%s %d: %s in %s: %s" % [code, px, str(values), slot, str(places)]
					assert_eq(boxes.size(), values.size(), label)
					var first: Rect2 = boxes[0]
					assert_true(slot.grow(0.6).encloses(first), label)
					assert_near(first.end.x if rtl else first.position.x, slot.end.x if rtl else slot.position.x, label + ": now at the leading edge", 0.6)
					var arrow: Rect2 = places[&"arrow"]
					assert_eq(arrow.has_area(), values.size() == 2, label)
					if values.size() < 2:
						continue
					var second: Rect2 = boxes[1]
					assert_true(slot.grow(0.6).encloses(second) and slot.grow(0.6).encloses(arrow), label)
					var ordered: Array[Rect2] = [first, arrow, second]
					if rtl:
						ordered.reverse()
					assert_true(ordered[0].end.x + 2.0 <= ordered[1].position.x and ordered[1].end.x + 2.0 <= ordered[2].position.x, label + ": apart, in the reading direction")
					assert_eq((places[&"way"] as Vector2), Vector2.LEFT if rtl else Vector2.RIGHT, label + ": from now to next")
	I18n.apply(I18n.ENGLISH)


## THE NUMBERS' OWN ROW: where they have no room beside the bar, a row as
## high as tall_size() writes them with their word under it, on the names'
## and the bar's side of the edge; strip_size() stays the low one.
func test_a_higher_row_writes_the_numbers_under_the_bar() -> void:
	for scale: float in [1.0, 2.0] as Array[float]:
		var entry: Array = _at_font_scale(scale)
		for code: StringName in I18n.LANGUAGES:
			I18n.apply(code)
			var gauge: EntropyGauge = EntropyGauge.new()
			gauge.balance_hints = true
			for width: float in [186.0, 194.0, 230.0] as Array[float]:
				var low: Vector2 = gauge.strip_size(width)
				var tall: Vector2 = gauge.tall_size(width)
				var label: String = "%s, font %.1f, %.0f wide: %s and %s" % [code, scale, width, low, tall]
				assert_true(tall.y > low.y and tall.x <= width, label)
				var wanted: int = ThemePalette.font_size(12)
				var plan: Dictionary = EntropyGauge.thin_layout(width, tall.y, wanted, true, 30.0, 70.0, 50.0, code == &"he")
				var number: Rect2 = plan[&"number_rect"]
				assert_eq(plan[&"form"], EntropyGauge.FORM_UNDER, label)
				assert_eq((plan[&"word_texts"] as Array).size(), 3, label + ": the names stay")
				assert_true(number.has_area() and Rect2(0.0, 0.0, width, tall.y).grow(0.5).encloses(number), "%s: %s" % [label, number])
				assert_true(number.position.y >= (plan[&"band_ink"] as Rect2).end.y + 2.0 and number.position.y >= (plan[&"diamond_ink"] as Rect2).end.y + 2.0, "%s: %s under the bar" % [label, number])
				assert_eq(String(plan[&"caption"]), I18n.t("Chaos"), label)
				assert_false((plan[&"caption_rect"] as Rect2).grow(2.0).intersects(number), label + ": the word beside them")
				assert_eq((plan[&"bar"] as Rect2).position.x, 0.0, label + ": the bar keeps the whole width")
			assert_eq(gauge.tall_size(600.0), Vector2.ZERO, "beside the bar they need no row")
			gauge.balance_hints = false
			assert_eq(gauge.tall_size(150.0), Vector2.ZERO, "a lesson has none")
			gauge.free()
		_drop_settings(entry)
	I18n.apply(I18n.ENGLISH)
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)


## A lesson's gauge (no hints) keeps room for one number.
func test_a_lesson_keeps_room_for_one_number() -> void:
	var one: float = float(EntropyGauge.thin_fit(1000.0, 12, false)[&"least"])
	var two: float = float(EntropyGauge.thin_fit(1000.0, 12, true)[&"least"])
	assert_true(two >= one + 30.0, "%.0f and %.0f" % [one, two])


## A PULSE IN MOTION (fault F4) stops just before the line of an end: only
## where the wave ends does chaos end the try.
func test_a_pulse_in_motion_stops_before_an_end() -> void:
	assert_eq(EntropyGauge.held_value(82.0, 28.0, 72.0), 71.0, "level 62, wave 1: 82 with Overlord at 72")
	assert_eq(EntropyGauge.held_value(72.0, 28.0, 72.0), 71.0, "the line itself ends the try too")
	assert_eq(EntropyGauge.held_value(20.0, 28.0, 72.0), 29.0, "Basis")
	assert_eq(EntropyGauge.held_value(50.0, 28.0, 72.0), 50.0)
	assert_eq(EntropyGauge.held_value(71.5, 28.0, 72.0), 71.0, "71.5 would be written 72")
	var gauge: EntropyGauge = EntropyGauge.new()
	gauge.balance_hints = true
	gauge.overload_threshold = 72.0
	gauge.stagnation_threshold = 28.0
	gauge.set_running(82.0, false)
	assert_eq(gauge.get_chaos(), 71.0)
	assert_true(gauge.accessibility_name.contains("71"), "the name says what is shown: %s" % gauge.accessibility_name)
	gauge.set_chaos(82.0, false)
	assert_eq(gauge.get_chaos(), 82.0, "the wave ended there")
	gauge.free()


## A row lower than its names need: no names, the diamond then over the bar.
func test_a_low_row_drops_the_names() -> void:
	var plan: Dictionary = EntropyGauge.thin_layout(200.0, 18.0, 12, true, 30.0, 70.0, 50.0)
	assert_eq(plan[&"word_texts"], [])
	assert_true((plan[&"diamond_ink"] as Rect2).end.y <= float(plan[&"zone_top"]) + 0.5, "the diamond above the bar")
	assert_true((plan[&"bar"] as Rect2).end.y <= 18.0)


func test_names_drawn_and_strip_size() -> void:
	var gauge: EntropyGauge = EntropyGauge.new()
	gauge.balance_hints = true
	for width: float in [186.0, 382.0] as Array[float]:
		var strip: Vector2 = gauge.strip_size(width)
		assert_true(strip.x <= width, "never wider than its room (%s in %.0f)" % [strip, width])
		gauge.size = Vector2(width, strip.y)
		assert_eq(gauge.names_drawn(), PackedStringArray([Names.BASIS, Names.EQUILIBRIUM, Names.OVERLORD]), "%.0f wide" % width)
		gauge.size = Vector2(strip.x, strip.y)
		assert_eq(gauge.names_drawn().size(), 3, "and at its least width (%s)" % strip)
	gauge.free()


## The HUD gives the gauge the size it measured (strip_size()): the gauge has
## no minimum over that, whatever the font scale, or it would stand out of its
## row (a wing's gauge at font scale 2.0 writes its names in type 12).
func test_the_measured_row_is_never_under_the_minimum() -> void:
	for scale: float in [0.8, 1.0, 1.5, 2.0] as Array[float]:
		var entry: Array = _at_font_scale(scale)
		var gauge: EntropyGauge = EntropyGauge.new()
		gauge.balance_hints = true
		gauge.apply_theme()
		for width: float in [186.0, 262.0, 340.0] as Array[float]:
			var strip: Vector2 = gauge.strip_size(width)
			var least: Vector2 = gauge.get_combined_minimum_size()
			assert_true(least.x <= strip.x + 0.5 and least.y <= strip.y + 0.5, "font %.1f, %.0f wide: minimum %s, measured %s" % [scale, width, least, strip])
		gauge.free()
		_drop_settings(entry)
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)


## The settings UiStyle.font_scale() reads, at `scale` in memory only (the
## autoload, or a scratch one where it is not in the tree): [node, added
## here, the scale before].
func _at_font_scale(scale: float) -> Array:
	var node: Node = tree.root.get_node_or_null(^"SettingsManager")
	var added: bool = node == null
	if added:
		node = SettingsScript.new()
		node.set(&"settings_path", SCRATCH_SETTINGS)
		node.call(&"load_from_disk")
		node.name = "SettingsManager"
		tree.root.add_child(node)
	var old: float = float(node.get(&"font_scale"))
	node.set(&"font_scale", scale)
	return [node, added, old]


func _drop_settings(entry: Array) -> void:
	var node: Node = entry[0]
	node.set(&"font_scale", entry[2])
	if entry[1]:
		tree.root.remove_child(node)
		node.free()


## A lesson reads from the gauge itself where its names stand, where its dot
## is and how narrow it may get, with the HUD's hints and without them.
func test_what_a_lesson_asks_the_gauge() -> void:
	var gauge: EntropyGauge = EntropyGauge.new()
	for hints: bool in [false, true]:
		gauge.balance_hints = hints
		var least: float = EntropyGauge.least_width()
		assert_true(gauge.strip_size(least).x <= least, "the least width holds the names")
		gauge.size = Vector2(least, gauge.strip_size(least).y)
		assert_eq(gauge.names_drawn().size(), 3, "three names at %.0f" % least)
		assert_eq(EntropyGauge.thin_fit(least - 2.0, UiStyle.MIN_TEXT_PX, hints)[&"form"], EntropyGauge.FORM_BARE, "and not under it")
		var rects: Array[Rect2] = gauge.name_rects()
		assert_eq(rects.size(), 3)
		for rect: Rect2 in rects:
			assert_true(Rect2(Vector2.ZERO, gauge.size).grow(0.5).encloses(rect), "%s inside %s" % [rect, gauge.size])
		assert_true(gauge.marker_x(20.0) < gauge.marker_x(50.0) and gauge.marker_x(50.0) < gauge.marker_x(80.0), "hotter is further right")
	gauge.free()


# ----------------------------------------------------------------------------
# THE SCALE: one thermometer, cold at the left, hot at the right
# ----------------------------------------------------------------------------

## Cold (Basis) lies left of the zone and hot (Overlord) right of it, so a
## bar never shows the hot colour at the cold end (fault 170); the parts
## cover the bar without a hole, whatever the level's numbers.
func test_the_scale_runs_from_cold_to_hot() -> void:
	for numbers: Array in [[5.0, 30.0, 70.0, 95.0], [30.0, 40.0, 60.0, 62.0], [0.0, 40.0, 60.0, 100.0], [20.0, 20.0, 80.0, 80.0]]:
		var parts: Array[Dictionary] = EntropyGauge.scale_parts(50.0, 200.0, numbers[0], numbers[1], numbers[2], numbers[3])
		var roles: Array = parts.map(func(part: Dictionary) -> StringName: return part[&"role"])
		var order: Array[StringName] = [EntropyGauge.PART_BASIS, EntropyGauge.PART_COLD, EntropyGauge.PART_ZONE, EntropyGauge.PART_HOT, EntropyGauge.PART_OVERLORD]
		var last: int = -1
		for role: StringName in roles:
			assert_true(order.find(role) > last, "%s: %s in the scale's order" % [numbers, roles])
			last = order.find(role)
		assert_true(roles.has(EntropyGauge.PART_ZONE), "%s: the zone is there" % [numbers])
		assert_near(float(parts[0][&"from"]), 50.0, "%s: from the bar's left" % [numbers], 0.001)
		assert_near(float(parts[parts.size() - 1][&"to"]), 250.0, "%s: to its right" % [numbers], 0.001)
		for i: int in range(1, parts.size()):
			assert_near(float(parts[i][&"from"]), float(parts[i - 1][&"to"]), "%s: no hole" % [numbers], 0.001)
			assert_true(float(parts[i][&"to"]) > float(parts[i][&"from"]), "%s: no empty part" % [numbers])


## Where a level has no Basis (its limit is 0) or no Overlord (100), that end
## has no part of its own.
func test_an_end_that_cannot_be_reached_has_no_part() -> void:
	var parts: Array[Dictionary] = EntropyGauge.scale_parts(0.0, 100.0, 0.0, 40.0, 60.0, 100.0)
	for part: Dictionary in parts:
		assert_true(part[&"role"] != EntropyGauge.PART_BASIS and part[&"role"] != EntropyGauge.PART_OVERLORD, str(part))


## A plan that changes nothing: the dot stands inside the diamond at every
## font size, so "after the pulse" can still be seen (the diamond is drawn
## over the dot, and its edge lies outside the dot's dark rim).
func test_the_dot_fits_into_the_diamond() -> void:
	for px: int in [12, 14, 16, 18, 20, 24]:
		for extra: float in [0.0, 4.0]:
			var height: float = float(px) * 2.0 + extra
			var plan: Dictionary = EntropyGauge.thin_layout(330.0, height, px, true, 40.0, 60.0, 46.0)
			if (plan[&"word_texts"] as Array).is_empty():
				continue
			assert_true(float(plan[&"diamond_radius"]) >= float(plan[&"dot_radius"]), "font %d, %.0f px: the diamond %.1f holds the dot %.1f" % [px, height, plan[&"diamond_radius"], plan[&"dot_radius"]])


## Now is a filled dot, after the pulse a hollow diamond, and a line joins
## them while they are apart; the dot stays on the bar at 0 and at 100.
func test_now_and_after_the_pulse() -> void:
	for value: float in [0.0, 47.0, 100.0]:
		var plan: Dictionary = EntropyGauge.thin_layout(360.0, 24.0, 12, true, 40.0, 60.0, 80.0)
		var x: float = EntropyGauge.dot_x(plan, value)
		var radius: float = plan[&"dot_radius"]
		assert_true(radius >= 3.5, "the dot can be seen (%.1f)" % radius)
		var ahead: Rect2 = EntropyGauge.thin_layout(360.0, 24.0, 12, true, 40.0, 60.0, value)[&"diamond_ink"]
		assert_true(ahead.position.x >= float(plan[&"left"]) - 0.01 and ahead.end.x <= float(plan[&"left"]) + float(plan[&"bar_w"]) + 0.01, "at %d the diamond stands on the bar" % int(value))
		assert_true(x - radius >= float(plan[&"left"]) - 0.01 and x + radius <= float(plan[&"left"]) + float(plan[&"bar_w"]) + 0.01, "at %d the dot stands on the bar" % int(value))
