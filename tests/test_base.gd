extends RefCounted
## Base class for unit tests.
##
## A test file is tests/unit/test_<something>.gd with:
##     extends "res://tests/test_base.gd"
##     func test_something() -> void:
##         assert_eq(1 + 1, 2)
## Every method whose name starts with "test_" runs on a FRESH instance.
## before_each() / after_each() run around every test. A test fails when an
## assert fails, when it makes no assertion at all, or when the engine logs
## more errors (script errors, push_error) than `expected_errors`.
## A test that walks every shipped level file iterates `shipped_levels()`.
##
## Run:  godot --headless --path . --script res://tests/run_tests.gd [-- filter]

const GameTypes := preload("res://src/systems/game_types.gd")
const ParticleData := preload("res://src/particles/particle_data.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")

const RED: int = GameTypes.ParticleType.RED
const BLUE: int = GameTypes.ParticleType.BLUE
const GREEN: int = GameTypes.ParticleType.GREEN
const YELLOW: int = GameTypes.ParticleType.YELLOW

const DRIFTING: int = GameTypes.ParticleState.DRIFTING
const EXCITED: int = GameTypes.ParticleState.EXCITED
const DENSE: int = GameTypes.ParticleState.DENSE
const REFINED: int = GameTypes.ParticleState.REFINED
const FRAGMENTED: int = GameTypes.ParticleState.FRAGMENTED

const ADDER: int = GameTypes.OpType.ADDER
const SUBTRACTOR: int = GameTypes.OpType.SUBTRACTOR
const MULTIPLIER: int = GameTypes.OpType.MULTIPLIER
const DIVIDER: int = GameTypes.OpType.DIVIDER

const UP: Vector2i = Vector2i(0, -1)
const RIGHT: Vector2i = Vector2i(1, 0)
const DOWN: Vector2i = Vector2i(0, 1)
const LEFT: Vector2i = Vector2i(-1, 0)

## The SceneTree running the tests (set by the runner).
var tree: SceneTree = null
## Engine errors this test is allowed to cause (e.g. an intentional push_error).
var expected_errors: int = 0

var _failures: PackedStringArray = PackedStringArray()
var _assert_count: int = 0


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func get_failures() -> PackedStringArray:
	return _failures


func get_assert_count() -> int:
	return _assert_count


# ----------------------------------------------------------------------------
# Assertions
# ----------------------------------------------------------------------------

func fail(message: String) -> void:
	_assert_count += 1
	_failures.append(message)


func assert_true(condition: bool, message: String = "") -> void:
	_assert_count += 1
	if not condition:
		_failures.append("expected true%s" % _suffix(message))


func assert_false(condition: bool, message: String = "") -> void:
	_assert_count += 1
	if condition:
		_failures.append("expected false%s" % _suffix(message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	_assert_count += 1
	if not _same(actual, expected):
		_failures.append("expected %s but got %s%s" % [_show(expected), _show(actual), _suffix(message)])


func assert_ne(actual: Variant, not_expected: Variant, message: String = "") -> void:
	_assert_count += 1
	if _same(actual, not_expected):
		_failures.append("expected something other than %s%s" % [_show(actual), _suffix(message)])


func assert_near(actual: float, expected: float, message: String = "", tolerance: float = 0.0001) -> void:
	_assert_count += 1
	if absf(actual - expected) > tolerance:
		_failures.append("expected about %s but got %s%s" % [str(expected), str(actual), _suffix(message)])


func assert_null(value: Variant, message: String = "") -> void:
	_assert_count += 1
	if value != null:
		_failures.append("expected null but got %s%s" % [_show(value), _suffix(message)])


func assert_not_null(value: Variant, message: String = "") -> void:
	_assert_count += 1
	if value == null:
		_failures.append("expected a value but got null%s" % _suffix(message))


## Passes when any entry of `list` contains `fragment` (for error messages).
func assert_any_contains(list: PackedStringArray, fragment: String, message: String = "") -> void:
	_assert_count += 1
	for entry: String in list:
		if entry.contains(fragment):
			return
	_failures.append("no entry contains '%s' in %s%s" % [fragment, str(list), _suffix(message)])


func _suffix(message: String) -> String:
	return "" if message.is_empty() else " (%s)" % message


func _show(value: Variant) -> String:
	if typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME:
		return "\"%s\"" % str(value)
	return str(value)


func _same(a: Variant, b: Variant) -> bool:
	var type_a: int = typeof(a)
	var type_b: int = typeof(b)
	var numeric_a: bool = type_a == TYPE_INT or type_a == TYPE_FLOAT
	var numeric_b: bool = type_b == TYPE_INT or type_b == TYPE_FLOAT
	var text_a: bool = type_a == TYPE_STRING or type_a == TYPE_STRING_NAME
	var text_b: bool = type_b == TYPE_STRING or type_b == TYPE_STRING_NAME
	if numeric_a and numeric_b:
		return float(a) == float(b)
	if text_a and text_b:
		return str(a) == str(b)
	if type_a != type_b:
		# Typed and untyped arrays / packed arrays compare by content.
		if _is_array_like(type_a) and _is_array_like(type_b):
			return str(Array(a)) == str(Array(b))
		return false
	return a == b


func _is_array_like(type: int) -> bool:
	return type == TYPE_ARRAY or type == TYPE_PACKED_INT32_ARRAY or type == TYPE_PACKED_INT64_ARRAY \
			or type == TYPE_PACKED_STRING_ARRAY or type == TYPE_PACKED_FLOAT32_ARRAY \
			or type == TYPE_PACKED_FLOAT64_ARRAY or type == TYPE_PACKED_VECTOR2_ARRAY


# ----------------------------------------------------------------------------
# Shipped levels
# ----------------------------------------------------------------------------

## Every level number 1..GameTypes.LEVEL_COUNT that a test walks over the
## shipped level files (every one has a file; a test that walks a missing
## one fails).
static func shipped_levels() -> Array[int]:
	var result: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		result.append(n)
	return result


## The file of level `n` (the LevelManager rule: world_W/level_NN.json).
static func level_path(n: int) -> String:
	return "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]


# ----------------------------------------------------------------------------
# Builders
# ----------------------------------------------------------------------------

## A small valid level: 7x7, one red source at [0, 3] going right emitting one
## particle for one turn, one collector at [6, 3] accepting red, plenty of
## every operator, no entropy. `overrides` replaces top-level keys.
func level_dict(overrides: Dictionary = {}) -> Dictionary:
	var data: Dictionary = {
		"number": 1,
		"name": "Test Level",
		"grid_size": [7, 7],
		"operators_available": {"adder": 9, "subtractor": 9, "multiplier": 9, "divider": 9},
		"sources": [
			{"position": [0, 3], "type": "red", "direction": "right", "wave": [1]},
		],
		"collection_zones": [
			{"position": [6, 3], "accepts": ["red"], "required": 1},
		],
		"entropy": null,
		"stars": {"1_star": 0, "2_star": 100, "3_star": 200},
	}
	for key: Variant in overrides:
		data[key] = overrides[key]
	return data


## Standard entropy block for tests (30-70 zone, 95 / 5 thresholds, start 50).
func entropy_dict(overrides: Dictionary = {}) -> Dictionary:
	var data: Dictionary = {
		"equilibrium_min": 30, "equilibrium_max": 70,
		"overload_threshold": 95, "stagnation_threshold": 5, "start": 50,
	}
	for key: Variant in overrides:
		data[key] = overrides[key]
	return data


## Level built from level_dict(overrides); records a failure when it is invalid.
func make_level(overrides: Dictionary = {}) -> LevelData:
	var level: LevelData = LevelData.from_dict(level_dict(overrides))
	if not level.is_valid():
		fail("test level is invalid: %s" % str(level.errors))
	return level


## Session on make_level(overrides).
func make_session(overrides: Dictionary = {}) -> GameSession:
	return GameSession.create(make_level(overrides))


## Source entry for level dictionaries.
func source(pos: Array, type: String, direction: String, wave: Array, density: int = 1) -> Dictionary:
	return {"position": pos, "type": type, "direction": direction, "wave": wave, "density": density}


## Collector entry for level dictionaries.
func collector(pos: Array, accepts: Array, required: int = 1) -> Dictionary:
	return {"position": pos, "accepts": accepts, "required": required}


## Particle for operator tests.
func particle(id: int, type: int, density: int, state: int = DRIFTING, chain: Array = []) -> ParticleData:
	var p: ParticleData = ParticleData.create(id, type, density, Vector2i(1, 1), RIGHT, state)
	p.density = density
	p.chain = PackedInt32Array(chain)
	return p


## Typed group for OperatorBase.process().
func group_of(particles: Array) -> Array[ParticleData]:
	var group: Array[ParticleData] = []
	for item: ParticleData in particles:
		group.append(item)
	return group


## Events with "t" == kind, across all steps.
func events_of(result: TurnResult, kind: StringName) -> Array[Dictionary]:
	return result.events_of(kind)


## Densities of a list of particles or snapshots, in order.
func densities_of(items: Array) -> Array[int]:
	var list: Array[int] = []
	for item: Variant in items:
		if item is ParticleData:
			var p: ParticleData = item
			list.append(p.density)
		else:
			var snapshot: Dictionary = item
			var density: int = snapshot["density"]
			list.append(density)
	return list


## Types of a list of particles or snapshots, in order.
func types_of(items: Array) -> Array[int]:
	var list: Array[int] = []
	for item: Variant in items:
		if item is ParticleData:
			var p: ParticleData = item
			list.append(p.type)
		else:
			var snapshot: Dictionary = item
			var type: int = snapshot["type"]
			list.append(type)
	return list
