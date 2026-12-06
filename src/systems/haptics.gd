extends Node
## Vibration driver (spec 15.18): plays the patterns of HapticsPlan on a
## phone and on every connected game controller, as the board replays a turn.
##
##     const Haptics := preload("res://src/systems/haptics.gd")
##     add_child(Haptics.new())      # Main does this once; not an autoload
##
## It listens to the GameEvents signals the board emits during the replay
## (the simulation never emits them) and turns each into a HapticsPlan event:
##   pulse_started                      -> pulse
##   wave_rewound                       -> rewind (spec 15.19)
##   cascade_event "collect"            -> collect
##   cascade_event "combo"              -> combo
##   cascade_event "lost"               -> lost            (nothing)
##   a cascade_event marked "skipped": true -> nothing (the burst the board
##                                         emits in one frame when the player
##                                         skips a replay; vibrating it would
##                                         be one buzz of ticks and combos)
##   turn_finished with result.perfect  -> perfect_turn, but only when the
##                                         turn's outcome (TurnResult.outcome)
##                                         is &"" (the level continues) or
##                                         &"win": a perfect last wave of a
##                                         level that is lost gives nothing
##   level_finished, outcome win        -> level_won
##   level_finished, any other outcome  -> overload / stasis / level_lost
##                                         (nothing)
## The pattern comes from HapticsPlan.pattern(event, level()); level() is
## SettingsManager.haptics (off / soft / strong). Off, a quiet event, or a
## device that cannot vibrate means no call at all.
##
## Calm rules, on top of the plan's own:
##   - the plan's rate limit (HapticsPlan.allows): at most one collect tick
##     per 120 ms, one combo per 300 ms;
##   - while a pattern is still playing, a new pulse, tick or combo is
##     dropped (a tick never cuts a longer pattern short), and a perfect turn
##     or a won level (QUEUED_EVENTS) waits until it has ended plus
##     QUEUE_GAP_MSEC. Collect ticks do not block anything.
##   So the most a turn can give is: pulse, ticks, a combo, the two pulses of
##   a perfect turn, the win pulse - one after the other, never on top.
##
## Platform calls go through `platform` (the inner class Platform), so a test
## replaces it with a recorder and nothing vibrates:
##   native  Input.vibrate_handheld(ms, amplitude) on Android / iOS, the
##           amplitude being the pattern's handheld_amplitude (without it
##           the device would use its own default strength);
##           Input.start_joy_vibration(device, weak, strong, seconds) for
##           every id of Input.get_connected_joypads()
##   web     JavaScriptBridge, only with OS.has_feature("web") and a
##           `navigator` interface (looked up once): navigator.vibrate(
##           HapticsPlan.web_ms(ms)) on a phone or tablet: a touch screen AND
##           a coarse primary pointer (matchMedia "(pointer: coarse)", the
##           query KeyHints uses too, asked once), so a touch laptop or a
##           Chromebook in a desktop browser, which has navigator.vibrate
##           but no motor, gets nothing (the browser API has no amplitude; the
##           strength is the device's, so the length is doubled, 30-120 ms:
##           owner's decision 2026-12-03, see HapticsPlan's header). No
##           browser on an iPhone or iPad has navigator.vibrate, so nothing
##           is ever sent there; browser_cannot_vibrate() lets Settings say so,
##           and for every gamepad vibrationActuator.playEffect("dual-rumble")
##           (Chrome, Edge, Safari) or hapticActuators[0].pulse() (Firefox).
##           Every call is guarded and inside try/catch: a browser without
##           the API does nothing and logs nothing.
##
## Public: notify(event) -> bool (true when a pattern was started or queued),
## play_test() -> bool (the pulse pattern at the current level, for the
## settings screen's Test button; ignores the rate limit), can_vibrate(),
## browser_cannot_vibrate() (a web build on a phone or tablet, touch screen
## and coarse pointer, whose browser has no navigator.vibrate, and no
## controller: every iPhone and iPad browser; Settings says so),
## level(), step() (plays queued pulses that are due; _process calls it),
## and the signal availability_changed (a controller was plugged in or out).
## Tests set `platform`, `clock` (a Callable returning milliseconds) and
## `forced_level`, then call notify() / the _on_* handlers and step().
##
## The node finds itself for others through the group GROUP ("haptics").

## What can vibrate changed (a controller was connected or removed).
signal availability_changed()

const HapticsPlan := preload("res://src/systems/haptics_plan.gd")
const WebValue := preload("res://src/systems/web_value.gd")

const GROUP: StringName = &"haptics"
## Events that wait for a playing pattern to end instead of being dropped.
const QUEUED_EVENTS: Array[StringName] = [
	HapticsPlan.EVENT_PERFECT_TURN, HapticsPlan.EVENT_LEVEL_WON,
]
## Silence between a pattern that ended and a queued one, in milliseconds.
const QUEUE_GAP_MSEC: int = 90


## The platform calls. Override the methods in a subclass to record them.
class Platform:
	extends RefCounted

	## JavaScript that starts a rumble on every gamepad of the page. %d = the
	## length in milliseconds, %f = weak and strong magnitude.
	const WEB_RUMBLE: String = "(function(){try{if(typeof navigator==='undefined'||typeof navigator.getGamepads!=='function')return 0;var n=0;var pads=navigator.getGamepads();for(var i=0;i<pads.length;i++){var p=pads[i];if(!p)continue;try{if(p.vibrationActuator&&typeof p.vibrationActuator.playEffect==='function'){var r=p.vibrationActuator.playEffect('dual-rumble',{startDelay:0,duration:%d,weakMagnitude:%f,strongMagnitude:%f});if(r&&typeof r.catch==='function')r.catch(function(){});n++;}else if(p.hapticActuators&&p.hapticActuators.length>0&&typeof p.hapticActuators[0].pulse==='function'){var q=p.hapticActuators[0].pulse(%f,%d);if(q&&typeof q.catch==='function')q.catch(function(){});n++;}}catch(e){}}return n;}catch(e){return 0;}})()"
	const WEB_VIBRATE: String = "(function(){try{if(typeof navigator!=='undefined'&&typeof navigator.vibrate==='function'){navigator.vibrate(%d);return true;}}catch(e){}return false;})()"
	const WEB_CAN_VIBRATE: String = "(typeof navigator!=='undefined'&&typeof navigator.vibrate==='function')"
	## The primary pointer is a finger (a phone or tablet), as KeyHints asks.
	const WEB_COARSE_POINTER: String = "(function(){try{return typeof window!=='undefined'&&typeof window.matchMedia==='function'&&window.matchMedia('(pointer: coarse)').matches;}catch(e){}return false;})()"

	## 1 / 0 once the browser was asked whether it has navigator.vibrate.
	var _web_vibrate: int = -1
	## 1 / 0 once the page was asked whether its primary pointer is coarse.
	var _web_coarse: int = -1
	## 1 / 0 once the page's navigator interface was looked up.
	var _web_interface: int = -1

	func is_web() -> bool:
		return OS.has_feature("web")

	## True when JavaScript can be reached at all: a web build whose page has
	## a `navigator` object (looked up once, not on every eval).
	func has_web_interface() -> bool:
		if not is_web():
			return false
		if _web_interface < 0:
			_web_interface = 1 if lookup_web_interface() else 0
		return _web_interface == 1

	## Looks the page's navigator interface up (has_web_interface() caches it).
	func lookup_web_interface() -> bool:
		return JavaScriptBridge.get_interface("navigator") != null

	## Runs `code` in the page and returns its value; null without a page.
	func web_eval(code: String) -> Variant:
		if not has_web_interface():
			return null
		return JavaScriptBridge.eval(code, true)

	## True on a device whose body can vibrate: a phone or tablet (Android,
	## iOS), or in a browser a phone or tablet (is_handheld_web()) that has
	## navigator.vibrate.
	func can_handheld() -> bool:
		if is_web():
			return is_handheld_web() and has_web_vibrate()
		return OS.has_feature("mobile")

	## True when the device has a touch screen. On the web that is
	## "ontouchstart" in window, also true on a touch laptop.
	func has_touch() -> bool:
		return DisplayServer.is_touchscreen_available()

	## True on the web for a phone or tablet: a touch screen and a coarse
	## primary pointer. A touch laptop or a Chromebook has a fine one.
	func is_handheld_web() -> bool:
		return has_touch() and has_coarse_pointer()

	## True when the page's primary pointer is coarse (asked once).
	func has_coarse_pointer() -> bool:
		if _web_coarse < 0:
			_web_coarse = 1 if WebValue.truthy(web_eval(WEB_COARSE_POINTER)) else 0
		return _web_coarse == 1

	## True when the page has navigator.vibrate (asked once). Chrome, Edge
	## and Samsung Internet on Android have it (Firefox removed it); no
	## browser on an iPhone or iPad does.
	func has_web_vibrate() -> bool:
		if _web_vibrate < 0:
			var answer: Variant = web_eval(WEB_CAN_VIBRATE)
			_web_vibrate = 1 if WebValue.truthy(answer) else 0
		return _web_vibrate == 1

	## True in a web build on a phone or tablet (is_handheld_web()) whose
	## browser has no navigator.vibrate: the device's body can never vibrate
	## there, whatever the setting. A desktop browser without it is not
	## meant, a touch laptop included: nobody expects a desktop to vibrate,
	## and its player can still plug in a controller.
	func web_without_vibrate() -> bool:
		return is_web() and is_handheld_web() and not has_web_vibrate()

	## The device ids of the connected game controllers.
	func joypads() -> Array[int]:
		return Input.get_connected_joypads()

	## `amplitude` (0-1) is used on native builds only: navigator.vibrate
	## has no strength, so the web gets the longer HapticsPlan.web_ms(ms).
	func vibrate_handheld(ms: int, amplitude: float) -> void:
		if is_web():
			web_eval(WEB_VIBRATE % HapticsPlan.web_ms(ms))
		else:
			Input.vibrate_handheld(ms, clampf(amplitude, 0.0, 1.0))

	## One controller, native builds.
	func start_joy(device: int, weak: float, strong: float, seconds: float) -> void:
		Input.start_joy_vibration(device, weak, strong, seconds)

	## Every connected controller.
	func vibrate_joypads(weak: float, strong: float, seconds: float) -> void:
		if is_web():
			var ms: int = roundi(seconds * 1000.0)
			web_eval(WEB_RUMBLE % [ms, weak, strong, maxf(weak, strong), ms])
			return
		for device: int in joypads():
			start_joy(device, weak, strong, seconds)


## Where the calls go; a test puts a recording subclass here.
var platform: Platform = Platform.new()
## Returns the time in milliseconds; Time.get_ticks_msec() when not valid.
var clock: Callable = Callable()
## When not empty, used instead of SettingsManager.haptics (tests, and a
## tree without the autoload falls back to HapticsPlan.LEVEL_DEFAULT).
var forced_level: StringName = &""

## Pulses waiting for their time: {at: int (msec), pattern: Dictionary}.
var _queue: Array[Dictionary] = []
## Until when (msec) the pattern started last is still playing.
var _busy_until: int = -1
## Event id -> when (msec) its last pattern was accepted.
var _last: Dictionary[StringName, int] = {}


func _init() -> void:
	name = "Haptics"
	process_mode = Node.PROCESS_MODE_ALWAYS  # a queued pulse ends in a pause too
	set_process(false)
	add_to_group(GROUP)


func _ready() -> void:
	var events: Node = get_node_or_null(^"/root/GameEvents")
	if events != null:
		_connect(events, &"pulse_started", _on_pulse_started)
		_connect(events, &"wave_rewound", _on_wave_rewound)
		_connect(events, &"cascade_event", _on_cascade_event)
		_connect(events, &"turn_finished", _on_turn_finished)
		_connect(events, &"level_finished", _on_level_finished)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _process(_delta: float) -> void:
	step()


## The player's setting, one of HapticsPlan.LEVELS.
func level() -> StringName:
	if forced_level != &"":
		return HapticsPlan.valid_level(forced_level)
	if is_inside_tree():
		var settings: Node = get_node_or_null(^"/root/SettingsManager")
		if settings != null:
			return HapticsPlan.valid_level(settings.get(&"haptics"))
	return HapticsPlan.LEVEL_DEFAULT


## True when something here can vibrate now: the device itself or at least
## one connected controller. Says nothing about the setting.
func can_vibrate() -> bool:
	if platform == null:
		return false
	return platform.can_handheld() or not platform.joypads().is_empty()


## True when this is a web build on a touch device whose browser has no
## navigator.vibrate and no controller is connected: nothing here can ever
## vibrate (every iPhone and iPad browser). The settings screen says so
## instead of looking live. False on a desktop browser, whatever it has.
func browser_cannot_vibrate() -> bool:
	if platform == null:
		return false
	return platform.web_without_vibrate() and platform.joypads().is_empty()


## Plays (or queues) the pattern of `event`, a HapticsPlan.EVENT_* id. False
## when nothing will vibrate: the setting is off, the event is a quiet one,
## nothing can vibrate, the rate limit refused it, or it was dropped because
## another pattern is still playing.
func notify(event: StringName) -> bool:
	var pattern: Dictionary = HapticsPlan.pattern(event, level())
	if pattern.is_empty() or not can_vibrate():
		return false
	var now: int = _now()
	if not HapticsPlan.allows(event, now, _last.get(event, -1)):
		return false
	var start: int = now
	if now < _busy_until:
		if event not in QUEUED_EVENTS:
			return false
		start = _busy_until + QUEUE_GAP_MSEC
	_last[event] = now
	_schedule(pattern, start)
	if event != HapticsPlan.EVENT_COLLECT:
		_busy_until = start + HapticsPlan.length_msec(pattern)
	step()
	return true


## Plays the pulse pattern once at the current level, whatever played before
## (the Test button). False when the setting is off or nothing can vibrate.
func play_test() -> bool:
	var pattern: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, level())
	if pattern.is_empty() or not can_vibrate():
		return false
	_queue.clear()
	var now: int = _now()
	_schedule(pattern, now)
	_busy_until = now + HapticsPlan.length_msec(pattern)
	step()
	return true


## Plays every queued pulse whose time has come. With the setting off the
## queue is dropped.
func step() -> void:
	if not _queue.is_empty() and level() == HapticsPlan.LEVEL_OFF:
		_queue.clear()
	var now: int = _now()
	while not _queue.is_empty() and int(_queue[0]["at"]) <= now:
		var entry: Dictionary = _queue.pop_front()
		_play(entry["pattern"])
	set_process(not _queue.is_empty())


## Number of pulses still waiting (tests).
func queued_count() -> int:
	return _queue.size()


func _schedule(pattern: Dictionary, start: int) -> void:
	var pulses: int = maxi(int(pattern.get("pulses", 1)), 1)
	var stride: int = roundi((float(pattern.get("seconds", 0.0)) + float(pattern.get("gap_seconds", 0.0))) * 1000.0)
	for i: int in pulses:
		_queue.append({"at": start + i * stride, "pattern": pattern})
	_queue.sort_custom(_earlier)


static func _earlier(a: Dictionary, b: Dictionary) -> bool:
	return int(a["at"]) < int(b["at"])


func _play(pattern: Dictionary) -> void:
	if platform == null:
		return
	var ms: int = int(pattern.get("handheld_ms", 0))
	if ms > 0 and platform.can_handheld():
		platform.vibrate_handheld(ms, float(pattern.get("handheld_amplitude", HapticsPlan.HANDHELD_AMPLITUDE)))
	var weak: float = float(pattern.get("weak", 0.0))
	var strong: float = float(pattern.get("strong", 0.0))
	var seconds: float = float(pattern.get("seconds", 0.0))
	if seconds > 0.0 and (weak > 0.0 or strong > 0.0):
		platform.vibrate_joypads(weak, strong, seconds)


func _now() -> int:
	if clock.is_valid():
		return int(clock.call())
	return Time.get_ticks_msec()


func _connect(events: Node, signal_name: StringName, handler: Callable) -> void:
	if events.has_signal(signal_name) and not events.is_connected(signal_name, handler):
		events.connect(signal_name, handler)


func _on_pulse_started(_turn: int) -> void:
	notify(HapticsPlan.EVENT_PULSE)


func _on_wave_rewound(_turn: int, _to_first: bool) -> void:
	notify(HapticsPlan.EVENT_REWIND)


func _on_cascade_event(event: Dictionary) -> void:
	if event.get("skipped", false) == true:
		return
	match StringName(str(event.get("t", ""))):
		&"collect":
			notify(HapticsPlan.EVENT_COLLECT)
		&"combo":
			notify(HapticsPlan.EVENT_COMBO)
		&"lost":
			notify(HapticsPlan.EVENT_LOST)


func _on_turn_finished(result: RefCounted) -> void:
	if result == null or result.get(&"perfect") != true:
		return
	# A perfect last wave of a level that is lost must stay quiet.
	var outcome: Variant = result.get(&"outcome")
	var ended: StringName = StringName(str(outcome)) if (outcome is String or outcome is StringName) else &""
	if ended == &"" or ended == &"win":
		notify(HapticsPlan.EVENT_PERFECT_TURN)


func _on_level_finished(summary: Dictionary) -> void:
	match StringName(str(summary.get("outcome", ""))):
		&"win":
			notify(HapticsPlan.EVENT_LEVEL_WON)
		&"overload":
			notify(HapticsPlan.EVENT_OVERLOAD)
		&"stasis":
			notify(HapticsPlan.EVENT_STASIS)
		_:
			notify(HapticsPlan.EVENT_LEVEL_LOST)


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	availability_changed.emit()
