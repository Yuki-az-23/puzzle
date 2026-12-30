extends RefCounted
## PlanLines: the words of the help sentence while a wave is planned (phone
## audit G1, G2, G3, G8). Pure: the board (src/main/game_board.gd) describes
## itself in a Facts and writes what comes back; nothing here knows a cell, a
## node or a key binding.
##
##     var facts: PlanLines.Facts = PlanLines.Facts.new()
##     facts.placed = 1 ...
##     var forms: PackedStringArray = PlanLines.plan(facts)   # [WHOLE, SHORT, TINY]
##
## THREE FORMS. Every line comes as [whole, short, tiny]; the HUD writes the
## longest that fits its place (Hud.set_status()). The whole form names the
## keys it is given, the short and the tiny one never do.
##
## THE NEXT USEFUL ACT (plan()), decided by the board first and only then by
## what is in hand, so a level that arms its one type by itself does not go
## on asking for a placement that is done:
##   a current piece        "Tap the Kin to turn it. All set? Press Pulse."
##                          (the board gives one only while the player can see
##                          which it is: GameBoard._current_is_clear())
##     ... that faces up    the line for any other board: the next tap of THE
##                          TAP CYCLE clears it, which is no advice (fourth
##                          phone round, R3-05); after() says what it would do
##   nothing placed         "Tap an empty cell to place Kin [+]."; several
##                          types and none in hand, the ones with some left
##                          by name: "Tap Kin [+] or Tide [-], then an empty
##                          cell."
##   pieces, some left      "Add a Kin [+], or press Pulse to send this
##                          wave."; one just picked from the tray: where it
##                          goes, then how to send
##   pieces, none left      "Press Pulse to send this wave."
##   a later wave, nothing  "Move or turn a piece. All set? Press Pulse." /
##   changed yet            "Add a Kin [+], or move a piece. ...": every wave
##                          asks for a change (spec 15.12; `untouched`). Nine
##                          middle waves with an empty tray used to open with
##                          "Press Pulse to send this wave.", and that lost
##                          the try (fourth phone round, big-2)
## Once a piece stands every line says how to send the wave, but where that
## would lose the try:
##
## THE OUTLOOK (phone audit, second picture round 2026-12-22: "Press Pulse to
## send this wave." stood over boards that lost the try at once). The board
## asks its preview what the pulse would do (`outlook`). Where the try would
## end without a win, or could not be won after it, the line does not offer
## the pulse; its second half says what this board gives, in the numbers the
## Observer's ring and the gauge show already:
##   FEW      the last wave, an Observer short   "The Observer gets 1 of 3 so
##                                               far."
##   AT_MOST  a wave after which the Emitters    "Like this, the Observer ends
##            have too little left               with 2 of 3 at best." (its ring
##                                               shows the number after this
##                                               pulse, another one)
##   MANY     an Observer over its number        "The Observer gets 22 of 19:
##                                               too many."
##   HOT      chaos ends the try, or is over     "Chaos ends at 70%: too much."
##   COLD     or under the middle zone after     "Chaos ends at 12%: too
##            the last wave                      little."
##   COMBO    the last wave without a combo      "A combo is missing."
##            the level asks for
##   LOST     the Emitters have too little left  "This try can't be won any
##            whatever stands here               more. Tap Restart."
## With several Observers it is "One Observer": its number tells which one,
## and its tag is not drawn on small cells. A line still never says that a
## board is right: only the board's ready line does.
##
## HOW TO SEND: "Press Pulse." where Pulse shows its word, else (levels with
## no Pulse, a narrow phone's Pulse) "Tap the Observer." / "Tap an Observer."
## What that does is "to send this wave"; on a board of one wave with no Pulse
## (levels 1-10) "to send the stream", the word of level 1's lesson, since
## "wave" is new on level 11 (`streams`). send_now() is the ready line there.
##
## AFTER AN ACTION (after()): one sentence for what happened, then the next
## act: "Kin placed. Tap it to turn. All set? Press Pulse."; after the tap
## that took a piece back, "Kin taken back. Tap again to place it.".
##
## A REFUSAL says what to do instead: no_stock(), taken(), not_here(), drop().
##
## A LOOK at what stands on a cell (a tap or a hold with nothing in hand):
## emitter(), observer(), barrier().
##
## WRITTEN AND SPOKEN: a written line has no row, no column, no facing of a
## piece that is not there yet and not the word "armed". spoken() is the same
## line for a screen reader: plain names, every key, and for a type in hand
## and a current piece the older, fuller sentences.

const GameTypes := preload("res://src/systems/game_types.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

const WHOLE: int = 0
const SHORT: int = 1
const TINY: int = 2

## THE OUTLOOK (header); SEND: the pulse is a move like any other.
const SEND: StringName = &""
const FEW: StringName = &"few"
const AT_MOST: StringName = &"at_most"
const MANY: StringName = &"many"
const HOT: StringName = &"hot"
const COLD: StringName = &"cold"
const COMBO: StringName = &"combo"
const LOST: StringName = &"lost"
const OUTLOOKS: Array[StringName] = [FEW, AT_MOST, MANY, HOT, COLD, COMBO, LOST]
## The outlooks that are a warning: their sentence outlives the act where a
## line has room for one of them only.
const WARNINGS: Array[StringName] = [MANY, HOT, COLD, LOST]

## What happened, for after().
const PLACED: StringName = &"placed"
const TURNED: StringName = &"turned"
const MOVED: StringName = &"moved"
const REMOVED: StringName = &"removed"

## ONE WORD: a no-break space joins an operator's name and its sign, and a
## left-to-right isolate keeps "Kin [+]" in that order inside a Hebrew line.
const NBSP: String = "\u00a0"
const LTR_ISOLATE: String = "\u2066"
const POP_ISOLATE: String = "\u2069"


## The board as a line needs it.
class Facts extends RefCounted:
	## Operators on the board.
	var placed: int = 0
	## The current piece's type (THE TAP CYCLE), -1 for none.
	var current: int = -1
	var current_dir: Vector2i = Vector2i.RIGHT
	## The type a tap on an empty cell places now; -1 when nothing is in hand
	## or none of it is left.
	var in_hand: int = -1
	## The player chose `in_hand` from the tray; false when the level has one
	## type, which is in hand by itself.
	var picked: bool = false
	## The type THE TAP CYCLE just took back: the next tap on that cell places
	## it again; -1 for none.
	var again: int = -1
	## A later wave whose board stands as the last one left it.
	var untouched: bool = false
	## The types with some left to place.
	var left: Array[int] = []
	var observers: int = 1
	## The streams that leave on a board of one wave (levels 1-10), where a
	## line says what the tap does with that word; 0 on a board of several
	## waves ("this wave").
	var streams: int = 0
	## THE OUTLOOK: which one, the Observer's number after the pulse and its
	## need (FEW, AT_MOST, MANY), chaos after it (HOT, COLD), and whether a
	## rewind is the way back (LOST; else a restart).
	var outlook: StringName = SEND
	var got: int = 0
	var need: int = 0
	var percent: int = 0
	var rewind: bool = false
	## Pulse is on screen with its word, so a line can send the player there.
	var pulse: bool = false
	## Key names, "" where the line names none (a touch phone, no key bound).
	## The turn and the remove key also while they would not act on the
	## current piece (GameBoard, THE KEYS' PIECE): a line names no key that
	## would be refused.
	var rotate_key: String = ""
	var remove_key: String = ""
	var select_keys: String = ""
	## A line for a screen reader: an operator's name without its sign.
	var spoken: bool = false


# ----------------------------------------------------------------------------
# The line for the board as it is
# ----------------------------------------------------------------------------

## The next useful act, [whole, short, tiny].
static func plan(facts: Facts) -> PackedStringArray:
	if facts.outlook == LOST:
		var way: PackedStringArray = outlook(facts)
		return PackedStringArray([way[WHOLE], lost_short(facts.rewind), way[SHORT]])
	if facts.current >= 0 and facts.current_dir != GameTypes.DIR_UP:
		var name: String = Names.operator(facts.current)
		if facts.outlook != SEND:
			return _with_outlook(facts, _turn_it(facts, name), _turn_tiny(facts))
		return PackedStringArray([_turn_it(facts, name) + " " + _all_set(facts), _turn_short(facts), _send_tiny(facts)])
	if facts.placed <= 0:
		if facts.in_hand >= 0:
			return PackedStringArray([_place_it(facts), I18n.t("Tap an empty cell."), I18n.t("Tap an empty cell.")])
		if not facts.left.is_empty():
			return pick_first(facts)
		return _send(facts)
	if facts.in_hand >= 0 and facts.picked:
		if facts.outlook != SEND:
			return _with_outlook(facts, _place_it(facts), I18n.t("Tap an empty cell."))
		return PackedStringArray([_place_it(facts) + " " + _all_set(facts), _place_short(facts), I18n.t("Tap an empty cell.")])
	if facts.outlook != SEND or facts.untouched:
		var short: String = I18n.t("Move or turn a piece.") if facts.left.is_empty() else I18n.t("Add or move a piece.")
		var act: String = _add_or_move(facts) if facts.left.size() == 1 else short
		if facts.outlook == SEND:
			return PackedStringArray([act + " " + _all_set(facts), short, short])
		return _with_outlook(facts, act, short)
	if not facts.left.is_empty():
		var send: PackedStringArray = _send(facts)
		return PackedStringArray([_add_or_send(facts), send[WHOLE], send[SHORT]])
	return _send(facts)


## Nothing is in hand and an empty cell waits: take an operator first.
static func pick_first(facts: Facts) -> PackedStringArray:
	var one: bool = facts.left.size() == 1
	var name: String = _name(facts, facts.left[0]) if one else ""
	var first: String = I18n.t("Tap %s first.") % name if one else I18n.t("Tap a piece first.")
	var whole: String = ""
	if not facts.select_keys.is_empty():
		whole = I18n.t("Tap %s (key %s), then an empty cell.") % [name, facts.select_keys] if one \
			else I18n.t("Tap a piece (keys %s), then an empty cell.") % facts.select_keys
	else:
		var names: PackedStringArray = PackedStringArray()
		for type: int in facts.left:
			names.append(_name(facts, type))
		whole = I18n.t("Tap %s, then an empty cell.") % I18n.join_list(names, "or")
	return PackedStringArray([whole, first, first])


## The line for a screen reader: plan() with every key and plain names, and
## the fuller sentences for a type in hand (its facing) and for a current
## piece (the clear, the drag, the keys).
static func spoken(facts: Facts) -> String:
	if facts.current >= 0:
		return _cycle_spoken(facts) + " " + _closing(facts)
	if facts.placed <= 0 and facts.in_hand >= 0 and facts.outlook != LOST:
		return I18n.t("%s armed, facing %s. Tap an empty cell to place it.") % [
			Names.operator(facts.in_hand), GameTypes.dir_word(GameTypes.DIR_RIGHT)]
	return plan(facts)[WHOLE]


# ----------------------------------------------------------------------------
# After an action
# ----------------------------------------------------------------------------

## What the player just did to an operator of `type` (PLACED, TURNED to
## `dir`, MOVED, REMOVED), then the next act; `facts` is the board after it.
static func after(facts: Facts, what: StringName, type: int, dir: Vector2i) -> PackedStringArray:
	var name: String = Names.operator(type)
	if what == REMOVED and facts.again >= 0:
		var back: String = I18n.t("%s taken back.") % name + " " + I18n.t("Tap again to place it.")
		if facts.outlook != SEND and (facts.placed > 0 or facts.outlook == LOST):
			return _with_outlook(facts, back, I18n.t("Tap again to place it."))
		if facts.placed <= 0:
			return PackedStringArray([back, I18n.t("Tap again to place it."), I18n.t("Tap again to place it.")])
		return PackedStringArray([back + " " + _all_set(facts), _again_short(facts), _send_tiny(facts)])
	if what == REMOVED:
		return _and_now(facts, I18n.t("%s taken back.") % name)
	# Dragged away and back, or turned all the way round: the board is again
	# the one the last wave left, and that wave's pulse is no way on.
	var undone: bool = facts.untouched and facts.outlook == SEND
	if what == MOVED:
		if undone:
			return _and_now(facts, I18n.t("%s moved.") % name)
		if facts.outlook != SEND:
			var gives: PackedStringArray = outlook(facts)
			return PackedStringArray([I18n.t("%s moved.") % name + " " + gives[WHOLE], lost_short(facts.rewind) if facts.outlook == LOST else gives[WHOLE], gives[SHORT]])
		return PackedStringArray([I18n.t("%s moved.") % name + " " + _all_set(facts), _all_set(facts), _send_tiny(facts)])
	var text: String = ""
	if what == TURNED:
		text = I18n.t("The %s faces %s.") % [name, GameTypes.dir_word(dir)]
		if dir == GameTypes.DIR_UP:
			text = I18n.t("The %s faces %s. One more tap takes it back.") % [name, GameTypes.dir_word(dir)]
		if undone:
			return _and_now(facts, text)
	elif facts.rotate_key.is_empty():
		text = I18n.t("%s placed. Tap it to turn.") % name
	else:
		text = I18n.t("%s placed. Tap it or press %s to turn.") % [name, facts.rotate_key]
	if facts.outlook != SEND:
		return _with_outlook(facts, text, _turn_tiny(facts))
	return PackedStringArray([text + " " + _all_set(facts), _turn_short(facts), _send_tiny(facts)])


## `done`, what just happened, then the next act for the board as if no piece
## were the current one: "Tap it" right after a removal would mean the piece
## that is gone.
static func _and_now(facts: Facts, done: String) -> PackedStringArray:
	var current: int = facts.current
	facts.current = -1
	var now: PackedStringArray = plan(facts)
	facts.current = current
	return PackedStringArray([done + " " + now[WHOLE], now[SHORT], now[TINY]])


# ----------------------------------------------------------------------------
# The outlook
# ----------------------------------------------------------------------------

## THE OUTLOOK in words, [whole, short]; both "" for SEND.
static func outlook(facts: Facts) -> PackedStringArray:
	var many: bool = facts.observers > 1
	var number: Array = [facts.got, facts.need]
	match facts.outlook:
		FEW:
			return PackedStringArray([
				(I18n.t("One %s gets %d of %d so far.") if many else I18n.t("The %s gets %d of %d so far.")) % ([Names.OBSERVER] + number),
				I18n.t("%d of %d so far.") % number])
		AT_MOST:
			return PackedStringArray([
				(I18n.t("Like this, one %s ends with %d of %d at best.") if many else I18n.t("Like this, the %s ends with %d of %d at best.")) % ([Names.OBSERVER] + number),
				I18n.t("Ends with %d of %d at best.") % number])
		MANY:
			return PackedStringArray([
				(I18n.t("One %s gets %d of %d: too many.") if many else I18n.t("The %s gets %d of %d: too many.")) % ([Names.OBSERVER] + number),
				I18n.t("%d of %d: too many.") % number])
		HOT:
			return PackedStringArray([I18n.t("Chaos ends at %d%%: too much.") % facts.percent, I18n.t("Too much chaos.")])
		COLD:
			return PackedStringArray([I18n.t("Chaos ends at %d%%: too little.") % facts.percent, I18n.t("Too little chaos.")])
		COMBO:
			return PackedStringArray([no_combo(), no_combo()])
		LOST:
			if facts.rewind:
				return PackedStringArray([I18n.t("This try can't be won any more. Rewind a wave."), I18n.t("Rewind a wave.")])
			return PackedStringArray([I18n.t("This try can't be won any more. Tap Restart."), I18n.t("Tap Restart.")])
	return PackedStringArray(["", ""])


## LOST where the whole sentence does not fit: the way back and still why
## (fourth phone round, big-14). HintPlanner.words() writes it too.
static func lost_short(rewind: bool) -> String:
	return I18n.t("Can't be won now. Rewind a wave.") if rewind else I18n.t("Can't be won now. Tap Restart.")


## `act` (what the player can do, or what just happened) and THE OUTLOOK. Where
## one of them has to go, a warning stays (WARNINGS), else `act_short`.
static func _with_outlook(facts: Facts, act: String, act_short: String) -> PackedStringArray:
	var gives: PackedStringArray = outlook(facts)
	if facts.outlook == LOST:
		return PackedStringArray([act + " " + gives[WHOLE], lost_short(facts.rewind), gives[SHORT]])
	if WARNINGS.has(facts.outlook):
		return PackedStringArray([act + " " + gives[WHOLE], gives[WHOLE], gives[SHORT]])
	return PackedStringArray([act + " " + gives[WHOLE], act_short, act_short])


## The second half of a line in its whole form: how to send, or THE OUTLOOK.
static func _closing(facts: Facts) -> String:
	return _all_set(facts) if facts.outlook == SEND else outlook(facts)[WHOLE]


## A hold on a piece while its ring fills.
static func keep_holding() -> PackedStringArray:
	var short: String = I18n.t("Hold to take it back.")
	return PackedStringArray([I18n.t("Keep holding to take it back."), short, short])


## A piece is under the finger, or was let go off the board.
static func drop() -> PackedStringArray:
	var line: String = I18n.t("Drop it on an empty cell.")
	return PackedStringArray([line, line, line])


# ----------------------------------------------------------------------------
# Refusals
# ----------------------------------------------------------------------------

## None of `type` is left: all of them stand on the board, so one of them can
## come back.
static func no_stock(type: int) -> PackedStringArray:
	var name: String = Names.operator(type)
	return PackedStringArray([
		I18n.t("No %s left. Tap a placed %s until it is gone.") % [name, name],
		I18n.t("Tap a placed %s until it is gone.") % name,
		I18n.t("No %s left.") % name])


## `name` (a piece's or an operator's, from Names) stands on the cell.
static func taken(name: String) -> PackedStringArray:
	var an: bool = "AEIOU".contains(name.substr(0, 1))
	var pick: String = I18n.t("Pick an empty cell.")
	return PackedStringArray([
		(I18n.t("An %s stands here. Pick an empty cell.") if an else I18n.t("A %s stands here. Pick an empty cell.")) % name,
		pick, pick])


## After a miss or a rewind: "Change the board, then press Pulse."
static func change(facts: Facts) -> String:
	if facts.pulse:
		return I18n.t("Change the board, then press Pulse.")
	return (I18n.t("Change the board, then tap an %s.") if facts.observers > 1 else I18n.t("Change the board, then tap the %s.")) % Names.OBSERVER


## A rewind took the board back to the planning of `wave` (from 1). The short
## form keeps what to do; which wave it is stands on the wave readout too.
## Where the try is lost at that wave too, it says so: no change helps there.
## `ready`: the ready line's forms where the board is right as it is (follow
## me's wave), so nothing is to be changed.
static func rewound(facts: Facts, wave: int, waves: int, ready: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var back: String = I18n.t("Back at wave %d of %d.") % [wave, waves]
	if not ready.is_empty():
		return PackedStringArray([back + " " + ready[WHOLE], ready[SHORT], ready[TINY]])
	if facts.outlook == LOST:
		var way: PackedStringArray = outlook(facts)
		return PackedStringArray([back + " " + way[WHOLE], lost_short(facts.rewind), way[SHORT]])
	return PackedStringArray([back + " " + change(facts), change(facts), back])


## The cell cannot take it, whatever the reason.
static func pick_empty() -> PackedStringArray:
	var pick: String = I18n.t("Pick an empty cell.")
	return PackedStringArray([pick, pick, pick])


## The level has none of `type` at all.
static func not_here(type: int) -> PackedStringArray:
	var line: String = I18n.t("This level has no %s.") % Names.operator(type)
	return PackedStringArray([line, line, line])


## The turn or remove key with no piece under the cursor.
static func no_piece(key: String) -> PackedStringArray:
	var short: String = I18n.t("Move to a piece first.")
	return PackedStringArray([short if key.is_empty() else I18n.t("Move to a piece first, then press %s.") % key, short, short])


# ----------------------------------------------------------------------------
# A look at a cell
# ----------------------------------------------------------------------------

## An Emitter: what it sends in the wave being planned. It has no tag to
## name it by: none is drawn (GridCell, SMALL CELLS), and the player has just
## touched it. `one_wave`: the level has this wave alone and names none (waves
## are taught on level 11, spec 15.41).
static func emitter(type_name: String, count: int, one_wave: bool = false) -> PackedStringArray:
	var who: String = _who("", Names.EMITTER)
	if count <= 0:
		var nothing: String = I18n.t("%s sends nothing.") % who
		return PackedStringArray([nothing if one_wave else I18n.t("%s sends nothing this wave.") % who, nothing, nothing])
	if one_wave:
		var short: String = I18n.t("%s sends %d.") % [who, count]
		return PackedStringArray([I18n.tn("%s sends %d %s particle.", "%s sends %d %s particles.", count) % [who, count, type_name], short, short])
	return PackedStringArray([
		I18n.tn("%s sends %d %s particle this wave.", "%s sends %d %s particles this wave.", count) % [who, count, type_name],
		I18n.t("%s sends %d this wave.") % [who, count],
		I18n.t("%s sends %d.") % [who, count]])


## An Observer: the types it takes (`takes`, in words) and its count. `tag`:
## what the line calls it, its drawn tag or AttemptAnalysis.this_observer();
## "" for the only one.
static func observer(tag: String, takes: String, delivered: int, need: int) -> PackedStringArray:
	var who: String = _who(tag, Names.OBSERVER)
	var short: String = I18n.t("%s: %d of %d.") % [who, delivered, need]
	return PackedStringArray([I18n.t("%s takes %s: %d of %d.") % [who, takes, delivered, need], short, short])


static func barrier() -> PackedStringArray:
	var line: String = I18n.t("A %s stops particles.") % Names.BARRIER
	return PackedStringArray([line, line, line])


static func _who(tag: String, piece: String) -> String:
	return tag if not tag.is_empty() else I18n.t_noted("The %s (starts a sentence)") % piece


# ----------------------------------------------------------------------------
# The miss
# ----------------------------------------------------------------------------

## The miss line where the whole one is cut: "2 short. Try again."; `tag` is
## what it calls the Observer on a level with more than one ("O2: ...", or
## AttemptAnalysis.one_observer() where the board draws no tag), else "".
static func miss_short(delivered: int, need: int, tag: String) -> String:
	var off: int = absi(need - delivered)
	var text: String = ""
	if delivered < need:
		text = I18n.fill_over(I18n.tn("One short. Try again.", "%d short. Try again.", off), [], off)
	else:
		text = I18n.fill_over(I18n.tn("One too many. Try again.", "%d too many. Try again.", off), [], off)
	if tag.is_empty():
		return text
	return I18n.t_noted("%s: %s (a drawn tag, then how it missed)") % [tag, text]


# ----------------------------------------------------------------------------
# A lost try
# ----------------------------------------------------------------------------

## A required combo is missing, where the line has no room for its name (the
## combo line in the header shows which).
static func no_combo() -> String:
	return I18n.t("A combo is missing.")


## The try ended at an end of the gauge. The end plate names it ("CHAOS
## REACHED OVERLORD"); this says what it means. `too_much`: the chaos end.
static func gauge_end(too_much: bool, percent: int) -> PackedStringArray:
	if too_much:
		return PackedStringArray([
			I18n.t("Too much chaos: %d percent. Keep it in the middle of the bar.") % percent,
			I18n.t("Too much chaos. Keep it in the middle."), I18n.t("Too much chaos.")])
	return PackedStringArray([
		I18n.t("Too little chaos: %d percent. Keep it in the middle of the bar.") % percent,
		I18n.t("Too little chaos. Keep it in the middle."), I18n.t("Too little chaos.")])


# ----------------------------------------------------------------------------
# Parts
# ----------------------------------------------------------------------------

## A few words that a line's end must not part (on the web the label needs
## JoinedWords for it, src/ui/joined_words.gd).
static func in_one_piece(text: String) -> String:
	return text.replace(" ", NBSP)


## An operator as the tray tile shows it, "Kin [+]", in one piece (ONE WORD).
static func signed_written(op_type: int) -> String:
	return LTR_ISOLATE + in_one_piece(Names.signed(op_type)) + POP_ISOLATE


static func _name(facts: Facts, type: int) -> String:
	return Names.operator(type) if facts.spoken else signed_written(type)


## "a Kin [+]" / "an Echo [*]", in one piece like signed_written().
static func _name_with_article(facts: Facts, type: int) -> String:
	return Names.with_article(type).replace(Names.operator(type), _name(facts, type))


static func _place_it(facts: Facts) -> String:
	return I18n.t("Tap an empty cell to place %s.") % _name(facts, facts.in_hand)


static func _place_short(facts: Facts) -> String:
	if facts.pulse:
		return I18n.t("Tap an empty cell, or press Pulse.")
	return (I18n.t("Tap an empty cell, or an %s.") if facts.observers > 1 else I18n.t("Tap an empty cell, or the %s.")) % Names.OBSERVER


static func _turn_it(facts: Facts, name: String) -> String:
	if facts.rotate_key.is_empty():
		return I18n.t("Tap the %s to turn it.") % name
	return I18n.t("Tap the %s or press %s to turn it.") % [name, facts.rotate_key]


static func _turn_short(facts: Facts) -> String:
	var many: bool = facts.observers > 1
	if facts.current_dir == GameTypes.DIR_UP:
		if facts.pulse:
			return I18n.t("Tap it to take it back, or press Pulse.")
		return (I18n.t("Tap it to take it back, or tap an %s.") if many else I18n.t("Tap it to take it back, or tap the %s.")) % Names.OBSERVER
	if facts.pulse:
		return I18n.t("Tap it to turn, or press Pulse.")
	return (I18n.t("Tap it to turn, or tap an %s.") if many else I18n.t("Tap it to turn, or tap the %s.")) % Names.OBSERVER


## The tap on the current piece alone, where its line does not say how to send.
static func _turn_tiny(facts: Facts) -> String:
	return I18n.t("Tap it to take it back.") if facts.current_dir == GameTypes.DIR_UP else I18n.t("Tap it to turn.")


static func _again_short(facts: Facts) -> String:
	if facts.pulse:
		return I18n.t("Tap again to place it, or press Pulse.")
	return (I18n.t("Tap again to place it, or tap an %s.") if facts.observers > 1 else I18n.t("Tap again to place it, or tap the %s.")) % Names.OBSERVER


## The current piece for a screen reader: the cycle, the drag and the keys.
static func _cycle_spoken(facts: Facts) -> String:
	if facts.rotate_key.is_empty() and facts.remove_key.is_empty():
		return I18n.t("Tap to turn. After up, a tap takes it away. Drag to move.")
	if facts.remove_key.is_empty():
		return I18n.t("Tap or press %s to turn. After up, a tap takes it away. Drag to move.") % facts.rotate_key
	if facts.rotate_key.is_empty():
		return I18n.t("Tap to turn. After up, a tap takes it away. Drag to move, %s to remove.") % facts.remove_key
	return I18n.t("Tap or press %s to turn. After up, a tap takes it away. Drag to move, %s to remove.") % [facts.rotate_key, facts.remove_key]


## Pieces stand, some of one type are left, and sending is no way to win.
static func _add_or_move(facts: Facts) -> String:
	return I18n.t("Add %s, or move a piece.") % _name_with_article(facts, facts.left[0])


## Pieces stand and some are left: both things the player can do now.
static func _add_or_send(facts: Facts) -> String:
	var many: bool = facts.observers > 1
	var type: int = facts.in_hand if facts.in_hand >= 0 else facts.left[0]
	if facts.left.size() == 1:
		var name: String = _name_with_article(facts, type)
		if facts.pulse:
			return I18n.t("Add %s, or press Pulse to send this wave.") % name
		if facts.streams > 0:
			return (I18n.tn("Add %s, or tap an %s to send the stream.", "Add %s, or tap an %s to send the streams.", facts.streams) if many \
				else I18n.tn("Add %s, or tap the %s to send the stream.", "Add %s, or tap the %s to send the streams.", facts.streams)) % [name, Names.OBSERVER]
		return (I18n.t("Add %s, or tap an %s to send this wave.") if many else I18n.t("Add %s, or tap the %s to send this wave.")) % [name, Names.OBSERVER]
	if facts.select_keys.is_empty():
		if facts.pulse:
			return I18n.t("Add a piece, or press Pulse to send this wave.")
		return (I18n.t("Add a piece, or tap an %s to send this wave.") if many else I18n.t("Add a piece, or tap the %s to send this wave.")) % Names.OBSERVER
	if facts.pulse:
		return I18n.t("Add a piece (keys %s), or press Pulse to send this wave.") % facts.select_keys
	return (I18n.t("Add a piece (keys %s), or tap an %s to send this wave.") if many \
		else I18n.t("Add a piece (keys %s), or tap the %s to send this wave.")) % [facts.select_keys, Names.OBSERVER]


## HOW TO SEND as a line of its own, [whole, short, tiny].
static func _send(facts: Facts) -> PackedStringArray:
	var whole: String = I18n.t("Press Pulse to send this wave.")
	if not facts.pulse and facts.streams > 0:
		whole = (I18n.tn("Tap an %s to send the stream.", "Tap an %s to send the streams.", facts.streams) if facts.observers > 1 \
			else I18n.tn("Tap the %s to send the stream.", "Tap the %s to send the streams.", facts.streams)) % Names.OBSERVER
	elif not facts.pulse:
		whole = (I18n.t("Tap an %s to send this wave.") if facts.observers > 1 else I18n.t("Tap the %s to send this wave.")) % Names.OBSERVER
	return PackedStringArray([whole, _send_tiny(facts), _send_tiny(facts)])


## THE READY LINE where the Observer is what sends (levels 1-13, and a phone
## whose Pulse shows no word at a wave of follow me): what to tap and what
## that does. `streams` as in Facts.
static func send_now(observers: int, streams: int) -> String:
	var many: bool = observers > 1
	if streams > 0:
		return (I18n.tn("Now tap an %s to send the stream.", "Now tap an %s to send the streams.", streams) if many \
			else I18n.tn("Now tap the %s to send the stream.", "Now tap the %s to send the streams.", streams)) % Names.OBSERVER
	return (I18n.t("Now tap an %s to send this wave.") if many else I18n.t("Now tap the %s to send this wave.")) % Names.OBSERVER


## HOW TO SEND as the closing sentence of a line. Written, its question is one
## piece: a line that wraps never ends on "All".
static func _all_set(facts: Facts) -> String:
	var text: String = I18n.t("All set? Press Pulse.")
	if not facts.pulse:
		text = (I18n.t("All set? Tap an %s.") if facts.observers > 1 else I18n.t("All set? Tap the %s.")) % Names.OBSERVER
	if facts.spoken:
		return text
	var question: int = text.find("?") + 1
	return in_one_piece(text.left(question)) + text.substr(question)


static func _send_tiny(facts: Facts) -> String:
	if facts.pulse:
		return I18n.t("Press Pulse.")
	return (I18n.t("Tap an %s.") if facts.observers > 1 else I18n.t("Tap the %s.")) % Names.OBSERVER
