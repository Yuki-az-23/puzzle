extends RefCounted
## TutorialPolicy: what a fresh level start shows (spec 15.30; spec 15.40
## "Practice levels" reverses its "closed by default": every tutorial is
## shown on the level's first visit). Pure: no scene tree, no autoloads, no
## saved state of its own. The board (src/main/game_board.gd) asks it once
## per fresh start with facts it reads from SaveManager and the level file.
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
##   Every level that has a tutorial opens it on its first visit (spec 15.40,
##   owner 2026-12-12: "all tutorials should be shown"): while `seen`
##   (SaveManager.tutorial_seen(n), set whenever the tutorial is opened on a
##   level, by any route) is false, a fresh start opens it (REASON_FIRST_VISIT).
##   After FAILS_TO_OPEN (2) finished tries that were not won (overload,
##   stasis, goal not met; SaveManager.get_fails(n)), the next fresh start
##   opens the tutorial, once per level: `popped`
##   (SaveManager.tutorial_popped(n)) is set by the board when it does.
##   Otherwise (the tutorial seen and no after-fails opening due) a level
##   with a cue shows its cue, and every other level opens straight onto the
##   board. On demand the Tutorial key and pill open it at any time.
##   A level with no tutorial (no steps and no intro text) never opens one.
##   A negative fail count counts as 0.
##
## THE FOLLOW-ME DEMO (spec 15.30 as amended; follow design 4.1)
##   follow_at_start(level, fails, stars, has_solution) says whether the
##   board plays the wave's moves of the stored solution on this visit:
##   levels 1 to FOLLOW_LAST_LEVEL (19: the teaching levels 1, 5, 10, 15 and
##   their practice levels, spec 15.40, 55-level numbering) only, after FAILS_TO_FOLLOW (1)
##   finished try that was not won (SaveManager.get_fails(n)), until the
##   level's first star (SaveManager.get_stars(n)), and only when the level
##   file stores a solution. Not by this rule on a first visit (no try not
##   won yet; see THE FIRST-VISIT DEMO below), never on level 20 or later.
##   The board asks (through follow_on()) on
##   EVERY load (a fresh start, a restart, a resume, a flip, a language
##   reload): the facts cannot change inside a
##   visit, so all agree and no flag is stored. It is apart from at_start():
##   with two fails the tutorial still opens first, and the demo follows.
##
## THE FIRST-VISIT DEMO (spec 15.30 amended 2026-12-12, owner: a first-time
## player on a phone got no guidance on the board)
##   follow_first_visit(level, attempts, stars, has_solution, has_cue) adds a
##   second way in: on levels 1 to FIRST_VISIT_PLAIN_LAST (4; owner 2026-12-15: level 4
##   too, the last level of rule 1) and on every
##   teaching level (a level file with a "cue", so a new teaching level needs
##   no list here: 5, 10, 15, 20, 23, 26, 29, 32, 36, 39, 42, 45, 48), the
##   demo plays every wave while the level has no finished try yet.
##   "First visit" is keyed on `attempts` (SaveManager.get_attempts(n): the
##   finished tries, won or not, counted at every level end), never on the
##   tutorial's `seen`: the first-visit tutorial marks `seen` as soon as it
##   opens, so a Restart of that same visit would lose the demo. With
##   attempts it stays on through every wave, every Restart, every resume and
##   every visit that left for the menu before an end (that is no finished
##   try), and it stops at the first finished try. After that the rule above
##   (levels 1-19 after a try not won, until the first star) decides alone.
##   `stars` > 0 turns it off too (an old save with a star and no attempt
##   count). follow_on() is the one question the board asks: either rule.
##   The first-visit tutorial still opens first (at_start(), REASON_FIRST_VISIT);
##   the demo starts when it closes.

const FAILS_TO_OPEN: int = 2

## The follow-me demo: the last level that has it, and the finished tries
## not won that turn it on.
const FOLLOW_LAST_LEVEL: int = 19
const FAILS_TO_FOLLOW: int = 1
## The first-visit demo: levels 1 to this one have it with no cue (levels
## with a cue, the teaching levels, have it at any number).
const FIRST_VISIT_PLAIN_LAST: int = 4

const SHOW_TUTORIAL: StringName = &"tutorial"
const SHOW_CUE: StringName = &"cue"
const SHOW_NONE: StringName = &"none"

const REASON_FIRST_VISIT: StringName = &"first_visit"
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


## Why at_start() gives SHOW_TUTORIAL; REASON_NONE when it does not. Two
## fails win over a first visit, so the board marks the opening popped.
static func open_reason(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool) -> StringName:
	if not has_tutorial:
		return REASON_NONE
	if maxi(fails, 0) >= FAILS_TO_OPEN and not popped:
		return REASON_AFTER_FAILS
	if not seen:
		return REASON_FIRST_VISIT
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


## The first-visit demo is on for this visit of level `level`: level 1 to
## FIRST_VISIT_PLAIN_LAST or a teaching level (`has_cue`: the level file has
## a "cue"), no finished try yet (`attempts`, won or not; a negative count
## is 0), no star (`stars`), and a stored solution (`has_solution`).
static func follow_first_visit(level: int, attempts: int, stars: int, has_solution: bool, has_cue: bool) -> bool:
	if level < 1:
		return false
	if level > FIRST_VISIT_PLAIN_LAST and not has_cue:
		return false
	if not has_solution or stars > 0:
		return false
	return maxi(attempts, 0) == 0


## The follow-me demo is on for this visit by either rule: after a try not
## won on levels 1-19 (follow_at_start()) or the first visit of levels 1-4
## and the teaching levels (follow_first_visit()). The board asks this.
static func follow_on(level: int, attempts: int, fails: int, stars: int, has_solution: bool, has_cue: bool) -> bool:
	return follow_at_start(level, fails, stars, has_solution) \
		or follow_first_visit(level, attempts, stars, has_solution, has_cue)
