extends SceneTree
## Makes the script lists of ScreenWarmer (src/main/screen_warmer.gd: SHARED,
## BOARD, TITLE, LATER) again from the sources: what is loaded while the
## first screen stands still, in which order, so that each step brings at
## most ScreenWarmer.STEP_LINES lines of code (a longer script comes alone).
##
## Run it when tests/unit/test_screen_warmer.gd fails: after a new script, a
## new preload, or a script that has grown past a step.
##
##   $GODOT --headless --path . --script res://screens/make_warm_lists.gd             # prints the lists
##   $GODOT --headless --path . --script res://screens/make_warm_lists.gd -- --write  # writes them into the script
##
## HOW. A script needs what it preloads (read from its source; comments do
## not count). Leaves come first. What is in memory before the first picture
## (AT_START and all it brings) is left out, and so is a script that the next
## one of the list brings along without going over the limit. The unit test
## reads the sources with code of its own, so it checks this tool too.
## Exit code: 0, or 1 when a list was not found in the script.

const ScreenWarmer := preload("res://src/main/screen_warmer.gd")

const TARGET: String = "res://src/main/screen_warmer.gd"
## In memory before the first picture: Main, the autoloads, the splash.
const AT_START: Array[String] = [
	"res://src/main/main.gd", "res://src/autoload/settings_manager.gd", "res://src/autoload/game_events.gd",
	"res://src/autoload/audio_init.gd", "res://src/levels/save_manager.gd", "res://src/levels/level_manager.gd",
	"res://src/systems/audio_manager.gd", "res://src/menus/creator_splash.gd",
]
const BOARD_SCRIPT: String = "res://src/main/game_board.gd"
const TITLE_SCRIPT: String = "res://src/menus/title_screen.gd"
const OTHER_SCRIPTS: Array[String] = [
	"res://src/menus/level_complete.gd", "res://src/menus/level_select.gd", "res://src/ui/accessibility_settings.gd",
]

var _lines: Dictionary[String, int] = {}
var _needs: Dictionary[String, PackedStringArray] = {}


func _init() -> void:
	var lists: Dictionary[String, Array] = make()
	for list_name: String in lists:
		var known: Dictionary[String, bool] = _known_before(list_name, lists)
		print("%s (%d)" % [list_name, lists[list_name].size()])
		for path: String in lists[list_name]:
			print("  %5d  %s" % [_bring(path, known), path])
	if not OS.get_cmdline_user_args().has("--write"):
		quit(0)
		return
	var source: String = FileAccess.get_file_as_string(TARGET)
	for list_name: String in lists:
		var head: String = "const %s: Array[String] = [\n" % list_name
		var from: int = source.find(head)
		var to: int = source.find("\n]\n", from)
		if from < 0 or to < 0:
			print("make_warm_lists: no list %s in %s" % [list_name, TARGET])
			quit(1)
			return
		var rows: PackedStringArray = PackedStringArray()
		for path: String in lists[list_name]:
			rows.append("\t\"%s\"," % path)
		source = source.substr(0, from + head.length()) + "\n".join(rows) + source.substr(to)
	var file: FileAccess = FileAccess.open(TARGET, FileAccess.WRITE)
	file.store_string(source)
	file.close()
	print("make_warm_lists: written into %s" % TARGET)
	quit(0)


## The four lists by their names in ScreenWarmer, in the order they are
## loaded when the board comes first.
func make() -> Dictionary[String, Array]:
	var known: Dictionary[String, bool] = _at_start()
	var board: Dictionary[String, bool] = _all_new([BOARD_SCRIPT], known)
	var title: Dictionary[String, bool] = _all_new([TITLE_SCRIPT], known)
	var shared: Dictionary[String, bool] = {}
	for path: String in board:
		if title.has(path):
			shared[path] = true
	var lists: Dictionary[String, Array] = {}
	lists["SHARED"] = _steps([BOARD_SCRIPT], known, shared)
	lists["BOARD"] = _steps([BOARD_SCRIPT], known, board)
	lists["TITLE"] = _steps([TITLE_SCRIPT], known, title)
	lists["LATER"] = _steps(OTHER_SCRIPTS, known, _all_new(OTHER_SCRIPTS, known))
	return lists


## The steps that bring `wanted` (what `roots` need), leaves first; what they
## bring is added to `known`.
func _steps(roots: Array[String], known: Dictionary[String, bool], wanted: Dictionary[String, bool]) -> Array[String]:
	var order: Array[String] = []
	var seen: Dictionary[String, bool] = known.duplicate()
	for root_path: String in roots:
		_leaves_first(root_path, seen, wanted, order)
	var steps: Array[String] = []
	for i: int in order.size():
		if i + 1 < order.size():
			var with_next: Dictionary[String, bool] = known.duplicate()
			if _bring(order[i + 1], with_next) <= ScreenWarmer.STEP_LINES and with_next.has(order[i]):
				continue
		if _bring(order[i], known) > 0:
			steps.append(order[i])
	return steps


func _leaves_first(path: String, seen: Dictionary[String, bool], wanted: Dictionary[String, bool], order: Array[String]) -> void:
	if seen.has(path):
		return
	seen[path] = true
	_read(path)
	for next: String in _needs[path]:
		_leaves_first(next, seen, wanted, order)
	if wanted.has(path):
		order.append(path)


## What `roots` and all they need bring beyond `known`.
func _all_new(roots: Array[String], known: Dictionary[String, bool]) -> Dictionary[String, bool]:
	var after: Dictionary[String, bool] = known.duplicate()
	for path: String in roots:
		_bring(path, after)
	for path: String in known:
		after.erase(path)
	return after


func _at_start() -> Dictionary[String, bool]:
	var known: Dictionary[String, bool] = {}
	for path: String in AT_START:
		_bring(path, known)
	return known


## What is in memory when the list `list_name` starts (for the printed sizes).
func _known_before(list_name: String, lists: Dictionary[String, Array]) -> Dictionary[String, bool]:
	var known: Dictionary[String, bool] = _at_start()
	for other: String in lists:
		if other == list_name:
			break
		for path: String in lists[other]:
			_bring(path, known)
	return known


## Adds `path` and all it needs to `known`; returns the lines that were new.
func _bring(path: String, known: Dictionary[String, bool]) -> int:
	if known.has(path):
		return 0
	known[path] = true
	_read(path)
	var sum: int = _lines[path]
	for next: String in _needs[path]:
		sum += _bring(next, known)
	return sum


## Reads a script once: its lines of code and what it preloads.
func _read(path: String) -> void:
	if _lines.has(path):
		return
	var count: int = 0
	var found: PackedStringArray = PackedStringArray()
	var pattern: RegEx = RegEx.create_from_string("preload\\(\"(res://src/[^\"]+\\.gd)\"\\)")
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		var bare: String = line.strip_edges()
		if bare.is_empty() or bare.begins_with("#"):
			continue
		count += 1
		for hit: RegExMatch in pattern.search_all(bare):
			found.append(hit.get_string(1))
	_lines[path] = count
	_needs[path] = found
