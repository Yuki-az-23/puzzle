extends "res://tests/test_base.gd"
## The names the player reads (spec 15.20): Equilibrium; Kin, Tide, Echo,
## Prism; Basis and Overlord. The working names (The Operator Matrix; Adder,
## Subtractor, Multiplier, Divider; stasis, overload) stay as internal ids
## only, and this file fails when one of them reaches a player text:
## - the Names table itself and every function that gives a display name;
## - every text field of every level file (name, intro, hint, and each
##   tutorial caption), read from the raw JSON so a new text key is not missed;
## - every sentence written in the game's scripts (src/, without the debug
##   tools and the level-file validators, whose messages are for the level
##   author and name the file keys).
## It also pins what must NOT change: the level-file keys and the outcome ids.

const Names := preload("res://src/systems/names.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const OperatorFactory := preload("res://src/operators/operator_factory.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")

## The working names, whole words, any case.
const OLD_WORDS: Array[String] = [
	"adder", "adders", "subtractor", "subtractors", "multiplier", "multipliers",
	"divider", "dividers", "overload", "overloads", "overloaded", "stasis",
	"operator matrix",
]
## Level-file keys whose value is a text the player reads.
const LEVEL_TEXT_KEYS: Array[String] = ["name", "intro", "hint", "caption"]
## Level-file keys whose value is an id, never a text.
const LEVEL_ID_KEYS: Array[String] = [
	"id", "type", "direction", "accepts", "dir", "cue", "op", "required_combos", "point",
]
## Scripts whose sentences are not for the player: the debug tools speak the
## internal ids, and the level-file validators name the file keys to the
## level's author.
const SOURCE_EXEMPT: Array[String] = [
	"res://src/debug/", "res://src/levels/level_data.gd", "res://src/levels/tutorial_data.gd",
]
## In a script the lower-case "multiplier" is the common noun of the score
## ("combo multiplier 3"), so there only the capitalised name counts.
const SOURCE_CASE_SENSITIVE: Array[String] = ["Multiplier", "Multipliers"]


## The working names found in `text` as whole words (any case), "" if none.
static func old_words_in(text: String) -> String:
	var found: PackedStringArray = PackedStringArray()
	var lower: String = text.to_lower()
	for word: String in OLD_WORDS:
		var from: int = 0
		while true:
			var at: int = lower.find(word, from)
			if at < 0:
				break
			var before: String = lower.substr(at - 1, 1) if at > 0 else " "
			var after: String = lower.substr(at + word.length(), 1)
			if not _is_word_char(before) and not _is_word_char(after):
				found.append(word)
				break
			from = at + 1
	return ", ".join(found)


static func _is_word_char(c: String) -> bool:
	if c.is_empty():
		return false
	var code: int = c.unicode_at(0)
	return (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or c == "_"


func _expect_clean(text: String, where: String) -> void:
	var found: String = old_words_in(text)
	assert_true(found.is_empty(), "%s uses a working name (%s): %s" % [where, found, text])


# ----------------------------------------------------------------------------
# The check itself
# ----------------------------------------------------------------------------

func test_the_scan_finds_whole_words_in_any_case() -> void:
	assert_eq(old_words_in("An Adder [+] turns them"), "adder")
	assert_eq(old_words_in("too much chaos OVERLOADS the grid"), "overloads")
	assert_eq(old_words_in("The Operator  Matrix"), "", "two spaces: not the title")
	assert_eq(old_words_in("Welcome to The Operator Matrix."), "operator matrix")
	assert_eq(old_words_in("Stasis. Chaos fell"), "stasis")
	assert_eq(old_words_in("fewer Subtractors, more Dividers"), "subtractors, dividers")
	assert_eq(old_words_in("A ladder, a homeostasis and a subdivider"), "", "only whole words")
	assert_eq(old_words_in("Kin [+], then Tide [-]: Echo, Prism, Basis, Overlord"), "")


# ----------------------------------------------------------------------------
# The one table
# ----------------------------------------------------------------------------

func test_names_table() -> void:
	assert_eq(Names.GAME_TITLE, "Equilibrium")
	assert_eq(Names.GAME_SUBTITLE, "Quantum Equilibrium State of Notion")
	assert_eq(Names.OPERATORS, ["Kin", "Tide", "Echo", "Prism"] as Array[String])
	assert_eq(Names.BASIS, "Basis")
	assert_eq(Names.OVERLORD, "Overlord")
	assert_eq(Names.EQUILIBRIUM, "Equilibrium")
	assert_eq(Names.OPERATORS.size(), GameTypes.OP_TYPE_COUNT)
	assert_eq(Names.OPERATOR_SIGNS, GameTypes.OP_SYMBOLS, "the signs are the game's symbols")
	assert_eq(Names.operator(ADDER), "Kin")
	assert_eq(Names.signed(SUBTRACTOR), "Tide [-]")
	assert_eq(Names.spoken(ADDER), "Kin, plus")
	assert_eq(Names.spoken(SUBTRACTOR), "Tide, minus")
	assert_eq(Names.spoken(MULTIPLIER), "Echo, times")
	assert_eq(Names.spoken(DIVIDER), "Prism, divide")
	assert_eq(Names.with_article(ADDER), "a Kin")
	assert_eq(Names.with_article(MULTIPLIER), "an Echo")
	assert_eq(Names.signed_with_article(DIVIDER), "a Prism [/]")
	assert_eq(Names.plural(ADDER), "Kin")
	assert_eq(Names.signed_plural(MULTIPLIER), "Echoes [*]")
	for bad: int in [-1, 4, 99]:
		assert_eq(Names.operator(bad), "?")
		assert_eq(Names.plural(bad), "?")
		assert_eq(Names.spoken(bad), "?")
		assert_eq(Names.sign_of(bad), "?")


func test_names_are_capitalised_and_never_a_working_name() -> void:
	var texts: PackedStringArray = PackedStringArray([
		Names.GAME_TITLE, Names.GAME_SUBTITLE, Names.BASIS, Names.OVERLORD, Names.EQUILIBRIUM,
		Names.ENDING_BASIS, Names.ENDING_OVERLORD,
	])
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var name_text: String = Names.operator(op_type)
		assert_eq(name_text.substr(0, 1), name_text.substr(0, 1).to_upper(), "%s is a name" % name_text)
		texts.append_array([
			name_text, Names.plural(op_type), Names.signed(op_type), Names.signed_plural(op_type),
			Names.spoken(op_type), Names.with_article(op_type), Names.signed_with_article(op_type),
		])
	for text: String in texts:
		_expect_clean(text, "Names")
	assert_true(Names.ENDING_OVERLORD.contains(Names.OVERLORD) and Names.ENDING_BASIS.contains(Names.BASIS))


func test_internal_ids_keep_the_working_names() -> void:
	# Level files, saves and the debug console depend on these.
	assert_eq(GameTypes.OP_TYPE_KEYS, ["adder", "subtractor", "multiplier", "divider"] as Array[String])
	assert_eq(GameTypes.OUTCOME_OVERLOAD, &"overload")
	assert_eq(GameTypes.OUTCOME_STASIS, &"stasis")
	assert_eq(GameTypes.op_type_from_name("adder"), ADDER)
	assert_eq(GameTypes.op_type_from_name("Divider"), DIVIDER)
	assert_eq(GameTypes.op_type_from_name("kin"), -1, "a display name is not an id")
	assert_eq(GameTypes.op_id_name(MULTIPLIER), "Multiplier")
	assert_eq(AttemptAnalysis.KIND_OVERLOAD, "overload")
	assert_eq(AttemptAnalysis.KIND_STASIS, "stasis")
	assert_eq(KeyBindings.SELECT_OPS, [&"select_op_1", &"select_op_2", &"select_op_3", &"select_op_4"] as Array[StringName])


# ----------------------------------------------------------------------------
# The functions that give a display name
# ----------------------------------------------------------------------------

func test_display_name_functions_use_the_table() -> void:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var name_text: String = Names.operator(op_type)
		assert_eq(GameTypes.op_name(op_type), name_text)
		var op: OperatorBase = OperatorFactory.create(op_type, Vector2i(1, 2), RIGHT)
		assert_eq(op.get_display_name(), name_text)
		assert_true(op.describe().begins_with(Names.spoken(op_type)), op.describe())
		_expect_clean(op.describe(), "OperatorBase.describe()")
		assert_eq(KeyBindings.action_name(KeyBindings.SELECT_OPS[op_type]), "Select %s" % Names.signed(op_type))
		assert_true(MissedPattern.sequence_name([op_type]).ends_with(name_text))
		assert_eq(MissedPattern.sequence_words([op_type]), Names.with_article(op_type))
	for action: StringName in KeyBindings.action_ids():
		_expect_clean(KeyBindings.action_name(action), "KeyBindings.action_name(%s)" % action)
	for combo: Dictionary in GameTypes.COMBOS:
		_expect_clean(str(combo["name"]), "combo name")
		_expect_clean(MissedPattern.sequence_name(combo["sequence"]), "MissedPattern.sequence_name()")
		_expect_clean(MissedPattern.sequence_words(combo["sequence"]), "MissedPattern.sequence_words()")
	for kind: String in AttemptAnalysis.KIND_LABELS:
		_expect_clean(str(AttemptAnalysis.KIND_LABELS[kind]), "AttemptAnalysis.KIND_LABELS[%s]" % kind)
	assert_eq(AttemptAnalysis.KIND_LABELS["overload"], Names.OVERLORD)
	assert_eq(AttemptAnalysis.KIND_LABELS["stasis"], Names.BASIS)
	for word: Variant in TutorialDemo.KIND_WORDS.values():
		_expect_clean(str(word), "TutorialDemo.KIND_WORDS")
	for state: String in GameTypes.PARTICLE_STATE_NAMES:
		_expect_clean(state, "particle state name")
	assert_eq(str(ProjectSettings.get_setting("application/config/name")), Names.GAME_TITLE, "the window title")


func test_hints_name_operators_from_the_table() -> void:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var plan: Dictionary = {"top": {
			"kind": HintPlanner.KIND_PLACE, "pos": Vector2i(4, 2), "type": op_type, "dir": RIGHT,
		}}
		var text: String = HintPlanner.describe(plan, HintPlanner.TIER_EXACT)
		assert_eq(text, "Hint: row 3, column 5, %s facing right." % Names.with_article(op_type))
		plan["top"]["kind"] = HintPlanner.KIND_REMOVE
		_expect_clean(HintPlanner.describe(plan, HintPlanner.TIER_EXACT), "HintPlanner.describe()")


# ----------------------------------------------------------------------------
# Every level file
# ----------------------------------------------------------------------------

func _scan_level_value(value: Variant, key: String, where: String, counts: Dictionary) -> void:
	if value is Dictionary:
		var dict: Dictionary = value
		for entry_key: Variant in dict:
			var child_key: String = str(entry_key)
			# Keys starting with "_" are the designer's comments.
			if child_key.begins_with("_"):
				continue
			_scan_level_value(dict[entry_key], child_key, where, counts)
	elif value is Array:
		var list: Array = value
		for item: Variant in list:
			_scan_level_value(item, key, where, counts)
	elif value is String:
		var text: String = value
		if LEVEL_TEXT_KEYS.has(key):
			counts["texts"] = int(counts.get("texts", 0)) + 1
			# "[adder:Kin]": the kind before the colon is an id (it picks the
			# colour); only the words after it are shown.
			var kinds: RegEx = RegEx.create_from_string("\\[[a-z_]+:")
			_expect_clean(kinds.sub(text, "[", true), "%s \"%s\"" % [where, key])
		elif not LEVEL_ID_KEYS.has(key):
			fail("%s: the text key \"%s\" is unknown to this test: add it to LEVEL_TEXT_KEYS or LEVEL_ID_KEYS" % [where, key])


func test_no_level_text_uses_a_working_name() -> void:
	var counts: Dictionary = {}
	var files: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var world: int = (n - 1) / 5 + 1
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [world, n]
		if not FileAccess.file_exists(path):
			continue
		files += 1
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_true(parsed is Dictionary, "%s is a JSON object" % path)
		_scan_level_value(parsed, "", "level %d" % n, counts)
		# The loaded level says the same (the texts the game really shows).
		var level: LevelData = LevelData.load_from_file(path)
		_expect_clean(level.name, "level %d name" % n)
		_expect_clean(level.intro, "level %d intro" % n)
		_expect_clean(level.hint, "level %d hint" % n)
		for step: Variant in level.tutorial.steps:
			_expect_clean(str(step.call(&"plain_caption")), "level %d caption" % n)
	assert_true(files > 0, "level files were read")
	assert_true(int(counts.get("texts", 0)) >= files * 3, "every level has a name, an intro and a hint (%d texts in %d files)" % [int(counts.get("texts", 0)), files])


func test_every_operator_is_introduced_with_its_sign() -> void:
	# A new player learns the sign with the name: the first intro that names
	# an operator writes it as "Kin [+]".
	var introduced: Dictionary[int, bool] = {}
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [(n - 1) / 5 + 1, n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			if introduced.has(op_type):
				continue
			if old_words_in_names(level.intro, Names.operator(op_type)):
				introduced[op_type] = true
				assert_true(level.intro.contains(Names.signed(op_type)),
					"level %d introduces %s with its sign (%s): %s" % [n, Names.operator(op_type), Names.signed(op_type), level.intro])
	assert_eq(introduced.size(), GameTypes.OP_TYPE_COUNT, "every operator is named in an intro")


## True when `text` holds `name_text` as a whole word (case-sensitive).
static func old_words_in_names(text: String, name_text: String) -> bool:
	var from: int = 0
	while true:
		var at: int = text.find(name_text, from)
		if at < 0:
			return false
		var before: String = text.substr(at - 1, 1).to_lower() if at > 0 else " "
		var after: String = text.substr(at + name_text.length(), 1).to_lower()
		if not _is_word_char(before) and not _is_word_char(after):
			return true
		from = at + 1
	return false


# ----------------------------------------------------------------------------
# Every sentence in the game's scripts
# ----------------------------------------------------------------------------

func _scripts_under(dir_path: String, out: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_scripts_under("%s/%s" % [dir_path, sub], out)
	for file: String in dir.get_files():
		if file.ends_with(".gd"):
			out.append("%s/%s" % [dir_path, file])


## The double-quoted string literals of one line of code (comments cut off).
static func string_literals(line: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var current: String = ""
	var inside: bool = false
	var index: int = 0
	while index < line.length():
		var c: String = line[index]
		if inside:
			if c == "\\":
				current += line.substr(index, 2)
				index += 2
				continue
			if c == "\"":
				out.append(current)
				current = ""
				inside = false
			else:
				current += c
		elif c == "\"":
			inside = true
		elif c == "#":
			break
		index += 1
	return out


func test_string_literals_helper() -> void:
	assert_eq(string_literals("\tvar a: String = \"one two\" + b(\"three\") # \"not this\""), PackedStringArray(["one two", "three"]))
	assert_eq(string_literals("## A \"doc\" comment"), PackedStringArray())
	assert_eq(string_literals("x = \"say \\\"hi\\\" now\""), PackedStringArray(["say \\\"hi\\\" now"]))


func test_no_sentence_in_the_scripts_uses_a_working_name() -> void:
	var scripts: PackedStringArray = PackedStringArray()
	_scripts_under("res://src", scripts)
	assert_true(scripts.size() > 50, "the scripts were found (%d)" % scripts.size())
	var sentences: int = 0
	for path: String in scripts:
		var exempt: bool = false
		for prefix: String in SOURCE_EXEMPT:
			if path.begins_with(prefix):
				exempt = true
		if exempt:
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for line_index: int in lines.size():
			for literal: String in string_literals(lines[line_index]):
				# A sentence has a space; an id, a key or a node path has none.
				if not literal.strip_edges().contains(" "):
					continue
				sentences += 1
				var found: PackedStringArray = PackedStringArray()
				for word: String in old_words_in(literal).split(", ", false):
					if word == "multiplier" or word == "multipliers":
						continue
					found.append(word)
				for word: String in SOURCE_CASE_SENSITIVE:
					if old_words_in_names(literal, word):
						found.append(word)
				assert_true(found.is_empty(), "%s:%d writes a working name (%s) in a text: %s" % [
					path, line_index + 1, ", ".join(found), literal])
	assert_true(sentences > 500, "sentences were scanned (%d)" % sentences)
