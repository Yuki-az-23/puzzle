extends RefCounted
## ParticleMeetings: which particles of different types meet during one
## cascade step (spec 15.33 "Meetings are a look, never a rule"; particles
## plan 2026-11-26 T10). Pure: static functions over plain values, no scene
## tree, no clock, no chance. The replay's driver (ReplayLooks.start_step())
## asks once per cascade step, never per frame; the particle layer
## (ParticleSpawner THE MEETINGS) shows what is found.
##
##     const ParticleMeetings := preload("res://src/ui/look/particle_meetings.gd")
##     var found: Array[Dictionary] = ParticleMeetings.find(moves, ParticleMeetings.REACH, room, busy, met)
##
## A MEETING is a look only: when two particles of different types pass
## near each other or travel together, each takes a little of the other's
## colour for about a second. It never changes a digit, shape, type, score,
## chaos, sound, vibration, announcement, action-log event or play-data
## field, and nothing under src/systems/ knows this file
## (tests/unit/test_particle_meetings.gd).
##
## find(moves, reach, cap, busy, met):
##   moves  one per particle on the board, {id: int, type: int, from:
##          Vector2, to: Vector2}: where it is when the step starts and where
##          it lands, in CELLS (cell (x, y) spans x..x+1, so a cell centre is
##          x + 0.5; layer pixels / cell size). A particle that stays has
##          from == to. List the leads of stacks first: where many share a
##          cell, the first of each type stands for it.
##   reach  cells: a pair counts when its types differ and its closest
##          approach during the step, in closed form for two straight moves,
##          is under `reach`.
##   cap    the most to return (the room left: cap_for(level) less the
##          meetings alive).
##   busy   ids that are in a meeting now: a particle is in one at a time.
##          Read only.
##   met    pairs Vector2i(lower id, higher id) that have had their moment in
##          this replay. find() adds EVERY pair it finds within reach, shown
##          or not: a pair meets once, and one left out (the cap, a busy
##          particle, a nearer pair) is left out for good, because its moment
##          passes. So a Prism's two types, which travel on together, show
##          the look once as they leave and not again every step.
##   returns {a: int, b: int (a < b), type_a, type_b, t: float (0..1 of the
##          step at which they are closest), at: Vector2 (the middle between
##          them then, cells), gap: float (cells)}, nearest first (then by
##          ids), each particle at most once, at most `cap`.
##   stats  optional: gets "pair_tests" (closest-approach tests made) and
##          "looked" (bucket entries looked at), for the tests.
##
## THE WORK IS LINEAR. Each move is put in a hash of cells under its `from`
## cell, its `to` cell and, for a move of two cells (Excited), the cell
## between: at most 3 entries. A bucket holds at most one move per type (a
## stack of twelve is one entry), so at most BUCKET_MAX. Each move then looks
## only at the buckets of its own cells and of the cells within span(reach)
## of them (1 cell at REACH), and makes at most PAIR_TESTS_MAX tests: at most
## 12 x n tests and look_max(reach) x n bucket entries for n moves.

const LookLevel := preload("res://src/ui/look/look_level.gd")

## Cells: two types that come nearer than this meet. (At 0.9 only 8 of the
## 25 stored solutions show any; the mock's single lane uses 2.4.)
const REACH: float = 1.5
## Meetings alive at once at Full and at Light.
const CAP_FULL: int = 6
const CAP_LIGHT: int = 3
## Moves one bucket holds (one per particle type).
const BUCKET_MAX: int = 4
## Closest-approach tests one move makes.
const PAIR_TESTS_MAX: int = 12


## The most meetings alive at a look level (LookLevel.FULL, ...): CAP_FULL,
## CAP_LIGHT, or none (reduced motion, high contrast).
static func cap_for(level: StringName) -> int:
	if LookLevel.meeting_thread(level):
		return CAP_FULL
	if LookLevel.meeting_tint(level):
		return CAP_LIGHT
	return 0


## How many cells round its own cells a move looks at for `reach`.
static func span(reach: float) -> int:
	return maxi(0, ceili(reach - 0.5))


## The most bucket entries one move looks at for `reach`.
static func look_max(reach: float) -> int:
	var side: int = span(reach) * 2 + 1
	return 3 * side * side * BUCKET_MAX


## When two straight moves are closest: {t: 0..1 of the step, gap: cells,
## at: the middle between them then}. Two that keep their distance (they
## travel together, or neither moves) are closest at t = 0.
static func closest(from_a: Vector2, to_a: Vector2, from_b: Vector2, to_b: Vector2) -> Dictionary:
	var apart: Vector2 = from_a - from_b
	var drift: Vector2 = (to_a - from_a) - (to_b - from_b)
	var speed: float = drift.length_squared()
	var t: float = 0.0
	if speed > 0.000001:
		t = clampf(-apart.dot(drift) / speed, 0.0, 1.0)
	var at_a: Vector2 = from_a.lerp(to_a, t)
	var at_b: Vector2 = from_b.lerp(to_b, t)
	return {"t": t, "gap": at_a.distance_to(at_b), "at": (at_a + at_b) * 0.5}


## The meetings of one cascade step (see the header).
static func find(
		moves: Array[Dictionary], reach: float, cap: int, busy: Dictionary[int, bool],
		met: Dictionary[Vector2i, bool], stats: Dictionary = {}) -> Array[Dictionary]:
	var tests: int = 0
	var looked: int = 0
	var count: int = moves.size()
	# The hash of cells: cell -> indexes of moves, one per type.
	var buckets: Dictionary[Vector2i, PackedInt32Array] = {}
	var own: Array[PackedVector2Array] = []
	for index: int in count:
		var move: Dictionary = moves[index]
		var cells: PackedVector2Array = _cells_of(move["from"], move["to"])
		own.append(cells)
		var type: int = int(move["type"])
		for at: Vector2 in cells:
			var cell: Vector2i = Vector2i(at)
			var bucket: PackedInt32Array = buckets.get(cell, PackedInt32Array())
			if bucket.size() >= BUCKET_MAX:
				continue
			var held: bool = false
			for other: int in bucket:
				if int(moves[other]["type"]) == type:
					held = true
					break
			if not held:
				bucket.append(index)
				buckets[cell] = bucket
	var around: int = span(reach)
	var seen: Dictionary[Vector2i, bool] = {}
	var pairs: Array[Dictionary] = []
	for index: int in count:
		var move: Dictionary = moves[index]
		var type: int = int(move["type"])
		var id: int = int(move["id"])
		var made: int = 0
		var visited: Dictionary[Vector2i, bool] = {}
		for at: Vector2 in own[index]:
			if made >= PAIR_TESTS_MAX:
				break
			var home: Vector2i = Vector2i(at)
			for dy: int in range(-around, around + 1):
				for dx: int in range(-around, around + 1):
					var cell: Vector2i = home + Vector2i(dx, dy)
					if visited.has(cell) or not buckets.has(cell):
						continue
					visited[cell] = true
					for other: int in buckets[cell]:
						looked += 1
						if other == index or made >= PAIR_TESTS_MAX:
							continue
						var with: Dictionary = moves[other]
						if int(with["type"]) == type:
							continue
						var key: Vector2i = Vector2i(mini(index, other), maxi(index, other))
						if seen.has(key):
							continue
						seen[key] = true
						made += 1
						tests += 1
						var other_id: int = int(with["id"])
						var pair: Vector2i = Vector2i(mini(id, other_id), maxi(id, other_id))
						if id == other_id or met.has(pair):
							continue
						var near: Dictionary = closest(move["from"], move["to"], with["from"], with["to"])
						if float(near["gap"]) >= reach:
							continue
						met[pair] = true
						var first: Dictionary = move if id < other_id else with
						var second: Dictionary = with if id < other_id else move
						pairs.append({
							"a": pair.x, "b": pair.y, "type_a": int(first["type"]), "type_b": int(second["type"]),
							"t": near["t"], "at": near["at"], "gap": near["gap"],
						})
	stats["pair_tests"] = tests
	stats["looked"] = looked
	pairs.sort_custom(_nearer)
	var found: Array[Dictionary] = []
	var taken: Dictionary[int, bool] = {}
	for pair: Dictionary in pairs:
		if found.size() >= cap:
			break
		var a: int = pair["a"]
		var b: int = pair["b"]
		if busy.has(a) or busy.has(b) or taken.has(a) or taken.has(b):
			continue
		taken[a] = true
		taken[b] = true
		found.append(pair)
	return found


# The cells of one move as their top left corners: from, to and, for a move
# of two cells, the one between (as Vector2 so they pack; whole numbers).
static func _cells_of(from: Vector2, to: Vector2) -> PackedVector2Array:
	var cells: PackedVector2Array = PackedVector2Array()
	var first: Vector2 = from.floor()
	var last: Vector2 = to.floor()
	cells.append(first)
	if last != first:
		cells.append(last)
		var between: Vector2 = ((from + to) * 0.5).floor()
		if between != first and between != last:
			cells.append(between)
	return cells


# Nearest first; equal gaps by the lower ids, so the order never depends on
# the order of the moves.
static func _nearer(left: Dictionary, right: Dictionary) -> bool:
	var gap_left: float = left["gap"]
	var gap_right: float = right["gap"]
	if not is_equal_approx(gap_left, gap_right):
		return gap_left < gap_right
	if int(left["a"]) != int(right["a"]):
		return int(left["a"]) < int(right["a"])
	return int(left["b"]) < int(right["b"])
