extends SceneTree
## The pseudo-locale sweep (spec 15.22): finds text the player sees or hears
## that does not go through the translation catalog.
##
##   $GODOT --headless --path . --script res://tests/i18n_pseudo.gd
##   $GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --rtl
##   $GODOT --headless --path . --script res://tests/i18n_pseudo.gd -- --only title,settings --verbose
##
## How: builds a pseudo catalog from I18nCatalog.collect(), every key K ->
## "‹K›" (the key stays whole, so its tokens and placeholders survive) and
## every plural key -> ["‹singular›", "‹plural›"], installs it with
## I18n.override_catalog() as Dutch ("nl"; --rtl: Hebrew, "he", so the same
## text is laid out right to left) and switches language the way the player
## does: the title screen's language picker (choose()), which calls
## SettingsManager.set_language() so Main reopens the screen. Every text that
## went through the catalog then sits inside ‹ ›; anything else is English
## that a translation would never reach.
##
## States (names for --only; a state runs when its name contains one of the
## --only texts): splash, title, title_consent, title_age, title_terms,
## level_select,
## settings_<display|motion|sound|screen_reader|controls|progress>,
## settings_progress_reset_confirm, settings_progress_age_confirm,
## settings_progress_delete_confirm (only
## where the button is shown), game_missing_level (the "Level not available"
## panel), and for each of BOARD_LEVELS (1, 35, 38, 47, 60):
## game_level_NN_tutorial_step_K (every step, for TUTORIAL_LEVELS 1, 35, 60),
## game_level_NN_cue (spec 15.30: a level with a cue, just opened: the cue
## on the status line and its announcement), game_level_NN_plan,
## game_level_NN_tutorial_pill (the HUD's Tutorial pill focused),
## game_level_NN_hint_K (the hint, each press: the help line, the pips, the
## cells' notes),
## game_level_NN_replaying (level 38: sampled while the replay runs),
## game_level_NN_after_pulse (the first wave's replay finished),
## game_level_60_rewound; hud_language_popup (the HUD picker opened);
## Waiting Observers (spec 15.29) on WAITING_LEVEL (57):
## game_level_57_tutorial_step_K (every step; one shows a mark come and go),
## game_waiting_unfed (after a wave that left the waiting Observer unfed:
## its mark, need and waiting sentence, "Waiting: -50", the wave-end line)
## and game_waiting_back (the next wave feeds it: "Care: +50", "You came
## back to ...");
## the hint's other sentences (spec 15.17), game_hint_<kind>_<press>: a move,
## a turn, a removal and an operator put in another's place (HINT_CHANGES, on
## the wave whose first change is of that kind), each press; the move's piece
## stands where no stream runs, so there are two more: a move on the lit
## stream (game_hint_move_lit_<press>) and one no arrow has room for
## (game_hint_move_ghost_<press>); game_hint_ready
## and game_hint_ready_tap (the stored moves are on the board: with the Pulse
## button and without it), game_hint_lost_rewind and game_hint_lost_restart
## (a wave with nothing on the board, which no later wave makes good) and
## game_hint_nudge (the wave after one with a hint, whose line points at the
## hint button);
## follow me (spec 15.30 as amended 2026-12-11; its own visit of
## FOLLOW_LEVEL (14) after the results, on a save with one try of that
## level that was not won and no star): game_level_14_follow (the demo's
## announcement and the cells' notes: place here, then turn it and not
## needed), game_level_14_follow_ready (the last edit's announcement that
## ends with the ready line and the status line) and game_level_14_follow_wave_2
## (the move: its announcement and the "goes to" note);
## then the first world (Task 6.3) on FIRST_WORLD_LEVELS, a first
## stretch board (9, 6x6, one wave) and the waves step (11, two waves), both
## with no countdown and so no Pulse, each after a finished try with no star
## (no follow-me demo): game_level_NN_cue, game_level_NN_plan,
## game_level_NN_ready (the stored wave placed: the no-Pulse ready line on 9,
## "Tap the Observer to send this wave." on 11) and game_level_11_after_pulse
## (wave 2 planned);
## and last (Task 7.2; keep it last, it adds a try to the run's save), a miss
## on the first stretch (RETRY in game_board.gd, spec 15.41) on MISS_LEVEL
## (5): game_level_05_miss (MISS_LAYOUT sends 5 of 3, the pulse a tap on the
## Observer, the replay and the end banner cut short; the board plans again
## with the pieces kept: the miss line "5 of 3: 2 too many. Change the board,
## then tap the Observer." on the status line and announced, and the
## Observer's cell ends its description with how it missed);
## for the attempts fail (level 29, nothing placed), win (the first level whose
## first-turn layout left in place wins below 3 stars) and win3 (level 29's
## solution), each played on the real board: board_ending_<tag>,
## result_<tag>_summary, result_<tag>_mistakes, result_<tag>_card_open (the
## first card turned to its advice), and game_retry_mistakes (Retry and show
## my mistakes from the failure).
##
## On every state it walks the whole tree under the window (Windows such as
## popups included; skipped: hidden CanvasItems and Windows, nodes whose
## script is under res://src/debug/ or res://addons/, with their subtrees)
## and reads, for each Control visible in the tree:
##   text         Label / Button (CheckBox, LinkButton, OptionButton ...):
##                atr(text), what the engine draws
##   parsed       RichTextLabel.get_parsed_text()
##   placeholder  LineEdit / TextEdit placeholder (atr)
##   tooltip      atr(tooltip_text)
##   item[i]      OptionButton items (atr)
##   tab[i]       TabBar / TabContainer titles (atr)
##   a11y_name, a11y_desc
##                accessibility_name / accessibility_description, raw (the
##                engine does not translate them)
##   drawn:<m>    texts that a widget draws itself (draw_string), read from
##                its public accessors in DRAWN_PROBES, the tutorial
##                caption's words (drawn:caption), the Pulse face's word
##                and countdown (drawn:pulse_face, src/ui/pulse_face.gd), or
##                from a `drawn_texts() -> PackedStringArray` method on any node
## plus every GameEvents.announce text of the state (property "announce",
## path "GameEvents").
##
## A text offends when it has a letter outside ‹ › (nested spans count)
## after these are taken out: the display names (Names: Kin, Tide, Echo,
## Prism and plurals, Basis, Overlord, Equilibrium, the game title and
## subtitle; and Amplitude, Frequency, Resonance, Decay, Emitter(s),
## Observer(s), Barrier(s), spec 15.27: world headings are translated and
## not allowed), key names (KeyBindings.KEY_NAMES, Ctrl, Shift, Tab, Enter,
## Space, Esc, F-keys ...), the languages' native names (I18n.NATIVE_NAMES),
## single letters (key caps, "C1", "x2"), roman numerals and the units px /
## ms. One line per offender, "state | node path | property | text", the
## same (path, property, text) reported once, at the first state that shows
## it ("@Label@123" names are folded to "@Label@", so a rebuilt node is the
## same node).
##
## Options after `--`:
##   --only a,b   only the states whose name contains one of these texts
##   --rtl        Hebrew (right to left) instead of Dutch
##   --size WxH   window size (default 1280x720; 960x540 = compact layout)
##   --verbose    print every state and how many texts it read
##   --dump       also print every text read (path | property | text)
##
## Exit code = number of distinct offenders (0 = clean; max 250; 251 = the
## run hung, 252 = the autoloads are missing or an option is bad). Settings
## and progress go to scratch files (the player's are never written), reduced
## motion is on, the wave clock is held, and I18n is put back to English and
## its catalog cache cleared at the end. Takes about 6 s. The judge checks
## itself on known texts first (_self_test(); exit 252 when it is wrong).

const I18n := preload("res://src/systems/i18n.gd")
const I18nCatalog := preload("res://tests/i18n_catalog.gd")
const Names := preload("res://src/systems/names.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://i18n_pseudo_save.cfg"
const SCRATCH_SETTINGS: String = "user://i18n_pseudo_settings.cfg"
const WATCHDOG_SEC: float = 240.0
const OPEN: String = "‹"
const CLOSE: String = "›"
const SETTINGS_TABS: Array[StringName] = [&"display", &"motion", &"sound", &"screen_reader", &"controls", &"progress"]
## Levels opened on the board (64-level numbers, first world Task 6.1):
## plain (1), chaos (35), required combos (38), a later world (47), timed
## World 5 (60).
const BOARD_LEVELS: Array[int] = [1, 35, 38, 47, 60]
## The first world (Task 6.3), visited after the follow visit: a first
## stretch board (9, 6x6) and the waves step (11), both with no Pulse.
const FIRST_WORLD_LEVELS: Array[int] = [9, 11]
## A miss on the first stretch (RETRY in game_board.gd, spec 15.41), visited
## last: level 5 (one Observer that asks 3) with both streams sent to its
## Observer, a Kin facing right on the first stream (2) and one facing up on
## the second (3): 5 of 3, too many. The pulse is a tap on the Observer.
const MISS_LEVEL: int = 5
const MISS_LAYOUT: Array = [[Vector2i(0, 2), Vector2i(1, 0)], [Vector2i(3, 3), Vector2i(0, -1)]]
## Levels whose tutorial is stepped through.
const TUTORIAL_LEVELS: Array[int] = [1, 35, 60]
## The level whose replay is sampled while it runs.
const REPLAY_LEVEL: int = 38
## The level that is rewound after its first wave (timed World 5).
const REWIND_LEVEL: int = 60
const REPLAY_SAMPLE_SEC: float = 0.15
const REPLAY_MAX_SEC: float = 8.0
const HINT_PRESSES: int = 3
## The hint's other sentences: kind of change (HintPlanner.KIND_*, before the
## "_" of a second one) -> level and waves played before it; and the levels of
## the ready and lost ones.
const HINT_CHANGES: Dictionary[StringName, Vector2i] = {
	&"move": Vector2i(14, 1), &"rotate": Vector2i(24, 1), &"remove": Vector2i(30, 2), &"replace": Vector2i(35, 1),
	&"move_lit": Vector2i(20, 1), &"move_ghost": Vector2i(58, 1),
}
const HINT_READY: Dictionary[String, int] = {"game_hint_ready": 14, "game_hint_ready_tap": 9}
const HINT_LOST: Dictionary[String, int] = {"game_hint_lost_rewind": 29, "game_hint_lost_restart": 11}
const HINT_NUDGE_LEVEL: int = 15
## Waiting Observers (spec 15.29): the level, what leaves its waiting
## Observer unfed in wave 1 after the stored solution (the Echo taken off
## the Amplitude stream: 4 Amplitude lost, a mark, chaos 55), and what feeds
## it again in wave 2 (a Prism on that stream: 7 Amplitude delivered, the
## mark taken off, chaos 57; the Echo there would carry 7 Amplitude to an
## overload, which ends the level).
const WAITING_LEVEL: int = 57
const WAITING_UNFED: Array = [{"op": "remove", "pos": [4, 7]}]
const WAITING_FED: Array = [{"op": "place", "type": "divider", "pos": [4, 7], "dir": "up"}]
## Follow me (spec 15.30 as amended 2026-12-11): the level, the two cells of
## its stored wave 1 in the order the demo plays them, and a free cell for a
## third Kin the stored wave does not need.
const FOLLOW_LEVEL: int = 14
const FOLLOW_FIRST: Vector2i = Vector2i(2, 2)
const FOLLOW_SECOND: Vector2i = Vector2i(2, 0)
const FOLLOW_SPARE: Vector2i = Vector2i(1, 1)
## Script file name -> zero-argument methods that return a text the widget
## draws itself (draw_string), so the sweep can read it.
const DRAWN_PROBES: Dictionary = {
	"wave_indicator.gd": ["title_text", "caption_text", "short_title_text", "describe"],
	"combo_goals.gd": ["describe", "recipe_text", "recipe_spoken"],
	"entropy_gauge.gd": ["describe"],
	"score_display.gd": ["star_marks_text"],
}
## Script paths whose nodes (and subtrees) are never read.
const SKIPPED_SCRIPT_DIRS: Array[String] = ["res://src/debug/", "res://addons/"]
## Key words that are not in KeyBindings.KEY_NAMES.
const EXTRA_KEY_WORDS: Array[String] = ["Ctrl", "Shift", "Alt", "Tab", "Esc", "Escape", "Enter", "Space", "Cmd", "Meta", "Option", "Return", "Keypad", "Key"]
const UNIT_WORDS: Array[String] = ["px", "ms"]


var _events: Node = null
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _main: Control = null
var _real_save_path: String = ""
var _real_settings_path: String = ""
var _done: bool = false

var _only: PackedStringArray = PackedStringArray()
var _rtl: bool = false
var _verbose: bool = false
var _dump: bool = false
var _size: Vector2i = Vector2i(1280, 720)
var _code: StringName = &"nl"

var _state: String = ""
var _announcements: PackedStringArray = PackedStringArray()
## (path, property, text) -> the first line that reported it.
var _offenders: Dictionary = {}
var _lines: PackedStringArray = PackedStringArray()
var _states_run: int = 0
var _texts_read: int = 0

var _word_re: RegEx = null
var _phrase_re: RegEx = null
var _roman_re: RegEx = null
var _auto_name_re: RegEx = null
var _allowed_words: Dictionary = {}


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	if _done:
		return
	print("FAIL  the sweep did not finish within %d s (last state: %s)" % [int(WATCHDOG_SEC), _state])
	_report()
	_restore()
	quit(251)


func _parse_args(args: PackedStringArray) -> bool:
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match arg:
			"--only":
				_only = value.split(",", false)
				i += 1
			"--rtl":
				_rtl = true
			"--verbose":
				_verbose = true
			"--dump":
				_dump = true
			"--size":
				var parts: PackedStringArray = value.to_lower().split("x")
				if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
					print("bad --size '%s' (use WxH)" % value)
					return false
				_size = Vector2i(parts[0].to_int(), parts[1].to_int())
				i += 1
			_:
				print("unknown option '%s'" % arg)
				return false
		i += 1
	return true


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()


# ----------------------------------------------------------------------------
# Setup and teardown
# ----------------------------------------------------------------------------

func _run() -> void:
	if not _parse_args(OS.get_cmdline_user_args()):
		_done = true
		quit(252)
		return
	_code = &"he" if _rtl else &"nl"
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	if _events == null or _saves == null or _levels == null or _settings == null:
		print("FAIL  the autoloads are missing")
		_done = true
		quit(252)
		return
	_build_matchers()
	if not _self_test():
		_done = true
		quit(252)
		return
	var started: int = Time.get_ticks_msec()
	print("=== pseudo-locale sweep (spec 15.22): %s, %dx%d ===" % [_code, _size.x, _size.y])

	_real_save_path = _saves.get(&"save_path")
	_saves.set(&"save_path", SCRATCH_SAVE)
	_saves.call(&"load_from_disk")
	_saves.call(&"reset_progress")
	# Levels 1 (3 stars) and 11 (2 stars) won, level 12 open: scores inside
	# their own star bands. (Level 11 is the 55-level 2; the first stretch
	# 2-10 has no record.)
	_saves.call(&"record_result", 1, 230, 3)
	_saves.call(&"record_result", 11, 170, 2)
	# Every tutorial seen (spec 15.40): no board opens one for a first visit;
	# the tutorial states open it on request.
	_saves.call(&"mark_all_tutorials_seen")
	_real_settings_path = _settings.get(&"settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_language", I18n.ENGLISH)
	_settings.call(&"set_reduced_motion", true)
	_events.connect(&"announce", _on_announce)

	var pseudo: Dictionary = _pseudo_catalog()
	print("pseudo catalog: %d key(s)" % pseudo.size())
	I18n.override_catalog(_code, pseudo)

	root.size = _size
	await _frames(2)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)
	# Switch the way the player does: the title screen's picker.
	await _navigate(&"title")
	var picker: Object = _screen().get(&"language_picker") if _screen() != null else null
	if picker != null and picker.has_method(&"choose"):
		picker.call(&"choose", _code)
	else:
		_settings.call(&"set_language", _code)
	await _frames(4)
	if I18n.language() != _code:
		print("FAIL  the language did not switch to %s" % _code)

	await _visit_menus()
	await _visit_boards()
	await _visit_waiting()
	await _visit_hints()
	await _visit_results()
	await _visit_follow()
	await _visit_first_world()
	await _visit_miss()

	_main.queue_free()
	await _frames(2)
	_restore()
	_done = true
	_report()
	print("%d state(s), %d text(s) read, %.1f s" % [_states_run, _texts_read, (Time.get_ticks_msec() - started) / 1000.0])
	quit(mini(_offenders.size(), 250))


func _restore() -> void:
	if _events != null and _events.is_connected(&"announce", _on_announce):
		_events.disconnect(&"announce", _on_announce)
	if _saves != null and not _real_save_path.is_empty():
		_saves.call(&"reset_progress")
		_saves.call(&"flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
		_saves.set(&"save_path", _real_save_path)
		_saves.call(&"load_from_disk")
		_real_save_path = ""
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call(&"flush")
		_settings.set(&"settings_path", _real_settings_path)
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
		_real_settings_path = ""
	I18n.clear_cache()
	I18n.apply(I18n.ENGLISH)


func _report() -> void:
	print("")
	for line: String in _lines:
		print(line)
	print("")
	print("=== %d offender(s) (text outside the catalog) ===" % _offenders.size())


## Every catalog key wrapped in ‹ ›; plural keys get two forms.
func _pseudo_catalog() -> Dictionary:
	var found: Dictionary = I18nCatalog.collect()
	var texts: Dictionary = found["texts"]
	var plurals: Dictionary = found["plurals"]
	var pseudo: Dictionary = {}
	for key: String in texts:
		# A noted key shows its text, not the note (I18n.t_noted()).
		pseudo[key] = OPEN + I18n.without_note(key) + CLOSE
	for plural: String in plurals:
		var singular: String = plurals[plural]
		pseudo[plural] = [OPEN + singular + CLOSE, OPEN + plural + CLOSE]
	return pseudo


func _on_announce(text: String) -> void:
	_announcements.append(text)


# ----------------------------------------------------------------------------
# Navigation helpers
# ----------------------------------------------------------------------------

func _wanted(state: String) -> bool:
	if _only.is_empty():
		return true
	for part: String in _only:
		if state.contains(part):
			return true
	return false


## True when any of `states` passes the --only filter (gates a screen on the
## names of the states it would visit).
func _any_wanted(states: PackedStringArray) -> bool:
	for state: String in states:
		if _wanted(state):
			return true
	return false


## The states a board visit of level `n` can produce.
func _board_states(n: int) -> PackedStringArray:
	var prefix: String = "game_level_%02d" % n
	var states: PackedStringArray = PackedStringArray([prefix + "_plan", prefix + "_replaying", prefix + "_after_pulse", prefix + "_rewound"])
	for i: int in 12:
		states.append("%s_tutorial_step_%d" % [prefix, i + 1])
	for i: int in HINT_PRESSES:
		states.append("%s_hint_%d" % [prefix, i + 1])
	states.append(prefix + "_cue")
	states.append(prefix + "_tutorial_pill")
	return states


## The states the visit of attempt `tag` can produce.
func _attempt_states(tag: String) -> PackedStringArray:
	var states: PackedStringArray = PackedStringArray()
	for suffix: String in ["summary", "mistakes", "card_open"]:
		states.append("result_%s_%s" % [tag, suffix])
	states.append("board_ending_" + tag)
	if tag == "fail":
		states.append("game_retry_mistakes")
	return states


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen") if _main != null else null
	return node as Control if node is Control else null


func _screen_id() -> StringName:
	var id: Variant = _main.get(&"current_screen_id")
	return id if id is StringName else &""


## Starts a state: forgets the announcements made before it.
func _begin(state: String) -> void:
	_state = state
	_announcements.clear()


## Opens level `n` on the board, its wave clock held. Leaves the tutorial or
## intro open. Returns the board or null.
func _open_board(n: int, params: Dictionary = {}) -> Control:
	var given: Dictionary = params.duplicate()
	given["level_number"] = n
	await _navigate(&"game", given)
	var board: Control = _screen()
	if board == null or _screen_id() != &"game":
		return null
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	return board


# ----------------------------------------------------------------------------
# Visits
# ----------------------------------------------------------------------------

func _visit_menus() -> void:
	if _wanted("splash"):
		_begin("splash")
		await _navigate(&"splash")
		_scan()
	if _wanted("title"):
		_begin("title")
		await _navigate(&"title")
		_scan()
	if _wanted("title_consent"):
		await _navigate(&"title")
		_begin("title_consent")
		var title: Control = _screen()
		var dialog: Variant = title.call(&"show_consent") if title != null and title.has_method(&"show_consent") else null
		await _frames(3)
		_scan()
		if dialog is Node and is_instance_valid(dialog):
			(dialog as Node).queue_free()
			await _frames(1)
	# The age card and the terms card (spec 15.28, 4.4).
	for card: Array in [["title_age", &"age"], ["title_terms", &"terms"]]:
		if not _wanted(card[0]):
			continue
		await _navigate(&"title")
		_begin(card[0])
		var card_title: Control = _screen()
		var card_dialog: Variant = card_title.call(&"show_consent", card[1]) if card_title != null and card_title.has_method(&"show_consent") else null
		await _frames(3)
		_scan()
		if card_dialog is Node and is_instance_valid(card_dialog):
			(card_dialog as Node).queue_free()
			await _frames(1)
	if _wanted("level_select"):
		_begin("level_select")
		await _navigate(&"level_select")
		_scan()
	var settings_states: PackedStringArray = PackedStringArray(["settings_progress_reset_confirm", "settings_progress_delete_confirm", "settings_progress_age_confirm"])
	for tab: StringName in SETTINGS_TABS:
		settings_states.append("settings_%s" % tab)
	if _any_wanted(settings_states):
		await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
		for tab: StringName in SETTINGS_TABS:
			var state: String = "settings_%s" % tab
			if not _wanted(state):
				continue
			_begin(state)
			_screen().call(&"select_tab", tab, false, true)
			await _frames(3)
			_scan()
		for pair: Array in [["settings_progress_reset_confirm", "ResetButton"], ["settings_progress_delete_confirm", "DeletePlayDataButton"]]:
			var state: String = pair[0]
			if not _wanted(state):
				continue
			await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
			_screen().call(&"select_tab", &"progress")
			await _frames(2)
			var button: Button = _screen().find_child(pair[1], true, false) as Button
			if button == null or not button.is_visible_in_tree() or button.disabled:
				if _verbose:
					print("  (%s: %s not shown, skipped)" % [state, pair[1]])
				continue
			_begin(state)
			button.pressed.emit()
			await _frames(3)
			_scan()
		# The age question under the Share row (spec 15.28, 4.4): Detailed
		# picked while the 16-and-over answer is unknown.
		if _wanted("settings_progress_age_confirm"):
			await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
			_screen().call(&"select_tab", &"progress")
			await _frames(2)
			var option: OptionButton = _screen().find_child("SharePlayDataOption", true, false) as OptionButton
			if option != null:
				_begin("settings_progress_age_confirm")
				option.item_selected.emit(3)
				await _frames(3)
				_scan()
		# Leave without answering the question.
		await _navigate(&"title")
	if _wanted("game_missing_level"):
		_begin("game_missing_level")
		await _navigate(&"game", {"level_number": 99})
		_scan()


func _visit_boards() -> void:
	for n: int in BOARD_LEVELS:
		var prefix: String = "game_level_%02d" % n
		if not _any_wanted(_board_states(n)) and not (n == 1 and _wanted("hud_language_popup")):
			continue
		_begin(prefix + "_open")
		var board: Control = await _open_board(n)
		if board == null:
			print("  could not open level %d" % n)
			continue
		# Spec 15.30: a level that brings something new opens with its cue
		# on the status line (written, spoken and announced).
		var opened: LevelData = board.get(&"level") as LevelData
		if _wanted(prefix + "_cue") and opened != null and opened.has_cue():
			_state = prefix + "_cue"
			await _frames(2)
			if not bool(board.call(&"is_cue_shown")):
				var no_cue: String = "%s_cue | - | cue | the level's cue is not on the status line" % prefix
				_offenders[prefix + "|cue"] = no_cue
				_lines.append(no_cue)
			_scan()
		if n in TUTORIAL_LEVELS and _any_wanted(_board_states(n).slice(4, 16)):
			await _visit_tutorial(board, prefix)
		board.call(&"close_dialog")
		await _frames(2)
		if _wanted(prefix + "_plan"):
			_begin(prefix + "_plan")
			board.call(&"refresh_from_session")
			await _frames(2)
			_scan()
		if _wanted(prefix + "_tutorial_pill"):
			# The HUD's Tutorial pill with the focus (spec 15.30).
			_begin(prefix + "_tutorial_pill")
			var pill_hud: Node = board.find_child("HUD", true, false)
			var pill: Control = pill_hud.get(&"tutorial_button") as Control if pill_hud != null else null
			if pill != null and pill.is_visible_in_tree():
				pill.grab_focus()
				await _frames(2)
				_scan()
			else:
				var no_pill: String = "%s_tutorial_pill | - | pill | the HUD shows no Tutorial pill" % prefix
				_offenders[prefix + "|pill"] = no_pill
				_lines.append(no_pill)
		if n == 1 and _wanted("hud_language_popup"):
			_begin("hud_language_popup")
			var hud: Node = board.find_child("HUD", true, false)
			var picker: Object = hud.get(&"language_picker") if hud != null else null
			if picker != null and picker.has_method(&"open_popup"):
				picker.call(&"open_popup")
				await _frames(3)
				_scan()
				var popup: Window = (picker as Node).get_node_or_null("LanguagePopup") as Window
				if popup != null:
					popup.hide()
				await _frames(2)
			else:
				print("  the HUD has no language picker")
		for press: int in HINT_PRESSES:
			var state: String = "%s_hint_%d" % [prefix, press + 1]
			if not _wanted(state):
				break
			_begin(state)
			board.call(&"show_hint")
			await _frames(3)
			_scan()
		board.call(&"hide_hint")
		board.call(&"close_dialog")
		await _frames(1)
		var pulse_wanted: bool = _wanted(prefix + "_after_pulse") or (n == REPLAY_LEVEL and _wanted(prefix + "_replaying")) or (n == REWIND_LEVEL and _wanted(prefix + "_rewound"))
		if not pulse_wanted:
			continue
		board.call(&"play_solution_step")
		await _frames(1)
		if n == REPLAY_LEVEL and _wanted(prefix + "_replaying"):
			_begin(prefix + "_replaying")
			board.call(&"start_pulse")
			var deadline: int = Time.get_ticks_msec() + int(REPLAY_MAX_SEC * 1000.0)
			var next_sample: int = 0
			while board.call(&"is_replaying") and Time.get_ticks_msec() < deadline:
				if Time.get_ticks_msec() >= next_sample:
					_scan()
					next_sample = Time.get_ticks_msec() + int(REPLAY_SAMPLE_SEC * 1000.0)
				await process_frame
			board.call(&"skip_replay")
		else:
			_begin(prefix + "_after_pulse")
			board.call(&"start_pulse")
			board.call(&"skip_replay")
		await _frames(3)
		if _wanted(prefix + "_after_pulse"):
			if _state != prefix + "_after_pulse":
				_begin(prefix + "_after_pulse")
			_scan()
		if n == REWIND_LEVEL and _wanted(prefix + "_rewound"):
			_begin(prefix + "_rewound")
			board.call(&"rewind")
			await _frames(3)
			_scan()


## Waiting Observers (spec 15.29): the tutorial of WAITING_LEVEL, then a
## wave that leaves its waiting Observer unfed and one that feeds it again.
func _visit_waiting() -> void:
	var prefix: String = "game_level_%02d" % WAITING_LEVEL
	var tutorial_states: PackedStringArray = PackedStringArray()
	for i: int in 12:
		tutorial_states.append("%s_tutorial_step_%d" % [prefix, i + 1])
	var states: PackedStringArray = PackedStringArray(["game_waiting_unfed", "game_waiting_back"])
	if not _any_wanted(states) and not _any_wanted(tutorial_states):
		return
	_begin(prefix + "_open")
	var board: Control = await _open_board(WAITING_LEVEL)
	if board == null:
		print("  could not open level %d" % WAITING_LEVEL)
		return
	if _any_wanted(tutorial_states):
		await _visit_tutorial(board, prefix)
	board.call(&"close_dialog")
	await _frames(2)
	if not _any_wanted(states):
		return
	var session: GameSession = board.get(&"session") as GameSession
	_begin("game_waiting_unfed")
	board.call(&"play_solution_step")
	session.apply_actions(WAITING_UNFED)
	board.call(&"refresh_from_session")
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	await _frames(3)
	var marks: int = 0
	for index: int in session.level.collectors.size():
		marks += session.zone_waiting(index)
	if marks == 0:
		var line: String = "game_waiting_unfed | - | marks | no waiting mark after the unfed wave"
		_offenders["waiting|marks"] = line
		_lines.append(line)
	if _wanted("game_waiting_unfed"):
		_scan()
	_begin("game_waiting_back")
	session.apply_actions(WAITING_FED)
	board.call(&"refresh_from_session")
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	await _frames(3)
	var marks_back: int = 0
	for index: int in session.level.collectors.size():
		marks_back += session.zone_waiting(index)
	if marks == 0 or marks_back >= marks:
		var line_back: String = "game_waiting_back | - | marks | the feeding wave took no mark off (%d -> %d)" % [marks, marks_back]
		_offenders["waiting|back"] = line_back
		_lines.append(line_back)
	if _wanted("game_waiting_back"):
		_scan()


## The hint's sentences beyond the first wave of BOARD_LEVELS (header).
func _visit_hints() -> void:
	for kind: StringName in HINT_CHANGES:
		var states: PackedStringArray = PackedStringArray()
		for press: int in HINT_PRESSES:
			states.append("game_hint_%s_%d" % [kind, press + 1])
		if not _any_wanted(states):
			continue
		_begin("game_hint_%s_open" % kind)
		var board: Control = await _open_hint_board(HINT_CHANGES[kind].x, HINT_CHANGES[kind].y)
		if board == null:
			continue
		for press: int in HINT_PRESSES:
			_begin(states[press])
			if int(board.call(&"show_hint")) == HintPlanner.TIER_NONE:
				break
			await _frames(3)
			var top: Dictionary = (board.call(&"get_hint_overlay").get(&"plan") as Dictionary).get("top", {})
			if str(top.get("kind", "")) != str(kind).get_slice("_", 0):
				_missed(states[press], "%s | - | hint | the hint is a '%s'" % [states[press], top.get("kind", "")])
			if _wanted(states[press]):
				_scan()
	for state: String in HINT_READY:
		await _visit_one_hint(state, HINT_READY[state], HintPlanner.TIER_SOLVED)
	for state: String in HINT_LOST:
		await _visit_one_hint(state, HINT_LOST[state], HintPlanner.TIER_LOST)
	if _wanted("game_hint_nudge"):
		_begin("game_hint_nudge_open")
		var board: Control = await _open_hint_board(HINT_NUDGE_LEVEL, 0)
		if board == null:
			return
		board.call(&"show_hint")
		board.call(&"hide_hint")
		_begin("game_hint_nudge")
		await _play_wave(board, true)
		var line: String = (board.find_child("Status", true, false) as Label).text
		if not line.contains(OPEN + "This wave needs a change." + CLOSE):
			_missed("game_hint_nudge", "game_hint_nudge | - | hint | the line does not point at the hint: %s" % line)
		_scan()


## One press on level `n` that must show `tier`: ready with the stored moves
## on the board, or lost after a wave with nothing on it.
func _visit_one_hint(state: String, n: int, tier: int) -> void:
	if not _wanted(state):
		return
	_begin(state + "_open")
	var board: Control = await _open_hint_board(n, 0)
	if board == null:
		return
	if tier == HintPlanner.TIER_SOLVED:
		board.call(&"play_solution_step")
	else:
		await _play_wave(board, false)
	_begin(state)
	var shown: int = int(board.call(&"show_hint"))
	await _frames(3)
	if shown != tier:
		_missed(state, "%s | - | hint | the press shows tier %d, not %d" % [state, shown, tier])
	_scan()


## Level `n` after `waves` waves of its stored solution, null when it does
## not open.
func _open_hint_board(n: int, waves: int) -> Control:
	var board: Control = await _open_board(n)
	if board == null:
		print("  could not open level %d" % n)
		return null
	board.call(&"close_dialog")
	await _frames(2)
	for wave: int in waves:
		await _play_wave(board, true)
	return board


## Sends the wave of `board`, with the stored moves on it or as it is.
func _play_wave(board: Control, stored: bool) -> void:
	if stored:
		board.call(&"play_solution_step")
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	board.call(&"_process", 10.0)
	await _frames(3)


## Records that a state could not be reached, as an offender.
func _missed(key: String, line: String) -> void:
	_offenders[key] = line
	_lines.append(line)


## Follow me (spec 15.30 as amended 2026-12-11): FOLLOW_LEVEL on a save with
## one try that was not won and no star. Reduced motion is on in this sweep,
## so the demo shows its still marks at once and holds no clock. It runs
## after every other visit, because it needs its own save; the save of the
## run is put back after it.
func _visit_follow() -> void:
	var prefix: String = "game_level_%02d_follow" % FOLLOW_LEVEL
	var states: PackedStringArray = PackedStringArray([prefix, prefix + "_ready", prefix + "_wave_2"])
	if not _any_wanted(states):
		return
	_saves.call(&"reset_progress")
	_saves.call(&"mark_all_tutorials_seen")
	_saves.call(&"note_fail", FOLLOW_LEVEL)
	_begin(prefix)
	var board: Control = await _open_board(FOLLOW_LEVEL)
	if board == null:
		print("  could not open level %d" % FOLLOW_LEVEL)
	else:
		await _visit_follow_board(board, prefix)
	_saves.call(&"reset_progress")
	_saves.call(&"record_result", 1, 230, 3)
	_saves.call(&"record_result", 11, 170, 2)
	_saves.call(&"mark_all_tutorials_seen")


func _visit_follow_board(board: Control, prefix: String) -> void:
	board.call(&"close_dialog")
	# The demo starts once the game has been quiet for a moment
	# (GameBoard.FOLLOW_QUIET_SEC after the entry line and the cue): one
	# long frame by hand is that moment and the start.
	board.call(&"_process", 1.0)
	await _frames(3)
	if not bool(board.call(&"follow_active")) or (board.call(&"follow_marks_now") as Array).size() != 2:
		_missed(prefix + "|demo", "%s | - | follow | the demo did not start with its two marks" % prefix)
		return
	# The start: the announcement and the two "place here" notes.
	if _wanted(prefix):
		_scan()
	# Both placed and a third Kin beside them: "turn it" and "not needed".
	board.call(&"place_operator_at", FOLLOW_FIRST)
	board.call(&"place_operator_at", FOLLOW_SECOND)
	board.call(&"place_operator_at", FOLLOW_SPARE)
	await _frames(2)
	if (board.call(&"follow_marks_now") as Array).size() != 2:
		_missed(prefix + "|notes", "%s | - | follow | no turn mark and no spare mark after three placements" % prefix)
	if _wanted(prefix):
		_scan()
	# The stored wave exactly: the edit's announcement ends with the ready line.
	board.call(&"remove_operator_at", FOLLOW_SPARE)
	_begin(prefix + "_ready")
	board.call(&"rotate_operator_at", FOLLOW_SECOND)
	await _frames(2)
	if not bool(board.call(&"follow_ready")):
		_missed(prefix + "|ready", "%s_ready | - | follow | the board did not reach the stored wave" % prefix)
		return
	if _wanted(prefix + "_ready"):
		_scan()
	# Wave 2: the move, announced once the wave banner has gone.
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	_begin(prefix + "_wave_2")
	board.call(&"_process", 10.0)
	await _frames(3)
	var marks: Array = board.call(&"follow_marks_now")
	if not bool(board.call(&"follow_active")) or marks.size() != 1:
		_missed(prefix + "|wave_2", "%s_wave_2 | - | follow | wave 2's demo did not start with its one mark" % prefix)
		return
	if _wanted(prefix + "_wave_2"):
		_scan()


## The first world (Task 6.3): FIRST_WORLD_LEVELS with no countdown and so
## no Pulse (levels 1-13). A finished try is noted first, with no star, so no
## follow-me demo stands in front of the plain lines. Runs after the follow
## visit has put the run's save back.
func _visit_first_world() -> void:
	for n: int in FIRST_WORLD_LEVELS:
		var prefix: String = "game_level_%02d" % n
		var states: PackedStringArray = PackedStringArray([prefix + "_cue", prefix + "_plan", prefix + "_ready", prefix + "_after_pulse"])
		if not _any_wanted(states):
			continue
		_saves.call(&"note_attempt", n)
		_begin(prefix + "_open")
		var board: Control = await _open_board(n)
		if board == null:
			print("  could not open level %d" % n)
			continue
		var opened: LevelData = board.get(&"level") as LevelData
		if opened != null and opened.has_auto_pulse():
			_missed(prefix + "|countdown", "%s | - | countdown | level %d has a countdown; the first world gives it none" % [prefix, n])
		# Its cue on the status line, as announced when the board opened.
		if _wanted(prefix + "_cue") and opened != null and opened.has_cue():
			_state = prefix + "_cue"
			await _frames(2)
			if not bool(board.call(&"is_cue_shown")):
				_missed(prefix + "|cue", "%s_cue | - | cue | the level's cue is not on the status line" % prefix)
			_scan()
		board.call(&"close_dialog")
		await _frames(2)
		if _wanted(prefix + "_plan"):
			_begin(prefix + "_plan")
			board.call(&"refresh_from_session")
			await _frames(2)
			_scan()
		# The stored wave placed: the ready line (one wave) or the line that
		# sends the wave (a wave before the last).
		_begin(prefix + "_ready")
		board.call(&"play_solution_step")
		await _frames(2)
		if _wanted(prefix + "_ready"):
			_scan()
		var session: GameSession = board.get(&"session") as GameSession
		if session == null or session.turns_total < 2 or not _wanted(prefix + "_after_pulse"):
			continue
		_begin(prefix + "_after_pulse")
		board.call(&"start_pulse")
		board.call(&"skip_replay")
		await _frames(3)
		_scan()


## A miss on the first stretch (RETRY in game_board.gd, spec 15.41; Task
## 7.2): MISS_LEVEL on its first visit (no try, no star: the cue only, no
## tutorial and no demo), MISS_LAYOUT placed, the pulse a tap on the
## Observer, the replay and the end banner cut short (each as the player's
## skip). The board then plans again with the pieces kept and the miss line
## on the status line ("5 of 3: 2 too many. Change the board, then tap the
## Observer."), announced, and the Observer's cell ends its description
## with how it missed: game_level_05_miss. Runs last: it adds a finished
## try that was not won to the run's save, which no state after it reads.
func _visit_miss() -> void:
	var state: String = "game_level_%02d_miss" % MISS_LEVEL
	if not _wanted(state):
		return
	_begin(state + "_open")
	var board: Control = await _open_board(MISS_LEVEL)
	if board == null:
		_missed(state + "|open", "%s | - | miss | could not open level %d" % [state, MISS_LEVEL])
		return
	board.call(&"close_dialog")
	await _frames(2)
	var session: GameSession = board.get(&"session") as GameSession
	if session == null or session.grid.collectors.is_empty():
		_missed(state + "|session", "%s | - | miss | level %d has no session or no Observer" % [state, MISS_LEVEL])
		return
	for placed: Array in MISS_LAYOUT:
		board.call(&"place_operator_at", placed[0], GameTypes.OpType.ADDER, placed[1])
	await _frames(2)
	if bool(board.call(&"board_ready")):
		_missed(state + "|layout", "%s | - | miss | MISS_LAYOUT wins level %d; it must miss" % [state, MISS_LEVEL])
		return
	_begin(state)
	var observer: Vector2i = session.grid.collectors[0].pos
	board.call(&"_activate_cell", observer)
	board.call(&"skip_replay")
	await _frames(2)
	if not session.is_finished or session.outcome == GameTypes.OUTCOME_WIN or not bool(board.call(&"is_ending")):
		_missed(state + "|pulse", "%s | - | miss | the Observer tap did not end the try in a miss (%s)" % [state, session.outcome])
		return
	# The end banner cut short, as Escape, a tap or Pulse does: the retry.
	board.call(&"skip_replay")
	await _frames(3)
	if _screen_id() != &"game" or bool(board.call(&"is_ending")) or int(board.call(&"misses_this_visit")) != 1 or not bool(board.get(&"_miss_shown")):
		_missed(state + "|retry", "%s | - | miss | the board did not plan again with the miss line" % state)
		return
	_scan()


func _visit_tutorial(board: Control, prefix: String) -> void:
	if not board.call(&"is_tutorial_open"):
		if not bool(board.call(&"open_tutorial", 0)):
			print("  %s: no tutorial" % prefix)
			return
	var tutorial: Node = board.call(&"get_tutorial")
	var total: int = int(tutorial.call(&"step_count"))
	for step: int in total:
		var state: String = "%s_tutorial_step_%d" % [prefix, step + 1]
		if step > 0:
			_announcements.clear()
		_state = state
		await _frames(2)
		if tutorial.has_method(&"finish_animation"):
			tutorial.call(&"finish_animation")
			await _frames(1)
		if _wanted(state):
			_scan()
		if step + 1 < total:
			tutorial.call(&"next")
	board.call(&"close_dialog")
	await _frames(1)


## Level 1 is guided and a one-move board: the failure and the 3-star win are
## played on level 29 (Barriers, three waves, a cap) instead.
const ATTEMPT_LEVEL: int = 29


## The attempts, played on the real board: [tag, level, plan] with plan
## "none", "static" (the first turn's solution actions, left in place) or
## "solution".
func _attempts() -> Array[Array]:
	var attempts: Array[Array] = [["fail", ATTEMPT_LEVEL, "none"]]
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var tried: GameSession = _play_headless(number)
		if tried != null and tried.outcome == GameTypes.OUTCOME_WIN and tried.stars < 3:
			attempts.append(["win", number, "static"])
			break
	attempts.append(["win3", ATTEMPT_LEVEL, "solution"])
	return attempts


## Level `number` with its first turn's solution left in place, headless.
func _play_headless(number: int) -> GameSession:
	var level: Variant = _levels.call(&"load_level", number)
	if level == null:
		return null
	var session: GameSession = GameSession.create(level)
	var turns: int = 0
	while not session.is_finished and turns < 200:
		if turns == 0:
			session.apply_actions(session.solution_actions_for_current_turn())
		session.resolve_pulse()
		turns += 1
	return session if session.is_finished else null


func _visit_results() -> void:
	if not _any_wanted(_attempt_states("fail") + _attempt_states("win") + _attempt_states("win3")):
		return
	for attempt: Array in _attempts():
		var tag: String = attempt[0]
		var n: int = attempt[1]
		var plan: String = attempt[2]
		if not _any_wanted(_attempt_states(tag)):
			continue
		_begin("board_ending_%s" % tag)
		var board: Control = await _open_board(n)
		if board == null:
			print("  could not open level %d" % n)
			continue
		board.call(&"close_dialog")
		await _frames(1)
		var session: GameSession = board.get(&"session") as GameSession
		var guard: int = 0
		while session != null and not session.is_finished and guard < 64:
			if plan == "solution" or (plan == "static" and guard == 0):
				board.call(&"play_solution_step")
			guard += 1
			board.call(&"start_pulse")
			board.call(&"skip_replay")
			await process_frame
		await _frames(2)
		if _wanted("board_ending_%s" % tag):
			_scan()
		if not await _wait_until(func() -> bool: return _screen_id() == &"level_complete", 8.0):
			print("  %s: the result screen did not open" % tag)
			continue
		await _frames(3)
		var screen: Control = _screen()
		if _verbose:
			print("  attempt %s: level %d, outcome %s, %d star(s)" % [tag, n, session.outcome, session.stars])
		for tab: StringName in [&"summary", &"mistakes"]:
			var state: String = "result_%s_%s" % [tag, tab]
			if not _wanted(state):
				continue
			_begin(state)
			if not bool(screen.call(&"open_tab", tab)):
				continue
			await _frames(3)
			_scan()
		var card_state: String = "result_%s_card_open" % tag
		if _wanted(card_state) and bool(screen.call(&"open_tab", &"mistakes")):
			var rows: Array = screen.call(&"card_rows")
			if not rows.is_empty():
				_begin(card_state)
				for row: Variant in rows:
					if bool(screen.call(&"card_has_advice", row)):
						screen.call(&"set_card_open", row, true)
				screen.call(&"finish_flips")
				await _frames(3)
				_scan()
		if tag == "fail" and _wanted("game_retry_mistakes"):
			var retry: Button = screen.find_child("RetryMistakesButton", true, false) as Button
			if retry != null and retry.is_visible_in_tree():
				_begin("game_retry_mistakes")
				retry.pressed.emit()
				await _frames(4)
				var again: Control = _screen()
				if again != null and _screen_id() == &"game":
					var pacer: Node = again.get_node_or_null("WavePacer")
					if pacer != null:
						pacer.set_process(false)
					again.call(&"close_dialog")
					await _frames(2)
					_scan()


# ----------------------------------------------------------------------------
# Reading and judging texts
# ----------------------------------------------------------------------------

## Reads every text of the current state and records the offenders.
func _scan() -> void:
	_states_run += 1
	var before: int = _offenders.size()
	var read: int = 0
	for child: Node in root.get_children():
		read += _walk(child)
	for text: String in _announcements:
		read += 1
		_judge(NodePath("GameEvents"), "announce", text)
	_announcements.clear()
	_texts_read += read
	if _verbose:
		print("  %-40s %4d text(s), %d new offender(s)" % [_state, read, _offenders.size() - before])


func _skipped_script(node: Node) -> bool:
	var script: Script = node.get_script() as Script
	if script == null:
		return false
	var path: String = script.resource_path
	for dir: String in SKIPPED_SCRIPT_DIRS:
		if path.begins_with(dir):
			return true
	return false


func _walk(node: Node) -> int:
	if _skipped_script(node):
		return 0
	if node is Window and not (node as Window).visible:
		return 0
	if node is CanvasItem and not (node as CanvasItem).visible:
		return 0
	var read: int = 0
	if node is Control and (node as Control).is_visible_in_tree():
		read += _read_control(node as Control)
	if node.has_method(&"drawn_texts"):
		var drawn: Variant = node.call(&"drawn_texts")
		if drawn is PackedStringArray or drawn is Array:
			for text: Variant in drawn:
				read += 1
				_judge(root.get_path_to(node), "drawn:drawn_texts", str(text))
	for child: Node in node.get_children():
		read += _walk(child)
	return read


func _read_control(control: Control) -> int:
	var path: NodePath = root.get_path_to(control)
	var found: Array[Array] = []
	if control is Label:
		found.append(["text", control.atr((control as Label).text)])
	elif control is Button:
		found.append(["text", control.atr((control as Button).text)])
	elif control is RichTextLabel:
		found.append(["parsed", (control as RichTextLabel).get_parsed_text()])
	elif control is LineEdit:
		found.append(["text", (control as LineEdit).text])
		found.append(["placeholder", control.atr((control as LineEdit).placeholder_text)])
	elif control is TextEdit:
		found.append(["placeholder", control.atr((control as TextEdit).placeholder_text)])
	if control is OptionButton:
		var option: OptionButton = control
		for i: int in option.item_count:
			found.append(["item[%d]" % i, control.atr(option.get_item_text(i))])
	if control is TabBar:
		var bar: TabBar = control
		for i: int in bar.tab_count:
			found.append(["tab[%d]" % i, control.atr(bar.get_tab_title(i))])
	if control is TabContainer:
		var tabs: TabContainer = control
		for i: int in tabs.get_tab_count():
			found.append(["tab[%d]" % i, control.atr(tabs.get_tab_title(i))])
	found.append(["tooltip", control.atr(control.tooltip_text)])
	found.append(["a11y_name", str(control.get(&"accessibility_name"))])
	found.append(["a11y_desc", str(control.get(&"accessibility_description"))])
	var script: Script = control.get_script() as Script
	if script != null:
		var probes: Variant = DRAWN_PROBES.get(script.resource_path.get_file())
		if probes is Array:
			for method: String in probes:
				if control.has_method(method):
					found.append(["drawn:" + method, str(control.call(method))])
		if script.resource_path.get_file() == "tutorial_caption.gd":
			found.append(["drawn:caption", _caption_text(control)])
	# The Pulse face (src/ui/pulse_face.gd) draws Pulse's word and the
	# countdown on the Pulse button.
	if control.has_meta(&"pulse_face"):
		var face: Object = control.get_meta(&"pulse_face") as Object
		if face != null and face.has_method(&"drawn_texts"):
			for text: String in face.call(&"drawn_texts"):
				found.append(["drawn:pulse_face", text])
	var read: int = 0
	for pair: Array in found:
		var text: String = pair[1]
		if text.strip_edges().is_empty() or text == "<null>":
			continue
		read += 1
		_judge(path, pair[0], text)
	return read


## The words a TutorialCaption draws (its private `_words`, each Word's
## pre + shown_text() + post, joined with spaces).
func _caption_text(caption: Control) -> String:
	var words: Variant = caption.get(&"_words")
	if not words is Array:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for word: Variant in words:
		if word is Object:
			var item: Object = word
			parts.append(str(item.get(&"pre")) + str(item.call(&"shown_text")) + str(item.get(&"post")))
	return " ".join(parts)


func _judge(path: NodePath, property: String, text: String) -> void:
	if _dump:
		print("    %s | %s | %s" % [path, property, text.replace("\n", "\\n")])
	var bad: PackedStringArray = _leftover(text)
	if bad.is_empty():
		return
	var shown_path: String = _auto_name_re.sub(str(path), "@$1@", true)
	var key: String = "%s|%s|%s" % [shown_path, property, text]
	if _offenders.has(key):
		return
	var line: String = "%s | %s | %s | %s" % [_state, shown_path, property, text.replace("\n", "\\n")]
	_offenders[key] = line
	_lines.append(line)


## The words of `text` that are outside every ‹ › span and not allowed to
## stay untranslated ([] = clean).
func _leftover(text: String) -> PackedStringArray:
	var outside: String = ""
	var depth: int = 0
	for i: int in text.length():
		var ch: String = text[i]
		if ch == OPEN:
			depth += 1
			outside += " "
		elif ch == CLOSE:
			depth = maxi(0, depth - 1)
			outside += " "
		elif depth == 0:
			outside += ch
	outside = _phrase_re.sub(outside, " ", true)
	var bad: PackedStringArray = PackedStringArray()
	for found: RegExMatch in _word_re.search_all(outside):
		var word: String = found.get_string()
		if word.length() <= 1:
			continue
		# Exact case (or all capitals, as a heading may set it): a lower-case
		# "decay" or "observer" is an English word left untranslated, not a name.
		if _allowed_words.has(word):
			continue
		if _roman_re.search(word) != null:
			continue
		bad.append(word)
	return bad


## Checks the judge itself on known texts. False (and prints why) when it
## would miss English or flag an allowed word.
func _self_test() -> bool:
	var cases: Dictionary = {
		"Hello ‹World›": ["Hello"],
		"‹Level %d: ‹First Light›› done": ["done"],
		"‹a› Kin [+], Tides, Echoes, EQUILIBRIUM, Overlord, Basis": [],
		"Page Down, Ctrl+Tab, F5, C1, x2, 12 px, III": [],
		# Described keys (KeyBindings.KEY_WORDS) are words of the language.
		"Up arrow": ["Up", "arrow"],
		"Quantum Equilibrium State of Notion": [],
		"Nederlands עברית Русский": [],
		"Solution step failed: Kin": ["Solution", "step", "failed"],
		"Table": ["Table"],
		# Names count only in their own case (or all capitals).
		"decay, observer, kin, DECAY": ["decay", "observer", "kin"],
	}
	var ok: bool = true
	for text: String in cases:
		var expected: PackedStringArray = PackedStringArray(cases[text])
		var got: PackedStringArray = _leftover(text)
		if got != expected:
			print("FAIL  self test: '%s' -> %s, expected %s" % [text, got, expected])
			ok = false
	return ok


func _build_matchers() -> void:
	_word_re = RegEx.create_from_string("\\p{L}+")
	_roman_re = RegEx.create_from_string("^[IVXLC]+$")
	_auto_name_re = RegEx.create_from_string("@([A-Za-z_]+)@\\d+")
	var phrases: Array[String] = [Names.GAME_TITLE, Names.GAME_SUBTITLE]
	for value: Variant in KeyBindings.KEY_NAMES.values():
		phrases.append(str(value))
	for code: StringName in I18n.NATIVE_NAMES:
		phrases.append(I18n.NATIVE_NAMES[code])
	var single: Array[String] = []
	single.append_array(Names.OPERATORS)
	single.append_array(Names.OPERATOR_PLURALS)
	single.append_array([Names.EQUILIBRIUM, Names.BASIS, Names.OVERLORD])
	# The story names (spec 15.27) are proper names too. World headings are
	# translated, so they are not allowed words.
	single.append_array(Names.PARTICLES)
	single.append_array([Names.EMITTER, Names.EMITTERS, Names.OBSERVER, Names.OBSERVERS, Names.BARRIER, Names.BARRIERS])
	single.append_array(EXTRA_KEY_WORDS)
	single.append_array(UNIT_WORDS)
	for word: String in single:
		_allowed_words[word] = true
		_allowed_words[word.to_upper()] = true
	# Longest first, so "Up arrow" goes before "Up".
	phrases.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var escaped: PackedStringArray = PackedStringArray()
	for phrase: String in phrases:
		escaped.append(_escape(phrase))
	_phrase_re = RegEx.create_from_string("(?i)(?<!\\p{L})(?:%s)(?!\\p{L})" % "|".join(escaped))


func _escape(text: String) -> String:
	var out: String = ""
	for i: int in text.length():
		var ch: String = text[i]
		if "\\^$.|?*+()[]{}".contains(ch):
			out += "\\"
		out += ch
	return out
