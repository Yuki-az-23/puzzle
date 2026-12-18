extends SceneTree
## Headless smoke test of the hint states that go beyond one turn (spec
## 15.17, fairness rule F1), on the real game board:
##
##   godot --headless --path . --script res://tests/ui/test_hint_smoke.gd
##
## Part 1, "ready": on a level whose stored solution re-arranges before the
## second wave, with the first arrangement on the board, Hint shows the
## check (TIER_SOLVED) and the chip says "Pulse, then ask again" ("Tap the
## Observer, then ask again" where no Pulse shows); after the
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
## Part 4, "chip": on every level, at each tier of the first hint, the
## chip covers no source, collector or operator, nor the hinted cell, stays
## on the board's side of the screen (not under the HUD panel); and on every
## level with a source on the top row, a hint placed on the cell under that
## source puts the chip off the source too.
## Part 5, "compact chip": at font scale 2.0 on 960x540 and 1024x576 frames
## (the compact layout), on every level, for the first hint's tiers and for
## the hint after one solution step, the chip stays inside its area, on the
## board's side of the screen and off the HUD panel, and every chip button
## that Tab reaches is on screen and clear of the HUD panel; it switches to
## two rows or a stack rather than run past the area.
## Part 6, "portrait chip" (spec 15.25): upright at 390x664 and 360x560, on
## every level, for the first hint's tiers and the hint after one solution
## step, the chip's area, the chip and every chip button Tab reaches lie
## inside the HUD's board_area() (between the info strip and the control
## panel), and the chip is clear of both.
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
const UiStyle := preload("res://src/ui/ui_style.gd")

const GameBoard := preload("res://src/main/game_board.gd")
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
	print("=== hint smoke test (ready, lost, following, chip) ===")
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
	_test_dead_end_words(levels)
	await _test_lost(levels)
	await _test_following(levels)
	await _test_chip(levels)
	await _test_compact_chip(levels)
	await _test_portrait_chip(levels)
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
	var title: Label = overlay.get_node("HintChip/Row/Head/Title") as Label
	var restart: Button = overlay.get_node("HintChip/Row/Buttons/HintRestartButton") as Button
	_check(tier == HintPlanner.TIER_SOLVED and bool(overlay.call("is_showing")), "Hint shows the check: nothing to change (tier %d)" % tier)
	# A board with no Pulse button (1-13) names the Observer (final review J4).
	var chip_want: String = "Pulse, then ask again" if picked.has_auto_pulse() else "Tap the Observer, then ask again"
	_check(title != null and title.text == chip_want, "the chip says that the next wave needs the hint again ('%s')" % (title.text if title != null else ""))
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

## The dead-end words (spec 15.39) name Rewind only where the level shows it.
func _test_dead_end_words(levels: Array[LevelData]) -> void:
	print("")
	print("--- dead end: the words name a way back the level shows ---")
	var three: LevelData = null
	var ten: LevelData = null
	for level: LevelData in levels:
		if level.number == 19:
			three = level
		elif level.number == 44:
			ten = level
	_check(three != null and ten != null, "levels 19 and 44 are loaded")
	if three == null or ten == null:
		return
	var restart_form: String = "This try can't be won from here. Restart for a fresh start."
	var rewind_form: String = "This try can't be won from here. Rewind a wave or restart."
	_check(GameBoard.dead_end_words(three, false) == restart_form, "level 19 (no Rewind) says Restart only")
	_check(GameBoard.dead_end_words(ten, false) == rewind_form, "level 44 says Rewind a wave or restart")
	_check(GameBoard.dead_end_words(three, true) == rewind_form, "Show all controls puts Rewind into level 19's words")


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
	var title: Label = overlay.get_node("HintChip/Row/Head/Title") as Label
	var restart: Button = overlay.get_node("HintChip/Row/Buttons/HintRestartButton") as Button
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


# ----------------------------------------------------------------------------
# Part 4: the chip never covers a piece
# ----------------------------------------------------------------------------

func _test_chip(levels: Array[LevelData]) -> void:
	print("")
	print("--- chip: never over a piece or the hinted cell ---")
	var covered: PackedStringArray = PackedStringArray()
	var outside: PackedStringArray = PackedStringArray()
	var shown: int = 0
	var top_row: int = 0
	for level: LevelData in levels:
		var board: Control = _make_board(level.number)
		await _frames(2)
		board.call("close_dialog")
		await _frames(1)
		var overlay: Control = board.call("get_hint_overlay") as Control
		for press: int in 3:
			var tier: int = int(board.call("show_hint"))
			await _frames(1)
			if not bool(overlay.call("is_showing")):
				continue
			shown += 1
			var problem: String = _chip_problem(board, overlay)
			if problem.begins_with("covers"):
				covered.append("L%d tier %d %s" % [level.number, tier, problem])
			elif not problem.is_empty():
				outside.append("L%d tier %d %s" % [level.number, tier, problem])
		# A hint right under a source on the top row.
		var session: GameSession = _session_of(board)
		for source: LevelData.SourceDef in session.grid.sources:
			var below: Vector2i = source.pos + GameTypes.DIR_DOWN
			if source.pos.y != 0 or not session.grid.in_bounds(below):
				continue
			top_row += 1
			var plan: Dictionary = {"top": {"kind": HintPlanner.KIND_PLACE, "pos": below, "type": GameTypes.OpType.ADDER, "dir": GameTypes.DIR_DOWN}}
			overlay.call("show_plan", plan, HintPlanner.TIER_EXACT, level.grid_size, level.tutorial.has_steps())
			await _frames(1)
			var problem: String = _chip_problem(board, overlay)
			if not problem.is_empty():
				covered.append("L%d hint under top-row source %s: %s" % [level.number, str(source.pos), problem])
			break
		await _free_board(board)
	_check(shown >= levels.size(), "the first hint was shown on every level (%d times)" % shown)
	_check(covered.is_empty(), "the chip covers no source, collector, operator or hinted cell%s" % ("" if covered.is_empty() else ": " + "; ".join(covered)))
	_check(outside.is_empty(), "the chip stays on the board, clear of the HUD panel%s" % ("" if outside.is_empty() else ": " + "; ".join(outside)))
	_check(top_row > 0, "levels with a source on the top row were tried (%d)" % top_row)
	_check_no_errors("while placing the chip")


## "" when the chip is fine, else what is wrong. The pieces are worked out
## here from the session, not asked of the overlay.
func _chip_problem(board: Control, overlay: Control) -> String:
	var chip: Control = overlay.get_node("HintChip") as Control
	var chip_rect: Rect2 = chip.get_global_rect()
	var session: GameSession = _session_of(board)
	var cells: Array[Vector2i] = []
	for source: LevelData.SourceDef in session.grid.sources:
		cells.append(source.pos)
	for collector: LevelData.CollectorDef in session.grid.collectors:
		cells.append(collector.pos)
	for op: RefCounted in session.operators_placed():
		cells.append(op.get("pos"))
	var hinted: Vector2i = overlay.call("hinted_cell")
	if hinted.x >= 0:
		cells.append(hinted)
	var hits: PackedStringArray = PackedStringArray()
	for cell: Vector2i in cells:
		var rect: Rect2 = board.call("get_cell_rect", cell)
		if rect.intersection(chip_rect).get_area() > 0.5:
			hits.append(str(cell))
	if not hits.is_empty():
		return "covers %s (chip %s)" % [", ".join(hits), str(chip_rect)]
	var panel: Control = board.get_node_or_null("HUD/Panel") as Control
	if panel != null and panel.get_global_rect().intersects(chip_rect):
		return "under the HUD panel (chip %s)" % str(chip_rect)
	if not board.get_global_rect().encloses(chip_rect):
		return "off the board (chip %s, board %s)" % [str(chip_rect), str(board.get_global_rect())]
	return ""


# ----------------------------------------------------------------------------
# Part 5: the chip at font scale 2.0 in the compact layout
# ----------------------------------------------------------------------------

func _test_compact_chip(levels: Array[LevelData]) -> void:
	print("")
	print("--- compact chip: font scale 2.0 at 960x540 and 1024x576 ---")
	_settings.call("set_font_scale", 2.0)
	var problems: PackedStringArray = PackedStringArray()
	var shown: int = 0
	var wrapped: int = 0
	for frame_size: Vector2 in [Vector2(960.0, 540.0), Vector2(1024.0, 576.0)]:
		for level: LevelData in levels:
			var frame: Control = Control.new()
			frame.size = frame_size
			root.add_child(frame)
			var packed: PackedScene = load(BOARD_SCENE) as PackedScene
			var board: Control = packed.instantiate() as Control
			board.call("setup", {"level_number": level.number})
			frame.add_child(board)
			await _frames(2)
			board.call("close_dialog")
			await _frames(1)
			var overlay: Control = board.call("get_hint_overlay") as Control
			var at: String = "L%d %dx%d" % [level.number, roundi(frame_size.x), roundi(frame_size.y)]
			for press: int in 4:
				if press == 3:
					board.call("hide_hint")
					board.call("play_solution_step")
					await _frames(1)
				var tier: int = int(board.call("show_hint"))
				await _frames(1)
				if not bool(overlay.call("is_showing")):
					continue
				shown += 1
				if int(overlay.call("chip_layout")) != 0:
					wrapped += 1
				var problem: String = _compact_chip_problem(board, overlay, frame_size)
				if not problem.is_empty():
					problems.append("%s tier %d: %s" % [at, tier, problem])
			frame.queue_free()
			await _frames(2)
	_settings.call("set_font_scale", 1.0)
	_check(shown >= levels.size() * 2, "the hint was shown on every level at both sizes (%d times)" % shown)
	_check(wrapped > 0, "the chip wraps on some level at font scale 2.0 (%d times)" % wrapped)
	_check(problems.is_empty(), "at font scale 2.0 the chip stays in its area, off the HUD, its buttons on screen%s" % ("" if problems.is_empty() else ": " + "; ".join(problems)))
	_check_no_errors("while placing the compact chip")


func _compact_chip_problem(board: Control, overlay: Control, frame_size: Vector2) -> String:
	var chip: Control = overlay.get_node("HintChip") as Control
	var local: Rect2 = overlay.call("chip_rect")
	var area: Rect2 = overlay.get("chip_area")
	if area.has_area() and not area.grow(1.0).encloses(local):
		return "outside its area (chip %s, area %s)" % [str(local), str(area)]
	var chip_rect: Rect2 = chip.get_global_rect()
	# No side panel any more (spec 15.34): the chip and its buttons are
	# under no part of the HUD's layout plan, and on screen, which under the
	# plan's page_scroll step is the scrolled page (the HUD's own rect).
	var hud: Control = board.find_child("HUD", true, false) as Control
	var plan: Dictionary = hud.call("layout_plan")
	var screen: Rect2 = Rect2(Vector2.ZERO, frame_size).grow(0.5)
	if (plan.get(&"steps", []) as Array).has(&"page_scroll"):
		screen = hud.get_global_rect().grow(0.5)
	var part: String = _plan_part_under(hud, plan, chip_rect)
	if not part.is_empty():
		return "under the HUD's %s (chip %s)" % [part, str(chip_rect)]
	for button: Button in overlay.call("focus_buttons"):
		var rect: Rect2 = button.get_global_rect()
		if not screen.encloses(rect) or not _plan_part_under(hud, plan, rect).is_empty():
			return "button %s off screen or under the HUD (%s)" % [button.name, str(rect)]
	return ""


## The first part of the HUD's layout `plan` (other than the board) that
## `global_rect` overlaps, or "".
func _plan_part_under(hud: Control, plan: Dictionary, global_rect: Rect2) -> String:
	var rects: Dictionary = plan.get(&"rects", {})
	for part_id: Variant in rects:
		if part_id == &"board":
			continue
		var local_rect: Rect2 = rects[part_id]
		var part_rect: Rect2 = Rect2(hud.get_global_transform() * local_rect.position, local_rect.size)
		if part_rect.intersects(global_rect):
			return String(part_id)
	return ""


# ----------------------------------------------------------------------------
# Part 6: the chip upright (spec 15.25)
# ----------------------------------------------------------------------------

func _test_portrait_chip(levels: Array[LevelData]) -> void:
	print("")
	print("--- portrait chip: 390x664 and 360x560 ---")
	var problems: PackedStringArray = PackedStringArray()
	var shown: int = 0
	for frame_size: Vector2 in [Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		for level: LevelData in levels:
			UiStyle.set_form(UiStyle.FORM_UPRIGHT)
			var frame: Control = Control.new()
			frame.size = frame_size
			root.add_child(frame)
			var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
			board.call("setup", {"level_number": level.number})
			frame.add_child(board)
			await _frames(2)
			board.call("close_dialog")
			await _frames(2)
			var overlay: Control = board.call("get_hint_overlay") as Control
			var at: String = "L%d %dx%d" % [level.number, roundi(frame_size.x), roundi(frame_size.y)]
			for press: int in 4:
				if press == 3:
					board.call("hide_hint")
					board.call("play_solution_step")
					await _frames(1)
				var tier: int = int(board.call("show_hint"))
				await _frames(1)
				if not bool(overlay.call("is_showing")):
					continue
				shown += 1
				var problem: String = _portrait_chip_problem(board, overlay)
				if not problem.is_empty():
					problems.append("%s tier %d: %s" % [at, tier, problem])
			frame.queue_free()
			await _frames(2)
			UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_check(shown >= levels.size() * 2, "the hint was shown upright on every level at both sizes (%d times)" % shown)
	_check(problems.is_empty(), "upright the chip and its buttons stay between the header and the control row%s" % ("" if problems.is_empty() else ": " + "; ".join(problems)))
	_check_no_errors("while placing the chip upright")


func _portrait_chip_problem(board: Control, overlay: Control) -> String:
	var hud: Control = board.find_child("HUD", true, false) as Control
	# The chip's area is the band between the header and the control row
	# (GameBoard.chip_band() of the HUD's layout plan, spec 15.34).
	var plan: Dictionary = hud.call("layout_plan")
	var local_band: Rect2 = board.call(&"chip_band", plan.get(&"rects", {}), board.size.x, float(board.call("board_margin")) * 0.5, hud.call("board_area"))
	var area: Rect2 = Rect2(hud.get_global_transform() * local_band.position, local_band.size).grow(1.0)
	var chip_area: Rect2 = overlay.get("chip_area")
	var global_chip_area: Rect2 = Rect2(overlay.get_global_transform() * chip_area.position, chip_area.size)
	if not chip_area.has_area() or not area.encloses(global_chip_area):
		return "its area %s is not inside the band %s" % [str(global_chip_area), str(area)]
	var chip_rect: Rect2 = (overlay.get_node("HintChip") as Control).get_global_rect()
	if not area.encloses(chip_rect):
		return "the chip %s is not inside the band %s" % [str(chip_rect), str(area)]
	# The HUD's parts are where its layout plan puts them (no side panel or
	# info strip any more): the chip is under none of them.
	var part: String = _plan_part_under(hud, plan, chip_rect)
	if not part.is_empty():
		return "the chip %s is under the %s" % [str(chip_rect), part]
	for button: Button in overlay.call("focus_buttons"):
		if not area.encloses(button.get_global_rect()):
			return "button %s %s is outside the band" % [button.name, str(button.get_global_rect())]
	return ""
