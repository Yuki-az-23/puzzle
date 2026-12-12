extends RefCounted
## HudReveal: which HUD controls a level shows (simpler start). Pure: no
## scene tree, no autoloads. A control appears on the level that introduces
## it and stays from there on; a control that only makes sense with some
## level data (a tray tile, the chaos gauge, the combo goals, the wave timer)
## follows that data on every level.
##
##     const HudReveal := preload("res://src/systems/hud_reveal.gd")
##     hud.apply_reveal(HudReveal.shown_controls(level, show_all, timer_off))
##     if HudReveal.shown(&"RemoveButton", level): ...
##
## THE IDS are the HUD's node names (src/ui/hud.gd, src/ui/operator_tray.gd):
##   PulseButton, HintButton, TutorialButton, RestartButton, MenuButton,
##   SettingsButton, WaveIndicator        always (ALWAYS)
##   RotateButton                          from level 5 (Turn; spec 15.40
##                                         renumbered the levels)
##   ParChip                               from level 5: the par chip on
##                                         the count line ("Kin 2 · best 1",
##                                         spec 15.38, src/ui/par_chip.gd)
##   ScoreDisplay                          from level 10
##   RemoveButton, RewindControl           from level 20 (BY_LEVEL)
##   AdderButton, SubtractorButton, MultiplierButton, DividerButton
##                                         the tray tiles (TILE_IDS): while
##                                         the level's stock of that type > 0
##   EntropyGauge                          while level.entropy_enabled
##   ComboGoals                            while the level requires combos
##   PulseTimer                            the countdown on the Pulse button
##                                         (src/ui/pulse_face.gd; the id
##                                         kept its old node's name): on
##                                         every level (every level has a
##                                         countdown, spec 15.36) while
##                                         level.has_auto_pulse() and the
##                                         player's timer setting is not Off
## `show_all` (the player's "Show all controls", Task 8) shows every BY_LEVEL
## row on every level; the data rows stay as the level's data says.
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
## a tutorial step highlights. "tray" and "collectors" point at parts
## (OperatorTray, ObserversReadout) that are always shown and are not ids of
## the reveal: shown() is true for them (FIXED_IDS). "wave" points at the
## WaveIndicator, which speaks the whole wave (the chips were dropped, spec 15.34).

const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")

## Shown on every level.
const ALWAYS: Array[StringName] = [
	&"PulseButton", &"HintButton", &"TutorialButton", &"RestartButton",
	&"MenuButton", &"SettingsButton", &"WaveIndicator",
]

## Shown from the level number given on.
const BY_LEVEL: Dictionary[StringName, int] = {
	&"RotateButton": 5,
	&"ParChip": 5,
	&"ScoreDisplay": 10,
	&"RemoveButton": 20,
	&"RewindControl": 20,
}

## The tray tiles by GameTypes.OpType (OperatorTray names them
## "%sButton" % GameTypes.op_id_name(op_type)).
const TILE_IDS: Array[StringName] = [
	&"AdderButton", &"SubtractorButton", &"MultiplierButton", &"DividerButton",
]

## Shown by the level's data (besides the tiles).
const DATA_IDS: Array[StringName] = [&"EntropyGauge", &"ComboGoals", &"PulseTimer"]

## Every id the reveal decides, in the HUD's order.
const CONTROL_IDS: Array[StringName] = [
	&"PulseButton", &"HintButton", &"TutorialButton", &"RestartButton",
	&"MenuButton", &"SettingsButton", &"WaveIndicator",
	&"RotateButton", &"ParChip", &"ScoreDisplay", &"RemoveButton", &"RewindControl",
	&"AdderButton", &"SubtractorButton", &"MultiplierButton", &"DividerButton",
	&"EntropyGauge", &"ComboGoals", &"PulseTimer",
]

## Containers that are always shown and that the reveal never hides.
const FIXED_IDS: Array[StringName] = [&"OperatorTray", &"ObserversReadout"]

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
}


## Whether `level` shows `control` (an id above; true for FIXED_IDS, false
## for an unknown id). `show_all` shows every BY_LEVEL row; `timer_off`
## hides the countdown (&"PulseTimer") and nothing else.
static func shown(control: StringName, level: LevelData, show_all: bool = false, timer_off: bool = false) -> bool:
	if ALWAYS.has(control) or FIXED_IDS.has(control):
		return true
	if BY_LEVEL.has(control):
		return show_all or (level != null and level.number >= BY_LEVEL[control])
	if level == null:
		return false
	var tile: int = TILE_IDS.find(control)
	if tile >= 0:
		return level.stock_of(tile) > 0
	match control:
		&"EntropyGauge":
			return level.entropy_enabled
		&"ComboGoals":
			return not level.required_combos.is_empty()
		&"PulseTimer":
			return not timer_off and level.has_auto_pulse()
	return false


## Every id of CONTROL_IDS that `level` shows, in CONTROL_IDS order.
static func shown_controls(level: LevelData, show_all: bool = false, timer_off: bool = false) -> Array[StringName]:
	var result: Array[StringName] = []
	for control: StringName in CONTROL_IDS:
		if shown(control, level, show_all, timer_off):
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
