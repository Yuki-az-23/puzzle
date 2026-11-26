extends RefCounted
## Resolves one whole turn (Pulse + Cascade, spec 15.3) instantly and returns
## the event log.
##
##     const CascadeResolver := preload("res://src/systems/cascade_resolver.gd")
##     var result: TurnResult = CascadeResolver.resolve(grid, spawns, entropy_copy)
##
## Deterministic: the same grid, spawns and starting chaos always give an
## identical event log. The grid is only read. The EntropyManager passed in IS
## modified (pass a clone() to simulate without committing).
##
## Rules implemented here:
## - Step 0 (Pulse): every spawn entry creates `count` particles stacked on its
##   cell. Particle ids are handed out from 1 in spawn order.
## - Each cascade step, every live particle (in id order) moves `speed` cells in
##   its direction: 1 normally, 2 when Excited. After each single cell:
##     outside the grid          -> lost (&"exit")
##     wall                      -> lost (&"wall")
##     collector accepting it    -> collected
##     collector not accepting   -> lost (&"rejected")
##     cell with an operator     -> stops there and waits to be processed
##     empty or source cell      -> keeps going
##   So an Excited particle stops early on the first of those it meets.
## - Then every operator that received particles this step processes them as
##   ONE group (sorted by id), operators taken in row-major order. Outputs sit
##   on the operator cell and start moving on the next step.
## - Particles never interact outside operators; any number may share a cell.
## - After GameTypes.MAX_CASCADE_STEPS (200) steps everything still alive is
##   lost (&"timeout"). The same happens early if more than
##   GameTypes.MAX_LIVE_PARTICLES particles are alive at the end of a step
##   (guards against Multiplier loops).
## - Combos (15.4): when an operator acts on a group, each input it acted on
##   contributes "its history + this operator"; the longest combo sequence
##   that is a suffix of any of those triggers ONE combo for that operation.
##   Pass-throughs (lone Adder pass, Refined through a Subtractor) neither
##   extend a history nor trigger combos.
##
## The returned TurnResult has the cascade facts filled in (steps, counts,
## collected_points, zone_delivered, combos, multiplier, combo_bonus,
## chaos_before / chaos_after, timed_out). Scores, perfect, bonuses and the
## level outcome are added by GameSession.

const GameTypes := preload("res://src/systems/game_types.gd")
const ParticleData := preload("res://src/particles/particle_data.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GridManager := preload("res://src/grid/grid_manager.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const ScoreManager := preload("res://src/systems/score_manager.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")


## Builds one spawn entry for resolve():
## {type: int, density: int, pos: Vector2i, dir: Vector2i, source_index: int, count: int}
static func make_spawn(type: int, density: int, pos: Vector2i, dir: Vector2i, source_index: int = -1, count: int = 1) -> Dictionary:
	return {
		"type": type,
		"density": clampi(density, GameTypes.MIN_DENSITY, GameTypes.MAX_DENSITY),
		"pos": pos,
		"dir": dir,
		"source_index": source_index,
		"count": count,
	}


## Simulates one turn. `spawns` is a list of make_spawn() entries, in the order
## ids should be assigned. `entropy` is updated in place.
static func resolve(grid: GridManager, spawns: Array[Dictionary], entropy: EntropyManager) -> TurnResult:
	var result: TurnResult = TurnResult.new()
	result.chaos_before = entropy.chaos
	result.zone_delivered.resize(grid.collectors.size())
	result.zone_delivered.fill(0)

	var next_id: int = 1
	var live: Array[ParticleData] = []
	var events: Array = []

	# --- Step 0: Pulse -------------------------------------------------------
	for spawn: Dictionary in spawns:
		var count: int = spawn["count"]
		var spawn_type: int = spawn["type"]
		var spawn_density: int = spawn["density"]
		var spawn_pos: Vector2i = spawn["pos"]
		var spawn_dir: Vector2i = spawn["dir"]
		var source_index: int = spawn["source_index"]
		for i: int in count:
			var particle: ParticleData = ParticleData.create(next_id, spawn_type, spawn_density, spawn_pos, spawn_dir)
			particle.source_index = source_index
			next_id += 1
			live.append(particle)
			events.append({
				"t": &"spawn",
				"id": particle.id,
				"type": particle.type,
				"density": particle.density,
				"state": particle.state,
				"pos": particle.pos,
				"dir": particle.dir,
				"source_index": source_index,
			})
		entropy.apply(GameTypes.W_EMIT, count)
	result.emitted_count = live.size()
	_append_entropy_event(events, entropy)
	result.steps.append(events)

	# --- Cascade -------------------------------------------------------------
	var operators: Array[OperatorBase] = grid.operators_row_major()
	var step: int = 0
	while not live.is_empty() and step < GameTypes.MAX_CASCADE_STEPS:
		step += 1
		events = []
		var outcome_events: Array = []
		var arrivals: Dictionary = {}
		var next_live: Array[ParticleData] = []

		for particle: ParticleData in live:
			var from: Vector2i = particle.pos
			var path: Array[Vector2i] = []
			var still_moving: bool = true
			for i: int in particle.speed:
				particle.pos += particle.dir
				path.append(particle.pos)
				if not grid.in_bounds(particle.pos):
					_lose(particle, GameTypes.LOST_EXIT, outcome_events, entropy, result)
					still_moving = false
					break
				var kind: int = grid.cell_kind(particle.pos)
				if kind == GameTypes.CellKind.WALL:
					_lose(particle, GameTypes.LOST_WALL, outcome_events, entropy, result)
					still_moving = false
					break
				if kind == GameTypes.CellKind.COLLECTOR:
					var collector: LevelData.CollectorDef = grid.collector_at(particle.pos)
					if collector.accepts_type(particle.type):
						_collect(particle, collector, outcome_events, entropy, result)
					else:
						_lose(particle, GameTypes.LOST_REJECTED, outcome_events, entropy, result)
					still_moving = false
					break
				if grid.has_operator(particle.pos):
					if not arrivals.has(particle.pos):
						var bucket: Array[ParticleData] = []
						arrivals[particle.pos] = bucket
					var group_here: Array[ParticleData] = arrivals[particle.pos]
					group_here.append(particle)
					still_moving = false
					break
			events.append({"t": &"move", "id": particle.id, "from": from, "to": particle.pos, "path": path})
			if still_moving:
				next_live.append(particle)

		events.append_array(outcome_events)

		for op: OperatorBase in operators:
			if not arrivals.has(op.pos):
				continue
			var group: Array[ParticleData] = arrivals[op.pos]
			var op_result: OperatorBase.Result = op.process(group, next_id)
			next_id += op_result.ids_used
			entropy.apply_events(op_result.entropy_events)

			var input_ids: Array[int] = []
			for particle: ParticleData in group:
				input_ids.append(particle.id)
			var snapshots: Array[Dictionary] = []
			for output: ParticleData in op_result.outputs:
				snapshots.append(output.snapshot())
				next_live.append(output)
			events.append({
				"t": &"operate",
				"pos": op.pos,
				"op": op.type,
				"dir": op.dir,
				"kind": op_result.kind,
				"inputs": input_ids,
				"removed": Array(op_result.removed),
				"outputs": snapshots,
				"actions": op_result.actions,
			})
			for action: Dictionary in op_result.actions:
				result.capped_density += int(action.get("discarded", 0))

			var combo: Dictionary = detect_combo(op.type, op_result.acted)
			if not combo.is_empty():
				var combo_id: StringName = combo["id"]
				var combo_name: String = combo["name"]
				var combo_multiplier: int = combo["multiplier"]
				var combo_bonus: int = combo["bonus"]
				result.combos.append(combo_name)
				result.combo_ids.append(combo_id)
				result.combo_bonus += combo_bonus
				result.multiplier = maxi(result.multiplier, combo_multiplier)
				events.append({
					"t": &"combo",
					"name": combo_name,
					"id": combo_id,
					"multiplier": combo_multiplier,
					"bonus": combo_bonus,
					"pos": op.pos,
				})

		next_live.sort_custom(_id_less)
		live = next_live

		if not live.is_empty() and (step >= GameTypes.MAX_CASCADE_STEPS or live.size() > GameTypes.MAX_LIVE_PARTICLES):
			for particle: ParticleData in live:
				_lose(particle, GameTypes.LOST_TIMEOUT, events, entropy, result)
			live.clear()
			result.timed_out = true

		_append_entropy_event(events, entropy)
		result.steps.append(events)

	result.step_count = step
	result.chaos_after = entropy.chaos
	return result


## The combo completed by an operator of `op_type` acting on `acted` (the
## inputs it really acted on): the longest combo sequence that is a suffix of
## any input's history plus `op_type`. Returns the GameTypes.COMBOS entry, or
## an empty Dictionary. Ties in length go to the input with the lowest id.
static func detect_combo(op_type: int, acted: Array[ParticleData]) -> Dictionary:
	var best: Dictionary = {}
	var best_length: int = 0
	for particle: ParticleData in acted:
		var sequence: PackedInt32Array = particle.chain.duplicate()
		sequence.append(op_type)
		var combo: Dictionary = GameTypes.match_combo(sequence)
		if combo.is_empty():
			continue
		var combo_sequence: Array = combo["sequence"]
		if combo_sequence.size() > best_length:
			best = combo
			best_length = combo_sequence.size()
	return best


static func _collect(particle: ParticleData, collector: LevelData.CollectorDef, events: Array, entropy: EntropyManager, result: TurnResult) -> void:
	var points: int = ScoreManager.particle_points(particle.density, particle.is_refined())
	result.collected_count += 1
	result.collected_points += points
	result.zone_delivered[collector.index] += particle.density
	entropy.apply(GameTypes.W_COLLECT)
	events.append({
		"t": &"collect",
		"id": particle.id,
		"pos": particle.pos,
		"zone_index": collector.index,
		"points": points,
		"density": particle.density,
		"refined": particle.is_refined(),
		"type": particle.type,
	})


static func _lose(particle: ParticleData, reason: StringName, events: Array, entropy: EntropyManager, result: TurnResult) -> void:
	result.lost_count += 1
	entropy.apply(GameTypes.W_LOST)
	events.append({"t": &"lost", "id": particle.id, "pos": particle.pos, "reason": reason})


static func _append_entropy_event(events: Array, entropy: EntropyManager) -> void:
	if entropy.enabled:
		events.append({"t": &"entropy", "chaos": entropy.chaos})


static func _id_less(a: ParticleData, b: ParticleData) -> bool:
	return a.id < b.id
