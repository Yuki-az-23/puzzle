extends RefCounted
## Follow me: the pure model of the demo the board plays (spec 15.30 as
## amended 2026-12-11 and 2026-12-12; whether a visit shows it is
## TutorialPolicy). Static functions only: no
## scene tree, no autoload, no state, nothing random. The board owns the
## clock and the drawing; this script says WHAT to show.
##
## It is a look and a sentence, never a rule and never a hint: no score, no
## hint count, no ActionLog event and no play data field reads it, and
## GameSession knows nothing of it.
##
## INPUT. An "arrangement" is an Array of {type: int (GameTypes.OpType),
## pos: Vector2i, dir: Vector2i} with an optional `order: int`, as
## HintPlanner.arrangement_of() / target_arrangement() give them; the board's
## own snapshots (OperatorBase.snapshot(), no `order`) are taken too. The
## TARGET is HintPlanner.target_arrangement(level, turn): its `order` is the
## order in which the stored solution last touched each cell. `session` is
## asked only for stock_remaining(); null means "stock unknown", and a place
## is then always allowed (tests of the pure rules).
##
## THE DIFF (its own, not HintPlanner.corrections_between(), which gives both
## a move and a place for one cell, removes a moved source and carries the
## target facing on a move). For each target entry, in stored order:
##   - same type and facing on the cell: matched, nothing to show;
##   - same type, other facing: a TURN;
##   - empty cell, or another type on it (that operator is a spare and leaves
##     the cell first): a MOVE from the nearest spare of that type
##     (Manhattan, row-major ties; a spare feeds one move only), else a PLACE
##     while stock is left, else nothing can be done (the mark stays, there
##     is no step).
## A "spare" is an operator on a cell the target does not use, or of another
## type than the target wants there. Spares no move took are not wanted at
## all (the target has fewer of their type than the board): each is a REMOVE
## (spec 15.30 as amended 2026-12-12, the teaching levels from 13 on) and an
## EXTRA mark. A move is always preferred to a removal and a place, so a
## removal never frees stock a place of its own type needs, only a cell.
##
## STEPS: steps() -> [{kind, type, pos, from, dir_from, dir, taps}].
##   kind      KIND_PLACE / KIND_MOVE / KIND_TURN / KIND_REMOVE
##   pos       the target cell (a removal: the cell it empties); `from` the
##             source of a move, else == pos
##   dir_from  the facing the operator has before any tap: the place
##             direction for a place, the source's facing for a move, the
##             facing on the board for a turn and a removal
##   dir       the target facing (a removal: its facing, == dir_from)
##   taps      cw_taps(dir_from, dir): one tap turns one step clockwise; 0
##             for a removal
## THE ORDER. Steps can depend on each other: a place or a move onto a cell
## comes after the move or removal that empties it, and no place may take
## more of a type than the stock holds at that point (a removal gives one
## back). Among the orders that keep both, the one with the fewest taps,
## played by the player's rules: a place appears facing the place direction
## (GameBoard._place_dir, given as `place_dir`), a move keeps its facing, and
## a step WITH taps leaves the place direction on its target facing (a step
## with none, a removal too, leaves it alone). Up to PERMUTE_MAX steps every
## order is tried and ties keep the stored order (the targets in stored
## order, then the removals row-major: a removal that empties nothing a
## later step needs comes last); more steps keep the stored order as far as
## the dependencies allow. Two moves that would each wait for the other (two
## types trading cells) are untied by playing the first of them as a removal
## and a place (THE TRADE), and marks() shows that removal and place too.
##
## MARKS: marks() -> [{state, type, pos, dir, have_dir, from, waits}], the
## still picture: what is left to do, first the unmatched targets in stored
## order, then the extras row-major.
##   STATE_EMPTY  an operator is wanted on `pos` facing `dir` (the cell is
##                empty, or holds an operator of another type that leaves
##                it); `from` is the spare that goes there (have_dir its
##                facing), else == pos (have_dir Vector2i.ZERO).
##                `waits` (THE SWAP CELL): the type of the operator on `pos`
##                that must leave first, -1 when there is none to wait for
##   THE SWAP CELL (2026-12-12): where the target wants type B on a cell that
##                still holds an operator A of another type, the still picture
##                shows A leaving first and B's mark only once the cell is
##                empty: B's mark `waits` (A's type) and draws nothing while A
##                is an EXTRA there (removed) or moves to a cell whose own
##                mark leads, along such waits, to an extra or to a mark that
##                does not wait. Only marks that wait for each other in a ring
##                (two types trading cells, which the steps untie) do not
##                wait (waits -1), so the picture is never empty while there
##                is something to do. THE TRADE: two types trading cells
##                would be such a ring, but the diff unties it first (as the
##                steps do: the first stuck move becomes a place on its
##                target and an EXTRA on its source), so the marks, the
##                steps, the guide line and the cells' notes all say
##                "remove, move, place" (level 48 wave 4).
##   STATE_TURN   the operator on `pos` faces have_dir and should face `dir`
##                (waits -1)
##   STATE_EXTRA  the operator on `pos` (facing have_dir == dir) is not needed:
##                the steps remove it, so none is left once they are done
##                (waits -1)
## matches() is true exactly when marks() is empty for a target with no
## doubled cell.
##
## THE TIMELINE: duration(steps) and pose_at(steps, t), t in seconds from the
## start. LEAD_SEC of nothing; then per step: the ghost appears on `from`
## facing dir_from (APPEAR_SEC), slides to `pos` (SLIDE_SEC, a move only; the
## arrow shows while it appears and slides), one beat of TAP_SEC per tap (the
## facing snaps one step clockwise in the middle of the beat), and rests
## (REST_SEC). A removal: the ghost appears over the operator (APPEAR_SEC),
## the hold ring fills round it (REMOVE_HOLD_SEC, the player's own hold to
## remove), the ghost and the ring fade out together (REMOVE_FADE_SEC) and it
## rests. Then SETTLE_SEC during which the whole picture eases from
## PLAY_ALPHA to STILL_ALPHA, the strength of the still marks. No steps: no
## time (duration 0, the pose is done at once).
## THE FIT: a wave whose demo would last longer than FIT_SEC plays its lead,
## slides, taps and rests faster, all by one factor (tempo(), never under
## MIN_TEMPO), so that it lasts FIT_SEC; the appears, the hold, the fade and
## the settle never change (the light rule, and the real gesture). Every
## shipped wave of levels 1-19 is shorter than FIT_SEC and plays at tempo 1.
## pose_at() -> {
##   done_steps: int   steps whose time has ended (draw them as still ghosts
##                     on their target cells at `alpha`; a finished removal
##                     draws nothing)
##   alpha: float      the strength of those finished ghosts: PLAY_ALPHA
##                     while playing, easing to STILL_ALPHA during the settle
##   ghost: {type, at: Vector2 (in cells, fractional while it slides), dir,
##           alpha} the step being played, {} during the lead, the settle
##           and a removal's rest
##   arrow: {from: Vector2i, to: Vector2i} of a move while its ghost appears
##           and slides, else {}
##   tap:   {pos: Vector2i, t: float 0..1} during a tap beat, else {}
##   hold:  {pos: Vector2i, t: float 0..1 (the ring's fill), alpha: float
##           0..1} during a removal's hold (alpha 1) and fade (t 1, alpha
##           falling with the ghost), else {}
##   done:  bool       t has reached duration(): show the still marks
## }
## Appear, settle and a removal's fade are at least UiStyle.LIGHT_EASE_MIN
## (the unit test holds it, on the constants and over the timeline of every
## shipped wave; this script does not load the UI's style). The stated
## exceptions to the light rule are the tap ring and the hold ring (spec
## 15.30 as amended: pointer marks, not lights): `tap` is there for one beat
## per tap, only over a ghost that is whole and on its target cell, never in
## the lead, an appear, a slide, a rest or the settle, and a turn is at most
## three taps; `hold` only over a removal's ghost once it is whole, and it
## leaves with the ghost's fade, never faster.
##
## Tests: tests/unit/test_follow_plan.gd (the real level files 1-12 and the
## teaching levels).

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")

const KIND_PLACE: StringName = &"place"
const KIND_MOVE: StringName = &"move"
const KIND_TURN: StringName = &"turn"
const KIND_REMOVE: StringName = &"remove"

const STATE_EMPTY: StringName = &"empty"
const STATE_TURN: StringName = &"turn"
const STATE_EXTRA: StringName = &"extra"

# ----------------------------------------------------------------------------
# TEMPO (owner tunes these)
#
# The feel of the demo, in seconds. Nothing else in the game reads them but
# the board's follow driver and this script's timeline. The wave's countdown
# is held for exactly duration(steps) (WavePacer.HOLD_FOLLOW), so longer
# values cost the player nothing. Limits the unit test holds: APPEAR_SEC,
# SETTLE_SEC and REMOVE_FADE_SEC stay at or above 0.5 s (UiStyle.
# LIGHT_EASE_MIN: no light rises or falls faster; TAP_SEC and
# REMOVE_HOLD_SEC are free of it, the tap ring and the hold ring being
# pointer marks and the stated exceptions), FIT_SEC stays under MAX_SEC, and
# every shipped wave of levels 1-4 and of the teaching levels stays under
# MAX_SEC. With the values below the waves of levels 1-19 take 1.9 s to
# 5.5 s, at tempo 1 (the tables in tests/unit/test_follow_plan.gd pin each;
# change them with these).
# ----------------------------------------------------------------------------
## Dark pause before the first ghost: the player's eye arrives on the board.
const LEAD_SEC: float = 0.4
## A ghost eases in on its cell (>= 0.5).
const APPEAR_SEC: float = 0.6
## One tap beat: a ring on the cell, the facing snaps mid-beat.
const TAP_SEC: float = 0.45
## A moved ghost slides from its source to its target.
const SLIDE_SEC: float = 0.7
## A finished step holds still before the next one starts.
const REST_SEC: float = 0.3
## The whole picture eases down to the still marks (>= 0.5).
const SETTLE_SEC: float = 0.6
## A removal: the hold ring fills round the ghost, as long as the player's
## own hold to remove (GameBoard.LONG_PRESS_SECONDS).
const REMOVE_HOLD_SEC: float = 0.5
## A removal: the ghost and the ring fade out (>= 0.5).
const REMOVE_FADE_SEC: float = 0.5
## No shipped wave's demo may be as long as this.
const MAX_SEC: float = 6.0
## A wave longer than this plays its lead, slides, taps and rests faster
## (THE FIT): it then lasts this long. Under MAX_SEC.
const FIT_SEC: float = 5.8
## The fastest THE FIT plays those beats: this share of their time.
const MIN_TEMPO: float = 0.6
## Ghost strength while the demo plays, and of the still marks after it.
const PLAY_ALPHA: float = 0.62
const STILL_ALPHA: float = 0.36
# ---------------------------------------------------------------- end TEMPO

## Up to this many steps every order is tried (4! = 24 orders).
const PERMUTE_MAX: int = 4

## Stock when the session is unknown: a place is always allowed.
const _NO_LIMIT: int = 1 << 20
## "No cell" for _frees() / _fills().
const _NO_CELL: Vector2i = Vector2i(-1000000, -1000000)


## Taps that turn an operator facing `from` to face `to`, one step clockwise
## per tap: 0-3. 0 when either is not a unit direction.
static func cw_taps(from: Vector2i, to: Vector2i) -> int:
	var a: int = GameTypes.DIRECTIONS.find(from)
	var b: int = GameTypes.DIRECTIONS.find(to)
	if a < 0 or b < 0:
		return 0
	return (b - a + 4) % 4


## True when `current` is `target` exactly: the same operators on the same
## cells with the same facings, in any order (HintPlanner.arrangement_key()).
static func matches(current: Array, target: Array) -> bool:
	return HintPlanner.arrangement_key(_typed(current)) == HintPlanner.arrangement_key(_typed(target))


## True when every wave fired so far was the stored one: `history` holds one
## arrangement per fired wave (the board's snapshots), `targets` the stored
## arrangement of each wave from the first (HintPlanner.target_arrangements(
## level, 0, ...)). False when more waves were fired than are stored.
static func on_line(history: Array, targets: Array) -> bool:
	for i: int in history.size():
		if i >= targets.size():
			return false
		var fired: Array = history[i]
		var stored: Array = targets[i]
		if not matches(fired, stored):
			return false
	return true


## The still picture: what is left between `current` and `target` (MARKS in
## the header). Empty when they match.
static func marks(current: Array, target: Array, session: GameSession) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var found: Dictionary = _diff(current, target, session)
	var found_marks: Array = found["marks"]
	for mark: Dictionary in found_marks:
		out.append(mark)
	return out


## The moves that turn `current` into `target`, in the order that costs the
## fewest taps for a player whose placements face `place_dir` and that keeps
## the steps' dependencies (STEPS and THE ORDER in the header). Empty when
## they match or nothing can be done.
static func steps(current: Array, target: Array, session: GameSession, place_dir: Vector2i) -> Array[Dictionary]:
	var found: Dictionary = _diff(current, target, session)
	var items: Array = found["items"]
	var stock: Dictionary = found["stock"]
	var order: Array[int] = _first_order(items, stock)
	if items.size() > 1 and items.size() <= PERMUTE_MAX:
		# Orders come in lexicographic order of the stored positions, and
		# only a strictly cheaper one replaces the best: ties keep the
		# earliest order that keeps the dependencies (the stored one when
		# it does).
		var best: Array[int] = []
		var best_taps: int = _NO_LIMIT
		for candidate: Array[int] in _permutations(items.size()):
			if not _order_ok(items, candidate, stock):
				continue
			var cost: int = _taps_of(items, candidate, place_dir)
			if cost < best_taps:
				best_taps = cost
				best = candidate
		if not best.is_empty():
			order = best
	return _play(items, order, place_dir)


## The share of their plain time at which the lead, slides, taps and rests
## of `p_steps` play (THE FIT): 1 for a wave of at most FIT_SEC, else the
## factor that makes it last FIT_SEC, never under MIN_TEMPO.
static func tempo(p_steps: Array) -> float:
	if p_steps.is_empty():
		return 1.0
	var fixed: float = SETTLE_SEC
	var free: float = LEAD_SEC
	for step: Dictionary in p_steps:
		fixed += _step_fixed(step)
		free += _step_free(step)
	if fixed + free <= FIT_SEC or free <= 0.0:
		return 1.0
	return clampf((FIT_SEC - fixed) / free, MIN_TEMPO, 1.0)


## Seconds the demo of `p_steps` takes (THE TIMELINE, THE FIT). 0 with no
## steps.
static func duration(p_steps: Array) -> float:
	if p_steps.is_empty():
		return 0.0
	var scale: float = tempo(p_steps)
	var total: float = LEAD_SEC * scale + SETTLE_SEC
	for step: Dictionary in p_steps:
		total += _step_seconds(step, scale)
	return total


## What the demo of `p_steps` shows `t` seconds after its start (pose_at()
## in the header).
static func pose_at(p_steps: Array, t: float) -> Dictionary:
	var pose: Dictionary = {
		"done_steps": 0,
		"alpha": PLAY_ALPHA,
		"ghost": {},
		"arrow": {},
		"tap": {},
		"hold": {},
		"done": false,
	}
	var total: float = duration(p_steps)
	if p_steps.is_empty() or t >= total:
		pose["done_steps"] = p_steps.size()
		pose["alpha"] = STILL_ALPHA
		pose["done"] = true
		return pose
	var scale: float = tempo(p_steps)
	var now: float = maxf(t, 0.0)
	var lead: float = LEAD_SEC * scale
	if now < lead:
		return pose
	var start: float = lead
	for i: int in p_steps.size():
		var step: Dictionary = p_steps[i]
		var length: float = _step_seconds(step, scale)
		if now < start + length:
			pose["done_steps"] = i
			_fill_step_pose(pose, step, now - start, scale)
			return pose
		start += length
	# The settle: every step is done, the picture eases to its still strength.
	pose["done_steps"] = p_steps.size()
	pose["alpha"] = lerpf(PLAY_ALPHA, STILL_ALPHA, _ease(clampf((now - start) / SETTLE_SEC, 0.0, 1.0)))
	return pose


# ----------------------------------------------------------------------------
# The diff
# ----------------------------------------------------------------------------

## {items, marks, stock} for THE DIFF of the header. An item is a step
## without its order-dependent fields: {kind, type, pos, from, have_dir,
## dir}; have_dir is Vector2i.ZERO for a place (its facing is the place
## direction). `stock` is the stock left of every type an item places or
## removes, before any step (_NO_LIMIT without a session).
static func _diff(current: Array, target: Array, session: GameSession) -> Dictionary:
	var items: Array = []
	var found_marks: Array = []
	var current_at: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		current_at[entry_pos] = entry
	var wanted_list: Array[Dictionary] = _in_stored_order(target)
	var target_at: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in wanted_list:
		var entry_pos: Vector2i = entry["pos"]
		target_at[entry_pos] = entry
	# Operators the target does not want where they are, per type.
	var spare: Dictionary[int, Array] = {}
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		var spare_type: int = entry["type"]
		if target_at.has(entry_pos) and int(target_at[entry_pos]["type"]) == spare_type:
			continue
		if not spare.has(spare_type):
			spare[spare_type] = []
		spare[spare_type].append(entry_pos)
	var stock_left: Dictionary[int, int] = {}
	var stock: Dictionary = {}

	for wanted: Dictionary in wanted_list:
		var pos: Vector2i = wanted["pos"]
		var want_type: int = wanted["type"]
		var want_dir: Vector2i = wanted["dir"]
		if current_at.has(pos) and int(current_at[pos]["type"]) == want_type:
			var have_dir: Vector2i = current_at[pos]["dir"]
			if have_dir == want_dir:
				continue
			items.append(_item(KIND_TURN, want_type, pos, pos, have_dir, want_dir))
			found_marks.append(_mark(STATE_TURN, want_type, pos, want_dir, have_dir, pos))
			continue
		# The cell is empty, or holds a spare of another type that leaves it
		# first (THE ORDER).
		var sources: Array = spare.get(want_type, [])
		if not sources.is_empty():
			var from: Vector2i = _nearest(sources, pos)
			sources.erase(from)
			var from_dir: Vector2i = current_at[from]["dir"]
			items.append(_item(KIND_MOVE, want_type, pos, from, from_dir, want_dir))
			found_marks.append(_mark(STATE_EMPTY, want_type, pos, want_dir, from_dir, from))
			continue
		if not stock_left.has(want_type):
			stock_left[want_type] = session.stock_remaining(want_type) if session != null else _NO_LIMIT
			stock[want_type] = stock_left[want_type]
		if stock_left[want_type] > 0:
			stock_left[want_type] -= 1
			items.append(_item(KIND_PLACE, want_type, pos, pos, Vector2i.ZERO, want_dir))
		found_marks.append(_mark(STATE_EMPTY, want_type, pos, want_dir, Vector2i.ZERO, pos))

	# What no move took is not wanted at all: a removal, after the targets.
	var extras: Array[Vector2i] = []
	for cells: Array in spare.values():
		for cell: Vector2i in cells:
			extras.append(cell)
	extras.sort_custom(_row_major)
	for cell: Vector2i in extras:
		var extra: Dictionary = current_at[cell]
		var extra_type: int = extra["type"]
		var extra_dir: Vector2i = extra["dir"]
		items.append(_item(KIND_REMOVE, extra_type, cell, cell, extra_dir, extra_dir))
		found_marks.append(_mark(STATE_EXTRA, extra_type, cell, extra_dir, extra_dir, cell))
		if not stock.has(extra_type):
			stock[extra_type] = session.stock_remaining(extra_type) if session != null else _NO_LIMIT
	# THE TRADE (two types trading cells): the steps play the first stuck
	# move as a removal and a place, and the still picture says the same (a
	# place mark on its target and an extra mark on its source), so the
	# guide line, the cells' notes and the marks never disagree.
	for move: Dictionary in _untie(items, stock, session):
		var target_cell: Vector2i = move["pos"]
		var source_cell: Vector2i = move["from"]
		for mark: Dictionary in found_marks:
			if StringName(mark["state"]) == STATE_EMPTY and mark["pos"] == target_cell and mark["from"] == source_cell:
				mark["from"] = target_cell
				mark["have_dir"] = Vector2i.ZERO
				break
		found_marks.append(_mark(STATE_EXTRA, int(move["type"]), source_cell, move["have_dir"], move["have_dir"], source_cell))
	_sort_extras(found_marks)
	_mark_waits(found_marks, current_at)
	return {"items": items, "marks": found_marks, "stock": stock}


## The extras at the end of `found_marks` in row-major order (MARKS: the
## unmatched targets in stored order, then the extras row-major).
static func _sort_extras(found_marks: Array) -> void:
	var targets: Array = []
	var extras: Array = []
	for mark: Dictionary in found_marks:
		if StringName(mark["state"]) == STATE_EXTRA:
			extras.append(mark)
		else:
			targets.append(mark)
	extras.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _row_major(a["pos"], b["pos"]))
	found_marks.clear()
	found_marks.append_array(targets)
	found_marks.append_array(extras)


## THE SWAP CELL (MARKS in the header): sets `waits` on every STATE_EMPTY
## mark whose cell still holds an operator of another type that is shown
## leaving first. That operator is an extra (no mark takes it: removed), or
## it moves to the cell of another mark; following those moves ends on an
## extra or a mark whose cell is free (the mark waits), or comes back round
## (a ring: no mark of it waits).
static func _mark_waits(found_marks: Array, current_at: Dictionary[Vector2i, Dictionary]) -> void:
	# Where the operator on a cell goes: the cell of the mark it feeds.
	var goes_to: Dictionary[Vector2i, Vector2i] = {}
	for mark: Dictionary in found_marks:
		var from: Vector2i = mark["from"]
		var at: Vector2i = mark["pos"]
		if StringName(mark["state"]) == STATE_EMPTY and from != at:
			goes_to[from] = at
	for mark: Dictionary in found_marks:
		if StringName(mark["state"]) != STATE_EMPTY:
			continue
		var pos: Vector2i = mark["pos"]
		if not current_at.has(pos) or int(current_at[pos]["type"]) == int(mark["type"]):
			continue
		var cell: Vector2i = pos
		var seen: Dictionary[Vector2i, bool] = {}
		var waits: bool = false
		while true:
			seen[cell] = true
			if not goes_to.has(cell):
				waits = true  # the operator there is an extra: removed first
				break
			var next: Vector2i = goes_to[cell]
			if not current_at.has(next):
				waits = true  # it moves to a free cell: that move leads
				break
			if seen.has(next):
				break  # a ring: nothing leads, so nothing waits
			cell = next
		if waits:
			mark["waits"] = int(current_at[pos]["type"])


static func _item(kind: StringName, op_type: int, pos: Vector2i, from: Vector2i, have_dir: Vector2i, dir: Vector2i) -> Dictionary:
	return {"kind": kind, "type": op_type, "pos": pos, "from": from, "have_dir": have_dir, "dir": dir}


static func _mark(state: StringName, op_type: int, pos: Vector2i, dir: Vector2i, have_dir: Vector2i, from: Vector2i) -> Dictionary:
	return {"state": state, "type": op_type, "pos": pos, "dir": dir, "have_dir": have_dir, "from": from, "waits": -1}


## `target` sorted by its `order` (0 when an entry has none), entries of one
## order kept as they came.
static func _in_stored_order(target: Array) -> Array[Dictionary]:
	var indexed: Array = []
	for i: int in target.size():
		var entry: Dictionary = target[i]
		indexed.append([int(entry.get("order", 0)), i])
	indexed.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		return int(a[1]) < int(b[1]))
	var out: Array[Dictionary] = []
	for pair: Array in indexed:
		var entry: Dictionary = target[int(pair[1])]
		out.append(entry)
	return out


static func _typed(arrangement: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in arrangement:
		out.append(entry)
	return out


static func _row_major(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x


## The cell of `cells` (Vector2i) nearest to `to` (Manhattan; row-major ties).
static func _nearest(cells: Array, to: Vector2i) -> Vector2i:
	var best: Vector2i = cells[0]
	var best_distance: int = absi(best.x - to.x) + absi(best.y - to.y)
	for cell: Vector2i in cells:
		var distance: int = absi(cell.x - to.x) + absi(cell.y - to.y)
		if distance < best_distance or (distance == best_distance and _row_major(cell, best)):
			best = cell
			best_distance = distance
	return best


# ----------------------------------------------------------------------------
# The order
# ----------------------------------------------------------------------------

## The cell `item` leaves empty (a move's source, a removal's cell), or
## _NO_CELL.
static func _frees(item: Dictionary) -> Vector2i:
	var kind: StringName = item["kind"]
	if kind == KIND_MOVE:
		return item["from"]
	if kind == KIND_REMOVE:
		return item["pos"]
	return _NO_CELL


## The cell `item` puts an operator on (a place's, a move's target), or
## _NO_CELL.
static func _fills(item: Dictionary) -> Vector2i:
	var kind: StringName = item["kind"]
	if kind == KIND_MOVE or kind == KIND_PLACE:
		return item["pos"]
	return _NO_CELL


## True when `order` plays `items` with every cell emptied before it is
## filled and never more places of a type than `stock` holds at that point.
static func _order_ok(items: Array, order: Array[int], stock: Dictionary) -> bool:
	var done: Dictionary[int, bool] = {}
	var left: Dictionary = stock.duplicate()
	for index: int in order:
		if not _ready(items, index, done, left):
			return false
		_take(items[index], left)
		done[index] = true
	return true


## Whether item `index` can be played once the items in `done` are, with
## `left` the stock at that point.
static func _ready(items: Array, index: int, done: Dictionary[int, bool], left: Dictionary) -> bool:
	var item: Dictionary = items[index]
	var cell: Vector2i = _fills(item)
	if cell != _NO_CELL:
		for other: int in items.size():
			if other != index and not done.has(other) and _frees(items[other]) == cell:
				return false
	if StringName(item["kind"]) == KIND_PLACE and int(left.get(int(item["type"]), _NO_LIMIT)) <= 0:
		return false
	return true


## The stock change of playing `item` on `left`.
static func _take(item: Dictionary, left: Dictionary) -> void:
	var op_type: int = item["type"]
	if not left.has(op_type):
		return
	var kind: StringName = item["kind"]
	if kind == KIND_PLACE:
		left[op_type] = int(left[op_type]) - 1
	elif kind == KIND_REMOVE:
		left[op_type] = int(left[op_type]) + 1


## The stored order as far as the dependencies allow: each time the first
## item that can be played. Items that can never be played (only while
## _untie() has not run) are left out.
static func _first_order(items: Array, stock: Dictionary) -> Array[int]:
	var order: Array[int] = []
	var done: Dictionary[int, bool] = {}
	var left: Dictionary = stock.duplicate()
	while order.size() < items.size():
		var next: int = -1
		for index: int in items.size():
			if not done.has(index) and _ready(items, index, done, left):
				next = index
				break
		if next < 0:
			break
		_take(items[next], left)
		done[next] = true
		order.append(next)
	return order


## Unties moves that wait for each other (two types trading cells): while
## the stored order gets stuck, the first move it cannot play becomes a
## place on its target and a removal on its source (appended), which gives
## the stock that place needs back first. Returns the moves it untied (as
## they were), so _diff() can make the marks say the same.
static func _untie(items: Array, stock: Dictionary, session: GameSession) -> Array[Dictionary]:
	var untied: Array[Dictionary] = []
	for guard: int in items.size():
		var order: Array[int] = _first_order(items, stock)
		if order.size() == items.size():
			return untied
		var stuck: int = -1
		for index: int in items.size():
			if not order.has(index) and StringName(items[index]["kind"]) == KIND_MOVE:
				stuck = index
				break
		if stuck < 0:
			return untied
		var move: Dictionary = items[stuck]
		untied.append(move)
		var op_type: int = move["type"]
		var from: Vector2i = move["from"]
		var from_dir: Vector2i = move["have_dir"]
		items[stuck] = _item(KIND_PLACE, op_type, move["pos"], move["pos"], Vector2i.ZERO, move["dir"])
		items.append(_item(KIND_REMOVE, op_type, from, from, from_dir, from_dir))
		if not stock.has(op_type):
			stock[op_type] = session.stock_remaining(op_type) if session != null else _NO_LIMIT
	return untied


## `items` in `order` as steps, played by the player's rules from `place_dir`.
static func _play(items: Array, order: Array[int], place_dir: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var facing: Vector2i = place_dir
	for index: int in order:
		var item: Dictionary = items[index]
		var dir: Vector2i = item["dir"]
		var dir_from: Vector2i = item["have_dir"]
		if StringName(item["kind"]) == KIND_PLACE:
			dir_from = facing
		var taps: int = cw_taps(dir_from, dir)
		if taps > 0:
			facing = dir
		out.append({
			"kind": item["kind"],
			"type": item["type"],
			"pos": item["pos"],
			"from": item["from"],
			"dir_from": dir_from,
			"dir": dir,
			"taps": taps,
		})
	return out


static func _taps_of(items: Array, order: Array[int], place_dir: Vector2i) -> int:
	var total: int = 0
	for step: Dictionary in _play(items, order, place_dir):
		total += int(step["taps"])
	return total


## Every order of 0 .. count - 1, in lexicographic order.
static func _permutations(count: int) -> Array:
	var out: Array = []
	var prefix: Array[int] = []
	_permute(count, prefix, out)
	return out


static func _permute(count: int, prefix: Array[int], out: Array) -> void:
	if prefix.size() == count:
		out.append(prefix.duplicate())
		return
	for i: int in count:
		if prefix.has(i):
			continue
		prefix.append(i)
		_permute(count, prefix, out)
		prefix.pop_back()


# ----------------------------------------------------------------------------
# The timeline
# ----------------------------------------------------------------------------

## The seconds of `step` that THE FIT never changes: its appear, and a
## removal's hold and fade.
static func _step_fixed(step: Dictionary) -> float:
	var seconds: float = APPEAR_SEC
	if StringName(step.get("kind", KIND_PLACE)) == KIND_REMOVE:
		seconds += REMOVE_HOLD_SEC + REMOVE_FADE_SEC
	return seconds


## The seconds of `step` that THE FIT plays faster: its slide, taps and rest.
static func _step_free(step: Dictionary) -> float:
	var seconds: float = float(int(step.get("taps", 0))) * TAP_SEC + REST_SEC
	if StringName(step.get("kind", KIND_PLACE)) == KIND_MOVE:
		seconds += SLIDE_SEC
	return seconds


static func _step_seconds(step: Dictionary, scale: float = 1.0) -> float:
	return _step_fixed(step) + _step_free(step) * scale


## Fills ghost, arrow, tap and hold of `pose` for `step`, `local` seconds
## into it, its free beats at `scale` of their time (THE FIT).
static func _fill_step_pose(pose: Dictionary, step: Dictionary, local: float, scale: float = 1.0) -> void:
	var pos: Vector2i = step["pos"]
	var from: Vector2i = step["from"]
	var kind: StringName = step["kind"]
	var is_move: bool = kind == KIND_MOVE
	var taps: int = step["taps"]
	var tap_sec: float = TAP_SEC * scale
	var at: Vector2 = Vector2(from)
	var dir: Vector2i = step["dir_from"]
	var alpha: float = PLAY_ALPHA
	var left: float = local
	if left < APPEAR_SEC:
		alpha = PLAY_ALPHA * _ease(left / APPEAR_SEC)
		if is_move:
			pose["arrow"] = {"from": from, "to": pos}
	elif kind == KIND_REMOVE:
		left -= APPEAR_SEC
		at = Vector2(pos)
		if left < REMOVE_HOLD_SEC:
			pose["hold"] = {"pos": pos, "t": clampf(left / REMOVE_HOLD_SEC, 0.0, 1.0), "alpha": 1.0}
		elif left < REMOVE_HOLD_SEC + REMOVE_FADE_SEC:
			var fade: float = 1.0 - _ease((left - REMOVE_HOLD_SEC) / REMOVE_FADE_SEC)
			alpha = PLAY_ALPHA * fade
			pose["hold"] = {"pos": pos, "t": 1.0, "alpha": fade}
		else:
			# Gone: the rest after a removal shows nothing.
			return
	else:
		left -= APPEAR_SEC
		var slide: float = SLIDE_SEC * scale if is_move else 0.0
		if left < slide:
			at = Vector2(from).lerp(Vector2(pos), _ease(left / slide))
			pose["arrow"] = {"from": from, "to": pos}
		else:
			left -= slide
			at = Vector2(pos)
			var beat: int = int(floor(left / tap_sec)) if tap_sec > 0.0 else taps
			if beat < taps:
				var beat_t: float = clampf(left / tap_sec - float(beat), 0.0, 1.0)
				pose["tap"] = {"pos": pos, "t": beat_t}
				for i: int in beat + (1 if beat_t >= 0.5 else 0):
					dir = GameTypes.rotate_cw(dir)
			else:
				dir = step["dir"]
	pose["ghost"] = {"type": step["type"], "at": at, "dir": dir, "alpha": alpha}


## Smooth ease in and out, 0..1.
static func _ease(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
