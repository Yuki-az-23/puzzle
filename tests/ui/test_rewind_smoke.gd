extends SceneTree
## Headless smoke test of the rewind and its stamina (spec 15.19) on the real
## board.
##
##   godot --headless --path . --script res://tests/ui/test_rewind_smoke.gd
##
## Part 1, exact state. On level 10 (entropy), level 18 (a source inside the
## grid, a required combo) and level 21 (auto-pulse): play two waves of the
## stored solution, rewind one wave, and compare everything with what was
## recorded while planning wave 2 the first time, just before its pulse:
## score, stars, chaos, stock, operator layout, density delivered per
## collector, wave number, combos, the whole attempt record, the wave
## preview, and the HUD (wave readout, score, combo goals, gauge, wave list,
## collectors) and the WavePacer's clock. Then the same for "back to wave 1" from wave 3, and the
## level is played to its end from there: it ends with the stored solution's
## score and stars, so nothing of an undone wave was kept. On level 21 the
## countdown of the wave returned to starts again (break, full time) and
## fires exactly once.
## Part 2, refusals: on wave 1, during the replay, after the end, under a
## dialog, with no stamina, and "to wave 1" with 1 stamina; each changes
## nothing and says why.
## Part 3, stamina: the costs, the furthest-wave recovery (announced), that
## rewinding and replaying a wave gives nothing back, that a restart starts a
## new attempt, and that stamina survives a level change.
## Part 4, the hint state comes back with the wave.
## Part 5, the controls: the Rewind button's tap, a hold released early
## (nothing happens), a full hold (wave 1), the To wave 1 button (no hold),
## the rewind key (tap and hold), a mouse press on the Rewind button that
## never reaches the board's own long press, the accessible texts, the 44 px
## targets at 1280x720 and 960x540, and the debug console's "stamina N".
## Part 6, look: the effect runs after a rewind, is over within 0.6 s, only
## gets weaker, and is absent under reduced motion and in high contrast
## (the rewind and its announcement still happen).
## Part 7, the result screen's "Rewinds used" row, and through Main: stamina,
## the furthest-wave mark and the rewind count survive the Settings round
## trip, and the count reaches the result screen.
##
## Time is driven with RewindControl.step(), RewindEffect.step() and
## WavePacer.step(), with their own frame loops off; nothing waits for real
## seconds. A check also fails when the engine logs an error. Exit code =
## number of failed checks (max 100). Progress and settings go to scratch
## files; the player's files are never written.

const GameSession := preload("res://src/systems/game_session.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const RewindEffect := preload("res://src/ui/rewind_effect.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const WavePacer := preload("res://src/main/wave_pacer.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const DebugCommands := preload("res://src/debug/debug_commands.gd")
const LevelComplete := preload("res://src/menus/level_complete.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const MAIN_SCENE: String = "res://src/main/main.tscn"
const COMPLETE_SCENE: String = "res://src/menus/level_complete.tscn"
const SCRATCH_SAVE: String = "user://test_rewind_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_rewind_settings.cfg"
const LEVEL_ENTROPY: int = 10
const LEVEL_INTERIOR: int = 18
const LEVEL_TIMED: int = 21
const LEVEL_PLAIN: int = 5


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
var _announced: PackedStringArray = PackedStringArray()
var _navigations: Array[Dictionary] = []
var _rewound: Array[Dictionary] = []
var _stamina: RewindStamina = null


func _initialize() -> void:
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
	print("=== rewind smoke test ===")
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
	_saves.call("reset_progress")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_stamina = _levels.get("rewind_stamina") as RewindStamina
	_check(_stamina != null and _stamina.stamina == RewindStamina.MAX_STAMINA, "LevelManager holds the stamina; a new run starts with 3")
	_check(not (ProjectSettings.get_setting("autoload/RewindStamina", "") as String).length() > 0, "no autoload was added for it")
	if _stamina == null:
		_finish()
		return

	_events.connect("announce", func(text: String) -> void: _announced.append(text))
	_events.connect("navigate", func(screen: StringName, params: Dictionary) -> void:
		_navigations.append({"screen": screen, "params": params}))
	_events.connect("wave_rewound", func(turn: int, to_first: bool) -> void:
		_rewound.append({"turn": turn, "to_first": to_first}))

	for n: int in [LEVEL_ENTROPY, LEVEL_INTERIOR, LEVEL_TIMED]:
		await _test_exact_state(n)
	await _test_refusals()
	await _test_stamina()
	await _test_hint_state()
	await _test_controls()
	await _test_sizes(Vector2(1280.0, 720.0))
	await _test_sizes(Vector2(960.0, 540.0))
	await _test_look()
	await _test_result_row()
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

## A board on level `n` with its dialog closed and every frame loop that
## counts time turned off.
func _make_board(n: int, frame_size: Vector2 = Vector2(1280.0, 720.0)) -> Control:
	var frame: Control = Control.new()
	frame.name = "Frame"
	frame.size = frame_size
	root.add_child(frame)
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", {"level_number": n})
	frame.add_child(board)
	await _frames(3)
	board.call("close_dialog")
	_quiet(board)
	await _frames(2)
	return board


func _quiet(board: Control) -> void:
	_pacer_of(board).set_process(false)
	_control_of(board).set_process(false)
	_effect_of(board).set_process(false)


func _free_board(board: Control) -> void:
	var frame: Node = board.get_parent() if board != null and is_instance_valid(board) else null
	if frame != null and is_instance_valid(frame) and frame.name.begins_with("Frame"):
		frame.queue_free()
	elif board != null and is_instance_valid(board):
		board.queue_free()
	await _frames(2)


func _session_of(board: Control) -> GameSession:
	return board.get("session") as GameSession


func _pacer_of(board: Control) -> WavePacer:
	return board.get_node_or_null("WavePacer") as WavePacer


func _hud_of(board: Control) -> Control:
	return board.get_node_or_null("HUD") as Control


func _control_of(board: Control) -> RewindControl:
	return _hud_of(board).get("rewind_control") as RewindControl


func _effect_of(board: Control) -> RewindEffect:
	return board.call("get_rewind_effect") as RewindEffect


func _last_announcement() -> String:
	return _announced[_announced.size() - 1] if not _announced.is_empty() else ""


func _said(fragment: String, from: int = 0) -> bool:
	for index: int in range(from, _announced.size()):
		if _announced[index].contains(fragment):
			return true
	return false


## Everything a rewind must put back, read from the session and the HUD.
func _state(board: Control) -> Dictionary:
	var session: GameSession = _session_of(board)
	var hud: Control = _hud_of(board)
	var layout: Array = []
	for op: OperatorBase in session.operators_placed():
		layout.append(op.snapshot())
	var stock: Array[int] = []
	for op_type: int in GameTypes.OpType.size():
		stock.append(session.stock_remaining(op_type))
	var delivered: Array[int] = []
	for zone: Dictionary in session.zone_progress():
		delivered.append(int(zone["delivered"]))
	var indicator: WaveIndicator = hud.get("wave_indicator") as WaveIndicator
	var pacer: WavePacer = _pacer_of(board)
	return {
		"score": session.score,
		"stars": session.stars,
		"chaos": session.chaos,
		"stock": stock,
		"layout": layout,
		"delivered": delivered,
		"wave": session.turn_index,
		"phase": session.phase,
		"combos": session.combo_ids_triggered.duplicate(),
		"collected": session.collected_total,
		"lost": session.lost_total,
		"perfect": session.perfect_turns,
		"records": session.turn_records.size(),
		"attempt": session.get_attempt_record(),
		"summary": session.get_summary(),
		"preview": session.get_wave_preview(),
		"hud wave": indicator.current,
		"hud wave title": indicator.title_text(),
		"hud score": (hud.get("score_display") as Node).call("get_score"),
		"hud wave list": (hud.get("wave_preview") as Control).accessibility_name,
		"hud collectors": (hud.find_child("ZoneProgress", true, false) as Control).accessibility_name,
		"hud gauge shown": (hud.get("entropy_gauge") as Control).visible,
		"hud gauge chaos": (hud.get("entropy_gauge") as Node).call("get_chaos") if session.entropy_enabled else 0.0,
		"hud combos": (hud.get("combo_goals") as Control).accessibility_name,
		"hud combos shown": (hud.get("combo_goals") as Control).visible,
		"clock wave": pacer.clock.wave,
		"clock records": pacer.clock.records.size(),
		"mistake markers": (board.call("get_mistake_markers") as Array).size(),
	}


func _differences(got: Dictionary, want: Dictionary) -> PackedStringArray:
	var differing: PackedStringArray = PackedStringArray()
	for key: String in want:
		if got.get(key) != want[key]:
			differing.append("%s (%s, expected %s)" % [key, str(got.get(key)).left(60), str(want[key]).left(60)])
	return differing


## Applies the stored solution of the wave being planned, records the state
## and fires it. Returns the recorded state.
func _plan_and_pulse(board: Control, place: bool = true) -> Dictionary:
	if place:
		board.call("play_solution_step")
	var state: Dictionary = _state(board)
	board.call("start_pulse")
	board.call("skip_replay")
	return state


func _rewind_key(pressed: bool) -> InputEventKey:
	var keys: Array[Key] = KeyBindings.active().all_keys(KeyBindings.REWIND)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keys[0]
	event.keycode = keys[0]
	event.pressed = pressed
	return event


# ----------------------------------------------------------------------------
# Part 1: the state is exactly what it was
# ----------------------------------------------------------------------------

func _test_exact_state(n: int) -> void:
	_section("level %d: pulse, pulse, rewind" % n)
	# What the stored solution earns when nothing is rewound.
	var plain: Control = await _make_board(n)
	var plain_session: GameSession = _session_of(plain)
	while not plain_session.is_finished:
		_plan_and_pulse(plain)
	var want_score: int = plain_session.score
	var want_stars: int = plain_session.stars
	var want_outcome: StringName = plain_session.outcome
	await _free_board(plain)

	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	var board: Control = await _make_board(n)
	var session: GameSession = _session_of(board)
	var level: LevelData = board.get("level") as LevelData
	_check(session.turns_total >= 3, "level %d has at least 3 waves (%d)" % [n, session.turns_total])
	_check(level.entropy_enabled == (n != LEVEL_PLAIN), "level %d has entropy" % n)
	if n == LEVEL_INTERIOR:
		var inside: bool = false
		for source: LevelData.SourceDef in level.sources:
			if source.pos.x > 0 and source.pos.y > 0 and source.pos.x < level.grid_size.x - 1 and source.pos.y < level.grid_size.y - 1:
				inside = true
		_check(inside, "level %d has a source inside the grid" % n)
	if n == LEVEL_TIMED:
		_check(level.auto_pulse_seconds > 0 and _pacer_of(board).clock.is_auto(), "level %d counts down to an auto-pulse" % n)

	var planned: Array[Dictionary] = []
	planned.append(_plan_and_pulse(board))
	planned.append(_plan_and_pulse(board))
	_check(session.turn_index == 2 and session.score > 0, "two waves resolved: score %d, planning wave 3" % session.score)
	var score_after_two: int = session.score
	# Wave 3 is being planned with its own arrangement when the rewind comes.
	board.call("play_solution_step")
	_pacer_of(board).step(7.0)
	_announced.clear()
	_rewound.clear()
	var before: int = _stamina.stamina
	_check(bool(board.call("rewind", false)), "rewind(false) while planning wave 3")
	session = _session_of(board)
	var differing: PackedStringArray = _differences(_state(board), planned[1])
	_check(differing.is_empty(), "level %d: everything equals the planning of wave 2 the first time %s" % [n, str(differing)])
	_check(session.score < score_after_two and session.score == int(planned[1]["score"]),
		"the score of the undone wave is gone (%d, was %d)" % [session.score, score_after_two])
	_check(_stamina.stamina == before - RewindStamina.COST_ONE, "one wave back costs 1 stamina (%d left)" % _stamina.stamina)
	_check(_events.get("current_session") == session, "GameEvents.current_session is the rebuilt session")
	_check(_rewound.size() == 1 and int(_rewound[0]["turn"]) == 1 and not bool(_rewound[0]["to_first"]), "wave_rewound(1, false) was emitted once")
	var said: String = "Rewound to wave 2 of %d. Stamina %d of 3." % [session.turns_total, _stamina.stamina]
	_check(_said(said), "it is announced: '%s' (%s)" % [said, _last_announcement()])
	var clock: WaveClock = _pacer_of(board).clock
	_check(is_zero_approx(clock.plan_elapsed) and clock.records.size() == 1,
		"the planning time of wave 2 starts fresh (%.1f s, %d records)" % [clock.plan_elapsed, clock.records.size()])
	if n == LEVEL_TIMED:
		_check(clock.phase == WaveClock.PHASE_BREAK and is_zero_approx(clock.countdown_elapsed) and is_equal_approx(clock.time_left(), clock.limit),
			"the countdown of wave 2 starts again with its break (%s, %.0f s left)" % [clock.phase, clock.time_left()])

	# Forward again to wave 3, then back to wave 1.
	_plan_and_pulse(board, false)
	_check(_session_of(board).turn_index == 2 and _session_of(board).score == score_after_two,
		"wave 2 played again gives the same score (%d)" % _session_of(board).score)
	board.call("play_solution_step")
	_stamina.set_stamina(2)
	_announced.clear()
	_check(bool(board.call("rewind", true)), "rewind(true) while planning wave 3")
	session = _session_of(board)
	differing = _differences(_state(board), planned[0])
	_check(differing.is_empty(), "level %d: back to wave 1, everything equals its first planning %s" % [n, str(differing)])
	_check(session.score == 0 and session.turn_index == 0 and session.turn_records.is_empty() and not session.operators_placed().is_empty(),
		"wave 1 is planned again with the operators it was fired with (not a restart)")
	_check(_stamina.stamina == 0, "back to wave 1 costs 2 stamina (%d left)" % _stamina.stamina)
	_check(_said("Rewound to wave 1 of %d. Stamina 0 of 3." % session.turns_total), "it is announced (%s)" % _last_announcement())
	_check(not bool(board.call("can_rewind", false)) and board.call("rewind_refusal", false) == RewindStamina.REASON_FIRST_WAVE,
		"on wave 1 there is nothing to rewind to")

	# To the end from there: the stored solution's result, nothing more.
	if n == LEVEL_TIMED:
		var pacer: WavePacer = _pacer_of(board)
		var fired: int = pacer.fired_count
		pacer.step(WaveClock.BREAK_SECONDS + 0.5)
		pacer.step(float(level.auto_pulse_seconds) + 1.0)
		_check(pacer.fired_count == fired + 1 and bool(board.call("is_replaying")), "the countdown of the wave returned to fires the pulse")
		pacer.step(float(level.auto_pulse_seconds) + 1.0)
		_check(pacer.fired_count == fired + 1, "exactly once")
		board.call("skip_replay")
	else:
		_plan_and_pulse(board, false)
	session = _session_of(board)
	while not session.is_finished:
		_plan_and_pulse(board)
	_check(session.outcome == want_outcome and session.score == want_score and session.stars == want_stars,
		"played to the end after two rewinds: %s, score %d, %d stars (the stored solution: %d, %d)" % [session.outcome, session.score, session.stars, want_score, want_stars])
	_check(int(board.call("get_rewinds_used")) == 2, "two rewinds were counted (%d)" % int(board.call("get_rewinds_used")))
	_check_no_errors("on level %d" % n)
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 2: refusals
# ----------------------------------------------------------------------------

func _refused(board: Control, to_first: bool, reason: StringName, where: String) -> void:
	var session: GameSession = _session_of(board)
	var before: Dictionary = _state(board)
	var stamina_before: int = _stamina.stamina
	var used: int = _stamina.rewinds_used
	var from: int = _announced.size()
	var done: bool = board.call("rewind", to_first)
	var same: bool = _session_of(board) == session and _differences(_state(board), before).is_empty()
	_check(not done and same and _stamina.stamina == stamina_before and _stamina.rewinds_used == used
		and board.call("rewind_refusal", to_first) == reason,
		"%s: refused, nothing changed (%s)" % [where, board.call("rewind_refusal", to_first)])
	_check(_said(_stamina.refusal_text(reason, to_first), from), "%s: it says why ('%s')" % [where, _last_announcement()])


func _test_refusals() -> void:
	_section("refusals")
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	var board: Control = await _make_board(LEVEL_PLAIN)
	var session: GameSession = _session_of(board)
	_refused(board, false, RewindStamina.REASON_FIRST_WAVE, "wave 1")
	_refused(board, true, RewindStamina.REASON_FIRST_WAVE, "wave 1, to wave 1")
	_check(_control_of(board).rewind_button.disabled and _control_of(board).first_button.disabled, "both buttons are disabled on wave 1")
	_check(_control_of(board).rewind_button.accessibility_description.begins_with("This is wave 1"),
		"the disabled button says why ('%s')" % _control_of(board).rewind_button.accessibility_description.left(60))

	_plan_and_pulse(board)
	board.call("play_solution_step")
	board.call("start_pulse")
	_check(bool(board.call("is_replaying")), "a replay runs")
	_refused(board, false, RewindStamina.REASON_NOT_PLANNING, "during the replay")
	_check(_control_of(board).rewind_button.disabled, "the Rewind button is disabled during the replay")
	board.call("skip_replay")
	_check(not _control_of(board).rewind_button.disabled, "and enabled again while planning wave 3")

	_stamina.set_stamina(0)
	_refused(board, false, RewindStamina.REASON_NO_STAMINA, "no stamina")
	_check(_control_of(board).rewind_button.disabled and _control_of(board).rewind_button.accessibility_description.begins_with("Not enough stamina"),
		"the Rewind button is disabled and says so")
	_stamina.set_stamina(1)
	_refused(board, true, RewindStamina.REASON_NO_STAMINA, "1 stamina, to wave 1")
	_check(not _control_of(board).rewind_button.disabled and _control_of(board).first_button.disabled,
		"with 1 stamina Rewind is enabled, To wave 1 is not")

	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	if bool(board.call("open_tutorial")):
		_refused(board, false, RewindStamina.REASON_NOT_PLANNING, "under the tutorial")
		board.call("close_dialog")
	_check(bool(board.call("can_rewind", false)), "with the board free again a rewind is possible")

	while not session.is_finished:
		_plan_and_pulse(board)
	_check(session.is_finished and bool(board.call("is_ending")), "the level ended")
	_refused(board, false, RewindStamina.REASON_NOT_PLANNING, "after the end")
	_refused(board, true, RewindStamina.REASON_NOT_PLANNING, "after the end, to wave 1")
	_check_no_errors("in the refusals")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 3: stamina
# ----------------------------------------------------------------------------

func _test_stamina() -> void:
	_section("stamina")
	_stamina.set_stamina(0)
	var board: Control = await _make_board(LEVEL_PLAIN)
	_check(_stamina.attempt_level == LEVEL_PLAIN and _stamina.furthest == 0 and _stamina.stamina == 0,
		"a loaded level starts an attempt and keeps the stamina (%d)" % _stamina.stamina)
	_announced.clear()
	_plan_and_pulse(board)
	_check(_stamina.stamina == 1 and _said("Stamina back: 1 of 3."), "wave 1 resolved for the first time: +1, announced (%s)" % _last_announcement())
	_plan_and_pulse(board)
	_check(_stamina.stamina == 2 and _stamina.furthest == 2, "wave 2: +1 (%d)" % _stamina.stamina)
	_check(bool(board.call("rewind", false)) and _stamina.stamina == 1, "a rewind costs 1 (%d)" % _stamina.stamina)
	var from: int = _announced.size()
	_plan_and_pulse(board, false)
	_check(_stamina.stamina == 1 and not _said("Stamina back", from), "wave 2 again: nothing comes back")
	# Again and again: the same waves never pay.
	_check(bool(board.call("rewind", false)) and _stamina.stamina == 0, "another rewind: 0 left")
	_plan_and_pulse(board, false)
	_check(_stamina.stamina == 0 and not bool(board.call("can_rewind", false)), "it cannot be farmed: still 0 after replaying wave 2")
	_plan_and_pulse(board)
	_check(_stamina.stamina == 1 and _stamina.furthest == 3, "wave 3 is further than before: +1 (%d)" % _stamina.stamina)
	_check(int(board.call("get_rewinds_used")) == 2, "2 rewinds in this attempt")

	board.call("restart_level")
	_quiet(board)
	_check(_stamina.stamina == 1 and _stamina.furthest == 0 and int(board.call("get_rewinds_used")) == 0,
		"a restart is a new attempt: the stamina stays (%d), the mark and the count start again" % _stamina.stamina)
	_check(_session_of(board).operators_placed().is_empty(), "and, unlike a rewind to wave 1, it clears the board")
	await _free_board(board)

	var other: Control = await _make_board(LEVEL_ENTROPY)
	_check(other.call("get_stamina") == _stamina and _stamina.stamina == 1 and _stamina.attempt_level == LEVEL_ENTROPY,
		"another level uses the same stamina (%d of 3), not reset per level" % _stamina.stamina)
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	_plan_and_pulse(other)
	_check(_stamina.stamina == RewindStamina.MAX_STAMINA, "it never goes above 3")
	_check_no_errors("in the stamina rules")
	await _free_board(other)


# ----------------------------------------------------------------------------
# Part 4: the hint state
# ----------------------------------------------------------------------------

func _test_hint_state() -> void:
	_section("hint state")
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	var board: Control = await _make_board(LEVEL_PLAIN)
	_plan_and_pulse(board)
	# Wave 2: two presses of Hint, then its solution and the pulse.
	board.call("show_hint")
	board.call("show_hint")
	var hints_then: int = _session_of(board).hints_used
	var tier_then: int = board.get("_hint_max_tier")
	board.call("hide_hint")
	_check(hints_then >= 1, "hints were used while planning wave 2 (%d)" % hints_then)
	_plan_and_pulse(board)
	board.call("show_hint")
	_check(_session_of(board).hints_used > hints_then and bool(board.call("is_hint_visible")), "another hint on wave 3 (%d)" % _session_of(board).hints_used)
	_check(bool(board.call("rewind", false)), "rewind with a hint on screen")
	_check(not bool(board.call("is_hint_visible")), "the hint of the undone wave is hidden")
	_check(_session_of(board).hints_used == hints_then and int(board.get("_hint_max_tier")) == tier_then and int(board.get("_hint_turn")) == 1,
		"the hint count and tier are those of wave 2's planning (%d hints)" % _session_of(board).hints_used)
	_check(_session_of(board).get_summary()["hints_used"] == hints_then, "and so is the summary")
	_check_no_errors("in the hint state")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 5: the controls
# ----------------------------------------------------------------------------

## A board on LEVEL_PLAIN planning wave 3 with full stamina.
func _board_on_wave_three() -> Control:
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	var board: Control = await _make_board(LEVEL_PLAIN)
	_plan_and_pulse(board)
	_plan_and_pulse(board)
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	return board


func _test_controls() -> void:
	_section("controls: tap, hold, To wave 1, key")
	var board: Control = await _board_on_wave_three()
	var control: RewindControl = _control_of(board)
	_check(control.rewind_button.accessibility_name == "Rewind" and control.first_button.accessibility_name == "To wave 1",
		"the two buttons are named Rewind and To wave 1")
	var description: String = control.rewind_button.accessibility_description
	_check(description.begins_with("Rewind one wave. Costs 1 stamina, 3 of 3 left. Hold, or use To wave 1, to go back to the first wave for 2."),
		"the description says what it does, costs and has left ('%s')" % description)
	var key: String = KeyBindings.keys_text(KeyBindings.REWIND)
	_check(not key.is_empty() and description.contains("Shortcut: %s" % key) and control.rewind_button.tooltip_text == description,
		"it names the rewind key as bound now (%s), and the tooltip says the same" % key)
	_check(control.first_button.accessibility_description.contains("Costs 2 stamina, 3 of 3 left."), "To wave 1 says its cost")
	_check(is_equal_approx(RewindStamina.HOLD_SECONDS, 0.7), "the hold is 0.7 s")

	# Tap.
	_check(control.press_begin() and control.is_holding(), "a press on Rewind starts")
	control.step(0.2)
	_check(is_zero_approx(control.hold_fraction()), "no bar during the tap time")
	control.press_end()
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2, "released at 0.2 s: one wave back (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	_plan_and_pulse(board, false)

	# A hold released early does nothing.
	var from: int = _announced.size()
	control.press_begin()
	control.step(0.25)
	control.step(0.25)
	_check(control.hold_fraction() > 0.4 and control.hold_fraction() < 0.6, "at 0.5 s the bar is half full (%.2f)" % control.hold_fraction())
	control.press_end()
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 2 and not control.is_holding() and is_zero_approx(control.hold_fraction()),
		"released at 0.5 s: cancelled, nothing rewound, nothing spent")
	_check(_said("Hold released early", from), "and it says so (%s)" % _last_announcement())

	# A full hold goes to wave 1, once.
	control.press_begin()
	control.step(0.35)
	_check(_session_of(board).turn_index == 2, "at 0.35 s nothing yet")
	control.step(0.36)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 0, "held 0.71 s: back to wave 1 for 2 stamina")
	control.step(1.0)
	control.press_end()
	_check(_session_of(board).turn_index == 0 and int(board.call("get_rewinds_used")) == 2, "holding on and releasing does nothing more")
	await _free_board(board)

	# The To wave 1 button: no hold needed.
	board = await _board_on_wave_three()
	control = _control_of(board)
	_check(not control.first_button.disabled, "To wave 1 is enabled on wave 3 with 3 stamina")
	control.first_button.pressed.emit()
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 1, "one activation of To wave 1 does what the hold does")
	_check(not _session_of(board).operators_placed().is_empty(), "the operators of wave 1 are on the board")
	await _free_board(board)

	# An activation without a press (a screen reader's click) is a tap.
	board = await _board_on_wave_three()
	control = _control_of(board)
	control.rewind_button.pressed.emit()
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2, "a click without a press on Rewind is a tap")
	await _free_board(board)

	# The rewind key.
	board = await _board_on_wave_three()
	control = _control_of(board)
	root.push_input(_rewind_key(true))
	_check(control.is_holding(), "the rewind key starts the same press")
	control.step(0.1)
	root.push_input(_rewind_key(false))
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2, "key tapped: one wave back")
	_plan_and_pulse(board, false)
	root.push_input(_rewind_key(true))
	control.step(0.4)
	control.step(0.4)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 0, "key held 0.8 s: back to wave 1")
	root.push_input(_rewind_key(false))
	_check(_session_of(board).turn_index == 0, "its release does nothing more")
	from = _announced.size()
	root.push_input(_rewind_key(true))
	root.push_input(_rewind_key(false))
	_check(_said("This is wave 1", from), "the key on wave 1 says why nothing happens (%s)" % _last_announcement())
	await _free_board(board)

	# A mouse / touch press on the Rewind button is the button's own: the
	# board's long press (remove operator, describe cell) never starts.
	board = await _board_on_wave_three()
	control = _control_of(board)
	var at: Vector2 = control.rewind_button.get_global_rect().get_center()
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(press, true)
	_check(control.is_holding(), "a mouse press on Rewind starts its hold")
	_check(not bool(board.get("_pointer_down")), "the board saw no press of its own")
	var operators: int = _session_of(board).operators_placed().size()
	for index: int in 8:
		board.call("_process", 0.1)
		control.step(0.1)
	_check(not bool(board.get("_long_press_done")), "the board's long press did not fire while the button was held")
	_check(_session_of(board).turn_index == 0, "the held button went back to wave 1")
	var release: InputEventMouseButton = press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	root.push_input(release, true)
	await _frames(1)
	_check(_session_of(board).turn_index == 0 and int(board.call("get_rewinds_used")) == 1 and operators > 0,
		"the release adds nothing (1 rewind)")
	await _free_board(board)

	# The debug console.
	board = await _board_on_wave_three()
	control = _control_of(board)
	var ctx: DebugCommands.Context = DebugCommands.make_context(_session_of(board), board, _saves, _levels, _events)
	var answer: String = DebugCommands.run("stamina 1", ctx)
	_check(_stamina.stamina == 1 and answer.contains("1 of 3"), "debug 'stamina 1' sets it (%s)" % answer)
	_check(control.first_button.disabled and not control.rewind_button.disabled and control.rewind_button.accessibility_description.contains("1 of 3 left"),
		"the HUD follows at once")
	_check(DebugCommands.run("stamina", ctx).contains("1 of 3") and _stamina.stamina == 1, "'stamina' alone prints it")
	_check(DebugCommands.run("stamina 7", ctx).contains("0-3") and _stamina.stamina == 1, "'stamina 7' is refused")
	_check_no_errors("in the controls")
	await _free_board(board)


func _test_sizes(frame_size: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame_size.x), roundi(frame_size.y)]
	_section("the rewind buttons at %s" % at)
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for n: int in [LEVEL_PLAIN, LEVEL_TIMED]:
			var board: Control = await _make_board(n, frame_size)
			var control: RewindControl = _control_of(board)
			var small: PackedStringArray = PackedStringArray()
			for button: Button in [control.rewind_button, control.first_button]:
				var rect: Rect2 = button.get_global_rect()
				if not button.is_visible_in_tree() or rect.size.x < 43.5 or rect.size.y < 43.5 or rect.end.x > frame_size.x + 0.5 or rect.end.y > frame_size.y + 0.5:
					small.append("%s %s" % [button.name, str(rect)])
			_check(small.is_empty(), "level %d %s font %.1f: both buttons are on screen and at least 44 x 44 %s" % [n, at, scale, str(small)])
			var need: Vector2 = control.wide_size() if control.wide else control.narrow_size()
			_check(control.rewind_button.size.x >= need.x - 0.5 and control.rewind_button.size.y >= need.y - 0.5,
				"level %d %s font %.1f: the pips and the number fit on the button (%s, needs %s)" % [n, at, scale, str(control.rewind_button.size), str(need)])
			var hud: Control = _hud_of(board)
			var last: Control = hud.call("last_focus") as Control
			_check(last == hud.get("settings_button"), "level %d %s font %.1f: Settings is still the last control of the Tab order" % [n, at, scale])
			await _free_board(board)
	_settings.call("set_font_scale", 1.0)
	_check_no_errors("at %s" % at)


# ----------------------------------------------------------------------------
# Part 6: look
# ----------------------------------------------------------------------------

func _test_look() -> void:
	_section("look: the effect, reduced motion, high contrast")
	_check(RewindEffect.DURATION <= 0.6, "the effect lasts at most 0.6 s (%.2f)" % RewindEffect.DURATION)
	_check(RewindEffect.SPLIT_PX <= 6.0 and RewindEffect.MAX_ALPHA <= 0.35, "a few px, faint (%.0f px, alpha %.2f)" % [RewindEffect.SPLIT_PX, RewindEffect.MAX_ALPHA])
	var board: Control = await _board_on_wave_three()
	var effect: RewindEffect = _effect_of(board)
	_check(not effect.is_playing() and not effect.visible, "nothing is shown before a rewind")
	board.call("rewind", false)
	_check(effect.is_playing() and effect.visible and effect.time_left() <= 0.6, "a rewind starts the effect (%.2f s)" % effect.time_left())
	await _frames(2)
	_check(effect.draw_calls > 0 and effect.peak_alpha <= RewindEffect.MAX_ALPHA + 0.001,
		"it draws thin lines only (%d lines, strongest alpha %.2f)" % [effect.draw_calls, effect.peak_alpha])
	var last: float = effect.strength()
	var only_weaker: bool = true
	for index: int in 4:
		effect.step(0.1)
		if effect.strength() > last:
			only_weaker = false
		last = effect.strength()
	_check(only_weaker and effect.is_playing(), "it only gets weaker (no flash, no pulse): %.2f after 0.4 s" % last)
	effect.step(0.11)
	_check(not effect.is_playing() and not effect.visible, "after 0.51 s it is gone")
	await _frames(1)
	_check(effect.draw_calls == 0, "and draws nothing")
	_plan_and_pulse(board, false)

	_settings.call("set_reduced_motion", true)
	var from: int = _announced.size()
	_check(bool(board.call("rewind", false)), "a rewind under reduced motion")
	_check(not effect.is_playing() and not effect.visible, "reduced motion: no effect at all")
	_check(_said("Rewound to wave 2", from), "the announcement is still made (%s)" % _last_announcement())
	_settings.call("set_reduced_motion", false)
	await _free_board(board)

	board = await _board_on_wave_three()
	effect = _effect_of(board)
	_settings.call("set_high_contrast", true)
	_check(bool(board.call("rewind", false)) and not effect.is_playing() and not effect.visible, "high contrast: no effect at all")
	_settings.call("set_high_contrast", false)
	_plan_and_pulse(board, false)
	# Switching reduced motion on while it runs stops it.
	board.call("rewind", false)
	_check(effect.is_playing(), "the effect runs again with both settings off")
	_settings.call("set_reduced_motion", true)
	effect.step(0.01)
	_check(not effect.is_playing(), "turning reduced motion on stops a running effect")
	_settings.call("set_reduced_motion", false)
	_check_no_errors("in the look")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 7: the result screen, and through Main
# ----------------------------------------------------------------------------

func _find_row(root_node: Node, label: String) -> String:
	var grid: GridContainer = root_node.find_child("Breakdown", true, false) as GridContainer
	if grid == null:
		return ""
	for index: int in range(0, grid.get_child_count() - 1, 2):
		var key: Label = grid.get_child(index) as Label
		var value: Label = grid.get_child(index + 1) as Label
		if key != null and value != null and key.text == label:
			return value.text
	return ""


func _test_result_row() -> void:
	_section("result screen: Rewinds used")
	var rows: Array[PackedStringArray] = LevelComplete.breakdown_rows({}, 2)
	_check(rows.size() == 1 and rows[0][0] == "Rewinds used" and rows[0][1] == "2", "breakdown_rows() adds the row when N > 0")
	_check(LevelComplete.breakdown_rows({}, 0).is_empty(), "and none for 0")
	for used: int in [3, 0]:
		var packed: PackedScene = load(COMPLETE_SCENE) as PackedScene
		var screen: Control = packed.instantiate() as Control
		screen.call("setup", {
			"level_number": 2, "outcome": &"win", "score": 900, "stars": 2, "best_score": 900,
			"summary": {"level_number": 2, "turns_played": 3, "turns_total": 3, "collected_total": 6, "lost_total": 0},
			"rewinds_used": used,
		})
		root.add_child(screen)
		await _frames(3)
		var value: String = _find_row(screen, "Rewinds used")
		if used > 0:
			_check(value == str(used), "the summary shows 'Rewinds used' %d ('%s')" % [used, value])
			_check(int(screen.get("stars")) == 2 and int(screen.get("score")) == 900, "stars and score are what the board sent")
		else:
			_check(value.is_empty(), "no row without rewinds")
		screen.queue_free()
		await _frames(2)
	_check_no_errors("on the result screen")


func _test_through_main() -> void:
	_section("through Main: Settings round trip, result screen")
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Control = packed.instantiate() as Control
	root.add_child(main)
	await _frames(3)
	_events.emit_signal(&"navigate", &"game", {"level_number": LEVEL_PLAIN})
	await _frames(3)
	var board: Control = main.get(&"current_screen") as Control
	if board == null or _pacer_of(board) == null:
		_check(false, "Main opens the board")
		main.queue_free()
		await _frames(2)
		return
	board.call("close_dialog")
	_quiet(board)
	_plan_and_pulse(board)
	_plan_and_pulse(board)
	_stamina.set_stamina(2)
	board.call("rewind", false)
	_check(_stamina.stamina == 1 and _stamina.furthest == 2 and _stamina.rewinds_used == 1, "two waves, one rewind: 1 stamina, mark 2, 1 rewind")
	var planned: Dictionary = _state(board)
	var state: Dictionary = board.call("get_resume_state")
	_events.emit_signal(&"navigate", &"settings", {"return_to": &"game", "return_params": {"level_number": LEVEL_PLAIN, "resume": state}})
	await _frames(3)
	_check(_stamina.stamina == 1, "on the Settings screen the stamina is still 1")
	var settings_screen: Node = main.get(&"current_screen") as Node
	settings_screen.call("handle_back")
	await _frames(3)
	board = main.get(&"current_screen") as Control
	_quiet(board)
	board.call("close_dialog")
	_check(board.call("get_stamina") == _stamina and _stamina.stamina == 1 and _stamina.furthest == 2 and int(board.call("get_rewinds_used")) == 1,
		"back from Settings: stamina %d, mark %d, %d rewind" % [_stamina.stamina, _stamina.furthest, int(board.call("get_rewinds_used"))])
	var differing: PackedStringArray = _differences(_state(board), planned)
	differing = PackedStringArray(Array(differing).filter(func(entry: String) -> bool: return not entry.begins_with("clock ")))
	_check(differing.is_empty(), "the resumed board is the wave that was rewound to %s" % str(differing))
	_plan_and_pulse(board, false)
	_check(_stamina.stamina == 1, "wave 2 after Settings is not new: nothing comes back")
	_check(bool(board.call("rewind", true)) == false and board.call("rewind_refusal", true) == RewindStamina.REASON_NO_STAMINA,
		"to wave 1 is refused with 1 stamina")
	_check(bool(board.call("rewind", false)) and _session_of(board).turn_index == 1, "a rewind works after the round trip (the recorded layouts came along)")
	_plan_and_pulse(board, false)
	var session: GameSession = _session_of(board)
	_navigations.clear()
	while not session.is_finished:
		_plan_and_pulse(board)
	board.call("skip_replay")
	await _frames(3)
	var sent: Dictionary = {}
	for entry: Dictionary in _navigations:
		if entry["screen"] == &"level_complete":
			sent = entry["params"]
	_check(int(sent.get("rewinds_used", -1)) == 2, "the navigation carries rewinds_used = 2 (%s)" % str(sent.get("rewinds_used")))
	_check(sent.get("rewinds_used") is int, "as plain data")
	var complete: Node = main.get(&"current_screen") as Node
	_check(complete != null and _find_row(complete, "Rewinds used") == "2", "the result screen shows 'Rewinds used' 2")
	_check(session.outcome == GameTypes.OUTCOME_WIN and int(sent.get("stars", 0)) == session.stars, "the stars are the session's (%d)" % session.stars)
	main.queue_free()
	await _frames(2)
	_check_no_errors("through Main")
