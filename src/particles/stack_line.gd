extends RefCounted
## StackLine: where the particles that share one cell are drawn (spec 15.33,
## "one baseline"). Pure: static functions over plain values, no scene tree,
## no clock, no random number. It is a look only: nothing here is a rule of
## the game, and the cell's accessible text and the cell inspector keep
## telling the count and every density whatever is drawn.
##
##     const StackLine := preload("res://src/particles/stack_line.gd")
##     var slots: Array[Dictionary] = StackLine.slots(dirs, densities, cell_px, stack_scale)
##     particle.stack_offset = slots[i]["offset"]
##
## slots(dirs, densities, cell, scale) takes the particles of ONE cell in the
## order they arrive (index 0 arrives first) and returns one Dictionary per
## particle, in the same order:
##
##   offset   Vector2, pixels from the cell centre. Always along the
##            particle's own travel axis (the other coordinate is 0).
##   lead     bool: the first particle of its line (the one in front). Only a
##            lead sends out rings (Particle.ring_lead).
##   last     bool: the last particle of its line. Only it draws an Excited
##            particle's droplets (Particle.show_droplets).
##   digit    bool: whether its density is written on it (see DIGITS).
##   order    int, 0..n-1, each once: the draw order. A line is drawn from its
##            back, so its lead is drawn last and is whole.
##
## `dirs` are the travel directions (GameTypes.DIR_*; anything else is read as
## DIR_RIGHT), `densities` the densities (a missing one is read as 1), `cell`
## the cell size in pixels and `scale` the scale the caller draws these
## particles with (the board's _stack_scale(): 0.9, 0.78, 0.62).
##
## THE LINE. Particles sit on the line through the cell centre along their
## travel axis, so a stack stays on the stream's path line:
##   - One direction: centred on the centre, the lead in front, the others
##     behind it in the order they arrived. A SHORT LINE (up to 4 on the
##     axis) is a row of beads that do not cover each other: neighbours'
##     centres are their two radii plus BEAD_GAP cell apart, and the row is
##     centred (its two outer edges are as far from the centre). So no bead
##     hides another's digit and four small squares never read as one bar
##     (particles polish; the mock's "3 3"). fit_scale() is the scale at
##     which such a row fits its cell (the caller draws the stack with it).
##     From STRING_FROM (5) on it is a string of beads LINE_CELLS (0.8 cell)
##     long, spacing() = LINE_CELLS / (count - 1) apart, that may overlap.
##   - Both directions of one axis (a head-on meeting): one centred line; each
##     group keeps the side it came from, its lead nearest the other group.
##   - Two axes in one cell: each axis keeps its own line. A line with one
##     direction then ends CROSS_BACK cell before the centre (its lead has not
##     reached it), so the two leads are not drawn on top of each other.
##     These lines keep the old spacing (min(SPACING_MAX, LINE_CELLS /
##     count)): there is no room for a row of whole beads on both.
##   - THE CELL BOUND: no bead's edge leaves its cell. A line of big beads is
##     shortened (never below one point) until its end beads fit: a row
##     drawn above its fit_scale() closes up evenly (and overlaps), a
##     string of density 1 at the board's scale 0.62 is 0.774 cell long,
##     not 0.8.
##
## DIGITS. Up to 4 on an axis every digit is shown. In a string (5 and more)
## a lead shows its digit, and a bead behind shows one only when its density
## differs from the bead in front of it and the strip of it that shows (the
## spacing) is at least as wide as its digit (digit_width()). So a wave of
## twelve equal particles shows one number (the owner's answer, 2026-11-27).
## Where the digits stand, on the beads or on one plate beside a line of
## small ones, is BeadNumbers' to say.
##
## radius() repeats Particle.radius_for() so that this file knows no node;
## tests/unit/test_stack_line.gd compares the two, and
## tests/unit/test_bead_numbers.gd the digit's size with BeadNumbers.text_px().

const GameTypes := preload("res://src/systems/game_types.gd")

## The widest gap between two neighbours of a short line on a crossed cell,
## in cells.
const SPACING_MAX: float = 0.3
## The clear gap between two whole beads of a short line, in cells.
const BEAD_GAP: float = 0.03
## fit_scale() never goes below this (a row of four big beads then overlaps).
const FIT_SCALE_MIN: float = 0.45
## The length a line may take, in cells: a string of beads is this long.
const LINE_CELLS: float = 0.8
## From this many on one axis the line is a string of beads.
const STRING_FROM: int = 5
## Where a line ends before the centre when another axis crosses it, in cells.
const CROSS_BACK: float = 0.18
## A digit's width as a share of its height.
const DIGIT_ASPECT: float = 0.62

const RADIUS_BASE: float = 0.16
const RADIUS_PER_DENSITY: float = 0.022
const DIGIT_MIN_PX: float = 12.0
const DIGIT_PER_RADIUS: float = 1.15


## The gap between neighbours of `count` particles on one axis, in cells
## (before the cell bound): a string's, and a short line's on a crossed
## cell. A short line on its own keeps its beads whole instead (THE LINE).
static func spacing(count: int) -> float:
	if count <= 1:
		return 0.0
	if count < STRING_FROM:
		return minf(SPACING_MAX, LINE_CELLS / float(count))
	return LINE_CELLS / float(count - 1)


## The drawn radius of a particle in pixels (Particle.radius_for() x scale).
static func radius(density: int, cell: float, scale: float = 1.0) -> float:
	return cell * (RADIUS_BASE + RADIUS_PER_DENSITY * float(clampi(density, 1, GameTypes.MAX_DENSITY))) * scale


## The width of a particle's digit in pixels, as it is drawn: the stack's
## scale makes the bead smaller, its digit never less than DIGIT_MIN_PX high.
static func digit_width(density: int, cell: float, scale: float = 1.0) -> float:
	return maxf(DIGIT_MIN_PX, roundf(radius(density, cell, scale) * DIGIT_PER_RADIUS)) * DIGIT_ASPECT


## The largest scale, at most `scale`, at which each short line of one
## cell (THE LINE: up to 4 on an axis that no other axis crosses) is a row of
## whole beads inside the cell: 2 x the sum of their radii plus the gaps is
## one cell. Never below FIT_SCALE_MIN, and `scale` itself for one particle,
## a string or a crossed cell.
static func fit_scale(dirs: Array[Vector2i], densities: Array[int], cell: float, scale: float = 1.0) -> float:
	var sums: Array[float] = [0.0, 0.0]
	var counts: Array[int] = [0, 0]
	for index: int in dirs.size():
		var dir: Vector2i = dirs[index]
		if not GameTypes.DIRECTIONS.has(dir):
			dir = GameTypes.DIR_RIGHT
		var axis: int = 0 if dir.x != 0 else 1
		counts[axis] += 1
		sums[axis] += radius(_density(densities, index), 1.0, 1.0)
	if counts[0] > 0 and counts[1] > 0:
		return scale
	var fit: float = scale
	for axis: int in 2:
		var count: int = counts[axis]
		if count < 2 or count >= STRING_FROM:
			continue
		var room: float = 1.0 - BEAD_GAP * float(count - 1)
		fit = minf(fit, room / (2.0 * sums[axis]))
	return clampf(fit, minf(FIT_SCALE_MIN, scale), scale)


## See the header. One Dictionary {offset, lead, last, digit, order} per
## particle, in the order given.
static func slots(dirs: Array[Vector2i], densities: Array[int], cell: float, scale: float = 1.0) -> Array[Dictionary]:
	var count: int = dirs.size()
	var result: Array[Dictionary] = []
	result.resize(count)
	# groups[axis][side]: indexes in arrival order. Axis 0 is horizontal;
	# side 0 travels towards plus (right, down), side 1 towards minus.
	var groups: Array = [[[], []], [[], []]]
	for index: int in count:
		var dir: Vector2i = dirs[index]
		if not GameTypes.DIRECTIONS.has(dir):
			dir = GameTypes.DIR_RIGHT
		var axis: int = 0 if dir.x != 0 else 1
		var side: int = 0 if dir.x + dir.y > 0 else 1
		var group: Array = groups[axis][side]
		group.append(index)
	var crossed: bool = _axis_count(groups[0]) > 0 and _axis_count(groups[1]) > 0
	var order: int = 0
	for axis: int in 2:
		var plus: Array = groups[axis][0]
		var minus: Array = groups[axis][1]
		var on_axis: int = plus.size() + minus.size()
		if on_axis == 0:
			continue
		var unit: Vector2 = Vector2.RIGHT if axis == 0 else Vector2.DOWN
		# The cell bound: how far from the centre a bead's centre may be.
		var biggest: float = 0.0
		for index: int in plus + minus:
			biggest = maxf(biggest, radius(_density(densities, index), cell, scale))
		var max_half: float = maxf(0.0, 0.5 - biggest / maxf(cell, 0.001))
		var gap: float = spacing(on_axis)
		# t[k]: the place of slot k along the axis in cells, k = 0 the most plus.
		var first: float = 0.0
		var one_way: bool = plus.is_empty() or minus.is_empty()
		if crossed and one_way:
			# The line ends before the centre: from `back` to max_half behind it.
			var back: float = minf(CROSS_BACK, max_half)
			if on_axis > 1:
				gap = minf(gap, (max_half - back) / float(on_axis - 1))
			# Going plus: the lead (slot 0) is at -back. Going minus: the lead
			# is the last slot, at +back.
			first = -back if minus.is_empty() else back + gap * float(on_axis - 1)
		else:
			if on_axis > 1:
				gap = minf(gap, 2.0 * max_half / float(on_axis - 1))
			first = gap * float(on_axis - 1) * 0.5
		# Those going minus came from the plus side and keep it, lead innermost
		# (the highest slot of theirs); those going plus take the rest, lead first.
		var row: PackedFloat32Array = PackedFloat32Array()
		if not crossed and on_axis >= 2 and on_axis < STRING_FROM:
			row = _row(groups[axis], densities, scale)
		for side: int in 2:
			var group: Array = groups[axis][side]
			var size: int = group.size()
			for rank: int in size:
				var index: int = group[rank]
				var slot: int = minus.size() - 1 - rank if side == 1 else minus.size() + rank
				var place: float = row[slot] if not row.is_empty() else first - gap * float(slot)
				var digit: bool = true
				if on_axis >= STRING_FROM and rank > 0:
					var density: int = _density(densities, index)
					var ahead: int = group[rank - 1]
					digit = density != _density(densities, ahead) \
							and gap * cell >= digit_width(density, cell, scale)
				result[index] = {
					"offset": unit * (place * cell),
					"lead": rank == 0,
					"last": rank == size - 1,
					"digit": digit,
					"order": order + size - 1 - rank,
				}
			order += size
	return result


# A short line's row (THE LINE): the place of each slot along the axis in
# cells, slot 0 the most plus. Neighbours are their radii plus BEAD_GAP
# apart, the row's outer edges are as far from the centre, and a row that
# does not fit (drawn above its fit_scale()) closes up evenly about the
# centre until every bead's edge is inside the cell.
static func _row(sides: Array, densities: Array[int], scale: float) -> PackedFloat32Array:
	var plus: Array = sides[0]
	var minus: Array = sides[1]
	var count: int = plus.size() + minus.size()
	var radii: PackedFloat32Array = PackedFloat32Array()
	radii.resize(count)
	for rank: int in minus.size():
		radii[minus.size() - 1 - rank] = radius(_density(densities, minus[rank]), 1.0, scale)
	for rank: int in plus.size():
		radii[minus.size() + rank] = radius(_density(densities, plus[rank]), 1.0, scale)
	var places: PackedFloat32Array = PackedFloat32Array()
	places.resize(count)
	places[0] = 0.0
	for slot: int in range(1, count):
		places[slot] = places[slot - 1] - radii[slot - 1] - radii[slot] - BEAD_GAP
	var middle: float = (places[0] + radii[0] + places[count - 1] - radii[count - 1]) * 0.5
	var squeeze: float = 1.0
	for slot: int in count:
		places[slot] -= middle
		var reach: float = absf(places[slot])
		if reach > 0.000001:
			squeeze = minf(squeeze, maxf(0.0, 0.5 - radii[slot]) / reach)
	if squeeze < 1.0:
		# Closing up keeps the order; the bead that was furthest out now
		# touches the cell's edge.
		for slot: int in count:
			places[slot] *= squeeze
	return places


static func _axis_count(sides: Array) -> int:
	var plus: Array = sides[0]
	var minus: Array = sides[1]
	return plus.size() + minus.size()


static func _density(densities: Array[int], index: int) -> int:
	return densities[index] if index < densities.size() else 1
