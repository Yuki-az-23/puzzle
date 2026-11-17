extends RefCounted
## Finds the PATTERN an attempt missed (spec 15.17): the combo or operator
## sequence that the best known play completes and this attempt never did (or
## did fewer times), for the "Pattern you missed" block of the result screen.
## Pure and deterministic: no scene tree, no autoloads, no GameEvents.
##
##     const MissedPattern := preload("res://src/systems/missed_pattern.gd")
##     var pattern: Dictionary = MissedPattern.find(level, session.get_attempt_record())
##     # AttemptAnalysis.analyse() puts the same Dictionary in result["pattern"].
##
## THE BEST KNOWN PLAY is the level's stored solution, simulated at run time
## (nothing about it is stored in the level files). Its collected particles
## give the patterns: every combo it triggers, and every operator history
## ("chain") of a collected particle. Each pattern is counted per turn and
## compared with the attempt's turn records (GameSession._record_turn():
## `combos` and the `endings` that end in "collect"). An attempt chain
## completes a sequence when it contains it, in order, without gaps.
##
## A pattern is MISSED when, on at least one turn, the best known play
## completed it more often than the attempt did.
## CHOICE: patterns the attempt never completed come first, then the ones it
## completed fewer times in total, then the most points, then combos before plain sequences, then the longer sequence, then
## the id. `points` is the score the best known play made more than the
## attempt on the turns where it completed the pattern more often (at least
## the combo bonus for each missing combo): an estimate, said as "about".
##
## RESULT ({} on a 3-star win, without a playable solution, or when the
## attempt completed every pattern of the best known play on every turn):
##   {kind: "combo" | "sequence", id: String (combo id, "" for a sequence),
##    name: String ("Quantum Collapse", "Adder then Multiplier"),
##    sequence: Array[int] (OpType, in order), points: int,
##    points_text: String ("about 120 more points", "" when 0),
##    wave: int (ParticleType of the wave that carries it, -1 unknown),
##    never: bool (the attempt never completed it), short: bool (it completed
##    it fewer times in total), turns: Array[int] (1-based turns where it
##    completed it less often), reference_count: int, attempt_count: int,
##    change: String (the kind of arrangement change, in plain words),
##    text: String (the whole block as one sentence, for screen readers)}
##
## NO SPOILERS: it names operator types, combo names and wave colours (with
## their shapes) only, never a cell or a direction.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")

const KIND_COMBO: String = "combo"
const KIND_SEQUENCE: String = "sequence"

const _NUMBER_WORDS: Array[String] = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]


## The missed pattern of `attempt` (GameSession.get_attempt_record()) on
## `level`. See the class description.
static func find(level: LevelData, attempt: Dictionary) -> Dictionary:
	if level == null or not level.is_valid():
		return {}
	if bool(attempt.get("won", false)) and int(attempt.get("stars", 0)) >= 3:
		return {}
	var reference: Dictionary = reference_patterns(level)
	if not bool(reference.get("ok", false)):
		return {}
	var attempt_turns: Array = attempt.get("turns", [])
	var candidates: Array[Dictionary] = []
	var patterns: Array = reference["patterns"]
	for pattern_value: Variant in patterns:
		var pattern: Dictionary = pattern_value
		var counts: Dictionary = pattern["counts"]
		var reference_total: int = 0
		var attempt_total: int = 0
		var points: int = 0
		var missing_combos: int = 0
		var turn_scores: Dictionary = reference["turn_scores"]
		var short_turns: Array[int] = []
		for turn_value: Variant in counts:
			var turn: int = int(turn_value)
			var reference_count: int = int(counts[turn_value])
			var attempt_count: int = _attempt_count(attempt_turns, turn, pattern)
			reference_total += reference_count
			if reference_count > attempt_count:
				var attempt_score: int = _attempt_turn_score(attempt_turns, turn)
				points += maxi(0, int(turn_scores.get(turn, 0)) - attempt_score)
				missing_combos += reference_count - attempt_count
				short_turns.append(turn + 1)
		attempt_total = _attempt_total(attempt_turns, pattern)
		if short_turns.is_empty():
			continue
		short_turns.sort()
		if String(pattern["kind"]) == KIND_COMBO:
			var combo: Dictionary = GameTypes.combo_by_id(StringName(pattern["id"]))
			points = maxi(points, int(combo.get("bonus", 0)) * missing_combos)
		var candidate: Dictionary = pattern.duplicate(true)
		candidate.erase("counts")
		candidate["points"] = points
		candidate["never"] = attempt_total == 0
		candidate["short"] = attempt_total < reference_total
		candidate["turns"] = short_turns
		candidate["reference_count"] = reference_total
		candidate["attempt_count"] = attempt_total
		candidates.append(candidate)
	if candidates.is_empty():
		return {}
	candidates.sort_custom(_ranks_before)
	var best: Dictionary = candidates[0]
	best["points_text"] = "about %d more points" % int(best["points"]) if int(best["points"]) > 0 else ""
	best["change"] = change_text(best, _attempt_chains(attempt_turns))
	best["text"] = spoken(best)
	return best


## The patterns of the level's best known play: {ok: bool, turn_scores:
## {turn: score}, patterns: [{kind, id, name, sequence: Array[int], wave: int,
## counts: {turn: count}}]} (combos first, in first-seen order, then chains).
static func reference_patterns(level: LevelData) -> Dictionary:
	var out: Dictionary = {"ok": false, "turn_scores": {}, "patterns": []}
	if level == null or not level.is_valid() or not level.has_solution:
		return out
	var session: GameSession = GameSession.create(level)
	if session == null:
		return out
	var combos: Dictionary = {}
	var combo_order: Array[String] = []
	var chains: Dictionary = {}
	var chain_order: Array[String] = []
	var turn_scores: Dictionary = {}
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		var turn: int = session.turn_index
		if not session.apply_actions(level.solution_actions(turn)):
			return out
		var result: TurnResult = session.resolve_pulse()
		if result == null:
			return out
		turn_scores[turn] = result.score_gained
		var collected: Array[Dictionary] = _collected_chains(level, result)
		for event: Dictionary in result.all_events():
			if StringName(event["t"]) != &"combo":
				continue
			var combo_id: String = String(event["id"])
			if not combos.has(combo_id):
				var combo: Dictionary = GameTypes.combo_by_id(StringName(combo_id))
				var sequence: Array[int] = []
				for op_type: Variant in combo.get("sequence", []):
					sequence.append(int(op_type))
				combos[combo_id] = {
					"kind": KIND_COMBO, "id": combo_id, "name": GameTypes.combo_name(StringName(combo_id)),
					"sequence": sequence, "wave": _wave_for(collected, sequence), "counts": {},
				}
				combo_order.append(combo_id)
			var combo_counts: Dictionary = combos[combo_id]["counts"]
			combo_counts[turn] = int(combo_counts.get(turn, 0)) + 1
		for entry: Dictionary in collected:
			var chain: Array[int] = entry["chain"]
			var key: String = str(chain)
			if not chains.has(key):
				chains[key] = {
					"kind": KIND_SEQUENCE, "id": "", "name": sequence_name(chain),
					"sequence": chain.duplicate(), "wave": int(entry["wave"]), "counts": {},
				}
				chain_order.append(key)
			var chain_counts: Dictionary = chains[key]["counts"]
			chain_counts[turn] = int(chain_counts.get(turn, 0)) + 1
	if session.outcome != GameTypes.OUTCOME_WIN:
		return out
	var patterns: Array = []
	for combo_id: String in combo_order:
		patterns.append(combos[combo_id])
	for key: String in chain_order:
		patterns.append(chains[key])
	out["ok"] = true
	out["turn_scores"] = turn_scores
	out["patterns"] = patterns
	return out


## The plain-words change for `pattern` given every chain the attempt
## collected (Arrays of OpType ints). Never names a cell or a direction.
static func change_text(pattern: Dictionary, attempt_chains: Array) -> String:
	var sequence: Array = pattern.get("sequence", [])
	var wave: String = wave_text(int(pattern.get("wave", -1)))
	var steps: String = sequence_words(sequence)
	if not bool(pattern.get("never", true)) and not bool(pattern.get("short", true)):
		return "Keep it going on %s: the best known play sends %s through %s there too, this attempt did not." % [
			turns_text(pattern.get("turns", [])), wave, steps]
	if not bool(pattern.get("never", true)):
		return "Do it more often: the best known play sends %s through %s %s, this attempt %s." % [
			wave, steps, _times(int(pattern.get("reference_count", 0))), _times(int(pattern.get("attempt_count", 0)))]
	var longest: int = 0
	for chain_value: Variant in attempt_chains:
		var chain: Array = chain_value
		longest = maxi(longest, chain.size())
		if chain.size() == sequence.size() and str(chain) != str(sequence) and _same_types(chain, sequence):
			return "Same operators, new order: let %s meet %s, in that order." % [wave, steps]
	for chain_value: Variant in attempt_chains:
		var chain: Array = chain_value
		var done: int = _done_prefix(chain, sequence)
		if done > 0 and done < sequence.size():
			return "After the %s, send %s on through %s." % [
				GameTypes.op_name(int(sequence[done - 1])), wave, sequence_words(sequence.slice(done))]
	if sequence.size() > 1 and longest < sequence.size():
		if longest == 0:
			return "Send %s through %s operators before it is collected: %s." % [wave, _number(sequence.size()), steps]
		return "Send %s through %s operators, not %s: %s." % [wave, _number(sequence.size()), _number(longest), steps]
	return "Send %s through %s before it is collected." % [wave, steps]


## The block as one sentence: "Pattern you missed: Quantum Collapse,
## Multiplier then Subtractor, about 120 more points. <change>"
static func spoken(pattern: Dictionary) -> String:
	if pattern.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	var name: String = String(pattern.get("name", ""))
	parts.append(name)
	if String(pattern.get("kind", "")) == KIND_COMBO:
		parts.append(sequence_name(pattern.get("sequence", [])))
	if not String(pattern.get("points_text", "")).is_empty():
		parts.append(String(pattern["points_text"]))
	return "Pattern you missed: %s. %s" % [", ".join(parts), String(pattern.get("change", ""))]


## "turn 3", "turns 2 and 3", "turns 1, 2 and 4" (1-based turn numbers).
static func turns_text(turns: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for turn: Variant in turns:
		parts.append(str(int(turn)))
	if parts.size() == 0:
		return ""
	if parts.size() == 1:
		return "turn %s" % parts[0]
	return "turns %s and %s" % [", ".join(parts.slice(0, parts.size() - 1)), parts[parts.size() - 1]]


## "Adder then Multiplier"; one operator: "Through an Adder".
static func sequence_name(sequence: Array) -> String:
	if sequence.size() == 1:
		return "Through %s" % _with_article(int(sequence[0]))
	var names: PackedStringArray = PackedStringArray()
	for op_type: Variant in sequence:
		names.append(GameTypes.op_name(int(op_type)))
	return " then ".join(names)


## "an Adder", "a Multiplier and then a Subtractor", "a Divider, an Adder and
## then a Subtractor".
static func sequence_words(sequence: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op_type: Variant in sequence:
		parts.append(_with_article(int(op_type)))
	if parts.size() <= 1:
		return "".join(parts)
	return "%s and then %s" % [", ".join(parts.slice(0, parts.size() - 1)), parts[parts.size() - 1]]


## "the Blue square wave" (colour AND shape), "the wave" when unknown.
static func wave_text(particle_type: int) -> String:
	if not GameTypes.is_valid_particle_type(particle_type):
		return "the wave"
	return "the %s %s wave" % [GameTypes.particle_type_name(particle_type),
		GameTypes.PARTICLE_SHAPE_NAMES[clampi(particle_type, 0, GameTypes.PARTICLE_SHAPE_NAMES.size() - 1)]]


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

## Collected particles of `result`: [{chain: Array[int], wave: int}], in event
## order. `wave` is the type of the source that emitted the particle (or its
## first ancestor); a debug spawn uses the particle's own type.
static func _collected_chains(level: LevelData, result: TurnResult) -> Array[Dictionary]:
	var source_of: Dictionary[int, int] = {}
	var type_of: Dictionary[int, int] = {}
	var chain_of: Dictionary[int, Array] = {}
	var out: Array[Dictionary] = []
	for event: Dictionary in result.all_events():
		match StringName(event["t"]):
			&"spawn":
				var spawn_id: int = event["id"]
				source_of[spawn_id] = int(event.get("source_index", -1))
				type_of[spawn_id] = int(event["type"])
				chain_of[spawn_id] = []
			&"operate":
				var outputs: Array = event["outputs"]
				for snapshot: Dictionary in outputs:
					var out_id: int = snapshot["id"]
					source_of[out_id] = int(snapshot.get("source_index", -1))
					type_of[out_id] = int(snapshot["type"])
					var history: Array = []
					for op_type: Variant in snapshot["chain"]:
						history.append(int(op_type))
					chain_of[out_id] = history
			&"collect":
				var collect_id: int = event["id"]
				var chain: Array[int] = []
				for op_type: Variant in chain_of.get(collect_id, []):
					chain.append(int(op_type))
				if chain.is_empty():
					continue
				var source_index: int = source_of.get(collect_id, -1)
				var wave: int = type_of.get(collect_id, -1)
				if source_index >= 0 and source_index < level.sources.size():
					wave = level.sources[source_index].type
				out.append({"chain": chain, "wave": wave})
	return out


## The wave of the first collected chain that contains `sequence` (-1 if none).
static func _wave_for(collected: Array[Dictionary], sequence: Array) -> int:
	for entry: Dictionary in collected:
		if _contains(entry["chain"], sequence):
			return int(entry["wave"])
	return -1


## How often the attempt completed `pattern` on `turn`.
static func _attempt_count(attempt_turns: Array, turn: int, pattern: Dictionary) -> int:
	for record_value: Variant in attempt_turns:
		var record: Dictionary = record_value
		if int(record.get("turn", -1)) == turn:
			return _record_count(record, pattern)
	return 0


static func _attempt_total(attempt_turns: Array, pattern: Dictionary) -> int:
	var total: int = 0
	for record_value: Variant in attempt_turns:
		total += _record_count(record_value, pattern)
	return total


static func _record_count(record: Dictionary, pattern: Dictionary) -> int:
	var count: int = 0
	if String(pattern["kind"]) == KIND_COMBO:
		for combo_value: Variant in record.get("combos", []):
			var combo: Dictionary = combo_value
			if String(combo.get("id", "")) == String(pattern["id"]):
				count += 1
		return count
	for ending_value: Variant in record.get("endings", []):
		var ending: Dictionary = ending_value
		if String(ending.get("end", "")) != "collect":
			continue
		if _contains(ending.get("chain", []), pattern["sequence"]):
			count += int(ending.get("count", 1))
	return count


static func _attempt_turn_score(attempt_turns: Array, turn: int) -> int:
	for record_value: Variant in attempt_turns:
		var record: Dictionary = record_value
		if int(record.get("turn", -1)) == turn:
			return int(record.get("score_gained", 0))
	return 0


## Every distinct chain the attempt collected, as Arrays of ints.
static func _attempt_chains(attempt_turns: Array) -> Array:
	var chains: Array = []
	for record_value: Variant in attempt_turns:
		var record: Dictionary = record_value
		for ending_value: Variant in record.get("endings", []):
			var ending: Dictionary = ending_value
			if String(ending.get("end", "")) != "collect":
				continue
			var chain: Array = []
			for op_type: Variant in ending.get("chain", []):
				chain.append(int(op_type))
			if not chains.has(chain):
				chains.append(chain)
	return chains


## True when `chain` holds `sequence` in order, without gaps.
static func _contains(chain: Array, sequence: Array) -> bool:
	if sequence.is_empty() or chain.size() < sequence.size():
		return false
	for offset: int in range(0, chain.size() - sequence.size() + 1):
		var matches: bool = true
		for i: int in sequence.size():
			if int(chain[offset + i]) != int(sequence[i]):
				matches = false
				break
		if matches:
			return true
	return false


## Length of the longest suffix of `chain` that is a prefix of `sequence`.
static func _done_prefix(chain: Array, sequence: Array) -> int:
	for length: int in range(mini(sequence.size(), chain.size()), 0, -1):
		var offset: int = chain.size() - length
		var matches: bool = true
		for i: int in length:
			if int(chain[offset + i]) != int(sequence[i]):
				matches = false
				break
		if matches:
			return length
	return 0


static func _same_types(a: Array, b: Array) -> bool:
	var sorted_a: Array = a.duplicate()
	var sorted_b: Array = b.duplicate()
	sorted_a.sort()
	sorted_b.sort()
	return sorted_a == sorted_b


static func _ranks_before(a: Dictionary, b: Dictionary) -> bool:
	if bool(a["never"]) != bool(b["never"]):
		return bool(a["never"])
	if bool(a["short"]) != bool(b["short"]):
		return bool(a["short"])
	if int(a["points"]) != int(b["points"]):
		return int(a["points"]) > int(b["points"])
	var combo_a: bool = String(a["kind"]) == KIND_COMBO
	var combo_b: bool = String(b["kind"]) == KIND_COMBO
	if combo_a != combo_b:
		return combo_a
	var size_a: int = (a["sequence"] as Array).size()
	var size_b: int = (b["sequence"] as Array).size()
	if size_a != size_b:
		return size_a > size_b
	return str(a["sequence"]) + String(a["id"]) < str(b["sequence"]) + String(b["id"])


static func _with_article(op_type: int) -> String:
	var name: String = GameTypes.op_name(op_type)
	return "%s %s" % ["an" if "AEIOU".contains(name.substr(0, 1)) else "a", name]


static func _number(value: int) -> String:
	return _NUMBER_WORDS[value] if value >= 0 and value < _NUMBER_WORDS.size() else str(value)


static func _times(value: int) -> String:
	if value == 1:
		return "once"
	if value == 2:
		return "twice"
	return "%s times" % _number(value)
