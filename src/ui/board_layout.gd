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
##   &"row"         landscape: the control row without Pulse (tray,
##                  separators, Rewind, To wave 1, Hint, Tutorial, Restart,
##                  Notes); Pulse is PULSE_MAX_W x TRAY_TILE at its end;
##   &"row_upright" upright: the button group (Rewind, To wave 1, Hint,
##                  Tutorial, Restart, Notes);
##   &"tray"        upright: the tray tiles in one line with their words;
##   &"tray_bare"   upright: the same without the words (icon + count);
##   &"key_line"    the key line (absent or zero on touch);
##   &"pulse_least" upright: Pulse's least size (its face, PulseFace, keeps
##                  12 px text at every font scale); Pulse is never
##                  narrower than its width nor than PULSE_MIN_W scaled;
##   &"wing_left" / &"wing_right"  each wing's natural width and height in
##                  the wings arrangement (B.2).
## and one int, &"tray_types" (the number of tray tiles; 1 when absent),
## for the wing's tray lines (2 tiles a line). A part absent from `parts`
## or of zero size gets no rect and takes no space.
##
## OUTPUT. {&"arrangement": STACKED or WINGS, &"cell", &"floor" (cell_floor()),
## &"steps" (the give-way steps taken, in order), &"rects" (id -> Rect2 in
## view points), &"row_holds" (row id -> &"tray", &"buttons" or &"all"),
## &"stacked_cell", &"wings_cell" (each arrangement's cell; 0 when it was not
## tried)}. Rect ids: &"levels", &"flag", &"settings", &"level_line",
## &"count_line", &"combo_line", &"help", &"gauge", &"board" (the grid
## itself, without its margin), &"row", &"row_2", &"row_3" (control lines
## counted from the bottom, Pulse not in them), &"pulse", &"key_line",
## &"wing_left", &"wing_right"; a part that is not shown has none. In wings
## the wings hold every part but the board (the HUD lays them out top to
## bottom inside their rects), so only &"wing_left", &"wing_right" and
## &"board" are given. Rects are left to right; mirrored() gives the right
## to left plan.
##
## THE RULE. Compute the cell for both arrangements. Use stacked when its
## cell is at least the level's floor or at least the wings cell (a tie is
## stacked); else wings. Upright never uses wings; the sideways phone form
## always does. The cell is clamped to [CELL_MIN, MAX_CELL].
##
## STACKED, top to bottom: the corner row (Levels left; flag and Settings
## right; ROUND tall, EDGE from the edges, EDGE_UPRIGHT upright), GAP, the
## level line, the count line, the combo line and the help sentence
## (LINE_GAP apart, centred), GAP, the gauge, the board with its margin()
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
## help_one_line (the help sentence keeps one line), cell_to_floor (the
## cell gives way under its target, down to its least), page_scroll (even
## the least does not fit: the page scrolls). The target and the least
## differ by form: upright the target is the width-limited cell and the
## least the level's floor (the header gives way before the board shrinks);
## landscape the target is the floor and the least CELL_MIN (a landscape
## board under its floor is stacked only when wings would be no larger).
##
## UPRIGHT ROWS (UPRIGHT_STEPS, taken first, by width alone): row 1 (the
## bottom) holds the tray and Pulse (Pulse PULSE_MIN_W-PULSE_MAX_W wide,
## TABLET_PULSE_MAX on a view wider than UiStyle.PORTRAIT_MAX_WIDTH), row 2
## the buttons. When the tray does not fit beside Pulse: tray_words (the
## tray drops its words, &"tray_bare"), then tray_row (the tray takes its
## own row above the buttons; Pulse shares row 1 with the buttons when they
## fit beside it, else it is alone there). Never more than 3 rows; Pulse
## stays in the bottom trailing corner.
##
## WINGS: the board takes the full height (its margin above and below) and
## sits centred, in the whole width when it clears both wings, else between
## them; the wings stand EDGE (EDGE_SIDEWAYS sideways) from the sides,
## vertically centred. When a wing is taller than the view less two edges
## (WINGS_STEPS, in this order): help_one_line, tray_44 (tray tiles TRAY_TILE
## -> TRAY_TILE_TIGHT), combo_icons (the combo goals keep their icons,
## COMBO_ICONS_H), gaps (GAP -> GAP_TIGHT between the wing's parts), then
## wing_scroll (the wing is the view's height less two edges and scrolls
## inside itself). The HUD measures each wing as it lays it out; the plan's
## steps tell it which forms to use.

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
## Board sizes (never scaled with the font).
const CELL_MIN: float = 24.0
const MAX_CELL: float = 104.0
const TABLET_PULSE_MAX: float = 220.0
## How far, in cells, a lost particle's grey cross reaches past the grid's
## edge: the board's margin in tall landscape and upright (margin()).
const LOST_MARK_REACH: float = 0.45

## Cell floors (B.4, spec 15.35 draft): upright 44 on levels 1-12 and 28
## after them; 24 (CELL_MIN) on a small phone, a view narrower than
## SMALL_PHONE_MIN_W or shorter than SMALL_PHONE_MIN_H; landscape 44.
const FLOOR: float = 44.0
const FLOOR_LATE: float = 28.0
const FLOOR_LAST_EARLY: int = 12
const SMALL_PHONE_MIN_W: float = 360.0
const SMALL_PHONE_MIN_H: float = 600.0

const STACKED_STEPS: Array[StringName] = [&"key_line", &"gaps", &"level_line_in_corners", &"help_one_line", &"cell_to_floor", &"page_scroll"]
const WINGS_STEPS: Array[StringName] = [&"help_one_line", &"tray_44", &"combo_icons", &"gaps", &"wing_scroll"]
const UPRIGHT_STEPS: Array[StringName] = [&"tray_words", &"tray_row"]


## The cell the board keeps before the page scrolls (upright) or the floor
## landscape tries to keep (pure): 44 in landscape and sideways; upright 44
## on levels 1-12, 28 after, CELL_MIN (24) on a small phone.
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


## The same plan right to left (pure): every rect flipped about the view's
## middle. The board's place flips with the rest (stacked it is centred, so
## it stays; between two wings of different widths it moves with them), and
## what is drawn inside it stays left to right.
static func mirrored(result: Dictionary, view_width: float) -> Dictionary:
	var out: Dictionary = result.duplicate(true)
	var rects: Dictionary = out.get(&"rects", {}) as Dictionary
	for id: StringName in rects.keys():
		var r: Rect2 = rects[id]
		rects[id] = Rect2(view_width - r.position.x - r.size.x, r.position.y, r.size.x, r.size.y)
	return out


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
	var chosen: Dictionary = wings
	if not stacked.is_empty():
		var s_cell: float = float(stacked[&"cell"])
		if wings.is_empty() or s_cell >= floor_px or s_cell >= float(wings[&"cell"]):
			chosen = stacked
	chosen[&"floor"] = floor_px
	chosen[&"stacked_cell"] = float(stacked.get(&"cell", 0.0))
	chosen[&"wings_cell"] = float(wings.get(&"cell", 0.0))
	return chosen


# --- helpers ---------------------------------------------------------------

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


## True where the margin is LOST_MARK_REACH cells (tall landscape, upright).
static func _proportional(view: Vector2, window_form: StringName) -> bool:
	return window_form == UiStyle.FORM_UPRIGHT or (window_form == UiStyle.FORM_LANDSCAPE and UiStyle.is_tall_landscape(view))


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

static func _stacked(view: Vector2, window_form: StringName, g: Vector2i, level_number: int, font_scale: float, parts: Dictionary) -> Dictionary:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var edge: float = _px(EDGE_UPRIGHT if upright else EDGE, font_scale)
	var steps: Array[StringName] = []
	# Upright rows first: they depend on the width only.
	var rows: Dictionary = _upright_rows(view, edge, font_scale, parts, steps) if upright else {}
	var width_cell: float = _fit(Vector2(view.x, INF), g, view, window_form)
	var floor_px: float = cell_floor(view, window_form, level_number)
	var target: float = width_cell if upright else minf(floor_px, width_cell)
	var least: float = minf(floor_px, width_cell) if upright else CELL_MIN
	var opts: Dictionary = {&"key_line": true, &"tight": false, &"level_in_corners": false, &"help_one": false}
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
	if cell < target:
		steps.append(&"cell_to_floor")
		if cell < least:
			steps.append(&"page_scroll")
			cell = least
			scroll = true
	cell = clampf(cell, CELL_MIN, MAX_CELL)
	var result: Dictionary = _stacked_rects(view, window_form, g, cell, font_scale, parts, rows, opts, edge, scroll)
	result[&"arrangement"] = STACKED
	result[&"cell"] = cell
	result[&"steps"] = steps
	return result


## The heights of the header (top edge to the gauge's top) and of the
## bottom (the rows' top to the bottom edge, ROW_GAP included).
static func _stack_heights(view: Vector2, window_form: StringName, font_scale: float, parts: Dictionary, rows: Dictionary, opts: Dictionary) -> Vector2:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var edge: float = _px(EDGE_UPRIGHT if upright else EDGE, font_scale)
	var gap: float = _px(GAP_TIGHT if opts[&"tight"] else GAP, font_scale)
	var row_gap: float = _px(GAP_TIGHT if opts[&"tight"] else ROW_GAP, font_scale)
	var line_gap: float = _px(LINE_GAP, font_scale)
	var lines: Array[float] = []
	for id: StringName in _header_ids(parts, opts):
		lines.append(_header_size(parts, id, opts).y)
	var top: float = edge + _px(ROUND, font_scale)
	if not lines.is_empty():
		top += gap
		for i: int in lines.size():
			top += lines[i] + (line_gap if i > 0 else 0.0)
	top += gap
	if _has(parts, &"gauge"):
		top += _px(GAUGE_H, font_scale)
	var bottom: float = edge + row_gap
	if upright:
		bottom += _rows_height(rows, gap)
	else:
		bottom += maxf(_size(parts, &"row").y, _px(TRAY_TILE, font_scale))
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
		if _has(parts, id):
			ids.append(id)
	return ids


static func _header_size(parts: Dictionary, id: StringName, opts: Dictionary) -> Vector2:
	if id == &"help" and opts[&"help_one"] and _has(parts, &"help_one"):
		return _size(parts, &"help_one")
	return _size(parts, id)


## The corner row's free span between Levels and the flag (or Settings).
static func _corner_span(view: Vector2, edge: float, font_scale: float, parts: Dictionary) -> Vector2:
	var round_px: float = _px(ROUND, font_scale)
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
	return size.x <= span.y - span.x and size.y <= _px(ROUND, font_scale)


static func _stacked_rects(view: Vector2, window_form: StringName, g: Vector2i, cell: float, font_scale: float, parts: Dictionary, rows: Dictionary, opts: Dictionary, edge: float, scroll: bool) -> Dictionary:
	var upright: bool = window_form == UiStyle.FORM_UPRIGHT
	var rects: Dictionary = {}
	var round_px: float = _px(ROUND, font_scale)
	var tight: float = _px(GAP_TIGHT, font_scale)
	var gap: float = _px(GAP_TIGHT if opts[&"tight"] else GAP, font_scale)
	var line_gap: float = _px(LINE_GAP, font_scale)
	var inner: float = view.x - 2.0 * edge
	# Corners.
	rects[&"levels"] = Rect2(edge, edge, round_px, round_px)
	var settings: Rect2 = Rect2(view.x - edge - round_px, edge, round_px, round_px)
	rects[&"settings"] = settings
	if _has(parts, &"corners"):
		var flag: Vector2 = _size(parts, &"corners")
		rects[&"flag"] = Rect2(settings.position.x - tight - flag.x, edge + (round_px - minf(flag.y, round_px)) / 2.0, flag.x, minf(flag.y, round_px))
	if opts[&"level_in_corners"]:
		var span: Vector2 = _corner_span(view, edge, font_scale, parts)
		var size: Vector2 = _size(parts, &"level_line")
		var x: float = clampf((view.x - size.x) / 2.0, span.x, span.y - size.x)
		rects[&"level_line"] = Rect2(x, edge + (round_px - size.y) / 2.0, size.x, size.y)
	# Header lines.
	var y: float = edge + round_px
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
	var m: float = margin(view, window_form, cell)
	var gauge_h: float = _px(GAUGE_H, font_scale) if _has(parts, &"gauge") else 0.0
	var board_size: Vector2 = Vector2(g) * cell
	var block_h: float = gauge_h + 2.0 * m + board_size.y
	var free_top: float = y
	var free_bottom: float = view.y - (heights.y)
	var row_gap: float = _px(GAP_TIGHT if opts[&"tight"] else ROW_GAP, font_scale)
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
		at = _place_upright_rows(view, edge, edge + key_space, at, gap, rows, rects, holds)
	else:
		var row: Vector2 = _size(parts, &"row")
		var pulse: Vector2 = Vector2(_px(PULSE_MAX_W, font_scale), _px(TRAY_TILE, font_scale))
		var line_h: float = maxf(row.y, pulse.y)
		var group_w: float = minf((row.x + gap if row.x > 0.0 else 0.0) + pulse.x, inner)
		var x0: float = maxf(edge, (view.x - group_w) / 2.0)
		if row != Vector2.ZERO:
			var row_w: float = maxf(0.0, group_w - gap - pulse.x)
			rects[&"row"] = Rect2(x0, at + (line_h - row.y) / 2.0, row_w, row.y)
			holds[&"row"] = &"all"
		rects[&"pulse"] = Rect2(x0 + group_w - pulse.x, at + (line_h - pulse.y) / 2.0, pulse.x, pulse.y)
		at += line_h
	if opts[&"key_line"] and _has(parts, &"key_line"):
		var key: Vector2 = _size(parts, &"key_line")
		var kw: float = minf(key.x, inner)
		rects[&"key_line"] = Rect2((view.x - kw) / 2.0, at + gap, kw, key.y)
	return {&"rects": rects, &"row_holds": holds}


# --- upright rows ----------------------------------------------------------

## The upright control lines, bottom first: each an Array of
## [kind, width, height] items (kind &"tray", &"buttons" or &"pulse").
## Appends the row steps it takes to `steps`.
static func _upright_rows(view: Vector2, edge: float, font_scale: float, parts: Dictionary, steps: Array[StringName]) -> Dictionary:
	var avail: float = view.x - 2.0 * edge
	var gap: float = _px(GAP, font_scale)
	var pulse_min: float = maxf(_px(PULSE_MIN_W, font_scale), _size(parts, &"pulse_least").x)
	var pulse_cap: float = TABLET_PULSE_MAX if view.x > UiStyle.PORTRAIT_MAX_WIDTH else _px(PULSE_MAX_W, font_scale)
	var pulse_h: float = _px(TRAY_TILE, font_scale)
	var tray: Vector2 = _size(parts, &"tray")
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
## the key line). Returns the bottom of the last line.
static func _place_upright_rows(view: Vector2, edge: float, bottom_edge: float, top: float, gap: float, rows: Dictionary, rects: Dictionary, holds: Dictionary) -> float:
	var lines: Array = rows.get(&"lines", []) as Array
	var total: float = _rows_height(rows, gap)
	var bottom: float = maxf(view.y - bottom_edge, top + total)
	var y: float = bottom
	var ids: Array[StringName] = [&"row", &"row_2", &"row_3"]
	for i: int in lines.size():
		var line: Array = lines[i]
		var line_h: float = _line_height(line)
		y -= line_h
		var x_end: float = view.x - edge
		# Pulse at the trailing end; the rest from the leading edge.
		var x: float = edge
		for item: Array in line:
			var w: float = float(item[1])
			var h: float = float(item[2])
			if item[0] == &"pulse":
				rects[&"pulse"] = Rect2(x_end - w, y + line_h - h, w, h)
			else:
				var id: StringName = ids[mini(i, ids.size() - 1)]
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
	var avail_h: float = view.y - 2.0 * edge
	# Savings of each step (left, right).
	var gap_saving: float = _px(GAP, font_scale) - _px(GAP_TIGHT, font_scale)
	var left_items: int = 2  # Levels and the tray
	for id: StringName in [&"level_line", &"count_line", &"combo_line", &"gauge", &"help"]:
		if _has(parts, id):
			left_items += 1
	var tray_lines: int = ceili(float(maxi(1, int(parts.get(&"tray_types", 1)))) / 2.0)
	var savings: Dictionary = {
		&"help_one_line": Vector2(maxf(0.0, _size(parts, &"help").y - _size(parts, &"help_one").y) if _has(parts, &"help_one") else 0.0, 0.0),
		&"tray_44": Vector2(float(tray_lines) * (_px(TRAY_TILE, font_scale) - _px(TRAY_TILE_TIGHT, font_scale)), 0.0),
		&"combo_icons": Vector2(maxf(0.0, _size(parts, &"combo_line").y - _px(COMBO_ICONS_H, font_scale)) if _has(parts, &"combo_line") else 0.0, 0.0),
		&"gaps": Vector2(float(left_items - 1) * gap_saving, 3.0 * gap_saving),
	}
	var steps: Array[StringName] = []
	var hl: float = left.y
	var hr: float = right.y
	for step: StringName in WINGS_STEPS:
		if maxf(hl, hr) <= avail_h + 0.001:
			break
		steps.append(step)
		if step == &"wing_scroll":
			hl = minf(hl, avail_h)
			hr = minf(hr, avail_h)
		else:
			var s: Vector2 = savings[step]
			hl = maxf(0.0, hl - s.x)
			hr = maxf(0.0, hr - s.y)
	var area: Vector2 = Vector2(view.x - 2.0 * edge - left.x - right.x, view.y)
	var cell: float = clampf(_fit(area, g, view, window_form), CELL_MIN, MAX_CELL)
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
		rects[&"wing_left"] = Rect2(edge, (view.y - hl) / 2.0, left.x, hl)
	if right != Vector2.ZERO:
		rects[&"wing_right"] = Rect2(view.x - edge - right.x, (view.y - hr) / 2.0, right.x, hr)
	return {&"arrangement": WINGS, &"cell": cell, &"steps": steps, &"rects": rects, &"row_holds": {}}
