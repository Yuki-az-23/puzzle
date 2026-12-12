extends "res://tests/test_base.gd"
## Debug console: turning a typed line into a command (DebugCommands.parse).
## No session is involved here; see test_debug_commands.gd for execution.

const DebugCommands := preload("res://src/debug/debug_commands.gd")


func _parse(line: String) -> Dictionary:
	return DebugCommands.parse(line)


func _ok(line: String) -> Dictionary:
	var command: Dictionary = _parse(line)
	var ok: bool = command.get("ok", false)
	if not ok:
		fail("'%s' should parse but gave: %s" % [line, str(command.get("error", ""))])
	return command


## The line is refused, the answer is a readable text, and (for a known
## command) it ends with that command's usage line.
func _bad(line: String, expect_usage_of: String = "") -> String:
	var command: Dictionary = _parse(line)
	var ok: bool = command.get("ok", true)
	assert_false(ok, "'%s' must be refused" % line)
	var error: String = command.get("error", "")
	assert_true(error.length() > 0, "'%s' must explain itself" % line)
	if not expect_usage_of.is_empty():
		assert_true(error.contains("usage: %s" % DebugCommands.usage(expect_usage_of)),
				"'%s' should show the usage of %s, got: %s" % [line, expect_usage_of, error])
	return error


# --- tokenizer ---------------------------------------------------------------

func test_tokenize_splits_on_spaces_commas_and_brackets() -> void:
	assert_eq(DebugCommands.tokenize("spawn red 5 at 3,4"), ["spawn", "red", "5", "at", "3", "4"])
	assert_eq(DebugCommands.tokenize("  SPAWN   Red 5 AT (3, 4)  "), ["spawn", "red", "5", "at", "3", "4"])
	assert_eq(DebugCommands.tokenize("place\tadder\tat [2;2]"), ["place", "adder", "at", "2", "2"])


func test_tokenize_drops_the_prompt_and_comments() -> void:
	assert_eq(DebugCommands.tokenize("] god   -- toggle god mode"), ["god"])
	assert_eq(DebugCommands.tokenize("-- only a comment"), [])
	assert_eq(DebugCommands.tokenize(""), [])
	assert_eq(DebugCommands.tokenize("   "), [])
	# A single dash is the Subtractor symbol, not a comment.
	assert_eq(DebugCommands.tokenize("place - at 1,1"), ["place", "-", "at", "1", "1"])


# --- the ten lines of spec 10.2, exactly as written there ------------------------

func test_spec_spawn() -> void:
	var command: Dictionary = _ok("] spawn red 5 at 3,4      -- spawn red particle density 5 at grid pos")
	assert_eq(command["cmd"], "spawn")
	assert_eq(command["type"], RED)
	assert_eq(command["density"], 5)
	assert_eq(command["pos"], Vector2i(3, 4))
	assert_eq(command["dir"], Vector2i.ZERO, "no direction given")


func test_spec_place() -> void:
	var command: Dictionary = _ok("] place multiplier at 2,2  -- force-place operator")
	assert_eq(command["cmd"], "place")
	assert_eq(command["op"], MULTIPLIER)
	assert_eq(command["pos"], Vector2i(2, 2))
	assert_eq(command["dir"], Vector2i.ZERO)


func test_spec_set_chaos() -> void:
	var command: Dictionary = _ok("] set chaos 80             -- set chaos to 80%")
	assert_eq(command["cmd"], "set")
	assert_eq(command["what"], "chaos")
	assert_near(command["value"], 80.0)


func test_spec_skip() -> void:
	var command: Dictionary = _ok("] skip 3                    -- skip 3 turns ahead")
	assert_eq(command["cmd"], "skip")
	assert_eq(command["count"], 3)


func test_spec_god() -> void:
	var command: Dictionary = _ok("] god                       -- toggle god mode")
	assert_eq(command["cmd"], "god")
	assert_eq(command["mode"], "toggle")


func test_spec_level() -> void:
	var command: Dictionary = _ok("] level 15                  -- jump to level 15")
	assert_eq(command["cmd"], "level")
	assert_eq(command["number"], 15)


func test_spec_speed() -> void:
	var command: Dictionary = _ok("] speed 0.25                -- set cascade speed to 0.25x")
	assert_eq(command["cmd"], "speed")
	assert_near(command["value"], 0.25)


func test_spec_trace() -> void:
	var command: Dictionary = _ok("] trace on                  -- enable particle path tracing")
	assert_eq(command["cmd"], "trace")
	assert_eq(command["mode"], "on")
	assert_eq(_ok("trace off")["mode"], "off")
	assert_eq(_ok("trace")["mode"], "show")


func test_spec_entropy_and_combos() -> void:
	assert_eq(_ok("] entropy                   -- print current entropy values")["cmd"], "entropy")
	assert_eq(_ok("] combos                    -- list all combos triggered this level")["cmd"], "combos")


# --- variants ------------------------------------------------------------------

func test_spawn_variants() -> void:
	var with_dir: Dictionary = _ok("spawn blue 9 at 0,0 down")
	assert_eq(with_dir["type"], BLUE)
	assert_eq(with_dir["density"], 9)
	assert_eq(with_dir["pos"], Vector2i(0, 0))
	assert_eq(with_dir["dir"], DOWN)
	assert_eq(_ok("spawn green 1 2,3")["pos"], Vector2i(2, 3), "'at' is optional")
	assert_eq(_ok("SPAWN Yellow 1 AT (2, 3) LEFT")["dir"], LEFT)
	assert_eq(_ok("spawn yellow 1 at 2 3 up")["dir"], UP)
	assert_eq(_ok("spawn red 1 at -1,99")["pos"], Vector2i(-1, 99), "the grid is checked when the command runs")


func test_place_variants() -> void:
	assert_eq(_ok("place adder at 1,1")["op"], ADDER)
	assert_eq(_ok("place subtractor at 1,1")["op"], SUBTRACTOR)
	assert_eq(_ok("place divider at 1,1")["op"], DIVIDER)
	assert_eq(_ok("place + at 1,1")["op"], ADDER)
	assert_eq(_ok("place - at 1,1")["op"], SUBTRACTOR)
	assert_eq(_ok("place * at 1,1")["op"], MULTIPLIER)
	assert_eq(_ok("place / at 1,1")["op"], DIVIDER)
	assert_eq(_ok("place adder 4,5 up")["dir"], UP)
	assert_eq(_ok("place adder at 4,5 v")["dir"], DOWN)
	assert_eq(_ok("place adder at 4,5 <")["dir"], LEFT)
	assert_eq(_ok("place adder at 4,5 r")["dir"], RIGHT)


func test_parse_dir() -> void:
	assert_eq(DebugCommands.parse_dir("up"), UP)
	assert_eq(DebugCommands.parse_dir("Right"), RIGHT)
	assert_eq(DebugCommands.parse_dir("down"), DOWN)
	assert_eq(DebugCommands.parse_dir("left"), LEFT)
	assert_eq(DebugCommands.parse_dir("sideways"), Vector2i.ZERO)
	assert_eq(DebugCommands.parse_dir(""), Vector2i.ZERO)


func test_set_variants() -> void:
	assert_near(_ok("set chaos 0")["value"], 0.0)
	assert_near(_ok("set chaos 100")["value"], 100.0)
	assert_near(_ok("set chaos 12.5")["value"], 12.5)
	assert_near(_ok("set chaos 80%")["value"], 80.0)
	var order: Dictionary = _ok("set order 30")
	assert_eq(order["what"], "chaos")
	assert_near(order["value"], 70.0, "order 30 is chaos 70")


func test_small_commands() -> void:
	assert_eq(_ok("skip")["count"], 1)
	assert_eq(_ok("skip 99")["count"], 99)
	assert_eq(_ok("god on")["mode"], "on")
	assert_eq(_ok("god off")["mode"], "off")
	assert_eq(_ok("level 1")["number"], 1)
	assert_eq(_ok("level 48")["number"], 48)
	assert_near(_ok("speed 4")["value"], 4.0)
	assert_near(_ok("speed 2x")["value"], 2.0)
	assert_near(_ok("speed .5")["value"], 0.5)
	assert_eq(_ok("win")["stars"], 3)
	assert_eq(_ok("win 1")["stars"], 1)
	assert_true(_ok("unlock")["on"])
	assert_false(_ok("unlock off")["on"])
	assert_eq(_ok("stars")["mode"], "list")
	assert_eq(_ok("stars reset")["mode"], "reset")
	var set_stars: Dictionary = _ok("stars 7 2")
	assert_eq(set_stars["mode"], "set")
	assert_eq(set_stars["level"], 7)
	assert_eq(set_stars["stars"], 2)
	assert_eq(_ok("cell 3,4")["pos"], Vector2i(3, 4))
	assert_eq(_ok("help")["topic"], "")
	assert_eq(_ok("help spawn")["topic"], "spawn")
	for plain: String in ["clear", "status", "grid", "restart"]:
		assert_eq(_ok(plain)["cmd"], plain)


func test_aliases() -> void:
	assert_eq(_ok("?")["cmd"], "help")
	assert_eq(_ok("cls")["cmd"], "clear")
	assert_eq(_ok("lvl 3")["cmd"], "level")
	assert_eq(_ok("godmode")["cmd"], "god")
	assert_eq(_ok("inspect 1,1")["cmd"], "cell")


func test_empty_lines_are_fine() -> void:
	for line: String in ["", "   ", "\t", "]", "-- nothing", "] -- nothing"]:
		var command: Dictionary = _ok(line)
		assert_eq(command["cmd"], "", "'%s' is an empty command" % line)


# --- malformed input -------------------------------------------------------------

func test_malformed_spawn() -> void:
	_bad("spawn", "spawn")
	_bad("spawn red", "spawn")
	_bad("spawn red 5", "spawn")
	_bad("spawn red 5 at", "spawn")
	_bad("spawn red 5 at 3", "spawn")
	_bad("spawn red 5 at a,b", "spawn")
	_bad("spawn red 5 at 3.5,4", "spawn")
	_bad("spawn red five at 3,4", "spawn")
	_bad("spawn 5 red at 3,4", "spawn")
	_bad("spawn red 5 at 3,4 up extra", "spawn")
	assert_true(_bad("spawn purple 5 at 3,4", "spawn").contains("purple"))
	assert_true(_bad("spawn red 0 at 3,4", "spawn").contains("1-9"))
	assert_true(_bad("spawn red 10 at 3,4", "spawn").contains("1-9"))
	assert_true(_bad("spawn red -3 at 3,4", "spawn").contains("1-9"))
	assert_true(_bad("spawn red 5 at 3,4 sideways", "spawn").contains("sideways"))


func test_malformed_place() -> void:
	_bad("place", "place")
	_bad("place adder", "place")
	_bad("place adder at", "place")
	_bad("place adder at 1", "place")
	_bad("place adder at x,y", "place")
	_bad("place at 1,1", "place")
	_bad("place adder at 1,1 right now", "place")
	assert_true(_bad("place wibble at 1,1", "place").contains("wibble"))
	assert_true(_bad("place adder at 1,1 diagonal", "place").contains("diagonal"))


func test_malformed_set() -> void:
	_bad("set", "set")
	_bad("set chaos", "set")
	_bad("set 80", "set")
	_bad("set speed 3", "set")
	_bad("set chaos 80 90", "set")
	_bad("set chaos lots", "set")
	_bad("set chaos nan", "set")
	_bad("set chaos inf", "set")
	assert_true(_bad("set chaos 101", "set").contains("0-100"))
	assert_true(_bad("set chaos -1", "set").contains("0-100"))
	assert_true(_bad("set order 250", "set").contains("0-100"))


func test_malformed_small_commands() -> void:
	_bad("skip x", "skip")
	_bad("skip 0", "skip")
	_bad("skip -2", "skip")
	_bad("skip 100", "skip")
	_bad("skip 1.5", "skip")
	_bad("skip 1 2", "skip")
	_bad("god maybe", "god")
	_bad("god on off", "god")
	_bad("level", "level")
	_bad("level 0", "level")
	_bad("level 49", "level")
	_bad("level two", "level")
	_bad("level 1 2", "level")
	_bad("speed", "speed")
	_bad("speed fast", "speed")
	_bad("speed 0", "speed")
	_bad("speed -1", "speed")
	_bad("speed 1000", "speed")
	_bad("speed nan", "speed")
	_bad("speed inf", "speed")
	_bad("speed 1 2", "speed")
	_bad("trace maybe", "trace")
	_bad("trace on off", "trace")
	_bad("cell", "cell")
	_bad("cell 1", "cell")
	_bad("cell a,b", "cell")
	_bad("cell 1,2 3", "cell")
	_bad("win 0", "win")
	_bad("win 4", "win")
	_bad("win big", "win")
	_bad("unlock maybe", "unlock")
	_bad("stars 1", "stars")
	_bad("stars 0 3", "stars")
	_bad("stars 49 3", "stars")
	_bad("stars 1 4", "stars")
	_bad("stars 1 -1", "stars")
	_bad("stars a b", "stars")
	_bad("help a b", "help")
	_bad("entropy now", "entropy")
	_bad("combos all", "combos")
	_bad("clear everything", "clear")


func test_unknown_commands() -> void:
	var error: String = _bad("frobnicate 1 2 3")
	assert_true(error.contains("unknown command 'frobnicate'"))
	assert_true(error.contains("help"), "points at help")
	assert_true(_bad("spwan red 5 at 3,4").contains("did you mean 'spawn'"))
	assert_true(_bad("combo").contains("did you mean 'combos'"))
	assert_true(_bad("entrop").contains("did you mean 'entropy'"))
	_bad("42")
	_bad("3,4")
	_bad("at")


func test_too_long_line_is_refused() -> void:
	var error: String = _bad("spawn " + "x".repeat(1000))
	assert_true(error.contains("too long"))


func test_junk_never_breaks_the_parser() -> void:
	# Any engine error here fails the test (the runner counts them).
	var junk: Array[String] = [
		",,,,", "((((", "]]]]", ";;;", "----", "- - -", "\n\n", "\t\t", "at at at", "%", "%%%",
		"spawn , , ,", "spawn red 5 at ,", "place , at ,", "set , ,", "skip ,", "level ,",
		"spawn red 99999999999999999999 at 1,1", "spawn red 5 at 99999999999999999999,1",
		"skip 99999999999999999999", "level 99999999999999999999", "speed 1e999", "speed 1e-999",
		"set chaos 1e999", "set chaos 0x10", "speed 0x2", "skip +1", "skip 1e2",
		"spawn red 5 at 3,4 -- up", "spawn éè 5 at 3,4", "place → at 1,1", "help ☃",
		"spawn red 5 at 3,,,,4", "spawn red 5 at (3,4))))", "\"spawn\" 'red'",
		"god god god", "x".repeat(399), " ".repeat(399),
	]
	var answered: int = 0
	for line: String in junk:
		var command: Dictionary = _parse(line)
		if command.has("ok") and command.has("cmd"):
			answered += 1
		var ok: bool = command.get("ok", false)
		if not ok:
			var error: String = command.get("error", "")
			assert_true(error.length() > 0, "'%s' must explain itself" % line)
	assert_eq(answered, junk.size(), "every line gets an answer")


func test_random_junk_never_breaks_the_parser() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260514
	var words: Array[String] = [
		"spawn", "place", "set", "skip", "god", "level", "speed", "trace", "entropy", "combos",
		"help", "clear", "unlock", "stars", "win", "restart", "status", "grid", "cell",
		"red", "blue", "adder", "divider", "+", "-", "*", "/", "at", "chaos", "order", "on", "off",
		"up", "left", "reset", "0", "1", "5", "9", "10", "25", "26", "-1", "3,4", "3,", ",4", "0.25",
		"1e9", "nan", "--", "]", "(", ")", "x", "",
	]
	var answered: int = 0
	for i: int in 600:
		var parts: PackedStringArray = PackedStringArray()
		for j: int in rng.randi_range(0, 7):
			parts.append(words[rng.randi_range(0, words.size() - 1)])
		var command: Dictionary = _parse(" ".join(parts))
		if command.has("ok") and command.has("cmd"):
			answered += 1
	assert_eq(answered, 600)


# --- help ------------------------------------------------------------------------

func test_help_lists_every_command() -> void:
	var text: String = DebugCommands.help_text()
	for command_name: String in DebugCommands.command_names():
		assert_true(text.contains(DebugCommands.usage(command_name)), "help shows the usage of %s" % command_name)
	# The spec 10.2 commands and the extras the task asks for.
	for required: String in ["spawn", "place", "set", "skip", "god", "level", "speed", "trace", "entropy", "combos", "help", "clear", "unlock", "stars", "win"]:
		assert_true(DebugCommands.command_names().has(required), "%s is a command" % required)
		assert_true(DebugCommands.usage(required).begins_with(required))


func test_help_for_one_command() -> void:
	var text: String = DebugCommands.help_text("spawn")
	assert_true(text.begins_with("spawn <type> <density> at <x>,<y> [dir]"))
	assert_true(text.contains("density 1-9"))
	assert_true(DebugCommands.help_text("?").begins_with("help"), "aliases work as topics")
	assert_true(DebugCommands.help_text("nonsense").contains("no command called 'nonsense'"))
	assert_eq(DebugCommands.usage("nonsense"), "")


func test_every_parsed_command_name_is_documented() -> void:
	# A line that parses must name a command the help knows.
	for line: String in ["spawn red 1 at 0,0", "place adder at 0,0", "set chaos 1", "skip", "god", "level 1",
			"speed 1", "trace on", "entropy", "combos", "status", "grid", "cell 0,0", "restart", "win",
			"unlock", "stars", "clear", "help"]:
		var command: Dictionary = _ok(line)
		var command_name: String = command["cmd"]
		assert_ne(DebugCommands.usage(command_name), "", "%s has a usage line" % command_name)


func test_fmt() -> void:
	assert_eq(DebugCommands.fmt(50.0), "50")
	assert_eq(DebugCommands.fmt(0.25), "0.25")
	assert_eq(DebugCommands.fmt(0.5), "0.5")
	assert_eq(DebugCommands.fmt(12.346), "12.35")
	assert_eq(DebugCommands.fmt(-3.0), "-3")
	assert_eq(DebugCommands.fmt(0.0), "0")
	assert_eq(DebugCommands.pos_text(Vector2i(3, 4)), "3,4")
