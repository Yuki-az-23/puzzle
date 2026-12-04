extends RefCounted
## Vibration ("haptics") rules (spec 15.18): which game event gives which
## vibration pattern at which setting. Pure data and static functions: no
## scene tree, no Input calls. The driver src/systems/haptics.gd plays the
## patterns on a phone or a game controller.
##
##     const HapticsPlan := preload("res://src/systems/haptics_plan.gd")
##     var pattern: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, HapticsPlan.LEVEL_SOFT)
##
## The game is calm on purpose, so every pattern is short and soft, the
## player can turn vibration off, and a bad result never vibrates: a lost
## particle, an overload, a stasis and a level that was not won give NOTHING.
##
## pattern(event, level) returns {} for "nothing", or:
##   {handheld_ms: int     phone: length of one pulse in milliseconds
##    handheld_amplitude: float  phone: strength of that pulse, 0-1 (native
##                         builds; a browser's navigator.vibrate has none)
##    weak: float          controller: high-frequency (light) motor, 0-1
##    strong: float        controller: low-frequency (heavy) motor, 0-1
##    seconds: float       controller: length of one pulse
##    pulses: int          how many pulses (1, or 2 for a perfect turn)
##    gap_seconds: float}  silence between two pulses (0 when pulses is 1)
##
## Events (EVENTS) and their pattern at the Soft level (SOFT):
##   pulse         the player fired the pulse: one soft pulse
##   collect       a particle was collected: a very light tick
##   combo         a combo: slightly longer, a touch of the heavy motor
##   perfect_turn  two soft pulses with a gap
##   level_won     one warm, longer pulse
##   rewind        the player rewound a wave (spec 15.19): one soft pulse,
##                 lighter than the pulse's
##   lost, overload, stasis, level_lost: nothing (QUIET_EVENTS)
##
## Levels (LEVELS; SettingsManager.haptics): off = nothing at all, soft (the
## default) = the SOFT table, strong = the SOFT table times STRONG_SCALE in
## both amplitude and length, then cut to the caps MAX_WEAK, MAX_STRONG,
## MAX_HANDHELD_MS, MAX_HANDHELD_AMPLITUDE and MAX_SECONDS. An unknown event
## or level gives {}. On a phone every pattern has the same strength:
## HANDHELD_AMPLITUDE at Soft, scaled and capped at Strong, so the device's
## own default strength (often full) is never used.
##
## The web (owner's decision 2026-12-03, amending spec 15.18's 60 ms cap for
## the browser only): navigator.vibrate takes a length and no strength, and
## many phones do not produce a pulse of 10-40 ms at all. So the driver sends
## web_ms(handheld_ms) to the browser: twice the length, never under
## MIN_WEB_MS (30) and never over MAX_WEB_MS (120). Soft then sends 30
## (collect), 40 (rewind), 50 (pulse), 70 (combo) and 80 ms (win), Strong 30,
## 60, 76, 106 and 120 ms. The web bound of a whole pattern is its pulses
## times MAX_WEB_MS: at most 240 ms of vibration (a perfect turn's two
## pulses), still under MAX_SECONDS, and every web pulse ends inside its
## pattern's own length (length_msec), so patterns never overlap. Native
## phones (Input.vibrate_handheld with an amplitude) and controllers keep the
## table and the caps above; the rate limit and QUIET_EVENTS are the same
## everywhere.
##
## Rate limit: allows(event, now_msec, last_msec) is false while the last
## pattern of the same event started less than MIN_INTERVAL_MSEC[event] ago,
## so a wave of collected particles gives at most one tick per 120 ms and
## never a buzz. Events without an entry are not limited.

const I18n := preload("res://src/systems/i18n.gd")

const LEVEL_OFF: StringName = &"off"
const LEVEL_SOFT: StringName = &"soft"
const LEVEL_STRONG: StringName = &"strong"
const LEVELS: Array[StringName] = [LEVEL_OFF, LEVEL_SOFT, LEVEL_STRONG]
const LEVEL_DEFAULT: StringName = LEVEL_SOFT
const LEVEL_LABELS: Dictionary = {
	LEVEL_OFF: "Off",
	LEVEL_SOFT: "Soft",
	LEVEL_STRONG: "Strong",
}

const EVENT_PULSE: StringName = &"pulse"
const EVENT_COLLECT: StringName = &"collect"
const EVENT_COMBO: StringName = &"combo"
const EVENT_PERFECT_TURN: StringName = &"perfect_turn"
const EVENT_LEVEL_WON: StringName = &"level_won"
const EVENT_REWIND: StringName = &"rewind"
const EVENT_LOST: StringName = &"lost"
const EVENT_OVERLOAD: StringName = &"overload"
const EVENT_STASIS: StringName = &"stasis"
const EVENT_LEVEL_LOST: StringName = &"level_lost"
const EVENTS: Array[StringName] = [
	EVENT_PULSE, EVENT_COLLECT, EVENT_COMBO, EVENT_PERFECT_TURN, EVENT_LEVEL_WON,
	EVENT_REWIND, EVENT_LOST, EVENT_OVERLOAD, EVENT_STASIS, EVENT_LEVEL_LOST,
]
## Events that never vibrate at any level: nobody is punished through the body.
const QUIET_EVENTS: Array[StringName] = [
	EVENT_LOST, EVENT_OVERLOAD, EVENT_STASIS, EVENT_LEVEL_LOST,
]

## The Soft patterns: [handheld_ms, weak, strong, seconds, pulses, gap_seconds].
const SOFT: Dictionary = {
	EVENT_PULSE: [25, 0.25, 0.0, 0.08, 1, 0.0],
	EVENT_COLLECT: [10, 0.12, 0.0, 0.04, 1, 0.0],
	EVENT_COMBO: [35, 0.3, 0.1, 0.12, 1, 0.0],
	EVENT_PERFECT_TURN: [25, 0.25, 0.0, 0.08, 2, 0.09],
	EVENT_LEVEL_WON: [40, 0.3, 0.25, 0.16, 1, 0.0],
	EVENT_REWIND: [20, 0.2, 0.0, 0.07, 1, 0.0],
}

## Strong = Soft times this, in amplitude and in length (never above 1.6).
const STRONG_SCALE: float = 1.5
## Nothing, at any level, goes above these.
const MAX_WEAK: float = 0.6
const MAX_STRONG: float = 0.6
const MAX_HANDHELD_MS: int = 60
const MAX_HANDHELD_AMPLITUDE: float = 0.6
## Strength of every phone pulse at Soft (0-1); Strong scales it.
const HANDHELD_AMPLITUDE: float = 0.35
const MAX_SECONDS: float = 0.3
## The browser's navigator.vibrate only (see the header): the native length
## times WEB_SCALE, kept between MIN_WEB_MS and MAX_WEB_MS.
const WEB_SCALE: int = 2
const MIN_WEB_MS: int = 30
const MAX_WEB_MS: int = 120

## Shortest time between two patterns of the same event, in milliseconds.
const MIN_INTERVAL_MSEC: Dictionary = {
	EVENT_COLLECT: 120,
	EVENT_COMBO: 300,
}


## The pattern for `event` at the setting `level` (see the header), {} for
## "nothing". Always a fresh Dictionary.
static func pattern(event: StringName, level: StringName) -> Dictionary:
	if level != LEVEL_SOFT and level != LEVEL_STRONG:
		return {}
	if event in QUIET_EVENTS or not SOFT.has(event):
		return {}
	var row: Array = SOFT[event]
	var scale: float = STRONG_SCALE if level == LEVEL_STRONG else 1.0
	return {
		"handheld_ms": mini(roundi(float(row[0]) * scale), MAX_HANDHELD_MS),
		"handheld_amplitude": minf(HANDHELD_AMPLITUDE * scale, MAX_HANDHELD_AMPLITUDE),
		"weak": minf(float(row[1]) * scale, MAX_WEAK),
		"strong": minf(float(row[2]) * scale, MAX_STRONG),
		"seconds": minf(float(row[3]) * scale, MAX_SECONDS),
		"pulses": int(row[4]),
		"gap_seconds": float(row[5]),
	}


## The length the browser's navigator.vibrate is asked for, for a phone pulse
## of `ms` milliseconds (a pattern's handheld_ms): clampi(ms * 2, 30, 120),
## and 0 for 0 or less (no pulse stays no pulse). The web path of the driver
## only; a native phone gets `ms` itself.
static func web_ms(ms: int) -> int:
	if ms <= 0:
		return 0
	return clampi(ms * WEB_SCALE, MIN_WEB_MS, MAX_WEB_MS)


## False while a pattern of the same `event` started less than its minimum
## interval ago (`last_msec`; pass a negative number for "never").
static func allows(event: StringName, now_msec: int, last_msec: int) -> bool:
	if last_msec < 0:
		return true
	return now_msec - last_msec >= min_interval_msec(event)


## The rate limit of `event` in milliseconds, 0 when it has none.
static func min_interval_msec(event: StringName) -> int:
	return int(MIN_INTERVAL_MSEC.get(event, 0))


## Time from the start of a pattern to the end of its last pulse on a
## controller, in milliseconds (0 for {}).
static func length_msec(pattern_data: Dictionary) -> int:
	if pattern_data.is_empty():
		return 0
	var pulses: int = maxi(int(pattern_data.get("pulses", 1)), 1)
	var seconds: float = float(pattern_data.get("seconds", 0.0))
	var gap: float = float(pattern_data.get("gap_seconds", 0.0))
	return roundi((seconds * float(pulses) + gap * float(pulses - 1)) * 1000.0)


## `value` as a level, LEVEL_DEFAULT when it is not one of LEVELS.
static func valid_level(value: Variant) -> StringName:
	if value is String or value is StringName:
		var level: StringName = StringName(value)
		if level in LEVELS:
			return level
	return LEVEL_DEFAULT


## "Soft" for &"soft", in the active language (I18n); the id capitalised for
## anything unknown.
static func level_label(level: StringName) -> String:
	if LEVEL_LABELS.has(level):
		return I18n.t(str(LEVEL_LABELS[level]))
	return String(level).capitalize()
