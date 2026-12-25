extends SceneTree
## End-to-end test of the whole game, headless, through the real Main scene.
##
##   godot --headless --path . --script res://tests/ui/test_full_game.gd
##
## Boots res://src/main/main.tscn with the real autoloads and plays the game
## the way a keyboard player does, screen by screen:
##   1. For EVERY level (LevelManager.get_level_count()): title -> "Level
##      select" -> the level's card -> game board (on a save with no star the
##      title has no Levels button, so level 1 opens through Play). What the board shows at
##      the start follows the tutorial policy (spec 15.30, 15.40: every
##      tutorial opens on the level's first visit, but the first stretch 2-10
##      opens onto the board with its cue, first world Task 6.4;
##      TutorialPolicy with
##      the scratch save's facts): an opened tutorial is closed with Escape
##      or its Skip button, a cue level shows its cue. Only level 1 is first
##      visited from its card: every later level's first visit is the "Next
##      level" press of the level before (its tutorial opens there and is
##      seen; on the first stretch its cue shows), so its card start shows
##      the cue or nothing; each turn
##      applies the stored solution (play_solution_step) and starts the pulse
##      with the key bound to "start_pulse"; the replay is skipped. The level
##      must be won, the result screen must show the right stars, the progress
##      must be saved and the next level unlocked; "Next level" must open it.
##      Expected score and stars are NOT hard-coded: they come from playing the
##      level file's own solution headlessly (GameSession) at run time, so the
##      test follows level redesigns.
##      One level is played with reduced motion (replays run on their own,
##      the board moves on by itself), one with high contrast + font scale 2.0
##      + a colour-blind mode (the shell and the board share one palette;
##      the title is the Dark Stage: Play the filled pill with a focus ring
##      apart from its fill, the other menu buttons glass pills).
##   2. A deliberate failure (no operators placed) on FAILURE_LEVEL, a score
##      level (a miss on a pieces level keeps the board, RETRY): the result
##      screen shows "What happened", and "Retry with notes on the board"
##      opens the board with the markers.
##   2b. Two fails (spec 15.30): level 11 (its tutorial already seen on its
##      first visit in pass 1, and won there) played from the title twice with
##      nothing placed; the third fresh start opens nothing, because the level
##      has been won; with its stars taken out of the scratch save the next
##      one opens its tutorial again, once, and its Skip button closes it.
##   3. Settings round trip from the board: a key is rebound in the Controls
##      section, Back returns to the same playthrough, and the new key works
##      on the board while the old one does not.
##   4. godot-aria: the game runs with the addon's autoload removed, and with
##      its web behaviour simulated (a child node on every Button, Range and
##      Label), and src/ui/aria_support.gd copies the accessibility names onto
##      those nodes.
## Any engine or script error logged during the run fails it.
##
## Exit code = number of failed checks (capped at 100; 99 = the run hung).
##
## The player's data is never touched: SaveManager and SettingsManager point at
## scratch files for the run, settings are changed in memory and put back, and
## the run checks at the end that the player's settings file is unchanged.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const ScoreManager := preload("res://src/systems/score_manager.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const Shell := preload("res://src/main/main.gd")
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_full_game_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_full_game_settings.cfg"
const WATCHDOG_SEC: float = 170.0
## Level played with reduced motion / with high contrast (when they exist).
const REDUCED_MOTION_LEVEL: int = 11
const HIGH_CONTRAST_LEVEL: int = 12
## The deliberate failure's level (pass 2): the first score level with "What
## happened" whose fails the two-fails pass (level 11) does not count.
const FAILURE_LEVEL: int = 12


## Counts engine errors (not warnings) logged during the run.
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


## Stands in for godot-aria's AccessibleNode on the web: the addon adds one
## to every Button, Range and Label (see aria_support.gd).
class FakeAriaModule:
	extends Node
	var label: String = ""
	var props: Dictionary = {}

	func update_property(prop_name: String, prop_value: Variant) -> void:
		props[prop_name] = prop_value


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null

var _events: Node = null
var _settings: Node = null
var _save: Node = null
var _levels: Node = null
var _main: Control = null
var _bindings: KeyBindings = null
var _fake_modules: int = 0
## What the next level start should show (spec 15.30), read before its card
## is pressed: TutorialPolicy.SHOW_TUTORIAL / SHOW_CUE / SHOW_NONE.
var _expect_start: StringName = &"tutorial"


func _initialize() -> void:
	# This test taps faster than a person can.
	TapGuard.off = true
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds (a script error stopped it?)" % int(WATCHDOG_SEC))
	_print_errors()
	quit(99)


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

func _check(condition: bool, what: String) -> bool:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)
	return condition


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


## An input action (press and release) through the root viewport.
func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## A real key press and release (physical key) through the root viewport.
func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
	await _frames(2)


## The first key the player has bound to `action` (KEY_NONE when none).
func _bound_key(action: StringName) -> Key:
	var keys: Array[Key] = _bindings.all_keys(action)
	return keys[0] if not keys.is_empty() else KEY_NONE


## A left click at a point of the screen.
func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)
	await _frames(2)


## Presses a button the keyboard way: focus, then Enter (ui_accept).
func _press(button: Button, what: String) -> bool:
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "%s is shown and enabled" % what):
		return false
	button.grab_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	return true


func _screen_id() -> StringName:
	var id: Variant = _main.get(&"current_screen_id")
	return id if id is StringName else &""


func _screen() -> Node:
	var node: Variant = _main.get(&"current_screen")
	return node if node is Node else null


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _find_button(node_name: String) -> Button:
	return _find(node_name) as Button


## Waits until `condition` is true or `seconds` pass. Returns the condition.
func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


## Changes an accessibility setting in memory and tells the listeners.
func _set_setting(property: StringName, key: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal(&"setting_changed", key, value)


func _print_errors() -> void:
	if _catcher == null:
		return
	for message: String in _catcher.messages:
		print("        error: %s" % message)


func _level_path(n: int) -> String:
	return str(_levels.call(&"get_level_path", n))


## Plays the level file's own stored solution headlessly: what the board
## must reproduce. {outcome, score, stars, star_2, star_3, ok}.
func _expected(n: int) -> Dictionary:
	var level: LevelData = LevelData.load_from_file(_level_path(n))
	if level == null or not level.is_valid():
		return {"ok": false}
	var session: GameSession = GameSession.create(level)
	var guard: int = 0
	while session != null and not session.is_finished and guard < 64:
		guard += 1
		if session.phase == GameSession.PHASE_RESOLVED:
			session.begin_plan()
		session.apply_actions(session.solution_actions_for_current_turn())
		if session.resolve_pulse() == null:
			break
	if session == null or not session.is_finished:
		return {"ok": false}
	return {
		"ok": true, "outcome": session.outcome, "score": session.score, "stars": session.stars,
		"star_2": level.star_2, "star_3": level.star_3,
	}


func _board() -> Control:
	return _screen() as Control if _screen_id() == &"game" else null


func _session_of(board: Control) -> GameSession:
	return board.get(&"session") as GameSession if board != null else null


func _layout_of(session: GameSession) -> Array:
	var layout: Array = []
	for op: OperatorBase in session.operators_placed():
		layout.append([op.type, op.pos, op.dir])
	return layout


## What a fresh start of level `n` shows now (spec 15.30), from the saved
## tutorial facts of the scratch save and the level file.
func _policy_for(n: int) -> StringName:
	var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n])
	var has_tutorial: bool = level.tutorial.has_steps() or not level.intro.strip_edges().is_empty()
	return TutorialPolicy.at_start(n, bool(_save.call(&"tutorial_seen", n)), int(_save.call(&"get_fails", n)), bool(_save.call(&"tutorial_popped", n)), has_tutorial, level.has_cue(), int(_save.call(&"get_stars", n)))


## Closes whatever the board shows at level start (tutorial or intro panel).
## `use_skip`: the tutorial's Skip button instead of Escape.
## Spec 15.30: what the start shows follows TutorialPolicy with the saved
## facts read before the card was pressed (_expect_start).
func _close_start_panel(board: Control, n: int, use_skip: bool) -> void:
	var session: GameSession = _session_of(board)
	var has_tutorial: bool = session.level.tutorial.has_steps()
	var has_intro: bool = not session.level.intro.strip_edges().is_empty()
	if _expect_start != TutorialPolicy.SHOW_TUTORIAL:
		_check(not board.call(&"is_dialog_open"), "level %d: no tutorial opens on this start (%s)" % [n, _expect_start])
		_check(board.call(&"is_cue_shown") == (_expect_start == TutorialPolicy.SHOW_CUE), "level %d: the cue is %s" % [n, "shown" if _expect_start == TutorialPolicy.SHOW_CUE else "not shown"])
	elif has_tutorial:
		_check(board.call(&"is_tutorial_open"), "level %d: the tutorial opens at level start" % n)
		var skip: Button = board.find_child("SkipButton", true, false) as Button
		if use_skip and skip != null:
			await _press(skip, "level %d: the tutorial's Skip button" % n)
		else:
			await _key(KEY_ESCAPE)
		_check(not board.call(&"is_tutorial_open"), "level %d: the tutorial closed (%s)" % [n, "Skip" if use_skip else "Escape"])
	elif has_intro:
		_check(board.call(&"is_dialog_open"), "level %d: the intro panel opens at level start" % n)
		await _key(KEY_ESCAPE)
		_check(not board.call(&"is_dialog_open"), "level %d: Escape closes the intro panel" % n)
	_check(_screen_id() == &"game" and not board.call(&"is_dialog_open"), "level %d: the board is ready to play" % n)
	var focus: Control = root.gui_get_focus_owner()
	_check(focus != null and board.is_ancestor_of(focus), "level %d: keyboard focus is on the board (%s)" % [n, focus.name if focus != null else "none"])


## title -> Level select -> card n -> board. Returns the board or null.
func _open_level_from_title(n: int) -> Control:
	if _screen_id() != &"title":
		_check(false, "level %d: starts from the title screen (on '%s')" % [n, _screen_id()])
		return null
	var levels: Button = _find_button("LevelSelectButton")
	if levels != null and not levels.visible:
		# No star yet: the title shows no Levels button (spec "simpler
		# start"), and Play starts the next level, which is level 1.
		_check(n == 1 and String(_screen().call(&"play_subline")).begins_with("Level 1 "), "level %d: a save with no star opens level 1 through Play" % n)
		_expect_start = _policy_for(n)
		if not await _press(_find_button("PlayButton"), "title: Play"):
			return null
	else:
		if not await _press(levels, "title: Level select"):
			return null
		_check(_screen_id() == &"level_select", "level %d: title -> level select" % n)
		var card: Button = _find_button("Level_%02d" % n)
		_expect_start = _policy_for(n)
		if not await _press(card, "level select: the card of level %d" % n):
			return null
	await _frames(2)
	var board: Control = _board()
	if not _check(board != null and int(board.get(&"level_number")) == n, "level %d: level select -> game board for level %d" % [n, n]):
		return null
	_check(_session_of(board) != null, "level %d: the board has a session" % n)
	return board


## Plays the stored solution turn by turn through the board: solution
## actions, the bound pulse key, skipped replay (or a real replay when
## `real_replay`). Returns true when the session finished.
func _play_solution(board: Control, n: int, real_replay: bool) -> bool:
	var session: GameSession = _session_of(board)
	var pulse_key: Key = _bound_key(KeyBindings.PULSE)
	var guard: int = 0
	while not session.is_finished and guard < 64:
		guard += 1
		var turn: int = session.turn_index
		if not board.call(&"play_solution_step"):
			_check(false, "level %d turn %d: play_solution_step() (%s)" % [n, turn + 1, session.last_action_error])
			return false
		await _key(pulse_key)
		if not _check(session.turn_index == turn + 1, "level %d turn %d: the pulse key starts the pulse" % [n, turn + 1]):
			return false
		if real_replay:
			var done: bool = await _wait_until(func() -> bool: return not board.call(&"is_replaying"), 15.0)
			_check(done, "level %d turn %d: the replay finishes on its own" % [n, turn + 1])
		else:
			board.call(&"skip_replay")
		await process_frame
	return session.is_finished


## From any screen back to the title with the real keys / buttons.
func _back_to_title() -> void:
	var guard: int = 0
	while _screen_id() == &"game" and guard < 4:
		guard += 1
		await _key(KEY_ESCAPE)
	if _screen_id() == &"level_complete":
		await _press(_find_button("LevelSelectButton"), "result: Level select")
	if _screen_id() == &"level_select":
		await _press(_find_button("BackButton"), "level select: Back")
	_check(_screen_id() == &"title", "back on the title screen (on '%s')" % _screen_id())


# ----------------------------------------------------------------------------
# Run
# ----------------------------------------------------------------------------

func _run() -> void:
	print("")
	print("=== full game test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)

	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	for pair: Array in [["GameEvents", _events], ["SettingsManager", _settings], ["SaveManager", _save], ["LevelManager", _levels]]:
		_check(pair[1] != null, "autoload %s is in the tree" % str(pair[0]))
	# A parse error in an autoload script happens before this run's logger
	# exists: the autoload is then simply missing.
	var audio: Node = root.get_node_or_null("AudioManager")
	var audio_init: Node = root.get_node_or_null("AudioInit")
	_check(audio != null and audio.has_method(&"play") and audio.has_method(&"set_sfx_volume"), "autoload AudioManager is in the tree with its script")
	_check(audio_init != null and audio_init.get_script() != null, "autoload AudioInit is in the tree with its script")
	if _failures > 0:
		quit(_failures)
		return

	# --- keep the player's data out of it -------------------------------------
	var real_save_path: String = _save.get(&"save_path")
	var real_unlock_all: bool = _save.get(&"unlock_all")
	var real_settings: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode", &"sr_announcements"]:
		real_settings[property] = _settings.get(property)
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(SCRATCH_SAVE)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", false)
	var real_settings_path: String = _settings.get(&"settings_path")
	var real_settings_exists: bool = FileAccess.file_exists(real_settings_path)
	var real_settings_text: String = FileAccess.get_file_as_string(real_settings_path) if real_settings_exists else ""
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_bindings = _settings.get(&"key_bindings") as KeyBindings
	_check(_bindings != null and _bindings.is_all_default(), "the run starts from the default keys")
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"reduced_motion", false)
	_settings.set(&"color_blind_mode", &"off")
	_settings.set(&"sr_announcements", true)

	# --- boot -----------------------------------------------------------------
	_section("boot")
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_check(packed != null, "main.tscn loads")
	if packed == null:
		quit(_failures)
		return
	_main = packed.instantiate() as Control
	root.add_child(_main)
	await _frames(3)
	_check(_screen_id() == &"title", "the game starts on the title screen")
	_check(_save.call(&"total_stars") == 0, "the scratch save starts empty")

	await _test_all_levels()
	await _test_failure_and_mistakes()
	await _test_two_fails()
	await _test_aria_absent()
	await _test_aria_simulated()

	# --- tidy up ----------------------------------------------------------------
	_section("teardown")
	_main.queue_free()
	await _frames(2)
	_bindings.reset_all()
	for property: StringName in real_settings:
		_settings.set(property, real_settings[property])
	_save.set(&"unlock_all", real_unlock_all)
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(SCRATCH_SAVE)
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(SCRATCH_SETTINGS)
	var settings_text_now: String = FileAccess.get_file_as_string(real_settings_path) if FileAccess.file_exists(real_settings_path) else ""
	_check(FileAccess.file_exists(real_settings_path) == real_settings_exists and settings_text_now == real_settings_text, "the player's settings file is untouched")

	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	_print_errors()
	OS.remove_logger(_catcher)
	print("")
	print("=== full game: %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# 1. Every level, title to result
# ----------------------------------------------------------------------------

func _test_all_levels() -> void:
	var count: int = int(_levels.call(&"get_level_count"))
	_check(count >= 1, "LevelManager knows %d levels" % count)
	for n: int in range(1, count + 1):
		_section("level %d" % n)
		if not _levels.call(&"has_level", n):
			_check(false, "level %d: its file exists" % n)
			continue
		var expected: Dictionary = _expected(n)
		if not _check(bool(expected.get("ok", false)), "level %d: its stored solution plays headlessly" % n):
			continue
		var wanted_stars: int = expected["stars"]
		var wanted_score: int = expected["score"]
		_check(expected["outcome"] == GameTypes.OUTCOME_WIN, "level %d: the stored solution wins headlessly" % n)
		_check(wanted_stars == ScoreManager.stars_for_score(wanted_score, true, expected["star_2"], expected["star_3"]), "level %d: %d stars for %d points matches the file's thresholds" % [n, wanted_stars, wanted_score])
		_check(_save.call(&"is_unlocked", n), "level %d: unlocked by the levels before it" % n)

		var reduced: bool = n == REDUCED_MOTION_LEVEL
		var contrast: bool = n == HIGH_CONTRAST_LEVEL
		if reduced:
			_set_setting(&"reduced_motion", &"reduced_motion", true)
		if contrast:
			_set_setting(&"high_contrast_mode", &"high_contrast", true)
			_set_setting(&"font_scale", &"font_scale", 2.0)
			_set_setting(&"color_blind_mode", &"color_blind_mode", &"deuteranopia")
			_check_one_look("title (high contrast)")
			_check_title_look("title (high contrast)")

		var board: Control = await _open_level_from_title(n)
		if board == null:
			await _back_to_title()
			continue
		await _close_start_panel(board, n, n % 2 == 0)
		if contrast:
			_check_one_look("board (high contrast)")
		var session: GameSession = _session_of(board)
		var finished: bool = await _play_solution(board, n, reduced)
		_check(finished and session.outcome == GameTypes.OUTCOME_WIN, "level %d: won through the board (outcome '%s')" % [n, session.outcome])
		_check(session.score == wanted_score and session.stars == wanted_stars, "level %d: %d points, %d stars, as the headless play (%d, %d)" % [n, session.score, session.stars, wanted_score, wanted_stars])
		_check(board.call(&"is_ending"), "level %d: the result banner shows" % n)
		if reduced:
			# The board moves on by itself after the (short) banner.
			var arrived: bool = await _wait_until(func() -> bool: return _screen_id() == &"level_complete", 6.0)
			_check(arrived, "level %d: reduced motion: the result screen opens on its own" % n)
		else:
			await _key(KEY_ESCAPE)
		_check_result_screen(n, wanted_stars, wanted_score, count)
		if contrast:
			_check_one_look("result (high contrast)")

		if n < count:
			# "Next level" opens the next board; Escape leaves it again.
			await _press(_find_button("NextButton"), "level %d: Next level" % n)
			var next_board: Control = _board()
			var next_n: int = n + 1
			_check(next_board != null and int(next_board.get(&"level_number")) == next_n, "level %d: Next level opens level %d" % [n, next_n])
			# Spec 15.40: that is the next level's first visit, so its
			# tutorial (or intro) opens; on the first stretch (2 to
			# GameTypes.FIRST_STRETCH_LAST, first world Task 6.4) it opens
			# onto the board with its cue instead.
			if next_board != null and TutorialPolicy.is_first_stretch(next_n):
				_check(not bool(next_board.call(&"is_dialog_open")) and bool(next_board.call(&"is_cue_shown")),
					"level %d: its first visit (first stretch) opens no tutorial and shows its cue" % next_n)
			elif next_board != null and bool(next_board.call(&"has_tutorial_content")):
				_check(bool(next_board.call(&"is_dialog_open")), "level %d: its first visit opens its tutorial" % next_n)
		await _back_to_title()
		if reduced:
			_set_setting(&"reduced_motion", &"reduced_motion", false)
		if contrast:
			_set_setting(&"high_contrast_mode", &"high_contrast", false)
			_set_setting(&"font_scale", &"font_scale", 1.0)
			_set_setting(&"color_blind_mode", &"color_blind_mode", &"off")
	_check(int(_save.call(&"total_stars")) >= count, "every level has at least one star (%d stars in all)" % int(_save.call(&"total_stars")))


func _check_result_screen(n: int, stars: int, score: int, count: int) -> void:
	if not _check(_screen_id() == &"level_complete", "level %d: the result screen is shown (on '%s')" % [n, _screen_id()]):
		return
	var screen: Node = _screen()
	_check(screen.get(&"outcome") == GameTypes.OUTCOME_WIN and int(screen.get(&"stars")) == stars and int(screen.get(&"score")) == score, "level %d: result says win, %d stars, %d points" % [n, stars, score])
	var row: Node = _find("Stars")
	_check(row != null and int(row.get(&"earned")) == stars, "level %d: the star row shows %d stars" % [n, stars])
	_check(int(_save.call(&"get_stars", n)) == stars and int(_save.call(&"get_best_score", n)) == score, "level %d: progress saved (%d stars, best %d)" % [n, int(_save.call(&"get_stars", n)), int(_save.call(&"get_best_score", n))])
	var next_button: Button = _find_button("NextButton")
	if n < count:
		_check(_save.call(&"is_unlocked", n + 1), "level %d: level %d is unlocked" % [n, n + 1])
		_check(next_button != null and next_button.is_visible_in_tree(), "level %d: Next level is offered" % n)
	else:
		_check(next_button == null or not next_button.is_visible_in_tree(), "level %d: no Next level after the last level" % n)
	var analysis: Dictionary = screen.get(&"analysis")
	if stars >= 3:
		var none: Control = _find("NoMistakes") as Control
		if n <= GameTypes.FIRST_STRETCH_LAST:
			# Stars by pieces (1 to 10): the line of the pieces says it.
			var pieces: Label = _find("Par") as Label
			_check(bool(analysis.get("full_score", false)) and none == null and pieces != null and pieces.is_visible_in_tree() and pieces.text.ends_with("that is the best."),
				"level %d: a 3-star win says 'that is the best.' (%s)" % [n, pieces.text if pieces != null else ""])
		else:
			_check(bool(analysis.get("full_score", false)) and none != null and none.is_visible_in_tree(), "level %d: a 3-star win says 'Nothing to note.'" % n)


## The menus and the board take their colours from one palette (UiStyle
## tokens), also in high contrast; a primary button is a chamfered box filled
## with action.primary and keeps a visible focus ring.
func _check_one_look(where: String) -> void:
	var background: ColorRect = _main.get_node_or_null("Background") as ColorRect
	_check(background != null and background.color.is_equal_approx(ThemePalette.background()), "%s: the background is the palette's" % where)
	_check(Shell.color(&"accent").is_equal_approx(ThemePalette.accent()) and Shell.color(&"focus").is_equal_approx(ThemePalette.focus()) and Shell.color(&"text").is_equal_approx(ThemePalette.text()), "%s: menus use the palette's accent, focus and text colours" % where)
	var primaries: Array[Button] = []
	_collect_primaries(_screen(), primaries)
	for button: Button in primaries:
		var normal: ChamferStyleBox = button.get_theme_stylebox(&"normal") as ChamferStyleBox
		var focus: ChamferStyleBox = button.get_theme_stylebox(&"focus") as ChamferStyleBox
		_check(normal != null and normal.bg_color.is_equal_approx(UiStyle.color(&"action.primary")), "%s: %s is filled with the action.primary token" % [where, button.name])
		_check(focus != null and not focus.border_color.is_equal_approx(normal.bg_color), "%s: %s has a focus ring that differs from its fill" % [where, button.name])


## The title's own look (Dark Stage Phase 3, first slice): Play is the
## filled pill (stage.fill) and its focus ring differs from that fill; the
## other menu buttons are glass pills; the title has no chamfered primary.
func _check_title_look(where: String) -> void:
	var play: Button = _find_button("PlayButton")
	if not _check(play != null, "%s: Play is there" % where):
		return
	_check(play.theme_type_variation == UiStyle.BUTTON_PULSE or play.theme_type_variation == UiStyle.BUTTON_PULSE_COMPACT, "%s: Play is the Pulse pill (%s)" % [where, play.theme_type_variation])
	var normal: GlassPillBox = play.get_theme_stylebox(&"normal") as GlassPillBox
	var focus: GlassPillBox = play.get_theme_stylebox(&"focus") as GlassPillBox
	_check(normal != null and normal.fill.is_equal_approx(UiStyle.color(&"stage.fill")), "%s: Play is filled with the stage.fill token" % where)
	_check(focus != null and focus.ring.a > 0.0 and not focus.ring.is_equal_approx(normal.fill if normal != null else Color.TRANSPARENT), "%s: Play has a focus ring that differs from its fill" % where)
	for button_name: String in ["LevelSelectButton", "SettingsButton"]:
		var button: Button = _find_button(button_name)
		_check(button != null and button.theme_type_variation == UiStyle.BUTTON_GLASS and button.get_theme_stylebox(&"normal") is GlassPillBox, "%s: %s is a glass pill" % [where, button_name])
	var primaries: Array[Button] = []
	_collect_primaries(_screen(), primaries)
	_check(primaries.is_empty(), "%s: no chamfered primary button on the title" % where)


func _collect_primaries(node: Node, into: Array[Button]) -> void:
	if node == null:
		return
	if node is Button and node.get_meta(Shell.META_KIND, &"") == &"primary":
		into.append(node as Button)
	for child: Node in node.get_children():
		_collect_primaries(child, into)


# ----------------------------------------------------------------------------
# 2. A failure, "What happened", Retry with mistakes, Settings round trip
# ----------------------------------------------------------------------------

func _test_failure_and_mistakes() -> void:
	_section("deliberate failure: nothing placed")
	# A score level: a miss on a pieces level (level 1) keeps the board and
	# never opens the result screen (RETRY in game_board.gd), and level 11 is
	# the two-fails pass's, which needs it with no fail yet.
	var n: int = FAILURE_LEVEL
	var board: Control = await _open_level_from_title(n)
	if board == null:
		return
	await _close_start_panel(board, n, true)
	var session: GameSession = _session_of(board)
	var pulse_key: Key = _bound_key(KeyBindings.PULSE)
	var guard: int = 0
	while not session.is_finished and guard < 64:
		guard += 1
		await _key(pulse_key)
		board.call(&"skip_replay")
		await process_frame
	_check(session.is_finished and session.outcome != GameTypes.OUTCOME_WIN, "an empty board does not win (outcome '%s')" % session.outcome)
	var stars_before: int = int(_save.call(&"get_stars", n))
	await _key(KEY_ESCAPE)
	if not _check(_screen_id() == &"level_complete", "the result screen is shown"):
		return
	_check(int(_save.call(&"get_stars", n)) == stars_before, "a failure keeps the stars already earned")
	var section: Control = _find("WhatWentWrong") as Control
	_check(section != null and section.is_visible_in_tree(), "'What happened' is shown")
	var first_row: Control = _find("Mistake1") as Control
	if first_row == null:
		first_row = _find("Mistake0") as Control
	_check(first_row != null and first_row.focus_mode == Control.FOCUS_ALL, "it lists at least one mistake, focusable")
	var analysis: Dictionary = _screen().get(&"analysis")
	var markers: Array = analysis.get("markers", [])
	var retry: Button = _find_button("RetryMistakesButton")
	_check(not markers.is_empty(), "the analysis has board markers (%d)" % markers.size())
	if not await _press(retry, "Retry with notes on the board"):
		return
	board = _board()
	if not _check(board != null and int(board.get(&"level_number")) == n, "Retry with notes on the board opens level %d" % n):
		return
	if board.call(&"is_dialog_open"):
		await _key(KEY_ESCAPE)
	var hud: Node = board.get_node_or_null("HUD")
	var toggle: Button = hud.get(&"mistakes_button") as Button if hud != null else null
	_check(toggle != null and toggle.is_visible_in_tree(), "the HUD offers Show / Hide notes")
	var marks_now: Array = board.call(&"get_mistake_markers", 0)
	_check(board.call(&"mistakes_shown") and not marks_now.is_empty() or _first_marked_turn(markers) > 1, "the board shows the mistake markers")

	await _test_settings_round_trip(board)


func _first_marked_turn(markers: Array) -> int:
	var first: int = 999
	for marker: Variant in markers:
		if marker is Dictionary:
			var marker_turn: int = int((marker as Dictionary).get("turn", 0))
			first = mini(first, marker_turn)
	return first


func _test_settings_round_trip(board: Control) -> void:
	_section("settings round trip from the board")
	var session: GameSession = _session_of(board)
	var n: int = int(board.get(&"level_number"))
	board.call(&"play_solution_step")
	await _frames(2)
	var layout: Array = _layout_of(session)
	var turn: int = session.turn_index
	_check(not layout.is_empty(), "operators are on the board before Settings (%d)" % layout.size())
	var hud: Node = board.get_node_or_null("HUD")
	var settings_button: Button = hud.get(&"settings_button") as Button if hud != null else null
	if not await _press(settings_button, "HUD: Settings"):
		return
	if not _check(_screen_id() == &"settings", "the HUD's Settings button opens the settings screen"):
		return

	# Settings has one tab per category: open the Controls tab first.
	if not await _press(_find_button("ControlsTab"), "Settings: Controls tab"):
		return
	# Rebind "Rotate piece" with the keyboard: Enter on Change, then Q.
	var change: Button = _find_button("Change_rotate_operator")
	if await _press(change, "Change key of Rotate piece"):
		await _key(KEY_Q)
	_check(_bindings.all_keys(KeyBindings.ROTATE).has(KEY_Q) and not _bindings.all_keys(KeyBindings.ROTATE).has(KEY_R), "Rotate piece is now Q")
	_check(KeyBindings.label(KeyBindings.ROTATE) == "Q", "key hints now name Q (%s)" % KeyBindings.label(KeyBindings.ROTATE))

	await _press(_find_button("BackButton"), "settings: Back")
	board = _board()
	if not _check(board != null and int(board.get(&"level_number")) == n, "Back returns to the board of level %d" % n):
		return
	session = _session_of(board)
	_check(not board.call(&"is_dialog_open"), "no tutorial or intro after Settings")
	_check(session.turn_index == turn and _layout_of(session) == layout, "the playthrough resumes where it was (turn %d, same operators)" % (turn + 1))
	var hud_after: Node = board.get_node_or_null("HUD")
	var toggle: Button = hud_after.get(&"mistakes_button") as Button if hud_after != null else null
	_check(toggle != null and toggle.is_visible_in_tree(), "the mistake markers survive the Settings round trip")

	# Select an operator with a click, then rotate it with the new key.
	if layout.is_empty():
		return
	var pos: Vector2i = layout[0][1]
	if board.call(&"get_selected_cell") != pos:
		var rect: Rect2 = board.call(&"get_cell_rect", pos)
		await _click(rect.get_center())
	_check(board.call(&"get_selected_cell") == pos, "a click selects the operator on %s" % str(pos))
	var before: Vector2i = session.get_operator(pos).dir
	await _key(KEY_R)
	_check(session.get_operator(pos).dir == before, "the old key R no longer rotates")
	await _key(KEY_Q)
	_check(session.get_operator(pos).dir == GameTypes.rotate_cw(before), "the new key Q rotates the operator")
	_bindings.reset_all()
	_check(_bindings.is_all_default() and KeyBindings.label(KeyBindings.ROTATE) == "R", "the keys are back to their defaults")
	await _back_to_title()


# ----------------------------------------------------------------------------
# 2b. Two tries that are not won open the tutorial on the next fresh start
# ----------------------------------------------------------------------------

func _test_two_fails() -> void:
	_section("two fails open the tutorial (spec 15.30)")
	var n: int = 11
	await _back_to_title()
	var fails_before: int = int(_save.call(&"get_fails", n))
	_check(fails_before == 0 and not bool(_save.call(&"tutorial_popped", n)), "level %d: no fail yet (%d)" % [n, fails_before])
	for attempt: int in 2:
		var board: Control = await _open_level_from_title(n)
		if board == null:
			return
		_check(_expect_start != TutorialPolicy.SHOW_TUTORIAL, "level %d, try %d: the tutorial is not due yet (%s)" % [n, attempt + 1, _expect_start])
		await _close_start_panel(board, n, true)
		var session: GameSession = _session_of(board)
		var pulse_key: Key = _bound_key(KeyBindings.PULSE)
		var guard: int = 0
		while not session.is_finished and guard < 64:
			guard += 1
			await _key(pulse_key)
			board.call(&"skip_replay")
			await process_frame
		_check(session.is_finished and session.outcome != GameTypes.OUTCOME_WIN, "level %d, try %d: an empty board does not win (%s)" % [n, attempt + 1, session.outcome])
		await _back_to_title()
	_check(int(_save.call(&"get_fails", n)) == fails_before + 2, "level %d: two fails are saved (%d)" % [n, int(_save.call(&"get_fails", n))])
	var stars: int = int(_save.call(&"get_stars", n))
	var won: Control = await _open_level_from_title(n)
	if won == null:
		return
	_check(stars > 0 and _expect_start != TutorialPolicy.SHOW_TUTORIAL, "level %d: won before (%d stars), so the third fresh start owes no lesson (%s)" % [n, stars, _expect_start])
	await _close_start_panel(won, n, true)
	_check(not bool(_save.call(&"tutorial_popped", n)), "level %d: and none is noted" % n)
	await _back_to_title()

	# The same save, had the level never been won.
	var stored: ConfigFile = _save.get(&"_config") as ConfigFile
	stored.erase_section_key("progress", "stars_%d" % n)
	var stuck: Control = await _open_level_from_title(n)
	if stuck == null:
		return
	_check(_expect_start == TutorialPolicy.SHOW_TUTORIAL, "level %d: not won yet, the next fresh start is due to open the tutorial (%s)" % [n, _expect_start])
	await _close_start_panel(stuck, n, true)
	_check(bool(_save.call(&"tutorial_popped", n)), "level %d: the opening is saved, once per level" % n)
	await _back_to_title()
	var after: Control = await _open_level_from_title(n)
	if after == null:
		return
	_check(_expect_start != TutorialPolicy.SHOW_TUTORIAL, "level %d: once per level: the next start opens nothing (%s)" % [n, _expect_start])
	await _close_start_panel(after, n, true)
	stored.set_value("progress", "stars_%d" % n, stars)
	await _back_to_title()


# ----------------------------------------------------------------------------
# 3. godot-aria
# ----------------------------------------------------------------------------

## The game must not need the addon: take its autoload out of the tree and
## walk through every screen.
func _test_aria_absent() -> void:
	_section("godot-aria: autoload absent")
	var aria: Node = root.get_node_or_null("GodotARIA")
	if aria != null:
		root.remove_child(aria)
	var board: Control = await _open_level_from_title(1)
	if board != null:
		await _close_start_panel(board, 1, false)
		_events.emit_signal(&"announce", "Aria absent test.")
		await _frames(2)
		var announcer: Node = _main.get_node_or_null("SRAnnouncer")
		_check(announcer != null and str(announcer.get(&"last_announcement")) == "Aria absent test.", "announcements still work without the addon")
	await _back_to_title()
	if aria != null:
		root.add_child(aria)
	await _frames(2)
	_check(root.get_node_or_null("GodotARIA") == aria, "the autoload is back")


## The addon's web behaviour, simulated on desktop: a child node on every
## Button, Range and Label. Our screens must not mind the extra children, and
## AriaSupport must give those nodes the accessibility names.
func _test_aria_simulated() -> void:
	_section("godot-aria: web behaviour simulated")
	_check(not AriaSupport.is_wanted(), "AriaSupport is not created on desktop")
	_check(_main.get(&"aria_support") == null, "Main has no AriaSupport on desktop")
	node_added.connect(_attach_fake_module)
	var support: Node = AriaSupport.new()
	root.add_child(support)
	await _frames(1)

	var board: Control = await _open_level_from_title(11)
	if board != null:
		await _close_start_panel(board, 2, true)
		var session: GameSession = _session_of(board)
		board.call(&"play_solution_step")
		await _key(_bound_key(KeyBindings.PULSE))
		board.call(&"skip_replay")
		await _frames(2)
		_check(session.turn_index >= 1, "a turn plays with the addon's nodes attached")
		var hud: Node = board.get_node_or_null("HUD")
		var pulse: Button = hud.get(&"pulse_button") as Button if hud != null else null
		if pulse != null:
			pulse.grab_focus()
			await _frames(2)
			var module: Node = AriaSupport.find_module(pulse)
			var props: Dictionary = module.get(&"props") if module != null else {}
			_check(module != null and props.get("ariaLabel", "") == pulse.accessibility_name.strip_edges(), "the focused Pulse button's element carries its accessibility name (%s)" % str(props.get("ariaLabel", "")))
	await _back_to_title()
	var title_play: Button = _find_button("PlayButton")
	await _frames(2)
	var title_module: Node = AriaSupport.find_module(title_play)
	_check(title_module != null and str(title_module.get(&"label")) == title_play.accessibility_name, "a new screen's buttons get their names after one frame")
	_check(_fake_modules > 0 and int(support.get(&"synced_count")) > 0, "addon nodes attached: %d, synced by AriaSupport: %d" % [_fake_modules, int(support.get(&"synced_count"))])
	node_added.disconnect(_attach_fake_module)
	support.queue_free()
	await _frames(2)


func _attach_fake_module(node: Node) -> void:
	if node is FakeAriaModule:
		return
	if node is BaseButton or node is Range or node is Label:
		var module: FakeAriaModule = FakeAriaModule.new()
		module.name = "AccessibleNode"
		node.add_child(module)
		_fake_modules += 1
