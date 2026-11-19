extends RefCounted
## Plays a tutorial demo (TutorialData.Demo, spec 15.10) through the REAL
## simulation and keeps everything a view needs to show it. Pure: no scene
## tree, no autoloads, deterministic.
##
##     const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
##     var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
##     if run.is_ok(): ...
##
## The demo's miniature level is played by a GameSession exactly as a level is
## played: the shown plan actions are applied with apply_action(), every pulse
## is resolve_pulse(). So a tutorial can only ever show what the rules do.
##
## WHAT A RUN HOLDS
##   beats       one Beat per pulse: the operators before the shown plan
##               actions, the actions (each with the layout after it), the
##               layout the pulse meets, the wave, and the TurnResult to replay.
##   cue_*       when the second part of the caption appears (TutorialData.CUES).
##   frame()     the STATIC illustration of a beat: where every particle went
##               (dotted paths), one drawing of each particle on its way, what
##               each operator did (as a word), where particles ended. It is
##               what reduced motion shows instead of the animation, and what
##               the animation settles on.
##   describe()  the same story as sentences, for screen readers.
##   operate_word(event)  the word shown next to an operator that acted, the
##               same in the animation and in the still picture.
##   outcome, gauge_note()  how the miniature level ended and the line under
##               its gauge ("Chaos 56 to 74: Overlord").
##   problems    why the demo could not be played as written (an action that
##               cannot be applied, a cue that never happens). Empty when fine;
##               checked for every level by the unit tests and the verifier.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const Self := preload("res://src/systems/tutorial_demo.gd")

const END_COLLECT: StringName = &"collect"
const END_LOST: StringName = &"lost"

## What an operator did, as the word shown next to it.
const KIND_WORDS: Dictionary = {
	&"merge": "merge", &"shatter": "shatter", &"refine": "refine", &"collapse": "collapse",
	&"duplicate": "copy", &"fragment": "split",
}
## The word for a Divider that received only particles of density 1 or 2: it
## counts as acting (for combos) but breaks nothing and only turns them.
const UNBROKEN_WORD: String = "no split"


## One pulse of the demo and the plan before it.
class Beat:
	extends RefCounted
	## Index of the turn, from 0.
	var index: int = 0
	## Operators on the grid before the shown actions: [{type, pos, dir}].
	var before: Array[Dictionary] = []
	## The shown plan actions, in order. Each one:
	##   {op: String ("place" | "remove" | "rotate" | "move"), cell: Vector2i
	##    (where it happens; the target of a move), from: Vector2i (the start
	##    of a move, else `cell`), type: int (OpType), dir: Vector2i (facing
	##    afterwards), layout: Array[Dictionary] (operators after it)}
	var actions: Array[Dictionary] = []
	## Operators the pulse meets: [{type, pos, dir}].
	var layout: Array[Dictionary] = []
	## What each source emits on this turn (GameSession.get_wave_preview(true)).
	var wave: Array[Dictionary] = []
	## Density delivered per collector before / after this pulse.
	var delivered_before: PackedInt32Array = PackedInt32Array()
	var delivered_after: PackedInt32Array = PackedInt32Array()
	## Chaos before / after this pulse.
	var chaos_before: float = 0.0
	var chaos_after: float = 0.0
	## The resolved turn to replay; null when the demo does not pulse.
	var result: TurnResult = null


## The static illustration of one beat. Positions are in CELL units: the
## centre of cell (2, 1) is Vector2(2.5, 1.5).
class Frame:
	extends RefCounted
	## Operators as the pulse met them: [{type, pos, dir}].
	var layout: Array[Dictionary] = []
	## What the shown plan actions did, in order: [{op: String ("place" |
	## "remove" | "rotate" | "move"), cell: Vector2i, from: Vector2i, type: int,
	## dir: Vector2i}] (see Beat.actions).
	var actions: Array[Dictionary] = []
	## Where particles travelled, each stretch once:
	## [{from: Vector2i, to: Vector2i, type: int, exit: bool}].
	var segments: Array[Dictionary] = []
	## One drawing per stretch of a particle's way (between two things that
	## happened to it): [{at: Vector2, type, density, state, dir: Vector2i,
	## count: int}]. Identical particles on the same spot are counted. A
	## stretch between two neighbouring cells has no room for a drawing; it
	## gets one only when the particle is new or was changed (so a particle
	## that an Adder merely turned is not drawn twice on top of the tiles).
	var ghosts: Array[Dictionary] = []
	## Where particles ended: [{pos: Vector2i, kind: END_COLLECT | END_LOST,
	## reason: StringName, count: int, density: int (summed)}].
	var ends: Array[Dictionary] = []
	## What operators did: [{pos: Vector2i, text: String, kind: StringName
	## (the action kind, or &"combo"), bad: bool (density was lost)}].
	var labels: Array[Dictionary] = []
	## Density delivered per collector once this beat is over.
	var delivered: PackedInt32Array = PackedInt32Array()
	## What each source emitted: source index -> count.
	var emitted: Dictionary[int, int] = {}
	## Chaos before / after (meaningful when the demo has a gauge).
	var chaos_before: float = 0.0
	var chaos_after: float = 0.0
	## False when the demo did not pulse on this beat.
	var pulsed: bool = false


## The demo that was played.
var demo: TutorialData.Demo = null
## Its miniature level (null when it was invalid).
var level: LevelData = null
## One entry per pulse.
var beats: Array[Beat] = []
## Why it could not be played as written. Empty when everything worked.
var problems: PackedStringArray = PackedStringArray()
## True when the miniature level has an entropy gauge.
var entropy_enabled: bool = false
## The gauge at the start of the demo (thresholds and starting chaos).
var entropy: EntropyManager = null
## Chaos when the demo is over, and whether that is inside the Equilibrium zone.
var chaos_end: float = 0.0
var in_zone: bool = true
## How the miniature level ended (GameSession.outcome): &"" while it would
## go on, else &"win", &"overload", &"stasis" or &"incomplete". A demo about
## the gauge shows "Overlord" / "Basis" from this.
var outcome: StringName = &""

## The cue that was found (one of TutorialData.CUES, never CUE_AUTO).
var cue_kind: StringName = TutorialData.CUE_START
## -1: the second caption part shows at once. Otherwise the beat it waits for,
## and either the shown action (cue_action >= 0) or the replay step
## (cue_step >= 0) after which it appears.
var cue_beat: int = -1
var cue_action: int = -1
var cue_step: int = -1


## Plays `demo`. Always returns an object; check is_ok() / problems.
static func run(demo: TutorialData.Demo, cue: StringName = TutorialData.CUE_AUTO) -> Self:
	var out: Self = Self.new()
	out.demo = demo
	var mini: LevelData = null
	if demo != null:
		mini = demo.level as LevelData
	if mini == null or not mini.is_valid():
		out.problems.append("the demo's miniature level is missing or invalid")
		return out
	out.level = mini
	var session: GameSession = GameSession.create(mini)
	out.entropy_enabled = session.entropy_enabled
	out.entropy = session.entropy.clone()

	for turn: int in demo.turns:
		if session.is_finished:
			out.problems.append("turn %d: the miniature level was already over (%s)" % [turn, session.outcome])
			break
		var beat: Beat = Beat.new()
		beat.index = turn
		var actions: Array = mini.solution_actions(turn)
		var already_there: int = mini_preplaced(demo, turn)
		for j: int in actions.size():
			if j == already_there:
				beat.before = _layout(session)
			var before_action: Array[Dictionary] = _layout(session)
			var action: Dictionary = actions[j]
			if not session.apply_action(action):
				out.problems.append("turn %d, action %d: %s" % [turn, j, session.last_action_error])
				continue
			if j >= already_there:
				beat.actions.append(_shown_action(action, before_action, _layout(session)))
		if actions.size() <= already_there:
			beat.before = _layout(session)
		beat.layout = _layout(session)
		beat.wave = session.get_wave_preview(true)
		beat.delivered_before = _delivered(session)
		beat.chaos_before = session.chaos
		if demo.pulse:
			beat.result = session.resolve_pulse()
			session.begin_plan()
		beat.delivered_after = _delivered(session)
		beat.chaos_after = session.chaos
		out.beats.append(beat)

	out.chaos_end = session.chaos
	out.in_zone = session.entropy.in_equilibrium()
	out.outcome = session.outcome
	out._find_cue(cue)
	return out


## True when the demo played exactly as written.
func is_ok() -> bool:
	return problems.is_empty() and not beats.is_empty()


## How many of a turn's actions are operators that were "already there".
static func mini_preplaced(p_demo: TutorialData.Demo, turn: int) -> int:
	return p_demo.preplaced if turn == 0 else 0


## The static illustration of beat `index` (-1 = the last one).
func frame(index: int = -1) -> Frame:
	var picture: Frame = Frame.new()
	if beats.is_empty():
		return picture
	var beat: Beat = beats[clampi(index if index >= 0 else beats.size() - 1, 0, beats.size() - 1)]
	picture.layout = beat.layout.duplicate(true)
	picture.delivered = beat.delivered_after.duplicate()
	picture.chaos_before = beat.chaos_before
	picture.chaos_after = beat.chaos_after
	for action: Dictionary in beat.actions:
		picture.actions.append({
			"op": action["op"], "cell": action["cell"], "from": action["from"],
			"type": action["type"], "dir": action["dir"],
		})
	if beat.result == null:
		return picture
	picture.pulsed = true
	_trace(beat.result, picture, level.grid_size)
	return picture


## The whole demo as sentences for a screen reader: what is placed, what each
## operator does, what is collected and lost, where the gauge ends.
func describe() -> String:
	if beats.is_empty():
		return ""
	var sentences: PackedStringArray = PackedStringArray()
	for beat: Beat in beats:
		var prefix: String = "" if beats.size() == 1 else "Pulse %d: " % (beat.index + 1)
		var parts: PackedStringArray = PackedStringArray()
		for action: Dictionary in beat.actions:
			parts.append(_action_sentence(action))
		if beat.result != null:
			parts.append_array(_result_sentences(beat))
		if not parts.is_empty():
			sentences.append(prefix + " ".join(parts))
	if entropy_enabled and demo.pulse and entropy != null:
		sentences.append(("Chaos goes from %d to %d percent, %s the " + Names.EQUILIBRIUM_ZONE + " of %d to %d.") % [
			roundi(entropy.chaos), roundi(chaos_end), "inside" if in_zone else "outside",
			roundi(entropy.equilibrium_min), roundi(entropy.equilibrium_max)])
		match outcome:
			GameTypes.OUTCOME_OVERLOAD:
				sentences.append("%s: chaos rules, and the level is lost." % Names.ENDING_OVERLORD)
			GameTypes.OUTCOME_STASIS:
				sentences.append("%s: the board is all order, and the level is lost." % Names.ENDING_BASIS)
	return " ".join(sentences)


## What the gauge shows under a demo once it is over: "Chaos 50 to 59:
## inside the zone", "... outside the zone", "... Overlord" or "... Basis".
## "" when the demo has no gauge or does not pulse.
func gauge_note() -> String:
	if not entropy_enabled or entropy == null or demo == null or not demo.pulse:
		return ""
	var verdict: String = "inside the zone" if in_zone else "outside the zone"
	match outcome:
		GameTypes.OUTCOME_OVERLOAD:
			verdict = Names.OVERLORD
		GameTypes.OUTCOME_STASIS:
			verdict = Names.BASIS
	return "Chaos %d to %d: %s" % [roundi(entropy.chaos), roundi(chaos_end), verdict]


## The word shown next to an operator for one "operate" event, the same in
## the animation and in the still picture: "" for a pass, "max 9: -3" when an
## Adder threw density away, UNBROKEN_WORD for a Divider that broke nothing,
## else KIND_WORDS ("merge", "split", ...).
static func operate_word(event: Dictionary) -> String:
	var kind: StringName = event["kind"]
	if kind == GameTypes.KIND_PASS:
		return ""
	var discarded: int = discarded_density(event)
	if discarded > 0:
		return "max %d: -%d" % [GameTypes.MAX_DENSITY, discarded]
	var removed: Array = event.get("removed", [])
	if kind == GameTypes.KIND_FRAGMENT and removed.is_empty():
		return UNBROKEN_WORD
	return KIND_WORDS.get(kind, String(kind))


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

static func _layout(session: GameSession) -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	for op: OperatorBase in session.operators_placed():
		layout.append(op.snapshot())
	return layout


static func _delivered(session: GameSession) -> PackedInt32Array:
	var delivered: PackedInt32Array = PackedInt32Array()
	delivered.resize(session.grid.collectors.size())
	for index: int in delivered.size():
		delivered[index] = session.zone_delivered(index)
	return delivered


static func _operator_at(layout: Array[Dictionary], pos: Vector2i) -> Dictionary:
	for entry: Dictionary in layout:
		var entry_pos: Vector2i = entry["pos"]
		if entry_pos == pos:
			return entry
	return {}


## A file-format action as plain values for the view.
static func _shown_action(action: Dictionary, before: Array[Dictionary], after: Array[Dictionary]) -> Dictionary:
	var op: String = str(action.get("op", ""))
	var cell_value: Variant = LevelData.parse_pos(action.get("to") if op == "move" else action.get("pos"))
	var cell: Vector2i = cell_value if cell_value != null else Vector2i.ZERO
	var from: Vector2i = cell
	if op == "move":
		var from_value: Variant = LevelData.parse_pos(action.get("from"))
		if from_value != null:
			from = from_value
	var entry: Dictionary = _operator_at(before, cell) if op == "remove" else _operator_at(after, cell)
	var type: int = entry.get("type", GameTypes.OpType.ADDER)
	var dir: Vector2i = entry.get("dir", GameTypes.DIR_RIGHT)
	return {"op": op, "cell": cell, "from": from, "type": type, "dir": dir, "layout": after}


func _find_cue(wanted: StringName) -> void:
	cue_kind = TutorialData.CUE_START
	cue_beat = -1
	cue_action = -1
	cue_step = -1
	if wanted == TutorialData.CUE_START or beats.is_empty():
		return
	var order: Array[StringName] = [wanted]
	if wanted == TutorialData.CUE_AUTO:
		order = [
			TutorialData.CUE_COMBO, TutorialData.CUE_OPERATE, TutorialData.CUE_LOST, TutorialData.CUE_TURN,
			TutorialData.CUE_COLLECT, TutorialData.CUE_PLACE, TutorialData.CUE_END,
		]
	for kind: StringName in order:
		if _locate(kind):
			cue_kind = kind
			return
	if wanted != TutorialData.CUE_AUTO:
		problems.append("cue '%s' never happens in this demo" % wanted)
		if _locate(TutorialData.CUE_END):
			cue_kind = TutorialData.CUE_END


## Sets cue_beat / cue_action / cue_step to the first occurrence of `kind`.
func _locate(kind: StringName) -> bool:
	match kind:
		TutorialData.CUE_PLACE:
			for beat: Beat in beats:
				if not beat.actions.is_empty():
					cue_beat = beat.index
					cue_action = 0
					cue_step = -1
					return true
			return false
		TutorialData.CUE_END:
			var last: Beat = beats[beats.size() - 1]
			if last.result != null:
				cue_beat = last.index
				cue_action = -1
				cue_step = last.result.steps.size() - 1
				return true
			if not last.actions.is_empty():
				cue_beat = last.index
				cue_action = last.actions.size() - 1
				cue_step = -1
				return true
			return false
	for beat: Beat in beats:
		if beat.result == null:
			continue
		for step_index: int in beat.result.steps.size():
			var step: Array = beat.result.steps[step_index]
			for event: Dictionary in step:
				var event_kind: StringName = event["t"]
				if event_kind != (&"operate" if kind == TutorialData.CUE_TURN else kind):
					continue
				if kind == TutorialData.CUE_OPERATE:
					var acted: StringName = event["kind"]
					if acted == GameTypes.KIND_PASS:
						continue
				cue_beat = beat.index
				cue_action = -1
				cue_step = step_index
				return true
	return false


## Fills the particle part of a Frame from a turn's event log.
static func _trace(result: TurnResult, picture: Frame, grid_size: Vector2i) -> void:
	var open: Dictionary[int, Dictionary] = {}
	var legs: Array[Dictionary] = []
	var end_index: Dictionary = {}
	for step: Array in result.steps:
		for event: Dictionary in step:
			var kind: StringName = event["t"]
			match kind:
				&"spawn":
					var spawn_id: int = event["id"]
					var spawn_pos: Vector2i = event["pos"]
					var source_index: int = event["source_index"]
					open[spawn_id] = _new_leg(event, spawn_pos)
					picture.emitted[source_index] = picture.emitted.get(source_index, 0) + 1
				&"move":
					var move_id: int = event["id"]
					if open.has(move_id):
						var cells: Array = open[move_id]["cells"]
						var path: Array = event["path"]
						cells.append_array(path)
				&"operate":
					var op_pos: Vector2i = event["pos"]
					var inputs: Array = event["inputs"]
					for input_id: int in inputs:
						if open.has(input_id):
							legs.append(open[input_id])
							open.erase(input_id)
					var passed: Dictionary[int, bool] = {}
					var actions: Array = event["actions"]
					for action: Dictionary in actions:
						var action_kind: StringName = action["kind"]
						if action_kind == GameTypes.KIND_PASS:
							var passed_ids: Array = action["outputs"]
							for passed_id: int in passed_ids:
								passed[passed_id] = true
					var outputs: Array = event["outputs"]
					for snapshot: Dictionary in outputs:
						var out_id: int = snapshot["id"]
						open[out_id] = _new_leg(snapshot, op_pos)
						open[out_id]["changed"] = not passed.has(out_id)
					var label: Dictionary = _operate_label(event)
					if not label.is_empty():
						picture.labels.append(label)
				&"combo":
					var combo_pos: Vector2i = event["pos"]
					var combo_name: String = event["name"]
					var multiplier: int = event["multiplier"]
					picture.labels.append({
						"pos": combo_pos, "text": "%s x%d" % [combo_name, multiplier], "kind": &"combo", "bad": false})
				&"collect", &"lost":
					var end_id: int = event["id"]
					var end_pos: Vector2i = event["pos"]
					var reason: StringName = event.get("reason", &"")
					var density: int = 0
					if open.has(end_id):
						density = open[end_id]["density"]
						legs.append(open[end_id])
						open.erase(end_id)
					var key: String = "%s|%d|%d|%s" % [kind, end_pos.x, end_pos.y, reason]
					if not end_index.has(key):
						end_index[key] = picture.ends.size()
						picture.ends.append({"pos": end_pos, "kind": kind, "reason": reason, "count": 0, "density": 0})
					var end_entry: Dictionary = picture.ends[end_index[key]]
					var end_count: int = end_entry["count"]
					var end_density: int = end_entry["density"]
					end_entry["count"] = end_count + 1
					end_entry["density"] = end_density + density
	for id: int in open:
		legs.append(open[id])

	var seen_segments: Dictionary = {}
	var ghost_index: Dictionary = {}
	for leg: Dictionary in legs:
		var cells: Array = leg["cells"]
		var type: int = leg["type"]
		for i: int in range(1, cells.size()):
			var from: Vector2i = cells[i - 1]
			var to: Vector2i = cells[i]
			var segment_key: String = "%d,%d>%d,%d|%d" % [from.x, from.y, to.x, to.y, type]
			if seen_segments.has(segment_key):
				continue
			seen_segments[segment_key] = true
			var outside: bool = to.x < 0 or to.y < 0 or to.x >= grid_size.x or to.y >= grid_size.y
			picture.segments.append({"from": from, "to": to, "type": type, "exit": outside})
		var changed: bool = leg["changed"]
		if cells.size() < 3 and not changed:
			continue
		var at: Vector2 = _ghost_position(cells)
		var density: int = leg["density"]
		var state: int = leg["state"]
		var ghost_key: String = "%s|%d|%d|%d" % [at, type, density, state]
		if ghost_index.has(ghost_key):
			var ghost: Dictionary = picture.ghosts[ghost_index[ghost_key]]
			var count: int = ghost["count"]
			ghost["count"] = count + 1
		else:
			ghost_index[ghost_key] = picture.ghosts.size()
			picture.ghosts.append({"at": at, "type": type, "density": density, "state": state, "dir": leg["dir"], "count": 1})


static func _new_leg(snapshot: Dictionary, pos: Vector2i) -> Dictionary:
	var cells: Array[Vector2i] = [pos]
	return {
		"type": snapshot.get("type", 0), "density": snapshot.get("density", 1),
		"state": snapshot.get("state", 0), "dir": snapshot.get("dir", GameTypes.DIR_RIGHT), "cells": cells,
		"changed": true,
	}


## Where a stretch of a particle's way is drawn: the middle one of the cells it
## crossed, or the border between two cells when it crossed none.
static func _ghost_position(cells: Array) -> Vector2:
	var first: Vector2i = cells[0]
	if cells.size() == 1:
		return Vector2(first) + Vector2(0.5, 0.5)
	if cells.size() == 2:
		var second: Vector2i = cells[1]
		return (Vector2(first) + Vector2(second)) * 0.5 + Vector2(0.5, 0.5)
	var inner: int = cells.size() - 2
	var middle: Vector2i = cells[1 + (inner - 1) / 2]
	return Vector2(middle) + Vector2(0.5, 0.5)


## {pos, text, kind, bad} for an operator that acted; {} for a pass.
static func _operate_label(event: Dictionary) -> Dictionary:
	var kind: StringName = event["kind"]
	if kind == GameTypes.KIND_PASS:
		return {}
	var pos: Vector2i = event["pos"]
	return {"pos": pos, "text": operate_word(event), "kind": kind, "bad": discarded_density(event) > 0}


## Density an Adder threw away in this "operate" event (over the limit of 9).
static func discarded_density(event: Dictionary) -> int:
	var total: int = 0
	var actions: Array = event.get("actions", [])
	for action: Dictionary in actions:
		var lost: int = action.get("discarded", 0)
		total += lost
	return total


static func _where(pos: Vector2i) -> String:
	return "row %d, column %d" % [pos.y + 1, pos.x + 1]


static func _plural(count: int, word: String) -> String:
	return "%d %s%s" % [count, word, "" if count == 1 else "s"]


static func _action_sentence(action: Dictionary) -> String:
	var op: String = action["op"]
	var cell: Vector2i = action["cell"]
	var op_type: int = action["type"]
	var dir: Vector2i = action["dir"]
	var op_name: String = GameTypes.op_name(op_type)
	match op:
		"place":
			return "%s is placed on %s, facing %s." % [
				Names.with_article(op_type).capitalize(), _where(cell), GameTypes.dir_name(dir)]
		"rotate":
			return "The %s on %s is turned to face %s." % [op_name, _where(cell), GameTypes.dir_name(dir)]
		"move":
			return "The %s is moved to %s." % [op_name, _where(cell)]
	return "The %s on %s is removed." % [op_name, _where(cell)]


func _result_sentences(beat: Beat) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var result: TurnResult = beat.result
	var types: Dictionary[int, int] = {}
	var densities: Dictionary[int, int] = {}
	var by_type: Dictionary[int, int] = {}
	for event: Dictionary in result.events_of(&"spawn"):
		var spawn_id: int = event["id"]
		var spawn_type: int = event["type"]
		types[spawn_id] = spawn_type
		densities[spawn_id] = event["density"]
		by_type[spawn_type] = by_type.get(spawn_type, 0) + 1
	var entering: PackedStringArray = PackedStringArray()
	for type: int in by_type:
		entering.append(_plural(by_type[type], "%s particle" % GameTypes.particle_type_name(type)))
	if not entering.is_empty():
		parts.append("%s %s the grid." % [_join(entering), "enters" if result.emitted_count == 1 else "enter"])

	for event: Dictionary in result.all_events():
		var kind: StringName = event["t"]
		if kind == &"operate":
			var outputs: Array = event["outputs"]
			for snapshot: Dictionary in outputs:
				var out_id: int = snapshot["id"]
				types[out_id] = snapshot["type"]
				densities[out_id] = snapshot["density"]
			var sentence: String = _operate_sentence(event, beat.layout)
			if not sentence.is_empty():
				parts.append(sentence)
		elif kind == &"combo":
			var combo_name: String = event["name"]
			var multiplier: int = event["multiplier"]
			parts.append("Combo %s: the turn scores times %d." % [combo_name, multiplier])

	if result.collected_count > 0:
		var density_total: int = 0
		for event: Dictionary in result.events_of(&"collect"):
			var density: int = event["density"]
			density_total += density
		parts.append("%s collected, %d density in all." % [_plural(result.collected_count, "particle"), density_total])
	var reasons: Dictionary[StringName, int] = {}
	for event: Dictionary in result.events_of(&"lost"):
		var reason: StringName = event["reason"]
		reasons[reason] = reasons.get(reason, 0) + 1
	for reason: StringName in reasons:
		var how: String = "ran out of time"
		match reason:
			GameTypes.LOST_EXIT:
				how = "left the grid"
			GameTypes.LOST_WALL:
				how = "hit a wall"
			GameTypes.LOST_REJECTED:
				how = "entered a collector that does not accept that colour"
		var lost_count: int = reasons[reason]
		parts.append("%s lost: %s." % [_plural(lost_count, "particle"), how])
	if result.collected_count == 0 and result.lost_count == 0 and result.emitted_count > 0:
		parts.append("Nothing reaches a collector.")
	return parts


## What one "operate" event did, as a sentence. The operator is named with
## its cell when `layout` holds more than one of its type.
static func _operate_sentence(event: Dictionary, layout: Array[Dictionary]) -> String:
	var op_type: int = event["op"]
	var op_name: String = GameTypes.op_name(op_type)
	var same_type: int = 0
	for entry: Dictionary in layout:
		var entry_type: int = entry["type"]
		if entry_type == op_type:
			same_type += 1
	if same_type > 1:
		var op_pos: Vector2i = event["pos"]
		op_name = "%s on %s" % [op_name, _where(op_pos)]
	var facing: Vector2i = event["dir"]
	var inputs: Array = event["inputs"]
	var outputs: Array = event["outputs"]
	var kind: StringName = event["kind"]
	var out_parts: PackedStringArray = PackedStringArray()
	for snapshot: Dictionary in outputs:
		var out_type: int = snapshot["type"]
		var out_density: int = snapshot["density"]
		out_parts.append("%s %d" % [GameTypes.particle_type_name(out_type), out_density])
	match kind:
		GameTypes.KIND_PASS:
			return "The %s turns %s %s." % [op_name, _plural(inputs.size(), "particle"), GameTypes.dir_name(facing)]
		GameTypes.KIND_MERGE:
			var text: String = "The %s merges %s into %s and sends %s %s." % [
				op_name, _plural(inputs.size(), "particle"), _join(out_parts),
				"it" if outputs.size() == 1 else "them", GameTypes.dir_name(facing)]
			var discarded: int = discarded_density(event)
			if discarded > 0:
				text += " A particle holds at most %d density, so %d density is destroyed." % [GameTypes.MAX_DENSITY, discarded]
			return text
		GameTypes.KIND_SHATTER, GameTypes.KIND_REFINE, GameTypes.KIND_COLLAPSE:
			var removed: Array = event["removed"]
			var bits: PackedStringArray = PackedStringArray()
			if not removed.is_empty():
				bits.append("shatters %s" % _plural(removed.size(), "small particle"))
			if not outputs.is_empty():
				bits.append("leaves %s refined" % _join(out_parts))
			return "The %s %s." % [op_name, _join(bits)]
		GameTypes.KIND_DUPLICATE:
			return "The %s turns %s into %d fast %s: %s." % [
				op_name, _plural(inputs.size(), "particle"), outputs.size(),
				"copy" if outputs.size() == 1 else "copies", _join(out_parts)]
		GameTypes.KIND_FRAGMENT:
			# Density 1 or 2 keeps its id: nothing breaks, the particle is turned.
			var removed_ids: Array = event["removed"]
			var pieces: PackedStringArray = PackedStringArray()
			for snapshot: Dictionary in outputs:
				var piece_id: int = snapshot["id"]
				if not inputs.has(piece_id):
					pieces.append("%s %d" % [GameTypes.particle_type_name(snapshot["type"]), snapshot["density"]])
			var whole: int = inputs.size() - removed_ids.size()
			var deeds: PackedStringArray = PackedStringArray()
			if not removed_ids.is_empty():
				deeds.append("breaks %s into %s: %s" % [
					_plural(removed_ids.size(), "particle"), _plural(pieces.size(), "piece"), _join(pieces)])
			if whole > 0:
				deeds.append("cannot break %s that small and only turns %s %s" % [
					_plural(whole, "particle"), "it" if whole == 1 else "them", GameTypes.dir_name(facing)])
			return "The %s %s." % [op_name, ", and ".join(deeds)]
	return ""


static func _join(parts: PackedStringArray) -> String:
	if parts.is_empty():
		return ""
	if parts.size() == 1:
		return parts[0]
	var head: PackedStringArray = parts.slice(0, parts.size() - 1)
	return "%s and %s" % [", ".join(head), parts[parts.size() - 1]]
