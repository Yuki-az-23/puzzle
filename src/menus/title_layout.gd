extends RefCounted
## TitleLayout: the pure layout rules of the title screen in the Dark Stage
## look (entry menu plan 1.2 to 1.4, task T2; the mock
## .superpowers/mocks/2026-11-26/title.html, design B "Stage" and design A
## "Quiet"). Static functions over plain values: no scene tree, no
## autoloads, no settings (the caller passes the font scale and the form).
## title_screen.gd measures its nodes and asks these rules; it decides
## nothing about the order things give way in itself.
##
##     const TitleLayout := preload("res://src/menus/title_layout.gd")
##     for candidate: Dictionary in TitleLayout.candidates(view, upright,
##             LookLevel.title_stage(level), touch):
##         if _apply(candidate): break        # the first that fits wins
##     var band: Dictionary = TitleLayout.stage_band(view, column_rect,
##         title_baseline_y, upright, rtl, scale, candidate.small_band)
##
## ARRANGEMENTS (1.2). Three, chosen by candidates() from the stage kind
## (LookLevel.title_stage(): living, none, still) and the form:
##   SIDE   sideways with a stage: the column at the start side (left; right
##          in Hebrew), the stage band in the room beside it, the footer
##          (key hint at the start, language pill at the end) at the bottom.
##   TOP    upright with a stage: the band across the top, the column centred
##          under it, the footer (stars, language) at the bottom; the key
##          hint, when shown, in the column under the menu.
##   QUIET  no stage: a centred column whose operator legend is the row of
##          four upright pills (design A). The stage kind "none" (Light
##          graphics) is QUIET only; SIDE and TOP fall back to it when they
##          do not fit.
## Each candidate is a Dictionary:
##   arrangement  SIDE / TOP / QUIET
##   tier         the index inside that arrangement's own list (below)
##   stage        a stage band is reserved (SIDE and TOP)
##   tight        tight gaps (gaps(true, ...)) and the tight edge
##   title_step   the game name's type step: display, title or heading
##   symbol       the brand symbol is shown
##   subtitle     the subtitle is shown
##   legend       the one-line legend of four labels (SIDE, TOP)
##   pills        the QUIET row of four upright pills
##   menu_row     the menu as wide as the column sideways, and the icon
##                row's words beside their icons (one line lower), so the
##                icon row (Levels, Settings, Quit) keeps one short line
##                (QUIET only)
##   small_band   the TOP band at STAGE_SMALL_CELL (less on a phone whose
##                width gives a smaller cell)
##   key_hint     PLACE_FOOTER, PLACE_COLUMN or PLACE_NONE (a touch phone)
##   stars        PLACE_COLUMN (SIDE, under the menu) or PLACE_FOOTER (the
##                footer's start; every arrangement on a touch phone)
## When the key hint does not fit the footer's width beside the language
## pill, the screen moves it into the column (a measurement, not a rule
## here).
##
## WHAT GIVES WAY FIRST (1.4). Each step is tried only when the one before
## does not fit; a part once hidden never comes back later in the list.
##   SIDE   0 roomy  1 tight gaps, the column may widen (the band keeps
##          STAGE_MIN_WIDTH)  2 symbol and legend hidden  3 the name at the
##          title step  -> QUIET from FIT_TIGHT.
##   TOP    0 roomy  1 tight gaps  2 the band at STAGE_SMALL_CELL  3 the name
##          at the title step  4 subtitle and symbol hidden  -> QUIET from
##          FIT_TIGHT.
##   QUIET  the title screen's FIT_* tiers, same order and values:
##          FIT_NORMAL roomy, pill row, symbol; FIT_TIGHT tight gaps, wider
##          wrap; FIT_TITLE_STEP the name at the title step; FIT_NO_DECOR
##          pill row, symbol and subtitle hidden; FIT_HEADING the name at the
##          heading step; FIT_MENU_ROW the wide menu, words beside the
##          icons. After the last the page
##          may scroll upright above font scale 1.0 (spec 15.25).
##
## THE STAGE BAND (1.3), stage_band(). The band takes one of TitleStage's
## two lanes (TitleStage.lane_for_width(): the wide lane's 16 columns when
## they get WIDE_MIN_CELL px or more, else the narrow lane's 11; the
## mock's desktop and phone rows), named in the answer's `lane` and
## `columns`. Its columns are centred in the band (cell_x()), each
## column's whole glass cell inside it, an Observer on each end column and
## an Emitter one in from each end: the stream runs between the two
## Observers, and the end cells are kept whole. The lane keeps a margin
## from the window's edge: SIDE's band ends band_far_edge() before the far
## edge (the desktop mock's 28 px), and TOP's lane is fitted to the width
## less TOP_INSET on each side (the phone mock's 34 px cell at 390). cell =
## clamp(floor(lane width / columns), STAGE_CELL_MIN, STAGE_CELL_MAX). The faint glass grid that
## fades out above and below the row (TitleStageView) lies outside the
## band and is no part of what it reserves. ONE BASELINE: baseline_y is one whole
## pixel row, and the stream, the pill centres, every bead, ring and effect
## use it. The band reaches band_above(cell) (1.3 cells, rounded up: an
## aura ends 1.29 cells from its pill) over the baseline and band_below()
## (as much, plus label_line(): the drawn labels under the upright pills)
## under it.
##   SIDE: from the column's end + BAND_GAP to band_far_edge() before the
##         window's far edge (mirrored in right to left: from the window's start edge to the
##         column; the inside stays left to right). baseline_y = the game
##         name's text baseline, rounded, clamped so the band lies between
##         the top edge and the footer. fits: at least STAGE_MIN_WIDTH wide
##         and room for its height.
##   TOP:  across the whole width from the top edge (its lane TOP_INSET in
##         from each side), STAGE_BAND_CELLS (2.6)
##         cells plus the label line high; the column starts under it.
##         fits: at least STAGE_MIN_WIDTH wide.
## Every target is at least 44 px (play_height(), menu_width(),
## footer_height()) and every text at least UiStyle.MIN_TEXT_PX
## (title_px(), label_px()).

const UiStyle := preload("res://src/ui/ui_style.gd")
const TitleStage := preload("res://src/systems/title_stage.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")

const SIDE: StringName = &"side"
const TOP: StringName = &"top"
const QUIET: StringName = &"quiet"

## Where the key hint and the stars go (candidate keys key_hint, stars).
const PLACE_FOOTER: StringName = &"footer"
const PLACE_COLUMN: StringName = &"column"
const PLACE_NONE: StringName = &"none"

## QUIET's tiers (title_screen.gd keeps these names and values).
const FIT_NORMAL: int = 0
const FIT_TIGHT: int = 1
const FIT_TITLE_STEP: int = 2
const FIT_NO_DECOR: int = 3
const FIT_HEADING: int = 4
const FIT_MENU_ROW: int = 5

## SIDE's tiers.
const SIDE_ROOMY: int = 0
const SIDE_TIGHT: int = 1
const SIDE_NO_DECOR: int = 2
const SIDE_TITLE_STEP: int = 3

## TOP's tiers.
const TOP_ROOMY: int = 0
const TOP_TIGHT: int = 1
const TOP_SMALL_BAND: int = 2
const TOP_TITLE_STEP: int = 3
const TOP_NO_DECOR: int = 4

## The stage band's cell bounds in px, and the narrowest band (the narrow
## lane's eleven columns whole: 11 cells of 32, so a 360 px wide phone keeps
## its band).
const STAGE_CELL_MIN: int = 32
const STAGE_CELL_MAX: int = 84
const STAGE_SPAN_CELLS: int = TitleStage.COLUMNS
## The small TOP band's cell (TOP tier 2): the labels "Prism" and "Echo" at
## font scale 2.0 still fit two cells apart (the screen checks the labels
## of every band too, TitleStageView.labels_fit()).
const STAGE_SMALL_CELL: int = 40
const STAGE_MIN_WIDTH: int = STAGE_SPAN_CELLS * STAGE_CELL_MIN
## The band's reach over (and under) the baseline, in cells.
const STAGE_HALF_CELLS: float = 1.3
## The TOP band's height in cells (plus the label line).
const STAGE_BAND_CELLS: float = 2.0 * STAGE_HALF_CELLS
## Between the SIDE column and its band (with COLUMN_WIDTH, the row starts
## at x 420 of 1280, as the desktop mock's).
const BAND_GAP: int = UiStyle.SPACE_2
## The SIDE band's margin to the window's far edge in a roomy window (the
## desktop mock's 28 px: the row of 16 cells of 52 ends at 1252 of 1280);
## UiStyle.SPACE_4 in a compact one.
const BAND_FAR_EDGE: int = 28
## The TOP lane's margin to each side edge (the phone mock's 11 cells of 34
## in 390).
const TOP_INSET: int = UiStyle.SPACE_2

## The labels drawn under the stage's pills: type step, the gap above them
## and the padding of their dark plate.
const LABEL_STEP: StringName = &"section"
const LABEL_GAP: int = UiStyle.SPACE_1
const LABEL_PLATE_PAD: int = 2

## The column (SIDE), the menu and the pitch's widest wrap (QUIET, TOP).
const COLUMN_WIDTH: int = 340
const MENU_WIDTH: float = 320.0
## Upright the menu may be wider (the phone mock's menu spans its column).
const MENU_WIDTH_UPRIGHT: float = 360.0
const PITCH_WIDTH: int = 600

## Play: the filled pill (UiStyle.BUTTON_PULSE), 44 px in a compact window
## (BUTTON_PULSE_COMPACT).
const PLAY_HEIGHT: float = 56.0
const PLAY_HEIGHT_COMPACT: float = UiStyle.SIZE_TARGET
## The game name at the display step in a roomy sideways window.
const DISPLAY_ROOMY_PX: float = 60.0
## The game name at the display step on a phone held upright (a view at
## most UiStyle.PORTRAIT_MAX_WIDTH wide): the mock's 42 px (b-phone), a
## little under the 52 px display step. An upright tablet keeps the step.
const DISPLAY_UPRIGHT_PX: float = 42.0

## The sideways edge at 1280 wide: the mock's 72 px.
const EDGE_SHARE: float = 0.05625
const EDGE_MIN: int = UiStyle.SPACE_4
const EDGE_UPRIGHT_MAX: int = UiStyle.SPACE_8
const EDGE_SIDEWAYS_MAX: int = 72
## The footer's margin at the language bar's side (footer_edges()).
const FOOTER_END_MAX: int = UiStyle.SPACE_8


## The arrangements to try, in order (see ARRANGEMENTS and WHAT GIVES WAY
## FIRST). `stage_kind` is LookLevel.title_stage(); `touch` is true while key
## hints are hidden (a touch phone). `view` is the window in layout points;
## the rules do not depend on its size today, it is there for the caller's
## symmetry with stage_band().
static func candidates(_view: Vector2, upright: bool, stage_kind: StringName, touch: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var staged: bool = stage_kind == LookLevel.TITLE_LIVING or stage_kind == LookLevel.TITLE_STILL
	if staged and not upright:
		for tier: int in [SIDE_ROOMY, SIDE_TIGHT, SIDE_NO_DECOR, SIDE_TITLE_STEP]:
			out.append(_candidate(SIDE, tier, upright, touch))
	elif staged:
		for tier: int in [TOP_ROOMY, TOP_TIGHT, TOP_SMALL_BAND, TOP_TITLE_STEP, TOP_NO_DECOR]:
			out.append(_candidate(TOP, tier, upright, touch))
	var first_quiet: int = FIT_TIGHT if staged else FIT_NORMAL
	for tier: int in range(first_quiet, FIT_MENU_ROW + 1):
		out.append(_candidate(QUIET, tier, upright, touch))
	return out


static func _candidate(arrangement: StringName, tier: int, upright: bool, touch: bool) -> Dictionary:
	var c: Dictionary = {
		&"arrangement": arrangement, &"tier": tier, &"stage": arrangement != QUIET,
		&"tight": tier >= 1, &"title_step": &"display", &"symbol": true, &"subtitle": true,
		&"legend": arrangement != QUIET, &"pills": arrangement == QUIET,
		&"menu_row": false, &"small_band": false,
	}
	match arrangement:
		SIDE:
			if tier >= SIDE_NO_DECOR:
				c[&"symbol"] = false
				c[&"legend"] = false
			if tier >= SIDE_TITLE_STEP:
				c[&"title_step"] = &"title"
		TOP:
			c[&"small_band"] = tier >= TOP_SMALL_BAND
			if tier >= TOP_TITLE_STEP:
				c[&"title_step"] = &"title"
			if tier >= TOP_NO_DECOR:
				c[&"symbol"] = false
				c[&"subtitle"] = false
		QUIET:
			if tier >= FIT_TITLE_STEP:
				c[&"title_step"] = &"title"
			if tier >= FIT_HEADING:
				c[&"title_step"] = &"heading"
			if tier >= FIT_NO_DECOR:
				c[&"pills"] = false
				c[&"symbol"] = false
				c[&"subtitle"] = false
			c[&"menu_row"] = tier >= FIT_MENU_ROW
	if touch:
		c[&"key_hint"] = PLACE_NONE
		c[&"stars"] = PLACE_FOOTER
	else:
		var hint_in_column: bool = arrangement == TOP or (arrangement == QUIET and upright)
		c[&"key_hint"] = PLACE_COLUMN if hint_in_column else PLACE_FOOTER
		c[&"stars"] = PLACE_COLUMN if arrangement == SIDE else PLACE_FOOTER
	return c


## The stage band (see THE STAGE BAND): {fits, rect, baseline_y (int), cell
## (int), origin_x (the left edge of column 0), lane (TitleStage.LANE_*),
## columns (int), mirrored (the SIDE band of a right to left title: left of
## the column, so the faint grid fades in from the right; the inside stays
## left to right)}. `column_rect` is the laid
## out column (SIDE; unused upright), `title_baseline_y` the game name's
## text baseline in the window (SIDE), `scale` the font scale (the label
## line), `small` the TOP band at STAGE_SMALL_CELL (or the width's cell
## when that is smaller).
static func stage_band(view: Vector2, column_rect: Rect2, title_baseline_y: float, upright: bool,
		rtl: bool, scale: float, small: bool = false) -> Dictionary:
	var start: float = 0.0
	var end: float = view.x
	if not upright:
		if rtl:
			start = float(band_far_edge(view))
			end = column_rect.position.x - float(BAND_GAP)
		else:
			start = column_rect.end.x + float(BAND_GAP)
			end = view.x - float(band_far_edge(view))
	var width: float = maxf(0.0, end - start)
	var lane_width: float = maxf(0.0, width - 2.0 * float(TOP_INSET)) if upright else width
	var lane: StringName = TitleStage.lane_for_width(lane_width)
	if upright and small:
		lane = TitleStage.LANE_NARROW
	var columns: int = TitleStage.columns_of(lane)
	var cell: int = clampi(floori(lane_width / float(columns)), STAGE_CELL_MIN, STAGE_CELL_MAX)
	if upright and small:
		cell = mini(cell, STAGE_SMALL_CELL)
	var above: int = band_above(cell)
	var below: int = band_below(cell, scale)
	var fits: bool = width >= float(STAGE_MIN_WIDTH)
	var baseline: int = above
	if not upright:
		var lowest: int = floori(view.y - footer_height()) - below
		baseline = clampi(roundi(title_baseline_y), above, maxi(above, lowest))
		fits = fits and lowest >= above
	var rect: Rect2 = Rect2(start, float(baseline - above), width, float(above + below))
	var origin: float = rect.get_center().x - 0.5 * float(columns * cell)
	return {&"fits": fits, &"rect": rect, &"baseline_y": baseline, &"cell": cell, &"origin_x": origin,
		&"lane": lane, &"columns": columns, &"mirrored": rtl and not upright}


## The SIDE band's margin to the window's far edge (BAND_FAR_EDGE, or
## UiStyle.SPACE_4 in a compact window).
static func band_far_edge(view: Vector2) -> int:
	return UiStyle.SPACE_4 if UiStyle.is_compact(view) else BAND_FAR_EDGE


## The x of column `column`'s centre in a band from stage_band().
static func cell_x(band: Dictionary, column: int) -> float:
	return float(band[&"origin_x"]) + (float(column) + 0.5) * float(band[&"cell"])


## The band's reach over its baseline: 1.3 cells, whole px, rounded up.
static func band_above(cell: int) -> int:
	return ceili(STAGE_HALF_CELLS * float(cell))


## The band's reach under its baseline: as much as above, plus the labels.
static func band_below(cell: int, scale: float) -> int:
	return band_above(cell) + label_line(scale)


## The size of the labels drawn under the stage's pills (>= 12 px).
static func label_px(scale: float) -> int:
	return UiStyle.type_px_at(LABEL_STEP, scale)


## The height the label line adds under the band: the gap, the text and its
## plate's padding.
static func label_line(scale: float) -> int:
	return LABEL_GAP + label_px(scale) + 2 * LABEL_PLATE_PAD


## The game name's size at a type step (>= 12 px).
static func title_px(step: StringName, scale: float) -> int:
	return UiStyle.type_px_at(step, scale)


## The game name in a window of `view`: title_px(), and at the display step
## in a roomy sideways window DISPLAY_ROOMY_PX (the mock's 60) at scale 1.0;
## on an upright phone at the display step DISPLAY_UPRIGHT_PX (the mock's
## 42), never under the title step; an upright tablet keeps the step. The screen still shrinks it to its column.
static func title_px_at(step: StringName, scale: float, view: Vector2, upright: bool) -> int:
	var px: int = title_px(step, scale)
	var factor: float = clampf(scale, UiStyle.FONT_SCALE_MIN, UiStyle.FONT_SCALE_MAX)
	if step == &"display" and upright and view.x <= UiStyle.PORTRAIT_MAX_WIDTH:
		px = maxi(title_px(&"title", scale), mini(px, roundi(DISPLAY_UPRIGHT_PX * factor)))
	elif step == &"display" and not upright and not UiStyle.is_compact(view):
		px = maxi(px, roundi(DISPLAY_ROOMY_PX * factor))
	return px


## The gaps of the column in px: "symbol" (symbol -> name), "subtitle"
## (name -> subtitle), "pitch", "legend", "menu" (before the menu, the
## largest: the menu is set apart), "buttons" (between menu buttons),
## "stars" (the menu -> the stars, SIDE). Roomy, roomy in a `compact`
## window, or `tight` (the same in both).
static func gaps(tight: bool, compact: bool) -> Dictionary:
	if tight:
		return {
			&"symbol": UiStyle.SPACE_1, &"subtitle": 0, &"pitch": UiStyle.SPACE_1, &"legend": UiStyle.SPACE_2,
			&"menu": UiStyle.SPACE_3, &"buttons": UiStyle.SPACE_1, &"stars": UiStyle.SPACE_2,
		}
	if compact:
		return {
			&"symbol": UiStyle.SPACE_1, &"subtitle": UiStyle.SPACE_1, &"pitch": UiStyle.SPACE_2, &"legend": UiStyle.SPACE_3,
			&"menu": UiStyle.SPACE_4, &"buttons": UiStyle.SPACE_2, &"stars": UiStyle.SPACE_3,
		}
	return {
		&"symbol": UiStyle.SPACE_2, &"subtitle": UiStyle.SPACE_1, &"pitch": UiStyle.SPACE_3, &"legend": UiStyle.SPACE_4,
		&"menu": UiStyle.SPACE_6, &"buttons": UiStyle.SPACE_2, &"stars": UiStyle.SPACE_4,
	}


## The room between the column and the window's edges: upright it grows
## with the width (16 to 32, as the splash); sideways 16 in a compact
## window, 24 when `tight`, else EDGE_SHARE of the width (72 at 1280).
static func edge_px(view: Vector2, upright: bool, tight: bool) -> int:
	if upright:
		return clampi(int(view.x * 0.06), EDGE_MIN, EDGE_UPRIGHT_MAX)
	if UiStyle.is_compact(view):
		return EDGE_MIN
	if tight:
		return UiStyle.SPACE_6
	return clampi(roundi(view.x * EDGE_SHARE), UiStyle.SPACE_6, EDGE_SIDEWAYS_MAX)


## The footer's margins, Vector2i(start, end): the language bar at the end
## keeps FOOTER_END_MAX (the mock's 32 px) or the edge when smaller; the
## start is the column's edge in SIDE (the mock's 72, under the column) and
## the same as the end otherwise (the QUIET mock's 32 on both sides).
static func footer_edges(edge: int, side: bool) -> Vector2i:
	var end: int = mini(edge, FOOTER_END_MAX)
	return Vector2i(edge if side else end, end)


## The footer strip's height: the 44 px language pill and its margins. It
## never gives way.
static func footer_height() -> float:
	return UiStyle.SIZE_TARGET + 2.0 * float(UiStyle.SPACE_2)


## The column's width. SIDE: COLUMN_WIDTH, or as wide as the game name on
## one line needs (`name_width`); `tight`, wider with the font scale as far
## as the band keeps STAGE_MIN_WIDTH. TOP and QUIET: the pitch's wrap
## (PITCH_WIDTH, x the font scale when tight sideways; upright x the font
## scale), never past the edges.
static func column_width(view: Vector2, arrangement: StringName, upright: bool, tight: bool,
		name_width: float, scale: float) -> float:
	var edge: float = float(edge_px(view, upright, tight))
	var room: float = view.x - 2.0 * edge
	var grow: float = maxf(1.0, scale)
	if arrangement == SIDE:
		var width: float = maxf(float(COLUMN_WIDTH), ceilf(name_width))
		if tight:
			var beside_band: float = view.x - edge - float(BAND_GAP) - float(band_far_edge(view)) - float(STAGE_MIN_WIDTH)
			width = maxf(width, minf(float(COLUMN_WIDTH) * grow, beside_band))
		return minf(width, room)
	var wrap: float = float(PITCH_WIDTH) * (grow if tight or upright else 1.0)
	return maxf(UiStyle.SIZE_TARGET, minf(wrap, room))


## The menu's width in a column `column` px wide: MENU_WIDTH (upright
## MENU_WIDTH_UPRIGHT), or the column when narrower (never under 44 px).
static func menu_width(column: float, upright: bool = false) -> float:
	return floorf(minf(MENU_WIDTH_UPRIGHT if upright else MENU_WIDTH, maxf(UiStyle.SIZE_TARGET, column)))


## Play's height: PLAY_HEIGHT, or PLAY_HEIGHT_COMPACT in a compact window.
static func play_height(view: Vector2) -> float:
	return PLAY_HEIGHT_COMPACT if UiStyle.is_compact(view) else PLAY_HEIGHT
