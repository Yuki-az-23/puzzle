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
##   - Frames live in a ring of CAPACITY with a count of those over the
##     budget, so a frame costs no allocation, and the median is sorted only
##     when at least half the frames are over the budget.
##   - It answers true at most once: answering true disarms it. disarm()
##     does the same by hand (the player chose Full in this launch).

const WINDOW_SEC: float = 3.0
const SETTLE_SEC: float = 2.0
const BUDGET_SEC: float = 0.025
## The most frames kept (a ring; no allocation per frame). A window holding
## more frames than this (over 340 a second) is fast: the oldest leave first.
const CAPACITY: int = 1024

var _armed: bool = true
## The last settle; -INF before any (then every frame counts).
var _settled_at: float = -INF
## Counted frames, a ring of CAPACITY: end times and lengths. The oldest is at
## _head, _count are kept.
var _ends: PackedFloat64Array = PackedFloat64Array()
var _lengths: PackedFloat32Array = PackedFloat32Array()
var _head: int = 0
var _count: int = 0
## How many of the counted frames are longer than BUDGET_SEC. The median is
## sorted only when at least half are (never on a healthy device).
var _over: int = 0
## The sort's scratch array, reused.
var _sorted: PackedFloat32Array = PackedFloat32Array()
## How many times median() sorted (tests: a fast device never sorts).
var sorts: int = 0
## The end time of the first counted frame since the count last started.
var _counting_since: float = INF


func _init() -> void:
	_ends.resize(CAPACITY)
	_lengths.resize(CAPACITY)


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
	if _count == 0:
		_counting_since = now_s - delta_s
	# Keep one window of frames; the start of the count moves with it.
	while _count > 0 and _ends[_head] < now_s - WINDOW_SEC:
		_drop_oldest()
	if _count == CAPACITY:
		_drop_oldest()
	var at: int = (_head + _count) % CAPACITY
	_ends[at] = now_s
	_lengths[at] = delta_s
	_count += 1
	if delta_s > BUDGET_SEC:
		_over += 1


## True once the counted frames cover a window and their median is over the
## budget. Answers true at most once (then it is disarmed).
func should_switch() -> bool:
	if not _armed or _count == 0:
		return false
	if _ends[(_head + _count - 1) % CAPACITY] - _counting_since < WINDOW_SEC - 0.0001:
		return false
	# Fewer than half over the budget: the median is not over it.
	if _over * 2 < _count:
		return false
	if median() <= BUDGET_SEC:
		return false
	disarm()
	return true


## The median length of the counted frames (0 with none).
func median() -> float:
	if _count == 0:
		return 0.0
	sorts += 1
	_sorted.resize(_count)
	for i: int in _count:
		_sorted[i] = _lengths[(_head + i) % CAPACITY]
	_sorted.sort()
	if _count % 2 == 1:
		return _sorted[_count / 2]
	return (_sorted[_count / 2 - 1] + _sorted[_count / 2]) * 0.5


## How many frames are counted now.
func counted() -> int:
	return _count


## Never switches again.
func disarm() -> void:
	_armed = false
	_clear()


func is_armed() -> bool:
	return _armed


func _drop_oldest() -> void:
	if _lengths[_head] > BUDGET_SEC:
		_over -= 1
	_head = (_head + 1) % CAPACITY
	_count -= 1


func _clear() -> void:
	_head = 0
	_count = 0
	_over = 0
	_counting_since = INF
