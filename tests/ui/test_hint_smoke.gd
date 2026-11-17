extends SceneTree
## Headless smoke test of the hint states that go beyond one turn (spec
## 15.17, fairness rule F1), on the real game board:
##
##   godot --headless --path . --script res://tests/ui/test_hint_smoke.gd
##
## Part 1, "ready": on a level whose stored solution re-arranges before the
## second wave, with the first arrangement on the board, Hint shows the
## check (TIER_SOLVED) and the chip says "Pulse, then ask again"; after the
## pulse the status line says that the wave needs a new arrangement, and
## Hint points at the change.
## Part 2, "lost": on a level where the hint itself says that no way to win
## is known after some waves with an empty board, Hint shows TIER_LOST with
## the cross, the chip says "No way to win now" and offers Restart, the
## announcement says so, another press changes nothing, and the chip's
## Restart button starts the level again.
## Part 3: following the board's hints with the board's own edit calls wins
## a whole level (the first level that needs a change on a later wave, and
## the level whose solution changes the board on the most waves).
##
## Levels are picked at run time from the shipped data (the first that
## fits), so nothing depends on one level's numbers. A part whose kind of
## level does not exist is skipped and says so.
##
## A check also fails when the engine logs an error. Exit code = number of
## failed checks. Progress and settings go to scratch files.

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const HintFollower := preload("res://tests/hint_follower.gd")
const LevelArgs := preload("res://tests/level_args.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_hint_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_hint_smoke_settings.cfg"


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		# Noise from the editor-bridge addons' autoloads, not from the game.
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
var _saves: Node = null
var _settings: Node = null
var _real_settings_path: String = ""
var _last_announcement: String = ""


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


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	print("")
	print("=== hint smoke test (ready, lost, following) ===")
	var events: Node = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(events != null and _saves != null and _settings != null, "autoloads are in the tree")
	if events == null or _saves == null or _settings == null:
		_finish()
		return
	# Never touch the player's progress or settings.
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	events.connect("announce", func(text: String) -> void: _last_announcement = text)

	var levels: Array[LevelData] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = LevelArgs.level_path(n)
		if FileAccess.file_exists(path):
			var level: LevelData = LevelData.load_from_file(path)
			if level.is_valid() and level.has_solution:
				levels.append(level)
	_check(not levels.is_empty(), "shipped levels with solutions exist")

	await _test_ready(levels)
	await _test_lost(levels)
	await _test_following(levels)
	_finish()


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(SCRATCH_SETTINGS)
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


func _make_board(number: int) -> Control:
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", {"level_number": number})
	root.add_child(board)
	return board


func _free_board(board: Control) -> void:
	if board != null and is_instance_valid(board):
		board.queue_free()
	await _frames(2)


func _session_of(board: Control) -> GameSession:
	return board.get("session") as GameSession


func _status_text(board: Control) -> String:
	var label: Label = board.find_child("Status", true, false) as Label
	return label.text if label != null else ""


## Starts the pulse, skips its replay and waits until the next Plan phase (or
## the end of the level).
func _pulse(board: Control) -> void:
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(3)


# ----------------------------------------------------------------------------
# Part 1: ready, and the nudge on the next wave
# ----------------------------------------------------------------------------

func _test_ready(levels: Array[LevelData]) -> void:
	print("")
	print("--- ready: the check, 'then ask again', and the nudge on the next wave ---")
	var picked: LevelData = null
	for level: LevelData in levels:
		if level.turns >= 2 and not level.solution_actions(1).is_empty():
			picked = level
			break
	if picked == null:
		print("  skip  no level re-arranges before its second wave")
		return
	print("  level %d \"%s\"" % [picked.number, picked.name])
	var board: Control = _make_board(picked.number)
	await _frames(2)
	board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var overlay: Control = board.call("get_hint_overlay") as Control
	_check(bool(board.call("play_solution_step")), "the stored first arrangement is on the board")
	var tier: int = int(board.call("show_hint"))
	await _frames(1)
	var title: Label = overlay.get_node("HintChip/Row/Title") as Label
	var restart: Button = overlay.get_node("HintChip/Row/HintRestartButton") as Button
	_check(tier == HintPlanner.TIER_SOLVED and bool(overlay.call("is_showing")), "Hint shows the check: nothing to change (tier %d)" % tier)
	_check(title != null and title.text == "Pulse, then ask again", "the chip says that the next wave needs the hint again ('%s')" % (title.text if title != null else ""))
	_check(restart != null and not restart.visible, "no Restart button while the level can be won")
	_check(_last_announcement.begins_with("Hint: nothing to change for this wave. Send the pulse, then ask for the hint again"), "and it is announced ('%s')" % _last_announcement)
	_check(int(board.call("show_hint")) == HintPlanner.TIER_SOLVED, "another press stays on the check")
	await _pulse(board)
	_check(not session.is_finished and session.turn_index == 1, "the second wave is being planned")
	_check(not bool(board.call("is_hint_visible")), "the pulse hid the hint")
	_check(_status_text(board).contains("This wave needs a new arrangement."), "the status line says that this wave needs a change ('%s')" % _status_text(board))
	tier = int(board.call("show_hint"))
	await _frames(1)
	var hint: Dictionary = board.call("get_hint")
	var plan: Dictionary = hint["plan"]
	_check((tier == HintPlanner.TIER_BROAD or tier == HintPlanner.TIER_CELL) and not (plan["top"] as Dictionary).is_empty(), "Hint points at the change of the second wave (tier %d)" % tier)
	_check(title.text == "Hint", "the chip is back to 'Hint' ('%s')" % title.text)
	_check_no_errors("in the ready state")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 2: lost, and Restart
# ----------------------------------------------------------------------------

func _test_lost(levels: Array[LevelData]) -> void:
	print("")
	print("--- lost: the cross, 'No way to win now', Restart ---")
	var picked: LevelData = null
	var idle: int = 0
	for level: LevelData in levels:
		for late: int in range(1, level.turns):
			var report: Dictionary = HintFollower.play(level, {"late": late})
			if bool(report["told_lost"]) and int(report["hints"]) > 0 and int(report["failed_turn"]) == late:
				picked = level
				idle = late
				break
		if picked != null:
			break
	if picked == null:
		print("  skip  no level is lost after waves with an empty board (every level forgives them)")
		return
	print("  level %d \"%s\", %d wave(s) with an empty board" % [picked.number, picked.name, idle])
	var board: Control = _make_board(picked.number)
	await _frames(2)
	board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var overlay: Control = board.call("get_hint_overlay") as Control
	for i: int in idle:
		await _pulse(board)
	_check(not session.is_finished and session.turn_index == idle, "wave %d is being planned" % (idle + 1))
	var tier: int = int(board.call("show_hint"))
	await _frames(1)
	var title: Label = overlay.get_node("HintChip/Row/Title") as Label
	var restart: Button = overlay.get_node("HintChip/Row/HintRestartButton") as Button
	_check(tier == HintPlanner.TIER_LOST and bool(overlay.call("is_showing")) and bool(board.call("is_hint_visible")), "Hint shows that the level is lost (tier %d)" % tier)
	_check(title.text == "No way to win now", "the chip says so ('%s')" % title.text)
	_check(restart.is_visible_in_tree(), "and offers Restart")
	_check(overlay.call("hinted_cell") == Vector2i(-1, -1), "it points at no cell")
	_check(_last_announcement.contains("no known way to win") and _last_announcement.contains("Restart"), "it is announced ('%s')" % _last_announcement)
	var buttons: Array = overlay.call("focus_buttons")
	_check(buttons.size() >= 2 and buttons[0] == restart, "Restart is the chip's first button in Tab order")
	_check(int(board.call("show_hint")) == HintPlanner.TIER_LOST, "another press stays there")
	_check(session.score == _session_of(board).score and session.hints_used == 2, "it costs nothing (hints used %d)" % session.hints_used)
	restart.emit_signal("pressed")
	await _frames(3)
	var fresh: GameSession = _session_of(board)
	_check(fresh != null and fresh.turn_index == 0 and not fresh.is_finished, "the chip's Restart starts the level again")
	_check(not bool(board.call("is_hint_visible")) and not restart.is_visible_in_tree(), "and the hint is gone")
	_check(int(board.call("show_hint")) != HintPlanner.TIER_LOST, "the fresh attempt gets a real hint")
	_check_no_errors("in the lost state")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 3: following the board's hints wins
# ----------------------------------------------------------------------------

func _test_following(levels: Array[LevelData]) -> void:
	print("")
	print("--- following the board's hints, wave after wave, wins ---")
	# The first level that needs a change on a later wave (the case that
	# used to fail), and the level with the most later changes.
	var first: LevelData = levels[0]
	var busiest: LevelData = levels[0]
	var most: int = -1
	var found_first: bool = false
	for level: LevelData in levels:
		var later: int = 0
		for turn: int in range(1, level.turns):
			if not level.solution_actions(turn).is_empty():
				later += 1
		if later > 0 and not found_first:
			first = level
			found_first = true
		if later > most:
			most = later
			busiest = level
	await _follow(first)
	if busiest != first:
		await _follow(busiest)


func _follow(picked: LevelData) -> void:
	print("  level %d \"%s\"" % [picked.number, picked.name])
	var board: Control = _make_board(picked.number)
	await _frames(2)
	board.call("close_dialog")
	await _frames(1)
	var session: GameSession = _session_of(board)
	var stuck: bool = false
	while not session.is_finished and not stuck:
		var guard: int = 0
		while guard < 60:
			guard += 1
			var tier: int = int(board.call("show_hint"))
			if tier == HintPlanner.TIER_SOLVED:
				break
			if tier == HintPlanner.TIER_NONE or tier == HintPlanner.TIER_LOST:
				stuck = true
				break
			if tier != HintPlanner.TIER_EXACT:
				continue
			var hint: Dictionary = board.call("get_hint")
			var top: Dictionary = (hint["plan"] as Dictionary)["top"]
			var done: bool = false
			match StringName(top["kind"]):
				HintPlanner.KIND_PLACE:
					done = board.call("place_operator_at", top["pos"], int(top["type"]), top["dir"])
				HintPlanner.KIND_REMOVE:
					done = board.call("remove_operator_at", top["pos"])
				HintPlanner.KIND_ROTATE:
					# One quarter turn, as the Rotate key does; the hint is asked again.
					done = board.call("rotate_operator_at", top["pos"])
				HintPlanner.KIND_MOVE:
					done = board.call("move_operator_to", top["from"], top["pos"])
				HintPlanner.KIND_REPLACE:
					done = board.call("remove_operator_at", top["pos"]) and board.call("place_operator_at", top["pos"], int(top["type"]), top["dir"])
			if not done:
				stuck = true
				print("          the board refused: %s" % HintPlanner.describe(hint["plan"], HintPlanner.TIER_EXACT))
				break
			await _frames(1)
		if guard >= 60:
			stuck = true
		if not stuck:
			await _pulse(board)
	_check(not stuck, "every hint could be followed on the board")
	_check(session.is_finished and session.outcome == GameTypes.OUTCOME_WIN, "following the hints wins level %d (outcome '%s', %d stars)" % [picked.number, session.outcome, session.stars])
	_check_no_errors("while following the hints")
	await _free_board(board)
