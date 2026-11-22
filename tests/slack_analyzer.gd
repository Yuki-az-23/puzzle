extends RefCounted
## The measurements behind tests/level_slack.gd: how much room a level leaves
## a player who does not know its stored solution (fairness rules F2, F3 and
## F4). Plain functions, so they can be reused and unit-tested.
##
##     const SlackAnalyzer := preload("res://tests/slack_analyzer.gd")
##     var report: Dictionary = SlackAnalyzer.analyze(level, {"samples": 6000, "seconds": 40})
##     for line: String in SlackAnalyzer.report_lines(report): print(line)
##     print(SlackAnalyzer.table_line(report))
##
## A LAYOUT is a PackedInt32Array with four numbers per operator: its type
## (GameTypes.OpType), x, y and direction index into DIRS (up, right, down,
## left). A layout never uses more operators of a type than the level stocks.
##
## WHAT analyze() MEASURES
##   solution   solution_slack(): the stored solution's chaos at the end of
##              every turn, how far inside each edge of the equilibrium zone
##              it ends, and how close it ever comes to the overload and
##              stagnation thresholds; what it delivers against each
##              Observer's need ("required" + waiting marks, spec 15.29).
##   static     search_static(): layouts placed once on turn 0 and never
##              touched. When there are at most EXACT_FACTOR * `samples`
##              layouts of 1..stock operators on free cells with four
##              facings, ALL are played (exact). Otherwise `samples` layouts are built at random the
##              way a player builds one: an operator goes on a cell the
##              particles pass (or next to one), the paths are traced again
##              with it in place, the next operator goes on the new paths,
##              and so on; then a local search (move, turn, swap, add or
##              remove one operator of the best layouts so far) spends
##              `samples` * CLIMB_SHARE more plays looking for winners the
##              random draw missed; then `samples` * NEAR_SHARE layouts one
##              or two such changes away from an arrangement the stored
##              solution uses are played ("near the stored arrangements":
##              how much an imperfect copy of the solution is forgiven).
##              On a big board with several operators the first two parts
##              can miss winners that exist, so "none found" means "rare or
##              none", not "none". It reports how many win in each part,
##              the best, median and lowest winning score, the range of
##              final chaos among winners, and three winners that differ
##              from each other as much as possible.
##   one move   search_one_move(): only when no static layout wins (or when
##              asked for): the best static layouts, plus ONE player action
##              (move, turn, remove or place one operator) before one later
##              wave.
##   stars      the lowest winning score found against the star thresholds,
##              all as a share of the best known score.
## Everything is deterministic for a given `seed`, except that `seconds`
## (a time limit per level) can cut a slow search short: the report says how
## many layouts were really played.
##
## analyze() options: samples (int, default 6000), seconds (float, default
## 40), seed (int, default 1), search (bool, default true: false measures
## the solution only), one_move (bool, default false: true runs the one-move
## search even when static layouts win), wins (int, default 3: winners
## printed).

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## F3: the stored solution ends at least this far inside both zone edges...
const F3_EDGE: float = 8.0
## ... and stays at least this far from overload and stagnation every turn.
const F3_THRESHOLD: float = 10.0
## F4: star thresholds as a share of the best known score (low, high).
const F4_ONE_STAR: Vector2 = Vector2(0.35, 0.45)
const F4_TWO_STAR: Vector2 = Vector2(0.65, 0.70)
const F4_THREE_STAR: Vector2 = Vector2(0.88, 0.92)

## Every layout is played (no sampling) when at most `samples` times this
## many exist.
const EXACT_FACTOR: float = 3.0
## Local search plays, as a share of `samples`.
const CLIMB_SHARE: float = 0.5
## Plays of layouts near the stored arrangements, as a share of `samples`.
const NEAR_SHARE: float = 0.25
## The local search keeps this many of the best layouts to change.
const POOL_SIZE: int = 48
## Chance that a sampled operator goes on a path cell / next to one (else:
## any free cell).
const ON_PATH_CHANCE: float = 0.72
const NEAR_PATH_CHANCE: float = 0.2
## The one-move search starts from this many of the best static layouts and
## tries at most this many actions per layout and wave.
const ONE_MOVE_SEEDS: int = 30
const ONE_MOVE_ACTIONS: int = 160


# ----------------------------------------------------------------------------
# Whole analysis
# ----------------------------------------------------------------------------

## Everything about one level. Returns {number, name, valid: bool, level
## facts (grid, turns, stock, zone, thresholds, stars), solution:
## solution_slack(), static: search_static() or {}, one_move:
## search_one_move() or {}, best_known: int, seconds: float}.
static func analyze(level: LevelData, options: Dictionary = {}) -> Dictionary:
	var started: int = Time.get_ticks_msec()
	var report: Dictionary = {
		"number": 0, "name": "", "valid": false, "solution": {}, "static": {}, "one_move": {},
		"best_known": 0, "seconds": 0.0,
	}
	if level == null or not level.is_valid():
		return report
	report["valid"] = true
	report["number"] = level.number
	report["name"] = level.name
	report["grid"] = level.grid_size
	report["turns"] = level.turns
	report["stock"] = level.total_stock()
	report["stock_text"] = _stock_text(level)
	report["entropy"] = level.entropy_enabled
	report["zone"] = Vector2(level.equilibrium_min, level.equilibrium_max)
	report["thresholds"] = Vector2(level.stagnation_threshold, level.overload_threshold)
	report["start"] = level.entropy_start
	report["stars"] = Vector3i(level.star_1, level.star_2, level.star_3)
	report["required_combos"] = level.required_combos.size()
	var solution: Dictionary = solution_slack(level)
	report["solution"] = solution
	var best: int = int(solution.get("score", 0)) if bool(solution.get("won", false)) else 0
	if bool(options.get("search", true)):
		var samples: int = maxi(1, int(options.get("samples", 6000)))
		var seconds: float = maxf(1.0, float(options.get("seconds", 40.0)))
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(options.get("seed", 1)) * 1000003 + level.number
		var wins: int = maxi(1, int(options.get("wins", 3)))
		var force_one_move: bool = bool(options.get("one_move", false))
		var static_deadline: int = started + int(seconds * (700.0 if not force_one_move else 500.0))
		var found: Dictionary = search_static(level, samples, static_deadline, rng, wins)
		report["static"] = found
		best = maxi(best, int(found.get("best", 0)))
		if int(found["winners"]) == 0 or force_one_move:
			var seeds: Array = found["pool"]
			var moved: Dictionary = search_one_move(level, seeds, samples, started + int(seconds * 1000.0), rng, wins)
			report["one_move"] = moved
			best = maxi(best, int(moved.get("best", 0)))
	report["best_known"] = best
	report["seconds"] = float(Time.get_ticks_msec() - started) / 1000.0
	return report


# ----------------------------------------------------------------------------
# (a) The stored solution
# ----------------------------------------------------------------------------

## Plays the stored solution. Returns {played: bool, won: bool, outcome,
## score, stars, chaos: Array[float] (after every turn), to_min: float and
## to_max: float (how far inside the zone it ends; negative = outside),
## to_overload: float and to_stagnation: float (the closest any end of turn
## comes to each threshold), zones: [{delivered, required, need}], lost: int
## (particles lost), replans: int (later turns on which it changes the
## board), error: String}.
static func solution_slack(level: LevelData) -> Dictionary:
	var out: Dictionary = {
		"played": false, "won": false, "outcome": GameTypes.OUTCOME_NONE, "score": 0, "stars": 0,
		"chaos": [], "to_min": 0.0, "to_max": 0.0, "to_overload": 0.0, "to_stagnation": 0.0,
		"zones": [], "lost": 0, "replans": 0, "error": "",
	}
	if level == null or not level.is_valid() or not level.has_solution:
		out["error"] = "no stored solution"
		return out
	var session: GameSession = GameSession.create(level)
	var chaos: Array[float] = []
	var replans: int = 0
	while not session.is_finished:
		var actions: Array = level.solution_actions(session.turn_index)
		if session.turn_index > 0 and not actions.is_empty():
			replans += 1
		if not session.apply_actions(actions):
			out["error"] = "turn %d: %s" % [session.turn_index + 1, session.last_action_error]
			return out
		session.resolve_pulse()
		chaos.append(session.chaos)
	out["played"] = true
	out["won"] = session.outcome == GameTypes.OUTCOME_WIN
	out["outcome"] = session.outcome
	out["score"] = session.score
	out["stars"] = session.stars
	out["chaos"] = chaos
	out["lost"] = session.lost_total
	out["replans"] = replans
	var to_overload: float = 1000.0
	var to_stagnation: float = 1000.0
	for value: float in chaos:
		to_overload = minf(to_overload, level.overload_threshold - value)
		to_stagnation = minf(to_stagnation, value - level.stagnation_threshold)
	out["to_overload"] = to_overload
	out["to_stagnation"] = to_stagnation
	out["to_min"] = session.chaos - level.equilibrium_min
	out["to_max"] = level.equilibrium_max - session.chaos
	var zones: Array[Dictionary] = []
	for zone: Dictionary in session.zone_progress():
		zones.append({"delivered": zone["delivered"], "required": zone["required"], "need": zone["need"]})
	out["zones"] = zones
	return out


# ----------------------------------------------------------------------------
# Playing layouts
# ----------------------------------------------------------------------------

## Plays `layout` from turn 0. With `change_turn` >= 1 the board becomes
## `changed` before that turn's pulse. Returns {valid: bool (false: more
## operators than the stock, or a cell that is not free), won: bool,
## outcome: StringName, score: int, stars: int, chaos: float, turns: int,
## fitness: float (see fitness())}.
static func play(level: LevelData, layout: PackedInt32Array, change_turn: int = -1, changed: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	var session: GameSession = GameSession.create(level)
	if not _put(session, layout):
		return {"valid": false, "won": false, "outcome": GameTypes.OUTCOME_NONE, "score": 0, "stars": 0, "chaos": 0.0, "turns": 0, "fitness": -1.0}
	while not session.is_finished:
		if session.turn_index == change_turn:
			session.begin_plan()
			session.grid.clear_operators()
			if not _put(session, changed):
				return {"valid": false, "won": false, "outcome": GameTypes.OUTCOME_NONE, "score": 0, "stars": 0, "chaos": 0.0, "turns": 0, "fitness": -1.0}
		session.resolve_pulse()
	return _result(level, session)


## How good an attempt is, for the local search. A win is 1 + its score as a
## share of the 3-star threshold. Anything else is below 1: the share of the
## level it survived, times a mix of collector progress (half), how close
## the final chaos is to the equilibrium zone (three tenths) and required
## combos triggered (two tenths).
static func fitness(level: LevelData, session: GameSession) -> float:
	if session.outcome == GameTypes.OUTCOME_WIN:
		return 1.0 + float(session.score) / float(maxi(1, level.star_3))
	var progress: float = 0.0
	var zones: Array[Dictionary] = session.zone_progress()
	for zone: Dictionary in zones:
		progress += minf(1.0, float(zone["delivered"]) / float(maxi(1, int(zone["need"]))))
	progress /= float(maxi(1, zones.size()))
	var band: float = 1.0
	if session.entropy_enabled:
		var outside: float = maxf(0.0, maxf(level.equilibrium_min - session.chaos, session.chaos - level.equilibrium_max))
		band = 1.0 - minf(1.0, outside / 30.0)
	var combos: float = 1.0
	if not level.required_combos.is_empty():
		combos = 1.0 - float(session.missing_required_combos().size()) / float(level.required_combos.size())
	var survived: float = float(session.turn_index) / float(maxi(1, session.turns_total))
	return survived * (0.5 * progress + 0.3 * band + 0.2 * combos) * 0.99


## One text per layout, the same whatever the order of its operators.
static func layout_key(layout: PackedInt32Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(0, layout.size(), 4):
		parts.append("%02d.%02d.%d.%d" % [layout[i + 2], layout[i + 1], layout[i], layout[i + 3]])
	parts.sort()
	return "|".join(parts)


## How different two layouts are (the "distance" in the report): 1 for every
## operator, of either layout, that the other does not have on that cell
## with that type, and 0.25 for one that only faces another way. One
## operator on a different cell is therefore a distance of 2.
static func layout_distance(a: PackedInt32Array, b: PackedInt32Array) -> float:
	var in_b: Dictionary[String, int] = {}
	for i: int in range(0, b.size(), 4):
		in_b["%d.%d.%d" % [b[i], b[i + 1], b[i + 2]]] = b[i + 3]
	var distance: float = 0.0
	var shared: int = 0
	for i: int in range(0, a.size(), 4):
		var key: String = "%d.%d.%d" % [a[i], a[i + 1], a[i + 2]]
		if in_b.has(key):
			shared += 1
			if in_b[key] != a[i + 3]:
				distance += 0.25
		else:
			distance += 1.0
	distance += float(b.size() / 4 - shared)
	return distance


## The layout as the "actions" of a solution turn (place actions, row-major).
static func layout_actions(layout: PackedInt32Array) -> Array:
	var ops: Array = []
	for i: int in range(0, layout.size(), 4):
		ops.append([layout[i + 2], layout[i + 1], layout[i], layout[i + 3]])
	ops.sort()
	var actions: Array = []
	for op: Array in ops:
		actions.append({
			"op": "place", "type": GameTypes.op_type_key(int(op[2])), "pos": [int(op[1]), int(op[0])],
			"dir": GameTypes.dir_name(DIRS[int(op[3])]),
		})
	return actions


## The stored solution's arrangement for `turn` as a layout.
static func stored_layout(level: LevelData, turn: int) -> PackedInt32Array:
	var layout: PackedInt32Array = PackedInt32Array()
	for entry: Dictionary in HintPlanner.target_arrangement(level, turn):
		var pos: Vector2i = entry["pos"]
		layout.append_array(PackedInt32Array([int(entry["type"]), pos.x, pos.y, maxi(0, DIRS.find(entry["dir"]))]))
	return layout


# ----------------------------------------------------------------------------
# (b) Static layouts
# ----------------------------------------------------------------------------

## Layouts placed once on turn 0 (class description). `deadline` is a
## Time.get_ticks_msec() value after which the search stops. Returns
## {exact: bool (every layout was played), space: float (number of layouts
## that exist), sampled: int, sampled_wins: int, climbed: int, climbed_wins:
## int, near: int, near_wins: int (one or two changes away from a stored
## arrangement), winners: int (distinct, all parts), best: int, median: int, lowest: int,
## chaos_min: float, chaos_max: float, by_stars: [0, n1, n2, n3],
## lowest_stars: int, examples: [{layout, score, stars, chaos, from_stored:
## float (layout_distance to the stored turn-1 arrangement)}], pool:
## [layouts, best first: the best static layouts found, winners or not],
## best_fitness: float, stored_static: play() of the stored turn-1
## arrangement held for the whole level, timed_out: bool}.
static func search_static(level: LevelData, samples: int, deadline: int, rng: RandomNumberGenerator, wins: int = 3) -> Dictionary:
	var free: Array[Vector2i] = _free_cells(level)
	var space: float = _space_size(level, free.size())
	var seen: Dictionary[String, bool] = {}
	var winners: Array[Dictionary] = []
	var pool: Array[Dictionary] = []
	var out: Dictionary = {
		"exact": false, "space": space, "sampled": 0, "sampled_wins": 0, "climbed": 0, "climbed_wins": 0,
		"near": 0, "near_wins": 0, "winners": 0, "best": 0, "median": 0, "lowest": 0, "chaos_min": 0.0, "chaos_max": 0.0,
		"by_stars": [0, 0, 0, 0], "lowest_stars": 0, "examples": [], "pool": [], "best_fitness": 0.0,
		"stored_static": play(level, stored_layout(level, 0)), "timed_out": false,
	}
	if free.is_empty() or level.total_stock() <= 0:
		return out
	if space <= float(samples) * EXACT_FACTOR:
		# Small enough: play every layout there is.
		var all: Array[PackedInt32Array] = []
		_enumerate(level, free, 0, PackedInt32Array(), _stock(level), all)
		for layout: PackedInt32Array in all:
			if Time.get_ticks_msec() > deadline:
				out["timed_out"] = true
				break
			_consider(level, layout, seen, winners, pool)
			out["sampled"] = int(out["sampled"]) + 1
		out["exact"] = not bool(out["timed_out"])
		out["sampled_wins"] = winners.size()
	else:
		var paths: Dictionary[String, Dictionary] = {}
		var span: int = maxi(0, deadline - Time.get_ticks_msec())
		var half: int = deadline - span * 45 / 100
		var climb_end: int = deadline - span * 20 / 100
		var tries: int = 0
		while int(out["sampled"]) < samples and tries < samples * 4:
			tries += 1
			if Time.get_ticks_msec() > half:
				out["timed_out"] = true
				break
			var layout: PackedInt32Array = _sample(level, rng, free, paths)
			if _consider(level, layout, seen, winners, pool):
				out["sampled"] = int(out["sampled"]) + 1
		out["sampled_wins"] = winners.size()
		# Local search around the best layouts so far.
		var climb: int = int(float(samples) * CLIMB_SHARE)
		tries = 0
		while int(out["climbed"]) < climb and tries < climb * 4 and not pool.is_empty():
			tries += 1
			if Time.get_ticks_msec() > climb_end:
				out["timed_out"] = true
				break
			# Better layouts are picked more often.
			var pick: int = mini(pool.size() - 1, int(pow(rng.randf(), 2.0) * float(pool.size())))
			var parent: PackedInt32Array = pool[pick]["layout"]
			var child: PackedInt32Array = _mutate(level, parent, rng, free, paths)
			if _consider(level, child, seen, winners, pool):
				out["climbed"] = int(out["climbed"]) + 1
		out["climbed_wins"] = winners.size() - int(out["sampled_wins"])
		# One or two changes away from an arrangement the stored solution uses.
		var stored_layouts: Array[PackedInt32Array] = []
		var stored_keys: Dictionary[String, bool] = {}
		for turn: int in level.turns:
			var stored: PackedInt32Array = stored_layout(level, turn)
			if not stored.is_empty() and not stored_keys.has(layout_key(stored)):
				stored_keys[layout_key(stored)] = true
				stored_layouts.append(stored)
		# The stored arrangements themselves are not "another way to win".
		for key: String in stored_keys:
			seen[key] = true
		var near: int = int(float(samples) * NEAR_SHARE)
		var before: int = winners.size()
		tries = 0
		while int(out["near"]) < near and tries < near * 4 and not stored_layouts.is_empty():
			tries += 1
			if Time.get_ticks_msec() > deadline:
				out["timed_out"] = true
				break
			var parent: PackedInt32Array = stored_layouts[rng.randi_range(0, stored_layouts.size() - 1)]
			if _consider(level, _mutate(level, parent, rng, free, paths), seen, winners, pool):
				out["near"] = int(out["near"]) + 1
		out["near_wins"] = winners.size() - before
	_summarise(out, winners, wins, stored_layout(level, 0))
	var best_layouts: Array = []
	for entry: Dictionary in pool:
		best_layouts.append(entry["layout"])
	out["pool"] = best_layouts
	out["best_fitness"] = float(pool[0]["fitness"]) if not pool.is_empty() else 0.0
	return out


# ----------------------------------------------------------------------------
# (c) One move during the level
# ----------------------------------------------------------------------------

## The layouts of `seeds` (best first), each with ONE player action before
## one later wave: an operator moved to a cell on or next to the paths of
## that wave (keeping its facing), turned, removed, or one more placed from
## stock. At most `budget` lines are played, and none after `deadline`.
## Returns {tried: int, winners: int, best, median, lowest, chaos_min,
## chaos_max, by_stars, lowest_stars, examples: [{layout, turn: int,
## action: Dictionary (solution format), score, stars, chaos}], timed_out}.
static func search_one_move(level: LevelData, seeds: Array, budget: int, deadline: int, rng: RandomNumberGenerator, wins: int = 3) -> Dictionary:
	var out: Dictionary = {
		"tried": 0, "winners": 0, "best": 0, "median": 0, "lowest": 0, "chaos_min": 0.0, "chaos_max": 0.0,
		"by_stars": [0, 0, 0, 0], "lowest_stars": 0, "examples": [], "timed_out": false,
	}
	var winners: Array[Dictionary] = []
	var seen: Dictionary[String, bool] = {}
	var done: bool = false
	for seed_index: int in mini(seeds.size(), ONE_MOVE_SEEDS):
		if done:
			break
		var layout: PackedInt32Array = seeds[seed_index]
		for turn: int in range(1, level.turns):
			if int(out["tried"]) >= budget or Time.get_ticks_msec() > deadline:
				out["timed_out"] = Time.get_ticks_msec() > deadline
				done = true
				break
			var base: GameSession = GameSession.create(level)
			if not _put(base, layout):
				break
			for t: int in turn:
				base.resolve_pulse()
				if base.is_finished:
					break
			if base.is_finished:
				break
			base.begin_plan()
			var actions: Array[Dictionary] = _one_actions(level, base, layout, rng)
			for action: Dictionary in actions:
				if int(out["tried"]) >= budget:
					break
				var after: PackedInt32Array = action["after"]
				var key: String = "%s>%d>%s" % [layout_key(layout), turn, layout_key(after)]
				if seen.has(key):
					continue
				seen[key] = true
				var fork: GameSession = HintPlanner.fork_session(base)
				fork.grid.clear_operators()
				for i: int in range(0, after.size(), 4):
					fork.grid.place(after[i], Vector2i(after[i + 1], after[i + 2]), DIRS[after[i + 3]])
				while not fork.is_finished:
					fork.resolve_pulse()
				out["tried"] = int(out["tried"]) + 1
				if fork.outcome == GameTypes.OUTCOME_WIN:
					# The fork ignores stock, so its end-of-level bonus for unused
					# operators is right only because `after` respects the stock.
					winners.append({
						"layout": layout, "turn": turn, "action": action["action"], "after": after,
						"score": fork.score, "stars": fork.stars, "chaos": fork.chaos,
					})
	_summarise(out, winners, wins, PackedInt32Array())
	return out


# ----------------------------------------------------------------------------
# Report text
# ----------------------------------------------------------------------------

## The block of lines for one level (see tests/level_slack.gd for a sample).
static func report_lines(report: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if not bool(report["valid"]):
		lines.append("level is missing or invalid")
		return lines
	var grid: Vector2i = report["grid"]
	var zone: Vector2 = report["zone"]
	var thresholds: Vector2 = report["thresholds"]
	var entropy: bool = report["entropy"]
	lines.append("L%02d \"%s\"  %dx%d, %d turns, stock %d (%s), %s%s" % [
		int(report["number"]), str(report["name"]), grid.x, grid.y, int(report["turns"]), int(report["stock"]),
		str(report["stock_text"]),
		"zone %d-%d, start %d, fails at <=%d or >=%d" % [roundi(zone.x), roundi(zone.y), roundi(float(report["start"])), roundi(thresholds.x), roundi(thresholds.y)] if entropy else "no gauge",
		", %d required combo(s)" % int(report["required_combos"]) if int(report["required_combos"]) > 0 else ""])
	var solution: Dictionary = report["solution"]
	if not bool(solution["played"]):
		lines.append("  solution   NOT PLAYED: %s" % str(solution["error"]))
	else:
		var chaos_text: String = ""
		if entropy:
			var parts: PackedStringArray = PackedStringArray()
			var chaos: Array = solution["chaos"]
			for value: float in chaos:
				parts.append(_num(value))
			chaos_text = " | chaos after each turn %s" % " ".join(parts)
		var zone_parts: PackedStringArray = PackedStringArray()
		var zones: Array = solution["zones"]
		for zone_entry: Dictionary in zones:
			zone_parts.append("%d/%d" % [int(zone_entry["delivered"]), int(zone_entry.get("need", zone_entry["required"]))])
		lines.append("  solution   %s, %d points, %d stars%s | delivered %s, %d lost | re-plans %d of %d later turns" % [
			str(solution["outcome"]), int(solution["score"]), int(solution["stars"]), chaos_text,
			" ".join(zone_parts), int(solution["lost"]), int(solution["replans"]), maxi(0, int(report["turns"]) - 1)])
		if entropy:
			lines.append("  F3 slack   ends %s above the zone minimum and %s below its maximum (needs %d each: %s) | closest to overload %s, to stagnation %s (needs %d: %s)" % [
				_num(float(solution["to_min"])), _num(float(solution["to_max"])), roundi(F3_EDGE), _edge_verdict(solution),
				_num(float(solution["to_overload"])), _num(float(solution["to_stagnation"])), roundi(F3_THRESHOLD), _threshold_verdict(solution)])
	var found: Dictionary = report["static"]
	if not found.is_empty():
		var stored: Dictionary = found["stored_static"]
		var how: String = ""
		if bool(found["exact"]):
			how = "all %d layouts played: %d win" % [int(found["sampled"]), int(found["winners"])]
		else:
			how = "%d sampled along the paths: %d win (%s) | %d more by local search: %d win | %d near the stored arrangements: %d win | of about %s layouts%s" % [
				int(found["sampled"]), int(found["sampled_wins"]), _percent(float(found["sampled_wins"]), float(found["sampled"])),
				int(found["climbed"]), int(found["climbed_wins"]), int(found["near"]), int(found["near_wins"]), _big(float(found["space"])),
				" | TIME LIMIT hit" if bool(found["timed_out"]) else ""]
		lines.append("  F2 static  %s" % how)
		lines.append("             stored turn-1 arrangement held all level: %s, %d points, %d stars" % [
			str(stored["outcome"]), int(stored["score"]), int(stored["stars"])])
		if int(found["winners"]) > 0:
			lines.append("             winners: best %d, median %d, lowest %d points%s | stars 1/2/3: %s" % [
				int(found["best"]), int(found["median"]), int(found["lowest"]),
				" | final chaos %s to %s" % [_num(float(found["chaos_min"])), _num(float(found["chaos_max"]))] if entropy else "",
				_stars_text(found["by_stars"])])
			var examples: Array = found["examples"]
			for index: int in examples.size():
				var example: Dictionary = examples[index]
				var layout: PackedInt32Array = example["layout"]
				lines.append("     win %s   %d points, %d stars%s, distance %s from the stored arrangement: %s" % [
					char(65 + index), int(example["score"]), int(example["stars"]),
					", chaos %s" % _num(float(example["chaos"])) if entropy else "",
					_num(float(example["from_stored"])),
					JSON.stringify([{"turn": 0, "actions": layout_actions(layout)}], "", false)])
			if examples.size() < 3:
				lines.append("             (fewer than three winners that differ by a whole operator)")
		else:
			if bool(stored["won"]):
				lines.append("             NO OTHER static layout was found: only the stored arrangement, held all level, wins")
			else:
				lines.append("             NO static layout wins (best attempt reached %s of a win)" % _percent(float(found["best_fitness"]), 1.0))
	var moved: Dictionary = report["one_move"]
	if not moved.is_empty():
		lines.append("  one move   %d lines played (a best static layout + one action before a later wave): %d win%s" % [
			int(moved["tried"]), int(moved["winners"]), " | TIME LIMIT hit" if bool(moved["timed_out"]) else ""])
		if int(moved["winners"]) > 0:
			lines.append("             winners: best %d, median %d, lowest %d points%s | stars 1/2/3: %s" % [
				int(moved["best"]), int(moved["median"]), int(moved["lowest"]),
				" | final chaos %s to %s" % [_num(float(moved["chaos_min"])), _num(float(moved["chaos_max"]))] if entropy else "",
				_stars_text(moved["by_stars"])])
			var move_examples: Array = moved["examples"]
			for index: int in move_examples.size():
				var example: Dictionary = move_examples[index]
				var layout: PackedInt32Array = example["layout"]
				lines.append("     win %s   %d points, %d stars%s: %s" % [
					char(65 + index), int(example["score"]), int(example["stars"]),
					", chaos %s" % _num(float(example["chaos"])) if entropy else "",
					JSON.stringify([
						{"turn": 0, "actions": layout_actions(layout)},
						{"turn": int(example["turn"]), "actions": [example["action"]]}], "", false)])
	var best: int = int(report["best_known"])
	var stars: Vector3i = report["stars"]
	if best > 0:
		var lowest: Dictionary = _lowest_win(report)
		lines.append("  F4 stars   best known %d (stored %d) | 1_star %d = %s (aim %s) | 2_star %d = %s (aim %s) | 3_star %d = %s (aim %s)%s" % [
			best, int(solution.get("score", 0)),
			stars.x, _percent(float(stars.x), float(best)), _range_text(F4_ONE_STAR),
			stars.y, _percent(float(stars.y), float(best)), _range_text(F4_TWO_STAR),
			stars.z, _percent(float(stars.z), float(best)), _range_text(F4_THREE_STAR),
			"" if lowest.is_empty() else " | sloppiest win found %d = %s, %d star(s)" % [
				int(lowest["score"]), _percent(float(lowest["score"]), float(best)), int(lowest["stars"])]])
	lines.append("  (%.1f s)" % float(report["seconds"]))
	return lines


## Column titles for table_line().
static func table_header() -> String:
	return "level                         | solution end / zone   | edge  | thresh | static wins: sampled + search + near stored | one-move   | sloppiest | 1*/2*/3* of best"


## One line per level for the summary table.
static func table_line(report: Dictionary) -> String:
	if not bool(report["valid"]):
		return "L?? invalid"
	var solution: Dictionary = report["solution"]
	var entropy: bool = report["entropy"]
	var zone: Vector2 = report["zone"]
	var end_text: String = "no gauge"
	var edge_text: String = "-"
	var threshold_text: String = "-"
	if not bool(solution["played"]) or not bool(solution["won"]):
		end_text = "SOLUTION DOES NOT WIN"
	elif entropy:
		var chaos: Array = solution["chaos"]
		end_text = "%s in %d-%d" % [_num(float(chaos[chaos.size() - 1])), roundi(zone.x), roundi(zone.y)]
		edge_text = "%s %s" % [_num(minf(float(solution["to_min"]), float(solution["to_max"]))), "ok" if _edge_verdict(solution) == "ok" else "!!"]
		threshold_text = "%s %s" % [_num(minf(float(solution["to_overload"]), float(solution["to_stagnation"]))), "ok" if _threshold_verdict(solution) == "ok" else "!!"]
	var found: Dictionary = report["static"]
	var static_text: String = "not searched"
	if not found.is_empty():
		if bool(found["exact"]):
			static_text = "%d of all %d" % [int(found["winners"]), int(found["sampled"])]
		else:
			static_text = "%d/%d + %d/%d + %d/%d" % [
				int(found["sampled_wins"]), int(found["sampled"]), int(found["climbed_wins"]), int(found["climbed"]),
				int(found["near_wins"]), int(found["near"])]
		if int(found["winners"]) == 0:
			var stored_play: Dictionary = found["stored_static"]
			static_text += " ONLY STORED" if bool(stored_play["won"]) else " NONE"
	var moved: Dictionary = report["one_move"]
	var move_text: String = "-" if moved.is_empty() else "%d of %d" % [int(moved["winners"]), int(moved["tried"])]
	var best: int = int(report["best_known"])
	var stars: Vector3i = report["stars"]
	var lowest: Dictionary = _lowest_win(report)
	var lowest_text: String = "-" if lowest.is_empty() or best <= 0 else "%s %d*" % [_percent(float(lowest["score"]), float(best)), int(lowest["stars"])]
	var star_text: String = "-" if best <= 0 else "%s/%s/%s" % [
		_percent(float(stars.x), float(best)), _percent(float(stars.y), float(best)), _percent(float(stars.z), float(best))]
	return "L%02d %-25s | %-21s | %-5s | %-6s | %-43s | %-10s | %-9s | %s" % [
		int(report["number"]), str(report["name"]).left(25), end_text, edge_text, threshold_text, static_text, move_text, lowest_text, star_text]


# ----------------------------------------------------------------------------
# Internals: playing
# ----------------------------------------------------------------------------

## Places `layout` through the grid (stock is respected). False when an
## operator cannot be placed.
static func _put(session: GameSession, layout: PackedInt32Array) -> bool:
	for i: int in range(0, layout.size(), 4):
		if not session.grid.place(layout[i], Vector2i(layout[i + 1], layout[i + 2]), DIRS[layout[i + 3]]):
			return false
	return true


static func _result(level: LevelData, session: GameSession) -> Dictionary:
	return {
		"valid": true, "won": session.outcome == GameTypes.OUTCOME_WIN, "outcome": session.outcome,
		"score": session.score, "stars": session.stars, "chaos": session.chaos, "turns": session.turn_index,
		"fitness": fitness(level, session),
	}


## Plays `layout` unless it was played before. Winners go to `winners`, and
## the POOL_SIZE best layouts are kept in `pool`, best first. Returns true
## when it was new.
static func _consider(level: LevelData, layout: PackedInt32Array, seen: Dictionary[String, bool], winners: Array[Dictionary], pool: Array[Dictionary]) -> bool:
	if layout.is_empty():
		return false
	var key: String = layout_key(layout)
	if seen.has(key):
		return false
	seen[key] = true
	var result: Dictionary = play(level, layout)
	if not bool(result["valid"]):
		return false
	var entry: Dictionary = {"layout": layout, "fitness": float(result["fitness"]), "score": int(result["score"]), "stars": int(result["stars"]), "chaos": float(result["chaos"])}
	if bool(result["won"]):
		winners.append(entry)
	if pool.size() < POOL_SIZE or float(entry["fitness"]) > float(pool[pool.size() - 1]["fitness"]):
		var at: int = pool.size()
		while at > 0 and float(pool[at - 1]["fitness"]) < float(entry["fitness"]):
			at -= 1
		pool.insert(at, entry)
		if pool.size() > POOL_SIZE:
			pool.resize(POOL_SIZE)
	return true


## Fills the win statistics of `out` from `winners` and picks `wins`
## examples that differ as much as possible (the best score first).
static func _summarise(out: Dictionary, winners: Array[Dictionary], wins: int, stored: PackedInt32Array) -> void:
	out["winners"] = winners.size()
	if winners.is_empty():
		return
	var scores: Array[int] = []
	var by_stars: Array = [0, 0, 0, 0]
	var chaos_min: float = 1000.0
	var chaos_max: float = -1000.0
	var lowest: Dictionary = winners[0]
	var best: Dictionary = winners[0]
	for entry: Dictionary in winners:
		scores.append(int(entry["score"]))
		by_stars[clampi(int(entry["stars"]), 0, 3)] = int(by_stars[clampi(int(entry["stars"]), 0, 3)]) + 1
		chaos_min = minf(chaos_min, float(entry["chaos"]))
		chaos_max = maxf(chaos_max, float(entry["chaos"]))
		if int(entry["score"]) < int(lowest["score"]):
			lowest = entry
		if int(entry["score"]) > int(best["score"]):
			best = entry
	scores.sort()
	out["best"] = scores[scores.size() - 1]
	out["median"] = scores[scores.size() / 2]
	out["lowest"] = scores[0]
	out["lowest_stars"] = int(lowest["stars"])
	out["chaos_min"] = chaos_min
	out["chaos_max"] = chaos_max
	out["by_stars"] = by_stars
	# Examples: the best one, then whichever is furthest from those chosen.
	var chosen: Array[Dictionary] = [best]
	while chosen.size() < wins:
		var far: Dictionary = {}
		var far_distance: float = 0.99
		for entry: Dictionary in winners:
			var nearest: float = 1000.0
			for other: Dictionary in chosen:
				nearest = minf(nearest, _line_distance(entry, other))
			if nearest > far_distance or (nearest == far_distance and not far.is_empty() and int(entry["score"]) > int(far["score"])):
				far_distance = nearest
				far = entry
		if far.is_empty():
			break
		chosen.append(far)
	var examples: Array = []
	for entry: Dictionary in chosen:
		var example: Dictionary = entry.duplicate()
		var layout: PackedInt32Array = entry["layout"]
		example["from_stored"] = layout_distance(layout, stored)
		examples.append(example)
	out["examples"] = examples


## Distance between two winners: their layouts, plus (one-move lines) the
## layouts after the action and 1 when the action comes before another wave.
static func _line_distance(a: Dictionary, b: Dictionary) -> float:
	var layout_a: PackedInt32Array = a["layout"]
	var layout_b: PackedInt32Array = b["layout"]
	var distance: float = layout_distance(layout_a, layout_b)
	if a.has("after") and b.has("after"):
		var after_a: PackedInt32Array = a["after"]
		var after_b: PackedInt32Array = b["after"]
		distance = (distance + layout_distance(after_a, after_b)) * 0.5
		if int(a["turn"]) != int(b["turn"]):
			distance += 1.0
	return distance


## The lowest-scoring win found by either search ({} when none).
static func _lowest_win(report: Dictionary) -> Dictionary:
	var lowest: Dictionary = {}
	for key: String in ["static", "one_move"]:
		var found: Dictionary = report[key]
		if found.is_empty() or int(found["winners"]) <= 0:
			continue
		if lowest.is_empty() or int(found["lowest"]) < int(lowest["score"]):
			lowest = {"score": int(found["lowest"]), "stars": int(found["lowest_stars"])}
	return lowest


# ----------------------------------------------------------------------------
# Internals: building layouts
# ----------------------------------------------------------------------------

static func _stock(level: LevelData) -> PackedInt32Array:
	var stock: PackedInt32Array = PackedInt32Array()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		stock.append(level.stock_of(op_type))
	return stock


static func _stock_text(level: LevelData) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if level.stock_of(op_type) > 0:
			parts.append("%s %d" % [GameTypes.op_type_key(op_type), level.stock_of(op_type)])
	return ", ".join(parts)


## Every cell an operator can stand on, row-major.
static func _free_cells(level: LevelData) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var session: GameSession = GameSession.create(level)
	if session == null:
		return cells
	for y: int in level.grid_size.y:
		for x: int in level.grid_size.x:
			if session.grid.is_free(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells


## How many layouts of 1..stock operators exist on `free_count` cells.
static func _space_size(level: LevelData, free_count: int) -> float:
	var stock: PackedInt32Array = _stock(level)
	var total_stock: int = level.total_stock()
	# ways[k] = number of ways to give types to k operators in a fixed order.
	var ways: Array[float] = [1.0]
	for k: int in total_stock:
		ways.append(0.0)
	for op_type: int in stock.size():
		var next: Array[float] = []
		next.resize(ways.size())
		next.fill(0.0)
		for k: int in ways.size():
			if ways[k] <= 0.0:
				continue
			for use: int in stock[op_type] + 1:
				if k + use >= ways.size():
					break
				next[k + use] += ways[k] * _choose(k + use, use)
		ways = next
	var total: float = 0.0
	for k: int in range(1, mini(total_stock, free_count) + 1):
		total += _choose(free_count, k) * pow(4.0, float(k)) * ways[k]
	return total


static func _choose(n: int, k: int) -> float:
	if k < 0 or k > n:
		return 0.0
	var result: float = 1.0
	for i: int in k:
		result = result * float(n - i) / float(i + 1)
	return result


## Appends every layout that extends `prefix` with operators on cells from
## index `from` on.
static func _enumerate(level: LevelData, free: Array[Vector2i], from: int, prefix: PackedInt32Array, stock: PackedInt32Array, all: Array[PackedInt32Array]) -> void:
	for index: int in range(from, free.size()):
		var cell: Vector2i = free[index]
		for op_type: int in stock.size():
			if stock[op_type] <= 0:
				continue
			stock[op_type] -= 1
			for dir_index: int in 4:
				var layout: PackedInt32Array = prefix.duplicate()
				layout.append_array(PackedInt32Array([op_type, cell.x, cell.y, dir_index]))
				all.append(layout)
				_enumerate(level, free, index + 1, layout, stock, all)
			stock[op_type] += 1


## The free cells the particles pass with `layout` on the board ("on") and
## the free cells next to those ("near"), for the fullest wave of every
## source at once. Cached in `paths` by layout.
static func _path_cells(level: LevelData, layout: PackedInt32Array, paths: Dictionary[String, Dictionary]) -> Dictionary:
	var key: String = layout_key(layout)
	if paths.has(key):
		return paths[key]
	var session: GameSession = GameSession.create(level)
	session.ignore_stock = true
	_put(session, layout)
	var found: Dictionary = _session_path_cells(level, session, true)
	if paths.size() < 20000:
		paths[key] = found
	return found


## The same for a session in its Plan phase (it gets queued debug spawns, so
## pass a copy). With `fullest` every source is topped up to its largest
## wave; otherwise only the upcoming wave is traced.
static func _session_path_cells(level: LevelData, session: GameSession, fullest: bool) -> Dictionary:
	if fullest:
		for source: LevelData.SourceDef in level.sources:
			var most: int = 0
			for count: int in source.wave:
				most = maxi(most, count)
			for i: int in maxi(0, most - source.count_for_turn(session.turn_index)):
				session.debug_queue_spawn(source.type, source.density, source.pos, source.dir)
	var on: Array[Vector2i] = []
	var near: Array[Vector2i] = []
	var marked: Dictionary[Vector2i, int] = {}
	var preview: TurnResult = session.preview_pulse()
	if preview != null:
		var trails: Dictionary = preview.particle_paths()
		for id: Variant in trails:
			var trail: Array = trails[id]
			for cell: Vector2i in trail:
				if not marked.has(cell) and session.grid.in_bounds(cell):
					marked[cell] = 1
					if session.grid.is_free(cell):
						on.append(cell)
		for cell: Vector2i in marked.keys():
			for dir: Vector2i in DIRS:
				var side: Vector2i = cell + dir
				if not marked.has(side) and session.grid.in_bounds(side) and session.grid.is_free(side):
					marked[side] = 2
					near.append(side)
	return {"on": on, "near": near}


## A cell for the next operator of `layout`: on a path, next to one, or
## anywhere free (class description). (-1, -1) when the board is full.
static func _pick_cell(level: LevelData, layout: PackedInt32Array, rng: RandomNumberGenerator, free: Array[Vector2i], paths: Dictionary[String, Dictionary]) -> Vector2i:
	var cells: Dictionary = _path_cells(level, layout, paths)
	var on: Array[Vector2i] = cells["on"]
	var near: Array[Vector2i] = cells["near"]
	var roll: float = rng.randf()
	if roll < ON_PATH_CHANCE and not on.is_empty():
		return on[rng.randi_range(0, on.size() - 1)]
	if roll < ON_PATH_CHANCE + NEAR_PATH_CHANCE and not near.is_empty():
		return near[rng.randi_range(0, near.size() - 1)]
	var taken: Dictionary[Vector2i, bool] = {}
	for i: int in range(0, layout.size(), 4):
		taken[Vector2i(layout[i + 1], layout[i + 2])] = true
	for attempt: int in 12:
		var cell: Vector2i = free[rng.randi_range(0, free.size() - 1)]
		if not taken.has(cell):
			return cell
	return Vector2i(-1, -1)


## A facing for an operator on `cell`: any of the four, but one that points
## straight off the grid or into a wall only rarely.
static func _pick_dir(level: LevelData, cell: Vector2i, rng: RandomNumberGenerator) -> int:
	for attempt: int in 6:
		var dir_index: int = rng.randi_range(0, 3)
		var ahead: Vector2i = cell + DIRS[dir_index]
		var blocked: bool = not level.in_bounds(ahead) or level.walls.has(ahead)
		if not blocked or rng.randf() < 0.1:
			return dir_index
	return rng.randi_range(0, 3)


## A type that still has stock after `layout` (-1 when none).
static func _pick_type(level: LevelData, layout: PackedInt32Array, rng: RandomNumberGenerator) -> int:
	var left: PackedInt32Array = _stock(level)
	for i: int in range(0, layout.size(), 4):
		left[layout[i]] -= 1
	var total: int = 0
	for count: int in left:
		total += maxi(0, count)
	if total <= 0:
		return -1
	var roll: int = rng.randi_range(0, total - 1)
	for op_type: int in left.size():
		roll -= maxi(0, left[op_type])
		if roll < 0:
			return op_type
	return -1


## One random layout of 1..stock operators, built along the paths.
static func _sample(level: LevelData, rng: RandomNumberGenerator, free: Array[Vector2i], paths: Dictionary[String, Dictionary]) -> PackedInt32Array:
	var layout: PackedInt32Array = PackedInt32Array()
	var count: int = rng.randi_range(1, mini(level.total_stock(), free.size()))
	for i: int in count:
		var op_type: int = _pick_type(level, layout, rng)
		var cell: Vector2i = _pick_cell(level, layout, rng, free, paths)
		if op_type < 0 or cell.x < 0:
			break
		layout.append_array(PackedInt32Array([op_type, cell.x, cell.y, _pick_dir(level, cell, rng)]))
	return layout


static func _without(layout: PackedInt32Array, index: int) -> PackedInt32Array:
	var out: PackedInt32Array = layout.duplicate()
	for i: int in 4:
		out.remove_at(index * 4)
	return out


## `layout` with one change (sometimes two): an operator moved to a path
## cell, turned, given another type, added or removed.
static func _mutate(level: LevelData, layout: PackedInt32Array, rng: RandomNumberGenerator, free: Array[Vector2i], paths: Dictionary[String, Dictionary]) -> PackedInt32Array:
	var out: PackedInt32Array = layout.duplicate()
	var changes: int = 1 if rng.randf() < 0.7 else 2
	for change: int in changes:
		var count: int = out.size() / 4
		var roll: float = rng.randf()
		if count == 0 or (roll < 0.15 and _pick_type(level, out, rng) >= 0):
			var op_type: int = _pick_type(level, out, rng)
			var cell: Vector2i = _pick_cell(level, out, rng, free, paths)
			if op_type >= 0 and cell.x >= 0:
				out.append_array(PackedInt32Array([op_type, cell.x, cell.y, _pick_dir(level, cell, rng)]))
			continue
		var index: int = rng.randi_range(0, count - 1)
		if roll < 0.25 and count > 1:
			out = _without(out, index)
		elif roll < 0.6:
			# Move: where the particles go once this operator is lifted.
			var op_type: int = out[index * 4]
			var dir_index: int = out[index * 4 + 3]
			var rest: PackedInt32Array = _without(out, index)
			var cell: Vector2i = _pick_cell(level, rest, rng, free, paths)
			if cell.x >= 0:
				if rng.randf() < 0.4:
					dir_index = _pick_dir(level, cell, rng)
				rest.append_array(PackedInt32Array([op_type, cell.x, cell.y, dir_index]))
				out = rest
		elif roll < 0.85:
			out[index * 4 + 3] = (out[index * 4 + 3] + rng.randi_range(1, 3)) % 4
		else:
			var rest: PackedInt32Array = _without(out, index)
			var op_type: int = _pick_type(level, rest, rng)
			if op_type >= 0:
				out[index * 4] = op_type
	return out


## Every single player action on `layout` before the upcoming wave of
## `base`: [{action: Dictionary (solution format), after: layout}], at most
## ONE_MOVE_ACTIONS of them (a random choice when there are more).
static func _one_actions(level: LevelData, base: GameSession, layout: PackedInt32Array, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var probe: GameSession = HintPlanner.fork_session(base)
	var cells: Dictionary = _session_path_cells(level, probe, false)
	var targets: Array[Vector2i] = []
	var on: Array[Vector2i] = cells["on"]
	var near: Array[Vector2i] = cells["near"]
	targets.append_array(on)
	targets.append_array(near)
	# Also where the particles would go without each operator.
	var count: int = layout.size() / 4
	for index: int in count:
		var lifted: GameSession = HintPlanner.fork_session(base)
		lifted.grid.remove(Vector2i(layout[index * 4 + 1], layout[index * 4 + 2]))
		var more: Dictionary = _session_path_cells(level, lifted, false)
		var more_on: Array[Vector2i] = more["on"]
		for cell: Vector2i in more_on:
			if not targets.has(cell):
				targets.append(cell)
	var actions: Array[Dictionary] = []
	for index: int in count:
		var op_type: int = layout[index * 4]
		var from: Vector2i = Vector2i(layout[index * 4 + 1], layout[index * 4 + 2])
		var dir_index: int = layout[index * 4 + 3]
		var rest: PackedInt32Array = _without(layout, index)
		for turned: int in 4:
			if turned == dir_index:
				continue
			var after: PackedInt32Array = rest.duplicate()
			after.append_array(PackedInt32Array([op_type, from.x, from.y, turned]))
			actions.append({"action": {"op": "rotate", "pos": [from.x, from.y], "dir": GameTypes.dir_name(DIRS[turned])}, "after": after})
		actions.append({"action": {"op": "remove", "pos": [from.x, from.y]}, "after": rest})
		for cell: Vector2i in targets:
			if cell == from or base.grid.has_operator(cell):
				continue
			var after: PackedInt32Array = rest.duplicate()
			after.append_array(PackedInt32Array([op_type, cell.x, cell.y, dir_index]))
			actions.append({"action": {"op": "move", "from": [from.x, from.y], "to": [cell.x, cell.y]}, "after": after})
	var left: PackedInt32Array = _stock(level)
	for i: int in range(0, layout.size(), 4):
		left[layout[i]] -= 1
	for op_type: int in left.size():
		if left[op_type] <= 0:
			continue
		for cell: Vector2i in on:
			if base.grid.has_operator(cell):
				continue
			for dir_index: int in 4:
				var after: PackedInt32Array = layout.duplicate()
				after.append_array(PackedInt32Array([op_type, cell.x, cell.y, dir_index]))
				actions.append({"action": {
					"op": "place", "type": GameTypes.op_type_key(op_type), "pos": [cell.x, cell.y],
					"dir": GameTypes.dir_name(DIRS[dir_index])}, "after": after})
	if actions.size() > ONE_MOVE_ACTIONS:
		# A random choice, in a stable order.
		for i: int in range(actions.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var swap: Dictionary = actions[i]
			actions[i] = actions[j]
			actions[j] = swap
		actions.resize(ONE_MOVE_ACTIONS)
	return actions


# ----------------------------------------------------------------------------
# Internals: text
# ----------------------------------------------------------------------------

static func _edge_verdict(solution: Dictionary) -> String:
	var least: float = minf(float(solution["to_min"]), float(solution["to_max"]))
	return "ok" if least >= F3_EDGE else "TOO TIGHT"


static func _threshold_verdict(solution: Dictionary) -> String:
	var least: float = minf(float(solution["to_overload"]), float(solution["to_stagnation"]))
	return "ok" if least >= F3_THRESHOLD else "TOO CLOSE"


## 66.0 -> "66", 66.5 -> "66.5".
static func _num(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return "%d" % roundi(value)
	return "%.1f" % value


static func _percent(part: float, whole: float) -> String:
	if whole <= 0.0:
		return "-"
	var share: float = 100.0 * part / whole
	if share > 0.0 and share < 1.0:
		return "%.2f%%" % share
	return "%d%%" % roundi(share)


static func _range_text(range_value: Vector2) -> String:
	return "%d-%d%%" % [roundi(range_value.x * 100.0), roundi(range_value.y * 100.0)]


static func _stars_text(by_stars: Array) -> String:
	return "%d/%d/%d" % [int(by_stars[1]), int(by_stars[2]), int(by_stars[3])]


## 1234567.0 -> "1.2 million".
static func _big(value: float) -> String:
	if value < 100000.0:
		return "%d" % roundi(value)
	if value < 1.0e9:
		return "%.1f million" % (value / 1.0e6)
	if value < 1.0e12:
		return "%.1f billion" % (value / 1.0e9)
	var exponent: int = int(floor(log(value) / log(10.0)))
	return "%.1f x 10^%d" % [value / pow(10.0, float(exponent)), exponent]
