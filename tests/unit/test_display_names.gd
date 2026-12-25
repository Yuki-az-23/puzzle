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
##   author and name the file keys), and every ONE-WORD text there that is
##   written as a display form (a capital first letter: a heading, a banner,
##   a label), which an id never is;
## - the world names.
## The story names (spec 15.27) are display names too: the particles
## Amplitude, Frequency, Resonance, Decay (letters A, F, R, D), the pieces
## Emitter, Observer, Barrier (and their plurals) and the world headings Hum,
## Surge, Feedback, Undertow, Stillness. The story's old words
## (OLD_STORY_WORDS: the colours, source, collector, wall) fail in the same
## sentences, one-word texts and level texts; the debug tools and the
## level-file validators are exempt there, as for the working names. A level
## text says "type" for a particle type, never "kind" (OLD_GENERIC_WORDS).
## ONE source: no script but names.gd may spell a display name
## (DISPLAY_NAMES: the 15.20 names, the story names and the plurals Tides,
## Echoes, Prisms, Emitters, Observers, Barriers) in a string, debug tools
## included. The match is case-sensitive (also in capitals), except for the
## six piece words, which count in any case ("per emitter"): unlike "decay",
## "feedback" or "tide" they have no common-noun use in a player text.
## The server's ids for what a cell holds (WIRE_IDS) are the one exception,
## in the one script that owns them.
## It also pins what must NOT change: the level-file keys and the outcome ids.

const Names := preload("res://src/systems/names.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const OperatorFactory := preload("res://src/operators/operator_factory.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const LevelManagerScript := preload("res://src/levels/level_manager.gd")
const I18nCatalog := preload("res://tests/i18n_catalog.gd")

## The end of the two long play data texts (Settings, the title's card).
const PLAY_DATA_END: String = "which we publish for anyone to use."

## The working names, whole words, any case.
const OLD_WORDS: Array[String] = [
	"adder", "adders", "subtractor", "subtractors", "multiplier", "multipliers",
	"divider", "dividers", "overload", "overloads", "overloaded", "stasis",
	"operator matrix",
]
## The story's old words (spec 15.27): the particle colours, which are now
## Amplitude, Frequency, Resonance and Decay, and the board pieces, now
## Emitter, Observer and Barrier. Whole words, any case. Internal ids keep
## them (`red`, `source`, `collector`, `wall`); a player text never does.
const OLD_STORY_WORDS: Array[String] = ["red", "reds", "blue", "blues", "green", "greens", "yellow", "yellows",
	"source", "sources", "collector", "collectors", "wall", "walls"]
## The generic word for a particle type is "type", as in the scripts' texts;
## "kind" sounds like the operator name Kin to a screen reader. Level texts
## only (a script's "kind" is mostly an id).
const OLD_GENERIC_WORDS: Array[String] = ["kind", "kinds"]
## Level-file keys whose value is a text the player reads. "level_cue" is the
## level's own top-level "cue" (spec 15.30, a text); a tutorial step's "cue"
## is an id (LEVEL_ID_KEYS), so _scan_level_value() renames the top-level one.
## "cue_timer_off" / "intro_timer_off" are the cue and intro at the timer Off
## (first world fix round 1 of Task 6.3); a step's "timer" (on / off) is an id.
const LEVEL_TEXT_KEYS: Array[String] = ["name", "intro", "hint", "caption", "caption_touch", "alt", "level_cue", "cue_timer_off", "intro_timer_off"]
## Level-file keys whose value is an id, never a text.
const LEVEL_ID_KEYS: Array[String] = [
	"id", "type", "direction", "accepts", "dir", "cue", "op", "required_combos", "point", "stars_by",
	"timer",
]
## Scripts whose sentences are not for the player: the debug tools speak the
## internal ids, and the level-file validators name the file keys to the
## level's author.
const SOURCE_EXEMPT: Array[String] = [
	"res://src/debug/", "res://src/levels/level_data.gd", "res://src/levels/tutorial_data.gd",
	# The folder user:// had under the working name: a name on disk, never shown.
	"res://src/systems/legacy_user_data.gd",
]
## One-word literals that are internal names although they start with a
## capital: path -> the words. GameTypes.OP_ID_NAMES is what the debug
## console prints (spec 15.20: its output keeps the working names).
const ONE_WORD_INTERNAL: Dictionary = {
	"res://src/systems/game_types.gd": ["Adder", "Subtractor", "Multiplier", "Divider"],
}
## Sentences that hold an old story word but are provably never shown:
## path -> the literals, each with a comment saying why.
const INTERNAL_SENTENCES: Dictionary = {
}
## Sentences that name a colour the player sees on the board, not a particle
## type: path -> the literals. The frames of "Retry with notes" (phone audit
## 2026-12-22, rule G7) are status.danger, a red in both contrast modes and
## every vision mode (test_note_marks.gd checks it).
const COLOUR_SENTENCES: Dictionary = {
	"res://src/main/game_board.gd": [
		"Red frame: a note from your last try. Tap it to read it.",
		"Red frame: a note from your last try.",
		"Red frames: notes from your last try. Tap one to read it.",
		"Red frames: notes from your last try.",
		"Red: last try.",
	],
}
## The display names: only names.gd may write them in a string. The plurals
## are listed because a whole-word match of "Emitter" does not see "Emitters".
const DISPLAY_NAMES: Array[String] = ["Kin", "Tide", "Echo", "Prism", "Basis", "Overlord", "Equilibrium",
	"Tides", "Echoes", "Prisms",
	"Amplitude", "Frequency", "Resonance", "Decay", "Emitter", "Observer", "Barrier",
	"Emitters", "Observers", "Barriers",
	"Hum", "Surge", "Feedback", "Undertow", "Stillness"]
## The display names that also count in lower case: the piece words have no
## common-noun use in a player text. The particle, world and operator names
## do ("decay", "feedback", "hum", "echo", "tide" are words and ids).
const PIECE_NAMES_ANY_CASE: Array[String] = ["Emitter", "Emitters", "Observer", "Observers", "Barrier", "Barriers"]
## The one script that spells them.
const NAMES_SCRIPT: String = "res://src/systems/names.gd"
## Ids of the server contract that happen to be piece words (spec 15.28: what
## a cell holds, services/equilibrium-api/src/schemas.js ONS). In the one
## script listed, a string that is exactly such an id, in lower case, is no
## display name. Every other script asks that script's constants.
const WIRE_IDS: Dictionary = {
	"res://src/systems/action_log.gd": ["emitter", "observer", "barrier"],
}
## Words of the working names' arithmetic that a world's name must not carry.
const WORLD_OLD_WORDS: Array[String] = ["addition", "subtraction", "multiplication", "division"]
## In a script the lower-case "multiplier" is the common noun of the score
## ("combo multiplier 3"), so there only the capitalised name counts.
const SOURCE_CASE_SENSITIVE: Array[String] = ["Multiplier", "Multipliers"]


## The words of `words` (by default the working names) found in `text` as
## whole words (any case), "" if none.
static func old_words_in(text: String, words: Array[String] = OLD_WORDS) -> String:
	var found: PackedStringArray = PackedStringArray()
	# Whatever stands between two words (a hyphen, two spaces, a line break)
	# counts as one space, so "Operator-Matrix" is still the old title.
	var separators: RegEx = RegEx.create_from_string("[^a-z0-9_]+")
	var lower: String = separators.sub(text.to_lower(), " ", true)
	for word: String in words:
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


## The story's old words (spec 15.27): a colour or a board piece by its old
## name, where the player reads Amplitude, Emitter, Observer, Barrier.
func _expect_story_clean(text: String, where: String) -> void:
	var found: String = old_words_in(text, OLD_STORY_WORDS)
	assert_true(found.is_empty(), "%s uses an old story word (%s): %s" % [where, found, text])


# ----------------------------------------------------------------------------
# The check itself
# ----------------------------------------------------------------------------

func test_the_scan_finds_whole_words_in_any_case() -> void:
	assert_eq(old_words_in("An Adder [+] turns them"), "adder")
	assert_eq(old_words_in("too much chaos OVERLOADS the grid"), "overloads")
	assert_eq(old_words_in("The Operator  Matrix"), "operator matrix", "two spaces")
	assert_eq(old_words_in("The Operator-Matrix"), "operator matrix", "a hyphen")
	assert_eq(old_words_in("OPERATOR\nMATRIX"), "operator matrix", "a line break")
	assert_eq(old_words_in("Welcome to The Operator Matrix."), "operator matrix")
	assert_eq(old_words_in("Stasis. Chaos fell"), "stasis")
	assert_eq(old_words_in("fewer Subtractors, more Dividers"), "subtractors, dividers")
	assert_eq(old_words_in("A ladder, a homeostasis and a subdivider"), "", "only whole words")
	assert_eq(old_words_in("Kin [+], then Tide [-]: Echo, Prism, Basis, Overlord"), "")
	assert_eq(old_words_in("Hit a wall", OLD_STORY_WORDS), "wall")
	assert_eq(old_words_in("a wallet of redness", OLD_STORY_WORDS), "")
	assert_eq(old_words_in("A Kin steers junk as well as REDS", OLD_STORY_WORDS), "reds", "a plural colour noun")


func test_the_one_source_check_finds_plurals_and_piece_names_in_any_case() -> void:
	assert_true(types_a_name("the Emitters emit", "Emitters"), "a typed plural")
	assert_false(old_words_in_names("the Emitters emit", "Emitter"), "why the plural must be listed")
	assert_true(types_a_name("one per emitter", "Emitter"), "a piece name in lower case")
	assert_true(types_a_name("NO OBSERVERS LEFT", "Observers"), "a piece name in capitals")
	assert_true(types_a_name("two Echoes", "Echoes"))
	assert_true(types_a_name("FEEDBACK", "Feedback"), "a name in capitals")
	assert_false(types_a_name("a slow decay of the hum", "Decay"), "a particle name counts only as a name")
	assert_false(types_a_name("the feedback loop", "Feedback"))
	assert_false(types_a_name("barrier_cells", "Barrier"), "an id is not a word")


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
	assert_eq(Names.PARTICLES, ["Amplitude", "Frequency", "Resonance", "Decay"] as Array[String])
	assert_eq(Names.PARTICLES.size(), GameTypes.PARTICLE_TYPE_COUNT)
	assert_eq(Names.particle(GameTypes.ParticleType.GREEN), "Resonance")
	assert_eq(Names.particle_letter(GameTypes.ParticleType.YELLOW), "D")
	assert_eq(Names.PARTICLE_LETTERS, ["A", "F", "R", "D"] as Array[String])
	for type: int in Names.PARTICLES.size():
		assert_eq(Names.PARTICLE_LETTERS[type], Names.PARTICLES[type].substr(0, 1), "a particle's letter is its name's first letter")
	assert_eq(Names.particle(9), "?")
	assert_eq([Names.EMITTER, Names.OBSERVER, Names.BARRIER], ["Emitter", "Observer", "Barrier"])
	assert_eq([Names.EMITTERS, Names.OBSERVERS, Names.BARRIERS], ["Emitters", "Observers", "Barriers"])
	assert_eq([Names.emitter_initial(), Names.observer_initial()], ["E", "O"])
	assert_eq([Names.emitter_tag(0), Names.observer_tag(1)], ["E1", "O2"])
	assert_eq(Names.WORLDS, ["Hum", "Surge", "Feedback", "Undertow", "Stillness"] as Array[String])
	assert_eq(GameTypes.describe_particle(GameTypes.ParticleType.RED, 5, GameTypes.ParticleState.DRIFTING), "Amplitude circle particle worth 5, drifting")
	assert_eq(Names.OPERATORS.size(), GameTypes.OP_TYPE_COUNT)
	assert_eq(Names.OPERATOR_SIGNS, GameTypes.OP_SYMBOLS, "the signs are the game's symbols")
	assert_eq(Names.operator(ADDER), "Kin")
	assert_eq(Names.signed(SUBTRACTOR), "Tide [-]")
	assert_eq(Names.spoken(ADDER), "Kin, plus")
	assert_eq(Names.spoken(SUBTRACTOR), "Tide, minus")
	assert_eq(Names.spoken(MULTIPLIER), "Echo, times")
	assert_eq(Names.spoken(DIVIDER), "Prism, division")
	assert_eq(Names.gauge_ends(95, 5), "Overlord at 95 and above, Basis at 5 and below.")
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


func test_spoken_text_says_the_signs_in_words() -> void:
	# One scheme for screen readers: the name, then the sign as a word.
	assert_eq(Names.spoken_text("New operator: Tide [-]. It shatters"), "New operator: Tide, minus. It shatters")
	assert_eq(Names.spoken_text("A Kin [+] sends everything"), "A Kin, plus, sends everything")
	assert_eq(Names.spoken_text("Perfect Loop: Kin [+], then Tide [-]."), "Perfect Loop: Kin, plus, then Tide, minus.")
	assert_eq(Names.spoken_text("fewer Echoes [*] and Prisms [/]"), "fewer Echoes, times, and Prisms, division")
	assert_eq(Names.spoken_text("Select Prism [/]"), "Select Prism, division")
	assert_eq(Names.spoken_text("Echo [*] 2 left"), "Echo, times 2 left", "a number is not the sentence going on")
	assert_eq(Names.spoken_text("No operator here [x]."), "No operator here [x].", "other brackets stay")
	assert_eq(Names.spoken_text(""), "")
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		assert_eq(Names.spoken_text(Names.signed(op_type)), Names.spoken(op_type))
		assert_false(Names.spoken_text("Use %s here." % Names.signed_with_article(op_type)).contains("["))
		# The Controls list: written with the sign, named for a screen reader in words.
		var action: StringName = KeyBindings.SELECT_OPS[op_type]
		assert_eq(KeyBindings.action_spoken_name(action), "Select %s" % Names.spoken(op_type))
		assert_eq(KeyBindings.action_spoken_name(action), Names.spoken_text(KeyBindings.action_name(action)))
	assert_eq(KeyBindings.action_spoken_name(KeyBindings.ROTATE), KeyBindings.action_name(KeyBindings.ROTATE))
	assert_eq(KeyBindings.action_spoken_name(&"no_such_action"), "")


func test_required_combos_are_described_in_words() -> void:
	var goals: ComboGoals = ComboGoals.new()
	goals.set_goals([&"perfect_loop", &"fragment_gather_resolve"] as Array[StringName])
	assert_eq(goals.recipe_text(), "Perfect Loop: Kin [+], then Tide [-]. Fragment-Gather-Resolve: Prism [/], then Kin [+], then Tide [-].")
	assert_eq(goals.recipe_spoken(), "Perfect Loop: Kin, plus; then Tide, minus. Fragment-Gather-Resolve: Prism, division; then Kin, plus; then Tide, minus.")
	assert_true(goals.accessibility_description.ends_with(goals.recipe_spoken()), goals.accessibility_description)
	assert_false(goals.accessibility_description.contains("["), "no bracket or bare sign is read out")
	assert_true(goals.tooltip_text.contains("Kin [+]"), "the written tooltip keeps the sign")
	goals.free()


func test_world_names_do_not_carry_the_working_names() -> void:
	var levels: LevelManagerScript = LevelManagerScript.new()
	for world: int in range(1, 6):
		var world_name: String = levels.world_name(world)
		assert_false(world_name.is_empty(), "world %d has a name" % world)
		_expect_clean(world_name, "world %d" % world)
		for word: String in WORLD_OLD_WORDS:
			assert_false(world_name.to_lower().contains(word), "world %d is named after the working name of a piece: %s" % [world, world_name])
	assert_eq(levels.world_name(5), "Stillness")
	assert_ne(levels.world_name(5), Names.EQUILIBRIUM, "world 5 is no longer the band's name")
	levels.free()


func test_level_names_do_not_repeat_a_name_that_means_something_else() -> void:
	# A level's name that IS the game's title or the gauge's band (level 25
	# was "Equilibrium" in world "Equilibrium"), or that uses an operator's
	# name for something that is not the operator ("Flood Tide"), misleads.
	# A level may be named after the operator it introduces (level 11, Echo).
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		assert_ne(level.name, Names.EQUILIBRIUM, "level %d has the name of the game and of its world" % n)
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			if old_words_in_names(level.name, Names.operator(op_type)):
				assert_true(old_words_in_names(level.intro, Names.operator(op_type)),
					"level %d is named '%s' but its intro is not about the %s" % [n, level.name, Names.operator(op_type)])
				assert_eq(level.name, Names.operator(op_type), "level %d: a piece's name in a longer level name reads as something else" % n)


func test_the_gauge_names_are_taught_where_the_gauge_begins() -> void:
	# Overlord and Basis can end a level from the first level with a gauge,
	# so that level's intro names both, and Equilibrium.
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if not level.entropy_enabled:
			continue
		for name_text: String in [Names.OVERLORD, Names.BASIS, Names.EQUILIBRIUM]:
			assert_true(old_words_in_names(level.intro, name_text), "level %d is the first with the gauge; its intro names %s: %s" % [n, name_text, level.intro])
		return
	fail("no level has the gauge")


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
	assert_eq(AttemptAnalysis.observer_text(1), "%s %s" % [Names.OBSERVER, Names.observer_tag(1)], "a note names an Observer as the board tags it")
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
			var scan_key: String = "level_cue" if key.is_empty() and child_key == "cue" else child_key
			_scan_level_value(dict[entry_key], scan_key, where, counts)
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
			var shown: String = kinds.sub(text, "[", true)
			_expect_clean(shown, "%s \"%s\"" % [where, key])
			_expect_story_clean(shown, "%s \"%s\"" % [where, key])
			var generic: String = old_words_in(shown, OLD_GENERIC_WORDS)
			assert_true(generic.is_empty(), "%s \"%s\" says \"%s\" for a particle type; the word is \"type\": %s" % [where, key, generic, text])
		elif not LEVEL_ID_KEYS.has(key):
			fail("%s: the text key \"%s\" is unknown to this test: add it to LEVEL_TEXT_KEYS or LEVEL_ID_KEYS" % [where, key])


func test_no_level_text_uses_a_working_name() -> void:
	var counts: Dictionary = {}
	var files: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var world: int = GameTypes.world_of(n)
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [world, n]
		if not FileAccess.file_exists(path):
			continue
		files += 1
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_true(parsed is Dictionary, "%s is a JSON object" % path)
		_scan_level_value(parsed, "", "level %d" % n, counts)
		# The loaded level says the same (the texts the game really shows).
		var level: LevelData = LevelData.load_from_file(path)
		var loaded: Dictionary[String, String] = {
			"name": level.name, "intro": level.intro, "hint": level.hint, "cue": level.cue,
			"cue at Off": level.cue_for(true), "intro at Off": level.intro_for(true),
		}
		for step: Variant in level.tutorial.steps:
			loaded["caption %d" % (int(step.get(&"index")) + 1)] = str(step.call(&"plain_caption"))
		for what: String in loaded:
			_expect_clean(loaded[what], "level %d %s" % [n, what])
			_expect_story_clean(loaded[what], "level %d %s" % [n, what])
	assert_true(files > 0, "level files were read")
	assert_true(int(counts.get("texts", 0)) >= files * 3, "every level has a name, an intro and a hint (%d texts in %d files)" % [int(counts.get("texts", 0)), files])


func test_note_cycle_is_taught() -> void:
	# Level 54 (the old 17) teaches the Prism's cycle (spec 15.27, A.9): each piece shifts
	# to the next type, Amplitude, Frequency, Resonance, Decay, then back.
	var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_4/level_54.json")
	assert_true(level.is_valid(), str(level.errors))
	var from: int = 0
	for name_text: String in Names.PARTICLES:
		var at: int = level.intro.find(name_text, from)
		assert_true(at >= 0, "level 54's intro names %s after the types before it: %s" % [name_text, level.intro])
		if at >= 0:
			from = at + name_text.length()
	assert_true(level.intro.find(Names.PARTICLES[0], from) >= 0, "level 54's intro returns to %s after %s: %s" % [Names.PARTICLES[0], Names.PARTICLES[-1], level.intro])
	# One word for one thing (audit 2026-12-22, H): "type", as in every other
	# text. "Note" was a second word for it that nothing explained; it stays
	# in two level names (Note Shift, Two Notes Away) and nowhere else.
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var other: LevelData = LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n])
		var texts: PackedStringArray = [other.intro, other.hint, other.cue]
		for step: Variant in other.tutorial.steps:
			texts.append(step.caption)
		for text: String in texts:
			assert_true(old_words_in(text, ["note", "notes", "density", "dense", "cluster", "clusters"]).is_empty(), "level %d says a word nothing explains: %s" % [n, text])


func test_every_operator_is_introduced_with_its_sign() -> void:
	# A new player learns the sign with the name: the first intro that names
	# an operator writes it as "Kin [+]".
	var introduced: Dictionary[int, bool] = {}
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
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


## True when a script's string literal `literal` types the display name
## `name_text`: as written or in capitals, and for the piece words
## (PIECE_NAMES_ANY_CASE) in any case.
static func types_a_name(literal: String, name_text: String) -> bool:
	if old_words_in_names(literal, name_text) or old_words_in_names(literal, name_text.to_upper()):
		return true
	return PIECE_NAMES_ANY_CASE.has(name_text) and old_words_in_names(literal.to_lower(), name_text.to_lower())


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
	var one_words: int = 0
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
				# A sentence has a space. A text of one word is checked too
				# when it is written as a display form (a capital first
				# letter: "Overload", "STASIS"); an id, a key or a node path
				# is lower-case or one CamelCase word ("AdderButton").
				if not literal.strip_edges().contains(" "):
					var internal: Array = ONE_WORD_INTERNAL.get(path, [])
					if not _is_display_word(literal) or internal.has(literal):
						continue
					one_words += 1
					assert_true(old_words_in(literal).is_empty(), "%s:%d writes a working name as a text: \"%s\"" % [path, line_index + 1, literal])
					var story_word: String = old_words_in(literal, OLD_STORY_WORDS)
					assert_true(story_word.is_empty(), "%s:%d writes an old story word (%s) as a text: \"%s\"" % [path, line_index + 1, story_word, literal])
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
				var internal_sentences: Array = INTERNAL_SENTENCES.get(path, []) + COLOUR_SENTENCES.get(path, [])
				if not internal_sentences.has(literal):
					var story: String = old_words_in(literal, OLD_STORY_WORDS)
					assert_true(story.is_empty(), "%s:%d writes an old story word (%s) in a text: %s" % [
						path, line_index + 1, story, literal])
	assert_true(sentences > 500, "sentences were scanned (%d)" % sentences)
	assert_true(one_words > 50, "one-word texts were scanned (%d)" % one_words)


## True for a one-word literal written as a display form: letters only, the
## first one a capital.
static func _is_display_word(literal: String) -> bool:
	var word: String = literal.strip_edges()
	if word.is_empty() or word.substr(0, 1) == word.substr(0, 1).to_lower():
		return false
	for index: int in word.length():
		var c: String = word[index]
		if c.to_lower() == c.to_upper():
			return false
	return true


## What the player puts on the board is a "piece" (phone audit, 2026-12-24):
## no English text calls it an operator, the singular of a counted text
## included (it is in no catalog, so no reader of those sees it). Left: the
## notes in brackets (never shown) and the play data texts, whose words are
## the owner's.
func test_no_english_text_calls_a_piece_an_operator() -> void:
	var found: Dictionary = I18nCatalog.collect()
	var word: RegEx = RegEx.create_from_string("(?i)\\boperators?\\b")
	var note: RegEx = RegEx.create_from_string("\\s*\\([^()]*\\)$")
	var approved: int = 0
	for key: String in (found["texts"] as Dictionary):
		if key.ends_with(PLAY_DATA_END):
			approved += 1
			continue
		assert_null(word.search(note.sub(key, "")), "'%s' (%s) says operator" % [key, found["texts"][key]])
	assert_eq(approved, 2, "the two long play data texts are left out, no other")
	for plural: String in (found["plurals"] as Dictionary):
		for form: String in [plural, str(found["plurals"][plural])]:
			assert_null(word.search(form), "'%s' says operator" % form)


func test_one_word_texts_are_told_from_ids() -> void:
	assert_true(_is_display_word("Overload"))
	assert_true(_is_display_word("STASIS"))
	assert_true(_is_display_word("Adder"))
	assert_false(_is_display_word("overload"), "an id")
	assert_false(_is_display_word("adder_button"))
	assert_false(_is_display_word("Flash/FlashLabel"), "a node path")
	assert_false(_is_display_word(""))
	# A CamelCase node name is one word that is not a working name.
	assert_true(_is_display_word("AdderButton") and old_words_in("AdderButton").is_empty())


func test_only_the_names_table_spells_a_display_name() -> void:
	# Rule "one source": Names.EQUILIBRIUM, never the word typed again. The
	# debug tools and the level-file validators are checked too.
	var scripts: PackedStringArray = PackedStringArray()
	_scripts_under("res://src", scripts)
	var literals: int = 0
	for path: String in scripts:
		if path == NAMES_SCRIPT:
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for line_index: int in lines.size():
			for literal: String in string_literals(lines[line_index]):
				literals += 1
				if WIRE_IDS.has(path) and (WIRE_IDS[path] as Array).has(literal):
					continue
				for name_text: String in DISPLAY_NAMES:
					var typed: bool = types_a_name(literal, name_text)
					assert_false(typed, "%s:%d types the name %s in a string instead of asking Names: %s" % [
						path, line_index + 1, name_text, literal])
	assert_true(literals > 2000, "the scripts' strings were scanned (%d)" % literals)
