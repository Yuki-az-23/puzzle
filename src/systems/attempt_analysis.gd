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
##
## RESULT (plain data: Strings, ints, floats, bools, Arrays, Dictionaries; every
## cell is an [x, y] Array, so it can travel in navigate params):
##   full_score: bool        won with 3 stars; then `mistakes` is empty
##   won: bool, outcome: String, score: int, stars: int
##   star_line: String       the gap to the next star, one sentence
##   mistakes: Array[Dictionary]   the MAX_SHOWN most costly, ranked
##   more: int               mistakes left out of `mistakes`
##   more_text: String       "And 2 more smaller notes." ("" when more == 0)
##   total: int              every mistake found (after merging)
##   (a kind "too_many" row, exact rule 2026-12-17: an Observer got more than
##   it asks; it costs the win like "collector" and is said calmly)
##   turn_gaps: Array[{turn: int (1-based), score, best, gap}]  turns that
##                           scored less than the best known play
##   turn_gap_text: String   one sentence for them ("" when there are none)
##   markers: Array[{turn: int (1-based, 0 = every turn), cells: [[x, y]...],
##                   kind: String, text: String}]   for the board, from every
##                           mistake that has cells (not only the shown ones)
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
## whole level), turns: Array[int], turn_text: String ("on turns 1-3"),
## turn_head: String ("Turns 1-3", the card's title; "" for the whole level),
## cells: Array (of [x, y]), place: String ("row 2, column 5" or ""),
## count: int, cost: int (estimated points), stars: int (1 when it cost the
## win), cost_text: String, label: String (a few words), what: String (what
## happened), try: String (what to try), note: String (the same, said from the
## marked cell, for the board)}
##
## Ranking: win-blocking first, then estimated cost, then turn, kind, cell.
## Repeats of the same mistake on the same cell are merged ("on turns 1-3").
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
## note adds which of the player's own waves passed it by ("O2 waited on wave
## 1 and wave 2 and asked for 2 more. ..."); never the solution's schedule.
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

## Short spoken / written name of each kind (for legends and announcements).
## A label with a "%s" is filled with the piece in KIND_LABEL_NAMES after it
## is translated.
const KIND_LABELS: Dictionary = {
	"collector": "%s short",
	"too_many": "%s got too many",
	"required_combo": "Required combo missing",
	"overload": Names.OVERLORD,
	"stasis": Names.BASIS,
	"balance": "Chaos out of balance",
	"wall": "Hit a %s",
	"exit": "Left the grid",
	"rejected": "%s of another type",
	"timeout": "Caught in a loop",
	"cap": "Density over 9 lost",
	"half_combo": "Combo left half done",
	"combo_missed": "Combo never triggered",
	"perfect": "No perfect turn",
	"near_miss": "Near-miss bonus missed",
	"efficiency": "Extra operators used",
	"unused": "Operator never used",
}
## The board piece each "%s" label of KIND_LABELS names (spec 15.27).
const KIND_LABEL_NAMES: Dictionary = {
	"collector": Names.OBSERVER,
	"too_many": Names.OBSERVER,
	"wall": Names.BARRIER,
	"rejected": Names.OBSERVER,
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
		# screen shows its Summary only (stars and "You used N; best is M.").
		result["star_line"] = ""
		return result

	var reference: Dictionary = play_reference(level)
	var has_reference: bool = bool(reference.get("ok", false))
	result["has_reference"] = has_reference

	var items: Array[Dictionary] = []
	_find_win_blockers(level, attempt, items)
	_find_turn_mistakes(level, attempt, reference, items)
	_find_level_mistakes(level, attempt, reference, items)

	var merged: Array[Dictionary] = _merge(items)
	var points_to_next: int = _points_to_next_star(won, stars, score, level.star_2, level.star_3)
	for item: Dictionary in merged:
		_finish_text(level, item, points_to_next)
	merged.sort_custom(_ranks_before)

	var shown: Array[Dictionary] = []
	var markers: Array[Dictionary] = []
	for i: int in merged.size():
		var item: Dictionary = merged[i]
		if i < MAX_SHOWN:
			shown.append(_public(item))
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
				"text": item["note"],
			})
	result["mistakes"] = shown
	result["total"] = merged.size()
	result["more"] = maxi(0, merged.size() - shown.size())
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


## One sentence about the next star.
static func star_line(won: bool, stars: int, score: int, star_2: int, star_3: int) -> String:
	if not won:
		return I18n.t("No stars this time: the first star comes with the win, so the notes that cost the win come first.")
	if stars >= 3:
		return I18n.t("Nothing to note.")
	var target: int = star_2 if stars < 2 else star_3
	var next_star: int = 2 if stars < 2 else 3
	var gap: int = maxi(0, target - score)
	return I18n.tn("%s point short of %d stars (%s needed).", "%s points short of %d stars (%s needed).", gap) % [I18n.group_digits(gap), next_star, I18n.group_digits(target)]


## Plays the level's stored solution in a fresh session. Returns {ok: bool,
## turns: the session's turn_records, operators_unused: int, combo_ids:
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
	reference["operators_unused"] = session.operators_unused()
	reference["combo_ids"] = combo_ids
	reference["types_used"] = types_used
	reference["score"] = session.score
	return reference


## "turn 2", "turns 1-3", "turns 1, 3 and 5", "turns 1-2 and 4".
static func turns_text(turns: Array) -> String:
	if turns.is_empty():
		return ""
	if turns.size() == 1:
		return I18n.t("turn %d") % int(turns[0])
	return I18n.t("turns %s") % _ranges_text(turns)


## "on turn 2", "on turns 1-3" (turn_text of a mistake).
static func on_turns_text(turns: Array) -> String:
	if turns.is_empty():
		return ""
	if turns.size() == 1:
		return I18n.t("on turn %d") % int(turns[0])
	return I18n.t("on turns %s") % _ranges_text(turns)


## "Turn 2", "Turns 1-3" (the turn part of a mistake card's title).
static func turns_heading(turns: Array) -> String:
	if turns.is_empty():
		return ""
	if turns.size() == 1:
		return I18n.t("Turn %d") % int(turns[0])
	return I18n.t("Turns %s") % _ranges_text(turns)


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
	if outcome == String(GameTypes.OUTCOME_OVERLOAD):
		items.append(_item(KIND_OVERLOAD, "", last_turn, [], 1, 0, 1, {"chaos": chaos, "limit": level.overload_threshold}))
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
		# over 9. Those merges cost the win too (see the cap items below).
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
			items.append(_item(KIND_BALANCE, side + "|final", last_turn, [], 1, 0, 1, {"chaos": chaos, "side": side, "final": true}))


## True when the best known play's turn `turn` (1-based) was perfect, or
## there is no best known play to compare with.
static func _reference_perfect(has_reference: bool, reference_turns: Array, turn: int) -> bool:
	if not has_reference:
		return true
	var index: int = turn - 1
	return index < reference_turns.size() and bool((reference_turns[index] as Dictionary).get("perfect", false))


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
	var short_types: Array[int] = _short_types(level, attempt)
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

		# A merge over 9 that destroyed density of a type an Observer still
		# short accepts cost the win, like that Observer's own row, and comes
		# before it (it has a cost; the Observer's row has none).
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
			var cap_stars: int = 1 if short_types.has(cap_type) else 0
			var cap_cost: int = units * GameTypes.POINTS_PER_DENSITY * multiplier
			if cap_only:
				cap_cost += GameTypes.PERFECT_TURN_BONUS
				cap_only = false
			items.append(_item(KIND_CAP, "%d,%d|%d" % [int(cap_cell[0]), int(cap_cell[1]), cap_type], turn, [cap_cell.duplicate()],
					units, cap_cost, cap_stars, {"density": units}))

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
			items.append(_item(KIND_HALF_COMBO, "%s|%d,%d" % [str(half["combo"]), int(end_cell[0]), int(end_cell[1])],
					turn, [end_cell.duplicate()], int(ending.get("count", 1)), cost, 0, half))

		var in_band: bool = bool(record.get("in_equilibrium", true))
		var is_last: bool = turn == turns.size() and str(attempt.get("outcome", "")) != ""
		if entropy_on and not in_band and not is_last:
			var chaos_after: float = float(record.get("chaos_after", 50.0))
			var side: String = "above" if chaos_after > level.equilibrium_max else "below"
			# The bonus is this row's only when chaos alone spoiled the turn.
			var only_chaos: bool = int(record.get("collected", 0)) > 0 and int(record.get("lost", 0)) == 0 and cap_units == 0
			items.append(_item(KIND_BALANCE, side, turn, [], 1,
					GameTypes.PERFECT_TURN_BONUS if only_chaos else 0, 0, {"chaos": chaos_after, "side": side}))

		if not bool(record.get("perfect", false)):
			if _reference_perfect(has_reference, reference_turns, turn):
				var why: String = ""
				if int(record.get("lost", 0)) > 0:
					why = "lost"
				elif int(record.get("collected", 0)) == 0:
					why = "nothing"
				if not why.is_empty():
					items.append(_item(KIND_PERFECT, why, turn, [], 1, GameTypes.PERFECT_TURN_BONUS, 0, {"why": why}))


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

	if won and bool(attempt.get("entropy_enabled", false)) and int(attempt.get("near_miss_bonus", 0)) == 0:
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

## Merges items with the same key: turns joined, counts and costs summed.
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
		merged["count"] = int(merged["count"]) + int(item["count"])
		merged["cost"] = int(merged["cost"]) + int(item["cost"])
		merged["stars"] = maxi(int(merged["stars"]), int(item["stars"]))
		var data: Dictionary = merged["data"]
		var more: Dictionary = item["data"]
		if data.has("density"):
			data["density"] = int(data["density"]) + int(more.get("density", 0))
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
static func _ranks_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["stars"]) != int(b["stars"]):
		return int(a["stars"]) > int(b["stars"])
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
		"turn_text": item["turn_text"], "turn_head": item["turn_head"], "cells": (item["cells"] as Array).duplicate(true),
		"place": item["place"], "count": item["count"], "cost": item["cost"],
		"stars": item["stars"], "cost_text": item["cost_text"], "label": item["label"],
		"what": item["what"], "try": item["try"], "note": item["note"],
	}


## Fills label, turn_text, turn_head, place, cost_text, what, try and note.
static func _finish_text(level: LevelData, item: Dictionary, points_to_next: int) -> void:
	var kind: String = item["kind"]
	var data: Dictionary = item["data"]
	var count: int = item["count"]
	var turns: Array = item["turns"]
	var cells: Array = item["cells"]
	var on_turns: String = on_turns_text(turns)
	var place: String = cell_text(cells[0]) if not cells.is_empty() else ""
	var what: String = ""
	var try_text: String = ""
	var note: String = ""
	match kind:
		KIND_COLLECTOR:
			var zone_text: String = _zone_text(level, int(data["zone_index"]))
			var need: int = int(data.get("need", data["required"]))
			what = I18n.t("The %s at %s%s received %d of %d density.") % [Names.OBSERVER, place, zone_text, int(data["delivered"]), need]
			var lost_on_way: int = int(data.get("lost_accepted", 0))
			var capped_on_way: int = int(data.get("capped_accepted", 0))
			# The larger of the two is named; the merges on a tie, because
			# their rows cost the win and come first.
			if lost_on_way > capped_on_way:
				try_text = I18n.t("It needs %d more density, and %d density of a type it accepts was lost on the way: fix the losses listed here first.") % [count, lost_on_way]
			elif capped_on_way > 0:
				try_text = I18n.t("It needs %d more density, and merges over %d destroyed %d density of a type it accepts: keep those stacks apart, so they do not merge into more than %d.") % [
					count, GameTypes.MAX_DENSITY, int(data["capped_accepted"]), GameTypes.MAX_DENSITY]
			else:
				try_text = I18n.t("It needs %d more density: route more particles of a type it accepts there, or merge them with %s on the way.") % [count, _with_article(GameTypes.OpType.ADDER)]
			note = I18n.t("This %s received %d of %d density.") % [Names.OBSERVER, int(data["delivered"]), need]
			var waited_on: Array = data.get("waited_on", [])
			if not waited_on.is_empty():
				var wave_names: PackedStringArray = PackedStringArray()
				for wave: Variant in waited_on:
					wave_names.append(I18n.t("wave %d") % int(wave))
				note += " " + I18n.t("%s waited on %s and asked for %d more. Try reaching it in an earlier wave.") % [
					Names.observer_tag(int(data["zone_index"])), I18n.join_list(wave_names), int(data["waiting"])]
		KIND_TOO_MANY:
			var over: int = int(data["delivered"]) - int(data["need"])
			# The board's own catalog key, so translators see one wording.
			note = I18n.fill_over(
				I18n.tn("%s got %d of %d: one more than it asks", "%s got %d of %d: %d more than it asks", over),
				[Names.observer_tag(int(data["zone_index"])), int(data["delivered"]), int(data["need"])], over) + "."
			what = note
			try_text = I18n.fill_over(I18n.tn("Send one less.", "Send %d less.", over), [], over)
		KIND_REQUIRED:
			var combo: Dictionary = GameTypes.combo_by_id(StringName(str(data["combo"])))
			what = I18n.t("This level needs %s, and it was never triggered.") % GameTypes.combo_name(StringName(str(data["combo"])))
			try_text = I18n.t("One particle has to pass %s, in that order.") % _sequence_text(combo.get("sequence", []))
		KIND_OVERLOAD:
			what = I18n.t("%s: chaos was at %s at the end of turn %d, and %s begins at %s, so the level stopped.") % [
				I18n.t(Names.ENDING_OVERLORD), _percent(float(data["chaos"])), _first_turn(item), Names.OVERLORD, _percent(float(data["limit"]))]
			try_text = I18n.t("Lose fewer particles and use fewer %s and %s before then; collecting, merging and resolving lower chaos.") % [
				Names.signed_plural(GameTypes.OpType.MULTIPLIER), Names.signed_plural(GameTypes.OpType.DIVIDER)]
		KIND_STASIS:
			what = I18n.t("%s: chaos was down to %s at the end of turn %d, and %s begins at %s, so the level stopped.") % [
				I18n.t(Names.ENDING_BASIS), _percent(float(data["chaos"])), _first_turn(item), Names.BASIS, _percent(float(data["limit"]))]
			try_text = I18n.t("Keep some energy in the grid: fewer %s and %s, or %s or %s somewhere.") % [
				Names.signed_plural(GameTypes.OpType.ADDER), Names.signed_plural(GameTypes.OpType.SUBTRACTOR),
				_with_article(GameTypes.OpType.MULTIPLIER), _with_article(GameTypes.OpType.DIVIDER)]
		KIND_BALANCE:
			var side: String = data["side"]
			var above: bool = side == "above"
			var zone_min: String = _percent(level.equilibrium_min)
			var zone_max: String = _percent(level.equilibrium_max)
			var chaos_text: String = _percent(float(data["chaos"]))
			if bool(data.get("final", false)):
				if above:
					what = I18n.t("The last turn ended with chaos at %s, above the %s zone of %s to %s, so the level could not be won.") % [
						chaos_text, Names.EQUILIBRIUM, zone_min, zone_max]
				else:
					what = I18n.t("The last turn ended with chaos at %s, below the %s zone of %s to %s, so the level could not be won.") % [
						chaos_text, Names.EQUILIBRIUM, zone_min, zone_max]
			elif above:
				what = I18n.t("Chaos ended above the %s zone (%s to %s) %s, reaching %s.") % [Names.EQUILIBRIUM, zone_min, zone_max, on_turns, chaos_text]
			else:
				what = I18n.t("Chaos ended below the %s zone (%s to %s) %s, reaching %s.") % [Names.EQUILIBRIUM, zone_min, zone_max, on_turns, chaos_text]
			if above:
				try_text = I18n.t("Lower chaos: collect more, lose fewer, and merge with %s or resolve with %s.") % [
					_with_article(GameTypes.OpType.ADDER), _with_article(GameTypes.OpType.SUBTRACTOR)]
			else:
				try_text = I18n.t("Raise chaos: fewer %s and %s, or add %s or %s.") % [
					Names.signed_plural(GameTypes.OpType.ADDER), Names.signed_plural(GameTypes.OpType.SUBTRACTOR),
					_with_article(GameTypes.OpType.MULTIPLIER), _with_article(GameTypes.OpType.DIVIDER)]
		KIND_WALL:
			var particles: String = _particles(count, int(data["density"]))
			what = I18n.t("%s ran into a %s after %s %s.") % [particles, Names.BARRIER, place, on_turns]
			try_text = I18n.t("Place or turn an operator on that path so they bend before the %s.") % Names.BARRIER
			note = I18n.t("%s ran into a %s after this cell %s.") % [particles, Names.BARRIER, on_turns]
		KIND_EXIT:
			var particles: String = _particles(count, int(data["density"]))
			what = I18n.t("%s left the grid from %s %s.") % [particles, place, on_turns]
			try_text = I18n.t("Place or turn an operator on that path so they bend before the edge.")
			note = I18n.t("%s left the grid from this cell %s.") % [particles, on_turns]
		KIND_REJECTED:
			var names: String = _type_names(data["types"])
			var zone_index: int = _zone_at(level, cells[0])
			var turned: String = _particles(count, int(data["density"]), names)
			what = I18n.t("The %s at %s%s turned away %s %s.") % [Names.OBSERVER, place, _zone_text(level, zone_index), turned, on_turns]
			try_text = I18n.t("Send %s particles to an %s that accepts them, or turn them away from this one.") % [names, Names.OBSERVER]
			note = I18n.t("This %s turned away %s %s.") % [Names.OBSERVER, turned, on_turns]
		KIND_TIMEOUT:
			var particles: String = _particles(count, int(data["density"]))
			what = I18n.t("%s were still moving near %s when the cascade hit its step limit %s: they were caught in a loop.") % [
				particles, place, on_turns]
			try_text = I18n.t("Give the loop a way out: turn one of its operators towards an %s.") % Names.OBSERVER
			note = I18n.t("%s were caught in a loop here %s.") % [particles, on_turns]
		KIND_CAP:
			what = I18n.t("Merging at the operator on %s went over the density cap of 9, and %d density was lost %s.") % [place, count, on_turns]
			try_text = I18n.t("Merge fewer or smaller particles there, or send part of the flow another way.")
			note = I18n.t("Merging here went over 9, and %d density was lost %s.") % [count, on_turns]
		KIND_HALF_COMBO:
			var combo_name: String = GameTypes.combo_name(StringName(str(data["combo"])))
			var combo_info: Dictionary = GameTypes.combo_by_id(StringName(str(data["combo"])))
			var missing: int = data["missing"]
			var history: String = _sequence_text(data["chain"])
			var shown: String = I18n.group_digits(count)
			var next_op: String = _with_article(int(data["next_op"]))
			var multiplier: int = int(combo_info.get("multiplier", 1))
			var bonus: int = int(combo_info.get("bonus", 0))
			if missing == 1:
				what = I18n.tn("%s particle passed %s and stopped one operator short of %s %s (last operator at %s).", "%s particles passed %s and stopped one operator short of %s %s (last operator at %s).", count) % [
					shown, history, combo_name, on_turns, place]
				try_text = I18n.t("Put %s on their path after that operator to finish %s (x%d, +%d).") % [next_op, combo_name, multiplier, bonus]
				note = I18n.tn("After this operator %s particle stopped one operator short of %s %s.", "After this operator %s particles stopped one operator short of %s %s.", count) % [
					shown, combo_name, on_turns]
			else:
				what = I18n.tn("%s particle passed %s and stopped two operators short of %s %s (last operator at %s).", "%s particles passed %s and stopped two operators short of %s %s (last operator at %s).", count) % [
					shown, history, combo_name, on_turns, place]
				try_text = I18n.t("Put the rest of the sequence, starting with %s, on their path after that operator to finish %s (x%d, +%d).") % [next_op, combo_name, multiplier, bonus]
				note = I18n.tn("After this operator %s particle stopped two operators short of %s %s.", "After this operator %s particles stopped two operators short of %s %s.", count) % [
					shown, combo_name, on_turns]
			if int(data["next_op"]) == GameTypes.OpType.ADDER:
				# The article is in the template (the operator is always the same one).
				try_text += " " + I18n.t("A %s only counts when two or more particles of one type reach it together.") % Names.operator(GameTypes.OpType.ADDER)
		KIND_COMBO:
			var missed: Dictionary = GameTypes.combo_by_id(StringName(str(data["combo"])))
			what = I18n.t("%s (x%d, +%d) was never triggered; the best known play reaches it.") % [
				GameTypes.combo_name(StringName(str(data["combo"]))), int(missed.get("multiplier", 1)), int(missed.get("bonus", 0))]
			try_text = I18n.t("One particle has to pass %s, in that order.") % _sequence_text(missed.get("sequence", []))
		KIND_PERFECT:
			if str(data["why"]) == "lost":
				what = I18n.t("No perfect-turn bonus %s (+%d each): particles were lost.") % [on_turns, GameTypes.PERFECT_TURN_BONUS]
			else:
				what = I18n.t("No perfect-turn bonus %s (+%d each): nothing was collected.") % [on_turns, GameTypes.PERFECT_TURN_BONUS]
			try_text = I18n.t("A turn with at least one collection, no lost particles or density and chaos in the %s zone earns +%d.") % [Names.EQUILIBRIUM, GameTypes.PERFECT_TURN_BONUS]
		KIND_NEAR_MISS:
			what = I18n.t("Chaos ended at %s, not within %d of an edge of the %s zone (%s to %s), so the near-miss bonus (+%d) was missed.") % [
				_percent(float(data["chaos"])), roundi(GameTypes.NEAR_MISS_MARGIN), Names.EQUILIBRIUM, _percent(level.equilibrium_min),
				_percent(level.equilibrium_max), GameTypes.NEAR_MISS_BONUS]
			try_text = I18n.t("On the last turn, finish with chaos just inside the zone: within %d of either edge.") % roundi(GameTypes.NEAR_MISS_MARGIN)
		KIND_EFFICIENCY:
			what = I18n.tn("You placed %s operator more than the best known play needs; each operator left in stock is worth +%d.", "You placed %s operators more than the best known play needs; each operator left in stock is worth +%d.", count) % [
				I18n.group_digits(count), GameTypes.UNUSED_OPERATOR_BONUS]
			try_text = I18n.t("Look for an operator that does not change where particles end up, and take it off.")
		KIND_UNUSED:
			var op_type: int = data["op"]
			what = I18n.t("You never placed %s (%d in stock); the best known play uses one.") % [_op_text(op_type), count]
			try_text = I18n.t("Think about what %s does to the flow and where that would help.") % _op_text(op_type)
	if note.is_empty():
		note = what
	item["label"] = I18n.t(str(KIND_LABELS[kind])) if KIND_LABELS.has(kind) else kind
	if KIND_LABEL_NAMES.has(kind):
		item["label"] = str(item["label"]) % str(KIND_LABEL_NAMES[kind])
	item["turn_text"] = on_turns
	item["turn_head"] = turns_heading(turns)
	item["place"] = place
	item["what"] = what
	item["try"] = try_text
	item["note"] = I18n.t("Last attempt: %s") % note
	item["cost_text"] = _cost_text(int(item["cost"]), int(item["stars"]), points_to_next)


static func _cost_text(cost: int, stars: int, points_to_next: int) -> String:
	if stars > 0:
		return I18n.t("Cost the win")
	if cost <= 0:
		return ""
	if points_to_next > 0 and cost >= points_to_next:
		return I18n.tn("About %s point, enough for the next star", "About %s points, enough for the next star", cost) % I18n.group_digits(cost)
	return I18n.tn("About %s point", "About %s points", cost) % I18n.group_digits(cost)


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
			parts.append(I18n.t("%s on turn %d") % [I18n.group_digits(int(gap["gap"])), int(gap["turn"])])
		else:
			not_played.append(int(gap["turn"]))
	var text: String = ""
	if not parts.is_empty():
		text = I18n.t("Points behind the best known play: %s.") % I18n.join_list(parts)
	if not not_played.is_empty():
		var sentence: String = I18n.t("Turn %d was never played.") % int(not_played[0]) if not_played.size() == 1 \
				else I18n.t("Turns %s were never played.") % _ranges_text(not_played)
		text = sentence if text.is_empty() else "%s %s" % [text, sentence]
	return text


# ----------------------------------------------------------------------------
# Small text helpers
# ----------------------------------------------------------------------------

## "3 particles", "2 Frequency square particles (5 density)".
static func _particles(count: int, density: int, adjective: String = "") -> String:
	var shown: String = I18n.group_digits(count)
	if adjective.is_empty():
		if density != count:
			return I18n.tn("%s particle (%d density)", "%s particles (%d density)", count) % [shown, density]
		return I18n.tn("%s particle", "%s particles", count) % shown
	if density != count:
		return I18n.tn("%s %s particle (%d density)", "%s %s particles (%d density)", count) % [shown, adjective, density]
	return I18n.tn("%s %s particle", "%s %s particles", count) % [shown, adjective]


## "a", "a and b", "a, b and c" (the last joint translated).
static func _percent(value: float) -> String:
	return "%d%%" % roundi(value)


static func _op_text(op_type: int) -> String:
	return Names.signed(op_type)


static func _with_article(op_type: int) -> String:
	return Names.signed_with_article(op_type)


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


## " (accepts Amplitude circle)" for a collector index, "" when unknown or any type.
static func _zone_text(level: LevelData, zone_index: int) -> String:
	if zone_index < 0 or zone_index >= level.collectors.size():
		return ""
	var accepts: Array[int] = level.collectors[zone_index].accepts
	if accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT:
		return ""
	return I18n.t(" (accepts %s)") % _type_names(accepts)
