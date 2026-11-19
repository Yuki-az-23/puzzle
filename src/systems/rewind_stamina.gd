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
##     if stamina.refusal(false, wave_index, planning) == RewindStamina.REASON_NONE:
##         stamina.spend(false)                 # one wave back: costs 1
##
## THE RULES
##   Stamina is a whole number from 0 to MAX_STAMINA (3). A new instance has
##   MAX_STAMINA. It belongs to the running game, not to a level and not to
##   the save file: the one live instance is LevelManager.rewind_stamina (an
##   autoload outlives every level; nothing writes it to disk), so a new
##   launch starts at 3 again.
##   Costs: one wave back costs COST_ONE (1), back to wave 1 costs COST_FIRST
##   (2). A rewind is refused (refusal() names why) when the board is not
##   planning a wave (replay, end of the level, no level), on wave 1 (nothing
##   to go back to), and with less stamina than the cost.
##   Recovery: +1, never above MAX_STAMINA, each time the player resolves a
##   wave that is further than any wave resolved before in the CURRENT ATTEMPT
##   (note_wave_resolved(count): `count` = waves resolved so far, 1 for the
##   first). `furthest` remembers that mark, so rewinding and playing the same
##   wave again gives nothing back, however often it is done. A wave reached
##   with full stamina still moves the mark (nothing is banked for later).
##   An attempt starts with begin_attempt(level_number): a level is loaded or
##   restarted. It resets `furthest` and `rewinds_used`, never `stamina`.
##   Coming back from Settings continues the attempt: resume_attempt() keeps
##   the mark (and raises it to the waves the resumed board already resolved),
##   so the Settings round trip cannot be used to earn stamina twice.
##
## `changed` is emitted after every change of stamina, furthest or
## rewinds_used. The texts (count_text(), describe(), refusal_text()) are the
## only wording of these rules on screen and for the screen reader.

## Stamina, the furthest wave or the rewind count changed.
signal changed()

const MAX_STAMINA: int = 3
## Price of going back one wave.
const COST_ONE: int = 1
## Price of going back to the planning of wave 1.
const COST_FIRST: int = 2
## Seconds the Rewind button or key is held for "back to wave 1".
const HOLD_SECONDS: float = 0.7
## A press released within this time is a tap (one wave back); a longer one
## that ends before HOLD_SECONDS is a cancelled hold and does nothing.
const TAP_SECONDS: float = 0.3

const REASON_NONE: StringName = &""
## The board is not planning a wave (replay, level over, no level).
const REASON_NOT_PLANNING: StringName = &"not_planning"
## Wave 1 is being planned: there is no earlier wave.
const REASON_FIRST_WAVE: StringName = &"first_wave"
## Less stamina than the rewind costs.
const REASON_NO_STAMINA: StringName = &"no_stamina"

## 0..MAX_STAMINA.
var stamina: int = MAX_STAMINA
## Most waves resolved at any moment of the current attempt.
var furthest: int = 0
## Level of the current attempt (0 = none yet).
var attempt_level: int = 0
## Rewinds done in the current attempt (both kinds count 1).
var rewinds_used: int = 0


## A new attempt of level `level_number`: the level was loaded or restarted.
## Stamina is kept.
func begin_attempt(level_number: int) -> void:
	attempt_level = level_number
	furthest = 0
	rewinds_used = 0
	changed.emit()


## The board came back to an attempt (Settings round trip) with
## `waves_resolved` waves already resolved. Continues the attempt of the same
## level; a different level starts a new attempt. Either way the waves the
## board replayed to get there are not new.
func resume_attempt(level_number: int, waves_resolved: int) -> void:
	if attempt_level != level_number:
		attempt_level = level_number
		furthest = 0
		rewinds_used = 0
	furthest = maxi(furthest, maxi(0, waves_resolved))
	changed.emit()


## COST_FIRST for "back to wave 1", COST_ONE for one wave back.
static func cost(to_first: bool) -> int:
	return COST_FIRST if to_first else COST_ONE


## Why a rewind is not possible now (REASON_NONE = it is). `wave_index` is
## the 0-based index of the wave being planned; `planning` is false during a
## replay, after the end and without a level.
func refusal(to_first: bool, wave_index: int, planning: bool) -> StringName:
	if not planning:
		return REASON_NOT_PLANNING
	if wave_index <= 0:
		return REASON_FIRST_WAVE
	if stamina < cost(to_first):
		return REASON_NO_STAMINA
	return REASON_NONE


## True when refusal() is REASON_NONE.
func can_rewind(to_first: bool, wave_index: int, planning: bool) -> bool:
	return refusal(to_first, wave_index, planning) == REASON_NONE


## Pays for one rewind and counts it. Returns false, and changes nothing,
## when the stamina does not cover the cost.
func spend(to_first: bool) -> bool:
	var price: int = cost(to_first)
	if stamina < price:
		return false
	stamina -= price
	rewinds_used += 1
	changed.emit()
	return true


## The player resolved a wave and has now resolved `waves_resolved` waves in
## this playthrough. Returns true when that is further than ever in this
## attempt AND a point of stamina came back.
func note_wave_resolved(waves_resolved: int) -> bool:
	if waves_resolved <= furthest:
		return false
	furthest = waves_resolved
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
	return "%d of %d" % [stamina, MAX_STAMINA]


## "Stamina 2 of 3."
func spoken() -> String:
	return "Stamina %s." % count_text()


## One sentence for a refused rewind ("" for REASON_NONE).
func refusal_text(reason: StringName, to_first: bool) -> String:
	match reason:
		REASON_NOT_PLANNING:
			return "Rewind works only while you plan a wave."
		REASON_FIRST_WAVE:
			return "This is wave 1: there is no earlier wave to rewind to."
		REASON_NO_STAMINA:
			return "Not enough stamina: %s costs %d, %s left. Stamina comes back when you get further than before." % [
				"going back to wave 1" if to_first else "a rewind", cost(to_first), count_text()]
	return ""


## The accessible description of the Rewind button (`to_first` false) or of
## the To wave 1 button (true): what it does, what it costs, what is left,
## and, when it is refused, why.
func describe(to_first: bool, wave_index: int, planning: bool) -> String:
	var text: String = ""
	if to_first:
		text = "Goes back to the planning of wave 1, with the operators as they were when wave 1 was fired. Costs %d stamina, %s left." % [COST_FIRST, count_text()]
	else:
		text = "Rewind one wave. Costs %d stamina, %s left. Hold, or use To wave 1, to go back to the first wave for %d." % [COST_ONE, count_text(), COST_FIRST]
	var reason: StringName = refusal(to_first, wave_index, planning)
	if reason != REASON_NONE:
		text = "%s %s" % [refusal_text(reason, to_first), text]
	return text
