extends RefCounted
## BeadNumbers: where the numbers of the particles stand while a wave plays
## (phone audit 2026-12-22, #174 and #211). Pure: static functions over plain
## values, no scene tree, no clock. It is a look only, like StackLine: the
## cell's accessible text and the cell inspector tell every density whatever
## is drawn.
##
##     const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
##     if BeadNumbers.fits(particle.drawn_radius()): ...   # the bead carries it
##     var plates: Array[Dictionary] = BeadNumbers.plates(beads, px, room, width_of)
##
## THE RULE: a number is readable or it is not drawn. A bead of FITS_FROM px
## or more carries its own number, never under 12 px whatever the stack's
## scale (text_px()). The beads of a line that are too small for theirs (a
## late level on a phone has cells of 28 px, and four beads in one of them
## are 6 px wide) carry none; ONE small dark plate beside the line says it
## for them (plates(); src/ui/look/plate.gd, the plate of the streams'
## counts): above a line that runs sideways, to the right of one that runs up
## or down.
##
## WHAT IT SAYS. Equal beads: their one number, as on a string of beads
## (StackLine DIGITS). Up to ROW_MOST that differ: theirs in the order they
## are seen ("2 2 3"). More: the number of the bead in front.
##
## WHICH SIDE. The first side on which the plate stands whole inside `room`,
## off the plates of the other lines and on a free place (`is_free`), judged
## where the line LANDS (a bead's "to"), so it keeps its side for the whole
## slide and never jumps. Beads that fan out of a Prism beside the board's
## edge push it no further than that edge. ParticleSpawner asks once per
## landing and gives the answer back as each bead's "side".
##
## ONE THING ON ONE PLACE. On its way a plate can come over the plate of
## another line, or within GAP of a number the board shows (`keep_off`: the
## Observers' numbers, which a string goes into). It fades as it slides on,
## gone after YIELD_PX px, and comes back the same way.

const UiStyle := preload("res://src/ui/ui_style.gd")
const Plate := preload("res://src/ui/look/plate.gd")

## The number's height as a share of the bead's radius.
const PER_RADIUS: float = 1.15
## The least radius (px, as drawn) of a bead that carries its number: a
## 12 px digit is 7 x 9 px.
const FITS_FROM: float = 7.0
## Between the line's beads and its plate, px.
const GAP: float = 2.0
## The most numbers that differ on one plate.
const ROW_MOST: int = 3
## A bead's number fainter than this (in an operator's glass) is not there.
const ALPHA_LEAST: float = 0.05
## ONE THING ON ONE PLACE: how far over the other a plate is gone, px.
const YIELD_PX: float = 3.0


## True when a bead drawn with `radius` px carries its own number.
static func fits(radius: float) -> bool:
	return radius >= FITS_FROM


## The size (px on screen) of the number on a bead drawn with `radius` px.
static func text_px(radius: float) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, roundi(radius * PER_RADIUS))


## The plates of `beads`, each {at: Vector2 (px), radius: float (as drawn),
## dir: Vector2i, cell: Vector2i (where it is or goes to), text: String (""
## = it shows none), alpha: float, type: int, lead: bool} and, optional,
## `to`: Vector2 (where it lands; else `at`) and `side`: 0 or 1 (else found
## here, WHICH SIDE). `px` is the plates' text size and `width_of` a
## Callable: String -> px. An empty `room` limits nothing. `is_free`: a
## Callable: Rect2 -> bool (none: every place is). `keep_off`: what no plate
## may cover (ONE THING ON ONE PLACE).
## Returns {rect: Rect2, text: String, alpha: float (0: it gives way), type:
## int (-1 when the beads differ), cell, dir, side: int} per line that needs
## one.
static func plates(beads: Array[Dictionary], px: int, room: Rect2, width_of: Callable, is_free: Callable = Callable(), keep_off: Array[Rect2] = []) -> Array[Dictionary]:
	var lines: Dictionary[Vector4i, Array] = {}
	for bead: Dictionary in beads:
		if fits(bead["radius"]) or float(bead["alpha"]) <= ALPHA_LEAST:
			continue
		var cell: Vector2i = bead["cell"]
		var dir: Vector2i = bead["dir"]
		var key: Vector4i = Vector4i(cell.x, cell.y, dir.x, dir.y)
		if not lines.has(key):
			lines[key] = []
		lines[key].append(bead)
	var out: Array[Dictionary] = []
	var taken: Array[Rect2] = []
	var covered: Array[Rect2] = []
	for box: Rect2 in keep_off:
		covered.append(box.grow(GAP))
	for key: Vector4i in lines:
		var line: Array = lines[key]
		var text: String = _text_of(line, key.z == 0)
		if text.is_empty():
			continue
		var sideways: bool = key.w == 0
		var size: Vector2 = Plate.size_for(width_of.call(text), px)
		var home: Rect2 = _box(line, true)
		var side: int = line[0].get("side", -1)
		if side < 0:
			side = _side_for(home, sideways, size, room, taken, is_free)
		taken.append(_beside(home, sideways, size, side, room))
		var type: int = line[0]["type"]
		var alpha: float = 0.0
		for bead: Dictionary in line:
			alpha = maxf(alpha, bead["alpha"])
			if int(bead["type"]) != type:
				type = -1
		var rect: Rect2 = _inside(_beside(_box(line, false), sideways, size, side, room), room)
		alpha *= _share_off(rect, covered)
		if alpha > ALPHA_LEAST:
			covered.append(rect)
		out.append({
			"rect": rect, "text": text, "alpha": alpha,
			"type": type, "cell": Vector2i(key.x, key.y), "dir": Vector2i(key.z, key.w), "side": side,
		})
	return out


# ONE THING ON ONE PLACE (header): 1 off every one of `others`, 0 when `rect`
# lies YIELD_PX over one.
static func _share_off(rect: Rect2, others: Array[Rect2]) -> float:
	var depth: float = 0.0
	for other: Rect2 in others:
		var both: Rect2 = rect.intersection(other)
		depth = maxf(depth, minf(both.size.x, both.size.y))
	return clampf(1.0 - depth / YIELD_PX, 0.0, 1.0)


# WHAT IT SAYS (header).
static func _text_of(line: Array, upright: bool) -> String:
	var seen: Array = line.duplicate()
	seen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var place_a: Vector2 = a["at"]
		var place_b: Vector2 = b["at"]
		return place_a.y < place_b.y if upright else place_a.x < place_b.x)
	var numbers: PackedStringArray = PackedStringArray()
	var front: String = ""
	var same: bool = true
	for bead: Dictionary in seen:
		var text: String = bead["text"]
		if text.is_empty():
			continue
		same = same and (numbers.is_empty() or numbers[0] == text)
		numbers.append(text)
		if bead["lead"] or front.is_empty():
			front = text
	if numbers.is_empty():
		return ""
	if same:
		return numbers[0]
	return " ".join(numbers) if numbers.size() <= ROW_MOST else front


# The box round the beads of a line, where they are or where they land.
static func _box(line: Array, landed: bool) -> Rect2:
	var out: Rect2 = Rect2()
	for index: int in line.size():
		var bead: Dictionary = line[index]
		var at: Vector2 = bead.get("to", bead["at"]) if landed else bead["at"]
		var one: Rect2 = Rect2(at, Vector2.ZERO).grow(bead["radius"])
		out = one if index == 0 else out.merge(one)
	return out


# The plate beside `box`: over it (side 0) or under it (1) for a line that
# runs sideways, right (0) or left (1) of one that runs up or down; shifted
# along the line to stay inside `room`.
static func _beside(box: Rect2, sideways: bool, size: Vector2, side: int, room: Rect2) -> Rect2:
	var at: Vector2 = box.get_center() - size * 0.5
	if sideways:
		at.y = box.position.y - GAP - size.y if side == 0 else box.end.y + GAP
		if room.size.x >= size.x:
			at.x = clampf(at.x, room.position.x, room.end.x - size.x)
	else:
		at.x = box.end.x + GAP if side == 0 else box.position.x - GAP - size.x
		if room.size.y >= size.y:
			at.y = clampf(at.y, room.position.y, room.end.y - size.y)
	return Rect2(at, size)


# `rect` moved the least way that keeps it whole in `room`, where it fits.
static func _inside(rect: Rect2, room: Rect2) -> Rect2:
	var out: Rect2 = rect
	for axis: int in 2:
		if room.size[axis] >= rect.size[axis]:
			out.position[axis] = clampf(rect.position[axis], room.position[axis], room.end[axis] - rect.size[axis])
	return out


# WHICH SIDE (header): what is worst about a side weighs most.
static func _side_for(home: Rect2, sideways: bool, size: Vector2, room: Rect2, taken: Array[Rect2], is_free: Callable) -> int:
	var best: int = 0
	var least: int = 8
	for side: int in 2:
		var rect: Rect2 = _beside(home, sideways, size, side, room)
		var faults: int = 0
		if room.has_area() and not room.encloses(rect):
			faults += 4
		for other: Rect2 in taken:
			# With a gap: a 6 and a 2 whose plates touch read "62".
			if other.grow(GAP).intersects(rect):
				faults += 2
				break
		if is_free.is_valid() and not is_free.call(rect):
			faults += 1
		if faults < least:
			best = side
			least = faults
	return best
