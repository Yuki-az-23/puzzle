extends SceneTree
## Headless smoke test of the result screen's tabs and fit (visual style spec
## 4.4 / 4.5, spec 15.11), through Main.
##
##   godot --headless --path . --script res://tests/ui/test_result_tabs_smoke.gd
##
## Checks: which tabs exist and which one opens (a failure with an analysis
## opens on "What happened", a 3-star win shows Summary only and no tab
## bar, a failure without an analysis keeps the generic reasons on its own
## tab); the tabs' screen-reader names ("..., tab 2 of 2, selected");
## Ctrl+Tab / Ctrl+Shift+Tab from anywhere; Left/Right on the tab bar and
## Down into the page; every button on screen, the panel inside the window
## and the page no wider than it (no page scroll) at font scale 1.0, at 2.0
## (failure on both tabs and a 2-star win, normal and high contrast). A
## 2-star win on level 5, which stars by pieces (the stored Kin plus one idle
## Kin), opens on Summary only: no What happened, no Retry with notes, the
## par line, no "point" on the screen or in its announcement (final review R2).
## Then all of it again on a 960x540 window (the compact layout, spec
## 15.16), where the buttons must also stay at least 44 px tall. A 2-star
## win whose missed pattern has no operators (a perfect turn, spec 15.17)
## shows the pattern block with the pattern pictogram and no strip, its name
## and points, a change that points to the perfect-turn mistake row instead of
## repeating it, an accessible name that starts "A pattern to try", and
## fits at both sizes and at font scale 2.0. Every other kind without
## operators is rendered once too (denser particles and fewer operators from
## the old Close Call board's spoilt plays (level 9 before spec 15.38), a near miss from a made-up analysis), and a
## failure whose pattern has no points (level 61 with its Tide moved early) shows no
## points line. No mistake row ever shares the pattern's pictogram, and no
## mistake row's advice is repeated in the pattern's accessible name.
## A lost try that scored more than the best win (the same play of level 61:
## 6,650 against the stored line's 6,450) writes its score alone, on either
## tab, and nothing announced names a best score; a lost try under the best
## win keeps both sentences (`-- --best` runs this pass alone).
## The result of a pieces level, which stands alone, on wide windows and
## landscape tablets: heading on one line and no scroll, at every text size and in
## every language (`-- --pieces` runs this pass alone).
## The cards (spec 15.11): every mistake card and the pattern block are closed
## by default (advice hidden, a cue that says how to open it, at least 44 px
## tall), a click opens one (the back face: the advice in the place of what
## happened, announced and in the
## accessible description), Confirm on the focused card closes and opens it,
## the other cards keep their state, the accessible name never holds the
## advice and the opening announcement reads no advice; with every card open
## the screen still fits, also at font scale 2.0 in both contrast modes; the
## face changes at once under reduced motion, and the
## page scrolls an opened card into view: its top edge is on the page and as
## much of it as the page can hold, at font scale 1.0 and at 2.0 (where a
## card is taller than the page: the perfect-turn win of the old Close Call board, Mistake1 clicked
## and the last card opened). A real mouse click (through Input, so the left
## button counts as pressed) on an unfocused card announces its name and then
## its advice, never the stale "Closed. Press ...".
## The flip (the screen's processing stopped, its step() driven by hand, no
## real waits): flip_scale() itself; is_card_open() true at the press while
## the front still shows; mid-flip the vertical scale is below 1 around the
## card's middle; a re-sort of the page and the new face's layout leave the
## scale alone; the back face has the same pictogram and title, the advice,
## "Hide what to try" and another panel shape; the flip ends at exactly
## scale 1 with the card's rectangle and the focus right; a second press
## before and after the edge, nine quick presses and one very long frame all
## end on the face asked for; the page does not scroll while a card turns
## and scrolls to it afterwards; reduced motion and a tab switch end a flip.
## The key hints: zero motion, jitter and keyboard scrolling under a resting
## pointer change nothing; real mouse motion (through Input) fades the
## Confirm keycap, the Ctrl+Tab hint and every focus ring over MOTION_FAST,
## with the focus owner, the screen-reader texts and every measured
## rectangle unchanged; the card under the pointer still shows what happened;
## a key brings them back at once and still moves the focus; a touch and a
## mouse button switch at once; reduced motion and high contrast.
## Flip details: at 144, 60, 30 and 20 frames a second the new face first
## shows exactly edge-on; a click on any part of a half-turned card's place
## reaches it; the focus leaving a turning card does not change its height
## before the edge or the end; closing the last card of a page scrolled to
## its end makes the page glide, not jump (font scale 2.0). A key held
## while the mouse moves, and a gamepad axis that rests past its deadzone
## and sends noise, never make the hints go back and forth (reduced motion
## on and off). A result screen opened after the mouse was used starts with
## the hints dissolved and the same layout (Main feeds InputMode.shared()).
## Portrait (spec 15.25): a flip from landscape keeps the open tab (both
## ways) and puts the focus on the main button; reload_params() carries the
## open tab and setup() honours it. Then at 390x664 the tab, card and flip
## tests run again, and at 390x664 and 360x560, font scale 1.0 and 2.0,
## English and Hebrew, a failure, a 2-star win, a 2-star win whose pattern
## has four operators (its strip above the text, inside its card and the
## view, tiles fitted to its width) and a 3-star win are stacked:
## the outcome on top and outside any scroll, the tabs under it (whole
## words, never cut), the page under them with room to scroll inside, the
## footer on screen with the main button full width and the others two per
## line at equal widths (a last one alone at full width), nothing past the
## view's sides, no page scroll; at 390x664 and font scale 1.0 the arrows
## walk the footer by line (Up/Down to the nearest button of the next line,
## Left/Right along a line, mirrored in Hebrew, Up from the main button into
## the page). Back at 1280x720 the screen is landscape again.
## Sideways phones (spec 15.35, amended 2026-12-03; a touch phone, so Main
## flips to the sideways form): at 568x270, 667x325, 752x290, 844x390 and
## 870x350, font scale 1.0 and 2.0, and in Hebrew at 844x390, a failure, a
## 2-star win and a 3-star win, each tab, are laid out at the phone's own
## size and pass tests/ui/sideways_menus.gd (the layout measurer finds
## nothing short (the outcome column may scroll inside itself), buttons
## 44 px, text 12 px, the footer, the main button and the tabs inside the
## window); the outcome stands beside the tabs and the footer is one line;
## at 844x390 font 1.0 Right from the main button reaches the next button
## of the line; a flip to 390x664 and back keeps What happened open.
## godot-aria (REPARENT in src/ui/aria_support.gd): with a stand-in for the
## addon that gives every Button, Range and Label one node as it enters the
## tree, each of them on a failure and on a win has exactly one, at 1280x720,
## 960x540, 390x664 and 360x560, also after a resize that arranges the
## footer again; so has each on the title, the level list and Settings
## (`-- --aria` runs this pass alone).
## Tab (KEYS, THE TAB RING; `-- --tab` runs this pass alone): with a stand-in
## for godot-aria's focus manager, which on the web lets the keyboard leave
## the game where its Tab order ends (FakeFocusExit), two laps of Tab and one
## of Shift+Tab over a won level that stars by pieces (1, played on the real
## board), a won score level (14) and a lost level with notes (12), at
## 1280x720, 390x664 and 752x290 (a touch phone held sideways), and the lost
## one in Hebrew: after every press a control has the focus, it is a button
## with an accessible name or it announced itself, both laps of Tab take the
## same stops and reach every control that takes the focus, Shift+Tab comes
## round, the screen opens on its main button, and every stop names both its
## Tab neighbours.
## Tab on the other screens (`-- --tab` too): with the same stand-in, now
## reading the addon's own switch as the addon does, and the game's
## AriaSupport node, which sets it on the web: on the first screen, the title
## (new and with a star), the level list, Settings and the board no press of
## Tab or Shift+Tab leaves the game, and without the switch the title does
## leave it (the fault). With the switch on the stand-in can count no exit, so
## on each of those screens with more than one stop the walk is also held
## against THE LAP RULES (lap_problems()): no press leaves the focus on the
## control it was on, Tab meets its first stop again within as many presses
## as it meets distinct stops, and Shift+Tab meets the same stops as Tab; a
## title whose Settings button names itself as its Tab neighbour breaks all
## three (the test of the rules themselves).
## A check also fails when the engine logs an error. Exit code = number of
## failed checks (max 100). Progress and settings go to scratch files; the
## player's files are never written.

const GameSession := preload("res://src/systems/game_session.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const MistakePictogram := preload("res://src/ui/mistake_pictogram.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const LevelComplete := preload("res://src/menus/level_complete.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const I18n := preload("res://src/systems/i18n.gd")
const HeldText := preload("res://src/ui/held_text.gd")
const Names := preload("res://src/systems/names.gd")
const Finger := preload("res://tests/ui/finger.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const SidewaysMenus := preload("res://tests/ui/sideways_menus.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_result_tabs_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_result_tabs_settings.cfg"
const WATCHDOG_SEC: float = 600.0
## The portrait sizes this test checks (spec 15.25).
const PORTRAIT_FRAMES: Array[Vector2i] = [Vector2i(390, 664), Vector2i(360, 560)]
const BUTTONS: Array[String] = ["NextButton", "RetryButton", "LevelSelectButton", "RetryMistakesButton"]
## What a 2-star win of level 5 with 2 pieces says under its stars.
const PIECES_TWO_STAR_LINES: PackedStringArray = ["You used 2 pieces. The best is 1.", "Win with 1 piece for the next star."]
## Phones held upright and sideways on which the pieces result and the first
## note of What happened are looked at (phone audit 2026-12-22, G5 and G6).
const PHONES_UP: Array[Vector2i] = [Vector2i(402, 679), Vector2i(360, 640), Vector2i(320, 460)]
const PHONES_SIDE: Array[Vector2i] = [Vector2i(752, 290), Vector2i(568, 270)]
## Windows that are no phone on which the whole Summary is looked at.
const WIDE_FRAMES: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1024, 600), Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(768, 1024)]
## The phone too small for a whole note under a win's stars, score and four
## buttons: there the note's title is whole.
const PHONE_LEAST: Vector2i = Vector2i(320, 460)
## Levels whose empty board gives the first notes that are looked at on those
## phones: an Observer that got none (12, 14), two of them (24, 45), chaos at
## Overlord (35, 57).
const FAILED_LEVELS: Array[int] = [14, 12, 24, 35, 45, 57]
## The most frames the fit of a phone screen may take (_check_fit_ends()).
const FIT_FRAMES_MOST: int = 40
## Levels won with one idle piece more, so with 2 stars: the first note is
## the idle piece (14) or the end bonus, two lines (51, 62).
const TWO_STAR_LEVELS: Array[int] = [14, 51, 62]


## The windows the Tab ring is walked on: landscape, upright, and a phone
## held sideways (on touch).
const TAB_RING_FRAMES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(390, 664), Vector2i(752, 290)]
const TAB_RING_SIDEWAYS: Vector2i = Vector2i(752, 290)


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


## Stands in for godot-aria's AccessibleNode on the web: the addon adds one
## to every Button, Range and Label as it enters the tree (aria_support.gd).
class FakeAriaModule:
	extends Node
	var label: String = ""

	func update_property(_prop_name: String, _prop_value: Variant) -> void:
		pass


## Stands in for godot-aria's focus manager on the web (the addon's
## focus_manager.gd and the _input() of godot_aria.gd, with the page's end
## left out; the addon does nothing on the desktop). The addon lets the
## keyboard leave the game where the game's Tab order ends, so that Tab can go
## on to the rest of the page. A control that takes the focus decides it:
## Tab is kept in the game when the control names its own neighbour
## (focus_next / focus_previous), or when its neighbour is not the other end
## of the list of all that takes the focus (`scene`'s shown FOCUS_ALL
## controls in tree order). A Tab that is not kept is swallowed and the focus
## given up: no control of the game has the focus then (`exits` counts
## these), and the next Tab starts again at the list's first control
## (Shift+Tab at its last). It is the root's first child, as the addon's
## autoload stands before Main: _input() reaches it after the screen's.
## `addon`: the node whose `application_mode` switch keeps every Tab in the
## game, as the addon's own does (godot_aria.gd: "Enforce focus trap").
class FakeFocusExit:
	extends Node
	var scene: Node = null
	var addon: Node = null
	var trap_next: bool = true
	var trap_prev: bool = true
	var exits: int = 0

	func _ready() -> void:
		get_viewport().gui_focus_changed.connect(_on_focus_changed)

	func focus_list() -> Array[Control]:
		var list: Array[Control] = []
		if scene != null and is_instance_valid(scene):
			_scan(scene, list)
		return list

	func _scan(node: Node, list: Array[Control]) -> void:
		for child: Node in node.get_children():
			var control: Control = child as Control
			if control != null and control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL:
				list.append(control)
			if child.get_child_count() > 0:
				_scan(child, list)

	func _on_focus_changed(control: Control) -> void:
		var list: Array[Control] = focus_list()
		if control == null or list.is_empty():
			trap_prev = control == null
			trap_next = control == null
			return
		trap_prev = not control.focus_previous.is_empty() or control.find_prev_valid_focus() != list[list.size() - 1]
		trap_next = not control.focus_next.is_empty() or control.find_next_valid_focus() != list[0]

	func _input(event: InputEvent) -> void:
		var view: Viewport = get_viewport()
		var forward: bool = false
		if event.is_action_pressed(&"ui_focus_prev", true):
			forward = false
		elif event.is_action_pressed(&"ui_focus_next", true):
			forward = true
		else:
			return
		if view.gui_get_focus_owner() == null:
			var list: Array[Control] = focus_list()
			if not list.is_empty():
				list[0 if forward else list.size() - 1].grab_focus()
			view.set_input_as_handled()
		elif not (addon != null and addon.get(&"application_mode") == true) and not (trap_next if forward else trap_prev):
			exits += 1
			view.set_input_as_handled()
			view.gui_release_focus()


var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
var _events: Node = null
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _main: Control = null
var _real_settings_path: String = ""
var _real_save_path: String = ""
var _done: bool = false
## True for the second pass, on a 960x540 window.
var _compact: bool = false
## The last text sent to GameEvents.announce.
var _announced: String = ""
## Every text sent to GameEvents.announce, in order (cleared by the checks).
var _announcements: PackedStringArray = PackedStringArray()
## What the last walk of _tab_laps() broke of THE LAP RULES (lap_problems()).
var _lap_faults: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	# This test taps faster than a person can.
	TapGuard.off = true
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	if _done:
		return
	_check(false, "the run finished within %d s" % int(WATCHDOG_SEC))
	_finish()


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	print("")
	print("=== result tabs smoke test ===")
	_events = root.get_node_or_null("GameEvents")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_events != null and _saves != null and _levels != null and _settings != null, "autoloads are in the tree")
	if _events == null or _saves == null or _levels == null or _settings == null:
		_finish()
		return
	_real_save_path = _saves.get("save_path")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	_saves.call("reset_progress")
	# No board here is about a first visit (spec 15.40: a tutorial opens on
	# a level's first visit): boards open with no tutorial over them.
	_saves.call("mark_all_tutorials_seen")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_settings.call("set_reduced_motion", true)
	_events.connect(&"announce", _on_announce)

	# The design size (headless windows start square).
	root.size = Vector2i(1280, 720)
	await _frames(2)
	_check(root.get_visible_rect().size == Vector2(1280, 720), "the window is 1280x720 (%s)" % str(root.get_visible_rect().size))
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_main = packed.instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	if OS.get_cmdline_user_args().has("--portrait"):
		# Only the upright pass (-- --portrait).
		await _test_portrait()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--sideways"):
		# Only the sideways pass (-- --sideways).
		await _test_sideways()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--phones"):
		# Only the phones of the 2026-12-22 audit (-- --phones).
		await _test_phones()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--finger"):
		# Only a finger on the cards (-- --finger).
		await _test_finger()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--wide"):
		# Only the whole Summary on wide windows and tablets (-- --wide).
		await _test_wide_summaries()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--pieces"):
		# Only a pieces level's result on wide windows (-- --pieces).
		await _test_pieces_wide()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--aria"):
		# Only the godot-aria pass (-- --aria).
		await _test_aria_one_node_each()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--tab"):
		# Only the Tab ring (-- --tab).
		await _test_tab_ring()
		await _test_tab_stays_in_the_game()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--best"):
		# Only a lost try that scored more than the best win (-- --best).
		await _test_lost_try_above_best()
		await _test_type_grows_back()
		await _test_large_type_landscape()
		_finish()
		return
	await _test_failure_with_analysis()
	await _test_cards()
	await _test_card_click_announcement()
	await _test_card_flip()
	await _test_pointer_mode()
	await _test_flip_details()
	await _test_steady_hints()
	await _test_entry_mode()
	await _test_failure_without_analysis()
	await _test_three_star_win()
	await _test_par_line()
	await _test_pieces_level()
	await _test_pattern_without_operators()
	await _test_other_pattern_kinds()
	await _test_lost_try_above_best()
	await _test_type_grows_back()
	await _test_large_font_and_contrast()

	# The compact layout (spec 15.16): the same screens on a 960x540 window.
	root.size = Vector2i(960, 540)
	await _frames(3)
	_check(root.get_visible_rect().size == Vector2(960, 540), "the view is 960x540 (%s)" % str(root.get_visible_rect().size))
	_compact = true
	await _test_failure_with_analysis()
	await _test_cards()
	await _test_card_click_announcement()
	await _test_card_flip()
	await _test_pointer_mode()
	await _test_flip_details()
	await _test_steady_hints()
	await _test_entry_mode()
	await _test_failure_without_analysis()
	await _test_three_star_win()
	await _test_par_line()
	await _test_pieces_level()
	await _test_pattern_without_operators()
	await _test_other_pattern_kinds()
	await _test_large_font_and_contrast()
	await _test_portrait()
	await _test_sideways()
	await _test_phones()
	await _test_finger()
	await _test_wide_summaries()
	await _test_pieces_wide()
	await _test_tab_ring()
	await _test_tab_stays_in_the_game()
	await _test_aria_one_node_each()
	_finish()


## A finger on the cards of What happened: a press that drags the page and
## comes back opens nothing, a swipe begun right after a tap is not cut off
## when the card has turned, a touch that stops a gliding page opens nothing,
## and a tap opens its card, also one of a finger that trembles.
func _test_finger() -> void:
	_section("a finger on the cards")
	_compact = false
	_settings.call(&"set_font_scale", 1.0)
	SidewaysMenus.begin_touch()
	Finger.begin()
	_settings.call(&"set_reduced_motion", false)
	await _resize(Vector2i(360, 560))
	await _navigate(&"level_complete", _params(_failed_session(35), true))
	await _frames(12)
	var screen: Control = _screen()
	screen.call(&"open_tab", &"mistakes")
	await _frames(6)
	var page: ScrollContainer = screen.call(&"_open_page")
	var cards: Array = _cards()
	var see: Rect2 = page.get_global_rect()
	var most: int = roundi(page.get_v_scroll_bar().max_value - page.get_v_scroll_bar().page)
	_check(most >= 60 and not cards.is_empty(), "the page of cards scrolls (%d px, %d cards)" % [most, cards.size()])
	var card: PanelContainer = cards[0]
	var from: Vector2 = Vector2(see.position.x + 60.0, minf(card.get_global_rect().get_center().y, see.end.y - 12.0))
	# (1) pulled up, thought better of, back where it began.
	Finger.press(root, from, true)
	var at: Vector2 = from
	for dy: float in [-10.0, -30.0, -50.0, -30.0, -10.0, 0.0]:
		await _frames(1)
		Finger.move(root, at, from + Vector2(0.0, dy))
		at = from + Vector2(0.0, dy)
	await _frames(1)
	Finger.press(root, at, false)
	await _frames(4)
	_check(not bool(screen.call(&"is_card_open", card)), "a drag that comes back opens no card")
	# A finger never lands quite still.
	for tremble: Vector2 in [Vector2(2.0, 2.0), Vector2(4.0, 3.0), Vector2(0.0, -7.0)]:
		await Finger.rest(root)
		var was: bool = bool(screen.call(&"is_card_open", card))
		Finger.tap(root, from, tremble)
		await _frames(1)
		_check(bool(screen.call(&"is_card_open", card)) != was, "a tap that trembles by %s turns its card" % tremble)
		screen.call(&"finish_flips")
		await _frames(2)
	if bool(screen.call(&"is_card_open", card)):
		screen.call(&"toggle_card", card)
		screen.call(&"finish_flips")
		await _frames(4)
	# (2) a swipe right after a tap, while the card turns.
	page.scroll_vertical = 0
	await Finger.rest(root)
	Finger.tap(root, from)
	await _frames(1)
	_check(bool(screen.call(&"is_card_open", card)), "a tap opens its card")
	var start: Vector2 = Vector2(see.position.x + see.size.x * 0.7, see.end.y - 10.0)
	Finger.press(root, start, true)
	at = start
	for i: int in 24:
		await _frames(1)
		var next: Vector2 = start - Vector2(0.0, minf(48.0, 4.0 * float(i + 1)))
		Finger.move(root, at, next)
		at = next
	_check(page.scroll_vertical >= 40, "a swipe begun while the card turns moves the page to its end (%d px of 48)" % page.scroll_vertical)
	await _frames(8)
	Finger.press(root, at, false)
	await _frames(10)
	# (3) a touch that stops the page.
	page.scroll_vertical = 0
	for each: PanelContainer in cards:
		if bool(screen.call(&"is_card_open", each)):
			screen.call(&"toggle_card", each)
	screen.call(&"finish_flips")
	await _frames(6)
	await Finger.flick(root, start, start - Vector2(0.0, 60.0))
	await _frames(1)
	_check(FingerScroll.gliding(page), "after a flick the page glides on")
	var under: PanelContainer = null
	var spot: Vector2 = Vector2.ZERO
	for each: PanelContainer in _cards():
		var part: Rect2 = each.get_global_rect().intersection(see)
		if part.size.y > 20.0 and bool(screen.call(&"card_has_advice", each)):
			under = each
			spot = part.get_center()
	_check(under != null, "a card with advice is on the page")
	if under != null:
		Finger.tap(root, spot)
		await _frames(4)
		_check(not bool(screen.call(&"is_card_open", under)), "a touch that stops the page opens no card")
		await Finger.rest(root)
		Finger.tap(root, under.get_global_rect().intersection(see).get_center())
		await _frames(2)
		_check(bool(screen.call(&"is_card_open", under)), "the next tap opens it")
	screen.call(&"finish_flips")
	Finger.end()
	_settings.call(&"set_reduced_motion", true)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title", {})


func _finish() -> void:
	if _done:
		return
	_done = true
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
		if not _real_save_path.is_empty():
			_saves.set("save_path", _real_save_path)
			_saves.call("load_from_disk")
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_checks += 1
	if _catcher.count > 0:
		_failures += 1
		print("  FAIL  no engine errors were logged (%d)" % _catcher.count)
		for message: String in _catcher.messages:
			print("          %s" % message)
	else:
		print("  ok    no engine errors were logged")
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

## `keep_mode` false: the screen opens as for a keyboard player, whatever
## input the test before it used (InputMode.shared(), fed by Main).
func _navigate(screen: StringName, params: Dictionary = {}, keep_mode: bool = false) -> void:
	if not keep_mode:
		(InputMode.shared() as InputMode).reset()
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


func _find(node_name: String) -> Node:
	var screen: Control = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _focus_name() -> String:
	var focused: Control = root.gui_get_focus_owner()
	return str(focused.name) if focused != null else "<none>"


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## Ctrl+Tab (Ctrl+Shift+Tab with `shift`) as a real key event.
func _ctrl_tab(shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.ctrl_pressed = true
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## A left click (press and release) in the middle of `control`.
func _click(control: Control) -> void:
	await _click_at(control.get_global_rect().get_center())


## A left click (press and release) at `at`.
func _click_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
	await _frames(3)


func _on_announce(text: String) -> void:
	_announced = text
	_announcements.append(text)


## A left click that goes through Input, as a real mouse does: while the
## button is down Input.is_mouse_button_pressed() is true.
func _real_click(control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(2)
	await _frames(2)


## The opened `card` starts on the page: its top edge is not above the page
## top and as much of it as the page can hold is shown.
func _check_card_top(card: Control, page: ScrollContainer, what: String) -> void:
	var top: float = card.get_global_rect().position.y - page.get_global_rect().position.y
	var shown: float = minf(card.size.y, page.size.y)
	_check(top >= -1.0 and top + shown <= page.size.y + 1.0,
			"%s (card top %.0f px from the page top, card %.0f px, page %.0f px, scroll %d)" % [what, top, card.size.y, page.size.y, page.scroll_vertical])


## Mistake1 clicked with the page at its top (or as near to it as lets the
## click reach the card), then the last card opened from
## there: each must start on the page, also when it is taller than the page.
func _check_opened_cards_start_on_the_page(where: String) -> void:
	var screen: Control = _screen()
	var page: ScrollContainer = _find("Scroll") as ScrollContainer
	var cards: Array = _cards()
	var first: Control = _find("Mistake1") as Control
	if screen == null or page == null or first == null or cards.is_empty():
		_check(false, "the cards to open exist %s" % where)
		return
	for card: Variant in cards:
		screen.call(&"set_card_open", card, false, false)
	page.scroll_vertical = 0
	await _frames(3)
	# Near its top: the middle of a card taller than the page is off the page.
	# On a short page the closed card starts below the page: bring its top
	# edge 60 px above the page's bottom first, so the click can reach it.
	var below: float = first.get_global_rect().position.y - (page.get_global_rect().end.y - 60.0)
	if below > 0.0:
		page.scroll_vertical = ceili(below)
		await _frames(3)
	var card_rect: Rect2 = first.get_global_rect()
	await _click_at(Vector2(card_rect.get_center().x, card_rect.position.y + 22.0))
	await _frames(4)
	if _screen() != screen:
		_check(false, "the click stays on the result screen %s" % where)
		return
	_check(bool(screen.call(&"is_card_open", first)), "the click opens Mistake1 %s" % where)
	_check_card_top(first, page, "the clicked card starts on the page %s" % where)
	var last: Control = cards[cards.size() - 1]
	if last != first:
		page.scroll_vertical = 0
		await _frames(2)
		screen.call(&"set_card_open", last, true, false)
		await _frames(5)
		_check_card_top(last, page, "the last card, opened from the page top, starts on the page %s" % where)


## A mouse click on a card that does not have the focus: one click gives the
## focus and opens the card, so the focus announcement must not describe the
## closed state.
func _test_card_click_announcement() -> void:
	_section("a mouse click on an unfocused card")
	await _navigate(&"level_complete", _params(_failed_session(1), true))
	await _frames(3)
	var screen: Control = _screen()
	var first: Control = _find("Mistake1") as Control
	var tip: Label = _advice_label(first) if first != null else null
	if screen == null or first == null or tip == null:
		_check(false, "the first mistake card with advice is shown")
		return
	_check(root.gui_get_focus_owner() != first and not bool(screen.call(&"is_card_open", first)), "the card starts unfocused and closed")
	_announcements.clear()
	await _real_click(first)
	_check(not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "the button is released again")
	_check(root.gui_get_focus_owner() == first and bool(screen.call(&"is_card_open", first)), "the click focuses and opens the card (focus %s)" % _focus_name())
	var stale: bool = false
	for text: String in _announcements:
		if text.contains("Closed."):
			stale = true
	_check(not stale, "nothing says 'Closed' about a card that is opening (%s)" % " | ".join(_announcements))
	_check(_announcements.size() == 2 and _announcements[0] == str(first.accessibility_name) and _announcements[1] == tip.text,
			"the click announces the card's name, then its advice (%s)" % " | ".join(_announcements))
	# The keyboard still hears the state: focus moved by a key reads name + description.
	(_find("RetryButton") as Control).grab_focus()
	await _frames(2)
	_announcements.clear()
	first.grab_focus()
	await _frames(2)
	_check(_announcements.size() == 1 and _announcements[0] == str(screen.call(&"card_spoken", first)) and _announcements[0].contains("Open. "),
			"focus without the mouse reads the name and the state (%s)" % " | ".join(_announcements))


## The box a card draws now (its "panel" override).
func _card_box(card: Control) -> ChamferStyleBox:
	return card.get_theme_stylebox(&"panel") as ChamferStyleBox


## Steps the result screen's own motion (its processing is stopped).
func _step(seconds: float) -> void:
	var screen: Control = _screen()
	if screen != null:
		screen.call(&"step", seconds)


## The card flip (spec 15.11), driven with step(): no real waits.
func _test_card_flip() -> void:
	_section("a card turns over")
	var where: String = " at 960x540" if _compact else ""
	var flip: float = LevelComplete.FLIP_SEC
	var edge: float = LevelComplete.FLIP_EDGE_SCALE
	var symmetric: bool = true
	var falling: bool = true
	for i: int in 50:
		var t: float = float(i) / 100.0
		if not is_equal_approx(LevelComplete.flip_scale(t), LevelComplete.flip_scale(1.0 - t)):
			symmetric = false
		if LevelComplete.flip_scale(t + 0.01) > LevelComplete.flip_scale(t) + 0.000001:
			falling = false
	_check(LevelComplete.flip_scale(0.0) == 1.0 and LevelComplete.flip_scale(1.0) == 1.0 and is_equal_approx(LevelComplete.flip_scale(0.5), edge) and edge > 0.0,
			"the flip's scale goes 1, the edge (%.2f, never 0), 1" % edge)
	_check(symmetric and falling, "it is the same at t and 1 - t and only shrinks in the first half")
	_check(is_equal_approx(flip, 2.0 * UiStyle.MOTION_FAST) and LevelComplete.flip_scale(0.05) > 0.95,
			"a flip takes two fast steps (%.2f s) and starts gently (%.3f after 5%%)" % [flip, LevelComplete.flip_scale(0.05)])

	await _navigate(&"level_complete", _params(_failed_session(1), true))
	await _frames(3)
	var screen: Control = _screen()
	var first: Control = _find("Mistake1") as Control
	var tip: Label = _advice_label(first) if first != null else null
	var cost: Label = first.find_child("Cost", true, false) as Label if first != null else null
	var head: Label = first.find_child("Head", true, false) as Label if first != null else null
	var icon: Control = first.find_child("Pictogram", true, false) as Control if first != null else null
	var page: ScrollContainer = _find("Scroll") as ScrollContainer
	if screen == null or first == null or tip == null or cost == null or head == null or icon == null or page == null:
		_check(false, "the first mistake card is shown")
		return
	_settings.call("set_reduced_motion", false)
	screen.set_process(false)
	first.grab_focus()
	await _frames(3)

	# The front face.
	var front: ChamferStyleBox = _card_box(first)
	var front_corners: int = front.corners
	var front_width: int = front.border_width
	_check(cost.is_visible_in_tree() and not tip.is_visible_in_tree() and head.is_visible_in_tree() and icon.is_visible_in_tree() and _cue_text(first).begins_with("Show what to try"),
			"the front face: pictogram, title, what it cost, 'Show what to try'%s" % where)
	_check(front.border_color.is_equal_approx(UiStyle.color(&"focus.ring")), "the focused card has the focus ring edge")
	var scroll_before: int = page.scroll_vertical
	var closed_rect: Rect2 = first.get_global_rect()

	# Asked: open at once for is_card_open(), the face still the front.
	screen.call(&"set_card_open", first, true, false)
	_check(bool(screen.call(&"is_card_open", first)) and not bool(screen.call(&"card_face_open", first)) and bool(screen.call(&"is_card_flipping", first)),
			"is_card_open() is true as soon as the card is asked to open; the front face still shows")
	_step(flip * 0.25)
	var quarter: float = first.scale.y
	_check(quarter < 1.0 and quarter > edge and first.scale.x == 1.0, "a quarter in, the card is flatter (scale y %.3f, x %.1f)" % [quarter, first.scale.x])
	_check(first.pivot_offset.is_equal_approx(first.size * 0.5), "it turns around its middle (pivot %s of %s)" % [str(first.pivot_offset), str(first.size)])
	_check(cost.is_visible_in_tree() and not tip.visible, "the front face still shows before the edge")
	# A re-sort (Container.fit_child_in_rect() sets the scale to 1) must not undo it.
	(first.get_parent() as Container).queue_sort()
	await _frames(3)
	_check(is_equal_approx(first.scale.y, quarter), "a re-sort of the page leaves the turning card as it is (scale y %.3f)" % first.scale.y)
	_check(page.scroll_vertical == scroll_before, "the page does not move while the card turns (scroll %d, was %d)" % [page.scroll_vertical, scroll_before])

	# Past the edge: the back face.
	_step(flip * 0.3)
	_check(bool(screen.call(&"card_face_open", first)) and tip.visible and not cost.is_visible_in_tree() and head.visible and icon.visible and first.scale.y < 1.0,
			"past the edge the back face shows: the same pictogram and title, the advice in place of what it cost (scale y %.3f)" % first.scale.y)
	var past_edge: float = first.scale.y
	await _frames(3)
	_check(is_equal_approx(first.scale.y, past_edge) and first.pivot_offset.is_equal_approx(first.size * 0.5),
			"the new face's layout leaves the scale alone and the pivot follows the size (scale y %.3f, pivot %s of %s)" % [first.scale.y, str(first.pivot_offset), str(first.size)])
	_check(_cue_text(first).begins_with("Hide what to try"), "the back face says 'Hide what to try' ('%s')" % _cue_text(first))
	_check(page.scroll_vertical == scroll_before, "the page has not jumped at the edge (scroll %d, was %d)" % [page.scroll_vertical, scroll_before])
	_step(flip * 0.5)
	_check(first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first)), "the flip ends at exactly scale 1 (%s)" % str(first.scale))
	await _frames(3)
	var back: ChamferStyleBox = _card_box(first)
	_check(back.corners != front_corners and back.border_width >= front_width and back.cut > front.cut,
			"the back face has another shape, not only another colour (corners %d, front %d; cut %.0f, front %.0f)" % [back.corners, front_corners, back.cut, front.cut])
	_check(back.border_color.is_equal_approx(UiStyle.color(&"focus.ring")), "the back face keeps the focus ring edge")
	_check(is_equal_approx(back.get_margin(SIDE_TOP), front.get_margin(SIDE_TOP)) and is_equal_approx(back.get_margin(SIDE_LEFT), front.get_margin(SIDE_LEFT)),
			"both faces have the same padding")
	var open_rect: Rect2 = first.get_global_rect()
	_check(open_rect.size.is_equal_approx(first.size) and is_equal_approx(open_rect.position.x, closed_rect.position.x) and first.size.y >= 43.5,
			"after the flip the card's rectangle on screen is its own size again (%s)" % str(open_rect))
	_check(root.gui_get_focus_owner() == first, "the focus is still on the card (got %s)" % _focus_name())

	# A second press before the edge: the card turns back, nothing jumps.
	screen.call(&"set_card_open", first, false, false)
	_step(flip * 0.3)
	var before_press: float = first.scale.y
	screen.call(&"toggle_card", first)
	_check(bool(screen.call(&"is_card_open", first)) and is_equal_approx(first.scale.y, before_press) and bool(screen.call(&"card_face_open", first)),
			"a second press before the edge keeps the scale (%.3f) and the face that shows" % first.scale.y)
	_step(flip * 0.2)
	_check(first.scale.y > before_press and bool(screen.call(&"is_card_flipping", first)), "the card opens again from where it was (scale y %.3f)" % first.scale.y)
	_step(flip * 0.2)
	_check(first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first)) and bool(screen.call(&"card_face_open", first)) and tip.visible,
			"and ends open at scale 1 with the back face")
	# A second press past the edge: back over the edge to the face asked for.
	screen.call(&"set_card_open", first, false, false)
	_step(flip * 0.7)
	_check(not bool(screen.call(&"card_face_open", first)) and is_equal_approx(first.scale.y, edge),
			"the frame that passes the middle shows the front face edge-on (scale y %.3f)" % first.scale.y)
	_step(flip * 0.1)
	_check(not bool(screen.call(&"card_face_open", first)) and first.scale.y > edge, "past the edge the front face shows (scale y %.3f)" % first.scale.y)
	before_press = first.scale.y
	screen.call(&"toggle_card", first)
	_check(is_equal_approx(first.scale.y, before_press) and not bool(screen.call(&"card_face_open", first)), "a second press past the edge keeps the scale (%.3f)" % first.scale.y)
	_step(flip * 0.1)
	_check(first.scale.y < before_press, "the card closes to the edge again (scale y %.3f)" % first.scale.y)
	_step(flip * 0.3)
	_check(bool(screen.call(&"card_face_open", first)) and is_equal_approx(first.scale.y, edge), "and turns to the back face at the edge (scale y %.3f)" % first.scale.y)
	_step(flip * 0.6)
	_check(first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first)) and bool(screen.call(&"card_face_open", first)) and bool(screen.call(&"is_card_open", first)),
			"a double press ends consistent: open, back face, scale 1")
	# Many presses, at any moment: never stuck.
	var stuck: bool = false
	for i: int in 9:
		screen.call(&"toggle_card", first)
		_step(flip * 0.13 * float(i % 4))
		if first.scale.y < edge - 0.0001 or first.scale.y > 1.0:
			stuck = true
	_step(flip * 1.1)
	await _frames(2)
	_check(not stuck and first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first))
			and bool(screen.call(&"card_face_open", first)) == bool(screen.call(&"is_card_open", first)) and tip.visible == bool(screen.call(&"is_card_open", first)),
			"nine quick presses end with the face that was asked for at scale 1 (open %s)" % str(screen.call(&"is_card_open", first)))
	# One very long frame ends a flip cleanly.
	screen.call(&"toggle_card", first)
	_step(5.0)
	_check(first.scale == Vector2.ONE and bool(screen.call(&"card_face_open", first)) == bool(screen.call(&"is_card_open", first)), "one long frame ends the flip")

	# A real click turns the card too, and the turned card still takes clicks
	# where it is drawn.
	screen.call(&"set_card_open", first, false, false)
	_step(flip * 1.1)
	await _frames(3)
	await _click(first)
	_check(bool(screen.call(&"is_card_open", first)) and bool(screen.call(&"is_card_flipping", first)), "a click starts the flip")
	_step(flip * 1.1)
	await _frames(3)
	await _click_at(first.get_global_rect().position + Vector2(first.size.x * 0.5, 6.0))
	_check(not bool(screen.call(&"is_card_open", first)), "after the flip a click near the card's top edge still reaches it")
	_step(flip * 1.1)
	await _frames(2)

	# The page scrolls to an opened card once it has turned, not while.
	var cards: Array = _cards()
	var last: Control = cards[cards.size() - 1]
	for card: Variant in cards:
		screen.call(&"set_card_open", card, false, false)
	_step(flip * 1.1)
	page.scroll_vertical = 0
	await _frames(3)
	screen.call(&"set_card_open", last, true, false)
	for i: int in 4:
		_step(flip * 0.2)
		await _frames(1)
	_check(page.scroll_vertical == 0 and bool(screen.call(&"is_card_flipping", last)), "the page waits while the card turns (scroll %d)" % page.scroll_vertical)
	for i: int in 6:
		_step(flip * 0.2)
		await _frames(1)
	_check(last.scale == Vector2.ONE, "the last card has turned")
	_check_card_top(last, page, "the page scrolls to the turned card%s" % where)

	# Turning motion off, or closing the tab, ends a flip at once.
	screen.call(&"set_card_open", first, true, false)
	_step(flip * 0.25)
	_check(first.scale.y < 1.0, "a flip is running")
	_settings.call("set_reduced_motion", true)
	_check(first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first)) and bool(screen.call(&"card_face_open", first)),
			"turning reduced motion on ends the flip at once, on the face asked for")
	screen.call(&"set_card_open", first, false, false)
	_check(first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first)) and not bool(screen.call(&"card_face_open", first)) and not tip.visible,
			"under reduced motion the face changes at once with no motion")
	_settings.call("set_reduced_motion", false)
	screen.call(&"set_card_open", first, true, false)
	_step(flip * 0.25)
	screen.call(&"open_tab", &"summary")
	_check(first.scale == Vector2.ONE and not bool(screen.call(&"is_card_flipping", first)) and bool(screen.call(&"card_face_open", first)), "closing the tab ends the flip")
	screen.call(&"open_tab", &"mistakes")
	screen.set_process(true)
	_settings.call("set_reduced_motion", true)
	await _frames(3)
	_check_fits("after the flips")


func _mouse_motion(relative: Vector2, at: Vector2, through_input: bool = false) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = relative
	event.position = at
	event.global_position = at
	if through_input:
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		root.push_input(event)


## A real key event (press, then release) for `keycode`.
func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event)
	await _frames(2)


## Sizes and places that must not change with the key hints.
func _hint_layout() -> Array:
	var out: Array = []
	for card: Variant in _cards():
		out.append((card as Control).get_global_rect())
		var cue: Control = (card as Control).find_child("Cue", true, false) as Control
		if cue != null:
			out.append(cue.get_global_rect())
			out.append((cue.find_child("CueText", true, false) as Control).get_global_rect())
	var bar: Control = _find("Tabs") as Control
	if bar != null:
		out.append(bar.get_global_rect())
		for child: Node in bar.get_children():
			if child is Control and (child as Control).visible:
				out.append((child as Control).get_global_rect())
	for button_name: String in BUTTONS:
		var button: Control = _find(button_name) as Control
		if button != null and button.is_visible_in_tree():
			out.append(button.get_global_rect())
	return out


## The alpha of the focus ring that `button` would draw.
func _ring_alpha(button: Control) -> float:
	var box: ChamferStyleBox = button.get_theme_stylebox(&"focus") as ChamferStyleBox
	return box.border_color.a if box != null else -1.0


## The lowest and highest focus-ring alpha over the tabs and the buttons.
func _ring_range() -> Vector2:
	var low: float = 2.0
	var high: float = -2.0
	var names: Array[String] = ["Tab_summary", "Tab_mistakes"]
	names.append_array(BUTTONS)
	for node_name: String in names:
		var button: Control = _find(node_name) as Control
		if button == null:
			continue
		low = minf(low, _ring_alpha(button))
		high = maxf(high, _ring_alpha(button))
	return Vector2(low, high)


## The keyboard-only decoration dissolves while the pointer is used and
## comes back with a key (spec 15.11).
func _test_pointer_mode() -> void:
	_section("key hints dissolve while the pointer is used")
	var where: String = " at 960x540" if _compact else ""
	await _navigate(&"level_complete", _params(_failed_session(1), true))
	await _frames(3)
	var screen: Control = _screen()
	var first: Control = _find("Mistake1") as Control
	var cards: Array = _cards()
	if screen == null or first == null or cards.size() < 2:
		_check(false, "the cards are shown")
		return
	_settings.call("set_reduced_motion", false)
	screen.set_process(false)
	first.grab_focus()
	await _frames(3)
	var hint: Control = _find("TabHint") as Control
	var hint_shown: bool = hint != null and hint.is_visible_in_tree()
	_check(hint_shown != _compact, "the Ctrl+Tab hint is %s%s" % ["hidden" if _compact else "shown", where])
	var fast: float = UiStyle.MOTION_FAST
	var hold: float = InputMode.KEY_HOLD_SEC + 0.01
	var rest: Vector2 = Vector2(8.0, 8.0)
	var ring: Color = UiStyle.color(&"focus.ring")
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "the screen starts in keyboard mode with its hints shown")
	_check(_ring_range() == Vector2(1.0, 1.0) and _card_box(first).border_color.is_equal_approx(ring), "the focus rings are fully drawn (%s)" % str(_ring_range()))
	var layout: Array = _hint_layout()
	var name_before: String = str(first.accessibility_name)
	var description_before: String = str(first.accessibility_description)
	var cue_before: String = _cue_text(first)
	_check(cue_before.ends_with(KeyBindings.label(&"ui_accept")), "the cue names the Confirm key ('%s')" % cue_before)

	# Nothing, and jitter: no change.
	for i: int in 12:
		_mouse_motion(Vector2.ZERO, rest)
	_mouse_motion(Vector2(2.0, 0.0), rest)
	_mouse_motion(Vector2(-2.0, 1.0), rest)
	_mouse_motion(Vector2(1.0, 1.0), rest, true)
	_step(fast)
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "motion without movement and a few pixels of jitter change nothing")
	# Scrolling the page with the keyboard under the resting pointer.
	_mouse_motion(Vector2.ZERO, first.get_global_rect().get_center())
	await _tap(&"ui_page_down")
	await _frames(3)
	await _tap(&"ui_page_up")
	await _frames(3)
	_step(fast)
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "scrolling the page with the keyboard under a resting pointer stays in keyboard mode")
	_mouse_motion(Vector2.ZERO, rest)
	await _frames(2)

	# Right after a key the keyboard holds the mode; then the mouse really
	# moves: the hints fade out over MOTION_FAST.
	_mouse_motion(Vector2(30.0, 4.0), rest, true)
	_step(fast)
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "mouse motion right after a key does not take the hints away")
	_step(hold)
	_mouse_motion(Vector2(30.0, 4.0), rest, true)
	_check(screen.call(&"input_mode") == InputMode.POINTER, "moving the mouse switches to pointer mode")
	_check(is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "the hints do not vanish in one frame")
	_step(fast * 0.5)
	var half: float = float(screen.call(&"key_hints_alpha"))
	_check(half > 0.2 and half < 0.8 and _ring_range().x > 0.2 and _ring_range().y < 0.8, "half way they are half faded (%.2f, rings %s)" % [half, str(_ring_range())])
	_step(fast * 0.6)
	await _frames(3)
	_check(is_zero_approx(float(screen.call(&"key_hints_alpha"))), "after MOTION_FAST they are gone")
	_check(_ring_range() == Vector2(0.0, 0.0), "no tab or button would draw a focus ring (%s)" % str(_ring_range()))
	var plain: ChamferStyleBox = UiStyle.panel_box(&"row")
	var box: ChamferStyleBox = _card_box(first)
	_check(box.border_color.is_equal_approx(plain.border_color) and box.border_width == plain.border_width and box.bg_color.is_equal_approx(plain.bg_color),
			"the focused card has lost its focus ring")
	if hint_shown:
		_check(is_zero_approx(hint.modulate.a) and hint.visible, "the Ctrl+Tab hint has faded and keeps its place")
	_check(root.gui_get_focus_owner() == first, "the focus owner is still the card (got %s)" % _focus_name())
	_check(str(first.accessibility_name) == name_before and str(first.accessibility_description) == description_before and _cue_text(first) == cue_before,
			"the card's screen-reader texts are unchanged")
	_check(_hint_layout() == layout, "nothing changed size or place when the hints dissolved%s" % where)
	# The pointer's own feedback stays: the card under it is raised.
	var second: Control = cards[1]
	_mouse_motion(Vector2(5.0, 5.0), second.get_global_rect().get_center())
	await _frames(2)
	_check(_card_box(second).bg_color.is_equal_approx(UiStyle.panel_box(&"row_active").bg_color) and _card_box(second).border_color.is_equal_approx(plain.border_color),
			"the card under the pointer is raised, with no focus ring")
	_check(_hint_layout() == layout, "and keeps its size and place%s" % where)
	_mouse_motion(Vector2(-5.0, -5.0), rest)
	await _frames(2)
	_check(_card_box(second).bg_color.is_equal_approx(plain.bg_color), "it comes down when the pointer leaves")
	_check(_hint_layout() == layout, "the layout is the same again%s" % where)

	# A key: everything back at once, and the key still does its job.
	var down: InputEventKey = InputEventKey.new()
	down.keycode = KEY_DOWN
	down.physical_keycode = KEY_DOWN
	down.pressed = true
	root.push_input(down)
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "a key brings the hints back at once")
	down = down.duplicate() as InputEventKey
	down.pressed = false
	root.push_input(down)
	await _frames(2)
	_check(root.gui_get_focus_owner() == second, "and Down still moved the focus to the next card (got %s)" % _focus_name())
	_check(_ring_range() == Vector2(1.0, 1.0) and _card_box(second).border_color.is_equal_approx(ring), "the focus rings are back")
	if hint_shown:
		_check(is_equal_approx(hint.modulate.a, 1.0), "the Ctrl+Tab hint is back")
	await _key(KEY_UP)
	await _frames(2)
	_check(root.gui_get_focus_owner() == first and _hint_layout() == layout, "back on the first card the layout is as it was%s" % where)

	# A touch and a mouse button switch at once; Confirm on the focused card
	# then brings the hints back and still turns the card.
	_step(hold)
	var touch: InputEventScreenTouch = InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = rest
	root.push_input(touch)
	touch = touch.duplicate() as InputEventScreenTouch
	touch.pressed = false
	root.push_input(touch)
	_check(screen.call(&"input_mode") == InputMode.POINTER, "a touch switches to pointer mode")
	_step(fast * 1.1)
	_check(is_zero_approx(float(screen.call(&"key_hints_alpha"))) and root.gui_get_focus_owner() == first, "the hints are gone, the focus stays")
	await _key(KEY_ENTER)
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0) and bool(screen.call(&"is_card_open", first)),
			"Confirm brings the hints back and opens the card")
	_step(LevelComplete.FLIP_SEC * 1.1)
	await _frames(2)
	await _click_at(rest)
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD, "a click right after a key leaves the hints")
	_step(hold)
	await _click_at(rest)
	_check(screen.call(&"input_mode") == InputMode.POINTER, "a mouse button switches to pointer mode")
	_step(fast * 1.1)
	_check(_card_box(first).border_color.is_equal_approx(UiStyle.panel_box(&"row_back").border_color) and _card_box(first).corners == UiStyle.ROW_BACK_CORNERS,
			"an open card without its focus ring is still a back face")
	screen.call(&"set_card_open", first, false, false)
	_step(LevelComplete.FLIP_SEC * 1.1)

	# Reduced motion: at once, both ways.
	await _key(KEY_SHIFT)
	_settings.call("set_reduced_motion", true)
	await _frames(2)
	_step(hold)
	_mouse_motion(Vector2(40.0, 0.0), rest)
	_check(is_zero_approx(float(screen.call(&"key_hints_alpha"))) and _ring_range() == Vector2(0.0, 0.0), "under reduced motion the hints go at once")
	await _key(KEY_SHIFT)
	_check(is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0) and _ring_range() == Vector2(1.0, 1.0), "and come back at once")
	_settings.call("set_reduced_motion", false)

	# High contrast: the same, and the ring is the high-contrast ring.
	_settings.call(&"set_high_contrast", true)
	await _frames(3)
	first.grab_focus()
	await _frames(2)
	var hc_layout: Array = _hint_layout()
	var hc_ring: Color = UiStyle.color(&"focus.ring")
	var focused_tab: Control = _find("Tab_mistakes") as Control
	var tab_box: ChamferStyleBox = focused_tab.get_theme_stylebox(&"focus") as ChamferStyleBox
	_check(_card_box(first).border_color.is_equal_approx(hc_ring) and _card_box(first).border_width == UiStyle.BORDER_FOCUS_HIGH_CONTRAST
			and tab_box.border_color.is_equal_approx(hc_ring) and tab_box.border_width == UiStyle.BORDER_FOCUS_HIGH_CONTRAST,
			"in high contrast the focus ring is the high-contrast ring at full strength")
	_step(hold)
	_mouse_motion(Vector2(40.0, 0.0), rest)
	_step(fast * 1.1)
	await _frames(3)
	_check(is_zero_approx(float(screen.call(&"key_hints_alpha"))) and _ring_range() == Vector2(0.0, 0.0) and _hint_layout() == hc_layout,
			"in high contrast the hints dissolve the same way, with no layout change")
	# A setting changed in pointer mode must not bring the rings back.
	_settings.call(&"set_font_scale", 1.25)
	await _frames(3)
	_check(_ring_range() == Vector2(0.0, 0.0) and not _card_box(first).border_color.is_equal_approx(hc_ring), "a restyle in pointer mode keeps the rings hidden")
	_settings.call(&"set_font_scale", 1.0)
	await _frames(3)
	await _key(KEY_SHIFT)
	_check(_ring_range() == Vector2(1.0, 1.0) and _card_box(first).border_color.is_equal_approx(hc_ring) and _hint_layout() == hc_layout,
			"and a key brings the high-contrast ring back")
	_settings.call(&"set_high_contrast", false)
	_settings.call("set_reduced_motion", true)
	screen.set_process(true)
	await _frames(3)


## Details of the flip that a coarse step misses (spec 15.11): the face
## changes exactly edge-on at any frame rate, the whole place of a turning
## card takes clicks, the focus leaving a turning card does not change its
## height mid-turn, and a page scrolled to its end glides when a card on it
## gets shorter.
func _test_flip_details() -> void:
	_section("flip details")
	var where: String = " at 960x540" if _compact else ""
	var flip: float = LevelComplete.FLIP_SEC
	var edge: float = LevelComplete.FLIP_EDGE_SCALE
	await _navigate(&"level_complete", _params(_failed_session(1), true))
	await _frames(3)
	var screen: Control = _screen()
	var first: Control = _find("Mistake1") as Control
	var cards: Array = _cards()
	var page: ScrollContainer = _find("Scroll") as ScrollContainer
	if screen == null or first == null or cards.size() < 2 or page == null:
		_check(false, "the cards are shown")
		return
	var second: Control = cards[1]
	var cost: Label = first.find_child("Cost", true, false) as Label
	var tip: Label = _advice_label(first)
	_settings.call("set_reduced_motion", false)
	screen.set_process(false)
	first.grab_focus()
	await _frames(3)

	# Any frame rate: the new face is first drawn edge-on.
	for fps: float in [144.0, 60.0, 30.0, 20.0]:
		var want_open: bool = not bool(screen.call(&"is_card_open", first))
		screen.call(&"set_card_open", first, want_open, false)
		var first_new: float = -1.0
		var last_old: float = -1.0
		var lowest: float = 2.0
		var frames: int = 0
		while bool(screen.call(&"is_card_flipping", first)) and frames < 400:
			_step(1.0 / fps)
			frames += 1
			await _frames(1)
			if not bool(screen.call(&"is_card_flipping", first)):
				break
			lowest = minf(lowest, first.scale.y)
			if bool(screen.call(&"card_face_open", first)) == want_open:
				if first_new < 0.0:
					first_new = first.scale.y
			else:
				last_old = first.scale.y
		_check(is_equal_approx(first_new, edge) and is_equal_approx(lowest, edge) and last_old > edge - 0.001,
				"at %d fps the new face first shows edge-on (scale y %.3f; the old face was last at %.3f)%s" % [int(fps), first_new, last_old, where])
		_check(first.scale == Vector2.ONE and bool(screen.call(&"card_face_open", first)) == want_open and float(frames) / fps <= flip + 2.0 / fps + 0.001,
				"at %d fps the flip ends at scale 1 on the face asked for after %d frames" % [int(fps), frames])
	screen.call(&"set_card_open", first, false, false)
	_step(flip * 1.1)
	await _frames(3)

	# A click during the flip, anywhere on the card's place.
	var place: Rect2 = first.get_global_rect()
	screen.call(&"set_card_open", first, true, false)
	_step(flip * 0.42)
	await _frames(1)
	var drawn: Rect2 = first.get_global_rect()
	_check(first.scale.y < 0.7 and drawn.size.y < place.size.y * 0.7, "the card is drawn flatter (scale y %.3f, %.0f of %.0f px)" % [first.scale.y, drawn.size.y, place.size.y])
	await _click_at(place.position + Vector2(place.size.x * 0.5, 6.0))
	_check(not bool(screen.call(&"is_card_open", first)) and bool(screen.call(&"is_card_flipping", first)),
			"a click near the top edge of the half-turned card's place reaches it%s" % where)
	await _click_at(place.end - Vector2(place.size.x * 0.5, 6.0))
	_check(bool(screen.call(&"is_card_open", first)), "and one near its bottom edge too")
	await _click_at(place.position + Vector2(place.size.x * 0.5, -5.0))
	_check(bool(screen.call(&"is_card_open", first)), "a click just outside the card's place does not")
	_step(flip * 1.1)
	await _frames(3)
	_check(first.scale == Vector2.ONE and bool(screen.call(&"card_face_open", first)), "the card ends open at scale 1")
	screen.call(&"set_card_open", first, false, false)
	_step(flip * 1.1)
	await _frames(3)

	# The focus leaves a card in the first half of its turn.
	first.grab_focus()
	await _frames(3)
	var tall: float = first.size.y
	var second_top: float = second.get_global_rect().position.y
	screen.call(&"set_card_open", first, true, false)
	_step(flip * 0.2)
	second.grab_focus()
	await _frames(3)
	_check(bool(screen.call(&"is_card_flipping", first)) and cost.is_visible_in_tree() and is_equal_approx(first.size.y, tall) and is_equal_approx(second.get_global_rect().position.y, second_top),
			"the focus leaving a turning card leaves its height alone (%.0f px, was %.0f; next card at %.0f, was %.0f)%s" % [first.size.y, tall, second.get_global_rect().position.y, second_top, where])
	_step(flip * 0.4)
	_check(bool(screen.call(&"card_face_open", first)) and is_equal_approx(first.scale.y, edge), "the height changes with the face, edge-on")
	_step(flip)
	await _frames(3)
	_check(first.scale == Vector2.ONE and tip.visible and not cost.is_visible_in_tree(), "the card ends on its back face")
	# The same while it closes: the front face comes up as high as it was,
	# and the focus that leaves changes nothing, now or when the turn ends.
	first.grab_focus()
	await _frames(3)
	screen.call(&"set_card_open", first, false, false)
	_step(flip * 0.6)
	await _frames(3)
	var front_tall: float = first.size.y
	_check(cost.is_visible_in_tree() and not bool(screen.call(&"card_face_open", first)) and is_equal_approx(front_tall, tall), "closing: the front face shows what it cost, as high as before (%.0f px, was %.0f)" % [front_tall, tall])
	second.grab_focus()
	await _frames(3)
	_check(cost.is_visible_in_tree() and is_equal_approx(first.size.y, tall) and bool(screen.call(&"is_card_flipping", first)), "the focus leaving in the second half changes nothing")
	_step(flip)
	await _frames(3)
	_check(cost.is_visible_in_tree() and is_equal_approx(first.size.y, tall) and first.scale == Vector2.ONE, "nor does the end of the turn (%.0f px, was %.0f)" % [first.size.y, tall])

	# A page scrolled to its end: closing its last card must not make the
	# page jump while the card is edge-on.
	_settings.call(&"set_font_scale", 2.0)
	await _frames(4)
	for card: Variant in cards:
		screen.call(&"set_card_open", card, true, false)
	_step(flip * 1.1)
	await _frames(4)
	_step(0.1)
	await _frames(3)
	var last: Control = cards[cards.size() - 1]
	page.scroll_vertical = 100000
	await _frames(3)
	var start: int = page.scroll_vertical
	screen.call(&"set_card_open", last, false, false)
	var previous: int = start
	var biggest: int = 0
	var moved_frames: int = 0
	for i: int in 40:
		_step(1.0 / 60.0)
		await _frames(1)
		var moved: int = absi(page.scroll_vertical - previous)
		biggest = maxi(biggest, moved)
		if moved > 0:
			moved_frames += 1
		previous = page.scroll_vertical
	await _frames(3)
	var total: int = start - page.scroll_vertical
	var bar: VScrollBar = page.get_v_scroll_bar()
	_check(total > 20 and is_equal_approx(float(page.scroll_vertical), bar.max_value - bar.page), "closing the last card made the page %d px shorter under the view" % total)
	_check(total > 20 and biggest <= int(float(total) * 0.4) + 1 and moved_frames >= 4,
			"the page glides there (largest step %d px of %d, over %d frames), it does not jump%s" % [biggest, total, moved_frames, where])
	var body: Control = last.get_parent() as Control
	_check(is_zero_approx(body.custom_minimum_size.y) and last.scale == Vector2.ONE, "the page body has its own height again")
	# Under reduced motion nothing is held.
	_settings.call("set_reduced_motion", true)
	screen.call(&"set_card_open", last, true, false)
	screen.call(&"set_card_open", last, false, false)
	_check(is_zero_approx(body.custom_minimum_size.y), "under reduced motion the page body is never held")
	_settings.call(&"set_font_scale", 1.0)
	screen.set_process(true)
	await _frames(4)
	_check_fits("after the flip details")


## A key held while the mouse moves, and a gamepad axis resting past its
## deadzone, must not make the key hints go back and forth (no flashing).
func _test_steady_hints() -> void:
	_section("the key hints never flicker")
	await _navigate(&"level_complete", _params(_failed_session(1), true))
	await _frames(3)
	var screen: Control = _screen()
	var first: Control = _find("Mistake1") as Control
	if screen == null or first == null:
		_check(false, "the cards are shown")
		return
	screen.set_process(false)
	first.grab_focus()
	await _frames(2)
	var rest: Vector2 = Vector2(8.0, 8.0)
	var hold: float = InputMode.KEY_HOLD_SEC + 0.01
	for reduced: bool in [true, false]:
		_settings.call("set_reduced_motion", reduced)
		await _key(KEY_SHIFT)
		var label: String = "under reduced motion" if reduced else "with motion"
		# Page Down held (it repeats every 32 ms) while the mouse moves.
		var held: InputEventKey = InputEventKey.new()
		held.keycode = KEY_PAGEDOWN
		held.physical_keycode = KEY_PAGEDOWN
		held.pressed = true
		root.push_input(held)
		var lowest: float = 1.0
		var changes: int = 0
		var mode_before: StringName = screen.call(&"input_mode")
		for i: int in 375:
			_step(0.004)
			_mouse_motion(Vector2(3.0, 0.0), rest)
			if i % 8 == 7 and i > 60:
				var echo: InputEventKey = held.duplicate() as InputEventKey
				echo.echo = true
				root.push_input(echo)
			lowest = minf(lowest, float(screen.call(&"key_hints_alpha")))
			if screen.call(&"input_mode") != mode_before:
				changes += 1
				mode_before = screen.call(&"input_mode")
		_check(changes == 0 and is_equal_approx(lowest, 1.0), "%s a held key keeps the hints steady while the mouse moves (%d mode changes, lowest alpha %.2f)" % [label, changes, lowest])
		var up: InputEventKey = held.duplicate() as InputEventKey
		up.pressed = false
		root.push_input(up)
		_step(hold)
		_mouse_motion(Vector2(30.0, 0.0), rest)
		_step(UiStyle.MOTION_FAST * 1.1)
		_check(screen.call(&"input_mode") == InputMode.POINTER and is_zero_approx(float(screen.call(&"key_hints_alpha"))), "%s the mouse takes over once the key is let go" % label)

		# A trigger that rests at 0.9 and sends noise, with the mouse moving.
		await _key(KEY_SHIFT)
		var rises: int = 0
		var before: float = float(screen.call(&"key_hints_alpha"))
		for frame: int in 90:
			if frame % 6 == 0:
				var axis: InputEventJoypadMotion = InputEventJoypadMotion.new()
				axis.axis = JOY_AXIS_TRIGGER_LEFT
				axis.axis_value = 0.9 + 0.04 * sin(float(frame))
				root.push_input(axis)
			else:
				_mouse_motion(Vector2(8.0, 0.0), rest)
			_step(1.0 / 60.0)
			var now: float = float(screen.call(&"key_hints_alpha"))
			if now > before + 0.0001:
				rises += 1
			before = now
		_check(rises == 0 and is_zero_approx(before) and screen.call(&"input_mode") == InputMode.POINTER,
				"%s a resting gamepad axis does not bring the hints back again and again (%d times)" % [label, rises])
		# Let go and pushed again, it is input.
		var released: InputEventJoypadMotion = InputEventJoypadMotion.new()
		released.axis = JOY_AXIS_TRIGGER_LEFT
		released.axis_value = 0.0
		root.push_input(released)
		var pushed: InputEventJoypadMotion = released.duplicate() as InputEventJoypadMotion
		pushed.axis_value = 1.0
		root.push_input(pushed)
		_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0), "%s a pushed axis brings the hints back" % label)
		root.push_input(released)
	_settings.call("set_reduced_motion", true)
	screen.set_process(true)
	await _frames(3)


## A result screen opens in the mode the player is in: after the mouse was
## used (Main feeds InputMode.shared()) the hints start dissolved.
func _test_entry_mode() -> void:
	_section("the screen opens in the player's input mode")
	var where: String = " at 960x540" if _compact else ""
	var shared: InputMode = InputMode.shared() as InputMode
	await _navigate(&"level_complete", _params(_failed_session(1), true))
	await _frames(3)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check(screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0) and _ring_range() == Vector2(1.0, 1.0),
			"after keyboard input the screen opens with its hints")
	var keyboard_layout: Array = _hint_layout()
	var focus_before: String = _focus_name()
	shared.reset()
	await _click_at(Vector2(8.0, 8.0))
	_check(shared.mode == InputMode.POINTER, "Main tells the shared input mode about a mouse click")
	await _navigate(&"level_complete", _params(_failed_session(1), true), true)
	await _frames(3)
	screen = _screen()
	var hint: Control = _find("TabHint") as Control
	_check(screen.call(&"input_mode") == InputMode.POINTER and is_zero_approx(float(screen.call(&"key_hints_alpha"))) and _ring_range() == Vector2(0.0, 0.0),
			"after the mouse was used the next result opens without key hints or focus rings%s" % where)
	if hint != null and hint.is_visible_in_tree():
		_check(is_zero_approx(hint.modulate.a), "the Ctrl+Tab hint starts dissolved")
	_check(_focus_name() == focus_before and BUTTONS.has(focus_before), "the focus is where it always starts (%s)" % _focus_name())
	_check(_hint_layout() == keyboard_layout, "and the layout is the same as with the hints%s" % where)
	await _key(KEY_SHIFT)
	_check(shared.mode == InputMode.KEYBOARD and screen.call(&"input_mode") == InputMode.KEYBOARD and is_equal_approx(float(screen.call(&"key_hints_alpha")), 1.0) and _ring_range() == Vector2(1.0, 1.0),
			"a key brings them back, for this screen and the next")
	shared.reset()


## The cards of the open result screen (the mistakes, then the pattern).
func _cards() -> Array:
	var screen: Control = _screen()
	return screen.call(&"card_rows") if screen != null else []


## Opens every card of the open result screen.
func _open_all_cards() -> void:
	var screen: Control = _screen()
	for card: Variant in _cards():
		screen.call(&"set_card_open", card, true, false)
	await _frames(4)


func _all_cards_open() -> bool:
	var screen: Control = _screen()
	var cards: Array = _cards()
	for card: Variant in cards:
		if bool(screen.call(&"card_has_advice", card)) and not bool(screen.call(&"is_card_open", card)):
			return false
	return not cards.is_empty()


## The label of `card` that holds its advice ("Try", or "PatternChange").
func _advice_label(card: Control) -> Label:
	var label: Label = card.find_child("Try", true, false) as Label
	if label == null:
		label = card.find_child("PatternChange", true, false) as Label
	return label


func _cue_text(card: Control) -> String:
	var cue: Control = card.find_child("CueText", true, false) as Control
	return str(cue.accessibility_name) if cue != null and cue.is_visible_in_tree() else ""


func _failed_session(level_number: int) -> GameSession:
	var session: GameSession = GameSession.create(_levels.call(&"load_level", level_number))
	while not session.is_finished:
		session.resolve_pulse()
	return session


## A try whose missed pattern is a perfect turn (no operators; since the
## exact rule of 2026-12-17 it ends incomplete, not a win): the old Close
## Call board's solution with the second action of its third turn dropped. No shipped level has a spoilt win with a pattern
## that has no operators since spec 15.38 rebuilt levels 1-10 (the levels
## with one are listed by test_missed_pattern, which keeps the same board).
func _perfect_turn_session() -> GameSession:
	return _spoilt_session(_close_call_board(), 2, 1)


## The board of level 9 before spec 15.38 ("Close Call", 8 x 8; the same
## board as test_missed_pattern's _close_call_board()): its spoilt third
## turns give the perfect-turn, denser particles and fewer operators
## patterns. It keeps its old number 9. Level 9's file is now another board
## (the first stretch's Open Field, Task 6.2) with no gauge, so the result
## screen reads the game's default limits, which are this board's own; its
## title comes from the session's summary ("Close Call (old board)").
func _close_call_board() -> LevelData:
	var level: LevelData = LevelData.from_dict({
		"number": 9,
		"name": "Close Call (old board)",
		"grid_size": [8, 8],
		"operators_available": {"adder": 2, "subtractor": 1, "multiplier": 0, "divider": 0},
		"sources": [{"position": [3, 0], "type": "red", "direction": "down", "density": 6, "wave": [1, 1, 1, 1]}, {"position": [0, 5], "type": "red", "direction": "right", "density": 1, "wave": [3, 3, 3, 4]}],
		"collection_zones": [{"position": [6, 7], "accepts": ["red"], "required": 31}],
		"entropy": {"equilibrium_min": 30, "equilibrium_max": 70, "overload_threshold": 95, "stagnation_threshold": 5, "start": 44},
		"turns": 4,
		"stars": {"1_star": 900, "2_star": 1500, "3_star": 2000},
		"solution": [{"turn": 0, "actions": [{"op": "place", "type": "adder", "pos": [2, 5], "dir": "right"}, {"op": "place", "type": "subtractor", "pos": [6, 5], "dir": "down"}, {"op": "place", "type": "adder", "pos": [3, 7], "dir": "right"}]}, {"turn": 2, "actions": [{"op": "remove", "pos": [3, 7]}, {"op": "move", "from": [2, 5], "to": [3, 5]}]}],
	})
	_check(level.is_valid(), "the old Close Call board is a valid level %s" % str(level.errors))
	return level


## The old Close Call board played without its third-turn re-plan, with its
## Observer's delivered count set short (20 of 31), as test_missed_pattern's
## _short_value_attempt() does: the real play delivers too many (exact rule,
## 2026-12-17), and "Denser particles" is offered only to a short try.
func _short_value_params() -> Dictionary:
	var session: GameSession = _spoilt_session(_close_call_board(), 2, -1)
	var record: Dictionary = session.get_attempt_record()
	for zone: Dictionary in record["zones"]:
		zone["delivered"] = 20
	var params: Dictionary = _params(session, false)
	params["analysis"] = AttemptAnalysis.analyse(session.level, record)
	return params


## `level`'s stored solution with action `index` of `turn` dropped
## (-1: every action of that turn).
func _spoilt_session(level: LevelData, turn: int, index: int) -> GameSession:
	var session: GameSession = GameSession.create(level)
	while not session.is_finished:
		var actions: Array = session.level.solution_actions(session.turn_index).duplicate()
		if session.turn_index == turn:
			if index < 0:
				actions.clear()
			elif index < actions.size():
				actions.remove_at(index)
		for action: Variant in actions:
			session.apply_action(action)
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## Level 61 ("High Water") with its Tide moved early: the stored solution's
## second-wave board (the Tide in front of the red Emitter at [2, 4]) placed
## in wave 1 and kept for wave 2, the Tide removed for wave 3 as the solution
## does. It scores more than the best known play (6650 against 6450) but ends
## the last wave past the Equilibrium zone, so it loses, and the Prism, Kin,
## Echo, Tide sequence it completes less often than the best known play (in
## wave 1) is a pattern without points.
func _tide_moved_early_session() -> GameSession:
	var level: Variant = _levels.call(&"load_level", 61)
	var session: GameSession = GameSession.create(level)
	session.apply_actions([{"op": "place", "type": "subtractor", "pos": [2, 4], "dir": "down"},
		{"op": "place", "type": "divider", "pos": [5, 4], "dir": "right"},
		{"op": "place", "type": "adder", "pos": [8, 4], "dir": "down"},
		{"op": "place", "type": "multiplier", "pos": [8, 5], "dir": "down"},
		{"op": "place", "type": "subtractor", "pos": [8, 6], "dir": "down"}])
	while not session.is_finished:
		if session.turn_index == 2:
			session.apply_actions([{"op": "remove", "pos": [2, 4]}])
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


func _params(session: GameSession, with_analysis: bool) -> Dictionary:
	var summary: Dictionary = session.get_summary()
	var params: Dictionary = {
		"level_number": session.level.number,
		"outcome": summary.get("outcome", &"incomplete"),
		"score": summary.get("score", 0),
		"stars": summary.get("stars", 0),
		"best_score": summary.get("score", 0),
		"summary": summary,
	}
	if with_analysis:
		params["analysis"] = AttemptAnalysis.analyse_session(session)
	return params


## Every shown button and the panel lie inside the window, and the panel
## (the page) needs no scrolling.
func _check_fits(where: String) -> void:
	if _compact:
		where += " at 960x540"
	var view: Rect2 = root.get_visible_rect()
	var panel: Control = _find("Panel") as Control
	var inside: bool = panel != null and view.grow(1.0).encloses(panel.get_global_rect())
	_check(inside, "the panel fits the window %s (%s in %s)" % [where, str(panel.get_global_rect()) if panel != null else "?", str(view.size)])
	# The page (the margin around the panel) must not need more than the
	# window: a wider minimum pushes the panel's right margin off screen.
	var page: Control = _find("Margin") as Control
	var page_width: float = maxf(page.size.x, page.get_combined_minimum_size().x) if page != null else INF
	_check(page_width <= view.size.x + 0.5, "the page is no wider than the window %s (%.0f in %.0f)" % [where, page_width, view.size.x])
	var count: int = 0
	var all_in: bool = true
	for button_name: String in BUTTONS:
		var button: Control = _find(button_name) as Control
		if button == null:
			continue
		count += 1
		if not button.is_visible_in_tree() or not view.grow(1.0).encloses(button.get_global_rect()) or button.size.y < 43.5:
			all_in = false
			print("          %s at %s" % [button_name, str(button.get_global_rect())])
	_check(count >= 2 and all_in, "all %d buttons are visible on screen and at least 44 px tall %s" % [count, where])
	var tabs: Control = _find("Tabs") as Control
	if tabs != null and tabs.is_visible_in_tree():
		_check(view.grow(1.0).encloses(tabs.get_global_rect()), "the tab bar is on screen %s" % where)


# ----------------------------------------------------------------------------
# Tests
# ----------------------------------------------------------------------------

func _test_failure_with_analysis() -> void:
	_section("failure with an analysis")
	var session: GameSession = _failed_session(1)
	await _navigate(&"level_complete", _params(session, true))
	var screen: Control = _screen()
	_check(screen != null and str(_main.get(&"current_screen_id")) == "level_complete", "the result screen is shown")
	if screen == null:
		return
	var ids: Array = screen.call(&"tab_ids")
	_check(ids == [&"summary", &"mistakes"], "two tabs, Summary then What happened (%s)" % str(ids))
	_check(screen.call(&"current_tab") == &"mistakes", "a failure opens on What happened")
	var summary_tab: Button = screen.call(&"tab_button", &"summary")
	var mistakes_tab: Button = screen.call(&"tab_button", &"mistakes")
	_check(summary_tab != null and mistakes_tab != null and (_find("Tabs") as Control).is_visible_in_tree(), "the tab bar is shown")
	if summary_tab == null or mistakes_tab == null:
		return
	_check(str(mistakes_tab.accessibility_name) == "What happened, tab 2 of 2, selected", "the open tab's name ('%s')" % mistakes_tab.accessibility_name)
	_check(str(summary_tab.accessibility_name) == "Summary, tab 1 of 2", "the other tab's name ('%s')" % summary_tab.accessibility_name)
	_check(mistakes_tab.button_pressed and not summary_tab.button_pressed, "the open tab is the pressed one")
	_check((_find("WhatWentWrong") as Control).is_visible_in_tree() and not (_find("SummaryBody") as Control).is_visible_in_tree(), "only the open page is shown")
	_check(_focus_name() == "RetryButton", "Retry has the first focus (got %s)" % _focus_name())
	_check_fits("at font scale 1.0")

	# Ctrl+Tab from the buttons: the tab switches, the focus stays put.
	await _ctrl_tab()
	_check(screen.call(&"current_tab") == &"summary", "Ctrl+Tab opens Summary")
	_check(str(summary_tab.accessibility_name).ends_with("selected") and not str(mistakes_tab.accessibility_name).ends_with("selected"), "the names follow the selection")
	_check(_focus_name() == "RetryButton", "the focus stays on the buttons (got %s)" % _focus_name())
	await _ctrl_tab(true)
	_check(screen.call(&"current_tab") == &"mistakes", "Ctrl+Shift+Tab goes back")
	await _ctrl_tab()
	await _ctrl_tab()
	_check(screen.call(&"current_tab") == &"mistakes", "Ctrl+Tab wraps around")

	# Up from the buttons to the rows, Ctrl+Tab from inside the page moves the
	# focus to the new tab.
	await _tap(&"ui_up")
	var in_page: bool = (_find("WhatWentWrong") as Control).is_ancestor_of(root.gui_get_focus_owner())
	_check(in_page, "Up from the buttons enters the page (got %s)" % _focus_name())
	await _ctrl_tab()
	_check(screen.call(&"current_tab") == &"summary" and _focus_name() == "Tab_summary", "Ctrl+Tab from inside the page focuses the new tab (got %s)" % _focus_name())

	# The tab bar: Left/Right switch, Down enters the page.
	await _tap(&"ui_right")
	_check(_focus_name() == "Tab_mistakes" and screen.call(&"current_tab") == &"mistakes", "Right on the tab bar opens the next tab (got %s)" % _focus_name())
	await _tap(&"ui_left")
	_check(_focus_name() == "Tab_summary" and screen.call(&"current_tab") == &"summary", "Left goes back (got %s)" % _focus_name())
	await _tap(&"ui_left")
	_check(_focus_name() == "Tab_mistakes", "Left wraps around (got %s)" % _focus_name())
	await _tap(&"ui_down")
	_check(_focus_name() == "Mistake1", "Down from the tab enters the first mistake (got %s)" % _focus_name())
	await _tap(&"ui_up")
	_check(_focus_name() == "Tab_mistakes", "Up from the first mistake returns to the tab (got %s)" % _focus_name())


## The mistake cards (spec 15.11): closed by default, a click opens one,
## Confirm on the focused card closes and opens it, the others keep their
## state, and the screen reader texts follow.
func _test_cards() -> void:
	_section("mistake cards open for what to try")
	var session: GameSession = _failed_session(1)
	var params: Dictionary = _params(session, true)
	await _navigate(&"level_complete", params)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	var where: String = " at 960x540" if _compact else ""
	var mistakes: Array = (params["analysis"] as Dictionary).get("mistakes", [])
	var cards: Array = _cards()
	_check(not mistakes.is_empty() and cards.size() >= mistakes.size(), "one card per mistake (%d for %d)%s" % [cards.size(), mistakes.size(), where])
	if mistakes.is_empty() or cards.is_empty():
		return
	var keys: String = KeyBindings.keys_text(&"ui_accept")
	_check(not keys.is_empty(), "the Confirm action has keys to name ('%s')" % keys)
	# Closed by default: no advice on screen, a cue, 44 px, one focus stop.
	var all_closed: bool = true
	var no_advice_in_names: bool = true
	var with_advice: int = 0
	for card: Variant in cards:
		var row: Control = card
		var advice: Label = _advice_label(row)
		if advice == null:
			continue
		with_advice += 1
		if advice.is_visible_in_tree() or bool(screen.call(&"is_card_open", row)) or not _cue_text(row).begins_with("Show what to try"):
			all_closed = false
			print("          %s: advice shown %s, cue '%s'" % [row.name, advice.is_visible_in_tree(), _cue_text(row)])
		if row.size.y < 43.5 or row.focus_mode != Control.FOCUS_ALL:
			all_closed = false
			print("          %s is %.0f px tall" % [row.name, row.size.y])
		if str(row.accessibility_name).contains(advice.text):
			no_advice_in_names = false
		var chevron: Control = row.find_child("Chevron", true, false) as Control
		if chevron == null or not chevron.is_visible_in_tree() or chevron.size.x < 8.0:
			all_closed = false
			print("          %s has no chevron" % row.name)
	_check(with_advice >= 1 and all_closed, "all %d cards with advice are closed, with a cue and a chevron, at least 44 px tall%s" % [with_advice, where])
	_check(no_advice_in_names, "no card's accessible name holds its advice%s" % where)
	var announcement: String = str(screen.call(&"_announcement"))
	var silent: bool = announcement.contains("Each card opens for what to try.")
	for mistake: Variant in mistakes:
		var try_text: String = str((mistake as Dictionary).get("try", ""))
		if not try_text.is_empty() and announcement.contains(try_text):
			silent = false
		if not announcement.contains(str((mistake as Dictionary).get("title", "@"))):
			silent = false
	_check(silent, "the opening announcement reads the titles, no advice, and says the cards open%s" % where)

	var first: Control = _find("Mistake1") as Control
	var tip: Label = _advice_label(first) if first != null else null
	_check(first != null and tip != null, "the first mistake has advice")
	if first == null or tip == null:
		return
	var name_before: String = str(first.accessibility_name)
	_check(name_before.begins_with("Note 1 of %d. " % mistakes.size()), "the card's name is its title ('%s')" % name_before)
	var closed_text: String = str(first.accessibility_description)
	_check(closed_text == "Closed. Press %s to show what to try." % keys, "the closed card says how to open it ('%s')" % closed_text)
	first.grab_focus()
	await _frames(3)
	_check(not tip.is_visible_in_tree(), "the focus alone does not show the advice")
	var closed_height: float = first.size.y

	# A click opens it.
	_announced = ""
	await _click(first)
	_check(bool(screen.call(&"is_card_open", first)) and tip.is_visible_in_tree() and tip.text == str((mistakes[0] as Dictionary)["try"]), "a click opens the card and shows the advice%s" % where)
	var cost: Label = first.find_child("Cost", true, false) as Label
	_check(cost != null and not cost.is_visible_in_tree() and bool(screen.call(&"card_face_open", first)),
			"the back face shows the advice in place of what it cost%s" % where)
	_check(first.size.y >= 43.5 and first.scale == Vector2.ONE, "the turned card is at full size (%.0f px, scale %s)%s" % [first.size.y, str(first.scale), where])
	_check(_cue_text(first).begins_with("Hide what to try"), "the open card shows the reverse cue ('%s')" % _cue_text(first))
	_check(_announced.contains(tip.text), "opening announces the advice ('%s')" % _announced)
	var open_text: String = str(first.accessibility_description)
	_check(open_text != closed_text and open_text == "Open. %s Press %s to hide it." % [tip.text, keys], "the open card's description holds the advice ('%s')" % open_text)
	_check(str(first.accessibility_name) == name_before, "the card's name stays the title")
	var others_closed: bool = true
	for card: Variant in cards:
		if card != first and bool(screen.call(&"is_card_open", card)):
			others_closed = false
	_check(others_closed, "opening one card leaves the others closed")
	_check_fits("with one card open")

	# Confirm on the focused card closes it, and opens it again.
	_check(root.gui_get_focus_owner() == first, "the clicked card has the focus (got %s)" % _focus_name())
	first.grab_focus()
	await _frames(2)
	await _tap(&"ui_accept")
	_check(not bool(screen.call(&"is_card_open", first)) and not tip.is_visible_in_tree(), "Confirm on the focused card closes it")
	_check(str(first.accessibility_description) == closed_text and absf(first.size.y - closed_height) < 1.0, "it is closed as before (%.0f px, '%s')" % [first.size.y, first.accessibility_description])
	_check(_announced == "What to try hidden.", "closing is announced ('%s')" % _announced)
	await _tap(&"ui_accept")
	_check(bool(screen.call(&"is_card_open", first)) and tip.is_visible_in_tree() and _announced.contains(tip.text), "Confirm opens it again and announces the advice")
	_check(_focus_name() == "Mistake1", "the focus stays on the card (got %s)" % _focus_name())

	# A second card opens beside the first; closing one keeps the other.
	var second: Control = null
	for card: Variant in cards:
		if card != first and _advice_label(card as Control) != null:
			second = card
			break
	if second != null:
		await _tap(&"ui_down")
		var focused: Control = root.gui_get_focus_owner()
		_check(focused != null and focused != first and cards.has(focused), "Down moves to the next card (got %s)" % _focus_name())
		_check(_announced.contains("Closed. Press %s" % keys), "a focused closed card is read with how to open it ('%s')" % _announced)
		second = focused if focused != null and _advice_label(focused) != null else second
		second.grab_focus()
		await _frames(2)
		await _tap(&"ui_accept")
		_check(bool(screen.call(&"is_card_open", second)) and bool(screen.call(&"is_card_open", first)), "a second card opens and the first stays open")
		await _tap(&"ui_accept")
		_check(not bool(screen.call(&"is_card_open", second)) and bool(screen.call(&"is_card_open", first)), "closing it leaves the first open")
	else:
		print("  note  level 1's failure has one card with advice: the second-card checks are skipped")

	# Under reduced motion the face changes at once (the flip itself:
	# _test_card_flip()).
	screen.call(&"set_card_open", first, false, false)
	_check(not bool(screen.call(&"card_face_open", first)) and not bool(screen.call(&"is_card_flipping", first)) and not tip.visible,
			"under reduced motion the front face is back at once")
	screen.call(&"set_card_open", first, true, false)
	_check(bool(screen.call(&"card_face_open", first)) and not bool(screen.call(&"is_card_flipping", first)) and tip.visible and first.scale == Vector2.ONE,
			"under reduced motion the advice shows at once, with no motion")

	# Every card open: the page scrolls on its own, the screen still fits.
	await _open_all_cards()
	_check(_all_cards_open(), "every card is open")
	_check_fits("with every card open")
	# The opened card is scrolled into view.
	var page: ScrollContainer = _find("Scroll") as ScrollContainer
	var last: Control = cards[cards.size() - 1]
	screen.call(&"set_card_open", last, false, false)
	page.scroll_vertical = 0
	await _frames(2)
	screen.call(&"set_card_open", last, true, false)
	await _frames(5)
	_check_card_top(last, page, "the page scrolls the opened card into view%s" % where)
	var retry: Control = _find("RetryMistakesButton") as Control
	_check(retry != null and retry.is_visible_in_tree(), "'Retry with notes on the board' is still offered")


func _test_failure_without_analysis() -> void:
	_section("failure without an analysis")
	var session: GameSession = _failed_session(1)
	await _navigate(&"level_complete", _params(session, false))
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check(screen.call(&"current_tab") == &"mistakes", "the generic reasons get the What happened tab")
	var reason: Control = _find("Reason1") as Control
	_check(reason != null and reason.is_visible_in_tree(), "the reasons are shown")
	_check(_find("RetryMistakesButton") == null, "no 'Retry with notes on the board' without markers")
	_check_fits("without an analysis")
	await _test_early_over()


## A try that ended in wave 1 of 3 because the Observer got 4 of 3 (the
## exact rule ends it at once): the lead says so and says nothing of "All 3
## waves", with and without an analysis, and so does the announcement
## (final review, sim F5).
func _test_early_over() -> void:
	_section("an early end: too many in wave 1 of 3")
	var level: LevelData = LevelData.from_dict({
		"number": 12, "name": "Early Over", "grid_size": [7, 7],
		"operators_available": {"adder": 2, "subtractor": 0, "multiplier": 0, "divider": 0},
		"sources": [{"position": [0, 3], "type": "red", "direction": "right", "wave": [4, 0, 0]}],
		"collection_zones": [{"position": [6, 3], "accepts": ["red"], "required": 3}],
		"entropy": null, "turns": 3,
		"stars": {"1_star": 0, "2_star": 100, "3_star": 200}})
	_check(level.is_valid(), "the early-over level is valid (%s)" % str(level.errors))
	var session: GameSession = GameSession.create(level)
	session.resolve_pulse()
	_check(session.is_finished and session.outcome == &"incomplete" and session.turn_index == 1,
		"4 of 3 in wave 1 ends the try")
	var want: String = "The try ended in wave 1 of 3: an Observer got too many."
	for with_analysis: bool in [false, true]:
		_announcements.clear()
		await _navigate(&"level_complete", _params(session, with_analysis))
		var lead: Label = _find("Lead") as Label
		_check(lead != null and lead.text == want, "the lead names the early end, analysis %s (%s)" % [
			str(with_analysis), lead.text if lead != null else "<none>"])
		var spoken: String = " ".join(_announcements)
		_check(spoken.contains(want) and not spoken.contains("All 3 waves"), "the announcement says it too ('%s')" % spoken)


func _test_three_star_win() -> void:
	_section("3-star win")
	var params: Dictionary = {"level_number": 1, "outcome": &"win", "score": 900, "stars": 3, "best_score": 900,
		"analysis": {"full_score": true, "mistakes": [], "markers": []}}
	await _navigate(&"level_complete", params)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	var ids: Array = screen.call(&"tab_ids")
	_check(ids == [&"summary"], "only the Summary tab (%s)" % str(ids))
	_check(not (_find("Tabs") as Control).is_visible_in_tree(), "one tab: no tab bar")
	var clean: Control = _find("NoMistakes") as Control
	_check(clean != null and clean.is_visible_in_tree(), "'Nothing to note.' is shown")
	var primary: Button = screen.call(&"primary_button")
	var primary_name: String = str(primary.name) if primary != null else "?"
	_check(_focus_name() == primary_name, "the main button has the first focus (got %s)" % _focus_name())
	await _ctrl_tab()
	_check(screen.call(&"current_tab") == &"summary" and _focus_name() == primary_name, "Ctrl+Tab does nothing with one tab (focus %s)" % _focus_name())
	_check_fits("on a 3-star win")


## The par line (spec 15.38; the piece count shows from level 15): it is played on the real board with its
## stored solution, a 3-star win, opened with the board's own result params.
## Summary says "You used 1 piece. The best is 1." and nothing of the
## solution's cells; its points add up to the score over them, with no word
## of the old table (phone audit 2026-12-22, G5).
func _test_par_line() -> void:
	_section("par line on level 15")
	await _navigate(&"game", {"level_number": 15})
	var board: Control = _screen()
	if board == null or not board.has_method(&"play_solution_step"):
		_check(false, "the board of level 15 is shown")
		return
	var session: GameSession = _events.get("current_session") as GameSession
	var guard: int = 0
	while session != null and not session.is_finished and guard < 20:
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		session = _events.get("current_session") as GameSession
		guard += 1
	_check(session != null and session.is_finished and session.stars == 3, "level 15's stored solution is a 3-star win")
	var params: Dictionary = board.call("level_complete_params")
	_check(params.get("par", {}) == {"used": 1, "best": 1}, "the board sends par {used: 1, best: 1} (%s)" % str(params.get("par", {})))
	await _navigate(&"level_complete", params)
	var line: Label = _find("Par") as Label
	_check(line != null and line.is_visible_in_tree() and line.text == "You used 1 piece. The best is 1.",
		"Summary says 'You used 1 piece. The best is 1.' (%s)" % (line.text if line != null else "<none>"))
	var summary: Node = _find("SummaryBody")
	_check(summary != null and line != null and summary.is_ancestor_of(line), "the par line is on the Summary page")
	_check_sum("level 15", int(params["score"]))
	_check(_find("Breakdown") == null, "a clean win has nothing else to tell")
	_check_fits("with the par line")
	# Fewer pieces than the best: nothing to say, and no empty line for it.
	params["par"] = {"used": 0, "best": 3}
	await _navigate(&"level_complete", params)
	_check(_find("Par") == null, "fewer pieces than the best: no line, and no empty one")


## The points of the Summary ("Points": [label, value] pairs) add up to the
## score shown above them, which is also their last row.
func _check_sum(where: String, shown: int) -> void:
	var grid: Node = _find("Points")
	var labels: Array[Node] = []
	if grid != null:
		labels = grid.get_children()
	_check(labels.size() >= 4 and labels.size() % 2 == 0, "%s: the points stand in rows (%d labels)" % [where, labels.size()])
	if labels.size() < 4:
		return
	var sum: int = 0
	var rows: PackedStringArray = PackedStringArray()
	for i: int in range(0, labels.size(), 2):
		var value: int = (labels[i + 1] as Label).text.replace(",", "").to_int()
		rows.append("%s %d" % [(labels[i] as Label).text, value])
		if i < labels.size() - 2:
			sum += value
	var total: int = (labels[labels.size() - 1] as Label).text.replace(",", "").to_int()
	_check(sum == shown and total == shown, "%s: the shown parts add up to the shown score %d (%s)" % [where, shown, ", ".join(rows)])
	for old_word: String in ["turn", "Unused", "operator", "Density", "density"]:
		_check(not ", ".join(rows).contains(old_word), "%s: no row says '%s'" % [where, old_word])


## Level 1 stars by pieces (Task 5.3, first-world design): its stored
## solution played on the real board, a 3-star win. The result stands alone
## (phone audit 2026-12-22, G5: no tabs, no score, no table of points or
## times): the stars and "1 piece: that is the best."; the fewest pieces
## are saved.
func _test_pieces_level() -> void:
	_section("level 1 stars by pieces")
	_saves.call("reset_progress")
	await _navigate(&"game", {"level_number": 1})
	var board: Control = _screen()
	if board == null or not board.has_method(&"play_solution_step"):
		_check(false, "the board of level 1 is shown")
		return
	var session: GameSession = _events.get("current_session") as GameSession
	var guard: int = 0
	while session != null and not session.is_finished and guard < 20:
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		session = _events.get("current_session") as GameSession
		guard += 1
	_check(session != null and session.is_finished and session.stars == 3, "level 1's stored solution is a 3-star win")
	_check(int(_saves.call("get_fewest_pieces", 1)) == 1, "the fewest pieces (1) are saved with the win")
	var params: Dictionary = board.call("level_complete_params")
	_check(bool(params.get("by_pieces", false)), "the board marks the result as stars by pieces")
	_announcements.clear()
	await _navigate(&"level_complete", params)
	_check_pieces_result("on a pieces level", PackedStringArray(["1 piece: that is the best."]))
	_check(_announcements.size() > 0 and _announcements[_announcements.size() - 1].ends_with("3 of 3 stars. 1 piece: that is the best."),
			"the announcement ends with the pieces line (%s)" % (_announcements[_announcements.size() - 1] if _announcements.size() > 0 else "<none>"))
	_check_fits("on a pieces level")
	_saves.call("reset_progress")
	await _test_pieces_two_star_win()


## Level 5 stars by pieces: its stored Kin plus one idle Kin at [2, 0], a
## 2-star win played on the real board (final review R2). The result stands
## alone too: "You used 2 pieces. The best is 1." and what brings the next
## star, no "Retry with notes", and neither the screen nor its announcement
## says "point".
func _test_pieces_two_star_win() -> void:
	_section("level 5, a 2-star win by pieces")
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	await _navigate(&"game", {"level_number": 5})
	var board: Control = _screen()
	if board == null or not board.has_method(&"play_solution_step"):
		_check(false, "the board of level 5 is shown")
		return
	board.call("play_solution_step")
	_check(bool(board.call("place_operator_at", Vector2i(2, 0), GameTypes.OpType.ADDER, Vector2i.RIGHT)),
		"an idle Kin is placed at [2, 0]")
	board.call("start_pulse")
	board.call("skip_replay")
	var session: GameSession = _events.get("current_session") as GameSession
	_check(session != null and session.is_finished and session.outcome == &"win" and session.stars == 2,
		"the stored Kin plus one idle Kin is a 2-star win (%s)" % (str(session.stars) if session != null else "?"))
	var params: Dictionary = board.call("level_complete_params")
	_announcements.clear()
	await _navigate(&"level_complete", params)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check(_find("WhatWentWrong") == null, "no What happened page")
	var retry_notes: Node = _find("RetryMistakesButton")
	_check(retry_notes == null or not (retry_notes as Control).is_visible_in_tree(), "no Retry with notes")
	_check_pieces_result("on a 2-star pieces win", PIECES_TWO_STAR_LINES)
	for text: String in _announcements:
		_check(not text.to_lower().contains("point"), "no point text in the announcement ('%s')" % text)
	_check(_announcements.size() > 0 and _announcements[_announcements.size() - 1].ends_with(" ".join(PIECES_TWO_STAR_LINES)),
			"the announcement ends with what was used and what brings the next star")
	_check_fits("on a 2-star pieces win")
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")


## The result of a won level that stars by pieces, whatever the form: the
## stars and `lines` ("Par", then "StarHint") stand alone in the panel, whole
## in the window and centred, and nothing else is written but the level, the
## heading and the buttons: no tab, no page, no score, no table, no time.
func _check_pieces_result(where: String, lines: PackedStringArray) -> void:
	if _compact and not where.begins_with("sideways"):
		where += " at 960x540"
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown %s" % where)
		return
	var ids: Array = screen.call(&"tab_ids")
	_check(ids.is_empty() and screen.call(&"current_tab") == &"", "no tabs %s (%s)" % [where, str(ids)])
	for gone: String in ["Score", "Best", "SummaryBody", "WhatWentWrong", "Points", "Breakdown", "WaveTimes", "NoMistakes", "NoDetails"]:
		_check(_find(gone) == null, "no %s %s" % [gone, where])
	for hidden: String in ["TabArea", "Trace"]:
		var part: Control = _find(hidden) as Control
		_check(part == null or not part.is_visible_in_tree(), "no %s on screen %s" % [hidden, where])
	var view: Rect2 = root.get_visible_rect()
	var stars: Control = _find("Stars") as Control
	_check(stars != null and stars.is_visible_in_tree() and _shown_part(stars, view).is_equal_approx(stars.get_global_rect()), "the stars are whole on screen %s" % where)
	var written: Array[String] = []
	for index: int in lines.size():
		var label: Label = _find(["Par", "StarHint"][index]) as Label
		_check(label != null and label.is_visible_in_tree() and label.text == lines[index],
				"it says '%s' %s (%s)" % [lines[index], where, label.text if label != null else "<none>"])
		if label == null:
			continue
		written.append(label.text)
		_check(_shown_part(label, view).is_equal_approx(label.get_global_rect()), "'%s' is whole on screen %s (%s)" % [lines[index], where, str(label.get_global_rect())])
		# The type may give way to the window, never under what it is at 100 %:
		# the stars give way with it.
		var least: int = int(UiStyle.TYPE_SCALE[&"body"][0])
		_check(label.get_theme_font_size(&"font_size") >= least, "'%s' is no smaller than at font scale 1.0 %s (%d px, least %d)" % [lines[index], where, label.get_theme_font_size(&"font_size"), least])
		# One line where the panel has the room for it.
		var room: float = (_find("OutcomeScroll") as Control).size.x if _find("OutcomeScroll") != null else (_find("Outcome") as Control).size.x
		var wide: float = LevelComplete._text_width(label, lines[index])
		_check(label.get_line_count() == 1 or wide + 2.0 > room, "'%s' is one line %s (%d lines; %.0f px in %.0f)" % [lines[index], where, label.get_line_count(), wide, room])
	if lines.size() < 2:
		_check(_find("StarHint") == null, "nothing about a next star %s" % where)
	var panel: Control = _find("Panel") as Control
	_check(stars != null and absf(stars.get_global_rect().get_center().x - panel.get_global_rect().get_center().x) < 1.5, "the outcome stands in the middle %s" % where)
	var texts: Array[String] = []
	_visible_texts(screen, texts)
	for text: String in texts:
		_check(not text.to_lower().contains("point") and not text.to_lower().contains("score"), "no score on the screen %s ('%s')" % [where, text])


## The part of `control` that its window and every scroll region around it
## let through.
func _shown_part(control: Control, view: Rect2) -> Rect2:
	var shown: Rect2 = control.get_global_rect().intersection(view)
	var node: Node = control.get_parent()
	while node != null and node != _screen():
		if node is ScrollContainer:
			shown = shown.intersection((node as Control).get_global_rect())
		node = node.get_parent()
	return shown


## Every visible Label's and Button's text under `node`, and its accessible
## name and description.
func _visible_texts(node: Node, out: Array[String]) -> void:
	var control: Control = node as Control
	if control != null and control.is_visible_in_tree():
		if control is Label:
			out.append((control as Label).text)
		elif control is Button:
			out.append((control as Button).text)
		if not control.accessibility_name.is_empty():
			out.append(control.accessibility_name)
		if not control.accessibility_description.is_empty():
			out.append(control.accessibility_description)
	for child: Node in node.get_children():
		_visible_texts(child, out)


## The pattern block of a pattern without operators: no PatternStrip, the
## pattern pictogram (a kind no mistake row uses), its name, the points line
## when `with_points`, the change, the accessible name, and no mistake row's
## advice repeated in it.
func _check_pattern_block(where: String, pattern: Dictionary, with_points: bool = true) -> void:
	if _compact:
		where += " at 960x540"
	var row: Control = _find("MissedPattern") as Control
	_check(row != null and row.is_visible_in_tree(), "the pattern block is shown %s" % where)
	if row == null:
		return
	var name: String = str(pattern.get("name", ""))
	_check(row.find_child("PatternStrip", true, false) == null, "no operator strip for a pattern without operators %s" % where)
	var icon: Control = row.find_child("PatternIcon", true, false) as Control
	_check(icon != null and icon.is_visible_in_tree() and icon.size.x > 0.0, "a pictogram stands in for the strip %s" % where)
	if icon != null:
		var icon_kind: String = str(icon.get(&"kind"))
		_check(icon_kind == MistakePictogram.KIND_PATTERN, "the pattern pictogram (%s) %s" % [icon_kind, where])
		var shared: bool = false
		var page: Node = _find("WhatWentWrong")
		var index: int = 1
		while page != null and page.find_child("Mistake%d" % index, true, false) != null:
			var mistake: Node = page.find_child("Mistake%d" % index, true, false)
			var picture: Node = mistake.find_child("Pictogram", true, false)
			if picture != null and str(picture.get(&"kind")) == icon_kind:
				shared = true
			var tip: Label = mistake.find_child("Try", true, false) as Label
			if tip != null and str(row.accessibility_name).contains(tip.text):
				shared = true
			index += 1
		_check(not shared, "no mistake row shares the pattern's pictogram or advice %s" % where)
	var name_label: Label = row.find_child("PatternName", true, false) as Label
	_check(name_label != null and name_label.text == name, "the name is '%s' %s (got '%s')" % [
		name, where, name_label.text if name_label != null else "?"])
	var points: Label = row.find_child("PatternPoints", true, false) as Label
	if with_points:
		_check(points != null and points.text.begins_with("About "), "the points are shown %s" % where)
	else:
		_check(points == null, "no points line for a pattern without points %s" % where)
	var change: Label = row.find_child("PatternChange", true, false) as Label
	var screen: Control = _screen()
	if change != null and not bool(screen.call(&"is_card_open", row)):
		_check(not change.is_visible_in_tree() and _cue_text(row).begins_with("Show what to try"),
				"the pattern's change is hidden until the block is opened %s (cue '%s')" % [where, _cue_text(row)])
		_check(not str(row.accessibility_name).contains(change.text), "the block's name does not hold the change %s" % where)
		screen.call(&"set_card_open", row, true)
		await _frames(3)
		_check(_announced == change.text, "opening the block announces the change %s ('%s')" % [where, _announced])
	_check(change != null and change.is_visible_in_tree() and change.text == str(pattern.get("change", "")), "the change is shown %s ('%s')" % [where, change.text if change != null else "?"])
	_check(change != null and str(row.accessibility_description).begins_with("Open. " + change.text), "the open block's description holds the change %s ('%s')" % [where, row.accessibility_description])
	_check(str(row.accessibility_name).begins_with("A pattern to try: %s" % name), "the accessible name ('%s')" % row.accessibility_name)
	var view: Rect2 = root.get_visible_rect()
	_check(row.get_global_rect().size.x <= view.size.x + 1.0, "the block is no wider than the window %s" % where)


func _test_pattern_without_operators() -> void:
	_section("a pattern without operators")
	var session: GameSession = _perfect_turn_session()
	# Exact rule (2026-12-17): the spoilt play delivers more than the Observer
	# asks, which ends the try as incomplete, so it is no win; its pattern is
	# still the perfect turn (as in test_missed_pattern).
	_check(session.outcome != &"win" and session.stars == 0, "a try that did not win (%s, %d stars)" % [session.outcome, session.stars])
	var params: Dictionary = _params(session, true)
	var pattern: Dictionary = (params["analysis"] as Dictionary).get("pattern", {})
	_check(str(pattern.get("kind", "")) == MissedPattern.KIND_PERFECT and (pattern.get("sequence", [0]) as Array).is_empty(),
			"the analysis names a perfect turn without operators (%s)" % str(pattern.get("kind", "")))
	_check(int(pattern.get("mistake", 0)) >= 1 and str(pattern.get("change", "")).begins_with("Note "),
			"the perfect turn points to its mistake row ('%s')" % str(pattern.get("change", "")))
	await _navigate(&"level_complete", params)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check(screen.call(&"current_tab") == &"mistakes", "a try that did not win opens on What happened")
	await _check_pattern_block("at font scale 1.0", pattern)
	_check_fits("with a pattern without operators")
	var announcement: String = str(screen.call(&"_announcement"))
	var pattern_title: String = str(pattern.get("text", "@")).trim_suffix(str(pattern.get("change", ""))).strip_edges()
	_check(announcement.contains(pattern_title) and not announcement.contains("Make turn 3 perfect"),
			"the announcement names the pattern ('%s') and does not repeat the perfect-turn advice" % pattern_title)
	_check(not announcement.contains(str(pattern.get("change", "@"))) and announcement.ends_with("Each card opens for what to try."),
			"the announcement leaves the pattern's change to its card")
	# The block opens and closes with Confirm like a mistake card.
	var block: Control = _find("MissedPattern") as Control
	var change: Label = _advice_label(block) if block != null else null
	if block != null and change != null:
		block.grab_focus()
		await _frames(2)
		await _tap(&"ui_accept")
		_check(not change.is_visible_in_tree() and str(block.accessibility_description).begins_with("Closed."),
				"Confirm closes the focused pattern block ('%s')" % block.accessibility_description)
		await _tap(&"ui_accept")
		_check(change.is_visible_in_tree() and _announced == change.text, "Confirm opens it again and announces the change ('%s')" % _announced)
		await _open_all_cards()
		_check(_all_cards_open(), "every card is open")
		_check_fits("with a pattern and every card open")


## The other kinds without operators, once each: denser particles and fewer
## operators (the old Close Call board spoilt), near miss (made up: no shipped solution earns
## it), and a failure's pattern without points (level 61 with its Tide moved
## early).
func _test_other_pattern_kinds() -> void:
	_section("the other patterns without operators")
	var cases: Array = [
		[MissedPattern.KIND_VALUE, _short_value_params(), true],
		[MissedPattern.KIND_EFFICIENCY, _params(_spoilt_session(_close_call_board(), 2, 0), true), true],
	]
	var near: Dictionary = _params(_spoilt_session(_close_call_board(), 2, 0), true)
	var near_pattern: Dictionary = {"kind": MissedPattern.KIND_NEAR_MISS, "id": "", "name": MissedPattern.NAME_NEAR_MISS,
		"sequence": [], "wave": -1, "points": 200, "points_text": "about 200 more points", "turns": [],
		"change": MissedPattern.near_miss_text()}
	near_pattern["text"] = MissedPattern.spoken(near_pattern)
	(near["analysis"] as Dictionary)["pattern"] = near_pattern
	cases.append([MissedPattern.KIND_NEAR_MISS, near, true])
	var early: GameSession = _tide_moved_early_session()
	_check(early.outcome != &"win", "level 61 with its Tide moved early loses (%s)" % early.outcome)
	cases.append([MissedPattern.KIND_SEQUENCE, _params(early, true), false])
	for case: Array in cases:
		var params: Dictionary = case[1]
		var pattern: Dictionary = (params["analysis"] as Dictionary).get("pattern", {})
		_check(str(pattern.get("kind", "")) == str(case[0]), "the analysis names a '%s' pattern (got '%s')" % [case[0], pattern.get("kind", "")])
		await _navigate(&"level_complete", params)
		if _screen() == null:
			_check(false, "the result screen is shown")
			continue
		await _frames(2)
		if str(case[0]) == MissedPattern.KIND_EFFICIENCY:
			var stars: int = int(params["stars"])
			_check(params["outcome"] == &"win" and stars > 0 and stars < 3, "the efficiency try is a win below 3 stars (%s, %d stars)" % [params["outcome"], stars])
			_check(_screen().call(&"current_tab") == &"mistakes", "a win below 3 stars opens on What happened")
		var where: String = "for '%s'" % str(case[0])
		if (pattern.get("sequence", []) as Array).is_empty():
			await _check_pattern_block(where, pattern, bool(case[2]))
		else:
			var row: Control = _find("MissedPattern") as Control
			_check(row != null and row.is_visible_in_tree() and row.find_child("PatternStrip", true, false) != null, "the strip is shown %s" % where)
			_check(row != null and row.find_child("PatternPoints", true, false) == null, "no points line without points %s" % where)
			# The name is the title; the change follows once the block is open:
			# together they are the pattern's whole spoken text.
			if row != null:
				_screen().call(&"set_card_open", row, true)
				await _frames(3)
			var change: Label = _advice_label(row) if row != null else null
			var whole: String = ("%s %s" % [row.accessibility_name, change.text if change != null else ""]).strip_edges() if row != null else "?"
			_check(row != null and whole == str(pattern.get("text", "")) and not whole.contains("more points"),
					"the accessible name and the opened change have no points %s ('%s')" % [where, whole])
			_check(row != null and change != null and change.is_visible_in_tree() and str(row.accessibility_description).contains(change.text),
					"the opened block shows and describes its change %s" % where)
		_check_fits(where)


## The saved best is the best WIN, and a try that was not won can score more
## (level 61 with its Tide moved early: 6,650 against the stored line's
## 6,450). "Score 6,650. Best score 6,450." read as a new best that the line
## beside it denied: there the best is not written, on either tab, and
## nothing announced names it. A lost try under the best win keeps both
## sentences. `-- --best` runs this pass alone.
func _test_lost_try_above_best() -> void:
	_section("a lost try that scored more than the best win")
	var won: GameSession = _won_session(61)
	var best: int = int(_saves.call(&"get_best_score", 61))
	var early: GameSession = _tide_moved_early_session()
	_check(best == won.score and early.outcome != GameTypes.OUTCOME_WIN and early.score > best,
			"level 61: its win is saved with %d, the try with its Tide moved early is lost (%s) with %d" % [best, early.outcome, early.score])
	var idle: GameSession = _failed_session(61)
	_check(idle.outcome != GameTypes.OUTCOME_WIN and idle.score < best, "level 61 with nothing placed is lost with %d" % idle.score)
	for session: GameSession in [early, idle]:
		# What the board hands over: the saved best (the best win).
		var params: Dictionary = _params(session, true)
		params["best_score"] = best
		_announcements.clear()
		await _navigate(&"level_complete", params)
		await _frames(3)
		var screen: Control = _screen()
		var score_label: Label = _find("Score") as Label
		if screen == null or score_label == null:
			_check(false, "the result of a lost try shows its score")
			continue
		var above: bool = session.score > best
		var where: String = "lost with %d, best win %d" % [session.score, best]
		var alone: String = "Score %s" % I18n.group_digits(session.score)
		var both: String = "%s. Best score %s." % [alone, I18n.group_digits(best)]
		_check(HeldText.whole(score_label).replace("\n", " ") == (alone if above else both), "%s: the line is '%s' (got '%s')" % [where, alone if above else both, HeldText.whole(score_label).replace("\n", " ")])
		var texts: Array[String] = []
		for tab: Variant in screen.call(&"tab_ids"):
			screen.call(&"open_tab", tab)
			await _frames(2)
			_visible_texts(screen, texts)
		var named: PackedStringArray = PackedStringArray()
		for text: String in texts:
			if text.contains("Best") and not named.has(text):
				named.append(text)
		_check(named.is_empty() == above, "%s: a best is written on %s tab (%s)" % [where, "no" if above else "a", " | ".join(named)])
		var heard: PackedStringArray = PackedStringArray()
		for text: String in _announcements:
			if text.contains("Best") or text.contains(I18n.group_digits(best)):
				heard.append(text)
		_check(not _announcements.is_empty() and heard.is_empty(), "%s: the screen is announced (%d text(s)) and names no best score (%s)" % [where, _announcements.size(), " | ".join(heard)])
		_check_fits(where)


## A wrong measurement while the screen opens (seen once on a busy computer:
## a short level's result with all its type at the last floor) does not leave
## the type small. Part of `-- --best`.
func _test_type_grows_back() -> void:
	_section("the type grows back after a wrong first measurement")
	SidewaysMenus.begin_touch()
	for size: Vector2i in [Vector2i(390, 664), Vector2i(320, 460), Vector2i(568, 270), Vector2i(752, 290), Vector2i(844, 390)]:
		await _resize(size)
		for result: Array in [["a best win", _pieces_params(0)], ["a win with a piece too many", _pieces_params(1)],
				["a score win", _params(_won_session(14), true)], ["a lost try", _params(_failed_session(35), true)]]:
			var sizes: Array[int] = []
			for wrong: bool in [false, true]:
				await _navigate(&"level_complete", (result[1] as Dictionary).duplicate(true))
				var screen: Control = _screen()
				var heading: Label = _find("Heading") as Label
				if wrong:
					heading.custom_minimum_size.y = 900.0
					screen.call(&"_queue_squeeze")
					await _frames(8)
					heading.custom_minimum_size.y = 0.0
				var guard: int = 0
				while guard < 60 and (guard < 4 or bool(screen.call(&"fit_pending"))):
					guard += 1
					await _frames(1)
				sizes.append(heading.get_theme_font_size(&"font_size"))
			_check(sizes[0] == sizes[1] and sizes[0] > 12, "%s, %s: the heading's type is the same after it (%s)" % [size, result[0], sizes])
	SidewaysMenus.end_touch()
	await _resize(Vector2i(1280, 720))


## Larger type in a landscape window: a lost try's score line breaks after its
## sentence, never inside "Best score 140.", and a win's heading stands on one
## line, so its column shows whole. Part of `-- --best`.
func _test_large_type_landscape() -> void:
	_section("large type in a landscape window")
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1024, 600), Vector2i(1280, 720)]:
		await _resize(size)
		for scale: float in [1.0, 1.2, 1.5, 2.0]:
			_settings.set(&"font_scale", scale)
			_settings.emit_signal(&"setting_changed", &"font_scale", scale)
			await _frames(2)
			var where: String = "%d x %d, font %.1f" % [size.x, size.y, scale]
			var lost: Dictionary = _params(_failed_session(35), true)
			lost["score"] = 140
			lost["best_score"] = 140
			await _navigate(&"level_complete", lost)
			await _frames(6)
			var line: Label = _find("Score") as Label
			_check(line.get_line_count() == 1 or line.text.contains(".\n") and line.get_line_count() == 2, "%s: the score line breaks after its sentence ('%s', %d lines)" % [where, line.text.c_escape(), line.get_line_count()])
			await _navigate(&"level_complete", _params(_won_session(14), true))
			await _frames(6)
			var heading: Label = _find("Heading") as Label
			var column: ScrollContainer = _find("OutcomeScroll") as ScrollContainer
			var over: float = (_find("Outcome") as Control).size.y - column.size.y
			_check(heading.get_line_count() == 1, "%s: the heading is one line (%d)" % [where, heading.get_line_count()])
			if scale <= 1.5:
				_check(over <= 0.5, "%s: the outcome shows whole (%.0f px over)" % [where, over])
	_settings.set(&"font_scale", 1.0)
	_settings.emit_signal(&"setting_changed", &"font_scale", 1.0)
	await _resize(Vector2i(1280, 720))


func _test_large_font_and_contrast() -> void:
	_section("font scale 2.0 and high contrast")
	_settings.call(&"set_font_scale", 2.0)
	_settings.call(&"set_high_contrast", true)
	await _frames(2)
	var session: GameSession = _failed_session(1)
	await _navigate(&"level_complete", _params(session, true))
	await _frames(3)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check_fits("at font scale 2.0 in high contrast")
	for card: Variant in _cards():
		_check((card as Control).size.y >= 43.5, "the closed card %s is at least 44 px tall at font scale 2.0 (%.0f)" % [(card as Control).name, (card as Control).size.y])
	await _open_all_cards()
	_check(_all_cards_open(), "every card is open at font scale 2.0 in high contrast")
	_check_fits("with every card open at font scale 2.0 in high contrast")
	await _ctrl_tab()
	await _frames(2)
	_check(screen.call(&"current_tab") == &"summary", "Ctrl+Tab still switches")
	_check_fits("on the Summary tab at font scale 2.0")
	var win: Dictionary = _params(session, true)
	win["outcome"] = &"win"
	win["stars"] = 2
	win["score"] = 640
	await _navigate(&"level_complete", win)
	await _frames(3)
	_check_fits("on a 2-star win at font scale 2.0")
	await _check_opened_cards_start_on_the_page("on a 2-star win at font scale 2.0 in high contrast")
	await _open_all_cards()
	_check_fits("on a 2-star win with every card open at font scale 2.0")
	var perfect: Dictionary = _params(_perfect_turn_session(), true)
	await _navigate(&"level_complete", perfect)
	await _frames(3)
	await _check_pattern_block("at font scale 2.0", (perfect["analysis"] as Dictionary).get("pattern", {}))
	_check_fits("with a pattern without operators at font scale 2.0")
	await _open_all_cards()
	_check(_all_cards_open(), "every card and the pattern are open at font scale 2.0")
	_check_fits("with the pattern and every card open at font scale 2.0")
	# Normal contrast too (the tab bar and its separations set the width):
	# a failure on both tabs and a 2-star win.
	_settings.call(&"set_high_contrast", false)
	await _frames(2)
	await _navigate(&"level_complete", _params(session, true))
	await _frames(3)
	screen = _screen()
	if screen != null:
		_check_fits("on a failure's What happened at font scale 2.0 in normal contrast")
		await _open_all_cards()
		_check(_all_cards_open(), "every card is open at font scale 2.0 in normal contrast")
		_check_fits("with every card open at font scale 2.0 in normal contrast")
		screen.call(&"open_tab", &"summary")
		await _frames(3)
		_check_fits("on a failure's Summary at font scale 2.0 in normal contrast")
	await _navigate(&"level_complete", win)
	await _frames(3)
	_check_fits("on a 2-star win at font scale 2.0 in normal contrast")
	await _check_opened_cards_start_on_the_page("on a 2-star win at font scale 2.0")
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	await _frames(3)
	_check_fits("after going back to font scale 1.0")


# ----------------------------------------------------------------------------
# Portrait (spec 15.25)
# ----------------------------------------------------------------------------

func _resize(frame: Vector2i) -> void:
	root.size = frame
	await _frames(5)


## THE TAB RING (KEYS in the screen's header; `-- --tab` runs this pass
## alone): Tab and Shift+Tab never reach a stop that says nothing. On the web
## godot-aria gives the focus up where the Tab order ends (FakeFocusExit),
## and the screen then had one stop a lap with no focused control: nothing
## announced, Enter did nothing.
func _test_tab_ring() -> void:
	_section("Tab walks a closed ring (no silent stop)")
	_compact = false
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	await _resize(Vector2i(1280, 720))
	var pieces: Dictionary = await _played_on_board(1)
	_check(bool(pieces.get("by_pieces", false)) and pieces.get("outcome", &"") == GameTypes.OUTCOME_WIN, "level 1 is won on the board and stars by pieces")
	var won: Dictionary = _params(_won_session(14), true)
	var lost_session: GameSession = _failed_session(12)
	var lost: Dictionary = _params(lost_session, true)
	lost["attempt_record"] = lost_session.get_attempt_record()
	var kinds: Array = [["a won pieces level (1)", pieces], ["a won score level (14)", won], ["a lost level with notes (12)", lost]]
	var exit: FakeFocusExit = FakeFocusExit.new()
	exit.name = "FakeFocusExit"
	exit.scene = _main
	root.add_child(exit)
	root.move_child(exit, 0)
	for frame: Vector2i in TAB_RING_FRAMES:
		if frame == TAB_RING_SIDEWAYS:
			SidewaysMenus.begin_touch()
		await _resize(frame)
		_check((UiStyle.form() == UiStyle.FORM_SIDEWAYS) == (frame == TAB_RING_SIDEWAYS) and UiStyle.portrait_form() == (frame.y > frame.x),
				"%dx%d is laid out %s" % [frame.x, frame.y, UiStyle.form()])
		for kind: Array in kinds:
			await _check_tab_ring("%dx%d, %s" % [frame.x, frame.y, kind[0]], kind[1], exit)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_settings.call(&"set_language", &"he")
	await _frames(4)
	await _check_tab_ring("1280x720 in Hebrew, a lost level with notes (12)", lost, exit)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	exit.queue_free()
	await _navigate(&"level_complete", lost)


## THE WHOLE PAGE (AriaSupport): the result screen was not alone. The first
## screen, the title and the level list name no Tab neighbours, so on the web
## the addon gave the focus up at the end of each lap there too. The game is
## all there is on its page, and AriaSupport sets the addon's own switch that
## keeps Tab in it.
func _test_tab_stays_in_the_game() -> void:
	_section("Tab stays in the game on every screen")
	await _resize(Vector2i(1280, 720))
	var addon: Node = root.get_node_or_null(^"GodotARIA")
	_check(addon != null and &"application_mode" in addon, "the addon's node is there and has the switch")
	if addon == null:
		return
	var exit: FakeFocusExit = FakeFocusExit.new()
	exit.name = "FakeFocusExit"
	exit.scene = _main
	exit.addon = addon
	root.add_child(exit)
	root.move_child(exit, 0)
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	# Without the switch: the fault.
	addon.set(&"application_mode", false)
	var left: int = await _tab_laps("the title without the switch", &"title", {}, exit, false)
	_check(left > 0, "without the switch the keyboard leaves the title at the end of a lap (%d time(s))" % left)
	# The game's own node sets it, as on the web.
	var support: Node = AriaSupport.new()
	root.add_child(support)
	await _frames(2)
	_check(addon.get(&"application_mode") == true, "AriaSupport sets the addon's switch")
	await _tab_laps("the first screen", &"splash", {}, exit, true)
	await _tab_laps("the title of a new save", &"title", {}, exit, true)
	_saves.call("record_result", 1, 100, 3)
	await _tab_laps("the title with a star", &"title", {}, exit, true)
	# THE LAP RULES can fail: a control that names itself as its Tab neighbour
	# keeps the focus (the stand-in counts no exit and a control always has
	# it, so the check above passes), and each of the three rules says so.
	await _tab_laps("the title with a stuck control", &"title", {}, exit, false, _stick_settings_button)
	var rules: Dictionary[String, bool] = {"left the focus on SettingsButton": false, "does not come round": false, "meets other stops": false}
	for fault: String in _lap_faults:
		for rule: String in rules:
			rules[rule] = rules[rule] or fault.contains(rule)
	_check(not rules.values().has(false), "a control that names itself as its Tab neighbour breaks each of the three lap rules (%d fault(s): %s)" % [_lap_faults.size(), str(rules)])
	await _tab_laps("the level list", &"level_select", {}, exit, true)
	await _tab_laps("Settings", &"settings", {}, exit, true)
	await _tab_laps("the board of level 1", &"game", {"level_number": 1}, exit, true)
	SidewaysMenus.begin_touch()
	await _resize(TAB_RING_SIDEWAYS)
	await _tab_laps("the title on a phone held sideways", &"title", {}, exit, true)
	await _tab_laps("the level list on a phone held sideways", &"level_select", {}, exit, true)
	await _resize(Vector2i(390, 664))
	SidewaysMenus.end_touch()
	await _tab_laps("the title upright", &"title", {}, exit, true)
	await _resize(Vector2i(1280, 720))
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	support.queue_free()
	exit.queue_free()
	addon.set(&"application_mode", false)
	_saves.call("reset_progress")
	await _frames(2)


## Two laps of Tab and one of Shift+Tab on `screen`. Returns how often the
## keyboard left the game; with `checked` that, and a press after which no
## control has the focus, fails. With the addon's switch on the stand-in can
## count no exit any more, so "some control has the focus" alone would pass a
## Tab that sticks on one control. So, where more than one control of the
## screen takes the focus, `checked` also holds the walk against THE LAP
## RULES (lap_problems()); `_lap_faults` keeps what the last walk broke.
## `spoil`, when given, is called once the screen stands, before the first
## press (a test of this check itself).
func _tab_laps(where: String, screen: StringName, params: Dictionary, exit: FakeFocusExit, checked: bool, spoil: Callable = Callable()) -> int:
	await _navigate(screen, params)
	await _frames(8)
	if spoil.is_valid():
		spoil.call()
	var stops: int = exit.focus_list().size()
	exit.exits = 0
	var none: int = 0
	var names: Dictionary[int, String] = {}
	var start: int = _focus_stop(names)
	var forward: PackedInt64Array = PackedInt64Array()
	for press: int in 2 * maxi(stops, 1) + 2:
		await _tap(&"ui_focus_next")
		forward.append(_focus_stop(names))
	# A lap back is as long as the stops that Tab met, and one more.
	var met: Dictionary[int, bool] = {}
	for stop: int in PackedInt64Array([start]) + forward:
		if stop != 0:
			met[stop] = true
	var backward: PackedInt64Array = PackedInt64Array()
	for press: int in maxi(maxi(stops, 1), met.size()) + 1:
		await _tap(&"ui_focus_prev")
		backward.append(_focus_stop(names))
	for stop: int in forward + backward:
		if stop == 0:
			none += 1
	_lap_faults = lap_problems(start, forward, backward, names) if stops > 1 else PackedStringArray()
	if checked:
		var shown: StringName = _main.get(&"current_screen_id")
		_check(shown == screen and stops >= 1 and exit.exits == 0 and none == 0,
				"%s: %d stops, Tab and Shift+Tab never leave the game (left %d time(s), no control focused %d time(s), screen '%s')" % [where, stops, exit.exits, none, shown])
		var back_met: Dictionary[int, bool] = {}
		for stop: int in backward:
			if stop != 0:
				back_met[stop] = true
		_check(_lap_faults.is_empty(), "%s: no press of Tab or Shift+Tab leaves the focus where it was, Tab comes round to its first stop, Shift+Tab meets the stops that Tab meets (%s)" %
				[where, "Tab meets %d, Shift+Tab %d, %d fault(s)" % [met.size(), back_met.size(), _lap_faults.size()] if stops > 1 else "one stop: nothing to walk"])
		for fault: String in _lap_faults:
			print("        %s" % fault)
	return exit.exits


## Spoils the open title for the test of THE LAP RULES themselves: its
## Settings button names itself as its Tab neighbour, so Tab sticks on it.
func _stick_settings_button() -> void:
	var button: Control = _find("SettingsButton") as Control
	if button != null:
		button.focus_next = button.get_path_to(button)


## The control that has the focus now as a number (its instance id; 0 = no
## control has it), with its name noted in `names`.
func _focus_stop(names: Dictionary[int, String]) -> int:
	var owner: Control = root.gui_get_focus_owner()
	if owner == null:
		return 0
	var id: int = owner.get_instance_id()
	if not names.has(id):
		names[id] = str(owner.name)
	return id


## THE LAP RULES of a screen where more than one control takes the focus.
## `start` is the stop that had the focus before the first press (0 = none),
## `forward` the stop after each press of Tab, `backward` the stop after each
## press of Shift+Tab that followed (stops as _focus_stop() gives them).
## Returns what the walk broke, as readable lines (empty = all good):
##   (a) no press leaves the focus on the control it was on;
##   (b) Tab comes round: the first stop (`start`, or the stop of the first
##       press where the screen opened with no focus) is met again within as
##       many presses as Tab meets distinct stops;
##   (c) Shift+Tab meets the same set of stops as Tab.
static func lap_problems(start: int, forward: PackedInt64Array, backward: PackedInt64Array, names: Dictionary[int, String]) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var label: Callable = func(stop: int) -> String: return str(names.get(stop, "<none>"))
	# (a)
	var before: int = start
	for i: int in forward.size():
		if forward[i] != 0 and forward[i] == before:
			out.append("press %d of Tab left the focus on %s" % [i + 1, label.call(before)])
		before = forward[i]
	for i: int in backward.size():
		if backward[i] != 0 and backward[i] == before:
			out.append("press %d of Shift+Tab left the focus on %s" % [i + 1, label.call(before)])
		before = backward[i]
	# (b)
	var walk: PackedInt64Array = PackedInt64Array([start]) + forward if start != 0 else forward
	var tab_stops: Array[int] = []
	for stop: int in walk:
		if stop != 0 and not tab_stops.has(stop):
			tab_stops.append(stop)
	var round_at: int = -1
	for i: int in range(1, walk.size()):
		if walk[i] == walk[0]:
			round_at = i
			break
	if walk.is_empty() or walk[0] == 0 or round_at < 0 or round_at > tab_stops.size():
		var line: PackedStringArray = PackedStringArray()
		for stop: int in walk.slice(0, tab_stops.size() + 2):
			line.append(label.call(stop))
		out.append("Tab does not come round to its first stop within its %d stops (%s; the walk begins %s)" % [tab_stops.size(),
				"met again after %d presses" % round_at if round_at > 0 else "never met again", ", ".join(line)])
	# (c)
	var back_stops: Array[int] = []
	for stop: int in backward:
		if stop != 0 and not back_stops.has(stop):
			back_stops.append(stop)
	var tab_only: PackedStringArray = PackedStringArray()
	for stop: int in tab_stops:
		if not back_stops.has(stop):
			tab_only.append(label.call(stop))
	var back_only: PackedStringArray = PackedStringArray()
	for stop: int in back_stops:
		if not tab_stops.has(stop):
			back_only.append(label.call(stop))
	if not tab_only.is_empty() or not back_only.is_empty():
		out.append("Shift+Tab meets other stops than Tab (%d against %d; only Tab: %s; only Shift+Tab: %s)" % [back_stops.size(), tab_stops.size(),
				", ".join(tab_only) if not tab_only.is_empty() else "none", ", ".join(back_only) if not back_only.is_empty() else "none"])
	return out


## One result screen's ring: see _test_tab_ring().
func _check_tab_ring(where: String, params: Dictionary, exit: FakeFocusExit) -> void:
	await _navigate(&"level_complete", params)
	# The parts that never scroll fit themselves over a few frames.
	await _frames(8)
	var screen: Control = _screen()
	if screen == null or not screen.has_method(&"primary_button"):
		_check(false, "%s: the result screen is shown" % where)
		return
	var start: Control = root.gui_get_focus_owner()
	_check(start != null and start == screen.call(&"primary_button"), "%s: the screen opens on its main button (%s)" % [where, _focus_name()])
	var stops: Array[Control] = exit.focus_list()
	var names: PackedStringArray = PackedStringArray()
	for stop: Control in stops:
		names.append(str(stop.name))
	_check(stops.size() >= 3 and stops.has(start), "%s: %d controls take the focus (%s)" % [where, stops.size(), ", ".join(names)])
	if start == null or stops.size() < 2:
		return
	exit.exits = 0
	# Two laps of Tab.
	var silent: PackedStringArray = PackedStringArray()
	var laps: Array[PackedStringArray] = [PackedStringArray(), PackedStringArray()]
	for lap: int in 2:
		for i: int in stops.size():
			laps[lap].append(await _tab_stop(&"ui_focus_next", silent))
	_check(silent.is_empty(), "%s: no stop of Tab is silent in two laps (%s)" % [where, "; ".join(silent)])
	var reached: bool = true
	for stop: String in names:
		reached = reached and laps[0].count(stop) == 1
	_check(root.gui_get_focus_owner() == start and laps[0] == laps[1] and reached,
			"%s: both laps of Tab take every stop once and come round to %s (%s | %s)" % [where, start.name, ", ".join(laps[0]), ", ".join(laps[1])])
	# One lap of Shift+Tab: it ends where it began.
	silent = PackedStringArray()
	var back: PackedStringArray = PackedStringArray()
	for i: int in stops.size():
		back.append(await _tab_stop(&"ui_focus_prev", silent))
		if root.gui_get_focus_owner() == start:
			break
	_check(silent.is_empty(), "%s: no stop of Shift+Tab is silent (%s)" % [where, "; ".join(silent)])
	var once: bool = true
	for stop: String in back:
		once = once and back.count(stop) == 1 and names.has(stop)
	_check(root.gui_get_focus_owner() == start and once, "%s: Shift+Tab comes round to %s (%s)" % [where, start.name, ", ".join(back)])
	_check(exit.exits == 0, "%s: the keyboard never left the game (%d time(s))" % [where, exit.exits])
	# Every stop names both neighbours, so no end of the order is left open.
	var open_ends: PackedStringArray = PackedStringArray()
	for stop: Control in exit.focus_list():
		for side: StringName in [&"focus_next", &"focus_previous"]:
			var path: NodePath = stop.get(side)
			var to: Control = stop.get_node_or_null(path) as Control if not path.is_empty() else null
			if to == null or not to.is_visible_in_tree() or to.focus_mode != Control.FOCUS_ALL:
				open_ends.append("%s.%s" % [stop.name, side])
	_check(open_ends.is_empty(), "%s: every stop names a shown control before and after it (%s)" % [where, ", ".join(open_ends)])


## One press of `action` (Tab or Shift+Tab). Returns the name of the control
## that has the focus then ("<none>" when none has); a stop that says nothing
## (no focused control, or one that is neither a button with an accessible
## name nor announced on taking the focus) goes into `silent`.
func _tab_stop(action: StringName, silent: PackedStringArray) -> String:
	var from: String = _focus_name()
	_announcements.clear()
	await _tap(action)
	var now: Control = root.gui_get_focus_owner()
	if now == null:
		silent.append("no control has the focus after %s" % from)
		return "<none>"
	var named: bool = now is BaseButton and not str(now.accessibility_name).strip_edges().is_empty()
	var announced: bool = false
	for text: String in _announcements:
		announced = announced or not text.strip_edges().is_empty()
	if not named and not announced:
		silent.append("%s (%s) says nothing" % [now.name, now.get_class()])
	return str(now.name)


## The result params the real board gives for `level_number` won with its
## stored solution.
func _played_on_board(level_number: int) -> Dictionary:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	await _navigate(&"game", {"level_number": level_number})
	var board: Control = _screen()
	if board == null or not board.has_method(&"play_solution_step"):
		_check(false, "the board of level %d is shown" % level_number)
		return {}
	var session: GameSession = _events.get("current_session") as GameSession
	var guard: int = 0
	while session != null and not session.is_finished and guard < 20:
		board.call("play_solution_step")
		board.call("start_pulse")
		board.call("skip_replay")
		session = _events.get("current_session") as GameSession
		guard += 1
	return board.call("level_complete_params")


## godot-aria (header): each Button, Range and Label of a menu screen
## has one addon node, never two (a control moved with remove_child() /
## add_child() gets a second one as it enters the tree again).
func _test_aria_one_node_each() -> void:
	_section("godot-aria: one node per control")
	_compact = false
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	node_added.connect(_attach_fake_module)
	var failure: Dictionary = _params(_failed_session(1), true)
	var win: Dictionary = {"level_number": 1, "outcome": &"win", "score": 900, "stars": 3, "best_score": 900,
		"analysis": {"full_score": true, "mistakes": [], "markers": []}}
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), PORTRAIT_FRAMES[0], PORTRAIT_FRAMES[1]]:
		await _resize(frame)
		for params: Dictionary in [failure, win]:
			var what: String = "%dx%d, %s" % [frame.x, frame.y, "a win" if params == win else "a failure"]
			await _navigate(&"level_complete", params)
			_check(_controls_with_extra_nodes().is_empty(), "%s: every control has one addon node (twice: %s)" % [what, str(_controls_with_extra_nodes())])
			# A resize within the form arranges the footer again.
			await _resize(frame + Vector2i(40, 0))
			_check(_controls_with_extra_nodes().is_empty(), "%s, resized: every control has one addon node (twice: %s)" % [what, str(_controls_with_extra_nodes())])
			await _resize(frame)
			var retry: Button = _find("RetryButton") as Button
			var levels: Button = _find("LevelSelectButton") as Button
			_check(retry != null and _modules_of(retry) == 1 and levels != null and _modules_of(levels) == 1,
				"%s: Retry and Level select have one node each (%d, %d)" % [what, _modules_of(retry), _modules_of(levels)])
	# The other menus move controls too: the language flags into lines and
	# the key hint of Settings, the lines of the title and of the level list.
	for screen: StringName in [&"title", &"level_select", &"settings"]:
		for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), PORTRAIT_FRAMES[0], PORTRAIT_FRAMES[1]]:
			await _resize(frame)
			await _navigate(screen)
			_check(_controls_with_extra_nodes().is_empty(), "%s at %dx%d: every control has one addon node (twice: %s)" % [screen, frame.x, frame.y, str(_controls_with_extra_nodes())])
			await _resize(frame - Vector2i(40, 0))
			_check(_controls_with_extra_nodes().is_empty(), "%s at %dx%d, 40 px narrower: every control has one addon node (twice: %s)" % [screen, frame.x, frame.y, str(_controls_with_extra_nodes())])
	# The flags of an open Settings page: two lines, one row, and again.
	await _resize(PORTRAIT_FRAMES[0])
	await _navigate(&"settings")
	var lines: Array[int] = []
	for width: int in [390, 430, 390, 430]:
		await _resize(Vector2i(width, 664))
		var picker: Control = _screen().get(&"_language_picker") as Control
		lines.append((picker.get(&"_lines") as Array).size() if picker != null else -1)
		_check(_controls_with_extra_nodes().is_empty(), "settings, flags in %d lines: every control has one addon node (twice: %s)" % [lines[-1], str(_controls_with_extra_nodes())])
	_check(lines == ([2, 0, 2, 0] as Array[int]), "the flags stood in two lines, then in one row, twice (%s)" % [lines])
	node_added.disconnect(_attach_fake_module)
	await _resize(Vector2i(1280, 720))


func _attach_fake_module(node: Node) -> void:
	if node is FakeAriaModule:
		return
	if node is BaseButton or node is Range or node is Label:
		var module: FakeAriaModule = FakeAriaModule.new()
		module.name = "AccessibleNode"
		node.add_child(module)


## The addon nodes directly under `control` (0 for null).
func _modules_of(control: Node) -> int:
	if control == null:
		return 0
	var count: int = 0
	for child: Node in control.get_children(true):
		if child is FakeAriaModule:
			count += 1
	return count


## The names of the current screen's Buttons, Ranges and Labels with more
## than one addon node.
func _controls_with_extra_nodes() -> PackedStringArray:
	var extra: PackedStringArray = PackedStringArray()
	var screen: Control = _screen()
	if screen == null:
		return extra
	for node: Node in screen.find_children("*", "Control", true, false):
		if (node is BaseButton or node is Range or node is Label) and _modules_of(node) > 1:
			extra.append("%s x%d" % [node.name, _modules_of(node)])
	return extra


## The result screen upright (see the header). `-- --portrait` runs this
## pass alone.
func _test_portrait() -> void:
	_section("portrait (spec 15.25)")
	_compact = false
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	await _resize(Vector2i(1280, 720))
	var session: GameSession = _failed_session(1)
	var params: Dictionary = _params(session, true)
	await _navigate(&"level_complete", params)
	var screen: Control = _screen()
	screen.call(&"open_tab", &"summary")
	await _frames(2)
	await _resize(PORTRAIT_FRAMES[0])
	_check(UiStyle.portrait_form(), "a 390x664 window is the portrait form")
	screen = _screen()
	_check(screen != null and screen.call(&"current_tab") == &"summary", "after the flip the open tab is kept (Summary)")
	_check(_focus_name() == "RetryButton", "after the flip the main button has the focus (%s)" % _focus_name())
	_check(_find("OutcomeScroll") == null, "upright the outcome has no scroll region")
	# reload_params() carries the open tab; setup() honours it.
	screen.call(&"open_tab", &"mistakes")
	await _frames(2)
	var given: Variant = screen.call(&"reload_params")
	var given_ok: bool = given is Dictionary and (given as Dictionary).get("tab", &"") == &"mistakes" \
			and int((given as Dictionary).get("level_number", 0)) == 1 and (given as Dictionary).has("analysis")
	_check(given_ok, "reload_params() has the screen's params and the open tab")
	screen.call(&"open_tab", &"summary")
	await _frames(2)
	given = screen.call(&"reload_params")
	_check(given is Dictionary and (given as Dictionary).get("tab", &"") == &"summary", "reload_params() names Summary when it is open")
	var with_tab: Dictionary = params.duplicate(true)
	with_tab["tab"] = &"summary"
	await _navigate(&"level_complete", with_tab)
	_check(_screen().call(&"current_tab") == &"summary", "setup() opens the tab it is given (a failure on Summary)")
	_screen().call(&"open_tab", &"mistakes")
	await _frames(2)
	await _resize(Vector2i(1280, 720))
	_check(not UiStyle.portrait_form(), "back to landscape at 1280x720")
	_check(_screen().call(&"current_tab") == &"mistakes", "a flip back keeps What happened open")
	_check(_find("OutcomeScroll") != null, "in landscape the outcome column scrolls as before")
	_check(_focus_name() == "RetryButton", "after the flip back the main button has the focus (%s)" % _focus_name())
	await _resize(PORTRAIT_FRAMES[0])
	_check(UiStyle.portrait_form() and _screen().call(&"current_tab") == &"mistakes", "upright again with What happened open")

	# The tabs, the cards and the flip, as in landscape.
	await _test_failure_with_analysis()
	await _test_cards()
	await _test_card_flip()

	var three: Dictionary = {"level_number": 1, "outcome": &"win", "score": 900, "stars": 3, "best_score": 900,
		"analysis": {"full_score": true, "mistakes": [], "markers": []}}
	var two: Dictionary = _params(session, true)
	two["outcome"] = &"win"
	two["stars"] = 2
	two["score"] = 640
	# The win unlocks the next level, so the 2-star footer has Next level and
	# three buttons under it (the scratch save; reset at the start).
	_saves.call(&"record_result", int(two["level_number"]), 640, 2)
	# A 2-star win whose "A pattern to try" has four operators: at font 2.0
	# its strip stands above the text and must shrink to the card's width,
	# never widen the page (the checks of _check_portrait()).
	var long_chain: Array[int] = [GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR, GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER]
	var long_pattern: Dictionary = {"kind": MissedPattern.KIND_SEQUENCE, "id": "", "name": MissedPattern.sequence_name(long_chain),
		"sequence": long_chain, "wave": -1, "points": 200, "points_text": "about 200 more points", "turns": [], "change": ""}
	long_pattern["text"] = MissedPattern.spoken(long_pattern)
	var two_long: Dictionary = two.duplicate(true)
	(two_long["analysis"] as Dictionary)["pattern"] = long_pattern
	var kinds: Array = [["failure", params], ["2-star win", two], ["2-star win, four-operator pattern", two_long], ["3-star win", three]]
	for language: StringName in [&"en", &"he", &"ru"]:
		if language != &"en":
			_settings.call(&"set_language", language)
			await _frames(4)
		for frame: Vector2i in PORTRAIT_FRAMES:
			await _resize(frame)
			for scale: float in [1.0, 2.0]:
				_settings.call(&"set_font_scale", scale)
				await _frames(2)
				for kind: Array in kinds:
					await _navigate(&"level_complete", kind[1])
					# Upright at large type the screen fits itself over a few
					# frames (LevelComplete._squeeze_upright()).
					await _frames(8)
					var where: String = "%s %s %dx%d font %.1f" % [language, kind[0], frame.x, frame.y, scale]
					_check_portrait(where, language == &"en")
					if kind[1] == two_long:
						await _check_pattern_strip_fits(where)
					var current: Control = _screen()
					if current != null and current.call(&"tab_ids").size() > 1:
						current.call(&"cycle_tab", 1)
						await _frames(3)
						_check_portrait(where + " other tab", language == &"en")
		_settings.call(&"set_font_scale", 1.0)
		await _resize(PORTRAIT_FRAMES[0])
		await _check_portrait_walk(String(language), params, two)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	await _resize(Vector2i(1280, 720))
	_check(not UiStyle.portrait_form(), "landscape again at 1280x720")
	await _navigate(&"level_complete", params)
	_check(_find("OutcomeScroll") != null and _find("LeftSlot") != null, "the landscape result screen is back")
	_check_fits("back in landscape")


## The result screen on sideways phones (see the header).
func _test_sideways() -> void:
	_section("sideways phones (spec 15.35)")
	_compact = true
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	SidewaysMenus.begin_touch()
	var session: GameSession = _failed_session(1)
	var failure: Dictionary = _params(session, true)
	var two: Dictionary = _params(session, true)
	two["outcome"] = &"win"
	two["stars"] = 2
	two["score"] = 640
	_saves.call(&"record_result", int(two["level_number"]), 640, 2)
	var three: Dictionary = {"level_number": 1, "outcome": &"win", "score": 900, "stars": 3, "best_score": 900,
		"analysis": {"full_score": true, "mistakes": [], "markers": []}}
	var kinds: Array = [["failure", failure], ["2-star win", two], ["3-star win", three]]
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
		_settings.call(&"set_font_scale", scale)
		await _frames(2)
		var view: Rect2 = root.get_visible_rect()
		for kind: Array in kinds:
			await _navigate(&"level_complete", kind[1])
			# The parts that never scroll fit themselves over a few frames
			# (LevelComplete._squeeze_upright()).
			await _frames(8)
			var where: String = "sideways %dx%d (view %dx%d) font %.1f %s %s" % [frame.x, frame.y, int(view.size.x), int(view.size.y), scale, language, kind[0]]
			var screen: Control = _screen()
			var outcome: PackedStringArray = SidewaysMenus.outcome_problems(screen)
			_check(outcome.is_empty(), "%s: the score (and a win's stars) show on entry (%s)" % [where, "; ".join(outcome)])
			var tabs: Array = screen.call(&"tab_ids") if screen != null else []
			for i: int in maxi(1, tabs.size()):
				if i > 0:
					screen.call(&"cycle_tab", 1)
					await _frames(4)
				var at: String = "%s %s" % [where, screen.call(&"current_tab") if screen != null else &""]
				var shown: Array[Control] = [_find("Buttons") as Control, screen.call(&"primary_button") as Control]
				if tabs.size() > 1:
					shown.append(_find("Tabs") as Control)
				var problems: PackedStringArray = SidewaysMenus.problems(screen, view, &"level_complete", "result_sideways", scale, shown, root.size, root.content_scale_size)
				_check(problems.is_empty(), "%s: fits the phone (%d problem(s))" % [at, problems.size()])
				var page: PackedStringArray = SidewaysMenus.page_problems(screen)
				_check(page.is_empty(), "%s: the tab page shows one full line (%s)" % [at, "; ".join(page)])
				for problem: String in problems.slice(0, 8):
					print("        %s" % problem)
			_check_sideways_footer(where)
		if frame == SidewaysMenus.HEBREW_SIZE and scale == 1.0 and language == &"en":
			await _navigate(&"level_complete", failure)
			await _frames(4)
			var main: Control = _screen().call(&"primary_button") as Control
			main.grab_focus()
			await _frames(1)
			_key(KEY_RIGHT)
			await _frames(2)
			_check(_focus_name() == "RetryMistakesButton", "%s: Right from the main button reaches the next button of the footer line (%s)" % [_where_size(frame), _focus_name()])
			# The key showed the key hints (KeyHints): a touch phone again.
			SidewaysMenus.begin_touch()
			# A flip to upright and back keeps the open tab.
			_screen().call(&"open_tab", &"mistakes")
			await _frames(2)
			await _resize(Vector2i(390, 664))
			_check(UiStyle.portrait_form() and _screen().call(&"current_tab") == &"mistakes", "sideways -> upright keeps What happened open")
			await _resize(frame)
			_check(UiStyle.form() == UiStyle.FORM_SIDEWAYS and _screen().call(&"current_tab") == &"mistakes", "upright -> sideways keeps What happened open")
	if StringName(_settings.get(&"language")) != &"en":
		_settings.call(&"set_language", &"en")
		I18n.clear_cache()
		await _frames(4)
	_settings.call(&"set_font_scale", 1.0)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	_check(UiStyle.form() == UiStyle.FORM_LANDSCAPE, "sideways: landscape again at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"level_complete", failure)


static func _where_size(frame: Vector2i) -> String:
	return "sideways %dx%d" % [frame.x, frame.y]


## The phones of the audit of 2026-12-22, upright and sideways, on touch.
## `-- --phones` runs this pass alone.
func _test_phones() -> void:
	_section("phones (audit 2026-12-22)")
	_compact = false
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	SidewaysMenus.begin_touch()
	var frames: Array[Vector2i] = []
	frames.append_array(PHONES_UP)
	frames.append_array(PHONES_SIDE)
	for frame: Vector2i in frames:
		await _resize(frame)
		var side: bool = frame.x > frame.y
		_check(UiStyle.form() == (UiStyle.FORM_SIDEWAYS if side else UiStyle.FORM_UPRIGHT), "%dx%d is the %s form" % [frame.x, frame.y, "sideways" if side else "upright"])
		for scale: float in [1.0, 1.5, 2.0]:
			_settings.call(&"set_font_scale", scale)
			await _frames(2)
			var where: String = "%s %dx%d font %.1f" % ["sideways" if side else "upright", frame.x, frame.y, scale]
			for idle: int in [0, 1]:
				await _navigate(&"level_complete", _pieces_params(idle))
				await _frames(8)
				_check_pieces_result(where, PIECES_TWO_STAR_LINES if idle > 0 else PackedStringArray(["1 piece: that is the best."]))
				_check_buttons_in(where)
			if side:
				await _check_side_score(where, scale)
			await _check_full_summary(where)
			await _check_times(where, scale)
			await _check_combo_row(where)
			if scale > 1.0:
				continue
			for level_number: int in FAILED_LEVELS:
				var params: Dictionary = _params(_failed_session(level_number), true)
				await _navigate(&"level_complete", params)
				await _frames(8)
				_check_first_note("%s, level %d failed" % [where, level_number], params, true)
				await _check_held_words("%s, level %d failed" % [where, level_number])
			for level_number: int in TWO_STAR_LEVELS:
				var params: Dictionary = _params(_idle_win(level_number), true)
				await _navigate(&"level_complete", params)
				await _frames(8)
				_check_first_note("%s, level %d won with 2 stars" % [where, level_number], params, frame != PHONE_LEAST)
		_settings.call(&"set_font_scale", 1.0)
		await _frames(2)
	# Mirrored: the numbers of the tables stay left to right.
	_settings.call(&"set_language", &"he")
	for frame: Vector2i in [PHONES_UP[0], PHONES_SIDE[0]]:
		await _resize(frame)
		await _check_combo_row("%dx%d in Hebrew" % [frame.x, frame.y])
	for code: StringName in [&"he", &"ru"]:
		_settings.call(&"set_language", code)
		for frame: Vector2i in [Vector2i(390, 664), Vector2i(360, 560)]:
			await _resize(frame)
			for scale: float in [1.0, 1.5, 2.0]:
				_settings.call(&"set_font_scale", scale)
				await _frames(2)
				await _check_full_summary("%dx%d font %.1f in %s" % [frame.x, frame.y, scale, code])
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title", {})


## Sideways, scores of three to five digits: the outcome column keeps its
## share, so the panel stands in the middle of the window; a win's score is
## one line of it, and a try that was not won says each of its sentences on a
## line of its own. With the counting score of a normal visit: the page is
## fitted while it still says "Score 0".
func _check_side_score(where: String, font_scale: float) -> void:
	_settings.call(&"set_reduced_motion", false)
	for spec: Array in [[280, 280, true], [1400, 1400, true], [11550, 11550, true], [60, 1400, false], [900, 11550, false]]:
		var won: bool = spec[2]
		# A win with every star has no notes, so its page is fitted once.
		var params: Dictionary = _params(_won_session(14) if won else _failed_session(FAILED_LEVELS[0]), true)
		params["score"] = spec[0]
		params["best_score"] = spec[1]
		await _navigate(&"level_complete", params)
		await _frames(12)
		_screen().call(&"_finish_intro")
		await _frames(4)
		var at: String = "%s, %s with %d of %d" % [where, "won" if won else "not won", spec[0], spec[1]]
		var view: Rect2 = root.get_visible_rect()
		var panel: Rect2 = (_find("Panel") as Control).get_global_rect()
		_check(absf((panel.position.x - view.position.x) - (view.end.x - panel.end.x)) <= 1.0, "%s: the panel has the same room on both sides (%.0f and %.0f px)" % [at, panel.position.x, view.end.x - panel.end.x])
		var column: Control = _find("Outcome") as Control
		# Past its width it may use the gutter of its own scroll bar.
		var most: float = column.custom_minimum_size.x + (float(UiStyle.SPACE_4) if font_scale > 1.0 else 1.0)
		_check(column.size.x <= most, "%s: the outcome keeps to its column (%.0f px, at most %.0f)" % [at, column.size.x, most])
		var score_label: Label = _find("Score") as Label
		_check(score_label.get_line_count() == score_label.text.split("\n").size() or font_scale > 1.0, "%s: no sentence of '%s' is broken (%d lines)" % [at, score_label.text.replace("\n", " / "), score_label.get_line_count()])
	_settings.call(&"set_reduced_motion", true)


## The Summary with everything the board hands over (the points, the count of
## pieces, the time of every wave, the last one sent by the clock) keeps to
## the window and to its page, and the fit comes to an end.
func _check_full_summary(where: String) -> void:
	for won: bool in [false, true]:
		var session: GameSession = _won_session(29) if won else _failed_session(29)
		var params: Dictionary = _params(session, true)
		var waves: Array[Dictionary] = []
		for index: int in 3:
			waves.append({"wave": index + 1, "plan": 72.0, "replay": 9.0, "auto": index == 2})
		params["timing"] = {"waves": waves}
		params["attempt_record"] = session.get_attempt_record()
		params["par"] = {"used": 2, "best": 2}
		await _navigate(&"level_complete", params)
		var at: String = "%s, the whole summary of a %s" % [where, "win" if won else "try not won"]
		await _check_fit_ends(at)
		_check(bool(_screen().call(&"open_tab", &"summary")), "%s: there is a Summary" % at)
		await _check_fit_ends(at)
		_check_fits(at)
		var page: Rect2 = (_find("SummaryScroll") as Control).get_global_rect()
		for grid_name: String in ["Points", "Breakdown", "WaveTimes"]:
			var grid: Control = _find(grid_name) as Control
			if grid == null:
				_check(grid_name == "Points" or (won and grid_name == "Breakdown"), "%s: %s is there" % [at, grid_name])
				continue
			for label: Node in grid.get_children():
				var rect: Rect2 = (label as Control).get_global_rect()
				if rect.position.x < page.position.x - 0.5 or rect.end.x > page.end.x + 0.5:
					_check(false, "%s: '%s' keeps to the page (%s in %s)" % [at, (label as Label).text, rect, page])
		_check_value_columns(at)


## The tables of the Summary are one table to the eye: where every row of
## all of them stands on one line with the widest label in front, their
## values begin at one place. Where that has no room, no table gives up a
## line for it: each is laid out by itself.
func _check_value_columns(at: String) -> void:
	var starts: PackedFloat32Array = PackedFloat32Array()
	var keys: float = 0.0
	var values: float = 0.0
	var room: float = INF
	var broken: PackedStringArray = PackedStringArray()
	for grid_name: String in ["Points", "Breakdown", "WaveTimes"]:
		var grid: GridContainer = _find(grid_name) as GridContainer
		if grid == null:
			continue
		# The width without the scroll bar, which may come and go.
		room = minf(room, minf(grid.size.x, float(_screen().call(&"_page_width"))))
		var value: Rect2 = (grid.get_child(1) as Control).get_global_rect()
		starts.append(value.end.x if grid.is_layout_rtl() else value.position.x)
		for i: int in grid.get_child_count():
			var label: Label = grid.get_child(i) as Label
			var width: float = LevelComplete._text_width(label, HeldText.whole(label))
			if i % 2 == 0:
				keys = maxf(keys, width)
			else:
				values = maxf(values, width)
			if label.get_line_count() > 1:
				broken.append(HeldText.whole(label))
	if keys + LevelComplete.VALUE_GRID_GAP + values > room - 1.0:
		return
	_check(broken.is_empty(), "%s: every row of the tables is one line %s" % [at, str(broken)])
	for start: float in starts:
		_check(absf(start - starts[0]) < 1.0, "%s: the values of the tables begin at one place %s" % [at, str(starts)])


## The whole Summary, with its points, combos and times, on windows that are
## no phone: a small desktop window, laptops and tablets, at every text size
## and in both contrast modes. `-- --wide` runs this pass alone.
func _test_wide_summaries() -> void:
	_section("the whole Summary on wide windows and tablets")
	_compact = false
	for frame: Vector2i in WIDE_FRAMES:
		await _resize(frame)
		for contrast: bool in [false, true]:
			_settings.call(&"set_high_contrast", contrast)
			for scale: float in [0.8, 1.0, 1.5, 2.0]:
				_settings.call(&"set_font_scale", scale)
				await _frames(2)
				var where: String = "%dx%d font %.1f%s" % [frame.x, frame.y, scale, " high contrast" if contrast else ""]
				await _check_full_summary(where)
				await _check_times(where, scale)
				await _check_combo_row(where)
				if not contrast:
					await _check_counted_score(where)
	_settings.call(&"set_high_contrast", false)
	_settings.call(&"set_font_scale", 1.0)
	await _resize(Vector2i(1280, 720))


## A pieces level's result stands alone, so on a wide window it has the whole
## panel: at every text size, in both contrast modes and in every language
## the heading stands on one line and nothing scrolls ("Level / complete" and
## a line under the fold at 960x540, font 1.5, before). `-- --pieces` runs
## this pass alone.
func _test_pieces_wide() -> void:
	_section("a pieces level's result on wide windows")
	_compact = false
	for frame: Vector2i in WIDE_FRAMES:
		if frame.y > frame.x:
			continue  # Upright: _test_phones().
		await _resize(frame)
		for contrast: bool in [false, true]:
			_settings.call(&"set_high_contrast", contrast)
			for scale: float in [0.8, 1.0, 1.5, 2.0]:
				_settings.call(&"set_font_scale", scale)
				await _frames(2)
				var where: String = "%dx%d font %.1f%s" % [frame.x, frame.y, scale, " high contrast" if contrast else ""]
				for idle: int in [0, 1]:
					await _navigate(&"level_complete", _pieces_params(idle))
					await _frames(8)
					if scale >= 1.0:
						_check_pieces_result(where, PIECES_TWO_STAR_LINES if idle > 0 else PackedStringArray(["1 piece: that is the best."]))
					_check_alone_whole(where)
					_check_fits(where)
				if contrast:
					continue
				for code: StringName in [&"nl", &"he", &"ru", &"pl", &"uk", &"rm"]:
					_settings.call(&"set_language", code)
					await _navigate(&"level_complete", _pieces_params(1))
					await _frames(8)
					_check_alone_whole("%s in %s" % [where, code])
					# Every level with a best over 1 writes the longer plurals.
					var plural: Dictionary = _pieces_params(1)
					plural["par"] = {"used": 3, "best": 2}
					await _navigate(&"level_complete", plural)
					await _frames(8)
					_check_alone_whole("%s in %s, 3 pieces of 2" % [where, code])
				_settings.call(&"set_language", &"en")
				I18n.clear_cache()
	_settings.call(&"set_high_contrast", false)
	_settings.call(&"set_font_scale", 1.0)
	await _resize(Vector2i(1280, 720))


## The outcome that stands alone: its heading is one line, and the whole of it
## shows with no scroll bar.
func _check_alone_whole(where: String) -> void:
	var heading: Label = _find("Heading") as Label
	var scroll: ScrollContainer = _find("OutcomeScroll") as ScrollContainer
	if heading == null or scroll == null:
		_check(false, "%s: the outcome is there" % where)
		return
	_check(heading.get_line_count() == 1, "%s: '%s' is one line (%d)" % [where, heading.text, heading.get_line_count()])
	var needs: float = (_find("Outcome") as Control).get_combined_minimum_size().y
	_check(needs <= scroll.size.y + 0.5 and not scroll.get_v_scroll_bar().visible, "%s: the outcome does not scroll (%.0f px in %.0f)" % [where, needs, scroll.size.y])


## With motion on the score counts up from 0, and "Score 11,550" is the
## longest one: it keeps to its column all the way, so neither the column nor
## the page beside it grows while it counts, and the panel stays in the window.
func _check_counted_score(where: String) -> void:
	_settings.call(&"set_reduced_motion", false)
	var session: GameSession = _won_session(64)
	var params: Dictionary = _params(session, true)
	params["attempt_record"] = session.get_attempt_record()
	params["timing"] = {"waves": [{"wave": 1, "plan": 72.0, "replay": 9.0}, {"wave": 2, "plan": 754.0, "replay": 9.0, "auto": true}]}
	await _navigate(&"level_complete", params)
	await _frames(3)
	var at: String = "%s, a win of level 64 that counts its score" % where
	var outcome: Control = _find("Outcome") as Control
	var first: String = str(_find("Score").get("text"))
	var before: float = outcome.size.x
	await create_timer(LevelComplete.COUNT_SEC + 0.4).timeout
	await _check_fit_ends(at)
	var last: String = str(_find("Score").get("text"))
	_check(first != last and last.contains(I18n.group_digits(session.score)), "%s: from '%s' to '%s'" % [at, first, last])
	_check(is_equal_approx(before, outcome.size.x), "%s: the column keeps its width (%.0f, then %.0f)" % [at, before, outcome.size.x])
	_check_fits(at)
	_settings.call(&"set_reduced_motion", true)


## The fit of the screen takes one step a frame: it ends within
## FIT_FRAMES_MOST frames, and a fit that has ended does not begin again.
func _check_fit_ends(at: String) -> void:
	var frames: int = 0
	while frames < FIT_FRAMES_MOST and (frames < 3 or bool(_screen().call(&"fit_pending"))):
		await _frames(1)
		frames += 1
	_check(frames < FIT_FRAMES_MOST, "%s: the fit ends (%d frames)" % [at, frames])


## The time of each wave is a sum on one line, also with minutes of planning;
## only "(auto-pulse)" may stand on a line of its own, and at a large font
## scale the sum may break once, between two numbers. No number breaks,
## "Wave 1" is one line, and the table stays on its page.
func _check_times(where: String, font_scale: float) -> void:
	var params: Dictionary = _params(_won_session(14), true)
	params["timing"] = {"waves": [{"wave": 1, "plan": 12.0, "replay": 4.0}, {"wave": 2, "plan": 65.0, "replay": 3.0, "auto": true}, {"wave": 3, "plan": 754.0, "replay": 5.0}]}
	await _navigate(&"level_complete", params)
	await _frames(8)
	var grid: GridContainer = _find("WaveTimes") as GridContainer
	var page: ScrollContainer = _screen().call(&"_open_page") as ScrollContainer
	if grid == null or page == null:
		_check(false, "%s: the result has a table of times" % where)
		return
	_check(grid.get_combined_minimum_size().x <= grid.size.x + 0.5 and grid.get_global_rect().end.x <= page.get_global_rect().end.x + 0.5,
			"%s: the times stay on the page (%.0f px wide, they need %.0f)" % [where, grid.size.x, grid.get_combined_minimum_size().x])
	for i: int in range(1, grid.get_child_count(), 2):
		var key: Label = grid.get_child(i - 1) as Label
		var value: Label = grid.get_child(i) as Label
		var text: String = value.text.replace("\u00a0", " ")
		var most: int = 1 + (1 if text.contains("(") else 0) + (1 if font_scale > 1.0 else 0)
		_check(value.get_line_count() <= most, "%s: '%s' stands on %d line(s), at most %d" % [where, text, value.get_line_count(), most])
		_check(key.get_line_count() == 1, "%s: '%s' is one line" % [where, key.text])
		for word: String in value.text.split(" ", false):
			_check(LevelComplete._text_width(value, word) <= value.size.x + 0.5, "%s: '%s' is not broken" % [where, word.replace("\u00a0", " ")])


## "Combos: Full Spectrum (5 times)" is the longest row of the points: it
## wraps on a phone, never inside its bracket, and the table stays on its page.
func _check_combo_row(where: String) -> void:
	var session: GameSession = _won_session(64)
	var params: Dictionary = _params(session, true)
	params["attempt_record"] = session.get_attempt_record()
	await _navigate(&"level_complete", params)
	await _frames(8)
	var grid: GridContainer = _find("Points") as GridContainer
	var page: ScrollContainer = _screen().call(&"_open_page") as ScrollContainer
	if grid == null or page == null:
		_check(false, "%s: the result has a table of points" % where)
		return
	var texts: PackedStringArray = PackedStringArray()
	for node: Node in grid.get_children():
		texts.append(HeldText.whole(node as Label))
	_check("; ".join(texts).contains("(5 "), "%s: level 64's combo came five times (%s)" % [where, "; ".join(texts)])
	var broken: PackedStringArray = _broken_words(grid)
	_check(broken.is_empty(), "%s: the points break no bracket %s" % [where, str(broken)])
	_check(grid.get_combined_minimum_size().x <= grid.size.x + 0.5 and grid.get_global_rect().end.x <= page.get_global_rect().end.x + 0.5,
			"%s: the points stay on the page (%.0f px wide, they need %.0f)" % [where, grid.size.x, grid.get_combined_minimum_size().x])
	# Units under units, also in a mirrored table.
	var ends: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(1, grid.get_child_count(), 2):
		var points: Label = grid.get_child(i) as Label
		ends.append(points.global_position.x + points.get_character_bounds(points.text.length() - 1).end.x)
	_check(grid.columns == 1 or absf(ends[0] - ends[ends.size() - 1]) < 1.0 and absf(ends[0] - ends[1]) < 1.0, "%s: the points end in one line %s" % [where, str(ends)])


## On the cards "Kin [+]" and "0 of 3" stand on one line (HeldText), and a
## screen reader hears "Kin, plus", never a bracket.
func _check_held_words(where: String) -> void:
	var screen: Control = _screen()
	var broken: PackedStringArray = PackedStringArray()
	var brackets: PackedStringArray = PackedStringArray()
	for card: Variant in _cards():
		var row: Control = card as Control
		broken.append_array(_broken_words(row))
		if bool(screen.call(&"card_has_advice", row)):
			_announced = ""
			screen.call(&"set_card_open", row, true)
			await _frames(3)
			broken.append_array(_broken_words(row))
			# What the announcer says of it (sr_announcer.gd).
			if Names.spoken_text(_announced).contains("["):
				brackets.append(_announced)
		if str(screen.call(&"card_spoken", row)).contains("["):
			brackets.append(str(screen.call(&"card_spoken", row)))
	_check(broken.is_empty(), "%s: no name is parted from its sign, no count is cut %s" % [where, str(broken)])
	_check(brackets.is_empty(), "%s: a screen reader hears no bracket %s" % [where, str(brackets)])


## The held words under `row` that a line break cuts, as they are drawn now.
func _broken_words(row: Control) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for node: Node in row.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if not label.is_visible_in_tree():
			continue
		var at: int = 0
		for paragraph: String in label.text.split("\n"):
			for word: String in HeldText.words(paragraph):
				var gap: int = word.find(" ")
				while gap >= 0:
					var before: Rect2 = label.get_character_bounds(at + gap - 1)
					var after: Rect2 = label.get_character_bounds(at + gap + 1)
					if absf(before.get_center().y - after.get_center().y) > 2.0:
						out.append(word)
					gap = word.find(" ", gap + 1)
				at += word.length() + 1
	return out


## The params of a won try of level 5 (it stars by pieces) as the board
## sends them: its stored Kin and `idle` more that no particle meets.
func _pieces_params(idle: int) -> Dictionary:
	var session: GameSession = GameSession.create(_levels.call(&"load_level", 5))
	session.apply_actions(session.level.solution_actions(0))
	for i: int in idle:
		session.place_operator(GameTypes.OpType.ADDER, Vector2i(2 + i, 0), Vector2i.RIGHT)
	session.resolve_pulse()
	_check(session.outcome == &"win" and session.stars == 3 - idle, "level 5 won with %d idle piece(s) has %d stars" % [idle, 3 - idle])
	# The board records a win before it opens the result, so the next level
	# is open.
	_saves.call(&"record_result", 5, session.score, session.stars)
	var params: Dictionary = _params(session, true)
	params["by_pieces"] = true
	params["par"] = {"used": session.pieces_used(), "best": 1}
	params["attempt_record"] = session.get_attempt_record()
	params["timing"] = {"waves": [{"planning": 12.0, "replay": 3.0}]}
	return params


## `level_number` won with its stored solution: every star, no notes.
func _won_session(level_number: int) -> GameSession:
	var session: GameSession = GameSession.create(_levels.call(&"load_level", level_number))
	while not session.is_finished:
		session.apply_actions(session.level.solution_actions(session.turn_index))
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	_check(session.outcome == GameTypes.OUTCOME_WIN and session.stars == 3, "level %d won by its stored solution has 3 stars" % level_number)
	_saves.call(&"record_result", level_number, session.score, session.stars)
	return session


## `level_number` won with its stored solution and one idle piece on the
## first free cell that spoils nothing: 2 stars.
func _idle_win(level_number: int) -> GameSession:
	var level: LevelData = _levels.call(&"load_level", level_number)
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		for index: int in level.grid_size.x * level.grid_size.y:
			var session: GameSession = GameSession.create(level)
			session.apply_actions(level.solution_actions(0))
			@warning_ignore("integer_division")
			if not session.place_operator(op_type, Vector2i(index % level.grid_size.x, index / level.grid_size.x), Vector2i.RIGHT):
				continue
			while not session.is_finished:
				if session.turn_index > 0:
					session.apply_actions(level.solution_actions(session.turn_index))
				session.resolve_pulse()
				if not session.is_finished:
					session.begin_plan()
			if session.outcome == GameTypes.OUTCOME_WIN and session.stars == 2:
				_saves.call(&"record_result", level_number, session.score, session.stars)
				return session
	_check(false, "level %d can be won with an idle piece" % level_number)
	return _failed_session(level_number)


## G6 (phone audit 2026-12-22): What happened opens with its first note on
## the page, whole (`whole`; else its title): above it at most one line of
## text, its title the analysis' sentence, what it cost a line of its own,
## no row or column written on the page, both tabs one line high, and
## sideways the footer one button high.
func _check_first_note(where: String, params: Dictionary, whole: bool) -> void:
	var screen: Control = _screen()
	var page: ScrollContainer = _find("Scroll") as ScrollContainer
	var card: Control = _find("Mistake1") as Control
	if screen == null or page == null or card == null:
		_check(false, "%s: What happened has a note" % where)
		return
	_check(screen.call(&"current_tab") == &"mistakes" and page.scroll_vertical == 0, "%s: it opens on What happened, at its top" % where)
	var view: Rect2 = root.get_visible_rect()
	var shown: Rect2 = page.get_global_rect().intersection(view).grow(0.5)
	var head: Label = card.find_child("Head", true, false) as Label
	var need: Rect2 = card.get_global_rect() if whole or head == null else head.get_global_rect()
	_check(shown.encloses(need), "%s: the first note%s stands on the page (%.0f of %.0f px; page %.0f px)" % [where, "" if whole else "'s title",
			_shown_part(card, view).size.y, card.size.y, page.size.y])
	var note: Dictionary = ((params["analysis"] as Dictionary)["mistakes"] as Array)[0]
	_check(head != null and HeldText.whole(head) == str(note["title"]), "%s: its title is the sentence ('%s')" % [where, head.text if head != null else "<none>"])
	var cost: Label = card.find_child("Cost", true, false) as Label
	_check(cost != null and cost.text == str(note["cost_text"]) and cost.is_visible_in_tree(), "%s: what it cost is a line of its own ('%s')" % [where, cost.text if cost != null else "<none>"])
	var above: PackedStringArray = PackedStringArray()
	var lines: int = 0
	for part: Node in card.get_parent().get_children():
		if part == card:
			break
		if part is Control and (part as Control).visible:
			above.append(str(part.name))
			lines += (part as Label).get_line_count() if part is Label else 2
	_check(above.size() <= 1 and lines <= 1, "%s: at most one line stands above it (%s, %d line(s))" % [where, ", ".join(above), lines])
	# Written, not heard: a card's accessible name keeps the place (G2).
	var written: PackedStringArray = PackedStringArray()
	for label: Node in _find("WhatWentWrong").find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree():
			written.append((label as Label).text)
	var on_page: String = " | ".join(written)
	_check(not on_page.contains("row ") and not on_page.contains("column "), "%s: no row or column is written (%s)" % [where, on_page.left(200)])
	for tab: Node in (_find("Tabs") as Control).get_children():
		if tab is Button:
			_check(absf((tab as Button).size.y - UiStyle.SIZE_TAB) <= 1.0, "%s: the tab '%s' is one line high (%.0f px)" % [where, (tab as Button).text, (tab as Button).size.y])
	if view.size.x > view.size.y:
		var footer: Control = _find("Buttons") as Control
		_check(footer.size.y <= UiStyle.SIZE_TARGET + 1.0, "%s: the footer is one button high (%.0f px)" % [where, footer.size.y])
	_check_buttons_in(where)


## Every button of the result screen is whole in the window and big enough
## for a finger.
func _check_buttons_in(where: String) -> void:
	var view: Rect2 = root.get_visible_rect()
	var bad: PackedStringArray = PackedStringArray()
	for button_name: String in BUTTONS:
		var button: Control = _find(button_name) as Control
		if button != null and (not button.is_visible_in_tree() or not view.grow(0.5).encloses(button.get_global_rect()) or button.size.y < 43.5):
			bad.append("%s %s" % [button_name, str(button.get_global_rect())])
	_check(bad.is_empty(), "the buttons are on screen and at least 44 px tall %s (%s)" % [where, ", ".join(bad)])


## Sideways: the outcome beside the tabs and every footer button on one line.
func _check_sideways_footer(where: String) -> void:
	var outcome: Control = _find("OutcomeScroll") as Control
	var area: Control = _find("TabArea") as Control
	var beside: bool = outcome != null and area != null and absf(outcome.get_global_rect().position.y - area.get_global_rect().position.y) < 0.5
	_check(beside, "%s: the outcome stands beside the tabs" % where)
	var tops: Dictionary = {}
	for name: String in BUTTONS:
		var button: Control = _find(name) as Control
		if button != null and button.is_visible_in_tree():
			tops[roundi(button.get_global_rect().position.y)] = true
	_check(tops.size() == 1, "%s: the footer is one line (%d line(s))" % [where, tops.size()])
	# Every button of the one line as tall as the main button (point D).
	var main: Control = _screen().call(&"primary_button") as Control
	for name: String in BUTTONS:
		var button: Control = _find(name) as Control
		if button != null and button.is_visible_in_tree() and main != null:
			_check(absf(button.size.y - main.size.y) <= 0.5, "%s: %s is as tall as the main button (%.0f, %.0f)" % [where, name, button.size.y, main.size.y])


## The four-operator pattern strip is shown, inside the view and inside its
## card, with tiles at least LevelComplete.PATTERN_MIN_SIDE.
func _check_pattern_strip_fits(where: String) -> void:
	var screen: Control = _screen()
	if screen != null and screen.call(&"current_tab") != &"mistakes":
		screen.call(&"open_tab", &"mistakes")
		await _frames(3)
	var strip: Control = _find("PatternStrip") as Control
	var row: Control = _find("MissedPattern") as Control
	if strip == null or row == null:
		_check(false, "%s: the pattern strip is shown" % where)
		return
	var view: Rect2 = root.get_visible_rect()
	var rect: Rect2 = strip.get_global_rect()
	var side: float = float(screen.call(&"_strip_side"))
	_check(rect.position.x >= view.position.x - 0.5 and rect.end.x <= view.end.x + 0.5 and row.get_global_rect().grow(0.5).encloses(rect),
		"%s: the pattern strip stays inside its card and the view (%s)" % [where, str(rect)])
	_check(side >= LevelComplete.PATTERN_MIN_SIDE and side * 5.5 <= rect.size.x + 0.5,
		"%s: its four tiles fit its width at %.0f px" % [where, side])


## Whether `control` lies inside a ScrollContainer of the screen.
func _in_scroll(control: Control) -> bool:
	var node: Node = control.get_parent()
	while node != null and node != _screen():
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false


## The width the text of `label` needs with no wrapping: its one line, or
## the widest of the lines it is written in (a win's score as the word over
## the number, LevelComplete RESCUE_SCORE).
static func _one_line_width(label: Label) -> float:
	var face: Font = label.get_theme_font(&"font")
	if face == null:
		return 0.0
	var widest: float = 0.0
	for line: String in TranslationServer.translate(label.text).split("\n"):
		widest = maxf(widest, face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")).x)
	return widest


## The stacked result screen at the current size and settings.
func _check_portrait(where: String, english: bool) -> void:
	var screen: Control = _screen()
	if screen == null:
		_check(false, "%s: the result screen is shown" % where)
		return
	var view: Rect2 = root.get_visible_rect()
	var outcome: Control = _find("Outcome") as Control
	var tab_panel: Control = _find("TabPanel") as Control
	var tabs: Control = _find("Tabs") as Control
	var buttons: Control = _find("Buttons") as Control
	if outcome == null or tab_panel == null or tabs == null or buttons == null:
		_check(false, "%s: the parts are there" % where)
		return
	_check(outcome.is_visible_in_tree() and not _in_scroll(outcome) and _find("OutcomeScroll") == null, "%s: the outcome is outside any scroll" % where)
	var outcome_rect: Rect2 = outcome.get_global_rect()
	var below: float = outcome_rect.end.y - 0.5
	var tabs_ok: bool = not tabs.is_visible_in_tree() or (tabs.get_global_rect().position.y >= below and tabs.get_global_rect().end.y <= tab_panel.get_global_rect().position.y + 0.5)
	_check(tabs_ok and tab_panel.get_global_rect().position.y >= below, "%s: the tabs and the page are under the outcome" % where)
	_check(view.grow(0.5).encloses(outcome_rect), "%s: the whole outcome is on screen %s" % [where, str(outcome_rect)])
	_check(tab_panel.size.y >= UiStyle.SIZE_TARGET - 0.5, "%s: the page has room (%.0f px)" % [where, tab_panel.size.y])
	# At large type the page shows at least three full lines of its text
	# (LevelComplete.PAGE_FLOOR_LINES; owner, 2026-12-03).
	if float(_settings.get(&"font_scale")) > 1.0:
		var open_page: ScrollContainer = null
		for page_name: String in ["SummaryScroll", "Scroll"]:
			var candidate: ScrollContainer = _find(page_name) as ScrollContainer
			if candidate != null and candidate.is_visible_in_tree():
				open_page = candidate
		var body_px: int = UiStyle.type_px(&"body")
		var line: float = UiStyle.font_for(&"body").get_height(body_px) + float(screen.get_theme_constant(&"line_spacing", &"Label"))
		var three: float = float(UiStyle.SPACE_2) + 3.0 * line
		_check(open_page != null and open_page.size.y >= three - 0.5, "%s: the page shows three full lines (%.0f px of %.0f)" % [where, open_page.size.y if open_page != null else 0.0, three])
	# A win's score beside its stars (LevelComplete RESCUE_SCORE): the final
	# score fits the row on one line or as the word over the number (two
	# lines no higher than the stars), and the type is the larger of the two
	# forms' (never the count-up's "Score 0" measured in its place).
	var score_row: Control = _find("ScoreRow") as Control
	if score_row != null and score_row.is_visible_in_tree():
		var score_label: Label = score_row.get_node_or_null("Score") as Label
		var stars_row: Control = score_row.get_node_or_null("Stars") as Control
		var face: Font = score_label.get_theme_font(&"font")
		var px: int = score_label.get_theme_font_size(&"font_size")
		var widest: float = 0.0
		for line: String in score_label.text.split("\n"):
			widest = maxf(widest, face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
		_check(widest <= score_label.size.x + 0.5 and view.grow(0.5).encloses(score_row.get_global_rect()), "%s: the score fits beside the stars (%.0f px in %.0f)" % [where, widest, score_label.size.x])
		if score_label.text.contains("\n"):
			_check(score_row.size.y <= stars_row.size.y + 1.0, "%s: the score in two lines makes its row no higher than the stars (%.0f, %.0f)" % [where, score_row.size.y, stars_row.size.y])
		_check(px >= UiStyle.MIN_TEXT_PX, "%s: the score is at least 12 px (%d)" % [where, px])
		var one_line: String = score_label.text.replace("\n", " ")
		var one_px: int = px
		while one_px > UiStyle.MIN_TEXT_PX and face.get_string_size(one_line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, one_px).x > score_label.size.x:
			one_px -= 1
		if score_label.text.contains("\n"):
			_check(px > one_px, "%s: the score stands in two lines only where that is the larger type (%d px, one line %d px)" % [where, px, one_px])
	_check(buttons.get_global_rect().position.y >= tab_panel.get_global_rect().end.y - 0.5, "%s: the footer is under the page" % where)
	var page: Control = _find("Margin") as Control
	var need: Vector2 = page.get_combined_minimum_size()
	_check(need.x <= view.size.x + 0.5 and need.y <= view.size.y + 0.5, "%s: no page scroll (the page needs %s of %s)" % [where, str(need), str(view.size)])
	var panel: Control = _find("Panel") as Control
	_check(view.grow(1.0).encloses(panel.get_global_rect()), "%s: the panel fits the window" % where)
	# The footer: the main button full width, the others two per line.
	var primary: Button = screen.call(&"primary_button")
	_check(primary != null and absf(primary.size.x - buttons.size.x) < 1.0, "%s: the main button is full width (%.0f of %.0f)" % [where, primary.size.x if primary != null else 0.0, buttons.size.x])
	var lines: Dictionary = {}
	var all_in: bool = true
	for button_name: String in BUTTONS:
		var button: Control = _find(button_name) as Control
		if button == null:
			continue
		if not button.is_visible_in_tree() or not view.grow(1.0).encloses(button.get_global_rect()) or button.size.y < 43.5:
			all_in = false
			print("          %s at %s" % [button_name, str(button.get_global_rect())])
		if button == primary:
			continue
		var y: int = roundi(button.get_global_rect().position.y)
		if not lines.has(y):
			lines[y] = []
		(lines[y] as Array).append(button)
	_check(all_in, "%s: every button is on screen and at least 44 px tall" % where)
	var side_count: int = 0
	var lines_ok: bool = true
	for y: Variant in lines:
		var line: Array = lines[y]
		side_count += line.size()
		var total: float = 0.0
		for each: Variant in line:
			total += (each as Control).size.x
		if line.size() > 2:
			lines_ok = false
		elif line.size() == 2 and absf((line[0] as Control).size.x - (line[1] as Control).size.x) > 1.0:
			lines_ok = false
		if total < buttons.size.x - float(UiStyle.SPACE_4) - 1.0:
			lines_ok = false
		if not lines_ok:
			print("          line at %d: %s" % [int(y), str(line.map(func(c: Variant) -> String: return "%s %.0f" % [(c as Control).name, (c as Control).size.x]))])
	_check(lines_ok, "%s: the other buttons are two per line at equal widths, filling the line" % where)
	# English at font scale 1.0: two per line. Larger type may need a line
	# of its own for a long word, never more lines than buttons.
	if english and float(_settings.get(&"font_scale")) <= 1.0:
		_check(lines.size() == ceili(side_count / 2.0), "%s: %d other buttons on %d lines" % [where, side_count, lines.size()])
	else:
		_check(lines.size() <= side_count, "%s: %d other buttons on at most as many lines (%d)" % [where, side_count, lines.size()])
	# Nothing past the sides; no text cut.
	var outside: PackedStringArray = PackedStringArray()
	var cut: PackedStringArray = PackedStringArray()
	for node: Node in screen.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or control is ScrollBar:
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < view.position.x - 0.5 or rect.end.x > view.end.x + 0.5:
			outside.append("%s %s" % [control.name, str(rect)])
		if control is Label:
			var label: Label = control as Label
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF and _one_line_width(label) > label.size.x + 1.0:
				cut.append("%s (%.0f of %.0f px)" % [label.name, _one_line_width(label), label.size.x])
		if control is Button:
			var button: Button = control as Button
			if button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				cut.append("%s clipped" % button.name)
			else:
				var face: Font = button.get_theme_font(&"font")
				var px: int = button.get_theme_font_size(&"font_size")
				var room: float = button.size.x - button.get_theme_stylebox(&"normal").get_minimum_size().x
				var text: String = TranslationServer.translate(button.text)
				var words: PackedStringArray = text.split(" ", false) if button.autowrap_mode != TextServer.AUTOWRAP_OFF else PackedStringArray([text])
				for word: String in words:
					if face != null and face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > room + 1.0:
						cut.append("%s: '%s' does not fit" % [button.name, word])
	_check(outside.is_empty(), "%s: nothing sticks out at the side %s" % [where, str(outside.slice(0, 4))])
	_check(cut.is_empty(), "%s: no text is cut %s" % [where, str(cut.slice(0, 4))])


## Focus `from`, tap `action`, expect one of `to`.
func _walk(from: String, action: StringName, to: Array, what: String) -> void:
	var start: Control = _find(from) as Control
	if start == null:
		_check(false, "%s (no %s)" % [what, from])
		return
	start.grab_focus()
	await _frames(2)
	await _tap(action)
	_check(to.has(_focus_name()), "%s (%s)" % [what, _focus_name()])


## The arrows on the footer lines at 390x664, font scale 1.0.
func _check_portrait_walk(where: String, failure: Dictionary, two: Dictionary) -> void:
	await _navigate(&"level_complete", two)
	await _frames(2)
	var rtl: bool = (_find("Buttons") as Control).is_layout_rtl()
	var forward: StringName = &"ui_left" if rtl else &"ui_right"
	var backward: StringName = &"ui_right" if rtl else &"ui_left"
	# Next level | Retry, Level select | Retry with notes on the board.
	await _walk("NextButton", &"ui_down", ["RetryButton", "LevelSelectButton"], "%s: Down from Next level reaches the second line" % where)
	await _walk("RetryButton", &"ui_down", ["RetryMistakesButton"], "%s: Down from Retry reaches the third line" % where)
	await _walk("RetryMistakesButton", &"ui_up", ["RetryButton", "LevelSelectButton"], "%s: Up from the third line reaches the second" % where)
	await _walk("LevelSelectButton", &"ui_up", ["NextButton"], "%s: Up from Level select reaches Next level" % where)
	await _walk("RetryButton", forward, ["LevelSelectButton"], "%s: along the second line" % where)
	await _walk("LevelSelectButton", backward, ["RetryButton"], "%s: back along the second line" % where)
	await _walk("LevelSelectButton", forward, ["LevelSelectButton"], "%s: the line ends at Level select" % where)
	await _walk("RetryMistakesButton", &"ui_down", ["RetryMistakesButton"], "%s: Down from the last line stays" % where)
	var rows: Array = _cards()
	var last: String = str((rows[rows.size() - 1] as Control).name) if not rows.is_empty() else "?"
	await _walk("NextButton", &"ui_up", [last, "MissedPattern"], "%s: Up from Next level enters the page" % where)
	await _walk(last, &"ui_down", ["NextButton"], "%s: Down from the last card reaches Next level" % where)
	# A failure: Retry | Retry with notes on the board?, Level select.
	await _navigate(&"level_complete", failure)
	await _frames(2)
	var others: Array = []
	for name: String in ["RetryMistakesButton", "LevelSelectButton"]:
		if _find(name) != null:
			others.append(name)
	await _walk("RetryButton", &"ui_down", others, "%s: on a failure Down from Retry reaches the next line" % where)
	await _walk(str(others[0]), &"ui_up", ["RetryButton"], "%s: and Up comes back" % where)
