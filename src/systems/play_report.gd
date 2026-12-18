extends RefCounted
## Play report (spec 15.21): turns one finished attempt into the plain data
## the test server takes at POST /api/events/attempt, and wraps attempts
## into the batch envelope. count() makes the anonymous body of
## POST /api/events/count. Pure: no scene tree, no autoloads, no clock, no
## randomness except new_uuid().
##
##     const PlayReport := preload("res://src/systems/play_report.gd")
##     var item: Dictionary = PlayReport.attempt(summary, &"detailed", PlayReport.new_uuid(), PlayReport.iso_now(), terms)
##     var body: Dictionary = PlayReport.envelope(tester_id, PlayReport.build_id(), &"detailed", [item])
##
## INPUT: `summary` is what the board emits with GameEvents.level_finished:
## GameSession.get_summary() plus the board's extras (game_board.gd,
## _begin_ending()):
##   timing          WaveClock.summary() (plan_total, replay_total, total)
##   rewinds_used    int, rewinds of this attempt (spec 15.19)
##   first_win       bool, true when this attempt is the level's first win
##                   (count(), and attempt() at Detailed under terms 2)
##   attempt_no      int, SaveManager's count of finished attempts at the level
##                   including this one
##   attempt_record  GameSession.get_attempt_record(): its "turns" are the
##                   per-wave digests (arrangement [type, x, y, dx, dy],
##                   collected, lost, chaos_after, losses grouped by reason,
##                   cell and particle type)
##   actions         ActionLog.events() (spec 15.28): the visit's timed events
##   actions_overflow ActionLog.overflow(): events the log did not keep, per kind
##   context         {lang, form, compact, font_scale, touch_only,
##                   reduced_motion, timer, tutorial}: the interface at the end
##   timing.waves    WaveClock's per-wave records {wave, plan, replay, auto}
## A missing extra gives 0 / an empty list, never an error.
##
## OUTPUT (attempt): {client_id, level (1-64), attempt_no (>= 1), outcome
## ("win" / "overload" / "stasis" / "incomplete"), stars (0-3), score,
## turns_played, turns_total, chaos (number, null without chaos), hints_used,
## rewinds_used, lost_total, time_total, time_plan, time_replay (seconds,
## 2 decimals), finished_at (ISO 8601 UTC)} and, only when `detail` is
## DETAIL_DETAILED, turns: one entry per resolved wave, at most MAX_TURNS:
##   {wave (1-based), layout: [{type ("adder" ... "divider", the internal ids
##    of GameTypes.op_type_key()), cell: [x, y], dir (index into
##    GameTypes.DIRECTIONS: 0 up, 1 right, 2 down, 3 left)}] (at most
##    MAX_LAYOUT), collected, lost, chaos_after (null without chaos),
##    losses: [{reason, cell: [x, y] or null, count}] (merged over particle
##    types, most first, at most MAX_LOSSES)}
## and, only when `detail` is DETAIL_DETAILED AND `terms` (the version of the
## Detailed text the player agreed to) is TERMS_VERSION or more, the path of
## the attempt (spec 15.28, 4.2), the keys of ACTION_KEYS:
##   events     the summary's "actions" through fit_events(): every event
##              cleaned by ActionLog.clean_event() (a refused one is left out
##              and counted), then cut to EVENTS_MAX_BYTES as JSON; left out
##              when there are none
##   dropped    {kind: count} of the events left out (the log's own overflow,
##              refused ones, the byte budget); left out when nothing was
##   context    context(): exactly its eight keys, or left out when the
##              summary's is incomplete or has a wrong value
##   waves      waves(): [{wave, plan, replay, auto}], at most MAX_TURNS
##   first_win  bool, true only on a win that is the level's first
## Under terms 1 (or none) a Detailed attempt has exactly the keys it had
## before 15.28. fit_events() works in one pass: each event is serialised
## once, and the oldest events not of ActionLog.KEEP_KINDS go first; when only
## those are left and it is still over, the oldest of them go too, so the
## events always fit and the server never refuses an attempt for its size.
## Nothing in it names the player: the tester id is a random number the
## envelope carries, and no text the player typed is ever in it.
## attempt() returns {} when the summary has no valid level number.
##
## OUTPUT (count): for players who share only level counts (DETAIL_COUNTS),
## count() gives {level (1-64), outcome, stars (0-3), first_win (bool), build
## (at most MAX_BUILD chars)} for POST /api/events/count, and nothing else:
## no id, no time, no turns. `summary["first_win"]` is set by the board
## (true when this attempt is the level's first win, read before the save
## changes); a missing one counts as false, and so does any outcome but win
## (the server refuses first_win on a loss). count() returns {} for a level
## outside 1-64 or an outcome that is not one of OUTCOMES.
##
## OUTPUT (envelope): {tester_id, build (at most MAX_BUILD chars), platform:
## "web", detail ("anonymous" / "detailed"), attempts (at most BATCH_MAX)}.
## A batch that is not detailed passes each attempt through strip_detail(): no
## turns and none of ACTION_KEYS.

const GameTypes := preload("res://src/systems/game_types.gd")
const ActionLog := preload("res://src/systems/action_log.gd")

const DETAIL_OFF: StringName = &"off"
const DETAIL_COUNTS: StringName = &"counts"
const DETAIL_ANONYMOUS: StringName = &"anonymous"
const DETAIL_DETAILED: StringName = &"detailed"
## The player's choices, in the order the settings show them.
const DETAIL_LEVELS: Array[StringName] = [DETAIL_OFF, DETAIL_COUNTS, DETAIL_ANONYMOUS, DETAIL_DETAILED]

const PLATFORM_WEB: String = "web"
## The server has always refused more turns (and waves) per attempt.
const MAX_TURNS: int = 20
const MAX_LOSSES: int = 30
const MAX_LAYOUT: int = 64
const MAX_BUILD: int = 40
const BATCH_MAX: int = 20
const BUILD_FALLBACK: String = "dev"
## The version of the Detailed text that names the path of an attempt (spec
## 15.28, 4.4); text 1 is the one before it.
const TERMS_VERSION: int = 2
## The most bytes the events of one attempt take as JSON (the server's limit).
const EVENTS_MAX_BYTES: int = 40_000
## An attempt with events whose own batch is larger than this goes alone, so
## each batch stays under the keepalive limit (PlayTelemetry).
const SOLO_BODY_BYTES: int = 30_000
## The keys an attempt has only at Detailed under TERMS_VERSION.
const ACTION_KEYS: Array[String] = ["events", "dropped", "context", "waves", "first_win"]
## The words of a context, the server's (schemas.js).
const CONTEXT_TIMERS: Array[String] = ["standard", "long", "very_long", "off"]
const CONTEXT_TUTORIALS: Array[String] = ["opened", "none"]
const FONT_SCALE_LOW: float = 0.5
const FONT_SCALE_HIGH: float = 3.0
## The largest number of seconds the server takes.
const MAX_SECONDS: float = 1e7
const OUTCOMES: Array[StringName] = [
	GameTypes.OUTCOME_WIN, GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS, GameTypes.OUTCOME_INCOMPLETE,
]


## True for "off", "counts", "anonymous" and "detailed".
static func is_detail(value: Variant) -> bool:
	return (value is String or value is StringName) and StringName(value) in DETAIL_LEVELS


## True when the level sends attempts (and so queues them and may link a
## sign-up): only "anonymous" and "detailed". "counts" sends a count instead.
static func sends_attempts(level: StringName) -> bool:
	return level == DETAIL_ANONYMOUS or level == DETAIL_DETAILED


## One level count for the server (see the header), or {} for a summary
## without a valid level or a known outcome.
static func count(summary: Dictionary, build: String) -> Dictionary:
	var level: int = _int(summary, "level_number", 0)
	if level < 1 or level > GameTypes.LEVEL_COUNT:
		return {}
	var outcome: StringName = StringName(str(summary.get("outcome", "")))
	if outcome not in OUTCOMES:
		return {}
	return {
		"level": level,
		"outcome": String(outcome),
		"stars": clampi(_int(summary, "stars", 0), 0, 3),
		"first_win": outcome == &"win" and summary.get("first_win", false) == true,
		"build": build.substr(0, MAX_BUILD),
	}


## One attempt for the server (see the header). `detail` decides whether the
## per-wave turns are included; `detail` and `terms` together whether the path
## of the attempt (ACTION_KEYS) is.
static func attempt(summary: Dictionary, detail: StringName, client_id: String, finished_at: String, terms: int = 1) -> Dictionary:
	var level: int = _int(summary, "level_number", 0)
	if level < 1 or level > GameTypes.LEVEL_COUNT:
		return {}
	var outcome: StringName = StringName(str(summary.get("outcome", "")))
	if outcome not in OUTCOMES:
		outcome = GameTypes.OUTCOME_INCOMPLETE
	var entropy: bool = summary.get("entropy_enabled", false) == true
	var timing: Dictionary = summary.get("timing", {}) if summary.get("timing") is Dictionary else {}
	var item: Dictionary = {
		"client_id": client_id,
		"level": level,
		"attempt_no": maxi(1, _int(summary, "attempt_no", 1)),
		"outcome": String(outcome),
		"stars": clampi(_int(summary, "stars", 0), 0, 3),
		"score": _int(summary, "score", 0),
		"turns_played": maxi(0, _int(summary, "turns_played", 0)),
		"turns_total": maxi(0, _int(summary, "turns_total", 0)),
		"chaos": _seconds(_float(summary, "chaos", 0.0)) if entropy else null,
		"hints_used": maxi(0, _int(summary, "hints_used", 0)),
		"rewinds_used": maxi(0, _int(summary, "rewinds_used", 0)),
		"lost_total": maxi(0, _int(summary, "lost_total", 0)),
		"time_total": _seconds(_float(timing, "total", 0.0)),
		"time_plan": _seconds(_float(timing, "plan_total", 0.0)),
		"time_replay": _seconds(_float(timing, "replay_total", 0.0)),
		"finished_at": finished_at,
	}
	if detail == DETAIL_DETAILED:
		var record: Dictionary = summary.get("attempt_record", {}) if summary.get("attempt_record") is Dictionary else {}
		item["turns"] = turns(record.get("turns", []), entropy)
		if terms >= TERMS_VERSION:
			_add_actions(item, summary, outcome)
	return item


# The path of the attempt (spec 15.28): the keys of ACTION_KEYS.
static func _add_actions(item: Dictionary, summary: Dictionary, outcome: StringName) -> void:
	var fitted: Dictionary = fit_events(summary.get("actions", []), summary.get("actions_overflow", {}))
	if not (fitted["events"] as Array).is_empty():
		item["events"] = fitted["events"]
	if not (fitted["dropped"] as Dictionary).is_empty():
		item["dropped"] = fitted["dropped"]
	var shown: Dictionary = context(summary.get("context"))
	if not shown.is_empty():
		item["context"] = shown
	item["waves"] = waves(summary.get("timing"))
	item["first_win"] = outcome == GameTypes.OUTCOME_WIN and summary.get("first_win", false) == true


## The events to send and what was left out (see the header):
## {"events": Array[Dictionary], "dropped": {kind: count}, "bytes": the size of
## "events" as JSON}. `overflow` is the log's own count of events it did not
## keep ({kind: count}; anything that is not a known kind with a whole count
## of at least 1 is ignored). At most ActionLog.MAX_EVENTS events are taken
## (the first ones; the rest are counted).
static func fit_events(events: Variant, overflow: Variant = {}, max_bytes: int = EVENTS_MAX_BYTES) -> Dictionary:
	var dropped: Dictionary = {}
	if overflow is Dictionary:
		var given: Dictionary = overflow
		for key: Variant in given:
			var kind: String = String(key) if (key is String or key is StringName) else ""
			var count: Variant = given[key]
			if ActionLog.SHAPES.has(kind) and _is_number(count) and is_finite(float(count)) \
					and float(count) == floorf(float(count)) and int(count) >= 1:
				_count_dropped(dropped, kind, int(count))
	var clean: Array[Dictionary] = []
	if events is Array:
		for entry: Variant in events:
			var event: Dictionary = ActionLog.clean_event(entry)
			if event.is_empty():
				var kind: Variant = (entry as Dictionary).get("k") if entry is Dictionary else null
				if (kind is String or kind is StringName) and ActionLog.SHAPES.has(String(kind)):
					_count_dropped(dropped, String(kind), 1)
				continue
			if clean.size() >= ActionLog.MAX_EVENTS:
				_count_dropped(dropped, event["k"], 1)
				continue
			clean.append(event)
	# The budget, in one pass: each event is serialised once. The array's size
	# is 2 ("[" "]") + the events + one comma between each two.
	var sizes: PackedInt32Array = PackedInt32Array()
	sizes.resize(clean.size())
	var total: int = 0
	for i: int in clean.size():
		sizes[i] = JSON.stringify(clean[i]).to_utf8_buffer().size()
		total += sizes[i]
	var count_kept: int = clean.size()
	var kept: PackedByteArray = PackedByteArray()
	kept.resize(clean.size())
	kept.fill(1)
	# First the oldest events that are not KEEP_KINDS, then the oldest of those.
	for keep_pass: bool in [false, true]:
		var i: int = 0
		while _array_bytes(total, count_kept) > max_bytes and i < clean.size():
			if kept[i] == 1 and ActionLog.KEEP_KINDS.has(String(clean[i]["k"])) == keep_pass:
				kept[i] = 0
				total -= sizes[i]
				count_kept -= 1
				_count_dropped(dropped, clean[i]["k"], 1)
			i += 1
	var out: Array[Dictionary] = []
	for i: int in clean.size():
		if kept[i] == 1:
			out.append(clean[i])
	return {"events": out, "dropped": dropped, "bytes": _array_bytes(total, count_kept)}


static func _array_bytes(event_bytes: int, count: int) -> int:
	return 2 + event_bytes + maxi(0, count - 1)


static func _count_dropped(dropped: Dictionary, kind: String, count: int) -> void:
	dropped[kind] = mini(ActionLog.MAX_COUNT, int(dropped.get(kind, 0)) + count)


## The interface at the end of the attempt: exactly the eight keys, each of
## its type and in the server's lists or range, or {} when any is missing or
## wrong (then no context is sent).
static func context(value: Variant) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var source: Dictionary = value
	var lang: String = _word(source.get("lang"), ActionLog.LANGS)
	var form: String = _word(source.get("form"), ActionLog.FORMS)
	var timer: String = _word(source.get("timer"), CONTEXT_TIMERS)
	var tutorial: String = _word(source.get("tutorial"), CONTEXT_TUTORIALS)
	if lang.is_empty() or form.is_empty() or timer.is_empty() or tutorial.is_empty():
		return {}
	for key: String in ["compact", "touch_only", "reduced_motion"]:
		if not (source.get(key) is bool):
			return {}
	var scale: Variant = source.get("font_scale")
	if not _is_number(scale) or not is_finite(float(scale)) \
			or float(scale) < FONT_SCALE_LOW or float(scale) > FONT_SCALE_HIGH:
		return {}
	return {
		"lang": lang,
		"form": form,
		"compact": source["compact"],
		"font_scale": snappedf(float(scale), 0.01),
		"touch_only": source["touch_only"],
		"reduced_motion": source["reduced_motion"],
		"timer": timer,
		"tutorial": tutorial,
	}


## The per-wave times of a summary's "timing" (WaveClock.summary()): at most
## MAX_TURNS of {wave (from 1), plan, replay (seconds, 2 decimals), auto}.
## Entries that are not Dictionaries are skipped.
static func waves(timing: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (timing is Dictionary) or not ((timing as Dictionary).get("waves") is Array):
		return out
	for entry: Variant in (timing as Dictionary)["waves"]:
		if out.size() >= MAX_TURNS:
			break
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry
		out.append({
			"wave": clampi(_int(record, "wave", out.size() + 1), 1, 1000),
			"plan": _seconds(_float(record, "plan", 0.0)),
			"replay": _seconds(_float(record, "replay", 0.0)),
			"auto": record.get("auto", false) == true,
		})
	return out


## Takes the per-wave turns and every key of ACTION_KEYS out of an attempt
## (a batch that is not detailed; a player who went down from Detailed).
static func strip_detail(item: Dictionary) -> void:
	item.erase("turns")
	for key: String in ACTION_KEYS:
		item.erase(key)


## The per-wave detail of an attempt record's "turns" (see the header).
static func turns(records: Variant, entropy: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (records is Array):
		return out
	for entry: Variant in records:
		if out.size() >= MAX_TURNS:
			break
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry
		out.append({
			"wave": maxi(0, _int(record, "turn", out.size())) + 1,
			"layout": layout(record.get("arrangement", [])),
			"collected": maxi(0, _int(record, "collected", 0)),
			"lost": maxi(0, _int(record, "lost", 0)),
			"chaos_after": _seconds(_float(record, "chaos_after", 0.0)) if entropy else null,
			"losses": losses(record.get("losses", [])),
		})
	return out


## A turn record's arrangement ([type, x, y, dx, dy] rows) as layout items.
## Rows that are not five numbers with a known type are skipped.
static func layout(arrangement: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (arrangement is Array):
		return out
	for row: Variant in arrangement:
		if out.size() >= MAX_LAYOUT:
			break
		if not (row is Array) or (row as Array).size() < 5:
			continue
		var values: Array = row
		var type_key: String = GameTypes.op_type_key(int(values[0])) if _is_number(values[0]) else ""
		if type_key.is_empty() or not (_is_number(values[1]) and _is_number(values[2]) and _is_number(values[3]) and _is_number(values[4])):
			continue
		var item: Dictionary = {"type": type_key, "cell": [int(values[1]), int(values[2])]}
		var dir: int = GameTypes.DIRECTIONS.find(Vector2i(int(values[3]), int(values[4])))
		if dir >= 0:
			item["dir"] = dir
		out.append(item)
	return out


## A turn record's losses merged by reason and cell (the record also splits
## them by particle type), the largest count first, at most MAX_LOSSES.
static func losses(list: Variant) -> Array[Dictionary]:
	var merged: Dictionary[String, Dictionary] = {}
	var order: Array[String] = []
	if list is Array:
		for entry: Variant in list:
			if not (entry is Dictionary):
				continue
			var loss: Dictionary = entry
			var reason: String = str(loss.get("reason", ""))
			if reason.is_empty():
				continue
			var cell: Variant = _cell(loss.get("cell"))
			var key: String = "%s|%s" % [reason, str(cell)]
			if not merged.has(key):
				merged[key] = {"reason": reason, "cell": cell, "count": 0}
				order.append(key)
			merged[key]["count"] = int(merged[key]["count"]) + maxi(0, _int(loss, "count", 1))
	var out: Array[Dictionary] = []
	for key: String in order:
		out.append(merged[key])
	# Most first; equal counts keep the record's order (a stable sort by index).
	var ranked: Array[Dictionary] = []
	for i: int in out.size():
		var item: Dictionary = out[i]
		item["_i"] = i
		ranked.append(item)
	ranked.sort_custom(_more_first)
	var capped: Array[Dictionary] = []
	for item: Dictionary in ranked:
		if capped.size() >= MAX_LOSSES:
			break
		item.erase("_i")
		capped.append(item)
	return capped


static func _more_first(a: Dictionary, b: Dictionary) -> bool:
	if int(a["count"]) != int(b["count"]):
		return int(a["count"]) > int(b["count"])
	return int(a["_i"]) < int(b["_i"])


## The batch for POST /api/events/attempt. At most BATCH_MAX attempts are
## taken; anonymous batches never carry turns or ACTION_KEYS.
static func envelope(tester_id: String, build: String, detail: StringName, attempts: Array) -> Dictionary:
	var items: Array = []
	for entry: Variant in attempts:
		if items.size() >= BATCH_MAX:
			break
		if not (entry is Dictionary):
			continue
		var item: Dictionary = (entry as Dictionary).duplicate(true)
		if detail != DETAIL_DETAILED:
			strip_detail(item)
		items.append(item)
	return {
		"tester_id": tester_id,
		"build": build.substr(0, MAX_BUILD),
		"platform": PLATFORM_WEB,
		"detail": String(DETAIL_DETAILED if detail == DETAIL_DETAILED else DETAIL_ANONYMOUS),
		"attempts": items,
	}


## The build name sent with every batch: the project's
## application/config/version (set in project.godot; raise it for each test
## build so the admin views can tell builds apart; a site build script may
## stamp it before the export), or BUILD_FALLBACK.
static func build_id() -> String:
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	return (version if not version.is_empty() else BUILD_FALLBACK).substr(0, MAX_BUILD)


## Now in UTC as ISO 8601 ("2026-11-19T10:04:05Z").
static func iso_now() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"


## A random UUID version 4 (Crypto's random bytes).
static func new_uuid() -> String:
	return uuid_from_bytes(Crypto.new().generate_random_bytes(16))


## UUID version 4 text from 16 bytes: the version and variant bits are set.
## Fewer bytes are padded with zeros.
static func uuid_from_bytes(raw: PackedByteArray) -> String:
	var bytes: PackedByteArray = raw.duplicate()
	bytes.resize(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex: String = bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]


## True for a UUID in its 36-character text form (any version).
static func is_uuid(text: Variant) -> bool:
	if not (text is String):
		return false
	var value: String = text
	if value.length() != 36:
		return false
	for i: int in value.length():
		var c: String = value[i]
		if i in [8, 13, 18, 23]:
			if c != "-":
				return false
		elif not "0123456789abcdefABCDEF".contains(c):
			return false
	return true


static func _cell(value: Variant) -> Variant:
	if value is Array and (value as Array).size() >= 2 and _is_number(value[0]) and _is_number(value[1]):
		return [int(value[0]), int(value[1])]
	if value is Vector2i:
		var cell: Vector2i = value
		return [cell.x, cell.y]
	return null


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _int(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key)
	return int(value) if _is_number(value) else fallback


static func _float(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key)
	if not _is_number(value) or not is_finite(float(value)):
		return fallback
	return float(value)


## Rounded to 2 decimals, never negative, at most MAX_SECONDS.
static func _seconds(value: float) -> float:
	return clampf(snappedf(value, 0.01), 0.0, MAX_SECONDS)


# `value` when it is one of `options`, "" otherwise.
static func _word(value: Variant, options: Array[String]) -> String:
	if not (value is String or value is StringName):
		return ""
	return String(value) if options.has(String(value)) else ""
