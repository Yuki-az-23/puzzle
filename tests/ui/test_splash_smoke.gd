extends SceneTree
## Headless smoke test of the creator splash (src/menus/creator_splash.gd,
## src/ui/blanket_illustration.gd) and of when Main shows it.
##
##   godot --headless --path . --script res://tests/ui/test_splash_smoke.gd
##
## It checks, with the real autoloads:
##   - a Main that a harness adds to the tree itself still starts on the
##     title screen (what every other smoke test relies on);
##   - a normal start (change_scene_to_file() to main.tscn, so Main is the
##     tree's current scene, as when the game is launched) shows the splash
##     first: the note's text, the focus on Continue, the Confirm keycap, the
##     drawing's name and description in words, the announcement (the
##     description included), no UI sound on entry, the music held back, and
##     that after IDLE_SEC seconds of real time it has not left by itself,
##     no tween is running and the music has not started although it could
##     (synthesised, unlocked, enabled);
##   - Continue, Confirm (ui_accept, on the button and with nothing focused),
##     Escape (ui_cancel) and a back request each lead to the title; the
##     music starts some frames after the first Continue, and no way of
##     leaving the splash keeps the music held;
##   - title -> settings -> title never shows it again;
##   - fit: at 1280x720 and 960x540 (compact), at font scales 0.8, 1.0, 1.5
##     and 2.0, in normal and high contrast, every region of the layout
##     measurer (screens/layout_measurer.gd) is short by 0, nothing is wider
##     or taller than the window, no text is under 12 px or cut, and Continue
##     is at least 44 px tall; the drawing is beside the text at 1280x720 /
##     1.0 and stacks above it on a window taller than wide;
##   - portrait (spec 15.25; Main flips the form when the window is
##     resized): at 390x664, 360x560, 430x740 and 768x1024 (laid out at
##     600x800), at font scales 0.8, 1.0 and 2.0 in both contrast modes, the
##     same fit checks, with the drawing stacked above the text; a flip
##     where the note scrolls (above font scale 1.0), Down, Page Down, End,
##     Up and Home on Continue scroll it and leave the focus there; a flip
##     from landscape reopens the splash with the focus on Continue
##     (focus_default()), and a flip back to landscape does too;
##   - the drawing uses only its two UiStyle tokens (text.primary,
##     surface.panel) and its mask stays inside its square; its scan rows are
##     the same on every call (no randomness), stay inside the square, use
##     several line densities, leave a gap between rows and trail a few stray
##     lines; its glow breathes slowly (period >= 4 s, within the UiStyle
##     glow range) and stops under reduced motion and in high contrast; no
##     other node of the screen is processing and, once Main's fade has
##     ended, no tween is running.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files, and the
## settings are changed in memory only; everything is put back at the end.
##
## Exit code = number of failed checks (99 = the run hung).

const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
const CreatorSplash := preload("res://src/menus/creator_splash.gd")
const LayoutMeasurer := preload("res://screens/layout_measurer.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_splash_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_splash_smoke_settings.cfg"
const WATCHDOG_SEC: float = 180.0
## Seconds of real time the splash is left alone to show that it does not
## auto-advance (and that the music does not start behind it).
const IDLE_SEC: float = 6.0
## Seconds after which Main's screen fade (Main.FADE_SEC) has surely ended.
const FADE_WAIT_SEC: float = 0.6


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
var _audio: Node = null
var _main: Control = null
var _screens_seen: Array[StringName] = []
var _announced: PackedStringArray = PackedStringArray()
var _ui_sounds: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("  FAIL  the run did not finish within %d seconds" % int(WATCHDOG_SEC))
	quit(99)


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


## Waits `seconds` of real time (the tree's timer, not a frame count).
func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## The tweens the tree is running right now, as text ("" when none).
func _running_tweens() -> String:
	var running: PackedStringArray = PackedStringArray()
	for tween: Tween in get_processed_tweens():
		if tween.is_valid() and tween.is_running():
			running.append(str(tween))
	return ", ".join(running)


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _screen() -> Control:
	var node: Variant = _main.get(&"current_screen")
	return node as Control if node is Control else null


func _screen_id() -> StringName:
	return _main.get(&"current_screen_id")


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _set_setting(property: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal(&"setting_changed", property, value)
	await _frames(3)


## Presses and releases an InputMap action through the root viewport.
func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)
	await _frames(3)


func _run() -> void:
	print("")
	print("=== creator splash smoke test ===")
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_events = root.get_node_or_null("GameEvents")
	_settings = root.get_node_or_null("SettingsManager")
	_save = root.get_node_or_null("SaveManager")
	_audio = root.get_node_or_null("AudioManager")
	if _events == null or _settings == null or _save == null or _audio == null:
		print("  FAIL  the autoloads are missing")
		quit(1)
		return

	var real_save_path: String = _save.get(&"save_path")
	var real_settings_path: String = _settings.get(&"settings_path")
	var real_settings: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode"]:
		real_settings[property] = _settings.get(property)
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"reduced_motion", false)
	_settings.set(&"color_blind_mode", &"off")
	root.size = Vector2i(1280, 720)
	await _frames(2)

	await _test_harness_start()
	await _test_normal_start()
	await _test_continue_paths()
	await _test_shown_once()
	await _test_fit()
	await _test_portrait()
	await _test_illustration()

	_section("teardown")
	_main.queue_free()
	await _frames(2)
	root.size = Vector2i(1280, 720)
	for property: StringName in real_settings:
		_settings.set(property, real_settings[property])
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
	print("")
	print("=== %d checks, %d failed ===" % [_checks, _failures])
	quit(mini(_failures, 98))


## A Main added to the tree by a harness (not the current scene) starts on
## the title screen: no other test or tool has to know about the splash.
func _test_harness_start() -> void:
	_section("a Main added by a harness")
	var main: Control = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(main)
	await _frames(3)
	_check(current_scene != main, "it is not the tree's current scene")
	_check(main.get(&"current_screen_id") == &"title", "it starts on the title screen (%s)" % main.get(&"current_screen_id"))
	_check(main.call(&"start_screen") == &"title", "start_screen() is the title")
	main.queue_free()
	await _frames(3)


func _test_normal_start() -> void:
	_section("a normal start")
	_events.connect(&"announce", func(text: String) -> void: _announced.append(text))
	_events.connect(&"ui_pressed", func() -> void: _ui_sounds += 1)
	_events.connect(&"ui_focus_moved", func() -> void: _ui_sounds += 1)
	# As at launch: the music has not started yet.
	_audio.call(&"set_music_enabled", false)
	_audio.call(&"set_music_enabled", true)
	var error: Error = change_scene_to_file(MAIN_SCENE)
	_check(error == OK, "main.tscn is started as the game's scene")
	await _frames(5)
	_main = current_scene as Control
	_check(_main != null and String(_main.name) == "Main", "Main is the tree's current scene")
	if _main == null:
		print("  FAIL  Main did not start; stopping")
		quit(1)
		return
	_main.connect(&"screen_changed", func(screen: StringName) -> void: _screens_seen.append(screen))
	_check(_screen_id() == &"splash", "the first screen is the splash (%s)" % _screen_id())
	var screen: Control = _screen()
	_check(screen != null and String(screen.name) == "CreatorSplash", "the screen is the CreatorSplash scene")
	_check(_main.call(&"start_screen") == &"splash", "start_screen() is the splash")
	_main.set(&"show_splash", false)
	_check(_main.call(&"start_screen") == &"title", "show_splash = false starts on the title")
	_main.set(&"show_splash", true)

	var heading: Label = _find("Heading") as Label
	_check(heading != null and heading.text == CreatorSplash.HEADING, "the heading reads \"%s\"" % CreatorSplash.HEADING)
	for i: int in CreatorSplash.LINES.size():
		var line: Label = _find("Line_%d" % i) as Label
		_check(line != null and line.is_visible_in_tree() and line.text == CreatorSplash.LINES[i], "line %d is shown" % (i + 1))
	var signature: Label = _find("Signature") as Label
	_check(signature != null and signature.text == CreatorSplash.SIGNATURE, "the signature line is shown")
	var button: Button = _find("ContinueButton") as Button
	_check(button != null and button.text == "Continue", "there is a Continue button")
	_check(button != null and button.theme_type_variation == UiStyle.BUTTON_PRIMARY, "Continue is the primary button")
	_check(button != null and root.gui_get_focus_owner() == button, "the focus starts on Continue")
	var key: String = KeyBindings.label(KeyBindings.ACCEPT)
	_check(button != null and not key.is_empty() and Keycap.key_of(button) == key, "Continue shows the confirm key as a keycap (%s)" % key)
	_check(button != null and button.accessibility_name == "Continue" and button.accessibility_description.contains("Shortcut: %s." % key), "Continue names its key in words for screen readers")
	var picture: BlanketIllustration = _find("Illustration") as BlanketIllustration
	_check(picture != null and picture.is_visible_in_tree(), "the drawing is shown")
	_check(picture != null and picture.accessibility_name == "Drawing" and picture.accessibility_description == BlanketIllustration.DESCRIPTION, "the drawing is named \"Drawing\" and has its description in words")
	var words: bool = true
	for word: String in ["figure", "blanket", "headphones", "screen", "eyes closed"]:
		words = words and BlanketIllustration.DESCRIPTION.contains(word)
	_check(words, "the description says what is in the picture (\"%s\")" % BlanketIllustration.DESCRIPTION)
	_check(screen != null and not screen.accessibility_name.is_empty(), "the screen has an accessibility name")
	var content_note: String = "This game gently touches on grief and guilt."
	var spoken: bool = false
	for text: String in _announced:
		if text.contains(CreatorSplash.HEADING) and text.contains(CreatorSplash.LINES[0]) and text.contains(CreatorSplash.SIGNATURE) and text.contains(BlanketIllustration.DESCRIPTION) and text.contains(content_note):
			spoken = true
	_check(spoken, "the note, the content note and the drawing's description are announced to screen readers")
	_check(CreatorSplash.LINES.size() == 4 and CreatorSplash.LINES[3] == content_note, "the content note is the fourth line, word for word (spec 15.27 A.11)")
	var note_label: Label = _find("Line_3") as Label
	_check(note_label != null and note_label.is_visible_in_tree() and note_label.text == content_note, "the content note is shown")
	_check(CreatorSplash.spoken_text().contains(content_note), "the content note is announced")
	_check(_ui_sounds == 0, "no UI sound is asked for on entry (%d)" % _ui_sounds)
	_check(bool(_audio.call(&"is_music_held")) and not bool(_audio.call(&"is_music_playing")), "the splash holds the music back")
	await _wait(IDLE_SEC)
	_check(_screen_id() == &"splash" and _screen() == screen, "it stays until the player continues (%.0f s of real time)" % IDLE_SEC)
	_check(screen != null and screen.find_children("*", "Timer", true, false).is_empty(), "the screen has no timer")
	var tweens: String = _running_tweens()
	_check(tweens.is_empty(), "no tween is running after the wait %s" % tweens)
	# The music could start now: everything is synthesised, audio is unlocked
	# (not a web build) and music is enabled. Only the hold keeps it silent.
	_audio.call(&"synthesize_all")
	await _frames(5)
	var audio_init: Node = root.get_node_or_null("AudioInit")
	var could_start: bool = bool(_audio.call(&"is_synthesis_finished")) and bool(_audio.call(&"is_music_enabled")) and audio_init != null and bool(audio_init.get(&"audio_initialized"))
	_check(could_start, "the music is ready to start (synthesised, unlocked, enabled)")
	_check(not bool(_audio.call(&"is_music_playing")), "after the idle wait the music is not playing")


func _test_continue_paths() -> void:
	_section("continuing to the title")
	var button: Button = _find("ContinueButton") as Button
	button.pressed.emit()
	await _frames(3)
	_check(_screen_id() == &"title", "pressing Continue opens the title")
	await _frames(5)
	_check(not bool(_audio.call(&"is_music_held")) and bool(_audio.call(&"is_music_playing")), "some frames after Continue the music is playing")

	await _navigate(&"splash")
	_check(_screen_id() == &"splash", "(the splash is open again)")
	_check(bool(_audio.call(&"is_music_held")) and bool(_audio.call(&"is_music_playing")), "a hold does not stop music that already plays")
	await _tap(&"ui_accept")
	_check(_screen_id() == &"title", "Confirm on the focused button opens the title")

	await _navigate(&"splash")
	(_find("ContinueButton") as Button).release_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	_check(_screen_id() == &"title", "Confirm with nothing focused opens the title")

	await _navigate(&"splash")
	await _tap(&"ui_cancel")
	_check(_screen_id() == &"title", "Escape opens the title")

	await _navigate(&"splash")
	var handled: bool = _main.call(&"handle_back", true)
	await _frames(3)
	_check(handled and _screen_id() == &"title", "a back request opens the title (and does not quit)")

	await _navigate(&"splash")
	var splash: Control = _screen()
	splash.call(&"continue_to_title")
	splash.call(&"continue_to_title")
	await _frames(3)
	_check(_screen_id() == &"title" and _screens_seen.back() == &"title", "continuing twice changes the screen once")

	# Leaving without Continue (any navigation, or the screen being freed)
	# releases the hold too.
	await _navigate(&"splash")
	_check(bool(_audio.call(&"is_music_held")), "(the splash holds the music again)")
	await _navigate(&"level_select")
	_check(_screen_id() == &"level_select" and not bool(_audio.call(&"is_music_held")), "leaving the splash another way releases the music hold")
	await _navigate(&"title")


func _test_shown_once() -> void:
	_section("shown once per launch")
	_screens_seen.clear()
	await _navigate(&"title")
	var settings_button: Button = _find("SettingsButton") as Button
	_check(settings_button != null, "the title has its Settings button")
	if settings_button != null:
		settings_button.pressed.emit()
	await _frames(4)
	_check(_screen_id() == &"settings", "Settings opens from the title")
	_main.call(&"handle_back", false)
	await _frames(4)
	_check(_screen_id() == &"title", "back from Settings is the title")
	await _navigate(&"level_select")
	_main.call(&"handle_back", false)
	await _frames(4)
	_check(_screen_id() == &"title", "back from the level select is the title")
	_check(not _screens_seen.has(&"splash"), "the splash is not shown again %s" % str(_screens_seen))


func _test_fit() -> void:
	_section("fit")
	var scales: Array[float] = [0.8, 1.0, 1.5, 2.0]
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		root.size = frame
		await _frames(3)
		var view: Rect2 = root.get_visible_rect()
		_check(view.size.is_equal_approx(Vector2(frame)), "the window is laid out at %dx%d" % [frame.x, frame.y])
		for hc: bool in [false, true]:
			for scale: float in scales:
				_settings.set(&"high_contrast_mode", hc)
				_settings.set(&"font_scale", scale)
				_settings.emit_signal(&"setting_changed", &"high_contrast_mode", hc)
				_settings.emit_signal(&"setting_changed", &"font_scale", scale)
				await _frames(2)
				await _navigate(&"splash")
				var where: String = "%dx%d font %.1f%s" % [frame.x, frame.y, scale, " high contrast" if hc else ""]
				await _check_fit(where, view, scale)
				if frame == Vector2i(1280, 720) and scale == 1.0:
					var screen: Control = _screen()
					_check(not bool(screen.get(&"fit_stacked")) and float(screen.get(&"fit_side")) == CreatorSplash.ILLUSTRATION_SIDES[0], "%s: the drawing is beside the text at its full size" % where)
	# A live change of the font scale relays the open screen (no navigation).
	root.size = Vector2i(960, 540)
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", 1.0)
	await _navigate(&"splash")
	var side_before: float = float(_screen().get(&"fit_side"))
	await _set_setting(&"font_scale", 2.0)
	await _check_fit("960x540, font scale changed live to 2.0", root.get_visible_rect(), 2.0)
	_check(float(_screen().get(&"fit_side")) < side_before, "the drawing shrank to make room for the larger text (%.0f -> %.0f px)" % [side_before, float(_screen().get(&"fit_side"))])
	_check(root.gui_get_focus_owner() == _find("ContinueButton"), "the focus stayed on Continue")
	# A window taller than wide stacks the drawing above the text.
	await _set_setting(&"font_scale", 1.0)
	var splash: Control = _screen()
	var tall: Vector2 = Vector2(540.0, 960.0)
	var first: Array = CreatorSplash._candidates(tall)[0]
	var wide_first: Array = CreatorSplash._candidates(Vector2(960.0, 540.0))[0]
	_check(bool(first[0]) and not bool(wide_first[0]), "a window taller than wide tries the stacked arrangement first")
	_check(bool(splash.call(&"_apply", tall, first)), "the stacked arrangement fits a 540x960 window")
	splash.call(&"_fit")
	await _frames(2)
	root.size = Vector2i(1280, 720)
	await _set_setting(&"font_scale", 1.0)


## The splash upright (see the header).
func _test_portrait() -> void:
	_section("portrait")
	root.size = Vector2i(1280, 720)
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", 1.0)
	await _navigate(&"splash")
	root.size = Vector2i(390, 664)
	await _frames(4)
	_check(UiStyle.portrait_form(), "a 390x664 window is the portrait form")
	_check(_screen_id() == &"splash", "the splash is open after the flip")
	_check(root.gui_get_focus_owner() == _find("ContinueButton"), "after the flip the focus is on Continue")
	for frame: Vector2i in [Vector2i(390, 664), Vector2i(360, 560), Vector2i(430, 740), Vector2i(768, 1024)]:
		root.size = frame
		await _frames(4)
		var view: Rect2 = root.get_visible_rect()
		for hc: bool in [false, true]:
			for scale: float in [0.8, 1.0, 2.0]:
				_settings.set(&"high_contrast_mode", hc)
				_settings.set(&"font_scale", scale)
				_settings.emit_signal(&"setting_changed", &"high_contrast_mode", hc)
				_settings.emit_signal(&"setting_changed", &"font_scale", scale)
				await _frames(2)
				await _navigate(&"splash")
				var where: String = "portrait %dx%d (view %dx%d) font %.1f%s" % [frame.x, frame.y, int(view.size.x), int(view.size.y), scale, " high contrast" if hc else ""]
				_check(UiStyle.portrait_form(), "%s: the portrait form" % where)
				await _check_fit(where, view, scale, scale > 1.0)
				_check(bool(_screen().get(&"fit_stacked")), "%s: the drawing is stacked above the text" % where)
				var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
				var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
				var overflow: float = (bar.max_value - bar.page) if bar != null else 0.0
				if scale <= 1.0:
					_check(overflow <= 0.5, "%s: no scrolling at font scale %.1f (overflow %.0f px)" % [where, scale, overflow])
				elif overflow > 0.5:
					await _check_scroll_keys(where, scroll, int(overflow))
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", 1.0)
	await _navigate(&"splash")
	root.size = Vector2i(1280, 720)
	await _frames(4)
	_check(not UiStyle.portrait_form(), "a 1280x720 window is the landscape form again")
	_check(_screen_id() == &"splash" and root.gui_get_focus_owner() == _find("ContinueButton"), "after the flip back the focus is on Continue")
	UiStyle.set_portrait_form(false)


## A note that scrolls, by keyboard, with the focus on Continue.
func _check_scroll_keys(where: String, scroll: ScrollContainer, end: int) -> void:
	var button: Control = _find("ContinueButton") as Control
	button.grab_focus()
	scroll.scroll_vertical = 0
	await _frames(1)
	await _tap(&"ui_down")
	var after_down: int = scroll.scroll_vertical
	_check(after_down > 0, "%s: Down on Continue scrolls the note (%d)" % [where, after_down])
	await _tap(&"ui_page_down")
	_check(scroll.scroll_vertical > after_down or scroll.scroll_vertical == end, "%s: Page Down scrolls further (%d)" % [where, scroll.scroll_vertical])
	await _tap(&"ui_end")
	_check(scroll.scroll_vertical == end, "%s: End scrolls to the end (%d of %d)" % [where, scroll.scroll_vertical, end])
	await _tap(&"ui_up")
	_check(scroll.scroll_vertical < end, "%s: Up scrolls back" % where)
	await _tap(&"ui_home")
	_check(scroll.scroll_vertical == 0, "%s: Home scrolls to the top" % where)
	_check(button.has_focus() and _screen_id() == &"splash", "%s: the keys leave the focus on Continue" % where)


## The fit checks of one state of the open splash. With `may_scroll`
## (upright above font scale 1.0) the splash's "Scroll" may scroll down, and
## what is inside it may reach below the window, never past its sides.
func _check_fit(where: String, view: Rect2, scale: float, may_scroll: bool = false) -> void:
	var screen: Control = _screen()
	if screen == null or _screen_id() != &"splash":
		_check(false, "%s: the splash is open" % where)
		return
	var short: PackedStringArray = PackedStringArray()
	var scroll_ok: PackedStringArray = PackedStringArray(["Scroll"]) if may_scroll else PackedStringArray()
	var scroll: Control = screen.get_node_or_null("Scroll") as Control
	for row: Dictionary in LayoutMeasurer.measure(screen, view, scroll_ok, scale):
		if float(row["short_by"]) > LayoutMeasurer.SLACK:
			short.append("%s short by %.0f (%s)" % [row["region"], float(row["short_by"]), row["detail"]])
	_check(short.is_empty(), "%s: every layout region is short by 0 %s" % [where, str(short)])
	var outside: PackedStringArray = PackedStringArray()
	var small: PackedStringArray = PackedStringArray()
	var cut: PackedStringArray = PackedStringArray()
	for node: Node in screen.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			continue
		var rect: Rect2 = control.get_global_rect()
		if may_scroll and scroll != null and scroll.is_ancestor_of(control):
			if rect.position.x < view.position.x - 0.5 or rect.end.x > view.end.x + 0.5:
				outside.append(String(control.name))
		elif rect.size.x > view.size.x + 0.5 or rect.size.y > view.size.y + 0.5 or not view.grow(0.5).encloses(rect):
			outside.append(String(control.name))
		if control is Label:
			var label: Label = control as Label
			if label.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
				small.append(String(label.name))
			if label.get_visible_line_count() < label.get_line_count() or label.size.y + 0.5 < label.get_minimum_size().y:
				cut.append(String(label.name))
	_check(outside.is_empty(), "%s: nothing is wider or taller than the window %s" % [where, str(outside)])
	_check(small.is_empty(), "%s: no text under %d px %s" % [where, UiStyle.MIN_TEXT_PX, str(small)])
	_check(cut.is_empty(), "%s: no text is cut %s" % [where, str(cut)])
	var button: Button = _find("ContinueButton") as Button
	_check(button != null and button.size.y >= UiStyle.SIZE_TARGET and button.size.x >= UiStyle.SIZE_TARGET, "%s: Continue is at least %d px tall (%.0f)" % [where, UiStyle.SIZE_TARGET, button.size.y if button != null else 0.0])
	_check(button != null and button.get_theme_font_size(&"font_size") >= UiStyle.MIN_TEXT_PX, "%s: Continue's text is at least %d px" % [where, UiStyle.MIN_TEXT_PX])
	var picture: Control = _find("Illustration") as Control
	var smallest: float = CreatorSplash.ILLUSTRATION_SIDES[CreatorSplash.ILLUSTRATION_SIDES.size() - 1]
	_check(picture != null and picture.is_visible_in_tree() and minf(picture.size.x, picture.size.y) >= smallest - 0.5, "%s: the drawing is shown at %.0f px or more (%.0f)" % [where, smallest, minf(picture.size.x, picture.size.y) if picture != null else 0.0])


func _test_illustration() -> void:
	_section("the drawing")
	root.size = Vector2i(1280, 720)
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"reduced_motion", false)
	await _set_setting(&"font_scale", 1.0)
	await _navigate(&"splash")
	var picture: BlanketIllustration = _find("Illustration") as BlanketIllustration
	_check(picture != null, "the splash has its drawing")
	if picture == null:
		return

	# Two tokens only.
	var tokens: Array[StringName] = BlanketIllustration.palette_tokens()
	_check(tokens.size() == 2 and tokens.has(&"text.primary") and tokens.has(&"surface.panel"), "the drawing's palette is text.primary and surface.panel %s" % str(tokens))
	var roles: Dictionary = {}
	var kinds: Dictionary = {}
	var lit: Array[Dictionary] = BlanketIllustration.shapes(0.2)
	for shape: Dictionary in lit:
		roles[shape["role"]] = true
		kinds[shape["kind"]] = true
	var known: bool = true
	for role: StringName in roles:
		known = known and BlanketIllustration.ROLE_TOKENS.has(role) and tokens.has(BlanketIllustration.ROLE_TOKENS[role])
	_check(known and roles.has(BlanketIllustration.INK) and roles.has(BlanketIllustration.DARK), "every shape is drawn in the ink or the dark token %s" % str(roles.keys()))
	_check(kinds.size() == 4, "its mask is built from polygons, lines, circles and arcs %s" % str(kinds.keys()))
	for hc: bool in [false, true]:
		var colors: Dictionary = BlanketIllustration.palette(hc, &"off", 0.2)
		var ink: Color = UiStyle.color_for(&"text.primary", hc)
		var dark: Color = UiStyle.color_for(&"surface.panel", hc)
		var glow: Color = colors[BlanketIllustration.GLOW]
		var exact: bool = colors.size() == 3 and colors[BlanketIllustration.INK] == ink and colors[BlanketIllustration.DARK] == dark and Color(glow, 1.0) == Color(ink, 1.0) and is_equal_approx(glow.a, 0.2)
		_check(exact, "%s contrast: the colours are exactly the two tokens (the glow is the ink at a low alpha)" % ("high" if hc else "normal"))
		_check(UiStyle.contrast_ratio(ink, dark) >= 4.5, "%s contrast: ink on dark reads (%.1f:1)" % ["high" if hc else "normal", UiStyle.contrast_ratio(ink, dark)])
	var still: Array[Dictionary] = BlanketIllustration.shapes(0.0)
	var glow_shapes: int = 0
	for shape: Dictionary in still:
		if shape["role"] == BlanketIllustration.GLOW:
			glow_shapes += 1
	_check(glow_shapes == 0 and lit.size() > still.size(), "without glow no glow shape is drawn (%d fewer shapes)" % (lit.size() - still.size()))
	var square: Rect2 = Rect2(0.0, 0.0, BlanketIllustration.UNIT, BlanketIllustration.UNIT)
	var bounds: Rect2 = BlanketIllustration.bounds(lit)
	_check(square.encloses(bounds) and bounds.size.x > 60.0 and bounds.size.y > 60.0, "the mask stays inside its square and fills it (%s)" % str(bounds))
	_check_scan_rows()

	# The breath: slow, small, and the only motion.
	_check(BlanketIllustration.BREATH_PERIOD >= 4.0, "one breath takes %.0f s (at least 4)" % BlanketIllustration.BREATH_PERIOD)
	var low: float = INF
	var high: float = -INF
	var largest_step: float = 0.0
	var before: float = BlanketIllustration.breath_alpha(0.0)
	for i: int in range(1, 361):
		var alpha: float = BlanketIllustration.breath_alpha(BlanketIllustration.BREATH_PERIOD * float(i) / 360.0)
		low = minf(low, alpha)
		high = maxf(high, alpha)
		largest_step = maxf(largest_step, absf(alpha - before))
		before = alpha
	_check(low >= UiStyle.GLOW_ALPHA_MIN - 0.001 and high <= UiStyle.GLOW_ALPHA_MAX + 0.001, "the glow stays between %.2f and %.2f alpha (%.2f to %.2f)" % [UiStyle.GLOW_ALPHA_MIN, UiStyle.GLOW_ALPHA_MAX, low, high])
	_check(largest_step < 0.01, "the glow changes smoothly, never in a jump (largest step %.4f per 1/60 s)" % largest_step)
	_check(picture.is_processing() and picture.is_breathing(), "with motion on, the glow breathes")
	picture.set_process(false)
	picture.breath_time = 0.0
	var start: float = picture.glow_alpha()
	picture.advance(BlanketIllustration.BREATH_PERIOD * 0.5)
	_check(start > 0.0 and picture.glow_alpha() > start, "advance() moves the breath (%.2f -> %.2f)" % [start, picture.glow_alpha()])
	# Nothing else moves: no other node of the screen processes, and once
	# Main's fade has ended no tween runs.
	var moving: PackedStringArray = PackedStringArray()
	var nodes: Array[Node] = [_screen()]
	nodes.append_array(_screen().find_children("*", "", true, false))
	for node: Node in nodes:
		if node != picture and (node.is_processing() or node.is_physics_processing()):
			moving.append(String(node.name))
	_check(nodes.size() > 8 and nodes.has(picture) and moving.is_empty(), "no node of the screen other than the drawing is processing (%d nodes) %s" % [nodes.size(), str(moving)])
	await _wait(FADE_WAIT_SEC)
	var tweens: String = _running_tweens()
	_check(tweens.is_empty(), "no tween is running once Main's fade has ended %s" % tweens)

	await _set_setting(&"reduced_motion", true)
	var held: float = picture.breath_time
	picture.advance(1.0)
	_check(not picture.is_processing() and not picture.is_breathing(), "reduced motion stops the breath")
	_check(picture.glow_alpha() == 0.0 and picture.breath_time == held, "under reduced motion there is no glow and advance() does nothing")
	await _set_setting(&"reduced_motion", false)
	_check(picture.is_processing() and picture.glow_alpha() > 0.0, "turning reduced motion off starts it again")
	await _set_setting(&"high_contrast_mode", true)
	_check(not picture.is_processing() and picture.glow_alpha() == 0.0, "high contrast has no glow and no breath")
	await _set_setting(&"high_contrast_mode", false)


## The scan-line picture as data: static, inside the square, lines only.
func _check_scan_rows() -> void:
	for side: float in [280.0, 168.0, 96.0]:
		var pitch: int = BlanketIllustration.row_pitch(side)
		var count: int = BlanketIllustration.row_count(side)
		var thin: int = BlanketIllustration.thin_px(pitch)
		var thick: int = BlanketIllustration.thick_px(pitch)
		var enough: bool = count >= 56 and count <= 90 if side >= 168.0 else count >= 28
		_check(enough and pitch * count <= int(side), "%.0f px: %d rows of %d px" % [side, count, pitch])
		_check(thin >= 1 and thin < thick and thick < pitch, "%.0f px: thin and thick lines differ and every row keeps a gap (%d, %d of %d px)" % [side, thin, thick, pitch])
		var first: Array[Dictionary] = BlanketIllustration.scan_rows(count)
		var first_text: String = str(first)
		BlanketIllustration._row_cache.clear()
		var again: Array[Dictionary] = BlanketIllustration.scan_rows(count)
		_check(not first.is_empty() and str(again) == first_text, "%.0f px: the rows are the same on every call (%d segments)" % [side, first.size()])
		var inside: bool = true
		var levels: Dictionary = {}
		var rows_used: Dictionary = {}
		var strays: int = 0
		var lit: int = 0
		var drawn_px: int = 0
		for segment: Dictionary in again:
			var row: int = segment["row"]
			var level: int = segment["level"]
			var x0: float = segment["x0"]
			var x1: float = segment["x1"]
			var stray: bool = segment["stray"]
			inside = inside and row >= 0 and row < count and x0 >= 0.0 and x1 <= BlanketIllustration.UNIT and x1 > x0 and level >= 1 and level <= BlanketIllustration.LEVELS
			levels[level] = true
			rows_used[row] = true
			if stray:
				strays += 1
			if bool(segment["glow"]):
				lit += 1
			drawn_px += BlanketIllustration.line_px(level, row, stray, thin, thick)
		_check(inside, "%.0f px: every segment is a horizontal line inside the square" % side)
		_check(levels.size() >= 4, "%.0f px: the lines come in several densities %s" % [side, str(levels.keys())])
		_check(rows_used.size() * 2 >= count and drawn_px > 0, "%.0f px: the picture covers %d of %d rows" % [side, rows_used.size(), count])
		_check(strays >= 2 and strays * 3 <= count, "%.0f px: a few stray lines trail off (%d)" % [side, strays])
		_check(lit > 0, "%.0f px: some rows are marked for the screen's glow (%d)" % [side, lit])
