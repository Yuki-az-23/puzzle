extends RefCounted
## UiStyle: the one source of the Synth Console look (spec 15.15 / 15.16;
## docs/superpowers/specs/2026-11-17-visual-style-design.md, section 3).
##
##     const UiStyle := preload("res://src/ui/ui_style.gd")
##     var ink: Color = UiStyle.color(&"text.primary")    # current settings
##     label.theme_type_variation = UiStyle.LABEL_MUTED   # from the Theme
##     button.theme_type_variation = UiStyle.BUTTON_PRIMARY
##     var px: int = UiStyle.type_px(&"heading")          # 22 x font scale
##     var face: Font = UiStyle.mono_font(700)            # JetBrains Mono Bold
##     box = UiStyle.panel_box(&"chip")                   # a ChamferStyleBox
##
## WHAT IS HERE
##   Colour tokens  color(token) for the current settings, color_for(token,
##                  high_contrast, color_blind_mode) for any mode (pure).
##                  TOKENS_NORMAL / TOKENS_HIGH_CONTRAST hold the values;
##                  COLOR_BLIND_OVERRIDES changes the chrome accents in the
##                  modes where violet would sit next to the blue particle.
##                  CONTRAST_PAIRS lists every foreground/background pair with
##                  its WCAG minimum (tests/unit/test_ui_style.gd computes them).
##   Fonts          font(weight) Space Grotesk, mono_font(weight) JetBrains
##                  Mono: variable fonts, one FontVariation per weight, cached,
##                  keyed by the integer "wght" tag (weight_tag()). Each has
##                  Noto Sans fallbacks at the same weight for Cyrillic and
##                  Hebrew (FONT_FALLBACK_PATHS, spec 15.22).
##   Type scale     TYPE_SCALE steps caption/body/label/heading/title/display;
##                  type_px(step) and text_px(base) apply
##                  SettingsManager.font_scale (0.8-2.0); no text is smaller
##                  than MIN_TEXT_PX. px(base) scales a size or gap (>= 8).
##   Spacing, size, chamfer, border and motion constants (SPACE_*, SIZE_*,
##                  CUT_*, BORDER_*, MOTION_*).
##   StyleBoxes     button_box(kind, state, tint), panel_box(kind),
##                  focus_box(cut): ChamferStyleBox values from the tokens.
##                  Theme, ThemePalette and the Shell kit in main.gd all build
##                  their boxes here, so every screen draws the same shapes.
##   Theme          theme() is the Theme for the current settings (rebuilt only
##                  when high contrast, colour-blind mode or font scale change);
##                  build_theme(hc, mode, scale) builds one for any mode. Main
##                  assigns it to itself and to the window, so every screen,
##                  tooltip and popup inherits it. Type variations: the
##                  BUTTON_*, PANEL_*, LABEL_*, HEADER_* constants, CHIP and
##                  KEYCAP; TabContainer, TabBar, sliders, scroll bars, check
##                  buttons, option buttons, popups, line edits, progress bars,
##                  rich text and tooltips are styled as base types. The HUD
##                  and board use variations too (BUTTON_RAIL, BUTTON_PULSE /
##                  BUTTON_PULSE_COMPACT,
##                  LABEL_STATUS(_ERROR), LABEL_READOUT_*, LABEL_STEP)
##                  instead of per-control overrides; the title's menu
##                  buttons are BUTTON_GLASS (glass pills, label step). The rail has no
##                  section titles (style spec 4.3 item 5); the "section"
##                  type step is the size of the small mono headings that
##                  widgets draw themselves (the wave readout's "NEXT WAVE").
##   Compact layout content_base_size(window_px, screen_scale, window_form) is the logical
##                  size Main gives the window (measured in points, so HiDPI
##                  screens behave like any other); is_compact(view) is true below 1280x720 (down
##                  to COMPACT_MIN_WIDTH x COMPACT_MIN_HEIGHT, spec 15.16, and
##                  always upright);
##                  compact_or(view, normal, compact) picks a gap by layout;
##                  the COMPACT_* constants are the compact rail, gaps, board
##                  margin and primary button height (never below SIZE_TARGET).
##   Portrait       (spec 15.25) is_portrait(view, was_portrait) is the form
##                  with hysteresis (PORTRAIT_ENTER_RATIO); form_for(points,
##                  was, touch_only) the whole form rule (spec 15.35:
##                  upright, else the sideways phone form on a touch-only
##                  device under SIDEWAYS_ENTER_H, kept under
##                  SIDEWAYS_LEAVE_H, else landscape); form() / set_form()
##                  the window form Main uses now (FORM_LANDSCAPE by
##                  default); portrait_form() is form() ==
##                  FORM_UPRIGHT (screens that build another tree upright ask
##                  it); the PORTRAIT_* constants are the base size range and
##                  the smallest board cell upright.
##   Motion         motion(sec) is 0 under reduced motion; glow_level(t) is the
##                  slow breathing of lit chrome (one cycle per half music
##                  phrase, never a flash; constant under reduced motion);
##                  glow_color(), draw_led(), draw_scanlines() for custom drawing,
##                  style_led_tab() for the LED tabs of Settings and the result;
##                  glow and scanlines are off under reduced motion and in
##                  high contrast (an unlit LED stays a hollow socket).
##
## Everything is static and reads the SettingsManager autoload at call time;
## without it (bare unit tests) the defaults apply. This script preloads no
## other UI script (ThemePalette, Keycap and main.gd preload it), so there is
## no preload cycle.
##
## RULES (design calls, spec 15.15): chrome accents never share a hue with an
## operator tile or a particle; text >= 4.5:1, outlines and graphics >= 3:1;
## glow and scanlines are faint, drawn as plain geometry, never flash, and
## are off under reduced motion; high contrast has its own values and no glow;
## board, particle and operator drawing keep their own colours.

const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const MusicKeyCycle := preload("res://src/systems/music_key_cycle.gd")

# ----------------------------------------------------------------------------
# Colour tokens
# ----------------------------------------------------------------------------

## Normal mode. Ratios are in the visual style spec, section 3.1.
const TOKENS_NORMAL: Dictionary = {
	&"bg.base": Color("#05060a"),
	&"bg.grid": Color("#10131f"),
	&"surface.panel": Color("#0c0e16"),
	&"surface.raised": Color("#141826"),
	&"surface.hover": Color("#1d2236"),
	&"surface.cell": Color("#08090f"),
	&"surface.wall": Color("#262b40"),
	&"line.subtle": Color("#252a40"),
	&"line.control": Color("#6e76a3"),
	&"line.grid": Color("#151a2b"),
	&"line.board": Color("#2c3350"),
	&"text.primary": Color("#eef0ff"),
	&"text.secondary": Color("#a3abcf"),
	&"text.disabled": Color("#8189ad"),
	&"accent": Color("#b17cff"),
	&"on.accent": Color("#05060a"),
	&"signal": Color("#a8f04a"),
	&"signal.off": Color("#232838"),
	&"action.primary": Color("#b17cff"),
	&"on.primary": Color("#05060a"),
	&"action.pulse": Color("#a8f04a"),
	&"focus.ring": Color("#ffffff"),
	&"focus.gap": Color("#05060a"),
	&"status.good": Color("#a8f04a"),
	&"status.danger": Color("#ff7a7a"),
	&"status.danger.fill": Color("#dc2626"),
	&"status.warn": Color("#f0a6ff"),
	&"status.stasis": Color("#9ca3af"),
	&"gauge.chaos": Color("#ef4444"),
	&"gauge.chaos.text": Color("#ff8a8a"),
	&"gauge.order": Color("#3b82f6"),
	&"gauge.order.text": Color("#7aa7ff"),
	&"star.fill": Color("#fff1c2"),
	&"star.empty": Color("#7c84ad"),
	# Dark Stage (game look spec): the board's own colours.
	&"board.bg": Color("#030304"),
	&"board.grid": Color("#1a1a3a"),
	&"surface.glass": Color(1, 1, 1, 0.05),
	&"glass.highlight": Color(1, 1, 1, 0.16),
	&"light.solus": Color("#fff4e0"),
	&"stage.fill": Color("#fff4e0"),
	&"stage.chaos": Color("#6619ff"),
	&"stage.muted": Color("#8f979c"),
	# The board's pieces in the landing page's language (look port T4, the
	# sample board): the glass cell (fill, 1 px edge, top light), the
	# Barrier (ink #f1f3f1 at 10 / 30 / 40 %), the Observer's inner ring
	# and its fill arc.
	&"cell.glass": Color(1, 1, 1, 0.05),
	&"cell.edge": Color(1, 1, 1, 0.07),
	&"cell.top": Color(1, 1, 1, 0.12),
	&"wall.fill": Color("#f1f3f1", 0.1),
	&"wall.hatch": Color("#f1f3f1", 0.3),
	&"wall.edge": Color("#f1f3f1", 0.4),
	&"collector.ring": Color("#fff4e0", 0.45),
	&"collector.fill": Color("#fff4e0"),
	# The refused-move edge (look port design section 7, owner answer 3): a
	# rose red apart from Kin's orange light and from Amplitude's red. Only
	# ever an edge on a cell, never a dot or a fill; not a chrome accent.
	&"board.refused": Color("#ff4d6a"),
	# Basis (stasis) ends a try: its flash is `status.stasis`, and
	# `board.stasis.dim` is the modulate that greys the grid and the
	# operators out (a token, so high contrast keeps the greyed board legible).
	&"board.stasis.dim": Color("#8c919e"),
	# Dark Stage Phase 2 (game look spec section 8): the calm backing behind
	# the portrait info strip (`calm.shade`, a soft dark shade that is never
	# bordered) and its opaque stand-in for the contrast rules
	# (`calm.ground`: the shade over the stage); the black glass of a pill.
	&"calm.shade": Color(0.012, 0.012, 0.02, 0.86),
	&"calm.ground": Color("#040406"),
	&"glass.black": Color(0.0, 0.0, 0.0, 0.62),
	# The HUD's controls on the stage (Phase 2, second slice): quieter text
	# (the status line, the timer's words; `stage.ink`, a warm grey) and the
	# ink on the one filled pill, Pulse (`on.stage`, on stage.fill).
	&"stage.ink": Color("#c4beb3"),
	&"on.stage": Color("#0a0806"),
	# The title's controls on the stage (entry menu mock 2026-11-26): a
	# neutral grey edge for its glass pills and keycaps (`line.stage`; the
	# HUD keeps line.control) and the keycap's near-black face (`cap.stage`).
	&"line.stage": Color("#73716d"),
	&"cap.stage": Color("#131315"),
}

## High contrast mode (spec 14.6: #1a1a1a screen, black panels, white edges,
## yellow focus). No glow, no scanlines.
const TOKENS_HIGH_CONTRAST: Dictionary = {
	&"bg.base": Color("#1a1a1a"),
	&"bg.grid": Color("#3a3a6a"),
	&"surface.panel": Color("#000000"),
	&"surface.raised": Color("#0d0d0d"),
	&"surface.hover": Color("#262626"),
	&"surface.cell": Color("#0b0b0b"),
	&"surface.wall": Color("#6a6a6a"),
	&"line.subtle": Color("#8c8c8c"),
	&"line.control": Color("#ffffff"),
	&"line.grid": Color("#3a3a6a"),
	&"line.board": Color("#ffffff"),
	&"text.primary": Color("#ffffff"),
	&"text.secondary": Color("#e6e6e6"),
	&"text.disabled": Color("#a6a6a6"),
	&"accent": Color("#c0a0f8"),
	&"on.accent": Color("#000000"),
	&"signal": Color("#c8ff6e"),
	&"signal.off": Color("#3a3a3a"),
	&"action.primary": Color("#ffffff"),
	&"on.primary": Color("#000000"),
	&"action.pulse": Color("#c8ff6e"),
	&"focus.ring": Color("#ffe14d"),
	&"focus.gap": Color("#000000"),
	&"status.good": Color("#c8ff6e"),
	&"status.danger": Color("#ff6b6b"),
	&"status.danger.fill": Color("#ff5a5a"),
	&"status.warn": Color("#f5c2ff"),
	&"status.stasis": Color("#d1d5db"),
	&"gauge.chaos": Color("#ff5a5a"),
	&"gauge.chaos.text": Color("#ff6b6b"),
	&"gauge.order": Color("#5aa0ff"),
	&"gauge.order.text": Color("#5aa0ff"),
	&"star.fill": Color("#fff1c2"),
	&"star.empty": Color("#a6a6a6"),
	&"board.bg": Color("#000000"),
	&"board.grid": Color("#3a3a6a"),
	&"surface.glass": Color("#0b0b0b"),
	&"glass.highlight": Color(1, 1, 1, 0),
	&"light.solus": Color("#ffffff"),
	&"stage.fill": Color("#ffffff"),
	&"stage.chaos": Color("#6e19ff"),
	&"stage.muted": Color("#a6a6a6"),
	&"cell.glass": Color("#26262b"),
	&"cell.edge": Color("#ffffff"),
	&"cell.top": Color(1, 1, 1, 0),
	# Brighter than the cell (3:1, CONTRAST_PAIRS_HIGH) so a Barrier is told
	# from an empty cell by its fill as well as its hatch.
	&"wall.fill": Color("#7a7a80"),
	&"wall.hatch": Color("#ffffff"),
	&"wall.edge": Color("#ffffff"),
	&"collector.ring": Color("#ffffff"),
	&"collector.fill": Color("#ffe14d"),
	&"board.refused": Color("#ff4d6a"),
	&"board.stasis.dim": Color("#c4c8cf"),
	&"calm.shade": Color("#000000"),
	&"calm.ground": Color("#000000"),
	&"glass.black": Color("#000000"),
	&"stage.ink": Color("#e6e6e6"),
	&"on.stage": Color("#000000"),
	&"line.stage": Color("#ffffff"),
	&"cap.stage": Color("#000000"),
}

## Colour-blind modes (spec 14.3) in which a chrome accent would look like a
## particle or operator colour get their own accents, in both contrast modes.
## Under protanopia and deuteranopia every violet reads as the blue particle
## and every lilac stays too close to it, and lime reads as the yellow one, so
## those modes use a mid leaf green accent (dark enough that the white and the
## yellow focus rings still stand apart: ACCENT_FOCUS_MIN_RATIO), a pale lime
## signal (it differs from the accent by lightness) and a dark amber "warn"
## (the board's yellows and oranges are all light). Under tritanopia the pink
## "warn" reads as the pink particle, so it becomes magenta there. The values
## were found by search against the unit test (simulated vision, CIELAB). In
## normal mode the primary button fill follows the accent.
const COLOR_BLIND_OVERRIDES: Dictionary = {
	&"deuteranopia": {
		&"accent": Color("#88d070"), &"signal": Color("#ddff99"),
		&"action.pulse": Color("#ddff99"), &"status.good": Color("#ddff99"),
		&"status.warn": Color("#c86818"),
	},
	&"protanopia": {
		&"accent": Color("#88d070"), &"signal": Color("#ddff99"),
		&"action.pulse": Color("#ddff99"), &"status.good": Color("#ddff99"),
		&"status.warn": Color("#c86818"),
	},
	&"tritanopia": {
		&"status.warn": Color("#e818f0"),
	},
}

## Chrome colours that must not look like an operator or particle colour
## (design call 1): every saturated colour the menus, the HUD rail and the
## board's chrome draw with (accent, LEDs, the Pulse key, "good", combo
## highlights, stars).
const CHROME_ACCENTS: Array[StringName] = [
	&"accent", &"signal", &"action.pulse", &"status.good", &"status.warn", &"star.fill",
	&"stage.fill", &"stage.chaos",
]
## The accent edge of a selected tab and the focus ring must not look alike
## (WCAG 2.4.7): their contrast ratio is at least this in every mode.
const ACCENT_FOCUS_MIN_RATIO: float = 1.4

## Every pair that must meet a WCAG contrast minimum, in every mode:
## [foreground, background, minimum]. 4.5 for text, 3.0 for outlines, focus
## rings and graphics (WCAG 1.4.3 / 1.4.11).
const CONTRAST_PAIRS: Array = [
	[&"text.primary", &"bg.base", 4.5], [&"text.primary", &"surface.panel", 4.5],
	[&"text.primary", &"surface.raised", 4.5], [&"text.primary", &"surface.hover", 4.5],
	[&"text.primary", &"surface.cell", 4.5],
	[&"text.secondary", &"bg.base", 4.5], [&"text.secondary", &"surface.panel", 4.5],
	[&"text.secondary", &"surface.raised", 4.5], [&"text.secondary", &"surface.hover", 4.5],
	[&"text.disabled", &"surface.panel", 4.5], [&"text.disabled", &"surface.raised", 4.5],
	[&"text.disabled", &"surface.hover", 4.5],
	[&"accent", &"bg.base", 4.5], [&"accent", &"surface.panel", 4.5],
	[&"accent", &"surface.raised", 4.5], [&"accent", &"surface.hover", 4.5],
	[&"signal", &"surface.panel", 4.5], [&"signal", &"surface.raised", 4.5],
	[&"on.accent", &"accent", 4.5], [&"on.primary", &"action.primary", 4.5],
	[&"status.good", &"surface.panel", 4.5], [&"status.good", &"surface.raised", 4.5],
	[&"status.danger", &"surface.panel", 4.5], [&"status.danger", &"surface.raised", 4.5],
	[&"status.danger", &"surface.hover", 4.5], [&"status.danger", &"bg.base", 4.5],
	[&"status.warn", &"surface.panel", 4.5], [&"status.warn", &"surface.raised", 4.5],
	[&"status.stasis", &"surface.panel", 4.5], [&"status.stasis", &"surface.raised", 4.5],
	[&"gauge.chaos.text", &"surface.panel", 4.5], [&"gauge.order.text", &"surface.panel", 4.5],
	[&"gauge.chaos.text", &"surface.raised", 4.5], [&"gauge.order.text", &"surface.raised", 4.5],
	[&"line.control", &"bg.base", 3.0], [&"line.control", &"surface.panel", 3.0],
	[&"line.control", &"surface.raised", 3.0], [&"line.control", &"surface.hover", 3.0],
	[&"line.control", &"surface.cell", 3.0],
	[&"focus.ring", &"bg.base", 3.0], [&"focus.ring", &"surface.panel", 3.0],
	[&"focus.ring", &"surface.raised", 3.0], [&"focus.ring", &"surface.cell", 3.0],
	[&"focus.ring", &"focus.gap", 3.0],
	[&"action.pulse", &"surface.raised", 3.0], [&"action.primary", &"surface.panel", 3.0],
	[&"gauge.chaos", &"surface.panel", 3.0], [&"gauge.order", &"surface.panel", 3.0],
	[&"star.fill", &"surface.panel", 3.0], [&"star.empty", &"surface.panel", 3.0],
	[&"star.fill", &"bg.base", 3.0], [&"star.empty", &"bg.base", 3.0],
	[&"star.fill", &"surface.raised", 3.0], [&"star.empty", &"surface.raised", 3.0],
	[&"action.pulse", &"surface.panel", 3.0], [&"signal", &"bg.base", 3.0],
	[&"light.solus", &"board.bg", 3.0], [&"stage.fill", &"board.bg", 3.0],
	[&"stage.chaos", &"board.bg", 3.0], [&"stage.muted", &"board.bg", 3.0],
	# The strip on its calm backing and the rail (Phase 2 colours): text,
	# the Solus lights and the unlit marks.
	[&"text.primary", &"calm.ground", 4.5], [&"text.secondary", &"calm.ground", 4.5],
	[&"signal", &"calm.ground", 4.5], [&"status.good", &"calm.ground", 4.5],
	[&"light.solus", &"calm.ground", 3.0], [&"light.solus", &"surface.panel", 3.0],
	[&"stage.muted", &"calm.ground", 3.0], [&"stage.muted", &"surface.panel", 3.0],
	[&"line.control", &"calm.ground", 3.0], [&"focus.ring", &"calm.ground", 3.0],
	[&"focus.ring", &"board.bg", 3.0], [&"line.control", &"board.bg", 3.0],
	# The HUD's pills on the calm backing (Phase 2, second slice): the quiet
	# stage text, a disabled label, the ink on the filled Pulse pill, the
	# filled pill against the backing, the lit and unlit pips.
	[&"stage.ink", &"calm.ground", 4.5], [&"stage.ink", &"board.bg", 4.5],
	[&"stage.ink", &"surface.hover", 4.5],
	[&"text.disabled", &"calm.ground", 4.5], [&"on.stage", &"stage.fill", 4.5],
	[&"stage.fill", &"calm.ground", 3.0], [&"focus.ring", &"surface.hover", 3.0],
	[&"text.primary", &"board.bg", 4.5],
	# The creator splash, straight on the stage: its muted eyebrow line is
	# text, so it is held to 4.5:1 there (the 3:1 entry above is for marks).
	[&"stage.muted", &"board.bg", 4.5],
	# The thin gauge's words over the board (spec 15.34, B.3): BASIS
	# and OVERLORD in stage.muted (above), EQUILIBRIUM in status.good.
	[&"status.good", &"board.bg", 4.5],
	# A combo's banner (game_board.gd, THE WAVE BANNER).
	[&"status.warn", &"board.bg", 4.5],
	# The board's glass cells (look port T4 review): the counts, tags and
	# focus ring on a cell, the Observer's fill arc and the waiting marks'
	# wedge, and the Observer's forecast count (first world, Part D: the
	# ghost style). A translucent token is measured as drawn (over_board()).
	[&"text.primary", &"cell.glass", 4.5], [&"stage.muted", &"cell.glass", 4.5],
	[&"focus.ring", &"cell.glass", 3.0],
	[&"collector.fill", &"cell.glass", 3.0], [&"light.solus", &"cell.glass", 3.0],
	# The spill of too many, on the dark rim round a small cell's glass.
	[&"collector.fill", &"board.bg", 3.0],
	# The refused-move edge (look port T5) on the board and on a glass cell.
	[&"board.refused", &"board.bg", 3.0], [&"board.refused", &"cell.glass", 3.0],
	# Basis's flash plate text and tint on the board.
	[&"status.stasis", &"board.bg", 4.5],
	# The title (entry menu plan T3a): its text, the symbol's lights and the
	# filled Play pill straight on its ground, which is board.bg in both
	# modes (the pairs against board.bg are above); held against bg.base
	# too, as the other menu screens' ground.
	[&"stage.ink", &"bg.base", 4.5], [&"stage.muted", &"bg.base", 4.5],
	[&"light.solus", &"bg.base", 3.0], [&"stage.fill", &"bg.base", 3.0],
	# The title's neutral control edge (its glass pills and keycaps) on the
	# ground, on a hovered pill and round a keycap's face; the keycap's ink.
	[&"line.stage", &"board.bg", 3.0], [&"line.stage", &"bg.base", 3.0],
	[&"line.stage", &"calm.ground", 3.0], [&"line.stage", &"surface.hover", 3.0],
	[&"line.stage", &"cap.stage", 3.0], [&"stage.ink", &"cap.stage", 4.5],
	[&"text.primary", &"cap.stage", 4.5],
]

## Pairs that must meet their minimum in high contrast only: the edges and
## fills that tell the board's pieces apart there. With normal contrast the
## glass cells and Barriers are the landing page's faint glass (decoration;
## a Barrier also has its hatch), so these pairs do not hold there.
const CONTRAST_PAIRS_HIGH: Array = [
	[&"cell.edge", &"board.bg", 3.0], [&"cell.edge", &"cell.glass", 3.0],
	[&"wall.edge", &"board.bg", 3.0], [&"wall.hatch", &"wall.fill", 3.0],
	[&"wall.fill", &"cell.glass", 3.0], [&"collector.ring", &"cell.glass", 3.0],
]

# ----------------------------------------------------------------------------
# Type
# ----------------------------------------------------------------------------

const FONT_UI_PATH: String = "res://assets/fonts/SpaceGrotesk-Variable.ttf"
const FONT_MONO_PATH: String = "res://assets/fonts/JetBrainsMono-Variable.ttf"
## Fallback faces for the languages of spec 15.22 that the two fonts above do
## not cover: Cyrillic (Russian; Space Grotesk has none) and Hebrew (neither
## has it). Both are Noto Sans (OFL), cut down to those scripts, variable on
## the weight axis, so a fallback glyph has the weight of the text around it.
## Their vertical metrics (hhea, OS/2 typo and win) are set to Space
## Grotesk's (ascent 984, descent 292 per 1000): a Font's height is the
## largest of its fallbacks', so Noto's taller ascent (1069) would otherwise
## make every line of every language 1-2 px taller.
const FONT_FALLBACK_PATHS: Array[String] = [
	"res://assets/fonts/NotoSans-Cyrillic-Variable.ttf",
	"res://assets/fonts/NotoSansHebrew-Variable.ttf",
]
const WEIGHT_REGULAR: int = 400
const WEIGHT_MEDIUM: int = 500
const WEIGHT_SEMIBOLD: int = 600
const WEIGHT_BOLD: int = 700

## step -> [size px at scale 1.0, line height px, weight, mono]
const TYPE_SCALE: Dictionary = {
	&"caption": [14, 20, WEIGHT_SEMIBOLD, false],
	&"body": [16, 24, WEIGHT_REGULAR, false],
	&"label": [18, 24, WEIGHT_SEMIBOLD, false],
	&"heading": [22, 28, WEIGHT_BOLD, false],
	&"title": [32, 40, WEIGHT_BOLD, false],
	&"display": [52, 60, WEIGHT_BOLD, false],
	&"numeric": [16, 24, WEIGHT_MEDIUM, true],
	&"numeric.large": [22, 28, WEIGHT_BOLD, true],
	&"keycap": [14, 20, WEIGHT_BOLD, true],
	# Small mono headings drawn by widgets (the wave readout's "NEXT WAVE"; the
	# rail has no section titles since style spec 4.3 item 5) and the combo line.
	&"section": [12, 16, WEIGHT_BOLD, true],
	&"numeric.small": [13, 18, WEIGHT_BOLD, true],
}
## Base text size of the HUD rail's small buttons (Rotate, Remove, Hint,
## Restart, Menu, Settings): between caption and label, so four fit a row.
const RAIL_BUTTON_PX: int = 15
## No text is drawn smaller than this, at any font scale.
const MIN_TEXT_PX: int = 12
const FONT_SCALE_MIN: float = 0.8
const FONT_SCALE_MAX: float = 2.0

# ----------------------------------------------------------------------------
# Spacing, size, shape, motion (logical px at 1280x720, font scale 1.0)
# ----------------------------------------------------------------------------

const SPACE_1: int = 4
const SPACE_2: int = 8
const SPACE_3: int = 12
const SPACE_4: int = 16
const SPACE_6: int = 24
const SPACE_8: int = 32
const SPACE_12: int = 48

const SIZE_TARGET: float = 44.0
const SIZE_BUTTON: float = 44.0
const SIZE_BUTTON_PRIMARY: float = 56.0
const SIZE_TAB: float = 44.0
const SIZE_RAIL: float = 392.0
const SIZE_RAIL_MAX: float = 480.0
const SIZE_CONTENT_MAX: float = 960.0
const BASE_WIDTH: float = 1280.0
const BASE_HEIGHT: float = 720.0

## Compact layout (visual style spec, question 11; spec 15.16): a window
## smaller than the 1280x720 design size, down to COMPACT_MIN_WIDTH x
## COMPACT_MIN_HEIGHT, is laid out at its own size at scale 1 (Main sets the
## window's content_scale_size from content_base_size()), so text keeps its
## real size; below that the 960x540 layout is scaled down. Screens that are
## compact (is_compact()) use the COMPACT_* values.
const COMPACT_MIN_WIDTH: float = 960.0
const COMPACT_MIN_HEIGHT: float = 540.0
## The HUD rail's padding (left and right, top and bottom), gap between its
## parts and distance from the window edge in the compact layout (SPACE_4,
## SPACE_4, 6 and 8 otherwise).
const COMPACT_RAIL_PAD: float = 10.0
const COMPACT_RAIL_PAD_Y: float = 8.0
const COMPACT_GAP: int = SPACE_1
const COMPACT_EDGE: float = 4.0
## Portrait layout (spec 15.25): a window whose height is at least
## PORTRAIT_ENTER_RATIO times its width enters the portrait form; it returns
## to landscape when its width is at least its height, and in between it
## keeps the form it has (is_portrait()). The portrait base is the window's
## own size in points while it is 320-600 wide and at least 540 high
## (PORTRAIT_MIN, spec 15.35; PORTRAIT_MAX_WIDTH); smaller windows are
## scaled down.
## Wider ones (tablets, amendment 2026-11-22, "board first") are laid out
## at their own width at a scale of clamp(width / 600, 1, PORTRAIT_TABLET_SCALE)
## (portrait_scale()), so up to 690 points they keep the 600-wide phone base
## and above that the base grows past 600 while controls are drawn at most
## 1.15 times their size. PORTRAIT_MIN_CELL is the smallest board cell upright.
const PORTRAIT_ENTER_RATIO: float = 1.15
const PORTRAIT_MIN: Vector2 = Vector2(320, 540)
const PORTRAIT_MAX_WIDTH: float = 600.0
const PORTRAIT_TABLET_SCALE: float = 1.15
const PORTRAIT_MIN_CELL: float = 24.0
## Sideways windows whose height is at least TALL_LANDSCAPE_RATIO times their
## width (4:3, 16:10; not 16:9 or 1024x600) are "tall" (is_tall_landscape(),
## spec 15.16 amendment 2026-11-22): their base has the window's own shape,
## the board keeps the room for its lost-particle marks beside it, and the
## HUD rail is as tall as its parts.
const TALL_LANDSCAPE_RATIO: float = 0.6
## Narrowest compact rail: the four rail buttons fit one row, Rotate, Remove
## and the mistakes toggle fit the edit row, and the compact timer fits
## beside the Skip key; a 12 x 12 grid keeps 44 px cells beside it at
## 960 x 540.
const COMPACT_RAIL_MIN: float = 400.0
## Board margin in the compact layout (16 otherwise): small enough that the
## 12-row grid of level 64 (old 25) keeps 44 px cells in a 540 px tall window.
const COMPACT_BOARD_MARGIN: float = 6.0
## Primary buttons (Pulse) in the compact layout: the touch target, not 56.
const COMPACT_BUTTON_PRIMARY: float = SIZE_TARGET

## 45-degree corner cuts: chips, keycaps, pips / buttons, rows, tabs / panels,
## cards, dialogs.
const CUT_S: float = 4.0
const CUT_M: float = 6.0
const CUT_L: float = 12.0

const BORDER_SUBTLE: int = 1
const BORDER_CONTROL: int = 2
const BORDER_FOCUS: int = 3
const BORDER_FOCUS_HIGH_CONTRAST: int = 4
## The selected LED tab in high contrast (style_led_tab()).
const BORDER_TAB_SELECTED_HIGH_CONTRAST: int = 4
const FOCUS_GAP: int = 2
## The cut corners of a card's back face (panel_box(&"row_back")): top right
## and bottom left, where a front face cuts all four.
const ROW_BACK_CORNERS: int = ChamferStyleBox.CORNER_TOP_RIGHT | ChamferStyleBox.CORNER_BOTTOM_LEFT

## No light rises from 0 to full or falls from full to 0 in less than this, s
## (Dark Stage: nothing on the board flashes).
const LIGHT_EASE_MIN: float = 0.5
const MOTION_FAST: float = 0.12
const MOTION_BASE: float = 0.18
const MOTION_SLOW: float = 0.32
## One glow breath per half music phrase (4 s): far below any flash rate.
const GLOW_PERIOD: float = MusicKeyCycle.PHRASE_SECONDS * 0.5
const GLOW_ALPHA_MIN: float = 0.10
const GLOW_ALPHA_MAX: float = 0.22
## Width of the glow halo around lit chrome, px.
const GLOW_WIDTH: float = 4.0
## Space for the LED at the left of a tab's text, px at font scale 1.0.
const TAB_LED_SPACE: float = 18.0
## Static scanlines on panels: one faint line every SCANLINE_STEP px.
const SCANLINE_STEP: float = 3.0
const SCANLINE_ALPHA: float = 0.035

# ----------------------------------------------------------------------------
# Theme type variations
# ----------------------------------------------------------------------------

const BUTTON_PRIMARY: StringName = &"ButtonPrimary"
const BUTTON_PULSE: StringName = &"ButtonPulse"
const BUTTON_DANGER: StringName = &"ButtonDanger"
const BUTTON_QUIET: StringName = &"ButtonQuiet"
const BUTTON_CARD: StringName = &"ButtonCard"
const BUTTON_CARD_DIM: StringName = &"ButtonCardDim"
const BUTTON_TAB: StringName = &"ButtonTab"
## The HUD rail's small buttons: the plain console button at RAIL_BUTTON_PX
## with 6 px vertical padding (still >= SIZE_TARGET tall).
const BUTTON_RAIL: StringName = &"ButtonRail"
## The Pulse key of the compact HUD: BUTTON_PULSE with 4 px vertical padding,
## so its row is SIZE_TARGET (44 px) tall.
const BUTTON_PULSE_COMPACT: StringName = &"ButtonPulseCompact"
## QUIET PULSE (Hud): Pulse while its press would lose the try: black glass
## with Pulse's light as its edge, the same size and type.
const BUTTON_PULSE_QUIET: StringName = &"ButtonPulseQuiet"
const BUTTON_PULSE_QUIET_COMPACT: StringName = &"ButtonPulseQuietCompact"
## The title's menu buttons (Dark Stage Phase 3, entry menu plan T3a): a
## black-glass pill at the label type step with the plain button's padding
## (12 x 8 px), so it keeps the size of the button it replaces.
const BUTTON_GLASS: StringName = &"ButtonGlass"
## The HUD's icon buttons (HudIcons.attach(), task 9 of "simpler start"): a
## round black-glass pill, 44 px square at least (HudIcons gives it the size
## of its scale), no content margins; the icon is drawn on it, and the board
## screen's low pill has a small word under the icon.
const BUTTON_ICON: StringName = &"ButtonIcon"
const PANEL_CHAMFER: StringName = &"PanelChamfer"
const PANEL_ROW: StringName = &"PanelRow"
const PANEL_ROW_ACTIVE: StringName = &"PanelRowActive"
const PANEL_NOTE: StringName = &"PanelNote"
const PANEL_INSET: StringName = &"PanelInset"
const CHIP: StringName = &"Chip"
const KEYCAP: StringName = &"Keycap"
const LABEL_BODY: StringName = &"LabelBody"
const LABEL_CAPTION: StringName = &"LabelCaption"
const LABEL_MUTED: StringName = &"LabelMuted"
const LABEL_ACCENT: StringName = &"LabelAccent"
const LABEL_GOOD: StringName = &"LabelGood"
const LABEL_DANGER: StringName = &"LabelDanger"
const LABEL_WARN: StringName = &"LabelWarn"
const LABEL_NUMERIC: StringName = &"LabelNumeric"
const LABEL_NUMERIC_LARGE: StringName = &"LabelNumericLarge"
const HEADER_SMALL: StringName = &"HeaderSmall"
const HEADER_LARGE: StringName = &"HeaderLarge"
const HEADER_TITLE: StringName = &"HeaderTitle"
const HEADER_DISPLAY: StringName = &"HeaderDisplay"
## HUD rail labels: the status line (caption, secondary / danger), score
## readouts (mono), the tutorial's step label.
const LABEL_STATUS: StringName = &"LabelStatus"
const LABEL_STATUS_ERROR: StringName = &"LabelStatusError"
const LABEL_READOUT_ACCENT: StringName = &"LabelReadoutAccent"
const LABEL_READOUT_GOOD: StringName = &"LabelReadoutGood"
const LABEL_STEP: StringName = &"LabelStep"

## variation -> button kind of button_box().
const BUTTON_VARIATIONS: Dictionary = {
	&"ButtonPrimary": &"primary", &"ButtonPulse": &"pulse", &"ButtonDanger": &"danger",
	&"ButtonQuiet": &"quiet", &"ButtonCard": &"card", &"ButtonCardDim": &"card_dim",
	&"ButtonTab": &"tab", &"ButtonRail": &"button", &"ButtonGlass": &"button",
	&"ButtonIcon": &"button",
}
## variation -> panel kind of panel_box().
const PANEL_VARIATIONS: Dictionary = {
	&"PanelChamfer": &"panel", &"PanelRow": &"row",
	&"PanelRowActive": &"row_active", &"PanelNote": &"note", &"PanelInset": &"inset",
	&"Chip": &"chip",
}
## variation -> [type step, colour token].
const LABEL_VARIATIONS: Dictionary = {
	&"LabelBody": [&"body", &"text.primary"],
	&"LabelCaption": [&"caption", &"text.secondary"],
	&"LabelMuted": [&"body", &"text.secondary"],
	&"LabelAccent": [&"body", &"accent"],
	&"LabelGood": [&"body", &"status.good"],
	&"LabelDanger": [&"body", &"status.danger"],
	&"LabelWarn": [&"body", &"status.warn"],
	&"LabelNumeric": [&"numeric", &"text.primary"],
	&"LabelNumericLarge": [&"numeric.large", &"text.primary"],
	&"HeaderSmall": [&"label", &"text.primary"],
	&"HeaderLarge": [&"heading", &"text.primary"],
	&"HeaderTitle": [&"title", &"text.primary"],
	&"HeaderDisplay": [&"display", &"text.primary"],
	&"Keycap": [&"keycap", &"text.primary"],
	&"LabelStatus": [&"caption", &"stage.ink"],
	&"LabelStatusError": [&"caption", &"status.danger"],
	&"LabelReadoutAccent": [&"numeric.small", &"accent"],
	&"LabelReadoutGood": [&"numeric.small", &"status.good"],
	&"LabelStep": [&"numeric", &"text.primary"],
}

## The window forms (spec 15.35, C.3): landscape, upright (spec 15.25)
## and the sideways phone (laid out at its own size, with wings).
const FORM_LANDSCAPE: StringName = &"landscape"
const FORM_UPRIGHT: StringName = &"upright"
const FORM_SIDEWAYS: StringName = &"sideways"
## The sideways phone form (C.3): a touch-only device lower than
## SIDEWAYS_ENTER_H points enters it, one in it leaves it at
## SIDEWAYS_LEAVE_H (hysteresis, as upright has); it is laid out at its own
## size down to SIDEWAYS_MIN_H points high, scaled down below that.
const SIDEWAYS_ENTER_H: float = 540.0
const SIDEWAYS_LEAVE_H: float = 560.0
const SIDEWAYS_MIN_H: float = 280.0

## The window form Main uses now (one of the FORM_* names). Main sets it
## (set_form()); tests that set it put it back to FORM_LANDSCAPE.
static var _form: StringName = FORM_LANDSCAPE
static var _fonts: Dictionary = {}
static var _font_files: Dictionary = {}
static var _theme: Theme = null
static var _theme_key: String = ""


# ----------------------------------------------------------------------------
# Settings (safe without the autoload)
# ----------------------------------------------------------------------------

## The SettingsManager autoload, or null when it is not in the tree.
static func settings() -> Node:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop
		if tree.root != null:
			return tree.root.get_node_or_null(^"SettingsManager")
	return null


static func high_contrast() -> bool:
	var node: Node = settings()
	if node == null:
		return false
	var value: Variant = node.get(&"high_contrast_mode")
	return value is bool and value


static func reduced_motion() -> bool:
	var node: Node = settings()
	if node == null:
		return false
	var value: Variant = node.get(&"reduced_motion")
	return value is bool and value


static func color_blind_mode() -> StringName:
	var node: Node = settings()
	if node == null:
		return &"off"
	var value: Variant = node.get(&"color_blind_mode")
	if value is StringName or value is String:
		return StringName(value)
	return &"off"


## SettingsManager.font_scale clamped to 0.8-2.0 (1.0 without the autoload).
static func font_scale() -> float:
	var node: Node = settings()
	if node == null:
		return 1.0
	var value: Variant = node.get(&"font_scale")
	if value is float or value is int:
		return clampf(float(value), FONT_SCALE_MIN, FONT_SCALE_MAX)
	return 1.0


# ----------------------------------------------------------------------------
# Colours
# ----------------------------------------------------------------------------

## Every colour token name.
static func token_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for key: StringName in TOKENS_NORMAL.keys():
		names.append(key)
	return names


static func has_token(token: StringName) -> bool:
	return TOKENS_NORMAL.has(token)


## All tokens for a mode, overrides applied.
static func tokens(hc: bool, mode: StringName = &"off") -> Dictionary:
	var out: Dictionary = (TOKENS_HIGH_CONTRAST if hc else TOKENS_NORMAL).duplicate()
	if COLOR_BLIND_OVERRIDES.has(mode):
		var overrides: Dictionary = COLOR_BLIND_OVERRIDES[mode]
		for key: StringName in overrides.keys():
			out[key] = overrides[key]
	if not hc:
		out[&"action.primary"] = out[&"accent"]
	return out


## Token `token` in a given mode (pure). An unknown token is magenta and
## logs a warning, so a typo shows at once.
static func color_for(token: StringName, hc: bool, mode: StringName = &"off") -> Color:
	var table: Dictionary = tokens(hc, mode)
	if not table.has(token):
		push_warning("UiStyle: unknown colour token '%s'" % token)
		return Color.MAGENTA
	var value: Color = table[token]
	return value


## Token `token` for the current settings.
static func color(token: StringName) -> Color:
	return color_for(token, high_contrast(), color_blind_mode())


## WCAG relative luminance of `c` (alpha ignored).
static func relative_luminance(c: Color) -> float:
	return 0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b)


## `color` as drawn over `under`: a translucent colour blended onto it,
## opaque. An opaque `color` is itself.
static func blend_over(color: Color, under: Color) -> Color:
	var out: Color = Color(under.r, under.g, under.b, 1.0).lerp(Color(color.r, color.g, color.b, 1.0), color.a)
	out.a = 1.0
	return out


## The colour of `background` as the board draws it (over board.bg) and of
## `foreground` over that, for a contrast pair: [foreground, background].
static func pair_as_drawn(foreground: StringName, background: StringName, hc: bool, mode: StringName = &"off") -> Array[Color]:
	var ground: Color = blend_over(color_for(background, hc, mode), color_for(&"board.bg", hc, mode))
	return [blend_over(color_for(foreground, hc, mode), ground), ground]


## WCAG contrast ratio of two colours, 1-21.
static func contrast_ratio(a: Color, b: Color) -> float:
	var la: float = relative_luminance(a)
	var lb: float = relative_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _channel(value: float) -> float:
	return value / 12.92 if value <= 0.04045 else pow((value + 0.055) / 1.055, 2.4)


# ----------------------------------------------------------------------------
# Fonts and type
# ----------------------------------------------------------------------------

## The Space Grotesk face at `weight` (300-700), for all UI text.
static func font(weight: int = WEIGHT_REGULAR) -> Font:
	return _variation(FONT_UI_PATH, weight, 0)


## The JetBrains Mono face at `weight` (100-800): numbers, timers, keycaps.
static func mono_font(weight: int = WEIGHT_MEDIUM) -> Font:
	return _variation(FONT_MONO_PATH, weight, 0)


## The face of a TYPE_SCALE step.
static func font_for(step: StringName) -> Font:
	var spec: Array = TYPE_SCALE.get(step, TYPE_SCALE[&"body"])
	var weight: int = spec[2]
	var is_mono: bool = spec[3]
	return mono_font(weight) if is_mono else font(weight)


## True when both bundled font files load (false means the engine default is
## used instead, and a warning was logged).
static func fonts_available() -> bool:
	return _file(FONT_UI_PATH) != null and _file(FONT_MONO_PATH) != null


static func _file(path: String) -> FontFile:
	if _font_files.has(path):
		return _font_files[path]
	var file: FontFile = null
	if ResourceLoader.exists(path):
		file = load(path) as FontFile
	if file == null:
		push_warning("UiStyle: font %s could not be loaded; using the default font" % path)
	_font_files[path] = file
	return file


static func _variation(path: String, weight: int, spacing: int) -> Font:
	var key: String = "%s|%d|%d" % [path, weight, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var file: FontFile = _file(path)
	var face: Font = ThemeDB.fallback_font
	if file != null:
		var variation: FontVariation = FontVariation.new()
		variation.base_font = file
		# The axis key must be the integer OpenType tag: a String key
		# ("wght") is ignored and every weight renders at the file default.
		variation.variation_opentype = {weight_tag(): weight}
		variation.spacing_glyph = spacing
		var fallbacks: Array[Font] = []
		for fallback_path: String in FONT_FALLBACK_PATHS:
			var fallback_file: FontFile = _file(fallback_path)
			if fallback_file != null:
				var fallback: FontVariation = FontVariation.new()
				fallback.base_font = fallback_file
				fallback.variation_opentype = {weight_tag(): clampi(weight, 100, 900)}
				fallbacks.append(fallback)
		variation.fallbacks = fallbacks
		face = variation
	_fonts[key] = face
	return face


## The integer OpenType tag of the weight axis ("wght"), the key that
## FontVariation.variation_opentype reads.
static func weight_tag() -> int:
	return TextServerManager.get_primary_interface().name_to_tag("wght")


## `base` px (a size, a gap, a margin) scaled by the font scale, never
## below 8. Text sizes use text_px().
static func px(base: int) -> int:
	return maxi(8, roundi(float(base) * font_scale()))


## A text size: `base` px scaled by the font scale, never below MIN_TEXT_PX
## (ThemePalette.font_size, so every HUD and board label, uses it).
static func text_px(base: int) -> int:
	return maxi(MIN_TEXT_PX, roundi(float(base) * font_scale()))


## The logical size (Window.content_scale_size) for a window of
## `window_px` device pixels on a screen of `screen_scale` device pixels per
## point (DisplayServer.screen_get_scale(): 2 on a Retina Mac, the
## devicePixelRatio on the web, 1 elsewhere). The window is measured in
## points / CSS px. Landscape: the window itself at scale 1 between 960x540
## and 1280x720 (keeping the 16:9 base), 1280x720 above that (scaled up),
## and 960x540 below it (scaled down). A tall sideways window
## (is_tall_landscape(), spec 15.16 amendment 2026-11-22) keeps its own shape:
## at scale 1 while it is 960-1280 points wide, 1280 wide above that and 960
## wide below it (what the window's "expand" aspect gave before, now stated).
## `window_form` is one of the FORM_* names. FORM_UPRIGHT (spec 15.25,
## 15.35): the window itself at scale 1 while it is 320-600 points wide
## and at least 540 high; narrower or shorter, scaled down uniformly to at
## least 320x540 (PORTRAIT_MIN, the window's aspect kept); wider than 600, at
## its own width at the scale portrait_scale() (at most
## PORTRAIT_TABLET_SCALE). FORM_SIDEWAYS (15.35, C.3): the window
## itself at scale 1 down to SIDEWAYS_MIN_H points high; lower, scaled down
## uniformly to that height (568x270 -> 589x280). Pure.
static func content_base_size(window_px: Vector2, screen_scale: float = 1.0, window_form: StringName = FORM_LANDSCAPE) -> Vector2i:
	var points: Vector2 = window_px / maxf(1.0, screen_scale)
	if window_form == FORM_UPRIGHT:
		return _portrait_base(points)
	if window_form == FORM_SIDEWAYS:
		var k: float = maxf(1.0, SIDEWAYS_MIN_H / maxf(1.0, points.y))
		return Vector2i(roundi(points.x * k), roundi(points.y * k))
	if is_tall_landscape(points):
		var k: float = clampf(points.x / BASE_WIDTH, COMPACT_MIN_WIDTH / BASE_WIDTH, 1.0) * BASE_WIDTH / points.x
		return Vector2i(roundi(points.x * k), roundi(points.y * k))
	var fit: float = minf(points.x / BASE_WIDTH, points.y / BASE_HEIGHT)
	var s: float = clampf(fit, COMPACT_MIN_HEIGHT / BASE_HEIGHT, 1.0)
	return Vector2i(roundi(BASE_WIDTH * s), roundi(BASE_HEIGHT * s))


## The portrait base for a window of `points` (see content_base_size()).
static func _portrait_base(points: Vector2) -> Vector2i:
	var w: float = maxf(1.0, points.x)
	var h: float = maxf(1.0, points.y)
	# Logical px per point: 1 inside the range; below the floor the window
	# is drawn smaller (k > 1), above 600 wide larger (k < 1).
	var k: float = 1.0 / portrait_scale(w)
	k = maxf(k, maxf(PORTRAIT_MIN.x / w, PORTRAIT_MIN.y / h))
	return Vector2i(roundi(w * k), roundi(h * k))


## The drawing scale of an upright window `width` points wide (spec 15.25,
## amendment 2026-11-22): 1 up to 600, width / 600 up to 690, then
## PORTRAIT_TABLET_SCALE. Pure.
static func portrait_scale(width: float) -> float:
	return clampf(width / PORTRAIT_MAX_WIDTH, 1.0, PORTRAIT_TABLET_SCALE)


## True when a sideways window or view of `view` is taller than
## TALL_LANDSCAPE_RATIO (see the constant). The caller knows the form; an
## upright view is never asked. Pure.
static func is_tall_landscape(view: Vector2) -> bool:
	return view.x > 0.0 and view.y >= view.x * TALL_LANDSCAPE_RATIO


## True when a window of `view` points is in the portrait form, given the
## form it is in now (`was_portrait`): it enters portrait when its height is
## at least PORTRAIT_ENTER_RATIO times its width, leaves it when its width
## is at least its height, and keeps its form in between, so a near-square
## window or Safari's sliding toolbar cannot flip it back and forth. Pure.
static func is_portrait(view: Vector2, was_portrait: bool) -> bool:
	if view.x <= 0.0 or view.y <= 0.0:
		return was_portrait
	if was_portrait:
		return view.x < view.y
	return view.y >= view.x * PORTRAIT_ENTER_RATIO


## The form for a window of `points` (spec 15.35, C.3), given the
## form it is in now (`was`) and whether the device is touch only
## (KeyHints.is_touch_only()): upright by is_portrait(); else the sideways
## phone form on a touch-only device lower than SIDEWAYS_ENTER_H, kept while
## it was sideways and lower than SIDEWAYS_LEAVE_H; else landscape. A
## desktop window is never sideways, however low. Pure.
static func form_for(points: Vector2, was: StringName, touch_only: bool) -> StringName:
	if is_portrait(points, was == FORM_UPRIGHT):
		return FORM_UPRIGHT
	if touch_only:
		if points.y < SIDEWAYS_ENTER_H:
			return FORM_SIDEWAYS
		if was == FORM_SIDEWAYS and points.y < SIDEWAYS_LEAVE_H:
			return FORM_SIDEWAYS
	return FORM_LANDSCAPE


## The window form Main uses now (one of the FORM_* names; FORM_LANDSCAPE
## by default).
static func form() -> StringName:
	return _form


## Sets the window form (Main, when the window flips; tests, which put it
## back to FORM_LANDSCAPE).
static func set_form(value: StringName) -> void:
	_form = value


## True in the upright form (spec 15.25): form() == FORM_UPRIGHT. Screens
## that build a different tree upright ask this; the sideways form is not
## upright.
static func portrait_form() -> bool:
	return _form == FORM_UPRIGHT


## True when a screen of logical size `view` is smaller than the 1280x720
## design size in either direction: it then uses the compact layout (always
## upright, where the view is at most 600 wide). Pure.
static func is_compact(view: Vector2) -> bool:
	return view.x < BASE_WIDTH - 0.5 or view.y < BASE_HEIGHT - 0.5


## A gap or margin: `normal` px, or `compact` px in the compact layout.
static func compact_or(view: Vector2, normal: float, compact: float) -> float:
	return compact if is_compact(view) else normal


## Size of a TYPE_SCALE step at the current font scale (>= MIN_TEXT_PX).
static func type_px(step: StringName) -> int:
	return type_px_at(step, font_scale())


## Size of a TYPE_SCALE step at `scale` (pure).
static func type_px_at(step: StringName, scale: float) -> int:
	var spec: Array = TYPE_SCALE.get(step, TYPE_SCALE[&"body"])
	var base: int = spec[0]
	return maxi(MIN_TEXT_PX, roundi(float(base) * clampf(scale, FONT_SCALE_MIN, FONT_SCALE_MAX)))


# ----------------------------------------------------------------------------
# Motion
# ----------------------------------------------------------------------------

## `seconds`, or 0 under reduced motion (tween durations).
static func motion(seconds: float) -> float:
	return 0.0 if reduced_motion() else seconds


## 0-1: the slow breathing of lit chrome at `time_sec` (a cosine with period
## GLOW_PERIOD). Constant 0.5 under reduced motion.
static func glow_level(time_sec: float) -> float:
	if reduced_motion():
		return 0.5
	return 0.5 - 0.5 * cos(TAU * time_sec / GLOW_PERIOD)


## `base` at the glow alpha for `time_sec` (between GLOW_ALPHA_MIN and _MAX).
## Transparent in high contrast and under reduced motion: no glow there.
static func glow_color(base: Color, time_sec: float = 0.0) -> Color:
	if high_contrast() or reduced_motion():
		return Color(base, 0.0)
	return Color(base, lerpf(GLOW_ALPHA_MIN, GLOW_ALPHA_MAX, glow_level(time_sec)))


## Draws an LED pip: lit = `signal` fill with a faint halo; off = a dark
## socket with a line.control rim (>= 3:1, so on/off is not colour alone:
## filled vs hollow).
static func draw_led(canvas: CanvasItem, center: Vector2, radius: float, lit: bool, time_sec: float = 0.0, lit_color: Color = Color(0, 0, 0, 0)) -> void:
	if radius < 1.0:
		return
	var tint: Color = color(&"signal") if lit_color.a <= 0.0 else lit_color
	if lit:
		var halo: Color = glow_color(tint, time_sec)
		if halo.a > 0.0:
			canvas.draw_circle(center, radius + GLOW_WIDTH * 0.5, halo)
		canvas.draw_circle(center, radius, tint)
	else:
		canvas.draw_circle(center, radius, color(&"signal.off"))
		canvas.draw_arc(center, radius - 0.75, 0.0, TAU, 24, color(&"line.control"), 1.5, true)


## Room at the left of a tab's text for its LED, px at the current font scale.
static func tab_led_space() -> float:
	return TAB_LED_SPACE * maxf(1.0, font_scale() * 0.8)


## A tab button (ButtonTab look) with an LED at the left of its text: the
## LED is lit on the selected tab, a hollow socket on the others, so the
## selected tab never differs by colour alone (WCAG 1.4.1). In high contrast
## its edge is the white of the others and heavier, inside the same size (in
## the accent it was the weakest box of the row). Sets the box
## overrides and the text colours (selected primary, others secondary) and
## connects the drawing once; `lit` is called on every draw. Call it again
## after a settings change.
static func style_led_tab(button: Button, lit: Callable) -> void:
	var space: float = tab_led_space()
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var tab_box: ChamferStyleBox = button_box(&"tab", state)
		tab_box.content_margin_left += space
		tab_box.content_margin_right += float(SPACE_1)
		if high_contrast() and (state == &"pressed" or state == &"hover_pressed"):
			# Drawn inside the tab: sized_border keeps its size.
			tab_box.sized_border = tab_box.border_width
			tab_box.border_width = BORDER_TAB_SELECTED_HIGH_CONTRAST
			tab_box.border_color = color(&"line.control")
		button.add_theme_stylebox_override(state, tab_box)
	button.add_theme_stylebox_override(&"focus", button_box(&"tab", &"focus"))
	button.add_theme_color_override(&"font_color", color(&"text.secondary"))
	for key: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(key, color(&"text.primary"))
	if not button.has_meta(&"ui_style_led_tab"):
		button.set_meta(&"ui_style_led_tab", true)
		button.draw.connect(func() -> void:
			var radius: float = 4.0 * maxf(1.0, font_scale() * 0.8)
			draw_led(button, Vector2(float(SPACE_3) + radius, button.size.y * 0.5), radius, bool(lit.call()), Time.get_ticks_msec() / 1000.0))
	button.queue_redraw()


## Faint static horizontal lines over `rect` (the console's screen texture).
## Nothing in high contrast or under reduced motion. They never move.
static func draw_scanlines(canvas: CanvasItem, rect: Rect2) -> void:
	if high_contrast() or reduced_motion() or rect.size.y < SCANLINE_STEP:
		return
	var points: PackedVector2Array = PackedVector2Array()
	var y: float = rect.position.y + 1.0
	while y < rect.end.y:
		points.append(Vector2(rect.position.x, y))
		points.append(Vector2(rect.end.x, y))
		y += SCANLINE_STEP
	canvas.draw_multiline(points, Color(1.0, 1.0, 1.0, SCANLINE_ALPHA), 1.0)


# ----------------------------------------------------------------------------
# StyleBoxes
# ----------------------------------------------------------------------------

## Width of the calm backing's soft edge (calm_box()), px. Not scaled with
## the font: calm_box() never fades more than its own padding, so every
## text and part on it sits on the full shade (the shade calm.ground
## stands for in CONTRAST_PAIRS).
const CALM_SOFT_EDGE: float = 4.0


## The calm backing (Dark Stage Phase 2, game look spec sections 8 and 10):
## a CalmShadeBox, a soft dark shade (calm.shade) with no border behind a
## group of read-only info (the portrait info strip). Its edge fades out
## over the last CALM_SOFT_EDGE px inside the rect (never more than the
## padding), with round corners that fade radially; nothing is drawn
## outside the rect. High contrast: a flat calm.shade fill, no soft edge.
## `pad_h` / `pad_v`: its content margins.
static func calm_box(pad_h: float = 4.0, pad_v: float = 4.0) -> CalmShadeBox:
	return calm_box_for(pad_h, pad_v, high_contrast())


## calm_box() for a given contrast mode (tests).
static func calm_box_for(pad_h: float, pad_v: float, hc: bool) -> CalmShadeBox:
	var out: CalmShadeBox = CalmShadeBox.new()
	out.shade = color_for(&"calm.shade", hc, color_blind_mode())
	out.feather = 0.0 if hc else minf(CALM_SOFT_EDGE, minf(pad_h, pad_v))
	out.content_margin_left = pad_h
	out.content_margin_right = pad_h
	out.content_margin_top = pad_v
	out.content_margin_bottom = pad_v
	return out


## A glass pill (Dark Stage Phase 2, game look spec sections 8 and 10).
## `kind` &"glass" (the default): a capsule of glass.black with a
## glass.highlight line along its top and a line.control edge (or
## `edge_token`: the title's line.stage, PILL_EDGE_STAGE). &"filled":
## the one filled pill, Pulse, in stage.fill (warm light) with its ink
## on.stage (pill_font_colors()). `state`: &"normal", &"hover", &"pressed"
## / &"hover_pressed" (a brighter fill; on glass also a BORDER_CONTROL
## light.solus edge, so a toggle that is on, an armed tray operator, has a
## heavier edge, not only another colour), &"disabled" (glass: half its
## fill, no highlight, a faded dashed edge; filled: hollow, its edge faded
## and dashed: the shape and the alpha say it, not the colour alone),
## &"focus" (the focus.ring ring outside a focus.gap band and a warm
## light.solus halo; Godot draws it over the state box, so it paints no
## fill, edge or highlight that would hide the state: a disabled or pressed
## pill keeps its look under it; on glass a faint lift, PILL_LIFT_ALPHA of
## glass.highlight, brightens it). High contrast: opaque fills, a 2 px
## edge, the yellow ring only (no lift, no halo). Reduced motion keeps
## everything but the halo.
static func pill_box(state: StringName = &"normal", kind: StringName = &"glass", edge_token: StringName = &"line.control") -> GlassPillBox:
	return pill_box_for(state, high_contrast(), reduced_motion(), kind, edge_token)


## pill_box() for a given contrast mode and motion setting (`still`:
## reduced motion), in the current colour-blind mode (tests). `edge_token`
## is a glass pill's resting edge: line.control (the HUD), or line.stage
## (the title's neutral grey, PILL_EDGE_STAGE).
static func pill_box_for(state: StringName, hc: bool, still: bool, kind: StringName = &"glass", edge_token: StringName = &"line.control") -> GlassPillBox:
	var mode: StringName = color_blind_mode()
	var out: GlassPillBox = GlassPillBox.new()
	var filled: bool = kind == &"filled"
	var light: Color = color_for(&"stage.fill", hc, mode)
	out.fill = light if filled else color_for(&"glass.black", hc, mode)
	out.highlight = Color(0, 0, 0, 0) if filled else color_for(&"glass.highlight", hc, mode)
	out.edge = light if filled else color_for(edge_token, hc, mode)
	out.edge_width = float(BORDER_CONTROL if hc else BORDER_SUBTLE)
	match state:
		&"hover":
			if filled:
				out.fill = light if hc else light.lerp(Color.WHITE, 0.5)
			else:
				out.fill = color_for(&"surface.hover", hc, mode) if hc else Color(color_for(&"surface.hover", hc, mode), 0.8)
		&"pressed", &"hover_pressed":
			if filled:
				out.fill = light.darkened(0.12)
			else:
				out.fill = color_for(&"surface.hover", hc, mode) if hc else Color(color_for(&"surface.hover", hc, mode), 0.9)
				out.edge = color_for(&"light.solus", hc, mode)
				out.edge_width = float(BORDER_CONTROL)
		&"disabled":
			if filled:
				out.fill = color_for(&"glass.black", hc, mode)
			else:
				out.fill = Color(out.fill, out.fill.a * 0.5)
			out.highlight = Color(0, 0, 0, 0)
			out.edge = Color(out.edge, 0.5)
			out.edge_dash = PILL_DISABLED_DASH
		&"focus":
			# Drawn by Godot over the state box: it paints nothing that hides
			# the state (no fill, no edge, no highlight), so a disabled pill
			# keeps its dashed faded edge and a pressed toggle its heavier
			# light.solus edge. Glass brightens by a faint lift laid over it.
			out.fill = Color(0, 0, 0, 0)
			out.edge = Color(0, 0, 0, 0)
			out.highlight = Color(0, 0, 0, 0)
			if not filled and not hc:
				out.lift = Color(color_for(&"glass.highlight", hc, mode), PILL_LIFT_ALPHA)
			out.ring = color_for(&"focus.ring", hc, mode)
			out.ring_width = float(BORDER_FOCUS_HIGH_CONTRAST if hc else BORDER_FOCUS)
			out.ring_gap = float(FOCUS_GAP)
			out.gap_color = color_for(&"focus.gap", hc, mode)
			if not hc and not still:
				out.halo = Color(color_for(&"light.solus", hc, mode), PILL_HALO_ALPHA)
				out.halo_width = GLOW_WIDTH * 2.0
	return out


## Alpha of the warm halo of a focused pill.
const PILL_HALO_ALPHA: float = 0.22
## Alpha of the light a focused glass pill gets over its state (the
## glass.highlight colour).
const PILL_LIFT_ALPHA: float = 0.1
## Dash length of a disabled pill's edge (GlassPillBox.edge_dash): disabled
## reads by shape, a broken outline, not by colour alone.
const PILL_DISABLED_DASH: float = 4.0
## The smallest side of the chamfered button box a pill button replaces
## (its outline and its cut corners): a pill button reports at least this
## (GlassPillBox.min_size), so no row of the HUD changes size.
const PILL_MIN_SHAPE: float = 2.0 * BORDER_CONTROL + CUT_M
## The button variations drawn as glass pills: the HUD's, and the title's
## menu buttons (the others stay chamfered until the rest of Phase 3).
const PILL_BUTTON_VARIATIONS: Array[StringName] = [&"ButtonRail", &"ButtonPulse", &"ButtonPulseCompact", &"ButtonPulseQuiet", &"ButtonPulseQuietCompact", &"ButtonGlass", &"ButtonIcon"]
## The resting edge of the title's glass pills (BUTTON_GLASS, the language
## toggle and bar): the mock's neutral grey, not the HUD's line.control.
const PILL_EDGE_STAGE: StringName = &"line.stage"


## A button's pill box: pill_box(state, kind) with `pad_h` / `pad_v` content
## margins, corners no rounder than keeps the content rect inside the shape
## (GlassPillBox.radius_for_pads(), or `max_radius` when that is smaller and
## 0 or more), and the minimum size of the chamfered box it replaces
## (PILL_MIN_SHAPE), so the button keeps its size.
static func pill_button_box(kind: StringName, state: StringName, pad_h: float, pad_v: float, max_radius: float = -1.0, edge_token: StringName = &"line.control") -> GlassPillBox:
	var out: GlassPillBox = pill_box(state, kind, edge_token)
	out.content_margin_left = pad_h
	out.content_margin_right = pad_h
	out.content_margin_top = pad_v
	out.content_margin_bottom = pad_v
	var fit: float = GlassPillBox.radius_for_pads(pad_h, pad_v)
	out.max_radius = fit if max_radius < 0.0 else minf(fit, max_radius)
	out.min_size = Vector2(maxf(pad_h * 2.0, PILL_MIN_SHAPE), maxf(pad_v * 2.0, PILL_MIN_SHAPE))
	return out


## Side of a round icon button (BUTTON_ICON): SIZE_TARGET (44 px) grown with
## the font scale, never smaller.
static func icon_button_side() -> float:
	return maxf(float(SIZE_TARGET), float(px(SIZE_TARGET)))


## The box of a round icon button in `state`: a glass pill with no content
## margins whose round is a full circle (max_radius -1). Its least size is
## the target (SIZE_TARGET) at every font scale; HudIcons gives the button the
## size its scale asks for (a control held back at a large font scale stays
## 44 px, mobile audit design 2026-12-22, E1).
static func icon_button_box(state: StringName) -> GlassPillBox:
	var out: GlassPillBox = pill_box(state, &"glass")
	out.content_margin_left = 0.0
	out.content_margin_right = 0.0
	out.content_margin_top = 0.0
	out.content_margin_bottom = 0.0
	out.max_radius = -1.0
	out.min_size = Vector2(SIZE_TARGET, SIZE_TARGET)
	return out


## Text colours of a pill kind (as button_font_colors()): text.primary on
## glass, on.stage on the filled pill; text.disabled when disabled (a
## disabled filled pill is hollow).
static func pill_font_colors(kind: StringName = &"glass") -> Dictionary:
	var ink: Color = color(&"on.stage") if kind == &"filled" else color(&"text.primary")
	return {
		&"font_color": ink, &"font_hover_color": ink, &"font_pressed_color": ink,
		&"font_hover_pressed_color": ink, &"font_focus_color": ink,
		&"font_disabled_color": color(&"text.disabled"),
	}

## A ChamferStyleBox.
static func box(fill: Color, edge: Color, edge_width: int = BORDER_SUBTLE, cut: float = CUT_M, pad_h: float = 12.0, pad_v: float = 8.0, corners: int = ChamferStyleBox.CORNERS_ALL) -> ChamferStyleBox:
	var out: ChamferStyleBox = ChamferStyleBox.new()
	out.bg_color = fill
	out.draw_center = fill.a > 0.0
	out.border_color = edge
	out.border_width = edge_width
	out.cut = cut
	out.corners = corners
	out.content_margin_left = pad_h
	out.content_margin_right = pad_h
	out.content_margin_top = pad_v
	out.content_margin_bottom = pad_v
	return out


## The focus ring: drawn outside the control (expand), focus.ring colour,
## with a focus.gap band inside it so it reads on filled controls too.
static func focus_box(cut: float = CUT_M, corners: int = ChamferStyleBox.CORNERS_ALL) -> ChamferStyleBox:
	var hc: bool = high_contrast()
	var width: int = BORDER_FOCUS_HIGH_CONTRAST if hc else BORDER_FOCUS
	var out: ChamferStyleBox = box(Color(0, 0, 0, 0), color(&"focus.ring"), width, cut + float(width + FOCUS_GAP) * 0.4142, 0.0, 0.0, corners)
	out.draw_center = false
	out.expand_margin = float(width + FOCUS_GAP)
	out.gap_color = color(&"focus.gap")
	out.gap_width = FOCUS_GAP
	return out


## Button StyleBox. `kind`: &"button", &"primary", &"pulse", &"danger",
## &"quiet", &"card", &"card_dim", &"tab". `state`: &"normal", &"hover",
## &"pressed", &"hover_pressed", &"disabled", &"focus". `tint` (alpha > 0)
## recolours the edge and the fill tint of a &"button" (operator tray).
static func button_box(kind: StringName = &"button", state: StringName = &"normal", tint: Color = Color(0, 0, 0, 0)) -> ChamferStyleBox:
	var hc: bool = high_contrast()
	var cut: float = CUT_L if kind == &"card" or kind == &"card_dim" else CUT_M
	var corners: int = ChamferStyleBox.CORNERS_ALL
	if kind == &"tab":
		corners = ChamferStyleBox.CORNER_TOP_LEFT | ChamferStyleBox.CORNER_TOP_RIGHT
	if state == &"focus":
		return focus_box(cut, corners)
	var raised: Color = color(&"surface.raised")
	var hover: Color = color(&"surface.hover")
	var edge_color: Color = color(&"line.control")
	var accent: Color = color(&"accent")
	var fill: Color = raised
	var edge_width: int = BORDER_CONTROL
	var glow: bool = false
	var pressed: bool = state == &"pressed" or state == &"hover_pressed"
	match kind:
		&"primary":
			var main: Color = color(&"action.primary")
			fill = main
			edge_color = main
			if state == &"hover":
				fill = main.lightened(0.12)
				glow = true
			elif pressed:
				fill = main.darkened(0.12)
		&"pulse":
			var go: Color = color(&"action.pulse")
			edge_color = go
			fill = raised.lerp(go, 0.12)
			if state == &"hover":
				fill = raised.lerp(go, 0.22)
				glow = true
			elif pressed:
				fill = raised.lerp(go, 0.32)
		&"danger":
			edge_color = color(&"status.danger")
			if state == &"hover":
				fill = hover
			elif pressed:
				fill = hover.lerp(edge_color, 0.2)
		&"quiet":
			fill = Color(0, 0, 0, 0)
			edge_color = Color(0, 0, 0, 0)
			if state == &"hover" or pressed:
				fill = hover
				edge_color = color(&"line.control")
		&"card", &"card_dim":
			# A card is a control (style spec 3.4 / 4.2): a 2 px line.control
			# edge (>= 3:1) at rest in every mode, cut CUT_L. Hover and press
			# change the fill only, so the card keeps its size and edge.
			edge_color = color(&"line.control")
			edge_width = BORDER_CONTROL
			if kind == &"card_dim":
				fill = color(&"surface.panel")
			elif state == &"hover" or pressed:
				fill = hover
		&"tab":
			fill = Color(0, 0, 0, 0)
			edge_color = color(&"line.control")
			edge_width = BORDER_SUBTLE if not hc else BORDER_CONTROL
			if state == &"hover":
				fill = hover
			elif pressed:
				fill = raised
				edge_color = accent
				edge_width = BORDER_CONTROL
		_:
			if tint.a > 0.0:
				edge_color = tint
				fill = raised.lerp(tint, 0.08)
			if state == &"hover":
				fill = hover if tint.a <= 0.0 else raised.lerp(tint, 0.22)
				edge_color = accent if tint.a <= 0.0 else tint.lightened(0.2)
				glow = true
			elif pressed:
				fill = hover.lerp(accent if tint.a <= 0.0 else tint, 0.25)
				edge_color = accent if tint.a <= 0.0 else tint
	if state == &"disabled":
		fill = color(&"surface.panel") if kind != &"quiet" and kind != &"tab" else Color(0, 0, 0, 0)
		edge_color = Color(edge_color, 0.5) if edge_color.a > 0.0 else edge_color
	var pad_h: float = 16.0 if kind == &"primary" or kind == &"pulse" else 12.0
	var out: ChamferStyleBox = box(fill, edge_color, edge_width, cut, pad_h, 8.0, corners)
	if glow and not hc and not reduced_motion():
		out.glow_color = Color(edge_color, GLOW_ALPHA_MAX)
		out.glow_width = GLOW_WIDTH
	return out


## Text colours of a button kind: {state: Color} for font_color,
## font_hover_color, font_pressed_color, font_hover_pressed_color,
## font_focus_color, font_disabled_color.
static func button_font_colors(kind: StringName = &"button") -> Dictionary:
	var ink: Color = color(&"text.primary")
	match kind:
		&"primary":
			ink = color(&"on.primary")
		&"danger":
			ink = color(&"status.danger")
		&"card_dim":
			ink = color(&"text.secondary")
	var disabled: Color = color(&"text.disabled")
	if kind == &"primary":
		disabled = color(&"text.disabled")
	return {
		&"font_color": ink, &"font_hover_color": ink, &"font_pressed_color": ink,
		&"font_hover_pressed_color": ink, &"font_focus_color": ink,
		&"font_disabled_color": disabled,
	}


## Panel StyleBox. `kind`: &"panel" (menus, dialogs; padding 24/20),
## &"rail" (HUD; padding 16), &"rail_compact" (the HUD in the compact
## layout: COMPACT_RAIL_PAD / COMPACT_RAIL_PAD_Y, CUT_M), &"row", &"row_active" (a focused/selected row:
## focus.ring edge), &"row_back" / &"row_back_active" (the back face of a
## card that flips, the result screen's "What happened" cards: the same
## fills, padding and edge colours as the row kinds, so nothing moves and the
## contrast is the same, but a heavier edge and only ROW_BACK_CORNERS cut,
## larger: a different shape, not a different colour), &"note" (accent
## edge), &"inset" (a dark socket),
## &"chip" (tags), &"keycap", &"tooltip", &"clear".
static func panel_box(kind: StringName = &"panel") -> ChamferStyleBox:
	var hc: bool = high_contrast()
	var subtle_width: int = BORDER_CONTROL if hc else BORDER_SUBTLE
	var subtle: Color = color(&"line.control") if hc else color(&"line.subtle")
	# Rows and insets hold controls or a page: their edge is a control edge
	# (line.control, >= 3:1). Only decorative frames (panel, rail) are subtle.
	var control_edge: Color = color(&"line.control")
	match kind:
		&"rail":
			return box(color(&"surface.panel"), subtle, subtle_width, CUT_L, float(SPACE_4), float(SPACE_4), ChamferStyleBox.CORNERS_DIAGONAL)
		&"rail_compact":
			return box(color(&"surface.panel"), subtle, subtle_width, CUT_M, COMPACT_RAIL_PAD, COMPACT_RAIL_PAD_Y, ChamferStyleBox.CORNERS_DIAGONAL)
		&"row":
			return box(color(&"surface.panel"), control_edge, subtle_width, CUT_M, float(SPACE_4), 10.0)
		&"row_active":
			return box(color(&"surface.raised"), color(&"focus.ring"), BORDER_FOCUS_HIGH_CONTRAST if hc else BORDER_FOCUS, CUT_M, float(SPACE_4), 10.0)
		&"row_back":
			return box(color(&"surface.panel"), control_edge, BORDER_FOCUS if hc else BORDER_CONTROL, CUT_L, float(SPACE_4), 10.0, ROW_BACK_CORNERS)
		&"row_back_active":
			return box(color(&"surface.raised"), color(&"focus.ring"), BORDER_FOCUS_HIGH_CONTRAST if hc else BORDER_FOCUS, CUT_L, float(SPACE_4), 10.0, ROW_BACK_CORNERS)
		&"note":
			return box(color(&"surface.panel"), color(&"accent"), BORDER_CONTROL, CUT_M, 14.0, 10.0)
		&"inset":
			return box(color(&"surface.cell"), control_edge, subtle_width, CUT_S, float(SPACE_2), float(SPACE_2))
		&"chip":
			return box(color(&"surface.raised"), color(&"line.control"), BORDER_SUBTLE if not hc else BORDER_CONTROL, CUT_S, float(SPACE_2), float(SPACE_1))
		&"keycap":
			var cap: ChamferStyleBox = box(color(&"surface.panel") if hc else color(&"surface.hover"), color(&"text.primary"), BORDER_CONTROL if hc else BORDER_SUBTLE, 3.0, 6.0, 1.0)
			cap.bottom_edge = 2
			return cap
		&"tooltip":
			return box(color(&"surface.raised"), color(&"line.control"), BORDER_SUBTLE if not hc else BORDER_CONTROL, CUT_S, 10.0, 6.0)
		&"clear":
			return box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0.0, 0.0, 0.0)
	return box(color(&"surface.panel"), subtle, subtle_width, CUT_L, float(SPACE_6), 20.0, ChamferStyleBox.CORNERS_DIAGONAL)


# ----------------------------------------------------------------------------
# Theme
# ----------------------------------------------------------------------------

## The Theme for the current settings; rebuilt only when high contrast, the
## colour-blind mode or the font scale changed since the last call.
static func theme() -> Theme:
	var key: String = "%s|%s|%.3f" % [high_contrast(), color_blind_mode(), font_scale()]
	if _theme == null or key != _theme_key:
		_theme = build_theme()
		_theme_key = key
	return _theme


## Builds a new Theme from the current settings.
static func build_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = font(WEIGHT_REGULAR)
	t.default_font_size = type_px(&"body")
	_build_labels(t)
	_build_buttons(t)
	_build_panels(t)
	_build_tabs(t)
	_build_inputs(t)
	_build_popups(t)
	return t


static func _build_labels(t: Theme) -> void:
	t.set_color(&"font_color", &"Label", color(&"text.primary"))
	t.set_font(&"font", &"Label", font(WEIGHT_REGULAR))
	t.set_font_size(&"font_size", &"Label", type_px(&"body"))
	if high_contrast():
		t.set_constant(&"outline_size", &"Label", 4)
		t.set_color(&"font_outline_color", &"Label", Color.BLACK)
	for variation: StringName in LABEL_VARIATIONS.keys():
		var spec: Array = LABEL_VARIATIONS[variation]
		var step: StringName = spec[0]
		var token: StringName = spec[1]
		t.set_type_variation(variation, &"Label")
		t.set_font(&"font", variation, font_for(step))
		t.set_font_size(&"font_size", variation, type_px(step))
		t.set_color(&"font_color", variation, color(token))
	t.set_stylebox(&"normal", KEYCAP, panel_box(&"keycap"))
	t.set_constant(&"line_spacing", &"Label", 2)
	# Rich text: the same faces; [code] is mono.
	t.set_font(&"normal_font", &"RichTextLabel", font(WEIGHT_REGULAR))
	t.set_font(&"bold_font", &"RichTextLabel", font(WEIGHT_BOLD))
	t.set_font(&"italics_font", &"RichTextLabel", font(WEIGHT_REGULAR))
	t.set_font(&"mono_font", &"RichTextLabel", mono_font(WEIGHT_MEDIUM))
	for size_name: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"mono_font_size"]:
		t.set_font_size(size_name, &"RichTextLabel", type_px(&"body"))
	t.set_color(&"default_color", &"RichTextLabel", color(&"text.primary"))


## The button states that have a "<state>_mirrored" stylebox, which an
## OptionButton draws in a right-to-left layout (mirrored_state()). Whoever
## sets an OptionButton's state boxes sets these twins too.
const MIRRORED_BUTTON_STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]


## The name of the right-to-left twin of the button stylebox `state`.
static func mirrored_state(state: StringName) -> StringName:
	return StringName(String(state) + "_mirrored")


static func _apply_button(t: Theme, type_name: StringName, kind: StringName) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		t.set_stylebox(state, type_name, button_box(kind, state))
	var colors: Dictionary = button_font_colors(kind)
	for key: StringName in colors.keys():
		t.set_color(key, type_name, colors[key])
	t.set_font(&"font", type_name, font(WEIGHT_SEMIBOLD))
	t.set_font_size(&"font_size", type_name, type_px(&"label"))
	t.set_constant(&"h_separation", type_name, SPACE_2)


static func _build_buttons(t: Theme) -> void:
	_apply_button(t, &"Button", &"button")
	for variation: StringName in BUTTON_VARIATIONS.keys():
		t.set_type_variation(variation, &"Button")
		_apply_button(t, variation, BUTTON_VARIATIONS[variation])
	t.set_font_size(&"font_size", BUTTON_PRIMARY, type_px(&"label"))
	t.set_font(&"font", BUTTON_PRIMARY, font(WEIGHT_BOLD))
	t.set_font(&"font", BUTTON_PULSE, font(WEIGHT_BOLD))
	# The Pulse key is the HUD's one big action: heading size.
	t.set_font_size(&"font_size", BUTTON_PULSE, type_px(&"heading"))
	# The HUD's buttons are glass pills (Dark Stage Phase 2): the rail
	# buttons black glass with smaller text and 6 px vertical padding (44 px
	# tall), Pulse the one filled pill. Same padding and minimum size as the
	# chamfered boxes they replace, so no row changes size.
	t.set_font_size(&"font_size", BUTTON_RAIL, text_px(RAIL_BUTTON_PX))
	for variation: StringName in [BUTTON_PULSE_COMPACT, BUTTON_PULSE_QUIET, BUTTON_PULSE_QUIET_COMPACT]:
		t.set_type_variation(variation, BUTTON_PULSE)
	var pill_specs: Array = [
		[BUTTON_RAIL, &"glass", 12.0, 6.0],
		[BUTTON_PULSE, &"filled", 16.0, 8.0],
		[BUTTON_PULSE_COMPACT, &"filled", 16.0, 4.0],
		[BUTTON_PULSE_QUIET, &"glass", 16.0, 8.0, &"stage.fill"],
		[BUTTON_PULSE_QUIET_COMPACT, &"glass", 16.0, 4.0, &"stage.fill"],
		# The title's menu: the plain button's padding, label step (set by
		# _apply_button() above).
		# Its edge is the title's neutral grey (PILL_EDGE_STAGE).
		[BUTTON_GLASS, &"glass", 12.0, 8.0, PILL_EDGE_STAGE],
	]
	# The icon buttons: round, no margins, sized by HudIcons.
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		t.set_stylebox(state, BUTTON_ICON, icon_button_box(state))
	var icon_colors: Dictionary = pill_font_colors(&"glass")
	for key: StringName in icon_colors.keys():
		t.set_color(key, BUTTON_ICON, icon_colors[key])
	# An empty text still counts one line of the font: keep it small, so the
	# box's minimum size, not the font, sets the size.
	t.set_font_size(&"font_size", BUTTON_ICON, MIN_TEXT_PX)
	for spec: Array in pill_specs:
		var edge_token: StringName = spec[4] if spec.size() > 4 else &"line.control"
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			t.set_stylebox(state, spec[0], pill_button_box(spec[1], state, spec[2], spec[3], -1.0, edge_token))
		var pill_colors: Dictionary = pill_font_colors(spec[1])
		for key: StringName in pill_colors.keys():
			t.set_color(key, spec[0], pill_colors[key])
	# Option buttons and menu buttons look like buttons.
	for type_name: StringName in [&"OptionButton", &"MenuButton"]:
		_apply_button(t, type_name, &"button")
	# Right to left (Hebrew) an OptionButton draws its *_mirrored boxes; the
	# chamfered box is symmetric, so they are the same boxes. Without them
	# the engine's own grey box shows (no outline).
	for state: StringName in MIRRORED_BUTTON_STATES:
		t.set_stylebox(mirrored_state(state), &"OptionButton", button_box(&"button", state))
	# The dropdown arrow: a 45-degree chevron in the console's line style,
	# not the stock icon.
	t.set_icon(&"arrow", &"OptionButton", chevron_texture(color(&"text.secondary"), type_px(&"body")))
	t.set_constant(&"arrow_margin", &"OptionButton", SPACE_3)
	# Check and toggle buttons: no box, text and focus ring only.
	for type_name: StringName in [&"CheckButton", &"CheckBox"]:
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			t.set_stylebox(state, type_name, panel_box(&"clear"))
		t.set_stylebox(&"focus", type_name, focus_box(CUT_M))
		var colors: Dictionary = button_font_colors(&"button")
		for key: StringName in colors.keys():
			t.set_color(key, type_name, colors[key])
		t.set_font(&"font", type_name, font(WEIGHT_SEMIBOLD))
		t.set_font_size(&"font_size", type_name, type_px(&"label"))


## A downward chevron (two 45-degree strokes) `side` px square in `ink`:
## the dropdown arrow of option buttons. Drawn into an Image (no file).
static func chevron_texture(ink: Color, side: int) -> ImageTexture:
	var n: int = maxi(8, side)
	var image: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var stroke: int = maxi(2, roundi(float(n) / 8.0))
	var top: int = roundi(float(n) * 0.3)
	for x: int in range(1, n - 1):
		# Down from both ends to the middle: a V of 45-degree strokes.
		var y: int = top + mini(x - 1, n - 2 - x)
		for k: int in stroke:
			if y + k >= 0 and y + k < n:
				image.set_pixel(x, y + k, ink)
	return ImageTexture.create_from_image(image)


static func _build_panels(t: Theme) -> void:
	t.set_stylebox(&"panel", &"PanelContainer", panel_box(&"panel"))
	t.set_stylebox(&"panel", &"Panel", panel_box(&"panel"))
	for variation: StringName in PANEL_VARIATIONS.keys():
		t.set_type_variation(variation, &"PanelContainer")
		t.set_stylebox(&"panel", variation, panel_box(PANEL_VARIATIONS[variation]))
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = color(&"line.control") if high_contrast() else color(&"line.subtle")
	line.thickness = BORDER_CONTROL if high_contrast() else BORDER_SUBTLE
	t.set_stylebox(&"separator", &"HSeparator", line)
	t.set_constant(&"separation", &"HSeparator", SPACE_4)
	var vline: StyleBoxLine = line.duplicate() as StyleBoxLine
	vline.vertical = true
	t.set_stylebox(&"separator", &"VSeparator", vline)
	t.set_constant(&"separation", &"BoxContainer", SPACE_2)
	t.set_constant(&"separation", &"VBoxContainer", SPACE_2)
	t.set_constant(&"separation", &"HBoxContainer", SPACE_2)


static func _build_tabs(t: Theme) -> void:
	var selected: ChamferStyleBox = button_box(&"tab", &"pressed")
	var unselected: ChamferStyleBox = button_box(&"tab", &"normal")
	var hovered: ChamferStyleBox = button_box(&"tab", &"hover")
	var disabled: ChamferStyleBox = button_box(&"tab", &"disabled")
	for box_value: ChamferStyleBox in [selected, unselected, hovered, disabled]:
		box_value.content_margin_left = float(SPACE_4)
		box_value.content_margin_right = float(SPACE_4)
		box_value.content_margin_top = 10.0
		box_value.content_margin_bottom = 10.0
	var focus: ChamferStyleBox = focus_box(CUT_M, ChamferStyleBox.CORNER_TOP_LEFT | ChamferStyleBox.CORNER_TOP_RIGHT)
	var tab_panel: ChamferStyleBox = panel_box(&"panel")
	tab_panel.corners = ChamferStyleBox.CORNER_BOTTOM_RIGHT
	for type_name: StringName in [&"TabContainer", &"TabBar"]:
		t.set_stylebox(&"tab_selected", type_name, selected)
		t.set_stylebox(&"tab_unselected", type_name, unselected)
		t.set_stylebox(&"tab_hovered", type_name, hovered)
		t.set_stylebox(&"tab_disabled", type_name, disabled)
		t.set_stylebox(&"tab_focus", type_name, focus)
		t.set_color(&"font_selected_color", type_name, color(&"text.primary"))
		t.set_color(&"font_unselected_color", type_name, color(&"text.secondary"))
		t.set_color(&"font_hovered_color", type_name, color(&"text.primary"))
		t.set_color(&"font_disabled_color", type_name, color(&"text.disabled"))
		t.set_font(&"font", type_name, font(WEIGHT_SEMIBOLD))
		t.set_font_size(&"font_size", type_name, type_px(&"label"))
		t.set_constant(&"h_separation", type_name, SPACE_2)
	t.set_stylebox(&"panel", &"TabContainer", tab_panel)
	t.set_stylebox(&"tabbar_background", &"TabContainer", panel_box(&"clear"))
	t.set_constant(&"side_margin", &"TabContainer", 0)


static func _build_inputs(t: Theme) -> void:
	# Sliders: a socket track, an accent fill, a focus fill.
	var track: ChamferStyleBox = box(color(&"surface.hover"), color(&"line.control"), BORDER_SUBTLE, 2.0, 0.0, 4.0)
	var filled: ChamferStyleBox = box(color(&"accent"), color(&"accent"), 0, 2.0, 0.0, 4.0)
	var filled_focus: ChamferStyleBox = box(color(&"focus.ring"), color(&"text.primary"), BORDER_SUBTLE, 2.0, 0.0, 4.0)
	for type_name: StringName in [&"HSlider", &"VSlider"]:
		t.set_stylebox(&"slider", type_name, track)
		t.set_stylebox(&"grabber_area", type_name, filled)
		t.set_stylebox(&"grabber_area_highlight", type_name, filled_focus)
		t.set_stylebox(&"focus", type_name, focus_box(CUT_S))
	# Scroll bars: thin socket, control-coloured grabber (>= 3:1).
	var scroll: ChamferStyleBox = box(color(&"surface.cell"), Color(0, 0, 0, 0), 0, 2.0, 4.0, 4.0)
	var grab: ChamferStyleBox = box(color(&"line.control"), Color(0, 0, 0, 0), 0, 2.0, 4.0, 4.0)
	var grab_hot: ChamferStyleBox = box(color(&"accent"), Color(0, 0, 0, 0), 0, 2.0, 4.0, 4.0)
	for type_name: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", type_name, scroll)
		t.set_stylebox(&"grabber", type_name, grab)
		t.set_stylebox(&"grabber_highlight", type_name, grab_hot)
		t.set_stylebox(&"grabber_pressed", type_name, grab_hot)
	t.set_stylebox(&"focus", &"ScrollContainer", focus_box(CUT_M))
	t.set_stylebox(&"panel", &"ScrollContainer", panel_box(&"clear"))
	# Line edits.
	t.set_stylebox(&"normal", &"LineEdit", box(color(&"surface.cell"), color(&"line.control"), BORDER_CONTROL, CUT_S, 10.0, 6.0))
	t.set_stylebox(&"focus", &"LineEdit", focus_box(CUT_S))
	t.set_stylebox(&"read_only", &"LineEdit", box(color(&"surface.panel"), Color(color(&"line.control"), 0.5), BORDER_CONTROL, CUT_S, 10.0, 6.0))
	t.set_color(&"font_color", &"LineEdit", color(&"text.primary"))
	t.set_color(&"caret_color", &"LineEdit", color(&"accent"))
	t.set_color(&"font_placeholder_color", &"LineEdit", color(&"text.secondary"))
	t.set_font(&"font", &"LineEdit", mono_font(WEIGHT_MEDIUM))
	t.set_font_size(&"font_size", &"LineEdit", type_px(&"body"))
	# Progress bars: socket + signal fill.
	t.set_stylebox(&"background", &"ProgressBar", box(color(&"surface.cell"), color(&"line.control"), BORDER_SUBTLE, CUT_S, 0.0, 0.0))
	t.set_stylebox(&"fill", &"ProgressBar", box(color(&"signal"), Color(0, 0, 0, 0), 0, CUT_S, 0.0, 0.0))
	t.set_color(&"font_color", &"ProgressBar", color(&"text.primary"))
	t.set_font(&"font", &"ProgressBar", mono_font(WEIGHT_MEDIUM))


static func _build_popups(t: Theme) -> void:
	t.set_stylebox(&"panel", &"TooltipPanel", panel_box(&"tooltip"))
	t.set_color(&"font_color", &"TooltipLabel", color(&"text.primary"))
	t.set_font(&"font", &"TooltipLabel", font(WEIGHT_REGULAR))
	t.set_font_size(&"font_size", &"TooltipLabel", type_px(&"caption"))
	var menu: ChamferStyleBox = panel_box(&"tooltip")
	menu.content_margin_top = float(SPACE_1)
	menu.content_margin_bottom = float(SPACE_1)
	t.set_stylebox(&"panel", &"PopupMenu", menu)
	t.set_stylebox(&"hover", &"PopupMenu", box(color(&"surface.hover"), color(&"accent"), BORDER_SUBTLE, CUT_S, 8.0, 4.0))
	t.set_color(&"font_color", &"PopupMenu", color(&"text.primary"))
	t.set_color(&"font_hover_color", &"PopupMenu", color(&"text.primary"))
	t.set_color(&"font_disabled_color", &"PopupMenu", color(&"text.disabled"))
	t.set_font(&"font", &"PopupMenu", font(WEIGHT_REGULAR))
	t.set_font_size(&"font_size", &"PopupMenu", type_px(&"body"))
	t.set_stylebox(&"panel", &"PopupPanel", panel_box(&"tooltip"))
