extends RefCounted
## The fewest-pieces proof (first-world design Part G): on a level that
## stars by pieces ("stars_by": "pieces"), no layout with fewer pieces than
## the stored solution's best wins, so the best the stars and the par chip
## name is the real fewest. Pure and static. Run by tests/level_verifier.gd
## (verify_level(), check 10) on every pieces level; tests in
## tests/unit/test_piece_prover.gd.
##
##     const PieceProver := preload("res://tests/piece_prover.gd")
##     var proof: Dictionary = PieceProver.prove_minimum(level, PieceProver.DEADLINE_MS)
##     if not proof["proven"]: print(proof["why"])
##
## WHAT IS SEARCHED. The best is ParCount.of_solution(level): the most pieces
## on the board at a pulse of the stored line, the number the stars read
## (GameSession.par_best). Every layout of best - 1 or fewer pieces is a
## candidate: each piece is a free cell (no Emitter, Observer, Barrier or
## other piece) times the four facings, of a type the level offers and
## within its stock (the first stretch offers Kin only: one type). A layout
## is a set, so its order does not matter: each set is played once
## (SlackAnalyzer.layout_key(); combinations, not permutations). Layouts are
## played by increasing count (no piece, then 1, then 2, ...), so a
## counterexample has the fewest pieces of any winner.
##
## THE PRUNING (exact, so the proof stays a proof). A particle meets a piece
## only by moving into its cell (CascadeResolver: particles never interact
## outside operators), and winning reads nothing a piece does without a
## particle in it: Observers, the gauge and the combos all follow particle
## events (only the score's bonus for unused stock counts pieces, and the
## proof asks for a win, not a score). So:
##   - a layout with a piece no particle meets plays exactly like the same
##     layout without that piece, which has fewer pieces and was searched
##     before;
##   - in a layout whose every piece is met, take the pieces in the order a
##     particle first meets them: until a piece is first met, the pieces
##     after it change nothing, so each piece stands on a cell the particles
##     enter while only the pieces before it are on the board.
## So each layout grows only on the free cells its own particles enter
## (TurnResult.particle_paths()). For the empty board those are the cells of
## the Emitters' own lines; after that, the lines the layout's pieces send
## the particles along. Every winner of best - 1 or fewer pieces implies a
## winner among the layouts grown this way. "searched" counts the layouts
## played.
##
## ONE WAVE. A layout is played with GameSession.preview_pulse() on one
## session (the same simulation and win rule as a pulse; nothing is
## committed). It searches ONE arrangement: on a level with more waves the
## player could re-plan between them, which this search does not cover, so
## such a level is not proven (every first-stretch board has one wave).
##
## prove_minimum() returns
##   {best: int, proven: bool, found: bool (a winner with fewer pieces was
##    found), searched: int (layouts played), ms: int (time spent),
##    counterexample: Array (that winner as solution "place" actions in row
##    order, SlackAnalyzer.layout_actions(); empty when none was found, and
##    when the empty board itself wins), timed_out: bool, why: String ("" when
##    proven, else one sentence)}.
## `proven` is false when a winner is found, when `deadline_ms` (a budget in
## milliseconds from the call; DEADLINE_MS in the verifier) runs out before
## the search ends, and on a level that is missing, invalid, has no stored
## solution (its best would be 0, so nothing would be searched and every win
## with a piece would get fewer than 3 stars) or has more than one wave.

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const SlackAnalyzer := preload("res://tests/slack_analyzer.gd")

## The verifier's budget per level (first-world design Part G: at most 60 s).
const DEADLINE_MS: int = 60000


## The proof (see the header). `deadline_ms` is the time budget in ms.
static func prove_minimum(level: LevelData, deadline_ms: int) -> Dictionary:
	var start: int = Time.get_ticks_msec()
	var out: Dictionary = {
		"best": 0, "proven": false, "found": false, "searched": 0, "ms": 0,
		"counterexample": [], "timed_out": false, "why": "",
	}
	if level == null or not level.is_valid():
		out["why"] = "the level is missing or not valid"
		return out
	if not level.has_solution:
		out["why"] = "no stored solution, and the best is the stored solution's count"
		return out
	var best: int = ParCount.of_solution(level)
	out["best"] = best
	if level.turns != 1:
		out["why"] = "the level has %d waves; the proof searches one arrangement, so a level with \"stars_by\": \"pieces\" has one wave" % level.turns
		return out

	var session: GameSession = GameSession.create(level)
	var free: Array[Vector2i] = _free_cells(session)
	var seen: Dictionary[String, bool] = {}
	var layer: Array[PackedInt32Array] = []
	if best > 0:
		layer.append(PackedInt32Array())
	# Layer `count` holds every grown layout of `count` pieces.
	for count: int in best:
		var grow: bool = count + 1 < best
		var next: Array[PackedInt32Array] = []
		for layout: PackedInt32Array in layer:
			if Time.get_ticks_msec() - start >= deadline_ms:
				out["timed_out"] = true
				out["ms"] = Time.get_ticks_msec() - start
				out["why"] = "timed out after %d ms with %d layouts played" % [int(out["ms"]), int(out["searched"])]
				return out
			var played: Dictionary = _play(session, layout, grow)
			out["searched"] = int(out["searched"]) + 1
			if bool(played["won"]):
				out["found"] = true
				out["counterexample"] = SlackAnalyzer.layout_actions(layout)
				out["ms"] = Time.get_ticks_msec() - start
				out["why"] = "a layout of %d piece%s wins" % [count, "" if count == 1 else "s"]
				return out
			if grow:
				var entered: Dictionary = played["entered"]
				_grow(level, layout, free, entered, seen, next)
		layer = next
	out["proven"] = true
	out["ms"] = Time.get_ticks_msec() - start
	return out


## Plays `layout` (SlackAnalyzer layout: type, x, y and facing index per
## piece) for the level's one wave on `session`. Returns {won: bool,
## entered: Dictionary (Vector2i -> true: every cell a particle entered;
## only when `trace`)}.
static func _play(session: GameSession, layout: PackedInt32Array, trace: bool) -> Dictionary:
	session.grid.clear_operators()
	for i: int in range(0, layout.size(), 4):
		var pos: Vector2i = Vector2i(layout[i + 1], layout[i + 2])
		if not session.grid.place(layout[i], pos, SlackAnalyzer.DIRS[layout[i + 3]]):
			push_error("PieceProver: cannot place %s at %s" % [GameTypes.op_type_key(layout[i]), str(pos)])
	var preview: TurnResult = session.preview_pulse()
	var entered: Dictionary = {}
	if trace and preview != null:
		var trails: Dictionary = preview.particle_paths()
		for id: Variant in trails:
			var trail: Array = trails[id]
			for cell: Vector2i in trail:
				entered[cell] = true
	return {"won": preview != null and preview.outcome == GameTypes.OUTCOME_WIN, "entered": entered}


## Appends to `next` every layout of `layout` plus one piece on a free cell
## in `entered` that `layout` leaves empty, of each type still in stock, in
## each facing; a set already in `seen` is left out. Row-major order.
static func _grow(level: LevelData, layout: PackedInt32Array, free: Array[Vector2i], entered: Dictionary, seen: Dictionary[String, bool], next: Array[PackedInt32Array]) -> void:
	var taken: Dictionary[Vector2i, bool] = {}
	var used: PackedInt32Array = PackedInt32Array()
	used.resize(GameTypes.OP_TYPE_COUNT)
	used.fill(0)
	for i: int in range(0, layout.size(), 4):
		taken[Vector2i(layout[i + 1], layout[i + 2])] = true
		used[layout[i]] += 1
	for cell: Vector2i in free:
		if not entered.has(cell) or taken.has(cell):
			continue
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			if used[op_type] >= level.stock_of(op_type):
				continue
			for dir_index: int in SlackAnalyzer.DIRS.size():
				var child: PackedInt32Array = layout.duplicate()
				child.append_array(PackedInt32Array([op_type, cell.x, cell.y, dir_index]))
				var key: String = SlackAnalyzer.layout_key(child)
				if seen.has(key):
					continue
				seen[key] = true
				next.append(child)


## Every cell a piece can stand on, row-major.
static func _free_cells(session: GameSession) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			if session.grid.is_free(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells
