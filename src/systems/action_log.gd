extends RefCounted
## The path of an attempt (spec 15.28, section 4.1): every board action of one
## visit to a level, as a timed event, in order.
##
## Pure: no scene tree, no autoload, no clock of its own. The board feeds it
## (one add() per action, advance(delta) in its _process) and carries it in
## its resume state as to_data(); a new board continues it with restore().
## THE SIMULATION NEVER SEES IT (GameSession, CascadeResolver, the grid), and
## no rule of the game reads it: it is a record, nothing else.
##
##     const ActionLog := preload("res://src/systems/action_log.gd")
##     var actions: ActionLog = ActionLog.new()
##     actions.via = ActionLog.via_of(event)          # the last input kind seen
##     actions.advance(delta)
##     actions.add("place", wave, {"op": "adder", "cell": ActionLog.cell(pos), "dir": 1})
##     params["action_log"] = actions.to_data()
##     actions = ActionLog.restore(params.get("action_log"))
##
## LIFETIME. One log covers one visit to a level: from a fresh load to the
## level's end or the player's leaving. A rewind and a restart are events IN
## the log ("rewind" then "plan"; "restart" then "plan"); nothing is ever cut.
##
## ONE EVENT is a Dictionary of plain data, its keys in this order:
##     k    the kind (KINDS). It names the action, never the look.
##     t    seconds since the log began, in steps of TIME_STEP (0.5: enough
##          for every measure, coarser than a typing rhythm), at most MAX_SECONDS
##     w    the wave, counted from 1 (the one planned, or during a replay the
##          one that was fired); 0 = unknown (add() writes 0 for a wave
##          outside 0..MAX_WAVE)
##     via  "touch", "mouse" or "key" (keyboard and gamepad); left out when
##          the log's `via` is ""
##     ...  the kind's own keys, exactly those of SHAPES:
##
##     plan, restart   -
##     select          op
##     pick            cell
##     clear           how: tray / back / secondary
##     place           op, cell, dir (0-3, as in turns[].layout)
##     move            op, from, cell
##     rotate          cell, dir
##     remove          cell, how (optional): button / key / secondary / hold / cycle (a tap that clears a piece after "up")
##     refuse          what: place / move / rotate / remove / select; why (WHYS);
##                     on (optional, ONS); cell (optional)
##     press           on (ONS), cell, how: tap / hold
##     pulse           auto (true when the countdown fired it)
##     skip            step, steps (how far the replay had got)
##     hint            tier
##     hint_close      by: player / auto
##     rewind          to (the wave gone back to, from 1)
##     rewind_refuse   why (REWIND_WHYS)
##     tut_open        again (true when the player opened it: the Tutorial
##                     key or pill, the hint chip, the Hint panel; or it was
##                     opened before in this visit. False for the game's own
##                     openings, spec 15.30: a first visit, after two tries)
##     tut_step        step (the tutorial's own index, from 0)
##     tut_close       skipped
##     marks           on (true or false: the mistakes toggle)
##     lang            code (LANGS)
##     flip            form (FORMS)
##     leave           to: settings / menu
##
## "clear" is the player's own doing. What was armed or selected also ends,
## with no event of its own, at "restart", "leave" {to: settings}, "lang"
## and "flip" (the board drops it there by itself; game_board.gd, ACTION LOG).
##
## A cell is [x, y] (cell()); an operator is its internal id ("adder", ...).
## There is no free text anywhere: every word is one of a fixed list, every
## number is bounded. The lists are the server's, word for word
## (services/equilibrium-api/src/schemas.js). tests/unit/test_action_log.gd
## reads that file and compares every kind's keys and their order, each
## key's words, range and whether it may be left out, and the limits of t,
## w, a cell and the number of events; so a new kind, word or key goes into
## both together, or that test fails. (The server refuses an event it does
## not know, and the game then drops the whole attempt.)
##
## STRICT. add() and clean_event() refuse an unknown kind, a missing key, a
## key the kind does not have, a word outside its list and a number outside
## its range: the event is not appended (add() returns false) or not restored.
## Whole numbers may arrive as floats (JSON); they are stored as ints.
##
## LIMITS. At MAX_EVENTS (2,000) nothing more is appended; each event that
## would have been is counted per kind in overflow(). Appending is one
## Dictionary and one array push; nothing is serialised during play. The byte
## budget of what is sent (40,000) is PlayReport's, which drops KEEP_KINDS
## last.
##
## restore() always returns a log that works: unreadable data gives an empty
## one, a bad event is skipped, the clock is never negative, not finite or
## behind its own last event.

const VERSION: int = 1
## The most events one log holds.
const MAX_EVENTS: int = 2000
## The grain of an event's time, in seconds.
const TIME_STEP: float = 0.5
## Where the clock stops: one day.
const MAX_SECONDS: float = 86400.0
## The largest wave number an event may carry (the server's limit).
const MAX_WAVE: int = 20
## The largest count overflow() keeps per kind (the server's limit).
const MAX_COUNT: int = 100000

## Every event kind, in the order of the spec's table.
const KINDS: Array[String] = [
	"plan", "select", "pick", "clear", "place", "move", "rotate", "remove", "refuse", "press",
	"pulse", "skip", "hint", "hint_close", "rewind", "rewind_refuse", "restart", "tut_open",
	"tut_step", "tut_close", "marks", "lang", "flip", "leave",
]
## Dropped last for the byte budget: only when nothing else is left to drop.
const KEEP_KINDS: Array[String] = ["plan", "pulse", "rewind", "restart"]
## Kinds that are always the player's own doing (see has_player_action()).
const PLAYER_KINDS: Array[String] = [
	"select", "pick", "clear", "place", "move", "rotate", "remove", "refuse", "press", "skip",
	"hint", "rewind", "rewind_refuse", "restart", "marks", "tut_close",
]

const VIAS: Array[String] = ["touch", "mouse", "key"]
## Why an edit was refused: the rule's code, never a text.
const WHYS: Array[String] = [
	"locked", "dialog", "outside", "occupied", "blocked", "no_stock", "unavailable",
	"nothing_selected", "no_operator", "other",
]
const REWIND_WHYS: Array[String] = ["not_planning", "first_wave", "no_stamina", "other"]
## What a cell holds. "emitter", "observer" and "barrier" are the server's
## ids for the board pieces (schemas.js ONS), not display names: this is the
## one script that may spell them (tests/unit/test_display_names.gd,
## WIRE_IDS), so every other script writes ActionLog.ON_EMITTER and so on.
const ON_EMPTY: String = "empty"
const ON_EMITTER: String = "emitter"
const ON_OBSERVER: String = "observer"
const ON_BARRIER: String = "barrier"
const ON_OPERATOR: String = "operator"
const ON_OUTSIDE: String = "outside"
const ONS: Array[String] = [ON_EMPTY, ON_EMITTER, ON_OBSERVER, ON_BARRIER, ON_OPERATOR, ON_OUTSIDE]
const FORMS: Array[String] = ["portrait", "landscape"]
const WHATS: Array[String] = ["place", "move", "rotate", "remove", "select"]
const CLEAR_HOWS: Array[String] = ["tray", "back", "secondary"]
const REMOVE_HOWS: Array[String] = ["button", "key", "secondary", "hold", "cycle"]
const PRESS_HOWS: Array[String] = ["tap", "hold"]
const CLOSE_BYS: Array[String] = ["player", "auto"]
const LEAVE_TOS: Array[String] = ["settings", "menu"]
## The operators' internal ids.
const OPS: Array[String] = ["adder", "subtractor", "multiplier", "divider"]
## The game's languages, in the server's order (I18n.LANGUAGES has the same codes).
const LANGS: Array[String] = ["en", "nl", "he", "ru", "pl", "rm", "uk"]

# The checks of SHAPES. "is": "word" (one of "of"), "int" ("min".."max"),
# "bool" or "cell"; "optional": true when the key may be left out.
const _OP: Dictionary = {"is": "word", "of": OPS}
const _CELL: Dictionary = {"is": "cell"}
const _DIR: Dictionary = {"is": "int", "min": 0, "max": 3}
const _BOOL: Dictionary = {"is": "bool"}
## A cell coordinate's range (the server's).
const CELL_LIMIT: int = 1000

## Per kind, its keys beyond k, t, w and via, in the order they are written,
## and each key's check. The one table clean_event() reads.
const SHAPES: Dictionary = {
	"plan": {},
	"select": {"op": _OP},
	"pick": {"cell": _CELL},
	"clear": {"how": {"is": "word", "of": CLEAR_HOWS}},
	"place": {"op": _OP, "cell": _CELL, "dir": _DIR},
	"move": {"op": _OP, "from": _CELL, "cell": _CELL},
	"rotate": {"cell": _CELL, "dir": _DIR},
	"remove": {"cell": _CELL, "how": {"is": "word", "of": REMOVE_HOWS, "optional": true}},
	"refuse": {
		"what": {"is": "word", "of": WHATS},
		"why": {"is": "word", "of": WHYS},
		"on": {"is": "word", "of": ONS, "optional": true},
		"cell": {"is": "cell", "optional": true},
	},
	"press": {"on": {"is": "word", "of": ONS}, "cell": _CELL, "how": {"is": "word", "of": PRESS_HOWS}},
	"pulse": {"auto": _BOOL},
	"skip": {"step": {"is": "int", "min": 0, "max": 100000}, "steps": {"is": "int", "min": 0, "max": 100000}},
	"hint": {"tier": {"is": "int", "min": 0, "max": 5}},
	"hint_close": {"by": {"is": "word", "of": CLOSE_BYS}},
	"rewind": {"to": {"is": "int", "min": 1, "max": MAX_WAVE}},
	"rewind_refuse": {"why": {"is": "word", "of": REWIND_WHYS}},
	"restart": {},
	"tut_open": {"again": _BOOL},
	"tut_step": {"step": {"is": "int", "min": 0, "max": 100}},
	"tut_close": {"skipped": _BOOL},
	"marks": {"on": _BOOL},
	"lang": {"code": {"is": "word", "of": LANGS}},
	"flip": {"form": {"is": "word", "of": FORMS}},
	"leave": {"to": {"is": "word", "of": LEAVE_TOS}},
}

# The keys every event has; a caller's `extra` may not carry them.
const _OWN_KEYS: Array[String] = ["k", "t", "w", "via"]

## What the log last knew, carried in to_data(). `via` is stamped on every
## event that is added ("" = unknown: no key); `language` and `form` let a
## resumed board see that one of them changed while it was away.
var via: String = ""
var language: String = ""
var form: String = ""

var _clock: float = 0.0
var _events: Array[Dictionary] = []
var _overflow: Dictionary = {}


# ----------------------------------------------------------------------------
# The clock
# ----------------------------------------------------------------------------

## Moves the clock on. It stops at MAX_SECONDS; a delta that is no time (zero,
## negative, not finite) is ignored.
func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	_clock = minf(MAX_SECONDS, _clock + delta)


## The clock, snapped down to TIME_STEP: the `t` of an event added now.
func now() -> float:
	return floorf(_clock / TIME_STEP) * TIME_STEP


# ----------------------------------------------------------------------------
# Events
# ----------------------------------------------------------------------------

## Appends one event of `kind` on `wave` (from 1) with the kind's own keys in
## `extra`. False, and nothing appended, for an unknown kind, an event
## clean_event() refuses, or a full log (then the kind is counted in
## overflow()).
func add(kind: String, wave: int, extra: Dictionary = {}) -> bool:
	if not SHAPES.has(kind):
		return false
	for own: String in _OWN_KEYS:
		if extra.has(own):
			return false
	var event: Dictionary = {"k": kind, "t": now(), "w": wave if wave >= 0 and wave <= MAX_WAVE else 0}
	if not via.is_empty():
		event["via"] = via
	event.merge(extra)
	var clean: Dictionary = clean_event(event)
	if clean.is_empty():
		return false
	if _events.size() >= MAX_EVENTS:
		_count_overflow(kind, 1)
		return false
	_events.append(clean)
	return true


## A deep copy of the events, oldest first.
func events() -> Array[Dictionary]:
	return _events.duplicate(true)


func size() -> int:
	return _events.size()


## How many events were not appended because the log was full: {kind: count}.
func overflow() -> Dictionary:
	return _overflow.duplicate()


# ----------------------------------------------------------------------------
# Questions
# ----------------------------------------------------------------------------

## True when the tutorial was opened at any time in this log.
func tutorial_opened() -> bool:
	for event: Dictionary in _events:
		if event["k"] == "tut_open":
			return true
	return false


## True while the tutorial is open: the last "tut_open" has no "tut_close"
## after it.
func tutorial_open() -> bool:
	for i: int in range(_events.size() - 1, -1, -1):
		var kind: String = _events[i]["k"]
		if kind == "tut_close":
			return false
		if kind == "tut_open":
			return true
	return false


## The `step` of the last "tut_step" since the last "tut_open"; -1 when none.
func last_tutorial_step() -> int:
	for i: int in range(_events.size() - 1, -1, -1):
		var kind: String = _events[i]["k"]
		if kind == "tut_open":
			return -1
		if kind == "tut_step":
			return int(_events[i]["step"])
	return -1


## True when the log holds something the player did. A fixed list, because the
## game logs events by itself: a level with a tutorial opens it on a fresh
## load, the countdown fires a pulse, a pulse closes the hint. True for any
## event of PLAYER_KINDS, a "pulse" with `auto` false, a "hint_close" by
## "player", a "tut_open" with `again` true (the player opened it, spec
## 15.30), and a "tut_step" that is not the first one after its "tut_open".
## Never for "plan", "lang", "flip", "leave", an automatic pulse, a hint
## closed by the game, a "tut_open" the game opened by itself and its first
## "tut_step".
func has_player_action() -> bool:
	var steps_shown: int = 0
	for event: Dictionary in _events:
		var kind: String = event["k"]
		match kind:
			"tut_open":
				if event["again"]:
					return true
				steps_shown = 0
			"tut_step":
				steps_shown += 1
				if steps_shown > 1:
					return true
			"pulse":
				if not event["auto"]:
					return true
			"hint_close":
				if event["by"] == "player":
					return true
			_:
				if PLAYER_KINDS.has(kind):
					return true
	return false


# ----------------------------------------------------------------------------
# Plain data
# ----------------------------------------------------------------------------

## The whole log as plain data (for the board's resume state).
func to_data() -> Dictionary:
	return {
		"v": VERSION,
		"clock": _clock,
		"events": events(),
		"overflow": overflow(),
		"via": via,
		"language": language,
		"form": form,
	}


## A log from to_data(). Always a log: anything unreadable (not a Dictionary,
## another version) gives an empty one, a bad event is skipped, events past
## MAX_EVENTS are counted in overflow(), the clock is never negative, not
## finite or behind the last event.
static func restore(data: Variant) -> RefCounted:
	var restored: RefCounted = new()
	if data is Dictionary:
		restored.call(&"_read", data)
	return restored


func _read(source: Dictionary) -> void:
	if source.has("v"):
		var version: Variant = _whole(source["v"], VERSION, VERSION)
		if version == null:
			return
	var counts: Variant = source.get("overflow")
	if counts is Dictionary:
		var given: Dictionary = counts
		for key: Variant in given:
			if not (key is String or key is StringName) or not SHAPES.has(String(key)):
				continue
			var count: Variant = _whole(given[key], 1, MAX_COUNT)
			if count != null:
				_overflow[String(key)] = count
	var list: Variant = source.get("events")
	if list is Array:
		var entries: Array = list
		for entry: Variant in entries:
			var clean: Dictionary = clean_event(entry)
			if clean.is_empty():
				continue
			if _events.size() >= MAX_EVENTS:
				_count_overflow(clean["k"], 1)
				continue
			_events.append(clean)
	var clock: Variant = source.get("clock")
	if (clock is float or clock is int) and is_finite(float(clock)):
		_clock = clampf(float(clock), 0.0, MAX_SECONDS)
	if not _events.is_empty():
		_clock = maxf(_clock, float(_events[-1]["t"]))
	via = _word(source.get("via"), VIAS)
	language = _word(source.get("language"), LANGS)
	form = _word(source.get("form"), FORMS)


## The event with exactly its allowed keys and types, in the written order
## (k, t, w, via, then the kind's keys; whole numbers as int, cells as
## [int, int], words as String), or {} when anything about it is wrong: not a
## Dictionary, an unknown kind, a `t` that is no half-second step from 0 to
## MAX_SECONDS, a `w` outside 0..MAX_WAVE, a missing key, a key the kind does
## not have, a word outside its list, a number outside its range.
static func clean_event(value: Variant) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var source: Dictionary = value
	var kind: String = _text(source.get("k"))
	if not SHAPES.has(kind):
		return {}
	var time: Variant = source.get("t")
	if not (time is float or time is int):
		return {}
	var t: float = float(time)
	if not is_finite(t) or t < 0.0 or t > MAX_SECONDS or floorf(t / TIME_STEP) * TIME_STEP != t:
		return {}
	var wave: Variant = _whole(source.get("w"), 0, MAX_WAVE)
	if wave == null:
		return {}
	var clean: Dictionary = {"k": kind, "t": t, "w": wave}
	var shape: Dictionary = SHAPES[kind]
	var known: int = 3
	if source.has("via"):
		var kind_of_input: String = _word(source["via"], VIAS)
		if kind_of_input.is_empty():
			return {}
		clean["via"] = kind_of_input
		known += 1
	for key: String in shape:
		var check: Dictionary = shape[key]
		if not source.has(key):
			if check.get("optional", false):
				continue
			return {}
		var checked: Variant = _checked(source[key], check)
		if checked == null:
			return {}
		clean[key] = checked
		known += 1
	# Anything else in the event is a key it may not have.
	if source.size() != known:
		return {}
	return clean


## A grid cell as plain data: [x, y].
static func cell(pos: Vector2i) -> Array:
	return [pos.x, pos.y]


## The input kind an input event stands for: "touch" for a screen touch or
## drag; "mouse" for a mouse button that is not made from a touch; "key" for a
## pressed key or gamepad button; "" for everything that says nothing (mouse
## and stick motion, a key or button release, an emulated mouse button).
static func via_of(event: InputEvent) -> String:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return "touch"
	if event is InputEventMouseButton:
		return "" if event.device == InputEvent.DEVICE_ID_EMULATION else "mouse"
	if event is InputEventKey or event is InputEventJoypadButton:
		return "key" if event.is_pressed() else ""
	return ""


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

func _count_overflow(kind: String, count: int) -> void:
	_overflow[kind] = mini(MAX_COUNT, int(_overflow.get(kind, 0)) + count)


# `value` checked against one entry of SHAPES: the clean value, or null.
static func _checked(value: Variant, check: Dictionary) -> Variant:
	match String(check["is"]):
		"word":
			var options: Array[String] = check["of"]
			var word: String = _word(value, options)
			return null if word.is_empty() else word
		"int":
			return _whole(value, int(check["min"]), int(check["max"]))
		"bool":
			return value if value is bool else null
		"cell":
			if not (value is Array):
				return null
			var pair: Array = value
			if pair.size() != 2:
				return null
			var x: Variant = _whole(pair[0], -CELL_LIMIT, CELL_LIMIT)
			var y: Variant = _whole(pair[1], -CELL_LIMIT, CELL_LIMIT)
			if x == null or y == null:
				return null
			return [x, y]
	return null


# `value` as an int when it is a whole number from `low` to `high` (an int, or
# a float with no fraction, as JSON gives); null otherwise. A bool is no number.
static func _whole(value: Variant, low: int, high: int) -> Variant:
	if value is int:
		var whole: int = value
		return whole if whole >= low and whole <= high else null
	if value is float:
		var number: float = value
		if not is_finite(number) or number != floorf(number) or number < float(low) or number > float(high):
			return null
		return int(number)
	return null


# `value` as a String when it is a text, "" otherwise.
static func _text(value: Variant) -> String:
	if value is String or value is StringName:
		return String(value)
	return ""


# `value` when it is one of `options`, "" otherwise.
static func _word(value: Variant, options: Array[String]) -> String:
	var word: String = _text(value)
	return word if options.has(word) else ""
