extends RefCounted
## Play report (spec 15.21): turns one finished attempt into the plain data
## the test server takes at POST /api/events/attempt, and wraps attempts
## into the batch envelope. count() makes the anonymous body of
## POST /api/events/count. Pure: no scene tree, no autoloads, no clock, no
## randomness except new_uuid().
##
##     const PlayReport := preload("res://src/systems/play_report.gd")
##     var item: Dictionary = PlayReport.attempt(summary, &"detailed", PlayReport.new_uuid(), PlayReport.iso_now())
##     var body: Dictionary = PlayReport.envelope(tester_id, PlayReport.build_id(), &"detailed", [item])
##
## INPUT: `summary` is what the board emits with GameEvents.level_finished:
## GameSession.get_summary() plus the board's extras (game_board.gd,
## _begin_ending()):
##   timing          WaveClock.summary() (plan_total, replay_total, total)
##   rewinds_used    int, rewinds of this attempt (spec 15.19)
##   first_win       bool, true when this attempt is the level's first win
##                   (only count() reads it)
##   attempt_no      int, SaveManager's count of finished attempts at the level
##                   including this one
##   attempt_record  GameSession.get_attempt_record(): its "turns" are the
##                   per-wave digests (arrangement [type, x, y, dx, dy],
##                   collected, lost, chaos_after, losses grouped by reason,
##                   cell and particle type)
## A missing extra gives 0 / an empty list, never an error.
##
## OUTPUT (attempt): {client_id, level (1-25), attempt_no (>= 1), outcome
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
## Nothing in it names the player: the tester id is a random number the
## envelope carries, and no text the player typed is ever in it.
## attempt() returns {} when the summary has no valid level number.
##
## OUTPUT (count): for players who share only level counts (DETAIL_COUNTS),
## count() gives {level (1-25), outcome, stars (0-3), first_win (bool), build
## (at most MAX_BUILD chars)} for POST /api/events/count, and nothing else:
## no id, no time, no turns. `summary["first_win"]` is set by the board
## (true when this attempt is the level's first win, read before the save
## changes); a missing one counts as false, and so does any outcome but win
## (the server refuses first_win on a loss). count() returns {} for a level
## outside 1-25 or an outcome that is not one of OUTCOMES.
##
## OUTPUT (envelope): {tester_id, build (at most MAX_BUILD chars), platform:
## "web", detail ("anonymous" / "detailed"), attempts (at most BATCH_MAX)}.

const GameTypes := preload("res://src/systems/game_types.gd")

const DETAIL_OFF: StringName = &"off"
const DETAIL_COUNTS: StringName = &"counts"
const DETAIL_ANONYMOUS: StringName = &"anonymous"
const DETAIL_DETAILED: StringName = &"detailed"
## The player's choices, in the order the settings show them.
const DETAIL_LEVELS: Array[StringName] = [DETAIL_OFF, DETAIL_COUNTS, DETAIL_ANONYMOUS, DETAIL_DETAILED]

const PLATFORM_WEB: String = "web"
const MAX_TURNS: int = 40
const MAX_LOSSES: int = 30
const MAX_LAYOUT: int = 64
const MAX_BUILD: int = 40
const BATCH_MAX: int = 20
const BUILD_FALLBACK: String = "dev"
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
## per-wave turns are included.
static func attempt(summary: Dictionary, detail: StringName, client_id: String, finished_at: String) -> Dictionary:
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
	return item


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
## taken; anonymous batches never carry turns.
static func envelope(tester_id: String, build: String, detail: StringName, attempts: Array) -> Dictionary:
	var items: Array = []
	for entry: Variant in attempts:
		if items.size() >= BATCH_MAX:
			break
		if not (entry is Dictionary):
			continue
		var item: Dictionary = (entry as Dictionary).duplicate(true)
		if detail != DETAIL_DETAILED:
			item.erase("turns")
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


## Rounded to 2 decimals, never negative.
static func _seconds(value: float) -> float:
	return maxf(0.0, snappedf(value, 0.01))
