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
##               layout the pulse meets, the wave, the TurnResult to replay,
##               and the density and waiting marks (spec 15.29) per collector
##               before and after it.
##   cue_*       when the second part of the caption appears (TutorialData.CUES).
##   frame()     the STATIC illustration of a beat: where every particle went
##               (dotted paths), one drawing of each particle on its way, what
##               each operator did (as a word), where particles ended. It is
##               what reduced motion shows instead of the animation, and what
##               the animation settles on. A waiting Observer that had a
##               mark gets its trail of marks (Frame.waiting_trail), so the
##               still picture shows a mark that came and went (spec 15.29).
##   describe()  the same story as sentences, for screen readers (with the
##               board's sentence when a waiting Observer's marks change).
##   operate_word(event, result)  the word shown next to an operator that
##               acted, the same in the animation and in the still picture.
##   outcome, gauge_note()  how the miniature level ended and the line under
##               its gauge ("Chaos 56 to 74: Overlord").
##   problems    why the demo could not be played as written (an action that
##               cannot be applied, a cue that never happens). Empty when fine;
##               checked for every level by the unit tests and the verifier.
##
## LANGUAGES (spec 15.22): describe(), gauge_note() and operate_word() are
## player text and come in the active language (I18n; whole sentences are
## templates, counts use I18n.tn()). `problems` is developer text (English).

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const Self := preload("res://src/systems/tutorial_demo.gd")
const I18n := preload("res://src/systems/i18n.gd")

const END_COLLECT: StringName = &"collect"
const END_LOST: StringName = &"lost"

## What an operator did, as the word shown next to it.
const KIND_WORDS: Dictionary = {
	&"merge": "merge", &"shatter": "shatter", &"refine": "refine", &"collapse": "collapse",
	&"duplicate": "copy", &"fragment": "split",
}
## The word for an Echo that got only particles over density 1: it shares
## each one out among its outputs and adds nothing (only a 1 is copied). A
## key of its own: some languages have another word for the Prism's "split".
const SHARED_WORD: String = "split (shared out)"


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
	##    afterwards), layout: Array[Dictionary] (operators after it), taps: int
	##    (the tap cycle's taps that do it, at least 1)}
	var actions: Array[Dictionary] = []
	## Operators the pulse meets: [{type, pos, dir}].
	var layout: Array[Dictionary] = []
	## What each source emits on this turn (GameSession.get_wave_preview(true)).
	var wave: Array[Dictionary] = []
	## Density delivered per collector before / after this pulse.
	var delivered_before: PackedInt32Array = PackedInt32Array()
	var delivered_after: PackedInt32Array = PackedInt32Array()
	## Waiting marks per collector before / after this pulse (spec 15.29;
	## all 0 for an Observer that does not wait).
	var waiting_before: PackedInt32Array = PackedInt32Array()
	var waiting_after: PackedInt32Array = PackedInt32Array()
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
	## count: int}]. Identical particles that travel the same way over the
	## same spot are counted; there and back are two drawings. A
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
	## Waiting marks per collector once this beat is over (spec 15.29).
	var waiting: PackedInt32Array = PackedInt32Array()
	## How a waiting Observer's marks went up to the end of this beat (spec
	## 15.29), so a still picture can show a mark that came and went:
	## collector index -> marks before the first wave, then after each wave,
	## with repeats in a row dropped ([0, 1, 0]). Only waiting Observers that
	## had a mark at some point are in it.
	var waiting_trail: Dictionary[int, PackedInt32Array] = {}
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
		beat.waiting_before = _waiting(session)
		beat.chaos_before = session.chaos
		if demo.pulse:
			beat.result = session.resolve_pulse()
			session.begin_plan()
		beat.delivered_after = _delivered(session)
		beat.waiting_after = _waiting(session)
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
	picture.waiting = beat.waiting_after.duplicate()
	picture.waiting_trail = _waiting_trail(beat.index)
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


## The static illustration of one resolved turn on its own (no demo, no
## beat): its particle part (segments, ghosts, ends, labels, emitted) from
## `result`'s event log, and `layout` as the operators it met. frame() fills
## the same parts the same way; the title's still picture (entry menu plan
## 2.4, item 6) is drawn from this. Pure.
static func frame_of(result: TurnResult, grid_size: Vector2i, layout: Array[Dictionary] = []) -> Frame:
	var picture: Frame = Frame.new()
	picture.layout = layout.duplicate(true)
	if result == null:
		return picture
	picture.pulsed = true
	_trace(result, picture, grid_size)
	return picture


## The whole demo as sentences for a screen reader: what is placed, what each
## operator does, what is collected and lost, where the gauge ends.
func describe() -> String:
	if beats.is_empty():
		return ""
	var sentences: PackedStringArray = PackedStringArray()
	for beat: Beat in beats:
		var parts: PackedStringArray = PackedStringArray()
		for action: Dictionary in beat.actions:
			parts.append(_action_sentence(action))
		if beat.result != null:
			parts.append_array(_result_sentences(beat))
			parts.append_array(_waiting_sentences(beat))
		if not parts.is_empty():
			var told: String = " ".join(parts)
			sentences.append(told if beats.size() == 1 else I18n.t("Pulse %d: %s") % [beat.index + 1, told])
	if entropy_enabled and demo.pulse and entropy != null:
		var chaos_template: String = I18n.t("Chaos goes from %d to %d percent, inside the %s zone of %d to %d.") if in_zone \
			else I18n.t("Chaos goes from %d to %d percent, outside the %s zone of %d to %d.")
		sentences.append(chaos_template % [
			roundi(entropy.chaos), roundi(chaos_end), Names.EQUILIBRIUM,
			roundi(entropy.equilibrium_min), roundi(entropy.equilibrium_max)])
		match outcome:
			GameTypes.OUTCOME_OVERLOAD:
				sentences.append(I18n.t("%s: chaos rules, and the level ends.") % I18n.t(Names.ENDING_OVERLORD))
			GameTypes.OUTCOME_STASIS:
				sentences.append(I18n.t("%s: the board is all order, and the level ends.") % I18n.t(Names.ENDING_BASIS))
	return " ".join(sentences)


## What stands under the gauge once a demo is over: "Chaos 50 to 59: inside
## the zone", else in the thermometer's words "... too hot" or "... too cold",
## with the end that was reached: "... too hot, Overlord". "" when the demo
## has no gauge or does not pulse.
func gauge_note() -> String:
	if not entropy_enabled or entropy == null or demo == null or not demo.pulse:
		return ""
	var verdict: String = I18n.t("inside the zone")
	if outcome == GameTypes.OUTCOME_OVERLOAD:
		verdict = I18n.t("too hot, %s") % Names.OVERLORD
	elif outcome == GameTypes.OUTCOME_STASIS:
		verdict = I18n.t("too cold, %s") % Names.BASIS
	elif chaos_end > entropy.equilibrium_max:
		verdict = I18n.t("too hot")
	elif chaos_end < entropy.equilibrium_min:
		verdict = I18n.t("too cold")
	return I18n.t("Chaos %d to %d: %s") % [roundi(entropy.chaos), roundi(chaos_end), verdict]


## The word shown next to an operator for one "operate" event, the same in
## the animation and in the still picture: "" for a pass and for a Divider
## that broke nothing (particles of density 1 or 2: it counts as acting, for
## combos, but only turns them, as a Kin does without a word), "9 at most: 3
## lost" when an Adder threw density away (the board's words), SHARED_WORD for
## an Echo that copied nothing (`result`: the turn the event belongs to, which
## knows what the Echo got), else KIND_WORDS ("merge", "copy", ...). In the
## active language.
static func operate_word(event: Dictionary, result: TurnResult = null) -> String:
	var kind: StringName = event["kind"]
	if kind == GameTypes.KIND_PASS:
		return ""
	var discarded: int = discarded_density(event)
	if discarded > 0:
		return I18n.t("%d at most: %d lost") % [GameTypes.MAX_DENSITY, discarded]
	var removed: Array = event.get("removed", [])
	if kind == GameTypes.KIND_FRAGMENT and removed.is_empty():
		return ""
	if kind == GameTypes.KIND_DUPLICATE and _shares_out(event, result):
		return I18n.t_noted(SHARED_WORD)
	if not KIND_WORDS.has(kind):
		return String(kind)
	return I18n.t(str(KIND_WORDS[kind]))


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

## Whether every particle that went into the "operate" event of an Echo was
## over density 1.
static func _shares_out(event: Dictionary, result: TurnResult) -> bool:
	var inputs: Array = event.get("inputs", [])
	if result == null or inputs.is_empty():
		return false
	# The last density each particle had before this event.
	var density_of: Dictionary[int, int] = {}
	for other: Dictionary in result.all_events():
		if is_same(other, event):
			break
		if other["t"] == &"spawn":
			density_of[int(other["id"])] = other["density"]
		elif other["t"] == &"operate":
			for snapshot: Dictionary in other["outputs"]:
				density_of[int(snapshot["id"])] = snapshot["density"]
	for id: int in inputs:
		if density_of.get(id, 1) <= 1:
			return false
	return true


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


## Frame.waiting_trail up to the end of beat `last`.
func _waiting_trail(last: int) -> Dictionary[int, PackedInt32Array]:
	var trails: Dictionary[int, PackedInt32Array] = {}
	if level == null or beats.is_empty():
		return trails
	for collector: LevelData.CollectorDef in level.collectors:
		if not collector.waiting:
			continue
		var index: int = collector.index
		var trail: PackedInt32Array = PackedInt32Array()
		var any_mark: bool = false
		for beat_index: int in range(0, mini(last, beats.size() - 1) + 1):
			var beat: Beat = beats[beat_index]
			if beat_index == 0 and index < beat.waiting_before.size():
				trail.append(beat.waiting_before[index])
			if index < beat.waiting_after.size():
				var marks: int = beat.waiting_after[index]
				if trail.is_empty() or trail[trail.size() - 1] != marks:
					trail.append(marks)
		for marks: int in trail:
			any_mark = any_mark or marks > 0
		if any_mark and trail.size() > 1:
			trails[index] = trail
	return trails


static func _waiting(session: GameSession) -> PackedInt32Array:
	var waiting: PackedInt32Array = PackedInt32Array()
	waiting.resize(session.grid.collectors.size())
	for index: int in waiting.size():
		waiting[index] = session.zone_waiting(index)
	return waiting


## The board's neutral wave-end sentences (spec 15.29, game_board.gd
## _waiting_line()) for every Observer whose marks changed on this beat:
## "O2 waits for you; it now asks for 3." / "You came back to O2; it now
## asks for 2."
func _waiting_sentences(beat: Beat) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	if level == null:
		return parts
	for collector: LevelData.CollectorDef in level.collectors:
		var index: int = collector.index
		if index >= beat.waiting_before.size() or index >= beat.waiting_after.size():
			continue
		var was: int = beat.waiting_before[index]
		var now: int = beat.waiting_after[index]
		if now > was:
			parts.append(I18n.t("%s waits for you; it now asks for %d.") % [Names.observer_tag(index), collector.required + now])
		elif now < was:
			parts.append(I18n.t("You came back to %s; it now asks for %d.") % [Names.observer_tag(index), collector.required + now])
	return parts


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
	var old_dir: Vector2i = _operator_at(before, cell).get("dir", FollowPlan.PLACE_DIR)
	return {"op": op, "cell": cell, "from": from, "type": type, "dir": dir, "layout": after,
		"taps": _cycle_taps(op, old_dir, dir)}


## THE TAP CYCLE: the taps a player makes for one shown action. A place is
## one tap and then the turns from facing right; a turn the taps from its old
## facing (R wraps, a tap does not: through up it clears and places again); a
## removal the taps until the cell is empty; a move is one drag (one mark).
static func _cycle_taps(op: String, old_dir: Vector2i, dir: Vector2i) -> int:
	match op:
		"place":
			return 1 + FollowPlan.cw_taps(FollowPlan.PLACE_DIR, dir)
		"rotate":
			return maxi(1, FollowPlan.cycle_taps(old_dir, dir))
		"remove":
			return maxi(1, FollowPlan.clear_taps(old_dir))
	return 1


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
					var label: Dictionary = _operate_label(event, result)
					if not label.is_empty():
						picture.labels.append(label)
				&"combo":
					var combo_pos: Vector2i = event["pos"]
					var combo_name: String = GameTypes.combo_title(event)
					var multiplier: int = event["multiplier"]
					picture.labels.append({
						"pos": combo_pos, "text": I18n.t("%s: points x%d") % [combo_name, multiplier], "kind": &"combo", "bad": false})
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
		# There and back over one cell are two ways, never one count.
		var ghost_key: String = "%s|%d|%d|%d|%s" % [at, type, density, state, leg["dir"]]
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
static func _operate_label(event: Dictionary, result: TurnResult) -> Dictionary:
	var kind: StringName = event["kind"]
	if kind == GameTypes.KIND_PASS:
		return {}
	var pos: Vector2i = event["pos"]
	return {"pos": pos, "text": operate_word(event, result), "kind": kind, "bad": discarded_density(event) > 0}


## Density an Adder threw away in this "operate" event (over the limit of 9).
static func discarded_density(event: Dictionary) -> int:
	var total: int = 0
	var actions: Array = event.get("actions", [])
	for action: Dictionary in actions:
		var lost: int = action.get("discarded", 0)
		total += lost
	return total


static func _where(pos: Vector2i) -> String:
	return I18n.t("row %d, column %d") % [pos.y + 1, pos.x + 1]


## "1 particle" / "3 particles".
static func _particles(count: int) -> String:
	return I18n.tn("%d particle", "%d particles", count) % count


static func _action_sentence(action: Dictionary) -> String:
	var op: String = action["op"]
	var cell: Vector2i = action["cell"]
	var op_type: int = action["type"]
	var dir: Vector2i = action["dir"]
	var op_name: String = GameTypes.op_name(op_type)
	match op:
		"place":
			# One whole sentence per English article, so a language can write
			# the start of the sentence its own way.
			var placed: String = I18n.t("An %s is placed on %s, facing %s.") if Names.article(op_type) == "an" else I18n.t("A %s is placed on %s, facing %s.")
			return placed % [Names.operator(op_type), _where(cell), GameTypes.dir_word(dir)]
		"rotate":
			return I18n.t("The %s on %s is turned to face %s.") % [op_name, _where(cell), GameTypes.dir_word(dir)]
		"move":
			return I18n.t("The %s is moved to %s.") % [op_name, _where(cell)]
	return I18n.t("The %s on %s is removed.") % [op_name, _where(cell)]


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
		entering.append(I18n.tn("%d %s particle", "%d %s particles", by_type[type]) % [by_type[type], GameTypes.particle_type_name(type)])
	if not entering.is_empty():
		parts.append(I18n.tn("%s enters the grid.", "%s enter the grid.", result.emitted_count) % I18n.join_list(entering))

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
			var combo_name: String = GameTypes.combo_title(event)
			var multiplier: int = event["multiplier"]
			parts.append(I18n.t("Combo %s: the wave scores times %d.") % [combo_name, multiplier])

	if result.collected_count > 0:
		var density_total: int = 0
		for event: Dictionary in result.events_of(&"collect"):
			var density: int = event["density"]
			density_total += density
		parts.append(I18n.tn("%d particle collected, worth %d in all.", "%d particles collected, worth %d in all.", result.collected_count) % [result.collected_count, density_total])
	var reasons: Dictionary[StringName, int] = {}
	for event: Dictionary in result.events_of(&"lost"):
		var reason: StringName = event["reason"]
		reasons[reason] = reasons.get(reason, 0) + 1
	for reason: StringName in reasons:
		var how: String = I18n.t("ran out of time")
		match reason:
			GameTypes.LOST_EXIT:
				how = I18n.t("left the grid")
			GameTypes.LOST_WALL:
				how = I18n.t("hit a %s") % Names.BARRIER
			GameTypes.LOST_REJECTED:
				how = I18n.t("entered an %s that does not accept that type") % Names.OBSERVER
		var lost_count: int = reasons[reason]
		parts.append(I18n.tn("%d particle lost: %s.", "%d particles lost: %s.", lost_count) % [lost_count, how])
	if result.collected_count == 0 and result.lost_count == 0 and result.emitted_count > 0:
		parts.append(I18n.t("Nothing reaches an %s.") % Names.OBSERVER)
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
		op_name = I18n.t("%s on %s") % [op_name, _where(op_pos)]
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
			return I18n.tn("The %s turns %d particle %s.", "The %s turns %d particles %s.", inputs.size()) % [
				op_name, inputs.size(), GameTypes.dir_word(facing)]
		GameTypes.KIND_MERGE:
			# "it" / "them" follows the number of particles sent on.
			var text: String = I18n.tn("The %s merges %s into %s and sends it %s.", "The %s merges %s into %s and sends them %s.", outputs.size()) % [
				op_name, _particles(inputs.size()), I18n.join_list(out_parts), GameTypes.dir_word(facing)]
			var discarded: int = discarded_density(event)
			if discarded > 0:
				text += " " + I18n.t("A particle holds at most %d, so %d is destroyed.") % [GameTypes.MAX_DENSITY, discarded]
			return text
		GameTypes.KIND_SHATTER, GameTypes.KIND_REFINE, GameTypes.KIND_COLLAPSE:
			var removed: Array = event["removed"]
			if not removed.is_empty() and not outputs.is_empty():
				return I18n.tn("The %s shatters %d small particle and leaves %s refined.", "The %s shatters %d small particles and leaves %s refined.", removed.size()) % [
					op_name, removed.size(), I18n.join_list(out_parts)]
			if not removed.is_empty():
				return I18n.tn("The %s shatters %d small particle.", "The %s shatters %d small particles.", removed.size()) % [op_name, removed.size()]
			if not outputs.is_empty():
				return I18n.t("The %s leaves %s refined.") % [op_name, I18n.join_list(out_parts)]
			# Nothing shattered and nothing left: not a real case.
			return I18n.t("The %s.") % op_name
		GameTypes.KIND_DUPLICATE:
			return I18n.tn("The %s turns %s into %d fast copy: %s.", "The %s turns %s into %d fast copies: %s.", outputs.size()) % [
				op_name, _particles(inputs.size()), outputs.size(), I18n.join_list(out_parts)]
		GameTypes.KIND_FRAGMENT:
			# Density 1 or 2 keeps its id: nothing breaks, the particle is turned.
			var removed_ids: Array = event["removed"]
			var pieces: PackedStringArray = PackedStringArray()
			for snapshot: Dictionary in outputs:
				var piece_id: int = snapshot["id"]
				if not inputs.has(piece_id):
					pieces.append("%s %d" % [GameTypes.particle_type_name(snapshot["type"]), snapshot["density"]])
			var whole: int = inputs.size() - removed_ids.size()
			if not removed_ids.is_empty():
				var into: String = I18n.tn("%d part", "%d parts", pieces.size()) % pieces.size()
				if whole <= 0:
					return I18n.t("The %s breaks %s into %s: %s.") % [op_name, _particles(removed_ids.size()), into, I18n.join_list(pieces)]
				# "it" / "them" follows the number of particles left whole.
				return I18n.tn("The %s breaks %s into %s: %s, and cannot break %d particle that small and only turns it %s.", "The %s breaks %s into %s: %s, and cannot break %d particles that small and only turns them %s.", whole) % [
					op_name, _particles(removed_ids.size()), into, I18n.join_list(pieces), whole, GameTypes.dir_word(facing)]
			if whole > 0:
				return I18n.tn("The %s cannot break %d particle that small and only turns it %s.", "The %s cannot break %d particles that small and only turns them %s.", whole) % [
					op_name, whole, GameTypes.dir_word(facing)]
			# Nothing broken and nothing whole: not a real case.
			return I18n.t("The %s.") % op_name
	return ""
