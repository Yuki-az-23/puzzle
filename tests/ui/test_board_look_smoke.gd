extends SceneTree
## Headless smoke test of what is drawn on the board (phone audit
## 2026-12-22, rules F1 to F8 of docs/superpowers/specs/
## 2026-12-22-mobile-audit-design.md) on the real board: every level, at the
## window sizes of SIZES, with nothing placed and with the stored solution,
## in every wave.
##
##   godot --headless --path . --script res://tests/ui/test_board_look_smoke.gd
##   ... -- --sizes 402x679,752x290     only these window sizes
##   ... -- --levels 1,14,64            only these levels
##   ... -- --replay                    only the replays
##   ... -- --arrows                    only the arrows of the moves
## The smallest phone held sideways (TINY_SIZE) is looked at on TINY_LEVELS
## only.
##
## THE PLAN, per level and size, over all its waves (_plan_problems()):
##   crosses  every lost cross is whole inside the window (where the board
##            does not scroll as a page), off every visible part of the HUD
##            (the layout plan's rectangles), off what the cells draw, off the
##            operators, off the plates and off each other; and it stands ON
##            its stream: on the line's way or touching the side of its last
##            cell's line (_off_its_stream()), never in a corner. One that
##            stands on an Observer's ring lies on nothing the ring says.
##            No stream is lost without one (_without_cross())
##   lines    no line runs over a text, an orb or a ring of an Emitter or an
##            Observer, over a Barrier, or over a cross
##   lanes    where several types run the same way in one lane every type has
##            as many dashes as the others, two or more, and none lies under
##            a piece (_unseen_types())
##   plates   every count plate and cap note is whole on the board (a note:
##            in the window), at least 12 px high text, off the pieces, the
##            operators, the HUD and each other, and a note off the lines.
##            A note says whose it is: at its Kin's cell and nearer to it than
##            to anything else, or by a tail to it (_whose_note(), M4)
##   counts   an Emitter that sends something says how many: on its stream or
##            in its own cell
##   names    all Observers of a board carry their tag ("O2") or none does;
##            an Emitter's is never drawn
##   too many an Observer that gets more than its number has room for its
##            exclamation mark, from OVER_MARK_LEAST px cells up (33-48-4)
## The follow marks (F3) are held on the levels that show them
## (FOLLOW_LEVELS): on a fresh save the now frame stands and no line or
## cross enters its cell; round a cell that holds a piece it hides nothing
## behind it (_hidden_by_the_frame()). While the demo plays, and beside the still marks
## after it, no cross lies under a mark's edge (_crosses_on_marks(): level 1
## held sideways, where a strip of 9 px is left under the last row).
## THE MOVE ARROW (A07, _test_move_arrows()): on every level that shows the
## moves on a first visit, step by step as the player repeats them: the arrow
## of a move lies on nothing and is named by the help sentence, or there is no
## room for one and the sentence sends to the dashed ghost
## (tests/ui/move_arrows.gd).
## ONE OUTLINE A CELL (F4, _test_one_outline()): on level OUTLINE_LEVEL by
## real touches and by the keys: a tapped piece has its own line and no
## cursor ring; the cell of a piece just taken away has nothing left in it on
## a touch phone (fault 190); a finger on an Observer raises no red; the
## framed cell of the demo has the frame alone.
## A STREAM TURNED OUT OF THE BOARD (_test_turned_out()): in the first wave of
## every level a piece stands, one after the other, on every free cell at the
## board's edge that a stream comes through, and faces out: the first thing a
## finger does that turns a piece in the last row. The stream has its one whole
## cross in what room there is (9 px under a board held sideways), at the
## piece's tip and off the piece and the line round it.
## A LOOP (_test_loops()): on LOOP_LEVELS two pieces face each other on a
## stream, up to three cells apart, lying and standing, as a finger that tries
## things out soon has them. What goes round between them until the pulse ends
## has its cross on the loop's line or touching it, never in a corner; in the
## replay too, at the same place (_test_loop_replay()).
## LOST BESIDE A PICTURE (_test_beside_pictures()): on every level a piece one
## to five cells before each Emitter at the board's edge turns the stream back,
## so that it leaves the board through that Emitter: its cross stands before
## it, on the line (_leads_to()); two pieces face each other
## over each Emitter, or two of them; or side by side with Barriers on both
## sides; and a piece faces each Observer from every side: what a finger's taps
## soon come to. Every lost stream has its cross,
## seen whole: off the HUD (at 402x679 there are 1 to 4 px between the top row
## and the gauge) and off the pieces, or drawn over them, never on a sign or a
## number. In the pulse the particle stops at that cross and the grey one
## stands there (_test_turned_back_replay()).
## THE RING OF A TAPPED EMITTER (_test_ring_opens()): on RING_LEVELS, in both
## contrast modes, it opens where the Emitter says how many it sends.
## A PERFECT WAVE'S LIGHT (F7, _test_perfect_light()): on PERFECT_LEVELS the
## stored line is replayed frame by frame. The light lies on the grid's
## glass, under every Emitter, Observer, path, piece and particle; between
## two waves it comes up and is dark again before planning opens; it never
## rises or falls faster than LIGHT_EASE_MIN; a wave that is not perfect has
## none; after the last wave of a win it starts with the end; a skip lets it
## fade; under reduced motion there is none between two waves.
##
## WHAT A REPLAY SAYS (#174, #208, #211, #214, #215, _test_replay()): every
## level's stored line played frame by frame at the two phone sizes. In every
## frame:
##   numbers  a lead's number is on its bead at 12 px or more, or on the
##            plate of its line; a plate is whole on the board
##   words    "+20", "9 at most: 3 lost" and a combo's name are whole in the
##            window, at least 12 px high, off every number and picture of
##            the cells, off the HUD, off the banner and off each other
##            (also while they fade over the next plan)
##   losses   a lost particle's cross is whole in the window, off the HUD and
##            off what the cells draw, and no particle flies past it; an
##            Observer that turns one away shows it on the side it came from
##            alone, so its ring and number go on saying how full it is
## and an operator's outputs are whole over it, with their number, before
## they leave it.
##
## A check also fails when the engine logs an error. Exit code = number of
## failed checks (max 100). Progress and settings go to scratch files.

const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const GameBoard := preload("res://src/main/game_board.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const StreamPaths := preload("res://src/main/stream_paths.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const LevelArgs := preload("res://tests/level_args.gd")
const MoveArrows := preload("res://tests/ui/move_arrows.gd")
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
const Plate := preload("res://src/ui/look/plate.gd")

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_board_look_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_board_look_settings.cfg"
## A usual phone upright and sideways, a small one, the smallest upright and
## a computer's window.
const SIZES: Array[Vector2] = [
	Vector2(402.0, 679.0), Vector2(752.0, 290.0), Vector2(360.0, 640.0), Vector2(320.0, 460.0), Vector2(1280.0, 720.0),
]
## The smallest phone held sideways, on the levels with the smallest cells
## (15 to 20 px) and the readouts in a pane that scrolls.
const TINY_SIZE: Vector2 = Vector2(568.0, 270.0)
const TINY_LEVELS: Array[int] = [47, 51, 55, 57, 60, 61, 62, 63, 64]
const FOLLOW_LEVELS: Array[int] = [1, 11, 14, 19, 24, 29, 32, 41, 45, 57, 58]
const NO_CELL: Vector2i = Vector2i(-1, -1)
const WAVE_GUARD: int = 20
const OUTLINE_LEVEL: int = 6
## Levels on which two pieces face each other (A LOOP): all cell sizes.
const LOOP_LEVELS: Array[int] = [5, 6, 9, 19, 29, 45, 54]
## Levels looked at in this many waves, not the first alone (LOST BESIDE A
## PICTURE): streams through a silent Emitter, a loop over two of them.
const MORE_WAVES: Dictionary[int, int] = {35: 2, 40: 3, 42: 3, 47: 2, 55: 3, 58: 2, 61: 2}
## Some of those boards: level, wave, the pieces (type, cell, facing); on the
## last two the piece stands right beside its Emitter, and the very last is a
## first visit, with follow me's frame round that piece.
const TURNED_BACK: Array[Array] = [[47, 2, [[2, Vector2i(6, 2), Vector2i.UP]]], [61, 2, [[2, Vector2i(5, 5), Vector2i.UP]]],
	[1, 1, [[0, Vector2i(0, 1), Vector2i.UP]]], [12, 1, [[0, Vector2i(1, 1), Vector2i.UP]], true]]
## Levels on which every Emitter is tapped (THE RING OF A TAPPED EMITTER).
const RING_LEVELS: Array[int] = [5, 45, 60]
const PERFECT_LEVELS: Array[int] = [11, 19, 45, 57]
## The replays: at which of SIZES, and how long a frame is.
const REPLAY_SIZES: Array[Vector2] = [Vector2(402.0, 679.0), Vector2(752.0, 290.0)]
const REPLAY_FRAME: float = 1.0 / 30.0
const SAME_PLACE_LEVEL: int = 19
## A level whose stored line has an Observer turn a particle away.
const TURNED_AWAY_LEVEL: int = 54
## How far from its Kin a cap note may stand, in cells.
const NOTE_OFF_MOST: float = 1.3
## A note without a tail stands nearer to its own Kin than to anything else
## by this share of a cell at least.
const NOTE_NEARER: float = 0.12
## How far a cross's tips may reach under the line round the current piece, px.
const ON_THE_LINE: float = 2.0
## The least room between that line and the window's edge or the HUD, px, in
## which a cross stands (StreamPaths.CROSS_TIGHT, TIP_UNDER).
const TIP_ROOM: float = 6.0
## On cells of this size there may be no place for a cross before a sideways
## Emitter: a piece right before it, or the count on its stream, fills the bit
## of line there (_leads_to()).
const NO_PLACE_CELL: float = 24.0
## From this cell size up an Observer over its number has an exclamation mark
## (GridCell.OVER_LEAST: under it the number leaves no room).
const OVER_MARK_LEAST: float = 30.0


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
## How many Observers over their number the plans have shown.
var _overfed: int = 0
## How many cap notes had a tail to their Kin.
var _tails: int = 0
## How many crosses stood at the tip of a piece that faces out, and how many
## such tips had no room for one.
var _turned_out: int = 0
var _no_room: int = 0
## How many boards had a loop.
var _loops: int = 0
## How many boards lost a stream beside a picture (LOST BESIDE A PICTURE), by
## what was tried.
var _beside: Dictionary[String, int] = {}
var _saves: Node = null
var _settings: Node = null
var _real_save_path: String = ""
var _real_settings_path: String = ""


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	print("")
	print("=== Board look smoke test ===")
	_saves = root.get_node_or_null("SaveManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_saves != null and _settings != null, "autoloads are in the tree")
	if _saves == null or _settings == null:
		_finish()
		return
	_real_save_path = _saves.get("save_path")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	var levels: Array[int] = []
	var asked: PackedStringArray = _option("--levels")
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if asked.is_empty() or asked.has(str(n)):
			levels.append(n)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	if OS.get_cmdline_user_args().has("--arrows"):
		await _run_move_arrows(levels)
		KeyHints.touch_override = -1
		KeyHints.shared().reset()
		_finish()
		return
	if not OS.get_cmdline_user_args().has("--replay"):
		await _run_plans(levels)
	for window: Vector2 in _sizes(REPLAY_SIZES):
		_section("the replays at %dx%d" % [roundi(window.x), roundi(window.y)])
		_saves.call("reset_progress")
		_saves.call("mark_all_tutorials_seen")
		for n: int in levels:
			_saves.call("record_result", n, 100, 1)
			await _test_replay(n, window)
		_check_no_errors("in the replays")
	if _option("--sizes").is_empty():
		_section("the replays on the smallest cells at %dx%d" % [roundi(TINY_SIZE.x), roundi(TINY_SIZE.y)])
		for n: int in TINY_LEVELS:
			if levels.has(n):
				_saves.call("record_result", n, 100, 1)
				await _test_replay(n, TINY_SIZE)
		_check_no_errors("in the replays on the smallest cells")
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	_finish()


## Everything but the replays.
func _run_plans(levels: Array[int]) -> void:
	for window: Vector2 in _sizes():
		_section("the plan at %dx%d" % [roundi(window.x), roundi(window.y)])
		_saves.call("reset_progress")
		_saves.call("mark_all_tutorials_seen")
		for n: int in levels:
			# A finished try and a star: no follow marks (_test_follow()).
			_saves.call("record_result", n, 100, 1)
			await _test_plan(n, window)
		_check_no_errors("at %dx%d" % [roundi(window.x), roundi(window.y)])
	if _option("--sizes").is_empty():
		_section("the smallest cells at %dx%d" % [roundi(TINY_SIZE.x), roundi(TINY_SIZE.y)])
		for n: int in TINY_LEVELS:
			if levels.has(n):
				_saves.call("record_result", n, 100, 1)
				await _test_plan(n, TINY_SIZE)
		_check_no_errors("on the smallest cells")
	if _option("--levels").is_empty():
		_check(_overfed > 0, "the plans show Observers that get too many (%d)" % _overfed)
		_check(_tails > 0, "and cap notes with a tail (%d)" % _tails)
	for window: Vector2 in _sizes():
		_section("streams turned out of the board at %dx%d" % [roundi(window.x), roundi(window.y)])
		_saves.call("reset_progress")
		_saves.call("mark_all_tutorials_seen")
		for n: int in levels:
			_saves.call("record_result", n, 100, 1)
			await _test_turned_out(n, window)
		_check_no_errors("with the streams turned out")
	if _option("--levels").is_empty():
		_check(_turned_out > 0, "streams turned out of the board: %d crosses at a tip, %d tips with no room for one" % [_turned_out, _no_room])
	for window: Vector2 in _sizes():
		_section("two pieces that face each other at %dx%d" % [roundi(window.x), roundi(window.y)])
		for n: int in LOOP_LEVELS:
			if levels.has(n):
				_saves.call("record_result", n, 100, 1)
				await _test_loops(n, window)
		_check_no_errors("with the loops")
	if levels.has(LOOP_LEVELS[0]):
		await _test_loop_replay(LOOP_LEVELS[0], _sizes()[0])
		_check_no_errors("with a loop replayed")
	for window: Vector2 in _sizes():
		_section("streams lost beside a picture at %dx%d" % [roundi(window.x), roundi(window.y)])
		_saves.call("reset_progress")
		_saves.call("mark_all_tutorials_seen")
		for n: int in levels:
			_saves.call("record_result", n, 100, 1)
			await _test_beside_pictures(n, window)
		_check_no_errors("with the streams lost beside a picture")
	for board_of: Array in TURNED_BACK:
		if levels.has(board_of[0] as int):
			for window: Vector2 in _sizes(REPLAY_SIZES):
				await _test_turned_back_replay(board_of[0], board_of[1], board_of[2], window, board_of.size() > 3)
			_check_no_errors("with a stream turned back in the replay")
	if _option("--levels").is_empty():
		_check(_beside.size() == 4, "streams lost beside a picture: %s" % _beside)
	if _option("--levels").is_empty():
		_check(_loops > 0, "two pieces that face each other: %d loops" % _loops)
	_saves.call("reset_progress")
	for window: Vector2 in _sizes():
		_section("the now frame at %dx%d" % [roundi(window.x), roundi(window.y)])
		for n: int in FOLLOW_LEVELS:
			if levels.has(n):
				await _test_follow(n, window)
		_check_no_errors("with the frame")
	await _run_move_arrows(levels)
	if levels.has(OUTLINE_LEVEL):
		for window: Vector2 in _sizes():
			_section("one outline a cell at %dx%d" % [roundi(window.x), roundi(window.y)])
			await _test_one_outline(window)
			_check_no_errors("with the outlines")
	for window: Vector2 in _sizes():
		_section("the ring of a tapped Emitter at %dx%d" % [roundi(window.x), roundi(window.y)])
		for n: int in RING_LEVELS:
			if levels.has(n):
				await _test_ring_opens(n, window)
		_check_no_errors("with the ring")
	for n: int in PERFECT_LEVELS:
		if levels.has(n):
			_section("a perfect wave's light on level %d" % n)
			await _test_perfect_light(n, _sizes()[0])
			_check_no_errors("with the light")


func _run_move_arrows(levels: Array[int]) -> void:
	for window: Vector2 in _sizes():
		_section("the arrow of a move at %dx%d" % [roundi(window.x), roundi(window.y)])
		await _test_move_arrows(levels, window)
		_check_no_errors("with the arrows")


## The words after `flag` on the command line, split at the commas.
func _option(flag: String) -> PackedStringArray:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find(flag)
	return args[at + 1].split(",", false) if at >= 0 and at + 1 < args.size() else PackedStringArray()


func _sizes(usual: Array[Vector2] = SIZES) -> Array[Vector2]:
	var asked: PackedStringArray = _option("--sizes")
	if asked.is_empty():
		return usual
	var out: Array[Vector2] = []
	for word: String in asked:
		out.append(Vector2(float(word.get_slice("x", 0)), float(word.get_slice("x", 1))))
	return out


func _finish() -> void:
	if _saves != null and not _real_save_path.is_empty():
		_saves.call("reset_progress")
		_saves.call("flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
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


## A board of level `n` as Main lays it out for a window of `window` points
## on a touch phone (a computer's window: not touch).
func _make_board(n: int, window: Vector2) -> Control:
	KeyHints.touch_override = 1 if minf(window.x, window.y) < 600.0 else 0
	KeyHints.shared().reset()
	var form: StringName = UiStyle.form_for(window, UiStyle.FORM_LANDSCAPE, KeyHints.touch_override == 1)
	UiStyle.set_form(form)
	var frame: Control = Control.new()
	frame.size = Vector2(UiStyle.content_base_size(window, 1.0, form))
	root.add_child(frame)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": n})
	frame.add_child(board)
	await _frames(3)
	board.call("close_dialog")
	(board.get_node("WavePacer") as Node).set_process(false)
	await _frames(2)
	return board


func _free_board(board: Control) -> void:
	board.get_parent().queue_free()
	await _frames(2)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## Level `n` through every wave: nothing placed yet, then the stored line.
func _test_plan(n: int, window: Vector2) -> void:
	var board: Control = await _make_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var where: String = "level %d at %dx%d (cell %.0f)" % [n, roundi(window.x), roundi(window.y), float(board.get("_cell_size"))]
	var problems: PackedStringArray = _plan_problems(board, "wave 1, nothing placed")
	problems.append_array(_without_cross(board, "wave 1, nothing placed"))
	var wave: int = 0
	while not session.is_finished and wave < WAVE_GUARD:
		wave += 1
		if wave > 1:
			# As the wave opens: the pieces of the one before it.
			problems.append_array(_plan_problems(board, "wave %d opens" % wave))
			problems.append_array(_without_cross(board, "wave %d opens" % wave))
		board.call("play_solution_step")
		await _frames(1)
		problems.append_array(_plan_problems(board, "wave %d" % wave))
		problems.append_array(_without_cross(board, "wave %d" % wave))
		board.call("start_pulse")
		await _frames(1)
		board.call("skip_replay")
		await _frames(2)
	_check(session.is_finished, "%s: played to its end" % where)
	_check(problems.is_empty(), "%s: everything in its place%s" % [where, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.slice(0, 6))])
	await _free_board(board)


## The board's own parts in the path layer's coordinates.
func _plan_problems(board: Control, when: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var layer: Control = board.get("_path_layer") as Control
	var cell: float = float(board.get("_cell_size"))
	var cells: Dictionary = board.get("_cells") as Dictionary
	var session: GameSession = board.get("session") as GameSession
	var hud: Control = board.find_child("HUD", true, false) as Control
	var paged: bool = hud.get_parent() != board
	var to_layer: Transform2D = layer.get_global_transform().affine_inverse()
	var window: Rect2 = (to_layer * board.get_global_rect()).grow(0.5)
	var hud_rects: Dictionary = _hud_parts(hud, to_layer)
	var crosses: Array[Rect2] = board.call("lost_marks_now")
	var lines: Array[Dictionary] = board.call("stream_lines_now")
	var plates: Array[Dictionary] = board.call("stream_badges_now")
	var notes: Array[Dictionary] = board.call("cap_notes_now")
	# Those drawn over the pieces (LOST MARKS in the board's header).
	var over: Array[Rect2] = (board.call("_path_marks") as Dictionary).get(&"over", [] as Array[Rect2])
	# The operators' own shapes: a pill leaves the corners of its cell free.
	var operators: Array[Rect2] = []
	for pos: Vector2i in cells:
		if session.grid.has_operator(pos):
			operators.append(OperatorView.pill_box(Rect2(Vector2(pos) * cell, Vector2(cell, cell)), session.grid.get_operator(pos).dir))
	# Crosses.
	for i: int in crosses.size():
		var cross: Rect2 = crosses[i]
		if not paged and not window.encloses(cross):
			out.append("%s: cross %s leaves the window %s" % [when, cross, window])
		for id: Variant in hud_rects:
			if _cuts(cross, hud_rects[id] as Rect2):
				out.append("%s: cross %s on the HUD's %s" % [when, cross, id])
		for pill: Rect2 in operators:
			if over.has(cross):
				if _on_sign(board, cross):
					out.append("%s: cross %s on the sign of a piece" % [when, cross])
			elif _strokes_on(cross, pill) or _under_piece(cross, pill, cell):
				out.append("%s: cross %s lies under a piece" % [when, cross])
		for k: int in i:
			if _cuts(cross, crosses[k]):
				out.append("%s: two crosses on each other at %s" % [when, cross])
		for plate: Dictionary in plates:
			if _cuts(cross, plate[&"rect"] as Rect2):
				out.append("%s: cross %s on the plate %s" % [when, cross, plate[&"text"]])
		# One that reaches over a piece, and the least one, may have an
		# Emitter's arrow in between their arms: judged by what is drawn.
		var tight: bool = over.has(cross) or cross.size.x <= StreamPaths.CROSS_TIGHT * 2.0 + 0.01
		for part: Rect2 in (_strokes_of(cross) if tight else [cross] as Array[Rect2]):
			out.append_array(_on_cells(board, part, "%s: cross" % when, true, true, _on_ring(board, cross)))
		if _off_its_stream(board, cross):
			out.append("%s: cross %s stands off its stream" % [when, cross])
	# Lines.
	for line: Dictionary in lines:
		var ends: PackedVector2Array = line[&"ends"]
		var strip: Rect2 = Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(1.5)
		out.append_array(_on_cells(board, strip, "%s: line" % when, true))
		for cross: Rect2 in crosses:
			# Beside a mixed stream the cross touches the line's side.
			if _cuts(strip.grow(-0.25), cross):
				out.append("%s: line %s on a cross" % [when, ends])
	out.append_array(_unseen_types(board, when))
	# Plates and notes.
	var grid: Rect2 = Rect2(Vector2.ZERO, Vector2(board.get("_grid_size") as Vector2i) * cell)
	for i: int in plates.size():
		var plate: Rect2 = plates[i][&"rect"]
		if not grid.grow(0.5).encloses(plate):
			out.append("%s: plate %s leaves the board" % [when, plate])
		out.append_array(_on_cells(board, plate, "%s: plate %s" % [when, plates[i][&"text"]], false))
		for pill: Rect2 in operators:
			if _on_pill(plate, pill):
				out.append("%s: plate %s on a piece" % [when, plate])
		for k: int in i:
			if _cuts(plate, plates[k][&"rect"] as Rect2):
				out.append("%s: two plates on each other" % when)
	for note: Dictionary in notes:
		out.append_array(_whose_note(board, note, when, crosses, plates, lines, notes))
		var rect: Rect2 = note[&"rect"]
		var at: Vector2 = (Vector2(note[&"pos"] as Vector2i) + Vector2(0.5, 0.5)) * cell
		var off: float = at.distance_to(at.clamp(rect.position, rect.end)) / cell
		if off > NOTE_OFF_MOST or int(note[&"px"]) < UiStyle.MIN_TEXT_PX:
			out.append("%s: the note %s stands %.1f cells from its Kin, at %d px" % [when, note[&"text"], off, note[&"px"]])
		if not paged and not window.encloses(rect):
			out.append("%s: note leaves the window" % when)
		for id: Variant in hud_rects:
			if _cuts(rect, hud_rects[id] as Rect2):
				out.append("%s: note on the HUD's %s" % [when, id])
		out.append_array(_on_cells(board, rect, "%s: note" % when, false))
		for pill: Rect2 in operators:
			if _on_pill(rect, pill):
				out.append("%s: note on a piece" % when)
		for cross: Rect2 in crosses:
			if _cuts(rect, cross):
				out.append("%s: note on a cross" % when)
		for plate: Dictionary in plates:
			if _cuts(rect, plate[&"rect"] as Rect2):
				out.append("%s: note on a plate" % when)
		for line: Dictionary in lines:
			var ends: PackedVector2Array = line[&"ends"]
			if _cuts(rect, Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(1.5)):
				out.append("%s: note on a line" % when)
	# Counts.
	for entry: Dictionary in session.get_wave_preview():
		var pos: Vector2i = entry["pos"]
		var said: bool = false
		for plate: Dictionary in plates:
			said = said or int(plate["source"]) == int(entry.get("source_index", -1))
		for label: Dictionary in (cells[pos] as GridCell).drawn_labels():
			said = said or str(label[&"text"]) == "x%d" % int(entry["count"])
		if not said:
			out.append("%s: the Emitter at %s does not say x%d" % [when, pos, int(entry["count"])])
	# Too many: said by a mark, not by a number that is read as almost full.
	for pos: Vector2i in cells:
		var asker: GridCell = cells[pos]
		if asker.kind == GameTypes.CellKind.COLLECTOR and asker.shown_state() == GameTypes.ZONE_OVER:
			_overfed += 1
			if cell >= OVER_MARK_LEAST and not ((asker.call("_collector_layout", cell) as Dictionary)[&"over"] as Rect2).has_area():
				out.append("%s: %s at %s has no exclamation mark" % [when, asker.shown_count_text(), pos])
	# Names: every Observer has its tag or none has; no Emitter has one.
	var named: PackedStringArray = PackedStringArray()
	var bare: PackedStringArray = PackedStringArray()
	for pos: Vector2i in cells:
		var view: GridCell = cells[pos]
		if view.index_tag().is_empty() or not view.show_index:
			continue
		var has_tag: bool = false
		for label: Dictionary in view.drawn_labels():
			has_tag = has_tag or label[&"text"] == view.index_tag()
		if view.kind == GameTypes.CellKind.COLLECTOR:
			(named if has_tag else bare).append(view.index_tag())
		elif has_tag:
			out.append("%s: the Emitter at %s shows its tag" % [when, pos])
	if not named.is_empty() and not bare.is_empty():
		out.append("%s: a name on %s and none on %s" % [when, ", ".join(named), ", ".join(bare)])
	# A name only where two Observers ask for the same number.
	var asked: Array[int] = []
	for collector: LevelData.CollectorDef in session.grid.collectors:
		asked.append(collector.required)
	if not named.is_empty() and not GridCell.names_needed(asked):
		out.append("%s: a name on %s though each asks for a number of its own (%s)" % [when, ", ".join(named), asked])
	return out


## Whose the cap note `note` is (M4): it touches its Kin's cell and stands
## nearer to that Kin than to any other piece, Emitter or Observer, or a
## tail leads from its plate to the Kin, over nothing that says something.
func _whose_note(board: Control, note: Dictionary, when: String, crosses: Array[Rect2], plates: Array[Dictionary], lines: Array[Dictionary], notes: Array[Dictionary]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cell: float = float(board.get("_cell_size"))
	var session: GameSession = board.get("session") as GameSession
	var cells: Dictionary = board.get("_cells") as Dictionary
	var own: Vector2i = note[&"pos"]
	var rect: Rect2 = note[&"rect"]
	var tail: PackedVector2Array = note.get(&"tail", PackedVector2Array())
	var named: String = "%s: the note %s of the Kin at %s" % [when, note[&"text"], own]
	var pills: Dictionary[Vector2i, Rect2] = {}
	var nearest: float = INF
	var what: Vector2i = NO_CELL
	for pos: Vector2i in cells:
		var kind: int = (cells[pos] as GridCell).kind
		if session.grid.has_operator(pos):
			pills[pos] = OperatorView.pill_box(Rect2(Vector2(pos) * cell, Vector2(cell, cell)), session.grid.get_operator(pos).dir)
		elif kind != GameTypes.CellKind.SOURCE and kind != GameTypes.CellKind.COLLECTOR:
			continue
		if pos != own and _apart(rect, Rect2(Vector2(pos) * cell, Vector2(cell, cell)).grow(-cell * GridCell.GLASS_INSET)) < nearest:
			nearest = _apart(rect, Rect2(Vector2(pos) * cell, Vector2(cell, cell)).grow(-cell * GridCell.GLASS_INSET))
			what = pos
	_tails += 0 if tail.is_empty() else 1
	if tail.is_empty():
		var off: float = _apart(rect, Rect2(Vector2(own) * cell, Vector2(cell, cell)).grow(-cell * GridCell.GLASS_INSET))
		if off > maxf(cell * GridCell.GLASS_INSET, 2.0) + 0.5:
			out.append("%s has no tail and does not touch its cell (%.1f px off)" % [named, off])
		elif nearest < off + NOTE_NEARER * cell:
			out.append("%s has no tail and is as near to %s (%.1f px, %.1f)" % [named, what, off, nearest])
		return out
	var corner: float = Plate.corner_of(rect)
	var inside: Rect2 = rect.grow(-corner)
	if absf(tail[0].distance_to(tail[0].clamp(inside.position, inside.end)) - corner) > 1.0:
		out.append("%s: its tail starts off its plate" % named)
	# At the Kin itself, or at the edge of its cell where a follow mark stands
	# round it.
	var marked: bool = (board.call("_follow_keep_off") as Dictionary).has(own)
	var ends_at: Rect2 = Rect2(Vector2(own) * cell, Vector2(cell, cell)) if marked else pills.get(own, Rect2())
	if _apart(Rect2(tail[1], Vector2.ZERO), ends_at) > 1.5 or tail[0].distance_to(tail[1]) < 4.0:
		out.append("%s: its tail does not lead to the Kin" % named)
	var steps: int = maxi(1, ceili(tail[0].distance_to(tail[1])))
	for i: int in range(1, steps):
		var at: Rect2 = Rect2(tail[0].lerp(tail[1], float(i) / float(steps)), Vector2.ZERO).grow(0.75)
		var on: PackedStringArray = _on_cells(board, at, "tail", false)
		for pos: Vector2i in pills:
			if pos != own and _on_pill(at.grow(0.5), pills[pos]):
				on.append("tail on the piece %s" % pos)
		if crosses.any(at.intersects):
			on.append("tail on a cross")
		for other: Dictionary in plates + notes:
			if other != note and at.intersects(other[&"rect"] as Rect2):
				on.append("tail on the plate %s" % other[&"text"])
		for line: Dictionary in lines:
			var ends: PackedVector2Array = line[&"ends"]
			if at.intersects(Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(1.0)):
				on.append("tail on a line")
		if not on.is_empty():
			out.append("%s: %s" % [named, ", ".join(on)])
			break
	return out


## The space between two boxes, px (0: they touch).
static func _apart(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), 0.0), maxf(maxf(a.position.y - b.end.y, b.position.y - a.end.y), 0.0)).length()


## The lanes on which one of several types is hard to see (F5): each has as
## many dashes of every type, at least two where a cell of the smallest
## board's line shows, and none of them under a piece.
func _unseen_types(board: Control, when: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cell: float = float(board.get("_cell_size"))
	var session: GameSession = board.get("session") as GameSession
	var lanes: Array = (board.call("_path_marks") as Dictionary)[&"shared"]
	var drawn: int = 0
	for lane: Array in lanes:
		var dashes: Dictionary[int, int] = {}
		var length: float = (lane[0][&"ends"] as PackedVector2Array)[0].distance_to((lane[-1][&"ends"] as PackedVector2Array)[1])
		for bit: Dictionary in lane:
			var ends: PackedVector2Array = bit[&"ends"]
			var type: int = bit[&"type"]
			if not bool(bit[&"head"]):
				dashes[type] = dashes.get(type, 0) + 1
			var middle: Vector2 = (ends[0] + ends[1]) * 0.5
			var pos: Vector2i = Vector2i((middle / cell).floor())
			if session.grid.in_bounds(pos) and session.grid.has_operator(pos):
				var pill: Rect2 = OperatorView.pill_box(Rect2(Vector2(pos) * cell, Vector2(cell, cell)), session.grid.get_operator(pos).dir)
				if _on_pill(Rect2(middle, Vector2.ZERO), pill):
					out.append("%s: a dash at %s under a piece" % [when, middle])
		var counts: Array = dashes.values()
		drawn += 1
		if counts.size() < 2 or counts.min() != counts.max() or (length >= 22.0 and int(counts.min()) < 2):
			out.append("%s: a lane of %.0f px shows %s dashes by type" % [when, length, dashes])
	var mixed: bool = false
	for line: Dictionary in board.call("stream_lines_now") as Array[Dictionary]:
		mixed = mixed or (line[&"types"] as Array[int]).size() > 1
	if mixed and drawn == 0:
		out.append("%s: a line of several types is no shared lane" % when)
	return out


## Whether no lost stream leads to `cross` (_leads_to()).
func _off_its_stream(board: Control, cross: Rect2) -> bool:
	return not _lost_ends(board).any(func(end: Dictionary) -> bool: return _leads_to(board, end, cross))


## The streams that end in nothing and have no cross that says so.
func _without_cross(board: Control, when: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var crosses: Array[Rect2] = board.call("lost_marks_now")
	for end: Dictionary in _lost_ends(board):
		if not crosses.any(func(cross: Rect2) -> bool: return _leads_to(board, end, cross)):
			out.append("%s: the stream from %s to %s is lost and has no cross" % [when, end["from"], end["pos"]])
	return out


## Where streams are lost: the preview's ends with a way into their cell.
func _lost_ends(board: Control) -> Array[Dictionary]:
	return (board.get("_path_ends") as Array[Dictionary]).filter(func(end: Dictionary) -> bool: return end["kind"] == &"lost" and end["from"] != end["pos"])


## Whether the stream lost at `end` leads to `cross`: its middle is on the
## last cell's way (from the cell the particle was in to the one it is lost
## in), or it touches the side of that line. One that leaves the board through
## an Emitter ends before that Emitter, behind the count there: past it
## nothing leads to a cross. Only on cells of up to NO_PLACE_CELL px one may
## stand right behind it.
func _leads_to(board: Control, end: Dictionary, cross: Rect2) -> bool:
	var cell: float = float(board.get("_cell_size"))
	var session: GameSession = board.get("session") as GameSession
	var segments: Array[Dictionary] = board.get("_path_segments")
	var sides: Array[Vector2] = StreamPaths.lanes(segments)
	var from: Vector2i = end["from"]
	var pos: Vector2i = end["pos"]
	var into_emitter: bool = session.grid.cell_kind(pos) == GameTypes.CellKind.SOURCE
	if not session.grid.in_bounds(pos) and session.grid.cell_kind(from) == GameTypes.CellKind.SOURCE:
		if _leads_to(board, {"from": from * 2 - pos, "pos": from}, cross):
			return true
		if cell > NO_PLACE_CELL or StreamPaths.apart(cross, Rect2(Vector2(from) * cell, Vector2(cell, cell))) > 2.0:
			return false
	var lane: Vector2 = Vector2.ZERO
	for i: int in segments.size():
		if segments[i]["from"] == from and segments[i]["to"] == pos:
			lane = sides[i] * StreamPaths.lane_offset(cell)
	var way: Vector2 = Vector2(pos - from)
	var off: Vector2 = cross.get_center() - (Vector2(from) + Vector2(0.5, 0.5)) * cell - lane
	# Two pieces side by side, or one and an Emitter: in the notch between
	# their round ends, as near to the line as those let it; also on the far
	# side of the lane that comes back.
	var notch: bool = [from, pos].all(func(at: Vector2i) -> bool: return session.grid.has_operator(at) or session.grid.cell_kind(at) == GameTypes.CellKind.SOURCE)
	var side: float = off.dot(Vector2(-way.y, way.x))
	if lane != Vector2.ZERO and side < 0.0:
		side = maxf(-side - StreamPaths.lane_offset(cell) * 2.0, minf(-side, cross.size.x * 0.5))
	return absf(side) <= cross.size.x * 0.5 + (StreamPaths.TOUCH_PX + StreamPaths.LOOP_NUDGES[-1] + 0.1 if notch else 2.0) and off.dot(way) >= (-cell * 0.2 if into_emitter else 0.0) and off.dot(way) <= cell * 1.01


## The HUD's parts a mark must keep off, by the layout plan's ids, in the
## path layer's coordinates.
func _hud_parts(hud: Control, to_layer: Transform2D) -> Dictionary:
	var out: Dictionary = {}
	var plan: Dictionary = hud.call("layout_plan")
	for id: Variant in (plan.get(&"rects", {}) as Dictionary):
		if [&"levels", &"settings", &"flag", &"level_line", &"count_line", &"combo_line", &"help", &"gauge", &"pulse", &"key_line"].has(id):
			var rect: Rect2 = plan[&"rects"][id]
			out[id] = to_layer * Rect2(hud.global_position + rect.position, rect.size)
	# The bar beside the readouts where they scroll.
	var bar: Control = hud.find_child("ReadoutsBar", true, false) as Control
	if bar != null and bar.is_visible_in_tree():
		out[&"readouts' bar"] = to_layer * bar.get_global_rect()
	return out


## What `rect` lies on of what the cells draw: a text, an orb or a ring;
## `barriers`: a Barrier too, unless its middle is in the cell's (a particle
## that ends in a Barrier has its cross and its last dashes on it).
## `say_where` false leaves the box out of the words (a thing that moves).
## `ring`: the Observer whose ring it may stand on, off all that says.
func _on_cells(board: Control, rect: Rect2, what: String, barriers: bool, say_where: bool = true, ring: Vector2i = NO_CELL) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var mark: String = "%s %s" % [what, rect] if say_where else what
	var cell: float = float(board.get("_cell_size"))
	for key: Variant in (board.get("_cells") as Dictionary):
		var pos: Vector2i = key
		var view: GridCell = (board.get("_cells") as Dictionary)[pos]
		var frame: Rect2 = Rect2(Vector2(pos) * cell, Vector2(cell, cell))
		if view.kind == GameTypes.CellKind.EMPTY or not frame.grow(4.0).intersects(rect):
			continue
		if view.kind == GameTypes.CellKind.WALL:
			if not barriers and _cuts(rect, frame.grow(-cell * GridCell.GLASS_INSET)):
				out.append("%s on a Barrier" % mark)
			continue
		for label: Dictionary in view.drawn_labels():
			var text: Rect2 = label[&"rect"]
			if _cuts(rect, Rect2(frame.position + text.position, text.size)):
				out.append("%s on the text %s of %s" % [mark, label[&"text"], pos])
		if pos == ring:
			for word: Rect2 in view.ring_says():
				if _cuts(rect, Rect2(frame.position + word.position, word.size)):
					out.append("%s on what the ring of %s says" % [mark, pos])
		elif not view.clear_of(Rect2(rect.position - frame.position, rect.size), -0.5):
			out.append("%s on the picture of %s" % [mark, pos])
	return out


## The Observer on whose ring the lost cross in `cross` stands, on its disc
## (LOST MARKS in the board's header); NO_CELL for any other cross.
func _on_ring(board: Control, cross: Rect2) -> Vector2i:
	var cell: float = float(board.get("_cell_size"))
	for disc: Rect2 in (board.call("_path_marks") as Dictionary)[&"discs"] as Array[Rect2]:
		if disc.get_center().distance_to(cross.get_center()) < 0.5:
			for key: Variant in (board.get("_cells") as Dictionary):
				var pos: Vector2i = key
				var view: GridCell = (board.get("_cells") as Dictionary)[pos]
				var local: Rect2 = Rect2(cross.position - Vector2(pos) * cell, cross.size)
				if view.kind == GameTypes.CellKind.COLLECTOR and not view.clear_of(local, 0.0):
					return pos
	return NO_CELL


static func _cuts(a: Rect2, b: Rect2) -> bool:
	return a.grow(-0.5).intersects(b)


## Whether `box` lies on the capsule that fills `pill`: its middle line with
## round ends.
static func _on_pill(box: Rect2, pill: Rect2) -> bool:
	var radius: float = minf(pill.size.x, pill.size.y) * 0.5
	var line: Rect2 = pill.grow(-radius)
	var near: Vector2 = line.get_center().clamp(box.position, box.end)
	for i: int in 2:
		near = near.clamp(line.position, line.end).clamp(box.position, box.end)
	return near.distance_to(near.clamp(line.position, line.end)) < radius - 0.5


## How far `a` lies over `b`, px.
static func _depth(a: Rect2, b: Rect2) -> float:
	var both: Rect2 = a.intersection(b)
	return minf(both.size.x, both.size.y)


## The follow marks (F3) on a fresh save, wave by wave of the stored line: the
## demo plays, then the now frame stands on the first step's cell (a wave
## that needs no move has neither); no line and no cross lies on the framed
## cell, and none under the edge of a mark.
func _test_follow(n: int, window: Vector2) -> void:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	var board: Control = await _make_board(n, window)
	board.set_process(false)
	var session: GameSession = board.get("session") as GameSession
	var where: String = "level %d at %dx%d" % [n, roundi(window.x), roundi(window.y)]
	var holes: PackedStringArray = PackedStringArray()
	var under: PackedStringArray = PackedStringArray()
	var on: PackedStringArray = PackedStringArray()
	var problems: PackedStringArray = PackedStringArray()
	var lost: PackedStringArray = PackedStringArray()
	var hidden: PackedStringArray = PackedStringArray()
	var played: int = 0
	var framed: int = 0
	var wave: int = 0
	while not session.is_finished and wave < WAVE_GUARD:
		wave += 1
		var without: int = (board.call("lost_marks_now") as Array[Rect2]).size()
		var first: bool = true
		for i: int in 200:
			board.call("_process", 0.05)
			if board.call("follow_hold"):
				played += 1
				var crosses: int = (board.call("lost_marks_now") as Array[Rect2]).size()
				if first and crosses != without:
					lost.append("wave %d: %d of %d crosses" % [wave, crosses, without])
				first = false
				holes.append_array(_path_holes(board))
				under.append_array(_crosses_on_marks(board, wave))
		await _frames(1)
		under.append_array(_crosses_on_marks(board, wave))
		if wave == 1 and n == FOLLOW_LEVELS[0]:
			# "Lost" right beside "tap here" would read as "wrong" (r17_32-01).
			var crosses: Array[Rect2] = board.call("lost_marks_now")
			_check(crosses.is_empty(), "%s: no cross behind the frame on an empty cell that no line leads to %s" % [where, crosses])
		if board.call("follow_frame_cell") != NO_CELL:
			framed += 1
			on.append_array(_on_the_framed_cell(board, wave))
			hidden.append_array(_hidden_by_the_frame(board, wave))
			problems.append_array(_plan_problems(board, "wave %d" % wave))
		elif wave == 1:
			on.append("no now frame in wave 1")
		board.call("play_solution_step")
		board.call("start_pulse")
		await _frames(1)
		board.call("skip_replay")
		await _frames(2)
	_check(session.is_finished, "%s: followed to its end" % where)
	_check(played > 0 and holes.is_empty(), "%s: while the demo plays (%d moments) no path has a hole where nothing stands %s" % [where, played, holes.slice(0, 3)])
	_check(lost.is_empty(), "%s: a lost stream keeps its cross until the demo's mark shows %s" % [where, lost])
	_check(under.is_empty(), "%s: no cross lies under the edge of a mark (%d moments) %s" % [where, under.size(), under.slice(0, 3)])
	_check(framed > 0 and on.is_empty(), "%s: nothing runs through the framed cell (%d waves) %s" % [where, framed, on.slice(0, 4)])
	_check(hidden.is_empty(), "%s: a frame round a piece hides nothing behind it %s" % [where, hidden.slice(0, 4)])
	_check(problems.is_empty(), "%s: everything in its place %s" % [where, "; ".join(problems.slice(0, 6))])
	await _free_board(board)


## THE MOVE ARROW on every level that shows the moves on a first visit, each
## step of each wave as it comes up.
func _test_move_arrows(levels: Array[int], window: Vector2) -> void:
	var problems: PackedStringArray = PackedStringArray()
	var bare: PackedStringArray = PackedStringArray()
	var moves: int = 0
	var shown: int = 0
	for n: int in levels:
		_saves.call("reset_progress")
		_saves.call("mark_all_tutorials_seen")
		var level: LevelData = LevelData.load_from_file(LevelArgs.level_path(n))
		if not TutorialPolicy.follow_first_visit(n, 0, 0, level.has_solution, not level.cue.is_empty()):
			continue
		shown += 1
		var board: Control = await _make_board(n, window)
		board.set_process(false)
		var session: GameSession = board.get("session") as GameSession
		var wave: int = 0
		while not session.is_finished and wave < WAVE_GUARD:
			wave += 1
			for i: int in 200:
				board.call("_process", 0.05)
			await _frames(1)
			for i: int in WAVE_GUARD:
				var step: Dictionary = board.call("_follow_next_step")
				if step.is_empty():
					break
				if step["kind"] == FollowPlan.KIND_MOVE:
					moves += 1
					var where: String = "level %d wave %d" % [n, wave]
					if (board.call("move_arrow_at", step["from"], step["pos"]) as PackedVector2Array).is_empty():
						bare.append(where)
					for problem: String in MoveArrows.problems(board, step["from"], step["pos"], step["dir"]):
						problems.append("%s: %s" % [where, problem])
				if not MoveArrows.play(board, step):
					problems.append("level %d wave %d: the step %s was refused" % [n, wave, step])
					break
				board.call("_process", 0.05)
				await _frames(2)
			board.call("start_pulse")
			await _frames(1)
			board.call("skip_replay")
			await _frames(2)
		if not session.is_finished:
			problems.append("level %d was not played to its end" % n)
		await _free_board(board)
	if moves == 0:
		_check(levels.size() < GameTypes.LEVEL_COUNT, "%dx%d: no move among the levels asked for" % [roundi(window.x), roundi(window.y)])
		return
	print("          no room for an arrow: %s" % ["nowhere" if bare.is_empty() else ", ".join(bare)])
	_check(problems.is_empty(), "%dx%d: the arrows of %d moves on %d levels lie on nothing%s" % [roundi(window.x), roundi(window.y), moves, shown, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.slice(0, 8))])


## The lines and crosses on the glass of the framed cell, and a small cross
## behind it.
func _on_the_framed_cell(board: Control, wave: int) -> PackedStringArray:
	var framed: Vector2i = board.call("follow_frame_cell")
	var cell: float = float(board.get("_cell_size"))
	var inside: Rect2 = Rect2(Vector2(framed) * cell, Vector2(cell, cell)).grow(-cell * GridCell.GLASS_INSET)
	var on: PackedStringArray = PackedStringArray()
	for line: Dictionary in board.call("stream_lines_now") as Array[Dictionary]:
		var ends: PackedVector2Array = line[&"ends"]
		if inside.intersects(Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(1.0)):
			on.append("wave %d: line %s" % [wave, ends])
	var usual: float = float(board.call("lost_mark_reach")) * 2.0
	for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
		if inside.intersects(cross):
			on.append("wave %d: cross %s" % [wave, cross])
		elif cross.size.x < usual - 0.1 and wave == 1 and _in_line(cross.get_center() / cell, framed):
			on.append("wave %d: a small cross of %.0f px behind the frame" % [wave, cross.size.x])
	return on


## What the now frame hides behind the PIECE it stands round (level 45's
## second wave: the stream from the framed Echo down to the Observer, and its
## cross): the streams that leave that piece go on in the next cell, and one
## that is lost has its cross.
func _hidden_by_the_frame(board: Control, wave: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var framed: Vector2i = board.call("follow_frame_cell")
	var session: GameSession = board.get("session") as GameSession
	if not session.grid.has_operator(framed):
		return out
	var cell: float = float(board.get("_cell_size"))
	var ways: Dictionary[Vector4i, bool] = {}
	for segment: Dictionary in board.get("_path_segments") as Array:
		var from: Vector2i = segment["from"]
		var to: Vector2i = segment["to"]
		ways[Vector4i(from.x, from.y, to.x, to.y)] = true
		var next: GridCell = (board.get("_cells") as Dictionary).get(to)
		# Beside an Observer, a piece or a ghost there is no room for a line.
		if from != framed or next == null or next.kind != GameTypes.CellKind.EMPTY or session.grid.has_operator(to) or (board.call("_follow_open_cells") as Dictionary).has(to):
			continue
		# A point near the end of the way to the next cell, where nothing of
		# the frame is.
		var spot: Rect2 = Rect2((Vector2(from).lerp(Vector2(to), 0.62) + Vector2(0.5, 0.5)) * cell, Vector2.ZERO).grow(cell * 0.2)
		var seen: bool = false
		for line: Dictionary in board.call("stream_lines_now") as Array[Dictionary]:
			var ends: PackedVector2Array = line[&"ends"]
			seen = seen or spot.intersects(Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(0.5))
		if not seen:
			out.append("wave %d: no line from %s to %s" % [wave, from, to])
	for end: Dictionary in board.get("_path_ends") as Array:
		if end["kind"] != &"lost":
			continue
		var at: Vector2i = end["pos"]
		var step: Vector2i = at - (end.get("from", at) as Vector2i)
		var back: Vector2i = at - step
		while step != Vector2i.ZERO and back != framed and not session.grid.has_operator(back) and ways.has(Vector4i(back.x - step.x, back.y - step.y, back.x, back.y)):
			back -= step
		if step == Vector2i.ZERO or back != framed:
			continue
		var crossed: bool = false
		for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
			crossed = crossed or cross.get_center().distance_to((Vector2(at) + Vector2(0.5, 0.5)) * cell) < cell * 1.3
		if not crossed:
			out.append("wave %d: no cross at %s" % [wave, at])
	return out


## The bare cells in which a path stops short while the follow-me demo plays:
## no piece in it, and no ghost of a step that has been played or is playing.
func _path_holes(board: Control) -> PackedStringArray:
	var pose: Dictionary = board.call("follow_pose")
	var steps: Array = board.call("follow_steps_now")
	var shown: Dictionary[Vector2i, bool] = {}
	for i: int in int(pose.get("done_steps", 0)):
		shown[steps[i]["pos"] as Vector2i] = true
	var ghost: Dictionary = pose.get("ghost", {})
	if not ghost.is_empty():
		shown[Vector2i((ghost["at"] as Vector2).round())] = true
	var cell: float = float(board.get("_cell_size"))
	var cells: Dictionary = board.get("_cells")
	var session: GameSession = board.get("session") as GameSession
	var reached: Dictionary[Vector2i, bool] = {}
	for line: Dictionary in board.call("stream_lines_now") as Array[Dictionary]:
		var ends: PackedVector2Array = line[&"ends"]
		for key: Variant in cells:
			var pos: Vector2i = key
			var middle: Rect2 = Rect2((Vector2(pos) + Vector2(0.5, 0.5)) * cell, Vector2.ZERO).grow(cell * 0.2)
			if middle.intersects(Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(0.5)):
				reached[pos] = true
	var out: PackedStringArray = PackedStringArray()
	for segment: Dictionary in board.get("_path_segments") as Array:
		var pos: Vector2i = segment["from"]
		var view: GridCell = cells.get(pos)
		if view == null or view.kind != GameTypes.CellKind.EMPTY or session.grid.has_operator(pos) or shown.has(pos) or reached.has(pos):
			continue
		out.append("%s after %.2f s" % [pos, float(board.get("_follow_time"))])
	return out


## The crosses that lie on a follow mark's cell, whose dashed edge (or the now
## frame) is drawn all round it in the gutter outside the glass: of a step
## played, of the one playing as soon as it shows, and of the still marks. A
## cell that holds a piece has no such edge.
func _crosses_on_marks(board: Control, wave: int) -> PackedStringArray:
	var marked: Array[Vector2i] = []
	var pose: Dictionary = board.call("follow_pose")
	if pose.is_empty():
		for mark: Dictionary in board.call("follow_marks_now") as Array[Dictionary]:
			if StringName(mark["state"]) == FollowPlan.STATE_EMPTY and int(mark.get("waits", -1)) < 0:
				marked.append(mark["pos"] as Vector2i)
	else:
		var steps: Array = board.call("follow_steps_now")
		for i: int in int(pose.get("done_steps", 0)):
			if StringName(steps[i]["kind"]) != FollowPlan.KIND_REMOVE:
				marked.append(steps[i]["pos"] as Vector2i)
		var ghost: Dictionary = pose.get("ghost", {})
		var playing: int = int(pose.get("done_steps", 0))
		if playing < steps.size() and StringName(steps[playing]["kind"]) != FollowPlan.KIND_REMOVE and not ghost.is_empty():
			marked.append(steps[playing]["pos"] as Vector2i)
	var cell: float = float(board.get("_cell_size"))
	var session: GameSession = board.get("session") as GameSession
	var out: PackedStringArray = PackedStringArray()
	for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
		for pos: Vector2i in marked:
			if session.grid.has_operator(pos):
				continue
			var over: Rect2 = cross.intersection(Rect2(Vector2(pos) * cell, Vector2(cell, cell)).grow(-1.0))
			if over.has_area():
				out.append("wave %d: %.1f px of a cross of %.0f px on %s after %.2f s" % [wave, minf(over.size.x, over.size.y), cross.size.x, pos, float(board.get("_follow_time"))])
	return out


## Whether a point (in cells) lies in the row or the column of `cell`.
static func _in_line(at: Vector2, cell: Vector2i) -> bool:
	return floori(at.x) == cell.x or floori(at.y) == cell.y


# ----------------------------------------------------------------------------
# One outline a cell (F4)
# ----------------------------------------------------------------------------

## A finger on the middle of `cell`, pressed or lifted.
func _touch(board: Control, cell: Vector2i, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 0
	event.pressed = pressed
	event.position = (Vector2(cell) + Vector2(0.5, 0.5)) * float(board.get("_cell_size"))
	board.call("_on_grid_gui_input", event)


func _tap(board: Control, cell: Vector2i, times: int = 1) -> void:
	for i: int in times:
		_touch(board, cell, true)
		_touch(board, cell, false)
	board.call("_process", 1.0 / 60.0)


## The outlines the board draws now, read from what draws them (the frame's
## cell, each view's `selected`, the ring's cell): {cell: "piece"}, or
## "frame+piece" where a cell had two.
func _outlines(board: Control) -> Dictionary:
	var out: Dictionary = {}
	var ring: Vector2i = board.call("_cursor_ring_cell", board.call("_focused_cell"))
	var frame: Vector2i = board.call("follow_frame_cell")
	var views: Dictionary = board.get("_op_views")
	for key: Variant in (board.get("_cells") as Dictionary):
		var pos: Vector2i = key
		var drawn: PackedStringArray = PackedStringArray()
		if pos == frame:
			drawn.append("frame")
		if views.has(pos) and bool((views[pos] as Control).get("selected")):
			drawn.append("piece")
		if pos == ring:
			drawn.append("cursor")
		if not drawn.is_empty():
			out[pos] = "+".join(drawn)
	return out


## Free cells of the board: empty, no operator, the first `count`.
func _free_cells(board: Control, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var session: GameSession = board.get("session") as GameSession
	for key: Variant in (board.get("_cells") as Dictionary):
		if session.grid.is_free(key) and out.size() < count:
			out.append(key)
	return out


func _test_one_outline(window: Vector2) -> void:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	_saves.call("record_result", OUTLINE_LEVEL, 100, 1)
	var board: Control = await _make_board(OUTLINE_LEVEL, window)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	var session: GameSession = board.get("session") as GameSession
	var free: Array[Vector2i] = _free_cells(board, 3)
	var first: Vector2i = free[0]
	var second: Vector2i = free[1]
	_check(_outlines(board).is_empty(), "touch, nothing pressed: no outline at all (%s)" % _outlines(board))
	# While the finger is down the ghost is under it; lifted, the piece stands.
	_touch(board, first, true)
	_check((board.call("placement_ghost_now") as Dictionary).get("cell", NO_CELL) == first, "touch: the ghost is under the finger")
	_touch(board, first, false)
	board.call("_process", 1.0 / 60.0)
	_check(session.get_operator(first) != null and _outlines(board) == {first: "piece"}, "touch: the placed piece has its own line and no ring (%s)" % _outlines(board))
	_tap(board, first)
	_check(_outlines(board) == {first: "piece"}, "touch: turned, the same (%s)" % _outlines(board))
	# Down, left, up, and the tap that takes it away.
	_tap(board, first, 3)
	_check(session.get_operator(first) == null, "touch: the tap after up took it away")
	_check(_outlines(board).is_empty() and (board.call("placement_ghost_now") as Dictionary).is_empty(),
		"touch: the emptied cell has no ghost and no outline (%s, %s)" % [_outlines(board), board.call("placement_ghost_now")])
	# Fault 190: held away while another piece stands.
	_tap(board, first)
	_tap(board, second)
	_check(session.get_operator(first) != null and session.get_operator(second) != null, "two pieces stand")
	_touch(board, first, true)
	board.call("_process", 0.3)
	_check(float(board.call("hold_ring_progress")) > 0.0 and not _outlines(board).has(first), "touch: the hold ring is on the held piece, no other outline (%s)" % _outlines(board))
	board.call("_process", 0.3)
	_touch(board, first, false)
	board.call("_process", 1.0 / 60.0)
	_check(session.get_operator(first) == null, "touch: held away")
	_check((board.call("placement_ghost_now") as Dictionary).is_empty() and not _outlines(board).has(first), "touch: nothing stays in the emptied cell (%s)" % _outlines(board))
	# A finger on the Observer (it pulses on release): no ghost, no red.
	var observer: Vector2i = session.grid.collectors[0].pos
	_touch(board, observer, true)
	_check((board.call("placement_ghost_now") as Dictionary).is_empty() and not _outlines(board).has(observer), "touch: a finger on the Observer raises no edge")
	board.call("_cancel_pointer")
	board.set("_hover", NO_CELL)
	# An Emitter tapped to hear about it: the ring says which.
	var emitter: Vector2i = session.grid.sources[0].pos
	_tap(board, emitter)
	_check(_outlines(board) == {emitter: "cursor", second: "piece"}, "touch: a tapped Emitter has the ring (%s)" % _outlines(board))
	# With keys: the cursor on the piece shows as the piece's line in the
	# focus colour; elsewhere as its ring.
	KeyHints.touch_override = 0
	KeyHints.shared().reset()
	board.set("_selected", second)
	board.set("_cursor", second)
	board.call("_focus_cursor")
	board.call("_process", 1.0 / 60.0)
	var view: Control = (board.get("_op_views") as Dictionary)[second]
	_check(_outlines(board) == {second: "piece"} and is_equal_approx(float(view.get("focus_width")), float(board.call("cursor_ring_width"))),
		"keys: the cursor on the current piece is that piece's line (%s, %.1f px)" % [_outlines(board), float(view.get("focus_width"))])
	_check(board.call("_cursor_halo_on", second) == second, "keys: and its halo stays")
	board.set("_cursor", first)
	board.call("_focus_cursor")
	board.call("_process", 1.0 / 60.0)
	# THE KEYS' PIECE: there R and X act on nothing, so no piece wears the line.
	_check(_outlines(board) == {first: "cursor"} and float(view.get("focus_width")) == 0.0,
		"keys: the cursor on a free cell has its ring, and no piece the line of the one the keys act on (%s)" % _outlines(board))
	_check((board.call("placement_ghost_now") as Dictionary).get("cell", NO_CELL) == first, "keys: the ghost is on the cursor's free cell")
	board.set("_cursor", observer)
	board.call("_focus_cursor")
	_check((board.call("placement_ghost_now") as Dictionary).is_empty(), "keys: none on an Observer")
	await _free_board(board)
	# A stream's count makes room for the piece under the keyboard cursor
	# (level 2 opened with "x3" over the arrow of that piece), where the stream
	# has another place for it.
	board = await _make_board(2, window)
	KeyHints.touch_override = 0
	KeyHints.shared().reset()
	for x: int in 4:
		var at: Vector2i = Vector2i(x, 1)
		if board.get("session").grid.has_operator(at) or not (board.get("_cells") as Dictionary).has(at):
			continue
		board.set("_cursor", at)
		board.call("_focus_cursor")
		board.call("_process", 1.0 / 60.0)
		var plates: Array = board.call("stream_badges_now")
		_check(plates.size() == 1, "keys: level 2 keeps its count with the cursor on %s (%d)" % [at, plates.size()])
		if (board.call("placement_ghost_now") as Dictionary).get("cell", NO_CELL) == at and not plates.is_empty():
			var cell_px: float = float(board.get("_cell_size"))
			var ghost: Rect2 = Rect2(Vector2(at) * cell_px, Vector2(cell_px, cell_px))
			_check(at.x == 2 or not (plates[0][&"rect"] as Rect2).intersects(ghost.grow(-1.0)), "keys: and the count is off the piece under the cursor on %s (%s)" % [at, plates[0][&"rect"]])
	await _free_board(board)
	# The demo's framed cell, with keys and the cursor on it.
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	board = await _make_board(1, window)
	KeyHints.touch_override = 0
	KeyHints.shared().reset()
	board.set_process(false)
	for i: int in 200:
		board.call("_process", 0.05)
	var framed: Vector2i = board.call("follow_frame_cell")
	board.set("_cursor", framed)
	board.call("_focus_cursor")
	board.call("_process", 1.0 / 60.0)
	_check(framed != NO_CELL and _outlines(board) == {framed: "frame"}, "the framed cell has the frame alone, cursor or not (%s)" % _outlines(board))
	_check((board.call("placement_ghost_now") as Dictionary).is_empty(), "and the guide's ghost, not the board's")
	board.call("place_operator_at", framed)
	board.call("_process", 1.0 / 60.0)
	if board.call("follow_frame_cell") == framed:
		_check(_outlines(board) == {framed: "frame"}, "a framed piece to turn: the frame alone (%s)" % _outlines(board))
	await _free_board(board)


## A STREAM TURNED OUT OF THE BOARD (header) on level `n`.
func _test_turned_out(n: int, window: Vector2) -> void:
	var board: Control = await _make_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var cell: float = float(board.get("_cell_size"))
	var type: int = _first_type(session, 1)
	# Where the first wave's streams come through, and which way.
	var ways: Dictionary[Vector2i, Array] = {}
	for bit: Dictionary in board.get("_path_segments") as Array[Dictionary]:
		var to: Vector2i = bit["to"]
		if session.grid.in_bounds(to) and session.placement_code(type, to) == &"":
			ways.get_or_add(to, []).append(to - (bit["from"] as Vector2i))
	var problems: PackedStringArray = PackedStringArray()
	for pos: Vector2i in ways:
		for out: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			if session.grid.in_bounds(pos + out) or ways[pos].has(-out):
				continue
			if not board.call("place_operator_at", pos, type, out):
				problems.append("no piece at %s" % pos)
				continue
			await _frames(1)
			var when: String = "a piece at %s facing %s" % [pos, out]
			var crosses: Array[Rect2] = board.call("lost_marks_now")
			var pill: Rect2 = OperatorView.pill_box(Rect2(Vector2(pos) * cell, Vector2(cell, cell)), out)
			var edge: Vector2 = (Vector2(pos) + Vector2(0.5, 0.5) + Vector2(out) * 0.5) * cell
			var here: Array[Rect2] = crosses.filter(func(at: Rect2) -> bool: return at.get_center().distance_to(edge) < cell * 0.6 + at.size.x)
			# A Tide may use the particle up: then nothing is lost there.
			var lost: bool = (board.get("_path_ends") as Array[Dictionary]).any(func(end: Dictionary) -> bool: return end["kind"] == &"lost" and end["pos"] == pos + out)
			var far: float = StreamPaths.room_past(edge, Vector2(out), board.call("_lost_mark_room"), board.call("_hud_rects"))
			var space: float = far + cell * (1.0 - OperatorView.PILL_LENGTH) * 0.5 - OperatorView.edge_width(cell, true) * 0.5
			if lost and here.is_empty():
				_no_room += 1
				if space >= TIP_ROOM:
					problems.append("%s: its stream has no cross, with %.1f px of room" % [when, space])
			for cross: Rect2 in here:
				_turned_out += 1
				var least: float = StreamPaths.CROSS_LEAST if far >= StreamPaths.CROSS_LEAST * 2.0 else StreamPaths.CROSS_TIGHT
				if cross.size.x * 0.5 < least - 0.01:
					problems.append("%s: a cross of %.1f px in %.1f px of room" % [when, cross.size.x, far])
				if not _over_pieces(board).has(cross) and _under_piece(cross, pill, cell):
					problems.append("%s: its cross %s (%.1f px past the edge) lies under the piece" % [when, cross.size, (cross.get_center() - edge).dot(Vector2(out))])
			problems.append_array(_plan_problems(board, when))
			board.call("remove_operator_at", pos)
	_check(problems.is_empty(), "level %d at %dx%d (cell %.0f): streams turned out of the board have their crosses%s" % [n, roundi(window.x), roundi(window.y), cell, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.slice(0, 4))])
	await _free_board(board)


## The first type of piece of which `count` are left; -1 when there is none.
static func _first_type(session: GameSession, count: int) -> int:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.stock_remaining(op_type) >= count:
			return op_type
	return -1


## Whether one of the two strokes of `cross` runs over the piece in `pill`,
## whose round tip may reach in between two of its arms.
static func _strokes_on(cross: Rect2, pill: Rect2) -> bool:
	for i: int in 21:
		var along: float = lerpf(-0.5, 0.5, i / 20.0)
		for turn: float in [1.0, -1.0]:
			if _on_pill(StreamPaths.box(cross.get_center() + Vector2(along, along * turn) * cross.size.x * 0.9, cross.size.x * 0.05), pill):
				return true
	return false


## The two strokes of `cross`, as boxes as wide as their line.
static func _strokes_of(cross: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i: int in 9:
		var along: float = lerpf(-1.0, 1.0, i / 8.0) * (cross.size.x * 0.5 - 1.0)
		out.append(Rect2(cross.get_center() + Vector2(along, along), Vector2.ZERO).grow(1.0))
		out.append(Rect2(cross.get_center() + Vector2(along, -along), Vector2.ZERO).grow(1.0))
	return out


## The crosses that are drawn over the pieces (_plan_problems() asks that they
## leave their signs to be seen).
static func _over_pieces(board: Control) -> Array[Rect2]:
	return (board.call("_path_marks") as Dictionary)[&"over"]


## Whether `cross` lies under the piece drawn in `pill` or the line round it
## when it is the current one. Its four tips tell: they are all of it that
## comes near a round end.
static func _under_piece(cross: Rect2, pill: Rect2, cell: float) -> bool:
	var line: float = OperatorView.edge_width(cell, true) * 0.5
	return StreamPaths.tips(cross, 1.0).any(func(tip: Rect2) -> bool: return _on_pill(tip, pill.grow(line - ON_THE_LINE)))


## A LOOP (header) on level `n`.
func _test_loops(n: int, window: Vector2) -> void:
	var board: Control = await _make_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var cell: float = float(board.get("_cell_size"))
	var type: int = _first_type(session, 2)
	var problems: PackedStringArray = PackedStringArray()
	var loops: int = 0
	var starts: Array[Vector2i] = []
	for bit: Dictionary in board.get("_path_segments") as Array[Dictionary]:
		var to: Vector2i = bit["to"]
		if type >= 0 and starts.size() < 2 and not starts.has(to) and session.grid.in_bounds(to) and session.placement_code(type, to) == &"":
			starts.append(to)
	for first: Vector2i in starts:
		for out: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			for far: int in [1, 2, 3]:
				var second: Vector2i = first + out * far
				if session.placement_code(type, second) != &"" or not range(1, far).all(func(i: int) -> bool: return session.grid.cell_kind(first + out * i) != GameTypes.CellKind.WALL):
					continue
				board.call("place_operator_at", first, type, out)
				board.call("place_operator_at", second, type, -out)
				await _frames(1)
				var when: String = "%s and %s face each other" % [first, second]
				var crosses: Array[Rect2] = board.call("lost_marks_now")
				var looped: bool = false
				var seen: Dictionary[Vector4i, bool] = {}
				for end: Dictionary in board.get("_path_ends") as Array[Dictionary]:
					var pos: Vector2i = end["pos"]
					var key: Vector4i = Vector4i(pos.x, pos.y, (end["from"] as Vector2i).x, (end["from"] as Vector2i).y)
					if seen.has(key):
						continue
					seen[key] = true
					if end["kind"] != &"lost" or not session.grid.in_bounds(pos) or not [GameTypes.CellKind.EMPTY, GameTypes.CellKind.SOURCE].has(session.grid.cell_kind(pos)):
						continue
					looped = true
					var bit: Vector2 = (Vector2(pos) + Vector2(end["from"] as Vector2i) + Vector2.ONE) * 0.5 * cell
					if not crosses.any(func(cross: Rect2) -> bool: return cross.get_center().distance_to(bit) < cell * 0.75):
						problems.append("%s: no cross where it ends (%s)" % [when, pos])
				loops += int(looped)
				for cross: Rect2 in crosses:
					for pos: Vector2i in [first, second]:
						if not _over_pieces(board).has(cross) and _under_piece(cross, OperatorView.pill_box(Rect2(Vector2(pos) * cell, Vector2(cell, cell)), session.grid.get_operator(pos).dir), cell):
							problems.append("%s: the cross %s lies under the piece at %s" % [when, cross, pos])
				problems.append_array(_plan_problems(board, when))
				board.call("remove_operator_at", first)
				board.call("remove_operator_at", second)
	_check(problems.is_empty(), "level %d at %dx%d (cell %.0f): %d loops have their cross on their line%s" % [n, roundi(window.x), roundi(window.y), cell, loops, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.slice(0, 4))])
	_loops += loops
	await _free_board(board)


## A LOOP (header) is replayed on level `n`: its cross comes up where the plan
## had it, but for the lane (the particles run in the middle of the cells).
func _test_loop_replay(n: int, window: Vector2) -> void:
	for second: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]:
		var board: Control = await _make_board(n, window)
		var layer: ParticleSpawner = board.find_child("ParticleLayer", true, false) as ParticleSpawner
		var cell: float = float(board.get("_cell_size"))
		board.set_process(false)
		layer.set_process(false)
		board.call("place_operator_at", Vector2i(0, 1), GameTypes.OpType.ADDER, Vector2i.RIGHT)
		board.call("place_operator_at", second, GameTypes.OpType.ADDER, Vector2i.LEFT)
		await _frames(1)
		var planned: Array[Rect2] = board.call("lost_marks_now")
		var shown: Dictionary[Vector2, bool] = {}
		board.call("start_pulse")
		await _frames(1)
		var frames: int = 0
		while board.call("is_replaying") and frames < 20000:
			frames += 1
			_step_replay(board, layer)
			for effect: Dictionary in layer.effects_of(ParticleSpawner.EFFECT_LOST):
				shown[effect["pos"] as Vector2] = true
		var apart: float = 0.0
		for cross: Rect2 in planned:
			var nearest: float = INF
			for at: Vector2 in shown:
				nearest = minf(nearest, at.distance_to(cross.get_center()))
			apart = maxf(apart, nearest)
		_check(planned.size() == 2 and shown.size() == 2 and apart <= StreamPaths.lane_offset(cell) + 3.0, "level %d: a loop to %s ends in the replay where it does in the plan (%s planned, %s shown, %.1f px apart)" % [n, second, planned.map(func(cross: Rect2) -> Vector2: return cross.get_center()), shown.keys(), apart])
		await _free_board(board)


## LOST BESIDE A PICTURE (header) on level `n`.
func _test_beside_pictures(n: int, window: Vector2) -> void:
	var board: Control = await _make_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var cell: float = float(board.get("_cell_size"))
	var problems: PackedStringArray = PackedStringArray()
	var tried: int = 0
	for wave: int in range(1, MORE_WAVES.get(n, 1) + 1):
		if wave > 1:
			await _play_wave(board)
		# The wave's own stock: none of the pieces of the one before.
		for pos: Vector2i in board.get("_cells") as Dictionary:
			if session.grid.has_operator(pos):
				board.call("remove_operator_at", pos)
		var stock: Array[int] = _stock(session, 2)
		for trial: Dictionary in _beside_pictures(session):
			var pieces: Array = trial["pieces"]
			if pieces.size() > stock.size():
				continue
			var when: String = "wave %d, %s, %s" % [wave, trial["what"], pieces]
			for i: int in pieces.size():
				if not board.call("place_operator_at", pieces[i][0], stock[i], pieces[i][1]):
					problems.append("%s: no piece at %s" % [when, pieces[i][0]])
			await _frames(1)
			tried += 1
			var ends: Array[Dictionary] = _lost_ends(board)
			if ends.any(func(end: Dictionary) -> bool: return session.grid.cell_kind(end["from"]) == GameTypes.CellKind.SOURCE or pieces.any(func(piece: Array) -> bool: return end["from"] == piece[0])):
				_beside[trial["what"] as String] = _beside.get(trial["what"], 0) + 1
			problems.append_array(_plan_problems(board, when))
			problems.append_array(_without_cross(board, when))
			for piece: Array in pieces:
				board.call("remove_operator_at", piece[0])
	_check(problems.is_empty(), "level %d at %dx%d (cell %.0f): on %d boards what is lost beside a picture has its cross%s" % [n, roundi(window.x), roundi(window.y), cell, tried, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.slice(0, 4))])
	await _free_board(board)


## The boards of LOST BESIDE A PICTURE: [{"what", "pieces": [[cell, facing]]}].
static func _beside_pictures(session: GameSession) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var free: Callable = func(pos: Vector2i) -> bool: return session.grid.in_bounds(pos) and session.grid.is_free(pos)
	for source: Object in session.grid.sources:
		var at: Vector2i = source.get("pos")
		var dir: Vector2i = source.get("dir")
		if not session.grid.in_bounds(at - dir):
			for far: int in [1, 2, 3, 5]:
				if range(1, far + 1).all(func(i: int) -> bool: return free.call(at + dir * i)):
					out.append({"what": "turned back", "pieces": [[at + dir * far, -dir]]})
		for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var first: Vector2i = at - axis
			var second: Vector2i = at + axis
			while session.grid.in_bounds(second) and session.grid.cell_kind(second) == GameTypes.CellKind.SOURCE:
				second += axis
			if free.call(first) and free.call(second):
				out.append({"what": "over an Emitter", "pieces": [[first, axis], [second, -axis]]})
	for collector: LevelData.CollectorDef in session.grid.collectors:
		for dir: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			if free.call(collector.pos - dir):
				out.append({"what": "at a ring", "pieces": [[collector.pos - dir, dir]]})
	var walled: Callable = func(pos: Vector2i) -> bool: return session.grid.in_bounds(pos) and session.grid.cell_kind(pos) == GameTypes.CellKind.WALL
	for wall: Vector2i in session.level.walls:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var first: Vector2i = wall + Vector2i(way.y, way.x)
			var across: Vector2i = first + Vector2i(way.y, way.x)
			if free.call(first) and free.call(first + way) and walled.call(wall + way) and walled.call(across) and walled.call(across + way):
				out.append({"what": "between Barriers", "pieces": [[first, way], [first + way, -way]]})
	return out


## The types of `count` pieces that are left, each as often as there are.
static func _stock(session: GameSession, count: int) -> Array[int]:
	var out: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		for i: int in session.stock_remaining(op_type):
			if out.size() < count:
				out.append(op_type)
	return out


## Plays the stored line's wave to the next plan.
func _play_wave(board: Control) -> void:
	board.call("play_solution_step")
	await _frames(1)
	board.call("start_pulse")
	await _frames(1)
	board.call("skip_replay")
	await _frames(2)


## Whether one of the strokes of `cross` runs over the white arrow head or the
## sign of a piece.
static func _on_sign(board: Control, cross: Rect2) -> bool:
	var cell: float = float(board.get("_cell_size"))
	var session: GameSession = board.get("session") as GameSession
	for key: Variant in board.get("_cells") as Dictionary:
		var pos: Vector2i = key
		if not session.grid.has_operator(pos):
			continue
		var facing: Vector2 = Vector2(session.grid.get_operator(pos).dir)
		var middle: Vector2 = (Vector2(pos) + Vector2(0.5, 0.5)) * cell
		for i: int in 21:
			for turn: float in [1.0, -1.0]:
				var along: float = lerpf(-0.5, 0.5, i / 20.0) * cross.size.x
				var off: Vector2 = cross.get_center() + Vector2(along, along * turn) - middle
				# The arrow head (OperatorView.draw_marks()), then the sign.
				var behind: float = cell * 0.4 - off.dot(facing)
				if behind >= 0.5 and behind <= cell * 0.18 and absf(off.cross(facing)) < behind / 0.18 * 0.17 - 0.5:
					return true
				if off.distance_to(-facing * cell * 0.11) < cell * 0.18:
					return true
	return false


## LOST BESIDE A PICTURE (header) in the pulse: on wave `wave` of level `n`
## with `pieces` ([type, cell, facing]) alone. The grey crosses stand where the
## plan's were, but for the lane, off the HUD, and no particle on its way back
## goes past them. `first_visit`: follow me is on, its frame round the piece.
func _test_turned_back_replay(n: int, wave: int, pieces: Array, window: Vector2, first_visit: bool = false) -> void:
	if first_visit:
		_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	if not first_visit:
		_saves.call("record_result", n, 100, 1)
	var board: Control = await _make_board(n, window)
	if first_visit:
		# The demo plays first.
		board.set_process(false)
		for i: int in 200:
			board.call("_process", 0.05)
	var session: GameSession = board.get("session") as GameSession
	for i: int in wave - 1:
		await _play_wave(board)
	for pos: Vector2i in board.get("_cells") as Dictionary:
		if session.grid.has_operator(pos):
			board.call("remove_operator_at", pos)
	for piece: Array in pieces:
		board.call("place_operator_at", piece[1], piece[0], piece[2])
	await _frames(1)
	var cell: float = float(board.get("_cell_size"))
	var where: String = "level %d wave %d at %dx%d, %s" % [n, wave, roundi(window.x), roundi(window.y), pieces]
	var to_layer: Transform2D = (board.get("_path_layer") as Control).get_global_transform().affine_inverse()
	var hud: Dictionary = _hud_parts(board.find_child("HUD", true, false) as Control, to_layer)
	var layer: ParticleSpawner = board.find_child("ParticleLayer", true, false) as ParticleSpawner
	# The planned crosses of the streams that go out through an Emitter. With
	# a frame round the piece beside it there is no room before the Emitter:
	# the one cross there is stands behind it.
	var planned: Array[Array] = []
	for end: Dictionary in _lost_ends(board):
		if session.grid.in_bounds(end["pos"]) or session.grid.cell_kind(end["from"]) != GameTypes.CellKind.SOURCE:
			continue
		for cross: Rect2 in board.call("lost_marks_now") as Array[Rect2]:
			if (first_visit or _leads_to(board, end, cross)) and not planned.any(func(known: Array) -> bool: return known[0] == cross):
				planned.append([cross, (end["pos"] as Vector2i) - (end["from"] as Vector2i)])
	_check(not planned.is_empty(), "%s: a stream is lost through an Emitter" % where)
	_check(not first_visit or board.call("follow_frame_cell") == pieces[0][1], "%s: follow me frames the piece (%s)" % [where, board.call("follow_frame_cell")])
	board.set_process(false)
	layer.set_process(false)
	var problems: PackedStringArray = PackedStringArray()
	var shown: Dictionary[Rect2, bool] = {}
	board.call("start_pulse")
	await _frames(1)
	var frames: int = 0
	while board.call("is_replaying") and frames < 20000:
		frames += 1
		_step_replay(board, layer)
		for effect: Dictionary in layer.effects_of(ParticleSpawner.EFFECT_LOST):
			var box: Rect2 = StreamPaths.box(effect["pos"] as Vector2, float(effect["reach"]))
			if not shown.has(box):
				shown[box] = true
				for id: Variant in hud:
					if _cuts(box, hud[id] as Rect2):
						problems.append("the cross %s on the HUD's %s" % [box, id])
		for mark: Array in planned:
			var cross: Rect2 = mark[0]
			var way: Vector2 = Vector2(mark[1] as Vector2i)
			for id: int in layer.get("_particles") as Dictionary:
				var bead: Particle = layer.get_particle(id)
				var off: Vector2 = bead.position - cross.get_center()
				if Vector2(bead.dir) == way and absf(off.cross(way)) < cell * 0.5 and off.dot(way) + bead.drawn_radius() > cross.size.x * 0.5 + 1.0 and problems.size() < 8:
					problems.append("a particle %.1f px past the cross %s" % [off.dot(way) + bead.drawn_radius(), cross])
	for mark: Array in planned:
		var cross: Rect2 = mark[0]
		var apart: float = INF
		for box: Rect2 in shown:
			apart = minf(apart, box.get_center().distance_to(cross.get_center()))
		if apart > StreamPaths.lane_offset(cell) + 3.0:
			problems.append("the plan's cross at %s, the pulse's %.1f px off" % [cross.get_center(), apart])
	_check(problems.is_empty(), "%s: lost in the pulse where the plan says%s" % [where, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.slice(0, 4))])
	await _free_board(board)


## A finger taps each Emitter of level `n`: the cursor's ring, in both
## contrast modes, opens where the Emitter says how many it sends (A11, M5),
## and the rest of it is there.
func _test_ring_opens(n: int, window: Vector2) -> void:
	_saves.call("record_result", n, 100, 1)
	for contrast: bool in [false, true]:
		_settings.set("high_contrast_mode", contrast)
		var board: Control = await _make_board(n, window)
		KeyHints.touch_override = 1
		KeyHints.shared().reset()
		var where: String = "level %d at %dx%d%s" % [n, roundi(window.x), roundi(window.y), " in high contrast" if contrast else ""]
		_check(ThemePalette.high_contrast() == contrast, "%s: the contrast is set" % where)
		var cell: float = float(board.get("_cell_size"))
		var width: float = float(board.call("cursor_ring_width"))
		for source: Object in (board.get("session") as GameSession).grid.sources:
			var pos: Vector2i = source.get("pos")
			_tap(board, pos)
			_check(board.call("_cursor_ring_cell", board.call("_focused_cell")) == pos, "%s: the tapped Emitter at %s has the ring" % [where, pos])
			var view: GridCell = (board.get("_cells") as Dictionary)[pos]
			var on: PackedStringArray = PackedStringArray()
			var length: float = 0.0
			for piece: PackedVector2Array in board.call("cursor_ring_pieces", pos) as Array[PackedVector2Array]:
				for i: int in piece.size() - 1:
					length += piece[i].distance_to(piece[i + 1])
					for step: int in 9:
						var at: Vector2 = piece[i].lerp(piece[i + 1], float(step) / 8.0) - Vector2(pos) * cell
						for label: Dictionary in view.drawn_labels():
							var text: Rect2 = label[&"rect"]
							var gap: float = 0.0 if label.has(&"on_orb") else 1.0
							if at.distance_to(at.clamp(text.position, text.end)) < width * 0.5 + gap - 0.01 and not on.has(str(label[&"text"])):
								on.append(str(label[&"text"]))
			_check(on.is_empty(), "%s: the ring at %s is off what the Emitter says (on %s)" % [where, pos, ", ".join(on)])
			# On small cells the count takes two sides of the square. The least
			# there is, 16 px on a cell of 23 (level 60 at 320x460 in high
			# contrast), is the two upper corners: looked at on 2026-12-24.
			_check(length > cell * (2.0 if cell >= 34.0 else 0.65), "%s: and the rest of it is there (%.0f px on a cell of %.0f)" % [where, length, cell])
		await _free_board(board)
	_settings.set("high_contrast_mode", false)


# ----------------------------------------------------------------------------
# A perfect wave's light (F7)
# ----------------------------------------------------------------------------

## The strongest ring the field shows now.
func _light_shown(crystal: Node2D) -> float:
	var most: float = 0.0
	for node: Node in crystal.get_children():
		if (node as Node2D).visible:
			most = maxf(most, (node as Node2D).modulate.a)
	return most


## One replay frame by frame (the engine draws nothing between them): {lit:
## the strongest light in it, at_plan: the light when it was over, active:
## the field still had something then, jump: the largest change in a frame}.
func _replay_light(board: Control, crystal: Node2D, skip_when_lit: bool = false) -> Dictionary:
	var step: float = 1.0 / 60.0
	var out: Dictionary = {"lit": 0.0, "jump": 0.0, "skipped_at": 0.0}
	var last: float = _light_shown(crystal)
	var frames: int = 0
	while board.call("is_replaying") and frames < 4000:
		frames += 1
		board.call("_process", step)
		# At its end the light belongs to the plan or the ending; measured below.
		if not board.call("is_replaying"):
			break
		crystal.call("step", step)
		var now: float = _light_shown(crystal)
		out["lit"] = maxf(float(out["lit"]), now)
		out["jump"] = maxf(float(out["jump"]), absf(now - last))
		last = now
		if skip_when_lit and now > 0.9:
			out["skipped_at"] = now
			board.call("skip_replay")
	out["at_plan"] = _light_shown(crystal)
	out["active"] = crystal.call("is_active")
	return out


func _test_perfect_light(n: int, window: Vector2) -> void:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	_saves.call("record_result", n, 100, 1)
	var limit: float = (1.0 / 60.0) / UiStyle.LIGHT_EASE_MIN + 0.002
	for reduced: bool in [false, true]:
		_settings.call("set_reduced_motion", reduced)
		var mode: String = "reduced motion" if reduced else "full motion"
		var board: Control = await _make_board(n, window)
		var session: GameSession = board.get("session") as GameSession
		board.set_process(false)
		var crystal: Node2D = board.find_child("CrystalLayer", true, false) as Node2D
		var grid: Node = board.find_child("GridContainer", true, false)
		_check(crystal.get_parent() == grid and crystal.get_index(true) == 0 and grid.get_index() < (board.find_child("PathLayer", true, false) as Node).get_index()
			and grid.get_index() < (board.find_child("OperatorLayer", true, false) as Node).get_index(),
			"level %d: the light is the first thing on the grid's glass" % n)
		var perfect: int = 0
		var guard: int = 0
		while not session.is_finished and guard < WAVE_GUARD:
			guard += 1
			board.call("play_solution_step")
			_check(board.call("start_pulse"), "level %d, %s: wave %d is fired" % [n, mode, guard])
			var result: TurnResult = session.last_result
			var celebrated: bool = GameTypes.celebrates(result.perfect, result.outcome)
			var seen: Dictionary = _replay_light(board, crystal)
			var where: String = "level %d, %s, wave %d (%d steps)" % [n, mode, guard, result.steps.size()]
			_check(float(seen["jump"]) <= limit, "%s: no light jumps (%.3f a frame)" % [where, float(seen["jump"])])
			if session.is_finished:
				_check(float(seen["lit"]) == 0.0, "%s: the last wave's light waits for its end" % where)
				_check(bool(seen["active"]) == celebrated, "%s: then it starts (%s)" % [where, seen])
			else:
				perfect += int(celebrated)
				_check((float(seen["lit"]) > 0.9) == (celebrated and not reduced), "%s: %s (%.2f)" % [where, "it lights the grid" if celebrated and not reduced else "no light", float(seen["lit"])])
				_check(float(seen["at_plan"]) == 0.0 and not bool(seen["active"]), "%s: dark when planning opens (%s)" % [where, seen])
		_check(perfect > 0, "level %d has a perfect wave before its last" % n)
		await _free_board(board)
	_settings.call("set_reduced_motion", false)
	# Skipped with the light up: it fades under the new plan, never cut.
	var board: Control = await _make_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	board.set_process(false)
	var crystal: Node2D = board.find_child("CrystalLayer", true, false) as Node2D
	var guard: int = 0
	while not session.is_finished and guard < WAVE_GUARD:
		guard += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		var seen: Dictionary = _replay_light(board, crystal, true)
		if float(seen["skipped_at"]) > 0.0:
			_check(bool(crystal.call("is_fading")) and float(seen["at_plan"]) > float(seen["skipped_at"]) * 0.9, "level %d: a skip does not cut the light (%s)" % [n, seen])
			crystal.call("step", 0.21)
			_check(not crystal.call("is_active"), "level %d: it is gone 0.2 s later" % n)
			break
	await _free_board(board)


## WHAT A REPLAY SAYS (header) on level `n`, every wave of the stored line.
func _test_replay(n: int, window: Vector2) -> void:
	var board: Control = await _make_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var layer: ParticleSpawner = board.find_child("ParticleLayer", true, false) as ParticleSpawner
	board.set_process(false)
	layer.set_process(false)
	var problems: Dictionary[String, bool] = {}
	var counts: Dictionary = {"plates": 0, "words": 0, "crosses": 0, "whole": 0, "gone": 0, "turned": 0}
	var wave: int = 0
	while not session.is_finished and wave < WAVE_GUARD:
		wave += 1
		board.call("play_solution_step")
		board.call("start_pulse")
		# The HUD is laid out for the replay (its sentence, the Skip button).
		await _frames(1)
		var frames: int = 0
		while board.call("is_replaying") and frames < 4000:
			frames += 1
			_step_replay(board, layer)
			for problem: String in _replay_problems(board, layer, counts):
				problems["wave %d: %s" % [wave, problem]] = true
		await _frames(1)
		# The last words stand over the new plan until they have faded.
		for tick: int in 45:
			for problem: String in _replay_problems(board, layer, counts):
				problems["after wave %d: %s" % [wave, problem]] = true
			_step_replay(board, layer)
			if board.call("is_replaying"):
				break
	var where: String = "level %d at %dx%d (cell %.0f; %d plates, %d words, %d crosses)" % [n, roundi(window.x), roundi(window.y), float(board.get("_cell_size")), counts["plates"], counts["words"], counts["crosses"]]
	_check(session.is_finished, "%s: played to its end" % where)
	_check(problems.is_empty(), "%s: the replay is readable%s" % [where, "" if problems.is_empty() else " (%d): " % problems.size() + "; ".join(problems.keys().slice(0, 8))])
	if n == TURNED_AWAY_LEVEL:
		_check(int(counts["turned"]) > 0, "%s: an Observer turns a particle away" % where)
	if n == SAME_PLACE_LEVEL:
		_test_same_place(board, layer)
	await _free_board(board)


## One frame of the board, its particles and the cells that show a refusal.
func _step_replay(board: Control, layer: ParticleSpawner) -> void:
	board.call("_process", REPLAY_FRAME)
	layer.call("_process", REPLAY_FRAME)
	for pos: Vector2i in board.get("_cells"):
		var cell: GridCell = (board.get("_cells") as Dictionary)[pos] as GridCell
		if not cell.refused_sides().is_empty():
			cell.call("_process", REPLAY_FRAME)


## What a cell says again takes the same place (a second "+20" lights the
## first one up), a longer sum too; another cell's words keep off it.
func _test_same_place(board: Control, layer: ParticleSpawner) -> void:
	layer.call("clear", true)
	(board.get("_float_places") as Dictionary).clear()
	var at: Vector2i = Vector2i(1, 1)
	for text: String in ["+20", "+20", "+120"]:
		board.call("_float_text", at, 0, PackedStringArray([text]), Color.WHITE)
	var said: Array[Dictionary] = layer.effects_of(ParticleSpawner.EFFECT_TEXT)
	_check(said.size() == 1 and said[0]["text"] == "+120", "one cell says one sum at a time (%d: %s)" % [said.size(), said])
	board.call("_float_text", at + Vector2i(1, 0), 0, PackedStringArray(["+30"]), Color.WHITE)
	board.call("_float_text", at, 3, PackedStringArray(["Perfect Loop x2", "x2"]), Color.WHITE)
	said = layer.effects_of(ParticleSpawner.EFFECT_TEXT)
	var apart: bool = said.size() == 3
	for i: int in said.size():
		for k: int in i:
			apart = apart and not layer.text_rect(said[i]).intersects(layer.text_rect(said[k]))
	_check(apart, "three words at once stand apart (%s)" % [said.map(func(word: Dictionary) -> String: return "%s %s" % [word["text"], layer.text_rect(word)])])


## What is wrong in this frame. `counts` sums what was seen.
func _replay_problems(board: Control, layer: ParticleSpawner, counts: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cell: float = float(board.get("_cell_size"))
	var grid: Rect2 = Rect2(Vector2.ZERO, Vector2(board.get("_grid_size") as Vector2i) * cell)
	var path_layer: Control = board.get("_path_layer") as Control
	var to_layer: Transform2D = path_layer.get_global_transform().affine_inverse()
	var hud: Control = board.find_child("HUD", true, false) as Control
	var paged: bool = hud.get_parent() != board
	var window: Rect2 = (to_layer * board.get_global_rect()).grow(0.5)
	# Numbers.
	var plates: Array[Dictionary] = layer.numbers_now()
	counts["plates"] = maxi(counts["plates"], plates.size())
	if layer.number_px() < UiStyle.MIN_TEXT_PX:
		out.append("the plates' text is %d px" % layer.number_px())
	var numbers: Array[Rect2] = []
	var spots: Dictionary[Vector4i, Rect2] = board.get("_lost_spots")
	for pos: Vector2i in board.get("_cells"):
		var shown: GridCell = (board.get("_cells") as Dictionary)[pos] as GridCell
		var number: Rect2 = shown.number_rect()
		if number.has_area():
			numbers.append(Rect2(Vector2(pos) * cell + number.position, number.size))
		if shown.kind != GameTypes.CellKind.COLLECTOR:
			continue
		for side: int in shown.refused_sides():
			counts["turned"] = int(counts["turned"]) + 1
			var from_there: bool = false
			for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				from_there = from_there or (GridCell.refused_side(-Vector2(dir)) == side and spots.has(Vector4i(pos.x, pos.y, dir.x, dir.y)))
			if not from_there:
				out.append("the Observer at %s is red on side %d, where no particle was turned away" % [pos, side])
	for i: int in plates.size():
		var plate: Dictionary = plates[i]
		var rect: Rect2 = plate["rect"]
		if not grid.grow(0.5).encloses(rect):
			out.append("the plate %s at %s leaves the board" % [plate["text"], plate["cell"]])
		for number: Rect2 in numbers:
			if _depth(rect, number) > 1.0:
				out.append("the plate %s at %s lies on an Observer's number" % [plate["text"], plate["cell"]])
		for k: int in i:
			if _depth(rect, plates[k]["rect"] as Rect2) > BeadNumbers.YIELD_PX:
				out.append("the plates %s and %s heap at %s" % [plate["text"], plates[k]["text"], plate["cell"]])
	# Those that give way to one of these now.
	var gone: Array[Dictionary] = layer.numbers_now(true).filter(func(plate: Dictionary) -> bool: return float(plate["alpha"]) <= BeadNumbers.ALPHA_LEAST)
	counts["gone"] = maxi(counts["gone"], gone.size())
	for particle: Particle in layer.all_particles():
		var text: String = particle.digit_label()
		if not particle.ring_lead or text.is_empty() or Particle.glass_digit_alpha(particle.immerse) <= BeadNumbers.ALPHA_LEAST:
			continue
		if particle.carries_digit():
			continue
		var told: int = 0
		for plate: Dictionary in plates + gone:
			told += int(plate["cell"] == particle.cell and plate["dir"] == particle.dir and str(plate["text"]).split(" ").has(text))
		if told != 1:
			out.append("the %s of the lead in %s is on %d plates" % [text, particle.cell, told])
	# Words.
	var parts: Dictionary = _hud_parts(hud, to_layer)
	var holder: Control = board.get("_banner_holder") as Control
	var banner: Control = board.get("_banner") as Control
	if holder.visible:
		# The banner is as large as its text asks, in the middle of its holder
		# (the container sorts it with the next frame of the tree, which these
		# steps do not wait for).
		var plate: Vector2 = banner.get_combined_minimum_size()
		parts[&"banner"] = to_layer * Rect2(holder.get_global_rect().get_center() - plate * 0.5, plate)
	var words: Array[Dictionary] = layer.effects_of(ParticleSpawner.EFFECT_TEXT)
	counts["words"] = maxi(counts["words"], words.size())
	for i: int in words.size():
		var rect: Rect2 = layer.text_rect(words[i])
		var what: String = "the words '%s'" % words[i]["text"]
		if layer.text_px(words[i]["size"]) < UiStyle.MIN_TEXT_PX:
			out.append("%s are too small" % what)
		if not paged and not window.encloses(rect):
			out.append("%s leave the window" % what)
		for id: Variant in parts:
			if _cuts(rect, parts[id] as Rect2):
				out.append("%s lie on the HUD's %s" % [what, id])
		out.append_array(_on_cells(board, rect, what, false, false))
		for k: int in i:
			if _cuts(rect, layer.text_rect(words[k])):
				out.append("%s lie on '%s'" % [what, words[k]["text"]])
	# Losses.
	var crosses: Array[Dictionary] = layer.effects_of(ParticleSpawner.EFFECT_LOST)
	counts["crosses"] = maxi(counts["crosses"], crosses.size())
	for cross: Dictionary in crosses:
		var reach: float = cross.get("reach", cell)
		var box: Rect2 = Rect2(cross["pos"] as Vector2, Vector2.ZERO).grow(reach)
		if not paged and not window.encloses(box):
			out.append("a lost cross leaves the window")
		for id: Variant in parts:
			if id != &"banner" and _cuts(box, parts[id] as Rect2):
				out.append("a lost cross lies on the HUD's %s" % id)
		out.append_array(_on_cells(board, box, "a lost cross", true, false))
	for particle: Particle in layer.all_particles():
		if not grid.grow(cell * 0.45).has_point(particle.position):
			out.append("a particle flies off the board")
	return out
