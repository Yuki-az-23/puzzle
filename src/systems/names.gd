extends RefCounted
## The names the player reads and hears (spec 15.20). ONE place: no other
## script spells an operator's name, the game's title, an end of the gauge or
## its middle band (tests/unit/test_display_names.gd fails one that does).
##
## Usage:
##     const Names := preload("res://src/systems/names.gd")
##     Names.GAME_TITLE                    -> "Equilibrium"
##     Names.operator(op_type)             -> "Kin"
##     Names.signed(op_type)               -> "Kin [+]"       (written text)
##     Names.spoken(op_type)               -> "Kin, plus"     (screen readers)
##     Names.spoken_text("A Kin [+] turns") -> "A Kin, plus, turns"
##     Names.with_article(op_type)         -> "a Kin", "an Echo"
##     Names.signed_with_article(op_type)  -> "a Kin [+]"
##     Names.plural(op_type)               -> "Kin", "Tides", "Echoes", "Prisms"
##     Names.OVERLORD / Names.BASIS        -> the two ends of the chaos gauge
##     Names.EQUILIBRIUM                   -> its middle band ("the %s zone")
##     Names.gauge_ends(95, 5)             -> "Overlord at 95 and above, Basis at 5 and below."
##     Names.particle(type)                -> "Amplitude" (GameTypes.ParticleType: red, blue, green, yellow)
##     Names.particle_letter(type)         -> "A"
##     Names.particle_phrase(type)         -> "Amplitude circle"
##     Names.EMITTER(S) / OBSERVER(S) / BARRIER(S) -> the board pieces
##     Names.emitter_tag(0) / observer_tag(1) -> "E1" / "O2" (index tags; only
##                                            an Observer's is drawn)
##     Names.emitter_initial() / observer_initial() -> "E" / "O"
##     Names.WORLDS[i]                     -> "Hum" ... "Stillness" (show with I18n.t())
##
## Contract:
## - These are DISPLAY names only. Internal ids keep the working names and
##   never change: level-file keys and "type" values ("adder", "subtractor",
##   "multiplier", "divider"), GameTypes.OpType, the outcomes &"overload" and
##   &"stasis", signal, save and settings keys, debug commands, file names.
##   Never build an id, a node name or a file key from a function here.
## - `op_type` is the integer of GameTypes.OpType (ADDER 0, SUBTRACTOR 1,
##   MULTIPLIER 2, DIVIDER 3). This script preloads only I18n (which preloads
##   only itself), so GameTypes can preload it; out of range gives "?".
## - Kin, Tide, Echo, Prism, Basis, Overlord and Equilibrium are names: always
##   capitalised. Basis and Overlord name the two ends of the gauge (a state
##   of the board), never a verb and never a character.
## - Level JSON texts cannot call this script; tests/unit/test_display_names.gd
##   fails any of them that still uses a working name.
## - Amplitude, Frequency, Resonance, Decay (the four particles), Emitter,
##   Observer, Barrier (the board pieces) are names too: always capitalised,
##   English in every language, never passed through I18n.t() on their own.
##   The internal ids stay "red", "blue", "green", "yellow" and the
##   sources / collectors / walls of the level files and the code.
## - The world headings WORLDS are translated (I18n.t(Names.WORLDS[i])), one
##   mood word each, never a stage of grief.
## - Languages (spec 15.22): the names themselves are never translated. The
##   words around them are: the sign words of spoken()/spoken_text() and
##   the way name and sign are joined (its own key, "%s, %s (operator name,
##   sign word)", I18n.t_noted()), the articles of with_article(),
##   gauge_ends() and the two endings (show them as
##   I18n.t(Names.ENDING_OVERLORD)). The consts keep the English text, which
##   is the catalog key. A sentence that names the band writes the word
##   "zone" into its own template ("... above the %s zone of %s to %s.",
##   filled with EQUILIBRIUM): "zone" must be translatable with its sentence.

const I18n := preload("res://src/systems/i18n.gd")

## The game.
const GAME_TITLE: String = "Equilibrium"
## Shown under the title on the title screen (the creator splash shows
## neither the title nor the subtitle).
const GAME_SUBTITLE: String = "Quantum Equilibrium State of Notion"
## The four particles, indexed by GameTypes.ParticleType (red, blue, green,
## yellow). Proper names: capitalised mid-sentence too, never translated.
const PARTICLES: Array[String] = ["Amplitude", "Frequency", "Resonance", "Decay"]
## The short label of each particle (wireframe cells and particles).
const PARTICLE_LETTERS: Array[String] = ["A", "F", "R", "D"]
## Name + shape, one whole catalog key per type, so a language can put the
## shape first or inflect it. Only the shape word translates; the name stays.
const PARTICLE_PHRASES: Array[String] = ["Amplitude circle", "Frequency square", "Resonance triangle", "Decay diamond"]

## The board pieces (sources, collectors and walls in the level files).
const EMITTER: String = "Emitter"
const EMITTERS: String = "Emitters"
const OBSERVER: String = "Observer"
const OBSERVERS: String = "Observers"
const BARRIER: String = "Barrier"
const BARRIERS: String = "Barriers"

## The initial of an Emitter / Observer ("E" / "O"): the drawn index tags and
## the debug wireframe's cell labels. Never translated, like the names.
static func emitter_initial() -> String:
	return EMITTER.substr(0, 1)


static func observer_initial() -> String:
	return OBSERVER.substr(0, 1)


## The index tag of the Emitter or Observer at 0-based `index`: the piece's
## initial and index + 1 ("E1", "O2"). Never translated, like the names. An
## Observer's is written in a line only where the board draws it (WHICH
## OBSERVER in attempt_analysis.gd); an Emitter's is spoken only
## (GridCell.tagged_kind()).
static func emitter_tag(index: int) -> String:
	return "%s%d" % [emitter_initial(), index + 1]


static func observer_tag(index: int) -> String:
	return "%s%d" % [observer_initial(), index + 1]


## The five world headings, in order. Translated with I18n.t().
const WORLDS: Array[String] = ["Hum", "Surge", "Feedback", "Undertow", "Stillness"]

## Operator names, indexed by GameTypes.OpType.
const OPERATORS: Array[String] = ["Kin", "Tide", "Echo", "Prism"]
## More than one of them ("fewer Kin and Tides", "two Echoes").
const OPERATOR_PLURALS: Array[String] = ["Kin", "Tides", "Echoes", "Prisms"]
## The sign each operator is drawn with, and that sign in words.
const OPERATOR_SIGNS: Array[String] = ["+", "-", "*", "/"]
const OPERATOR_SIGN_WORDS: Array[String] = ["plus", "minus", "times", "division"]
## How spoken() joins a name and its sign word ("Kin, plus"): a key of its
## own, with a note, so it never shares a translation with another "%s, %s".
const SPOKEN_JOIN: String = "%s, %s (operator name, sign word)"

## The middle band of the gauge: hold it to win. Player text writes
## "the %s zone" into its own template.
const EQUILIBRIUM: String = "Equilibrium"
## The low end of the gauge: the board is all order, the level ends.
const BASIS: String = "Basis"
## The high end of the gauge: chaos rules, the level ends.
const OVERLORD: String = "Overlord"
## The two endings that end a try as a clause ("Chaos reached Overlord at 97%.").
const ENDING_OVERLORD: String = "Chaos reached Overlord"
const ENDING_BASIS: String = "Order fell into Basis"


## "Amplitude"; "?" if out of range.
static func particle(type: int) -> String:
	if type < 0 or type >= PARTICLES.size():
		return "?"
	return PARTICLES[type]


## "A"; "?" if out of range.
static func particle_letter(type: int) -> String:
	if type < 0 or type >= PARTICLE_LETTERS.size():
		return "?"
	return PARTICLE_LETTERS[type]


## "Amplitude circle" in the active language (the shape word translates, the
## name stays); out of range gives "? circle".
static func particle_phrase(type: int) -> String:
	if type < 0 or type >= PARTICLE_PHRASES.size():
		return "? circle"
	return I18n.t(PARTICLE_PHRASES[type])


## "Kin"; "?" if out of range.
static func operator(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATORS.size():
		return "?"
	return OPERATORS[op_type]


## "Kin" / "Tides" / "Echoes" / "Prisms"; "?" if out of range.
static func plural(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATOR_PLURALS.size():
		return "?"
	return OPERATOR_PLURALS[op_type]


## "+"; "?" if out of range.
static func sign_of(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATOR_SIGNS.size():
		return "?"
	return OPERATOR_SIGNS[op_type]


## Written text that keeps the sign: "Kin [+]".
static func signed(op_type: int) -> String:
	return "%s [%s]" % [operator(op_type), sign_of(op_type)]


## The plural with its sign: "Echoes [*]".
static func signed_plural(op_type: int) -> String:
	return "%s [%s]" % [plural(op_type), sign_of(op_type)]


## Where both ends of the gauge lie, for a tooltip or a description:
## "Overlord at 95 and above, Basis at 5 and below."
static func gauge_ends(overlord_at: int, basis_at: int) -> String:
	return I18n.t("%s at %d and above, %s at %d and below.") % [OVERLORD, overlord_at, BASIS, basis_at]


## For screen readers, where a picture shows the sign or the written text
## has it in brackets: "Kin, plus". Every spoken text that names an operator
## with its sign uses this, never signed().
static func spoken(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATOR_SIGN_WORDS.size():
		return "?"
	return I18n.t_noted(SPOKEN_JOIN) % [OPERATORS[op_type], I18n.t(OPERATOR_SIGN_WORDS[op_type])]


## A written text as a screen reader should hear it: every "Kin [+]" (and
## plural, "Echoes [*]") becomes "Kin, plus", with a second comma when the
## sentence goes on ("A Kin, plus, turns them"). The announcer applies it to
## every announcement, and a description built from a written text applies it
## itself, so brackets and bare signs are never read out.
static func spoken_text(text: String) -> String:
	# Most texts have none, and the web's are asked for all the time
	# (aria_support.gd, KEPT FRESH).
	if not text.contains("["):
		return text
	var out: String = text
	for op_type: int in OPERATORS.size():
		for form: String in [OPERATORS[op_type], OPERATOR_PLURALS[op_type]]:
			var token: String = "%s [%s]" % [form, OPERATOR_SIGNS[op_type]]
			var said: String = I18n.t_noted(SPOKEN_JOIN) % [form, I18n.t(OPERATOR_SIGN_WORDS[op_type])]
			var from: int = 0
			while true:
				var at: int = out.find(token, from)
				if at < 0:
					break
				var rest: String = out.substr(at + token.length(), 2)
				var goes_on: bool = rest.length() == 2 and rest[0] == " " and _is_letter(rest.unicode_at(1))
				var put: String = said + "," if goes_on else said
				out = out.substr(0, at) + put + out.substr(at + token.length())
				from = at + put.length()
	return out


## Whether `code` is a letter: one with case (Latin, Cyrillic) or a Hebrew
## one, which has no case.
static func _is_letter(code: int) -> bool:
	var ch: String = String.chr(code)
	return ch.to_lower() != ch.to_upper() or (code >= 0x05D0 and code <= 0x05EA)


## "a" or "an" for the operator's name.
static func article(op_type: int) -> String:
	return "an" if "AEIOU".contains(operator(op_type).substr(0, 1)) else "a"


## "a Kin", "an Echo" (the article in the active language).
static func with_article(op_type: int) -> String:
	return _with_article(op_type, operator(op_type))


## "a Kin [+]", "an Echo [*]".
static func signed_with_article(op_type: int) -> String:
	return _with_article(op_type, signed(op_type))


static func _with_article(op_type: int, text: String) -> String:
	if article(op_type) == "an":
		return I18n.t("an %s") % text
	return I18n.t("a %s") % text
