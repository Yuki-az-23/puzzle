extends SceneTree
## Headless smoke test of the hint states that go beyond one turn (spec
## 15.17, fairness rule F1), on the real game board:
##
##   godot --headless --path . --script res://tests/ui/test_hint_smoke.gd
##
## Part 1, "presses" (phone audit 2026-12-22, D1 to D4): the hint has no box.
## Press by press it lights the stream, frames the cell and says exactly what
## to do; the help sentence speaks and is the hint's while it shows (an edit
## writes the new words, a refusal stands until the next action); the pips on
## the Hint button count the presses; the press after the last one and Escape
## put the hint away, and the board's own line is back.
## Part 2, "ready": on a level whose stored solution re-arranges before the
## second wave, with the first arrangement on the board, Hint says that this
## wave is ready and how to send it, with one pip and Pulse's halo lifted; a
## second press puts it away; after the pulse the status line says that the
## wave needs a change, and Hint points at it.
## Part 3, "lost": on a level where the hint itself says that no way to win
## is known after some waves with an empty board, Hint names the way back and
## lights its button: Restart where the level shows no Rewind, Rewind where
## it does and the stamina is there; a second press puts it away; Restart
## and Rewind both end it.
## Part 4: following the board's hints with the board's own edit calls wins
## a whole level (the first level that needs a change on a later wave, and
## the level whose solution changes the board on the most waves).
## Part 5, "marks": on every level, upright at 402x679 and 360x560, sideways
## at 752x290, and at 1280x720 and 960x540, for every press of the first hint
## and of the hint after the first wave: the lit stream lies on no Emitter
## and no Observer, its glow, a move's arrow, a stream's count plate and a
## lost cross keep off the counts and the marked cells, the frame is on the
## cell the words name and at least 2 px wide, the pips are inside the
## button, and the help sentence is one of the hint's three forms, whole.
## A move's arrow lies on nothing and is named by the sentence, or there is no
## room for one and the sentence speaks of none (tests/ui/move_arrows.gd).
## Part 6, "words": every sentence a hint can say fits its place in every
## language, on small and large phones, upright and sideways, at font scales
## 1.0 and 2.0.
## Part 7, "own": on phones held upright, 390 to 360 points wide, the first
## press writes the level's own hint of levels 1 to 32 whole, in every
## language, on a line more where there is room, or in a type at most 15%
## smaller than the line's. On smaller ones and at larger text sizes the type
## goes down no further than that either, and its box lies on nothing.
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
const HintOverlay := preload("res://src/ui/hint_overlay.gd")
const HintStream := preload("res://src/ui/hint_stream.gd")
const HintPips := preload("res://src/ui/hint_pips.gd")
const LitMark := preload("res://src/ui/lit_mark.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const FollowMarks := preload("res://src/ui/follow_marks.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Hud := preload("res://src/ui/hud.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const LevelArgs := preload("res://tests/level_args.gd")
const MoveArrows := preload("res://tests/ui/move_arrows.gd")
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
## Part 5: the marked moves at one window size, and those with no room for an
## arrow.
var _moves: int = 0
var _bare_moves: int = 0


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
	print("=== hint smoke test (presses, ready, lost, following, marks, words) ===")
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
	# These parts are about the hint, not about a first visit.
	_saves.call("mark_all_tutorials_seen")

	var only: PackedStringArray = OS.get_cmdline_user_args()
	if only.is_empty() or only.has("--states"):
		await _test_presses(levels)
		await _test_ready(levels)
		await _test_wins_already()
		_test_dead_end_words()
		await _test_lost(levels)
		await _test_following(levels)
		await _test_the_next_step_is_heard()
		await _test_tile_first()
	if only.is_empty() or only.has("--marks"):
		await _test_marks(levels)
	if only.is_empty() or only.has("--words"):
		await _test_words(levels)
	if only.is_empty() or only.has("--own"):
		await _test_own_hints(levels)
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


func _hud_of(board: Control) -> Hud:
	return board.find_child("HUD", true, false) as Hud


func _pips_of(board: Control) -> Vector2i:
	return ((_hud_of(board).hint_button as Button).get_node("HintPips") as HintPips).pips


func _is_lit(button: Button) -> bool:
	return (LitMark.of(button) as LitMark).lit


## The help sentence is in the hint's own light (Hud.set_hint_voice()).
func _voice_is_lit(board: Control) -> bool:
	var label: Label = board.find_child("Status", true, false) as Label
	return label.get_theme_color(&"font_color") == UiStyle.color(&"light.solus")


## What the shown hint's sentence is now: its three written forms.
func _forms_of(board: Control) -> PackedStringArray:
	var words: Dictionary = board.call("_hint_words")
	return PackedStringArray([words["long"], words["short"], words["tiny"]])


func _open(number: int) -> Control:
	var board: Control = _make_board(number)
	await _frames(2)
	board.call("close_dialog")
	await _frames(1)
	return board


## TILE FIRST (GameBoard.wanted_tile(), OperatorTray's WANTED): on a level with
## several pieces the second press names a piece that is not in hand, so the
## words begin with its tile and the tray frames it; once it is in hand both
## point at the framed cell, and with another piece in hand they are back. On
## a level with one piece it is always in hand.
func _test_tile_first() -> void:
	print("--- the tile comes first ---")
	var board: Control = await _open(33)
	var tray: Control = _hud_of(board).operator_tray
	board.set_process(false)
	board.call("_process", 0.02)
	_check(int(board.call("wanted_tile")) == -1 and int(tray.call("wanted")) == -1, "with no step on screen no tile is framed")
	board.call("show_hint")
	board.call("_process", 0.02)
	_check(int(tray.call("wanted")) == -1, "the first press lights a stream, no tile")
	board.call("show_hint")
	var top: Dictionary = (board.call("get_hint")["plan"] as Dictionary)["top"]
	var type: int = int(top["type"])
	var name: String = String(board.call("signed_written", type))
	board.call("_process", 0.02)
	_check(top["kind"] == HintPlanner.KIND_PLACE and int(tray.call("wanted")) == type, "the second press frames the tile of the piece it names (%d, %s)" % [int(tray.call("wanted")), top])
	_check(_forms_of(board)[0] == "Hint: tap %s, then tap the framed cell." % name and _forms_of(board).has(_status_text(board)), "and says so first ('%s')" % _status_text(board))
	var early: float = float(tray.call("wanted_level"))
	board.call("_process", 0.2)
	board.call("_process", 0.2)
	board.call("_process", 0.2)
	_check(early > 0.0 and early < 0.2 and float(tray.call("wanted_level")) == 1.0, "the line rises, it does not flash (%.2f to %.2f)" % [early, float(tray.call("wanted_level"))])
	var other: int = -1
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if op_type != type and bool(tray.call("tile_shown", op_type)):
			other = op_type
	board.call("arm_operator", other)
	board.call("_process", 0.02)
	_check(int(tray.call("wanted")) == type, "with another piece in hand it stays")
	board.call("arm_operator", type)
	board.call("_process", 0.02)
	_check(int(tray.call("wanted")) == -1 and float(tray.call("wanted_level")) == 0.0, "in hand: the tile's frame is gone")
	_check(_forms_of(board)[0] == "Hint: put %s in the framed cell." % name and _forms_of(board).has(_status_text(board)), "and the words go on to the cell ('%s')" % _status_text(board))
	await _free_board(board)
	board = await _open(8)
	board.set_process(false)
	for press: int in 3:
		board.call("show_hint")
		board.call("_process", 0.02)
		_check(int(_hud_of(board).operator_tray.call("wanted")) == -1, "one kind of piece: press %d frames no tile" % (press + 1))
	_check(_status_text(board).begins_with("Hint: put"), "and asks for no tap on it ('%s')" % _status_text(board))
	_check_no_errors("while the tile comes first")
	await _free_board(board)
	await _test_tile_after_a_clear()


## A piece tapped away comes back with the next tap on its cell, whatever is
## in hand (THE TAP CYCLE GOES ON), until the player does something else. The
## hint's line and follow me's say then again which tile comes first: they
## went on asking for the framed cell, and the tap put the wrong piece there.
func _test_tile_after_a_clear() -> void:
	var board: Control = await _open(32)
	var session: GameSession = _session_of(board)
	var kin: int = GameTypes.OpType.ADDER
	# The one cell its stored wave 1 uses.
	var pos: Vector2i = Vector2i(3, 0)
	board.call("place_operator_at", pos, kin)
	board.call("arm_operator", GameTypes.OpType.SUBTRACTOR)
	board.call("show_hint")
	for tap: int in 4:
		board.call("_activate_cell", pos)
	_check(session.get_operator(pos) == null and int(board.call("placing_type_at", pos)) == kin, "level 32: a Kin tapped away comes back with the next tap, a Tide in hand")
	if (board.call("get_hint_overlay") as HintOverlay).tier == HintPlanner.TIER_BROAD:
		board.call("show_hint")
	var asked: String = _forms_of(board)[0]
	_check(int(board.call("wanted_tile")) == kin and asked.begins_with("Hint: tap %s, then" % String(board.call("signed_written", kin))), "level 32: after another act the hint asks for the Kin's tile ('%s')" % asked)
	_check(_forms_of(board).has(_status_text(board)), "level 32: and the line on the screen says it ('%s')" % _status_text(board))
	_check_no_errors("after a clear")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 1: press by press
# ----------------------------------------------------------------------------

func _test_presses(levels: Array[LevelData]) -> void:
	print("")
	print("--- presses: the stream, the cell, exactly, off ---")
	var three: LevelData = null
	var two: LevelData = null
	for level: LevelData in levels:
		var first: int = HintPlanner.first_tier(HintPlanner.plan(GameSession.create(level)))
		if first == HintPlanner.TIER_BROAD and level.number >= 14 and three == null:
			three = level
		elif first == HintPlanner.TIER_CELL and two == null:
			two = level
	_check(three != null, "a level's first hint is a stream")
	if three != null:
		await _press_through(three, [HintPlanner.TIER_BROAD, HintPlanner.TIER_CELL, HintPlanner.TIER_EXACT])
		await _hint_owns_the_line(three)
	if two == null:
		print("  skip  every level's first hint is a stream")
	else:
		await _press_through(two, [HintPlanner.TIER_CELL, HintPlanner.TIER_EXACT])


func _press_through(level: LevelData, tiers: Array[int]) -> void:
	print("  level %d \"%s\"" % [level.number, level.name])
	var board: Control = await _open(level.number)
	var session: GameSession = _session_of(board)
	var overlay: HintOverlay = board.call("get_hint_overlay") as HintOverlay
	var button: Button = _hud_of(board).hint_button
	# A hint is a board action, so it ends the level's cue (spec 15.30): the
	# line that comes back is the board's own.
	board.call("_dismiss_cue")
	var line_before: String = _status_text(board)
	_check(_pips_of(board) == Vector2i.ZERO and not _is_lit(button) and not _voice_is_lit(board), "no hint: the Hint button and the help sentence are plain")
	var said: PackedStringArray = PackedStringArray([line_before])
	for index: int in tiers.size():
		var tier: int = int(board.call("show_hint"))
		await _frames(1)
		_check(tier == tiers[index], "press %d shows tier %d (%d)" % [index + 1, tiers[index], tier])
		_check(_pips_of(board) == Vector2i(tiers.size(), index + 1) and _is_lit(button), "press %d: %d of %d pips lit (%s), and the button" % [index + 1, index + 1, tiers.size(), _pips_of(board)])
		var line: String = _status_text(board)
		_check(_forms_of(board).has(line) and not said.has(line), "the help sentence says it, and it is new ('%s')" % line)
		_check(_voice_is_lit(board), "it is lit like the button and the marks")
		_check(_last_announcement.contains("Hint: "), "it is announced ('%s')" % _last_announcement)
		said.append(line)
		_check((overlay.lit_stream() != null) == (tier == HintPlanner.TIER_BROAD), "the stream is lit on the first press only")
		_check(board.call("follow_frame_cell") == HintPlanner.framed_cell(overlay.plan, tier), "the frame is on the cell the words name (%s)" % str(board.call("follow_frame_cell")))
	_check(overlay.get_child_count() == 0, "nothing of the hint lies on the board but its marks")
	_check(int(board.call("show_hint")) == HintPlanner.TIER_NONE and not bool(board.call("is_hint_visible")), "the press after the last one puts the hint away")
	_check(_status_text(board) == line_before and _last_announcement == "Hint hidden." and not _voice_is_lit(board), "and the board's own line is back ('%s')" % _status_text(board))
	_check(_pips_of(board) == Vector2i.ZERO and not _is_lit(button), "the button is plain again")
	_check(board.call("follow_frame_cell") == Vector2i(-1, -1), "and the frame is gone")
	_check(session.hints_used == tiers.size(), "the press that hides is not counted (%d)" % session.hints_used)
	_check(int(board.call("show_hint")) == tiers[0], "a new hint starts at its first press")
	_check(bool(board.call("handle_back")) and not bool(board.call("is_hint_visible")) and _status_text(board) == line_before, "Escape puts it away too")
	_check_no_errors("press by press")
	await _free_board(board)


## While a hint shows the sentence is the hint's: not the edit's, not the
## plan's; a refusal stands until the next action.
func _hint_owns_the_line(level: LevelData) -> void:
	var board: Control = await _open(level.number)
	var session: GameSession = _session_of(board)
	for press: int in 3:
		board.call("show_hint")
	var before: String = _status_text(board)
	var top: Dictionary = (board.call("get_hint")["plan"] as Dictionary)["top"]
	var wrong: Vector2i = Vector2i(-1, -1)
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if wrong.x < 0 and session.grid.is_free(cell) and cell != top["pos"]:
				wrong = cell
	_check(bool(board.call("place_operator_at", wrong, int(top["type"]))), "a piece goes on another cell (%s)" % str(wrong))
	await _frames(1)
	_check(bool(board.call("is_hint_visible")) and _forms_of(board).has(_status_text(board)), "the sentence stays the hint's, with the new words ('%s')" % _status_text(board))
	_check(_status_text(board) != before, "they are about the board as it is now")
	var blocked: Vector2i = session.grid.sources[0].pos
	board.call("place_operator_at", blocked, int(top["type"]))
	_check(not _forms_of(board).has(_status_text(board)) and not _voice_is_lit(board), "a refusal stands on the line, in its own colour ('%s')" % _status_text(board))
	board.call("arm_operator", int(top["type"]))
	_check(_forms_of(board).has(_status_text(board)) and _voice_is_lit(board), "and the hint's words are back with the next action ('%s')" % _status_text(board))
	_settings.call("set_high_contrast", true)
	await _frames(2)
	_check(_forms_of(board).has(_status_text(board)) and _voice_is_lit(board), "in high contrast it takes that light's colour there")
	_settings.call("set_high_contrast", false)
	await _frames(2)
	_check_no_errors("while the hint owns the sentence")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 2: ready, and the nudge on the next wave
# ----------------------------------------------------------------------------

func _test_ready(levels: Array[LevelData]) -> void:
	print("")
	print("--- ready: how to send it, one pip, and the nudge on the next wave ---")
	# A board with no Pulse button (1-13) and one that has it.
	for pulse: bool in [false, true]:
		var picked: LevelData = null
		for level: LevelData in levels:
			if level.turns >= 2 and level.has_auto_pulse() == pulse and not level.solution_actions(1).is_empty():
				picked = level
				break
		if picked == null:
			print("  skip  no level %s Pulse re-arranges before its second wave" % ("with" if pulse else "without"))
		else:
			await _ready_on(picked)


func _ready_on(picked: LevelData) -> void:
	print("  level %d \"%s\"" % [picked.number, picked.name])
	var board: Control = await _open(picked.number)
	var session: GameSession = _session_of(board)
	var hud: Hud = _hud_of(board)
	_check(bool(board.call("play_solution_step")), "the stored first arrangement is on the board")
	await _frames(1)
	# On a first visit the follow-me demo has lifted the halo already.
	var lifted: bool = hud.pulse_ready()
	var tier: int = int(board.call("show_hint"))
	await _frames(1)
	_check(tier == HintPlanner.TIER_SOLVED, "Hint says that there is nothing to change (tier %d)" % tier)
	var want: String = "Hint: this wave is ready. Press Pulse." if picked.has_auto_pulse() else "Hint: this wave is ready. Tap %s Observer." % ("an" if session.grid.collectors.size() > 1 else "the")
	_check(_status_text(board) == want, "and how to send it ('%s')" % _status_text(board))
	_check(_pips_of(board) == Vector2i(1, 1), "one pip: it has one thing to say (%s)" % _pips_of(board))
	_check(hud.pulse_ready(), "the button to press has its ready halo")
	_check(not _is_lit(hud.restart_button) and not _is_lit(hud.rewind_control.rewind_button), "no way back is lit while the level can be won")
	_check(_last_announcement.begins_with("Hint: nothing to change for this wave. Send the pulse, then ask for the hint again"), "and it is announced ('%s')" % _last_announcement)
	_check(int(board.call("show_hint")) == HintPlanner.TIER_NONE and not bool(board.call("is_hint_visible")) and hud.pulse_ready() == lifted, "a second press puts it away, and the halo is as it was")
	board.call("show_hint")
	await _pulse(board)
	_check(not session.is_finished and session.turn_index == 1, "the second wave is being planned")
	_check(not bool(board.call("is_hint_visible")) and _pips_of(board) == Vector2i.ZERO, "the pulse hid the hint")
	_check(_status_text(board).begins_with("This wave needs a change."), "the status line says that this wave needs a change ('%s')" % _status_text(board))
	tier = int(board.call("show_hint"))
	await _frames(1)
	var plan: Dictionary = board.call("get_hint")["plan"]
	_check((tier == HintPlanner.TIER_BROAD or tier == HintPlanner.TIER_CELL) and not (plan["top"] as Dictionary).is_empty(), "Hint points at the change of the second wave (tier %d)" % tier)
	_check_no_errors("in the ready state")
	await _free_board(board)


## A board that wins as it stands (level 34, wave 3): the first press says so
## and marks nothing, the next ones lead to the better play, and the pulse
## after the first one wins.
func _test_wins_already() -> void:
	print("")
	print("--- a board that wins already ---")
	for go_on: bool in [true, false]:
		var board: Control = await _open(34)
		var session: GameSession = _session_of(board)
		while session.turn_index < 2:
			board.call("play_solution_step")
			await _pulse(board)
		_check(bool(board.call("board_ready")), "level 34, wave 3: the board of wave 2 wins")
		var overlay: HintOverlay = board.call("get_hint_overlay")
		_check(int(board.call("show_hint")) == HintPlanner.TIER_SOLVED, "the first press says that it is ready")
		await _frames(1)
		_check(_status_text(board).begins_with("This board wins already. Press Pulse") and board.call("follow_frame_cell") == Vector2i(-1, -1) and overlay.lit_stream() == null, "in words, with no mark ('%s')" % _status_text(board))
		_check(_pips_of(board) == Vector2i(2, 0) and _last_announcement.contains("this board wins already"), "the pips of the two presses to come, none lit yet (%s), announced ('%s')" % [_pips_of(board), _last_announcement])
		if go_on:
			var tier: int = int(board.call("show_hint"))
			await _frames(1)
			_check(tier == HintPlanner.TIER_CELL and board.call("follow_frame_cell") == Vector2i(2, 3), "the second press names the piece (tier %d)" % tier)
			_check(_pips_of(board) == Vector2i(2, 1), "the first of two pips (%s)" % _pips_of(board))
			_check(int(board.call("show_hint")) == HintPlanner.TIER_EXACT and int(board.call("show_hint")) == HintPlanner.TIER_NONE, "then exactly, then it is put away")
			_check(int(board.call("show_hint")) == HintPlanner.TIER_SOLVED, "a new hint starts with the first press")
		else:
			await _pulse(board)
			_check(session.outcome == GameTypes.OUTCOME_WIN, "the pulse it offers wins")
		_check_no_errors("on a board that wins already")
		await _free_board(board)


# ----------------------------------------------------------------------------
# Part 3: lost, and the way back
# ----------------------------------------------------------------------------

## The dead-end words (spec 15.39) name the way back they are given.
func _test_dead_end_words() -> void:
	_check(GameBoard.dead_end_words(Hud.WAY_RESTART, true) == "This try can't be won any more. Tap Restart.", "a lost try names Restart")
	_check(GameBoard.dead_end_words(Hud.WAY_REWIND, true) == "This try can't be won any more. Rewind a wave.", "or Rewind")
	_check(GameBoard.dead_end_words(Hud.WAY_RESTART, false) == "The hint sees no way to win from here. Tap Restart.", "one that only the hint gives up on says so")
	_check(GameBoard.dead_end_words(Hud.WAY_REWIND, false) == "The hint sees no way to win from here. Rewind a wave.", "with Rewind too")


func _test_lost(levels: Array[LevelData]) -> void:
	print("")
	print("--- lost: the way back, and its button lit ---")
	for rewind: bool in [false, true]:
		var picked: LevelData = null
		var idle: int = 0
		for level: LevelData in levels:
			if HudReveal.shown(&"RewindControl", level, false) != rewind:
				continue
			for late: int in range(1, level.turns):
				var report: Dictionary = HintFollower.play(level, {"late": late})
				if bool(report["told_lost"]) and int(report["hints"]) > 0 and int(report["failed_turn"]) == late:
					picked = level
					idle = late
					break
			if picked != null:
				break
		if picked == null:
			print("  skip  no level %s Rewind is lost after waves with an empty board" % ("with" if rewind else "without"))
		else:
			await _lost_on(picked, idle, rewind)


func _lost_on(picked: LevelData, idle: int, rewind: bool) -> void:
	print("  level %d \"%s\", %d wave(s) with an empty board" % [picked.number, picked.name, idle])
	var board: Control = await _open(picked.number)
	var hud: Hud = _hud_of(board)
	var session: GameSession = _session_of(board)
	for i: int in idle:
		await _pulse(board)
	_check(not session.is_finished and session.turn_index == idle, "wave %d is being planned" % (idle + 1))
	if rewind:
		_check(bool(board.call("can_rewind", false)), "a wave back is possible")
	var way: Button = hud.rewind_control.rewind_button if rewind else hud.restart_button
	var other: Button = hud.restart_button if rewind else hud.rewind_control.rewind_button
	var tier: int = int(board.call("show_hint"))
	await _frames(1)
	_check(tier == HintPlanner.TIER_LOST and bool(board.call("is_hint_visible")), "Hint says that the try is lost (tier %d)" % tier)
	var want: String = "%s %s" % ["This try can't be won any more." if bool(board.call("_try_is_lost")) else "The hint sees no way to win from here.", "Rewind a wave." if rewind else "Tap Restart."]
	_check(_status_text(board) == want, "and the way back ('%s')" % _status_text(board))
	_check(_is_lit(way) and way.is_visible_in_tree() and not _is_lit(other), "%s is lit, and only it" % way.name)
	_check(_pips_of(board) == Vector2i(1, 1), "one pip (%s)" % _pips_of(board))
	_check((board.call("get_hint_overlay") as HintOverlay).hinted_cell() == Vector2i(-1, -1), "it points at no cell")
	_check(_last_announcement.contains("no known way to win") and _last_announcement.contains("Rewind a wave" if rewind else "Restart the level"), "it is announced ('%s')" % _last_announcement)
	# A try that the Emitters can no longer fill keeps its light without the
	# hint (THE OUTLOOK, LOST); one the hint alone calls lost does not.
	var sure: bool = bool(board.call("_try_is_lost"))
	_check(int(board.call("show_hint")) == HintPlanner.TIER_NONE and _is_lit(way) == sure and not _is_lit(other), "a second press puts it away; the light stays only while the board itself says so (%s)" % sure)
	board.call("show_hint")
	_check(session.hints_used == 2, "it costs nothing (hints used %d)" % session.hints_used)
	way.emit_signal("pressed")
	await _frames(3)
	var fresh: GameSession = _session_of(board)
	_check(fresh != null and fresh.turn_index == (idle - 1 if rewind else 0) and not fresh.is_finished, "the lit button leads back (wave %d)" % (fresh.turn_index + 1))
	_check(not bool(board.call("is_hint_visible")) and _is_lit(way) == bool(board.call("_try_is_lost")), "and the hint is gone")
	if not rewind:
		_check(not _is_lit(way), "a fresh try lights nothing")
	if not rewind:
		_check(int(board.call("show_hint")) != HintPlanner.TIER_LOST, "the fresh attempt gets a real hint")
	_check_no_errors("in the lost state")
	await _free_board(board)


# ----------------------------------------------------------------------------
# Part 4: following the board's hints wins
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


## The hint goes on to the next step after an edit, on the line and for a
## screen reader: one announcement, the edit first (the web's live region has
## no queue).
func _test_the_next_step_is_heard() -> void:
	print("")
	print("--- an edit says the hint's next step ---")
	var board: Control = _make_board(14)
	await _frames(2)
	board.call("close_dialog")
	await _frames(1)
	for press: int in 3:
		board.call("show_hint")
	board.call("place_operator_at", Vector2i(2, 0), GameTypes.OpType.ADDER, Vector2i.DOWN)
	_check(_last_announcement.begins_with("Kin placed on row 1, column 3, facing down.") and _last_announcement.contains("Hint: ") and _last_announcement.contains("row 3, column 3"), "the first piece names the second ('%s')" % _last_announcement)
	board.call("place_operator_at", Vector2i(2, 2), GameTypes.OpType.ADDER, Vector2i.RIGHT)
	_check(_last_announcement.begins_with("Kin placed on row 3, column 3") and _last_announcement.ends_with("Now Pulse, or tap the Observer.") and not _last_announcement.contains("nothing to change"), "the second says once that the wave can go ('%s')" % _last_announcement)
	var before: String = _last_announcement
	await _frames(2)
	_check(_last_announcement == before, "and nothing talks over it a frame later ('%s')" % _last_announcement)
	board.queue_free()
	await _frames(1)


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
			# The last press stays (an edit plans it again): one more would
			# put the hint away.
			var tier: int = int(board.call("get_hint")["tier"])
			if tier != HintPlanner.TIER_EXACT and tier != HintPlanner.TIER_SOLVED:
				tier = int(board.call("show_hint"))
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
# Part 5: one mark for one fact, and nothing over a count
# ----------------------------------------------------------------------------

## [frame size, window form]
const PLACES: Array[Array] = [
	[Vector2(402.0, 679.0), UiStyle.FORM_UPRIGHT], [Vector2(360.0, 560.0), UiStyle.FORM_UPRIGHT],
	[Vector2(752.0, 290.0), UiStyle.FORM_SIDEWAYS], [Vector2(960.0, 540.0), UiStyle.FORM_LANDSCAPE],
	[Vector2(1280.0, 720.0), UiStyle.FORM_LANDSCAPE],
]


## The size of PLACES that is checked once more in high contrast, where the
## light is drawn flat.
const FLAT_PLACE: Array = [Vector2(402.0, 679.0), UiStyle.FORM_UPRIGHT]


## A board of `level` in a window of `place`; free its parent with it.
func _open_at(number: int, place: Array) -> Control:
	UiStyle.set_form(place[1] as StringName)
	var frame: Control = Control.new()
	frame.size = place[0] as Vector2
	root.add_child(frame)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": number})
	frame.add_child(board)
	await _frames(2)
	board.call("close_dialog")
	await _frames(2)
	return board


func _close_at(board: Control) -> void:
	board.get_parent().queue_free()
	await _frames(2)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


func _test_marks(levels: Array[LevelData]) -> void:
	print("")
	print("--- marks: one for one fact, over no count ---")
	var runs: Array[Array] = PLACES.duplicate()
	runs.append(FLAT_PLACE)
	for index: int in runs.size():
		var place: Array = runs[index]
		var flat: bool = index >= PLACES.size()
		if flat:
			_settings.call("set_high_contrast", true)
		var touch: bool = place[1] != UiStyle.FORM_LANDSCAPE
		if touch:
			KeyHints.touch_override = 1
			(KeyHints.shared() as KeyHints).reset()
		var problems: PackedStringArray = PackedStringArray()
		var shown: int = 0
		var smallest: float = INF
		_moves = 0
		_bare_moves = 0
		for level: LevelData in levels:
			var board: Control = await _open_at(level.number, place)
			for wave: int in mini(2, level.turns):
				if wave == 1:
					board.call("play_solution_step")
					await _pulse(board)
					if _session_of(board).is_finished:
						break
				for press: int in 3:
					if int(board.call("show_hint")) == HintPlanner.TIER_NONE:
						break
					await _frames(1)
					shown += 1
					smallest = minf(smallest, float(board.get("_cell_size")))
					for problem: String in _mark_problems(board):
						problems.append("L%d wave %d press %d: %s" % [level.number, wave + 1, press + 1, problem])
				board.call("hide_hint")
			await _close_at(board)
		if touch:
			KeyHints.touch_override = -1
			(KeyHints.shared() as KeyHints).reset()
		if flat:
			_settings.call("set_high_contrast", false)
		var at: String = "%dx%d%s" % [roundi((place[0] as Vector2).x), roundi((place[0] as Vector2).y), " in high contrast" if flat else ""]
		_check(shown >= levels.size() * 3, "%s: every press was shown on every level (%d, cells from %.0f px; %d moves, %d without room for an arrow)" % [at, shown, smallest, _moves, _bare_moves])
		_check(problems.is_empty(), "%s: the marks keep off the counts and the words are whole%s" % [at, "" if problems.is_empty() else ": " + "; ".join(problems.slice(0, 12)) + " (%d)" % problems.size()])
		_check_no_errors("at %s" % at)


## Everything wrong with the hint on `board` now.
func _mark_problems(board: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var overlay: HintOverlay = board.call("get_hint_overlay") as HintOverlay
	var session: GameSession = _session_of(board)
	var cell: float = float(board.get("_cell_size"))
	var tier: int = overlay.tier
	var pieces: Array[Vector2i] = []
	var counts: Array[Rect2] = []
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var pos: Vector2i = Vector2i(x, y)
			var kind: int = session.grid.cell_kind(pos)
			if kind != GameTypes.CellKind.SOURCE and kind != GameTypes.CellKind.COLLECTOR:
				continue
			pieces.append(pos)
			var view: GridCell = (board.get("_cells") as Dictionary)[pos]
			for text: Dictionary in view.drawn_labels():
				var rect: Rect2 = text[&"rect"]
				counts.append(Rect2(Vector2(pos) * cell + rect.position, rect.size))
	# The first press: the light on the stream, where one runs there.
	var stream: HintStream = overlay.lit_stream()
	if (stream != null) != (tier == HintPlanner.TIER_BROAD and HintPlanner.has_stream(overlay.plan)):
		out.append("the stream is%s lit at tier %d" % ["" if stream != null else " not", tier])
	if stream != null:
		var mesh: Dictionary = stream.get("_mesh")
		var points: PackedVector2Array = mesh["points"]
		if points.is_empty():
			out.append("the light has no shape")
		for i: int in range(0, points.size(), 3):
			var middle: Vector2 = (points[i] + points[i + 1] + points[i + 2]) / 3.0
			if pieces.has(Vector2i((middle / cell).floor())):
				out.append("the light lies on %s" % str(Vector2i((middle / cell).floor())))
				break
		# Where the words speak of a piece in the stream, the light goes round
		# every piece there, to the corners of its cell, and round no other.
		var top: Dictionary = overlay.plan["top"]
		var there: Array[Vector2i] = []
		if StringName(top["kind"]) != HintPlanner.KIND_PLACE and not bool((overlay.plan["path"] as Dictionary).get("into", false)):
			for at: Vector2i in (overlay.plan["path"] as Dictionary)["cells"]:
				if session.grid.has_operator(at):
					there.append(at)
			if there.is_empty():
				out.append("the words speak of a piece in the stream, and none stands there")
		# A corner of the piece's own whole light: the corner of its cell is
		# also where the light of the pieces above and beside it ends.
		var core: float = HintStream.PIECE_FLAT_SHARE * 0.5 if UiStyle.high_contrast() else HintStream.PIECE_CORE
		for op: OperatorBase in session.grid.operators_row_major():
			var corner: Vector2 = (Vector2(op.pos) + Vector2.ONE * (0.5 - core)) * cell
			var round_it: bool = false
			for point: Vector2 in points:
				round_it = round_it or point.distance_to(corner) < 0.1
			if round_it != there.has(op.pos):
				out.append("the light is%s round the piece on %s" % ["" if round_it else " not", str(op.pos)])
		var cross: Vector2 = stream.get("_cross")
		var radius: float = stream.get("_radius")
		for rect: Rect2 in counts:
			if cross != Vector2.INF and radius > 0.0 and cross.distance_to(cross.clamp(rect.position, rect.end)) < radius - 0.01:
				out.append("the glow covers a count")
				break
		var path: Dictionary = overlay.plan["path"]
		var end: StringName = path["end"]
		var lost: bool = end != &"collect" and end != &""
		if lost and cross == Vector2.INF:
			out.append("a lost stream (%s) without its cross" % end)
		if lost and cross != Vector2.INF:
			# Its own cross, where it leaves its last cell, not a neighbour's.
			# A stream that runs out through an Emitter has it before that
			# Emitter; on the smallest cells it may stand behind it.
			var edge: Vector2 = (Vector2(path["end_from"] as Vector2i) + Vector2(path["end_cell"] as Vector2i) + Vector2.ONE) * 0.5 * cell
			var way: Vector2 = Vector2((path["end_cell"] as Vector2i) - (path["end_from"] as Vector2i)) * cell
			if end == &"exit" and session.grid.cell_kind(path["end_from"]) == GameTypes.CellKind.SOURCE and cross.distance_to(edge - way) < cross.distance_to(edge):
				edge -= way
			for other: Vector2 in _crosses_of(board):
				if other.distance_to(edge) < cross.distance_to(edge) - 0.5:
					out.append("another cross than the stream's own is lit")
			# The light round it is no light on the sentence above the board.
			var sentence: Label = board.find_child("Status", true, false) as Label
			var words: Rect2 = (overlay.get_global_transform().affine_inverse()) * sentence.get_global_rect()
			if radius > 0.0 and cross.distance_to(cross.clamp(words.position, words.end)) < radius - 0.01:
				out.append("the glow lies on the help sentence")
	# The marked cells.
	var marked: Array[Vector2i] = HintPlanner.marked_cells(overlay.plan, tier)
	var framed: Vector2i = HintPlanner.framed_cell(overlay.plan, tier)
	if board.call("follow_frame_cell") != framed:
		out.append("the frame is on %s, not %s" % [str(board.call("follow_frame_cell")), str(framed)])
	if FollowMarks.frame_width(LookLevel.GHOST_GLASS, float(board.call("cursor_ring_width")), cell) < 2.0:
		out.append("the frame is thinner than 2 px at %.0f px cells" % cell)
	for pos: Vector2i in marked:
		if pieces.has(pos):
			out.append("a marked cell holds a piece")
	for badge: Dictionary in board.call("stream_badges_now"):
		var at: Vector2 = badge["at"]
		for pos: Vector2i in marked:
			if Rect2(Vector2(pos), Vector2.ONE).grow(0.01).has_point(at):
				out.append("the plate x%d lies on the marked cell %s" % [badge["count"], str(pos)])
	if framed != HintPlanner.NO_CELL:
		var glass: Rect2 = GridCell.glass_rect(Vector2(cell, cell))
		glass.position += Vector2(framed) * cell
		for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
			if glass.grow(-0.5).intersects(cross):
				out.append("a lost cross lies in the framed cell")
	# THE MOVE ARROW: of a marked move alone, on nothing, and named only where
	# it is drawn (tests/ui/move_arrows.gd).
	var arrow: PackedVector2Array = overlay.move_arrow()
	if marked.size() == 2:
		var mark: Dictionary = HintOverlay.mark_of(overlay.plan, tier)
		_moves += 1
		if arrow.is_empty():
			_bare_moves += 1
		if arrow != board.call("move_arrow_at", mark["from"], mark["pos"]):
			out.append("the hint draws another arrow than the board's")
		out.append_array(MoveArrows.problems(board, mark["from"], mark["pos"], mark["dir"]))
	elif not arrow.is_empty():
		out.append("an arrow for %d marked cell(s)" % marked.size())
	# The words and the button.
	var label: Label = board.find_child("Status", true, false) as Label
	if not _forms_of(board).has(label.text):
		out.append("the sentence is not the hint's: '%s'" % label.text)
	if label.get_line_count() > label.max_lines_visible:
		out.append("the sentence is cut: '%s'" % label.text)
	var button: Button = _hud_of(board).hint_button
	var pips: HintPips = button.get_node("HintPips") as HintPips
	for rect: Rect2 in HintPips.rects(pips.size, pips.pips.x):
		if not Rect2(Vector2.ZERO, button.size).encloses(rect):
			out.append("a pip is outside the button")
	return out


## The centres of the lost crosses on `board` (GameBoard.lost_marks_now()).
func _crosses_of(board: Control) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
		out.append(cross.get_center())
	return out


# ----------------------------------------------------------------------------
# Part 6: every sentence fits, in every language
# ----------------------------------------------------------------------------

func _test_words(levels: Array[LevelData]) -> void:
	print("")
	print("--- words: every sentence is whole in every language ---")
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	var places: Array[Array] = [
		[Vector2(402.0, 679.0), UiStyle.FORM_UPRIGHT], [Vector2(360.0, 560.0), UiStyle.FORM_UPRIGHT],
		[Vector2(320.0, 460.0), UiStyle.FORM_UPRIGHT], [Vector2(752.0, 290.0), UiStyle.FORM_SIDEWAYS],
		[Vector2(568.0, 270.0), UiStyle.FORM_SIDEWAYS],
	]
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for place: Array in places:
			var cut: PackedStringArray = PackedStringArray()
			var said: int = 0
			for level: LevelData in levels:
				if not [1, 14, 35, 45, 62].has(level.number):
					continue
				var board: Control = await _open_at(level.number, place)
				var label: Label = board.find_child("Status", true, false) as Label
				for entry: Array in _all_hints(_session_of(board)):
					board.set("_hint_plan", entry[0])
					board.set("_hint_opened", entry[1])
					board.call("_set_hint_tier", entry[1])
					for language: StringName in I18n.LANGUAGES:
						I18n.apply(language)
						board.call("_set_plan_status")
						said += 1
						if label.get_line_count() > label.max_lines_visible:
							cut.append("L%d %s '%s'" % [level.number, language, label.text])
					I18n.apply(&"en")
				board.call("hide_hint")
				await _close_at(board)
			var at: String = "%dx%d font %.1f" % [roundi((place[0] as Vector2).x), roundi((place[0] as Vector2).y), scale]
			_check(said > 0 and cut.is_empty(), "%s: no sentence of %d is cut%s" % [at, said, "" if cut.is_empty() else ": " + "; ".join(cut.slice(0, 8)) + " (%d)" % cut.size()])
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_check_no_errors("while the sentences were written")


## The last level whose own hint is short enough for a phone held upright; the
## later ones are longer, and there the line keeps to the general words.
const OWN_HINT_LAST: int = 32


func _test_own_hints(levels: Array[LevelData]) -> void:
	print("")
	print("--- own: a level's own hint is whole on a phone ---")
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	# [the window, the text size, every own hint must stand there]. On the
	# smallest phone the header leaves the sentence one line on many levels.
	for entry: Array in [[Vector2(390.0, 664.0), 1.0, true], [Vector2(375.0, 553.0), 1.0, true], [Vector2(360.0, 640.0), 1.0, true], [Vector2(320.0, 460.0), 1.0, false], [Vector2(390.0, 664.0), 1.5, false]]:
		var scale: float = entry[1]
		_settings.call("set_font_scale", scale)
		var wanted: int = UiStyle.theme().get_font_size(&"font_size", UiStyle.LABEL_STATUS)
		var least: int = maxi(UiStyle.MIN_TEXT_PX, ceili(float(wanted) * 0.85))
		var other: PackedStringArray = PackedStringArray()
		var small: PackedStringArray = PackedStringArray()
		var over: PackedStringArray = PackedStringArray()
		var shy: PackedStringArray = PackedStringArray()
		var said: int = 0
		var smaller: int = 0
		var longer: int = 0
		for level: LevelData in levels:
			if level.number > OWN_HINT_LAST:
				continue
			var board: Control = await _open_at(level.number, [entry[0], UiStyle.FORM_UPRIGHT])
			var label: Label = board.find_child("Status", true, false) as Label
			# The first wave that has the text (HintPlanner.TEXT_WAVES).
			var plan: Dictionary = HintPlanner.plan(_session_of(board))
			plan["turn"] = int((HintPlanner.TEXT_WAVES.get(level.number, [1]) as Array)[0]) - 1
			board.set("_hint_plan", plan)
			board.set("_hint_opened", HintPlanner.TIER_BROAD)
			board.call("_set_hint_tier", HintPlanner.TIER_BROAD)
			var hud: Hud = _hud_of(board)
			var others: Array[Control] = [board.get("_grid") as Control]
			for part: Control in [hud.entropy_gauge, hud.wave_indicator, hud.score_display] as Array[Control]:
				if part.is_visible_in_tree():
					others.append(part)
			for language: StringName in I18n.LANGUAGES:
				I18n.apply(language)
				board.call("_set_plan_status")
				said += 1
				for part: Control in others:
					var seen: Rect2 = _seen_rect(part)
					if seen.has_area() and seen.grow(-1.0).intersects(label.get_global_rect()):
						over.append("L%d %s %s" % [level.number, language, part.name])
				if label.max_lines_visible > 2 and label.get_line_count() > 2:
					longer += 1
				var px: int = label.get_theme_font_size(&"font_size")
				if label.text != str(board.call("_level_hint_text")):
					other.append("L%d %s" % [level.number, language])
				elif label.get_line_count() > label.max_lines_visible:
					other.append("L%d %s is cut" % [level.number, language])
				elif px < least:
					small.append("L%d %s %d px" % [level.number, language, px])
				elif px < wanted:
					smaller += 1
					# Smaller only where no further line had room, or one more
					# was not enough.
					var line: float = hud.call("_status_line_height", wanted)
					if float(hud.call("_help_room")) >= line and BalancedText.line_count(label.text, label.get_theme_font(&"font"), wanted, label.size.x) * line <= label.size.y + line + 0.5:
						shy.append("L%d %s %d px" % [level.number, language, px])
			I18n.apply(&"en")
			board.call("hide_hint")
			await _close_at(board)
		var at: String = "%dx%d font %.1f" % [roundi((entry[0] as Vector2).x), roundi((entry[0] as Vector2).y), scale]
		_check(said > 0 and small.is_empty(), "%s: an own hint is written in %d px or more, the line in %d%s" % [at, least, wanted, "" if small.is_empty() else ": " + "; ".join(small.slice(0, 8)) + " (%d)" % small.size()])
		if entry[2]:
			_check(other.is_empty(), "%s: all %d own hints stand whole (%d on a line more, %d a little smaller)%s" % [at, said, longer, smaller, "" if other.is_empty() else ": not " + "; ".join(other.slice(0, 8)) + " (%d)" % other.size()])
		_check(shy.is_empty(), "%s: a line more goes before a smaller type%s" % [at, "" if shy.is_empty() else ": not " + "; ".join(shy.slice(0, 8)) + " (%d)" % shy.size()])
		_check(over.is_empty(), "%s: the line lies on no other part%s" % [at, "" if over.is_empty() else ": " + "; ".join(over.slice(0, 8)) + " (%d)" % over.size()])
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	_check_no_errors("while the own hints were written")


## What is seen of `part`: its box inside every parent that clips (the
## readouts scroll in a pane).
func _seen_rect(part: Control) -> Rect2:
	var out: Rect2 = part.get_global_rect()
	var above: Control = part.get_parent() as Control
	while above != null:
		if above.clip_contents:
			out = out.intersection(above.get_global_rect())
		above = above.get_parent() as Control
	return out


## Every kind of hint, as [plan, tier]: the first press, each change at its
## two presses, ready and lost.
func _all_hints(session: GameSession) -> Array[Array]:
	var out: Array[Array] = []
	var real: Dictionary = HintPlanner.plan(session)
	out.append([real, HintPlanner.TIER_BROAD])
	for kind: StringName in HintPlanner.KIND_ORDER:
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			var plan: Dictionary = real.duplicate(true)
			plan["top"] = {"kind": kind, "type": op_type, "pos": Vector2i(0, 1), "dir": GameTypes.DIR_LEFT, "from": Vector2i(0, 0) if kind == HintPlanner.KIND_MOVE else Vector2i(0, 1),
				"current_type": GameTypes.OpType.MULTIPLIER, "have_dir": GameTypes.DIR_UP, "gain": 0, "measured": false, "order": 0}
			out.append([plan, HintPlanner.TIER_CELL])
			out.append([plan, HintPlanner.TIER_EXACT])
	var ready: Dictionary = HintPlanner.empty_plan()
	ready["ok"] = true
	ready["solved"] = true
	out.append([ready, HintPlanner.TIER_SOLVED])
	var lost: Dictionary = HintPlanner.empty_plan()
	lost["ok"] = true
	lost["lost"] = true
	out.append([lost, HintPlanner.TIER_LOST])
	return out
