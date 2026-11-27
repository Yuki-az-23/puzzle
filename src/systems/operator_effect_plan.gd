extends RefCounted
## OperatorEffectPlan: what each acting operator of one replayed turn did to
## the particles, as plain data for the views that show it (particles plan
## 2026-11-26 T7, design spec 15.33 "Particles and what operators show").
## Pure: no scene tree, no autoloads, deterministic. Built from the
## TurnResult the board already replays, next to ReplayLightPlan; it reads
## the event log and never changes it, and everything it gives out is a
## copy, so the simulation stays the one source of what happened.
##
##     const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
##     var plan: OperatorEffectPlan = OperatorEffectPlan.build(result)
##     for hit: Dictionary in light_plan.take_due_hits(now):
##         var entry: Dictionary = plan.entry(hit["key"])      # {} when none
##     for entry: Dictionary in plan.of_step(step_index): ...
##
## NOTHING IS COMPUTED FROM A RULE. Every number is read from the log: an
## operate event's `inputs`, `removed`, `outputs` and `actions`, and each
## particle's last snapshot (its "spawn", or the output of an earlier
## operate). tests/unit/test_operator_effect_plan.gd checks every entry of
## the 25 stored solutions against the four operator files' tables.
##
## ENTRIES. `entries` holds one Dictionary per operate event for which
## ReplayLightPlan.acts() is true (any action that is not a pass), in log
## order, under the same key as that event's light (ReplayLightPlan.key_of()):
##     {key: String, step: int, index: int (the event's place in its step),
##      cell: Vector2i, op: int (GameTypes.OpType),
##      out_dir: Vector2i (the operator's facing: every output leaves so),
##      in_dirs: Array[Vector2i] (each direction a particle came in by, once),
##      parts: Array[Dictionary], passes: Array[int], next: Dictionary}
## `parts` has one Dictionary per action that is not a pass, in the log's
## order (one event can hold several kinds: a merge of one type next to a
## lone particle of another, a refine next to a shatter):
##     {kind: StringName (GameTypes.KIND_MERGE, _SHATTER, _REFINE, _COLLAPSE,
##            _DUPLICATE or _FRAGMENT),
##      inputs:  Array of {id, type, density, state, dir}  as they ARRIVED
##               (dir = the way they travelled in),
##      outputs: Array of {id, type, density, state, dir}  as they LEAVE,
##      discarded: int (density a merge lost to the cap of 9, else 0)}
## `passes` lists the ids the operator let through unchanged in this event:
## they get nothing (they are not "in the glass", they have no effect).
## `next` maps every output id of the parts to the step of the first later
## landing that removes it (collect, lost, merged, split, shattered),
## changes its type, density or state, or is an operator acting on it again
## (a Prism after a Prism, which keeps a Fragmented 1-2 as it is); -1 when
## the turn ends first. A pass through an operator is not a change. (It equals `step` itself only when
## the particle cap ends the cascade on the very step that made the output.)
##
## THE WINDOW of a bead's change, in steps relative to the landing L of the
## entry's step (a step is the board's step seconds S; landings are one step
## apart):
##     L - IN_STEPS .. L        the bead goes into the glass (the end of its slide)
##     L .. L + COUNT_STEPS     the digit counts (count_sequence()); the real
##                              digit from then on
##     L .. L + PLACE_STEPS     places settle (peel, fan), before the next landing
##     L .. L + out_steps()     size, state mark, leaving the glass: OUT_STEPS,
##                              or up to the output's `next` landing when that
##                              comes sooner (a bead that goes straight into the
##                              next operator: 1 step)
## So a bead that runs free changes over (IN_STEPS + OUT_STEPS) x S = 0.525 s
## at S = 0.35, never less than UiStyle.LIGHT_EASE_MIN, and a chained one
## over (IN_STEPS + 1) x S = 0.40 s (the owner accepted the shorter change
## on 2026-11-27: the replay keeps its length, no step gets longer). The
## plan holds no times: the caller turns steps into seconds with the replay
## position, so a speed change or a skip needs no rebuild.

const GameTypes := preload("res://src/systems/game_types.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const Self := preload("res://src/systems/operator_effect_plan.gd")

## Steps before the landing at which the bead starts to go into the glass.
const IN_STEPS: float = 0.15
## Steps after the landing by which the counting digit shows the real one.
const COUNT_STEPS: float = 0.6
## Steps after the landing by which every output sits in its place.
const PLACE_STEPS: float = 0.85
## Steps after the landing by which a free bead's change is over.
const OUT_STEPS: float = 1.35

## One per acting operate event, in log order (see ENTRIES).
var entries: Array[Dictionary] = []

var _by_key: Dictionary[String, Dictionary] = {}
var _by_step: Dictionary[int, Array] = {}


## The plan of `result`'s replay (an empty plan for null).
static func build(result: TurnResult) -> Self:
	var plan: Self = Self.new()
	if result != null:
		plan._read(result.steps)
	return plan


## Whether the operate event of `key` (ReplayLightPlan.key_of()) acts.
func has(key: String) -> bool:
	return _by_key.has(key)


## The entry of `key`, or {} when that event does not act or does not exist.
func entry(key: String) -> Dictionary:
	return _by_key.get(key, {})


## The entries whose event is in step `step`, in log order.
func of_step(step: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_by_step.get(step, []))
	return out


## The part of `p_entry` that holds particle `id` as an input or an output,
## or {} (a passing particle, an unknown id).
static func part_of(p_entry: Dictionary, id: int) -> Dictionary:
	var parts: Array = p_entry.get("parts", [])
	for part: Dictionary in parts:
		for list: Array in [part["outputs"], part["inputs"]]:
			for record: Dictionary in list:
				if int(record["id"]) == id:
					return part
	return {}


## Steps after the landing over which output `id` of `p_entry` finishes its
## change: OUT_STEPS, or the steps to its `next` landing when that is sooner.
static func out_steps(p_entry: Dictionary, id: int) -> float:
	var next: Dictionary = p_entry.get("next", {})
	var at: int = next.get(id, -1)
	if at < 0:
		return OUT_STEPS
	return clampf(float(at - int(p_entry["step"])), 0.0, OUT_STEPS)


## Seconds of the whole change of output `id` at `step_seconds` a step: from
## IN_STEPS before the landing to the end of out_steps().
static func change_seconds(p_entry: Dictionary, id: int, step_seconds: float) -> float:
	return (IN_STEPS + out_steps(p_entry, id)) * step_seconds


## The densities the output's digit counts through, the first at the landing
## and the last (the real one) at COUNT_STEPS. A merge: the real partial
## sums of its inputs in id order, capped at GameTypes.MAX_DENSITY (3, then
## 3 + 4 = 7, then 9). A collapse: one by one from the input's density down
## to the output's. Every other kind: empty (the digit is the real one from
## the first frame).
static func count_sequence(part: Dictionary) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var inputs: Array = part.get("inputs", [])
	var outputs: Array = part.get("outputs", [])
	if inputs.is_empty() or outputs.is_empty():
		return out
	var kind: StringName = part.get("kind", &"")
	if kind == GameTypes.KIND_MERGE:
		var last: int = int(outputs[0]["density"])
		var sum: int = 0
		for record: Dictionary in inputs:
			sum += int(record["density"])
			out.append(mini(sum, last))
		out[out.size() - 1] = last
	elif kind == GameTypes.KIND_COLLAPSE:
		var from: int = int(inputs[0]["density"])
		var to: int = int(outputs[0]["density"])
		for density: int in range(from, to - 1, -1):
			out.append(density)
	return out


## The density to draw on the part's output `after` steps after the landing,
## or -1 for "the particle's real one" (before the landing, from COUNT_STEPS
## on, and for a kind that does not count).
static func shown_density(part: Dictionary, after: float) -> int:
	if after < 0.0 or after >= COUNT_STEPS:
		return -1
	var sequence: PackedInt32Array = count_sequence(part)
	if sequence.size() < 2:
		return -1
	var index: int = int(after / COUNT_STEPS * float(sequence.size() - 1))
	return sequence[clampi(index, 0, sequence.size() - 1)]


## The density of the ghost a part leaves behind: a shatter's whole bead, a
## collapse's lost half (input - output = floor(d / 2)); 0 for every other
## kind.
static func ghost_density(part: Dictionary) -> int:
	var inputs: Array = part.get("inputs", [])
	if inputs.is_empty():
		return 0
	var kind: StringName = part.get("kind", &"")
	if kind == GameTypes.KIND_SHATTER:
		return int(inputs[0]["density"])
	if kind == GameTypes.KIND_COLLAPSE:
		var outputs: Array = part.get("outputs", [])
		if outputs.is_empty():
			return 0
		return maxi(0, int(inputs[0]["density"]) - int(outputs[0]["density"]))
	return 0


# ----------------------------------------------------------------------------
# Reading the log
# ----------------------------------------------------------------------------

## One walk over the log: each particle's last snapshot and way of travel,
## one entry per acting operate event, and each output's next landing.
func _read(steps: Array) -> void:
	# id -> {id, type, density, state} as last seen.
	var known: Dictionary[int, Dictionary] = {}
	# id -> the direction of its last move.
	var came_from: Dictionary[int, Vector2i] = {}
	# id -> the entry that still waits for this output's next landing.
	var waiting: Dictionary[int, Dictionary] = {}
	for n: int in steps.size():
		var step: Array = steps[n]
		for i: int in step.size():
			var event: Dictionary = step[i]
			match StringName(event["t"]):
				&"spawn":
					known[int(event["id"])] = _record(event)
					came_from[int(event["id"])] = event.get("dir", Vector2i.ZERO)
				&"move":
					var previous: Vector2i = event["from"]
					var path: Array = event["path"]
					for cell: Vector2i in path:
						came_from[int(event["id"])] = cell - previous
						previous = cell
				&"collect", &"lost":
					_landed(waiting, int(event["id"]), n)
				&"operate":
					_read_operate(event, n, i, known, came_from, waiting)
	for id: int in waiting:
		(waiting[id]["next"] as Dictionary)[id] = -1


func _read_operate(event: Dictionary, n: int, i: int, known: Dictionary[int, Dictionary], came_from: Dictionary[int, Vector2i], waiting: Dictionary[int, Dictionary]) -> void:
	var out_snapshots: Dictionary[int, Dictionary] = {}
	var outputs: Array = event["outputs"]
	for snapshot: Dictionary in outputs:
		out_snapshots[int(snapshot["id"])] = snapshot
	# What this landing ends for the outputs of earlier entries.
	var removed: Array = event["removed"]
	for id: int in removed:
		_landed(waiting, id, n)
	var inputs: Array = event["inputs"]
	for id: int in inputs:
		if out_snapshots.has(id) and known.has(id) and _changed(known[id], out_snapshots[id]):
			_landed(waiting, id, n)
	# An operator that acts on it again ends the window too, even when the
	# act changes nothing (a Prism after a Prism keeps a Fragmented 1-2).
	var acted: Array = event["actions"]
	for action: Dictionary in acted:
		if StringName(action.get("kind", &"")) == GameTypes.KIND_PASS:
			continue
		var acted_on: Array = action.get("inputs", [])
		for id: int in acted_on:
			_landed(waiting, int(id), n)

	if ReplayLightPlan.acts(event):
		var made: Dictionary = {
			"key": ReplayLightPlan.key_of(n, i), "step": n, "index": i,
			"cell": event["pos"], "op": int(event["op"]), "out_dir": event["dir"],
			"in_dirs": [], "parts": [], "passes": [], "next": {},
		}
		var in_dirs: Array = made["in_dirs"]
		var actions: Array = event["actions"]
		for action: Dictionary in actions:
			var action_inputs: Array = action.get("inputs", [])
			if StringName(action.get("kind", &"")) == GameTypes.KIND_PASS:
				for id: int in action_inputs:
					(made["passes"] as Array).append(id)
				continue
			var part: Dictionary = {"kind": StringName(action["kind"]), "inputs": [], "outputs": [], "discarded": int(action.get("discarded", 0))}
			for id: int in action_inputs:
				var record: Dictionary = known.get(id, {"id": id, "type": 0, "density": 1, "state": GameTypes.ParticleState.DRIFTING}).duplicate()
				var from: Vector2i = came_from.get(id, Vector2i.ZERO)
				record["dir"] = from
				(part["inputs"] as Array).append(record)
				if from != Vector2i.ZERO and not in_dirs.has(from):
					in_dirs.append(from)
			var action_outputs: Array = action.get("outputs", [])
			for id: int in action_outputs:
				if not out_snapshots.has(id):
					continue
				var record: Dictionary = _record(out_snapshots[id])
				record["dir"] = out_snapshots[id].get("dir", event["dir"])
				(part["outputs"] as Array).append(record)
				waiting[id] = made
			(made["parts"] as Array).append(part)
		entries.append(made)
		_by_key[String(made["key"])] = made
		if not _by_step.has(n):
			_by_step[n] = []
		_by_step[n].append(made)

	# Every particle that leaves is known as it leaves.
	for id: int in removed:
		known.erase(id)
	for id: int in out_snapshots:
		known[id] = _record(out_snapshots[id])


## Output `id` of a waiting entry was removed or changed at step `step`.
static func _landed(waiting: Dictionary[int, Dictionary], id: int, step: int) -> void:
	if not waiting.has(id):
		return
	(waiting[id]["next"] as Dictionary)[id] = step
	waiting.erase(id)


static func _record(source: Dictionary) -> Dictionary:
	return {"id": int(source["id"]), "type": int(source["type"]), "density": int(source["density"]), "state": int(source["state"])}


static func _changed(before: Dictionary, after: Dictionary) -> bool:
	return int(before["type"]) != int(after["type"]) or int(before["density"]) != int(after["density"]) or int(before["state"]) != int(after["state"])
