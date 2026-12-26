extends "res://tests/test_base.gd"
## WaveClock (src/systems/wave_clock.gd, spec 15.14): per-wave planning and
## replay time, the auto-pulse countdown and its events, the timer setting
## (WCAG 2.2.1), holding, the Settings round trip and the texts. Time is
## driven with advance(delta); nothing here waits for real seconds. Wave 1
## (index 0) has no break (spec 15.36): its countdown runs from the
## first advance(), which also returns its one EVENT_START. Every later wave
## keeps the break, so the break asserts use begin_wave(1) (_at_wave_two()).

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
	assert_eq(WaveClock.wave_text(entry), "0:12 planning + 0:04 replay = 0:16 (auto-pulse)")
	var summary: Dictionary = {"waves": [{"wave": 1, "plan": 15.0, "replay": 0.0}, entry], "total": 31.0, "plan_total": 27.0, "replay_total": 4.0}
	assert_true(WaveClock.spoken_wave(summary).contains("Wave 2 took 16 seconds"), "Wave 2 took 16 seconds")
	assert_true(WaveClock.spoken_wave(summary).contains("auto-pulse"), "auto-pulse")
	var rows: Array[PackedStringArray] = WaveClock.result_rows(summary)
	assert_eq(rows.size(), 3)
	assert_eq(rows[0][0], "Wave 1")
	assert_eq(rows[2][0], "Total time")
	assert_eq(rows[2][1], "0:31 (planning 0:27, replay 0:04)")
	assert_true(WaveClock.result_rows({}).is_empty())
	assert_eq(WaveClock.spoken_wave({}), "")
