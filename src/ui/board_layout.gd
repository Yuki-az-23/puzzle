extends RefCounted
## BoardLayout: the one plan for every size of the board screen (spec 15.34
## draft, design 2026-11-30-first-run-clean-board Part B.2; pure, no scene
## tree, no autoload).
##
##   const BoardLayout := preload("res://src/ui/board_layout.gd")
##   var plan: Dictionary = BoardLayout.plan(view, UiStyle.form(), grid, level, font_scale, parts)
##
## It preloads only ui_style.gd: hud.gd and game_board.gd preload it (and
## alias MAX_CELL, LOST_MARK_REACH and TABLET_PULSE_MAX), so it may never
## preload them back.
##
## INPUT. `view` the board screen in points (UiStyle.content_base_size()),
## `window_form` one of UiStyle.FORM_*, `grid` the grid's [width, height],
## `level_number`, `font_scale` (0.8-2.0: every px constant below is scaled
## by it like UiStyle.px()), and `parts`, the measured natural sizes
## (Vector2) of the parts by id:
##   &"corners"     the language flag pill (Levels and Settings are ROUND);
##   &"level_line"  number and name;
##   &"count_line"  wave readout + pips, score, star marks with targets;
##   &"combo_line"  required combos (absent on a level with none);
##   &"help"        the help sentence at its natural height (at most 2 lines);
##   &"help_one"    the same cut to one line;
##   &"gauge"       the thin gauge (absent on a level without chaos; its
##                  height is GAUGE_H, its width the board's);
##   &"pulse"       Pulse's least size, given only while the level shows
##                  Pulse (HudReveal's PulseButton, a data row: a level with
##                  a countdown). The plan reads only that it is there:
##                  Pulse's rect is PULSE_MAX_W x TRAY_TILE stacked in
##                  landscape and sideways, from &"pulse_least" upright and
##                  &"wing_pulse" in the wings. Absent: NO PULSE below;
##   &"row"         landscape: the control row without Pulse (tray,
##                  separators, Rewind, To wave 1, Hint, Tutorial, Restart,
##                  Notes); Pulse is PULSE_MAX_W x TRAY_TILE at its end (NO
##                  PULSE: the row measured at the whole inner width);
##   &"row_alone"   the sideways form only, when the tray alone is wider
##                  than the room beside Pulse (font 2.0 on a phone held
##                  sideways): the same row at the whole inner width; the
##                  plan then puts the row on its own line and Pulse under
##                  it, at the row's end (_row_gap() between them). Other
##                  forms ignore it (_row_alone(); no landscape window was
##                  measured to need it), and so does a plan with no Pulse;
##   &"row_upright" upright: the button group (Rewind, To wave 1, Hint,
##                  Tutorial, Restart, Notes);
##   &"tray"        upright: the tray tiles in one line with their words;
##   &"tray_bare"   upright: the same without the words (icon + count);
##   &"tray_beside" upright: the tray in the room beside Pulse (inner width
##                  less TRAY_PULSE_GAP and Pulse's least width), its tiles
##                  down to TRAY_TILE_BESIDE (RESCUE tray_beside_pulse; only
##                  with Pulse);
##   &"count_line_gain_under" upright: the count line with the score's
##                  gain under the score (RESCUE gain_under);
##   &"key_line"    the key line (absent or zero on touch);
##   &"pulse_least" upright: Pulse's least size (its face, PulseFace, keeps
##                  12 px text at every font scale); Pulse is never
##                  narrower than its width nor than PULSE_MIN_W scaled
##                  (only with Pulse);
##   &"wing_left" / &"wing_right"  each wing's natural width and height in
##                  the wings arrangement (B.2).
## and one int, &"tray_types" (the number of tray tiles; 1 when absent),
## for the wing's tray lines (2 tiles a line). The HUD also measures the
## wings' parts one by one, so the plan can place them:
##   &"wing_left_items" an Array of [id, natural Vector2, tight Vector2],
##                  top to bottom (levels, level_line, count_line,
##                  combo_line, gauge, help, tray); `tight` is the size after
##                  the item's WINGS_STEPS step (WING_ITEM_STEP); the level
##                  line has one only when the HUD measured it on two
##                  lines (landscape, a title too long for the wing);
##   &"wing_row"    the right wing's button block (Hint, Tutorial, Restart,
##                  Notes, Rewind + To wave 1), wrapped to the wing's width;
##   &"wing_pulse"  Pulse, the wing's full width (read only with &"pulse").
## The right wing is planned from &"wing_row" (and Pulse) whenever either is
## given, so a level with no Pulse keeps its measured wing. Without them the
## wings are measured from &"wing_left" / &"wing_right" alone and
## &"wing_parts" is empty. A part absent from `parts` or of zero size gets
## no rect and takes no space.
##
## OUTPUT. {&"arrangement": STACKED or WINGS, &"cell", &"margin" (the
## board's free margin: margin() unless board_margins was taken),
## &"floor" (cell_floor()),
## &"steps" (the give-way steps taken, in order), &"rects" (id -> Rect2 in
## view points), &"row_holds" (row id -> &"tray", &"buttons" or &"all"),
## &"stacked_cell", &"wings_cell" (each arrangement's cell; 0 when it was not
## tried), &"wing_parts" (wings only: id -> Rect2 of each wing part, ids
## levels, level_line, count_line, combo_line, gauge, help, tray in the left
## wing, settings, flag, row, pulse in the right), &"wing_pages" (wings
## only: wing id -> the height of its content, for each wing that scrolls;
## its wing_parts run past the wing's rect down to that height)}. Rect ids: &"levels", &"flag", &"settings", &"level_line",
## &"count_line", &"combo_line", &"help", &"gauge", &"board" (the grid
## itself, without its margin), &"row", &"row_2", &"row_3" (the control
## parts but Pulse, counted from the bottom line; with Pulse a line holds
## one of them, so they count the lines; with no Pulse the tray and the
## buttons on one line are &"row" and &"row_2"), &"pulse" (none without
## Pulse), &"key_line",
## &"wing_left", &"wing_right"; a part that is not shown has none. In wings
## the wings hold every part but the board, so &"rects" gives only
## &"wing_left", &"wing_right" and &"board", and &"wing_parts" places the
## parts inside them. Rects are left to right; mirrored() gives the right to
## left plan (both rects and wing_parts; the board's cells stay left to
## right, the HUD pins the grid).
##
## THE RULE. Compute the cell for both arrangements. Stacked is kept when
## its cell is at least the wings cell (a tie is stacked). Else landscape
## takes the wings when the stacked plan is cramped (prefers_wings(), spec
## 15.34 as amended 2026-12-03, owner: "use the side layout when the board
## comes out clearly larger"): its cell is under the level's floor, or its
## cell is under WINGS_CELL_SHARE (0.8) of the wings cell, or it took a
## give-way step past "gaps" (WINGS_AFTER_STEPS) AND the wings cell is at
## least WINGS_STEP_GAIN (1.15) times its cell. A step with a smaller gain
## does not take the wings (1024x768 at font 1.5, level 11: 46 against 45
## stays stacked, with the whole cue). The floor asks for no gain: a stacked
## cell under the floor takes the wings for any larger cell (1024x768 at
## font 1.5, levels 13-17: 41 against 42). Before: stacked was kept whenever
## its cell reached the floor, so level 13 at 1024x768 had a 45 px board
## where the wings give 62. (Measured 2026-12-03 in the 25-level numbering:
## old 11 is now 45, old 13-17 now 47-49, 51 and 54.) Upright never uses wings; the
## sideways phone form always does. Landscape takes no wings plan whose
## wings leave the board's column narrower than WINGS_MIDDLE_MIN (the hint chip needs it: a large
## font scale on a small window); it stays stacked. A wing that scrolls
## (wing_scroll) is drawn in every form (the HUD's WingScroll). The cell is
## clamped to [CELL_MIN, MAX_CELL], with one exception (ruling F7, spec
## 15.35): in the sideways phone form a board whose rows do not fit at
## CELL_MIN takes the cell that fits, at least CELL_MIN_SIDEWAYS (22) while
## its rows set it (a board too wide for the column between the wings, 12
## columns at 568x270, keeps the width's cell, under 22: it never runs under
## a wing). The plan adds the step cell_to_fit when the rows set the cell
## and cell_to_width when the width does (each such case is a
## LAYOUT_FALLBACKS line in test_hud_layout_smoke; the width case awaits the
## controller's ratification of F7).
##
## STACKED, top to bottom: the corner row (Levels left; flag and Settings
## right; ROUND tall, EDGE from the edges, EDGE_UPRIGHT upright), GAP, the
## level line, the count line, the combo line and the help sentence
## (LINE_GAP apart; THE HEADER LINES: each is centred on the view's middle,
## as the gauge, the board and the control row are, so the stacked screen
## has one axis, owner 2026-12-03; a line in the corner row is centred too,
## kept inside the row's free span; mirrored() keeps a centred rect where
## it is), GAP, the gauge, the board with its margin()
## on every side, ROW_GAP, the control rows, GAP, the key line, EDGE. The
## board is centred in the whole width, and the block gauge + board is
## centred in the height the header and rows leave (SPARE HEIGHT: the
## header stays pinned to the top, the rows to the bottom; the cell never
## grows past its width limit).
##
## GIVE-WAY, stacked (STACKED_STEPS, in this order; each taken only while the
## board's cell is under its target): key_line (hidden), gaps (GAP and
## ROW_GAP become GAP_TIGHT), level_line_in_corners (the level line moves
## into the corner row between Levels and the flag, when it fits there),
## help_one_line (the help sentence keeps one line), board_margins
## (upright only: the board's free margin above and below, LOST_MARK_REACH
## cells, gives way only as far as the cell needs to reach its target, down
## to 0; the plan's &"margin" is what is left), cell_to_floor (the cell
## gives way under its target, down to its least, with no margin left but
## the whole-pixel remainder), then the RESCUE steps below (upright only),
## page_scroll (even the least does not fit
## with no margin: the page scrolls). The target and the least
## differ by form: upright the target is the width-limited cell and the
## least the level's floor (the header gives way before the board shrinks);
## landscape the target is the floor and the least CELL_MIN (a landscape
## board under its floor, or one that took a step past gaps, is stacked only
## when wings would be no larger: THE RULE).
##
## RESCUE (RESCUE_STEPS, upright only, amendment 2026-12-01; _rescue()): a
## plan that would page-scroll at its least cell takes these, in order, each
## only while the cell is still under the least and only when it saves
## height. They are kept only when together they end the scroll; otherwise
## the plan scrolls as before, with none of them, so no size that fits
## without them changes. tray_beside_pulse (the tray, its tiles down to
## TRAY_TILE_BESIDE wide, the HUD's &"tray_beside" part, goes back beside
## Pulse TRAY_PULSE_GAP from it; the rows are planned again and the row step
## tray_row leaves the plan's steps, tray_words stays), gain_under (the
## count line as the HUD measured it with the score's gain under the score,
## &"count_line_gain_under"), tight_lines (the header's line gaps and the
## vertical gaps, GAP_TIGHT and between the rows, become RESCUE_LINE_GAP, 6
## at scale 1; the horizontal gaps keep theirs), combo_in_corners (the combo
## goals move into the corner row's free span when they fit there on one
## line and the level line did not take it), gauge_thin (the gauge is
## GAUGE_SLIM_H tall and the edges above the corners and under the rows
## RESCUE_EDGE; the edges are part of the step, so it is also taken on a
## level with no gauge when the edges alone save height), cell_to_least (levels 47 and later, floor FLOOR_LATE: the
## least becomes CELL_MIN). The plan's steps tell the HUD which forms to use.
##
## UPRIGHT ROWS (UPRIGHT_STEPS, taken first, by width alone): row 1 (the
## bottom) holds the tray and Pulse (Pulse PULSE_MIN_W-PULSE_MAX_W wide,
## TABLET_PULSE_MAX on a view wider than UiStyle.PORTRAIT_MAX_WIDTH), row 2
## the buttons. When the tray does not fit beside Pulse: tray_words (the
## tray drops its words, &"tray_bare"), then tray_row (the tray takes its
## own row above the buttons; Pulse shares row 1 with the buttons when they
## fit beside it, else it is alone there). Never more than 3 rows; Pulse
## stays in the bottom trailing corner (NO PULSE below: no Pulse, no corner
## rule).
##
## WINGS: the board takes the full height (its margin above and below) and
## sits centred, in the whole width when it clears both wings, else between
## them; the wings stand EDGE (EDGE_SIDEWAYS sideways) from the sides and
## from the top. The left wing is as tall as its parts, top to bottom:
## Levels, the level line, the count line, the combo goals, the gauge (no
## words), the help sentence, the tray (2 tiles a line). The right wing is
## the view's height less two edges: Settings in its top trailing corner
## with the flag before it, the button block, and Pulse the wing's full
## width at its bottom, the block a gap above it (NO PULSE: the block at
## the bottom). When a wing is taller than the view less two edges
## (WINGS_STEPS, in this order): level_one_line (only when the HUD gave the
## level line a two-line natural size with its one-line size as the tight
## one, which it does in landscape for a title wider than the wing; a level
## line with no tight size never takes the step, so the sideways phone plans
## as before), help_one_line, tray_44 (tray tiles TRAY_TILE
## -> TRAY_TILE_TIGHT), combo_icons (the combo goals keep their icons,
## COMBO_ICONS_H), gaps (GAP -> GAP_TIGHT between the wing's parts), then
## wing_scroll (the wing is the view's height less two edges and scrolls
## inside itself: its parts run on to the height in &"wing_pages", and the
## right wing keeps Pulse at the end of its content). The HUD measures each wing as it lays it out; the plan's
## steps tell it which forms to use.
##
## NO PULSE (first world design Part H, 2026-12-17): a level with no
## countdown shows no Pulse (the Observer is the pulse control), and the
## HUD then gives no &"pulse" (nor pulse_least, tray_beside, row_alone or
## wing_pulse). The plan places no Pulse and keeps no room for it; no rule
## about Pulse's corner applies. Landscape and sideways stacked: the row is
## the control line, centred on the view's axis, as tall as the row itself
## (not TRAY_TILE); row_alone never applies. Upright: the tray and the
## button group share the bottom line, centred together, while they fit
## side by side (GAP apart); else tray_words (the bare tray), then tray_row
## (the tray on its own line above the buttons); each line is centred
## (_upright_rows_no_pulse(), _place_upright_rows()), and the RESCUE step
## tray_beside_pulse is never taken. Wings: the right wing keeps its
## measured parts (_wings() plans it from &"wing_row"): the flag and
## Settings at its top and the button block across the wing at its bottom,
## where Pulse would stand (the end of its page when it scrolls).

const UiStyle := preload("res://src/ui/ui_style.gd")

const STACKED: StringName = &"stacked"
const WINGS: StringName = &"wings"

## Points at scale 1, scaled with the font scale like UiStyle.px().
const EDGE: int = 16
const EDGE_UPRIGHT: int = 10
const EDGE_SIDEWAYS: int = 8
const GAP: int = 12
const GAP_TIGHT: int = 8
const ROW_GAP: int = 16
## Between the landscape stacked control row and Pulse: the gap between the
## row's own buttons (Hud.ROW_GAP, RewindControl's separation), so the whole
## row has one gap.
const ROW_PULSE_GAP: int = GAP_TIGHT
## Between the header's text lines (mock: 6).
const LINE_GAP: int = 6
const ROUND: int = 44
const TRAY_TILE: int = 56
const TRAY_TILE_TIGHT: int = 44
const GAUGE_H: int = 18
const PULSE_MIN_W: int = 96
const PULSE_MAX_W: int = 150
## The combo goals as icons only (wings give-way).
const COMBO_ICONS_H: int = 18
## A wing's width at scale 1 (mock: ~186 at 960); never narrower than its
## widest part (wing_width()). The HUD counts the score row at its widest
## form (ScoreDisplay.stable_width(), the gain beside the score), so the
## left wing is ~212 px at 960 on most levels (B.2's 186 was not measured).
const WING_W: int = 186
## Landscape (not the sideways phone form): the left wing grows to show the
## level title and the wave readout on one line each, up to this width at
## scale 1 (owner 2026-12-02: a 186 px wing cut "Level 25: Hold Equilibrium"
## and wrapped the wave pips). The board's column keeps WINGS_MIDDLE_MIN.
const WING_W_WIDE_MAX: int = 300
## Landscape wings leave the board's column between them at least this wide
## (scaled with the font): the hint chip and the context buttons need it.
const WINGS_MIDDLE_MIN: int = 128
## THE RULE: a landscape stacked plan whose cell is under this share of the
## wings cell gives way to the wings (owner 2026-12-03).
const WINGS_CELL_SHARE: float = 0.8
## THE RULE: the stacked give-way steps that do not count as cramped; any
## other step taken sends a landscape plan to the wings, but only with a gain
## of at least WINGS_STEP_GAIN.
const WINGS_AFTER_STEPS: Array[StringName] = [&"key_line", &"gaps"]
## THE RULE: a stacked plan that took a step past WINGS_AFTER_STEPS gives way
## to the wings only when the wings cell is at least this many times its
## cell ("clearly larger", owner 2026-12-03): a 1 px gain is not worth the
## key line and the whole cue that only the stacked form shows.
const WINGS_STEP_GAIN: float = 1.15
## The stacked header's text lines, top to bottom (THE HEADER LINES).
const HEADER_LINES: Array[StringName] = [&"level_line", &"count_line", &"combo_line", &"help"]
## The left wing item each give-way step gives its tight size.
const WING_ITEM_STEP: Dictionary = {&"level_line": &"level_one_line", &"help": &"help_one_line", &"tray": &"tray_44", &"combo_line": &"combo_icons"}
## Board sizes (never scaled with the font).
const CELL_MIN: float = 24.0
## The sideways phone form's least cell (ruling F7): a board whose rows do
## not fit at CELL_MIN takes the cell that fits, never under this.
const CELL_MIN_SIDEWAYS: float = 22.0
## The step a sideways plan takes when its rows set a cell under CELL_MIN.
const SIDEWAYS_FIT_STEP: StringName = &"cell_to_fit"
## The step a sideways plan takes when the column between the wings sets a
## cell under CELL_MIN (it may be under CELL_MIN_SIDEWAYS: ruling F7, width).
const SIDEWAYS_WIDTH_STEP: StringName = &"cell_to_width"
## The first step of a sideways plan whose wings were refused (their middle
## under WINGS_MIDDLE_MIN): it is stacked instead.
const WINGS_REFUSED_STEP: StringName = &"wings_refused"
const MAX_CELL: float = 104.0
const TABLET_PULSE_MAX: float = 220.0
## How far, in cells, a lost particle's grey cross reaches past the grid's
## edge: the board's margin in tall landscape and upright (margin()).
const LOST_MARK_REACH: float = 0.45

## Cell floors (B.4, spec 15.35): upright 44 on levels 1-46 and 28
## after them (the old levels 1-12 and 13-25, renumbered by spec 15.40 and
## its 2026-12-12 amendment, 55 levels, and by the first world's renumber
## to 64, design Part A: every threshold up by 9; the practice levels after
## 46 take the late floor too); 24 (CELL_MIN) on a small phone, a view
## narrower than SMALL_PHONE_MIN_W or shorter than SMALL_PHONE_MIN_H;
## landscape 44.
const FLOOR: float = 44.0
const FLOOR_LATE: float = 28.0
const FLOOR_LAST_EARLY: int = 46
const SMALL_PHONE_MIN_W: float = 360.0
const SMALL_PHONE_MIN_H: float = 600.0

## RESCUE (upright only, see the header): the line gaps, vertical gaps and
## top / bottom edges the tight_lines and gauge_thin steps use (scaled with
## the font, floor 6, not _px()'s 8), the slim gauge's height, the tray
## tile's least width beside Pulse (the 44 px target and a 9 px corner for
## the keycap) and the gap between the tray and Pulse there.
const RESCUE_LINE_GAP: int = 6
const RESCUE_EDGE: int = 8
const GAUGE_SLIM_H: int = 10
const TRAY_TILE_BESIDE: int = 53
const TRAY_PULSE_GAP: int = GAP_TIGHT
const STACKED_STEPS: Array[StringName] = [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line", &"board_margins", &"cell_to_floor", &"tray_beside_pulse", &"gain_under", &"tight_lines", &"combo_in_corners", &"gauge_thin", &"cell_to_least", &"page_scroll"]
## The steps between cell_to_floor and page_scroll (RESCUE in the header).
const RESCUE_STEPS: Array[StringName] = [&"tray_beside_pulse", &"gain_under", &"tight_lines", &"combo_in_corners", &"gauge_thin", &"cell_to_least"]
const WINGS_STEPS: Array[StringName] = [&"level_one_line", &"help_one_line", &"tray_44", &"combo_icons", &"gaps", &"wing_scroll"]
const UPRIGHT_STEPS: Array[StringName] = [&"tray_words", &"tray_row"]


## The cell the board keeps before the page scrolls (upright) or the floor
## landscape tries to keep (pure): 44 in landscape and sideways; upright 44
## on levels 1-FLOOR_LAST_EARLY (46), 28 after, CELL_MIN (24) on a small
## phone.
static func cell_floor(view: Vector2, window_form: StringName, level_number: int) -> float:
	if window_form != UiStyle.FORM_UPRIGHT:
		return FLOOR
	if view.x < SMALL_PHONE_MIN_W or view.y < SMALL_PHONE_MIN_H:
		return CELL_MIN
	return FLOOR if level_number <= FLOOR_LAST_EARLY else FLOOR_LATE


## The board's free margin on every side (pure): 16 in landscape,
## UiStyle.COMPACT_BOARD_MARGIN when compact, LOST_MARK_REACH cells in tall
## landscape and upright, EDGE_SIDEWAYS in the sideways phone form.
static func margin(view: Vector2, window_form: StringName, cell: float) -> float:
	if window_form == UiStyle.FORM_SIDEWAYS:
		return float(EDGE_SIDEWAYS)
	if _proportional(view, window_form):
		return LOST_MARK_REACH * cell
	return UiStyle.compact_or(view, float(EDGE), UiStyle.COMPACT_BOARD_MARGIN)


## A wing's width (pure): WING_W scaled with the font, at least `least`
## (the wing's widest part that cannot wrap).
static func wing_width(font_scale: float, least: float) -> float:
	return maxf(_px(WING_W, font_scale), ceilf(least))


## The left wing's width in landscape (pure): wing_width(), widened to
## `wanted` (the one-line level title and wave readout) but never past
## WING_W_WIDE_MAX scaled.
static func left_wing_width(font_scale: float, least: float, wanted: float) -> float:
	return maxf(wing_width(font_scale, least), minf(ceilf(wanted), _px(WING_W_WIDE_MAX, font_scale)))


## The same plan right to left (pure): every rect flipped about the view's
## middle. The board's place flips with the rest (stacked it is centred, so
## it stays; between two wings of different widths it moves with them), and
## what is drawn inside it stays left to right.
static func mirrored(result: Dictionary, view_width: float) -> Dictionary:
	var out: Dictionary = result.duplicate(true)
	for key: StringName in [&"rects", &"wing_parts"]:
		var rects: Dictionary = out.get(key, {}) as Dictionary
		for id: StringName in rects.keys():
			var r: Rect2 = rects[id]
			rects[id] = Rect2(view_width - r.position.x - r.size.x, r.position.y, r.size.x, r.size.y)
	return out


## The width between a wings plan's two wings (pure).
static func _wings_middle(wings: Dictionary) -> float:
	var rects: Dictionary = wings.get(&"rects", {}) as Dictionary
	if not rects.has(&"wing_left") or not rects.has(&"wing_right"):
		return INF
	var left: Rect2 = rects[&"wing_left"]
	var right: Rect2 = rects[&"wing_right"]
	return right.position.x - left.end.x


## The plan (see the header).
static func plan(view: Vector2, window_form: StringName, grid: Vector2i, level_number: int, font_scale: float, parts: Dictionary) -> Dictionary:
	var g: Vector2i = Vector2i(maxi(1, grid.x), maxi(1, grid.y))
	var floor_px: float = cell_floor(view, window_form, level_number)
	var stacked: Dictionary = {}
	var wings: Dictionary = {}
	if window_form != UiStyle.FORM_SIDEWAYS:
		stacked = _stacked(view, window_form, g, level_number, font_scale, parts)
	if window_form != UiStyle.FORM_UPRIGHT:
		wings = _wings(view, window_form, g, font_scale, parts)
		# No form takes wings that leave the board's column narrower than
		# WINGS_MIDDLE_MIN (a large font scale on a small window): landscape
		# stays stacked; the sideways form falls back to stacked and says so
		# with the step WINGS_REFUSED_STEP.
		if _wings_middle(wings) < _px(WINGS_MIDDLE_MIN, font_scale):
			wings = {}
			if window_form == UiStyle.FORM_SIDEWAYS:
				stacked = _stacked(view, window_form, g, level_number, font_scale, parts)
				var taken: Array[StringName] = [WINGS_REFUSED_STEP]
				taken.append_array(stacked[&"steps"] as Array[StringName])
				stacked[&"steps"] = taken
	var chosen: Dictionary = wings
	if not stacked.is_empty():
		if wings.is_empty() or not prefers_wings(float(stacked[&"cell"]), float(wings[&"cell"]), floor_px, stacked[&"steps"] as Array):
			chosen = stacked
	chosen[&"floor"] = floor_px
	chosen[&"stacked_cell"] = float(stacked.get(&"cell", 0.0))
	chosen[&"wings_cell"] = float(wings.get(&"cell", 0.0))
	return chosen


## THE RULE (pure): whether a landscape plan takes the wings, given the
## stacked plan's cell and steps, the wings plan's cell and the level's
## floor. Never when the wings cell is no larger (a tie is stacked); else
## when the stacked cell is under the floor, or under WINGS_CELL_SHARE of
## the wings cell, or when the stacked plan took a step that is not in
## WINGS_AFTER_STEPS and the wings cell is at least WINGS_STEP_GAIN times
## the stacked cell.
static func prefers_wings(stacked_cell: float, wings_cell: float, floor_px: float, stacked_steps: Array) -> bool:
	if stacked_cell >= wings_cell:
		return false
	if stacked_cell < floor_px or stacked_cell < WINGS_CELL_SHARE * wings_cell:
		return true
	if wings_cell < WINGS_STEP_GAIN * stacked_cell:
		return false
	for step: Variant in stacked_steps:
		if not WINGS_AFTER_STEPS.has(StringName(step)):
			return true
	return false


## The width a wings plan leaves unused between its wings (pure): the column
## between the wings less the board with its margin on both sides. A wing
## may grow by this much and the board keeps its cell (the HUD's WIDE LEFT
## WING). 0 for a plan that is not wings.
static func wings_spare(result: Dictionary) -> float:
	var rects: Dictionary = result.get(&"rects", {}) as Dictionary
	if result.get(&"arrangement", &"") != WINGS or not rects.has(&"board"):
		return 0.0
	var middle: float = _wings_middle(result)
	if middle == INF:
		return 0.0
	var board: Rect2 = rects[&"board"]
	return maxf(0.0, floorf(middle - board.size.x - 2.0 * float(result.get(&"margin", 0.0))))


# --- helpers ---------------------------------------------------------------

## The round corner buttons' size (Levels, Settings): ROUND scaled by the
## font scale, never under the 44 px target (UiStyle.SIZE_TARGET), which the
## buttons themselves keep at every font scale (spec 15.16).
static func round_size(font_scale: float) -> float:
	return maxf(UiStyle.SIZE_TARGET, _px(ROUND, font_scale))


## The tray tile's height in the wings' tray_44 step: TRAY_TILE_TIGHT scaled
## by the font scale, never under the 44 px target (UiStyle.SIZE_TARGET),
## as the tray's compact buttons themselves (OperatorTray).
static func tray_tile_tight(font_scale: float) -> float:
	return maxf(UiStyle.SIZE_TARGET, _px(TRAY_TILE_TIGHT, font_scale))


static func _px(base: int, font_scale: float) -> float:
	return float(maxi(8, roundi(float(base) * clampf(font_scale, 0.8, 2.0))))


static func _size(parts: Dictionary, id: StringName) -> Vector2:
	var value: Variant = parts.get(id, Vector2.ZERO)
	if value is Vector2:
		var v: Vector2 = value
		if v.x > 0.0 and v.y > 0.0:
			return v
	return Vector2.ZERO


## The gap above the stacked control row (and between a row_alone row and
## Pulse): GAP_TIGHT once the plan has tightened its gaps, else ROW_GAP.
static func _row_gap(opts: Dictionary, font_scale: float) -> float:
	if opts.get(&"lines_tight", false):
		return _px_fine(RESCUE_LINE_GAP, font_scale)
	return _px(GAP_TIGHT if opts[&"tight"] else ROW_GAP, font_scale)


## True when the stacked plan puts the control row on its own line with
## Pulse under it: the sideways form only, and only with Pulse and a
## row_alone part (NO PULSE: the row then keeps its own line anyway).
static func _row_alone(parts: Dictionary, window_form: StringName) -> bool:
	return window_form == UiStyle.FORM_SIDEWAYS and _has_pulse(parts) and _has(parts, &"row_alone")


static func _has(parts: Dictionary, id: StringName) -> bool:
	return _size(parts, id) != Vector2.ZERO


## NO PULSE: true when the level shows Pulse (&"pulse" given; see INPUT).
static func _has_pulse(parts: Dictionary) -> bool:
	return _has(parts, &"pulse")


## True where the margin is LOST_MARK_REACH cells (tall landscape, upright).
static func _proportional(view: Vector2, window_form: StringName) -> bool:
	return window_form == UiStyle.FORM_UPRIGHT or (window_form == UiStyle.FORM_LANDSCAPE and UiStyle.is_tall_landscape(view))


## The largest whole cell that fits `area` with the form's margin around the
## grid, at most MAX_CELL (not yet clamped up to CELL_MIN).
## Ruling F7: the sideways cell of a board that does not fit at CELL_MIN,
## from the cell its width alone allows and the cell its rows alone allow:
## the rows' cell, at least CELL_MIN_SIDEWAYS, but never wider than the
## column between the wings allows.
static func sideways_cell(width_cell: float, rows_cell: float) -> float:
	return minf(maxf(minf(width_cell, rows_cell), CELL_MIN_SIDEWAYS), width_cell)


## The step that names what set sideways_cell(): the width
## (SIDEWAYS_WIDTH_STEP) when it is under what the rows alone would give
## (never less than CELL_MIN_SIDEWAYS), else the rows (SIDEWAYS_FIT_STEP).
## Rows 20 and width 21 give a 21 px cell set by the width.
static func sideways_step(width_cell: float, rows_cell: float) -> StringName:
	return SIDEWAYS_WIDTH_STEP if width_cell < maxf(rows_cell, CELL_MIN_SIDEWAYS) else SIDEWAYS_FIT_STEP


static func _fit(area: Vector2, g: Vector2i, view: Vector2, window_form: StringName) -> float:
	var fit: float
	if _proportional(view, window_form):
		var extra: float = LOST_MARK_REACH * 2.0
		fit = minf(area.x / (float(g.x) + extra), area.y / (float(g.y) + extra))
	else:
		var m: float = margin(view, window_form, 0.0)
		fit = minf((area.x - 2.0 * m) / float(g.x), (area.y - 2.0 * m) / float(g.y))
	return minf(floorf(fit), MAX_CELL)


# --- stacked ---------------------------------------------------------------

## `rescue` false leaves the RESCUE steps out (tests compare the two plans).
static func _stacked(view: Vector2, window_form: StringName, g: Vector2i, level_number: int, font_scale: float, parts: Dictionary, rescue: bool = true) -> Dictionary:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var edge: float = _px(EDGE_UPRIGHT if upright else EDGE, font_scale)
	var steps: Array[StringName] = []
	# Upright rows first: they depend on the width only.
	var rows: Dictionary = _upright_rows(view, edge, font_scale, parts, steps) if upright else {}
	var width_cell: float = _fit(Vector2(view.x, INF), g, view, window_form)
	var floor_px: float = cell_floor(view, window_form, level_number)
	var target: float = width_cell if upright else minf(floor_px, width_cell)
	var least: float = minf(floor_px, width_cell) if upright else CELL_MIN
	# margin: the board's free margin above and below once board_margins
	# was taken (-1: the form's margin(), on every side). The RESCUE options
	# (tray_beside .. gauge_slim) are false until a rescue keeps them.
	var opts: Dictionary = {&"key_line": true, &"tight": false, &"level_in_corners": false, &"help_one": false, &"margin": -1.0,
		&"tray_beside": false, &"gain_under": false, &"lines_tight": false, &"combo_in_corners": false, &"gauge_slim": false}
	var cell: float = _stacked_fit(view, window_form, g, font_scale, parts, rows, opts)
	var give: Array[StringName] = [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line"]
	for step: StringName in give:
		if cell >= target:
			break
		steps.append(step)
		match step:
			&"key_line":
				opts[&"key_line"] = false
			&"gaps":
				opts[&"tight"] = true
			&"level_line_in_corners":
				opts[&"level_in_corners"] = _level_fits_corners(view, edge, font_scale, parts)
			&"help_one_line":
				opts[&"help_one"] = true
		cell = _stacked_fit(view, window_form, g, font_scale, parts, rows, opts)
	var scroll: bool = false
	var free_h: float = -1.0
	if upright and cell < target:
		# BOARD MARGINS: the free margin above and below the board gives
		# way before the cell, only as far as needed, down to 0.
		steps.append(&"board_margins")
		var h: Vector2 = _stack_heights(view, window_form, font_scale, parts, rows, opts)
		free_h = view.y - h.x - h.y
		cell = maxf(cell, minf(target, floorf(free_h / float(g.y))))
	if cell < target:
		steps.append(&"cell_to_floor")
		if upright and rescue and cell < least:
			var saved: Dictionary = _rescue(view, g, font_scale, parts, rows, opts, target, least, floor_px, width_cell)
			if not saved.is_empty():
				if (saved[&"steps"] as Array[StringName]).has(&"tray_beside_pulse"):
					# The tray is back beside Pulse: its own row is undone
					# (tray_words stays true, the tiles are bare).
					steps.erase(&"tray_row")
				steps.append_array(saved[&"steps"] as Array[StringName])
				rows = saved[&"rows"]
				opts = saved[&"opts"]
				cell = float(saved[&"cell"])
				free_h = float(saved[&"free_h"])
				least = float(saved[&"least"])
		if cell < least:
			steps.append(&"page_scroll")
			cell = least
			scroll = true
	cell = clampf(cell, CELL_MIN, MAX_CELL)
	if free_h >= 0.0:
		# What is left round the final cell (the whole-pixel remainder once
		# the cell gave way; 0 when the page scrolls).
		opts[&"margin"] = clampf((free_h - float(g.y) * cell) / 2.0, 0.0, LOST_MARK_REACH * cell)
	var result: Dictionary = _stacked_rects(view, window_form, g, cell, font_scale, parts, rows, opts, edge, scroll)
	result[&"arrangement"] = STACKED
	result[&"cell"] = cell
	result[&"steps"] = steps
	return result


## RESCUE (see the header): the upright plan that would page-scroll at its
## least cell takes RESCUE_STEPS in order, each only while the board is
## still under its least and only when it saves height (or, cell_to_least,
## lowers the least). Returns {steps, rows, opts, cell, free_h, least} when
## the steps end the scroll, else {} (the plan scrolls as it did before,
## with none of them).
static func _rescue(view: Vector2, g: Vector2i, font_scale: float, parts: Dictionary, rows: Dictionary, opts: Dictionary, target: float, least: float, floor_px: float, width_cell: float) -> Dictionary:
	var form: StringName = UiStyle.FORM_UPRIGHT
	var edge: float = _px(EDGE_UPRIGHT, font_scale)
	var o: Dictionary = opts.duplicate()
	var r: Dictionary = rows
	var taken: Array[StringName] = []
	var least_now: float = least
	var used: Callable = func(trial_rows: Dictionary, trial: Dictionary) -> float:
		var h: Vector2 = _stack_heights(view, form, font_scale, parts, trial_rows, trial)
		return h.x + h.y
	var cell_for: Callable = func(trial_rows: Dictionary, trial: Dictionary) -> float:
		return minf(target, floorf((view.y - float(used.call(trial_rows, trial))) / float(g.y)))
	for step: StringName in RESCUE_STEPS:
		if float(cell_for.call(r, o)) >= least_now:
			break
		if step == &"cell_to_least":
			# Levels 47 and later only (their floor is FLOOR_LATE): the cell
			# may give way to CELL_MIN, never an early level's 44 px target.
			if floor_px == FLOOR_LATE and least_now > CELL_MIN:
				least_now = minf(CELL_MIN, width_cell)
				taken.append(step)
			continue
		if step == &"tray_beside_pulse" and not _has_pulse(parts):
			# NO PULSE: there is no Pulse to stand beside.
			continue
		var trial: Dictionary = o.duplicate()
		var trial_rows: Dictionary = r
		match step:
			&"tray_beside_pulse":
				trial[&"tray_beside"] = true
				trial_rows = _upright_rows(view, edge, font_scale, parts, [] as Array[StringName], true)
			&"gain_under":
				trial[&"gain_under"] = _has(parts, &"count_line_gain_under")
			&"tight_lines":
				trial[&"lines_tight"] = true
			&"combo_in_corners":
				trial[&"combo_in_corners"] = not o[&"level_in_corners"] and _combo_fits_corners(view, edge, font_scale, parts)
			&"gauge_thin":
				trial[&"gauge_slim"] = true
		if float(used.call(trial_rows, trial)) < float(used.call(r, o)) - 0.001:
			o = trial
			r = trial_rows
			taken.append(step)
	var h: Vector2 = _stack_heights(view, form, font_scale, parts, r, o)
	var free_h: float = view.y - h.x - h.y
	var cell: float = minf(target, floorf(free_h / float(g.y)))
	if taken.is_empty() or cell < least_now:
		return {}
	return {&"steps": taken, &"rows": r, &"opts": o, &"cell": cell, &"free_h": free_h, &"least": least_now}


## A rescue's px (RESCUE_LINE_GAP, RESCUE_EDGE): scaled like _px() but with
## a floor of 6, so 6 stays 6 at font scale 1.0.
static func _px_fine(base: int, font_scale: float) -> float:
	return float(maxi(6, roundi(float(base) * clampf(font_scale, 0.8, 2.0))))


## The vertical gap between the header's parts, the gauge, the board and
## the rows (GAP, GAP_TIGHT after gaps, RESCUE_LINE_GAP after tight_lines).
static func _gap_v(opts: Dictionary, font_scale: float) -> float:
	if opts.get(&"lines_tight", false):
		return _px_fine(RESCUE_LINE_GAP, font_scale)
	return _px(GAP_TIGHT if opts[&"tight"] else GAP, font_scale)


## The gap between the header's text lines (LINE_GAP, RESCUE_LINE_GAP after
## tight_lines).
static func _line_gap(opts: Dictionary, font_scale: float) -> float:
	return _px_fine(RESCUE_LINE_GAP, font_scale) if opts.get(&"lines_tight", false) else _px(LINE_GAP, font_scale)


## The edge above the corners and under the rows (RESCUE_EDGE after
## gauge_thin; the sides keep `edge`).
static func _edge_v(opts: Dictionary, edge: float, font_scale: float) -> float:
	return minf(edge, _px_fine(RESCUE_EDGE, font_scale)) if opts.get(&"gauge_slim", false) else edge


## The gauge's height in the plan (GAUGE_H, GAUGE_SLIM_H after gauge_thin;
## 0 without a gauge).
static func gauge_height(opts: Dictionary, font_scale: float, parts: Dictionary) -> float:
	if not _has(parts, &"gauge"):
		return 0.0
	return _px(GAUGE_SLIM_H, font_scale) if opts.get(&"gauge_slim", false) else _px(GAUGE_H, font_scale)


## True when the combo goals fit the corner row on one line (combo_in_corners).
static func _combo_fits_corners(view: Vector2, edge: float, font_scale: float, parts: Dictionary) -> bool:
	if not _has(parts, &"combo_line"):
		return false
	var span: Vector2 = _corner_span(view, edge, font_scale, parts)
	var size: Vector2 = _size(parts, &"combo_line")
	return size.x <= span.y - span.x and size.y <= round_size(font_scale)


## The heights of the header (top edge to the gauge's top) and of the
## bottom (the rows' top to the bottom edge, ROW_GAP included).
static func _stack_heights(view: Vector2, window_form: StringName, font_scale: float, parts: Dictionary, rows: Dictionary, opts: Dictionary) -> Vector2:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var edge: float = _edge_v(opts, _px(EDGE_UPRIGHT if upright else EDGE, font_scale), font_scale)
	var gap: float = _gap_v(opts, font_scale)
	var row_gap: float = _row_gap(opts, font_scale)
	var line_gap: float = _line_gap(opts, font_scale)
	var lines: Array[float] = []
	for id: StringName in _header_ids(parts, opts):
		lines.append(_header_size(parts, id, opts).y)
	var top: float = edge + round_size(font_scale)
	if not lines.is_empty():
		top += gap
		for i: int in lines.size():
			top += lines[i] + (line_gap if i > 0 else 0.0)
	top += gap
	top += gauge_height(opts, font_scale, parts)
	var bottom: float = edge + row_gap
	if upright:
		bottom += _rows_height(rows, gap)
	elif _row_alone(parts, window_form):
		bottom += _size(parts, &"row_alone").y + row_gap + _px(TRAY_TILE, font_scale)
	elif _has_pulse(parts):
		bottom += maxf(_size(parts, &"row").y, _px(TRAY_TILE, font_scale))
	else:
		# NO PULSE: the line is the row's own height.
		bottom += _size(parts, &"row").y
	if opts[&"key_line"] and _has(parts, &"key_line"):
		bottom += gap + _size(parts, &"key_line").y
	return Vector2(top, bottom)


static func _stacked_fit(view: Vector2, window_form: StringName, g: Vector2i, font_scale: float, parts: Dictionary, rows: Dictionary, opts: Dictionary) -> float:
	var h: Vector2 = _stack_heights(view, window_form, font_scale, parts, rows, opts)
	return _fit(Vector2(view.x, view.y - h.x - h.y), g, view, window_form)


## The header's text lines in order, for these options.
static func _header_ids(parts: Dictionary, opts: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	if not opts[&"level_in_corners"] and _has(parts, &"level_line"):
		ids.append(&"level_line")
	for id: StringName in [&"count_line", &"combo_line", &"help"]:
		if id == &"combo_line" and opts.get(&"combo_in_corners", false):
			continue
		if _has(parts, id):
			ids.append(id)
	return ids


static func _header_size(parts: Dictionary, id: StringName, opts: Dictionary) -> Vector2:
	if id == &"help" and opts[&"help_one"] and _has(parts, &"help_one"):
		return _size(parts, &"help_one")
	if id == &"count_line" and opts.get(&"gain_under", false) and _has(parts, &"count_line_gain_under"):
		return _size(parts, &"count_line_gain_under")
	return _size(parts, id)


## The corner row's free span between Levels and the flag (or Settings).
static func _corner_span(view: Vector2, edge: float, font_scale: float, parts: Dictionary) -> Vector2:
	var round_px: float = round_size(font_scale)
	var tight: float = _px(GAP_TIGHT, font_scale)
	var left: float = edge + round_px + tight
	var right: float = view.x - edge - round_px - tight
	if _has(parts, &"corners"):
		right -= _size(parts, &"corners").x + tight
	return Vector2(left, right)


static func _level_fits_corners(view: Vector2, edge: float, font_scale: float, parts: Dictionary) -> bool:
	if not _has(parts, &"level_line"):
		return false
	var span: Vector2 = _corner_span(view, edge, font_scale, parts)
	var size: Vector2 = _size(parts, &"level_line")
	return size.x <= span.y - span.x and size.y <= round_size(font_scale)


static func _stacked_rects(view: Vector2, window_form: StringName, g: Vector2i, cell: float, font_scale: float, parts: Dictionary, rows: Dictionary, opts: Dictionary, edge: float, scroll: bool) -> Dictionary:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var rects: Dictionary = {}
	var round_px: float = round_size(font_scale)
	var tight: float = _px(GAP_TIGHT, font_scale)
	var gap: float = _gap_v(opts, font_scale)
	var line_gap: float = _line_gap(opts, font_scale)
	var inner: float = view.x - 2.0 * edge
	# The edge above the corners and under the rows (the sides keep edge).
	var edge_v: float = _edge_v(opts, edge, font_scale)
	# Corners.
	rects[&"levels"] = Rect2(edge, edge_v, round_px, round_px)
	var settings: Rect2 = Rect2(view.x - edge - round_px, edge_v, round_px, round_px)
	rects[&"settings"] = settings
	if _has(parts, &"corners"):
		var flag: Vector2 = _size(parts, &"corners")
		rects[&"flag"] = Rect2(settings.position.x - tight - flag.x, edge_v + (round_px - minf(flag.y, round_px)) / 2.0, flag.x, minf(flag.y, round_px))
	for corner: Array in [[&"level_line", &"level_in_corners"], [&"combo_line", &"combo_in_corners"]]:
		if not opts.get(corner[1], false):
			continue
		var span: Vector2 = _corner_span(view, edge, font_scale, parts)
		var size: Vector2 = _size(parts, corner[0])
		var x: float = clampf((view.x - size.x) / 2.0, span.x, span.y - size.x)
		rects[corner[0]] = Rect2(x, edge_v + (round_px - size.y) / 2.0, size.x, size.y)
	# Header lines.
	var y: float = edge_v + round_px
	var ids: Array[StringName] = _header_ids(parts, opts)
	if not ids.is_empty():
		y += gap
		for i: int in ids.size():
			var size: Vector2 = _header_size(parts, ids[i], opts)
			if i > 0:
				y += line_gap
			var w: float = minf(size.x, inner)
			rects[ids[i]] = Rect2((view.x - w) / 2.0, y, w, size.y)
			y += size.y
	y += gap
	var heights: Vector2 = _stack_heights(view, window_form, font_scale, parts, rows, opts)
	# The block: gauge, margin, grid, margin; centred in the spare height.
	var m: float = float(opts[&"margin"]) if float(opts[&"margin"]) >= 0.0 else margin(view, window_form, cell)
	var gauge_h: float = gauge_height(opts, font_scale, parts)
	var board_size: Vector2 = Vector2(g) * cell
	var block_h: float = gauge_h + 2.0 * m + board_size.y
	var free_top: float = y
	var free_bottom: float = view.y - (heights.y)
	var row_gap: float = _row_gap(opts, font_scale)
	# Centred between the header's last line and the first row (the gaps
	# under the header and over the rows differ, so not between free_top and
	# free_bottom), but never into either gap.
	var centred: float = ((free_top - gap) + (free_bottom + row_gap) - block_h) / 2.0
	var block_top: float = clampf(centred, free_top, maxf(free_top, free_bottom - block_h))
	if scroll:
		block_top = free_top
	var board: Rect2 = Rect2((view.x - board_size.x) / 2.0, block_top + gauge_h + m, board_size.x, board_size.y)
	rects[&"board"] = board
	if gauge_h > 0.0:
		rects[&"gauge"] = Rect2(board.position.x, block_top, board.size.x, gauge_h)
	# The bottom: pinned to the view's bottom (after the block when the page
	# scrolls).
	var bottom_top: float = maxf(free_bottom, block_top + block_h)
	var at: float = bottom_top + row_gap
	var holds: Dictionary = {}
	var key_space: float = 0.0
	if opts[&"key_line"] and _has(parts, &"key_line"):
		key_space = gap + _size(parts, &"key_line").y
	if upright:
		at = _place_upright_rows(view, edge, edge_v + key_space, at, gap, rows, rects, holds, not _has_pulse(parts))
	elif not _has_pulse(parts):
		# NO PULSE: the row alone, centred on the view's axis.
		var bare_row: Vector2 = _size(parts, &"row")
		if bare_row != Vector2.ZERO:
			var bare_w: float = minf(bare_row.x, inner)
			rects[&"row"] = Rect2((view.x - bare_w) / 2.0, at, bare_w, bare_row.y)
			holds[&"row"] = &"all"
			at += bare_row.y
	elif _row_alone(parts, window_form):
		# The row on its own line, Pulse under it at the row's end.
		var alone: Vector2 = _size(parts, &"row_alone")
		var pulse_a: Vector2 = Vector2(_px(PULSE_MAX_W, font_scale), _px(TRAY_TILE, font_scale))
		var alone_w: float = minf(maxf(alone.x, pulse_a.x), inner)
		var x_a: float = maxf(edge, (view.x - alone_w) / 2.0)
		rects[&"row"] = Rect2(x_a, at, alone_w, alone.y)
		holds[&"row"] = &"all"
		at += alone.y + row_gap
		rects[&"pulse"] = Rect2(x_a + alone_w - pulse_a.x, at, pulse_a.x, pulse_a.y)
		at += pulse_a.y
	else:
		var row: Vector2 = _size(parts, &"row")
		var pulse: Vector2 = Vector2(_px(PULSE_MAX_W, font_scale), _px(TRAY_TILE, font_scale))
		var line_h: float = maxf(row.y, pulse.y)
		# ONE GAP IN THE ROW: Pulse stands ROW_PULSE_GAP from the row, the
		# gap between the row's own buttons (never the vertical GAP).
		var beside: float = _px(ROW_PULSE_GAP, font_scale)
		var group_w: float = minf((row.x + beside if row.x > 0.0 else 0.0) + pulse.x, inner)
		var x0: float = maxf(edge, (view.x - group_w) / 2.0)
		if row != Vector2.ZERO:
			var row_w: float = maxf(0.0, group_w - beside - pulse.x)
			rects[&"row"] = Rect2(x0, at + (line_h - row.y) / 2.0, row_w, row.y)
			holds[&"row"] = &"all"
		rects[&"pulse"] = Rect2(x0 + group_w - pulse.x, at + (line_h - pulse.y) / 2.0, pulse.x, pulse.y)
		at += line_h
	if opts[&"key_line"] and _has(parts, &"key_line"):
		var key: Vector2 = _size(parts, &"key_line")
		var kw: float = minf(key.x, inner)
		rects[&"key_line"] = Rect2((view.x - kw) / 2.0, at + gap, kw, key.y)
	return {&"rects": rects, &"row_holds": holds, &"margin": m}


# --- upright rows ----------------------------------------------------------

## The upright control lines, bottom first: each an Array of
## [kind, width, height] items (kind &"tray", &"buttons" or &"pulse").
## Appends the row steps it takes to `steps`.
## `beside` (the RESCUE step tray_beside_pulse): the tray is the narrow
## &"tray_beside" part and stands TRAY_PULSE_GAP from Pulse (in the fit and
## in Pulse's width alike), so it goes back beside Pulse where it fits.
static func _upright_rows(view: Vector2, edge: float, font_scale: float, parts: Dictionary, steps: Array[StringName], beside: bool = false) -> Dictionary:
	if not _has_pulse(parts):
		return _upright_rows_no_pulse(view.x - 2.0 * edge, _px(GAP, font_scale), parts, steps)
	var avail: float = view.x - 2.0 * edge
	var gap: float = _px(TRAY_PULSE_GAP if beside else GAP, font_scale)
	var pulse_min: float = maxf(_px(PULSE_MIN_W, font_scale), _size(parts, &"pulse_least").x)
	var pulse_cap: float = TABLET_PULSE_MAX if view.x > UiStyle.PORTRAIT_MAX_WIDTH else _px(PULSE_MAX_W, font_scale)
	var pulse_h: float = _px(TRAY_TILE, font_scale)
	var tray: Vector2 = _size(parts, &"tray")
	if beside:
		if not _has(parts, &"tray_beside"):
			return _upright_rows(view, edge, font_scale, parts, steps)
		tray = _size(parts, &"tray_beside")
		if tray.x + gap + pulse_min > avail + 0.001:
			return _upright_rows(view, edge, font_scale, parts, steps)
	var buttons: Vector2 = _size(parts, &"row_upright")
	var lines: Array = []
	var fits_beside: Callable = func(w: float) -> bool: return w <= 0.0 or w + gap + pulse_min <= avail + 0.001
	var pulse_w: Callable = func(w: float) -> float:
		return clampf(avail - (w + gap if w > 0.0 else 0.0), pulse_min, maxf(pulse_min, pulse_cap))
	if not fits_beside.call(tray.x):
		steps.append(&"tray_words")
		if _has(parts, &"tray_bare"):
			tray = _size(parts, &"tray_bare")
	if fits_beside.call(tray.x):
		var first: Array = []
		if tray != Vector2.ZERO:
			first.append([&"tray", minf(tray.x, avail), tray.y])
		first.append([&"pulse", pulse_w.call(tray.x), pulse_h])
		lines.append(first)
		if buttons != Vector2.ZERO:
			lines.append([[&"buttons", minf(buttons.x, avail), maxf(buttons.y, 0.0)]])
	else:
		steps.append(&"tray_row")
		if fits_beside.call(buttons.x):
			var first: Array = []
			if buttons != Vector2.ZERO:
				first.append([&"buttons", buttons.x, buttons.y])
			first.append([&"pulse", pulse_w.call(buttons.x), pulse_h])
			lines.append(first)
		else:
			lines.append([[&"pulse", pulse_w.call(0.0), pulse_h]])
			if buttons != Vector2.ZERO:
				lines.append([[&"buttons", minf(buttons.x, avail), buttons.y]])
		lines.append([[&"tray", minf(tray.x, avail), tray.y]])
	return {&"lines": lines}


## NO PULSE, upright: the tray and the button group on the bottom line, `gap`
## apart, while they fit `avail` side by side; else tray_words (the bare
## tray), then tray_row (the tray on its own line above the buttons). Same
## line format as _upright_rows(); _place_upright_rows() centres each line.
static func _upright_rows_no_pulse(avail: float, gap: float, parts: Dictionary, steps: Array[StringName]) -> Dictionary:
	var tray: Vector2 = _size(parts, &"tray")
	var buttons: Vector2 = _size(parts, &"row_upright")
	var together: Callable = func(w: float) -> bool:
		return w <= 0.0 or buttons.x <= 0.0 or w + gap + buttons.x <= avail + 0.001
	if not together.call(tray.x):
		steps.append(&"tray_words")
		if _has(parts, &"tray_bare"):
			tray = _size(parts, &"tray_bare")
	var lines: Array = []
	if together.call(tray.x):
		var first: Array = []
		if tray != Vector2.ZERO:
			first.append([&"tray", minf(tray.x, avail), tray.y])
		if buttons != Vector2.ZERO:
			first.append([&"buttons", minf(buttons.x, avail), buttons.y])
		if not first.is_empty():
			lines.append(first)
	else:
		steps.append(&"tray_row")
		lines.append([[&"buttons", minf(buttons.x, avail), buttons.y]])
		lines.append([[&"tray", minf(tray.x, avail), tray.y]])
	return {&"lines": lines}


static func _rows_height(rows: Dictionary, gap: float) -> float:
	var lines: Array = rows.get(&"lines", []) as Array
	var total: float = 0.0
	for i: int in lines.size():
		total += _line_height(lines[i]) + (gap if i > 0 else 0.0)
	return total


static func _line_height(line: Array) -> float:
	var h: float = 0.0
	for item: Array in line:
		h = maxf(h, float(item[2]))
	return h


## Places the upright lines from the bottom edge up (the rows are pinned to
## the bottom; `top` is where they may start, which only matters when the
## page scrolls); `bottom_edge` is the room kept under them (the edge and
## the key line). Each part but Pulse takes the next id of &"row", &"row_2",
## &"row_3", bottom line first (with Pulse a line holds one such part, so
## the ids count the lines). `centred` (NO PULSE): each line's parts, `gap`
## apart, are centred on the view's axis; otherwise Pulse is at the
## trailing end and the rest from the leading edge. Returns the bottom of
## the last line.
static func _place_upright_rows(view: Vector2, edge: float, bottom_edge: float, top: float, gap: float, rows: Dictionary, rects: Dictionary, holds: Dictionary, centred: bool = false) -> float:
	var lines: Array = rows.get(&"lines", []) as Array
	var total: float = _rows_height(rows, gap)
	var bottom: float = maxf(view.y - bottom_edge, top + total)
	var y: float = bottom
	var ids: Array[StringName] = [&"row", &"row_2", &"row_3"]
	var next_id: int = 0
	for i: int in lines.size():
		var line: Array = lines[i]
		var line_h: float = _line_height(line)
		y -= line_h
		var x_end: float = view.x - edge
		var x: float = edge
		if centred:
			var line_w: float = 0.0
			for item: Array in line:
				line_w += float(item[1])
			line_w += gap * float(maxi(0, line.size() - 1))
			x = maxf(edge, (view.x - line_w) / 2.0)
		for item: Array in line:
			var w: float = float(item[1])
			var h: float = float(item[2])
			if item[0] == &"pulse":
				rects[&"pulse"] = Rect2(x_end - w, y + line_h - h, w, h)
			else:
				var id: StringName = ids[mini(next_id, ids.size() - 1)]
				next_id += 1
				rects[id] = Rect2(x, y + (line_h - h) / 2.0, w, h)
				holds[id] = item[0]
				x += w + gap
		y -= gap
	return bottom


# --- wings -----------------------------------------------------------------

static func _wings(view: Vector2, window_form: StringName, g: Vector2i, font_scale: float, parts: Dictionary) -> Dictionary:
	var sideways: bool = window_form == UiStyle.FORM_SIDEWAYS
	var edge: float = _px(EDGE_SIDEWAYS if sideways else EDGE, font_scale)
	var left: Vector2 = _size(parts, &"wing_left")
	var right: Vector2 = _size(parts, &"wing_right")
	var items: Array = parts.get(&"wing_left_items", []) as Array
	# The right wing is measured (Task 14) when the HUD gave its button block
	# or Pulse. NO PULSE: a level with no Pulse still has the block, so its
	# wing is planned from it, never from &"wing_right"'s size alone.
	var measured_right: bool = _has(parts, &"wing_row") or (_has_pulse(parts) and _has(parts, &"wing_pulse"))
	var avail_h: float = view.y - 2.0 * edge
	var steps: Array[StringName] = []
	# Savings of each step (left, right) for wings given as sizes only.
	var gap_saving: float = _px(GAP, font_scale) - _px(GAP_TIGHT, font_scale)
	var left_items: int = 2  # Levels and the tray
	for id: StringName in [&"level_line", &"count_line", &"combo_line", &"gauge", &"help"]:
		if _has(parts, id):
			left_items += 1
	var tray_lines: int = ceili(float(maxi(1, int(parts.get(&"tray_types", 1)))) / 2.0)
	var savings: Dictionary = {
		&"level_one_line": Vector2.ZERO,
		&"help_one_line": Vector2(maxf(0.0, _size(parts, &"help").y - _size(parts, &"help_one").y) if _has(parts, &"help_one") else 0.0, 0.0),
		&"tray_44": Vector2(float(tray_lines) * maxf(0.0, _px(TRAY_TILE, font_scale) - tray_tile_tight(font_scale)), 0.0),
		&"combo_icons": Vector2(maxf(0.0, _size(parts, &"combo_line").y - _px(COMBO_ICONS_H, font_scale)) if _has(parts, &"combo_line") else 0.0, 0.0),
		&"gaps": Vector2(float(left_items - 1) * gap_saving, 3.0 * gap_saving),
	}
	var hl: float = left.y
	var hr: float = right.y
	if not items.is_empty():
		hl = _left_height(items, steps, font_scale)
	if measured_right:
		hr = _right_height(parts, steps, font_scale)
	var pages: Dictionary = {}
	for step: StringName in WINGS_STEPS:
		if maxf(hl, hr) <= avail_h + 0.001:
			break
		if step == &"level_one_line" and not _has_tight(items, &"level_line"):
			# Only a level line measured on two lines can give one back.
			continue
		steps.append(step)
		if step == &"wing_scroll":
			if hl > avail_h + 0.001 and left != Vector2.ZERO:
				pages[&"wing_left"] = ceilf(hl)
			if hr > avail_h + 0.001 and right != Vector2.ZERO:
				pages[&"wing_right"] = ceilf(hr)
			hl = minf(hl, avail_h)
			hr = minf(hr, avail_h)
			continue
		var s: Vector2 = savings[step]
		hl = _left_height(items, steps, font_scale) if not items.is_empty() else maxf(0.0, hl - s.x)
		hr = _right_height(parts, steps, font_scale) if measured_right else maxf(0.0, hr - s.y)
	var area: Vector2 = Vector2(view.x - 2.0 * edge - left.x - right.x, view.y)
	var fit: float = _fit(area, g, view, window_form)
	var cell: float = clampf(fit, CELL_MIN, MAX_CELL)
	if sideways and fit < CELL_MIN:
		# Ruling F7: the board does not fit at CELL_MIN; the cell that fits,
		# at least CELL_MIN_SIDEWAYS while the rows set it. A board too wide
		# for the column between the wings (12 columns at 568x270) keeps the
		# width's cell: it never runs under a wing.
		var width_cell: float = _fit(Vector2(area.x, INF), g, view, window_form)
		var rows_cell: float = _fit(Vector2(INF, area.y), g, view, window_form)
		cell = sideways_cell(width_cell, rows_cell)
		steps.append(sideways_step(width_cell, rows_cell))
	var m: float = margin(view, window_form, cell)
	var board_size: Vector2 = Vector2(g) * cell
	var inner_l: float = edge + left.x
	var inner_r: float = view.x - edge - right.x
	var bx: float = (view.x - board_size.x) / 2.0
	if bx - m < inner_l - 0.001 or bx + board_size.x + m > inner_r + 0.001:
		bx = (inner_l + inner_r - board_size.x) / 2.0
	var rects: Dictionary = {}
	rects[&"board"] = Rect2(bx, (view.y - board_size.y) / 2.0, board_size.x, board_size.y)
	if left != Vector2.ZERO:
		rects[&"wing_left"] = Rect2(edge, edge, left.x, hl)
	if right != Vector2.ZERO:
		rects[&"wing_right"] = Rect2(view.x - edge - right.x, edge, right.x, avail_h if measured_right else hr)
	var wing_parts: Dictionary = {}
	if not items.is_empty() and rects.has(&"wing_left"):
		_place_left_wing(rects[&"wing_left"], items, steps, font_scale, wing_parts)
	if measured_right and rects.has(&"wing_right"):
		_place_right_wing(rects[&"wing_right"], float(pages.get(&"wing_right", 0.0)), parts, steps, font_scale, wing_parts)
	return {&"arrangement": WINGS, &"cell": cell, &"steps": steps, &"rects": rects, &"wing_parts": wing_parts,
		&"wing_pages": pages, &"row_holds": {}, &"margin": m}


## The size a left wing item takes after `steps` (WING_ITEM_STEP: the step
## that gives it its tight size).
static func _item_size(item: Array, steps: Array[StringName]) -> Vector2:
	var id: StringName = item[0]
	var natural: Vector2 = item[1]
	var step: StringName = WING_ITEM_STEP.get(id, &"")
	if item.size() > 2 and step != &"" and steps.has(step):
		return item[2]
	return natural


## Whether the left wing item `id` was measured with a tight size.
static func _has_tight(items: Array, id: StringName) -> bool:
	for item: Array in items:
		if item[0] == id:
			return item.size() > 2
	return false


## The gap between the parts of a wing after `steps`.
static func _wing_gap(steps: Array[StringName], font_scale: float) -> float:
	return _px(GAP_TIGHT if steps.has(&"gaps") else GAP, font_scale)


## The left wing's height after `steps`: its items top to bottom, a wing gap
## apart (an item of zero size takes no place).
static func _left_height(items: Array, steps: Array[StringName], font_scale: float) -> float:
	var gap: float = _wing_gap(steps, font_scale)
	var total: float = 0.0
	var count: int = 0
	for item: Array in items:
		var size: Vector2 = _item_size(item, steps)
		if size.x <= 0.0 or size.y <= 0.0:
			continue
		total += size.y
		count += 1
	return total + gap * float(maxi(0, count - 1))


## The right wing's least height after `steps`: the corner row (ROUND), the
## button row and Pulse (NO PULSE: none), a wing gap apart.
static func _right_height(parts: Dictionary, steps: Array[StringName], font_scale: float) -> float:
	var gap: float = _wing_gap(steps, font_scale)
	var total: float = round_size(font_scale)
	if _has_pulse(parts) and _has(parts, &"wing_pulse"):
		total += gap + _size(parts, &"wing_pulse").y
	if _has(parts, &"wing_row"):
		total += gap + _size(parts, &"wing_row").y
	return total


## The left wing's parts, top to bottom from the wing's top, each at the
## wing's leading edge (left; mirrored() flips them).
static func _place_left_wing(wing: Rect2, items: Array, steps: Array[StringName], font_scale: float, out: Dictionary) -> void:
	var gap: float = _wing_gap(steps, font_scale)
	var y: float = wing.position.y
	for item: Array in items:
		var size: Vector2 = _item_size(item, steps)
		if size.x <= 0.0 or size.y <= 0.0:
			continue
		out[item[0]] = Rect2(wing.position.x, y, minf(size.x, wing.size.x), size.y)
		y += size.y + gap


## The right wing's parts: Settings in the top corner with the flag beside
## it, Pulse at the wing's bottom across the wing, the button row on top of
## Pulse. A wing that scrolls (`page` taller than the wing) keeps Pulse at
## the end of its content, `page` under the wing's top. NO PULSE: the
## button row takes Pulse's place, across the wing at its bottom (the end of
## its content).
static func _place_right_wing(wing: Rect2, page: float, parts: Dictionary, steps: Array[StringName], font_scale: float, out: Dictionary) -> void:
	var gap: float = _wing_gap(steps, font_scale)
	var round_px: float = round_size(font_scale)
	var tight: float = _px(GAP_TIGHT, font_scale)
	var settings: Rect2 = Rect2(wing.end.x - round_px, wing.position.y, round_px, round_px)
	out[&"settings"] = settings
	if _has(parts, &"corners"):
		var flag: Vector2 = _size(parts, &"corners")
		out[&"flag"] = Rect2(settings.position.x - tight - flag.x, settings.position.y + (round_px - minf(flag.y, round_px)) / 2.0, flag.x, minf(flag.y, round_px))
	var bottom: float = wing.position.y + maxf(wing.size.y, page)
	# The row stands on `floor_y`: Pulse's top a gap up, or the wing's bottom.
	var floor_y: float = bottom
	if _has_pulse(parts) and _has(parts, &"wing_pulse"):
		var pulse_size: Vector2 = _size(parts, &"wing_pulse")
		var pulse: Rect2 = Rect2(wing.position.x, bottom - pulse_size.y, wing.size.x, pulse_size.y)
		out[&"pulse"] = pulse
		floor_y = pulse.position.y - gap
	if _has(parts, &"wing_row"):
		var row: Vector2 = _size(parts, &"wing_row")
		out[&"row"] = Rect2(wing.position.x, floor_y - row.y, wing.size.x, row.y)
