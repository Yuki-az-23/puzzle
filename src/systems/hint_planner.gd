extends RefCounted
## Plans the visual hint for the upcoming turn (spec 15.17): the next single
## change that brings the board toward an arrangement that STILL WINS from
## here, or the plain statement that no way to win is known any more. Pure
## and deterministic: no scene tree, no autoloads, no GameEvents, and it
## never changes the session it is given.
##
##     const HintPlanner := preload("res://src/systems/hint_planner.gd")
##     var plan: Dictionary = HintPlanner.plan(session)
##     var tier: int = HintPlanner.first_tier(plan)        # BROAD or CELL (or SOLVED / LOST / NONE)
##     tier = HintPlanner.next_tier(plan, tier)            # one press more; after the last one NONE (hidden)
##     HintPlanner.pips(opened_at, tier)                   # the bulb's pips: how many there are, how many are lit
##     HintPlanner.words(plan, tier, {...})                # the help line, written: {long, short, tiny}
##     GameEvents.announce(HintPlanner.describe(plan, tier))   # the same, spoken: rows, columns
##
## THE PROMISE (checked on every level by tests/hint_player.gd)
##   A player who, on every turn, does what the hint shows until it says
##   "ready", and then pulses, wins the level. The planner keeps this by
##   construction: it only points at a goal after it has PLAYED the rest of
##   the level from the session's real state (chaos, collector progress,
##   combos) and seen that line win; it says "ready" only when pulsing with
##   the board as it is leaves such a line; and every change it shows is one
##   the player can make (stock is respected).
##
## KNOWN ARRANGEMENTS. The planner knows the level's stored solution: its
## arrangement for turn T is the solution's actions for turns 0..T applied to
## an empty grid (operators stay on the board between turns, so the actions
## are changes, not a list). target_arrangements() gives one per turn.
##
## HOW THE PLAN IS MADE
##   1. A copy of the session is forked (fork_session(): same turn, chaos,
##      collector progress, combos and score; stock ignored).
##   2. ROUTE. A line is one arrangement per remaining turn. The planner
##      plays, in this order, and takes the first line that wins:
##        &"solution"  the stored arrangements for this turn and every later
##                     one (the normal case);
##        &"current"   the board as it is for this turn, the stored
##                     arrangements afterwards;
##        &"recovery"  for each remaining turn one of: the stored arrangement
##                     of that turn, the board as it is, or the stored
##                     arrangement of another turn. Lines that differ from
##                     the stored line on fewer turns are tried first; at
##                     most MAX_LINE_SIMULATIONS turns are played.
##      No winning line: the plan is LOST (`lost` = true, no correction).
##      The GOAL is the route's arrangement for this turn.
##   3. The copy previews the board (current_score) and the goal
##      (target_score). distance = target_score - current_score (never below
##      0): the points this turn is missing.
##   4. Board and goal are compared cell by cell. Every difference is one
##      CORRECTION:
##        &"rotate"      right type on the right cell, wrong direction
##        &"move"        the right type is on a wrong cell: move it here
##        &"replace"     the right cell holds the wrong type (and the right
##                       type comes from stock)
##        &"place"       the right cell is empty (and stock is left)
##        &"remove"      an operator the goal does not use (or a wrong type
##                       on a goal cell whose right one stands elsewhere or
##                       is not in stock: the next hint then moves it there)
##      THE WAVE'S MOVES (`needed`) are the fewest of them that turn the
##      board into the goal, the ones follow me plays (FollowPlan, THE DIFF):
##      each goal cell takes the nearest piece of its type that stands on a
##      wrong cell, each such piece goes to one cell, only what is then
##      missing comes from stock and only what is left over is taken away.
##      The other corrections are other ways to one of these cells: a new
##      piece where one that stands idle could go, a removal of a piece that
##      has a cell to go to. They are listed, but never named.
##   5. Each correction is applied ALONE to the board on the copy and
##      previewed; its `gain` is the score change it measures. The wave's
##      moves come first: whatever their order, they end on the goal, and on
##      the way there are never more pieces of a type than the board had or
##      the goal has. (A new piece in the place of an idle one is a piece too
##      many, and on a level that stars by pieces a star less.) Of them those
##      on a stream that would run now come first (`on_stream`: the piece to
##      touch, or the empty cell of a placement, lies on it), because that is
##      where a player sees something happen; then a move into one
##      (`into_stream`); then they are ranked by gain,
##      then by the order the solution introduces their cell, then kind
##      (KIND_ORDER), then row-major cell. At most MAX_SIMULATIONS
##      corrections are measured (the rest keep gain 0), so the cost is
##      bounded by the number of simulated turns, never by a clock: the
##      result stays deterministic.
##   6. SOLVED ("ready, pulse") when no correction is left, or when the board
##      differs from the stored arrangement but the &"current" line wins too
##      and FINISHES with at least the stored line's final score (bonuses
##      included). A board that out-scores the goal this turn but loses the
##      level later, or finishes lower (say, by missing the near-miss bonus
##      the stored line earns with a weaker turn), is NOT solved.
##      next_changes on a solved plan is true only when the next turn's plan
##      will ask for a change: this turn is played with the board as it is on
##      a fork, and plan() for the next turn (no further look-ahead) is not
##      solved. On any route, so "the next wave needs a change" is never a
##      promise the next hint breaks.
##      WINS: a board that wins the level with this pulse, though the stored
##      line earns more, is not solved either; `wins` says so, the first press
##      with it ("This board wins already. ..."), and the next one goes on to
##      the better play (fourth phone round, level 34). Its short form keeps
##      the bulb: what sends the board is lit on the screen anyway, and only
##      the words say that there is more to win. The tiny one, for large
##      letters, has room for the first half alone; the bulb's hollow pips
##      (pips()) say the rest.
## In god mode nothing can win or lose, so the stored line is the route.
##
## TIERS (what a press on Hint shows; the board draws it, HintOverlay, and
## says it on the help line, words()):
##   TIER_BROAD   the idea: the stream the top correction lies on is lit
##                (THE LIT STREAM); with none there, words alone
##   TIER_CELL    the place: the cell is framed, with a ghost of the operator
##   TIER_EXACT   exactly: the ghost's direction too
##   TIER_SOLVED  nothing to change this turn: send the pulse
##   TIER_LOST    no known way to win from here: rewind a wave, or restart
##   TIER_NONE    no hint (no stored solution, or the level is over)
## first_tier(): BROAD when the arrangement is far (distance above
## FAR_FRACTION of the target score, or FAR_CORRECTIONS or more corrections),
## CELL when it is close.
## Each press goes one tier further and the press after EXACT hides the
## hint, as the second press on SOLVED or LOST does (next_tier()); pips()
## counts the presses for the Hint button, and on a board that WINS already
## the ones to come, none of them lit.
##
## THE LIT STREAM (lit_path(); phone audit 2026-12-22, second round). A stream
## is everything one Emitter sends this wave: from its cell through every
## piece on the way, with every arm of a Prism and on behind a Kin that joins
## it with another, to where its particles end. The path is the whole stream
## that crosses the cell the second press frames, so both presses speak of one
## thing; with several there, one that loses a particle, then the one with the
## fewest pieces. A MOVE of a piece that stands where no stream runs, or
## whose stream lies wholly under pieces, lights the stream it goes INTO
## (path.into): "Move the unused piece." over a board with no light said
## neither which nor where to (fourth phone round: 23 waves). A correction
## with no stream at all lights none, and the first press says what stands
## there ("A piece stands where no stream runs. Take it away."): after the
## ranking above that is so only when none of the wave's moves left lies on
## one or goes into one.
##
## THE WORDS (phone audit 2026-12-22, section D). words() is what a player
## reads: finger words with no row, column or key ("Hint: put Kin [+] in the
## framed cell."), in three lengths for the help line; "framed" is the frame
## HintOverlay draws, the same word the follow-me line uses. A piece on the
## board is a "piece", never an operator. describe() is
## what screen readers hear, with rows and columns. THE LEVEL'S OWN TEXT
## (LevelData.hint) is the first press's line on the waves it is about
## (text_is_for(), TEXT_WAVES).
##
## PLAN (plain data; positions and directions are Vector2i):
##   {ok: bool, solved: bool, wins: bool, lost: bool, winnable: bool,
##    route: StringName (&"solution", &"current", &"recovery", &"none"),
##    next_changes: bool (on a solved plan: the next turn's plan will ask for
##                  a change; otherwise the route re-arranges the board then),
##    turn: int, waves: int (how many the level has: with one, the words name
##    none), current_score: int, target_score: int, distance: int,
##    corrections: Array[Dictionary],
##    top: Dictionary (the first correction, {} when none),
##    region: {kind: &"row" | &"column" | &"area", rect: Rect2i, cell: Vector2i},
##    path: {cells: Array[Vector2i] (THE LIT STREAM: every cell of it once,
##           its Emitter's first; empty when no stream runs there),
##           links: Array of [from: Vector2i, to: Vector2i] (each step from a
##           cell to its neighbour once; `to` is outside the grid where it
##           leaves the board), end: StringName (&"collect" or the loss
##           reason; its first lost particle's, if it has one; &"" when none
##           arrives), type: int (of the particle that ends so), end_cell:
##           Vector2i, end_from: Vector2i (the cell before it),
##           over: bool (exact rule, 2026-12-17: the path ends in an Observer
##           that this wave would take past what it asks; end stays &"collect"),
##           pieces: bool (the level stars by pieces, 1-10: the broad text of a
##           path that ends in an Observer names no score),
##           into: bool (a move goes into this stream, its piece stands on
##           another one or, idle: bool, on none)},
##    simulations: int (previews run, including the two baselines),
##    line_simulations: int (turns played to find the route)}
## CORRECTION: {kind: StringName, type: int (OpType to put there, or the
##   type to remove), pos: Vector2i, dir: Vector2i (ZERO for remove),
##   from: Vector2i (the move's source; = pos otherwise), current_type: int
##   (what is on `pos` now, -1 when empty), have_dir: Vector2i (how the
##   operator on `from` faces now, ZERO when there is none), gain: int,
##   measured: bool, order: int, needed: bool (one of THE WAVE'S MOVES),
##   on_stream: bool (a stream runs over `from` now), into_stream: bool (a
##   move from where none runs to a cell one runs over)}
## A &"move" keeps the operator's facing, as moving it on the board does; if
## the facing is then wrong, the next plan shows a &"rotate".
##
## Hints are free (spec 15.17): nothing here touches score or stars.

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const I18n := preload("res://src/systems/i18n.gd")
const PlanLines := preload("res://src/systems/plan_lines.gd")

const TIER_NONE: int = 0
const TIER_BROAD: int = 1
const TIER_CELL: int = 2
const TIER_EXACT: int = 3
const TIER_SOLVED: int = 4
const TIER_LOST: int = 5

const ROUTE_NONE: StringName = &"none"
const ROUTE_SOLUTION: StringName = &"solution"
const ROUTE_CURRENT: StringName = &"current"
const ROUTE_RECOVERY: StringName = &"recovery"

const KIND_ROTATE: StringName = &"rotate"
const KIND_MOVE: StringName = &"move"
const KIND_REPLACE: StringName = &"replace"
const KIND_PLACE: StringName = &"place"
const KIND_REMOVE: StringName = &"remove"
## Tie-break order of correction kinds (smallest edit first).
const KIND_ORDER: Array[StringName] = [KIND_ROTATE, KIND_MOVE, KIND_REPLACE, KIND_PLACE, KIND_REMOVE]

## At most this many corrections are previewed per plan (plus 2 baselines).
const MAX_SIMULATIONS: int = 16
## The recovery search plays at most this many turns (see ROUTE above).
const MAX_LINE_SIMULATIONS: int = 160
## The recovery search tries at most this many arrangements per turn.
const MAX_CANDIDATES: int = 6
## The arrangement is "far" when it misses more than this share of the
## target score...
const FAR_FRACTION: float = 0.5
## ... or needs at least this many corrections.
const FAR_CORRECTIONS: int = 3

## No cell (GameBoard.NO_CELL).
const NO_CELL: Vector2i = Vector2i(-1, -1)

## THE LEVEL'S OWN TEXT: the waves (from 1) whose first press writes it, for
## the levels whose text describes the moves of some of their waves only
## ("...; next wave, move it ...", "When Frequency wakes, ...", a text about
## pieces to put down on a level whose last wave takes one away). Every other
## level's text is about all its waves or names the wave it means. A new or
## changed text is held against the stored moves of every wave it is on.
const TEXT_WAVES: Dictionary[int, Array] = {
	11: [1], 14: [1], 15: [1], 18: [1], 20: [1], 21: [1, 2], 22: [1],
	23: [1], 24: [1], 26: [2], 27: [2], 29: [2], 30: [1, 2], 31: [1, 2],
	38: [1, 2], 45: [1, 3], 51: [1, 2], 61: [1, 2], 62: [1],
}

const REGION_ROW: StringName = &"row"
const REGION_COLUMN: StringName = &"column"
const REGION_AREA: StringName = &"area"


## The plan for `session`'s upcoming turn. See the class description.
## `look_ahead` false leaves next_changes as the plain arrangement comparison
## (used by the look-ahead itself, so it plans one turn ahead, never more).
static func plan(session: GameSession, look_ahead: bool = true) -> Dictionary:
	var result: Dictionary = empty_plan()
	if session == null or session.level == null or session.is_finished:
		return result
	var level: LevelData = session.level
	if not level.has_solution:
		return result
	var turn: int = session.turn_index
	result["turn"] = turn
	result["waves"] = session.turns_total
	var last_turn: int = maxi(turn, session.turns_total - 1)
	var stored: Array = target_arrangements(level, 0, last_turn)
	if stored.size() != last_turn + 1:
		return result
	var current: Array[Dictionary] = arrangement_of(session)
	var base: GameSession = fork_session(session)
	if base == null:
		return result

	# The route: a line of arrangements that wins from here (class description).
	var stored_now: Array[Dictionary] = stored[turn]
	var line: Array = stored.slice(turn)
	var goal: Array[Dictionary] = stored_now
	var route: StringName = ROUTE_SOLUTION
	var current_line_wins: bool = true
	var current_holds: bool = false
	var played: Array[int] = [0]
	if not session.god_mode:
		var current_is_stored: bool = arrangement_key(current) == arrangement_key(stored_now)
		var current_line: Array = line.duplicate()
		current_line[0] = current
		var stored_score: int = line_score(base, line, played)
		var stored_wins: bool = stored_score >= 0
		var current_line_score: int = stored_score if current_is_stored else line_score(base, current_line, played)
		current_line_wins = current_line_score >= 0
		current_holds = stored_wins and current_line_wins and current_line_score >= stored_score
		if stored_wins:
			route = ROUTE_SOLUTION
		elif current_line_wins:
			route = ROUTE_CURRENT
			line = current_line
			goal = current
		else:
			line = _find_recovery(base, current, stored, turn, played)
			route = ROUTE_NONE if line.is_empty() else ROUTE_RECOVERY
			if not line.is_empty():
				goal = line[0]
	result["route"] = route
	result["winnable"] = route != ROUTE_NONE
	result["line_simulations"] = played[0]

	var simulations: int = 0
	var current_preview: TurnResult = _preview(base, current)
	simulations += 1
	if current_preview == null:
		return result
	var current_score: int = current_preview.score_gained
	result["current_score"] = current_score
	result["simulations"] = simulations
	if route == ROUTE_NONE:
		result["ok"] = true
		result["lost"] = true
		return result
	var target_preview: TurnResult = _preview(base, goal)
	simulations += 1
	if target_preview == null:
		return result
	var target_score: int = target_preview.score_gained
	result["ok"] = true
	result["target_score"] = target_score
	result["distance"] = maxi(0, target_score - current_score)

	var corrections: Array[Dictionary] = corrections_between(current, goal, session)
	for correction: Dictionary in corrections:
		if simulations - 2 >= MAX_SIMULATIONS:
			break
		var patched: Array[Dictionary] = apply_correction(current, correction)
		var preview: TurnResult = _preview(base, patched)
		simulations += 1
		if preview == null:
			continue
		correction["gain"] = preview.score_gained - current_score
		correction["measured"] = true
	var streams: Array[Dictionary] = _streams(current_preview, session)
	for correction: Dictionary in corrections:
		for stream: Dictionary in streams:
			var cells: Array[Vector2i] = stream["cells"]
			correction["on_stream"] = correction["on_stream"] or cells.has(correction["from"])
			correction["into_stream"] = correction["into_stream"] or cells.has(correction["pos"])
		correction["into_stream"] = correction["into_stream"] and not correction["on_stream"]
	corrections.sort_custom(_ranks_before)
	result["corrections"] = corrections
	result["simulations"] = simulations
	var solved: bool = corrections.is_empty() or (route == ROUTE_SOLUTION and current_holds)
	result["solved"] = solved
	result["wins"] = not solved and session.would_win(current_preview)
	if line.size() > 1:
		var after: Array[Dictionary] = line[1]
		var next_changes: bool = arrangement_key(current if solved else goal) != arrangement_key(after)
		if next_changes and solved and look_ahead:
			next_changes = not _held_next_turn(base, current)
		result["next_changes"] = next_changes
	if corrections.is_empty():
		return result
	var top: Dictionary = corrections[0]
	result["top"] = top
	var at: Vector2i = top["from"]
	var path: Dictionary = _path_through(streams, at, current_preview, session)
	if StringName(top["kind"]) == KIND_MOVE and not _can_be_seen(path, session):
		var onto: Dictionary = _path_through(streams, top["pos"], current_preview, session)
		if _can_be_seen(onto, session):
			onto["into"] = true
			onto["idle"] = (path["cells"] as Array).is_empty()
			path = onto
			at = top["pos"]
	result["path"] = path
	result["region"] = _region(at, path, level.grid_size)
	return result


## A plan with nothing in it (ok = false).
static func empty_plan() -> Dictionary:
	return {
		"ok": false, "solved": false, "wins": false, "lost": false, "winnable": false, "route": ROUTE_NONE,
		"next_changes": false, "turn": 0, "waves": 0, "current_score": 0, "target_score": 0,
		"distance": 0, "corrections": [], "top": {},
		"region": {"kind": REGION_AREA, "rect": Rect2i(), "cell": Vector2i.ZERO},
		"path": _no_path(),
		"simulations": 0, "line_simulations": 0,
	}


## The tier the hint starts with: BROAD when far, CELL when close. (On a
## board that WINS already the first press says that: next_tier().)
static func first_tier(p_plan: Dictionary) -> int:
	if not bool(p_plan.get("ok", false)):
		return TIER_NONE
	if bool(p_plan.get("lost", false)):
		return TIER_LOST
	if bool(p_plan.get("solved", false)):
		return TIER_SOLVED
	var target_score: int = int(p_plan.get("target_score", 0))
	var distance: int = int(p_plan.get("distance", 0))
	var corrections: Array = p_plan.get("corrections", [])
	if corrections.size() >= FAR_CORRECTIONS:
		return TIER_BROAD
	if target_score > 0 and float(distance) > float(target_score) * FAR_FRACTION:
		return TIER_BROAD
	if target_score <= 0 and corrections.size() > 1:
		return TIER_BROAD
	return TIER_CELL


## True when there is a stream to light: the plan's path is a line on the
## board, one that leaves its first cell (the Emitter's).
static func has_stream(p_plan: Dictionary) -> bool:
	var path: Dictionary = p_plan.get("path", {})
	return (path.get("cells", []) as Array).size() >= 2


## The tier a press on Hint goes to from `tier` (NONE: hidden): one step
## more specific; after EXACT, SOLVED and LOST the hint has said all it
## knows, so the press hides it (NONE). A plan that is solved or lost by now
## says so first, whatever was shown before.
static func next_tier(p_plan: Dictionary, tier: int) -> int:
	var first: int = first_tier(p_plan)
	if tier == TIER_NONE:
		return TIER_SOLVED if bool(p_plan.get("wins", false)) else first
	if tier == TIER_SOLVED and bool(p_plan.get("wins", false)):
		return first
	if first == TIER_SOLVED or first == TIER_LOST or first == TIER_NONE:
		return TIER_NONE if tier == first else first
	if tier == TIER_BROAD or tier == TIER_CELL:
		return tier + 1
	return TIER_NONE


## True when a press on Hint can bring `tier` for `p_plan`: a hint remembered
## from elsewhere (a board reopened after a turn of the phone) fits it.
static func has_tier(p_plan: Dictionary, tier: int) -> bool:
	var first: int = first_tier(p_plan)
	if tier == TIER_NONE or first == TIER_NONE:
		return false
	if tier == TIER_SOLVED:
		return first == TIER_SOLVED or bool(p_plan.get("wins", false))
	if tier == TIER_LOST or first == TIER_LOST or first == TIER_SOLVED:
		return tier == first
	return tier >= TIER_BROAD and tier <= TIER_EXACT


## The Hint button's pips: x how many presses there are for a hint that was
## opened at the tier `opened`, y how many of them are done at `tier` (one
## at `opened`). SOLVED and LOST have one thing to say: one pip; but where the
## next press goes on (`next`: next_tier(), WINS) the presses to come, none
## done. ZERO while no hint shows.
static func pips(opened: int, tier: int, next: int = TIER_NONE) -> Vector2i:
	if tier == TIER_NONE:
		return Vector2i.ZERO
	if tier == TIER_SOLVED and (next == TIER_BROAD or next == TIER_CELL):
		return Vector2i(TIER_EXACT - next + 1, 0)
	if tier == TIER_SOLVED or tier == TIER_LOST:
		return Vector2i.ONE
	var first: int = opened if opened == TIER_BROAD or opened == TIER_CELL else TIER_BROAD
	return Vector2i(TIER_EXACT - first + 1, clampi(tier - first + 1, 1, TIER_EXACT))


## The cell the words call framed (HintOverlay, GameBoard.follow_frame_cell()):
## the one a finger touches next, for a move the operator's own cell, for
## everything else the cell of the change. NO_CELL while the hint names no
## cell (the first press, SOLVED, LOST, no hint).
static func framed_cell(p_plan: Dictionary, tier: int) -> Vector2i:
	var top: Dictionary = p_plan.get("top", {})
	if top.is_empty() or (tier != TIER_CELL and tier != TIER_EXACT):
		return NO_CELL
	return top["from"]


## Every cell the hint marks at `tier`: the framed one, and for a move the one
## it goes to. The board keeps other marks off them.
static func marked_cells(p_plan: Dictionary, tier: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var framed: Vector2i = framed_cell(p_plan, tier)
	if framed == NO_CELL:
		return cells
	cells.append(framed)
	var pos: Vector2i = (p_plan["top"] as Dictionary)["pos"]
	if pos != framed:
		cells.append(pos)
	return cells


## THE LEVEL'S OWN TEXT: whether `level`'s hint text is about the wave
## `p_plan` was made for. Not when the hint leads along another line than the
## stored solution, which the text describes, nor on a board that wins already
## (WINS): the text tells how to win, and that is done.
static func text_is_for(level: LevelData, p_plan: Dictionary) -> bool:
	if level == null or level.hint.strip_edges().is_empty():
		return false
	if StringName(p_plan.get("route", ROUTE_NONE)) != ROUTE_SOLUTION or bool(p_plan.get("wins", false)):
		return false
	return not TEXT_WAVES.has(level.number) or int(p_plan.get("turn", 0)) + 1 in TEXT_WAVES[level.number]


## THE WORDS: what the help line writes for `tier` of `p_plan`: {long,
## short, tiny}, each used where the one before would be cut (Hud
## .set_status()); "" for a form there is none of. `about` says what the plan
## cannot know:
##   names      PackedStringArray, each operator type's written name ("Kin
##              [+]"), by OpType
##   text       the level's own text when it is about this wave
##              (text_is_for()), "" otherwise
##   only       the level's operator type when it has one alone, else -1
##   pulse      true while the Pulse button shows its word
##   collectors how many Observers the level has
##   rewind     true while the level shows Rewind and it can be used
##   lost       true when the board knows that the try is lost (GameSession
##              .too_little_left()). LOST alone means that the planner finds
##              no way to win: it tries the stored line and the board as it
##              stands, so another line may still win, and the words say no
##              more than that
##   hand       the type a tap on the framed cell puts there (GameBoard
##              .placing_type_at()), -1 for none; not given: the one asked for
##   arrow      false where the board finds no room for the arrow of a move
##              (GameBoard.move_arrow_at()): the words then name the dashed
##              ghost it goes to, never an arrow that is not there
static func words(p_plan: Dictionary, tier: int, about: Dictionary = {}) -> Dictionary:
	if tier == TIER_SOLVED and bool(p_plan.get("wins", false)):
		return _wins_words(p_plan, about)
	if tier == TIER_SOLVED:
		if bool(about.get("pulse", false)):
			return _forms(I18n.t("Hint: this wave is ready. Press Pulse."), I18n.t("Press Pulse."), I18n.t("Ready."))
		# A level with one wave names none (waves are taught on level 11).
		var one_wave: bool = int(p_plan.get("waves", 0)) == 1
		var ready: String = I18n.t("Hint: the board is ready. Tap the %s.") if one_wave else I18n.t("Hint: this wave is ready. Tap the %s.")
		var short: String = I18n.t("Tap the %s.")
		if int(about.get("collectors", 1)) > 1:
			ready = I18n.t("Hint: the board is ready. Tap an %s.") if one_wave else I18n.t("Hint: this wave is ready. Tap an %s.")
			short = I18n.t("Tap an %s.")
		return _forms(ready % Names.OBSERVER, short % Names.OBSERVER, I18n.t("Ready."))
	if tier == TIER_LOST:
		var sure: bool = about.get("lost", false)
		var rewind: bool = about.get("rewind", false)
		var short: String = PlanLines.lost_short(rewind) if sure else (I18n.t("The hint sees no way. Rewind a wave.") if rewind else I18n.t("The hint sees no way. Tap Restart."))
		return _forms(dead_end(rewind, sure), short, I18n.t("Rewind a wave.") if rewind else I18n.t("Tap Restart."))
	var top: Dictionary = p_plan.get("top", {})
	if tier == TIER_NONE or top.is_empty():
		return _forms("")
	if tier == TIER_BROAD:
		var stream: Dictionary = _stream_words(top, p_plan.get("path", {}), int(about.get("only", -1)))
		var text: String = str(about.get("text", ""))
		if not text.is_empty():
			stream["long"] = text
		return stream
	return _place_words(top, tier == TIER_EXACT, about.get("names", PackedStringArray()), bool(about.get("arrow", true)), int(about.get("hand", top["type"])))


## WINS: how to send the board as it is, and what the next press is for. The
## short form keeps the second: Pulse and the Observers are lit then. The tiny
## one says only that it wins; the bulb's pips say that more is to come.
static func _wins_words(p_plan: Dictionary, about: Dictionary) -> Dictionary:
	var tiny: String = I18n.t("This board wins already.")
	var pieces: bool = (p_plan.get("path", {}) as Dictionary).get("pieces", false)
	var short: String = "%s %s" % [tiny, I18n.t("Tap the bulb to use fewer pieces.") if pieces else I18n.t("Tap the bulb for more points.")]
	if bool(about.get("pulse", false)):
		return _forms(I18n.t("This board wins already. Press Pulse, or tap the bulb for more points."), short, tiny)
	if int(about.get("collectors", 1)) > 1:
		return _forms((I18n.t("This board wins already. Tap an %s, or tap the bulb to use fewer pieces.") if pieces else I18n.t("This board wins already. Tap an %s, or tap the bulb for more points.")) % Names.OBSERVER, short, tiny)
	return _forms((I18n.t("This board wins already. Tap the %s, or tap the bulb to use fewer pieces.") if pieces else I18n.t("This board wins already. Tap the %s, or tap the bulb for more points.")) % Names.OBSERVER, short, tiny)


## LOST as a whole line, with the way back: Rewind (`rewind`) or Restart.
## `sure` as `lost` in words().
static func dead_end(rewind: bool, sure: bool) -> String:
	if sure:
		return I18n.t("This try can't be won any more. Rewind a wave.") if rewind else I18n.t("This try can't be won any more. Tap Restart.")
	return I18n.t("The hint sees no way to win from here. Rewind a wave.") if rewind else I18n.t("The hint sees no way to win from here. Tap Restart.")


static func _forms(long: String, short: String = "", tiny: String = "") -> Dictionary:
	return {"long": long, "short": short, "tiny": tiny}


## The first press: what the lit stream (its `cells`) asks for, with the name
## of the operator only when the level has that one type (`only`, else -1).
## Without a stream it says what stands there and what to do with it.
static func _stream_words(top: Dictionary, path: Dictionary, only: int) -> Dictionary:
	var kind: StringName = StringName(top["kind"])
	var cells: Array = path.get("cells", [])
	if bool(path.get("into", false)):
		var into: String = I18n.t("Move a piece into the lit stream.")
		var hint: String = I18n.t("Hint: move a piece into the lit stream.")
		if only >= 0:
			into = I18n.t("Move %s into the lit stream.") % Names.with_article(only)
			hint = I18n.t("Hint: move %s into the lit stream.") % Names.with_article(only)
		if bool(path.get("idle", false)):
			hint = I18n.t("A piece stands where no stream runs. Move it into the lit stream.")
		return _forms(hint, into, I18n.t("Change this stream."))
	if cells.is_empty():
		if kind == KIND_PLACE:
			return _forms(I18n.t("Hint: put a piece where no stream runs yet."), _idle_text(kind), I18n.t("Put a piece."))
		if kind == KIND_REMOVE:
			return _forms(_idle_text(kind), I18n.t("Take the unused piece away."), I18n.t("Take one piece away."))
		if kind == KIND_MOVE:
			return _forms(_idle_text(kind), I18n.t("Move the unused piece."), I18n.t("Move one piece."))
		return _forms(_idle_text(kind), I18n.t("Change the unused piece."), I18n.t("Change one piece."))
	var here: String = I18n.t("Change this stream.")
	if kind == KIND_REPLACE:
		return _forms(I18n.t("Hint: swap a piece in the lit stream."), I18n.t("Swap a piece in the lit stream."), here)
	var along: bool = kind == KIND_MOVE and cells.has(top["pos"])
	if only < 0:
		if kind == KIND_ROTATE:
			return _forms(I18n.t("Hint: turn a piece in the lit stream."), I18n.t("Turn a piece in the lit stream."), here)
		if kind == KIND_REMOVE:
			return _forms(I18n.t("Hint: take a piece out of the lit stream."), I18n.t("Take a piece out of the lit stream."), here)
		if along:
			return _forms(I18n.t("Hint: move a piece along the lit stream."), I18n.t("Move a piece along the lit stream."), here)
		if kind == KIND_MOVE:
			return _forms(I18n.t("Hint: move a piece out of the lit stream."), I18n.t("Move a piece out of the lit stream."), here)
		return _forms(I18n.t("Hint: put a piece in the lit stream."), I18n.t("Put a piece in the lit stream."), here)
	var one: String = Names.with_article(only)
	if kind == KIND_ROTATE:
		return _forms(I18n.t("Hint: turn %s in the lit stream.") % one, I18n.t("Turn %s in the lit stream.") % one, here)
	if kind == KIND_REMOVE:
		return _forms(I18n.t("Hint: take %s out of the lit stream.") % one, I18n.t("Take %s out of the lit stream.") % one, here)
	if along:
		return _forms(I18n.t("Hint: move %s along the lit stream.") % one, I18n.t("Move %s along the lit stream.") % one, here)
	if kind == KIND_MOVE:
		return _forms(I18n.t("Hint: move %s out of the lit stream.") % one, I18n.t("Move %s out of the lit stream.") % one, here)
	return _forms(I18n.t("Hint: put %s in the lit stream.") % one, I18n.t("Put %s in the lit stream.") % one, here)


## What the first press says of a change of `kind` that no stream crosses.
static func _idle_text(kind: StringName) -> String:
	if kind == KIND_PLACE:
		return I18n.t("Put a piece where no stream runs yet.")
	if kind == KIND_REMOVE:
		return I18n.t("A piece stands where no stream runs. Take it away.")
	if kind == KIND_MOVE:
		return I18n.t("A piece stands where no stream runs. Move it.")
	return I18n.t("A piece stands where no stream runs. Change it.")


## The second press (the place) and the third (`exact`): what a finger does
## with the framed cell or operator. Every form says what to do: for a place
## each keeps the operator's name, and in the short ones "it" is the framed
## operator. A new piece faces right by itself; for another facing the third
## press says one act with one end, "tap the framed cell until Kin [+] faces
## left": the first tap puts it there, the next ones turn it. "Facing left", and
## also "put it there, then tap until it faces left", read beside the ghost as a
## piece that stands there already. A replace takes the wrong operator away first;
## the plan made after that says what comes there. `arrow` and `hand` as in
## words(). TILE FIRST: a piece that is not in hand is tapped in the tray first
## (its tile is framed too, OperatorTray's WANTED), and the words give the order
## of the taps, as follow me's line does.
static func _place_words(top: Dictionary, exact: bool, names: PackedStringArray, arrow: bool, hand: int) -> Dictionary:
	var kind: StringName = StringName(top["kind"])
	var op: String = _name_in(names, int(top["type"]))
	var there: String = _name_in(names, int(top["current_type"])) if kind == KIND_REPLACE else op
	var dir: Vector2i = top["dir"]
	var facing: String = GameTypes.dir_word(dir) if dir != Vector2i.ZERO else ""
	var way: String = I18n.t("Follow the arrow.") if arrow else I18n.t("Drag from the frame.")
	if kind == KIND_PLACE and hand != int(top["type"]):
		var first: String = I18n.t("Tap %s first.") % op
		if not exact:
			return _forms(I18n.t("Hint: tap %s, then tap the framed cell.") % op, I18n.t("Tap %s, then the framed cell.") % op, first)
		if dir == GameTypes.DIR_RIGHT:
			return _forms(I18n.t("Hint: tap %s, then tap the framed cell. It faces %s.") % [op, facing], I18n.t("Tap %s, then the framed cell.") % op, first)
		return _forms(I18n.t("Hint: tap %s, then tap the framed cell until it faces %s.") % [op, facing], I18n.t("Tap %s, then tap the frame until it faces %s.") % [op, facing], first)
	if not exact:
		match kind:
			KIND_ROTATE:
				return _forms(I18n.t("Hint: turn the framed %s.") % op, I18n.t("Turn the framed %s.") % op, I18n.t("Tap the frame."))
			KIND_MOVE:
				return _forms(I18n.t("Hint: move the framed %s.") % op, I18n.t("Move the framed %s.") % op, way)
			KIND_REMOVE:
				return _forms(I18n.t("Hint: take the framed %s away.") % op, I18n.t("Take %s away.") % op, I18n.t("Tap the frame."))
			KIND_REPLACE:
				return _forms(I18n.t("Hint: put %s in place of the framed %s.") % [op, there], I18n.t("Put %s in the frame.") % op, I18n.t("%s here.") % op)
		return _forms(I18n.t("Hint: put %s in the framed cell.") % op, I18n.t("Put %s in the frame.") % op, I18n.t("%s here.") % op)
	match kind:
		KIND_ROTATE:
			return _forms(I18n.t("Hint: tap the framed %s until it faces %s.") % [op, facing],
				I18n.t("Tap it until it faces %s.") % facing, I18n.t("Facing %s.") % facing)
		KIND_MOVE:
			if top.get("have_dir", dir) == dir:
				if arrow:
					return _forms(I18n.t("Hint: drag the framed %s along its arrow.") % op, I18n.t("Drag it along the arrow."), way)
				return _forms(I18n.t("Hint: drag the framed %s to the dashed one.") % op, I18n.t("Drag it to the dashed one."), way)
			if arrow:
				return _forms(I18n.t("Hint: drag the framed %s along its arrow, then tap until it faces %s.") % [op, facing],
					I18n.t("Drag it along the arrow, then tap until it faces %s.") % facing, way)
			return _forms(I18n.t("Hint: drag the framed %s to the dashed one, then tap until it faces %s.") % [op, facing],
				I18n.t("Drag it to the dashed one, then tap until it faces %s.") % facing, way)
		KIND_REMOVE, KIND_REPLACE:
			return _forms(I18n.t("Hint: tap the framed %s until it is gone.") % there,
				I18n.t("Tap it until it is gone."), I18n.t("Tap the frame."))
	var tiny: String = I18n.t("%s, facing %s.") % [op, facing]
	if dir == GameTypes.DIR_RIGHT:
		return _forms(I18n.t("Hint: put %s in the framed cell, facing %s.") % [op, facing],
			I18n.t("Put %s in the frame, facing %s.") % [op, facing], tiny)
	return _forms(I18n.t("Hint: tap the framed cell until %s faces %s.") % [op, facing],
		I18n.t("Tap the frame until %s faces %s.") % [op, facing], tiny)


static func _name_in(names: PackedStringArray, op_type: int) -> String:
	return names[op_type] if op_type >= 0 and op_type < names.size() else GameTypes.op_name(op_type)


## The short screen-reader sentence for `tier` of `p_plan`, e.g.
## "Hint: row 3, column 5, an Echo facing right." `rewind`: the level shows
## Rewind and it can be used, so LOST names it instead of a restart.
static func describe(p_plan: Dictionary, tier: int, rewind: bool = false) -> String:
	match tier:
		TIER_SOLVED:
			if bool(p_plan.get("wins", false)):
				if bool((p_plan.get("path", {}) as Dictionary).get("pieces", false)):
					return I18n.t("Hint: this board wins already. Send the pulse, or ask for the hint again to use fewer pieces.")
				return I18n.t("Hint: this board wins already. Send the pulse, or ask for the hint again for more points.")
			if bool(p_plan.get("next_changes", false)):
				return I18n.t("Hint: nothing to change for this wave. Send the pulse, then ask for the hint again: it has a change for the next wave.")
			if int(p_plan.get("waves", 0)) == 1:
				return I18n.t("Hint: nothing to change. Send the pulse.")
			return I18n.t("Hint: nothing to change for this wave. Send the pulse.")
		TIER_LOST:
			if rewind:
				return I18n.t("Hint: no known way to win from here. Rewind a wave, then ask for the hint again.")
			return I18n.t("Hint: no known way to win from here. Restart the level and follow the hints from the first wave.")
		TIER_NONE:
			return I18n.t("No hint for this wave.")
	var top: Dictionary = p_plan.get("top", {})
	if top.is_empty():
		return I18n.t("No hint for this wave.")
	if tier == TIER_BROAD:
		var region: Dictionary = p_plan.get("region", {})
		var rect: Rect2i = region.get("rect", Rect2i())
		var where: String = ""
		match StringName(region.get("kind", REGION_AREA)):
			REGION_ROW:
				where = I18n.t("look along row %d") % (rect.position.y + 1)
			REGION_COLUMN:
				where = I18n.t("look along column %d") % (rect.position.x + 1)
			_:
				where = I18n.t("look at rows %d to %d, columns %d to %d") % [
					rect.position.y + 1, rect.end.y, rect.position.x + 1, rect.end.x]
		var path: Dictionary = p_plan.get("path", {})
		var look: String = _broad_text(where, path)
		if bool(path.get("into", false)):
			return "%s %s" % [look, I18n.t("A piece stands where no stream runs. Move it into this stream.") if bool(path.get("idle", false)) else I18n.t("Move a piece into this stream.")]
		return look if has_stream(p_plan) else "%s %s" % [look, _idle_text(StringName(top["kind"]))]
	var pos: Vector2i = top["pos"]
	var row: int = pos.y + 1
	var column: int = pos.x + 1
	var op_type: int = int(top["type"])
	var dir: Vector2i = top["dir"]
	var faces: bool = tier == TIER_EXACT and dir != Vector2i.ZERO
	match StringName(top["kind"]):
		KIND_REMOVE:
			return I18n.t("Hint: row %d, column %d, take away the %s.") % [row, column, GameTypes.op_name(op_type)]
		KIND_ROTATE:
			if tier == TIER_EXACT:
				return I18n.t("Hint: row %d, column %d, turn the %s to face %s.") % [row, column, GameTypes.op_name(op_type), GameTypes.dir_word(dir)]
			return I18n.t("Hint: row %d, column %d, turn the %s.") % [row, column, GameTypes.op_name(op_type)]
		KIND_MOVE:
			var from: Vector2i = top["from"]
			if faces:
				return I18n.t("Hint: row %d, column %d, the %s from row %d, column %d facing %s.") % [
					row, column, GameTypes.op_name(op_type), from.y + 1, from.x + 1, GameTypes.dir_word(dir)]
			return I18n.t("Hint: row %d, column %d, the %s from row %d, column %d.") % [
				row, column, GameTypes.op_name(op_type), from.y + 1, from.x + 1]
		KIND_REPLACE:
			var current: String = GameTypes.op_name(int(top["current_type"]))
			if faces:
				return I18n.t("Hint: row %d, column %d, %s facing %s instead of the %s.") % [
					row, column, _with_article(op_type), GameTypes.dir_word(dir), current]
			return I18n.t("Hint: row %d, column %d, %s instead of the %s.") % [
				row, column, _with_article(op_type), current]
	if faces:
		return I18n.t("Hint: row %d, column %d, %s facing %s.") % [row, column, _with_article(op_type), GameTypes.dir_word(dir)]
	return I18n.t("Hint: row %d, column %d, %s.") % [row, column, _with_article(op_type)]


## The stored solution's arrangement before the pulse of `turn` (see the class
## description): [{type: int, pos: Vector2i, dir: Vector2i, order: int}],
## sorted by `order` (when the solution last placed, moved or turned it).
## Empty when the level has no solution or it cannot be applied.
static func target_arrangement(level: LevelData, turn: int) -> Array[Dictionary]:
	var all: Array = target_arrangements(level, turn, turn)
	var empty: Array[Dictionary] = []
	if all.is_empty():
		return empty
	var arrangement: Array[Dictionary] = all[0]
	return arrangement


## The stored solution's arrangement for every turn from `from_turn` to
## `to_turn` (both included), one Array[Dictionary] per turn as
## target_arrangement() describes. Empty when the level has no solution or
## one of its actions cannot be applied.
static func target_arrangements(level: LevelData, from_turn: int, to_turn: int) -> Array:
	var out: Array = []
	if level == null or not level.is_valid() or not level.has_solution or to_turn < from_turn:
		return out
	var scratch: GameSession = GameSession.create(level)
	if scratch == null:
		return out
	scratch.ignore_stock = true
	var touched: Dictionary[Vector2i, int] = {}
	var counter: int = 0
	for t: int in range(0, to_turn + 1):
		for action_value: Variant in level.solution_actions(t):
			if typeof(action_value) != TYPE_DICTIONARY:
				continue
			var action: Dictionary = action_value
			if not scratch.apply_action(action):
				return []
			counter += 1
			var key: String = "to" if str(action.get("op", "")) == "move" else "pos"
			var pos_value: Variant = LevelData.parse_pos(action.get(key))
			if pos_value != null:
				var touched_pos: Vector2i = pos_value
				touched[touched_pos] = counter
		if t < from_turn:
			continue
		var arrangement: Array[Dictionary] = []
		for op: OperatorBase in scratch.grid.operators_row_major():
			arrangement.append({"type": op.type, "pos": op.pos, "dir": op.dir, "order": touched.get(op.pos, 0)})
		arrangement.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["order"]) != int(b["order"]):
				return int(a["order"]) < int(b["order"])
			return _row_major(a["pos"], b["pos"]))
		out.append(arrangement)
	return out


## The session's operators as [{type, pos, dir, order: 0}], row-major.
static func arrangement_of(session: GameSession) -> Array[Dictionary]:
	var arrangement: Array[Dictionary] = []
	for op: OperatorBase in session.grid.operators_row_major():
		arrangement.append({"type": op.type, "pos": op.pos, "dir": op.dir, "order": 0})
	return arrangement


## A fresh session in the same state as `session` (same turn, chaos,
## collector progress and combos), rebuilt by replaying its attempt record.
## Null when the replay does not reproduce the turn (it always does for
## sessions that were played through their public methods).
static func clone_session(session: GameSession) -> GameSession:
	var copy: GameSession = GameSession.create(session.level)
	if copy == null:
		return null
	copy.god_mode = session.god_mode
	copy.ignore_stock = true
	for record: Dictionary in session.turn_records:
		if copy.is_finished:
			return null
		copy.grid.clear_operators()
		var entries: Array = record.get("arrangement", [])
		for entry: Array in entries:
			copy.grid.place(int(entry[0]), Vector2i(int(entry[1]), int(entry[2])), Vector2i(int(entry[3]), int(entry[4])))
		copy.resolve_pulse()
	if copy.turn_index != session.turn_index or copy.is_finished:
		return null
	copy.begin_plan()
	return copy


## An independent copy of `session` in its Plan phase: same level, turn,
## chaos, score, collector progress and waiting marks (spec 15.29), combos,
## attempt record and operators.
## Stock is ignored on the copy (it is only used to simulate). Null when the
## session is over. Unlike clone_session() it replays nothing, so it is cheap
## enough to branch on, and it also carries state set by the debug tools.
## It copies GameSession's fields one by one (tests/unit/test_hint_planner.gd
## checks that a fork plays on exactly like its original): a new field of
## GameSession that a pulse reads must be copied here too.
static func fork_session(session: GameSession) -> GameSession:
	if session == null or session.is_finished:
		return null
	var copy: GameSession = GameSession.create(session.level)
	if copy == null:
		return null
	copy.god_mode = session.god_mode
	copy.ignore_stock = true
	copy.entropy = session.entropy.clone()
	copy.scoring.score = session.scoring.score
	copy.scoring.turn_scores = session.scoring.turn_scores.duplicate()
	copy.turn_index = session.turn_index
	copy.combos_triggered = session.combos_triggered.duplicate()
	copy.combo_ids_triggered = session.combo_ids_triggered.duplicate()
	copy.collected_total = session.collected_total
	copy.lost_total = session.lost_total
	copy.perfect_turns = session.perfect_turns
	copy.last_result = session.last_result
	copy.turn_records = session.turn_records.duplicate()
	copy.hints_used = session.hints_used
	copy._delivered = session._delivered.duplicate()
	copy._waiting = session._waiting.duplicate()
	copy._queued_spawns = session._queued_spawns.duplicate(true)
	for op: OperatorBase in session.grid.operators_row_major():
		copy.grid.place(op.type, op.pos, op.dir)
	return copy


## Replaces the operators of `session` (a fork: stock ignored) with
## `arrangement`.
static func set_arrangement(session: GameSession, arrangement: Array[Dictionary]) -> void:
	session.grid.clear_operators()
	for entry: Dictionary in arrangement:
		session.grid.place(int(entry["type"]), entry["pos"], entry["dir"])


## One text per arrangement, the same for the same operators on the same
## cells with the same facings, whatever their order in the array.
static func arrangement_key(arrangement: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in arrangement:
		var pos: Vector2i = entry["pos"]
		var dir: Vector2i = entry["dir"]
		parts.append("%03d,%03d:%d:%d,%d" % [pos.y, pos.x, int(entry["type"]), dir.x, dir.y])
	parts.sort()
	return ";".join(parts)


## True when playing `line` from the state of `base` wins the level. `line`
## holds one arrangement per turn, starting with the upcoming one; its last
## arrangement is kept for any turns after it. `base` is not changed.
## `played[0]` (when given) is raised by the number of turns played.
static func line_wins(base: GameSession, line: Array, played: Array[int] = []) -> bool:
	return line_score(base, line, played) >= 0


## The final score of playing `line` from the state of `base` (as line_wins()),
## floored at 0, or -1 when the line does not win. The score includes the
## end-of-level bonuses, so a line that gives up points on one turn to earn the near-miss
## bonus at the end is weighed by what it finishes with.
static func line_score(base: GameSession, line: Array, played: Array[int] = []) -> int:
	if base == null or base.is_finished or base.god_mode or line.is_empty():
		return -1
	var copy: GameSession = fork_session(base)
	if copy == null:
		return -1
	var index: int = 0
	while not copy.is_finished:
		var arrangement: Array[Dictionary] = line[mini(index, line.size() - 1)]
		set_arrangement(copy, arrangement)
		copy.resolve_pulse()
		if not played.is_empty():
			played[0] += 1
		index += 1
	# A win's score is floored at 0 like the level's shown score: care points
	# (spec 15.29) can take a running score below 0, and -1 means "lost".
	return maxi(0, copy.score) if copy.outcome == GameTypes.OUTCOME_WIN else -1


## True when the next turn's plan() says "ready" for `current` kept as it
## is: `current` is played from `base` on a fork, then plan() is asked about
## the next turn with no look-ahead of its own. The level ending on this turn
## counts as held (nothing comes next).
static func _held_next_turn(base: GameSession, current: Array[Dictionary]) -> bool:
	var next: GameSession = fork_session(base)
	if next == null:
		return false
	set_arrangement(next, current)
	next.resolve_pulse()
	if next.is_finished:
		return true
	next.begin_plan()
	return bool(plan(next, false).get("solved", false))


## Every difference between `current` and `target` as a correction (gain 0,
## measured false), in the order the target introduces its cells, then the
## removals row-major; `needed` marks THE WAVE'S MOVES. `session` gives the
## stock left for &"place" and &"replace" (see the class description), so the
## player can make every correction listed.
static func corrections_between(current: Array[Dictionary], target: Array[Dictionary], session: GameSession) -> Array[Dictionary]:
	var corrections: Array[Dictionary] = []
	var current_at: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		current_at[entry_pos] = entry
	var target_at: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in target:
		var entry_pos: Vector2i = entry["pos"]
		target_at[entry_pos] = entry
	# Operators on cells the target does not use, per type, row-major.
	var spare: Dictionary[int, Array] = {}
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		var spare_type: int = entry["type"]
		if target_at.has(entry_pos) and int(target_at[entry_pos]["type"]) == spare_type:
			continue
		if not spare.has(spare_type):
			spare[spare_type] = []
		spare[spare_type].append(entry_pos)

	var stock_left: Dictionary[int, int] = {}
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		stock_left[op_type] = session.grid.stock_remaining(op_type) if session != null else 0
	# THE WAVE'S MOVES: the goal cell each spare operator goes to.
	var goes_to: Dictionary[Vector2i, Vector2i] = {}

	for wanted: Dictionary in target:
		var pos: Vector2i = wanted["pos"]
		var want_type: int = wanted["type"]
		var want_dir: Vector2i = wanted["dir"]
		var order: int = wanted["order"]
		if current_at.has(pos):
			var have: Dictionary = current_at[pos]
			var have_type: int = have["type"]
			var have_dir: Vector2i = have["dir"]
			if have_type == want_type:
				if have_dir != want_dir:
					corrections.append(_correction(KIND_ROTATE, want_type, pos, want_dir, pos, have_type, have_dir, order, true))
				continue
		var sources: Array = spare.get(want_type, [])
		var unused: Array = sources.filter(func(cell: Vector2i) -> bool: return not goes_to.has(cell))
		var fed: bool = not unused.is_empty()
		if fed:
			goes_to[_nearest(unused, pos)] = pos
		if current_at.has(pos):
			var there: Dictionary = current_at[pos]
			# A replace takes the right type from stock. Where one goes here
			# from another cell, or none is in stock, the wrong operator goes
			# first, and the next plan moves the right one here.
			if not fed and (int(stock_left.get(want_type, 0)) > 0 or session == null):
				corrections.append(_correction(KIND_REPLACE, want_type, pos, want_dir, pos, int(there["type"]), there["dir"], order))
			else:
				corrections.append(_correction(KIND_REMOVE, int(there["type"]), pos, Vector2i.ZERO, pos, int(there["type"]), there["dir"], order))
			continue
		if not sources.is_empty():
			var from: Vector2i = _nearest(unused if fed else sources, pos)
			var from_dir: Vector2i = current_at[from]["dir"]
			corrections.append(_correction(KIND_MOVE, want_type, pos, want_dir, from, -1, from_dir, order, fed))
		if int(stock_left.get(want_type, 0)) > 0 or sources.is_empty():
			corrections.append(_correction(KIND_PLACE, want_type, pos, want_dir, pos, -1, Vector2i.ZERO, order, not fed))

	var removal_order: int = target.size() + 1
	for entry: Dictionary in current:
		var entry_pos: Vector2i = entry["pos"]
		if target_at.has(entry_pos):
			continue
		corrections.append(_correction(KIND_REMOVE, int(entry["type"]), entry_pos, Vector2i.ZERO, entry_pos, int(entry["type"]), entry["dir"], removal_order))
		removal_order += 1
	for correction: Dictionary in corrections:
		if StringName(correction["kind"]) in [KIND_REMOVE, KIND_REPLACE]:
			correction["needed"] = not _moves_on(correction["pos"], goes_to)
	return corrections


## True when a move takes the operator on `cell` to a goal cell, so it is not
## to be taken away; `goes_to` says where each spare one goes, in the goal's
## order. Where operators wait for each other's cells all round (two types
## trading cells), the first of them is taken away (FollowPlan, THE TRADE).
static func _moves_on(cell: Vector2i, goes_to: Dictionary[Vector2i, Vector2i]) -> bool:
	var way: Array[Vector2i] = [cell]
	while goes_to.has(way[-1]) and goes_to[way[-1]] != cell:
		way.append(goes_to[way[-1]])
	if not goes_to.has(way[-1]):
		return way.size() > 1
	for from: Vector2i in goes_to:
		if way.has(from):
			return from != cell
	return false


## `arrangement` with `correction` applied (a new array; the input is kept).
static func apply_correction(arrangement: Array[Dictionary], correction: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pos: Vector2i = correction["pos"]
	var from: Vector2i = correction["from"]
	var kind: StringName = correction["kind"]
	for entry: Dictionary in arrangement:
		var entry_pos: Vector2i = entry["pos"]
		if entry_pos == pos and kind != KIND_ROTATE:
			continue
		if kind == KIND_MOVE and entry_pos == from:
			continue
		var copy: Dictionary = entry.duplicate()
		if kind == KIND_ROTATE and entry_pos == pos:
			copy["dir"] = correction["dir"]
		out.append(copy)
	if kind != KIND_REMOVE and kind != KIND_ROTATE:
		out.append({"type": int(correction["type"]), "pos": pos, "dir": correction["dir"], "order": 0})
	return out


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

static func _correction(kind: StringName, op_type: int, pos: Vector2i, dir: Vector2i, from: Vector2i, current_type: int, have_dir: Vector2i, order: int, needed: bool = false) -> Dictionary:
	return {
		"kind": kind, "type": op_type, "pos": pos, "dir": dir, "from": from,
		"current_type": current_type, "have_dir": have_dir, "gain": 0, "measured": false, "order": order,
		"needed": needed, "on_stream": false, "into_stream": false,
	}


## Puts `arrangement` on the copy's grid (stock ignored) and previews it.
static func _preview(copy: GameSession, arrangement: Array[Dictionary]) -> TurnResult:
	set_arrangement(copy, arrangement)
	return copy.preview_pulse()


## The first winning line the recovery search finds from `base` (class
## description, ROUTE): one arrangement per remaining turn. Empty when it
## finds none within MAX_LINE_SIMULATIONS played turns. `stored` holds the
## stored arrangement of every turn from 0; `turn` is the upcoming turn.
static func _find_recovery(base: GameSession, current: Array[Dictionary], stored: Array, turn: int, played: Array[int]) -> Array:
	var per_turn: Array = []
	var current_key: String = arrangement_key(current)
	for t: int in range(turn, stored.size()):
		var options: Array = [stored[t]]
		var seen: Dictionary[String, bool] = {}
		var stored_t: Array[Dictionary] = stored[t]
		seen[arrangement_key(stored_t)] = true
		if not seen.has(current_key):
			seen[current_key] = true
			options.append(current)
		# The stored arrangements of the other turns, nearest turn first.
		for distance: int in range(1, stored.size()):
			for other: int in [t - distance, t + distance]:
				if other < 0 or other >= stored.size() or options.size() >= MAX_CANDIDATES:
					continue
				var candidate: Array[Dictionary] = stored[other]
				var key: String = arrangement_key(candidate)
				if seen.has(key):
					continue
				seen[key] = true
				options.append(candidate)
		per_turn.append(options)
	var budget: int = played[0] + MAX_LINE_SIMULATIONS
	for deviations: int in range(1, per_turn.size() + 1):
		var line: Array = []
		if _search(base, per_turn, 0, deviations, played, budget, line):
			return line
		if played[0] >= budget:
			break
	return []


## Depth-first: plays turn `index` of `per_turn` from `state` with each
## option that the `deviations` left allow (option 0 is the stored
## arrangement and costs none; every other option costs one, and all of them
## must be spent). On a win `line` holds the arrangements played.
static func _search(state: GameSession, per_turn: Array, index: int, deviations: int, played: Array[int], budget: int, line: Array) -> bool:
	var options: Array = per_turn[index]
	var turns_after: int = per_turn.size() - index - 1
	for i: int in options.size():
		var cost: int = 0 if i == 0 else 1
		if cost > deviations or deviations - cost > turns_after:
			continue
		if played[0] >= budget:
			return false
		var next: GameSession = fork_session(state)
		if next == null:
			return false
		var arrangement: Array[Dictionary] = options[i]
		set_arrangement(next, arrangement)
		next.resolve_pulse()
		played[0] += 1
		if next.is_finished:
			if next.outcome == GameTypes.OUTCOME_WIN and deviations - cost == 0:
				line.append(arrangement)
				return true
			continue
		if turns_after <= 0:
			continue
		next.begin_plan()
		if _search(next, per_turn, index + 1, deviations - cost, played, budget, line):
			line.push_front(arrangement)
			return true
	return false


static func _ranks_before(a: Dictionary, b: Dictionary) -> bool:
	for first: String in ["needed", "on_stream", "into_stream"]:
		if bool(a[first]) != bool(b[first]):
			return bool(a[first])
	if int(a["gain"]) != int(b["gain"]):
		return int(a["gain"]) > int(b["gain"])
	if int(a["order"]) != int(b["order"]):
		return int(a["order"]) < int(b["order"])
	var kind_a: int = KIND_ORDER.find(StringName(a["kind"]))
	var kind_b: int = KIND_ORDER.find(StringName(b["kind"]))
	if kind_a != kind_b:
		return kind_a < kind_b
	return _row_major(a["pos"], b["pos"])


static func _row_major(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x


## The cell of `cells` (Vector2i) nearest to `to` (Manhattan; row-major ties).
static func _nearest(cells: Array, to: Vector2i) -> Vector2i:
	var best: Vector2i = cells[0]
	var best_distance: int = absi(best.x - to.x) + absi(best.y - to.y)
	for cell: Vector2i in cells:
		var distance: int = absi(cell.x - to.x) + absi(cell.y - to.y)
		if distance < best_distance or (distance == best_distance and _row_major(cell, best)):
			best = cell
			best_distance = distance
	return best


## THE LIT STREAM through `cell` of `session` when it pulses as `preview`
## says: the plan's `path` (class description). For tests and the board.
static func lit_path(preview: TurnResult, cell: Vector2i, session: GameSession) -> Dictionary:
	return _path_through(_streams(preview, session), cell, preview, session)


static func _no_path() -> Dictionary:
	return {"cells": [] as Array[Vector2i], "links": [], "end": &"", "type": 0, "end_cell": Vector2i.ZERO, "end_from": Vector2i.ZERO,
		"over": false, "pieces": false, "into": false, "idle": false}


## The streams of `preview`, one per Emitter that sends, in the order they are
## sent: {cells: Array[Vector2i], links: [[from, to], ...] (both as in the
## plan's `path`), ends: [{end, cell, from, type}] (in the order they happen)}.
static func _streams(preview: TurnResult, session: GameSession) -> Array[Dictionary]:
	var streams: Array[Dictionary] = []
	var at_emitter: Dictionary[Vector2i, int] = {}
	# The streams a particle belongs to: behind a Kin that merges two, both.
	var owners: Dictionary[int, Array] = {}
	var types: Dictionary[int, int] = {}
	var came_from: Dictionary[int, Vector2i] = {}
	var seen: Dictionary[String, bool] = {}
	for event: Dictionary in preview.all_events():
		match StringName(event["t"]):
			&"spawn":
				var emitter: Vector2i = event["pos"]
				if not at_emitter.has(emitter):
					at_emitter[emitter] = streams.size()
					streams.append({"cells": [emitter] as Array[Vector2i], "links": [], "ends": []})
				owners[int(event["id"])] = [at_emitter[emitter]]
				types[int(event["id"])] = int(event["type"])
			&"operate":
				for snapshot: Dictionary in event["outputs"]:
					types[int(snapshot["id"])] = int(snapshot["type"])
				for action: Dictionary in event["actions"]:
					var joined: Array = []
					for id: int in action["inputs"]:
						for index: int in owners.get(id, []):
							if not joined.has(index):
								joined.append(index)
					for id: int in action["outputs"]:
						owners[id] = joined
			&"move":
				var id: int = event["id"]
				var from: Vector2i = event["from"]
				for to: Vector2i in event["path"]:
					for index: int in owners.get(id, []):
						var key: String = "%d %s %s" % [index, from, to]
						if seen.has(key):
							continue
						seen[key] = true
						(streams[index]["links"] as Array).append([from, to])
						var cells: Array[Vector2i] = streams[index]["cells"]
						if session.grid.in_bounds(to) and not cells.has(to):
							cells.append(to)
					came_from[id] = from
					from = to
			&"collect", &"lost":
				var id: int = event["id"]
				var end: StringName = &"collect" if StringName(event["t"]) == &"collect" else StringName(event["reason"])
				for index: int in owners.get(id, []):
					(streams[index]["ends"] as Array).append({"end": end, "cell": event["pos"], "from": came_from.get(id, event["pos"]), "type": types.get(id, 0)})
	return streams


## The path of the stream of `streams` that crosses `cell` (THE LIT STREAM
## says which one of several); _no_path() where none does.
static func _path_through(streams: Array[Dictionary], cell: Vector2i, preview: TurnResult, session: GameSession) -> Dictionary:
	var out: Dictionary = _no_path()
	out["pieces"] = session.level != null and session.level.stars_by_pieces
	var best: Dictionary = {}
	var best_rank: int = 0
	for stream: Dictionary in streams:
		var cells: Array[Vector2i] = stream["cells"]
		if not cells.has(cell):
			continue
		var rank: int = 0 if _main_end(stream).get("end", &"collect") != &"collect" else 1000
		for at: Vector2i in cells:
			rank += 1 if session.grid.has_operator(at) else 0
		if best.is_empty() or rank < best_rank:
			best = stream
			best_rank = rank
	if best.is_empty():
		return out
	out["cells"] = best["cells"]
	out["links"] = best["links"]
	var end: Dictionary = _main_end(best)
	if not end.is_empty():
		out["end"] = end["end"]
		out["type"] = end["type"]
		out["end_cell"] = end["cell"]
		out["end_from"] = end["from"]
		out["over"] = out["end"] == &"collect" and _takes_over(preview, session, out["end_cell"])
	return out


## True when a light along `path` shows: some cell of it holds nothing. (It
## lies under the pieces and on no Emitter and no Observer.)
static func _can_be_seen(path: Dictionary, session: GameSession) -> bool:
	for cell: Vector2i in path["cells"] as Array:
		if session.grid.is_free(cell):
			return true
	return false


## The end the words and the glow speak of: the first lost particle's, else
## the first one that arrives; {} when none does either.
static func _main_end(stream: Dictionary) -> Dictionary:
	var ends: Array = stream["ends"]
	for end: Dictionary in ends:
		if StringName(end["end"]) != &"collect":
			return end
	return ends[0] if not ends.is_empty() else {}


## True when the Observer on `cell` would hold more than it asks once
## `preview` (a wave planned on `session`) is delivered.
static func _takes_over(preview: TurnResult, session: GameSession, cell: Vector2i) -> bool:
	for zone: Dictionary in session.zone_progress():
		var pos: Vector2i = zone["pos"]
		if pos != cell:
			continue
		var index: int = int(zone["zone_index"])
		var added: int = preview.zone_delivered[index] if index < preview.zone_delivered.size() else 0
		return GameTypes.zone_state(int(zone["delivered"]) + added, int(zone["need"])) == GameTypes.ZONE_OVER
	return false


## The BROAD region around `cell`: its row or its column where the lit stream
## runs along it, otherwise the 3x3 area around it (clamped to the grid).
static func _region(cell: Vector2i, path: Dictionary, grid_size: Vector2i) -> Dictionary:
	var kind: StringName = REGION_AREA
	for link: Array in path.get("links", []):
		var from: Vector2i = link[0]
		var to: Vector2i = link[1]
		if from != cell and to != cell:
			continue
		if from.y == to.y:
			kind = REGION_ROW
			break
		kind = REGION_COLUMN
	var rect: Rect2i
	match kind:
		REGION_ROW:
			rect = Rect2i(0, cell.y, grid_size.x, 1)
		REGION_COLUMN:
			rect = Rect2i(cell.x, 0, 1, grid_size.y)
		_:
			var start: Vector2i = Vector2i(clampi(cell.x - 1, 0, maxi(0, grid_size.x - 3)), clampi(cell.y - 1, 0, maxi(0, grid_size.y - 3)))
			rect = Rect2i(start, Vector2i(mini(3, grid_size.x), mini(3, grid_size.y)))
	return {"kind": kind, "rect": rect, "cell": cell}


## The broad hint: "Hint: <where>." and, when the plan has a wrong path,
## where it goes wrong, as one sentence (one catalog key per ending).
static func _broad_text(where: String, path: Dictionary) -> String:
	var cells: Array = path.get("cells", [])
	if cells.is_empty():
		return I18n.t("Hint: %s.") % where
	var particle_type: int = int(path.get("type", 0))
	var particle: String = GameTypes.particle_phrase(particle_type)
	match StringName(path.get("end", &"")):
		&"collect":
			if bool(path.get("over", false)):
				# Exact rule (2026-12-17): it would get too many, never "score more".
				return I18n.t("Hint: %s, where %s particles reach an %s that would get too many.") % [where, particle, Names.OBSERVER]
			if bool(path.get("pieces", false)):
				# A level that stars by pieces hides its score (spec 15.41).
				return I18n.t("Hint: %s, where %s particles could take another way.") % [where, particle]
			return I18n.t("Hint: %s, where %s particles could score more.") % [where, particle]
		&"exit":
			return I18n.t("Hint: %s, where %s particles leave the grid.") % [where, particle]
		&"wall":
			return I18n.t("Hint: %s, where %s particles hit a %s.") % [where, particle, Names.BARRIER]
		&"rejected":
			return I18n.t("Hint: %s, where %s particles reach an %s of another type.") % [where, particle, Names.OBSERVER]
		&"timeout":
			return I18n.t("Hint: %s, where %s particles never arrive.") % [where, particle]
	return I18n.t("Hint: %s.") % where


static func _with_article(op_type: int) -> String:
	return Names.with_article(op_type)
