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
##     behind it in the order they arrived, spacing() cells apart: up to 4
##     min(SPACING_MAX, LINE_CELLS / count); from STRING_FROM (5) on a string
##     of beads LINE_CELLS (0.8 cell) long, LINE_CELLS / (count - 1) apart.
##   - Both directions of one axis (a head-on meeting): one centred line; each
##     group keeps the side it came from, its lead nearest the other group.
##   - Two axes in one cell: each axis keeps its own line. A line with one
##     direction then ends CROSS_BACK cell before the centre (its lead has not
##     reached it), so the two leads are not drawn on top of each other.
##   - THE CELL BOUND: no bead's edge leaves its cell. A line of big beads is
##     shortened (never below one point) until its end beads fit. Up to 4
##     beads of density 1 keep the spacing above; a string of them at the
##     board's scale 0.62 is 0.774 cell long, not 0.8.
##
## DIGITS. Up to 4 on an axis every digit is drawn. In a string (5 and more)
## a lead shows its digit, and a bead behind shows one only when its density
## differs from the bead in front of it and the strip of it that shows (the
## spacing) is at least as wide as its digit (digit_width()). So a wave of
## twelve equal particles shows one number (the owner's answer, 2026-11-27).
##
## radius() repeats Particle.radius_for() so that this file knows no node;
## tests/unit/test_stack_line.gd compares the two, and checks the digit's
## size rule against Particle.draw_labels().

const GameTypes := preload("res://src/systems/game_types.gd")

## The widest gap between two neighbours of a short line, in cells.
const SPACING_MAX: float = 0.3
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
const DIGIT_MIN_PX: float = 8.0
const DIGIT_PER_RADIUS: float = 1.15


## The gap between neighbours of `count` particles on one axis, in cells
## (before the cell bound).
static func spacing(count: int) -> float:
	if count <= 1:
		return 0.0
	if count < STRING_FROM:
		return minf(SPACING_MAX, LINE_CELLS / float(count))
	return LINE_CELLS / float(count - 1)


## The drawn radius of a particle in pixels (Particle.radius_for() x scale).
static func radius(density: int, cell: float, scale: float = 1.0) -> float:
	return cell * (RADIUS_BASE + RADIUS_PER_DENSITY * float(clampi(density, 1, GameTypes.MAX_DENSITY))) * scale


## The drawn width of a particle's digit in pixels.
static func digit_width(density: int, cell: float, scale: float = 1.0) -> float:
	var unscaled: float = cell * (RADIUS_BASE + RADIUS_PER_DENSITY * float(clampi(density, 1, GameTypes.MAX_DENSITY)))
	return maxf(DIGIT_MIN_PX, roundf(unscaled * DIGIT_PER_RADIUS)) * DIGIT_ASPECT * scale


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
		for side: int in 2:
			var group: Array = groups[axis][side]
			var size: int = group.size()
			for rank: int in size:
				var index: int = group[rank]
				var slot: int = minus.size() - 1 - rank if side == 1 else minus.size() + rank
				var digit: bool = true
				if on_axis >= STRING_FROM and rank > 0:
					var density: int = _density(densities, index)
					var ahead: int = group[rank - 1]
					digit = density != _density(densities, ahead) \
							and gap * cell >= digit_width(density, cell, scale)
				result[index] = {
					"offset": unit * ((first - gap * float(slot)) * cell),
					"lead": rank == 0,
					"last": rank == size - 1,
					"digit": digit,
					"order": order + size - 1 - rank,
				}
			order += size
	return result


static func _axis_count(sides: Array) -> int:
	var plus: Array = sides[0]
	var minus: Array = sides[1]
	return plus.size() + minus.size()


static func _density(densities: Array[int], index: int) -> int:
	return densities[index] if index < densities.size() else 1
