extends RefCounted
## WaveClock: how long each wave (pulse round) takes, and the auto-pulse
## countdown (spec 15.12 and 15.14). Pure and deterministic: time only moves when the
## owner calls advance(delta, held), so tests drive it with any delta they
## like and never wait for real seconds. It never touches the scene tree and
## never emits GameEvents; the board's WavePacer (src/main/wave_pacer.gd)
## turns its events into announcements, sounds and the pulse itself.
##
##     const WaveClock := preload("res://src/systems/wave_clock.gd")
##     var clock: WaveClock = WaveClock.new()
##     clock.configure(session.turns_total, level.auto_pulse_seconds, settings.auto_pulse_timer)
##     clock.begin_wave(0)
##     # every frame:
##     for event: Dictionary in clock.advance(delta, board_is_covered):
##         match event.kind: WaveClock.EVENT_FIRE: ...  # pulse now
##     clock.mark_pulse(auto)        # the pulse started (by the player or the clock)
##     clock.mark_replay_done()      # its replay is over
##     clock.begin_wave(1) / clock.finish()
##     clock.rewind_to(0)            # the player rewound to wave 1 (spec 15.19)
##
## PHASES
##   idle    nothing measured yet (before begin_wave) or after finish()
##   break   auto-pulse levels only, from wave 2 on: the short visible pause
##           (BREAK_SECONDS) before the countdown of a wave starts. Planning
##           time already counts; the countdown does not. Wave 1 (index 0)
##           has no break (spec 15.36): begin_wave(0), rewind_to(0) and
##           restore(..., 0) go straight to plan.
##   plan    the player plans the wave. plan_elapsed grows; on an auto-pulse
##           level countdown_elapsed grows too, and at `limit` advance()
##           returns EVENT_FIRE, exactly once per wave.
##   replay  the pulse runs; replay_elapsed grows.
##   ended   the level is over.
## While `held` is true (a menu, the tutorial, a dialog, a visible hint or the
## debug console covers the board) nothing grows in any phase.
##
## TIMER SETTING (WCAG 2.2.1 Timing Adjustable). The level gives the Standard
## planning time (LevelData.auto_pulse_seconds, 0 = no auto-pulse); the
## player's setting multiplies it: standard x1, long x2, very_long x4, off =
## no auto-pulse at all (the level plays like any other). set_timer_mode()
## applies a change at once and keeps the time already used.
##
## EVENTS from advance(), each a Dictionary {kind: StringName, seconds: int}:
##   EVENT_START  the countdown runs (seconds = time left): when the break of
##                wave 2 or later ends, and for wave 1, which has no break, on
##                the first advance() that is not held and moves time. Once
##                per wave start (begin_wave, rewind_to, restore); a pulse
##                before it cancels it.
##   EVENT_WARN   the countdown reached WARN_AT seconds (10, then 5)
##   EVENT_TICK   the countdown reached 3, 2 or 1 second (a soft tick)
##   EVENT_FIRE   time is up: the owner fires the pulse
## A large delta that crosses several marks returns only the last one, and
## nothing but EVENT_FIRE once time is up.
##
## THE TIMES AS SHOWN. A shown number is a whole second of the try's own
## stopwatch: the real times are added in the order they happened (wave 1's
## planning, its replay, wave 2's planning, ...), and a part is shown as the
## whole seconds of that sum after it less the whole seconds before it
## (whole_seconds(): rounded down). So every part is its real time rounded
## down or up, less than a second off and never under 0; a wave's time is its
## planning plus its replay, the totals are the sums of their columns, and
## the Total is the real time of the try rounded down, what a stopwatch
## shows. The numbers of a wave do not change when later waves are added, so
## what was spoken after wave 1 still stands on the result screen. (Each part
## rounded down by itself gave "0:17 planning + 0:01 replay = 0:19"; the
## parts rounded down first and then added left the Total up to two seconds
## a wave behind the real time.) A part that is missing, negative or not a
## number counts 0.
## shown_times() is that table, and every text that names a time of a try
## reads it: wave_text(), spoken_wave(), result_rows(), the clock's
## shown_total() and shown_plan() (the readout's "Total time" and "Planning
## time", WavePacer.speech_text()) and the result screen's
## LevelComplete.time_sum(). No text takes one wave's record and rounds it by
## itself: from zero it could say a second less than the wave's row. The
## records, totals(), summary(), clean_summary() and to_data() keep the real
## times: they are what is saved in the resume state and sent as play data
## (PlayReport), and no text may round them.
##
## RECORDS. Every pulsed wave leaves {wave: int (1-based), plan: float,
## replay: float, auto: bool} in `records`; summary() adds the totals and is
## what travels to the wave's announcement and the result screen. to_data() /
## restore() carry the clock through the Settings round trip (the board's
## resume state); a restored countdown of wave 2 or later starts with a break
## again, a restored wave 1 without one (its EVENT_START comes again on the
## first advance()), and neither with less than RESUME_GRACE seconds left.

const I18n := preload("res://src/systems/i18n.gd")

const PHASE_IDLE: StringName = &"idle"
const PHASE_BREAK: StringName = &"break"
const PHASE_PLAN: StringName = &"plan"
const PHASE_REPLAY: StringName = &"replay"
const PHASE_ENDED: StringName = &"ended"

const EVENT_START: StringName = &"start"
const EVENT_WARN: StringName = &"warn"
const EVENT_TICK: StringName = &"tick"
const EVENT_FIRE: StringName = &"fire"

## Player setting values (SettingsManager.auto_pulse_timer), in menu order.
const TIMER_STANDARD: StringName = &"standard"
const TIMER_LONG: StringName = &"long"
const TIMER_VERY_LONG: StringName = &"very_long"
const TIMER_OFF: StringName = &"off"
const TIMER_MODES: Array[StringName] = [TIMER_STANDARD, TIMER_LONG, TIMER_VERY_LONG, TIMER_OFF]
## Planning time factor per setting; 0 = no auto-pulse.
const TIMER_FACTORS: Dictionary = {
	&"standard": 1.0,
	&"long": 2.0,
	&"very_long": 4.0,
	&"off": 0.0,
}
## Menu labels per setting (English; show them through timer_label()).
const TIMER_LABELS: Dictionary = {
	&"standard": "Standard",
	&"long": "Long (x2)",
	&"very_long": "Very long (x4)",
	&"off": "Off (I pulse myself)",
}

## The visible pause before each countdown starts (seconds).
const BREAK_SECONDS: float = 2.0
## Countdown marks that are announced to screen readers.
const WARN_AT: Array[int] = [10, 5]
## The last seconds that tick.
const TICK_FROM: int = 3
## A countdown restored after Settings has at least this much time left.
const RESUME_GRACE: float = 10.0

## Waves of the level (GameSession.turns_total).
var turns_total: int = 0
## Standard planning seconds from the level (0 = no auto-pulse).
var base_seconds: int = 0
## The player's timer setting (one of TIMER_MODES).
var timer_mode: StringName = TIMER_STANDARD
## Countdown length in seconds for this level and setting; 0 = no auto-pulse.
var limit: float = 0.0
## The wave being planned or replayed (0-based).
var wave: int = 0
var phase: StringName = PHASE_IDLE
## Planning time of the current wave (break included, held time excluded).
var plan_elapsed: float = 0.0
## Time counted against `limit` (no break, no held time).
var countdown_elapsed: float = 0.0
## Seconds left of the break.
var break_left: float = 0.0
## Replay time of the current wave.
var replay_elapsed: float = 0.0
## True when the last advance() call was held.
var held: bool = false
## One entry per pulsed wave: {wave, plan, replay, auto}.
var records: Array[Dictionary] = []

var _fired: bool = false
var _auto_pulse: bool = false
## Wave 1 has no break: its EVENT_START waits for the first free advance().
var _start_pending: bool = false


## Sets the level and the setting. Clears the records.
func configure(p_turns_total: int, p_base_seconds: int, p_timer_mode: StringName = TIMER_STANDARD) -> void:
	turns_total = maxi(0, p_turns_total)
	base_seconds = maxi(0, p_base_seconds)
	records.clear()
	wave = 0
	phase = PHASE_IDLE
	plan_elapsed = 0.0
	countdown_elapsed = 0.0
	break_left = 0.0
	replay_elapsed = 0.0
	_fired = false
	_auto_pulse = false
	_start_pending = false
	set_timer_mode(p_timer_mode)


## Factor of a timer setting (1, 2, 4, or 0 for off). Unknown = standard.
static func timer_factor(mode: StringName) -> float:
	return float(TIMER_FACTORS.get(clean_timer_mode(mode), 1.0))


## `value` as a known timer setting; anything else gives standard.
static func clean_timer_mode(value: Variant) -> StringName:
	if value is StringName or value is String:
		var mode: StringName = StringName(str(value))
		if TIMER_MODES.has(mode):
			return mode
	return TIMER_STANDARD


## Applies the player's timer setting now. Time already used stays used; a
## wave that is now untimed simply has no countdown.
func set_timer_mode(mode: StringName) -> void:
	timer_mode = clean_timer_mode(mode)
	set_base_seconds(base_seconds)


## Changes the level's Standard planning time (tests, debug). 0 = none.
func set_base_seconds(seconds: int) -> void:
	base_seconds = maxi(0, seconds)
	limit = float(base_seconds) * timer_factor(timer_mode)
	if limit <= 0.0 and phase == PHASE_BREAK:
		# No countdown any more: the break has nothing to wait for.
		phase = PHASE_PLAN
		break_left = 0.0


## True when this level and setting pulse by themselves.
func is_auto() -> bool:
	return limit > 0.0


## Starts planning wave `index` (0-based). On an auto-pulse level the
## countdown of wave 2 and later first waits BREAK_SECONDS; wave 1 (index 0)
## starts in plan with no break, and its EVENT_START comes on the first
## advance() that moves time. A jump past waves that were never
## recorded (debug skips) records them with the time measured so far.
func begin_wave(index: int) -> void:
	if phase == PHASE_ENDED:
		return
	if (phase == PHASE_PLAN or phase == PHASE_BREAK) and index > wave:
		_record(plan_elapsed, 0.0, false)
	while records.size() < index:
		records.append({"wave": records.size() + 1, "plan": 0.0, "replay": 0.0, "auto": false})
	wave = maxi(0, index)
	plan_elapsed = 0.0
	countdown_elapsed = 0.0
	replay_elapsed = 0.0
	_fired = false
	_auto_pulse = false
	_start_pending = false
	_start_break()


## The player rewound to the planning of wave `index` (0-based, not after the
## current wave; spec 15.19). The records of that wave and of every later one
## are dropped, so undone waves leave no time behind, and the wave starts as
## new: planning time 0 and, on an auto-pulse level, the full countdown again
## (after the break from wave 2 on; wave 1 has none, as in begin_wave()).
## Does nothing once the level is over.
func rewind_to(index: int) -> void:
	if phase == PHASE_ENDED or index < 0 or index > wave:
		return
	records = records.slice(0, index)
	phase = PHASE_IDLE
	begin_wave(index)


func _start_break() -> void:
	if is_auto() and wave == 0:
		phase = PHASE_PLAN
		break_left = 0.0
		_start_pending = true
	elif is_auto():
		phase = PHASE_BREAK
		break_left = BREAK_SECONDS
	else:
		phase = PHASE_PLAN
		break_left = 0.0


## Wave 1's EVENT_START with no time gone, once: the board says the countdown
## before the long lines of a level's start. [] where none is due; else the
## first advance() has it.
func begin_now() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase != PHASE_PLAN or not _start_pending:
		return events
	_start_pending = false
	if is_auto() and not _fired:
		events.append({"kind": EVENT_START, "seconds": seconds_left()})
	return events


## Moves time on by `delta` seconds; nothing moves while `p_held`. Returns the
## events of this step (see the header).
func advance(delta: float, p_held: bool = false) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	held = p_held
	if p_held or not is_finite(delta) or delta <= 0.0:
		return events
	match phase:
		PHASE_BREAK:
			plan_elapsed += delta
			break_left -= delta
			if break_left > 0.0:
				return events
			var spill: float = -break_left
			break_left = 0.0
			phase = PHASE_PLAN
			events.append({"kind": EVENT_START, "seconds": seconds_left()})
			if spill > 0.0:
				events.append_array(_count_down(spill, false))
		PHASE_PLAN:
			events.append_array(begin_now())
			events.append_array(_count_down(delta, true))
		PHASE_REPLAY:
			replay_elapsed += delta
	return events


func _count_down(delta: float, add_plan: bool) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if add_plan:
		plan_elapsed += delta
	if not is_auto() or _fired:
		return events
	var before: int = seconds_left()
	countdown_elapsed += delta
	if time_left() <= 0.0:
		_fired = true
		events.append({"kind": EVENT_FIRE, "seconds": 0})
		return events
	var after: int = seconds_left()
	if after >= before:
		return events
	# Only the last mark crossed in this step.
	for mark: int in range(TICK_FROM, 0, -1):
		if before > mark and after <= mark:
			events = [{"kind": EVENT_TICK, "seconds": after}]
	for mark: int in WARN_AT:
		if before > mark and after <= mark:
			events.append({"kind": EVENT_WARN, "seconds": mark})
			break
	return events


## The pulse of the current wave started (`auto` = fired by the countdown).
## Ends its planning time and starts its replay time.
func mark_pulse(auto: bool = false) -> void:
	if phase == PHASE_ENDED:
		return
	_auto_pulse = auto
	_fired = true
	_start_pending = false
	break_left = 0.0
	replay_elapsed = 0.0
	phase = PHASE_REPLAY


## The replay of the current wave is over: its record is written.
func mark_replay_done() -> void:
	if phase != PHASE_REPLAY:
		return
	_record(plan_elapsed, replay_elapsed, _auto_pulse)
	phase = PHASE_IDLE


func _record(plan: float, replay: float, auto: bool) -> void:
	var entry: Dictionary = {"wave": wave + 1, "plan": plan, "replay": replay, "auto": auto}
	if wave < records.size():
		records[wave] = entry
	else:
		while records.size() < wave:
			records.append({"wave": records.size() + 1, "plan": 0.0, "replay": 0.0, "auto": false})
		records.append(entry)


## The level is over; nothing is measured any more.
func finish() -> void:
	if phase == PHASE_REPLAY:
		mark_replay_done()
	phase = PHASE_ENDED
	break_left = 0.0
	_start_pending = false


## Seconds left on the countdown (the full limit during the break; 0 without
## auto-pulse).
func time_left() -> float:
	if not is_auto():
		return 0.0
	return maxf(0.0, limit - countdown_elapsed)


## time_left() rounded up to whole seconds, as shown.
func seconds_left() -> int:
	return ceili(time_left() - 0.0001)


## 1.0 with the countdown full, 0.0 when time is up.
func fraction_left() -> float:
	if not is_auto():
		return 0.0
	return clampf(time_left() / limit, 0.0, 1.0)


## Whole seconds left of the break, as shown ("Next wave in 2").
func break_seconds_left() -> int:
	return ceili(break_left - 0.0001)


## True while the countdown of the current wave can still fire.
func is_counting() -> bool:
	return is_auto() and (phase == PHASE_PLAN or phase == PHASE_BREAK) and not _fired


## Plan and replay totals over `records`: {plan, replay, total}, the real
## times (for a text use shown_total() or shown_times()).
func totals() -> Dictionary:
	var plan: float = 0.0
	var replay: float = 0.0
	for entry: Dictionary in records:
		plan += float(entry.get("plan", 0.0))
		replay += float(entry.get("replay", 0.0))
	return {"plan": plan, "replay": replay, "total": plan + replay}


## The whole try's time as it is shown and spoken: the real time of the
## records so far in whole seconds, which is shown_times()'s total.
func shown_total() -> int:
	return whole_seconds(_time_of(records, records.size()))


## The planning time of the current wave so far as it is spoken while the
## wave is planned: the number its row of shown_times() has when it is pulsed
## now (THE TIMES AS SHOWN), not plan_elapsed rounded down by itself.
func shown_plan() -> int:
	var before: float = _time_of(records, mini(wave, records.size()))
	return whole_seconds(before + maxf(0.0, plan_elapsed)) - whole_seconds(before)


## Plain data for the wave's announcement, the result screen and the play
## report: {waves: records copy, plan_total, replay_total, total, turns_total,
## auto_pulse_seconds (the level's Standard time), timer (setting), limit
## (seconds, 0 = none)}. The times are the real ones, fractions and all; a
## text reads them through shown_times() (THE TIMES AS SHOWN).
func summary() -> Dictionary:
	var sums: Dictionary = totals()
	return {
		"waves": records.duplicate(true),
		"plan_total": sums["plan"],
		"replay_total": sums["replay"],
		"total": sums["total"],
		"turns_total": turns_total,
		"auto_pulse_seconds": base_seconds,
		"timer": String(timer_mode),
		"limit": limit,
	}


## What a new clock needs to continue this one after Settings.
func to_data() -> Dictionary:
	return {
		"records": records.duplicate(true),
		"wave": wave,
		"plan_elapsed": plan_elapsed,
		"countdown_elapsed": countdown_elapsed,
	}


## Continues a clock from to_data() at wave `index` (the session's turn
## index after the resume). Call configure() first. Bad data is ignored.
func restore(data: Variant, index: int) -> void:
	var kept: Array[Dictionary] = []
	var plan: float = 0.0
	var counted: float = 0.0
	if data is Dictionary:
		var source: Dictionary = data
		kept = clean_records(source.get("records", []))
		if int(_number(source, "wave", -1.0)) == index:
			plan = _number(source, "plan_elapsed", 0.0)
			counted = _number(source, "countdown_elapsed", 0.0)
	records = kept.slice(0, maxi(0, index))
	begin_wave(index)
	plan_elapsed = maxf(0.0, plan)
	if is_auto():
		countdown_elapsed = clampf(counted, 0.0, maxf(0.0, limit - RESUME_GRACE))


## A safe copy of wave records from outside data.
static func clean_records(value: Variant) -> Array[Dictionary]:
	var clean: Array[Dictionary] = []
	if not (value is Array):
		return clean
	var list: Array = value
	for entry: Variant in list:
		if not (entry is Dictionary):
			continue
		var data: Dictionary = entry
		clean.append({
			"wave": clean.size() + 1,
			"plan": maxf(0.0, _number(data, "plan", 0.0)),
			"replay": maxf(0.0, _number(data, "replay", 0.0)),
			"auto": bool(data.get("auto", false)),
		})
	return clean


## A safe copy of a summary() from navigate params ({} when unusable).
static func clean_summary(value: Variant) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var data: Dictionary = value
	var waves: Array[Dictionary] = clean_records(data.get("waves", []))
	if waves.is_empty():
		return {}
	var plan: float = 0.0
	var replay: float = 0.0
	for entry: Dictionary in waves:
		plan += float(entry["plan"])
		replay += float(entry["replay"])
	return {
		"waves": waves,
		"plan_total": plan,
		"replay_total": replay,
		"total": plan + replay,
		"turns_total": int(_number(data, "turns_total", float(waves.size()))),
		"auto_pulse_seconds": int(_number(data, "auto_pulse_seconds", 0.0)),
		"timer": String(clean_timer_mode(data.get("timer", ""))),
		"limit": maxf(0.0, _number(data, "limit", 0.0)),
	}


# ----------------------------------------------------------------------------
# Texts (in the active language, I18n, spec 15.22)
# ----------------------------------------------------------------------------

## The menu label of a timer setting ("Long (x2)"), translated; an unknown
## mode gives the Standard label.
static func timer_label(mode: StringName) -> String:
	if TIMER_LABELS.has(mode):
		return I18n.t(str(TIMER_LABELS[mode]))
	return I18n.t(str(TIMER_LABELS[TIMER_STANDARD]))


## A time as it is shown and spoken: whole seconds, rounded down, never under
## 0 (0 for a time that is not a number). A time of a try is not rounded with
## this by itself: it is read from shown_times().
static func whole_seconds(seconds: float) -> int:
	return maxi(0, floori(seconds + 0.0001)) if is_finite(seconds) else 0


## THE TIMES AS SHOWN of a summary() or clean_summary() (or of anything with
## "waves"): {waves: one {wave: int (from 1), plan: int, replay: int, total:
## int, auto: bool} per record, plan: int, replay: int, total: int}, all in
## whole seconds. The real times are added in the order they happened; plan
## and replay of a wave are the whole seconds of that sum after the part less
## those before it (a part that is missing, negative or not a number adds
## 0), its total is their sum, and the three totals are the sums of their
## columns, so total = plan + replay as well and total is the whole seconds
## of the real time of all waves. The rows of the first waves are the same
## in the table of a longer try. Entries that are not Dictionaries are left
## out; the summary's own plan_total / replay_total / total are not read, and
## nothing is written.
static func shown_times(p_summary: Dictionary) -> Dictionary:
	var shown: Array[Dictionary] = []
	var plan_sum: int = 0
	var replay_sum: int = 0
	# The real time so far, and its whole seconds. _time_of() adds in the
	# same order, so both come to the same number to the last bit.
	var real: float = 0.0
	var whole: int = 0
	var waves: Variant = p_summary.get("waves", [])
	if waves is Array:
		var list: Array = waves
		for entry: Variant in list:
			if not (entry is Dictionary):
				continue
			var data: Dictionary = entry
			real += _part(data, "plan")
			var after_plan: int = whole_seconds(real)
			real += _part(data, "replay")
			var after_replay: int = whole_seconds(real)
			var plan: int = after_plan - whole
			var replay: int = after_replay - after_plan
			whole = after_replay
			shown.append({
				"wave": int(_number(data, "wave", float(shown.size() + 1))),
				"plan": plan,
				"replay": replay,
				"total": plan + replay,
				"auto": bool(data.get("auto", false)),
			})
			plan_sum += plan
			replay_sum += replay
	return {"waves": shown, "plan": plan_sum, "replay": replay_sum, "total": plan_sum + replay_sum}


# The real time of the first `count` wave records of `list`, added in the
# order it happened, as shown_times() adds it.
static func _time_of(list: Array, count: int) -> float:
	var real: float = 0.0
	for index: int in mini(count, list.size()):
		var entry: Variant = list[index]
		if entry is Dictionary:
			var data: Dictionary = entry
			real += _part(data, "plan")
			real += _part(data, "replay")
	return real


# One real time of a wave record ("plan" or "replay") as it counts for THE
# TIMES AS SHOWN: 0 when it is missing, negative or not a number.
static func _part(record: Dictionary, key: String) -> float:
	return maxf(0.0, _number(record, key, 0.0))


## "0:07", "1:05", "12:30": whole seconds, rounded down.
static func clock_text(seconds: float) -> String:
	var whole: int = whole_seconds(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


## "7 seconds", "1 second", "1 minute 5 seconds", "2 minutes".
static func spoken_time(seconds: float) -> String:
	var whole: int = whole_seconds(seconds)
	var minutes: int = whole / 60
	var rest: int = whole % 60
	var parts: PackedStringArray = PackedStringArray()
	if minutes > 0:
		parts.append(I18n.tn("%d minute", "%d minutes", minutes) % minutes)
	if rest > 0 or minutes == 0:
		parts.append(I18n.tn("%d second", "%d seconds", rest) % rest)
	return " ".join(parts)


## Wave `index` (from 0) of a summary() or clean_summary() as a line: "0:12
## planning + 0:04 replay = 0:16", with " (auto-pulse)" when the countdown
## fired it; "" where there is no such wave. It takes the whole try, never
## one record: the wave's numbers are its row of shown_times(), so the last
## time is the sum of the two before it as they are written (THE TIMES AS
## SHOWN).
static func wave_text(p_summary: Dictionary, index: int) -> String:
	var waves: Array = shown_times(p_summary)["waves"]
	if index < 0 or index >= waves.size():
		return ""
	return _row_text(waves[index])


# One wave of shown_times() as wave_text() writes it.
static func _row_text(row: Dictionary) -> String:
	var plan: int = int(row["plan"])
	var replay: int = int(row["replay"])
	var text: String = I18n.t("%s planning + %s replay = %s") % [clock_text(float(plan)), clock_text(float(replay)), clock_text(float(plan + replay))]
	if bool(row["auto"]):
		text = I18n.t("%s (auto-pulse)") % text
	return text


## The last wave's time for screen readers: "Wave 2 took 16 seconds: 12
## seconds planning, 4 seconds replay. Total so far 31 seconds." What it took
## is the sum of its two parts as spoken, and the total so far the sum of what
## the waves so far took, the real time so far in whole seconds
## (shown_times()). Empty without records.
static func spoken_wave(p_summary: Dictionary) -> String:
	var shown: Dictionary = shown_times(p_summary)
	var waves: Array = shown["waves"]
	if waves.is_empty():
		return ""
	var last: Dictionary = waves[waves.size() - 1]
	var template: String = I18n.t("Wave %d took %s: %s planning, %s replay. Total so far %s.")
	if bool(last["auto"]):
		template = I18n.t("Wave %d took %s: %s planning, %s replay, fired by the auto-pulse. Total so far %s.")
	return template % [
		int(last["wave"]), spoken_time(float(last["total"])), spoken_time(float(last["plan"])), spoken_time(float(last["replay"])),
		spoken_time(float(shown["total"]))]


## [label, value] rows for the result screen: one per wave, then the total,
## which is the sum of the rows above it (shown_times()): its planning the sum
## of the plannings written there, its replay the sum of the replays, and the
## time itself the real time of the try in whole seconds. Empty for an empty
## summary.
static func result_rows(p_summary: Dictionary) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var shown: Dictionary = shown_times(p_summary)
	var waves: Array = shown["waves"]
	if waves.is_empty():
		return rows
	for entry: Dictionary in waves:
		rows.append(PackedStringArray([I18n.t("Wave %d") % int(entry["wave"]), _row_text(entry)]))
	rows.append(PackedStringArray([I18n.t("Total time"), I18n.t("%s (planning %s, replay %s)") % [
		clock_text(float(shown["total"])), clock_text(float(shown["plan"])), clock_text(float(shown["replay"]))]]))
	return rows


static func _number(source: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = source.get(key, fallback)
	if value is int or value is float:
		var number: float = float(value)
		return number if is_finite(number) else fallback
	return fallback
