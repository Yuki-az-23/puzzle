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
##
## Particles (design spec 15.33, game-look spec section 7 as amended
## 2026-11-27):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   bead_shown          yes       yes       yes (still)  no (the flat shape,
##                                                          fill pattern, core)
##   rings_per_particle  3         1         0         0    (the lead of a stack;
##                                                          the caller lowers it
##                                                          for small or many)
##   meeting_thread      yes       no        no        no   (thread, ring colour)
##   meeting_tint        yes       yes       no        no   (the other's halo tint)
##
## The board's guide glow on a guided level (simpler start, GameBoard GUIDE):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   guide_glow          breath    breath    steady    edge (focus.ring on the
##                                                          cell's glass)
##
## The follow-me demo on levels 1-28 (follow design 4.4; the board's FOLLOW
## block and its painter):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   follow_motion       play      play      still     play (still when
##                                                     reduced motion is on)
##   follow_ghost        glass     glass     glass     outline (focus.ring,
##                                                     the cursor ring's
##                                                     width, pill alpha 0.6)
##     follow_motion(level, reduced_motion) also takes the reduced motion
##     setting itself, because CONTRAST wins over REDUCED in effective().
##
## The countdown line on the Pulse button (spec 15.34 / 15.36, Part D;
## src/ui/pulse_face.gd):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   pulse_line          drain     drain     step      outlined (the empty
##                                                     track has a 2 px
##                                                     line.control outline)
##     step: the line moves in whole seconds. The face takes the step from
##     the reduced motion setting itself, so it steps in high contrast too.
##
## The Observer's forecast and ready look (first world, Parts D and E;
## GridCell FORECAST AND READY):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   observer_breath     yes       yes       no        no   (the ready
##                                                     Observer's own
##                                                     light.solus halo, a
##                                                     6 s breath; the
##                                                     triangle stays)
##   observer_ghost      glass     glass     glass     outline (the forecast's
##                                                     ghost arc: a faint
##                                                     band, or its two edges)
##   observer_spill      glow      glow      plain     outline (too many: an
##                                                     arc outside the track
##                                                     with softer arcs round
##                                                     it, alone, or its two
##                                                     edges)
##     The ghost and the spill jump under reduced motion; the cell takes that
##     from the reduced motion setting itself (as its fill).
##
## The title screen (entry menu plan 1.2, owner's answer 2):
##                       FULL      LIGHT     REDUCED   CONTRAST
##   title_stage         living    none      still     still
##     living: the stage band with two takes passing each other (TitleStage);
##     none:   no stage, the centred Quiet layout whose four pills light in
##             turn; still: the stage band with one still picture.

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

## How the countdown line on Pulse is drawn (pulse_line()).
const PULSE_LINE_DRAIN: StringName = &"drain"
const PULSE_LINE_STEP: StringName = &"step"
const PULSE_LINE_OUTLINED: StringName = &"outlined"
const PULSE_LINES: Array[StringName] = [PULSE_LINE_DRAIN, PULSE_LINE_STEP, PULSE_LINE_OUTLINED]

## What the title screen's stage shows (title_stage()).
const TITLE_LIVING: StringName = &"living"
const TITLE_NONE: StringName = &"none"
const TITLE_STILL: StringName = &"still"
const TITLE_STAGES: Array[StringName] = [TITLE_LIVING, TITLE_NONE, TITLE_STILL]

## How the guide glow is drawn (guide_glow()).
const GUIDE_BREATH: StringName = &"breath"
const GUIDE_STEADY: StringName = &"steady"
const GUIDE_EDGE: StringName = &"edge"
const GUIDE_GLOWS: Array[StringName] = [GUIDE_BREATH, GUIDE_STEADY, GUIDE_EDGE]

## Whether the follow-me demo moves (follow_motion()).
const FOLLOW_PLAY: StringName = &"play"
const FOLLOW_STILL: StringName = &"still"
const FOLLOW_MOTIONS: Array[StringName] = [FOLLOW_PLAY, FOLLOW_STILL]

## How the follow-me demo's ghost pill is drawn (follow_ghost()).
const GHOST_GLASS: StringName = &"glass"
const GHOST_OUTLINE: StringName = &"outline"
const FOLLOW_GHOSTS: Array[StringName] = [GHOST_GLASS, GHOST_OUTLINE]

## How the spill of an Observer's too-many forecast is drawn
## (observer_spill()); its ghost arc uses GHOST_GLASS / GHOST_OUTLINE.
const SPILL_GLOW: StringName = &"glow"
const SPILL_PLAIN: StringName = &"plain"
const SPILL_OUTLINE: StringName = &"outline"
const OBSERVER_SPILLS: Array[StringName] = [SPILL_GLOW, SPILL_PLAIN, SPILL_OUTLINE]

## Rings round a lead particle (spec 15.33): the most a level draws.
const RINGS_FULL: int = 3
const RINGS_LIGHT: int = 1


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


## A particle is the glass bead (spec 15.33); else today's flat shape with
## its fill pattern, thick outline and core, which high contrast keeps.
static func bead_shown(level: StringName) -> bool:
	return level == FULL or level == LIGHT or level == REDUCED


## The most rings round one lead particle: RINGS_FULL, RINGS_LIGHT, or none
## (a ring is additive light, so none under reduced motion or in high
## contrast). The caller draws fewer on a small bead or a crowded board.
static func rings_per_particle(level: StringName) -> int:
	if level == FULL:
		return RINGS_FULL
	if level == LIGHT:
		return RINGS_LIGHT
	return 0


## Two particles of different types that meet are joined by a thread, and
## their rings lean to each other's colour.
static func meeting_thread(level: StringName) -> bool:
	return level == FULL


## Two particles that meet each take a halo tint of the other's colour.
static func meeting_tint(level: StringName) -> bool:
	return level == FULL or level == LIGHT


## How a guided level's guide glow is drawn (simpler start; GUIDE_GLOWS):
## a slow breath at Full and Light, a steady light under reduced motion, an
## edge on the cell's glass in high contrast. An unknown level reads as Full.
static func guide_glow(level: StringName) -> StringName:
	if level == CONTRAST:
		return GUIDE_EDGE
	if level == REDUCED:
		return GUIDE_STEADY
	return GUIDE_BREATH


## Whether the follow-me demo moves (FOLLOW_MOTIONS): it plays at Full,
## Light and in high contrast, and shows its still marks under reduced
## motion. `reduced_motion` is the setting itself: in high contrast the level
## is CONTRAST whatever that setting says, so the level alone cannot answer.
## An unknown level reads as Full.
static func follow_motion(level: StringName, reduced_motion: bool) -> StringName:
	if reduced_motion or level == REDUCED:
		return FOLLOW_STILL
	return FOLLOW_PLAY


## How the follow-me demo's ghost pill is drawn (FOLLOW_GHOSTS): glass, and
## in high contrast an outline (focus.ring at the cursor ring's width, the
## pill at alpha 0.6). An unknown level reads as Full.
static func follow_ghost(level: StringName) -> StringName:
	if level == CONTRAST:
		return GHOST_OUTLINE
	return GHOST_GLASS


## The ready Observer breathes in its own light.solus halo (first world,
## Part E): at Full and Light only; it is light, so none under reduced
## motion or in high contrast, where the triangle alone says ready. An
## unknown level does not breathe.
static func observer_breath(level: StringName) -> bool:
	return level == FULL or level == LIGHT


## How an Observer's forecast ghost arc is drawn (first world, Part D;
## GHOST_GLASS / GHOST_OUTLINE): a faint glass band, and in high contrast an
## outline, its two edges. An unknown level reads as Full.
static func observer_ghost(level: StringName) -> StringName:
	if level == CONTRAST:
		return GHOST_OUTLINE
	return GHOST_GLASS


## How the spill of an Observer's too-many forecast is drawn (first world,
## Part D; OBSERVER_SPILLS): a glow at Full and Light, a plain arc under
## reduced motion, an outline (its two edges) in high contrast. Never red or
## the good colour: the cell draws it in the light of its ring. An unknown
## level reads as Full.
static func observer_spill(level: StringName) -> StringName:
	if level == CONTRAST:
		return SPILL_OUTLINE
	if level == REDUCED:
		return SPILL_PLAIN
	return SPILL_GLOW


## How the countdown line on Pulse is drawn (PULSE_LINES): it drains at Full
## and Light, steps in whole seconds under reduced motion, and its track is
## outlined in high contrast. Never a pulse or a flash. An unknown level
## reads as Full.
static func pulse_line(level: StringName) -> StringName:
	if level == CONTRAST:
		return PULSE_LINE_OUTLINED
	if level == REDUCED:
		return PULSE_LINE_STEP
	return PULSE_LINE_DRAIN


## What the title screen's stage shows (TITLE_STAGES): the living stage at
## Full, none at Light (the Quiet layout), the still picture under reduced
## motion and in high contrast. An unknown level reads as Full.
static func title_stage(level: StringName) -> StringName:
	if level == LIGHT:
		return TITLE_NONE
	if level == REDUCED or level == CONTRAST:
		return TITLE_STILL
	return TITLE_LIVING
