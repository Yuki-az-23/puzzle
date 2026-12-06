extends "res://tests/test_base.gd"
## The vibration driver (src/systems/haptics.gd, spec 15.18) with recorded
## platform calls, and the SettingsManager.haptics setting. Nothing vibrates:
## the driver's `platform` is a recorder, its `clock` a number the test moves.

const Haptics := preload("res://src/systems/haptics.gd")
const HapticsPlan := preload("res://src/systems/haptics_plan.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const TEST_PATH: String = "user://test_haptics_settings.cfg"


## Records what the driver asks for. `handheld` and `pads` say what exists.
class Recorder:
	extends Haptics.Platform
	var handheld: bool = true
	var pads: Array[int] = [0, 3]
	var calls: Array[Array] = []
	## The amplitude of each "handheld" call, in order.
	var amplitudes: Array[float] = []

	func is_web() -> bool:
		return false

	func can_handheld() -> bool:
		return handheld

	func joypads() -> Array[int]:
		return pads

	func vibrate_handheld(ms: int, amplitude: float) -> void:
		calls.append(["handheld", ms])
		amplitudes.append(amplitude)

	func start_joy(device: int, weak: float, strong: float, seconds: float) -> void:
		calls.append(["joy", device, weak, strong, seconds])

	func count(kind: String) -> int:
		var total: int = 0
		for entry: Array in calls:
			if entry[0] == kind:
				total += 1
		return total


## The real platform, told that it runs on the web. In this (desktop) test
## run the page's `navigator` does not exist: the missing-API case.
class FakeWeb:
	extends Haptics.Platform

	func is_web() -> bool:
		return true

	func joypads() -> Array[int]:
		return [0]


## A phone's browser: the real web path of Platform.vibrate_handheld(), with
## the page replaced by a list. `has_vibrate` says whether the page has
## navigator.vibrate; the answer comes back as the web gives it, the int 1
## or 0 and never a bool. Nothing reaches a page and nothing vibrates.
class WebPhone:
	extends Haptics.Platform
	var has_vibrate: bool = true
	var touch: bool = true
	## The primary pointer is coarse (a finger): false on a touch laptop.
	var coarse: bool = true
	var pads: Array[int] = []
	## Every script the driver ran in the "page", in order.
	var scripts: Array[String] = []

	func is_web() -> bool:
		return true

	func has_web_interface() -> bool:
		return true

	func web_eval(code: String) -> Variant:
		scripts.append(code)
		if code == Haptics.Platform.WEB_COARSE_POINTER:
			return 1 if coarse else 0
		return 1 if has_vibrate else 0

	## How many times the page ran `code`.
	func asked(code: String) -> int:
		return scripts.count(code)

	## The real can_handheld() and web_without_vibrate() run on this answer.
	func has_touch() -> bool:
		return touch

	func joypads() -> Array[int]:
		return pads

	## The lengths asked of navigator.vibrate, in order.
	func vibrate_lengths() -> Array[int]:
		var out: Array[int] = []
		var mark: String = "navigator.vibrate("
		for code: String in scripts:
			var at: int = code.find(mark)
			if at >= 0:
				at += mark.length()
				out.append(int(code.substr(at, code.find(")", at) - at)))
		return out


class FakeResult:
	extends RefCounted
	var perfect: bool = false
	var outcome: StringName = &""


var _now: int = 1000
var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


func _clock() -> int:
	return _now


func _driver(level: StringName = HapticsPlan.LEVEL_SOFT) -> Haptics:
	var driver: Haptics = Haptics.new()
	driver.platform = Recorder.new()
	driver.clock = _clock
	driver.forced_level = level
	_nodes.append(driver)
	return driver


func _recorder(driver: Haptics) -> Recorder:
	return driver.platform as Recorder


func _collect() -> Dictionary:
	return {"t": &"collect", "id": 1, "pos": Vector2i.ZERO, "points": 10}


func _settings() -> SettingsScript:
	var settings: SettingsScript = SettingsScript.new()
	settings.settings_path = TEST_PATH
	settings.load_from_disk()
	_nodes.append(settings)
	return settings


func test_pulse_reaches_the_phone_and_every_controller() -> void:
	var driver: Haptics = _driver()
	assert_true(driver.can_vibrate())
	driver._on_pulse_started(0)
	var calls: Array[Array] = _recorder(driver).calls
	assert_eq(calls.size(), 3, "one handheld call and one per controller")
	assert_eq(calls[0], ["handheld", 25])
	assert_eq(calls[1][0], "joy")
	assert_eq(int(calls[1][1]), 0)
	assert_eq(int(calls[2][1]), 3, "the second controller, by its device id")
	assert_near(float(calls[1][2]), 0.25)
	assert_near(float(calls[1][3]), 0.0)
	assert_near(float(calls[1][4]), 0.08)


func test_off_makes_no_calls() -> void:
	var driver: Haptics = _driver(HapticsPlan.LEVEL_OFF)
	driver._on_pulse_started(0)
	driver._on_cascade_event(_collect())
	driver._on_cascade_event({"t": &"combo", "id": &"perfect_loop"})
	var result: FakeResult = FakeResult.new()
	result.perfect = true
	driver._on_turn_finished(result)
	driver._on_level_finished({"outcome": &"win"})
	assert_false(driver.play_test(), "the Test button plays nothing when vibration is off")
	_now += 2000
	driver.step()
	assert_true(_recorder(driver).calls.is_empty(), "off: no platform call at all")
	assert_eq(driver.queued_count(), 0)


func test_a_burst_of_collected_particles_is_rate_limited() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).pads = []
	# 100 particles, one every 10 ms: a full second of collections.
	for i: int in 100:
		driver._on_cascade_event(_collect())
		_now += 10
	var calls: Array[Array] = _recorder(driver).calls
	assert_eq(calls.size(), 9, "at most one tick per 120 ms")
	for entry: Array in calls:
		assert_eq(entry, ["handheld", 10])


func test_collections_at_the_same_instant_give_one_tick() -> void:
	# Reduced motion replays a whole turn in one frame.
	var driver: Haptics = _driver()
	for i: int in 30:
		driver._on_cascade_event(_collect())
	assert_eq(_recorder(driver).count("handheld"), 1)
	assert_eq(_recorder(driver).count("joy"), 2, "one tick on each of the two controllers")


## Audit A4: the burst a skip emits in one frame ("skipped": true on each
## event) gives no tick and no combo pulse; unmarked events still do.
func test_a_skipped_burst_makes_no_calls() -> void:
	var driver: Haptics = _driver(HapticsPlan.LEVEL_STRONG)
	driver._on_cascade_event(_collect().merged({"skipped": true}))
	driver._on_cascade_event({"t": &"combo", "name": &"perfect_loop", "skipped": true})
	assert_eq(_recorder(driver).calls.size(), 0, "a skipped burst vibrates nothing")
	driver._on_cascade_event(_collect())
	assert_true(_recorder(driver).count("handheld") == 1, "an unmarked collect still ticks")


func test_a_lost_level_makes_no_calls() -> void:
	var driver: Haptics = _driver(HapticsPlan.LEVEL_STRONG)
	driver._on_cascade_event({"t": &"lost", "id": 4, "pos": Vector2i.ZERO, "reason": &"exit"})
	for outcome: Variant in [&"incomplete", "incomplete", &"overload", "stasis", &"", null]:
		_now += 1000
		driver._on_level_finished({"outcome": outcome})
	driver._on_level_finished({})
	var result: FakeResult = FakeResult.new()
	driver._on_turn_finished(result)
	driver._on_turn_finished(null)
	_now += 1000
	driver.step()
	assert_true(_recorder(driver).calls.is_empty(), "a loss never vibrates")


func test_a_perfect_last_wave_of_a_lost_level_makes_no_calls() -> void:
	for outcome: StringName in [&"incomplete", &"overload", &"stasis"]:
		var driver: Haptics = _driver(HapticsPlan.LEVEL_STRONG)
		var result: FakeResult = FakeResult.new()
		result.perfect = true
		result.outcome = outcome
		driver._on_turn_finished(result)
		assert_true(_recorder(driver).calls.is_empty(), "%s: no call" % outcome)
		assert_eq(driver.queued_count(), 0, "%s: nothing queued" % outcome)
		_now += 1000
		driver.step()
		assert_true(_recorder(driver).calls.is_empty(), "%s: no call later either" % outcome)


func test_a_perfect_last_wave_of_a_won_level_still_plays() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).pads = []
	var result: FakeResult = FakeResult.new()
	result.perfect = true
	result.outcome = &"win"
	driver._on_turn_finished(result)
	assert_eq(_recorder(driver).count("handheld"), 1)
	assert_eq(driver.queued_count(), 1)


func test_the_phone_gets_the_plan_s_amplitude_not_the_device_default() -> void:
	var soft: Haptics = _driver()
	soft._on_pulse_started(0)
	assert_eq(_recorder(soft).amplitudes.size(), 1)
	assert_near(_recorder(soft).amplitudes[0], 0.35)
	var strong: Haptics = _driver(HapticsPlan.LEVEL_STRONG)
	strong._on_level_finished({"outcome": &"win"})
	assert_eq(_recorder(strong).amplitudes.size(), 1)
	assert_near(_recorder(strong).amplitudes[0], 0.525)
	assert_true(_recorder(strong).amplitudes[0] <= HapticsPlan.MAX_HANDHELD_AMPLITUDE)


func test_a_won_level_gives_one_warm_pulse() -> void:
	var driver: Haptics = _driver()
	driver._on_level_finished({"outcome": "win"})
	var calls: Array[Array] = _recorder(driver).calls
	assert_eq(calls.size(), 3)
	assert_eq(calls[0], ["handheld", 40])
	assert_true(float(calls[1][3]) > 0.0, "the heavy motor joins in")
	assert_true(float(calls[1][4]) <= 0.25)


func test_a_perfect_turn_is_two_pulses_with_a_gap() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).pads = []
	var result: FakeResult = FakeResult.new()
	result.perfect = true
	driver._on_turn_finished(result)
	assert_eq(_recorder(driver).count("handheld"), 1, "the first pulse at once")
	assert_eq(driver.queued_count(), 1, "the second one waits")
	assert_true(driver.is_processing(), "the driver processes while a pulse waits")
	_now += 100
	driver.step()
	assert_eq(_recorder(driver).count("handheld"), 1, "not during the gap")
	_now += 70
	driver.step()
	assert_eq(_recorder(driver).count("handheld"), 2)
	assert_eq(driver.queued_count(), 0)
	assert_false(driver.is_processing())


func test_a_tick_never_cuts_a_longer_pattern_and_the_win_waits_its_turn() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).pads = []
	driver._on_pulse_started(0)
	driver._on_cascade_event(_collect())
	driver._on_cascade_event({"t": &"combo"})
	assert_eq(_recorder(driver).count("handheld"), 1, "while the pulse plays, ticks and combos are dropped")
	driver._on_level_finished({"outcome": &"win"})
	assert_eq(_recorder(driver).count("handheld"), 1, "the win pulse waits for the pulse to end")
	assert_eq(driver.queued_count(), 1)
	_now += 80 + Haptics.QUEUE_GAP_MSEC
	driver.step()
	assert_eq(_recorder(driver).calls[1], ["handheld", 40])


func test_combos_are_rate_limited() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).pads = []
	driver._on_cascade_event({"t": &"combo"})
	_now += 200
	driver._on_cascade_event({"t": &"combo"})
	assert_eq(_recorder(driver).count("handheld"), 1)
	_now += 100
	driver._on_cascade_event({"t": &"combo"})
	assert_eq(_recorder(driver).count("handheld"), 2)
	assert_eq(_recorder(driver).calls[0], ["handheld", 35])


func test_nothing_to_vibrate_means_no_calls() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).handheld = false
	_recorder(driver).pads = []
	assert_false(driver.can_vibrate())
	assert_false(driver.notify(HapticsPlan.EVENT_PULSE))
	assert_false(driver.play_test())
	assert_true(_recorder(driver).calls.is_empty())


func test_a_controller_alone_gets_no_handheld_call() -> void:
	var driver: Haptics = _driver()
	_recorder(driver).handheld = false
	_recorder(driver).pads = [2]
	assert_true(driver.play_test())
	assert_eq(_recorder(driver).count("handheld"), 0)
	assert_eq(_recorder(driver).count("joy"), 1)


func test_the_test_button_ignores_the_rate_limit_and_follows_the_level() -> void:
	var driver: Haptics = _driver(HapticsPlan.LEVEL_STRONG)
	_recorder(driver).pads = []
	assert_true(driver.play_test())
	assert_true(driver.play_test(), "pressed again at once: plays again")
	var calls: Array[Array] = _recorder(driver).calls
	assert_eq(calls.size(), 2)
	assert_eq(calls[0], ["handheld", 38], "the pulse at the Strong level")


func test_a_missing_web_api_does_not_error() -> void:
	# The base runner fails this test if the engine logs any error.
	var driver: Haptics = Haptics.new()
	_nodes.append(driver)
	var web: FakeWeb = FakeWeb.new()
	driver.platform = web
	driver.clock = _clock
	driver.forced_level = HapticsPlan.LEVEL_STRONG
	assert_false(web.has_web_interface(), "no page, no navigator")
	assert_null(web.web_eval("navigator.vibrate(10)"))
	assert_false(web.can_handheld(), "without navigator.vibrate the device does not count as vibrating")
	web.vibrate_handheld(20, 0.35)
	web.vibrate_joypads(0.2, 0.1, 0.05)
	assert_true(driver.notify(HapticsPlan.EVENT_PULSE), "a controller is connected, so the pattern is played")
	driver._on_level_finished({"outcome": &"win"})
	_now += 1000
	driver.step()
	assert_eq(driver.queued_count(), 0)


func _web_driver(level: StringName, web: WebPhone) -> Haptics:
	var driver: Haptics = Haptics.new()
	driver.platform = web
	driver.clock = _clock
	driver.forced_level = level
	_nodes.append(driver)
	return driver


## The Android chain, by a recorded page (no real device): a game event
## reaches navigator.vibrate with the longer web length (spec 15.18 as
## amended 2026-12-03), not the native 10-60 ms.
func test_the_web_asks_for_the_longer_lengths() -> void:
	var web: WebPhone = WebPhone.new()
	var driver: Haptics = _web_driver(HapticsPlan.LEVEL_SOFT, web)
	assert_true(driver.can_vibrate(), "a touch browser with navigator.vibrate")
	assert_false(driver.browser_cannot_vibrate())
	driver._on_pulse_started(0)
	_now += 200
	driver._on_cascade_event(_collect())
	_now += 200
	driver._on_cascade_event({"t": &"combo"})
	_now += 400
	driver._on_wave_rewound(0, false)
	_now += 400
	driver._on_level_finished({"outcome": &"win"})
	assert_eq(web.vibrate_lengths(), [50, 30, 70, 40, 80] as Array[int], "pulse, collect, combo, rewind, win at Soft")
	assert_true(web.scripts.has(Haptics.Platform.WEB_VIBRATE % 50), "the guarded script, filled with the web length")


func test_the_web_lengths_at_strong_stop_at_the_web_cap() -> void:
	var web: WebPhone = WebPhone.new()
	var driver: Haptics = _web_driver(HapticsPlan.LEVEL_STRONG, web)
	assert_true(driver.play_test())
	_now += 400
	driver._on_level_finished({"outcome": &"win"})
	_now += 400
	var perfect: FakeResult = FakeResult.new()
	perfect.perfect = true
	driver._on_turn_finished(perfect)
	_now += 1000
	driver.step()
	assert_eq(web.vibrate_lengths(), [76, 120, 76, 76] as Array[int], "Test, win, the two pulses of a perfect turn")
	for ms: int in web.vibrate_lengths():
		assert_true(ms >= HapticsPlan.MIN_WEB_MS and ms <= HapticsPlan.MAX_WEB_MS)


func test_the_web_keeps_the_rate_limit_and_the_quiet_events() -> void:
	var web: WebPhone = WebPhone.new()
	var driver: Haptics = _web_driver(HapticsPlan.LEVEL_STRONG, web)
	for i: int in 10:
		driver._on_cascade_event(_collect())
		_now += 30
	assert_eq(web.vibrate_lengths(), [30, 30, 30] as Array[int], "0, 120 and 240 ms: one tick per 120 ms")
	_now += 1000
	web.scripts.clear()
	driver._on_cascade_event({"t": &"lost"})
	driver._on_level_finished({"outcome": &"overload"})
	driver._on_level_finished({"outcome": &"stasis"})
	driver._on_level_finished({"outcome": &"incomplete"})
	assert_true(web.vibrate_lengths().is_empty(), "a bad result never vibrates on the web either")


func test_a_native_phone_keeps_the_plan_s_lengths() -> void:
	var driver: Haptics = _driver(HapticsPlan.LEVEL_SOFT)
	_recorder(driver).pads = []
	driver._on_pulse_started(0)
	assert_eq(_recorder(driver).calls, [["handheld", 25]] as Array[Array], "the web lengths are the browser's only")
	# The real native branch never goes through web_ms: checked in the source,
	# because calling it would vibrate a real device.
	var source: String = FileAccess.get_file_as_string("res://src/systems/haptics.gd")
	assert_true(source.contains("web_eval(WEB_VIBRATE % HapticsPlan.web_ms(ms))"))
	assert_true(source.contains("Input.vibrate_handheld(ms, clampf(amplitude, 0.0, 1.0))"))


## iPhone and iPad: no browser there has navigator.vibrate.
func test_a_browser_without_vibrate_sends_nothing_and_says_so() -> void:
	var web: WebPhone = WebPhone.new()
	web.has_vibrate = false
	var driver: Haptics = _web_driver(HapticsPlan.LEVEL_STRONG, web)
	assert_false(driver.can_vibrate())
	assert_true(driver.browser_cannot_vibrate())
	assert_false(driver.notify(HapticsPlan.EVENT_PULSE))
	assert_false(driver.play_test())
	assert_true(web.vibrate_lengths().is_empty(), "no navigator.vibrate call at all")
	assert_eq(web.asked(Haptics.Platform.WEB_CAN_VIBRATE), 1, "the page is asked once for navigator.vibrate")
	assert_eq(web.asked(Haptics.Platform.WEB_COARSE_POINTER), 1, "and once for the pointer")
	assert_eq(web.scripts.size(), 2, "and nothing else")
	# A controller can still rumble, so the device is not "cannot vibrate".
	web.pads = [0]
	assert_true(driver.can_vibrate())
	assert_false(driver.browser_cannot_vibrate())


func test_browser_cannot_vibrate_is_about_the_browser_only() -> void:
	var native: Haptics = _driver()
	_recorder(native).handheld = false
	_recorder(native).pads = []
	assert_false(native.can_vibrate())
	assert_false(native.browser_cannot_vibrate(), "a desktop build: not a browser")
	var web: WebPhone = WebPhone.new()
	web.touch = false
	var desktop: Haptics = _web_driver(HapticsPlan.LEVEL_SOFT, web)
	assert_false(desktop.can_vibrate(), "no touch screen: the body does not count")
	assert_false(desktop.browser_cannot_vibrate(), "the browser has navigator.vibrate")
	# A desktop browser without navigator.vibrate (Safari on a Mac) is no
	# phone: Settings keeps the usual help, which names the game controller.
	var mac: WebPhone = WebPhone.new()
	mac.touch = false
	mac.has_vibrate = false
	var mac_driver: Haptics = _web_driver(HapticsPlan.LEVEL_SOFT, mac)
	assert_false(mac_driver.can_vibrate())
	assert_false(mac_driver.browser_cannot_vibrate(), "no touch screen: not a phone or tablet")
	assert_true(mac.vibrate_lengths().is_empty())
	desktop.platform = null
	assert_false(desktop.browser_cannot_vibrate())


## Audit A5: a touch laptop or a Chromebook in a desktop browser has a touch
## screen and navigator.vibrate, but its body cannot vibrate. A web device
## counts only with a coarse primary pointer (matchMedia "(pointer: coarse)",
## the query KeyHints uses too), asked once; Test then says nothing was
## sent, and Settings keeps the usual help (it is no phone).
func test_a_touch_laptop_is_not_a_phone() -> void:
	var web: WebPhone = WebPhone.new()
	web.coarse = false
	var driver: Haptics = _web_driver(HapticsPlan.LEVEL_STRONG, web)
	assert_false(driver.can_vibrate(), "touch screen and navigator.vibrate, but a fine pointer")
	assert_false(driver.play_test(), "Test sends nothing")
	assert_false(driver.notify(HapticsPlan.EVENT_PULSE))
	assert_true(web.vibrate_lengths().is_empty(), "no navigator.vibrate call")
	assert_false(driver.browser_cannot_vibrate(), "not a phone: no 'this browser cannot vibrate'")
	web.has_vibrate = false
	var mac_touch: Haptics = _web_driver(HapticsPlan.LEVEL_SOFT, web)
	assert_false(mac_touch.browser_cannot_vibrate(), "a fine pointer without navigator.vibrate is still no phone")
	assert_eq(web.asked(Haptics.Platform.WEB_COARSE_POINTER), 1, "the pointer is asked once")
	# A phone with a finger and navigator.vibrate still vibrates.
	var phone: WebPhone = WebPhone.new()
	var phone_driver: Haptics = _web_driver(HapticsPlan.LEVEL_SOFT, phone)
	assert_true(phone_driver.can_vibrate())
	assert_true(phone_driver.play_test())
	assert_eq(phone.vibrate_lengths().size(), 1)


## Counts how often the page's navigator interface is looked up.
class CountingWeb:
	extends Haptics.Platform
	var lookups: int = 0

	func is_web() -> bool:
		return true

	func lookup_web_interface() -> bool:
		lookups += 1
		return false


## Audit A7b: the navigator interface is looked up once, not on every eval.
func test_the_web_interface_is_looked_up_once() -> void:
	var web: CountingWeb = CountingWeb.new()
	for i: int in 5:
		assert_null(web.web_eval("1"))
	assert_false(web.has_web_interface())
	assert_eq(web.lookups, 1, "one lookup for six questions")


func test_the_web_scripts_are_guarded() -> void:
	for code: String in [Haptics.Platform.WEB_RUMBLE, Haptics.Platform.WEB_VIBRATE]:
		assert_true(code.contains("try{"), "wrapped in try/catch")
		assert_true(code.contains("typeof navigator"), "checks that navigator exists")
	assert_true(Haptics.Platform.WEB_VIBRATE.contains("typeof navigator.vibrate==='function'"))
	assert_true(Haptics.Platform.WEB_RUMBLE.contains("p.vibrationActuator&&typeof p.vibrationActuator.playEffect==='function'"))
	assert_true(Haptics.Platform.WEB_RUMBLE.contains("'dual-rumble'"))
	# The format arguments fit: length, weak, strong, then the Firefox pulse.
	var filled: String = Haptics.Platform.WEB_RUMBLE % [80, 0.25, 0.0, 0.25, 80]
	assert_true(filled.contains("duration:80,weakMagnitude:0.25"), filled)
	assert_false(filled.contains("%"), "every placeholder is filled")


func test_without_settings_the_level_is_the_default() -> void:
	var driver: Haptics = Haptics.new()
	_nodes.append(driver)
	assert_eq(driver.level(), HapticsPlan.LEVEL_SOFT)
	driver.forced_level = &"nonsense"
	assert_eq(driver.level(), HapticsPlan.LEVEL_SOFT)
	assert_true(driver.is_in_group(Haptics.GROUP))


func test_setting_defaults_to_soft_and_is_stored() -> void:
	var settings: SettingsScript = _settings()
	assert_eq(settings.haptics, &"soft")
	var seen: Array = []
	settings.setting_changed.connect(func(key: StringName, value: Variant) -> void: seen.append([key, value]))
	settings.set_haptics(&"strong")
	assert_eq(settings.haptics, &"strong")
	assert_eq(seen, [[&"haptics", &"strong"]])
	settings.flush()
	var again: SettingsScript = _settings()
	assert_eq(again.haptics, &"strong", "read back from the file")
	again.set_haptics(&"off")
	again.flush()
	assert_eq(_settings().haptics, &"off")


func test_setting_refuses_an_unknown_level() -> void:
	var settings: SettingsScript = _settings()
	settings.set_haptics(&"earthquake")
	assert_eq(settings.haptics, &"soft", "unchanged (a warning, not an error)")


func test_setting_is_read_back_defensively() -> void:
	for text: String in ["haptics=\"earthquake\"", "haptics=3", "haptics=true", "haptics=[1, 2]"]:
		var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
		file.store_string("[accessibility]\n\n%s\n" % text)
		file.close()
		assert_eq(_settings().haptics, &"soft", "'%s' falls back to soft" % text)
	var good: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	good.store_string("[accessibility]\n\nhaptics=\"off\"\n")
	good.close()
	assert_eq(_settings().haptics, &"off")
