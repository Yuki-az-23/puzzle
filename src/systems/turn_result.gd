extends RefCounted
## Everything that happened in one turn: the event log the UI replays, plus
## the turn's totals.
##
##     const TurnResult := preload("res://src/systems/turn_result.gd")
##
## Produced by GameSession.resolve_pulse() (committed) and
## GameSession.preview_pulse() (not committed, is_preview = true). The whole
## turn is simulated instantly; the UI then replays `steps` at its own pace.
##
## ============================================================================
## EVENT LOG SCHEMA
## ============================================================================
## `steps` is an Array of steps; each step is an Array of event Dictionaries in
## the order they happened. steps[0] holds the spawns; steps[n] is cascade step
## n (1-based, at most GameTypes.MAX_CASCADE_STEPS = 200). Every event has the
## key "t" (StringName). Positions and directions are Vector2i; particle and
## operator types and states are GameTypes enum ints.
##
## Order inside a cascade step:
##   1. one "move" per live particle, in particle id order;
##   2. the "collect" / "lost" events those moves caused, in particle id order;
##   3. per operator that received particles, in row-major order: one
##      "operate", followed by a "combo" if that operation triggered one;
##   4. "lost" (reason &"timeout") for everything still alive, only on the step
##      where the 200-step cap or the particle cap ends the cascade;
##   5. one "entropy" event - only on levels with entropy enabled.
## steps[0] is: all "spawn" events, then one "entropy" (if enabled).
##
## &"spawn"   {t, id: int, type: int, density: int, state: int, pos: Vector2i,
##             dir: Vector2i, source_index: int (-1 for debug spawns)}
##            A particle appears on its source cell.
##
## &"move"    {t, id: int, from: Vector2i, to: Vector2i, path: Array[Vector2i]}
##            `path` lists every cell entered this step (1 cell normally, up to
##            2 for Excited particles); `to` is the last of them. When the
##            particle leaves the grid, `to` is the first cell OUTSIDE the grid
##            (so the UI can slide it off the board).
##
## &"operate" {t, pos: Vector2i, op: int (OpType), dir: Vector2i (operator
##             facing), kind: StringName, inputs: Array[int] (particle ids, in
##             id order), removed: Array[int] (input ids that no longer exist),
##             outputs: Array[Dictionary] (ParticleData.snapshot() of every
##             particle leaving the operator: {id, type, density, state, pos,
##             dir, chain, speed, source_index}),
##             actions: Array[Dictionary] (per-particle detail:
##             {kind, inputs: Array[int], outputs: Array[int]})}
##            `kind` is the dominant action: &"pass", &"merge", &"shatter",
##            &"refine", &"collapse", &"duplicate" or &"fragment".
##            Ids in `inputs` that are neither in `removed` nor re-listed in
##            `outputs` do not occur: every input is either removed or appears
##            in `outputs` with the same id (possibly with new density / state /
##            dir). Output ids not in `inputs` are new particles.
##
## &"collect" {t, id: int, pos: Vector2i, zone_index: int, points: int,
##             density: int, refined: bool, type: int}
##            `points` is the base score (density x 10, x3 if refined) before
##            the turn multiplier.
##
## &"lost"    {t, id: int, pos: Vector2i, reason: StringName}
##            reason: &"exit" (left the grid; pos is the outside cell),
##            &"wall", &"rejected" (collector does not accept its type),
##            &"timeout" (step cap or particle cap).
##
## &"combo"   {t, name: String (display name, e.g. "Perfect Loop"),
##             id: StringName (e.g. &"perfect_loop"), multiplier: int,
##             bonus: int, pos: Vector2i (the operator that completed it)}
##
## &"entropy" {t, chaos: float}
##            Chaos at the end of the step (0-100).
## ============================================================================

const GameTypes := preload("res://src/systems/game_types.gd")

## Index of the turn this result belongs to (0-based).
var turn: int = 0
## True for preview_pulse() results: nothing was committed to the session.
var is_preview: bool = false
## The event log. See the schema above.
var steps: Array = []
## Number of cascade steps that ran (steps.size() - 1).
var step_count: int = 0
## Particles emitted this turn.
var emitted_count: int = 0
## Particles collected this turn.
var collected_count: int = 0
## Particles lost this turn (exit, wall, rejected, timeout). Shattered
## particles are not "lost".
var lost_count: int = 0
## Sum of the base points of collected particles, before the multiplier.
var collected_points: int = 0
## Highest combo multiplier triggered this turn (1 when there was no combo).
var multiplier: int = 1
## Display names of the combos triggered this turn, in order (repeats included).
var combos: Array[String] = []
## Ids of the same combos (GameTypes.COMBO_*), same order as `combos`.
var combo_ids: Array[StringName] = []
## Sum of the bonuses of the combos triggered this turn.
var combo_bonus: int = 0
## Density destroyed this turn by the cap of 9 (GameTypes.MAX_DENSITY): the
## surplus of every Adder merge whose sum went over it. Not counted in
## lost_count (no particle is lost), but it does spoil a perfect turn.
var capped_density: int = 0
## True when at least one particle was collected, none was lost, no density
## was destroyed by the cap (capped_density == 0), and chaos ended in the
## equilibrium zone (or entropy is disabled).
var perfect: bool = false
## 100 when `perfect`, else 0.
var perfect_bonus: int = 0
## End-of-level bonus for operators left in stock (only on the turn that wins
## the level).
var efficiency_bonus: int = 0
## End-of-level near-miss bonus (only on the turn that wins the level).
var near_miss_bonus: int = 0
## Total points gained this turn:
## collected_points x multiplier + combo_bonus + perfect_bonus + care_points
## + efficiency_bonus + near_miss_bonus. Can be below 0 (care_points).
var score_gained: int = 0
## Chaos before the pulse.
var chaos_before: float = 0.0
## Chaos after the cascade.
var chaos_after: float = 0.0
## Density units delivered to each collector this turn (index = zone_index).
var zone_delivered: PackedInt32Array = PackedInt32Array()
## Waiting marks of each collector after this turn (index = zone_index; spec
## 15.29; 0 for a collector that is not waiting). Set by GameSession.
var waiting_after: PackedInt32Array = PackedInt32Array()
## Score change from waiting marks this turn (spec 15.29): -CARE_POINTS per
## mark gained, +CARE_POINTS per mark lost. Part of score_gained.
var care_points: int = 0
## True when the cascade was cut short by the 200-step cap or the particle cap.
var timed_out: bool = false
## Level outcome decided by this turn: &"" (the level continues), &"win",
## &"overload", &"stasis" or &"incomplete".
var outcome: StringName = &""
## Session score after this turn (for previews: what it would be).
var score_after: int = 0
## Stars earned if this turn ended the level (0 otherwise or on a failure).
var stars: int = 0


## All events of all steps in one flat Array, in order.
func all_events() -> Array[Dictionary]:
	var flat: Array[Dictionary] = []
	for step: Array in steps:
		for event: Dictionary in step:
			flat.append(event)
	return flat


## All events with the given "t" (e.g. &"collect"), in order.
func events_of(kind: StringName) -> Array[Dictionary]:
	var matching: Array[Dictionary] = []
	for step: Array in steps:
		for event: Dictionary in step:
			var event_kind: StringName = event["t"]
			if event_kind == kind:
				matching.append(event)
	return matching


## What the particles that entered the grid were worth together.
func emitted_worth() -> int:
	return _worth_of(&"spawn")


## What the collected particles were worth together. Particles that met in a
## Kin are one particle by then and carry all they took in, so this and
## lost_worth() add up where collected_count and lost_count do not.
func collected_worth() -> int:
	return _worth_of(&"collect")


## What the lost particles were worth together, each as it was when it was lost
## (a "lost" event has no density: it is the last one its id was given).
func lost_worth() -> int:
	return _followed_worth(-1).x


## How many of the lost particles an Observer turned away: it does not take
## their type.
func turned_away() -> int:
	var count: int = 0
	for event: Dictionary in events_of(&"lost"):
		count += 1 if event["reason"] == &"rejected" else 0
	return count


## What the pieces of `op_type` changed in all: above 0 what an Echo's copies
## added, below 0 what a Tide took away. (A Kin's is -capped_density, a Prism's
## 0.) With these a pulse's worths balance: entered + added = collected + lost
## + destroyed by the cap + taken away.
func changed_worth(op_type: int) -> int:
	return _followed_worth(op_type).y


## Follows every particle's worth through the log: x what was lost, y what the
## pieces of `op_type` changed.
func _followed_worth(op_type: int) -> Vector2i:
	var worth: Dictionary[int, int] = {}
	var lost: int = 0
	var changed: int = 0
	for event: Dictionary in all_events():
		match event["t"] as StringName:
			&"spawn":
				worth[event["id"] as int] = event["density"]
			&"operate":
				var counts: bool = (event["op"] as int) == op_type
				for id: int in event["inputs"]:
					changed -= worth.get(id, 0) if counts else 0
				for snapshot: Dictionary in event["outputs"]:
					var density: int = snapshot["density"]
					worth[snapshot["id"] as int] = density
					changed += density if counts else 0
			&"lost":
				lost += worth.get(event["id"] as int, 0)
	return Vector2i(lost, changed)


func _worth_of(kind: StringName) -> int:
	var total: int = 0
	for event: Dictionary in events_of(kind):
		total += event["density"] as int
	return total


## Cells each particle id travelled through this turn, for predicted-path
## lines: {particle id: Array[Vector2i]} starting with the cell it appeared on.
## Cells outside the grid (exits) are included as the last entry.
func particle_paths() -> Dictionary:
	var paths: Dictionary = {}
	for step: Array in steps:
		for event: Dictionary in step:
			var kind: StringName = event["t"]
			match kind:
				&"spawn":
					var spawn_id: int = event["id"]
					var spawn_pos: Vector2i = event["pos"]
					paths[spawn_id] = [spawn_pos]
				&"operate":
					var outputs: Array = event["outputs"]
					var op_pos: Vector2i = event["pos"]
					for snapshot: Dictionary in outputs:
						var out_id: int = snapshot["id"]
						if not paths.has(out_id):
							paths[out_id] = [op_pos]
				&"move":
					var move_id: int = event["id"]
					var cells: Array = event["path"]
					if not paths.has(move_id):
						var from: Vector2i = event["from"]
						paths[move_id] = [from]
					var trail: Array = paths[move_id]
					trail.append_array(cells)
	return paths


## Short one-line summary for logs and the debug console.
func summary() -> String:
	return "turn %d: +%d (collected %d pts x%d, combos +%d, perfect +%d, end +%d) collected %d lost %d chaos %s -> %s%s" % [
		turn, score_gained, collected_points, multiplier, combo_bonus, perfect_bonus,
		efficiency_bonus + near_miss_bonus, collected_count, lost_count,
		str(snappedf(chaos_before, 0.01)), str(snappedf(chaos_after, 0.01)),
		"" if outcome == &"" else " [%s]" % outcome,
	]
