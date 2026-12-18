extends "res://tests/test_base.gd"
## The HUD parts' pure rules: flow_lines() matches HFlowContainer (the
## header's count and combo lines are HFlowContainers), portrait_floor() the
## cell floor an upright board keeps, the wave readout's spoken wave and its
## narrow forms (no heading before a pip wraps), and the level line's short
## form ("Lv 25: ...") only when the full one does not fit. Also the Dark
## Stage boxes: UiStyle.calm_box() (never bordered, a soft edge no wider than
## its padding, flat in high contrast) and UiStyle.pill_box() (the glass
## pill, focus ring with a gap, no halo in high contrast or under reduced
## motion), the language button's glass width (the flag inside the pill's
## round ends), and the waiting Observer in the HUD's Observers readout
## (its own rules: test_observers_readout). The layout itself (which
## part goes where, what gives way) is BoardLayout's: test_board_layout.

const Hud := preload("res://src/ui/hud.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const StageLight := preload("res://src/ui/stage_light.gd")


func test_flow_lines_wrap_like_hflowcontainer() -> void:
	var widths: Array[float] = [100.0, 100.0, 100.0]
	assert_eq(Hud.flow_lines(widths, 320.0, 10.0), [0, 0, 0] as Array[int], "100 + 10 + 100 + 10 + 100 = 320 fits")
	assert_eq(Hud.flow_lines(widths, 319.0, 10.0), [0, 0, 1] as Array[int], "one pixel less wraps the last")
	assert_eq(Hud.flow_lines(widths, 319.6, 10.0), [0, 0, 0] as Array[int], "half a pixel of rounding fits")
	var wide: Array[float] = [400.0, 50.0]
	assert_eq(Hud.flow_lines(wide, 300.0, 10.0), [0, 1] as Array[int], "a line's first part always goes on it")
	assert_eq(Hud.flow_lines([] as Array[float], 300.0, 10.0), [] as Array[int])


func test_portrait_floor_by_phone_and_level() -> void:
	var phone: Vector2 = Vector2(390.0, 664.0)
	for level: int in [1, 35, 46]:
		assert_eq(Hud.portrait_floor(phone, level), 44.0, "level %d keeps 44 px cells" % level)
	for level: int in [47, 60, 64]:
		assert_eq(Hud.portrait_floor(phone, level), 28.0, "level %d keeps 28 px cells" % level)
	for small: Vector2 in [Vector2(360.0, 560.0), Vector2(375.0, 553.0), Vector2(320.0, 460.0)]:
		for level: int in [1, 64]:
			assert_eq(Hud.portrait_floor(small, level), UiStyle.PORTRAIT_MIN_CELL, "%s level %d" % [str(small), level])
	assert_eq(UiStyle.PORTRAIT_MIN_CELL, 24.0)


# Small-phone rule (spec 15.35): small is under 360 wide or under 600
# tall. A 360-wide Android, and a 375x635 iPhone with Safari's bars, keep 44.
func test_small_phone_rule() -> void:
	assert_eq(Hud.portrait_floor(Vector2(360.0, 664.0), 1), 44.0, "360x664 level 1")
	assert_eq(Hud.portrait_floor(Vector2(360.0, 612.0), 1), 44.0, "360x612 level 1")
	assert_eq(Hud.portrait_floor(Vector2(375.0, 553.0), 1), 24.0, "375x553 level 1")
	assert_eq(Hud.portrait_floor(Vector2(320.0, 460.0), 1), 24.0, "320x460 level 1")
	assert_eq(Hud.portrait_floor(Vector2(390.0, 664.0), 47), 28.0, "390x664 level 47")
	assert_eq(Hud.portrait_floor(Vector2(375.0, 635.0), 1), 44.0, "375x635 level 1")


func _wave(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in count:
		out.append({"source_index": i, "type": i % 4, "count": 3, "density": 1, "pos": Vector2i(0, i), "dir": GameTypes.DIR_RIGHT})
	return out


func test_wave_readout_speaks_the_wave() -> void:
	var entries: Array[Dictionary] = _wave(2)
	entries[1]["density"] = 2
	entries[1]["count"] = 1
	var indicator: WaveIndicator = WaveIndicator.new()
	indicator.set_wave_particles(entries)
	assert_eq(indicator.accessibility_description,
		"Next wave: 3 Amplitude circle particles from Emitter 1, moving right; 1 Frequency square particle of density 2 from Emitter 2, moving right.")
	indicator.set_wave_particles(entries, "This wave")
	assert_true(indicator.accessibility_description.begins_with("This wave: "), "the replay's caption")
	indicator.set_wave_particles([] as Array[Dictionary])
	assert_eq(indicator.accessibility_description, "Next wave: nothing enters the grid.")
	indicator.set_wave_particles([] as Array[Dictionary], "Waves", "No more waves.")
	assert_eq(indicator.accessibility_description, "No more waves.", "a level that is over")
	indicator.free()


## NARROW (WaveIndicator's header): too narrow for one line, the readout
## drops its heading before a pip wraps; narrower still, the heading stays
## and all the pips go under the text together.
func test_wave_readout_drops_its_heading_before_a_pip_wraps() -> void:
	var indicator: WaveIndicator = WaveIndicator.new()
	indicator.set_waves(0, 3)
	var full: Vector2 = indicator.strip_size(INF)
	assert_eq(indicator.narrow_form(full.x), &"line", "its natural width: one line with the heading")
	var one_line: float = full.y
	var layout: Dictionary = indicator._layout(full.x)
	assert_true(float(layout["heading_w"]) > 0.0, "the heading is drawn")
	# A wing: narrower than the heading + readout + pips.
	var wing: float = full.x - 20.0
	assert_eq(indicator.narrow_form(wing), &"bare", "20 px short: the heading goes")
	var bare: Vector2 = indicator.strip_size(wing)
	assert_eq(bare.y, one_line, "still one line high")
	assert_true(bare.x <= wing, "inside the width given (%s)" % str(bare))
	layout = indicator._layout(bare.x)
	assert_eq(float(layout["heading_w"]), 0.0, "no heading")
	assert_eq(float(layout["text_x"]), 0.0, "the readout leads")
	var pips: Array = layout["pips"]
	assert_eq(pips.size(), 3)
	for pip: Rect2 in pips:
		assert_eq(pip.position.y, (pips[0] as Rect2).position.y, "every pip on the text's line")
		assert_true(pip.end.x <= bare.x + 0.5, "every pip inside the width (%s in %.0f)" % [str(pip), bare.x])
	# The same form in every state of the level.
	indicator.set_waves(1, 3, true)
	assert_eq(indicator.narrow_form(wing), &"bare", "the replay keeps the form")
	indicator.set_waves(3, 3, false, true)
	assert_eq(indicator.narrow_form(wing), &"bare", "the level's end keeps the form")
	assert_true(indicator.describe().length() > 0, "the accessible name is still said")
	# Too narrow even without the heading: heading back, all pips under.
	indicator.set_waves(0, 8)
	var tight: float = 110.0
	assert_eq(indicator.narrow_form(tight), &"under", "8 waves in 110 px")
	layout = indicator._layout(tight)
	assert_true(float(layout["heading_w"]) > 0.0, "the heading is back")
	pips = layout["pips"]
	var line_h: float = float(layout["line_h"])
	for pip: Rect2 in pips:
		assert_true(pip.position.y >= line_h, "no pip is left beside the text (%s)" % str(pip))
		assert_true(pip.end.x <= tight + 0.5, "every pip inside the width (%s)" % str(pip))
	assert_eq(indicator.strip_size(tight).y, float(layout["height"]), "strip_size() gives that height")
	indicator.free()


func test_calm_box_is_never_bordered() -> void:
	var box: CalmShadeBox = UiStyle.calm_box_for(8.0, 6.0, false)
	assert_near(box.get_margin(SIDE_LEFT), 8.0, "its padding")
	assert_near(box.get_margin(SIDE_TOP), 6.0)
	assert_true(box.feather > 0.0, "a soft edge")
	assert_true(box.feather <= 6.0 + 0.001, "no wider than the padding: text sits on the full shade")
	assert_true(box.shade.a < 1.0, "a shade, not a panel")
	assert_eq(box.shade, UiStyle.color_for(&"calm.shade", false), "in calm.shade")
	assert_false("border_width" in box, "a CalmShadeBox has no border at all")
	var small: CalmShadeBox = UiStyle.calm_box_for(4.0, 3.0, false)
	assert_near(small.feather, 3.0, "the padding caps the soft edge")


func test_calm_box_in_high_contrast_is_flat_calm_shade() -> void:
	var box: CalmShadeBox = UiStyle.calm_box_for(4.0, 4.0, true)
	assert_eq(box.feather, 0.0, "no soft edge")
	assert_eq(box.shade, UiStyle.color_for(&"calm.shade", true), "calm.shade, the colour the contrast pairs check (calm.ground)")
	assert_eq(UiStyle.color_for(&"calm.shade", true), UiStyle.color_for(&"calm.ground", true))


func test_calm_shade_outline_stays_in_the_rect() -> void:
	var rect: Rect2 = Rect2(Vector2(0.0, 0.0), Vector2(300.0, 80.0))
	var points: PackedVector2Array = CalmShadeBox.rounded_points(rect, 8.0)
	assert_eq(points.size(), 4 * (CalmShadeBox.ARC_POINTS + 1), "same count at any radius (bands join)")
	for point: Vector2 in points:
		assert_true(rect.grow(0.01).has_point(point), "%s inside %s" % [str(point), str(rect)])
	assert_false(points.has(Vector2.ZERO), "round corners: the corner itself is not on the outline")


func test_pill_box_has_no_halo_in_high_contrast_or_reduced_motion() -> void:
	var lit: GlassPillBox = UiStyle.pill_box_for(&"focus", false, false)
	assert_true(lit.halo.a > 0.0 and lit.halo_width > 0.0, "a halo in the normal mode")
	for case: Array in [[true, false], [false, true], [true, true]]:
		var box: GlassPillBox = UiStyle.pill_box_for(&"focus", case[0], case[1])
		assert_eq(box.halo.a, 0.0, "no halo (high contrast %s, reduced motion %s)" % [str(case[0]), str(case[1])])
		assert_true(box.ring.a > 0.0, "the focus ring stays")
	var hc: GlassPillBox = UiStyle.pill_box_for(&"normal", true, false)
	assert_eq(hc.fill.a, 1.0, "an opaque fill in high contrast")
	assert_eq(hc.edge_width, float(UiStyle.BORDER_CONTROL))


func test_glass_flag_stays_inside_the_pill() -> void:
	# A glass language button: a 30 x 20 flag and its chevron (14 px), 44
	# high. `full`: the HUD's opener, whose pill is the whole button; else
	# the title's toggle, inset by GLASS_INSET. The rim checked is the one
	# the button draws (glass_rim_reach()), in both contrast modes.
	var content: Vector2 = Vector2(44.0, 20.0)
	var height: float = 44.0
	for full: bool in [true, false]:
		var width: float = LanguagePicker.FlagButton.glass_width(content, height, full)
		assert_eq(width, ceilf(width), "a whole number of pixels (%.2f)" % width)
		var size: Vector2 = Vector2(width, height)
		var pill: Rect2 = LanguagePicker.FlagButton.pill_rect_in(size, full)
		assert_eq(pill.size.y, 44.0 if full else 44.0 - 2.0 * LanguagePicker.FlagButton.GLASS_INSET, "full %s: the pill's height" % str(full))
		# The rim's corners clear the pill's edge in both contrast modes (1 px
		# wide, 2 px in high contrast).
		var origin: Vector2 = ((size - content) * 0.5).round()
		for hc: bool in [false, true]:
			var reach: float = LanguagePicker.FlagButton.glass_rim_reach(hc)
			assert_true(reach <= LanguagePicker.FlagButton.GLASS_RIM, "the drawn rim is within the reach glass_width() keeps room for")
			var rim: Rect2 = Rect2(origin, Vector2(30.0, 20.0)).grow(reach)
			var edge_px: float = UiStyle.pill_box_for(&"normal", hc, false).edge_width
			var inside_edge: PackedVector2Array = GlassPillBox.capsule_points(pill.grow(-edge_px))
			for corner: Vector2 in [rim.position, Vector2(rim.end.x, rim.position.y), Vector2(rim.position.x, rim.end.y)]:
				assert_true(Geometry2D.is_point_in_polygon(corner, inside_edge), "full %s hc %s: rim corner %s inside the pill's edge %s" % [str(full), str(hc), str(corner), str(pill)])
	assert_true(LanguagePicker.FlagButton.glass_width(content, height) > 58.0, "the inset pill is wider than the old 58 px button")


func test_pill_box_rings_focus_with_a_gap() -> void:
	var normal: GlassPillBox = UiStyle.pill_box(&"normal")
	var focus: GlassPillBox = UiStyle.pill_box(&"focus")
	assert_eq(normal.ring.a, 0.0, "no ring without focus")
	assert_true(focus.ring_width >= float(UiStyle.BORDER_FOCUS), "a focus ring")
	assert_eq(focus.ring, UiStyle.color(&"focus.ring"), "in focus.ring")
	assert_eq(focus.gap_color, UiStyle.color(&"focus.gap"), "with focus.gap inside it")
	assert_true(focus.ring_gap > 0.0)
	assert_true(normal.edge_width >= 1.0, "an edge on the pill")
	assert_eq(normal.fill, UiStyle.color(&"glass.black"), "black glass")


func test_capsule_points_stay_in_the_rect() -> void:
	var rect: Rect2 = Rect2(Vector2(2.0, 4.0), Vector2(60.0, 36.0))
	var points: PackedVector2Array = GlassPillBox.capsule_points(rect)
	assert_true(points.size() > 8)
	for point: Vector2 in points:
		assert_true(rect.grow(0.01).has_point(point), "%s inside %s" % [str(point), str(rect)])


## One zone entry as the board gives it to Hud.set_zones() (spec 15.29:
## `waits` marks a waiting Observer, `waiting` its marks, `need` required +
## marks).
func _zone(required: int, marks: int, waits: bool, delivered: int = 0) -> Dictionary:
	var accepts: Array[int] = [0]
	return {
		"zone_index": 0, "pos": Vector2i(1, 1), "accepts": accepts, "delivered": delivered,
		"required": required, "waiting": marks, "need": required + marks,
		"state": GameTypes.zone_state(delivered, required + marks), "met": delivered == required + marks, "waits": waits,
	}


## A landscape HUD, built by hand (the test runner's tree does not call
## _ready() on what a test adds).
func _built_hud() -> Hud:
	var hud: Hud = Hud.new()
	tree.root.add_child(hud)
	if not hud.is_node_ready():
		hud._ready()
	return hud


## The width the HUD's Observers readout asks for (its strip_size(); the
## cached combined minimum size follows a frame later).
func _readout_w(hud: Hud) -> float:
	return hud.observers_readout.strip_size(1000.0).x


func test_waiting_readout_never_widens() -> void:
	var hud: Hud = _built_hud()
	hud.set_level_title(16, "Test")
	hud.set_zones([_zone(9, 0, true)] as Array[Dictionary])
	var first: float = _readout_w(hud)
	assert_eq(hud.zone_waiting_marks(0), 0)
	for marks: int in [1, 2, 3, 2, 1, 0, 3]:
		hud.set_zones([_zone(9, marks, true, marks)] as Array[Dictionary])
		assert_eq(hud.zone_waiting_marks(0), marks, "the readout keeps the marks it was given")
		assert_eq(_readout_w(hud), first, "need %d with %d marks keeps the first wave's width" % [9 + marks, marks])
	# A waiting level reserves the wait chip with three marks from the start:
	# wider than the same Observer when it does not wait.
	hud.set_level_title(17, "Plain")
	hud.set_zones([_zone(9, 0, false)] as Array[Dictionary])
	var plain: float = _readout_w(hud)
	assert_true(first > plain, "a waiting readout is wider than a plain one (%.1f vs %.1f)" % [first, plain])
	hud.free()


func test_waiting_readout_says_how_long_it_waited() -> void:
	var hud: Hud = _built_hud()
	hud.set_level_title(16, "Test")
	hud.set_zones([_zone(4, 0, true)] as Array[Dictionary])
	var readout: Control = hud.observers_readout
	assert_false(readout.accessibility_description.contains("waited"), "no marks, no waiting sentence")
	hud.set_zones([_zone(4, 2, true, 1)] as Array[Dictionary])
	assert_true(readout.accessibility_description.contains("O1 has waited 2 waves; it now asks for 6."), readout.accessibility_description)
	assert_true(readout.accessibility_description.contains("1 of 6"), "it counts against the need (%s)" % readout.accessibility_description)
	hud.set_zones([_zone(4, 1, true, 3)] as Array[Dictionary])
	assert_true(readout.accessibility_description.contains("O1 has waited 1 wave; it now asks for 5."), readout.accessibility_description)
	hud.free()


func test_level_title_shortens_only_when_it_does_not_fit() -> void:
	var font: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	var px: int = 24
	var name_text: String = "Fragment, Gather, Resolve"
	var full: String = "Level 25: %s" % name_text
	var full_width: float = font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	assert_eq(Hud.short_level_title(25, name_text, font, px, full_width + 10.0), full, "fits: full form")
	assert_eq(Hud.short_level_title(25, name_text, font, px, full_width - 10.0), "Lv 25: %s" % name_text, "too wide: short form")
	assert_eq(Hud.short_level_title(25, name_text, font, px, 20.0), "Lv 25: %s" % name_text, "far too wide: short form (the label adds ...)")
	assert_eq(Hud.short_level_title(3, "Two Gaps", null, px, 10.0), "Level 3: Two Gaps", "no font yet: full form")
	assert_eq(Hud.short_level_title(3, "Two Gaps", font, px, 0.0), "Level 3: Two Gaps", "not laid out yet: full form")



## THE SCORE'S ROOM (Hud's HEADER TEXT): a centred one-line count line
## moves by half the score's trailing room, never past the view's edge and
## never backwards, by whole pixels.
func test_count_line_ink_shift() -> void:
	assert_eq(Hud.ink_shift(98.0, 400.0), 49.0, "half the room")
	assert_eq(Hud.ink_shift(99.0, 400.0), 49.0, "whole pixels")
	assert_eq(Hud.ink_shift(98.0, 20.0), 20.0, "at most the room to the view's edge")
	assert_eq(Hud.ink_shift(98.0, -5.0), 0.0, "none when the line is at the edge")
	assert_eq(Hud.ink_shift(0.0, 400.0), 0.0, "none without trailing room")


## PULSE READY (Hud's header): the lifted halo's level rises and falls at
## the stage lights' pace, never faster than UiStyle.LIGHT_EASE_MIN, and
## ends exactly on 0 or 1.
func test_pulse_ready_level_eases() -> void:
	assert_true(StageLight.RISE_SECONDS >= UiStyle.LIGHT_EASE_MIN and StageLight.FALL_SECONDS >= UiStyle.LIGHT_EASE_MIN)
	assert_near(Hud.pulse_ready_step(0.0, true, StageLight.RISE_SECONDS * 0.5), 0.5, "half way after half the rise")
	assert_eq(Hud.pulse_ready_step(0.0, true, StageLight.RISE_SECONDS), 1.0, "full after the rise")
	assert_eq(Hud.pulse_ready_step(0.9, true, 10.0), 1.0, "never above 1")
	assert_near(Hud.pulse_ready_step(1.0, false, StageLight.FALL_SECONDS * 0.25), 0.75, "a quarter down after a quarter of the fall")
	assert_eq(Hud.pulse_ready_step(1.0, false, StageLight.FALL_SECONDS), 0.0, "dark after the fall")
	assert_eq(Hud.pulse_ready_step(0.1, false, 10.0), 0.0, "never below 0")
	assert_eq(Hud.pulse_ready_step(0.4, true, 0.0), 0.4, "no time, no change")
	assert_eq(Hud.pulse_ready_step(0.4, false, -1.0), 0.4, "time never runs backwards")
	# No frame moves it faster than the slowest allowed ease.
	var level: float = 0.0
	var seconds: float = 0.0
	while level < 1.0 and seconds < 5.0:
		level = Hud.pulse_ready_step(level, true, 1.0 / 60.0)
		seconds += 1.0 / 60.0
	assert_true(seconds >= UiStyle.LIGHT_EASE_MIN - 0.02, "0 to full took %.3f s" % seconds)


## The ready halo is the planning halo made stronger and wider: more alpha
## and more reach, the same colour, and nothing at all where the planning
## halo is off (high contrast, reduced motion: UiStyle.glow_color() gives
## alpha 0).
func test_pulse_ready_halo_is_stronger_only() -> void:
	var base: Color = Color(UiStyle.color(&"stage.fill"), UiStyle.GLOW_ALPHA_MAX)
	assert_eq(Hud.pulse_ready_halo(base, 0.0), base, "level 0: the planning halo itself")
	var full: Color = Hud.pulse_ready_halo(base, 1.0)
	assert_true(full.a > base.a + 0.1, "level 1 is clearly brighter (%.2f against %.2f)" % [full.a, base.a])
	assert_true(full.a <= 1.0)
	assert_eq(Color(full, 1.0), Color(base, 1.0), "the same colour")
	var half: Color = Hud.pulse_ready_halo(base, 0.5)
	assert_true(half.a > base.a and half.a < full.a, "it eases between the two")
	assert_eq(Hud.pulse_ready_halo(base, 7.0), full, "the level is held to 0..1")
	assert_eq(Hud.pulse_ready_halo(Color(base, 0.0), 1.0).a, 0.0, "no halo where the planning halo is off")
	var dim: Color = Color(UiStyle.color(&"stage.fill"), UiStyle.GLOW_ALPHA_MIN)
	assert_true(Hud.pulse_ready_halo(dim, 1.0).a > UiStyle.GLOW_ALPHA_MAX, "ready at the breath's low point is still above the planning peak")
	assert_eq(Hud.pulse_ready_halo_width(0.0), UiStyle.GLOW_WIDTH * 1.5, "level 0: the planning halo's width")
	assert_true(Hud.pulse_ready_halo_width(1.0) > Hud.pulse_ready_halo_width(0.0), "level 1 reaches further")
	assert_true(Hud.pulse_ready_halo_width(0.5) > Hud.pulse_ready_halo_width(0.0) and Hud.pulse_ready_halo_width(0.5) < Hud.pulse_ready_halo_width(1.0))



## OBSERVER TAP (spec 15.30 amendment 2026-12-12): the Observer's ready halo
## is Pulse's ready halo faded in by the level: nothing at 0 (an Observer has
## no planning halo), Pulse's at 1, the same colour, never where the
## planning halo is off.
func test_observer_ready_halo_is_pulses_faded_in() -> void:
	var base: Color = Color(UiStyle.color(&"stage.fill"), UiStyle.GLOW_ALPHA_MAX)
	assert_eq(Hud.observer_ready_halo(base, 0.0).a, 0.0, "level 0: nothing")
	assert_eq(Hud.observer_ready_halo(base, 1.0), Hud.pulse_ready_halo(base, 1.0), "level 1: Pulse's ready halo")
	var half: float = Hud.observer_ready_halo(base, 0.5).a
	assert_true(half > 0.0 and half < Hud.pulse_ready_halo(base, 1.0).a, "it eases between")
	assert_eq(Color(Hud.observer_ready_halo(base, 0.5), 1.0), Color(base, 1.0), "the same colour (stage.fill, no red)")
	assert_eq(Hud.observer_ready_halo(Color(base, 0.0), 1.0).a, 0.0, "off where the planning halo is off")
	assert_eq(Hud.observer_ready_halo(base, 9.0), Hud.observer_ready_halo(base, 1.0), "the level is held to 0..1")


## set_pulse_ready() on a real HUD: the level follows it through
## step_pulse_ready(), the Pulse button keeps its size, and it is dropped
## at once when the HUD leaves planning.
func test_set_pulse_ready_on_the_hud() -> void:
	var hud: Hud = _built_hud()
	hud.set_process(false)
	assert_false(hud.pulse_ready(), "not ready at first")
	assert_eq(hud.pulse_ready_level(), 0.0)
	var size_before: Vector2 = hud.pulse_button.get_combined_minimum_size()
	hud.set_pulse_ready(true)
	assert_true(hud.pulse_ready())
	if UiStyle.reduced_motion() or UiStyle.high_contrast():
		assert_eq(hud.pulse_ready_level(), 1.0, "no ease where nothing is drawn")
	else:
		assert_eq(hud.pulse_ready_level(), 0.0, "it does not jump")
		hud.step_pulse_ready(StageLight.RISE_SECONDS * 0.5)
		assert_near(hud.pulse_ready_level(), 0.5)
		hud.step_pulse_ready(StageLight.RISE_SECONDS)
		assert_eq(hud.pulse_ready_level(), 1.0)
		hud.set_pulse_ready(false)
		assert_eq(hud.pulse_ready_level(), 1.0, "it does not cut")
		hud.step_pulse_ready(StageLight.FALL_SECONDS * 0.5)
		assert_near(hud.pulse_ready_level(), 0.5)
		hud.set_pulse_ready(true)
		hud.step_pulse_ready(StageLight.RISE_SECONDS)
	assert_eq(hud.pulse_button.get_combined_minimum_size(), size_before, "Pulse keeps its size")
	hud.set_mode(Hud.MODE_REPLAY)
	assert_true(hud.pulse_ready(), "the replay does not forget what was asked")
	assert_eq(hud.pulse_ready_level(), 1.0, "the level waits at its target while the HUD does not plan")
	hud.set_pulse_ready(false)
	assert_eq(hud.pulse_ready_level(), 0.0, "outside planning nothing is drawn, so it is dropped at once")
	hud.set_mode(Hud.MODE_PLAN)
	hud.set_process(false)
	assert_eq(hud.pulse_ready_level(), 0.0, "the next wave starts with no lifted halo")
	hud.free()
