extends RefCounted
## Follow me: the pure model of the demo the board plays on levels 1-12 after
## a try that was not won (spec 15.30 as amended 2026-12-11; whether a visit
## shows it is TutorialPolicy.follow_at_start()). Static functions only: no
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
##   - empty cell: a MOVE from the nearest spare of that type (Manhattan,
##     row-major ties; a spare feeds one move only), else a PLACE while stock
##     is left, else nothing can be done (the mark stays, there is no step);
##   - another type on the cell: no step (that operator is a spare).
## A "spare" is an operator on a cell the target does not use, or of another
## type than the target wants there. Spares no move took are EXTRA marks,
## never steps: the demo never shows a removal.
##
## STEPS: steps() -> [{kind, type, pos, from, dir_from, dir, taps}].
##   kind      KIND_PLACE / KIND_MOVE / KIND_TURN
##   pos       the target cell; `from` the source of a move, else == pos
##   dir_from  the facing the operator has before any tap: the place
##             direction for a place, the source's facing for a move, the
##             facing on the board for a turn
##   dir       the target facing
##   taps      cw_taps(dir_from, dir): one tap turns one step clockwise
## THE ORDER is the one with the fewest taps, played by the player's rules:
## a place appears facing the place direction (GameBoard._place_dir, given as
## `place_dir`), a move keeps its facing, and a step WITH taps leaves the
## place direction on its target facing (a step with none leaves it alone).
## Up to PERMUTE_MAX steps every order is tried and ties keep the stored
## order; more steps keep the stored order. Steps never depend on each other:
## a move's source is never a target cell of its type.
##
## MARKS: marks() -> [{state, type, pos, dir, have_dir, from}], the still
## picture: what is left to do, first the unmatched targets in stored order,
## then the extras row-major.
##   STATE_EMPTY  an operator is wanted on the empty cell `pos` facing `dir`;
##                `from` is the spare that goes there (have_dir its facing),
##                else == pos (have_dir Vector2i.ZERO)
##   STATE_TURN   the operator on `pos` faces have_dir and should face `dir`
##   STATE_EXTRA  the operator on `pos` (facing have_dir == dir) is not needed
## matches() is true exactly when marks() is empty for a target with no
## doubled cell.
##
## THE TIMELINE: duration(steps) and pose_at(steps, t), t in seconds from the
## start. LEAD_SEC of nothing; then per step: the ghost appears on `from`
## facing dir_from (APPEAR_SEC), slides to `pos` (SLIDE_SEC, a move only; the
## arrow shows while it appears and slides), one beat of TAP_SEC per tap (the
## facing snaps one step clockwise in the middle of the beat), and rests
## (REST_SEC); then SETTLE_SEC during which the whole picture eases from
## PLAY_ALPHA to STILL_ALPHA, the strength of the still marks. No steps: no
## time (duration 0, the pose is done at once).
## pose_at() -> {
##   done_steps: int   steps whose time has ended (draw them as still ghosts
##                     on their target cells at `alpha`)
##   alpha: float      the strength of those finished ghosts: PLAY_ALPHA
##                     while playing, easing to STILL_ALPHA during the settle
##   ghost: {type, at: Vector2 (in cells, fractional while it slides), dir,
##           alpha} the step being played, {} during the lead and the settle
##   arrow: {from: Vector2i, to: Vector2i} of a move while its ghost appears
##           and slides, else {}
##   tap:   {pos: Vector2i, t: float 0..1} during a tap beat, else {}
##   done:  bool       t has reached duration(): show the still marks
## }
## Appear and settle are at least UiStyle.LIGHT_EASE_MIN (the unit test
## holds it, on the constants and over the timeline of every shipped wave;
## this script does not load the UI's style). The one stated exception to
## the light rule is the tap ring (spec 15.30 as amended: a pointer mark,
## not a light): `tap` is there for one beat per tap, only over a ghost that
## is whole and on its target cell, never in the lead, an appear, a slide, a
## rest or the settle, and a turn is at most three taps.
##
## Tests: tests/unit/test_follow_plan.gd (the real level files 1-12).

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")

const KIND_PLACE: StringName = &"place"
const KIND_MOVE: StringName = &"move"
const KIND_TURN: StringName = &"turn"

const STATE_EMPTY: StringName = &"empty"
const STATE_TURN: StringName = &"turn"
const STATE_EXTRA: StringName = &"extra"

# ----------------------------------------------------------------------------
# TEMPO (owner tunes these)
#
# The feel of the demo, in seconds. Nothing else in the game reads them but
# the board's follow driver and this script's timeline. The wave's countdown
# is held for exactly duration(steps) (WavePacer.HOLD_FOLLOW), so longer
# values cost the player nothing. Two limits the unit test holds:
# APPEAR_SEC and SETTLE_SEC stay at or above 0.5 s (UiStyle.LIGHT_EASE_MIN:
# no light rises or falls faster; TAP_SEC is free of it, the tap ring being
# a pointer mark and the stated exception), and every shipped wave of levels 1-12
# stays under MAX_SEC. With the values below the waves take 1.9 s to 5.3 s
# (the table in tests/unit/test_follow_plan.gd pins each; change it with
# these).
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
## No shipped wave's demo may be as long as this.
const MAX_SEC: float = 6.0
## Ghost strength while the demo plays, and of the still marks after it.
const PLAY_ALPHA: float = 0.62
const STILL_ALPHA: float = 0.36
# ---------------------------------------------------------------- end TEMPO

## Up to this many steps every order is tried (4! = 24 orders).
const PERMUTE_MAX: int = 4

## Stock when the session is unknown: a place is always allowed.
const _NO_LIMIT: int = 1 << 20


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
## fewest taps for a player whose placements face `place_dir` (STEPS and THE
## ORDER in the header). Empty when they match or nothing can be done.
static func steps(current: Array, target: Array, session: GameSession, place_dir: Vector2i) -> Array[Dictionary]:
	var found: Dictionary = _diff(current, target, session)
	var items: Array = found["items"]
	var order: Array[int] = []
	for i: int in items.size():
		order.append(i)
	if items.size() > 1 and items.size() <= PERMUTE_MAX:
		var best: Array[int] = order.duplicate()
		var best_taps: int = _taps_of(items, order, place_dir)
		# Orders come in lexicographic order of the stored positions, and
		# only a strictly cheaper one replaces the best: ties keep the
		# stored order.
		for candidate: Array[int] in _permutations(items.size()):
			var cost: int = _taps_of(items, candidate, place_dir)
			if cost < best_taps:
				best_taps = cost
				best = candidate
		order = best
	return _play(items, order, place_dir)


## Seconds the demo of `p_steps` takes (THE TIMELINE). 0 with no steps.
static func duration(p_steps: Array) -> float:
	if p_steps.is_empty():
		return 0.0
	var total: float = LEAD_SEC + SETTLE_SEC
	for step: Dictionary in p_steps:
		total += _step_seconds(step)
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
		"done": false,
	}
	var total: float = duration(p_steps)
	if p_steps.is_empty() or t >= total:
		pose["done_steps"] = p_steps.size()
		pose["alpha"] = STILL_ALPHA
		pose["done"] = true
		return pose
	var now: float = maxf(t, 0.0)
	if now < LEAD_SEC:
		return pose
	var start: float = LEAD_SEC
	for i: int in p_steps.size():
		var step: Dictionary = p_steps[i]
		var length: float = _step_seconds(step)
		if now < start + length:
			pose["done_steps"] = i
			_fill_step_pose(pose, step, now - start)
			return pose
		start += length
	# The settle: every step is done, the picture eases to its still strength.
	pose["done_steps"] = p_steps.size()
	pose["alpha"] = lerpf(PLAY_ALPHA, STILL_ALPHA, _ease(clampf((now - start) / SETTLE_SEC, 0.0, 1.0)))
	return pose


# ----------------------------------------------------------------------------
# The diff
# ----------------------------------------------------------------------------

## {items, marks} for THE DIFF of the header. An item is a step without its
## order-dependent fields: {kind, type, pos, from, have_dir, dir}; have_dir
## is Vector2i.ZERO for a place (its facing is the place direction).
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

	for wanted: Dictionary in wanted_list:
		var pos: Vector2i = wanted["pos"]
		var want_type: int = wanted["type"]
		var want_dir: Vector2i = wanted["dir"]
		if current_at.has(pos):
			var have: Dictionary = current_at[pos]
			var have_dir: Vector2i = have["dir"]
			if int(have["type"]) != want_type:
				continue
			if have_dir == want_dir:
				continue
			items.append({"kind": KIND_TURN, "type": want_type, "pos": pos, "from": pos, "have_dir": have_dir, "dir": want_dir})
			found_marks.append(_mark(STATE_TURN, want_type, pos, want_dir, have_dir, pos))
			continue
		var sources: Array = spare.get(want_type, [])
		if not sources.is_empty():
			var from: Vector2i = _nearest(sources, pos)
			sources.erase(from)
			var from_dir: Vector2i = current_at[from]["dir"]
			items.append({"kind": KIND_MOVE, "type": want_type, "pos": pos, "from": from, "have_dir": from_dir, "dir": want_dir})
			found_marks.append(_mark(STATE_EMPTY, want_type, pos, want_dir, from_dir, from))
			continue
		if not stock_left.has(want_type):
			stock_left[want_type] = session.stock_remaining(want_type) if session != null else _NO_LIMIT
		if stock_left[want_type] > 0:
			stock_left[want_type] -= 1
			items.append({"kind": KIND_PLACE, "type": want_type, "pos": pos, "from": pos, "have_dir": Vector2i.ZERO, "dir": want_dir})
		found_marks.append(_mark(STATE_EMPTY, want_type, pos, want_dir, Vector2i.ZERO, pos))

	var extras: Array[Vector2i] = []
	for cells: Array in spare.values():
		for cell: Vector2i in cells:
			extras.append(cell)
	extras.sort_custom(_row_major)
	for cell: Vector2i in extras:
		var extra: Dictionary = current_at[cell]
		var extra_dir: Vector2i = extra["dir"]
		found_marks.append(_mark(STATE_EXTRA, int(extra["type"]), cell, extra_dir, extra_dir, cell))
	return {"items": items, "marks": found_marks}


static func _mark(state: StringName, op_type: int, pos: Vector2i, dir: Vector2i, have_dir: Vector2i, from: Vector2i) -> Dictionary:
	return {"state": state, "type": op_type, "pos": pos, "dir": dir, "have_dir": have_dir, "from": from}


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

static func _step_seconds(step: Dictionary) -> float:
	var seconds: float = APPEAR_SEC + float(int(step.get("taps", 0))) * TAP_SEC + REST_SEC
	if StringName(step.get("kind", KIND_PLACE)) == KIND_MOVE:
		seconds += SLIDE_SEC
	return seconds


## Fills ghost, arrow and tap of `pose` for `step`, `local` seconds into it.
static func _fill_step_pose(pose: Dictionary, step: Dictionary, local: float) -> void:
	var pos: Vector2i = step["pos"]
	var from: Vector2i = step["from"]
	var is_move: bool = StringName(step["kind"]) == KIND_MOVE
	var taps: int = step["taps"]
	var at: Vector2 = Vector2(from)
	var dir: Vector2i = step["dir_from"]
	var alpha: float = PLAY_ALPHA
	var left: float = local
	if left < APPEAR_SEC:
		alpha = PLAY_ALPHA * _ease(left / APPEAR_SEC)
		if is_move:
			pose["arrow"] = {"from": from, "to": pos}
	else:
		left -= APPEAR_SEC
		var slide: float = SLIDE_SEC if is_move else 0.0
		if left < slide:
			at = Vector2(from).lerp(Vector2(pos), _ease(left / slide))
			pose["arrow"] = {"from": from, "to": pos}
		else:
			left -= slide
			at = Vector2(pos)
			var beat: int = int(floor(left / TAP_SEC))
			if beat < taps:
				var beat_t: float = clampf(left / TAP_SEC - float(beat), 0.0, 1.0)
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
