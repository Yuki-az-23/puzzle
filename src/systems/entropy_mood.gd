extends RefCounted
## The chaos / order atmosphere as numbers (spec 15.13): maps a chaos value
## and a level's entropy limits to one signed "mood position", and that
## position to the backdrop look, the reverb and the music's key bias.
##
##     const EntropyMood := preload("res://src/systems/entropy_mood.gd")
##     var p: float = EntropyMood.position_for(session.entropy, chaos)
##     var wet: float = EntropyMood.reverb_wet(p)
##
## Pure static functions on floats: no scene tree, no GameEvents, no state.
##
## MOOD POSITION p, from -1 to 1 (position()):
##   -1            at or below the stagnation threshold (deep order, stasis)
##   -BAND_EDGE    the lower edge of the equilibrium band
##    0            the middle of the band (balanced)
##   +BAND_EDGE    the upper edge of the band
##   +1            at or above the overload threshold (deep chaos)
## Linear in between, so p never decreases when chaos rises, and it is
## continuous at the band edges. Inside the band |p| <= BAND_EDGE. A level
## without entropy (or no level) is p = 0: the neutral, balanced mood.
##
## Everything else is a function of p, monotonic in each direction:
##   order_amount / chaos_amount   0-1, how far towards each end
##   calm_amount                   1 in the band's middle, 0 at its edges
##   motion_speed                  backdrop animation rate (still in order)
##   reverb_wet / room / spread    rise with p (dry and tight -> wide, washy)
##   reverb_damping                falls with p
##   key_bias                      0 = the music favours C major (home),
##                                 1 = it favours F major; rises with chaos
##   push(...)                     which way the player should push chaos
##
## Bad input (NaN, limits in the wrong order, an empty band) is cleaned up,
## never an error.

const GameTypes := preload("res://src/systems/game_types.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const I18n := preload("res://src/systems/i18n.gd")

## |p| at the edges of the equilibrium band.
const BAND_EDGE: float = 0.25

## push(): chaos is in the band, nothing to do.
const PUSH_NONE: int = 0
## push(): chaos is above the band: the player needs more order (less chaos).
const PUSH_ORDER: int = -1
## push(): chaos is below the band: the player needs more chaos.
const PUSH_CHAOS: int = 1

# Reverb values at p = -1, 0 and +1.
const WET: Vector3 = Vector3(0.03, 0.09, 0.26)
const ROOM: Vector3 = Vector3(0.12, 0.42, 0.82)
const DAMPING: Vector3 = Vector3(0.85, 0.55, 0.25)
const SPREAD: Vector3 = Vector3(0.25, 0.6, 1.0)
# Backdrop animation rate at p = -1, 0 and +1 (1 = full speed).
const MOTION: Vector3 = Vector3(0.0, 0.35, 1.0)


## The signed mood position for `chaos` (see the header), -1 to 1.
static func position(chaos: float, equilibrium_min: float, equilibrium_max: float, stagnation: float, overload: float) -> float:
	if is_nan(chaos):
		return 0.0
	var low: float = minf(equilibrium_min, equilibrium_max)
	var high: float = maxf(equilibrium_min, equilibrium_max)
	var floor_value: float = minf(stagnation, low)
	var ceiling: float = maxf(overload, high)
	if chaos < low:
		var span_below: float = low - floor_value
		var depth: float = 1.0 if span_below <= 0.001 else clampf((low - chaos) / span_below, 0.0, 1.0)
		return -(BAND_EDGE + (1.0 - BAND_EDGE) * depth)
	if chaos > high:
		var span_above: float = ceiling - high
		var height: float = 1.0 if span_above <= 0.001 else clampf((chaos - high) / span_above, 0.0, 1.0)
		return BAND_EDGE + (1.0 - BAND_EDGE) * height
	var half: float = (high - low) * 0.5
	if half <= 0.0005:
		return 0.0
	return BAND_EDGE * clampf((chaos - (low + half)) / half, -1.0, 1.0)


## position() with the limits of `entropy`; 0 (neutral) when it is null or
## disabled.
static func position_for(entropy: EntropyManager, chaos: float) -> float:
	if entropy == null or not entropy.enabled:
		return 0.0
	return position(chaos, entropy.equilibrium_min, entropy.equilibrium_max, entropy.stagnation_threshold, entropy.overload_threshold)


## True when `p` lies in the equilibrium band.
static func in_band(p: float) -> bool:
	return absf(p) <= BAND_EDGE + 0.000001


## Which way the player should push chaos: PUSH_ORDER above the band,
## PUSH_CHAOS below it, PUSH_NONE inside (or NaN).
static func push(chaos: float, equilibrium_min: float, equilibrium_max: float) -> int:
	if is_nan(chaos):
		return PUSH_NONE
	if chaos > maxf(equilibrium_min, equilibrium_max):
		return PUSH_ORDER
	if chaos < minf(equilibrium_min, equilibrium_max):
		return PUSH_CHAOS
	return PUSH_NONE


## Short words for a push value: "more order", "more chaos", "balanced".
static func push_words(direction: int) -> String:
	match direction:
		PUSH_ORDER:
			return I18n.t("more order")
		PUSH_CHAOS:
			return I18n.t("more chaos")
	return I18n.t("balanced")


## How far towards order, 0-1 (0 for p >= 0).
static func order_amount(p: float) -> float:
	return clampf(-p, 0.0, 1.0)


## How far towards chaos, 0-1 (0 for p <= 0).
static func chaos_amount(p: float) -> float:
	return clampf(p, 0.0, 1.0)


## 1 in the middle of the equilibrium band, falling to 0 at its edges and
## staying 0 outside.
static func calm_amount(p: float) -> float:
	return 1.0 - clampf(absf(p) / BAND_EDGE, 0.0, 1.0)


## Backdrop animation rate, 0 (still, deep order) to 1 (deep chaos).
static func motion_speed(p: float) -> float:
	return _three_point(MOTION, p)


## Reverb wet level (AudioEffectReverb.wet): dry in order, washy in chaos.
static func reverb_wet(p: float) -> float:
	return _three_point(WET, p)


## Reverb room size (AudioEffectReverb.room_size).
static func reverb_room(p: float) -> float:
	return _three_point(ROOM, p)


## Reverb damping (AudioEffectReverb.damping): falls as chaos rises.
static func reverb_damping(p: float) -> float:
	return _three_point(DAMPING, p)


## Reverb stereo spread (AudioEffectReverb.spread).
static func reverb_spread(p: float) -> float:
	return _three_point(SPREAD, p)


## Key bias of the music, 0-1: 0 favours C major (the home key; equilibrium
## and order), 1 favours F major (deep chaos).
static func key_bias(p: float) -> float:
	if is_nan(p):
		return 0.0
	return clampf(p, 0.0, 1.0)


# Piecewise linear through values.x at p = -1, values.y at 0, values.z at 1.
static func _three_point(values: Vector3, p: float) -> float:
	if is_nan(p):
		return values.y
	var t: float = clampf(p, -1.0, 1.0)
	if t < 0.0:
		return lerpf(values.y, values.x, -t)
	return lerpf(values.y, values.z, t)
