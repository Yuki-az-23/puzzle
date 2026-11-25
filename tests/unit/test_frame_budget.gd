extends "res://tests/test_base.gd"
## FrameBudget (src/systems/frame_budget.gd): the slow-frame check behind the
## one automatic switch from Full to Light graphics (look port design
## section 5, plan 2026-11-24 T2).

const FrameBudget := preload("res://src/systems/frame_budget.gd")


## Feeds frames of `delta` seconds from `start` for `seconds`; returns how
## many times should_switch() answered true, and the time reached.
func _run(budget: FrameBudget, start: float, seconds: float, delta: float, active: bool = true) -> Vector2:
	var now: float = start
	var switches: int = 0
	while now < start + seconds - 0.00001:
		now += delta
		budget.feed(delta, now, active)
		if budget.should_switch():
			switches += 1
	return Vector2(float(switches), now)


func _settled(at: float = 0.0) -> FrameBudget:
	var budget: FrameBudget = FrameBudget.new()
	budget.settle(at)
	return budget


func test_fast_frames_never_switch() -> void:
	var budget: FrameBudget = _settled()
	var run: Vector2 = _run(budget, 0.0, 10.0, 0.016)
	assert_eq(int(run.x), 0, "60 frames a second for 10 s")


func test_slow_frames_switch_once() -> void:
	var budget: FrameBudget = _settled()
	var run: Vector2 = _run(budget, 0.0, 12.0, 0.040)
	assert_eq(int(run.x), 1, "25 frames a second: one switch, never a second")
	# It needs the whole window, after the settle time.
	budget = _settled()
	run = _run(budget, 0.0, FrameBudget.SETTLE_SEC + FrameBudget.WINDOW_SEC - 0.2, 0.040)
	assert_eq(int(run.x), 0, "not before a full window of counted frames")


func test_frames_right_after_a_settle_do_not_count() -> void:
	var budget: FrameBudget = _settled()
	# Slow frames only while loading (inside 2 s of each settle), fast after.
	var now: float = 0.0
	var switches: int = 0
	for round_no: int in 4:
		budget.settle(now)
		var run: Vector2 = _run(budget, now, FrameBudget.SETTLE_SEC - 0.15, 0.1)
		switches += int(run.x)
		run = _run(budget, run.y, 1.0, 0.016)
		switches += int(run.x)
		now = run.y
	assert_eq(switches, 0, "slow loading frames are never counted")
	# A settle in the middle of a slow stretch starts the count again.
	budget = _settled()
	var first: Vector2 = _run(budget, 0.0, FrameBudget.SETTLE_SEC + 2.5, 0.040)
	budget.settle(first.y)
	var second: Vector2 = _run(budget, first.y, FrameBudget.SETTLE_SEC + 2.5, 0.040)
	assert_eq(int(first.x + second.x), 0, "2.5 s, a settle, 2.5 s: never a full window")


func test_one_long_hitch_does_not_switch() -> void:
	var budget: FrameBudget = _settled()
	var run: Vector2 = _run(budget, 0.0, 4.0, 0.016)
	budget.feed(0.5, run.y + 0.5)
	assert_false(budget.should_switch(), "a 500 ms hitch is one frame of the median")
	run = _run(budget, run.y + 0.5, 6.0, 0.016)
	assert_eq(int(run.x), 0, "and nothing afterwards")


func test_disarmed_never_switches() -> void:
	var budget: FrameBudget = _settled()
	budget.disarm()
	assert_false(budget.is_armed())
	var run: Vector2 = _run(budget, 0.0, 12.0, 0.050)
	assert_eq(int(run.x), 0, "disarmed: never")


func test_hidden_or_unfocused_window_feeds_nothing() -> void:
	var budget: FrameBudget = _settled()
	var run: Vector2 = _run(budget, 0.0, 12.0, 0.050, false)
	assert_eq(int(run.x), 0, "slow frames of a hidden window are not counted")
	# Coming back counts as a settle: the first 2 s back do not count either.
	run = _run(budget, run.y, FrameBudget.SETTLE_SEC + FrameBudget.WINDOW_SEC - 0.2, 0.050)
	assert_eq(int(run.x), 0, "back in focus: not before the settle time and a full window")
	run = _run(budget, run.y, 1.0, 0.050)
	assert_eq(int(run.x), 1, "then it can switch")


func test_median_is_over_the_budget_only() -> void:
	var budget: FrameBudget = _settled()
	# Just under 40 frames a second is over the budget; just over is not.
	var run: Vector2 = _run(budget, 0.0, 8.0, FrameBudget.BUDGET_SEC - 0.002)
	assert_eq(int(run.x), 0, "under 25 ms a frame never switches")
	budget = _settled()
	run = _run(budget, 0.0, 8.0, FrameBudget.BUDGET_SEC + 0.003)
	assert_eq(int(run.x), 1, "over 25 ms a frame switches")


## Review of T2: a healthy device never sorts (no per-frame work beyond a
## ring write), and a window of more frames than the ring keeps still works.
func test_fast_frames_never_sort() -> void:
	var budget: FrameBudget = _settled()
	var run: Vector2 = _run(budget, 0.0, 60.0, 0.016)
	assert_eq(int(run.x), 0)
	assert_eq(budget.sorts, 0, "no median sorted on a fast device")


func test_ring_holds_at_most_capacity() -> void:
	var budget: FrameBudget = _settled()
	_run(budget, 0.0, 6.0, 0.001)
	assert_eq(budget.counted(), FrameBudget.CAPACITY, "the ring keeps CAPACITY frames")
	assert_true(budget.median() < 0.002, "the median of the kept frames")
	# Then slow frames fill the window again and it switches.
	var run: Vector2 = _run(budget, 6.0, 6.0, 0.045)
	assert_eq(int(run.x), 1, "slow frames after a wrapped ring switch")


func test_median_even_count_exactly_half_over() -> void:
	var budget: FrameBudget = _settled()
	budget.feed(0.010, 3.0)
	budget.feed(0.050, 3.05)
	budget.feed(0.010, 3.06)
	budget.feed(0.050, 3.11)
	assert_near(budget.median(), 0.030, "the mean of the two middle frames")
