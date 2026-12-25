extends RefCounted
## BoardLayout: the one plan for every size of the board screen (spec 15.34,
## 15.35, mobile audit design 2026-12-22 section E; pure, no scene tree, no
## autoload).
##
##   const BoardLayout := preload("res://src/ui/board_layout.gd")
##   var plan: Dictionary = BoardLayout.plan(view, UiStyle.form(), grid, level, font_scale, parts)
##
## It preloads only ui_style.gd: hud.gd and game_board.gd preload it (and
## alias MAX_CELL, LOST_MARK_REACH and TABLET_PULSE_MAX), so it may never
## preload them back.
##
## THE FIRST RULE (E1): what is pressed never scrolls and never leaves the
## window: Levels, the flag, Settings, the operator tiles, Hint, Tutorial,
## Restart, Notes, Rewind, To wave 1 and Pulse, in every form and at every
## font scale. Only information gives way, and only readouts scroll.
##
## INPUT. `view` the board screen in points (UiStyle.content_base_size()),
## `window_form` one of UiStyle.FORM_*, `grid` the grid's [width, height],
## `level_number`, `font_scale` (0.8-2.0) and `parts`, what the HUD measured.
## Sizes (Vector2) of what is read, by id; a part that is absent or of zero
## size gets no rect and takes no space:
##   &"level_line"  number and name on a line of their own (whole: two lines
##                  or a smaller type where one line is too long);
##   &"count_line"  wave readout, Observers readout, piece count, stars and
##                  score, wrapped to the view's inner width;
##   &"combo_line"  the needed combos by name (absent on a level with none);
##   &"help"        the box of the help sentence: two lines;
##   &"help_one"    one line of it, never lower than two in the smallest type;
##   &"gauge"       the least width the gauge's three names need and its
##                  height (absent on a level without chaos; it is as wide as
##                  the board, never narrower than this);
##   &"gauge_tall"  the same with its numbers on a row of their own, where
##                  they have no room beside its bar (absent or zero where
##                  they have it): THE HIGH GAUGE below;
##   &"pulse"       given only while the level shows Pulse (HudReveal's
##                  PulseButton: a level with a countdown). The plan reads
##                  only that it is there. Absent: NO PULSE below;
##   &"key_line"    the key line (absent on touch);
## &"pane_least" (float) is the least height of the scrolling readouts, one
## row of the count line; &"count_ends" and &"combo_ends" (Array[float]) say
## where the lines of those two end, from their tops (absent: one line each).
## The controls come in several sizes, so the HUD
## gives functions that measure them (no side effects):
##   &"controls"    Callable(scale: float, corner_words: bool, row_words: int)
##                  -> Dictionary: &"levels", &"settings", &"corners" (the
##                  language flag), &"row" (landscape: tray, Rewind, To wave
##                  1, Hint, Tutorial, Restart, Notes beside Pulse),
##                  &"row_upright" (the same without the tray), &"tray",
##                  &"tray_low" (upright: the tray, tall, and as low as
##                  Pulse), &"pulse_least" (upright: the least Pulse);
##   &"corner_text" Callable(width: float, height: float, with_combos: bool)
##                  -> Dictionary: the level's name (and under it the needed
##                  combos) for the corner row: &"level", &"combo", &"rank"
##                  (0 the name at its full size on one line, more is
##                  smaller); empty when it does not fit;
##   &"wing_info"   Callable(width: float, levels_width: float,
##                  name_height: float) -> Dictionary of the leading wing at
##                  that width: &"level_line" (beside Levels, at most
##                  `name_height` high; INF: as high as the HUD likes),
##                  &"rank", &"help_line" (float, one line), &"help_least"
##                  (float, more than HELP_LINES_LEAST lines of it where the
##                  sentence that is written needs them), &"count_line",
##                  &"combo_line", &"gauge", &"gauge_tall", &"pane_least";
##   &"wing_controls" Callable(scale: float, words: int, room: float) ->
##                  Dictionary of the trailing wing at most `room` wide:
##                  &"width" (what it needs), &"want" (what it would like),
##                  &"tray" (its natural size), &"tray_least" (float, its
##                  least height), &"row" (the round buttons, one or two
##                  lines), &"pulse" (natural), &"pulse_least" (float).
## Without &"controls" the sizes are read from `parts` themselves (one form,
## at the font scale); without the wing functions there are no wings.
##
## OUTPUT. {&"arrangement": STACKED or WINGS, &"cell", &"margin" (the
## board's free margin: margin() unless board_margins was taken), &"floor"
## (cell_floor()), &"steps" (the give-way steps taken, in order), &"rects"
## (id -> Rect2 in view points), &"row_holds" (row id -> &"tray", &"buttons"
## or &"all"), &"stacked_cell", &"wings_cell" (each arrangement's cell; 0
## when it was not tried), &"wing_parts" (wings only: id -> Rect2 of each
## wing part: levels, level_line, help, count_line, combo_line, gauge in the
## leading wing, settings, flag, tray, row, pulse in the trailing one),
## CONTROLS: &"control_scale" (the scale of what is pressed, at most the
## font scale), &"corner_words", &"row_words" (WORDS_*), and, while the
## readouts scroll (upright also, whole, where the sentence may borrow from
## them; readouts_scroll() says which), &"pane" (the Rect2 they stand in)
## with &"pane_page" (the height of what it holds; their rects run on past
## the pane), stacked
## &"pane_ends" (where its lines end) and in wings
## &"gauge_in_pane"; &"combo_first": the needed combos stand before the
## count line (in the corner row, or at the scrolling pane's top);
## &"name_height" (wings): how high the level's name was measured}. Rect ids: &"levels", &"flag", &"settings",
## &"level_line", &"count_line", &"combo_line", &"help", &"gauge",
## &"board" (the grid itself, without its margin), &"row", &"row_2",
## &"row_3" (the control parts but Pulse, counted from the bottom line; with
## Pulse a line holds one of them, so they count the lines; with no Pulse
## the tray and the buttons on one line are &"row" and &"row_2"),
## &"pulse" (none without Pulse), &"key_line", &"wing_left", &"wing_right";
## a part that is not shown has none. In wings &"rects" gives only
## &"wing_left", &"wing_right" and &"board", and &"wing_parts" places the
## parts inside them. Rects are left to right; mirrored() gives the right to
## left plan (the board's cells stay left to right, the HUD pins the grid).
##
## THE CONTROLS GIVE WAY FIRST (E1, E5). At font scale 1.0 a round button is
## ROUND (44) and stays that. At a larger scale the controls grow with the
## text while nothing else has to give way for it; otherwise they are held:
## control_scales() lists the scales tried, largest first, down to 1.0,
## where every button keeps its 44 px target and only its text grows as far
## as it fits. Before the growth the small words under the round icons go:
## they are shown where they cost nothing (the same cell, the same steps, as
## much of the readouts in sight, the
## level's name in the same type; a second line of it beside the corner
## buttons and one pixel of its type are no cost, RANK_SECOND_LINE and
## RANK_ONE_PX), in the corner row and in the control rows each for itself,
## never some of a row, with one exception: To wave 1, beside Rewind which
## names what the pair does, is the first to go without (WORDS_MAIN). Rewind
## itself keeps its word while the others have none, and goes without only
## where that saves a line of buttons and the board gets a larger cell for
## it, the readouts stand still, or the wing has no room for the line
## (WORDS_BARE; a long word for it with Notes in the row).
##
## THE RULE. Compute the cell for both arrangements. Stacked is kept when
## its cell is at least the wings cell (a tie is stacked). Else landscape
## takes the wings when the stacked plan is cramped (prefers_wings(), spec
## 15.34 as amended 2026-12-03, owner: "use the side layout when the board
## comes out clearly larger"): its cell is under the level's floor, or its
## cell is under WINGS_CELL_SHARE (0.8) of the wings cell, or it took a
## give-way step past "gaps" (WINGS_AFTER_STEPS) AND the wings cell is at
## least WINGS_STEP_GAIN (1.15) times its cell. The floor asks for no gain:
## a stacked cell under the floor takes the wings for any larger cell.
## Upright never uses wings; the sideways phone form always does. No form
## takes wings that leave the board's column narrower than WINGS_MIDDLE_MIN
## (a window far under any phone's size); it stays stacked, sideways with
## the step wings_refused. The cell is clamped to [CELL_MIN, MAX_CELL],
## with one exception (ruling F7, spec 15.35): in the sideways phone form a
## board whose rows do not fit at CELL_MIN takes the cell that fits, at
## least CELL_MIN_SIDEWAYS (22) while its rows set it (a board too wide for
## the column between the wings, 12 columns at 568x270, keeps the width's
## cell, under 22: it never runs under a wing). The plan adds the step
## cell_to_fit when the rows set the cell and cell_to_width when the width
## does (each such case is a LAYOUT_FALLBACKS line in
## test_hud_layout_smoke).
##
## STACKED, top to bottom: the corner row (Levels left; flag and Settings
## right; EDGE from the edges, EDGE_UPRIGHT upright), GAP, the level line,
## the count line, the combo line and the help sentence (LINE_GAP apart;
## THE HEADER LINES: each is centred on the view's middle, as the gauge, the
## board and the control row are, so the stacked screen has one axis, owner
## 2026-12-03; a line in the corner row is centred too, kept inside the
## row's free span; mirrored() keeps a centred rect where it is), GAP, the
## gauge, the board with its margin() on every side, ROW_GAP, the control
## rows, GAP, the key line, EDGE. The board is centred in the whole width,
## and the block gauge + board is centred in the height the header and rows
## leave (SPARE HEIGHT: the header stays pinned to the top, the rows to the
## bottom; the cell never grows past its width limit).
##
## GIVE-WAY, stacked (STACKED_STEPS, in this order, after the controls; each
## taken only while the board's cell is under its target, and only when it
## gives height): key_line (hidden), gaps (GAP and ROW_GAP become GAP_TIGHT,
## and no gap grows with the font any more), level_line_in_corners (the
## name moves into the corner row between Levels and the flag, whole, on
## two lines or in a smaller type where it has to, at most NAME_OVERHANG
## higher than the buttons on either side), combo_in_corners (the
## needed combos stand under it there when both fit), help_one_line (only
## at a font scale over 1.0: the help keeps one line and is written in its
## short forms; at 1.0 it always has two, E3. THE SENTENCE BORROWS: upright
## the readouts stand in a pane then, also where all of them show, and a
## sentence that needs its second line takes what is free under it and the
## rest from there while it is written, Hud._help_room()), board_margins
## (upright only:
## the board's free margin above and below gives way as far as the cell
## needs, down to 0; the plan's &"margin" is what is left), then, upright
## and only while the cell is under FLOOR (44, a finger's target), tray_low
## (the tiles are as low as Pulse) and tight_lines (every vertical gap
## GAP_LEAST), cell_to_floor (the cell gives way under its target),
## header_scroll (THE READOUTS SCROLL: the count and combo lines scroll in a
## pane of their own, no lower than &"pane_least", before the cell goes
## under the level's floor, at font scale 1.0 only before it goes under
## CELL_MIN; the needed combos then lead, so what the level asks for is seen
## without a finger; the help sentence, the gauge and every control stay
## outside it; A WHOLE LINE: up to CELL_GIVES pixels of a cell under FLOOR,
## never under CELL_MIN_SIDEWAYS, go first, where they show all the readouts,
## so that nothing scrolls, or end the pane where a line of them ends,
## &"pane_ends"), cell_to_least
## (upright: the cell gives way under the level's floor, down to
## CELL_LEAST) and page_scroll (even that does not fit: a window under any
## phone's size). The target differs by
## form: upright it is the width-limited cell (the header gives way before
## the board shrinks); landscape the floor (a landscape board under its
## floor, or one that took a step past gaps, is stacked only when wings
## would be no larger: THE RULE).
##
## UPRIGHT ROWS: the bottom line holds the tray and Pulse (Pulse
## PULSE_MIN_W to PULSE_MAX_W wide, TABLET_PULSE_MAX on a view wider than
## UiStyle.PORTRAIT_MAX_WIDTH), the line above it the buttons. The tiles
## are measured for the room beside Pulse (tray_room()), so they narrow,
## never under 44 px, before the tray needs a line: tray_row (UPRIGHT_STEPS;
## the tray stands above the buttons, and Pulse shares the bottom line with
## the buttons when they fit beside it, else it is alone there). Never more
## than 3 rows; Pulse stays in the bottom trailing corner.
##
## WINGS (E2): the board takes the full height (its margin above and below)
## and sits centred, in the whole width when it clears both wings, else
## between them; the wings stand EDGE (EDGE_SIDEWAYS sideways) from the
## sides and from the top, each WING_W wide at every font scale. THE SPARE
## WIDTH the board does not use, less the room of a lost particle's cross
## beside it (LOST_MARK_OUT), goes to the trailing wing first, as far as its
## tiles and words want it, then to the leading wing, up to
## WING_W_WIDE_MAX: no wing ever costs the board a pixel, and no cross lies
## on a button while there is room.
## The leading wing is information. At its head Levels with the level's name
## beside it and the help sentence (HELP_LINES_LEAST to HELP_LINES_MOST
## lines, as many as the height leaves); at its foot, level with the last
## row of what is pressed, the readouts: the count line, the needed combos,
## the gauge. Where it is taller than the wing (WINGS_STEPS) the gaps give
## way (gaps), then every gap is GAP_LEAST and the name no higher than
## Levels (tight_lines), then wing_scroll: THE READOUTS SCROLL in a pane
## between the help sentence, which has HELP_LINES_LEAST lines then, and the
## gauge; where that pane would be lower than &"pane_least" the gauge
## scrolls with them. A sentence that needs more than those lines says so
## (&"help_least") and takes the same steps; over the pane it grows by
## itself (THE HELP SENTENCE in hud.gd).
## THE HIGH GAUGE: a gauge with no room for its numbers beside its bar has
## them on a row of their own (&"gauge_tall"), but only in height that nobody
## needs: in the leading wing while nothing scrolls and the help sentence
## keeps its lines, or HELP_LINES_BESIDE_NUMBERS of them (the gaps close for
## it, down to GAP_LEAST: the step gaps); stacked in the spare height round
## the board, whose cell never changes for it.
## The trailing wing is everything that is pressed, near the thumb: Settings
## in its top trailing corner with the flag before it; from the bottom up
## Pulse across the wing, the round buttons (Hint, Tutorial, Restart, Notes,
## then Rewind and To wave 1), and the tiles in one row. It never scrolls:
## of the control scales the largest at which the words under the round
## icons fit is taken (WORDS_ALL, or WORDS_MAIN), since a word says what a
## button is and a larger icon does not; only where no scale has room for
## words, the largest that fits without, and last without Rewind's word too
## (WORDS_BARE). At scale 1.0 its rows are 44 + 48 +
## 44 + 44 + 52 with GAP_TIGHT between them, exactly the 264 points of the
## lowest phone (UiStyle.SIDEWAYS_MIN_H less two edges). Height left over
## goes to the tiles first.
##
## NO PULSE (first world design Part H, 2026-12-17): a level with no
## countdown shows no Pulse (the Observer is the pulse control), and the
## HUD then gives no &"pulse". The plan places no Pulse and keeps no room
## for it. Landscape stacked: the row is the control line, centred on the
## view's axis, as tall as the row itself (not TRAY_TILE). Upright: the
## tray and the button group share the bottom line, centred together, while
## they fit side by side (GAP apart); else tray_row (the tray on its own
## line above the buttons); each line is centred. Wings: the tiles and the
## buttons stand at the trailing wing's bottom.

const UiStyle := preload("res://src/ui/ui_style.gd")

const STACKED: StringName = &"stacked"
const WINGS: StringName = &"wings"

## Points. EDGE to EDGE_SIDEWAYS and GAP_TIGHT are the same at every font
## scale (a wider edge would only take room from larger text); the others
## are scaled with it (_px()).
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
## Between the header's text lines; GAP_LEAST after gaps.
const LINE_GAP: int = 8
## Every vertical gap after tight_lines.
const GAP_LEAST: int = 6
const ROUND: int = 44
const TRAY_TILE: int = 56
const GAUGE_H: int = 18
const PULSE_MIN_W: int = 96
const PULSE_MAX_W: int = 150
## A wing's width at every font scale (mock: ~186 at 960); THE SPARE WIDTH
## makes it wider where the board leaves room.
const WING_W: int = 186
## The leading wing never grows past this, scaled with the font (owner
## 2026-12-02: a 186 px wing cut "Level 25: Hold Equilibrium").
const WING_W_WIDE_MAX: int = 300
## Wings leave the board's column between them at least this wide.
const WINGS_MIDDLE_MIN: int = 128
## The help sentence's lines in the leading wing.
const HELP_LINES_LEAST: int = 2
const HELP_LINES_MOST: int = 4
## The lines it keeps when the gauge's numbers take a row (THE HIGH GAUGE).
const HELP_LINES_BESIDE_NUMBERS: int = 3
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
## The same while the readouts scroll (header_scroll).
const HEADER_LINES_SCROLLING: Array[StringName] = [&"level_line", &"combo_line", &"count_line", &"help"]
## Board sizes (never scaled with the font).
const CELL_MIN: float = 24.0
## The least cell of an upright board (cell_to_least): smaller than a finger
## likes, and still better than controls out of sight.
const CELL_LEAST: float = 18.0
## The sideways phone form's least cell (ruling F7): a board whose rows do
## not fit at CELL_MIN takes the cell that fits, never under this.
const CELL_MIN_SIDEWAYS: float = 22.0
## What an upright board's cell gives at most so that the readouts stand still
## or their pane shows whole lines (A WHOLE LINE): two pixels are hard to see
## on a cell, and a line that is cut looks like a mistake.
const CELL_GIVES: float = 2.0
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
## How far a lost particle's cross itself stands past the grid at most, in
## cells: the room the wings leave beside the board before they grow.
const LOST_MARK_OUT: float = 0.3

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

## The words of the round buttons (E5): none at all, Rewind a round icon too;
## none under the icons, Rewind with its word; those of Hint, Tutorial,
## Restart and Notes, which stand together, and not To wave 1's (a wing whose
## last line, Rewind's, has no room for it); all.
const WORDS_BARE: int = -1
const WORDS_NONE: int = 0
const WORDS_MAIN: int = 1
const WORDS_ALL: int = 2
## What a second line of the level's name beside the corner buttons takes from
## its &"rank" (Hud.TWO_LINES_BESIDE), and what one pixel less of its 18 px
## takes. The one costs no height there and the other is hard to see, so the
## words under Levels and Settings are worth both (E4, E5), and no more.
const RANK_SECOND_LINE: int = 8
const RANK_ONE_PX: int = 6
## How far the name's block may reach past the corner buttons, above and
## below: two lines of its type are 48 px high at font scale 1.0, their ink
## 41, a button 44. Every gap round the row is at least GAP_LEAST.
const NAME_OVERHANG: float = 2.0
## The step between two control scales (control_scales()).
const SCALE_STEP: float = 0.25

const STACKED_STEPS: Array[StringName] = [&"key_line", &"gaps", &"level_line_in_corners", &"combo_in_corners", &"help_one_line", &"board_margins", &"tray_low", &"tight_lines", &"cell_to_floor", &"header_scroll", &"cell_to_least", &"page_scroll"]
const WINGS_STEPS: Array[StringName] = [&"gaps", &"tight_lines", &"wing_scroll"]
const UPRIGHT_STEPS: Array[StringName] = [&"tray_row"]
## The steps a plan may have taken and still be easy: its controls keep the
## scale they have (THE CONTROLS GIVE WAY FIRST).
const EASY_STEPS: Array[StringName] = [&"key_line", &"tray_row"]


## The cell the board keeps before the header scrolls (upright) or the floor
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


## The scales the controls are tried at, largest first (pure): the font
## scale, then every SCALE_STEP under it, down to 1.0. One scale at 1.0 and
## under it.
static func control_scales(font_scale: float) -> Array[float]:
	var out: Array[float] = [clampf(font_scale, 0.8, 2.0)]
	while out[out.size() - 1] > 1.0:
		out.append(maxf(1.0, (ceilf(out[out.size() - 1] / SCALE_STEP - 0.001) - 1.0) * SCALE_STEP))
	return out


## The width the tiles have beside Pulse, upright (pure): the inner width
## less the tight gap and Pulse's least width.
static func tray_room(view_width: float, control_scale: float, pulse_least: float) -> float:
	return maxf(1.0, view_width - 2.0 * float(EDGE_UPRIGHT) - float(GAP_TIGHT) - maxf(_px(PULSE_MIN_W, control_scale), pulse_least))


## The same plan right to left (pure): every rect flipped about the view's
## middle. The board's place flips with the rest (stacked it is centred, so
## it stays; between two wings of different widths it moves with them), and
## what is drawn inside it stays left to right.
static func mirrored(result: Dictionary, view_width: float) -> Dictionary:
	var out: Dictionary = result.duplicate(true)
	for key: StringName in [&"rects", &"wing_parts"]:
		var rects: Dictionary = out.get(key, {}) as Dictionary
		for id: StringName in rects.keys():
			rects[id] = _flipped(rects[id], view_width)
	if out.has(&"pane"):
		out[&"pane"] = _flipped(out[&"pane"], view_width)
	return out


static func _flipped(r: Rect2, view_width: float) -> Rect2:
	return Rect2(view_width - r.position.x - r.size.x, r.position.y, r.size.x, r.size.y)


## The plan (see the header).
static func plan(view: Vector2, window_form: StringName, grid: Vector2i, level_number: int, font_scale: float, parts: Dictionary) -> Dictionary:
	var g: Vector2i = Vector2i(maxi(1, grid.x), maxi(1, grid.y))
	var floor_px: float = cell_floor(view, window_form, level_number)
	var stacked: Dictionary = {}
	var wings: Dictionary = {}
	if window_form != UiStyle.FORM_SIDEWAYS:
		stacked = _stacked(view, window_form, g, level_number, font_scale, parts)
	if window_form != UiStyle.FORM_UPRIGHT and parts.has(&"wing_info") and parts.has(&"wing_controls"):
		if view.x - 2.0 * edge_of(window_form) - 2.0 * float(WING_W) >= float(WINGS_MIDDLE_MIN):
			wings = _wings(view, window_form, g, font_scale, parts)
	if stacked.is_empty() and wings.is_empty():
		# The sideways form falls back to stacked and says so.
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


# --- helpers ---------------------------------------------------------------

## The edge round the screen for `window_form` (pure).
static func edge_of(window_form: StringName) -> float:
	if window_form == UiStyle.FORM_UPRIGHT:
		return float(EDGE_UPRIGHT)
	return float(EDGE_SIDEWAYS if window_form == UiStyle.FORM_SIDEWAYS else EDGE)


## The round buttons' side at a control scale: ROUND scaled, never under the
## 44 px target (UiStyle.SIZE_TARGET, spec 15.16).
static func round_size(control_scale: float) -> float:
	return maxf(UiStyle.SIZE_TARGET, _px(ROUND, control_scale))


## `base` scaled like UiStyle.px().
static func _px(base: int, font_scale: float) -> float:
	return float(maxi(8, roundi(float(base) * clampf(font_scale, 0.8, 2.0))))


static func _size(parts: Dictionary, id: StringName) -> Vector2:
	var value: Variant = parts.get(id, Vector2.ZERO)
	if value is Vector2:
		var v: Vector2 = value
		if v.x > 0.0 and v.y > 0.0:
			return v
	return Vector2.ZERO


static func _has(parts: Dictionary, id: StringName) -> bool:
	return _size(parts, id) != Vector2.ZERO


## NO PULSE: true when the level shows Pulse (&"pulse" given; see INPUT).
static func _has_pulse(parts: Dictionary) -> bool:
	return _has(parts, &"pulse")


## `parts` with the controls measured at `scale` and these words.
static func _with_controls(parts: Dictionary, scale: float, corner_words: bool, row_words: int, edge: float) -> Dictionary:
	var out: Dictionary = parts.duplicate()
	out[&"edge"] = edge
	if parts.get(&"controls") is Callable:
		out.merge((parts[&"controls"] as Callable).call(scale, corner_words, row_words) as Dictionary, true)
	out[&"control_scale"] = scale
	return out


## The size of Levels or Settings.
static func _corner_size(parts: Dictionary, id: StringName) -> Vector2:
	return _size(parts, id) if _has(parts, id) else Vector2.ONE * round_size(float(parts.get(&"control_scale", 1.0)))


## True where the margin is LOST_MARK_REACH cells (tall landscape, upright).
static func _proportional(view: Vector2, window_form: StringName) -> bool:
	return window_form == UiStyle.FORM_UPRIGHT or (window_form == UiStyle.FORM_LANDSCAPE and UiStyle.is_tall_landscape(view))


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


## The largest whole cell that fits `area` with the form's margin around the
## grid, at most MAX_CELL (not yet clamped up to CELL_MIN).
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

## The stacked plan: the largest controls with which nothing else gives way,
## else the smallest; then the words that cost nothing.
static func _stacked(view: Vector2, window_form: StringName, g: Vector2i, level_number: int, font_scale: float, parts: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var edge: float = float(EDGE_UPRIGHT if window_form == UiStyle.FORM_UPRIGHT else EDGE)
	var measured: bool = parts.get(&"controls") is Callable
	for scale: float in control_scales(font_scale) if measured else [clampf(font_scale, 0.8, 2.0)] as Array[float]:
		best = _stacked_with(view, window_form, g, level_number, font_scale, _with_controls(parts, scale, false, WORDS_NONE, edge))
		if best[&"easy"]:
			break
	if measured:
		if not best[&"easy"]:
			var bare: Dictionary = _stacked_with(view, window_form, g, level_number, font_scale, _with_controls(parts, float(best[&"control_scale"]), false, WORDS_BARE, edge))
			if _is_better(best, bare):
				best = bare
				best[&"row_words"] = WORDS_BARE
		for words: Array in [[true, WORDS_ALL], [true, WORDS_MAIN], [false, WORDS_ALL], [false, WORDS_MAIN], [true, int(best[&"row_words"])]]:
			var worded: Dictionary = _stacked_with(view, window_form, g, level_number, font_scale, _with_controls(parts, float(best[&"control_scale"]), words[0], words[1], edge))
			if _costs_nothing(best, worded):
				worded[&"corner_words"] = words[0]
				worded[&"row_words"] = words[1]
				return worded
	return best


## Whether the plan `other` is worth Rewind's word: a larger cell than
## `best`, or the same one with readouts that stand still where they scroll in
## `best`. (Wider gaps are not.)
static func _is_better(best: Dictionary, other: Dictionary) -> bool:
	var gain: float = float(other[&"cell"]) - float(best[&"cell"])
	return gain > 0.001 or (gain > -0.001 and readouts_scroll(best) and not readouts_scroll(other))


## Whether the readouts of `plan` scroll: its pane holds more than it shows.
## (One that shows all of them stands still until the help sentence borrows a
## line of it.)
static func readouts_scroll(plan: Dictionary) -> bool:
	return plan.has(&"pane") and float(plan[&"pane_page"]) > (plan[&"pane"] as Rect2).size.y + 0.5


## Whether the plan `other` is as good as `best`: the same cell, no step more,
## as much of the readouts in sight and the level's name in as good a type
## (_name_as_good()).
static func _costs_nothing(best: Dictionary, other: Dictionary) -> bool:
	return float(other[&"cell"]) >= float(best[&"cell"]) - 0.001 and other[&"steps"] == best[&"steps"] \
		and _readouts_shown(other) >= _readouts_shown(best) - 0.5 and _name_as_good(best, other)


## The height of the readouts that `plan` shows; INF where they stand still.
static func _readouts_shown(plan: Dictionary) -> float:
	return (plan[&"pane"] as Rect2).size.y if readouts_scroll(plan) else INF


## Whether the level's name (&"rank") in `other` reads as well as in `best`,
## a second line beside the corner buttons and one pixel of its type apart
## (RANK_SECOND_LINE, RANK_ONE_PX).
static func _name_as_good(best: Dictionary, other: Dictionary) -> bool:
	return int(other.get(&"rank", 0)) <= maxi(int(best.get(&"rank", 0)), RANK_SECOND_LINE) + RANK_ONE_PX


## One stacked plan with the controls in `parts` (GIVE-WAY in the header).
static func _stacked_with(view: Vector2, window_form: StringName, g: Vector2i, level_number: int, font_scale: float, parts: Dictionary) -> Dictionary:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var steps: Array[StringName] = []
	# What the steps change. margin: the board's free margin above and below
	# once board_margins was taken (-1: the form's margin(), on every side);
	# pane: the height of the readouts' pane (-1: none); it scrolls where that
	# is less than what it holds (readouts_scroll()).
	var opts: Dictionary = {&"key_line": _has(parts, &"key_line"), &"tight": false, &"lines_tight": false, &"level_in_corners": false,
		&"combo_in_corners": false, &"help_one": false, &"tray_low": false, &"margin": -1.0, &"pane": -1.0}
	if upright and _upright_rows(view, parts, false)[&"tray_row"]:
		steps.append(&"tray_row")
	var width_cell: float = _fit(Vector2(view.x, INF), g, view, window_form)
	var floor_px: float = cell_floor(view, window_form, level_number)
	var target: float = width_cell if upright else minf(floor_px, width_cell)
	# The cell under which the readouts scroll: at font scale 1.0 only a cell
	# under CELL_MIN is worth that.
	var least: float = minf(minf(floor_px, INF if font_scale > 1.0 else CELL_MIN), width_cell) if upright else CELL_MIN
	var cell: float = _stacked_fit(view, window_form, g, font_scale, parts, opts)
	for step: StringName in [&"key_line", &"gaps", &"level_line_in_corners", &"combo_in_corners", &"help_one_line"] as Array[StringName]:
		if cell >= target:
			break
		var trial: Dictionary = _with_step(step, opts, view, font_scale, parts)
		if trial.is_empty() or _used(view, window_form, font_scale, parts, trial) >= _used(view, window_form, font_scale, parts, opts):
			continue
		steps.append(step)
		opts = trial
		cell = _stacked_fit(view, window_form, g, font_scale, parts, opts)
	var free_h: float = -1.0
	if upright and cell < target:
		steps.append(&"board_margins")
		var bare_cell: Callable = func(o: Dictionary) -> float:
			return minf(target, floorf((view.y - _used(view, window_form, font_scale, parts, o)) / float(g.y)))
		cell = maxf(cell, bare_cell.call(opts))
		for step: StringName in [&"tray_low", &"tight_lines"] as Array[StringName]:
			if cell >= minf(target, FLOOR):
				break
			var trial: Dictionary = _with_step(step, opts, view, font_scale, parts)
			if _used(view, window_form, font_scale, parts, trial) < _used(view, window_form, font_scale, parts, opts) - 0.001:
				steps.append(step)
				opts = trial
				cell = bare_cell.call(opts)
		free_h = view.y - _used(view, window_form, font_scale, parts, opts)
	var easy: bool = cell >= target and steps.all(func(step: StringName) -> bool: return EASY_STEPS.has(step))
	var scroll: bool = false
	if cell < target:
		steps.append(&"cell_to_floor")
		if cell < least:
			# The readouts scroll in a pane of their own, as far as the
			# board's floor asks and never under one row of them.
			var room: float = view.y - _used(view, window_form, font_scale, parts, opts) - (0.0 if upright else 2.0 * margin(view, window_form, least))
			var lines: float = _pane_height(parts, opts, font_scale)
			var cut: float = minf(least * float(g.y) - room, lines - float(parts.get(&"pane_least", lines)))
			if upright and least < FLOOR:
				cut = _whole_line(cut, room, float(g.y), maxf(least - CELL_GIVES, minf(least, CELL_MIN_SIDEWAYS)), _pane_ends(parts, opts, font_scale))
			if cut >= 1.0:
				steps.append(&"header_scroll")
				opts[&"pane"] = lines - cut
				room += cut
				cell = maxf(cell, minf(least, floorf(room / float(g.y))))
				if upright:
					free_h = room
		if upright and cell < minf(floor_px, width_cell):
			steps.append(&"cell_to_least")
			least = minf(CELL_LEAST, width_cell)
		if cell < least:
			steps.append(&"page_scroll")
			cell = least
			scroll = true
	cell = minf(cell, MAX_CELL)
	if upright and opts[&"help_one"] and float(opts[&"pane"]) < 0.0:
		# THE SENTENCE BORROWS: the readouts stand in a pane that shows all of
		# them.
		var whole: float = _pane_height(parts, opts, font_scale)
		if whole > float(parts.get(&"pane_least", whole)) + 0.5:
			opts[&"pane"] = whole
	if free_h >= 0.0:
		# What is left round the final cell (the whole-pixel remainder once
		# the cell gave way; 0 when the page scrolls).
		opts[&"margin"] = clampf((free_h - float(g.y) * cell) / 2.0, 0.0, LOST_MARK_REACH * cell)
	var result: Dictionary = _stacked_rects(view, window_form, g, cell, font_scale, parts, opts, scroll)
	result[&"arrangement"] = STACKED
	result[&"cell"] = cell
	result[&"steps"] = steps
	result[&"easy"] = easy
	result[&"control_scale"] = float(parts.get(&"control_scale", 1.0))
	result[&"corner_words"] = false
	result[&"row_words"] = WORDS_NONE
	return result


## A WHOLE LINE (pure): what the readouts lose, `cut` or less: nothing where
## the board has cells of `cell` px beside all of them, else what is under the
## first of their lines (`ends`, from the pane's top) that the pane can show
## whole beside such cells. `room` is what the board has beside all of them.
static func _whole_line(cut: float, room: float, rows: float, cell: float, ends: Array[float]) -> float:
	if cut < 1.0 or ends.is_empty():
		return cut
	var lines: float = ends[ends.size() - 1]
	if room >= cell * rows - 0.001:
		return 0.0
	for end: float in ends:
		if end >= lines - cut - 0.001:
			return lines - end if room + lines - end >= cell * rows - 0.001 else cut
	return cut


## Where the lines end that the readouts' pane holds, from its top.
static func _pane_ends(parts: Dictionary, opts: Dictionary, font_scale: float) -> Array[float]:
	var ends: Array[float] = []
	var top: float = 0.0
	if not opts[&"combo_in_corners"] and _has(parts, &"combo_line"):
		ends.append_array(_line_ends(parts, &"combo_line", &"combo_ends"))
		top = _size(parts, &"combo_line").y + _line_gap(opts, font_scale)
	for end: float in _line_ends(parts, &"count_line", &"count_ends"):
		ends.append(top + end)
	return ends


static func _line_ends(parts: Dictionary, id: StringName, ends_id: StringName) -> Array[float]:
	var ends: Array[float] = []
	ends.assign(parts.get(ends_id, []) as Array)
	var high: float = _size(parts, id).y
	if ends.is_empty():
		ends.append(high)
	else:
		# The part's own height is rounded up.
		ends[ends.size() - 1] = high
	return ends


## `opts` after `step`; {} when the step has nothing to give here.
static func _with_step(step: StringName, opts: Dictionary, view: Vector2, font_scale: float, parts: Dictionary) -> Dictionary:
	var out: Dictionary = opts.duplicate()
	match step:
		&"key_line":
			out[&"key_line"] = false
		&"gaps":
			out[&"tight"] = true
		&"level_line_in_corners":
			if _corner_text(view, parts, false).is_empty():
				return {}
			out[&"level_in_corners"] = true
		&"combo_in_corners":
			if not opts[&"level_in_corners"] or not _has(parts, &"combo_line") or not _corner_text(view, parts, true).has(&"combo"):
				return {}
			out[&"combo_in_corners"] = true
		&"help_one_line":
			if font_scale <= 1.0 or not _has(parts, &"help_one"):
				return {}
			out[&"help_one"] = true
		&"tray_low":
			out[&"tray_low"] = true
		&"tight_lines":
			out[&"lines_tight"] = true
	return out


## The vertical gap between the header's parts, the gauge, the board and
## the rows (GAP, GAP_TIGHT after gaps, GAP_LEAST after tight_lines).
static func _gap_v(opts: Dictionary, font_scale: float) -> float:
	if opts[&"lines_tight"]:
		return float(GAP_LEAST)
	return float(GAP_TIGHT) if opts[&"tight"] else _px(GAP, font_scale)


## The gap above the control rows (ROW_GAP, then as _gap_v()).
static func _row_gap(opts: Dictionary, font_scale: float) -> float:
	return _gap_v(opts, font_scale) if opts[&"tight"] or opts[&"lines_tight"] else _px(ROW_GAP, font_scale)


## The gap between the header's text lines.
static func _line_gap(opts: Dictionary, font_scale: float) -> float:
	return float(GAP_LEAST) if opts[&"tight"] else _px(LINE_GAP, font_scale)


## The height the header and the rows take together: everything but the
## board and its margin.
static func _used(view: Vector2, window_form: StringName, font_scale: float, parts: Dictionary, opts: Dictionary) -> float:
	var h: Vector2 = _stack_heights(view, window_form, font_scale, parts, opts)
	return h.x + h.y


## The heights of the header (top edge to the gauge's bottom) and of the
## bottom (the rows' top to the bottom edge, ROW_GAP included).
static func _stack_heights(view: Vector2, window_form: StringName, font_scale: float, parts: Dictionary, opts: Dictionary) -> Vector2:
	var edge: float = float(parts[&"edge"])
	var gap: float = _gap_v(opts, font_scale)
	var line_gap: float = _line_gap(opts, font_scale)
	var top: float = edge + _corner_height(parts)
	var ids: Array[StringName] = _header_ids(parts, opts)
	if not ids.is_empty():
		top += gap
		for i: int in ids.size():
			top += _header_size(parts, ids[i], opts).y + (line_gap if i > 0 else 0.0)
		if float(opts[&"pane"]) >= 0.0:
			top -= _pane_height(parts, opts, font_scale) - float(opts[&"pane"])
	top += gap + _size(parts, &"gauge").y
	var bottom: float = edge + _row_gap(opts, font_scale)
	if window_form == UiStyle.FORM_UPRIGHT:
		bottom += _rows_height(_upright_rows(view, parts, opts[&"tray_low"]), gap)
	elif _has_pulse(parts):
		bottom += maxf(_size(parts, &"row").y, _px(TRAY_TILE, float(parts.get(&"control_scale", 1.0))))
	else:
		# NO PULSE: the line is the row's own height.
		bottom += _size(parts, &"row").y
	if opts[&"key_line"]:
		bottom += gap + _size(parts, &"key_line").y
	return Vector2(top, bottom)


static func _stacked_fit(view: Vector2, window_form: StringName, g: Vector2i, font_scale: float, parts: Dictionary, opts: Dictionary) -> float:
	return _fit(Vector2(view.x, view.y - _used(view, window_form, font_scale, parts, opts)), g, view, window_form)


## The height of the readouts that may scroll: the count line and, unless it
## stands in the corner row, the combo line.
static func _pane_height(parts: Dictionary, opts: Dictionary, font_scale: float) -> float:
	var total: float = _size(parts, &"count_line").y
	if not opts[&"combo_in_corners"] and _has(parts, &"combo_line"):
		total += _size(parts, &"combo_line").y + (_line_gap(opts, font_scale) if total > 0.0 else 0.0)
	return total


static func _corner_height(parts: Dictionary) -> float:
	return maxf(_corner_size(parts, &"levels").y, _corner_size(parts, &"settings").y)


## The header's text lines in order, for these options (the needed combos
## lead the pane).
static func _header_ids(parts: Dictionary, opts: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in HEADER_LINES if float(opts[&"pane"]) < 0.0 else HEADER_LINES_SCROLLING:
		if (id == &"level_line" and opts[&"level_in_corners"]) or (id == &"combo_line" and opts[&"combo_in_corners"]):
			continue
		if _has(parts, id):
			ids.append(id)
	return ids


static func _header_size(parts: Dictionary, id: StringName, opts: Dictionary) -> Vector2:
	return _size(parts, &"help_one" if id == &"help" and opts[&"help_one"] else id)


## The corner row's free span between Levels and the flag (or Settings).
static func _corner_span(view: Vector2, parts: Dictionary) -> Vector2:
	var edge: float = float(parts[&"edge"])
	var tight: float = float(GAP_TIGHT)
	var left: float = edge + _corner_size(parts, &"levels").x + tight
	var right: float = view.x - edge - _corner_size(parts, &"settings").x - tight
	if _has(parts, &"corners"):
		right -= _size(parts, &"corners").x + tight
	return Vector2(left, right)


## The level's name (and the needed combos) as they fit the corner row
## (&"corner_text"); {} when they do not. Without the function the level
## line fits as it is or not at all.
static func _corner_text(view: Vector2, parts: Dictionary, with_combos: bool) -> Dictionary:
	if not _has(parts, &"level_line"):
		return {}
	var span: Vector2 = _corner_span(view, parts)
	var width: float = span.y - span.x
	var height: float = _corner_height(parts) + 2.0 * NAME_OVERHANG
	if parts.get(&"corner_text") is Callable:
		return (parts[&"corner_text"] as Callable).call(width, height, with_combos) as Dictionary
	var size: Vector2 = _size(parts, &"level_line")
	return {&"level": size, &"rank": 0} if not with_combos and size.x <= width and size.y <= height else {}


static func _stacked_rects(view: Vector2, window_form: StringName, g: Vector2i, cell: float, font_scale: float, parts: Dictionary, opts: Dictionary, scroll: bool) -> Dictionary:
	var edge: float = float(parts[&"edge"])
	var out: Dictionary = {&"rank": 0}
	var rects: Dictionary = {}
	var gap: float = _gap_v(opts, font_scale)
	var line_gap: float = _line_gap(opts, font_scale)
	var inner: float = view.x - 2.0 * edge
	# Corners.
	var corner_h: float = _corner_height(parts)
	rects[&"levels"] = Rect2(Vector2(edge, edge), _corner_size(parts, &"levels"))
	var settings: Vector2 = _corner_size(parts, &"settings")
	rects[&"settings"] = Rect2(Vector2(view.x - edge - settings.x, edge), settings)
	if _has(parts, &"corners"):
		var flag: Vector2 = _size(parts, &"corners")
		rects[&"flag"] = Rect2(view.x - edge - settings.x - float(GAP_TIGHT) - flag.x, edge + (corner_h - minf(flag.y, corner_h)) / 2.0, flag.x, minf(flag.y, corner_h))
	if opts[&"level_in_corners"]:
		# The name, and under it the needed combos, as one block in the row's
		# middle; each centred on the view, kept inside the free span.
		var text: Dictionary = _corner_text(view, parts, opts[&"combo_in_corners"])
		var span: Vector2 = _corner_span(view, parts)
		var block: float = _size(text, &"level").y + _size(text, &"combo").y
		var y_c: float = edge + (corner_h - block) / 2.0
		for pair: Array in [[&"level", &"level_line"], [&"combo", &"combo_line"]]:
			var size: Vector2 = _size(text, pair[0])
			if size == Vector2.ZERO:
				continue
			rects[pair[1]] = Rect2(clampf((view.x - size.x) / 2.0, span.x, maxf(span.x, span.y - size.x)), y_c, size.x, size.y)
			y_c += size.y
		out[&"rank"] = int(text.get(&"rank", 0))
	# Header lines.
	var y: float = edge + corner_h
	var ids: Array[StringName] = _header_ids(parts, opts)
	if not ids.is_empty():
		y += gap
		var pane_at: float = -1.0
		var pane_h: float = float(opts[&"pane"])
		for i: int in ids.size():
			var size: Vector2 = _header_size(parts, ids[i], opts)
			var in_pane: bool = pane_h >= 0.0 and (ids[i] == &"count_line" or ids[i] == &"combo_line")
			if pane_at >= 0.0 and not in_pane and out.has(&"pane"):
				# The first line under the pane stands under what it shows.
				y = minf(y, pane_at + pane_h)
			if i > 0:
				y += line_gap
			if in_pane and pane_at < 0.0:
				pane_at = y
				out[&"pane"] = Rect2(edge, y, inner, pane_h)
				out[&"pane_page"] = _pane_height(parts, opts, font_scale)
				out[&"pane_ends"] = _pane_ends(parts, opts, font_scale)
			var w: float = minf(size.x, inner)
			rects[ids[i]] = Rect2((view.x - w) / 2.0, y, w, size.y)
			y += size.y
	y += gap
	var heights: Vector2 = _stack_heights(view, window_form, font_scale, parts, opts)
	# The block: gauge, margin, grid, margin; centred in the spare height.
	var m: float = float(opts[&"margin"]) if float(opts[&"margin"]) >= 0.0 else margin(view, window_form, cell)
	var gauge: Vector2 = _size(parts, &"gauge")
	var board_size: Vector2 = Vector2(g) * cell
	var free_top: float = y
	var free_bottom: float = view.y - heights.y
	# THE HIGH GAUGE, where the spare height holds it.
	var high: Vector2 = _size(parts, &"gauge_tall")
	if high.y > gauge.y and gauge.y > 0.0 and high.y + 2.0 * m + board_size.y <= free_bottom - free_top:
		gauge = high
	var block_h: float = gauge.y + 2.0 * m + board_size.y
	var row_gap: float = _row_gap(opts, font_scale)
	# Centred between the header's last line and the first row (the gaps
	# under the header and over the rows differ, so not between free_top and
	# free_bottom), but never into either gap.
	var centred: float = ((free_top - gap) + (free_bottom + row_gap) - block_h) / 2.0
	var block_top: float = clampf(centred, free_top, maxf(free_top, free_bottom - block_h))
	if scroll:
		block_top = free_top
	var board: Rect2 = Rect2((view.x - board_size.x) / 2.0, block_top + gauge.y + m, board_size.x, board_size.y)
	rects[&"board"] = board
	if gauge.y > 0.0:
		var gauge_w: float = minf(maxf(board.size.x, gauge.x), inner)
		rects[&"gauge"] = Rect2((view.x - gauge_w) / 2.0, block_top, gauge_w, gauge.y)
	# The bottom: pinned to the view's bottom (after the block when the page
	# scrolls).
	var bottom_top: float = maxf(free_bottom, block_top + block_h)
	var at: float = bottom_top + row_gap
	var holds: Dictionary = {}
	var key_space: float = gap + _size(parts, &"key_line").y if opts[&"key_line"] else 0.0
	if window_form == UiStyle.FORM_UPRIGHT:
		at = _place_upright_rows(view, edge, edge + key_space, at, gap, _upright_rows(view, parts, opts[&"tray_low"]), rects, holds, not _has_pulse(parts))
	elif not _has_pulse(parts):
		# NO PULSE: the row alone, centred on the view's axis.
		var bare_row: Vector2 = _size(parts, &"row")
		if bare_row != Vector2.ZERO:
			var bare_w: float = minf(bare_row.x, inner)
			rects[&"row"] = Rect2((view.x - bare_w) / 2.0, at, bare_w, bare_row.y)
			holds[&"row"] = &"all"
			at += bare_row.y
	else:
		var row: Vector2 = _size(parts, &"row")
		var scale: float = float(parts.get(&"control_scale", 1.0))
		var pulse: Vector2 = Vector2(_px(PULSE_MAX_W, scale), _px(TRAY_TILE, scale))
		var line_h: float = maxf(row.y, pulse.y)
		# ONE GAP IN THE ROW: Pulse stands ROW_PULSE_GAP from the row, the
		# gap between the row's own buttons (never the vertical GAP).
		var beside: float = float(ROW_PULSE_GAP)
		var group_w: float = minf((row.x + beside if row.x > 0.0 else 0.0) + pulse.x, inner)
		var x0: float = maxf(edge, (view.x - group_w) / 2.0)
		if row != Vector2.ZERO:
			var row_w: float = maxf(0.0, group_w - beside - pulse.x)
			rects[&"row"] = Rect2(x0, at + (line_h - row.y) / 2.0, row_w, row.y)
			holds[&"row"] = &"all"
		rects[&"pulse"] = Rect2(x0 + group_w - pulse.x, at + (line_h - pulse.y) / 2.0, pulse.x, pulse.y)
		at += line_h
	if opts[&"key_line"]:
		var key: Vector2 = _size(parts, &"key_line")
		var kw: float = minf(key.x, inner)
		rects[&"key_line"] = Rect2((view.x - kw) / 2.0, at + gap, kw, key.y)
	out[&"rects"] = rects
	out[&"row_holds"] = holds
	out[&"margin"] = m
	out[&"combo_first"] = rects.has(&"combo_line") and (opts[&"combo_in_corners"] or out.has(&"pane"))
	return out


# --- upright rows ----------------------------------------------------------

## The upright control lines, bottom first: &"lines", each an Array of
## [kind, width, height] items (kind &"tray", &"buttons" or &"pulse"), and
## &"tray_row", whether the tray needed a line of its own. `low`: the tiles
## are as low as Pulse (&"tray_low").
static func _upright_rows(view: Vector2, parts: Dictionary, low: bool) -> Dictionary:
	var avail: float = view.x - 2.0 * float(EDGE_UPRIGHT)
	var scale: float = float(parts.get(&"control_scale", 1.0))
	var tray: Vector2 = _size(parts, &"tray_low" if low and _has(parts, &"tray_low") else &"tray")
	var buttons: Vector2 = _size(parts, &"row_upright")
	var lines: Array = []
	if not _has_pulse(parts):
		# NO PULSE: the tray and the buttons on one line while they fit.
		var together: bool = tray.x <= 0.0 or buttons.x <= 0.0 or tray.x + _px(GAP, scale) + buttons.x <= avail + 0.001
		if together:
			var both: Array = []
			if tray != Vector2.ZERO:
				both.append([&"tray", minf(tray.x, avail), tray.y])
			if buttons != Vector2.ZERO:
				both.append([&"buttons", minf(buttons.x, avail), buttons.y])
			if not both.is_empty():
				lines.append(both)
		else:
			lines.append([[&"buttons", minf(buttons.x, avail), buttons.y]])
			lines.append([[&"tray", minf(tray.x, avail), tray.y]])
		return {&"lines": lines, &"tray_row": not together}
	var pulse_min: float = maxf(_px(PULSE_MIN_W, scale), _size(parts, &"pulse_least").x)
	var pulse_cap: float = TABLET_PULSE_MAX if view.x > UiStyle.PORTRAIT_MAX_WIDTH else _px(PULSE_MAX_W, scale)
	var pulse_h: float = _px(TRAY_TILE, scale)
	# Pulse stands GAP from what is beside it, GAP_TIGHT where that is all
	# the room there is.
	var fits_beside: Callable = func(w: float) -> bool: return w <= 0.0 or w + float(GAP_TIGHT) + pulse_min <= avail + 0.001
	var pulse_w: Callable = func(w: float) -> float:
		return clampf(avail - (w + _px(GAP, scale) if w > 0.0 else 0.0), pulse_min, maxf(pulse_min, pulse_cap))
	var beside_tray: bool = fits_beside.call(tray.x)
	if beside_tray:
		var first: Array = []
		if tray != Vector2.ZERO:
			first.append([&"tray", minf(tray.x, avail), tray.y])
		first.append([&"pulse", pulse_w.call(tray.x), pulse_h])
		lines.append(first)
		if buttons != Vector2.ZERO:
			lines.append([[&"buttons", minf(buttons.x, avail), buttons.y]])
	else:
		if fits_beside.call(buttons.x):
			var first: Array = []
			if buttons != Vector2.ZERO:
				first.append([&"buttons", buttons.x, buttons.y])
			first.append([&"pulse", pulse_w.call(buttons.x), pulse_h])
			lines.append(first)
		else:
			lines.append([[&"pulse", pulse_w.call(0.0), pulse_h]])
			lines.append([[&"buttons", minf(buttons.x, avail), buttons.y]])
		lines.append([[&"tray", minf(tray.x, avail), tray.y]])
	return {&"lines": lines, &"tray_row": not beside_tray}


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
	var edge: float = edge_of(window_form)
	var avail_h: float = view.y - 2.0 * edge
	var steps: Array[StringName] = []
	# The board first: the wings at their least width.
	var area: Vector2 = Vector2(view.x - 2.0 * edge - 2.0 * float(WING_W), view.y)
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
	# THE SPARE WIDTH: what the board and a lost mark beside it leave goes to
	# the trailing wing first, the rest to the leading one.
	var beside: float = maxf(m, LOST_MARK_OUT * cell + float(GAP_LEAST))
	var spare: float = maxf(0.0, floorf(area.x - board_size.x - 2.0 * beside))
	var right: Dictionary = _trailing_wing(avail_h, float(WING_W) + spare, font_scale, parts)
	var right_w: float = clampf(ceilf(float(right.get(&"want", 0.0))), float(WING_W), float(WING_W) + spare)
	var left_w: float = minf(maxf(float(WING_W), _px(WING_W_WIDE_MAX, font_scale)), float(WING_W) + spare - (right_w - float(WING_W)))
	var out: Dictionary = {&"arrangement": WINGS, &"cell": cell, &"steps": steps, &"row_holds": {}, &"margin": m,
		&"control_scale": right[&"scale"], &"row_words": right[&"words"], &"corner_words": false}
	var inner_l: float = edge + left_w
	var inner_r: float = view.x - edge - right_w
	var bx: float = (view.x - board_size.x) / 2.0
	if bx - beside < inner_l - 0.001 or bx + board_size.x + beside > inner_r + 0.001:
		bx = (inner_l + inner_r - board_size.x) / 2.0
	out[&"rects"] = {
		&"board": Rect2(bx, (view.y - board_size.y) / 2.0, board_size.x, board_size.y),
		&"wing_left": Rect2(edge, edge, left_w, avail_h),
		&"wing_right": Rect2(inner_r, edge, right_w, avail_h),
	}
	# The corner words: Settings beside the flag, Levels beside the name.
	var measure: Callable = func(corner_parts: Dictionary, name_height: float) -> Dictionary:
		return (parts[&"wing_info"] as Callable).call(left_w, _corner_size(corner_parts, &"levels").x, name_height) as Dictionary
	var corners: Dictionary = _with_controls(parts, float(right[&"scale"]), false, WORDS_NONE, edge)
	var info: Dictionary = measure.call(corners, INF)
	var worded: Dictionary = _with_controls(parts, float(right[&"scale"]), true, WORDS_NONE, edge)
	var worded_info: Dictionary = measure.call(worded, INF)
	if parts.get(&"controls") is Callable and _name_as_good(info, worded_info) and _corner_size(worded, &"settings").x + float(GAP_TIGHT) + _size(worded, &"corners").x <= right_w + 0.001:
		corners = worded
		info = worded_info
		out[&"corner_words"] = true
	var placed: Dictionary = {}
	_place_leading_wing(out, info, measure.call(corners, _corner_size(corners, &"levels").y), corners, placed)
	_place_trailing_wing(out[&"rects"][&"wing_right"], right, corners, placed)
	out[&"wing_parts"] = placed
	return out


## The trailing wing's controls: the largest control scale at which they fit
## `room` and `avail_h` with words, else the largest without, else without
## Rewind's too, else the smallest. &"scale", &"words" and what
## &"wing_controls" gave.
static func _trailing_wing(avail_h: float, room: float, font_scale: float, parts: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for kinds: Array in [[WORDS_ALL, WORDS_MAIN], [WORDS_NONE], [WORDS_BARE]]:
		for scale: float in control_scales(font_scale):
			for words: int in kinds:
				out = ((parts[&"wing_controls"] as Callable).call(scale, words, room) as Dictionary).duplicate()
				out[&"scale"] = scale
				out[&"words"] = words
				if float(out.get(&"width", 0.0)) <= room + 0.001 and _trailing_height(out, scale) <= avail_h + 0.001:
					return out
	return out


## The least height of the trailing wing's rows, GAP_TIGHT apart.
static func _trailing_height(wing: Dictionary, scale: float) -> float:
	var total: float = round_size(scale)
	for height: float in [float(wing.get(&"tray_least", 0.0)), _size(wing, &"row").y, float(wing.get(&"pulse_least", 0.0))] as Array[float]:
		if height > 0.0:
			total += float(GAP_TIGHT) + height
	return total


## The trailing wing, from the bottom up: Pulse across it, the round
## buttons, the tiles; Settings in the top corner with the flag before it.
## The height the rows leave goes to the tiles, then to Pulse, up to their
## natural heights, then to the gaps, up to GAP.
static func _place_trailing_wing(wing: Rect2, right: Dictionary, corners: Dictionary, out: Dictionary) -> void:
	var settings: Vector2 = _corner_size(corners, &"settings")
	out[&"settings"] = Rect2(Vector2(wing.end.x - settings.x, wing.position.y), settings)
	if _has(corners, &"corners"):
		var flag: Vector2 = _size(corners, &"corners")
		out[&"flag"] = Rect2(wing.end.x - settings.x - float(GAP_TIGHT) - flag.x, wing.position.y + (settings.y - minf(flag.y, settings.y)) / 2.0, flag.x, minf(flag.y, settings.y))
	var spare: float = maxf(0.0, wing.size.y - _trailing_height(right, float(right[&"scale"])))
	var tray_h: float = 0.0
	if _has(right, &"tray"):
		tray_h = minf(_size(right, &"tray").y, float(right.get(&"tray_least", 0.0)) + spare)
		spare -= tray_h - float(right.get(&"tray_least", 0.0))
	var pulse_h: float = 0.0
	if _has(right, &"pulse"):
		pulse_h = minf(_size(right, &"pulse").y, float(right.get(&"pulse_least", 0.0)) + spare)
		spare -= pulse_h - float(right.get(&"pulse_least", 0.0))
	var gap: float = minf(float(GAP), float(GAP_TIGHT) + floorf(spare / 4.0))
	var bottom: float = wing.end.y
	for row: Array in [[&"pulse", pulse_h], [&"row", _size(right, &"row").y], [&"tray", tray_h]]:
		var height: float = row[1]
		if height <= 0.0:
			continue
		out[row[0]] = Rect2(wing.position.x, bottom - height, wing.size.x, height)
		bottom -= height + gap


## The leading wing (WINGS in the header): Levels with the name beside it and
## the help sentence from the top down, the readouts at the foot. `low` is
## `info` with the name no higher than Levels (tight_lines). Writes the parts
## into `out`, and the pane and the steps into `result`.
static func _place_leading_wing(result: Dictionary, info: Dictionary, low: Dictionary, corners: Dictionary, out: Dictionary) -> void:
	var wing: Rect2 = result[&"rects"][&"wing_left"]
	var steps: Array[StringName] = result[&"steps"]
	var levels: Vector2 = _corner_size(corners, &"levels")
	var level: Vector2 = _size(info, &"level_line")
	var line: float = float(info.get(&"help_line", 0.0))
	# What the help sentence must have: its two lines, or what a long one asks.
	var least: float = maxf(float(HELP_LINES_LEAST) * line, float(info.get(&"help_least", 0.0))) - 0.001
	var count: Vector2 = _size(info, &"count_line")
	var combo: Vector2 = _size(info, &"combo_line")
	var gauge: Vector2 = _size(info, &"gauge")
	var between: float = float(GAP_LEAST) if count.y > 0.0 and combo.y > 0.0 else 0.0
	var readouts: float = count.y + between + combo.y
	# What the wing has for the help sentence's lines, everything `gap` apart.
	var help_room: Callable = func(name_h: float, gap: float) -> float:
		return wing.size.y - maxf(levels.y, name_h) - (gap if line > 0.0 else 0.0) - (gap + readouts if readouts > 0.0 else 0.0) - (gap + gauge.y if gauge.y > 0.0 else 0.0)
	var gap: float = float(GAP)
	var lines: int = _help_lines(help_room.call(level.y, gap), line)
	var closer: int = _help_lines(help_room.call(level.y, float(GAP_TIGHT)), line)
	if closer > lines or float(lines) * line < least:
		steps.append(&"gaps")
		gap = float(GAP_TIGHT)
		lines = closer
	result[&"name_height"] = INF
	if float(lines) * line < least:
		steps.append(&"tight_lines")
		gap = float(GAP_LEAST)
		level = _size(low, &"level_line")
		result[&"name_height"] = levels.y
		lines = _help_lines(help_room.call(level.y, gap), line)
	var pane_h: float = -1.0
	var gauge_scrolls: bool = false
	if float(lines) * line < least:
		steps.append(&"wing_scroll")
		lines = HELP_LINES_LEAST
		pane_h = float(help_room.call(level.y, gap)) + readouts - float(lines) * line
		if pane_h < float(info.get(&"pane_least", 0.0)) and gauge.y > 0.0:
			gauge_scrolls = true
			pane_h += gap + gauge.y
		pane_h = maxf(0.0, pane_h)
	# THE HIGH GAUGE: its room is what the help sentence can spare, then what
	# the gaps can.
	var high: Vector2 = _size(info, &"gauge_tall")
	if pane_h < 0.0 and high.y > gauge.y and gauge.y > 0.0:
		for closer_gap: float in [gap, minf(gap, float(GAP_TIGHT)), minf(gap, float(GAP_LEAST))] as Array[float]:
			var beside: int = _help_lines(float(help_room.call(level.y, closer_gap)) - (high.y - gauge.y), line)
			if beside < mini(lines, HELP_LINES_BESIDE_NUMBERS) or float(beside) * line < least:
				continue
			if closer_gap < float(GAP) and not steps.has(&"gaps"):
				steps.append(&"gaps")
			gap = closer_gap
			lines = beside
			gauge = high
			break
	# The head. Levels stands on the wing's top edge, on one line with Settings
	# in the other wing, also beside a name that is higher than it.
	var head_h: float = maxf(levels.y, level.y)
	out[&"levels"] = Rect2(wing.position, levels)
	var name_x: float = levels.x + float(GAP_TIGHT)
	if level != Vector2.ZERO:
		out[&"level_line"] = Rect2(wing.position + Vector2(name_x, (head_h - level.y) / 2.0), Vector2(maxf(1.0, wing.size.x - name_x), level.y))
	var y: float = wing.position.y + head_h
	if line > 0.0:
		y += gap
		out[&"help"] = Rect2(wing.position.x, y, wing.size.x, float(lines) * line)
		y += float(lines) * line
	# The readouts: at the foot, or in the pane under the help sentence.
	var foot: float = readouts + (gauge.y + (gap if readouts > 0.0 else 0.0) if gauge.y > 0.0 else 0.0)
	var order: Array[Array] = [[&"count_line", count], [&"combo_line", combo]]
	if pane_h >= 0.0:
		y += gap
		order.reverse()
		result[&"pane"] = Rect2(wing.position.x, y, wing.size.x, pane_h)
		result[&"pane_page"] = foot if gauge_scrolls else readouts
		result[&"gauge_in_pane"] = gauge_scrolls
		result[&"combo_first"] = combo.y > 0.0
	else:
		y = wing.end.y - foot
	var at: float = y
	for part: Array in order:
		var size: Vector2 = part[1]
		if size.y > 0.0:
			out[part[0]] = Rect2(wing.position.x, at, minf(size.x, wing.size.x), size.y)
			at += size.y + between
	if gauge.y > 0.0:
		var gauge_y: float = y + foot - gauge.y if pane_h < 0.0 or gauge_scrolls else y + pane_h + gap
		out[&"gauge"] = Rect2(wing.position.x, gauge_y, wing.size.x, gauge.y)


## How many lines of the help sentence `room` holds, at most HELP_LINES_MOST.
static func _help_lines(room: float, line: float) -> int:
	return HELP_LINES_MOST if line <= 0.0 else mini(HELP_LINES_MOST, floori((room + 0.001) / line))
