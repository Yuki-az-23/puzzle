extends RefCounted
## ScoreParts: where the points of one finished try came from (phone audit
## 2026-12-22, rule G5: "sums add up"). Pure: no scene tree, no autoloads. It
## scores nothing: it reads the digests GameSession kept of each wave and
## sorts their points by what earned them, so the result screen's Summary can
## show a sum whose rows really add up to the score above it (before, "110 +
## 170" already held the bonuses that were listed again under it).
##
##     const ScoreParts := preload("res://src/systems/score_parts.gd")
##     for row: PackedStringArray in ScoreParts.rows(session.get_attempt_record()):
##         ...  # ["3 collected", "30"], ..., ["Score", "280"]
##
## THE PARTS, in the order they are listed (a part without points is left
## out):
##   COLLECTED  what the Observers got, counted as their rings count it, not
##              in particles (fault A15: "2 particles collected 30" beside a
##              ring that says 3/3): 10 points for each
##   REFINED    the same for what arrived Refined: 30 points for each. The
##              two counts together are what the rings add up to. A wave's
##              record has what was delivered and its points, which gives the
##              share: points = 10 x delivered + 20 x refined (_refined_in())
##   COMBOS     what the combos brought: their bonus and the share of the
##              wave's points they multiplied; the row names them
##   PERFECT    +100 for each perfect wave
##   LEFT_OVER  +50 for each piece left in stock at a win
##   EDGE       +200 for a win that ends near an edge of the zone
##   WAITED     what waiting Observers cost (spec 15.29); below 0 or left out
## Their sum is the score, except that a finished score never goes below 0; a
## score of 0 has no rows at all.
##
## LANGUAGE (spec 15.22): the rows are written in the active language.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")

const COLLECTED: StringName = &"collected"
const REFINED: StringName = &"refined"
const COMBOS: StringName = &"combos"
const PERFECT: StringName = &"perfect"
const LEFT_OVER: StringName = &"left_over"
const EDGE: StringName = &"edge"
const WAITED: StringName = &"waited"


## The parts of `record` (GameSession.get_attempt_record()) that have points:
## [{id: StringName, count: int, points: int, text: String}]. [] without one.
static func of_record(record: Dictionary) -> Array[Dictionary]:
	var delivered: int = 0
	var refined: int = 0
	var combo_points: int = 0
	var combo_counts: Dictionary[String, int] = {}
	var perfect: int = 0
	var perfect_points: int = 0
	var left_over_points: int = 0
	var edge_points: int = 0
	var care_points: int = 0
	for turn: Dictionary in record.get("turns", []):
		var points: int = int(turn.get("collected_points", 0))
		for amount: Variant in turn.get("zone_delivered", []):
			delivered += int(amount)
		refined += _refined_in(turn)
		combo_points += points * (maxi(1, int(turn.get("multiplier", 1))) - 1) + int(turn.get("combo_bonus", 0))
		for combo: Dictionary in turn.get("combos", []):
			var id: String = str(combo.get("id", ""))
			combo_counts[id] = int(combo_counts.get(id, 0)) + 1
		var bonus: int = int(turn.get("perfect_bonus", 0))
		if bonus > 0:
			perfect += 1
			perfect_points += bonus
		left_over_points += int(turn.get("efficiency_bonus", 0))
		edge_points += int(turn.get("near_miss_bonus", 0))
		care_points += int(turn.get("care_points", 0))

	var parts: Array[Dictionary] = []
	var plain: int = delivered - refined
	_add(parts, COLLECTED, plain, plain * GameTypes.POINTS_PER_DENSITY,
			I18n.tn("%s collected", "%s collected", plain) % I18n.group_digits(plain))
	_add(parts, REFINED, refined, refined * GameTypes.POINTS_PER_DENSITY * GameTypes.REFINED_MULTIPLIER,
			I18n.tn("%s Refined collected", "%s Refined collected", refined) % I18n.group_digits(refined))
	_add(parts, COMBOS, combo_counts.size(), combo_points, _combos_text(combo_counts))
	_add(parts, PERFECT, perfect, perfect_points,
			I18n.tn("%s perfect wave", "%s perfect waves", perfect) % I18n.group_digits(perfect))
	@warning_ignore("integer_division")
	var left_over: int = left_over_points / GameTypes.UNUSED_OPERATOR_BONUS
	_add(parts, LEFT_OVER, left_over, left_over_points,
			I18n.tn("%s unused piece", "%s unused pieces", left_over) % I18n.group_digits(left_over))
	_add(parts, EDGE, 1, edge_points, I18n.t("Chaos ended near the edge"))
	_add(parts, WAITED, 1, care_points, I18n.t("%s that waited") % Names.OBSERVERS)
	return parts


## [label, value] rows for the Summary: the parts, then the score they add up
## to. [] when the score is 0 or there is no record.
static func rows(record: Dictionary) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var score: int = int(record.get("score", 0))
	if score <= 0:
		return out
	for part: Dictionary in of_record(record):
		out.append(PackedStringArray([str(part["text"]), I18n.group_digits(int(part["points"]))]))
	out.append(PackedStringArray([I18n.t("Score"), I18n.group_digits(score)]))
	return out


## How much of what `turn` delivered arrived Refined (REFINED).
static func _refined_in(turn: Dictionary) -> int:
	var worth: int = int(turn.get("collected_points", 0))
	for amount: Variant in turn.get("zone_delivered", []):
		worth -= int(amount) * GameTypes.POINTS_PER_DENSITY
	@warning_ignore("integer_division")
	return worth / (GameTypes.POINTS_PER_DENSITY * (GameTypes.REFINED_MULTIPLIER - 1))


static func _add(parts: Array[Dictionary], id: StringName, count: int, points: int, text: String) -> void:
	if points != 0:
		parts.append({"id": id, "count": count, "points": points, "text": text})


## "Combo: Perfect Loop", "Combos: Perfect Loop (2 times), Quantum Collapse".
static func _combos_text(counts: Dictionary[String, int]) -> String:
	var names: PackedStringArray = PackedStringArray()
	var total: int = 0
	for id: String in counts:
		var times: int = counts[id]
		total += times
		var title: String = GameTypes.combo_name(StringName(id))
		names.append(title if times == 1 else I18n.tn("%s (%d time)", "%s (%d times)", times) % [title, times])
	return (I18n.t("Combo: %s") if total == 1 else I18n.t("Combos: %s")) % ", ".join(names)
