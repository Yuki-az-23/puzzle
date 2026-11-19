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
##
## Contract:
## - These are DISPLAY names only. Internal ids keep the working names and
##   never change: level-file keys and "type" values ("adder", "subtractor",
##   "multiplier", "divider"), GameTypes.OpType, the outcomes &"overload" and
##   &"stasis", signal, save and settings keys, debug commands, file names.
##   Never build an id, a node name or a file key from a function here.
## - `op_type` is the integer of GameTypes.OpType (ADDER 0, SUBTRACTOR 1,
##   MULTIPLIER 2, DIVIDER 3). This script preloads nothing, so GameTypes can
##   preload it; out of range gives "?".
## - Kin, Tide, Echo, Prism, Basis, Overlord and Equilibrium are names: always
##   capitalised. Basis and Overlord name the two ends of the gauge (a state
##   of the board), never a verb and never a character.
## - Level JSON texts cannot call this script; tests/unit/test_display_names.gd
##   fails any of them that still uses a working name.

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
## That band in a sentence ("chaos ended above the Equilibrium zone").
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
	return "%s at %d and above, %s at %d and below." % [OVERLORD, overlord_at, BASIS, basis_at]


## For screen readers, where a picture shows the sign or the written text
## has it in brackets: "Kin, plus". Every spoken text that names an operator
## with its sign uses this, never signed().
static func spoken(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATOR_SIGN_WORDS.size():
		return "?"
	return "%s, %s" % [OPERATORS[op_type], OPERATOR_SIGN_WORDS[op_type]]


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
			var said: String = "%s, %s" % [form, OPERATOR_SIGN_WORDS[op_type]]
			var from: int = 0
			while true:
				var at: int = out.find(token, from)
				if at < 0:
					break
				var rest: String = out.substr(at + token.length(), 2)
				var goes_on: bool = rest.length() == 2 and rest[0] == " " and rest[1].to_lower() != rest[1].to_upper()
				var put: String = said + "," if goes_on else said
				out = out.substr(0, at) + put + out.substr(at + token.length())
				from = at + put.length()
	return out


## "a" or "an" for the operator's name.
static func article(op_type: int) -> String:
	return "an" if "AEIOU".contains(operator(op_type).substr(0, 1)) else "a"


## "a Kin", "an Echo".
static func with_article(op_type: int) -> String:
	return "%s %s" % [article(op_type), operator(op_type)]


## "a Kin [+]", "an Echo [*]".
static func signed_with_article(op_type: int) -> String:
	return "%s %s" % [article(op_type), signed(op_type)]
