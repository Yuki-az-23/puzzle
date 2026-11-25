extends RefCounted
## FrameBudget: the slow-frame check behind the one automatic switch from
## Full to Light graphics (look port design section 5; plan 2026-11-24 T2).
## Pure: no scene tree, no autoloads, no clock of its own. The caller
## (src/main/graphics_guard.gd) gives it each frame's length and the time.
##
##     const FrameBudget := preload("res://src/systems/frame_budget.gd")
##     var budget := FrameBudget.new()
##     budget.settle(now)                  # on a load, a screen change, ...
##     budget.feed(delta, now, watching)   # every frame
##     if budget.should_switch(): ...      # true at most once
##
## A browser cannot report the GPU or the memory reliably, so the frame time
## is the measure. Rules:
##   - Only frames that END at least SETTLE_SEC (2 s) after the last
##     settle() count. Call settle() on anything that makes frames slow for
##     a moment without the device being slow: a load, a screen change, a
##     layout flip, a language change, the window regaining focus.
##   - A frame fed with `watching` false (window hidden or out of focus, or
##     the graphics not at Full) is not counted and works as a settle: the
##     count starts again SETTLE_SEC after the window is watched again.
##   - should_switch() is true when the counted frames cover WINDOW_SEC (3 s)
##     and their median length is over BUDGET_SEC (25 ms, under 40 frames a
##     second, the landing page's own threshold). The median, so one long
##     hitch never decides.
##   - It answers true at most once: answering true disarms it. disarm()
##     does the same by hand (the player chose Full in this launch).

const WINDOW_SEC: float = 3.0
const SETTLE_SEC: float = 2.0
const BUDGET_SEC: float = 0.025

var _armed: bool = true
## The last settle; -INF before any (then every frame counts).
var _settled_at: float = -INF
## Counted frames: their end times and lengths, oldest first.
var _ends: PackedFloat64Array = PackedFloat64Array()
var _lengths: PackedFloat32Array = PackedFloat32Array()
## The end time of the first counted frame since the count last started.
var _counting_since: float = INF


## Starts the count again: frames ending before `now_s + SETTLE_SEC` do not
## count.
func settle(now_s: float) -> void:
	_settled_at = now_s
	_clear()


## One frame of `delta_s` seconds that ended at `now_s`. Not counted while
## `watching` is false (and that works as a settle).
func feed(delta_s: float, now_s: float, watching: bool = true) -> void:
	if not _armed:
		return
	if not watching:
		settle(now_s)
		return
	if now_s < _settled_at + SETTLE_SEC:
		return
	if _ends.is_empty():
		_counting_since = now_s - delta_s
	_ends.append(now_s)
	_lengths.append(delta_s)
	# Keep one window of frames; the start of the count moves with it.
	var drop: int = 0
	while drop < _ends.size() and _ends[drop] < now_s - WINDOW_SEC:
		drop += 1
	if drop > 0:
		_ends = _ends.slice(drop)
		_lengths = _lengths.slice(drop)


## True once the counted frames cover a window and their median is over the
## budget. Answers true at most once (then it is disarmed).
func should_switch() -> bool:
	if not _armed or _ends.is_empty():
		return false
	if _ends[_ends.size() - 1] - _counting_since < WINDOW_SEC - 0.0001:
		return false
	if median() <= BUDGET_SEC:
		return false
	disarm()
	return true


## The median length of the counted frames (0 with none).
func median() -> float:
	if _lengths.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = _lengths.duplicate()
	sorted.sort()
	var count: int = sorted.size()
	if count % 2 == 1:
		return sorted[count / 2]
	return (sorted[count / 2 - 1] + sorted[count / 2]) * 0.5


## Never switches again.
func disarm() -> void:
	_armed = false
	_clear()


func is_armed() -> bool:
	return _armed


func _clear() -> void:
	_ends.clear()
	_lengths.clear()
	_counting_since = INF
