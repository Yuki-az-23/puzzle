extends RefCounted
## TutorialPicture: where everything in the still picture of a tutorial demo
## stands (audit design 2026-12-22, section C, rules C5 to C7). Pure: static
## functions over a resolved demo (src/systems/tutorial_demo.gd) and a cell
## size; no scene tree, no clock. tutorial_stage.gd draws what plan() says
## and nothing else, so the rules below are proven over every demo of every
## level without a window (tests/unit/test_tutorial_picture.gd).
##
##     const TutorialPicture := preload("res://src/ui/tutorial_picture.gd")
##     var plan: Dictionary = TutorialPicture.plan(run, beat, cell_px, box_width)
##     var best: Dictionary = TutorialPicture.fit(run, Vector2(w, h), 72.0)
##
## Positions are BOARD PIXELS: (0, 0) is the grid's top left corner; what
## stands outside the grid (a cross, a word over the top row, a combo's line)
## has positions outside it, inside `room`.
##
## plan(run, beat, cell, width) returns (`beat` -1: the last one):
##   cell, grid   the cell size and the grid's size
##   px           the size of the picture's words (label_px())
##   beads        [{at, radius, type, density, state, dir, digit, count,
##                count_rect, px}] in drawing order (a line's lead last)
##   lost         [{pos, at, arm}] a cross where a particle was lost
##   ticks, refused   Array[Vector2i]: the Observers with a tick / a cross
##   over         [{pos, delivered, need}] the Observers that got too many
##   labels       [{pos, text, kind, bad, px, rect}] the words
##   trails       [{index, pos, rect, parts}] the numbers a waiting Observer
##                asked for, one after the other (trail_parts())
##   turned       Array[Vector2i]: the pieces that were turned (the badge)
##   moves        [{from, to, points}] the moved pieces: `points` is the
##                arrow's tail and tip (move_path(); empty: no arrow, the
##                dashed old place and the frame tell it); gone:
##                Array[Vector2i] (removed pieces)
##   combos       [{text, px, rect}] each on a line of its own under the grid
##   ways         [{from, to, type, heads: Array[Vector2] (tips)}] the free
##                stretches of the particles' ways
##   left_out     the words that found no free place
##   room         Rect2 round all of it
##
## THE RULES
##   - A bead stands in the free cell a particle crossed. Between two
##     neighbouring pieces there is no room: the bead is left out (the
##     animation shows it pass), it never lies on a piece. Particles that
##     share a cell sit on their travel line (StackLine), as on the board.
##   - A count ("x3") stands beside its bead: under it on a way that runs
##     sideways, right of it on one that runs up or down, else where there is
##     room; the bead gets a little smaller before the count goes without.
##   - A word (merge, split, copy, "9 at most: 3 lost", lost) is written at
##     UiStyle.MIN_TEXT_PX or more next to its own operator: in the middle of
##     a side (above, below, right, left), else slid along one of them.
##     It never covers a piece, a bead, a count, a cross, a badge or another
##     word, keeps WORD_AIR from the next word on its line, and never stands
##     nearer to another operator than to its own.
##     Places inside the grid come first, then those outside it (a strip
##     another word opened counts as inside: it costs nothing), then places
##     on a particle's way (the way is cut there), and last those that leave
##     in doubt whose word it is: beside its operator, and nearly as near to
##     another one (IN_DOUBT) or in a cell that also lies beside another one
##     with a word (_between()).
##     With no free place the word is left out: the caption says it.
##   - A combo's name has a line of its own under the grid. It gets smaller
##     until it fits `width`; at the text floor it breaks at its hyphens and
##     spaces.
##   - A particle that leaves the grid gets its cross outside the grid, next
##     to where it left, with "lost" beside or under it. One stopped by a
##     Barrier has it on the Barrier, at the side it came from: never on the
##     piece in front of it.
##   - A waiting Observer whose number went up shows the numbers it asked for
##     on its own line, right or left of it ("2 > 3 > 2"; under or over it
##     only where there is no room), the raised one with its waiting mark: the
##     still picture of "unfed: one more, fed: one back" (spec 15.29).
##   - The ways are drawn UNDER the operators and only where nothing stands:
##     two particle types, or there and back, on one line run side by side.
##   - VERDICT (C6): one sign per Observer. The tick only when it ends with
##     exactly its number; a refused particle shows the cross alone, but not
##     on a board that is won (every Observer has exactly its number: what it
##     turned away was the other half of a Prism's split); too many shows the
##     Observer's own spill (GridCell draws it), and an Observer still short
##     shows nothing.
##   - THE FRAME (C5): subjects() says which pieces the step is about.
##
## The room outside the grid is only as large as what stands there, so the
## cells stay as large as the box allows (fit()).

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const StackLine := preload("res://src/particles/stack_line.gd")
const I18n := preload("res://src/systems/i18n.gd")

## How far the plate's rim reaches outside the grid (pixels).
const RIM: float = 3.0
## Free pixels between a cell's edge and a word beside it.
const GAP: float = 3.0
## Free pixels between two words on one line, more than a space is wide.
const WORD_AIR: float = 5.0
## Free pixels between a way and what it runs up to.
const WAY_GAP: float = 2.0
## A free stretch of a way shorter than this is not drawn (pixels).
const WAY_LEAST: float = 5.0
## Half the width of a way's band (its line and arrow heads), in cells and
## at least in pixels.
const WAY_HALF_CELLS: float = 0.065
const WAY_HALF_LEAST: float = 3.0
## Two ways on one line run this far apart, in cells (at least 4 px).
const LANE_CELLS: float = 0.11
## The glyphs of a line of text over and under its baseline, in ems.
const INK_UP: float = 0.74
const INK_DOWN: float = 0.24
## A bead is drawn a little smaller than on the board: it is one particle's
## way, not the particle itself.
const BEAD_SCALE: float = 0.9
## A word that does not stand straight above or under its operator is in doubt
## when another operator is less than this (in cells) further away.
const IN_DOUBT: float = 0.2
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]
## A bead with a count may shrink to make room for the count.
const SHRINK_STEPS: Array[float] = [1.0, 0.85, 0.7]
## A badge (tick, cross, turn): its centre in the cell and its radius, in
## cells; the radius is at least BADGE_LEAST pixels.
const BADGE_AT: Vector2 = Vector2(0.87, 0.13)
const BADGE_CELLS: float = 0.16
const BADGE_LEAST: float = 7.5
## Free pixels between a move's arrow and a word.
const ARROW_AIR: float = 2.0
## The largest combo text, before the font scale.
const COMBO_PX: int = 14

const VERDICT_TICK: StringName = &"tick"
const VERDICT_CROSS: StringName = &"cross"
const VERDICT_OVER: StringName = &"over"

const _NO_RECT: Rect2 = Rect2()
## text_box()'s widths by "size|text", emptied at this many.
const WIDTHS_KEPT: int = 400

static var _widths: Dictionary = {}
## Where fit()'s `rooms` keeps the pictures of the run, and the names of the
## combos in them (_room_at()).
const _FRAMES: StringName = &"frames"
const _NAMES: StringName = &"names"


# ----------------------------------------------------------------------------
# Sizes
# ----------------------------------------------------------------------------

## The size of the picture's words at `cell` px (never under the text floor).
static func label_px(cell: float) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, ThemePalette.fitted_font_size(cell, 0.23, 0.32))


## The box a line of text needs: its glyphs, and a pixel at each end. The
## widths are kept: a plan asks for the same few words again and again.
static func text_box(text: String, px: int) -> Vector2:
	var key: String = "%d|%s" % [px, text]
	if not _widths.has(key):
		if _widths.size() >= WIDTHS_KEPT:
			_widths.clear()
		_widths[key] = ceilf(ThemePalette.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 2.0
	return Vector2(_widths[key], ceilf(float(px) * (INK_UP + INK_DOWN)))


## Where the baseline of a line of text in `rect` starts (text_box()).
static func baseline(rect: Rect2, px: int) -> Vector2:
	return Vector2(rect.position.x + 1.0, rect.end.y - float(px) * INK_DOWN)


static func badge_radius(cell: float) -> float:
	return maxf(BADGE_LEAST, cell * BADGE_CELLS)


## The centre of the badge on `pos`.
static func badge_at(pos: Vector2i, cell: float) -> Vector2:
	return (Vector2(pos) + BADGE_AT) * cell


# ----------------------------------------------------------------------------
# The plan
# ----------------------------------------------------------------------------

## The boxes nothing may cover on `beat`: the glass of every Emitter, Observer
## and Barrier, and the pill of every operator, in board pixels.
static func piece_rects(run: TutorialDemo, beat: int, cell: float) -> Array[Rect2]:
	return _pieces_of(run, run.frame(beat), cell)


static func _pieces_of(run: TutorialDemo, picture: TutorialDemo.Frame, cell: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var glass: float = cell * (1.0 - 2.0 * GridCell.GLASS_INSET)
	for pos: Vector2i in _board_cells(run):
		out.append(_centred(_center(pos, cell), Vector2(glass, glass)))
	for entry: Dictionary in picture.layout:
		out.append(_pill(entry, cell))
	return out


## The whole plan (see the header).
static func plan(run: TutorialDemo, beat: int, cell: float, width: float) -> Dictionary:
	var picture: TutorialDemo.Frame = run.frame(beat)
	var out: Dictionary = _settle(run, picture, cell)
	var combos: Array[Dictionary] = _combos_of(out, width)
	var room: Rect2 = out["room"]
	for combo: Dictionary in combos:
		room = room.merge(combo["rect"])
	out["room"] = room
	out["combos"] = combos
	# A particle's way stops at whatever stands on it.
	var cuts: Array[Rect2] = _pieces_of(run, picture, cell)
	for bead: Dictionary in out["beads"]:
		cuts.append(_circle(bead))
		cuts.append(bead["count_rect"])
	for kind: String in ["labels", "trails"]:
		for entry: Dictionary in out[kind]:
			cuts.append(entry["rect"])
	out["ways"] = _ways(out["runs"], cuts, cell)
	for own: String in ["runs", "names", "below"]:
		out.erase(own)
	return out


## The part of the plan that does not depend on the width of the box: all but
## the lines of the combos' names, which stand under everything else (`names`,
## from `below` down), and the ways, which need no room (`runs`). The room is
## that of this part.
static func _settle(run: TutorialDemo, picture: TutorialDemo.Frame, cell: float) -> Dictionary:
	var grid: Rect2 = Rect2(Vector2.ZERO, Vector2(run.level.grid_size) * cell)
	var px: int = label_px(cell)
	var pieces: Array[Rect2] = _pieces_of(run, picture, cell)
	# What no word and no count may cover.
	var taken: Array[Rect2] = pieces.duplicate()

	var turned: Array[Vector2i] = []
	var gone: Array[Vector2i] = []
	var moves: Array[Dictionary] = []
	var arrows: Array[Rect2] = []
	_read_actions(picture, turned, gone, moves)

	var ticks: Array[Vector2i] = []
	var refused: Array[Vector2i] = []
	var over: Array[Dictionary] = []
	var badge: float = badge_radius(cell) + 1.0
	for verdict: Dictionary in verdicts(run, picture):
		var where: Vector2i = verdict["pos"]
		match verdict["is"]:
			VERDICT_TICK:
				ticks.append(where)
				taken.append(_centred(badge_at(where, cell), Vector2(badge, badge) * 2.0))
			VERDICT_CROSS:
				refused.append(where)
				taken.append(_centred(badge_at(where, cell), Vector2(badge, badge) * 2.0))
			VERDICT_OVER:
				over.append({"pos": where, "delivered": verdict["delivered"], "need": verdict["need"]})
	for where: Vector2i in turned:
		taken.append(_centred(badge_at(where, cell), Vector2(badge, badge) * 2.0))

	var lost: Array[Dictionary] = _lost_marks(run, picture, cell)
	for mark: Dictionary in lost:
		var arm: float = mark["arm"]
		taken.append(_centred(mark["at"], Vector2(arm, arm) * 2.0))

	var beads: Array[Dictionary] = _beads(picture, cell, grid, pieces, taken, px)
	var runs: Array[Dictionary] = _runs(picture, cell, grid, lost)
	# A moved piece's arrow keeps off all of these, off the old place of any
	# other piece that moves, and off the ways along which it would run; the
	# words then keep off the arrow.
	for move: Dictionary in moves:
		var around: Array[Rect2] = taken.duplicate()
		for other: Dictionary in moves:
			if other != move:
				around.append(_square(other["from"], cell))
		var points: PackedVector2Array = move_path(move["from"], move["to"], around, runs, cell, grid)
		move["points"] = points
		for box: Rect2 in BoardMarks.move_arrow_boxes(points, cell):
			arrows.append(box.grow(ARROW_AIR))
	taken.append_array(arrows)

	# Words also keep off the whole cell of every operator, where its frame is
	# drawn, and off a removed or moved piece's dashed outline.
	var squares: Array[Vector2i] = []
	for entry: Dictionary in picture.layout:
		squares.append(entry["pos"])
		taken.append(_square(entry["pos"], cell))
	for where: Vector2i in gone:
		taken.append(_square(where, cell))
	for move: Dictionary in moves:
		taken.append(_square(move["from"], cell))

	var streams: Array[Rect2] = []
	for way: Dictionary in runs:
		streams.append(_band(way, cell))

	var labels: Array[Dictionary] = []
	var left_out: PackedStringArray = PackedStringArray()
	var said: Dictionary = {}
	var names: Array[Dictionary] = []
	var worded: Array[Vector2i] = []
	for label: Dictionary in picture.labels:
		if label["kind"] != &"combo" and not String(label["text"]).is_empty() and not worded.has(label["pos"]):
			worded.append(label["pos"])
	var words: Array[Dictionary] = []
	for label: Dictionary in picture.labels:
		var own: Vector2i = label["pos"]
		var text: String = label["text"]
		if label["kind"] == &"combo":
			names.append(label)
		elif not text.is_empty() and not said.has("%s|%s" % [own, text]):
			said["%s|%s" % [own, text]] = true
			words.append(label)
	# In two rounds: a strip beside the grid that a word of the first round
	# opened is there anyway, so in the second it counts as the grid.
	var inner: Rect2 = grid.grow(-0.5)
	var placed: Dictionary = _place_words(words, worded, squares, px, cell, grid, inner, taken, streams)
	if words.size() > 1 and placed["open"] != inner:
		var again: Dictionary = _place_words(words, worded, squares, px, cell, grid, placed["open"], taken, streams)
		if (again["left_out"] as PackedStringArray).size() <= (placed["left_out"] as PackedStringArray).size():
			placed = again
	labels = placed["labels"]
	left_out = placed["left_out"]
	taken = placed["taken"]
	var open: Rect2 = placed["open"]

	for mark: Dictionary in lost:
		var word: String = I18n.t("lost")
		var place: Rect2 = _lost_word(text_box(word, px), mark, cell, grid, taken, streams)
		if not place.has_area():
			left_out.append(word)
			continue
		taken.append(_with_air(place))
		labels.append({"pos": mark["pos"], "text": word, "kind": &"lost", "bad": true, "px": px, "rect": place})

	var trails: Array[Dictionary] = []
	for index: int in picture.waiting_trail:
		if index >= run.level.collectors.size() or picture.waiting_trail[index].size() < 2:
			continue
		var home: Vector2i = run.level.collectors[index].pos
		var parts: Array[Dictionary] = trail_parts(run.level.collectors[index].required, picture.waiting_trail[index], px)
		var place: Rect2 = _place(trail_box(parts, px), _square(home, cell), cell, grid, open, taken, streams, [] as Array[Rect2], [] as Array[Rect2], true)
		if not place.has_area():
			continue
		for part: Dictionary in parts:
			part["rect"] = Rect2(place.position + (part["rect"] as Rect2).position, (part["rect"] as Rect2).size)
		taken.append(place)
		trails.append({"index": index, "pos": home, "rect": place, "parts": parts})

	# A combo's line stands under everything else.
	var below: float = grid.end.y + RIM + 1.0
	for mark: Dictionary in lost:
		var mark_at: Vector2 = mark["at"]
		var mark_arm: float = mark["arm"]
		if mark_at.y > grid.end.y:
			below = maxf(below, mark_at.y + mark_arm + 1.0)
	for label: Dictionary in labels:
		var stands: Rect2 = label["rect"]
		if stands.end.y > grid.end.y:
			below = maxf(below, stands.end.y + 1.0)
	for bead: Dictionary in beads:
		var tally: Rect2 = bead["count_rect"]
		if tally.end.y > grid.end.y:
			below = maxf(below, tally.end.y + 1.0)

	var room: Rect2 = grid.grow(RIM)
	for mark: Dictionary in lost:
		var arm: float = mark["arm"]
		room = room.merge(_centred(mark["at"], Vector2(arm, arm) * 2.0).grow(1.0))
	for bead: Dictionary in beads:
		if (bead["count_rect"] as Rect2).has_area():
			room = room.merge(bead["count_rect"])
	for label: Dictionary in labels:
		room = room.merge(label["rect"])
	for trail: Dictionary in trails:
		room = room.merge(trail["rect"])

	return {
		"cell": cell, "grid": grid.size, "px": px, "beads": beads, "lost": lost, "ticks": ticks, "refused": refused,
		"over": over, "labels": labels, "trails": trails, "turned": turned, "moves": moves, "gone": gone,
		"left_out": left_out, "room": room, "names": names, "below": below + 2.0, "runs": runs,
	}


## The lines of the combos' names under a settled picture (_settle()) in a
## box `width` px wide.
static func _combos_of(settled: Dictionary, width: float) -> Array[Dictionary]:
	return _combo_lines(settled["names"], settled["px"], width, Rect2(Vector2.ZERO, settled["grid"]), settled["below"])


## The room round every beat's picture at `cell`: the animation shows them one
## after the other in one place.
static func room_of(run: TutorialDemo, cell: float, width: float) -> Rect2:
	return _room_at(run, cell, width, {})


## The largest cell (whole pixels, at most `cap`, never under `least`) whose
## picture fits `box`: {cell, room: Rect2, fits: bool}; one pixel more does
## not fit. `fits` is false when even `least` is too large for the box.
## `rooms` keeps what room_of() said of this run, for the next box.
static func fit(run: TutorialDemo, box: Vector2, cap: float, least: float = 12.0, rooms: Dictionary = {}) -> Dictionary:
	var grid: Vector2 = Vector2(run.level.grid_size)
	var cell: float = clampf(floorf(minf((box.x - 2.0 * RIM) / grid.x, (box.y - 2.0 * RIM) / grid.y)), least, cap)
	var room: Rect2 = _room_at(run, cell, box.x, rooms)
	if cell <= least or _inside(room, box):
		return {"cell": cell, "room": room, "fits": _inside(room, box)}
	# `cell` is too large: what stands outside the grid hardly changes with
	# the cell, so the next tries are nearly right; then the largest cell
	# between one that fits and one that does not is halved in.
	var large: float = cell
	while cell > least:
		var extra: Vector2 = room.size - grid * cell
		cell = clampf(floorf(minf((box.x - extra.x) / grid.x, (box.y - extra.y) / grid.y)), least, large - 1.0)
		room = _room_at(run, cell, box.x, rooms)
		if _inside(room, box):
			break
		large = cell
	while large - cell > 1.5:
		var middle: float = floorf((cell + large) * 0.5)
		var tried: Rect2 = _room_at(run, middle, box.x, rooms)
		if _inside(tried, box):
			cell = middle
			room = tried
		else:
			large = middle
	return {"cell": cell, "room": room, "fits": _inside(room, box)}


## room_of(), kept in `rooms`: the pictures of the run (_FRAMES), what each
## needs at a cell (by the cell, a float), and the room at a cell and a width
## (a Vector2). Only the names of combos depend on the width, and only where
## it is less than theirs: every wider box shares one room, and another width
## draws up no picture again.
static func _room_at(run: TutorialDemo, cell: float, width: float, rooms: Dictionary) -> Rect2:
	if not rooms.has(_FRAMES):
		var frames: Array[TutorialDemo.Frame] = []
		for beat: TutorialDemo.Beat in run.beats:
			frames.append(run.frame(beat.index))
		rooms[_FRAMES] = frames
		rooms[_NAMES] = _combo_names(frames)
	var widest: float = 0.0
	for text: String in rooms[_NAMES] as PackedStringArray:
		widest = maxf(widest, text_box(text, _combo_px(label_px(cell))).x)
	var key: Vector2 = Vector2(cell, minf(width, widest))
	if rooms.has(key):
		return rooms[key]
	if not rooms.has(cell):
		var settled: Array[Dictionary] = []
		for picture: TutorialDemo.Frame in rooms[_FRAMES]:
			settled.append(_settle(run, picture, cell))
		rooms[cell] = settled
	var room: Rect2 = Rect2(Vector2.ZERO, Vector2(run.level.grid_size) * cell).grow(RIM)
	for picture: Dictionary in rooms[cell]:
		room = room.merge(picture["room"])
		for combo: Dictionary in _combos_of(picture, width):
			room = room.merge(combo["rect"])
	rooms[key] = room
	return room


## The names of the combos in any of the pictures `frames`.
static func _combo_names(frames: Array[TutorialDemo.Frame]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for picture: TutorialDemo.Frame in frames:
		for label: Dictionary in picture.labels:
			if label["kind"] == &"combo" and not out.has(label["text"]):
				out.append(label["text"])
	return out


static func _inside(room: Rect2, box: Vector2) -> bool:
	return room.size.x <= box.x + 0.01 and room.size.y <= box.y + 0.01


# ----------------------------------------------------------------------------
# C6: one verdict for an Observer
# ----------------------------------------------------------------------------

static func _need(picture: TutorialDemo.Frame, collector: LevelData.CollectorDef) -> int:
	return collector.required + (picture.waiting[collector.index] if collector.index < picture.waiting.size() else 0)


static func _got(picture: TutorialDemo.Frame, index: int) -> int:
	return picture.delivered[index] if index < picture.delivered.size() else 0


## [{pos, is: VERDICT_*, delivered, need}] for every Observer that has a sign
## at the end of `picture`; one that is still short has none.
static func verdicts(run: TutorialDemo, picture: TutorialDemo.Frame) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var turned_away: Dictionary = {}
	for end: Dictionary in picture.ends:
		if end["kind"] == TutorialDemo.END_LOST:
			turned_away[end["pos"]] = true
	var won: bool = true
	for collector: LevelData.CollectorDef in run.level.collectors:
		won = won and GameTypes.zone_state(_got(picture, collector.index), _need(picture, collector)) == GameTypes.ZONE_EXACT
	for collector: LevelData.CollectorDef in run.level.collectors:
		var need: int = _need(picture, collector)
		var got: int = _got(picture, collector.index)
		var sign_is: StringName = &""
		if turned_away.has(collector.pos) and not won:
			sign_is = VERDICT_CROSS
		else:
			match GameTypes.zone_state(got, need):
				GameTypes.ZONE_EXACT:
					sign_is = VERDICT_TICK
				GameTypes.ZONE_OVER:
					sign_is = VERDICT_OVER
		if sign_is != &"":
			out.append({"pos": collector.pos, "is": sign_is, "delivered": got, "need": need})
	return out


# ----------------------------------------------------------------------------
# C5: the piece the step is about
# ----------------------------------------------------------------------------

## The cells of the pieces the step placed, turned or moved, as they stand on
## `beat`: those of the last beat (up to `beat`) that shows an action, else
## the pieces that differ from the picture of the step before (`before`, null
## for none) on the same board. A piece that was taken off is not in it.
static func touched_cells(run: TutorialDemo, beat: int, before: TutorialDemo) -> Array[Vector2i]:
	var last: int = beat if beat >= 0 else run.beats.size() - 1
	var stands: Dictionary = {}
	for entry: Dictionary in run.beats[last].layout:
		stands[entry["pos"]] = entry
	var out: Array[Vector2i] = []
	for index: int in range(last, -1, -1):
		if run.beats[index].actions.is_empty():
			continue
		for action: Dictionary in run.beats[index].actions:
			var cell: Vector2i = action["cell"]
			if action["op"] != "remove" and stands.has(cell) and not out.has(cell):
				out.append(cell)
		return out
	if before == null or before.beats.is_empty() or not _same_board(run, before):
		return out
	var was: Dictionary = {}
	for entry: Dictionary in before.beats[before.beats.size() - 1].layout:
		was[entry["pos"]] = entry
	for entry: Dictionary in run.beats[last].layout:
		var cell: Vector2i = entry["pos"]
		if not was.has(cell) or was[cell]["type"] != entry["type"] or was[cell]["dir"] != entry["dir"]:
			out.append(cell)
	return out


## The operators that act on the last wave, in the order they do: [{cell,
## type, step (of the cascade), turned (it only turned particles)}].
static func acting(run: TutorialDemo) -> Array[Dictionary]:
	return _acting_on(run.beats[run.beats.size() - 1]) if not run.beats.is_empty() else ([] as Array[Dictionary])


static func _acting_on(beat: TutorialDemo.Beat) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if beat.result == null:
		return out
	var types: Dictionary = {}
	for entry: Dictionary in beat.layout:
		types[entry["pos"]] = entry["type"]
	var index_of: Dictionary = {}
	for step: int in beat.result.steps.size():
		for event: Dictionary in beat.result.steps[step]:
			var cell: Variant = event.get("pos")
			if event["t"] != &"operate" or not types.has(cell):
				continue
			if not index_of.has(cell):
				index_of[cell] = out.size()
				out.append({"cell": cell, "type": types[cell], "step": step, "turned": true})
			if event["kind"] != GameTypes.KIND_PASS:
				out[index_of[cell]]["turned"] = false
	return out


## The pieces of `type` that a caption with one word for them means, of those
## in `pieces` (acting()): all that act alike, and one that merges, copies,
## splits or refines before one that only turned a particle.
static func _meant(pieces: Array[Dictionary], type: int) -> Array[Vector2i]:
	var busy: Array[Vector2i] = []
	var turning: Array[Vector2i] = []
	for piece: Dictionary in pieces:
		if piece["type"] == type:
			(turning if bool(piece["turned"]) else busy).append(piece["cell"])
	return turning if busy.is_empty() else busy


## The pieces that get a frame on `beat`: [{cell, type, kind (the caption's
## word for it, &"" when the caption names no operator), nth}]. `kinds` are the
## marks of the shown caption, one per word (caption_kinds()). Pieces that act
## first in the same step of the cascade are framed together (level 54: four
## Prisms).
##   - Every operator the caption names has one. Where the step shows an
##     action, the piece of that type it placed, turned or moved. Else every
##     piece of that type that acts ("Two Kin make a corner", "Give each stream
##     its own Kin") or that is new since the step before. Where none acts, the
##     first to act in an earlier wave, else the first on the board.
##   - A type named twice ("One Kin turns, the next Kin joins") marks two
##     pieces, in the order they act; `nth` is the number of the word a frame
##     comes up with.
##   - A caption that names no operator marks the pieces the step touched, or
##     the one that acts first. Where neither is there, the step is about the
##     stream ("The next wave comes from elsewhere") and nothing is framed.
static func subjects(run: TutorialDemo, beat: int, kinds: Array[StringName], before: TutorialDemo) -> Array[Dictionary]:
	var last: int = beat if beat >= 0 else run.beats.size() - 1
	var out: Array[Dictionary] = []
	if run.beats.is_empty() or run.beats[last].layout.is_empty():
		return out
	var type_of: Dictionary = {}
	var cells: Array[Vector2i] = []
	for entry: Dictionary in run.beats[last].layout:
		type_of[entry["pos"]] = entry["type"]
		cells.append(entry["pos"])
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var touched: Array[Vector2i] = touched_cells(run, last, before)
	var shows_action: bool = _shows_action(run, last)
	var pieces: Array[Dictionary] = acting(run)
	var words: Dictionary = {}
	for kind: StringName in kinds:
		if GameTypes.OP_TYPE_KEYS.has(String(kind)):
			words[kind] = int(words.get(kind, 0)) + 1
	var named: bool = false
	for kind: StringName in words:
		var type: int = GameTypes.OP_TYPE_KEYS.find(String(kind))
		if not type_of.values().has(type):
			continue
		named = true
		var wanted: int = words[kind]
		# The best answers first; as many of them get a frame as the caption
		# has words, or more where one word means more.
		var ranked: Array[Vector2i] = []
		for cell: Vector2i in touched:
			if type_of[cell] == type:
				ranked.append(cell)
		var frames: int = maxi(wanted, ranked.size())
		var one_shown: bool = shows_action and not ranked.is_empty()
		if wanted > 1:
			for piece: Dictionary in pieces:
				if piece["type"] == type and not ranked.has(piece["cell"]):
					ranked.append(piece["cell"])
		else:
			for cell: Vector2i in _meant(pieces, type):
				if not ranked.has(cell):
					ranked.append(cell)
			if not one_shown:
				frames = maxi(wanted, ranked.size())
		for index: int in range(run.beats.size() - 2, -1, -1):
			for cell: Vector2i in _meant(_acting_on(run.beats[index]), type):
				if type_of.get(cell, -1) == type and not ranked.has(cell):
					ranked.append(cell)
		for cell: Vector2i in cells:
			if type_of[cell] == type and not ranked.has(cell):
				ranked.append(cell)
		for nth: int in mini(frames, ranked.size()):
			out.append({"cell": ranked[nth], "type": type, "kind": kind, "nth": mini(nth, wanted - 1)})
	if named:
		return out
	if touched.is_empty():
		for piece: Dictionary in pieces:
			if piece["step"] == pieces[0]["step"]:
				touched.append(piece["cell"])
	for cell: Vector2i in touched:
		out.append({"cell": cell, "type": type_of[cell], "kind": &"", "nth": 0})
	return out


## Whether a beat up to `last` shows something being placed, turned, moved or
## taken off.
static func _shows_action(run: TutorialDemo, last: int) -> bool:
	for index: int in last + 1:
		if not run.beats[index].actions.is_empty():
			return true
	return false


## The kinds of a caption's marked words, in order, one per word (key caps
## left out).
static func caption_kinds(words: Array[TutorialData.Word]) -> Array[StringName]:
	var out: Array[StringName] = []
	for word: TutorialData.Word in words:
		if word.kind != &"" and word.kind != TutorialData.WORD_KEY:
			out.append(word.kind)
	return out


static func _same_board(a: TutorialDemo, b: TutorialDemo) -> bool:
	return a.level.grid_size == b.level.grid_size and _board_cells(a) == _board_cells(b)


# ----------------------------------------------------------------------------
# Waiting marks
# ----------------------------------------------------------------------------

## The numbers a waiting Observer asked for, one after the other, from the
## leading edge: "2 > 3 > 2" says "unfed: one more, fed: one back". `trail`:
## TutorialDemo.Frame.waiting_trail. Parts, each {is, rect, px}: &"number"
## (with `text`), &"mark" (one per waiting mark, after its number, as beside
## the board's count), &"arrow" to the next number. Positions from (0, 0).
static func trail_parts(required: int, trail: PackedInt32Array, px: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tall: float = text_box("0", px).y
	var mark: float = ceilf(float(px) * 0.62)
	var arrow: float = ceilf(float(px) * 0.55)
	var gap: float = ceilf(float(px) * 0.2)
	var x: float = gap
	for i: int in trail.size():
		var text: String = str(required + trail[i])
		var wide: float = text_box(text, px).x
		out.append({"is": &"number", "text": text, "px": px, "raised": trail[i] > 0, "rect": Rect2(x, 0.0, wide, tall)})
		x += wide
		for k: int in trail[i]:
			out.append({"is": &"mark", "px": px, "rect": Rect2(x + 1.0, (tall - mark) * 0.5, mark, mark)})
			x += mark + 1.0
		if i < trail.size() - 1:
			out.append({"is": &"arrow", "px": px, "rect": Rect2(x + gap, (tall - arrow) * 0.5, arrow, arrow)})
			x += arrow + 2.0 * gap
	return out


## The box of trail_parts().
static func trail_box(parts: Array[Dictionary], px: int) -> Vector2:
	return Vector2((parts[-1]["rect"] as Rect2).end.x + ceilf(float(px) * 0.2), text_box("0", px).y) if not parts.is_empty() else Vector2.ZERO


# ----------------------------------------------------------------------------
# Internals: pieces, beads, counts
# ----------------------------------------------------------------------------

static func _center(pos: Vector2i, cell: float) -> Vector2:
	return (Vector2(pos) + Vector2(0.5, 0.5)) * cell


static func _square(pos: Vector2i, cell: float) -> Rect2:
	return Rect2(Vector2(pos) * cell, Vector2(cell, cell))


static func _centred(at: Vector2, extent: Vector2) -> Rect2:
	return Rect2(at - extent * 0.5, extent)


## The cells of Emitters, Observers and Barriers.
static func _board_cells(run: TutorialDemo) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for source: LevelData.SourceDef in run.level.sources:
		out.append(source.pos)
	for collector: LevelData.CollectorDef in run.level.collectors:
		out.append(collector.pos)
	for wall: Vector2i in run.level.walls:
		out.append(wall)
	return out


static func _pill(entry: Dictionary, cell: float) -> Rect2:
	var dir: Vector2i = entry["dir"]
	var along: float = cell * OperatorView.PILL_LENGTH
	var across: float = cell * OperatorView.PILL_WIDTH
	return _centred(_center(entry["pos"], cell), Vector2(along, across) if dir.x != 0 else Vector2(across, along))


## The pieces that were turned (and not placed: a new piece has its frame),
## those taken off, and the moves, of the beat's shown actions.
static func _read_actions(picture: TutorialDemo.Frame, turned: Array[Vector2i], gone: Array[Vector2i], moves: Array[Dictionary]) -> void:
	var placed: Dictionary = {}
	for action: Dictionary in picture.actions:
		var cell: Vector2i = action["cell"]
		match action["op"]:
			"place":
				placed[cell] = true
				gone.erase(cell)
			"rotate":
				if not placed.has(cell) and not turned.has(cell):
					turned.append(cell)
			"move":
				moves.append({"from": action["from"], "to": cell})
			"remove":
				turned.erase(cell)
				if not gone.has(cell):
					gone.append(cell)


## Where particles were lost: one cross per place. Outside the grid it stands
## beside the edge the particle left by; on a Barrier at the side it came from.
static func _lost_marks(run: TutorialDemo, picture: TutorialDemo.Frame, cell: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var size: Vector2i = run.level.grid_size
	var pixels: Vector2 = Vector2(size) * cell
	var observers: Dictionary = {}
	for collector: LevelData.CollectorDef in run.level.collectors:
		observers[collector.pos] = true
	var seen: Dictionary = {}
	for end: Dictionary in picture.ends:
		var pos: Vector2i = end["pos"]
		if end["kind"] != TutorialDemo.END_LOST or observers.has(pos) or seen.has(pos):
			continue
		seen[pos] = true
		var arm: float = clampf(cell * 0.15, 6.0, 14.0)
		var at: Vector2 = _center(pos, cell)
		var side: Vector2i = Vector2i.ZERO
		if pos.x < 0:
			side = Vector2i.LEFT
			at.x = -(RIM + 2.0 + arm)
		elif pos.x >= size.x:
			side = Vector2i.RIGHT
			at.x = pixels.x + RIM + 2.0 + arm
		elif pos.y < 0:
			side = Vector2i.UP
			at.y = -(RIM + 2.0 + arm)
		elif pos.y >= size.y:
			side = Vector2i.DOWN
			at.y = pixels.y + RIM + 2.0 + arm
		else:
			for segment: Dictionary in picture.segments:
				if segment["to"] == pos:
					var from: Vector2i = segment["from"]
					at -= Vector2((pos - from).sign()) * (cell * 0.5 - arm - 2.0)
					break
		out.append({"pos": pos, "at": at, "arm": arm, "side": side})
	return out


## The beads and their counts. A bead that would lie on a piece is left out.
static func _beads(picture: TutorialDemo.Frame, cell: float, grid: Rect2, pieces: Array[Rect2], taken: Array[Rect2], px: int) -> Array[Dictionary]:
	var spots: Array[Vector2] = []
	var sharing: Dictionary = {}
	for ghost: Dictionary in picture.ghosts:
		var spot: Vector2 = ghost["at"]
		if not sharing.has(spot):
			sharing[spot] = [] as Array[Dictionary]
			spots.append(spot)
		(sharing[spot] as Array[Dictionary]).append(ghost)
	var groups: Array = []
	for spot: Vector2 in spots:
		groups.append(_bead_group(sharing[spot], spot, cell, 1.0, grid, pieces))
	var out: Array[Dictionary] = []
	for index: int in groups.size():
		# Everything the counts of this group keep off, but its own beads.
		var off: Array[Rect2] = taken.duplicate()
		for other: int in groups.size():
			if other != index:
				for bead: Dictionary in groups[other]:
					off.append(_circle(bead))
		var best: Array[Dictionary] = groups[index]
		var found: bool = false
		for inside: bool in [true, false]:
			for shrink: float in SHRINK_STEPS:
				var tried: Array[Dictionary] = best if shrink == 1.0 else _bead_group(sharing[spots[index]], spots[index], cell, shrink, grid, pieces)
				if _place_counts(tried, cell, grid, off, px, inside):
					best = tried
					found = true
					break
			if found:
				break
		if not found:
			_place_counts(best, cell, grid, off, px, false)
		for bead: Dictionary in best:
			out.append(bead)
			taken.append(_circle(bead))
			if (bead["count_rect"] as Rect2).has_area():
				taken.append(bead["count_rect"])
	return out


static func _circle(bead: Dictionary) -> Rect2:
	var radius: float = bead["radius"]
	return _centred(bead["at"], Vector2(radius, radius) * 2.0)


## The beads of one cell on their travel line (StackLine), a line's lead last.
static func _bead_group(group: Array[Dictionary], spot: Vector2, cell: float, shrink: float, grid: Rect2, pieces: Array[Rect2]) -> Array[Dictionary]:
	var dirs: Array[Vector2i] = []
	var densities: Array[int] = []
	for ghost: Dictionary in group:
		dirs.append(ghost["dir"])
		densities.append(ghost["density"])
	var bead_scale: float = StackLine.fit_scale(dirs, densities, cell, BEAD_SCALE * shrink * ParticleSpawner.stack_scale(group.size()).x)
	var slots: Array[Dictionary] = StackLine.slots(dirs, densities, cell, bead_scale)
	var by_order: Array[int] = []
	by_order.resize(group.size())
	for index: int in group.size():
		by_order[int(slots[index]["order"])] = index
	var out: Array[Dictionary] = []
	for index: int in by_order:
		var ghost: Dictionary = group[index]
		var density: int = ghost["density"]
		var radius: float = Particle.radius_for(density, cell) * bead_scale
		var at: Vector2 = spot * cell + (slots[index]["offset"] as Vector2)
		at = at.clamp(grid.position + Vector2(radius, radius), grid.end - Vector2(radius, radius))
		if _hits(_centred(at, Vector2(radius, radius) * 2.0), pieces):
			continue
		out.append({
			"at": at, "radius": radius, "type": ghost["type"], "density": density, "state": ghost["state"],
			"dir": ghost["dir"], "digit": slots[index]["digit"], "count": ghost["count"], "count_rect": _NO_RECT, "px": 0,
		})
	return out


## Gives every bead of `group` that stands for more than one particle a place
## for its "x3". True when all of them have one.
static func _place_counts(group: Array[Dictionary], cell: float, grid: Rect2, off: Array[Rect2], px: int, inside: bool) -> bool:
	var solid: Array[Rect2] = off.duplicate()
	for bead: Dictionary in group:
		solid.append(_circle(bead))
	var all: bool = true
	for bead: Dictionary in group:
		bead["count_rect"] = _NO_RECT
		bead["px"] = px
		if int(bead["count"]) < 2:
			continue
		var box: Vector2 = text_box("x%d" % bead["count"], px)
		var at: Vector2 = bead["at"]
		var reach: float = float(bead["radius"]) + 1.0
		var under: Vector2 = Vector2(0.0, reach + box.y * 0.5)
		var right: Vector2 = Vector2(reach + box.x * 0.5, 0.0)
		var corner: Vector2 = Vector2(reach * 0.72 + box.x * 0.5, reach * 0.72 + box.y * 0.5)
		var sideways: bool = (bead["dir"] as Vector2i).x != 0
		var places: Array[Vector2] = [right, -right, under, -under]
		if sideways:
			places = [under, -under, right, -right]
		for x: float in [1.0, -1.0]:
			for y: float in [1.0, -1.0]:
				places.append(corner * Vector2(x, y))
		var found: bool = false
		for place: Vector2 in places:
			var rect: Rect2 = _centred(at + place, box)
			if inside and not grid.grow(RIM - 1.0).encloses(rect):
				continue
			if not _hits(rect, solid):
				bead["count_rect"] = rect
				solid.append(rect)
				found = true
				break
		all = all and found
	return all


# ----------------------------------------------------------------------------
# Internals: words
# ----------------------------------------------------------------------------

## A word's box with WORD_AIR at both ends: what the next word keeps off.
static func _with_air(word: Rect2) -> Rect2:
	return word.grow_individual(WORD_AIR, 0.0, WORD_AIR, 0.0)


static func _hits(rect: Rect2, others: Array[Rect2]) -> bool:
	for other: Rect2 in others:
		if other.has_area() and rect.intersects(other):
			return true
	return false


static func _others(squares: Array[Vector2i], own: Vector2i, cell: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for pos: Vector2i in squares:
		if pos != own:
			out.append(_square(pos, cell))
	return out


## The cells beside both `own` and another of `cells`: a word there could be
## the word of either.
static func _between(cells: Array[Vector2i], own: Vector2i, cell: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for side: Vector2i in SIDES:
		var beside: Vector2i = own + side
		for other: Vector2i in cells:
			if other != own and other != beside and absi(other.x - beside.x) + absi(other.y - beside.y) == 1:
				out.append(_square(beside, cell))
				break
	return out


## How far apart two boxes are (0 when they touch).
static func distance(a: Rect2, b: Rect2) -> float:
	var x: float = maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var y: float = maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return Vector2(x, y).length()


## The places of the operators' `words` (labels of the picture), one after
## the other: {labels, left_out, taken (`taken` with the words), open (`open`
## and the strips beside it that they stand in)}. `worded`: the operators that
## have a word, `squares`: every operator's cell.
static func _place_words(words: Array[Dictionary], worded: Array[Vector2i], squares: Array[Vector2i], px: int, cell: float, grid: Rect2, open: Rect2, taken: Array[Rect2], streams: Array[Rect2]) -> Dictionary:
	var labels: Array[Dictionary] = []
	var left_out: PackedStringArray = PackedStringArray()
	var covered: Array[Rect2] = taken.duplicate()
	var opened: Rect2 = open
	for label: Dictionary in words:
		var own: Vector2i = label["pos"]
		var text: String = label["text"]
		var place: Rect2 = _place(text_box(text, px), _square(own, cell), cell, grid, open, covered, streams, _others(squares, own, cell), _between(worded, own, cell))
		if not place.has_area():
			left_out.append(text)
			continue
		covered.append(_with_air(place))
		opened = opened.merge(place)
		labels.append({"pos": own, "text": text, "kind": label["kind"], "bad": label["bad"], "px": px, "rect": place})
	return {"labels": labels, "left_out": left_out, "taken": covered, "open": opened}


## A free place for a word of `box` beside the cell `home`, or an empty box.
## THE RULES in the header give the order; `open` is the grid with the strips
## beside it that other words have opened. `sides_first`: right and left of
## the cell before above and below (a row of numbers).
static func _place(box: Vector2, home: Rect2, cell: float, grid: Rect2, open: Rect2, taken: Array[Rect2], streams: Array[Rect2], others: Array[Rect2], between: Array[Rect2], sides_first: bool = false) -> Rect2:
	var free: Array[Rect2] = []
	var doubtful: Array[Rect2] = []
	for rect: Rect2 in _places(box, home, cell, grid, sides_first):
		if _hits(rect, taken):
			continue
		var own: float = distance(rect, home)
		var beside: bool = absf(rect.get_center().x - home.get_center().x) > cell * 0.5 + 0.01
		var nearest: float = INF
		for other: Rect2 in others:
			nearest = minf(nearest, distance(rect, other))
		if nearest < own - 0.5:
			continue
		var in_doubt: bool = nearest < own + cell * IN_DOUBT
		for square: Rect2 in between:
			in_doubt = in_doubt or square.has_point(rect.get_center())
		(doubtful if beside and in_doubt else free).append(rect)
	for places: Array[Rect2] in [free, doubtful] as Array[Array]:
		for run: int in 4:
			var inside: bool = run == 0 or run == 2
			var clear_of_ways: bool = run < 2
			for rect: Rect2 in places:
				if inside and not open.grow(0.01).encloses(rect):
					continue
				if not clear_of_ways or not _hits(rect, streams):
					return rect
	return _NO_RECT


## The places tried for a word of `box` beside `home`, the best first: the
## middle of a side (above, below, right, left; `sides_first`: right, left,
## above, below), then slid along each side as long as half of the word (or of
## the side) is still beside the cell.
static func _places(box: Vector2, home: Rect2, cell: float, grid: Rect2, sides_first: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var middle: Vector2 = home.get_center()
	var slack_x: float = (box.x + home.size.x) * 0.5 - minf(box.x, home.size.x) * 0.5
	var slack_y: float = (box.y + home.size.y) * 0.5 - minf(box.y, home.size.y) * 0.5
	# Outside the grid a word keeps off the plate's rim.
	var above: float = home.position.y - GAP - box.y
	if above < grid.position.y:
		above = minf(above, grid.position.y - RIM - 1.0 - box.y)
	var below: float = home.end.y + GAP
	if below + box.y > grid.end.y:
		below = maxf(below, grid.end.y + RIM + 1.0)
	var right: float = home.end.x + GAP
	if right + box.x > grid.end.x and home.end.x >= grid.end.x - 0.5:
		right = maxf(right, grid.end.x + RIM + 1.0)
	var left: float = home.position.x - GAP - box.x
	if left < grid.position.x and home.position.x <= grid.position.x + 0.5:
		left = minf(left, grid.position.x - RIM - 1.0 - box.x)
	for slides: Array[float] in [[0.0] as Array[float], [0.12, -0.12, 0.25, -0.25, 0.37, -0.37, 0.5, -0.5] as Array[float]] as Array[Array]:
		var over: Array[Rect2] = []
		for y: float in [above, below]:
			for slide: float in slides:
				if absf(slide * cell) <= slack_x + 0.01:
					over.append(Rect2(Vector2(middle.x - box.x * 0.5 + slide * cell, y), box))
		var beside: Array[Rect2] = []
		for x: float in [right, left]:
			for slide: float in slides:
				if absf(slide * cell) <= slack_y + 0.01:
					beside.append(Rect2(Vector2(x, middle.y - box.y * 0.5 + slide * cell), box))
		for places: Array[Rect2] in ([beside, over] if sides_first else [over, beside]) as Array[Array]:
			out.append_array(places)
	return out


## The place of "lost" at a cross: beside it where the particle left through
## the top or the bottom (one line of room), under or over it at the sides,
## beside the cell it came from at a Barrier. GAP free pixels from its arms,
## whose strokes reach one of them out.
static func _lost_word(box: Vector2, mark: Dictionary, cell: float, grid: Rect2, taken: Array[Rect2], streams: Array[Rect2]) -> Rect2:
	var at: Vector2 = mark["at"]
	var arm: float = mark["arm"]
	var side: Vector2i = mark["side"]
	var places: Array[Rect2] = []
	if side.y != 0:
		var y: float = at.y - box.y * 0.5
		if side.y < 0:
			y = minf(y, grid.position.y - RIM - 1.0 - box.y)
		else:
			y = maxf(y, grid.end.y + RIM + 1.0)
		places.append(Rect2(Vector2(at.x + arm + GAP, y), box))
		places.append(Rect2(Vector2(at.x - arm - GAP - box.x, y), box))
	elif side.x != 0:
		var x: float = at.x - box.x * 0.5
		if side.x > 0:
			x = maxf(x, grid.end.x + RIM + 1.0)
		else:
			x = minf(x, grid.position.x - RIM - 1.0 - box.x)
		places.append(Rect2(Vector2(x, at.y + arm + GAP), box))
		places.append(Rect2(Vector2(x, at.y - arm - GAP - box.y), box))
	else:
		places = _places(box, _centred(at, Vector2(arm, arm) * 2.0), cell, grid)
	for clear_of_ways: bool in [true, false]:
		for rect: Rect2 in places:
			if not _hits(rect, taken) and not (clear_of_ways and _hits(rect, streams)):
				return rect
	return _NO_RECT


## The full size of a combo's name where the other words have `px`.
static func _combo_px(px: int) -> int:
	return maxi(px, ThemePalette.font_size(COMBO_PX))


## The combos' names, each on its own line from `top` down, in the middle of
## the grid.
static func _combo_lines(names: Array[Dictionary], px: int, width: float, grid: Rect2, top: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: PackedStringArray = PackedStringArray()
	for entry: Dictionary in names:
		var text: String = entry["text"]
		if seen.has(text):
			continue
		seen.append(text)
		var size: int = _combo_px(px)
		while size > UiStyle.MIN_TEXT_PX and text_box(text, size).x > width:
			size -= 1
		var lines: PackedStringArray = PackedStringArray([text]) if text_box(text, size).x <= width else broken(text, size, width)
		for line: String in lines:
			var box: Vector2 = text_box(line, size)
			out.append({"text": line, "px": size, "rect": Rect2(Vector2(grid.get_center().x - box.x * 0.5, top), box)})
			top += box.y + 3.0
	return out


## `text` broken after its hyphens and at its spaces into lines of at most
## `width` px (a single part that is wider stays whole).
static func broken(text: String, px: int, width: float) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var part: String = ""
	for index: int in text.length():
		part += text[index]
		if text[index] == "-" or text[index] == " ":
			parts.append(part)
			part = ""
	if not part.is_empty():
		parts.append(part)
	var lines: PackedStringArray = PackedStringArray()
	var line: String = ""
	for piece: String in parts:
		if not line.is_empty() and text_box((line + piece).strip_edges(), px).x > width:
			lines.append(line.strip_edges())
			line = ""
		line += piece
	if not line.strip_edges().is_empty():
		lines.append(line.strip_edges())
	return lines


# ----------------------------------------------------------------------------
# Internals: the ways
# ----------------------------------------------------------------------------

## The hops of a picture as straight runs of one particle type in one
## direction: [{type, dir, axis (0 sideways, 1 up and down), line (the middle
## of the row or column, moved aside where two runs share it), from, to (along
## the axis)}].
static func _runs(picture: TutorialDemo.Frame, cell: float, grid: Rect2, lost: Array[Dictionary]) -> Array[Dictionary]:
	var hops: Dictionary = {}
	for segment: Dictionary in picture.segments:
		var from: Vector2i = segment["from"]
		var to: Vector2i = segment["to"]
		var dir: Vector2i = to - from
		var axis: int = 0 if dir.x != 0 else 1
		var line: int = from.y if axis == 0 else from.x
		var key: String = "%d|%d|%s|%d" % [axis, line, dir, segment["type"]]
		if not hops.has(key):
			hops[key] = {"axis": axis, "line": line, "dir": dir, "type": segment["type"], "at": [] as Array[int]}
		(hops[key]["at"] as Array[int]).append(from.x if axis == 0 else from.y)
	var out: Array[Dictionary] = []
	for key: String in hops:
		var group: Dictionary = hops[key]
		var axis: int = group["axis"]
		var dir: Vector2i = group["dir"]
		var step: int = dir.x + dir.y
		var at: Array[int] = group["at"]
		at.sort()
		if step < 0:
			at.reverse()
		var start: int = at[0]
		var before: int = at[0]
		for index: int in range(1, at.size() + 1):
			if index < at.size() and at[index] == before + step:
				before = at[index]
				continue
			out.append({
				"type": group["type"], "dir": dir, "axis": axis, "row": group["line"],
				"line": (float(group["line"]) + 0.5) * cell,
				"from": (float(start) + 0.5) * cell, "to": (float(before + step) + 0.5) * cell,
			})
			if index < at.size():
				start = at[index]
				before = at[index]
	# A run that leaves the grid ends at the plate's edge, before the cross.
	var length: Vector2 = grid.size
	for way: Dictionary in out:
		var end: float = length.x if int(way["axis"]) == 0 else length.y
		way["to"] = clampf(way["to"], -RIM + 1.0, end + RIM - 1.0)
		for mark: Dictionary in lost:
			if mark["side"] != Vector2i.ZERO:
				continue
			var at_mark: Vector2 = mark["at"]
			var along: float = at_mark.x if int(way["axis"]) == 0 else at_mark.y
			var across: float = at_mark.y if int(way["axis"]) == 0 else at_mark.x
			var towards: float = float((way["dir"] as Vector2i).x + (way["dir"] as Vector2i).y)
			if absf(across - float(way["line"])) < 1.0 and absf(float(way["to"]) - along) < cell:
				way["to"] = along - towards * (float(mark["arm"]) + 1.0)
	# Side by side where two runs share a line.
	var shift: float = maxf(4.0, cell * LANE_CELLS)
	var lanes: Array[Dictionary] = []
	for way: Dictionary in out:
		var share: int = 0
		var lane: int = 0
		var passed: bool = false
		for other: Dictionary in out:
			if is_same(other, way):
				passed = true
				continue
			if other["axis"] != way["axis"] or other["row"] != way["row"]:
				continue
			var low: float = maxf(minf(way["from"], way["to"]), minf(other["from"], other["to"]))
			var high: float = minf(maxf(way["from"], way["to"]), maxf(other["from"], other["to"]))
			if high - low < 1.0:
				continue
			share += 1
			if not passed:
				lane += 1
		lanes.append({"way": way, "by": (float(lane) - float(share) * 0.5) * shift})
	for entry: Dictionary in lanes:
		entry["way"]["line"] = float(entry["way"]["line"]) + float(entry["by"])
	return out


static func _way_half(cell: float) -> float:
	return maxf(WAY_HALF_LEAST, cell * WAY_HALF_CELLS)


## The box of a run's line and arrow heads.
static func _band(way: Dictionary, cell: float) -> Rect2:
	var half: float = _way_half(cell)
	var low: float = minf(way["from"], way["to"])
	var high: float = maxf(way["from"], way["to"])
	var line: float = way["line"]
	if int(way["axis"]) == 0:
		return Rect2(low, line - half, high - low, half * 2.0)
	return Rect2(line - half, low, half * 2.0, high - low)


## The stretches of `runs` that `cuts` leave free, each with the tips of its
## arrow heads: one at its end, and on a long stretch one in the middle.
static func _ways(runs: Array[Dictionary], cuts: Array[Rect2], cell: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var half: float = _way_half(cell)
	for way: Dictionary in runs:
		var sideways: bool = int(way["axis"]) == 0
		var line: float = way["line"]
		var low: float = minf(way["from"], way["to"])
		var high: float = maxf(way["from"], way["to"])
		var free: Array[Vector2] = [Vector2(low, high)]
		for cut: Rect2 in cuts:
			if not cut.has_area():
				continue
			var near: float = cut.position.y if sideways else cut.position.x
			var far: float = cut.end.y if sideways else cut.end.x
			if line + half <= near or line - half >= far:
				continue
			var from: float = (cut.position.x if sideways else cut.position.y) - WAY_GAP
			var to: float = (cut.end.x if sideways else cut.end.y) + WAY_GAP
			var kept: Array[Vector2] = []
			for piece: Vector2 in free:
				if to <= piece.x or from >= piece.y:
					kept.append(piece)
					continue
				if from > piece.x:
					kept.append(Vector2(piece.x, from))
				if to < piece.y:
					kept.append(Vector2(to, piece.y))
			free = kept
		var dir: Vector2i = way["dir"]
		var forward: bool = dir.x + dir.y > 0
		for piece: Vector2 in free:
			var length: float = piece.y - piece.x
			if length < WAY_LEAST:
				continue
			var start: float = piece.x if forward else piece.y
			var end: float = piece.y if forward else piece.x
			var heads: Array[Vector2] = []
			if length >= maxf(9.0, cell * 0.26):
				heads.append(_on(sideways, line, end))
			if length >= cell * 1.7:
				heads.append(_on(sideways, line, (start + end) * 0.5))
			out.append({"from": _on(sideways, line, start), "to": _on(sideways, line, end), "type": way["type"], "dir": dir, "heads": heads})
	return out


static func _on(sideways: bool, line: float, along: float) -> Vector2:
	return Vector2(along, line) if sideways else Vector2(line, along)


## The way of a moved piece's arrow, its tail and its tip: the arrow the board
## draws for a move (BoardMarks, THE MOVE ARROW), beside the pieces, from a
## side of the cell it left to the same side of the one it stands in. `taken`
## is all it keeps off: pieces, counts, crosses, ticks, badges and beads;
## `runs` are the particles' ways (_runs()), none of which it runs along. It
## stays inside the plate's rim. Empty when neither side is free.
static func move_path(from: Vector2i, to: Vector2i, taken: Array[Rect2], runs: Array[Dictionary], cell: float, grid: Rect2) -> PackedVector2Array:
	var lines: Array[PackedVector2Array] = []
	for way: Dictionary in runs:
		var sideways: bool = int(way["axis"]) == 0
		lines.append(PackedVector2Array([_on(sideways, way["line"], way["from"]), _on(sideways, way["line"], way["to"])]))
	var inside: Rect2 = grid.grow(RIM - 1.0)
	var free: Callable = func(box: Rect2) -> bool: return inside.encloses(box) and not _hits(box, taken)
	# Its frame stands inside the edge of its cell (tutorial_stage.gd frames()).
	return BoardMarks.move_arrow(from, to, cell, cell * 0.5, free, lines)
