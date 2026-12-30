extends RefCounted
## Explains why an attempt did not get a full score (spec 15.11): turns a
## finished attempt into a ranked list of the concrete mistakes it made.
## Pure and deterministic: no scene tree, no autoloads, no GameEvents.
##
##     const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
##     var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
##     # or, from plain data:
##     var analysis: Dictionary = AttemptAnalysis.analyse(level, session.get_attempt_record())
##
## INPUT: GameSession.get_attempt_record() (its per-turn digests come from
## GameSession._record_turn()). analyse() also plays the level's stored
## solution headlessly as the "best known play": its per-turn scores, the
## combos it reaches, the operator types it uses and the stock it leaves.
## A note never blames what that play does as well: no "chaos ended far from an
## edge" where it ends far from one too, and none for a wave that leaves the
## zone where the same wave of it does, on the same side (2026-12-24).
##
## RESULT (plain data: Strings, ints, floats, bools, Arrays, Dictionaries; every
## cell is an [x, y] Array, so it can travel in navigate params):
##   full_score: bool        won with 3 stars; then `mistakes` is empty
##   won: bool, outcome: String, score: int, stars: int
##   star_line: String       the gap to the next star, one sentence; "" on a
##                           try that was not won (the notes say it all)
##   mistakes: Array[Dictionary]   the MAX_SHOWN most costly, ranked
##   more: int               mistakes left out of `mistakes`
##   more_text: String       "And 2 more smaller notes." ("" when more == 0)
##   total: int              every card there is (ONE CARD, below)
##   (a kind "too_many" row, exact rule 2026-12-17: an Observer got more than
##   it asks; it costs the win like "collector" and is said calmly)
##   turn_gaps: Array[{turn: int (1-based), score, best, gap}]  turns that
##                           scored less than the best known play
##   turn_gap_text: String   one sentence for them ("" when there are none)
##   markers: Array[{turn: int (1-based, 0 = every turn), cells: [[x, y]...],
##                   kind: String, title: String, text: String}]   for the
##                           board, from every mistake that has cells (not
##                           only the shown ones): `title` is written when
##                           the cell is tapped, `text` is what is heard
##   has_reference: bool     the stored solution could be played
##   pattern: Dictionary     the combo or operator sequence the best known play
##                           completes and this attempt missed, or else a
##                           perfect turn, denser particles or an end bonus,
##                           or on a failure the turns it never reached or
##                           chaos in balance
##                           (MissedPattern, src/systems/missed_pattern.gd);
##                           {} on 3 stars or when nothing was missed (never
##                           on a score-level win below 3 stars; always on a
##                           pieces-level win, see EXACT RULE). When one of `mistakes`
##                           already gives its advice (PATTERN_MISTAKE_KINDS)
##                           for every one of the pattern's turns, its change
##                           points to that row instead
##                           (`mistake`: the row's 1-based number).
##
## MISTAKE: {kind: String (KIND_*), turn: int (first turn, 1-based; 0 = the
## whole level), turns: Array[int], cells: Array (of [x, y]), place: String
## ("row 2, column 5", several joined, or ""), count: int, cost: int (estimated
## points), stars: int (1 when it cost the win), costs: StringName (what it
## cost: COST_WIN, COST_STAR, COST_POINTS or &""), title: String, brief:
## String, cost_text: String, what: String, try: String, note: String}
##
## WORDS (mobile audit 2026-12-22, rules G2 and G6; tests/unit/test_note_titles.gd
## holds the exact words of every kind). For someone who plays for the first
## time: "wave" for a turn, "piece" for an operator, the number a Kin was given
## for density, "the best play" for the stored solution.
##   title      ONE plain sentence, what happened where: "The Observer got 0
##              of 3." "Wave 2: 3 particles missed everything." Written on the
##              card. Never a row or a column. (A marker's `title` is the
##              board's own form of it: WHICH OBSERVER.)
##   brief      the title in few words, for one short line over the board (a
##              phone at a large font scale) once its cell was tapped: "It got
##              0 of 3." "Missed everything." (the title itself for a note with
##              no cell).
##   cost_text  a quiet line of its own: "This cost the win.", "This cost a
##              star.", "About 60 points."; "" on a try that was not won, where
##              points mean nothing.
##   what       the title as it is heard, with the place in numbers ("Where:
##              row 4, column 7.") and what an Observer takes.
##   try        the advice, on the back of the card. Names only pieces the
##              level gives.
##   note       "Last try. " and the title as it is heard: on the marked cell.
##
## WHICH OBSERVER (faults F23, M19: "Observer O2 got 22 of 19" and no "O2" to
## be seen). The board draws "O1" only where it is needed and has room. So a
## text names an Observer by what its reader can see (_who()):
##   the only one        "The Observer got 0 of 3."
##   ON_CARD             "One Observer got 0 of 3.": there is no board, and
##                       its number tells which one it is; "Observer O1 got
##                       ..." only where two ask for the same number
##                       (same_numbers())
##   ON_BOARD            "This Observer got 0 of 3.": the line stands there
##                       because that very Observer was tapped
##   HEARD               "Observer O1 got 0 of 3.", always the tag
## one_observer(), this_observer() and the_observers() ("The Observers got 0
## of 16 and 0 of 14", several at once) are the board's words too.
##
## Ranking: win-blocking first, then estimated cost, then turn, kind, cell; on
## a try that was not won "not perfect" comes last, since points mean nothing
## there and the losses say what happened.
##
## ONE CARD (mobile audit 2026-12-22): repeats of the same mistake on the same
## cell are merged ("Waves 1-3: ..."), and the page says every sentence once: a
## note whose title names no place is one card for all its places (_gather()).
## `markers` keep one entry per place, with the title of that place.
##
## EXACT RULE (first world, final review 2026-12-18): a won attempt has every
## Observer exact, so its lost streams are no mistakes (no loss rows). A try
## that ended before its last wave because an Observer got too many lists
## only the too_many rows as what cost the win (_ended_early()). A WIN below 3
## stars on a level that stars by pieces (1-10) names nothing at all: the
## result is empty_result() with won, stars, score and outcome filled, no star
## line (a 3-star win there is full_score with "Nothing to note." as on every
## level).
##
## WAITING OBSERVERS (spec 15.29): an Observer is short against its need
## (required + waiting marks). When the marks explain the whole shortfall, its
## advice (and its note on the board) says which of the player's own waves
## passed it by ("It waited on wave 1 and wave 2, so it asked for 2 more.
## ..."); never the solution's schedule.
##
## NO SPOILERS: the reference is used only for numbers (scores per turn,
## stock left) and for WHICH combos and operator types are reachable. Its
## placements, directions and cells never appear in the result: every cell in
## the result comes from the attempt itself or from the level's collectors.
##
## LANGUAGE (spec 15.22): every text of the result is written in the active
## language (I18n) when analyse() runs; the templates are translated before
## they are filled, so English output is unchanged.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const I18n := preload("res://src/systems/i18n.gd")

## At most this many mistakes are listed; the rest are counted in `more`.
const MAX_SHOWN: int = 6

const KIND_COLLECTOR: String = "collector"
const KIND_TOO_MANY: String = "too_many"
const KIND_REQUIRED: String = "required_combo"
const KIND_OVERLOAD: String = "overload"
const KIND_STASIS: String = "stasis"
const KIND_BALANCE: String = "balance"
const KIND_WALL: String = "wall"
const KIND_EXIT: String = "exit"
const KIND_REJECTED: String = "rejected"
const KIND_TIMEOUT: String = "timeout"
const KIND_CAP: String = "cap"
const KIND_HALF_COMBO: String = "half_combo"
const KIND_COMBO: String = "combo_missed"
const KIND_PERFECT: String = "perfect"
const KIND_NEAR_MISS: String = "near_miss"
const KIND_EFFICIENCY: String = "efficiency"
const KIND_UNUSED: String = "unused"

## What a note cost ("costs"): the win, a star, or points only ("" on a try
## that was not won for a note that did not cost the win).
const COST_WIN: StringName = &"win"
const COST_STAR: StringName = &"star"
const COST_POINTS: StringName = &"points"

## Where a text stands (WHICH OBSERVER in the header).
const ON_CARD: StringName = &"card"
const ON_BOARD: StringName = &"board"
const HEARD: StringName = &"heard"

## Every kind, in tie-break order (also the order of the pictogram legend).
const KINDS: Array[String] = [
	KIND_COLLECTOR, KIND_TOO_MANY, KIND_REQUIRED, KIND_OVERLOAD, KIND_STASIS, KIND_BALANCE,
	KIND_WALL, KIND_EXIT, KIND_REJECTED, KIND_TIMEOUT, KIND_CAP,
	KIND_HALF_COMBO, KIND_COMBO, KIND_PERFECT, KIND_NEAR_MISS,
	KIND_EFFICIENCY, KIND_UNUSED,
]

## The mistake kind that gives the same advice as a MissedPattern fallback
## kind; a pattern of such a kind points to that mistake row instead of
## repeating it (MissedPattern.refer_to_mistake()).
const PATTERN_MISTAKE_KINDS: Dictionary = {
	"perfect": KIND_PERFECT, "efficiency": KIND_EFFICIENCY, "near_miss": KIND_NEAR_MISS,
	"balance": KIND_BALANCE,
}


## Analyses a finished (or abandoned) session. See the class description.
static func analyse_session(session: GameSession) -> Dictionary:
	if session == null or session.level == null:
		return empty_result()
	return analyse(session.level, session.get_attempt_record())


## Analyses `attempt` (GameSession.get_attempt_record()) on `level`.
static func analyse(level: LevelData, attempt: Dictionary) -> Dictionary:
	var result: Dictionary = empty_result()
	if level == null or not level.is_valid():
		return result
	var won: bool = bool(attempt.get("won", false))
	var stars: int = int(attempt.get("stars", 0))
	var score: int = int(attempt.get("score", 0))
	result["won"] = won
	result["stars"] = stars
	result["score"] = score
	result["outcome"] = str(attempt.get("outcome", ""))
	result["star_line"] = star_line(won, stars, score, level.star_2, level.star_3)
	if won and stars >= 3:
		result["full_score"] = true
		result["star_line"] = I18n.t("Nothing to note.")
		return result
	if won and level.stars_by_pieces:
		# PIECES WINS (spec 15.41, final review R2): stars count pieces there
		# and the score is hidden, so a win below 3 stars names nothing: no
		# notes, markers, turn gaps or pattern, and no star line. The result
		# screen says the stars and "You used 3 pieces. The best is 2." itself.
		result["star_line"] = ""
		return result

	var reference: Dictionary = play_reference(level)
	var has_reference: bool = bool(reference.get("ok", false))
	result["has_reference"] = has_reference

	var items: Array[Dictionary] = []
	_find_win_blockers(level, attempt, items)
	_find_turn_mistakes(level, attempt, reference, items)
	_find_level_mistakes(level, attempt, reference, items)
	if won and has_reference:
		items = _not_in_the_best_play(level, reference, items)

	var places: Array[Dictionary] = _merge(items)
	var cards: Array[Dictionary] = _gather(places)
	var points_to_next: int = _points_to_next_star(won, stars, score, level.star_2, level.star_3)
	for list: Array[Dictionary] in [places, cards]:
		for item: Dictionary in list:
			_finish_text(level, item, won, points_to_next)
		list.sort_custom(_ranks_before)

	var shown: Array[Dictionary] = []
	for card: Dictionary in cards.slice(0, MAX_SHOWN):
		shown.append(_public(card))
	var markers: Array[Dictionary] = []
	for item: Dictionary in places:
		var cells: Array = item["cells"]
		if cells.is_empty():
			continue
		var marker_turns: Array = item["turns"]
		if marker_turns.is_empty():
			marker_turns = [0]
		for marker_turn: int in marker_turns:
			markers.append({
				"turn": marker_turn,
				"cells": cells.duplicate(true),
				"kind": item["kind"],
				"title": item["tapped"],
				"brief": item["brief"],
				"text": item["note"],
			})
	result["mistakes"] = shown
	result["total"] = cards.size()
	result["more"] = cards.size() - shown.size()
	if int(result["more"]) > 0:
		var more: int = int(result["more"])
		result["more_text"] = I18n.tn("And %s more smaller note.", "And %s more smaller notes.", more) % I18n.group_digits(more)
	result["markers"] = markers
	var gaps: Array[Dictionary] = _turn_gaps(attempt, reference)
	result["turn_gaps"] = gaps
	result["turn_gap_text"] = _turn_gap_text(gaps)
	var pattern: Dictionary = MissedPattern.find(level, attempt)
	var repeated_kind: String = str(PATTERN_MISTAKE_KINDS.get(str(pattern.get("kind", "")), ""))
	if not repeated_kind.is_empty():
		for i: int in shown.size():
			if str(shown[i].get("kind", "")) == repeated_kind and _covers_turns(shown[i], pattern):
				MissedPattern.refer_to_mistake(pattern, i + 1)
				break
	result["pattern"] = pattern
	return result


## True when the mistake row `item` names every turn of `pattern`, so the
## pattern may point at it instead of giving its own advice (a pattern that
## spans more turns, or other reasons, keeps its own text). A pattern without
## a turn list is covered by any row of its kind.
static func _covers_turns(item: Dictionary, pattern: Dictionary) -> bool:
	var row_turns: Array = item.get("turns", [])
	for turn: Variant in pattern.get("turns", []):
		if not row_turns.has(int(turn)):
			return false
	return true


## The result for "nothing to say" (also used for invalid input).
static func empty_result() -> Dictionary:
	return {
		"full_score": false, "won": false, "outcome": "", "score": 0, "stars": 0,
		"star_line": "", "mistakes": [], "more": 0, "more_text": "", "total": 0,
		"turn_gaps": [], "turn_gap_text": "", "markers": [], "has_reference": false,
		"pattern": {},
	}


## One sentence about the next star; "" on a try that was not won.
static func star_line(won: bool, stars: int, score: int, star_2: int, star_3: int) -> String:
	if not won:
		return ""
	if stars >= 3:
		return I18n.t("Nothing to note.")
	var target: int = star_2 if stars < 2 else star_3
	var next_star: int = 2 if stars < 2 else 3
	var gap: int = maxi(0, target - score)
	return I18n.tn("%s more point makes %d stars.", "%s more points make %d stars.", gap) % [I18n.group_digits(gap), next_star]


## Plays the level's stored solution in a fresh session. Returns {ok: bool,
## turns: the session's turn_records, attempt: its whole record
## (GameSession.get_attempt_record()), operators_unused: int, combo_ids:
## Array[String], types_used: Array[int], score: int}. ok is false when the
## level has no solution or it does not win.
static func play_reference(level: LevelData) -> Dictionary:
	var reference: Dictionary = {"ok": false, "turns": [], "operators_unused": 0, "combo_ids": [], "types_used": [], "score": 0}
	if level == null or not level.is_valid() or not level.has_solution:
		return reference
	var session: GameSession = GameSession.create(level)
	if session == null:
		return reference
	var guard: int = 0
	while not session.is_finished and guard <= GameTypes.MAX_TURNS:
		guard += 1
		if not session.apply_actions(level.solution_actions(session.turn_index)):
			return reference
		session.resolve_pulse()
	var types_used: Array[int] = []
	for record: Dictionary in session.turn_records:
		var arrangement: Array = record["arrangement"]
		for entry: Array in arrangement:
			var op_type: int = entry[0]
			if not types_used.has(op_type):
				types_used.append(op_type)
	types_used.sort()
	var combo_ids: Array[String] = []
	for combo_id: StringName in session.combo_ids_triggered:
		if not combo_ids.has(String(combo_id)):
			combo_ids.append(String(combo_id))
	reference["ok"] = session.outcome == GameTypes.OUTCOME_WIN
	reference["turns"] = session.turn_records
	reference["attempt"] = session.get_attempt_record()
	reference["operators_unused"] = session.operators_unused()
	reference["combo_ids"] = combo_ids
	reference["types_used"] = types_used
	reference["score"] = session.score
	reference["near_miss_bonus"] = session.last_result.near_miss_bonus if session.last_result != null else 0
	return reference


## "Wave 2", "Waves 1-3", "Waves 1-2 and 4": what a note's title begins with.
static func waves_heading(turns: Array) -> String:
	if turns.size() <= 1:
		return I18n.t("Wave %d") % (1 if turns.is_empty() else int(turns[0]))
	return I18n.t("Waves %s") % _ranges_text(turns)


## "1-3", "1, 3 and 5", "1-2 and 4" for turn numbers in any order.
static func _ranges_text(turns: Array) -> String:
	var sorted: Array = turns.duplicate()
	sorted.sort()
	var parts: PackedStringArray = PackedStringArray()
	var start: int = int(sorted[0])
	var last: int = start
	for i: int in range(1, sorted.size() + 1):
		var value: int = int(sorted[i]) if i < sorted.size() else -100
		if value == last + 1:
			last = value
			continue
		parts.append(str(start) if start == last else "%d-%d" % [start, last])
		start = value
		last = value
	return I18n.join_list(parts)


## "row 2, column 5" for an [x, y] cell (rows and columns count from 1).
static func cell_text(cell: Array) -> String:
	if cell.size() < 2:
		return ""
	return I18n.t("row %d, column %d") % [int(cell[1]) + 1, int(cell[0]) + 1]


# ----------------------------------------------------------------------------
# Finding mistakes. Every finder appends raw items:
#   {kind, key (merge key), turns: [int], cells: [[x, y]], count, cost, stars,
#    data: Dictionary (what the text needs)}
# ----------------------------------------------------------------------------

static func _item(kind: String, key: String, turn: int, cells: Array, count: int, cost: int, stars: int, data: Dictionary) -> Dictionary:
	return {
		"kind": kind, "key": "%s|%s" % [kind, key],
		"turns": [] if turn <= 0 else [turn], "cells": cells,
		"count": count, "cost": cost, "stars": stars, "data": data,
	}


## Mistakes that cost the win: collectors short, required combos, the chaos
## that ended the level. EARLY END (_ended_early(): an Observer went over
## before the last wave): only the too_many rows, since the waves that would
## have fed the short Observers, triggered a required combo or settled the
## chaos never came.
static func _find_win_blockers(level: LevelData, attempt: Dictionary, items: Array[Dictionary]) -> void:
	var won: bool = bool(attempt.get("won", false))
	if won:
		return
	var outcome: String = str(attempt.get("outcome", ""))
	var turns: Array = attempt.get("turns", [])
	var last_turn: int = turns.size()
	var early: bool = _ended_early(level, attempt)
	var chaos: float = float(attempt.get("chaos", GameTypes.DEFAULT_CHAOS_START))
	# Whether the chaos advice speaks of particles that missed (_chaos_advice()).
	var missed: bool = false
	for record: Dictionary in turns:
		missed = missed or int(record.get("lost", 0)) > 0
	if outcome == String(GameTypes.OUTCOME_OVERLOAD):
		items.append(_item(KIND_OVERLOAD, "", last_turn, [], 1, 0, 1, {"chaos": chaos, "limit": level.overload_threshold, "missed": missed}))
		return
	if outcome == String(GameTypes.OUTCOME_STASIS):
		items.append(_item(KIND_STASIS, "", last_turn, [], 1, 0, 1, {"chaos": chaos, "limit": level.stagnation_threshold}))
		return
	var zones: Array = attempt.get("zones", [])
	for zone: Dictionary in zones:
		var delivered: int = int(zone.get("delivered", 0))
		var required: int = int(zone.get("required", 0))
		# Its need (spec 15.29): required + waiting marks; a record from before
		# waiting Observers has no "need", which is the same as no marks.
		var waiting: int = int(zone.get("waiting", 0))
		var need: int = int(zone.get("need", required + waiting))
		var pos: Array = zone.get("pos", [0, 0])
		var index: int = int(zone.get("zone_index", 0))
		# Exact rule (2026-12-17): an Observer that got more than it asks also
		# costs the win; it is calm, never a "short" row.
		if delivered > need:
			items.append(_item(KIND_TOO_MANY, str(index), 0, [pos.duplicate()], delivered - need, 0, 1,
					{"delivered": delivered, "need": need, "zone_index": index}))
			continue
		if delivered == need or early:
			continue
		# Waves of the player's own attempt on which it gained a mark, only
		# when the marks explain the whole shortfall.
		var waited_on: Array[int] = []
		if waiting > 0 and need - delivered <= waiting:
			waited_on = _waves_marked(turns, index)
		# Combine with the losses: density of an accepted type lost anywhere.
		var lost_accepted: int = 0
		if index >= 0 and index < level.collectors.size():
			var accepts: Array[int] = level.collectors[index].accepts
			for record: Dictionary in turns:
				var losses: Array = record.get("losses", [])
				for loss: Dictionary in losses:
					if accepts.has(int(loss.get("type", -1))):
						lost_accepted += int(loss.get("density", 0))
		# And with the cap: density of an accepted type destroyed by a merge
		# over 9 (whether those merges cost the win: _cap_win_types()).
		var capped_accepted: int = 0
		if index >= 0 and index < level.collectors.size():
			capped_accepted = _capped_of_types(turns, level.collectors[index].accepts)
		items.append(_item(KIND_COLLECTOR, str(index), 0, [pos.duplicate()], need - delivered, 0, 1,
				{"delivered": delivered, "required": required, "need": need, "waiting": waiting,
				"waited_on": waited_on, "zone_index": index, "lost_accepted": lost_accepted,
				"capped_accepted": capped_accepted}))
	if early:
		return
	var triggered: Array = attempt.get("combo_ids", [])
	for combo_id: StringName in level.required_combos:
		if triggered.has(String(combo_id)):
			continue
		items.append(_item(KIND_REQUIRED, String(combo_id), 0, [], 1, 0, 1, {"combo": String(combo_id)}))
	# All turns played but chaos outside the band at the end: no win.
	if bool(attempt.get("entropy_enabled", false)) and last_turn > 0:
		var final_record: Dictionary = turns[last_turn - 1]
		if not bool(final_record.get("in_equilibrium", true)):
			var side: String = "above" if chaos > level.equilibrium_max else "below"
			items.append(_item(KIND_BALANCE, side + "|final", last_turn, [], 1, 0, 1, {"chaos": chaos, "side": side, "final": true, "missed": missed}))


## True when the best known play's turn `turn` (1-based) was perfect, or
## there is no best known play to compare with.
static func _reference_perfect(has_reference: bool, reference_turns: Array, turn: int) -> bool:
	if not has_reference:
		return true
	var index: int = turn - 1
	return index < reference_turns.size() and bool((reference_turns[index] as Dictionary).get("perfect", false))


## The side ("above" or "below") on which the best known play leaves the zone
## in turn `turn` (1-based); "" where it stays inside, or is not known.
static func _reference_side(level: LevelData, reference_turns: Array, turn: int) -> String:
	var index: int = turn - 1
	if index >= reference_turns.size():
		return ""
	var record: Dictionary = reference_turns[index]
	if bool(record.get("in_equilibrium", true)):
		return ""
	return "above" if float(record.get("chaos_after", 50.0)) > level.equilibrium_max else "below"


## True when `attempt` ended "incomplete" before its last wave: an Observer
## got too many (first world, the exact rule), so the later waves never came.
static func _ended_early(level: LevelData, attempt: Dictionary) -> bool:
	if bool(attempt.get("won", false)) or str(attempt.get("outcome", "")) != String(GameTypes.OUTCOME_INCOMPLETE):
		return false
	var turns: Array = attempt.get("turns", [])
	return int(attempt.get("turns_played", turns.size())) < level.turns


## The particle types accepted by an Observer that ended a played-out level
## short of its need (the level ended "incomplete" after its last wave); []
## otherwise, also after an early end (_ended_early()).
static func _short_types(level: LevelData, attempt: Dictionary) -> Array[int]:
	var types: Array[int] = []
	if bool(attempt.get("won", false)) or str(attempt.get("outcome", "")) != String(GameTypes.OUTCOME_INCOMPLETE):
		return types
	if _ended_early(level, attempt):
		return types
	var zones: Array = attempt.get("zones", [])
	for zone: Dictionary in zones:
		var required: int = int(zone.get("required", 0))
		var need: int = int(zone.get("need", required + int(zone.get("waiting", 0))))
		if int(zone.get("delivered", 0)) >= need:
			continue
		var index: int = int(zone.get("zone_index", 0))
		if index < 0 or index >= level.collectors.size():
			continue
		for accepted: int in level.collectors[index].accepts:
			if not types.has(accepted):
				types.append(accepted)
	return types


## The particle types whose merges over 9 cost the win: those of the short
## Observers, where all that was short could have come from what those merges
## destroyed and nothing else kept the try from being won; [] otherwise.
## `items`: the win blockers found so far (_find_win_blockers()).
static func _cap_win_types(level: LevelData, attempt: Dictionary, items: Array[Dictionary]) -> Array[int]:
	var none: Array[int] = []
	var short: Array[Dictionary] = []
	for item: Dictionary in items:
		if int(item["stars"]) <= 0:
			continue
		if str(item["kind"]) != KIND_COLLECTOR:
			return none
		short.append(item)
	# One loss fills one Observer only, so every group of short Observers must
	# find enough of the types it takes.
	for group: int in range(1, 1 << short.size()):
		var asked: int = 0
		var types: Array[int] = []
		for i: int in short.size():
			if group & (1 << i) == 0:
				continue
			var index: int = int((short[i]["data"] as Dictionary)["zone_index"])
			if index < 0 or index >= level.collectors.size():
				return none
			asked += int(short[i]["count"])
			for accepted: int in level.collectors[index].accepts:
				if not types.has(accepted):
					types.append(accepted)
		if asked > _capped_of_types(attempt.get("turns", []), types):
			return none
	return _short_types(level, attempt)


## Density of the particle types in `accepts` that merges over the cap of 9
## destroyed in `turns` (turn records). A record from before the type was
## kept has none and counts as 0.
static func _capped_of_types(turns: Array, accepts: Array[int]) -> int:
	var total: int = 0
	for record: Dictionary in turns:
		var capped: Array = record.get("capped", [])
		for cap: Dictionary in capped:
			if accepts.has(int(cap.get("type", -1))):
				total += int(cap.get("units", 0))
	return total


## The 1-based waves of `turns` (turn records) on which zone `index` gained
## the waiting marks it still holds at the end (spec 15.29). Marks shrink
## when the Observer is fed, so a wave whose mark was paid back later is not
## listed: a rise pushes the wave once per mark, a fall pops the latest ones,
## and the list ends as long as the zone's last mark count. Only the
## attempt's own records are read, never the stored solution.
static func _waves_marked(turns: Array, index: int) -> Array[int]:
	var waves: Array[int] = []
	var before: int = 0
	for record: Dictionary in turns:
		var after_list: Array = record.get("waiting_after", [])
		if index < 0 or index >= after_list.size():
			continue
		var after: int = int(after_list[index])
		var wave: int = int(record.get("turn", 0)) + 1
		for _rise: int in range(after - before):
			waves.append(wave)
		for _fall: int in range(before - after):
			if not waves.is_empty():
				waves.pop_back()
		before = after
	return waves


## Per-turn mistakes: losses, the cap, half-done combos, chaos, perfect turns.
## On a won attempt every Observer is exact, so a lost stream is no mistake
## (sending it in would make one over): no exit, wall, rejected or timeout
## row then; what the loss spoiled (a perfect turn, the chaos) keeps its row.
static func _find_turn_mistakes(level: LevelData, attempt: Dictionary, reference: Dictionary, items: Array[Dictionary]) -> void:
	var won: bool = bool(attempt.get("won", false))
	var has_reference: bool = bool(reference.get("ok", false))
	var reference_turns: Array = reference.get("turns", [])
	var combos_worth_finishing: Array[String] = _combos_worth_finishing(level, reference)
	var turns: Array = attempt.get("turns", [])
	var entropy_on: bool = bool(attempt.get("entropy_enabled", false))
	var win_types: Array[int] = _cap_win_types(level, attempt, items)
	for record: Dictionary in turns:
		var turn: int = int(record.get("turn", 0)) + 1
		var multiplier: int = maxi(1, int(record.get("multiplier", 1)))
		var collected_points: int = int(record.get("collected_points", 0))

		var losses: Array = [] if won else record.get("losses", [])
		for loss: Dictionary in losses:
			var reason: String = str(loss.get("reason", ""))
			var kind: String = KIND_EXIT
			match reason:
				"wall": kind = KIND_WALL
				"rejected": kind = KIND_REJECTED
				"timeout": kind = KIND_TIMEOUT
			var cell: Array = loss.get("cell", [0, 0])
			var count: int = int(loss.get("count", 1))
			var density: int = int(loss.get("density", count))
			var particle_type: int = int(loss.get("type", 0))
			var key: String = "%d,%d" % [int(cell[0]), int(cell[1])]
			if kind == KIND_REJECTED:
				key += "|%d" % particle_type
			items.append(_item(kind, key, turn, [cell.duplicate()], count,
					density * GameTypes.POINTS_PER_DENSITY * multiplier, 0,
					{"density": density, "types": [particle_type]}))

		# A merge over 9 cost the win only where the try could have been won
		# without it (_cap_win_types()); it then comes before the row of the
		# Observer that was short (it has a cost; the Observer's row has none).
		# One row per Kin and particle type (the key), so a row that cost
		# the win never counts density of a type nobody missed. The type is
		# the merged particle's: a Prism after the Kin may change it, which
		# this does not follow.
		# The cap is also what spoiled the perfect turn (GameSession) when
		# nothing else did: the first cap row of such a turn carries the
		# perfect bonus, like the chaos row below.
		var capped: Array = record.get("capped", [])
		var cap_units: int = 0
		for cap_value: Dictionary in capped:
			cap_units += int(cap_value.get("units", 0))
		var cap_only: bool = cap_units > 0 and not bool(record.get("perfect", false)) \
				and int(record.get("collected", 0)) > 0 and int(record.get("lost", 0)) == 0 \
				and bool(record.get("in_equilibrium", true)) and _reference_perfect(has_reference, reference_turns, turn)
		for cap: Dictionary in capped:
			var cap_cell: Array = cap.get("cell", [0, 0])
			var units: int = int(cap.get("units", 0))
			var cap_type: int = int(cap.get("type", -1))
			var cap_stars: int = 1 if win_types.has(cap_type) else 0
			var cap_cost: int = units * GameTypes.POINTS_PER_DENSITY * multiplier
			if cap_only:
				cap_cost += GameTypes.PERFECT_TURN_BONUS
				cap_only = false
			items.append(_item(KIND_CAP, "%d,%d|%d" % [int(cap_cell[0]), int(cap_cell[1]), cap_type], turn, [cap_cell.duplicate()],
					units, cap_cost, cap_stars, {"density": units, "merges": int(cap.get("merges", 0))}))

		var endings: Array = record.get("endings", [])
		for ending: Dictionary in endings:
			var chain: Array = ending.get("chain", [])
			var half: Dictionary = _half_combo(chain, combos_worth_finishing)
			if half.is_empty():
				continue
			var combo: Dictionary = GameTypes.combo_by_id(StringName(str(half["combo"])))
			var combo_multiplier: int = int(combo.get("multiplier", 1))
			var cost: int = int(combo.get("bonus", 0)) + collected_points * maxi(0, combo_multiplier - multiplier)
			var end_cell: Array = ending.get("cell", [0, 0])
			# A wave takes the highest multiplier of its combos, once.
			half["multiplies"] = combo_multiplier > multiplier
			items.append(_item(KIND_HALF_COMBO, "%s|%d,%d" % [str(half["combo"]), int(end_cell[0]), int(end_cell[1])],
					turn, [end_cell.duplicate()], int(ending.get("count", 1)), cost, 0, half))

		var in_band: bool = bool(record.get("in_equilibrium", true))
		var is_last: bool = turn == turns.size() and str(attempt.get("outcome", "")) != ""
		var chaos_after: float = float(record.get("chaos_after", 50.0))
		var side: String = "above" if chaos_after > level.equilibrium_max else "below"
		# Not where the best play leaves the zone on the same side too.
		if entropy_on and not in_band and not is_last and _reference_side(level, reference_turns, turn) != side:
			# The bonus is this row's only when chaos alone spoiled the turn.
			var only_chaos: bool = int(record.get("collected", 0)) > 0 and int(record.get("lost", 0)) == 0 and cap_units == 0
			items.append(_item(KIND_BALANCE, side, turn, [], 1,
					GameTypes.PERFECT_TURN_BONUS if only_chaos and _reference_perfect(has_reference, reference_turns, turn) else 0, 0,
					{"chaos": chaos_after, "side": side, "missed": int(record.get("lost", 0)) > 0}))

		if not bool(record.get("perfect", false)):
			if _reference_perfect(has_reference, reference_turns, turn):
				var why: String = ""
				if int(record.get("lost", 0)) > 0:
					why = "lost"
				elif int(record.get("collected", 0)) == 0:
					why = "nothing"
				if not why.is_empty():
					items.append(_item(KIND_PERFECT, why, turn, [], 1, GameTypes.PERFECT_TURN_BONUS, 0, {"why": why, "chaos_counts": entropy_on}))


## Whole-level mistakes: combos never triggered, end bonuses, unused operators.
static func _find_level_mistakes(level: LevelData, attempt: Dictionary, reference: Dictionary, items: Array[Dictionary]) -> void:
	var has_reference: bool = bool(reference.get("ok", false))
	var won: bool = bool(attempt.get("won", false))
	var triggered: Array = attempt.get("combo_ids", [])

	# Reachable combos never triggered (not required ones: those are win blockers,
	# and not ones a half-done entry already explains).
	var half_done: Array[String] = []
	for item: Dictionary in items:
		if str(item["kind"]) == KIND_HALF_COMBO:
			var data: Dictionary = item["data"]
			half_done.append(str(data["combo"]))
	var reachable: Array = reference.get("combo_ids", []) if has_reference else []
	for combo_id: Variant in reachable:
		var id_text: String = str(combo_id)
		if triggered.has(id_text) or half_done.has(id_text) or level.required_combos.has(StringName(id_text)):
			continue
		var combo: Dictionary = GameTypes.combo_by_id(StringName(id_text))
		items.append(_item(KIND_COMBO, id_text, 0, [], 1, int(combo.get("bonus", 0)), 0, {"combo": id_text}))

	# Only where the best play ends near an edge: elsewhere the bonus is out of
	# reach for the player as well.
	if won and bool(attempt.get("entropy_enabled", false)) and int(attempt.get("near_miss_bonus", 0)) == 0 \
			and (not has_reference or int(reference.get("near_miss_bonus", 0)) > 0):
		items.append(_item(KIND_NEAR_MISS, "", 0, [], 1, GameTypes.NEAR_MISS_BONUS, 0,
				{"chaos": float(attempt.get("chaos", 50.0))}))

	if won and has_reference:
		var extra: int = int(reference.get("operators_unused", 0)) - int(attempt.get("operators_unused", 0))
		if extra > 0:
			items.append(_item(KIND_EFFICIENCY, "", 0, [], extra, extra * GameTypes.UNUSED_OPERATOR_BONUS, 0, {}))

	if has_reference:
		var used: Array[int] = []
		var turns: Array = attempt.get("turns", [])
		for record: Dictionary in turns:
			var arrangement: Array = record.get("arrangement", [])
			for entry: Array in arrangement:
				var op_type: int = int(entry[0])
				if not used.has(op_type):
					used.append(op_type)
		var reference_types: Array = reference.get("types_used", [])
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			if level.stock_of(op_type) <= 0 or used.has(op_type) or not reference_types.has(op_type):
				continue
			items.append(_item(KIND_UNUSED, str(op_type), 0, [], level.stock_of(op_type), 0, 0, {"op": op_type}))


## `items` of a won try without what the best play does as well (the same
## thing in the same place and wave, at no lower a cost): it is judged by the
## same rules, and what it does itself cannot have cost a star.
static func _not_in_the_best_play(level: LevelData, reference: Dictionary, items: Array[Dictionary]) -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	_find_turn_mistakes(level, reference["attempt"], reference, own)
	_find_level_mistakes(level, reference["attempt"], reference, own)
	var known: Dictionary[String, int] = {}
	for item: Dictionary in own:
		known[_place_and_wave(item)] = int(item["cost"])
	return items.filter(func(item: Dictionary) -> bool:
		return int(item["cost"]) > int(known.get(_place_and_wave(item), -1)))


static func _place_and_wave(item: Dictionary) -> String:
	return "%s|%s" % [item["key"], item["turns"]]


## Combos a half-done chain is worth reporting for: every operator of the combo
## is in stock, and the combo is required or the best known play reaches it
## (without a reference: every combo the stock allows).
static func _combos_worth_finishing(level: LevelData, reference: Dictionary) -> Array[String]:
	var worth: Array[String] = []
	var has_reference: bool = bool(reference.get("ok", false))
	var reachable: Array = reference.get("combo_ids", [])
	for combo: Dictionary in GameTypes.COMBOS:
		var combo_id: StringName = combo["id"]
		var sequence: Array = combo["sequence"]
		var stocked: bool = true
		for op_type: int in sequence:
			if level.stock_of(op_type) <= 0:
				stocked = false
		if not stocked:
			continue
		if level.required_combos.has(combo_id) or not has_reference or reachable.has(String(combo_id)):
			worth.append(String(combo_id))
	return worth


## The combo `chain` (an operator history) came closest to finishing without
## finishing it: {combo: String, done: int, missing: int, next_op: int,
## chain: Array[int]}, or {} when it is not on the way to any combo in
## `worth`, or more than two operators short.
static func _half_combo(chain: Array, worth: Array[String]) -> Dictionary:
	var best: Dictionary = {}
	for combo: Dictionary in GameTypes.COMBOS:
		var combo_id: String = String(combo["id"])
		if not worth.has(combo_id):
			continue
		var sequence: Array = combo["sequence"]
		# Longest suffix of the chain that is a PROPER prefix of the sequence.
		for length: int in range(mini(sequence.size() - 1, chain.size()), 0, -1):
			var offset: int = chain.size() - length
			var matches: bool = true
			for i: int in length:
				if int(chain[offset + i]) != int(sequence[i]):
					matches = false
					break
			if not matches:
				continue
			var missing: int = sequence.size() - length
			if missing > 2:
				break
			var better: bool = best.is_empty() or missing < int(best["missing"]) \
					or (missing == int(best["missing"]) and int(combo["bonus"]) > int(best["bonus"]))
			if better:
				best = {
					"combo": combo_id, "done": length, "missing": missing,
					"next_op": int(sequence[length]), "bonus": int(combo["bonus"]),
					"chain": chain.slice(offset),
				}
			break
	return best


# ----------------------------------------------------------------------------
# Merging, text, ranking
# ----------------------------------------------------------------------------

## The cards of the page, from the items of _merge() (one per place): a title
## names no row and no column, so what happened in several places would stand
## there again and again ("Wave 3: 1 particle missed everything." twice). Such
## notes are ONE card, its waves, places, particles and cost together. A merge
## that cost the win stays apart from one that did not, and a combo from
## another.
static func _gather(places: Array[Dictionary]) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for place: Dictionary in places:
		var card: Dictionary = place.duplicate()
		var data: Dictionary = place["data"]
		match str(place["kind"]):
			KIND_EXIT, KIND_WALL, KIND_TIMEOUT:
				card["key"] = place["kind"]
			KIND_CAP:
				card["key"] = "%s|%d" % [KIND_CAP, int(place["stars"])]
			KIND_HALF_COMBO:
				card["key"] = "%s|%s|%d" % [KIND_HALF_COMBO, str(data["combo"]), int(data["missing"])]
		cards.append(card)
	return _merge(cards)


## Merges items with the same key: turns and cells joined, counts and costs
## summed.
static func _merge(items: Array[Dictionary]) -> Array[Dictionary]:
	var by_key: Dictionary[String, Dictionary] = {}
	var order: Array[String] = []
	for item: Dictionary in items:
		var key: String = item["key"]
		if not by_key.has(key):
			var copy: Dictionary = item.duplicate(true)
			by_key[key] = copy
			order.append(key)
			continue
		var merged: Dictionary = by_key[key]
		var turns: Array = merged["turns"]
		for turn: int in item["turns"]:
			if not turns.has(turn):
				turns.append(turn)
		turns.sort()
		var cells: Array = merged["cells"]
		for cell: Array in item["cells"]:
			if not cells.has(cell):
				cells.append(cell.duplicate())
		merged["count"] = int(merged["count"]) + int(item["count"])
		merged["cost"] = int(merged["cost"]) + int(item["cost"])
		merged["stars"] = maxi(int(merged["stars"]), int(item["stars"]))
		var data: Dictionary = merged["data"]
		var more: Dictionary = item["data"]
		if data.has("density"):
			data["density"] = int(data["density"]) + int(more.get("density", 0))
		if data.has("merges"):
			data["merges"] = int(data["merges"]) + int(more.get("merges", 0))
		if data.has("missed"):
			data["missed"] = bool(data["missed"]) or bool(more.get("missed", false))
		if data.has("multiplies"):
			# True only where it is true for every wave of the note.
			data["multiplies"] = bool(data["multiplies"]) and bool(more.get("multiplies", true))
		if data.has("types"):
			var types: Array = data["types"]
			for particle_type: int in more.get("types", []):
				if not types.has(particle_type):
					types.append(particle_type)
		if data.has("chaos") and more.has("chaos"):
			var side: String = str(data.get("side", "above"))
			var a: float = float(data["chaos"])
			var b: float = float(more["chaos"])
			data["chaos"] = maxf(a, b) if side == "above" else minf(a, b)
	var merged_items: Array[Dictionary] = []
	for key: String in order:
		merged_items.append(by_key[key])
	return merged_items


## Sorting: win blockers, then cost, then first turn, kind order, cell, key.
## On a try that was not won points mean nothing: there "not perfect" comes
## last, after the notes that say where the particles went.
static func _ranks_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["stars"]) != int(b["stars"]):
		return int(a["stars"]) > int(b["stars"])
	var last_a: bool = str(a["kind"]) == KIND_PERFECT and StringName(str(a["costs"])) == &""
	var last_b: bool = str(b["kind"]) == KIND_PERFECT and StringName(str(b["costs"])) == &""
	if last_a != last_b:
		return last_b
	if int(a["cost"]) != int(b["cost"]):
		return int(a["cost"]) > int(b["cost"])
	var turn_a: int = _first_turn(a)
	var turn_b: int = _first_turn(b)
	if turn_a != turn_b:
		return turn_a < turn_b
	var kind_a: int = KINDS.find(str(a["kind"]))
	var kind_b: int = KINDS.find(str(b["kind"]))
	if kind_a != kind_b:
		return kind_a < kind_b
	return str(a["key"]) < str(b["key"])


static func _first_turn(item: Dictionary) -> int:
	var turns: Array = item["turns"]
	return 0 if turns.is_empty() else int(turns[0])


## The mistake as the result lists it (no internal fields).
static func _public(item: Dictionary) -> Dictionary:
	return {
		"kind": item["kind"], "turn": _first_turn(item), "turns": (item["turns"] as Array).duplicate(),
		"cells": (item["cells"] as Array).duplicate(true),
		"place": item["place"], "count": item["count"], "cost": item["cost"],
		"stars": item["stars"], "costs": item["costs"], "cost_text": item["cost_text"], "title": item["title"],
		"brief": item["brief"], "what": item["what"], "try": item["try"], "note": item["note"],
	}


## Fills title, tapped (the title of a marker), brief, place, costs,
## cost_text, what, try and note (WORDS in the header).
static func _finish_text(level: LevelData, item: Dictionary, won: bool, points_to_next: int) -> void:
	var cells: Array = item["cells"]
	var data: Dictionary = item["data"]
	var title: String = _title_text(level, item, ON_CARD)
	var said: String = _title_text(level, item, HEARD)
	var where: PackedStringArray = PackedStringArray()
	for cell: Array in cells:
		where.append(cell_text(cell))
	var place: String = I18n.join_list(where)
	var heard: PackedStringArray = PackedStringArray([said])
	if not place.is_empty():
		heard.append(I18n.t("Where: %s.") % place)
	var note: String = I18n.t("Last try. %s") % said
	if str(item["kind"]) == KIND_COLLECTOR:
		var takes: String = _takes_only(level, int(data["zone_index"]))
		if not takes.is_empty():
			heard.append(takes)
		if not (data.get("waited_on", []) as Array).is_empty():
			note += " " + _waited_text(data)
	item["title"] = title
	item["tapped"] = _title_text(level, item, ON_BOARD)
	item["brief"] = title if cells.is_empty() else _brief_text(item)
	item["place"] = place
	item["what"] = " ".join(heard)
	item["try"] = _try_text(level, item)
	item["note"] = note
	item["costs"] = _costs(int(item["cost"]), int(item["stars"]), won, points_to_next)
	item["cost_text"] = _cost_text(item["costs"], int(item["cost"]))


## The note's title: one plain sentence, what happened where, for `place`
## (ON_CARD, ON_BOARD or HEARD).
static func _title_text(level: LevelData, item: Dictionary, place: StringName) -> String:
	var data: Dictionary = item["data"]
	var count: int = item["count"]
	var shown: String = I18n.group_digits(count)
	var wave: String = waves_heading(item["turns"])
	match str(item["kind"]):
		KIND_COLLECTOR:
			return short_text(_who(level, int(data["zone_index"]), place), int(data["delivered"]), int(data.get("need", data["required"])))
		KIND_TOO_MANY:
			return too_many_text(_who(level, int(data["zone_index"]), place), int(data["delivered"]), int(data["need"]))
		KIND_REQUIRED:
			return required_text(StringName(str(data["combo"])))
		KIND_OVERLOAD:
			return overload_text(wave, float(data["chaos"]), float(data["limit"]))
		KIND_STASIS:
			return stasis_text(wave, float(data["chaos"]), float(data["limit"]))
		KIND_BALANCE:
			var chaos: float = float(data["chaos"])
			if bool(data.get("final", false)):
				return chaos_end_text(chaos, level.equilibrium_min, level.equilibrium_max)
			if str(data["side"]) == "above":
				return I18n.t("%s: chaos rose to %s, above the %s zone.") % [wave, _percent(chaos), Names.EQUILIBRIUM]
			return I18n.t("%s: chaos fell to %s, below the %s zone.") % [wave, _percent(chaos), Names.EQUILIBRIUM]
		KIND_WALL:
			return I18n.tn("%s: %s particle hit a %s.", "%s: %s particles hit a %s.", count) % [wave, shown, Names.BARRIER]
		KIND_EXIT:
			return I18n.tn("%s: %s particle missed everything.", "%s: %s particles missed everything.", count) % [wave, shown]
		KIND_REJECTED:
			var who: String = _who(level, _zone_at(level, (item["cells"] as Array)[0]), place)
			# On the board "the Observer" is the one that was tapped.
			if who.is_empty() or place == ON_BOARD:
				return I18n.tn("%s: the %s turned away %s %s particle.", "%s: the %s turned away %s %s particles.", count) % [
					wave, Names.OBSERVER, shown, _type_names(data["types"])]
			if who == one_observer():
				return I18n.tn("%s: one %s turned away %s %s particle.", "%s: one %s turned away %s %s particles.", count) % [
					wave, Names.OBSERVER, shown, _type_names(data["types"])]
			return I18n.tn("%s: %s turned away %s %s particle.", "%s: %s turned away %s %s particles.", count) % [
				wave, who, shown, _type_names(data["types"])]
		KIND_TIMEOUT:
			return I18n.tn("%s: %s particle went round in a loop.", "%s: %s particles went round in a loop.", count) % [wave, shown]
		KIND_CAP:
			var kin: String = Names.operator(GameTypes.OpType.ADDER)
			# "Was given 11" is true of one merge only; `count` adds up all of
			# them (a record from before the merges were counted has 0).
			if int(data.get("merges", 0)) == 1:
				return I18n.tn("%s: a %s was given %d. It keeps %d; %d was lost.", "%s: a %s was given %d. It keeps %d; %d were lost.", count) % [
					wave, kin, GameTypes.MAX_DENSITY + count, GameTypes.MAX_DENSITY, count]
			return I18n.tn("%s: a %s was given more than %d. It keeps %d; %d was lost.", "%s: a %s was given more than %d. It keeps %d; %d were lost.", count) % [
				wave, kin, GameTypes.MAX_DENSITY, GameTypes.MAX_DENSITY, count]
		KIND_HALF_COMBO:
			var combo_name: String = GameTypes.combo_name(StringName(str(data["combo"])))
			if int(data["missing"]) == 1:
				return I18n.tn("%s: %s particle was one piece short of the combo %s.", "%s: %s particles were one piece short of the combo %s.", count) % [wave, shown, combo_name]
			return I18n.tn("%s: %s particle was two pieces short of the combo %s.", "%s: %s particles were two pieces short of the combo %s.", count) % [wave, shown, combo_name]
		KIND_COMBO:
			return I18n.t("The combo %s did not happen. The best play makes it.") % GameTypes.combo_name(StringName(str(data["combo"])))
		KIND_PERFECT:
			if str(data["why"]) == "lost":
				return I18n.t("%s: not perfect. Some particles were lost.") % wave
			return I18n.t("%s: not perfect. Nothing reached an %s.") % [wave, Names.OBSERVER]
		KIND_NEAR_MISS:
			return I18n.t("Chaos ended at %s, not near an edge of the %s zone.") % [_percent(float(data["chaos"])), Names.EQUILIBRIUM]
		KIND_EFFICIENCY:
			return I18n.tn("You ended with %s more piece on the board than the best play.", "You ended with %s more pieces on the board than the best play.", count) % shown
		KIND_UNUSED:
			return I18n.t("No %s stood on the board at a pulse. The best play uses it.") % Names.signed(int(data["op"]))
	return ""


## The title of a note that marks a cell, in few words (WORDS in the header).
static func _brief_text(item: Dictionary) -> String:
	var data: Dictionary = item["data"]
	match str(item["kind"]):
		KIND_COLLECTOR, KIND_TOO_MANY:
			return I18n.t("It got %d of %d.") % [int(data["delivered"]), int(data.get("need", data.get("required", 0)))]
		KIND_WALL:
			return I18n.t("Hit a %s.") % Names.BARRIER
		KIND_EXIT:
			return I18n.t("Missed everything.")
		KIND_REJECTED:
			return I18n.t("Not its type.")
		KIND_TIMEOUT:
			return I18n.t("Went in a loop.")
		KIND_CAP:
			return I18n.t("A %s keeps %d.") % [Names.operator(GameTypes.OpType.ADDER), GameTypes.MAX_DENSITY]
		KIND_HALF_COMBO:
			return I18n.t("One piece short.") if int(data["missing"]) == 1 else I18n.t("Two pieces short.")
	return str(item["title"])


## The advice of a note: what to do, in a sentence or two.
static func _try_text(level: LevelData, item: Dictionary) -> String:
	var data: Dictionary = item["data"]
	var count: int = item["count"]
	match str(item["kind"]):
		KIND_COLLECTOR:
			return _try_short(level, data, count)
		KIND_TOO_MANY:
			return I18n.fill_over(I18n.tn("Send one less.", "Send %d less.", count), [], count)
		KIND_REQUIRED, KIND_COMBO:
			return pass_text(StringName(str(data["combo"])))
		KIND_OVERLOAD:
			return chaos_advice(true, stocked(level), bool(data.get("missed", false)))
		KIND_STASIS:
			return chaos_advice(false, stocked(level), false)
		KIND_BALANCE:
			return chaos_advice(str(data["side"]) == "above", stocked(level), bool(data.get("missed", false)))
		KIND_WALL:
			return I18n.t("Place a piece on their way, or turn one, so they bend before the %s.") % Names.BARRIER
		KIND_EXIT:
			return I18n.t("Place a piece on their way, or turn one, so they bend before the edge.")
		KIND_REJECTED:
			return _try_rejected(level, item)
		KIND_TIMEOUT:
			return I18n.t("Give them a way out: turn one piece of the loop toward an %s.") % Names.OBSERVER
		KIND_CAP:
			return I18n.t("Let fewer particles meet there, or send some of them another way.")
		KIND_HALF_COMBO:
			var combo: Dictionary = GameTypes.combo_by_id(StringName(str(data["combo"])))
			var sequence: Array = combo.get("sequence", [])
			var next: String = _sequence_text(sequence.slice(int(data["done"])))
			var text: String = I18n.t("Put %s next on their way. That makes the combo: the wave's points x%d, and %d more.") % [
				next, int(combo.get("multiplier", 1)), int(combo.get("bonus", 0))]
			if not bool(data.get("multiplies", true)):
				text = I18n.t("Put %s next on their way. That makes the combo: %d points more.") % [next, int(combo.get("bonus", 0))]
			if int(data["next_op"]) == GameTypes.OpType.ADDER:
				# The article is in the template (the operator is always the same one).
				text += " " + I18n.t("A %s only counts when two or more particles of one type reach it together.") % Names.operator(GameTypes.OpType.ADDER)
			return text
		KIND_PERFECT:
			return MissedPattern.perfect_rule(bool(data.get("chaos_counts", false)), level.stock_of(GameTypes.OpType.ADDER) > 0)
		KIND_NEAR_MISS:
			return MissedPattern.near_miss_text()
		KIND_EFFICIENCY:
			return I18n.t("Each piece you keep in the tray earns %d points. Look for one that does not change where the particles go, and take it off.") % GameTypes.UNUSED_OPERATOR_BONUS
		KIND_UNUSED:
			return I18n.t("Put one on a stream, and look how the number in the %s changes.") % Names.OBSERVER
	return ""


## The advice for particles an Observer turned away: what it takes, then where
## each type goes: to an Observer that takes it, or, where none here does, the
## piece of this level that deals with it. (A way off the board is no help: a
## particle that leaves it heats the gauge just as much.)
static func _try_rejected(level: LevelData, item: Dictionary) -> String:
	var welcome: Array = []
	var homeless: Array = []
	for particle_type: int in (item["data"] as Dictionary)["types"]:
		var taken: bool = false
		for observer: LevelData.CollectorDef in level.collectors:
			taken = taken or observer.accepts.has(particle_type)
		(welcome if taken else homeless).append(particle_type)
	var lines: PackedStringArray = PackedStringArray()
	var takes: String = _takes_only(level, _zone_at(level, (item["cells"] as Array)[0]))
	if not takes.is_empty():
		lines.append(takes)
	if not welcome.is_empty():
		lines.append(I18n.t("Send %s particles to an %s that takes them.") % [_type_names(welcome), Names.OBSERVER])
	if not homeless.is_empty():
		lines.append(I18n.t("No %s on this board takes %s particles.") % [Names.OBSERVER, _type_names(homeless)])
		if level.stock_of(GameTypes.OpType.DIVIDER) > 0:
			lines.append(I18n.t("A %s can change their type.") % Names.signed(GameTypes.OpType.DIVIDER))
		elif level.stock_of(GameTypes.OpType.SUBTRACTOR) > 0:
			lines.append(I18n.t("A %s shatters 1s and 2s.") % Names.signed(GameTypes.OpType.SUBTRACTOR))
	return " ".join(lines)


## The advice for an Observer that got `count` too few.
static func _try_short(level: LevelData, data: Dictionary, count: int) -> String:
	if not (data.get("waited_on", []) as Array).is_empty():
		return _waited_text(data)
	var elsewhere: int = int(data.get("lost_accepted", 0))
	var capped: int = int(data.get("capped_accepted", 0))
	var kin: String = Names.operator(GameTypes.OpType.ADDER)
	# The larger of the two is named; the merges on a tie.
	if elsewhere > capped:
		return I18n.t("It needs %d more. Particles it takes, worth %d together, went elsewhere: the other notes show where.") % [count, elsewhere]
	if capped > 0:
		return I18n.tn("It needs %d more. A %s keeps at most %d, and %d was lost there: let fewer particles meet at one %s.", "It needs %d more. A %s keeps at most %d, and %d were lost there: let fewer particles meet at one %s.", capped) % [
			count, kin, GameTypes.MAX_DENSITY, capped, kin]
	var types: String = _accepted_names(level, int(data["zone_index"]))
	if types.is_empty():
		return I18n.t("It needs %d more: turn more particles toward it.") % count
	return I18n.t("It needs %d more: turn more %s particles toward it.") % [count, types]


## A waiting Observer whose marks explain the whole shortfall (spec 15.29).
static func _waited_text(data: Dictionary) -> String:
	var wave_names: PackedStringArray = PackedStringArray()
	for wave: Variant in data.get("waited_on", []):
		wave_names.append(I18n.t("wave %d") % int(wave))
	return I18n.t("It waited on %s, so it asked for %d more. Reach it in an earlier wave.") % [I18n.join_list(wave_names), int(data["waiting"])]


# ----------------------------------------------------------------------------
# Sentences the result screen says too (explain_failure() in
# src/menus/level_complete.gd, MissedPattern), so each has one wording
# ----------------------------------------------------------------------------

## "Observer O1": the piece and its tag; the piece alone for a cell with no
## Observer of the level (and for the level's only one).
static func observer_text(zone_index: int) -> String:
	return Names.OBSERVER if zone_index < 0 else "%s %s" % [Names.OBSERVER, Names.observer_tag(zone_index)]


## "One Observer", at the start of a sentence: one of several, without a tag.
static func one_observer() -> String:
	return I18n.t_noted("One %s (starts a sentence)") % Names.OBSERVER


## "This Observer", at the start of a sentence: the one that was just tapped,
## on a board with several.
static func this_observer() -> String:
	return I18n.t_noted("This %s (starts a sentence)") % Names.OBSERVER


## "The Observers got 0 of 16 and 0 of 14" (no full stop, like the board's
## clauses): several at once without their tags; `counts`: Arrays that end in
## what each got and what it asks.
static func the_observers(counts: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for count: Array in counts:
		parts.append(I18n.t("%d of %d") % count.slice(-2))
	return I18n.t("The %s got %s") % [Names.OBSERVERS, I18n.join_list(parts)]


## True when two of `numbers` (what each Observer of a level asks for) are the
## same, so that a number does not tell which one is meant.
static func same_numbers(numbers: Array[int]) -> bool:
	for i: int in numbers.size():
		if numbers.find(numbers[i], i + 1) >= 0:
			return true
	return false


## What a text at `place` calls the Observer `zone_index` of `level` (WHICH
## OBSERVER in the header); "" for the level's only one.
static func _who(level: LevelData, zone_index: int, place: StringName) -> String:
	if level.collectors.size() == 1:
		return ""
	if place == ON_BOARD:
		return this_observer()
	var numbers: Array[int] = []
	for collector: LevelData.CollectorDef in level.collectors:
		numbers.append(collector.required)
	return observer_text(zone_index) if place == HEARD or same_numbers(numbers) else one_observer()


## "One Observer got 0 of 3."; `who`: observer_text(), one_observer() or
## this_observer(), "" for the level's only one ("The Observer got ...").
static func short_text(who: String, delivered: int, need: int) -> String:
	if who.is_empty():
		return I18n.t("The %s got %d of %d.") % [Names.OBSERVER, delivered, need]
	return I18n.t("%s got %d of %d.") % [who, delivered, need]


## "One Observer got 5 of 4: one more than it asks." (the board's own catalog
## key, so translators see one wording); `who` as for short_text().
static func too_many_text(who: String, delivered: int, need: int) -> String:
	var over: int = delivered - need
	if who.is_empty():
		return I18n.fill_over(
			I18n.tn("The %s got %d of %d: one more than it asks.", "The %s got %d of %d: %d more than it asks.", over),
			[Names.OBSERVER, delivered, need], over)
	return I18n.fill_over(
		I18n.tn("%s got %d of %d: one more than it asks", "%s got %d of %d: %d more than it asks", over),
		[who, delivered, need], over) + "."


static func required_text(combo_id: StringName) -> String:
	return I18n.t("This level needs the combo %s. It did not happen.") % GameTypes.combo_name(combo_id)


## "One particle has to pass Kin [+] then Tide [-], in that order."
static func pass_text(combo_id: StringName) -> String:
	return I18n.t("One particle has to pass %s, in that order.") % _sequence_text(GameTypes.combo_by_id(combo_id).get("sequence", []))


static func overload_text(wave: String, chaos: float, limit: float) -> String:
	return I18n.t("%s: chaos rose to %s. The level ends at %s.") % [wave, _percent(chaos), _percent(limit)]


static func stasis_text(wave: String, chaos: float, limit: float) -> String:
	return I18n.t("%s: chaos fell to %s. The level ends at %s.") % [wave, _percent(chaos), _percent(limit)]


## The last wave ended outside the zone, on either side.
static func chaos_end_text(chaos: float, zone_min: float, zone_max: float) -> String:
	return I18n.t("Chaos ended at %s. To win it must be from %s to %s.") % [_percent(chaos), _percent(zone_min), _percent(zone_max)]


## What to do about chaos that is too high (or too low), naming only the
## pieces of `ops` (OpType): Echoes and Prisms raise it, Kins and Tides lower
## it. `missed`: particles were lost, which raises it too.
static func chaos_advice(too_high: bool, ops: Array[int], missed: bool) -> String:
	var raising: String = _plural_names(ops, [GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER])
	var lowering: String = _plural_names(ops, [GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR])
	var parts: PackedStringArray = PackedStringArray()
	if too_high:
		if missed:
			parts.append(I18n.t("Let fewer particles miss."))
		if not raising.is_empty() and not lowering.is_empty():
			parts.append(I18n.t("%s raise chaos; %s lower it.") % [raising, lowering])
		elif not lowering.is_empty():
			parts.append(I18n.t("%s lower chaos.") % lowering)
		elif not raising.is_empty():
			parts.append(I18n.t("%s raise chaos.") % raising)
	elif not lowering.is_empty():
		parts.append(I18n.t("Use fewer %s: they lower chaos.") % lowering)
		if not raising.is_empty():
			parts.append(I18n.t("%s raise chaos.") % raising)
	elif not raising.is_empty():
		parts.append(I18n.t("Use more %s: they raise chaos.") % raising)
	return " ".join(parts)


## The operator types the level gives, in the tray's order.
static func stocked(level: LevelData) -> Array[int]:
	var ops: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if level.stock_of(op_type) > 0:
			ops.append(op_type)
	return ops


## "Echoes [*] and Prisms [/]": the plurals of `wanted` that are in `ops`.
static func _plural_names(ops: Array[int], wanted: Array[int]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for op_type: int in wanted:
		if ops.has(op_type):
			names.append(Names.signed_plural(op_type))
	return "" if names.is_empty() else I18n.join_list(names)


## What a note cost (COST_*). Points only on a win: on a try that was not won
## they earn nothing.
static func _costs(cost: int, stars: int, won: bool, points_to_next: int) -> StringName:
	if stars > 0:
		return COST_WIN
	if cost <= 0 or not won:
		return &""
	return COST_STAR if points_to_next > 0 and cost >= points_to_next else COST_POINTS


## The quiet line under a title that says so.
static func _cost_text(costs: StringName, cost: int) -> String:
	match costs:
		COST_WIN:
			return I18n.t("This cost the win.")
		COST_STAR:
			return I18n.t("This cost a star.")
		COST_POINTS:
			return I18n.tn("About %s point.", "About %s points.", cost) % I18n.group_digits(cost)
	return ""


static func _points_to_next_star(won: bool, stars: int, score: int, star_2: int, star_3: int) -> int:
	if not won or stars >= 3:
		return 0
	return maxi(0, (star_2 if stars < 2 else star_3) - score)


static func _turn_gaps(attempt: Dictionary, reference: Dictionary) -> Array[Dictionary]:
	var gaps: Array[Dictionary] = []
	if not bool(reference.get("ok", false)):
		return gaps
	var reference_turns: Array = reference.get("turns", [])
	var turns: Array = attempt.get("turns", [])
	for index: int in reference_turns.size():
		var best: int = int((reference_turns[index] as Dictionary).get("score_gained", 0))
		var played: bool = index < turns.size()
		var scored: int = int((turns[index] as Dictionary).get("score_gained", 0)) if played else 0
		if best > scored:
			gaps.append({"turn": index + 1, "score": scored, "best": best, "gap": best - scored, "played": played})
	return gaps


static func _turn_gap_text(gaps: Array[Dictionary]) -> String:
	if gaps.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	var not_played: Array = []
	for gap: Dictionary in gaps:
		if bool(gap.get("played", true)):
			parts.append(I18n.t("%s on wave %d") % [I18n.group_digits(int(gap["gap"])), int(gap["turn"])])
		else:
			not_played.append(int(gap["turn"]))
	var text: String = ""
	if not parts.is_empty():
		text = I18n.t("Points behind the best play: %s.") % I18n.join_list(parts)
	if not not_played.is_empty():
		var sentence: String = I18n.t("Wave %d was never played.") % int(not_played[0]) if not_played.size() == 1 \
				else I18n.t("Waves %s were never played.") % _ranges_text(not_played)
		text = sentence if text.is_empty() else "%s %s" % [text, sentence]
	return text


# ----------------------------------------------------------------------------
# Small text helpers
# ----------------------------------------------------------------------------

static func _percent(value: float) -> String:
	return "%d%%" % roundi(value)


static func _op_text(op_type: int) -> String:
	return Names.signed(op_type)


static func _sequence_text(sequence: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op_type: Variant in sequence:
		parts.append(_op_text(int(op_type)))
	if parts.size() <= 1:
		return "".join(parts)
	return I18n.t("%s then %s") % [", ".join(parts.slice(0, parts.size() - 1)), parts[parts.size() - 1]]


## "Amplitude circle and Frequency square": name AND shape, never the name
## alone.
static func _type_names(types: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var sorted: Array = types.duplicate()
	sorted.sort()
	for particle_type: Variant in sorted:
		var type_index: int = int(particle_type)
		parts.append(GameTypes.particle_phrase(type_index))
	return I18n.join_list(parts)


static func _zone_at(level: LevelData, cell: Array) -> int:
	if cell.size() < 2:
		return -1
	for collector: LevelData.CollectorDef in level.collectors:
		if collector.pos == Vector2i(int(cell[0]), int(cell[1])):
			return collector.index
	return -1


## "Amplitude circle" for an Observer that takes only some types; "" when it
## takes every type or is unknown.
static func _accepted_names(level: LevelData, zone_index: int) -> String:
	if zone_index < 0 or zone_index >= level.collectors.size():
		return ""
	var accepts: Array[int] = level.collectors[zone_index].accepts
	return "" if accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT else _type_names(accepts)


## "It takes only Amplitude circle."; "" when it takes every type.
static func _takes_only(level: LevelData, zone_index: int) -> String:
	var names: String = _accepted_names(level, zone_index)
	return "" if names.is_empty() else I18n.t("It takes only %s.") % names
