extends SceneTree
## Headless smoke test of the wave indicator, the wave timing and the
## auto-pulse countdown (spec 15.14).
##
##   godot --headless --path . --script res://tests/ui/test_wave_timing_smoke.gd
##
## Part 1, every level: the HUD has a WaveIndicator ("NEXT WAVE 1 of M", one
## pip per wave, "THIS WAVE" during the replay) which also speaks the
## per-source wave, and the countdown on Pulse (PulseFace, shown on every
## level from the countdown step, GameTypes.FIRST_COUNTDOWN_LEVEL (14),
## spec 15.36 as moved by the first world Part A; levels 1-13 have no
## countdown); playing the
## stored solution moves the indicator wave by wave, the wave's announcement
## carries its time and the turn banner does not (phone audit G4: it has the
## score and "PERFECT WAVE"), and the &"level_complete" navigation
## carries a "timing" summary with one record per wave. A try that ends in
## wave 2 of 4 (level 35, chaos forced past Overlord) keeps that wave on the
## indicator, with a pip of its own (fault M18).
## Part 2, the timing metric on level 60: planning and replay time, held while
## the hint, the tutorial or a test hold is up, the resume state, and the
## free of the pacer with the board.
## A sum adds up (_test_sums(); alone with -- --sums): level 11 played with
## 17.6 s of planning and 1.7 s of replay, then 17.9 s and 1.9 s. What is
## heard after each wave, the readout's "Planning time" before each pulse and
## its "Total time" at the end, and the result screen's rows, shown and
## spoken, are sums of the whole seconds beside them, and the total is the
## real time of the try in whole seconds (17 + 2 = 19, 18 + 2 = 20, 39;
## never 36), while the "timing" of level_finished, the navigation and the
## play report keep the real times (35.5 + 3.6 = 39.1).
## Part 1 also checks that every level from 14 on counts down to an
## auto-pulse and 1-13 do not (spec 15.36, Task 28; first world Part A).
## Part 3, auto-pulse, injected into level 60's loaded LevelData with a short
## time (AUTO_SECONDS) so every mark is reached quickly: the Pulse face
## (spec 15.34 / 15.36, Part D) keeps Pulse's width and accessible
## name, shows the full time in the break, the time, "0:10!" and its
## warning shape in the last 10 s, "‖" while the hint holds the clock and
## "Skip" with no time in the replay; the 10 / 5 second announcements, the
## ticks, the pulse at zero exactly once, a pulse at the last moment, an early
## pulse, the holds (hint, tutorial, the HUD language popup, debug console
## inside Main), every timer setting including Off (no time on Pulse), and
## reduced motion (the line steps in whole seconds). Then level 60 (90 s)
## at 1280x720 and 960x540, plain, with reduced motion, with high contrast
## and with both: the seconds are drawn on Pulse (PulseFace's draw_log test
## hook), the line under them inside Pulse, its look from
## LookLevel.pulse_line(), and in high contrast a 2 px line.control outline
## round the track; at font scale 2.0 everything drawn stays inside Pulse.
## Part 3 also plays the countdown step, level 14, as shipped (60 s, spec
## 15.36, Task 29; first world Part A): the countdown on Pulse, the pulse at
## 0:00, the Settings sentence in the wave start announcement on the first
## countdown of a save only (SaveManager "timer/explained"), and Off (Pulse
## shows its word only, HudReveal hides the countdown, nothing fires); its
## wave 1 clock waits for the first placement (the guide hold,
## _test_guide_hold(), also after a Settings visit that turns the timer from
## Off to Standard). Then level 29 with the countdown reaching
## 0:00 mid-drag, mid-hold and with a HUD button focused: one pulse,
## the operator on its old cell or its drop cell, no refusal in the log.
## Follow me (spec 15.30 / 15.36 as amended 2026-12-11, _test_follow_hold()):
## on level 16 after one try that was not won the clock is held
## (WavePacer.HOLD_FOLLOW) exactly while the board's demo animation plays,
## however long the pacer is stepped meanwhile; after it the usual 60 s run
## and the pulse fires once. Under reduced motion there is no animation and
## so no hold.
## Part 4, the shell: the "Auto-pulse timer" setting round trip through a
## scratch settings file and the settings screen, and the result screen's
## time rows (WaveTimes), also through Main (game -> Settings -> game ->
## level complete).
##
## Time is driven through WavePacer.step(delta) with the pacer's own frame
## loop turned off, never by waiting real seconds.
## A check also fails when the engine logs an error. Exit code = number of
## failed checks (max 100). Progress and settings go to scratch files; the
## player's files are never written.

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const WavePacer := preload("res://src/main/wave_pacer.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const GameBoardScript := preload("res://src/main/game_board.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const PulseFace := preload("res://src/ui/pulse_face.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const PlayReport := preload("res://src/systems/play_report.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const MAIN_SCENE: String = "res://src/main/main.tscn"
const SETTINGS_SCENE: String = "res://src/ui/accessibility_settings.tscn"
const COMPLETE_SCENE: String = "res://src/menus/level_complete.tscn"
const SCRATCH_SAVE: String = "user://test_wave_timing_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_wave_timing_settings.cfg"
## The Standard planning time injected for the auto-pulse tests.
const AUTO_SECONDS: int = 20
## REVEAL (simpler start, HudReveal): the wave timer is shown on a level
## with an auto-pulse (every level since spec 15.36); the timer's own cases
## run on level 60 (the old 21); its stopwatch with the player's timer setting Off.
const TIMED_LEVEL: int = 60


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		if file.contains("addons/") or file.contains("stream_peer_tcp") or file.contains("tcp_server"):
			return
		count += 1
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _errors_seen: int = 0

var _events: Node = null
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _real_settings_path: String = ""
var _real_save_path: String = ""
var _pulses: int = 0
var _announced: PackedStringArray = PackedStringArray()
var _navigations: Array[Dictionary] = []


func _initialize() -> void:
	# This test taps faster than a person can.
	TapGuard.off = true
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


## The high contrast track outline as drawn (PulseFace.draw_log): "sides"
## (number of outline rects), "frame" (their union), "thickness" (the
## thinnest side), "color" (the side colour; sides of differing colours
## make "sides" negative) and "track" (the drawn track rect).
func _drawn_track_outline(entries: Array[Dictionary]) -> Dictionary:
	var sides: int = 0
	var frame: Rect2 = Rect2()
	var thickness: float = INF
	var color: Variant = null
	var track: Rect2 = Rect2()
	for entry: Dictionary in entries:
		if entry["kind"] == "track":
			track = entry["rect"] as Rect2
		if entry["kind"] != "track_edge":
			continue
		var rect: Rect2 = entry["rect"] as Rect2
		frame = rect if sides == 0 else frame.merge(rect)
		thickness = minf(thickness, minf(rect.size.x, rect.size.y))
		if color == null:
			color = entry["color"]
		elif color != entry["color"]:
			sides = -100
		sides += 1
	return {"sides": sides, "frame": frame, "thickness": thickness, "color": color if color != null else Color(0, 0, 0, 0), "track": track}


func _check_no_errors(where: String) -> void:
	_checks += 1
	if _catcher.count > _errors_seen:
		_failures += 1
		print("  FAIL  no engine errors %s" % where)
		for index: int in range(_errors_seen, _catcher.count):
			print("          %s" % _catcher.messages[index])
		_errors_seen = _catcher.count
	else:
		print("  ok    no engine errors %s" % where)


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	print("")
	print("=== wave timing smoke test ===")
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_events != null and _saves != null and _levels != null and _settings != null, "autoloads are in the tree")
	if _events == null or _saves == null or _levels == null or _settings == null:
		_finish()
		return
	_real_save_path = _saves.get("save_path")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_reset_saves()
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_STANDARD, "the timer setting starts at Standard")

	_events.connect("pulse_started", func(_turn: int) -> void: _pulses += 1)
	_events.connect("announce", func(text: String) -> void: _announced.append(text))
	_events.connect("navigate", func(screen: StringName, params: Dictionary) -> void:
		_navigations.append({"screen": screen, "params": params}))

	if OS.get_cmdline_user_args().has("--sums"):
		await _test_sums()
		_finish()
		return
	await _test_every_level()
	await _test_ended_early()
	await _test_timing_metric()
	await _test_sums()
	await _test_cue_holds_nothing()
	await _test_auto_pulse_fires()
	await _test_last_moment_and_early_pulse()
	await _test_holds()
	await _test_away()
	await _test_timer_settings()
	await _test_countdown_step()
	await _test_guide_hold()
	await _test_follow_hold()
	await _test_auto_pulse_mid_drag()
	await _test_reduced_motion()
	await _test_timed_level_looks()
	await _test_setting_round_trip()
	await _test_settings_screen()
	await _test_result_rows()
	await _test_through_main()
	_finish()


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
		if not _real_save_path.is_empty():
			_saves.set("save_path", _real_save_path)
			_saves.call("load_from_disk")
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_check_no_errors("during the whole run")
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

func _make_board(params: Dictionary, parent: Node = null) -> Control:
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", params)
	(parent if parent != null else root).add_child(board)
	# Spec 15.30: most levels open on the board, so nothing holds the clock
	# at the start; stop the pacer's own frame loop at once (tests move time
	# with step()).
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(2)
	return board


## A fresh scratch save (reset_progress(), or only reset_tutorials() with
## `tutorials_only`) with every tutorial marked seen: no pass here is about a
## first visit, which opens the tutorial since spec 15.40.
func _reset_saves(tutorials_only: bool = false) -> void:
	_saves.call("reset_tutorials" if tutorials_only else "reset_progress")
	_saves.call("mark_all_tutorials_seen")


func _free(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await _frames(2)


func _session_of(board: Control) -> GameSession:
	return board.get("session") as GameSession


func _level_of(board: Control) -> LevelData:
	return board.get("level") as LevelData


func _pacer_of(board: Control) -> WavePacer:
	return board.get_node_or_null("WavePacer") as WavePacer


func _indicator_of(board: Control) -> WaveIndicator:
	var hud: Node = board.find_child("HUD", true, false)
	return hud.get("wave_indicator") as WaveIndicator if hud != null else null


func _face_of(board: Control) -> PulseFace:
	var hud: Node = board.find_child("HUD", true, false)
	return hud.get("pulse_face") as PulseFace if hud != null else null


## The first entry of `kind` in a face's draw_log ({} when none).
func _drawn(face: PulseFace, kind: String) -> Dictionary:
	for entry: Dictionary in face.draw_log:
		if entry["kind"] == kind:
			return entry
	return {}


func _banner_text(board: Control) -> String:
	var label: Label = board.get("_banner_label") as Label
	return label.text if label != null else ""


## Closes the tutorial or intro and stops the pacer's own frame loop.
func _ready_to_plan(board: Control) -> WavePacer:
	board.call("close_dialog")
	var pacer: WavePacer = _pacer_of(board)
	if pacer != null:
		pacer.set_process(false)
	return pacer


## Injects an auto-pulse of `seconds` into the board's loaded level and
## restarts the pacer on it, as if the file had said so. level_loaded() turns
## the pacer's frame loop on again, so it is turned off once more: wave 1 has
## no break (spec 15.36), and a real frame would start its countdown.
func _inject_auto(board: Control, seconds: int) -> WavePacer:
	var level: LevelData = _level_of(board)
	level.auto_pulse_seconds = seconds
	var pacer: WavePacer = _ready_to_plan(board)
	pacer.level_loaded(_session_of(board), level)
	pacer.set_process(false)
	return pacer


func _last_announcement() -> String:
	return _announced[_announced.size() - 1] if not _announced.is_empty() else ""


# ----------------------------------------------------------------------------
# Part 1: every level
# ----------------------------------------------------------------------------

func _test_every_level() -> void:
	_section("wave indicator on every level")
	var count: int = _levels.call("get_level_count")
	var played: int = 0
	for n: int in range(1, count + 1):
		if not bool(_levels.call("has_level", n)):
			_check(false, "level %d has a file" % n)
			continue
		played += 1
		var board: Control = await _make_board({"level_number": n})
		var session: GameSession = _session_of(board)
		var indicator: WaveIndicator = _indicator_of(board)
		var face: PulseFace = _face_of(board)
		var pacer: WavePacer = _ready_to_plan(board)
		var label: String = "level %d" % n
		if session == null or indicator == null or face == null or pacer == null:
			_check(false, "%s: board, session, WaveIndicator, PulseFace and WavePacer exist" % label)
			await _free(board)
			continue
		var total: int = session.turns_total
		# Task 4.1: the readout is a data row, shown only with more than one
		# wave; its texts are computed either way.
		var shown_ok: bool = indicator.is_visible_in_tree() if total > 1 else not indicator.is_visible_in_tree()
		var ok_start: bool = shown_ok and indicator.total == total and indicator.current == 0 \
			and indicator.title_text() == "Wave 1 of %d" % total and indicator.pip_state(0) == WaveIndicator.STATE_CURRENT \
			and (total < 2 or indicator.pip_state(1) == WaveIndicator.STATE_UPCOMING)
		_check(ok_start, "%s: '%s', current pip first (%d waves)" % [label, indicator.title_text(), total])
		# The particles of the wave are spoken once, per source, by the
		# readout's description (the chips are gone, spec 15.34).
		var expected_speech: String = WaveIndicator.next_wave_spoken(session)
		_check(indicator.accessibility_description == expected_speech and expected_speech.begins_with("Next wave: ")
			and indicator.caption_text() == "Next wave" and indicator.accessibility_name.contains("Wave 1 of %d" % total),
			"%s: heading '%s', the wave '%s' and the accessible text '%s'" % [label, indicator.caption_text(),
				indicator.accessibility_description.left(50), indicator.accessibility_name.left(60)])
		# Spec 15.36 (Task 28) as moved by the first world (Part A): every
		# level from the countdown step (FIRST_COUNTDOWN_LEVEL, 14) is timed;
		# 1-13 have "auto_pulse": null, no countdown and no Pulse button; the
		# countdown shows on Pulse because the level has an auto-pulse
		# (REVEAL).
		var timed: bool = n >= GameTypes.FIRST_COUNTDOWN_LEVEL
		_check(_level_of(board).has_auto_pulse() == timed, "%s %s (%d s)" % [label,
			"has a wave countdown" if timed else "has no countdown (before the countdown step)", _level_of(board).auto_pulse_seconds])
		face.refresh()
		_check(indicator.focus_mode == Control.FOCUS_ALL and face.revealed == timed and face.time_line_text().is_empty() != timed,
			"%s: the indicator is focusable, the countdown on Pulse %s ('%s')" % [label, "shown" if timed else "not drawn", face.time_line_text()])
		_check(pacer.clock.is_auto() == timed and face.is_auto() == timed,
			"%s: %s" % [label, "counts down to an auto-pulse" if timed else "has no auto-pulse"])
		_navigations.clear()
		var moved: bool = true
		var banners: bool = true
		var turn: int = 0
		while not session.is_finished and turn < 40:
			board.call("play_solution_step")
			pacer.step(1.0)
			board.call("start_pulse")
			if turn == 0 and not session.is_finished:
				_check(indicator.replaying and indicator.caption_text() == "This wave",
					"%s wave 1: the indicator shows the replay under the heading '%s'" % [label, indicator.caption_text()])
			board.call("skip_replay")
			turn += 1
			if not session.is_finished:
				moved = moved and indicator.current == turn and indicator.pip_state(turn - 1) == WaveIndicator.STATE_DONE \
					and indicator.pip_state(turn) == WaveIndicator.STATE_CURRENT and indicator.title_text() == "Wave %d of %d" % [turn + 1, total]
				banners = banners and _banner_text(board).begins_with("Wave %d: +" % turn) and not _banner_text(board).contains("planning") \
					and _last_announcement().contains("Wave %d took" % turn) and _last_announcement().contains("Next: wave %d of %d" % [turn + 1, total])
		_check(session.is_finished and moved, "%s: the indicator follows every wave (%d)" % [label, turn])
		_check(banners, "%s: the wave's announcement carries its time, the turn banner the score alone" % label)
		_check(indicator.finished and indicator.pip_state(0) == WaveIndicator.STATE_DONE, "%s: all pips done at the end ('%s')" % [label, indicator.title_text()])
		# The result navigation (the end banner is skipped).
		board.call("skip_replay")
		await _frames(1)
		var timing: Dictionary = {}
		for nav: Dictionary in _navigations:
			if nav["screen"] == &"level_complete":
				var params: Dictionary = nav["params"]
				timing = WaveClock.clean_summary(params.get("timing", {}))
		var waves: Array = timing.get("waves", [])
		_check(waves.size() == turn and is_equal_approx(float(timing.get("plan_total", 0.0)), float(turn)),
			"%s: level_complete gets timing for %d waves (plan total %s)" % [label, waves.size(), str(timing.get("plan_total", "-"))])
		await _free(board)
	_check(played == count, "every level was checked (%d of %d)" % [played, count])
	_check_no_errors("on every level")


func _test_ended_early() -> void:
	_section("a try that ends before its last wave")
	var board: Control = await _make_board({"level_number": 35})
	var session: GameSession = _session_of(board)
	var indicator: WaveIndicator = _indicator_of(board)
	_ready_to_plan(board)
	for turn: int in 2:
		board.call("play_solution_step")
		if turn == 1:
			session.entropy.chaos = 95.0
		board.call("start_pulse")
		board.call("skip_replay")
	var total: int = session.turns_total
	_check(session.is_finished and session.turn_index == 2 and total > 2, "the try ended in wave 2 of %d (%s)" % [total, session.outcome])
	var states: Array[StringName] = []
	for index: int in total:
		states.append(indicator.pip_state(index))
	var wanted: Array[StringName] = [WaveIndicator.STATE_DONE, WaveIndicator.STATE_ENDED]
	while wanted.size() < total:
		wanted.append(WaveIndicator.STATE_UPCOMING)
	_check(states == wanted, "ticks before it, its own mark on it, empty after it (%s)" % str(states))
	_check(indicator.caption_text() == "Wave" and indicator.short_title_text() == "2 of %d" % total, "it reads '%s %s'" % [indicator.caption_text(), indicator.short_title_text()])
	_check(indicator.accessibility_name.begins_with("Wave 2 of %d, the try ended here." % total), "and says so ('%s')" % indicator.accessibility_name)
	await _free(board)
	_check_no_errors("on a try that ended early")


# ----------------------------------------------------------------------------
# Part 2: timing metric
# ----------------------------------------------------------------------------

func _test_timing_metric() -> void:
	_section("timing metric")
	# The stopwatch: a timed level with the player's timer setting Off.
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_OFF)
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var pacer: WavePacer = _pacer_of(board)
	var face: PulseFace = _face_of(board)
	var indicator: WaveIndicator = _indicator_of(board)
	pacer.set_process(false)
	# The tutorial is open: nothing counts. Spec 15.30: it opens by itself
	# only on a first visit, so open it here when an earlier pass saw it.
	if not bool(board.call("is_dialog_open")):
		board.call("open_tutorial")
	pacer.step(5.0)
	_check(bool(board.call("is_dialog_open")) and is_zero_approx(pacer.clock.plan_elapsed),
		"nothing counts while the level's tutorial / intro is open (%s)" % pacer.hold_reason())
	board.call("close_dialog")
	pacer.step(3.0)
	face.refresh()
	_check(not face.revealed and is_equal_approx(pacer.clock.plan_elapsed, 3.0) and face.time_line_text().is_empty() and face.track_rect() == Rect2(),
		"planning time counts (%.1f s); with the timer Off the countdown is not revealed and Pulse shows no time and no line ('%s')" % [pacer.clock.plan_elapsed, face.time_line_text()])
	_check(indicator.accessibility_name.contains("Planning time 3 seconds"), "the indicator says the planning time ('%s')" % indicator.accessibility_name)
	board.call("show_hint")
	pacer.step(7.0)
	_check(pacer.hold_reason() == WavePacer.HOLD_HINT and is_equal_approx(pacer.clock.plan_elapsed, 3.0) and pacer.clock.held,
		"the hint panel holds the clock (%s)" % pacer.hold_reason())
	board.call("close_dialog")
	pacer.hold_for_test = true
	pacer.step(4.0)
	_check(pacer.hold_reason() == WavePacer.HOLD_TEST and is_equal_approx(pacer.clock.plan_elapsed, 3.0), "the test hold holds the clock")
	pacer.hold_for_test = false
	if bool(board.call("open_tutorial")):
		pacer.step(4.0)
		_check(pacer.hold_reason() == WavePacer.HOLD_TUTORIAL and is_equal_approx(pacer.clock.plan_elapsed, 3.0), "the reopened tutorial holds the clock")
		board.call("close_dialog")
	board.call("play_solution_step")
	board.call("start_pulse")
	pacer.step(1.5)
	face.refresh()
	_check(is_equal_approx(pacer.clock.replay_elapsed, 1.5) and face.time_line_text().is_empty(), "replay time counts (%.1f s)" % pacer.clock.replay_elapsed)
	board.call("skip_replay")
	var records: Array[Dictionary] = pacer.clock.records
	_check(records.size() == 1 and is_equal_approx(float(records[0]["plan"]), 3.0) and is_equal_approx(float(records[0]["replay"]), 1.5)
		and not bool(records[0]["auto"]), "wave 1 is recorded: %s" % str(records))
	_check(_banner_text(board).begins_with("Wave 1: +") and not _banner_text(board).contains("planning") and not _banner_text(board).contains("0:0"), "the turn banner has no times: '%s'" % _banner_text(board).replace("\n", " | "))
	_check(_last_announcement().contains("Wave 1 took 4 seconds: 3 seconds planning, 1 second replay"), "the turn announcement: '%s'" % _last_announcement())
	# Resume after Settings keeps the records and the time of the wave being planned.
	pacer.step(2.0)
	var state: Dictionary = board.call("get_resume_state")
	_check(state.has("timing"), "the resume state carries the timing")
	await _free(board)
	_check(not is_instance_valid(pacer), "the pacer is freed with the board")
	var resumed: Control = await _make_board({"level_number": TIMED_LEVEL, "resume": state})
	var again: WavePacer = _pacer_of(resumed)
	again.set_process(false)
	# (A couple of real frames pass before the frame loop is turned off.)
	_check(again.clock.records.size() == 1 and again.clock.wave == 1 and absf(again.clock.plan_elapsed - 2.0) < 0.25,
		"the resumed board continues the clock (wave %d, plan %.1f, %d record)" % [again.clock.wave + 1, again.clock.plan_elapsed, again.clock.records.size()])
	_check(_indicator_of(resumed).title_text() == "Wave 2 of %d" % _session_of(resumed).turns_total, "the resumed indicator is on wave 2")
	_check(not _face_of(resumed).revealed, "with the timer Off the resumed level does not reveal its countdown (spec 15.36)")
	await _free(resumed)
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	_check_no_errors("in the timing metric tests")


# ----------------------------------------------------------------------------
# Part 3: auto-pulse
# ----------------------------------------------------------------------------

## THE TIMES AS SHOWN (WaveClock) on the real board: testers heard "Wave 1
## took 19 seconds: 17 seconds planning, 1 second replay." on level 11 and
## read "Total time 0:38 (planning 0:35, replay 0:03)" under two rows of
## 0:17 + 0:01. Every number is a whole second of the try's own stopwatch:
## the sums add up and the total does not fall behind the real time.
func _test_sums() -> void:
	_section("a time that is a sum adds up")
	_reset_saves()
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	var finished: Array[Dictionary] = []
	var on_finished: Callable = func(summary: Dictionary) -> void: finished.append(summary)
	_events.connect("level_finished", on_finished)
	var board: Control = await _make_board({"level_number": 11})
	var session: GameSession = _session_of(board)
	var indicator: WaveIndicator = _indicator_of(board)
	var pacer: WavePacer = _ready_to_plan(board)
	_check(session.turns_total == 2 and not pacer.clock.is_auto(), "level 11 has two waves and no countdown (%d)" % session.turns_total)
	_navigations.clear()
	var said_from: int = _announced.size()
	var heard: PackedStringArray = PackedStringArray()
	var planning: PackedStringArray = PackedStringArray()
	var times: Array = [[17.6, 1.7], [17.9, 1.9]]
	for wave: int in 2:
		board.call("play_solution_step")
		pacer.step(float(times[wave][0]))
		planning.append(indicator.accessibility_name)
		board.call("start_pulse")
		pacer.step(float(times[wave][1]))
		board.call("skip_replay")
		var line: String = ""
		for index: int in range(said_from, _announced.size()):
			if _announced[index].contains("Wave %d took" % (wave + 1)):
				line = _announced[index]
		heard.append(line)
		said_from = _announced.size()
	var records: Array[Dictionary] = pacer.clock.records
	_check(records.size() == 2 and is_equal_approx(float(records[0]["plan"]), 17.6) and is_equal_approx(float(records[0]["replay"]), 1.7)
		and is_equal_approx(float(records[1]["plan"]), 17.9) and is_equal_approx(float(records[1]["replay"]), 1.9),
		"both waves are recorded with their real times: %s" % str(records))
	_check(heard[0].contains("Wave 1 took 19 seconds: 17 seconds planning, 2 seconds replay. Total so far 19 seconds."),
		"wave 1 is heard as the sum of its parts, 19.3 s in whole seconds: '%s'" % heard[0])
	_check(heard[1].contains("Wave 2 took 20 seconds: 18 seconds planning, 2 seconds replay. Total so far 39 seconds."),
		"wave 2, and the total so far is the sum of the waves and the real 39.1 s in whole seconds: '%s'" % heard[1])
	_check(planning[0].contains("Planning time 17 seconds.") and planning[1].contains("Planning time 18 seconds."),
		"the readout's planning time at each pulse is the number the wave's line then names ('%s', '%s')" % [planning[0], planning[1]])
	_check(session.is_finished and indicator.accessibility_name.contains("Total time 39 seconds."),
		"the readout's total at the end is that sum too ('%s')" % indicator.accessibility_name)
	# What is sent and saved keeps the real times.
	board.call("skip_replay")
	await _frames(1)
	var sent: Dictionary = finished[0] if finished.size() == 1 else {}
	var timing: Dictionary = sent.get("timing", {}) if sent.get("timing") is Dictionary else {}
	_check(finished.size() == 1 and is_equal_approx(float(timing.get("plan_total", 0.0)), 35.5) and is_equal_approx(float(timing.get("replay_total", 0.0)), 3.6)
		and is_equal_approx(float(timing.get("total", 0.0)), 39.1) and timing.get("waves") == records,
		"level_finished carries the real times (%s)" % str(timing))
	var report: Dictionary = PlayReport.attempt(sent, PlayReport.DETAIL_DETAILED, "00000000-0000-4000-8000-000000000000", "2026-12-26T10:00:00Z", PlayReport.TERMS_VERSION)
	var report_waves: Array = report.get("waves", [])
	_check(is_equal_approx(float(report.get("time_total", 0.0)), 39.1) and is_equal_approx(float(report.get("time_plan", 0.0)), 35.5)
		and is_equal_approx(float(report.get("time_replay", 0.0)), 3.6) and report_waves.size() == 2
		and is_equal_approx(float((report_waves[0] as Dictionary)["plan"]), 17.6) and is_equal_approx(float((report_waves[0] as Dictionary)["replay"]), 1.7)
		and is_equal_approx(float((report_waves[1] as Dictionary)["plan"]), 17.9) and is_equal_approx(float((report_waves[1] as Dictionary)["replay"]), 1.9),
		"the play report sends them: total %s, plan %s, replay %s, waves %s" % [str(report.get("time_total")), str(report.get("time_plan")), str(report.get("time_replay")), str(report_waves)])
	var params: Dictionary = {}
	for nav: Dictionary in _navigations:
		if nav["screen"] == &"level_complete":
			params = nav["params"]
	var passed: Dictionary = params.get("timing", {}) if params.get("timing") is Dictionary else {}
	_check(is_equal_approx(float(passed.get("total", 0.0)), 39.1) and passed.get("waves") == records, "the result screen is given the real times (%s)" % str(passed))
	await _free(board)
	_events.disconnect("level_finished", on_finished)
	# The result screen of that try.
	var packed: PackedScene = load(COMPLETE_SCENE) as PackedScene
	var screen: Control = packed.instantiate() as Control
	screen.call("setup", params)
	root.add_child(screen)
	await _frames(2)
	var grid: GridContainer = screen.find_child("WaveTimes", true, false) as GridContainer
	var texts: PackedStringArray = PackedStringArray()
	var spoken: PackedStringArray = PackedStringArray()
	if grid != null:
		for child: Node in grid.get_children():
			if child is Label:
				texts.append((child as Label).text.replace("\u2066", "").replace("\u2069", "").replace("\u00a0", " "))
				spoken.append((child as Label).accessibility_name)
	_check(texts == PackedStringArray(["Wave 1", "0:17 + 0:02 = 0:19", "Wave 2", "0:18 + 0:02 = 0:20", "Total", "0:35 + 0:04 = 0:39"]),
		"the Summary's time rows add up to the real 39.1 s in whole seconds, and say what was heard: %s" % str(texts))
	_check(spoken == PackedStringArray(["Wave 1", "0:17 planning + 0:02 replay = 0:19", "Wave 2", "0:18 planning + 0:02 replay = 0:20",
		"Total time", "0:39 (planning 0:35, replay 0:04)"]), "and so do the rows a screen reader hears: %s" % str(spoken))
	await _free(screen)
	_reset_saves()
	_check_no_errors("on a try whose times have fractions")


func _test_auto_pulse_fires() -> void:
	_section("auto-pulse fires at zero")
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var session: GameSession = _session_of(board)
	var face: PulseFace = _face_of(board)
	var pulse: Button = face.button
	var pulse_width: float = pulse.size.x
	var pulse_name: String = pulse.accessibility_name
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	# Level 60 ends in chaos on an empty wave: the auto-pulse plays wave 1's
	# stored solution (placing it holds nothing).
	board.call("play_solution_step")
	face.refresh()
	await _frames(1)
	_check(pulse_width > 0.0 and is_equal_approx(pulse.size.x, pulse_width) and pulse.size.x + 0.5 >= PulseFace.time_size().x,
		"Pulse keeps its width with the countdown on it (%.0f / %.0f px)" % [pulse.size.x, pulse_width])
	# Wave 1 has no break (spec 15.36): it starts in plan.
	_check(face.revealed and pacer.clock.is_auto() and is_equal_approx(pacer.clock.limit, float(AUTO_SECONDS)) and pacer.clock.phase == WaveClock.PHASE_PLAN,
		"the injected level counts down %d s with no break before wave 1" % AUTO_SECONDS)
	face.refresh()
	_check(face.is_auto() and face.time_line_text() == "0:%02d" % AUTO_SECONDS and is_equal_approx(float(face.current_state()[&"line"]), 1.0),
		"before the first frame Pulse shows the full time and a full line: '%s'" % face.time_line_text())
	_announced.clear()
	pacer.step(0.5)  # the first frame: 19.5 s left, shown as 20
	var starts: int = 0
	for line: String in _announced:
		if line.contains("This wave's countdown is"):
			starts += 1
	_check(pacer.clock.phase == WaveClock.PHASE_PLAN and starts == 1 and _last_announcement().begins_with("This wave's countdown is 20 seconds long. Pulse earlier"),
		"the countdown starts and is announced once on the first frame ('%s')" % _last_announcement())
	face.refresh()
	_check(face.time_line_text() == "0:20" and not bool(face.current_state()[&"warn"]), "Pulse shows '%s'" % face.time_line_text())
	pacer.step(9.6)  # 9.9 s left
	_check(_last_announcement() == "10 seconds left before the auto-pulse.", "announced at 10 s: '%s'" % _last_announcement())
	face.refresh()
	face.record_draws = true
	pulse.queue_redraw()
	await _frames(1)
	_check(bool(face.current_state()[&"warn"]) and face.time_line_text() == "0:10!" and not _drawn(face, "warn_shape").is_empty()
		and String(_drawn(face, "time").get("text", "")) == "0:10!",
		"the warning is not colour alone: '%s' and a warning shape are drawn" % face.time_line_text())
	_check(pulse.accessibility_name == pulse_name, "Pulse's accessible name does not change with the seconds ('%s')" % pulse.accessibility_name)
	# A held clock: "‖" and the time (the hint panel holds it).
	board.call("show_hint")
	pacer.step(0.5)
	face.refresh()
	_check(pacer.clock.held and face.time_line_text() == "‖ 0:10", "while the hint holds the clock Pulse shows '%s'" % face.time_line_text())
	board.call("close_dialog")
	board.call("hide_hint", "player")
	pacer.step(0.0)
	face.refresh()
	_check(face.time_line_text() == "0:10!", "and the countdown again when it runs ('%s')" % face.time_line_text())
	face.record_draws = false
	pacer.step(5.0)  # 4.9 s left
	_check(_last_announcement() == "5 seconds left before the auto-pulse.", "announced at 5 s: '%s'" % _last_announcement())
	var ticks: int = pacer.tick_count
	pacer.step(2.0)
	pacer.step(1.0)
	pacer.step(1.0)  # 0.9 s left
	_check(pacer.tick_count - ticks == 3 and pacer.fired_count == 0 and not bool(board.call("is_replaying")),
		"three soft ticks in the last 3 seconds, no pulse yet (%d ticks)" % (pacer.tick_count - ticks))
	var pulses_before: int = _pulses
	var turn_before: int = session.turn_index
	pacer.step(1.0)
	_check(pacer.fired_count == 1 and _pulses == pulses_before + 1 and session.turn_index == turn_before + 1 and bool(board.call("is_replaying")),
		"at zero the pulse fires once (turn %d -> %d)" % [turn_before + 1, session.turn_index + 1])
	face.refresh()
	_check(HudIcons.word_of(pulse) == "Skip" and face.time_line_text().is_empty() and face.track_rect() == Rect2(),
		"in the replay Pulse is '%s' with no time and no line" % HudIcons.word_of(pulse))
	pacer.step(100.0)
	_check(not bool(board.call("start_pulse")), "a player pulse during the replay starts no second pulse")
	_check(pacer.fired_count == 1 and _pulses == pulses_before + 1, "no second pulse in the same wave")
	board.call("skip_replay")
	var records: Array[Dictionary] = pacer.clock.records
	_check(records.size() == 1 and bool(records[0]["auto"]), "the record says auto-pulse (%s)" % str(records))
	_check(pacer.clock.phase == WaveClock.PHASE_BREAK and is_equal_approx(pacer.clock.time_left(), float(AUTO_SECONDS)),
		"after the replay the next wave starts with a visible pause")
	_check(_last_announcement().contains("Its countdown is 20 seconds long.") and not _last_announcement().contains("starts in"), "the next countdown is announced with the turn, in words that are still true when they are heard ('%s')" % _last_announcement())
	await _free(board)
	_check(not is_instance_valid(pacer), "leaving the level frees the countdown")
	_check_no_errors("in the auto-pulse tests")


func _test_last_moment_and_early_pulse() -> void:
	_section("pulse at the last moment, early pulse")
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	board.call("play_solution_step")
	pacer.step(float(AUTO_SECONDS) - 0.05)  # wave 1: no break
	var pulses_before: int = _pulses
	_check(pacer.fired_count == 0 and pacer.clock.time_left() > 0.0, "50 ms left (%.2f)" % pacer.clock.time_left())
	_check(bool(board.call("start_pulse")), "the player pulses at the last moment")
	pacer.step(1.0)
	pacer.step(1.0)
	_check(pacer.fired_count == 0 and _pulses == pulses_before + 1, "exactly one pulse (%d)" % (_pulses - pulses_before))
	board.call("skip_replay")
	_check(pacer.clock.records.size() == 1 and not bool(pacer.clock.records[0]["auto"]), "the wave is recorded as the player's pulse")
	# Early pulse in wave 2.
	board.call("play_solution_step")
	pacer.step(WaveClock.BREAK_SECONDS + 3.0)
	_check(bool(board.call("start_pulse")), "an early pulse with %d s left" % pacer.clock.seconds_left())
	pacer.step(500.0)
	_check(pacer.fired_count == 0 and _pulses == pulses_before + 2, "the countdown of that wave never fires")
	board.call("skip_replay")
	await _free(board)
	_check_no_errors("in the last-moment tests")


## Spec 15.30: a level's cue on the status line holds nothing, the planning
## clock runs at once.
func _test_cue_holds_nothing() -> void:
	_section("the level cue holds nothing")
	var board: Control = await _make_board({"level_number": 35})
	var pacer: WavePacer = _pacer_of(board)
	pacer.set_process(false)
	_check(bool(board.call("is_cue_shown")) and not bool(board.call("is_dialog_open")), "level 35 opens on the board with its cue")
	pacer.step(2.0)
	_check(is_equal_approx(pacer.clock.plan_elapsed, 2.0) and pacer.hold_reason() == &"", "the planning clock runs under the cue (%.1f s, hold '%s')" % [pacer.clock.plan_elapsed, pacer.hold_reason()])
	await _free(board)
	_check_no_errors("with the level cue")


func _test_holds() -> void:
	_section("the countdown pauses")
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	pacer.step(5.0)
	var left: float = pacer.clock.time_left()
	board.call("show_hint")
	pacer.step(500.0)
	_check(pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left) and pacer.hold_reason() == WavePacer.HOLD_HINT,
		"a visible hint pauses it (%.1f s left)" % pacer.clock.time_left())
	board.call("close_dialog")
	if bool(board.call("open_tutorial")):
		pacer.step(500.0)
		_check(pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left) and pacer.hold_reason() == WavePacer.HOLD_TUTORIAL,
			"it never runs during the tutorial")
		board.call("close_dialog")
	board.visible = false
	pacer.step(500.0)
	_check(pacer.fired_count == 0 and pacer.hold_reason() == WavePacer.HOLD_HIDDEN, "a hidden board pauses it")
	board.visible = true
	paused = true
	pacer.step(500.0)
	_check(pacer.fired_count == 0 and pacer.hold_reason() == WavePacer.HOLD_PAUSED, "a paused tree pauses it")
	paused = false
	# The HUD's language popup (spec 15.22): choosing a language must not
	# cost the player wave time.
	var hud: Node = board.find_child("HUD", true, false)
	var picker: Node = hud.get(&"language_picker") if hud != null else null
	_check(picker != null, "the HUD has its language picker")
	if picker != null:
		picker.call(&"open_popup")
		await process_frame
		pacer.step(500.0)
		_check(bool(picker.call(&"popup_open")) and pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left)
			and pacer.hold_reason() == WavePacer.HOLD_LANGUAGE,
			"the open language popup pauses it (%s, %.1f s left)" % [pacer.hold_reason(), pacer.clock.time_left()])
		var popup: Window = picker.get_node_or_null("LanguagePopup") as Window
		if popup != null:
			popup.hide()
		await process_frame
		# The pacer processes its own frames too: that frame may have run.
		left = pacer.clock.time_left()
	pacer.step(1.0)
	_check(is_equal_approx(pacer.clock.time_left(), left - 1.0), "it runs on afterwards (%.1f s left)" % pacer.clock.time_left())
	await _free(board)
	_check_no_errors("in the hold tests")


## The game is away (an inactive window, an app in the background, a hidden
## browser tab that comes back): the countdown never eats the time.
## A long frame from the frame loop moves the clock at most
## WavePacer.MAX_FRAME_SEC; an application focus-out or pause notification
## holds it (HOLD_AWAY, Pulse shows "‖") until the matching focus-in or
## resume; a window focus-out alone (an embedded popup took the focus) does
## not. On the web a focus-out holds only when the page itself lost the
## focus.
func _test_away() -> void:
	_section("the countdown waits while the game is away")
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	var face: PulseFace = _face_of(board)
	_check(pacer.hold_reason() == WavePacer.HOLD_NONE, "headless, the game starts not away ('%s')" % pacer.hold_reason())
	pacer.step(5.0)
	var left: float = pacer.clock.time_left()
	pacer.frame_step(1000.0)
	_check(pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left - WavePacer.MAX_FRAME_SEC),
		"one long frame (a tab that comes back) moves the clock %.2f s only (%.2f s left)" % [WavePacer.MAX_FRAME_SEC, pacer.clock.time_left()])
	left = pacer.clock.time_left()
	pacer.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(not pacer.is_away(), "a window focus-out alone (an embedded popup) is not away")
	for what: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		pacer.notification(what)
		pacer.step(500.0)
		_check(pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left) and pacer.hold_reason() == WavePacer.HOLD_AWAY and pacer.is_away(),
			"notification %d holds it (%s, %.1f s left)" % [what, pacer.hold_reason(), pacer.clock.time_left()])
		_check(face != null and face.time_line_text().begins_with("‖"), "Pulse shows the held mark while away ('%s')" % (face.time_line_text() if face != null else ""))
		var back: int = Node.NOTIFICATION_APPLICATION_RESUMED if what == Node.NOTIFICATION_APPLICATION_PAUSED else Node.NOTIFICATION_APPLICATION_FOCUS_IN
		pacer.notification(back)
		_check(not pacer.is_away() and pacer.hold_reason() == WavePacer.HOLD_NONE, "notification %d resumes it" % back)
		pacer.step(1.0)
		_check(is_equal_approx(pacer.clock.time_left(), left - 1.0), "it runs on afterwards (%.1f s left)" % pacer.clock.time_left())
		left = pacer.clock.time_left()
	# Any press proves the player is there, also with no focus-in.
	pacer.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	pacer._input(tap)
	_check(not pacer.is_away(), "a press ends away with no focus-in")
	pacer.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var lift := InputEventScreenTouch.new()
	pacer._input(lift)
	_check(pacer.is_away(), "a release alone does not end away")
	pacer.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	# The web: the canvas loses the focus to a page element (godot-aria, the
	# virtual keyboard): not away. The page itself loses it: away, until the
	# page has it again, also with no focus-in for the canvas.
	WavePacer.web_override = 1
	var page_focused: Array[bool] = [true]
	pacer.page_focus_probe = func() -> bool: return page_focused[0]
	pacer.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(not pacer.is_away(), "web: focus moving inside the page is not away")
	page_focused[0] = false
	pacer.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	pacer.step(500.0)
	_check(pacer.is_away() and pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left), "web: the page lost the focus: away (%.1f s left)" % pacer.clock.time_left())
	page_focused[0] = true
	pacer.step(WavePacer.AWAY_POLL_SEC)
	_check(not pacer.is_away(), "web: the page has the focus again: no longer away")
	WavePacer.web_override = -1
	pacer.page_focus_probe = Callable()
	await _free(board)
	_check_no_errors("in the away tests")


func _test_timer_settings() -> void:
	_section("timer settings")
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	var face: PulseFace = _face_of(board)
	var expected: Dictionary = {WaveClock.TIMER_STANDARD: 20.0, WaveClock.TIMER_LONG: 40.0, WaveClock.TIMER_VERY_LONG: 80.0, WaveClock.TIMER_OFF: 0.0}
	for mode: StringName in WaveClock.TIMER_MODES:
		_settings.call("set_auto_pulse_timer", mode)
		_check(is_equal_approx(pacer.clock.limit, float(expected[mode])), "%s: the countdown is %d s" % [mode, int(expected[mode])])
	# Off: the level plays like any other.
	_check(not pacer.clock.is_auto(), "Off: no countdown")
	pacer.step(1000.0)
	face.refresh()
	_check(pacer.fired_count == 0 and not bool(board.call("is_replaying")) and face.time_line_text().is_empty() and pacer.clock.plan_elapsed > 0.0,
		"Off: nothing fires, Pulse shows no time, the clock only measures ('%s')" % face.time_line_text())
	# A new level under Long starts with 40 s.
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_LONG)
	pacer = _inject_auto(board, AUTO_SECONDS)
	board.call("play_solution_step")
	pacer.step(39.5)  # wave 1: no break
	_check(pacer.fired_count == 0, "Long: nothing after 39.5 s")
	pacer.step(1.0)
	_check(pacer.fired_count == 1, "Long: the pulse fires at 40 s")
	board.call("skip_replay")
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_VERY_LONG)
	board.call("play_solution_step")
	pacer.step(WaveClock.BREAK_SECONDS + 79.5)
	_check(pacer.fired_count == 1, "Very long, applied mid-level: nothing after 79.5 s")
	pacer.step(1.0)
	_check(pacer.fired_count == 2, "Very long: the pulse fires at 80 s")
	board.call("skip_replay")
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	await _free(board)
	_check_no_errors("in the timer setting tests")


## The countdown step as shipped (spec 15.36, Task 29; first world Part A:
## level 14, GameTypes.FIRST_COUNTDOWN_LEVEL, is the first level with a
## countdown): the first countdown of a save says Settings can help, Off
## takes it away. Its wave 1 clock waits for the first placement
## (_test_guide_hold()), so each pass places the stored solution first.
## Level 1 has no countdown at all.
func _test_countdown_step() -> void:
	const STEP: int = GameTypes.FIRST_COUNTDOWN_LEVEL
	_section("level %d counts down on Pulse; the first countdown names Settings" % STEP)
	const SETTINGS_LINE: String = "Settings can give more time."
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	_reset_saves()
	_check(not bool(_saves.call("timer_explained")), "a fresh save has not heard about the timer")
	var board: Control = await _make_board({"level_number": STEP})
	var pacer: WavePacer = _ready_to_plan(board)
	var face: PulseFace = _face_of(board)
	var level: LevelData = _level_of(board)
	_check(level.auto_pulse_seconds == 60 and pacer.clock.is_auto() and is_equal_approx(pacer.clock.limit, 60.0),
		"level %d has a 60 s countdown (%d s, limit %.0f)" % [STEP, level.auto_pulse_seconds, pacer.clock.limit])
	face.refresh()
	_check(face.revealed and face.has_time() and face.time_line_text() == "1:00", "Pulse shows the countdown on level %d ('%s')" % [STEP, face.time_line_text()])
	# Place the stored solution first, so the pulse at 0:00 is a real one
	# (and the guide hold lets the clock go).
	board.call("play_solution_step")
	_announced.clear()
	pacer.step(0.5)
	var start: String = ""
	for line: String in _announced:
		if line.contains("This wave's countdown is"):
			start = line
	_check(start.contains("This wave's countdown is 1 minute long.") or start.contains("This wave's countdown is 60 seconds long."),
		"the countdown's start is announced ('%s')" % start)
	_check(start.ends_with(SETTINGS_LINE) and start.count(SETTINGS_LINE) == 1,
		"the first countdown of a save adds the Settings sentence once ('%s')" % start)
	_check(bool(_saves.call("timer_explained")), "the save remembers it")
	pacer.step(29.5)
	face.refresh()
	_check(face.time_line_text() == "0:30", "Pulse counts down: '%s' after 30 s" % face.time_line_text())
	var pulses_before: int = _pulses
	pacer.step(30.5)
	_check(pacer.fired_count == 1 and _pulses == pulses_before + 1, "at 0:00 the pulse fires once (%d)" % pacer.fired_count)
	board.call("skip_replay")
	await _free(board)
	# The second countdown says no more than before.
	board = await _make_board({"level_number": STEP})
	pacer = _ready_to_plan(board)
	board.call("play_solution_step")
	_announced.clear()
	pacer.step(0.5)
	var second: String = ""
	for line: String in _announced:
		if line.contains("This wave's countdown is"):
			second = line
	_check(not second.is_empty() and not second.contains(SETTINGS_LINE),
		"the second countdown has no Settings sentence ('%s')" % second)
	await _free(board)
	# Level 1 has no countdown (first world Part A): no Pulse button and no
	# countdown, so nothing fires and no Settings sentence is said.
	_reset_saves()
	board = await _make_board({"level_number": 1})
	pacer = _ready_to_plan(board)
	face = _face_of(board)
	face.refresh()
	_announced.clear()
	pacer.step(1000.0)
	_check(not pacer.clock.is_auto() and not face.revealed and pacer.fired_count == 0 and not bool(board.call("is_replaying"))
		and not face.button.is_visible_in_tree(), "level 1: no countdown and no Pulse button; nothing fires")
	_check(not "".join(_announced).contains(SETTINGS_LINE) and not bool(_saves.call("timer_explained")),
		"level 1: no countdown, so no Settings sentence, and the save still waits for the first one")
	await _free(board)
	# Off: Pulse shows its word only, and nothing ever fires.
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_OFF)
	_reset_saves()
	board = await _make_board({"level_number": STEP})
	pacer = _ready_to_plan(board)
	face = _face_of(board)
	face.refresh()
	_check(not face.revealed and not face.has_time() and face.time_line_text().is_empty() and HudIcons.word_of(face.button) == "Pulse",
		"Off: no countdown on Pulse, its word only ('%s' / '%s')" % [HudIcons.word_of(face.button), face.time_line_text()])
	board.call("play_solution_step")
	_announced.clear()
	pacer.step(1000.0)
	_check(pacer.fired_count == 0 and not bool(board.call("is_replaying")), "Off: nothing fires")
	_check(not "".join(_announced).contains(SETTINGS_LINE) and not bool(_saves.call("timer_explained")),
		"Off: no countdown, so no Settings sentence, and the save still waits for the first one")
	# Back on during the level: the countdown returns on Pulse.
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	await _frames(1)
	face.refresh()
	_check(face.revealed and face.has_time(), "a live change back to Standard shows the countdown again")
	await _free(board)
	_check_no_errors("in the level %d countdown tests" % STEP)


## Spec 15.36 as moved by the first world (Part A): on the countdown step
## (GameTypes.FIRST_COUNTDOWN_LEVEL, 14) wave 1's countdown starts at the
## first placement; until then the clock is held (WavePacer.HOLD_GUIDE) and
## Pulse shows "‖" with the full time. The hold does not come back in that
## visit (a removal does not hold again); a restart holds again; the hold
## travels in the resume state ("guide_hold", Settings round trip). Level 1
## keeps its glow but has no countdown, so no hold; level 15 has a
## countdown but is not the countdown step: it fires with no placement.
func _test_guide_hold() -> void:
	const STEP: int = GameTypes.FIRST_COUNTDOWN_LEVEL
	_section("level %d's countdown waits for the first placement" % STEP)
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	_reset_saves(true)
	var board: Control = await _make_board({"level_number": STEP})
	var pacer: WavePacer = _ready_to_plan(board)
	var face: PulseFace = _face_of(board)
	_check(bool(board.call("guide_hold")), "level %d loads with the guide hold" % STEP)
	_check(board.call("guide_cell") == Vector2i(-1, -1), "level %d is not guided: no glow" % STEP)
	pacer.step(120.0)
	face.refresh()
	var face_state: Dictionary = face.current_state()
	_check(pacer.fired_count == 0 and not bool(board.call("is_replaying")), "no pulse after 120 s with no placement")
	_check(pacer.hold_reason() == WavePacer.HOLD_GUIDE, "the hold is the guide's ('%s')" % pacer.hold_reason())
	_check(face_state.get(&"mark", "") == PulseFace.MARK_HELD and is_equal_approx(pacer.clock.time_left(), 60.0)
		and face.time_line_text() == "‖ 1:00", "Pulse shows held with 60 s ('%s')" % face.time_line_text())
	# A Settings round trip keeps the hold.
	var state: Dictionary = board.call("get_resume_state")
	_check(state.get("guide_hold", false) == true, "the resume state carries guide_hold = true")
	await _free(board)
	board = await _make_board({"level_number": STEP, "resume": state})
	pacer = _ready_to_plan(board)
	face = _face_of(board)
	pacer.step(30.0)
	_check(pacer.hold_reason() == WavePacer.HOLD_GUIDE and pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), 60.0),
		"after Settings the clock is still held ('%s', %.1f s left)" % [pacer.hold_reason(), pacer.clock.time_left()])
	# The first placement starts the countdown: the stored solution's first
	# cell (the Kin is armed by itself: the level offers one type).
	var level: LevelData = _level_of(board)
	var first_pos: Array = level.solution[0]["actions"][0]["pos"] if not level.solution.is_empty() else [-1, -1]
	var target: Vector2i = Vector2i(int(first_pos[0]), int(first_pos[1]))
	_check(bool(board.call("place_operator_at", target)), "one placement on level %d (%s)" % [STEP, target])
	_check(pacer.hold_reason() != WavePacer.HOLD_GUIDE and not bool(board.call("guide_hold")), "the placement releases the hold ('%s')" % pacer.hold_reason())
	pacer.step(10.0)
	_check(is_equal_approx(pacer.clock.time_left(), 50.0), "10 s later 50 s are left (%.1f)" % pacer.clock.time_left())
	# Removing it does not hold again.
	_check(bool(board.call("remove_operator_at", target)), "the operator is removed")
	pacer.step(10.0)
	_check(pacer.hold_reason() != WavePacer.HOLD_GUIDE and is_equal_approx(pacer.clock.time_left(), 40.0),
		"a removal does not hold again: 40 s left (%.1f, '%s')" % [pacer.clock.time_left(), pacer.hold_reason()])
	# A Settings round trip after the release keeps it released.
	state = board.call("get_resume_state")
	_check(state.get("guide_hold", true) == false, "the resume state carries guide_hold = false after the placement")
	await _free(board)
	board = await _make_board({"level_number": STEP, "resume": state})
	pacer = _ready_to_plan(board)
	_check(pacer.hold_reason() != WavePacer.HOLD_GUIDE and not bool(board.call("guide_hold")), "after Settings the clock is not held again")
	# A restart (F5) holds again at 60 s.
	_check(bool(board.call("restart_level")), "restart_level()")
	pacer = _ready_to_plan(board)
	face = _face_of(board)
	pacer.step(10.0)
	face.refresh()
	_check(pacer.hold_reason() == WavePacer.HOLD_GUIDE and is_equal_approx(pacer.clock.time_left(), 60.0) and face.time_line_text() == "‖ 1:00",
		"a restart holds again at 60 s ('%s', '%s')" % [pacer.hold_reason(), face.time_line_text()])
	# Wave 2 is not held: the hold is wave 1's only.
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_check(_session_of(board).turn_index == 1 and not bool(board.call("guide_hold")) and pacer.hold_reason() != WavePacer.HOLD_GUIDE,
		"wave 2 has no guide hold ('%s')" % pacer.hold_reason())
	await _free(board)
	# At the timer setting Off there is no countdown to hold; a Settings visit
	# that turns the timer on before the first placement finds wave 1 held
	# (final review F1: the resume state keeps the raw hold).
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_OFF)
	board = await _make_board({"level_number": STEP})
	pacer = _ready_to_plan(board)
	_check(not bool(board.call("guide_hold")), "at Off level %d has no guide hold to show" % STEP)
	state = board.call("get_resume_state")
	_check(state.get("guide_hold", false) == true, "at Off the resume state still carries the hold")
	await _free(board)
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	board = await _make_board({"level_number": STEP, "resume": state})
	pacer = _ready_to_plan(board)
	pacer.step(30.0)
	_check(bool(board.call("guide_hold")) and pacer.hold_reason() == WavePacer.HOLD_GUIDE and pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), 60.0),
		"Off -> Standard in Settings: wave 1's countdown is held at 60 s ('%s', %.1f s left)" % [pacer.hold_reason(), pacer.clock.time_left()])
	await _free(board)
	# Level 1 is guided (the glow) but has no countdown: no hold.
	board = await _make_board({"level_number": 1})
	pacer = _ready_to_plan(board)
	_check(board.call("guide_cell") != Vector2i(-1, -1) and not bool(board.call("guide_hold")) and pacer.hold_reason() != WavePacer.HOLD_GUIDE
		and not pacer.clock.is_auto(), "level 1: the glow, no countdown and no guide hold ('%s')" % pacer.hold_reason())
	await _free(board)
	# Level 15 has a countdown but is not the countdown step: no hold, the
	# pulse fires with no placement.
	board = await _make_board({"level_number": STEP + 1})
	pacer = _ready_to_plan(board)
	_check(not bool(board.call("guide_hold")) and pacer.hold_reason() != WavePacer.HOLD_GUIDE, "level %d has no guide hold" % (STEP + 1))
	pacer.step(61.0)
	_check(pacer.fired_count == 1, "level %d: the pulse fires once with no placement (%d)" % [STEP + 1, pacer.fired_count])
	board.call("skip_replay")
	await _free(board)
	_check_no_errors("in the guide hold tests")


## A board on level `n` whose own frame loop and whose pacer's are stopped
## before the first frame, so the follow-me demo moves only with
## board._process(delta) and the clock only with WavePacer.step().
func _follow_board(n: int) -> Control:
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", {"level_number": n})
	root.add_child(board)
	board.set_process(false)
	_pacer_of(board).set_process(false)
	await _frames(2)
	return board


## Runs the board's frame loop by hand through the quiet time a due
## follow-me demo waits for (GameBoard.FOLLOW_QUIET_SEC after the game's
## last announcement), then one frame more: the demo starts in that frame.
func _follow_start(board: Control) -> void:
	var quiet: float = GameBoardScript.FOLLOW_QUIET_SEC
	while quiet > 0.0001:
		board.call("_process", 1.0 / 60.0)
		quiet -= 1.0 / 60.0
	board.call("_process", 1.0 / 60.0)


## The announcements since `from` that start with "Follow me.".
func _follow_said(from: int) -> int:
	var count: int = 0
	for index: int in range(from, _announced.size()):
		if _announced[index].begins_with("Follow me."):
			count += 1
	return count


## Spec 15.36 as amended 2026-12-11: the follow-me demo (levels 1-28 after a
## try that was not won) holds the clock only while its animation plays
## (WavePacer.HOLD_FOLLOW). Nothing fires in that time however long the
## pacer is stepped; once it is over the wave's usual time runs and the
## pulse fires once, with the player's repeat not held. Reduced motion has no
## animation, so no hold at all.
func _test_follow_hold() -> void:
	_section("follow me: the clock waits for the demo animation only")
	const FRAME: float = 1.0 / 60.0
	# Level 16 (two Kins in wave 1): a timed level of 1-28 that is not the
	# countdown step, whose guide hold would be asked first (first world
	# Part A moved it to level 14).
	const LEVEL: int = 16
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	_settings.call("set_reduced_motion", false)
	_reset_saves()
	_saves.call("note_fail", LEVEL)
	var from: int = _announced.size()
	var board: Control = await _follow_board(LEVEL)
	var pacer: WavePacer = _pacer_of(board)
	var face: PulseFace = _face_of(board)
	_check(bool(board.call("follow_active")) and not bool(board.call("follow_hold")) and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"level %d after one fail: the demo is due, nothing is held before the board's first frame ('%s')" % [LEVEL, pacer.hold_reason()])
	# The demo waits for the quiet time after the level's entry line and
	# cue; nothing is held meanwhile, so the clock would run.
	board.call("_process", FRAME)
	_check(not bool(board.call("follow_hold")) and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"the board's first frame starts nothing yet: the entry line and the cue are heard first ('%s')" % pacer.hold_reason())
	_follow_start(board)
	_check(bool(board.call("follow_hold")) and pacer.hold_reason() == WavePacer.HOLD_FOLLOW,
		"after the quiet time the animation starts and the hold is the demo's ('%s')" % pacer.hold_reason())
	var pulses_before: int = _pulses
	pacer.step(120.0)
	face.refresh()
	_check(pacer.fired_count == 0 and _pulses == pulses_before and not bool(board.call("is_replaying")),
		"no pulse after 120 s while the animation plays (%d fired)" % pacer.fired_count)
	_check(is_equal_approx(pacer.clock.time_left(), 60.0) and face.current_state().get(&"mark", "") == PulseFace.MARK_HELD and face.time_line_text() == "‖ 1:00",
		"Pulse shows held with the full 60 s ('%s', %.1f s left)" % [face.time_line_text(), pacer.clock.time_left()])
	# Half way through it is still held, for however long the pacer is stepped.
	var seconds: float = FollowPlan.duration(board.call("follow_steps_now"))
	var left: float = seconds * 0.5
	while left > 0.0001:
		board.call("_process", minf(0.05, left))
		left -= 0.05
	pacer.step(1000.0)
	_check(seconds > 0.5 and seconds < FollowPlan.MAX_SEC and bool(board.call("follow_hold")) and pacer.fired_count == 0
		and is_equal_approx(pacer.clock.time_left(), 60.0),
		"half way through its %.2f s, 1000 s more fire nothing (%d fired, %.1f s left)" % [seconds, pacer.fired_count, pacer.clock.time_left()])
	# The animation ends: the clock runs, the repeat is not held.
	left = seconds * 0.5 + 0.1
	while left > 0.0001:
		board.call("_process", minf(0.05, left))
		left -= 0.05
	_check(not bool(board.call("follow_hold")) and pacer.hold_reason() != WavePacer.HOLD_FOLLOW and (board.call("follow_marks_now") as Array).size() == 2,
		"after the animation the hold is gone and the two still marks stay ('%s')" % pacer.hold_reason())
	pacer.step(10.0)
	face.refresh()
	_check(is_equal_approx(pacer.clock.time_left(), 50.0) and face.current_state().get(&"mark", "") != PulseFace.MARK_HELD,
		"10 s later 50 s are left: the repeat is not held (%.1f, '%s')" % [pacer.clock.time_left(), face.time_line_text()])
	pacer.step(51.0)
	_check(pacer.fired_count == 1 and _pulses == pulses_before + 1, "after the usual 61 s the pulse fires once (%d)" % pacer.fired_count)
	_check(_follow_said(from) == 1, "the demo was announced once (%d)" % _follow_said(from))
	board.call("skip_replay")
	await _free(board)
	# Reduced motion: no animation, so the clock is never held.
	_settings.call("set_reduced_motion", true)
	_reset_saves()
	_saves.call("note_fail", LEVEL)
	from = _announced.size()
	board = await _follow_board(LEVEL)
	pacer = _pacer_of(board)
	_follow_start(board)
	_check(bool(board.call("follow_active")) and not bool(board.call("follow_hold")) and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"reduced motion: the demo is on and nothing is held ('%s')" % pacer.hold_reason())
	_check((board.call("follow_marks_now") as Array).size() == 2 and _follow_said(from) == 1,
		"reduced motion: the still marks and the announcement come together, after the quiet time (%d marks, %d said)" % [(board.call("follow_marks_now") as Array).size(), _follow_said(from)])
	pulses_before = _pulses
	pacer.step(10.0)
	board.call("_process", FRAME)
	_check(is_equal_approx(pacer.clock.time_left(), 50.0) and pacer.hold_reason() != WavePacer.HOLD_FOLLOW,
		"reduced motion: the countdown runs from the start (%.1f s left)" % pacer.clock.time_left())
	pacer.step(51.0)
	_check(pacer.fired_count == 1 and _pulses == pulses_before + 1, "reduced motion: the pulse fires once after 61 s (%d)" % pacer.fired_count)
	board.call("skip_replay")
	await _free(board)
	_settings.call("set_reduced_motion", false)
	_reset_saves()
	_check_no_errors("in the follow-me hold tests")


func _refusals(board: Control) -> int:
	var log: RefCounted = board.call("get_action_log")
	var count: int = 0
	for event: Dictionary in log.call("events"):
		if String(event.get("kind", event.get("k", ""))) == "refuse":
			count += 1
	return count


## Review Focus 5: the countdown reaches 0:00 while the player's hand is on
## the board (a drag, a hold to remove, a focused HUD button). The pulse
## fires once, the operator ends on its old cell or its drop cell, and the
## action log records no refusal.
func _test_auto_pulse_mid_drag() -> void:
	_section("the auto-pulse while the hand is on the board (level 29)")
	for case_name: String in ["drag", "hold", "button"]:
		var board: Control = await _make_board({"level_number": 29})
		var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
		board.set_process(false)
		var session: GameSession = _session_of(board)
		var from: Vector2i = Vector2i(-1, -1)
		var to: Vector2i = Vector2i(-1, -1)
		for y: int in session.grid.size.y:
			for x: int in session.grid.size.x:
				var pos: Vector2i = Vector2i(x, y)
				if not session.grid.is_free(pos):
					continue
				if from == Vector2i(-1, -1):
					from = pos
				elif to == Vector2i(-1, -1) and absi(pos.x - from.x) + absi(pos.y - from.y) > 1:
					to = pos
		var armed: int = int(board.call("get_armed_operator"))
		var placed: bool = armed >= 0 and bool(board.call("place_operator_at", from))
		_check(placed and session.get_operator(from) != null and to != Vector2i(-1, -1),
			"%s: a piece on %s, a free cell %s" % [case_name, from, to])
		if not placed:
			await _free(board)
			continue
		var from_px: Vector2 = (board.call("_cell_rect", from) as Rect2).get_center()
		var to_px: Vector2 = (board.call("_cell_rect", to) as Rect2).get_center()
		var refusals: int = _refusals(board)
		var pulses_before: int = _pulses
		match case_name:
			"drag":
				board.call("_pointer_press", from_px)
				board.call("_pointer_move", from_px.lerp(to_px, 0.5))
				board.call("_pointer_move", to_px)
				_check(bool(board.get("_dragging")), "drag: the operator is being dragged")
			"hold":
				board.call("_pointer_press", from_px)
				board.call("_process", 0.45)
				_check(float(board.call("hold_ring_progress")) > 0.0, "hold: the hold ring is filling")
			"button":
				var hud: Node = board.find_child("HUD", true, false)
				var restart: Button = hud.get("restart_button")
				restart.grab_focus()
				_check(restart.has_focus(), "button: Restart has the focus")
		pacer.step(float(AUTO_SECONDS) + 0.5)
		_check(pacer.fired_count == 1 and _pulses == pulses_before + 1 and bool(board.call("is_replaying")),
			"%s: at 0:00 the pulse fires once (%d)" % [case_name, _pulses - pulses_before])
		# The hand lets go after the pulse.
		match case_name:
			"drag":
				board.call("_pointer_move", to_px + Vector2(1.0, 0.0))
				board.call("_pointer_release", to_px, false)
			"hold":
				board.call("_process", 0.2)
				board.call("_pointer_release", from_px, false)
		pacer.step(1.0)
		board.call("skip_replay")
		pacer.step(1.0)
		var on_old: bool = session.get_operator(from) != null
		var on_drop: bool = session.get_operator(to) != null
		_check(on_old != on_drop, "%s: the operator ends on its old cell or its drop cell (old %s, drop %s)" % [case_name, on_old, on_drop])
		_check(pacer.fired_count == 1 and _pulses == pulses_before + 1, "%s: still one pulse" % case_name)
		_check(_refusals(board) == refusals, "%s: the action log has no refusal (%d -> %d)" % [case_name, refusals, _refusals(board)])
		board.set_process(true)
		await _free(board)
	_check_no_errors("with the auto-pulse while the hand is on the board")


func _test_reduced_motion() -> void:
	_section("reduced motion")
	_settings.call("set_reduced_motion", true)
	var board: Control = await _make_board({"level_number": TIMED_LEVEL})
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	var face: PulseFace = _face_of(board)
	pacer.step(0.4)  # wave 1: no break
	var first: float = float(face.current_state()[&"line"])
	pacer.step(0.3)
	var second: float = float(face.current_state()[&"line"])
	_check(PulseFace.line_look() == LookLevel.PULSE_LINE_STEP and is_equal_approx(first, second) and is_equal_approx(first, 1.0),
		"the line does not move within a second (%.3f)" % second)
	pacer.step(0.5)
	_check(is_equal_approx(float(face.current_state()[&"line"]), 19.0 / 20.0), "the line steps in whole seconds (%.3f)" % float(face.current_state()[&"line"]))
	_settings.call("set_reduced_motion", false)
	await _frames(1)
	_check(PulseFace.line_look() == LookLevel.PULSE_LINE_DRAIN and is_equal_approx(float(face.current_state()[&"line"]), pacer.clock.fraction_left()),
		"the line drains smoothly without reduced motion")
	await _free(board)
	_check_no_errors("in the reduced motion tests")


## Level 60 (a real timed level, 90 s) on a 1280x720 and a 960x540 frame,
## plain, with reduced motion, with high contrast, and with both: the
## seconds left are drawn on Pulse (PulseFace.draw_log), the line under them
## stays inside Pulse, its look comes from LookLevel.pulse_line() (a drain,
## whole-second steps under reduced motion), in high contrast the track has
## a 2 px line.control outline (>= 3:1 on Pulse's fill), and nothing the
## face draws leaves Pulse or the window; at font scale 2.0 too.
func _test_timed_level_looks() -> void:
	_section("level 60: the countdown on Pulse with reduced motion and high contrast")
	var modes: Array[Dictionary] = [
		{"name": "plain", "motion": false, "hc": false},
		{"name": "reduced motion", "motion": true, "hc": false},
		{"name": "high contrast", "motion": false, "hc": true},
		{"name": "reduced motion + high contrast", "motion": true, "hc": true},
	]
	for frame_size: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]:
		for mode: Dictionary in modes:
			_settings.call("set_reduced_motion", bool(mode["motion"]))
			_settings.call("set_high_contrast", bool(mode["hc"]))
			var frame: Control = Control.new()
			frame.size = frame_size
			root.add_child(frame)
			var board: Control = await _make_board({"level_number": TIMED_LEVEL}, frame)
			var label: String = "%dx%d %s" % [int(frame_size.x), int(frame_size.y), mode["name"]]
			await _check_face_drawn(board, label, bool(mode["hc"]), bool(mode["motion"]))
			await _free(frame)
	_settings.call("set_reduced_motion", false)
	_settings.call("set_high_contrast", false)
	_settings.call("set_font_scale", 2.0)
	var big_frame: Control = Control.new()
	big_frame.size = Vector2(1280.0, 720.0)
	root.add_child(big_frame)
	var big: Control = await _make_board({"level_number": TIMED_LEVEL}, big_frame)
	await _check_face_drawn(big, "font scale 2.0", false, false)
	await _free(big_frame)
	_settings.call("set_font_scale", 1.0)
	_check_no_errors("in the level 60 look tests")


## One timed board's Pulse face as drawn, a little into wave 1's plan.
func _check_face_drawn(board: Control, label: String, high_contrast: bool, reduced: bool) -> void:
	var pacer: WavePacer = _ready_to_plan(board)
	var face: PulseFace = _face_of(board)
	var pulse_name: String = face.button.accessibility_name
	pacer.step(1.5)  # wave 1: no break
	face.record_draws = true
	face.refresh()
	face.button.queue_redraw()
	await _frames(1)
	var pulse: Button = face.button
	var box: Rect2 = Rect2(Vector2.ZERO, pulse.size)
	var seconds: String = WaveClock.clock_text(float(ceili(pacer.clock.time_left() - 0.0001)))
	var time: Dictionary = _drawn(face, "time")
	_check(face.is_auto() and pacer.clock.phase == WaveClock.PHASE_PLAN and String(time.get("text", "")) == seconds,
		"%s: the seconds left (%s) are drawn on Pulse ('%s')" % [label, seconds, String(time.get("text", ""))])
	var text_rect: Rect2 = Rect2()
	if not time.is_empty():
		var font: Font = PulseFace.time_font()
		var px: int = int(time["px"])
		var pos: Vector2 = time["pos"] as Vector2
		text_rect = Rect2(pos.x, pos.y - font.get_ascent(px), float(time["width"]), font.get_height(px))
	_check(text_rect.has_area() and box.grow(0.5).encloses(text_rect),
		"%s: the time is drawn inside Pulse (%s in %s)" % [label, str(text_rect), str(box)])
	_check(HudIcons.word_of(pulse) == "Pulse" and pulse.accessibility_name == pulse_name,
		"%s: Pulse keeps its word and name ('%s', '%s')" % [label, HudIcons.word_of(pulse), pulse.accessibility_name])
	# At font scale 2.0 the rail may scroll (as before the face), so only the
	# face's own drawing is checked there.
	var global: Rect2 = pulse.get_global_rect()
	if is_equal_approx(float(_settings.get("font_scale")), 1.0):
		_check(pulse.is_visible_in_tree() and Rect2(Vector2.ZERO, (board.get_parent() as Control).size).grow(0.5).encloses(global),
			"%s: Pulse is inside the window (%s)" % [label, str(global)])
	var track: Dictionary = _drawn(face, "track")
	var track_rect: Rect2 = track.get("rect", Rect2()) as Rect2
	_check(track_rect.has_area() and box.grow(0.5).encloses(track_rect.grow(float(PulseFace.TRACK_OUTLINE)))
		and track_rect.position.y >= text_rect.end.y - 0.5,
		"%s: the line is under the time, inside Pulse (%s)" % [label, str(track_rect)])
	var expected_look: StringName = LookLevel.PULSE_LINE_OUTLINED if high_contrast else (LookLevel.PULSE_LINE_STEP if reduced else LookLevel.PULSE_LINE_DRAIN)
	_check(PulseFace.line_look() == expected_look, "%s: the line's look is %s" % [label, PulseFace.line_look()])
	var outline: Dictionary = _drawn_track_outline(face.draw_log)
	if high_contrast:
		var drawn_edge: Color = outline.get("color", Color(0, 0, 0, 0)) as Color
		# The fill Pulse really has: light, or black while it is quiet.
		var fill: Color = (pulse.get_theme_stylebox(&"normal") as GlassPillBox).fill
		var ratio: float = UiStyle.contrast_ratio(drawn_edge, fill)
		if bool(board.get_node("HUD").call("pulse_quiet")):
			# A quiet Pulse is black with a white edge of its own: a second
			# white frame would run into it, so the track is a grey bar.
			var bar: Color = fill.blend(track.get("color", Color(0, 0, 0, 0)) as Color)
			_check(int(outline.get("sides", 0)) == 0 and UiStyle.contrast_ratio(bar, fill) >= 3.0,
				"%s: a quiet Pulse's track is a bar with no frame, %.2f:1" % [label, UiStyle.contrast_ratio(bar, fill)])
		else: _check(int(outline.get("sides", 0)) == 4 and (outline["frame"] as Rect2).is_equal_approx(track_rect.grow(2.0))
			and is_equal_approx(float(outline["thickness"]), 2.0)
			and drawn_edge == PulseFace.outline_color(fill, true) and ratio >= 3.0,
			"%s: the track has a 2 px outline (line.control, or Pulse's ink where it would not show), %.2f:1 on Pulse (%s)" % [label, ratio, str(outline)])
	else:
		_check(int(outline.get("sides", 0)) == 0, "%s: no outline outside high contrast" % label)
	face.record_draws = false


# ----------------------------------------------------------------------------
# Part 4: shell
# ----------------------------------------------------------------------------

func _test_setting_round_trip() -> void:
	_section("setting round trip")
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_VERY_LONG)
	_settings.call("flush")
	var config: ConfigFile = ConfigFile.new()
	_check(config.load(SCRATCH_SETTINGS) == OK and str(config.get_value("accessibility", "auto_pulse_timer", "")) == "very_long",
		"the setting is written to settings.cfg (scratch copy)")
	_settings.call("load_from_disk")
	_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_VERY_LONG, "and read back")
	config.set_value("accessibility", "auto_pulse_timer", "forever")
	config.save(SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_STANDARD, "an unknown value falls back to Standard")
	config.set_value("accessibility", "auto_pulse_timer", 12)
	config.save(SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_STANDARD, "a value of the wrong type falls back to Standard")
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_OFF)
	_settings.call("flush")
	_settings.call("load_from_disk")
	_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_OFF, "Off is stored too")
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	_settings.call("flush")
	_check_no_errors("in the setting round trip")


func _test_settings_screen() -> void:
	_section("settings screen")
	var packed: PackedScene = load(SETTINGS_SCENE) as PackedScene
	var screen: Control = packed.instantiate() as Control
	root.add_child(screen)
	await _frames(2)
	var option: OptionButton = screen.find_child("AutoPulseTimerOption", true, false) as OptionButton
	_check(option != null and screen.find_child("AutoPulseTimerRow", true, false) != null, "the settings have an Auto-pulse timer row")
	if option != null:
		var labels: PackedStringArray = PackedStringArray()
		for index: int in option.item_count:
			labels.append(option.get_item_text(index))
		_check(labels == PackedStringArray(["Standard", "Long (x2)", "Very long (x4)", "Off (I pulse myself)"]), "its choices: %s" % str(labels))
		_check(option.selected == 0 and option.accessibility_name == "Auto-pulse timer, Standard", "Standard is selected ('%s')" % option.accessibility_name)
		_check(option.focus_mode == Control.FOCUS_ALL and option.custom_minimum_size.y >= 44.0, "it is keyboard focusable and a touch-size target")
		option.select(3)
		option.item_selected.emit(3)
		_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_OFF and option.accessibility_name.ends_with("Off (I pulse myself)"),
			"choosing Off changes the setting ('%s')" % option.accessibility_name)
		_settings.call("set_font_scale", 2.0)
		await _frames(1)
		_check(option.selected == 3, "the choice survives a font-scale change")
		_settings.call("set_font_scale", 1.0)
		option.select(0)
		option.item_selected.emit(0)
		_check(_settings.get("auto_pulse_timer") == WaveClock.TIMER_STANDARD, "back to Standard")
	await _free(screen)
	_check_no_errors("on the settings screen")


func _sample_timing() -> Dictionary:
	var clock: WaveClock = WaveClock.new()
	clock.configure(2, 0)
	clock.begin_wave(0)
	clock.advance(12.0)
	clock.mark_pulse()
	clock.advance(4.0)
	clock.mark_replay_done()
	clock.begin_wave(1)
	clock.advance(65.0)
	clock.mark_pulse()
	clock.advance(3.0)
	clock.finish()
	return clock.summary()


func _test_result_rows() -> void:
	_section("result screen time rows")
	var packed: PackedScene = load(COMPLETE_SCENE) as PackedScene
	for case: Dictionary in [
		{"name": "a win", "outcome": &"win", "stars": 3},
		{"name": "a failure", "outcome": &"incomplete", "stars": 0},
	]:
		for scale: float in [1.0, 2.0]:
			_settings.call("set_font_scale", scale)
			var screen: Control = packed.instantiate() as Control
			screen.call("setup", {"level_number": 1, "outcome": case["outcome"], "score": 100, "stars": case["stars"], "best_score": 100,
				"summary": {}, "timing": _sample_timing()})
			root.add_child(screen)
			await _frames(2)
			var grid: GridContainer = screen.find_child("WaveTimes", true, false) as GridContainer
			# A row is a sum; the heading says of what, a screen reader hears
			# the words.
			var texts: PackedStringArray = PackedStringArray()
			var spoken: PackedStringArray = PackedStringArray()
			if grid != null:
				for child: Node in grid.get_children():
					if child is Label:
						texts.append((child as Label).text.replace("\u2066", "").replace("\u2069", "").replace("\u00a0", " "))
						spoken.append((child as Label).accessibility_name)
			_check(texts.size() == 6 and texts[0] == "Wave 1" and texts[1] == "0:12 + 0:04 = 0:16"
				and texts[3] == "1:05 + 0:03 = 1:08" and texts[4] == "Total" and texts[5] == "1:17 + 0:07 = 1:24",
				"%s at font scale %.1f: time rows %s" % [case["name"], scale, str(texts)])
			_check(spoken.size() == 6 and spoken[0] == "Wave 1" and spoken[1] == "0:12 planning + 0:04 replay = 0:16"
				and spoken[4] == "Total time" and spoken[5] == "1:24 (planning 1:17, replay 0:07)",
				"%s at font scale %.1f: spoken time rows %s" % [case["name"], scale, str(spoken)])
			var heading: Label = screen.find_child("WaveTimesTitle", true, false) as Label
			_check(heading != null and heading.text == "Time: planning + pulse", "%s: the heading says what is added" % case["name"])
			var view: Rect2 = root.get_visible_rect()
			var rect: Rect2 = grid.get_global_rect() if grid != null else Rect2()
			_check(grid != null and rect.position.x >= -1.0 and rect.end.x <= view.size.x + 1.0,
				"%s at font scale %.1f: the rows fit the window width (%s in %s)" % [case["name"], scale, str(rect), str(view.size)])
			await _free(screen)
	_settings.call("set_font_scale", 1.0)
	for bad: Variant in [null, {}, "nope", {"waves": "x"}, {"waves": [1, "a"]}]:
		var screen: Control = packed.instantiate() as Control
		screen.call("setup", {"level_number": 1, "outcome": &"win", "score": 1, "stars": 1, "timing": bad})
		root.add_child(screen)
		await _frames(1)
		_check(screen.find_child("WaveTimes", true, false) == null, "no time rows for timing %s" % str(bad))
		await _free(screen)
	_check_no_errors("on the result screen")


## Main: game -> console hold -> Settings (timer changed there) -> back ->
## finish -> result screen with time rows.
func _test_through_main() -> void:
	_section("through Main")
	# Level 15: timed and not the countdown step (whose wave 1 clock waits
	# for the first placement, _test_guide_hold()).
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Control = packed.instantiate() as Control
	root.add_child(main)
	await _frames(3)
	_events.emit_signal(&"navigate", &"game", {"level_number": 15})
	await _frames(3)
	var board: Control = main.get(&"current_screen") as Control
	if board == null or _pacer_of(board) == null:
		_check(false, "Main opens the board")
		await _free(main)
		return
	var pacer: WavePacer = _inject_auto(board, AUTO_SECONDS)
	pacer.step(4.0)  # wave 1: no break
	var overlay: Node = main.get(&"debug_overlay") as Node
	if overlay != null and overlay.has_method(&"toggle_console") and OS.is_debug_build():
		overlay.call("toggle_console")
		await _frames(1)
		var left: float = pacer.clock.time_left()
		pacer.step(500.0)
		_check(pacer.hold_reason() == WavePacer.HOLD_CONSOLE and pacer.fired_count == 0 and is_equal_approx(pacer.clock.time_left(), left),
			"the debug console pauses the countdown (%s)" % pacer.hold_reason())
		overlay.call("toggle_console")
		await _frames(1)
	var state: Dictionary = board.call("get_resume_state")
	_events.emit_signal(&"navigate", &"settings", {"return_to": &"game", "return_params": {"level_number": 15, "resume": state}})
	await _frames(3)
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_OFF)
	var settings_screen: Node = main.get(&"current_screen") as Node
	settings_screen.call("handle_back")
	await _frames(3)
	board = main.get(&"current_screen") as Control
	pacer = _pacer_of(board)
	pacer.set_process(false)
	_check(pacer.clock.timer_mode == WaveClock.TIMER_OFF and absf(pacer.clock.plan_elapsed - 4.0) < 0.25,
		"back from Settings: the planning time is kept (%.1f s), the new setting applies" % pacer.clock.plan_elapsed)
	board.call("close_dialog")
	_navigations.clear()
	var session: GameSession = _session_of(board)
	while not session.is_finished:
		board.call("play_solution_step")
		pacer.step(2.0)
		board.call("start_pulse")
		board.call("skip_replay")
	board.call("skip_replay")
	await _frames(3)
	var complete: Node = main.get(&"current_screen") as Node
	var grid: GridContainer = complete.find_child("WaveTimes", true, false) as GridContainer if complete != null else null
	_check(grid != null and grid.get_child_count() == 2 * (session.turns_total + 1),
		"the result screen shows a row per wave and the total (%d labels)" % (grid.get_child_count() if grid != null else -1))
	if grid != null:
		var first_value: Label = grid.get_child(1) as Label
		_check(first_value != null and first_value.text.begins_with("\u20660:06\u00a0+"), "wave 1 kept its time across Settings ('%s')" % (first_value.text if first_value != null else ""))
	_settings.call("set_auto_pulse_timer", WaveClock.TIMER_STANDARD)
	await _free(main)
	_check_no_errors("through Main")
