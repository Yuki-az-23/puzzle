extends RefCounted
## Creates operator objects from an OpType.
##
##     const OperatorFactory := preload("res://src/operators/operator_factory.gd")
##     var op: OperatorBase = OperatorFactory.create(GameTypes.OpType.ADDER, Vector2i(2, 3), GameTypes.DIR_DOWN)
##
## Lives in its own file because operator_base.gd cannot preload its own
## subclasses (that would be a cyclic preload).

const GameTypes := preload("res://src/systems/game_types.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const Adder := preload("res://src/operators/adder.gd")
const Subtractor := preload("res://src/operators/subtractor.gd")
const Multiplier := preload("res://src/operators/multiplier.gd")
const Divider := preload("res://src/operators/divider.gd")


## New operator of the given GameTypes.OpType at `pos` facing `dir`.
## Returns null for an unknown type or a direction that is not one of the four
## unit vectors.
static func create(op_type: int, pos: Vector2i, dir: Vector2i) -> OperatorBase:
	if not GameTypes.is_valid_dir(dir):
		return null
	var op: OperatorBase = null
	match op_type:
		GameTypes.OpType.ADDER:
			op = Adder.new()
		GameTypes.OpType.SUBTRACTOR:
			op = Subtractor.new()
		GameTypes.OpType.MULTIPLIER:
			op = Multiplier.new()
		GameTypes.OpType.DIVIDER:
			op = Divider.new()
	if op == null:
		return null
	op.pos = pos
	op.dir = dir
	return op
