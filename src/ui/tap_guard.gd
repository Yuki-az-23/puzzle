extends RefCounted
## TapGuard: a tap never acts on something the player has not seen yet.
##
## People tap twice now and then: out of habit, or because a finger trembles.
## The first tap opens another screen, closes a card or turns Pulse into
## Skip; the second one landed on whatever had come under the finger. "Back"
## lies where "Levels" was, so the game ended on the title. Pulse lies under
## the lesson's "Got it", so an empty wave went out. A second tap on Skip sent
## the next wave with an unchanged board, and a second tap on an answer of the
## play data question answered the question after it (audit 2026-12-24).
##
##     const TapGuard := preload("res://src/ui/tap_guard.gd")
##     TapGuard.changed()        # what lies under the finger is new
##     TapGuard.answered()       # the tap did its work, nothing new came
##
## Pure: no scene tree and no clock of its own. One instance, shared(),
## serves the game. Main shows it every input event before any screen sees
## it (feed(); true: the event goes no further) and ticks it once a frame.
##
## WHO CALLS changed()
##   Main, for every screen it opens (also after a language change or a flip).
##   The board, when a pulse starts and when a wave can be planned (Pulse and
##   Skip are one button, an Observer and the whole board act the same way),
##   when the level's end begins, and when the lesson opens or closes.
##   The play data card, for every question it shows, and the title when the
##   card closes; Settings, when a question opens or closes and when "Reset
##   all controls" waits for its second press.
##   The lesson, for every step it goes to (Next, twice, skipped a step);
##   the title's row of flags when it opens and folds (the second tap picked
##   a language).
##   Whatever else puts something new under a finger that has just tapped.
## WHO CALLS answered(): what a second tap would undo at once. A tray tile
##   (it picks its piece and puts it down), a card of the results (it turns
##   over and back), the Notes button, and a framed cell whose note a tap
##   reads (the next tap acts there: on an Observer it sends the wave). And a
##   caption a tap takes away (sr_announcer.gd): what lay under it is bare.
##
## RULES (a press: the left mouse button or a finger going down)
##   NEW    for NEW_SEC after the change a press does nothing, wherever it
##          lands: nobody aims at something new that fast.
##   TWICE  for TWICE_SEC a press within REACH of the last lift does nothing:
##          it is the second tap of a double tap. After answered() this is
##          the only rule, and the place is the answered tap's: a cell may be
##          tapped at once after a tile, and again to turn its piece.
##   The time counts from the first frame that shows what is new
##   (SETTLE_FRAMES). A phone may take a tenth of a second and more to build
##   a board; the taps made meanwhile arrive after it.
##   The lift belongs to its press: both pass or neither does.
##   Keys, the wheel and moves always pass.
##
## TESTS that tap faster than a person set `off` (static) and put it back.

const Self := preload("res://src/ui/tap_guard.gd")

const NEW_SEC: float = 0.25
const TWICE_SEC: float = 0.3
## In the points of the view: the size of one button.
const REACH: float = 44.0
## The frame of the change itself and the one that draws it.
const SETTLE_FRAMES: int = 2
## The mouse button among the fingers (their numbers start at 0).
const MOUSE: int = -1

static var off: bool = false

static var _shared: RefCounted = null

var _settling: int = 0
var _everywhere: bool = false
var _new_since: float = -INF
var _since: float = -INF
var _last_lift: Vector2 = Vector2.INF
## Where the answered tap was lifted (note_answer()).
var _answered_at: Vector2 = Vector2.INF
var _held: Dictionary[int, bool] = {}


## The one instance of the game (Main feeds it). It is a TapGuard.
static func shared() -> RefCounted:
	if _shared == null:
		_shared = new()
	return _shared


## What lies under the finger is new from now on.
static func changed() -> void:
	(shared() as Self).note_change()


## The tap has done its work: a second one at its place is the same tap.
static func answered() -> void:
	(shared() as Self).note_answer()


func note_change() -> void:
	_settling = SETTLE_FRAMES
	_everywhere = true


func note_answer() -> void:
	_everywhere = _everywhere and _settling > 0
	_settling = SETTLE_FRAMES
	_answered_at = _last_lift


## Forgets everything (tests).
func reset() -> void:
	_settling = 0
	_everywhere = false
	_new_since = -INF
	_since = -INF
	_last_lift = Vector2.INF
	_answered_at = Vector2.INF
	_held.clear()


## Once a frame, `now` in seconds.
func tick(now: float) -> void:
	if _settling <= 0:
		return
	_settling -= 1
	if _settling == 0:
		_since = now
		if _everywhere:
			_new_since = now


## True when `event` must do nothing (see RULES).
func feed(event: InputEvent, now: float) -> bool:
	var finger: int = MOUSE
	var at: Vector2 = Vector2.ZERO
	var down: bool = false
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		at = (event as InputEventMouseButton).position
		down = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		finger = (event as InputEventScreenTouch).index
		at = (event as InputEventScreenTouch).position
		down = (event as InputEventScreenTouch).pressed
	else:
		return false
	if not down:
		_last_lift = at
		return _held.erase(finger)
	if off or not _too_soon(at, now):
		return false
	_held[finger] = true
	return true


func _too_soon(at: Vector2, now: float) -> bool:
	if _settling > 0 and _everywhere or now - _new_since < NEW_SEC:
		return true
	var twice_at: Vector2 = _last_lift if _everywhere else _answered_at
	return (_settling > 0 or now - _since < TWICE_SEC) and at.distance_to(twice_at) <= REACH
