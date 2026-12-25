extends "res://tests/test_base.gd"
## PlanLines: the words over the board while a wave is planned (phone audit
## G1, G2, G3, G8): the next useful act for the board as it is, how to send
## the wave once a piece stands, what a refusal says instead, and the short
## and tiny form of each line. Pure: no board, no HUD.

const PlanLines := preload("res://src/systems/plan_lines.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")

const WHOLE: int = PlanLines.WHOLE
const SHORT: int = PlanLines.SHORT
const TINY: int = PlanLines.TINY


## A board as the lines see it: `values` over an empty board of a level with
## Pulse, one Observer and Kins only, one of them in hand by itself.
func _facts(values: Dictionary = {}) -> PlanLines.Facts:
	var facts: PlanLines.Facts = PlanLines.Facts.new()
	facts.in_hand = ADDER
	facts.left = [ADDER] as Array[int]
	facts.pulse = true
	for key: Variant in values:
		facts.set(StringName(str(key)), values[key])
	return facts


## A written line without the marks that keep "Kin [+]" in one piece.
func _plain(text: String) -> String:
	return text.replace("\u2066", "").replace("\u2069", "").replace("\u00a0", " ")


func _plan(values: Dictionary, form: int = 0) -> String:
	return _plain(PlanLines.plan(_facts(values))[form])


func _after(what: StringName, values: Dictionary, form: int = 0, dir: Vector2i = RIGHT) -> String:
	var facts: PlanLines.Facts = _facts(values)
	if what != PlanLines.REMOVED:
		facts.current = ADDER
		facts.current_dir = dir
	return _plain(PlanLines.after(facts, what, ADDER, dir)[form])


# ----------------------------------------------------------------------------
# The table of the work order: the line for the board as it is
# ----------------------------------------------------------------------------

func test_nothing_placed_and_a_type_in_hand() -> void:
	assert_eq(_plan({}), "Tap an empty cell to place Kin [+].")
	assert_eq(_plan({}, SHORT), "Tap an empty cell.")


func test_the_name_and_its_sign_stay_in_one_piece() -> void:
	var line: String = PlanLines.plan(_facts())[WHOLE]
	assert_true(line.contains("\u2066Kin\u00a0[+]\u2069"), "never parted at a line's end, never turned round in Hebrew: %s" % line)


func test_a_line_never_breaks_inside_the_question() -> void:
	# "The Kin faces down. All / set? Tap the Observer." in a narrow wing.
	for pulse: bool in [true, false]:
		var facts: PlanLines.Facts = _facts({"placed": 1, "current": ADDER, "pulse": pulse})
		var line: String = PlanLines.plan(facts)[WHOLE]
		assert_true(line.contains(" All\u00a0set? "), line)
		facts.spoken = true
		assert_true(PlanLines.spoken(facts).contains(" All set? "), "a screen reader hears plain words")


func test_nothing_placed_and_several_types() -> void:
	var several: Dictionary = {"in_hand": -1, "left": [ADDER, SUBTRACTOR] as Array[int]}
	assert_eq(_plan(several), "Tap Kin [+] or Tide [-], then an empty cell.")
	assert_eq(_plan(several, SHORT), "Tap a piece first.")
	# One of them picked from the tray: where it goes.
	several["in_hand"] = SUBTRACTOR
	several["picked"] = true
	assert_eq(_plan(several), "Tap an empty cell to place Tide [-].")


## "Tap a piece, then an empty cell." did not say which pieces are meant, the
## tray's or the board's (a new reader stopped there, 2026-12-24): the line
## names the ones with some left, as their tiles show them.
func test_the_line_names_what_there_is_to_choose_from() -> void:
	var all: Dictionary = {"in_hand": -1, "left": [ADDER, SUBTRACTOR, MULTIPLIER, DIVIDER] as Array[int]}
	assert_eq(_plan(all), "Tap Kin [+], Tide [-], Echo [*] or Prism [/], then an empty cell.")
	all["left"] = [SUBTRACTOR, DIVIDER] as Array[int]
	assert_eq(_plan(all), "Tap Tide [-] or Prism [/], then an empty cell.", "none left of the others")
	var line: String = PlanLines.plan(_facts(all))[WHOLE]
	assert_true(line.contains("\u2066Tide\u00a0[-]\u2069"), "a name and its sign stay in one piece: %s" % line)
	all["spoken"] = true
	assert_eq(PlanLines.spoken(_facts(all)), "Tap Tide or Prism, then an empty cell.", "a screen reader hears the names")


func test_one_type_put_back_in_the_tray() -> void:
	# The player pressed the tile again: nothing is in hand.
	var put_back: Dictionary = {"in_hand": -1}
	assert_eq(_plan(put_back), "Tap Kin [+], then an empty cell.")
	assert_eq(_plan(put_back, SHORT), "Tap Kin [+] first.")
	put_back["select_keys"] = "1-4"
	assert_eq(_plan(put_back), "Tap a piece (keys 1-4), then an empty cell.")
	assert_eq(_plan(put_back, SHORT), "Tap Kin [+] first.")


func test_the_current_piece() -> void:
	# Also while more Kins are in hand: the old line said "Kin armed" (#19).
	for left: Array[int] in [[ADDER] as Array[int], [] as Array[int]]:
		var board: Dictionary = {"placed": 1, "current": ADDER, "left": left, "in_hand": ADDER if not left.is_empty() else -1}
		assert_eq(_plan(board), "Tap the Kin to turn it. All set? Press Pulse.")
		assert_eq(_plan(board, SHORT), "Tap it to turn, or press Pulse.")
		assert_eq(_plan(board, TINY), "Press Pulse.")


## A piece that faces up is at the end of THE TAP CYCLE: the next tap takes it
## away, which is no advice (fourth phone round, R3-05: a hint had asked for
## the other Kin, and once it was closed the line sent the player to take back
## the right one). The line is the one for any other board; what the tap would
## do is said right after the turn (test_after_a_turn()).
func test_the_current_piece_faces_up() -> void:
	var board: Dictionary = {"placed": 1, "current": ADDER, "current_dir": UP}
	for form: int in [WHOLE, SHORT, TINY]:
		assert_eq(_plan(board, form), _plan({"placed": 1}, form))
	assert_eq(_plan(board), "Add a Kin [+], or press Pulse to send this wave.")
	assert_eq(_plan(board.merged({"in_hand": -1, "left": [] as Array[int]})), "Press Pulse to send this wave.")
	assert_eq(_plan(board.merged({"outlook": PlanLines.MANY, "got": 5, "need": 3, "in_hand": -1, "left": [] as Array[int]})), "Move or turn a piece. The Observer gets 5 of 3: too many.")


## A later wave opens on the board the last one left, and every wave asks for
## a change (spec 15.12). "Press Pulse to send this wave." stood over nine such
## boards that lost the try when a player did it (fourth phone round, big-2).
func test_a_later_wave_asks_for_a_change_first() -> void:
	var same: Dictionary = {"placed": 2, "untouched": true}
	assert_eq(_plan(same), "Add a Kin [+], or move a piece. All set? Press Pulse.")
	assert_eq(_plan(same, SHORT), "Add or move a piece.")
	assert_eq(_plan(same, TINY), "Add or move a piece.")
	assert_eq(_plan(same.merged({"in_hand": -1, "left": [ADDER, DIVIDER] as Array[int]})), "Add or move a piece. All set? Press Pulse.")
	var none: Dictionary = same.merged({"in_hand": -1, "left": [] as Array[int]})
	assert_eq(_plan(none), "Move or turn a piece. All set? Press Pulse.")
	assert_eq(_plan(none, SHORT), "Move or turn a piece.")
	assert_eq(_plan(none, TINY), "Move or turn a piece.")
	assert_eq(_plan(none.merged({"pulse": false})), "Move or turn a piece. All set? Tap the Observer.")
	assert_eq(_plan(none.merged({"outlook": PlanLines.FEW, "got": 1, "need": 3})), "Move or turn a piece. The Observer gets 1 of 3 so far.")
	assert_eq(_plan(same.merged({"in_hand": DIVIDER, "picked": true, "left": [ADDER, DIVIDER] as Array[int]})), "Tap an empty cell to place Prism [/]. All set? Press Pulse.")
	assert_eq(PlanLines.spoken(_facts(none.merged({"spoken": true}))), "Move or turn a piece. All set? Press Pulse.")


func test_pieces_stand_and_some_are_left() -> void:
	assert_eq(_plan({"placed": 1}), "Add a Kin [+], or press Pulse to send this wave.")
	assert_eq(_plan({"placed": 1}, SHORT), "Press Pulse to send this wave.")
	assert_eq(_plan({"placed": 1}, TINY), "Press Pulse.")
	assert_eq(_plan({"placed": 1, "in_hand": MULTIPLIER, "left": [MULTIPLIER] as Array[int]}), "Add an Echo [*], or press Pulse to send this wave.")
	var several: Dictionary = {"placed": 2, "in_hand": -1, "left": [ADDER, DIVIDER] as Array[int]}
	assert_eq(_plan(several), "Add a piece, or press Pulse to send this wave.")


func test_a_pick_from_the_tray_while_pieces_stand() -> void:
	var picked: Dictionary = {"placed": 2, "in_hand": DIVIDER, "picked": true, "left": [ADDER, DIVIDER] as Array[int]}
	assert_eq(_plan(picked), "Tap an empty cell to place Prism [/]. All set? Press Pulse.")
	assert_eq(_plan(picked, SHORT), "Tap an empty cell, or press Pulse.")
	assert_eq(_plan(picked, TINY), "Tap an empty cell.")


func test_pieces_stand_and_none_are_left() -> void:
	var used_up: Dictionary = {"placed": 1, "in_hand": -1, "left": [] as Array[int]}
	assert_eq(_plan(used_up), "Press Pulse to send this wave.")
	assert_eq(_plan(used_up, SHORT), "Press Pulse.")


func test_the_observer_sends_where_pulse_has_no_word() -> void:
	# Levels 1-13 have no Pulse; on narrow phones it shows no word.
	assert_eq(_plan({"pulse": false, "placed": 1, "current": ADDER}), "Tap the Kin to turn it. All set? Tap the Observer.")
	assert_eq(_plan({"pulse": false, "placed": 1, "current": ADDER}, SHORT), "Tap it to turn, or tap the Observer.")
	assert_eq(_plan({"pulse": false, "placed": 1, "current": ADDER}, TINY), "Tap the Observer.")
	assert_eq(_plan({"pulse": false, "placed": 1}), "Add a Kin [+], or tap the Observer to send this wave.")
	assert_eq(_plan({"pulse": false, "placed": 1, "in_hand": -1, "left": [] as Array[int]}), "Tap the Observer to send this wave.")
	assert_eq(_plan({"pulse": false, "placed": 1, "in_hand": -1, "left": [] as Array[int]}, SHORT), "Tap the Observer.")


## Levels 1-10 have one wave, and "wave" is level 11's word: there a line says
## what the tap does with the word of the first lesson, the stream.
func test_a_board_of_one_wave_sends_the_stream() -> void:
	var none_left: Dictionary = {"pulse": false, "placed": 1, "in_hand": -1, "left": [] as Array[int]}
	assert_eq(_plan({"pulse": false, "streams": 1, "placed": 1}), "Add a Kin [+], or tap the Observer to send the stream.")
	assert_eq(_plan({"pulse": false, "streams": 2, "placed": 1}), "Add a Kin [+], or tap the Observer to send the streams.")
	assert_eq(_plan({"pulse": false, "streams": 3, "observers": 2, "placed": 1}), "Add a Kin [+], or tap an Observer to send the streams.")
	assert_eq(_plan(none_left.merged({"streams": 1})), "Tap the Observer to send the stream.")
	assert_eq(_plan(none_left.merged({"streams": 2, "observers": 2})), "Tap an Observer to send the streams.")
	assert_eq(_plan(none_left.merged({"streams": 2}), SHORT), "Tap the Observer.")


## THE READY LINE of a board with no Pulse says what the tap does (a new
## player read "Now tap the Observer." and asked what for).
func test_the_ready_line_says_what_the_tap_does() -> void:
	assert_eq(PlanLines.send_now(1, 1), "Now tap the Observer to send the stream.")
	assert_eq(PlanLines.send_now(1, 2), "Now tap the Observer to send the streams.")
	assert_eq(PlanLines.send_now(2, 3), "Now tap an Observer to send the streams.")
	assert_eq(PlanLines.send_now(1, 0), "Now tap the Observer to send this wave.", "a board of several waves")
	assert_eq(PlanLines.send_now(2, 0), "Now tap an Observer to send this wave.")


# ----------------------------------------------------------------------------
# THE OUTLOOK: a line never offers a pulse that is sure to lose the try
# (phone audit, second picture round: "Press Pulse to send this wave." stood
# over boards that lost it at once). It says what this board gives instead,
# in the numbers the ring and the gauge show.
# ----------------------------------------------------------------------------

var NO_LEFT: Dictionary = {"placed": 1, "in_hand": -1, "left": [] as Array[int]}


func test_the_last_wave_short_of_the_number() -> void:
	var few: Dictionary = {"outlook": PlanLines.FEW, "got": 1, "need": 3}
	assert_eq(_plan(few.merged({"placed": 1})), "Add a Kin [+], or move a piece. The Observer gets 1 of 3 so far.")
	assert_eq(_plan(few.merged({"placed": 1}), SHORT), "Add or move a piece.")
	assert_eq(_plan(few.merged({"placed": 1}), TINY), "Add or move a piece.")
	assert_eq(_plan(few.merged({"placed": 2, "in_hand": -1, "left": [ADDER, DIVIDER] as Array[int]})), "Add or move a piece. The Observer gets 1 of 3 so far.")
	assert_eq(_plan(few.merged(NO_LEFT)), "Move or turn a piece. The Observer gets 1 of 3 so far.")
	assert_eq(_plan(few.merged(NO_LEFT), SHORT), "Move or turn a piece.")
	assert_eq(_plan(few.merged({"placed": 1, "current": ADDER})), "Tap the Kin to turn it. The Observer gets 1 of 3 so far.")
	assert_eq(_plan(few.merged({"placed": 1, "current": ADDER}), SHORT), "Tap it to turn.")
	assert_eq(_plan(few.merged({"placed": 1, "current": ADDER, "current_dir": UP}), SHORT), "Add or move a piece.")
	assert_eq(_plan(few.merged({"placed": 2, "in_hand": DIVIDER, "picked": true})), "Tap an empty cell to place Prism [/]. The Observer gets 1 of 3 so far.")
	assert_eq(_plan(few.merged({"observers": 2}).merged(NO_LEFT)), "Move or turn a piece. One Observer gets 1 of 3 so far.")
	# An empty board asks for the first piece, whatever it gives.
	assert_eq(_plan(few), "Tap an empty cell to place Kin [+].")


func test_a_wave_that_puts_the_number_out_of_reach() -> void:
	var most: Dictionary = {"outlook": PlanLines.AT_MOST, "got": 2, "need": 3}
	assert_eq(_plan(most.merged({"placed": 1, "current": ADDER})), "Tap the Kin to turn it. Like this, the Observer ends with 2 of 3 at best.")
	assert_eq(_plan(most.merged({"observers": 2}).merged(NO_LEFT)), "Move or turn a piece. Like this, one Observer ends with 2 of 3 at best.")
	# The ring shows the number after this pulse, so the line says that it
	# speaks of the whole level (fourth phone round, N1). The number is what the
	# Emitters still send, a bound and no promise ("at best"): level 43 can
	# reach only 60 where it is 65 (fourth review, 2026-12-24).
	assert_eq(_after(PlanLines.MOVED, most.merged({"placed": 1}), TINY), "Ends with 2 of 3 at best.")


func test_a_board_that_gives_too_many() -> void:
	var many: Dictionary = {"outlook": PlanLines.MANY, "got": 22, "need": 19}
	assert_eq(_plan(many.merged(NO_LEFT)), "Move or turn a piece. The Observer gets 22 of 19: too many.")
	assert_eq(_plan(many.merged(NO_LEFT), SHORT), "The Observer gets 22 of 19: too many.", "the warning stays, not the act")
	assert_eq(_plan(many.merged(NO_LEFT), TINY), "22 of 19: too many.")
	assert_eq(_plan(many.merged({"placed": 1, "current": ADDER, "observers": 2}), SHORT), "One Observer gets 22 of 19: too many.")


func test_a_board_that_ends_off_the_middle_of_the_gauge() -> void:
	var hot: Dictionary = {"outlook": PlanLines.HOT, "percent": 70}
	assert_eq(_plan(hot.merged(NO_LEFT)), "Move or turn a piece. Chaos ends at 70%: too much.")
	assert_eq(_plan(hot.merged(NO_LEFT), SHORT), "Chaos ends at 70%: too much.")
	assert_eq(_plan(hot.merged(NO_LEFT), TINY), "Too much chaos.")
	var cold: Dictionary = {"outlook": PlanLines.COLD, "percent": 12}
	assert_eq(_plan(cold.merged(NO_LEFT)), "Move or turn a piece. Chaos ends at 12%: too little.")
	assert_eq(_plan(cold.merged(NO_LEFT), TINY), "Too little chaos.")


func test_a_missing_combo() -> void:
	assert_eq(_plan({"outlook": PlanLines.COMBO}.merged(NO_LEFT)), "Move or turn a piece. A combo is missing.")


func test_a_try_that_is_lost_already() -> void:
	# The Emitters have too little left: no board helps, so no act is named.
	var lost: Dictionary = {"outlook": PlanLines.LOST}
	assert_eq(_plan(lost.merged({"placed": 1, "current": ADDER})), "This try can't be won any more. Tap Restart.")
	assert_eq(_plan(lost), "This try can't be won any more. Tap Restart.", "also on an empty board")
	# The middle form still says why (fourth phone round, big-14: at the
	# largest letters "Tap Restart." stood alone over a clock that ran).
	assert_eq(_plan(lost, SHORT), "Can't be won now. Tap Restart.")
	assert_eq(_plan(lost, TINY), "Tap Restart.")
	assert_eq(_after(PlanLines.PLACED, lost.merged({"placed": 1}), SHORT), "Can't be won now. Tap Restart.")
	assert_eq(_after(PlanLines.MOVED, lost.merged({"placed": 1}), SHORT), "Can't be won now. Tap Restart.")
	assert_eq(_plan(lost.merged({"rewind": true}), SHORT), "Can't be won now. Rewind a wave.")
	assert_eq(_plan(lost.merged({"rewind": true})), "This try can't be won any more. Rewind a wave.")
	assert_eq(_plan(lost.merged({"rewind": true}), TINY), "Rewind a wave.")


func test_after_an_action_the_board_s_number() -> void:
	var few: Dictionary = {"placed": 1, "outlook": PlanLines.FEW, "got": 1, "need": 3}
	assert_eq(_after(PlanLines.PLACED, few), "Kin placed. Tap it to turn. The Observer gets 1 of 3 so far.")
	assert_eq(_after(PlanLines.PLACED, few, SHORT), "Tap it to turn.")
	assert_eq(_after(PlanLines.TURNED, few, 0, DOWN), "The Kin faces down. The Observer gets 1 of 3 so far.")
	assert_eq(_after(PlanLines.TURNED, few, 0, UP), "The Kin faces up. One more tap takes it back. The Observer gets 1 of 3 so far.")
	assert_eq(_after(PlanLines.MOVED, few), "Kin moved. The Observer gets 1 of 3 so far.")
	assert_eq(_after(PlanLines.MOVED, few, SHORT), "The Observer gets 1 of 3 so far.")
	assert_eq(_after(PlanLines.REMOVED, few.merged({"again": ADDER})), "Kin taken back. Tap again to place it. The Observer gets 1 of 3 so far.")
	assert_eq(_after(PlanLines.REMOVED, few.merged({"again": ADDER}), SHORT), "Tap again to place it.")
	assert_eq(_after(PlanLines.REMOVED, few), "Kin taken back. Add a Kin [+], or move a piece. The Observer gets 1 of 3 so far.")
	var many: Dictionary = {"placed": 1, "outlook": PlanLines.MANY, "got": 5, "need": 4}
	assert_eq(_after(PlanLines.TURNED, many, 0, DOWN), "The Kin faces down. The Observer gets 5 of 4: too many.")
	assert_eq(_after(PlanLines.TURNED, many, SHORT, DOWN), "The Observer gets 5 of 4: too many.")


func test_no_line_offers_a_losing_pulse() -> void:
	for pulse: bool in [true, false]:
		for outlook: StringName in PlanLines.OUTLOOKS:
			for board: Dictionary in [{"placed": 1}, {"placed": 1, "current": ADDER}, {"placed": 1, "current": ADDER, "current_dir": UP}, NO_LEFT, {"placed": 2, "in_hand": DIVIDER, "picked": true}]:
				var values: Dictionary = board.merged({"pulse": pulse, "outlook": outlook, "got": 1, "need": 3, "percent": 70})
				var lines: PackedStringArray = PlanLines.plan(_facts(values))
				lines.append(PlanLines.spoken(_facts(values)))
				for what: StringName in [PlanLines.PLACED, PlanLines.TURNED, PlanLines.MOVED, PlanLines.REMOVED]:
					lines.append_array(PlanLines.after(_facts(values), what, ADDER, DOWN))
				for line: String in lines:
					assert_false(line.contains("Pulse") or line.contains("Tap the Observer") or line.contains("tap the Observer"), "%s: %s" % [outlook, line])


func test_several_observers() -> void:
	assert_eq(_plan({"pulse": false, "observers": 2, "placed": 1, "current": ADDER}), "Tap the Kin to turn it. All set? Tap an Observer.")
	assert_eq(_plan({"pulse": false, "observers": 2, "placed": 1, "current": ADDER}, SHORT), "Tap it to turn, or tap an Observer.")
	assert_eq(_after(PlanLines.TURNED, {"pulse": false, "observers": 2, "placed": 1}, SHORT, UP), "Tap it to take it back, or tap an Observer.")
	assert_eq(_plan({"pulse": false, "observers": 2, "placed": 1}), "Add a Kin [+], or tap an Observer to send this wave.")
	assert_eq(_plan({"pulse": false, "observers": 3, "placed": 1, "in_hand": -1, "left": [] as Array[int]}), "Tap an Observer to send this wave.")


func test_the_keys_are_named_while_key_hints_show() -> void:
	var keys: Dictionary = {"rotate_key": "R", "remove_key": "X", "select_keys": "1-4"}
	var current: Dictionary = keys.merged({"placed": 1, "current": ADDER})
	assert_eq(_plan(current), "Tap the Kin or press R to turn it. All set? Press Pulse.")
	assert_eq(_plan(current, SHORT), "Tap it to turn, or press Pulse.", "the short form names no key")
	var several: Dictionary = keys.merged({"in_hand": -1, "left": [ADDER, SUBTRACTOR] as Array[int]})
	assert_eq(_plan(several), "Tap a piece (keys 1-4), then an empty cell.")
	several["placed"] = 1
	assert_eq(_plan(several), "Add a piece (keys 1-4), or press Pulse to send this wave.")


# ----------------------------------------------------------------------------
# After an action
# ----------------------------------------------------------------------------

func test_after_a_placement() -> void:
	assert_eq(_after(PlanLines.PLACED, {"placed": 1}), "Kin placed. Tap it to turn. All set? Press Pulse.")
	assert_eq(_after(PlanLines.PLACED, {"placed": 1}, SHORT), "Tap it to turn, or press Pulse.")
	assert_eq(_after(PlanLines.PLACED, {"placed": 1}, TINY), "Press Pulse.")
	assert_eq(_after(PlanLines.PLACED, {"placed": 1, "pulse": false}), "Kin placed. Tap it to turn. All set? Tap the Observer.")
	assert_eq(_after(PlanLines.PLACED, {"placed": 1, "rotate_key": "R"}), "Kin placed. Tap it or press R to turn. All set? Press Pulse.")


func test_after_a_turn() -> void:
	assert_eq(_after(PlanLines.TURNED, {"placed": 1}, WHOLE, DOWN), "The Kin faces down. All set? Press Pulse.")
	assert_eq(_after(PlanLines.TURNED, {"placed": 1}, SHORT, DOWN), "Tap it to turn, or press Pulse.")
	# The last turn before the clear says what the next tap does.
	assert_eq(_after(PlanLines.TURNED, {"placed": 1}, WHOLE, UP), "The Kin faces up. One more tap takes it back. All set? Press Pulse.")
	assert_eq(_after(PlanLines.TURNED, {"placed": 1}, SHORT, UP), "Tap it to take it back, or press Pulse.")


## A piece dragged away and back, or turned all the way round: the board is
## again the one the last wave left, so the line asks for a change again. It
## said "Kin moved. All set? Press Pulse." on 19 later waves, and on 16 of
## them that pulse loses the try (fourth review, 2026-12-24).
func test_after_a_change_that_was_undone_a_later_wave_asks_again() -> void:
	var same: Dictionary = {"placed": 2, "untouched": true}
	assert_eq(_after(PlanLines.MOVED, same), "Kin moved. Add a Kin [+], or move a piece. All set? Press Pulse.")
	assert_eq(_after(PlanLines.MOVED, same, SHORT), "Add or move a piece.")
	assert_eq(_after(PlanLines.MOVED, same, TINY), "Add or move a piece.")
	var none: Dictionary = same.merged({"in_hand": -1, "left": [] as Array[int]})
	assert_eq(_after(PlanLines.MOVED, none), "Kin moved. Move or turn a piece. All set? Press Pulse.")
	assert_eq(_after(PlanLines.TURNED, none, WHOLE, RIGHT), "The Kin faces right. Move or turn a piece. All set? Press Pulse.")
	assert_eq(_after(PlanLines.TURNED, none, SHORT, RIGHT), "Move or turn a piece.")
	assert_eq(_after(PlanLines.TURNED, none, WHOLE, UP), "The Kin faces up. One more tap takes it back. Move or turn a piece. All set? Press Pulse.")
	assert_eq(_after(PlanLines.PLACED, same), "Kin placed. Tap it to turn. All set? Press Pulse.", "a placed piece is offered its turn, which is a change")
	var short: Dictionary = same.merged({"outlook": PlanLines.FEW, "got": 1, "need": 3})
	assert_eq(_after(PlanLines.MOVED, short), "Kin moved. The Observer gets 1 of 3 so far.", "what is wrong says enough")


func test_after_a_move() -> void:
	assert_eq(_after(PlanLines.MOVED, {"placed": 1}), "Kin moved. All set? Press Pulse.")
	assert_eq(_after(PlanLines.MOVED, {"placed": 1, "pulse": false, "observers": 2}), "Kin moved. All set? Tap an Observer.")


## THE TAP CYCLE goes on: right after the tap that took a piece back, the
## next tap on that cell places it again, and the line says so.
func test_after_the_tap_cycle_took_a_piece_back() -> void:
	assert_eq(_after(PlanLines.REMOVED, {"again": ADDER}), "Kin taken back. Tap again to place it.")
	assert_eq(_after(PlanLines.REMOVED, {"again": ADDER}, SHORT), "Tap again to place it.")
	assert_eq(_after(PlanLines.REMOVED, {"again": ADDER, "placed": 1}), "Kin taken back. Tap again to place it. All set? Press Pulse.")
	assert_eq(_after(PlanLines.REMOVED, {"again": ADDER, "placed": 1}, SHORT), "Tap again to place it, or press Pulse.")
	assert_eq(_after(PlanLines.REMOVED, {"again": ADDER, "placed": 1, "pulse": false}, SHORT), "Tap again to place it, or tap the Observer.")


func test_after_a_piece_was_taken_back() -> void:
	# What happened, then the line of the board as it is now.
	assert_eq(_after(PlanLines.REMOVED, {}), "Kin taken back. Tap an empty cell to place Kin [+].")
	assert_eq(_after(PlanLines.REMOVED, {}, SHORT), "Tap an empty cell.")
	assert_eq(_after(PlanLines.REMOVED, {"placed": 1}), "Kin taken back. Add a Kin [+], or press Pulse to send this wave.")
	assert_eq(_after(PlanLines.REMOVED, {"placed": 1}, SHORT), "Press Pulse to send this wave.")
	# Another piece may still be the current one: "Tap it to turn" would mean
	# the one that is gone.
	assert_eq(_after(PlanLines.REMOVED, {"placed": 1, "current": ADDER}), "Kin taken back. Add a Kin [+], or press Pulse to send this wave.")
	assert_eq(_after(PlanLines.REMOVED, {"placed": 1, "current": ADDER}, SHORT), "Press Pulse to send this wave.")
	var facts: PlanLines.Facts = _facts({"placed": 1, "current": ADDER})
	PlanLines.after(facts, PlanLines.REMOVED, ADDER, RIGHT)
	assert_eq(facts.current, ADDER, "the board's facts stay as they were")


# ----------------------------------------------------------------------------
# Refusals (G3): what to do instead
# ----------------------------------------------------------------------------

func test_a_refusal_says_what_to_do_instead() -> void:
	assert_eq(PlanLines.no_stock(ADDER)[WHOLE], "No Kin left. Tap a placed Kin until it is gone.")
	assert_eq(PlanLines.no_stock(ADDER)[SHORT], "Tap a placed Kin until it is gone.")
	assert_eq(PlanLines.no_stock(ADDER)[TINY], "No Kin left.")
	assert_eq(PlanLines.taken(Names.EMITTER)[WHOLE], "An Emitter stands here. Pick an empty cell.")
	assert_eq(PlanLines.taken(Names.OBSERVER)[WHOLE], "An Observer stands here. Pick an empty cell.")
	assert_eq(PlanLines.taken(Names.BARRIER)[WHOLE], "A Barrier stands here. Pick an empty cell.")
	assert_eq(PlanLines.taken(Names.operator(ADDER))[WHOLE], "A Kin stands here. Pick an empty cell.")
	assert_eq(PlanLines.taken(Names.operator(MULTIPLIER))[WHOLE], "An Echo stands here. Pick an empty cell.")
	assert_eq(PlanLines.taken(Names.BARRIER)[SHORT], "Pick an empty cell.")
	assert_eq(PlanLines.not_here(SUBTRACTOR)[WHOLE], "This level has no Tide.")
	assert_eq(PlanLines.drop()[WHOLE], "Drop it on an empty cell.")
	assert_eq(PlanLines.keep_holding()[WHOLE], "Keep holding to take it back.")
	assert_eq(PlanLines.pick_empty(), PackedStringArray(["Pick an empty cell.", "Pick an empty cell.", "Pick an empty cell."]))
	assert_eq(PlanLines.no_piece("")[WHOLE], "Move to a piece first.")
	assert_eq(PlanLines.no_piece("R")[WHOLE], "Move to a piece first, then press R.")
	assert_eq(PlanLines.no_piece("R")[SHORT], "Move to a piece first.")


## The rewind's refusals on the status line: everyday words, no prices (the
## button's description and the spoken text keep them).
func test_a_look_at_what_stands_on_a_cell() -> void:
	# A tap or a hold with nothing in hand: what stands there, in one plain
	# sentence, with no facing (the cell's arrow has it).
	assert_eq(PlanLines.emitter("Amplitude", 3), PackedStringArray(["The Emitter sends 3 Amplitude particles this wave.", "The Emitter sends 3 this wave.", "The Emitter sends 3."]))
	assert_eq(PlanLines.emitter("Decay", 1)[WHOLE], "The Emitter sends 1 Decay particle this wave.")
	assert_eq(PlanLines.emitter("Decay", 0), PackedStringArray(["The Emitter sends nothing this wave.", "The Emitter sends nothing.", "The Emitter sends nothing."]))
	# A board with a single wave names none (waves are taught on level 11).
	assert_eq(PlanLines.emitter("Amplitude", 3, true), PackedStringArray(["The Emitter sends 3 Amplitude particles.", "The Emitter sends 3.", "The Emitter sends 3."]))
	assert_eq(PlanLines.emitter("Decay", 1, true)[WHOLE], "The Emitter sends 1 Decay particle.")
	assert_eq(PlanLines.emitter("Decay", 0, true)[WHOLE], "The Emitter sends nothing.")
	assert_eq(PlanLines.observer("O2", "Decay", 1, 3), PackedStringArray(["O2 takes Decay: 1 of 3.", "O2: 1 of 3.", "O2: 1 of 3."]))
	assert_eq(PlanLines.observer("", "any type", 0, 2)[WHOLE], "The Observer takes any type: 0 of 2.")
	assert_eq(PlanLines.barrier(), PackedStringArray(["A Barrier stops particles.", "A Barrier stops particles.", "A Barrier stops particles."]))


func test_a_refused_rewind_says_why_in_everyday_words() -> void:
	assert_eq(RewindStamina.refusal_forms(RewindStamina.REASON_NO_STAMINA)[WHOLE], "Rewind has too few dots left. They come back when you get further than before.")
	assert_eq(RewindStamina.refusal_forms(RewindStamina.REASON_FIRST_WAVE)[SHORT], "This is the first wave.")
	assert_eq(RewindStamina.refusal_forms(RewindStamina.REASON_NOT_PLANNING)[SHORT], "Wait for the pulse to end.")
	for reason: StringName in [RewindStamina.REASON_NO_STAMINA, RewindStamina.REASON_FIRST_WAVE, RewindStamina.REASON_NOT_PLANNING]:
		var forms: PackedStringArray = RewindStamina.refusal_forms(reason)
		assert_eq(forms.size(), 3)
		assert_true(forms[WHOLE].length() > forms[SHORT].length() and not forms[TINY].is_empty(), "%s: %s" % [reason, forms])
		assert_false(forms[WHOLE].contains("costs"), "no price in '%s'" % forms[WHOLE])
	assert_eq(RewindStamina.refusal_forms(&""), PackedStringArray(["", "", ""]), "nothing refused, nothing to say")


# ----------------------------------------------------------------------------
# After a miss or a rewind
# ----------------------------------------------------------------------------

func test_after_a_miss_or_a_rewind_the_line_says_what_to_do() -> void:
	assert_eq(PlanLines.change(_facts()), "Change the board, then press Pulse.")
	assert_eq(PlanLines.change(_facts({"pulse": false})), "Change the board, then tap the Observer.")
	assert_eq(PlanLines.change(_facts({"pulse": false, "observers": 2})), "Change the board, then tap an Observer.")
	# What to do outlives which wave it is: the wave readout shows that too.
	# Back at a wave that is lost too: no change of the board helps there.
	var lost: PlanLines.Facts = _facts({"outlook": PlanLines.LOST, "rewind": true})
	assert_eq(PlanLines.rewound(lost, 2, 3), PackedStringArray([
		"Back at wave 2 of 3. This try can't be won any more. Rewind a wave.", "Can't be won now. Rewind a wave.", "Rewind a wave."]))
	assert_eq(PlanLines.rewound(_facts(), 1, 2), PackedStringArray([
		"Back at wave 1 of 2. Change the board, then press Pulse.", "Change the board, then press Pulse.", "Back at wave 1 of 2."]))
	# Follow me's wave, right as it is: nothing is to be changed (fourth
	# review, 2026-12-24).
	assert_eq(PlanLines.rewound(_facts(), 1, 2, PackedStringArray(["Now Pulse, or tap the Observer.", "Now Pulse.", ""])), PackedStringArray([
		"Back at wave 1 of 2. Now Pulse, or tap the Observer.", "Now Pulse.", ""]))


# ----------------------------------------------------------------------------
# The miss (levels 1 to 10)
# ----------------------------------------------------------------------------

func test_an_end_of_the_gauge_says_why_and_where_to_keep_it() -> void:
	# The end plate has the name ("CHAOS REACHED OVERLORD"); the line under it
	# says what that means.
	assert_eq(PlanLines.gauge_end(true, 78), PackedStringArray([
		"Too much chaos: 78 percent. Keep it in the middle of the bar.", "Too much chaos. Keep it in the middle.", "Too much chaos."]))
	assert_eq(PlanLines.gauge_end(false, 9), PackedStringArray([
		"Too little chaos: 9 percent. Keep it in the middle of the bar.", "Too little chaos. Keep it in the middle.", "Too little chaos."]))


func test_a_missing_combo_in_few_words() -> void:
	assert_eq(PlanLines.no_combo(), "A combo is missing.")


func test_the_miss_line_keeps_its_two_halves_when_it_is_short() -> void:
	assert_eq(PlanLines.miss_short(0, 2, ""), "2 short. Try again.")
	assert_eq(PlanLines.miss_short(1, 2, ""), "One short. Try again.")
	assert_eq(PlanLines.miss_short(3, 2, ""), "One too many. Try again.")
	assert_eq(PlanLines.miss_short(5, 2, ""), "3 too many. Try again.")
	assert_eq(PlanLines.miss_short(0, 2, "O2"), "O2: 2 short. Try again.")


# ----------------------------------------------------------------------------
# Rules for every line
# ----------------------------------------------------------------------------

## Every board a line can be asked for: [name, facts].
func _boards() -> Array:
	var found: Array = []
	for pulse: bool in [true, false]:
		for observers: int in [1, 2]:
			for left: Array[int] in [[] as Array[int], [ADDER] as Array[int], [ADDER, MULTIPLIER] as Array[int]]:
				for hand: int in [-1, ADDER, MULTIPLIER]:
					if hand >= 0 and not left.has(hand):
						continue
					for placed: int in [0, 1, 3]:
						for current: int in [-1, ADDER, MULTIPLIER]:
							if current >= 0 and placed == 0:
								continue
							for dir: Vector2i in GameTypes.DIRECTIONS:
								if current < 0 and dir != RIGHT:
									continue
								for keys: Array in [["", "", ""], ["R", "X", "1-4"]]:
									var facts: PlanLines.Facts = _facts({
										"pulse": pulse, "observers": observers, "left": left, "in_hand": hand,
										"picked": left.size() > 1 and hand >= 0, "placed": placed, "current": current, "current_dir": dir,
										"rotate_key": keys[0], "remove_key": keys[1], "select_keys": keys[2]})
									found.append(["pulse %s, %d Observers, left %s, hand %d, placed %d, current %d %s, keys %s" % [
										pulse, observers, left, hand, placed, current, dir, keys], facts])
	return found


func test_every_form_says_how_to_send_once_a_piece_stands() -> void:
	for entry: Array in _boards():
		var facts: PlanLines.Facts = entry[1]
		if facts.placed == 0:
			continue
		var forms: PackedStringArray = PlanLines.plan(facts)
		var word: String = "Pulse" if facts.pulse else Names.OBSERVER
		for form: int in [WHOLE, SHORT, TINY]:
			# The one form without it: a type picked from the tray, on the
			# smallest room, says where that tap goes.
			if form == TINY and (facts.current < 0 or facts.current_dir == UP) and facts.picked and facts.in_hand >= 0:
				continue
			assert_true(forms[form].contains(word), "%s, form %d: '%s'" % [entry[0], form, forms[form]])


func test_every_line_has_three_forms_that_get_shorter() -> void:
	for entry: Array in _boards():
		var facts: PlanLines.Facts = entry[1]
		var lines: Array[PackedStringArray] = [PlanLines.plan(facts)]
		if facts.current >= 0:
			for what: StringName in [PlanLines.PLACED, PlanLines.TURNED, PlanLines.MOVED]:
				lines.append(PlanLines.after(facts, what, facts.current, facts.current_dir))
		else:
			lines.append(PlanLines.after(facts, PlanLines.REMOVED, ADDER, RIGHT))
		for forms: PackedStringArray in lines:
			assert_eq(forms.size(), 3)
			for text: String in forms:
				assert_false(text.is_empty(), "%s has an empty form: %s" % [entry[0], forms])
			assert_true(_plain(forms[WHOLE]).length() >= _plain(forms[SHORT]).length(), "%s: %s" % [entry[0], forms])
			assert_true(_plain(forms[SHORT]).length() >= _plain(forms[TINY]).length(), "%s: %s" % [entry[0], forms])


func test_no_written_line_has_a_place_or_the_word_armed() -> void:
	for entry: Array in _boards():
		var facts: PlanLines.Facts = entry[1]
		var texts: PackedStringArray = PlanLines.plan(facts)
		if facts.current >= 0:
			for what: StringName in [PlanLines.PLACED, PlanLines.TURNED, PlanLines.MOVED]:
				texts.append_array(PlanLines.after(facts, what, facts.current, facts.current_dir))
		else:
			texts.append_array(PlanLines.after(facts, PlanLines.REMOVED, ADDER, RIGHT))
		for text: String in texts:
			for word: String in ["armed", "facing", "row ", "column", "cell is a"]:
				assert_false(text.contains(word), "'%s' in '%s'" % [word, text])


# ----------------------------------------------------------------------------
# What a screen reader hears for the line
# ----------------------------------------------------------------------------

func test_the_spoken_line_keeps_the_keys_and_the_detail() -> void:
	var keys: Dictionary = {"spoken": true, "rotate_key": "R", "remove_key": "X", "select_keys": "1-4"}
	assert_eq(PlanLines.spoken(_facts(keys)), "Kin armed, facing right. Tap an empty cell to place it.")
	assert_eq(PlanLines.spoken(_facts(keys.merged({"placed": 1, "current": ADDER}))),
		"Tap or press R to turn. After up, a tap takes it away. Drag to move, X to remove. All set? Press Pulse.")
	assert_eq(PlanLines.spoken(_facts(keys.merged({"placed": 1}))), "Add a Kin, or press Pulse to send this wave.", "a screen reader hears the name, not its sign")
	assert_eq(PlanLines.spoken(_facts(keys.merged({"in_hand": -1, "left": [ADDER, SUBTRACTOR] as Array[int]}))),
		"Tap a piece (keys 1-4), then an empty cell.")
	assert_eq(PlanLines.spoken(_facts(keys.merged({"placed": 1, "in_hand": -1, "left": [] as Array[int]}))), "Press Pulse to send this wave.")
