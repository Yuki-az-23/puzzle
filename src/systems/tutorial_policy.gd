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
##
## THE FOLLOW-ME DEMO (spec 15.30 as amended; follow design 4.1)
##   follow_at_start(level, fails, stars, has_solution) says whether the
##   board plays the wave's moves of the stored solution on this visit:
##   levels 1 to FOLLOW_LAST_LEVEL (4) only, after FAILS_TO_FOLLOW (1)
##   finished try that was not won (SaveManager.get_fails(n)), until the
##   level's first star (SaveManager.get_stars(n)), and only when the level
##   file stores a solution. Never on a first visit, never on level 5 or
##   later. The board asks on EVERY load (a fresh start, a restart, a
##   resume, a flip, a language reload): the facts cannot change inside a
##   visit, so all agree and no flag is stored. It is apart from at_start():
##   with two fails the tutorial still opens first, and the demo follows.

const AUTO_LEVELS: Array[int] = []
const FAILS_TO_OPEN: int = 2

## The follow-me demo: the last level that has it, and the finished tries
## not won that turn it on.
const FOLLOW_LAST_LEVEL: int = 4
const FAILS_TO_FOLLOW: int = 1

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


## The follow-me demo is on for this visit of level `level`: levels 1 to
## FOLLOW_LAST_LEVEL, at least FAILS_TO_FOLLOW finished tries that were not
## won (`fails`; a negative count is 0), no star yet (`stars`), and a stored
## solution to play (`has_solution`).
static func follow_at_start(level: int, fails: int, stars: int, has_solution: bool) -> bool:
	if level < 1 or level > FOLLOW_LAST_LEVEL:
		return false
	if not has_solution or stars > 0:
		return false
	return maxi(fails, 0) >= FAILS_TO_FOLLOW
