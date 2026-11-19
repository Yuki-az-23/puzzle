extends RefCounted
## Command-line level selection shared by the headless level tools
## (tests/hint_player.gd, tests/level_slack.gd). Same words as
## tests/verify_levels.gd.
##
##     const LevelArgs := preload("res://tests/level_args.gd")
##     var parsed: Dictionary = LevelArgs.parse(OS.get_cmdline_user_args(), ["--verbose"], ["--samples"])
##     if not parsed["errors"].is_empty(): ...
##     for entry: Dictionary in LevelArgs.entries(parsed): ...   # {label, path, number}
##
## Level arguments:
##   world_N       the five levels of world N (1-5)
##   N, level_NN   level N (1-25)
##   --file PATH   a level file anywhere (res://, user:// or absolute)
## With none of them, all 25 levels are selected.
## `flags` are options without a value ("--verbose"), `valued` options take
## the next argument ("--samples 4000").
##
## parse() returns {numbers: Array[int] (sorted), files: PackedStringArray,
## flags: Dictionary[String, bool], values: Dictionary[String, String],
## errors: PackedStringArray, all: bool (no level argument was given)}.

const GameTypes := preload("res://src/systems/game_types.gd")

const DATA_DIR: String = "res://src/levels/data"


static func parse(args: PackedStringArray, flags: Array[String] = [], valued: Array[String] = []) -> Dictionary:
	var numbers: Array[int] = []
	var files: PackedStringArray = PackedStringArray()
	var found_flags: Dictionary[String, bool] = {}
	var values: Dictionary[String, String] = {}
	var errors: PackedStringArray = PackedStringArray()
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if flags.has(arg):
			found_flags[arg] = true
		elif valued.has(arg) or arg == "--file":
			i += 1
			if i >= args.size():
				errors.append("%s needs a value" % arg)
			elif arg == "--file":
				if not files.has(args[i]):
					files.append(args[i])
			else:
				values[arg] = args[i]
		elif arg.begins_with("world_"):
			var world_text: String = arg.trim_prefix("world_")
			var world: int = world_text.to_int() if world_text.is_valid_int() else 0
			if world < 1 or world > GameTypes.WORLD_COUNT:
				errors.append("unknown world '%s' (use world_1 ... world_%d)" % [arg, GameTypes.WORLD_COUNT])
			else:
				var first: int = (world - 1) * GameTypes.LEVELS_PER_WORLD + 1
				for n: int in range(first, first + GameTypes.LEVELS_PER_WORLD):
					if not numbers.has(n):
						numbers.append(n)
		else:
			var number: int = level_number_from(arg)
			if number == 0:
				errors.append("unknown argument '%s'" % arg)
			elif not numbers.has(number):
				numbers.append(number)
		i += 1
	var all: bool = numbers.is_empty() and files.is_empty()
	if all:
		for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
			numbers.append(n)
	numbers.sort()
	return {"numbers": numbers, "files": files, "flags": found_flags, "values": values, "errors": errors, "all": all}


## The selected levels in order: {label: String ("L07" or the file path),
## path: String, number: int (0 for --file)}.
static func entries(parsed: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var numbers: Array[int] = parsed["numbers"]
	for n: int in numbers:
		out.append({"label": "L%02d" % n, "path": level_path(n), "number": n})
	var files: PackedStringArray = parsed["files"]
	for path: String in files:
		out.append({"label": path, "path": path, "number": 0})
	return out


## "7", "07", "level_07" -> 7. Returns 0 when it is not a level number 1-25.
static func level_number_from(text: String) -> int:
	var digits: String = text.trim_prefix("level_")
	if not digits.is_valid_int():
		return 0
	var number: int = digits.to_int()
	if number < 1 or number > GameTypes.LEVEL_COUNT:
		return 0
	return number


## Same layout as LevelManager.get_level_path().
static func level_path(n: int) -> String:
	return "%s/world_%d/level_%02d.json" % [DATA_DIR, GameTypes.world_of(n), n]


## The integer value of option `name` (`fallback` when it is absent). A value
## that is not a whole number at least `minimum` adds an error.
static func int_value(parsed: Dictionary, name: String, fallback: int, minimum: int = 0) -> int:
	var values: Dictionary[String, String] = parsed["values"]
	if not values.has(name):
		return fallback
	var text: String = values[name]
	if not text.is_valid_int() or text.to_int() < minimum:
		var errors: PackedStringArray = parsed["errors"]
		errors.append("%s needs a whole number of at least %d (got '%s')" % [name, minimum, text])
		parsed["errors"] = errors
		return fallback
	return text.to_int()
