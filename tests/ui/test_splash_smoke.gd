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
##     drawing's description in words, the announcement, no UI sound on
##     entry, and that it does not leave by itself;
##   - Continue, Confirm (ui_accept, on the button and with nothing focused),
##     Escape (ui_cancel) and a back request each lead to the title;
##   - title -> settings -> title never shows it again;
##   - fit: at 1280x720 and 960x540 (compact), at font scales 0.8, 1.0, 1.5
##     and 2.0, in normal and high contrast, every region of the layout
##     measurer (screens/layout_measurer.gd) is short by 0, nothing is wider
##     or taller than the window, no text is under 12 px or cut, and Continue
##     is at least 44 px tall; the drawing is beside the text at 1280x720 /
##     1.0 and stacks above it on a window taller than wide;
##   - the drawing uses only its two UiStyle tokens (text.primary,
##     surface.panel), stays inside its square, and its glow breathes slowly
##     (period >= 4 s, within the UiStyle glow range) and stops under reduced
##     motion and in high contrast.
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
const WATCHDOG_SEC: float = 60.0
## Frames the splash is left alone to show that it does not auto-advance.
const IDLE_FRAMES: int = 90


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
	if _events == null or _settings == null or _save == null:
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
	_check(picture != null and picture.accessibility_description == "Drawing: a small figure under a blanket wearing headphones, lit by a screen.", "the drawing has its description in words")
	_check(screen != null and not screen.accessibility_name.is_empty(), "the screen has an accessibility name")
	var spoken: bool = false
	for text: String in _announced:
		if text.contains(CreatorSplash.HEADING) and text.contains(CreatorSplash.LINES[0]) and text.contains(CreatorSplash.SIGNATURE):
			spoken = true
	_check(spoken, "the note is announced to screen readers")
	_check(_ui_sounds == 0, "no UI sound is asked for on entry (%d)" % _ui_sounds)
	await _frames(IDLE_FRAMES)
	_check(_screen_id() == &"splash" and _screen() == screen, "it stays until the player continues (%d frames)" % IDLE_FRAMES)
	_check(screen != null and screen.find_children("*", "Timer", true, false).is_empty(), "the screen has no timer")


func _test_continue_paths() -> void:
	_section("continuing to the title")
	var button: Button = _find("ContinueButton") as Button
	button.pressed.emit()
	await _frames(3)
	_check(_screen_id() == &"title", "pressing Continue opens the title")

	await _navigate(&"splash")
	_check(_screen_id() == &"splash", "(the splash is open again)")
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


## The fit checks of one state of the open splash.
func _check_fit(where: String, view: Rect2, scale: float) -> void:
	var screen: Control = _screen()
	if screen == null or _screen_id() != &"splash":
		_check(false, "%s: the splash is open" % where)
		return
	var short: PackedStringArray = PackedStringArray()
	for row: Dictionary in LayoutMeasurer.measure(screen, view, PackedStringArray(), scale):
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
		if rect.size.x > view.size.x + 0.5 or rect.size.y > view.size.y + 0.5 or not view.grow(0.5).encloses(rect):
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
	_check(kinds.size() == 4, "it is built from polygons, lines, circles and arcs %s" % str(kinds.keys()))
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
	_check(square.encloses(bounds) and bounds.size.x > 60.0 and bounds.size.y > 60.0, "the picture stays inside its square and fills it (%s)" % str(bounds))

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
	_check(not _screen().is_processing(), "nothing else on the screen moves")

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
