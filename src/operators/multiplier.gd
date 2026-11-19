extends "res://src/operators/operator_base.gd"
## Multiplier [*], shown to the player as Echo (spec 15.2; names: spec 15.20).
##
## Per particle, in id order: N = max(2, ceil(density / 3)) outputs. The
## density is shared out as evenly as possible, larger shares first, each at
## least 1:
##     d: 1 -> [1, 1]   2 -> [1, 1]   3 -> [2, 1]   4 -> [2, 2]   5 -> [3, 2]
##        6 -> [3, 3]   7 -> [3, 2, 2]   8 -> [3, 3, 2]   9 -> [3, 3, 3]
## Density 1 is the only case that creates density; every other case conserves it.
## All outputs are NEW particles (new ids) of the same type in state Excited
## (they move 2 cells per step); the input is removed.
## Entropy: multiplier_extra x (N - 1).


func _init() -> void:
	type = GameTypes.OpType.MULTIPLIER


func process(group: Array[ParticleData], next_id: int) -> Result:
	var result: Result = Result.new()
	for particle: ParticleData in group:
		var shares: PackedInt32Array = output_densities(particle.density)
		var chain: PackedInt32Array = _chain_plus_self(particle)
		var output_ids: Array[int] = []
		for share: int in shares:
			var copy: ParticleData = ParticleData.new()
			copy.id = next_id + result.ids_used
			result.ids_used += 1
			copy.type = particle.type
			copy.density = share
			copy.state = GameTypes.ParticleState.EXCITED
			copy.pos = pos
			copy.dir = dir
			copy.chain = chain.duplicate()
			copy.source_index = particle.source_index
			result.outputs.append(copy)
			output_ids.append(copy.id)
		result.removed.append(particle.id)
		result.acted.append(particle)
		_add_action(result, GameTypes.KIND_DUPLICATE, [particle.id], output_ids)
		_add_entropy(result, GameTypes.W_MULTIPLIER_EXTRA, shares.size() - 1)
	return result


## Densities of the outputs for an input of the given density (see the table
## in the class description).
static func output_densities(density: int) -> PackedInt32Array:
	var count: int = maxi(2, ceili(float(density) / 3.0))
	var shares: PackedInt32Array = PackedInt32Array()
	var base: int = density / count
	var remainder: int = density % count
	for i: int in count:
		var share: int = base + (1 if i < remainder else 0)
		shares.append(maxi(1, share))
	return shares
