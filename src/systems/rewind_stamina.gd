extends RefCounted
## RewindStamina: the rules of the rewind and of the stamina that pays for it
## (spec 15.19). Pure: no scene tree, no autoloads, no time of its own. The
## board (src/main/game_board.gd) asks it whether a rewind is allowed, spends
## through it and reports every resolved wave to it; the HUD's RewindControl
## (src/ui/rewind_control.gd) shows it.
##
##     const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
##     var stamina: RewindStamina = RewindStamina.new()     # starts at 3
##     stamina.begin_attempt(7)                 # level 7 loaded or restarted
##     if stamina.note_wave_resolved(1): ...    # wave 1 resolved: +1, if below 3
##                                              # and new for level 7 this launch
##     if stamina.refusal(false, wave_index, planning) == RewindStamina.REASON_NONE:
##         stamina.spend(false, wave_index)     # one wave back: costs 1
##
## THE RULES
##   Stamina is a whole number from 0 to MAX_STAMINA (3). A new instance has
##   MAX_STAMINA. It belongs to the running game, not to a level and not to
##   the save file: the one live instance is LevelManager.rewind_stamina (an
##   autoload outlives every level; nothing writes it to disk), so a new
##   launch starts at 3 again.
##   Costs (cost(to_first, wave_index)): one wave back costs COST_ONE (1),
##   back to wave 1 costs COST_FIRST (2). While wave 2 is being planned
##   (wave_index 1) "back to wave 1" IS one wave back, so it costs COST_ONE
##   too: every route to the same place has one price. A rewind is refused
##   (refusal() names why) when the board is not planning a wave (replay, end
##   of the level, no level), on wave 1 (nothing to go back to), and with
##   less stamina than the cost.
##   Recovery: +1, never above MAX_STAMINA, each time the player resolves a
##   wave that is further than any wave of THAT LEVEL resolved before in this
##   launch (note_wave_resolved(count): `count` = waves resolved so far, 1
##   for the first). The mark is kept per level for as long as this instance
##   lives (furthest_of(level); `furthest` is the mark of the current level),
##   so a given wave of a given level pays once per launch: rewinding and
##   playing a wave again, restarting the level, and leaving for another
##   level and coming back all give nothing. A wave reached with full stamina
##   still moves the mark (nothing is banked for later).
##   An attempt starts with begin_attempt(level_number): a level is loaded or
##   restarted. It resets `rewinds_used` only: never `stamina`, and never the
##   level's mark. Coming back from Settings continues the attempt:
##   resume_attempt() keeps the rewind count too (and raises the mark to the
##   waves the resumed board already resolved).
##   The hold: the Rewind button or key kept down for HOLD_SECONDS goes to
##   wave 1; ANY release before that is a tap (one wave back). The hold bar
##   starts to fill after HOLD_BAR_DELAY.
##
## `changed` is emitted after every change of stamina, furthest or
## rewinds_used. The texts (count_text(), describe(), refusal_text()) are the
## only wording of these rules on screen and for the screen reader; they
## come back in the active language (I18n, spec 15.22).

## Stamina, the furthest wave or the rewind count changed.
signal changed()

const I18n := preload("res://src/systems/i18n.gd")

const MAX_STAMINA: int = 3
## Price of going back one wave.
const COST_ONE: int = 1
## Price of going back to the planning of wave 1.
const COST_FIRST: int = 2
## Seconds the Rewind button or key is held for "back to wave 1".
const HOLD_SECONDS: float = 0.7
## Seconds of a press before the hold bar starts to fill. Only a look: a
## release at any time before HOLD_SECONDS is a tap (one wave back).
const HOLD_BAR_DELAY: float = 0.3

const REASON_NONE: StringName = &""
## The board is not planning a wave (replay, level over, no level).
const REASON_NOT_PLANNING: StringName = &"not_planning"
## Wave 1 is being planned: there is no earlier wave.
const REASON_FIRST_WAVE: StringName = &"first_wave"
## Less stamina than the rewind costs.
const REASON_NO_STAMINA: StringName = &"no_stamina"

## 0..MAX_STAMINA.
var stamina: int = MAX_STAMINA
## Most waves of the current level (attempt_level) resolved at any moment of
## this launch: the current level's entry of the per-level marks.
var furthest: int = 0
## Level of the current attempt (0 = none yet).
var attempt_level: int = 0
## Rewinds done in the current attempt (both kinds count 1).
var rewinds_used: int = 0

## level number (int) -> the furthest wave of that level reached in this
## launch (int). Never cleared: the instance lives as long as the game runs.
var _marks: Dictionary = {}


## A new attempt of level `level_number`: the level was loaded or restarted.
## Stamina and the level's furthest-wave mark are kept; only the rewind count
## starts again.
func begin_attempt(level_number: int) -> void:
	attempt_level = level_number
	furthest = furthest_of(level_number)
	rewinds_used = 0
	changed.emit()


## The board came back to an attempt (Settings round trip) with
## `waves_resolved` waves already resolved. Continues the attempt of the same
## level; a different level starts a new attempt. Either way the waves the
## board replayed to get there are not new.
func resume_attempt(level_number: int, waves_resolved: int) -> void:
	if attempt_level != level_number:
		attempt_level = level_number
		rewinds_used = 0
	furthest = maxi(furthest_of(level_number), maxi(0, waves_resolved))
	_marks[level_number] = furthest
	changed.emit()


## The furthest wave of `level_number` reached in this launch (0 = none).
func furthest_of(level_number: int) -> int:
	return int(_marks.get(level_number, 0))


## What a rewind costs while the wave with the 0-based `wave_index` is being
## planned: COST_ONE for one wave back, COST_FIRST for "back to wave 1",
## except on wave 2 (index 1), where wave 1 is one wave back and costs
## COST_ONE. Without an index: the list price.
static func cost(to_first: bool, wave_index: int = -1) -> int:
	return COST_FIRST if to_first and wave_index != 1 else COST_ONE


## Why a rewind is not possible now (REASON_NONE = it is). `wave_index` is
## the 0-based index of the wave being planned; `planning` is false during a
## replay, after the end and without a level.
func refusal(to_first: bool, wave_index: int, planning: bool) -> StringName:
	if not planning:
		return REASON_NOT_PLANNING
	if wave_index <= 0:
		return REASON_FIRST_WAVE
	if stamina < cost(to_first, wave_index):
		return REASON_NO_STAMINA
	return REASON_NONE


## True when refusal() is REASON_NONE.
func can_rewind(to_first: bool, wave_index: int, planning: bool) -> bool:
	return refusal(to_first, wave_index, planning) == REASON_NONE


## Pays for one rewind made while wave `wave_index` (0-based) is planned and
## counts it. Returns false, and changes nothing, when the stamina does not
## cover the cost.
func spend(to_first: bool, wave_index: int = -1) -> bool:
	var price: int = cost(to_first, wave_index)
	if stamina < price:
		return false
	stamina -= price
	rewinds_used += 1
	changed.emit()
	return true


## The player resolved a wave and has now resolved `waves_resolved` waves in
## this playthrough. Returns true when that is further than ever on this
## level in this launch AND a point of stamina came back.
func note_wave_resolved(waves_resolved: int) -> bool:
	if waves_resolved <= furthest:
		return false
	furthest = waves_resolved
	_marks[attempt_level] = furthest
	var gained: bool = stamina < MAX_STAMINA
	if gained:
		stamina += 1
	changed.emit()
	return gained


## Sets the stamina directly, clamped to 0..MAX_STAMINA (debug console).
func set_stamina(value: int) -> void:
	stamina = clampi(value, 0, MAX_STAMINA)
	changed.emit()


## "2 of 3".
func count_text() -> String:
	return I18n.t("%d of %d") % [stamina, MAX_STAMINA]


## "Stamina 2 of 3."
func spoken() -> String:
	return I18n.t("Stamina %s.") % count_text()


## One sentence for a refused rewind ("" for REASON_NONE). `wave_index` as
## in cost().
func refusal_text(reason: StringName, to_first: bool, wave_index: int = -1) -> String:
	match reason:
		REASON_NOT_PLANNING:
			return I18n.t("Rewind works only while you plan a wave.")
		REASON_FIRST_WAVE:
			return I18n.t("This is wave 1: there is no earlier wave to rewind to.")
		REASON_NO_STAMINA:
			var price: int = cost(to_first, wave_index)
			if to_first and price == COST_FIRST:
				return I18n.t("Not enough stamina: going back to wave 1 costs %d, %s left. Stamina comes back when you get further in a level than before.") % [
					price, count_text()]
			return I18n.t("Not enough stamina: a rewind costs %d, %s left. Stamina comes back when you get further in a level than before.") % [
				price, count_text()]
	return ""


## refusal_text() for the status line, as [whole, short, tiny] (the HUD
## writes the longest that fits): what is wrong in everyday words, without
## the prices, which the button's description and the spoken text keep.
## `wave_follows`: REASON_NOT_PLANNING's short forms send the player to wait
## for the pulse's end, which helps only while another wave follows that
## pulse. After the last one nothing can be rewound (false): the whole
## sentence stands in every length.
static func refusal_forms(reason: StringName, wave_follows: bool = true) -> PackedStringArray:
	match reason:
		REASON_NOT_PLANNING:
			var whole: String = I18n.t("Rewind works only while you plan a wave.")
			var wait: String = I18n.t("Wait for the pulse to end.") if wave_follows else whole
			return PackedStringArray([whole, wait, wait])
		REASON_FIRST_WAVE:
			var first: String = I18n.t("This is the first wave.")
			return PackedStringArray([I18n.t("This is wave 1: there is no earlier wave to rewind to."), first, first])
		REASON_NO_STAMINA:
			# The dots under the button's word, which level 30's lesson names.
			return PackedStringArray([I18n.t("Rewind has too few dots left. They come back when you get further than before."),
				I18n.t("Rewind has too few dots left."), I18n.t("Too few dots left.")])
	return PackedStringArray(["", "", ""])


## What a refused rewind says on a level with one wave, whatever the reason,
## as [whole, short, tiny]: there is never one to go back to, and no wave is
## named (waves are taught on level 11).
static func one_wave_forms() -> PackedStringArray:
	var short: String = I18n.t("Nothing to rewind.")
	return PackedStringArray([I18n.t("There is nothing to rewind on this level."), short, short])


## The accessible description of the Rewind button (`to_first` false) or of
## the To wave 1 button (true): what it does, what it costs now, what is
## left, and, when it is refused, why.
func describe(to_first: bool, wave_index: int, planning: bool) -> String:
	var text: String = ""
	var first_price: int = cost(true, wave_index)
	if to_first:
		if first_price == COST_ONE:
			text = I18n.t("Goes back to the planning of wave 1, with the pieces as they were when wave 1 was fired. Costs %d stamina here, the same as one wave back, %s left.") % [
				first_price, count_text()]
		else:
			text = I18n.t("Goes back to the planning of wave 1, with the pieces as they were when wave 1 was fired. Costs %d stamina, %s left.") % [
				first_price, count_text()]
	elif first_price == COST_ONE:
		text = I18n.t("Rewind one wave, to wave 1. Costs %d stamina, %s left. Holding, or To wave 1, does the same here and also costs %d.") % [COST_ONE, count_text(), first_price]
	else:
		text = I18n.t("Rewind one wave. Costs %d stamina, %s left. Hold, or use To wave 1, to go back to the first wave for %d.") % [COST_ONE, count_text(), first_price]
	var reason: StringName = refusal(to_first, wave_index, planning)
	if reason != REASON_NONE:
		text = "%s %s" % [refusal_text(reason, to_first, wave_index), text]
	return text
