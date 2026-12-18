extends RefCounted
## Shared enums, constants and lookup tables for Equilibrium (working title:
## The Operator Matrix; the names the player reads live in names.gd, spec 15.20).
##
## Pure data and static helpers: no state, no scene tree. Use it from other
## scripts with:
##     const GameTypes := preload("res://src/systems/game_types.gd")
##     var t: int = GameTypes.ParticleType.RED
## Enum values are plain ints, so they can be stored in typed `int` variables,
## used as array indices into the tables below, and written to event logs.
##
## Languages (spec 15.22): the *_NAMES tables and the combo "name" hold the
## English text (the catalog key). The display helpers (particle_type_name(),
## particle_shape_name(), particle_phrase(), state_name(),
## state_abbreviation(), combo_name(), dir_word(), describe_particle())
## return it in the active language; state_word() gives the lower-case
## form for the middle of a sentence, from the *_KEYS tables, as a key of its
## own (never a translated name lower-cased, which cannot agree in an
## inflected language). The particle names are proper names (spec 15.27):
## particle_type_name() and particle_type_word() both give "Amplitude",
## never translated, and particle_type_key() gives the id ("red"). Code that
## reads a table directly must wrap it: I18n.t(GameTypes.PARTICLE_SHAPE_NAMES[i]).
## Name + shape in a text ("Amplitude circle") always comes from
## particle_phrase(), and a direction in a text from dir_word() (dir_name()
## is the id).

const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")

# ----------------------------------------------------------------------------
# Enums
# ----------------------------------------------------------------------------

## Particle colour category. Order matters: it is the Divider's type cycle
## (red -> blue -> green -> yellow -> red) and the index into the colour tables.
enum ParticleType { RED, BLUE, GREEN, YELLOW }

## Particle state (spec 4.2). Only EXCITED changes behaviour (speed 2) and only
## REFINED changes scoring (points x3).
enum ParticleState { DRIFTING, EXCITED, DENSE, REFINED, FRAGMENTED }

## Operator kinds. The order is the tray order and the index into OP_* tables.
enum OpType { ADDER, SUBTRACTOR, MULTIPLIER, DIVIDER }

## What a grid cell is. Operators may be placed only on EMPTY cells.
enum CellKind { EMPTY, WALL, SOURCE, COLLECTOR }

# ----------------------------------------------------------------------------
# Limits
# ----------------------------------------------------------------------------

const PARTICLE_TYPE_COUNT: int = 4
const OP_TYPE_COUNT: int = 4
const MIN_DENSITY: int = 1
const MAX_DENSITY: int = 9
## Excited particles move this many cells per cascade step; everything else 1.
const EXCITED_SPEED: int = 2
## 15.3: after this many cascade steps every particle still moving is lost.
const MAX_CASCADE_STEPS: int = 200
## Safety cap (not in the spec): if a cascade ever holds more live particles
## than this at the end of a step (only possible with Multiplier loops), all of
## them are lost with reason &"timeout" and the cascade ends.
const MAX_LIVE_PARTICLES: int = 256
const GRID_MIN_SIZE: int = 3
const GRID_MAX_SIZE: int = 16
## 64 levels in 5 worlds of uneven size (spec 15.40, owner 2026-12-12:
## practice levels after every level that teaches something new; first world
## design Part A, 2026-12-17: the first stretch, nine new one-wave boards 2-10,
## before the old levels 2-55, which became 11-64). A world keeps its theme,
## so the sizes follow the ideas: Hum 1-31, Surge 32-44, Feedback 45-50,
## Undertow 51-59, Stillness 60-64.
const WORLD_SIZES: Array[int] = [31, 13, 6, 9, 5]
const LEVEL_COUNT: int = 64
const WORLD_COUNT: int = 5
## The first stretch (first world design Part B) is levels 2 to this one.
const FIRST_STRETCH_LAST: int = 10
## The countdown step (first world design Part A): the first level with a
## wave countdown ("auto_pulse"; levels 1-13 have none). Its wave 1 clock
## starts at the first placement (GameBoard.guide_hold(), WavePacer.HOLD_GUIDE).
const FIRST_COUNTDOWN_LEVEL: int = 14
## Documentation only: what the save version 5 renumbering (first world
## design Part L, SaveManager.RENUMBER_V5) added to every level number from
## 2 on (old 2-55 became 11-64). Code asks FIRST_STRETCH_LAST, never this.
const LEVEL_OFFSET_V5: int = 9
## Largest stack a source may emit in one turn (level validation).
const MAX_WAVE_COUNT: int = 20
## Most turns a level may have (level validation; keeps a typo such as
## "turns": 1e9 from freezing the loader).
const MAX_TURNS: int = 99

# ----------------------------------------------------------------------------
# Scoring (15.5)
# ----------------------------------------------------------------------------

## Points per density unit of a collected particle.
const POINTS_PER_DENSITY: int = 10
## Collected Refined particles score this many times the base points.
const REFINED_MULTIPLIER: int = 3
## Bonus for a perfect turn.
const PERFECT_TURN_BONUS: int = 100
## End-of-level bonus (wins only) per operator still in stock when the last
## turn is resolved, i.e. not on the board at the final pulse.
const UNUSED_OPERATOR_BONUS: int = 50
## End-of-level bonus when chaos ends within NEAR_MISS_MARGIN of an equilibrium edge.
const NEAR_MISS_BONUS: int = 200
const NEAR_MISS_MARGIN: float = 5.0

# ----------------------------------------------------------------------------
# Observer state (first world: judged exactly)
# ----------------------------------------------------------------------------

## An Observer has received less than it needs.
const ZONE_SHORT: StringName = &"short"
## An Observer has received exactly what it needs.
const ZONE_EXACT: StringName = &"exact"
## An Observer has received more than it needs; the try cannot be won.
const ZONE_OVER: StringName = &"over"


## The state of an Observer that has `delivered` density units against `need`.
static func zone_state(delivered: int, need: int) -> StringName:
	if delivered < need:
		return ZONE_SHORT
	if delivered == need:
		return ZONE_EXACT
	return ZONE_OVER


# ----------------------------------------------------------------------------
# Waiting Observers (15.29)
# ----------------------------------------------------------------------------

## Most waiting marks a waiting Observer can hold at once.
const WAITING_CAP: int = 3
## Care points: added to the turn's points for each waiting mark that goes
## away when the Observer is fed (the points a mark cost come back).
const CARE_POINTS: int = 50

# ----------------------------------------------------------------------------
# Entropy (15.6)
# ----------------------------------------------------------------------------

const CHAOS_MIN: float = 0.0
const CHAOS_MAX: float = 100.0
const DEFAULT_CHAOS_START: float = 50.0
const DEFAULT_EQUILIBRIUM_MIN: float = 30.0
const DEFAULT_EQUILIBRIUM_MAX: float = 70.0
const DEFAULT_OVERLOAD_THRESHOLD: float = 95.0
const DEFAULT_STAGNATION_THRESHOLD: float = 5.0

## Entropy weight keys. These exact strings are also the keys of
## `entropy.weights` in level files and of OperatorBase.Result.entropy_events.
const W_EMIT: StringName = &"emit"
const W_COLLECT: StringName = &"collect"
const W_LOST: StringName = &"lost"
const W_ADDER_ABSORB: StringName = &"adder_absorb"
const W_SUBTRACTOR_SHATTER: StringName = &"subtractor_shatter"
const W_SUBTRACTOR_REFINE: StringName = &"subtractor_refine"
const W_SUBTRACTOR_COLLAPSE: StringName = &"subtractor_collapse"
const W_MULTIPLIER_EXTRA: StringName = &"multiplier_extra"
const W_DIVIDER_EXTRA: StringName = &"divider_extra"

## Chaos change per event (15.6). A level may override any of these.
const DEFAULT_ENTROPY_WEIGHTS: Dictionary = {
	&"emit": 3.0,
	&"collect": -2.0,
	&"lost": 2.0,
	&"adder_absorb": -2.0,
	&"subtractor_shatter": -3.0,
	&"subtractor_refine": -2.0,
	&"subtractor_collapse": -6.0,
	&"multiplier_extra": 4.0,
	&"divider_extra": 3.0,
}

# ----------------------------------------------------------------------------
# Operator action kinds, loss reasons, outcomes
# ----------------------------------------------------------------------------

const KIND_PASS: StringName = &"pass"
const KIND_MERGE: StringName = &"merge"
const KIND_SHATTER: StringName = &"shatter"
const KIND_REFINE: StringName = &"refine"
const KIND_COLLAPSE: StringName = &"collapse"
const KIND_DUPLICATE: StringName = &"duplicate"
const KIND_FRAGMENT: StringName = &"fragment"

const LOST_EXIT: StringName = &"exit"
const LOST_WALL: StringName = &"wall"
const LOST_REJECTED: StringName = &"rejected"
const LOST_TIMEOUT: StringName = &"timeout"

const OUTCOME_NONE: StringName = &""
const OUTCOME_WIN: StringName = &"win"
const OUTCOME_OVERLOAD: StringName = &"overload"
const OUTCOME_STASIS: StringName = &"stasis"
const OUTCOME_INCOMPLETE: StringName = &"incomplete"


## True when a turn is celebrated (PERFECT WAVE words, flood, chord): it is
## perfect and does not end the try without a win. The one rule the board and
## the AudioManager both ask.
static func celebrates(perfect: bool, outcome: StringName) -> bool:
	return perfect and (outcome == OUTCOME_NONE or outcome == OUTCOME_WIN)

# ----------------------------------------------------------------------------
# Name / symbol / colour tables (spec 8.1, 14.3). Arrays are indexed by enum.
# ----------------------------------------------------------------------------

## Level-file keys for particle types.
const PARTICLE_TYPE_KEYS: Array[String] = ["red", "blue", "green", "yellow"]
## The display names, letters and phrases are in Names (spec 15.27).
## Shape used to tell types apart without colour (14.3).
const PARTICLE_SHAPES: Array[StringName] = [&"circle", &"square", &"triangle", &"diamond"]
const PARTICLE_SHAPE_NAMES: Array[String] = ["circle", "square", "triangle", "diamond"]
## Fill pattern used to tell types apart without colour (14.3).
const PARTICLE_PATTERNS: Array[StringName] = [&"solid", &"hatch", &"dots", &"stripes"]

const PARTICLE_COLORS: Array[Color] = [
	Color("#ef4444"), Color("#3b82f6"), Color("#22c55e"), Color("#eab308"),
]
const PARTICLE_COLORS_DEUTERANOPIA: Array[Color] = [
	Color("#e6a800"), Color("#3b82f6"), Color("#3b82f6"), Color("#eab308"),
]
const PARTICLE_COLORS_PROTANOPIA: Array[Color] = [
	Color("#e6a800"), Color("#3b82f6"), Color("#3b82f6"), Color("#eab308"),
]
## Not in the spec table; chosen to separate along the red/green axis and by
## lightness, since tritanopia confuses blue with green and yellow with pink.
const PARTICLE_COLORS_TRITANOPIA: Array[Color] = [
	Color("#ef4444"), Color("#06b6d4"), Color("#166534"), Color("#f9a8d4"),
]

const PARTICLE_STATE_KEYS: Array[String] = ["drifting", "fast", "dense", "refined", "fragmented"]
const PARTICLE_STATE_NAMES: Array[String] = ["Drifting", "Fast", "Dense", "Refined", "Fragmented"]
## Two-letter labels for reduced-motion mode (14.5).
const PARTICLE_STATE_ABBREVIATIONS: Array[String] = ["Dr", "Fa", "De", "Re", "Fr"]

## Level-file keys for operator types. These working names are the internal
## ids; what the player reads ("Kin", "Tide", "Echo", "Prism") is op_name(),
## which asks Names (spec 15.20).
const OP_TYPE_KEYS: Array[String] = ["adder", "subtractor", "multiplier", "divider"]
## ASCII symbols, also used in combo sequences and traces.
const OP_SYMBOLS: Array[String] = ["+", "-", "*", "/"]
## The operators' flat identifying colours (Kin, Tide, Echo, Prism), read
## everywhere through op_color(): board, tray, tutorial, HUD, result screen,
## title. Spec 15.31 and the look port design section 10, answer 1: the landing
## page's aura colours (`tintOf`: #ff7838, #0fdb9e, #6b78ff, #ff5cad), each
## moved to the nearest value in its hue family that passes test_ui_style
## (contrast, distance from the chrome accents in every colour vision). The
## aura shaders keep the page's own light colours; only these are moved.
## Like the particles, each colour-blind mode has its own set (op_color()'s
## `color_blind_mode`): in that colour vision each operator stays at least
## dE 15 from every particle colour of the mode and from every other operator.
## A value differs from OP_COLORS only where that rule fails: deuteranopia
## Kin and Echo, protanopia Kin and Echo, tritanopia Tide.
const OP_COLORS: Array[Color] = [
	Color("#ff901f"), Color("#13c788"), Color("#5a76fe"), Color("#f64ca0"),
]
const OP_COLORS_DEUTERANOPIA: Array[Color] = [
	Color("#ffa24e"), Color("#13c788"), Color("#998afc"), Color("#f64ca0"),
]
const OP_COLORS_PROTANOPIA: Array[Color] = [
	Color("#ff7851"), Color("#13c788"), Color("#9f99ff"), Color("#f64ca0"),
]
const OP_COLORS_TRITANOPIA: Array[Color] = [
	Color("#ff901f"), Color("#21e4a5"), Color("#5a76fe"), Color("#f64ca0"),
]

const COLOR_BACKGROUND: Color = Color("#0a0a1a")
const COLOR_GRID_LINES: Color = Color("#1a1a3a")
## High contrast mode (14.6).
const COLOR_BACKGROUND_HIGH_CONTRAST: Color = Color("#1a1a1a")
const COLOR_GRID_LINES_HIGH_CONTRAST: Color = Color("#3a3a6a")

const CELL_KIND_NAMES: Array[String] = ["empty", "wall", "source", "collector"]

# ----------------------------------------------------------------------------
# Directions. Grid y grows downwards, so "up" is (0, -1).
# ----------------------------------------------------------------------------

const DIR_UP: Vector2i = Vector2i(0, -1)
const DIR_RIGHT: Vector2i = Vector2i(1, 0)
const DIR_DOWN: Vector2i = Vector2i(0, 1)
const DIR_LEFT: Vector2i = Vector2i(-1, 0)
## The four directions in clockwise order starting from up.
const DIRECTIONS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Level-file keys, same order as DIRECTIONS.
const DIRECTION_KEYS: Array[String] = ["up", "right", "down", "left"]
const DIRECTION_ARROWS: Array[String] = ["^", ">", "v", "<"]
## The directions as words for text (English; dir_word() translates).
const DIRECTION_WORDS: Array[String] = ["up", "right", "down", "left"]

# ----------------------------------------------------------------------------
# Combos (15.4)
# ----------------------------------------------------------------------------

const COMBO_PERFECT_LOOP: StringName = &"perfect_loop"
const COMBO_QUANTUM_COLLAPSE: StringName = &"quantum_collapse"
const COMBO_FRAGMENT_GATHER_RESOLVE: StringName = &"fragment_gather_resolve"
const COMBO_FULL_SPECTRUM: StringName = &"full_spectrum"

## Display name per combo id (English, the catalog key; combo_name() gives
## it in the active language).
const COMBO_NAMES: Dictionary = {
	&"perfect_loop": "Perfect Loop",
	&"quantum_collapse": "Quantum Collapse",
	&"fragment_gather_resolve": "Fragment-Gather-Resolve",
	&"full_spectrum": "Full Spectrum",
}

## Combo table. `sequence` lists OpType values in the order they must have acted
## on a particle. `id` is what level files use in "required_combos"; `name` is
## the English display name (from COMBO_NAMES; event logs carry it).
const COMBOS: Array[Dictionary] = [
	{
		"id": &"perfect_loop", "name": COMBO_NAMES[&"perfect_loop"],
		"sequence": [OpType.ADDER, OpType.SUBTRACTOR],
		"multiplier": 2, "bonus": 50,
	},
	{
		"id": &"quantum_collapse", "name": COMBO_NAMES[&"quantum_collapse"],
		"sequence": [OpType.MULTIPLIER, OpType.SUBTRACTOR],
		"multiplier": 2, "bonus": 75,
	},
	{
		"id": &"fragment_gather_resolve", "name": COMBO_NAMES[&"fragment_gather_resolve"],
		"sequence": [OpType.DIVIDER, OpType.ADDER, OpType.SUBTRACTOR],
		"multiplier": 3, "bonus": 150,
	},
	{
		"id": &"full_spectrum", "name": COMBO_NAMES[&"full_spectrum"],
		"sequence": [OpType.DIVIDER, OpType.ADDER, OpType.MULTIPLIER, OpType.SUBTRACTOR],
		"multiplier": 5, "bonus": 400,
	},
]


# ----------------------------------------------------------------------------
# Direction helpers
# ----------------------------------------------------------------------------

## "up" / "down" / "left" / "right" (any case) -> unit vector.
## Returns Vector2i.ZERO for anything else.
static func dir_from_name(text: String) -> Vector2i:
	var index: int = DIRECTION_KEYS.find(text.strip_edges().to_lower())
	if index < 0:
		return Vector2i.ZERO
	return DIRECTIONS[index]


## Unit vector -> "up" / "right" / "down" / "left"; "" for an invalid vector.
static func dir_name(dir: Vector2i) -> String:
	var index: int = DIRECTIONS.find(dir)
	if index < 0:
		return ""
	return DIRECTION_KEYS[index]


## Unit vector -> "up" / "right" / "down" / "left" as a word for text, in
## the active language; "" for an invalid vector. Never use it as a key
## (dir_name() is the key).
static func dir_word(dir: Vector2i) -> String:
	var index: int = DIRECTIONS.find(dir)
	if index < 0:
		return ""
	return I18n.t(DIRECTION_WORDS[index])


## Unit vector -> "^" / ">" / "v" / "<"; "?" for an invalid vector.
static func dir_arrow(dir: Vector2i) -> String:
	var index: int = DIRECTIONS.find(dir)
	if index < 0:
		return "?"
	return DIRECTION_ARROWS[index]


## True for one of the four unit directions.
static func is_valid_dir(dir: Vector2i) -> bool:
	return DIRECTIONS.has(dir)


## Next direction clockwise (up -> right -> down -> left -> up).
## An invalid vector returns DIR_RIGHT.
static func rotate_cw(dir: Vector2i) -> Vector2i:
	var index: int = DIRECTIONS.find(dir)
	if index < 0:
		return DIR_RIGHT
	return DIRECTIONS[(index + 1) % 4]


## Next direction counter-clockwise. An invalid vector returns DIR_RIGHT.
static func rotate_ccw(dir: Vector2i) -> Vector2i:
	var index: int = DIRECTIONS.find(dir)
	if index < 0:
		return DIR_RIGHT
	return DIRECTIONS[(index + 3) % 4]


## Rotation in radians for drawing something that points right by default.
static func dir_angle(dir: Vector2i) -> float:
	return Vector2(dir).angle()


# ----------------------------------------------------------------------------
# Particle helpers
# ----------------------------------------------------------------------------

## "red" / "blue" / "green" / "yellow" (any case) -> ParticleType; -1 if unknown.
static func particle_type_from_name(text: String) -> int:
	return PARTICLE_TYPE_KEYS.find(text.strip_edges().to_lower())


## ParticleType -> level-file key ("red"); "" if out of range.
static func particle_type_key(type: int) -> String:
	if type < 0 or type >= PARTICLE_TYPE_COUNT:
		return ""
	return PARTICLE_TYPE_KEYS[type]


## ParticleType -> display name ("Amplitude"); "?" if out of range. A
## proper name: never translated (Names).
static func particle_type_name(type: int) -> String:
	return Names.particle(type)


## ParticleType -> its short label ("A" for Amplitude, "F", "R", "D"); "?" if
## out of range. Same in every language.
static func particle_type_letter(type: int) -> String:
	return Names.particle_letter(type)


## ParticleType -> the name for the middle of a sentence. A proper name is
## capitalised there too, so this is particle_type_name().
static func particle_type_word(type: int) -> String:
	return Names.particle(type)


## ParticleType -> shape name for text ("circle"); "?" if out of range.
static func particle_shape_name(type: int) -> String:
	if type < 0 or type >= PARTICLE_TYPE_COUNT:
		return "?"
	return I18n.t(PARTICLE_SHAPE_NAMES[type])


## The particle's name and shape as one phrase for text ("Amplitude
## circle"), in the active language (Names.particle_phrase()). An
## out-of-range type gives "? circle".
static func particle_phrase(type: int) -> String:
	return Names.particle_phrase(type)


## Next type in the Divider cycle red -> blue -> green -> yellow -> red.
static func next_particle_type(type: int) -> int:
	return posmod(type + 1, PARTICLE_TYPE_COUNT)


## Particle colour for the given SettingsManager.color_blind_mode
## (&"off", &"deuteranopia", &"protanopia", &"tritanopia").
static func particle_color(type: int, color_blind_mode: StringName = &"off") -> Color:
	var index: int = clampi(type, 0, PARTICLE_TYPE_COUNT - 1)
	match color_blind_mode:
		&"deuteranopia":
			return PARTICLE_COLORS_DEUTERANOPIA[index]
		&"protanopia":
			return PARTICLE_COLORS_PROTANOPIA[index]
		&"tritanopia":
			return PARTICLE_COLORS_TRITANOPIA[index]
	return PARTICLE_COLORS[index]


## ParticleType -> shape id (&"circle", &"square", &"triangle", &"diamond").
static func particle_shape(type: int) -> StringName:
	return PARTICLE_SHAPES[clampi(type, 0, PARTICLE_TYPE_COUNT - 1)]


## ParticleType -> pattern id (&"solid", &"hatch", &"dots", &"stripes").
static func particle_pattern(type: int) -> StringName:
	return PARTICLE_PATTERNS[clampi(type, 0, PARTICLE_TYPE_COUNT - 1)]


## ParticleState -> the state word for the middle of a sentence
## ("refined"), in the active language; "?" if out of range.
static func state_word(state: int) -> String:
	if state < 0 or state >= PARTICLE_STATE_KEYS.size():
		return "?"
	return I18n.t(PARTICLE_STATE_KEYS[state])


## ParticleState -> display name ("Refined"); "?" if out of range.
static func state_name(state: int) -> String:
	if state < 0 or state >= PARTICLE_STATE_NAMES.size():
		return "?"
	return I18n.t(PARTICLE_STATE_NAMES[state])


## ParticleState -> two-letter abbreviation ("Re"); "?" if out of range.
static func state_abbreviation(state: int) -> String:
	if state < 0 or state >= PARTICLE_STATE_ABBREVIATIONS.size():
		return "?"
	return I18n.t(PARTICLE_STATE_ABBREVIATIONS[state])


## Cells moved per cascade step for a particle in the given state.
static func speed_for_state(state: int) -> int:
	return EXCITED_SPEED if state == ParticleState.EXCITED else 1


## Screen-reader description, e.g. "Amplitude circle particle, density 5, drifting".
static func describe_particle(type: int, density: int, state: int) -> String:
	return I18n.t("%s particle, density %d, %s") % [particle_phrase(type), density, state_word(state)]


# ----------------------------------------------------------------------------
# Operator helpers
# ----------------------------------------------------------------------------

## "adder" / "subtractor" / "multiplier" / "divider" (any case), or the symbols
## "+", "-", "*", "/" -> OpType; -1 if unknown.
static func op_type_from_name(text: String) -> int:
	var key: String = text.strip_edges().to_lower()
	var index: int = OP_TYPE_KEYS.find(key)
	if index < 0:
		index = OP_SYMBOLS.find(key)
	return index


## OpType -> level-file key ("adder"); "" if out of range.
static func op_type_key(op_type: int) -> String:
	if op_type < 0 or op_type >= OP_TYPE_COUNT:
		return ""
	return OP_TYPE_KEYS[op_type]


## OpType -> the name the player reads ("Kin"); "?" if out of range. The one
## source is Names; never use it for an id or a node name (op_id_name()).
static func op_name(op_type: int) -> String:
	return Names.operator(op_type)


## OpType -> the working name with a capital ("Adder"), for node names and
## the debug console, which speak the internal ids; "?" if out of range.
static func op_id_name(op_type: int) -> String:
	if op_type < 0 or op_type >= OP_TYPE_COUNT:
		return "?"
	return OP_TYPE_KEYS[op_type].capitalize()


## OpType -> "+", "-", "*", "/"; "?" if out of range.
static func op_symbol(op_type: int) -> String:
	if op_type < 0 or op_type >= OP_TYPE_COUNT:
		return "?"
	return OP_SYMBOLS[op_type]


## OpType -> tile colour (spec 8.1, 15.31) for a colour-blind mode
## (SettingsManager.color_blind_mode; &"off" is normal colour vision). The
## view asks ThemePalette.operator_color(), which passes the player's mode.
static func op_color(op_type: int, color_blind_mode: StringName = &"off") -> Color:
	var index: int = clampi(op_type, 0, OP_TYPE_COUNT - 1)
	match color_blind_mode:
		&"deuteranopia":
			return OP_COLORS_DEUTERANOPIA[index]
		&"protanopia":
			return OP_COLORS_PROTANOPIA[index]
		&"tritanopia":
			return OP_COLORS_TRITANOPIA[index]
	return OP_COLORS[index]


## True for a valid OpType value.
static func is_valid_op_type(op_type: int) -> bool:
	return op_type >= 0 and op_type < OP_TYPE_COUNT


## True for a valid ParticleType value.
static func is_valid_particle_type(type: int) -> bool:
	return type >= 0 and type < PARTICLE_TYPE_COUNT


# ----------------------------------------------------------------------------
# Combo helpers
# ----------------------------------------------------------------------------

## "Perfect Loop", "perfect-loop", "PERFECT_LOOP" -> &"perfect_loop".
## Does not check that the combo exists; see combo_by_id().
static func normalize_combo_id(text: String) -> StringName:
	var key: String = text.strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	return StringName(key)


## Combo table entry for an id, or an empty Dictionary if there is none.
static func combo_by_id(id: StringName) -> Dictionary:
	for combo: Dictionary in COMBOS:
		var combo_id: StringName = combo["id"]
		if combo_id == id:
			return combo
	return {}


## Display name for a combo id ("Perfect Loop") in the active language; the
## id itself if unknown.
static func combo_name(id: StringName) -> String:
	if not COMBO_NAMES.has(id):
		return String(id)
	return I18n.t(str(COMBO_NAMES[id]))


## A combo's display name in the active language from what code holds: a
## combo event or COMBOS entry ({"id", "name"}: the id wins), an id, or the
## English name that event logs and the session's "combos" list carry.
## Anything unknown is returned as it is.
static func combo_title(value: Variant) -> String:
	if value is Dictionary:
		var entry: Dictionary = value
		var entry_id: StringName = StringName(str(entry.get("id", "")))
		if COMBO_NAMES.has(entry_id):
			return combo_name(entry_id)
		return str(entry.get("name", entry.get("id", "")))
	var text: String = str(value)
	if COMBO_NAMES.has(StringName(text)):
		return combo_name(StringName(text))
	for id: StringName in COMBO_NAMES:
		if str(COMBO_NAMES[id]) == text:
			return combo_name(id)
	return text


## The combo whose sequence is the LONGEST suffix of `sequence` (a list of
## OpType values: a particle's history plus the operator acting now).
## Returns the COMBOS entry, or an empty Dictionary when nothing matches.
## Example: [DIVIDER, ADDER, SUBTRACTOR] matches Fragment-Gather-Resolve, not
## the shorter Perfect Loop.
static func match_combo(sequence: PackedInt32Array) -> Dictionary:
	var best: Dictionary = {}
	var best_length: int = 0
	for combo: Dictionary in COMBOS:
		var combo_sequence: Array = combo["sequence"]
		var length: int = combo_sequence.size()
		if length <= best_length or length > sequence.size():
			continue
		var offset: int = sequence.size() - length
		var matches: bool = true
		for i: int in length:
			var expected: int = combo_sequence[i]
			if sequence[offset + i] != expected:
				matches = false
				break
		if matches:
			best = combo
			best_length = length
	return best


## How far `sequence` has progressed towards any combo: the length of the
## longest suffix of `sequence` that is a prefix of some combo sequence.
## Used by the Adder to pick which input's history a merged particle inherits.
static func combo_progress(sequence: PackedInt32Array) -> int:
	var best: int = 0
	for combo: Dictionary in COMBOS:
		var combo_sequence: Array = combo["sequence"]
		var max_length: int = mini(combo_sequence.size(), sequence.size())
		for length: int in range(max_length, best, -1):
			var offset: int = sequence.size() - length
			var matches: bool = true
			for i: int in length:
				var expected: int = combo_sequence[i]
				if sequence[offset + i] != expected:
					matches = false
					break
			if matches:
				best = length
				break
	return best


## Operator history -> "/ + -" (for logs, traces and the debug overlay).
static func chain_to_string(chain: PackedInt32Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op_type: int in chain:
		parts.append(op_symbol(op_type))
	return " ".join(parts)


# ----------------------------------------------------------------------------
# Misc
# ----------------------------------------------------------------------------

## World (1-5) that level number `n` (1-64) belongs to (WORLD_SIZES).
## Numbers below 1 give world 1, numbers past the last level the last world.
static func world_of(level_number: int) -> int:
	var last: int = 0
	for w: int in range(WORLD_SIZES.size()):
		last += WORLD_SIZES[w]
		if level_number <= last:
			return w + 1
	return WORLD_COUNT


## First level number of world `w` (1-5): 1, 32, 45, 51, 60; 0 for other w.
static func first_of_world(w: int) -> int:
	if w < 1 or w > WORLD_SIZES.size():
		return 0
	var first: int = 1
	for i: int in range(w - 1):
		first += WORLD_SIZES[i]
	return first


## Level numbers of world `w` (1-5), in order; empty for other w.
static func levels_of_world(w: int) -> Array[int]:
	var numbers: Array[int] = []
	var first: int = first_of_world(w)
	if first == 0:
		return numbers
	for n: int in range(first, first + WORLD_SIZES[w - 1]):
		numbers.append(n)
	return numbers


## Copy of DEFAULT_ENTROPY_WEIGHTS that is safe to modify.
static func default_entropy_weights() -> Dictionary:
	return DEFAULT_ENTROPY_WEIGHTS.duplicate()
