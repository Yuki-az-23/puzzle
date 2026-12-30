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
##     Dark Stage look (no panel or box anywhere, the ground in board.bg:
##     the stage alone, an EntropyBackdrop never fed a pill, with the
##     title's film over it and under the note, grain and film as LookLevel
##     says,
##     Continue as the filled pill of the HUD's Pulse button with its ring
##     and gap focus, the signature in stage.muted and the content note in
##     stage.ink, both 4.5:1 on the ground), the order of the parts
##     (signature, heading, the three lines, the content note, Continue) and
##     their gaps (a larger one before the content note and before Continue),
##     the drawing's name and description in words, the announcement (the
##     description included), no UI sound on entry, the music held back, and
##     that after IDLE_SEC seconds of real time it has not left by itself,
##     no tween is running and the music has not started although it could
##     (synthesised, unlocked, enabled);
##   - Continue, Confirm (ui_accept, on the button and with nothing focused),
##     Escape (ui_cancel) and a back request each lead to level 1 on a save
##     with no star and to the title on a save with one; Continue's
##     description and tooltip say where it leads ("Starts level 1, First
##     Pulse." / "Opens the title screen."; on a returning save with a first
##     stretch lead "Starts level 2, Downstream.", in all seven languages
##     and with key hints hidden, and Continue opens that level); the press
##     goes where the words say also when the save has changed since they
##     were written (a star, a new lead, a lead cleared), and words written
##     again follow the save, with the press; a routed start
##     survives Settings, a language change and a layout flip; the
##     music starts some frames after the first Continue, and no way of
##     leaving the splash keeps the music held; the routed start is level
##     1's first visit, so its tutorial opens first (spec 15.40) and is
##     closed before the operator is placed;
##   - title -> settings -> title never shows it again;
##   - the arrival, driven with step() after set_process(false): the drawing
##     and the text ease from transparent to whole over ARRIVAL_SEC (never
##     under UiStyle.LIGHT_EASE_MIN) while Continue is whole and focused from
##     the start; afterwards the screen does not process; under reduced
##     motion the note is whole at once, and turning reduced motion on
##     during the arrival ends it;
##   - fit: at 1280x720 and 960x540 (compact), at font scales 0.8, 1.0, 1.5
##     and 2.0, in normal and high contrast, every region of the layout
##     measurer (screens/layout_measurer.gd) is short by 0, nothing is wider
##     or taller than the window, no text is under 12 px or cut, Continue
##     is at least 44 px tall and whole on screen, the note keeps 16 px or
##     more to the window's sides, the parts are in their order, and every
##     wrapped label has its balanced width (three px less would need another
##     line); the drawing is beside the text at 1280x720 / 1.0 and stacks
##     above it on a window taller than wide;
##   - portrait (spec 15.25; Main flips the form when the window is
##     resized): at 390x664, 360x560, 430x740 and 768x1024 (laid out at
##     600x800), at font scales 0.8, 1.0, 1.5 and 2.0 in both contrast modes, the
##     same fit checks (Scroll never wider than the window), with the drawing stacked above the text; Continue is
##     in the "Footer" strip under the ScrollContainer "Scroll", never inside
##     it, and whole on screen also where the note scrolls (above font scale
##     1.0); there Down, Page Down, End, Up and Home on Continue scroll the
##     note and leave the focus there, and Continue does not move; a flip
##     from landscape reopens the splash with the focus on Continue
##     (focus_default()), and a flip back to landscape does too;
##   - sideways phones (spec 15.35, amended 2026-12-03; a touch phone, so
##     Main flips to the sideways form): at 568x270, 667x325, 752x290,
##     844x390 and 870x350, font scale 1.0 and 2.0, and in Hebrew at
##     844x390, the splash is laid out at the phone's own size and passes
##     tests/ui/sideways_menus.gd (the layout measurer finds nothing short,
##     the note may scroll inside "Scroll", buttons 44 px, text 12 px,
##     Continue and "Footer" inside the window); Continue is in the footer,
##     outside Scroll, and has the focus;
##   - the drawing uses only its two UiStyle tokens (text.primary and the
##     ground it sits on, board.bg) and its mask stays inside its square; its scan rows are
##     the same on every call (no randomness), stay inside the square, use
##     several line densities, leave a gap between rows and trail a few stray
##     lines; its glow breathes slowly (period >= 4 s, within the UiStyle
##     glow range) and stops under reduced motion and in high contrast; once
##     the arrival has ended no other node of the screen is processing but
##     the ground while its grain steps (Full; still under reduced motion,
##     flat and eased in high contrast) and,
##     once Main's fade has ended, no tween is running.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files, and the
## settings are changed in memory only; everything is put back at the end.
##
## Exit code = number of failed checks (99 = the run hung).

const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
const CreatorSplash := preload("res://src/menus/creator_splash.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")
const LayoutMeasurer := preload("res://screens/layout_measurer.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const SidewaysMenus := preload("res://tests/ui/sideways_menus.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const FilmLayer := preload("res://src/ui/look/film_layer.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_splash_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_splash_smoke_settings.cfg"
const WATCHDOG_SEC: float = 300.0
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
	await _test_continue_with_a_star()
	await _test_continue_with_a_lead()
	await _test_words_and_press_agree()
	await _test_routed_start_survives_reloads()
	await _test_shown_once()
	await _test_arrival()
	await _test_fit()
	await _test_portrait()
	await _test_sideways()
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
	_check_look(screen)
	_check(button != null and root.gui_get_focus_owner() == button, "the focus starts on Continue")
	var key: String = KeyBindings.label(KeyBindings.ACCEPT)
	_check(button != null and not key.is_empty() and Keycap.key_of(button) == key, "Continue shows the confirm key as a keycap (%s)" % key)
	_check(button != null and button.accessibility_name == "Continue" and button.accessibility_description.contains("Shortcut: %s." % key), "Continue names its key in words for screen readers")
	# A save with no star: Continue leads to level 1, and says so from the
	# moment the screen is built.
	_check(button != null and button.accessibility_description == "Starts level 1, First Pulse. Shortcut: %s." % key,
		"on a save with no star Continue says where it leads ('%s')" % (button.accessibility_description if button != null else ""))
	_check(button != null and button.tooltip_text == "Starts level 1, First Pulse.", "and so does its tooltip ('%s')" % (button.tooltip_text if button != null else ""))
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


## The Dark Stage look of the open splash: no box, the ground, the pill,
## the quiet text roles.
func _check_look(screen: Control) -> void:
	var boxes: PackedStringArray = PackedStringArray()
	for type_name: String in ["PanelContainer", "Panel"]:
		for node: Node in screen.find_children("*", type_name, true, false):
			boxes.append(String(node.name))
	_check(boxes.is_empty() and _find("NotePanel") == null, "the note is in no panel or box %s" % str(boxes))
	var ground: ColorRect = screen.get_node_or_null("Ground") as ColorRect
	_check(ground != null and ground.get_index() == 0 and ground.color == UiStyle.color(&"board.bg") and ground.get_global_rect().encloses(root.get_visible_rect()), "the screen paints its whole ground in board.bg")
	# The ground is the board's and the title's stage, never fed a pill, with
	# the title's film over it and under the note.
	var stage: EntropyBackdrop = ground as EntropyBackdrop
	_check(stage != null and stage.flat_token == &"board.bg" and not stage.is_active() and stage.stage_pills().is_empty() and not stage.reflection_wanted(), "the ground is the stage alone: no entropy patterns, no pill, no reflection")
	var film: FilmLayer = screen.get_node_or_null("FilmLayer") as FilmLayer
	_check(film != null and film.get_index() == 1 and film.get_global_rect().encloses(root.get_visible_rect()), "the film lies over the ground and under the note")
	if stage != null and film != null:
		var level: StringName = LookLevel.of_settings(ThemePalette.settings())
		_check(stage.grain_steps() == LookLevel.grain_steps(level) and stage.is_processing() == LookLevel.grain_steps(level), "the grain steps (and the ground processes) only as LookLevel says (%s)" % level)
		_check(film.visible == LookLevel.film_shown(level), "the film is shown as LookLevel says (%s)" % level)
	var button: Button = _find("ContinueButton") as Button
	var pulse: bool = button.theme_type_variation == UiStyle.BUTTON_PULSE or button.theme_type_variation == UiStyle.BUTTON_PULSE_COMPACT
	_check(pulse and UiStyle.PILL_BUTTON_VARIATIONS.has(button.theme_type_variation), "Continue has the look of the HUD's Pulse button (%s)" % button.theme_type_variation)
	var normal: GlassPillBox = button.get_theme_stylebox(&"normal") as GlassPillBox
	_check(normal != null and normal.fill == UiStyle.color(&"stage.fill"), "Continue is the filled pill (stage.fill)")
	_check(button.get_theme_color(&"font_color") == UiStyle.color(&"on.stage") and button.get_theme_color(&"font_focus_color") == UiStyle.color(&"on.stage"), "its ink is on.stage")
	var focus: GlassPillBox = button.get_theme_stylebox(&"focus") as GlassPillBox
	_check(focus != null and focus.ring == UiStyle.color(&"focus.ring") and focus.ring_width > 0.0 and focus.ring_gap > 0.0 and focus.gap_color == UiStyle.color(&"focus.gap") and focus.fill.a == 0.0, "its focus is the focus.ring ring with the focus.gap band")
	var signature: Label = _find("Signature") as Label
	var note: Label = _find("Line_3") as Label
	var body: Label = _find("Line_0") as Label
	_check(signature.get_theme_color(&"font_color") == UiStyle.color(&"stage.muted") and signature.get_theme_font_size(&"font_size") < body.get_theme_font_size(&"font_size"), "the signature is a small muted line (stage.muted)")
	_check(note.get_theme_color(&"font_color") == UiStyle.color(&"stage.ink") and body.get_theme_color(&"font_color") == UiStyle.color(&"text.primary"), "the content note is in the quieter stage.ink, the note in text.primary")
	for label: Label in [signature, note, body, _find("Heading") as Label]:
		var ratio: float = UiStyle.contrast_ratio(label.get_theme_color(&"font_color"), ground.color)
		_check(ratio >= 4.5, "%s reads on the ground (%.1f:1)" % [label.name, ratio])
	_check_order("the open splash")


## The parts of the note top to bottom, and its larger gaps. `scrolls`: the
## note scrolls above Continue, which then stays where it is (not compared).
func _check_order(where: String, scrolls: bool = false) -> void:
	var names: PackedStringArray = PackedStringArray(["Signature", "Heading", "Line_0", "Line_1", "Line_2", "Line_3", "ContinueButton"])
	if scrolls:
		names.remove_at(names.size() - 1)
	var rects: Array[Rect2] = []
	for node_name: String in names:
		var control: Control = _find(node_name) as Control
		if control == null:
			_check(false, "%s: %s exists" % [where, node_name])
			return
		rects.append(control.get_global_rect())
	var wrong: PackedStringArray = PackedStringArray()
	for i: int in range(1, rects.size()):
		if rects[i].position.y < rects[i - 1].end.y - 0.5:
			wrong.append("%s above the end of %s" % [names[i], names[i - 1]])
	_check(wrong.is_empty(), "%s: signature, heading, the three lines, the content note, Continue, top to bottom %s" % [where, str(wrong)])
	var line_gap: float = rects[3].position.y - rects[2].end.y
	var heading_gap: float = rects[2].position.y - rects[1].end.y
	var note_gap: float = rects[5].position.y - rects[4].end.y
	var button_gap: float = note_gap if scrolls else rects[6].position.y - rects[5].end.y
	_check(heading_gap > line_gap and note_gap > heading_gap and button_gap >= note_gap - 0.5 and line_gap > 0.0, "%s: gaps of %.0f px between lines, %.0f after the heading, %.0f before the content note, %.0f before Continue" % [where, line_gap, heading_gap, note_gap, button_gap])


## The note's arrival (see the header).
func _test_arrival() -> void:
	_section("the arrival")
	root.size = Vector2i(1280, 720)
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"reduced_motion", false)
	_events.emit_signal(&"navigate", &"splash", {})
	await process_frame
	var screen: Control = _screen()
	var cover: ColorRect = _main.get_node_or_null("Fade") as ColorRect
	_check(cover != null and is_zero_approx(cover.color.a), "Main puts no cover over the splash: Continue is whole from the first frame")
	screen.set_process(false)
	screen.call(&"step", 0.0)
	_check(not screen.is_processing(), "step() does not turn processing back on")
	var button: Button = _find("ContinueButton") as Button
	var picture: Control = _find("Illustration") as Control
	var parts: Array[Control] = [picture, _find("Message") as Control, _find("Line_3") as Control]
	_check(CreatorSplash.ARRIVAL_SEC >= UiStyle.LIGHT_EASE_MIN, "the arrival takes %.1f s (never under %.1f)" % [CreatorSplash.ARRIVAL_SEC, UiStyle.LIGHT_EASE_MIN])
	var start: float = float(screen.call(&"arrival_alpha"))
	_check(bool(screen.call(&"is_arriving")) and start < 0.5, "on entry the note is still arriving (alpha %.2f)" % start)
	_check(button.modulate.a == 1.0 and button.is_visible_in_tree() and root.gui_get_focus_owner() == button, "Continue is whole and has the focus from the start")
	var inherits: bool = true
	var node: Node = button
	while node != null and node != screen:
		inherits = inherits and (node as CanvasItem).modulate.a == 1.0
		node = node.get_parent()
	_check(inherits, "nothing above Continue is faded")
	var before: float = start
	var rising: bool = true
	var together: bool = true
	var largest: float = 0.0
	for i: int in 36:
		screen.call(&"step", CreatorSplash.ARRIVAL_SEC / 40.0)
		var alpha: float = float(screen.call(&"arrival_alpha"))
		rising = rising and alpha >= before
		largest = maxf(largest, alpha - before)
		before = alpha
		for part: Control in parts:
			together = together and is_equal_approx(part.modulate.a, alpha)
	_check(rising and together and largest < 0.08, "the drawing and the text rise together, smoothly (largest step %.3f)" % largest)
	_check(bool(screen.call(&"is_arriving")) and before > 0.5 and before < 1.0, "it is not over before %.1f s (alpha %.2f)" % [CreatorSplash.ARRIVAL_SEC, before])
	screen.call(&"step", CreatorSplash.ARRIVAL_SEC)
	var whole: bool = true
	for part: Control in parts:
		whole = whole and part.modulate.a == 1.0
	_check(whole and not bool(screen.call(&"is_arriving")) and not screen.is_processing(), "then the note is whole and the screen stops processing")
	_check(root.gui_get_focus_owner() == button and _screen_id() == &"splash", "the focus stayed on Continue and nothing advanced")

	# Left alone, _process drives it.
	await _navigate(&"splash")
	screen = _screen()
	_check(screen.is_processing() and bool(screen.call(&"is_arriving")), "a new splash arrives by itself (it processes)")
	await _wait(CreatorSplash.ARRIVAL_SEC + 0.3)
	_check(not screen.is_processing() and float(screen.call(&"arrival_alpha")) == 1.0, "and is whole %.1f s later, no longer processing" % (CreatorSplash.ARRIVAL_SEC + 0.3))

	# Reduced motion turned on during the arrival ends it.
	_events.emit_signal(&"navigate", &"splash", {})
	await process_frame
	screen = _screen()
	screen.set_process(false)
	_check(bool(screen.call(&"is_arriving")), "(a new splash is arriving)")
	await _set_setting(&"reduced_motion", true)
	_check(not bool(screen.call(&"is_arriving")) and (_find("Illustration") as Control).modulate.a == 1.0, "turning reduced motion on shows the whole note at once")
	# Under reduced motion there is no arrival at all.
	_events.emit_signal(&"navigate", &"splash", {})
	await process_frame
	screen = _screen()
	var still: bool = not bool(screen.call(&"is_arriving")) and not screen.is_processing() and float(screen.call(&"arrival_alpha")) == 1.0
	for node_name: String in ["Illustration", "Message", "Line_3"]:
		still = still and (_find(node_name) as Control).modulate.a == 1.0
	_check(still, "under reduced motion the note is whole on its first frame and the screen does not process")
	await _set_setting(&"reduced_motion", false)
	await _navigate(&"title")


## The board of level 1 is the screen: game, level 1 (as a routed start).
func _on_level_one() -> bool:
	var board: Control = _screen()
	return _screen_id() == &"game" and board != null and int(board.get(&"level_number")) == 1


func _test_continue_paths() -> void:
	_section("continuing to level 1 (a save with no star)")
	_check(int(_save.call(&"total_stars")) == 0, "(the scratch save has no star)")
	var button: Button = _find("ContinueButton") as Button
	button.pressed.emit()
	await _frames(3)
	_check(_on_level_one(), "pressing Continue opens level 1 (%s)" % _screen_id())
	await _frames(5)
	_check(not bool(_audio.call(&"is_music_held")) and bool(_audio.call(&"is_music_playing")), "some frames after Continue the music is playing")

	await _navigate(&"splash")
	_check(_screen_id() == &"splash", "(the splash is open again)")
	_check(bool(_audio.call(&"is_music_held")) and bool(_audio.call(&"is_music_playing")), "a hold does not stop music that already plays")
	await _tap(&"ui_accept")
	_check(_on_level_one(), "Confirm on the focused button opens level 1")

	await _navigate(&"splash")
	(_find("ContinueButton") as Button).release_focus()
	await _frames(1)
	await _tap(&"ui_accept")
	_check(_on_level_one(), "Confirm with nothing focused opens level 1")

	await _navigate(&"splash")
	await _tap(&"ui_cancel")
	_check(_on_level_one(), "Escape opens level 1")

	await _navigate(&"splash")
	var handled: bool = _main.call(&"handle_back", true)
	await _frames(3)
	_check(handled and _on_level_one(), "a back request opens level 1 (and does not quit)")

	await _navigate(&"splash")
	var splash: Control = _screen()
	splash.call(&"continue_on")
	splash.call(&"continue_on")
	await _frames(3)
	_check(_on_level_one() and _screens_seen.back() == &"game", "continuing twice changes the screen once")

	# Leaving without Continue (any navigation, or the screen being freed)
	# releases the hold too.
	await _navigate(&"splash")
	_check(bool(_audio.call(&"is_music_held")), "(the splash holds the music again)")
	await _navigate(&"level_select")
	_check(_screen_id() == &"level_select" and not bool(_audio.call(&"is_music_held")), "leaving the splash another way releases the music hold")
	await _navigate(&"title")


func _test_continue_with_a_star() -> void:
	_section("continuing with a star (the title)")
	_save.call(&"record_result", 1, 100, 1)
	_check(int(_save.call(&"total_stars")) >= 1, "(one star is saved)")
	await _navigate(&"splash")
	var says: Button = _find("ContinueButton") as Button
	_check(says.accessibility_description == "Opens the title screen. Shortcut: %s." % KeyBindings.label(KeyBindings.ACCEPT)
		and says.tooltip_text == "Opens the title screen.", "with a star Continue says that it opens the title ('%s', '%s')" % [says.accessibility_description, says.tooltip_text])
	says.pressed.emit()
	await _frames(3)
	_check(_screen_id() == &"title", "pressing Continue opens the title")
	await _navigate(&"splash")
	await _tap(&"ui_accept")
	_check(_screen_id() == &"title", "Confirm opens the title")
	await _navigate(&"splash")
	await _tap(&"ui_cancel")
	_check(_screen_id() == &"title", "Escape opens the title")
	await _navigate(&"splash")
	var handled: bool = _main.call(&"handle_back", true)
	await _frames(3)
	_check(handled and _screen_id() == &"title", "a back request opens the title")
	await _navigate(&"splash")
	var splash: Control = _screen()
	splash.call(&"continue_on")
	splash.call(&"continue_on")
	await _frames(3)
	_check(_screen_id() == &"title" and _screens_seen.back() == &"title", "continuing twice changes the screen once")
	_save.call(&"reset_progress")
	_check(int(_save.call(&"total_stars")) == 0, "(the scratch save is clean again)")
	await _navigate(&"title")


## A returning save with a first stretch lead (a version 4 save with stars,
## migrated: SaveManager.first_stretch_lead() is 2): Continue leads to level
## 2 and says so, in every language and with key hints hidden. The scratch
## save is a fresh one again afterwards.
func _test_continue_with_a_lead() -> void:
	_section("continuing with a first stretch lead (a returning save)")
	_save.call(&"flush")
	var old: ConfigFile = ConfigFile.new()
	old.set_value("meta", "levels_version", 4)
	for key: String in ["stars_1", "stars_2", "stars_3"]:
		old.set_value("progress", key, 2)
	_check(old.save(SCRATCH_SAVE) == OK, "(a version 4 save with stars is written to the scratch file)")
	_save.call(&"load_from_disk")
	var lead: int = int(_save.call(&"first_stretch_lead", Callable()))
	_check(lead == 2 and int(_save.call(&"total_stars")) > 0, "(the migrated save has stars and leads to level 2: %d)" % lead)
	var key: String = KeyBindings.label(KeyBindings.ACCEPT)
	await _navigate(&"splash")
	var button: Button = _find("ContinueButton") as Button
	_check(button.accessibility_description == "Starts level 2, Downstream. Shortcut: %s." % key,
		"Continue says that it starts the lead's level ('%s')" % button.accessibility_description)
	_check(button.tooltip_text == "Starts level 2, Downstream.", "and so does its tooltip ('%s')" % button.tooltip_text)
	# In every language (a language change reopens the splash).
	for code: StringName in [&"nl", &"he", &"ru", &"pl", &"uk", &"rm"]:
		_settings.call(&"set_language", code)
		await _frames(6)
		button = _find("ContinueButton") as Button
		var wanted: String = I18n.t("Starts level %d, %s.") % [2, I18n.t_data("Downstream")]
		var title_words: String = I18n.t("Opens the title screen.")
		_check(_screen_id() == &"splash" and button != null and wanted != "Starts level 2, Downstream." and wanted != title_words
			and button.tooltip_text == wanted and button.accessibility_description == wanted + " " + I18n.t("Shortcut: %s.") % key,
			"%s: Continue says '%s' ('%s')" % [code, wanted, button.accessibility_description if button != null else ""])
	_settings.call(&"set_language", I18n.ENGLISH)
	I18n.clear_cache()
	await _frames(6)
	# With key hints hidden (a touch phone, spec 15.23): the tooltip has no
	# key, what is spoken keeps it, and both name the level.
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	await _navigate(&"splash")
	button = _find("ContinueButton") as Button
	_check(not Keycap.hints_shown() and button.tooltip_text == "Starts level 2, Downstream."
		and button.accessibility_description == "Starts level 2, Downstream. Shortcut: %s." % key,
		"with key hints hidden Continue still names the level ('%s', '%s')" % [button.tooltip_text, button.accessibility_description])
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	await _frames(2)
	_check(Keycap.hints_shown(), "(key hints are shown again)")
	button = _find("ContinueButton") as Button
	button.pressed.emit()
	await _frames(3)
	var board: Control = _screen()
	_check(_screen_id() == &"game" and board != null and int(board.get(&"level_number")) == 2,
		"and Continue opens level 2 (%s)" % (str(board.get(&"level_number")) if board != null else "no screen"))
	await _navigate(&"title")
	# A fresh scratch save again.
	_save.call(&"flush")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	_save.call(&"load_from_disk")
	_check(int(_save.call(&"total_stars")) == 0 and int(_save.call(&"first_stretch_lead", Callable())) == 0, "(the scratch save is fresh again)")


## Writes the scratch save as an older build left it at `version` and loads
## it (the migration then gives a returning save its first stretch lead).
func _seed_save(version: int, progress: Dictionary) -> void:
	_save.call(&"flush")
	var old: ConfigFile = ConfigFile.new()
	old.set_value("meta", "levels_version", version)
	for key: String in progress:
		old.set_value("progress", key, progress[key])
	_check(old.save(SCRATCH_SAVE) == OK, "(a version %d save is written to the scratch file)" % version)
	_save.call(&"load_from_disk")


## A fresh scratch save, loaded.
func _fresh_save() -> void:
	_save.call(&"flush")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
	_save.call(&"load_from_disk")


## "title", or "level N" on a board.
func _where() -> String:
	var screen: Control = _screen()
	if _screen_id() == &"game" and screen != null:
		return "level %d" % int(screen.get(&"level_number"))
	return String(_screen_id())


## The words on Continue and the press never part: the route is read when the
## words are written, and the press goes where they say. No player can change
## the save while the splash is open today; a later change that lets them must
## not make the button say one place and open another.
func _test_words_and_press_agree() -> void:
	_section("Continue goes where its words say")
	var key: String = KeyBindings.label(KeyBindings.ACCEPT)
	# [what, the save before, the change while the splash is open, the words
	# on entry, where they lead, the words after they are written again,
	# where those lead].
	var star: Callable = func() -> void: _save.call(&"record_result", 1, 100, 1)
	var further: Callable = func() -> void:
		_save.call(&"record_result", 2, 100, 3)
		_save.call(&"record_result", 3, 100, 3)
	var cleared: Callable = func() -> void: _save.call(&"clear_first_stretch_lead")
	var cases: Array = [
		["a first star while open", {}, star, "Starts level 1, First Pulse.", "level 1", "Opens the title screen.", "title"],
		["the lead moves on while open", {"stars_1": 2, "stars_2": 2, "stars_3": 2}, further, "Starts level 2, Downstream.", "level 2", "Starts level 4, Detour.", "level 4"],
		["the lead is cleared while open", {"stars_1": 2}, cleared, "Starts level 2, Downstream.", "level 2", "Opens the title screen.", "title"],
	]
	for case: Array in cases:
		var what: String = case[0]
		var progress: Dictionary = case[1]
		for written_again: bool in [false, true]:
			if progress.is_empty():
				_fresh_save()
			else:
				_seed_save(4, progress)
			await _navigate(&"splash")
			var button: Button = _find("ContinueButton") as Button
			_check(_screen_id() == &"splash" and button != null and button.tooltip_text == str(case[3]),
				"%s: on entry Continue says '%s' ('%s')" % [what, case[3], button.tooltip_text if button != null else ""])
			(case[2] as Callable).call()
			await _frames(3)
			var says: String = str(case[3])
			var leads: String = str(case[4])
			if written_again:
				# Any setting change writes the words again.
				await _set_setting(&"reduced_motion", true)
				await _set_setting(&"reduced_motion", false)
				says = str(case[5])
				leads = str(case[6])
			button = _find("ContinueButton") as Button
			var splash: Control = _screen()
			_check(button.tooltip_text == says and button.accessibility_description == "%s Shortcut: %s." % [says, key],
				"%s%s: Continue says '%s' ('%s', '%s')" % [what, ", words written again" if written_again else "", says, button.tooltip_text, button.accessibility_description])
			var warm: StringName = splash.call(&"next_screen")
			_check(warm == (&"title" if leads == "title" else &"game"), "%s: the screen warmed next is the one the words name (%s)" % [what, warm])
			button.pressed.emit()
			await _frames(3)
			_check(_where() == leads, "%s%s: the press opens %s, as the words say (%s)" % [what, ", words written again" if written_again else "", leads, _where()])
			await _navigate(&"title")
	# The same through the keys: Confirm goes where the words say.
	_fresh_save()
	await _navigate(&"splash")
	star.call()
	await _frames(2)
	await _tap(&"ui_accept")
	_check(_where() == "level 1", "Confirm opens level 1, as the words said, after a star was saved (%s)" % _where())
	await _navigate(&"title")
	_fresh_save()
	_check(int(_save.call(&"total_stars")) == 0 and int(_save.call(&"first_stretch_lead", Callable())) == 0, "(the scratch save is fresh again)")


## A routed start is an ordinary board: Settings, a language change and a
## layout flip keep the wave and the placed operator; back opens the levels.
func _test_routed_start_survives_reloads() -> void:
	_section("a routed start survives reloads")
	await _navigate(&"splash")
	(_find("ContinueButton") as Button).pressed.emit()
	await _frames(5)
	_check(_on_level_one(), "(level 1 is open)")
	_check(not bool(_audio.call(&"is_music_held")), "the music hold is released")
	var board: Control = _screen()
	# A routed start is level 1's first visit, so its tutorial opens first
	# (spec 15.40); closing it leaves the board to play.
	_check(bool(board.call(&"is_tutorial_open")), "level 1's tutorial opens on its first visit")
	board.call(&"close_dialog")
	await _frames(2)
	_check(not bool(board.call(&"is_tutorial_open")), "(the tutorial is closed)")
	var cell: Vector2i = board.call(&"guide_cell")
	_check(bool(board.call(&"place_operator_at", cell)), "a piece is placed on %s" % cell)
	var placed: int = (board.call(&"get_resume_state") as Dictionary).get("current", []).size()
	_check(placed == 1, "one operator is on the board (%d)" % placed)

	var settings_button: Button = _find("SettingsButton") as Button
	_check(settings_button != null, "(the HUD has its Settings button)")
	if settings_button != null:
		settings_button.pressed.emit()
	await _frames(5)
	_check(_screen_id() == &"settings", "Settings opens from the board")
	_main.call(&"handle_back", false)
	await _frames(5)
	_check_kept_board(placed, "after Settings")

	_settings.call(&"set_language", &"nl")
	await _frames(6)
	_check_kept_board(placed, "after a switch to nl")
	_settings.call(&"set_language", I18n.ENGLISH)
	I18n.clear_cache()
	await _frames(6)
	_check_kept_board(placed, "after back to English")

	for size: Vector2i in [Vector2i(390, 664), Vector2i(1280, 720)]:
		root.size = size
		await _frames(8)
		_check_kept_board(placed, "after %dx%d" % [size.x, size.y])

	_main.call(&"handle_back", false)
	await _frames(5)
	_check(_screen_id() == &"level_select", "a back request opens the level select (%s)" % _screen_id())
	root.size = Vector2i(1280, 720)
	await _frames(3)
	await _navigate(&"title")


func _check_kept_board(placed: int, where: String) -> void:
	_check(_on_level_one(), "%s: the board shows level 1 (%s)" % [where, _screen_id()])
	var board: Control = _screen()
	if board == null or _screen_id() != &"game":
		return
	var state: Dictionary = board.call(&"get_resume_state")
	var session: Object = board.get(&"session")
	_check(int(session.get(&"turn_index")) == 0, "%s: wave index 0" % where)
	_check((state.get("current", []) as Array).size() == placed, "%s: the placed operator is kept" % where)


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
	await _set_setting(&"reduced_motion", false)
	await _navigate(&"splash")
	var before_flip: Node = _screen()
	root.size = Vector2i(390, 664)
	await _frames(4)
	_check(UiStyle.portrait_form(), "a 390x664 window is the portrait form")
	_check(_screen_id() == &"splash", "the splash is open after the flip")
	_check(_screen() != before_flip, "the flip reopened the screen")
	_check(bool(_audio.call(&"is_music_held")), "after the flip the new splash still holds the music (the old one did not release it)")
	_check(not bool(_screen().call(&"is_arriving")) and is_equal_approx(float(_screen().call(&"arrival_alpha")), 1.0), "after the flip the note is whole at once: no second arrival")
	_check(root.gui_get_focus_owner() == _find("ContinueButton"), "after the flip the focus is on Continue")
	for frame: Vector2i in [Vector2i(390, 664), Vector2i(360, 560), Vector2i(430, 740), Vector2i(768, 1024)]:
		root.size = frame
		await _frames(4)
		var view: Rect2 = root.get_visible_rect()
		for hc: bool in [false, true]:
			for scale: float in [0.8, 1.0, 1.5, 2.0]:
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
				var scroll: ScrollContainer = _screen().get_node_or_null("Scroll") as ScrollContainer
				var footer: Control = _screen().get_node_or_null("Footer") as Control
				var pill: Control = _find("ContinueButton") as Control
				var in_footer: bool = scroll != null and footer != null and pill != null and footer.is_ancestor_of(pill) and not scroll.is_ancestor_of(pill)
				_check(in_footer and scroll.is_ancestor_of(_find("Illustration")) and scroll.is_ancestor_of(_find("Line_3")), "%s: Continue is in the footer, the drawing and the text in Scroll" % where)
				if in_footer:
					var strip: Rect2 = footer.get_global_rect()
					_check(scroll.get_global_rect().end.y <= strip.position.y + 0.5 and is_equal_approx(strip.end.y, view.end.y) and strip.grow(0.5).encloses(pill.get_global_rect()), "%s: the footer is the bottom of the window, under Scroll (%.0f px tall)" % [where, strip.size.y])
				# The note's scroll bar takes width from the note, never from the
				# window (360x560 at 1.5 was once 5 px too wide).
				if scroll != null:
					_check(scroll.get_global_rect().end.x <= view.end.x + 0.5, "%s: Scroll stays inside the window (%.0f px wide)" % [where, scroll.size.x])
				_check(_cut_line().is_empty(), "%s: no line of the note is cut by Continue (%s)" % [where, _cut_line()])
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
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The splash on sideways phones (see the header).
func _test_sideways() -> void:
	_section("sideways phones (spec 15.35)")
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", 1.0)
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
		root.size = frame
		await _frames(4)
		await _set_setting(&"font_scale", scale)
		await _navigate(&"splash")
		await _frames(4)
		var view: Rect2 = root.get_visible_rect()
		var where: String = "sideways %dx%d (view %dx%d) font %.1f %s" % [frame.x, frame.y, int(view.size.x), int(view.size.y), scale, language]
		var screen: Control = _screen() as Control
		var pill: Control = _find("ContinueButton") as Control
		var footer: Control = screen.get_node_or_null("Footer") as Control if screen != null else null
		var scroll: Control = screen.get_node_or_null("Scroll") as Control if screen != null else null
		var problems: PackedStringArray = SidewaysMenus.problems(screen, view, &"splash", "splash", scale, [pill, footer], root.size, root.content_scale_size)
		_check(problems.is_empty(), "%s: fits the phone (%d problem(s))" % [where, problems.size()])
		for problem: String in problems.slice(0, 8):
			print("        %s" % problem)
		_check(footer != null and scroll != null and pill != null and footer.is_ancestor_of(pill) and not scroll.is_ancestor_of(pill), "%s: Continue is in the footer, outside Scroll" % where)
		_check(root.gui_get_focus_owner() == pill, "%s: the focus is on Continue" % where)
		var note: PackedStringArray = SidewaysMenus.splash_problems(screen)
		_check(note.is_empty(), "%s: the heading and the first line show on entry (%s)" % [where, "; ".join(note)])
		_check(_cut_line().is_empty(), "%s: no line of the note is cut by Continue (%s)" % [where, _cut_line()])
	if StringName(_settings.get(&"language")) != &"en":
		_settings.call(&"set_language", &"en")
		I18n.clear_cache()
		await _frames(4)
	await _set_setting(&"font_scale", 1.0)
	root.size = Vector2i(1280, 720)
	await _frames(4)
	SidewaysMenus.end_touch()
	_check(UiStyle.form() == UiStyle.FORM_LANDSCAPE, "sideways: landscape again at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"splash")


## The line of the note that the edge of its scrolling part cuts on entry, ""
## when it ends between two lines.
func _cut_line() -> String:
	var scroll: ScrollContainer = _screen().get_node_or_null("Scroll") as ScrollContainer
	if scroll == null:
		return ""
	var edge: float = scroll.get_global_rect().end.y
	for node: Node in scroll.find_children("*", "Label", true, false):
		var label: Label = node as Label
		var line_height: float = float(label.get_line_height())
		for line: int in label.get_line_count():
			var top: float = label.get_global_rect().position.y + (line_height + float(label.get_theme_constant(&"line_spacing"))) * float(line)
			if top + 1.0 < edge and top + line_height - 1.0 > edge:
				return "line %d of '%s', %.0f to %.0f, edge %.0f" % [line + 1, label.text.left(24), top, top + line_height, edge]
	return ""


## A note that scrolls, by keyboard, with the focus on Continue.
func _check_scroll_keys(where: String, scroll: ScrollContainer, end: int) -> void:
	var button: Control = _find("ContinueButton") as Control
	button.grab_focus()
	scroll.scroll_vertical = 0
	await _frames(1)
	var place: Rect2 = button.get_global_rect()
	await _tap(&"ui_down")
	var after_down: int = scroll.scroll_vertical
	_check(after_down > 0, "%s: Down on Continue scrolls the note (%d)" % [where, after_down])
	await _tap(&"ui_page_down")
	_check(scroll.scroll_vertical > after_down or scroll.scroll_vertical == end, "%s: Page Down scrolls further (%d)" % [where, scroll.scroll_vertical])
	await _tap(&"ui_end")
	_check(scroll.scroll_vertical == end, "%s: End scrolls to the end (%d of %d)" % [where, scroll.scroll_vertical, end])
	var last: Control = _find("Line_3") as Control
	_check(last.get_global_rect().end.y <= scroll.get_global_rect().end.y + 0.5, "%s: at the end the content note is whole above Continue" % where)
	await _tap(&"ui_up")
	_check(scroll.scroll_vertical < end, "%s: Up scrolls back" % where)
	await _tap(&"ui_home")
	_check(scroll.scroll_vertical == 0, "%s: Home scrolls to the top" % where)
	_check(button.has_focus() and _screen_id() == &"splash", "%s: the keys leave the focus on Continue" % where)
	_check(button.get_global_rect().is_equal_approx(place), "%s: Continue did not move while the note scrolled" % where)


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
	_check(button != null and view.encloses(button.get_global_rect()) and (scroll == null or not scroll.is_ancestor_of(button)), "%s: Continue is whole on screen" % where)
	# Room at the edges: the note, its parts and Continue keep 16 px or more
	# to the window's sides (and to its top and bottom where nothing scrolls).
	var close: PackedStringArray = PackedStringArray()
	var unbalanced: PackedStringArray = PackedStringArray()
	for node_name: String in ["Illustration", "Signature", "Heading", "Line_0", "Line_1", "Line_2", "Line_3", "ContinueButton"]:
		var part: Control = _find(node_name) as Control
		var rect: Rect2 = part.get_global_rect()
		var scrolled: bool = may_scroll and scroll != null and scroll.is_ancestor_of(part)
		var room: float = minf(rect.position.x - view.position.x, view.end.x - rect.end.x)
		if not scrolled:
			room = minf(room, minf(rect.position.y - view.position.y, view.end.y - rect.end.y))
		if room < float(CreatorSplash.EDGE_MIN) - 0.5:
			close.append("%s %.0f px" % [node_name, room])
		var label: Label = part as Label
		if label != null and label.get_line_count() > 1:
			var font: Font = label.get_theme_font(&"font")
			var font_size: int = label.get_theme_font_size(&"font_size")
			if BalancedText.line_count(label.text, font, font_size, label.size.x - 3.0) <= label.get_line_count():
				unbalanced.append("%s (%d lines in %.0f px)" % [node_name, label.get_line_count(), label.size.x])
	_check(close.is_empty(), "%s: %d px or more between the note and the window's edges %s" % [where, CreatorSplash.EDGE_MIN, str(close)])
	_check(unbalanced.is_empty(), "%s: every wrapped label has its balanced width %s" % [where, str(unbalanced)])
	_check_order(where, may_scroll and scroll != null and scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page > 0.5)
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
	_check(tokens.size() == 2 and tokens.has(&"text.primary") and tokens.has(&"board.bg") and tokens.has(CreatorSplash.GROUND_TOKEN), "the drawing's palette is text.primary and the ground it sits on, board.bg %s" % str(tokens))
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
		var dark: Color = UiStyle.color_for(&"board.bg", hc)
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
	# Nothing else moves: once the note has arrived no other node of the
	# screen processes, and once Main's fade has ended no tween runs.
	await _wait(CreatorSplash.ARRIVAL_SEC + 0.3)
	var moving: PackedStringArray = PackedStringArray()
	var ground: EntropyBackdrop = _screen().get_node_or_null("Ground") as EntropyBackdrop
	var nodes: Array[Node] = [_screen()]
	nodes.append_array(_screen().find_children("*", "", true, false))
	for node: Node in nodes:
		# The ground's grain steps at Full (EntropyBackdrop, PER-FRAME WORK).
		if node != picture and node != ground and (node.is_processing() or node.is_physics_processing()):
			moving.append(String(node.name))
	_check(nodes.size() > 8 and nodes.has(picture) and moving.is_empty(), "no node of the screen other than the drawing and the ground's grain is processing (%d nodes) %s" % [nodes.size(), str(moving)])
	_check(ground != null and ground.is_processing() and ground.grain_steps(), "at Full the ground's grain steps")
	await _wait(FADE_WAIT_SEC)
	var tweens: String = _running_tweens()
	_check(tweens.is_empty(), "no tween is running once Main's fade has ended %s" % tweens)

	await _set_setting(&"reduced_motion", true)
	var held: float = picture.breath_time
	picture.advance(1.0)
	_check(not picture.is_processing() and not picture.is_breathing(), "reduced motion stops the breath")
	_check(ground != null and not ground.grain_steps() and ground.stage_shown(), "under reduced motion the ground's grain stands still (the stage stays)")
	_check(picture.glow_alpha() == 0.0 and picture.breath_time == held, "under reduced motion there is no glow and advance() does nothing")
	await _set_setting(&"reduced_motion", false)
	_check(picture.is_processing() and picture.glow_alpha() > 0.0, "turning reduced motion off starts it again")
	await _set_setting(&"high_contrast_mode", true)
	_check(not picture.is_processing() and picture.glow_alpha() == 0.0, "high contrast has no glow and no breath")
	_check(ground != null and not ground.stage_shown() and not ground.grain_steps() and ground.color == UiStyle.color(&"board.bg"), "in high contrast the ground gives way to flat board.bg")
	_check(ground != null and ground.is_processing() and ground.flat_level() < 1.0, "and it eases there, never cut (flat level %.2f)" % (ground.flat_level() if ground != null else -1.0))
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
