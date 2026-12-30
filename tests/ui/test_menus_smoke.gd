extends SceneTree
## Headless smoke test of the Synth Console look of the two menu screens:
## the title screen and the level select (visual style spec, 4.1 and 4.2).
##
##   godot --headless --path . --script res://tests/ui/test_menus_smoke.gd
##
## It runs res://src/main/main.tscn with the real autoloads and checks what
## the shared shell smoke test does not: the UiStyle type variations on the
## title and the cards, the keycap key hint and the panel trace on the title,
## the LED star pips and the lock pip on the cards, that no card clips its
## focus ring (clip_contents), the 64 levels in five worlds of uneven size
## (spec 15.40: each world holds its own levels in rows of at most five that
## line up, the star total counts 144), that the world list scrolls at
## 1280x720 and at 1280x960 (a 4:3 tablet, where FILL in level_select.gd
## now shares nothing) and on entry shows the focused card, the highest
## open level, whole with its ring; the arrow keys cross from a world's last
## row into the next world; and how high contrast and reduced motion
## change the screens (no glow, no breathing, nothing dimmed in high
## contrast). Then both screens on a 960x540 window (the compact layout,
## spec 15.16): the title fits without scrolling, every button and card is on
## screen horizontally and at least 44 px tall, the level select's Back,
## total and detail line stay on screen, and every level name is whole
## inside its card.
## Card fit at 960x540: at font scales 0.8, 1.0, 1.25, 1.5 and 2.0 (2.0 also
## in high contrast), with a long best score on one card, every card's
## content and every visible part of it lie inside the card, no label is
## narrower than its text, the cards of a row are one height and at least
## 44 px tall, and no card text is under 12 px.
## The words on the cards (phone audit 2026-12-22, #193): every locked card
## says what opens it ("Win level 39 first", or the short form on all of them
## alike) where an open card shows its stars, and no caption and no name is
## cut or broken inside a word (SidewaysMenus.card_problems()): in every pass
## above and below, and in every language at 752x290, 568x270, 402x679,
## 320x460, 960x540 and 1280x720 at font 1.0 and 2.0 (_test_card_words()).
## A level that was finished and not won says "Not won yet." on its card, in
## its tooltip and on the line at the bottom, never "Not played yet."
## (_test_progress_words()).
## A finger on a card (src/ui/finger_scroll.gd) at 390x664 and 752x290: a
## swipe moves the list and opens no level, a tap that trembles opens it.
## The play data question on phones, in every language (audit design G9): one
## paragraph per sentence where the card then fits, the words untouched, the
## card always inside the window, whole at font scale 1.0 in English.
## -- --select runs the level select passes alone, -- --finger the finger's,
## -- --question the question's, -- --top where the level list opens.
## The title never scrolls (style spec 4.1 / 5.4): at 1280x720 and 960x540,
## at font scales 0.8, 1.0, 1.5 and 2.0 (2.0 also in high contrast), it fits
## without scrolling, every button is on screen and at least 44 px tall, no
## text is under 12 px, and the fit tier is the plain one at 1280x720 / 1.0;
## a font scale change while Settings has the focus keeps the focus there
## when the buttons move into one row, and Left/Right walk that row (that
## side-by-side check is landscape only).
## Portrait (spec 15.25; Main flips the form when the window is resized, and
## flips it back at the end): at 390x664, 360x560, 430x740 and 768x1024
## (laid out at 600x800), at font scales 0.8, 1.0 and 2.0 in both contrast
## modes, the title's menu is min(360, the column's width) wide, every
## button (the language bar's flags too) is on screen across and at least
## 44 px tall, no control sticks out of the window at the side, no text is
## under 12 px, and at font scale 1.0 the title fits without scrolling and
## every control is inside the window; the language bar fits open and
## folded; the iPhone browser note puts its Dismiss button under its text,
## inside the window and clear of the menu; the play data question
## is at most the window less 32 px wide, its body ("Body") is a
## ScrollContainer that scrolls when it must (it does at 360x560, font
## 2.0) and its title and three buttons stay on screen. While Body
## scrolls it takes the focus with a focus ring, before the buttons (Up and
## Shift+Tab from the first button, Tab and Down at its end back to it),
## and Down, Page Down, End, Home and Up scroll it (real key events at
## 360x560 font 2.0); a body that fits takes no focus. The age card and the
## terms card (spec 15.28, 4.4) pass the same checks with their own buttons
## (the terms card's body, the whole Detailed text, scrolls at font 2.0).
## A flip from
## landscape reopens the title with the focus on Play (focus_default()),
## and on the question's first button while the question is open.
## Level select upright (spec 15.25): at the same four sizes (font 1.0, and
## 360x560 at font 2.0, where the titles wrap) each
## world's grid has as many columns as fit at CARD_MIN_WIDTH (2 at
## 390x664), nothing sticks out of the window at the side, the list does
## not scroll across, and every card is at least 44 px tall. The arrow
## keys walk the visual rows (real key events at 390x664): Down from level
## 1 to level 3, from the world's last row to the next world's first row,
## Up back and from the first row to Back, Left/Right along a row and no
## further; the same walk in Hebrew with Left/Right mirrored; a flip
## reopens the level select with the focus on a card (focus_default()).
## Landscape walks the rows of five too: Down from level 1 to level 6, Up
## to Back, from world 1's last row (31) into world 2 (32-36).
## The browser note (-- --note runs its pass alone; title_screen.gd, THE
## NOTE): on computers' windows, phones upright and sideways and an iPad, at
## font scales 1.0, 1.5 and 2.0, in English and Russian, it covers no part
## of the title, its Dismiss is one line, and where there is no room for
## both it stays away; at 1.0 it is there upright and on a computer. An
## iPad, which calls itself a Mac, gets the phone's advice.
## The play data cards (choices, age, terms) and the browser note in the
## Dark Stage look (entry menu plan 1.6), at 1280x720 and 960x540 in both
## contrast modes and on every portrait pass: the scrim is calm.shade, the
## card no chamfered panel (a calm shade; a 2 px line.control edge in high
## contrast), its buttons glass pills of one kind (one height in
## landscape), at least 44 px, the body in stage.ink, the card at most the
## window - 32 wide; focus on the least data and Escape answer as before;
## the note a calm shade with a glass Dismiss.
## Sideways phones (spec 15.35, amended 2026-12-03; KeyHints forced to a
## touch phone, so Main flips to the sideways form): at 568x270, 667x325,
## 752x290, 844x390 and 870x350, font scale 1.0 and 2.0, and in Hebrew at
## 844x390, the title, the title with the play data question open, and
## level select are laid out at the phone's own size and pass
## tests/ui/sideways_menus.gd (screens/shots.gd's measurer finds nothing
## short, no button under 44 px, no text under 12 px, Back, Play and the
## question's buttons inside the window), the title settles on its
## STAGE_DROPPED arrangement; level select keeps five cards a
## row at font 1.0 on the four larger phones, each world in rows of at most
## five, its list scrolls, Back stays on screen and the focused card is in
## view on entry; Down from level 1 reaches level 6 and Up from level 1
## reaches Back.
## The first stretch lead (first world design Part L): a save of the
## 55-level build (version 4) with stars past level 1 is migrated with no
## star on the new levels 2-10; Play's subline, description and target name
## level 2, Downstream, the lead, over the highest open level; a pick in
## level select ends the lead, and Play names the highest open level again.
## Any engine or script error logged on the way fails the run.
##
## SaveManager and SettingsManager are pointed at scratch files, and the
## settings are changed in memory only; everything is put back at the end.
##
## Exit code = number of failed checks (99 = the run hung).

const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const CalmShadeBox := preload("res://src/ui/calm_shade_box.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const SidewaysMenus := preload("res://tests/ui/sideways_menus.gd")
const Finger := preload("res://tests/ui/finger.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")


## Records what the sender would send (the "Not now" pass): nothing goes out.
class TelemetryRecorder:
	extends PlayTelemetry.Platform
	var requests: Array[Array] = []

	func send(id: int, method: String, path: String, body: String) -> bool:
		requests.append([id, method, path, body])
		return true

	func read_signup_token() -> String:
		return ""

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_menus_smoke_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_menus_smoke_settings.cfg"
const WATCHDOG_SEC: float = 420.0
## Levels in the game and the levels of each world (spec 15.40 as amended
## 2026-12-12 and the first world, Task 6.1: 64 levels, worlds of 31, 13, 6, 9 and 5).
const PHONE_AGENT: String = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
const MAC_AGENT: String = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
const LEVELS: int = 64
const WORLD_SIZES: Array[int] = [31, 13, 6, 9, 5]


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
	# This test taps faster than a person can.
	TapGuard.off = true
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


func _screen() -> Node:
	var node: Variant = _main.get(&"current_screen")
	return node if node is Node else null


func _find(node_name: String) -> Node:
	var screen: Node = _screen()
	return screen.find_child(node_name, true, false) if screen != null else null


func _navigate(screen: StringName, params: Dictionary = {}) -> void:
	_events.emit_signal(&"navigate", screen, params)
	await _frames(4)


func _set_setting(property: StringName, key: StringName, value: Variant) -> void:
	_settings.set(property, value)
	_settings.emit_signal(&"setting_changed", key, value)
	await _frames(2)


func _variation(node_name: String) -> StringName:
	var control: Control = _find(node_name) as Control
	return control.theme_type_variation if control != null else &"(missing)"


func _run() -> void:
	print("")
	print("=== menus smoke test ===")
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
	var real_settings: Dictionary = {}
	for property: StringName in [&"high_contrast_mode", &"font_scale", &"reduced_motion", &"color_blind_mode", &"graphics"]:
		real_settings[property] = _settings.get(property)
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_save.set(&"save_path", SCRATCH_SAVE)
	_save.call(&"load_from_disk")
	_save.set(&"unlock_all", false)
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.set(&"high_contrast_mode", false)
	_settings.set(&"font_scale", 1.0)
	_settings.set(&"reduced_motion", false)
	_settings.set(&"color_blind_mode", &"off")

	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	var only_sideways: bool = OS.get_cmdline_user_args().has("--sideways")
	if OS.get_cmdline_user_args().has("--finger"):
		await _test_select_finger()
		await _test_title_finger()
	elif OS.get_cmdline_user_args().has("--question"):
		await _test_consent_paragraphs()
	elif OS.get_cmdline_user_args().has("--note"):
		await _test_note()
	elif OS.get_cmdline_user_args().has("--top"):
		await _test_select_top()
	elif OS.get_cmdline_user_args().has("--row"):
		await _test_select_row_upright()
	elif OS.get_cmdline_user_args().has("--select"):
		await _test_level_select()
		await _test_progress_words()
		await _test_compact()
		await _test_card_fit()
		await _test_level_select_portrait()
		await _test_select_row_upright()
		await _test_card_words()
		await _test_select_top()
		await _test_select_finger()
	elif not only_sideways:
		await _test_title()
		await _test_title_progress()
		await _test_title_lead()
		await _test_consent_look()
		await _test_consent_paragraphs()
		await _test_consent_not_now()
		await _test_note()
		await _test_level_select()
		await _test_progress_words()
		await _test_high_contrast()
		await _test_compact()
		await _test_card_fit()
		await _test_title_fit()
		await _test_title_portrait()
		await _test_level_select_portrait()
		await _test_select_row_upright()
		await _test_card_words()
		await _test_select_top()
		await _test_select_finger()
		await _test_title_finger()
	# Only the sideways pass with -- --sideways.
	if not (OS.get_cmdline_user_args().has("--top") or OS.get_cmdline_user_args().has("--row") or OS.get_cmdline_user_args().has("--finger") or OS.get_cmdline_user_args().has("--question") or OS.get_cmdline_user_args().has("--note")):
		await _test_sideways()

	_section("teardown")
	_main.queue_free()
	await _frames(2)
	for property: StringName in real_settings:
		_settings.set(property, real_settings[property])
	_save.set(&"unlock_all", real_unlock_all)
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


func _test_title() -> void:
	_section("title screen")
	root.size = Vector2i(1280, 720)
	await _frames(3)
	await _navigate(&"title")
	_check(_find("MenuPanel") == null and _find("PanelTrace") == null, "no menu panel or circuit trace: the column stands on the stage")
	_check(_find("Ground") != null and _find("FilmLayer") != null, "the title has the board's ground and film layer")
	_check(_find("Stage") != null, "the title has its stage band")
	_check(_variation("Title") == UiStyle.HEADER_DISPLAY, "the game name uses the display type")
	_check(_variation("Pitch") == UiStyle.LABEL_BODY, "the pitch is body text")
	_check(_variation("PlayButton") == UiStyle.BUTTON_PULSE, "Play is the filled Pulse pill (%s, view %s)" % [_variation("PlayButton"), str(root.get_visible_rect().size)])
	var play: Button = _find("PlayButton") as Button
	_check(play != null and play.size.y >= UiStyle.SIZE_BUTTON_PRIMARY, "the primary button is at least %d px tall (%.0f)" % [UiStyle.SIZE_BUTTON_PRIMARY, play.size.y if play != null else -1.0])
	var level_select: Button = _find("LevelSelectButton") as Button
	_check(level_select != null and not level_select.visible, "a fresh save: no Levels button")
	_check(_variation("SettingsButton") == UiStyle.BUTTON_GLASS, "the icon row's buttons are glass pills")
	var caps: RichTextLabel = _find("KeyHintCaps") as RichTextLabel
	_check(caps != null and caps.is_visible_in_tree() and caps.get_parsed_text().length() > 0, "the key hint is shown as keycaps")
	_check(caps != null and caps.accessibility_name == _screen().call(&"key_hint_text"), "the keycap hint reads as the plain sentence")
	_check(_find("KeyHint") == null, "no hidden duplicate of the hint")
	_check(_find("Operator_0") != null, "the operator names are there")
	var screen: Node = _screen()
	_check(screen != null and screen.get(&"fit_arrangement") == &"side", "1280x720: the side arrangement (%s)" % str(screen.get(&"fit_arrangement")))
	_check(screen != null and screen.call(&"stage_running"), "the stage plays with motion on")
	var view: Control = screen.call(&"stage_view") as Control
	_check(view != null and view.is_processing() and _stage_moves(view), "the stage view processes and its clock moves")
	await _set_setting(&"reduced_motion", &"reduced_motion", true)
	_check(screen != null and not screen.call(&"stage_running") and screen.call(&"stage_shown"), "under reduced motion the stage holds one still picture")
	_check(view != null and _stage_settles(view), "under reduced motion the stage view settles and stops processing")
	await _set_setting(&"reduced_motion", &"reduced_motion", false)
	_check(view != null and view.is_processing(), "motion on again: the stage view processes")
	await _set_setting(&"graphics", &"graphics", &"light")
	await _navigate(&"title")
	screen = _screen()
	_check(screen != null and screen.get(&"fit_arrangement") == &"quiet", "Light graphics: the quiet arrangement (%s)" % str(screen.get(&"fit_arrangement")))
	var pill: Control = _find("PillView") as Control
	_check(pill != null and pill.is_visible_in_tree() and screen.call(&"pills_turning") and screen.is_processing(), "Light graphics: the pills turn and the title processes")
	await _check_pills_turn(screen)
	await _set_setting(&"graphics", &"graphics", &"full")
	await _navigate(&"title")


## One Play with the next level under it and the icon row (spec "simpler
## start", the title; Review Focus 5). A fresh save: Levels and the stars
## hidden, Play focused, its subline "Level 1 · First Pulse". A save with
## old records on levels 1, 11 and 12: Levels and the stars shown, the
## subline names level 13. Both at 1280x720, 960x540 and 390x664. Progress
## is reset after. (11 and 12 are the 55-level 2 and 3.)
func _test_title_progress() -> void:
	_section("title: Play, its subline and the icon row by progress")
	_save.call(&"reset_progress")
	for seeded: bool in [false, true]:
		if seeded:
			for n: int in [1, 11, 12]:
				_save.call(&"record_result", n, 500 + n, 2)
		for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(390, 664)]:
			root.size = frame
			await _frames(4)
			await _navigate(&"title")
			await _frames(2)
			var where: String = "%dx%d %s" % [frame.x, frame.y, "old records on 1, 11-12" if seeded else "fresh save"]
			var screen: Node = _screen()
			var play: Button = _find("PlayButton") as Button
			var levels: Button = _find("LevelSelectButton") as Button
			var settings: Button = _find("SettingsButton") as Button
			var stars: Control = _find("StarsRow") as Control
			if screen == null or play == null or levels == null or settings == null or stars == null:
				_check(false, "%s: the title is open with its menu" % where)
				continue
			_check(play.text == "Play" and play.has_focus(), "%s: Play reads Play and has the focus (%s)" % [where, play.text])
			var wanted: String = "Level 13 · Top Shelf" if seeded else "Level 1 · First Pulse"
			_check(String(screen.call(&"play_subline")) == wanted, "%s: Play's subline is %s (%s)" % [where, wanted, screen.call(&"play_subline")])
			var subline: Control = _find("PlaySubline") as Control
			_check(subline != null and subline.is_visible_in_tree() and subline.get_global_rect().position.y >= play.get_global_rect().end.y - 0.5,
				"%s: the subline is shown under Play" % where)
			_check(levels.is_visible_in_tree() == seeded, "%s: Levels is %s" % [where, "shown" if seeded else "hidden"])
			_check(stars.is_visible_in_tree() == seeded, "%s: the stars are %s" % [where, "shown" if seeded else "hidden"])
			_check(settings.is_visible_in_tree() and settings.get_parent().name == "IconRow", "%s: Settings is in the icon row" % where)
			for button: Button in [levels, settings]:
				if button.is_visible_in_tree():
					_check(button.text.is_empty() and HudIcons.word_of(button) != "" and button.accessibility_name == HudIcons.word_of(button)
						and button.size.x >= UiStyle.SIZE_TARGET - 0.5 and button.size.y >= UiStyle.SIZE_TARGET - 0.5,
						"%s: %s is an icon over its word, named by it, at least 44 px (%s)" % [where, button.name, str(button.size)])
			# One shape: the shown buttons of the row are rounded tiles of one
			# width and one corner radius, never capsules (font scale 1.0,
			# where the row fits on one line).
			var tiles: Array[Button] = []
			for button: Button in [levels, settings, _find("QuitButton") as Button]:
				if button != null and button.is_visible_in_tree():
					tiles.append(button)
			for tile: Button in tiles:
				var box: GlassPillBox = tile.get_theme_stylebox(&"normal") as GlassPillBox
				var first_box: GlassPillBox = tiles[0].get_theme_stylebox(&"normal") as GlassPillBox
				_check(absf(tile.size.x - tiles[0].size.x) <= 0.5 and absf(tile.size.y - tiles[0].size.y) <= 0.5,
					"%s: %s is as large as %s (%s, %s)" % [where, tile.name, tiles[0].name, str(tile.size), str(tiles[0].size)])
				_check(box != null and first_box != null and box.max_radius >= 0.0 and is_equal_approx(box.max_radius, first_box.max_radius)
					and box.max_radius < minf(tile.size.x, tile.size.y) * 0.5 - 0.5,
					"%s: %s is a rounded tile with the row's corner radius" % [where, tile.name])
			_check(HudIcons.icon_of(levels) == &"levels" and HudIcons.icon_of(settings) == &"settings" and HudIcons.word_of(levels) == "Levels",
				"%s: the icons are levels and settings, the word Levels" % where)
			var below: Node = play.get_node_or_null(play.focus_neighbor_bottom)
			_check(below == (levels if seeded else settings), "%s: Down from Play goes to %s (%s)" % [where, "Levels" if seeded else "Settings", below.name if below != null else "none"])
			if seeded:
				_check(String(screen.call(&"entry_announcement")).contains("Starts level 13, Top Shelf."), "%s: the announcement names level 13" % where)
			var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
			var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
			_check(bar != null and bar.max_value - bar.page <= 0.5, "%s: the title fits without scrolling" % where)
			_check(_buttons_fit(root.get_visible_rect()), "%s: every title button is on screen and at least 44 px tall" % where)
	_save.call(&"reset_progress")
	root.size = Vector2i(1280, 720)
	await _frames(4)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## The first stretch lead (first world design Part L): a save written by the
## 55-level build (meta/levels_version 4) with stars on its levels 1, 2 and
## 3 is migrated on load (2 and 3 become 11 and 12, SaveManager.RENUMBER),
## which sets the lead, so Play leads to level 2, the lowest open level of
## the new first stretch with no star, not to level 13, the highest open
## level. Play opens level 2. A pick in level select (an open card) ends the
## lead for good: back on the title, Play names level 13 again. Progress is
## reset after.
func _test_title_lead() -> void:
	_section("title: the first stretch lead of a migrated save")
	_save.call(&"flush")
	var old: ConfigFile = ConfigFile.new()
	old.set_value("meta", "levels_version", 4)
	for key: String in ["stars_1", "stars_2", "stars_3"]:
		old.set_value("progress", key, 2)
	_check(old.save(SCRATCH_SAVE) == OK, "lead: the version 4 save is written to the scratch file")
	_save.call(&"load_from_disk")
	var lead: int = int(_save.call(&"first_stretch_lead", Callable()))
	_check(lead == 2 and int(_save.call(&"get_stars", 11)) == 2 and bool(_save.call(&"is_unlocked", 13)),
		"lead: the migrated save leads to level 2 (%d), its old level 2 is 11 and 13 is open" % lead)
	await _navigate(&"title")
	await _frames(2)
	var screen: Node = _screen()
	var play: Button = _find("PlayButton") as Button
	if screen == null or play == null:
		_check(false, "lead: the title is open with Play")
	else:
		_check(String(screen.call(&"play_subline")) == "Level 2 · Downstream",
			"lead: Play's subline names the lead, level 2 ('%s')" % screen.call(&"play_subline"))
		_check(play.accessibility_description == "Starts level 2, Downstream.",
			"lead: Play's description names level 2 ('%s')" % play.accessibility_description)
		play.pressed.emit()
		await _frames(4)
		var board: Node = _screen()
		_check(board != null and _main.get(&"current_screen_id") == &"game" and int(board.get(&"level_number")) == 2,
			"lead: Play opens level 2 (%s)" % (str(board.get(&"level_number")) if board != null else "no screen"))
	await _navigate(&"level_select")
	var select: Node = _screen()
	var card: Button = select.call(&"card_for", 11) as Button if select != null else null
	if card == null:
		_check(false, "lead: level select shows the card of level 11")
	else:
		card.pressed.emit()
		await _frames(4)
		_check(int(_save.call(&"first_stretch_lead", Callable())) == 0, "lead: a pick in level select ends the lead")
		var picked: Node = _screen()
		_check(picked != null and int(picked.get(&"level_number")) == 11, "lead: the pick opens level 11")
	await _navigate(&"title")
	await _frames(2)
	screen = _screen()
	_check(screen != null and String(screen.call(&"play_subline")) == "Level 13 · Top Shelf",
		"lead: after the pick Play names the highest open level again ('%s')" % (screen.call(&"play_subline") if screen != null else "no title"))
	_save.call(&"reset_progress")
	await _navigate(&"title")


# The living stage's clock moves: a few frames of the view's own stepping
# move the model's time.
func _stage_moves(view: Control) -> bool:
	var model: Object = view.call(&"model")
	var before: float = float(model.call(&"cycle_time")) + float(model.call(&"cycle_index")) * 1000.0
	view.call(&"step", 0.1)
	var after: float = float(model.call(&"cycle_time")) + float(model.call(&"cycle_index")) * 1000.0
	return after > before


# Steps the view by hand for 3 s, then lets it decide: settled, no processing.
func _stage_settles(view: Control) -> bool:
	view.set(&"self_clocked", false)
	view.set_process(false)
	for i: int in 180:
		view.call(&"step", 1.0 / 60.0)
	view.set(&"self_clocked", true)
	view.call(&"step", 0.0)
	return bool(view.call(&"settled")) and not view.is_processing()


# The QUIET pills light one after another, each in turn, all four; none
# lights under reduced motion, in high contrast or behind a play data card.
func _check_pills_turn(screen: Node) -> void:
	var pills: Array[Control] = []
	for i: int in 4:
		var item: Node = _find("Operator_%d" % i)
		pills.append(item.find_child("PillView", false, false) as Control if item != null else null)
	if pills.has(null):
		_check(false, "the four QUIET pills are there")
		return
	screen.set_process(false)
	_settle_pills(pills)
	var order: Array[int] = []
	for turn: int in 5:
		screen.call(&"step", float(screen.get(&"PILL_TURN_SECONDS")) + 0.01)
		var lit: Array[int] = _lit_after(pills, 0.1)
		order.append_array(lit)
		_settle_pills(pills)
	var in_turn: bool = order.size() == 5
	for k: int in range(1, order.size()):
		if order[k] != (order[k - 1] + 1) % 4:
			in_turn = false
	_check(in_turn, "Light graphics: the four pills light in turn, one at a time (%s)" % str(order))
	for mode: Array in [[&"reduced_motion", "reduced motion"], [&"high_contrast_mode", "high contrast"]]:
		await _set_setting(mode[0], mode[0], true)
		_check(not screen.call(&"pills_turning") and not screen.is_processing(), "%s: the QUIET pills stop turning" % mode[1])
		_check(not await _a_pill_rises(screen, pills), "%s: no QUIET pill lights" % mode[1])
		await _set_setting(mode[0], mode[0], false)
	var dialog: Node = screen.call(&"show_consent") as Node
	await _frames(2)
	_check(dialog != null and not screen.call(&"pills_turning") and not screen.is_processing(), "behind a play data card the QUIET pills stop turning")
	_check(not await _a_pill_rises(screen, pills), "behind a play data card no QUIET pill lights")
	if dialog != null:
		dialog.call(&"cancel")
	await _frames(3)
	_check(screen.call(&"pills_turning") and screen.is_processing(), "after the answer they turn again")
	_settings.set(&"share_play_data", &"off")


func _a_pill_rises(screen: Node, pills: Array[Control]) -> bool:
	screen.set_process(false)
	_settle_pills(pills)
	var rose: bool = false
	for i: int in 3:
		screen.call(&"step", float(screen.get(&"PILL_TURN_SECONDS")) + 0.01)
		if not _lit_after(pills, 0.1).is_empty():
			rose = true
		_settle_pills(pills)
	await _frames(1)
	screen.call(&"_update_processing")
	return rose


# The pills are clocked by hand here: every light runs out (2 s).
func _settle_pills(pills: Array[Control]) -> void:
	for i: int in 120:
		for pill: Control in pills:
			pill.call(&"_process", 1.0 / 60.0)
			pill.set_process(false)


# The pills whose light is up `seconds` after now.
func _lit_after(pills: Array[Control], seconds: float) -> Array[int]:
	for i: int in int(ceil(seconds * 60.0)):
		for pill: Control in pills:
			pill.call(&"_process", 1.0 / 60.0)
			pill.set_process(false)
	var lit: Array[int] = []
	for p: int in pills.size():
		if float(pills[p].call(&"light_level")) > 0.0:
			lit.append(p)
	return lit


func _test_level_select() -> void:
	_section("level select")
	# 1 open with stars, 39 open without (38 has a star), 40 locked (39 has
	# none); 10 (the first stretch's last board) won, so 11, a score level,
	# is open for the Best line below; 5 stars in all.
	_save.call(&"record_result", 1, 390, 2)
	_save.call(&"record_result", 38, 410, 1)
	_save.call(&"record_result", 10, 230, 1)
	_save.call(&"record_result", 11, 410, 1)
	await _navigate(&"level_select")
	var screen: Node = _screen()
	_check(screen != null and String(screen.name) == "LevelSelect", "the level select is open")
	if screen == null:
		return
	var clipped: PackedStringArray = PackedStringArray()
	var too_short: PackedStringArray = PackedStringArray()
	for n: int in range(1, LEVELS + 1):
		var card: Button = _find("Level_%02d" % n) as Button
		if card == null:
			clipped.append("missing %d" % n)
			continue
		if card.clip_contents:
			clipped.append(String(card.name))
		if card.size.y < UiStyle.SIZE_TARGET:
			too_short.append(String(card.name))
	_check(clipped.is_empty(), "no card clips its focus ring %s" % str(clipped))
	_check(too_short.is_empty(), "every card is at least %d px tall %s" % [UiStyle.SIZE_TARGET, str(too_short)])
	_check(_variation("Level_01") == UiStyle.BUTTON_CARD, "an open level is a card")
	# Level 1 stars by pieces (Task 5.3): its card shows stars, never a best
	# score; level 11 (a score level) still does.
	var piece_card: Button = _find("Level_01") as Button
	var piece_best: Label = piece_card.find_child("Best", true, false) as Label if piece_card != null else null
	_check(piece_best != null and piece_best.text == "", "level 1's card has no Best line")
	_check(piece_card != null and not piece_card.accessibility_description.contains("390"), "level 1's card does not say a best score")
	var score_card: Button = _find("Level_11") as Button
	var score_best: Label = score_card.find_child("Best", true, false) as Label if score_card != null else null
	_check(score_best != null and score_best.text.contains("410"), "a score level's card still shows its best score")
	_check(_variation("Level_40") == UiStyle.BUTTON_CARD_DIM, "a locked level is a dim card")
	# Style spec 3.4 / 4.2: open and locked cards draw a 2 px line.control
	# edge at rest, cut 12.
	var edges: PackedStringArray = PackedStringArray()
	for card_name: String in ["Level_01", "Level_40"]:
		var card_box: StyleBox = (_find(card_name) as Button).get_theme_stylebox(&"normal")
		var width: int = int(card_box.get(&"border_width"))
		var cut: float = float(card_box.get(&"cut"))
		var edge: Color = card_box.get(&"border_color")
		if width != UiStyle.BORDER_CONTROL or not is_equal_approx(cut, UiStyle.CUT_L) or edge != UiStyle.color(&"line.control"):
			edges.append("%s %d px cut %.0f" % [card_name, width, cut])
	_check(edges.is_empty(), "cards have a 2 px line.control edge at rest, cut 12 %s" % str(edges))
	var pip1: Control = screen.call(&"pip_for", 1)
	var pip2: Control = screen.call(&"pip_for", 39)
	var pip3: Control = screen.call(&"pip_for", 40)
	_check(pip1 != null and pip1.call(&"lit"), "a level with stars has a lit LED")
	_check(pip2 != null and pip2.visible and not pip2.call(&"lit"), "an open level without stars has a dark LED")
	_check(pip3 != null and pip3.visible and int(pip3.get(&"mode")) == 3, "a locked level shows the lock")
	var status3: Label = (_find("Level_40") as Node).find_child("Status", true, false) as Label
	_check(status3 != null and not status3.visible, "a locked card has no 'Locked' word on it")
	_check(String((_find("Level_40") as Button).accessibility_name).contains("locked"), "the accessible name still says locked")
	var lock3: Label = (_find("Level_40") as Node).find_child("LockCaption", true, false) as Label
	_check(lock3 != null and lock3.is_visible_in_tree() and lock3.text == "Win level 39 first", "a locked card says what opens it (%s)" % (lock3.text if lock3 != null else "missing"))
	_check(String((_find("Level_40") as Button).accessibility_description) == "Earn at least one star on level 39 to unlock it.", "its description says the rule in full")
	_check_card_words(screen, "1280x720")
	var lock1: Label = (_find("Level_01") as Node).find_child("LockCaption", true, false) as Label
	_check(lock1 != null and not lock1.visible, "an open card shows no unlock caption")
	var stars1: Control = screen.call(&"stars_for", 1)
	_check(stars1 != null and int(stars1.get(&"earned")) == 2 and int(stars1.get(&"total")) == 3, "level 1 shows 2 of 3 star LEDs")
	var stars3: Control = screen.call(&"stars_for", 40)
	_check(stars3 != null and not stars3.visible, "a locked level says it where an open one shows its stars")
	var stars2: Control = screen.call(&"stars_for", 39)
	_check(stars2 != null and stars2.visible and int(stars2.get(&"earned")) == 0, "an open level without stars shows three empty star sockets")
	var card1_h: float = (_find("Level_01") as Control).size.y
	var card25_h: float = (_find("Level_%02d" % LEVELS) as Control).size.y
	_check(is_equal_approx(card1_h, card25_h), "every card is one size (%.0f / %.0f)" % [card1_h, card25_h])
	_check(_variation("TotalChip") == UiStyle.CHIP, "the total stars sit in a chip")
	_check(_variation("Readout") == UiStyle.PANEL_INSET, "the detail line is an inset readout")
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
	var overflow: float = (bar.max_value - bar.page) if bar != null else 999.0
	# 64 cards do not fit one screen (spec 15.40, 15.41): the list scrolls, and on
	# entry the focused card, the highest open level, is in view with its
	# ring and its world's heading when it is in the world's first row.
	_check(scroll != null and overflow > 0.5, "1280x720: the world list scrolls (overflow %.0f px)" % overflow)
	await _check_select_entry(screen, "1280x720", 39)
	_check_world_rows(screen, "1280x720")
	var total: Label = _find("TotalStars") as Label
	_check(total != null and total.text == "5 of %d stars" % (LEVELS * 3), "the star total counts every level (%s)" % (total.text if total != null else "missing"))
	_check(screen.is_processing(), "lit LEDs breathe with motion on")
	var fill_720: Vector2i = screen.call(&"fill_extra")
	# FILL (level_select.gd): a 4:3 tablet (laid out at 1280x960) has no
	# spare height with 64 levels: the list scrolls and nothing is shared;
	# the focused card is in view.
	root.size = Vector2i(1280, 960)
	await _frames(4)
	await _navigate(&"level_select")
	await _frames(4)
	var tall: Node = _screen()
	var tall_scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var tall_bar: VScrollBar = tall_scroll.get_v_scroll_bar()
	_check(tall.call(&"fill_extra") == Vector2i.ZERO and tall_bar.max_value - tall_bar.page > 0.5, "1280x960: the list scrolls and nothing is shared (%s)" % str(tall.call(&"fill_extra")))
	await _check_select_entry(tall, "1280x960", 39)
	_check(is_equal_approx((_find("Level_01") as Control).size.y, (_find("Level_%02d" % LEVELS) as Control).size.y), "1280x960: every card is one size")
	root.size = Vector2i(1280, 720)
	await _frames(4)
	await _navigate(&"level_select")
	await _frames(4)
	screen = _screen()
	_check(screen.call(&"fill_extra") == fill_720, "back at 1280x720 the list is as before (%s)" % str(screen.call(&"fill_extra")))
	await _check_walk(screen, 31, KEY_DOWN, 32, "landscape: Down from level 31 (world 1's last row) reaches level 32 (world 2)")
	await _check_walk(screen, 32, KEY_UP, 31, "landscape: Up from level 32 reaches level 31")
	await _check_walk(screen, 43, KEY_DOWN, 46, "landscape: Down from level 43 (world 2's short last row) reaches level 46")
	await _check_walk(screen, 26, KEY_DOWN, 31, "landscape: Down from level 26 reaches level 31 (world 1's short last row)")
	await _check_walk(screen, 64, KEY_DOWN, 64, "landscape: Down from level 64 stays")
	await _check_walk(screen, 62, KEY_UP, 58, "landscape: Up from level 62 reaches level 58 (world 4's last row)")
	await _check_walk(screen, 1, KEY_DOWN, 6, "landscape: Down from level 1 reaches level 6")
	await _check_walk(screen, 6, KEY_UP, 1, "landscape: Up from level 6 reaches level 1")
	await _check_walk(screen, 1, KEY_RIGHT, 2, "landscape: Right from level 1 reaches level 2")
	await _check_walk(screen, 5, KEY_RIGHT, 5, "landscape: Right from level 5 stays")
	await _check_walk(screen, 1, KEY_UP, 0, "landscape: Up from level 1 reaches Back")
	await _set_setting(&"reduced_motion", &"reduced_motion", true)
	_check(not screen.is_processing(), "the LEDs hold still under reduced motion")
	await _set_setting(&"reduced_motion", &"reduced_motion", false)
	var card1: Button = _find("Level_01") as Button
	var name1: Label = card1.find_child("LevelName", true, false) as Label
	await _set_setting(&"font_scale", &"font_scale", 2.0)
	await _frames(2)
	var name_inside: bool = name1 != null and card1.get_global_rect().grow(1.0).encloses(name1.get_global_rect())
	_check(name_inside, "at font scale 2.0 the level name stays inside its card")
	await _set_setting(&"font_scale", &"font_scale", 1.0)


func _test_high_contrast() -> void:
	_section("high contrast")
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", true)
	var screen: Node = _screen()
	_check(screen != null and not screen.is_processing(), "no breathing glow in high contrast")
	var content: Control = (_find("Level_03") as Node).find_child("Content", true, false) as Control
	_check(content != null and is_equal_approx(content.modulate.a, 1.0), "locked cards are not dimmed in high contrast")
	_check(UiStyle.glow_color(UiStyle.color(&"accent"), 0.0).a == 0.0, "glow is transparent in high contrast")
	await _navigate(&"title")
	var title: Node = _screen()
	_check(title != null and not title.call(&"stage_running"), "the title's stage holds still in high contrast")
	var title_view: Control = title.call(&"stage_view") as Control if title != null else null
	_check(title_view != null and _stage_settles(title_view), "the title's stage view settles and stops processing in high contrast")
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", false)


func _test_compact() -> void:
	_section("compact layout at 960x540")
	root.size = Vector2i(960, 540)
	await _frames(3)
	var view: Rect2 = root.get_visible_rect()
	_check(view.size == Vector2(960, 540), "the view is 960x540 (%s)" % str(view.size))
	await _navigate(&"title")
	_check(_buttons_fit(view), "title: every button is on screen and at least 44 px tall")
	var title_scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	if title_scroll != null:
		var bar: VScrollBar = title_scroll.get_v_scroll_bar()
		_check(bar.max_value - bar.page <= 0.5, "title: fits without scrolling (overflow %.0f px)" % (bar.max_value - bar.page))
	var caps: Control = _find("KeyHintCaps") as Control
	_check(caps != null and view.grow(0.5).encloses(caps.get_global_rect()), "title: the key hint is on screen")
	await _navigate(&"level_select")
	_check(_buttons_fit(view), "level select: every button and card is on screen across and at least 44 px tall")
	for node_name: String in ["BackButton", "TotalChip", "Readout"]:
		var part: Control = _find(node_name) as Control
		_check(part != null and part.is_visible_in_tree() and view.grow(0.5).encloses(part.get_global_rect()), "level select: %s is on screen" % node_name)
	var outside: PackedStringArray = PackedStringArray()
	for n: int in range(1, LEVELS + 1):
		var card: Button = _find("Level_%02d" % n) as Button
		var label: Label = card.find_child("LevelName", true, false) as Label if card != null else null
		if label == null or not card.get_global_rect().grow(1.0).encloses(label.get_global_rect()):
			outside.append("Level_%02d" % n)
	_check(outside.is_empty(), "level select: every level name stays inside its card %s" % str(outside))
	root.size = Vector2i(1280, 720)
	await _frames(3)


## The cards of a row are one height (a long name or a stacked best score
## makes only its own row higher).
func _check_card_rows(screen: Node, where: String) -> void:
	var uneven: PackedStringArray = PackedStringArray()
	for node: Node in screen.find_children("Levels", "GridContainer", true, false):
		var grid: GridContainer = node as GridContainer
		for i: int in grid.get_child_count():
			var first: Control = grid.get_child(i - i % grid.columns) as Control
			var card: Control = grid.get_child(i) as Control
			if not is_equal_approx(card.size.y, first.size.y) or not is_equal_approx(card.position.y, first.position.y):
				uneven.append("%s %.0f, %s %.0f" % [card.name, card.size.y, first.name, first.size.y])
	_check(uneven.is_empty(), "%s: the cards of a row are one height %s" % [where, str(uneven)])


## No caption and no name cut (SidewaysMenus.card_problems()).
func _check_card_words(screen: Node, where: String) -> void:
	var cards: PackedStringArray = SidewaysMenus.card_problems(screen as Control)
	_check(cards.is_empty(), "%s: every card says its words whole (%d: %s)" % [where, cards.size(), "; ".join(cards.slice(0, 6))])


## Every language on phones and on both desktop sizes (see the header).
func _test_card_words() -> void:
	_section("the words on the cards in every language")
	_settings.set(&"high_contrast_mode", false)
	for frame: Vector2i in [Vector2i(752, 290), Vector2i(568, 270), Vector2i(402, 679), Vector2i(320, 460), Vector2i(960, 540), Vector2i(1280, 720)]:
		if mini(frame.x, frame.y) < 500:
			SidewaysMenus.begin_touch()
		else:
			SidewaysMenus.end_touch()
		await _resize(frame)
		for scale: float in [1.0, 2.0]:
			await _set_setting(&"font_scale", &"font_scale", scale)
			for language: StringName in I18n.LANGUAGES:
				_settings.call(&"set_language", language)
				await _frames(3)
				await _navigate(&"level_select")
				await _frames(8)
				var where: String = "%dx%d font %.1f %s" % [frame.x, frame.y, scale, language]
				_check_card_words(_screen(), where)
				_check_card_rows(_screen(), where)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	SidewaysMenus.end_touch()
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _resize(Vector2i(1280, 720))
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## Every level card's content fits its card in the compact layout (the
## layout measurer of screens/shots.gd found Level_01/Content 187 px wide
## in a 174 px card at font scale 1.0, 178 in 174 at 2.0).
func _test_card_fit() -> void:
	_section("level card fit at 960x540")
	root.size = Vector2i(960, 540)
	await _frames(3)
	# A long best score: the widest bottom row a card can have here.
	_save.call(&"record_result", 11, 123456, 3)
	var runs: Array[Array] = [[0.8, false], [1.0, false], [1.25, false], [1.5, false], [2.0, false], [2.0, true]]
	for run: Array in runs:
		var scale: float = run[0]
		var hc: bool = run[1]
		await _set_setting(&"high_contrast_mode", &"high_contrast_mode", hc)
		await _set_setting(&"font_scale", &"font_scale", scale)
		await _navigate(&"level_select")
		await _frames(3)
		var where: String = "960x540 font %.2f%s" % [scale, " high contrast" if hc else ""]
		var outside: PackedStringArray = PackedStringArray()
		var cut: PackedStringArray = PackedStringArray()
		var small: PackedStringArray = PackedStringArray()
		var too_short: PackedStringArray = PackedStringArray()
		for n: int in range(1, LEVELS + 1):
			var card: Button = _find("Level_%02d" % n) as Button
			var content: Control = card.find_child("Content", true, false) as Control if card != null else null
			if content == null:
				outside.append("missing %d" % n)
				continue
			var card_rect: Rect2 = card.get_global_rect().grow(0.5)
			if not card_rect.encloses(content.get_global_rect()):
				outside.append("Level_%02d/Content %.0f in %.0f" % [n, content.size.x, card.size.x])
			for node: Node in content.find_children("*", "Control", true, false):
				var part: Control = node as Control
				if not part.is_visible_in_tree():
					continue
				if not card_rect.encloses(part.get_global_rect()):
					outside.append("Level_%02d/%s" % [n, part.name])
				if part is Label:
					var label: Label = part as Label
					if label.get_combined_minimum_size().x > label.size.x + 0.5:
						cut.append("Level_%02d/%s" % [n, label.name])
					if not label.text.is_empty() and label.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
						small.append("Level_%02d/%s" % [n, label.name])
			if card.size.y < UiStyle.SIZE_TARGET - 0.5:
				too_short.append(String(card.name))
		_check(outside.is_empty(), "%s: every card's content fits its card %s" % [where, str(outside)])
		_check(cut.is_empty(), "%s: no card label is narrower than its text %s" % [where, str(cut)])
		_check(small.is_empty(), "%s: no card text under %d px %s" % [where, UiStyle.MIN_TEXT_PX, str(small)])
		_check_card_rows(_screen(), where)
		_check_card_words(_screen(), where)
		_check(too_short.is_empty(), "%s: every card is at least %d px tall %s" % [where, UiStyle.SIZE_TARGET, str(too_short)])
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	root.size = Vector2i(1280, 720)
	await _frames(3)


## The arrangement and tier the title settles on at each size and font
## scale of _test_title_fit() (TitleLayout ARRANGEMENTS; Full graphics, so
## the stage is shown when it fits). A change here is a design change: the
## stage drops (to QUIET) only where this table says so. The whole
## matrix (more sizes, Hebrew, touch, progress) is
## tests/ui/test_title_fit_sweep.gd, whose EXPECTED agrees with this.
const STAGE_DROPPED: Dictionary = {
	"1280x720 font 0.8": ["side", 0],
	"1280x720 font 1.0": ["side", 0],
	"1280x720 font 1.5": ["side", 0],
	"1280x720 font 2.0": ["quiet", 3],
	"1280x720 font 2.0 high contrast": ["quiet", 3],
	"960x540 font 0.8": ["side", 0],
	"960x540 font 1.0": ["side", 0],
	"960x540 font 1.5": ["side", 3],
	"960x540 font 2.0": ["quiet", 5],
	"960x540 font 2.0 high contrast": ["quiet", 5],
	"portrait 390x664 (view 390x664) font 0.8": ["top", 0],
	"portrait 390x664 (view 390x664) font 1.0": ["top", 0],
	"portrait 390x664 (view 390x664) font 2.0": ["quiet", 5],
	"portrait 390x664 (view 390x664) font 0.8 high contrast": ["top", 0],
	"portrait 390x664 (view 390x664) font 1.0 high contrast": ["top", 0],
	"portrait 390x664 (view 390x664) font 2.0 high contrast": ["quiet", 5],
	"portrait 360x560 (view 360x560) font 0.8": ["top", 0],
	"portrait 360x560 (view 360x560) font 1.0": ["top", 3],
	"portrait 360x560 (view 360x560) font 2.0": ["quiet", 4],
	"portrait 360x560 (view 360x560) font 0.8 high contrast": ["top", 0],
	"portrait 360x560 (view 360x560) font 1.0 high contrast": ["top", 3],
	"portrait 360x560 (view 360x560) font 2.0 high contrast": ["quiet", 4],
	"portrait 430x740 (view 430x740) font 0.8": ["top", 0],
	"portrait 430x740 (view 430x740) font 1.0": ["top", 0],
	"portrait 430x740 (view 430x740) font 2.0": ["quiet", 3],
	"portrait 430x740 (view 430x740) font 0.8 high contrast": ["top", 0],
	"portrait 430x740 (view 430x740) font 1.0 high contrast": ["top", 0],
	"portrait 430x740 (view 430x740) font 2.0 high contrast": ["quiet", 3],
	"portrait 768x1024 (view 668x890) font 0.8": ["top", 0],
	"portrait 768x1024 (view 668x890) font 1.0": ["top", 0],
	"portrait 768x1024 (view 668x890) font 2.0": ["top", 3],
	"portrait 768x1024 (view 668x890) font 0.8 high contrast": ["top", 0],
	"portrait 768x1024 (view 668x890) font 1.0 high contrast": ["top", 0],
	"portrait 768x1024 (view 668x890) font 2.0 high contrast": ["top", 3],
	# Phones held sideways (_test_sideways(); touch, any language): the band
	# fits beside the column only on 844x390 and 870x350 at font 1.0; the
	# lower phones and font 1.5 and 2.0 give QUIET (spec 15.35, amended 2026-12-03).
	"sideways 568x270 font 1.0": ["quiet", 4],
	"sideways 568x270 font 1.5": ["quiet", 5],
	"sideways 568x270 font 2.0": ["quiet", 5],
	"sideways 667x325 font 1.0": ["quiet", 3],
	"sideways 667x325 font 1.5": ["quiet", 5],
	"sideways 667x325 font 2.0": ["quiet", 5],
	"sideways 752x290 font 1.0": ["quiet", 3],
	"sideways 752x290 font 1.5": ["quiet", 5],
	"sideways 752x290 font 2.0": ["quiet", 5],
	"sideways 844x390 font 1.0": ["side", 2],
	"sideways 844x390 font 1.5": ["quiet", 3],
	"sideways 844x390 font 2.0": ["quiet", 5],
	"sideways 870x350 font 1.0": ["side", 3],
	"sideways 870x350 font 1.5": ["quiet", 4],
	"sideways 870x350 font 2.0": ["quiet", 5],
}


## The play data cards and the browser note in the Dark Stage look (entry
## menu plan 1.6) on the landscape sizes, both contrast modes: see
## _check_card_look(); the focus starts on the least data and Escape still
## answers each card. The note is a calm shade with a glass Dismiss pill.
func _test_consent_look() -> void:
	_section("play data cards and browser note, Dark Stage look")
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		root.size = frame
		await _frames(3)
		for hc: bool in [false, true]:
			await _set_setting(&"high_contrast_mode", &"high_contrast_mode", hc)
			await _navigate(&"title")
			await _frames(2)
			var view: Rect2 = root.get_visible_rect()
			var where: String = "%dx%d%s" % [frame.x, frame.y, " high contrast" if hc else ""]
			var screen: Control = _screen() as Control
			for mode: StringName in [&"choices", &"age", &"terms"]:
				var dialog: Control = screen.call(&"show_consent", mode) as Control
				await _frames(3)
				var at: String = "%s %s card" % [where, mode]
				_check_card_look(at, dialog, view, hc)
				var buttons: Array = dialog.get(&"buttons")
				var least: Button = buttons[0] as Button
				_check(String(least.name) in ["NotNowButton", "AgeNoButton", "KeepButton"] and least.has_focus(),
					"%s: the focus starts on the least data (%s)" % [at, least.name])
				if mode == &"choices":
					_check_four_equal(at, dialog)
				_key(KEY_ESCAPE)
				await _frames(2)
				_check(screen.call(&"consent_dialog") == null, "%s: Escape answers it" % at)
				_settings.set(&"play_data_age_ok", -1)
				_settings.set(&"play_data_terms_seen", 0)
				_settings.set(&"play_data_not_now", 0)
			screen.call(&"show_browser_note", screen.call(&"browser_note", PHONE_AGENT))
			await _frames(3)
			var note: PanelContainer = _find("BrowserNote") as PanelContainer
			var note_box: StyleBox = note.get_theme_stylebox(&"panel") if note != null else null
			_check(note_box is CalmShadeBox, "%s: the browser note is a calm shade, no chamfered panel (%s)" % [where, note_box.get_class() if note_box != null else "none"])
			_check(_variation("DismissNoteButton") == UiStyle.BUTTON_GLASS, "%s: Dismiss is a glass pill" % where)
			screen.call(&"show_browser_note", "")
			await _frames(2)
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", false)
	root.size = Vector2i(1280, 720)
	await _frames(3)
	await _navigate(&"title")


## The browser note keeps off the menu (title_screen.gd, THE NOTE). The
## phone audit found it over Play on every iPhone held sideways, with its
## Dismiss one letter wide, and over Settings in a small computer window.
func _test_note() -> void:
	_section("the browser note keeps off the menu")
	_settings.set(&"high_contrast_mode", false)
	await _navigate(&"title")
	var first: Control = _screen() as Control
	var phone: String = first.call(&"browser_note", PHONE_AGENT, 5)
	var mac: String = first.call(&"browser_note", MAC_AGENT, 0)
	_check(first.call(&"browser_note", MAC_AGENT, 5) == phone, "an iPad, which calls itself a Mac, gets the phone's advice")
	_check(mac.contains("Chrome") and not phone.contains("Chrome"), "only a computer is sent to another browser (%s / %s)" % [mac, phone])
	_check(phone.length() <= 80 and mac.length() <= 80, "the advice is one short thought (%d and %d letters)" % [phone.length(), mac.length()])
	var windows: Array[Array] = [
		[false, Vector2i(1280, 720)], [false, Vector2i(960, 540)], [false, Vector2i(1024, 768)],
		[true, Vector2i(402, 679)], [true, Vector2i(360, 560)], [true, Vector2i(320, 460)], [true, Vector2i(744, 1026)],
	]
	for frame: Vector2i in SidewaysMenus.SIZES:
		windows.append([true, frame])
	for language: StringName in [&"en", &"ru"]:
		_settings.call(&"set_language", language)
		await _frames(4)
		for window: Array in windows:
			var touch: bool = window[0]
			var frame: Vector2i = window[1]
			if touch:
				SidewaysMenus.begin_touch()
			await _resize(frame)
			for scale: float in [1.0, 1.5, 2.0]:
				await _set_setting(&"font_scale", &"font_scale", scale)
				await _navigate(&"title")
				await _frames(3)
				var title: Control = _screen() as Control
				var where: String = "note %dx%d font %.1f %s" % [frame.x, frame.y, scale, language]
				var bare: Array = [title.get(&"fit_arrangement"), title.get(&"fit_tier")]
				title.call(&"show_browser_note", title.call(&"browser_note", PHONE_AGENT if touch else MAC_AGENT, 5 if touch else 0))
				await _frames(4)
				var sideways: bool = UiStyle.form() == UiStyle.FORM_SIDEWAYS
				_check_note(where, root.get_visible_rect(), scale == 1.0 and not sideways and frame != Vector2i(320, 460))
				title.call(&"show_browser_note", "")
				await _frames(3)
				_check([title.get(&"fit_arrangement"), title.get(&"fit_tier")] == bare, "%s: gone, the title is as it was" % where)
			if touch:
				await _set_setting(&"font_scale", &"font_scale", 1.0)
				await _resize(Vector2i(1280, 720))
				SidewaysMenus.end_touch()
				UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _frames(4)
	await _navigate(&"title")


## The note as it stands now: it covers no part of the title and its button
## is one line high, or (unless `must_show`) it stays away.
func _check_note(where: String, view: Rect2, must_show: bool) -> void:
	var note: Control = _find("BrowserNote") as Control
	if note == null or not note.is_visible_in_tree():
		_check(not must_show, "%s: the note is there" % where)
		return
	var rect: Rect2 = note.get_global_rect()
	_check(view.grow(0.5).encloses(rect), "%s: the note is inside the window (%s)" % [where, str(rect)])
	var covered: PackedStringArray = PackedStringArray()
	for part: String in ["Title", "Subtitle", "Pitch", "OperatorRow", "PlayButton", "PlaySubline", "LevelSelectButton", "SettingsButton", "QuitButton", "StarsRow", "KeyHintCaps", "LanguageBar"]:
		var control: Control = _find(part) as Control
		if control != null and control.is_visible_in_tree() and control.get_global_rect().intersection(rect).get_area() > 1.0:
			covered.append(part)
	_check(covered.is_empty(), "%s: the note covers nothing (%s)" % [where, ", ".join(covered)])
	var dismiss: Button = _find("DismissNoteButton") as Button
	var font: Font = dismiss.get_theme_font(&"font")
	var font_px: int = dismiss.get_theme_font_size(&"font_size")
	_check(dismiss.size.x >= font.get_string_size(dismiss.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x, "%s: Dismiss is one line (%s)" % [where, str(dismiss.size)])
	_check(dismiss.size.x >= UiStyle.SIZE_TARGET - 0.5 and dismiss.size.y >= UiStyle.SIZE_TARGET - 0.5, "%s: Dismiss is at least 44 px (%s)" % [where, str(dismiss.size)])


## The play data question in paragraphs (audit design G9, #201, #202): the
## words are the catalog's, a line break where a space was; where the card
## then still fits, one paragraph per sentence, and at font scale 1.0 the
## English question is whole on every phone, upright and sideways. In every
## language, also at font scale 2.0, the card with all its buttons is inside
## the window, and its spoken text is one running text.
func _test_consent_paragraphs() -> void:
	_section("the play data question in paragraphs")
	_settings.set(&"high_contrast_mode", false)
	SidewaysMenus.begin_touch()
	# The sizes at which the question stands in paragraphs, English, 1.0.
	var grouped_at: Array[Vector2i] = [Vector2i(402, 679), Vector2i(360, 640), Vector2i(360, 560), Vector2i(752, 290), Vector2i(844, 390), Vector2i(870, 350)]
	for lang: StringName in I18n.LANGUAGES:
		_settings.call(&"set_language", lang)
		for frame: Vector2i in [Vector2i(402, 679), Vector2i(360, 640), Vector2i(360, 560), Vector2i(320, 460), Vector2i(752, 290), Vector2i(568, 270), Vector2i(844, 390), Vector2i(870, 350)]:
			await _resize(frame)
			for font_scale: float in [1.0, 2.0]:
				await _set_setting(&"font_scale", &"font_scale", font_scale)
				await _navigate(&"title")
				var dialog: Control = _screen().call(&"show_consent", &"choices") as Control
				await _frames(5)
				var at: String = "%s %dx%d font %.1f" % [lang, frame.x, frame.y, font_scale]
				var body: Label = _find("ConsentBody") as Label
				_check(body.text.replace("\n", " ") == I18n.t(PlayDataConsent.BODY), "%s: every word of the question is there" % at)
				_check(not (_find("Body") as Control).accessibility_name.contains("\n"), "%s: spoken as one text" % at)
				var out: PackedStringArray = PackedStringArray()
				var view: Rect2 = root.get_visible_rect().grow(0.5)
				for control: Control in [_find("ConsentPanel") as Control, _find("ConsentTitle") as Control] + Array(dialog.get(&"buttons")):
					if not view.encloses(control.get_global_rect()):
						out.append("%s %s" % [control.name, control.get_global_rect()])
				_check(out.is_empty(), "%s: the card is inside the window (%s)" % [at, ", ".join(out)])
				if lang == &"en" and font_scale == 1.0:
					_check(not dialog.call(&"body_scrolls"), "%s: the whole question shows without a scroll" % at)
					_check(dialog.call(&"grouped") == (frame in grouped_at) and body.text.contains("\n") == (frame in grouped_at), "%s: one paragraph per answer: %s" % [at, frame in grouped_at])
				if frame == Vector2i(402, 679) and font_scale == 1.0:
					_check(dialog.call(&"grouped") and not dialog.call(&"body_scrolls"), "%s: one paragraph per answer, whole" % at)
					# The first button has the focus as the card opens: its ring
					# (a few px outside the button) keeps clear of the text.
					var first: Rect2 = (dialog.get(&"buttons")[0] as Control).get_global_rect()
					var last_text: Rect2 = (_find("Body") as Control).get_global_rect()
					var free: float = root.get_visible_rect().size.y - (_find("ConsentPanel") as Control).size.y - 2.0 * float(UiStyle.SPACE_4)
					_check(first.position.y - last_text.end.y >= float(UiStyle.SPACE_4) - 0.5 or free < 2.0 * float(UiStyle.SPACE_4), "%s: the text keeps a gap to the first button where there is room (%.0f px)" % [at, first.position.y - last_text.end.y])
				_check((_find("ConsentBody") as Label).get_theme_font_size(&"font_size") == UiStyle.type_px(&"body"), "%s: the text keeps its size" % at)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _navigate(&"title")
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## The choices card's four buttons (spec 15.37): Not now first, then the
## three sharing choices, all of one width (within 1 px) and at least 44 px.
func _check_four_equal(at: String, dialog: Control) -> void:
	var names: Array[String] = []
	var widths: Array[float] = []
	for button: Button in dialog.get(&"buttons"):
		names.append(String(button.name))
		widths.append(button.size.x)
	_check(names == ["NotNowButton", "CountsOnlyButton", "ShareResultsButton", "ShareDetailedButton"],
		"%s: four buttons, Not now first (%s)" % [at, str(names)])
	var narrowest: float = widths.min() if not widths.is_empty() else 0.0
	var widest: float = widths.max() if not widths.is_empty() else 0.0
	_check(widest - narrowest <= 1.0 and narrowest >= UiStyle.SIZE_TARGET - 0.5, "%s: the four buttons are one width (%s)" % [at, str(widths)])


## "Not now" on the web's play data card (spec 15.37): at 1280x720, 960x540
## and 390x664 the title asks on its own, the card has four buttons of one
## width that fit with 44 px targets, the focus is on "Not now", and Escape
## answers "Not now": the card closes, only the count is stored (sharing
## stays off, the question stays unanswered), nothing is sent, and the menu
## works again; the title does not ask again in the same launch.
func _test_consent_not_now() -> void:
	_section("play data card: Not now (spec 15.37)")
	var telemetry: PlayTelemetry = _main.get_node_or_null("PlayTelemetry") as PlayTelemetry
	var recorder: TelemetryRecorder = TelemetryRecorder.new()
	var real_platform: PlayTelemetry.Platform = telemetry.platform if telemetry != null else null
	var real_queue: String = telemetry.queue_path if telemetry != null else ""
	if telemetry != null:
		telemetry.use_platform(recorder)
		telemetry.queue_path = "user://test_menus_smoke_queue.json"
	PlayTelemetry.web_override = 1
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(390, 664)]:
		_settings.set(&"share_play_data", &"off")
		_settings.set(&"play_data_asked", false)
		_settings.set(&"play_data_not_now", 0)
		PlayDataConsent.asked_this_launch = false
		await _resize(frame)
		await _navigate(&"title")
		await _frames(3)
		var where: String = "web %dx%d" % [frame.x, frame.y]
		var screen: Control = _screen() as Control
		var dialog: Control = screen.call(&"consent_dialog") as Control if screen != null else null
		_check(dialog != null, "%s: the title asks" % where)
		if dialog == null:
			continue
		var view: Rect2 = root.get_visible_rect()
		_check_four_equal(where, dialog)
		var off: PackedStringArray = PackedStringArray()
		for button: Button in dialog.get(&"buttons"):
			var rect: Rect2 = button.get_global_rect()
			if not view.grow(0.5).encloses(rect) or rect.size.y < UiStyle.SIZE_TARGET - 0.5 or rect.size.x < UiStyle.SIZE_TARGET - 0.5:
				off.append("%s %s" % [button.name, str(rect)])
		_check(off.is_empty(), "%s: the four buttons are on screen with 44 px targets %s" % [where, str(off)])
		var focus: Control = root.gui_get_focus_owner()
		_check(focus != null and focus.name == "NotNowButton", "%s: the focus is on Not now (%s)" % [where, focus.name if focus != null else "none"])
		var play: Button = _find("PlayButton") as Button
		_check(play != null and play.disabled, "%s: the menu waits for the answer" % where)
		_key(KEY_ESCAPE)
		await _frames(3)
		_check(screen.call(&"consent_dialog") == null, "%s: Escape closes the card" % where)
		_check(int(_settings.get(&"play_data_not_now")) == 1 and _settings.get(&"share_play_data") == &"off" and not bool(_settings.get(&"play_data_asked")),
			"%s: Escape is Not now: only the count is stored (%d, %s, asked %s)" % [where, int(_settings.get(&"play_data_not_now")),
			str(_settings.get(&"share_play_data")), str(_settings.get(&"play_data_asked"))])
		play = _find("PlayButton") as Button
		_check(play != null and not play.disabled and play.focus_mode == Control.FOCUS_ALL and play.has_focus(), "%s: the menu works again, Play focused" % where)
		await _navigate(&"title")
		await _frames(2)
		_check((_screen() as Control).call(&"consent_dialog") == null, "%s: not asked again in the same launch" % where)
	_check(recorder.requests.is_empty(), "Not now sends nothing (%s)" % str(recorder.requests))
	PlayTelemetry.web_override = -1
	PlayDataConsent.asked_this_launch = false
	_settings.set(&"play_data_not_now", 0)
	if telemetry != null:
		telemetry.use_platform(real_platform)
		telemetry.queue_path = real_queue
	await _resize(Vector2i(1280, 720))
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## One open card's look (entry menu plan 1.6): the scrim is calm.shade
## (opaque in high contrast), the card has no chamfered panel (a calm shade;
## in high contrast a flat box with a 2 px line.control edge), its buttons
## are glass pills of one kind (none filled, none the main one), one height
## in landscape, at least 44 px, its body text stage.ink, and the card is
## at most the window - 32 wide and inside it.
func _check_card_look(where: String, dialog: Control, view: Rect2, hc: bool) -> void:
	var panel: PanelContainer = dialog.find_child("ConsentPanel", true, false) as PanelContainer
	if panel == null:
		_check(false, "%s: the card is there" % where)
		return
	var scrim: Color = dialog.call(&"scrim_color")
	_check(scrim == UiStyle.color(&"calm.shade") and (not hc or is_equal_approx(scrim.a, 1.0)), "%s: the scrim is calm.shade%s (%s)" % [where, ", opaque" if hc else "", str(scrim)])
	_check(panel.theme_type_variation != UiStyle.PANEL_CHAMFER, "%s: the card is not a PANEL_CHAMFER panel" % where)
	var box: StyleBox = panel.get_theme_stylebox(&"panel")
	var chamfered: bool = box != null and box.get_script() != null and str(box.get_script().resource_path).ends_with("chamfer_stylebox.gd")
	_check(box != null and not chamfered, "%s: no chamfer box on the card" % where)
	if hc:
		var flat: StyleBoxFlat = box as StyleBoxFlat
		_check(flat != null and flat.border_width_left == 2 and flat.border_width_top == 2 and flat.border_color == UiStyle.color(&"line.control"),
			"%s: high contrast, a 2 px line.control edge (%s)" % [where, box.get_class() if box != null else "none"])
	else:
		_check(box is CalmShadeBox, "%s: the card is a calm shade (%s)" % [where, box.get_class() if box != null else "none"])
	var rect: Rect2 = panel.get_global_rect()
	_check(rect.size.x <= view.size.x - 32.0 + 0.5 and view.grow(0.5).encloses(rect), "%s: at most the window - 32 wide and inside it (%s)" % [where, str(rect)])
	var kinds: Dictionary = {}
	var heights: Dictionary = {}
	var small: PackedStringArray = PackedStringArray()
	for button: Button in dialog.get(&"buttons"):
		kinds[button.theme_type_variation] = true
		heights[roundi(button.size.y)] = true
		if button.size.y < UiStyle.SIZE_TARGET - 0.5 or button.size.x < UiStyle.SIZE_TARGET - 0.5:
			small.append("%s %s" % [button.name, str(button.size)])
	_check(kinds.size() == 1 and kinds.has(UiStyle.BUTTON_GLASS), "%s: every button is a glass pill, none filled (%s)" % [where, str(kinds.keys())])
	if not UiStyle.portrait_form():
		_check(heights.size() == 1, "%s: the buttons are one height (%s)" % [where, str(heights.keys())])
	_check(small.is_empty(), "%s: every button is at least 44 px %s" % [where, str(small)])
	var body: Label = dialog.find_child("ConsentBody", true, false) as Label
	if body != null and body.is_visible_in_tree():
		_check(body.get_theme_color(&"font_color") == UiStyle.color(&"stage.ink"), "%s: the body text is stage.ink" % where)


## The title fits without scrolling at every size and font scale (the
## arrangements and tiers of src/menus/title_screen.gd).
func _test_title_fit() -> void:
	_section("title fit at large font scales")
	for frame: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		root.size = frame
		await _frames(3)
		var view: Rect2 = root.get_visible_rect()
		var runs: Array[Array] = [[0.8, false], [1.0, false], [1.5, false], [2.0, false], [2.0, true]]
		for run: Array in runs:
			var scale: float = run[0]
			var hc: bool = run[1]
			_settings.set(&"high_contrast_mode", hc)
			_settings.set(&"font_scale", scale)
			_settings.emit_signal(&"setting_changed", &"font_scale", scale)
			await _frames(2)
			await _navigate(&"title")
			var where: String = "%dx%d font %.1f%s" % [frame.x, frame.y, scale, " high contrast" if hc else ""]
			var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
			var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
			var overflow: float = (bar.max_value - bar.page) if bar != null else 999.0
			var tier: int = int(_screen().get(&"fit_tier"))
			_check(overflow <= 0.5, "%s: the title fits without scrolling (overflow %.0f px, tier %d)" % [where, overflow, tier])
			_check(_buttons_fit(view), "%s: every title button is on screen and at least 44 px tall" % where)
			var small: PackedStringArray = PackedStringArray()
			for node: Node in _screen().find_children("*", "Label", true, false):
				var label: Label = node as Label
				if label.is_visible_in_tree() and label.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
					small.append(String(label.name))
			_check(small.is_empty(), "%s: no title text under %d px %s" % [where, UiStyle.MIN_TEXT_PX, str(small)])
			var arrangement: String = String(_screen().get(&"fit_arrangement"))
			var wanted: Array = STAGE_DROPPED.get(where, [])
			_check(wanted == [arrangement, tier], "%s: arrangement %s tier %d (STAGE_DROPPED %s)" % [where, arrangement, tier, str(wanted)])
			if frame == Vector2i(1280, 720) and scale == 1.0:
				_check(tier == 0 and arrangement == "side" and (_find("OperatorRow") as Control).visible, "%s: the roomy side layout, operator names shown" % where)
	# The icon row stays a row through a live font scale change; the focus
	# stays on Settings, and Left / Right walk the row (with progress:
	# Levels, Settings, Quit).
	root.size = Vector2i(960, 540)
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _navigate(&"title")
	var settings_button: Button = _find("SettingsButton") as Button
	settings_button.grab_focus()
	for scale: float in [2.0, 1.0]:
		await _set_setting(&"font_scale", &"font_scale", scale)
		await _frames(2)
		var row: Control = _find("IconRow") as Control
		var lines: Array = _screen().call(&"icon_lines")
		_check(row != null and row.visible and settings_button.get_parent() == row and lines.size() == 1, "960x540 font %.1f: the icon buttons share one line (%d)" % [scale, lines.size()])
		_check(settings_button.has_focus(), "960x540 font %.1f: the Settings button keeps the focus" % scale)
		var right: Node = settings_button.get_node_or_null(settings_button.focus_neighbor_right)
		var left: Node = settings_button.get_node_or_null(settings_button.focus_neighbor_left)
		_check(right != null and right.name == "QuitButton" and left != null and left.name == "LevelSelectButton", "960x540 font %.1f: Left/Right walk the row" % scale)
		var up: Node = settings_button.get_node_or_null(settings_button.focus_neighbor_top)
		_check(up != null and up.name == "PlayButton", "960x540 font %.1f: Up from the row goes to Play" % scale)
	root.size = Vector2i(1280, 720)
	await _frames(3)


## The portrait sizes (spec 15.25); 768x1024 is laid out at 600x800.
const PORTRAIT_FRAMES: Array[Vector2i] = [Vector2i(390, 664), Vector2i(360, 560), Vector2i(430, 740), Vector2i(768, 1024)]


## A finger on a card (src/ui/finger_scroll.gd): a swipe moves the list and
## opens no level, a tap that trembles still opens it. Upright and sideways,
## on a touch phone.
func _test_select_finger() -> void:
	_section("level select: a finger scrolls from a card")
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	_save.call(&"reset_progress")
	_save.call(&"mark_all_tutorials_seen")
	for n: int in range(1, 9):
		_save.call(&"record_result", n, 200, 2)
	SidewaysMenus.begin_touch()
	Finger.begin()
	for frame: Vector2i in [Vector2i(390, 664), Vector2i(752, 290)]:
		await _resize(frame)
		await _navigate(&"level_select", {"level_number": 1})
		await _frames(8)
		var screen: Control = _screen() as Control
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		var where: String = "%dx%d" % [frame.x, frame.y]
		var stops: PackedStringArray = PackedStringArray()
		_stopping(scroll, stops)
		_check(stops.is_empty(), "%s: nothing in the list keeps a finger to itself (%s)" % [where, ", ".join(stops)])
		scroll.scroll_vertical = 0
		await _frames(2)
		var see: Rect2 = scroll.get_global_rect()
		var from: Vector2 = Vector2.ZERO
		for n: int in range(1, 9):
			var card: Control = screen.call(&"card_for", n) as Control
			if see.encloses(card.get_global_rect()):
				from = card.get_global_rect().get_center()
		_check(from != Vector2.ZERO, "%s: a card is whole on the screen" % where)
		var far: float = minf(120.0, from.y - 4.0)
		var line: String = (screen.get("_detail_label") as Label).text
		Finger.swipe(root, from, from - Vector2(0.0, far))
		await _frames(2)
		_check((screen.get("_detail_label") as Label).text == line, "%s: the line does not name the card a swipe began on ('%s')" % [where, (screen.get("_detail_label") as Label).text])
		_check(_screen() == screen and scroll.scroll_vertical >= int(far) - 2 * FingerScroll.SLOP, "%s: a swipe of %.0f px up on a card moves the list (%d) and opens nothing" % [where, far, scroll.scroll_vertical])
		# (opened again: the list still glides after the swipe)
		await _navigate(&"title")
		await _navigate(&"level_select", {"level_number": 1})
		await _frames(8)
		screen = _screen() as Control
		(_find("Scroll") as ScrollContainer).scroll_vertical = 0
		await _frames(2)
		Finger.tap(root, from, Vector2(3.0, -4.0))
		await _frames(6)
		_check(_screen() != screen and _main.get(&"current_screen_id") == &"game", "%s: a tap that trembles 5 px opens the level (%s)" % [where, _main.get(&"current_screen_id")])
		await _check_press_moves_nothing(where)
		await _check_glide_stopped(where)
		await _check_bar_taken(where)
	Finger.end()
	await _navigate(&"title")
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"level_select")


## A finger on the list's scroll bar whose touch the phone takes away leaves
## the list where it is (it jumped to its start).
func _check_bar_taken(where: String) -> void:
	await _navigate(&"title")
	await _navigate(&"level_select", {"level_number": 1})
	await _frames(8)
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	scroll.scroll_vertical = 0
	await _frames(2)
	var box: Rect2 = scroll.get_v_scroll_bar().get_global_rect()
	var at: Vector2 = Vector2(box.get_center().x, box.position.y + 6.0)
	var to: Vector2 = at + Vector2(0.0, box.size.y * 0.3)
	Finger.press(root, at, true)
	Finger.move(root, at, to)
	await _frames(1)
	var there: int = scroll.scroll_vertical
	_check(there > 20, "%s: a finger on the scroll bar moves the list (%d)" % [where, there])
	Finger.take_away(root, to)
	await _frames(2)
	_check(scroll.scroll_vertical == there, "%s: taken away by the phone, the list stays there (%d -> %d)" % [where, there, scroll.scroll_vertical])


## The title with large type on small phones: its page scrolls under a finger
## that lands on a button too, and every button can be pressed where it shows.
func _test_title_finger() -> void:
	_section("title: a finger scrolls the page from a button")
	_settings.set(&"high_contrast_mode", false)
	_save.call(&"record_result", 1, 200, 3)
	SidewaysMenus.begin_touch()
	Finger.begin()
	for spec: Array in [[Vector2i(568, 270), 2.0], [Vector2i(752, 290), 2.0], [Vector2i(360, 560), 2.0]]:
		await _resize(spec[0])
		await _set_setting(&"font_scale", &"font_scale", spec[1])
		await _navigate(&"title")
		await _frames(6)
		var where: String = "%dx%d font %.1f" % [spec[0].x, spec[0].y, spec[1]]
		var screen: Control = _screen() as Control
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		var most: int = roundi(scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page)
		_check(most >= 20, "%s: the title's page scrolls (%d px)" % [where, most])
		if most < 20:
			continue
		scroll.scroll_vertical = 0
		await _frames(3)
		var play: Rect2 = (_find("PlayButton") as Control).get_global_rect().intersection(scroll.get_global_rect())
		_check(play.size.y >= 20.0, "%s: Play shows on entry (%s)" % [where, play])
		var far: float = minf(80.0, float(most))
		Finger.swipe(root, play.get_center(), play.get_center() - Vector2(4.0, far))
		await _frames(20)
		_check(_screen() == screen and scroll.scroll_vertical > 8, "%s: a swipe on Play moves the page (%d of %d) and starts nothing" % [where, scroll.scroll_vertical, most])
		scroll.scroll_vertical = most
		await Finger.rest(root)
		var settings_button: Control = _find("SettingsButton") as Control
		var shown: Rect2 = settings_button.get_global_rect().intersection(scroll.get_global_rect())
		_check(shown.size.y >= UiStyle.SIZE_TARGET - 0.5, "%s: Settings shows whole at the page's end (%s)" % [where, shown])
		Finger.tap(root, shown.get_center())
		await _frames(6)
		_check(_main.get(&"current_screen_id") == &"settings", "%s: a tap on it opens Settings (%s)" % [where, _main.get(&"current_screen_id")])
	await _check_wandering_tap()
	await _check_second_finger()
	await _check_title_after_question()
	Finger.end()
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	SidewaysMenus.end_touch()
	await _resize(Vector2i(1280, 720))
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## Where the whole page shows there is nothing to swipe: a finger that wanders
## while it is down still taps, as on any button (it was lost after 8 px).
func _check_wandering_tap() -> void:
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	for size: Vector2i in [Vector2i(402, 679), Vector2i(844, 390)]:
		await _resize(size)
		for way: Vector2 in [Vector2(0.0, 12.0), Vector2(2.0, -16.0)]:
			await _navigate(&"title")
			await _frames(6)
			var where: String = "%dx%d" % [size.x, size.y]
			var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
			_check(not FingerScroll.can_move(scroll), "%s: the title shows whole, its page has nothing to scroll" % where)
			var at: Vector2 = (_find("SettingsButton") as Control).get_global_rect().get_center() - way * 0.5
			Finger.swipe(root, at, at + way, 4)
			await _frames(6)
			_check(_main.get(&"current_screen_id") == &"settings", "%s: a tap whose finger wanders by %s opens Settings (%s)" % [where, way, _main.get(&"current_screen_id")])


## A second finger on the screen: the web engine then gives the first one's
## next step as the distance between the two. The list follows the finger's
## own way.
func _check_second_finger() -> void:
	await _resize(Vector2i(402, 679))
	await _navigate(&"level_select", {"level_number": 1})
	await create_timer(0.15).timeout
	await _frames(8)
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	scroll.scroll_vertical = 0
	await _frames(2)
	var at: Vector2 = scroll.get_global_rect().get_center()
	Finger.press(root, at, true)
	Finger.move(root, at, at - Vector2(0.0, 20.0))
	Finger.move(root, at - Vector2(0.0, 20.0), at - Vector2(0.0, 40.0))
	var before: int = scroll.scroll_vertical
	# The step from 40 to 50 px, told as if it came from the other finger.
	Finger.move(root, at + Vector2(60.0, 120.0), at - Vector2(0.0, 50.0))
	await _frames(1)
	_check(before > 0 and absi(scroll.scroll_vertical - before - 10) <= 1, "402x679: with a second finger down the list goes on by the first one's 10 px (%d)" % (scroll.scroll_vertical - before))
	Finger.press(root, at - Vector2(0.0, 50.0), false)
	await _frames(2)


## Large type sideways, the play data question answered: the page stands where
## its scroll bar says, so the first swipe does not make it jump.
func _check_title_after_question() -> void:
	await _resize(Vector2i(752, 290))
	await _set_setting(&"font_scale", &"font_scale", 2.0)
	for asked: bool in [false, true]:
		await _navigate(&"title")
		await _frames(6)
		if asked:
			# The answer is stored only while its count goes up, and it is the
			# stored setting that makes the title arrange itself anew. The page
			# stands at its top, so the focus that goes back to Play when the
			# finger lifts scrolls it in the same moment (as on a phone).
			_settings.set(&"play_data_not_now", 0)
			(_screen() as Control).call(&"show_consent")
			(_find("Scroll") as ScrollContainer).scroll_vertical = 0
			await _frames(8)
			var answer: Vector2 = (_find("NotNowButton") as Control).get_global_rect().get_center()
			Finger.press(root, answer, true)
			await _frames(4)
			Finger.press(root, answer, false)
		await _frames(20)
		_check((_screen() as Control).call(&"consent_dialog") == null, "752x290 font 2.0: the question is answered (%s)" % asked)
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		var frame: Control = (_screen() as Control).get(&"_frame") as Control
		var least: float = maxf(scroll.size.y, frame.get_combined_minimum_size().y)
		_check(absf(frame.size.y - least) <= 1.0, "752x290 font 2.0, question %s: the page is as high as its parts need, %.0f of %.0f" % ["answered" if asked else "not asked", frame.size.y, least])
		var play: Control = _find("PlayButton") as Control
		var stood: float = play.get_global_rect().position.y + float(scroll.scroll_vertical)
		scroll.scroll_vertical += 20
		await _frames(3)
		var gap: float = stood - play.get_global_rect().position.y - float(scroll.scroll_vertical)
		_check(absf(gap) <= 1.0, "752x290 font 2.0, question %s: 20 px of scrolling move Play by 20 px, not %.0f" % ["answered" if asked else "not asked", 20.0 + gap])


## A press on a card that is cut off at the list's edge moves the focus there
## and not the list, which would jump under the finger; the tap opens its
## level. The focus alone (a key, a screen reader) brings such a card in view.
func _check_press_moves_nothing(where: String) -> void:
	for n: int in range(1, LEVELS + 1):
		_save.call(&"record_result", n, 200, 2)
	await _navigate(&"title")
	await _navigate(&"level_select", {"level_number": 1})
	await create_timer(0.15).timeout
	await _frames(8)
	var screen: Control = _screen() as Control
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var see: Rect2 = scroll.get_global_rect()
	var cut: Control = null
	for start: int in range(0, 120, 8):
		scroll.scroll_vertical = start
		await _frames(2)
		for n: int in range(1, LEVELS + 1):
			var card: Control = screen.call(&"card_for", n) as Control
			var part: float = see.end.y - card.get_global_rect().position.y
			if part > 20.0 and card.get_global_rect().end.y > see.end.y + 8.0:
				cut = card
		if cut != null:
			break
	_check(cut != null, "%s: a card is cut off at the list's lower edge" % where)
	if cut == null:
		return
	var was: int = scroll.scroll_vertical
	var others: Control = root.gui_get_focus_owner()
	cut.grab_focus()
	await _frames(2)
	_check(scroll.scroll_vertical > was, "%s: the focus alone brings it in view (%d, %d)" % [where, was, scroll.scroll_vertical])
	if others != null:
		others.grab_focus()
	scroll.scroll_vertical = was
	await _frames(2)
	var at: Vector2 = cut.get_global_rect().intersection(see).get_center()
	Finger.press(root, at, true)
	await _frames(3)
	_check(root.gui_get_focus_owner() == cut and scroll.scroll_vertical == was, "%s: a finger that lands on it moves the focus, not the list (%d, %d)" % [where, was, scroll.scroll_vertical])
	Finger.press(root, at, false)
	await _frames(6)
	_check(_main.get(&"current_screen_id") == &"game", "%s: and the tap opens its level (%s)" % [where, _main.get(&"current_screen_id")])


## A touch stops a list that glides on after a swipe, as on every phone: it
## opens no level. A tap on the list at rest does.
func _check_glide_stopped(where: String) -> void:
	for n: int in range(1, LEVELS + 1):
		_save.call(&"record_result", n, 200, 2)
	await _navigate(&"level_select", {"level_number": 1})
	# Past the moment in which the list still brings its focused card in view
	# (_reveal_on_entry(), its last time on a clock).
	await create_timer(0.15).timeout
	await _frames(8)
	var screen: Control = _screen() as Control
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	scroll.scroll_vertical = 0
	await _frames(2)
	var see: Rect2 = scroll.get_global_rect()
	var middle: Vector2 = Vector2(see.position.x + see.size.x * 0.25, see.get_center().y)
	var far: float = minf(110.0, see.size.y * 0.4)
	await Finger.flick(root, middle + Vector2(0.0, far * 0.5), middle - Vector2(0.0, far * 0.5))
	await _frames(2)
	var first: int = scroll.scroll_vertical
	await _frames(2)
	_check(scroll.scroll_vertical > first, "%s: after a flick the list glides on (%d, %d)" % [where, first, scroll.scroll_vertical])
	# On a card, wherever the glide has brought one.
	var on: Vector2 = Vector2.ZERO
	for n: int in range(1, LEVELS + 1):
		var card: Rect2 = (screen.call(&"card_for", n) as Control).get_global_rect()
		if card.has_point(middle) or (on == Vector2.ZERO and see.encloses(card)):
			on = middle if card.has_point(middle) else card.get_center()
	Finger.tap(root, on)
	await _frames(4)
	_check(_screen() == screen, "%s: a touch that stops it opens no level (%s)" % [where, _main.get(&"current_screen_id")])
	if _screen() != screen:
		return
	var rest: int = scroll.scroll_vertical
	await _frames(6)
	_check(scroll.scroll_vertical == rest, "%s: and the list stands still (%d, %d)" % [where, rest, scroll.scroll_vertical])
	# A glide that ends by itself, and a finger that lands just after.
	await Finger.rest(root)
	await Finger.flick(root, middle + Vector2(0.0, far * 0.5), middle - Vector2(0.0, far * 0.5))
	var guard: int = 0
	var glide: RefCounted = scroll.get_meta(FingerScroll.META_GLIDE)
	while bool(glide.get("_moving")) and guard < 4000:
		guard += 1
		await process_frame
	for n: int in range(1, LEVELS + 1):
		var card: Rect2 = (screen.call(&"card_for", n) as Control).get_global_rect()
		if see.encloses(card):
			on = card.get_center()
	Finger.tap(root, on)
	await _frames(4)
	_check(_screen() == screen, "%s: a touch right after the glide's end opens no level either (%s)" % [where, _main.get(&"current_screen_id")])
	if _screen() != screen:
		return
	await Finger.rest(root)
	for n: int in range(1, LEVELS + 1):
		var card: Rect2 = (screen.call(&"card_for", n) as Control).get_global_rect()
		if see.encloses(card):
			on = card.get_center()
	Finger.tap(root, on)
	await _frames(6)
	_check(_main.get(&"current_screen_id") == &"game", "%s: the next tap opens its level (%s)" % [where, _main.get(&"current_screen_id")])


## The controls under `node` that keep a press to themselves.
func _stopping(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is Control and (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP and not child is Slider:
			out.append(String(child.name))
		_stopping(child, out)


## Resizes the window; Main keeps the layout form (and reopens the screen
## when it flips).
func _resize(frame: Vector2i) -> void:
	root.size = frame
	await _frames(4)


## The title upright (see the header).
func _test_title_portrait() -> void:
	_section("title portrait")
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _navigate(&"title")
	await _resize(PORTRAIT_FRAMES[0])
	_check(UiStyle.portrait_form(), "a 390x664 window is the portrait form")
	await _frames(2)
	var play: Control = _find("PlayButton") as Control
	_check(play != null and play.has_focus(), "after the flip the title has the focus on Play")
	for frame: Vector2i in PORTRAIT_FRAMES:
		await _resize(frame)
		var view: Rect2 = root.get_visible_rect()
		for hc: bool in [false, true]:
			for scale: float in [0.8, 1.0, 2.0]:
				_settings.set(&"high_contrast_mode", hc)
				_settings.set(&"font_scale", scale)
				_settings.emit_signal(&"setting_changed", &"high_contrast_mode", hc)
				_settings.emit_signal(&"setting_changed", &"font_scale", scale)
				await _frames(2)
				await _navigate(&"title")
				await _frames(2)
				var where: String = "portrait %dx%d (view %dx%d) font %.1f%s" % [frame.x, frame.y, int(view.size.x), int(view.size.y), scale, " high contrast" if hc else ""]
				_check(UiStyle.portrait_form(), "%s: the portrait form" % where)
				_check_title_portrait(where, view, scale)
				await _check_bar_portrait(where, view, scale)
				if not hc and scale != 0.8:
					await _check_note_portrait(where, view, scale)
				await _check_consent_portrait(where, view, scale, frame == Vector2i(360, 560) and scale == 2.0)
				for mode: StringName in [&"age", &"terms"]:
					await _check_card_portrait(where, view, mode, mode == &"terms" and scale == 2.0)
	# The question in every other language at font scale 2.0: a longer
	# translation leaves the body less room, and the panel still keeps the
	# window - 32 width (spec 15.25) and stays inside the window.
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 2.0)
	for language: StringName in I18n.LANGUAGES:
		if language == &"en":
			continue
		_settings.call(&"set_language", language)
		await _frames(4)
		for frame: Vector2i in [PORTRAIT_FRAMES[1], PORTRAIT_FRAMES[0]]:
			await _resize(frame)
			await _navigate(&"title")
			await _frames(2)
			var view: Rect2 = root.get_visible_rect()
			await _check_consent_portrait("portrait %dx%d font 2.0 %s" % [frame.x, frame.y, language], view, 2.0, false)
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	# Focus after a flip while the play data question is open.
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _resize(Vector2i(1280, 720))
	_check(not UiStyle.portrait_form(), "a 1280x720 window is the landscape form again")
	await _navigate(&"title")
	var title: Node = _screen()
	title.call(&"show_consent")
	await _frames(2)
	await _resize(PORTRAIT_FRAMES[0])
	await _frames(2)
	var first: Control = _find("NotNowButton") as Control
	_check(first != null and first.has_focus(), "a flip with the play data question open keeps it, focus on its first button")
	var dialog: Node = _screen().call(&"consent_dialog") if _screen() != null else null
	if dialog != null:
		dialog.call(&"cancel")
	await _resize(Vector2i(1280, 720))
	_check(not UiStyle.portrait_form(), "back to landscape at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## The title's own portrait rules at one size and font scale.
func _check_title_portrait(where: String, view: Rect2, scale: float) -> void:
	var screen: Control = _screen() as Control
	var menu: Control = _find("Menu") as Control
	var column: Control = _find("Column") as Control
	if screen == null or menu == null or column == null:
		_check(false, "%s: the title is open" % where)
		return
	var wanted: float = minf(360.0, column.size.x)
	_check(absf(menu.size.x - wanted) <= 0.5, "%s: the menu is min(360, column) wide (%.0f, column %.0f)" % [where, menu.size.x, column.size.x])
	_check(_buttons_fit(view), "%s: every button is on screen across and at least 44 px tall" % where)
	var measured: Array = [String(screen.get(&"fit_arrangement")), int(screen.get(&"fit_tier"))]
	var pinned: Array = STAGE_DROPPED.get(where, [])
	_check(pinned == measured, "%s: arrangement %s tier %d (STAGE_DROPPED %s)" % [where, measured[0], measured[1], str(pinned)])
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
	var overflow: float = (bar.max_value - bar.page) if bar != null else 999.0
	var wide: PackedStringArray = PackedStringArray()
	var outside: PackedStringArray = PackedStringArray()
	var small: PackedStringArray = PackedStringArray()
	for node: Node in screen.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or control is ScrollBar:
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < view.position.x - 0.5 or rect.end.x > view.end.x + 0.5:
			wide.append(String(control.name))
		elif scale <= 1.0 and not view.grow(0.5).encloses(rect):
			outside.append(String(control.name))
		if control is Label and not (control as Label).text.is_empty() and control.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
			small.append(String(control.name))
	_check(wide.is_empty(), "%s: nothing sticks out at the side %s" % [where, str(wide)])
	_check(small.is_empty(), "%s: no text under %d px %s" % [where, UiStyle.MIN_TEXT_PX, str(small)])
	if scale <= 1.0:
		_check(overflow <= 0.5, "%s: the title fits without scrolling (overflow %.0f px, tier %d)" % [where, overflow, int(screen.get(&"fit_tier"))])
		_check(outside.is_empty(), "%s: every control is inside the window %s" % [where, str(outside)])


## The language bar upright: open and folded inside the window, its flags
## at least 44 px, the menu above it while the title does not scroll.
func _check_bar_portrait(where: String, view: Rect2, scale: float) -> void:
	var screen: Control = _screen() as Control
	var picker: Control = screen.get(&"language_picker") as Control
	for open: bool in [true, false]:
		if open:
			picker.call(&"open_row", false)
		else:
			picker.call(&"collapse", false)
		await _frames(2)
		var state: String = "%s, bar %s" % [where, "open" if open else "folded"]
		var rect: Rect2 = picker.get_global_rect()
		_check(view.grow(0.5).encloses(rect), "%s: the bar is inside the window (%s)" % [state, str(rect)])
		var small: PackedStringArray = PackedStringArray()
		for node: Node in picker.find_children("*", "Button", true, false):
			var button: Button = node as Button
			if button.is_visible_in_tree() and (button.size.x < UiStyle.SIZE_TARGET - 0.5 or button.size.y < UiStyle.SIZE_TARGET - 0.5):
				small.append("%s %s" % [button.name, str(button.size)])
		_check(small.is_empty(), "%s: every flag is at least 44 x 44 %s" % [state, str(small)])
		if scale <= 1.0:
			var lowest: float = -INF
			for name: String in ["PlayButton", "LevelSelectButton", "SettingsButton", "QuitButton"]:
				var button: Control = _find(name) as Control
				if button != null and button.is_visible_in_tree():
					lowest = maxf(lowest, button.get_global_rect().end.y)
			_check(lowest <= rect.position.y + 0.5, "%s: the menu ends above the bar (%.0f <= %.0f)" % [state, lowest, rect.position.y])


## The iPhone browser note upright: Dismiss under its text, inside the
## window, above the bar and clear of the menu; or not there at all.
func _check_note_portrait(where: String, view: Rect2, scale: float) -> void:
	var screen: Control = _screen() as Control
	screen.call(&"show_browser_note", screen.call(&"browser_note", PHONE_AGENT))
	await _frames(3)
	var note: Control = _find("BrowserNote") as Control
	# The text, or upright the scroll it sits in when it is too tall.
	var text: Control = _find("NoteScroll") as Control
	if text == null:
		text = _find("NoteLabel") as Control
	var dismiss: Control = _find("DismissNoteButton") as Control
	var picker: Control = screen.get(&"language_picker") as Control
	var panel: Control = _find("Menu") as Control
	if note == null or text == null or dismiss == null:
		_check(false, "%s: the browser note is there" % where)
		return
	if not note.is_visible_in_tree():
		# It gives way to the menu (THE NOTE in title_screen.gd), upright only
		# where the text is larger; _test_note() measures that everywhere.
		_check(scale > 1.0, "%s: the browser note stays away only where the text is larger" % where)
		return
	var note_rect: Rect2 = note.get_global_rect()
	_check(dismiss.get_global_rect().position.y >= text.get_global_rect().end.y - 0.5, "%s: the note's Dismiss button is under its text" % where)
	_check(view.grow(0.5).encloses(note_rect), "%s: the note is inside the window (%s)" % [where, str(note_rect)])
	_check(dismiss.size.y >= UiStyle.SIZE_TARGET - 0.5 and dismiss.size.x >= UiStyle.SIZE_TARGET - 0.5, "%s: Dismiss is at least 44 px" % where)
	var dismiss_button: Button = dismiss as Button
	var font: Font = dismiss_button.get_theme_font(&"font")
	var font_px: int = dismiss_button.get_theme_font_size(&"font_size")
	var text_width: float = font.get_string_size(dismiss_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x
	var one_line: float = font.get_height(font_px)
	var box: StyleBox = dismiss_button.get_theme_stylebox(&"normal")
	var pad: Vector2 = box.get_minimum_size() if box != null else Vector2.ZERO
	_check(dismiss.size.x >= ceilf(text_width) + pad.x - 0.5, "%s: Dismiss is as wide as its one-line text (%.0f >= %.0f)" % [where, dismiss.size.x, ceilf(text_width) + pad.x])
	_check(dismiss.size.y <= maxf(UiStyle.SIZE_BUTTON, ceilf(one_line) + pad.y) + 0.5, "%s: Dismiss is one line high (%.0f)" % [where, dismiss.size.y])
	_check(note_rect.size.y <= view.size.y * 0.45 + 0.5, "%s: the note is at most 45%% of the window high (%.0f)" % [where, note_rect.size.y])
	_check(note_rect.end.y <= picker.get_global_rect().position.y + 0.5, "%s: the note is above the language bar" % where)
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	var bar: VScrollBar = scroll.get_v_scroll_bar() if scroll != null else null
	var scrolls: bool = bar != null and bar.max_value - bar.page > 0.5
	if not scrolls:
		_check(panel.get_global_rect().end.y <= note_rect.position.y + 0.5, "%s: the menu ends above the note (%.0f <= %.0f)" % [where, panel.get_global_rect().end.y, note_rect.position.y])
	else:
		var margin: int = (_find("Frame") as Control).get_theme_constant(&"margin_bottom")
		_check(float(margin) >= view.end.y - note_rect.position.y - 0.5, "%s: scrolled to its end, the menu clears the note (margin %d)" % [where, margin])
	screen.call(&"show_browser_note", "")
	await _frames(2)


## The play data question upright (see the header).
func _check_consent_portrait(where: String, view: Rect2, _scale: float, must_scroll: bool) -> void:
	var screen: Control = _screen() as Control
	var dialog: Control = screen.call(&"show_consent") as Control
	await _frames(3)
	var panel: Control = dialog.find_child("ConsentPanel", true, false) as Control
	var body: ScrollContainer = dialog.find_child("Body", true, false) as ScrollContainer
	_check(body != null, "%s: the question's body is a ScrollContainer named Body" % where)
	if panel == null or body == null:
		dialog.call(&"cancel")
		await _frames(2)
		return
	var rect: Rect2 = panel.get_global_rect()
	_check(rect.size.x <= view.size.x - 32.0 + 0.5, "%s: the question is at most the window - 32 wide (%.0f)" % [where, rect.size.x])
	_check(view.grow(0.5).encloses(rect), "%s: the question is inside the window (%s)" % [where, str(rect)])
	var off: PackedStringArray = PackedStringArray()
	for name: String in ["ConsentTitle", "NotNowButton", "CountsOnlyButton", "ShareResultsButton", "ShareDetailedButton"]:
		var part: Control = dialog.find_child(name, true, false) as Control
		if part == null or not view.grow(0.5).encloses(part.get_global_rect()) or not rect.grow(0.5).encloses(part.get_global_rect()):
			off.append(name)
		elif part is Button and part.size.y < UiStyle.SIZE_TARGET - 0.5:
			off.append("%s %.0f tall" % [name, part.size.y])
	_check(off.is_empty(), "%s: the title and the four buttons are on screen %s" % [where, str(off)])
	_check_card_look(where, dialog, view, bool(_settings.get(&"high_contrast_mode")))
	var text: Control = body.get_child(0) as Control
	var need: float = text.get_combined_minimum_size().y if text != null else 0.0
	var wide: bool = text != null and text.get_combined_minimum_size().x > body.size.x + 0.5
	_check(not wide, "%s: the body never scrolls sideways" % where)
	var overflows: bool = need > body.size.y + 0.5
	if must_scroll:
		_check(overflows, "%s: the body scrolls (%.0f in %.0f)" % [where, need, body.size.y])
	var takes_focus: bool = body.focus_mode != Control.FOCUS_NONE
	_check(takes_focus == overflows, "%s: Body takes the focus exactly when it scrolls (%s, %s)" % [where, str(takes_focus), str(overflows)])
	if overflows:
		_check(body.draw_focus_border, "%s: a focused Body draws a focus ring" % where)
		await _check_body_keys(where, dialog, body)
	dialog.call(&"cancel")
	await _frames(2)


## The age card or the terms card (spec 15.28, 4.4) upright: at most the
## window - 32 wide and inside it, the title and the buttons on screen and
## 44 px tall, Body a focus stop exactly when it scrolls (`must_scroll`:
## the terms card at font scale 2.0, the whole Detailed text) and then
## driven by keys. The card is closed by its cancel(), which stores nothing
## but the age "No" / terms seen in the scratch settings; they are put back.
func _check_card_portrait(where: String, view: Rect2, mode: StringName, must_scroll: bool) -> void:
	var at: String = "%s %s card" % [where, mode]
	var screen: Control = _screen() as Control
	var dialog: Control = screen.call(&"show_consent", mode) as Control
	await _frames(3)
	var panel: Control = dialog.find_child("ConsentPanel", true, false) as Control
	var body: ScrollContainer = dialog.find_child("Body", true, false) as ScrollContainer
	var rect: Rect2 = panel.get_global_rect()
	_check(rect.size.x <= view.size.x - 32.0 + 0.5 and view.grow(0.5).encloses(rect), "%s: at most the window - 32 wide and inside it (%s)" % [at, str(rect)])
	var off: PackedStringArray = PackedStringArray()
	var parts: Array = [dialog.find_child("ConsentTitle", true, false)]
	parts.append_array(dialog.get(&"buttons"))
	for part: Control in parts:
		if not view.grow(0.5).encloses(part.get_global_rect()) or not rect.grow(0.5).encloses(part.get_global_rect()):
			off.append(part.name)
		elif part is Button and part.size.y < UiStyle.SIZE_TARGET - 0.5:
			off.append("%s %.0f tall" % [part.name, part.size.y])
	_check(off.is_empty(), "%s: the title and the buttons are on screen %s" % [at, str(off)])
	_check_card_look(at, dialog, view, bool(_settings.get(&"high_contrast_mode")))
	var overflows: bool = false
	if body.visible:
		var text: Control = body.get_child(0) as Control
		overflows = text.get_combined_minimum_size().y > body.size.y + 0.5
		_check(text.get_combined_minimum_size().x <= body.size.x + 0.5, "%s: the body never scrolls sideways" % at)
	if must_scroll:
		_check(overflows, "%s: the body scrolls" % at)
	_check((body.focus_mode != Control.FOCUS_NONE) == overflows, "%s: Body takes the focus exactly when it scrolls" % at)
	if overflows:
		await _check_body_keys(at, dialog, body)
	dialog.call(&"cancel")
	await _frames(2)
	_settings.set(&"play_data_age_ok", -1)
	_settings.set(&"play_data_terms_seen", 0)


## A Body that scrolls, by keyboard: reached before the first button,
## scrolled by keys, left at its ends.
func _check_body_keys(where: String, dialog: Control, body: ScrollContainer) -> void:
	var buttons: Array = dialog.get(&"buttons")
	var first: Button = buttons[0] as Button
	var last: Button = buttons[buttons.size() - 1] as Button
	var bar: VScrollBar = body.get_v_scroll_bar()
	var end: int = int(bar.max_value - bar.page)
	# Every card starts on its first button, the one that shares the least
	# (Not now on the choices card, spec 15.37; No on the age card; Keep
	# what I share now on the terms card).
	_check(first.has_focus() and first.name in [&"NotNowButton", &"AgeNoButton", &"KeepButton"], "%s: the focus starts on the first button, the least data (%s)" % [where, first.name])
	_key(KEY_TAB, true)
	await _frames(1)
	_check(body.has_focus(), "%s: Shift+Tab from the first button reaches Body" % where)
	_key(KEY_TAB)
	await _frames(1)
	_check(first.has_focus(), "%s: Tab from Body reaches the first button" % where)
	_key(KEY_UP)
	await _frames(1)
	_check(body.has_focus() and body.scroll_vertical == 0, "%s: Up from the first button reaches Body at its top" % where)
	_key(KEY_DOWN)
	await _frames(1)
	var after_down: int = body.scroll_vertical
	_check(body.has_focus() and after_down > 0, "%s: Down scrolls a focused Body (%d)" % [where, after_down])
	_key(KEY_PAGEDOWN)
	await _frames(1)
	# A Body only a line or so short is at its end after one Down already.
	_check(body.has_focus() and (body.scroll_vertical > after_down or after_down == end), "%s: Page Down scrolls further (%d of %d)" % [where, body.scroll_vertical, end])
	_key(KEY_UP)
	await _frames(1)
	_check(body.has_focus() and body.scroll_vertical < end, "%s: Up scrolls back" % where)
	_key(KEY_END)
	await _frames(1)
	_check(body.has_focus() and body.scroll_vertical == end, "%s: End scrolls to the end (%d of %d)" % [where, body.scroll_vertical, end])
	_key(KEY_DOWN)
	await _frames(1)
	_check(first.has_focus(), "%s: Down at Body's end moves to the first button" % where)
	_key(KEY_UP)
	await _frames(1)
	_key(KEY_HOME)
	await _frames(1)
	_check(body.has_focus() and body.scroll_vertical == 0, "%s: Home scrolls to the top" % where)
	_key(KEY_TAB, true)
	await _frames(1)
	_check(last.has_focus(), "%s: Shift+Tab from Body closes the ring at the last button" % where)
	_key(KEY_TAB)
	await _frames(1)
	_check(body.has_focus(), "%s: Tab from the last button reaches Body" % where)
	first.grab_focus()
	await _frames(1)


## Level select upright (see the header).
func _test_progress_words() -> void:
	_section("level select: a level that was tried")
	# 2 is a level whose stars count pieces, 39 a score level; both are open
	# with no star here. A miss counts an attempt; a restart out of a try that
	# is lost counts a fail alone (GameBoard._restart_by_player()).
	for case: Array in [[2, "attempts_2", &"note_attempt"], [39, "fails_39", &"note_fail"]]:
		var n: int = case[0]
		_save.call(&"set_value", "progress", case[1], 0)
		await _navigate(&"level_select", {"level_number": n})
		_check_progress_words(n, "Not played yet.", "never finished")
		_save.call(case[2], n)
		await _navigate(&"level_select", {"level_number": n})
		_check_progress_words(n, "Not won yet.", "finished once, not won")
		_save.call(&"set_value", "progress", case[1], 0)
	# A won level says neither. 1 counts pieces, so it has no best score to
	# say; 11 is a score level (both won in _test_level_select()).
	for case: Array in [[1, "Press to play.", "2 of 3 stars."], [11, "Best score 410. Press to play.", "1 of 3 stars. Best score 410."]]:
		var n: int = case[0]
		await _navigate(&"level_select", {"level_number": n})
		var card: Button = _find("Level_%02d" % n) as Button
		var line: Label = _find("DetailLabel") as Label
		_check(card != null and card.accessibility_description == case[1], "level %d, won: its card says '%s'" % [n, card.accessibility_description if card != null else "missing"])
		_check(line != null and line.text.ends_with(case[2]), "level %d, won: and the line at the bottom ('%s')" % [n, line.text if line != null else "missing"])


func _check_progress_words(n: int, words: String, what: String) -> void:
	var card: Button = _find("Level_%02d" % n) as Button
	var line: Label = _find("DetailLabel") as Label
	var said: String = card.accessibility_description if card != null else "missing"
	_check(said == words + " Press to play.", "level %d, %s: its card says '%s'" % [n, what, said])
	_check(card != null and card.tooltip_text.contains(words), "level %d, %s: so does its tooltip" % [n, what])
	_check(line != null and line.text.ends_with(words), "level %d, %s: and the line at the bottom ('%s')" % [n, what, line.text if line != null else "missing"])


func _test_level_select_portrait() -> void:
	_section("level select portrait")
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _navigate(&"level_select")
	await _resize(PORTRAIT_FRAMES[0])
	await _frames(2)
	_check(UiStyle.portrait_form(), "a 390x664 window is the portrait form")
	var after_flip: Control = root.gui_get_focus_owner()
	_check(after_flip != null and String(after_flip.name).begins_with("Level_"), "after the flip the level select has the focus on a card (%s)" % after_flip)
	for frame: Vector2i in PORTRAIT_FRAMES:
		await _resize(frame)
		await _navigate(&"level_select")
		await _frames(2)
		var view: Rect2 = root.get_visible_rect()
		var where: String = "level select portrait %dx%d (view %dx%d)" % [frame.x, frame.y, int(view.size.x), int(view.size.y)]
		_check_select_portrait(where, view, frame == PORTRAIT_FRAMES[0])
		await _check_select_entry(_screen(), where, _highest_open(_screen()))
	# Font scale 2.0 at 360x560: the titles wrap, nothing sticks out.
	await _resize(PORTRAIT_FRAMES[1])
	await _set_setting(&"font_scale", &"font_scale", 2.0)
	await _navigate(&"level_select")
	await _frames(2)
	_check_select_portrait("level select portrait 360x560 font 2.0", root.get_visible_rect(), false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _resize(PORTRAIT_FRAMES[0])
	await _navigate(&"level_select")
	await _frames(2)
	await _check_portrait_walk("390x664")
	# Hebrew: the rows are mirrored, so Left and Right swap.
	_settings.call(&"set_language", &"he")
	await _frames(4)
	await _navigate(&"level_select")
	await _frames(2)
	var screen: Node = _screen()
	var one: Control = screen.call(&"card_for", 1) if screen != null else null
	var two: Control = screen.call(&"card_for", 2) if screen != null else null
	_check(one != null and two != null and one.get_global_rect().position.x > two.get_global_rect().position.x, "Hebrew: level 1 is drawn right of level 2")
	await _check_portrait_walk("390x664 Hebrew")
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	await _resize(Vector2i(1280, 720))
	_check(not UiStyle.portrait_form(), "back to landscape at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"level_select")
	await _frames(2)
	screen = _screen()
	var grid: GridContainer = _find("Levels") as GridContainer
	_check(grid != null and grid.columns == 5, "landscape: five columns again (%d)" % (grid.columns if grid != null else -1))
	await _check_walk(screen, 1, KEY_DOWN, 6, "landscape again: Down from level 1 reaches level 6")
	await _check_walk(screen, 1, KEY_UP, 0, "landscape again: Up from level 1 reaches Back")
	await _navigate(&"title")


## Upright, at every text size and with every level won, the list shows one
## whole card row (ONE FULL ROW in level_select.gd), and Back and the readout
## stay on the screen. Before 2026-12-24 the list was 0 px high at 320x460 and
## 375x553 with text size 2.0.
func _test_select_row_upright() -> void:
	_section("level select upright: one full row")
	_settings.set(&"high_contrast_mode", false)
	for n: int in range(1, LEVELS + 1):
		_save.call(&"record_result", n, 12340, 3)
	SidewaysMenus.begin_touch()
	for language: StringName in [&"en", &"ru", &"he"]:
		if StringName(_settings.get(&"language")) != language:
			_settings.call(&"set_language", language)
			await _frames(4)
		for frame: Vector2i in [Vector2i(320, 460), Vector2i(360, 560), Vector2i(375, 553), Vector2i(402, 679)]:
			await _resize(frame)
			for scale: float in [1.0, 1.5, 2.0]:
				await _set_setting(&"font_scale", &"font_scale", scale)
				await _navigate(&"level_select")
				await _frames(12)
				var select: Control = _screen() as Control
				var view: Rect2 = root.get_visible_rect()
				var where: String = "upright %dx%d font %.1f %s" % [frame.x, frame.y, scale, language]
				var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
				var rows: PackedStringArray = SidewaysMenus.row_problems(select, &"level_select")
				_check(rows.is_empty(), "%s: the list shows a full card row, %.0f px high, steps %s (%s)" % [where, scroll.size.y, str(select.call(&"side_steps")), "; ".join(rows)])
				if OS.get_cmdline_user_args().has("--row"):
					print("  %s: list %.0f px, card %.0f px, steps %s" % [where, scroll.size.y, (select.call(&"card_for", 1) as Control).size.y, str(select.call(&"side_steps"))])
				# The line under the list takes three lines at most, or it left the
				# list less room than itself (360 x 560 at text size 2.0).
				var line: Label = select.get(&"_detail_label") as Label
				_check(line.get_line_count() <= 3, "%s: the readout has %d line(s), 3 at most" % [where, line.get_line_count()])
				for part: String in ["BackButton", "Readout"]:
					var rect: Rect2 = (_find(part) as Control).get_global_rect()
					_check(view.grow(0.5).encloses(rect), "%s: %s is on the screen (%s)" % [where, part, rect])
	_settings.call(&"set_language", &"en")
	I18n.clear_cache()
	await _frames(4)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	SidewaysMenus.end_touch()
	await _resize(Vector2i(1280, 720))
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## On entry the level select has the focus on level `focus` (the highest
## open level) and shows that card whole with its focus ring inside the
## scrolled list (spec 15.40: the list scrolls in every form).
func _check_select_entry(screen: Node, where: String, focus: int) -> void:
	var card: Control = screen.call(&"card_for", focus) if screen != null else null
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	if card == null or scroll == null:
		_check(false, "%s: the level select has card %d and its list" % [where, focus])
		return
	await _frames(3)
	_check(root.gui_get_focus_owner() == card, "%s: on entry the focus is on level %d (%s)" % [where, focus, root.gui_get_focus_owner()])
	var ring: float = float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST + UiStyle.FOCUS_GAP)
	var shown: Rect2 = scroll.get_global_rect().grow(0.5)
	_check(shown.encloses(card.get_global_rect().grow(ring)), "%s: on entry level %d is in view with its ring (card %s, list %s)" % [where, focus, str(card.get_global_rect()), str(scroll.get_global_rect())])
	# In its world's first row the card brings the world's heading along,
	# where both fit the list.
	var grid: GridContainer = card.get_parent() as GridContainer
	var heading: Control = grid.get_parent().find_child("WorldHeader", false, false) as Control if grid != null else null
	if heading != null and card.get_index() < grid.columns and card.get_global_rect().end.y + ring - heading.get_global_rect().position.y <= scroll.size.y:
		_check(heading.get_global_rect().position.y >= scroll.get_global_rect().position.y - 0.5, "%s: on entry level %d's world heading is in view too" % [where, focus])


## Where the list opens (WHERE IT OPENS in level_select.gd): at 960x540 with
## large text the heading "World 1: Hum" was cut in half under the header,
## and at 568x270 a row of cards had lost its top edge.
func _test_select_top() -> void:
	_section("level select: the list opens at a whole line")
	for n: int in range(1, LEVELS + 1):
		_save.call(&"record_result", n, 12340, 3)
	for run: Array in [
		[Vector2i(960, 540), 1.0, false], [Vector2i(960, 540), 1.5, false], [Vector2i(960, 540), 2.0, false],
		[Vector2i(1280, 720), 0.8, false], [Vector2i(1280, 720), 1.0, false], [Vector2i(1280, 720), 2.0, false], [Vector2i(752, 290), 1.0, true],
		[Vector2i(568, 270), 1.0, true], [Vector2i(568, 270), 2.0, true], [Vector2i(667, 325), 1.0, true], [Vector2i(667, 325), 1.5, true],
		[Vector2i(390, 664), 1.0, true], [Vector2i(360, 560), 2.0, true],
	]:
		var frame: Vector2i = run[0]
		if run[2]:
			SidewaysMenus.begin_touch()
		else:
			SidewaysMenus.end_touch()
		await _resize(frame)
		for hc: bool in [false, true]:
			await _set_setting(&"high_contrast_mode", &"high_contrast_mode", hc)
			await _set_setting(&"font_scale", &"font_scale", run[1])
			for n: int in [1, 12, 27, 32, 40, 47, 55, 58, 60, 64]:
				await _navigate(&"level_select", {"level_number": n})
				await _frames(14)
				await create_timer(0.08).timeout
				var where: String = "%dx%d font %.1f%s" % [frame.x, frame.y, run[1], " high contrast" if hc else ""]
				await _check_select_entry(_screen(), where, n)
				_check_select_top(_screen(), "%s, opened for level %d" % [where, n])
	# After a turn of the phone too.
	SidewaysMenus.begin_touch()
	await _set_setting(&"high_contrast_mode", &"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _resize(Vector2i(390, 664))
	await _navigate(&"level_select", {"level_number": 12})
	await _resize(Vector2i(568, 270))
	await _frames(14)
	await create_timer(0.08).timeout
	_check_select_top(_screen(), "turned from 390x664 to 568x270")
	# What the player scrolls stays: a browser's bar moves nothing.
	await _resize(Vector2i(390, 664))
	await _navigate(&"level_select", {"level_number": 12})
	await _frames(14)
	await create_timer(0.08).timeout
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	scroll.scroll_vertical += 13
	var there: int = scroll.scroll_vertical
	await _resize(Vector2i(390, 700))
	await _frames(14)
	_check(scroll.scroll_vertical == there, "a list the player moved stays where it is (%d, %d)" % [there, scroll.scroll_vertical])
	SidewaysMenus.end_touch()
	await _resize(Vector2i(1280, 720))
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## No heading and no card is cut by the top edge of the list. (The room of the
## focus ring over a world's first row reaches BLANK px into the empty foot of
## its heading's line, where the two do not fit the list together.)
func _check_select_top(screen: Node, what: String) -> void:
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	const BLANK: float = 3.0
	var edge: float = scroll.get_global_rect().position.y
	var cut: PackedStringArray = PackedStringArray()
	var parts: Array[Node] = scroll.find_children("Level_*", "Button", true, false)
	parts.append_array(scroll.find_children("WorldTitle", "Label", true, false))
	parts.append_array(scroll.find_children("WorldStars", "Label", true, false))
	parts.append_array(scroll.find_children("ListHead", "Control", true, false))
	for node: Node in parts:
		var part: Control = node as Control
		var rect: Rect2 = part.get_global_rect()
		if part.is_visible_in_tree() and rect.position.y < edge - 0.5 and rect.end.y > edge + (BLANK if part is Label else 0.0) + 0.5:
			cut.append("%s by %.0f of %.0f px" % [(part as Label).text if part is Label else String(part.name), edge - rect.position.y, rect.size.y])
	_check(cut.is_empty(), "%s: the list's top is whole (scroll %d, steps %s) %s" % [what, scroll.scroll_vertical, screen.call(&"side_steps"), cut])


## The highest open level of the level select `screen` (its entry focus).
func _highest_open(screen: Node) -> int:
	for n: int in range(LEVELS, 0, -1):
		if int(screen.call(&"state_of", n)) == 0:
			return n
	return 1


## Every world has its own cards in order, in rows of at most five that
## line up from one world to the next (spec 15.40).
func _check_world_rows(screen: Node, where: String) -> void:
	var grids: Array[Node] = screen.find_children("Levels", "GridContainer", true, false)
	var problems: PackedStringArray = PackedStringArray()
	if grids.size() != WORLD_SIZES.size():
		problems.append("%d worlds" % grids.size())
	var first: int = 1
	var columns: Dictionary = {}
	for w: int in mini(grids.size(), WORLD_SIZES.size()):
		var grid: GridContainer = grids[w] as GridContainer
		columns[grid.columns] = true
		if grid.columns > 5:
			problems.append("world %d: %d columns" % [w + 1, grid.columns])
		var names: PackedStringArray = PackedStringArray()
		for child: Node in grid.get_children():
			names.append(String(child.name))
		var wanted: PackedStringArray = PackedStringArray()
		for n: int in range(first, first + WORLD_SIZES[w]):
			wanted.append("Level_%02d" % n)
		if names != wanted:
			problems.append("world %d holds %s" % [w + 1, ",".join(names)])
		first += WORLD_SIZES[w]
	if columns.size() != 1:
		problems.append("columns differ %s" % str(columns.keys()))
	_check(problems.is_empty(), "%s: each world holds its own levels in rows of at most five, one width %s" % [where, str(problems)])


## The level select's upright layout at one size (font scale 1.0).
func _check_select_portrait(where: String, view: Rect2, expect_two: bool) -> void:
	var screen: Node = _screen()
	var open: bool = screen != null and String(screen.name) == "LevelSelect"
	_check(open, "%s: the level select is open" % where)
	if not open:
		return
	var columns: PackedStringArray = PackedStringArray()
	var counts: Dictionary = {}
	for node: Node in screen.find_children("Levels", "GridContainer", true, false):
		var grid: GridContainer = node as GridContainer
		var sep: float = float(grid.get_theme_constant(&"h_separation"))
		var room: float = (grid.get_parent_control() as Control).size.x
		var card_min: float = screen.get(&"CARD_MIN_WIDTH")
		var fits: int = int(floorf((room + sep) / (card_min + sep)))
		var wanted: int = clampi(fits, 1, mini(grid.get_child_count(), 5))
		counts[grid.columns] = true
		if grid.columns != wanted or grid.size.x > room + 0.5:
			columns.append("%s: %d columns (fit %d), %.0f in %.0f" % [grid.get_parent().name, grid.columns, wanted, grid.size.x, room])
	_check(columns.is_empty(), "%s: each world has as many columns as fit %s" % [where, str(columns)])
	_check_world_rows(screen, where)
	if expect_two:
		_check(counts.keys() == [2], "%s: two card columns (%s)" % [where, str(counts.keys())])
	var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
	_check(scroll != null and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.get_h_scroll_bar().max_value <= scroll.size.x + 0.5,
		"%s: the list does not scroll across" % where)
	var outside: PackedStringArray = PackedStringArray()
	var short: PackedStringArray = PackedStringArray()
	for node: Node in screen.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or control is ScrollBar:
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < view.position.x - 0.5 or rect.end.x > view.end.x + 0.5:
			outside.append("%s %s" % [control.name, str(rect)])
		if String(control.name).begins_with("Level_") and rect.size.y < UiStyle.SIZE_TARGET - 0.5:
			short.append(String(control.name))
	_check(outside.is_empty(), "%s: nothing sticks out at the side %s" % [where, str(outside)])
	_check(short.is_empty(), "%s: every card is at least 44 px tall %s" % [where, str(short)])
	_check_card_words(screen, where)
	_check_card_rows(screen, where)


## The arrow keys walk the visual rows at 390x664 (two columns; world 1
## of 31: rows 1-2, 3-4, ..., 29-30, 31; world 2 of 13 from 32-33 to 42-43, 44). Left/Right
## are what is drawn there.
func _check_portrait_walk(where: String) -> void:
	var screen: Node = _screen()
	var rtl: bool = screen != null and (screen.call(&"card_for", 1) as Control).is_layout_rtl()
	var toward_two: Key = KEY_LEFT if rtl else KEY_RIGHT
	var toward_one: Key = KEY_RIGHT if rtl else KEY_LEFT
	await _check_walk(screen, 1, KEY_DOWN, 3, "%s: Down from level 1 reaches level 3" % where)
	await _check_walk(screen, 3, KEY_DOWN, 5, "%s: Down from level 3 reaches level 5" % where)
	await _check_walk(screen, 29, KEY_DOWN, 31, "%s: Down from level 29 reaches level 31" % where)
	await _check_walk(screen, 31, KEY_DOWN, 32, "%s: Down from the world's last row reaches level 32" % where)
	await _check_walk(screen, 43, KEY_DOWN, 44, "%s: Down from level 43 reaches level 44" % where)
	await _check_walk(screen, 32, KEY_UP, 31, "%s: Up from level 32 reaches level 31" % where)
	await _check_walk(screen, 3, KEY_UP, 1, "%s: Up from level 3 reaches level 1" % where)
	await _check_walk(screen, 4, KEY_UP, 2, "%s: Up from level 4 reaches level 2" % where)
	await _check_walk(screen, 1, KEY_UP, 0, "%s: Up from level 1 reaches Back" % where)
	await _check_walk(screen, 2, KEY_UP, 0, "%s: Up from level 2 reaches Back" % where)
	await _check_walk(screen, 1, toward_two, 2, "%s: toward level 2 from level 1 along the row" % where)
	await _check_walk(screen, 2, toward_one, 1, "%s: back to level 1 along the row" % where)
	await _check_walk(screen, 2, toward_two, 2, "%s: the row ends at level 2" % where)
	await _check_walk(screen, 3, toward_one, 3, "%s: the row starts at level 3" % where)
	await _check_walk(screen, LEVELS, KEY_DOWN, LEVELS, "%s: Down from level %d stays" % [where, LEVELS])


## Focus level `from`, press `keycode`, expect level `to` (0 = Back).
func _check_walk(screen: Node, from: int, keycode: Key, to: int, what: String) -> void:
	if screen == null:
		_check(false, what)
		return
	var start: Control = screen.call(&"card_for", from)
	var expected: Control = screen.call(&"card_for", to) if to > 0 else _find("BackButton") as Control
	start.grab_focus()
	await _frames(1)
	_key(keycode)
	await _frames(1)
	var now: Control = root.gui_get_focus_owner()
	_check(now == expected, "%s (%s)" % [what, now.name if now != null else "nothing"])


func _key(keycode: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)


## True when every visible Button of the screen lies across the view and is
## at least 44 px tall (cards in a scroll may be below the fold).
func _buttons_fit(view: Rect2) -> bool:
	var ok: bool = true
	for node: Node in _screen().find_children("*", "Button", true, false):
		var button: Button = node as Button
		if not button.is_visible_in_tree():
			continue
		var rect: Rect2 = button.get_global_rect()
		if rect.position.x < view.position.x - 0.5 or rect.end.x > view.end.x + 0.5 or rect.size.y < UiStyle.SIZE_TARGET - 0.5:
			ok = false
			print("        %s at %s" % [button.name, str(rect)])
	return ok


# ----------------------------------------------------------------------------
# Sideways phones (spec 15.35, amended 2026-12-03)
# ----------------------------------------------------------------------------

## The title, its play data question and level select on every sideways
## phone (see the header).
func _test_sideways() -> void:
	_section("sideways phones: title and level select")
	_settings.set(&"high_contrast_mode", false)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	SidewaysMenus.begin_touch()
	var runs: Array[Array] = []
	for frame: Vector2i in SidewaysMenus.SIZES:
		for scale: float in SidewaysMenus.SCALES:
			runs.append([frame, scale, &"en"])
	for language: StringName in [&"en", &"he"]:
		runs.append([SidewaysMenus.HEBREW_SIZE, 1.0, language])
		runs.append([SidewaysMenus.HEBREW_SIZE, 2.0, language])
	for run: Array in runs:
		var frame: Vector2i = run[0]
		var scale: float = run[1]
		var language: StringName = run[2]
		if StringName(_settings.get(&"language")) != language:
			_settings.call(&"set_language", language)
			await _frames(4)
		await _resize(frame)
		await _set_setting(&"font_scale", &"font_scale", scale)
		var view: Rect2 = root.get_visible_rect()
		var where: String = "sideways %dx%d (view %dx%d) font %.1f %s" % [frame.x, frame.y, int(view.size.x), int(view.size.y), scale, language]
		await _navigate(&"title")
		await _frames(4)
		var title: Control = _screen() as Control
		_check_sideways(where + " title", title, view, &"title", "title", scale, [_find("PlayButton") as Control])
		if title != null:
			var stage_key: String = "sideways %dx%d font %.1f" % [frame.x, frame.y, scale]
			var measured: Array = [String(title.get(&"fit_arrangement")), int(title.get(&"fit_tier"))]
			_check(STAGE_DROPPED.get(stage_key, []) == measured, "%s title: arrangement %s (STAGE_DROPPED %s)" % [where, str(measured), str(STAGE_DROPPED.get(stage_key, []))])
		var dialog: Control = title.call(&"show_consent") as Control if title != null else null
		await _frames(4)
		if dialog != null:
			var shown: Array[Control] = [dialog.find_child("ConsentTitle", true, false) as Control]
			for button: Button in dialog.get(&"buttons"):
				shown.append(button)
			_check_sideways(where + " play data question", title, view, &"title", "title_consent", scale, shown)
			var card: PackedStringArray = SidewaysMenus.consent_problems(dialog)
			_check(card.is_empty(), "%s play data question: two whole lines of its text show (%s)" % [where, "; ".join(card)])
			dialog.call(&"cancel")
			await _frames(2)
		await _navigate(&"level_select")
		await _frames(4)
		var select: Control = _screen() as Control
		_check_sideways(where + " level select", select, view, &"level_select", "level_select", scale,
			[_find("BackButton") as Control, _find("Readout") as Control])
		var rows: PackedStringArray = SidewaysMenus.row_problems(select, &"level_select")
		_check(rows.is_empty(), "%s level select: the world list shows a full card row (%s)" % [where, "; ".join(rows)])
		var cards: PackedStringArray = SidewaysMenus.card_problems(select)
		_check(cards.is_empty(), "%s level select: captions and names are whole (%s)" % [where, "; ".join(cards)])
		var scroll: ScrollContainer = _find("Scroll") as ScrollContainer
		_check(scroll != null and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "%s: the world list scrolls down only" % where)
		await _check_select_entry(select, where, _highest_open(select))
		_check_world_rows(select, where)
		var grid: GridContainer = _find("Levels") as GridContainer
		if scale == 1.0 and language == &"en" and frame != SidewaysMenus.SIZES[0]:
			_check(grid != null and grid.columns == 5, "%s: five cards a row (%d)" % [where, grid.columns if grid != null else -1])
		if scale == 1.0 and language == &"en" and frame == SidewaysMenus.HEBREW_SIZE:
			await _check_walk(select, 1, KEY_DOWN, 6, "%s: Down from level 1 reaches level 6" % where)
			await _check_walk(select, 1, KEY_UP, 0, "%s: Up from level 1 reaches Back" % where)
			# The keys showed the key hints (KeyHints): a touch phone again.
			SidewaysMenus.begin_touch()
	if StringName(_settings.get(&"language")) != &"en":
		_settings.call(&"set_language", &"en")
		I18n.clear_cache()
		await _frames(4)
	await _set_setting(&"font_scale", &"font_scale", 1.0)
	await _resize(Vector2i(1280, 720))
	SidewaysMenus.end_touch()
	_check(UiStyle.form() == UiStyle.FORM_LANDSCAPE, "back to landscape at 1280x720")
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	await _navigate(&"title")


## One sideways state through SidewaysMenus.problems().
func _check_sideways(where: String, screen: Control, view: Rect2, kind: StringName, shot: String, scale: float, must_show: Array[Control]) -> void:
	var window: Vector2i = root.size
	var problems: PackedStringArray = SidewaysMenus.problems(screen, view, kind, shot, scale, must_show, window, root.content_scale_size)
	_check(problems.is_empty(), "%s: fits the phone (%d problem(s))" % [where, problems.size()])
	for problem: String in problems.slice(0, 8):
		print("        %s" % problem)
