extends RefCounted
## BannerPlace: where the board screen's two plates stand (pure: rectangles
## in, rectangles out; no scene tree, no autoload; spec 15.34, phone audit
## 2026-12-22 G4). game_board.gd (_place_banner(), _place_flash_label())
## asks it at every layout and whenever a plate shows.
##
##     const BannerPlace := preload("res://src/ui/banner_place.gd")
##     var places: Array[BannerPlace.Room] = BannerPlace.rooms(plan, window, grid)
##     var form: Dictionary = BannerPlace.fit(parts, places, over, sizes, good, pad, width_of, line_of)
##     var spot: Dictionary = BannerPlace.plate(plate_sizes, window, board, keep_off)
##
## THE WAVE BANNER ("Wave 1: +170   PERFECT WAVE", and a combo's) stands
## over the header while the next wave is planned: never over a cell, never
## out of the window. rooms() lists the places free of the grid: stacked the
## whole header, and what is under the grid; in wings the strip over the grid
## between the wings, the leading wing's side of the board, the strip under
## the grid. On a page that scrolls (`window` is what of the page is on
## screen) only what is on screen counts.
##
## WHAT IT MAY COVER. `over` lists what lies there (Part: the header's lines
## and buttons, lost crosses), each with a weight: how much the player misses
## it for the banner's 2.6 seconds. fit() tries every height between two of
## them and takes the place where the least is missed: first the middle of
## the corner row, where the level's name is or nothing (in wings beside
## Levels); a text too long for that stands in a free gap between two lines;
## where there is none it takes the place of whole lines. NO CUT LINE: it
## covers all of a part or nothing of it, and grows where the part is larger
## than itself, up to the grid when a gauge or a cross reaches so far.
## Readouts side by side are one line (rows()). A button (BUTTON) is covered
## only when there is no other place at all. One line of text, large letters
## and some air cost less than more lines, small letters and a squeeze; but
## letters under `good` cost less than the help sentence.
##
## ITS LINES. A part stays whole where it fits; else it breaks after its
## colon ("Wave 1: / +3,100"), and only then at any space, and shares no line
## with another part (forms()).
##
## THE END PLATE ("NOT YET", "LEVEL COMPLETE") may stand over the board,
## because nothing can be done then, but not over the Observers that explain
## it: plate() takes the largest letters that find a band free of everything
## it is told to keep off, nearest to the board's middle; with no free band
## the place that covers the fewest of what matters most.

const BoardLayout := preload("res://src/ui/board_layout.gd")

## Between two parts on one line.
const JOIN: String = "   "
## Free of the window's edges, and of the grid.
const EDGE: float = 4.0
const GAP: float = 4.0
## WHAT IT MAY COVER: a Part of this weight is a button, one of weight 0 a
## scroll bar, which goes under with what it stands beside. The other costs,
## on the scale of the weights (a line nobody misses about 0.1, the waves'
## line 1, the help sentence 4): each line of text after the first; letters
## half as large as the largest cost half of LETTER_COST, and those under
## `good` SMALL_COST more; no air at all (AIR px on both sides are enough); a
## plate that grows to twice its size; the way from the place the room wants,
## over the room's whole height.
const BUTTON: float = 10.0
const LINE_COST: float = 0.3
const LETTER_COST: float = 1.0
const SMALL_COST: float = 2.0
const AIR_COST: float = 0.3
const GROW_COST: float = 0.3
const FAR_COST: float = 0.5
const AIR: float = 6.0
## The least distance to a line that stays in view, and to a button beside
## the plate; how far the plate reaches over the edge of what it covers (a
## star's tip is drawn a little outside its box). The end plate may meet the
## box of a line by TOUCH: its letters do not fill it.
const TOUCH: float = 2.0
const BESIDE: float = 4.0
const REACH: float = 3.0
## A place as cheap as this is taken without looking at smaller letters
## (under LINE_COST, so one line in smaller letters still beats two).
const CHEAP: float = 0.25
## How much worse than the header the leading wing's side and the room under
## the grid are.
const SIDE_PRICE: float = 0.1
const UNDER_PRICE: float = 1.5
## The end plate's distance from the window's edges.
const PLATE_EDGE: float = 8.0


## A place for the banner: its free rectangle, the point the banner's middle
## wants, and how much worse than the header the place is (a cost).
class Room extends RefCounted:
	var rect: Rect2 = Rect2()
	var at: Vector2 = Vector2.ZERO
	var price: float = 0.0

	func _init(free: Rect2, wanted: Vector2, worse: float) -> void:
		rect = free
		at = wanted
		price = worse


## What lies in the rooms: a line of the header, a button, a cross. `weight`:
## how much the player misses it while the banner covers it.
class Part extends RefCounted:
	var rect: Rect2 = Rect2()
	var weight: float = 1.0

	func _init(place: Rect2, missed: float) -> void:
		rect = place
		weight = missed


## `parts` with the ones that stand side by side made one, since a row is read
## as one line: the banner covers all of it or none. Buttons stay as they are.
static func rows(parts: Array[Part]) -> Array[Part]:
	var out: Array[Part] = []
	for part: Part in parts:
		var row: Part = null
		for other: Part in out:
			if maxf(part.weight, other.weight) < BUTTON and other.rect.end.y > part.rect.position.y + TOUCH and other.rect.position.y < part.rect.end.y - TOUCH:
				row = other
				break
		if row == null:
			out.append(Part.new(part.rect, part.weight))
		else:
			row.rect = row.rect.merge(part.rect)
			row.weight += part.weight
	return out


## The places for the banner (see the header). `plan`: the HUD's layout plan
## (BoardLayout.plan(), mirrored as it is drawn). `window`: what is on
## screen, in the plan's coordinates (it starts at the scroll position on a
## page that scrolls). `grid`: the cells.
static func rooms(plan: Dictionary, window: Rect2, grid: Rect2) -> Array[Room]:
	var out: Array[Room] = []
	var rects: Dictionary = plan.get(&"rects", {})
	var free: Rect2 = window.grow(-EDGE)
	var over: float = grid.position.y - GAP
	var under: float = grid.end.y + GAP
	if plan.get(&"arrangement", BoardLayout.STACKED) == BoardLayout.WINGS and rects.has(&"wing_left") and rects.has(&"wing_right"):
		var lead: Rect2 = rects[&"wing_left"]
		var trail: Rect2 = rects[&"wing_right"]
		var from: float = minf(lead.end.x, trail.end.x) + GAP
		var to: float = maxf(lead.position.x, trail.position.x) - GAP
		_add(out, free, from, to, free.position.y, over, grid.get_center().x, (free.position.y + over) * 0.5, 0.0)
		var levels: Rect2 = (plan.get(&"wing_parts", {}) as Dictionary).get(&"levels", lead)
		# The whole side of the board where the leading wing is.
		var on_left: bool = lead.get_center().x < grid.get_center().x
		_add(out, free, free.position.x if on_left else grid.end.x + GAP, grid.position.x - GAP if on_left else free.end.x,
			free.position.y, free.end.y, lead.get_center().x, levels.get_center().y, SIDE_PRICE)
		_add(out, free, from, to, under, free.end.y, grid.get_center().x, -INF, UNDER_PRICE)
		return out
	var corner: Rect2 = rects.get(&"levels", Rect2(free.position, Vector2.ZERO))
	_add(out, free, free.position.x, free.end.x, free.position.y, over, window.get_center().x, corner.get_center().y, 0.0)
	_add(out, free, free.position.x, free.end.x, under, free.end.y, window.get_center().x, -INF, UNDER_PRICE)
	return out


static func _add(out: Array[Room], free: Rect2, left: float, right: float, top: float, bottom: float, at_x: float, at_y: float, price: float) -> void:
	var from: Vector2 = Vector2(maxf(left, free.position.x), maxf(top, free.position.y))
	var to: Vector2 = Vector2(minf(right, free.end.x), minf(bottom, free.end.y))
	if to.x <= from.x or to.y <= from.y:
		return
	out.append(Room.new(Rect2(from, to - from), Vector2(clampf(at_x, from.x, to.x), clampf(at_y, from.y, to.y)), price))


## The banner's form and place: {&"lines": PackedStringArray, &"px": int,
## &"rect": Rect2 (the whole plate; larger than its text needs where it takes
## the place of larger lines), &"cost": float (WHAT IT MAY COVER), &"fits":
## bool (false: no room takes it at any size, so it is as small as it gets,
## over the tallest room)}. `sizes`: the text sizes from the largest; letters
## under `good` are for when larger ones would cover something that is missed
## more (SMALL_COST). `pad`: the plate's own size; `width_of` (text, px) and
## `line_of` (px) measure.
static func fit(parts: PackedStringArray, places: Array[Room], over: Array[Part], sizes: Array[int], good: int, pad: Vector2, width_of: Callable, line_of: Callable) -> Dictionary:
	for walls: bool in [true, false]:
		var best: Dictionary = {}
		for px: int in sizes:
			for room: Room in places:
				for lines: PackedStringArray in forms(parts, room.rect.size.x - pad.x, width_of.bind(px)):
					var form: Dictionary = _settle(_text_size(lines, px, pad, width_of, line_of), room, over, walls)
					if form.is_empty():
						continue
					var cost: float = float(form[&"cost"]) + room.price + LINE_COST * (lines.size() - 1) + LETTER_COST * (1.0 - float(px) / sizes[0])
					cost += SMALL_COST if px < good else 0.0
					if best.is_empty() or cost < float(best[&"cost"]):
						best = {&"lines": lines, &"px": px, &"rect": form[&"rect"], &"cost": cost, &"fits": true}
			if not best.is_empty() and float(best[&"cost"]) <= CHEAP:
				break
		if not best.is_empty():
			return best
	var last: int = sizes.back()
	if places.is_empty():
		return {&"lines": PackedStringArray([JOIN.join(parts)]), &"px": last, &"rect": Rect2(), &"cost": 0.0, &"fits": false}
	var tallest: Room = places[0]
	for room: Room in places:
		if room.rect.size.y > tallest.rect.size.y:
			tallest = room
	var rows: Array[PackedStringArray] = forms(parts, tallest.rect.size.x - pad.x, width_of.bind(last))
	var text: PackedStringArray = parts if rows.is_empty() else rows[0]
	var plate_size: Vector2 = _text_size(text, last, pad, width_of, line_of)
	var spot: Vector2 = (tallest.at - plate_size * 0.5).clamp(tallest.rect.position, (tallest.rect.end - plate_size).max(tallest.rect.position))
	return {&"lines": text, &"px": last, &"rect": Rect2(spot.floor(), plate_size), &"cost": 0.0, &"fits": false}


static func _text_size(lines: PackedStringArray, px: int, pad: Vector2, width_of: Callable, line_of: Callable) -> Vector2:
	var wide: float = 0.0
	for line: String in lines:
		wide = maxf(wide, float(width_of.call(line, px)))
	return Vector2(ceilf(wide), ceilf(float(line_of.call(px)) * lines.size())) + pad


## The best place in `room` for a plate of `plate_size`: {&"rect", &"cost"},
## empty when there is none. `walls`: no button is covered.
static func _settle(plate_size: Vector2, room: Room, over: Array[Part], walls: bool) -> Dictionary:
	var tops: Array[float] = [room.rect.position.y]
	var bottoms: Array[float] = [room.rect.end.y]
	var near: Array[Part] = []
	for part: Part in over:
		if not part.rect.intersects(room.rect.grow(GAP)):
			continue
		near.append(part)
		if part.weight <= 0.0 or not part.rect.intersects(room.rect):
			continue
		var after: float = part.rect.end.y + TOUCH
		var before: float = part.rect.position.y - TOUCH
		if after < room.rect.end.y and not tops.has(after):
			tops.append(after)
		if before > room.rect.position.y and not bottoms.has(before):
			bottoms.append(before)
	var best: Dictionary = {}
	for top: float in tops:
		for bottom: float in bottoms:
			if bottom - top < plate_size.y:
				continue
			var form: Dictionary = _between(plate_size, top, bottom, room, near, walls)
			if not form.is_empty() and (best.is_empty() or float(form[&"cost"]) < float(best[&"cost"])):
				best = form
	return best


## The plate between two heights of `room`, in the middle of them, over all
## that lies there: {&"rect", &"cost"}; empty when a part there would be cut
## or (`walls`) a button covered. The plate itself stays in the room; to
## cover a part whole it may go on into the strip around the room (GAP).
static func _between(plate_size: Vector2, top: float, bottom: float, room: Room, over: Array[Part], walls: bool) -> Dictionary:
	var left: float = room.rect.position.x
	var right: float = room.rect.end.x
	for part: Part in over:
		if not walls or part.weight < BUTTON or part.rect.end.y <= top or part.rect.position.y >= bottom:
			continue
		if part.rect.get_center().x < room.at.x:
			left = maxf(left, part.rect.end.x + BESIDE)
		else:
			right = minf(right, part.rect.position.x - BESIDE)
	if right - left < plate_size.x:
		return {}
	var around: Rect2 = room.rect.grow(GAP)
	var from: Vector2 = Vector2(around.position.x if left <= room.rect.position.x else left, around.position.y if top <= room.rect.position.y else top)
	var to: Vector2 = Vector2(around.end.x if right >= room.rect.end.x else right, around.end.y if bottom >= room.rect.end.y else bottom)
	var x: float = floorf(clampf(room.at.x - plate_size.x * 0.5, left, right - plate_size.x))
	var across: Rect2 = Rect2(x, top, plate_size.x, bottom - top)
	var covered: Rect2 = Rect2()
	var cost: float = 0.0
	var taken: Dictionary[int, bool] = {}
	var more: bool = true
	while more:
		more = false
		for i: int in over.size():
			var seen: Rect2 = over[i].rect.intersection(around)
			if taken.has(i) or over[i].weight <= 0.0 or not across.intersects(seen):
				continue
			if seen.position.y < from.y or seen.end.y > to.y:
				return {}
			taken[i] = true
			more = true
			# Twice as bad where a piece of it looks out from under the plate.
			cost += over[i].weight * (1.0 if around.grow(0.5).encloses(over[i].rect) else 2.0)
			var whole: Rect2 = seen.grow(REACH).intersection(Rect2(from, to - from)).merge(seen)
			covered = covered.merge(whole) if covered.has_area() else whole
			var start: float = minf(across.position.x, whole.position.x)
			across = Rect2(start, top, maxf(across.end.x, whole.end.x) - start, bottom - top)
	if across.position.x < from.x or across.end.x > to.x:
		return {}
	var tall: float = maxf(plate_size.y, covered.size.y)
	var y: float = (top + bottom - tall) * 0.5
	if covered.has_area():
		y = clampf(y, covered.end.y - tall, covered.position.y)
	y = floorf(clampf(y, from.y, to.y - tall) + 0.5)
	var rect: Rect2 = Rect2(across.position.x, y, across.size.x, tall)
	for part: Part in over:
		var bar: Rect2 = part.rect.intersection(around)
		if part.weight <= 0.0 and rect.intersects(bar):
			rect = rect.merge(Rect2(bar.position.x, y, bar.size.x, tall))
	cost += AIR_COST * (1.0 - clampf(minf(y - top, bottom - rect.end.y), 0.0, AIR) / AIR)
	cost += GROW_COST * (tall / plate_size.y - 1.0)
	cost += FAR_COST * absf(rect.get_center().y - room.at.y) / maxf(1.0, room.rect.size.y)
	return {&"rect": rect, &"cost": cost}


## `parts` in as few lines as `width` takes, and in one line more (where they
## make one): each the most evenly shared way (ITS LINES in the header). Empty
## when a single word is wider than `width`. `width_of` (text) measures.
static func forms(parts: PackedStringArray, width: float, width_of: Callable) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var pieces: PackedStringArray = PackedStringArray()
	var wide: PackedFloat32Array = PackedFloat32Array()
	# What stands between a piece and the one before it; "" for a line's end.
	var glue: PackedStringArray = PackedStringArray()
	var whole_before: bool = true
	for part: String in parts:
		var cut: PackedStringArray = _cut(part, width, width_of)
		for i: int in cut.size():
			var piece_width: float = float(width_of.call(cut[i]))
			if piece_width > width:
				return out
			pieces.append(cut[i])
			wide.append(piece_width)
			glue.append(" " if i > 0 else (JOIN if whole_before and cut.size() == 1 else ""))
		whole_before = cut.size() == 1
	if pieces.is_empty():
		return out
	var glue_wide: Dictionary[String, float] = {JOIN: float(width_of.call(JOIN)), " ": float(width_of.call(" "))}
	# The number of lines -> the best way to make them, and its widest line.
	var best: Dictionary[int, PackedStringArray] = {}
	var best_wide: Dictionary[int, float] = {}
	# Every way to cut a handful of pieces into lines.
	for cuts: int in 1 << (pieces.size() - 1):
		var lines: PackedStringArray = PackedStringArray([pieces[0]])
		var line_wide: float = wide[0]
		var widest: float = 0.0
		for i: int in range(1, pieces.size()):
			if (cuts >> (i - 1)) & 1 == 1 or glue[i].is_empty():
				widest = maxf(widest, line_wide)
				lines.append(pieces[i])
				line_wide = wide[i]
			else:
				lines[lines.size() - 1] += glue[i] + pieces[i]
				line_wide += glue_wide[glue[i]] + wide[i]
		widest = maxf(widest, line_wide)
		if widest <= width and widest < float(best_wide.get(lines.size(), INF)):
			best[lines.size()] = lines
			best_wide[lines.size()] = widest
	for count: int in range(1, pieces.size() + 1):
		if best.has(count):
			out.append(best[count])
			if out.size() == 2:
				break
	return out


## `part` as it may be shared out over lines of `width`: whole where it fits,
## else cut after its colon where both halves fit, else into its words.
static func _cut(part: String, width: float, width_of: Callable) -> PackedStringArray:
	if float(width_of.call(part)) <= width:
		return PackedStringArray([part])
	var colon: int = part.find(": ")
	if colon > 0:
		var halves: PackedStringArray = PackedStringArray([part.left(colon + 1), part.substr(colon + 2)])
		if float(width_of.call(halves[0])) <= width and float(width_of.call(halves[1])) <= width:
			return halves
	return part.split(" ", false)


## The widest the end plate may be, its middle at `middle` (the grid's): in
## wings the column between them, else the window.
static func plate_width(plan: Dictionary, window: Rect2, middle: float) -> float:
	var rects: Dictionary = plan.get(&"rects", {})
	var width: float = window.size.x - 2.0 * PLATE_EDGE
	if plan.get(&"arrangement", BoardLayout.STACKED) != BoardLayout.WINGS or not rects.has(&"wing_left") or not rects.has(&"wing_right"):
		return width
	var lead: Rect2 = rects[&"wing_left"]
	var trail: Rect2 = rects[&"wing_right"]
	var from: float = minf(lead.end.x, trail.end.x) + GAP
	var to: float = maxf(lead.position.x, trail.position.x) - GAP
	return clampf(2.0 * minf(middle - from, to - middle), 0.0, width)


## The end plate's place: {&"index": which of `sizes` (from the largest),
## &"position": Vector2}. Centred on `board`'s middle, moved up or down only
## as far as it must to leave `keep_off` free: lists of Rect2, from what
## matters most; one piece counts for more than all in the lists after its
## own. Always PLATE_EDGE inside `window`.
static func plate(sizes: Array[Vector2], window: Rect2, board: Rect2, keep_off: Array) -> Dictionary:
	var free: Rect2 = window.grow(-PLATE_EDGE)
	var best: Dictionary = {}
	var least: int = 0
	for index: int in sizes.size():
		var plate_size: Vector2 = sizes[index]
		var most: Vector2 = (free.end - plate_size).max(free.position)
		var wanted: Vector2 = (board.get_center() - plate_size * 0.5).clamp(free.position, most).floor()
		# The nearest free height is the wanted one, or the plate stands right
		# at the window's edge or at something that is to stay free.
		var heights: Array[float] = [wanted.y, free.position.y, floorf(most.y)]
		for pieces: Array in keep_off:
			for piece: Rect2 in pieces:
				heights.append(ceilf(piece.end.y))
				heights.append(floorf(piece.position.y - plate_size.y))
		heights.sort_custom(func(a: float, b: float) -> bool:
			var further: float = absf(a - wanted.y) - absf(b - wanted.y)
			return further < 0.0 or (further == 0.0 and a > b))
		for y: float in heights:
			if y < free.position.y or y > most.y:
				continue
			var spot: Rect2 = Rect2(Vector2(wanted.x, y), plate_size)
			var missed: int = 0
			for pieces: Array in keep_off:
				missed = missed * (pieces.size() + 1) + _met(spot, pieces)
			if best.is_empty() or missed < least:
				best = {&"index": index, &"position": spot.position}
				least = missed
			if missed == 0:
				return best
	return best


static func _met(spot: Rect2, pieces: Array) -> int:
	var count: int = 0
	for piece: Rect2 in pieces:
		count += 1 if spot.intersects(piece) else 0
	return count
