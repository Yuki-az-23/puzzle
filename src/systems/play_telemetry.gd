extends Node
## Play data sender (spec 15.21): on the web version, and only when the
## player said yes, sends each finished attempt to the test server at the
## page's own origin.
##
##     const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
##     add_child(PlayTelemetry.new())      # Main does this once; not an autoload
##
## WHAT IT DOES
##   - GameEvents.level_finished(summary): at every level but off, send_count()
##     sends one anonymous count (level, outcome, stars, first_win, build; no
##     tester id) with one fetch: never queued, never retried, never saved.
##     Then, only when PlayReport.sends_attempts() (results only or detailed),
##     PlayReport.attempt() turns the summary into one attempt
##     (with a new client_id, the time now and terms()) and it joins the queue
##     with the tester id and the detail level of that moment. Then the queue
##     is sent.
##   - terms() is the version of the Detailed text the player agreed to
##     (SettingsManager.play_data_terms; 1 without a SettingsManager). Only at
##     "detailed" with terms() >= PlayReport.TERMS_VERSION does an attempt
##     carry the path of the attempt (spec 15.28: events, dropped, context,
##     waves, first_win); under terms 1 it is exactly what it was before.
##   - GameEvents.level_left(summary) (a level left for the menu after a
##     player action, outcome incomplete): record_left() queues it as an
##     attempt, but only on the web, at "detailed" with terms() >=
##     PlayReport.TERMS_VERSION; it never sends a count.
##   - The queue holds at most QUEUE_MAX attempts (the oldest go first) and is
##     kept in `queue_path` (user://telemetry_queue.json, plain JSON, read
##     defensively), so attempts made offline go out on a later launch.
##   - EVENTS IN A FILE PER ATTEMPT (spec 15.28, 4.2). The queue file is
##     written again on every change, so it never holds an attempt's `events`
##     (up to 40,000 bytes each; 50 of them made every write cost frames).
##     When an attempt with events is queued, its events are written ONCE to
##     events_path()/<client id>.json (user://telemetry_events/ for the real
##     queue; a test's scratch queue_path gets a folder of its own next to it,
##     or sets `events_dir`), taken out of the attempt, and the entry carries
##     "events_file": <client id> and "events_bytes": the file's size.
##     send_queued() and queued() read the file and put the events back;
##     send_queued() reads only the files of attempts it sends: with
##     "events_bytes" it passes over a large log, and closes a batch that is
##     full, without opening the file (`events_reads` counts the reads), and
##     it adds the body's size up instead of serialising the growing batch; a file that is missing or unreadable (or an
##     "events_file" that is not the entry's own client id) gives an attempt
##     without events, which is still sent. A file is removed whenever its
##     entry leaves the queue (sent, refused for good, the QUEUE_MAX cap, the
##     queue emptied, "Delete my play data") or loses its detail (results
##     only); _load_queue() removes every file in the folder that no entry
##     names.
##   - THE BUILD THAT PLAYED IT: each queued entry keeps the build that
##     queued it ("build", PlayReport.build_id() then), and a batch carries
##     that build, never the build that sends it: a level number means the
##     numbering of the build that played it (spec 15.40: 48 levels before
##     0.41.0, 55 from it, 64 from 0.42.0, first world design Part A), and
##     the server reads it by the batch's build. An
##     entry with no build (queued before 0.41.0) is dropped at load.
##   - Sending: one request at a time, POST /api/events/attempt with
##     PlayReport.envelope(): up to PlayReport.BATCH_MAX attempts of one tester
##     id, one detail level and one build, and never more than BODY_MAX_BYTES. An
##     attempt with events whose own body is over PlayReport.SOLO_BODY_BYTES
##     goes alone: it is taken only into an empty batch, which it closes, and
##     a batch that already holds something passes over it. A batch that
##     holds (or would take) an attempt with events stays at or under
##     KEEPALIVE_MAX_BYTES, so it is sent with keepalive and survives a closed
##     tab; a batch without events may grow to BODY_MAX_BYTES. Answer 200:
##     those attempts leave the queue and the next batch goes. 413, or 400 for
##     a single attempt (the server will never take it): dropped. 400 for a
##     batch of several: the server checks a batch as a whole, so each of its
##     attempts goes again on its own and only the ones refused alone are
##     dropped. Anything else (offline, 5xx, 429): they stay and go again at
##     the next start of a level or the next launch. A request without an
##     answer after REQUEST_TIMEOUT_MSEC no longer blocks the next one.
##   - Every tester id that was ever sent (attempts or a link) is remembered
##     in the queue file ("sent_testers"), so a Reset progress, which gives a
##     new tester id, never leaves data that "Delete my play data" cannot
##     reach.
##   - Linking the sign-up happens only at "Share detailed play" (results
##     only carries no name): when the landing page left a sign-up token in
##     localStorage (SIGNUP_TOKEN_KEY) and this tester id is not linked yet,
##     POST /api/testers/link {tester_id, token}, once per tester id (an
##     answer of 2xx or 4xx counts as done; offline tries again later). After
##     "Delete my play data" it does not link again by itself
##     ("link_declined" in the queue file) until the player picks Detailed
##     again (a change to Detailed, or Settings' Detailed picked while it is
##     already chosen: detailed_picked_again()). Turning sharing down from Detailed while this tester id is
##     linked (or being linked) gives a new tester id, so later results are
##     not tied to the sign-up; queued attempts move to the new id.
##     Turning sharing up to Detailed while this tester id is not linked but
##     already sent attempts (or has some queued) gives a new tester id
##     BEFORE any link, so what went out under "Results only" is never tied
##     to the sign-up; the queued results-only attempts stay under the old,
##     unlinked id (_separate_from_results()).
##   - delete_my_data(): empties the queue and gives the player a new tester
##     id at once (so a level finished meanwhile goes under the new id), then
##     sends DELETE /api/testers/<id> for every remembered id, every id still
##     owed (below) and the one it had until now. An id leaves
##     the list on 2xx alone (the server answers 204 for an id it does not
##     know, so a 404 is not its answer); a failed one stays for the next try. When a
##     request for a deleted id (attempts or link) answers or times out after
##     that, the DELETE is sent again, so a batch that was on its way cannot
##     bring the tester back. It emits delete_finished(ok) once all answered
##     (a DELETE with no answer after REQUEST_TIMEOUT_MSEC counts as failed).
##   - A DELETE THAT FAILED IS OWED. The ids delete_my_data() asked the
##     server to delete are kept in the queue file ("delete_pending") until
##     the server answers 2xx for each. retry_deletes() sends DELETE
##     again for every id still owed: at each launch (_ready()) and at each
##     start of a level, whatever the sharing level and the age answer, with
##     nobody pressing anything. So a "No" to the age question given offline
##     (or while the server answers 429 or 5xx) still deletes what this
##     browser sent. Ids that sent data after the delete are not in the list
##     and are not touched.
##   - Sharing turned off or down to level counts empties the queue and
##     unlinks (a new tester id); turned down to results only,
##     queued attempts lose their per-wave detail and the path of the attempt
##     (PlayReport.strip_detail(): turns, events, dropped, context, waves,
##     first_win). A batch already on its way still arrives (is_busy() tells;
##     the settings screen says so).
##   - THE AGE ANSWER (spec 15.28, 4.4; the owner's rule: nothing that could
##     profile a player under 16 is collected at any time). age_ok() is
##     SettingsManager.play_data_age_ok == AGE_YES. While sharing is "results
##     only" or "detailed" and age_ok() is false, record(), record_left(),
##     send_queued() and try_link() do nothing and return false: no attempt
##     is queued, sent or linked under a tester number, also not at a launch
##     (_ready()). send_count() is not held (a count has no number). What was
##     queued before stays in the queue file, unsent. A "Yes"
##     (setting_changed(&"play_data_age_ok", true)) sends it and tries the
##     link; a "No" runs delete_my_data() (the queue emptied, DELETE for every
##     tester id this browser sent, a new tester id; no request when nothing
##     was ever sent), and SettingsManager then moves sharing to level counts.
##     A DELETE that fails then is owed and sent again by itself (above).
##   - time_queue_writes() measures what queuing an attempt writes (spec 15.28,
##     4.2; the debug console's "telemetry fill"): each entry's events file
##     once and the queue file several times; it removes the files it made,
##     puts the queue back as it was and sends nothing.
##
## ONLY ON THE WEB. is_web() is OS.has_feature("web"), or `web_override`
## (a static: 1 forces web behaviour, 0 forces desktop, -1 asks the OS) for
## tests and for showing the web-only UI on desktop. Off the web nothing is
## queued, written or sent, and delete_my_data() only empties the queue.
##
## PLATFORM. Every call to the page goes through `platform` (the inner class
## Platform), so a test replaces it with a recorder and nothing is sent:
##   send(id, method, path, body) -> bool   fetch(path, {method, keepalive,
##       headers: JSON, body}) through JavaScriptBridge; the answer comes back
##       through a JavaScriptBridge.create_callback() that the platform keeps
##       referenced (a callback that is collected never fires), and the
##       platform calls `on_done.call(id, status)` (status 0 = no answer).
##   read_signup_token() -> String          localStorage, "" when missing.
## The real platform does nothing (send() returns false) unless
## OS.has_feature("web") and the page has a `window`.
##
## The node finds itself for others through the group GROUP ("telemetry").

## delete_my_data() ended: `ok` is false when the server did not confirm
## every delete (not reached, or refused), true when the data is gone (or
## there was none: deleted_sent_data()).
signal delete_finished(ok: bool)

const PlayReport := preload("res://src/systems/play_report.gd")
const WebValue := preload("res://src/systems/web_value.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const GROUP: StringName = &"telemetry"
const QUEUE_PATH: String = "user://telemetry_queue.json"
## The folder of the queued attempts' events, for QUEUE_PATH (see the header).
const EVENTS_DIR: String = "user://telemetry_events"
const QUEUE_MAX: int = 50
const BODY_MAX_BYTES: int = 200_000
## fetch() with keepalive refuses bodies over 64 KiB; larger ones go without.
const KEEPALIVE_MAX_BYTES: int = 60_000
const REQUEST_TIMEOUT_MSEC: int = 30_000
const SIGNUP_TOKEN_KEY: String = "equilibrium.signup_token"
const PATH_ATTEMPTS: String = "/api/events/attempt"
const COUNT_PATH: String = "/api/events/count"
const PATH_LINK: String = "/api/testers/link"
const PATH_TESTER: String = "/api/testers/%s"

const KIND_ATTEMPTS: StringName = &"attempts"
const KIND_LINK: StringName = &"link"
const KIND_COUNT: StringName = &"count"
const KIND_DELETE: StringName = &"delete"

## 1 forces web behaviour, 0 forces desktop, -1 asks the OS (see the header).
static var web_override: int = -1


## The calls into the page. Override send() and read_signup_token() in a
## subclass to record them.
class Platform:
	extends RefCounted

	const JS_SEND: String = "(function(){try{if(typeof window==='undefined'||typeof fetch!=='function')return false;var done=function(s){try{if(typeof window.equilibriumTelemetryDone==='function')window.equilibriumTelemetryDone(%d,s);}catch(e){}};var o={method:%s,keepalive:%s,headers:{'Content-Type':'application/json'}};var b=%s;if(b!==null)o.body=b;fetch(%s,o).then(function(r){done(r.status);},function(){done(0);});return true;}catch(e){return false;}})()"
	const JS_TOKEN: String = "(function(){try{return window.localStorage.getItem(%s)||'';}catch(e){return '';}})()"

	## Called with (request id, HTTP status; 0 = no answer).
	var on_done: Callable = Callable()
	## Kept so that the page's callback stays alive.
	var _callback: Variant = null

	func available() -> bool:
		return OS.has_feature("web") and JavaScriptBridge.get_interface("window") != null

	## Starts one request; false when it could not be started.
	func send(id: int, method: String, path: String, body: String) -> bool:
		if not available():
			return false
		_ensure_callback()
		var keepalive: bool = body.to_utf8_buffer().size() <= KEEPALIVE_MAX_BYTES
		var code: String = JS_SEND % [id, JSON.stringify(method), "true" if keepalive else "false",
			"null" if body.is_empty() else JSON.stringify(body), JSON.stringify(path)]
		var started: Variant = JavaScriptBridge.eval(code, true)
		return WebValue.truthy(started)

	func read_signup_token() -> String:
		if not available():
			return ""
		var value: Variant = JavaScriptBridge.eval(JS_TOKEN % JSON.stringify(SIGNUP_TOKEN_KEY), true)
		return str(value).strip_edges() if value is String else ""

	func _ensure_callback() -> void:
		if _callback != null:
			return
		_callback = JavaScriptBridge.create_callback(_on_js_done)
		# Untyped on purpose: the page's property is set by name.
		var window: Variant = JavaScriptBridge.get_interface("window")
		if window != null:
			window.set(&"equilibriumTelemetryDone", _callback)

	func _on_js_done(args: Array) -> void:
		if args.size() >= 2 and on_done.is_valid():
			on_done.call(int(args[0]), int(args[1]))


## Where the calls go; a test puts a recording subclass here (set it before
## the node enters the tree, or call use_platform()).
var platform: Platform = null
## The SettingsManager to use; null = the autoload.
var settings: Node = null
var queue_path: String = QUEUE_PATH
## The folder for the events files; "" = events_path() derives it.
var events_dir: String = ""
## Returns the time in milliseconds; Time.get_ticks_msec() when not valid.
var clock: Callable = Callable()

## Entries {tester_id, detail, attempt, events_file?, events_bytes?}, oldest first; an
## attempt whose events are in a file has no "events" here.
var _queue: Array[Dictionary] = []
## The tester id already linked to a sign-up.
var _linked_tester: String = ""
## Every tester id that went to the server, oldest first (kept on disk).
var _sent_testers: Array[String] = []
## True after "Delete my play data": no new link until Detailed is picked.
var _link_declined: bool = false
## Tester ids deleted in this launch (an answer for one sends DELETE again).
var _deleted: Dictionary[String, bool] = {}
## Tester ids whose DELETE the server has not confirmed yet (kept on disk).
var _delete_pending: Array[String] = []
## How many events files were read back since the start (tests; a send must
## not open the file of an attempt it then passes over).
var events_reads: int = 0
## Client ids of a refused batch, sent again one at a time.
var _solo: Dictionary[String, bool] = {}
## Whether the last delete_my_data() knew of a tester id sent before it.
var _deleted_sent: bool = false
## DELETE answers still awaited by delete_my_data(), and whether all were ok.
var _delete_left: int = 0
var _delete_ok: bool = true
## Request id -> {kind, ids (client ids), tester_id, at}.
var _pending: Dictionary[int, Dictionary] = {}
var _next_id: int = 1
var _loaded: bool = false


func _init() -> void:
	name = "PlayTelemetry"
	add_to_group(GROUP)


func _ready() -> void:
	if platform == null:
		use_platform(Platform.new())
	var events: Node = get_node_or_null(^"/root/GameEvents") if is_inside_tree() else null
	if events != null:
		_connect(events, &"level_finished", _on_level_finished)
		_connect(events, &"level_left", _on_level_left)
		_connect(events, &"level_started", _on_level_started)
	var manager: Node = _settings()
	if manager != null:
		_connect(manager, &"setting_changed", _on_setting_changed)
	if is_web():
		_load_queue()
		send_queued()
		try_link()
		retry_deletes()


## True on the web version, or when `web_override` says so.
static func is_web() -> bool:
	if web_override >= 0:
		return web_override == 1
	return OS.has_feature("web")


## Uses `with` for every call to the page.
func use_platform(with: Platform) -> void:
	platform = with
	if platform != null:
		platform.on_done = _on_done


## The player's choice, one of PlayReport.DETAIL_LEVELS.
func detail() -> StringName:
	var manager: Node = _settings()
	if manager == null:
		return PlayReport.DETAIL_OFF
	var value: Variant = manager.get(&"share_play_data")
	return StringName(value) if PlayReport.is_detail(value) else PlayReport.DETAIL_OFF


## The version of the Detailed text the player agreed to (1 when there is no
## SettingsManager or it has no such value).
func terms() -> int:
	var manager: Node = _settings()
	if manager == null:
		return 1
	var value: Variant = manager.get(&"play_data_terms")
	return int(value) if value is int else 1


## True when the player answered "Yes" to "Are you 16 or over?" (see the
## header); false without a SettingsManager.
func age_ok() -> bool:
	var manager: Node = _settings()
	if manager == null:
		return false
	var value: Variant = manager.get(&"play_data_age_ok")
	return value is int and int(value) == SettingsScript.AGE_YES


## True while nothing may go out under a number: sharing sends attempts and
## the age answer is not "Yes" (see the header).
func _held() -> bool:
	return PlayReport.sends_attempts(detail()) and not age_ok()


## Queues one finished attempt and sends. False when nothing was queued (not
## the web, sharing off or level counts only, no "Yes" to the age question,
## or a summary without a level).
func record(summary: Dictionary) -> bool:
	var level_detail: StringName = detail()
	if not is_web() or not PlayReport.sends_attempts(level_detail) or _held():
		return false
	return _queue_attempt(summary, level_detail)


## Queues a level left for the menu (GameEvents.level_left) and sends: only on
## the web, at "detailed" under terms() >= PlayReport.TERMS_VERSION, after a
## "Yes" to the age question. Never a count. False when nothing was queued.
func record_left(summary: Dictionary) -> bool:
	if not is_web() or detail() != PlayReport.DETAIL_DETAILED or terms() < PlayReport.TERMS_VERSION or _held():
		return false
	return _queue_attempt(summary, PlayReport.DETAIL_DETAILED)


func _queue_attempt(summary: Dictionary, level_detail: StringName) -> bool:
	var item: Dictionary = PlayReport.attempt(summary, level_detail, PlayReport.new_uuid(), PlayReport.iso_now(), terms())
	if item.is_empty():
		return false
	_ensure_loaded()
	var entry: Dictionary = {"tester_id": _settings().call(&"get_tester_id"), "detail": String(level_detail),
		"build": PlayReport.build_id(), "attempt": item}
	_store_events(entry)
	_queue.append(entry)
	while _queue.size() > QUEUE_MAX:
		_forget_files([_queue.pop_front()])
	_save_queue()
	send_queued()
	try_link()
	return true


## Sends one anonymous count for a finished level (every level but off): one
## fetch, never queued, never retried, never written to disk. False off the
## web, at off, or when the summary gives no count.
func send_count(summary: Dictionary) -> bool:
	if not is_web() or platform == null or detail() == PlayReport.DETAIL_OFF:
		return false
	var payload: Dictionary = PlayReport.count(summary, PlayReport.build_id())
	if payload.is_empty():
		return false
	return _start(KIND_COUNT, "POST", COUNT_PATH, JSON.stringify(payload), {})


## Sends the next batch unless one is on its way, and only after a "Yes" to
## the age question. False when nothing went.
func send_queued() -> bool:
	if not is_web() or platform == null or not PlayReport.sends_attempts(detail()) or _held():
		return false
	_ensure_loaded()
	_expire_requests()
	if _queue.is_empty() or _has_pending(KIND_ATTEMPTS):
		return false
	var tester: String = str(_queue[0].get("tester_id", ""))
	var level_detail: StringName = StringName(str(_queue[0].get("detail", "")))
	var solo: bool = _solo.has(_client_id(_queue[0]))
	var limit: int = 1 if solo else PlayReport.BATCH_MAX
	# THE BUILD THAT PLAYED IT: a batch carries the build its attempts were
	# queued by, never the build that sends them.
	var build: String = str(_queue[0].get("build", ""))
	var attempts: Array = []
	var ids: Array[String] = []
	var body: String = ""
	var batch_has_events: bool = false
	var detailed: bool = level_detail == PlayReport.DETAIL_DETAILED
	# The body's size is added up, never measured by serialising the growing
	# batch: the empty envelope, each attempt, and a comma between two.
	var base: int = JSON.stringify(PlayReport.envelope(tester, build, level_detail, [])).to_utf8_buffer().size()
	var total: int = base
	for entry: Dictionary in _queue:
		if attempts.size() >= limit:
			break
		if str(entry.get("tester_id", "")) != tester or StringName(str(entry.get("detail", ""))) != level_detail:
			continue
		if str(entry.get("build", "")) != build:
			continue
		if not solo and _solo.has(_client_id(entry)):
			continue
		# The size of the events, kept with the entry, decides for a batch
		# that has something in it without opening the events file: a large
		# log is passed over (it goes alone), and a log that does not fit
		# closes the batch. Its body can only be larger than its events.
		var stored: int = _events_bytes(entry) if detailed else 0
		if stored > 0 and not ids.is_empty():
			if stored > PlayReport.SOLO_BODY_BYTES:
				continue
			if total + stored > KEEPALIVE_MAX_BYTES:
				break
		var item: Dictionary = _full_attempt(entry)
		var has_events: bool = detailed and item.has("events")
		var own: String = JSON.stringify(PlayReport.envelope(tester, build, level_detail, [item]))
		var own_bytes: int = own.to_utf8_buffer().size()
		if has_events and own_bytes > PlayReport.SOLO_BODY_BYTES:
			# A large log goes alone: first in an empty batch, never added.
			if ids.is_empty():
				body = own
				ids.append(_client_id(entry))
				break
			continue
		var with_it: int = total + (own_bytes - base) + (0 if attempts.is_empty() else 1)
		var most: int = KEEPALIVE_MAX_BYTES if batch_has_events or has_events else BODY_MAX_BYTES
		if with_it > most and not ids.is_empty():
			break
		attempts.append(item)
		total = with_it
		ids.append(_client_id(entry))
		batch_has_events = batch_has_events or has_events
	if not attempts.is_empty():
		body = JSON.stringify(PlayReport.envelope(tester, build, level_detail, attempts))
	return _start(KIND_ATTEMPTS, "POST", PATH_ATTEMPTS, body, {"ids": ids, "tester_id": tester})


## Links this tester id to the landing page's sign-up, once, and only at
## "Share detailed play", after a "Yes" to the age question (see the header).
## False when nothing was sent.
func try_link() -> bool:
	if not is_web() or platform == null or detail() != PlayReport.DETAIL_DETAILED or _held() \
			or _has_pending(KIND_LINK):
		return false
	_ensure_loaded()
	if _link_declined:
		return false
	var tester: String = _settings().call(&"get_tester_id")
	if tester == _linked_tester:
		return false
	var token: String = platform.read_signup_token()
	if token.is_empty():
		return false
	var body: String = JSON.stringify({"tester_id": tester, "token": token})
	return _start(KIND_LINK, "POST", PATH_LINK, body, {"tester_id": tester})


## Settings' Share row calls this when the player picks Detailed while it is
## already chosen (no setting_changed comes then): the same yes to linking
## as a change to Detailed, so a link declined by "Delete my play data" may
## happen again. Does nothing off the web or below Detailed.
func detailed_picked_again() -> void:
	if not is_web() or detail() != PlayReport.DETAIL_DETAILED:
		return
	_ensure_loaded()
	if _link_declined:
		_link_declined = false
		_save_queue()
	try_link()


## "Delete my play data": empties the queue, gives a new tester id now and
## asks the server to delete everything of every tester id this browser
## sent; delete_finished tells the end (see the header). False when no
## request was sent (not the web: only the queue is emptied, and
## delete_finished is not emitted; or no request could be started:
## delete_finished(false) has been emitted). While one runs, a second call
## changes nothing and returns true.
func delete_my_data() -> bool:
	_forget_files(_queue)
	_queue.clear()
	if not is_web():
		return false
	_ensure_loaded()
	_forget_files(_queue)
	_queue.clear()
	if _delete_left > 0:
		return true
	var manager: Node = _settings()
	var current: String = str(manager.get(&"tester_id")) if manager != null else ""
	var targets: Array[String] = _sent_testers.duplicate()
	_deleted_sent = not targets.is_empty()
	# Asked for too, but not data this browser is known to have sent: the
	# deletes still owed and the current id.
	for tester: String in _delete_pending + ([current] as Array[String]):
		if PlayReport.is_uuid(tester) and tester not in targets:
			targets.append(tester)
	# From now on new attempts go under a new id; the old ones are deleted.
	if manager != null:
		manager.call(&"renew_tester_id")
	_linked_tester = ""
	_link_declined = true
	# Owed until the server confirms each one (see the header).
	for tester: String in targets:
		if tester not in _delete_pending:
			_delete_pending.append(tester)
	_save_queue()
	if targets.is_empty():
		# Nothing was ever sent: nothing can be on the server.
		delete_finished.emit(true)
		return true
	_delete_ok = true
	_delete_left = 0
	for tester: String in targets:
		_deleted[tester] = true
		if platform != null and _start(KIND_DELETE, "DELETE", PATH_TESTER % tester, "", {"tester_id": tester, "counted": true}):
			_delete_left += 1
		else:
			_delete_ok = false
	if _delete_left == 0:
		delete_finished.emit(false)
		return false
	return true


## Whether the last delete_my_data() had anything to delete: this browser
## remembered a tester id that it had sent (an id never sent is asked for too,
## also a second time when its delete failed, but is no data). Settings words its answer by it.
func deleted_sent_data() -> bool:
	return _deleted_sent


## Sends DELETE again for every tester id whose delete the server has not
## confirmed (see the header), unless one for that id is on its way or
## delete_my_data() is still waiting for its answers. Returns how many
## requests were started. Nothing is reported: delete_finished belongs to
## delete_my_data().
func retry_deletes() -> int:
	if not is_web() or platform == null:
		return 0
	_ensure_loaded()
	_expire_requests()
	if _delete_left > 0:
		return 0
	var started: int = 0
	for tester: String in _delete_pending.duplicate():
		if _has_pending_delete(tester):
			continue
		_deleted[tester] = true
		if _start(KIND_DELETE, "DELETE", PATH_TESTER % tester, "", {"tester_id": tester, "counted": false}):
			started += 1
	return started


## The tester ids whose delete is still owed (tests, the settings screen).
func deletes_pending() -> Array[String]:
	if is_web():
		_ensure_loaded()
	return _delete_pending.duplicate()


func _has_pending_delete(tester: String) -> bool:
	for id: int in _pending:
		if _pending[id]["kind"] == KIND_DELETE and str(_pending[id].get("tester_id", "")) == tester:
			return true
	return false


## Tester ids that went to the server and are not deleted yet (tests).
func sent_testers() -> Array[String]:
	if is_web():
		_ensure_loaded()
	return _sent_testers.duplicate()


## Attempts waiting to be sent (tests, the settings screen).
func queued_count() -> int:
	if is_web():
		_ensure_loaded()
	return _queue.size()


## The queued attempts, oldest first, with their events read back from their
## files (tests).
func queued() -> Array[Dictionary]:
	if is_web():
		_ensure_loaded()
	var out: Array[Dictionary] = _queue.duplicate(true)
	for entry: Dictionary in out:
		entry["attempt"] = _full_attempt(entry)
	return out


## True while a request of `kind` is on its way.
func is_busy(kind: StringName = KIND_ATTEMPTS) -> bool:
	return _has_pending(kind)


func _start(kind: StringName, method: String, path: String, body: String, info: Dictionary) -> bool:
	var id: int = _next_id
	_next_id += 1
	info["kind"] = kind
	info["at"] = _now()
	_pending[id] = info
	if not platform.send(id, method, path, body):
		_pending.erase(id)
		return false
	if kind != KIND_DELETE:
		_remember_tester(str(info.get("tester_id", "")))
	return true


func _remember_tester(tester: String) -> void:
	if PlayReport.is_uuid(tester) and tester not in _sent_testers:
		_sent_testers.append(tester)
		_save_queue()


## A request for a deleted tester id answered (or timed out) after the
## DELETE: the server may have made the tester again, so delete it again.
func _delete_again(tester: String) -> void:
	if platform != null and _deleted.has(tester):
		_start(KIND_DELETE, "DELETE", PATH_TESTER % tester, "", {"tester_id": tester, "counted": false})


func _on_done(id: int, status: int) -> void:
	if not _pending.has(id):
		return
	var info: Dictionary = _pending[id]
	_pending.erase(id)
	var tester: String = str(info.get("tester_id", ""))
	match info["kind"]:
		KIND_ATTEMPTS:
			if _deleted.has(tester):
				_delete_again(tester)
				return
			var ids: Array = info["ids"]
			if status == 400 and ids.size() > 1:
				# One bad attempt fails the whole batch: try each on its own.
				for client_id: Variant in ids:
					_solo[str(client_id)] = true
				send_queued()
			elif status == 200 or status == 400 or status == 413:
				_remove(ids)
				send_queued()
		KIND_COUNT:
			pass  # Fire and forget: a lost count is not sent again.
		KIND_LINK:
			if _deleted.has(tester):
				_delete_again(tester)
				return
			if status >= 200 and status < 500 and status != 429 and tester == _current_tester():
				_linked_tester = tester
				_save_queue()
		KIND_DELETE:
			# Only a 2xx: the server answers 204 for an unknown id too, so a 404
			# comes from something else on the way, and nothing was deleted.
			var ok: bool = status >= 200 and status < 300
			if ok:
				_sent_testers.erase(tester)
				_delete_pending.erase(tester)
				_save_queue()
			if bool(info.get("counted", false)):
				_count_delete(ok)


## One of delete_my_data()'s DELETE requests ended (`ok`: the server
## confirmed); the last one emits delete_finished.
func _count_delete(ok: bool) -> void:
	_delete_ok = _delete_ok and ok
	_delete_left -= 1
	if _delete_left == 0:
		delete_finished.emit(_delete_ok)


func _current_tester() -> String:
	var manager: Node = _settings()
	return str(manager.get(&"tester_id")) if manager != null else ""


func _client_id(entry: Dictionary) -> String:
	return str((entry.get("attempt", {}) as Dictionary).get("client_id", ""))


func _remove(ids: Array) -> void:
	var kept: Array[Dictionary] = []
	var gone: Array[Dictionary] = []
	for entry: Dictionary in _queue:
		var client_id: String = _client_id(entry)
		if client_id not in ids:
			kept.append(entry)
		else:
			_solo.erase(client_id)
			gone.append(entry)
	_forget_files(gone)
	_queue = kept
	_save_queue()


func _has_pending(kind: StringName) -> bool:
	for id: int in _pending:
		if _pending[id]["kind"] == kind:
			return true
	return false


## Forgets requests that never got an answer, so they do not block forever.
func _expire_requests() -> void:
	var now: int = _now()
	for id: int in _pending.keys():
		var info: Dictionary = _pending[id]
		if now - int(info["at"]) > REQUEST_TIMEOUT_MSEC:
			_pending.erase(id)
			if info["kind"] == KIND_DELETE:
				# No answer: failed, and still owed (retry_deletes()).
				if bool(info.get("counted", false)):
					_count_delete(false)
			elif _deleted.has(str(info.get("tester_id", ""))):
				_delete_again(str(info["tester_id"]))


func _on_level_finished(summary: Dictionary) -> void:
	send_count(summary)
	record(summary)


func _on_level_left(summary: Dictionary) -> void:
	record_left(summary)


func _on_level_started(_session: RefCounted) -> void:
	send_queued()
	try_link()
	retry_deletes()


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"play_data_age_ok":
		_on_age_answered(bool(value))
		return
	if key != &"share_play_data":
		return
	if is_web():
		_ensure_loaded()
		if StringName(value) == PlayReport.DETAIL_DETAILED:
			# Picking Detailed again is the player's yes to linking.
			if _link_declined:
				_link_declined = false
				_save_queue()
			_separate_from_results()
		else:
			_unlink()
	if not PlayReport.sends_attempts(StringName(value)):
		if not _queue.is_empty():
			_forget_files(_queue)
			_queue.clear()
			_save_queue()
	elif StringName(value) == PlayReport.DETAIL_ANONYMOUS:
		var changed: bool = false
		for entry: Dictionary in _queue:
			if entry.get("detail") != String(PlayReport.DETAIL_ANONYMOUS):
				entry["detail"] = String(PlayReport.DETAIL_ANONYMOUS)
				_forget_files([entry])
				PlayReport.strip_detail(entry["attempt"])
				changed = true
		if changed:
			_save_queue()
	if PlayReport.sends_attempts(StringName(value)):
		send_queued()
		try_link()


## The age question was answered (see the header): "Yes" sends what waited,
## "No" deletes everything this browser sent under a number.
func _on_age_answered(ok: bool) -> void:
	if ok:
		send_queued()
		try_link()
	else:
		delete_my_data()


## Sharing went below Detailed: when this tester id is linked to a sign-up
## (or a link is on its way), later attempts go under a new tester id, so
## they are not tied to the sign-up. Queued attempts move with them.
func _unlink() -> void:
	var current: String = _current_tester()
	if not PlayReport.is_uuid(current):
		return
	var linking: bool = false
	for id: int in _pending:
		if _pending[id]["kind"] == KIND_LINK and str(_pending[id].get("tester_id", "")) == current:
			linking = true
	if current != _linked_tester and not linking:
		return
	var manager: Node = _settings()
	if manager == null:
		return
	var renewed: String = str(manager.call(&"renew_tester_id"))
	for entry: Dictionary in _queue:
		if str(entry.get("tester_id", "")) == current:
			entry["tester_id"] = renewed
	_linked_tester = ""
	_save_queue()


## Sharing went up to Detailed: when this tester id is not linked and has
## sent attempts (or holds queued ones), later attempts and the link go under
## a new tester id, so the results sent under "Results only" are never tied to
## the sign-up. Queued attempts keep the old id (they are results only).
func _separate_from_results() -> void:
	var current: String = _current_tester()
	if not PlayReport.is_uuid(current) or current == _linked_tester:
		return
	var used: bool = current in _sent_testers
	for entry: Dictionary in _queue:
		if str(entry.get("tester_id", "")) == current:
			used = true
	if not used:
		return
	var manager: Node = _settings()
	if manager == null:
		return
	manager.call(&"renew_tester_id")
	_save_queue()


## Measures what queuing attempts writes (spec 15.28, 4.2): the queue is
## replaced by `entries` (queue entries {tester_id, detail, attempt}, at most
## QUEUE_MAX; an entry whose client id is already queued is skipped), each
## entry's events are written to their own file once (as when it is queued),
## then the queue file is written `writes` times. Then the files it made are
## removed and the queue is put back as it was and written again. Nothing is
## sent. Returns {ms: the longest queue file write, bytes: the queue file's
## size, events_ms: the longest events file write, events_bytes: the largest
## events file, entries: how many were written} in milliseconds and bytes, or
## {} off the web (nothing is written there).
func time_queue_writes(entries: Array, writes: int) -> Dictionary:
	if not is_web():
		return {}
	_ensure_loaded()
	var kept: Array[Dictionary] = _queue
	var taken: Dictionary[String, bool] = {}
	for entry: Dictionary in kept:
		taken[_client_id(entry)] = true
	var filled: Array[Dictionary] = []
	var events_longest: float = 0.0
	var events_bytes: int = 0
	for entry: Variant in entries:
		if not (entry is Dictionary) or not ((entry as Dictionary).get("attempt") is Dictionary) or filled.size() >= QUEUE_MAX:
			continue
		var copy: Dictionary = (entry as Dictionary).duplicate(true)
		if taken.has(_client_id(copy)):
			continue
		taken[_client_id(copy)] = true
		var started: int = Time.get_ticks_usec()
		_store_events(copy)
		events_longest = maxf(events_longest, (Time.get_ticks_usec() - started) / 1000.0)
		events_bytes = maxi(events_bytes, _file_size(_events_file_path(copy)))
		filled.append(copy)
	_queue = filled
	var longest: float = 0.0
	for i: int in maxi(1, writes):
		var started: int = Time.get_ticks_usec()
		_save_queue()
		longest = maxf(longest, (Time.get_ticks_usec() - started) / 1000.0)
	var bytes: int = _file_size(queue_path)
	_forget_files(filled)
	_queue = kept
	_save_queue()
	return {"ms": longest, "bytes": bytes, "events_ms": events_longest, "events_bytes": events_bytes,
		"entries": filled.size()}


## The folder of the events files: `events_dir`, or EVENTS_DIR for the real
## queue, or a folder named after a scratch queue file (see the header).
func events_path() -> String:
	if not events_dir.is_empty():
		return events_dir
	if queue_path == QUEUE_PATH:
		return EVENTS_DIR
	return queue_path.get_basename() + "_events"


## Moves the events of `entry`'s attempt to their own file, once, when it is
## queued. When the file cannot be written they stay in the attempt (and so
## in the queue file), so nothing is lost.
func _store_events(entry: Dictionary) -> void:
	var item: Dictionary = entry["attempt"]
	var client_id: String = _client_id(entry)
	if not item.has("events") or not PlayReport.is_uuid(client_id):
		return
	var folder: String = events_path()
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_warning("PlayTelemetry: could not make %s" % folder)
		return
	var file: FileAccess = FileAccess.open(folder.path_join(client_id + ".json"), FileAccess.WRITE)
	if file == null:
		push_warning("PlayTelemetry: could not write the events of %s" % client_id)
		return
	var text: String = JSON.stringify(item["events"])
	file.store_string(text)
	file.close()
	item.erase("events")
	entry["events_file"] = client_id
	entry["events_bytes"] = text.to_utf8_buffer().size()


## The name of `entry`'s events file without ".json", or "" when it has none
## or names anything but its own client id.
func _events_name(entry: Dictionary) -> String:
	var named: Variant = entry.get("events_file")
	if not (named is String) or not PlayReport.is_uuid(named) or str(named) != _client_id(entry):
		return ""
	return str(named)


## The size of `entry`'s events file as it was written (send_queued() decides
## with it); 0 when the entry has no file or does not know its size (a queue
## file from before the size was kept: the file is then read to find out).
func _events_bytes(entry: Dictionary) -> int:
	if _events_name(entry).is_empty():
		return 0
	var size: Variant = entry.get("events_bytes")
	if not (size is int or size is float) or not is_finite(float(size)) or float(size) < 1.0:
		return 0
	return int(size)


func _events_file_path(entry: Dictionary) -> String:
	var named: String = _events_name(entry)
	return "" if named.is_empty() else events_path().path_join(named + ".json")


## The attempt of `entry` as it is sent: with its events read back from their
## file; without them when the file is missing or unreadable.
func _full_attempt(entry: Dictionary) -> Dictionary:
	var item: Dictionary = entry["attempt"]
	var path: String = _events_file_path(entry)
	if path.is_empty() or not FileAccess.file_exists(path):
		return item
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return item
	var text: String = file.get_as_text()
	file.close()
	events_reads += 1
	# JSON.new().parse() reports a broken file without logging an error.
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Array):
		return item
	var full: Dictionary = item.duplicate()
	full["events"] = json.data
	return full


## Removes the events files of `entries` (they leave the queue or lose their
## detail) and their "events_file".
func _forget_files(entries: Array) -> void:
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var path: String = _events_file_path(entry)
		if not path.is_empty() and FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		(entry as Dictionary).erase("events_file")
		(entry as Dictionary).erase("events_bytes")


## Removes every file in the events folder that no queued entry names.
func _sweep_orphans() -> void:
	var folder: String = events_path()
	if not DirAccess.dir_exists_absolute(folder):
		return
	var named: Dictionary[String, bool] = {}
	for entry: Dictionary in _queue:
		var events_name: String = _events_name(entry)
		if not events_name.is_empty():
			named[events_name + ".json"] = true
	for file_name: String in DirAccess.get_files_at(folder):
		if not named.has(file_name):
			DirAccess.remove_absolute(folder.path_join(file_name))


func _file_size(path: String) -> int:
	if path.is_empty() or not FileAccess.file_exists(path):
		return 0
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return 0
	var size: int = file.get_length()
	file.close()
	return size


func _ensure_loaded() -> void:
	if not _loaded:
		_load_queue()


func _load_queue() -> void:
	_read_queue_file()
	_sweep_orphans()


func _read_queue_file() -> void:
	_loaded = true
	_queue.clear()
	if not FileAccess.file_exists(queue_path):
		return
	# JSON.new().parse() reports a broken file without logging an error.
	var json := JSON.new()
	var data: Variant = json.data if json.parse(FileAccess.get_file_as_string(queue_path)) == OK else null
	if not (data is Dictionary):
		push_warning("PlayTelemetry: ignoring an unreadable queue file")
		return
	_linked_tester = str(data.get("linked_tester", "")) if data.get("linked_tester") is String else ""
	_link_declined = data.get("link_declined") is bool and bool(data["link_declined"])
	_sent_testers.clear()
	var sent: Variant = data.get("sent_testers", [])
	if sent is Array:
		for tester: Variant in sent:
			if PlayReport.is_uuid(tester) and str(tester) not in _sent_testers:
				_sent_testers.append(str(tester))
	_delete_pending.clear()
	var owed: Variant = data.get("delete_pending", [])
	if owed is Array:
		for tester: Variant in owed:
			if PlayReport.is_uuid(tester) and str(tester) not in _delete_pending:
				_delete_pending.append(str(tester))
	var entries: Variant = data.get("queue", [])
	if not (entries is Array):
		return
	for entry: Variant in entries:
		# An entry with no build was queued before builds were stamped
		# (before 0.41.0, in an older level numbering that cannot be told
		# apart): it is dropped, and its events file with it (_sweep_orphans()).
		if entry is Dictionary and PlayReport.is_uuid(entry.get("tester_id")) \
				and PlayReport.is_detail(entry.get("detail")) and entry.get("attempt") is Dictionary \
				and entry.get("build") is String and not str(entry.get("build")).is_empty():
			if entry.has("events_file") and _events_name(entry).is_empty():
				entry.erase("events_file")
			_queue.append(entry)
	while _queue.size() > QUEUE_MAX:
		_queue.pop_front()


func _save_queue() -> void:
	if not is_web():
		return
	var file: FileAccess = FileAccess.open(queue_path, FileAccess.WRITE)
	if file == null:
		push_warning("PlayTelemetry: could not write %s" % queue_path)
		return
	file.store_string(JSON.stringify({"linked_tester": _linked_tester, "link_declined": _link_declined,
		"sent_testers": _sent_testers, "delete_pending": _delete_pending, "queue": _queue}))
	file.close()


func _settings() -> Node:
	if settings != null:
		return settings
	if is_inside_tree():
		return get_node_or_null(^"/root/SettingsManager")
	return null


func _now() -> int:
	if clock.is_valid():
		return int(clock.call())
	return Time.get_ticks_msec()


func _connect(source: Object, signal_name: StringName, handler: Callable) -> void:
	if source.has_signal(signal_name) and not source.is_connected(signal_name, handler):
		source.connect(signal_name, handler)
