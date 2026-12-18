extends Node
## Finds and loads level files (autoload "LevelManager").
##
## 64 levels in 5 worlds of uneven size (GameTypes.WORLD_SIZES, spec 15.40,
## first world design Part A). Level n lives at
## res://src/levels/data/world_W/level_NN.json with W = world_of(n) and NN
## the zero-padded level number, e.g. level 35 -> world_2/level_35.json.
## A level whose file does not exist yet is "coming soon" (has_level() is
## false).
## The file format is documented at the top of res://src/levels/level_data.gd.
##
## Note for export presets: level files are plain JSON, so the preset's
## "include non-resource files" filter must contain "*.json".
##
## It also holds the one live RewindStamina (`rewind_stamina`, spec 15.19):
## the stamina that pays for the board's rewind belongs to the running game,
## not to a level, so it lives on this autoload, which outlives every board.
## It also remembers, per level, the furthest wave reached in this launch (so
## a wave gives stamina back only once, whatever is restarted or revisited).
## Nothing saves it: a new launch starts with full stamina and no marks.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")

const LEVEL_COUNT: int = GameTypes.LEVEL_COUNT
const DATA_DIR: String = "res://src/levels/data"
const WORLD_NAMES: Array[String] = Names.WORLDS

## The rewind stamina of this run of the game (0-3, never saved; spec 15.19).
## The game board reads, spends and refills it; the debug console sets it.
var rewind_stamina: RewindStamina = RewindStamina.new()

## Level number -> {number, name, world, id}; filled on demand by get_level_meta().
var _meta_cache: Dictionary = {}


## Number of levels in the game (64), whether or not their files exist yet.
func get_level_count() -> int:
	return LEVEL_COUNT


## Number of worlds (5).
func get_world_count() -> int:
	return WORLD_NAMES.size()


## World (1-5) of level `n` (1-64).
func world_of(n: int) -> int:
	return GameTypes.world_of(n)


## Name of world `w` (1-5): "Hum", "Surge", "Feedback", "Undertow",
## "Stillness" (Names.WORLDS, spec 15.27); "" for other numbers.
## In the active language (spec 15.22): each heading is one translated mood word.
func world_name(w: int) -> String:
	if w < 1 or w > WORLD_NAMES.size():
		return ""
	return I18n.t(Names.WORLDS[w - 1])


## Level numbers that belong to world `w`, in order (e.g. world 2 -> 32..44).
func levels_in_world(w: int) -> Array[int]:
	return GameTypes.levels_of_world(w)


## File path of level `n`: "res://src/levels/data/world_W/level_NN.json".
func get_level_path(n: int) -> String:
	return "%s/world_%d/level_%02d.json" % [DATA_DIR, world_of(n), n]


## True when `n` is 1-64 and its file exists.
func has_level(n: int) -> bool:
	if n < 1 or n > LEVEL_COUNT:
		return false
	return FileAccess.file_exists(get_level_path(n))


## Loads and validates level `n`. Returns null when the file is missing or the
## level fails validation (the errors are printed with push_error). Reads the
## file every time, so edits show up without restarting.
func load_level(n: int) -> LevelData:
	if not has_level(n):
		return null
	var path: String = get_level_path(n)
	var level: LevelData = LevelData.load_from_file(path)
	if not level.is_valid():
		push_error("LevelManager: %s is invalid:\n  %s" % [path, "\n  ".join(level.errors)])
		return null
	if level.number != n:
		push_warning("LevelManager: %s says it is level %d" % [path, level.number])
	_meta_cache[n] = _meta_from_level(n, level)
	return level


## Light description of level `n` for menus: {number: int, name: String,
## world: int, id: String, by_pieces: bool (stars count pieces)}. Works for levels whose file is missing or invalid
## (name falls back to "Level n"). Cached after the first call.
func get_level_meta(n: int) -> Dictionary:
	if _meta_cache.has(n):
		var cached: Dictionary = _meta_cache[n]
		return cached.duplicate()
	var meta: Dictionary = {
		"number": n,
		"name": "Level %d" % n,
		"world": world_of(n),
		"id": "level_%02d" % n,
		"by_pieces": false,
	}
	if has_level(n):
		# JSON.new().parse() instead of JSON.parse_string(): a broken file must
		# not log an engine error just because a menu asked for its name.
		var json: JSON = JSON.new()
		var parsed: Variant = null
		if json.parse(FileAccess.get_file_as_string(get_level_path(n))) == OK:
			parsed = json.data
		if typeof(parsed) == TYPE_DICTIONARY:
			var data: Dictionary = parsed
			if typeof(data.get("name")) == TYPE_STRING and not String(data["name"]).strip_edges().is_empty():
				meta["name"] = data["name"]
			if typeof(data.get("id")) == TYPE_STRING:
				meta["id"] = data["id"]
			meta["by_pieces"] = str(data.get("stars_by", "score")) == "pieces"
		_meta_cache[n] = meta
	return meta.duplicate()


## Next level number after `n`, or 0 when `n` is the last level.
func next_level(n: int) -> int:
	if n < 1 or n >= LEVEL_COUNT:
		return 0
	return n + 1


## Forgets cached level names (call after editing level files at runtime).
func clear_cache() -> void:
	_meta_cache.clear()


func _meta_from_level(n: int, level: LevelData) -> Dictionary:
	return {"number": n, "name": level.name, "world": world_of(n), "id": level.id, "by_pieces": level.stars_by_pieces}
