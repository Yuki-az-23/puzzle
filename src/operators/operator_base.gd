extends RefCounted
## Base class for the four operator tiles (spec 15.2).
##
## An operator sits on one grid cell and has a facing direction. Everything it
## outputs leaves from its own cell in that direction. process() is PURE: it
## never modifies the input particles or the operator, so the same call can be
## used for the real turn and for previews.
##
##     const OperatorBase := preload("res://src/operators/operator_base.gd")
##
## Create instances with OperatorFactory.create(op_type, pos, dir)
## (res://src/operators/operator_factory.gd).

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const ParticleData := preload("res://src/particles/particle_data.gd")
const I18n := preload("res://src/systems/i18n.gd")


## What one operator did to one group of particles.
class Result:
	extends RefCounted
	## Dominant action for the whole group, for the event log, sounds and
	## animations. Priority when a group had mixed results:
	## Adder: merge > pass. Subtractor: collapse > refine > shatter > pass.
	## Multiplier: duplicate. Divider: fragment.
	var kind: StringName = &"pass"
	## Particles leaving the operator, positioned on the operator cell and
	## facing the operator direction. Always fresh objects (never the inputs).
	var outputs: Array[ParticleData] = []
	## Ids of input particles that no longer exist afterwards (merged, split
	## into several, or shattered). Inputs that pass through or are transformed
	## 1 -> 1 keep their id and are NOT listed here.
	var removed: PackedInt32Array = PackedInt32Array()
	## The input particles the operator really acted on (everything except
	## pass-throughs). Combo detection looks only at these.
	var acted: Array[ParticleData] = []
	## Per-particle detail, in processing order. Each entry:
	## {kind: StringName, inputs: Array[int] (ids), outputs: Array[int] (ids)}
	## Adder merges also carry "discarded": int (density lost to the cap of 9).
	var actions: Array[Dictionary] = []
	## Entropy bookkeeping: weight key (GameTypes.W_*) -> how many times it
	## applies. The caller multiplies by the level's weights (15.6).
	var entropy_events: Dictionary = {}
	## How many new particle ids were allocated, starting at the `next_id`
	## passed to process(). The caller must advance its counter by this much.
	var ids_used: int = 0

	## Sum of weights x counts for this result.
	func chaos_delta(weights: Dictionary) -> float:
		var total: float = 0.0
		for key: StringName in entropy_events:
			var count: int = entropy_events[key]
			var weight: float = weights.get(key, 0.0)
			total += weight * float(count)
		return total

	## Ids of the output particles.
	func output_ids() -> Array[int]:
		var ids: Array[int] = []
		for particle: ParticleData in outputs:
			ids.append(particle.id)
		return ids


## Priority of action kinds when choosing Result.kind (higher wins).
const KIND_PRIORITY: Dictionary = {
	&"pass": 0,
	&"shatter": 1,
	&"refine": 2,
	&"collapse": 3,
	&"merge": 4,
	&"duplicate": 4,
	&"fragment": 4,
}

## GameTypes.OpType. Set by each subclass.
var type: int = GameTypes.OpType.ADDER
## Grid cell the operator is placed on.
var pos: Vector2i = Vector2i.ZERO
## Facing direction: every output leaves this way.
var dir: Vector2i = GameTypes.DIR_RIGHT


## Processes all particles that arrived on this operator in one cascade step.
## `group` must be sorted by particle id (the resolver guarantees it).
## `next_id` is the first free particle id; new particles are numbered
## next_id, next_id + 1, ... and Result.ids_used says how many were taken.
## Subclasses override this.
func process(group: Array[ParticleData], _next_id: int) -> Result:
	var result: Result = Result.new()
	for particle: ParticleData in group:
		_pass_through(result, particle)
	return result


## The name the player reads ("Kin", from Names).
func get_display_name() -> String:
	return GameTypes.op_name(type)


## "+", "-", "*" or "/".
func get_symbol() -> String:
	return GameTypes.op_symbol(type)


## Tile colour.
func get_color() -> Color:
	return GameTypes.op_color(type)


## Plain-data description: {type: int, pos: Vector2i, dir: Vector2i}.
func snapshot() -> Dictionary:
	return {"type": type, "pos": pos, "dir": dir}


## The working name with a capital ("Adder"): the debug console and traces.
func get_id_name() -> String:
	return GameTypes.op_id_name(type)


## Screen-reader description, e.g. "Kin, plus, operator facing right, row 3,
## column 4" (rows and columns are 1-based for speech).
func describe() -> String:
	return I18n.t("%s, operator facing %s, row %d, column %d") % [
		Names.spoken(type), GameTypes.dir_word(dir), pos.y + 1, pos.x + 1,
	]


func _to_string() -> String:
	return "[%s]@%d,%d%s" % [get_symbol(), pos.x, pos.y, GameTypes.dir_arrow(dir)]


# --- helpers for subclasses -------------------------------------------------

## Copy of `particle` placed on this operator and facing its direction.
func _redirected(particle: ParticleData) -> ParticleData:
	var copy: ParticleData = particle.duplicate()
	copy.pos = pos
	copy.dir = dir
	return copy


## Adds `particle` to the result unchanged except for position and direction.
func _pass_through(result: Result, particle: ParticleData) -> void:
	var copy: ParticleData = _redirected(particle)
	result.outputs.append(copy)
	_add_action(result, GameTypes.KIND_PASS, [particle.id], [copy.id])


## Records one per-particle action and updates the dominant kind.
func _add_action(result: Result, kind: StringName, input_ids: Array[int], output_ids: Array[int]) -> Dictionary:
	var action: Dictionary = {"kind": kind, "inputs": input_ids, "outputs": output_ids}
	result.actions.append(action)
	var new_priority: int = KIND_PRIORITY.get(kind, 0)
	var old_priority: int = KIND_PRIORITY.get(result.kind, 0)
	if new_priority > old_priority:
		result.kind = kind
	return action


## Adds `count` occurrences of an entropy weight key to the result.
func _add_entropy(result: Result, key: StringName, count: int = 1) -> void:
	if count <= 0:
		return
	var current: int = result.entropy_events.get(key, 0)
	result.entropy_events[key] = current + count


## History of `particle` with this operator appended.
func _chain_plus_self(particle: ParticleData) -> PackedInt32Array:
	var chain: PackedInt32Array = particle.chain.duplicate()
	chain.append(type)
	return chain
