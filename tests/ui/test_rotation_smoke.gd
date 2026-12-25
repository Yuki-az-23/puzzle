extends SceneTree
## Headless smoke test of turning the phone (spec 15.25) through the real
## Main (res://src/main/main.tscn) and its autoloads.
##
##   godot --headless --path . --script res://tests/ui/test_rotation_smoke.gd
##
## The window is turned the way a browser turns it: the test sets the root
## window's size (1280x720 landscape, 390x664 upright) and Main's
## _fit_window() (on size_changed) decides the form, re-fits the base and,
## on a flip, reopens the screen. The test never calls
## UiStyle.set_form() itself. Time moves only with the board's
## _process(delta), WavePacer.step() and RewindControl.step(), driven by
## hand; nothing waits on real time.
##
## Covers:
##   - level 44 mid wave 2 (one wave played, wave 2's operators placed, the
##     planning timer at 12.5 s, mistake markers from "Retry and show my
##     mistakes"): landscape -> portrait -> landscape keeps the wave, the
##     played waves, the placed operators, the timer and the markers;
##   - a flip during a replay waits: the same board keeps replaying (Main
##     does not skip it), the replay plays to its end through the board's
##     own steps, then the board reopens upright on the next wave;
##   - a flip during the end banner waits, the banner runs out, the result
##     screen opens and then flips;
##   - a miss on level 1 (stars by pieces, RETRY): a flip during its end
##     banner waits; the banner runs out, the board plans again with the
##     Kin kept and then flips: the reopened board has the Kin and the miss
##     line (never the result screen), both ways;
##   - a pointer press held on an operator (real mouse events): no flip and
##     no removal while it is down; after the release the board flips with
##     the operator still there;
##   - the rewind key held, and a finger held on the Rewind button (real
##     mouse events): no flip, no rewind and the hold not dropped while it
##     is down (the HUD's re-fit does not move the control mid-press); the
##     release is a tap (one wave back, as for any player), then the board
##     flips;
##   - the result screen with "What happened" open, Settings on its fourth
##     tab (Screen reader), level 24's tutorial at step 3, level 35's cue
##     (spec 15.30), the title with the
##     play data question open: each comes back with that tab, step or
##     question, both ways; so do the age card, the choices card waiting at
##     its age question (age_for) and the terms card (spec 15.28, 4.4), with
##     the focus on No / No / Keep;
##   - a guided level 1 (simpler start; its file sets "guide"): landscape -> portrait -> landscape keeps the
##     guide glow's cell, the silently armed Kin, the cursor on the glow and
##     the facing (right, as after a fresh load);
##   - follow me (spec 15.30 as amended 2026-12-11): level 14 after one try
##     that was not won, flipped while the demo's animation plays and again
##     with one Kin placed: the reopened board has the still marks and the
##     cells' notes at once, plays no animation again, holds no clock for
##     it and says "Follow me." no second time;
##   - a hint on screen (level 44, each of its presses, "ready" after the
##     player's own moves under it, and "ready" as its first press): the
##     reopened board shows the same press of the same hint, with its pips
##     and its frame, counts none, says it to no screen reader a second time
##     and holds the wave's time; the log has no "hint_close" for the flip,
##     and the next press goes on from there;
##   - 390x664 -> 390x750 -> 390x664 (Safari's toolbar) mid-wave: the base
##     re-fits, the screen is the same node and the focus owner is the same;
##   - the sideways phone form (spec 15.35; KeyHints forced to a touch phone,
##     put back): 390x664 -> 750x340 -> 390x664 with wave 2 planned keeps
##     the wave, the played waves, the operators and the timer; the board
##     is laid out at 750x340 itself; 750x340 -> 750x370 only re-fits (the
##     same node, the same focus); a flip to sideways during a replay waits
##     for its end; a desktop window of 750x340 (not touch) stays landscape;
##   - after every reload the focus owner is the screen's default control:
##     the cursor cell on the board, the tutorial's Next button, the result
##     screen's main button, the first control of the Settings tab, the
##     question's first button.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files, LevelManager
## gets a new RewindStamina; the window size and the form are put back.
##
## Exit code = number of failed checks (99 = the run hung).

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const GameBoardScript := preload("res://src/main/game_board.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_rotation_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_rotation_smoke_settings.cfg"
const WATCHDOG_SEC: float = 180.0
const LANDSCAPE: Vector2i = Vector2i(1280, 720)
const UPRIGHT: Vector2i = Vector2i(390, 664)
const UPRIGHT_TALL: Vector2i = Vector2i(390, 750)
## The sideways phone form (spec 15.35): the iPhone 13 held sideways, and
## the same phone with Safari's toolbar slid away.
const SIDEWAYS: Vector2i = Vector2i(750, 340)
const SIDEWAYS_TALL: Vector2i = Vector2i(750, 370)
## A board level with several waves (the language and rewind smokes use it).
const LEVEL: int = 44
## The board's own frame for the replay and the end banner.
const STEP_SEC: float = 0.05
const STEP_GUARD: int = 2000
## The planning time set before a flip.
const PLAN_SEC: float = 12.5
## Markers as "Retry with notes on the board" sends them (plain data).
const MISTAKES: Array[Dictionary] = [
	{"turn": 1, "cells": [[0, 0], [1, 0]], "kind": "lost", "text": "A test note."},
]


class ErrorCatcher:
	extends Logger
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _events: Node = null
var _settings: Node = null
var _save: Node = null
var _levels: Node = null
var _main: Control = null


func _initialize() -> void:
	# This test taps faster than a person can.
	TapGuard.off = true
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds" % int(WATCHDOG_SEC))
	quit(99)


func _check(condition: bool, what: String) -> bool:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)
	return condition


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


func _screen_id() -> StringName:
	var id: Variant = _main.get(&"current_screen_id")
	return id if id is StringName else &""


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _form() -> String:
	return "portrait" if UiStyle.portrait_form() else "landscape"


## Turns the window to `size` and gives Main's deferred reload (and the
## screen's deferred focus) the frames they need.
func _turn(size: Vector2i) -> void:
	root.size = size
	await _frames(6)


## Turns the window to the other form; returns the form's name it went to.
func _flip() -> String:
	await _turn(LANDSCAPE if UiStyle.portrait_form() else UPRIGHT)
	return _form()


func _pacer_of(board: Control) -> Node:
	return board.get_node_or_null("WavePacer") if board != null else null


func _session_of(board: Control) -> RefCounted:
	return board.get(&"session") as RefCounted if board != null else null


## Stops the board's and its pacer's own frame loop, so the test moves time.
func _hold_time(board: Control) -> void:
	board.set_process(false)
	var pacer: Node = _pacer_of(board)
	if pacer != null:
		pacer.set_process(false)


## The control the board puts the focus on by default: the Next button of an
## open tutorial, else the cell under the keyboard cursor.
func _board_default(board: Control) -> Control:
	if bool(board.call(&"is_tutorial_open")):
		var tutorial: Object = board.call(&"get_tutorial")
		return tutorial.get(&"_next_button") as Control
	var cells: Dictionary = board.get(&"_cells")
	return cells.get(board.get(&"_cursor")) as Control


func _check_board_focus(board: Control, where: String) -> void:
	var want: Control = _board_default(board)
	_check(want != null and _focus() == want, "%s: the focus is on the board's default control (%s, want %s)" % [where, _focus(), want])


## Opens level LEVEL with its dialog closed and time held.
func _open_level(params: Dictionary = {}) -> Control:
	var given: Dictionary = {"level_number": LEVEL}
	given.merge(params)
	await _navigate(&"game", given)
	var board: Control = _screen()
	if board == null or _screen_id() != &"game":
		return null
	board.call(&"close_dialog")
	_hold_time(board)
	await _frames(2)
	return board


## Runs the board's own frame until the replay is over (no skip). Returns
## the number of steps it took, -1 when it never ended.
func _step_replay(board: Control) -> int:
	var steps: int = 0
	while bool(board.call(&"is_replaying")) and steps < STEP_GUARD:
		board.call(&"_process", STEP_SEC)
		steps += 1
	return steps if not bool(board.call(&"is_replaying")) else -1


func _run() -> void:
	print("")
	print("=== rotation smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	if _events == null or _settings == null or _save == null or _levels == null:
		print("  FAIL  the autoloads are missing")
		quit(1)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_unlock_all: bool = _save.get(&"unlock_all")
	var real_settings_path: String = _settings.get(&"settings_path")
	var real_stamina: Variant = _levels.get(&"rewind_stamina")
	var real_size: Vector2i = root.size
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", true)
	# No pass here is about a first visit, which opens the tutorial since
	# spec 15.40: every board opens straight onto the grid.
	_save.call(&"mark_all_tutorials_seen")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_language", I18n.ENGLISH)
	_levels.set(&"rewind_stamina", RewindStamina.new())

	root.size = LANDSCAPE
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)
	_check(_screen_id() == &"title" and not UiStyle.portrait_form(), "Main starts on the title in the landscape form (%s, %s)" % [_screen_id(), _form()])

	await _test_mid_wave()
	await _test_toolbar_slide()
	await _test_during_replay()
	await _test_pointer_held()
	await _test_rewind_held()
	await _test_end_banner()
	await _test_result_tab()
	await _test_settings_tab()
	await _test_tutorial_step()
	await _test_cue_flip()
	await _test_guided_flip()
	await _test_miss_flip()
	await _test_consent()
	await _test_sideways()
	await _test_follow_flip()
	await _test_hint_flip()

	_section("teardown")
	await _turn(LANDSCAPE)
	_check(not UiStyle.portrait_form(), "the landscape form at the end")
	_main.queue_free()
	await _frames(2)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	root.size = real_size
	_levels.set(&"rewind_stamina", real_stamina)
	_save.set(&"unlock_all", real_unlock_all)
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	for message: String in _catcher.messages:
		print("        error: %s" % message)
	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 98))


# ----------------------------------------------------------------------------
# Mid wave
# ----------------------------------------------------------------------------

## What a flip must keep on the board.
func _board_state(board: Control) -> Dictionary:
	var resume: Dictionary = board.call(&"get_resume_state")
	var timing: Dictionary = resume.get("timing", {})
	return {
		"wave": int(_session_of(board).get(&"turn_index")),
		"turns": resume.get("turns", []),
		"current": resume.get("current", []),
		"plan": float(timing.get("plan_elapsed", -1.0)),
		"mistakes": str(resume.get("mistakes", [])),
		"mistakes_shown": bool(board.call(&"mistakes_shown")),
	}


func _check_kept(before: Dictionary, after: Dictionary, where: String) -> void:
	_check(after["wave"] == before["wave"], "%s: the same wave is planned (%d, was %d)" % [where, int(after["wave"]) + 1, int(before["wave"]) + 1])
	_check(after["turns"] == before["turns"], "%s: the played waves are kept" % where)
	_check(after["current"] == before["current"] and not (after["current"] as Array).is_empty(),
		"%s: the placed operators are kept (%d)" % [where, (after["current"] as Array).size()])
	_check(absf(float(after["plan"]) - float(before["plan"])) < 0.5,
		"%s: the planning timer is kept (%.2f s, was %.2f s)" % [where, after["plan"], before["plan"]])
	_check(after["mistakes"] == before["mistakes"] and after["mistakes_shown"] == before["mistakes_shown"],
		"%s: the mistake markers are kept (%s)" % [where, after["mistakes"]])


func _test_mid_wave() -> void:
	_section("level %d mid wave 2: landscape -> portrait -> landscape" % LEVEL)
	var board: Control = await _open_level({"mistakes": MISTAKES})
	if not _check(board != null, "level %d is open" % LEVEL):
		return
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	await _frames(2)
	board.call(&"skip_replay")
	await _frames(2)
	board.call(&"play_solution_step")
	_pacer_of(board).call(&"step", PLAN_SEC)
	await _frames(2)
	var before: Dictionary = _board_state(board)
	_check(int(before["wave"]) == 1 and not (before["current"] as Array).is_empty() and absf(float(before["plan"]) - PLAN_SEC) < 0.01,
		"wave 2 is planned with %d operator(s), %.1f s on the timer" % [(before["current"] as Array).size(), before["plan"]])
	_check(not (board.get(&"_mistakes") as Array).is_empty(), "the board shows mistake markers")
	# The action log (spec 15.28) goes with the board; each flip is one event.
	var log_before: Array = _log_events(board)
	_check(_log_kinds(log_before).has("pulse"), "the action log holds the wave that was played (%d events)" % log_before.size())
	var last: Control = board
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		if not _check(went == form and _screen_id() == &"game" and now != null and now != last,
				"-> %s: Main reopened the board (%s, %s)" % [form, went, _screen_id()]):
			return
		_hold_time(now)
		_check_kept(before, _board_state(now), "-> %s" % form)
		var log_now: Array = _log_events(now)
		_check(log_now.size() == log_before.size() + 1 and log_now.slice(0, log_before.size()) == log_before
			and (log_now[-1] as Dictionary).get("k") == "flip" and (log_now[-1] as Dictionary).get("form") == form,
			"-> %s: the action log survives and gains flip {form: %s} (%s)" % [form, form, _log_kinds(log_now.slice(log_before.size()))])
		log_before = log_now
		_check_board_focus(now, "-> %s" % form)
		last = now


# ----------------------------------------------------------------------------
# The sideways phone form (spec 15.35)
# ----------------------------------------------------------------------------

func _test_sideways() -> void:
	_section("sideways phone: 390x664 -> 750x340 -> 390x664 mid wave 2")
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	await _turn(UPRIGHT)
	var board: Control = await _open_level()
	if _check(board != null and UiStyle.portrait_form(), "level %d is open upright (%s)" % [LEVEL, _form()]):
		board.call(&"play_solution_step")
		board.call(&"start_pulse")
		await _frames(2)
		board.call(&"skip_replay")
		await _frames(2)
		board.call(&"play_solution_step")
		_pacer_of(board).call(&"step", PLAN_SEC)
		await _frames(2)
		var before: Dictionary = _board_state(board)
		_check(int(before["wave"]) == 1 and not (before["current"] as Array).is_empty(), "wave 2 is planned with operators")
		var last: Control = board
		for size: Vector2i in [SIDEWAYS, UPRIGHT]:
			await _turn(size)
			var now: Control = _screen()
			var want: StringName = UiStyle.FORM_SIDEWAYS if size == SIDEWAYS else UiStyle.FORM_UPRIGHT
			if not _check(UiStyle.form() == want and _screen_id() == &"game" and now != null and now != last,
					"-> %dx%d: the %s form, Main reopened the board (%s)" % [size.x, size.y, want, UiStyle.form()]):
				break
			_hold_time(now)
			_check_kept(before, _board_state(now), "-> %dx%d" % [size.x, size.y])
			_check_board_focus(now, "-> %dx%d" % [size.x, size.y])
			if size == SIDEWAYS:
				_check(root.content_scale_size == SIDEWAYS, "sideways: the board is laid out at the phone's own size (%s)" % root.content_scale_size)
			last = now

	_section("sideways phone: 750x340 -> 750x370 -> 750x340, no reload")
	await _turn(SIDEWAYS)
	board = _screen()
	if _check(_screen_id() == &"game" and board != null and UiStyle.form() == UiStyle.FORM_SIDEWAYS, "the board is sideways (%s)" % UiStyle.form()):
		_hold_time(board)
		var cells: Dictionary = board.get(&"_cells")
		var other: Control = cells.get(Vector2i(1, 1)) as Control
		other.grab_focus()
		await _frames(1)
		for size: Vector2i in [SIDEWAYS_TALL, SIDEWAYS]:
			await _turn(size)
			_check(_screen() == board, "%dx%d: the screen is the same node (no reload)" % [size.x, size.y])
			_check(UiStyle.form() == UiStyle.FORM_SIDEWAYS, "%dx%d: still the sideways form" % [size.x, size.y])
			_check(root.content_scale_size == size, "%dx%d: the base re-fits to %s" % [size.x, size.y, root.content_scale_size])
			_check(_focus() == other, "%dx%d: the focus owner is unchanged (%s)" % [size.x, size.y, _focus()])

	_section("sideways phone: Settings at font scale 2.0, 750x340 -> 750x370 -> 750x340 keeps its fit")
	_settings.set(&"font_scale", 2.0)
	_settings.emit_signal(&"setting_changed", &"font_scale", 2.0)
	await _navigate(&"settings")
	await _frames(12)
	var settings_screen: Control = _screen()
	if _check(_screen_id() == &"settings" and settings_screen != null, "Settings is open sideways"):
		settings_screen.call(&"select_tab", &"progress")
		await _frames(12)
		var steps: Array = settings_screen.call(&"side_steps")
		var head: StringName = settings_screen.call(&"head_form")
		var page: ScrollContainer = settings_screen.find_child("Scroll", true, false) as ScrollContainer
		var reset: Control = settings_screen.find_child("ResetButton", true, false) as Control
		if reset != null:
			reset.grab_focus()
		await _frames(4)
		page.scroll_vertical += 30
		await _frames(2)
		var kept: int = page.scroll_vertical
		var focused: Control = _focus()
		_check(head != &"", "font 2.0 at 750x340 has its head line (%s, steps %s)" % [head, str(steps)])
		for size: Vector2i in [SIDEWAYS_TALL, SIDEWAYS]:
			await _turn(size)
			await _frames(10)
			_check(_screen() == settings_screen, "%dx%d: the same Settings (no reload)" % [size.x, size.y])
			_check(settings_screen.call(&"side_steps") == steps, "%dx%d: the steps are kept (%s)" % [size.x, size.y, str(settings_screen.call(&"side_steps"))])
			_check(settings_screen.call(&"head_form") == head, "%dx%d: the head line is kept (%s)" % [size.x, size.y, settings_screen.call(&"head_form")])
			_check(absi(page.scroll_vertical - kept) <= 1, "%dx%d: the page's scroll is kept (%d, was %d)" % [size.x, size.y, page.scroll_vertical, kept])
			_check(_focus() == focused, "%dx%d: the focus is kept (%s)" % [size.x, size.y, _focus()])
	_settings.set(&"font_scale", 1.0)
	_settings.emit_signal(&"setting_changed", &"font_scale", 1.0)
	await _frames(4)

	_section("sideways phone: a flip during a replay waits for its end")
	await _turn(UPRIGHT)
	board = await _open_level()
	if _check(board != null and UiStyle.portrait_form(), "level %d is open upright" % LEVEL):
		board.call(&"play_solution_step")
		board.call(&"start_pulse")
		_check(bool(board.call(&"is_replaying")), "wave 1 is being replayed")
		await _turn(SIDEWAYS)
		_check(_screen() == board and bool(board.call(&"is_replaying")) and UiStyle.portrait_form() and bool(_main.get(&"_flip_pending")),
			"the same board keeps replaying, the form waits (%s, pending)" % UiStyle.form())
		var steps: int = _step_replay(board)
		_check(steps > 1, "the replay played to its end (%d steps)" % steps)
		await _frames(6)
		var now: Control = _screen()
		_check(UiStyle.form() == UiStyle.FORM_SIDEWAYS and now != board and _screen_id() == &"game",
			"then the board reopened sideways (%s)" % UiStyle.form())
		if now != null:
			_hold_time(now)

	_section("a desktop window of 750x340 stays landscape")
	await _turn(UPRIGHT)
	KeyHints.touch_override = 0
	(KeyHints.shared() as KeyHints).reset()
	await _turn(SIDEWAYS)
	_check(UiStyle.form() == UiStyle.FORM_LANDSCAPE, "not a touch phone: the landscape form (%s)" % UiStyle.form())
	_check(root.content_scale_size == Vector2i(960, 540),
		"and the landscape base (%s)" % root.content_scale_size)
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	var left: Control = _screen()
	if left != null and _screen_id() == &"game":
		_hold_time(left)


# ----------------------------------------------------------------------------
# Safari's toolbar: a height change alone
# ----------------------------------------------------------------------------

func _test_toolbar_slide() -> void:
	_section("upright: 390x664 -> 390x750 -> 390x664, no reload")
	await _turn(UPRIGHT)
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null and UiStyle.portrait_form(), "the board is upright (%s)" % _form()):
		return
	_hold_time(board)
	# The focus somewhere other than the default, so a reload would show.
	var cells: Dictionary = board.get(&"_cells")
	var other: Control = cells.get(Vector2i(1, 1)) as Control
	other.grab_focus()
	await _frames(1)
	var before: Dictionary = _board_state(board)
	for size: Vector2i in [UPRIGHT_TALL, UPRIGHT]:
		await _turn(size)
		var base: Vector2i = root.content_scale_size
		_check(_screen() == board, "%dx%d: the screen is the same node (no reload)" % [size.x, size.y])
		_check(UiStyle.portrait_form(), "%dx%d: still the portrait form" % [size.x, size.y])
		_check(base == size, "%dx%d: the base re-fits to %s" % [size.x, size.y, base])
		_check(_focus() == other, "%dx%d: the focus owner is unchanged (%s)" % [size.x, size.y, _focus()])
	_check_kept(before, _board_state(board), "after the toolbar")


# ----------------------------------------------------------------------------
# During a replay
# ----------------------------------------------------------------------------

func _test_during_replay() -> void:
	_section("a flip during a replay waits for its end")
	await _turn(LANDSCAPE)
	var board: Control = await _open_level()
	if not _check(board != null and not UiStyle.portrait_form(), "level %d is open in the landscape form" % LEVEL):
		return
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	_check(bool(board.call(&"is_replaying")), "wave 1 is being replayed")
	await _turn(UPRIGHT)
	_check(_screen() == board and bool(board.call(&"is_replaying")), "the same board is still replaying (Main did not skip it)")
	_check(not UiStyle.portrait_form() and bool(_main.get(&"_flip_pending")), "the form waits (%s, pending)" % _form())
	await _frames(4)
	_check(_screen() == board and bool(board.call(&"is_replaying")), "a few frames later: still the same board, still replaying")
	var steps: int = _step_replay(board)
	_check(steps > 1, "the replay played to its end by the board's own steps (%d steps)" % steps)
	_check(_screen() == board, "the board is not reopened while it finished the replay")
	await _frames(6)
	var now: Control = _screen()
	_check(UiStyle.portrait_form() and not bool(_main.get(&"_flip_pending")), "then the form flipped (%s)" % _form())
	if not _check(_screen_id() == &"game" and now != null and now != board, "and the board was reopened"):
		return
	_hold_time(now)
	_check(int(_session_of(now).get(&"turn_index")) == 1, "upright, wave 2 is planned (%d)" % (int(_session_of(now).get(&"turn_index")) + 1))
	_check_board_focus(now, "after the replay")


# ----------------------------------------------------------------------------
# A pointer press held on an operator
# ----------------------------------------------------------------------------

func _mouse(at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)


func _test_pointer_held() -> void:
	_section("a pointer held on a piece: the flip waits for the release")
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null and UiStyle.portrait_form(), "the board is upright"):
		return
	_hold_time(board)
	var placed: Array = (board.call(&"get_resume_state") as Dictionary).get("current", [])
	var session: RefCounted = _session_of(board)
	var cell: Vector2i = Vector2i(-1, -1)
	var level_size: Vector2i = board.get(&"_grid_size")
	for y: int in level_size.y:
		for x: int in level_size.x:
			if cell.x < 0 and session.call(&"get_operator", Vector2i(x, y)) != null:
				cell = Vector2i(x, y)
	if not _check(cell.x >= 0 and not placed.is_empty(), "a piece is on the board (%s)" % cell):
		return
	var cells: Dictionary = board.get(&"_cells")
	var at: Vector2 = (cells[cell] as Control).get_global_rect().get_center()
	_mouse(at, true)
	await _frames(1)
	_check(bool(board.call(&"layout_flip_blocked")), "the press is down on %s" % cell)
	board.call(&"_process", 0.2)
	await _turn(LANDSCAPE)
	_check(_screen() == board and UiStyle.portrait_form(), "no flip while the press is down (%s)" % _form())
	board.call(&"_process", 0.1)
	await _frames(4)
	_check(_screen() == board and session.call(&"get_operator", cell) != null, "still the same board, the operator is not removed")
	_mouse(at, false)
	await _frames(6)
	var now: Control = _screen()
	_check(not UiStyle.portrait_form() and now != board and _screen_id() == &"game", "after the release the board flipped (%s)" % _form())
	if now == null or _screen_id() != &"game":
		return
	_hold_time(now)
	var after: Array = (now.call(&"get_resume_state") as Dictionary).get("current", [])
	_check(after.size() == placed.size() and _session_of(now).call(&"get_operator", cell) != null,
		"the operator is still on %s (%d operator(s), were %d)" % [cell, after.size(), placed.size()])
	_check_board_focus(now, "after the release")


# ----------------------------------------------------------------------------
# The rewind key held
# ----------------------------------------------------------------------------

func _rewind_key(pressed: bool) -> void:
	if pressed:
		Input.action_press(KeyBindings.REWIND)
	else:
		Input.action_release(KeyBindings.REWIND)
	var keys: Array[Key] = KeyBindings.active().all_keys(KeyBindings.REWIND)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keys[0]
	event.keycode = keys[0]
	event.pressed = pressed
	root.push_input(event)


func _test_rewind_held() -> void:
	_section("the rewind key held: the flip waits for the release")
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null and not UiStyle.portrait_form(), "the board is in the landscape form"):
		return
	_hold_time(board)
	var wave: int = int(_session_of(board).get(&"turn_index"))
	_check(wave == 1, "wave 2 is planned (%d)" % (wave + 1))
	var control: Object = board.get(&"_hud").get(&"rewind_control")
	# Only step() counts the hold: on a busy computer a few real frames were
	# enough to finish it.
	control.call(&"set_process", false)
	_rewind_key(true)
	await _frames(1)
	_check(bool(control.call(&"is_holding")) and bool(board.call(&"layout_flip_blocked")), "the rewind key is held")
	control.call(&"step", 0.3)
	await _turn(UPRIGHT)
	_check(_screen() == board and not UiStyle.portrait_form(), "no flip while it is held (%s)" % _form())
	control.call(&"step", 0.1)
	await _frames(4)
	_check(_screen() == board and int(_session_of(board).get(&"turn_index")) == wave and bool(control.call(&"is_holding")),
		"still the same board on wave %d, the hold still running" % (wave + 1))
	_rewind_key(false)
	await _frames(6)
	var now: Control = _screen()
	_check(UiStyle.portrait_form() and now != board and _screen_id() == &"game", "after the release the board flipped (%s)" % _form())
	if now == null or _screen_id() != &"game":
		return
	_hold_time(now)
	_check(int(_session_of(now).get(&"turn_index")) == wave - 1, "the release was a tap: one wave back, wave %d (%d)" % [wave, int(_session_of(now).get(&"turn_index")) + 1])
	_check_board_focus(now, "after the rewind")

	_section("a finger held on the Rewind button: the flip waits for the release")
	board = now
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	await _frames(2)
	wave = int(_session_of(board).get(&"turn_index"))
	_check(wave == 1 and UiStyle.portrait_form(), "upright, wave 2 is planned (%d)" % (wave + 1))
	control = board.get(&"_hud").get(&"rewind_control")
	control.call(&"set_process", false)
	var button: Control = control.get(&"rewind_button") as Control
	_mouse(button.get_global_rect().get_center(), true)
	await _frames(1)
	_check(bool(control.call(&"is_holding")) and bool(board.call(&"layout_flip_blocked")), "the Rewind button is held")
	control.call(&"step", 0.3)
	await _turn(LANDSCAPE)
	_check(_screen() == board and UiStyle.portrait_form(), "no flip while it is held (%s)" % _form())
	control.call(&"step", 0.1)
	await _frames(4)
	_check(_screen() == board and int(_session_of(board).get(&"turn_index")) == wave and bool(control.call(&"is_holding")),
		"still the same board on wave %d, the hold still running" % (wave + 1))
	_mouse(button.get_global_rect().get_center(), false)
	await _frames(6)
	now = _screen()
	_check(not UiStyle.portrait_form() and now != board and _screen_id() == &"game", "after the release the board flipped (%s)" % _form())
	if now == null or _screen_id() != &"game":
		return
	_hold_time(now)
	_check(int(_session_of(now).get(&"turn_index")) == wave - 1, "the release was a tap: one wave back, wave %d (%d)" % [wave, int(_session_of(now).get(&"turn_index")) + 1])
	_check_board_focus(now, "after the rewind")


# ----------------------------------------------------------------------------
# During the end banner
# ----------------------------------------------------------------------------

func _test_end_banner() -> void:
	_section("a flip during the end banner waits, then the result screen")
	await _turn(UPRIGHT)
	var board: Control = await _open_level()
	if not _check(board != null and UiStyle.portrait_form(), "level %d is open upright" % LEVEL):
		return
	var session: RefCounted = _session_of(board)
	var guard: int = 0
	while not bool(session.get(&"is_finished")) and guard < 20:
		guard += 1
		board.call(&"play_solution_step")
		board.call(&"start_pulse")
		if not bool(session.get(&"is_finished")):
			board.call(&"skip_replay")
	_step_replay(board)
	_check(bool(board.call(&"is_ending")) and not bool(board.call(&"is_replaying")), "the end banner is showing")
	var stars: int = int(session.get(&"stars"))
	await _turn(LANDSCAPE)
	_check(_screen() == board and UiStyle.portrait_form(), "no flip during the banner (%s)" % _form())
	var steps: int = 0
	while _screen() == board and steps < STEP_GUARD:
		board.call(&"_process", STEP_SEC)
		steps += 1
		await _frames(1)
	await _frames(6)
	_check(_screen_id() == &"level_complete" and not UiStyle.portrait_form(), "the banner ran out, then the result screen opened in the landscape form (%s, %s)" % [_screen_id(), _form()])
	var params: Dictionary = _main.get(&"current_params")
	_check(int(params.get("level_number", 0)) == LEVEL and int(params.get("stars", -1)) == stars, "it shows that attempt (%s stars)" % params.get("stars"))


## RETRY (first world, Task 5.4): on level 1 (stars by pieces) a miss keeps
## the board. A flip during its end banner waits; when the banner ends the
## board plans again with the Kin kept, and then it flips: the reopened
## board has the Kin and the miss line, never the result screen; and back.
func _test_miss_flip() -> void:
	_section("a miss on level 1: the flip waits, then the board comes back with the pieces")
	await _turn(UPRIGHT)
	await _navigate(&"game", {"level_number": 1})
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null and UiStyle.portrait_form(), "level 1 is open upright"):
		return
	board.call(&"close_dialog")
	_hold_time(board)
	await _frames(2)
	var cell: Vector2i = Vector2i(0, 2)
	board.call(&"place_operator_at", cell, GameTypes.OpType.ADDER, GameTypes.DIR_DOWN)
	board.call(&"start_pulse")
	_step_replay(board)
	_check(bool(board.call(&"is_ending")), "the miss's end banner is showing")
	await _turn(LANDSCAPE)
	_check(_screen() == board and UiStyle.portrait_form(), "no flip during the banner (%s)" % _form())
	var steps: int = 0
	while _screen() == board and steps < STEP_GUARD:
		board.call(&"_process", STEP_SEC)
		steps += 1
		await _frames(1)
	await _frames(6)
	var now: Control = _screen()
	_check(_screen_id() == &"game" and now != board and not UiStyle.portrait_form(),
		"the banner ran out, then the board was reopened in the landscape form, not the result screen (%s, %s)" % [_screen_id(), _form()])
	if _screen_id() != &"game" or now == null:
		return
	_hold_time(now)
	_check_miss_board(now, "landscape", cell)
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var next: Control = _screen()
		if not _check(went == form and _screen_id() == &"game" and next != now, "-> %s: the board was reopened" % form):
			return
		_hold_time(next)
		_check_miss_board(next, "-> %s" % form, cell)
		now = next
	await _turn(LANDSCAPE)


## RETRY: the board after level 1's miss: the Kin on `cell` facing down,
## planning, and the miss line on the status line.
func _check_miss_board(board: Control, where: String, cell: Vector2i) -> void:
	var session: RefCounted = _session_of(board)
	var kin: Object = session.call(&"get_operator", cell) if session != null else null
	var line: String = str(board.get_node("HUD").call(&"status_text"))
	_check(kin != null and kin.get(&"dir") == GameTypes.DIR_DOWN and StringName(session.get(&"phase")) == &"plan",
		"%s: the Kin is on %s facing down and the board plans" % [where, cell])
	_check(line.begins_with("0 of 2: 2 short.") and int(board.call(&"misses_this_visit")) == 1,
		"%s: the miss line is on the status line ('%s')" % [where, line])


# ----------------------------------------------------------------------------
# Result screen, Settings, tutorial, play data question
# ----------------------------------------------------------------------------

func _test_result_tab() -> void:
	_section("the result screen with \"What happened\" open")
	# A failure: the level played with nothing placed.
	var board: Control = await _open_level()
	if not _check(board != null, "level %d is open" % LEVEL):
		return
	var session: RefCounted = _session_of(board)
	var guard: int = 0
	while not bool(session.get(&"is_finished")) and guard < 20:
		guard += 1
		board.call(&"start_pulse")
		board.call(&"skip_replay")
	board.call(&"_go_level_complete")
	await _frames(6)
	var screen: Control = _screen()
	if not _check(_screen_id() == &"level_complete" and screen != null, "the result screen of a failure is open"):
		return
	_check(bool(screen.call(&"open_tab", &"mistakes")) and screen.call(&"current_tab") == &"mistakes", "\"What happened\" is open")
	await _frames(2)
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		_check(went == form and _screen_id() == &"level_complete" and now != screen, "-> %s: the result screen was reopened" % form)
		_check(now.call(&"current_tab") == &"mistakes", "-> %s: \"What happened\" is still open (%s)" % [form, now.call(&"current_tab")])
		var want: Control = now.get(&"_primary_button") as Control
		_check(want != null and _focus() == want, "-> %s: the focus is on the main button (%s)" % [form, _focus()])
		screen = now


func _test_settings_tab() -> void:
	_section("Settings on the fourth tab")
	await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
	var screen: Control = _screen()
	if not _check(_screen_id() == &"settings" and screen != null, "Settings is open"):
		return
	_check(bool(screen.call(&"select_tab", 3)) and int(screen.call(&"current_tab_index")) == 3, "tab 4 (%s) is selected" % screen.call(&"current_tab"))
	await _frames(2)
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		_check(went == form and _screen_id() == &"settings" and now != screen, "-> %s: Settings was reopened" % form)
		_check(int(now.call(&"current_tab_index")) == 3, "-> %s: tab 4 is still selected (%d)" % [form, int(now.call(&"current_tab_index")) + 1])
		var want: Control = now.call(&"_first_control", 3) as Control
		_check(want != null and _focus() == want, "-> %s: the focus is on the tab's first control (%s)" % [form, _focus()])
		screen = now


## Spec 15.30: a flip while level 35's cue is on the status line keeps it.
func _test_cue_flip() -> void:
	_section("level 35's cue across a flip")
	await _navigate(&"game", {"level_number": 35})
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null and bool(board.call(&"is_cue_shown")), "level 35 shows its cue"):
		return
	_hold_time(board)
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		if not _check(went == form and _screen_id() == &"game" and now != board, "-> %s: the board was reopened" % form):
			return
		_hold_time(now)
		_check(bool(now.call(&"is_cue_shown")), "-> %s: the cue is still on the status line" % form)
		board = now


## Simpler start: a guided level 1 keeps its glow, its armed Kin, the
## cursor and the facing across a flip (until the first placement only).
func _test_guided_flip() -> void:
	_section("a guided level 1 across a flip")
	await _turn(LANDSCAPE)
	await _navigate(&"game", {"level_number": 1})
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null, "level 1 opens"):
		return
	board.call(&"close_dialog")
	_hold_time(board)
	await _frames(2)
	var glow: Vector2i = board.call(&"guide_cell")
	var armed: int = int(board.call(&"get_armed_operator"))
	_check(glow != GameBoardScript.NO_CELL and armed == GameTypes.OpType.ADDER and board.get(&"_cursor") == glow,
		"landscape: the glow is on %s, the Kin is armed (%d), the cursor is on the glow (%s)" % [glow, armed, board.get(&"_cursor")])
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		if not _check(went == form and _screen_id() == &"game" and now != board, "-> %s: the board was reopened" % form):
			break
		_hold_time(now)
		_check(now.call(&"guide_cell") == glow, "-> %s: the glow is on the same cell (%s)" % [form, now.call(&"guide_cell")])
		_check(int(now.call(&"get_armed_operator")) == armed, "-> %s: the Kin is still armed (%d)" % [form, int(now.call(&"get_armed_operator"))])
		_check(now.get(&"_cursor") == glow, "-> %s: the cursor is on the glow (%s)" % [form, now.get(&"_cursor")])
		_check(now.call(&"place_facing") == GameTypes.DIR_RIGHT, "-> %s: the Kin is placed facing right (%s)" % [form, now.call(&"place_facing")])
		_check_board_focus(now, "-> %s" % form)
		board = now


func _test_tutorial_step() -> void:
	_section("level 24's tutorial at step 3")
	# Spec 15.30 (simpler start): no level opens its tutorial by itself; the
	# Tutorial key opens it. Level 24's has three steps. Every tutorial is
	# marked seen, so the first visit (spec 15.40) does not open it first.
	_save.call(&"reset_tutorials")
	_save.call(&"mark_all_tutorials_seen")
	await _navigate(&"game", {"level_number": 24})
	var board: Control = _screen()
	if board != null:
		board.call(&"request_tutorial", &"key")
	if not _check(_screen_id() == &"game" and board != null and bool(board.call(&"is_tutorial_open")), "level 24's tutorial opens on request"):
		return
	_hold_time(board)
	var tutorial: Object = board.call(&"get_tutorial")
	tutorial.call(&"next")
	tutorial.call(&"next")
	await _frames(2)
	_check(int(tutorial.call(&"step_index")) == 2, "step 3 is shown (%d)" % (int(tutorial.call(&"step_index")) + 1))
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		if not _check(went == form and _screen_id() == &"game" and now != board, "-> %s: the board was reopened" % form):
			return
		_hold_time(now)
		var open: bool = bool(now.call(&"is_tutorial_open"))
		var step: int = int((now.call(&"get_tutorial") as Object).call(&"step_index")) if open else -1
		_check(open and step == 2, "-> %s: the tutorial is open at step 3 (%d)" % [form, step + 1])
		# The action log (spec 15.28): the tutorial was opened once.
		var kinds: Array = _log_kinds(_log_events(now))
		_check(kinds.count("tut_open") == 1 and kinds.count("tut_step") == 3 and kinds.count("tut_close") == 0 and kinds[-1] == "flip",
			"-> %s: the flip adds no second tut_open and no tut_step to the action log (%s)" % [form, kinds])
		_check_board_focus(now, "-> %s" % form)
		board = now


func _test_consent() -> void:
	_section("the title with the play data question open")
	await _navigate(&"title")
	var screen: Control = _screen()
	if not _check(_screen_id() == &"title" and screen != null, "the title is open"):
		return
	screen.call(&"show_consent")
	await _frames(2)
	_check(screen.call(&"consent_dialog") != null, "the play data question is shown")
	var visit: int = int(screen.get(&"stage_visit"))
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		_check(went == form and _screen_id() == &"title" and now != screen, "-> %s: the title was reopened" % form)
		_check(int(now.get(&"stage_visit")) == visit, "-> %s: a flip is not a new visit (stage visit %d, was %d)" % [form, int(now.get(&"stage_visit")), visit])
		var dialog: Object = now.call(&"consent_dialog")
		_check(dialog != null, "-> %s: the question is shown again" % form)
		var buttons: Array = dialog.get(&"buttons") if dialog != null else []
		_check(not buttons.is_empty() and _focus() == buttons[0], "-> %s: the focus is on its first button (%s)" % [form, _focus()])
		screen = now
	# Spec 15.28, 4.4: the age card, the choices card at its age question and
	# the terms card come back as they were, focus on No / No / Keep.
	for spec: Array in [[&"age", &"", &"age", "AgeNoButton"], [&"choices", &"detailed", &"age", "AgeNoButton"], [&"terms", &"", &"terms", "KeepButton"]]:
		await _navigate(&"title")
		screen = _screen()
		screen.call(&"show_consent", spec[0], spec[1])
		await _frames(2)
		var first: Object = screen.call(&"consent_dialog")
		_check(first != null and StringName(first.call(&"view")) == spec[2], "%s card: shows %s" % [spec[0], spec[2]])
		for form: String in ["portrait", "landscape"]:
			var went: String = await _flip()
			var now: Control = _screen()
			var dialog: Object = now.call(&"consent_dialog")
			_check(went == form and dialog != null and StringName(dialog.call(&"view")) == spec[2],
				"%s card -> %s: the same question is shown again" % [spec[0], form])
			_check(_focus() != null and str(_focus().name) == spec[3], "%s card -> %s: the focus is on %s (%s)" % [spec[0], form, spec[3], _focus()])
		var last: Object = _screen().call(&"consent_dialog")
		if last != null and spec[1] != &"":
			_check(StringName(last.get(&"age_for")) == spec[1], "%s card: the choice waiting for the age survives" % spec[0])


## Follow me (spec 15.30 as amended 2026-12-11): a flip reopens the board
## with "follow_shown" in its resume state, so the still marks and the
## cells' notes are there at once and the demo neither plays nor is
## announced a second time. A flip is not held back by the animation.
func _test_follow_flip() -> void:
	_section("follow me on level 14 across a flip")
	const FIRST: Vector2i = Vector2i(2, 2)
	const SECOND: Vector2i = Vector2i(2, 0)
	await _turn(LANDSCAPE)
	_save.call(&"reset_tutorials")
	_save.call(&"mark_all_tutorials_seen")
	_save.call(&"note_fail", 14)
	if not _check(int(_save.call(&"get_stars", 14)) == 0 and int(_save.call(&"get_fails", 14)) == 1, "level 14 has one try that was not won and no star"):
		return
	var said: Array[String] = []
	var listen: Callable = func(text: String) -> void:
		if text.begins_with("Follow me."):
			said.append(text)
	_events.connect(&"announce", listen)
	await _navigate(&"game", {"level_number": 14})
	var board: Control = _screen()
	if not _check(_screen_id() == &"game" and board != null and not UiStyle.portrait_form(), "level 14 opens in landscape"):
		_events.disconnect(&"announce", listen)
		return
	_hold_time(board)
	# The demo starts once the game has been quiet for FOLLOW_QUIET_SEC (the
	# entry line and the cue are heard first): the board's own frames may
	# have run part of it; the rest and one frame more by hand.
	var quiet: float = GameBoardScript.FOLLOW_QUIET_SEC
	while quiet > -1.0 / 60.0 and not bool(board.call(&"follow_hold")):
		board.call(&"_process", 1.0 / 60.0)
		quiet -= 1.0 / 60.0
	_check(bool(board.call(&"follow_active")) and bool(board.call(&"follow_hold")) and (board.call(&"follow_steps_now") as Array).size() == 2,
		"landscape: the demo's animation plays (%d steps)" % (board.call(&"follow_steps_now") as Array).size())
	_check(said.size() == 1 and (board.call(&"follow_marks_now") as Array).size() == 2, "landscape: one announcement, two marks (%s)" % [said])
	_check(not bool(board.call(&"layout_flip_blocked")), "the animation does not hold a flip back")
	var marks: int = 2
	for form: String in ["portrait", "landscape"]:
		var went: String = await _flip()
		var now: Control = _screen()
		if not _check(went == form and _screen_id() == &"game" and now != board, "-> %s: the board was reopened" % form):
			break
		_hold_time(now)
		now.call(&"_process", 0.5)
		var shown: Array = now.call(&"follow_marks_now")
		_check(bool(now.call(&"follow_active")) and shown.size() == marks, "-> %s: the marks are kept (%d, want %d)" % [form, shown.size(), marks])
		_check(not bool(now.call(&"follow_hold")) and (now.call(&"follow_pose") as Dictionary).is_empty() and (now.call(&"follow_steps_now") as Array).is_empty(),
			"-> %s: no animation plays again" % form)
		_check(StringName(_pacer_of(now).call(&"hold_reason")) != &"follow", "-> %s: the clock is not held for it ('%s')" % [form, _pacer_of(now).call(&"hold_reason")])
		_check(said.size() == 1, "-> %s: no second announcement (%d)" % [form, said.size()])
		var cells: Dictionary = now.get(&"_cells")
		var note: String = (cells[SECOND] as Control).accessibility_description
		_check(note.ends_with("Follow me: place the Kin here, facing down."), "-> %s: the cell's note is there ('%s')" % [form, note])
		var resume: Dictionary = now.call(&"get_resume_state")
		_check(resume.get("follow_shown") == 0, "-> %s: the resume state still says wave 1's demo was shown (%s)" % [form, str(resume.get("follow_shown"))])
		_check_board_focus(now, "-> %s" % form)
		if form == "portrait":
			# One Kin of the two is placed: the next flip keeps it and one mark.
			_check(bool(now.call(&"place_operator_at", FIRST)) and (now.call(&"follow_marks_now") as Array).size() == 1,
				"-> portrait: one Kin placed, one mark left")
			marks = 1
		else:
			_check(_session_of(now).call(&"get_operator", FIRST) != null, "-> landscape: the placed Kin is kept")
		board = now
	_events.disconnect(&"announce", listen)
	_save.call(&"reset_tutorials")
	_save.call(&"mark_all_tutorials_seen")


# ----------------------------------------------------------------------------
# A hint on screen
# ----------------------------------------------------------------------------

## What a hint on screen is: its press and pips, the count of presses, the
## framed cell, the first sentence of the help line (what follows it names
## Pulse or the Observer, whichever the form shows) and why time stands still.
func _hint_state(board: Control) -> Dictionary:
	var hud: Object = board.get_node(^"HUD")
	return {
		"visible": bool(board.call(&"is_hint_visible")),
		"tier": int((board.call(&"get_hint") as Dictionary)["tier"]),
		"pips": (hud.get(&"hint_button") as Control).get_node(^"HintPips").get(&"pips"),
		"used": int(_session_of(board).get(&"hints_used")),
		"framed": board.call(&"follow_frame_cell"),
		"says": str(hud.call(&"status_text")).get_slice(".", 0),
		"hold": StringName(_pacer_of(board).call(&"hold_reason")),
	}


## A player who turns the phone to see the board better keeps the hint they
## asked for (owner's go-ahead 2026-12-25; before it went away unsaid).
func _test_hint_flip() -> void:
	_section("an open hint on level %d across a flip" % LEVEL)
	await _turn(LANDSCAPE)
	var board: Control = await _open_level()
	if not _check(board != null, "level %d opens" % LEVEL):
		return
	var said: Array[String] = []
	var listen: Callable = func(text: String) -> void: said.append(text)
	_events.connect(&"announce", listen)
	# [what is done, the press then on screen, how often Hint was used]
	for step: Array in [["press 1", HintPlanner.TIER_BROAD, 1], ["press 2", HintPlanner.TIER_CELL, 2], ["press 3", HintPlanner.TIER_EXACT, 3],
			["the moves made under it", HintPlanner.TIER_SOLVED, 3], ["put away, and asked again", HintPlanner.TIER_SOLVED, 4]]:
		if step[0] == "the moves made under it":
			board.call(&"play_solution_step")
		else:
			if step[2] == 4:
				board.call(&"hide_hint", "player")
			board.call(&"show_hint")
		var before: Dictionary = _hint_state(board)
		_check(before["visible"] and before["tier"] == step[1] and before["used"] == step[2] and before["hold"] == &"hint",
			"%s: a hint is on screen (%s)" % [step[0], before])
		# What the moves changed in the hint is said at the end of the frame.
		await _frames(1)
		said.clear()
		var went: String = await _flip()
		var now: Control = _screen()
		if not _check(_screen_id() == &"game" and now != null and now != board, "-> %s: the board was reopened" % went):
			break
		_hold_time(now)
		var after: Dictionary = _hint_state(now)
		_check(after == before, "-> %s: the same hint is on screen (%s, was %s)" % [went, after, before])
		if step[1] == HintPlanner.TIER_EXACT:
			_check(now.get(&"_cursor") == after["framed"], "-> %s: Enter works on the framed cell, as before (%s)" % [went, now.get(&"_cursor")])
		_check(said.filter(func(text: String) -> bool: return text.contains("Hint")).is_empty(), "-> %s: it is not said a second time (%s)" % [went, said])
		_check_board_focus(now, "-> %s" % went)
		board = now
	_events.disconnect(&"announce", listen)
	var kinds: Array = _log_kinds(_log_events(board))
	_check(kinds.count("hint") == 4 and kinds.count("flip") == 5 and kinds.count("hint_close") == 1,
		"the log: four presses, five flips, and the one the player put away (%s)" % [kinds])
	_check(int(board.call(&"show_hint")) == HintPlanner.TIER_NONE and not bool(board.call(&"is_hint_visible")), "the next press goes on from there: it puts the hint away")


## The board's action log (spec 15.28): its events, and their kinds.
func _log_events(board: Control) -> Array:
	var actions: Object = board.call(&"get_action_log") if board != null and board.has_method(&"get_action_log") else null
	return actions.call(&"events") if actions != null else []


func _log_kinds(events: Array) -> Array:
	var kinds: Array = []
	for event: Variant in events:
		kinds.append((event as Dictionary).get("k", "?"))
	return kinds
