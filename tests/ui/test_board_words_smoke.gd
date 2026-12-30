extends SceneTree
## Headless smoke test of what the board writes, on the real board (phone
## audit 2026-12-22, section G; THE HELP SENTENCE, A REFUSAL, A LENT LINE and
## THE WAVE BANNER in game_board.gd). The rules themselves are pure and have
## unit tests (test_plan_lines, test_banner_place, test_joined_words); this
## checks the board that uses them, as a touch phone (KeyHints.touch_override
## = 1).
##
##   godot --headless --path . --script res://tests/ui/test_board_words_smoke.gd
##   ... -- --words                    the words alone
##   ... -- --one-wave                 the words of the one-wave levels alone
##   ... -- --banner                   the banner and the end plate alone
##   ... -- --banner --sizes 402x679   only these sizes of the banner part
##
## WORDS:
##   - every level, upright and sideways: the empty board says what to tap
##     first; with wave 1's stored pieces standing the line says how to send
##     the wave (G1), in the form that is on screen too; no written line has
##     "armed", "facing", a row or a column (G2)
##   - the header counts the Observers whose rings are green, while a wave
##     is planned (the forecast) and while its pulse runs (fault M2)
##   - after a placement, each turn, a move and a removal: what happened,
##     then the next act; the announcement keeps the row, the column, the
##     facing and what is left
##   - a refusal says what to do instead and goes with the next action, its
##     red edge too: a tap elsewhere, a drag, a hold, a pick from the tray, a
##     key (G3)
##   - while a hold fills its ring the line says what holding on does; the
##     line before it comes back when the finger drifts (G8)
##   - a tutorial closed on an untouched board gives the level's "New: ..."
##     line back; the end of a lost try says why in the help sentence; the
##     rewind and the miss say what to do next
##   - a line calls an Observer "O1" only where the board draws that tag, else
##     "One Observer", "The Observers" or "This Observer"; what is said has the
##     tag always (faults F23, M19)
##   - a tap with nothing in hand says what stands there in plain words; the
##     sideways tip about turning the phone never takes the place of a line
##     that answers the player; the won level's last line is whole
##   - ONE WAVE: a board that has a single wave (levels 1 to 10) names no wave,
##     written or spoken, in any of the seven languages (waves are taught on
##     level 11): the lesson, the hints, what a tap on each cell says, a miss, a
##     win, what the pulse and its end say, each cell's name under the keyboard
##     cursor, Rewind's key. Only "Show controls early" brings them the button
##     "To wave 1", which keeps its name. PULSE_WORDS: what Russian and
##     Ukrainian call the pulse
##   - every form of every line fits its place in all seven languages; with
##     the web build's line breaks (JoinedWords.parts_override = 1) no two
##     joined words are parted and no line is left with one lone word
## BANNER (G4): every level is played to a win and to a loss at each size, at
## font scale 1.0, and a level in four at 2.0.
##   - after every wave the banner has no times, stands inside the window,
##     meets no cell of the grid, covers no button and cuts no line of the
##     header (it covers all of one or nothing); so does the longest banner
##     there can be, and a combo's
##   - no word of the header shines through it: its ground is the stage's,
##     opaque while it stands and while its words can be read
##   - a touch on the board ends its words within BANNER_FADE_SECONDS; what it
##     covered comes back with the last of them, so no empty box stands there
##   - the end plate ("NOT YET", "LEVEL COMPLETE") is inside the window, and
##     off the Observers that explain the end where a band is free; a plate
##     that found no free band is named in a "note" line, with what it covers
##
## The player's files are not touched: SaveManager and SettingsManager point
## at scratch files. KeyHints.touch_override is put back to -1.
##
## Exit code = number of failed checks (99 = the run hung).

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_board_words_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_board_words_settings.cfg"
const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const PlanLines := preload("res://src/systems/plan_lines.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const LitMark := preload("res://src/ui/lit_mark.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const BannerPlace := preload("res://src/ui/banner_place.gd")
const JoinedWords := preload("res://src/ui/joined_words.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const GameBoardScript := preload("res://src/main/game_board.gd")

const KIN: int = GameTypes.OpType.ADDER
const NOWHERE: Vector2i = Vector2i(-1, -1)
const PHONE: Vector2 = Vector2(402.0, 679.0)
const PHONE_SIDE: Vector2 = Vector2(752.0, 290.0)
const PHONE_SMALL: Vector2 = Vector2(320.0, 460.0)
## The sizes of the banner part (the work order's five).
const SIZES: Array[Vector2] = [
	Vector2(402.0, 679.0), Vector2(360.0, 640.0), Vector2(320.0, 460.0), Vector2(752.0, 290.0), Vector2(568.0, 270.0),
]
const LANGUAGES: Array[StringName] = [&"en", &"nl", &"he", &"ru", &"pl", &"uk", &"rm"]
## Words that no written line may have (G2).
const NEVER: Array[String] = ["armed", "facing", "row ", "column", "cell is a"]
const HANG_MSEC: int = 1500000
## ONE WAVE: each language's word for a wave, in all its forms (small letters:
## the engine's patterns know no case outside Latin).
const WAVE_WORDS: Dictionary[StringName, String] = {
	&"en": "(?<!\\p{L})waves?(?!\\p{L})",
	&"nl": "(?<!\\p{L})gol(f|ven)(?!\\p{L})",
	&"he": "(?<!\\p{L})[הבלמשכו]{0,2}גל(ים|י)?(?!\\p{L})",
	&"ru": "(?<!\\p{L})волн(а|ы|е|у|ой|ою|ам|ами|ах)?(?!\\p{L})",
	&"pl": "(?<!\\p{L})fal(a|i|e|ę|ą|o|ach|ami|om)?(?!\\p{L})",
	&"uk": "(?<!\\p{L})хвил(я|і|ю|ею|е|ь|ям|ями|ях)(?!\\p{L})",
	&"rm": "(?<!\\p{L})undas?(?!\\p{L})",
}
## ONE WAVE: in Russian and Ukrainian the pulse itself is «волна» / «хвиля»
## (test_ru_glossary): what the player sends and watches, not a round.
const PULSE_WORDS: Dictionary[StringName, PackedStringArray] = {
	&"ru": ["смотрите на волну", "запустить волну", "запускает волну", "отправьте волну", "полёт волны"],
	&"uk": ["дивіться на хвилю", "запустити хвилю", "запускає хвилю", "відправте хвилю", "політ хвилі", "кінця хвилі"],
}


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
var _saves: Node = null
var _settings: Node = null
var _events: Node = null
var _real_save_path: String = ""
var _real_settings_path: String = ""
var _said: PackedStringArray = PackedStringArray()
var _only_sizes: PackedStringArray = PackedStringArray()
var _started: int = 0


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_started = Time.get_ticks_msec()
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started > HANG_MSEC:
		print("  FAIL  the run hung")
		quit(99)
	return false


func _run() -> void:
	print("")
	print("=== Board words and banner smoke test ===")
	_saves = root.get_node_or_null("SaveManager")
	_settings = root.get_node_or_null("SettingsManager")
	_events = root.get_node_or_null("GameEvents")
	if not _check(_saves != null and _settings != null and _events != null, "the autoloads exist"):
		quit(1)
		return
	_real_save_path = str(_saves.get("save_path"))
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")
	_real_settings_path = str(_settings.get("settings_path"))
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_settings.call("set_language", I18n.ENGLISH)
	_events.connect("announce", func(text: String) -> void: _said.append(text))
	KeyHints.touch_override = 1
	KeyHints.shared().reset()

	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--sizes")
	if at >= 0 and at + 1 < args.size():
		_only_sizes = args[at + 1].split(",", false)
	if args.has("--one-wave"):
		await _test_one_wave_names_no_wave()
		await _finish()
		return
	if not args.has("--banner"):
		await _words()
	if not args.has("--words"):
		await _banners()
	await _finish()


func _finish() -> void:
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_saves.call("reset_progress")
	_saves.call("flush")
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	_saves.set("save_path", _real_save_path)
	_saves.call("load_from_disk")
	_settings.call("flush")
	_settings.set("settings_path", _real_settings_path)
	_settings.call("load_from_disk")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_check_no_errors("during the whole run")
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 98))


func _check(condition: bool, what: String) -> bool:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)
	return condition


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


# ----------------------------------------------------------------------------
# A board of a phone's size
# ----------------------------------------------------------------------------

## A board for a window of `window` points on a touch phone, in the form Main
## picks for it, inside a plain Control of that size. Its own frame loop is
## stopped: _run_time() moves it on.
func _make(n: int, window: Vector2, resume: Dictionary = {}) -> Control:
	var form: StringName = UiStyle.form_for(window, UiStyle.FORM_LANDSCAPE, true)
	UiStyle.set_form(form)
	var frame: Control = Control.new()
	frame.name = "Frame"
	frame.size = Vector2(UiStyle.content_base_size(window, 1.0, form))
	root.add_child(frame)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": n} if resume.is_empty() else {"level_number": n, "resume": resume})
	frame.add_child(board)
	await _frames(2)
	var pacer: Node = board.find_child("WavePacer", true, false)
	if pacer != null:
		pacer.set_process(false)
	board.set_process(false)
	await _frames(1)
	return board


func _free(board: Control) -> void:
	board.get_parent().queue_free()
	await _frames(1)


func _run_time(board: Control, seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		var step: float = minf(left, 0.05)
		board.call("_process", step)
		left -= step


func _hud(board: Control) -> Control:
	return board.find_child("HUD", true, false) as Control


## The whole line, whatever form of it is on screen.
func _line(board: Control) -> String:
	return str(_hud(board).call("status_text"))


func _label(board: Control) -> Label:
	return _hud(board).call("help_label") as Label


func _session(board: Control) -> GameSession:
	return board.get("session") as GameSession


func _cell(board: Control, pos: Vector2i) -> Control:
	return (board.get("_cells") as Dictionary).get(pos) as Control


func _middle(board: Control, pos: Vector2i) -> Vector2:
	return (board.call("_cell_rect", pos) as Rect2).get_center()


## A finger's tap on a cell (the board's own press and release).
func _tap(board: Control, pos: Vector2i) -> void:
	board.call("_pointer_press", _middle(board, pos))
	board.call("_process", 0.05)
	board.call("_pointer_release", _middle(board, pos), false)


## No written line with a word of NEVER in it; the bad ones as "'...'".
func _forbidden(line: String) -> bool:
	for word: String in NEVER:
		if line.contains(word):
			return true
	return false


static func _size_name(window: Vector2) -> String:
	return "%dx%d" % [roundi(window.x), roundi(window.y)]


## The first `count` of `problems`, for a check's text.
static func _some(problems: PackedStringArray, count: int = 6) -> String:
	if problems.is_empty():
		return ""
	return "\n          " + "\n          ".join(problems.slice(0, count)) + ("\n          and %d more" % (problems.size() - count) if problems.size() > count else "")


## A save on which no tutorial, cue demo or follow-me runs by itself: every
## tutorial seen, one finished try on every level.
func _played_save() -> void:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		_saves.call("note_attempt", n)


# ----------------------------------------------------------------------------
# WORDS
# ----------------------------------------------------------------------------

func _words() -> void:
	await _test_every_level_says_how_to_send()
	await _test_the_header_counts_the_rings()
	await _test_after_an_action()
	await _test_refusals()
	await _test_hold()
	await _test_cue_after_the_tutorial()
	await _test_the_lesson_closes()
	await _test_the_end_says_why()
	await _test_an_observer_has_a_name_where_the_board_draws_it()
	await _test_rewind_and_miss()
	await _test_a_look_at_a_cell()
	await _test_no_line_loses_the_try()
	await _test_a_lost_try()
	await _test_a_shared_supply()
	await _test_the_hint_says_what_it_knows()
	await _test_a_held_observer()
	await _test_the_upright_tip()
	await _test_the_end_line_fits()
	await _test_one_wave_names_no_wave()
	await _test_lines_fit()


## G1, faults 19-154: with the stored pieces of wave 1 on the board the help
## sentence says how to send the wave, on every level, upright and sideways.
func _test_every_level_says_how_to_send() -> void:
	_section("the right pieces stand: the line says how to send the wave")
	_played_save()
	for window: Vector2 in [PHONE, PHONE_SIDE]:
		var first: PackedStringArray = PackedStringArray()
		var send: PackedStringArray = PackedStringArray()
		var words: PackedStringArray = PackedStringArray()
		for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
			var board: Control = await _make(n, window)
			board.call("close_dialog")
			board.call("_set_plan_status")
			var empty: String = _line(board)
			# One type is in hand by itself; of several the line names each.
			var types: Array = range(GameTypes.OP_TYPE_COUNT).filter(func(type: int) -> bool: return _session(board).level.stock_of(type) > 0)
			var asks: bool = empty.begins_with("Tap an empty cell to place ") if types.size() == 1 else empty.ends_with(", then an empty cell.")
			for type: int in types:
				asks = asks and empty.contains(GameTypes.op_symbol(type)) and empty.contains(Names.operator(type))
			if not asks:
				first.append("level %d: '%s'" % [n, empty])
			board.call("play_solution_step")
			await _frames(1)
			var line: String = _line(board)
			var shown: String = _label(board).text
			for text: String in [line, shown]:
				if _session(board).grid.operator_count() > 0 and not _sends(text):
					send.append("level %d: '%s'" % [n, text])
			for text: String in [empty, line, shown]:
				if _forbidden(text):
					words.append("level %d: '%s'" % [n, text])
			await _free(board)
		var at: String = _size_name(window)
		_check(first.is_empty(), "%s: an empty board says what to tap first on every level%s" % [at, _some(first)])
		_check(send.is_empty(), "%s: with wave 1's pieces the line says how to send it on every level%s" % [at, _some(send)])
		_check(words.is_empty(), "%s: no written line says 'armed', a facing, a row or a column%s" % [at, _some(words)])
	_check_no_errors("on every level")


## Fault M2: level 45, wave 2 planned: a ring on the board was green (16/16)
## while the header said "Observers 0/2".
func _test_the_header_counts_the_rings() -> void:
	_section("the header counts the green rings")
	for n: int in [24, 45, 57] as Array[int]:
		var board: Control = await _make(n, PHONE)
		board.call("close_dialog")
		var readout: Control = _hud(board).get("observers_readout")
		var wrong: PackedStringArray = PackedStringArray()
		var green_seen: int = 0
		while not _session(board).is_finished:
			var wave: int = _session(board).turn_index + 1
			for stored: bool in [false, true]:
				if stored:
					board.call("play_solution_step")
				_run_time(board, 0.1)
				var planned: int = _green_rings(board)
				green_seen += planned
				if int(readout.call("met_count")) != planned:
					wrong.append("wave %d planned: %s with %d green" % [wave, readout.call("shown_text"), planned])
				if not readout.accessibility_name.ends_with("after the pulse."):
					wrong.append("wave %d planned: '%s'" % [wave, readout.accessibility_name])
			board.call("start_pulse")
			var frames: int = 0
			while bool(board.call("is_replaying")) and frames < 2000:
				board.call("_process", 0.05)
				frames += 1
				if bool(board.call("is_replaying")) and int(readout.call("met_count")) != _green_rings(board):
					wrong.append("wave %d, the pulse runs: %s with %d green" % [wave, readout.call("shown_text"), _green_rings(board)])
					break
		_check(green_seen > 0 and wrong.is_empty(), "level %d: the header counts them in every wave%s" % [n, _some(wrong)])
		await _free(board)
	_check_no_errors("counting green rings")


## How many Observers on the board have a green ring now.
func _green_rings(board: Control) -> int:
	var green: int = 0
	for collector: LevelData.CollectorDef in _session(board).grid.collectors:
		if _cell(board, collector.pos).call("shown_state") == GameTypes.ZONE_EXACT:
			green += 1
	return green


## True when a line tells the player how to send the wave.
static func _sends(line: String) -> bool:
	return line.contains("Pulse") or line.contains(Names.OBSERVER)


## Level 5 (two Kins, no Pulse) and 29 (Pulse) on a phone: what each tap
## writes, and that its announcement keeps the full detail.
func _test_after_an_action() -> void:
	_section("after an action: what happened, then the next act")
	_played_save()
	var board: Control = await _make(5, PHONE)
	board.call("close_dialog")
	var at: Vector2i = Vector2i(2, 0)
	_said.clear()
	_tap(board, at)
	_check(_line(board) == "Kin placed. Tap it to turn. The Observer gets 0 of 3 so far.", "placed: '%s'" % _line(board))
	_check(_said.size() == 1 and _said[0].begins_with("Kin placed on row 1, column 3, facing right. 1 left."), "placed, announced in full (%s)" % [_said])
	_check(_label(board).accessibility_name.contains("row 1, column 3") and _label(board).accessibility_name.contains("Tap or press R to turn.") and _label(board).accessibility_name.ends_with("The Observer gets 0 of 3 so far."),
		"placed, the line's spoken form keeps the detail and the keys ('%s')" % _label(board).accessibility_name)
	var faces: Array[String] = ["down", "left"]
	for face: String in faces:
		_tap(board, at)
		_check(_line(board) == "The Kin faces %s. The Observer gets 0 of 3 so far." % face, "turned: '%s'" % _line(board))
	_tap(board, at)
	_check(_line(board).begins_with("The Kin faces up. One more tap takes it back."), "turned up: '%s'" % _line(board))
	_tap(board, at)
	_check(_line(board).begins_with("Kin taken back.") and _session(board).get_operator(at) == null, "taken back: '%s'" % _line(board))
	board.call("place_operator_at", at, KIN)
	_check(bool(board.call("move_operator_to", at, Vector2i(2, 2))) and _line(board) == "Kin moved. The Observer gets 0 of 3 so far.", "moved: '%s'" % _line(board))
	# None current, stock left: one more. The only wave is short, so no line
	# offers to send it (PlanLines, THE OUTLOOK).
	board.set("_selected", NOWHERE)
	board.call("_set_plan_status")
	_check(_line(board) == "Add a \u2066Kin\u00a0[+]\u2069, or move a piece. The Observer gets 0 of 3 so far.", "none current, one left: '%s'" % _line(board))
	board.call("place_operator_at", at, KIN)
	board.set("_selected", NOWHERE)
	board.call("_set_plan_status")
	_check(_line(board) == "Move or turn a piece. The Observer gets 0 of 3 so far.", "none current, none left: '%s'" % _line(board))
	await _free(board)
	board = await _make(29, PHONE)
	board.call("close_dialog")
	var spot: Vector2i = _free_cell(board)
	_tap(board, spot)
	_check(_line(board).ends_with(" at best.") or bool(board.call("follow_wave_moment")), "level 29, placed where it loses a stream of the first wave: '%s'" % _line(board))
	await _free(board)
	_check_no_errors("after actions")


## THE OUTLOOK on every level and in every wave (phone audit, second picture
## round: "Press Pulse to send this wave." stood over boards that lost the try
## at once). At a wave's start, with the board of the wave before, no line
## offers a pulse that ends the try; over the stored board no line warns. A
## later wave asks for a change (spec 15.12), so its line does that first
## (fourth phone round, big-2: nine middle waves with an empty tray said only
## "Press Pulse to send this wave.", and no level can be won from there).
func _test_no_line_loses_the_try() -> void:
	_section("no line offers a pulse that loses the try")
	_played_save()
	var problems: PackedStringArray = PackedStringArray()
	var losing: int = 0
	var waves: int = 0
	var later: int = 0
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var board: Control = await _make(number, PHONE)
		board.call("close_dialog")
		var session: GameSession = _session(board)
		while not session.is_finished and waves < 400:
			waves += 1
			board.call("_set_plan_status")
			var what: String = "level %d, wave %d" % [number, session.turn_index + 1]
			var preview: TurnResult = session.preview_pulse()
			if preview.outcome != GameTypes.OUTCOME_NONE and preview.outcome != GameTypes.OUTCOME_WIN:
				losing += 1
				for line: String in [_line(board), _label(board).text, _label(board).accessibility_name]:
					if _sends_now(line):
						problems.append("%s offers a pulse that ends as %s: '%s'" % [what, preview.outcome, line])
			if session.turn_index > 0 and not bool(board.call("board_ready")):
				later += 1
				# (On an empty board the change is the first piece.)
				var asks: bool = _line(board).begins_with("Move or turn a piece.") or (_line(board).begins_with("Add ") and _line(board).contains("move a piece."))
				if not asks and not (session.grid.operator_count() == 0 and _line(board).begins_with("Tap ") and _line(board).contains("an empty cell")):
					problems.append("%s does not ask for a change: '%s'" % [what, _line(board)])
			board.call("play_solution_step")
			var facts: PlanLines.Facts = board.call("_plan_facts")
			if facts.outlook != PlanLines.SEND:
				problems.append("%s: the stored board is called '%s'" % [what, facts.outlook])
			board.call("start_pulse")
			board.call("skip_replay")
			await _frames(2)
		if session.outcome != GameTypes.OUTCOME_WIN:
			problems.append("level %d: the stored line ended as '%s'" % [number, session.outcome])
		await _free(board)
	_check(problems.is_empty(), "%d wave openings that would lose the try, of %d waves%s" % [losing, waves, _some(problems)])
	_check(losing >= 20, "many waves open on a board that would lose (%d)" % losing)
	_check(later >= 100, "every later wave asks for a change first (%d)" % later)
	_check_no_errors("in the outlook on every level")


## A try the Emitters can no longer fill: the line says so and the button
## that helps is lit, without a hint; a restart out of it counts for the help
## rules as a try not won (TutorialPolicy), and is no finished try.
func _test_a_lost_try() -> void:
	_section("a try that is lost already lights the way out")
	_played_save()
	var board: Control = await _make(14, PHONE)
	board.call("close_dialog")
	var hud: Control = _hud(board)
	var fails: int = _saves.call("get_fails", 14)
	var tries: int = _saves.call("get_attempts", 14)
	_check(not _lit(hud, "restart_button"), "level 14, wave 1: nothing is lit")
	board.call("_on_restart_pressed")
	await _frames(2)
	_check(int(_saves.call("get_fails", 14)) == fails, "a restart of a try that can be won is no fail")
	# Wave 1's one particle is lost: two are left for an Observer that asks 3.
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	_check(_line(board) == "This try can't be won any more. Tap Restart.", "wave 2 says so ('%s')" % _line(board))
	_check(_lit(hud, "restart_button"), "and Restart is lit, with no hint asked")
	board.call("place_operator_at", _free_cell(board), KIN)
	_check(_line(board).ends_with("Tap Restart.") and _lit(hud, "restart_button"), "a piece changes nothing about it ('%s')" % _line(board))
	board.call("_on_restart_pressed")
	await _frames(2)
	_check(not _lit(hud, "restart_button") and _session(board).turn_index == 0, "after the restart it is dark again")
	_check(int(_saves.call("get_fails", 14)) == fails + 1 and int(_saves.call("get_attempts", 14)) == tries, "the restart counts as a try not won, not as a finished one")
	# The key does the same.
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	board.call("_restart_by_player")
	_check(int(_saves.call("get_fails", 14)) == fails + 2, "so does the key")
	await _free(board)
	# Where Rewind can take the wave back, it is the way out.
	board = await _make(30, PHONE)
	board.call("close_dialog")
	hud = _hud(board)
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	if _line(board).contains("can't be won"):
		_check(_line(board).ends_with("Rewind a wave.") and _lit((hud.get("rewind_control") as Control), "rewind_button") and not _lit(hud, "restart_button"), "level 30: Rewind is lit ('%s')" % _line(board))
	else:
		_check(false, "level 30: an empty wave 1 loses the try ('%s')" % _line(board))
	board.call("rewind", false)
	await _frames(2)
	_check(_session(board).turn_index == 0 and not _lit((hud.get("rewind_control") as Control), "rewind_button") and not _lit(hud, "restart_button"), "a wave back it is dark again")
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	board.call("start_pulse")
	_check(not _lit((hud.get("rewind_control") as Control), "rewind_button") and not _lit(hud, "restart_button"), "a pulse puts the light out")
	board.call("skip_replay")
	await _frames(2)
	# Two waves were empty: back at wave 2 the try is still lost, so the line
	# must not ask for a change of the board.
	board.call("rewind", false)
	await _frames(2)
	_check(_line(board) == "Back at wave 2 of 3. This try can't be won any more. Rewind a wave." and _lit((hud.get("rewind_control") as Control), "rewind_button"),
		"a wave back is not far enough: '%s'" % _line(board))
	await _free(board)
	_check_no_errors("in a lost try")


## Levels 51 and 53: two Observers share what is sent, with nothing to spare. A
## wave that is lost loses the try, though each Observer alone could still fill.
func _test_a_shared_supply() -> void:
	_section("two Observers share one supply")
	_played_save()
	for n: int in [51, 53]:
		var board: Control = await _make(n, PHONE)
		board.call("close_dialog")
		var type: int = _first_type(board)
		board.call("place_operator_at", _idle_cell(board, type), type)
		_check(not _sends_now(_line(board)) and _line(board).contains(" so far."), "level %d: a wave that gives nothing is not offered ('%s')" % [n, _line(board)])
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(2)
		_check(_line(board).begins_with("This try can't be won any more."), "level %d, wave 2: it says that the try is lost ('%s')" % [n, _line(board)])
		_check(_lit((_hud(board).get("rewind_control") as Control), "rewind_button"), "level %d: and lights Rewind" % n)
		await _free(board)
	_check_no_errors("with a shared supply")


## A free cell where a piece of `type` changes nothing in this wave.
func _idle_cell(board: Control, type: int) -> Vector2i:
	var session: GameSession = _session(board)
	var bare: Array = (session.call("preview_pulse") as Object).get("steps")
	for y: int in session.level.grid_size.y:
		for x: int in session.level.grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			if not session.can_place(type, pos) or not session.place_operator(type, pos, Vector2i.RIGHT):
				continue
			var same: bool = str((session.call("preview_pulse") as Object).get("steps")) == str(bare)
			session.remove_operator(pos)
			if same:
				return pos
	return NOWHERE


## "Can't be won any more" is said only of a try that is surely lost. The hint
## knows the lines it can find: level 38 goes on from a board it gives up on.
func _test_the_hint_says_what_it_knows() -> void:
	_section("the hint does not call a try lost that can be won")
	_played_save()
	var board: Control = await _make(38, PHONE)
	board.call("close_dialog")
	board.call("show_hint")
	board.call("hide_hint")
	_only(board, [[1, Vector2i(3, 4), Vector2i.RIGHT]])
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	var rewind: Control = _hud(board).get("rewind_control") as Control
	_check(_line(board) == "The hint sees no way to win from here. Rewind a wave.", "level 38, wave 2 after a used hint: '%s'" % _line(board))
	_check(_lit(rewind, "rewind_button"), "the button it names is lit")
	board.call("show_hint")
	_check(_line(board) == "The hint sees no way to win from here. Rewind a wave." and _lit(rewind, "rewind_button"), "the hint itself says the same: '%s'" % _line(board))
	board.call("hide_hint")
	_only(board, [[0, Vector2i(4, 1), Vector2i.DOWN]])
	_check(not _lit(rewind, "rewind_button"), "the first act puts the light out ('%s')" % _line(board))
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	_only(board, [[1, Vector2i(4, 3), Vector2i.DOWN], [0, Vector2i(1, 3), Vector2i.RIGHT]])
	_check(bool(board.call("board_ready")), "and the try is won from there")
	await _free(board)
	# A wave that opens on a board that wins already asks for no change.
	board = await _make(14, PHONE)
	board.call("close_dialog")
	board.call("show_hint")
	board.call("hide_hint")
	_only(board, [[0, Vector2i(2, 0), Vector2i.DOWN], [0, Vector2i(2, 2), Vector2i.RIGHT], [0, Vector2i(3, 3), Vector2i.UP]])
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	_check(bool(board.call("board_ready")) and _line(board) == "Now Pulse, or tap the Observer.", "level 14, wave 2 opens ready: '%s'" % _line(board))
	await _free(board)
	_check_no_errors("in what the hint knows")


## Puts exactly `layout` ([type, cell, direction]) on the board.
func _only(board: Control, layout: Array) -> void:
	for op: Object in _session(board).operators_placed():
		board.call("remove_operator_at", op.get("pos"), "key")
	for piece: Array in layout:
		board.call("place_operator_at", piece[1], piece[0], piece[2])
	_run_time(board, 0.2)


## A hold on an Observer reads the number its ring shows, not another one.
func _test_a_held_observer() -> void:
	_section("a held Observer says its ring's number")
	_played_save()
	for n: int in [14, 24]:
		var board: Control = await _make(n, PHONE)
		board.call("close_dialog")
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		await _frames(2)
		board.call("play_solution_step")
		_run_time(board, 0.5)
		for zone: int in _session(board).grid.collectors.size():
			var pos: Vector2i = _session(board).level.collectors[zone].pos
			var ring: String = str(_cell(board, pos).call("shown_count_text"))
			board.call("_pointer_press", _middle(board, pos))
			_run_time(board, 0.8)
			board.call("_pointer_release", _middle(board, pos), false)
			_check(_line(board).ends_with(" %s." % ring.replace("/", " of ")), "level %d: the ring says %s, the line '%s'" % [n, ring, _line(board)])
		await _free(board)
	_check_no_errors("in a held Observer")


static func _lit(holder: Object, button: String) -> bool:
	return bool((LitMark.of(holder.get(button) as Button) as Object).get("lit"))


## True when `line` tells the player to send the wave as it stands.
static func _sends_now(line: String) -> bool:
	for words: String in ["ress Pulse", "ap the Observer", "ap an Observer", "Now Pulse"]:
		if line.contains(words):
			return true
	return false


## An empty cell the first stocked type can stand on.
func _free_cell(board: Control, skip: Vector2i = NOWHERE) -> Vector2i:
	var session: GameSession = _session(board)
	for y: int in session.grid.size.y:
		for x: int in session.grid.size.x:
			var pos: Vector2i = Vector2i(x, y)
			if pos != skip and session.can_place(KIN, pos):
				return pos
	return NOWHERE


## G3: what a refusal says, and that it goes with the next action.
func _test_refusals() -> void:
	_section("a refusal says what to do instead and goes with the next action")
	_played_save()
	var board: Control = await _make(5, PHONE)
	board.call("close_dialog")
	var emitter: Vector2i = _session(board).grid.sources[0].pos
	_tap(board, emitter)
	_check(_line(board) == "An Emitter stands here. Pick an empty cell." and bool(_hud(board).get("_status_is_error")), "a tap on an Emitter with a Kin in hand: '%s'" % _line(board))
	var first: Vector2i = Vector2i(2, 0)
	var second: Vector2i = Vector2i(2, 2)
	var other: Vector2i = Vector2i(1, 1)
	_tap(board, first)
	_check(not _line(board).contains("Emitter"), "the next tap takes its line away: '%s'" % _line(board))
	_tap(board, second)
	var none: String = "No Kin left. Tap a placed Kin until it is gone."
	_tap(board, other)
	_check(_line(board) == none, "none left: '%s'" % _line(board))
	var red: Control = _cell(board, other)
	red.call("_process", 0.3)
	var lit: float = red.call("refused_level")
	_check(lit > 0.0, "its red edge rises (%.2f)" % lit)

	# A drag: the line at once, the edge from here on only falls.
	board.call("_pointer_press", _middle(board, first))
	_check(_line(board) == none, "the finger's press alone keeps it")
	board.call("_pointer_move", _middle(board, first) + Vector2(0.0, 40.0))
	_check(_label(board).text == "Drop it on an empty cell." and not bool(_hud(board).get("_status_is_error")), "a drag: '%s'" % _label(board).text)
	red.call("_process", 0.1)
	var falling: float = red.call("refused_level")
	_check(falling < lit, "a drag: the red edge falls (%.2f, %.2f)" % [lit, falling])
	red.call("_process", 0.9)
	_check(float(red.call("refused_level")) == 0.0, "and is gone after its fall")
	# Dropped on the other Kin: refused there.
	board.call("_pointer_release", _middle(board, second), false)
	_check(_line(board) == "A Kin stands here. Pick an empty cell.", "dropped on a Kin: '%s'" % _line(board))
	# A pick from the tray, a hold, a key, a tap on a placed piece.
	board.call("arm_operator", KIN)
	_check(not _line(board).contains("stands here"), "a pick from the tray takes it away: '%s'" % _line(board))
	_tap(board, other)
	board.call("_pointer_press", _middle(board, first))
	board.call("_process", 0.2)
	_check(_label(board).text == "Keep holding to take it back.", "a hold: '%s'" % _label(board).text)
	board.call("_cancel_pointer")
	board.call("_process", 0.02)
	_check(not _line(board).contains("No Kin left"), "the hold let go: '%s'" % _line(board))
	_tap(board, other)
	_check(_line(board) == none, "refused again")
	board.set("_silent_focus", false)
	board.call("_on_cell_focus_entered", first)
	_check(_line(board) != none, "the keyboard cursor on another cell takes it away: '%s'" % _line(board))
	_tap(board, other)
	_tap(board, first)
	_check(_line(board).begins_with("The Kin faces"), "a tap on a placed Kin: '%s'" % _line(board))
	# Off the board.
	board.call("_pointer_press", _middle(board, first))
	board.call("_pointer_move", Vector2(-60.0, -60.0))
	board.call("_pointer_release", Vector2(-60.0, -60.0), false)
	_check(_line(board) == "Drop it on an empty cell." and bool(_hud(board).get("_status_is_error")), "dropped off the board: '%s'" % _line(board))
	await _free(board)

	# A Barrier.
	board = await _make(4, PHONE)
	board.call("close_dialog")
	var wall: Vector2i = NOWHERE
	for y: int in _session(board).grid.size.y:
		for x: int in _session(board).grid.size.x:
			if _session(board).grid.cell_kind(Vector2i(x, y)) == GameTypes.CellKind.WALL:
				wall = Vector2i(x, y)
	_tap(board, wall)
	_check(_line(board) == "A Barrier stands here. Pick an empty cell.", "a tap on a Barrier: '%s'" % _line(board))
	await _free(board)
	_check_no_errors("in the refusals")


## G8, fault 189.
func _test_hold() -> void:
	_section("while a hold fills its ring the line says what it does")
	_played_save()
	var board: Control = await _make(5, PHONE)
	board.call("close_dialog")
	var at: Vector2i = Vector2i(2, 2)
	_tap(board, at)
	var before: String = _label(board).text
	board.call("_pointer_press", _middle(board, at))
	board.call("_process", 0.1)
	_check(_label(board).text == before, "before the ring shows the line stays ('%s')" % _label(board).text)
	board.call("_process", 0.1)
	_check(float(board.call("hold_ring_progress")) >= 0.0 and _label(board).text == "Keep holding to take it back.", "with the ring: '%s'" % _label(board).text)
	board.call("_pointer_move", _middle(board, at) + Vector2(15.0, 0.0))
	board.call("_process", 0.02)
	_check(_label(board).text == before, "the finger drifts: the line before it is back ('%s')" % _label(board).text)
	board.call("_cancel_pointer")
	board.call("_pointer_press", _middle(board, at))
	board.call("_process", 0.3)
	board.call("_process", 0.3)
	_check(_session(board).get_operator(at) == null and _line(board).begins_with("Kin taken back."), "the full hold: '%s'" % _line(board))
	board.call("_pointer_release", _middle(board, at), false)
	_check(_line(board).begins_with("Kin taken back."), "and its line stays after the release: '%s'" % _line(board))
	await _free(board)
	_check_no_errors("in the hold")


## Fault 13: the level's "New: ..." line after the tutorial.
func _test_cue_after_the_tutorial() -> void:
	_section("a tutorial closed on an untouched board gives the cue back")
	_played_save()
	for n: int in [2, 5, 32]:
		var board: Control = await _make(n, PHONE)
		var cue: String = board.call("cue_text")
		board.call("request_tutorial")
		_check(bool(board.call("is_tutorial_open")), "level %d: the tutorial opens" % n)
		(board.call("get_tutorial") as Node).call("skip")
		await _frames(1)
		_check(bool(board.call("is_cue_shown")) and _line(board) == cue and cue.begins_with("New:"), "level %d: closed, the cue is back ('%s')" % [n, _line(board)])
		_tap(board, _free_cell(board))
		_check(not bool(board.call("is_cue_shown")) and not _line(board).begins_with("New:"), "level %d: the first tap ends it ('%s')" % [n, _line(board)])
		if n == 5:
			board.call("request_tutorial")
			(board.call("get_tutorial") as Node).call("skip")
			await _frames(1)
			_check(not bool(board.call("is_cue_shown")), "level %d: with a piece on the board it does not come back ('%s')" % [n, _line(board)])
		await _free(board)
	_check_no_errors("after the tutorial")


## The end of a try that was not won: "NOT YET" on the board, why in the help
## sentence.
## The lesson opened again during follow me gives the instruction back, not
## the level's "New: ..." line.
func _test_the_lesson_closes() -> void:
	_section("the lesson opened again during follow me")
	_played_save()
	_saves.call("reset_progress")
	var board: Control = await _make(14, PHONE)
	(board.get("_tutorial") as Control).call("close")
	_run_time(board, 12.0)
	var guide: String = _line(board)
	_check(guide.begins_with("Follow me:"), "level 14, after the moves: '%s'" % guide)
	board.call("open_tutorial")
	await _frames(2)
	(board.get("_tutorial") as Control).call("close")
	_check(_line(board) == guide, "the lesson opened again and closed: '%s'" % _line(board))
	await _free(board)


func _test_the_end_says_why() -> void:
	_section("the end of a lost try says why")
	_played_save()
	for case: Array in [[14, "The Observer got 0 of "], [27, "Observer O1 got 0 of "], [45, "The Observers got 0 of "]]:
		var board: Control = await _make(case[0], PHONE)
		board.call("close_dialog")
		_lose(board)
		_check(bool(board.call("is_ending")) and _line(board).begins_with(case[1]), "level %d: '%s'" % [case[0], _line(board)])
		_check(_said[_said.size() - 1].begins_with("Not yet. "), "level %d: announced ('%s')" % [case[0], _said[_said.size() - 1]])
		await _free(board)
	# Every reason in three lengths: all of them, the first, the first in few
	# words.
	var judge: Control = await _make(38, PHONE)
	judge.call("close_dialog")
	var entropy: RefCounted = _session(judge).entropy
	var whole: Dictionary = {"turns_played": 3, "turns_total": 3}
	for case: Array in [
			[50.0, {"zones": [{"zone_index": 0, "delivered": 5, "need": 4}]}, "The Observer got 5 of 4: one more than it asks.", "The Observer got 5 of 4: one more than it asks.", "The Observer: 5 of 4."],
			[50.0, {"missing_required_combos": [&"perfect_loop"]}, "Combo Perfect Loop was not triggered.", "Combo Perfect Loop was not triggered.", "A combo is missing."],
			[90.0, {}, "Too hot: 90 percent. Keep it in the middle of the bar.", "Too hot. Keep it in the middle.", "Too hot."],
			[10.0, {}, "Too cold: 10 percent. Keep it in the middle of the bar.", "Too cold. Keep it in the middle.", "Too cold."],
			[50.0, {}, "", "", ""]]:
		entropy.set("chaos", case[0])
		var forms: PackedStringArray = judge.call("_incomplete_forms", whole.merged(case[1] as Dictionary))
		_check(forms == PackedStringArray([case[2], case[3], case[4]]), "chaos %d, %s: %s" % [case[0], (case[1] as Dictionary).keys(), forms])
	await _free(judge)
	# The two ends of the gauge: the plate has the name, the line the reason.
	for forced: Array in [[100.0, "Too hot: ", "Chaos reached Overlord"], [0.0, "Too cold: ", "Order fell into Basis"]]:
		var board: Control = await _make(35 if forced[0] > 50.0 else 41, PHONE)
		board.call("close_dialog")
		_session(board).debug_set_chaos(forced[0])
		board.call("start_pulse")
		board.call("skip_replay")
		_check(bool(board.call("is_ending")) and _line(board).begins_with(forced[1]), "chaos %d: '%s'" % [forced[0], _line(board)])
		_check(_said[_said.size() - 1].begins_with(forced[2]), "chaos %d: announced ('%s')" % [forced[0], _said[_said.size() - 1]])
		await _free(board)
	_check_no_errors("at the end")


## WHICH OBSERVER (faults F23, M19: "Observer O2 got 22 of 19" over a board
## with no "O2" on it). The end's sentence and the line after a hold on an
## Observer have its tag only where its cell draws one; what is said always.
func _test_an_observer_has_a_name_where_the_board_draws_it() -> void:
	_section("a line has an Observer's tag only where the board draws it")
	_played_save()
	var short: Dictionary = {"zone_index": 0, "delivered": 0, "need": 16}
	var over: Dictionary = {"zone_index": 1, "delivered": 22, "need": 19}
	for window: Vector2 in [PHONE, PHONE_SIDE, PHONE_SMALL]:
		for n: int in [14, 24, 27, 45, 57]:
			var where: String = "%s, level %d" % [_size_name(window), n]
			var board: Control = await _make(n, window)
			board.call("close_dialog")
			await _frames(1)
			_session(board).entropy.set("chaos", 50.0)
			var many: bool = _session(board).grid.collectors.size() > 1
			var pos: Vector2i = _session(board).grid.collectors[0].pos
			var drawn: bool = (_cell(board, pos).call("tag_rect") as Rect2).has_area()
			_check(not drawn or many, "%s: a lone Observer draws no tag" % where)
			# Both short, one over: what stands there and what is said.
			var both: Dictionary = {"turns_played": 3, "turns_total": 3, "zones": [short, over] if many else [short]}
			var one: Dictionary = {"turns_played": 2, "turns_total": 3, "zones": [short.merged({"delivered": 16}), over]}
			var told: PackedStringArray = board.call("_incomplete_forms", both)
			var wanted: PackedStringArray = PackedStringArray(["The Observer got 0 of 16.", "The Observer got 0 of 16.", "The Observer: 0 of 16."])
			if many and drawn:
				wanted = PackedStringArray(["Observer O1 got 0 of 16, Observer O2 got 22 of 19: 3 more than it asks.", "Observer O1 got 0 of 16.", "O1: 0 of 16."])
			elif many:
				wanted = PackedStringArray(["The Observers got 0 of 16 and 22 of 19.", "The Observers got 0 of 16 and 22 of 19.", "One Observer: 0 of 16."])
			_check(told == wanted, "%s, the tags %s: %s" % [where, "drawn" if drawn else "not drawn", told])
			if many:
				told = board.call("_incomplete_forms", one)
				_check(told[PlanLines.WHOLE] == ("Observer O2" if drawn else "One Observer") + " got 22 of 19: 3 more than it asks.", "%s, one of them: '%s'" % [where, told[PlanLines.WHOLE]])
				_check(told[PlanLines.TINY] == ("O2" if drawn else "One Observer") + ": 22 of 19.", "%s, in few words: '%s'" % [where, told[PlanLines.TINY]])
				_check(str(board.call("_incomplete_reason", both)) == "Observer O1 got 0 of 16, Observer O2 got 22 of 19: 3 more than it asks.", "%s, said: '%s'" % [where, board.call("_incomplete_reason", both)])
			# A hold on it: what stands there.
			var said: String = str(board.call("_write_cell", pos))
			var name: String = "The Observer" if not many else ("O1" if drawn else "This Observer")
			_check(_line(board).begins_with(name + " takes "), "%s, a hold on it: '%s'" % [where, _line(board)])
			_check(not many or said.begins_with("O1: "), "%s, and what is said: '%s'" % [where, said])
			await _free(board)
	# The miss of a level that counts pieces.
	for n: int in [8, 9]:
		var board: Control = await _make(n, PHONE)
		board.call("close_dialog")
		await _frames(1)
		var drawn: bool = (_cell(board, _session(board).grid.collectors[0].pos).call("tag_rect") as Rect2).has_area()
		board.call("start_pulse")
		board.call("skip_replay")
		_run_time(board, 3.0)
		_check(_line(board) == ("O1: 0 of 2: 2 short. O2: 0 of 3: 3 short." if drawn else "The Observers got 0 of 2 and 0 of 3.") + " Change the board, then tap an Observer.",
			"a miss on level %d, the tags %s: '%s'" % [n, "drawn" if drawn else "not drawn", _line(board)])
		var brief: String = str((board.get("_line_last") as Array)[5])
		_check(brief == ("O1" if drawn else "One Observer") + ": 2 short. Try again.", "its short form: '%s'" % brief)
		var said: String = _label(board).accessibility_name
		_check(said.begins_with("O1: 0 of 2: 2 short. O2: 0 of 3: 3 short. Change the board"), "said: '%s'" % said)
		# One of the two alone.
		board.set("_miss_zones", [[1, 5, 3]])
		board.call("_show_miss_line", false)
		_check(_line(board).begins_with("O2: 5 of 3: 2 too many." if drawn else "One Observer got 5 of 3: 2 more than it asks."), "one of them: '%s'" % _line(board))
		_check(_label(board).accessibility_name.begins_with("O2: 5 of 3: 2 too many."), "said: '%s'" % _label(board).accessibility_name)
		await _free(board)
	_check_no_errors("in the Observers' names")


## Fires every wave with nothing placed.
func _lose(board: Control) -> void:
	var guard: int = 0
	while not _session(board).is_finished and guard < 40:
		guard += 1
		board.call("start_pulse")
		board.call("skip_replay")


func _test_rewind_and_miss() -> void:
	_section("the rewind and the miss say what to do next")
	_played_save()
	var board: Control = await _make(29, PHONE)
	board.call("close_dialog")
	board.call("play_solution_step")
	board.call("start_pulse")
	board.call("skip_replay")
	_check(bool(board.call("rewind", false)), "level 29: back to wave 1")
	_check(_line(board).begins_with("Back at wave 1 of ") and _line(board).contains("Change the board, then "), "'%s'" % _line(board))
	_check(_label(board).accessibility_name.begins_with("Rewound to wave 1 of ") and _label(board).accessibility_name.contains("Stamina"), "spoken with the stamina ('%s')" % _label(board).accessibility_name)
	_check(not bool(board.call("rewind", false)) and _line(board).begins_with("This is wave 1"), "refused on wave 1: '%s'" % _line(board))
	await _free(board)
	board = await _make(5, PHONE)
	board.call("close_dialog")
	board.call("start_pulse")
	board.call("skip_replay")
	_run_time(board, 3.0)
	_check(_line(board) == "0 of 3: 3 short. Change the board, then tap the Observer.", "a miss on level 5: '%s'" % _line(board))
	_check(str((board.get("_line_last") as Array)[5]) == "3 short. Try again.", "its short form keeps both halves ('%s')" % str((board.get("_line_last") as Array)[5]))
	await _free(board)
	_check_no_errors("in the rewind and the miss")


## A tap on a piece with nothing in hand: what stands there, in plain words.
func _test_a_look_at_a_cell() -> void:
	_section("a tap with nothing in hand says what stands there")
	_played_save()
	var board: Control = await _make(57, PHONE_SIDE)
	board.call("close_dialog")
	board.set("_armed", -1)
	var problems: PackedStringArray = PackedStringArray()
	for pos: Vector2i in board.get("_cells"):
		var kind: int = _session(board).grid.cell_kind(pos)
		if kind != GameTypes.CellKind.SOURCE and kind != GameTypes.CellKind.WALL:
			continue
		_said.clear()
		_tap(board, pos)
		var line: String = _line(board)
		var good: bool = line == "A Barrier stops particles." if kind == GameTypes.CellKind.WALL else (line.begins_with("The Emitter sends ") and line.ends_with(" this wave."))
		if not good or _forbidden(line) or _is_cut(_label(board)):
			problems.append("%s: '%s' ('%s')" % [pos, line, _label(board).text])
		if not _label(board).accessibility_name.contains("row %d, column %d" % [pos.y + 1, pos.x + 1]):
			problems.append("%s, spoken: '%s'" % [pos, _label(board).accessibility_name])
	_check(problems.is_empty(), "level 57 at 752x290: the Emitters and Barriers in plain words, whole%s" % _some(problems))
	await _free(board)
	_check_no_errors("in the look at a cell")


func _is_cut(label: Label) -> bool:
	return label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible


## "Turn your phone upright for a bigger board.": a tip for the opening of a
## wave, never in the place of the line that answers the player.
func _test_the_upright_tip() -> void:
	_section("the upright tip opens a wave and gives way to the next useful act")
	GameBoardScript.screen_points_override = Vector2(360.0, 800.0)
	_played_save()
	# No cue: at once, for UPRIGHT_SECONDS.
	var board: Control = await _make(49, PHONE_SIDE)
	board.call("close_dialog")
	await _frames(2)
	_check(bool(board.call("is_upright_line_shown")), "level 49: the tip opens the level ('%s')" % _line(board))
	# The player does what the tip says: the board that opens upright has no
	# use for it. One that opens sideways again (Settings, a language) keeps it.
	var state: Dictionary = board.call("get_resume_state")
	await _free(board)
	board = await _make(49, PHONE, state.duplicate(true))
	_check(not bool(board.call("is_upright_line_shown")) and _line(board).ends_with(", then an empty cell."), "level 49, turned upright: the line says what to do ('%s')" % _line(board))
	await _free(board)
	board = await _make(49, PHONE_SIDE, state.duplicate(true))
	_check(bool(board.call("is_upright_line_shown")), "level 49, opened sideways again: the tip stands ('%s')" % _line(board))
	_run_time(board, GameBoardScript.UPRIGHT_SECONDS - 0.2)
	_check(bool(board.call("is_upright_line_shown")), "level 49: it stands")
	_run_time(board, 0.4)
	_check(not bool(board.call("is_upright_line_shown")) and _line(board).ends_with(", then an empty cell."), "level 49: after %.0f s the line says what to do ('%s')" % [GameBoardScript.UPRIGHT_SECONDS, _line(board)])
	await _free(board)
	# A cue: not after the cue, whose end is the player's first action.
	board = await _make(45, PHONE_SIDE)
	board.call("close_dialog")
	await _frames(2)
	_check(bool(board.call("is_cue_shown")), "level 45: the cue opens the level ('%s')" % _line(board))
	board.call("arm_operator", _first_type(board))
	await _frames(2)
	_check(_line(board).begins_with("Tap an empty cell to place"), "level 45: a pick from the tray is answered ('%s')" % _line(board))
	board.call("arm_operator", -1)
	board.call("play_solution_step")
	await _frames(2)
	_check(_sends(_line(board)), "level 45: the pieces stand, the line says how to send ('%s')" % _line(board))
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	_check(bool(board.call("is_upright_line_shown")), "level 45: the tip opens wave 2 ('%s')" % _line(board))
	_run_time(board, GameBoardScript.UPRIGHT_SECONDS + 0.2)
	_check(_sends(_line(board)), "level 45: then how to send the wave ('%s')" % _line(board))
	board.call("start_pulse")
	board.call("skip_replay")
	await _frames(2)
	_check(not bool(board.call("is_upright_line_shown")) and _line(board).ends_with(": too hot."), "level 45: once per visit; wave 3 opens on a board that would end the try ('%s')" % _line(board))
	await _free(board)
	# The first visit, with the moves shown: the guide line is not lost.
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	board = await _make(45, PHONE_SIDE)
	board.call("close_dialog")
	_run_time(board, 9.0)
	await _frames(2)
	_check(bool(board.call("follow_active")) and _line(board).begins_with("Follow me: "), "level 45, first visit: after the demo the guide line stands ('%s')" % _line(board))
	await _free(board)
	_check_no_errors("in the upright tip")


## The first type the level has in stock.
func _first_type(board: Control) -> int:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if _session(board).stock_remaining(op_type) > 0:
			return op_type
	return -1


## The won level's last wave in the help sentence: never cut, whatever the
## wave has to say (nothing, on a pieces level whose last wave was not
## perfect).
func _test_the_end_line_fits() -> void:
	_section("the won level's line is not cut")
	_played_save()
	for window: Vector2 in [Vector2(320.0, 460.0), PHONE_SIDE, Vector2(568.0, 270.0)]:
		var cut: PackedStringArray = PackedStringArray()
		for n: int in range(1, GameTypes.LEVEL_COUNT + 1, 4):
			var board: Control = await _make(n, window)
			board.call("close_dialog")
			var guard: int = 0
			while not _session(board).is_finished and guard < 40:
				guard += 1
				board.call("play_solution_step")
				board.call("start_pulse")
				board.call("skip_replay")
			await _frames(1)
			if _is_cut(_label(board)) or _label(board).text.is_empty() != _line(board).is_empty():
				cut.append("level %d: '%s' of '%s'" % [n, _label(board).text, _line(board)])
			await _free(board)
		_check(cut.is_empty(), "%s: the last wave's line is whole%s" % [_size_name(window), _some(cut)])
	_check_no_errors("at the end of a won level")


## Every line of THE HELP SENTENCE in all seven languages, in the narrowest
## places: whatever is on screen is not cut with "...".
func _test_lines_fit() -> void:
	_section("no line is cut, in seven languages")
	_played_save()
	# As on the web, whose text engine parts words at a no-break space.
	JoinedWords.parts_override = 1
	for window: Vector2 in [PHONE, Vector2(360.0, 640.0), Vector2(320.0, 460.0), PHONE_SIDE, Vector2(568.0, 270.0)]:
		for n: int in [5, 29, 57]:
			var cut: PackedStringArray = PackedStringArray()
			var parted: PackedStringArray = PackedStringArray()
			var lone: PackedStringArray = PackedStringArray()
			for code: StringName in LANGUAGES:
				_settings.call("set_language", code)
				var board: Control = await _make(n, window)
				board.call("close_dialog")
				await _frames(1)
				if not _label(board).has_node("JoinedWords"):
					parted.append("%s: nothing looks after the label" % code)
				for entry: Array in _all_lines(board):
					var forms: PackedStringArray = entry[1]
					board.call("_write_line", forms)
					var label: Label = _label(board)
					var found: String = "%s %s: '%s' (%d lines of %d, %.0f wide)" % [code, entry[0], label.text, label.get_line_count(), label.max_lines_visible, label.size.x]
					if _is_cut(label) and not cut.has(found):
						cut.append(found)
					JoinedWords.keep(label)
					var lines: PackedStringArray = _web_lines(label)
					for line: String in lines:
						if line.ends_with(JoinedWords.NBSP) and not parted.has(found):
							parted.append(found)
					# More lines than the label shows: on the web the HUD takes
					# a shorter form then.
					if lines.size() <= label.max_lines_visible and _leaves_a_lone_word(label, lines):
						lone.append("%s %s: '%s'" % [code, entry[0], " / ".join(lines)])
				await _free(board)
			_check(cut.is_empty(), "%s level %d: no line is cut%s" % [_size_name(window), n, _some(cut, 20)])
			_check(parted.is_empty(), "%s level %d: no name is parted from its sign, no \"All\" from its \"set?\"%s" % [_size_name(window), n, _some(parted, 20)])
			_check(lone.is_empty(), "%s level %d: no line is one lone word that the line before it could keep company%s" % [_size_name(window), n, _some(lone, 20)])
	JoinedWords.parts_override = -1
	_settings.call("set_language", I18n.ENGLISH)
	_check_no_errors("while fitting the lines")


## ONE WAVE (header).
func _test_one_wave_names_no_wave() -> void:
	_section("a board with one wave names no wave, in seven languages")
	_played_save()
	var levels: Array[int] = []
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]).turns == 1:
			levels.append(n)
	_check(levels == range(1, GameTypes.FIRST_STRETCH_LAST + 1), "the levels with one wave are 1 to %d (%s)" % [GameTypes.FIRST_STRETCH_LAST, str(levels)])
	for code: StringName in LANGUAGES:
		_settings.call("set_language", code)
		var word: RegEx = RegEx.create_from_string(WAVE_WORDS[code])
		_check(word.search(I18n.t("Wave %d of %d").to_lower()) != null, "%s: the pattern knows the word ('%s')" % [code, I18n.t("Wave %d of %d")])
		var found: Dictionary[String, String] = {}
		for n: int in levels:
			await _look_through_one_wave(n, word, found)
		var lines: PackedStringArray = PackedStringArray()
		for text: String in found:
			lines.append("'%s' (%s)" % [text, found[text]])
		_check(lines.is_empty(), "%s: no text of these levels names a wave%s" % [code, _some(lines, 20)])
	_settings.call("set_language", I18n.ENGLISH)
	_check_no_errors("on the boards with one wave")


## Plays level `n` as a player would, once each: the lesson, every cell, the
## hints, a miss, a board that wins with a piece too many, the best board, its
## pulse and its end. `found`: text -> where, for each that has `word`.
func _look_through_one_wave(n: int, word: RegEx, found: Dictionary[String, String]) -> void:
	_said.clear()
	var board: Control = await _make(n, PHONE)
	var look: Callable = func(state: String) -> void: _read_all(board, word, "level %d, %s" % [n, state], found)
	look.call("at the start")
	for to_first: bool in [false, true]:
		board.call("rewind", to_first)
		look.call("Rewind by its key")
	board.call("request_tutorial", &"button")
	for step: int in 9:
		await _frames(1)
		look.call("the lesson")
		var next: Button = board.find_child("NextButton", true, false) as Button
		if next == null or not bool(board.call("is_tutorial_open")):
			break
		next.pressed.emit()
	board.call("close_dialog")
	_tap_what_stands(board)
	look.call("a tap on each cell that is taken")
	for press: int in 4:
		board.call("show_hint")
		look.call("a hint on the empty board")
	board.call("hide_hint")
	# A miss: one piece where it changes nothing. The board plans again.
	board.call("place_operator_at", _idle_cell(board, KIN), KIN, GameTypes.DIR_UP)
	look.call("a piece that helps nothing")
	board.call("start_pulse")
	look.call("the pulse of a miss")
	_walk_the_cells(board)
	look.call("the cells while the pulse runs")
	_tap(board, _idle_cell_of_pulse(board))
	look.call("a tap while the pulse runs")
	board.call("rewind", false)
	look.call("Rewind by its key while the pulse runs")
	board.call("request_tutorial", &"button")
	look.call("the lesson asked for while the pulse runs")
	board.call("skip_replay")
	look.call("the end of a miss")
	_walk_the_cells(board)
	look.call("the cells at the end of a miss")
	_run_time(board, 6.0)
	look.call("after a miss")
	board.call("restart_level")
	board.call("play_solution_step")
	look.call("the best board")
	_tap_what_stands(board)
	board.call("arm_operator", -1)
	_tap_what_stands(board)
	look.call("a tap on each cell that is taken, nothing in hand")
	board.call("show_hint")
	look.call("a hint on the best board")
	board.call("hide_hint")
	if _session(board).stock_remaining(KIN) > 0:
		board.call("place_operator_at", _idle_cell(board, KIN), KIN, GameTypes.DIR_UP)
		board.call("show_hint")
		look.call("a hint on a board with a piece too many")
		board.call("hide_hint")
	board.call("start_pulse")
	look.call("the pulse of a win")
	board.call("skip_replay")
	if _session(board).outcome != GameTypes.OUTCOME_WIN:
		_check(false, "level %d is won" % n)
	if n == 1 and I18n.language() == I18n.ENGLISH:
		_check(_line(board).replace(JoinedWords.NBSP, " ") == "NOTHING LOST", "level 1, a win with nothing lost: '%s'" % _line(board))
		_check(_said.has("Pulse finished. 1 particle collected, worth 2 in all. Nothing was lost."), "and spoken, with no time: %s" % str(_said))
	look.call("the end of a win")
	_walk_the_cells(board)
	look.call("the cells at the end of a win")
	board.call("request_tutorial", &"button")
	look.call("the lesson asked for at the end")
	await _free(board)


## The keyboard cursor on every cell once: a cell writes its texts again when
## the cursor comes to it.
func _walk_the_cells(board: Control) -> void:
	for pos: Vector2i in board.get("_cells"):
		(board.get("_cells")[pos] as Control).grab_focus()


## A cell with nothing on it, for a tap that a running pulse refuses.
func _idle_cell_of_pulse(board: Control) -> Vector2i:
	for pos: Vector2i in board.get("_cells"):
		if _session(board).grid.cell_kind(pos) == GameTypes.CellKind.EMPTY and _session(board).get_operator(pos) == null:
			return pos
	return NOWHERE


## A tap on every Emitter and Barrier, and on the Observers while no piece
## stands (then a tap sends nothing and says what comes first).
func _tap_what_stands(board: Control) -> void:
	for pos: Vector2i in board.get("_cells"):
		var kind: int = _session(board).grid.cell_kind(pos)
		if kind == GameTypes.CellKind.SOURCE or kind == GameTypes.CellKind.WALL or (kind == GameTypes.CellKind.COLLECTOR and _session(board).grid.operator_count() == 0):
			_tap(board, pos)


## Every text of `board` that is on show or spoken now, all three forms of the
## help sentence, and what was announced since the last look.
func _read_all(board: Control, word: RegEx, where: String, found: Dictionary[String, String]) -> void:
	var texts: PackedStringArray = _said.duplicate()
	_said.clear()
	texts.append_array([_line(board), str(board.get("_status_bare")), str(board.get("_status_tiny"))])
	for node: Node in board.find_children("*", "Control", true, false):
		var control: Control = node
		if not control.is_visible_in_tree():
			continue
		texts.append_array([control.tooltip_text, control.accessibility_name, control.accessibility_description])
		if control is Label:
			texts.append((control as Label).text)
		elif control is Button:
			texts.append((control as Button).text)
		elif control is RichTextLabel:
			texts.append((control as RichTextLabel).get_parsed_text())
	for text: String in texts:
		var plain: String = text.to_lower()
		for pulse: String in PULSE_WORDS.get(I18n.language(), PackedStringArray()):
			plain = plain.replace(pulse, "")
		if word.search(plain) != null and not found.has(text):
			found[text] = where


## True where one of `label`'s `lines` is a single short word (under half as
## long as the line before it, no sentence of its own) that could have had the
## last word of that line beside it.
func _leaves_a_lone_word(label: Label, lines: PackedStringArray) -> bool:
	var font: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	var wide: Callable = func(text: String) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for index: int in range(1, lines.size()):
		var alone: String = lines[index].strip_edges()
		var line: String = lines[index - 1].strip_edges()
		var before: PackedStringArray = line.split(" ")
		if alone.contains(" ") or before.size() < 3 or line.right(1) in [".", "?", "!"] or float(wide.call(alone)) * 2.0 >= float(wide.call(line)):
			continue
		if float(wide.call(before[-1] + " " + alone)) <= label.size.x - JoinedWords.SPARE:
			return true
	return false


## The lines of `label` as the web export breaks them: at every space, also
## at a no-break one (the line then ends with it).
func _web_lines(label: Label) -> PackedStringArray:
	var font: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	var out: PackedStringArray = PackedStringArray()
	for paragraph: String in label.text.split("\n"):
		var line: String = ""
		var word: String = ""
		for letter: String in paragraph + " ":
			word += letter
			if letter != " " and letter != JoinedWords.NBSP:
				continue
			if not line.is_empty() and font.get_string_size((line + word).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x:
				out.append(line)
				line = ""
			line += word
			word = ""
		out.append(line)
	return out


## [name, forms] of the lines the board can write on its level.
func _all_lines(board: Control) -> Array:
	var out: Array = []
	var stocked: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if _session(board).grid.stock_total(op_type) > 0:
			stocked.append(op_type)
	var pulse: bool = not bool(board.call("_pulse_hidden")) and bool(_hud(board).call("pulse_word_shown"))
	for op_type: int in stocked:
		for picked: bool in [false, true]:
			for placed: int in [0, 1]:
				var hand: PlanLines.Facts = _facts(board, pulse)
				hand.in_hand = op_type
				hand.picked = picked
				hand.placed = placed
				hand.left.assign(stocked)
				out.append(["in hand", PlanLines.plan(hand)])
		for dir: Vector2i in [GameTypes.DIR_RIGHT, GameTypes.DIR_UP]:
			var current: PlanLines.Facts = _facts(board, pulse)
			current.placed = 1
			current.current = op_type
			current.current_dir = dir
			out.append(["current", PlanLines.plan(current)])
			for what: StringName in [PlanLines.PLACED, PlanLines.TURNED, PlanLines.MOVED, PlanLines.REMOVED]:
				out.append([String(what), PlanLines.after(current, what, op_type, dir)])
		out.append(["no stock", PlanLines.no_stock(op_type)])
		out.append(["taken", PlanLines.taken(GameTypes.op_name(op_type))])
	for left: int in [0, 1, stocked.size()]:
		var none: PlanLines.Facts = _facts(board, pulse)
		none.placed = 1
		none.left.assign(stocked.slice(0, left))
		out.append(["none current", PlanLines.plan(none)])
		none.untouched = true
		out.append(["a later wave", PlanLines.plan(none)])
		for outlook: StringName in PlanLines.OUTLOOKS:
			var bad: PlanLines.Facts = _facts(board, pulse)
			bad.placed = 1
			bad.left.assign(stocked.slice(0, left))
			bad.outlook = outlook
			bad.got = 62
			bad.need = 64
			bad.percent = 70
			out.append(["none current, %s" % outlook, PlanLines.plan(bad)])
			if left > 0:
				bad.current = stocked[0]
				bad.current_dir = GameTypes.DIR_RIGHT
				out.append(["current, %s" % outlook, PlanLines.plan(bad)])
				for what: StringName in [PlanLines.PLACED, PlanLines.TURNED, PlanLines.MOVED]:
					out.append(["%s, %s" % [what, outlook], PlanLines.after(bad, what, stocked[0], GameTypes.DIR_RIGHT)])
	var empty: PlanLines.Facts = _facts(board, pulse)
	empty.left.assign(stocked)
	out.append(["empty", PlanLines.plan(empty)])
	for piece: String in [Names.EMITTER, Names.OBSERVER, Names.BARRIER]:
		out.append(["taken", PlanLines.taken(piece)])
	for count: int in [0, 1, 3]:
		out.append(["emitter", PlanLines.emitter(Names.PARTICLES[0], count)])
	out.append(["observer", PlanLines.observer("O2", Names.PARTICLES[1], 0, 14)])
	out.append(["this observer", PlanLines.observer(AttemptAnalysis.this_observer(), Names.PARTICLES[1], 0, 14)])
	out.append(["barrier", PlanLines.barrier()])
	for much: bool in [true, false]:
		out.append(["gauge end", PlanLines.gauge_end(much, 78)])
	out.append(["hold", PlanLines.keep_holding()])
	out.append(["drop", PlanLines.drop()])
	out.append(["rewound", PlanLines.rewound(empty, 2, 5)])
	for reason: StringName in [RewindStamina.REASON_NOT_PLANNING, RewindStamina.REASON_FIRST_WAVE, RewindStamina.REASON_NO_STAMINA]:
		out.append(["no rewind", RewindStamina.refusal_forms(reason)])
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		out.append(["not here", PlanLines.not_here(op_type)])
	out.append(["no piece", PlanLines.no_piece("")])
	out.append(["upright", board.call("_upright_forms")])
	# The ready line, as the board writes it on its last wave.
	out.append(["ready", PackedStringArray([board.call("_ready_line"), board.call("_ready_short", pulse), board.call("_ready_tiny", pulse)])])
	# Why a try was not won, and the last wave of one that was.
	var wide: Dictionary = {"zone_index": 1, "delivered": 10, "need": 14}
	var over: Dictionary = {"zone_index": 0, "delivered": 22, "need": 19}
	out.append(["lost", board.call("_incomplete_forms", {"turns_played": 1, "turns_total": 1, "zones": [wide, wide]})])
	out.append(["lost, one of two", board.call("_incomplete_forms", {"turns_played": 1, "turns_total": 2, "zones": [wide, over]})])
	out.append(["lost, one Observer", board.call("_incomplete_forms", {"turns_played": 1, "turns_total": 1, "zones": [wide]})])
	out.append(["lost, a combo", board.call("_incomplete_forms", {"turns_played": 1, "turns_total": 1, "missing_required_combos": [&"fragment_gather_resolve"]})])
	for line: String in [I18n.t("Watch the pulse."), I18n.t("Graphics set to Light."), I18n.t("Wave %d: +%s") % [5, I18n.group_digits(12345)], str(board.call("_place_first_line"))]:
		out.append(["one form", PackedStringArray([line, line, line])])
	if bool(board.call("_by_pieces")):
		for tag: String in ["", "O2", AttemptAnalysis.one_observer()]:
			out.append(["miss", PackedStringArray([PlanLines.miss_short(0, 2, tag), PlanLines.miss_short(0, 2, tag), PlanLines.miss_short(0, 2, tag)])])
			out.append(["miss", PackedStringArray([PlanLines.miss_short(5, 2, tag), PlanLines.miss_short(5, 2, tag), PlanLines.miss_short(5, 2, tag)])])
	return out


func _facts(board: Control, pulse: bool) -> PlanLines.Facts:
	var facts: PlanLines.Facts = PlanLines.Facts.new()
	facts.observers = _session(board).grid.collectors.size()
	facts.pulse = pulse
	return facts


# ----------------------------------------------------------------------------
# BANNER
# ----------------------------------------------------------------------------

func _banners() -> void:
	_section("the banner over the header, the end plate off the Observers")
	for window: Vector2 in SIZES:
		if _only_sizes.is_empty() or _only_sizes.has(_size_name(window)):
			await _test_banner_places(window)
	_settings.call("set_font_scale", 1.0)


## Every level at `window` at font scale 1.0, a level in four at 2.0, level 27
## among them: on the smallest phone held sideways its two missed Observers
## leave large letters no free band.
func _test_banner_places(window: Vector2) -> void:
	_played_save()
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		var banner: PackedStringArray = PackedStringArray()
		var plate: PackedStringArray = PackedStringArray()
		var gave_way: PackedStringArray = PackedStringArray()
		var small: PackedStringArray = PackedStringArray()
		var fades: PackedStringArray = PackedStringArray()
		var waves: int = 0
		var ends: int = 0
		for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
			if scale > 1.0 and n % 4 != 3:
				continue
			for win: bool in [true, false]:
				var board: Control = await _make(n, window)
				board.call("close_dialog")
				board.call("set_cascade_speed", 30.0)
				var guard: int = 0
				while not _session(board).is_finished and guard < 40:
					guard += 1
					if win:
						board.call("play_solution_step")
					board.call("start_pulse")
					board.call("skip_replay")
					if _session(board).is_finished:
						break
					waves += 1
					await _frames(1)
					var where: String = "level %d wave %d%s" % [n, guard, "" if win else " (lost)"]
					_look_at_banner(board, where, banner, small)
					if win and guard == 1:
						for parts: Array in [["Wave 3: +1,240", "Care: +50", "9 at most: 12 lost", "PERFECT WAVE"],
								["COMBO", "Fragment-Gather-Resolve", "x3", "+300"]]:
							board.call("_show_banner", PackedStringArray(parts), Color.WHITE, 2.6)
							await _frames(1)
							_look_at_banner(board, where + " '%s'" % parts[1], banner, small, false)
						_look_at_the_fade(board, where, fades)
				ends += 1
				await _frames(1)
				_look_at_plate(board, "level %d%s" % [n, "" if win else " (lost)"], plate, gave_way)
				await _free(board)
		var at: String = "%s font %.1f" % [_size_name(window), scale]
		_check(waves > 0 and banner.is_empty(), "%s: %d banners inside the window, on no cell, with no times%s" % [at, waves, _some(banner)])
		_check(small.is_empty(), "%s: no banner text under 12 px%s" % [at, _some(small)])
		_check(fades.is_empty(), "%s: a touch on the board ends the banner in %.1f s, then what it covered comes back%s" % [at, GameBoardScript.BANNER_FADE_SECONDS, _some(fades)])
		_check(plate.is_empty(), "%s: %d end plates inside the window, off the Observers that missed where a band is free%s" % [at, ends, _some(plate)])
		for line: String in gave_way:
			print("  note  %s: no free band, %s" % [at, line])
	_check_no_errors("at %s" % _size_name(window))


func _window_of(board: Control) -> Rect2:
	return (board.get_parent() as Control).get_global_rect()


## `real`: a banner the wave wrote; the longest there can be (invented here)
## may stand on a lost cross, which lies half in the grid.
func _look_at_banner(board: Control, where: String, problems: PackedStringArray, small: PackedStringArray, real: bool = true) -> void:
	var holder: Control = board.find_child("Banner", true, false) as Control
	var label: Label = board.get("_banner_label") as Label
	var rect: Rect2 = (board.get("_banner") as Control).get_global_rect()
	var grid: Rect2 = (board.get("_grid") as Control).get_global_rect()
	if not holder.visible:
		problems.append("%s: no banner" % where)
		return
	if not _window_of(board).grow(0.5).encloses(rect):
		problems.append("%s: %s leaves the window %s" % [where, rect, _window_of(board)])
	if rect.grow(-0.5).intersects(grid):
		problems.append("%s: %s covers cells of %s" % [where, rect, grid])
	# NO CUT LINE: all of a line or a button, or nothing of it.
	for part: BannerPlace.Part in board.call("_banner_over"):
		var line: Rect2 = (holder.get_parent() as Control).get_global_transform() * part.rect
		var seen: Rect2 = line.intersection(_window_of(board).grow(-BannerPlace.EDGE))
		if not seen.has_area() or not rect.grow(-0.5).intersects(line):
			continue
		if not real and part.weight == GameBoardScript.BANNER_OVER_CROSS and is_equal_approx(line.size.x, line.size.y):
			continue
		if part.weight <= 0.0:
			# A scroll bar may go on behind the plate, but no strip of it
			# stands along the plate's side.
			if line.position.x < rect.position.x - 0.5 or line.end.x > rect.end.x + 0.5:
				problems.append("%s: a strip of the scroll bar at %s looks out from under %s" % [where, line, rect])
		elif part.weight >= BannerPlace.BUTTON:
			problems.append("%s: %s covers the button at %s" % [where, rect, line])
		elif not rect.grow(1.0).encloses(seen):
			problems.append("%s: %s cuts the line at %s (missed %.1f)" % [where, rect, line, part.weight])
	# The number reads as it does beside the score: "+3,100".
	var points: int = absi(int((board.get("_replay_result") as RefCounted).get("score_gained")))
	if real and points >= 1000 and not label.text.contains(I18n.group_digits(points)):
		problems.append("%s: '%s' does not write the wave's points as the score does (%s)" % [where, label.text, I18n.group_digits(points)])
	if label.text.contains(":0") or label.text.contains("planning"):
		problems.append("%s: times in '%s'" % [where, label.text])
	if label.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
		small.append("%s: %d px" % [where, label.get_theme_font_size(&"font_size")])


## A touch on the board while the banner stands: its words and its rim go in
## one fade, on a ground that lets nothing through; what it covered comes back
## while the last of them goes (no empty box is left standing).
func _look_at_the_fade(board: Control, where: String, problems: PackedStringArray) -> void:
	var holder: Control = board.find_child("Banner", true, false) as Control
	var label: Label = board.get("_banner_label") as Label
	var plate: ChamferStyleBox = (board.get("_banner") as Control).get_theme_stylebox(&"panel") as ChamferStyleBox
	board.call("_process", 0.1)
	if not plate.bg_color.is_equal_approx(UiStyle.color(&"board.bg")) or plate.bg_color.a < 1.0 or holder.modulate.a < 1.0:
		problems.append("%s: the header shines through it while it stands (%s, %.2f)" % [where, plate.bg_color, holder.modulate.a])
	board.call("_pointer_press", _middle(board, _session(board).grid.sources[0].pos))
	board.call("_cancel_pointer")
	board.call("_process", 0.1)
	if not holder.visible or label.modulate.a <= 0.0 or label.modulate.a >= 1.0 or not is_equal_approx(plate.border_color.a, label.modulate.a):
		problems.append("%s: its words and its rim do not fade (%s, %.2f, %.2f)" % [where, holder.visible, label.modulate.a, plate.border_color.a])
	if holder.modulate.a < 1.0:
		problems.append("%s: the header shines through it while it fades (%.2f)" % [where, holder.modulate.a])
	_run_time(board, GameBoardScript.BANNER_FADE_SECONDS - 0.09)
	if holder.modulate.a > 0.65:
		problems.append("%s: an empty box stands there when its words are gone (%.2f)" % [where, holder.modulate.a])
	if label.modulate.a > 0.0 or plate.border_color.a > 0.0:
		problems.append("%s: its words are still there (%.2f, %.2f)" % [where, label.modulate.a, plate.border_color.a])
	if not holder.visible or holder.modulate.a <= 0.0 or holder.modulate.a >= 1.0:
		problems.append("%s: what it covered does not come back softly (%s, %.2f)" % [where, holder.visible, holder.modulate.a])
	_run_time(board, GameBoardScript.BANNER_FADE_SECONDS)
	if holder.visible:
		problems.append("%s: still there" % where)


## The end plate: inside the window. Where a plate of its size, or one with
## the least letters, finds a band free of the Observers that explain the end,
## of the header's lines and of the buttons, it stands on none of them; where
## one finds a band free of the Observers and the help sentence only, it
## stands on no Observer. At font scale 1.0 it meets no line and no button at
## all: where no band is free it stands on an Observer that explains nothing.
## `gave_way` takes the plates that had to cover one of these all the same.
func _look_at_plate(board: Control, where: String, problems: PackedStringArray, gave_way: PackedStringArray) -> void:
	var label: Label = board.find_child("FlashLabel", true, false) as Label
	if not (label.get_parent() as Control).visible:
		problems.append("%s: no end plate" % where)
		return
	var rect: Rect2 = label.get_global_rect()
	var window: Rect2 = _window_of(board)
	if not window.encloses(rect):
		problems.append("%s: %s leaves the window" % [where, rect])
	# Only a miss is explained by Observers: by the ones that missed.
	var observers: Array[Rect2] = []
	for zone: Dictionary in _session(board).zone_progress() if _session(board).outcome == GameTypes.OUTCOME_INCOMPLETE else []:
		if StringName(zone[&"state"]) != GameTypes.ZONE_EXACT:
			observers.append(_cell(board, _session(board).grid.collectors[int(zone[&"zone_index"])].pos).get_global_rect())
	# The letters of a line do not fill its box to the edge.
	var help: Array[Rect2] = [_label(board).get_global_rect().grow(-BannerPlace.TOUCH)]
	var lines: Array[Rect2] = []
	var to_screen: Transform2D = ((board.find_child("Banner", true, false) as Control).get_parent() as Control).get_global_transform()
	for part: BannerPlace.Part in board.call("_banner_over"):
		if part.weight > 0.0:
			lines.append((to_screen * part.rect).grow(-BannerPlace.TOUCH))
	var grid: Rect2 = (board.get("_grid") as Control).get_global_rect()
	var pad: Vector2 = label.get_theme_stylebox(&"normal").get_minimum_size()
	var width: float = BannerPlace.plate_width(_hud(board).call("layout_plan"), Rect2(Vector2.ZERO, window.size), grid.get_center().x - window.position.x)
	var letters: int = GameBoardScript._least_letters(GameBoardScript.FLASH_TEXT_BAND_PX, GameBoardScript.FLASH_TEXT_BAND_LARGE_PX)
	var sizes: Array[Vector2] = [rect.size, board.call("_flash_plate_size", UiStyle.font(UiStyle.WEIGHT_BOLD), letters, pad, width)]
	var clean: bool = false
	var clear: bool = false
	for plate_size: Vector2 in sizes:
		clean = clean or _finds_a_band(plate_size, window, grid, observers + help + lines)
		clear = clear or _finds_a_band(plate_size, window, grid, observers + help)
	var on_observers: int = _covered(rect, observers)
	if is_equal_approx(float(_settings.get("font_scale")), 1.0) and _covered(rect, help + lines) > 0:
		problems.append("%s: %s meets %d line(s) or button(s)" % [where, rect, _covered(rect, help + lines)])
	if clean and on_observers + _covered(rect, lines) > 0:
		problems.append("%s: %s covers %d Observer(s) and %d line(s) or button(s) though a band is free of all" % [where, rect, on_observers, _covered(rect, lines)])
	elif clear and on_observers > 0:
		problems.append("%s: %s covers %d Observer(s) though a band is free" % [where, rect, on_observers])
	elif on_observers + _covered(rect, help + lines) > 0:
		gave_way.append("%s covers %d of %d Observer(s) that missed and %d line(s) or button(s)" % [where, on_observers, observers.size(), _covered(rect, help + lines)])


func _covered(rect: Rect2, pieces: Array[Rect2]) -> int:
	var count: int = 0
	for piece: Rect2 in pieces:
		count += 1 if rect.grow(-0.5).intersects(piece) else 0
	return count


## Whether a plate of `plate_size`, in the middle over or under `grid`'s
## middle, finds a height in `window` where it meets none of `pieces`.
func _finds_a_band(plate_size: Vector2, window: Rect2, grid: Rect2, pieces: Array[Rect2]) -> bool:
	var free: Rect2 = window.grow(-BannerPlace.PLATE_EDGE)
	if plate_size.x > free.size.x:
		return false
	var x: float = clampf(floorf(grid.get_center().x - plate_size.x * 0.5), free.position.x, free.end.x - plate_size.x)
	var y: float = free.position.y
	while y + plate_size.y <= free.end.y:
		if _covered(Rect2(Vector2(x, y), plate_size).grow(0.5), pieces) == 0:
			return true
		y += 1.0
	return false
