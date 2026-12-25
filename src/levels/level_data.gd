extends RefCounted
## One level: parsed and VALIDATED from a level Dictionary / JSON file.
##
##     const LevelData := preload("res://src/levels/level_data.gd")
##     var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_1/level_01.json")
##     if not level.is_valid():
##         print(level.errors)
##
## from_dict() and load_from_file() ALWAYS return an object. Check is_valid()
## (errors is empty) before using it; an invalid level may hold default values.
##
## ============================================================================
## LEVEL FILE FORMAT (JSON)  -  spec 11.4 + 15.8
## ============================================================================
## Files live at res://src/levels/data/world_W/level_NN.json (W = 1-5, NN = 01-64,
## W = GameTypes.world_of(NN): worlds of 31, 13, 6, 9 and 5 levels). Keys
## starting with "_" are ignored (use them for comments; a level number in a
## "_design" text dated before 2026-12-17 is in an older numbering, spec
## 15.40 and first world design Part A: 25 levels, then 48, then 55, now 64). Unknown keys produce a warning, not an error. JSON numbers that
## must be integers may be written as 3 or 3.0.
##
## {
##   "id": "level_07",              optional string, default "level_NN"
##   "number": 7,                   REQUIRED int 1-64
##   "name": "The Perfect Loop",    REQUIRED non-empty string
##   "world": 2,                    optional int 1-5; must equal GameTypes.world_of(number)
##   "intro": "Text shown at level start.",   optional string
##   "hint": "Text shown when the player asks for a hint.",   optional string
##                                  Never write a key name into these two: the
##                                  player can rebind keys (spec 15.9). Write
##                                  "{key:ACTION}" for the key shown for an
##                                  action ("R") or "{keys:ACTION}" for all of
##                                  its keys ("X, Delete or Backspace"), e.g.
##                                  "Press {key:rotate_operator} to turn it."
##                                  ACTION is an id from KeyBindings.ACTIONS
##                                  (src/systems/key_bindings.gd): ui_up,
##                                  ui_down, ui_left, ui_right, ui_accept,
##                                  ui_cancel, select_op_1 .. select_op_4,
##                                  rotate_operator, remove_operator,
##                                  start_pulse, show_hint, restart_level,
##                                  rewind_wave, open_tutorial. The
##                                  board fills the tokens in when it shows the
##                                  text; a token that names no action is a
##                                  warning.
##   "cue": "New: Tide [-].",       optional string (spec 15.30): one line on
##                                  the status line at the start of a level
##                                  that brings something new (tutorials are
##                                  closed by default). At most CUE_MAX_CHARS
##                                  (40) characters and written WITHOUT key
##                                  tokens: the board adds "how to get more"
##                                  itself, with or without the key. Either
##                                  is a warning. Translated like "intro".
##   "cue_timer_off": "New: Pulse sends each wave.",
##                                  optional string, the same rules as "cue"
##                                  (the same warnings): the cue the board
##                                  writes and speaks INSTEAD while the
##                                  player's Auto-pulse timer setting is Off
##                                  (cue_for()), for a level whose cue is not
##                                  true then (the countdown step,
##                                  GameTypes.FIRST_COUNTDOWN_LEVEL). Left
##                                  out, the board uses "cue" at Off too. It
##                                  replaces a cue: without a "cue" it is a
##                                  warning and is not used.
##   "intro_timer_off": "Your clock is off in Settings; ...",
##                                  optional string: the "intro" while the
##                                  timer setting is Off (intro_for()), in the
##                                  intro panel and in the tutorial's spoken
##                                  opening. Left out, "intro" at Off too;
##                                  without an "intro" it is a warning and is
##                                  not used.
##                                  "name", "intro", "hint", "cue", the two
##                                  "..._timer_off" texts and the tutorial
##                                  captions are the ENGLISH source texts: this
##                                  script keeps them as written, and every
##                                  place that shows one translates it with
##                                  I18n.t_data() (spec 15.22) before filling
##                                  its tokens. The validation errors and
##                                  warnings are developer text (English).
##
##   "grid_size": [7, 7],           REQUIRED [width, height], each 3-16
##
##   "operators_available": {       REQUIRED. Total stock per operator type for
##     "adder": 3,                  the whole level (not per turn). Allowed keys:
##     "subtractor": 2,             adder, subtractor, multiplier, divider.
##     "multiplier": 0,             Missing keys mean 0. Values are ints >= 0.
##     "divider": 0
##   },
##
##   "sources": [                   REQUIRED, at least one
##     {
##       "position": [0, 2],        REQUIRED [x, y]; x = column from the left,
##                                  y = row from the top, both from 0
##       "type": "red",             REQUIRED: red | blue | green | yellow
##       "direction": "right",      REQUIRED: up | down | left | right
##       "density": 1,              optional int 1-9, default 1
##       "wave": [1, 1, 2, 1]       REQUIRED. wave[t] = how many particles this
##                                  source emits on turn t (0-20). A wave
##                                  shorter than "turns" emits nothing on the
##                                  remaining turns.
##     }
##   ],
##
##   "collection_zones": [          REQUIRED, at least one
##     {
##       "position": [6, 4],        REQUIRED [x, y]
##       "accepts": ["red"],        optional list of types; missing, empty or
##                                  "any" accepts every type
##       "required": 5,             REQUIRED int > 0: DENSITY UNITS that must be
##                                  delivered over the whole level (15.5)
##       "waiting": true            optional bool, default false (spec 15.29):
##                                  a waiting Observer asks for a little more
##                                  after each wave its type came and did not
##                                  reach it (GameTypes.WAITING_CAP, CARE_POINTS;
##                                  game constants, not level keys). Not a bool
##                                  is an error. A level with any waiting
##                                  Observer needs at least 2 collection zones
##                                  and at least 3 turns (both errors; tutorial
##                                  demos too).
##     }
##   ],
##
##   "obstacles": [                 optional
##     {"position": [3, 3], "type": "wall"}     "wall" is the only type
##   ],
##
##   "entropy": null,               null or missing = no gauge and no entropy
##                                  conditions (levels 1-34). Otherwise:
##   "entropy": {
##     "equilibrium_min": 30,       optional, default 30
##     "equilibrium_max": 70,       optional, default 70
##     "overload_threshold": 95,    optional, default 95; chaos >= this fails
##     "stagnation_threshold": 5,   optional, default 5;  chaos <= this fails
##     "start": 50,                 optional, default 50
##     "weights": {                 optional overrides of the 15.6 table
##       "emit": 3, "collect": -2, "lost": 2, "adder_absorb": -2,
##       "subtractor_shatter": -3, "subtractor_refine": -2,
##       "subtractor_collapse": -6, "multiplier_extra": 4, "divider_extra": 3
##     }
##   },
##   Required ordering: 0 <= stagnation < equilibrium_min <= equilibrium_max
##   < overload <= 100, and stagnation < start < overload.
##
##   "turns": 4,                    optional int 1-99; must equal the longest
##                                  wave length (that is also the default)
##
##   "required_combos": ["perfect_loop"],   optional. Combos that must be
##                                  triggered at least once to win. Ids:
##                                  perfect_loop, quantum_collapse,
##                                  fragment_gather_resolve, full_spectrum
##                                  (display names such as "Perfect Loop" are
##                                  accepted too).
##
##   "stars": {                     REQUIRED ints (optional with "stars_by": "pieces"),
##                                  0 <= 1_star <= 2_star <= 3_star.
##     "1_star": 500,               Winning always gives 1 star, so "1_star" is
##     "2_star": 1200,              informational; 2_star and 3_star are score
##     "3_star": 2000               thresholds.
##   },
##
##   "stars_by": "score",           optional: "score" (default) or "pieces".
##                                  Read into stars_by_pieces. Any other
##                                  value is an error. With "pieces" the stars
##                                  follow the pieces on the board when a wave
##                                  is sent (GameSession.pieces_used(), best =
##                                  ParCount.of_solution()), not the score, and
##                                  "stars" is optional (star_1..3 stay 0 when
##                                  it is left out; a "stars" that is given is
##                                  still validated).
##
##   "allow_trivial": false,        optional. true tells the level verifier that
##                                  winning with no operators at all is intended.
##
##   "allow_static": false,         optional (spec 15.12). true tells the level
##                                  verifier that reaching 3 stars while keeping
##                                  the solution's round-1 arrangement for every
##                                  round is intended. Meant for level 1
##                                  only; every other level must make the player
##                                  re-plan between pulses.
##
##   "guide": false,                optional (simpler start). true marks a
##                                  guided level: the board walks the player
##                                  through it. Not true or false = a warning.
##
##   "auto_pulse": {                optional (spec 15.12); null or missing = the
##     "plan_seconds": 40           player fires every pulse. Otherwise the board
##   },                             fires the pulse by itself when the Plan
##                                  phase has lasted plan_seconds (an integer
##                                  10-300, at the Standard timer setting; the
##                                  player's timer setting scales it or turns it
##                                  off). The simulation and the level verifier
##                                  ignore time. Read it with has_auto_pulse()
##                                  and auto_pulse_seconds.
##
##   "solution": [                  optional for the game, REQUIRED by the level
##     {                            verifier (tests/verify_levels.gd)
##       "turn": 0,                 turn index from 0; at most one entry per turn
##       "actions": [               applied in order during that turn's Plan phase
##         {"op": "place",  "type": "adder", "pos": [2, 2], "dir": "down"},
##         {"op": "remove", "pos": [2, 2]},
##         {"op": "rotate", "pos": [2, 2], "dir": "left"},
##         {"op": "move",   "from": [2, 2], "to": [4, 2]}
##       ]
##     }
##   ]
##   Turns that are not listed have no actions (operators stay where they are).
##   "place": type is an operator key, dir is its facing direction.
##   "rotate": dir is the new facing direction; leave it out to turn clockwise.
##   "move": keeps the operator's facing direction.
##   The loader checks the shape of every action and that place/move targets
##   are empty cells. Whether the solution actually wins is checked by
##   tests/verify_levels.gd.
##
##   "tutorial": [                  optional (spec 15.10). Shown INSTEAD of the
##     { step }, { step }           intro panel when the level starts: an
##   ]                              animated demonstration with a few words per
##                                  step. "intro" stays the full sentence: it is
##                                  what screen readers hear, and what is shown
##                                  when there is no "tutorial". More than 8
##                                  steps is a warning. A step may be shown in
##                                  one timer mode only ("timer" below).
## }
##
## A TUTORIAL STEP (parsed by src/levels/tutorial_data.gd into `tutorial`)
## {
##   "caption": "A [adder:Kin] turns them | [good:collected]",
##                                  REQUIRED. A few words (aim for 2 to 7; more
##                                  than 9 is a warning). Markup:
##                                    [KIND:words]  emphasised words, drawn in
##                                      the colour and with the shape of what
##                                      they name. KIND: adder, subtractor,
##                                      multiplier, divider, red, blue, green,
##                                      yellow, wall, source, collector, chaos,
##                                      order, good, bad, combo, pulse (the
##                                      Pulse button), gauge (the chaos gauge).
##                                    {key:ACTION} / {keys:ACTION}  a key cap
##                                      with the key as it is bound right now
##                                      (same ACTION ids as in "intro"). Say the
##                                      pointer way too: "Tap, or {key:...}".
##                                    |  splits the caption in two parts; the
##                                      second appears when "cue" happens.
##   "caption_touch": "Tap a cell", optional; REQUIRED in spirit when the
##                                  caption names a key (else a warning): the
##                                  same caption without its key token, shown
##                                  on a touch phone while key hints are
##                                  hidden (spec 15.23). Same markup, the same
##                                  number of "|" parts, no {key:}/{keys:}.
##   "alt": "A red particle ...",   optional sentence for screen readers that
##                                  describes the picture. Without it a demo is
##                                  described from what its simulation did.
##   "cue": "operate",              optional, when the part after "|" appears:
##                                  auto (default: the first combo, else the
##                                  first operator that acts, else the first
##                                  lost particle, else the first particle an
##                                  operator turns, else the first collected
##                                  one, else the first placement, else the
##                                  end), start, place, spawn, turn, operate,
##                                  collect, lost, combo, end.
##
##   "timer": "on",                 optional: the step shows only while the
##                                  player's Auto-pulse timer setting is in
##                                  that mode: "on" (any countdown: Standard,
##                                  Long, Very long) or "off" (Off). A step
##                                  without it always shows. The tutorial
##                                  player shows TutorialData.steps_for(
##                                  timer_off), picked when it opens: its
##                                  pips, "Step 2 of 3", Back / Next and the
##                                  resumed step count over that list. An
##                                  unknown value is a warning (the step then
##                                  always shows), and so is a tutorial that
##                                  leaves either mode with no step (the
##                                  intro panel is shown there instead).
##
##   then ONE of the following, or neither for a caption on its own:
##
##   "point": "tray",               highlights a part of the HUD: tray, wave,
##                                  pulse, gauge, score, collectors, hint,
##                                  rewind.
##
##   "demo": {                      a MINIATURE LEVEL that is resolved by the
##                                  real rules (GameSession) and replayed with
##                                  the board's own cells, operators and
##                                  particles. It never depends on the layout
##                                  or the numbers of the level it sits in.
##     "grid_size": [5, 3],         REQUIRED, 3x3 to 7x5
##     "sources": [ ... ],          REQUIRED, same format as the level's. "wave"
##                                  may be left out: one particle every turn.
##     "collection_zones": [ ... ], REQUIRED, same format; "required" may be
##                                  left out (1).
##     "obstacles": [ ... ],        optional, same format
##     "entropy": { ... },          optional, same format. With it the demo
##                                  shows a gauge that follows the cascade.
##     "operators": [               optional: operators that are already on
##       {"type": "adder", "pos": [2, 1], "dir": "down"}     the grid
##     ],
##     "turns": [                   optional, 1 to 3 entries, one per pulse:
##       {"actions": [ ... ]}       plan actions (same format as "solution")
##     ],                           that are SHOWN being done before that
##                                  pulse: a tap on the cell, then the result.
##                                  Stock is whatever the demo places.
##     "pulse": false               optional: only show the plan actions, fire
##                                  nothing (one turn only).
##   }
## }
## Mistakes in a tutorial are level errors ("tutorial[2].caption: ..."), like
## mistakes in a solution. Whether every demo really plays (each action can be
## applied, each cue happens) is checked by tests/verify_levels.gd and the
## unit tests, which run them through src/systems/tutorial_demo.gd.
## ============================================================================

const GameTypes := preload("res://src/systems/game_types.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Names := preload("res://src/systems/names.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const Self := preload("res://src/levels/level_data.gd")


## A source zone: emits a stack of particles at the start of each turn.
class SourceDef:
	extends RefCounted
	## Index in LevelData.sources.
	var index: int = 0
	## Grid cell.
	var pos: Vector2i = Vector2i.ZERO
	## GameTypes.ParticleType of the emitted particles.
	var type: int = 0
	## Unit direction the emitted particles travel in.
	var dir: Vector2i = Vector2i(1, 0)
	## Density of every emitted particle (1-9).
	var density: int = 1
	## Particles emitted per turn.
	var wave: PackedInt32Array = PackedInt32Array()

	## How many particles this source emits on `turn` (0 past the end of the wave).
	func count_for_turn(turn: int) -> int:
		if turn < 0 or turn >= wave.size():
			return 0
		return wave[turn]


## A collection zone: absorbs particles of the accepted types.
class CollectorDef:
	extends RefCounted
	## Index in LevelData.collectors (the "zone_index" of collect events).
	var index: int = 0
	## Grid cell.
	var pos: Vector2i = Vector2i.ZERO
	## Accepted GameTypes.ParticleType values (never empty; "any" lists all four).
	var accepts: Array[int] = []
	## Density units that must be delivered over the whole level (the base
	## amount from the file; waiting marks are kept by GameSession, spec 15.29).
	var required: int = 1
	## True for a waiting Observer (spec 15.29, level key "waiting").
	var waiting: bool = false

	## True when a particle of `type` is collected here (otherwise it is lost).
	func accepts_type(type: int) -> bool:
		return accepts.has(type)


## Spec 15.30: the longest "cue" without a warning.
const CUE_MAX_CHARS: int = 40

const KNOWN_KEYS: Array[String] = [
	"id", "number", "name", "world", "intro", "hint", "cue", "cue_timer_off",
	"intro_timer_off", "grid_size",
	"operators_available", "sources", "collection_zones", "obstacles", "entropy",
	"turns", "required_combos", "stars", "allow_trivial", "solution", "tutorial",
	"allow_static", "auto_pulse", "guide", "stars_by",
]
## "auto_pulse".plan_seconds must be within this range (spec 15.12).
const AUTO_PULSE_MIN_SECONDS: int = 10
const AUTO_PULSE_MAX_SECONDS: int = 300
const ACTION_OPS: Array[String] = ["place", "remove", "rotate", "move"]

## Problems that make the level unusable. Empty for a valid level.
var errors: PackedStringArray = PackedStringArray()
## Things that look wrong but do not stop the level from loading.
var warnings: PackedStringArray = PackedStringArray()
## File the level was loaded from ("" for from_dict()).
var source_path: String = ""

## File id, e.g. "level_07" (defaults to "level_NN" from the number).
var id: String = ""
## Level number, 1-64.
var number: int = 0
## Display name, e.g. "The Perfect Loop".
var name: String = ""
## World 1-5 (always GameTypes.world_of(number)).
var world: int = 1
## The full-sentence text of the level start: read to screen readers, and
## shown as a panel when the level has no tutorial.
var intro: String = ""
## Spec 15.30: the one-line cue of a level that brings something new ("" =
## none; see has_cue()). English source text, key-free.
var cue: String = ""
## The cue and the intro while the player's Auto-pulse timer setting is Off
## ("" = the normal one there too; English source texts). Read them through
## cue_for() / intro_for(), never directly.
var cue_timer_off: String = ""
var intro_timer_off: String = ""
## Text shown when the player asks for a hint.
var hint: String = ""
## x = width (columns), y = height (rows).
var grid_size: Vector2i = Vector2i(6, 6)
## GameTypes.OpType -> total stock for the level. Always has all four keys.
var operators_available: Dictionary[int, int] = {}
## Source zones in file order; SourceDef.index is the position in this array
## (the "source_index" of spawn events and wave previews).
var sources: Array[SourceDef] = []
## Collection zones in file order; CollectorDef.index is the position in this
## array (the "zone_index" of collect events and zone_progress()).
var collectors: Array[CollectorDef] = []
## Wall cells.
var walls: Array[Vector2i] = []
## False when the level has "entropy": null (no gauge, no entropy conditions).
var entropy_enabled: bool = false
## Lower edge of the equilibrium zone (inclusive). Default 30.
var equilibrium_min: float = GameTypes.DEFAULT_EQUILIBRIUM_MIN
## Upper edge of the equilibrium zone (inclusive). Default 70.
var equilibrium_max: float = GameTypes.DEFAULT_EQUILIBRIUM_MAX
## End of turn: chaos >= this loses the level (outcome "overload", shown as Overlord). Default 95.
var overload_threshold: float = GameTypes.DEFAULT_OVERLOAD_THRESHOLD
## End of turn: chaos <= this loses the level (outcome "stasis", shown as Basis). Default 5.
var stagnation_threshold: float = GameTypes.DEFAULT_STAGNATION_THRESHOLD
## Chaos at the start of the level.
var entropy_start: float = GameTypes.DEFAULT_CHAOS_START
## Weight key (GameTypes.W_*, StringName) -> chaos change (float). Defaults
## merged with the level's overrides; always holds every key.
var entropy_weights: Dictionary = GameTypes.default_entropy_weights()
## Number of turns the level lasts (1-99; the longest wave length).
var turns: int = 0
## Combo ids (GameTypes.COMBO_*) that must be triggered to win.
var required_combos: Array[StringName] = []
## Informational: the 1-star score. Winning always gives at least 1 star.
var star_1: int = 0
## Score needed for 2 stars.
var star_2: int = 0
## Score needed for 3 stars.
var star_3: int = 0
## "stars_by": "pieces" (the stars follow the pieces used, not the score).
var stars_by_pieces: bool = false
## The level may be won without placing any operator (verifier hint).
var allow_trivial: bool = false
## Reaching 3 stars with the round-1 arrangement left in place is intended
## (verifier hint, spec 15.12; level 1 only).
var allow_static: bool = false
## A guided level (simpler start): the board walks the player through it.
var guide: bool = false
## Auto-pulse (spec 15.12): seconds of Plan phase, at the Standard timer
## setting, after which the board fires the pulse itself. 0 = the player fires
## every pulse (no "auto_pulse" in the file). See has_auto_pulse().
var auto_pulse_seconds: int = 0
## True when the file has a "solution" array.
var has_solution: bool = false
## The stored solution in file format: Array of {"turn": int, "actions": Array}.
## Use solution_actions(turn) to read it.
var solution: Array[Dictionary] = []
## The animated tutorial shown when the level starts (spec 15.10). Never null;
## tutorial.has_steps() is false when the file has none. Each demo step holds
## its validated miniature level in step.demo.level.
var tutorial: TutorialData = TutorialData.new()


## Builds a level from a parsed JSON dictionary. Always returns an object;
## check is_valid().
static func from_dict(data: Dictionary) -> Self:
	var level: Self = Self.new()
	level._parse(data)
	return level


## Loads and validates a level JSON file. Always returns an object; when the
## file is missing or is not a JSON object, `errors` says so.
static func load_from_file(path: String) -> Self:
	if not FileAccess.file_exists(path):
		var missing: Self = Self.new()
		missing.source_path = path
		missing.errors.append("file not found: %s" % path)
		return missing
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	var err: Error = json.parse(text)
	if err != OK:
		var broken: Self = Self.new()
		broken.source_path = path
		broken.errors.append("invalid JSON at line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return broken
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		var wrong: Self = Self.new()
		wrong.source_path = path
		wrong.errors.append("the top level of the file must be a JSON object")
		return wrong
	var data: Dictionary = parsed
	var level: Self = from_dict(data)
	level.source_path = path
	return level


## True when validation found no errors.
func is_valid() -> bool:
	return errors.is_empty()


## True when the level fires its pulses by itself (spec 15.12); the Plan phase
## then lasts auto_pulse_seconds at the Standard timer setting.
func has_auto_pulse() -> bool:
	return auto_pulse_seconds > 0


## True when the level file has a cue (spec 15.30).
func has_cue() -> bool:
	return not cue.strip_edges().is_empty()


## The cue the board writes and speaks (English source): "cue_timer_off"
## while the player's Auto-pulse timer setting is Off (`timer_off`) and the
## level has one, else "cue". "" when the level has no cue (has_cue()).
func cue_for(timer_off: bool) -> String:
	if not has_cue():
		return ""
	if timer_off and not cue_timer_off.strip_edges().is_empty():
		return cue_timer_off
	return cue


## The intro the board and the tutorial show and speak (English source):
## "intro_timer_off" while the timer setting is Off (`timer_off`) and the
## level has one, else "intro" ("" when the level has no intro).
func intro_for(timer_off: bool) -> String:
	if intro.strip_edges().is_empty():
		return ""
	if timer_off and not intro_timer_off.strip_edges().is_empty():
		return intro_timer_off
	return intro


## True when any collection zone is a waiting Observer (spec 15.29).
func has_waiting() -> bool:
	for collector: CollectorDef in collectors:
		if collector.waiting:
			return true
	return false


## Total stock of an operator type (0 for unknown types).
func stock_of(op_type: int) -> int:
	return operators_available.get(op_type, 0)


## Sum of the stock of all operator types.
func total_stock() -> int:
	var total: int = 0
	for op_type: int in operators_available:
		total += operators_available[op_type]
	return total


## Solution actions (file format) for the Plan phase of `turn`; empty when the
## solution has nothing for that turn.
func solution_actions(turn: int) -> Array:
	for entry: Dictionary in solution:
		var entry_turn: int = entry["turn"]
		if entry_turn == turn:
			var actions: Array = entry["actions"]
			return actions
	return []


## Total particles all sources emit on `turn`.
func emitted_on_turn(turn: int) -> int:
	var total: int = 0
	for source: SourceDef in sources:
		total += source.count_for_turn(turn)
	return total


## True when `pos` is inside the grid.
func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < grid_size.x and pos.y < grid_size.y


## Parses "[x, y]" from JSON (or a Vector2i) into a Vector2i.
## Returns null when the value is not a pair of integers.
static func parse_pos(value: Variant) -> Variant:
	if typeof(value) == TYPE_VECTOR2I:
		return value
	if typeof(value) != TYPE_ARRAY:
		return null
	var pair: Array = value
	if pair.size() != 2:
		return null
	var x: Variant = to_int(pair[0])
	var y: Variant = to_int(pair[1])
	if x == null or y == null:
		return null
	var px: int = x
	var py: int = y
	return Vector2i(px, py)


## Converts a JSON number to int. Returns null when the value is not a whole
## number (JSON parsing yields floats, so 3.0 is accepted and 3.5 is not).
static func to_int(value: Variant) -> Variant:
	match typeof(value):
		TYPE_INT:
			return value
		TYPE_FLOAT:
			var number_value: float = value
			if is_finite(number_value) and number_value == floorf(number_value):
				return int(number_value)
	return null


# ----------------------------------------------------------------------------
# Parsing and validation
# ----------------------------------------------------------------------------

func _parse(data: Dictionary) -> void:
	for key: Variant in data:
		var key_text: String = str(key)
		if key_text.begins_with("_"):
			continue
		if not KNOWN_KEYS.has(key_text):
			warnings.append("unknown key '%s'" % key_text)

	_parse_header(data)
	_parse_grid_size(data)
	_parse_operators(data)
	var occupied: Dictionary = {}
	_parse_sources(data, occupied)
	_parse_collectors(data, occupied)
	_parse_obstacles(data, occupied)
	_parse_turns(data)
	_check_waiting()
	_parse_entropy(data)
	_parse_required_combos(data)
	_parse_stars_by(data)
	_parse_stars(data)
	_parse_solution(data, occupied)
	_parse_tutorial(data)

	if data.has("allow_trivial"):
		if typeof(data["allow_trivial"]) == TYPE_BOOL:
			allow_trivial = data["allow_trivial"]
		else:
			errors.append("allow_trivial: must be true or false")
	if data.has("allow_static"):
		if typeof(data["allow_static"]) == TYPE_BOOL:
			allow_static = data["allow_static"]
		else:
			errors.append("allow_static: must be true or false")
	if data.has("guide"):
		if typeof(data["guide"]) == TYPE_BOOL:
			guide = data["guide"]
		else:
			warnings.append("guide: must be true or false")
	_parse_auto_pulse(data)


## "stars_by": missing / "score" (default) or "pieces".
func _parse_stars_by(data: Dictionary) -> void:
	stars_by_pieces = false
	if not data.has("stars_by"):
		return
	var value: Variant = data["stars_by"]
	if typeof(value) == TYPE_STRING and (value == "score" or value == "pieces"):
		stars_by_pieces = value == "pieces"
	else:
		errors.append("stars_by: must be \"score\" or \"pieces\"")


## "auto_pulse": null / missing (off) or {"plan_seconds": int 10-300}.
func _parse_auto_pulse(data: Dictionary) -> void:
	auto_pulse_seconds = 0
	if not data.has("auto_pulse") or data["auto_pulse"] == null:
		return
	if typeof(data["auto_pulse"]) != TYPE_DICTIONARY:
		errors.append("auto_pulse: must be null or an object like {\"plan_seconds\": 40}")
		return
	var config: Dictionary = data["auto_pulse"]
	for key: Variant in config:
		var key_text: String = str(key)
		if not key_text.begins_with("_") and key_text != "plan_seconds":
			warnings.append("auto_pulse: unknown key '%s'" % key_text)
	if not config.has("plan_seconds"):
		errors.append("auto_pulse.plan_seconds: required integer %d-%d" % [AUTO_PULSE_MIN_SECONDS, AUTO_PULSE_MAX_SECONDS])
		return
	var seconds_value: Variant = to_int(config["plan_seconds"])
	if seconds_value == null:
		errors.append("auto_pulse.plan_seconds: must be a whole number of seconds %d-%d, got %s" % [
			AUTO_PULSE_MIN_SECONDS, AUTO_PULSE_MAX_SECONDS, str(config["plan_seconds"]),
		])
		return
	var seconds: int = seconds_value
	if seconds < AUTO_PULSE_MIN_SECONDS or seconds > AUTO_PULSE_MAX_SECONDS:
		errors.append("auto_pulse.plan_seconds: %d is outside %d-%d" % [seconds, AUTO_PULSE_MIN_SECONDS, AUTO_PULSE_MAX_SECONDS])
		return
	auto_pulse_seconds = seconds


func _parse_header(data: Dictionary) -> void:
	var number_value: Variant = to_int(data.get("number"))
	if number_value == null:
		errors.append("number: required integer 1-%d" % GameTypes.LEVEL_COUNT)
	else:
		number = number_value
		if number < 1 or number > GameTypes.LEVEL_COUNT:
			errors.append("number: %d is outside 1-%d" % [number, GameTypes.LEVEL_COUNT])

	world = GameTypes.world_of(number)
	if data.has("world"):
		var world_value: Variant = to_int(data["world"])
		if world_value == null:
			errors.append("world: must be an integer 1-%d" % GameTypes.WORLD_COUNT)
		else:
			var given_world: int = world_value
			if given_world < 1 or given_world > GameTypes.WORLD_COUNT:
				errors.append("world: %d is outside 1-%d" % [given_world, GameTypes.WORLD_COUNT])
			elif number_value != null and given_world != world:
				errors.append("world: level %d belongs to world %d, not %d" % [number, world, given_world])

	id = "level_%02d" % number
	if data.has("id"):
		if typeof(data["id"]) == TYPE_STRING:
			id = data["id"]
		else:
			errors.append("id: must be a string")

	var name_value: Variant = data.get("name")
	if typeof(name_value) != TYPE_STRING or String(name_value).strip_edges().is_empty():
		errors.append("name: required non-empty string")
	else:
		name = name_value

	intro = _optional_string(data, "intro")
	hint = _optional_string(data, "hint")
	cue = _optional_string(data, "cue")
	_check_cue("cue", cue)
	cue_timer_off = _optional_string(data, "cue_timer_off")
	_check_cue("cue_timer_off", cue_timer_off)
	if not cue_timer_off.strip_edges().is_empty() and not has_cue():
		warnings.append("cue_timer_off: replaces the cue at Off, but the level has no \"cue\"; it is not used")
	intro_timer_off = _optional_string(data, "intro_timer_off")
	if not intro_timer_off.strip_edges().is_empty() and intro.strip_edges().is_empty():
		warnings.append("intro_timer_off: replaces the intro at Off, but the level has no \"intro\"; it is not used")


## The rules of a cue (spec 15.30), for "cue" and "cue_timer_off".
func _check_cue(key: String, text: String) -> void:
	if text.length() > CUE_MAX_CHARS:
		warnings.append("%s: %d characters, at most %d" % [key, text.length(), CUE_MAX_CHARS])
	if text.contains("{key:") or text.contains("{keys:"):
		warnings.append("%s: write it without keys; the board adds the key" % key)


func _optional_string(data: Dictionary, key: String) -> String:
	if not data.has(key):
		return ""
	var value: Variant = data[key]
	if typeof(value) != TYPE_STRING:
		errors.append("%s: must be a string" % key)
		return ""
	var text: String = value
	for token: String in KeyBindings.unknown_tokens(text):
		warnings.append("%s: '%s' names no action, it will be shown as written" % [key, token])
	return text


func _parse_grid_size(data: Dictionary) -> void:
	var size_value: Variant = parse_pos(data.get("grid_size"))
	if size_value == null:
		errors.append("grid_size: required [width, height]")
		return
	var size: Vector2i = size_value
	if size.x < GameTypes.GRID_MIN_SIZE or size.y < GameTypes.GRID_MIN_SIZE \
			or size.x > GameTypes.GRID_MAX_SIZE or size.y > GameTypes.GRID_MAX_SIZE:
		errors.append("grid_size: %dx%d is outside %d-%d" % [
			size.x, size.y, GameTypes.GRID_MIN_SIZE, GameTypes.GRID_MAX_SIZE,
		])
		return
	grid_size = size


func _parse_operators(data: Dictionary) -> void:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		operators_available[op_type] = 0
	if not data.has("operators_available"):
		errors.append("operators_available: required object")
		return
	var value: Variant = data["operators_available"]
	if typeof(value) != TYPE_DICTIONARY:
		errors.append("operators_available: must be an object")
		return
	var stock: Dictionary = value
	for key: Variant in stock:
		var key_text: String = str(key)
		var op_type: int = GameTypes.OP_TYPE_KEYS.find(key_text)
		if op_type < 0:
			errors.append("operators_available: unknown operator '%s'" % key_text)
			continue
		var count_value: Variant = to_int(stock[key])
		if count_value == null:
			errors.append("operators_available.%s: must be an integer >= 0" % key_text)
			continue
		var count: int = count_value
		if count < 0:
			errors.append("operators_available.%s: must be an integer >= 0" % key_text)
			continue
		operators_available[op_type] = count


## Reads a "position"-style value, checks bounds and overlap, and records it.
## Returns null (after adding an error) when it is unusable.
func _claim_cell(value: Variant, label: String, occupied: Dictionary, what: String) -> Variant:
	var pos_value: Variant = parse_pos(value)
	if pos_value == null:
		errors.append("%s: required [x, y]" % label)
		return null
	var pos: Vector2i = pos_value
	if not in_bounds(pos):
		errors.append("%s: [%d, %d] is outside the %dx%d grid" % [label, pos.x, pos.y, grid_size.x, grid_size.y])
		return null
	if occupied.has(pos):
		var other: String = occupied[pos]
		errors.append("%s: [%d, %d] overlaps %s" % [label, pos.x, pos.y, other])
		return null
	occupied[pos] = what
	return pos


func _parse_sources(data: Dictionary, occupied: Dictionary) -> void:
	var value: Variant = data.get("sources")
	if typeof(value) != TYPE_ARRAY or (value as Array).is_empty():
		errors.append("sources: required non-empty array")
		return
	var list: Array = value
	for i: int in list.size():
		var label: String = "sources[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % label)
			continue
		var entry: Dictionary = list[i]
		var source: SourceDef = SourceDef.new()
		source.index = sources.size()
		var ok: bool = true

		var pos_value: Variant = _claim_cell(entry.get("position"), label + ".position", occupied, label)
		if pos_value == null:
			ok = false
		else:
			source.pos = pos_value

		var type_value: int = _parse_particle_type(entry.get("type"))
		if type_value < 0:
			errors.append("%s.type: unknown particle type '%s' (use red, blue, green or yellow)" % [label, str(entry.get("type"))])
			ok = false
		else:
			source.type = type_value

		var dir_value: Vector2i = _parse_dir(entry.get("direction"))
		if dir_value == Vector2i.ZERO:
			errors.append("%s.direction: unknown direction '%s' (use up, down, left or right)" % [label, str(entry.get("direction"))])
			ok = false
		else:
			source.dir = dir_value

		if entry.has("density"):
			var density_value: Variant = to_int(entry["density"])
			if density_value == null or int(density_value) < GameTypes.MIN_DENSITY or int(density_value) > GameTypes.MAX_DENSITY:
				errors.append("%s.density: must be an integer 1-9" % label)
				ok = false
			else:
				source.density = density_value

		var wave_value: Variant = entry.get("wave")
		if typeof(wave_value) != TYPE_ARRAY or (wave_value as Array).is_empty():
			errors.append("%s.wave: required non-empty array" % label)
			ok = false
		else:
			var wave_list: Array = wave_value
			for t: int in wave_list.size():
				var count_value: Variant = to_int(wave_list[t])
				if count_value == null or int(count_value) < 0 or int(count_value) > GameTypes.MAX_WAVE_COUNT:
					errors.append("%s.wave[%d]: must be an integer 0-%d" % [label, t, GameTypes.MAX_WAVE_COUNT])
					ok = false
					source.wave.append(0)
				else:
					var count: int = count_value
					source.wave.append(count)

		for key: Variant in entry:
			var key_text: String = str(key)
			if not key_text.begins_with("_") and not ["position", "type", "direction", "density", "wave"].has(key_text):
				warnings.append("%s: unknown key '%s'" % [label, key_text])

		if ok:
			sources.append(source)


func _parse_collectors(data: Dictionary, occupied: Dictionary) -> void:
	var value: Variant = data.get("collection_zones")
	if typeof(value) != TYPE_ARRAY or (value as Array).is_empty():
		errors.append("collection_zones: required non-empty array")
		return
	var list: Array = value
	for i: int in list.size():
		var label: String = "collection_zones[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % label)
			continue
		var entry: Dictionary = list[i]
		var collector: CollectorDef = CollectorDef.new()
		collector.index = collectors.size()
		var ok: bool = true

		var pos_value: Variant = _claim_cell(entry.get("position"), label + ".position", occupied, label)
		if pos_value == null:
			ok = false
		else:
			collector.pos = pos_value

		if not _parse_accepts(entry.get("accepts"), label, collector):
			ok = false

		var required_value: Variant = to_int(entry.get("required"))
		if required_value == null or int(required_value) <= 0:
			errors.append("%s.required: must be an integer > 0" % label)
			ok = false
		else:
			collector.required = required_value

		if entry.has("waiting"):
			if typeof(entry["waiting"]) != TYPE_BOOL:
				errors.append("%s.waiting: must be true or false" % label)
				ok = false
			else:
				collector.waiting = entry["waiting"]

		for key: Variant in entry:
			var key_text: String = str(key)
			if not key_text.begins_with("_") and not ["position", "accepts", "required", "waiting"].has(key_text):
				warnings.append("%s: unknown key '%s'" % [label, key_text])

		if ok:
			collectors.append(collector)


func _parse_accepts(value: Variant, label: String, collector: CollectorDef) -> bool:
	var names: Array = []
	match typeof(value):
		TYPE_NIL:
			pass
		TYPE_STRING:
			names = [value]
		TYPE_ARRAY:
			names = value
		_:
			errors.append("%s.accepts: must be a list of particle types" % label)
			return false

	var ok: bool = true
	var any: bool = names.is_empty()
	for item: Variant in names:
		var text: String = str(item).strip_edges().to_lower()
		if typeof(item) == TYPE_STRING and (text == "any" or text == "all"):
			any = true
			continue
		var type_value: int = _parse_particle_type(item)
		if type_value < 0:
			errors.append("%s.accepts: unknown particle type '%s'" % [label, str(item)])
			ok = false
		elif not collector.accepts.has(type_value):
			collector.accepts.append(type_value)
	if any:
		collector.accepts.clear()
		for particle_type: int in GameTypes.PARTICLE_TYPE_COUNT:
			collector.accepts.append(particle_type)
	return ok


func _parse_obstacles(data: Dictionary, occupied: Dictionary) -> void:
	if not data.has("obstacles") or data["obstacles"] == null:
		return
	if typeof(data["obstacles"]) != TYPE_ARRAY:
		errors.append("obstacles: must be an array")
		return
	var list: Array = data["obstacles"]
	for i: int in list.size():
		var label: String = "obstacles[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % label)
			continue
		var entry: Dictionary = list[i]
		var kind: String = str(entry.get("type", "wall"))
		if kind != "wall":
			errors.append("%s.type: unknown obstacle type '%s' (only \"wall\" exists)" % [label, kind])
			continue
		var pos_value: Variant = _claim_cell(entry.get("position"), label + ".position", occupied, label)
		if pos_value != null:
			var wall_pos: Vector2i = pos_value
			walls.append(wall_pos)


func _parse_turns(data: Dictionary) -> void:
	var longest: int = 0
	for source: SourceDef in sources:
		longest = maxi(longest, source.wave.size())
	turns = longest
	if data.has("turns"):
		var turns_value: Variant = to_int(data["turns"])
		if turns_value == null or int(turns_value) <= 0 or int(turns_value) > GameTypes.MAX_TURNS:
			errors.append("turns: must be an integer 1-%d" % GameTypes.MAX_TURNS)
			turns = mini(longest, GameTypes.MAX_TURNS)
			return
		turns = turns_value
		for source: SourceDef in sources:
			if source.wave.size() > turns:
				errors.append("sources[%d].wave: has %d entries but the level has only %d turns" % [
					source.index, source.wave.size(), turns,
				])
		if longest > 0 and longest < turns:
			errors.append("turns: %d, but the longest wave has %d entries (turns must equal the longest wave length)" % [turns, longest])
	elif longest > GameTypes.MAX_TURNS:
		errors.append("sources: the longest wave has %d entries; a level may have at most %d turns" % [longest, GameTypes.MAX_TURNS])
		turns = GameTypes.MAX_TURNS
		return
	for turn: int in turns:
		if not sources.is_empty() and emitted_on_turn(turn) == 0:
			warnings.append("turn %d emits no particles" % turn)


## Spec 15.29: waiting Observers need another Observer to be served instead and
## room to come back (collectors are parsed before turns, so both are known).
func _check_waiting() -> void:
	if not has_waiting():
		return
	if collectors.size() < 2:
		errors.append("waiting %s need at least 2 collection zones" % Names.OBSERVERS)
	if turns < 3:
		errors.append("waiting %s need at least 3 turns" % Names.OBSERVERS)


func _parse_entropy(data: Dictionary) -> void:
	entropy_enabled = false
	if not data.has("entropy") or data["entropy"] == null:
		return
	if typeof(data["entropy"]) != TYPE_DICTIONARY:
		errors.append("entropy: must be null or an object")
		return
	var config: Dictionary = data["entropy"]
	entropy_enabled = true
	equilibrium_min = _entropy_number(config, "equilibrium_min", GameTypes.DEFAULT_EQUILIBRIUM_MIN)
	equilibrium_max = _entropy_number(config, "equilibrium_max", GameTypes.DEFAULT_EQUILIBRIUM_MAX)
	overload_threshold = _entropy_number(config, "overload_threshold", GameTypes.DEFAULT_OVERLOAD_THRESHOLD)
	stagnation_threshold = _entropy_number(config, "stagnation_threshold", GameTypes.DEFAULT_STAGNATION_THRESHOLD)
	entropy_start = _entropy_number(config, "start", GameTypes.DEFAULT_CHAOS_START)

	if stagnation_threshold < GameTypes.CHAOS_MIN or overload_threshold > GameTypes.CHAOS_MAX:
		errors.append("entropy: thresholds must stay within 0-100")
	if not (stagnation_threshold < equilibrium_min and equilibrium_min <= equilibrium_max \
			and equilibrium_max < overload_threshold):
		errors.append("entropy: need stagnation_threshold < equilibrium_min <= equilibrium_max < overload_threshold")
	if not (entropy_start > stagnation_threshold and entropy_start < overload_threshold):
		errors.append("entropy.start: %s must be between the stagnation and overload thresholds" % str(entropy_start))

	for key: Variant in config:
		var key_text: String = str(key)
		if not key_text.begins_with("_") and not [
			"equilibrium_min", "equilibrium_max", "overload_threshold",
			"stagnation_threshold", "start", "weights",
		].has(key_text):
			warnings.append("entropy: unknown key '%s'" % key_text)

	if config.has("weights") and config["weights"] != null:
		if typeof(config["weights"]) != TYPE_DICTIONARY:
			errors.append("entropy.weights: must be an object")
			return
		var overrides: Dictionary = config["weights"]
		for key: Variant in overrides:
			var weight_key: StringName = StringName(str(key))
			if not GameTypes.DEFAULT_ENTROPY_WEIGHTS.has(weight_key):
				errors.append("entropy.weights: unknown weight '%s'" % str(key))
				continue
			var weight_value: Variant = overrides[key]
			if typeof(weight_value) != TYPE_INT and typeof(weight_value) != TYPE_FLOAT:
				errors.append("entropy.weights.%s: must be a number" % str(key))
				continue
			entropy_weights[weight_key] = float(weight_value)


func _entropy_number(config: Dictionary, key: String, default_value: float) -> float:
	if not config.has(key):
		return default_value
	var value: Variant = config[key]
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		errors.append("entropy.%s: must be a number" % key)
		return default_value
	return float(value)


func _parse_required_combos(data: Dictionary) -> void:
	if not data.has("required_combos") or data["required_combos"] == null:
		return
	if typeof(data["required_combos"]) != TYPE_ARRAY:
		errors.append("required_combos: must be an array")
		return
	var list: Array = data["required_combos"]
	for item: Variant in list:
		var combo_id: StringName = GameTypes.normalize_combo_id(str(item))
		if typeof(item) != TYPE_STRING or GameTypes.combo_by_id(combo_id).is_empty():
			errors.append("required_combos: unknown combo '%s'" % str(item))
			continue
		if not required_combos.has(combo_id):
			required_combos.append(combo_id)


func _parse_stars(data: Dictionary) -> void:
	if stars_by_pieces and not data.has("stars"):
		return
	if typeof(data.get("stars")) != TYPE_DICTIONARY:
		errors.append("stars: required object with 1_star, 2_star and 3_star")
		return
	var config: Dictionary = data["stars"]
	var values: Array[int] = []
	for key: String in ["1_star", "2_star", "3_star"]:
		var value: Variant = to_int(config.get(key))
		if value == null or int(value) < 0:
			errors.append("stars.%s: required integer >= 0" % key)
			return
		var threshold: int = value
		values.append(threshold)
	star_1 = values[0]
	star_2 = values[1]
	star_3 = values[2]
	if not (star_1 <= star_2 and star_2 <= star_3):
		errors.append("stars: need 1_star <= 2_star <= 3_star (got %d, %d, %d)" % [star_1, star_2, star_3])


func _parse_solution(data: Dictionary, occupied: Dictionary) -> void:
	has_solution = false
	if not data.has("solution") or data["solution"] == null:
		return
	if typeof(data["solution"]) != TYPE_ARRAY:
		errors.append("solution: must be an array")
		return
	has_solution = true
	var list: Array = data["solution"]
	var seen_turns: Dictionary = {}
	for i: int in list.size():
		var label: String = "solution[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object with \"turn\" and \"actions\"" % label)
			continue
		var entry: Dictionary = list[i]
		var turn_value: Variant = to_int(entry.get("turn"))
		if turn_value == null:
			errors.append("%s.turn: required integer" % label)
			continue
		var turn: int = turn_value
		if turn < 0 or (turns > 0 and turn >= turns):
			errors.append("%s.turn: %d is outside 0-%d" % [label, turn, turns - 1])
			continue
		if seen_turns.has(turn):
			errors.append("%s.turn: turn %d is listed more than once" % [label, turn])
			continue
		seen_turns[turn] = true
		if typeof(entry.get("actions")) != TYPE_ARRAY:
			errors.append("%s.actions: required array" % label)
			continue
		var actions: Array = entry["actions"]
		for j: int in actions.size():
			_validate_action(actions[j], "%s.actions[%d]" % [label, j], occupied)
		solution.append({"turn": turn, "actions": actions})


## The optional tutorial. Its demos are miniature levels, validated with the
## same rules as this level (they never hold a tutorial themselves).
func _parse_tutorial(data: Dictionary) -> void:
	if not data.has("tutorial") or data["tutorial"] == null:
		return
	tutorial = TutorialData.parse(data["tutorial"], number, entropy_enabled)
	errors.append_array(tutorial.errors)
	warnings.append_array(tutorial.warnings)
	for step: TutorialData.Step in tutorial.steps:
		if step.demo == null:
			continue
		var mini: Self = Self.from_dict(step.demo.level_dict)
		step.demo.level = mini
		for problem: String in mini.errors:
			errors.append("tutorial[%d].demo: %s" % [step.source_index, problem])
		for problem: String in mini.warnings:
			warnings.append("tutorial[%d].demo: %s" % [step.source_index, problem])


func _validate_action(value: Variant, label: String, occupied: Dictionary) -> void:
	if typeof(value) != TYPE_DICTIONARY:
		errors.append("%s: must be an object" % label)
		return
	var action: Dictionary = value
	var op: String = str(action.get("op", ""))
	match op:
		"place":
			if typeof(action.get("type")) != TYPE_STRING or GameTypes.OP_TYPE_KEYS.find(String(action["type"]).to_lower()) < 0:
				errors.append("%s.type: unknown operator '%s'" % [label, str(action.get("type"))])
			_validate_action_pos(action, "pos", label, occupied, true)
			if _parse_dir(action.get("dir")) == Vector2i.ZERO:
				errors.append("%s.dir: unknown direction '%s'" % [label, str(action.get("dir"))])
		"remove":
			_validate_action_pos(action, "pos", label, occupied, false)
		"rotate":
			_validate_action_pos(action, "pos", label, occupied, false)
			if action.has("dir") and _parse_dir(action["dir"]) == Vector2i.ZERO:
				errors.append("%s.dir: unknown direction '%s'" % [label, str(action["dir"])])
		"move":
			_validate_action_pos(action, "from", label, occupied, false)
			_validate_action_pos(action, "to", label, occupied, true)
		_:
			errors.append("%s.op: unknown action '%s' (use place, remove, rotate or move)" % [label, op])


func _validate_action_pos(action: Dictionary, key: String, label: String, occupied: Dictionary, must_be_empty: bool) -> void:
	var pos_value: Variant = parse_pos(action.get(key))
	if pos_value == null:
		errors.append("%s.%s: required [x, y]" % [label, key])
		return
	var pos: Vector2i = pos_value
	if not in_bounds(pos):
		errors.append("%s.%s: [%d, %d] is outside the %dx%d grid" % [label, key, pos.x, pos.y, grid_size.x, grid_size.y])
		return
	if must_be_empty and occupied.has(pos):
		var other: String = occupied[pos]
		errors.append("%s.%s: [%d, %d] is not an empty cell (%s)" % [label, key, pos.x, pos.y, other])


static func _parse_particle_type(value: Variant) -> int:
	if typeof(value) != TYPE_STRING:
		return -1
	var text: String = value
	return GameTypes.particle_type_from_name(text)


static func _parse_dir(value: Variant) -> Vector2i:
	if typeof(value) != TYPE_STRING:
		return Vector2i.ZERO
	var text: String = value
	return GameTypes.dir_from_name(text)
