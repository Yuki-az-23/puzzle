extends RefCounted
## StageLight: the pure timing rules of the Dark Stage lights (no scene tree,
## no autoloads). One instance is one light (an operator, an Observer).
##
## `hit()` makes it rise; `step(delta)` raises `level` (0..1) over RISE_SECONDS
## until it is full, then lowers it over FALL_SECONDS. A `hit()` while it falls
## rises again from the current level, with no dip. Time left over in a step
## that passes full starts the fall, so the result does not depend on the frame
## rate. `fade_out()` stops any rise: the light only falls from where it is.
## `reset()` puts the level at 0 at once and stops rising (a freshly built
## board only).
##
## No light rises from 0 to full or falls from full to 0 in less than
## UiStyle.LIGHT_EASE_MIN (spec "no flash"). The statics are the rules the
## board reads: `envelope()` / `effect_seconds()` for one-shot effects,
## `observer_fill()`, `reflection_shown()`, `breath()` (the Emitter orb and
## the ready Observer) and `toward()`, a held light (an Observer's forecast
## ghost, its spill and its ready look: on while the forecast shows, with no
## fall of its own while held).

const UiStyle := preload("res://src/ui/ui_style.gd")

const RISE_SECONDS: float = 0.5
const FALL_SECONDS: float = 0.8
const BREATH_PERIOD: float = 6.0

## Brightness 0..1.
var level: float = 0.0

var _rising: bool = false


func hit() -> void:
	_rising = true


func is_lit() -> bool:
	return level > 0.0


func fade_out() -> void:
	_rising = false


func reset() -> void:
	level = 0.0
	_rising = false


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	var left: float = delta
	if _rising:
		var to_full: float = (1.0 - level) * RISE_SECONDS
		if left < to_full:
			level += left / RISE_SECONDS
			return
		left -= to_full
		level = 1.0
		_rising = false
	if level > 0.0:
		level = maxf(level - left / FALL_SECONDS, 0.0)


## How long a one-shot effect lasts: its own duration, but long enough to
## rise and fall by LIGHT_EASE_MIN each.
static func effect_seconds(duration: float) -> float:
	return maxf(duration, 2.0 * UiStyle.LIGHT_EASE_MIN)


## Alpha 0..1 of a one-shot effect at time `t`: rises linearly over
## LIGHT_EASE_MIN, holds, falls to 0 over LIGHT_EASE_MIN by effect_seconds().
static func envelope(t: float, duration: float) -> float:
	var total: float = effect_seconds(duration)
	if t <= 0.0 or t >= total:
		return 0.0
	var ease_sec: float = UiStyle.LIGHT_EASE_MIN
	return minf(minf(t / ease_sec, (total - t) / ease_sec), 1.0)


## How full an Observer is: delivered / required, 1.0 when nothing is required.
static func observer_fill(delivered: int, required: int) -> float:
	if required <= 0:
		return 1.0
	return clampf(float(delivered) / float(required), 0.0, 1.0)


## The floor reflection shows only in landscape, outside high contrast and
## reduced motion, and when the room under the board is at least half a cell.
static func reflection_shown(portrait: bool, high_contrast: bool, reduced: bool, room_px: float, cell_px: float) -> bool:
	return not portrait and not high_contrast and not reduced and room_px >= cell_px * 0.5


## The Emitter orb's slow breath: 0..1, period 6 s, 0 at t = 0.
static func breath(time_sec: float) -> float:
	return 0.5 - 0.5 * cos(TAU * time_sec / BREATH_PERIOD)


## A held light (GridCell FORECAST AND READY): `level` (0..1) moved by
## `delta` seconds towards 1 while `on`, over RISE_SECONDS from dark to
## full, and towards 0 while not, over FALL_SECONDS from full to dark. Held
## at full for as long as it is on. Pure; no frame rate makes it faster.
static func toward(level: float, on: bool, delta: float) -> float:
	var from: float = clampf(level, 0.0, 1.0)
	if delta <= 0.0:
		return from
	if on:
		return minf(from + delta / RISE_SECONDS, 1.0)
	return maxf(from - delta / FALL_SECONDS, 0.0)
