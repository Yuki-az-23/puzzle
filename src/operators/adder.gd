extends "res://src/operators/operator_base.gd"
## Adder [+], shown to the player as Kin (spec 15.2; names: spec 15.20).
##
## Per particle type in the arriving group: k particles of that type become one
## particle with density min(9, sum). Density above 9 is discarded.
## - k >= 2: the output is a NEW particle (new id), state Dense - or Refined
##   when every merged input was Refined. All k inputs are removed.
##   Entropy: adder_absorb x (k - 1).
## - k == 1: the lone particle passes through unchanged (same id, state,
##   density and history); it is only redirected. This does not count as the
##   Adder acting on it, so it adds nothing to the particle's history.
##
## History of a merged particle: the history of the input that is furthest
## along towards a combo (GameTypes.combo_progress of history + Adder), ties
## broken by the longer history, then by the lower id; plus the Adder itself.
## Types are processed in ParticleType order, so outputs are ordered by type.


func _init() -> void:
	type = GameTypes.OpType.ADDER


func process(group: Array[ParticleData], next_id: int) -> Result:
	var result: Result = Result.new()
	for particle_type: int in GameTypes.PARTICLE_TYPE_COUNT:
		var members: Array[ParticleData] = []
		for particle: ParticleData in group:
			if particle.type == particle_type:
				members.append(particle)
		if members.is_empty():
			continue
		if members.size() == 1:
			_pass_through(result, members[0])
			continue
		_merge(result, members, next_id + result.ids_used)
		result.ids_used += 1
	return result


func _merge(result: Result, members: Array[ParticleData], new_id: int) -> void:
	var total: int = 0
	var all_refined: bool = true
	var input_ids: Array[int] = []
	var donor: ParticleData = members[0]
	var donor_progress: int = -1
	for particle: ParticleData in members:
		total += particle.density
		if not particle.is_refined():
			all_refined = false
		input_ids.append(particle.id)
		result.removed.append(particle.id)
		result.acted.append(particle)
		var progress: int = GameTypes.combo_progress(_chain_plus_self(particle))
		var better: bool = progress > donor_progress
		if progress == donor_progress and particle.chain.size() > donor.chain.size():
			better = true
		if better:
			donor = particle
			donor_progress = progress

	var merged: ParticleData = ParticleData.new()
	merged.id = new_id
	merged.type = members[0].type
	merged.density = mini(GameTypes.MAX_DENSITY, total)
	merged.state = GameTypes.ParticleState.REFINED if all_refined else GameTypes.ParticleState.DENSE
	merged.pos = pos
	merged.dir = dir
	merged.chain = _chain_plus_self(donor)
	merged.source_index = members[0].source_index
	result.outputs.append(merged)

	var action: Dictionary = _add_action(result, GameTypes.KIND_MERGE, input_ids, [merged.id])
	action["discarded"] = total - merged.density
	_add_entropy(result, GameTypes.W_ADDER_ABSORB, members.size() - 1)
