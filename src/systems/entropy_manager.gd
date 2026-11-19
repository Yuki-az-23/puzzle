extends RefCounted
## Tracks chaos for one level (spec 15.6).
##
##     const EntropyManager := preload("res://src/systems/entropy_manager.gd")
##
## One value, `chaos`, from 0 to 100; order is 100 - chaos. Chaos persists
## across turns. Every change is clamped to 0-100 as it happens (the gauge
## cannot go past either end, so order of events matters at the extremes).
## When the level has "entropy": null the manager is disabled: nothing changes
## chaos, there are no entropy fail conditions and in_equilibrium() is true.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Self := preload("res://src/systems/entropy_manager.gd")

## False for levels without an entropy gauge.
var enabled: bool = false
## Current chaos, 0-100. Stays at the start value while disabled.
var chaos: float = GameTypes.DEFAULT_CHAOS_START
## Lower edge of the equilibrium zone (inclusive).
var equilibrium_min: float = GameTypes.DEFAULT_EQUILIBRIUM_MIN
## Upper edge of the equilibrium zone (inclusive).
var equilibrium_max: float = GameTypes.DEFAULT_EQUILIBRIUM_MAX
## End of turn: chaos >= this loses the level (outcome "overload", shown as Overlord).
var overload_threshold: float = GameTypes.DEFAULT_OVERLOAD_THRESHOLD
## End of turn: chaos <= this loses the level (outcome "stasis", shown as Basis).
var stagnation_threshold: float = GameTypes.DEFAULT_STAGNATION_THRESHOLD
## Weight key (GameTypes.W_*) -> chaos change per event.
var weights: Dictionary = GameTypes.default_entropy_weights()


## Entropy state at the start of `level`.
static func from_level(level: LevelData) -> Self:
	var manager: Self = Self.new()
	manager.enabled = level.entropy_enabled
	manager.chaos = level.entropy_start if level.entropy_enabled else GameTypes.DEFAULT_CHAOS_START
	manager.equilibrium_min = level.equilibrium_min
	manager.equilibrium_max = level.equilibrium_max
	manager.overload_threshold = level.overload_threshold
	manager.stagnation_threshold = level.stagnation_threshold
	manager.weights = level.entropy_weights.duplicate()
	return manager


## Independent copy (used to simulate a turn without committing it).
func clone() -> Self:
	var copy: Self = Self.new()
	copy.enabled = enabled
	copy.chaos = chaos
	copy.equilibrium_min = equilibrium_min
	copy.equilibrium_max = equilibrium_max
	copy.overload_threshold = overload_threshold
	copy.stagnation_threshold = stagnation_threshold
	copy.weights = weights.duplicate()
	return copy


## Order side of the gauge: 100 - chaos.
func order() -> float:
	return GameTypes.CHAOS_MAX - chaos


## Chaos change for one occurrence of a weight key (0 for unknown keys).
func weight(key: StringName) -> float:
	return weights.get(key, 0.0)


## Applies `count` occurrences of the event `key` (GameTypes.W_*), clamping
## chaos to 0-100. Returns the new chaos. Does nothing while disabled.
func apply(key: StringName, count: int = 1) -> float:
	if not enabled or count <= 0:
		return chaos
	chaos = clampf(chaos + weight(key) * float(count), GameTypes.CHAOS_MIN, GameTypes.CHAOS_MAX)
	return chaos


## Applies a {weight key: count} dictionary (OperatorBase.Result.entropy_events).
func apply_events(events: Dictionary) -> float:
	for key: StringName in events:
		var count: int = events[key]
		apply(key, count)
	return chaos


## Debug: sets chaos directly (clamped to 0-100). Works even while disabled.
func set_chaos(value: float) -> void:
	chaos = clampf(value, GameTypes.CHAOS_MIN, GameTypes.CHAOS_MAX)


## True when chaos is within [equilibrium_min, equilibrium_max], or entropy is
## disabled.
func in_equilibrium() -> bool:
	if not enabled:
		return true
	return chaos >= equilibrium_min and chaos <= equilibrium_max


## True when enabled and chaos >= overload_threshold.
func is_overloaded() -> bool:
	return enabled and chaos >= overload_threshold


## True when enabled and chaos <= stagnation_threshold.
func is_stagnant() -> bool:
	return enabled and chaos <= stagnation_threshold


## End-of-turn check: &"overload", &"stasis" or &"" (level continues).
func check_end_of_turn() -> StringName:
	if is_overloaded():
		return GameTypes.OUTCOME_OVERLOAD
	if is_stagnant():
		return GameTypes.OUTCOME_STASIS
	return GameTypes.OUTCOME_NONE


## Near-miss (15.5): enabled, in the equilibrium zone, and within
## GameTypes.NEAR_MISS_MARGIN (5) of either edge of it.
func is_near_miss() -> bool:
	if not enabled or not in_equilibrium():
		return false
	return chaos - equilibrium_min <= GameTypes.NEAR_MISS_MARGIN \
			or equilibrium_max - chaos <= GameTypes.NEAR_MISS_MARGIN


## Screen-reader text, e.g.
## "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70."
func describe() -> String:
	if not enabled:
		return I18n.t("No entropy gauge on this level.")
	return I18n.t("Chaos %d percent, Order %d percent. %s zone %d to %d.") % [
		roundi(chaos), roundi(order()), Names.EQUILIBRIUM, roundi(equilibrium_min), roundi(equilibrium_max),
	]
