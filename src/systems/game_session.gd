extends RefCounted
## One playthrough of one level: the facade the UI, the tests and the level
## verifier use. Pure simulation, no scene tree, no autoloads.
##
##     const GameSession := preload("res://src/systems/game_session.gd")
##     var session: GameSession = GameSession.create(level)
##     session.place_operator(GameTypes.OpType.ADDER, Vector2i(2, 2), GameTypes.DIR_DOWN)
##     var result: TurnResult = session.resolve_pulse()   # whole turn, instantly
##     # ... replay result.steps on screen, then:
##     session.begin_plan()
##
## TURN FLOW
##   phase &"plan"      The player arranges operators (place / remove / rotate /
##                      move). The grid holds no particles.
##   resolve_pulse()    Simulates the whole turn at once, commits it, advances
##                      turn_index and returns the TurnResult to replay.
##   phase &"resolved"  A turn has been resolved and the level continues.
##                      Operators are LOCKED (edits return false) so the UI can
##                      replay the cascade. Call begin_plan() when the replay
##                      is done. (resolve_pulse() and apply_actions() call it
##                      for you, so headless loops need no extra call.)
##   phase &"ended"     The level is over: is_finished is true and `outcome`
##                      / `stars` are set. Nothing can be changed any more.
##
## turn_index is the index of the UPCOMING turn (= number of turns resolved so
## far). While a resolved turn is being replayed, the turn on screen is
## TurnResult.turn (= turn_index - 1).
##
## SIGNALS are emitted synchronously inside the call that causes them. `ended`
## fires inside resolve_pulse(), before the UI has replayed anything, so wait
## for your replay to finish before showing the result screen.
##
## The session never emits GameEvents signals; the board/UI does that.
##
## ATTEMPT RECORD (spec 15.11): every committed turn appends one compact digest
## to `turn_records` (see _record_turn() for its keys): the arrangement used,
## losses grouped by reason and cell, density lost to the cap of 9, the operator
## history of every particle that left the grid, score parts and chaos. It is a
## digest, never the event log, so memory stays bounded. get_attempt_record()
## hands it, with the final totals, to AttemptAnalysis
## (src/systems/attempt_analysis.gd), which explains a non-full score.
##
## WAITING OBSERVERS (spec 15.29): a collection zone with "waiting": true
## keeps waiting marks (`_waiting`, 0..GameTypes.WAITING_CAP). At the end of
## every wave except the last (and except a wave that ends the level by
## overload or stasis), next_waiting() takes one mark away from a fed
## Observer and adds one to an unfed Observer whose accepted type was emitted
## that wave and that has not reached its need. The need is required + marks
## (zone_need()); the win check asks every Observer for exactly its need.
## PROGRESS (first world): every Observer is judged exactly, state short /
## exact / over (GameTypes.zone_state()). A wave after which any Observer is
## over its need (delivered > required + marks after the wave) ends the level
## as OUTCOME_INCOMPLETE, also before the last wave; the win needs every
## Observer exact. A fed waiting Observer never gains a mark, and loses one
## only down to what it holds over its required amount (next_waiting():
## marks after = max(marks - 1, min(marks, delivered_after - required)),
## clamped to 0..WAITING_CAP), so an Observer that is over stays over.
## Each mark gained costs GameTypes.CARE_POINTS and each mark lost gives
## them back (TurnResult.care_points, added to the turn's points after the multiplier,
## never floored per turn: the running `score` may dip below 0). Once the
## level has ended, `score` (and the ending turn's score_after) is the final
## score, floored at 0. A preview predicts the marks and changes none.
##
## REASON CODES (spec 15.28): placement_code() and move_code() say why an edit
## would be refused as a fixed word (CODE_LOCKED, GridManager.CODE_*), next to
## the sentence of placement_problem(). The session only answers the question;
## it keeps no record of refusals and knows nothing of who asks.

## An operator was placed, removed, rotated or moved.
signal operators_changed()
## A turn was resolved and committed. `result` is the TurnResult.
signal turn_resolved(result: RefCounted)
## The level is over. `outcome` is &"win", &"overload", &"stasis" or &"incomplete".
signal ended(outcome: StringName)
## `phase` changed to &"plan", &"resolved" or &"ended".
signal phase_changed(phase: StringName)

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GridManager := preload("res://src/grid/grid_manager.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const ScoreManager := preload("res://src/systems/score_manager.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const CascadeResolver := preload("res://src/systems/cascade_resolver.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const Self := preload("res://src/systems/game_session.gd")
const I18n := preload("res://src/systems/i18n.gd")

## The reason code of an edit refused because the phase is not &"plan"
## (placement_code(), move_code()); the other codes are GridManager.CODE_*.
const CODE_LOCKED: StringName = &"locked"
const PHASE_PLAN: StringName = &"plan"
const PHASE_RESOLVED: StringName = &"resolved"
const PHASE_ENDED: StringName = &"ended"

## The level being played.
var level: LevelData
## Grid state. Use it for read-only queries (cell_kind, get_operator, sources,
## collectors, size...); change operators through the session methods.
var grid: GridManager
## Entropy state (thresholds, weights, in_equilibrium(), describe()...).
var entropy: EntropyManager
## Score state (turn_scores, star thresholds).
var scoring: ScoreManager
## Index of the upcoming turn, from 0. Equals the number of resolved turns.
var turn_index: int = 0
## Number of turns in the level.
var turns_total: int = 0
## &"plan", &"resolved" or &"ended". See the class description.
var phase: StringName = PHASE_PLAN
## True once the level is over.
var is_finished: bool = false
## &"" while playing, then &"win", &"overload", &"stasis" or &"incomplete".
var outcome: StringName = GameTypes.OUTCOME_NONE
## Stars earned (0 while playing and on any failure; 1-3 on a win).
var stars: int = 0
## PIECE STARS ("stars_by": "pieces"): the operators on the board at each
## committed pulse, one entry per resolved turn. A piece placed and cleared
## before a pulse never shows here.
var pieces_at_pulse: Array[int] = []
## The most pieces at a pulse of the stored solution (ParCount.of_solution()),
## worked out on first use (0 on a level with no solution), so sessions that
## never read it do not pay for it.
var par_best: int:
	get:
		if not _par_best_known:
			_par_best = ParCount.of_solution(level)
			_par_best_known = true
		return _par_best
var _par_best: int = 0
var _par_best_known: bool = false
## Display names of every combo triggered so far, in order, repeats included.
var combos_triggered: Array[String] = []
## Ids (GameTypes.COMBO_*) of the same combos, same order.
var combo_ids_triggered: Array[StringName] = []
## Total particles collected so far.
var collected_total: int = 0
## Total particles lost so far.
var lost_total: int = 0
## Number of perfect turns so far.
var perfect_turns: int = 0
## The last committed TurnResult (null before the first pulse).
var last_result: TurnResult = null
## Why the last apply_action() / apply_actions() call failed ("" on success).
var last_action_error: String = ""
## One digest per committed turn, in order (see _record_turn()). Plain data.
var turn_records: Array[Dictionary] = []
## How many times the player asked for a hint (spec 15.17). Hints are free:
## this is only reported, it never changes score or stars.
var hints_used: int = 0

## Debug: no win/loss evaluation. The level never ends; after the last turn
## the waves repeat from the start (turn_index modulo turns_total).
var god_mode: bool = false
## Debug: placing operators ignores stock limits.
var ignore_stock: bool = false:
	set(value):
		ignore_stock = value
		if grid != null:
			grid.ignore_stock = value

## Current score. While the level runs it may dip below 0 (a care refund,
## spec 15.29, is never floored per wave); once the level has ended it is the
## final score, floored at 0, which is what every result, save and summary reads.
var score: int:
	get:
		var raw: int = scoring.score if scoring != null else 0
		return maxi(0, raw) if is_finished else raw
## Current chaos, 0-100 (order is 100 - chaos). Constant when entropy is disabled.
var chaos: float:
	get:
		return entropy.chaos if entropy != null else GameTypes.DEFAULT_CHAOS_START
## False for levels with "entropy": null (no gauge, no entropy conditions).
var entropy_enabled: bool:
	get:
		return entropy != null and entropy.enabled

## Density units delivered so far per collector (index = zone_index).
var _delivered: PackedInt32Array = PackedInt32Array()
## Committed waiting marks per collector (index = zone_index; spec 15.29).
## Always 0 for a collector that is not waiting.
var _waiting: PackedInt32Array = PackedInt32Array()
## Debug spawns for the next pulse (CascadeResolver.make_spawn entries).
var _queued_spawns: Array[Dictionary] = []


## Starts a new playthrough of `level`. Returns null (with an error) when the
## level is null or failed validation.
static func create(p_level: LevelData) -> Self:
	if p_level == null or not p_level.is_valid():
		push_error("GameSession.create: the level is missing or invalid")
		return null
	var session: Self = Self.new()
	session.level = p_level
	session.grid = GridManager.create(p_level)
	session.entropy = EntropyManager.from_level(p_level)
	session.scoring = ScoreManager.from_level(p_level)
	session.turns_total = p_level.turns
	session._delivered.resize(p_level.collectors.size())
	session._delivered.fill(0)
	session._waiting.resize(p_level.collectors.size())
	session._waiting.fill(0)
	return session


# ----------------------------------------------------------------------------
# Plan phase: operators
# ----------------------------------------------------------------------------

## True when an operator of `op_type` (GameTypes.OpType) can be placed on `pos`
## right now: Plan phase, in-bounds empty cell without an operator, stock left.
func can_place(op_type: int, pos: Vector2i) -> bool:
	return phase == PHASE_PLAN and grid.can_place(op_type, pos)


## Why can_place() is false, as a short sentence ("" when it is allowed).
func placement_problem(op_type: int, pos: Vector2i) -> String:
	if phase != PHASE_PLAN:
		return I18n.t("Pieces can change once the pulse has finished.")
	return grid.placement_problem(op_type, pos)


## Why can_place() is false, as a code: CODE_LOCKED outside the plan phase,
## else the grid's (GridManager.CODE_*; CODE_NONE when it is allowed).
func placement_code(op_type: int, pos: Vector2i) -> StringName:
	if phase != PHASE_PLAN:
		return CODE_LOCKED
	return grid.placement_code(op_type, pos)


## Why move_operator() would refuse, as a code: CODE_LOCKED outside the plan
## phase, else the grid's (GridManager.CODE_*; CODE_NONE when it is allowed).
func move_code(from: Vector2i, to: Vector2i) -> StringName:
	if phase != PHASE_PLAN:
		return CODE_LOCKED
	return grid.move_code(from, to)


## Places an operator facing `dir` (a unit Vector2i, see GameTypes.DIR_*).
## Returns false and changes nothing when it is not allowed.
func place_operator(op_type: int, pos: Vector2i, dir: Vector2i) -> bool:
	if phase != PHASE_PLAN:
		return false
	if not grid.place(op_type, pos, dir):
		return false
	operators_changed.emit()
	return true


## Removes the operator on `pos` and returns it to stock.
func remove_operator(pos: Vector2i) -> bool:
	if phase != PHASE_PLAN:
		return false
	if not grid.remove(pos):
		return false
	operators_changed.emit()
	return true


## Turns the operator on `pos` to face `dir`. With the default (Vector2i.ZERO)
## it turns to the next direction clockwise.
func rotate_operator(pos: Vector2i, dir: Vector2i = Vector2i.ZERO) -> bool:
	if phase != PHASE_PLAN:
		return false
	var op: OperatorBase = grid.get_operator(pos)
	if op == null:
		return false
	var new_dir: Vector2i = dir
	if new_dir == Vector2i.ZERO:
		new_dir = GameTypes.rotate_cw(op.dir)
	if not grid.rotate(pos, new_dir):
		return false
	operators_changed.emit()
	return true


## Moves the operator on `from` to the free empty cell `to`, keeping its
## facing direction. Stock is unaffected.
func move_operator(from: Vector2i, to: Vector2i) -> bool:
	if phase != PHASE_PLAN:
		return false
	if not grid.move(from, to):
		return false
	operators_changed.emit()
	return true


## The operator on `pos` (fields: type, pos, dir), or null.
func get_operator(pos: Vector2i) -> OperatorBase:
	return grid.get_operator(pos)


## Operators of `op_type` still in stock (total stock minus placed).
func stock_remaining(op_type: int) -> int:
	return grid.stock_remaining(op_type)


## All placed operators in row-major order.
func operators_placed() -> Array[OperatorBase]:
	return grid.operators_row_major()


## Applies one solution-format action (see LevelData for the file format):
##   {"op": "place",  "type": "adder", "pos": [x, y], "dir": "right"}
##   {"op": "remove", "pos": [x, y]}
##   {"op": "rotate", "pos": [x, y], "dir": "down"}     ("dir" optional: clockwise)
##   {"op": "move",   "from": [x, y], "to": [x, y]}
## Positions may be [x, y] arrays or Vector2i; "type" may be a key string or an
## OpType int; "dir" may be a name or a unit Vector2i.
## Returns false and sets last_action_error when the action is malformed or
## not allowed.
func apply_action(action: Dictionary) -> bool:
	last_action_error = ""
	if phase == PHASE_RESOLVED:
		begin_plan()
	if phase != PHASE_PLAN:
		last_action_error = "the level is over"
		return false

	var op: String = str(action.get("op", ""))
	match op:
		"place":
			var op_type: int = _action_op_type(action.get("type"))
			var pos_value: Variant = LevelData.parse_pos(action.get("pos"))
			var dir: Vector2i = _action_dir(action.get("dir"))
			if op_type < 0:
				last_action_error = "place: unknown operator '%s'" % str(action.get("type"))
				return false
			if pos_value == null:
				last_action_error = "place: bad pos %s" % str(action.get("pos"))
				return false
			if dir == Vector2i.ZERO:
				last_action_error = "place: unknown dir '%s'" % str(action.get("dir"))
				return false
			var place_pos: Vector2i = pos_value
			if not place_operator(op_type, place_pos, dir):
				last_action_error = "place %s at [%d, %d]: %s" % [
					GameTypes.op_type_key(op_type), place_pos.x, place_pos.y,
					grid.placement_problem(op_type, place_pos),
				]
				return false
		"remove":
			var remove_value: Variant = LevelData.parse_pos(action.get("pos"))
			if remove_value == null:
				last_action_error = "remove: bad pos %s" % str(action.get("pos"))
				return false
			var remove_pos: Vector2i = remove_value
			if not remove_operator(remove_pos):
				last_action_error = "remove at [%d, %d]: no operator there" % [remove_pos.x, remove_pos.y]
				return false
		"rotate":
			var rotate_value: Variant = LevelData.parse_pos(action.get("pos"))
			if rotate_value == null:
				last_action_error = "rotate: bad pos %s" % str(action.get("pos"))
				return false
			var rotate_pos: Vector2i = rotate_value
			var rotate_dir: Vector2i = Vector2i.ZERO
			if action.has("dir"):
				rotate_dir = _action_dir(action["dir"])
				if rotate_dir == Vector2i.ZERO:
					last_action_error = "rotate: unknown dir '%s'" % str(action["dir"])
					return false
			if not rotate_operator(rotate_pos, rotate_dir):
				last_action_error = "rotate at [%d, %d]: no operator there" % [rotate_pos.x, rotate_pos.y]
				return false
		"move":
			var from_value: Variant = LevelData.parse_pos(action.get("from"))
			var to_value: Variant = LevelData.parse_pos(action.get("to"))
			if from_value == null or to_value == null:
				last_action_error = "move: bad from/to %s -> %s" % [str(action.get("from")), str(action.get("to"))]
				return false
			var from_pos: Vector2i = from_value
			var to_pos: Vector2i = to_value
			if not move_operator(from_pos, to_pos):
				var reason: String = "target cell is not free"
				if grid.get_operator(from_pos) == null:
					reason = "no operator on the cell to move from"
				last_action_error = "move [%d, %d] -> [%d, %d]: %s" % [from_pos.x, from_pos.y, to_pos.x, to_pos.y, reason]
				return false
		_:
			last_action_error = "unknown action op '%s'" % op
			return false
	return true


## Applies a list of solution-format actions in order (used by tests, the
## level verifier and hints). Stops at the first action that fails and returns
## false; earlier actions stay applied and last_action_error says what failed.
## An empty list succeeds.
func apply_actions(actions: Array) -> bool:
	last_action_error = ""
	for i: int in actions.size():
		if typeof(actions[i]) != TYPE_DICTIONARY:
			last_action_error = "action %d is not an object" % i
			return false
		var action: Dictionary = actions[i]
		if not apply_action(action):
			last_action_error = "action %d: %s" % [i, last_action_error]
			return false
	return true


## The stored solution's actions for the upcoming turn (for hints). Empty when
## the level has no solution or nothing changes on this turn.
func solution_actions_for_current_turn() -> Array:
	return level.solution_actions(turn_index)


# ----------------------------------------------------------------------------
# Wave preview and pulse
# ----------------------------------------------------------------------------

## What will enter the grid on the upcoming turn. One Dictionary per emitting
## source: {source_index: int, type: int, count: int, density: int,
## pos: Vector2i, dir: Vector2i}. Sources that emit nothing this turn are
## skipped unless `include_empty` is true. Queued debug spawns are appended
## with source_index -1. Empty once the level is finished.
func get_wave_preview(include_empty: bool = false) -> Array[Dictionary]:
	var preview: Array[Dictionary] = []
	if is_finished:
		return preview
	var wave_turn: int = _wave_turn(turn_index)
	for source: LevelData.SourceDef in level.sources:
		var count: int = source.count_for_turn(wave_turn)
		if count <= 0 and not include_empty:
			continue
		preview.append({
			"source_index": source.index,
			"type": source.type,
			"count": count,
			"density": source.density,
			"pos": source.pos,
			"dir": source.dir,
		})
	for spawn: Dictionary in _queued_spawns:
		preview.append(spawn.duplicate())
	return preview


## Simulates the upcoming pulse with the current operators WITHOUT committing
## anything: no state changes, no signals. Use the result's steps (or
## TurnResult.particle_paths()) for predicted path lines. The result has
## is_preview = true and predicts score, chaos and outcome exactly as
## resolve_pulse() would produce them. Returns null once the level is finished.
func preview_pulse() -> TurnResult:
	if is_finished:
		return null
	return _simulate(false)


## Resolves the upcoming turn: emits the wave, runs the cascade, commits score,
## chaos and collector progress, advances turn_index, runs the end-of-turn
## entropy checks (15.6) and, after the last turn, the win check (15.7) and the
## end-of-level bonuses (15.5). Emits turn_resolved, and ended when the level
## is over. Afterwards phase is &"resolved" or &"ended".
## Callable from &"plan" or &"resolved". Returns null once the level is finished.
func resolve_pulse() -> TurnResult:
	if is_finished:
		return null
	if phase == PHASE_RESOLVED:
		begin_plan()
	var result: TurnResult = _simulate(true)
	turn_resolved.emit(result)
	if is_finished:
		ended.emit(outcome)
	return result


## Returns from &"resolved" to &"plan" (call it when the cascade replay is
## done). Returns false in any other phase.
func begin_plan() -> bool:
	if phase != PHASE_RESOLVED:
		return false
	_set_phase(PHASE_PLAN)
	return true


# ----------------------------------------------------------------------------
# Progress
# ----------------------------------------------------------------------------

## Delivered vs needed per collector. One Dictionary per collection zone:
## {zone_index: int, pos: Vector2i, accepts: Array[int] (ParticleType),
##  delivered: int, required: int, waiting: int, need: int, state: StringName,
##  met: bool}. `required` is the base amount from the level file, `waiting`
## the current marks (spec 15.29; 0 unless the zone is waiting), `need` =
## required + waiting, `state` is GameTypes.ZONE_SHORT / ZONE_EXACT /
## ZONE_OVER (delivered below, equal to, above need) and `met` is
## state == ZONE_EXACT. Amounts are DENSITY UNITS.
func zone_progress() -> Array[Dictionary]:
	var progress: Array[Dictionary] = []
	for collector: LevelData.CollectorDef in level.collectors:
		var delivered: int = _delivered[collector.index]
		var need: int = zone_need(collector.index)
		progress.append({
			"zone_index": collector.index,
			"pos": collector.pos,
			"accepts": collector.accepts.duplicate(),
			"delivered": delivered,
			"required": collector.required,
			"waiting": _waiting[collector.index],
			"need": need,
			"state": GameTypes.zone_state(delivered, need),
			"met": delivered == need,
		})
	return progress


## Density units delivered so far to collector `zone_index`.
func zone_delivered(zone_index: int) -> int:
	if zone_index < 0 or zone_index >= _delivered.size():
		return 0
	return _delivered[zone_index]


## Waiting marks collector `zone_index` holds now (spec 15.29; 0 for a zone
## that is not waiting or an unknown index).
func zone_waiting(zone_index: int) -> int:
	if zone_index < 0 or zone_index >= _waiting.size():
		return 0
	return _waiting[zone_index]


## Density units collector `zone_index` needs over the level right now: its
## required amount plus its waiting marks (0 for an unknown index).
func zone_need(zone_index: int) -> int:
	if zone_index < 0 or zone_index >= level.collectors.size():
		return 0
	return level.collectors[zone_index].required + zone_waiting(zone_index)


## What each Observer will hold once `preview` (from preview_pulse()) is
## played, short / exact / over. One Dictionary per collection zone:
## {zone_index, delivered_now, delivered_after, need_after, state}.
## `delivered_after` = delivered so far + the preview's turn delivery;
## `need_after` = required + the preview's waiting marks (zone_need() when the
## preview carries none); `state` is GameTypes.zone_state(). Changes nothing.
## Returns [] for a null preview.
func fill_after(preview: TurnResult) -> Array[Dictionary]:
	var forecast: Array[Dictionary] = []
	if preview == null:
		return forecast
	for collector: LevelData.CollectorDef in level.collectors:
		var i: int = collector.index
		var now: int = _delivered[i]
		var after: int = now
		if i < preview.zone_delivered.size():
			after += preview.zone_delivered[i]
		var need: int = zone_need(i)
		if i < preview.waiting_after.size():
			need = collector.required + preview.waiting_after[i]
		forecast.append({
			"zone_index": i,
			"delivered_now": now,
			"delivered_after": after,
			"need_after": need,
			"state": GameTypes.zone_state(after, need),
		})
	return forecast


## True when playing `preview` (from preview_pulse()) would end the level in a
## win. Only possible on the last wave: an Observer over or short ends it
## incomplete. False for a null preview.
func would_win(preview: TurnResult) -> bool:
	return preview != null and preview.outcome == GameTypes.OUTCOME_WIN


## THE PLAIN SUM: the most Observer `zone_index` can hold at the end of the
## level when it holds `holds` and the waves from `from_turn` on are still to
## leave the Emitters: everything they send of a type it takes. No operator
## makes more of it but an Echo, so a level with one gives -1 (no sum); with a
## Prism in the stock a type can turn into another, so every type counts. An
## upper bound only: reaching it is not promised. Changes nothing.
func most_at_end(zone_index: int, holds: int, from_turn: int) -> int:
	if level.stock_of(GameTypes.OpType.MULTIPLIER) > 0:
		return -1
	var any_type: bool = level.stock_of(GameTypes.OpType.DIVIDER) > 0
	var most: int = holds
	for source: LevelData.SourceDef in level.sources:
		if not any_type and not level.collectors[zone_index].accepts.has(source.type):
			continue
		for turn: int in range(from_turn, turns_total):
			most += source.count_for_turn(turn) * source.density
	return most


## THE PLAIN SUM for the whole level: true when the Emitters have too little
## left to give every Observer its number, whatever stands on the board: too
## little for one of them (most_at_end()), or for all together, who share what
## is sent. `holds` has what each Observer holds, `from_turn` is the first wave
## still to leave. False with an Echo in the stock (no sum); true is a proof.
## Changes nothing.
func too_little_left(holds: PackedInt32Array, from_turn: int) -> bool:
	var asked: int = 0
	var takes: Array[int] = []
	for index: int in level.collectors.size():
		var most: int = most_at_end(index, holds[index], from_turn)
		if most < 0:
			return false
		if most < level.collectors[index].required:
			return true
		if holds[index] < level.collectors[index].required:
			asked += level.collectors[index].required - holds[index]
			takes.append_array(level.collectors[index].accepts)
	var any_type: bool = level.stock_of(GameTypes.OpType.DIVIDER) > 0
	var left: int = 0
	for source: LevelData.SourceDef in level.sources:
		if any_type or takes.has(source.type):
			for turn: int in range(from_turn, turns_total):
				left += source.count_for_turn(turn) * source.density
	return left < asked


## True when every collector has received exactly its need (required + waiting
## marks): too few and too many both miss.
func all_zones_met() -> bool:
	return _zones_met(_delivered, _waiting)


## True when the combo with this id (GameTypes.COMBO_*) has been triggered.
func has_combo(combo_id: StringName) -> bool:
	return combo_ids_triggered.has(combo_id)


## Required combos (ids) that have not been triggered yet.
func missing_required_combos() -> Array[StringName]:
	var missing: Array[StringName] = []
	for combo_id: StringName in level.required_combos:
		if not combo_ids_triggered.has(combo_id):
			missing.append(combo_id)
	return missing


## Turns left to play (0 once the last turn has been resolved).
func turns_remaining() -> int:
	return maxi(0, turns_total - turn_index)


## Pieces used, as piece stars count them: the most operators on the board at
## any committed pulse, or the count on the board now while nothing is
## committed (ParCount.used_so_far()).
func pieces_used() -> int:
	return ParCount.used_so_far(pieces_at_pulse, grid.operator_count())


## Operators left in stock right now, summed over all types (what the tray
## shows; never negative). 15.5: when the level is WON, each one is worth +50,
## counted with the operators that are on the board at the final pulse.
func operators_unused() -> int:
	var unused: int = 0
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		unused += maxi(0, grid.stock_remaining(op_type))
	return unused


## Everything a result screen needs, as plain data:
## {level_number, level_name, outcome: StringName, won: bool, score, stars,
##  star_2, star_3, turns_played, turns_total, chaos: float,
##  entropy_enabled: bool, combos: Array[String], combo_ids: Array[StringName],
##  zones: zone_progress(), collected_total, lost_total, perfect_turns,
##  turn_scores: Array[int], efficiency_bonus, near_miss_bonus,
##  operators_unused, missing_required_combos: Array[StringName], hints_used}
func get_summary() -> Dictionary:
	var efficiency: int = 0
	var near_miss: int = 0
	if last_result != null and is_finished:
		efficiency = last_result.efficiency_bonus
		near_miss = last_result.near_miss_bonus
	return {
		"level_number": level.number,
		"level_name": level.name,
		"outcome": outcome,
		"won": outcome == GameTypes.OUTCOME_WIN,
		"score": score,
		"stars": stars,
		"star_2": level.star_2,
		"star_3": level.star_3,
		"turns_played": turn_index,
		"turns_total": turns_total,
		"chaos": chaos,
		"entropy_enabled": entropy_enabled,
		"combos": combos_triggered.duplicate(),
		"combo_ids": combo_ids_triggered.duplicate(),
		"zones": zone_progress(),
		"collected_total": collected_total,
		"lost_total": lost_total,
		"perfect_turns": perfect_turns,
		"turn_scores": scoring.turn_scores.duplicate(),
		"efficiency_bonus": efficiency,
		"near_miss_bonus": near_miss,
		"operators_unused": operators_unused(),
		"missing_required_combos": missing_required_combos(),
		"hints_used": hints_used,
	}


## Counts one hint shown or made more specific (spec 15.17). Free: it never
## touches score, stars or the phase.
func note_hint_used() -> void:
	hints_used += 1


## What AttemptAnalysis needs to explain this attempt, as plain data:
## {level_number, outcome: String, won: bool, score, stars, turns_played,
##  turns_total, chaos: float, entropy_enabled: bool,
##  combo_ids: Array[String], zones: Array[Dictionary] ({zone_index,
##  pos: [x, y], delivered, required, waiting, need}), operators_unused,
##  efficiency_bonus,
##  near_miss_bonus, turns: copies of turn_records}.
func get_attempt_record() -> Dictionary:
	var summary: Dictionary = get_summary()
	var zones: Array[Dictionary] = []
	for zone: Dictionary in zone_progress():
		var zone_pos: Vector2i = zone["pos"]
		zones.append({
			"zone_index": zone["zone_index"],
			"pos": [zone_pos.x, zone_pos.y],
			"delivered": zone["delivered"],
			"required": zone["required"],
			"waiting": zone["waiting"],
			"need": zone["need"],
		})
	var combo_names: Array[String] = []
	for combo_id: StringName in combo_ids_triggered:
		combo_names.append(String(combo_id))
	var turns: Array[Dictionary] = []
	for record: Dictionary in turn_records:
		turns.append(record.duplicate(true))
	return {
		"level_number": level.number,
		"outcome": String(outcome),
		"won": outcome == GameTypes.OUTCOME_WIN,
		"score": score,
		"stars": stars,
		"turns_played": turn_index,
		"turns_total": turns_total,
		"chaos": chaos,
		"entropy_enabled": entropy_enabled,
		"combo_ids": combo_names,
		"zones": zones,
		"operators_unused": operators_unused(),
		"efficiency_bonus": summary["efficiency_bonus"],
		"near_miss_bonus": summary["near_miss_bonus"],
		"turns": turns,
	}


# ----------------------------------------------------------------------------
# Debug (spec 10)
# ----------------------------------------------------------------------------

## Debug: sets chaos directly (clamped to 0-100).
func debug_set_chaos(value: float) -> void:
	entropy.set_chaos(value)


## Debug: adds one extra particle to the NEXT pulse, appearing on `pos` and
## moving in `dir`. It shows up in get_wave_preview() and preview_pulse() and
## is consumed by resolve_pulse(). Returns false for an out-of-grid cell, an
## invalid direction or type, or when the level is finished.
func debug_queue_spawn(type: int, density: int, pos: Vector2i, dir: Vector2i) -> bool:
	if is_finished or not grid.in_bounds(pos):
		return false
	if not GameTypes.is_valid_dir(dir) or not GameTypes.is_valid_particle_type(type):
		return false
	_queued_spawns.append(CascadeResolver.make_spawn(type, density, pos, dir, -1, 1))
	return true


## Debug: removes all queued debug spawns.
func debug_clear_spawns() -> void:
	_queued_spawns.clear()


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

## Action "type": operator key string ("adder") or OpType int. -1 if unknown.
static func _action_op_type(value: Variant) -> int:
	match typeof(value):
		TYPE_STRING, TYPE_STRING_NAME:
			return GameTypes.op_type_from_name(str(value))
		TYPE_INT, TYPE_FLOAT:
			var number_value: Variant = LevelData.to_int(value)
			if number_value != null and GameTypes.is_valid_op_type(int(number_value)):
				return int(number_value)
	return -1


## Action "dir": direction name or unit Vector2i. Vector2i.ZERO if unknown.
static func _action_dir(value: Variant) -> Vector2i:
	match typeof(value):
		TYPE_STRING, TYPE_STRING_NAME:
			return GameTypes.dir_from_name(str(value))
		TYPE_VECTOR2I:
			var dir: Vector2i = value
			if GameTypes.is_valid_dir(dir):
				return dir
	return Vector2i.ZERO


func _set_phase(new_phase: StringName) -> void:
	if phase == new_phase:
		return
	phase = new_phase
	phase_changed.emit(phase)


## Wave index used for `turn`: in god mode the waves repeat after the last turn.
func _wave_turn(turn: int) -> int:
	if god_mode and turns_total > 0 and turn >= turns_total:
		return turn % turns_total
	return turn


func _build_spawns(turn: int) -> Array[Dictionary]:
	var spawns: Array[Dictionary] = []
	var wave_turn: int = _wave_turn(turn)
	for source: LevelData.SourceDef in level.sources:
		var count: int = source.count_for_turn(wave_turn)
		if count > 0:
			spawns.append(CascadeResolver.make_spawn(source.type, source.density, source.pos, source.dir, source.index, count))
	for spawn: Dictionary in _queued_spawns:
		spawns.append(spawn.duplicate())
	return spawns


func _zones_met(delivered: PackedInt32Array, waiting: PackedInt32Array) -> bool:
	for collector: LevelData.CollectorDef in level.collectors:
		if delivered[collector.index] != collector.required + waiting[collector.index]:
			return false
	return true


## True when some Observer holds more than its need (required + marks).
func _any_zone_over(delivered: PackedInt32Array, waiting: PackedInt32Array) -> bool:
	for collector: LevelData.CollectorDef in level.collectors:
		if delivered[collector.index] > collector.required + waiting[collector.index]:
			return true
	return false


## The waiting marks after one wave (spec 15.29 sections 2 and 4.3; pure).
## `waiting` holds the marks when the wave began, `delivered_after` the
## density delivered over the level including this wave, `wave_delivered` the
## density of this wave alone, `spawns` the wave's spawns (make_spawn()
## entries, before any operator acts). Per waiting collector: fed this wave
## -> one mark less, but never below what it holds over its required amount
## and never more than it had (marks = max(marks - 1, min(marks,
## delivered_after - required)): a fed Observer never gains a mark, so one
## that is over stays over); not fed, an accepted type among the spawns and
## its need (required + marks) not reached -> one mark more; otherwise
## unchanged.
## Clamped to 0..GameTypes.WAITING_CAP. Collectors that are not waiting stay
## 0. The inputs are not changed. The caller skips it after the last wave.
static func next_waiting(p_level: LevelData, waiting: PackedInt32Array, delivered_after: PackedInt32Array,
		wave_delivered: PackedInt32Array, spawns: Array[Dictionary]) -> PackedInt32Array:
	var next: PackedInt32Array = PackedInt32Array()
	next.resize(p_level.collectors.size())
	next.fill(0)
	for collector: LevelData.CollectorDef in p_level.collectors:
		var i: int = collector.index
		if not collector.waiting:
			continue
		var marks: int = waiting[i]
		if wave_delivered[i] > 0:
			marks = maxi(marks - 1, mini(marks, delivered_after[i] - collector.required))
		elif delivered_after[i] < collector.required + marks and _spawns_accepted(collector, spawns):
			marks += 1
		next[i] = clampi(marks, 0, GameTypes.WAITING_CAP)
	return next


## True when some spawn's type is one `collector` accepts.
static func _spawns_accepted(collector: LevelData.CollectorDef, spawns: Array[Dictionary]) -> bool:
	for spawn: Dictionary in spawns:
		if collector.accepts_type(int(spawn["type"])):
			return true
	return false


## Runs the upcoming turn. With commit = false nothing in the session changes.
func _simulate(commit: bool) -> TurnResult:
	var working_entropy: EntropyManager = entropy if commit else entropy.clone()
	var spawns: Array[Dictionary] = _build_spawns(turn_index)
	if commit:
		pieces_at_pulse.append(grid.operator_count())
	var result: TurnResult = CascadeResolver.resolve(grid, spawns, working_entropy)
	result.turn = turn_index
	result.is_preview = not commit

	# Turn score (15.5).
	# Density destroyed by the cap of 9 is a loss too (spec 15.5): a wave
	# that threw density away is not perfect.
	result.perfect = result.collected_count > 0 and result.lost_count == 0 \
		and result.capped_density == 0 and working_entropy.in_equilibrium()
	result.perfect_bonus = GameTypes.PERFECT_TURN_BONUS if result.perfect else 0
	var gained: int = ScoreManager.turn_score(result.collected_points, result.multiplier, result.combo_bonus, result.perfect)

	# Progress as it would be after this turn.
	var delivered: PackedInt32Array = _delivered.duplicate()
	for i: int in delivered.size():
		delivered[i] += result.zone_delivered[i]

	# End-of-turn entropy check (15.6). It does not depend on the marks, so it
	# comes first: a wave that ends the level by overload or stasis is judged
	# and, like the last wave, changes no mark (15.29, spec 4.2).
	var entropy_outcome: StringName = GameTypes.OUTCOME_NONE
	if not god_mode:
		entropy_outcome = working_entropy.check_end_of_turn()

	# Waiting marks (15.29): updated after every wave but the last and one that
	# ends the level (in god mode, where nothing is judged, after every wave).
	# Care points follow the change.
	var waiting: PackedInt32Array = _waiting.duplicate()
	if god_mode or (turn_index + 1 < turns_total and entropy_outcome == GameTypes.OUTCOME_NONE):
		waiting = next_waiting(level, _waiting, delivered, result.zone_delivered, spawns)
	var mark_change: int = 0
	for i: int in waiting.size():
		mark_change += waiting[i] - _waiting[i]
	result.waiting_after = waiting.duplicate()
	result.care_points = -GameTypes.CARE_POINTS * mark_change
	gained += result.care_points
	var combo_ids: Array[StringName] = combo_ids_triggered.duplicate()
	combo_ids.append_array(result.combo_ids)

	# The entropy outcome, then the win check after the last turn (15.7).
	# A wave that leaves any Observer over its need ends the try, also before
	# the last wave (first world: too many misses like too few).
	var turn_outcome: StringName = entropy_outcome
	if not god_mode and turn_outcome == GameTypes.OUTCOME_NONE and _any_zone_over(delivered, waiting):
		turn_outcome = GameTypes.OUTCOME_INCOMPLETE
	if not god_mode:
		if turn_outcome == GameTypes.OUTCOME_NONE and turn_index + 1 >= turns_total:
			var won: bool = _zones_met(delivered, waiting) and working_entropy.in_equilibrium()
			for required_id: StringName in level.required_combos:
				if not combo_ids.has(required_id):
					won = false
			turn_outcome = GameTypes.OUTCOME_WIN if won else GameTypes.OUTCOME_INCOMPLETE

	# End-of-level bonuses (15.5), only on a win. Operators cannot change between
	# the pulse and the end of the turn, so "left in stock" is the stock now.
	if turn_outcome == GameTypes.OUTCOME_WIN:
		result.efficiency_bonus = ScoreManager.efficiency_bonus(operators_unused())
		result.near_miss_bonus = GameTypes.NEAR_MISS_BONUS if working_entropy.is_near_miss() else 0
		gained += result.efficiency_bonus + result.near_miss_bonus

	result.score_gained = gained
	result.outcome = turn_outcome
	result.score_after = scoring.score + gained
	if turn_outcome != GameTypes.OUTCOME_NONE:
		# The final score is floored at 0 (15.29); only the running one dips.
		result.score_after = maxi(0, result.score_after)
	if level.stars_by_pieces:
		# This pulse's pieces count too; only a commit records them.
		result.stars = ScoreManager.stars_for_pieces(
			turn_outcome == GameTypes.OUTCOME_WIN, pieces_used(), par_best)
	else:
		result.stars = ScoreManager.stars_for_score(
			result.score_after, turn_outcome == GameTypes.OUTCOME_WIN, level.star_2, level.star_3)

	if not commit:
		return result

	_delivered = delivered
	_waiting = waiting
	combo_ids_triggered = combo_ids
	combos_triggered.append_array(result.combos)
	collected_total += result.collected_count
	lost_total += result.lost_count
	if result.perfect:
		perfect_turns += 1
	scoring.add_turn(gained)
	_queued_spawns.clear()
	last_result = result
	turn_records.append(_record_turn(result, working_entropy.in_equilibrium()))
	turn_index += 1

	if turn_outcome != GameTypes.OUTCOME_NONE:
		outcome = turn_outcome
		stars = result.stars
		is_finished = true
		_set_phase(PHASE_ENDED)
	else:
		_set_phase(PHASE_RESOLVED)
	return result


## The wave (ParticleType) of a particle from source `source_index`: that
## source's type, or `fallback_type` without a valid source (a debug spawn).
func _wave_type(source_index: int, fallback_type: int) -> int:
	if source_index >= 0 and source_index < level.sources.size():
		return level.sources[source_index].type
	return fallback_type


## The wave of each new particle an "operate" event makes: {output id: wave}
## for every output id not in `wave_of` yet (an id that survives keeps its
## wave). `wave_of` {id: wave} and `chain_of` {id: Array of OpType ints} hold
## the inputs as they were before the event. A new particle carries the wave
## of the input whose history it continues: in an action with several inputs
## (an Adder merge) the first input whose history plus this operator is the
## output's history - the Adder keeps the history of its donor but the
## source of its first member, and the history is what a pattern names -
## otherwise, or when none matches, the action's first input. An output no
## action names takes the wave of the event's first input. Shared with
## MissedPattern so the attempt record and the reference agree.
static func operate_output_waves(event: Dictionary, wave_of: Dictionary, chain_of: Dictionary) -> Dictionary:
	var op_type: int = int(event.get("op", -1))
	var chain_by_output: Dictionary = {}
	for snapshot: Dictionary in event.get("outputs", []):
		chain_by_output[int(snapshot["id"])] = snapshot.get("chain", [])
	var inputs: Array = event.get("inputs", [])
	var first_wave: int = int(wave_of.get(int(inputs[0]), -1)) if not inputs.is_empty() else -1
	var out: Dictionary = {}
	for action_value: Variant in event.get("actions", []):
		var action: Dictionary = action_value
		var action_inputs: Array = action.get("inputs", [])
		if action_inputs.is_empty():
			continue
		for output_value: Variant in action.get("outputs", []):
			var out_id: int = int(output_value)
			if wave_of.has(out_id) or out.has(out_id):
				continue
			var parent: int = int(action_inputs[0])
			if action_inputs.size() > 1:
				var output_chain: Array = chain_by_output.get(out_id, [])
				for input_value: Variant in action_inputs:
					var history: Array = (chain_of.get(int(input_value), []) as Array).duplicate()
					history.append(op_type)
					if _same_ops(history, output_chain):
						parent = int(input_value)
						break
			out[out_id] = int(wave_of.get(parent, first_wave))
	for out_id: Variant in chain_by_output:
		if not wave_of.has(int(out_id)) and not out.has(int(out_id)):
			out[int(out_id)] = first_wave
	return out


## True when two histories hold the same OpType ints in the same order.
static func _same_ops(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for index: int in a.size():
		if int(a[index]) != int(b[index]):
			return false
	return true


## The digest of one committed turn (plain data; cells are [x, y] arrays):
##   turn (0-based), arrangement: [[op_type, x, y, dir_x, dir_y], ...] (row-major),
##   emitted, collected, lost, collected_points, multiplier, combo_bonus,
##   perfect: bool, perfect_bonus, efficiency_bonus, near_miss_bonus,
##   score_gained, chaos_before, chaos_after, in_equilibrium: bool,
##   timed_out: bool, outcome: String, zone_delivered: Array[int],
##   waiting_after: Array[int] (waiting marks per zone after the turn, spec
##     15.29), care_points (their score change, part of score_gained),
##   combos: [{id: String, cell}],
##   losses: [{reason: String, cell, at, type, count, density}] grouped by
##     reason + cell + type. `cell` is the last cell inside the grid the
##     particle stood on (the collector itself for &"rejected"); `at` is the
##     event's own position (outside the grid for &"exit").
##   capped: [{cell, units, type, merges}] density destroyed by the cap of 9,
##     per Adder and particle type, and in how many merges.
##   endings: [{chain: Array[int], cell, end: String, count, waves}]
##     operator history of particles that were collected ("collect") or lost
##     (the loss reason), grouped by chain + the cell of the last operator
##     that added to that history (a lone Adder pass adds nothing).
##     `waves` {ParticleType: count} splits `count` by the wave that carries
##     the particles: the type of the source that emitted them (for a spawn
##     without a source, its type at spawn); a new particle an operator makes
##     takes the wave of the input whose history it continues
##     (operate_output_waves()), so MissedPattern can match a pattern to its
##     wave. The grouping itself does not depend on the wave.
##     Particles with an empty history are left out.
func _record_turn(result: TurnResult, in_band: bool) -> Dictionary:
	var arrangement: Array = []
	for op: OperatorBase in grid.operators_row_major():
		arrangement.append([op.type, op.pos.x, op.pos.y, op.dir.x, op.dir.y])

	# Per particle id (ids restart every turn): density, type, history, the last
	# cell inside the grid and the last operator that acted on it.
	var density_of: Dictionary[int, int] = {}
	var type_of: Dictionary[int, int] = {}
	var chain_of: Dictionary[int, Array] = {}
	var cell_of: Dictionary[int, Vector2i] = {}
	var op_of: Dictionary[int, Vector2i] = {}
	var wave_of: Dictionary[int, int] = {}
	var losses: Dictionary[String, Dictionary] = {}
	# Keyed by (x, y, particle type).
	var capped: Dictionary[Vector3i, int] = {}
	var capped_merges: Dictionary[Vector3i, int] = {}
	var endings: Dictionary[String, Dictionary] = {}
	var combos: Array = []
	for event: Dictionary in result.all_events():
		var kind: StringName = event["t"]
		match kind:
			&"spawn":
				var spawn_id: int = event["id"]
				density_of[spawn_id] = event["density"]
				type_of[spawn_id] = event["type"]
				wave_of[spawn_id] = _wave_type(int(event.get("source_index", -1)), int(event["type"]))
				chain_of[spawn_id] = []
				cell_of[spawn_id] = event["pos"]
			&"move":
				var move_id: int = event["id"]
				var path: Array = event["path"]
				for step_cell: Vector2i in path:
					if grid.in_bounds(step_cell) and grid.cell_kind(step_cell) != GameTypes.CellKind.WALL:
						cell_of[move_id] = step_cell
			&"operate":
				var op_pos: Vector2i = event["pos"]
				var outputs: Array = event["outputs"]
				var new_waves: Dictionary = operate_output_waves(event, wave_of, chain_of)
				for snapshot: Dictionary in outputs:
					var out_id: int = snapshot["id"]
					density_of[out_id] = snapshot["density"]
					type_of[out_id] = snapshot["type"]
					if new_waves.has(out_id):
						wave_of[out_id] = int(new_waves[out_id])
					var history: Array = snapshot["chain"]
					var before: Array = chain_of.get(out_id, [])
					# A lone Adder pass keeps the history: it is not "the last operator".
					if history.size() != before.size() or not op_of.has(out_id):
						if not history.is_empty():
							op_of[out_id] = op_pos
					chain_of[out_id] = history.duplicate()
					cell_of[out_id] = op_pos
				var actions: Array = event["actions"]
				for action: Dictionary in actions:
					var discarded: int = int(action.get("discarded", 0))
					if discarded > 0:
						var merged_type: int = 0
						var merged_ids: Array = action.get("outputs", [])
						if not merged_ids.is_empty():
							merged_type = type_of.get(int(merged_ids[0]), 0)
						var cap_key: Vector3i = Vector3i(op_pos.x, op_pos.y, merged_type)
						capped[cap_key] = capped.get(cap_key, 0) + discarded
						capped_merges[cap_key] = capped_merges.get(cap_key, 0) + 1
			&"combo":
				var combo_pos: Vector2i = event["pos"]
				combos.append({"id": String(event["id"]), "cell": [combo_pos.x, combo_pos.y]})
			&"collect", &"lost":
				var end_id: int = event["id"]
				var end_pos: Vector2i = event["pos"]
				var end: String = "collect"
				if kind == &"lost":
					end = String(event["reason"])
					var cell: Vector2i = cell_of.get(end_id, end_pos)
					if end == String(GameTypes.LOST_REJECTED):
						cell = end_pos
					var particle_type: int = type_of.get(end_id, 0)
					var loss_key: String = "%s|%d|%d|%d" % [end, cell.x, cell.y, particle_type]
					if not losses.has(loss_key):
						losses[loss_key] = {
							"reason": end, "cell": [cell.x, cell.y], "at": [end_pos.x, end_pos.y],
							"type": particle_type, "count": 0, "density": 0,
						}
					var loss: Dictionary = losses[loss_key]
					loss["count"] = int(loss["count"]) + 1
					loss["density"] = int(loss["density"]) + density_of.get(end_id, 1)
				var chain: Array = chain_of.get(end_id, [])
				if not chain.is_empty():
					var last_op: Vector2i = op_of.get(end_id, end_pos)
					var chain_key: String = "%s|%s|%d|%d" % [end, str(chain), last_op.x, last_op.y]
					if not endings.has(chain_key):
						endings[chain_key] = {"chain": chain.duplicate(), "cell": [last_op.x, last_op.y], "end": end, "count": 0, "waves": {}}
					var ending: Dictionary = endings[chain_key]
					ending["count"] = int(ending["count"]) + 1
					var waves: Dictionary = ending["waves"]
					var wave: int = wave_of.get(end_id, -1)
					waves[wave] = int(waves.get(wave, 0)) + 1

	var capped_list: Array = []
	for cap_key: Vector3i in capped:
		capped_list.append({"cell": [cap_key.x, cap_key.y], "units": capped[cap_key], "type": cap_key.z, "merges": capped_merges[cap_key]})
	return {
		"turn": result.turn,
		"arrangement": arrangement,
		"emitted": result.emitted_count,
		"collected": result.collected_count,
		"lost": result.lost_count,
		"collected_points": result.collected_points,
		"multiplier": result.multiplier,
		"combo_bonus": result.combo_bonus,
		"perfect": result.perfect,
		"perfect_bonus": result.perfect_bonus,
		"efficiency_bonus": result.efficiency_bonus,
		"near_miss_bonus": result.near_miss_bonus,
		"score_gained": result.score_gained,
		"chaos_before": result.chaos_before,
		"chaos_after": result.chaos_after,
		"in_equilibrium": in_band,
		"timed_out": result.timed_out,
		"outcome": String(result.outcome),
		"zone_delivered": Array(result.zone_delivered),
		"waiting_after": Array(result.waiting_after),
		"care_points": result.care_points,
		"combos": combos,
		"losses": losses.values(),
		"capped": capped_list,
		"endings": endings.values(),
	}
