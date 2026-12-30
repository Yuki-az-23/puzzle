extends RefCounted
## HudReveal: which HUD controls a level shows (simpler start). Pure: no
## scene tree, no autoloads. A control appears on the level that introduces
## it and stays from there on; a control that only makes sense with some
## level data (a tray tile, the chaos gauge, the combo goals, the wave timer)
## follows that data on every level.
##
##     const HudReveal := preload("res://src/systems/hud_reveal.gd")
##     hud.apply_reveal(HudReveal.shown_controls(level, show_all, timer_off))
##     if HudReveal.shown(&"RewindControl", level): ...
##
## THE IDS are the HUD's node names (src/ui/hud.gd, src/ui/operator_tray.gd):
##   HintButton, TutorialButton, RestartButton, MenuButton, SettingsButton
##                                         always (ALWAYS)
##   PulseButton                           while level.has_auto_pulse() (data
##                                         row; first world design: the
##                                         pulse is also fired by a tap on an
##                                         Observer, so a level with no
##                                         countdown may lose the button)
##   WaveIndicator                         while level.turns > 1 (data row)
##   ObserversReadout                      "how many Observers have their
##                                         number" while the level has more
##                                         than one (data row). With one its
##                                         ring says all of it, and "Observer
##                                         0/1" over a ring with "0/3" read as
##                                         two numbers for one thing (three of
##                                         three new readers, 2026-12-24).
##   ParChip                               the par chip on the count line
##                                         ("Kin 2 · best 1", spec 15.38,
##                                         src/ui/par_chip.gd). On a level
##                                         that stars by pieces
##                                         (level.stars_by_pieces) a data
##                                         row: shown once the level has been
##                                         won (`won_before`), never by
##                                         show_all; on BEST_TAUGHT (level
##                                         10, "fewer Kin earn more stars")
##                                         from the first visit, because the
##                                         number is what that level teaches.
##                                         On a score level BY_LEVEL, from
##                                         level 15: one after the countdown
##                                         step, so that the clock comes
##                                         alone (audit 2026-12-22, H).
##   ScoreDisplay                          from level 12, whose tutorial
##                                         points at it ("Points earn the
##                                         stars"): 11 is the first level
##                                         whose stars come from points;
##                                         never on a level that stars by
##                                         pieces, not even with show_all
##   RewindControl                         from level 30, whose tutorial
##                                         points at it (29 teaches the cap
##                                         of 9 alone)
##   TurnKey, RemoveKey                    KEY WORDS: no control, only the
##                                         key line's words "R turn" (from
##                                         level 14) and "X remove" (from 30)
##                                         on a device with a keyboard. The
##                                         round Turn and Remove buttons are
##                                         gone (audit 2026-12-22, spec 15.34
##                                         amended): they stood on the board's
##                                         cells and took the taps meant for
##                                         them.
##   AdderButton, SubtractorButton, MultiplierButton, DividerButton
##                                         the tray tiles (TILE_IDS): while
##                                         the level's stock of that type > 0
##   EntropyGauge                          while level.entropy_enabled
##   ComboGoals                            while the level requires combos
##   PulseTimer                            the countdown on the Pulse button
##                                         (src/ui/pulse_face.gd; the id
##                                         kept its old node's name): while
##                                         level.has_auto_pulse() (every
##                                         level from the countdown step,
##                                         GameTypes.FIRST_COUNTDOWN_LEVEL,
##                                         has a countdown, spec 15.36 as
##                                         moved by the first world Part A;
##                                         levels 1-13 have neither it nor a
##                                         Pulse button) and the player's
##                                         timer setting is not Off
## `show_all` (the player's "Show controls early", Task 8) shows every BY_LEVEL
## row on every level; the data rows (PulseButton, WaveIndicator,
## ObserversReadout, the tiles, the gauge, the combo goals, the countdown, and
## the piece-level ParChip)
## stay as the level's data says, and ScoreDisplay stays off on a level that
## stars by pieces.
## `won_before` is whether the player has won the level before (the board
## passes `SaveManager.get_stars(n) > 0`); it only matters to the ParChip of
## a piece-star level.
## `timer_off` is the player's "Auto-pulse timer" setting at Off: the caller
## passes `SettingsManager.auto_pulse_timer == &"off"` (this script reads no
## autoload). It hides only the countdown, on every level, and `show_all`
## does not show a countdown it hides.
## The TutorialButton row is the reveal's part only: the HUD still hides
## the pill on a level with nothing to show (Hud.set_tutorial_available()).
## The keys of a hidden control keep working (X, F5, T, H, B, 1-4 refuse a
## type the level does not offer as before); hiding changes the screen only.
##
## POINT_TARGET_IDS maps each TutorialData.POINT_TARGETS id to the HUD node
## a tutorial step highlights. "tray" points at a part (OperatorTray) that is
## always shown and is no id of the reveal: shown() is true for it
## (FIXED_IDS). "wave" points at the
## WaveIndicator, which speaks the whole wave (the chips were dropped, spec 15.34).

const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")

## Shown on every level.
const ALWAYS: Array[StringName] = [
	&"HintButton", &"TutorialButton", &"RestartButton", &"MenuButton",
	&"SettingsButton",
]

## Shown from the level number given on.
const BY_LEVEL: Dictionary[StringName, int] = {
	&"ScoreDisplay": 12,
	&"TurnKey": 14,
	&"ParChip": 15,
	&"RemoveKey": 30,
	&"RewindControl": 30,
}

## The level that stars by pieces and teaches the best count: its ParChip is
## there from the first visit.
const BEST_TAUGHT: int = GameTypes.FIRST_STRETCH_LAST

## KEY WORDS: the ids of BY_LEVEL that are words of the key line and have no
## control of their own (Hud.KEY_LINE_IDS).
const KEY_WORD_IDS: Array[StringName] = [&"TurnKey", &"RemoveKey"]

## The tray tiles by GameTypes.OpType (OperatorTray names them
## "%sButton" % GameTypes.op_id_name(op_type)).
const TILE_IDS: Array[StringName] = [
	&"AdderButton", &"SubtractorButton", &"MultiplierButton", &"DividerButton",
]

## Shown by the level's data (besides the tiles).
const DATA_IDS: Array[StringName] = [
	&"PulseButton", &"WaveIndicator", &"ObserversReadout", &"EntropyGauge", &"ComboGoals", &"PulseTimer",
]

## Every id the reveal decides, in the HUD's order.
const CONTROL_IDS: Array[StringName] = [
	&"PulseButton", &"HintButton", &"TutorialButton", &"RestartButton",
	&"MenuButton", &"SettingsButton", &"WaveIndicator", &"ObserversReadout",
	&"TurnKey", &"ParChip", &"ScoreDisplay", &"RemoveKey", &"RewindControl",
	&"AdderButton", &"SubtractorButton", &"MultiplierButton", &"DividerButton",
	&"EntropyGauge", &"ComboGoals", &"PulseTimer",
]

## Containers that are always shown and that the reveal never hides.
const FIXED_IDS: Array[StringName] = [&"OperatorTray"]

## TutorialData.POINT_TARGETS id -> the HUD node name it highlights (as the
## board's GameBoard.open_tutorial() maps them).
const POINT_TARGET_IDS: Dictionary = {
	&"tray": &"OperatorTray",
	&"wave": &"WaveIndicator",
	&"pulse": &"PulseButton",
	&"gauge": &"EntropyGauge",
	&"score": &"ScoreDisplay",
	&"collectors": &"ObserversReadout",
	&"hint": &"HintButton",
	&"rewind": &"RewindControl",
	&"pieces": &"ParChip",
}


## Whether `level` shows `control` (an id above; true for FIXED_IDS, false
## for an unknown id). `show_all` shows every BY_LEVEL row; `timer_off`
## hides the countdown (&"PulseTimer") and nothing else. `won_before`: see
## the header (the ParChip of a piece-star level).
static func shown(control: StringName, level: LevelData, show_all: bool = false, timer_off: bool = false, won_before: bool = false) -> bool:
	if ALWAYS.has(control) or FIXED_IDS.has(control):
		return true
	if level != null and level.stars_by_pieces:
		if control == &"ScoreDisplay":
			return false
		if control == &"ParChip":
			return won_before or level.number == BEST_TAUGHT
	if BY_LEVEL.has(control):
		return show_all or (level != null and level.number >= BY_LEVEL[control])
	if level == null:
		return false
	var tile: int = TILE_IDS.find(control)
	if tile >= 0:
		return level.stock_of(tile) > 0
	match control:
		&"PulseButton":
			return level.has_auto_pulse()
		&"WaveIndicator":
			return level.turns > 1
		&"ObserversReadout":
			return level.collectors.size() > 1
		&"EntropyGauge":
			return level.entropy_enabled
		&"ComboGoals":
			return not level.required_combos.is_empty()
		&"PulseTimer":
			return not timer_off and level.has_auto_pulse()
	return false


## Every id of CONTROL_IDS that `level` shows, in CONTROL_IDS order.
static func shown_controls(level: LevelData, show_all: bool = false, timer_off: bool = false, won_before: bool = false) -> Array[StringName]:
	var result: Array[StringName] = []
	for control: StringName in CONTROL_IDS:
		if shown(control, level, show_all, timer_off, won_before):
			result.append(control)
	return result


## The BY_LEVEL ids that appear first on level `level_number` (tests only;
## it makes no text).
static func new_on(level_number: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for control: StringName in CONTROL_IDS:
		if BY_LEVEL.has(control) and BY_LEVEL[control] == level_number:
			result.append(control)
	return result
