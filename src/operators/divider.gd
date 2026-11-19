extends "res://src/operators/operator_base.gd"
## Divider [/], shown to the player as Prism (spec 15.2; names: spec 15.20).
##
## Per particle, in id order: N = ceil(density / 2) outputs of density 2, the
## last one density 1 when the density is odd:
##     d: 1 -> [1]   2 -> [2]   3 -> [2, 1]   4 -> [2, 2]   5 -> [2, 2, 1]
##        8 -> [2, 2, 2, 2]   9 -> [2, 2, 2, 2, 1]
## Outputs at odd index (1, 3, ...) change to the next type after the INPUT
## type in the cycle red -> blue -> green -> yellow -> red; outputs at even
## index keep the input type. So a red 5 gives red 2, blue 2, red 1.
## All outputs are in state Fragmented.
## - N >= 2: outputs are NEW particles (new ids); the input is removed.
## - N == 1 (density 1 or 2): the particle keeps its id and density and only
##   becomes Fragmented. This still counts as the Divider acting on it (it is
##   added to the history), so it can start a "/ + -" combo.
## Entropy: divider_extra x (N - 1).


func _init() -> void:
	type = GameTypes.OpType.DIVIDER


func process(group: Array[ParticleData], next_id: int) -> Result:
	var result: Result = Result.new()
	for particle: ParticleData in group:
		var shares: PackedInt32Array = output_densities(particle.density)
		var chain: PackedInt32Array = _chain_plus_self(particle)
		result.acted.append(particle)

		if shares.size() == 1:
			var same: ParticleData = _redirected(particle)
			same.state = GameTypes.ParticleState.FRAGMENTED
			same.chain = chain
			result.outputs.append(same)
			_add_action(result, GameTypes.KIND_FRAGMENT, [particle.id], [same.id])
			continue

		var output_ids: Array[int] = []
		for i: int in shares.size():
			var shard: ParticleData = ParticleData.new()
			shard.id = next_id + result.ids_used
			result.ids_used += 1
			shard.type = output_type(particle.type, i)
			shard.density = shares[i]
			shard.state = GameTypes.ParticleState.FRAGMENTED
			shard.pos = pos
			shard.dir = dir
			shard.chain = chain.duplicate()
			shard.source_index = particle.source_index
			result.outputs.append(shard)
			output_ids.append(shard.id)
		result.removed.append(particle.id)
		_add_action(result, GameTypes.KIND_FRAGMENT, [particle.id], output_ids)
		_add_entropy(result, GameTypes.W_DIVIDER_EXTRA, shares.size() - 1)
	return result


## Densities of the outputs for an input of the given density.
static func output_densities(density: int) -> PackedInt32Array:
	var shares: PackedInt32Array = PackedInt32Array()
	var remaining: int = maxi(1, density)
	while remaining > 0:
		var share: int = mini(2, remaining)
		shares.append(share)
		remaining -= share
	return shares


## Type of the output at `index` for an input of `input_type`.
static func output_type(input_type: int, index: int) -> int:
	if index % 2 == 1:
		return GameTypes.next_particle_type(input_type)
	return input_type
