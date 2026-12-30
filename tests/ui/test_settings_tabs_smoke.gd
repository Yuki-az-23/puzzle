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
##     THE TAB BAR IS ONE ROW FOR THE KEYS, as each tab's spoken help says
##     (_check_tab_row_keys(), at 390x664 with six tabs by real keys, and
##     with five, key hints hidden, by actions, so that no key brings the
##     Controls tab back; English and Hebrew): Right walks from the first
##     tab to the last across the end of the first drawn line and Left
##     back, each step moving the focus and opening that tab (Hebrew: the
##     two keys swapped, so Right is the tab drawn on the right); Right on
##     the last tab and Left on the first do what they do in the one-line
##     form, read at 1280x720 before the flip (_measure_one_line_ends());
##     Down, S and Tab from a tab of either line enter that tab's page at
##     its first row, Up from there returns to the tab, Up from a tab of
##     either line reaches Back and Down from Back the selected tab;
##     the Reset progress and Delete my play data questions stack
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
##     footer inside the window); the five shown tabs are one line, as high
##     on every tab, their names whole; at 844x390 font 1.0 Left/Right walk
##     the line, Down enters the page and Up reaches Back, and the six tabs
##     that those keys bring back are still one line (sideways the tabs
##     never stand in two). THE TWO ENDS OF THE TAB LINE STOP (everywhere
##     else they wrap; _test_tab_line_ends()): at 568x270, 752x290 and
##     844x390, font 1.0 and 2.0, English and Hebrew, with the five tabs of
##     a touch phone (actions) and the six after a key (real keys), by the
##     links and by presses: the key towards the end of the line on the last
##     tab leaves the focus and the page on it, the key towards the start on
##     the first tab reaches Back where Back stands on the tab line and else
##     leaves the focus there, and neither lands on the tab at the other
##     end. The head takes
##     one line of the window (audit #195): Back, the title and the tabs
##     beside each other from 667x325 on at font 1.0, the page under them
##     down to the window's edge while the status says nothing, so as many
##     whole rows show as SIDE_ROWS says (three at 752x290); a status line
##     that speaks is on the screen and leaves a full row. The two rows with
##     a long text (Share play data, Delete my play data) have one paragraph
##     per sentence, spoken as one text, under the title and its control
##     (every form)
##   - the Change button of every controls row names the arrow that really
##     goes to Add, in English and in Hebrew, where the row is mirrored
##     (_test_change_arrow(); -- --change-key runs it alone)
##   - the selected tab is not the weakest box of its row: in high contrast
##     its edge is heavier than the others' and as bright, its corners are cut
##     the same and it takes no more room (_test_tab_edge(); -- --tab-edge)
##   - sideways, every tab opened by a tap, by the focus of a key, when
##     Settings opens again and after a turn (_test_side_tabs(); -- --side-tabs
##     runs it alone): the same head every time, and a whole line at the top
##     of the page, also once a switch has shown the status line
##   - a finger (src/ui/finger_scroll.gd) at 390x664 and 752x290: a swipe
##     that starts on a row's text, a switch, an option or a slider moves the
##     page and changes nothing; a tap that trembles still turns the switch;
##     a move along a slider changes its value, a tap on it takes the value
##     of that place, Hebrew mirrored; a mouse drags the slider as before
##     (-- --finger runs this pass alone, and the next)
##   - the open list of every option at 402x679 and 752x290: each line at
##     least 44 px high, the text of the controls, the list inside the window
##   - where a page opens, on phones held both ways and at 1280x720 and
##     960x540, font scale 1.0 and 2.0: at its first row, and after a change
##     of language with the flag that has the focus in view (-- --opening)
## Any engine or script error logged on the way fails the run.
##
## The player's files are not touched: SaveManager and SettingsManager point
## at scratch files, and the settings changed in memory are put back.
##
## Exit code = number of failed checks (99 = the run hung).

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Haptics := preload("res://src/systems/haptics.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const SidewaysMenus := preload("res://tests/ui/sideways_menus.gd")
const Finger := preload("res://tests/ui/finger.gd")
const LayoutMeasurer := preload("res://screens/layout_measurer.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_settings_tabs_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_settings_tabs_settings.cfg"
const WATCHDOG_SEC: float = 240.0
const TAB_NAMES: PackedStringArray = ["DisplayTab", "MotionTab", "SoundTab", "ScreenReaderTab", "ControlsTab", "ProgressTab"]
const TAB_TITLES: PackedStringArray = ["Display", "Motion & time", "Sound", "Screen reader", "Controls", "Progress"]
const PAGE_NAMES: PackedStringArray = ["DisplaySection", "MotionSection", "SoundSection", "ScreenReaderSection", "ControlsSection", "ProgressSection"]
## SIDEWAYS: how many whole rows a page shows at least as it opens, at font
## scale 1.0 in English (Sound has three rows and Screen reader two in all).
const SIDE_ROWS: Dictionary[Vector2i, Dictionary] = {
	Vector2i(568, 270): {&"display": 2, &"motion": 2, &"sound": 3, &"screen_reader": 2},
	Vector2i(667, 325): {&"display": 4, &"motion": 3, &"sound": 3, &"screen_reader": 2},
	Vector2i(752, 290): {&"display": 3, &"motion": 3, &"sound": 3, &"screen_reader": 2},
	Vector2i(844, 390): {&"display": 5, &"motion": 4, &"sound": 3, &"screen_reader": 2},
	Vector2i(870, 350): {&"display": 4, &"motion": 4, &"sound": 3, &"screen_reader": 2},
}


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
## What the keys do at the two ends of the tab bar in the one-line form
## (_measure_one_line_ends(), 1280x720, six tabs, left to right): the tab that
## Left reaches from the first tab and the one that Right reaches from the
## last. The tab bar drawn in two lines must do the same.
var _one_line_before_first: String = ""
var _one_line_after_last: String = ""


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
		await _test_side_tabs()
	elif OS.get_cmdline_user_args().has("--side-tabs"):
		await _test_side_tabs()
	elif OS.get_cmdline_user_args().has("--change-key"):
		await _test_change_arrow()
	elif OS.get_cmdline_user_args().has("--tab-edge"):
		await _test_tab_edge()
	elif OS.get_cmdline_user_args().has("--finger"):
		await _test_finger()
		await _test_lists()
	elif OS.get_cmdline_user_args().has("--opening"):
		await _test_opening()
	elif OS.get_cmdline_user_args().has("--portrait"):
		await _test_portrait()
	else:
		await _test_structure()
		await _test_change_arrow()
		await _test_tab_edge()
		await _test_keyboard()
		await _test_vibration()
		await _test_graphics()
		await _test_show_all_controls()
		await _test_fit()
		await _test_hidden_focus_and_confirm()
		await _test_play_data()
		await _test_portrait()
		await _test_sideways()
		await _test_side_tabs()
		await _test_finger()
		await _test_lists()
		await _test_opening()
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


## "Show controls early" (simpler start): the row is on the Display tab, in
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
	_check(status_label != null and status_label.text == "Later controls shown early.", "turning it on is reported (%s)" % (status_label.text if status_label != null else "-"))
	await _tap(&"ui_accept")
	_check(not bool(_settings.get(&"show_all_controls")) and not toggle.button_pressed, "Confirm turns it off again")
	_check(status_label != null and status_label.text == "Controls follow the level.", "turning it off is reported (%s)" % (status_label.text if status_label != null else "-"))
	# It never brings Pulse (HudReveal: a data row, first on level 14), so the
	# help says what comes early and what does not.
	var show_all_help: Label = (_find("ShowAllControlsRow") as Node).find_child("RowHelp", true, false) as Label
	_check(show_all_help != null and show_all_help.text == "Shows Rewind and some others early, not Pulse.",
		"its help promises only what it brings (%s)" % (show_all_help.text if show_all_help != null else "-"))
	_check(toggle.accessibility_name.begins_with("Show controls early"), "it is named for screen readers (%s)" % toggle.accessibility_name)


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
	_check_long_row("SharePlayDataRow", "SharePlayDataOption", "off the web")
	_check_long_row("DeletePlayDataRow", "DeletePlayDataButton", "off the web")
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
	_check_long_row("SharePlayDataRow", "SharePlayDataOption", "on the web")
	_check_long_row("DeletePlayDataRow", "DeletePlayDataButton", "on the web")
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
	_check(status == "This browser has no record of play data sent under a number, so there is nothing it can delete. Sharing is still: Results only.",
		"nothing was ever sent under a number: the answer says so, and that sharing goes on (%s)" % status)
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
	status = (_find("StatusLabel") as Label).text
	_check(status.begins_with("Your play data was deleted. You have a new tester number.") and status.contains("Sharing is still: Results only."),
		"a confirmed delete of what was sent is reported (%s)" % status)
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
	_check(status == "The test server did not confirm the delete. The delete is tried again the next time you play.",
		"a delete that could not reach the server is reported, with what happens next (%s)" % status)
	_check(telemetry.deletes_pending().size() == owed.size(), "and it is still owed")
	var again_from: int = recorder.requests.size()
	telemetry.retry_deletes()
	for request: Array in recorder.requests.slice(again_from):
		recorder.on_done.call(int(request[0]), 204)
	_check(telemetry.deletes_pending().is_empty(), "until the server confirms")
	# A later manual delete reports once, with its own text. First one that
	# the server is reached for and refuses (503): it is owed, not lost.
	_settings.call(&"set_play_data_age_ok", true)
	await _open_settings()
	_screen().call(&"select_tab", &"progress")
	await _frames(2)
	again_from = recorder.requests.size()
	var number_before: String = _settings.call(&"get_tester_id")
	(_find("DeletePlayDataButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmDeleteButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	for request: Array in recorder.requests.slice(again_from):
		recorder.on_done.call(int(request[0]), 503)
	await _frames(2)
	status = (_find("StatusLabel") as Label).text
	_check(status == "The test server did not confirm the delete. You have a new tester number, and the delete is tried again the next time you play.",
		"a refused delete says what is true (%s)" % status)
	_check(String(_settings.call(&"get_tester_id")) != number_before and not telemetry.deletes_pending().is_empty(),
		"and it is: a new number, and the delete still owed")
	again_from = recorder.requests.size()
	(_find("DeletePlayDataButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmDeleteButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	for request: Array in recorder.requests.slice(again_from):
		recorder.on_done.call(int(request[0]), 204)
	await _frames(2)
	status = (_find("StatusLabel") as Label).text
	_check(status.begins_with("This browser has no record of play data sent under a number") and telemetry.deletes_pending().is_empty(),
		"a manual delete after it reports its own result: that number never sent anything (%s)" % status)
	# A browser with no tester number at all: no request, and no "was deleted".
	_settings.set(&"tester_id", "")
	again_from = recorder.requests.size()
	(_find("DeletePlayDataButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	(_find("ConfirmDeleteButton") as Button).emit_signal(&"pressed")
	await _frames(2)
	status = (_find("StatusLabel") as Label).text
	_check(recorder.requests.size() == again_from and status.begins_with("This browser has no record of play data sent under a number"),
		"with no number nothing is asked of the server and nothing is called deleted (%s)" % status)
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
	await _measure_one_line_ends()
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
					await _check_tabs_stay(where)
		await _set_scale_and_contrast(1.0, false)
		await _resize(PORTRAIT_FRAMES[0])
		await _check_tab_row_keys("%s 390x664" % language, true)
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
	await _resize(Vector2i(402, 679))
	await _check_tabs_stay("touch 402x679")
	await _resize(PORTRAIT_FRAMES[0])
	# The five tabs are one row for the keys too. Actions, not keys: a real
	# key would bring the Controls tab back (KeyHints).
	for language: StringName in [&"en", &"he"]:
		if language != &"en":
			_settings.call(&"set_language", language)
			await _frames(4)
		await _check_tab_row_keys("touch %s 390x664" % language, false)
		lines = _tab_lines()
		_check(lines == [3, 2], "touch %s 390x664: the walk pressed no key, the tabs are still five (%s)" % [language, str(lines)])
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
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


## Another tab moves nothing over the page: the tab buttons stand where they
## stood and the title keeps its type, however long the readout is ("03 / 05
## SOUND" once stood beside the title and lifted the buttons by 20 px under
## the finger; phone audit 2026-12-22).
func _check_tabs_stay(where: String) -> void:
	var places: Dictionary = {}
	for i: int in TAB_NAMES.size():
		if not bool(_screen().call(&"tab_shown", i)):
			continue
		_screen().call(&"select_tab", i)
		await _frames(3)
		var line: PackedStringArray = PackedStringArray([str((_find("Title") as Label).get_theme_font_size(&"font_size"))])
		for name: String in TAB_NAMES:
			var button: Control = _find(name) as Control
			if button != null and button.is_visible_in_tree():
				var at: Vector2 = button.get_global_rect().position
				line.append("%d,%d" % [roundi(at.x), roundi(at.y)])
		places[" ".join(line)] = TAB_TITLES[i]
	_check(places.size() == 1, "%s: the title and the tab buttons stay where they are on every tab %s" % [where, str(places) if places.size() > 1 else ""])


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
	# The tab bar stands still while the player goes along it: the readout
	# over it takes the same lines on every tab.
	var bar_tops: PackedInt32Array = PackedInt32Array()
	for i: int in TAB_NAMES.size():
		_screen().call(&"select_tab", i)
		await _frames(3)
		var at: String = "%s %s" % [where, TAB_TITLES[i]]
		bar_tops.append(roundi((_find("Tabs") as Control).get_global_rect().position.y))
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
	var still: bool = true
	for top: int in bar_tops:
		still = still and absi(top - bar_tops[0]) <= 1
	_check(still, "%s: the tab bar stands at one height on every tab %s" % [where, str(bar_tops)])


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


## The keys this test presses for an action when it presses real keys.
const ACTION_KEYS: Dictionary[StringName, Key] = {
	&"ui_left": KEY_LEFT, &"ui_right": KEY_RIGHT, &"ui_up": KEY_UP, &"ui_down": KEY_DOWN, &"ui_focus_next": KEY_TAB,
}


## One press of `action`: its real key, or (a touch phone, where a key would
## bring the key hints and the Controls tab back) the action alone.
func _key(action: StringName, real_keys: bool) -> void:
	if real_keys:
		await _press_key(ACTION_KEYS[action])
	else:
		await _tap(action)


## THE ONE-LINE FORM (the settings open at 1280x720, left to right, six tabs
## on one line): what Left does on the first tab and Right on the last. The
## tab bar drawn in two lines is held against it (_check_tab_row_keys()).
func _measure_one_line_ends() -> void:
	var lines: Array = _tab_lines()
	_check(lines == [6] and not (_find("DisplayTab") as Control).is_layout_rtl(), "the one-line form: six tabs on one line, left to right (%s)" % str(lines))
	(_find("DisplayTab") as Control).grab_focus()
	await _frames(2)
	await _tap(&"ui_left")
	_one_line_before_first = _focus_name()
	(_find("ProgressTab") as Control).grab_focus()
	await _frames(2)
	await _tap(&"ui_right")
	_one_line_after_last = _focus_name()
	_check(TAB_NAMES.has(_one_line_before_first) and TAB_NAMES.has(_one_line_after_last),
		"the one-line form: Left on the first tab reaches %s, Right on the last %s" % [_one_line_before_first, _one_line_after_last])


## THE TAB BAR IS ONE ROW FOR THE KEYS however it is drawn (upright: two
## lines), as every tab's spoken help says ("... move along the tabs. ... or
## Tab enters the page."). On the open settings, at the current size and
## language, with the tabs that are shown (six, or five while key hints are
## hidden): the next-tab key (Right; Left right to left, so that Right is
## always the tab drawn on the right) walks from the first tab to the last
## across the end of the first line, the other key walks back, and each step
## moves the focus and opens that tab; at the two ends they do what the
## one-line form does (_measure_one_line_ends()); Down and Tab (and S, with
## real keys) from a tab of either line enter its page at the first row, Up
## from there returns to the tab, Up from the tab reaches Back, Down from
## Back the selected tab.
func _check_tab_row_keys(where: String, real_keys: bool) -> void:
	var screen: Node = _screen()
	var shown: PackedInt32Array = PackedInt32Array()
	for i: int in TAB_NAMES.size():
		if bool(screen.call(&"tab_shown", i)):
			shown.append(i)
	var count: int = shown.size()
	var lines: Array = _tab_lines()
	if not _check(lines.size() == 2 and count >= 4, "%s: the %d tabs are drawn in two lines (%s)" % [where, count, str(lines)]):
		return
	var first_line: int = int(lines[0])
	var first: Control = _find(TAB_NAMES[shown[0]]) as Control
	var last: Control = _find(TAB_NAMES[shown[count - 1]]) as Control
	var rtl: bool = first.is_layout_rtl()
	var second_x: float = (_find(TAB_NAMES[shown[1]]) as Control).get_global_rect().position.x
	_check((second_x < first.get_global_rect().position.x) == rtl, "%s: a line of tabs runs the way the text does" % where)
	var forward: StringName = &"ui_left" if rtl else &"ui_right"
	var backward: StringName = &"ui_right" if rtl else &"ui_left"
	var words: Dictionary[StringName, String] = {&"ui_left": "Left", &"ui_right": "Right"}
	var keys: String = "%d tabs, %s" % [count, "keys" if real_keys else "actions"]

	# Forward, first to last, across the end of the first line.
	first.grab_focus()
	await _frames(2)
	for at: int in range(1, count):
		await _key(forward, real_keys)
		var want: int = shown[at]
		_check(_focus_name() == TAB_NAMES[want] and int(screen.call(&"current_tab_index")) == want,
			"%s (%s): %s from %s reaches %s%s and opens it (focus %s, tab %s)" % [where, keys, words[forward], TAB_TITLES[shown[at - 1]], TAB_TITLES[want],
			", the first of the second line" if at == first_line else "", _focus_name(), _tab()])
	await _key(forward, real_keys)
	_check(_focus_name() == _one_line_after_last and int(screen.call(&"current_tab_index")) == TAB_NAMES.find(_one_line_after_last),
		"%s (%s): %s on the last tab does what the one-line form does, reaches %s (focus %s, tab %s)" % [where, keys, words[forward], _one_line_after_last, _focus_name(), _tab()])

	# Backward, last to first.
	last.grab_focus()
	await _frames(2)
	for at: int in range(count - 2, -1, -1):
		await _key(backward, real_keys)
		var want: int = shown[at]
		_check(_focus_name() == TAB_NAMES[want] and int(screen.call(&"current_tab_index")) == want,
			"%s (%s): %s from %s reaches %s%s and opens it (focus %s, tab %s)" % [where, keys, words[backward], TAB_TITLES[shown[at + 1]], TAB_TITLES[want],
			", the last of the first line" if at == first_line - 1 else "", _focus_name(), _tab()])
	await _key(backward, real_keys)
	_check(_focus_name() == _one_line_before_first and int(screen.call(&"current_tab_index")) == TAB_NAMES.find(_one_line_before_first),
		"%s (%s): %s on the first tab does what the one-line form does, reaches %s (focus %s, tab %s)" % [where, keys, words[backward], _one_line_before_first, _focus_name(), _tab()])

	# Down, Tab and Up from every tab, of either line.
	for at: int in count:
		var index: int = shown[at]
		var line: String = "line %d" % (1 if at < first_line else 2)
		var tab: Control = _find(TAB_NAMES[index]) as Control
		var page: Control = _find(PAGE_NAMES[index]) as Control
		screen.call(&"select_tab", index)
		await _frames(2)
		screen.call(&"focus_default")
		await _frames(2)
		var row: Control = root.gui_get_focus_owner()
		if not _check(row != null and page.is_ancestor_of(row), "%s: the %s page has a first row (%s)" % [where, TAB_TITLES[index], _focus_name()]):
			continue
		var enters: Array[StringName] = [&"ui_down", &"ui_focus_next"]
		for action: StringName in enters:
			tab.grab_focus()
			await _frames(2)
			await _key(action, real_keys)
			_check(root.gui_get_focus_owner() == row and int(screen.call(&"current_tab_index")) == index,
				"%s (%s): %s from %s (%s) enters its page at the first row, %s (focus %s, tab %s)" % [where, keys, "Down" if action == &"ui_down" else "Tab",
				TAB_TITLES[index], line, row.name, _focus_name(), _tab()])
		if real_keys:
			tab.grab_focus()
			await _frames(2)
			await _press_key(KEY_S)
			_check(root.gui_get_focus_owner() == row, "%s (%s): S from %s (%s) enters its page at the first row (%s)" % [where, keys, TAB_TITLES[index], line, _focus_name()])
		row.grab_focus()
		await _frames(2)
		await _key(&"ui_up", real_keys)
		_check(_focus_name() == TAB_NAMES[index], "%s (%s): Up from the first row of %s returns to its tab (%s)" % [where, keys, TAB_TITLES[index], _focus_name()])
		await _key(&"ui_up", real_keys)
		_check(_focus_name() == "BackButton" and int(screen.call(&"current_tab_index")) == index,
			"%s (%s): Up from %s (%s) reaches Back (focus %s, tab %s)" % [where, keys, TAB_TITLES[index], line, _focus_name(), _tab()])
		await _key(&"ui_down", real_keys)
		_check(_focus_name() == TAB_NAMES[index], "%s (%s): Down from Back reaches the selected tab, %s (%s)" % [where, keys, TAB_TITLES[index], _focus_name()])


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


## A row with a long text (AccessibilitySettings._add_row(), `paragraphs`): a
## paragraph for each sentence, read out as one text, under the title and
## the control, so the control is on the screen with the title.
func _check_long_row(row_name: String, control_name: String, where: String) -> void:
	var row: Control = _find(row_name) as Control
	var control: Control = _find(control_name) as Control
	var title: Control = row.find_child("RowTitle", true, false) as Control if row != null else null
	var help: Label = row.find_child("RowHelp", true, false) as Label if row != null else null
	if not _check(control != null and title != null and help != null, "%s %s: the row, its title, text and control are there" % [row_name, where]):
		return
	_check(help.text.split("\n") == PlayDataConsent.paragraphs(help.text.replace("\n", " ")), "%s %s: one paragraph per sentence (%d)" % [row_name, where, help.text.count("\n") + 1])
	_check(not control.accessibility_description.contains("\n") and control.accessibility_description.contains(help.text.replace("\n", " ")),
		"%s %s: it is read out as one text" % [row_name, where])
	_check(control.get_global_rect().position.y <= title.get_global_rect().end.y + float(UiStyle.SPACE_4) and help.get_global_rect().position.y >= control.get_global_rect().end.y - 0.5,
		"%s %s: the control stands beside or right under the title, over the text (%.0f..%.0f, the title ends at %.0f)" %
		[row_name, where, control.get_global_rect().position.y, control.get_global_rect().end.y, title.get_global_rect().end.y])


## SIDEWAYS: the rows of the open page that are wholly on the screen now.
func _whole_rows(screen: Control) -> int:
	var see: Rect2 = (screen.find_child("Scroll", true, false) as Control).get_global_rect().grow(0.5)
	var whole: int = 0
	for page_name: String in PAGE_NAMES:
		var page: Control = screen.find_child(page_name, true, false) as Control
		if page == null or not page.is_visible_in_tree():
			continue
		for row: Node in page.get_children():
			if row is PanelContainer and (row as Control).visible and see.encloses((row as Control).get_global_rect()):
				whole += 1
	return whole


## SIDEWAYS, THE HEAD LINE (audit #195): Back and the tabs (at font scale
## 1.0 from 667x325 on the title too) stand beside each other on the first
## line of the window; nothing lies over its neighbour; the page under them
## reaches the window's edge.
func _check_head_line(screen: Control, frame: Vector2i, scale: float, view: Rect2, where: String) -> void:
	var form: StringName = screen.call(&"head_form")
	if scale == 1.0:
		_check(form == (&"tabs" if frame == Vector2i(568, 270) else &"title"), "%s: the head is one line (%s)" % [where, form])
	if form == &"two_lines":
		return
	var parts: Array[Control] = [_find("BackButton") as Control]
	if form == &"title":
		parts.append(_find("Title") as Control)
	for tab_name: String in TAB_NAMES:
		var tab: Control = _find(tab_name) as Control
		if tab != null and tab.is_visible_in_tree():
			parts.append(tab)
	parts.sort_custom(func(a: Control, b: Control) -> bool: return a.global_position.x < b.global_position.x)
	var apart: bool = true
	var level: bool = true
	for i: int in parts.size():
		var rect: Rect2 = parts[i].get_global_rect()
		level = level and absf(rect.get_center().y - parts[0].get_global_rect().get_center().y) <= 1.0
		apart = apart and view.grow(0.5).encloses(rect) and (i == 0 or parts[i - 1].get_global_rect().end.x <= rect.position.x + 0.5)
	_check(level and apart, "%s: Back%s and the tabs stand beside each other on it" % [where, ", the title" if form == &"title" else ""])
	var panel: Control = _find("PagePanel") as Control
	_check(not (_find("StatusLabel") as Control).is_visible_in_tree() and panel != null and panel.get_global_rect().end.y >= view.end.y - float(UiStyle.SPACE_2) - 0.5,
		"%s: the page reaches the window's edge while the status says nothing (%.0f of %.0f)" % [where, panel.get_global_rect().end.y if panel != null else 0.0, view.end.y])


## SIDEWAYS: a change is reported on the status line under the page: whole,
## on the screen, and the page still shows a full row.
func _check_side_status(screen: Control, view: Rect2, where: String) -> void:
	screen.call(&"select_tab", &"display")
	await _frames(8)
	var toggle: Button = _find("ShowAllControlsToggle") as Button
	if not _check(toggle != null, "%s: the Show all controls toggle is there" % where):
		return
	for turn: int in 2:
		toggle.button_pressed = not toggle.button_pressed
		await _frames(8)
	var status: Label = _find("StatusLabel") as Label
	_check(status.is_visible_in_tree() and not status.text.is_empty() and view.grow(0.5).encloses(status.get_global_rect())
		and status.get_visible_line_count() >= status.get_line_count(), "%s: the status line that speaks is on the screen (%s)" % [where, status.text])
	var rows: PackedStringArray = SidewaysMenus.row_problems(screen, &"settings")
	_check(rows.is_empty(), "%s: ... and the page still shows a full row (%s)" % [where, "; ".join(rows)])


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


## The sideways phones on whose tab line the two end keys are pressed
## (_test_tab_line_ends()), and the font scales.
const ENDS_FRAMES: Array[Vector2i] = [Vector2i(568, 270), Vector2i(752, 290), Vector2i(844, 390)]
const ENDS_SCALES: Array[float] = [1.0, 2.0]


## SIDEWAYS, THE TWO ENDS OF THE TAB LINE STOP. The tab bar is one row for
## the keys in every form, and everywhere but here its ends wrap (the last
## tab's forward key reaches the first tab). On a phone held sideways the
## tabs stand on one drawn line, mostly with Back at its start: a key at an
## end that jumped to the far end of the line would pass Back by and move the
## open page from the last tab to the first. So at ENDS_FRAMES, font scale
## 1.0 and 2.0, English and Hebrew, with the five tabs a touch phone shows
## (actions, so that no key brings the Controls tab back) and with the six
## after a real key has brought it back (real keys): _check_tab_line_ends().
## Both places of Back must have been met: on the tab line and over it.
func _test_tab_line_ends() -> void:
	print("\n--- sideways: the two ends of the tab line stop ---")
	var met: Dictionary[bool, int] = {true: 0, false: 0}
	for language: StringName in [&"en", &"he"]:
		if StringName(_settings.get(&"language")) != language:
			_settings.call(&"set_language", language)
			await _frames(4)
		for frame: Vector2i in ENDS_FRAMES:
			for scale: float in ENDS_SCALES:
				SidewaysMenus.begin_touch()
				await _resize(frame)
				await _set_scale_and_contrast(scale, false)
				await _open_settings()
				await _frames(8)
				var where: String = "sideways %dx%d font %.1f %s" % [frame.x, frame.y, scale, language]
				_check(UiStyle.form() == UiStyle.FORM_SIDEWAYS and (_find("DisplayTab") as Control).is_layout_rtl() == (language == &"he"),
					"%s: the sideways form, laid out %s" % [where, "right to left" if language == &"he" else "left to right"])
				var on_line: int = await _check_tab_line_ends("%s, five tabs" % where, 5, false)
				if on_line >= 0:
					met[on_line == 1] += 1
				# A real key brings the key hints back, and with them the
				# Controls tab: Down from the first tab only enters the page.
				(_find("DisplayTab") as Control).grab_focus()
				await _frames(2)
				await _press_key(KEY_DOWN)
				await _frames(8)
				on_line = await _check_tab_line_ends("%s, six tabs" % where, 6, true)
				if on_line >= 0:
					met[on_line == 1] += 1
	_check(met[true] > 0 and met[false] > 0, "sideways: the ends were pressed with Back on the tab line (%d time(s)) and with Back over it (%d)" % [met[true], met[false]])
	# The keys showed the key hints (KeyHints): a touch phone again.
	SidewaysMenus.begin_touch()


## The Change button says which key reaches Add, Clear and Reset: the key
## named is the one whose arrow link goes to Add, the other is not named, and
## the tooltip says the same.
func _test_change_arrow() -> void:
	print("\n--- controls: the arrow that Change names ---")
	for language: StringName in [&"en", &"he"]:
		_settings.call(&"set_language", language)
		await _frames(4)
		await _open_settings()
		_screen().call(&"select_tab", &"controls")
		await _frames(4)
		var bindings: KeyBindings = _settings.get(&"key_bindings")
		var rows: int = 0
		var wrong: PackedStringArray = PackedStringArray()
		for node: Node in _screen().find_children("Change_*", "Button", true, false):
			var change: Button = node as Button
			var add: Node = change.get_parent().get_child(change.get_index() + 1)
			rows += 1
			var reached: bool = false
			for pair: Array in [[&"ui_left", KeyBindings.MOVE_LEFT], [&"ui_right", KeyBindings.MOVE_RIGHT]]:
				var goes: bool = _arrow_link(change, pair[0]) == add
				reached = reached or goes
				if change.accessibility_description.contains(bindings.describe(pair[1])) != goes:
					wrong.append("%s: %s, but %s %s" % [change.name, change.accessibility_description, pair[0], "goes to Add" if goes else "does not"])
			if not reached or change.tooltip_text != change.accessibility_description:
				wrong.append("%s: no arrow reaches Add, or the tooltip differs" % change.name)
		_check(rows > 5 and wrong.is_empty(), "%s: every Change button names the arrow that reaches Add (%d rows, %d wrong: %s)" % [language, rows, wrong.size(), wrong[0] if not wrong.is_empty() else "none"])
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	_screen().call(&"select_tab", &"display")
	await _open_settings()


## The edge of the selected tab against its neighbours' (UiStyle.style_led_tab(),
## and sideways _style_tabs()), at 1280x720, 390x664 and 752x290 (touch), in
## high contrast. The drawn state is the box of "pressed" and "hover_pressed".
func _test_tab_edge() -> void:
	print("\n--- the selected tab's edge in high contrast ---")
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(390, 664), Vector2i(752, 290)]:
		if frame.y < 300:
			SidewaysMenus.begin_touch()
		await _resize(frame)
		await _set_scale_and_contrast(1.0, true)
		await _open_settings()
		var tab: Button = _find("DisplayTab") as Button
		var rest: ChamferStyleBox = tab.get_theme_stylebox(&"normal") as ChamferStyleBox
		for state: StringName in [&"pressed", &"hover_pressed"]:
			var lit: ChamferStyleBox = tab.get_theme_stylebox(state) as ChamferStyleBox
			var where: String = "%dx%d %s" % [frame.x, frame.y, state]
			_check(lit.border_width > rest.border_width, "%s: a heavier edge (%d px, the others %d)" % [where, lit.border_width, rest.border_width])
			_check(UiStyle.contrast_ratio(lit.border_color, Color.BLACK) >= UiStyle.contrast_ratio(rest.border_color, Color.BLACK) - 0.01,
				"%s: ... at least as bright (%s, the others %s)" % [where, lit.border_color.to_html(false), rest.border_color.to_html(false)])
			_check(is_equal_approx(lit.cut, rest.cut) and lit.get_minimum_size() == rest.get_minimum_size(),
				"%s: ... the same shape and size (cut %.1f, %.1f; %s, %s)" % [where, lit.cut, rest.cut, lit.get_minimum_size(), rest.get_minimum_size()])
	await _set_scale_and_contrast(1.0, false)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _open_settings()


## The sideways phones on which every tab is opened in every way
## (_test_side_tabs()), and the font scales.
const SIDE_TAB_FRAMES: Array[Vector2i] = [Vector2i(752, 290), Vector2i(844, 390), Vector2i(568, 270), Vector2i(667, 325)]
const SIDE_TAB_SCALES: Array[float] = [1.0, 1.5]
const SIDE_TABS: Array[StringName] = [&"display", &"motion", &"sound", &"screen_reader", &"progress"]


## SIDEWAYS, ONE HEAD AND A WHOLE LINE ON EVERY TAB: at SIDE_TAB_FRAMES, both
## looks, font scale 1.0 and 1.5, English and Hebrew, each of the five tabs is
## opened by a tap, by the focus of a key, when Settings opens again on it and
## (568x270) after a turn of the phone. In one window, look, font scale and
## language the head is the same every time (head_form(), side_steps(), Back,
## the tabs and the height of the head in the page); and the page's top is a
## whole line (_top_problem()).
##
## A TAP comes between two frames, and the next `process_frame` can come
## before the containers have sorted (it does where no physics step falls
## between them, so by chance on every screen): then the rows of a page shown
## for the first time are 136 px wide and over 1000 px high. The test sends
## that early signal itself, after a tap and after Settings opens again.
func _test_side_tabs() -> void:
	print("\n--- sideways: one head and a whole line on every tab ---")
	SidewaysMenus.begin_touch()
	for language: StringName in [&"en", &"he"]:
		_settings.call(&"set_language", language)
		await _frames(4)
		for frame: Vector2i in SIDE_TAB_FRAMES:
			for hc: bool in [false, true]:
				for scale: float in SIDE_TAB_SCALES:
					await _resize(frame)
					await _set_scale_and_contrast(scale, hc)
					var where: String = "sideways %dx%d font %.1f %s%s" % [frame.x, frame.y, scale, language, " high contrast" if hc else ""]
					var heads: Dictionary[String, String] = {}
					var cut: PackedStringArray = PackedStringArray()
					var ways: Array[String] = ["a tap", "a key", "opened again"]
					if frame == Vector2i(568, 270):
						ways.append("a turn")
					for way: String in ways:
						await _open_settings()
						_screen().call(&"select_tab", &"progress")
						await _open_settings()
						await _frames(16)
						for tab: StringName in SIDE_TABS:
							match way:
								"a tap":
									_screen().call(&"select_tab", tab)
									process_frame.emit()
								"a key":
									(_find(TAB_NAMES[_tab_index_of(tab)]) as Control).grab_focus()
								"opened again":
									_screen().call(&"select_tab", tab)
									root.get_node("GameEvents").emit_signal(&"navigate", &"settings", {})
									process_frame.emit()
								"a turn":
									_screen().call(&"select_tab", tab)
									await _resize(Vector2i(360, 640))
									await _resize(frame)
							await _frames(16)
							var at: String = "%s, %s" % [tab, way]
							if _tab() != tab or UiStyle.form() != UiStyle.FORM_SIDEWAYS:
								cut.append("%s: tab %s, form %s" % [at, _tab(), UiStyle.form()])
							heads[_side_head()] = at
							var problem: String = _top_problem()
							if not problem.is_empty():
								cut.append("%s: %s" % [at, problem])
					_check(heads.size() == 1, "%s: the head is the same on every tab however it is opened (%s)" % [where, str(heads)])
					_check(cut.is_empty(), "%s: every page opens with a whole line at its top (%s)" % [where, "; ".join(cut)])
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	await _test_side_status()
	await _set_scale_and_contrast(1.0, false)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## SIDEWAYS: a switch pressed on a page that has just enough room to open at
## its first row (Sound at 568x270) shows the status line under the page. The
## page stays where it was, with a whole line at its top.
func _test_side_status() -> void:
	await _resize(Vector2i(568, 270))
	for hc: bool in [false, true]:
		await _set_scale_and_contrast(1.0, hc)
		await _open_settings()
		_screen().call(&"select_tab", &"sound")
		await _frames(16)
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		var before: int = scroll.scroll_vertical
		var mute: BaseButton = _find("MuteToggle") as BaseButton
		mute.button_pressed = true
		await _frames(16)
		var said: Label = _screen().get(&"_status_label") as Label
		_check(before > 0 and said.is_visible_in_tree() and scroll.scroll_vertical == before and _top_problem().is_empty(),
			"sideways 568x270%s: the status line does not move the page (%d, then %d; %s)" % [" high contrast" if hc else "", before, scroll.scroll_vertical, _top_problem()])
		mute.button_pressed = false
		await _frames(4)


func _tab_index_of(tab: StringName) -> int:
	return [&"display", &"motion", &"sound", &"screen_reader", &"controls", &"progress"].find(tab)


## What the head of the open settings screen is, as one text.
func _side_head() -> String:
	var screen: Node = _screen()
	var line: String = "%s %s" % [screen.call(&"head_form"), str(screen.call(&"side_steps"))]
	for part: String in ["BackButton", "Tabs"]:
		line += " %s %s" % [part, (_find(part) as Control).get_global_rect()]
	var in_page: Control = _find("PageHead") as Control
	return line + (" in the page %.0f px" % in_page.size.y if in_page.visible else "")


## What is cut at the top of the open page ("" when nothing is): the title's
## line over the page ("PageHeadText") lies wholly in the page's view or
## wholly out of it, and the first row stands whole at or under its top.
func _top_problem() -> String:
	var view: Rect2 = (_find("Scroll") as Control).get_global_rect()
	var line: Control = _find("PageHeadText") as Control
	if line.is_visible_in_tree():
		var box: Rect2 = line.get_global_rect()
		if box.end.y > view.position.y + 0.5 and box.position.y < view.position.y - 0.5:
			return "the title's line %.0f to %.0f is cut by the page's top %.0f" % [box.position.y, box.end.y, view.position.y]
	for page_name: String in PAGE_NAMES:
		var page: Control = _find(page_name) as Control
		if page == null or not page.is_visible_in_tree():
			continue
		for row: Node in page.get_children():
			if row is PanelContainer and (row as Control).visible:
				var top: float = (row as Control).get_global_rect().position.y
				return "" if top >= view.position.y - 0.5 else "the first row starts at %.0f, over the page's top %.0f" % [top, view.position.y]
	return "no row"


## The control that `control`'s arrow link of `action` (ui_left / ui_right)
## names, or null where it names none.
func _arrow_link(control: Control, action: StringName) -> Node:
	var path: NodePath = control.focus_neighbor_left if action == &"ui_left" else control.focus_neighbor_right
	return control.get_node_or_null(path) if not path.is_empty() else null


## One open settings screen held sideways with `count` tabs shown (see
## _test_tab_line_ends()), by the links and by presses (`real_keys`: real key
## events, else actions):
##   - the key towards the end of the line (Right; Left right to left, where
##     the line is drawn mirrored) on the last shown tab leaves the focus and
##     the open page on it;
##   - the key towards the start on the first shown tab reaches Back where
##     Back stands on the tab line before that tab (told by where it is
##     drawn), else leaves the focus on the tab; the open page stays;
##   - neither lands on the tab at the other end.
## Returns 1 where Back stands on the tab line, 0 where it does not, -1 where
## the screen was not as expected and nothing was pressed.
func _check_tab_line_ends(where: String, count: int, real_keys: bool) -> int:
	var screen: Node = _screen()
	var shown: PackedInt32Array = PackedInt32Array()
	for i: int in TAB_NAMES.size():
		if bool(screen.call(&"tab_shown", i)):
			shown.append(i)
	var lines: Array = _tab_lines()
	if not _check(shown.size() == count and lines == [count] and (KeyHints.shared() as KeyHints).visible() == real_keys,
			"%s: %d tabs are shown, on one line (%d shown, lines %s)" % [where, count, shown.size(), str(lines)]):
		return -1
	var first_index: int = shown[0]
	var last_index: int = shown[count - 1]
	var first: Control = _find(TAB_NAMES[first_index]) as Control
	var last: Control = _find(TAB_NAMES[last_index]) as Control
	var back: Control = _find("BackButton") as Control
	var rtl: bool = first.is_layout_rtl()
	var to_end: StringName = &"ui_left" if rtl else &"ui_right"
	var to_start: StringName = &"ui_right" if rtl else &"ui_left"
	var words: Dictionary[StringName, String] = {&"ui_left": "Left", &"ui_right": "Right"}
	var keys: String = "keys" if real_keys else "actions"

	# The end of the line: the last tab, drawn furthest along it.
	last.grab_focus()
	await _frames(8)
	_check((last.get_global_rect().get_center().x < first.get_global_rect().get_center().x) == rtl,
		"%s: %s is the tab drawn at the %s end of the line" % [where, TAB_TITLES[last_index], "left" if rtl else "right"])
	var end_link: Node = _arrow_link(last, to_end)
	_check(end_link == last, "%s: the link of %s on the last tab, %s, names the tab itself (%s)" % [where, words[to_end], TAB_TITLES[last_index], end_link.name if end_link != null else "none"])
	await _key(to_end, real_keys)
	_check(root.gui_get_focus_owner() == last and int(screen.call(&"current_tab_index")) == last_index,
		"%s (%s): %s on the last tab, %s, leaves the focus and the page on it (focus %s, tab %s)" % [where, keys, words[to_end], TAB_TITLES[last_index], _focus_name(), _tab()])
	_check(root.gui_get_focus_owner() != first and int(screen.call(&"current_tab_index")) != first_index and end_link != first,
		"%s (%s): ... and never lands on the first tab, %s, at the other end" % [where, keys, TAB_TITLES[first_index]])

	# The start of the line: the first tab, and Back where it stands before it.
	first.grab_focus()
	await _frames(8)
	var back_box: Rect2 = back.get_global_rect()
	var first_box: Rect2 = first.get_global_rect()
	var on_line: bool = (back.is_visible_in_tree() and back_box.position.y < first_box.get_center().y and back_box.end.y > first_box.get_center().y
		and (back_box.get_center().x > first_box.get_center().x) == rtl)
	var want: Control = back if on_line else first
	var start_link: Node = _arrow_link(first, to_start)
	_check(start_link == want, "%s: Back stands %s; the link of %s on the first tab, %s, names %s (%s)" % [where, "on the tab line" if on_line else "over the tab line",
		words[to_start], TAB_TITLES[first_index], want.name, start_link.name if start_link != null else "none"])
	await _key(to_start, real_keys)
	_check(root.gui_get_focus_owner() == want and int(screen.call(&"current_tab_index")) == first_index,
		"%s (%s): %s on the first tab, %s, %s; the page stays (focus %s, tab %s)" % [where, keys, words[to_start], TAB_TITLES[first_index],
		"reaches Back on the tab line" if on_line else "leaves the focus on it", _focus_name(), _tab()])
	_check(root.gui_get_focus_owner() != last and int(screen.call(&"current_tab_index")) != last_index and start_link != last,
		"%s (%s): ... and never lands on the last tab, %s, at the other end" % [where, keys, TAB_TITLES[last_index]])
	return 1 if on_line else 0


## SIDEWAYS: a small resize within the form (a browser toolbar, 568x270 ->
## 568x274) keeps the steps, the page's scroll and the focus.
func _check_sideways_resize(screen: Control, where: String) -> void:
	screen.call(&"select_tab", &"sound")
	await _frames(8)
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var steps: Array = screen.call(&"side_steps")
	_check(not steps.is_empty(), "%s: takes give-way steps (%s)" % [where, str(steps)])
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


## A finger on the settings pages (see the header).
func _test_finger() -> void:
	print("\n--- a finger scrolls the page from anywhere ---")
	await _set_scale_and_contrast(1.0, false)
	SidewaysMenus.begin_touch()
	Finger.begin()
	for frame: Vector2i in [Vector2i(390, 664), Vector2i(752, 290)]:
		await _resize(frame)
		await _open_settings()
		var screen: Control = _screen() as Control
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		var where: String = "finger %dx%d" % [frame.x, frame.y]
		var stops: PackedStringArray = PackedStringArray()
		_stopping(scroll, stops)
		_check(stops.is_empty(), "%s: nothing in the pages keeps a finger to itself (%s)" % [where, ", ".join(stops)])
		# [tab, what the finger lands on, how the value is read]
		for spec: Array in [
				[&"display", "RowHelp", &""],
				[&"display", "HighContrastToggle", &"button_pressed"],
				[&"display", "FontScaleSlider", &"value"],
				[&"display", "ColorBlindOption", &"selected"],
				[&"motion", "GraphicsOption", &"selected"],
				[&"progress", "SharePlayDataOption", &"selected"]]:
			screen.call(&"select_tab", spec[0])
			await _frames(8)
			var target: Control = _shown_control(String(spec[1]))
			if not _check(target != null, "%s: %s is on the page" % [where, spec[1]]):
				continue
			# In the middle of the page, with room to move both ways.
			scroll.scroll_vertical += roundi(target.get_global_rect().get_center().y - scroll.get_global_rect().get_center().y)
			await _frames(3)
			var before: int = scroll.scroll_vertical
			var room: int = int(scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page)
			var up: bool = before < room - 40
			var from: Vector2 = target.get_global_rect().get_center()
			var value: Variant = target.get(spec[2]) if spec[2] != &"" else null
			Finger.swipe(root, from, from + Vector2(6.0, -60.0 if up else 60.0))
			await _frames(3)
			var moved: int = absi(scroll.scroll_vertical - before)
			_check(moved >= 30 and (value == null or target.get(spec[2]) == value) and _no_popup(target),
				"%s: a swipe on %s moves the page (%d px, of %d) and changes nothing" % [where, spec[1], moved, room])
			await _frames(20)
		screen.call(&"select_tab", &"display")
		await _frames(8)
		var toggle: Button = _find("ShowAllControlsToggle") as Button
		scroll.ensure_control_visible(toggle)
		await _frames(3)
		var was: bool = toggle.button_pressed
		await Finger.rest(root)
		Finger.tap(root, toggle.get_global_rect().get_center(), Vector2(4.0, 3.0))
		await _frames(4)
		_check(toggle.button_pressed != was, "%s: a tap that trembles 5 px turns the switch" % where)
		await _check_glide_stopped(screen, scroll, where)
		await _check_finger_slider(screen, where)
		await _check_cut_control(screen, scroll, where)
		await _check_double_tap_on_list(screen, scroll, where)
		await _check_wandering_tap(screen, scroll, where)
		await _check_focus_moves_no_row(screen, where)
	_settings.call(&"set_language", &"he")
	await _frames(4)
	await _open_settings()
	await _check_finger_slider(_screen() as Control, "finger 752x290 he")
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	Finger.end()
	await _set_scale_and_contrast(1.0, false)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _open_settings()


## A control cut off at the page's edge: a finger that lands on it moves the
## focus there and not the page (which jumped by up to 44 px and then ignored
## the swipe), the swipe moves the page by the finger's way, and a tap on the
## strip that shows works. The focus of a key still brings it in view.
func _check_cut_control(screen: Control, scroll: ScrollContainer, where: String) -> void:
	screen.call(&"select_tab", &"display")
	await _frames(8)
	var see: Rect2 = scroll.get_global_rect()
	for edge: String in ["lower", "upper"]:
		var toggle: Button = _find("ShowAllControlsToggle" if edge == "lower" else "HighContrastToggle") as Button
		# 14 px of the switch show.
		var rect: Rect2 = toggle.get_global_rect()
		scroll.scroll_vertical += roundi(rect.position.y - (see.end.y - 14.0)) if edge == "lower" else roundi(rect.end.y - (see.position.y + 14.0))
		await _frames(3)
		var strip: Rect2 = toggle.get_global_rect().intersection(see)
		if not _check(strip.size.y >= 8.0 and strip.size.y <= 20.0, "%s: a strip of the switch shows at the %s edge (%s)" % [where, edge, strip]):
			continue
		await Finger.rest(root)
		var from: int = scroll.scroll_vertical
		var at: Vector2 = strip.get_center()
		Finger.press(root, at, true)
		await _frames(3)
		_check(scroll.scroll_vertical == from, "%s: a finger on it leaves the page where it is (%d, %d)" % [where, from, scroll.scroll_vertical])
		var way: float = -30.0 if edge == "lower" else 30.0
		Finger.move(root, at, at + Vector2(0.0, way * 0.5))
		await _frames(1)
		Finger.move(root, at + Vector2(0.0, way * 0.5), at + Vector2(0.0, way))
		await _frames(2)
		var room: int = roundi(scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page)
		_check(absi(scroll.scroll_vertical - clampi(from - roundi(way), 0, room)) <= 1, "%s: a swipe of 30 px from it moves the page by 30 px (%d of %d)" % [where, scroll.scroll_vertical - from, room])
		Finger.press(root, at + Vector2(0.0, way), false)
		await _frames(20)
		scroll.scroll_vertical = from
		await _frames(2)
		await Finger.rest(root)
		var was: bool = toggle.button_pressed
		Finger.tap(root, toggle.get_global_rect().intersection(see).get_center(), Vector2(1.0, 2.0))
		await _frames(3)
		_check(toggle.button_pressed != was, "%s: a tap on the strip at the %s edge turns the switch" % [where, edge])
		(_find("BackButton") as Control).grab_focus()
		await _frames(2)
		scroll.scroll_vertical = from
		await _frames(2)
		toggle.grab_focus()
		await _frames(3)
		_check(see.grow(1.0).encloses(toggle.get_global_rect()), "%s: the focus of a key brings it in view (%s)" % [where, toggle.get_global_rect()])


## The second tap of a double tap on an option chooses no line of the list that
## has just opened under the finger. A tap a moment later does.
func _check_double_tap_on_list(screen: Control, scroll: ScrollContainer, where: String) -> void:
	for spec: Array in [[&"display", "ColorBlindOption"], [&"motion", "AutoPulseTimerOption"]]:
		screen.call(&"select_tab", spec[0])
		await _frames(8)
		var option: OptionButton = _shown_control(String(spec[1])) as OptionButton
		scroll.ensure_control_visible(option)
		await _frames(3)
		await Finger.rest(root)
		var before: int = option.selected
		var list: PopupMenu = option.get_popup()
		Finger.tap(root, option.get_global_rect().get_center())
		await _frames(2)
		if not _check(list.visible, "%s: a tap opens the list of %s" % [where, spec[1]]):
			continue
		# A line that is not the chosen one, wherever the list stands.
		var other: int = (before + 2) % option.item_count
		var line: Vector2 = Vector2(list.position) + _line_center(list, other)
		Finger.tap(root, line)
		await _frames(2)
		_check(option.selected == before and list.visible, "%s: the second tap of a double tap chooses nothing in %s (%d, %d)" % [where, spec[1], before, option.selected])
		await create_timer(FingerScroll.ListTouch.WAIT_SEC + 0.15).timeout
		Finger.tap(root, line)
		await _frames(2)
		_check(option.selected == other and not list.visible, "%s: a tap a moment later chooses the line (%d)" % [where, option.selected])
		# A key opens the list ready at once.
		option.grab_focus()
		option.show_popup()
		await _frames(1)
		_check(not list.is_item_disabled(0), "%s: opened by a key the list of %s answers at once" % [where, spec[1]])
		list.hide()
		await _frames(2)
		# So does the list a mouse opens: press, slide and let go.
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		option.gui_input.emit(press)
		option.show_popup()
		await _frames(1)
		_check(not list.is_item_disabled(0), "%s: and the one that a mouse has opened" % where)
		list.hide()
		await _frames(2)


## The middle of line `index` of an open list, in the list's own pixels.
func _line_center(list: PopupMenu, index: int) -> Vector2:
	var line: float = list.get_theme_font(&"font").get_height(list.get_theme_font_size(&"font_size")) + float(list.get_theme_constant(&"v_separation"))
	var top: float = (float(list.size.y) - line * float(list.item_count)) * 0.5
	return Vector2(float(list.size.x) * 0.5, top + line * (float(index) + 0.5))


## A tab whose rows all show has nothing to swipe: a finger that wanders while
## it is down still turns a switch.
func _check_wandering_tap(screen: Control, scroll: ScrollContainer, where: String) -> void:
	var tried: int = 0
	for spec: Array in [[&"sound", "MuteToggle"], [&"display", "HighContrastToggle"], [&"screen_reader", "AnnouncementTextToggle"]]:
		screen.call(&"select_tab", spec[0])
		await _frames(8)
		var toggle: Button = _shown_control(String(spec[1])) as Button
		if toggle == null or FingerScroll.can_move(scroll):
			continue
		tried += 1
		await Finger.rest(root)
		var was: bool = toggle.button_pressed
		var at: Vector2 = toggle.get_global_rect().get_center() - Vector2(0.0, 7.0)
		Finger.swipe(root, at, at + Vector2(1.0, 14.0), 4)
		await _frames(3)
		_check(toggle.button_pressed != was, "%s: a tap whose finger wanders 14 px turns %s on a page that shows whole" % [where, spec[1]])
	if where.contains("390x664"):
		_check(tried >= 1, "%s: a tab that shows whole was tried" % where)


## The ring round the row that has the focus takes no room: the rows stand
## where they stood when the focus goes to another row or leaves the page.
## A page opens with the focus on its first row, so its rows jumped by 4 px
## under the first finger that touched one of them.
func _check_focus_moves_no_row(screen: Control, where: String) -> void:
	for id: StringName in [&"sound", &"display", &"motion"]:
		screen.call(&"select_tab", id)
		await _frames(8)
		var shown: Array[PanelContainer] = []
		for row: PanelContainer in (screen.get(&"_rows") as Array[PanelContainer]):
			if row.is_visible_in_tree():
				shown.append(row)
		var stood: Array[Rect2] = []
		for at: int in range(-1, shown.size()):
			var control: Control = _find("BackButton") as Control
			if at >= 0:
				for part: Node in shown[at].find_children("*", "Control", true, false):
					if (part as Control).focus_mode == Control.FOCUS_ALL and (part as Control).is_visible_in_tree():
						control = part as Control
						break
			control.grab_focus(true)
			await _frames(3)
			var top: Vector2 = shown[0].global_position
			var now: Array[Rect2] = []
			for row: PanelContainer in shown:
				now.append(Rect2(row.global_position - top, row.size))
			if at < 0:
				stood = now
			_check(now == stood, "%s, %s: with the focus on %s the rows stand as before (first %s, was %s)" % [where, id, control.name, str(now.slice(0, 2)), str(stood.slice(0, 2))])


## A touch that stops a page that glides on after a swipe changes nothing: it
## turns no switch, moves no slider, opens no list. Each part is brought under
## the finger while the page glides.
func _check_glide_stopped(screen: Control, scroll: ScrollContainer, where: String) -> void:
	for spec: Array in [["HighContrastToggle", &"button_pressed"], ["FontScaleSlider", &"value"], ["ColorBlindOption", &"selected"]]:
		screen.call(&"select_tab", &"display")
		await _frames(6)
		scroll.scroll_vertical = 0
		await _frames(3)
		var see: Rect2 = scroll.get_global_rect()
		var middle: Vector2 = Vector2(see.position.x + 24.0, see.get_center().y)
		var far: float = minf(60.0, see.size.y * 0.35)
		await Finger.flick(root, middle + Vector2(0.0, far * 0.5), middle - Vector2(0.0, far * 0.5))
		await _frames(1)
		var target: Control = _shown_control(String(spec[0]))
		var before: Variant = target.get(spec[1])
		var glides: bool = FingerScroll.gliding(scroll)
		_check(glides, "%s: after a flick the page glides on" % where)
		var at: Rect2 = target.get_global_rect().intersection(see)
		if at.size.y < 6.0:
			continue
		Finger.tap(root, at.get_center())
		await _frames(4)
		_check(target.get(spec[1]) == before and _no_popup(target), "%s: a touch on %s that stops it changes nothing" % [where, spec[0]])
		var rest: int = scroll.scroll_vertical
		await _frames(6)
		_check(scroll.scroll_vertical == rest, "%s: and the page stands still" % where)


## The open list of every option (see the header).
func _test_lists() -> void:
	print("\n--- the options' lists ---")
	SidewaysMenus.begin_touch()
	for frame: Vector2i in [Vector2i(402, 679), Vector2i(752, 290)]:
		await _resize(frame)
		for font_scale: float in [1.0, 2.0]:
			await _set_scale_and_contrast(font_scale, false)
			await _open_settings()
			var where: String = "%dx%d font %.1f" % [frame.x, frame.y, font_scale]
			var seen: int = 0
			for spec: Array in [[&"display", "ColorBlindOption"], [&"motion", "GraphicsOption"], [&"motion", "AutoPulseTimerOption"], [&"motion", "VibrationOption"], [&"progress", "SharePlayDataOption"]]:
				_screen().call(&"select_tab", spec[0])
				await _frames(6)
				var option: OptionButton = _shown_control(String(spec[1])) as OptionButton
				if not _check(option != null, "%s: %s is on the page" % [where, spec[1]]):
					continue
				seen += 1
				(_find("Scroll") as ScrollContainer).ensure_control_visible(option)
				await _frames(2)
				var list: PopupMenu = option.get_popup()
				option.show_popup()
				await _frames(3)
				var line: float = list.get_theme_font(&"font").get_height(list.get_theme_font_size(&"font_size")) + float(list.get_theme_constant(&"v_separation"))
				_check(line >= float(UiStyle.SIZE_TARGET) - 0.5, "%s %s: a line of the list is %.0f px high" % [where, spec[1], line])
				_check(list.get_theme_font_size(&"font_size") == option.get_theme_font_size(&"font_size"), "%s %s: the list writes as the option does (%d px)" % [where, spec[1], list.get_theme_font_size(&"font_size")])
				var box: Rect2 = Rect2(Vector2(list.position), Vector2(list.size))
				_check(root.get_visible_rect().grow(1.0).encloses(box), "%s %s: the list is inside the window (%s)" % [where, spec[1], box])
				list.hide()
				await _frames(2)
			_check(seen == 5, "%s: five options" % where)
	await _set_scale_and_contrast(1.0, false)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _open_settings()


## Where a page opens: the focus is given before the rows have their width,
## and following it left the page in its middle on every upright phone.
func _test_opening() -> void:
	print("\n--- where a page opens ---")
	for touch: bool in [true, false]:
		if touch:
			SidewaysMenus.begin_touch()
		var frames: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(960, 540)]
		if touch:
			frames = [Vector2i(402, 679), Vector2i(360, 640), Vector2i(320, 460), Vector2i(752, 290), Vector2i(568, 270)]
		for frame: Vector2i in frames:
			await _resize(frame)
			# In high contrast and under reduced motion nothing on the screen
			# moves, and it must open like that all the same.
			for look: Array in [[1.0, ""], [2.0, ""], [1.0, "high contrast"], [2.0, "high contrast"], [1.0, "reduced motion"]]:
				_settings.call(&"set_reduced_motion", look[1] == "reduced motion")
				await _set_scale_and_contrast(look[0], look[1] == "high contrast")
				var where: String = "%dx%d font %.1f %s" % [frame.x, frame.y, look[0], look[1]]
				await _open_settings()
				_screen().call(&"select_tab", &"display")
				# Opened again: the screen remembers its tab.
				await _open_settings()
				await _frames(16)
				var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
				var top: int = int(_screen().call(&"page_top"))
				_check(scroll.scroll_vertical == top, "%s: Settings opens at its first row (scrolled %d, its top is %d)" % [where, scroll.scroll_vertical, top])
				_settings.call(&"set_language", &"nl")
				await _frames(20)
				scroll = _find("Scroll") as ScrollContainer
				var flag: Control = root.gui_get_focus_owner()
				_check(flag != null and _find("LanguagePicker") != null and _find("LanguagePicker").is_ancestor_of(flag) and scroll.get_global_rect().grow(1.0).encloses(flag.get_global_rect()),
					"%s: after a change of language its flag is in view (%s in %s)" % [where, flag.get_global_rect() if flag != null else Rect2(), scroll.get_global_rect()])
				_settings.call(&"set_language", &"en")
				await _frames(20)
		_settings.call(&"set_reduced_motion", false)
		if touch:
			await _set_scale_and_contrast(1.0, false)
			await _resize(Vector2i(1280, 720))
			SidewaysMenus.end_touch()
			UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _set_scale_and_contrast(1.0, false)
	await _resize(Vector2i(1280, 720))
	await _open_settings()


## A finger along the Music slider: the value follows it, once it has moved
## along; a tap takes the value of the place; the page stays.
func _check_finger_slider(screen: Control, where: String) -> void:
	screen.call(&"select_tab", &"sound")
	await _frames(8)
	var slider: HSlider = _find("MusicVolumeSlider") as HSlider
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	scroll.ensure_control_visible(slider)
	await Finger.rest(root)
	var rect: Rect2 = slider.get_global_rect()
	var rtl: bool = slider.is_layout_rtl()
	var at: Callable = func(share: float) -> Vector2: return Vector2(rect.position.x + rect.size.x * (1.0 - share if rtl else share), rect.get_center().y)
	Finger.tap(root, at.call(0.25), Vector2(2.0, 2.0))
	await _frames(2)
	_check(absf(slider.value - 25.0) <= 6.0, "%s: a tap a quarter along the slider gives %.0f" % [where, slider.value])
	var before: int = scroll.scroll_vertical
	Finger.swipe(root, at.call(0.25), at.call(0.8) + Vector2(0.0, 12.0))
	await _frames(2)
	_check(absf(slider.value - 80.0) <= 6.0 and scroll.scroll_vertical == before, "%s: a move along it to four fifths gives %.0f, the page stays" % [where, slider.value])
	_check((_find("StatusLabel") as Label).text.contains(I18n.t("Music volume %s.").get_slice("%s", 0).strip_edges()), "%s: ... and is reported (%s)" % [where, (_find("StatusLabel") as Label).text])


## The visible control `node_name` of the open page.
func _shown_control(node_name: String) -> Control:
	for node: Node in (_find("Pages") as Node).find_children(node_name, "Control", true, false):
		if (node as Control).is_visible_in_tree():
			return node as Control
	return null


## The controls under `node` that keep a press to themselves.
func _stopping(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is Control and (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP and not child is Slider:
			out.append(String(child.name))
		_stopping(child, out)


func _no_popup(control: Control) -> bool:
	return not control is OptionButton or not (control as OptionButton).get_popup().visible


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
		var line_heights: Dictionary[int, bool] = {}
		for tab: StringName in [&"display", &"motion", &"sound", &"screen_reader", &"progress"]:
			screen.call(&"select_tab", tab)
			await _frames(8)
			line_heights[roundi((_find("Tabs") as Control).size.y)] = true
			if scale == 1.0 and language == &"en" and (SIDE_ROWS[frame] as Dictionary).has(tab):
				_check(_whole_rows(screen) >= int(SIDE_ROWS[frame][tab]), "%s %s: %d whole rows show as the page opens (%d wanted)" % [where, tab, _whole_rows(screen), int(SIDE_ROWS[frame][tab])])
			var shown: Array[Control] = [_find("BackButton") as Control, _find("Tabs") as Control, _find("Footer") as Control]
			var problems: PackedStringArray = SidewaysMenus.problems(screen, view, &"settings", "settings_%s" % tab, scale, shown, root.size, root.content_scale_size)
			_check(problems.is_empty(), "%s %s: fits the phone (%d problem(s))" % [where, tab, problems.size()])
			var rows: PackedStringArray = SidewaysMenus.row_problems(screen, &"settings")
			_check(rows.is_empty(), "%s %s: the page shows a full row (%s)" % [where, tab, "; ".join(rows)])
			for problem: String in problems.slice(0, 8):
				print("        %s" % problem)
		_check(line_heights.size() == 1, "%s: the tab line is as high on every tab (%s)" % [where, str(line_heights.keys())])
		_check_head_line(screen, frame, scale, view, where)
		if frame == Vector2i(752, 290):
			_check_long_row("SharePlayDataRow", "SharePlayDataOption", where)
			await _check_side_status(screen, view, where)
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
			# Those keys brought the Controls tab back: six tabs, still one
			# line (sideways the tabs never stand in two).
			await _frames(4)
			lines = _tab_lines()
			_check(lines == [6], "%s: with the Controls tab back the six tabs are one line (%s)" % [where, str(lines)])
			# The keys showed the key hints (KeyHints): a touch phone again.
			SidewaysMenus.begin_touch()
	await _test_tab_line_ends()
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
