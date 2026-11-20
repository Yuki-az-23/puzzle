extends RefCounted
## One information particle inside a cascade simulation.
##
## Plain data, no scene tree. Particles only exist while a turn is being
## resolved (15.1: no particle survives a turn). The UI never holds these
## objects; it receives snapshot() dictionaries inside the event log.
##
##     const ParticleData := preload("res://src/particles/particle_data.gd")

const GameTypes := preload("res://src/systems/game_types.gd")
const Self := preload("res://src/particles/particle_data.gd")

## Unique within one turn (ids restart at 1 every turn). A particle keeps its
## id through 1 -> 1 transformations (lone Adder pass, Subtractor refine or
## collapse, Divider on density 1-2); merges and splits create new ids.
var id: int = 0
## GameTypes.ParticleType.
var type: int = GameTypes.ParticleType.RED
## 1..9.
var density: int = 1
## GameTypes.ParticleState.
var state: int = GameTypes.ParticleState.DRIFTING
## Current grid cell (x = column, y = row).
var pos: Vector2i = Vector2i.ZERO
## Unit direction of travel.
var dir: Vector2i = GameTypes.DIR_RIGHT
## Operator history: the OpType of every operator that ACTED on this particle
## or its ancestors, oldest first. Pass-throughs (lone Adder pass, Refined
## particle through a Subtractor) are not recorded. Drives combo detection.
var chain: PackedInt32Array = PackedInt32Array()
## Index of the source that emitted this particle or its first ancestor;
## -1 for debug-spawned particles.
var source_index: int = -1

## Cells moved per cascade step: 2 while Excited, otherwise 1. Derived from
## [member state]; read-only.
var speed: int:
	get:
		return GameTypes.speed_for_state(state)


## Convenience constructor.
static func create(
		p_id: int, p_type: int, p_density: int, p_pos: Vector2i, p_dir: Vector2i,
		p_state: int = GameTypes.ParticleState.DRIFTING) -> Self:
	var particle: Self = Self.new()
	particle.id = p_id
	particle.type = p_type
	particle.density = clampi(p_density, GameTypes.MIN_DENSITY, GameTypes.MAX_DENSITY)
	particle.pos = p_pos
	particle.dir = p_dir
	particle.state = p_state
	return particle


## True when the particle is Refined (scores x3 when collected).
func is_refined() -> bool:
	return state == GameTypes.ParticleState.REFINED


## True when the particle is Excited (moves 2 cells per step).
func is_excited() -> bool:
	return state == GameTypes.ParticleState.EXCITED


## Independent copy (same id).
func duplicate() -> Self:
	var copy: Self = Self.new()
	copy.id = id
	copy.type = type
	copy.density = density
	copy.state = state
	copy.pos = pos
	copy.dir = dir
	copy.chain = chain.duplicate()
	copy.source_index = source_index
	return copy


## Plain-data copy for event logs:
## {id: int, type: int, density: int, state: int, pos: Vector2i, dir: Vector2i,
##  chain: Array[int] (OpType history), speed: int, source_index: int}
func snapshot() -> Dictionary:
	return {
		"id": id,
		"type": type,
		"density": density,
		"state": state,
		"pos": pos,
		"dir": dir,
		"chain": Array(chain),
		"speed": speed,
		"source_index": source_index,
	}


## Screen-reader / debug description, e.g. "Amplitude circle particle, density 5, drifting".
func describe() -> String:
	return GameTypes.describe_particle(type, density, state)


func _to_string() -> String:
	return "P#%d(%s d%d %s @%d,%d %s)" % [
		id,
		GameTypes.particle_type_key(type),
		density,
		GameTypes.state_abbreviation(state),
		pos.x, pos.y,
		GameTypes.dir_arrow(dir),
	]
