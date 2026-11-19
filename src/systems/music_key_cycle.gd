extends RefCounted
## The music's slow flow between C major and F major (spec 15.13): a
## deterministic schedule that holds one key for a few phrases, crossfades to
## the other over CROSSFADE_SECONDS, holds it, and crossfades back, forever.
##
##     const MusicKeyCycle := preload("res://src/systems/music_key_cycle.gd")
##     var cycle: MusicKeyCycle = MusicKeyCycle.new()
##     cycle.advance(delta, EntropyMood.key_bias(p))    # once per frame
##     bus_c_gain = cycle.gain_c(); bus_f_gain = cycle.gain_f()
##     var key: StringName = cycle.current_key()        # &"C" or &"F"
##
## Pure RefCounted, no scene tree: the same calls give the same schedule.
##
## Stages, in this order: HOLD_C -> TO_F -> HOLD_F -> TO_C -> HOLD_C ...
## A hold lasts hold_phrases() x PHRASE_SECONDS: between MIN_HOLD_PHRASES and
## MAX_HOLD_PHRASES. `bias` (EntropyMood.key_bias, 0-1) sets the split: at 0
## C is held for 4 phrases and F for 2 (the home key gets more time); at 1 it
## is the other way round. The hold that is running follows a bias change at
## once (it may end sooner or later, never before the current moment), so the
## music drifts towards F while chaos rises. Both keys are always heard.
##
## f_weight() is 0 in C and 1 in F, with a smoothstep curve during a
## crossfade; gain_c() / gain_f() turn it into an equal-power pair
## (cos / sin), so the loudness stays even through the change.

const KEY_C: StringName = &"C"
const KEY_F: StringName = &"F"

enum Stage { HOLD_C, TO_F, HOLD_F, TO_C }

## Length of a musical phrase: the drone's loop.
const PHRASE_SECONDS: float = 8.0
## Length of one key change.
const CROSSFADE_SECONDS: float = 8.0
const MIN_HOLD_PHRASES: int = 2
const MAX_HOLD_PHRASES: int = 4

## The running stage (Stage).
var stage: int = Stage.HOLD_C
## Seconds spent in the running stage.
var elapsed: float = 0.0
## Length of the running stage in seconds.
var stage_length: float = 0.0
## The bias the running stage was last sized with.
var bias: float = 0.0
## Completed key changes (crossfades) so far.
var changes: int = 0


func _init(start_bias: float = 0.0) -> void:
	reset(start_bias)


## Back to the start: holding C, sized for `start_bias`.
func reset(start_bias: float = 0.0) -> void:
	stage = Stage.HOLD_C
	elapsed = 0.0
	changes = 0
	bias = _clean(start_bias)
	stage_length = hold_seconds(KEY_C, bias)


## Phrases a hold of `key` lasts at `key_bias` (0-1).
static func hold_phrases(key: StringName, key_bias: float) -> int:
	var b: float = _clean(key_bias)
	if key == KEY_F:
		return roundi(lerpf(float(MIN_HOLD_PHRASES), float(MAX_HOLD_PHRASES), b))
	return roundi(lerpf(float(MAX_HOLD_PHRASES), float(MIN_HOLD_PHRASES), b))


## Seconds a hold of `key` lasts at `key_bias`.
static func hold_seconds(key: StringName, key_bias: float) -> float:
	return float(hold_phrases(key, key_bias)) * PHRASE_SECONDS


## Moves the schedule on by `delta` seconds with the given bias. Any delta
## works (a long one passes through several stages). Negative or NaN deltas
## are ignored.
func advance(delta: float, key_bias: float = 0.0) -> void:
	var b: float = _clean(key_bias)
	if not is_equal_approx(b, bias):
		bias = b
		if is_holding():
			stage_length = maxf(hold_seconds(held_key(), bias), elapsed)
	if is_nan(delta) or delta <= 0.0:
		return
	var left: float = delta
	var guard: int = 0
	while left > 0.0 and guard < 1000:
		guard += 1
		var room: float = stage_length - elapsed
		if left < room:
			elapsed += left
			return
		left -= maxf(room, 0.0)
		_next_stage()


## 0 while C is held, 1 while F is held, smoothly in between.
func f_weight() -> float:
	var t: float = clampf(elapsed / maxf(stage_length, 0.001), 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	match stage:
		Stage.TO_F:
			return eased
		Stage.HOLD_F:
			return 1.0
		Stage.TO_C:
			return 1.0 - eased
	return 0.0


## Linear gain of the C major layers (equal power with gain_f()).
func gain_c() -> float:
	return cos(f_weight() * PI * 0.5)


## Linear gain of the F major layers.
func gain_f() -> float:
	return sin(f_weight() * PI * 0.5)


## The key that is heard most right now: &"C" or &"F".
func current_key() -> StringName:
	return KEY_F if f_weight() >= 0.5 else KEY_C


## True during a hold (not a crossfade).
func is_holding() -> bool:
	return stage == Stage.HOLD_C or stage == Stage.HOLD_F


## True during a crossfade.
func is_crossfading() -> bool:
	return not is_holding()


## The key of the running hold, or the key a crossfade is heading to.
func held_key() -> StringName:
	return KEY_F if stage == Stage.HOLD_F or stage == Stage.TO_F else KEY_C


func _next_stage() -> void:
	elapsed = 0.0
	match stage:
		Stage.HOLD_C:
			stage = Stage.TO_F
			stage_length = CROSSFADE_SECONDS
		Stage.TO_F:
			stage = Stage.HOLD_F
			stage_length = hold_seconds(KEY_F, bias)
			changes += 1
		Stage.HOLD_F:
			stage = Stage.TO_C
			stage_length = CROSSFADE_SECONDS
		_:
			stage = Stage.HOLD_C
			stage_length = hold_seconds(KEY_C, bias)
			changes += 1


static func _clean(value: float) -> float:
	return 0.0 if is_nan(value) else clampf(value, 0.0, 1.0)
