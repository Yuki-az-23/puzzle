extends Node
## WavePacer: the board's wave clock (spec 15.14). A child node of the game
## board ("WavePacer") that owns a WaveClock (src/systems/wave_clock.gd), moves
## it on every frame, and turns it into UI: the HUD's WaveIndicator and
## Pulse face (the countdown on the Pulse button, src/ui/pulse_face.gd),
## screen-reader announcements, the soft countdown tick and, on an
## auto-pulse level, the pulse itself. All of this is UI state: the simulation
## never sees the clock, and the times only travel in the board's resume
## state and the "timing" navigate param of &"level_complete".
##
##     const WavePacer := preload("res://src/main/wave_pacer.gd")
##     _pacer = WavePacer.new()
##     add_child(_pacer)
##     _pacer.attach(self, _hud.wave_indicator, _hud.pulse_face)
##     _pacer.level_loaded(session, level, resume.get("timing"))   # load_level()
##     _pacer.pulse_started()                    # start_pulse(), after resolve_pulse()
##     var spoken: String = _pacer.replay_finished()   # _finish_replay()
##     _pacer.summary() / _pacer.resume_data()   # navigate params / resume state
##     _pacer.stop()                             # _stop_everything()
##     _pacer.rewound(session)                   # the board rewound (spec 15.19)
##
## The host (the board) must have start_pulse() -> bool and is_dialog_open()
## -> bool; both are called dynamically (game_board.gd preloads this script,
## so it cannot preload the board back).
##
## THE CLOCK IS HELD (nothing counts) while hold_reason() is not &"":
##   &"hidden"   the board is not visible (another screen covers it)
##   &"paused"   the scene tree is paused
##   &"tutorial" the animated tutorial is open (the countdown never runs during it)
##   &"hint"     the hint panel is open, or a hint is visible (`hint_visible`
##               on the board or the HUD, a bool or a method, when the hint
##               UI exposes one)
##   &"dialog"   the intro or error panel is open
##   &"console"  the debug console is open (Main's debug_overlay)
##   &"language" the HUD's language popup is open (spec 15.22; the HUD's
##               `language_popup_open()`)
##   &"guide"    the countdown step (GameTypes.FIRST_COUNTDOWN_LEVEL, 14)
##               before its first placement: the host's guide_hold() is
##               true (spec 15.36, moved from level 1 by the first world
##               design Part A: on that level only, wave 1's countdown
##               starts at the first placement; until then the clock is
##               held and Pulse shows "‖" with the full time; never while
##               the player's timer setting is Off, which has no countdown)
##   &"follow"   the follow-me demo's animation is playing (levels 1-28 after
##               a try that was not won, spec 15.36 as amended 2026-12-11):
##               the host's follow_hold() is true. Asked after the guide,
##               so the countdown step keeps reporting &"guide" until its
##               first placement. Only the animation holds: while the player
##               repeats the moves the clock runs, and under reduced motion
##               there is no animation and so no hold. A host without
##               follow_hold() is never held by it.
##   &"away"     the game is away (is_away()): the application lost the
##               focus (NOTIFICATION_APPLICATION_FOCUS_OUT, alt-tab on a
##               desktop) or was paused (NOTIFICATION_APPLICATION_PAUSED, a
##               phone's app in the background), until any focus-in or
##               resume (APPLICATION_FOCUS_IN, WM_WINDOW_FOCUS_IN, RESUMED)
##               or any key, button or touch press (a press proves the
##               player is there, also where the page never reports its
##               focus back, e.g. inside another site's frame).
##               NOTIFICATION_WM_WINDOW_FOCUS_OUT alone does not mean away
##               off the web: the root window also gets it whenever one of
##               the game's own embedded popups (the HUD's language popup)
##               takes the focus. Not away at first; the headless display
##               server sends no application notification, so the --script
##               tests start and stay not away. On the web the canvas's blur
##               arrives as WM_WINDOW_FOCUS_OUT, also when the focus only
##               moved to an element of the page itself (godot-aria's
##               screen-reader mirror, the virtual keyboard's input) or to an
##               embedded popup, so there a focus-out holds only when the page
##               lost it too (`document.hasFocus()` false or
##               `document.hidden`, read through JavaScriptBridge and
##               WebValue.truthy()), and while away step() asks the page
##               again every AWAY_POLL_SEC, because the focus may come back
##               onto a page element and never to the canvas.
##   &"test"     hold_for_test is true
## Settings and Menu free the board, which stops everything; Settings carries
## the clock over in the resume state (WaveClock.restore()).
##
## AUTO-PULSE. With LevelData.auto_pulse_seconds > 0 and the player's
## "Auto-pulse timer" setting not Off, wave 1 counts down from its first
## unheld frame (no break; its start is announced then; the first countdown
## of a save adds "Settings can give more time." once, spec 15.36, and
## SaveManager.mark_timer_explained() remembers it) and every later wave
## starts with a short visible break (WaveClock.BREAK_SECONDS), then counts
## down. At 10 and 5 seconds it
## announces the time left, in the last 3 seconds it plays a soft tick
## (AudioManager "countdown_tick" when that sound exists, else a quieter,
## lower "ui_focus"), and at zero it calls host.start_pulse() exactly once.
## The player may pulse earlier; a pulse marks the clock, so it can never
## fire a second time in the same wave. A change of the setting applies at
## once (SettingsManager.setting_changed).
##
## A LONG FRAME never eats the countdown: the frame loop moves the clock
## through frame_step(), which takes at most MAX_FRAME_SEC of a frame. A
## hidden browser tab, a locked phone or an app in the background runs no
## frames at all, so its first frame back is one long delta; capped, the
## time away costs at most MAX_FRAME_SEC. (On the web a hidden tab usually
## blurs the canvas first, &"away"; the cap is the fallback when no blur
## arrives.) step()
## itself is not capped, so tests can move the clock by whole seconds.
##
## TESTS drive time with step(delta) (set_process(false) first if the frame
## loop must not add real time) and may change the level's Standard time
## with set_base_seconds(). `fired_count`, `tick_count` and `last_spoken`
## report what happened. `notification(...)` with the focus and pause
## notifications drives is_away(); `web_override` (static: 1 web, 0 not,
## -1 decide) and `page_focus_probe` (a Callable -> bool) stand in for the
## page on the web.

const WaveClock := preload("res://src/systems/wave_clock.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const PulseFace := preload("res://src/ui/pulse_face.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const I18n := preload("res://src/systems/i18n.gd")
const WebValue := preload("res://src/systems/web_value.gd")

const SETTING_KEY: StringName = &"auto_pulse_timer"
const TICK_SFX: StringName = &"countdown_tick"
const TICK_FALLBACK_SFX: StringName = &"ui_focus"

const HOLD_NONE: StringName = &""
const HOLD_HIDDEN: StringName = &"hidden"
const HOLD_PAUSED: StringName = &"paused"
const HOLD_TUTORIAL: StringName = &"tutorial"
const HOLD_DIALOG: StringName = &"dialog"
const HOLD_HINT: StringName = &"hint"
const HOLD_CONSOLE: StringName = &"console"
const HOLD_TEST: StringName = &"test"
const HOLD_LANGUAGE: StringName = &"language"
const HOLD_GUIDE: StringName = &"guide"
const HOLD_FOLLOW: StringName = &"follow"
const HOLD_AWAY: StringName = &"away"

## The most time one frame of the frame loop moves the clock (see A LONG
## FRAME in the header).
const MAX_FRAME_SEC: float = 0.25
## On the web, how often step() asks the page whether it has the focus again
## while the game is away.
const AWAY_POLL_SEC: float = 0.5

## Tests: 1 behaves as the web, 0 as not the web, -1 (the default) decides.
static var web_override: int = -1

var clock: WaveClock = WaveClock.new()
var indicator: WaveIndicator = null
var timer_view: PulseFace = null
## Holds the clock (tests).
var hold_for_test: bool = false
## Pulses the countdown fired (tests).
var fired_count: int = 0
## Ticks played or attempted in the last seconds (tests).
var tick_count: int = 0
## The last text this pacer announced (tests).
var last_spoken: String = ""
## Tests: answers whether the web page has the focus and is shown, instead
## of asking the page (an empty Callable asks the page).
var page_focus_probe: Callable = Callable()

var _host: Node = null
var _session: GameSession = null
var _level: LevelData = null
var _auto_firing: bool = false
var _stopped: bool = true
## say_start() was asked for while the clock was held.
var _start_due: bool = false
## Per-type totals of the wave being planned, for the spoken "Next: wave
## ..." line (the WaveIndicator's description speaks the wave per source).
var _types: Array[Dictionary] = []
var _settings_connected: bool = false
## The game is away (see &"away" in the header).
var _away: bool = false
## Seconds since the page was last asked (web, while away).
var _away_poll: float = 0.0


## Connects the pacer to its board and the two HUD views.
func attach(host: Node, p_indicator: WaveIndicator, p_timer: PulseFace) -> void:
	_host = host
	indicator = p_indicator
	timer_view = p_timer
	if timer_view != null:
		timer_view.clock = clock


func _ready() -> void:
	var settings: Node = _settings()
	if settings != null and settings.has_signal(&"setting_changed"):
		settings.connect(&"setting_changed", _on_setting_changed)
		_settings_connected = true


func _exit_tree() -> void:
	var settings: Node = _settings()
	if _settings_connected and settings != null and settings.is_connected(&"setting_changed", _on_setting_changed):
		settings.disconnect(&"setting_changed", _on_setting_changed)
	_settings_connected = false
	stop()


func _process(delta: float) -> void:
	frame_step(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_set_away(true)
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			# Off the web a window focus-out may be an embedded popup taking
			# the focus; on the web the focus may only have moved to another
			# element of the page (see &"away" in the header).
			if _is_web():
				_set_away(not _page_has_focus())
			elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
				_set_away(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_set_away(false)


## Any press ends away: the player is there (see &"away" in the header).
## The event is not consumed.
func _input(event: InputEvent) -> void:
	if _away and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton):
		_set_away(false)


## True while the game is away (the clock is held, &"away").
func is_away() -> bool:
	return _away


# ----------------------------------------------------------------------------
# Board hooks
# ----------------------------------------------------------------------------

## A level was loaded (or restarted, or resumed after Settings with `timing`
## from resume_data()).
func level_loaded(session: GameSession, level: LevelData, timing: Variant = null) -> void:
	_session = session
	_level = level
	fired_count = 0
	tick_count = 0
	_auto_firing = false
	_stopped = session == null
	var base: int = level.auto_pulse_seconds if level != null else 0
	clock.configure(session.turns_total if session != null else 0, base, timer_mode())
	if session != null:
		if timing is Dictionary:
			clock.restore(timing, session.turn_index)
		else:
			clock.begin_wave(session.turn_index)
	set_process(not _stopped)
	_refresh_views(true)


## The pulse of the current wave started (call after resolve_pulse()).
func pulse_started() -> void:
	if _stopped:
		return
	clock.mark_pulse(_auto_firing)
	_refresh_views(false)


## The replay of a wave ended. Starts the next wave (or ends the clock) and
## returns the sentence for the screen reader: this wave's time, then the
## next wave and its countdown. The board's banner has no times (phone audit
## 2026-12-22, G4); the result screen has them all (summary()).
func replay_finished() -> String:
	if _stopped or _session == null:
		return ""
	clock.mark_replay_done()
	var data: Dictionary = clock.summary()
	# A level with one wave tells no time (spec 15.41).
	var spoken: String = "" if clock.turns_total == 1 else WaveClock.spoken_wave(data)
	if _session.is_finished:
		clock.finish()
	else:
		clock.begin_wave(_session.turn_index)
		_types = _preview_types()
		var next: String = I18n.t("Next: wave %d of %d, %s.") % [clock.wave + 1, clock.turns_total, WaveIndicator.types_text(_types)]
		if clock.is_auto():
			# No "starts in": all this takes some twenty seconds to say.
			next += " " + I18n.t("Its countdown is %s long.") % WaveClock.spoken_time(clock.limit)
		spoken = (spoken + " " + next).strip_edges()
	_refresh_views(true)
	return spoken


## The board rewound to the planning of an earlier wave and now plays on
## `session`, a rebuilt GameSession (spec 15.19). The clock drops the times of
## the undone waves and starts the wave returned to as new: planning time 0
## and, on an auto-pulse level, the full countdown again, after the break from
## wave 2 on (WaveClock.rewind_to()).
func rewound(session: GameSession) -> void:
	_session = session
	_auto_firing = false
	_stopped = session == null
	if session != null:
		clock.rewind_to(session.turn_index)
		_types = _preview_types()
	set_process(not _stopped)
	_refresh_views(true)


## The timing of the level so far (WaveClock.summary()), for the result screen.
func summary() -> Dictionary:
	return clock.summary()


## True only inside the countdown's own start_pulse() call: the board asks it
## there to record who fired the pulse (spec 15.28, the action log's
## "pulse" {auto}).
func is_auto_firing() -> bool:
	return _auto_firing


## The clock for the board's resume state (WaveClock.to_data()).
func resume_data() -> Dictionary:
	return clock.to_data()


## Stops counting (the board is leaving the level or loading another one).
func stop() -> void:
	_stopped = true
	_auto_firing = false
	set_process(false)


# ----------------------------------------------------------------------------
# Time
# ----------------------------------------------------------------------------

## One frame of the frame loop: step() with at most MAX_FRAME_SEC (A LONG
## FRAME in the header). Returns step()'s events.
func frame_step(delta: float) -> Array[Dictionary]:
	return step(minf(delta, MAX_FRAME_SEC))


## Moves the clock on by `delta` seconds (tests call it directly; the frame
## loop through frame_step()) and acts on its events. Returns them.
func step(delta: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if _stopped or _session == null:
		return events
	if _away and _is_web():
		_away_poll += delta
		if _away_poll >= AWAY_POLL_SEC - 0.0001:
			_away_poll = 0.0
			if _page_has_focus():
				_set_away(false)
	_resync()
	if _start_due:
		say_start()
	events = clock.advance(delta, hold_reason() != HOLD_NONE)
	for event: Dictionary in events:
		_handle(event)
	_refresh_views(false)
	return events


## Says the countdown now, where one runs, as the player comes to a wave with no
## pulse before it: a level that opens (the goal and the cursor's place come
## after it, for behind them its number was some twenty seconds old when it was
## heard), a board that opens again and a rewind. Wave 1 is EVENT_START, else
## the first step would say it; a later wave has what is left of its own. While
## the clock is held (a hint is on screen again) it is said when that ends.
func say_start() -> void:
	_start_due = not _stopped and _session != null and hold_reason() != HOLD_NONE
	if _stopped or _session == null or _start_due:
		return
	for event: Dictionary in clock.begin_now():
		_handle(event)
	if clock.is_auto() and clock.phase == WaveClock.PHASE_BREAK:
		_speak(I18n.t("Auto-pulse in %s.") % WaveClock.spoken_time(float(clock.seconds_left())))


## Why the clock is held right now (HOLD_NONE when it runs).
func hold_reason() -> StringName:
	if hold_for_test:
		return HOLD_TEST
	if _away:
		return HOLD_AWAY
	if _host != null and _host.is_inside_tree():
		if _host is CanvasItem and not (_host as CanvasItem).is_visible_in_tree():
			return HOLD_HIDDEN
		if _host.get_tree().paused:
			return HOLD_PAUSED
	if _host != null:
		if _host.has_method(&"is_tutorial_open") and bool(_host.call(&"is_tutorial_open")):
			return HOLD_TUTORIAL
		if _host.has_method(&"is_dialog_open") and bool(_host.call(&"is_dialog_open")):
			return HOLD_HINT if _host.get(&"_dialog_mode") == &"hint" else HOLD_DIALOG
		if _flag(_host, &"hint_visible") or _hud_flag():
			return HOLD_HINT
		if _console_open():
			return HOLD_CONSOLE
		if _flag(_hud(), &"language_popup_open"):
			return HOLD_LANGUAGE
		if _host.has_method(&"guide_hold") and bool(_host.call(&"guide_hold")):
			return HOLD_GUIDE
		if _host.has_method(&"follow_hold") and bool(_host.call(&"follow_hold")):
			return HOLD_FOLLOW
	return HOLD_NONE


## The player's timer setting (WaveClock.TIMER_*).
func timer_mode() -> StringName:
	var settings: Node = _settings()
	if settings == null:
		return WaveClock.TIMER_STANDARD
	return WaveClock.clean_timer_mode(settings.get(&"auto_pulse_timer"))


## Changes the level's Standard planning time (tests, debug); 0 = none.
func set_base_seconds(seconds: int) -> void:
	clock.set_base_seconds(seconds)
	if clock.is_auto() and (clock.phase == WaveClock.PHASE_PLAN or clock.phase == WaveClock.PHASE_BREAK) and clock.countdown_elapsed <= 0.0 and clock.plan_elapsed <= 0.0:
		clock.begin_wave(clock.wave)
	_refresh_views(true)


## Applies a timer setting now (the settings signal calls it too).
func apply_timer_mode(mode: StringName) -> void:
	clock.set_timer_mode(mode)
	_refresh_views(true)


func _handle(event: Dictionary) -> void:
	var kind: StringName = event.get("kind", &"")
	var seconds: int = int(event.get("seconds", 0))
	match kind:
		WaveClock.EVENT_START:
			if clock.wave == 0:
				# A length, for as a caption it waits behind the level's name and
				# its cue; what is left only where a part of it has gone (a board
				# that opens again).
				var form: String = I18n.t("This wave's countdown is %s long. Pulse earlier when you are ready.") if float(seconds) >= clock.limit else I18n.t("Auto-pulse in %s. Pulse earlier when you are ready.")
				var text: String = form % WaveClock.spoken_time(float(seconds))
				var saves: Node = _autoload(&"SaveManager")
				if saves != null and saves.has_method(&"timer_explained") and not bool(saves.call(&"timer_explained")):
					text += " " + I18n.t("Settings can give more time.")
					saves.call(&"mark_timer_explained")
				_speak(text)
		WaveClock.EVENT_WARN:
			# As a caption it comes at once or not at all (SrAnnouncer).
			get_tree().call_group(&"sr_announcer", &"only_now")
			_speak(I18n.t("%s left before the auto-pulse.") % WaveClock.spoken_time(float(seconds)))
		WaveClock.EVENT_TICK:
			_tick(seconds)
		WaveClock.EVENT_FIRE:
			_fire()


func _fire() -> void:
	if _host == null or _session == null or _session.is_finished:
		return
	if not _host.has_method(&"start_pulse"):
		return
	_auto_firing = true
	var started: bool = bool(_host.call(&"start_pulse"))
	_auto_firing = false
	if started:
		fired_count += 1


func _tick(seconds: int) -> void:
	tick_count += 1
	var audio: Node = _autoload(&"AudioManager")
	if audio == null or not audio.has_method(&"play_pitched"):
		return
	var sfx: StringName = TICK_SFX
	var volume: float = 1.0
	var pitch: float = 1.0
	if not (audio.has_method(&"has_sfx") and bool(audio.call(&"has_sfx", TICK_SFX))):
		sfx = TICK_FALLBACK_SFX
		volume = 0.7
		# Lower for 3, higher for 1: the last second is the clearest.
		pitch = 0.7 + 0.1 * float(WaveClock.TICK_FROM - seconds)
	audio.call(&"play_pitched", sfx, pitch, volume)


## Follows outside changes of the session (debug turn skips, restarts).
func _resync() -> void:
	if _session.is_finished:
		if clock.phase != WaveClock.PHASE_ENDED and clock.phase != WaveClock.PHASE_REPLAY:
			clock.finish()
			_refresh_views(true)
		return
	var planning: bool = clock.phase == WaveClock.PHASE_PLAN or clock.phase == WaveClock.PHASE_BREAK or clock.phase == WaveClock.PHASE_IDLE
	if planning and _session.phase == GameSession.PHASE_PLAN and clock.wave != _session.turn_index:
		clock.begin_wave(_session.turn_index)
		_refresh_views(true)


func _set_away(value: bool) -> void:
	if value == _away:
		return
	_away = value
	_away_poll = 0.0
	if not _stopped and _session != null:
		# Hold (or free) the clock now, so Pulse shows "‖" at once.
		clock.advance(0.0, hold_reason() != HOLD_NONE)
		_refresh_views(false)


func _is_web() -> bool:
	if web_override >= 0:
		return web_override == 1
	return OS.has_feature("web")


## The web page has the focus and is shown (true off the web, or when the
## page cannot be asked).
func _page_has_focus() -> bool:
	if page_focus_probe.is_valid():
		return bool(page_focus_probe.call())
	if not OS.has_feature("web"):
		return true
	var answer: Variant = JavaScriptBridge.eval("document.hasFocus() && !document.hidden", true)
	if answer == null:
		return true
	return WebValue.truthy(answer)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == SETTING_KEY:
		apply_timer_mode(WaveClock.clean_timer_mode(value))


# ----------------------------------------------------------------------------
# Views
# ----------------------------------------------------------------------------

func _refresh_views(waves_changed: bool) -> void:
	if indicator != null and is_instance_valid(indicator):
		if waves_changed:
			indicator.set_waves(clock.wave, clock.turns_total, clock.phase == WaveClock.PHASE_REPLAY, clock.phase == WaveClock.PHASE_ENDED)
		elif indicator.replaying != (clock.phase == WaveClock.PHASE_REPLAY):
			indicator.set_waves(clock.wave, clock.turns_total, clock.phase == WaveClock.PHASE_REPLAY, clock.phase == WaveClock.PHASE_ENDED)
		indicator.extra_speech = speech_text()
	if timer_view != null and is_instance_valid(timer_view):
		timer_view.clock = clock
		timer_view.refresh()


## The timer as a sentence, whole seconds only (it is part of the wave
## indicator's accessible text, which changes at most once a second). Both
## times of the try are WaveClock's THE TIMES AS SHOWN: the planning time is
## the number this wave's row will have when it is pulsed now
## (shown_plan()), and at the end the total is the real time of the try in
## whole seconds, the sum of the waves as each was spoken (shown_total()).
func speech_text() -> String:
	match clock.phase:
		WaveClock.PHASE_ENDED:
			return I18n.t("Total time %s.") % WaveClock.spoken_time(float(clock.shown_total()))
		WaveClock.PHASE_REPLAY:
			return I18n.t("Replay running.")
	# Not plan_elapsed rounded down by itself: after the pulse the wave's
	# line could name a second more.
	var text: String = I18n.t("Planning time %s.") % WaveClock.spoken_time(float(clock.shown_plan()))
	if clock.is_auto():
		if clock.phase == WaveClock.PHASE_BREAK:
			text += " " + I18n.t("The countdown starts in %s.") % WaveClock.spoken_time(float(maxi(1, clock.break_seconds_left())))
		else:
			text += " " + I18n.t("Auto-pulse in %s.") % WaveClock.spoken_time(float(clock.seconds_left()))
	if clock.held:
		text += " " + I18n.t("Paused.")
	return text


func _preview_types() -> Array[Dictionary]:
	if _session == null or _session.is_finished:
		return []
	return WaveIndicator.preview_types(_session.get_wave_preview())


func _speak(text: String) -> void:
	last_spoken = text
	var events: Node = _autoload(&"GameEvents")
	if events != null and events.has_signal(&"announce"):
		events.emit_signal(&"announce", text)


# ----------------------------------------------------------------------------
# Lookups (the autoloads are found in the tree, as everywhere in the game)
# ----------------------------------------------------------------------------

func _autoload(autoload_name: StringName) -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(NodePath(String(autoload_name)))


func _settings() -> Node:
	return _autoload(&"SettingsManager")


static func _flag(node: Object, property: StringName) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var value: Variant = node.get(property)
	if value is bool:
		return value
	if value is Callable:
		return bool((value as Callable).call())
	if node.has_method(property):
		return bool(node.call(property))
	return false


func _hud_flag() -> bool:
	return _flag(_hud(), &"hint_visible")


## The HUD that holds the wave indicator (null without one).
func _hud() -> Node:
	if indicator == null or not is_instance_valid(indicator):
		return null
	var hud: Node = indicator.get_parent()
	while hud != null and not hud.has_signal(&"pulse_pressed"):
		hud = hud.get_parent()
	return hud


func _console_open() -> bool:
	if _host == null or _host.get_parent() == null:
		return false
	var overlay: Variant = _host.get_parent().get(&"debug_overlay")
	if overlay is Object and is_instance_valid(overlay) and (overlay as Object).has_method(&"is_console_open"):
		return bool((overlay as Object).call(&"is_console_open"))
	return false
