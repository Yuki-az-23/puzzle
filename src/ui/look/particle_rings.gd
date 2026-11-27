extends RefCounted
## ParticleRings: the rules of the thin rings a lead particle sends out
## (spec 15.33; the approved mock's design C as the motion layer). Pure:
## static functions over plain values, no scene tree, no clock of its own,
## no random number. Particle (src/particles/particle.gd) keeps the state
## and draws; nothing here knows the node.
##
##     const ParticleRings := preload("res://src/ui/look/particle_rings.gd")
##
## A ring is one outline of the particle's own shape (the atlas's RING tile,
## additive) that starts just outside the bead, spreads, and fades:
##
##   turn        the particle's ring time in turns: it grows by
##               delta / period(state) each frame, so a change of state
##               changes the speed and never the place of a ring.
##   phase()     where ring `slot` is in its turn (0..1):
##               fract(turn + slot / SLOTS + seed_of(id)). With a constant
##               state that is the mock's fract(t / period + k / 3 + seed).
##   scale()     the ring's size in bead radii: SCALE_START at 0, growing
##               by at most SPREAD (Dense SPREAD_DENSE) and never by more
##               than CELL_REACH of the cell, so a ring never leaves its own
##               cell by more than a third.
##   alpha()     PEAK x sin(pi x p^0.7) x (1 - p / 2) x min(1, age /
##               BIRTH_SECONDS): dark at both ends of the turn, and dark on
##               a new bead (age: seconds since the bead appeared), so no
##               ring ever appears at its strength in one frame.
##               rise_seconds() is the time from dark to the peak inside a
##               turn; it and BIRTH_SECONDS are at least
##               UiStyle.LIGHT_EASE_MIN (tests/unit/test_stage_light.gd).
##   lag()       how far a ring has fallen behind a moving or Excited bead,
##               against its travel direction.
##   tint()      the ring's colour: the particle colour lightened, pale for
##               Refined.
##
## HOW MANY. count_for(level, on_board, radius, is_lead): the level's most
## (LookLevel.rings_per_particle(): 3 at Full, 1 at Light, none under
## reduced motion or in high contrast); none for a bead that is not the lead
## of its stack; at most 1 under ONE_BELOW px and none under NONE_BELOW px
## (the drawn radius); at most 2 with more than CROWD_TWO particles on the
## board and 1 with more than CROWD_ONE.
##
## SLOTS. There are always SLOTS (3) places a third of a turn apart; a count
## of n lights the first n. A slot is switched on or off only where its ring
## is dark: settle() changes a slot in the frame its phase wraps (wrapped()),
## so a count that falls or rises never cuts a ring or pops one in. born()
## is the one exception: a new bead starts with its count at once, because
## the birth ramp of alpha() holds it dark. (Two rings are therefore a third
## of a turn apart, not half: the places never move.)

const GameTypes := preload("res://src/systems/game_types.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")

## Places a ring can take in a turn (LookLevel.RINGS_FULL).
const SLOTS: int = 3
## Seconds of one turn: a ring every period / count.
const PERIOD: float = 3.0
const PERIOD_EXCITED: float = 1.7
const PERIOD_DENSE: float = 4.2
## A ring's size in bead radii where it starts, and how much it grows.
const SCALE_START: float = 1.18
const SPREAD: float = 1.35
const SPREAD_DENSE: float = 0.75
## The growth is never more than this share of the cell.
const CELL_REACH: float = 0.34
## The strongest a ring gets (alpha, additive) and the curve's shape.
const PEAK: float = 0.35
const RISE_POWER: float = 0.7
## Seconds over which a new bead's rings come in.
const BIRTH_SECONDS: float = 0.5
## How far behind a ring ends, in bead radii (moving; Excited).
const LAG: float = 1.3
const LAG_EXCITED: float = 2.6
## Ring colour: the particle colour lightened; Refined is pale.
const TINT_LIGHTEN: float = 0.32
const TINT_REFINED: Color = Color(0.88, 0.97, 1.0)
## Drawn radius (px) under which a bead has one ring at most, and none.
const ONE_BELOW: float = 9.0
const NONE_BELOW: float = 6.0
## Particles on the board above which a lead has two rings at most, and one.
const CROWD_TWO: int = 20
const CROWD_ONE: int = 36


## Seconds of one turn for a particle state.
static func period(state: int) -> float:
	match state:
		GameTypes.ParticleState.EXCITED:
			return PERIOD_EXCITED
		GameTypes.ParticleState.DENSE:
			return PERIOD_DENSE
	return PERIOD


## A fixed number in 0..1 for a particle id (a hash; never the clock).
static func seed_of(id: int) -> float:
	return fposmod(float(id) * 0.6180339887 + 0.137, 1.0)


## Where ring `slot` of particle `id` is in its turn, 0..1.
static func phase(turn: float, slot: int, id: int) -> float:
	return fposmod(turn + float(slot) / float(SLOTS) + seed_of(id), 1.0)


## True when ring `slot` started a new turn between `before` and `after`.
static func wrapped(before: float, after: float, slot: int, id: int) -> bool:
	var offset: float = float(slot) / float(SLOTS) + seed_of(id)
	return floorf(after + offset) > floorf(before + offset)


## The ring's size in bead radii at `p` (0..1) for a bead of `radius` px on
## a cell of `cell` px.
static func scale(p: float, state: int, radius: float, cell: float) -> float:
	var most: float = SPREAD_DENSE if state == GameTypes.ParticleState.DENSE else SPREAD
	if radius > 0.0:
		most = minf(most, CELL_REACH * cell / radius)
	return SCALE_START + clampf(p, 0.0, 1.0) * most


## The curve of a turn without its strength: 0 at both ends, 1 at most.
static func curve(p: float) -> float:
	var x: float = clampf(p, 0.0, 1.0)
	return maxf(0.0, sin(PI * pow(x, RISE_POWER)) * (1.0 - x * 0.5))


## The ring's alpha at `p` on a bead that appeared `age` seconds ago.
static func alpha(p: float, age: float) -> float:
	return PEAK * curve(p) * clampf(age / BIRTH_SECONDS, 0.0, 1.0)


## Where in a turn (0..1) the curve is strongest (found by sampling; it
## does not depend on the state).
static func peak_phase() -> float:
	var best: float = 0.0
	var top: float = -1.0
	for i: int in 1001:
		var p: float = float(i) / 1000.0
		var value: float = curve(p)
		if value > top:
			top = value
			best = p
	return best


## Seconds a ring takes from dark to its peak inside a turn.
static func rise_seconds(state: int) -> float:
	return peak_phase() * period(state)


## Pixels a ring at `p` has fallen behind the bead. `moving` 0..1: how much
## the bead is under way (an Excited bead's caller passes 1 always).
static func lag(p: float, state: int, radius: float, moving: float) -> float:
	var reach: float = LAG_EXCITED if state == GameTypes.ParticleState.EXCITED else LAG
	return clampf(p, 0.0, 1.0) * radius * reach * clampf(moving, 0.0, 1.0)


## The ring's colour (alpha 1) for a particle colour.
static func tint(color: Color, state: int) -> Color:
	if state == GameTypes.ParticleState.REFINED:
		return TINT_REFINED
	return color.lightened(TINT_LIGHTEN)


## How many rings a particle should have (see HOW MANY in the header).
##   on_board  particles on the board now (the spawner settles it once per
##             cascade step)
##   radius    the bead's drawn radius in px (with its stack scale)
##   is_lead   the lead of its stack, or alone
static func count_for(level: StringName, on_board: int, radius: float, is_lead: bool) -> int:
	if not is_lead or radius < NONE_BELOW:
		return 0
	var count: int = LookLevel.rings_per_particle(level)
	if radius < ONE_BELOW:
		count = mini(count, 1)
	if on_board > CROWD_ONE:
		count = mini(count, 1)
	elif on_board > CROWD_TWO:
		count = mini(count, 2)
	return count


## The slots of a new bead that should have `count` rings.
static func born(count: int) -> Array[bool]:
	var on: Array[bool] = []
	for slot: int in SLOTS:
		on.append(slot < count)
	return on


## The slots after a frame in which the turn went from `before` to `after`:
## a slot follows `count` (on when slot < count) only in the frame it wraps.
static func settle(on: Array[bool], count: int, before: float, after: float, id: int) -> Array[bool]:
	var result: Array[bool] = []
	for slot: int in SLOTS:
		var lit: bool = slot < on.size() and on[slot]
		if lit != (slot < count) and wrapped(before, after, slot, id):
			lit = slot < count
		result.append(lit)
	return result
