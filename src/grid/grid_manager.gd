extends RefCounted
## Grid state for one level: cell kinds, sources, collectors, walls and the
## operators the player has placed, with stock accounting.
##
##     const GridManager := preload("res://src/grid/grid_manager.gd")
##     var grid: GridManager = GridManager.create(level)
##
## Pure data, no scene tree, no particles (particles only exist inside a
## cascade). Coordinates are Vector2i(x, y): x = column from the left, y = row
## from the top, both from 0 (15.1).
##
## The UI should normally change operators through GameSession (which emits
## operators_changed and enforces the Plan phase) and use this class for
## read-only queries: session.grid.cell_kind(pos), session.grid.get_operator(pos)...
##
## A refused edit has a reason twice: placement_problem() is the sentence for
## the player, placement_code() / move_code() the fixed code (CODE_*) for a
## record of what happened (spec 15.28). Both follow the same rules.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const OperatorFactory := preload("res://src/operators/operator_factory.gd")
const Self := preload("res://src/grid/grid_manager.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

## Why an edit is refused, as a code (placement_code(), move_code()): a fixed
## word for the rule, never a text and never translated. GameSession adds
## CODE_LOCKED. Whoever records a refusal reads these; the grid knows nothing
## of any record.
const CODE_NONE: StringName = &""
const CODE_OUTSIDE: StringName = &"outside"
const CODE_OCCUPIED: StringName = &"occupied"
## The cell is a wall, a source or a collector.
const CODE_BLOCKED: StringName = &"blocked"
const CODE_NO_STOCK: StringName = &"no_stock"
const CODE_NO_OPERATOR: StringName = &"no_operator"
const CODE_OTHER: StringName = &"other"

## The level this grid was built from.
var level: LevelData
## x = width (columns), y = height (rows).
var size: Vector2i = Vector2i.ZERO
## Source definitions, same order and indices as level.sources.
var sources: Array[LevelData.SourceDef] = []
## Collector definitions, same order and indices as level.collectors.
var collectors: Array[LevelData.CollectorDef] = []
## Debug: when true, stock limits are not enforced (Force operator, spec 10.1).
var ignore_stock: bool = false

## Vector2i -> GameTypes.CellKind for every non-empty cell.
var _kinds: Dictionary[Vector2i, int] = {}
## Vector2i -> index into sources.
var _source_at: Dictionary[Vector2i, int] = {}
## Vector2i -> index into collectors.
var _collector_at: Dictionary[Vector2i, int] = {}
## Vector2i -> operator placed on that cell.
var _operators: Dictionary[Vector2i, OperatorBase] = {}
## GameTypes.OpType -> number currently placed.
var _placed_count: Dictionary[int, int] = {}


## Builds the grid for a (valid) level, with no operators placed.
static func create(p_level: LevelData) -> Self:
	var grid: Self = Self.new()
	grid._setup(p_level)
	return grid


func _setup(p_level: LevelData) -> void:
	level = p_level
	size = p_level.grid_size
	sources = p_level.sources
	collectors = p_level.collectors
	for wall: Vector2i in p_level.walls:
		_kinds[wall] = GameTypes.CellKind.WALL
	for source: LevelData.SourceDef in sources:
		_kinds[source.pos] = GameTypes.CellKind.SOURCE
		_source_at[source.pos] = source.index
	for collector: LevelData.CollectorDef in collectors:
		_kinds[collector.pos] = GameTypes.CellKind.COLLECTOR
		_collector_at[collector.pos] = collector.index
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		_placed_count[op_type] = 0


# ----------------------------------------------------------------------------
# Cell queries
# ----------------------------------------------------------------------------

## True when `pos` is inside the grid.
func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < size.x and pos.y < size.y


## GameTypes.CellKind of a cell. Cells outside the grid report WALL.
## An operator does not change the kind: operator cells are EMPTY cells.
func cell_kind(pos: Vector2i) -> int:
	if not in_bounds(pos):
		return GameTypes.CellKind.WALL
	return _kinds.get(pos, GameTypes.CellKind.EMPTY)


## True for an in-bounds wall cell.
func is_wall(pos: Vector2i) -> bool:
	return in_bounds(pos) and cell_kind(pos) == GameTypes.CellKind.WALL


## True for an in-bounds EMPTY cell with no operator on it.
func is_free(pos: Vector2i) -> bool:
	return in_bounds(pos) and cell_kind(pos) == GameTypes.CellKind.EMPTY and not _operators.has(pos)


## Index of the source on `pos`, or -1.
func source_index_at(pos: Vector2i) -> int:
	return _source_at.get(pos, -1)


## Index of the collector on `pos`, or -1.
func collector_index_at(pos: Vector2i) -> int:
	return _collector_at.get(pos, -1)


## Source definition on `pos`, or null.
func source_at(pos: Vector2i) -> LevelData.SourceDef:
	var index: int = source_index_at(pos)
	if index < 0:
		return null
	return sources[index]


## Collector definition on `pos`, or null.
func collector_at(pos: Vector2i) -> LevelData.CollectorDef:
	var index: int = collector_index_at(pos)
	if index < 0:
		return null
	return collectors[index]


## Wall cells.
func wall_positions() -> Array[Vector2i]:
	return level.walls


# ----------------------------------------------------------------------------
# Operators
# ----------------------------------------------------------------------------

## Operator on `pos`, or null.
func get_operator(pos: Vector2i) -> OperatorBase:
	return _operators.get(pos)


## True when an operator sits on `pos`.
func has_operator(pos: Vector2i) -> bool:
	return _operators.has(pos)


## All placed operators in row-major order (top row first, left to right).
## This is the order operators process arrivals within a cascade step.
func operators_row_major() -> Array[OperatorBase]:
	var list: Array[OperatorBase] = []
	for op: OperatorBase in _operators.values():
		list.append(op)
	list.sort_custom(_row_major_less)
	return list


static func _row_major_less(a: OperatorBase, b: OperatorBase) -> bool:
	if a.pos.y != b.pos.y:
		return a.pos.y < b.pos.y
	return a.pos.x < b.pos.x


## Number of operators currently placed (all types).
func operator_count() -> int:
	return _operators.size()


## Number of operators of `op_type` currently placed.
func placed_count(op_type: int) -> int:
	return _placed_count.get(op_type, 0)


## Total stock of `op_type` for the level.
func stock_total(op_type: int) -> int:
	return level.stock_of(op_type)


## Stock of `op_type` not yet placed. Can be negative when ignore_stock let
## more operators onto the board than the level provides.
func stock_remaining(op_type: int) -> int:
	return stock_total(op_type) - placed_count(op_type)


## True when an operator of `op_type` may be placed on `pos` right now: valid
## type, in-bounds EMPTY cell without an operator, and stock left (unless
## ignore_stock).
func can_place(op_type: int, pos: Vector2i) -> bool:
	if not GameTypes.is_valid_op_type(op_type):
		return false
	if not is_free(pos):
		return false
	return ignore_stock or stock_remaining(op_type) > 0


## Why can_place() would refuse, as a short sentence for tooltips, screen
## readers and verifier messages. "" when placement is allowed.
func placement_problem(op_type: int, pos: Vector2i) -> String:
	if not GameTypes.is_valid_op_type(op_type):
		return I18n.t("unknown operator type")
	if not in_bounds(pos):
		return I18n.t("outside the grid")
	if _operators.has(pos):
		return I18n.t("This cell is taken. Pick an empty cell, or move the operator first.")
	match cell_kind(pos):
		GameTypes.CellKind.WALL:
			return I18n.t("cell is a %s") % Names.BARRIER
		GameTypes.CellKind.SOURCE:
			return I18n.t("cell is an %s") % Names.EMITTER
		GameTypes.CellKind.COLLECTOR:
			return I18n.t("cell is an %s") % Names.OBSERVER
	if not ignore_stock and stock_remaining(op_type) <= 0:
		return I18n.t("no %s left in stock") % GameTypes.op_name(op_type)
	return ""


## Why can_place() would refuse, as a code (CODE_*): the rules of
## placement_problem() in the same order. CODE_NONE when placement is allowed.
func placement_code(op_type: int, pos: Vector2i) -> StringName:
	if not GameTypes.is_valid_op_type(op_type):
		return CODE_OTHER
	var code: StringName = _cell_code(pos)
	if code != CODE_NONE:
		return code
	if not ignore_stock and stock_remaining(op_type) <= 0:
		return CODE_NO_STOCK
	return CODE_NONE


## Why move() would refuse, as a code (CODE_*): CODE_NO_OPERATOR when `from`
## holds none, else what stops an operator from standing on `to` (stock is
## not counted). CODE_NONE when the move is allowed, also onto its own cell.
func move_code(from: Vector2i, to: Vector2i) -> StringName:
	if not _operators.has(from):
		return CODE_NO_OPERATOR
	if from == to:
		return CODE_NONE
	return _cell_code(to)


## Why no operator can be put on `pos`, whatever its type and the stock.
func _cell_code(pos: Vector2i) -> StringName:
	if not in_bounds(pos):
		return CODE_OUTSIDE
	if _operators.has(pos):
		return CODE_OCCUPIED
	if cell_kind(pos) != GameTypes.CellKind.EMPTY:
		return CODE_BLOCKED
	return CODE_NONE


## Places a new operator. Returns false (and changes nothing) when can_place()
## is false or `dir` is not one of the four unit directions.
func place(op_type: int, pos: Vector2i, dir: Vector2i) -> bool:
	if not can_place(op_type, pos):
		return false
	var op: OperatorBase = OperatorFactory.create(op_type, pos, dir)
	if op == null:
		return false
	_operators[pos] = op
	_placed_count[op_type] = placed_count(op_type) + 1
	return true


## Removes the operator on `pos` and returns it to stock. False when the cell
## has no operator.
func remove(pos: Vector2i) -> bool:
	var op: OperatorBase = get_operator(pos)
	if op == null:
		return false
	_operators.erase(pos)
	_placed_count[op.type] = placed_count(op.type) - 1
	return true


## Sets the facing direction of the operator on `pos`. False when there is no
## operator or `dir` is not one of the four unit directions. Setting the
## direction it already has succeeds.
func rotate(pos: Vector2i, dir: Vector2i) -> bool:
	var op: OperatorBase = get_operator(pos)
	if op == null or not GameTypes.is_valid_dir(dir):
		return false
	op.dir = dir
	return true


## Moves the operator on `from` to the free cell `to`, keeping its direction.
## Stock is unaffected. False when `from` has no operator or `to` is not a
## free EMPTY cell. Moving onto its own cell (from == to) succeeds.
func move(from: Vector2i, to: Vector2i) -> bool:
	var op: OperatorBase = get_operator(from)
	if op == null:
		return false
	if from == to:
		return true
	if not is_free(to):
		return false
	_operators.erase(from)
	op.pos = to
	_operators[to] = op
	return true


## Removes every operator. Returns how many were removed.
func clear_operators() -> int:
	var count: int = _operators.size()
	_operators.clear()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		_placed_count[op_type] = 0
	return count


## One-line-per-row text picture of the grid for traces and debugging.
## "." empty, "#" wall, "S" source, "C" collector, "+-*/" operators.
func to_ascii() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for y: int in size.y:
		var line: String = ""
		for x: int in size.x:
			var pos: Vector2i = Vector2i(x, y)
			var op: OperatorBase = get_operator(pos)
			if op != null:
				line += op.get_symbol()
				continue
			match cell_kind(pos):
				GameTypes.CellKind.WALL:
					line += "#"
				GameTypes.CellKind.SOURCE:
					line += "S"
				GameTypes.CellKind.COLLECTOR:
					line += "C"
				_:
					line += "."
		lines.append(line)
	return "\n".join(lines)
