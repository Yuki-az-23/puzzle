extends RefCounted
## TutorialPolicy: what a fresh level start shows (spec 15.30; spec 15.40
## "Practice levels" reverses its "closed by default": every tutorial is
## shown on the level's first visit, except on the first stretch 2-10, which
## opens onto the board with its cue, spec 15.41). Pure: no scene tree, no
## autoloads, no saved state of its own. The board (src/main/game_board.gd)
## asks it once per fresh start with facts it reads from SaveManager and the
## level file.
##
##     const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
##     match TutorialPolicy.at_start(n, seen, fails, popped, has_tutorial, has_cue, stars):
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
##   Except THE FIRST STRETCH (levels 2 to GameTypes.FIRST_STRETCH_LAST,
##   is_first_stretch(); first world design Part I, Q1 decided (a), Task
##   6.4): those one-wave boards open straight onto the board with their
##   "New: ..." cue on the status line (SHOW_CUE), no tutorial on the first
##   visit; help comes after misses (below, and the board's RETRY). Easy
##   to reverse: is_first_stretch() is the one place that says so.
##   After FAILS_TO_OPEN (2) finished tries that were not won (overload,
##   stasis, goal not met; SaveManager.get_fails(n)), the next fresh start
##   opens the tutorial, once per level: `popped`
##   (SaveManager.tutorial_popped(n)) is set by the board when it does.
##   The first stretch keeps this after-fails opening. It is help for a
##   player who is stuck, so a level that has been won (`stars` > 0) owes it
##   no more (0.43.1): on the first stretch the misses and the win come in
##   one visit, and Retry after the win opened it. Otherwise (the
##   tutorial seen, or a first stretch level, and no after-fails opening
##   due) a level with a cue shows its cue, and every other level opens
##   straight onto the board. On demand the Tutorial key and pill open it at
##   any time, the first stretch's too.
##   A level with no tutorial (no steps and no intro text) never opens one.
##   A negative fail count counts as 0.
##
## THE FOLLOW-ME DEMO (spec 15.30 as amended; follow design 4.1)
##   follow_at_start(level, fails, stars, has_solution) says whether the
##   board plays the wave's moves of the stored solution on this visit:
##   levels 1 to FOLLOW_LAST_LEVEL (28: the teaching levels 1, 11, 14, 19, 24 and
##   their practice levels, spec 15.40 in the 64-level numbering of the first
##   world design, Part A: 19 then, every threshold up by 9; the first
##   stretch 2-10 below it) only, after FAILS_TO_FOLLOW (1)
##   finished try that was not won (SaveManager.get_fails(n)), on the first
##   stretch after FAILS_TO_FOLLOW_STRETCH (2) (Task 6.4: "two misses",
##   matching the board's in-visit rule, where the second miss of a visit
##   plays the demo once; a miss on a pieces level is a finished try not
##   won: GameBoard._begin_ending() calls note_attempt() and note_fail()
##   before the board plans again), until the
##   level's first star (SaveManager.get_stars(n)), and only when the level
##   file stores a solution. Not by this rule on a first visit (no try not
##   won yet; see THE FIRST-VISIT DEMO below), never on level 29 or later.
##   The board asks (through follow_on()) on
##   EVERY load (a fresh start, a restart, a resume, a flip, a language
##   reload): the facts cannot change inside a
##   visit, so all agree and no flag is stored (save on a pieces level,
##   where a miss counts a fail and the board plans again: a resume after a
##   miss keeps the visit's choice, GameBoard RETRY, and a restart asks
##   again, so on the first stretch the second miss and the restart after
##   it both have the demo). It is apart from at_start():
##   with two fails the tutorial still opens first, and the demo follows.
##
## THE FIRST-VISIT DEMO (spec 15.30 amended 2026-12-12, owner: a first-time
## player on a phone got no guidance on the board)
##   follow_first_visit(level, attempts, stars, has_solution, has_cue) adds a
##   second way in: on the levels in FIRST_VISIT_PLAIN (1 and 11-13: the
##   levels 1-4 of rule 1 before the first world's renumber, design Part A;
##   owner 2026-12-15: level 4, now 13, too, the last level of rule 1) and
##   on every teaching level above the first stretch (a level file with a
##   "cue", so a new teaching level needs no list here: 11 (the waves step,
##   also in the list), 14 (the countdown step), 19, 24, 29, 32, 35, 38, 41,
##   45, 46, 48, 51, 54, 55, 57, 58), the demo plays every wave while the
##   level has no finished try yet. Not on a level of DEMO_TOO_LONG (47): one
##   of its waves would play longer than FollowPlan.MAX_SEC; it keeps its cue
##   and its pictures. Never on the first stretch (2 to FIRST_STRETCH_LAST),
##   though each of its boards has a cue: the demo plays the stored best
##   line, so on a stars-by-fewest-pieces board it would hand over the
##   3-star answer before the player tries (design Part I, Task 6.4).
##   "First visit" is keyed on `attempts` (SaveManager.get_attempts(n): the
##   finished tries, won or not, counted at every level end), never on the
##   tutorial's `seen`: the first-visit tutorial marks `seen` as soon as it
##   opens, so a Restart of that same visit would lose the demo. With
##   attempts it stays on through every wave, every Restart, every resume and
##   every visit that left for the menu before an end (that is no finished
##   try), and it stops at the first finished try. After that the rule above
##   (levels 1-28 after a try not won, until the first star) decides alone.
##   `stars` > 0 turns it off too (an old save with a star and no attempt
##   count). follow_on() is the one question the board asks: either rule.
##   The first-visit tutorial still opens first (at_start(), REASON_FIRST_VISIT);
##   the demo starts when it closes.

const GameTypes := preload("res://src/systems/game_types.gd")

const FAILS_TO_OPEN: int = 2

## The follow-me demo: the last level that has it, and the finished tries
## not won that turn it on.
const FOLLOW_LAST_LEVEL: int = 28
const FAILS_TO_FOLLOW: int = 1
## The same on the first stretch (2 to GameTypes.FIRST_STRETCH_LAST): two
## misses, as the board's in-visit rule (Task 6.4).
const FAILS_TO_FOLLOW_STRETCH: int = 2
## The first-visit demo: these levels have it with no cue (levels with a cue
## above the first stretch, the teaching levels, have it at any number). The
## old levels 1-4 (rule 1), renumbered to 1 and 11-13 (first world design
## Part A).
const FIRST_VISIT_PLAIN: Array[int] = [1, 11, 12, 13]
## Teaching levels with no first-visit demo: a wave of theirs would play
## longer than FollowPlan.MAX_SEC (level 47 wave 3: 8.8 s; audit 2026-12-22,
## H). test_follow_plan measures it, so a new board drops out by itself.
const DEMO_TOO_LONG: Array[int] = [47]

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
## `has_cue`: the level file has a cue. `stars`: the level's stars so far.
static func at_start(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool, has_cue: bool, stars: int = 0) -> StringName:
	if open_reason(level, seen, fails, popped, has_tutorial, stars) != REASON_NONE:
		return SHOW_TUTORIAL
	if has_cue:
		return SHOW_CUE
	return SHOW_NONE


## Why at_start() gives SHOW_TUTORIAL; REASON_NONE when it does not. Two
## fails win over a first visit, so the board marks the opening popped; not
## on a level that has been won (`stars`). The first stretch has no
## first-visit opening (is_first_stretch()).
static func open_reason(level: int, seen: bool, fails: int, popped: bool, has_tutorial: bool, stars: int = 0) -> StringName:
	if not has_tutorial:
		return REASON_NONE
	if maxi(fails, 0) >= FAILS_TO_OPEN and not popped and stars <= 0:
		return REASON_AFTER_FAILS
	if not seen and not is_first_stretch(level):
		return REASON_FIRST_VISIT
	return REASON_NONE


## The follow-me demo is on for this visit of level `level`: levels 1 to
## FOLLOW_LAST_LEVEL, at least FAILS_TO_FOLLOW finished tries that were not
## won (`fails`; a negative count is 0; FAILS_TO_FOLLOW_STRETCH on the first
## stretch), no star yet (`stars`), and a stored solution to play
## (`has_solution`).
static func follow_at_start(level: int, fails: int, stars: int, has_solution: bool) -> bool:
	if level < 1 or level > FOLLOW_LAST_LEVEL:
		return false
	if not has_solution or stars > 0:
		return false
	var needed: int = FAILS_TO_FOLLOW_STRETCH if is_first_stretch(level) else FAILS_TO_FOLLOW
	return maxi(fails, 0) >= needed


## The first-visit demo is on for this visit of level `level`: a level of
## FIRST_VISIT_PLAIN or a teaching level above the first stretch (`has_cue`:
## the level file has a "cue"; never 2 to FIRST_STRETCH_LAST), no finished
## try yet (`attempts`, won or not; a negative count is 0), no star
## (`stars`), and a stored solution (`has_solution`).
static func follow_first_visit(level: int, attempts: int, stars: int, has_solution: bool, has_cue: bool) -> bool:
	if level < 1 or is_first_stretch(level):
		return false
	if DEMO_TOO_LONG.has(level) or (not FIRST_VISIT_PLAIN.has(level) and not has_cue):
		return false
	if not has_solution or stars > 0:
		return false
	return maxi(attempts, 0) == 0


## The follow-me demo is on for this visit by either rule: after a try not
## won on levels 1-28 (two on the first stretch; follow_at_start()) or the
## first visit of levels 1 and 11-13 and the teaching levels above the first
## stretch (follow_first_visit()). The board asks this.
static func follow_on(level: int, attempts: int, fails: int, stars: int, has_solution: bool, has_cue: bool) -> bool:
	return follow_at_start(level, fails, stars, has_solution) \
		or follow_first_visit(level, attempts, stars, has_solution, has_cue)



## Level `level` is on the first stretch: 2 to GameTypes.FIRST_STRETCH_LAST,
## the one-wave stars-by-fewest-pieces boards after level 1 (first world
## design Part B). No first-visit tutorial or demo there (Task 6.4).
static func is_first_stretch(level: int) -> bool:
	return level >= 2 and level <= GameTypes.FIRST_STRETCH_LAST
