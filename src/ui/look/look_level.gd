extends RefCounted
## LookLevel: which parts of the landing page's look are drawn, for the
## player's Graphics setting (Full / Light), reduced motion and high
## contrast (look port design sections 5 and 8; plan 2026-11-24 T2). Pure:
## static functions over plain values, no scene tree, no autoloads. Every
## view asks it; nothing else decides a level.
##
##     const LookLevel := preload("res://src/ui/look/look_level.gd")
##     var level: StringName = LookLevel.effective(settings.graphics,
##         settings.reduced_motion, settings.high_contrast_mode)
##     if LookLevel.aura_shader(level): ...
##
## The Graphics setting (SettingsManager.graphics) is one of GRAPHICS_LEVELS:
## FULL (the default on every device) or LIGHT. effective() folds it with the
## two accessibility settings into one of FULL, LIGHT, REDUCED or CONTRAST:
## high contrast beats reduced motion, which beats Light, which beats Full.
##
## Design section 8, row by row (the queries below):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   aura_shown          yes       yes       no        no
##   aura_shader         yes       no (texture aura)  -          -
##   grain_shown         yes       yes       yes       no
##   grain_steps         yes (14/s) no (still) no (still) -
##   film_shown          yes       yes       yes       no   (film grain, vignette)
##   halos_shown         yes       yes       no        no   (Emitter breath, halos)
##   reflection_shown    yes       no        no        no   (landscape only: the caller)
##   wash_shown          yes       no        no        no   (tint wash)
##   wave_shader         yes       no (vertex bands)  no (bands, in steps)  no
##   stage_shader        yes       yes       yes (time held)  no (flat bg.base)
##   stage_time_held     no        no        yes       -
##   stage_operators     yes       no        no        no   (the stage shader's
##                                                          per-operator light)

const I18n := preload("res://src/systems/i18n.gd")

## The Graphics setting's values (SettingsManager.graphics).
const FULL: StringName = &"full"
const LIGHT: StringName = &"light"
const GRAPHICS_LEVELS: Array[StringName] = [FULL, LIGHT]
const GRAPHICS_DEFAULT: StringName = FULL

## The two effective levels beyond the setting's own.
const REDUCED: StringName = &"reduced"
const CONTRAST: StringName = &"contrast"
const LEVELS: Array[StringName] = [FULL, LIGHT, REDUCED, CONTRAST]

## Steps a second of the stepping grain at Full (the page's own rate).
const GRAIN_STEPS_PER_SEC: float = 14.0


## The level to draw at: high contrast, then reduced motion, then the
## setting (anything unknown reads as the default, Full).
static func effective(graphics: StringName, reduced_motion: bool, high_contrast: bool) -> StringName:
	if high_contrast:
		return CONTRAST
	if reduced_motion:
		return REDUCED
	return LIGHT if graphics == LIGHT else FULL


## The same, read from a SettingsManager (or anything with its three
## properties); FULL when there is none.
static func of_settings(settings: Object) -> StringName:
	if settings == null:
		return FULL
	return effective(StringName(str(settings.get(&"graphics"))),
		bool(settings.get(&"reduced_motion")), bool(settings.get(&"high_contrast_mode")))


## The setting's name in the player's language.
static func graphics_label(graphics: StringName) -> String:
	if graphics == LIGHT:
		return I18n.t_noted("Light (graphics level)")
	return I18n.t_noted("Full (graphics level)")


## An operator's aura is drawn at all.
static func aura_shown(level: StringName) -> bool:
	return level == FULL or level == LIGHT


## The aura is the operator's own shader (else the texture aura).
static func aura_shader(level: StringName) -> bool:
	return level == FULL


## The film grain is drawn.
static func grain_shown(level: StringName) -> bool:
	return level != CONTRAST


## The grain steps (GRAIN_STEPS_PER_SEC); else it is still.
static func grain_steps(level: StringName) -> bool:
	return level == FULL


## The film layer (grain and vignette) is drawn.
static func film_shown(level: StringName) -> bool:
	return level != CONTRAST


## Emitter breath and the pieces' halos.
static func halos_shown(level: StringName) -> bool:
	return level == FULL or level == LIGHT


## The pills' soft floor reflection (the caller adds: landscape only).
static func reflection_shown(level: StringName) -> bool:
	return level == FULL


## The tint wash of a lit operator.
static func wash_shown(level: StringName) -> bool:
	return level == FULL


## The pulse is the wave shader (else the vertex bands).
static func wave_shader(level: StringName) -> bool:
	return level == FULL


## The stage is the page's shader (else the flat bg.base).
static func stage_shader(level: StringName) -> bool:
	return level != CONTRAST


## The stage shader's time stands still (reduced motion).
static func stage_time_held(level: StringName) -> bool:
	return level == REDUCED


## The stage shader lights the operators itself (no work per operator at
## Light; no aura at all under reduced motion or high contrast).
static func stage_operators(level: StringName) -> bool:
	return level == FULL
