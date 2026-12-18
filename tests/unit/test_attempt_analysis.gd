extends "res://tests/test_base.gd"
## AttemptAnalysis (spec 15.11): every kind of mistake, half-done combos,
## merging, ranking, the cap with "and N more", determinism, and the rule that
## the stored solution is never revealed. Also GameSession's attempt record.
##
## Most tests feed hand-made attempt records to AttemptAnalysis.analyse() on a
## small synthetic level (test_base.level_dict(); no "solution", so there is
## no reference play). The losses are also checked end to end on real
## sessions. Tests that need a reference play pick a level from the shipped
## data at run time (the first one whose solution reaches a combo that is not
## required), so they do not depend on one particular level file.

const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const LevelComplete := preload("res://src/menus/level_complete.gd")


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## A turn record shaped like GameSession._record_turn(); `overrides` replaces keys.
func _record(turn: int, overrides: Dictionary = {}) -> Dictionary:
	var record: Dictionary = {
		"turn": turn, "arrangement": [], "emitted": 1, "collected": 1, "lost": 0,
		"collected_points": 10, "multiplier": 1, "combo_bonus": 0, "perfect": true,
		"perfect_bonus": 100, "efficiency_bonus": 0, "near_miss_bonus": 0, "score_gained": 110,
		"chaos_before": 50.0, "chaos_after": 50.0, "in_equilibrium": true, "timed_out": false,
		"outcome": "", "zone_delivered": [1], "combos": [], "losses": [], "capped": [], "endings": [],
	}
	for key: Variant in overrides:
		record[key] = overrides[key]
	return record


## An attempt shaped like GameSession.get_attempt_record().
func _attempt(turns: Array, overrides: Dictionary = {}) -> Dictionary:
	var attempt: Dictionary = {
		"level_number": 1, "outcome": "incomplete", "won": false, "score": 0, "stars": 0,
		"turns_played": turns.size(), "turns_total": maxi(1, turns.size()), "chaos": 50.0,
		"entropy_enabled": false, "combo_ids": [], "operators_unused": 36,
		"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 0, "required": 1}],
		"efficiency_bonus": 0, "near_miss_bonus": 0, "turns": turns,
	}
	for key: Variant in overrides:
		attempt[key] = overrides[key]
	return attempt


func _kinds(analysis: Dictionary) -> Array[String]:
	var kinds: Array[String] = []
	var mistakes: Array = analysis["mistakes"]
	for mistake: Dictionary in mistakes:
		kinds.append(str(mistake["kind"]))
	return kinds


func _find(analysis: Dictionary, kind: String) -> Dictionary:
	var mistakes: Array = analysis["mistakes"]
	for mistake: Dictionary in mistakes:
		if str(mistake["kind"]) == kind:
			return mistake
	return {}


## A won attempt: zones met, 1 star.
func _won(turns: Array, overrides: Dictionary = {}) -> Dictionary:
	var attempt: Dictionary = _attempt(turns, {"outcome": "win", "won": true, "score": 50, "stars": 1,
			"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 1, "required": 1}]})
	for key: Variant in overrides:
		attempt[key] = overrides[key]
	return attempt


## The first shipped level whose stored solution reaches a combo that the
## level does not require: {level, combo}. {} when there is none.
func _level_with_optional_combo() -> Dictionary:
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if not level.is_valid():
			continue
		var reference: Dictionary = AttemptAnalysis.play_reference(level)
		if not bool(reference["ok"]):
			continue
		var combos: Array = reference["combo_ids"]
		for combo_id: Variant in combos:
			if not level.required_combos.has(StringName(str(combo_id))):
				return {"level": level, "combo": str(combo_id), "reference": reference}
	return {}


## Level 1-style synthetic level with a stored solution: one Adder on the path.
func _level_with_solution() -> LevelData:
	return make_level({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "adder", "pos": [3, 3], "dir": "right"}]}]})


# ----------------------------------------------------------------------------
# Full score and invalid input
# ----------------------------------------------------------------------------

func test_three_star_win_has_no_mistakes() -> void:
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), _won([_record(0)], {"stars": 3, "score": 999}))
	assert_true(analysis["full_score"])
	assert_eq(analysis["star_line"], "Nothing to note.")
	assert_eq((analysis["mistakes"] as Array).size(), 0)
	assert_eq((analysis["markers"] as Array).size(), 0)


func test_invalid_input_gives_empty_result() -> void:
	var analysis: Dictionary = AttemptAnalysis.analyse(null, {})
	assert_false(analysis["full_score"])
	assert_eq((analysis["mistakes"] as Array).size(), 0)
	# A garbage attempt does not crash and still says something about the win.
	var junk: Dictionary = AttemptAnalysis.analyse(make_level(), {"turns": [], "zones": []})
	assert_false(junk["won"])
	assert_true(str(junk["star_line"]).begins_with("No stars"))


# ----------------------------------------------------------------------------
# Losses, end to end on real sessions
# ----------------------------------------------------------------------------

## Exact rule (2026-12-17): an Observer that got 5 of 4 is named, calmly, as
## too many (never "short"), costs the win and advises sending less.
func test_too_many_note() -> void:
	var attempt: Dictionary = _attempt([_record(1, {"zone_delivered": [5]})], {
		"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 5, "required": 4, "waiting": 0, "need": 4}]})
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), attempt)
	var row: Dictionary = _find(analysis, AttemptAnalysis.KIND_TOO_MANY)
	assert_false(row.is_empty(), "a too_many row: %s" % str(_kinds(analysis)))
	assert_true(_find(analysis, AttemptAnalysis.KIND_COLLECTOR).is_empty(), "never a short row for it")
	assert_eq(row["cells"], [[6, 3]])
	assert_eq(row["count"], 1)
	assert_true(str(row["note"]).ends_with("O1 got 5 of 4: one more than it asks."), str(row["note"]))
	assert_eq(row["try"], "Send one less.")
	assert_eq(row["label"], "Observer got too many")
	assert_eq(row["cost_text"], "Cost the win")
	var more: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([_record(1)], {
		"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 9, "required": 7, "waiting": 0, "need": 7}]}))
	var many: Dictionary = _find(more, AttemptAnalysis.KIND_TOO_MANY)
	assert_true(str(many["note"]).ends_with("O1 got 9 of 7: 2 more than it asks."), str(many["note"]))
	assert_eq(many["try"], "Send 2 less.")
	# Exactly what it asks is no mistake.
	var exact: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([_record(1)], {
		"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 4, "required": 4, "waiting": 0, "need": 4}]}))
	assert_true(_find(exact, AttemptAnalysis.KIND_TOO_MANY).is_empty())
	assert_true(_find(exact, AttemptAnalysis.KIND_COLLECTOR).is_empty())


func test_exit_loss_from_a_real_session() -> void:
	var session: GameSession = make_session({"collection_zones": [collector([6, 1], ["red"], 1)]})
	session.resolve_pulse()
	var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
	var exit: Dictionary = _find(analysis, "exit")
	assert_false(exit.is_empty(), "an exit mistake is listed: %s" % str(_kinds(analysis)))
	assert_eq(exit["cells"], [[6, 3]], "the last cell inside the grid")
	assert_eq(exit["turn"], 1)
	assert_true(str(exit["what"]).contains("left the grid from row 4, column 7"))
	assert_eq(exit["cost"], GameTypes.POINTS_PER_DENSITY)
	# The collector that came up short is first: it cost the win.
	assert_eq(_kinds(analysis)[0], "collector")
	assert_eq(_find(analysis, "collector")["cost_text"], "Cost the win")
	assert_eq(_find(analysis, "collector")["label"], "Observer short")
	assert_true(str(_find(analysis, "collector")["try"]).contains("was lost on the way"), "short collector points at the losses")


func test_wall_loss_from_a_real_session() -> void:
	var session: GameSession = make_session({"obstacles": [{"position": [4, 3], "type": "wall"}]})
	session.resolve_pulse()
	var wall: Dictionary = _find(AttemptAnalysis.analyse_session(session), "wall")
	assert_false(wall.is_empty())
	assert_eq(wall["cells"], [[3, 3]], "the cell before the wall")
	assert_true(str(wall["what"]).contains("ran into a Barrier after row 4, column 4"))
	assert_eq(wall["label"], "Hit a Barrier", "the label is filled with the piece's name")
	assert_true(str(wall["note"]).begins_with("Last attempt: "))


func test_rejected_loss_from_a_real_session() -> void:
	var session: GameSession = make_session({"collection_zones": [collector([6, 3], ["blue"], 1)]})
	session.resolve_pulse()
	var rejected: Dictionary = _find(AttemptAnalysis.analyse_session(session), "rejected")
	assert_false(rejected.is_empty())
	assert_eq(rejected["cells"], [[6, 3]], "the collector cell")
	assert_true(str(rejected["what"]).contains("turned away 1 Amplitude circle particle"))
	assert_true(str(rejected["try"]).contains("Amplitude circle"))
	assert_true(str(rejected["try"]).contains("to an Observer that accepts them"))
	assert_eq(rejected["label"], "Observer of another type")


# ----------------------------------------------------------------------------
# Kinds from hand-made records
# ----------------------------------------------------------------------------

func test_timeout_loss() -> void:
	var record: Dictionary = _record(0, {"lost": 2, "perfect": false, "timed_out": true,
			"losses": [{"reason": "timeout", "cell": [2, 2], "at": [2, 2], "type": RED, "count": 2, "density": 4}]})
	var timeout: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt([record])), "timeout")
	assert_false(timeout.is_empty())
	assert_eq(timeout["count"], 2)
	assert_eq(timeout["cost"], 4 * GameTypes.POINTS_PER_DENSITY)
	assert_true(str(timeout["what"]).contains("caught in a loop"))


func test_density_cap() -> void:
	var record: Dictionary = _record(0, {"multiplier": 2, "capped": [{"cell": [3, 3], "units": 3}]})
	var cap: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt([record])), "cap")
	assert_false(cap.is_empty())
	assert_eq(cap["cells"], [[3, 3]])
	assert_eq(cap["cost"], 3 * GameTypes.POINTS_PER_DENSITY * 2, "the turn's combo multiplier counts")
	assert_true(str(cap["what"]).contains("density cap of 9"))


func test_density_cap_that_cost_the_win_comes_first() -> void:
	# A real attempt: two red 6s merge in a Kin (12 -> 9, 3 destroyed) and
	# the Observer, which needs all 12, ends short by exactly those 3.
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [2], 6)],
		"collection_zones": [collector([6, 3], ["red"], 12)],
		"operators_available": {"adder": 1},
	})
	var session: GameSession = GameSession.create(level)
	assert_true(session.place_operator(GameTypes.OpType.ADDER, Vector2i(2, 3), GameTypes.DIR_RIGHT))
	var result: TurnResult = session.resolve_pulse()
	assert_eq(result.capped_density, 3)
	assert_eq(result.lost_count, 0, "no particle is lost")
	assert_false(result.perfect, "a wave that destroyed density is not perfect")
	assert_eq(result.perfect_bonus, 0)
	assert_eq(session.outcome, GameTypes.OUTCOME_INCOMPLETE)
	var record: Dictionary = session.get_attempt_record()
	var turns: Array = record["turns"]
	assert_eq((turns[0] as Dictionary)["capped"], [{"cell": [2, 3], "units": 3, "type": GameTypes.ParticleType.RED}])
	var analysis: Dictionary = AttemptAnalysis.analyse(level, record)
	var mistakes: Array = analysis["mistakes"]
	assert_eq(str((mistakes[0] as Dictionary)["kind"]), "cap", "the cap loss is the first card: %s" % str(_kinds(analysis)))
	assert_eq(int((mistakes[0] as Dictionary)["stars"]), 1, "it cost the win")
	var short: Dictionary = _find(analysis, "collector")
	assert_true(str(short["try"]).contains("merges over 9 destroyed 3 density"), str(short["try"]))
	assert_false(str(short["try"]).contains("or merge them"), "it does not advise more merging")


func test_density_cap_carries_the_perfect_bonus_it_spoiled() -> void:
	# Collected, nothing lost, in band: only the cap spoiled the perfect turn.
	var spoiled: Dictionary = _record(0, {"perfect": false, "perfect_bonus": 0,
		"capped": [{"cell": [3, 3], "units": 1, "type": 0}, {"cell": [4, 3], "units": 2, "type": 0}]})
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([spoiled], {"won": true, "outcome": "win", "stars": 1}))
	var costs: Array[int] = []
	var mistakes: Array = analysis["mistakes"]
	for mistake: Dictionary in mistakes:
		if str(mistake["kind"]) == "cap":
			costs.append(int(mistake["cost"]))
	costs.sort()
	assert_eq(costs, [2 * GameTypes.POINTS_PER_DENSITY, GameTypes.POINTS_PER_DENSITY + GameTypes.PERFECT_TURN_BONUS],
		"the bonus is counted once, on the turn's first cap row")
	assert_true(_find(analysis, "perfect").is_empty(), "no second row for the same bonus")
	# With a lost particle the bonus belongs to the 'No perfect turn' row.
	var lossy: Dictionary = _record(0, {"perfect": false, "perfect_bonus": 0, "lost": 1,
		"losses": [{"reason": "exit", "cell": [5, 3], "count": 1, "density": 1, "type": 0}],
		"capped": [{"cell": [3, 3], "units": 1, "type": 0}]})
	var with_loss: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([lossy], {"won": true, "outcome": "win", "stars": 1}))
	assert_eq(int(_find(with_loss, "cap")["cost"]), GameTypes.POINTS_PER_DENSITY)
	# Out of band on a chaos level: the chaos row no longer claims the bonus.
	var hot: Dictionary = _record(0, {"perfect": false, "perfect_bonus": 0, "in_equilibrium": false, "chaos_after": 90.0,
		"capped": [{"cell": [3, 3], "units": 1, "type": 0}]})
	var cool: Dictionary = _record(1)
	var chaos_level: LevelData = make_level({"entropy": {"equilibrium_min": 30, "equilibrium_max": 70, "overload_threshold": 95, "stagnation_threshold": 5, "start": 50}, "turns": 2,
		"sources": [source([0, 3], "red", "right", [1, 1])]})
	var both: Dictionary = AttemptAnalysis.analyse(chaos_level, _attempt([hot, cool], {"won": true, "outcome": "win", "stars": 1, "entropy_enabled": true}))
	assert_eq(int(_find(both, "balance")["cost"]), 0, "chaos alone would not have earned the bonus")


func test_density_cap_rows_are_per_type() -> void:
	# One Kin capped red (missed by the short Observer) and blue (missed by
	# nobody): two rows, and only the red one cost the win.
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [1]), source([0, 5], "blue", "right", [1])],
		"collection_zones": [collector([6, 3], ["red"], 1), collector([6, 5], ["blue"], 1)],
	})
	var record: Dictionary = _record(0, {"capped": [
		{"cell": [3, 3], "units": 3, "type": GameTypes.ParticleType.RED},
		{"cell": [3, 3], "units": 6, "type": GameTypes.ParticleType.BLUE}]})
	var attempt: Dictionary = _attempt([record], {"zones": [
		{"zone_index": 0, "pos": [6, 3], "delivered": 0, "required": 1},
		{"zone_index": 1, "pos": [6, 5], "delivered": 1, "required": 1},
	]})
	var rows: Array[Array] = []
	var mistakes: Array = AttemptAnalysis.analyse(level, attempt)["mistakes"]
	for mistake: Dictionary in mistakes:
		if str(mistake["kind"]) == "cap":
			rows.append([int(mistake["count"]), int(mistake["stars"])])
	rows.sort()
	assert_eq(rows, [[3, 1], [6, 0]])


func test_density_cap_of_a_type_nobody_misses_is_not_win_blocking() -> void:
	# The level was lost for blue; the red cap loss only cost points.
	var level: LevelData = make_level({
		"sources": [source([0, 3], "red", "right", [1]), source([0, 5], "blue", "right", [1])],
		"collection_zones": [collector([6, 3], ["red"], 1), collector([6, 5], ["blue"], 1)],
	})
	var record: Dictionary = _record(0, {"capped": [{"cell": [3, 3], "units": 3, "type": GameTypes.ParticleType.RED}]})
	var attempt: Dictionary = _attempt([record], {"zones": [
		{"zone_index": 0, "pos": [6, 3], "delivered": 1, "required": 1},
		{"zone_index": 1, "pos": [6, 5], "delivered": 0, "required": 1},
	]})
	var analysis: Dictionary = AttemptAnalysis.analyse(level, attempt)
	assert_eq(int(_find(analysis, "cap")["stars"]), 0)
	assert_true(str(_find(analysis, "collector")["try"]).contains("route more particles"), "the usual advice")
	# A record from before the type was kept: never win-blocking.
	var old: Dictionary = _record(0, {"capped": [{"cell": [3, 3], "units": 3}]})
	assert_eq(int(_find(AttemptAnalysis.analyse(level, _attempt([old])), "cap")["stars"]), 0)


func test_overload_and_stasis_end_the_level() -> void:
	var over: Dictionary = AttemptAnalysis.analyse(make_level({"entropy": entropy_dict()}),
			_attempt([_record(0), _record(1)], {"outcome": "overload", "chaos": 97.0, "entropy_enabled": true}))
	assert_eq(_kinds(over)[0], "overload")
	assert_eq(_find(over, "overload")["turn"], 2)
	assert_true(str(_find(over, "overload")["what"]).contains("97%"))
	assert_true(_find(over, "collector").is_empty(), "the overload explains the loss on its own")
	var stasis: Dictionary = AttemptAnalysis.analyse(make_level({"entropy": entropy_dict()}),
			_attempt([_record(0)], {"outcome": "stasis", "chaos": 3.0, "entropy_enabled": true}))
	assert_eq(_kinds(stasis)[0], "stasis")
	assert_true(str(_find(stasis, "stasis")["what"]).contains("3%"))


func test_chaos_out_of_band_per_turn_and_at_the_end() -> void:
	var level: LevelData = make_level({"entropy": entropy_dict()})
	var turns: Array = [
		_record(0, {"in_equilibrium": false, "chaos_after": 80.0, "perfect": false}),
		_record(1, {"in_equilibrium": false, "chaos_after": 20.0, "perfect": false}),
	]
	var analysis: Dictionary = AttemptAnalysis.analyse(level, _attempt(turns, {"entropy_enabled": true, "chaos": 20.0,
			"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 1, "required": 1}]}))
	var mistakes: Array = analysis["mistakes"]
	var final_found: bool = false
	var turn_found: bool = false
	for mistake: Dictionary in mistakes:
		if str(mistake["kind"]) != "balance":
			continue
		if int(mistake["stars"]) == 1:
			final_found = true
			assert_true(str(mistake["what"]).contains("below the Equilibrium zone"), str(mistake["what"]))
		else:
			turn_found = true
			assert_eq(mistake["turn"], 1)
			assert_true(str(mistake["what"]).contains("above the Equilibrium zone"))
			assert_eq(mistake["cost"], GameTypes.PERFECT_TURN_BONUS, "only the chaos kept the turn from being perfect")
	assert_true(final_found, "the final turn out of the band cost the win")
	assert_true(turn_found, "an earlier turn out of the band is listed")


func test_required_combo_missing() -> void:
	var level: LevelData = make_level({"required_combos": ["perfect_loop"]})
	var analysis: Dictionary = AttemptAnalysis.analyse(level, _attempt([_record(0)], {
			"zones": [{"zone_index": 0, "pos": [6, 3], "delivered": 1, "required": 1}]}))
	var required: Dictionary = _find(analysis, "required_combo")
	assert_false(required.is_empty())
	assert_eq(required["stars"], 1)
	assert_true(str(required["what"]).contains("Perfect Loop"))
	assert_true(str(required["try"]).contains("Kin [+] then Tide [-]"), str(required["try"]))


func test_perfect_turn_missed() -> void:
	var record: Dictionary = _record(0, {"perfect": false, "collected": 0, "lost": 0})
	var perfect: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt([record])), "perfect")
	assert_false(perfect.is_empty())
	assert_true(str(perfect["what"]).contains("nothing was collected"))
	assert_eq(perfect["cost"], GameTypes.PERFECT_TURN_BONUS)


func test_near_miss_on_a_win() -> void:
	var level: LevelData = make_level({"entropy": entropy_dict()})
	var analysis: Dictionary = AttemptAnalysis.analyse(level, _won([_record(0)], {"entropy_enabled": true, "chaos": 50.0}))
	var near: Dictionary = _find(analysis, "near_miss")
	assert_false(near.is_empty(), str(_kinds(analysis)))
	assert_eq(near["cost"], GameTypes.NEAR_MISS_BONUS)
	assert_true(str(near["what"]).contains("50%"))
	# Earned near-miss: nothing to say about it.
	var earned: Dictionary = AttemptAnalysis.analyse(level, _won([_record(0)], {"entropy_enabled": true, "near_miss_bonus": 200}))
	assert_true(_find(earned, "near_miss").is_empty())


func test_efficiency_and_unused_operator_need_the_reference() -> void:
	var level: LevelData = _level_with_solution()
	var reference: Dictionary = AttemptAnalysis.play_reference(level)
	assert_true(reference["ok"], "the synthetic solution wins")
	assert_eq(reference["types_used"], [ADDER])
	var extra: int = 2
	var won: Dictionary = _won([_record(0, {"arrangement": [[SUBTRACTOR, 2, 3, 1, 0], [SUBTRACTOR, 4, 3, 1, 0], [SUBTRACTOR, 5, 3, 1, 0]]})],
			{"operators_unused": int(reference["operators_unused"]) - extra})
	var analysis: Dictionary = AttemptAnalysis.analyse(level, won)
	var efficiency: Dictionary = _find(analysis, "efficiency")
	assert_false(efficiency.is_empty(), str(_kinds(analysis)))
	assert_eq(efficiency["count"], extra)
	assert_eq(efficiency["cost"], extra * GameTypes.UNUSED_OPERATOR_BONUS)
	var unused: Dictionary = _find(analysis, "unused")
	assert_false(unused.is_empty(), "the Adder was never placed")
	assert_true(str(unused["what"]).contains("Kin [+]"))
	# Without a reference neither is reported.
	var plain: Dictionary = AttemptAnalysis.analyse(make_level(), won)
	assert_true(_find(plain, "efficiency").is_empty())
	assert_true(_find(plain, "unused").is_empty())


func test_combo_missed_uses_the_reference() -> void:
	var found: Dictionary = _level_with_optional_combo()
	if found.is_empty():
		fail("no shipped level has a solution that reaches an optional combo")
		return
	var level: LevelData = found["level"]
	var combo_id: String = found["combo"]
	# A clean 1-star win (perfect turn, nothing lost), so the list is short.
	var attempt: Dictionary = _won([_record(0)])
	var missed: Dictionary = {}
	var analysis: Dictionary = AttemptAnalysis.analyse(level, attempt)
	for item: Dictionary in analysis["mistakes"]:
		if str(item["kind"]) == "combo_missed" and str(item["what"]).contains(GameTypes.combo_name(StringName(combo_id))):
			missed = item
	assert_false(missed.is_empty(), "the combo the best play reaches is reported: %s" % str(_kinds(analysis)))
	assert_true(int(missed["cost"]) > 0)
	assert_eq(missed["cells"], [], "no cells: where to build it is not given away")
	# Triggered: no longer missed.
	attempt["combo_ids"] = [combo_id]
	var done: Dictionary = AttemptAnalysis.analyse(level, attempt)
	for item: Dictionary in done["mistakes"]:
		assert_false(str(item["kind"]) == "combo_missed" and str(item["what"]).contains(GameTypes.combo_name(StringName(combo_id))),
				"a triggered combo is not reported missed")


# ----------------------------------------------------------------------------
# Half-done combos
# ----------------------------------------------------------------------------

func test_half_combo_detection() -> void:
	var all: Array[String] = ["perfect_loop", "quantum_collapse", "fragment_gather_resolve", "full_spectrum"]
	var half: Dictionary = AttemptAnalysis._half_combo([MULTIPLIER], all)
	assert_eq(half["combo"], "quantum_collapse")
	assert_eq(half["missing"], 1)
	assert_eq(half["next_op"], SUBTRACTOR)
	# D, A: one short of Fragment-Gather-Resolve beats two short of Full Spectrum.
	var gather: Dictionary = AttemptAnalysis._half_combo([DIVIDER, ADDER], all)
	assert_eq(gather["combo"], "fragment_gather_resolve")
	assert_eq(gather["missing"], 1)
	# D, A, M: one short of Full Spectrum.
	assert_eq(AttemptAnalysis._half_combo([DIVIDER, ADDER, MULTIPLIER], all)["combo"], "full_spectrum")
	# Only the END of the history counts: S, A is on the way to Perfect Loop.
	assert_eq(AttemptAnalysis._half_combo([SUBTRACTOR, ADDER], all)["combo"], "perfect_loop")
	# A finished or unrelated history is not half done.
	assert_true(AttemptAnalysis._half_combo([ADDER, SUBTRACTOR], all).is_empty())
	assert_true(AttemptAnalysis._half_combo([], all).is_empty())
	# Combos that are not worth finishing are skipped.
	assert_true(AttemptAnalysis._half_combo([MULTIPLIER], ["perfect_loop"] as Array[String]).is_empty())


func test_half_combo_in_an_attempt() -> void:
	var record: Dictionary = _record(0, {"collected_points": 40,
			"endings": [{"chain": [MULTIPLIER], "cell": [3, 3], "end": "collect", "count": 4}]})
	var half: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt([record])), "half_combo")
	assert_false(half.is_empty())
	assert_eq(half["cells"], [[3, 3]], "the last operator of the history")
	assert_eq(half["count"], 4)
	# Bonus + the points the combo multiplier would have added.
	assert_eq(half["cost"], 75 + 40 * (2 - 1))
	assert_true(str(half["what"]).contains("one operator short of Quantum Collapse"), str(half["what"]))
	assert_true(str(half["try"]).contains("Tide [-]"))


func test_half_combo_needs_the_operators_in_stock() -> void:
	var level: LevelData = make_level({"operators_available": {"adder": 2, "multiplier": 2}})
	var record: Dictionary = _record(0, {"endings": [{"chain": [MULTIPLIER], "cell": [3, 3], "end": "collect", "count": 1}]})
	assert_true(_find(AttemptAnalysis.analyse(level, _attempt([record])), "half_combo").is_empty(),
			"no Subtractor in stock: Quantum Collapse cannot be finished")


func test_adder_hint_on_a_half_perfect_loop_start() -> void:
	# D then nothing: the next operator of Fragment-Gather-Resolve is an Adder.
	var record: Dictionary = _record(0, {"endings": [{"chain": [DIVIDER], "cell": [2, 3], "end": "exit", "count": 2}]})
	var half: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt([record])), "half_combo")
	assert_false(half.is_empty())
	assert_true(str(half["try"]).contains("only counts when two or more particles"), str(half["try"]))


# ----------------------------------------------------------------------------
# Merging, ranking, cap, determinism
# ----------------------------------------------------------------------------

func test_repeats_on_the_same_cell_merge() -> void:
	var turns: Array = []
	for turn: int in 3:
		turns.append(_record(turn, {"lost": 1, "perfect": false,
				"losses": [{"reason": "exit", "cell": [6, 3], "at": [7, 3], "type": RED, "count": 1, "density": 2}]}))
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt(turns))
	var exits: int = 0
	for mistake: Dictionary in analysis["mistakes"]:
		if str(mistake["kind"]) == "exit":
			exits += 1
			assert_eq(mistake["turns"], [1, 2, 3])
			assert_eq(mistake["count"], 3)
			assert_eq(mistake["cost"], 3 * 2 * GameTypes.POINTS_PER_DENSITY)
			assert_eq(mistake["turn_text"], "on turns 1-3")
			assert_true(str(mistake["what"]).contains("3 particles (6 density)"), str(mistake["what"]))
	assert_eq(exits, 1, "one merged entry")
	assert_eq(_find(analysis, "perfect")["turns"], [1, 2, 3], "the perfect-turn misses merge too")


func test_ranking_win_blockers_then_cost() -> void:
	var record: Dictionary = _record(0, {"lost": 2, "perfect": false, "losses": [
		{"reason": "exit", "cell": [6, 3], "at": [7, 3], "type": RED, "count": 1, "density": 1},
		{"reason": "wall", "cell": [2, 2], "at": [2, 1], "type": RED, "count": 1, "density": 9},
	]})
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([record]))
	var kinds: Array[String] = _kinds(analysis)
	assert_eq(kinds[0], "collector", "what cost the win comes first")
	assert_true(kinds.find("wall") < kinds.find("exit"), "the costlier loss comes first: %s" % str(kinds))
	var costs: Array[int] = []
	for mistake: Dictionary in analysis["mistakes"]:
		if int(mistake["stars"]) == 0:
			costs.append(int(mistake["cost"]))
	for i: int in range(1, costs.size()):
		assert_true(costs[i - 1] >= costs[i], "costs fall: %s" % str(costs))


func test_list_is_capped_with_and_more() -> void:
	var losses: Array = []
	for y: int in 7:
		for x: int in 2:
			losses.append({"reason": "wall", "cell": [x, y], "at": [x, y], "type": RED, "count": 1, "density": 1})
	var record: Dictionary = _record(0, {"lost": losses.size(), "perfect": false, "losses": losses})
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([record]))
	var shown: Array = analysis["mistakes"]
	assert_eq(shown.size(), AttemptAnalysis.MAX_SHOWN)
	assert_eq(int(analysis["more"]), int(analysis["total"]) - AttemptAnalysis.MAX_SHOWN)
	assert_true(int(analysis["more"]) > 0)
	assert_eq(analysis["more_text"], "And %d more smaller notes." % int(analysis["more"]))
	# The board gets a marker for every mistake with a cell, not only the shown ones.
	assert_true((analysis["markers"] as Array).size() >= losses.size(), "markers cover the hidden mistakes too")


func _strings_in(value: Variant, out: PackedStringArray) -> void:
	if value is String:
		out.append(value)
	elif value is Dictionary:
		for key: Variant in (value as Dictionary).keys():
			_strings_in((value as Dictionary)[key], out)
	elif value is Array:
		for item: Variant in value:
			_strings_in(item, out)


## Words that blame the player (spec 15.39, design Part F). "Lost" stays a
## particle term, so only the level being lost is checked.
const BLAME_WORDS: Array[String] = ["mistake", "wrong", "failed", "level is lost", "level was lost"]


## Fails `texts` when one of them holds a BLAME_WORDS entry.
func _expect_no_blame(texts: PackedStringArray, what: String) -> void:
	var joined: String = " ".join(texts).to_lower()
	for word: String in BLAME_WORDS:
		assert_false(joined.contains(word), "no '%s' in %s: %s" % [word, what, joined.left(300)])


## Spec 15.39 (Part F): the analysis speaks of notes, never of blame. The
## sample holds every loss kind that has its own words (wall, exit, an
## Observer that turns particles away, a loop) and both chaos endings.
func test_no_blame_words() -> void:
	var losses: Array = []
	for x: int in 3:
		losses.append({"reason": "wall", "cell": [x, 1], "at": [x, 1], "type": RED, "count": 1, "density": 1})
	var record: Dictionary = _record(0, {"lost": losses.size(), "perfect": false, "losses": losses})
	var analysis: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([record]))
	assert_true((analysis["mistakes"] as Array).size() >= 3, "a sample with 3 notes")
	var texts: PackedStringArray = PackedStringArray()
	_strings_in(analysis.get("mistakes", []), texts)
	texts.append(str(analysis.get("star_line", "")))
	texts.append(str(analysis.get("more_text", "")))
	var others: Array = [
		{"reason": "rejected", "cell": [6, 3], "at": [6, 3], "type": BLUE, "count": 1, "density": 1},
		{"reason": "exit", "cell": [6, 1], "at": [7, 1], "type": BLUE, "count": 1, "density": 1},
		{"reason": "timeout", "cell": [2, 2], "at": [2, 2], "type": RED, "count": 2, "density": 4},
	]
	var other_record: Dictionary = _record(0, {"lost": others.size(), "perfect": false, "losses": others, "timed_out": true})
	var other: Dictionary = AttemptAnalysis.analyse(make_level(), _attempt([other_record]))
	for kind: String in ["rejected", "exit", "timeout"]:
		assert_false(_find(other, kind).is_empty(), "the sample has a %s loss: %s" % [kind, _kinds(other)])
	_strings_in(other.get("mistakes", []), texts)
	texts.append(AttemptAnalysis.star_line(false, 0, 0, 1000, 2000))
	texts.append(AttemptAnalysis.star_line(true, 3, 3000, 1000, 2850))
	for ending: Array in [["overload", 97.0], ["stasis", 3.0]]:
		var ended: Dictionary = AttemptAnalysis.analyse(make_level({"entropy": entropy_dict()}),
				_attempt([_record(0), _record(1)], {"outcome": ending[0], "chaos": ending[1], "entropy_enabled": true}))
		assert_false(_find(ended, str(ending[0])).is_empty(), "the sample has a %s ending" % ending[0])
		_strings_in(ended.get("mistakes", []), texts)
		texts.append(str(ended.get("star_line", "")))
	_expect_no_blame(texts, "the analysis text")


## Spec 15.39: the result screen's explanation of a try that was not won
## says the level ended, never that it was lost.
func test_failure_explanation_has_no_blame_words() -> void:
	var summaries: Array[Dictionary] = [
		{"chaos": 97.0, "turns_played": 2, "turns_total": 3, "lost_total": 2},
		{"chaos": 97.0, "lost_total": 0},
		{"chaos": 3.0, "turns_played": 2, "turns_total": 3},
		{"chaos": 3.0},
		{},
	]
	for outcome: StringName in [GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS]:
		for summary: Dictionary in summaries:
			var told: Dictionary = LevelComplete.explain_failure(outcome, summary)
			var texts: PackedStringArray = PackedStringArray([str(told["heading"]), str(told["lead"])])
			for line: String in told["reasons"]:
				texts.append(line)
			for line: String in told["tips"]:
				texts.append(line)
			_expect_no_blame(texts, "explain_failure(%s, %s)" % [outcome, summary])
	var over: Dictionary = LevelComplete.explain_failure(GameTypes.OUTCOME_OVERLOAD, summaries[0])
	assert_true(str(over["reasons"][0]).contains("a level ends there as soon as chaos is that high"), str(over["reasons"]))
	var under: Dictionary = LevelComplete.explain_failure(GameTypes.OUTCOME_STASIS, summaries[2])
	assert_true(str(under["reasons"][0]).contains("a level ends there as soon as chaos is that low"), str(under["reasons"]))


func test_analysis_is_deterministic() -> void:
	var record: Dictionary = _record(0, {"lost": 3, "perfect": false, "losses": [
		{"reason": "wall", "cell": [1, 1], "at": [1, 0], "type": RED, "count": 1, "density": 1},
		{"reason": "wall", "cell": [2, 1], "at": [2, 0], "type": RED, "count": 1, "density": 1},
		{"reason": "exit", "cell": [6, 1], "at": [7, 1], "type": BLUE, "count": 1, "density": 1},
	]})
	var attempt: Dictionary = _attempt([record])
	var first: Dictionary = AttemptAnalysis.analyse(make_level(), attempt)
	for i: int in 3:
		assert_eq(AttemptAnalysis.analyse(make_level(), attempt.duplicate(true)), first, "run %d" % i)
	# Same cost, same turn: kind order then cell decide.
	var kinds: Array[String] = _kinds(first)
	assert_true(kinds.find("wall") < kinds.find("exit"))


func test_result_is_plain_data() -> void:
	var session: GameSession = make_session({"obstacles": [{"position": [4, 3], "type": "wall"}]})
	session.resolve_pulse()
	var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
	var text: String = var_to_str(analysis)
	assert_false(text.contains("Vector2i"), "cells are [x, y] Arrays")
	assert_false(text.contains("Object("), "no objects")
	for marker: Dictionary in analysis["markers"]:
		assert_true(marker.has("turn") and marker.has("cells") and marker.has("kind") and marker.has("text"))


# ----------------------------------------------------------------------------
# No spoilers
# ----------------------------------------------------------------------------

func test_never_reveals_the_solution() -> void:
	var checked: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		if not level.is_valid() or not level.has_solution:
			continue
		# A plausible near miss: the solution with the last action of every turn left out.
		var session: GameSession = GameSession.create(level)
		var guard: int = 0
		while not session.is_finished and guard < 50:
			guard += 1
			var actions: Array = level.solution_actions(session.turn_index)
			if actions.size() > 1:
				actions = actions.slice(0, actions.size() - 1)
			session.apply_actions(actions)
			session.resolve_pulse()
		var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
		# Cells the attempt itself produced, plus the collectors.
		var allowed: Dictionary = {}
		for collector_def: LevelData.CollectorDef in level.collectors:
			allowed["%d,%d" % [collector_def.pos.x, collector_def.pos.y]] = true
		for record: Dictionary in session.turn_records:
			for entry: Array in record["arrangement"]:
				allowed["%d,%d" % [int(entry[1]), int(entry[2])]] = true
			for list_key: String in ["losses", "capped", "endings"]:
				for item: Dictionary in record[list_key]:
					var cell: Array = item["cell"]
					allowed["%d,%d" % [int(cell[0]), int(cell[1])]] = true
		var texts: PackedStringArray = PackedStringArray([str(analysis["turn_gap_text"]), str(analysis["more_text"])])
		for mistake: Dictionary in analysis["mistakes"]:
			for cell: Array in mistake["cells"]:
				assert_true(allowed.has("%d,%d" % [int(cell[0]), int(cell[1])]), "level %d: mistake cell %s comes from the attempt" % [n, str(cell)])
			for key: String in ["what", "try", "note", "place"]:
				texts.append(str(mistake[key]))
		for marker: Dictionary in analysis["markers"]:
			for cell: Array in marker["cells"]:
				assert_true(allowed.has("%d,%d" % [int(cell[0]), int(cell[1])]), "level %d: marker cell %s comes from the attempt" % [n, str(cell)])
			texts.append(str(marker["text"]))
		var all_text: String = "\n".join(texts)
		# No cell the solution uses but the attempt did not is ever named.
		for entry: Dictionary in level.solution:
			for action: Dictionary in entry.get("actions", []):
				for key: String in ["pos", "to"]:
					if not action.has(key):
						continue
					var pos: Array = action[key]
					if allowed.has("%d,%d" % [int(pos[0]), int(pos[1])]):
						continue
					assert_false(all_text.contains(AttemptAnalysis.cell_text(pos) + ")") or all_text.contains(AttemptAnalysis.cell_text(pos) + " ")
							or all_text.contains(AttemptAnalysis.cell_text(pos) + "."),
							"level %d: the solution's cell %s is not named" % [n, str(pos)])
		assert_false(all_text.contains("facing"), "level %d: no directions" % n)
		checked += 1
	assert_true(checked > 0, "at least one level was checked")


# ----------------------------------------------------------------------------
# Star line, turn gaps, text helpers
# ----------------------------------------------------------------------------

func test_star_line() -> void:
	assert_true(AttemptAnalysis.star_line(false, 0, 0, 100, 200).begins_with("No stars this time"))
	assert_eq(AttemptAnalysis.star_line(true, 1, 70, 100, 200), "30 points short of 2 stars (100 needed).")
	assert_eq(AttemptAnalysis.star_line(true, 2, 2820, 1000, 2850), "30 points short of 3 stars (2,850 needed).")
	assert_eq(AttemptAnalysis.star_line(true, 3, 3000, 1000, 2850), "Nothing to note.")


func test_turn_gaps_against_the_best_known_play() -> void:
	var level: LevelData = _level_with_solution()
	var reference: Dictionary = AttemptAnalysis.play_reference(level)
	var best: int = int((reference["turns"] as Array)[0]["score_gained"])
	var analysis: Dictionary = AttemptAnalysis.analyse(level, _attempt([_record(0, {"score_gained": best - 25})]))
	var gaps: Array = analysis["turn_gaps"]
	assert_eq(gaps.size(), 1)
	assert_eq(gaps[0]["gap"], 25)
	assert_eq(analysis["turn_gap_text"], "Points behind the best known play: 25 on turn 1.")
	var none: Dictionary = AttemptAnalysis.analyse(level, _attempt([]))
	assert_eq(none["turn_gap_text"], "Turn 1 was never played.")


func test_text_helpers() -> void:
	assert_eq(AttemptAnalysis.turns_text([2]), "turn 2")
	assert_eq(AttemptAnalysis.turns_text([3, 1, 2]), "turns 1-3")
	assert_eq(AttemptAnalysis.turns_text([1, 3, 5]), "turns 1, 3 and 5")
	assert_eq(AttemptAnalysis.turns_text([1, 2, 4]), "turns 1-2 and 4")
	assert_eq(AttemptAnalysis.turns_text([]), "")
	assert_eq(AttemptAnalysis.cell_text([4, 1]), "row 2, column 5")
	assert_eq(AttemptAnalysis.cell_text([]), "")


# ----------------------------------------------------------------------------
# GameSession's attempt record
# ----------------------------------------------------------------------------

func test_session_records_every_turn() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [1, 1])],
		"collection_zones": [collector([6, 3], ["red"], 5)],
	})
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(3, 3), RIGHT))
	session.resolve_pulse()
	session.begin_plan()
	session.resolve_pulse()
	assert_eq(session.turn_records.size(), 2)
	var first: Dictionary = session.turn_records[0]
	assert_eq(first["turn"], 0)
	assert_eq(first["arrangement"], [[SUBTRACTOR, 3, 3, 1, 0]])
	assert_eq(first["emitted"], 1)
	var record: Dictionary = session.get_attempt_record()
	assert_eq(record["turns_played"], 2)
	assert_eq((record["turns"] as Array).size(), 2)
	assert_eq(record["outcome"], String(session.outcome))
	assert_eq((record["zones"] as Array)[0]["pos"], [6, 3])
	# The record is a copy: changing it does not touch the session.
	(record["turns"] as Array).clear()
	assert_eq(session.turn_records.size(), 2)


func test_previews_do_not_add_records() -> void:
	var session: GameSession = make_session()
	session.preview_pulse()
	assert_eq(session.turn_records.size(), 0)
	session.resolve_pulse()
	assert_eq(session.turn_records.size(), 1)


# ----------------------------------------------------------------------------
# The missed pattern points at a mistake row only when that row covers it
# ----------------------------------------------------------------------------

func test_pattern_points_only_at_a_row_with_all_its_turns() -> void:
	var row: Dictionary = {"kind": "perfect", "turns": [4]}
	assert_false(AttemptAnalysis._covers_turns(row, {"kind": "perfect", "turns": [2, 4]}), "turn 2 is not in the row: the pattern keeps its own advice")
	assert_true(AttemptAnalysis._covers_turns(row, {"kind": "perfect", "turns": [4]}), "the row names every turn of the pattern")
	assert_true(AttemptAnalysis._covers_turns({"kind": "perfect", "turns": [2, 3, 4]}, {"turns": [2, 4]}), "a wider row covers it")
	assert_true(AttemptAnalysis._covers_turns(row, {"kind": "perfect"}), "a pattern without turns is covered by any row")


# ----------------------------------------------------------------------------
# Waiting Observers (spec 15.29)
# ----------------------------------------------------------------------------

## Two Observers, no operators: O1 at [6, 3] takes the red Emitter of row 3
## (every wave); O2 at [6, 5] is waiting (required `required`) and is fed by
## the red Emitter of row 5 only on the waves `feed` lists. Red is emitted
## every wave, so O2 gains a mark on each wave it is not fed. Played out.
func _waiting_attempt(feed: Array, required: int) -> Dictionary:
	var waiting_zone: Dictionary = collector([6, 5], ["red"], required)
	waiting_zone["waiting"] = true
	var main_wave: Array = []
	for i: int in feed.size():
		main_wave.append(1)
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", main_wave), source([0, 5], "red", "right", feed)],
		"collection_zones": [collector([6, 3], ["red"], feed.size()), waiting_zone],
		"operators_available": {},
	})
	while not session.is_finished:
		session.resolve_pulse()
	return {"session": session, "analysis": AttemptAnalysis.analyse_session(session)}


func test_waiting_shortfall_explained() -> void:
	# Waves 1 and 2 pass O2 by (two marks), wave 3 brings 1: 1 of 1 + 2.
	var played: Dictionary = _waiting_attempt([0, 0, 1], 1)
	var session: GameSession = played["session"]
	assert_eq(session.outcome, GameTypes.OUTCOME_INCOMPLETE)
	assert_eq(session.zone_need(1), 3)
	var analysis: Dictionary = played["analysis"]
	var item: Dictionary = _find(analysis, "collector")
	assert_false(item.is_empty(), "the Observer shortfall is listed")
	assert_eq(item["cells"], [[6, 5]], "the collector's own cell only")
	assert_eq(item["count"], 2, "short by its need, not its base amount")
	assert_true(str(item["what"]).contains("received 1 of 3 density"), str(item["what"]))
	var sentence: String = "O2 waited on wave 1 and wave 2 and asked for 2 more. Try reaching it in an earlier wave."
	assert_true(str(item["note"]).contains(sentence), str(item["note"]))
	# No cell but the Observers' is ever named or marked.
	for mistake: Dictionary in analysis["mistakes"]:
		for cell: Array in mistake["cells"]:
			assert_true(cell == [6, 5] or cell == [6, 3], "mistake cell %s is a collector's" % str(cell))
	for marker: Dictionary in analysis["markers"]:
		for cell: Array in marker["cells"]:
			assert_true(cell == [6, 5] or cell == [6, 3], "marker cell %s is a collector's" % str(cell))


func test_waiting_sentence_only_when_the_marks_explain_it() -> void:
	# Required 3: 1 of 3 + 2 is short by 4, more than its two marks.
	var analysis: Dictionary = _waiting_attempt([0, 0, 1], 3)["analysis"]
	var item: Dictionary = _find(analysis, "collector")
	assert_false(item.is_empty())
	assert_eq(item["count"], 4)
	assert_false(str(item["note"]).contains("waited"), str(item["note"]))
	# A zone that is not waiting never gets it either.
	var plain: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt([_record(0, {"zone_delivered": [0]})])), "collector")
	assert_false(str(plain["note"]).contains("waited"))


func test_waiting_sentence_names_only_the_marks_still_standing() -> void:
	# Wave 1 passes O1 by (1 mark), wave 2 feeds it (paid back, 0), waves 3
	# and 4 pass it by (2 marks), wave 5 leaves it 2 short: only waves 3 and 4
	# are named, as many waves as marks.
	var turns: Array = []
	var marks: Array[int] = [1, 0, 1, 2, 2]
	for i: int in marks.size():
		turns.append(_record(i, {"waiting_after": [marks[i]]}))
	var zone: Dictionary = {"zone_index": 0, "pos": [6, 3], "delivered": 1, "required": 1, "waiting": 2, "need": 3}
	var item: Dictionary = _find(AttemptAnalysis.analyse(make_level(), _attempt(turns, {"zones": [zone]})), "collector")
	assert_false(item.is_empty())
	assert_eq(item["count"], 2)
	var sentence: String = "O1 waited on wave 3 and wave 4 and asked for 2 more. Try reaching it in an earlier wave."
	assert_true(str(item["note"]).contains(sentence), str(item["note"]))


func test_waves_marked_follows_rises_and_falls() -> void:
	var records: Array = []
	var marks: Array[int] = [1, 2, 1, 1, 2, 0, 1]
	for i: int in marks.size():
		records.append({"turn": i, "waiting_after": [0, marks[i]]})
	assert_eq(AttemptAnalysis._waves_marked(records, 1), [7], "the falls repaid waves 5, 2 and 1")
	assert_eq(AttemptAnalysis._waves_marked(records, 0), [], "a zone with no marks")
	assert_eq(AttemptAnalysis._waves_marked(records.slice(0, 5), 1), [1, 5], "wave 2's mark was paid back on wave 3")


# ----------------------------------------------------------------------------
# Final review fix wave (2026-12-18)
# ----------------------------------------------------------------------------

## Level 5's stored Kin plus one idle Kin at [2, 0]: a 2-star win on a level
## that stars by pieces. Its analysis names nothing (R2): no notes, markers,
## pattern or turn gap, and no point text anywhere.
func test_pieces_win_below_three_stars_has_no_notes() -> void:
	var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_1/level_05.json")
	assert_true(level.is_valid() and level.stars_by_pieces)
	var session: GameSession = GameSession.create(level)
	assert_true(session.apply_actions(level.solution_actions(0)))
	assert_true(session.place_operator(GameTypes.OpType.ADDER, Vector2i(2, 0), Vector2i.RIGHT))
	session.resolve_pulse()
	assert_eq(session.outcome, &"win")
	assert_eq(session.stars, 2, "one piece over the best: 2 stars")
	var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
	assert_false(analysis["full_score"])
	assert_eq((analysis["mistakes"] as Array).size(), 0, str(_kinds(analysis)))
	assert_eq((analysis["markers"] as Array).size(), 0)
	assert_eq((analysis["pattern"] as Dictionary).size(), 0)
	assert_eq(analysis["turn_gap_text"], "")
	assert_eq(analysis["star_line"], "")
	var texts: PackedStringArray = PackedStringArray()
	_strings_in(analysis, texts)
	for text: String in texts:
		assert_false(text.to_lower().contains("point"), "no point text: %s" % text)


## An early end (an Observer over before the last wave) lists only what
## ended it: the too_many row, never a short row for an Observer whose waves
## never came, a required combo or the last turn's chaos (sim F2).
func test_early_over_lists_only_too_many() -> void:
	var level: LevelData = make_level({
		"collection_zones": [collector([6, 3], ["red"], 2), collector([6, 5], ["red"], 3)],
		"turns": 3, "required_combos": ["perfect_loop"], "entropy": entropy_dict(),
		"sources": [source([0, 3], "red", "right", [3, 0, 0]), source([0, 5], "red", "right", [0, 1, 2])]})
	var record: Dictionary = _record(0, {"zone_delivered": [3, 0], "chaos_after": 80.0, "in_equilibrium": false})
	var attempt: Dictionary = _attempt([record], {
		"turns_played": 1, "turns_total": 3, "entropy_enabled": true, "chaos": 80.0,
		"zones": [
			{"zone_index": 0, "pos": [6, 3], "delivered": 3, "required": 2, "waiting": 0, "need": 2},
			{"zone_index": 1, "pos": [6, 5], "delivered": 0, "required": 3, "waiting": 0, "need": 3}]})
	var analysis: Dictionary = AttemptAnalysis.analyse(level, attempt)
	var kinds: Array[String] = _kinds(analysis)
	assert_eq(kinds[0], AttemptAnalysis.KIND_TOO_MANY, str(kinds))
	assert_false(kinds.has(AttemptAnalysis.KIND_COLLECTOR), "no short row: %s" % str(kinds))
	assert_false(kinds.has(AttemptAnalysis.KIND_REQUIRED), "no required-combo row: %s" % str(kinds))
	for mistake: Dictionary in analysis["mistakes"]:
		if str(mistake["kind"]) == AttemptAnalysis.KIND_BALANCE:
			assert_false(str(mistake["what"]).contains("The last turn"), "no final balance row: %s" % str(mistake["what"]))
	# A cap row of a type that is short elsewhere does not cost the win then.
	var capped: Dictionary = _record(0, {"zone_delivered": [3, 0],
			"capped": [{"cell": [3, 3], "type": RED, "units": 2}]})
	var cap_attempt: Dictionary = attempt.duplicate(true)
	cap_attempt["turns"] = [capped]
	cap_attempt["entropy_enabled"] = false
	var cap_row: Dictionary = _find(AttemptAnalysis.analyse(level, cap_attempt), AttemptAnalysis.KIND_CAP)
	assert_false(cap_row.is_empty(), "the cap row is listed")
	assert_eq(int(cap_row.get("stars", -1)), 0, "a cap row does not cost the win after an early over")


## On a won attempt every Observer is exact, so a lost stream is no mistake
## (sending it in would make one over): no exit, wall, rejected or timeout row.
func test_won_attempt_has_no_loss_rows() -> void:
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [1]), source([0, 5], "red", "right", [1])],
		"collection_zones": [collector([6, 3], ["red"], 1)]})
	session.resolve_pulse()
	assert_eq(session.outcome, &"win")
	var analysis: Dictionary = AttemptAnalysis.analyse_session(session)
	if bool(analysis["full_score"]):
		var attempt: Dictionary = session.get_attempt_record()
		attempt["stars"] = 1
		analysis = AttemptAnalysis.analyse(session.level, attempt)
	for kind: String in [AttemptAnalysis.KIND_EXIT, AttemptAnalysis.KIND_WALL,
			AttemptAnalysis.KIND_REJECTED, AttemptAnalysis.KIND_TIMEOUT]:
		assert_true(_find(analysis, kind).is_empty(), "no %s row on a win: %s" % [kind, str(_kinds(analysis))])
	# The same stream on a try that is not won is still a note.
	var lost: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [1]), source([0, 5], "red", "right", [1])],
		"collection_zones": [collector([6, 3], ["red"], 2)]})
	lost.resolve_pulse()
	assert_false(_find(AttemptAnalysis.analyse_session(lost), AttemptAnalysis.KIND_EXIT).is_empty())


## The result lead after an early end names the turn it ended on, and the
## reasons name only the Observer that got too many: no chaos (chaos decides
## only after the last turn, sim F5), no short Observer whose waves never
## came, no required combo of an unplayed wave, no lost particles (final
## review 2026-12-18; the generic path, with no analysis).
func test_failure_lead_after_an_early_over() -> void:
	var summary: Dictionary = {"turns_played": 2, "turns_total": 4, "chaos": 90.0, "entropy_enabled": true,
		"lost_total": 3, "missing_required_combos": [&"perfect_loop"],
		"zones": [{"pos": [6, 3], "delivered": 5, "required": 4, "need": 4, "state": &"over"},
			{"pos": [6, 5], "delivered": 0, "required": 2, "need": 2, "state": &"short"}]}
	var told: Dictionary = LevelComplete.explain_failure(GameTypes.OUTCOME_INCOMPLETE, summary)
	assert_eq(told["lead"], "The try ended on turn 2 of 4: an Observer got too many.")
	assert_eq(told["reasons"].size(), 1, "only the too-many reason: %s" % str(told["reasons"]))
	assert_true(" ".join(told["reasons"]).contains("one more than it asks"), str(told["reasons"]))
	for reason: String in told["reasons"]:
		for word: String in ["Chaos ended", "0 of 2", "required combo", "lost"]:
			assert_false(reason.contains(word), "no '%s' after an early end: %s" % [word, reason])
	for tip: String in told["tips"]:
		assert_false(tip.contains("Check that particles reach") or tip.contains("one particle has to pass"), tip)
	summary["turns_played"] = 4
	var played: Dictionary = LevelComplete.explain_failure(GameTypes.OUTCOME_INCOMPLETE, summary)
	assert_eq(played["lead"], "All 4 turns were played, but not every goal was met.")
	var reasons: String = " ".join(played["reasons"])
	assert_true(reasons.contains("Chaos ended"), "after the last turn chaos is a reason")
	for word: String in ["0 of 2", "required combo", "lost"]:
		assert_true(reasons.contains(word), "after the last turn '%s' is a reason: %s" % [word, reasons])
