extends "res://tests/test_base.gd"
## The hint's written words and its presses (HintPlanner: next_tier(),
## pips(), words(), text_is_for()), phone audit 2026-12-22, section D: a
## hint speaks on the help line in finger words, one press at a time, and
## the press after the last one hides it.

const HintPlanner := preload("res://src/systems/hint_planner.gd")
const LevelVerifier := preload("res://tests/level_verifier.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")

const NONE: int = HintPlanner.TIER_NONE
const BROAD: int = HintPlanner.TIER_BROAD
const CELL: int = HintPlanner.TIER_CELL
const EXACT: int = HintPlanner.TIER_EXACT
const SOLVED: int = HintPlanner.TIER_SOLVED
const LOST: int = HintPlanner.TIER_LOST


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## The operators' written names, as the board gives them (index = OpType).
func _names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		names.append(Names.signed(op_type))
	return names


## A plan whose top correction is `top` and whose stream runs down the middle
## of a board, over the cell of the correction (1, 1), and ends with `end`.
func _plan(top: Dictionary, end: StringName = &"exit") -> Dictionary:
	var plan: Dictionary = HintPlanner.empty_plan()
	plan["ok"] = true
	plan["route"] = HintPlanner.ROUTE_SOLUTION
	plan["corrections"] = [top]
	plan["top"] = top
	plan["target_score"] = 100
	plan["distance"] = 90
	plan["path"] = {"cells": [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2)],
		"links": [[Vector2i(1, 0), Vector2i(1, 1)], [Vector2i(1, 1), Vector2i(1, 2)], [Vector2i(1, 2), Vector2i(1, 3)]],
		"end": end, "type": RED, "end_cell": Vector2i(1, 3), "end_from": Vector2i(1, 2), "over": false, "pieces": false}
	return plan


func _top(kind: StringName, dir: Vector2i = LEFT, have_dir: Vector2i = UP, type: int = ADDER, current: int = -1) -> Dictionary:
	return {"kind": kind, "type": type, "pos": Vector2i(1, 1), "dir": dir, "from": Vector2i(1, 1),
		"current_type": current, "have_dir": have_dir, "gain": 0, "measured": false, "order": 1}


func _words(plan: Dictionary, tier: int, about: Dictionary = {}) -> Dictionary:
	var said: Dictionary = {"names": _names()}
	said.merge(about, true)
	return HintPlanner.words(plan, tier, said)


func _forms(words: Dictionary) -> Array:
	return [words["long"], words["short"], words["tiny"]]


## A long form without its "Hint: ", as the short forms are.
func _without_hint(long: String) -> String:
	var rest: String = long.trim_prefix("Hint: ")
	return rest[0].to_upper() + rest.substr(1)


func _level(n: int) -> LevelData:
	return LevelData.load_from_file(level_path(n))


# ----------------------------------------------------------------------------
# The presses and the pips
# ----------------------------------------------------------------------------

func test_the_press_after_the_last_one_hides_the_hint() -> void:
	var plan: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	var seen: Array[int] = []
	var tier: int = NONE
	for press: int in 5:
		tier = HintPlanner.next_tier(plan, tier)
		seen.append(tier)
	assert_eq(seen, [BROAD, CELL, EXACT, NONE, BROAD] as Array[int], "1, 2, 3, off, and again from the first")
	var close: Dictionary = plan.duplicate(true)
	close["distance"] = 20
	assert_eq(HintPlanner.next_tier(close, NONE), CELL, "a small change: straight to the place")
	assert_eq(HintPlanner.next_tier(close, CELL), EXACT)
	assert_eq(HintPlanner.next_tier(close, EXACT), NONE)
	var solved: Dictionary = plan.duplicate(true)
	solved["solved"] = true
	assert_eq(HintPlanner.next_tier(solved, NONE), SOLVED)
	assert_eq(HintPlanner.next_tier(solved, SOLVED), NONE, "one thing to say: the second press hides it")
	var lost: Dictionary = plan.duplicate(true)
	lost["lost"] = true
	assert_eq(HintPlanner.next_tier(lost, NONE), LOST)
	assert_eq(HintPlanner.next_tier(lost, LOST), NONE)
	assert_eq(HintPlanner.next_tier(HintPlanner.empty_plan(), NONE), NONE, "no plan: no hint")


## Fault 118: the first press showed two of three dots. The pips are the
## presses there are, counted from the one that opened the hint.
func test_the_first_press_lights_exactly_one_pip() -> void:
	assert_eq(HintPlanner.pips(BROAD, BROAD), Vector2i(3, 1), "three presses, the first is lit")
	assert_eq(HintPlanner.pips(BROAD, CELL), Vector2i(3, 2))
	assert_eq(HintPlanner.pips(BROAD, EXACT), Vector2i(3, 3))
	assert_eq(HintPlanner.pips(CELL, CELL), Vector2i(2, 1), "no broad tier: two presses, the first is lit")
	assert_eq(HintPlanner.pips(CELL, EXACT), Vector2i(2, 2))
	for tier: int in [SOLVED, LOST]:
		assert_eq(HintPlanner.pips(tier, tier), Vector2i(1, 1), "one thing to say: one pip, lit")
		assert_eq(HintPlanner.pips(BROAD, tier), Vector2i(1, 1), "also when an edit led there")
	assert_eq(HintPlanner.pips(NONE, NONE), Vector2i.ZERO, "no hint: no pips")
	assert_eq(HintPlanner.pips(SOLVED, EXACT), Vector2i(3, 3), "an edit led away from the check: as if opened at the first")
	# A board that wins already goes on: one full pip of one said that there is
	# nothing more to press (fourth review, 2026-12-24).
	assert_eq(HintPlanner.pips(SOLVED, SOLVED, BROAD), Vector2i(3, 0), "the three presses to come, none done")
	assert_eq(HintPlanner.pips(SOLVED, SOLVED, CELL), Vector2i(2, 0))
	assert_eq(HintPlanner.pips(SOLVED, SOLVED, NONE), Vector2i(1, 1), "nothing to come")
	assert_eq(HintPlanner.pips(BROAD, BROAD, CELL), Vector2i(3, 1), "the presses to come are counted on the check only")


## Far from the goal the first press is one of its own, also with no stream to
## light: then it says what stands there (test_hint_light has the words).
func test_the_first_press_needs_no_stream_to_light() -> void:
	var plan: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	assert_eq(HintPlanner.first_tier(plan), BROAD)
	assert_true(HintPlanner.has_stream(plan))
	plan["path"]["cells"] = [Vector2i(0, 0)]
	assert_false(HintPlanner.has_stream(plan), "a stream that never leaves its Emitter's cell is no line")
	plan["path"]["cells"] = []
	assert_false(HintPlanner.has_stream(plan))
	assert_eq(HintPlanner.first_tier(plan), BROAD)
	plan["distance"] = 20
	assert_eq(HintPlanner.first_tier(plan), CELL, "close: straight to the place")


# ----------------------------------------------------------------------------
# The words
# ----------------------------------------------------------------------------

## The first press says which stream, and what it asks for: a level's own text
## is often too long for a phone, and then this sentence is all there is.
func test_the_first_press_says_what_the_lit_stream_asks_for() -> void:
	var said: Dictionary[StringName, String] = {
		HintPlanner.KIND_PLACE: "Hint: put a piece in the lit stream.",
		HintPlanner.KIND_ROTATE: "Hint: turn a piece in the lit stream.",
		HintPlanner.KIND_MOVE: "Hint: move a piece out of the lit stream.",
		HintPlanner.KIND_REMOVE: "Hint: take a piece out of the lit stream.",
		HintPlanner.KIND_REPLACE: "Hint: swap a piece in the lit stream.",
	}
	for kind: StringName in said:
		var top: Dictionary = _top(kind, Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT, UP, ADDER, SUBTRACTOR)
		if kind == HintPlanner.KIND_MOVE:
			top["pos"] = Vector2i(0, 2)
		for end: StringName in [&"exit", &"wall", &"rejected", &"timeout", &"collect", &""]:
			assert_eq(_forms(_words(_plan(top, end), BROAD)), [said[kind], _without_hint(said[kind]), "Change this stream."], "%s, %s" % [kind, end])


## A level with one type of operator names it.
func test_the_first_press_names_the_only_operator() -> void:
	var said: Dictionary[StringName, String] = {
		HintPlanner.KIND_PLACE: "Hint: put a Kin in the lit stream.",
		HintPlanner.KIND_ROTATE: "Hint: turn a Kin in the lit stream.",
		HintPlanner.KIND_MOVE: "Hint: move a Kin out of the lit stream.",
		HintPlanner.KIND_REMOVE: "Hint: take a Kin out of the lit stream.",
	}
	for kind: StringName in said:
		var top: Dictionary = _top(kind, Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT)
		if kind == HintPlanner.KIND_MOVE:
			top["pos"] = Vector2i(0, 2)
		assert_eq(_forms(_words(_plan(top), BROAD, {"only": ADDER})), [said[kind], _without_hint(said[kind]), "Change this stream."], str(kind))


## An operator that goes to another cell of its stream moves along it, not out
## of it.
func test_the_first_press_of_a_move_inside_the_stream() -> void:
	var top: Dictionary = _top(HintPlanner.KIND_MOVE)
	top["from"] = Vector2i(1, 2)
	assert_eq(_forms(_words(_plan(top), BROAD)),
		["Hint: move a piece along the lit stream.", "Move a piece along the lit stream.", "Change this stream."])
	assert_eq(_forms(_words(_plan(top), BROAD, {"only": ADDER})),
		["Hint: move a Kin along the lit stream.", "Move a Kin along the lit stream.", "Change this stream."])


## The level's own text is the best one there is: it is written first, and
## the stream's line only where it would be cut.
func test_the_first_press_writes_the_level_s_own_text() -> void:
	var text: String = "Turn both streams into the Observer, one from each side."
	var words: Dictionary = _words(_plan(_top(HintPlanner.KIND_PLACE)), BROAD, {"text": text, "only": ADDER})
	assert_eq(_forms(words), [text, "Put a Kin in the lit stream.", "Change this stream."])
	var place: Dictionary = _words(_plan(_top(HintPlanner.KIND_PLACE)), CELL, {"text": text})
	assert_eq(place["long"], "Hint: put Kin [+] in the framed cell.", "only the first press")


## Each shorter form is a whole sentence that still says what to do: the
## operator keeps its name where the frame cannot show it (a place), and "it"
## stands for the framed operator.
func test_the_second_press_says_the_place() -> void:
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_PLACE)), CELL)),
		["Hint: put Kin [+] in the framed cell.", "Put Kin [+] in the frame.", "Kin [+] here."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_ROTATE)), CELL)),
		["Hint: turn the framed Kin [+].", "Turn the framed Kin [+].", "Tap the frame."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_MOVE)), CELL)),
		["Hint: move the framed Kin [+].", "Move the framed Kin [+].", "Follow the arrow."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_REMOVE, Vector2i.ZERO)), CELL)),
		["Hint: take the framed Kin [+] away.", "Take Kin [+] away.", "Tap the frame."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_REPLACE, LEFT, UP, ADDER, SUBTRACTOR)), CELL)),
		["Hint: put Kin [+] in place of the framed Tide [-].", "Put Kin [+] in the frame.", "Kin [+] here."])


func test_the_third_press_says_exactly() -> void:
	# One act, one place, one end: "put it there, facing left" and "put it
	# there, then tap until it faces left" both read as "it stands there and
	# faces left already" beside the ghost (four new readers, 2026-12-24).
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_PLACE)), EXACT)),
		["Hint: tap the framed cell until Kin [+] faces left.", "Tap the frame until Kin [+] faces left.", "Kin [+], facing left."])
	# A new piece faces right by itself.
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_PLACE, RIGHT)), EXACT)),
		["Hint: put Kin [+] in the framed cell, facing right.", "Put Kin [+] in the frame, facing right.", "Kin [+], facing right."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_ROTATE)), EXACT)),
		["Hint: tap the framed Kin [+] until it faces left.", "Tap it until it faces left.", "Facing left."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_REMOVE, Vector2i.ZERO)), EXACT)),
		["Hint: tap the framed Kin [+] until it is gone.", "Tap it until it is gone.", "Tap the frame."])
	# A replace is done in two steps: the wrong piece goes first; then the
	# hint plans again and says what comes there.
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_REPLACE, LEFT, UP, ADDER, SUBTRACTOR)), EXACT)),
		["Hint: tap the framed Tide [-] until it is gone.", "Tap it until it is gone.", "Tap the frame."])


## TILE FIRST: a piece that is not in hand is tapped in the tray first, and the
## words give the order of the taps, as follow me's line does (a new reader on
## level 33, 2026-12-24: "I might not notice the Tide tile is needed first").
func test_a_piece_that_is_not_in_hand_is_tapped_first() -> void:
	var first: String = "Tap Kin [+] first."
	for hand: int in [-1, SUBTRACTOR]:
		assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_PLACE)), CELL, {"hand": hand})),
			["Hint: tap Kin [+], then tap the framed cell.", "Tap Kin [+], then the framed cell.", first])
		assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_PLACE)), EXACT, {"hand": hand})),
			["Hint: tap Kin [+], then tap the framed cell until it faces left.", "Tap Kin [+], then tap the frame until it faces left.", first])
		assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_PLACE, RIGHT)), EXACT, {"hand": hand})),
			["Hint: tap Kin [+], then tap the framed cell. It faces right.", "Tap Kin [+], then the framed cell.", first])
	for tier: int in [CELL, EXACT]:
		assert_eq(_words(_plan(_top(HintPlanner.KIND_PLACE)), tier, {"hand": ADDER}), _words(_plan(_top(HintPlanner.KIND_PLACE)), tier), "in hand: the framed cell is the first tap")
		for kind: StringName in [HintPlanner.KIND_ROTATE, HintPlanner.KIND_MOVE, HintPlanner.KIND_REMOVE, HintPlanner.KIND_REPLACE]:
			var plan: Dictionary = _plan(_top(kind, Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT))
			assert_eq(_words(plan, tier, {"hand": SUBTRACTOR}), _words(plan, tier), "%s begins on the board" % kind)


## A move keeps the piece's facing: the second half is said only when the
## piece must also be turned there.
func test_a_move_says_the_turn_only_when_there_is_one() -> void:
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_MOVE, LEFT, LEFT)), EXACT)),
		["Hint: drag the framed Kin [+] along its arrow.", "Drag it along the arrow.", "Follow the arrow."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_MOVE, LEFT, UP)), EXACT)),
		["Hint: drag the framed Kin [+] along its arrow, then tap until it faces left.",
		"Drag it along the arrow, then tap until it faces left.", "Follow the arrow."])


## Where the board finds no room for a move's arrow (GameBoard.move_arrow_at())
## no word speaks of one: the piece goes to the dashed one, its ghost.
func test_no_word_speaks_of_an_arrow_that_is_not_there() -> void:
	var none: Dictionary = {"arrow": false}
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_MOVE)), CELL, none)),
		["Hint: move the framed Kin [+].", "Move the framed Kin [+].", "Drag from the frame."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_MOVE, LEFT, LEFT)), EXACT, none)),
		["Hint: drag the framed Kin [+] to the dashed one.", "Drag it to the dashed one.", "Drag from the frame."])
	assert_eq(_forms(_words(_plan(_top(HintPlanner.KIND_MOVE, LEFT, UP)), EXACT, none)),
		["Hint: drag the framed Kin [+] to the dashed one, then tap until it faces left.",
		"Drag it to the dashed one, then tap until it faces left.", "Drag from the frame."])
	for kind: StringName in HintPlanner.KIND_ORDER:
		for tier: int in [BROAD, CELL, EXACT]:
			var plan: Dictionary = _plan(_top(kind, Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT))
			var said: Array = _forms(_words(plan, tier, none))
			assert_false(str(said).contains("arrow"), "%s tier %d: %s" % [kind, tier, said])


## SOLVED says how to send the wave, with what is on the screen: Pulse where
## it shows its word, else the Observer.
func test_ready_says_how_to_send_the_wave() -> void:
	var solved: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	solved["solved"] = true
	assert_eq(_forms(_words(solved, SOLVED, {"pulse": true})), ["Hint: this wave is ready. Press Pulse.", "Press Pulse.", "Ready."])
	assert_eq(_forms(_words(solved, SOLVED, {"pulse": false})), ["Hint: this wave is ready. Tap the Observer.", "Tap the Observer.", "Ready."])
	assert_eq(_forms(_words(solved, SOLVED, {"pulse": false, "collectors": 2})), ["Hint: this wave is ready. Tap an Observer.", "Tap an Observer.", "Ready."])


## A board with a single wave (levels 1 to 10) names none: waves are taught on
## level 11. The plan knows how many its level has.
func test_a_board_with_one_wave_names_none() -> void:
	var solved: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	solved["solved"] = true
	solved["waves"] = 1
	assert_eq(_forms(_words(solved, SOLVED)), ["Hint: the board is ready. Tap the Observer.", "Tap the Observer.", "Ready."])
	assert_eq(_forms(_words(solved, SOLVED, {"collectors": 2})), ["Hint: the board is ready. Tap an Observer.", "Tap an Observer.", "Ready."])
	assert_eq(HintPlanner.describe(solved, SOLVED), "Hint: nothing to change. Send the pulse.")
	for n: int in [1, 10, 11, 14] as Array[int]:
		var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_1/level_%02d.json" % n)
		assert_eq(int(HintPlanner.plan(GameSession.create(level))["waves"]), level.turns, "level %d: the plan says how many waves there are" % n)


## A board that wins as it stands, though another play earns more: the first
## press says so and how to send it, the next ones go on to that play (fourth
## phone round: over a ready board on level 34 the hint only said to move a
## piece). A level that stars by pieces has no points to name.
func test_a_board_that_wins_already_says_so_first() -> void:
	var wins: Dictionary = _plan(_top(HintPlanner.KIND_MOVE))
	wins["wins"] = true
	assert_eq(HintPlanner.next_tier(wins, NONE), SOLVED, "the first press")
	assert_eq(HintPlanner.next_tier(wins, SOLVED), BROAD, "then the hint for more")
	assert_eq(HintPlanner.next_tier(wins, BROAD), CELL)
	assert_eq(HintPlanner.next_tier(wins, EXACT), NONE)
	wins["distance"] = 10
	assert_eq(HintPlanner.next_tier(wins, SOLVED), CELL, "close to the better play it starts with the place, as ever")
	assert_eq(HintPlanner.first_tier(wins), CELL, "what is left to do is no secret to who asks the plan")
	assert_eq(_forms(_words(wins, SOLVED, {"pulse": true})), ["This board wins already. Press Pulse, or tap the bulb for more points.", "This board wins already. Tap the bulb for more points.", "This board wins already."], "what to send lights by itself, the bulb's word stays (fourth review)")
	assert_eq(_forms(_words(wins, SOLVED, {"pulse": false})), ["This board wins already. Tap the Observer, or tap the bulb for more points.", "This board wins already. Tap the bulb for more points.", "This board wins already."])
	assert_eq(_forms(_words(wins, SOLVED, {"pulse": false, "collectors": 2}))[0], "This board wins already. Tap an Observer, or tap the bulb for more points.")
	assert_eq(HintPlanner.describe(wins, SOLVED), "Hint: this board wins already. Send the pulse, or ask for the hint again for more points.")
	wins["path"]["pieces"] = true
	assert_eq(_forms(_words(wins, SOLVED, {"pulse": false})), ["This board wins already. Tap the Observer, or tap the bulb to use fewer pieces.", "This board wins already. Tap the bulb to use fewer pieces.", "This board wins already."])
	assert_eq(_forms(_words(wins, SOLVED, {"pulse": false, "collectors": 2}))[0], "This board wins already. Tap an Observer, or tap the bulb to use fewer pieces.")
	assert_eq(HintPlanner.describe(wins, SOLVED), "Hint: this board wins already. Send the pulse, or ask for the hint again to use fewer pieces.")


## Sending the board and asking for more are two acts, and only the second
## brings more. Four languages hung the purpose on both ("Press Pulse or the
## bulb to score more"), so a player who wanted the third star pressed Pulse
## (fourth review, 2026-12-24): what is sent ends with a mark of its own.
func test_only_the_bulb_brings_more() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		for pieces: bool in [false, true]:
			var wins: Dictionary = _plan(_top(HintPlanner.KIND_MOVE))
			wins["wins"] = true
			wins["path"]["pieces"] = pieces
			for about: Dictionary in [{"pulse": not pieces}, {"pulse": false}, {"pulse": false, "collectors": 2}]:
				var forms: Array = _forms(_words(wins, SOLVED, about))
				var at: String = "%s %s" % [code, str(forms)]
				var send: String = str(forms[0]).substr(str(forms[2]).length()).strip_edges()
				assert_true(str(forms[0]).begins_with(str(forms[2])) and str(forms[1]).begins_with(str(forms[2])), "each form begins with the good news: " + at)
				assert_true(send.contains(", ") or send.contains("; "), "two acts: " + at)
				assert_true(str(forms[1]).length() < str(forms[0]).length() and str(forms[2]).length() < str(forms[1]).length(), "shorter and shorter: " + at)
				assert_true(str(forms[2]).length() <= 24, "tiny: " + at)
			var spoken: String = HintPlanner.describe(wins, SOLVED)
			var act: String = spoken.get_slice(". ", 1)
			assert_true(act.contains(","), "%s: two acts when spoken: %s" % [code, spoken])
	I18n.apply(&"en")
	I18n.clear_cache()


## LOST says what to do: Rewind when it can, else Restart. Its short form
## still says why (fourth phone round, big-14), its tiny form names the button
## that is lit.
func test_lost_says_the_way_back() -> void:
	var lost: Dictionary = _plan({})
	lost["lost"] = true
	assert_eq(_forms(_words(lost, LOST, {"rewind": true})), ["The hint sees no way to win from here. Rewind a wave.", "The hint sees no way. Rewind a wave.", "Rewind a wave."])
	assert_eq(_forms(_words(lost, LOST, {"rewind": false})), ["The hint sees no way to win from here. Tap Restart.", "The hint sees no way. Tap Restart.", "Tap Restart."])
	# The planner knows its own lines only. "Can't be won any more" is for a try
	# the board knows is lost.
	assert_eq(_forms(_words(lost, LOST, {"rewind": true, "lost": true})), ["This try can't be won any more. Rewind a wave.", "Can't be won now. Rewind a wave.", "Rewind a wave."])
	assert_eq(_forms(_words(lost, LOST, {"rewind": false, "lost": true})), ["This try can't be won any more. Tap Restart.", "Can't be won now. Tap Restart.", "Tap Restart."])
	assert_true(HintPlanner.describe(lost, LOST).contains("Restart the level"), "spoken: Restart")
	assert_true(HintPlanner.describe(lost, LOST, true).contains("Rewind a wave"), "spoken: Rewind when it can be used")


func test_no_hint_has_no_words() -> void:
	assert_eq(_forms(_words(HintPlanner.empty_plan(), NONE)), ["", "", ""])
	assert_eq(_forms(_words(HintPlanner.empty_plan(), CELL)), ["", "", ""], "a plan with no correction")


## The first press of `plan` with no stream to light (test_hint_light).
func _unlit(plan: Dictionary) -> Dictionary:
	var out: Dictionary = plan.duplicate(true)
	out["path"]["cells"] = []
	return out


## THE LADDER (Hud.set_status()): a shorter form is used only when the one
## before it is cut, so it must be shorter, in every language. Asked with the
## longest name (Prism); a line with Kin is short enough anyway.
func test_every_form_is_shorter_than_the_one_before() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		for kind: StringName in HintPlanner.KIND_ORDER:
			var dir: Vector2i = Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT
			var plan: Dictionary = _plan(_top(kind, dir, UP, DIVIDER, DIVIDER))
			for entry: Array in [[plan, BROAD, true], [_unlit(plan), BROAD, true], [plan, CELL, true], [plan, EXACT, true], [plan, CELL, false], [plan, EXACT, false], [plan, CELL, true, ADDER], [plan, EXACT, true, ADDER]]:
				var tier: int = entry[1]
				var words: Dictionary = _words(entry[0], tier, {"arrow": entry[2], "hand": entry[3] if entry.size() > 3 else DIVIDER})
				var at: String = "%s %s tier %d %s" % [code, kind, tier, str(_forms(words))]
				assert_false(str(words["long"]).is_empty(), at)
				assert_true(str(words["short"]).length() < str(words["long"]).length() and not str(words["short"]).is_empty(), at)
				if not str(words["tiny"]).is_empty():
					assert_true(str(words["tiny"]).length() < str(words["short"]).length(), at)
		var plain: Dictionary = _plan({})
		for tier: int in [SOLVED, LOST]:
			for about: Dictionary in [{}, {"pulse": true, "rewind": true}, {"collectors": 2}]:
				var words: Dictionary = _words(plain, tier, about)
				var at: String = "%s tier %d %s" % [code, tier, str(_forms(words))]
				assert_true(str(words["short"]).length() < str(words["long"]).length(), at)
				assert_true(str(words["tiny"]).length() < str(words["short"]).length() and not str(words["tiny"]).is_empty(), at)
	I18n.apply(&"en")
	I18n.clear_cache()


## The tiny forms are what is left on the smallest phones with the largest
## letters: at most 24 letters in every language.
func test_the_tiny_forms_are_tiny() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		for kind: StringName in HintPlanner.KIND_ORDER:
			for dir: Vector2i in [UP, RIGHT, DOWN, LEFT]:
				var plan: Dictionary = _plan(_top(kind, dir, UP, ADDER, SUBTRACTOR))
				for entry: Array in [[plan, BROAD, true], [_unlit(plan), BROAD, true], [plan, CELL, true], [plan, EXACT, true], [plan, EXACT, false], [plan, EXACT, true, SUBTRACTOR]]:
					var words: Dictionary = _words(entry[0], entry[1], {"text": "x", "arrow": entry[2], "hand": entry[3] if entry.size() > 3 else ADDER})
					assert_true(str(words["tiny"]).length() <= 24, "%s %s tier %d: '%s' (%d)" % [code, kind, entry[1], words["tiny"], str(words["tiny"]).length()])
	I18n.apply(&"en")
	I18n.clear_cache()


# ----------------------------------------------------------------------------
# The cell the words call framed
# ----------------------------------------------------------------------------

## "The framed Kin" is the one a finger touches: a move's piece, not the cell
## it goes to. The first press, SOLVED and LOST frame nothing.
func test_the_framed_cell_is_the_one_to_touch() -> void:
	var none: Vector2i = HintPlanner.NO_CELL
	for kind: StringName in HintPlanner.KIND_ORDER:
		var plan: Dictionary = _plan(_top(kind, Vector2i.ZERO if kind == HintPlanner.KIND_REMOVE else LEFT))
		if kind == HintPlanner.KIND_MOVE:
			plan["top"]["from"] = Vector2i(3, 1)
		var want: Vector2i = Vector2i(3, 1) if kind == HintPlanner.KIND_MOVE else Vector2i(1, 1)
		for tier: int in [CELL, EXACT]:
			assert_eq(HintPlanner.framed_cell(plan, tier), want, "%s, tier %d" % [kind, tier])
		var marked: Array[Vector2i] = HintPlanner.marked_cells(plan, EXACT)
		assert_true(marked.has(Vector2i(1, 1)) and marked.has(want), "%s: its cells %s" % [kind, str(marked)])
		assert_eq(marked.size(), 2 if kind == HintPlanner.KIND_MOVE else 1)
		for tier: int in [NONE, BROAD, SOLVED, LOST]:
			assert_eq(HintPlanner.framed_cell(plan, tier), none, "%s, tier %d" % [kind, tier])
			assert_true(HintPlanner.marked_cells(plan, tier).is_empty())
	assert_eq(HintPlanner.framed_cell(HintPlanner.empty_plan(), CELL), none)
	assert_eq(HintPlanner.framed_cell({}, EXACT), none)


# ----------------------------------------------------------------------------
# The level's own text
# ----------------------------------------------------------------------------

## The level's text is written only on a wave whose moves it describes: a text
## that says "next wave" belongs to wave 1, one about a type that wakes later
## to that wave, one that puts pieces down not to a wave that takes one away
## (30, 31, 61) or only moves one (22, 38, 62), one that asks "Does a Kin get
## more than 9?" to the wave where that happens (29; fourth phone round: over wave 3
## the player looked for a loss that was not there), and none is written when
## the hint follows another line than the stored one.
func test_a_level_s_text_is_written_on_its_own_waves_only() -> void:
	var plan: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	var want: Dictionary[int, Array] = {
		1: [1], 6: [1], 11: [1], 12: [1, 2, 3], 14: [1], 16: [1, 2, 3], 17: [1, 2], 19: [1, 2], 20: [1],
		21: [1, 2], 22: [1], 24: [1], 25: [1, 2, 3], 26: [2], 27: [2], 29: [2], 30: [1, 2], 31: [1, 2], 32: [1, 2],
		38: [1, 2], 41: [1, 2, 3], 44: [1, 2, 3], 45: [1, 3], 51: [1, 2], 52: [1, 2, 3], 61: [1, 2], 62: [1],
		63: [1, 2, 3],
	}
	for n: int in want:
		var level: LevelData = _level(n)
		var waves: Array[int] = []
		for turn: int in level.turns:
			plan["turn"] = turn
			if HintPlanner.text_is_for(level, plan):
				waves.append(turn + 1)
		assert_eq(waves, Array(want[n], TYPE_INT, &"", null), "level %d: '%s'" % [n, level.hint])
	plan["turn"] = 0
	for route: StringName in [HintPlanner.ROUTE_CURRENT, HintPlanner.ROUTE_RECOVERY, HintPlanner.ROUTE_NONE]:
		plan["route"] = route
		assert_false(HintPlanner.text_is_for(_level(6), plan), "the hint follows another line (%s)" % route)
	plan["route"] = HintPlanner.ROUTE_SOLUTION
	# A board that wins already has done what the text tells: "Put one Kin on
	# it" stood under a bulb that had promised to use fewer (fourth review,
	# 2026-12-24).
	assert_true(HintPlanner.text_is_for(_level(5), plan), "level 5's text, for a board that does not win yet")
	plan["wins"] = true
	assert_false(HintPlanner.text_is_for(_level(5), plan), "and not for one that wins already")
	plan["wins"] = false
	var silent: LevelData = _level(6)
	silent.hint = ""
	assert_false(HintPlanner.text_is_for(silent, plan), "a level with no text")
	assert_false(HintPlanner.text_is_for(null, plan))


## Level 5 with its best line and one Kin more: the second press keeps the
## promise of the first one.
func test_the_press_after_wins_already_names_the_piece_too_many() -> void:
	var level: LevelData = _level(5)
	var session: GameSession = GameSession.create(level)
	session.apply_actions(level.solution_actions(0))
	assert_true(session.would_win(session.preview_pulse()), "the stored line wins")
	var idle: Vector2i = Vector2i(-1, -1)
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var pos: Vector2i = Vector2i(x, y)
			if idle.x >= 0 or not session.grid.is_free(pos):
				continue
			session.place_operator(GameTypes.OpType.ADDER, pos, GameTypes.DIR_RIGHT)
			var spare: Dictionary = HintPlanner.plan(session)
			if session.would_win(session.preview_pulse()) and ((spare.get("path", {}) as Dictionary).get("cells", []) as Array).is_empty():
				idle = pos
			else:
				session.remove_operator(pos)
	assert_true(idle.x >= 0, "a Kin more stands where no stream runs")
	var plan: Dictionary = HintPlanner.plan(session)
	assert_true(bool(plan["wins"]) and HintPlanner.next_tier(plan, NONE) == SOLVED, "the first press: it wins already")
	var next: int = HintPlanner.next_tier(plan, SOLVED)
	var text: String = level.hint if HintPlanner.text_is_for(level, plan) else ""
	assert_eq(_forms(_words(plan, next, {"text": text, "only": GameTypes.OpType.ADDER}))[0], "A piece stands where no stream runs. Take it away.", "the second press")


## A text shown on a wave stays true once the player has made a part of its
## moves: level 26 said "Then turn that Kin around." also to who had turned it
## (fourth review, 2026-12-24). A facing is named by where it points.
func test_no_text_asks_for_a_turn_that_undoes_itself() -> void:
	for n: int in shipped_levels():
		var text: String = _level(n).hint.to_lower()
		for words: String in [" around.", " around,", "the other way round", "turn it back", "turn that"]:
			assert_false(text.contains(words), "level %d: '%s'" % [n, text])


## Every shipped level: a text that says "next wave" is never written on a
## later wave, and every level writes its text on some wave.
func test_no_shipped_text_is_written_on_the_wrong_wave() -> void:
	var plan: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	for n: int in shipped_levels():
		var level: LevelData = _level(n)
		assert_false(level.hint.strip_edges().is_empty(), "level %d has a text" % level.number)
		var waves: Array[int] = []
		for turn: int in level.turns:
			plan["turn"] = turn
			if HintPlanner.text_is_for(level, plan):
				waves.append(turn + 1)
		assert_false(waves.is_empty(), "level %d: the text is written on some wave" % level.number)
		if level.hint.to_lower().contains("next wave"):
			assert_eq(waves, [1] as Array[int], "level %d speaks of the next wave: '%s'" % [level.number, level.hint])
	for n: int in HintPlanner.TEXT_WAVES:
		for wave: int in HintPlanner.TEXT_WAVES[n]:
			assert_true(wave >= 1 and wave <= _level(n).turns, "level %d has a wave %d" % [n, wave])


## The plain cases of a text on a wave it is not about (r17_32-04: level 30
## said "or take a Kin away. Rewind undoes a wave." over an empty board, where
## Rewind was off): on a wave that opens with no piece on the board and only
## puts some there, a text never speaks of turning, moving or taking away one,
## nor of Rewind.
func test_no_text_speaks_of_a_piece_that_is_not_there_yet() -> void:
	var plan: Dictionary = _plan(_top(HintPlanner.KIND_PLACE))
	var checked: int = 0
	for n: int in shipped_levels():
		var level: LevelData = _level(n)
		for turn: int in level.turns:
			plan["turn"] = turn
			if HintPlanner.text_is_for(level, plan) and _only_puts_pieces_down(level, turn):
				checked += 1
				assert_eq(_of_a_piece_there(level.hint), "", "level %d wave %d: '%s'" % [n, turn + 1, level.hint])
	assert_true(checked >= 58, "it looked at %d waves" % checked)


## The check above finds what it is for, and leaves alone a piece that turns
## a stream, a facing, and an order that names its later wave or moment.
func test_what_counts_as_a_piece_that_is_there() -> void:
	for text: String in ["Over 9 in one Kin? Give a stream its own road, or take a Kin away.", "Rewind undoes a wave.",
			"Each wave, move the Kin onto the live stream.", "Put the Kin on the stream and turn it to the Observer.",
			"More than 9? Move the Kin or take it away.", "Take it away before the gauge sinks, then bring it back for the last wave.",
			"Turn each 9 to the Observer; move the Prism to where the next 9 comes.", "Then move three and turn two."]:
		assert_ne(_of_a_piece_there(text), "", text)
	for text: String in ["One Kin turns the stream right.", "Turn each 9 to the Observer.", "Put the Kin there, then tap it once more so it faces down.",
			"Put the Kin there; next wave, move it to the new stream.", "When the other type comes, turn both.",
			"Wave 3: Tide off; too cold on the 6s.", "On wave 2, move only the Kin.", "Take it away for the second, or the gauge sinks.",
			"In wave 3 it climbs that column: clear it.", "Decay comes last: move the Prism up."]:
		assert_eq(_of_a_piece_there(text), "", text)


## Whether the stored line's wave `turn` (from 0) opens with no piece on the
## board and only puts pieces there; a turn there is one of a piece that came
## in the same wave.
func _only_puts_pieces_down(level: LevelData, turn: int) -> bool:
	if turn > 0:
		var before: Array = HintPlanner.target_arrangements(level, turn - 1, turn - 1)
		if before.size() != 1 or not (before[0] as Array).is_empty():
			return false
	for action: Dictionary in level.solution_actions(turn):
		if not str(action.get("op", "")) in ["place", "rotate"]:
			return false
	return true


## The first part of `text` that is about a piece on the board: an order to
## turn, move, swap, clear or take away one, or Rewind; "" when there is none.
## An order may name the later wave or moment it means, before it or up to the
## next comma.
func _of_a_piece_there(text: String) -> String:
	var order: RegEx = RegEx.create_from_string(
		"(?i)(^|[ ,])(turn|move|take|swap|remove|clear)( only)? (it|them|both|all|two|three|((a|one|the)( first| second| other)? )?(Kin|Tide|Echo|Prism|piece)s?)\\b")
	var moment: RegEx = RegEx.create_from_string(
		"(?i)\\b(next wave|last wave|waves? \\d|when|on the wave|comes last|for the (second|third|last))\\b")
	for part: String in text.replace(";", ".").replace("?", ".").replace("!", ".").split(".", false):
		if part.to_lower().contains("rewind"):
			return part.strip_edges()
		var found: RegExMatch = order.search(part)
		if found == null:
			continue
		var comma: int = part.find(",", found.get_end())
		if moment.search(part if comma < 0 else part.left(comma)) == null:
			return part.strip_edges()
	return ""


# ----------------------------------------------------------------------------
# The plan
# ----------------------------------------------------------------------------

## A correction knows how the piece it speaks of faces now, so a move can say
## whether it must also be turned.
func test_a_correction_knows_the_facing_now() -> void:
	var session: GameSession = GameSession.create(_level(14))
	var current: Array[Dictionary] = [{"type": ADDER, "pos": Vector2i(2, 2), "dir": RIGHT, "order": 0}]
	var target: Array[Dictionary] = [{"type": ADDER, "pos": Vector2i(3, 3), "dir": UP, "order": 0}]
	var moved: Array[Dictionary] = HintPlanner.corrections_between(current, target, session)
	assert_eq(moved[0]["kind"], HintPlanner.KIND_MOVE)
	assert_eq(moved[0]["have_dir"], RIGHT, "the moved piece faces right now")
	target = [{"type": ADDER, "pos": Vector2i(2, 2), "dir": UP, "order": 0}]
	var turned: Array[Dictionary] = HintPlanner.corrections_between(current, target, session)
	assert_eq(turned[0]["kind"], HintPlanner.KIND_ROTATE)
	assert_eq(turned[0]["have_dir"], RIGHT)
	var gone: Array[Dictionary] = HintPlanner.corrections_between(current, [] as Array[Dictionary], session)
	assert_eq(gone[0]["kind"], HintPlanner.KIND_REMOVE)
	assert_eq(gone[0]["have_dir"], RIGHT)
	var placed: Array[Dictionary] = HintPlanner.corrections_between([] as Array[Dictionary], target, session)
	assert_eq(placed[0]["kind"], HintPlanner.KIND_PLACE)
	assert_eq(placed[0]["have_dir"], Vector2i.ZERO, "nothing is there")


# ----------------------------------------------------------------------------
# The level's own hint on a phone
# ----------------------------------------------------------------------------

## The help sentence has two lines on an upright phone. A level's own hint
## that needs a third takes it from the readouts or is written smaller
## (Hud.set_status(), `own`; test_hint_smoke -- --own looks at narrower
## phones). On a phone 390 points wide none of levels 1 to 32 needs that
## (before 2026-12-25, 60 of the 224 texts did, none of them English, and the
## general line stood there instead). From 33 on the hints may be longer; a
## phone held upright mostly only speaks those.
func test_an_own_hint_of_the_first_levels_stands_whole_on_a_phone() -> void:
	const PHONE: float = 390.0
	const LINES: int = 2
	var width: float = PHONE - 2.0 * float(BoardLayout.EDGE_UPRIGHT)
	# The help line's type at text size 1.0, whatever size is saved here.
	var step: StringName = UiStyle.LABEL_VARIATIONS[UiStyle.LABEL_STATUS][0]
	var font: Font = UiStyle.font_for(step)
	var px: int = UiStyle.type_px_at(step, 1.0)
	for code: String in ["en", "nl", "he", "ru", "pl", "uk", "rm"]:
		var catalog: Dictionary = {}
		if code != "en":
			catalog = JSON.parse_string(FileAccess.get_file_as_string("res://locale/%s.json" % code))
		var cut: PackedStringArray = PackedStringArray()
		for n: int in range(1, 33):
			var own: String = _level(n).hint
			var text: String = str(catalog.get(own, own))
			if BalancedText.line_count(text, font, px, width) > LINES:
				cut.append("level %d: %s" % [n, text])
		assert_eq(cut, PackedStringArray(), "%s: every own hint of levels 1 to 32 stands in %d lines of %.0f points" % [code, LINES, width])


## Level 43, wave 3: the Tide left where wave 2 had it brings no Basis (the
## Observer ends short); back on the 6s, where wave 1 had it, it does. The
## hint said "take the Tide off, or Basis".
func test_level_43_says_where_the_tide_gets_too_cold() -> void:
	var level: LevelData = _level(43)
	var stored: Array = LevelVerifier.play(level, true)["arrangements"]
	var left: Array = stored.duplicate(true)
	left[2] = (stored[1] as Array).duplicate(true)
	assert_eq(LevelVerifier.play_schedule(level, left)["outcome"], &"incomplete", "left in wave 2's place: short, no Basis")
	var on_the_sixes: Array = stored.duplicate(true)
	on_the_sixes[2] = (stored[2] as Array) + (stored[0] as Array)
	assert_eq(LevelVerifier.play_schedule(level, on_the_sixes)["outcome"], &"stasis", "back on the 6s: Basis")
	assert_true(level.hint.contains("Wave 3: Tide off; too cold on the 6s."), level.hint)
