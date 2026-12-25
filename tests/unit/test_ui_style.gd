extends "res://tests/test_base.gd"
## UiStyle (src/ui/ui_style.gd) and ChamferStyleBox (src/ui/chamfer_stylebox.gd):
## the Synth Console tokens (spec 15.15). Checks every listed contrast pair in
## both contrast modes and every colour-blind mode, that chrome accents stay
## away from operator and particle colours (simulated colour vision, CIELAB
## distance and hue), that both fonts load, that the Theme builds with its
## type variations, and that the chamfer box draws and sizes itself. Pure:
## no SettingsManager is involved (color_for / tokens take the mode).

const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const BeadTextures := preload("res://src/ui/look/bead_textures.gd")

const STAGE_TOKENS: Array[StringName] = [&"board.bg", &"board.grid", &"surface.glass", &"glass.highlight",
	&"light.solus", &"stage.fill", &"stage.chaos", &"stage.muted"]

const MODES: Array[StringName] = [&"off", &"deuteranopia", &"protanopia", &"tritanopia"]
## Smallest CIELAB (CIE76) distance between a chrome accent and any operator
## or particle colour, as that colour vision sees both.
const MIN_DELTA_E: float = 20.0
## Smallest hue difference (degrees) between a saturated chrome accent and any
## operator or particle colour, in normal colour vision.
const MIN_HUE_DEGREES: float = 30.0

## Machado, Oliveira & Fernandes 2009, severity 1.0, linear RGB.
const SIMULATION: Dictionary = {
	&"deuteranopia": [
		Vector3(0.367322, 0.860646, -0.227968),
		Vector3(0.280085, 0.672501, 0.047413),
		Vector3(-0.011820, 0.042940, 0.968881)],
	&"protanopia": [
		Vector3(0.152286, 1.052583, -0.204868),
		Vector3(0.114503, 0.786281, 0.099216),
		Vector3(-0.003882, -0.048116, 1.051998)],
	&"tritanopia": [
		Vector3(1.255528, -0.076749, -0.178779),
		Vector3(-0.078411, 0.930809, 0.147602),
		Vector3(0.004733, 0.691367, 0.303900)],
}


# ----------------------------------------------------------------------------
# Tokens and contrast
# ----------------------------------------------------------------------------

func test_every_mode_defines_every_token() -> void:
	var names: Array[StringName] = UiStyle.token_names()
	assert_true(names.size() >= 30, "the token table is filled")
	for hc: bool in [false, true]:
		for mode: StringName in MODES:
			var table: Dictionary = UiStyle.tokens(hc, mode)
			for token: StringName in names:
				assert_true(table.has(token), "%s has %s (hc=%s)" % [mode, token, hc])
	for token: StringName in UiStyle.TOKENS_HIGH_CONTRAST.keys():
		assert_true(UiStyle.TOKENS_NORMAL.has(token), "%s exists in normal mode too" % token)


func test_contrast_ratio_matches_wcag() -> void:
	assert_near(UiStyle.contrast_ratio(Color.BLACK, Color.WHITE), 21.0, "black on white", 0.01)
	assert_near(UiStyle.contrast_ratio(Color.WHITE, Color.WHITE), 1.0, "same colour")
	assert_near(UiStyle.contrast_ratio(Color("#767676"), Color.WHITE), 4.54, "WCAG grey", 0.01)


func test_contrast_pairs_pass_in_every_mode() -> void:
	for hc: bool in [false, true]:
		for mode: StringName in MODES:
			for pair: Array in UiStyle.CONTRAST_PAIRS:
				var fg: StringName = pair[0]
				var bg: StringName = pair[1]
				var minimum: float = pair[2]
				var drawn: Array[Color] = UiStyle.pair_as_drawn(fg, bg, hc, mode)
				var ratio: float = UiStyle.contrast_ratio(drawn[0], drawn[1])
				assert_true(ratio >= minimum, "%s on %s is %.2f:1, needs %.1f (hc=%s, %s)" % [fg, bg, ratio, minimum, hc, mode])


## The board's pieces in high contrast (look port T4 review): cell and
## Barrier edges, the hatch, a Barrier's fill against a cell's (so a
## Barrier is not told by its hatch alone) and the Observer's inner ring.
func test_high_contrast_board_pairs_pass_in_every_mode() -> void:
	for mode: StringName in MODES:
		for pair: Array in UiStyle.CONTRAST_PAIRS_HIGH:
			var drawn: Array[Color] = UiStyle.pair_as_drawn(pair[0], pair[1], true, mode)
			var ratio: float = UiStyle.contrast_ratio(drawn[0], drawn[1])
			assert_true(ratio >= float(pair[2]), "%s on %s is %.2f:1 in high contrast, needs %.1f (%s)" % [pair[0], pair[1], ratio, pair[2], mode])
	for token: StringName in [&"cell.glass", &"cell.edge", &"wall.fill", &"wall.edge", &"collector.ring"]:
		assert_true(_in_pairs(token), "%s has a contrast pair" % token)


func _in_pairs(token: StringName) -> bool:
	for list: Array in [UiStyle.CONTRAST_PAIRS, UiStyle.CONTRAST_PAIRS_HIGH]:
		for pair: Array in list:
			if pair[0] == token or pair[1] == token:
				return true
	return false


## The refused-move edge (look port T5): the one red on the board, #ff4d6a
## in every mode, at 3:1 on the board and on a cell's glass (its pairs are in
## CONTRAST_PAIRS, so the test above checks every vision mode), and never a
## chrome accent.
func test_refused_edge_is_the_rose_red_at_three_to_one() -> void:
	assert_eq(UiStyle.TOKENS_NORMAL[&"board.refused"], Color("#ff4d6a"), "#ff4d6a")
	assert_eq(UiStyle.TOKENS_HIGH_CONTRAST[&"board.refused"], Color("#ff4d6a"), "#ff4d6a in high contrast")
	var partners: Array[StringName] = []
	for pair: Array in UiStyle.CONTRAST_PAIRS:
		if pair[0] == &"board.refused":
			partners.append(pair[1])
			assert_true(float(pair[2]) >= 3.0, "an edge pair at 3:1")
	assert_true(&"board.bg" in partners and &"cell.glass" in partners, "on the board and on the glass")
	assert_false(&"board.refused" in UiStyle.CHROME_ACCENTS, "not a chrome accent")
	for mode: Variant in UiStyle.COLOR_BLIND_OVERRIDES:
		assert_false((UiStyle.COLOR_BLIND_OVERRIDES[mode] as Dictionary).has(&"board.refused"), "%s leaves it" % mode)


func test_light_ease_min_is_half_a_second() -> void:
	assert_eq(UiStyle.LIGHT_EASE_MIN, 0.5)


func test_stage_tokens_exist_in_every_mode() -> void:
	for token: StringName in STAGE_TOKENS:
		assert_true(UiStyle.TOKENS_NORMAL.has(token), String(token))
		assert_true(UiStyle.TOKENS_HIGH_CONTRAST.has(token), String(token))


func test_stage_graphics_meet_three_to_one_on_the_board() -> void:
	for hc: bool in [false, true]:
		for mode: StringName in MODES:
			for token: StringName in [&"light.solus", &"stage.fill", &"stage.chaos", &"stage.muted"]:
				var ratio: float = UiStyle.contrast_ratio(UiStyle.color_for(token, hc, mode), UiStyle.color_for(&"board.bg", hc, mode))
				assert_true(ratio >= 3.0, "%s %.2f:1 (hc=%s, %s)" % [token, ratio, hc, mode])


## The title (entry menu plan T3a) puts the stage's text, lights and the
## filled pill straight on its ground, which in high contrast is bg.base:
## those pairs are listed (test_contrast_pairs_pass_in_every_mode checks
## them in both contrast modes and every colour-blind mode).
func test_stage_tokens_on_the_menu_ground_are_listed() -> void:
	var wanted: Array = [
		[&"stage.ink", &"bg.base", 4.5], [&"stage.muted", &"bg.base", 4.5],
		[&"light.solus", &"bg.base", 3.0], [&"stage.fill", &"bg.base", 3.0],
	]
	for pair: Array in wanted:
		var found: bool = false
		for listed: Array in UiStyle.CONTRAST_PAIRS:
			if listed[0] == pair[0] and listed[1] == pair[1] and float(listed[2]) >= float(pair[2]):
				found = true
		assert_true(found, "%s on %s at %.1f:1 is a contrast pair" % pair)


func test_stage_chaos_is_not_red() -> void:
	var hue: float = UiStyle.TOKENS_NORMAL[&"stage.chaos"].h * 360.0
	assert_true(hue > 200.0 and hue < 330.0, "violet, not red (%.0f)" % hue)


func test_palette_stage_getters_and_grid_token() -> void:
	assert_eq(ThemePalette.board_background(), UiStyle.color(&"board.bg"))
	assert_eq(ThemePalette.solus(), UiStyle.color(&"light.solus"))
	assert_eq(ThemePalette.stage_chaos(), UiStyle.color(&"stage.chaos"))
	assert_eq(ThemePalette.stage_muted(), UiStyle.color(&"stage.muted"))
	assert_eq(ThemePalette.grid_line(), UiStyle.color(&"board.grid"))


func test_high_contrast_keeps_spec_14_6_values() -> void:
	assert_eq(UiStyle.color_for(&"bg.base", true), Color("#1a1a1a"))
	assert_eq(UiStyle.color_for(&"surface.panel", true), Color.BLACK)
	assert_eq(UiStyle.color_for(&"text.primary", true), Color.WHITE)
	assert_eq(UiStyle.color_for(&"focus.ring", true), Color("#ffe14d"))
	assert_ne(UiStyle.color_for(&"accent", true), UiStyle.color_for(&"accent", false), "high contrast has its own accent")


func test_unknown_token_is_loud() -> void:
	assert_eq(UiStyle.color_for(&"no.such.token", false), Color.MAGENTA)


# ----------------------------------------------------------------------------
# Chrome accents vs operator and particle colours (design call 1)
# ----------------------------------------------------------------------------

func test_chrome_accents_are_far_from_board_colours_in_every_vision_mode() -> void:
	for hc: bool in [false, true]:
		for mode: StringName in MODES:
			var board: Array[Color] = _board_colors(mode)
			for token: StringName in UiStyle.CHROME_ACCENTS:
				var chrome: Color = UiStyle.color_for(token, hc, mode)
				var nearest: float = 1000.0
				for other: Color in board:
					nearest = minf(nearest, _delta_e(_simulate(chrome, mode), _simulate(other, mode)))
				assert_true(nearest >= MIN_DELTA_E, "%s (hc=%s) is only dE %.1f from a board colour under %s" % [token, hc, nearest, mode])


func test_saturated_chrome_accents_have_their_own_hue() -> void:
	for hc: bool in [false, true]:
		for token: StringName in UiStyle.CHROME_ACCENTS:
			var chrome: Color = UiStyle.color_for(token, hc, &"off")
			if chrome.s < 0.25:
				continue
			for other: Color in _board_colors(&"off"):
				var gap: float = absf(chrome.h - other.h) * 360.0
				gap = minf(gap, 360.0 - gap)
				assert_true(gap >= MIN_HUE_DEGREES, "%s %s is %.0f degrees from board colour %s" % [token, chrome.to_html(false), gap, other.to_html(false)])


## The landing page's operator lights (`tintOf` in docs/landing/index.html:
## Kin, Tide, Echo, Prism), which the game's flat colours follow (spec 15.31,
## look port design section 10, answer 1).
const PAGE_OP_TINTS: Array[Color] = [Color("#ff7838"), Color("#0fdb9e"), Color("#6b78ff"), Color("#ff5cad")]


## Smallest dE between an operator and a particle colour, or another
## operator, as the mode's colour vision sees both (owner answer 1:
## distinguishable from the four particles in every colour vision).
const MIN_OP_DELTA_E: float = 15.0
## How far a colour-blind mode's operator may move from the page's colour:
## further than normal vision's 20, only as far as the nearest passing value.
const MAX_OP_MOVE_COLOR_BLIND: float = 25.0


func test_operator_colours_from_the_page() -> void:
	for mode: StringName in MODES:
		for op: int in GameTypes.OP_TYPE_COUNT:
			var game: Color = GameTypes.op_color(op, mode)
			var page: Color = PAGE_OP_TINTS[op]
			var name: String = "%s (%s)" % [GameTypes.OP_TYPE_KEYS[op], mode]
			var near: float = _delta_e(_linear(game), _linear(page))
			var limit: float = 20.0 if mode == &"off" else MAX_OP_MOVE_COLOR_BLIND
			assert_true(near <= limit, "%s %s is dE %.1f from the page's %s" % [name, game.to_html(false), near, page.to_html(false)])
			var gap: float = absf(game.h - page.h) * 360.0
			gap = minf(gap, 360.0 - gap)
			assert_true(gap <= 15.0, "%s is %.0f degrees of hue from the page's" % [name, gap])
			for hc: bool in [false, true]:
				for bg: StringName in [&"bg.base", &"surface.panel"]:
					var ratio: float = UiStyle.contrast_ratio(game, UiStyle.color_for(bg, hc, mode))
					assert_true(ratio >= 4.5, "%s on %s %.2f:1 (hc=%s)" % [name, bg, ratio, hc])
				var on_board: float = UiStyle.contrast_ratio(game, UiStyle.color_for(&"board.bg", hc, mode))
				assert_true(on_board >= 3.0, "%s on board.bg %.2f:1 (hc=%s)" % [name, on_board, hc])


func test_operators_are_far_from_particles_in_every_vision_mode() -> void:
	for mode: StringName in MODES:
		for op: int in GameTypes.OP_TYPE_COUNT:
			var game: Vector3 = _simulate(GameTypes.op_color(op, mode), mode)
			var name: String = GameTypes.OP_TYPE_KEYS[op]
			for type: int in GameTypes.PARTICLE_TYPE_COUNT:
				var particle: Color = GameTypes.particle_color(type, mode)
				var apart: float = _delta_e(game, _simulate(particle, mode))
				assert_true(apart >= MIN_OP_DELTA_E, "%s is only dE %.1f from particle %d %s under %s" % [name, apart, type, particle.to_html(false), mode])
			for other: int in range(op + 1, GameTypes.OP_TYPE_COUNT):
				var between: float = _delta_e(game, _simulate(GameTypes.op_color(other, mode), mode))
				assert_true(between >= MIN_OP_DELTA_E, "%s is only dE %.1f from %s under %s" % [name, between, GameTypes.OP_TYPE_KEYS[other], mode])


## The board's and the tray's pill (PillColors, look port T4 review): every
## fill stop, both sheens and the idle glow of every operator stay dE 15
## from every particle as each colour vision sees them, so the page's
## gradient does not undo the recorded operator colours.
func test_pill_colours_are_far_from_particles_in_every_vision_mode() -> void:
	const PillColors := preload("res://src/ui/look/pill_colors.gd")
	for mode: StringName in MODES:
		for op: int in GameTypes.OP_TYPE_COUNT:
			var name: String = GameTypes.OP_TYPE_KEYS[op]
			var colors: Array[Color] = PillColors.stops(op, mode)
			colors.append_array(PillColors.sheens(op, mode))
			colors.append(Color(PillColors.idle_glow(op, mode), 1.0))
			for i: int in colors.size():
				var seen: Vector3 = _simulate(colors[i], mode)
				for type: int in GameTypes.PARTICLE_TYPE_COUNT:
					var particle: Color = GameTypes.particle_color(type, mode)
					var apart: float = _delta_e(seen, _simulate(particle, mode))
					assert_true(apart >= MIN_OP_DELTA_E, "%s pill colour %d %s is only dE %.1f from particle %d under %s" % [name, i, colors[i].to_html(false), apart, type, mode])


func test_selected_accent_is_not_the_focus_ring() -> void:
	for hc: bool in [false, true]:
		for mode: StringName in MODES:
			var ratio: float = UiStyle.contrast_ratio(UiStyle.color_for(&"accent", hc, mode), UiStyle.color_for(&"focus.ring", hc, mode))
			assert_true(ratio >= UiStyle.ACCENT_FOCUS_MIN_RATIO, "accent vs focus ring %.2f:1 (hc=%s, %s)" % [ratio, hc, mode])


func test_control_edges_meet_three_to_one() -> void:
	# Unselected tabs, cards, setting rows and the inset: the edge is a
	# control outline (WCAG 1.4.11), so it uses line.control in every mode.
	var edges: Array[Color] = [
		UiStyle.button_box(&"tab", &"normal").border_color,
		UiStyle.button_box(&"card", &"normal").border_color,
		UiStyle.panel_box(&"row").border_color,
		UiStyle.panel_box(&"inset").border_color,
	]
	for edge: Color in edges:
		for bg: StringName in [&"bg.base", &"surface.panel", &"surface.raised"]:
			var ratio: float = UiStyle.contrast_ratio(edge, UiStyle.color(bg))
			assert_true(ratio >= 3.0, "edge %s on %s is %.2f:1" % [edge.to_html(false), bg, ratio])


func test_level_cards_have_a_two_pixel_control_edge_at_rest() -> void:
	# Style spec 3.4 / 4.2: open and locked cards, cut 12, 2 px line.control
	# edge in normal mode (not the 1 px decorative edge); hover keeps it.
	for kind: StringName in [&"card", &"card_dim"]:
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var card: ChamferStyleBox = UiStyle.button_box(kind, state)
			assert_eq(card.border_width, UiStyle.BORDER_CONTROL, "%s/%s edge width" % [kind, state])
			assert_eq(card.border_color, UiStyle.color(&"line.control"), "%s/%s edge colour" % [kind, state])
			assert_eq(card.cut, UiStyle.CUT_L, "%s/%s cut" % [kind, state])
	assert_true(UiStyle.BORDER_CONTROL == 2 and UiStyle.CUT_L == 12.0, "the tokens are 2 px and 12")


func test_color_blind_overrides_only_touch_chrome() -> void:
	for mode: StringName in UiStyle.COLOR_BLIND_OVERRIDES.keys():
		var overrides: Dictionary = UiStyle.COLOR_BLIND_OVERRIDES[mode]
		for token: StringName in overrides.keys():
			assert_true(token in UiStyle.CHROME_ACCENTS, "%s overrides only chrome accents (%s)" % [mode, token])
	assert_eq(UiStyle.color_for(&"action.primary", false, &"deuteranopia"), UiStyle.color_for(&"accent", false, &"deuteranopia"), "the primary fill follows the accent")


# ----------------------------------------------------------------------------
# Fonts, type, motion
# ----------------------------------------------------------------------------

func test_fonts_load_as_weight_variations() -> void:
	assert_true(UiStyle.fonts_available(), "both bundled fonts load")
	var bold: FontVariation = UiStyle.font(UiStyle.WEIGHT_BOLD) as FontVariation
	var mono: FontVariation = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM) as FontVariation
	assert_not_null(bold)
	assert_not_null(mono)
	var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	assert_eq(UiStyle.weight_tag(), tag)
	assert_eq(bold.variation_opentype.get(tag, 0), 700, "keyed by the integer wght tag")
	assert_eq(mono.variation_opentype.get(tag, 0), 500)
	assert_false(bold.variation_opentype.has("wght"), "a String key is ignored by the engine")
	assert_true(bold.base_font is FontFile and mono.base_font is FontFile)
	assert_true(bold.base_font != mono.base_font, "two different families")
	assert_eq(UiStyle.font(UiStyle.WEIGHT_BOLD), bold, "cached per weight")
	assert_true(bold.get_string_size("Pulse", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x > 0.0, "the face has glyphs")


func test_weights_change_the_rendered_glyphs() -> void:
	# The weight must reach the glyphs, not only the dictionary: a bolder
	# face sets the same string wider.
	var text: String = "WWWWWWWWWW Pulse"
	var light: float = UiStyle.font(300).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32).x
	var bold: float = UiStyle.font(UiStyle.WEIGHT_BOLD).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32).x
	assert_true(bold > light + 2.0, "Space Grotesk 700 is wider than 300 (%.1f vs %.1f)" % [bold, light])
	# Mono glyphs keep their advance whatever the weight, so for JetBrains
	# Mono check that the weight sits under the key the engine reads.
	var tag: int = UiStyle.weight_tag()
	var mono_bold: FontVariation = UiStyle.mono_font(800) as FontVariation
	assert_eq(mono_bold.variation_opentype.get(tag, 0), 800)
	assert_true(mono_bold.get_string_size("W", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32).x > 0.0, "the mono face has glyphs")


func test_type_scale_follows_font_scale_and_has_a_floor() -> void:
	assert_eq(UiStyle.type_px_at(&"body", 1.0), 16)
	assert_eq(UiStyle.type_px_at(&"body", 2.0), 32)
	assert_eq(UiStyle.type_px_at(&"caption", 0.8), UiStyle.MIN_TEXT_PX, "captions never go below the floor")
	assert_eq(UiStyle.type_px_at(&"display", 9.0), 104, "the scale is clamped to 2.0")
	assert_eq(UiStyle.type_px_at(&"no_such_step", 1.0), 16, "an unknown step is body text")


func test_section_step_sizes_drawn_headings_only() -> void:
	var section: Array = UiStyle.TYPE_SCALE[&"section"]
	assert_eq(WaveIndicator.HEADING_FONT, int(section[0]), "the wave readout's heading is the section step")
	assert_true(bool(section[3]), "the section step is mono")
	# The rail has no section titles (style spec 4.3 item 5), so there is no
	# Label variation for one.
	assert_false(UiStyle.LABEL_VARIATIONS.has(&"LabelSection"), "no LabelSection variation")
	assert_false((UiStyle as Script).get_script_constant_map().has("LABEL_SECTION"), "no LABEL_SECTION constant")


func test_glow_is_slow_and_bounded() -> void:
	assert_true(UiStyle.GLOW_PERIOD >= 2.0, "no more than one breath every two seconds: never a flash")
	for i: int in 9:
		var level: float = UiStyle.glow_level(float(i) * 0.5)
		assert_true(level >= 0.0 and level <= 1.0)
		var tinted: Color = UiStyle.glow_color(Color.WHITE, float(i) * 0.5)
		assert_true(tinted.a >= UiStyle.GLOW_ALPHA_MIN - 0.0001 and tinted.a <= UiStyle.GLOW_ALPHA_MAX + 0.0001)
	assert_true(UiStyle.GLOW_ALPHA_MAX <= 0.25, "faint")


# ----------------------------------------------------------------------------
# Boxes and the Theme
# ----------------------------------------------------------------------------

func test_box_builders_return_chamfer_boxes() -> void:
	for kind: StringName in [&"button", &"primary", &"pulse", &"danger", &"quiet", &"card", &"card_dim", &"tab"]:
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			var box: ChamferStyleBox = UiStyle.button_box(kind, state)
			assert_not_null(box, "%s/%s" % [kind, state])
	for kind: StringName in [&"panel", &"rail", &"row", &"row_active", &"note", &"inset", &"chip", &"keycap", &"tooltip", &"clear"]:
		assert_not_null(UiStyle.panel_box(kind), String(kind))
	# The back face of a card: the same padding as the front (nothing moves
	# when a card turns), told apart by its shape and a heavier edge.
	for pair: Array in [[&"row", &"row_back"], [&"row_active", &"row_back_active"]]:
		var front: ChamferStyleBox = UiStyle.panel_box(pair[0])
		var back: ChamferStyleBox = UiStyle.panel_box(pair[1])
		assert_eq(back.get_minimum_size().y, front.get_minimum_size().y, "%s height" % pair[1])
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			assert_eq(back.get_margin(side), front.get_margin(side), "%s margin %d" % [pair[1], side])
		assert_true(back.corners != front.corners, "%s has other corners cut" % pair[1])
		assert_eq(back.bg_color, front.bg_color, "%s fill" % pair[1])
		assert_eq(back.border_color, front.border_color, "%s edge colour" % pair[1])
		assert_true(back.border_width >= front.border_width)
	assert_true(UiStyle.panel_box(&"row_back").border_width > UiStyle.panel_box(&"row").border_width, "a heavier edge")
	# A heavier outline can leave the size alone (slim padding, phones).
	var plain: ChamferStyleBox = UiStyle.panel_box(&"row")
	var ringed: ChamferStyleBox = UiStyle.panel_box(&"row_active")
	for slim: ChamferStyleBox in [plain, ringed]:
		slim.content_margin_top = 2.0
		slim.content_margin_bottom = 2.0
	assert_true(ringed.get_minimum_size().y > plain.get_minimum_size().y, "the outline counts for the size")
	ringed.sized_border = plain.border_width
	assert_eq(ringed.get_minimum_size(), plain.get_minimum_size(), "unless the box says which width counts")
	var focus: ChamferStyleBox = UiStyle.focus_box()
	assert_false(focus.draw_center, "a focus ring is an outline")
	assert_true(focus.expand_margin > 0.0, "drawn outside the control")
	assert_eq(focus.border_color, UiStyle.color(&"focus.ring"))
	assert_true(focus.gap_width > 0, "with a dark gap inside")
	assert_eq(UiStyle.button_box(&"primary").bg_color, UiStyle.color(&"action.primary"))


func test_theme_builds_with_every_type_variation() -> void:
	var theme: Theme = UiStyle.build_theme()
	assert_not_null(theme)
	assert_not_null(theme.default_font)
	for variation: StringName in UiStyle.BUTTON_VARIATIONS.keys():
		assert_eq(theme.get_type_variation_base(variation), &"Button", String(variation))
		# The HUD's buttons are glass pills (Dark Stage Phase 2,
		# tests/unit/test_hud_pills.gd); the menus' stay chamfered.
		var shape: Script = GlassPillBox if UiStyle.PILL_BUTTON_VARIATIONS.has(variation) else ChamferStyleBox
		assert_true(is_instance_of(theme.get_stylebox(&"normal", variation), shape), "%s normal box" % variation)
		assert_true(is_instance_of(theme.get_stylebox(&"focus", variation), shape), "%s focus ring" % variation)
	for variation: StringName in UiStyle.PANEL_VARIATIONS.keys():
		assert_eq(theme.get_type_variation_base(variation), &"PanelContainer", String(variation))
		assert_true(theme.has_stylebox(&"panel", variation), "%s panel" % variation)
	for variation: StringName in UiStyle.LABEL_VARIATIONS.keys():
		assert_eq(theme.get_type_variation_base(variation), &"Label", String(variation))
		assert_true(theme.has_font_size(&"font_size", variation), "%s size" % variation)
	for type_name: StringName in [&"TabContainer", &"TabBar"]:
		assert_true(theme.has_stylebox(&"tab_selected", type_name), "%s tabs" % type_name)
		assert_true(theme.has_stylebox(&"tab_focus", type_name), "%s focus" % type_name)
	assert_true(theme.has_stylebox(&"panel", &"TooltipPanel"))
	assert_true(theme.has_stylebox(&"slider", &"HSlider"))
	assert_true(theme.has_stylebox(&"grabber", &"VScrollBar"))
	assert_eq(theme.get_font_size(&"font_size", UiStyle.HEADER_TITLE), UiStyle.type_px(&"title"))
	assert_eq(UiStyle.theme(), UiStyle.theme(), "cached while settings are unchanged")


func test_option_button_boxes_have_their_mirrored_twins() -> void:
	# Right to left (Hebrew) an OptionButton draws "<state>_mirrored"; a
	# state with no twin shows the engine's grey box with no outline.
	var theme: Theme = UiStyle.build_theme()
	var states: PackedStringArray = PackedStringArray()
	for item: String in theme.get_stylebox_list(&"OptionButton"):
		if not item.ends_with("_mirrored") and item != "focus":
			states.append(item)
	assert_true(states.has("normal") and states.has("hover") and states.has("pressed") and states.has("disabled") and states.has("hover_pressed"), "the theme sets the option's state boxes (%s)" % str(states))
	for state: String in states:
		var twin: StringName = UiStyle.mirrored_state(StringName(state))
		assert_true(UiStyle.MIRRORED_BUTTON_STATES.has(StringName(state)), "%s is a mirrored state" % state)
		assert_true(theme.has_stylebox(twin, &"OptionButton"), "OptionButton has %s" % twin)
		if not theme.has_stylebox(twin, &"OptionButton"):
			continue
		var box: ChamferStyleBox = theme.get_stylebox(StringName(state), &"OptionButton") as ChamferStyleBox
		var mirrored: ChamferStyleBox = theme.get_stylebox(twin, &"OptionButton") as ChamferStyleBox
		assert_not_null(mirrored, "%s is a chamfered box" % twin)
		if mirrored != null and box != null:
			assert_eq(mirrored.border_color, box.border_color, "%s edge" % twin)
			assert_eq(mirrored.bg_color, box.bg_color, "%s fill" % twin)
			assert_eq(mirrored.get_minimum_size(), box.get_minimum_size(), "%s size" % twin)
	# The engine's own names: every *_mirrored box its OptionButton has.
	var stock: Theme = ThemeDB.get_default_theme()
	for item: String in stock.get_stylebox_list(&"OptionButton"):
		if item.ends_with("_mirrored"):
			assert_true(theme.has_stylebox(StringName(item), &"OptionButton"), "the engine's %s is set" % item)


func test_theme_values_come_from_the_tokens() -> void:
	# Control lookups need a running main loop (this runner has none), so the
	# Theme is read directly; tests/ui/test_full_game.gd checks real screens.
	var theme: Theme = UiStyle.build_theme()
	assert_eq(theme.get_color(&"font_color", UiStyle.LABEL_MUTED), UiStyle.color(&"text.secondary"))
	assert_eq(theme.get_color(&"font_color", UiStyle.LABEL_DANGER), UiStyle.color(&"status.danger"))
	assert_eq(theme.get_font_size(&"font_size", UiStyle.LABEL_MUTED), UiStyle.type_px(&"body"))
	assert_eq(theme.get_color(&"font_color", UiStyle.BUTTON_PRIMARY), UiStyle.color(&"on.primary"))
	assert_true(theme.get_stylebox(&"panel", &"PanelContainer") is ChamferStyleBox)
	assert_true(theme.get_font(&"font", UiStyle.LABEL_NUMERIC) == UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM), "numbers use the mono face")
	var primary: ChamferStyleBox = theme.get_stylebox(&"normal", UiStyle.BUTTON_PRIMARY) as ChamferStyleBox
	assert_eq(primary.bg_color, UiStyle.color(&"action.primary"))


# ----------------------------------------------------------------------------
# ChamferStyleBox
# ----------------------------------------------------------------------------

func test_chamfer_outline_cuts_corners_at_45_degrees() -> void:
	var rect: Rect2 = Rect2(0, 0, 100, 40)
	var all: PackedVector2Array = ChamferStyleBox.outline_points(rect, 8.0)
	assert_eq(all.size(), 8, "two points per cut corner")
	assert_eq(all[0], Vector2(0, 8))
	assert_eq(all[1], Vector2(8, 0))
	var diagonal: PackedVector2Array = ChamferStyleBox.outline_points(rect, 8.0, ChamferStyleBox.CORNERS_DIAGONAL)
	assert_eq(diagonal.size(), 6)
	assert_eq(ChamferStyleBox.outline_points(rect, 0.0, 0).size(), 4, "no cut: a rectangle")
	assert_near(ChamferStyleBox.clamped_cut(Rect2(0, 0, 12, 12), 50.0), 4.0, "a cut never passes a third of the short side")
	assert_near(ChamferStyleBox.inset_cut(8.0, 2.0), 8.0 - 2.0 * (2.0 - sqrt(2.0)), "inset edges stay parallel")


func test_chamfer_minimum_size_and_mask() -> void:
	var box: ChamferStyleBox = ChamferStyleBox.new()
	box.cut = 12.0
	box.border_width = 2
	box.set_content_margin_all(0.0)
	assert_eq(box.get_minimum_size(), Vector2(16, 16), "outline plus the cut")
	box.set_content_margin_all(20.0)
	assert_eq(box.get_minimum_size(), Vector2(40, 40), "content margins win when larger")
	box.bottom_edge = 3
	assert_eq(box.get_minimum_size().y, 40.0)
	box.set_content_margin_all(0.0)
	assert_eq(box.get_minimum_size().y, 19.0, "the raised edge adds height")
	var rect: Rect2 = Rect2(0, 0, 100, 60)
	assert_true(box.test_mask(Vector2(50, 30), rect), "the middle is inside")
	assert_false(box.test_mask(Vector2(1, 1), rect), "a cut-off corner is outside")
	box.corners = 0
	assert_true(box.test_mask(Vector2(1, 1), rect), "an uncut corner is inside")


func test_chamfer_draws_without_errors_at_any_size() -> void:
	var box: ChamferStyleBox = UiStyle.focus_box()
	box.glow_color = Color(1, 1, 1, 0.2)
	box.glow_width = 4.0
	box.bottom_edge = 2
	box.bg_color = Color.BLACK
	box.draw_center = true
	var canvas: Control = Control.new()
	var item: RID = canvas.get_canvas_item()
	for rect: Rect2 in [Rect2(0, 0, 120, 44), Rect2(0, 0, 3, 3), Rect2(0, 0, 0, 0), Rect2(0, 0, 400, 1), Rect2(5, 5, 9, 9)]:
		box.draw(item, rect)
	canvas.free()
	var drawn: Rect2 = box._get_draw_rect(Rect2(0, 0, 100, 40))
	assert_true(drawn.encloses(Rect2(0, 0, 100, 40)), "the draw rect covers the ring, the glow and the raised edge")
	assert_true(drawn.end.y >= 40.0 + box.expand_margin + box.glow_width + 2.0)


func test_chamfer_property_changes_emit_changed() -> void:
	var box: ChamferStyleBox = ChamferStyleBox.new()
	var hits: Array[int] = [0]
	box.changed.connect(func() -> void: hits[0] += 1)
	box.cut = 4.0
	box.bg_color = Color.RED
	box.set_border_width_all(3)
	assert_eq(hits[0], 3)
	assert_eq(box.border_width, 3)


# ----------------------------------------------------------------------------
# Helpers: colour vision simulation and CIELAB distance
# ----------------------------------------------------------------------------

func _board_colors(mode: StringName) -> Array[Color]:
	var out: Array[Color] = []
	for op: int in GameTypes.OP_TYPE_COUNT:
		out.append(GameTypes.op_color(op, mode))
	for type: int in GameTypes.PARTICLE_TYPE_COUNT:
		out.append(GameTypes.particle_color(type, mode))
	return out


func _linear(c: Color) -> Vector3:
	return Vector3(_to_linear(c.r), _to_linear(c.g), _to_linear(c.b))


func _to_linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


## Linear RGB as `mode` sees it (unchanged for &"off").
func _simulate(c: Color, mode: StringName) -> Vector3:
	var rgb: Vector3 = _linear(c)
	if not SIMULATION.has(mode):
		return rgb
	var rows: Array = SIMULATION[mode]
	var out: Vector3 = Vector3.ZERO
	for i: int in 3:
		var row: Vector3 = rows[i]
		out[i] = clampf(row.dot(rgb), 0.0, 1.0)
	return out


func _lab(rgb: Vector3) -> Vector3:
	var x: float = (0.4124 * rgb.x + 0.3576 * rgb.y + 0.1805 * rgb.z) / 0.95047
	var y: float = 0.2126 * rgb.x + 0.7152 * rgb.y + 0.0722 * rgb.z
	var z: float = (0.0193 * rgb.x + 0.1192 * rgb.y + 0.9505 * rgb.z) / 1.08883
	var fx: float = _lab_f(x)
	var fy: float = _lab_f(y)
	var fz: float = _lab_f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


func _lab_f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


func _delta_e(a: Vector3, b: Vector3) -> float:
	return _lab(a).distance_to(_lab(b))


# --- compact layout (spec 15.16) ---------------------------------------------

func test_content_base_size_keeps_the_window_between_960_and_1280() -> void:
	assert_eq(UiStyle.content_base_size(Vector2(1280, 720)), Vector2i(1280, 720), "the design size")
	assert_eq(UiStyle.content_base_size(Vector2(1920, 1080)), Vector2i(1280, 720), "larger windows scale 1280x720 up")
	assert_eq(UiStyle.content_base_size(Vector2(960, 540)), Vector2i(960, 540), "the smallest compact size is used at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(1024, 600)), Vector2i(1024, 576), "a 1024x600 window keeps the 16:9 base at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(640, 360)), Vector2i(960, 540), "smaller windows scale 960x540 down")


func test_content_base_size_measures_hidpi_windows_in_points() -> void:
	assert_eq(UiStyle.content_base_size(Vector2(2200, 1240), 2.0), Vector2i(1100, 619), "a 1100x620-point Retina window is compact at scale 1 in points")
	assert_eq(UiStyle.content_base_size(Vector2(2560, 1440), 2.0), Vector2i(1280, 720), "1280x720 points is the design size")
	assert_eq(UiStyle.content_base_size(Vector2(1920, 1080), 2.0), Vector2i(960, 540), "960x540 points is the smallest compact size")
	assert_eq(UiStyle.content_base_size(Vector2(1100, 620), 0.5), UiStyle.content_base_size(Vector2(1100, 620)), "a scale below 1 counts as 1")


func test_is_compact_below_the_design_size_in_either_direction() -> void:
	assert_false(UiStyle.is_compact(Vector2(1280, 720)), "1280x720 is the normal layout")
	assert_false(UiStyle.is_compact(Vector2(1600, 900)), "larger is the normal layout")
	assert_true(UiStyle.is_compact(Vector2(960, 540)), "960x540 is compact")
	assert_true(UiStyle.is_compact(Vector2(1280, 600)), "short is compact")
	assert_true(UiStyle.is_compact(Vector2(1100, 720)), "narrow is compact")


# --- portrait layout (spec 15.25) --------------------------------------------

func test_is_portrait_hysteresis() -> void:
	assert_true(UiStyle.is_portrait(Vector2(390, 844), false), "a phone upright enters portrait")
	assert_false(UiStyle.is_portrait(Vector2(1000, 1100), false), "a near-square window stays landscape")
	assert_true(UiStyle.is_portrait(Vector2(1000, 1100), true), "and stays portrait when it was")
	assert_false(UiStyle.is_portrait(Vector2(1000, 1000), true), "a square window returns to landscape")
	assert_true(UiStyle.is_portrait(Vector2(390, 664), true), "Safari's toolbar shown keeps portrait")
	assert_true(UiStyle.is_portrait(Vector2(390, 750), true), "Safari's toolbar hidden keeps portrait")
	assert_false(UiStyle.is_portrait(Vector2(1280, 720), false), "landscape stays landscape")
	assert_false(UiStyle.is_portrait(Vector2(844, 390), true), "a phone turned sideways leaves portrait")
	assert_true(UiStyle.is_portrait(Vector2(400, 460), false), "exactly 1.15x enters portrait")


func test_portrait_base_size() -> void:
	assert_eq(UiStyle.content_base_size(Vector2(390, 844), 1.0, &"upright"), Vector2i(390, 844), "the phone's own size")
	assert_eq(UiStyle.content_base_size(Vector2(780, 1688), 2.0, &"upright"), Vector2i(390, 844), "measured in points")
	var narrow: Vector2i = UiStyle.content_base_size(Vector2(300, 568), 1.0, &"upright")
	assert_eq(narrow.x, 320, "a phone narrower than 320 is scaled to 320 wide")
	assert_true(narrow.y >= 540, "and at least 540 high (%d)" % narrow.y)
	assert_eq(UiStyle.content_base_size(Vector2(320, 568), 1.0, &"upright"), Vector2i(320, 568), "a 320-wide phone keeps its own size")
	var short: Vector2i = UiStyle.content_base_size(Vector2(390, 500), 1.0, &"upright")
	assert_eq(short.y, 540, "a short window is scaled to 540 high")
	assert_true(short.x >= 320, "and at least 320 wide (%d)" % short.x)
	assert_eq(short.x, roundi(390.0 * 540.0 / 500.0), "with the window's aspect")
	assert_eq(UiStyle.content_base_size(Vector2(320, 540), 1.0, &"upright"), Vector2i(320, 540), "the floor at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(360, 560), 1.0, &"upright"), Vector2i(360, 560), "360x560 keeps its own size")
	var small: Vector2i = UiStyle.content_base_size(Vector2(320, 460), 1.0, &"upright")
	assert_eq(small.y, 540, "320x460 is scaled to 540 high")
	assert_eq(small.x, roundi(320.0 * 540.0 / 460.0), "with the window's aspect")
	assert_eq(UiStyle.content_base_size(Vector2(600, 1000), 1.0, &"upright"), Vector2i(600, 1000), "600 wide at scale 1")


## Spec 15.25, amendment 2026-11-22: an upright window wider than 600
## points is laid out at its own width at a scale of at most
## PORTRAIT_TABLET_SCALE (1.15): scale = clamp(width / 600, 1, 1.15).
func test_portrait_tablet_base_size() -> void:
	assert_eq(UiStyle.portrait_scale(600.0), 1.0, "600 wide: scale 1")
	assert_eq(UiStyle.portrait_scale(390.0), 1.0, "a phone: scale 1")
	assert_near(UiStyle.portrait_scale(660.0), 1.1, "660 wide: 660 / 600")
	assert_eq(UiStyle.portrait_scale(768.0), UiStyle.PORTRAIT_TABLET_SCALE, "768 wide: the cap")
	assert_eq(UiStyle.portrait_scale(1024.0), UiStyle.PORTRAIT_TABLET_SCALE, "1024 wide: the cap")
	assert_eq(UiStyle.content_base_size(Vector2(768, 1024), 1.0, &"upright"), Vector2i(668, 890), "768x1024 at 1.15")
	assert_eq(UiStyle.content_base_size(Vector2(820, 1180), 1.0, &"upright"), Vector2i(713, 1026), "820x1180 at 1.15")
	assert_eq(UiStyle.content_base_size(Vector2(834, 1194), 1.0, &"upright"), Vector2i(725, 1038), "834x1194 at 1.15")
	assert_eq(UiStyle.content_base_size(Vector2(1024, 1366), 1.0, &"upright"), Vector2i(890, 1188), "1024x1366 at 1.15")
	assert_eq(UiStyle.content_base_size(Vector2(1536, 2048), 2.0, &"upright"), Vector2i(668, 890), "measured in points")
	assert_eq(UiStyle.content_base_size(Vector2(601, 900), 1.0, &"upright"), Vector2i(600, 899), "601 wide is the phone layout, barely scaled")
	assert_eq(UiStyle.content_base_size(Vector2(690, 1000), 1.0, &"upright"), Vector2i(600, 870), "690 wide: the last 600-wide base")
	assert_eq(UiStyle.content_base_size(Vector2(700, 1000), 1.0, &"upright"), Vector2i(609, 870), "700 wide: wider than 600")
	# Phones keep their bases (spec 15.25 as before).
	for phone: Vector2 in [Vector2(390, 664), Vector2(402, 679), Vector2(360, 560), Vector2(430, 740), Vector2(600, 1000)]:
		assert_eq(UiStyle.content_base_size(phone, 1.0, &"upright"), Vector2i(phone), "%s keeps its own size" % str(phone))


## Spec 15.16, amendment 2026-11-22: a sideways window taller than
## TALL_LANDSCAPE_RATIO (4:3, 16:10) is laid out at its real shape; 16:9 and
## wider keep the 16:9 base.
func test_tall_landscape_base_size() -> void:
	assert_true(UiStyle.is_tall_landscape(Vector2(1024, 768)), "4:3 is tall")
	assert_true(UiStyle.is_tall_landscape(Vector2(1280, 800)), "16:10 is tall")
	assert_true(UiStyle.is_tall_landscape(Vector2(1180, 820)), "an 11-inch iPad sideways is tall")
	assert_false(UiStyle.is_tall_landscape(Vector2(1280, 720)), "16:9 is not")
	assert_false(UiStyle.is_tall_landscape(Vector2(960, 540)), "960x540 is not")
	assert_false(UiStyle.is_tall_landscape(Vector2(1024, 600)), "1024x600 is not")
	assert_false(UiStyle.is_tall_landscape(Vector2(844, 390)), "a phone sideways is not")
	assert_true(UiStyle.is_tall_landscape(Vector2(1000, 1000)), "a square window kept sideways (is_portrait()'s hysteresis) is tall")
	assert_eq(UiStyle.content_base_size(Vector2(1024, 768), 1.0, &"landscape"), Vector2i(1024, 768), "1024x768 at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(1180, 820), 1.0, &"landscape"), Vector2i(1180, 820), "1180x820 at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(1194, 834), 1.0, &"landscape"), Vector2i(1194, 834), "1194x834 at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(1366, 1024), 1.0, &"landscape"), Vector2i(1280, 960), "1366x1024: 1280 wide, its own shape")
	assert_eq(UiStyle.content_base_size(Vector2(2732, 2048), 2.0, &"landscape"), Vector2i(1280, 960), "measured in points")
	assert_eq(UiStyle.content_base_size(Vector2(800, 600), 1.0, &"landscape"), Vector2i(960, 720), "smaller: 960 wide, its own shape")


func test_landscape_base_unchanged() -> void:
	assert_eq(UiStyle.content_base_size(Vector2(1280, 720), 1.0, &"landscape"), Vector2i(1280, 720))
	assert_eq(UiStyle.content_base_size(Vector2(1920, 1080), 1.0, &"landscape"), Vector2i(1280, 720))
	assert_eq(UiStyle.content_base_size(Vector2(960, 540), 1.0, &"landscape"), Vector2i(960, 540))
	assert_eq(UiStyle.content_base_size(Vector2(1024, 600), 1.0, &"landscape"), Vector2i(1024, 576))
	assert_eq(UiStyle.content_base_size(Vector2(640, 360), 1.0, &"landscape"), Vector2i(960, 540))
	assert_eq(UiStyle.content_base_size(Vector2(2200, 1240), 2.0, &"landscape"), Vector2i(1100, 619))
	assert_eq(UiStyle.content_base_size(Vector2(390, 844), 1.0, &"landscape"), UiStyle.content_base_size(Vector2(390, 844)), "the landscape form is the default argument")
	assert_eq(UiStyle.content_base_size(Vector2(640, 360), 1.0, &"landscape"), Vector2i(960, 540), "a short landscape window (a desktop one) keeps the scaled 16:9 base")


## Spec 15.35 (design C.3): the sideways phone form. A landscape
## window on a touch-only device enters it under SIDEWAYS_ENTER_H points
## tall and leaves it at SIDEWAYS_LEAVE_H; upright by is_portrait() first.
func test_form_for() -> void:
	assert_eq(UiStyle.SIDEWAYS_ENTER_H, 540.0)
	assert_eq(UiStyle.SIDEWAYS_LEAVE_H, 560.0)
	assert_eq(UiStyle.SIDEWAYS_MIN_H, 280.0)
	var land: StringName = UiStyle.FORM_LANDSCAPE
	var side: StringName = UiStyle.FORM_SIDEWAYS
	var up: StringName = UiStyle.FORM_UPRIGHT
	assert_eq(UiStyle.form_for(Vector2(750, 340), land, true), side, "an iPhone 13 held sideways is a sideways phone")
	assert_eq(UiStyle.form_for(Vector2(750, 340), land, false), land, "a short desktop window stays landscape")
	assert_eq(UiStyle.form_for(Vector2(750, 340), side, false), land, "a device that is not touch-only leaves the sideways form")
	assert_eq(UiStyle.form_for(Vector2(752, 550), side, true), side, "550 tall keeps the sideways form (hysteresis)")
	assert_eq(UiStyle.form_for(Vector2(752, 550), land, true), land, "550 tall does not enter it")
	assert_eq(UiStyle.form_for(Vector2(752, 560), side, true), land, "560 tall leaves it")
	assert_eq(UiStyle.form_for(Vector2(752, 539), land, true), side, "539 tall enters it")
	assert_eq(UiStyle.form_for(Vector2(390, 664), land, true), up, "a phone upright is upright")
	assert_eq(UiStyle.form_for(Vector2(390, 664), side, true), up, "turned upright from sideways")
	assert_eq(UiStyle.form_for(Vector2(750, 340), up, true), side, "turned sideways from upright")
	assert_eq(UiStyle.form_for(Vector2(1000, 1100), up, true), up, "a near-square window keeps upright (is_portrait()'s hysteresis)")
	assert_eq(UiStyle.form_for(Vector2(1280, 720), land, true), land, "a touch tablet sideways is landscape")


## The sideways base: the window's own size at scale 1 down to
## SIDEWAYS_MIN_H tall; shorter, scaled evenly to that height.
func test_sideways_base_size() -> void:
	var side: StringName = UiStyle.FORM_SIDEWAYS
	assert_eq(UiStyle.content_base_size(Vector2(752, 290), 1.0, side), Vector2i(752, 290), "the S20 sideways at scale 1")
	assert_eq(UiStyle.content_base_size(Vector2(750, 340), 1.0, side), Vector2i(750, 340), "the iPhone 13 sideways at scale 1")
	var se: Vector2i = UiStyle.content_base_size(Vector2(568, 270), 1.0, side)
	assert_eq(se.y, 280, "the SE 1st gen is scaled to 280 tall")
	assert_eq(se.x, roundi(568.0 * 280.0 / 270.0), "with the window's aspect")
	assert_eq(UiStyle.content_base_size(Vector2(844, 390), 1.0, side), Vector2i(844, 390), "844x390 at scale 1")
	# DPR 2, 3 (iPhone 13, S20 FHD+) and 4 (S20 WQHD+): the same points.
	for dpr: float in [2.0, 3.0, 4.0]:
		assert_eq(UiStyle.content_base_size(Vector2(752, 290) * dpr, dpr, side), Vector2i(752, 290), "752x290 points at DPR %s" % str(dpr))
		assert_eq(UiStyle.content_base_size(Vector2(568, 270) * dpr, dpr, side), se, "568x270 points at DPR %s" % str(dpr))
	# DPR 2.625 (Pixel 7: 2400x1080 px is 914.29x411.43 points).
	assert_eq(UiStyle.content_base_size(Vector2(2400, 1080), 2.625, side), Vector2i(914, 411), "a Pixel 7 sideways in points")
	assert_eq(UiStyle.form_for(Vector2(2400, 1080) / 2.625, UiStyle.FORM_LANDSCAPE, true), side, "and it is a sideways phone")


func test_compact_in_portrait() -> void:
	assert_true(UiStyle.is_compact(Vector2(390, 664)), "390x664 is compact")
	assert_true(UiStyle.is_compact(Vector2(600, 800)), "a tablet upright is compact")


func test_form_state() -> void:
	assert_eq(UiStyle.form(), &"landscape", "landscape by default")
	assert_eq(UiStyle.FORM_LANDSCAPE, &"landscape")
	assert_eq(UiStyle.FORM_UPRIGHT, &"upright")
	assert_eq(UiStyle.FORM_SIDEWAYS, &"sideways")
	assert_false(UiStyle.portrait_form(), "the landscape form is not upright")
	UiStyle.set_form(&"upright")
	assert_eq(UiStyle.form(), &"upright")
	assert_true(UiStyle.portrait_form(), "the upright form is portrait_form()")
	UiStyle.set_form(&"sideways")
	assert_eq(UiStyle.form(), &"sideways")
	assert_false(UiStyle.portrait_form(), "the sideways form is not upright")
	UiStyle.set_form(&"landscape")
	assert_eq(UiStyle.form(), &"landscape")
	assert_false(UiStyle.portrait_form())
	assert_eq(UiStyle.PORTRAIT_ENTER_RATIO, 1.15)
	assert_eq(UiStyle.PORTRAIT_MIN, Vector2(320, 540))
	assert_eq(UiStyle.PORTRAIT_MAX_WIDTH, 600.0)
	assert_eq(UiStyle.PORTRAIT_MIN_CELL, 24.0)


func test_compact_or_picks_by_layout() -> void:
	assert_eq(UiStyle.compact_or(Vector2(1280, 720), 24.0, 8.0), 24.0, "the normal value at 1280x720")
	assert_eq(UiStyle.compact_or(Vector2(960, 540), 24.0, 8.0), 8.0, "the compact value at 960x540")


func test_compact_sizes_keep_targets_and_text() -> void:
	assert_true(UiStyle.COMPACT_BUTTON_PRIMARY >= UiStyle.SIZE_TARGET, "compact buttons stay at least 44 px")
	assert_eq(UiStyle.COMPACT_MIN_WIDTH, 960.0, "the compact layout goes down to 960 px wide")
	assert_eq(UiStyle.COMPACT_MIN_HEIGHT, 540.0, "and 540 px high")
	for step: StringName in UiStyle.TYPE_SCALE:
		assert_true(UiStyle.type_px_at(step, 0.8) >= UiStyle.MIN_TEXT_PX, "%s never goes below MIN_TEXT_PX" % step)


# ----------------------------------------------------------------------------
# The digit on a glass bead (spec 15.33)
# ----------------------------------------------------------------------------

## The guarantee: the digit is white with a dark outline, whatever is under it.
func test_bead_digit_outline_against_the_digit() -> void:
	var ratio: float = UiStyle.contrast_ratio(Particle.DIGIT_OUTLINE, Particle.DIGIT_COLOR)
	assert_true(ratio >= 4.5, "digit outline against the digit: %.2f" % ratio)


## And without the outline: white on the bead's body where the digit sits
## (the middle of the BODY ramp, tinted as bead_quads() tints it) keeps 3:1
## for every type and state tint in every vision mode.
func test_bead_digit_against_the_body() -> void:
	var tile: Image = BeadTextures.bake_tile(&"circle", BeadTextures.Part.BODY, false)
	var middle: Color = tile.get_pixel(tile.get_width() / 2, tile.get_height() / 2)
	assert_near(middle.a, 1.0, "the middle of the body is solid")
	var modes: Array = [&"off"]
	modes.append_array(UiStyle.COLOR_BLIND_OVERRIDES.keys())
	for mode: StringName in modes:
		for type: int in GameTypes.PARTICLE_TYPE_COUNT:
			for state: int in [GameTypes.ParticleState.DRIFTING, GameTypes.ParticleState.DENSE]:
				var tint: Color = Particle.body_tint(GameTypes.particle_color(type, mode), state)
				var body: Color = Color(tint.r * middle.r, tint.g * middle.g, tint.b * middle.b)
				var ratio: float = UiStyle.contrast_ratio(Particle.DIGIT_COLOR, body)
				assert_true(ratio >= 3.0, "%s type %d state %d: the digit on the body is %.2f" % [str(mode), type, state, ratio])
