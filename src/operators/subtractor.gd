extends "res://src/operators/operator_base.gd"
## Subtractor [-], shown to the player as Tide (spec 15.2; names: spec 15.20).
##
## Per particle, in id order:
## - already Refined: passes through unchanged (only redirected); not an
##   action, nothing added to its history, no entropy change.
## - density <= 2: shatters. The particle is removed and scores nothing.
##   Entropy: subtractor_shatter.
## - density 3-4: becomes Refined at the same density (same id).
##   Entropy: subtractor_refine.
## - density >= 5: collapses to Refined at ceil(density / 2) (same id).
##   Entropy: subtractor_collapse.
## Shatter, refine and collapse all count as the Subtractor acting on the
## particle, so all three can complete a combo.


func _init() -> void:
	type = GameTypes.OpType.SUBTRACTOR


func process(group: Array[ParticleData], _next_id: int) -> Result:
	var result: Result = Result.new()
	for particle: ParticleData in group:
		if particle.is_refined():
			_pass_through(result, particle)
			continue

		result.acted.append(particle)
		if particle.density <= 2:
			result.removed.append(particle.id)
			_add_action(result, GameTypes.KIND_SHATTER, [particle.id], [])
			_add_entropy(result, GameTypes.W_SUBTRACTOR_SHATTER)
			continue

		var refined: ParticleData = _redirected(particle)
		refined.state = GameTypes.ParticleState.REFINED
		refined.chain = _chain_plus_self(particle)
		if particle.density >= 5:
			refined.density = collapsed_density(particle.density)
			_add_action(result, GameTypes.KIND_COLLAPSE, [particle.id], [refined.id])
			_add_entropy(result, GameTypes.W_SUBTRACTOR_COLLAPSE)
		else:
			_add_action(result, GameTypes.KIND_REFINE, [particle.id], [refined.id])
			_add_entropy(result, GameTypes.W_SUBTRACTOR_REFINE)
		result.outputs.append(refined)
	return result


## Density after a collapse: ceil(density / 2).
static func collapsed_density(density: int) -> int:
	return (density + 1) / 2
