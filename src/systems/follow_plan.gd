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
## target facing on a move; the ones it marks `needed` are the moves found
## here, and test_hint_planner holds the two together). For each target entry,
## in stored order:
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
## (spec 15.30 as amended 2026-12-12: then the teaching levels from 13 on in
## the 48-level numbering, from 29 now) and an
## EXTRA mark. A move is always preferred to a removal and a place, so a
## removal never frees stock a place of its own type needs, only a cell.
##
## THE TAP CYCLE (the board's INPUT, first world Part C; what the demo's
## taps are). A tap on an operator turns it one step clockwise, right ->
## down -> left -> up, and the tap on up clears its cell (the operator goes
## back to stock); a tap on an empty cell places the armed type, always
## facing PLACE_DIR (GameBoard.place_facing(): right, no remembered
## direction). cycle_tap() is one tap, cycle_taps() the taps from one facing
## to another, crosses_up() whether that way clears the cell on up, and
## clear_taps() the taps that empty a cell. A drag keeps the facing.
##
## STEPS: steps() -> [{kind, type, pos, from, dir_from, dir, taps}].
##   kind      KIND_PLACE / KIND_MOVE / KIND_TURN / KIND_REMOVE
##   pos       the target cell (a removal: the cell it empties); `from` the
##             source of a move, else == pos
##   dir_from  the facing the operator has before any tap: PLACE_DIR for a
##             place, the source's facing for a move, the facing on the
##             board for a turn and a removal
##   dir       the target facing (a removal: its facing, == dir_from)
##   taps      a place, a move, a turn: cycle_taps(dir_from, dir), the taps
##             once the operator is on its cell (the tap that places is not
##             counted), 0-4. A turn whose way clockwise crosses up is 2 or
##             more: the taps to up, the clear, a fresh place facing
##             PLACE_DIR, then the turns from there (up -> right 2, left ->
##             right 3, down -> right 4). A removal: clear_taps(dir), the
##             taps until its cell is empty, 1-4 (the hold to remove still
##             works, but it is an untaught shortcut: the demo taps).
## THE ORDER. Steps can depend on each other: a place or a move onto a cell
## comes after the move or removal that empties it, and no place may take
## more of a type than the stock holds at that point (a removal gives one
## back). Every order that keeps both costs the same taps (a place always
## appears facing PLACE_DIR, whatever came before), so the steps keep the
## stored order as far as the dependencies allow: each time the first item
## that can be played, the targets in stored order, then the removals
## row-major (a removal that empties nothing a later step needs comes
## last). Two moves that would each wait for the other (two types trading
## cells) are untied by playing the first of them as a removal and a place
## (THE TRADE), and marks() shows that removal and place too.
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
##                "remove, move, place" (level 57 wave 4).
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
## arrow shows while it appears and slides), then one beat of TAP_SEC per
## tap, each with a tap ring on the cell (THE TAP CYCLE, _phases()):
##   - a turning tap: the facing snaps one step clockwise in the middle of
##     the beat;
##   - the tap on up (a removal's last tap, a crossing turn's clear): the
##     ghost stays whole facing up through the beat, then fades out
##     (REMOVE_FADE_SEC), as the operator leaves the cell;
##   - the tap that places again after a clear: a beat on the empty cell
##     (no ghost), then the ghost appears again facing PLACE_DIR
##     (APPEAR_SEC);
## and then the step rests (REST_SEC; after a removal the rest shows
## nothing). Then SETTLE_SEC during which the whole picture eases from
## PLAY_ALPHA to STILL_ALPHA, the strength of the still marks. No steps: no
## time (duration 0, the pose is done at once).
## THE FIT: a wave whose demo would last longer than FIT_SEC plays its lead,
## slides, taps and rests faster, all by one factor (tempo(), never under
## MIN_TEMPO), so that it lasts FIT_SEC; the appears, the fades and the
## settle never change (the light rule). A wave that MIN_TEMPO stops short
## of FIT_SEC lasts longer, under MAX_SEC: on the shipped levels only level
## 45 wave 3 (6.31 s). The waves that THE FIT plays faster are pinned in
## tests/unit/test_follow_plan.gd.
## pose_at() -> {
##   done_steps: int   steps whose time has ended (draw them as still ghosts
##                     on their target cells at `alpha`; a finished removal
##                     draws nothing)
##   alpha: float      the strength of those finished ghosts: PLAY_ALPHA
##                     while playing, easing to STILL_ALPHA during the settle
##   ghost: {type, at: Vector2 (in cells, fractional while it slides), dir,
##           alpha} the step being played, {} during the lead, the settle,
##           a removal's rest and the beat of a tap that places again
##   arrow: {from: Vector2i, to: Vector2i} of a move while its ghost appears
##           and slides, else {}
##   passed: float     how far the last finished step has passed, 0..1: it
##                     rises while the next step's ghost comes up (its first
##                     APPEAR_SEC), and over the settle; what that step showed
##                     only while it played falls with it
##   tap:   {pos: Vector2i, t: float 0..1} during a tap beat, else {}
##   done:  bool       t has reached duration(): show the still marks
## }
## Appears, fades and the settle are at least UiStyle.LIGHT_EASE_MIN (the
## unit test holds it, on the constants and over the timeline of every
## shipped wave; this script does not load the UI's style). The stated
## exception to the light rule is the tap ring (spec 15.30 as amended: a
## pointer mark, not a light): `tap` is there for one beat per tap, on the
## step's target cell, over a ghost that is whole there or, for the tap that
## places again after a clear, over no ghost at all; never over a ghost that
## rises or fades, nor in the lead, an appear, a slide, a rest or the
## settle; and a step is at most four taps.
##
## Tests: tests/unit/test_follow_plan.gd (the real level files 1-28 and the
## teaching levels after them).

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
# LIGHT_EASE_MIN: no light rises or falls faster; TAP_SEC is free of it,
# the tap ring being a pointer mark and the stated exception), FIT_SEC
# stays under MAX_SEC, and every shipped wave of levels 1-28 and of the
# teaching levels stays under MAX_SEC. With the values below and THE TAP
# CYCLE (2026-12-17) the waves of levels 1-28 take 1.9 s to 5.8 s, the
# longest played faster by THE FIT, and the teaching levels' up to 5.8 s
# but level 45 wave 3, 6.31 s at MIN_TEMPO (the tables in
# tests/unit/test_follow_plan.gd pin each; change them with these).
# ----------------------------------------------------------------------------
## Dark pause before the first ghost: the player's eye arrives on the board.
const LEAD_SEC: float = 0.4
## A ghost eases in on its cell (>= 0.5); also after a clear, when the next
## tap places it again.
const APPEAR_SEC: float = 0.6
## One tap beat: a ring on the cell, the facing snaps mid-beat.
const TAP_SEC: float = 0.45
## A moved ghost slides from its source to its target.
const SLIDE_SEC: float = 0.7
## A finished step holds still before the next one starts.
const REST_SEC: float = 0.3
## The whole picture eases down to the still marks (>= 0.5).
const SETTLE_SEC: float = 0.6
## The tap on up (a removal's last tap, a crossing turn's clear): the ghost
## fades out after the beat (>= 0.5).
const REMOVE_FADE_SEC: float = 0.5
## No shipped wave's demo may be as long as this. 6.0 until THE TAP CYCLE;
## raised to 6.5 by the controller's ruling of 2026-12-17 (task 3.3 review)
## rather than lower MIN_TEMPO: level 45 wave 3 (a removal of three taps and
## a move whose turn crosses up, four taps, with two fades and three appears
## THE FIT never changes) lasts 6.31 s at MIN_TEMPO, and the wave's
## countdown is held while the demo plays, so the longer demo costs the
## player nothing. Confirmed by the owner on 2026-12-20.
const MAX_SEC: float = 6.5
## A wave longer than this plays its lead, slides, taps and rests faster
## (THE FIT): it then lasts this long. Under MAX_SEC.
const FIT_SEC: float = 5.8
## The fastest THE FIT plays those beats: this share of their time. Kept
## at the owner's 0.6 by the ruling of 2026-12-17 (task 3.3 review: a tap
## beat of about 0.22 s, as 0.45 gave level 45 wave 3, is too fast for a
## first-time player to follow); that wave plays at 0.6 and lasts longer
## than FIT_SEC instead, under MAX_SEC.
const MIN_TEMPO: float = 0.6
## Ghost strength while the demo plays, and of the still marks after it.
const PLAY_ALPHA: float = 0.62
const STILL_ALPHA: float = 0.36
# ---------------------------------------------------------------- end TEMPO

## THE TAP CYCLE: the facing of every placement (GameBoard.place_facing():
## right; first world Part C, no remembered direction).
const PLACE_DIR: Vector2i = GameTypes.DIR_RIGHT

## Stock when the session is unknown: a place is always allowed.
const _NO_LIMIT: int = 1 << 20
## "No cell" for _frees() / _fills().
const _NO_CELL: Vector2i = Vector2i(-1000000, -1000000)

## The phases of a step on THE TIMELINE (_phases()).
const _PHASE_APPEAR: StringName = &"appear"
const _PHASE_SLIDE: StringName = &"slide"
const _PHASE_TAP: StringName = &"tap"
const _PHASE_FADE: StringName = &"fade"
const _PHASE_REST: StringName = &"rest"


## Clockwise steps from a facing `from` to `to` (what R does, which wraps
## from up to right and never clears): 0-3. 0 when either is not a unit
## direction.
static func cw_taps(from: Vector2i, to: Vector2i) -> int:
	var a: int = GameTypes.DIRECTIONS.find(from)
	var b: int = GameTypes.DIRECTIONS.find(to)
	if a < 0 or b < 0:
		return 0
	return (b - a + 4) % 4


## THE TAP CYCLE, one tap: what a cell whose operator faces `facing` holds
## after a tap: the next facing clockwise; up -> Vector2i.ZERO (the cell is
## cleared); Vector2i.ZERO (an empty cell) -> PLACE_DIR (placed again).
static func cycle_tap(facing: Vector2i) -> Vector2i:
	if facing == Vector2i.ZERO:
		return PLACE_DIR
	if facing == GameTypes.DIR_UP:
		return Vector2i.ZERO
	return GameTypes.rotate_cw(facing)


## THE TAP CYCLE: whether the way clockwise from `from` to `to` taps the
## operator while it faces up, which clears its cell (from up to anything
## else, from left to right or down, from down to right). False when either
## is not a unit direction.
static func crosses_up(from: Vector2i, to: Vector2i) -> bool:
	return cw_taps(from, GameTypes.DIR_UP) < cw_taps(from, to)


## THE TAP CYCLE: taps on an operator facing `from` until it faces `to`
## (cycle_tap() each), 0-4: cw_taps() unless the way crosses up; then the
## taps to up, the clear, the fresh place facing PLACE_DIR and the turns
## from there. 0 when either is not a unit direction.
static func cycle_taps(from: Vector2i, to: Vector2i) -> int:
	if not GameTypes.is_valid_dir(from) or not GameTypes.is_valid_dir(to):
		return 0
	if not crosses_up(from, to):
		return cw_taps(from, to)
	return cw_taps(from, GameTypes.DIR_UP) + 2 + cw_taps(PLACE_DIR, to)


## THE TAP CYCLE: taps on an operator facing `facing` until its cell is
## empty: the turns to up and the tap on up, 1-4. 0 when `facing` is not a
## unit direction.
static func clear_taps(facing: Vector2i) -> int:
	if not GameTypes.is_valid_dir(facing):
		return 0
	return cw_taps(facing, GameTypes.DIR_UP) + 1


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


## The moves that turn `current` into `target`, played by THE TAP CYCLE, in
## the stored order as far as the steps' dependencies allow (STEPS and THE
## ORDER in the header). Empty when they match or nothing can be done.
static func steps(current: Array, target: Array, session: GameSession) -> Array[Dictionary]:
	var found: Dictionary = _diff(current, target, session)
	var items: Array = found["items"]
	var stock: Dictionary = found["stock"]
	return _play(items, _first_order(items, stock))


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
		"passed": 0.0,
		"done": false,
	}
	var total: float = duration(p_steps)
	if p_steps.is_empty() or t >= total:
		pose["done_steps"] = p_steps.size()
		pose["alpha"] = STILL_ALPHA
		pose["passed"] = 1.0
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
			pose["passed"] = _ease((now - start) / APPEAR_SEC)
			_fill_step_pose(pose, step, now - start, scale)
			return pose
		start += length
	# The settle: every step is done, the picture eases to its still strength.
	pose["done_steps"] = p_steps.size()
	pose["passed"] = _ease((now - start) / SETTLE_SEC)
	pose["alpha"] = lerpf(PLAY_ALPHA, STILL_ALPHA, float(pose["passed"]))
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
## item that can be played (THE ORDER). Items that can never be played (only
## while _untie() has not run) are left out. Once _untie() has run nothing
## is left out, and no choice made here can strand a later item: a removal
## is always ready, and no type has more places than its stock and its
## removals give.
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


## `items` in `order` as steps, played by THE TAP CYCLE (STEPS in the
## header): a place appears facing PLACE_DIR, a move keeps its source's
## facing, a removal taps until its cell is empty.
static func _play(items: Array, order: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for index: int in order:
		var item: Dictionary = items[index]
		var kind: StringName = item["kind"]
		var dir: Vector2i = item["dir"]
		var dir_from: Vector2i = PLACE_DIR if kind == KIND_PLACE else item["have_dir"]
		var taps: int = clear_taps(dir_from) if kind == KIND_REMOVE else cycle_taps(dir_from, dir)
		out.append({
			"kind": kind,
			"type": item["type"],
			"pos": item["pos"],
			"from": item["from"],
			"dir_from": dir_from,
			"dir": dir,
			"taps": taps,
		})
	return out


# ----------------------------------------------------------------------------
# The timeline
# ----------------------------------------------------------------------------

## THE TIMELINE of `step` before THE FIT, in order: [{what, sec, free, dir,
## next}]. `what` is _PHASE_APPEAR (the ghost rises on `from`; again on
## `pos` after a clear and the tap that places it again), _PHASE_SLIDE (a
## move), _PHASE_TAP (one beat per tap), _PHASE_FADE (after the tap on up,
## the ghost falls) or _PHASE_REST; `sec` its plain seconds; `free` true for
## the beats THE FIT plays faster (slide, taps, rest); `dir` the ghost's
## facing at its start (Vector2i.ZERO: the cell is empty, no ghost); `next`,
## a tap's only, the facing after it (cycle_tap()).
static func _phases(step: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var facing: Vector2i = step.get("dir_from", PLACE_DIR)
	out.append({"what": _PHASE_APPEAR, "sec": APPEAR_SEC, "free": false, "dir": facing})
	if StringName(step.get("kind", KIND_PLACE)) == KIND_MOVE:
		out.append({"what": _PHASE_SLIDE, "sec": SLIDE_SEC, "free": true, "dir": facing})
	for i: int in int(step.get("taps", 0)):
		var after: Vector2i = cycle_tap(facing)
		out.append({"what": _PHASE_TAP, "sec": TAP_SEC, "free": true, "dir": facing, "next": after})
		if after == Vector2i.ZERO:
			out.append({"what": _PHASE_FADE, "sec": REMOVE_FADE_SEC, "free": false, "dir": facing})
		elif facing == Vector2i.ZERO:
			out.append({"what": _PHASE_APPEAR, "sec": APPEAR_SEC, "free": false, "dir": after})
		facing = after
	out.append({"what": _PHASE_REST, "sec": REST_SEC, "free": true, "dir": facing})
	return out


## The seconds of `step` that THE FIT never changes: its appears and fades.
static func _step_fixed(step: Dictionary) -> float:
	var seconds: float = 0.0
	for phase: Dictionary in _phases(step):
		if not bool(phase["free"]):
			seconds += float(phase["sec"])
	return seconds


## The seconds of `step` that THE FIT plays faster: its slide, taps and rest.
static func _step_free(step: Dictionary) -> float:
	var seconds: float = 0.0
	for phase: Dictionary in _phases(step):
		if bool(phase["free"]):
			seconds += float(phase["sec"])
	return seconds


static func _step_seconds(step: Dictionary, scale: float = 1.0) -> float:
	return _step_fixed(step) + _step_free(step) * scale


## Fills ghost, arrow and tap of `pose` for `step`, `local` seconds into it,
## its free beats at `scale` of their time (THE FIT), from _phases().
static func _fill_step_pose(pose: Dictionary, step: Dictionary, local: float, scale: float = 1.0) -> void:
	var pos: Vector2i = step["pos"]
	var from: Vector2i = step["from"]
	var is_move: bool = StringName(step["kind"]) == KIND_MOVE
	var phases: Array[Dictionary] = _phases(step)
	var left: float = local
	for index: int in phases.size():
		var phase: Dictionary = phases[index]
		var seconds: float = float(phase["sec"]) * (scale if bool(phase["free"]) else 1.0)
		if left >= seconds and index < phases.size() - 1:
			left -= seconds
			continue
		var share: float = clampf(left / seconds, 0.0, 1.0) if seconds > 0.0 else 1.0
		var what: StringName = phase["what"]
		var dir: Vector2i = phase["dir"]
		var at: Vector2 = Vector2(pos)
		var alpha: float = PLAY_ALPHA
		if what == _PHASE_APPEAR:
			alpha = PLAY_ALPHA * _ease(share)
			if index == 0:
				# The first appear is on the source: a move lifts from there.
				at = Vector2(from)
				if is_move:
					pose["arrow"] = {"from": from, "to": pos}
		elif what == _PHASE_SLIDE:
			at = Vector2(from).lerp(Vector2(pos), _ease(share))
			pose["arrow"] = {"from": from, "to": pos}
		elif what == _PHASE_TAP:
			pose["tap"] = {"pos": pos, "t": share}
			if dir == Vector2i.ZERO:
				return  # the tap that places again: its ring on the empty cell
			var next: Vector2i = phase["next"]
			if share >= 0.5 and next != Vector2i.ZERO:
				dir = next  # a turn snaps mid-beat; the tap on up stays whole
		elif what == _PHASE_FADE:
			alpha = PLAY_ALPHA * (1.0 - _ease(share))
		elif dir == Vector2i.ZERO:
			return  # gone: the rest after a removal shows nothing
		pose["ghost"] = {"type": step["type"], "at": at, "dir": dir, "alpha": alpha}
		return


## Smooth ease in and out, 0..1.
static func _ease(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
