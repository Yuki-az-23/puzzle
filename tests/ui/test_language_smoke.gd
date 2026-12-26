extends SceneTree
## Headless smoke test of the language picker (spec 15.22) through the real
## Main (res://src/main/main.tscn) and its autoloads.
##
##   godot --headless --path . --script res://tests/ui/test_language_smoke.gd
##
## Covers, all with the keyboard (InputEventAction / push_input):
##   - the title's language bar at the bottom edge: open on the first title
##     of a launch (seven flags in I18n.LANGUAGES order, exactly the active
##     one marked, a row, left to right, below the menu), folded after
##     FIRST_SHOW_SECONDS (driven with step()), the countdown waiting while
##     a flag has the focus; Escape folds an open bar; the folded bar is one
##     button with the active flag; Down from Quit reaches it, Up goes back;
##     Confirm opens the row with the focus on the active flag and no
##     countdown; Right + Confirm on a flag switches the language
##     (I18n.language(), SettingsManager.language, a known label now reads
##     its translation through atr()); Main reopens the title with the bar
##     folded and the focus on it; the play data question disables the
##     folded bar; the bar (all seven flags) and the panel fit 960x540 and
##     390x664 at font scale 2.0;
##     upright (spec 15.25, 390x664 and 360x560 at font scales 1.0 and 2.0)
##     the bar, open and folded, is inside the window with seven flags of at
##     least 44 x 44, the menu ends above it (where the title does not
##     scroll), Down from the last menu button reaches it and Up returns;
##     a language picked upright reopens the title upright, the bar folded
##     and focused (the language it found is put back after);
##   - the HUD picker on a board level (level 44, one wave played, the next
##     wave's operators placed): Confirm on the HUD's language button opens
##     the list with the focus on the active language, Down + Confirm
##     chooses Hebrew; the board comes back on the same wave with the same placed
##     operators (resume state: turns and current layout), the focus is on
##     the language button again;
##   - the HUD popup upright (spec 15.25, 390x664, level 44, one wave
##     played): the language button is at least 44 x 44 and the list is what
##     language_list_checks.gd asks (a line per language with its flag and
##     name, inside the window, lined up with its button),
##     the focus starts on the active language; Down + Confirm picks the
##     next language and the board comes back upright on the same wave with
##     the same placed operators and the focus on the language button (the
##     language it found is put back after);
##   - Hebrew: the root and the screen lay out right to left, the board and
##     the operator tray stay left to right, the HUD column follows the
##     language;
##   - Hebrew, the arrow keys: Right moves to the control drawn on the
##     right, Left to the one on the left, on the level select cards, the
##     Settings tab bar and the Settings flags (mirrored rows);
##   - Hebrew, "Retry with notes on the board": markers whose notes were
##     written in English are written again in Hebrew when the board opens
##     with the attempt record;
##   - the Settings screen's Display tab, Language row: Left + Confirm
##     chooses Russian; Main reopens Settings on the Display tab with the
##     focus on the new active flag;
##   - the setting survives a flush + load_from_disk of settings.cfg;
##   - a language change while the last wave is replayed, and one during
##     the end banner, lead on to the result screen of that attempt (not
##     back to the board);
##   - after a miss on level 1 (stars by pieces, RETRY) a change during the
##     end banner reopens the board with the Kin kept and the miss line in
##     the new language (Dutch, then back to Russian);
##   - back to English from the title bar: left to right again, labels
##     read English, I18n.language() is "en".
##   - follow me (spec 15.30 as amended 2026-12-11): on level 14 after one
##     try that was not won, a language change reopens the board with the
##     same marks and the cells' "Follow me: ..." notes written in the new
##     language (Dutch, then English again), with no second animation and
##     no second "Follow me." announcement.
##   - what is heard of it on the web: the level and the language, and no
##     "You are here" for a cell, since the focus goes back to the flag; a
##     click on the cell the cursor stands on takes it from there. After a
##     change in Settings the focus is on the board, and it says where.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files; the
## language is set back to English and everything is put back at the end.
##
## Exit code = number of failed checks (99 = the run hung).

const I18n := preload("res://src/systems/i18n.gd")
const LanguageListChecks := preload("res://tests/ui/language_list_checks.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const GameBoardScript := preload("res://src/main/game_board.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const CursorSpeech := preload("res://src/ui/cursor_speech.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_language_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_language_smoke_settings.cfg"
const WATCHDOG_SEC: float = 90.0
## A board level with more than one wave (the rewind smoke test uses it too).
const LEVEL: int = 44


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
var _main: Control = null


func _initialize() -> void:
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


## An input action (press and release) through the root viewport.
func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


func _screen() -> Node:
	var node: Variant = _main.get(&"current_screen")
	return node if node is Node else null


func _screen_id() -> StringName:
	var id: Variant = _main.get(&"current_screen_id")
	return id if id is StringName else &""


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _focus() -> Control:
	return root.gui_get_focus_owner()


## The language code of a flag button (null and other controls: &"").
func _code_of(control: Control) -> StringName:
	if control == null or not (&"code" in control):
		return &""
	return StringName(control.get(&"code"))


## The code of the flag among `flags` that has the focus (a popup is its
## own viewport, so the root's focus owner does not see it).
func _focused_flag(flags: Array) -> StringName:
	for flag: Control in flags:
		if is_instance_valid(flag) and flag.has_focus():
			return _code_of(flag)
	return &""


## Waits for Main's deferred reload after a language change.
func _await_reload() -> void:
	await _frames(6)


func _run() -> void:
	print("")
	print("=== language picker smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	if _events == null or _settings == null or _save == null:
		print("  FAIL  the autoloads are missing")
		quit(1)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_unlock_all: bool = _save.get(&"unlock_all")
	var real_settings_path: String = _settings.get(&"settings_path")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", true)
	# No pass here is about a first visit (spec 15.40: a tutorial opens on a
	# level's first visit), so every board opens with no tutorial over it.
	_save.call(&"mark_all_tutorials_seen")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_language", I18n.ENGLISH)
	_check(I18n.language() == I18n.ENGLISH, "the run starts in English")

	LanguagePicker.reset_first_show()
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	await _test_title_bar()
	await _test_hud_portrait()
	await _test_hud_picker()
	await _test_rtl_arrows()
	await _test_mistakes_follow_language()
	await _test_settings_row()
	_test_round_trip()
	await _test_change_at_level_end(true)
	await _test_change_at_level_end(false)
	await _test_change_after_a_miss()
	# Those two wins are progress in the scratch save; forget them, so the
	# title's first button reads "Play" again, as on a fresh start.
	_save.call(&"reset_progress")
	_save.call(&"mark_all_tutorials_seen")
	await _test_back_to_english()
	await _test_reveal_after_reload()
	await _test_follow_notes_follow_language()
	await _test_hint_follows_language()
	await _test_heard_after_a_change()

	_section("teardown")
	_main.queue_free()
	await _frames(2)
	_settings.call(&"set_language", I18n.ENGLISH)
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
# Title
# ----------------------------------------------------------------------------

func _test_title_bar() -> void:
	_section("title: the language bar, first show")
	_check(_screen_id() == &"title", "Main starts on the title (%s)" % _screen_id())
	var picker: Node = _screen().get(&"language_picker") if _screen() != null else null
	if not _check(picker != null, "the title has a language picker"):
		return
	picker.set_process(false)
	_check(bool(picker.call(&"is_open")), "the bar is open on the first title of the launch")
	var left: float = picker.call(&"first_show_left")
	_check(left > LanguagePicker.FIRST_SHOW_SECONDS - 0.5, "its countdown runs (%.2f s left)" % left)
	var flags: Array = picker.call(&"flag_buttons")
	var codes: Array[StringName] = []
	var marked: Array[StringName] = []
	for flag: Control in flags:
		codes.append(_code_of(flag))
		if bool(flag.get(&"active")):
			marked.append(_code_of(flag))
	_check(codes == I18n.LANGUAGES, "seven flags in I18n.LANGUAGES order (%s)" % str(codes))
	_check(I18n.LANGUAGES == [&"rm", &"nl", &"pl", &"uk", &"en", &"he", &"ru"], "the order is Romansh, Dutch, Polish, Ukrainian, English, Hebrew, Russian")
	_check(marked == [I18n.ENGLISH], "only the English flag is marked active (%s)" % str(marked))
	_check(not bool(picker.get(&"vertical")), "the flags are a row")
	_check(not (picker as Control).is_layout_rtl(), "the row is laid out left to right")
	var all_named: bool = true
	var ordered: bool = true
	var last_x: float = -INF
	for flag: Control in flags:
		all_named = all_named and flag.accessibility_name == I18n.t("Language: %s") % I18n.native_name(_code_of(flag)) and flag.tooltip_text == I18n.native_name(_code_of(flag)) and flag.size.x >= 43.5 and flag.size.y >= 43.5
		ordered = ordered and flag.get_global_rect().position.x > last_x
		last_x = flag.get_global_rect().position.x
	_check(all_named, "each flag is named 'Language: <its own name>', shows that name and is at least 44 x 44")
	_check(ordered, "the flags are drawn left to right in that order")
	var bar_rect: Rect2 = (picker as Control).get_global_rect()
	var view: Vector2 = (_screen() as Control).size
	_check(bar_rect.end.y <= view.y + 0.5 and bar_rect.end.y >= view.y - 40.0, "the bar sits at the bottom edge (%.0f of %.0f)" % [bar_rect.end.y, view.y])
	var edge: float = float(int(_screen().get(&"_edge")))
	_check(absf(bar_rect.end.x - (view.x - edge)) < 2.0, "the bar sits at the footer's right end (%.0f of %.0f, edge %.0f)" % [bar_rect.end.x, view.x, edge])
	var play: Button = _find("PlayButton") as Button
	var quit_button: Button = _find("QuitButton") as Button
	var last_menu: Button = quit_button if quit_button != null and quit_button.is_visible_in_tree() else _find("SettingsButton") as Button
	_check(last_menu != null and last_menu.get_global_rect().end.y <= bar_rect.position.y, "the menu stays above the bar")

	# The countdown waits while a flag has the focus.
	(flags[3] as Control).grab_focus()
	await _frames(1)
	picker.call(&"step", 10.0)
	_check(bool(picker.call(&"is_open")), "the countdown waits while a flag has the focus")
	play.grab_focus()
	await _frames(1)
	_check(is_equal_approx(float(picker.call(&"first_show_left")), left), "no time went by meanwhile")
	picker.call(&"step", left - 0.1)
	_check(bool(picker.call(&"is_open")), "still open just before the time is up")
	picker.call(&"step", 0.2)
	_check(not bool(picker.call(&"is_open")), "folded after %.0f seconds" % LanguagePicker.FIRST_SHOW_SECONDS)
	_check(_focus() == play, "folding by itself does not move the focus (%s)" % _focus())
	_check((picker.call(&"flag_buttons") as Array).is_empty(), "no flags while folded")
	var toggle: Control = picker.call(&"toggle_button")
	_check(toggle != null and toggle.is_visible_in_tree() and _code_of(toggle) == I18n.ENGLISH, "the folded bar is one button with the English flag")
	_check(toggle != null and toggle.size.x >= 43.5 and toggle.size.y >= 43.5, "the folded button is at least 44 x 44")
	var folded_rect: Rect2 = (picker as Control).get_global_rect()
	_check(absf(folded_rect.end.x - (view.x - edge)) < 2.0 and folded_rect.end.y <= view.y + 0.5, "the folded bar stays at the footer's right end (%.0f)" % folded_rect.end.x)

	_section("title: the folded bar by keyboard")
	last_menu.grab_focus()
	await _frames(1)
	await _tap(&"ui_down")
	_check(_focus() == toggle, "Down from the last menu button reaches the bar (%s)" % _focus())
	await _tap(&"ui_up")
	_check(_focus() == last_menu, "Up from the bar goes back to the menu (%s)" % _focus())
	await _tap(&"ui_down")
	await _tap(&"ui_accept")
	_check(bool(picker.call(&"is_open")), "Confirm on the bar opens the row")
	_check(float(picker.call(&"first_show_left")) < 0.0, "an opened bar has no countdown")
	_check(_code_of(_focus()) == I18n.ENGLISH, "the focus is on the active flag (%s)" % _code_of(_focus()))
	await _tap(&"ui_up")
	_check(_focus() == last_menu, "Up from a flag goes back to the menu (%s)" % _focus())
	_screen().call(&"handle_back")
	await _frames(1)
	_check(not bool(picker.call(&"is_open")), "Escape folds the open bar")
	_check(_focus() == last_menu, "and leaves the focus where it was (%s)" % _focus())
	await _tap(&"ui_down")
	await _tap(&"ui_accept")
	_check(_screen().call(&"handle_back") and not bool(picker.call(&"is_open")), "Escape with the focus in the bar folds it")
	await _frames(1)
	_check(_focus() == picker.call(&"toggle_button"), "and puts the focus on the bar's button (%s)" % _focus())

	_section("title: choosing Dutch")
	await _tap(&"ui_accept")
	await _tap(&"ui_left")
	await _tap(&"ui_left")
	await _tap(&"ui_left")
	_check(_code_of(_focus()) == &"nl", "Left three times walks the row to Dutch, past Ukrainian and Polish (%s)" % _code_of(_focus()))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == &"nl", "the language is Dutch (%s)" % I18n.language())
	_check(StringName(_settings.get(&"language")) == &"nl", "SettingsManager.language is nl")
	_check(_screen_id() == &"title", "Main reopened the title (%s)" % _screen_id())
	var new_play: Button = _find("PlayButton") as Button
	var shown: String = new_play.atr(new_play.text) if new_play != null else ""
	_check(new_play != null and shown == I18n.t("Play") and shown != "Play", "Play now reads '%s' (atr)" % shown)
	var settings_label: String = (_find("SettingsButton") as Button).atr("Settings") if _find("SettingsButton") != null else ""
	_check(settings_label == I18n.t("Settings") and settings_label != "Settings", "Settings now reads '%s'" % settings_label)
	var picker2: Node = _screen().get(&"language_picker")
	_check(not bool(picker2.call(&"is_open")), "the bar comes back folded (no second first show)")
	var toggle2: Control = picker2.call(&"toggle_button")
	_check(toggle2 != null and _focus() == toggle2, "the focus is on the folded bar (%s)" % _focus())
	_check(_code_of(toggle2) == &"nl", "which shows the Dutch flag (%s)" % _code_of(toggle2))
	_check(not root.is_layout_rtl(), "Dutch keeps the root left to right")

	_section("title: the play data question blocks the bar")
	var dialog: Node = _screen().call(&"show_consent")
	await _frames(2)
	_check(toggle2.disabled and toggle2.focus_mode == Control.FOCUS_NONE, "the folded bar is disabled while the question is open")
	dialog.call(&"cancel")
	await _frames(2)
	_check(not toggle2.disabled and toggle2.focus_mode != Control.FOCUS_NONE, "and works again after the answer")

	# A first launch on the web asks the question over the open bar: the 4 s
	# wait for the answer, so the player still sees the seven flags.
	_section("title: the first show waits for the play data question")
	LanguagePicker.reset_first_show()
	await _navigate(&"title")
	var picker3: Node = _screen().get(&"language_picker")
	picker3.set_process(false)
	var left3: float = picker3.call(&"first_show_left")
	var question: Node = _screen().call(&"show_consent")
	await _frames(2)
	picker3.call(&"step", LanguagePicker.FIRST_SHOW_SECONDS + 1.0)
	_check(bool(picker3.call(&"is_open")) and is_equal_approx(float(picker3.call(&"first_show_left")), left3),
		"the bar stays open and its countdown waits while the question is open")
	question.call(&"cancel")
	await _frames(2)
	if _focus() != null:
		_focus().release_focus()  # a focused flag would hold the countdown
	picker3.call(&"step", left3 + 0.1)
	_check(not bool(picker3.call(&"is_open")), "and folds once its time has run after the answer")
	picker3.set_process(true)

	await _test_title_fit()
	await _test_title_portrait()


## The title's bar upright (see the header).
func _test_title_portrait() -> void:
	_section("title: the language bar upright")
	var old_size: Vector2i = root.size
	var old_scale: float = float(_settings.get(&"font_scale"))
	var old_language: StringName = I18n.language()
	for frame: Vector2i in [Vector2i(390, 664), Vector2i(360, 560)]:
		root.size = frame
		await _frames(4)
		_check(bool(UiStyle.portrait_form()), "%dx%d is the portrait form" % [frame.x, frame.y])
		for scale: float in [1.0, 2.0]:
			_settings.call(&"set_font_scale", scale)
			await _navigate(&"title")
			await _frames(3)
			var screen: Control = _screen() as Control
			var picker: Control = screen.get(&"language_picker")
			var view: Rect2 = root.get_visible_rect()
			var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
			var bar_v: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
			var scrolls: bool = bar_v != null and bar_v.max_value - bar_v.page > 0.5
			for open: bool in [true, false]:
				if open:
					picker.call(&"open_row", false)
				else:
					picker.call(&"collapse", false)
				await _frames(3)
				var where: String = "%dx%d font %.1f, %s" % [frame.x, frame.y, scale, "open" if open else "folded"]
				var bar: Rect2 = picker.get_global_rect()
				_check(view.grow(0.5).encloses(bar), "%s: the bar is inside the window (%s in %s)" % [where, bar, view.size])
				var shown: int = 0
				var small: PackedStringArray = PackedStringArray()
				for button: Button in picker.call(&"all_buttons"):
					if not button.is_visible_in_tree():
						continue
					shown += 1
					if button.size.x < 43.5 or button.size.y < 43.5:
						small.append("%s %s" % [_code_of(button), button.size])
				_check(shown == (7 if open else 1), "%s: %d flag button(s) shown (%d)" % [where, 7 if open else 1, shown])
				_check(small.is_empty(), "%s: every flag is at least 44 x 44 %s" % [where, str(small)])
				if not scrolls:
					var lowest: float = -INF
					for button: Button in [_find("PlayButton"), _find("LevelSelectButton"), _find("SettingsButton"), _find("QuitButton")]:
						if button != null and button.is_visible_in_tree():
							lowest = maxf(lowest, button.get_global_rect().end.y)
					_check(lowest <= bar.position.y + 0.5, "%s: the menu ends above the bar (%.0f <= %.0f)" % [where, lowest, bar.position.y])
			if scale == 1.0:
				_check(not scrolls, "%dx%d font 1.0: the title does not scroll" % [frame.x, frame.y])
				var last_menu: Button = _find("QuitButton") as Button
				if last_menu == null or not last_menu.is_visible_in_tree():
					last_menu = _find("SettingsButton") as Button
				last_menu.grab_focus()
				await _frames(1)
				await _tap(&"ui_down")
				_check(_focus() == picker.call(&"focus_target"), "%dx%d: Down from the last menu button reaches the bar (%s)" % [frame.x, frame.y, _focus()])
				await _tap(&"ui_up")
				_check(_focus() == last_menu, "%dx%d: Up from the bar returns to the menu (%s)" % [frame.x, frame.y, _focus()])
	# A language picked upright: the title comes back upright, the bar
	# folded and focused.
	_settings.call(&"set_font_scale", 1.0)
	root.size = Vector2i(390, 664)
	await _navigate(&"title")
	var title_picker: Control = (_screen() as Control).get(&"language_picker")
	title_picker.call(&"open_row", false)
	await _frames(2)
	var pick: StringName = &"ru" if old_language != &"ru" else &"pl"
	title_picker.call(&"choose", pick)
	await _await_reload()
	_check(I18n.language() == pick and _screen_id() == &"title", "a flag picked upright reopens the title in %s" % pick)
	_check(bool(UiStyle.portrait_form()), "still the portrait form")
	var again: Control = (_screen() as Control).get(&"language_picker")
	_check(not bool(again.call(&"is_open")) and _focus() == again.call(&"focus_target"), "the bar is folded with the focus on it")
	_settings.call(&"set_language", old_language)
	await _await_reload()
	_check(I18n.language() == old_language, "back to %s" % old_language)
	_settings.call(&"set_font_scale", old_scale)
	root.size = old_size
	await _frames(4)
	_check(not bool(UiStyle.portrait_form()), "the landscape form again at %dx%d" % [old_size.x, old_size.y])
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")
	await _frames(2)


## The bar (all seven flags) and the menu at font scale 2.0, open and
## folded: at 960x540 and at an upright phone size (390x664).
func _test_title_fit() -> void:
	var window: Window = root
	var old_size: Vector2i = window.size
	var old_scale: float = float(_settings.get(&"font_scale"))
	_settings.call(&"set_font_scale", 2.0)
	for window_size: Vector2i in [Vector2i(960, 540), Vector2i(390, 664)]:
		_section("title: fit at %dx%d, font scale 2.0" % [window_size.x, window_size.y])
		window.size = window_size
		await _navigate(&"title")
		await _frames(4)
		var screen: Control = _screen() as Control
		var picker: Control = screen.get(&"language_picker")
		for open: bool in [false, true]:
			if open:
				picker.call(&"open_row", false)
			await _frames(3)
			var view: Vector2 = screen.size
			var bar: Rect2 = picker.get_global_rect()
			var lowest: float = -INF
			for button: Button in [_find("PlayButton"), _find("LevelSelectButton"), _find("SettingsButton"), _find("QuitButton")]:
				if button != null and button.is_visible_in_tree():
					lowest = maxf(lowest, button.get_global_rect().end.y)
			var state: String = "open" if open else "folded"
			_check(bar.position.x >= -0.5 and bar.end.x <= view.x + 0.5 and bar.end.y <= view.y + 0.5, "%s: the bar is inside the window (%s in %s)" % [state, bar, view])
			_check(lowest <= bar.position.y + 0.5, "%s: the menu ends above the bar (%.0f <= %.0f)" % [state, lowest, bar.position.y])
			if open:
				var flags: Array = picker.call(&"flag_buttons")
				var inside: bool = flags.size() == I18n.LANGUAGES.size()
				for flag: Control in flags:
					var r: Rect2 = flag.get_global_rect()
					inside = inside and r.position.x >= -0.5 and r.end.x <= view.x + 0.5 and r.size.x >= 43.5
				_check(inside, "open: all %d flags are on screen and at least 44 px wide" % I18n.LANGUAGES.size())
		picker.call(&"collapse", false)
	_settings.call(&"set_font_scale", old_scale)
	window.size = old_size
	await _navigate(&"title")
	await _frames(2)


# ----------------------------------------------------------------------------
# HUD picker
# ----------------------------------------------------------------------------

## The HUD's language popup on a phone held upright (spec 15.25).
func _test_hud_portrait() -> void:
	_section("HUD: the language popup upright (390x664)")
	var old_size: Vector2i = root.size
	var old_language: StringName = I18n.language()
	root.size = Vector2i(390, 664)
	await _frames(4)
	_check(bool(UiStyle.portrait_form()), "390x664 is the portrait form")
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Control = _screen() as Control
	if not _check(_screen_id() == &"game" and board != null, "level %d is open upright" % LEVEL):
		return
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(2)
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	await _frames(3)
	board.call(&"skip_replay")
	await _frames(2)
	board.call(&"play_solution_step")
	await _frames(2)
	var before: Dictionary = board.call(&"get_resume_state")
	var turn_before: int = (board.get(&"session") as RefCounted).get(&"turn_index")
	var hud: Node = board.find_child("HUD", true, false)
	var picker: Node = hud.get(&"language_picker") if hud != null else null
	var opener: Button = picker.call(&"opener") if picker != null else null
	if not _check(opener != null and opener.is_visible_in_tree(), "upright, the HUD has its language button"):
		return
	_check(opener.size.x >= 43.5 and opener.size.y >= 43.5, "upright, the language button is at least 44 x 44 (%s)" % opener.size)
	opener.grab_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	await _frames(3)
	_check(bool(picker.call(&"popup_open")), "upright, Confirm on the language button opens the popup")
	var view: Vector2 = root.get_visible_rect().size
	var wrong: PackedStringArray = LanguageListChecks.problems(picker as Control, view)
	_check(wrong.is_empty(), "upright, the list of languages is whole and in its place %s" % str(wrong))
	var flags: Array = picker.call(&"flag_buttons")
	_check(_focused_flag(flags) == old_language, "the focus is on the active language (%s)" % _focused_flag(flags))
	await _tap(&"ui_down")
	var pick: StringName = _focused_flag(flags)
	_check(pick != old_language and pick != &"", "Down moves to another language (%s)" % pick)
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == pick, "the language is %s (%s)" % [pick, I18n.language()])
	_check(bool(UiStyle.portrait_form()), "still the portrait form")
	var reloaded: Control = _screen() as Control
	if _check(_screen_id() == &"game" and reloaded != null and reloaded != board, "Main reopened the board upright (%s)" % _screen_id()):
		var reloaded_pacer: Node = reloaded.get_node_or_null("WavePacer")
		if reloaded_pacer != null:
			reloaded_pacer.set_process(false)
		var after: Dictionary = reloaded.call(&"get_resume_state")
		var turn_after: int = (reloaded.get(&"session") as RefCounted).get(&"turn_index")
		_check(turn_after == turn_before, "upright, the same wave is being planned (%d, was %d)" % [turn_after + 1, turn_before + 1])
		_check(after.get("current", []) == before.get("current", []), "upright, the placed operators are kept")
		var new_hud: Node = reloaded.find_child("HUD", true, false)
		var new_picker: Node = new_hud.get(&"language_picker") if new_hud != null else null
		var new_opener: Button = new_picker.call(&"opener") if new_picker != null else null
		_check(new_opener != null and _focus() == new_opener, "upright, the focus is back on the language button (%s)" % _focus())
	_settings.call(&"set_language", old_language)
	await _await_reload()
	_check(I18n.language() == old_language, "back to %s" % old_language)
	root.size = old_size
	await _frames(4)
	_check(not bool(UiStyle.portrait_form()), "the landscape form again at %dx%d" % [old_size.x, old_size.y])
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")
	await _frames(2)


func _test_hud_picker() -> void:
	_section("HUD: the language popup on level %d" % LEVEL)
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Control = _screen() as Control
	if not _check(_screen_id() == &"game" and board != null, "level %d is open" % LEVEL):
		return
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(2)
	# One wave played, the next one's operators placed.
	board.call(&"play_solution_step")
	board.call(&"start_pulse")
	await _frames(3)
	board.call(&"skip_replay")
	await _frames(2)
	board.call(&"play_solution_step")
	await _frames(2)
	var before: Dictionary = board.call(&"get_resume_state")
	var turn_before: int = (board.get(&"session") as RefCounted).get(&"turn_index")
	var placed: Array = before.get("current", [])
	_check(turn_before >= 1 and not placed.is_empty(), "wave %d is being planned with %d operator(s) placed" % [turn_before + 1, placed.size()])

	var hud: Node = board.find_child("HUD", true, false)
	var picker: Node = hud.get(&"language_picker") if hud != null else null
	var opener: Button = picker.call(&"opener") if picker != null else null
	if not _check(opener != null and opener.is_visible_in_tree(), "the HUD has its language button"):
		return
	_check(opener.size.x >= 43.5 and opener.size.y >= 43.5, "the language button is at least 44 x 44 (%s)" % opener.size)
	opener.grab_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	await _frames(2)
	_check(bool(picker.call(&"popup_open")), "Confirm on the language button opens the popup")
	# The action log (spec 15.28) as it is when the language changes.
	var log_before: Array = _log_events(board)
	var flags: Array = picker.call(&"flag_buttons")
	_check(flags.size() == I18n.LANGUAGES.size(), "the list holds seven languages (%d)" % flags.size())
	_check(_focused_flag(flags) == &"nl", "the focus is on the active language in the list (%s)" % _focused_flag(flags))
	for i: int in 4:
		await _tap(&"ui_down")
	_check(_focused_flag(flags) == &"he", "Down four times walks to Hebrew, past Polish, Ukrainian and English (%s)" % _focused_flag(flags))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == &"he", "the language is Hebrew (%s)" % I18n.language())
	var reloaded: Control = _screen() as Control
	_check(_screen_id() == &"game" and reloaded != null and reloaded != board, "Main reopened the board (%s)" % _screen_id())
	if reloaded == null or _screen_id() != &"game":
		return
	var reloaded_pacer: Node = reloaded.get_node_or_null("WavePacer")
	if reloaded_pacer != null:
		reloaded_pacer.set_process(false)
	var after: Dictionary = reloaded.call(&"get_resume_state")
	var turn_after: int = (reloaded.get(&"session") as RefCounted).get(&"turn_index")
	_check(turn_after == turn_before, "the same wave is being planned (%d, was %d)" % [turn_after + 1, turn_before + 1])
	_check(after.get("turns", []) == before.get("turns", []), "the played waves are kept")
	_check(after.get("current", []) == before.get("current", []), "the placed operators are kept (%d)" % (after.get("current", []) as Array).size())
	var log_after: Array = _log_events(reloaded)
	_check(not log_before.is_empty() and log_after.size() == log_before.size() + 1 and log_after.slice(0, log_before.size()) == log_before,
		"the action log survives the language change (%d events) and gains one (%s)" % [log_before.size(), _log_kinds(log_after.slice(log_before.size()))])
	_check(not log_after.is_empty() and (log_after[-1] as Dictionary).get("k") == "lang" and (log_after[-1] as Dictionary).get("code") == "he",
		"the new event is lang {code: he} (%s)" % [log_after[-1] if not log_after.is_empty() else {}])
	var new_hud: Node = reloaded.find_child("HUD", true, false)
	var new_picker: Node = new_hud.get(&"language_picker") if new_hud != null else null
	var new_opener: Button = new_picker.call(&"opener") if new_picker != null else null
	_check(new_opener != null and _focus() == new_opener, "the focus is back on the language button (%s)" % _focus())
	_check(new_opener != null and _code_of(new_opener) == &"he", "the language button shows the Hebrew flag")
	if new_picker != null:
		new_picker.call(&"open_popup")
		await _frames(3)
		var wrong: PackedStringArray = LanguageListChecks.problems(new_picker as Control, root.get_visible_rect().size)
		_check(wrong.is_empty(), "in Hebrew the list of languages is whole, mirrored and lined up with its button %s" % str(wrong))
		(new_picker.find_child("LanguagePopup", true, false) as Window).hide()
		await _frames(2)

	_section("Hebrew: right to left, the board stays left to right")
	_check(root.is_layout_rtl(), "the root is right to left")
	_check((_main as Control).is_layout_rtl(), "Main is right to left")
	_check(not reloaded.is_layout_rtl(), "the board stays left to right")
	var count_line: Control = new_hud.find_child("CountLine", true, false) as Control if new_hud != null else null
	_check(count_line != null and count_line.is_layout_rtl(), "the HUD header follows the language (right to left)")
	var tray: Control = new_hud.find_child("OperatorTray", true, false) as Control if new_hud != null else null
	_check(tray != null and not tray.is_layout_rtl(), "the operator tray stays left to right")
	# The help sentence is a right-to-left paragraph even when it opens with a
	# Latin name ("Kin ...", "O2: ..."); AUTO would lay it out left to right
	# (final review L1).
	var status_label: Label = new_hud.find_child("Status", true, false) as Label if new_hud != null else null
	_check(status_label != null and status_label.text_direction == Control.TEXT_DIRECTION_RTL,
		"the help sentence's paragraph is right to left (%s)" % (status_label.text_direction if status_label != null else -1))
	# No side rail any more (spec 15.34): the corners mirror around the
	# board, Levels top right and Settings top left.
	var levels: Control = new_hud.get("menu_button") as Control if new_hud != null else null
	var settings_button: Control = new_hud.get("settings_button") as Control if new_hud != null else null
	var grid: Control = reloaded.find_child("GridContainer", true, false) as Control
	var grid_rect: Rect2 = grid.get_global_rect() if grid != null else Rect2()
	_check(levels != null and grid != null and levels.get_global_rect().position.x > grid_rect.end.x,
		"Levels is right of the grid in right to left")
	_check(settings_button != null and grid != null and settings_button.get_global_rect().end.x < grid_rect.position.x,
		"Settings is left of the grid in right to left")
	var view: Vector2 = reloaded.get_viewport_rect().size
	_check(levels != null and levels.get_global_rect().end.x > view.x - 40.0 and levels.get_global_rect().position.y < 40.0,
		"Levels is in the top right corner in right to left (%s in %s)" % [levels.get_global_rect() if levels != null else Rect2(), view])
	# The control row (spec 15.34): mirrored, so Hint (first in the
	# row's order) is drawn right of the Tutorial pill, and the arrows move
	# to the control drawn on their side.
	var hint: Control = new_hud.get("hint_button") as Control if new_hud != null else null
	var tutorial: Control = new_hud.get("tutorial_button") as Control if new_hud != null else null
	if _check(hint != null and tutorial != null and hint.is_visible_in_tree() and tutorial.is_visible_in_tree(), "the control row shows Hint and Tutorial"):
		_check(hint.get_global_rect().position.x > tutorial.get_global_rect().position.x, "control row: Hint is drawn right of Tutorial in right to left")
		await _check_arrow(tutorial, &"ui_right", hint, "control row: Right from Tutorial moves to Hint, drawn on its right")
		await _check_arrow(hint, &"ui_left", tutorial, "control row: Left from Hint moves to Tutorial, drawn on its left")
	# The tray's inside stays left to right: its tiles in type order from
	# the left, and Right moves to the next type.
	var tiles: Array[Control] = []
	if tray != null:
		for op_type: int in 4:
			var tile: Control = tray.call(&"button_for", op_type) as Control
			if tile != null and tile.is_visible_in_tree():
				tiles.append(tile)
	if _check(tiles.size() >= 2, "the tray shows two tiles or more (%d)" % tiles.size()):
		_check(tiles[0].get_global_rect().position.x < tiles[1].get_global_rect().position.x, "tray: the first type is drawn left of the second in right to left")
		await _check_arrow(tiles[0], &"ui_right", tiles[1], "tray: Right from the first tile moves to the second, drawn on its right")
	_check(grid != null and not grid.is_layout_rtl(), "the grid stays left to right")
	await _check_leading_rtl(reloaded, new_hud, grid_rect)


## HEADER TEXT (owner 2026-12-03) in Hebrew: stacked, the help sentence, the
## level title and the count line are centred on the view's middle (the
## grid's axis), so right to left changes nothing there; in the wings they
## lead from the right (their text ends on the label's right edge). The
## tutorial's caption lines and its pips and step line lead from the right.
func _check_leading_rtl(board: Control, hud: Control, grid_rect: Rect2) -> void:
	var stacked: bool = hud != null and (hud.call("layout_plan") as Dictionary).get(&"arrangement", &"") == BoardLayout.STACKED
	var view_w: float = board.get_viewport_rect().size.x
	for node_name: String in ["LevelLabel", "Status"]:
		var text_label: Label = hud.find_child(node_name, true, false) as Label if hud != null else null
		if not _check(text_label != null and text_label.is_visible_in_tree(), "Hebrew: %s is shown" % node_name):
			continue
		var ink: Rect2 = Rect2()
		for i: int in text_label.text.length():
			var r: Rect2 = text_label.get_character_bounds(i)
			if r.size.x > 0.0:
				ink = r if ink.size.x <= 0.0 else ink.merge(r)
		if stacked:
			var slack: float = maxf(8.0, float(text_label.get_theme_font_size(&"font_size")))
			_check(text_label.is_layout_rtl() and text_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and ink.size.x > 0.0
				and (absf(ink.get_center().x - text_label.size.x * 0.5) <= slack or ink.size.x >= text_label.size.x - slack),
				"Hebrew: %s is centred in its box (ink %s in %.0f)" % [node_name, str(ink), text_label.size.x])
		else:
			_check(text_label.is_layout_rtl() and text_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and ink.size.x > 0.0
				and text_label.size.x - ink.end.x <= 8.0,
				"Hebrew: %s leads from the right (ink %s in %.0f)" % [node_name, str(ink), text_label.size.x])
	if stacked:
		for node_name: String in ["Status", "CountLine"]:
			var line: Control = hud.find_child(node_name, true, false) as Control
			if line == null or not line.is_visible_in_tree():
				continue
			var box: Rect2 = line.get_global_rect()
			if node_name == "CountLine":
				# THE SCORE'S ROOM (Hud's HEADER TEXT): the line stands its
				# ink shift from the axis, toward the left in Hebrew.
				var shift: float = float(hud.call("count_line_shift"))
				_check(shift <= 0.0, "Hebrew: the count line's ink shift is toward the left (%.0f)" % shift)
				box.position.x -= shift
			_check(absf(box.get_center().x - view_w * 0.5) <= 1.0 and absf(grid_rect.get_center().x - view_w * 0.5) <= 1.0,
				"Hebrew: %s is centred on the grid's axis (%s, grid %s)" % [node_name, box, grid_rect])
	# The tutorial: caption lines end on the caption's right edge, the pips
	# and "Step 1 of N" start from the panel's right.
	board.call("open_tutorial")
	await _frames(3)
	var player: Control = board.call("get_tutorial") as Control
	if not _check(player != null and bool(player.call("is_open")), "Hebrew: the tutorial opens"):
		return
	player.call("finish_animation")
	await _frames(2)
	var caption: Control = player.call("get_caption") as Control
	var spans: Array = caption.call("line_extents") as Array
	var ends_right: bool = not spans.is_empty()
	for span: Vector2 in spans:
		ends_right = ends_right and absf(span.y - caption.size.x) <= 1.0
	_check(caption.is_layout_rtl() and ends_right, "Hebrew: every caption line leads from the right (%s, width %.0f)" % [str(spans), caption.size.x])
	# The step line is as wide as what it shows: the caption above it says
	# where the card's words begin. First pip rightmost, then the text.
	var progress: Control = player.call("get_progress") as Control
	var step_text: Rect2 = (progress.call("label") as Control).get_global_rect()
	var shown: Rect2 = step_text
	var pips: Array = progress.call("pips")
	for pip: Button in pips:
		shown = shown.merge(pip.get_global_rect())
	var column: Rect2 = caption.get_global_rect()
	_check(absf(shown.end.x - column.end.x) <= 3.0 and shown.get_center().x > column.get_center().x,
		"Hebrew: the pips and the step line lead from the right (%s under the caption %s)" % [shown, column])
	_check(absf((pips[0] as Button).get_global_rect().end.x - shown.end.x) <= 1.0 and step_text.end.x <= (pips[-1] as Button).get_global_rect().position.x - 3.0,
		"Hebrew: the first pip is the rightmost, the text stands left of the last one (%s)" % step_text)
	player.call("skip")
	await _frames(2)


# ----------------------------------------------------------------------------
# Right to left: the arrow keys follow what is drawn
# ----------------------------------------------------------------------------

## Checks that `move` from `start` reaches `expected` and that it is drawn
## on that side of `start` (right for ui_right, left for ui_left).
func _check_arrow(start: Control, move: StringName, expected: Control, what: String) -> void:
	start.grab_focus()
	await _frames(1)
	await _tap(move)
	var now: Control = _focus()
	var start_x: float = start.get_global_rect().get_center().x
	var now_x: float = now.get_global_rect().get_center().x if now != null else start_x
	var on_its_side: bool = now_x > start_x if move == &"ui_right" else now_x < start_x
	_check(now == expected and on_its_side, "%s (%s)" % [what, now])


func _test_rtl_arrows() -> void:
	_section("Hebrew: the arrows follow the mirrored rows")
	_check(I18n.language() == &"he", "the language is Hebrew (%s)" % I18n.language())
	await _navigate(&"level_select")
	var select: Node = _screen()
	if _check(_screen_id() == &"level_select" and select != null, "the level select is open"):
		var first: Control = select.call(&"card_for", 1)
		var second: Control = select.call(&"card_for", 2)
		var third: Control = select.call(&"card_for", 3)
		_check(first != null and second != null and third != null and first.is_layout_rtl(), "a world's cards are laid out right to left")
		if first != null and second != null and third != null:
			_check(first.get_global_rect().position.x > second.get_global_rect().position.x, "level 1 is drawn right of level 2")
			await _check_arrow(second, &"ui_right", first, "level select: Right from level 2 moves to level 1, drawn on its right")
			await _check_arrow(second, &"ui_left", third, "level select: Left from level 2 moves to level 3, drawn on its left")

	await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
	var settings: Node = _screen()
	if not _check(_screen_id() == &"settings" and settings != null, "Settings is open"):
		return
	settings.call(&"select_tab", 1)
	await _frames(2)
	var tabs: Array = settings.get(&"_tab_buttons")
	if _check(tabs.size() >= 3, "the tab bar has its tabs (%d)" % tabs.size()):
		_check((tabs[0] as Control).get_global_rect().position.x > (tabs[1] as Control).get_global_rect().position.x, "the first tab is drawn on the right")
		await _check_arrow(tabs[1], &"ui_right", tabs[0], "tab bar: Right from the second tab moves to the first, drawn on its right")
		await _check_arrow(tabs[1], &"ui_left", tabs[2], "tab bar: Left from the second tab moves to the third, drawn on its left")
	settings.call(&"select_tab", 0)
	await _frames(2)

	# The play data question: its first two buttons share a row, mirrored.
	await _navigate(&"title")
	var title: Node = _screen()
	if not _check(_screen_id() == &"title" and title != null, "the title is open again"):
		return
	var consent: Node = title.call(&"show_consent")
	await _frames(3)
	var choices: Array = consent.get(&"buttons") if consent != null else []
	if _check(choices.size() == 4, "the play data question has its four buttons (%d)" % choices.size()):
		# Not now and Level counts only (spec 15.37).
		var counts: Control = choices[0]
		var results: Control = choices[1]
		_check(counts.is_layout_rtl() and counts.get_global_rect().position.x > results.get_global_rect().position.x, "play data question: the first button is drawn on the right")
		await _check_arrow(results, &"ui_right", counts, "play data question: Right from the second button moves to the first, drawn on its right")
		await _check_arrow(counts, &"ui_left", results, "play data question: Left from the first button moves to the second, drawn on its left")
	# The age card (spec 15.28, 4.4): No (the first button, the least data),
	# then Yes, mirrored the same way.
	await _navigate(&"title")
	var age_card: Node = _screen().call(&"show_consent", &"age")
	await _frames(3)
	var answers: Array = age_card.get(&"buttons") if age_card != null else []
	if _check(answers.size() == 2, "the age card has its two buttons (%d)" % answers.size()):
		var no: Control = answers[0]
		var yes: Control = answers[1]
		_check(no.name == &"AgeNoButton" and no.has_focus(), "age card: No is the first button and has the focus")
		_check(no.get_global_rect().position.x > yes.get_global_rect().position.x, "age card: No, the first button, is drawn on the right")
		await _check_arrow(no, &"ui_left", yes, "age card: Left from No moves to Yes, drawn on its left")
	# A fresh title, without the question.
	await _navigate(&"title")


# ----------------------------------------------------------------------------
# "Retry with notes on the board" in another language
# ----------------------------------------------------------------------------

## The first level whose near miss (the solution with the last action of
## each wave left out) gives mistake markers with notes, analysed in
## English: {"level": n, "record": attempt record, "markers": [...]}.
func _english_mistakes() -> Dictionary:
	var was: StringName = I18n.language()
	I18n.apply(I18n.ENGLISH)
	var found: Dictionary = {}
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		var level: LevelData = LevelData.load_from_file(path)
		if not level.is_valid() or not level.has_solution:
			continue
		var session: GameSession = GameSession.create(level)
		var guard: int = 0
		while not session.is_finished and guard < 50:
			guard += 1
			var actions: Array = level.solution_actions(session.turn_index)
			if actions.size() > 1:
				actions = actions.slice(0, actions.size() - 1)
			session.apply_actions(actions)
			session.resolve_pulse()
		var record: Dictionary = session.get_attempt_record()
		var markers: Array = AttemptAnalysis.analyse(level, record).get("markers", [])
		var with_text: bool = false
		for marker: Dictionary in markers:
			with_text = with_text or not str(marker.get("text", "")).is_empty()
		if with_text:
			found = {"level": n, "record": record, "markers": markers}
			break
	I18n.apply(was)
	return found


func _test_mistakes_follow_language() -> void:
	_section("Hebrew: mistake markers written in English are written again")
	var english: Dictionary = _english_mistakes()
	if not _check(not english.is_empty(), "a level's near miss gives mistake markers with notes"):
		return
	var english_texts: Array[String] = []
	var data: Array = []
	for marker: Dictionary in english["markers"]:
		english_texts.append(str(marker.get("text", "")))
		var cells: Array = []
		for cell: Variant in marker.get("cells", []):
			if cell is Vector2i:
				cells.append([(cell as Vector2i).x, (cell as Vector2i).y])
			else:
				cells.append(cell)
		data.append({"turn": marker.get("turn", 0), "cells": cells, "kind": marker.get("kind", ""), "text": marker.get("text", "")})
	await _navigate(&"game", {"level_number": english["level"], "mistakes": data,
		"mistakes_record": english["record"], "mistakes_language": "en"})
	var board: Node = _screen()
	if not _check(_screen_id() == &"game" and board != null, "level %d is open with its markers" % english["level"]):
		return
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	var shown: Array = board.get(&"_mistakes")
	var hebrew_texts: Array[String] = []
	for marker: Dictionary in shown:
		hebrew_texts.append(str(marker.get("text", "")))
	_check(shown.size() == data.size(), "the same number of markers (%d, was %d)" % [shown.size(), data.size()])
	var rewritten: bool = not hebrew_texts.is_empty()
	for i: int in mini(hebrew_texts.size(), english_texts.size()):
		if not english_texts[i].is_empty():
			rewritten = rewritten and hebrew_texts[i] != english_texts[i]
	_check(rewritten, "every note is written again in Hebrew (%s)" % (hebrew_texts[0] if not hebrew_texts.is_empty() else ""))
	var state: Dictionary = board.call(&"get_resume_state")
	_check(str(state.get("mistakes_language", "")) == "he", "the resume state says the notes are Hebrew now (%s)" % state.get("mistakes_language", ""))


# ----------------------------------------------------------------------------
# A language change once the level has ended
# ----------------------------------------------------------------------------

## Plays level LEVEL's solution; stops while the last wave is replayed
## (`mid_replay`) or during the end banner after it. Returns the board.
func _play_to_the_end(mid_replay: bool) -> Node:
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Node = _screen()
	if board == null or _screen_id() != &"game":
		return null
	board.call(&"close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(2)
	var session: RefCounted = board.get(&"session")
	var guard: int = 0
	while guard < 20:
		guard += 1
		board.call(&"play_solution_step")
		board.call(&"start_pulse")
		await _frames(2)
		if bool(session.get(&"is_finished")):
			break
		board.call(&"skip_replay")
		await _frames(2)
	if not mid_replay:
		board.call(&"skip_replay")
		await _frames(1)
	return board


func _test_change_at_level_end(mid_replay: bool) -> void:
	var when: String = "while the last wave is replayed" if mid_replay else "during the end banner"
	var to: StringName = &"nl" if mid_replay else &"ru"
	_section("a language change %s" % when)
	var board: Node = await _play_to_the_end(mid_replay)
	if not _check(board != null, "level %d is open" % LEVEL):
		return
	var session: RefCounted = board.get(&"session")
	_check(bool(session.get(&"is_finished")), "the level has ended")
	if mid_replay:
		_check(bool(board.call(&"is_replaying")), "the last wave is still being replayed")
	else:
		_check(not bool(board.call(&"is_replaying")) and bool(board.call(&"is_ending")), "the end banner is showing")
	var stars: int = int(session.get(&"stars"))
	var score: int = int(session.get(&"score"))
	_settings.call(&"set_language", to)
	await _await_reload()
	_check(I18n.language() == to, "the language is %s (%s)" % [to, I18n.language()])
	_check(_screen_id() == &"level_complete", "Main went on to the result screen, not back to the board (%s)" % _screen_id())
	var params: Dictionary = _main.get(&"current_params")
	_check(int(params.get("level_number", 0)) == LEVEL and int(params.get("stars", -1)) == stars and int(params.get("score", -1)) == score,
		"the result screen shows that attempt (level %s, %s stars, score %s)" % [params.get("level_number"), params.get("stars"), params.get("score")])
	_check(params.get("attempt_record", null) is Dictionary and not (params.get("attempt_record") as Dictionary).is_empty(),
		"it carries the attempt record (for its mistake markers)")


## RETRY (first world, Task 5.4): on level 1 (stars by pieces) a miss keeps
## the board. A language change during the miss's end banner reopens the
## board, not the result screen: the Kin is kept and the miss line is
## written in the new language; and again on the way back (the run is in
## Russian here and stays so for the passes after it).
func _test_change_after_a_miss() -> void:
	_section("a language change after a miss on level 1")
	var before: StringName = I18n.language()
	await _navigate(&"game", {"level_number": 1})
	var board: Node = _screen()
	if not _check(board != null and _screen_id() == &"game", "level 1 is open"):
		return
	board.call(&"close_dialog")
	await _frames(2)
	var cell: Vector2i = Vector2i(0, 2)
	board.call(&"place_operator_at", cell, GameTypes.OpType.ADDER, GameTypes.DIR_DOWN)
	board.call(&"start_pulse")
	board.call(&"skip_replay")
	await _frames(1)
	_check(bool(board.call(&"is_ending")), "the miss's end banner is showing")
	var lines: Dictionary = {&"nl": "0 van 2: 2 te weinig.", before: "0 из 2: не хватает 2."}
	for code: StringName in [&"nl", before]:
		_settings.call(&"set_language", code)
		await _await_reload()
		board = _screen()
		_check(_screen_id() == &"game" and board != null, "%s: Main reopened the board, not the result screen (%s)" % [code, _screen_id()])
		if board == null or _screen_id() != &"game":
			return
		var session: RefCounted = board.get(&"session")
		var kin: Object = session.call(&"get_operator", cell)
		_check(kin != null and kin.get(&"dir") == GameTypes.DIR_DOWN and StringName(session.get(&"phase")) == &"plan",
			"%s: the Kin is kept and the board plans" % code)
		var line: String = str(board.get_node("HUD").call(&"status_text"))
		_check(line.begins_with(str(lines.get(code, "?"))) and int(board.call(&"misses_this_visit")) == 1,
			"%s: the miss line is written in that language ('%s')" % [code, line])


# ----------------------------------------------------------------------------
# Settings
# ----------------------------------------------------------------------------

func _test_settings_row() -> void:
	_section("Settings: Display, Language row")
	await _navigate(&"settings", {"return_to": &"title", "return_params": {}})
	var screen: Node = _screen()
	if not _check(_screen_id() == &"settings" and screen != null, "Settings is open"):
		return
	screen.call(&"select_tab", 0)
	await _frames(2)
	var row: Control = _find("LanguageRow") as Control
	_check(row != null and row.is_visible_in_tree(), "the Display tab has the Language row")
	var picker: Node = screen.get(&"_language_picker")
	if not _check(picker != null, "the row holds the picker"):
		return
	var flags: Array = picker.call(&"flag_buttons")
	_check(flags.size() == I18n.LANGUAGES.size(), "the row holds seven flags (%d)" % flags.size())
	var target: Control = picker.call(&"focus_target")
	_check(_code_of(target) == &"he", "the row's focus stop is the active flag (%s)" % _code_of(target))
	target.grab_focus()
	await _frames(1)
	# Right to left the row is mirrored: Hebrew's neighbour on the right is
	# English (before it in I18n.LANGUAGES), on the left Russian.
	await _tap(&"ui_right")
	var right_of: Control = _focus()
	_check(_code_of(right_of) == &"en" and right_of.get_global_rect().position.x > target.get_global_rect().position.x,
		"Right moves to the flag drawn on the right, English (%s)" % _code_of(right_of))
	await _tap(&"ui_left")
	_check(_code_of(_focus()) == &"he", "Left comes back to Hebrew (%s)" % _code_of(_focus()))
	await _tap(&"ui_left")
	var left_of: Control = _focus()
	_check(_code_of(left_of) == &"ru" and left_of.get_global_rect().position.x < target.get_global_rect().position.x,
		"Left moves to the flag drawn on the left, Russian (%s)" % _code_of(left_of))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == &"ru", "the language is Russian (%s)" % I18n.language())
	_check(_screen_id() == &"settings", "Main reopened Settings (%s)" % _screen_id())
	var reopened: Node = _screen()
	_check(reopened != null and int(reopened.call(&"current_tab_index")) == 0, "on the Display tab")
	_check(_code_of(_focus()) == &"ru", "the focus is on the Russian flag (%s)" % _code_of(_focus()))
	_check(not root.is_layout_rtl(), "Russian is left to right")


func _test_round_trip() -> void:
	_section("settings.cfg round trip")
	_settings.call(&"flush")
	var config: ConfigFile = ConfigFile.new()
	var loaded: int = config.load(SCRATCH_SETTINGS)
	var stored: String = ""
	for section: String in config.get_sections() if loaded == OK else PackedStringArray():
		if config.has_section_key(section, "language"):
			stored = str(config.get_value(section, "language"))
	_check(stored == "ru", "settings.cfg stores the language (%s)" % stored)
	_settings.set(&"language", I18n.ENGLISH)
	_settings.call(&"load_from_disk")
	_check(StringName(_settings.get(&"language")) == &"ru", "load_from_disk reads it back (%s)" % _settings.get(&"language"))
	_check(I18n.language() == &"ru", "and applies it (%s)" % I18n.language())


func _test_back_to_english() -> void:
	_section("back to English")
	await _navigate(&"title")
	var picker: Node = _screen().get(&"language_picker") if _screen() != null else null
	if not _check(picker != null, "the title has its picker"):
		return
	var target: Control = picker.call(&"focus_target")
	_check(_code_of(target) == &"ru", "the folded bar shows Russian (%s)" % _code_of(target))
	target.grab_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	_check(_code_of(_focus()) == &"ru", "Confirm opens the row on the Russian flag (%s)" % _code_of(_focus()))
	# Russian is the last flag: Left twice reaches English.
	for i: int in 2:
		await _tap(&"ui_left")
	_check(_code_of(_focus()) == I18n.ENGLISH, "Left twice walks the row to English (%s)" % _code_of(_focus()))
	await _tap(&"ui_accept")
	await _await_reload()
	_check(I18n.language() == I18n.ENGLISH, "the language is English (%s)" % I18n.language())
	_check(StringName(_settings.get(&"language")) == I18n.ENGLISH, "SettingsManager.language is en")
	_check(not root.is_layout_rtl() and not (_main as Control).is_layout_rtl(), "everything is left to right")
	var play: Button = _find("PlayButton") as Button
	_check(play != null and play.atr(play.text) == "Play", "Play reads 'Play' again (%s / %s)" % [play.text if play != null else "", play.atr(play.text) if play != null else ""])
	_check(I18n.t("Settings") == "Settings", "I18n.t() returns English")
	_check(_code_of(_focus()) == I18n.ENGLISH, "the focus is on the folded bar, English (%s)" % _code_of(_focus()))
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Control = _screen() as Control
	if board != null:
		board.call(&"close_dialog")
		await _frames(2)
		var hud: Node = board.find_child("HUD", true, false)
		var count_line: Control = hud.find_child("CountLine", true, false) as Control if hud != null else null
		_check(count_line != null and not count_line.is_layout_rtl(), "the HUD header is left to right again")
		var opener: Button = hud.get(&"language_picker").call(&"opener") if hud != null else null
		_check(opener != null and _code_of(opener) == I18n.ENGLISH, "the HUD language button shows the English flag")


## Simpler start (HudReveal): a language change reopens the board, and the
## reopened HUD shows what its level reveals: on level 14 Rotate, not Remove.
func _test_reveal_after_reload() -> void:
	_section("the reveal survives a language change (level 14)")
	await _navigate(&"game", {"level_number": 14})
	_check_reveal_two("in English")
	for to: StringName in [&"he", I18n.ENGLISH]:
		_settings.call(&"set_language", to)
		await _await_reload()
		_check(I18n.language() == to, "the language is %s (%s)" % [to, I18n.language()])
		_check_reveal_two("after the change to %s" % to)


func _check_reveal_two(when: String) -> void:
	var board: Control = _screen() as Control
	if not _check(_screen_id() == &"game" and board != null, "level 14 is open %s" % when):
		return
	board.call(&"close_dialog")
	# The reveal: level 14 has the score (from 12), and no par chip yet (15).
	var par: Control = board.find_child("ParChip", true, false) as Control
	var score: Control = board.find_child("ScoreDisplay", true, false) as Control
	_check(par != null and not par.visible, "level 14 hides the par chip %s" % when)
	_check(score != null and score.visible, "level 14 reveals the score %s" % when)


## The follow-me note of cell `pos` as the board should write it now, in the
## language that is set (the same templates the board fills).
func _follow_note_text(dir: Vector2i) -> String:
	return I18n.t("Follow me: place the %s here, facing %s.") % [GameTypes.op_name(GameTypes.OpType.ADDER), GameTypes.dir_word(dir)]


## Follow me (spec 15.30 as amended 2026-12-11): the cells' notes are built
## from the board's state, so the board reopened by a language change
## carries them in the new language; the demo is neither played nor
## announced again ("follow_shown" in the resume state).
func _test_follow_notes_follow_language() -> void:
	_section("follow me: the cell notes follow the language (level 14)")
	const FIRST: Vector2i = Vector2i(2, 2)
	const SECOND: Vector2i = Vector2i(2, 0)
	_settings.call(&"set_language", I18n.ENGLISH)
	await _await_reload()
	_save.call(&"reset_tutorials")
	# The try that was not won was a visit, so its tutorial was seen then.
	_save.call(&"mark_all_tutorials_seen")
	_save.call(&"note_fail", 14)
	if not _check(int(_save.call(&"get_stars", 14)) == 0 and int(_save.call(&"get_fails", 14)) == 1, "level 14 has one try that was not won and no star"):
		return
	var said: Array[String] = []
	var listen: Callable = func(text: String) -> void:
		if text.begins_with(I18n.t("Follow me.")):
			said.append(text)
	_events.connect(&"announce", listen)
	await _navigate(&"game", {"level_number": 14})
	var board: Control = _screen() as Control
	if not _check(_screen_id() == &"game" and board != null, "level 14 is open"):
		_events.disconnect(&"announce", listen)
		return
	board.set_process(false)
	# The demo starts once the game has been quiet for FOLLOW_QUIET_SEC (the
	# entry line and the cue are heard first), in the frame after.
	var quiet: float = GameBoardScript.FOLLOW_QUIET_SEC
	while quiet > -1.0 / 60.0 and not bool(board.call(&"follow_hold")):
		board.call(&"_process", 1.0 / 60.0)
		quiet -= 1.0 / 60.0
	var cells: Dictionary = board.get(&"_cells")
	var english_first: String = _follow_note_text(GameTypes.DIR_RIGHT)
	var english_second: String = _follow_note_text(GameTypes.DIR_DOWN)
	_check(english_second == "Follow me: place the Kin here, facing down.", "the English note reads as written ('%s')" % english_second)
	_check(bool(board.call(&"follow_active")) and (board.call(&"follow_marks_now") as Array).size() == 2 and said.size() == 1,
		"English: the demo started, two marks, one announcement (%s)" % [said])
	_check((cells[FIRST] as Control).accessibility_description.ends_with(english_first)
		and (cells[SECOND] as Control).accessibility_description.ends_with(english_second),
		"English: both cells carry their notes ('%s')" % (cells[SECOND] as Control).accessibility_description)
	for to: StringName in [&"nl", I18n.ENGLISH]:
		said.clear()
		_settings.call(&"set_language", to)
		await _await_reload()
		var now: Control = _screen() as Control
		if not _check(I18n.language() == to and _screen_id() == &"game" and now != null and now != board, "-> %s: the board was reopened" % to):
			break
		now.set_process(false)
		now.call(&"_process", 0.5)
		cells = now.get(&"_cells")
		var first_note: String = _follow_note_text(GameTypes.DIR_RIGHT)
		var second_note: String = _follow_note_text(GameTypes.DIR_DOWN)
		_check((first_note == english_first) == (to == I18n.ENGLISH) and (second_note == english_second) == (to == I18n.ENGLISH),
			"-> %s: the note's text is %s ('%s')" % [to, "English again" if to == I18n.ENGLISH else "translated", second_note])
		_check((now.call(&"follow_marks_now") as Array).size() == 2, "-> %s: the two marks are kept (%d)" % [to, (now.call(&"follow_marks_now") as Array).size()])
		_check((cells[FIRST] as Control).accessibility_description.ends_with(first_note)
			and (cells[SECOND] as Control).accessibility_description.ends_with(second_note),
			"-> %s: both cells carry the note in that language ('%s')" % [to, (cells[SECOND] as Control).accessibility_description])
		_check(to == I18n.ENGLISH or not (cells[SECOND] as Control).accessibility_description.contains("Follow me"),
			"-> %s: no English note is left on the cell" % to)
		_check(not bool(now.call(&"follow_hold")) and (now.call(&"follow_steps_now") as Array).is_empty() and said.is_empty(),
			"-> %s: no animation and no announcement again (%s)" % [to, said])
		board = now
	_events.disconnect(&"announce", listen)
	_settings.call(&"set_language", I18n.ENGLISH)
	await _await_reload()
	_save.call(&"reset_tutorials")


## A hint on screen goes on through a language change: the same press, in the
## new language, and no press more in the count.
func _test_hint_follows_language() -> void:
	_section("an open hint follows the language (level %d)" % LEVEL)
	await _navigate(&"game", {"level_number": LEVEL})
	var board: Control = _screen() as Control
	if not _check(_screen_id() == &"game" and board != null, "level %d is open" % LEVEL):
		return
	board.call(&"close_dialog")
	board.call(&"show_hint")
	var tier: int = int(board.call(&"show_hint"))
	var english: String = str(board.get_node(^"HUD").call(&"status_text"))
	_check(tier == HintPlanner.TIER_CELL and english.begins_with("Hint: "), "the second press of a hint is on screen ('%s')" % english)
	for to: StringName in [&"he", I18n.ENGLISH]:
		_settings.call(&"set_language", to)
		await _await_reload()
		var now: Control = _screen() as Control
		if not _check(I18n.language() == to and _screen_id() == &"game" and now != null and now != board, "-> %s: the board was reopened" % to):
			break
		var line: String = str(now.get_node(^"HUD").call(&"status_text"))
		var wanted: String = str((now.call(&"_hint_words") as Dictionary)["long"])
		_check(bool(now.call(&"is_hint_visible")) and int((now.call(&"get_hint") as Dictionary)["tier"]) == tier, "-> %s: the same press is on screen" % to)
		_check(line == wanted and not line.is_empty() and (line == english) == (to == I18n.ENGLISH), "-> %s: in that language ('%s')" % [to, line])
		_check(int((now.get(&"session") as Object).get(&"hints_used")) == 2, "-> %s: two presses, as before" % to)
		board = now


func _cell(board: Control, pos: Vector2i) -> Control:
	return (board.get(&"_cells") as Dictionary)[pos]


## THE PLACE LINE (GameBoard) is for a cell that has the focus.
func _test_heard_after_a_change() -> void:
	_section("what is heard of a language change on the board")
	CursorSpeech.web_override = 1
	var heard: PackedStringArray = PackedStringArray()
	var listen: Callable = func(text: String) -> void: heard.append(text)
	_events.connect(&"announce", listen)
	await _navigate(&"game", {"level_number": 4})
	var board: Control = _screen() as Control
	var cell: Vector2i = Vector2i(1, 1)
	_cell(board, cell).grab_focus()
	await _frames(2)
	(board.get_node(^"HUD").get(&"language_picker").call(&"opener") as Button).grab_focus()
	heard.clear()
	_settings.call(&"set_language", &"nl")
	await _await_reload()
	board = _screen() as Control
	var flag: Button = board.get_node(^"HUD").get(&"language_picker").call(&"opener")
	_check(_focus() == flag and board.get(&"_cursor") == cell, "the focus is on the flag, the cursor on its cell (%s, %s)" % [_focus(), board.get(&"_cursor")])
	_check(heard == PackedStringArray([I18n.t("Level %d: %s.") % [4, I18n.t_data("Detour")], "Taal: Nederlands"]), "the level and the language are said, and no place (%s)" % str(heard))
	# A click on the cell where the cursor stands already (TapGuard: no press
	# counts in the first moment of a new screen).
	await create_timer(0.4).timeout
	var at: Vector2 = _cell(board, cell).get_global_rect().get_center()
	for down: bool in [true, false]:
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = down
		press.position = at
		press.global_position = at
		press.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(press, true)
		await _frames(1)
	_check(_focus() == _cell(board, cell), "a click on that cell takes the focus from the flag (%s)" % _focus())
	var session: GameSession = board.get(&"session")
	var stood: int = session.grid.operator_count()
	await _tap(&"ui_accept")
	_check(stood == 1 and session.get_operator(cell) != null and session.get_operator(cell).dir == GameTypes.DIR_DOWN, "and Enter turns the piece it placed")
	# In Settings, and back.
	var state: Dictionary = board.call(&"get_resume_state")
	await _navigate(&"settings", {"return_screen": &"game", "return_params": {"level_number": 4, "resume": state}})
	_settings.call(&"set_language", I18n.ENGLISH)
	await _await_reload()
	heard.clear()
	await _navigate(&"game", {"level_number": 4, "resume": state})
	board = _screen() as Control
	_check(_focus() == _cell(board, cell) and heard[-1] == "You are here: %s." % (_focus() as Control).accessibility_name, "after a change in Settings the board says where the cursor is (%s)" % str(heard))
	_events.disconnect(&"announce", listen)
	CursorSpeech.web_override = -1


## The board's action log (spec 15.28): its events, and their kinds.
func _log_events(board: Control) -> Array:
	var actions: Object = board.call(&"get_action_log") if board != null and board.has_method(&"get_action_log") else null
	return actions.call(&"events") if actions != null else []


func _log_kinds(events: Array) -> Array:
	var kinds: Array = []
	for event: Variant in events:
		kinds.append((event as Dictionary).get("k", "?"))
	return kinds
