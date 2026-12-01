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
##           has no break (spec 15.36 draft): begin_wave(0), rewind_to(0) and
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
## RECORDS. Every pulsed wave leaves {wave: int (1-based), plan: float,
## replay: float, auto: bool} in `records`; summary() adds the totals and is
## what travels to the turn banner and the result screen. to_data() /
## restore() carry the clock through the Settings round trip (the board's
## resume state); a restored countdown of wave 2 or later starts with a break
## again, a restored wave 1 without one (its EVENT_START comes again on the
## first advance()), and neither with less than RESUME_GRACE seconds left.

const Self := preload("res://src/systems/wave_clock.gd")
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
			if _start_pending:
				_start_pending = false
				if is_auto() and not _fired:
					events.append({"kind": EVENT_START, "seconds": seconds_left()})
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


## Plan and replay totals over `records`: {plan, replay, total}.
func totals() -> Dictionary:
	var plan: float = 0.0
	var replay: float = 0.0
	for entry: Dictionary in records:
		plan += float(entry.get("plan", 0.0))
		replay += float(entry.get("replay", 0.0))
	return {"plan": plan, "replay": replay, "total": plan + replay}


## Plain data for the turn banner and the result screen: {waves: records
## copy, plan_total, replay_total, total, turns_total, auto_pulse_seconds
## (the level's Standard time), timer (setting), limit (seconds, 0 = none)}.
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


## "0:07", "1:05", "12:30": whole seconds, rounded down.
static func clock_text(seconds: float) -> String:
	var whole: int = maxi(0, floori(seconds + 0.0001)) if is_finite(seconds) else 0
	return "%d:%02d" % [whole / 60, whole % 60]


## "7 seconds", "1 second", "1 minute 5 seconds", "2 minutes".
static func spoken_time(seconds: float) -> String:
	var whole: int = maxi(0, floori(seconds + 0.0001)) if is_finite(seconds) else 0
	var minutes: int = whole / 60
	var rest: int = whole % 60
	var parts: PackedStringArray = PackedStringArray()
	if minutes > 0:
		parts.append(I18n.tn("%d minute", "%d minutes", minutes) % minutes)
	if rest > 0 or minutes == 0:
		parts.append(I18n.tn("%d second", "%d seconds", rest) % rest)
	return " ".join(parts)


## One wave record as a line: "0:12 planning + 0:04 replay = 0:16", with
## " (auto-pulse)" when the countdown fired it.
static func wave_text(entry: Dictionary) -> String:
	var plan: float = _number(entry, "plan", 0.0)
	var replay: float = _number(entry, "replay", 0.0)
	var text: String = I18n.t("%s planning + %s replay = %s") % [clock_text(plan), clock_text(replay), clock_text(plan + replay)]
	if bool(entry.get("auto", false)):
		text = I18n.t("%s (auto-pulse)") % text
	return text


## The banner line after a wave: "Wave 2: 0:12 planning + 0:04 replay.
## Total 0:31". With `with_wave` false it leaves out "Wave 2: " (the board's
## banner names the wave on the line above). Empty without records.
static func banner_line(p_summary: Dictionary, with_wave: bool = true) -> String:
	var waves: Array = p_summary.get("waves", [])
	if waves.is_empty() or not (waves[waves.size() - 1] is Dictionary):
		return ""
	var last: Dictionary = waves[waves.size() - 1]
	var text: String = I18n.t("%s planning + %s replay") % [clock_text(_number(last, "plan", 0.0)), clock_text(_number(last, "replay", 0.0))]
	if with_wave:
		text = I18n.t("Wave %d: %s") % [int(_number(last, "wave", float(waves.size()))), text]
	if bool(last.get("auto", false)):
		text = I18n.t("%s (auto)") % text
	return I18n.t("%s.  Total %s") % [text, clock_text(_number(p_summary, "total", 0.0))]


## The same for screen readers: "Wave 2 took 16 seconds: 12 planning,
## 4 replay. Total so far 31 seconds."
static func spoken_wave(p_summary: Dictionary) -> String:
	var waves: Array = p_summary.get("waves", [])
	if waves.is_empty() or not (waves[waves.size() - 1] is Dictionary):
		return ""
	var last: Dictionary = waves[waves.size() - 1]
	var plan: float = _number(last, "plan", 0.0)
	var replay: float = _number(last, "replay", 0.0)
	var template: String = I18n.t("Wave %d took %s: %s planning, %s replay. Total so far %s.")
	if bool(last.get("auto", false)):
		template = I18n.t("Wave %d took %s: %s planning, %s replay, fired by the auto-pulse. Total so far %s.")
	return template % [
		int(_number(last, "wave", float(waves.size()))), spoken_time(plan + replay), spoken_time(plan), spoken_time(replay),
		spoken_time(_number(p_summary, "total", 0.0))]


## [label, value] rows for the result screen: one per wave, then the total.
## Empty for an empty summary.
static func result_rows(p_summary: Dictionary) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var waves: Array = p_summary.get("waves", [])
	if waves.is_empty():
		return rows
	for entry: Variant in waves:
		if entry is Dictionary:
			var data: Dictionary = entry
			rows.append(PackedStringArray([I18n.t("Wave %d") % int(_number(data, "wave", float(rows.size() + 1))), wave_text(data)]))
	rows.append(PackedStringArray([I18n.t("Total time"), I18n.t("%s (planning %s, replay %s)") % [
		clock_text(_number(p_summary, "total", 0.0)), clock_text(_number(p_summary, "plan_total", 0.0)),
		clock_text(_number(p_summary, "replay_total", 0.0))]]))
	return rows


static func _number(source: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = source.get(key, fallback)
	if value is int or value is float:
		var number: float = float(value)
		return number if is_finite(number) else fallback
	return fallback
