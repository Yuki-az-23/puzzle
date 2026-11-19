extends RefCounted
## The names the player reads and hears (spec 15.20). ONE place: no other
## script spells an operator's name, the game's title or an end of the gauge.
##
## Usage:
##     const Names := preload("res://src/systems/names.gd")
##     Names.GAME_TITLE                    -> "Equilibrium"
##     Names.operator(op_type)             -> "Kin"
##     Names.signed(op_type)               -> "Kin [+]"       (written text)
##     Names.spoken(op_type)               -> "Kin, plus"     (screen readers)
##     Names.with_article(op_type)         -> "a Kin", "an Echo"
##     Names.signed_with_article(op_type)  -> "a Kin [+]"
##     Names.plural(op_type)               -> "Kin", "Tides", "Echoes", "Prisms"
##     Names.OVERLORD / Names.BASIS        -> the two ends of the chaos gauge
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
## Shown under the title where a subtitle fits (title screen, creator splash).
const GAME_SUBTITLE: String = "Quantum Equilibrium State of Notion"

## Operator names, indexed by GameTypes.OpType.
const OPERATORS: Array[String] = ["Kin", "Tide", "Echo", "Prism"]
## More than one of them ("fewer Kin and Tides", "two Echoes").
const OPERATOR_PLURALS: Array[String] = ["Kin", "Tides", "Echoes", "Prisms"]
## The sign each operator is drawn with, and that sign in words.
const OPERATOR_SIGNS: Array[String] = ["+", "-", "*", "/"]
const OPERATOR_SIGN_WORDS: Array[String] = ["plus", "minus", "times", "divide"]

## The middle band of the gauge: hold it to win.
const EQUILIBRIUM: String = "Equilibrium"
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


## For screen readers, where a picture shows the sign: "Kin, plus".
static func spoken(op_type: int) -> String:
	if op_type < 0 or op_type >= OPERATOR_SIGN_WORDS.size():
		return "?"
	return "%s, %s" % [OPERATORS[op_type], OPERATOR_SIGN_WORDS[op_type]]


## "a" or "an" for the operator's name.
static func article(op_type: int) -> String:
	return "an" if "AEIOU".contains(operator(op_type).substr(0, 1)) else "a"


## "a Kin", "an Echo".
static func with_article(op_type: int) -> String:
	return "%s %s" % [article(op_type), operator(op_type)]


## "a Kin [+]", "an Echo [*]".
static func signed_with_article(op_type: int) -> String:
	return "%s %s" % [article(op_type), signed(op_type)]
