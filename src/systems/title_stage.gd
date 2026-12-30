extends RefCounted
## TitleStage: the model of the title's living stage (entry menu plan T1,
## owner's answers of 2026-11-27). Pure: no scene tree, no autoloads, no
## clock but step(delta), no chance but its own seeded RandomNumberGenerator.
## The same seed and visit give the same stage on every machine.
##
##     const TitleStage := preload("res://src/systems/title_stage.gd")
##     var stage: TitleStage = TitleStage.new(TitleStage.SEED, visit, lane)  # visit: nth title of this launch
##     stage.step(delta)            # the only clock
##     stage.cycle()                # TitleStage.Cycle: the two takes on screen (or next, in the gap)
##     stage.cycle_time()           # seconds into it; negative in the dark before it
##     stage.running()              # true while a cycle plays
##     stage.hold = true            # no new cycle starts; the one that plays finishes
##     TitleStage.still_cycle(lane) # the fixed cycle the still picture shows
##     TitleStage.lane_for_width(px) # LANE_WIDE or LANE_NARROW for a band
##     TitleStage.meeting_pairs(cycle)
##
## TRUTHFUL BY CONSTRUCTION. Four upright pills stand on one row, in ORDER
## (Tide, Kin, Prism, Echo from the left), on the pill columns of a lane
## (THE LANES at the constants: 11 x 3 narrow, 16 x 3 wide, row ROW) with
## an Observer on each end column and an Emitter EMITTER_INSET in from each
## end, as on the board. Every CYCLE holds TWO takes that play at the
## same time: one pulse from the left (direction RIGHT, Tide first) and one
## from the right (LEFT, Echo first). Each take is its own miniature level
## played by the real GameSession (level_dict(), play()), whose four operators
## face THAT take's direction of travel; the view draws the shared pills
## upright, with no facing arrow, so both takes are true at once. A pill
## lights whenever either take's operator acts there (the view lights it
## from the merged log, THE MERGED LOG below). An operator sends everything out along its own
## facing, so two opposite pulses can never be one session: that is why a
## cycle is two.
##
## THE ORDER. Tide removes every particle of density 1 or 2 and Prism only
## outputs density 1 or 2, so key order (Kin, Tide, Echo, Prism) has no valid
## start from the right (a test keeps that, so nobody "fixes" ORDER). The
## mock's order works both ways: DECK_RIGHT and DECK_LEFT are ALL the starts
## ([count, density]) that obey the deck rules for every particle type.
##
## THE DECK RULES (rules(); tests/unit/test_title_stage.gd checks every deck
## entry x four types on both lanes, which keep the same decks): all four operators act (an operate event with only
## &"pass" actions does not count), at least one particle is collected, none
## is lost, at most MAX_BEADS particles are alive in a step. A cycle adds:
## at most MAX_BEADS alive across BOTH takes at any moment (beads_alive()),
## and at least one meeting. A later change of the game's rules that breaks
## an entry fails the test: the title can never show what the game does not.
##
## TIME. Seconds into a cycle. A take's step k (0 = the spawns, which rest
## on their source for one step) plays over [start + k x STEP_SECONDS,
## start + (k + 1) x STEP_SECONDS]: a "move" runs linearly from its `from`
## to its `to` cell centre over that window, an operator's outputs appear on
## its cell at the end of the window in which their inputs land, and a
## collected particle ends there. Positions are in CELLS along the row (the
## centre of column c is c + 0.5). Take.x_at() / Take.type_at() read a
## particle's track; Cycle.start_of() gives each take's start.
##
## THE CROSSING. The two takes are timed so that their fronts (the particle
## furthest along each way) reach the lane's crossing (CROSS_X 5.5 narrow,
## WIDE_CROSS_X 8.0 wide: the lane's middle, between Kin and Prism) at the
## same moment, Cycle.cross_time: the two
## pulses pass each other between two pills. The pulse from the left has met
## only Tide and Kin there, so it carries only its own type; the pulse from
## the right has passed Echo and Prism and may carry two. Their source types
## always differ, so beads of different types pass.
##
## THE MEETING (meeting_pairs(), computed once per cycle into
## Cycle.meetings). Every pair of a bead of the left-start take (`a`, an id
## in Cycle.right) and a bead of the right-start take (`b`, an id in
## Cycle.left) whose types differ when their tracks cross: {t (seconds into
## the cycle), a, b, type_a, type_b, x (cells)}, earliest first (then by
## ids), each bead at most once, at most MEETINGS_MAX (the particle layer's
## cap at Full). Ids are per take (both takes number their particles from
## 1). It is a look only: no number, type, score or sound changes, and the
## view draws it with the particle layer's meeting look (thread, ring lean,
## faint tint). This script never names that drawing's code.
##
## THE SEQUENCE. rng.seed = SEED + visit x VISIT_STRIDE (plain integers, not
## hash() of an Array). Per cycle the rng picks the left-start take's type
## (one of four), the right-start take's type (one of the three others) and
## one start of each deck; a pairing that breaks a cycle rule is drawn again,
## up to PAIR_TRIES times, then still_cycle() plays (never seen with SEED;
## the test checks). The visit number is not kept here: the title screen
## counts its visits.
##
## THE CLOCK. A stage starts LEAD_SECONDS before its first cycle (the title
## arrives first). After a cycle ends, GAP_SECONDS of dark (every light has
## fallen: StageLight.FALL_SECONDS + 2 x UiStyle.LIGHT_EASE_MIN) come before
## the next; cycle() already gives the next cycle during the gap, and
## cycle_time() counts up to 0 from minus the gap. While `hold` is true no
## new cycle starts: at the end of the one that plays the clock waits on its
## last moment; when hold is released, the gap begins. Held in the dark (the
## lead or a gap) the clock waits where it is, and the rest of the dark
## follows the release. step(a); step(b)
## equals step(a + b) while hold does not change.
##
## THE MERGED LOG (merged(), merged_meetings(); entry menu plan T4b). The
## view replays both takes as ONE event log on one particle layer, so one
## replay, one light plan and one effect plan serve both: merged step i
## holds the events of the right take's step i - step_of(right_start) and
## of the left take's step i - step_of(left_start) (every start is a whole
## number of steps; the test checks it), right take first. The left take's
## particle ids are moved up by LEFT_ID_OFFSET (in "spawn", "move",
## "collect" and "lost", in an "operate"'s inputs, removed, outputs and
## actions), so no id is shared. Nothing else of an event changes: each
## operate keeps its own take's facing. merged_meetings() gives the
## meetings as {step, a, b} in merged ids: `step` is the merged step in
## whose window the two beads pass (the view hands the pair to the particle
## layer when that step starts).
##
## It never touches anything outside itself: no GameEvents signal, no save,
## no play data, no sound, no vibration (a source scan in the test).

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const Self := preload("res://src/systems/title_stage.gd")

const SEED: int = 20261126
const VISIT_STRIDE: int = 7919

## THE LANES. The narrow lane (the phone mock's and every band narrower
## than WIDE_MIN_CELL x WIDE_COLUMNS): 11 columns, an Observer on columns 0
## and 10, an Emitter on 1 and 9, the pills on PILL_COLUMNS. The wide lane
## (the desktop mock's): 16 columns, Observers on 0 and 15, Emitters on 1
## and 14, the pills three apart on WIDE_PILL_COLUMNS. 3 rows, the stream on
## row 1, in both.
const LANE_NARROW: StringName = &"narrow"
const LANE_WIDE: StringName = &"wide"
const COLUMNS: int = 11
const WIDE_COLUMNS: int = 16
const ROWS: int = 3
const ROW: int = 1
## Where the pills stand, from the left, and which operator stands there.
const PILL_COLUMNS: Array[int] = [2, 4, 6, 8]
const WIDE_PILL_COLUMNS: Array[int] = [3, 6, 9, 12]
## The Emitter's column counted from its own end (the Observer stands on
## the end column, behind it).
const EMITTER_INSET: int = 1
## The smallest band cell that takes the wide lane (TitleLayout).
const WIDE_MIN_CELL: int = 44
const ORDER: Array[int] = [
	GameTypes.OpType.SUBTRACTOR, GameTypes.OpType.ADDER, GameTypes.OpType.DIVIDER, GameTypes.OpType.MULTIPLIER,
]
## Key order (the legend's): it has no valid start from the right.
const KEY_ORDER: Array[int] = [
	GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR, GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER,
]

## Directions of travel: from the left (Tide first) and from the right.
const RIGHT: int = 1
const LEFT: int = -1

## Every start [count, density] that obeys the deck rules for all four types.
const DECK_RIGHT: Array = [
	[2, 3], [2, 4], [2, 5], [2, 6], [2, 7], [2, 8], [2, 9],
	[3, 3], [3, 4], [3, 5], [3, 6], [3, 7], [3, 8], [3, 9],
]
const DECK_LEFT: Array = [
	[1, 3], [1, 4], [1, 5], [1, 6], [1, 7], [1, 8], [1, 9],
	[2, 1], [2, 2], [2, 3], [2, 4], [2, 5], [2, 6], [2, 7], [2, 8], [2, 9],
	[3, 1], [3, 2], [3, 3], [3, 4], [3, 5], [3, 6], [3, 7],
]

## The still picture's cycle: [type, count, density] of each take.
const STILL_RIGHT: Array[int] = [GameTypes.ParticleType.RED, 2, 6]
const STILL_LEFT: Array[int] = [GameTypes.ParticleType.BLUE, 1, 6]

## Seconds per step of a take (the board 0.35, the tutorial 0.55).
const STEP_SECONDS: float = 0.9
## Dark between two cycles: StageLight.FALL_SECONDS + 2 x UiStyle.LIGHT_EASE_MIN.
const GAP_SECONDS: float = 1.8
## Dark before the first cycle.
const LEAD_SECONDS: float = 1.0
## Particles alive at once, both takes together.
const MAX_BEADS: int = 12
## Cells: where the two fronts pass each other: the narrow lane's middle
## of column 5 (between the pills on columns 4 and 6), the wide lane's edge
## between columns 7 and 8 (between the pills on 6 and 9). Both are the
## middle of their lane.
const CROSS_X: float = 5.5
const WIDE_CROSS_X: float = 8.0
## Meeting pairs per cycle (the particle layer's cap at Full).
const MEETINGS_MAX: int = 6
## How far into the step after still_step() the still picture is: where the
## lane's two fronts pass (CROSS_X, WIDE_CROSS_X; still_part_of()). The
## narrow lane's fronts pass in the middle of column 5, at the step's end;
## the wide lane's on the edge between two columns, half way. Half way on
## the narrow lane the view laid a line of beads over the next pill.
const STILL_PART: float = 1.0
const WIDE_STILL_PART: float = 0.5
## Draws of a pairing before still_cycle() plays instead.
const PAIR_TRIES: int = 32
## Added to the left take's particle ids in the merged log.
const LEFT_ID_OFFSET: int = 1000

const OP_KEYS: Dictionary = {
	GameTypes.OpType.ADDER: "adder", GameTypes.OpType.SUBTRACTOR: "subtractor",
	GameTypes.OpType.MULTIPLIER: "multiplier", GameTypes.OpType.DIVIDER: "divider",
}
const TYPE_KEYS: Array[String] = ["red", "blue", "green", "yellow"]


## One pulse through the four pills, played by the real GameSession.
class Take:
	extends RefCounted
	## RIGHT (from the left) or LEFT (from the right).
	var direction: int = 1
	## Particle type of the source (GameTypes.ParticleType).
	var type: int = 0
	## Particles emitted and their density.
	var count: int = 1
	var density: int = 1
	## The pills from the left (OpTypes).
	var order: Array[int] = []
	## LANE_NARROW or LANE_WIDE.
	var lane: StringName = &"narrow"
	## The resolved turn; null when the level could not be built.
	var result: TurnResult = null
	var grid_size: Vector2i = Vector2i(11, 3)
	## Why the miniature level could not be played (developer text).
	var errors: PackedStringArray = PackedStringArray()
	## Particle id -> keys Array[Vector3] (x: seconds from the take's start,
	## y: x position in cells, z: type). Duplicate times mark a type change.
	var tracks: Dictionary[int, Array] = {}
	## Particles alive after each step.
	var alive_after: PackedInt32Array = PackedInt32Array()
	## Columns whose operator really acted (not only passed).
	var acted_columns: Array[int] = []
	var collected: int = 0
	var lost: int = 0
	## Distinct particle types that ever existed.
	var types_seen: Array[int] = []

	## The facing of this take's operators.
	func facing() -> Vector2i:
		return GameTypes.DIR_RIGHT if direction == 1 else GameTypes.DIR_LEFT

	## Seconds the take lasts (every step one window).
	func duration() -> float:
		if result == null:
			return 0.0
		return float(result.steps.size()) * Self.STEP_SECONDS

	## Particles on screen during step `k`: the most of the counts before and
	## after it (a removed input and a new output may both show in the window).
	func alive_in_step(k: int) -> int:
		if k < 0 or k >= alive_after.size():
			return 0
		if k == 0:
			return alive_after[0]
		return maxi(alive_after[k - 1], alive_after[k])

	## Where particle `id` is `t` seconds after the take's start, in cells;
	## NAN when it does not exist then.
	func x_at(id: int, t: float) -> float:
		var keys: Array = tracks.get(id, [])
		if keys.is_empty():
			return NAN
		var first: Vector3 = keys[0]
		var last: Vector3 = keys[keys.size() - 1]
		if t < first.x or t > last.x:
			return NAN
		for i: int in range(keys.size() - 1, 0, -1):
			var a: Vector3 = keys[i - 1]
			var b: Vector3 = keys[i]
			if t >= a.x and t <= b.x:
				if b.x - a.x <= 0.0:
					return b.y
				return lerpf(a.y, b.y, (t - a.x) / (b.x - a.x))
		return first.y

	## The type of particle `id` at `t` seconds after the take's start; -1
	## when it does not exist then.
	func type_at(id: int, t: float) -> int:
		var keys: Array = tracks.get(id, [])
		var found: int = -1
		for key: Vector3 in keys:
			if key.x <= t:
				found = int(key.z)
		if keys.is_empty() or t > (keys[keys.size() - 1] as Vector3).x:
			return -1
		return found

	## First time (seconds after the start) the take's front reaches `x`
	## cells along its direction; INF when it never does.
	func front_time(x: float) -> float:
		var best: float = INF
		for id: int in tracks:
			var keys: Array = tracks[id]
			for i: int in range(1, keys.size()):
				var a: Vector3 = keys[i - 1]
				var b: Vector3 = keys[i]
				var da: float = (a.y - x) * direction
				var db: float = (b.y - x) * direction
				if da >= 0.0:
					best = minf(best, a.x)
					break
				if db >= 0.0:
					best = minf(best, lerpf(a.x, b.x, -da / (db - da)) if db != da else b.x)
					break
		return best


## Two takes, one each way, timed to pass each other at CROSS_X.
class Cycle:
	extends RefCounted
	## The pulse from the left (RIGHT) and the one from the right (LEFT).
	var right: Take = null
	var left: Take = null
	## Seconds into the cycle at which each take starts (one of them is 0).
	var right_start: float = 0.0
	var left_start: float = 0.0
	## When the two fronts are both at CROSS_X.
	var cross_time: float = 0.0
	## Seconds the cycle lasts (the later take's end).
	var duration: float = 0.0
	## meeting_pairs() of this cycle.
	var meetings: Array[Dictionary] = []
	## The most particles alive at once, both takes together.
	var peak_beads: int = 0
	## Why the pairing breaks a cycle rule (developer text); empty when fine.
	var problems: PackedStringArray = PackedStringArray()
	## True when still_cycle() stands in for a pairing that never worked.
	var fallback: bool = false

	func is_ok() -> bool:
		return problems.is_empty()

	func takes() -> Array[Take]:
		return [right, left]

	func start_of(take: Take) -> float:
		return right_start if take == right else left_start

	## Particles alive `t` seconds into the cycle, both takes together.
	func beads_alive(t: float) -> int:
		var total: int = 0
		for take: Take in takes():
			var local: float = t - start_of(take)
			if local < 0.0 or local >= take.duration():
				continue
			total += take.alive_in_step(int(floor(local / Self.STEP_SECONDS)))
		return total


static var _plays: Dictionary = {}
static var _still: Dictionary[StringName, Cycle] = {}

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var visit: int = 0
## The lane this stage plays on (LANE_NARROW or LANE_WIDE).
var lane: StringName = LANE_NARROW
## No new cycle starts while true; the one that plays finishes.
var hold: bool = false
var _index: int = 0
var _cycle: Cycle = null
var _time: float = -LEAD_SECONDS


func _init(p_seed: int = SEED, p_visit: int = 0, p_lane: StringName = LANE_NARROW) -> void:
	visit = p_visit
	lane = p_lane if p_lane == LANE_WIDE else LANE_NARROW
	rng.seed = p_seed + p_visit * VISIT_STRIDE
	_cycle = _draw_cycle()


## Advances the stage by `delta` seconds (the only clock).
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	# Held in the dark (the lead or a gap): the clock waits where it is, so
	# no cycle starts under a card.
	if hold and _time < 0.0:
		return
	_time += delta
	while _time >= _cycle.duration:
		if hold:
			_time = _cycle.duration
			return
		_time -= _cycle.duration + GAP_SECONDS
		_index += 1
		_cycle = _draw_cycle()


## The cycle that plays, or the next one while the dark before it lasts.
func cycle() -> Cycle:
	return _cycle


## Index of cycle() from 0.
func cycle_index() -> int:
	return _index


## Seconds into cycle(); negative in the dark before it.
func cycle_time() -> float:
	return _time


## True while a cycle plays (not in the dark, not waiting on hold).
func running() -> bool:
	return _time >= 0.0 and _time < _cycle.duration


func _draw_cycle() -> Cycle:
	for attempt: int in PAIR_TRIES:
		var type_right: int = rng.randi_range(0, 3)
		var type_left: int = (type_right + 1 + rng.randi_range(0, 2)) % 4
		var start_right: Array = DECK_RIGHT[rng.randi_range(0, DECK_RIGHT.size() - 1)]
		var start_left: Array = DECK_LEFT[rng.randi_range(0, DECK_LEFT.size() - 1)]
		var made: Cycle = pair(
			play(RIGHT, type_right, int(start_right[0]), int(start_right[1]), ORDER, lane),
			play(LEFT, type_left, int(start_left[0]), int(start_left[1]), ORDER, lane))
		if made.is_ok():
			return made
	var still: Cycle = pair(still_cycle(lane).right, still_cycle(lane).left)
	still.fallback = true
	return still


## The fixed cycle the still picture shows (STILL_RIGHT, STILL_LEFT) on
## `p_lane`.
static func still_cycle(p_lane: StringName = LANE_NARROW) -> Cycle:
	var key: StringName = lane_of(p_lane)
	if not _still.has(key):
		_still[key] = pair(
			play(RIGHT, STILL_RIGHT[0], STILL_RIGHT[1], STILL_RIGHT[2], ORDER, key),
			play(LEFT, STILL_LEFT[0], STILL_LEFT[1], STILL_LEFT[2], ORDER, key))
	return _still[key]


## LANE_WIDE, or LANE_NARROW for anything else.
static func lane_of(p_lane: StringName) -> StringName:
	return LANE_WIDE if p_lane == LANE_WIDE else LANE_NARROW


## The lane's width in columns.
static func columns_of(p_lane: StringName) -> int:
	return WIDE_COLUMNS if p_lane == LANE_WIDE else COLUMNS


## The lane's pill columns, from the left (ORDER stands on them).
static func pill_columns_of(p_lane: StringName) -> Array[int]:
	return WIDE_PILL_COLUMNS if p_lane == LANE_WIDE else PILL_COLUMNS


## Where the lane's two fronts pass (CROSS_X, WIDE_CROSS_X).
static func cross_x_of(p_lane: StringName) -> float:
	return WIDE_CROSS_X if p_lane == LANE_WIDE else CROSS_X


## How far into the step after still_step() the lane's still picture is
## (STILL_PART, WIDE_STILL_PART): where its two fronts pass, cross_x_of().
static func still_part_of(p_lane: StringName) -> float:
	return WIDE_STILL_PART if p_lane == LANE_WIDE else STILL_PART


## The column of the Emitter of the take travelling `direction`.
static func emitter_column(p_lane: StringName, direction: int) -> int:
	return EMITTER_INSET if direction == RIGHT else columns_of(p_lane) - 1 - EMITTER_INSET


## The column of the Observer that the take travelling `direction` feeds
## (the far end column).
static func observer_column(p_lane: StringName, direction: int) -> int:
	return columns_of(p_lane) - 1 if direction == RIGHT else 0


## The lane a band `width` px wide takes: wide when the wide lane's
## columns fit at WIDE_MIN_CELL px or more.
static func lane_for_width(width: float) -> StringName:
	return LANE_WIDE if floori(width / float(WIDE_COLUMNS)) >= WIDE_MIN_CELL else LANE_NARROW


## The miniature level of one take: a source EMITTER_INSET from the start
## end of row ROW, an Observer that accepts every type on the other end
## column, one of each operator in stock (placed by play(), facing
## `direction`). The other take's Emitter and Observer are not in it: each
## take plays on its own level, and the row shows both.
static func level_dict(direction: int, type: int, count: int, density: int, p_lane: StringName = LANE_NARROW) -> Dictionary:
	var start_x: int = emitter_column(p_lane, direction)
	var end_x: int = observer_column(p_lane, direction)
	return {
		"id": "title_stage", "number": 1, "name": "Title stage", "world": 1,
		"grid_size": [columns_of(p_lane), ROWS],
		"operators_available": {"adder": 1, "subtractor": 1, "multiplier": 1, "divider": 1},
		"sources": [{
			"position": [start_x, ROW], "type": TYPE_KEYS[type],
			"direction": "right" if direction == RIGHT else "left",
			"density": density, "wave": [count],
		}],
		"collection_zones": [{"position": [end_x, ROW], "required": 1}],
		"entropy": null,
		"stars": {"1_star": 0, "2_star": 0, "3_star": 0},
	}


## One take played by the real GameSession on `p_lane`, its operators in
## `order` from the left on the lane's pill columns, all facing `direction`.
## Takes in ORDER are cached (they never change).
static func play(direction: int, type: int, count: int, density: int, order: Array[int] = ORDER,
		p_lane: StringName = LANE_NARROW) -> Take:
	var lane_key: StringName = lane_of(p_lane)
	var key: String = "%s:%d:%d:%d:%d" % [lane_key, direction, type, count, density]
	var cached: bool = order == ORDER
	if cached and _plays.has(key):
		return _plays[key]
	var take: Take = Take.new()
	take.direction = direction
	take.type = type
	take.count = count
	take.density = density
	take.order = order.duplicate()
	take.lane = lane_key
	take.grid_size = Vector2i(columns_of(lane_key), ROWS)
	var pills: Array[int] = pill_columns_of(lane_key)
	var level: LevelData = LevelData.from_dict(level_dict(direction, type, count, density, lane_key))
	if not level.is_valid():
		take.errors.append("invalid level: %s" % str(level.errors))
	else:
		var session: GameSession = GameSession.create(level)
		for i: int in order.size():
			if not session.place_operator(order[i], Vector2i(pills[i], ROW), take.facing()):
				take.errors.append("placement refused: %s on column %d" % [OP_KEYS[order[i]], pills[i]])
		if take.errors.is_empty():
			take.result = session.resolve_pulse()
			_trace(take)
	if cached:
		_plays[key] = take
	return take


static func _trace(take: Take) -> void:
	var live: Dictionary[int, bool] = {}
	var seen: Dictionary[int, bool] = {}
	for k: int in take.result.steps.size():
		var start: float = float(k) * STEP_SECONDS
		var end: float = start + STEP_SECONDS
		for event: Dictionary in take.result.steps[k]:
			var kind: StringName = event["t"]
			if kind == &"spawn":
				var id: int = int(event["id"])
				var x: float = float((event["pos"] as Vector2i).x) + 0.5
				var type: int = int(event["type"])
				take.tracks[id] = [Vector3(start, x, type), Vector3(end, x, type)]
				live[id] = true
				seen[type] = true
			elif kind == &"move":
				var id: int = int(event["id"])
				var keys: Array = take.tracks[id]
				var last: Vector3 = keys[keys.size() - 1]
				if last.x < start:
					keys.append(Vector3(start, last.y, last.z))
				keys.append(Vector3(end, float((event["to"] as Vector2i).x) + 0.5, last.z))
			elif kind == &"collect" or kind == &"lost":
				live.erase(int(event["id"]))
				if kind == &"collect":
					take.collected += 1
				else:
					take.lost += 1
			elif kind == &"operate":
				var real: bool = false
				for action: Dictionary in event["actions"]:
					if action["kind"] != GameTypes.KIND_PASS:
						real = true
				var column: int = (event["pos"] as Vector2i).x
				if real and not take.acted_columns.has(column):
					take.acted_columns.append(column)
				for id: int in event["removed"]:
					live.erase(id)
				var at: float = float(column) + 0.5
				for output: Dictionary in event["outputs"]:
					var id: int = int(output["id"])
					var type: int = int(output["type"])
					seen[type] = true
					live[id] = true
					if take.tracks.has(id):
						var keys: Array = take.tracks[id]
						var last: Vector3 = keys[keys.size() - 1]
						if int(last.z) != type:
							keys.append(Vector3(last.x, last.y, type))
					else:
						take.tracks[id] = [Vector3(end, at, type)]
		take.alive_after.append(live.size())
	take.acted_columns.sort()
	for type: int in seen:
		take.types_seen.append(type)
	take.types_seen.sort()


## Why a take breaks the deck rules (developer text); empty when it obeys
## them all.
static func rules(take: Take) -> PackedStringArray:
	var out: PackedStringArray = take.errors.duplicate()
	if take.result == null:
		if out.is_empty():
			out.append("not played")
		return out
	if take.acted_columns.size() != pill_columns_of(take.lane).size():
		out.append("only %d of 4 operators act" % take.acted_columns.size())
	if take.collected < 1:
		out.append("nothing is collected")
	if take.lost > 0:
		out.append("%d lost" % take.lost)
	var peak: int = 0
	for alive: int in take.alive_after:
		peak = maxi(peak, alive)
	if peak > MAX_BEADS:
		out.append("%d alive at once" % peak)
	return out


## Times the two takes so that their fronts pass at CROSS_X and checks the
## cycle rules (Cycle.problems).
static func pair(right: Take, left: Take) -> Cycle:
	var made: Cycle = Cycle.new()
	made.right = right
	made.left = left
	for take: Take in [right, left]:
		for problem: String in rules(take):
			made.problems.append("%s take: %s" % ["right" if take == right else "left", problem])
	if right.direction != RIGHT or left.direction != LEFT:
		made.problems.append("a cycle is one take each way")
	if right.lane != left.lane:
		made.problems.append("both takes play on one lane")
	if not made.problems.is_empty():
		return made
	var cross: float = cross_x_of(right.lane)
	var t_right: float = right.front_time(cross)
	var t_left: float = left.front_time(cross)
	if is_inf(t_right) or is_inf(t_left):
		made.problems.append("a front never reaches the crossing")
		return made
	var shift: float = t_right - t_left
	made.right_start = maxf(0.0, -shift)
	made.left_start = maxf(0.0, shift)
	made.cross_time = made.right_start + t_right
	made.duration = maxf(made.right_start + right.duration(), made.left_start + left.duration())
	var marks: Array[float] = []
	for take: Take in [right, left]:
		for k: int in take.result.steps.size() + 1:
			marks.append(made.start_of(take) + float(k) * STEP_SECONDS)
	marks.sort()
	for i: int in range(1, marks.size()):
		if marks[i] > marks[i - 1]:
			made.peak_beads = maxi(made.peak_beads, made.beads_alive((marks[i - 1] + marks[i]) * 0.5))
	if made.peak_beads > MAX_BEADS:
		made.problems.append("%d beads alive at once" % made.peak_beads)
	made.meetings = meeting_pairs(made)
	if made.meetings.is_empty():
		made.problems.append("no beads of different types pass")
	return made


## The meetings of a cycle (see the header): beads of the two takes whose
## types differ where their tracks cross.
static func meeting_pairs(made: Cycle) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if made.right == null or made.left == null or made.right.result == null or made.left.result == null:
		return found
	var ids_right: Array[int] = []
	ids_right.assign(made.right.tracks.keys())
	ids_right.sort()
	var ids_left: Array[int] = []
	ids_left.assign(made.left.tracks.keys())
	ids_left.sort()
	for a: int in ids_right:
		for b: int in ids_left:
			var cross: Dictionary = _crossing(made, a, b)
			if cross.is_empty():
				continue
			var t: float = cross["t"]
			var type_a: int = made.right.type_at(a, t - made.right_start)
			var type_b: int = made.left.type_at(b, t - made.left_start)
			if type_a < 0 or type_b < 0 or type_a == type_b:
				continue
			found.append({"t": t, "a": a, "b": b, "type_a": type_a, "type_b": type_b, "x": cross["x"]})
	found.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		if not is_equal_approx(float(p["t"]), float(q["t"])):
			return float(p["t"]) < float(q["t"])
		if int(p["a"]) != int(q["a"]):
			return int(p["a"]) < int(q["a"])
		return int(p["b"]) < int(q["b"]))
	var used_a: Dictionary[int, bool] = {}
	var used_b: Dictionary[int, bool] = {}
	var out: Array[Dictionary] = []
	for entry: Dictionary in found:
		if out.size() >= MEETINGS_MAX:
			break
		if used_a.has(int(entry["a"])) or used_b.has(int(entry["b"])):
			continue
		used_a[int(entry["a"])] = true
		used_b[int(entry["b"])] = true
		out.append(entry)
	return out


# Where bead `a` of the right take passes bead `b` of the left take:
# {t, x}, or {} when they never pass (one already stands beyond the other
# when both first exist, or they never exist at once).
static func _crossing(made: Cycle, a: int, b: int) -> Dictionary:
	var keys_a: Array = made.right.tracks[a]
	var keys_b: Array = made.left.tracks[b]
	var from: float = maxf(made.right_start + (keys_a[0] as Vector3).x, made.left_start + (keys_b[0] as Vector3).x)
	var to: float = minf(made.right_start + (keys_a[keys_a.size() - 1] as Vector3).x, made.left_start + (keys_b[keys_b.size() - 1] as Vector3).x)
	if to < from:
		return {}
	var marks: Array[float] = [from, to]
	for key: Vector3 in keys_a:
		var t: float = made.right_start + key.x
		if t > from and t < to:
			marks.append(t)
	for key: Vector3 in keys_b:
		var t: float = made.left_start + key.x
		if t > from and t < to:
			marks.append(t)
	marks.sort()
	var before: float = _gap(made, a, b, marks[0])
	if before >= 0.0:
		return {}
	for i: int in range(1, marks.size()):
		var now: float = _gap(made, a, b, marks[i])
		if now >= 0.0:
			var share: float = -before / (now - before)
			var t: float = lerpf(marks[i - 1], marks[i], share)
			return {"t": t, "x": made.right.x_at(a, t - made.right_start)}
		before = now
	return {}


# How far bead `a` (going right) stands beyond bead `b` (going left) at `t`.
static func _gap(made: Cycle, a: int, b: int, t: float) -> float:
	return made.right.x_at(a, t - made.right_start) - made.left.x_at(b, t - made.left_start)


## The whole number of steps `seconds` is (see THE MERGED LOG).
static func step_of(seconds: float) -> int:
	return roundi(seconds / STEP_SECONDS)


## True when both takes of `made` start on a whole step.
static func starts_on_steps(made: Cycle) -> bool:
	for start: float in [made.right_start, made.left_start]:
		if absf(start / STEP_SECONDS - float(step_of(start))) > 0.0001:
			return false
	return true


## Both takes of `made` as one event log (THE MERGED LOG in the header).
## An empty TurnResult when a take was not played.
static func merged(made: Cycle) -> TurnResult:
	var out: TurnResult = TurnResult.new()
	if made == null or made.right == null or made.left == null or made.right.result == null or made.left.result == null:
		return out
	var count: int = 0
	for take: Take in made.takes():
		count = maxi(count, step_of(made.start_of(take)) + take.result.steps.size())
	var steps: Array = []
	for i: int in count:
		steps.append([])
	for take: Take in made.takes():
		var shift: int = step_of(made.start_of(take))
		var offset: int = 0 if take == made.right else LEFT_ID_OFFSET
		for k: int in take.result.steps.size():
			var into: Array = steps[k + shift]
			for event: Dictionary in take.result.steps[k]:
				into.append(_moved_ids(event, offset))
		out.emitted_count += take.result.emitted_count
		out.collected_count += take.result.collected_count
		out.lost_count += take.result.lost_count
	out.steps = steps
	out.step_count = maxi(0, count - 1)
	return out


## The meetings of `made` in merged ids: [{step, a, b}], in the order of
## Cycle.meetings.
static func merged_meetings(made: Cycle) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if made == null:
		return out
	var last: int = maxi(0, merged(made).steps.size() - 1)
	for meeting: Dictionary in made.meetings:
		var t: float = meeting["t"]
		var step: int = clampi(ceili(t / STEP_SECONDS - 0.0001) - 1, 0, last)
		out.append({"step": step, "a": int(meeting["a"]), "b": int(meeting["b"]) + LEFT_ID_OFFSET})
	return out


## The beads on the stage at the end of step `last` of a merged log:
## [{id, pos: Vector2i, at: Vector2 (cell units, the centre of pos moved
## `part` of the way along its move in step last + 1), type, density,
## state, dir: Vector2i}], in the order they appeared. Spawns and operate
## outputs add, moves move, collects, losses and an operate's removed take
## away.
static func beads_after(log: TurnResult, last: int, part: float = 0.0) -> Array[Dictionary]:
	var live: Dictionary[int, Dictionary] = {}
	if log == null:
		return []
	for k: int in mini(last + 1, log.steps.size()):
		for event: Dictionary in log.steps[k]:
			var kind: StringName = event["t"]
			match kind:
				&"spawn":
					live[int(event["id"])] = {"id": int(event["id"]), "pos": event["pos"] as Vector2i,
						"type": int(event["type"]), "density": int(event["density"]),
						"state": int(event["state"]), "dir": event["dir"] as Vector2i}
				&"move":
					var id: int = event["id"]
					if live.has(id):
						live[id]["pos"] = event["to"] as Vector2i
				&"collect", &"lost":
					live.erase(int(event["id"]))
				&"operate":
					for removed: Variant in event["removed"]:
						live.erase(int(removed))
					for output: Dictionary in event["outputs"]:
						live[int(output["id"])] = {"id": int(output["id"]), "pos": output["pos"] as Vector2i,
							"type": int(output["type"]), "density": int(output["density"]),
							"state": int(output["state"]), "dir": output["dir"] as Vector2i}
	var next: Dictionary[int, Vector2i] = {}
	if last + 1 < log.steps.size():
		for event: Dictionary in log.steps[last + 1]:
			if StringName(event["t"]) == &"move":
				next[int(event["id"])] = event["to"] as Vector2i
	var out: Array[Dictionary] = []
	for id: int in live:
		var bead: Dictionary = live[id]
		var from: Vector2 = Vector2(bead["pos"] as Vector2i) + Vector2(0.5, 0.5)
		var to: Vector2 = Vector2(next[id]) + Vector2(0.5, 0.5) if next.has(id) else from
		bead["at"] = from.lerp(to, clampf(part, 0.0, 1.0))
		out.append(bead)
	return out


## The step the still picture shows: the one before the first meeting of
## `made`, or the middle of its log. The picture is still_part_of(lane) of
## the way into the next step (beads_after(log, still_step(made),
## still_part_of(lane))): the two pulses where they pass between two pills,
## a whole cell or more from each, so none in a pill's glass.
static func still_step(made: Cycle) -> int:
	var meetings: Array[Dictionary] = merged_meetings(made)
	if not meetings.is_empty():
		return maxi(0, int(meetings[0]["step"]) - 1)
	return maxi(0, merged(made).steps.size() / 2)


# A copy of `event` with every particle id moved up by `offset`.
static func _moved_ids(event: Dictionary, offset: int) -> Dictionary:
	var copy: Dictionary = event.duplicate(true)
	if offset == 0:
		return copy
	var kind: StringName = copy["t"]
	match kind:
		&"spawn", &"move", &"collect", &"lost":
			copy["id"] = int(copy["id"]) + offset
		&"operate":
			_move_list(copy["inputs"], offset)
			_move_list(copy["removed"], offset)
			for output: Dictionary in copy["outputs"]:
				output["id"] = int(output["id"]) + offset
			for action: Dictionary in copy["actions"]:
				_move_list(action["inputs"], offset)
				_move_list(action["outputs"], offset)
	return copy


static func _move_list(ids: Array, offset: int) -> void:
	for i: int in ids.size():
		ids[i] = int(ids[i]) + offset
