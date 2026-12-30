extends SceneTree
## Headless smoke test of the last try's notes on the board ("Retry with
## notes on the board", spec 15.11; phone audit 2026-12-22, G7 with faults
## #198 and #199), on the real game board:
##
##   godot --headless --path . --script res://tests/ui/test_notes_smoke.gd
##
## "line": the board that opens with notes says once what the frames are,
## in place of the level's cue, until the first action; not again after a
## restart; again when the Notes button brings them back; and on a board whose
## first wave has no frame, on which wave they start. A try that is lost says
## that first, on a phone held sideways too.
## "demo": while the frames show, the follow-me demo waits (its "framed cell"
## would be one of several frames); the Notes button lets it start.
## "tap": a tap on a framed cell writes its note. It still places or turns a
## piece there; where it would fire a wave that does not win yet, or be
## refused, the first tap only reads, and on an Observer every tap does but
## the one right after its note. With several Observers the line says
## "This Observer", and what is said has its tag.
## "keyboard": the cursor on a framed cell writes the note, and the plan comes
## back when it goes on.
## "resume": a trip to Settings, a flip or another language keeps all of it,
## also behind an open lesson.
## "marks": on every level from 11 up, at four phone sizes, after three ways
## to miss: the frame alone under 34 px; no picture on an Observer's ring, on
## a text of any cell, outside the board's room or on another picture; no
## count plate of a stream on a frame.
## "fits": the lines are never cut, on small phones, at font scales 1.0, 1.5
## and 2.0, in every language, and an Observer's note says at each of them
## that one more tap sends the wave. (`-- --fits en,ru` takes only those
## languages; `-- --line --tap` runs only the named parts.)
##
## A check also fails when the engine logs an error. Exit code = number of
## failed checks. Progress and settings go to scratch files.

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const NoteMarks := preload("res://src/ui/note_marks.gd")
const PlanLines := preload("res://src/systems/plan_lines.gd")
const LevelArgs := preload("res://tests/level_args.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_notes_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_notes_smoke_settings.cfg"
const NO_CELL: Vector2i = Vector2i(-1, -1)

## A level with a cue and, after a lost try, the follow-me demo.
const DEMO_LEVEL: int = 14
## A level with a cue and no demo after a lost try, with several waves.
const LATER_LEVEL: int = 35
## A level that an empty first wave loses, with Rewind on the board.
const LOST_LEVEL: int = 30
## One that it loses too, and that asks a phone held sideways to turn.
const LOST_SIDEWAYS: int = 52
## A level whose last wave would be won with the board of the wave before.
const KEPT_LEVEL: int = 34
const PHONES: Array[Vector2] = [Vector2(402, 679), Vector2(360, 640), Vector2(376, 540), Vector2(752, 290)]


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
var _said: PackedStringArray = PackedStringArray()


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
	print("=== notes on the board smoke test ===")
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
	_reset_saves()
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	events.connect("announce", func(text: String) -> void: _said.append(text))
	KeyHints.touch_override = 1
	KeyHints.shared().reset()

	var only: PackedStringArray = OS.get_cmdline_user_args()
	for part: Array in [["--line", _test_line], ["--demo", _test_demo], ["--tap", _test_tap], ["--keyboard", _test_keyboard],
			["--resume", _test_resume], ["--marks", _test_marks], ["--fits", _test_fits]]:
		if only.is_empty() or only.has(part[0]):
			await (part[1] as Callable).call()
	_finish()


func _finish() -> void:
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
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


# ----------------------------------------------------------------------------
# Tries that miss, and boards with their notes
# ----------------------------------------------------------------------------

## One try of level `n` that misses, as {"mistakes", "mistakes_record",
## "mistakes_language"}. `how`: "empty" (nothing placed), "first" (only wave
## 1 played as stored), "less" (the last action of each wave left out).
func _missed(n: int, how: String = "empty") -> Dictionary:
	var level: LevelData = LevelData.load_from_file(LevelArgs.level_path(n))
	var session: GameSession = GameSession.create(level)
	while not session.is_finished:
		var actions: Array = level.solution_actions(session.turn_index)
		if how == "first" and session.turn_index == 0:
			session.apply_actions(actions)
		elif how == "less" and actions.size() > 1:
			session.apply_actions(actions.slice(0, actions.size() - 1))
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	var record: Dictionary = session.get_attempt_record()
	return {"mistakes": AttemptAnalysis.analyse(level, record)["markers"], "mistakes_record": record, "mistakes_language": String(I18n.language())}


## A board of level `n` in a holder of `view` px, as Main opens it on such a
## phone; its clock stands still. `extra` are more setup params.
func _open(n: int, view: Vector2, extra: Dictionary = {}) -> Control:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT if view.y > view.x else UiStyle.FORM_SIDEWAYS)
	var holder: Control = Control.new()
	holder.size = view
	root.add_child(holder)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	var params: Dictionary = {"level_number": n}
	params.merge(extra)
	board.call("setup", params)
	_said.clear()
	holder.add_child(board)
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	board.set_process(false)
	await _frames(3)
	return board


func _close(board: Control) -> void:
	board.get_parent().queue_free()
	await _frames(2)


func _session_of(board: Control) -> GameSession:
	return board.get("session") as GameSession


func _line(board: Control) -> String:
	return str((board.get("_hud") as Node).call("status_text"))


func _label(board: Control) -> Label:
	return board.find_child("Status", true, false) as Label


func _shown_kind(board: Control) -> StringName:
	return board.call("notes_line_shown") as StringName


## A finger's tap on the cell `pos`.
func _tap(board: Control, pos: Vector2i) -> void:
	var at: Vector2 = (board.call("get_cell_rect", pos) as Rect2).get_center()
	for down: bool in [true, false]:
		var event: InputEventScreenTouch = InputEventScreenTouch.new()
		event.index = 0
		event.pressed = down
		event.position = at
		root.push_input(event, true)
	await _frames(1)


## The board's own frame loop for `seconds`, in small frames.
func _step(board: Control, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		board.call("_process", 0.05)
		left -= 0.05
	await _frames(1)


## The framed cells of the wave being planned, by cell kind.
func _framed(board: Control, kind: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for marker: Dictionary in board.call("get_mistake_markers"):
		for pos: Vector2i in marker["cells"]:
			if _session_of(board).grid.cell_kind(pos) == kind and not found.has(pos):
				found.append(pos)
	return found


func _title_at(board: Control, pos: Vector2i) -> String:
	for marker: Dictionary in board.call("get_mistake_markers"):
		if (marker["cells"] as Array).has(pos):
			return str(marker["title"])
	return ""


func _begin(what: String) -> void:
	print("")
	print("--- %s ---" % what)


## The last thing said before the countdown and the level's goal, which a level
## that opens says after everything else.
func _heard() -> String:
	for i: int in range(_said.size() - 1, -1, -1):
		if not _said[i].begins_with("Goal") and not _said[i].begins_with("This wave's countdown is "):
			return _said[i]
	return ""


# ----------------------------------------------------------------------------
# line: what the frames are
# ----------------------------------------------------------------------------

func _test_line() -> void:
	_begin("the line says what the frames are")
	for n: int in [DEMO_LEVEL, 15, LATER_LEVEL, 57]:
		var board: Control = await _open(n, PHONES[0], _missed(n))
		var line: String = _line(board)
		_check(_shown_kind(board) == &"frames" and line.begins_with("The frame") and line.contains("last try"),
			"level %d: the board opens with it (%s)" % [n, line])
		_check(not bool(board.call("is_cue_shown")), "level %d: in place of the cue" % n)
		_check(_heard().contains("last try") and not _heard().contains("frame"), "level %d: heard in words that need no colour (%s)" % [n, _heard()])
		await _close(board)

	# The page of a very small phone scrolls: the board moves into it and takes
	# its focus back by itself, on a cell that may be framed (level 57).
	for view: Vector2 in [Vector2(376, 540), Vector2(360, 640)]:
		var small: Control = await _open(57, view, _missed(57))
		await _frames(6)
		_check(_shown_kind(small) == &"frames" and _line(small).contains("frame"), "%dx%d level 57: the board's own focus writes no note (%s)" % [int(view.x), int(view.y), _line(small)])
		_check(_heard().begins_with("Notes from your last try"), "%dx%d level 57: nor says one (%s)" % [int(view.x), int(view.y), _heard()])
		await _close(small)

	var board: Control = await _open(15, PHONES[0], _missed(15))
	var free: Vector2i = _free_cell(board)
	await _tap(board, free)
	_check(_shown_kind(board).is_empty(), "the first action ends it (%s)" % _line(board))
	board.call("restart_level")
	await _frames(1)
	_check(_shown_kind(board).is_empty() and bool(board.call("mistakes_shown")), "a restart keeps the notes and does not say it again (%s)" % _line(board))
	var toggle: Button = (board.get("_hud") as Node).get("mistakes_button")
	toggle.button_pressed = false
	await _frames(1)
	_check(not _line(board).contains("last try") and (board.call("get_mistake_markers") as Array).is_empty(), "the Notes button takes the frames away (%s)" % _line(board))
	toggle.button_pressed = true
	await _frames(1)
	_check(_shown_kind(board) == &"frames", "and says what they are when it brings them back (%s)" % _line(board))
	await _close(board)

	# Frames that start on a later wave.
	board = await _open(LATER_LEVEL, PHONES[0], _on_wave(2, _missed(LATER_LEVEL)))
	_check(_line(board) == "Your notes start at wave 2.", "with none on wave 1 it says when they start (%s)" % _line(board))
	board.call("open_tutorial")
	_said.clear()
	(board.get("_tutorial") as Node).call("skip")
	await _frames(2)
	_check(_line(board) == "Your notes start at wave 2." and _said[0] == "Tutorial closed. Your notes start at wave 2.", "and again when a lesson over it closes (%s | %s)" % [_line(board), _said[0]])
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(3)
	_check(_session_of(board).turn_index == 1 and _shown_kind(board) == &"frames" and _line(board).begins_with("The frame"),
		"and on wave 2 what they are (%s)" % _line(board))
	await _close(board)

	# A try that can't be won any more says that first, and how to go back; what
	# the frames are comes with the next wave that can be won.
	board = await _open(LOST_LEVEL, PHONES[0], _on_wave(2, _missed(LOST_LEVEL)))
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(3)
	_check(_shown_kind(board).is_empty() and _line(board).begins_with("This try can't be won any more."), "level %d: a lost wave with frames says that it is lost (%s)" % [LOST_LEVEL, _line(board)])
	_check(_said[-1].contains("This try can't be won any more.") and not _said[-1].contains("last try"), "in the words that are heard too (%s)" % _said[-1])
	board.call("open_tutorial")
	(board.get("_tutorial") as Node).call("skip")
	await _frames(2)
	_check(_shown_kind(board).is_empty() and _line(board).begins_with("This try can't be won any more."), "also when the lesson closes over it (%s)" % _line(board))
	toggle = (board.get("_hud") as Node).get("mistakes_button")
	for on: bool in [false, true]:
		toggle.button_pressed = on
		await _frames(1)
	_check(_shown_kind(board).is_empty() and _line(board).begins_with("This try can't be won any more."), "and when the Notes button brings the frames back (%s)" % _line(board))
	board.call("rewind", false)
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(3)
	_check(_session_of(board).turn_index == 1 and _shown_kind(board) == &"frames" and _said[-1].contains("last try"), "after a rewind and a better wave it says what the frames are (%s | %s)" % [_line(board), _said[-1]])
	await _close(board)

	# On a ready board no frame shows, and the line says so.
	board = await _open(KEPT_LEVEL, PHONES[0], _on_wave(3, _missed(KEPT_LEVEL)))
	for wave: int in 2:
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(3)
	_check(_session_of(board).turn_index == 2 and bool(board.call("board_ready")) and _line(board).begins_with("Now") and not _said[-1].contains("last try"),
		"level %d: a wave that starts ready says that, and nothing of notes (%s | %s)" % [KEPT_LEVEL, _line(board), _said[-1]])
	await _close(board)

	board = await _open(LOST_SIDEWAYS, PHONES[3], _missed(LOST_SIDEWAYS))
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(4)
	_check(_line(board).begins_with("This try can't be won any more.") and not bool(board.call("is_upright_line_shown")), "level %d held sideways: that it is lost comes before the advice to turn the phone (%s)" % [LOST_SIDEWAYS, _line(board)])
	await _close(board)

	# The tutorial that opens after two lost tries comes first.
	_saves.call("note_attempt", 15)
	_saves.call("note_fail", 15)
	board = await _open(15, PHONES[0], _missed(15))
	_check(bool(board.call("is_tutorial_open")), "after two lost tries the tutorial opens first")
	_said.clear()
	(board.get("_tutorial") as Node).call("skip")
	await _frames(2)
	_check(_shown_kind(board) == &"frames", "the line comes when it closes (%s)" % _line(board))
	_check(_said.size() == 3 and _said[0].contains("last try") and _said[1].begins_with("This wave's countdown is ") and _said[2].begins_with("Goal: "),
		"heard in one announcement with the closing, then the countdown and the goal (%s)" % [_said])
	await _close(board)
	# A restart out of that lesson: the line is still due.
	_reset_saves()
	_saves.call("note_attempt", 15)
	_saves.call("note_fail", 15)
	board = await _open(15, PHONES[0], _missed(15))
	var open: bool = bool(board.call("is_tutorial_open"))
	_said.clear()
	((board.get("_hud") as Node).get("restart_button") as Button).pressed.emit()
	await _frames(2)
	_check(open and not bool(board.call("is_tutorial_open")) and _shown_kind(board) == &"frames" and " ".join(_said).count("last try") == 1,
		"a restart out of that lesson says it too, once (%s | %s)" % [_line(board), _said])
	await _close(board)
	_reset_saves()
	_check_no_errors("in the notes line")


## `board` with its lesson open, opened again as after a flip, its lesson closed.
func _again_behind_a_lesson(board: Control) -> Control:
	board.call("open_tutorial")
	var state: Dictionary = board.call("get_resume_state")
	var number: int = board.get("level_number")
	await _close(board)
	var again: Control = await _open(number, PHONES[3], {"resume": state})
	_check(bool(again.call("is_tutorial_open")), "level %d opens again with its lesson" % number)
	(again.get("_tutorial") as Node).call("skip")
	await _frames(2)
	return again


## The board's params `missed` with every note of one wave on `wave`.
func _on_wave(wave: int, missed: Dictionary) -> Dictionary:
	var marks: Array = missed["mistakes"]
	missed["mistakes"] = marks.filter(func(marker: Dictionary) -> bool: return int(marker["turn"]) > 0).map(func(marker: Dictionary) -> Dictionary:
		marker["turn"] = wave
		return marker)
	return missed


## An empty cell with no note that a piece can stand on.
func _free_cell(board: Control) -> Vector2i:
	var session: GameSession = _session_of(board)
	var framed: Array[Vector2i] = _framed(board, GameTypes.CellKind.EMPTY)
	for y: int in session.level.grid_size.y:
		for x: int in session.level.grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			if session.grid.is_free(pos) and not framed.has(pos):
				return pos
	return NO_CELL


## A player who has finished one try of every level and won none, which is
## when notes exist: levels 14 to 28 have the follow-me demo then.
func _reset_saves() -> void:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	for n: int in range(11, GameTypes.LEVEL_COUNT + 1):
		_saves.call("note_attempt", n)
		_saves.call("note_fail", n)


# ----------------------------------------------------------------------------
# demo: one set of frames at a time
# ----------------------------------------------------------------------------

func _test_demo() -> void:
	_begin("the follow-me demo waits while the frames show")
	var plain: Control = await _open(DEMO_LEVEL, PHONES[0])
	await _step(plain, 1.0)
	_check(bool(plain.call("follow_active")), "a plain retry of level %d has the demo" % DEMO_LEVEL)
	await _close(plain)

	var board: Control = await _open(DEMO_LEVEL, PHONES[0], _missed(DEMO_LEVEL))
	await _step(board, 1.5)
	_check(not bool(board.call("follow_active")) and board.call("follow_frame_cell") == NO_CELL and _shown_kind(board) == &"frames",
		"with the notes it does not start (%s)" % _line(board))
	var toggle: Button = (board.get("_hud") as Node).get("mistakes_button")
	toggle.button_pressed = false
	await _step(board, 1.0)
	_check(bool(board.call("follow_active")) and board.call("follow_frame_cell") != NO_CELL or float(board.get("_follow_time")) >= 0.0,
		"the Notes button lets it start (%s)" % _line(board))
	toggle.button_pressed = true
	await _step(board, 0.2)
	_check(not bool(board.call("follow_active")) and board.call("follow_frame_cell") == NO_CELL and (board.call("follow_marks_now") as Array).is_empty(),
		"and it leaves when they come back (%s)" % _line(board))
	await _close(board)

	# A wave with no frame keeps its demo.
	var later: Dictionary = _missed(DEMO_LEVEL)
	later["mistakes"] = (later["mistakes"] as Array).filter(func(marker: Dictionary) -> bool: return int(marker["turn"]) == 2)
	if not (later["mistakes"] as Array).is_empty():
		board = await _open(DEMO_LEVEL, PHONES[0], later)
		await _step(board, 1.0)
		_check(bool(board.call("follow_active")) and not _line(board).contains("start at"), "a wave with no note keeps its demo (%s)" % _line(board))
		await _close(board)
	_reset_saves()
	_check_no_errors("with the demo")


# ----------------------------------------------------------------------------
# tap: a framed cell says its note
# ----------------------------------------------------------------------------

func _test_tap() -> void:
	_begin("a tap on a framed cell writes its note")
	var n: int = 15
	var board: Control = await _open(n, PHONES[0], _missed(n))
	var session: GameSession = _session_of(board)
	var empty: Array[Vector2i] = _framed(board, GameTypes.CellKind.EMPTY)
	var observers: Array[Vector2i] = _framed(board, GameTypes.CellKind.COLLECTOR)
	_check(not empty.is_empty() and not observers.is_empty(), "level %d: a framed empty cell and a framed Observer" % n)
	if not empty.is_empty():
		var title: String = _title_at(board, empty[0])
		_said.clear()
		await _tap(board, empty[0])
		_check(session.get_operator(empty[0]) == null, "\"Tap one to read it\": the first tap places nothing")
		_check(_line(board).contains(title) and _line(board).begins_with("Last try.") and _line(board).ends_with("Tap again to place \u2066Kin\u00a0[+]\u2069."),
			"it writes the note and what the next tap does (%s)" % _line(board))
		_check(not _said.is_empty() and _said[-1].contains(title), "and it is heard (%s)" % (_said[-1] if not _said.is_empty() else ""))
		await _tap(board, empty[0])
		_check(session.get_operator(empty[0]) != null and not _line(board).contains(title), "the next tap places the piece and says so (%s)" % _line(board))
		await _tap(board, empty[0])
		_check(session.get_operator(empty[0]).dir == GameTypes.DIR_DOWN, "and the one after it turns it")
	if not observers.is_empty():
		var title: String = _title_at(board, observers[0])
		_check(not bool(board.call("board_ready")), "the board is not ready")
		_said.clear()
		await _tap(board, observers[0])
		_check(session.phase == GameSession.PHASE_PLAN and not bool(board.call("is_replaying")), "the first tap on the framed Observer sends nothing")
		_check(_line(board).contains(title) and _line(board).ends_with("One more tap sends the wave."), "it writes the note and what the next tap does (%s)" % _line(board))
		_check(not _said.is_empty() and _said[-1].contains(title), "and it is heard (%s)" % (_said[-1] if not _said.is_empty() else ""))
		# THE OBSERVER'S FRAME: only a tap right after its note sends. Another
		# note, an edit or the next wave between them, and it is read again.
		if not empty.is_empty():
			board.call("_long_press", empty[0])
			await _tap(board, observers[0])
			_check(not bool(board.call("is_replaying")) and _line(board).contains(title), "after another note the tap reads this one again (%s)" % _line(board))
			board.call("rotate_operator_at", empty[0])
			await _tap(board, observers[0])
			_check(not bool(board.call("is_replaying")) and _line(board).contains(title), "and so it does after a turn of a piece (%s)" % _line(board))
		await _tap(board, observers[0])
		_check(bool(board.call("is_replaying")), "the next tap sends the wave")
	await _close(board)

	# The next wave (level 14, fourth phone round, R3-02: the note was read in
	# wave 1, and one tap on its frame in wave 2 sent that wave and lost the try).
	board = await _open(14, PHONES[0], _missed(14))
	session = _session_of(board)
	observers = _framed(board, GameTypes.CellKind.COLLECTOR)
	_check(observers.size() == 1, "level 14: the Observer has a frame")
	if not observers.is_empty():
		await _tap(board, observers[0])
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(2)
		_check(session.turn_index == 1 and _framed(board, GameTypes.CellKind.COLLECTOR) == observers, "wave 2: its frame shows again")
		await _tap(board, observers[0])
		_check(session.phase == GameSession.PHASE_PLAN and not bool(board.call("is_replaying")) and _line(board).ends_with("One more tap sends the wave."), "one tap on it reads (%s)" % _line(board))
	await _close(board)

	# Hidden and shown again: the line asks to tap a frame and read it, so a
	# tap does that, read before or not (the last sceptic of the fourth phone
	# round: "Tap one to read it.", and one tap sent an empty board).
	for kind: int in [GameTypes.CellKind.COLLECTOR, GameTypes.CellKind.EMPTY]:
		board = await _open(14, PHONES[0], _missed(14))
		session = _session_of(board)
		var frames: Array[Vector2i] = _framed(board, kind)
		_check(not frames.is_empty(), "level 14: a framed cell of kind %d" % kind)
		if not frames.is_empty():
			var title: String = _title_at(board, frames[0])
			await _tap(board, frames[0])
			board.call("_on_mistakes_toggled", false)
			board.call("_on_mistakes_toggled", true)
			_check(_line(board).ends_with("to read it."), "shown again, the line asks for a tap (%s)" % _line(board))
			await _tap(board, frames[0])
			_check(not bool(board.call("is_replaying")) and session.operators_placed().is_empty() and _line(board).contains(title), "and the tap reads the note (%s)" % _line(board))
		await _close(board)

	# Hidden and shown again over a ready board: it has no frames and a tap
	# acts at once, so its own line stays (fourth review, 2026-12-24).
	board = await _open(14, PHONES[0], _missed(14, "less"))
	for wave: int in 2:
		board.call("play_solution_step")
		if wave == 0:
			board.call("start_pulse")
			board.call("skip_replay")
			await _frames(2)
	var ready: String = _line(board)
	_check(bool(board.call("board_ready")) and bool(board.call("_notes_on_wave")), "level 14, wave 2: a ready board with notes on it")
	board.call("_on_mistakes_toggled", false)
	board.call("_on_mistakes_toggled", true)
	_check(_line(board) == ready and ready.begins_with("Now "), "shown again, the line still sends the wave (%s)" % _line(board))
	await _close(board)

	# The Observer of a board whose pulse is sure to lose the try: the line
	# says what the next tap does here too, and only the one after it does it.
	board = await _open(11, PHONES[0], _missed(11))
	observers = _framed(board, GameTypes.CellKind.COLLECTOR)
	_check(not observers.is_empty() and (board.call("_plan_facts") as RefCounted).get("outlook") != PlanLines.SEND, "level 11, empty: a framed Observer and a pulse that would lose the try")
	if not observers.is_empty():
		await _tap(board, observers[0])
		_check(_line(board).contains(_title_at(board, observers[0])) and _line(board).ends_with("One more tap sends the wave."), "the note is read, and the line warns (%s)" % _line(board))
	await _close(board)

	# A piece put on a framed cell before its note was read (a drag from the
	# tray, a key): the first tap reads here too.
	board = await _open(n, PHONES[0], _missed(n))
	session = _session_of(board)
	empty = _framed(board, GameTypes.CellKind.EMPTY)
	if not empty.is_empty():
		var title: String = _title_at(board, empty[0])
		board.call("place_operator_at", empty[0], GameTypes.OpType.ADDER)
		await _tap(board, empty[0])
		_check(session.get_operator(empty[0]).dir == GameTypes.DIR_RIGHT and _line(board).contains(title) and _line(board).ends_with("Tap again to turn it."),
			"a framed piece: the first tap reads (%s)" % _line(board))
		await _tap(board, empty[0])
		_check(session.get_operator(empty[0]).dir == GameTypes.DIR_DOWN, "the next one turns it")
	await _close(board)

	# A finger that rests on a framed cell only asks: nothing is placed, and it
	# may ask again.
	board = await _open(n, PHONES[0], _missed(n))
	session = _session_of(board)
	empty = _framed(board, GameTypes.CellKind.EMPTY)
	if not empty.is_empty():
		var title: String = _title_at(board, empty[0])
		for time: int in 2:
			board.call("_set_plan_status")
			_said.clear()
			board.call("_long_press", empty[0])
			_check(session.get_operator(empty[0]) == null and _line(board).contains(title), "a hold reads the note and places nothing, time %d (%s)" % [time + 1, _line(board)])
			_check(not _said.is_empty() and _said[-1].contains(title), "and it is heard (%s)" % (_said[-1] if not _said.is_empty() else ""))
	await _close(board)

	# WHICH OBSERVER: on a board with several the line speaks of the one that
	# was tapped; what is said has its tag, and ends as the line does.
	for several: int in [24, 45]:
		board = await _open(several, PHONES[0], _missed(several))
		observers = _framed(board, GameTypes.CellKind.COLLECTOR)
		_check(observers.size() == 2, "level %d: two framed Observers" % several)
		for index: int in observers.size():
			_said.clear()
			await _tap(board, observers[index])
			_check(_line(board).begins_with("Last try. This Observer got 0 of "), "level %d, Observer %d: '%s'" % [several, index + 1, _line(board)])
			var again: String = " One more tap sends the wave."
			_check(_line(board).ends_with(again), "and what the next tap does")
			_check(not _said.is_empty() and _said[-1].begins_with("Last try. Observer O%d got 0 of " % (index + 1)) and _said[-1].ends_with(again),
				"said with its tag: '%s'" % (_said[-1] if not _said.is_empty() else ""))
		await _close(board)

	# A ready board: the Observer is the button, note or not.
	var picked: int = _one_that("ready", n)
	if picked > 0:
		board = await _open(picked, PHONES[0], _missed(picked))
		session = _session_of(board)
		while session.turn_index < session.turns_total - 1 and not session.is_finished:
			board.call("play_solution_step")
			board.call("start_pulse")
			board.call("skip_replay")
			await _frames(2)
		board.call("play_solution_step")
		await _frames(1)
		observers = _framed(board, GameTypes.CellKind.COLLECTOR)
		_check(bool(board.call("board_ready")) and not observers.is_empty(), "level %d: a ready board with a framed Observer" % picked)
		if not observers.is_empty():
			await _tap(board, observers[0])
			_check(bool(board.call("is_replaying")), "a tap on it sends the wave at once")
		await _close(board)

	# Under a hint no frame shows and the line is the hint's: the Observer it
	# says to tap sends at once (review 2026-12-22; level 11 has no Pulse).
	board = await _open(11, PHONES[0], _missed(11))
	board.call("play_solution_step")
	await _frames(1)
	board.call("show_hint")
	observers = []
	for zone: Variant in _session_of(board).grid.collectors:
		observers.append(zone.pos)
	_check(_line(board).contains("Tap the Observer.") and not (board.call("get_mistake_markers") as Array).is_empty(), "level 11: the hint says to tap the Observer (%s)" % _line(board))
	await _tap(board, observers[0])
	_check(bool(board.call("is_replaying")), "and the first tap sends the wave")
	await _close(board)

	# An Emitter that particles passed over on their way out, and a cell with
	# no piece left to place: read, not refused.
	picked = _one_that("emitter", 11)
	if picked > 0:
		board = await _open(picked, PHONES[0], _missed(picked))
		var emitters: Array[Vector2i] = _framed(board, GameTypes.CellKind.SOURCE)
		var title: String = _title_at(board, emitters[0])
		await _tap(board, emitters[0])
		_check(_line(board).contains(title) and not bool((board.get("_hud") as Node).get("_status_is_error")), "level %d: a framed Emitter is read, not refused (%s)" % [picked, _line(board)])
		await _close(board)
	board = await _open(n, PHONES[0], _missed(n))
	session = _session_of(board)
	empty = _framed(board, GameTypes.CellKind.EMPTY)
	for y: int in session.level.grid_size.y:
		for x: int in session.level.grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			if session.grid.is_free(pos) and not empty.has(pos) and int(board.call("get_armed_operator")) >= 0:
				session.place_operator(int(board.call("get_armed_operator")), pos, Vector2i.RIGHT)
	if not empty.is_empty() and session.stock_remaining(int(board.call("get_armed_operator"))) <= 0:
		await _tap(board, empty[0])
		_check(_line(board).contains(_title_at(board, empty[0])) and not bool((board.get("_hud") as Node).get("_status_is_error")), "with no piece left the tap reads the note (%s)" % _line(board))
		_check(not _line(board).contains("Tap again"), "and promises no placement (%s)" % _line(board))
		await _tap(board, empty[0])
		_check(bool((board.get("_hud") as Node).get("_status_is_error")), "and the next one says that none is left (%s)" % _line(board))
	await _close(board)
	_check_no_errors("with taps on framed cells")


## The first level from `from` on whose empty try frames an Observer
## ("ready") or an Emitter on wave 1 ("emitter"); 0 when none does.
func _one_that(what: String, from: int) -> int:
	for n: int in range(from, GameTypes.LEVEL_COUNT + 1):
		var level: LevelData = LevelData.load_from_file(LevelArgs.level_path(n))
		var wanted: int = GameTypes.CellKind.COLLECTOR if what == "ready" else GameTypes.CellKind.SOURCE
		var session: GameSession = GameSession.create(level)
		for marker: Dictionary in _missed(n)["mistakes"]:
			if int(marker["turn"]) > (0 if what == "ready" else 1):
				continue
			for cell: Array in marker["cells"]:
				if session.grid.cell_kind(Vector2i(int(cell[0]), int(cell[1]))) == wanted:
					return n
	return 0


# ----------------------------------------------------------------------------
# keyboard: the cursor on a framed cell
# ----------------------------------------------------------------------------

func _test_keyboard() -> void:
	_begin("the keyboard cursor on a framed cell")
	KeyHints.touch_override = 0
	KeyHints.shared().reset()
	var board: Control = await _open(15, PHONES[0], _missed(15))
	var empty: Array[Vector2i] = _framed(board, GameTypes.CellKind.EMPTY)
	var free: Vector2i = _free_cell(board)
	(_cell(board, free) as Control).grab_focus()
	await _frames(1)
	_check(_shown_kind(board) == &"frames", "a cell with no note leaves the line alone (%s)" % _line(board))
	(_cell(board, empty[0]) as Control).grab_focus()
	await _frames(1)
	_check(_shown_kind(board) == &"cell" and _line(board).contains(_title_at(board, empty[0])), "the line has its note (%s)" % _line(board))
	_check(not _said.is_empty() and _said[-1].begins_with("row ") and _said[-1].contains(_title_at(board, empty[0])), "heard with its place (%s)" % _said[-1])
	(_cell(board, free) as Control).grab_focus()
	await _frames(1)
	_check(_shown_kind(board).is_empty() and not _line(board).contains("Last try"), "the plan is back when it goes on (%s)" % _line(board))
	# Enter on a framed Observer is Pulse, as on every Observer: the cursor
	# has already said the note.
	var observers: Array[Vector2i] = _framed(board, GameTypes.CellKind.COLLECTOR)
	if not observers.is_empty():
		(_cell(board, observers[0]) as Control).grab_focus()
		await _frames(1)
		_cell(board, observers[0]).emit_signal("activated", observers[0])
		await _frames(1)
		_check(bool(board.call("is_replaying")), "Enter on a framed Observer sends the wave")
	await _close(board)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	_check_no_errors("with the keyboard")


func _cell(board: Control, pos: Vector2i) -> Control:
	return (board.get("_cells") as Dictionary).get(pos) as Control


# ----------------------------------------------------------------------------
# resume: Settings, a flip, another language
# ----------------------------------------------------------------------------

func _test_resume() -> void:
	_begin("a board that is opened again")
	var board: Control = await _open(15, PHONES[0], _missed(15))
	var state: Dictionary = board.call("get_resume_state")
	var titles: Array = (state["mistakes"] as Array).map(func(marker: Dictionary) -> String: return str(marker.get("title", "")))
	_check(not titles.is_empty() and not titles.has(""), "the state carries the titles (%s)" % [titles])
	var again: Control = await _open(15, PHONES[3], {"resume": state})
	_check(_shown_kind(again) == &"frames", "the line that showed is there again (%s)" % _line(again))
	_check(not " ".join(_said).contains("last try"), "with no second announcement (%s)" % [_said])
	await _close(again)

	var observers: Array[Vector2i] = _framed(board, GameTypes.CellKind.COLLECTOR)
	var empty: Array[Vector2i] = _framed(board, GameTypes.CellKind.EMPTY)
	await _tap(board, empty[0])
	await _tap(board, observers[0])
	state = board.call("get_resume_state")
	await _close(board)
	again = await _open(15, PHONES[0], {"resume": state})
	_check(_shown_kind(again).is_empty(), "a line that had gone stays away (%s)" % _line(again))
	await _tap(again, observers[0])
	_check(not bool(again.call("is_replaying")) and _shown_kind(again) == &"cell", "the Observer's line is gone, so a tap on it reads first (%s)" % _line(again))
	await _tap(again, empty[0])
	_check(_session_of(again).get_operator(empty[0]) != null, "a note of an empty cell that was read is not read a second time")
	await _close(again)

	# Opened again behind an open lesson: a line that stood there comes back
	# when the lesson closes, one that had gone does not.
	for gone: bool in [false, true]:
		board = await _open(LATER_LEVEL, PHONES[0], _on_wave(2, _missed(LATER_LEVEL)))
		if gone:
			board.call("play_solution_step")
		again = await _again_behind_a_lesson(board)
		_check(_line(again) == "Your notes start at wave 2." if not gone else _line(again).ends_with("press Pulse to send this wave."),
			"a lesson that was open meanwhile %s (%s)" % ["does not bring back a line that had gone" if gone else "gives back the line that stood behind it", _line(again)])
		await _close(again)
	board = await _open(33, PHONES[0], _missed(33, "first"))
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(3)
	board.call("play_solution_step")
	again = await _again_behind_a_lesson(board)
	_check(bool(again.call("board_ready")) and _line(again).begins_with("Now"), "nor does it hide that the board is ready (%s)" % _line(again))
	await _close(again)

	# On the web the page's own Notes button works behind an open lesson too.
	board = await _open(15, PHONES[0], _missed(15))
	board.call("open_tutorial")
	((board.get("_hud") as Node).get("mistakes_button") as Button).button_pressed = false
	await _frames(1)
	(board.get("_tutorial") as Node).call("skip")
	await _frames(2)
	_check(bool(board.call("follow_active")) and not bool(board.call("follow_ready")) and not _line(board).begins_with("Now"), "the frames hidden behind a lesson: then the moves are shown, and nobody is asked to pulse (%s)" % _line(board))
	await _close(board)

	# What was said of the frames stays said, whichever line the board comes
	# back with: here the hint's, or the plan's own after the hint was put away.
	for hint_open: bool in [true, false]:
		var how: String = "a hint on screen" if hint_open else "a hint put away"
		board = await _open(15, PHONES[0], _missed(15))
		_check(_shown_kind(board) == &"frames", "%s: the frames were said" % how)
		board.call("show_hint")
		if not hint_open:
			board.call("hide_hint")
		state = board.call("get_resume_state")
		await _close(board)
		again = await _open(15, PHONES[0], {"resume": state})
		_check(bool(again.call("is_hint_visible")) == hint_open, "%s: is as it was" % how)
		again.call("hide_hint")
		_check(_shown_kind(again).is_empty() and not _framed(again, GameTypes.CellKind.COLLECTOR).is_empty(), "%s: the frames are there, their line is not (%s)" % [how, _line(again)])
		again.call("request_tutorial")
		await _frames(2)
		_check(bool(again.call("is_tutorial_open")), "%s: the player opens the tutorial" % how)
		_said.clear()
		(again.get("_tutorial") as Node).call("skip")
		await _frames(2)
		_check(_shown_kind(again).is_empty(), "%s: closing it does not say the frames again (%s)" % [how, _line(again)])
		_check(not _said.is_empty() and not _said[-1].contains("last try"), "%s: nor in words (%s)" % [how, _said])
		await _close(again)

	# Another language writes every form again.
	I18n.apply(&"he")
	again = await _open(15, PHONES[0], {"resume": state})
	var english: PackedStringArray = PackedStringArray()
	for marker: Dictionary in again.get("_mistakes"):
		for key: String in ["title", "brief", "text"]:
			if str(marker.get(key, "")).contains("missed everything") or str(marker.get(key, "")).contains("got "):
				english.append(str(marker[key]))
	_check(english.is_empty(), "in Hebrew every note is Hebrew (%s)" % [english])
	await _close(again)
	I18n.apply(I18n.ENGLISH)
	_check_no_errors("after opening a board again")


# ----------------------------------------------------------------------------
# marks: what is drawn, at every size
# ----------------------------------------------------------------------------

func _test_marks() -> void:
	_begin("the marks keep off everything a cell shows")
	var boards: int = 0
	var badges_seen: int = 0
	var bad: PackedStringArray = PackedStringArray()
	var smallest: float = 999.0
	for view: Vector2 in PHONES:
		for n: int in range(11, GameTypes.LEVEL_COUNT + 1):
			for how: String in ["empty", "less"]:
				var missed: Dictionary = _missed(n, how)
				if (missed["mistakes"] as Array).is_empty():
					continue
				var board: Control = await _open(n, view, missed)
				boards += 1
				var cell_px: float = float(board.get("_cell_size"))
				var marks: Dictionary = board.call("note_marks_now")
				var label: String = "%dx%d level %d %s (%.0f px)" % [int(view.x), int(view.y), n, how, cell_px]
				var badges: Array = marks[&"badges"]
				badges_seen += badges.size()
				smallest = minf(smallest, cell_px)
				if cell_px < NoteMarks.SMALL_UNDER and not badges.is_empty():
					bad.append("%s: a picture in a small cell" % label)
				_collect_marks(board, marks, label, bad)
				await _close(board)
	for line: String in bad.slice(0, 30):
		print("          %s" % line)
	_check(boards > 200 and badges_seen > 200 and smallest < NoteMarks.SMALL_UNDER, "%d boards, %d pictures, cells from %.0f px" % [boards, badges_seen, smallest])
	_check(bad.is_empty(), "no mark lies on anything (%d do)" % bad.size())

	# A ready board and a hint have the board to themselves.
	var board: Control = await _open(DEMO_LEVEL, PHONES[0], _missed(DEMO_LEVEL))
	_check(not ((board.call("note_marks_now") as Dictionary)[&"frames"] as Array).is_empty(), "the frames show")
	board.call("show_hint")
	await _frames(1)
	_check(((board.call("note_marks_now") as Dictionary)[&"frames"] as Array).is_empty(), "not while a hint shows its own frame")
	board.call("hide_hint")
	await _frames(1)
	_check(not ((board.call("note_marks_now") as Dictionary)[&"frames"] as Array).is_empty(), "and again after it")
	await _close(board)
	_check_no_errors("with the marks")


func _collect_marks(board: Control, marks: Dictionary, label: String, bad: PackedStringArray) -> void:
	var cell_px: float = float(board.get("_cell_size"))
	var cells: Dictionary = board.get("_cells")
	var session: GameSession = _session_of(board)
	var room: Rect2 = board.call("_lost_mark_room")
	var frames: Array = marks[&"frames"]
	var badges: Array = marks[&"badges"]
	for i: int in badges.size():
		var badge: Dictionary = badges[i]
		var at: Vector2 = badge[&"at"]
		var radius: float = badge[&"radius"]
		var box: Rect2 = Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
		if not room.grow(0.5).encloses(box):
			bad.append("%s: a picture leaves the board's room" % label)
		for pos: Vector2i in cells:
			var corner: Vector2 = Vector2(pos) * cell_px
			for text: Dictionary in (cells[pos] as Control).call("drawn_labels"):
				var rect: Rect2 = text[&"rect"]
				var written: Rect2 = Rect2(corner + rect.position, rect.size)
				if at.clamp(written.position, written.end).distance_to(at) < radius:
					bad.append("%s: a picture on the text '%s' of %s" % [label, text[&"text"], pos])
			if session.grid.cell_kind(pos) == GameTypes.CellKind.COLLECTOR:
				var middle: Vector2 = corner + Vector2(cell_px, cell_px) * 0.5
				if at.distance_to(middle) - radius < NoteMarks.ring_reach(cell_px):
					bad.append("%s: a picture on the ring of %s" % [label, pos])
		for j: int in range(i + 1, badges.size()):
			if at.distance_to((badges[j] as Dictionary)[&"at"]) < radius + ((badges[j] as Dictionary)[&"radius"] as float):
				bad.append("%s: two pictures touch" % label)
	var sides: PackedVector2Array = marks[&"sides"]
	for i: int in range(0, sides.size(), 2):
		var line: Rect2 = Rect2(sides[i], Vector2.ZERO).expand(sides[i + 1]).grow(1.0)
		for pos: Vector2i in cells:
			for text: Dictionary in (cells[pos] as Control).call("drawn_labels"):
				var rect: Rect2 = text[&"rect"]
				if line.intersects(Rect2(Vector2(pos) * cell_px + rect.position, rect.size)):
					bad.append("%s: a frame over the text '%s' of %s" % [label, text[&"text"], pos])
	for plate: Dictionary in board.call("stream_badges_now"):
		var at: Vector2 = (plate["at"] as Vector2) * cell_px
		for frame: Rect2 in frames:
			if frame.grow(cell_px * 0.1).has_point(at):
				bad.append("%s: a count plate on a frame at %s" % [label, frame.position / cell_px])


# ----------------------------------------------------------------------------
# fits: the lines are never cut
# ----------------------------------------------------------------------------

func _test_fits() -> void:
	_begin("no line about the notes is cut")
	var cut: PackedStringArray = PackedStringArray()
	var silent: PackedStringArray = PackedStringArray()
	var lines: int = 0
	var warned: int = 0
	var languages: PackedStringArray = PackedStringArray(["en", "ru", "pl", "uk", "nl", "rm", "he"])
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = words.find("--fits")
	if at >= 0 and at + 1 < words.size() and not words[at + 1].begins_with("--"):
		languages = words[at + 1].split(",")
	for code: String in languages:
		var language: StringName = StringName(code)
		I18n.apply(language)
		for scale: float in [1.0, 1.5, 2.0]:
			_settings.set("font_scale", scale)
			_settings.emit_signal("setting_changed", &"font_scale", scale)
			for view: Vector2 in PHONES:
				for n: int in [15, LATER_LEVEL, 45, 57]:
					var board: Control = await _open(n, view, _missed(n))
					lines += _check_whole(board, "%s %.0f %dx%d level %d" % [language, scale, int(view.x), int(view.y), n], cut)
					for marker: Dictionary in board.call("get_mistake_markers"):
						var pos: Vector2i = (marker["cells"] as Array)[0]
						for reading: bool in [false, true]:
							board.call("_write_note", pos, reading)
							await _frames(1)
							lines += _check_whole(board, "%s %.1f %dx%d level %d %s" % [language, scale, int(view.x), int(view.y), n, marker["kind"]], cut)
							# At larger letters the line had only "It got 0 of 3.",
							# and the next tap sent the wave (fourth review).
							if reading and _session_of(board).grid.cell_kind(pos) == GameTypes.CellKind.COLLECTOR:
								warned += 1
								if not _label(board).text.contains((I18n.t("%s One more tap sends the wave.") % "").strip_edges()):
									silent.append("%s %.1f %dx%d level %d: '%s'" % [language, scale, int(view.x), int(view.y), n, _label(board).text])
					await _close(board)
	I18n.apply(I18n.ENGLISH)
	_settings.set("font_scale", 1.0)
	_settings.emit_signal("setting_changed", &"font_scale", 1.0)
	for line: String in cut.slice(0, 30):
		print("          %s" % line)
	_check(lines > 70 * languages.size(), "%d lines written" % lines)
	_check(cut.is_empty(), "every one whole (%d cut)" % cut.size())
	_check(warned > 20 * languages.size() and silent.is_empty(), "an Observer's note says at every text size that one more tap sends the wave (%d of %d do not) %s" % [silent.size(), warned, str(silent.slice(0, 4))])
	_check_no_errors("with the lines in every language")


func _check_whole(board: Control, label: String, cut: PackedStringArray) -> int:
	var line: Label = _label(board)
	if line == null or not line.is_visible_in_tree():
		return 0
	if line.get_line_count() > line.max_lines_visible and line.max_lines_visible > 0:
		cut.append("%s: '%s' (%d of %d lines, %.0f px wide)" % [label, line.text, line.max_lines_visible, line.get_line_count(), line.size.x])
	return 1
