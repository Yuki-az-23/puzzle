extends "res://tests/test_base.gd"
## WaveClock (src/systems/wave_clock.gd, spec 15.14): per-wave planning and
## replay time, the auto-pulse countdown and its events, the timer setting
## (WCAG 2.2.1), holding, the Settings round trip and the texts. Time is
## driven with advance(delta); nothing here waits for real seconds. Wave 1
## (index 0) has no break (spec 15.36): its countdown runs from the
## first advance(), which also returns its one EVENT_START. Every later wave
## keeps the break, so the break asserts use begin_wave(1) (_at_wave_two()).
## THE TIMES AS SHOWN: a time that is shown or spoken as a sum is the sum of
## what is shown beside it, and the Total is the real time of the try in
## whole seconds, as a stopwatch shows it (test_a_wave_... to
## test_the_texts_leave_...); the records, summary() and to_data() keep the
## real numbers, which is what is saved and sent.

const WaveClock := preload("res://src/systems/wave_clock.gd")


func _clock(turns: int, seconds: int, mode: StringName = WaveClock.TIMER_STANDARD) -> WaveClock:
	var clock: WaveClock = WaveClock.new()
	clock.configure(turns, seconds, mode)
	clock.begin_wave(0)
	return clock


## A clock whose wave 1 was pulsed early and whose wave 2 (index 1) is being
## planned: the first wave that starts with a break.
func _at_wave_two(turns: int, seconds: int, mode: StringName = WaveClock.TIMER_STANDARD) -> WaveClock:
	var clock: WaveClock = _clock(turns, seconds, mode)
	clock.advance(1.0)
	clock.mark_pulse(false)
	clock.mark_replay_done()
	clock.begin_wave(1)
	return clock


func _starts(events: Array[Dictionary]) -> int:
	var count: int = 0
	for event: Dictionary in events:
		if event["kind"] == WaveClock.EVENT_START:
			count += 1
	return count


func _kinds(events: Array[Dictionary]) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for event: Dictionary in events:
		kinds.append(event["kind"])
	return kinds


func test_untimed_level_measures_planning_and_replay() -> void:
	var clock: WaveClock = _clock(3, 0)
	assert_false(clock.is_auto())
	assert_eq(clock.phase, WaveClock.PHASE_PLAN, "no break without auto-pulse")
	assert_true(clock.advance(7.5).is_empty(), "an untimed wave never fires")
	assert_near(clock.plan_elapsed, 7.5)
	clock.mark_pulse(false)
	assert_eq(clock.phase, WaveClock.PHASE_REPLAY)
	clock.advance(2.0)
	clock.mark_replay_done()
	assert_eq(clock.records.size(), 1)
	assert_eq(int(clock.records[0]["wave"]), 1)
	assert_near(float(clock.records[0]["plan"]), 7.5)
	assert_near(float(clock.records[0]["replay"]), 2.0)
	assert_false(bool(clock.records[0]["auto"]))
	assert_near(float(clock.totals()["total"]), 9.5)


func test_held_time_is_not_counted() -> void:
	var clock: WaveClock = _clock(2, 20)
	assert_true(clock.advance(100.0, true).is_empty(), "held: no start yet")
	assert_near(clock.plan_elapsed, 0.0, "held: nothing grows")
	assert_eq(clock.phase, WaveClock.PHASE_PLAN)
	assert_eq(clock.seconds_left(), 20)
	assert_true(clock.held)
	assert_eq(_starts(clock.advance(1.0)), 1, "the first free frame starts wave 1")
	assert_false(clock.held)
	assert_eq(clock.seconds_left(), 19)
	clock.advance(50.0, true)
	assert_eq(clock.seconds_left(), 19, "the countdown waits while held")
	# A held break (wave 2 and later) waits too.
	var later: WaveClock = _at_wave_two(3, 20)
	later.advance(100.0, true)
	assert_eq(later.phase, WaveClock.PHASE_BREAK)
	assert_near(later.plan_elapsed, 0.0, "held: the break does not grow")
	later.advance(WaveClock.BREAK_SECONDS + 1.0)
	assert_eq(later.seconds_left(), 19)


func test_wave_one_starts_in_plan() -> void:
	var clock: WaveClock = _clock(3, 20)
	assert_true(clock.is_auto())
	assert_eq(clock.phase, WaveClock.PHASE_PLAN, "no break before wave 1")
	assert_near(clock.break_left, 0.0)
	assert_eq(clock.seconds_left(), 20)
	assert_true(clock.is_counting())
	clock.advance(0.5)
	assert_near(clock.countdown_elapsed, 0.5, "the countdown runs from the first advance()")
	assert_near(clock.plan_elapsed, 0.5)
	clock.rewind_to(0)
	assert_eq(clock.phase, WaveClock.PHASE_PLAN, "rewind_to(0): no break either")
	assert_near(clock.countdown_elapsed, 0.0)
	var resumed: WaveClock = WaveClock.new()
	resumed.configure(3, 20)
	resumed.restore(clock.to_data(), 0)
	assert_eq(resumed.phase, WaveClock.PHASE_PLAN, "a restored wave 1 has no break")


## The board says the countdown before the long lines of a level's start (the
## goal), so it can have wave 1's EVENT_START with no time gone.
func test_wave_ones_start_can_be_had_at_once() -> void:
	var clock: WaveClock = _clock(3, 20)
	var now: Array[Dictionary] = clock.begin_now()
	assert_eq(_starts(now), 1)
	assert_eq(int(now[0]["seconds"]), 20, "the whole limit is left")
	assert_eq(clock.countdown_elapsed, 0.0, "it takes no time")
	assert_eq(clock.begin_now().size(), 0, "once")
	assert_eq(_starts(clock.advance(0.1)), 0, "and advance() has it no more")
	assert_eq(_clock(3, 0).begin_now().size(), 0, "no countdown, no start")
	var later: WaveClock = _clock(3, 20)
	later.begin_wave(1)
	assert_eq(later.begin_now().size(), 0, "a later wave has its break first")
	assert_eq(_starts(later.advance(WaveClock.BREAK_SECONDS)), 1)
	var pulsed: WaveClock = _clock(3, 20)
	pulsed.mark_pulse(false)
	assert_eq(pulsed.begin_now().size(), 0, "a wave that is sent has none")


func test_wave_one_emits_start_once() -> void:
	var clock: WaveClock = _clock(3, 20)
	var first: Array[Dictionary] = clock.advance(0.1)
	assert_eq(_starts(first), 1, "one EVENT_START on the first advance()")
	assert_eq(int(first[0]["seconds"]), 20, "seconds = the whole limit")
	assert_eq(_starts(clock.advance(0.1)), 0, "never a second one")
	assert_eq(_starts(clock.advance(5.0)), 0)
	clock.rewind_to(0)
	var again: Array[Dictionary] = clock.advance(0.1)
	assert_eq(_starts(again), 1, "rewind_to(0) starts wave 1 again, once")
	assert_eq(int(again[0]["seconds"]), 20)
	assert_eq(_starts(clock.advance(0.1)), 0)
	var resumed: WaveClock = WaveClock.new()
	resumed.configure(3, 20)
	resumed.restore(clock.to_data(), 0)
	assert_eq(_starts(resumed.advance(0.1)), 1, "a restored wave 1 says its start once")
	assert_eq(_starts(resumed.advance(0.1)), 0)
	var untimed: WaveClock = _clock(3, 0)
	assert_eq(_starts(untimed.advance(0.1)), 0, "no countdown, no start")
	var pulsed: WaveClock = _clock(3, 20)
	pulsed.mark_pulse(false)
	assert_eq(_starts(pulsed.advance(0.1)), 0, "a pulse before the first frame: no start")


func test_break_then_countdown_fires_exactly_once() -> void:
	var clock: WaveClock = _at_wave_two(3, 20)
	assert_true(clock.is_auto())
	assert_eq(clock.phase, WaveClock.PHASE_BREAK)
	assert_eq(clock.seconds_left(), 20, "the break does not count down")
	assert_eq(clock.break_seconds_left(), int(ceil(WaveClock.BREAK_SECONDS)))
	var start: Array[Dictionary] = clock.advance(WaveClock.BREAK_SECONDS)
	assert_eq(_kinds(start), [WaveClock.EVENT_START] as Array[StringName])
	assert_eq(int(start[0]["seconds"]), 20)
	var fire: Array[Dictionary] = clock.advance(1000.0)
	assert_eq(_kinds(fire), [WaveClock.EVENT_FIRE] as Array[StringName], "a huge delta only fires")
	assert_true(clock.advance(5.0).is_empty(), "never twice in one wave")
	assert_false(clock.is_counting())
	clock.mark_pulse(true)
	clock.mark_replay_done()
	assert_true(bool(clock.records[1]["auto"]))


func test_warnings_and_ticks() -> void:
	var clock: WaveClock = _clock(3, 12)
	var warn10: Array[Dictionary] = clock.advance(2.0)
	assert_eq(_kinds(warn10), [WaveClock.EVENT_START, WaveClock.EVENT_WARN] as Array[StringName], "wave 1: its start, then the mark")
	assert_eq(int(warn10[1]["seconds"]), 10)
	var warn5: Array[Dictionary] = clock.advance(5.0)
	assert_eq(int(warn5[0]["seconds"]), 5)
	assert_true(clock.advance(1.0).is_empty(), "4 is not a mark")
	for expected: int in [3, 2, 1]:
		var tick: Array[Dictionary] = clock.advance(1.0)
		assert_eq(_kinds(tick), [WaveClock.EVENT_TICK] as Array[StringName], "tick at %d" % expected)
		assert_eq(int(tick[0]["seconds"]), expected)
	assert_eq(_kinds(clock.advance(1.0)), [WaveClock.EVENT_FIRE] as Array[StringName])


func test_early_pulse_stops_the_countdown() -> void:
	var clock: WaveClock = _clock(2, 15)
	clock.advance(3.0)
	clock.mark_pulse(false)
	assert_true(clock.advance(100.0).is_empty(), "no fire during the replay")
	clock.mark_replay_done()
	assert_false(bool(clock.records[0]["auto"]))
	assert_near(float(clock.records[0]["plan"]), 3.0)
	assert_near(float(clock.records[0]["replay"]), 100.0)
	clock.begin_wave(1)
	assert_eq(clock.phase, WaveClock.PHASE_BREAK, "the next wave starts with a break")
	assert_eq(clock.seconds_left(), 15, "and a full countdown")


func test_timer_settings_scale_the_limit() -> void:
	assert_near(_clock(1, 30, WaveClock.TIMER_STANDARD).limit, 30.0)
	assert_near(_clock(1, 30, WaveClock.TIMER_LONG).limit, 60.0)
	assert_near(_clock(1, 30, WaveClock.TIMER_VERY_LONG).limit, 120.0)
	var off: WaveClock = _clock(1, 30, WaveClock.TIMER_OFF)
	assert_false(off.is_auto(), "Off: the level plays like a normal one")
	assert_eq(off.phase, WaveClock.PHASE_PLAN)
	assert_true(off.advance(1000.0).is_empty())
	assert_eq(WaveClock.clean_timer_mode("nonsense"), WaveClock.TIMER_STANDARD)
	assert_eq(WaveClock.clean_timer_mode(42), WaveClock.TIMER_STANDARD)
	assert_eq(WaveClock.clean_timer_mode("very_long"), WaveClock.TIMER_VERY_LONG)
	assert_eq(WaveClock.TIMER_MODES.size(), WaveClock.TIMER_LABELS.size())


func test_changing_the_setting_keeps_used_time() -> void:
	var clock: WaveClock = _clock(1, 20)
	clock.advance(15.0)
	assert_eq(clock.seconds_left(), 5)
	clock.set_timer_mode(WaveClock.TIMER_LONG)
	assert_eq(clock.seconds_left(), 25)
	clock.set_timer_mode(WaveClock.TIMER_OFF)
	assert_false(clock.is_counting())
	assert_true(clock.advance(100.0).is_empty())


func test_off_during_the_break_skips_it() -> void:
	var clock: WaveClock = _at_wave_two(3, 20)
	assert_eq(clock.phase, WaveClock.PHASE_BREAK)
	clock.set_timer_mode(WaveClock.TIMER_OFF)
	assert_eq(clock.phase, WaveClock.PHASE_PLAN)


func test_restore_after_settings() -> void:
	var clock: WaveClock = _clock(4, 30)
	clock.advance(4.0)
	clock.mark_pulse(false)
	clock.advance(1.5)
	clock.mark_replay_done()
	clock.begin_wave(1)
	clock.advance(WaveClock.BREAK_SECONDS + 27.0)
	var data: Dictionary = clock.to_data()
	var copy: WaveClock = WaveClock.new()
	copy.configure(4, 30)
	copy.restore(data, 1)
	assert_eq(copy.records.size(), 1, "earlier waves are kept")
	assert_near(float(copy.records[0]["plan"]), 4.0)
	assert_eq(copy.wave, 1)
	assert_eq(copy.phase, WaveClock.PHASE_BREAK, "a resumed countdown of wave 2 or later starts with a break")
	assert_true(copy.time_left() >= WaveClock.RESUME_GRACE - 0.001, "with a grace period")
	assert_near(copy.plan_elapsed, WaveClock.BREAK_SECONDS + 27.0, "planning time continues")
	var stale: WaveClock = WaveClock.new()
	stale.configure(4, 30)
	stale.restore(data, 2)
	assert_near(stale.plan_elapsed, 0.0, "data of another wave is not continued")
	var junk: WaveClock = WaveClock.new()
	junk.configure(4, 30)
	junk.restore("junk", 0)
	assert_true(junk.records.is_empty())
	assert_eq(junk.phase, WaveClock.PHASE_PLAN, "wave 1 restored: no break (test_wave_one_starts_in_plan)")


func test_skipped_waves_are_filled_in() -> void:
	var clock: WaveClock = _clock(5, 0)
	clock.advance(3.0)
	clock.begin_wave(3)
	assert_eq(clock.records.size(), 3)
	assert_near(float(clock.records[0]["plan"]), 3.0)
	assert_eq(int(clock.records[2]["wave"]), 3)


func test_finish_writes_the_running_replay() -> void:
	var clock: WaveClock = _clock(1, 0)
	clock.advance(2.0)
	clock.mark_pulse()
	clock.advance(1.0)
	clock.finish()
	assert_eq(clock.phase, WaveClock.PHASE_ENDED)
	assert_eq(clock.records.size(), 1)
	clock.advance(10.0)
	clock.begin_wave(4)
	assert_eq(clock.records.size(), 1, "nothing moves once ended")


func test_summary_and_clean_summary() -> void:
	var clock: WaveClock = _clock(2, 20, WaveClock.TIMER_LONG)
	clock.advance(10.0)
	clock.mark_pulse(false)
	clock.advance(3.0)
	clock.mark_replay_done()
	var summary: Dictionary = clock.summary()
	assert_eq(int(summary["turns_total"]), 2)
	assert_eq(int(summary["auto_pulse_seconds"]), 20)
	assert_eq(str(summary["timer"]), "long")
	assert_near(float(summary["limit"]), 40.0)
	assert_near(float(summary["total"]), 13.0)
	var clean: Dictionary = WaveClock.clean_summary(summary)
	assert_near(float(clean["total"]), float(summary["total"]))
	assert_eq((clean["waves"] as Array).size(), 1)
	assert_true(WaveClock.clean_summary({}).is_empty())
	assert_true(WaveClock.clean_summary("x").is_empty())
	var hostile: Dictionary = WaveClock.clean_summary({"waves": [{"plan": -5, "replay": INF}, "x", {"plan": 2.0}]})
	assert_eq((hostile["waves"] as Array).size(), 2)
	assert_near(float(hostile["total"]), 2.0, "negative and infinite times are dropped")


func test_texts() -> void:
	assert_eq(WaveClock.clock_text(7.9), "0:07")
	assert_eq(WaveClock.clock_text(65.0), "1:05")
	assert_eq(WaveClock.clock_text(-3.0), "0:00")
	assert_eq(WaveClock.spoken_time(1.0), "1 second")
	assert_eq(WaveClock.spoken_time(65.0), "1 minute 5 seconds")
	assert_eq(WaveClock.spoken_time(120.0), "2 minutes")
	var entry: Dictionary = {"wave": 2, "plan": 12.0, "replay": 4.0, "auto": true}
	var summary: Dictionary = {"waves": [{"wave": 1, "plan": 15.0, "replay": 0.0}, entry], "total": 31.0, "plan_total": 27.0, "replay_total": 4.0}
	assert_eq(WaveClock.wave_text(summary, 1), "0:12 planning + 0:04 replay = 0:16 (auto-pulse)")
	assert_eq(WaveClock.wave_text(summary, 0), "0:15 planning + 0:00 replay = 0:15")
	assert_true(WaveClock.spoken_wave(summary).contains("Wave 2 took 16 seconds"), "Wave 2 took 16 seconds")
	assert_true(WaveClock.spoken_wave(summary).contains("auto-pulse"), "auto-pulse")
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows.size(), 3)
	assert_eq(rows[0][0], "Wave 1")
	assert_eq(rows[2][0], "Total time")
	assert_eq(rows[2][1], "0:31 (planning 0:27, replay 0:04)")
	assert_true(WaveClock.result_rows({}).is_empty())
	assert_eq(WaveClock.spoken_wave({}), "")


# ----------------------------------------------------------------------------
# THE TIMES AS SHOWN: a sum is the sum of what is shown, and the Total is
# what a stopwatch shows
# ----------------------------------------------------------------------------

## A clock that played `waves` ([plan, replay] seconds each; `auto` holds the
## 1-based numbers of the waves the countdown fired).
func _played(waves: Array, auto: Array = []) -> WaveClock:
	var clock: WaveClock = WaveClock.new()
	clock.configure(waves.size(), 0)
	for index: int in waves.size():
		var times: Array = waves[index]
		clock.begin_wave(index)
		clock.advance(float(times[0]))
		clock.mark_pulse(auto.has(index + 1))
		clock.advance(float(times[1]))
		clock.mark_replay_done()
	clock.finish()
	return clock


## Heard on level 11: "Wave 1 took 19 seconds: 17 seconds planning, 1 second
## replay." The wave did take 19 seconds (17.6 + 1.7 = 19.3), so the replay
## is the part that says 2.
func test_a_wave_took_what_its_two_parts_add_up_to() -> void:
	var summary: Dictionary = _played([[17.6, 1.7]]).summary()
	assert_eq(WaveClock.wave_text(summary, 0), "0:17 planning + 0:02 replay = 0:19")
	assert_eq(WaveClock.spoken_wave(summary),
		"Wave 1 took 19 seconds: 17 seconds planning, 2 seconds replay. Total so far 19 seconds.")


## Seen on level 11's Summary: "0:17 + 0:01 = 0:19" twice over "Total time
## 0:38 (planning 0:35, replay 0:03)". The try took 38.6 seconds, and now the
## rows say so.
func test_the_total_row_is_the_sum_of_the_rows_above_it() -> void:
	var clock: WaveClock = _played([[17.6, 1.7], [17.6, 1.7]])
	var summary: Dictionary = clock.summary()
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows.size(), 3)
	assert_eq(rows[0][1], "0:17 planning + 0:02 replay = 0:19")
	assert_eq(rows[1][1], "0:17 planning + 0:02 replay = 0:19")
	assert_eq(rows[2][0], "Total time")
	assert_eq(rows[2][1], "0:38 (planning 0:34, replay 0:04)")
	assert_eq(WaveClock.spoken_wave(summary),
		"Wave 2 took 19 seconds: 17 seconds planning, 2 seconds replay. Total so far 38 seconds.")
	assert_eq(clock.shown_total(), 38, "the readout's 'Total time' at the end of the try")
	# The cleaned copy the result screen keeps says the same.
	assert_eq(WaveClock.result_rows(WaveClock.clean_summary(summary)), rows)


## Each part rounded down by itself added up, but the Total fell behind the
## real time by up to two seconds a wave: 17.6 + 1.7 and 17.9 + 1.9 are 39.1
## seconds and showed "0:34 + 0:02 = 0:36".
func test_the_total_is_what_a_stopwatch_shows() -> void:
	var clock: WaveClock = _played([[17.6, 1.7], [17.9, 1.9]], [2])
	var summary: Dictionary = clock.summary()
	assert_near(float(summary["total"]), 39.1, "the real total", 0.001)
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows[0][1], "0:17 planning + 0:02 replay = 0:19")
	assert_eq(rows[1][1], "0:18 planning + 0:02 replay = 0:20 (auto-pulse)")
	assert_eq(rows[2][1], "0:39 (planning 0:35, replay 0:04)")
	assert_eq(WaveClock.shown_times(summary), {
		"waves": [
			{"wave": 1, "plan": 17, "replay": 2, "total": 19, "auto": false},
			{"wave": 2, "plan": 18, "replay": 2, "total": 20, "auto": true},
		],
		"plan": 35, "replay": 4, "total": 39,
	})
	assert_eq(WaveClock.spoken_wave(summary),
		"Wave 2 took 20 seconds: 18 seconds planning, 2 seconds replay, fired by the auto-pulse. Total so far 39 seconds.")
	assert_eq(clock.shown_total(), 39)
	# What was heard after wave 1 still stands on the result screen.
	assert_eq(WaveClock.spoken_wave(_played([[17.6, 1.7]]).summary()),
		"Wave 1 took 19 seconds: 17 seconds planning, 2 seconds replay. Total so far 19 seconds.")


## Three waves whose fractions carry into the next second: the real times add
## up to 4:01.2, and so do the rows (each part rounded down by itself gave
## 3:57).
func test_fractions_carry_as_on_a_stopwatch() -> void:
	var summary: Dictionary = _played([[59.9, 0.9], [0.6, 0.6], [119.5, 59.7]]).summary()
	assert_near(float(summary["total"]), 241.2, "the real total", 0.001)
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows.size(), 4)
	assert_eq(rows[0][1], "0:59 planning + 0:01 replay = 1:00")
	assert_eq(rows[1][1], "0:01 planning + 0:01 replay = 0:02")
	assert_eq(rows[2][1], "1:59 planning + 1:00 replay = 2:59")
	assert_eq(rows[3][1], "4:01 (planning 2:59, replay 1:02)")
	assert_eq(WaveClock.spoken_wave(summary),
		"Wave 3 took 2 minutes 59 seconds: 1 minute 59 seconds planning, 1 minute replay. Total so far 4 minutes 1 second.")
	# After each wave "Total so far" is the sum of the waves so far.
	var so_far: Dictionary = _played([[59.9, 0.9], [0.6, 0.6]]).summary()
	assert_eq(WaveClock.spoken_wave(so_far),
		"Wave 2 took 2 seconds: 1 second planning, 1 second replay. Total so far 1 minute 2 seconds.")


func test_the_auto_pulse_form_adds_up_too() -> void:
	var summary: Dictionary = _played([[9.5, 2.5], [20.9, 3.8]], [2]).summary()
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows[0][1], "0:09 planning + 0:03 replay = 0:12")
	assert_eq(rows[1][1], "0:20 planning + 0:04 replay = 0:24 (auto-pulse)")
	assert_eq(rows[2][1], "0:36 (planning 0:29, replay 0:07)")
	assert_eq(WaveClock.spoken_wave(summary),
		"Wave 2 took 24 seconds: 20 seconds planning, 4 seconds replay, fired by the auto-pulse. Total so far 36 seconds.")


func test_the_times_as_shown_of_an_empty_summary() -> void:
	for empty: Dictionary in [{}, {"waves": []}, {"waves": [], "total": 50.9, "plan_total": 40.5, "replay_total": 10.4}, {"waves": "x"}]:
		var shown: Dictionary = WaveClock.shown_times(empty)
		assert_true((shown["waves"] as Array).is_empty(), str(empty))
		assert_eq([shown["plan"], shown["replay"], shown["total"]], [0, 0, 0], str(empty))
		assert_true(WaveClock.result_rows(empty).is_empty(), str(empty))
		assert_eq(WaveClock.spoken_wave(empty), "", str(empty))
		assert_eq(WaveClock.wave_text(empty, 0), "", str(empty))
	assert_eq(WaveClock.new().shown_total(), 0)
	assert_eq(WaveClock.new().shown_plan(), 0)


## A part that is missing, negative or not a number counts 0, for its own
## row and for every row after it, and totals written in the summary by
## someone else are not read: the Total is the rows' sum.
func test_a_wave_with_a_part_missing_still_adds_up() -> void:
	var summary: Dictionary = {
		"waves": [{"wave": 1, "replay": 2.9}, "x", {"wave": 2, "plan": 3.9}, {"plan": -4.0, "replay": INF}, {"plan": 1.5, "replay": 1.5, "auto": true}],
		"total": 999.0, "plan_total": 500.5, "replay_total": 498.5,
	}
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows.size(), 5)
	assert_eq(rows[0], PackedStringArray(["Wave 1", "0:00 planning + 0:02 replay = 0:02"]))
	assert_eq(rows[1], PackedStringArray(["Wave 2", "0:04 planning + 0:00 replay = 0:04"]))
	assert_eq(rows[2], PackedStringArray(["Wave 3", "0:00 planning + 0:00 replay = 0:00"]))
	assert_eq(rows[3], PackedStringArray(["Wave 4", "0:02 planning + 0:01 replay = 0:03 (auto-pulse)"]))
	assert_eq(rows[4], PackedStringArray(["Total time", "0:09 (planning 0:06, replay 0:03)"]), "2.9 + 3.9 + 1.5 + 1.5 = 9.8")
	assert_eq(WaveClock.spoken_wave(summary),
		"Wave 4 took 3 seconds: 2 seconds planning, 1 second replay, fired by the auto-pulse. Total so far 9 seconds.", "the number its row has")
	var shown: Dictionary = WaveClock.shown_times(summary)
	assert_eq((shown["waves"] as Array).size(), 4)
	assert_eq(shown["waves"][3], {"wave": 4, "plan": 2, "replay": 1, "total": 3, "auto": true})
	# The same times with the bad parts written as 0.
	var plain: Dictionary = {"waves": [{"plan": 0.0, "replay": 2.9}, {"plan": 3.9, "replay": 0.0}, {"plan": 0.0, "replay": 0.0}, {"plan": 1.5, "replay": 1.5, "auto": true}]}
	assert_eq(WaveClock.shown_times(plain), shown)
	var odd: Dictionary = {"waves": [{"plan": NAN, "replay": 0.7}, {"plan": -0.9, "replay": "abc"}, {"plan": [1], "replay": -INF}, {"replay": 0.7}]}
	assert_eq(WaveClock.shown_times(odd), {
		"waves": [
			{"wave": 1, "plan": 0, "replay": 0, "total": 0, "auto": false},
			{"wave": 2, "plan": 0, "replay": 0, "total": 0, "auto": false},
			{"wave": 3, "plan": 0, "replay": 0, "total": 0, "auto": false},
			{"wave": 4, "plan": 0, "replay": 1, "total": 1, "auto": false},
		],
		"plan": 0, "replay": 1, "total": 1,
	}, "a NaN, a negative part, a text and a list count 0: 0.7 + 0.7 = 1.4")


## A small generator of its own with a fixed seed (no randf): the same tries
## on every machine and with every engine version.
var _lcg: int = 20261229

func _next(below: int) -> int:
	_lcg = (_lcg * 1103515245 + 12345) % 2147483648
	# The low bits of this kind of generator repeat early.
	return (_lcg >> 8) % below


## 200 tries of 1 to 8 waves, times in hundredths of a second: every sum adds
## up, no shown part is a second or more off its real time, the Total is the
## real total in whole seconds, a wave's row never changes when later waves
## are added, and the texts say exactly those numbers.
func test_shown_times_add_up_for_any_fractions() -> void:
	var off_by_one: int = 0
	for _round: int in 200:
		var waves: Array = []
		for index: int in 1 + _next(8):
			waves.append({"wave": index + 1, "plan": float(_next(13000)) / 100.0, "replay": float(_next(1300)) / 100.0, "auto": _next(10) < 3})
		var summary: Dictionary = WaveClock.clean_summary({"waves": waves})
		var shown: Dictionary = WaveClock.shown_times(summary)
		var plan: int = 0
		var replay: int = 0
		var total: int = 0
		var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
		assert_eq((shown["waves"] as Array).size(), waves.size())
		assert_eq(rows.size(), waves.size() + 1)
		for index: int in waves.size():
			var entry: Dictionary = shown["waves"][index]
			var real_plan: float = float(waves[index]["plan"])
			var real_replay: float = float(waves[index]["replay"])
			assert_true(int(entry["plan"]) >= 0 and absf(float(entry["plan"]) - real_plan) < 1.0, "planning %s is shown as %s" % [str(real_plan), str(entry["plan"])])
			assert_true(int(entry["replay"]) >= 0 and absf(float(entry["replay"]) - real_replay) < 1.0, "replay %s is shown as %s" % [str(real_replay), str(entry["replay"])])
			assert_true(absf(float(entry["total"]) - (real_plan + real_replay)) < 1.0, "a wave of %s is shown as %s" % [str(real_plan + real_replay), str(entry["total"])])
			assert_eq(int(entry["total"]), int(entry["plan"]) + int(entry["replay"]))
			assert_eq(int(entry["wave"]), index + 1)
			assert_eq(bool(entry["auto"]), bool(waves[index]["auto"]))
			if int(entry["plan"]) != floori(real_plan) or int(entry["replay"]) != floori(real_replay):
				off_by_one += 1
			plan += int(entry["plan"])
			replay += int(entry["replay"])
			total += int(entry["total"])
			assert_eq(rows[index][1], WaveClock.wave_text(summary, index))
			assert_true(rows[index][1].begins_with("%s planning + %s replay = %s" % [
				WaveClock.clock_text(float(entry["plan"])), WaveClock.clock_text(float(entry["replay"])), WaveClock.clock_text(float(entry["total"]))]), rows[index][1])
			# The table of the waves so far is the first rows of the table of
			# all: what was said after this wave still stands at the end.
			var so_far: Dictionary = WaveClock.shown_times({"waves": waves.slice(0, index + 1)})
			assert_eq(so_far["waves"], (shown["waves"] as Array).slice(0, index + 1))
			assert_eq([so_far["plan"], so_far["replay"], so_far["total"]], [plan, replay, total])
		assert_eq([shown["plan"], shown["replay"], shown["total"]], [plan, replay, total])
		assert_eq(total, plan + replay)
		assert_eq(total, WaveClock.whole_seconds(float(summary["total"])), "the Total is the real total %s in whole seconds" % str(summary["total"]))
		assert_eq(rows[waves.size()][1], "%s (planning %s, replay %s)" % [
			WaveClock.clock_text(float(total)), WaveClock.clock_text(float(plan)), WaveClock.clock_text(float(replay))])
		assert_true(WaveClock.spoken_wave(summary).ends_with("Total so far %s." % WaveClock.spoken_time(float(total))), WaveClock.spoken_wave(summary))
		# A clock with these records: the readout's two numbers are the
		# table's (the total, and the last wave's planning at its pulse).
		var clock: WaveClock = WaveClock.new()
		clock.configure(waves.size(), 0)
		clock.restore({"records": waves.slice(0, waves.size() - 1), "wave": waves.size() - 1, "plan_elapsed": waves[waves.size() - 1]["plan"]}, waves.size() - 1)
		assert_eq(clock.shown_plan(), int(shown["waves"][waves.size() - 1]["plan"]), "the planning time read out at the last wave's pulse is its row's")
		clock.mark_pulse(false)
		clock.advance(float(waves[waves.size() - 1]["replay"]))
		clock.finish()
		assert_eq(clock.shown_total(), total, "the readout's total at the end")
	assert_true(off_by_one > 50, "the tries do carry fractions into the next second (%d parts)" % off_by_one)


## No text rounds one wave's record by itself: a wave after the first would
## be rounded from zero and could say a second less than its row.
## wave_text() takes the try and the wave's place in it.
func test_a_wave_is_read_from_the_table_of_its_try() -> void:
	var summary: Dictionary = _played([[17.6, 1.7], [17.9, 1.9]]).summary()
	assert_eq(WaveClock.wave_text(summary, 1), "0:18 planning + 0:02 replay = 0:20", "17.9 seconds after 19.3 end in the 37th second")
	assert_eq(WaveClock.wave_text(summary, 1), WaveClock.result_rows(summary)[1][1])
	assert_eq(WaveClock.wave_text(summary, 2), "", "no such wave")
	assert_eq(WaveClock.wave_text(summary, -1), "")


## The planning time of the wave being planned, as the readout speaks it
## (WavePacer.speech_text()): the number that wave's row will have when it is
## pulsed now, not the wave's own time rounded down from zero.
func test_the_planning_time_so_far_is_the_row_to_come() -> void:
	var clock: WaveClock = WaveClock.new()
	clock.configure(3, 0)
	clock.begin_wave(0)
	assert_eq(clock.shown_plan(), 0)
	clock.advance(17.6)
	assert_eq(clock.shown_plan(), 17, "wave 1 starts at zero")
	clock.mark_pulse(false)
	clock.advance(1.7)
	clock.mark_replay_done()
	clock.begin_wave(1)
	assert_eq(clock.shown_plan(), 0, "a new wave starts at 0")
	var last: int = 0
	for _step: int in 179:
		clock.advance(0.1)
		var now: int = clock.shown_plan()
		assert_true(now == last or now == last + 1, "it counts up a second at a time (%d after %d)" % [now, last])
		assert_true(absf(float(now) - clock.plan_elapsed) < 1.0, "%d for %s" % [now, str(clock.plan_elapsed)])
		last = now
	assert_near(clock.plan_elapsed, 17.9, "(wave 2 was planned for 17.9 seconds)", 0.001)
	assert_eq(clock.shown_plan(), 18, "19.3 + 17.9 = 37.2: the 18th second of this wave's planning has begun")
	clock.mark_pulse(false)
	clock.advance(1.9)
	clock.mark_replay_done()
	assert_eq(int(WaveClock.shown_times(clock.summary())["waves"][1]["plan"]), 18, "and that is what its row says")
	# A rewind drops the wave: the readout follows the records that are left.
	clock.rewind_to(1)
	clock.advance(0.6)
	assert_eq(clock.shown_plan(), 0, "19.3 + 0.6 = 19.9")
	clock.advance(0.2)
	assert_eq(clock.shown_plan(), 1, "19.3 + 0.8 = 20.1")


## What is saved, resumed and sent is the real time: the records, summary(),
## clean_summary() and to_data() keep every fraction, a restored clock too,
## and no text changes the data it reads.
func test_the_texts_leave_the_real_numbers_alone() -> void:
	var clock: WaveClock = _played([[17.6, 1.7], [17.9, 1.9]], [2])
	var summary: Dictionary = clock.summary()
	var before: Dictionary = summary.duplicate(true)
	var records_before: Array = clock.records.duplicate(true)
	WaveClock.result_rows(summary)
	WaveClock.spoken_wave(summary)
	WaveClock.shown_times(summary)
	WaveClock.wave_text(summary, 0)
	WaveClock.wave_text(summary, 1)
	clock.shown_total()
	clock.shown_plan()
	assert_eq(summary, before, "the summary is read, never written")
	assert_eq(clock.records, records_before)
	assert_near(float(summary["plan_total"]), 35.5)
	assert_near(float(summary["replay_total"]), 3.6)
	assert_near(float(summary["total"]), 39.1)
	assert_near(float(summary["waves"][0]["plan"]), 17.6)
	assert_near(float(summary["waves"][1]["plan"]), 17.9)
	assert_near(float(summary["waves"][1]["replay"]), 1.9)
	assert_near(float(clock.totals()["total"]), 39.1)
	var clean: Dictionary = WaveClock.clean_summary(summary)
	assert_near(float(clean["total"]), 39.1)
	assert_near(float(clean["plan_total"]), 35.5)
	assert_near(float(clean["waves"][1]["plan"]), 17.9)
	assert_eq(clean["waves"], summary["waves"], "the cleaned copy has the records as they are")
	# The resume state, and a clock that goes on from it.
	var data: Dictionary = clock.to_data()
	assert_eq(data["records"], records_before)
	assert_near(float((data["records"] as Array)[0]["plan"]), 17.6)
	var resumed: WaveClock = WaveClock.new()
	resumed.configure(3, 0)
	resumed.restore(data, 2)
	assert_eq(resumed.records, records_before, "a resumed clock has the real times")
	assert_near(float(resumed.totals()["total"]), 39.1)
	assert_eq(resumed.shown_total(), 39)
