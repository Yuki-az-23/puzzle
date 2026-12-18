extends SceneTree
## Headless smoke test of the tabs of the settings screen (visual style spec
## 4.6): one tab per category, keyboard switching, screen-reader names, the
## 720 px fit and the session memory.
##
##   godot --headless --path . --script res://tests/ui/test_settings_tabs_smoke.gd
##
## It instantiates res://src/main/main.tscn with the real autoloads at
## 1280x720 and opens the settings screen through GameEvents.navigate.
## Checks:
##   - six tabs in spec order, each a 44 px button with a name of the form
##     "Display, tab 1 of 6, selected", and one page per tab, only the
##     selected one shown
##   - Ctrl+Tab / Ctrl+Shift+Tab (real key events) move to the next /
##     previous tab and wrap, and put the focus on the tab; the switch is
##     announced with the tab name
##   - Left/Right on the tab bar select the focused tab, Down enters the
##     page, Up from the first setting returns to the tab, Up from the tab
##     reaches Back
##   - at 1280x720 and at 960x540 (the compact layout, spec 15.16): at font
##     scale 1.0 every page but Controls fits the page without scrolling and
##     every button is at least 44 px tall; Back and the tab bar are on
##     screen on every tab, also at font scale 2.0 (where the pages may
##     scroll); at 960x540 and font scale 2.0 no tab is wider than the
##     window (the settings layout "Margin", laid out or minimum width)
##   - Vibration (spec 15.18) on the Motion & time tab: the option with Off /
##     Soft / Strong (Soft by default) stores SettingsManager.haptics; the
##     Test button in the same row is hidden while nothing can vibrate,
##     shown once a controller is there (a recording platform on Main's
##     Haptics node, so nothing vibrates; in a browser that cannot vibrate
##     the row's help, the option's description and the status line say so
##     and the option stays enabled), plays the pulse pattern, and hides
##     again with Off; with reduced motion on and Soft a pulse in the game
##     still vibrates (vibration is its own setting); when the controllers
##     go while the Test button has focus, focus moves to the option. The
##     fit checks above then run with the Test button
##     shown; at 960x540 and font scale 2.0 the row is no wider than the page
##     and the Test button scrolls into view when focused
##   - Graphics (look port design section 5) on the Motion & time tab: the
##     row "GraphicsRow" right after Reduced motion, its option
##     "GraphicsOption" with Full / Light (Full by default), Down from the
##     Reduced motion toggle reaches it, a choice is stored in
##     SettingsManager.graphics (the player's Full marks
##     graphics_chosen_full_this_launch) and settings.cfg, and an automatic
##     switch (set_graphics(light, false)) shows on the open screen; Main has
##     the GraphicsGuard node; the fit checks below cover the tab at
##     1280x720, 960x540 and font scale 2.0, and upright at 390x664 the row
##     is no wider than the page
##   - focus moved by code into a hidden page selects its tab
##   - leaving Progress closes an open reset question unanswered
##   - play data (spec 15.21) on the Progress tab: "Share play data" (Off /
##     Level counts only / Results only / Detailed, Off by default) stores
##     SettingsManager.share_play_data and answers the title's question;
##     off the web "Delete my play data" is disabled and opens no question;
##     with web behaviour forced (PlayTelemetry.web_override) and a recording
##     platform on Main's PlayTelemetry it asks first (focus on Cancel,
##     Up/Down around the question, Escape closes it, one question open at a
##     time), sends DELETE /api/testers/<id>, reports the answer, says that
##     sharing goes on and moves focus to the Share option, and gives a new
##     tester id; an attempt goes under the new id once the age question is
##     answered "Yes" (spec 15.28, 4.4); Reset progress gives a new tester id
##     too, and a delete after it still sends DELETE for the id used before
##     the reset
##   - opening the screen again shows the tab selected last
##   - upright at 412x795, font scale 0.8, the Progress tab's Reset row
##     settles (it once went beside and under its text without end, as the
##     page's scroll bar came and went, until the engine crashed)
##   - an upright tablet, 768x1024 (and the phone 412x795): on every tab,
##     English and Hebrew, font scale 1.0 and 2.0, with and without key
##     hints, each button of the page is a whole control: 44 px or more each
##     way, wide enough for its longest word, wrapped only when it fills its
##     row, at most three lines tall; Reset progress is one line beside its
##     text (it was an empty strip 27 px wide)
##   - Hebrew: the options draw their *_mirrored boxes as the chamfered
##     boxes (the engine's own grey box had no outline)
##   - 390x664, font scale 2.0, Russian, Ukrainian, Polish and English: the
##     Settings title is one line, its word whole, its size between the
##     heading and the title step; at 360x560 (uk, font 1.5 and 2.0; ru
##     2.0) and 320x460 (ru, 2.0) the title goes under the heading step only
##     as far as its longest word needs (never under MIN_TEXT_PX) and every
##     tab's word fits its tab
##   - portrait (spec 15.25) at 390x664 and 360x560, font scale 1.0 and 2.0,
##     both contrast modes, English and Hebrew: a flip keeps the tab and puts
##     the focus on its first setting; every tab page fits its width (nothing
##     sticks out at the side, no label cut with "..."), a row whose control
##     does not fit beside its text has it under the text at full width (the
##     Auto-pulse timer row always does), the tab bar is two lines of three,
##     no page scroll at font scale 1.0 (the layout's minimum height fits;
##     the tab page scrolls inside), targets 44 px; the Language row's seven
##     flags are two lines, four and three, each 44 x 44 px or more, and the
##     arrow keys follow them (along a line, stopping at its ends; Up/Down to
##     the flag drawn above / below and out of the row; mirrored in Hebrew);
##     Up/Down move between the
##     tab lines (nearest tab), Down from the second line enters the page, Up
##     from the first reaches Back, Left/Right along a line (mirrored in
##     Hebrew); the Reset progress and Delete my play data questions stack
##     Confirm above Cancel at full width, focus on Cancel, Up/Down through
##     them in the order drawn, Left/Right still between them; with key hints
##     hidden (a touch phone) the five tabs are a line of three and a line of
##     two; back in landscape the tab bar is one line again
##   - sideways phones (spec 15.35, amended 2026-12-03; a touch phone, so
##     Main flips to the sideways form) at 568x270, 667x325, 752x290,
##     844x390 and 870x350, font scale 1.0 and 2.0, and in Hebrew at
##     844x390: the screen is laid out at the phone's own size and every
##     shown tab passes tests/ui/sideways_menus.gd (the layout measurer finds
##     nothing short, buttons 44 px, text 12 px, Back, the tab bar and the
##     footer inside the window); the five shown tabs are one line; at
##     844x390 font 1.0 Left/Right walk the line, Down enters the page and
##     Up reaches Back
## Any engine or script error logged on the way fails the run.
##
## The player's files are not touched: SaveManager and SettingsManager point
## at scratch files, and the settings changed in memory are put back.
##
## Exit code = number of failed checks (99 = the run hung).

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Haptics := preload("res://src/systems/haptics.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const SidewaysMenus := preload("res://tests/ui/sideways_menus.gd")
const LayoutMeasurer := preload("res://screens/layout_measurer.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_settings_tabs_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_settings_tabs_settings.cfg"
const WATCHDOG_SEC: float = 240.0
const TAB_NAMES: PackedStringArray = ["DisplayTab", "MotionTab", "SoundTab", "ScreenReaderTab", "ControlsTab", "ProgressTab"]
const TAB_TITLES: PackedStringArray = ["Display", "Motion & time", "Sound", "Screen reader", "Controls", "Progress"]
const PAGE_NAMES: PackedStringArray = ["DisplaySection", "MotionSection", "SoundSection", "ScreenReaderSection", "ControlsSection", "ProgressSection"]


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


## Stands in for the phone and the controllers: records, never vibrates.
class FakePlatform:
	extends Haptics.Platform
	var pads: Array[int] = []
	var calls: Array[Array] = []
	## True: a browser with no navigator.vibrate (an iPhone or iPad).
	var no_browser_vibrate: bool = false

	func is_web() -> bool:
		return false

	func web_without_vibrate() -> bool:
		return no_browser_vibrate

	func can_handheld() -> bool:
		return false

	func joypads() -> Array[int]:
		return pads

	func start_joy(device: int, weak: float, strong: float, seconds: float) -> void:
		calls.append([device, weak, strong, seconds])


## Records the play data requests; nothing is sent.
class TelemetryRecorder:
	extends PlayTelemetry.Platform
	var requests: Array[Array] = []

	func send(id: int, method: String, path: String, body: String) -> bool:
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return ""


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


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## A real key press with Ctrl (and Shift when `shift`).
func _ctrl_key(keycode: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.ctrl_pressed = true
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


func _screen() -> Node:
	var node: Variant = _main.get(&"current_screen")
	return node if node is Node else null


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _focus_name() -> String:
	var owner: Control = root.gui_get_focus_owner()
	return String(owner.name) if owner != null else "(none)"


func _tab() -> StringName:
	var screen: Node = _screen()
	return screen.call(&"current_tab") if screen != null else &""


func _last_announcement() -> String:
	var announcer: Node = _main.get_node_or_null("SRAnnouncer")
	if announcer == null:
		return ""
	var text: Variant = announcer.get(&"last_announcement")
	return str(text) if text != null else ""


func _open_settings() -> void:
	_events.emit_signal(&"navigate", &"settings", {})
	await _frames(4)


## True when `control` lies fully inside the window.
func _on_screen(control: Control) -> bool:
	if control == null or not control.is_visible_in_tree():
		return false
	return root.get_visible_rect().encloses(control.get_global_rect().grow(-0.5))


func _scroll_room() -> float:
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	if scroll == null:
		return -1.0
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)


func _run() -> void:
	print("")
	print("=== settings tabs smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	if not _check(_events != null and _settings != null and _save != null, "the autoloads are in the tree"):
		quit(_failures)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_settings_path: String = _settings.get(&"settings_path")
	var real: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode", &"sr_announcements"]:
		real[property] = _settings.get(property)
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"sr_announcements", true)

	root.size = Vector2i(1280, 720)
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_main = packed.instantiate() as Control
	root.add_child(_main)
	await _frames(3)

	if OS.get_cmdline_user_args().has("--sideways"):
		# Only the sideways pass (-- --sideways).
		await _test_sideways()
	else:
		await _test_structure()
		await _test_keyboard()
		await _test_vibration()
		await _test_graphics()
		await _test_show_all_controls()
		await _test_fit()
		await _test_hidden_focus_and_confirm()
		await _test_play_data()
		await _test_portrait()
		await _test_sideways()
		await _test_memory()

	_main.queue_free()
	await _frames(2)
	for property: StringName in real:
		_settings.set(property, real[property])
	_save.call(&"flush")
	_save.set(&"save_path", real_save_path)
	_save.call(&"load_from_disk")
	_settings.call(&"flush")
	_settings.set(&"settings_path", real_settings_path)
	_settings.call(&"load_from_disk")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	_check(_catcher.messages.is_empty(), "no engine or script errors were logged (%d)" % _catcher.messages.size())
	for message: String in _catcher.messages:
		print("        error: %s" % message)
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 100))


func _test_structure() -> void:
	print("\n--- tabs and pages ---")
	await _open_settings()
	var screen: Node = _screen()
	_check(screen != null and String(screen.name) == "AccessibilitySettings", "the settings screen is open")
	_check(int(screen.call(&"tab_count")) == 6, "six tabs")
	_check(_tab() == &"display", "the first opening shows Display (%s)" % _tab())
	_check(_focus_name() == "HighContrastToggle", "the focus starts on the first setting of the tab (%s)" % _focus_name())
	var named: bool = true
	for i: int in TAB_NAMES.size():
		var button: Button = _find(TAB_NAMES[i]) as Button
		if button == null:
			named = false
			print("        missing %s" % TAB_NAMES[i])
			continue
		var want: String = "%s, tab %d of 6%s" % [TAB_TITLES[i], i + 1, ", selected" if i == 0 else ""]
		if button.text != TAB_TITLES[i] or button.accessibility_name != want or button.accessibility_description.is_empty() \
				or button.focus_mode != Control.FOCUS_ALL or button.size.y < UiStyle.SIZE_TAB - 0.5:
			named = false
			print("        %s: '%s' / '%s' / %.0f px" % [button.name, button.text, button.accessibility_name, button.size.y])
	_check(named, "each tab is a focusable 44 px button named 'Title, tab i of 6' (selected on the shown one) and described")
	var pages_ok: bool = true
	for i: int in PAGE_NAMES.size():
		var page: Control = _find(PAGE_NAMES[i]) as Control
		if page == null or page.visible != (i == 0):
			pages_ok = false
	_check(pages_ok, "one page per tab, only the selected one shown")
	_check(_find("TabReadout") != null and (_find("TabReadout") as Label).text.begins_with("01 / 06"), "the header readout shows the tab number (%s)" % (_find("TabReadout") as Label).text)
	var hint: Label = _find("KeyHint") as Label
	_check(hint != null and hint.text.contains("Ctrl+Tab and Ctrl+Shift+Tab switch tabs"), "the key hint names the tab keys")


func _test_keyboard() -> void:
	print("\n--- keyboard ---")
	await _ctrl_key(KEY_TAB)
	_check(_tab() == &"motion" and _focus_name() == "MotionTab", "Ctrl+Tab selects the next tab and focuses it (%s, %s)" % [_tab(), _focus_name()])
	_check(_last_announcement().begins_with("Motion & time, tab 2 of 6"), "the switch is announced (%s)" % _last_announcement())
	_check((_find("MotionTab") as Button).accessibility_name.ends_with("selected") and not (_find("DisplayTab") as Button).accessibility_name.ends_with("selected"), "only the selected tab is named 'selected'")
	await _ctrl_key(KEY_TAB, true)
	_check(_tab() == &"display", "Ctrl+Shift+Tab goes back (%s)" % _tab())
	await _ctrl_key(KEY_TAB, true)
	_check(_tab() == &"progress", "Ctrl+Shift+Tab from the first tab wraps to the last (%s)" % _tab())
	await _ctrl_key(KEY_TAB)
	_check(_tab() == &"display", "Ctrl+Tab from the last tab wraps to the first (%s)" % _tab())
	await _ctrl_key(KEY_PAGEDOWN)
	_check(_tab() == &"motion", "Ctrl+Page Down selects the next tab (%s)" % _tab())
	await _ctrl_key(KEY_PAGEUP)
	_check(_tab() == &"display", "Ctrl+Page Up selects the previous tab (%s)" % _tab())

	await _tap(&"ui_right")
	_check(_focus_name() == "MotionTab" and _tab() == &"motion", "Right on the tab bar selects the next tab (%s, %s)" % [_focus_name(), _tab()])
	await _tap(&"ui_left")
	await _tap(&"ui_left")
	_check(_focus_name() == "ProgressTab" and _tab() == &"progress", "Left on the tab bar wraps (%s, %s)" % [_focus_name(), _tab()])
	await _tap(&"ui_right")
	await _tap(&"ui_right")
	await _tap(&"ui_right")
	_check(_tab() == &"sound", "back on Sound (%s)" % _tab())
	await _tap(&"ui_down")
	_check(_focus_name() == "MuteToggle", "Down from the tab enters the page (%s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "SoundTab", "Up from the first setting returns to the tab (%s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "BackButton", "Up from the tab bar reaches Back (%s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "SoundTab", "Down from Back reaches the selected tab (%s)" % _focus_name())
	await _tap(&"ui_up")
	await _tap(&"ui_up")
	_check(_focus_name() == "MusicVolumeSlider", "Up from Back reaches the last setting of the page (%s)" % _focus_name())

	# A capture holds the keyboard: Ctrl+Tab does not switch tabs then.
	_screen().call(&"select_tab", &"controls")
	await _frames(2)
	var change: Button = _find("Change_rotate_operator") as Button
	change.grab_focus()
	change.emit_signal(&"pressed")
	await _frames(2)
	_check(bool(_screen().call(&"is_capturing_key")), "Change starts a key capture")
	await _ctrl_key(KEY_TAB)
	_check(_tab() == &"controls", "Ctrl+Tab during a capture does not switch tabs (%s)" % _tab())
	_screen().call(&"cancel_key_capture")
	await _frames(2)


## "Show all controls" (simpler start): the row is on the Display tab, in
## the keyboard order, switches the setting, and the page fits (see _test_fit()
## for 720 px at font scale 2.0).
func _test_show_all_controls() -> void:
	print("\n--- show all controls ---")
	await _open_settings()
	_screen().call(&"select_tab", &"display")
	await _frames(3)
	var toggle: CheckButton = _find("ShowAllControlsToggle") as CheckButton
	var page: Control = _find("DisplaySection") as Control
	_check(toggle != null and page != null and page.is_ancestor_of(toggle), "the Show all controls toggle is on the Display page")
	if toggle == null:
		return
	_check(_find("ShowAllControlsRow") != null and toggle.focus_mode == Control.FOCUS_ALL, "its row is there and the toggle takes focus")
	_check(not bool(_settings.get(&"show_all_controls")) and not toggle.button_pressed, "it starts off")
	toggle.grab_focus()
	await _frames(2)
	await _tap(&"ui_up")
	_check(_focus_name() == "ColorBlindOption", "Up from the toggle reaches the colour-blind option (%s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "ShowAllControlsToggle", "Down returns to the toggle (%s)" % _focus_name())
	await _tap(&"ui_down")
	var language_row: Node = _find("LanguageRow")
	var focus_now: Control = root.gui_get_focus_owner()
	_check(language_row != null and focus_now != null and language_row.is_ancestor_of(focus_now),
		"Down from the toggle moves on to the Language row (%s)" % _focus_name())
	toggle.grab_focus()
	await _tap(&"ui_accept")
	_check(bool(_settings.get(&"show_all_controls")) and toggle.button_pressed, "Confirm turns it on")
	var status_label: Label = _find("StatusLabel") as Label
	_check(status_label != null and status_label.text == "All controls shown.", "turning it on is reported (%s)" % (status_label.text if status_label != null else "-"))
	await _tap(&"ui_accept")
	_check(not bool(_settings.get(&"show_all_controls")) and not toggle.button_pressed, "Confirm turns it off again")
	_check(status_label != null and status_label.text == "Controls follow the level.", "turning it off is reported (%s)" % (status_label.text if status_label != null else "-"))
	_check(toggle.accessibility_name.begins_with("Show all controls"), "it is named for screen readers (%s)" % toggle.accessibility_name)


func _test_fit() -> void:
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		print("\n--- fit at %dx%d ---" % [frame.x, frame.y])
		root.size = frame
		await _frames(3)
		var at: String = "%dx%d" % [frame.x, frame.y]
		_check(root.get_visible_rect().size == Vector2(frame), "the view is %s (%s)" % [at, str(root.get_visible_rect().size)])
		for scale: float in [1.0, 2.0]:
			_settings.set(&"font_scale", scale)
			_settings.emit_signal(&"setting_changed", &"font_scale", scale)
			await _frames(3)
			for i: int in TAB_NAMES.size():
				_screen().call(&"select_tab", i)
				await _frames(3)
				var back_ok: bool = _on_screen(_find("BackButton") as Control)
				var tab_ok: bool = _on_screen(_find(TAB_NAMES[i]) as Control)
				var room: float = _scroll_room()
				var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
				_check(back_ok and tab_ok and scroll.follow_focus, "%s %s at %.1f: Back and its tab on screen, follow_focus on (scroll room %.0f px)" % [at, TAB_TITLES[i], scale, room])
				if is_equal_approx(scale, 2.0):
					var wide: float = _page_width()
					_check(wide <= float(frame.x) + 0.5, "%s %s at font scale 2.0 is no wider than the window (%.0f px)" % [at, TAB_TITLES[i], wide])
				if is_equal_approx(scale, 2.0) and i == 1 and frame.x == 960:
					await _check_vibration_rows_fit(at)
				# Display at 960x540 gained the Show all controls row (simpler start):
				# its page scrolls on its own there, with Back and the tab on screen.
				if is_equal_approx(scale, 1.0) and i != 4 and not (i == 0 and frame.x == 960):
					_check(room <= 0.5, "%s %s fits at font scale 1.0 without scrolling (%.0f px over)" % [at, TAB_TITLES[i], room])
				if is_equal_approx(scale, 1.0):
					_check(_targets_ok(), "%s %s: every button on the page is at least 44 px tall" % [at, TAB_TITLES[i]])
			var header_ok: bool = true
			for name: String in TAB_NAMES:
				if not _on_screen(_find(name) as Control):
					header_ok = false
			_check(header_ok, "%s: every tab button is on screen at font scale %.1f" % [at, scale])
		_settings.set(&"font_scale", 1.0)
		_settings.emit_signal(&"setting_changed", &"font_scale", 1.0)
		await _frames(3)
	root.size = Vector2i(1280, 720)
	await _frames(3)


## Graphics (look port design section 5): see the header.
func _test_graphics() -> void:
	print("\n--- graphics ---")
	var guard: Node = _main.get_node_or_null("GraphicsGuard")
	_check(guard != null and guard.is_in_group(&"graphics_guard"), "Main has the GraphicsGuard node")
	_screen().call(&"select_tab", &"motion")
	await _frames(3)
	var option: OptionButton = _find("GraphicsOption") as OptionButton
	var row: Control = _find("GraphicsRow") as Control
	var reduced_row: Control = _find("ReducedMotionRow") as Control
	if not _check(option != null and row != null and reduced_row != null and row.is_ancestor_of(option), "the Graphics row and its option exist"):
		return
	_check(row.get_parent() == _find("MotionSection") and row.get_index() == reduced_row.get_index() + 1,
		"the Graphics row is on the Motion & time tab right after Reduced motion")
	var items: PackedStringArray = PackedStringArray()
	for i: int in option.item_count:
		items.append(option.get_item_text(i))
	_check(items == PackedStringArray(["Full", "Light"]), "the option offers Full and Light (%s)" % ", ".join(items))
	_check(option.selected == 0 and _settings.get(&"graphics") == &"full", "Full is the default (%s)" % str(_settings.get(&"graphics")))
	_check(option.accessibility_name == "Graphics, Full" and option.accessibility_description.contains("slower devices"),
		"the option is named and described for screen readers (%s)" % option.accessibility_name)
	var help: Label = row.find_child("RowHelp", true, false) as Label
	_check(help != null and help.text == "Light uses simpler light and grain, for slower devices.", "the row explains itself in one line")
	(_find("ReducedMotionToggle") as Control).grab_focus()
	await _frames(2)
	await _tap(&"ui_down")
	_check(_focus_name() == "GraphicsOption", "Down from Reduced motion reaches the Graphics option (%s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "ReducedMotionToggle", "and Up goes back (%s)" % _focus_name())

	option.select(1)
	option.emit_signal(&"item_selected", 1)
	await _frames(2)
	_check(_settings.get(&"graphics") == &"light" and option.accessibility_name == "Graphics, Light", "choosing Light sets the setting (%s)" % str(_settings.get(&"graphics")))
	_check((_find("StatusLabel") as Label).text == "Graphics: Light.", "the status line says so (%s)" % (_find("StatusLabel") as Label).text)
	_check(not bool(_settings.get(&"graphics_chosen_full_this_launch")), "Light is no choice of Full")
	_settings.call(&"flush")
	var config: ConfigFile = ConfigFile.new()
	_check(config.load(SCRATCH_SETTINGS) == OK and str(config.get_value("accessibility", "graphics", "")) == "light", "settings.cfg holds graphics=light")
	option.select(0)
	option.emit_signal(&"item_selected", 0)
	await _frames(2)
	_check(_settings.get(&"graphics") == &"full" and bool(_settings.get(&"graphics_chosen_full_this_launch")),
		"choosing Full sets the setting and stops the automatic switch for the launch")
	# An automatic switch while the screen is open shows on the option.
	_settings.set(&"graphics_chosen_full_this_launch", false)
	_settings.call(&"set_graphics", &"light", false)
	await _frames(2)
	_check(option.selected == 1 and option.accessibility_name == "Graphics, Light", "an automatic switch to Light shows on the open screen")
	_settings.call(&"set_graphics", &"full", false)
	_settings.set(&"graphics_chosen_full_this_launch", false)
	await _frames(2)
	_check(option.selected == 0, "back to Full")


## Vibration (spec 15.18): the option, the setting behind it and the Test
## button. Leaves a fake controller connected and the level at Soft, so the fit
## checks that follow see the Motion & time tab with every row shown.
func _test_vibration() -> void:
	print("\n--- vibration ---")
	var driver: Haptics = _main.get_node_or_null("Haptics") as Haptics
	if not _check(driver != null and driver.is_in_group(Haptics.GROUP), "Main has the Haptics node"):
		return
	var platform: FakePlatform = FakePlatform.new()
	driver.platform = platform
	driver.availability_changed.emit()
	_screen().call(&"select_tab", &"motion")
	await _frames(3)
	var option: OptionButton = _find("VibrationOption") as OptionButton
	var row: Control = _find("VibrationRow") as Control
	var test_button: Button = _find("VibrationTestButton") as Button
	if not _check(option != null and row != null and test_button != null and row.is_ancestor_of(test_button), "the Vibration row, its option and its Test button exist"):
		return
	_check(row.get_parent() == _find("MotionSection") and row.is_visible_in_tree(), "the Vibration row is on the Motion & time tab")
	var items: PackedStringArray = PackedStringArray()
	for i: int in option.item_count:
		items.append(option.get_item_text(i))
	_check(items == PackedStringArray(["Off", "Soft", "Strong"]), "the option offers Off, Soft and Strong (%s)" % ", ".join(items))
	_check(option.selected == 1 and _settings.get(&"haptics") == &"soft", "Soft is the default (%s)" % str(_settings.get(&"haptics")))
	_check(option.accessibility_name == "Vibration, Soft" and option.accessibility_description.contains("Nothing when a try ends without a win"), "the option is named and described for screen readers (%s)" % option.accessibility_name)
	var help: Label = row.find_child("RowHelp", true, false) as Label
	_check(help != null and help.text == "Short, soft pulses on a phone or a game controller. Nothing when a try ends without a win.", "the row explains itself in one line")
	_check(not test_button.visible, "nothing can vibrate: the Test button is hidden")
	option.grab_focus()
	await _frames(2)
	await _tap(&"ui_down")
	_check(_focus_name() == "BackButton", "Down from the option skips the hidden button (%s)" % _focus_name())

	platform.pads = [0, 1]
	driver.availability_changed.emit()
	await _frames(2)
	_check(test_button.is_visible_in_tree() and test_button.size.y >= UiStyle.SIZE_TARGET - 0.5 and test_button.size.x >= UiStyle.SIZE_TARGET - 0.5, "a controller is connected: the Test button shows, at least 44 px")
	_check(not test_button.accessibility_description.is_empty(), "the Test button is described for screen readers")
	option.grab_focus()
	await _frames(2)
	await _tap(&"ui_down")
	_check(_focus_name() == "VibrationTestButton", "Down from the option reaches the Test button (%s)" % _focus_name())
	test_button.emit_signal(&"pressed")
	await _frames(2)
	var played: bool = platform.calls.size() == 2 and is_equal_approx(float(platform.calls[0][1]), 0.25) \
		and is_zero_approx(float(platform.calls[0][2])) and is_equal_approx(float(platform.calls[0][3]), 0.08)
	_check(played, "Test plays the pulse pattern on both controllers (%s)" % str(platform.calls))
	var status: Label = _find("StatusLabel") as Label
	_check(status.text.begins_with("Vibration test sent. If you felt nothing, check"), "the status line says it was sent, and what to check when nothing was felt (%s)" % status.text)

	option.select(2)
	option.emit_signal(&"item_selected", 2)
	await _frames(2)
	_check(_settings.get(&"haptics") == &"strong" and option.accessibility_name == "Vibration, Strong", "choosing Strong sets the setting (%s)" % str(_settings.get(&"haptics")))
	option.select(0)
	option.emit_signal(&"item_selected", 0)
	await _frames(2)
	_check(_settings.get(&"haptics") == &"off" and not test_button.visible, "Off sets the setting and hides the Test button")
	platform.calls.clear()
	_events.emit_signal(&"pulse_started", 0)
	_check(platform.calls.is_empty(), "with Off a pulse in the game calls nothing")
	option.select(1)
	option.emit_signal(&"item_selected", 1)
	await _frames(2)
	_events.emit_signal(&"level_finished", {"outcome": &"incomplete"})
	_check(platform.calls.is_empty(), "a level that was not won calls nothing")
	_events.emit_signal(&"pulse_started", 0)
	_check(platform.calls.size() == 2, "with Soft a pulse in the game reaches the controllers through GameEvents (%d calls)" % platform.calls.size())
	_check(test_button.is_visible_in_tree(), "back at Soft the Test button is shown again")

	# Vibration is its own setting: reduced motion does not silence it.
	var motion_before: bool = bool(_settings.get(&"reduced_motion"))
	_settings.call(&"set_reduced_motion", true)
	await _frames(2)
	# The pulse above is still playing (80 ms) and a second one would be dropped.
	await create_timer(0.25).timeout
	platform.calls.clear()
	_events.emit_signal(&"pulse_started", 1)
	_check(bool(_settings.get(&"reduced_motion")) and _settings.get(&"haptics") == &"soft" and platform.calls.size() == 2,
		"vibration is its own setting: with reduced motion on and Soft, a pulse in the game still vibrates (%d calls)" % platform.calls.size())
	_settings.call(&"set_reduced_motion", motion_before)
	await _frames(2)

	# The only controller disconnects while the Test button has focus.
	test_button.grab_focus()
	await _frames(2)
	_check(_focus_name() == "VibrationTestButton", "the Test button takes focus (%s)" % _focus_name())
	platform.pads = []
	driver.availability_changed.emit()
	await _frames(2)
	_check(not test_button.visible and _focus_name() == "VibrationOption", "the controller is removed while Test has focus: focus moves to the Vibration option (%s)" % _focus_name())

	# A browser that cannot vibrate (every iPhone and iPad browser), no
	# controller: the row says so and the option stays usable.
	const CANNOT: String = "This device's browser cannot vibrate. iPhone and iPad browsers have no vibration."
	const NORMAL: String = "Short, soft pulses on a phone or a game controller. Nothing when a try ends without a win."
	platform.no_browser_vibrate = true
	driver.availability_changed.emit()
	await _frames(2)
	_check(driver.browser_cannot_vibrate() and help.text == CANNOT, "a browser that cannot vibrate: the row's help says so (%s)" % help.text)
	_check(option.accessibility_description == CANNOT and option.tooltip_text == CANNOT, "the option's description and tooltip carry the same words")
	_check(option.is_visible_in_tree() and not option.disabled and option.focus_mode == Control.FOCUS_ALL and not test_button.visible, "the option is neither hidden nor disabled; only the Test button is away")
	_check(help.get_line_count() <= 3 and row.size.x <= (row.get_parent() as Control).size.x + 0.5, "the longer help fits the row (%d lines)" % help.get_line_count())
	option.select(2)
	option.emit_signal(&"item_selected", 2)
	await _frames(2)
	_check(_settings.get(&"haptics") == &"strong" and status.text == "Vibration: Strong. This device's browser cannot vibrate.", "choosing a level still stores it, and the status line admits the limit (%s)" % status.text)
	option.select(0)
	option.emit_signal(&"item_selected", 0)
	await _frames(2)
	_check(status.text == "Vibration: Off.", "Off needs no warning (%s)" % status.text)
	option.select(1)
	option.emit_signal(&"item_selected", 1)
	await _frames(2)
	platform.calls.clear()
	test_button.emit_signal(&"pressed")
	await _frames(2)
	_check(status.text == CANNOT and platform.calls.is_empty(), "the test action, should it be reached, admits the limit and calls nothing (%s)" % status.text)
	platform.pads = [0, 1]
	driver.availability_changed.emit()
	await _frames(2)
	_check(not driver.browser_cannot_vibrate() and help.text == NORMAL and option.accessibility_description == NORMAL and test_button.is_visible_in_tree(),
		"a controller is connected: the usual help is back and the Test button shows again")
	platform.no_browser_vibrate = false
	driver.availability_changed.emit()
	await _frames(2)
	_check(help.text == NORMAL and test_button.is_visible_in_tree(), "the controllers are back: the Test button shows again")


## The Vibration row at the size the caller set (960x540, font scale 2.0):
## no wider than the page, and the Test button comes into view.
func _check_vibration_rows_fit(at: String) -> void:
	var page: Control = _find("MotionSection") as Control
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var row: Control = _find("VibrationRow") as Control
	var button: Button = _find("VibrationTestButton") as Button
	var fits: bool = row != null and row.is_visible_in_tree() and button.is_visible_in_tree() \
		and row.get_combined_minimum_size().x <= scroll.size.x + 0.5 and row.size.x <= page.size.x + 0.5 \
		and page.size.x <= scroll.size.x + 0.5
	if not fits and row != null:
		print("        VibrationRow: minimum %.0f px, row %.0f px, page %.0f px, scroll %.0f px" % [row.get_combined_minimum_size().x, row.size.x, page.size.x, scroll.size.x])
	_check(fits, "%s at font scale 2.0: the Vibration row with its Test button is no wider than the page" % at)
	button.grab_focus()
	await _frames(4)
	_check(_on_screen(button), "%s at font scale 2.0: the focused Test button is on screen" % at)


## Width the settings layout ("Margin") takes: its laid-out width or its
## minimum width, whichever is larger. On a miss it prints the widest shown
## rows of the open page with their minimum widths.
func _page_width() -> float:
	var margin: Control = _find("Margin") as Control
	if margin == null:
		return INF
	var wide: float = maxf(margin.size.x, margin.get_combined_minimum_size().x)
	if wide > root.get_visible_rect().size.x + 0.5:
		for node: Node in _screen().find_children("*Row", "PanelContainer", true, false):
			var row: Control = node as Control
			if row.is_visible_in_tree():
				print("        %s: minimum %.0f px" % [row.name, row.get_combined_minimum_size().x])
	return wide


## Every visible Button of the settings screen is at least 44 px tall
## (UiStyle.SIZE_TARGET; the compact layout keeps touch targets).
func _targets_ok() -> bool:
	var ok: bool = true
	for node: Node in _screen().find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.is_visible_in_tree() and button.size.y < UiStyle.SIZE_TARGET - 0.5:
			ok = false
			print("        %s is %.0f px tall" % [button.name, button.size.y])
	return ok


func _test_hidden_focus_and_confirm() -> void:
	print("\n--- focus into a hidden page, leaving Progress ---")
	_screen().call(&"select_tab", &"display")
	await _frames(2)
	(_find("MuteToggle") as Control).grab_focus()
	await _frames(2)
	_check(_tab() == &"sound" and (_find("SoundSection") as Control).visible, "focus moved into the hidden Sound page selects its tab (%s)" % _tab())

	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	(_find("ResetButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(bool(_screen().call(&"is_reset_confirmation_open")) and _focus_name() == "CancelResetButton", "Reset progress asks first (%s)" % _focus_name())
	await _ctrl_key(KEY_TAB)
	_check(_tab() == &"display" and not bool(_screen().call(&"is_reset_confirmation_open")), "leaving Progress closes the question unanswered")
	_check((_find("StatusLabel") as Label).text.begins_with("Reset cancelled"), "the status says the reset was cancelled")


func _test_play_data() -> void:
	print("\n--- play data (spec 15.21) ---")
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	var option: OptionButton = _find("SharePlayDataOption") as OptionButton
	_check(option != null and option.item_count == 4 and option.selected == 0 and option.get_item_text(0) == "Off",
		"Share play data offers Off / Level counts only / Results only / Detailed, Off chosen")
	_check(_settings.get(&"share_play_data") == &"off" and not bool(_settings.get(&"play_data_asked")), "sharing is off and unasked by default")
	var labels: Array[String] = []
	for item: int in option.item_count:
		labels.append(option.get_item_text(item))
	_check(labels == ["Off", "Level counts only", "Results only", "Detailed"], "the Share labels are in order (%s)" % str(labels))
	var levels: Array[StringName] = [&"off", &"counts", &"anonymous", &"detailed"]
	var help_label: Label = (_find("SharePlayDataRow") as Node).find_child("RowHelp", true, false) as Label if _find("SharePlayDataRow") != null else null
	_check(help_label != null and help_label.text.ends_with("Full details: equilibrium.solorpunk.com/#privacy"), "the Share help ends with the privacy link")
	for item: int in 2:
		option.select(item)
		option.emit_signal(&"item_selected", item)
		await _frames(2)
		_check(_settings.get(&"share_play_data") == levels[item], "item %d stores %s" % [item, str(levels[item])])
	# Spec 15.28, 4.4: Results only and Detailed ask "Are you 16 or older?" first.
	option.select(3)
	option.emit_signal(&"item_selected", 3)
	await _frames(2)
	_check(bool(_screen().call(&"is_age_confirmation_open")) and _focus_name() == "AgeNoButton",
		"Detailed with no age answer asks the age, focus on No (%s)" % _focus_name())
	_check((_find("AgeConfirmLabel") as Label).text == "Are you 16 or older?", "the question is Are you 16 or older?")
	_check(_settings.get(&"share_play_data") == &"counts" and int(_settings.get(&"play_data_age_ok")) == -1, "nothing is stored while it asks")
	# Spec 15.28, 4.4: Escape is "No", here as on the title's card.
	await _tap(&"ui_cancel")
	await _frames(2)
	_check(not bool(_screen().call(&"is_age_confirmation_open")) and int(_settings.get(&"play_data_age_ok")) == 0, "Escape is No: it closes the question and the answer is stored")
	_check(_tab() == &"progress", "and the screen stays on Progress")
	option = _find("SharePlayDataOption") as OptionButton
	_check(option.selected == 1 and _settings.get(&"share_play_data") == &"counts", "No puts the option back to Level counts only (%d)" % option.selected)
	_check(option.get_item_tooltip(2) == "For players aged 16 and over" and option.get_item_tooltip(3) == "For players aged 16 and over"
		and option.accessibility_description.contains("Results only and Detailed are for players aged 16 and over."), "after a No the two say they are for players aged 16 and over")
	# A touch player has no tooltip: the row's help says it on screen.
	help_label = (_find("SharePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(help_label != null and help_label.is_visible_in_tree() and help_label.text.contains("Results only and Detailed are for players aged 16 and over.")
		and help_label.text.ends_with("Full details: equilibrium.solorpunk.com/#privacy"), "and the row's visible help says so, before the privacy link")
	_check(_focus_name() == "SharePlayDataOption", "the focus is back on the option (%s)" % _focus_name())
	# The answer can be given again: picking one of the two asks once more.
	option.select(2)
	option.emit_signal(&"item_selected", 2)
	await _frames(2)
	_check(bool(_screen().call(&"is_age_confirmation_open")), "after a No, Results only asks the age again")
	(_find("AgeNoButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(not bool(_screen().call(&"is_age_confirmation_open")) and _settings.get(&"share_play_data") == &"counts"
		and int(_settings.get(&"play_data_age_ok")) == 0, "No again changes nothing")
	option.select(2)
	option.emit_signal(&"item_selected", 2)
	await _frames(2)
	(_find("AgeYesButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(int(_settings.get(&"play_data_age_ok")) == 1 and _settings.get(&"share_play_data") == &"anonymous", "item 2 after Yes stores anonymous")
	option = _find("SharePlayDataOption") as OptionButton
	help_label = (_find("SharePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(option.get_item_tooltip(2) != "For players aged 16 and over" and not help_label.text.contains("aged 16 and over"), "after a Yes the note is gone")
	option.select(3)
	option.emit_signal(&"item_selected", 3)
	await _frames(2)
	_check(not bool(_screen().call(&"is_age_confirmation_open")) and _settings.get(&"share_play_data") == &"detailed"
		and int(_settings.get(&"play_data_terms")) == 2, "item 3 stores detailed with the terms 2, with no second question")
	for item: int in [3, 1, 2, 0]:
		_settings.call(&"set_share_play_data", levels[item])
		await _open_settings()
		_screen().call(&"select_tab", &"progress")
		await _frames(2)
		option = _find("SharePlayDataOption") as OptionButton
		_check(option.selected == item, "stored %s shows item %d (%d)" % [str(levels[item]), item, option.selected])
	_settings.call(&"set_share_play_data", &"off")
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	option = _find("SharePlayDataOption") as OptionButton
	option.select(2)
	option.emit_signal(&"item_selected", 2)
	await _frames(2)
	_check(_settings.get(&"share_play_data") == &"anonymous" and bool(_settings.get(&"play_data_asked")),
		"choosing Results only stores it and answers the title's question")
	_check((_find("StatusLabel") as Label).text.begins_with("Share play data: Results only."), "the choice is reported (%s)" % (_find("StatusLabel") as Label).text)
	var help: Label = (_find("DeletePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(help != null and help.text.contains("Only the web version"), "off the web the delete row says it applies to the web version")

	var delete: Button = _find("DeletePlayDataButton") as Button
	_check(delete.disabled, "off the web the delete button is disabled")
	delete.emit_signal(&"pressed")
	await _frames(2)
	_check(not bool(_screen().call(&"is_delete_confirmation_open")), "off the web it opens no question")

	# The web version, with the requests recorded.
	PlayTelemetry.web_override = 1
	var telemetry: PlayTelemetry = _main.get_node_or_null("PlayTelemetry") as PlayTelemetry
	_check(telemetry != null, "Main has its PlayTelemetry child")
	var recorder := TelemetryRecorder.new()
	telemetry.use_platform(recorder)
	telemetry.queue_path = "user://test_settings_tabs_queue.json"
	if FileAccess.file_exists(telemetry.queue_path):
		DirAccess.remove_absolute(telemetry.queue_path)
	var old_id: String = _settings.call(&"get_tester_id")
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	help = (_find("DeletePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(not help.text.contains("Only the web version"), "on the web the delete row explains what it deletes")
	_check(help.text.contains("cannot be taken out"), "and that the published totals keep what was added")
	# A Detailed kept under the earlier terms says so in the Share help (set
	# directly, as a file from before would hold it).
	_settings.set(&"share_play_data", &"detailed")
	_settings.set(&"play_data_terms", 1)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	var share_help: Label = (_find("SharePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(share_help.text.contains("You kept the earlier Detailed. Pick Detailed again to add the new data.")
		and share_help.text.ends_with("Full details: equilibrium.solorpunk.com/#privacy"), "a Detailed under terms 1 is told how to add the new data")
	# ... and doing so works: Detailed picked again through the list itself
	# (the popup's index_pressed, as a click or Enter does; an OptionButton
	# without allow_reselect emits nothing for the item already chosen).
	option = _find("SharePlayDataOption") as OptionButton
	_check(option.selected == 3, "Detailed is the item shown (%d)" % option.selected)
	option.get_popup().emit_signal(&"index_pressed", 3)
	await _frames(2)
	share_help = (_find("SharePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(_settings.get(&"share_play_data") == &"detailed" and int(_settings.get(&"play_data_terms")) == 2
		and int(_settings.get(&"play_data_terms_seen")) == 2, "picking Detailed again stores the terms 2 (%d)" % int(_settings.get(&"play_data_terms")))
	_check(not share_help.text.contains("You kept the earlier Detailed"), "and the help no longer says the earlier Detailed is kept")
	_check((_find("StatusLabel") as Label).text.begins_with("Share play data: Detailed."), "the choice is reported (%s)" % (_find("StatusLabel") as Label).text)
	_settings.set(&"share_play_data", &"anonymous")
	_settings.set(&"play_data_terms", 2)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	share_help = (_find("SharePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	_check(not share_help.text.contains("You kept the earlier Detailed"), "under terms 2 it does not")
	help = (_find("DeletePlayDataRow") as Node).find_child("RowHelp", true, false) as Label
	delete = _find("DeletePlayDataButton") as Button
	_check(not delete.disabled, "on the web the delete button works")
	(_find("ResetButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	delete.emit_signal(&"pressed")
	await _frames(2)
	_check(bool(_screen().call(&"is_delete_confirmation_open")) and not bool(_screen().call(&"is_reset_confirmation_open")),
		"Delete my play data asks first, and only one question is open")
	_check(_focus_name() == "CancelDeleteButton", "the focus is on Cancel (%s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "DeletePlayDataButton", "Up from the question returns to its button (%s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "CancelDeleteButton", "Down from the button enters the question (%s)" % _focus_name())
	await _tap(&"ui_cancel")
	_check(not bool(_screen().call(&"is_delete_confirmation_open")) and _tab() == &"progress", "Escape closes the question and stays on Progress")
	_check(_focus_name() == "DeletePlayDataButton" and (_find("StatusLabel") as Label).text == "Nothing was deleted.", "back on the button, nothing deleted")
	_check(recorder.requests.is_empty(), "nothing sent while asking")
	delete.emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmDeleteButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(recorder.requests.size() == 1 and recorder.requests[0][1] == "DELETE" and recorder.requests[0][2] == "/api/testers/" + old_id,
		"confirming sends DELETE /api/testers/<id> (%s)" % str(recorder.requests))
	recorder.on_done.call(int(recorder.requests[0][0]), 204)
	await _frames(2)
	var status: String = (_find("StatusLabel") as Label).text
	_check(status.begins_with("Your play data was deleted") and status.contains("Sharing is still: Results only."),
		"the answer is reported, and that sharing goes on (%s)" % status)
	_check(_focus_name() == "SharePlayDataOption", "the focus moves to the Share option (%s)" % _focus_name())
	var new_id: String = _settings.call(&"get_tester_id")
	_check(new_id != old_id, "a new tester id after the delete")
	# Something goes out under the new id (after a "Yes" to the age question:
	# nothing goes out under a number before it), then Reset progress renews it.
	_settings.call(&"set_play_data_age_ok", true)
	_check(recorder.requests.size() == 1, "the answer alone sends nothing here (%s)" % str(recorder.requests))
	telemetry.record({"level_number": 12, "outcome": &"win", "stars": 2, "score": 300,
		"turns_played": 1, "turns_total": 1, "entropy_enabled": false,
		"timing": {"total": 12.0, "plan_total": 10.0, "replay_total": 2.0},
		"attempt_no": 1, "rewinds_used": 0, "attempt_record": {"turns": []}})
	_check(recorder.requests.size() == 2 and str(recorder.requests[1][3]).contains(new_id), "an attempt goes under the new id")
	recorder.on_done.call(int(recorder.requests[1][0]), 200)
	_settings.call(&"set_play_data_not_now", 2)
	(_find("ResetButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmResetButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	_check(String(_settings.call(&"get_tester_id")) != new_id, "Reset progress gives a new tester id too")
	_check(int(_settings.get(&"play_data_not_now")) == 0, "Reset progress sets the title's Not now count back to 0 (spec 15.37)")
	delete.emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmDeleteButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	var paths: Array[String] = []
	for request: Array in recorder.requests.slice(2):
		paths.append(str(request[2]))
	_check(paths.has("/api/testers/" + new_id), "a delete after the reset still reaches the id used before it (%s)" % str(paths))
	for request: Array in recorder.requests.slice(2):
		recorder.on_done.call(int(request[0]), 204)
	await _frames(2)
	# A "No" to the age question from a player who shares (a level stored
	# before the question existed): the delete cannot reach the server, and
	# the screen says so and that it is tried again.
	_settings.set(&"share_play_data", &"anonymous")
	_settings.set(&"play_data_age_ok", -1)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	option = _find("SharePlayDataOption") as OptionButton
	option.select(3)
	option.emit_signal(&"item_selected", 3)
	await _frames(2)
	var before_no: int = recorder.requests.size()
	(_find("AgeNoButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	status = (_find("StatusLabel") as Label).text
	_check(_settings.get(&"share_play_data") == &"counts" and status == "Share play data: Level counts only. What this browser sent before is being deleted.",
		"a No from a sharing player moves to Level counts only and says the data is being deleted (%s)" % status)
	var owed: Array = recorder.requests.slice(before_no)
	_check(not owed.is_empty() and owed.all(func(request: Array) -> bool: return request[1] == "DELETE"), "it asks the server to delete (%s)" % str(owed))
	for request: Array in owed:
		recorder.on_done.call(int(request[0]), 0)
	await _frames(2)
	status = (_find("StatusLabel") as Label).text
	_check(status == "Could not reach the test server. The delete is tried again the next time you play.",
		"a delete that could not reach the server is reported, with what happens next (%s)" % status)
	_check(telemetry.deletes_pending().size() == owed.size(), "and it is still owed")
	var again_from: int = recorder.requests.size()
	telemetry.retry_deletes()
	for request: Array in recorder.requests.slice(again_from):
		recorder.on_done.call(int(request[0]), 204)
	_check(telemetry.deletes_pending().is_empty(), "until the server confirms")
	# A later manual delete reports once, with its own text.
	_settings.call(&"set_play_data_age_ok", true)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	again_from = recorder.requests.size()
	(_find("DeletePlayDataButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmDeleteButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	for request: Array in recorder.requests.slice(again_from):
		recorder.on_done.call(int(request[0]), 204)
	await _frames(2)
	status = (_find("StatusLabel") as Label).text
	_check(status.begins_with("Your play data was deleted"), "a manual delete after it reports its own result (%s)" % status)
	PlayTelemetry.web_override = -1
	_settings.call(&"set_share_play_data", &"off")
	_settings.call(&"set_play_data_asked", false)
	# The age answer back to unknown, as on a new file (no setter goes there).
	_settings.set(&"play_data_age_ok", -1)
	if FileAccess.file_exists(telemetry.queue_path):
		DirAccess.remove_absolute(telemetry.queue_path)
	await _open_settings()


func _test_memory() -> void:
	print("\n--- session memory ---")
	_screen().call(&"select_tab", &"controls")
	await _frames(2)
	_events.emit_signal(&"navigate", &"title", {})
	await _frames(3)
	await _open_settings()
	_check(_tab() == &"controls", "opening the settings again shows the tab selected last (%s)" % _tab())
	_check(_focus_name() == "Change_ui_up", "the focus starts on that tab's first setting (%s)" % _focus_name())
	_screen().call(&"select_tab", &"display")
	await _frames(2)


## The portrait sizes this test checks (spec 15.25).
const PORTRAIT_FRAMES: Array[Vector2i] = [Vector2i(390, 664), Vector2i(360, 560)]
## The upright tablet this test checks (laid out at 668x890).
const TABLET_FRAME: Vector2i = Vector2i(768, 1024)


func _resize(frame: Vector2i) -> void:
	root.size = frame
	await _frames(4)


func _set_scale_and_contrast(scale: float, hc: bool) -> void:
	_settings.set(&"font_scale", scale)
	_settings.set(&"high_contrast_mode", hc)
	_settings.emit_signal(&"setting_changed", &"font_scale", scale)
	_settings.emit_signal(&"setting_changed", &"high_contrast_mode", hc)
	await _frames(3)


## The settings screen upright (see the header).
func _test_portrait() -> void:
	print("\n--- portrait (spec 15.25) ---")
	await _set_scale_and_contrast(1.0, false)
	await _open_settings()
	_screen().call(&"select_tab", &"sound")
	await _frames(2)
	await _resize(PORTRAIT_FRAMES[0])
	await _frames(2)
	_check(UiStyle.portrait_form(), "a 390x664 window is the portrait form")
	_check(_tab() == &"sound", "after the flip the settings keep the tab (%s)" % _tab())
	_check(_focus_name() == "MuteToggle", "after the flip the focus is on the tab's first setting (%s)" % _focus_name())
	for language: StringName in [&"en", &"he"]:
		if language != &"en":
			_settings.call(&"set_language", language)
			await _frames(4)
		for frame: Vector2i in PORTRAIT_FRAMES:
			await _resize(frame)
			for hc: bool in [false, true]:
				for scale: float in [1.0, 2.0]:
					await _set_scale_and_contrast(scale, hc)
					var where: String = "%s %dx%d font %.1f%s" % [language, frame.x, frame.y, scale, " high contrast" if hc else ""]
					await _check_portrait_tabs(where, scale)
		await _set_scale_and_contrast(1.0, false)
		await _resize(PORTRAIT_FRAMES[0])
		await _check_portrait_walk(String(language))
		await _check_portrait_flags(String(language))
		await _check_portrait_confirmations(String(language))
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)

	# A touch phone: Controls is hidden, five tabs in a line of three and one of two.
	KeyHints.touch_override = 1
	(KeyHints.shared() as KeyHints).reset()
	await _open_settings()
	await _frames(2)
	var lines: Array = _tab_lines()
	_check(lines == [3, 2], "touch 390x664: the five tabs are a line of three and a line of two (%s)" % str(lines))
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	await _open_settings()
	await _check_row_settles()
	await _test_tablet()

	await _resize(Vector2i(1280, 720))
	_check(not UiStyle.portrait_form(), "back to landscape at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _open_settings()
	await _frames(2)
	lines = _tab_lines()
	_check(lines == [6], "landscape again: the tab bar is one line (%s)" % str(lines))
	var margin: MarginContainer = _find("Margin") as MarginContainer
	_check(margin != null and margin.get_theme_constant(&"margin_left") == UiStyle.SPACE_12, "landscape again: side margins 48")


## An upright tablet (768x1024, laid out 668 wide; spec 15.25): the rows
## stay beside their text there, and a wrapping button beside the text once
## got only its margins (Reset progress and Delete my play data: empty strips
## 27 px wide and 380 px tall; the Vibration option: its arrow only). On
## every tab, in English and Hebrew, font scale 1.0 and 2.0, with the
## Controls tab and without it (a touch tablet), every button of the page is
## a whole control (_check_row_controls()). Ends at 390x664 on the settings.
func _test_tablet() -> void:
	print("\n--- upright tablet 768x1024 ---")
	await _resize(TABLET_FRAME)
	_check(UiStyle.portrait_form(), "a 768x1024 window is the portrait form")
	for language: StringName in [&"en", &"he"]:
		if language != &"en":
			_settings.call(&"set_language", language)
			await _frames(4)
		for touch: bool in [false, true]:
			KeyHints.touch_override = 1 if touch else -1
			(KeyHints.shared() as KeyHints).reset()
			for scale: float in [1.0, 2.0]:
				await _set_scale_and_contrast(scale, false)
				await _open_settings()
				await _frames(2)
				for i: int in TAB_NAMES.size():
					if not (_find(TAB_NAMES[i]) as Control).is_visible_in_tree():
						continue
					_screen().call(&"select_tab", i)
					await _frames(6)
					_check_row_controls("%s 768x1024%s font %.1f %s" % [language, " touch" if touch else "", scale, TAB_TITLES[i]])
				if is_equal_approx(scale, 1.0) and language == &"en":
					# What the audit saw: beside their text, at their own width.
					_screen().call(&"select_tab", &"progress")
					await _frames(6)
					var reset: Button = _find("ResetButton") as Button
					var box: BoxContainer = reset.get_parent() as BoxContainer
					_check(not box.vertical and reset.size.x >= 150.0 and reset.size.y <= 60.0,
						"768x1024: Reset progress is beside its text, one line (%s)" % str(reset.size))
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()
	# Hebrew is still on: right to left an option draws its *_mirrored
	# boxes, which must be the chamfered box with its edge, not the engine's.
	await _set_scale_and_contrast(1.0, false)
	await _open_settings()
	_screen().call(&"select_tab", &"motion")
	await _frames(4)
	for name: String in ["GraphicsOption", "AutoPulseTimerOption", "VibrationOption"]:
		var option: OptionButton = _find(name) as OptionButton
		if not _check(option != null and option.is_layout_rtl(), "he: %s is laid out right to left" % name):
			continue
		for state: StringName in UiStyle.MIRRORED_BUTTON_STATES:
			var twin: StyleBox = option.get_theme_stylebox(UiStyle.mirrored_state(state))
			var box: StyleBox = option.get_theme_stylebox(state)
			_check(twin is ChamferStyleBox and box is ChamferStyleBox and (twin as ChamferStyleBox).border_color == (box as ChamferStyleBox).border_color
				and (twin as ChamferStyleBox).border_width == (box as ChamferStyleBox).border_width,
				"he: %s draws %s_mirrored as its chamfered %s box" % [name, state, state])
	# A one-word title wider than a phone at large text (Russian, 390x664,
	# font 2.0) gets a smaller font, never a break inside the word.
	await _resize(PORTRAIT_FRAMES[0])
	for code: StringName in [&"ru", &"uk", &"pl", &"en"]:
		_settings.call(&"set_language", code)
		await _frames(4)
		await _set_scale_and_contrast(2.0, false)
		await _open_settings()
		await _frames(4)
		var title: Label = _find("Title") as Label
		var face: Font = title.get_theme_font(&"font")
		var px: int = title.get_theme_font_size(&"font_size")
		var widest: float = 0.0
		for word: String in TranslationServer.translate(title.text).split(" ", false):
			widest = maxf(widest, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
		_check(widest <= title.size.x + 0.5 and title.get_line_count() == 1,
			"%s 390x664 font 2.0: the title's word fits its line (%.0f of %.0f px, %d line(s), %d px)" % [code, widest, title.size.x, title.get_line_count(), px])
		_check(px >= UiStyle.text_px(22) and px <= UiStyle.text_px(32), "%s 390x664 font 2.0: the title's size is between the heading and the title step (%d)" % [code, px])
	# Narrower phones: the title goes under the heading step only as far as
	# its longest word needs ("Налаштування" at 360x560, font 2.0), never
	# under MIN_TEXT_PX; every tab's word fits its tab ("Screen reader" in
	# Russian and Ukrainian is two short words).
	for case: Array in [[&"uk", Vector2i(360, 560), 1.5], [&"uk", Vector2i(360, 560), 2.0], [&"ru", Vector2i(320, 460), 2.0], [&"ru", Vector2i(360, 560), 2.0]]:
		var code: StringName = case[0]
		var frame: Vector2i = case[1]
		var scale: float = case[2]
		var at: String = "%s %dx%d font %.1f" % [code, frame.x, frame.y, scale]
		await _resize(frame)
		_settings.call(&"set_language", code)
		await _frames(4)
		await _set_scale_and_contrast(scale, false)
		await _open_settings()
		await _frames(4)
		var title: Label = _find("Title") as Label
		var face: Font = title.get_theme_font(&"font")
		var px: int = title.get_theme_font_size(&"font_size")
		var words: PackedStringArray = TranslationServer.translate(title.text).split(" ", false)
		var widest: float = 0.0
		var widest_up: float = 0.0
		for word: String in words:
			widest = maxf(widest, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
			widest_up = maxf(widest_up, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px + 1).x)
		_check(widest <= title.size.x + 0.5, "%s: the title's longest word fits its line (%.0f of %.0f px, %d px)" % [at, widest, title.size.x, px])
		_check(px >= UiStyle.MIN_TEXT_PX and (px >= UiStyle.text_px(22) or widest_up > title.size.x + 0.5),
			"%s: the title is under the heading step only as far as its word needs, never under %d px (%d px)" % [at, UiStyle.MIN_TEXT_PX, px])
		var broken: PackedStringArray = PackedStringArray()
		for name: String in TAB_NAMES:
			var tab: Button = _find(name) as Button
			var tab_face: Font = tab.get_theme_font(&"font")
			var tab_px: int = tab.get_theme_font_size(&"font_size")
			var room: float = tab.size.x - tab.get_theme_stylebox(&"normal").get_minimum_size().x
			for word: String in tab.text.split(" ", false):
				if tab_face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tab_px).x > room + 0.5:
					broken.append(word)
		_check(broken.is_empty(), "%s: every word of a tab fits its tab %s" % [at, str(broken)])
	_settings.call(&"set_language", &"en")
	await _frames(4)
	await _resize(PORTRAIT_FRAMES[0])
	I18n.clear_cache()
	await _set_scale_and_contrast(1.0, false)
	# The phone size of the row loop keeps whole controls too.
	await _resize(Vector2i(412, 795))
	await _open_settings()
	for i: int in TAB_NAMES.size():
		_screen().call(&"select_tab", i)
		await _frames(6)
		_check_row_controls("en 412x795 font 1.0 %s" % TAB_TITLES[i])
	await _resize(PORTRAIT_FRAMES[0])
	await _open_settings()


## Every visible button of the open tab page (row controls, options, toggles,
## flags, binding buttons) is a whole control: at least 44 px wide and high,
## no wider than the page, wide enough for its longest word (and an option's
## arrow; LayoutMeasurer.button_collapse()), wrapped only when it fills its
## row (at least half the page wide), and no taller than three lines of its
## text. One check per page; a miss prints each control.
func _check_row_controls(where: String) -> void:
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var bad: PackedStringArray = PackedStringArray()
	var count: int = 0
	for node: Node in scroll.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if not button.is_visible_in_tree() or button.get_parent() is ScrollBar:
			continue
		count += 1
		var why: PackedStringArray = PackedStringArray()
		if button.size.x < UiStyle.SIZE_TARGET - 0.5 or button.size.y < UiStyle.SIZE_TARGET - 0.5:
			why.append("under 44 px")
		if button.size.x > scroll.size.x + 0.5:
			why.append("wider than the page (%.0f)" % scroll.size.x)
		var lack: float = LayoutMeasurer.button_collapse(button)
		if lack > LayoutMeasurer.COLLAPSE_SLACK:
			why.append("%.0f px narrower than its longest word" % lack)
		var face: Font = button.get_theme_font(&"font")
		var px: int = button.get_theme_font_size(&"font_size")
		var style: StyleBox = button.get_theme_stylebox(&"normal")
		var text: String = TranslationServer.translate(button.text)
		if not text.is_empty() and face != null and style != null:
			var one_line: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + style.get_minimum_size().x
			if one_line > button.size.x + 1.0 and not button.clip_text and button.size.x < scroll.size.x * 0.5:
				why.append("wraps its text though it does not fill its row")
			var tall: float = maxf(UiStyle.SIZE_BUTTON_PRIMARY, 3.0 * face.get_height(px) + style.get_minimum_size().y) + 8.0
			if button.size.y > tall:
				why.append("taller than three lines (%.0f)" % tall)
		if not why.is_empty():
			bad.append("%s %s '%s': %s" % [button.name, str(button.size.round()), text.left(24), ", ".join(why)])
	for line: String in bad:
		print("        %s" % line)
	_check(count > 0 and bad.is_empty(), "%s: each of the %d buttons of the page is a whole control (%d not)" % [where, count, bad.size()])


## The row loop (accessibility_settings.gd _fit_row(), _row_side_failed):
## at 412x795, font scale 0.8, the Progress tab's Reset row fitted beside its
## text only while the page had no scroll bar, and going beside brought the
## scroll bar back: the rows sorted without end until the engine's message
## queue ran out (a crash in screens/shots.gd -- --size 412x795). The row
## must settle: the same arrangement over the last frames.
func _check_row_settles() -> void:
	await _resize(Vector2i(412, 795))
	await _set_scale_and_contrast(0.8, false)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(6)
	var box: BoxContainer = _find("ResetRow").find_child("RowBox", false, false) as BoxContainer if _find("ResetRow") != null else null
	_check(box != null, "412x795 font 0.8: the Progress tab has its Reset row")
	if box != null:
		var seen: Array = []
		for i: int in 8:
			await _frames(1)
			seen.append(box.vertical)
		_check(not seen.has(not seen[0]), "412x795 font 0.8: the Reset row settles, beside or under its text, and stays (%s)" % str(seen))
	# A settings or font change forgets the rows held under their text
	# (their widths were measured with the old font): a mark no row can
	# have (id -1) is gone after the font scale changes.
	(_screen().get(&"_row_side_failed") as Dictionary)[-1] = 9999.0
	await _set_scale_and_contrast(1.0, false)
	_check(not (_screen().get(&"_row_side_failed") as Dictionary).has(-1), "a font scale change forgets the rows held under their text")
	await _resize(PORTRAIT_FRAMES[0])
	await _open_settings()


## How many tab buttons each visual line of the tab bar holds, top to bottom.
func _tab_lines() -> Array:
	var rows: Dictionary = {}
	for name: String in TAB_NAMES:
		var button: Control = _find(name) as Control
		if button == null or not button.is_visible_in_tree():
			continue
		var y: int = roundi(button.get_global_rect().position.y)
		rows[y] = int(rows.get(y, 0)) + 1
	var keys: Array = rows.keys()
	keys.sort()
	var out: Array = []
	for y: int in keys:
		out.append(rows[y])
	return out


## Width the text of `label` needs on one line.
static func _text_width(label: Label) -> float:
	var face: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	if face == null:
		return 0.0
	return face.get_string_size(TranslationServer.translate(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## Every tab of the open settings screen at the current size and settings.
func _check_portrait_tabs(where: String, scale: float) -> void:
	var view: Rect2 = root.get_visible_rect()
	var margin: MarginContainer = _find("Margin") as MarginContainer
	_check(margin != null and margin.get_theme_constant(&"margin_left") == UiStyle.SPACE_4 and margin.get_theme_constant(&"margin_right") == UiStyle.SPACE_4,
		"%s: side margins 16" % where)
	var lines: Array = _tab_lines()
	_check(lines == [3, 3], "%s: the tab bar is two lines of three (%s)" % [where, str(lines)])
	# A tab wraps between words, never inside one.
	var broken: PackedStringArray = PackedStringArray()
	for name: String in TAB_NAMES:
		var tab: Button = _find(name) as Button
		var face: Font = tab.get_theme_font(&"font")
		var px: int = tab.get_theme_font_size(&"font_size")
		var room: float = tab.size.x - tab.get_theme_stylebox(&"normal").get_minimum_size().x
		for word: String in tab.text.split(" ", false):
			if face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > room + 0.5:
				broken.append(word)
	_check(broken.is_empty(), "%s: every word of a tab fits its tab %s" % [where, str(broken)])
	for i: int in TAB_NAMES.size():
		_screen().call(&"select_tab", i)
		await _frames(3)
		var at: String = "%s %s" % [where, TAB_TITLES[i]]
		var min_size: Vector2 = margin.get_combined_minimum_size()
		_check(min_size.x <= view.size.x + 0.5, "%s: the layout is no wider than the view (%.0f px)" % [at, min_size.x])
		if is_equal_approx(scale, 1.0):
			_check(min_size.y <= view.size.y + 0.5, "%s: no page scroll (the layout needs %.0f px of %.0f)" % [at, min_size.y, view.size.y])
			_check(_targets_ok(), "%s: every button is at least 44 px tall" % at)
		_check(_on_screen(_find("BackButton") as Control) and _on_screen(_find(TAB_NAMES[i]) as Control), "%s: Back and the tab are on screen" % at)
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "%s: the page does not scroll across" % at)
		var outside: PackedStringArray = PackedStringArray()
		var cut: PackedStringArray = PackedStringArray()
		for node: Node in _screen().find_children("*", "Control", true, false):
			var control: Control = node as Control
			if not control.is_visible_in_tree() or control is ScrollBar:
				continue
			var rect: Rect2 = control.get_global_rect()
			if rect.position.x < view.position.x - 0.5 or rect.end.x > view.end.x + 0.5:
				outside.append("%s %s" % [control.name, str(rect)])
			if control is Label:
				var label: Label = control as Label
				if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING \
						and _text_width(label) > label.size.x + 1.0:
					cut.append("%s (%.0f of %.0f px)" % [label.name, _text_width(label), label.size.x])
		_check(outside.is_empty(), "%s: nothing sticks out at the side %s" % [at, str(outside.slice(0, 4))])
		_check(cut.is_empty(), "%s: no text is cut %s" % [at, str(cut)])
		var page: Control = _find(PAGE_NAMES[i]) as Control
		var bad_rows: PackedStringArray = PackedStringArray()
		for node: Node in page.find_children("*Row*", "PanelContainer", false, false):
			var row: PanelContainer = node as PanelContainer
			if not row.is_visible_in_tree():
				continue
			var box: Container = row.get_child(0) as Container
			var texts: Control = box.get_child(0) as Control
			var widget: Control = box.get_child(1) as Control
			var stacked: bool = widget.get_global_rect().position.y >= texts.get_global_rect().end.y - 0.5
			if stacked and widget.size.x < box.size.x - 0.5:
				bad_rows.append("%s: control %.0f of %.0f px" % [row.name, widget.size.x, box.size.x])
			if not stacked and texts.size.x + widget.size.x > box.size.x + 0.5:
				bad_rows.append("%s: side by side %.0f + %.0f in %.0f px" % [row.name, texts.size.x, widget.size.x, box.size.x])
			if row.name == "AutoPulseTimerRow" and not stacked:
				bad_rows.append("AutoPulseTimerRow is not stacked")
		_check(bad_rows.is_empty(), "%s: a row that does not fit has its control under the text at full width %s" % [at, str(bad_rows)])


## Focus `from`, press `keycode` (a real key), expect `to`.
func _walk(from: String, keycode: Key, to: String, what: String) -> void:
	var start: Control = _find(from) as Control
	if start == null:
		_check(false, "%s (no %s)" % [what, from])
		return
	start.grab_focus()
	await _frames(2)
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
	await _frames(2)
	_check(_focus_name() == to, "%s (%s)" % [what, _focus_name()])


## The arrow keys on the two tab lines at 390x664, font scale 1.0.
func _check_portrait_walk(where: String) -> void:
	var rtl: bool = (_find("DisplayTab") as Control).is_layout_rtl()
	var forward: Key = KEY_LEFT if rtl else KEY_RIGHT
	var backward: Key = KEY_RIGHT if rtl else KEY_LEFT
	await _walk("DisplayTab", KEY_DOWN, "ScreenReaderTab", "%s: Down from Display reaches Screen reader on the second line" % where)
	await _walk("MotionTab", KEY_DOWN, "ControlsTab", "%s: Down from Motion & time reaches Controls" % where)
	await _walk("ProgressTab", KEY_UP, "SoundTab", "%s: Up from Progress reaches Sound" % where)
	await _walk("ScreenReaderTab", KEY_DOWN, "ScreenReaderToggle", "%s: Down from the second line enters the page" % where)
	await _walk("ScreenReaderToggle", KEY_UP, "ScreenReaderTab", "%s: Up from the first setting returns to the tab" % where)
	await _walk("SoundTab", KEY_UP, "BackButton", "%s: Up from the first line reaches Back" % where)
	await _walk("BackButton", KEY_DOWN, "SoundTab", "%s: Down from Back reaches the selected tab" % where)
	await _walk("DisplayTab", forward, "MotionTab", "%s: along the first line" % where)
	await _walk("SoundTab", forward, "SoundTab", "%s: the first line ends at Sound" % where)
	await _walk("ScreenReaderTab", backward, "ScreenReaderTab", "%s: the second line starts at Screen reader" % where)
	await _walk("ControlsTab", backward, "ScreenReaderTab", "%s: back along the second line" % where)


## The Language row upright (390x664, font scale 1.0): seven flags do not
## fit one row of 44 px targets, so they sit in two lines, four and three,
## and the arrow keys follow what is drawn.
func _check_portrait_flags(where: String) -> void:
	_screen().call(&"select_tab", &"display")
	await _frames(3)
	var row: Control = _find("LanguageRow") as Control
	var flags: Array[Control] = []
	for code: StringName in I18n.LANGUAGES:
		var flag: Control = _find("Flag_%s" % code) as Control
		if flag != null:
			flags.append(flag)
	_check(flags.size() == I18n.LANGUAGES.size() and flags.size() == 7, "%s: the Language row has seven flags (%d)" % [where, flags.size()])
	if row == null or flags.size() != 7:
		return
	var inside: bool = true
	var big: bool = true
	for flag: Control in flags:
		var rect: Rect2 = flag.get_global_rect()
		inside = inside and row.get_global_rect().grow(0.5).encloses(rect)
		big = big and rect.size.x >= 44.0 and rect.size.y >= 44.0
	_check(inside, "%s: every flag is inside the Language row" % where)
	_check(big, "%s: every flag is at least 44 x 44 px" % where)
	var view: Rect2 = root.get_visible_rect()
	_check(row.get_global_rect().end.x <= view.end.x + 0.5 and row.get_global_rect().position.x >= -0.5, "%s: the Language row fits across" % where)
	var first_y: float = flags[0].get_global_rect().position.y
	var second_y: float = flags[4].get_global_rect().position.y
	var lines_ok: bool = second_y >= flags[0].get_global_rect().end.y - 0.5
	for i: int in 7:
		lines_ok = lines_ok and is_equal_approx(flags[i].get_global_rect().position.y, first_y if i < 4 else second_y)
	_check(lines_ok, "%s: the flags are two lines, four and three" % where)
	for i: int in 3:
		_check(absf(flags[i].get_global_rect().get_center().x - flags[i + 4].get_global_rect().get_center().x) < 0.5,
			"%s: flag %d of the second line is under flag %d of the first" % [where, i + 1, i + 1])
	var rtl: bool = row.is_layout_rtl()
	_check((flags[1].get_global_rect().position.x < flags[0].get_global_rect().position.x) == rtl, "%s: a line runs the way the text does" % where)
	var forward: Key = KEY_LEFT if rtl else KEY_RIGHT
	var backward: Key = KEY_RIGHT if rtl else KEY_LEFT
	var names: Array[String] = []
	for flag: Control in flags:
		names.append(String(flag.name))
	await _walk(names[0], forward, names[1], "%s: along the first line of flags" % where)
	await _walk(names[3], forward, names[3], "%s: the first line of flags ends at its fourth" % where)
	await _walk(names[4], backward, names[4], "%s: the second line of flags starts at its first" % where)
	await _walk(names[6], backward, names[5], "%s: back along the second line of flags" % where)
	await _walk(names[6], forward, names[6], "%s: the second line of flags ends at its third" % where)
	await _walk(names[1], KEY_DOWN, names[5], "%s: Down reaches the flag drawn below" % where)
	await _walk(names[5], KEY_UP, names[1], "%s: Up reaches the flag drawn above" % where)
	await _walk(names[3], KEY_DOWN, names[6], "%s: Down from the fourth flag reaches the last flag of the second line" % where)
	(flags[2] as Control).grab_focus()
	await _frames(2)
	await _press_key(KEY_UP)
	_check(not names.has(_focus_name()) and _focus_name() != "(none)", "%s: Up from the first line of flags leaves the row (%s)" % [where, _focus_name()])
	(flags[5] as Control).grab_focus()
	await _frames(2)
	await _press_key(KEY_DOWN)
	_check(not names.has(_focus_name()) and _focus_name() != "(none)", "%s: Down from the second line of flags leaves the row (%s)" % [where, _focus_name()])
	# Tab passes all seven in reading order.
	var order_ok: bool = true
	for i: int in 6:
		order_ok = order_ok and flags[i].get_node_or_null(flags[i].focus_next) == flags[i + 1]
	_check(order_ok, "%s: Tab passes the seven flags in reading order" % where)


func _press_key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
	await _frames(2)


## The two questions on the Progress tab, stacked (390x664, font scale 1.0).
func _check_portrait_confirmations(where: String) -> void:
	PlayTelemetry.web_override = 1
	var telemetry: PlayTelemetry = _main.get_node_or_null("PlayTelemetry") as PlayTelemetry
	var recorder := TelemetryRecorder.new()
	telemetry.use_platform(recorder)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	for spec: Array in [["ResetButton", "CancelResetButton", "ConfirmResetButton", "ResetConfirm", "SharePlayDataOption"],
			["DeletePlayDataButton", "CancelDeleteButton", "ConfirmDeleteButton", "DeleteDataConfirm", "BackButton"]]:
		var owner: Button = _find(spec[0]) as Button
		owner.grab_focus()
		owner.emit_signal(&"pressed")
		await _frames(4)
		var cancel: Control = _find(spec[1]) as Control
		var confirm: Control = _find(spec[2]) as Control
		var panel: Control = _find(spec[3]) as Control
		var at: String = "%s %s" % [where, spec[3]]
		_check(_focus_name() == spec[1], "%s: the question opens with the focus on Cancel (%s)" % [at, _focus_name()])
		var stacked: bool = confirm.get_global_rect().end.y <= cancel.get_global_rect().position.y + 0.5
		_check(stacked, "%s: Confirm is above Cancel" % at)
		var full: bool = absf(confirm.size.x - cancel.size.x) < 0.5 and confirm.size.x >= (confirm.get_parent() as Control).size.x - 0.5
		_check(full, "%s: both buttons are the full width (%.0f, %.0f)" % [at, confirm.size.x, cancel.size.x])
		var view: Rect2 = root.get_visible_rect()
		_check(panel.get_global_rect().end.x <= view.end.x + 0.5 and panel.get_global_rect().position.x >= -0.5, "%s: the question fits across" % at)
		_check(_targets_ok(), "%s: its buttons are at least 44 px tall" % at)
		await _walk(spec[1], KEY_UP, spec[2], "%s: Up from Cancel reaches Confirm" % at)
		await _walk(spec[2], KEY_UP, spec[0], "%s: Up from Confirm reaches its button" % at)
		await _walk(spec[0], KEY_DOWN, spec[2], "%s: Down from the button reaches Confirm" % at)
		await _walk(spec[2], KEY_DOWN, spec[1], "%s: Down from Confirm reaches Cancel" % at)
		await _walk(spec[1], KEY_DOWN, spec[4], "%s: Down from Cancel leaves the question" % at)
		await _walk(spec[1], KEY_RIGHT, spec[2], "%s: Right from Cancel still reaches Confirm" % at)
		await _walk(spec[1], KEY_LEFT, spec[2], "%s: Left from Cancel still reaches Confirm" % at)
		(_find(spec[1]) as Control).grab_focus()
		await _tap(&"ui_cancel")
		_check(not panel.visible, "%s: Escape closes it" % at)
	_check(recorder.requests.is_empty(), "%s: nothing was sent" % where)
	PlayTelemetry.web_override = -1
	await _open_settings()


## SIDEWAYS, after give-way steps (ONE FULL ROW): the arrow links of the
## tab line read without pressing a key (a key would bring the key hints
## back and change the layout): Up from a tab reaches Back, Down enters the
## page, and where Back stands at the start of the tab line (header_scrolls)
## Left from the first tab reaches it (Right, right to left).
func _check_sideways_links(screen: Control, where: String) -> void:
	screen.call(&"select_tab", &"display")
	await _frames(8)
	var back: Control = _find("BackButton") as Control
	var first: Control = _find("DisplayTab") as Control
	var sound: Control = _find("SoundTab") as Control
	var steps: Array = screen.call(&"side_steps")
	var to: Callable = func(from: Control, path: NodePath) -> Node: return from.get_node_or_null(path) if not path.is_empty() else null
	_check(to.call(sound, sound.focus_neighbor_top) == back, "%s %s: Up from a tab reaches Back" % [where, str(steps)])
	_check(to.call(first, first.focus_neighbor_bottom) == _find("HighContrastToggle"), "%s: Down from the tab line enters the page" % where)
	if back.get_parent().name == "TabRow":
		var toward_back: NodePath = first.focus_neighbor_right if first.is_layout_rtl() else first.focus_neighbor_left
		_check(to.call(first, toward_back) == back, "%s: Back on the tab line, the first tab's side toward it reaches it" % where)


## SIDEWAYS: a small resize within the form (a browser toolbar, 568x270 ->
## 568x274) keeps the steps, the page's scroll and the focus.
func _check_sideways_resize(screen: Control, where: String) -> void:
	screen.call(&"select_tab", &"sound")
	await _frames(8)
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var steps: Array = screen.call(&"side_steps")
	var target: Control = _find("MusicVolumeSlider") as Control
	if target != null:
		target.grab_focus()
	await _frames(4)
	scroll.scroll_vertical = scroll.scroll_vertical + 40
	await _frames(2)
	var kept: int = scroll.scroll_vertical
	var focus: Control = root.gui_get_focus_owner()
	await _resize(Vector2i(568, 274))
	_check(screen.call(&"side_steps") == steps, "%s: a resize to 568x274 keeps the steps (%s, was %s)" % [where, str(screen.call(&"side_steps")), str(steps)])
	await _frames(10)
	_check(screen.call(&"side_steps") == steps and absi(scroll.scroll_vertical - kept) <= 1, "%s: ... and the scroll (%d, was %d)" % [where, scroll.scroll_vertical, kept])
	_check(root.gui_get_focus_owner() == focus, "%s: ... and the focus" % where)
	await _resize(Vector2i(568, 270))


## The settings screen on sideways phones (see the header).
func _test_sideways() -> void:
	print("\n--- sideways phones (spec 15.35) ---")
	await _set_scale_and_contrast(1.0, false)
	SidewaysMenus.begin_touch()
	var runs: Array[Array] = []
	for frame: Vector2i in SidewaysMenus.SIZES:
		for scale: float in SidewaysMenus.SCALES:
			runs.append([frame, scale, &"en"])
	for scale: float in SidewaysMenus.SCALES:
		runs.append([SidewaysMenus.HEBREW_SIZE, scale, &"he"])
	for run: Array in runs:
		var frame: Vector2i = run[0]
		var scale: float = run[1]
		var language: StringName = run[2]
		if StringName(_settings.get(&"language")) != language:
			_settings.call(&"set_language", language)
			await _frames(4)
		await _resize(frame)
		await _set_scale_and_contrast(scale, false)
		await _open_settings()
		await _frames(2)
		var view: Rect2 = root.get_visible_rect()
		var where: String = "sideways %dx%d (view %dx%d) font %.1f %s" % [frame.x, frame.y, int(view.size.x), int(view.size.y), scale, language]
		var lines: Array = _tab_lines()
		_check(lines == [5], "%s: the five shown tabs are one line (%s)" % [where, str(lines)])
		var screen: Control = _screen() as Control
		for tab: StringName in [&"display", &"motion", &"sound", &"screen_reader", &"progress"]:
			screen.call(&"select_tab", tab)
			await _frames(8)
			var shown: Array[Control] = [_find("BackButton") as Control, _find("Tabs") as Control, _find("Footer") as Control]
			var problems: PackedStringArray = SidewaysMenus.problems(screen, view, &"settings", "settings_%s" % tab, scale, shown, root.size, root.content_scale_size)
			_check(problems.is_empty(), "%s %s: fits the phone (%d problem(s))" % [where, tab, problems.size()])
			var rows: PackedStringArray = SidewaysMenus.row_problems(screen, &"settings")
			_check(rows.is_empty(), "%s %s: the page shows a full row (%s)" % [where, tab, "; ".join(rows)])
			for problem: String in problems.slice(0, 8):
				print("        %s" % problem)
		if scale == 2.0 and frame in [Vector2i(752, 290), Vector2i(568, 270)]:
			await _check_sideways_links(screen, where)
		if frame == Vector2i(568, 270) and scale == 2.0 and language == &"en":
			await _check_sideways_resize(screen, where)
		if frame == SidewaysMenus.HEBREW_SIZE and scale == 1.0 and language == &"en":
			screen.call(&"select_tab", &"display")
			await _frames(2)
			await _walk("DisplayTab", KEY_RIGHT, "MotionTab", "%s: Right along the tab line" % where)
			await _walk("SoundTab", KEY_UP, "BackButton", "%s: Up from the tab line reaches Back" % where)
			await _walk("DisplayTab", KEY_DOWN, "HighContrastToggle", "%s: Down from the tab line enters the page" % where)
			# The keys showed the key hints (KeyHints): a touch phone again.
			SidewaysMenus.begin_touch()
	if StringName(_settings.get(&"language")) != &"en":
		_settings.call(&"set_language", &"en")
		I18n.clear_cache()
		await _frames(4)
	await _set_scale_and_contrast(1.0, false)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	_check(UiStyle.form() == UiStyle.FORM_LANDSCAPE, "sideways: back to landscape at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _open_settings()
