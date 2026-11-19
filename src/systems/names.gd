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
##     Names.EQUILIBRIUM / EQUILIBRIUM_ZONE -> its middle band ("the Equilibrium zone")
##     Names.gauge_ends(95, 5)             -> "Overlord at 95 and above, Basis at 5 and below."
##     Names.equilibrium_zone()            -> "Equilibrium zone", in the active language
##
## Contract:
## - These are DISPLAY names only. Internal ids keep the working names and
##   never change: level-file keys and "type" values ("adder", "subtractor",
##   "multiplier", "divider"), GameTypes.OpType, the outcomes &"overload" and
##   &"stasis", signal, save and settings keys, debug commands, file names.
##   Never build an id, a node name or a file key from a function here.
## - `op_type` is the integer of GameTypes.OpType (ADDER 0, SUBTRACTOR 1,
##   MULTIPLIER 2, DIVIDER 3). This script preloads only I18n (which preloads
##   nothing), so GameTypes can preload it; out of range gives "?".
## - Kin, Tide, Echo, Prism, Basis, Overlord and Equilibrium are names: always
##   capitalised. Basis and Overlord name the two ends of the gauge (a state
##   of the board), never a verb and never a character.
## - Level JSON texts cannot call this script; tests/unit/test_display_names.gd
##   fails any of them that still uses a working name.
## - Languages (spec 15.22): the names themselves are never translated. The
##   words around them are: the sign words of spoken()/spoken_text(), the
##   articles of with_article(), "zone" (equilibrium_zone()), gauge_ends()
##   and the two endings (show them as I18n.t(Names.ENDING_OVERLORD)). The
##   consts keep the English text, which is the catalog key. A sentence that
##   names the band writes the word into its own template ("... above the
##   %s zone of %s to %s.", filled with EQUILIBRIUM), never glues
##   EQUILIBRIUM_ZONE in: "zone" must be translatable with its sentence.

const I18n := preload("res://src/systems/i18n.gd")

## The game.
const GAME_TITLE: String = "Equilibrium"
## Shown under the title on the title screen (the creator splash shows
## neither the title nor the subtitle).
const GAME_SUBTITLE: String = "Quantum Equilibrium State of Notion"

## Operator names, indexed by GameTypes.OpType.
const OPERATORS: Array[String] = ["Kin", "Tide", "Echo", "Prism"]
## More than one of them ("fewer Kin and Tides", "two Echoes").
const OPERATOR_PLURALS: Array[String] = ["Kin", "Tides", "Echoes", "Prisms"]
## The sign each operator is drawn with, and that sign in words.
const OPERATOR_SIGNS: Array[String] = ["+", "-", "*", "/"]
const OPERATOR_SIGN_WORDS: Array[String] = ["plus", "minus", "times", "division"]

## The middle band of the gauge: hold it to win.
const EQUILIBRIUM: String = "Equilibrium"
## That band's English name (for tests and logs). Player text writes
## "the %s zone" into its template, or uses equilibrium_zone().
const EQUILIBRIUM_ZONE: String = EQUILIBRIUM + " zone"
## The low end of the gauge: the board is all order, the level is lost.
const BASIS: String = "Basis"
## The high end of the gauge: chaos rules, the level is lost.
const OVERLORD: String = "Overlord"
## The two losing endings as a clause ("Chaos reached Overlord at 97%.").
const ENDING_OVERLORD: String = "Chaos reached Overlord"
const ENDING_BASIS: String = "Order fell into Basis"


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


## EQUILIBRIUM_ZONE in the active language ("Equilibrium zone").
static func equilibrium_zone() -> String:
	return I18n.t("%s zone") % EQUILIBRIUM


## For screen readers, where a picture shows the sign or the written text
## has it in brackets: "Kin, plus". Every spoken text that names an operator
## with its sign uses this, never signed().
static func spoken(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATOR_SIGN_WORDS.size():
		return "?"
	return I18n.t("%s, %s") % [OPERATORS[op_type], I18n.t(OPERATOR_SIGN_WORDS[op_type])]


## A written text as a screen reader should hear it: every "Kin [+]" (and
## plural, "Echoes [*]") becomes "Kin, plus", with a second comma when the
## sentence goes on ("A Kin, plus, turns them"). The announcer applies it to
## every announcement, and a description built from a written text applies it
## itself, so brackets and bare signs are never read out.
static func spoken_text(text: String) -> String:
	var out: String = text
	for op_type: int in OPERATORS.size():
		for form: String in [OPERATORS[op_type], OPERATOR_PLURALS[op_type]]:
			var token: String = "%s [%s]" % [form, OPERATOR_SIGNS[op_type]]
			var said: String = I18n.t("%s, %s") % [form, I18n.t(OPERATOR_SIGN_WORDS[op_type])]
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
