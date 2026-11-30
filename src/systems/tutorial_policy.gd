extends RefCounted
## TutorialPolicy: what a fresh level start shows (spec 15.30, "Tutorials
## closed by default"). Pure: no scene tree, no autoloads, no saved state of
## its own. The board (src/main/game_board.gd) asks it once per fresh start
## with facts it reads from SaveManager and the level file.
##
##     const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
##     match TutorialPolicy.at_start(n, seen, fails, popped, has_tutorial, has_cue):
##         TutorialPolicy.SHOW_TUTORIAL: ...   # open the tutorial
##         TutorialPolicy.SHOW_CUE: ...        # the one-line cue on the status line
##         _: ...                              # straight onto the board
##
## Only for a fresh start (level select, Retry, the next level). Restart (F5)
## and a resume (Settings, a language change, a layout flip) never ask.
##
## THE RULES
##   No level opens its tutorial on the first visit (AUTO_LEVELS is empty;
##   spec 15.30 as amended). `seen` (SaveManager.tutorial_seen(n)) is still
##   set whenever the tutorial is opened on a level, by any route, and still
##   passed in, but no rule reads it now.
##   After FAILS_TO_OPEN (2) finished tries that were not won (overload,
##   stasis, goal not met; SaveManager.get_fails(n)), the next fresh start
##   opens the tutorial, once per level: `popped`
##   (SaveManager.tutorial_popped(n)) is set by the board when it does.
##   Otherwise a level with a cue shows its cue, and every other level opens
##   straight onto the board.
##   A level with no tutorial (no steps and no intro text) never opens one.
##   A negative fail count counts as 0.

const AUTO_LEVELS: Array[int] = []
const FAILS_TO_OPEN: int = 2

const SHOW_TUTORIAL: StringName = &"tutorial"
const SHOW_CUE: StringName = &"cue"
const SHOW_NONE: StringName = &"none"

const REASON_AFTER_FAILS: StringName = &"after_fails"
const REASON_NONE: StringName = &""


## What a fresh start of level `level` shows: SHOW_TUTORIAL, SHOW_CUE or
## SHOW_NONE. `has_tutorial`: the level has tutorial steps, or failing that an
## intro text (the board opens whichever it has). `seen`: the tutorial was
## opened on this level before (any route). `fails`: finished tries that were
## not won. `popped`: the after-fails opening already happened on this level.
## `has_cue`: the level file has a cue.
static func at_start(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool, has_cue: bool) -> StringName:
	if open_reason(level, seen, fails, popped, has_tutorial) != REASON_NONE:
		return SHOW_TUTORIAL
	if has_cue:
		return SHOW_CUE
	return SHOW_NONE


## Why at_start() gives SHOW_TUTORIAL; REASON_NONE when it does not.
static func open_reason(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool) -> StringName:
	if not has_tutorial:
		return REASON_NONE
	if maxi(fails, 0) >= FAILS_TO_OPEN and not popped:
		return REASON_AFTER_FAILS
	return REASON_NONE
