extends SceneTree
## Headless smoke test of the rewind and its stamina (spec 15.19) on the real
## board.
##
##   godot --headless --path . --script res://tests/ui/test_rewind_smoke.gd
##   ... -- --exact | --rules | --controls | --look | --main   (one part)
##
## Part 1, exact state. On level 44 (entropy), level 55 (a source inside the
## grid, a required combo) and level 60 (auto-pulse): play two waves of the
## stored solution, rewind one wave, and compare everything with what was
## recorded while planning wave 2 the first time, just before its pulse:
## score, stars, chaos, stock, operator layout, density delivered per
## collector, wave number, combos, the whole attempt record, the wave
## preview, and the HUD (wave readout, score, combo goals, gauge,
## collectors), the WavePacer's clock, and what the screen reader and the
## eye get from the board itself: the board's accessibility_description, the
## name and description of every focusable cell, the path-preview data
## (segments, ends, heat), the result banner's visibility, the selection, the
## operator views drawn as selected and whether Rotate / Remove are enabled.
## Then the same for "back to wave 1" from wave 3, and the
## level is played to its end from there: it ends with the stored solution's
## score and stars, so nothing of an undone wave was kept. On level 60 the
## countdown of the wave returned to starts again (break, full time) and
## fires exactly once.
## Then the waiting marks (spec 15.29, _test_waiting_marks()): on level 57
## wave 1 leaves the waiting Observer unfed (one mark) and wave 2 too (two);
## a rewind to wave 2 shows one mark and need required + 1 again on the
## session, the HUD row (marks, accessible description) and the board cell
## (marks, need), and back to wave 1 none.
## Part 2, refusals: on wave 1, during the replay, after the end, under a
## dialog, with no stamina, and "to wave 1" with 1 stamina; each changes
## nothing and says why. No wave follows the last pulse
## (_test_no_wave_follows(), on a phone held upright with the largest type,
## where the line has room for a short form only): a rewind refused while the
## last wave's pulse plays is the whole sentence in every length, never "Wait
## for the pulse to end.", and under the end banner it is only announced, so
## the line that says how the try ended stays; by the key, the disabled
## button and rewind(), each one rewind_refuse in the action log.
## The way back (_test_way_back(), levels 30, 31 and 34 with waves sent from
## an empty board): a try that can't be won names Rewind, and lights it, only
## where the wave before could still be won (wave 2); where that one was lost
## as well (wave 3) the line, the wave's spoken end and the hint name Restart
## and light it. A rewind from there lands on wave 2, whose line names Rewind
## again while it can be paid for.
## Part 3, stamina: the costs, the furthest-wave recovery (announced), that
## rewinding and replaying a wave gives nothing back, that a restart and a
## trip to another level and back give nothing either (the mark is kept per
## level for the whole launch), and that stamina survives a level change.
## On wave 2 the hold and To wave 1 cost 1, like the tap.
## Part 4, the hint state comes back with the wave. One rewind is made while
## the wave banner still shows and an operator placed only in the undone
## wave is selected: the banner hides, the selection clears, and the cell
## texts and the path preview are those of the wave returned to.
## Follow me (spec 15.30 as amended 2026-12-11, _test_follow_me_rewind()):
## on level 14 after one try that was not won, a rewind in the middle of
## wave 2's demo ends the animation and its hold; wave 1 comes back as it
## was fired, so on the stored line it is ready at once (the ready line,
## nothing replayed) and wave 2's demo plays again after the next pulse;
## with wave 1 fired one Kin short, wave 2 is quiet and the Rewind button
## brings back the demo of what is left of wave 1.
## Part 5, the controls: the Rewind button's tap, a release at 0.5 s (also a
## tap: any release before the hold completes), a full hold (wave 1), the To
## wave 1 button (no hold), the rewind key (tap and hold), a mouse press on
## the Rewind button that never reaches the board's own long press, the
## accessible texts, the 44 px targets at 1280x720 and 960x540, and the debug
## console's "stamina N". With real mouse events: a press that slides off
## the button never rewinds (held outside, released outside), sliding back
## starts the hold again, and a release inside is a tap; focus leaving the
## button during Space on it cancels. A lost key release (window focus out,
## the action no longer pressed) never becomes "to wave 1". A disabled
## button that is clicked says why on the status line and through the
## announcer, and To wave 1 shows its cost.
## Part 6, look: the effect runs after a rewind, is over within 0.6 s, only
## gets weaker, and is absent under reduced motion and in high contrast
## (the rewind and its announcement still happen). A rewind during the
## perfect-turn flood fades the flood out over 0.2 s (at once under reduced
## motion and in high contrast). A rewind while the replayed wave's light is
## still on the board lets the wave fall over 0.8 s (look port T5).
## Part 7, the result screen's "Rewinds used" row, and through Main: stamina,
## the furthest-wave mark, the rewind count and the recorded hint state of
## every wave survive the Settings round trip, and the count reaches the
## result screen.
##
## Time is driven with RewindControl.step(), RewindEffect.step(),
## CrystalField.step() and WavePacer.step(), with their own frame loops off;
## nothing waits for real seconds. Each part starts with a new RewindStamina
## on LevelManager ("a new launch"), because the per-level marks of one part
## would otherwise decide what the next one earns. A check also fails when the engine logs an error. Exit code =
## number of failed checks (max 100). Progress and settings go to scratch
## files; the player's files are never written.

const GameSession := preload("res://src/systems/game_session.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const RewindEffect := preload("res://src/ui/rewind_effect.gd")
const CrystalField := preload("res://src/ui/crystal_field.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const WavePacer := preload("res://src/main/wave_pacer.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const GameBoardScript := preload("res://src/main/game_board.gd")
const DebugCommands := preload("res://src/debug/debug_commands.gd")
const LevelComplete := preload("res://src/menus/level_complete.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const LitMark := preload("res://src/ui/lit_mark.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const MAIN_SCENE: String = "res://src/main/main.tscn"
const COMPLETE_SCENE: String = "res://src/menus/level_complete.tscn"
const SCRATCH_SAVE: String = "user://test_rewind_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_rewind_settings.cfg"
const LEVEL_ENTROPY: int = 44
const LEVEL_INTERIOR: int = 55
const LEVEL_TIMED: int = 60
## Rewind shows from level 30 (HudReveal; mobile audit 2026-12-22).
const LEVEL_PLAIN: int = 30
## A 12 by 10 grid: the wings at 1024x600 (design B.2).
const LEVEL_WINGS: int = 62
## A level whose stored solution leaves operators in stock while wave 3 is
## planned (with entropy), so one more can be placed there.
const LEVEL_SPARE: int = 51
## A level with a waiting Observer (spec 15.29), the Observer, and a line
## that leaves it unfed in waves 1 and 2 (the level goes on): wave 1 the
## Tide on the Frequency turn [1,1] and nothing on the Amplitude stream,
## wave 2 the Tide moved onto the Amplitude turn [4,7], where it absorbs
## the Amplitude. One list of actions per wave, applied to the session.
const LEVEL_WAITING: int = 57
const WAITING_ZONE: int = 1
const WAITING_UNFED: Array = [
	[{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"}],
	[{"op": "remove", "pos": [1, 1]}, {"op": "place", "type": "subtractor", "pos": [4, 7], "dir": "up"}],
]
const NO_CELL: Vector2i = Vector2i(-1, -1)
## No level has this many waves: a loop that plays "to the end" stops here
## instead of hanging when the session never finishes.
const WAVE_GUARD: int = 50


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
	# No pass here is about a first visit, which opens the tutorial since
	# spec 15.40: every board opens straight onto the grid.
	_saves.call("mark_all_tutorials_seen")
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

	# With a part's name only that part runs (the header); without one, all.
	var asked: PackedStringArray = OS.get_cmdline_user_args()
	if asked.is_empty() or asked.has("--exact"):
		for n: int in [LEVEL_ENTROPY, LEVEL_INTERIOR, LEVEL_TIMED]:
			await _test_exact_state(n)
	if asked.is_empty() or asked.has("--rules"):
		await _test_waiting_marks()
		await _test_refusals()
		await _test_no_wave_follows()
		await _test_way_back()
		await _test_stamina()
		await _test_wave_two_cost()
		await _test_hint_state()
		await _test_follow_me_rewind()
		await _test_views_after_rewind()
	if asked.is_empty() or asked.has("--controls"):
		await _test_controls()
		await _test_slide_off()
		await _test_refit_mid_press()
		await _test_refit_keeps_the_press()
		await _test_lost_tray_release()
		await _test_lost_release()
		await _test_disabled_says_why()
	if asked.is_empty() or asked.has("--look"):
		await _test_sizes(Vector2(1280.0, 720.0))
		await _test_sizes(Vector2(960.0, 540.0))
		await _test_look()
		await _test_rewind_fades_the_light()
	if asked.is_empty() or asked.has("--main"):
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
	if InputMap.has_action(KeyBindings.REWIND):
		Input.action_release(KeyBindings.REWIND)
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


## A new launch as far as the stamina goes: LevelManager gets a new
## RewindStamina (3 of 3, no level has a furthest-wave mark). Boards made
## after this use it.
func _fresh_stamina() -> void:
	_stamina = RewindStamina.new()
	_levels.set("rewind_stamina", _stamina)


## Plays the stored solution to the end of the level, at most WAVE_GUARD
## waves, reading the board's session again every wave (a rewind swaps it).
## Returns the session it ended on.
func _play_to_end(board: Control) -> GameSession:
	var session: GameSession = _session_of(board)
	for _wave: int in WAVE_GUARD:
		if session == null or session.is_finished:
			break
		_plan_and_pulse(board)
		session = _session_of(board)
	return session


func _banner_of(board: Control) -> Control:
	return board.find_child("Banner", true, false) as Control


func _status_of(board: Control) -> String:
	var label: Label = _hud_of(board).find_child("Status", true, false) as Label
	return label.text if label != null else ""


func _crystal_of(board: Control) -> CrystalField:
	return board.find_child("CrystalLayer", true, false) as CrystalField


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)


## The pointer moves to `at` with the left button still down.
func _mouse_drag(at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


## The rewind key goes down or up as it does for a player: the event reaches
## the board, and Input knows the action's state (the control asks it, so a
## lost release cannot run a hold on).
func _key(pressed: bool) -> void:
	if pressed:
		Input.action_press(KeyBindings.REWIND)
	else:
		Input.action_release(KeyBindings.REWIND)
	root.push_input(_rewind_key(pressed))


func _accept_key(pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = pressed
	root.push_input(event)


## Puts an operator on a cell that is free now (so it exists only in the wave
## being planned). Returns its cell, NO_CELL when the stock or the grid has
## no room.
func _place_extra(board: Control) -> Vector2i:
	var session: GameSession = _session_of(board)
	var level: LevelData = board.get("level") as LevelData
	for op_type: int in GameTypes.OpType.size():
		if session.stock_remaining(op_type) <= 0:
			continue
		for y: int in level.grid_size.y:
			for x: int in level.grid_size.x:
				var pos: Vector2i = Vector2i(x, y)
				if session.get_operator(pos) == null and session.can_place(op_type, pos) and bool(board.call("place_operator_at", pos, op_type)):
					return pos
	return NO_CELL


func _pacer_of(board: Control) -> WavePacer:
	return board.get_node_or_null("WavePacer") as WavePacer


func _hud_of(board: Control) -> Control:
	return board.find_child("HUD", true, false) as Control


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
	# What the board itself shows and says: the path preview, the rings and the
	# header's count of them (brought up to date the way the board's own frame
	# does it) and every focusable cell.
	board.call("_ensure_preview")
	board.call("_feed_observer_cells")
	var cell_texts: PackedStringArray = PackedStringArray()
	var cells: Dictionary = board.get("_cells")
	for pos: Vector2i in cells:
		var cell: Control = cells[pos] as Control
		if cell != null and cell.focus_mode != Control.FOCUS_NONE:
			cell_texts.append("%s: %s | %s" % [str(pos), cell.accessibility_name, cell.accessibility_description])
	var banner: Control = _banner_of(board)
	var selected_views: Array[Vector2i] = []
	var views: Dictionary = board.get("_op_views")
	for pos: Vector2i in views:
		if bool((views[pos] as Node).get("selected")):
			selected_views.append(pos)
	return {
		"selected views": selected_views,
		"board description": board.accessibility_description,
		"cell texts": cell_texts,
		"path segments": (board.get("_path_segments") as Array).duplicate(true),
		"path ends": (board.get("_path_ends") as Array).duplicate(true),
		"path heat": (board.get("_heat") as Dictionary).duplicate(),
		"banner shown": banner != null and banner.visible,
		"selected": board.call("get_selected_cell"),
		"score": session.score,
		"stars": session.stars,
		# The par chip (spec 15.38): the count it shows is the wave's own.
		"par used": int(board.call("par_used")),
		"par chip": int((hud.get("par_chip") as Control).call("used")),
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
		"hud wave description": (hud.get("wave_indicator") as Control).accessibility_description,
		"hud collectors": (hud.find_child("ObserversReadout", true, false) as Control).accessibility_name,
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
	# The banner of the wave before has run out by the time a wave is planned.
	board.call("_process", 10.0)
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
	var plain_session: GameSession = _play_to_end(plain)
	var want_score: int = plain_session.score
	var want_stars: int = plain_session.stars
	var want_outcome: StringName = plain_session.outcome
	await _free_board(plain)

	_fresh_stamina()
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
	var log_before: Array = _log_events(board)
	_check(bool(board.call("rewind", false)), "rewind(false) while planning wave 3")
	session = _session_of(board)
	# The action log (spec 15.28): the rewind is two more events, nothing is cut.
	var log_after: Array = _log_events(board)
	var played: Array = _log_kinds(log_after).filter(func(kind: Variant) -> bool: return kind != "skip")
	_check(log_after.size() == log_before.size() + 2 and log_after.slice(0, log_before.size()) == log_before and not log_before.is_empty(),
		"the action log keeps every event from before the rewind (%d) and gains two" % log_before.size())
	_check(played.size() >= 6 and played.slice(played.size() - 6) == ["pulse", "plan", "pulse", "plan", "rewind", "plan"],
		"it reads ..., pulse, plan, pulse, plan, rewind, plan (%s)" % [played.slice(maxi(0, played.size() - 6))])
	if log_after.size() >= 2:
		var rewind_event: Dictionary = log_after[-2]
		var plan_event: Dictionary = log_after[-1]
		_check(rewind_event.get("k") == "rewind" and rewind_event.get("to") == 2 and rewind_event.get("w") == 2 and plan_event.get("k") == "plan" and plan_event.get("w") == 2,
			"rewind {to: 2}, then plan, both on wave 2 (%s, %s)" % [rewind_event, plan_event])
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
	var par_before: int = int(board.call("par_used"))
	_check(bool(board.call("rewind", true)), "rewind(true) while planning wave 3")
	session = _session_of(board)
	var log_first: Array = _log_events(board)
	_check(log_first.size() >= 2 and (log_first[-2] as Dictionary).get("k") == "rewind" and (log_first[-2] as Dictionary).get("to") == 1
		and (log_first[-1] as Dictionary).get("k") == "plan" and (log_first[-1] as Dictionary).get("w") == 1,
		"back to wave 1 is rewind {to: 1}, then plan on wave 1, in the action log")
	differing = _differences(_state(board), planned[0])
	_check(differing.is_empty(), "level %d: back to wave 1, everything equals its first planning %s" % [n, str(differing)])
	_check(session.score == 0 and session.turn_index == 0 and session.turn_records.is_empty() and not session.operators_placed().is_empty(),
		"wave 1 is planned again with the operators it was fired with (not a restart)")
	_check(_stamina.stamina == 0, "back to wave 1 costs 2 stamina (%d left)" % _stamina.stamina)
	if n == LEVEL_ENTROPY:
		var chip: Control = _hud_of(board).get("par_chip") as Control
		_check(chip != null and chip.visible and int(chip.call("used")) == int(planned[0]["par chip"]) and int(chip.call("used")) == int(board.call("par_used")),
			"level %d: back to wave 1, the par chip counts wave 1's operators again (%d, wave 1 showed %d)" % [n, int(chip.call("used")) if chip != null else -1, int(planned[0]["par chip"])])
		_check(par_before > int(planned[0]["par chip"]), "level %d: wave 3 had raised the count first (%d)" % [n, par_before])
	_check(_said("Rewound to wave 1 of %d. Stamina 0 of 3." % session.turns_total), "it is announced (%s)" % _last_announcement())
	_check(not bool(board.call("can_rewind", false)) and board.call("rewind_refusal", false) == RewindStamina.REASON_FIRST_WAVE,
		"on wave 1 there is nothing to rewind to")

	# To the end from there: the stored solution's result, nothing more.
	if n == LEVEL_TIMED:
		var pacer: WavePacer = _pacer_of(board)
		var fired: int = pacer.fired_count
		_check(pacer.clock.wave == 0 and pacer.clock.phase == WaveClock.PHASE_PLAN and is_equal_approx(pacer.clock.time_left(), pacer.clock.limit),
			"back on wave 1 the countdown has no break before it (%s, %.0f s left)" % [pacer.clock.phase, pacer.clock.time_left()])
		pacer.step(0.5)
		pacer.step(float(level.auto_pulse_seconds) + 1.0)
		_check(pacer.fired_count == fired + 1 and bool(board.call("is_replaying")), "the countdown of the wave returned to fires the pulse")
		pacer.step(float(level.auto_pulse_seconds) + 1.0)
		_check(pacer.fired_count == fired + 1, "exactly once")
		board.call("skip_replay")
	else:
		_plan_and_pulse(board, false)
	session = _play_to_end(board)
	_check(session.outcome == want_outcome and session.score == want_score and session.stars == want_stars,
		"played to the end after two rewinds: %s, score %d, %d stars (the stored solution: %d, %d)" % [session.outcome, session.score, session.stars, want_score, want_stars])
	_check(int(board.call("get_rewinds_used")) == 2, "two rewinds were counted (%d)" % int(board.call("get_rewinds_used")))
	_check_no_errors("on level %d" % n)
	await _free_board(board)


## The marks, the need and the waiting sentence of the waiting Observer as
## the session, the HUD's Observers readout and the board cell show them.
func _waiting_shown(board: Control) -> Dictionary:
	var session: GameSession = _session_of(board)
	var hud: Control = _hud_of(board)
	var cells: Dictionary = board.get("_cells")
	var cell: Control = cells.get(session.level.collectors[WAITING_ZONE].pos) as Control
	var readout: Control = hud.get("observers_readout") as Control
	return {
		"session marks": session.zone_waiting(WAITING_ZONE),
		"session need": session.zone_need(WAITING_ZONE),
		"hud marks": int(hud.call("zone_waiting_marks", WAITING_ZONE)),
		# The readout speaks every Observer; its waiting sentence is there
		# only while an Observer waits.
		"hud sentence": (readout.accessibility_description if readout.accessibility_description.contains("has waited") else "") if readout != null else "?",
		"cell marks": int(cell.call("waiting_marks")) if cell != null else -1,
		"cell need": int(cell.get("need")) if cell != null else -1,
	}


func _test_waiting_marks() -> void:
	_section("level %d: waiting marks come back with the wave" % LEVEL_WAITING)
	_fresh_stamina()
	var board: Control = await _make_board(LEVEL_WAITING)
	var session: GameSession = _session_of(board)
	var required: int = session.level.collectors[WAITING_ZONE].required
	_check(session.level.collectors[WAITING_ZONE].waiting, "level %d's Observer %d waits" % [LEVEL_WAITING, WAITING_ZONE])
	var start: Dictionary = _waiting_shown(board)
	_check(session.apply_actions(WAITING_UNFED[0]), "wave 1's unfed board applies (%s)" % session.last_action_error)
	board.call("refresh_from_session")
	_plan_and_pulse(board, false)
	var after_one: Dictionary = _waiting_shown(board)
	_check(after_one["session marks"] == 1 and after_one["session need"] == required + 1, "wave 1 unfed: one mark, need %d (%s)" % [required + 1, after_one])
	session = _session_of(board)
	_check(session.apply_actions(WAITING_UNFED[1]), "wave 2's unfed board applies (%s)" % session.last_action_error)
	board.call("refresh_from_session")
	_plan_and_pulse(board, false)
	_check(not _session_of(board).is_finished, "level %d goes on to wave 3 after two unfed waves" % LEVEL_WAITING)
	var after_two: Dictionary = _waiting_shown(board)
	_check(after_two["session marks"] == 2, "wave 2 unfed: two marks (%s)" % after_two)
	for state: Dictionary in [after_one, after_two]:
		_check(state["hud marks"] == state["session marks"] and state["cell marks"] == state["session marks"] and state["cell need"] == state["session need"],
			"the HUD row and the cell show the session's marks (%s)" % state)
	_check(bool(board.call("rewind", false)), "rewind(false) while planning wave 3")
	await _frames(2)
	var differing: PackedStringArray = _differences(_waiting_shown(board), after_one)
	_check(differing.is_empty(), "back to wave 2: marks, need and sentence on the session, HUD and cell are wave 1's %s" % str(differing))
	_check(bool(board.call("rewind", true)), "rewind(true) while planning wave 2")
	await _frames(2)
	differing = _differences(_waiting_shown(board), start)
	_check(differing.is_empty() and int(start["session marks"]) == 0 and str(start["hud sentence"]).is_empty(),
		"back to wave 1: no mark, need %d, no waiting sentence %s" % [required, str(differing)])
	_check_no_errors("waiting marks on level %d" % LEVEL_WAITING)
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
	_check(_said(_stamina.refusal_text(reason, to_first, _session_of(board).turn_index), from), "%s: it says why ('%s')" % [where, _last_announcement()])


func _test_refusals() -> void:
	_section("refusals")
	_fresh_stamina()
	var board: Control = await _make_board(LEVEL_PLAIN)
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

	# The board's session is read again every wave and the loop is bounded: a
	# refused rewind that wrongly succeeds swaps the session, and this must
	# then fail, not hang.
	var session: GameSession = _play_to_end(board)
	_check(session.is_finished and bool(board.call("is_ending")), "the level ended")
	_refused(board, false, RewindStamina.REASON_NOT_PLANNING, "after the end")
	_refused(board, true, RewindStamina.REASON_NOT_PLANNING, "after the end, to wave 1")
	_check_no_errors("in the refusals")
	await _free_board(board)


## A rewind asked for in one of the three ways a player or a tool has: the
## rewind key, a click on the Rewind button (disabled here), rewind().
func _ask_rewind(board: Control, way: String) -> void:
	match way:
		"key":
			_key(true)
			_key(false)
		"button":
			var at: Vector2 = _control_of(board).rewind_button.get_global_rect().get_center()
			_mouse_button(at, true)
			_mouse_button(at, false)
		_:
			board.call("rewind", false)


## The action log's events since `from`: true when they are one rewind_refuse
## {why: not_planning}.
func _one_refusal(board: Control, from: int) -> bool:
	var added: Array = _log_events(board).slice(from)
	return added.size() == 1 and (added[0] as Dictionary).get("k") == "rewind_refuse" and (added[0] as Dictionary).get("why") == "not_planning"


## NO WAVE FOLLOWS: after the last wave's pulse nothing can be rewound, so a
## rewind refused there never tells the player to wait for the pulse's end,
## in any length of the line, and under the end banner it is only announced:
## the line that says how the try ended stays. On a phone held upright with
## the largest type, where the line has room for a short form only.
func _test_no_wave_follows() -> void:
	_section("refusals: no wave follows the last pulse")
	_fresh_stamina()
	var whole: String = "Rewind works only while you plan a wave."
	var wait: String = "Wait for the pulse to end."
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	_settings.call("set_font_scale", 2.0)
	var board: Control = await _make_board(LEVEL_PLAIN, Vector2(390.0, 664.0))
	_check(_control_of(board).rewind_button.is_visible_in_tree(), "level %d shows Rewind" % LEVEL_PLAIN)
	_plan_and_pulse(board)

	# Wave 2 of 3: another wave follows this pulse, so its end is worth the wait.
	board.call("play_solution_step")
	board.call("_process", 10.0)
	board.call("start_pulse")
	_key(true)
	_key(false)
	await _frames(1)
	_check(bool(board.call("is_replaying")) and not _session_of(board).is_finished and _status_of(board) == wait,
		"wave 2 of 3 plays: the line has room for the short form only, and a wave follows ('%s')" % _status_of(board))
	board.call("skip_replay")

	# Wave 3 of 3, the board held as wave 2 left it: the try ends, not won.
	board.call("_process", 10.0)
	board.call("start_pulse")
	var session: GameSession = _session_of(board)
	_check(bool(board.call("is_replaying")) and session.is_finished and not bool(board.call("is_ending")),
		"the last wave's pulse plays: the session has ended, the end banner has not come")
	for way: String in ["key", "button", "call"]:
		board.call("_set_status", "")
		var from: int = _announced.size()
		var logged: int = _log_events(board).size()
		_ask_rewind(board, way)
		await _frames(1)
		var line: Array = board.get("_line_last")
		_check(_status_of(board) == whole, "the last pulse plays, by %s: the line is the whole sentence ('%s')" % [way, _status_of(board)])
		_check(not line.has(wait), "by %s: no form of the line says to wait for the pulse (%s)" % [way, line])
		_check(_said(whole, from) and _one_refusal(board, logged), "by %s: it is announced, and one rewind_refuse {why: not_planning} is logged (%s)" % [way, _log_events(board).slice(logged)])
	_check(bool(board.call("is_replaying")) and _session_of(board) == session, "nothing was rewound, and the pulse still plays")

	board.call("skip_replay")
	await _frames(1)
	var outcome: String = _status_of(board)
	_check(bool(board.call("is_ending")) and session.outcome != GameTypes.OUTCOME_WIN and not outcome.is_empty() and outcome != whole and outcome != wait,
		"the end banner stands, and the line says how the try ended ('%s')" % outcome)
	for way: String in ["key", "button", "call"]:
		var from: int = _announced.size()
		var logged: int = _log_events(board).size()
		_ask_rewind(board, way)
		await _frames(1)
		_check(_status_of(board) == outcome, "under the end banner, by %s: the line still says how the try ended ('%s')" % [way, _status_of(board)])
		_check(_said(whole, from) and _one_refusal(board, logged), "by %s: the refusal is announced, and one rewind_refuse {why: not_planning} is logged (%s)" % [way, _log_events(board).slice(logged)])
	_check(bool(board.call("is_ending")) and _session_of(board) == session, "nothing was rewound, and the banner still stands")
	await _free_board(board)
	_settings.call("set_font_scale", 1.0)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_check_no_errors("where no wave follows")


## True while `button` wears the lit mark (Hud.set_way_back()).
func _is_lit(button: Button) -> bool:
	return (LitMark.of(button) as LitMark).lit


## THE WAY BACK: a try that can't be won any more names Rewind, and lights
## it, only where the wave before this one could still be won. Where that one
## was lost as well, a rewind costs stamina and lands on the same line: the
## board names Restart there. The audit's case: waves sent from an empty
## board.
func _test_way_back() -> void:
	_section("the way back from a try that can't be won")
	var rewind_line: String = "This try can't be won any more. Rewind a wave."
	var restart_line: String = "This try can't be won any more. Tap Restart."
	for n: int in [LEVEL_PLAIN, 31, 34]:
		_fresh_stamina()
		var board: Control = await _make_board(n)
		var rewind_button: Button = _control_of(board).rewind_button
		var restart_button: Button = _hud_of(board).get("restart_button") as Button
		_plan_and_pulse(board, false)
		_check(_session_of(board).turn_index == 1 and bool(board.call("_try_is_lost")), "level %d: wave 1 went out from an empty board, and the try can't be won" % n)
		_check(_status_of(board) == rewind_line and _is_lit(rewind_button) and not _is_lit(restart_button),
			"level %d, wave 2: wave 1 could still be won, so the line names Rewind and lights it ('%s')" % [n, _status_of(board)])
		var from: int = _announced.size()
		_plan_and_pulse(board, false)
		_check(_session_of(board).turn_index == 2 and bool(board.call("_try_is_lost")) and bool(board.call("can_rewind", false)),
			"level %d: wave 2 went out the same way; a rewind can be paid for (%d of 3)" % [n, _stamina.stamina])
		_check(_status_of(board) == restart_line, "level %d, wave 3: wave 2 was lost as well, so the line names Restart ('%s')" % [n, _status_of(board)])
		_check(_is_lit(restart_button) and not _is_lit(rewind_button), "level %d: Restart is lit, not Rewind" % n)
		_check(_said(restart_line, from) and not _said("Rewind a wave.", from), "level %d: the wave's spoken end names Restart too ('%s')" % [n, _last_announcement().right(60)])
		if n == LEVEL_PLAIN:
			# The hint says the same of a lost try.
			var tier: int = int(board.call("show_hint"))
			await _frames(1)
			_check(tier == HintPlanner.TIER_LOST and _status_of(board) == restart_line and _is_lit(restart_button) and not _is_lit(rewind_button),
				"the hint names Restart there as well ('%s')" % _status_of(board))
			_check(_last_announcement().contains("Restart the level") and not _last_announcement().contains("Rewind"), "and says so ('%s')" % _last_announcement())
			board.call("show_hint")
			# The rewind is not taken away: it lands on wave 2, and from there
			# wave 1 is one more wave back.
			from = _announced.size()
			_check(bool(board.call("rewind", false)) and _session_of(board).turn_index == 1 and bool(board.call("_try_is_lost")), "a rewind still works; it lands on wave 2, lost as before")
			_check(_status_of(board) == "Back at wave 2 of 3. " + rewind_line and _is_lit(rewind_button) and not _is_lit(restart_button),
				"wave 2 again: the line after the rewind names Rewind, which leads to wave 1 ('%s')" % _status_of(board))
			_check(_said("Rewound to wave 2 of 3.", from) and _said(rewind_line, from) and not _said("Tap Restart.", from), "and so does its announcement")
			# Without the stamina for it the way back is Restart, as it was.
			var left: int = _stamina.stamina
			_stamina.set_stamina(0)
			_check((board.call("_plan_forms") as PackedStringArray)[0] == restart_line, "with no stamina left the line names Restart")
			_stamina.set_stamina(left)
			_check(bool(board.call("rewind", false)) and _session_of(board).turn_index == 0 and not bool(board.call("_try_is_lost")), "one more rewind: wave 1, which can be won")
			_check(not _is_lit(rewind_button) and not _is_lit(restart_button) and _status_of(board).begins_with("Back at wave 1 of 3. Change the board"),
				"no way back is named or lit there ('%s')" % _status_of(board))
		await _free_board(board)
	_check_no_errors("on the way back")


# ----------------------------------------------------------------------------
# Part 3: stamina
# ----------------------------------------------------------------------------

func _test_stamina() -> void:
	_section("stamina")
	_fresh_stamina()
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

	# Restart, wave 1, restart, wave 1, ...: the level remembers how far the
	# player got in this launch, so nothing comes back.
	_stamina.set_stamina(0)
	for round_index: int in 3:
		board.call("restart_level")
		_quiet(board)
		_check(_stamina.stamina == 0 and _stamina.furthest == 3 and int(board.call("get_rewinds_used")) == 0,
			"restart %d: the stamina stays (%d), the level's mark stays (%d), the rewind count starts again" % [round_index + 1, _stamina.stamina, _stamina.furthest])
		_check(_session_of(board).operators_placed().is_empty(), "and, unlike a rewind to wave 1, it clears the board")
		from = _announced.size()
		_plan_and_pulse(board)
		_check(_stamina.stamina == 0 and not _said("Stamina back", from), "wave 1 after restart %d gives nothing back" % (round_index + 1))
	await _free_board(board)

	# Another level has its own mark: its wave 1 pays, once.
	var other: Control = await _make_board(LEVEL_ENTROPY)
	_check(other.call("get_stamina") == _stamina and _stamina.stamina == 0 and _stamina.attempt_level == LEVEL_ENTROPY and _stamina.furthest == 0,
		"another level uses the same stamina (%d of 3), not reset per level, and starts its own mark" % _stamina.stamina)
	_plan_and_pulse(other)
	_check(_stamina.stamina == 1, "its wave 1 is new: +1 (%d)" % _stamina.stamina)
	await _free_board(other)
	# Hopping: back to the first level, then to the second again.
	for round_index: int in 2:
		for n: int in [LEVEL_PLAIN, LEVEL_ENTROPY]:
			var hop: Control = await _make_board(n)
			from = _announced.size()
			_plan_and_pulse(hop)
			_check(_stamina.stamina == 1 and not _said("Stamina back", from),
				"hop %d: wave 1 of level %d was reached before in this launch, nothing comes back (%d)" % [round_index + 1, n, _stamina.stamina])
			await _free_board(hop)
	other = await _make_board(LEVEL_ENTROPY)
	_plan_and_pulse(other)
	_plan_and_pulse(other)
	_check(_stamina.stamina == 2, "wave 2 of that level is further than before there: +1 (%d)" % _stamina.stamina)
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	_plan_and_pulse(other)
	_check(_stamina.stamina == RewindStamina.MAX_STAMINA, "it never goes above 3")
	_check_no_errors("in the stamina rules")
	await _free_board(other)


## Planning wave 2, wave 1 is one wave back: the tap, the hold and To wave 1
## do the same thing and cost the same 1.
func _test_wave_two_cost() -> void:
	_section("wave 2: the hold and To wave 1 cost 1")
	_fresh_stamina()
	var board: Control = await _make_board(LEVEL_PLAIN)
	var control: RewindControl = _control_of(board)
	_plan_and_pulse(board)
	board.call("play_solution_step")
	_stamina.set_stamina(1)
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 1, "planning wave 2 with 1 stamina")
	_check(int(board.call("rewind_cost", true)) == 1 and int(board.call("rewind_cost", false)) == 1, "both routes to wave 1 cost 1")
	_check(bool(board.call("can_rewind", true)) and not control.first_button.disabled, "To wave 1 is enabled with 1 stamina")
	_check(control.first_cost_text() == "1", "the To wave 1 button shows the cost 1 (%s)" % control.first_cost_text())
	var about: String = control.first_button.accessibility_description
	_check(about.contains("Costs 1 stamina") and not about.begins_with("Not enough"), "its description says 1 ('%s')" % about.left(80))
	_check(control.rewind_button.accessibility_description.contains("also costs 1"), "and so does the Rewind button's, for the hold")
	# The hold.
	_key(true)
	control.step(0.4)
	control.step(0.4)
	_key(false)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 0 and int(board.call("get_rewinds_used")) == 1,
		"the hold on wave 2 goes to wave 1 for 1 stamina (%d left)" % _stamina.stamina)
	# The To wave 1 button.
	_plan_and_pulse(board, false)
	_stamina.set_stamina(1)
	control.first_button.pressed.emit()
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 0, "To wave 1 on wave 2 costs 1 too (%d left)" % _stamina.stamina)
	# With nothing left, the refusal names the price that applies here.
	_plan_and_pulse(board, false)
	_stamina.set_stamina(0)
	var from: int = _announced.size()
	_check(not bool(board.call("rewind", true)), "with 0 stamina it is refused")
	_check(_said("Not enough stamina: a rewind costs 1, 0 of 3 left.", from), "and the refusal says 1, not 2 (%s)" % _last_announcement())
	# One wave later the list price is back.
	_stamina.set_stamina(1)
	_plan_and_pulse(board, false)
	_stamina.set_stamina(1)
	_check(int(board.call("rewind_cost", true)) == 2 and control.first_button.disabled and control.first_cost_text() == "2",
		"on wave 3 To wave 1 costs 2 again and is disabled with 1 stamina")
	_check_no_errors("on wave 2")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 4: the hint state
# ----------------------------------------------------------------------------

func _test_hint_state() -> void:
	_section("hint state")
	_fresh_stamina()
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


## One rewind made while the result banner of the wave before still shows
## and an operator that exists only in the undone wave is selected.
## The announcements since `from` that start with "Follow me.".
func _follow_said(from: int) -> PackedStringArray:
	var said: PackedStringArray = PackedStringArray()
	for index: int in range(from, _announced.size()):
		if _announced[index].begins_with("Follow me."):
			said.append(_announced[index])
	return said


## Runs the board's frame loop by hand through the quiet time a due
## follow-me demo waits for (GameBoard.FOLLOW_QUIET_SEC after the game's
## last announcement), then one frame more: the demo starts in that frame.
func _follow_start(board: Control) -> void:
	var quiet: float = GameBoardScript.FOLLOW_QUIET_SEC
	while quiet > 0.0001:
		board.call("_process", 1.0 / 60.0)
		quiet -= 1.0 / 60.0
	board.call("_process", 1.0 / 60.0)


## Runs the board's frame loop by hand until the wave banner is gone, then
## through the quiet time and one frame more (_follow_start()): a follow-me
## demo that is due starts in that frame.
func _follow_past_banner(board: Control) -> void:
	var guard: int = 0
	while float(board.get("_banner_left")) > 0.0 and guard < 200:
		guard += 1
		board.call("_process", 0.1)
	_follow_start(board)


## Follow me and the rewind: a rewind replays the demo of the wave gone back
## to (the wave's demo is due again; what it plays is what is left between
## the board and the stored wave).
func _test_follow_me_rewind() -> void:
	_section("follow me: a rewind brings the demo of the wave gone back to")
	const FIRST: Vector2i = Vector2i(2, 2)
	const SECOND: Vector2i = Vector2i(2, 0)
	const MOVE_LINE: String = "Follow me. Take the Kin from row 3, column 3 and place it on row 4, column 4. Turn the Kin on row 4, column 4 to face up."
	_fresh_stamina()
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	_saves.call("note_fail", 14)
	var from: int = _announced.size()
	var board: Control = await _make_board(14)
	board.set_process(false)
	var pacer: WavePacer = _pacer_of(board)
	var control: RewindControl = _control_of(board)
	_follow_start(board)
	_check(bool(board.call("follow_active")) and _follow_said(from).size() == 1 and (board.call("follow_steps_now") as Array).size() == 2,
		"level 14 after one fail: wave 1's demo started (%s)" % [_follow_said(from)])
	# On the stored line: wave 1 as stored, then wave 2's demo plays.
	board.call("play_solution_step")
	_check(bool(board.call("follow_ready")), "wave 1 as stored: ready")
	board.call("start_pulse")
	board.call("skip_replay")
	from = _announced.size()
	_follow_past_banner(board)
	var steps: Array = board.call("follow_steps_now")
	_check(_session_of(board).turn_index == 1 and bool(board.call("follow_hold")) and pacer.hold_reason() == WavePacer.HOLD_FOLLOW,
		"wave 2: its demo plays and holds the clock ('%s')" % pacer.hold_reason())
	_check(steps.size() == 1 and steps[0]["kind"] == FollowPlan.KIND_MOVE and _follow_said(from).size() == 1 and _follow_said(from)[0] == MOVE_LINE,
		"wave 2: it is the move (%s)" % [_follow_said(from)])
	# A rewind in the middle of the animation.
	board.call("_process", 0.5)
	_check(bool(board.call("follow_hold")) and bool(board.call("can_rewind", false)), "the rewind is allowed while the animation plays")
	from = _announced.size()
	_check(bool(board.call("rewind", false)), "rewind: one wave back, mid-animation")
	var session: GameSession = _session_of(board)
	_check(session.turn_index == 0 and not bool(board.call("follow_hold")) and (board.call("follow_pose") as Dictionary).is_empty()
		and pacer.hold_reason() != WavePacer.HOLD_FOLLOW, "rewind: the animation and its hold end at once ('%s')" % pacer.hold_reason())
	_check(_stamina.stamina == RewindStamina.MAX_STAMINA - 1, "rewind: it costs its 1 stamina as always (%d left)" % _stamina.stamina)
	_follow_past_banner(board)
	_check(session.get_operator(FIRST) != null and session.get_operator(SECOND) != null and bool(board.call("follow_active")) and bool(board.call("follow_ready")),
		"rewind: wave 1 is back as it was fired, the stored wave, so it is ready")
	# The status line begins with the rewind's own sentence, as after any
	# rewind; with the board ready and Pulse lifted it says how to send it and
	# asks for no change (fourth review, 2026-12-24: a player who followed
	# "Change the board" spoiled the right board).
	_check(_status_of(board) == "Back at wave 1 of 2. Now Pulse, or tap the Observer." and bool(_hud_of(board).call("pulse_ready")),
		"rewind: the status is the rewind's own line, then the ready line, and Pulse is lifted ('%s')" % _status_of(board))
	_check(not bool(board.call("follow_hold")) and (board.call("follow_marks_now") as Array).is_empty() and _follow_said(from).is_empty(),
		"rewind: with nothing left to do, nothing plays and nothing is announced (%s)" % [_follow_said(from)])
	# Wave 2 again: its demo plays a second time.
	board.call("start_pulse")
	board.call("skip_replay")
	from = _announced.size()
	_follow_past_banner(board)
	_check(_session_of(board).turn_index == 1 and bool(board.call("follow_hold")) and _follow_said(from).size() == 1 and _follow_said(from)[0] == MOVE_LINE,
		"wave 2 after the rewind: its demo plays again (%s)" % [_follow_said(from)])
	var seconds: float = FollowPlan.duration(board.call("follow_steps_now"))
	# (One frame moves the animation on by GameBoard.FOLLOW_MAX_FRAME_SEC at
	# most, so its time is run in frames.)
	var left: float = seconds + 0.1
	while left > 0.0001:
		board.call("_process", minf(0.05, left))
		left -= 0.05
	_check(not bool(board.call("follow_hold")) and (board.call("follow_marks_now") as Array).size() == 1, "wave 2: after its %.2f s the one mark stays" % seconds)
	# Off the stored line: wave 1 fired one Kin short; the Rewind button
	# brings back the demo of what is left of wave 1.
	_check(bool(board.call("rewind", false)) and _session_of(board).turn_index == 0, "back on wave 1")
	_check(bool(board.call("remove_operator_at", SECOND)), "wave 1: the second Kin is taken off")
	board.call("start_pulse")
	board.call("skip_replay")
	from = _announced.size()
	_follow_past_banner(board)
	board.call("_process", 0.5)
	_check(_session_of(board).turn_index == 1 and not _session_of(board).is_finished, "one Kin short: wave 2 is planned")
	_check(not bool(board.call("follow_active")) and not bool(board.call("follow_hold")) and (board.call("follow_marks_now") as Array).is_empty() and _follow_said(from).is_empty(),
		"one Kin short: the stored line no longer wins, so wave 2 is quiet")
	_fresh_stamina()
	from = _announced.size()
	var rewinds_before: int = int(board.call("get_rewinds_used"))
	control.rewind_button.pressed.emit()
	session = _session_of(board)
	_check(session.turn_index == 0 and int(board.call("get_rewinds_used")) == rewinds_before + 1, "the Rewind button goes back to wave 1")
	_check(bool(board.call("follow_active")) and not bool(board.call("follow_hold")), "the demo of wave 1 is due again, nothing plays before the next frame")
	_follow_past_banner(board)
	steps = board.call("follow_steps_now")
	_check(bool(board.call("follow_hold")) and pacer.hold_reason() == WavePacer.HOLD_FOLLOW, "then it plays and holds the clock ('%s')" % pacer.hold_reason())
	_check(steps.size() == 1 and steps[0]["kind"] == FollowPlan.KIND_PLACE and steps[0]["pos"] == SECOND and int(steps[0]["taps"]) == 1,
		"it plays what is left of wave 1: the second Kin (%s)" % [steps])
	_check(_follow_said(from).size() == 1 and _follow_said(from)[0] == "Follow me. Place the Kin on row 1, column 3, facing down.",
		"and says so once (%s)" % [_follow_said(from)])
	var notes: Dictionary = board.get("_cells")
	_check((notes[SECOND] as Control).accessibility_description.ends_with("Follow me: place the Kin here, facing down."),
		"the cell's note is back ('%s')" % (notes[SECOND] as Control).accessibility_description)
	_check(int(session.hints_used) == 0, "none of it counts a hint (%d)" % int(session.hints_used))
	_check_no_errors("in the follow-me rewind pass")
	await _free_board(board)
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	_fresh_stamina()


func _test_views_after_rewind() -> void:
	_section("banner, selection, cell texts and path preview after a rewind")
	_fresh_stamina()
	var board: Control = await _make_board(LEVEL_SPARE)
	_plan_and_pulse(board)
	var want: Dictionary = _plan_and_pulse(board)
	var banner: Control = _banner_of(board)
	_check(banner != null and banner.visible, "the banner of wave 2 is showing while wave 3 is planned")
	var placed: Vector2i = _place_extra(board)
	_check(placed != NO_CELL, "a piece is placed in wave 3 only (%s)" % str(placed))
	if placed == NO_CELL:
		await _free_board(board)
		return
	board.call("_activate_cell", placed)
	_check(board.call("get_selected_cell") == placed and banner.visible, "it is selected, the banner still shows")
	var with_extra: Dictionary = _state(board)
	_check(with_extra["selected views"] == [placed] and (want["selected views"] as Array).is_empty(),
		"its view is drawn selected (none was while wave 2 was planned)")
	_check(with_extra["cell texts"] != want["cell texts"], "the cell texts name the extra operator")
	_check(with_extra["path segments"] != want["path segments"] or with_extra["path heat"] != want["path heat"] or with_extra["path ends"] != want["path ends"]
		or with_extra["layout"] != want["layout"], "the board is not that of wave 2's planning")
	_check(bool(board.call("rewind", false)), "rewind with the banner up and the extra operator selected")
	_check(not banner.visible, "the banner of the undone wave is hidden")
	_check(board.call("get_selected_cell") == NO_CELL, "the selection is cleared: its operator is gone (%s)" % str(board.call("get_selected_cell")))
	var differing: PackedStringArray = _differences(_state(board), want)
	_check(differing.is_empty(), "board description, cell texts, path preview, banner and selection equal wave 2's planning %s" % str(differing))
	_check_no_errors("in the views after a rewind")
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

	# Tap (the press of the rewind key, given to the control as the board
	# gives it; Input holds the action down, as it does for a real key).
	Input.action_press(KeyBindings.REWIND)
	_check(control.press_begin(true) and control.is_holding(), "a press on Rewind starts")
	control.step(0.2)
	_check(is_zero_approx(control.hold_fraction()), "no bar for the first 0.3 s")
	control.press_end()
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2, "released at 0.2 s: one wave back (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	_plan_and_pulse(board, false)

	# ANY release before the hold completes is a tap: there is no "released
	# early, nothing happened" zone.
	var from: int = _announced.size()
	control.press_begin(true)
	control.step(0.25)
	control.step(0.25)
	_check(control.hold_fraction() > 0.4 and control.hold_fraction() < 0.6, "at 0.5 s the bar is half full (%.2f)" % control.hold_fraction())
	control.press_end()
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 1 and not control.is_holding() and is_zero_approx(control.hold_fraction()),
		"released at 0.5 s: a tap, one wave back (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	_check(_said("Rewound to wave 2", from) and not _said("released early", from), "it is announced as a rewind (%s)" % _last_announcement())
	_plan_and_pulse(board, false)
	control.press_begin(true)
	control.step(0.69)
	control.press_end()
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 0, "released at 0.69 s: still a tap (%d stamina)" % _stamina.stamina)
	_plan_and_pulse(board, false)
	_stamina.set_stamina(2)

	# A full hold goes to wave 1, once.
	control.press_begin(true)
	control.step(0.35)
	_check(_session_of(board).turn_index == 2, "at 0.35 s nothing yet")
	control.step(0.36)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 0, "held 0.71 s: back to wave 1 for 2 stamina")
	control.step(1.0)
	control.press_end()
	Input.action_release(KeyBindings.REWIND)
	_check(_session_of(board).turn_index == 0 and int(board.call("get_rewinds_used")) == 4, "holding on and releasing does nothing more")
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
	_key(true)
	_check(control.is_holding(), "the rewind key starts the same press")
	control.step(0.1)
	_key(false)
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2, "key tapped: one wave back")
	_plan_and_pulse(board, false)
	_key(true)
	control.step(0.5)
	_key(false)
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 1, "key released at 0.5 s: a tap too")
	_plan_and_pulse(board, false)
	_stamina.set_stamina(2)
	_key(true)
	control.step(0.4)
	control.step(0.4)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 0, "key held 0.8 s: back to wave 1")
	_key(false)
	_check(_session_of(board).turn_index == 0, "its release does nothing more")
	from = _announced.size()
	_key(true)
	_key(false)
	_check(_said("This is wave 1", from), "the key on wave 1 says why nothing happens (%s)" % _last_announcement())
	await _free_board(board)

	# A mouse / touch press on the Rewind button is the button's own: the
	# board's long press (remove operator, describe cell) never starts.
	board = await _board_on_wave_three()
	control = _control_of(board)
	var at: Vector2 = control.rewind_button.get_global_rect().get_center()
	_mouse_button(at, true)
	_check(control.is_holding(), "a mouse press on Rewind starts its hold")
	_check(not bool(board.get("_pointer_down")), "the board saw no press of its own")
	var operators: int = _session_of(board).operators_placed().size()
	for index: int in 8:
		board.call("_process", 0.1)
		control.step(0.1)
	_check(not bool(board.get("_long_press_done")), "the board's long press did not fire while the button was held")
	_check(_session_of(board).turn_index == 0, "the held button went back to wave 1")
	_mouse_button(at, false)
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


## Sliding off the Rewind button cancels, as on any button (real mouse
## events; a touch arrives the same way). Scenarios A, B and C of the review.
func _test_slide_off() -> void:
	_section("controls: sliding off the Rewind button cancels")
	var board: Control = await _board_on_wave_three()
	var control: RewindControl = _control_of(board)
	var on_button: Vector2 = control.rewind_button.get_global_rect().get_center()
	var off_button: Vector2 = Vector2(300.0, 300.0)
	_check(not control.rewind_button.get_global_rect().has_point(off_button), "the second point is off the button")

	# A: press, slide off, keep the pointer down 0.8 s, release outside.
	_mouse_button(on_button, true)
	_check(control.is_holding(), "A: the press starts on the button")
	control.step(0.2)
	_mouse_drag(off_button)
	for index: int in 8:
		board.call("_process", 0.1)
		control.step(0.1)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3, "A: held 0.8 s off the button: nothing is rewound (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	_check(is_zero_approx(control.hold_fraction()), "A: the hold bar is empty off the button (%.2f)" % control.hold_fraction())
	_mouse_button(off_button, false)
	await _frames(1)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3 and int(board.call("get_rewinds_used")) == 0 and not control.is_holding(),
		"A: the release outside does nothing either")

	# B: press, slide off, release outside at 0.1 s.
	_mouse_button(on_button, true)
	_mouse_drag(off_button)
	control.step(0.1)
	_mouse_button(off_button, false)
	await _frames(1)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3 and int(board.call("get_rewinds_used")) == 0 and not control.is_holding(),
		"B: slide off and release at 0.1 s: no tap (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])

	# Sliding back on starts the hold from 0; it completes only after a full
	# 0.7 s inside.
	_mouse_button(on_button, true)
	control.step(0.5)
	_mouse_drag(off_button)
	control.step(0.5)
	_mouse_drag(on_button)
	control.step(0.35)
	_check(_session_of(board).turn_index == 2 and control.is_holding(), "back on the button the hold starts again (nothing after 0.35 s)")
	control.step(0.36)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 1, "and completes after 0.7 s inside: wave 1")
	_mouse_button(on_button, false)
	await _frames(1)
	_check(_session_of(board).turn_index == 0 and int(board.call("get_rewinds_used")) == 1, "its release adds nothing")
	await _free_board(board)

	# A real press released inside at 0.5 s is a tap.
	board = await _board_on_wave_three()
	control = _control_of(board)
	on_button = control.rewind_button.get_global_rect().get_center()
	_mouse_button(on_button, true)
	control.step(0.5)
	_mouse_button(on_button, false)
	await _frames(1)
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2 and int(board.call("get_rewinds_used")) == 1,
		"a mouse press released on the button at 0.5 s is a tap, once (wave %d, %d rewinds)" % [_session_of(board).turn_index + 1, int(board.call("get_rewinds_used"))])
	_plan_and_pulse(board, false)

	# C: Space on the focused Rewind button, then the focus moves away.
	control.rewind_button.grab_focus()
	_accept_key(true)
	_check(control.is_holding(), "C: Space on the focused Rewind button starts its press")
	control.step(0.1)
	control.first_button.grab_focus()
	_check(not control.is_holding(), "C: focus leaving the button cancels the press")
	control.step(0.8)
	_accept_key(false)
	await _frames(1)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 2 and int(board.call("get_rewinds_used")) == 1,
		"C: nothing is rewound, by the hold or by the release (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	# Space pressed and released on the button is still a tap.
	control.rewind_button.grab_focus()
	_accept_key(true)
	control.step(0.1)
	_accept_key(false)
	await _frames(1)
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 1, "Space pressed and released on the button is a tap")
	_check_no_errors("in the slide-off cases")
	await _free_board(board)


## A re-fit while the Rewind button is pressed waits for the release (Hud
## REWIND): the button stays under the pointer and the hold completes.
func _test_refit_mid_press() -> void:
	_section("controls: a re-fit mid-press waits for the release")
	var board: Control = await _board_on_wave_three()
	var control: RewindControl = _control_of(board)
	var hud: Control = _hud_of(board)
	var frame: Control = board.get_parent() as Control
	var before: Rect2 = control.rewind_button.get_global_rect()
	var on_button: Vector2 = before.get_center()
	_mouse_button(on_button, true)
	_check(control.is_holding(), "the press starts on the button")
	control.step(0.3)
	frame.size = Vector2(1024.0, 600.0)
	await _frames(3)
	_check(hud.size.is_equal_approx(Vector2(1024.0, 600.0)), "the HUD took the new size (%s)" % str(hud.size))
	_check(control.rewind_button.get_global_rect().is_equal_approx(before),
		"the button stays where it was pressed (%s, was %s)" % [str(control.rewind_button.get_global_rect()), str(before)])
	_check(control.is_holding(), "the press is still down")
	control.step(0.45)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 1, "the hold completes: wave 1 (wave %d)" % [_session_of(board).turn_index + 1])
	_mouse_button(on_button, false)
	await _frames(3)
	var plan: Dictionary = hud.call("layout_plan") as Dictionary
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var inside: bool = true
	for id: Variant in rects:
		var rect: Rect2 = rects[id]
		inside = inside and rect.end.x <= 1024.5 and rect.end.y <= 600.5
	_check(not rects.is_empty() and inside and is_equal_approx((hud.get("_plan_for") as Vector2).x, 1024.0),
		"after the release the HUD is laid out for the new size")
	_check(int(board.call("get_rewinds_used")) == 1, "the release adds nothing")
	_check_no_errors("in the re-fit mid-press case")
	await _free_board(board)


## A re-fit that changes the arrangement (wings at 1024x600, stacked at
## 1000x1100, where the wings would be smaller; design B.2 and spec 15.34 as
## amended 2026-12-03: 1280x960 is wings now) waits for a press too: the rewind hold completes,
## and an operator dragged on the board lands where it is released.
func _test_refit_keeps_the_press() -> void:
	_section("controls: a re-fit across the wings keeps the press")
	var sizes: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1000.0, 1100.0)]
	# Wave 2 of level 62 (it has two waves), stamina full.
	var board: Control = await _make_board(LEVEL_WINGS, Vector2(1024.0, 600.0))
	_plan_and_pulse(board)
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	var control: RewindControl = _control_of(board)
	var hud: Control = _hud_of(board)
	var frame: Control = board.get_parent() as Control
	_check(hud.call("arrangement") == &"wings", "level %d at 1024x600 takes the wings (%s)" % [LEVEL_WINGS, str(hud.call("arrangement"))])
	var on_button: Vector2 = control.rewind_button.get_global_rect().get_center()
	_mouse_button(on_button, true)
	_check(control.is_holding(), "the press starts on the button")
	control.step(0.3)
	for window: Vector2 in sizes:
		frame.size = window
		await _frames(3)
		_check(control.is_holding(), "at %s the press is still down" % str(window))
	control.step(0.45)
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 2,
		"the hold completes: wave 1 (wave %d, stamina %d)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	_mouse_button(on_button, false)
	await _frames(3)
	_check(hud.call("arrangement") == &"stacked" and is_equal_approx((hud.get("_plan_for") as Vector2).y, 1100.0),
		"after the release the HUD is stacked for 1000x1100 (%s)" % str(hud.call("arrangement")))
	_check(int(board.call("get_rewinds_used")) == 1, "the release adds nothing")
	await _free_board(board)
	# An operator dragged across the same re-fits.
	board = await _make_board(LEVEL_WINGS, Vector2(1024.0, 600.0))
	hud = _hud_of(board)
	frame = board.get_parent() as Control
	var from: Vector2i = _place_extra(board)
	var cells: Dictionary = board.get("_cells") as Dictionary
	var session: GameSession = _session_of(board)
	var level: LevelData = board.get("level") as LevelData
	var to: Vector2i = NO_CELL
	for y: int in level.grid_size.y:
		for x: int in level.grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			# The last free cell in reading order, far from the first.
			if from != NO_CELL and pos != from and session.move_code(from, pos) == &"":
				to = pos
	_check(from != NO_CELL and to != NO_CELL, "a piece to drag (%s -> %s)" % [str(from), str(to)])
	if from != NO_CELL and to != NO_CELL:
		var start: Vector2 = (cells[from] as Control).get_global_rect().get_center()
		_mouse_button(start, true)
		_mouse_drag(start + Vector2(30.0, 0.0))
		await _frames(1)
		_check(bool(board.get("_dragging")), "the drag starts")
		for window: Vector2 in sizes:
			frame.size = window
			await _frames(3)
			_check(bool(board.get("_dragging")), "at %s the drag goes on" % str(window))
			# A drag holds no layout back: the HUD follows each size (wings
			# -> wings -> stacked, design B.2).
			var wanted: StringName = &"wings" if window.y < 900.0 else &"stacked"
			_check(hud.call("arrangement") == wanted and (hud.get("_plan_for") as Vector2).is_equal_approx(window),
				"at %s the HUD is %s (%s)" % [str(window), wanted, str(hud.call("arrangement"))])
		var end: Vector2 = (cells[to] as Control).get_global_rect().get_center()
		_mouse_drag(end)
		_mouse_button(end, false)
		await _frames(2)
		session = _session_of(board)
		_check(session.get_operator(to) != null and session.get_operator(from) == null,
			"the operator lands where it is released (%s)" % str(to))
	_check_no_errors("in the re-fit across the wings")
	await _free_board(board)


## The first tray tile on screen, or null.
func _visible_tray_tile(tray: Control) -> Button:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var candidate: Button = tray.call(&"button_for", op_type) as Button
		if candidate != null and candidate.is_visible_in_tree():
			return candidate
	return null


## A press of a tray tile whose release never arrives (the window loses
## focus mid-press: Godot sends no button_up) must not hold later re-fits
## back (hud.gd WINGS, _drop_tray_press()).
func _test_lost_tray_release() -> void:
	_section("controls: a lost tray release does not hold the re-fit")
	var board: Control = await _make_board(LEVEL_WINGS, Vector2(1024.0, 600.0))
	var hud: Control = _hud_of(board)
	var frame: Control = board.get_parent() as Control
	var tray: Control = hud.get("operator_tray") as Control
	var tile: Button = _visible_tray_tile(tray)
	_check(tile != null, "a tray tile to press")
	if tile == null:
		await _free_board(board)
		return
	_check(hud.call("arrangement") == &"wings", "level %d at 1024x600 takes the wings (%s)" % [LEVEL_WINGS, str(hud.call("arrangement"))])
	var at: Vector2 = tile.get_global_rect().get_center()
	_mouse_button(at, true)
	await _frames(1)
	_check(bool(hud.get("_tray_press_down")), "the tile's press is down")
	frame.size = Vector2(1000.0, 1100.0)
	await _frames(3)
	_check(not (hud.get("_plan_for") as Vector2).is_equal_approx(Vector2(1000.0, 1100.0)),
		"while the press is down the re-fit waits (%s)" % str(hud.get("_plan_for")))
	# The window loses focus; the release never comes.
	hud.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await _frames(3)
	_check(not bool(hud.get("_tray_press_down")), "window focus out ends the tray's press")
	_check((hud.get("_plan_for") as Vector2).is_equal_approx(Vector2(1000.0, 1100.0)) and hud.call("arrangement") == &"stacked",
		"the waiting re-fit runs: stacked for 1000x1100 (%s, %s)" % [str(hud.get("_plan_for")), str(hud.call("arrangement"))])
	# Later re-fits follow the window too.
	frame.size = Vector2(1024.0, 600.0)
	await _frames(3)
	_check((hud.get("_plan_for") as Vector2).is_equal_approx(Vector2(1024.0, 600.0)) and hud.call("arrangement") == &"wings",
		"the next resize is followed: wings for 1024x600 (%s, %s)" % [str(hud.get("_plan_for")), str(hud.call("arrangement"))])
	# The next press can only come after the pointer was up: the tile stays
	# where it is in the tree, so it still knows the first press.
	_mouse_button(at, false)
	await _frames(1)
	# The same for the application, and for a tile that loses focus.
	for how: String in ["application focus out", "the tile loses focus"]:
		tile = _visible_tray_tile(tray)
		_check(tile != null, "%s: a tray tile to press" % how)
		if tile == null:
			break
		at = tile.get_global_rect().get_center()
		_mouse_button(at, true)
		await _frames(1)
		_check(bool(hud.get("_tray_press_down")), "%s: the tile's press is down" % how)
		frame.size = Vector2(1000.0, 1100.0)
		await _frames(3)
		if how == "application focus out":
			hud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		else:
			tile.release_focus()
		await _frames(3)
		_check(not bool(hud.get("_tray_press_down")) and (hud.get("_plan_for") as Vector2).is_equal_approx(Vector2(1000.0, 1100.0)),
			"%s: the press ends and the HUD follows 1000x1100 (%s)" % [how, str(hud.get("_plan_for"))])
		_mouse_button(at, false)
		await _frames(1)
		frame.size = Vector2(1024.0, 600.0)
		await _frames(3)
	_mouse_button(at, false)
	await _frames(1)
	_check_no_errors("with a lost tray release")
	await _free_board(board)


## A release that never arrives must not become "to wave 1".
func _test_lost_release() -> void:
	_section("controls: a lost release cancels the hold")
	var board: Control = await _board_on_wave_three()
	var control: RewindControl = _control_of(board)
	# The window loses focus while the rewind key is down.
	_key(true)
	control.step(0.2)
	_check(control.is_holding(), "the rewind key is held")
	board.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(not control.is_holding() and not bool(board.get("_rewind_key_down")), "window focus out: the hold is cancelled")
	Input.action_release(KeyBindings.REWIND)
	control.step(0.8)
	root.push_input(_rewind_key(false))
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3, "nothing is rewound, also not by a late release")
	# The same for the application.
	_key(true)
	control.step(0.2)
	board.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not control.is_holding() and not bool(board.get("_rewind_key_down")), "application focus out: the hold is cancelled")
	Input.action_release(KeyBindings.REWIND)
	control.step(0.8)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3, "nothing is rewound")
	# The release is lost without any notification: Input no longer has the
	# action pressed, no event came.
	_key(true)
	control.step(0.2)
	Input.action_release(KeyBindings.REWIND)
	control.step(0.3)
	_check(not control.is_holding(), "the action is no longer pressed: the hold is dropped")
	control.step(0.5)
	board.call("_process", 0.1)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3 and not bool(board.get("_rewind_key_down")),
		"and 0.8 s later nothing was rewound (wave %d, %d stamina)" % [_session_of(board).turn_index + 1, _stamina.stamina])
	# The control hears the notification itself too (a pointer press).
	var on_button: Vector2 = control.rewind_button.get_global_rect().get_center()
	_mouse_button(on_button, true)
	control.step(0.2)
	control.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(not control.is_holding(), "window focus out cancels a pointer press on the button")
	control.step(0.8)
	_mouse_button(on_button, false)
	await _frames(1)
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 3 and int(board.call("get_rewinds_used")) == 0, "and its release is not a tap")
	# After all that the key still works.
	_key(true)
	control.step(0.1)
	_key(false)
	_check(_session_of(board).turn_index == 1 and _stamina.stamina == 2, "the next tap of the key rewinds one wave as usual")
	_check_no_errors("with lost releases")
	await _free_board(board)


## Touch has no tooltip: a disabled button that is tapped says why. And the
## cost of To wave 1 is on the button.
func _test_disabled_says_why() -> void:
	_section("controls: a disabled button says why; the cost is on To wave 1")
	_fresh_stamina()
	var board: Control = await _make_board(LEVEL_PLAIN)
	var control: RewindControl = _control_of(board)
	_check(control.rewind_button.disabled and control.first_button.disabled, "wave 1: both buttons are disabled")
	for button: Button in [control.rewind_button, control.first_button]:
		var from: int = _announced.size()
		var at: Vector2 = button.get_global_rect().get_center()
		_mouse_button(at, true)
		_mouse_button(at, false)
		_check(_said("This is wave 1: there is no earlier wave", from), "wave 1: a click on the disabled %s is announced with the reason (%s)" % [button.name, _last_announcement() if _announced.size() > from else "nothing"])
		_check(_status_of(board).begins_with("This is wave 1"), "and the status line says it ('%s')" % _status_of(board))
		board.call("_set_status", "")
	_check(_session_of(board).turn_index == 0 and _stamina.stamina == 3, "nothing else happened")
	# The action log (spec 15.28): each refusal is one event, on every path.
	var refusals: Array = _log_events(board).filter(func(event: Variant) -> bool: return (event as Dictionary).get("k") == "rewind_refuse")
	_check(refusals.size() == 2 and (refusals[0] as Dictionary).get("why") == "first_wave" and (refusals[1] as Dictionary).get("why") == "first_wave"
		and (refusals[1] as Dictionary).get("via") == "mouse",
		"each click on a disabled rewind button is one rewind_refuse {why: first_wave} in the action log (%s)" % [refusals])
	var log_size: int = _log_events(board).size()
	_key(true)
	_key(false)
	var by_key: Array = _log_events(board).slice(log_size)
	_check(by_key.size() == 1 and (by_key[0] as Dictionary).get("k") == "rewind_refuse" and (by_key[0] as Dictionary).get("why") == "first_wave" and (by_key[0] as Dictionary).get("via") == "key",
		"the rewind key on wave 1 is one rewind_refuse {why: first_wave} too (%s)" % [by_key])
	log_size = _log_events(board).size()
	board.call("rewind", true)
	var by_call: Array = _log_events(board).slice(log_size)
	_check(by_call.size() == 1 and (by_call[0] as Dictionary).get("k") == "rewind_refuse" and (by_call[0] as Dictionary).get("why") == "first_wave",
		"and so is a refused rewind() (%s)" % [by_call])
	board.call("_set_status", "")
	# The page's own element of a button sends its press also while it is off.
	for button: Button in [control.rewind_button, control.first_button]:
		var before: int = _announced.size()
		button.pressed.emit()
		_check(_said("This is wave 1: there is no earlier wave", before), "a click on the page's %s says why as well (%s)" % [button.name, _last_announcement() if _announced.size() > before else "nothing"])
		board.call("_set_status", "")
	_plan_and_pulse(board)
	_plan_and_pulse(board)
	_stamina.set_stamina(1)
	_check(not control.rewind_button.disabled and control.first_button.disabled, "wave 3 with 1 stamina: To wave 1 is disabled")
	var first_at: Vector2 = control.first_button.get_global_rect().get_center()
	var mark: int = _announced.size()
	_mouse_button(first_at, true)
	_mouse_button(first_at, false)
	_check(_said("Not enough stamina: going back to wave 1 costs 2, 1 of 3 left.", mark), "a click on the disabled To wave 1 says the cost and what is left (%s)" % _last_announcement())
	_check(_status_of(board).begins_with("Rewind has too few dots left."), "on the status line too, in the word of level 30's lesson, without the prices ('%s')" % _status_of(board))
	_check(_session_of(board).turn_index == 2 and _stamina.stamina == 1, "and nothing is rewound")
	_stamina.set_stamina(0)
	mark = _announced.size()
	var rewind_at: Vector2 = control.rewind_button.get_global_rect().get_center()
	_mouse_button(rewind_at, true)
	_mouse_button(rewind_at, false)
	_check(_said("Not enough stamina: a rewind costs 1, 0 of 3 left.", mark), "a click on the disabled Rewind says why (%s)" % _last_announcement())
	# Enter / Space on the focused disabled button.
	mark = _announced.size()
	control.first_button.grab_focus()
	_accept_key(true)
	_accept_key(false)
	_check(_said("Not enough stamina", mark), "Space on the focused disabled To wave 1 says why too")
	_check(_session_of(board).turn_index == 2 and not bool(board.call("is_replaying")), "and the key did nothing else")
	# An enabled button says nothing of the kind.
	_stamina.set_stamina(RewindStamina.MAX_STAMINA)
	mark = _announced.size()
	_mouse_button(first_at, true)
	_mouse_button(first_at, false)
	await _frames(1)
	_check(not _said("Not enough", mark) and _session_of(board).turn_index == 0, "an enabled To wave 1 just works")
	await _free_board(board)

	# The cost is words, not drawn: To wave 1 has no cost glyph and the Rewind button no
	# "3 of 3"; the narrow form is the word over the pips.
	for frame_size: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]:
		for scale: float in [1.0, 2.0]:
			_settings.call("set_font_scale", scale)
			board = await _make_board(LEVEL_PLAIN, frame_size)
			control = _control_of(board)
			_check(control.first_cost_text() == str(RewindStamina.COST_FIRST) and control.first_button.accessibility_description.contains("Costs 2 stamina"),
				"%dx%d font %.1f: To wave 1 keeps its cost in words ('%s')" % [roundi(frame_size.x), roundi(frame_size.y), scale, control.first_button.accessibility_description])
			_check(control.label_text() == "Rewind" and control.first_button.size.x >= control.call("_first_width") - 0.5,
				"%dx%d font %.1f: the Rewind word is '%s' and To wave 1 fits its icon" % [roundi(frame_size.x), roundi(frame_size.y), scale, control.label_text()])
			await _free_board(board)
	_settings.call("set_font_scale", 1.0)
	_check_no_errors("with disabled buttons")


func _test_sizes(frame_size: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame_size.x), roundi(frame_size.y)]
	_section("the rewind buttons at %s" % at)
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for n: int in [LEVEL_PLAIN, LEVEL_TIMED]:
			var board: Control = await _make_board(n, frame_size)
			var control: RewindControl = _control_of(board)
			var small: PackedStringArray = PackedStringArray()
			# Under BoardLayout's page_scroll step (spec 15.34) the page is
			# taller than the window and scrolls: "on screen" is then inside
			# the scrolled page, the HUD's own rect.
			var hud_now: Control = _hud_of(board)
			var bound: Vector2 = frame_size
			if ((hud_now.call(&"layout_plan") as Dictionary).get(&"steps", []) as Array).has(&"page_scroll"):
				bound = hud_now.get_global_rect().end
			for button: Button in [control.rewind_button, control.first_button]:
				var rect: Rect2 = button.get_global_rect()
				if not button.is_visible_in_tree() or rect.size.x < 43.5 or rect.size.y < 43.5 or rect.end.x > bound.x + 0.5 or rect.end.y > bound.y + 0.5:
					small.append("%s %s" % [button.name, str(rect)])
			_check(small.is_empty(), "level %d %s font %.1f: both buttons are on screen and at least 44 x 44 %s" % [n, at, scale, str(small)])
			var need: Vector2 = control.wide_size() if control.wide else control.narrow_size()
			_check(control.rewind_button.size.x >= need.x - 0.5 and control.rewind_button.size.y >= need.y - 0.5,
				"level %d %s font %.1f: the word and the pips fit on the button (%s, needs %s)" % [n, at, scale, str(control.rewind_button.size), str(need)])
			var hud: Control = _hud_of(board)
			var last: Control = hud.call("last_focus") as Control
			_check(last == hud.get("settings_button"), "level %d %s font %.1f: Settings is still the last control of the Tab order" % [n, at, scale])
			await _free_board(board)
	_settings.call("set_font_scale", 1.0)
	_check_no_errors("at %s" % at)


# ----------------------------------------------------------------------------
# Part 6: look
# ----------------------------------------------------------------------------

## Look port T5: a rewind while the light of the wave just replayed is
## still on the board (lit pills, live fronts) forgets the light plan and
## lets the wave and every pill fall through their fades, never cut.
func _test_rewind_fades_the_light() -> void:
	_section("look: a rewind fades the wave and the operator lights")
	_fresh_stamina()
	var board: Control = await _make_board(LEVEL_ENTROPY)
	_plan_and_pulse(board)
	board.call("play_solution_step")
	board.call("_process", 10.0)
	board.set_process(false)
	var dt: float = 1.0 / 60.0
	_check(bool(board.call("start_pulse")), "wave 2 pulses")
	var frames: int = 0
	while bool(board.call("is_replaying")) and frames < 3000:
		board.call("_process", dt)
		frames += 1
	var waves: Control = board.call("wave_layer")
	var session: GameSession = _session_of(board)
	_check(not bool(board.call("is_replaying")) and session != null and not session.is_finished, "the replay of wave 2 ended in %d frames; wave 3 is planned" % frames)
	var lit_before: float = 0.0
	var views: Array[Node] = board.get_node("OperatorLayer").get_children()
	for view: Node in views:
		if view.has_method("light_level"):
			lit_before = maxf(lit_before, float(view.call("light_level")))
	var gate_before: float = float(waves.call("wave_gate"))
	_check(int(waves.call("lit_fronts")) > 0 or lit_before > 0.0, "light is still on the board at the end of the replay (fronts %d, pill %.2f)" % [int(waves.call("lit_fronts")), lit_before])
	_check(bool(board.call("rewind", false)), "rewind to wave 2")
	_check(board.call("light_plan") == null, "the light plan is forgotten")
	# While fronts are alive the gate only falls, by at most a frame's share
	# of FALL_SECONDS (fronts that reach their own end go dark by their own
	# envelope, which falls over WAVE_FALL).
	var cut: bool = false
	var started_falling: bool = false
	var last_gate: float = gate_before
	for index: int in 90:
		board.call("_process", dt)
		var gate: float = float(waves.call("wave_gate"))
		var alive: bool = not (waves.call("fronts_now") as Array).is_empty()
		if alive:
			cut = cut or last_gate - gate > dt / StageLight.FALL_SECONDS + 0.0001 or gate > last_gate + 0.0001
			started_falling = started_falling or gate < gate_before
		last_gate = gate
	_check(started_falling and not cut, "the wave's gate falls while its fronts live, never cut (from %.2f)" % gate_before)
	_check(int(waves.call("lit_fronts")) == 0 and (waves.call("fronts_now") as Array).is_empty(), "after 1.5 s no front is lit")
	_check_no_errors("in a rewind's fade")
	board.set_process(true)
	await _free_board(board)


func _test_look() -> void:
	_section("look: the effect, reduced motion, high contrast")
	_check(RewindEffect.DURATION <= 0.6, "the effect lasts at most 0.6 s (%.2f)" % RewindEffect.DURATION)
	_check(RewindEffect.SPLIT_PX <= 6.0 and RewindEffect.MAX_ALPHA <= 0.35, "a few px, faint (%.0f px, alpha %.2f)" % [RewindEffect.SPLIT_PX, RewindEffect.MAX_ALPHA])
	var board: Control = await _board_on_wave_three()
	var effect: RewindEffect = _effect_of(board)
	_check(not effect.is_playing() and not effect.visible, "nothing is shown before a rewind")
	board.call("rewind", false)
	# Only step() moves the time here: on a busy computer two frames are long.
	effect.set_process(false)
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
	await _free_board(board)

	# A rewind during the perfect-turn flood: the flood fades, it is not cut.
	board = await _board_on_wave_three()
	var crystal: CrystalField = _crystal_of(board)
	board.call("_show_perfect_turn")
	crystal.set_process(false)
	crystal.step(0.4)
	var bright: float = board.call("get_crystal_state")["flood_alpha"]
	_check(crystal.is_active() and bright > CrystalField.FLOOD_PEAK * 0.7, "a perfect turn's flood is on the grid (fill alpha %.2f)" % bright)
	_check(bool(board.call("rewind", false)), "a rewind during the flood")
	crystal.set_process(false)
	var now: float = board.call("get_crystal_state")["flood_alpha"]
	_check(crystal.is_active() and crystal.is_fading() and now > bright * 0.95, "the flood is not cut in one frame (%.2f, was %.2f)" % [now, bright])
	var falling: bool = true
	var last_fill: float = now
	for index: int in 3:
		crystal.step(0.05)
		var fill: float = board.call("get_crystal_state")["flood_alpha"]
		if fill >= last_fill or fill <= 0.0:
			falling = false
		last_fill = fill
	_check(falling and crystal.is_active(), "it only gets weaker for 0.15 s (%.3f)" % last_fill)
	crystal.step(0.06)
	_check(not crystal.is_active(), "after 0.21 s it is gone")
	_plan_and_pulse(board, false)
	crystal.stop()
	_settings.call("set_reduced_motion", true)
	board.call("_show_perfect_turn")
	crystal.set_process(false)
	_check(crystal.is_active(), "reduced motion: the static facets of a perfect turn show")
	_check(bool(board.call("rewind", false)) and not crystal.is_active(), "reduced motion: a rewind removes them at once")
	_settings.call("set_reduced_motion", false)
	_plan_and_pulse(board, false)
	crystal.stop()
	_settings.call("set_high_contrast", true)
	board.call("_show_perfect_turn")
	crystal.set_process(false)
	_check(bool(board.call("rewind", false)) and not crystal.is_active(), "high contrast: a rewind removes the facets at once")
	_settings.call("set_high_contrast", false)
	await _free_board(board)

	# Audit A3: a pulse during the flood lets it fade as well; the next
	# replay never cuts a grid-wide fill in one frame.
	board = await _board_on_wave_three()
	crystal = _crystal_of(board)
	board.call("_show_perfect_turn")
	crystal.set_process(false)
	crystal.step(0.4)
	bright = board.call("get_crystal_state")["flood_alpha"]
	board.call("_process", 10.0)
	board.call("start_pulse")
	crystal.set_process(false)
	now = board.call("get_crystal_state")["flood_alpha"]
	_check(crystal.is_active() and crystal.is_fading() and now > bright * 0.95,
		"a pulse during the flood: it fades, it is not cut in one frame (%.2f, was %.2f)" % [now, bright])
	crystal.step(CrystalField.FADE_SECONDS + 0.01)
	_check(not crystal.is_active(), "after the fade it is gone")
	board.call("skip_replay")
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
			"level_number": 11, "outcome": &"win", "score": 900, "stars": 2, "best_score": 900,
			"summary": {"level_number": 11, "turns_played": 3, "turns_total": 3, "collected_total": 6, "lost_total": 0},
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
	_fresh_stamina()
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
	# Hints while planning wave 1 and more while planning wave 2: the hint
	# state of each wave is recorded when its pulse is fired.
	board.call("show_hint")
	board.call("show_hint")
	var hints_one: int = _session_of(board).hints_used
	var tier_one: int = board.get("_hint_max_tier")
	board.call("hide_hint")
	_plan_and_pulse(board)
	board.call("show_hint")
	board.call("show_hint")
	board.call("show_hint")
	var hints_two: int = _session_of(board).hints_used
	var tier_two: int = board.get("_hint_max_tier")
	board.call("hide_hint")
	_check(hints_one >= 1 and hints_two > hints_one, "hints on wave 1 (%d) and more on wave 2 (%d)" % [hints_one, hints_two])
	_plan_and_pulse(board)
	_stamina.set_stamina(2)
	board.call("rewind", false)
	_check(_stamina.stamina == 1 and _stamina.furthest == 2 and _stamina.rewinds_used == 1, "two waves, one rewind: 1 stamina, mark 2, 1 rewind")
	_check(_session_of(board).hints_used == hints_two, "the rewind put wave 2's hint count back (%d)" % _session_of(board).hints_used)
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
	_check(_session_of(board).hints_used == hints_two and int(board.get("_hint_max_tier")) == tier_two and int(board.get("_hint_turn")) == 1,
		"back from Settings the hint state is that of wave 2's planning (%d hints, tier %d, turn %d)" % [
			_session_of(board).hints_used, int(board.get("_hint_max_tier")), int(board.get("_hint_turn"))])
	_plan_and_pulse(board, false)
	_check(_stamina.stamina == 1, "wave 2 after Settings is not new: nothing comes back")
	_check(bool(board.call("rewind", true)) == false and board.call("rewind_refusal", true) == RewindStamina.REASON_NO_STAMINA,
		"to wave 1 is refused with 1 stamina")
	_check(bool(board.call("rewind", false)) and _session_of(board).turn_index == 1, "a rewind works after the round trip (the recorded layouts came along)")
	_check(_session_of(board).hints_used == hints_two and int(board.get("_hint_max_tier")) == tier_two and int(board.get("_hint_turn")) == 1,
		"with wave 2's hint state (%d hints)" % _session_of(board).hints_used)
	# Back to wave 1: its hint state was recorded BEFORE Settings and came
	# along in the resume state.
	_stamina.set_stamina(1)
	_check(bool(board.call("rewind", true)) and _session_of(board).turn_index == 0, "to wave 1 after the round trip (from wave 2: costs 1)")
	_check(_session_of(board).hints_used == hints_one and int(board.get("_hint_max_tier")) == tier_one and int(board.get("_hint_turn")) == 0,
		"the hint state of wave 1's planning survived Settings (%d hints, tier %d, turn %d; wanted %d, %d, 0)" % [
			_session_of(board).hints_used, int(board.get("_hint_max_tier")), int(board.get("_hint_turn")), hints_one, tier_one])
	_navigations.clear()
	var session: GameSession = _play_to_end(board)
	board.call("skip_replay")
	await _frames(3)
	var sent: Dictionary = {}
	for entry: Dictionary in _navigations:
		if entry["screen"] == &"level_complete":
			sent = entry["params"]
	_check(int(sent.get("rewinds_used", -1)) == 3, "the navigation carries rewinds_used = 3 (%s)" % str(sent.get("rewinds_used")))
	_check(sent.get("rewinds_used") is int, "as plain data")
	var complete: Node = main.get(&"current_screen") as Node
	_check(complete != null and _find_row(complete, "Rewinds used") == "3", "the result screen shows 'Rewinds used' 3")
	_check(session.outcome == GameTypes.OUTCOME_WIN and int(sent.get("stars", 0)) == session.stars, "the stars are the session's (%d)" % session.stars)
	main.queue_free()
	await _frames(2)
	_check_no_errors("through Main")


## The board's action log (spec 15.28): its events, and their kinds.
func _log_events(board: Control) -> Array:
	var actions: Object = board.call(&"get_action_log") if board != null and board.has_method(&"get_action_log") else null
	return actions.call(&"events") if actions != null else []


func _log_kinds(events: Array) -> Array:
	var kinds: Array = []
	for event: Variant in events:
		kinds.append((event as Dictionary).get("k", "?"))
	return kinds
