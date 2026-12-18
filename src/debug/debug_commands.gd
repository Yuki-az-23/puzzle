extends RefCounted
## Debug console commands (spec 10.2): parsing and execution, no UI.
##
##     const DebugCommands := preload("res://src/debug/debug_commands.gd")
##     var ctx: DebugCommands.Context = DebugCommands.make_context(session, board, save)
##     print(DebugCommands.run("spawn red 5 at 3,4", ctx))
##
## Everything is a static function. A command line goes through parse() (text
## -> a Dictionary describing the command, or an error with a usage line) and
## then through run() (the Dictionary is carried out against the references in
## a Context and a result text comes back). Nothing here throws or logs an
## engine error for bad input: the answer is always a text for the console.
##
## COMMANDS (the first ten are spec 10.2, word for word)
##   spawn <type> <density> at <x>,<y> [dir]   queue a particle for the next pulse
##   place <operator> at <x>,<y> [dir]         force-place an operator (ignores stock)
##   set chaos <n>                             set chaos to n percent (0-100)
##   skip [n]                                  resolve n turns without the replay
##   god                                       toggle god mode (also: god on|off)
##   level <n>                                 jump to level n (1-64)
##   speed <x>                                 cascade playback speed (0.25 ... 4)
##   trace on|off                              particle path tracing
##   entropy                                   print the entropy values
##   combos                                    list the combos of this turn / level
##   ranges [on|off]                           operator range circles (spec 10.3)
##   track <id> | track [at] <x>,<y> | off     particle tracker (spec 10.1)
##   stamina [n]                               show or set the rewind stamina (0-3)
##   telemetry fill                            time writing a full play data queue
##   help [command]   clear   unlock [off]   stars [<level> <0-3> | reset]
##   win [stars]   restart   status   grid   cell <x>,<y>
##
## A line may start with the "]" prompt and end with a "-- comment", exactly
## as the examples in the spec are written. Cells are "x,y" (column from the
## left, row from the top, both from 0); "at" is optional.
##
## THE BOARD is optional and is only ever called through has_method(), so the
## commands work without it (unit tests) and with a board that lacks a method.
## Methods used when present: is_replaying(), skip_replay(), start_pulse(),
## refresh_from_session(), set_cascade_speed(mult), set_show_paths(on),
## restart_level(), load_level(n), get_cell_info(pos), get_stamina().
##
## STAMINA (spec 15.19). "stamina" prints and "stamina 2" sets the rewind
## stamina of this run: the RewindStamina of the Context's `levels`
## (LevelManager.rewind_stamina), or of the board (get_stamina()) when there
## is no LevelManager. The HUD follows the change by itself.
##
## TELEMETRY (spec 15.28, 4.2). "telemetry fill" measures what queuing an
## attempt costs PlayTelemetry at its worst: the Context's `telemetry` (the
## node "PlayTelemetry", group "telemetry") is asked for time_queue_writes()
## with QUEUE_FILL attempts of worst_case_attempt() (their events take the
## whole 40,000-byte budget): each attempt's events file is written once and
## the queue file (which holds no events) QUEUE_WRITES times. It prints both
## longest writes in ms and their sum, the cost of queuing one attempt (the
## release needs under 16 ms on a phone). It sends nothing, removes the files
## it made, puts the queue back as it was, and off the web writes nothing.
##
## RANGES AND TRACKER. "ranges on" and "track ..." only set state in the
## Context (show_ranges, track); the overlay draws it on the board. What is
## drawn comes from pure functions here, so it is unit-tested without a board:
##   operator_range(grid, op)        cells one operator affects
##   operator_ranges(session)        the same for every operator on the grid
##   particle_track(result, id)      one particle's whole path through a turn
##   pick_particle_at(result, pos, live_ids, current)   which id a click means
## The tracker reads only the session's last TurnResult (the turn on screen or
## just replayed); a track belongs to that result and the overlay stops
## drawing it once a newer turn has been resolved.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const GridManager := preload("res://src/grid/grid_manager.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const ActionLog := preload("res://src/systems/action_log.gd")

## Answer of every session command when no level is being played (menus).
const NO_LEVEL: String = "no level running"
const LEVEL_OVER: String = "the level is over (use 'restart' or 'level <n>')"

## The speeds of the overlay's speed buttons (spec 10.1).
const SPEED_PRESETS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]
const SPEED_MIN: float = 0.05
const SPEED_MAX: float = 64.0
## Most turns one "skip" resolves.
const MAX_SKIP: int = 99
## Longest command line that is looked at.
const MAX_LINE_LENGTH: int = 400
## Most particles listed by trace_text().
const TRACE_LIMIT: int = 24
## Most lineage steps particle_track() follows (guards against bad logs).
const TRACK_CHAIN_LIMIT: int = 64
## "telemetry fill": attempts in the queue and writes timed.
const QUEUE_FILL: int = 50
const QUEUE_WRITES: int = 10
## The most a queue write may take on a phone (spec 15.28, 4.2): one frame.
const QUEUE_WRITE_BUDGET_MS: float = 16.0

## name, usage and one-line description of every command, in help order.
const COMMANDS: Array[Dictionary] = [
	{
		"name": "spawn", "usage": "spawn <type> <density> at <x>,<y> [dir]",
		"help": "queue one extra particle for the next pulse. type: red|blue|green|yellow, density 1-9, dir: up|right|down|left (default: the source's direction on a source cell, otherwise right)",
	},
	{
		"name": "place", "usage": "place <operator> at <x>,<y> [dir]",
		"help": "force-place an operator, ignoring stock; replaces an operator already there. operator: adder|subtractor|multiplier|divider or + - * /, dir default right",
	},
	{
		"name": "set", "usage": "set chaos <0-100>",
		"help": "set chaos directly (also: set order <0-100>)",
	},
	{
		"name": "skip", "usage": "skip [n]",
		"help": "resolve the next n turns (default 1) at once, without watching the cascade",
	},
	{
		"name": "god", "usage": "god [on|off]",
		"help": "toggle god mode: no win/loss checks, the waves repeat after the last turn",
	},
	{
		"name": "level", "usage": "level <1-64>",
		"help": "jump to a level, locked or not",
	},
	{
		"name": "speed", "usage": "speed <x>",
		"help": "cascade playback speed, e.g. 0.25, 0.5, 1, 2, 4 (allowed: 0.05-64)",
	},
	{
		"name": "stamina", "usage": "stamina [0-3]",
		"help": "the rewind stamina of this run: without an argument it is printed, with a number it is set (it is never saved)",
	},
	{
		"name": "telemetry", "usage": "telemetry fill",
		"help": "time writing the play data queue at its worst: 50 attempts whose events take the whole 40,000-byte budget, written 10 times; prints the longest write in ms (it must stay under 16 ms on a phone). Sends nothing and puts the queue back; only on the web version",
	},
	{
		"name": "trace", "usage": "trace on|off",
		"help": "particle path tracing: path lines on the board and a path list after every skipped turn. Without an argument: the paths of the last turn",
	},
	{
		"name": "ranges", "usage": "ranges [on|off]",
		"help": "operator range circles: 'on' draws, for every operator, its cell and the cells its output passes until a wall, the grid edge, a collector or the next operator. Without an argument: the ranges as text",
	},
	{
		"name": "track", "usage": "track <id> | track [at] <x>,<y> | track off",
		"help": "particle tracker: follow one particle of the last turn (by id, or the particle on / through a cell; the same cell again picks the next one) through every operator, merge and split, and draw its path on the board. Without an argument: the tracked path again",
	},
	{
		"name": "entropy", "usage": "entropy",
		"help": "print chaos, order, the equilibrium zone and the thresholds",
	},
	{
		"name": "combos", "usage": "combos",
		"help": "list the combos triggered this turn and this level",
	},
	{
		"name": "status", "usage": "status",
		"help": "level, turn, phase, score, operator stock and collector progress",
	},
	{
		"name": "grid", "usage": "grid",
		"help": "print the grid as text",
	},
	{
		"name": "cell", "usage": "cell <x>,<y>",
		"help": "everything known about one cell (the grid inspector as text)",
	},
	{
		"name": "restart", "usage": "restart",
		"help": "start the current level again",
	},
	{
		"name": "win", "usage": "win [1-3]",
		"help": "force-complete the level as a win with that many stars (default 3), record it and open the result screen",
	},
	{
		"name": "unlock", "usage": "unlock [off]",
		"help": "unlock every level for this run (not saved)",
	},
	{
		"name": "stars", "usage": "stars [<level> <0-3> | reset]",
		"help": "show saved stars; give a level stars (they never go down); 'stars reset' forgets all progress",
	},
	{
		"name": "clear", "usage": "clear",
		"help": "clear the console",
	},
	{
		"name": "help", "usage": "help [command]",
		"help": "this list, or the details of one command",
	},
]

## Other spellings of a command name.
const ALIASES: Dictionary = {
	"?": "help",
	"cls": "clear",
	"lvl": "level",
	"godmode": "god",
	"reset": "restart",
	"inspect": "cell",
	"range": "ranges",
	"tracker": "track",
}

const DIR_ALIASES: Dictionary = {
	"up": Vector2i(0, -1), "u": Vector2i(0, -1), "^": Vector2i(0, -1), "north": Vector2i(0, -1),
	"right": Vector2i(1, 0), "r": Vector2i(1, 0), ">": Vector2i(1, 0), "east": Vector2i(1, 0),
	"down": Vector2i(0, 1), "d": Vector2i(0, 1), "v": Vector2i(0, 1), "south": Vector2i(0, 1),
	"left": Vector2i(-1, 0), "l": Vector2i(-1, 0), "<": Vector2i(-1, 0), "west": Vector2i(-1, 0),
}


## What the commands act on, plus the debug state that outlives one command.
class Context:
	extends RefCounted
	## The session being played (GameEvents.current_session), or null.
	var session: GameSession = null
	## The game board (GameEvents.current_board), or null.
	var board: Node = null
	## The play data sender (Main's "PlayTelemetry"), or null.
	var telemetry: Node = null
	## SaveManager (or a stand-in with the same methods), or null.
	var save: Node = null
	## LevelManager, or null. Used to refuse levels whose file is missing.
	var levels: Node = null
	## GameEvents, or null. Used for navigate (level, win, restart).
	var events: Node = null
	## Cascade speed last asked for with "speed" (re-applied to new boards).
	var speed: float = 1.0
	## "trace on": skip prints particle paths.
	var trace: bool = false
	## Board view toggles (spec 10.3), re-applied to new boards.
	var show_paths: bool = true
	var show_heatmap: bool = false
	var wireframe: bool = false
	## "ranges on": operator range circles on the board (spec 10.3).
	var show_ranges: bool = false
	## The particle tracker's current track: a particle_track() Dictionary
	## (ok = true), or {} when nothing is tracked.
	var track: Dictionary = {}
	## The TurnResult `track` was made from (the overlay stops drawing the
	## track once the session has a newer result).
	var track_result: TurnResult = null
	## Panel "click to track": a click on a board cell runs "track at x,y".
	var track_click: bool = false
	## Set by "clear": the console should empty its scrollback.
	var clear_requested: bool = false


# ----------------------------------------------------------------------------
# Entry points
# ----------------------------------------------------------------------------

## A Context for the given references (any of them may be null).
static func make_context(session: GameSession, board: Node = null, save: Node = null, levels: Node = null, events: Node = null) -> Context:
	var ctx: Context = Context.new()
	ctx.session = session
	ctx.board = board
	ctx.save = save
	ctx.levels = levels
	ctx.events = events
	return ctx


## Runs one command line against the given references and returns the text
## for the console. One-shot form of run(): "speed" and "trace" are applied
## to the board but not remembered.
static func execute(line: String, session: GameSession, board: Node = null, save: Node = null, levels: Node = null, events: Node = null) -> String:
	return run(line, make_context(session, board, save, levels, events))


## Runs one command line and returns the text for the console ("" for an
## empty line and for "clear"). Never fails: bad input gives a usage text.
static func run(line: String, ctx: Context) -> String:
	var context: Context = ctx if ctx != null else Context.new()
	context.clear_requested = false
	var command: Dictionary = parse(line)
	var ok: bool = command.get("ok", false)
	if not ok:
		var error: String = command.get("error", "bad command")
		return error
	var command_name: String = command.get("cmd", "")
	match command_name:
		"":
			return ""
		"spawn":
			return _do_spawn(command, context)
		"place":
			return _do_place(command, context)
		"set":
			return _do_set(command, context)
		"skip":
			return _do_skip(command, context)
		"god":
			return _do_god(command, context)
		"level":
			return _do_level(command, context)
		"speed":
			return _do_speed(command, context)
		"stamina":
			return _do_stamina(command, context)
		"telemetry":
			return _do_telemetry(context)
		"trace":
			return _do_trace(command, context)
		"ranges":
			return _do_ranges(command, context)
		"track":
			return _do_track(command, context)
		"entropy":
			return entropy_text(context.session)
		"combos":
			return combos_text(context.session)
		"status":
			return status_text(context.session)
		"grid":
			return grid_text(context.session)
		"cell":
			var pos: Vector2i = command["pos"]
			return describe_cell(context.session, _board(context), pos)
		"restart":
			return _do_restart(context)
		"win":
			return _do_win(command, context)
		"unlock":
			return _do_unlock(command, context)
		"stars":
			return _do_stars(command, context)
		"clear":
			context.clear_requested = true
			return ""
		"help":
			var topic: String = command.get("topic", "")
			return help_text(topic)
	return "unknown command '%s' - type 'help' for the list" % command_name


# ----------------------------------------------------------------------------
# Parsing
# ----------------------------------------------------------------------------

## Splits a command line into lower-case words. Commas and brackets separate
## words ("3,4" and "(3, 4)" both give "3" "4"), a leading "]" prompt is
## dropped and everything from a "--" comment on is ignored.
static func tokenize(line: String) -> PackedStringArray:
	var text: String = line.substr(0, MAX_LINE_LENGTH).to_lower()
	for separator: String in [",", "(", ")", "[", "]", ";", "\t", "\n", "\r"]:
		text = text.replace(separator, " ")
	var tokens: PackedStringArray = PackedStringArray()
	for token: String in text.split(" ", false):
		if token.begins_with("--"):
			break
		tokens.append(token)
	return tokens


## Turns a command line into a Dictionary:
##   {ok: true, cmd: String, ...arguments}   a well-formed command
##   {ok: true, cmd: ""}                      an empty line
##   {ok: false, cmd: String, error: String}  bad input; `error` says what is
##                                            wrong and ends with a usage line
## Arguments per command:
##   spawn    type: int (ParticleType), density: int, pos: Vector2i,
##            dir: Vector2i (ZERO = default)
##   place    op: int (OpType), pos: Vector2i, dir: Vector2i (ZERO = default)
##   set      what: "chaos", value: float (already converted from "order")
##   skip     count: int
##   god      mode: "toggle" | "on" | "off"
##   level    number: int
##   speed    value: float
##   stamina  mode: "show" | "set", value: int (0-3)
##   telemetry mode: "fill"
##   trace    mode: "on" | "off" | "show"
##   ranges   mode: "on" | "off" | "show"
##   track    mode: "id" (id: int) | "cell" (pos: Vector2i) | "off" | "show"
##   cell     pos: Vector2i
##   win      stars: int
##   unlock   on: bool
##   stars    mode: "list" | "set" | "reset", level: int, stars: int
##   help     topic: String
## Only the shape is checked here (types and fixed ranges); whether a cell is
## inside the current grid is decided when the command runs.
static func parse(line: String) -> Dictionary:
	if line.length() > MAX_LINE_LENGTH:
		return _fail("", "that line is too long (%d characters at most)" % MAX_LINE_LENGTH)
	var tokens: PackedStringArray = tokenize(line)
	if tokens.is_empty():
		return {"ok": true, "cmd": ""}
	var command_name: String = tokens[0]
	if ALIASES.has(command_name):
		command_name = ALIASES[command_name]
	var args: PackedStringArray = tokens.slice(1)
	match command_name:
		"spawn":
			return _parse_spawn(args)
		"place":
			return _parse_place(args)
		"set":
			return _parse_set(args)
		"skip":
			return _parse_skip(args)
		"god":
			return _parse_god(args)
		"level":
			return _parse_level(args)
		"speed":
			return _parse_speed(args)
		"stamina":
			return _parse_stamina(args)
		"telemetry":
			if args.size() != 1 or args[0] != "fill":
				return _fail("telemetry", "telemetry takes 'fill'")
			return {"ok": true, "cmd": "telemetry", "mode": "fill"}
		"trace":
			return _parse_trace(args)
		"ranges":
			return _parse_ranges(args)
		"track":
			return _parse_track(args)
		"cell":
			return _parse_cell_command(args)
		"win":
			return _parse_win(args)
		"unlock":
			return _parse_unlock(args)
		"stars":
			return _parse_stars(args)
		"help":
			return _parse_help(args)
		"entropy", "combos", "status", "grid", "restart", "clear":
			if not args.is_empty():
				return _fail(command_name, "%s takes no arguments" % command_name)
			return {"ok": true, "cmd": command_name}
	var message: String = "unknown command '%s'" % command_name
	var guess: String = _closest_command(command_name)
	if not guess.is_empty():
		message += " - did you mean '%s'?" % guess
	return {"ok": false, "cmd": "", "error": "%s\ntype 'help' for the list of commands" % message}


## The usage line of a command ("" for an unknown name).
static func usage(command_name: String) -> String:
	for entry: Dictionary in COMMANDS:
		var entry_name: String = entry["name"]
		if entry_name == command_name:
			var text: String = entry["usage"]
			return text
	return ""


## Names of all commands, in help order.
static func command_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in COMMANDS:
		var entry_name: String = entry["name"]
		names.append(entry_name)
	return names


## The help text: every command with its usage, or the details of one.
static func help_text(topic: String = "") -> String:
	var wanted: String = topic.strip_edges().to_lower()
	if ALIASES.has(wanted):
		wanted = ALIASES[wanted]
	if not wanted.is_empty():
		for entry: Dictionary in COMMANDS:
			var entry_name: String = entry["name"]
			if entry_name == wanted:
				return "%s\n  %s" % [entry["usage"], entry["help"]]
		return "help: no command called '%s'\n%s" % [wanted, help_text()]
	var lines: PackedStringArray = PackedStringArray()
	lines.append("commands (cells are x,y from 0; 'help <command>' for details):")
	for entry: Dictionary in COMMANDS:
		var entry_usage: String = entry["usage"]
		lines.append("  %s" % entry_usage)
	return "\n".join(lines)


static func _fail(command_name: String, problem: String) -> Dictionary:
	var text: String = problem
	var usage_line: String = usage(command_name)
	if not usage_line.is_empty():
		text = "%s\nusage: %s" % [problem, usage_line]
	return {"ok": false, "cmd": command_name, "error": text}


## The command a mistyped word most likely meant ("spwan" -> "spawn"), or "".
static func _closest_command(word: String) -> String:
	if word.length() < 3 or word.length() > 16:
		return ""
	var best: String = ""
	var best_distance: int = 3
	for candidate: String in command_names():
		var distance: int = _edit_distance(word, candidate)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


## Levenshtein distance between two short words.
static func _edit_distance(a: String, b: String) -> int:
	var previous: PackedInt32Array = PackedInt32Array()
	for j: int in b.length() + 1:
		previous.append(j)
	for i: int in range(1, a.length() + 1):
		var current: PackedInt32Array = PackedInt32Array()
		current.append(i)
		for j: int in range(1, b.length() + 1):
			var cost: int = 0 if a[i - 1] == b[j - 1] else 1
			current.append(mini(mini(previous[j] + 1, current[j - 1] + 1), previous[j - 1] + cost))
		previous = current
	return previous[b.length()]


## Direction word -> unit vector; Vector2i.ZERO when it is not a direction.
static func parse_dir(token: String) -> Vector2i:
	var key: String = token.strip_edges().to_lower()
	if DIR_ALIASES.has(key):
		var dir: Vector2i = DIR_ALIASES[key]
		return dir
	return Vector2i.ZERO


## Whole number, or null.
static func _to_int(token: String) -> Variant:
	# Longer numbers are never meaningful here, and to_int() logs an engine
	# error for one that does not fit in 64 bits.
	if token.length() > 9 or not token.is_valid_int():
		return null
	return token.to_int()


## Finite number, or null. An optional `suffix` ("x", "%") is ignored.
static func _to_float(token: String, suffix: String = "") -> Variant:
	var text: String = token
	if not suffix.is_empty() and text.length() > 1 and text.ends_with(suffix):
		text = text.substr(0, text.length() - suffix.length())
	# Plain decimals only: no exponents (to_float() warns about huge ones), no
	# "nan" / "inf", nothing absurdly long.
	if text.length() > 12 or not text.is_valid_float():
		return null
	for i: int in text.length():
		if not "0123456789.+-".contains(text[i]):
			return null
	var value: float = text.to_float()
	if not is_finite(value):
		return null
	return value


## Reads "[at] <x> <y>" starting at args[index]. Returns
## {ok: true, pos: Vector2i, next: int} or {ok: false}.
static func _take_cell(args: PackedStringArray, index: int) -> Dictionary:
	var at: int = index
	if at < args.size() and args[at] == "at":
		at += 1
	if at + 1 >= args.size():
		return {"ok": false}
	var x: Variant = _to_int(args[at])
	var y: Variant = _to_int(args[at + 1])
	if x == null or y == null:
		return {"ok": false}
	var column: int = x
	var row: int = y
	return {"ok": true, "pos": Vector2i(column, row), "next": at + 2}


## Reads the optional direction and checks that nothing follows it. Returns
## {ok: true, dir: Vector2i} or {ok: false, error: String}.
static func _take_dir(args: PackedStringArray, index: int) -> Dictionary:
	var dir: Vector2i = Vector2i.ZERO
	var at: int = index
	if at < args.size():
		dir = parse_dir(args[at])
		if dir == Vector2i.ZERO:
			return {"ok": false, "error": "'%s' is not a direction (up, right, down, left)" % args[at]}
		at += 1
	if at < args.size():
		return {"ok": false, "error": "unexpected '%s'" % args[at]}
	return {"ok": true, "dir": dir}


static func _parse_spawn(args: PackedStringArray) -> Dictionary:
	if args.size() < 2:
		return _fail("spawn", "spawn needs a particle type, a density and a cell")
	var type: int = GameTypes.particle_type_from_name(args[0])
	if type < 0:
		return _fail("spawn", "unknown particle type '%s' (red, blue, green, yellow)" % args[0])
	var density_value: Variant = _to_int(args[1])
	if density_value == null:
		return _fail("spawn", "'%s' is not a density (a whole number 1-9)" % args[1])
	var density: int = density_value
	if density < GameTypes.MIN_DENSITY or density > GameTypes.MAX_DENSITY:
		return _fail("spawn", "density must be 1-9, not %d" % density)
	var cell: Dictionary = _take_cell(args, 2)
	var cell_ok: bool = cell["ok"]
	if not cell_ok:
		return _fail("spawn", "spawn needs a cell after the density, like 'at 3,4'")
	var next: int = cell["next"]
	var tail: Dictionary = _take_dir(args, next)
	var tail_ok: bool = tail["ok"]
	if not tail_ok:
		var problem: String = tail["error"]
		return _fail("spawn", problem)
	return {"ok": true, "cmd": "spawn", "type": type, "density": density, "pos": cell["pos"], "dir": tail["dir"]}


static func _parse_place(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return _fail("place", "place needs an operator and a cell")
	var op_type: int = GameTypes.op_type_from_name(args[0])
	if op_type < 0:
		return _fail("place", "unknown operator '%s' (adder, subtractor, multiplier, divider or + - * /)" % args[0])
	var cell: Dictionary = _take_cell(args, 1)
	var cell_ok: bool = cell["ok"]
	if not cell_ok:
		return _fail("place", "place needs a cell after the operator, like 'at 2,2'")
	var next: int = cell["next"]
	var tail: Dictionary = _take_dir(args, next)
	var tail_ok: bool = tail["ok"]
	if not tail_ok:
		var problem: String = tail["error"]
		return _fail("place", problem)
	return {"ok": true, "cmd": "place", "op": op_type, "pos": cell["pos"], "dir": tail["dir"]}


static func _parse_set(args: PackedStringArray) -> Dictionary:
	if args.size() != 2 or (args[0] != "chaos" and args[0] != "order"):
		return _fail("set", "set needs 'chaos' (or 'order') and a value")
	var parsed: Variant = _to_float(args[1], "%")
	if parsed == null:
		return _fail("set", "'%s' is not a number" % args[1])
	var value: float = parsed
	if value < GameTypes.CHAOS_MIN or value > GameTypes.CHAOS_MAX:
		return _fail("set", "%s must be 0-100, not %s" % [args[0], fmt(value)])
	if args[0] == "order":
		value = GameTypes.CHAOS_MAX - value
	return {"ok": true, "cmd": "set", "what": "chaos", "value": value}


static func _parse_skip(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "skip", "count": 1}
	var parsed: Variant = _to_int(args[0])
	if args.size() > 1 or parsed == null:
		return _fail("skip", "skip takes one whole number of turns")
	var count: int = parsed
	if count < 1 or count > MAX_SKIP:
		return _fail("skip", "the number of turns must be 1-%d, not %d" % [MAX_SKIP, count])
	return {"ok": true, "cmd": "skip", "count": count}


static func _parse_god(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "god", "mode": "toggle"}
	if args.size() == 1 and (args[0] == "on" or args[0] == "off"):
		return {"ok": true, "cmd": "god", "mode": args[0]}
	return _fail("god", "god takes nothing, 'on' or 'off'")


static func _parse_level(args: PackedStringArray) -> Dictionary:
	if args.size() != 1:
		return _fail("level", "level needs one level number")
	var parsed: Variant = _to_int(args[0])
	if parsed == null:
		return _fail("level", "'%s' is not a level number" % args[0])
	var number: int = parsed
	if number < 1 or number > GameTypes.LEVEL_COUNT:
		return _fail("level", "there are levels 1-%d, not %d" % [GameTypes.LEVEL_COUNT, number])
	return {"ok": true, "cmd": "level", "number": number}


static func _parse_speed(args: PackedStringArray) -> Dictionary:
	if args.size() != 1:
		return _fail("speed", "speed needs one number")
	var parsed: Variant = _to_float(args[0], "x")
	if parsed == null:
		return _fail("speed", "'%s' is not a number" % args[0])
	var value: float = parsed
	if value < SPEED_MIN or value > SPEED_MAX:
		return _fail("speed", "speed must be %s-%s, not %s" % [fmt(SPEED_MIN), fmt(SPEED_MAX), fmt(value)])
	return {"ok": true, "cmd": "speed", "value": value}


static func _parse_stamina(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "stamina", "mode": "show", "value": 0}
	if args.size() != 1:
		return _fail("stamina", "stamina takes nothing or one number")
	var parsed: Variant = _to_int(args[0])
	if parsed == null:
		return _fail("stamina", "'%s' is not a whole number" % args[0])
	var value: int = parsed
	if value < 0 or value > RewindStamina.MAX_STAMINA:
		return _fail("stamina", "stamina must be 0-%d, not %d" % [RewindStamina.MAX_STAMINA, value])
	return {"ok": true, "cmd": "stamina", "mode": "set", "value": value}


static func _parse_trace(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "trace", "mode": "show"}
	if args.size() == 1 and (args[0] == "on" or args[0] == "off"):
		return {"ok": true, "cmd": "trace", "mode": args[0]}
	return _fail("trace", "trace takes 'on' or 'off'")


static func _parse_ranges(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "ranges", "mode": "show"}
	if args.size() == 1 and (args[0] == "on" or args[0] == "off"):
		return {"ok": true, "cmd": "ranges", "mode": args[0]}
	return _fail("ranges", "ranges takes 'on' or 'off'")


static func _parse_track(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "track", "mode": "show"}
	if args.size() == 1 and args[0] == "off":
		return {"ok": true, "cmd": "track", "mode": "off"}
	if args.size() == 1:
		var id_value: Variant = _to_int(args[0].trim_prefix("#"))
		if id_value == null:
			return _fail("track", "'%s' is not a particle id" % args[0])
		var id: int = id_value
		if id < 0:
			return _fail("track", "'%s' is not a particle id" % args[0])
		return {"ok": true, "cmd": "track", "mode": "id", "id": id}
	var cell: Dictionary = _take_cell(args, 0)
	var cell_ok: bool = cell["ok"]
	if not cell_ok:
		return _fail("track", "track needs a particle id or a cell, like '3,4'")
	var next: int = cell["next"]
	if next < args.size():
		return _fail("track", "unexpected '%s'" % args[next])
	var pos: Vector2i = cell["pos"]
	return {"ok": true, "cmd": "track", "mode": "cell", "pos": pos}


static func _parse_cell_command(args: PackedStringArray) -> Dictionary:
	var cell: Dictionary = _take_cell(args, 0)
	var cell_ok: bool = cell["ok"]
	if not cell_ok:
		return _fail("cell", "cell needs a cell, like '3,4'")
	var next: int = cell["next"]
	if next < args.size():
		return _fail("cell", "unexpected '%s'" % args[next])
	return {"ok": true, "cmd": "cell", "pos": cell["pos"]}


static func _parse_win(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "win", "stars": 3}
	var parsed: Variant = _to_int(args[0])
	if args.size() > 1 or parsed == null:
		return _fail("win", "win takes an optional number of stars")
	var stars: int = parsed
	if stars < 1 or stars > 3:
		return _fail("win", "a win has 1-3 stars, not %d" % stars)
	return {"ok": true, "cmd": "win", "stars": stars}


static func _parse_unlock(args: PackedStringArray) -> Dictionary:
	if args.is_empty() or (args.size() == 1 and (args[0] == "on" or args[0] == "all")):
		return {"ok": true, "cmd": "unlock", "on": true}
	if args.size() == 1 and args[0] == "off":
		return {"ok": true, "cmd": "unlock", "on": false}
	return _fail("unlock", "unlock takes nothing or 'off'")


static func _parse_stars(args: PackedStringArray) -> Dictionary:
	if args.is_empty():
		return {"ok": true, "cmd": "stars", "mode": "list", "level": 0, "stars": 0}
	if args.size() == 1 and args[0] == "reset":
		return {"ok": true, "cmd": "stars", "mode": "reset", "level": 0, "stars": 0}
	if args.size() != 2:
		return _fail("stars", "stars takes nothing, 'reset', or a level and a number of stars")
	var level_value: Variant = _to_int(args[0])
	var stars_value: Variant = _to_int(args[1])
	if level_value == null or stars_value == null:
		return _fail("stars", "the level and the stars must be whole numbers")
	var level_number: int = level_value
	var stars: int = stars_value
	if level_number < 1 or level_number > GameTypes.LEVEL_COUNT:
		return _fail("stars", "there are levels 1-%d, not %d" % [GameTypes.LEVEL_COUNT, level_number])
	if stars < 0 or stars > 3:
		return _fail("stars", "stars must be 0-3, not %d" % stars)
	return {"ok": true, "cmd": "stars", "mode": "set", "level": level_number, "stars": stars}


static func _parse_help(args: PackedStringArray) -> Dictionary:
	if args.size() > 1:
		return _fail("help", "help takes at most one command name")
	return {"ok": true, "cmd": "help", "topic": args[0] if args.size() == 1 else ""}


# ----------------------------------------------------------------------------
# Execution
# ----------------------------------------------------------------------------

static func _do_spawn(command: Dictionary, ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session == null:
		return NO_LEVEL
	if session.is_finished:
		return "spawn: %s" % LEVEL_OVER
	var type: int = command["type"]
	var density: int = command["density"]
	var pos: Vector2i = command["pos"]
	var dir: Vector2i = command["dir"]
	if not session.grid.in_bounds(pos):
		return "spawn: %s" % _outside_text(session, pos)
	var note: String = ""
	if dir == Vector2i.ZERO:
		dir = GameTypes.DIR_RIGHT
		var source: LevelData.SourceDef = session.grid.source_at(pos)
		if source != null:
			dir = source.dir
	if session.grid.is_wall(pos):
		note = " (that cell is a wall: it appears there and moves on)"
	if not session.debug_queue_spawn(type, density, pos, dir):
		return "spawn: the session refused the particle"
	if not _is_replaying(ctx):
		_refresh_board(ctx)
	return "queued %s density %d at %s moving %s for the next pulse (turn %d)%s" % [
		GameTypes.particle_type_key(type), density, pos_text(pos), GameTypes.dir_name(dir),
		session.turn_index + 1, note,
	]


static func _do_place(command: Dictionary, ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session == null:
		return NO_LEVEL
	var op_type: int = command["op"]
	var pos: Vector2i = command["pos"]
	var dir: Vector2i = command["dir"]
	if dir == Vector2i.ZERO:
		dir = GameTypes.DIR_RIGHT
	if not session.grid.in_bounds(pos):
		return "place: %s" % _outside_text(session, pos)
	var kind: int = session.grid.cell_kind(pos)
	if kind != GameTypes.CellKind.EMPTY:
		return "place: cell %s is a %s; operators go on empty cells only" % [pos_text(pos), _kind_name(kind)]
	var blocked: String = _ensure_plan(ctx)
	if not blocked.is_empty():
		return "place: %s" % blocked

	var old: OperatorBase = session.get_operator(pos)
	var old_type: int = -1
	var old_dir: Vector2i = GameTypes.DIR_RIGHT
	var replaced: String = ""
	var keep_ignore: bool = session.ignore_stock
	session.ignore_stock = true
	if old != null:
		old_type = old.type
		old_dir = old.dir
		replaced = old.get_id_name()
		session.remove_operator(pos)
	var placed: bool = session.place_operator(op_type, pos, dir)
	var problem: String = ""
	if not placed:
		problem = session.placement_problem(op_type, pos)
		if old_type >= 0:
			session.place_operator(old_type, pos, old_dir)
	session.ignore_stock = keep_ignore
	_refresh_board(ctx)
	if not placed:
		return "place: could not place %s at %s: %s" % [GameTypes.op_id_name(op_type), pos_text(pos), problem]
	var text: String = "placed %s at %s facing %s (stock ignored" % [GameTypes.op_id_name(op_type), pos_text(pos), GameTypes.dir_name(dir)]
	if not replaced.is_empty():
		text += ", replaced the %s there" % replaced
	return text + ")"


static func _do_set(command: Dictionary, ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session == null:
		return NO_LEVEL
	var value: float = command["value"]
	session.debug_set_chaos(value)
	if not _is_replaying(ctx):
		_refresh_board(ctx)
	var text: String = "chaos set to %s (order %s)" % [fmt(session.chaos), fmt(GameTypes.CHAOS_MAX - session.chaos)]
	if not session.entropy_enabled:
		return text + " - this level has no entropy gauge, so it changes nothing"
	var entropy: EntropyManager = session.entropy
	if entropy.is_overloaded():
		text += " - at or above the overload threshold %s" % fmt(entropy.overload_threshold)
	elif entropy.is_stagnant():
		text += " - at or below the stasis threshold %s" % fmt(entropy.stagnation_threshold)
	elif not entropy.in_equilibrium():
		text += " - outside the equilibrium zone %s-%s" % [fmt(entropy.equilibrium_min), fmt(entropy.equilibrium_max)]
	return text


static func _do_skip(command: Dictionary, ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session == null:
		return NO_LEVEL
	if session.is_finished:
		return "skip: %s" % LEVEL_OVER
	var count: int = command["count"]
	var lines: PackedStringArray = PackedStringArray()
	var done: int = 0
	var resolved_directly: bool = false
	for i: int in count:
		if session.is_finished:
			break
		var result: TurnResult = null
		if _is_replaying(ctx):
			# The turn on screen is already resolved: finish its replay.
			_board_call(ctx, &"skip_replay")
			result = session.last_result
		else:
			# Through the board when it can, so its own turn flow runs
			# (signals, turn history, end of level).
			var started: bool = false
			if _board_has(ctx, &"start_pulse") and _board_has(ctx, &"skip_replay"):
				var answer: Variant = _board_call(ctx, &"start_pulse")
				started = answer is bool and answer
				if started:
					_board_call(ctx, &"skip_replay")
					result = session.last_result
			if not started:
				result = session.resolve_pulse()
				resolved_directly = true
		if result == null:
			break
		done += 1
		lines.append(turn_text(result))
		if ctx.trace:
			lines.append(trace_text(result))
	if resolved_directly:
		# The board finishes the turn (or starts the end of the level) itself.
		if _board_has(ctx, &"refresh_from_session"):
			_board_call(ctx, &"refresh_from_session")
		else:
			session.begin_plan()
	if done == 0:
		return "skip: nothing to resolve"
	if session.is_finished:
		lines.append("level ended: %s - score %d, %d star%s" % [
			session.outcome, session.score, session.stars, "" if session.stars == 1 else "s"])
	else:
		lines.append("skipped %d turn%s; next is turn %d of %d" % [
			done, "" if done == 1 else "s", session.turn_index + 1, session.turns_total])
	return "\n".join(lines)


static func _do_god(command: Dictionary, ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session == null:
		return NO_LEVEL
	var mode: String = command["mode"]
	var on: bool = not session.god_mode
	if mode == "on":
		on = true
	elif mode == "off":
		on = false
	session.god_mode = on
	if not _is_replaying(ctx):
		_refresh_board(ctx)
	if on:
		return "god mode ON: no win or loss checks; the waves repeat after the last turn"
	return "god mode OFF: win and loss checks are back"


static func _do_level(command: Dictionary, ctx: Context) -> String:
	var number: int = command["number"]
	if _has(ctx.levels, &"has_level"):
		var exists: Variant = ctx.levels.call(&"has_level", number)
		if exists is bool and not exists:
			var path: String = ""
			if ctx.levels.has_method(&"get_level_path"):
				path = " (%s)" % str(ctx.levels.call(&"get_level_path", number))
			return "level: level %d has no file yet%s" % [number, path]
	if _navigate(ctx, &"game", {"level_number": number}):
		return "loading level %d" % number
	if _board_has(ctx, &"load_level"):
		var loaded: Variant = _board_call(ctx, &"load_level", [number])
		if loaded is bool and not loaded:
			return "level: the board could not load level %d" % number
		return "loading level %d" % number
	return "level: cannot change level here (no GameEvents and no board)"


static func _do_speed(command: Dictionary, ctx: Context) -> String:
	var value: float = command["value"]
	ctx.speed = value
	if _board_has(ctx, &"set_cascade_speed"):
		_board_call(ctx, &"set_cascade_speed", [value])
		return "cascade speed %sx" % fmt(value)
	return "cascade speed %sx (applies when a level is on screen)" % fmt(value)


## The rewind stamina the commands act on: LevelManager's, else the board's,
## else null (spec 15.19).
static func rewind_stamina(ctx: Context) -> RewindStamina:
	if ctx.levels != null and is_instance_valid(ctx.levels):
		var held: Variant = ctx.levels.get(&"rewind_stamina")
		if held is RewindStamina:
			return held
	var from_board: Variant = _board_call(ctx, &"get_stamina")
	if from_board is RewindStamina:
		return from_board
	return null


static func _do_stamina(command: Dictionary, ctx: Context) -> String:
	var stamina: RewindStamina = rewind_stamina(ctx)
	if stamina == null:
		return "no rewind stamina here (it lives on LevelManager)"
	var mode: String = command["mode"]
	if mode == "set":
		var value: int = command["value"]
		stamina.set_stamina(value)
	return "rewind stamina %s (one wave back costs %d, back to wave 1 costs %d; rewinds used in this attempt: %d)" % [
		stamina.count_text(), RewindStamina.COST_ONE, RewindStamina.COST_FIRST, stamina.rewinds_used]


static func _do_telemetry(ctx: Context) -> String:
	var telemetry: Node = ctx.telemetry
	if telemetry == null or not is_instance_valid(telemetry) or not telemetry.has_method(&"time_queue_writes"):
		return "no play telemetry here (it is Main's child PlayTelemetry)"
	var item: Dictionary = worst_case_attempt()
	var event_bytes: int = JSON.stringify(item.get("events", [])).to_utf8_buffer().size()
	var entries: Array[Dictionary] = []
	for i: int in QUEUE_FILL:
		var copy: Dictionary = item.duplicate(true)
		copy["client_id"] = PlayReport.new_uuid()
		entries.append({"tester_id": PlayReport.new_uuid(), "detail": String(PlayReport.DETAIL_DETAILED), "attempt": copy})
	var measured: Variant = telemetry.call(&"time_queue_writes", entries, QUEUE_WRITES)
	if not (measured is Dictionary) or (measured as Dictionary).is_empty():
		return "the queue is written only on the web version: nothing measured"
	var result: Dictionary = measured
	var longest: float = float(result.get("ms", 0.0))
	var events_longest: float = float(result.get("events_ms", 0.0))
	var per_attempt: float = longest + events_longest
	return "queue write: %d attempts with %d bytes of events each; each events file %d bytes, longest write %s ms; the queue file %d bytes, longest of %d writes %s ms; queuing one attempt costs at most %s ms (%s: under %s ms on a phone). The queue is back as it was and nothing was sent." % [
		int(result.get("entries", 0)), event_bytes, int(result.get("events_bytes", 0)), fmt(snappedf(events_longest, 0.01)),
		int(result.get("bytes", 0)), QUEUE_WRITES, fmt(snappedf(longest, 0.01)), fmt(snappedf(per_attempt, 0.01)),
		"pass" if per_attempt < QUEUE_WRITE_BUDGET_MS else "OVER", fmt(QUEUE_WRITE_BUDGET_MS)]


## The largest attempt a Detailed player under terms 2 can queue: 2,000
## "refuse" events with every key at its longest (with a plan and a pulse in
## every hundred), cut by PlayReport to its 40,000-byte budget, plus a context
## and 20 waves. Made up: it is never sent.
static func worst_case_attempt() -> Dictionary:
	var events: Array[Dictionary] = []
	for i: int in ActionLog.MAX_EVENTS:
		var t: float = 80000.0 + i * ActionLog.TIME_STEP
		var event: Dictionary = {"k": "refuse", "t": t, "w": ActionLog.MAX_WAVE, "via": "touch", "what": "rotate",
			"why": "nothing_selected", "on": ActionLog.ON_OPERATOR, "cell": [-1000, -1000]}
		if i % 100 == 0:
			event = {"k": "plan", "t": t, "w": ActionLog.MAX_WAVE, "via": "touch"}
		elif i % 100 == 50:
			event = {"k": "pulse", "t": t, "w": ActionLog.MAX_WAVE, "via": "touch", "auto": false}
		events.append(event)
	var waves: Array[Dictionary] = []
	for i: int in PlayReport.MAX_TURNS:
		waves.append({"wave": i + 1, "plan": 9999.99, "replay": 9999.99, "auto": false})
	var summary: Dictionary = {
		"level_number": GameTypes.LEVEL_COUNT, "outcome": GameTypes.OUTCOME_WIN, "stars": 3, "attempt_no": 1,
		"first_win": true, "actions": events, "actions_overflow": {},
		"context": {"lang": "uk", "form": "landscape", "compact": false, "font_scale": 1.25, "touch_only": false,
			"reduced_motion": false, "timer": "very_long", "tutorial": "opened"},
		"timing": {"total": 99999.99, "plan_total": 99999.99, "replay_total": 99999.99, "waves": waves},
	}
	return PlayReport.attempt(summary, PlayReport.DETAIL_DETAILED, PlayReport.new_uuid(), PlayReport.iso_now(), PlayReport.TERMS_VERSION)


static func _do_trace(command: Dictionary, ctx: Context) -> String:
	var mode: String = command["mode"]
	if mode == "show":
		var state: String = "particle path tracing is %s" % ("ON" if ctx.trace else "OFF")
		if ctx.session == null or ctx.session.last_result == null:
			return "%s; no turn has been resolved yet" % state
		return "%s\n%s" % [state, trace_text(ctx.session.last_result)]
	var on: bool = mode == "on"
	ctx.trace = on
	ctx.show_paths = on
	if _board_has(ctx, &"set_show_paths"):
		_board_call(ctx, &"set_show_paths", [on])
	if on:
		return "particle path tracing ON: path lines on the board, and 'skip' lists every particle's path ('trace' shows the last turn)"
	return "particle path tracing OFF"


static func _do_ranges(command: Dictionary, ctx: Context) -> String:
	var mode: String = command["mode"]
	if mode == "show":
		var state: String = "operator range circles are %s" % ("ON" if ctx.show_ranges else "OFF")
		if ctx.session == null:
			return "%s; %s" % [state, NO_LEVEL]
		return "%s\n%s" % [state, ranges_text(ctx.session)]
	ctx.show_ranges = mode == "on"
	if ctx.show_ranges:
		return "operator range circles ON: every operator's cell and the cells its output reaches"
	return "operator range circles OFF"


static func _do_track(command: Dictionary, ctx: Context) -> String:
	var mode: String = command["mode"]
	if mode == "off":
		var had: bool = not ctx.track.is_empty()
		ctx.track = {}
		ctx.track_result = null
		return "particle tracker cleared" if had else "no particle was tracked"
	if mode == "show":
		if ctx.track.is_empty():
			return "no particle tracked; 'track <id>' or 'track <x>,<y>' after a turn"
		return track_text(ctx.track)
	if ctx.session == null:
		return NO_LEVEL
	var result: TurnResult = ctx.session.last_result
	if result == null:
		return "no turn has been resolved yet - pulse first, then track a particle"
	var id: int = -1
	if mode == "id":
		id = command["id"]
	else:
		var pos: Vector2i = command["pos"]
		if not ctx.session.grid.in_bounds(pos):
			return "track: %s" % _outside_text(ctx.session, pos)
		var current: int = -1
		if not ctx.track.is_empty() and ctx.track_result == result:
			current = ctx.track.get("id", -1)
		id = pick_particle_at(result, pos, _live_ids_at(ctx, pos), current)
		if id < 0:
			return "no particle was on %s in turn %d" % [pos_text(pos), result.turn + 1]
	var track: Dictionary = particle_track(result, id)
	var ok: bool = track.get("ok", false)
	if not ok:
		return str(track.get("error", "no particle #%d" % id))
	ctx.track = track
	ctx.track_result = result
	return track_text(track)


## Ids of the particles the board shows on `pos` right now (during a replay).
static func _live_ids_at(ctx: Context, pos: Vector2i) -> Array[int]:
	var ids: Array[int] = []
	if not _is_replaying(ctx) or not _board_has(ctx, &"get_cell_info"):
		return ids
	var info_value: Variant = _board_call(ctx, &"get_cell_info", [pos])
	if not (info_value is Dictionary):
		return ids
	var info: Dictionary = info_value
	var particles_value: Variant = info.get("particles", [])
	if not (particles_value is Array):
		return ids
	var particles: Array = particles_value
	for entry: Variant in particles:
		if entry is Dictionary:
			var data: Dictionary = entry
			var id_value: Variant = data.get("id", -1)
			if id_value is int:
				var id: int = id_value
				if id >= 0:
					ids.append(id)
	ids.sort()
	return ids


static func _do_restart(ctx: Context) -> String:
	if _board_has(ctx, &"restart_level"):
		var answer: Variant = _board_call(ctx, &"restart_level")
		if answer is bool and not answer:
			return "restart: the board could not load the level again"
		return "level restarted"
	if ctx.session == null:
		return NO_LEVEL
	var number: int = ctx.session.level.number
	if _navigate(ctx, &"game", {"level_number": number}):
		return "level %d restarted" % number
	return "restart: cannot restart here (no board and no GameEvents)"


static func _do_win(command: Dictionary, ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session == null:
		return NO_LEVEL
	var stars: int = command["stars"]
	var level: LevelData = session.level
	var threshold: int = level.star_3
	if stars == 2:
		threshold = level.star_2
	elif stars == 1:
		threshold = level.star_1
	var score: int = maxi(session.score, threshold)
	var number: int = level.number
	# The session itself cannot be forced into a win, so the result is made up
	# here: what the board would report after a real win.
	var summary: Dictionary = session.get_summary()
	summary["outcome"] = GameTypes.OUTCOME_WIN
	summary["won"] = true
	summary["score"] = score
	summary["stars"] = stars
	summary["forced"] = true
	var best: int = score
	var recorded: String = "not recorded (no SaveManager)"
	if _has(ctx.save, &"record_result"):
		ctx.save.call(&"record_result", number, score, stars)
		recorded = "recorded"
		# Piece stars: a forced 3 stars counts as the stored solution's pieces.
		if level.stars_by_pieces and stars >= 3 and session.par_best > 0 and _has(ctx.save, &"record_pieces"):
			ctx.save.call(&"record_pieces", number, session.par_best)
		if ctx.save.has_method(&"get_best_score"):
			var stored: Variant = ctx.save.call(&"get_best_score", number)
			if stored is int:
				best = stored
	var shown: bool = _navigate(ctx, &"level_complete", {
		"level_number": number,
		"outcome": GameTypes.OUTCOME_WIN,
		"score": score,
		"stars": stars,
		"best_score": best,
		"summary": summary,
		"by_pieces": level.stars_by_pieces,
	})
	return "level %d force-completed: win, %d star%s, score %d - %s%s" % [
		number, stars, "" if stars == 1 else "s", score, recorded,
		"" if shown else "; no GameEvents, so the result screen was not opened",
	]


static func _do_unlock(command: Dictionary, ctx: Context) -> String:
	if ctx.save == null or not is_instance_valid(ctx.save) or not (&"unlock_all" in ctx.save):
		return "unlock: no SaveManager"
	var on: bool = command["on"]
	ctx.save.set(&"unlock_all", on)
	if ctx.save.has_signal(&"progress_changed"):
		ctx.save.emit_signal(&"progress_changed")
	if on:
		return "all levels unlocked for this run (not saved; 'unlock off' undoes it)"
	return "levels follow the saved progress again"


static func _do_stars(command: Dictionary, ctx: Context) -> String:
	if not _has(ctx.save, &"get_stars"):
		return "stars: no SaveManager"
	var mode: String = command["mode"]
	match mode:
		"reset":
			if not ctx.save.has_method(&"reset_progress"):
				return "stars: this SaveManager cannot reset"
			ctx.save.call(&"reset_progress")
			return "all stars and best scores forgotten"
		"set":
			var number: int = command["level"]
			var stars: int = command["stars"]
			var current: int = _save_int(ctx.save, &"get_stars", number)
			if stars <= current:
				return "level %d already has %d star%s (stars never go down; 'stars reset' forgets everything)" % [
					number, current, "" if current == 1 else "s"]
			if not ctx.save.has_method(&"record_result"):
				return "stars: this SaveManager cannot record results"
			ctx.save.call(&"record_result", number, 0, stars)
			return "level %d now has %d star%s" % [number, stars, "" if stars == 1 else "s"]
	return stars_text(ctx.save)


# ----------------------------------------------------------------------------
# Texts (also used by the overlay panel)
# ----------------------------------------------------------------------------

## Number without noise: 50, 0.25, 12.5.
static func fmt(value: float) -> String:
	var rounded: float = snappedf(value, 0.01)
	if is_equal_approx(rounded, roundf(rounded)):
		return str(int(roundf(rounded)))
	return ("%.2f" % rounded).rstrip("0")


## "3,4".
static func pos_text(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]


## One line about a resolved turn (turn numbers from 1, as on screen).
static func turn_text(result: TurnResult) -> String:
	if result == null:
		return "no turn has been resolved yet"
	var text: String = "turn %d: +%d points (collected %d x%d" % [
		result.turn + 1, result.score_gained, result.collected_points, result.multiplier]
	if result.combo_bonus > 0:
		text += ", combos +%d" % result.combo_bonus
	if result.perfect_bonus > 0:
		text += ", perfect +%d" % result.perfect_bonus
	if result.efficiency_bonus > 0:
		text += ", spare operators +%d" % result.efficiency_bonus
	if result.near_miss_bonus > 0:
		text += ", near-miss +%d" % result.near_miss_bonus
	text += "); %d emitted, %d collected, %d lost; %d step%s" % [
		result.emitted_count, result.collected_count, result.lost_count,
		result.step_count, "" if result.step_count == 1 else "s"]
	if not is_equal_approx(result.chaos_before, result.chaos_after):
		text += "; chaos %s -> %s" % [fmt(result.chaos_before), fmt(result.chaos_after)]
	if result.timed_out:
		text += "; CASCADE CUT OFF"
	return text


## Chaos, order, zone and thresholds of the session.
static func entropy_text(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var entropy: EntropyManager = session.entropy
	var lines: PackedStringArray = PackedStringArray()
	lines.append("chaos %s / order %s%s" % [
		fmt(entropy.chaos), fmt(entropy.order()),
		"" if entropy.enabled else "  (entropy is DISABLED on this level: no gauge, no conditions)",
	])
	lines.append("equilibrium zone %s-%s, overload at >= %s, stasis at <= %s" % [
		fmt(entropy.equilibrium_min), fmt(entropy.equilibrium_max),
		fmt(entropy.overload_threshold), fmt(entropy.stagnation_threshold),
	])
	var state: String = "in the zone" if entropy.in_equilibrium() else "OUTSIDE the zone"
	if entropy.is_overloaded():
		state = "OVERLOAD"
	elif entropy.is_stagnant():
		state = "STASIS"
	elif entropy.is_near_miss():
		state += ", near-miss (within %s of an edge)" % fmt(GameTypes.NEAR_MISS_MARGIN)
	lines.append("state: %s; god mode %s" % [state, "on" if session.god_mode else "off"])
	var weights: PackedStringArray = PackedStringArray()
	for key: Variant in entropy.weights:
		var weight: float = entropy.weights[key]
		weights.append("%s %s%s" % [str(key), "+" if weight > 0.0 else "", fmt(weight)])
	lines.append("weights: %s" % ", ".join(weights))
	return "\n".join(lines)


## One-line entropy readout for the overlay panel.
static func entropy_line(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var entropy: EntropyManager = session.entropy
	if not entropy.enabled:
		return "chaos %s / order %s (disabled on this level)" % [fmt(entropy.chaos), fmt(entropy.order())]
	var state: String = "in zone" if entropy.in_equilibrium() else "out of zone"
	if entropy.is_overloaded():
		state = "OVERLOAD"
	elif entropy.is_stagnant():
		state = "STASIS"
	return "chaos %s / order %s   zone %s-%s   %s" % [
		fmt(entropy.chaos), fmt(entropy.order()), fmt(entropy.equilibrium_min), fmt(entropy.equilibrium_max), state]


## The combos of the last resolved turn and of the whole level.
static func combos_text(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var lines: PackedStringArray = PackedStringArray()
	var last: TurnResult = session.last_result
	if last == null:
		lines.append("this turn: no turn resolved yet")
	elif last.combos.is_empty():
		lines.append("turn %d: no combos" % (last.turn + 1))
	else:
		var entries: PackedStringArray = PackedStringArray()
		for event: Dictionary in last.events_of(&"combo"):
			entries.append(combo_event_text(event))
		lines.append("turn %d: %s (turn multiplier x%d, bonus +%d)" % [
			last.turn + 1, "; ".join(entries), last.multiplier, last.combo_bonus])
	if session.combos_triggered.is_empty():
		lines.append("level: none triggered yet")
	else:
		lines.append("level (%d): %s" % [session.combos_triggered.size(), ", ".join(PackedStringArray(session.combos_triggered))])
	if not session.level.required_combos.is_empty():
		var required: PackedStringArray = PackedStringArray()
		for combo_id: StringName in session.level.required_combos:
			required.append("%s [%s]" % [GameTypes.combo_name(combo_id), "done" if session.has_combo(combo_id) else "MISSING"])
		lines.append("required: %s" % ", ".join(required))
	return "\n".join(lines)


## "Perfect Loop x2 +50 at 4,3" for a &"combo" event.
static func combo_event_text(event: Dictionary) -> String:
	var combo_name: String = str(event.get("name", "?"))
	var multiplier: int = 1
	var multiplier_value: Variant = event.get("multiplier", 1)
	if multiplier_value is int:
		multiplier = multiplier_value
	var bonus: int = 0
	var bonus_value: Variant = event.get("bonus", 0)
	if bonus_value is int:
		bonus = bonus_value
	var text: String = "%s x%d +%d" % [combo_name, multiplier, bonus]
	var where: Variant = event.get("pos")
	if where is Vector2i:
		var pos: Vector2i = where
		text += " at %s" % pos_text(pos)
	return text


## Level, turn, phase, score, stock and collector progress.
static func status_text(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var lines: PackedStringArray = PackedStringArray()
	lines.append("level %d '%s': %s" % [session.level.number, session.level.name, status_line(session)])
	var stock: PackedStringArray = PackedStringArray()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		stock.append("%s %d/%d" % [GameTypes.op_symbol(op_type), session.stock_remaining(op_type), session.grid.stock_total(op_type)])
	lines.append("stock left: %s; on the board: %d%s" % [
		"  ".join(stock), session.grid.operator_count(), "  (stock ignored)" if session.ignore_stock else ""])
	for zone: Dictionary in session.zone_progress():
		var index: int = zone["zone_index"]
		var pos: Vector2i = zone["pos"]
		var delivered: int = zone["delivered"]
		var state_text: String = ""
		if zone["state"] == GameTypes.ZONE_EXACT:
			state_text = " (met)"
		elif zone["state"] == GameTypes.ZONE_OVER:
			state_text = " (over)"
		lines.append("collector %d at %s: %d of %s density%s%s" % [
			index, pos_text(pos), delivered, need_text(session, index), waiting_text(session, index), state_text])
	lines.append("stars at %d / %d; collected %d, lost %d, perfect turns %d" % [
		session.level.star_2, session.level.star_3, session.collected_total, session.lost_total, session.perfect_turns])
	return "\n".join(lines)


## What collector `index` asks for (spec 15.29): "4" for a plain collector,
## base + waiting marks ("4+2") for a waiting one.
static func need_text(session: GameSession, index: int) -> String:
	var collector: LevelData.CollectorDef = session.level.collectors[index]
	if not collector.waiting:
		return str(collector.required)
	return "%d+%d" % [collector.required, session.zone_waiting(index)]


## ", waiting 2" for a waiting collector (its marks now), "" otherwise.
static func waiting_text(session: GameSession, index: int) -> String:
	if not session.level.collectors[index].waiting:
		return ""
	return ", waiting %d" % session.zone_waiting(index)


## "turn 2 of 3, plan, score 120" (for the overlay panel).
static func status_line(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var turn: String = "turn %d of %d" % [mini(session.turn_index + 1, session.turns_total), session.turns_total]
	if session.god_mode:
		turn = "turn %d (god mode)" % (session.turn_index + 1)
	var phase: String = String(session.phase)
	if session.is_finished:
		phase = "ended: %s, %d star%s" % [session.outcome, session.stars, "" if session.stars == 1 else "s"]
	return "%s, %s, score %d" % [turn, phase, session.score]


## The grid as text, with a legend and column / row numbers.
static func grid_text(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var rows: PackedStringArray = session.grid.to_ascii().split("\n", false)
	var lines: PackedStringArray = PackedStringArray()
	var header: String = "   "
	for x: int in session.grid.size.x:
		header += str(x % 10)
	lines.append(header)
	for y: int in rows.size():
		lines.append("%2d %s" % [y, rows[y]])
	lines.append(". empty  # wall  S source  C collector  + - * / operators")
	for op: OperatorBase in session.operators_placed():
		lines.append("  %s at %s facing %s" % [op.get_id_name(), pos_text(op.pos), GameTypes.dir_name(op.dir)])
	return "\n".join(lines)


## The grid inspector (spec 10.1): everything known about one cell. `board`
## may be null; with a board that has get_cell_info(pos) the particles on the
## cell right now (during a replay) are listed too.
static func describe_cell(session: GameSession, board: Node, pos: Vector2i) -> String:
	if session == null:
		return NO_LEVEL
	var grid: GridManager = session.grid
	if not grid.in_bounds(pos):
		return "cell %s: %s" % [pos_text(pos), _outside_text(session, pos)]
	var lines: PackedStringArray = PackedStringArray()
	lines.append("cell %s (row %d, column %d): %s" % [pos_text(pos), pos.y + 1, pos.x + 1, _kind_name(grid.cell_kind(pos))])

	var op: OperatorBase = session.get_operator(pos)
	if op != null:
		lines.append("operator: %s [%s] facing %s" % [op.get_id_name(), op.get_symbol(), GameTypes.dir_name(op.dir)])
	var source: LevelData.SourceDef = grid.source_at(pos)
	if source != null:
		var next_count: int = 0
		for entry: Dictionary in session.get_wave_preview(true):
			var entry_index: int = entry.get("source_index", -1)
			if entry_index == source.index:
				next_count = entry.get("count", 0)
		lines.append("source %d: %s density %d moving %s; emits %d on the next pulse" % [
			source.index, GameTypes.particle_type_key(source.type), source.density,
			GameTypes.dir_name(source.dir), next_count])
	var collector: LevelData.CollectorDef = grid.collector_at(pos)
	if collector != null:
		var accepted: PackedStringArray = PackedStringArray()
		for type: int in collector.accepts:
			accepted.append(GameTypes.particle_type_key(type))
		var accepts_text: String = "any type" if accepted.size() >= GameTypes.PARTICLE_TYPE_COUNT else ", ".join(accepted)
		lines.append("collector %d: accepts %s; %d of %s density delivered%s" % [
			collector.index, accepts_text, session.zone_delivered(collector.index), need_text(session, collector.index),
			waiting_text(session, collector.index)])

	# Particles on the cell right now exist only on the board, during a replay.
	var have_board_info: bool = false
	var predicted: int = -1
	if board != null and is_instance_valid(board) and board.has_method(&"get_cell_info"):
		var info_value: Variant = board.call(&"get_cell_info", pos)
		if info_value is Dictionary:
			var info: Dictionary = info_value
			have_board_info = true
			var particles: Array = []
			var particles_value: Variant = info.get("particles", [])
			if particles_value is Array:
				particles = particles_value
			lines.append("particles here now: %d" % particles.size())
			for particle: Variant in particles:
				lines.append("  %s" % _particle_text(particle))
			var visits: Variant = info.get("predicted_visits", -1)
			if visits is int:
				predicted = visits
	if not have_board_info:
		lines.append("particles here now: 0 (no particles outside a replay)")
	if predicted < 0:
		predicted = _visits(session.preview_pulse(), pos).size()
	lines.append("next pulse: %d particle%s predicted to pass" % [predicted, "" if predicted == 1 else "s"])
	if session.last_result != null:
		var passed: Array[int] = _visits(session.last_result, pos)
		if passed.is_empty():
			lines.append("last turn: nothing passed here")
		else:
			var ids: PackedStringArray = PackedStringArray()
			for id: int in passed:
				ids.append("#%d" % id)
			lines.append("last turn: %d passed (%s)" % [passed.size(), " ".join(ids)])
	return "\n".join(lines)


## The particle tracker as text: where every particle of `result` went and
## how it ended. Paths list the cells where a particle appeared, turned or
## stopped.
static func trace_text(result: TurnResult) -> String:
	if result == null:
		return "no turn has been resolved yet"
	var paths: Dictionary = result.particle_paths()
	var born: Dictionary = {}
	var fates: Dictionary = {}
	for event: Dictionary in result.all_events():
		var kind: StringName = event["t"]
		match kind:
			&"spawn":
				var spawn_id: int = event["id"]
				var spawn_type: int = event["type"]
				var spawn_density: int = event["density"]
				born[spawn_id] = "%s d%d" % [GameTypes.particle_type_key(spawn_type), spawn_density]
			&"collect":
				var collect_id: int = event["id"]
				var points: int = event["points"]
				fates[collect_id] = "collected, %d points" % points
			&"lost":
				var lost_id: int = event["id"]
				fates[lost_id] = "lost (%s)" % str(event["reason"])
			&"operate":
				var op_pos: Vector2i = event["pos"]
				var op_type: int = event["op"]
				var removed: Array = event["removed"]
				for removed_id: Variant in removed:
					fates[removed_id] = "%s by %s at %s" % [str(event["kind"]), GameTypes.op_symbol(op_type), pos_text(op_pos)]
				var outputs: Array = event["outputs"]
				for snapshot: Dictionary in outputs:
					var out_id: int = snapshot["id"]
					var out_type: int = snapshot["type"]
					var out_density: int = snapshot["density"]
					var out_state: int = snapshot["state"]
					# A particle that keeps its id shows its latest form.
					born[out_id] = "%s d%d %s" % [GameTypes.particle_type_key(out_type), out_density, GameTypes.state_abbreviation(out_state)]
	var ids: Array = paths.keys()
	ids.sort()
	var lines: PackedStringArray = PackedStringArray()
	lines.append("turn %d: %d particle%s, %d step%s" % [
		result.turn + 1, ids.size(), "" if ids.size() == 1 else "s", result.step_count, "" if result.step_count == 1 else "s"])
	var shown: int = 0
	for id: Variant in ids:
		if shown >= TRACE_LIMIT:
			lines.append("  ... and %d more" % (ids.size() - shown))
			break
		shown += 1
		var trail: Array = paths[id]
		lines.append("  #%s %s: %s - %s" % [str(id), str(born.get(id, "?")), _path_text(trail), str(fates.get(id, "still moving"))])
	return "\n".join(lines)


# ----------------------------------------------------------------------------
# Operator ranges (spec 10.3)
# ----------------------------------------------------------------------------

## The cells one operator affects: its own cell first (where it catches and
## transforms particles), then every cell its output passes in its facing
## direction. The ray stops before a wall and at the grid edge, and ends ON a
## collector (which takes the particle) or ON the next operator (which takes
## it over). Sources do not stop it. Same rules as CascadeResolver's moves.
static func operator_range(grid: GridManager, op: OperatorBase) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if grid == null or op == null:
		return cells
	cells.append(op.pos)
	if op.dir == Vector2i.ZERO:
		return cells
	var here: Vector2i = op.pos
	for i: int in grid.size.x + grid.size.y:
		here += op.dir
		if not grid.in_bounds(here) or grid.is_wall(here):
			break
		cells.append(here)
		if grid.has_operator(here) or grid.cell_kind(here) == GameTypes.CellKind.COLLECTOR:
			break
	return cells


## operator_range() of every operator on the grid, {pos: Array[Vector2i]},
## in row-major operator order.
static func operator_ranges(session: GameSession) -> Dictionary:
	var ranges: Dictionary = {}
	if session == null:
		return ranges
	for op: OperatorBase in session.grid.operators_row_major():
		ranges[op.pos] = operator_range(session.grid, op)
	return ranges


## The ranges as text, one operator per line.
static func ranges_text(session: GameSession) -> String:
	if session == null:
		return NO_LEVEL
	var ops: Array[OperatorBase] = session.grid.operators_row_major()
	if ops.is_empty():
		return "no operators on the grid"
	var lines: PackedStringArray = PackedStringArray()
	for op: OperatorBase in ops:
		var cells: Array[Vector2i] = operator_range(session.grid, op)
		var line: String = "%s [%s] at %s facing %s: " % [op.get_id_name(), op.get_symbol(), pos_text(op.pos), GameTypes.dir_name(op.dir)]
		if cells.size() <= 1:
			line += "output blocked at once"
		else:
			var reach: PackedStringArray = PackedStringArray()
			for i: int in range(1, cells.size()):
				reach.append(pos_text(cells[i]))
			line += "%s - %s" % [" ".join(reach), _range_end_text(session.grid, op, cells)]
		lines.append(line)
	return "\n".join(lines)


static func _range_end_text(grid: GridManager, op: OperatorBase, cells: Array[Vector2i]) -> String:
	var last: Vector2i = cells[cells.size() - 1]
	if last != op.pos and grid.has_operator(last):
		return "into the %s" % grid.get_operator(last).get_id_name()
	if grid.cell_kind(last) == GameTypes.CellKind.COLLECTOR:
		return "into collector %d" % grid.collector_index_at(last)
	var beyond: Vector2i = last + op.dir
	if not grid.in_bounds(beyond):
		return "off the grid"
	return "stops at the wall %s" % pos_text(beyond)


# ----------------------------------------------------------------------------
# Particle tracker (spec 10.1)
# ----------------------------------------------------------------------------

## Follows particle `id` through `result`, across merges and splits:
## backwards to the particle it was made from (the lowest input id of the
## operator action that created it) and forwards into what it became (the
## lowest output id of the action that removed it). Returns
##   {ok: true, id: int, turn: int, chain: Array[int] (oldest first),
##    cells: Array[Vector2i] (every cell in order, no repeats in a row; an
##           exit ends on the first cell outside the grid),
##    stops: Array[Dictionary] {pos: Vector2i, op: int, kind: StringName,
##           from_id: int, to_id: int (-1 when the particle ended there)},
##           one per operator met,
##    end: Vector2i, fate: String (collected / lost / removed / still moving),
##    log: PackedStringArray (one line per event)}
## or {ok: false, error: String}.
static func particle_track(result: TurnResult, id: int) -> Dictionary:
	if result == null:
		return {"ok": false, "error": "no turn has been resolved yet"}
	var events: Array[Dictionary] = result.all_events()
	if _creation_index(events, id) < 0:
		return {"ok": false, "error": "no particle #%d in turn %d" % [id, result.turn + 1]}
	var chain: Array[int] = [id]
	for i: int in TRACK_CHAIN_LIMIT:
		var parent: int = _parent_of(events, chain[0])
		if parent < 0 or chain.has(parent):
			break
		chain.push_front(parent)
	for i: int in TRACK_CHAIN_LIMIT:
		var child: int = _child_of(events, chain[chain.size() - 1])
		if child < 0 or chain.has(child):
			break
		chain.append(child)
	# handover[k]: index of the operate event where chain[k] became chain[k + 1].
	var handover: Array[int] = []
	for k: int in chain.size() - 1:
		handover.append(_creation_index(events, chain[k + 1]))

	var cells: Array[Vector2i] = []
	var stops: Array[Dictionary] = []
	var lines: PackedStringArray = PackedStringArray()
	var fate: String = "still moving"
	var link: int = 0
	for index: int in events.size():
		while link < handover.size() and index > handover[link]:
			link += 1
		var current: int = chain[link]
		var event: Dictionary = events[index]
		var kind: StringName = event["t"]
		match kind:
			&"spawn":
				if event["id"] != current:
					continue
				var spawn_pos: Vector2i = event["pos"]
				_add_cell(cells, spawn_pos)
				var source_index: int = event.get("source_index", -1)
				var origin: String = "debug spawn" if source_index < 0 else "source %d" % source_index
				var spawn_type: int = event["type"]
				var spawn_dir: Vector2i = event["dir"]
				lines.append("#%d spawned at %s (%s): %s d%d moving %s" % [current, pos_text(spawn_pos), origin,
					GameTypes.particle_type_key(spawn_type), event["density"], GameTypes.dir_name(spawn_dir)])
			&"move":
				if event["id"] != current:
					continue
				var from: Vector2i = event["from"]
				_add_cell(cells, from)
				var path: Array = event["path"]
				for cell: Vector2i in path:
					_add_cell(cells, cell)
			&"operate":
				var inputs: Array = event["inputs"]
				if not inputs.has(current):
					continue
				var op_pos: Vector2i = event["pos"]
				var op_type: int = event["op"]
				var removed: Array = event["removed"]
				var action: StringName = _action_kind_for(event, current)
				_add_cell(cells, op_pos)
				var next_id: int = current
				if link < handover.size() and handover[link] == index:
					next_id = chain[link + 1]
				var ended: bool = next_id == current and removed.has(current)
				stops.append({"pos": op_pos, "op": op_type, "kind": action, "from_id": current, "to_id": -1 if ended else next_id})
				var line: String = "%s [%s] at %s: %s" % [GameTypes.op_id_name(op_type), GameTypes.op_symbol(op_type), pos_text(op_pos), action]
				if next_id != current:
					line += ", #%d became #%d" % [current, next_id]
				elif ended:
					line += ", #%d is gone" % current
					fate = "removed (%s) by the %s at %s" % [action, GameTypes.op_id_name(op_type), pos_text(op_pos)]
				var snapshot: Dictionary = _output_snapshot(event, next_id)
				if not snapshot.is_empty():
					var out_type: int = snapshot["type"]
					var out_state: int = snapshot["state"]
					var out_dir: Vector2i = snapshot["dir"]
					line += " -> %s d%d %s moving %s" % [GameTypes.particle_type_key(out_type), snapshot["density"],
						GameTypes.state_abbreviation(out_state), GameTypes.dir_name(out_dir)]
				lines.append(line)
			&"collect":
				if event["id"] != current:
					continue
				var collect_pos: Vector2i = event["pos"]
				_add_cell(cells, collect_pos)
				fate = "collected by collector %d at %s, %d points" % [event["zone_index"], pos_text(collect_pos), event["points"]]
				lines.append("#%d %s" % [current, fate])
			&"lost":
				if event["id"] != current:
					continue
				var lost_pos: Vector2i = event["pos"]
				_add_cell(cells, lost_pos)
				fate = "lost at %s (%s)" % [pos_text(lost_pos), str(event["reason"])]
				lines.append("#%d %s" % [current, fate])
	var end: Vector2i = cells[cells.size() - 1] if not cells.is_empty() else Vector2i.ZERO
	return {
		"ok": true, "id": id, "turn": result.turn, "chain": chain, "cells": cells, "stops": stops,
		"end": end, "fate": fate, "log": lines,
	}


## A particle_track() Dictionary as text for the console.
static func track_text(track: Dictionary) -> String:
	var ok: bool = track.get("ok", false)
	if not ok:
		return str(track.get("error", "nothing tracked"))
	var chain: Array = track["chain"]
	var names: PackedStringArray = PackedStringArray()
	for member: Variant in chain:
		names.append("#%s" % str(member))
	var turn: int = track["turn"]
	var id: int = track["id"]
	var head: String = "tracking #%d in turn %d" % [id, turn + 1]
	if chain.size() > 1:
		head += " (lineage %s)" % " > ".join(names)
	var lines: PackedStringArray = PackedStringArray([head])
	var cells: Array = track["cells"]
	lines.append("  path: %s" % _path_text(cells))
	var events_text: PackedStringArray = track["log"]
	for line: String in events_text:
		lines.append("  %s" % line)
	lines.append("  end: %s" % str(track["fate"]))
	return "\n".join(lines)


## The particle a click on `pos` means. `live_ids` are the particles the
## board shows on the cell right now (during a replay); without them, the
## particles of `result` that passed the cell count. Clicking again while
## `current` is one of them moves on to the next, so repeated clicks cycle
## through everything on the cell. -1 when nothing was there.
static func pick_particle_at(result: TurnResult, pos: Vector2i, live_ids: Array[int] = [], current: int = -1) -> int:
	var candidates: Array[int] = live_ids.duplicate()
	if candidates.is_empty():
		candidates = _visits(result, pos)
	if candidates.is_empty():
		return -1
	candidates.sort()
	var at: int = candidates.find(current)
	if at < 0:
		return candidates[0]
	return candidates[(at + 1) % candidates.size()]


static func _add_cell(cells: Array[Vector2i], cell: Vector2i) -> void:
	if cells.is_empty() or cells[cells.size() - 1] != cell:
		cells.append(cell)


## Index of the event that created `id` (its spawn, or the operate event
## whose outputs list it as a new particle), or -1.
static func _creation_index(events: Array[Dictionary], id: int) -> int:
	for index: int in events.size():
		var event: Dictionary = events[index]
		var kind: StringName = event["t"]
		if kind == &"spawn" and event["id"] == id:
			return index
		if kind == &"operate":
			var inputs: Array = event["inputs"]
			if inputs.has(id):
				continue
			if not _output_snapshot(event, id).is_empty():
				return index
	return -1


## The particle `id` was made from, or -1 (spawned, or not found).
static func _parent_of(events: Array[Dictionary], id: int) -> int:
	var index: int = _creation_index(events, id)
	if index < 0:
		return -1
	var event: Dictionary = events[index]
	var kind: StringName = event["t"]
	if kind != &"operate":
		return -1
	var best: int = -1
	var actions: Array = event.get("actions", [])
	for action: Dictionary in actions:
		var outputs: Array = action.get("outputs", [])
		if not outputs.has(id):
			continue
		var inputs: Array = action.get("inputs", [])
		for input_id: int in inputs:
			if best < 0 or input_id < best:
				best = input_id
	if best < 0:
		var all_inputs: Array = event["inputs"]
		for input_id: int in all_inputs:
			if best < 0 or input_id < best:
				best = input_id
	return best


## What `id` became when an operator removed it (the lowest new output id of
## that action), or -1 when it was never removed or nothing came out.
static func _child_of(events: Array[Dictionary], id: int) -> int:
	for event: Dictionary in events:
		var kind: StringName = event["t"]
		if kind != &"operate":
			continue
		var removed: Array = event["removed"]
		if not removed.has(id):
			continue
		var best: int = -1
		var actions: Array = event.get("actions", [])
		for action: Dictionary in actions:
			var inputs: Array = action.get("inputs", [])
			if not inputs.has(id):
				continue
			var outputs: Array = action.get("outputs", [])
			for output_id: int in outputs:
				if output_id != id and (best < 0 or output_id < best):
					best = output_id
		return best
	return -1


## The action kind an operate event applied to particle `id`.
static func _action_kind_for(event: Dictionary, id: int) -> StringName:
	var fallback: StringName = event["kind"]
	var actions: Array = event.get("actions", [])
	for action: Dictionary in actions:
		var inputs: Array = action.get("inputs", [])
		if inputs.has(id):
			return StringName(str(action.get("kind", fallback)))
	return fallback


## The output snapshot of particle `id` in an operate event, or {}.
static func _output_snapshot(event: Dictionary, id: int) -> Dictionary:
	var outputs: Array = event["outputs"]
	for snapshot: Dictionary in outputs:
		if snapshot["id"] == id:
			return snapshot
	return {}


## Saved stars and best scores.
static func stars_text(save: Node) -> String:
	if not _has(save, &"get_stars"):
		return "stars: no SaveManager"
	var lines: PackedStringArray = PackedStringArray()
	var total: int = 0
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var stars: int = _save_int(save, &"get_stars", number)
		var best: int = _save_int(save, &"get_best_score", number) if save.has_method(&"get_best_score") else 0
		total += stars
		if stars > 0 or best > 0:
			lines.append("  level %d: %d star%s, best %d" % [number, stars, "" if stars == 1 else "s", best])
	var head: String = "%d of %d stars" % [total, GameTypes.LEVEL_COUNT * 3]
	if &"unlock_all" in save and save.get(&"unlock_all") == true:
		head += "; every level unlocked for this run"
	elif save.has_method(&"highest_unlocked"):
		head += "; highest unlocked level %d" % _save_int(save, &"highest_unlocked")
	if lines.is_empty():
		return "%s; nothing played yet" % head
	return "%s\n%s" % [head, "\n".join(lines)]


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

static func _kind_name(kind: int) -> String:
	if kind < 0 or kind >= GameTypes.CELL_KIND_NAMES.size():
		return "?"
	return GameTypes.CELL_KIND_NAMES[kind]


static func _outside_text(session: GameSession, pos: Vector2i) -> String:
	var size: Vector2i = session.grid.size
	return "%s is outside the %dx%d grid (x 0-%d, y 0-%d)" % [pos_text(pos), size.x, size.y, size.x - 1, size.y - 1]


## Ids of the particles of `result` that were on `pos` at some point.
static func _visits(result: TurnResult, pos: Vector2i) -> Array[int]:
	var ids: Array[int] = []
	if result == null:
		return ids
	var paths: Dictionary = result.particle_paths()
	var keys: Array = paths.keys()
	keys.sort()
	for id: Variant in keys:
		var trail: Array = paths[id]
		if trail.has(pos) and id is int:
			var particle_id: int = id
			ids.append(particle_id)
	return ids


## A path reduced to the cells where the particle appeared, turned or stopped.
static func _path_text(trail: Array) -> String:
	var corners: PackedStringArray = PackedStringArray()
	var count: int = trail.size()
	for i: int in count:
		var here: Vector2i = trail[i]
		if i > 0 and i < count - 1:
			var before: Vector2i = trail[i - 1]
			var after: Vector2i = trail[i + 1]
			if (here - before).sign() == (after - here).sign():
				continue
		corners.append(pos_text(here))
	return " > ".join(corners)


## One entry of get_cell_info()["particles"] as text.
static func _particle_text(particle: Variant) -> String:
	if not (particle is Dictionary):
		return str(particle)
	var data: Dictionary = particle
	var description: String = str(data.get("description", ""))
	var id_text: String = "#%s" % str(data.get("id", "?"))
	if not description.is_empty():
		return "%s %s" % [id_text, description]
	var type_value: Variant = data.get("type", -1)
	var type_text: String = "?"
	if type_value is int:
		var type: int = type_value
		type_text = GameTypes.particle_type_key(type)
	return "%s %s density %s" % [id_text, type_text, str(data.get("density", "?"))]


static func _has(node: Node, method: StringName) -> bool:
	return node != null and is_instance_valid(node) and node.has_method(method)


static func _save_int(save: Node, method: StringName, argument: int = -1) -> int:
	var value: Variant = save.call(method) if argument < 0 else save.call(method, argument)
	if value is int:
		var number: int = value
		return number
	return 0


static func _board(ctx: Context) -> Node:
	if ctx.board != null and is_instance_valid(ctx.board):
		return ctx.board
	return null


static func _board_has(ctx: Context, method: StringName) -> bool:
	return _has(_board(ctx), method)


static func _board_call(ctx: Context, method: StringName, arguments: Array = []) -> Variant:
	if not _board_has(ctx, method):
		return null
	return ctx.board.callv(method, arguments)


static func _is_replaying(ctx: Context) -> bool:
	var answer: Variant = _board_call(ctx, &"is_replaying")
	return answer is bool and answer


static func _refresh_board(ctx: Context) -> void:
	_board_call(ctx, &"refresh_from_session")


## Gets the session into the plan phase so operators can be changed: a
## running replay is finished first. Returns "" or why it is not possible.
static func _ensure_plan(ctx: Context) -> String:
	var session: GameSession = ctx.session
	if session.is_finished:
		return LEVEL_OVER
	if _is_replaying(ctx):
		_board_call(ctx, &"skip_replay")
		if session.is_finished:
			return LEVEL_OVER
	if session.phase == GameSession.PHASE_RESOLVED:
		session.begin_plan()
	if session.phase != GameSession.PHASE_PLAN:
		return "operators are locked right now"
	return ""


## Emits GameEvents.navigate. False when there is no GameEvents.
static func _navigate(ctx: Context, screen: StringName, params: Dictionary) -> bool:
	if ctx.events == null or not is_instance_valid(ctx.events) or not ctx.events.has_signal(&"navigate"):
		return false
	ctx.events.emit_signal(&"navigate", screen, params)
	return true
