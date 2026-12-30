extends RefCounted
## Finds the PATTERN an attempt missed (spec 15.17): the combo or operator
## sequence that the best known play completes and this attempt never did (or
## did fewer times), for the "A pattern to try" block of the result screen.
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
## completes a sequence when it contains it, in order, without gaps, on the
## same wave: a sequence is one chain on one wave (the same operators on two
## waves are two patterns), and an ending's particles count only for their
## own wave (its `waves` split; an ending without one, or a pattern without a
## known wave, counts every particle). Combos are counted by id, whatever
## wave carries them; a combo names its wave only when every time the best
## known play triggers it the operation acts on particles of that one wave.
## The advice (change_text) compares a pattern with the attempt's chains of
## the wave it names, or with every chain when it names none. Candidates
## that tie on everything else are ordered by wave.
##
## A pattern is MISSED when, on at least one turn the attempt PLAYED, the
## best known play completed it more often than the attempt did. Counts,
## totals, `turns` and `points` all come from the played turns only, the same
## turns the fallbacks compare, so the block never cites a turn the player
## did not see.
## CHOICE: patterns the attempt never completed come first, then the ones it
## completed fewer times in total, then the most points, then combos before
## plain sequences, then the longer sequence, then the id. `points` is the
## turn score (without the end-of-level bonuses) the best known play made more
## than the attempt on the turns where it completed the pattern more often (at
## least the combo bonus for each missing combo): an estimate, said as "about".
##
## POINTS CAP: every kind's points are capped at the attempt's whole deficit
## (the best known play's final score minus the attempt's, end bonuses
## included) when that is positive, so "about N more points" is never more
## than the "Points behind the best play" row (AttemptAnalysis
## turn_gaps, whose sum is at least that deficit). A win below 3 stars always
## has a positive deficit (the best known play reaches 3 stars).
##
## A missed combo or sequence with 0 points (the attempt scored at least as
## well on its turns anyway) is passed over while one with points exists, and
## also when a fallback exists; it is only shown when nothing else is (then
## points is 0 and points_text ""). This happens only on a FAILURE: a failing
## attempt can outscore the best known play on the turns it played (level 22
## of 2026-12-02, now 61, with its Tide moved in front of the red Emitter
## already in wave 1 keeps all the Frequency, scores 6650 against the best
## known 6450, and ends past the Equilibrium zone) and still lose.
##
## FALLBACKS, only when no combo or sequence with points is missed (the
## attempt found every pattern but scored less with them), first match wins:
##   1. "perfect" (Perfect wave): on a turn the attempt played, the best known
##      play earned the perfect-turn bonus and the attempt did not. Points:
##      per such turn, the larger of the turn-score gap and the bonus (then
##      the cap above).
##   2. "value" (Bigger numbers): on a turn the attempt played, the best
##      known play collected more value (collected_points x multiplier).
##      Points: the summed value gap. Never offered while an Observer of the
##      attempt already has what it asks or more (zones_full(), exact rule
##      2026-12-17): more density would push it over.
##   3. the end-of-level bonuses of a win, the larger first: "efficiency"
##      (Fewer pieces: the best known play ends with more operators left
##      in stock, +UNUSED_OPERATOR_BONUS each) and "near_miss" (Chaos near an
##      edge: the best known play earns the near-miss bonus, the attempt did
##      not).
##      The old level 7 board's stored line earns it (Pressure, 7 x 7,
##      rebuilt by spec 15.38; tests/unit/test_missed_pattern.gd plays it as
##      _pressure_board()), so a 2-star win there reaches "near_miss".
## Within the first two the turns are every turn where it applies. These
## kinds have no operators: `sequence` is [] and `wave` is -1.
##
## LAST RESORT on a failure with no played-turn pattern and no fallback: a
## missed combo or sequence of the turns it never reached, with `unplayed`
## true, points 0, `turns` [] and an "ended too early" change (unplayed_text()).
## When there is none either: "balance" (Chaos in balance, balance_pattern())
## if the failure played every turn and ended the last one with chaos outside
## the Equilibrium zone where the best known play ends it inside: points 0,
## `turns` [the last turn], no operators. Nothing else picks it, so a result
## that had a pattern before keeps it.
##
## WHEN {} IS STILL POSSIBLE: a turn score is value + combo bonus + perfect
## bonus, and the level adds the two end bonuses on a win. An attempt with no
## missed combo (each one is worth at least its bonus) and no fallback is at
## least as good as the best known play in each of those parts, so a WIN
## below 3 stars always has a pattern with points. A failure always has the
## last resort unless it completed, on the turns it played, every pattern of
## the best known play and the best known play completes none on the turns
## after them. Such a failure played every turn (its turns match the best
## known play's patterns and scores), so it lost on a collector, a required
## combo or the final chaos: "balance" covers the chaos (old level 7 of
## 2026-11-17, a board since rebuilt: a later turn that keeps the turn-0
## layout, ties every turn and ends chaos outside the zone). {} is left only when it lost on something no pattern of the
## best known play shows (the mistake rows say why), such as an Observer that
## got too many (exact rule, 2026-12-17: two level 57 failures end so,
## tests/unit/test_missed_pattern.gd lists them).
##
## REPEATS: refer_to_mistake() rewrites a fallback whose advice is already a
## mistake row of the same result (AttemptAnalysis does this for "perfect",
## "efficiency", "near_miss" and "balance"), so the screen and the announcement do not
## say the same thing twice.
##
## RESULT ({} on a 3-star win, without a playable solution, or as above):
##   {kind: "combo" | "sequence" | "perfect" | "value" | "efficiency" |
##    "near_miss" | "balance", id: String (combo id, "" otherwise),
##    name: String ("Quantum Collapse", "Kin then Echo", "Perfect
##    wave", "Bigger numbers", "Fewer pieces", "Chaos near an edge", "Chaos
##    in balance"),
##    sequence: Array[int] (OpType, in order; [] for the fallbacks),
##    points: int, points_text: String ("about 120 more points", "" when 0),
##    wave: int (ParticleType of the wave that carries it, -1 unknown),
##    never: bool (the attempt never completed it), short: bool (it completed
##    it fewer times in total), turns: Array[int] (1-based turns where it
##    completed it less often; [] for the end bonuses and the last resort),
##    reference_count: int, attempt_count: int (for "perfect": perfect turns
##    among those played; for "efficiency": operators left in stock),
##    change: String (the kind of arrangement change, in plain words),
##    text: String (the whole block as one sentence, for screen readers),
##    optional unplayed: bool (the last resort), optional mistake: int
##    (1-based mistake row it repeats, set by refer_to_mistake())}
##
## NO SPOILERS: it names operator types, combo names and the particles' type
## and shape only, never a cell, a row, a column or a direction.
##
## WORDS (mobile audit 2026-12-22, rule G6), as in AttemptAnalysis: for the
## player a turn is a "wave", an operator a "piece", density "the number" a
## particle is worth and the best known play "the best play". "The wave that
## carries a pattern" is written "the Frequency square particles", so "wave"
## means one thing only. Whole sentences, never fragments joined.
##
## LANGUAGE (spec 15.22): every text (the fallback names, points_text, change,
## text) is written in the active language (I18n) when it is made; templates
## are translated before they are filled, so English output is unchanged.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const I18n := preload("res://src/systems/i18n.gd")

const KIND_COMBO: String = "combo"
const KIND_SEQUENCE: String = "sequence"
const KIND_PERFECT: String = "perfect"
const KIND_VALUE: String = "value"
const KIND_EFFICIENCY: String = "efficiency"
const KIND_NEAR_MISS: String = "near_miss"
const KIND_BALANCE: String = "balance"
## The kinds without operators, in their order of choice (see FALLBACKS).
const FALLBACK_KINDS: Array[String] = [KIND_PERFECT, KIND_VALUE, KIND_EFFICIENCY, KIND_NEAR_MISS, KIND_BALANCE]

const NAME_PERFECT: String = "Perfect wave"
const NAME_VALUE: String = "Bigger numbers"
const NAME_EFFICIENCY: String = "Fewer pieces"
const NAME_NEAR_MISS: String = "Chaos near an edge"
const NAME_BALANCE: String = "Chaos in balance"

## Small numbers in words (_number()); translated where they are used.
const NUMBER_WORDS: Array[String] = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]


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
	var cap: int = int(reference.get("score", 0)) - int(attempt.get("score", 0))
	var candidates: Array[Dictionary] = _candidates(reference, attempt_turns, true)
	# A combo or sequence whose turns the attempt scored at least as well on
	# would add no points: a fallback that would is the better advice.
	var scoring: Array[Dictionary] = []
	for candidate: Dictionary in candidates:
		if int(candidate["points"]) > 0:
			scoring.append(candidate)
	if scoring.is_empty():
		var fallback: Dictionary = fallback_pattern(reference, attempt, level.stock_of(GameTypes.OpType.ADDER) > 0)
		if not fallback.is_empty():
			return _finish(fallback, cap)
		if candidates.is_empty() and not bool(attempt.get("won", false)):
			# Last resort on a failure: a pattern of the turns it never reached.
			candidates = _candidates(reference, attempt_turns, false)
		if candidates.is_empty():
			# Every pattern and score of the played turns matched: what is left
			# is where the last turn left chaos.
			var balance: Dictionary = balance_pattern(level, reference, attempt)
			return {} if balance.is_empty() else _finish(balance, cap)
	else:
		candidates = scoring
	candidates.sort_custom(_ranks_before)
	var best: Dictionary = candidates[0]
	if bool(best.get("unplayed", false)):
		best["change"] = unplayed_text(best)
	else:
		# The advice names the pattern's wave, so it compares with that wave's
		# chains (every chain when no one wave carries it).
		best["change"] = change_text(best, _attempt_chains(attempt_turns, int(best.get("wave", -1))))
	return _finish(best, cap)


## Sets points (capped at `cap`, the attempt's whole deficit to the best known
## play, when that is positive), points_text and text.
static func _finish(pattern: Dictionary, cap: int) -> Dictionary:
	if cap > 0:
		pattern["points"] = mini(int(pattern["points"]), cap)
	var points: int = int(pattern["points"])
	pattern["points_text"] = I18n.tn("about %d more point", "about %d more points", points) % points if points > 0 else ""
	pattern["text"] = spoken(pattern)
	return pattern


## The missed combos and sequences of the attempt. `played`: compare only the
## turns the attempt has a record of (the counts, totals, turns and points all
## come from those turns). Otherwise only the turns it never played, as a
## pattern with no points and no turns (`unplayed` true): the level ended
## before them, so no number or turn of them is shown.
static func _candidates(reference: Dictionary, attempt_turns: Array, played: bool) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var turn_scores: Dictionary = reference["turn_scores"]
	for pattern_value: Variant in reference["patterns"]:
		var pattern: Dictionary = pattern_value
		var counts: Dictionary = pattern["counts"]
		var reference_total: int = 0
		var points: int = 0
		var missing_combos: int = 0
		var short_turns: Array[int] = []
		for turn_value: Variant in counts:
			var turn: int = int(turn_value)
			if _attempt_record(attempt_turns, turn).is_empty() == played:
				continue
			var reference_count: int = int(counts[turn_value])
			var attempt_count: int = _attempt_count(attempt_turns, turn, pattern)
			reference_total += reference_count
			if reference_count > attempt_count:
				points += maxi(0, int(turn_scores.get(turn, 0)) - _attempt_turn_score(attempt_turns, turn))
				missing_combos += reference_count - attempt_count
				short_turns.append(turn + 1)
		if short_turns.is_empty():
			continue
		short_turns.sort()
		var attempt_total: int = _attempt_total(attempt_turns, pattern)
		if String(pattern["kind"]) == KIND_COMBO:
			var combo: Dictionary = GameTypes.combo_by_id(StringName(pattern["id"]))
			points = maxi(points, int(combo.get("bonus", 0)) * missing_combos)
		var candidate: Dictionary = pattern.duplicate(true)
		candidate.erase("counts")
		candidate["points"] = points if played else 0
		candidate["never"] = attempt_total == 0
		candidate["short"] = attempt_total < reference_total if played else true
		candidate["turns"] = short_turns if played else [] as Array[int]
		candidate["reference_count"] = reference_total
		candidate["attempt_count"] = attempt_total
		if not played:
			candidate["unplayed"] = true
		candidates.append(candidate)
	return candidates


## `pattern` (a fallback) said as a pointer to mistake row `number` (1-based)
## that already gives the same advice: the change no longer repeats it, the
## name and points stay. Returns the same Dictionary.
static func refer_to_mistake(pattern: Dictionary, number: int) -> Dictionary:
	if pattern.is_empty() or number < 1:
		return pattern
	pattern["mistake"] = number
	pattern["change"] = I18n.t("Note %d above is this pattern: try that one first.") % number
	pattern["text"] = spoken(pattern)
	return pattern


## The "balance" pattern (Chaos in balance) of a FAILURE that played every
## turn and ended the last one with chaos outside the Equilibrium zone, where
## the best known play ends that turn inside it; {} otherwise. Points 0 (the
## score is not what it lost on), turns [the last turn], with its change.
static func balance_pattern(level: LevelData, reference: Dictionary, attempt: Dictionary) -> Dictionary:
	if level == null or bool(attempt.get("won", false)) or not bool(attempt.get("entropy_enabled", false)):
		return {}
	var attempt_turns: Array = attempt.get("turns", [])
	if attempt_turns.is_empty() or int(attempt.get("turns_played", 0)) < level.turns:
		return {}
	var last: Dictionary = attempt_turns[attempt_turns.size() - 1]
	if bool(last.get("in_equilibrium", true)):
		return {}
	var turn: int = int(last.get("turn", -1))
	var reference_last: Dictionary = _attempt_record(reference.get("turns", []), turn)
	if reference_last.is_empty() or not bool(reference_last.get("in_equilibrium", false)):
		return {}
	var chaos: float = float(last.get("chaos_after", attempt.get("chaos", GameTypes.DEFAULT_CHAOS_START)))
	var pattern: Dictionary = _fallback(KIND_BALANCE, I18n.t(NAME_BALANCE), 0, [turn + 1] as Array[int], 1, 0)
	pattern["change"] = balance_text(turn + 1, chaos > level.equilibrium_max, level.equilibrium_min, level.equilibrium_max)
	return pattern


## "End wave 4 with chaos inside the Equilibrium zone, from 30% to 70%. The
## best play does; this try ended above it."
static func balance_text(turn_number: int, above: bool, zone_min: float, zone_max: float) -> String:
	if above:
		return I18n.t("End wave %d with chaos inside the %s zone, from %d%% to %d%%. The best play does; this try ended above it.") % [
			turn_number, Names.EQUILIBRIUM, roundi(zone_min), roundi(zone_max)]
	return I18n.t("End wave %d with chaos inside the %s zone, from %d%% to %d%%. The best play does; this try ended below it.") % [
		turn_number, Names.EQUILIBRIUM, roundi(zone_min), roundi(zone_max)]


## The change of a pattern from the turns a failure never reached.
static func unplayed_text(pattern: Dictionary) -> String:
	return I18n.t("The level ended too early. Later the best play sends %s through %s. Keep the level going to get there.") % [
		particles_text(int(pattern.get("wave", -1))), sequence_words(pattern.get("sequence", []))]


## The first fallback (see FALLBACKS) of `attempt` against `reference`
## (reference_patterns()), with its `change` text but without points_text
## and text; {} when none applies. `kins`: the level gives a Kin.
static func fallback_pattern(reference: Dictionary, attempt: Dictionary, kins: bool = true) -> Dictionary:
	var reference_turns: Array = reference.get("turns", [])
	var attempt_turns: Array = attempt.get("turns", [])
	var perfect_turns: Array[int] = []
	var perfect_points: int = 0
	var value_turns: Array[int] = []
	var value_points: int = 0
	var reference_density: int = 0
	var attempt_density: int = 0
	var reasons: Array[String] = []
	var reference_perfect: int = 0
	var attempt_perfect: int = 0
	for reference_value: Variant in reference_turns:
		var reference_record: Dictionary = reference_value
		var turn: int = int(reference_record.get("turn", -1))
		var record: Dictionary = _attempt_record(attempt_turns, turn)
		if record.is_empty():
			continue
		if bool(reference_record.get("perfect", false)):
			reference_perfect += 1
		if bool(record.get("perfect", false)):
			attempt_perfect += 1
		if bool(reference_record.get("perfect", false)) and not bool(record.get("perfect", false)):
			perfect_turns.append(turn + 1)
			perfect_points += maxi(play_score(reference_record) - play_score(record), GameTypes.PERFECT_TURN_BONUS)
			if int(record.get("collected", 0)) == 0:
				_add_once(reasons, I18n.t("Nothing reached an %s.") % Names.OBSERVER)
			if int(record.get("lost", 0)) > 0:
				_add_once(reasons, I18n.t("Some particles were lost."))
			if _capped_units(record) > 0:
				_add_once(reasons, I18n.t("A %s was given more than %d.") % [Names.operator(GameTypes.OpType.ADDER), GameTypes.MAX_DENSITY])
			if not bool(record.get("in_equilibrium", true)):
				_add_once(reasons, I18n.t("Chaos ended outside the %s zone.") % Names.EQUILIBRIUM)
		var gap: int = _value(reference_record) - _value(record)
		if gap > 0:
			value_turns.append(turn + 1)
			value_points += gap
			reference_density += int(reference_record.get("collected_points", 0)) / GameTypes.POINTS_PER_DENSITY
			attempt_density += int(record.get("collected_points", 0)) / GameTypes.POINTS_PER_DENSITY
	if not perfect_turns.is_empty():
		var pattern: Dictionary = _fallback(KIND_PERFECT, I18n.t(NAME_PERFECT), perfect_points, perfect_turns, reference_perfect, attempt_perfect)
		pattern["change"] = perfect_text(perfect_turns, reasons, bool(attempt.get("entropy_enabled", true)), kins)
		return pattern
	if not value_turns.is_empty() and not zones_full(attempt):
		var pattern: Dictionary = _fallback(KIND_VALUE, I18n.t(NAME_VALUE), value_points, value_turns, reference_density, attempt_density)
		pattern["change"] = value_text(value_turns, reference_density, attempt_density, _value_advice(reference_turns, attempt_turns, value_turns))
		return pattern
	if not bool(attempt.get("won", false)):
		return {}
	var end_bonuses: Array[Dictionary] = []
	var extra: int = int(reference.get("operators_unused", 0)) - int(attempt.get("operators_unused", 0))
	if extra > 0:
		var efficiency: Dictionary = _fallback(KIND_EFFICIENCY, I18n.t(NAME_EFFICIENCY), extra * GameTypes.UNUSED_OPERATOR_BONUS, [],
				int(reference.get("operators_unused", 0)), int(attempt.get("operators_unused", 0)))
		efficiency["change"] = efficiency_text()
		end_bonuses.append(efficiency)
	var near_miss_gap: int = int(reference.get("near_miss_bonus", 0)) - int(attempt.get("near_miss_bonus", 0))
	if near_miss_gap > 0:
		var near_miss: Dictionary = _fallback(KIND_NEAR_MISS, I18n.t(NAME_NEAR_MISS), near_miss_gap, [], 1, 0)
		near_miss["change"] = near_miss_text()
		end_bonuses.append(near_miss)
	if end_bonuses.is_empty():
		return {}
	if end_bonuses.size() > 1 and int(end_bonuses[1]["points"]) > int(end_bonuses[0]["points"]):
		return end_bonuses[1]
	return end_bonuses[0]


## True when an Observer of `attempt` already has what it asks or more (exact
## rule, 2026-12-17: delivered >= need, from the record's "zones"; a record with
## no zones is false). "Bigger numbers" would push such an Observer over (or
## further over), so that advice is not given then.
static func zones_full(attempt: Dictionary) -> bool:
	var zones: Array = attempt.get("zones", [])
	for zone_value: Variant in zones:
		var zone: Dictionary = zone_value
		var required: int = int(zone.get("required", 0))
		var need: int = int(zone.get("need", required + int(zone.get("waiting", 0))))
		if int(zone.get("delivered", 0)) >= need:
			return true
	return false


## "Make wave 3 perfect. A wave is perfect when ... It earns 100 points. Some
## particles were lost." (perfect_rule(); `reasons` are whole sentences, why
## the wave was not perfect).
static func perfect_text(turns: Array, reasons: Array[String], entropy_on: bool, kins: bool = true) -> String:
	var parts: PackedStringArray = PackedStringArray([I18n.t("Make %s perfect.") % waves_text(turns), perfect_rule(entropy_on, kins)])
	return " ".join(parts + PackedStringArray(reasons))


## What makes a wave perfect, the whole rule of GameSession._simulate() (the
## note of the same kind in AttemptAnalysis says it in these words too).
## `chaos_counts`: on a level with a gauge. `kins`: the level gives a Kin;
## every level without a gauge does (test_missed_pattern).
static func perfect_rule(chaos_counts: bool, kins: bool) -> String:
	var kin: String = Names.operator(GameTypes.OpType.ADDER)
	if not chaos_counts:
		return I18n.t("A wave is perfect when something reaches an %s, no particle is lost and no %s is given more than %d. It earns %d points.") % [
			Names.OBSERVER, kin, GameTypes.MAX_DENSITY, GameTypes.PERFECT_TURN_BONUS]
	if not kins:
		return I18n.t("A wave is perfect when something reaches an %s, no particle is lost and chaos ends in the %s zone. It earns %d points.") % [
			Names.OBSERVER, Names.EQUILIBRIUM, GameTypes.PERFECT_TURN_BONUS]
	return I18n.t("A wave is perfect when something reaches an %s, no particle is lost, no %s is given more than %d and chaos ends in the %s zone. It earns %d points.") % [
		Names.OBSERVER, kin, GameTypes.MAX_DENSITY, Names.EQUILIBRIUM, GameTypes.PERFECT_TURN_BONUS]


## "On wave 3 the best play brings particles worth 18 to the Observers; this
## try brought 15. <advice>"
static func value_text(turns: Array, reference_density: int, attempt_density: int, advice: String) -> String:
	var text: String = I18n.t("On %s the best play brings particles worth %d to the %s; this try brought %d.") % [
		waves_text(turns), reference_density, Names.OBSERVERS, attempt_density]
	return text if advice.is_empty() else "%s %s" % [text, advice]


static func efficiency_text() -> String:
	return I18n.t("End with fewer pieces on the board, as the best play does. Each piece you keep in the tray earns %d points. Look for one that does not change where the particles go.") % GameTypes.UNUSED_OPERATOR_BONUS


## How the points for chaos near an edge of the zone are earned (the note of
## the same kind in AttemptAnalysis says it in these words too).
static func near_miss_text() -> String:
	return I18n.t("End the last wave with chaos inside the %s zone, at most %d from an edge. That earns %d points.") % [
		Names.EQUILIBRIUM, roundi(GameTypes.NEAR_MISS_MARGIN), GameTypes.NEAR_MISS_BONUS]


## A turn's score without the end-of-level bonuses (efficiency, near miss).
static func play_score(record: Dictionary) -> int:
	return int(record.get("score_gained", 0)) - int(record.get("efficiency_bonus", 0)) - int(record.get("near_miss_bonus", 0))


## The patterns of the level's best known play: {ok: bool, turn_scores:
## {turn: play_score()}, turns: its turn records (GameSession._record_turn()),
## operators_unused: int, score: int (its final score, end bonuses included),
## near_miss_bonus: int, patterns: [{kind, id, name,
## sequence: Array[int], wave: int, counts: {turn: count}}]} (combos first, in
## first-seen order, then chains).
static func reference_patterns(level: LevelData) -> Dictionary:
	var out: Dictionary = {"ok": false, "turn_scores": {}, "turns": [], "operators_unused": 0, "score": 0, "near_miss_bonus": 0, "patterns": []}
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
		turn_scores[turn] = result.score_gained - result.efficiency_bonus - result.near_miss_bonus
		var collected: Array[Dictionary] = _collected_chains(level, result)
		var event_waves: Array[int] = _combo_waves(level, result)
		var combo_index: int = -1
		for event: Dictionary in result.all_events():
			if StringName(event["t"]) != &"combo":
				continue
			combo_index += 1
			var combo_wave: int = event_waves[combo_index]
			var combo_id: String = String(event["id"])
			if not combos.has(combo_id):
				var combo: Dictionary = GameTypes.combo_by_id(StringName(combo_id))
				var sequence: Array[int] = []
				for op_type: Variant in combo.get("sequence", []):
					sequence.append(int(op_type))
				combos[combo_id] = {
					"kind": KIND_COMBO, "id": combo_id, "name": GameTypes.combo_name(StringName(combo_id)),
					"sequence": sequence, "wave": combo_wave, "counts": {},
				}
				combo_order.append(combo_id)
			# A combo that another wave also carries names no wave.
			if combo_wave != int(combos[combo_id]["wave"]):
				combos[combo_id]["wave"] = -1
			var combo_counts: Dictionary = combos[combo_id]["counts"]
			combo_counts[turn] = int(combo_counts.get(turn, 0)) + 1
		for entry: Dictionary in collected:
			var chain: Array[int] = entry["chain"]
			var key: String = "%s|%d" % [str(chain), int(entry["wave"])]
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
	var turns: Array = []
	for record: Dictionary in session.turn_records:
		turns.append(record.duplicate(true))
	out["turns"] = turns
	out["operators_unused"] = session.operators_unused()
	out["score"] = session.score
	out["near_miss_bonus"] = session.last_result.near_miss_bonus if session.last_result != null else 0
	out["patterns"] = patterns
	return out


## The plain-words change for `pattern` given every chain the attempt
## collected (Arrays of OpType ints). Never names a cell or a direction.
## Only a sequence says "on their way to an Observer": a combo fires where its
## last operator acts, and the best known play may shatter or lose those
## particles afterwards (level 62's Full Spectrum, then level 23's, ends in a
## shatter).
static func change_text(pattern: Dictionary, attempt_chains: Array) -> String:
	var sequence: Array = pattern.get("sequence", [])
	var is_combo: bool = String(pattern.get("kind", KIND_SEQUENCE)) == KIND_COMBO
	var stream: String = particles_text(int(pattern.get("wave", -1)))
	var steps: String = sequence_words(sequence)
	if not bool(pattern.get("never", true)) and not bool(pattern.get("short", true)):
		return I18n.t("Keep it going on %s: the best play sends %s through %s there too.") % [
			waves_text(pattern.get("turns", [])), stream, steps]
	if not bool(pattern.get("never", true)):
		return I18n.t("Do it more often: the best play sends %s through %s %s, this try %s.") % [
			stream, steps, _times(int(pattern.get("reference_count", 0))), _times(int(pattern.get("attempt_count", 0)))]
	var longest: int = 0
	for chain_value: Variant in attempt_chains:
		var chain: Array = chain_value
		longest = maxi(longest, chain.size())
		if chain.size() == sequence.size() and str(chain) != str(sequence) and _same_types(chain, sequence):
			return I18n.t("Same pieces, new order: send %s through %s, in that order.") % [stream, steps]
	for chain_value: Variant in attempt_chains:
		var chain: Array = chain_value
		var done: int = _done_prefix(chain, sequence)
		if done > 0 and done < sequence.size():
			return I18n.t("After the %s, send %s on through %s.") % [
				GameTypes.op_name(int(sequence[done - 1])), stream, sequence_words(sequence.slice(done))]
	if sequence.size() > 1 and longest < sequence.size():
		var size: int = sequence.size()
		if longest == 0 and is_combo:
			return I18n.tn("Send %s through %s piece: %s.", "Send %s through %s pieces: %s.", size) % [stream, _number(size), steps]
		if longest == 0:
			return I18n.tn("Send %s through %s piece on their way to an %s: %s.", "Send %s through %s pieces on their way to an %s: %s.", size) % [stream, _number(size), Names.OBSERVER, steps]
		return I18n.tn("Send %s through %s piece, not %s: %s.", "Send %s through %s pieces, not %s: %s.", size) % [stream, _number(size), _number(longest), steps]
	if is_combo:
		return I18n.t("Send %s through %s.") % [stream, steps]
	return I18n.t("Send %s through %s on their way to an %s.") % [stream, steps, Names.OBSERVER]


## The block as one sentence: "A pattern to try: Quantum Collapse,
## Echo then Tide, about 120 more points. <change>"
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
	return I18n.t("A pattern to try: %s. %s") % [", ".join(parts), String(pattern.get("change", ""))]


## "wave 3", "waves 2 and 3", "waves 1, 2 and 4" (1-based turn numbers).
static func waves_text(turns: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for turn: Variant in turns:
		parts.append(str(int(turn)))
	if parts.size() == 0:
		return ""
	if parts.size() == 1:
		return I18n.t("wave %d") % int(turns[0])
	return I18n.t("waves %s and %s") % [", ".join(parts.slice(0, parts.size() - 1)), parts[parts.size() - 1]]


## "Kin then Echo"; one operator: "Through a Kin".
static func sequence_name(sequence: Array) -> String:
	if sequence.size() == 1:
		return I18n.t("Through %s") % _with_article(int(sequence[0]))
	var text: String = ""
	for op_type: Variant in sequence:
		var name: String = GameTypes.op_name(int(op_type))
		text = name if text.is_empty() else I18n.t("%s then %s") % [text, name]
	return text


## "a Kin", "an Echo and then a Tide", "a Prism, a Kin and then a Tide".
static func sequence_words(sequence: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op_type: Variant in sequence:
		parts.append(_with_article(int(op_type)))
	if parts.size() <= 1:
		return "".join(parts)
	return I18n.t("%s and then %s") % [", ".join(parts.slice(0, parts.size() - 1)), parts[parts.size() - 1]]


## "the Frequency square particles" (type AND shape), "the particles" when the
## type is not known.
static func particles_text(particle_type: int) -> String:
	if not GameTypes.is_valid_particle_type(particle_type):
		return I18n.t("the particles")
	return I18n.t("the %s particles") % GameTypes.particle_phrase(particle_type)


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

## Collected particles of `result`: [{chain: Array[int], wave: int}], in event
## order. `wave` is the type of the source that emitted the particle's
## history (GameSession.operate_output_waves(), the same rule the attempt
## record uses); a debug spawn uses its type at spawn.
static func _collected_chains(level: LevelData, result: TurnResult) -> Array[Dictionary]:
	var wave_of: Dictionary = {}
	var chain_of: Dictionary = {}
	var out: Array[Dictionary] = []
	for event: Dictionary in result.all_events():
		match StringName(event["t"]):
			&"spawn":
				var spawn_id: int = event["id"]
				wave_of[spawn_id] = _source_wave(level, int(event.get("source_index", -1)), int(event["type"]))
				chain_of[spawn_id] = []
			&"operate":
				var new_waves: Dictionary = GameSession.operate_output_waves(event, wave_of, chain_of)
				wave_of.merge(new_waves)
				var outputs: Array = event["outputs"]
				for snapshot: Dictionary in outputs:
					var out_id: int = snapshot["id"]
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
				out.append({"chain": chain, "wave": int(wave_of.get(collect_id, -1))})
	return out


## The wave of each combo event of `result`, in event order: the wave of
## the particles that completed it, the way CascadeResolver.detect_combo()
## finds them (an input the operation acted on whose history plus the
## operator ends with the combo's sequence); other inputs of the same
## operation do not count. -1 when those come from different waves or none
## is known.
static func _combo_waves(level: LevelData, result: TurnResult) -> Array[int]:
	var wave_of: Dictionary = {}
	var chain_of: Dictionary = {}
	var last_operate: Dictionary = {}
	var out: Array[int] = []
	for event: Dictionary in result.all_events():
		match StringName(event["t"]):
			&"spawn":
				var spawn_id: int = event["id"]
				wave_of[spawn_id] = _source_wave(level, int(event.get("source_index", -1)), int(event["type"]))
				chain_of[spawn_id] = []
			&"operate":
				# Waves and histories of the inputs as they were before this operation.
				last_operate = {"op": int(event["op"]), "acted": [], "waves": {}, "chains": {}}
				for action_value: Variant in event.get("actions", []):
					if StringName((action_value as Dictionary).get("kind", &"")) == GameTypes.KIND_PASS:
						continue
					for input_id: Variant in (action_value as Dictionary).get("inputs", []):
						var id: int = int(input_id)
						if not (last_operate["acted"] as Array).has(id):
							(last_operate["acted"] as Array).append(id)
							last_operate["waves"][id] = wave_of.get(id, -1)
							last_operate["chains"][id] = chain_of.get(id, [])
				wave_of.merge(GameSession.operate_output_waves(event, wave_of, chain_of))
				for snapshot: Dictionary in event["outputs"]:
					var out_id: int = snapshot["id"]
					var history: Array = []
					for op_type: Variant in snapshot["chain"]:
						history.append(int(op_type))
					chain_of[out_id] = history
			&"combo":
				var sequence: Array = GameTypes.combo_by_id(StringName(event["id"])).get("sequence", [])
				var wave: int = -1
				var found: bool = false
				for id: int in last_operate.get("acted", []):
					var history: Array = (last_operate["chains"][id] as Array).duplicate()
					history.append(int(last_operate["op"]))
					if not _ends_with(history, sequence):
						continue
					var input_wave: int = int(last_operate["waves"][id])
					if not found:
						wave = input_wave
						found = true
					elif input_wave != wave:
						wave = -1
				out.append(wave)
	return out


## True when `history` ends with `suffix` (both Arrays of OpType ints).
static func _ends_with(history: Array, suffix: Array) -> bool:
	if suffix.is_empty() or suffix.size() > history.size():
		return false
	var offset: int = history.size() - suffix.size()
	for index: int in suffix.size():
		if int(history[offset + index]) != int(suffix[index]):
			return false
	return true


## The type of source `source_index`, or `fallback` without a valid source.
static func _source_wave(level: LevelData, source_index: int, fallback: int) -> int:
	if source_index >= 0 and source_index < level.sources.size():
		return level.sources[source_index].type
	return fallback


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
			count += _wave_count(ending, int(pattern.get("wave", -1)))
	return count


## How many particles of attempt `ending` were carried by wave `wave`: all
## of them (`count`) when the wave is unknown (-1) or the ending has no
## per-wave split (a record from before endings carried one). The split's
## keys may be ints or, after a JSON round trip, Strings.
static func _wave_count(ending: Dictionary, wave: int) -> int:
	var waves: Dictionary = ending.get("waves", {})
	if wave < 0 or waves.is_empty():
		return int(ending.get("count", 1))
	var count: int = 0
	for key: Variant in waves:
		if int(key) == wave:
			count += int(waves[key])
	return count


static func _attempt_turn_score(attempt_turns: Array, turn: int) -> int:
	var record: Dictionary = _attempt_record(attempt_turns, turn)
	return 0 if record.is_empty() else play_score(record)


## The attempt's record of `turn` (0-based), {} when it never played it.
static func _attempt_record(attempt_turns: Array, turn: int) -> Dictionary:
	for record_value: Variant in attempt_turns:
		var record: Dictionary = record_value
		if int(record.get("turn", -1)) == turn:
			return record
	return {}


## What a turn's collected particles are worth: collected_points x multiplier.
static func _value(record: Dictionary) -> int:
	return int(record.get("collected_points", 0)) * maxi(1, int(record.get("multiplier", 1)))


static func _fallback(kind: String, name: String, points: int, turns: Array[int], reference_count: int, attempt_count: int) -> Dictionary:
	return {
		"kind": kind, "id": "", "name": name, "sequence": [] as Array[int], "wave": -1,
		"points": points, "never": false, "short": false, "turns": turns.duplicate(),
		"reference_count": reference_count, "attempt_count": attempt_count,
	}


## One sentence on where the density went on `value_turns` (1-based), from
## the turn records only: a re-plan the attempt skipped, density cut off at
## the cap of 9, particles lost, or, when the best known play has an Adder
## on the board, merging. "" when none of these is known.
static func _value_advice(reference_turns: Array, attempt_turns: Array, value_turns: Array[int]) -> String:
	var skipped_replan: int = 0
	var more_capped: bool = false
	var more_lost: bool = false
	var reference_adder: bool = false
	for turn_number: int in value_turns:
		var turn: int = turn_number - 1
		var reference_record: Dictionary = _attempt_record(reference_turns, turn)
		var record: Dictionary = _attempt_record(attempt_turns, turn)
		if turn > 0:
			var reference_before: Dictionary = _attempt_record(reference_turns, turn - 1)
			var attempt_before: Dictionary = _attempt_record(attempt_turns, turn - 1)
			if str(reference_record.get("arrangement", [])) != str(reference_before.get("arrangement", [])) \
					and str(record.get("arrangement", [])) == str(attempt_before.get("arrangement", [])):
				if skipped_replan == 0:
					skipped_replan = turn_number
		if _capped_units(record) > _capped_units(reference_record):
			more_capped = true
		if int(record.get("lost", 0)) > int(reference_record.get("lost", 0)):
			more_lost = true
		for entry_value: Variant in reference_record.get("arrangement", []):
			var entry: Array = entry_value
			if not entry.is_empty() and int(entry[0]) == GameTypes.OpType.ADDER:
				reference_adder = true
	if skipped_replan > 0:
		return I18n.t("The best play moves its pieces before wave %d; this try did not.") % skipped_replan
	if more_capped:
		return I18n.t("A %s keeps at most %d: let fewer particles meet there.") % [Names.operator(GameTypes.OpType.ADDER), GameTypes.MAX_DENSITY]
	if more_lost:
		return I18n.t("Particles were lost on the way: bring every one of them home.")
	if reference_adder:
		return I18n.t("Let more particles of one type meet at %s before they are collected.") % _with_article(GameTypes.OpType.ADDER)
	return ""


static func _capped_units(record: Dictionary) -> int:
	var units: int = 0
	for cap_value: Variant in record.get("capped", []):
		units += int((cap_value as Dictionary).get("units", 0))
	return units


static func _add_once(list: Array[String], text: String) -> void:
	if not list.has(text):
		list.append(text)


## "a", "a and b", "a, b and c".
## Every distinct chain the attempt collected, as Arrays of ints; only those
## of wave `wave` when it is known (>= 0), so the advice compares the
## pattern with what this attempt did on the same wave.
static func _attempt_chains(attempt_turns: Array, wave: int = -1) -> Array:
	var chains: Array = []
	for record_value: Variant in attempt_turns:
		var record: Dictionary = record_value
		for ending_value: Variant in record.get("endings", []):
			var ending: Dictionary = ending_value
			if String(ending.get("end", "")) != "collect":
				continue
			if _wave_count(ending, wave) <= 0:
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
	var name_a: String = str(a["sequence"]) + String(a["id"])
	var name_b: String = str(b["sequence"]) + String(b["id"])
	if name_a == name_b:
		return int(a.get("wave", -1)) < int(b.get("wave", -1))
	return name_a < name_b


static func _with_article(op_type: int) -> String:
	return Names.with_article(op_type)


static func _number(value: int) -> String:
	return I18n.t(NUMBER_WORDS[value]) if value >= 0 and value < NUMBER_WORDS.size() else str(value)


static func _times(value: int) -> String:
	if value == 1:
		return I18n.t("once")
	if value == 2:
		return I18n.t("twice")
	return I18n.tn("%s time", "%s times", value) % _number(value)
