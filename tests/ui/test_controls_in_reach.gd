extends SceneTree
## Every control within reach (mobile audit design 2026-12-22, section E):
## all 64 levels, opened through main.tscn on a touch phone, in every window
## of SIZES at every font scale of FONTS, with and without the Notes toggle.
##
## Run:
##   $GODOT --headless --path . --script res://tests/ui/test_controls_in_reach.gd
##   IN PARTS (each with its own HOME, side by side; about a minute for four
##   windows; together they are the whole run):
##   ... -- --sizes 402x679,390x664
##   more options after --:
##   --fonts 1.0,2.0   only these font scales
##   --levels 5,45-50  only these levels
##   --lang ru         the game in that language only (default: English, then
##                     LANGUAGE_LEVELS in each of the six others)
##   --dump FILE       one JSON line per level, window, font scale and
##                     language: the cell, the arrangement, the plan's steps,
##                     the words under the round icons (corner_words,
##                     row_words: BoardLayout's WORDS_*) and the texts on
##                     screen (measuring; checks nothing more)
##
## Checked for every visible button and operator tile of the HUD (E1):
##   - whole inside the window
##   - at least 44 x 44 points
##   - not covered: no other button, no readout, no text and no cell of the
##     board meets it
##   - not inside anything that scrolls or clips
##   - the round buttons of one row have all their words or none (E5)
## and for what a player reads (E3, E4, E6), at every level's start:
##   - the help sentence is whole, on at least one line, inside the window
##     and never ends in "..."; at font scale 1.0 its box holds two lines
##     (the lines are counted as the Label draws them, get_visible_line_count())
##   - the level's name is whole
##   - every needed combo's name is written
##   - the gauge's three names are written wherever the gauge shows
##   - the count of pieces has its word
##   - no text of the HUD is under 12 px
##   - no readout is wider than the place it stands in, asks for more than it
##     was given or lies over another one
##   - the board lies whole inside the window, or its page scrolls (then
##     the case must be a PAGE_SCROLLS line)
## and that the layout remembers nothing: a font scale changed on the open
## board gives the plan of a board opened at that font scale.
## The words on the buttons are longer in most of the other six languages, so
## the levels of LANGUAGE_LEVELS (each kind of control row) are looked at in
## each of them as well, at font scale 1.0, by the same rules.
## One line is printed per window, font scale and rule; a failure names the
## levels and its first cases.
##
## Any engine or script error logged on the way fails the run. The player's
## files are not touched: SaveManager and SettingsManager point at scratch
## files. KeyHints.touch_override is put back to -1.
##
## Exit code = number of failed checks (99 = the run hung).

const KeyHints := preload("res://src/ui/key_hints.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_controls_in_reach_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_controls_in_reach_settings.cfg"
## Seconds a window may take before the run counts as hung.
const WATCHDOG_SEC: float = 150.0

## The windows (points): the page area of the phones of the audit, upright
## and held sideways, and the smallest ones.
const SIZES: Array[Vector2i] = [
	Vector2i(402, 679), Vector2i(390, 664), Vector2i(412, 795), Vector2i(360, 640),
	Vector2i(375, 553), Vector2i(320, 460),
	Vector2i(752, 290), Vector2i(863, 355), Vector2i(870, 350), Vector2i(740, 300),
	Vector2i(667, 325), Vector2i(568, 270),
]
const FONTS: Array[float] = [1.0, 1.5, 2.0]
## The levels looked at in the other languages: the first with each control
## (1: no Pulse, 11: waves, 14: Pulse, 29: Rewind), one of each number of
## tiles (32, 35, 47) and the fullest ones (55, 62, 64).
const LANGUAGE_LEVELS: Array[int] = [1, 11, 14, 29, 32, 35, 47, 55, 62, 64]

## The cases whose page may scroll ("size@font levels reason"): the board's
## least cell, the help sentence and one line of the header do not fit over
## the controls. The controls stay in place all the same (E1).
const PAGE_SCROLLS: PackedStringArray = [
]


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
var _done: bool = false
var _catcher: ErrorCatcher = null
var _errors_seen: int = 0
var _events: Node = null
var _settings: Node = null
var _saves: Node = null
var _main: Control = null
var _real_save_path: String = ""
var _real_settings_path: String = ""
var _sizes: Array[Vector2i] = []
var _fonts: Array[float] = []
var _levels: Array[int] = []
var _language: StringName = &"en"
## After English, LANGUAGE_LEVELS in the six other languages.
var _every_language: bool = true
var _dump: FileAccess = null
## Boards looked at, one per window, level, font scale and language, and how
## many there should be.
var _walked: int = 0
var _asked: int = 0
## rule -> {level: first case}, for the window and font scale being walked.
var _wrong: Dictionary = {}


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	_read_options()
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SEC * float(_sizes.size())).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	if _done:
		return
	print("  FAIL  the run did not finish within %d seconds a window" % int(WATCHDOG_SEC))
	KeyHints.touch_override = -1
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


## The options after "--" (see the header).
func _read_options() -> void:
	_sizes = SIZES.duplicate()
	_fonts = FONTS.duplicate()
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		_levels.append(n)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in args.size():
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--sizes":
				_sizes.clear()
				for word: String in value.split(",", false):
					var parts: PackedStringArray = word.split("x")
					_sizes.append(Vector2i(parts[0].to_int(), parts[1].to_int()))
			"--fonts":
				_fonts.clear()
				for word: String in value.split(",", false):
					_fonts.append(word.to_float())
			"--levels":
				_every_language = false
				_levels.clear()
				for word: String in value.split(",", false):
					var ends: PackedStringArray = word.split("-")
					for n: int in range(ends[0].to_int(), ends[ends.size() - 1].to_int() + 1):
						_levels.append(n)
			"--lang":
				_language = StringName(value)
				_every_language = false
			"--dump":
				_dump = FileAccess.open(value, FileAccess.WRITE)


func _run() -> void:
	_events = root.get_node("GameEvents")
	_settings = root.get_node("SettingsManager")
	_saves = root.get_node("SaveManager")
	_real_save_path = str(_saves.get(&"save_path"))
	_real_settings_path = str(_settings.get(&"settings_path"))
	_saves.set(&"save_path", SCRATCH_SAVE)
	_saves.call(&"load_from_disk")
	_saves.call(&"reset_progress")
	# A first visit opens the tutorial over the board (spec 15.40).
	_saves.call(&"mark_all_tutorials_seen")
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_language", _language)
	# No arrival, no pattern: nothing to wait for.
	_settings.call(&"set_reduced_motion", true)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	root.size = _sizes[0]
	await _frames(2)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Control
	root.add_child(_main)
	await _frames(4)
	for window: Vector2i in _sizes:
		await _test_window(window)
	if _every_language:
		_fonts = [1.0]
		_levels = LANGUAGE_LEVELS.duplicate()
		for language: StringName in I18n.LANGUAGES:
			if language == I18n.ENGLISH:
				continue
			_language = language
			_settings.call(&"set_language", _language)
			await _frames(3)
			for window: Vector2i in _sizes:
				await _test_window(window)
	_finish()


func _finish() -> void:
	_settings.call(&"set_language", I18n.ENGLISH)
	_settings.call(&"flush")
	_saves.call(&"reset_progress")
	_saves.call(&"flush")
	for path: String in [SCRATCH_SAVE, SCRATCH_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_saves.set(&"save_path", _real_save_path)
	_settings.set(&"settings_path", _real_settings_path)
	_saves.call(&"load_from_disk")
	_settings.call(&"load_from_disk")
	KeyHints.touch_override = -1
	_done = true
	# A script error stops a pass half way: it must not look like a pass.
	_check(_catcher.messages.size() == _errors_seen, "no engine errors after the last window %s" % str(_catcher.messages.slice(_errors_seen)))
	_check(_walked == _asked, "every board was looked at (%d of %d)" % [_walked, _asked])
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 98))


## Every level in `window`: opened at each font scale, looked at without and
## with the Notes toggle, and at the end taken back to the first font scale
## on the open board (the layout remembers nothing).
func _test_window(window: Vector2i) -> void:
	print("")
	print("--- %dx%d, %s ---" % [window.x, window.y, _language])
	_asked += _levels.size() * _fonts.size()
	_settings.call(&"set_font_scale", _fonts[0])
	root.size = window
	await _frames(3)
	var found: Dictionary = {}
	for font: float in _fonts:
		found[font] = {}
	for n: int in _levels:
		var fresh: Dictionary = {}
		var hud: Control = null
		for font: float in _fonts:
			_settings.call(&"set_font_scale", font)
			_events.emit_signal(&"navigate", &"game", {"level_number": n})
			await _frames(2)
			var board: Control = _main.get(&"current_screen") as Control
			var pacer: Node = board.get_node_or_null("WavePacer")
			if pacer != null:
				pacer.set_process(false)
			board.call(&"close_dialog")
			await _frames(3)
			hud = board.find_child("HUD", true, false) as Control
			_wrong = found[font]
			_look_at(board, hud, n, window, font, "")
			_read(board, hud, n, window, font)
			fresh[font] = _signature(hud)
			if _dump != null:
				_dump.store_line(JSON.stringify(_row(board, hud, n, window, font)))
			hud.call(&"set_mistakes_available", true, true)
			await _frames(2)
			_look_at(board, hud, n, window, font, " with Notes")
			hud.call(&"set_mistakes_available", false, true)
			_walked += 1
		if _fonts.size() > 1:
			_settings.call(&"set_font_scale", _fonts[0])
			await _frames(4)
			_wrong = found[_fonts[0]]
			var live: String = _signature(hud)
			if live != fresh[_fonts[0]]:
				_note(13, n, "opened %s, changed on the open board %s" % [fresh[_fonts[0]], live])
	for font: float in _fonts:
		_report(window, font, found[font])
	_checks += 1
	if _catcher.messages.size() > _errors_seen:
		_failures += 1
		print("  FAIL  no engine errors at %dx%d" % [window.x, window.y])
		for index: int in range(_errors_seen, _catcher.messages.size()):
			print("          %s" % _catcher.messages[index])
		_errors_seen = _catcher.messages.size()
	else:
		print("  ok    no engine errors at %dx%d" % [window.x, window.y])


## The rules in the order they are reported.
const RULES: Array[String] = [
	"every button and tile is whole inside the window",
	"every button and tile is at least 44 x 44",
	"no button or tile is covered by another part",
	"no button or tile is inside anything that scrolls",
	"the help sentence is whole and in the window",
	"the help sentence has room for two lines",
	"the level's name is whole",
	"every needed combo's name is written",
	"the gauge's three names are written",
	"the count of pieces has its word",
	"no text is under 12 px",
	"the board is whole in the window or its page is a PAGE_SCROLLS line",
	"no readout is cut at the side or lies over another",
	"the layout remembers nothing of an earlier font scale",
	"the round buttons of a row have all their words or none",
]

## The round buttons that stand together (E5). "To wave 1" is not one of
## them: it stands beside Rewind, which keeps its word the longest.
const WORD_ROWS: Array[Array] = [
	["MenuButton", "SettingsButton"],
	["HintButton", "TutorialButton", "RestartButton", "MistakesButton"],
]


func _report(window: Vector2i, font: float, wrong: Dictionary) -> void:
	for rule: String in RULES:
		if rule == RULES[5] and not is_equal_approx(font, 1.0):
			continue
		if rule == RULES[13] and (_fonts.size() < 2 or not is_equal_approx(font, _fonts[0])):
			continue
		var cases: Dictionary = wrong.get(rule, {}) as Dictionary
		var levels: Array = cases.keys()
		var first: PackedStringArray = PackedStringArray()
		for n: Variant in levels.slice(0, 2):
			first.append("L%s: %s" % [str(n), str(cases[n])])
		_check(cases.is_empty(), "%dx%d font %.1f%s: %s%s" % [window.x, window.y, font, "" if _language == I18n.ENGLISH else " " + String(_language), rule,
			"" if cases.is_empty() else " (%d levels %s; %s)" % [levels.size(), str(levels), "; ".join(first)]])


func _note(rule: int, n: int, what: String) -> void:
	var cases: Dictionary = _wrong.get_or_add(RULES[rule], {}) as Dictionary
	if not cases.has(n):
		cases[n] = what


## The parts of the HUD that show something: none may lie on a button.
const READOUTS: Array[String] = [
	"LevelLabel", "Status", "WaveIndicator", "ObserversReadout", "ParChip",
	"ScoreDisplay", "ComboGoals", "EntropyGauge", "KeyLine",
]


## E1 for every button and tile of `hud`.
func _look_at(board: Control, hud: Control, n: int, window: Vector2i, font: float, state: String) -> void:
	var view: Rect2 = root.get_visible_rect().grow(0.5)
	var buttons: Array[BaseButton] = []
	for node: Node in hud.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node as BaseButton
		if button.is_visible_in_tree():
			buttons.append(button)
	if buttons.size() < 6:
		_note(0, n, "only %d buttons%s" % [buttons.size(), state])
	var others: Dictionary = {}
	for node_name: String in READOUTS:
		var part: Control = hud.find_child(node_name, true, false) as Control
		if part != null and part.is_visible_in_tree() and part.size.x > 1.0 and part.size.y > 1.0:
			others[node_name] = _seen(part)
	var grid: Control = board.find_child("GridContainer", true, false) as Control
	if grid != null:
		others["the board"] = _seen(grid)
	for button: BaseButton in buttons:
		var rect: Rect2 = button.get_global_rect()
		var named: String = "%s %s%s" % [button.name, _short(rect), state]
		if not view.encloses(rect):
			_note(0, n, named)
		if rect.size.x < 43.5 or rect.size.y < 43.5:
			_note(1, n, named)
		var inner: Rect2 = rect.grow(-0.75)
		for other: BaseButton in buttons:
			if other != button and other.get_global_rect().intersects(inner):
				_note(2, n, "%s and %s %s" % [named, other.name, _short(other.get_global_rect())])
		for part: String in others:
			if (others[part] as Rect2).intersects(inner):
				_note(2, n, "%s and %s %s" % [named, part, _short(others[part])])
		var up: Node = button.get_parent()
		while up is Control:
			if up is ScrollContainer or ((up as Control).clip_contents and not (up as Control).get_global_rect().grow(0.5).encloses(rect)):
				_note(3, n, "%s in %s" % [named, up.name])
			up = up.get_parent()
	for row: Array in WORD_ROWS:
		var with_word: PackedStringArray = PackedStringArray()
		var without: PackedStringArray = PackedStringArray()
		for button: BaseButton in buttons:
			if row.has(String(button.name)):
				(without if HudIcons.word_of(button).is_empty() else with_word).append(String(button.name))
		if not with_word.is_empty() and not without.is_empty():
			_note(14, n, "%s without the word %s has%s" % [", ".join(without), ", ".join(with_word), state])
	if hud.has_method(&"wing_scrolls"):
		for entry: Dictionary in (hud.call(&"wing_scrolls") as Dictionary).values():
			for part: Control in (entry.get("parts", []) as Array):
				for button: BaseButton in buttons:
					if part == button or part.is_ancestor_of(button):
						_note(3, n, "%s in a wing that scrolls%s" % [button.name, state])


## What the player reads at the level's start (E3, E4, E6).
func _read(board: Control, hud: Control, n: int, window: Vector2i, font: float) -> void:
	var level: LevelData = board.get(&"level") as LevelData
	var view: Rect2 = root.get_visible_rect().grow(0.5)
	var help: Label = hud.find_child("Status", true, false) as Label
	var rect: Rect2 = _seen(help)
	var lines: int = help.get_line_count()
	if not help.is_visible_in_tree() or help.text.strip_edges().is_empty():
		_note(4, n, "nothing written")
	elif lines > help.get_visible_line_count() or not view.encloses(rect):
		_note(4, n, "'%s' %d lines of %d %s" % [help.text, help.get_visible_line_count(), lines, _short(rect)])
	if is_equal_approx(font, 1.0) and _lines_held(help) < 2:
		_note(5, n, "%s, %.0f px a line" % [_short(rect), _line_height(help)])
	var title: Label = hud.find_child("LevelLabel", true, false) as Label
	if not title.is_visible_in_tree() or not title.text.contains(I18n.t_data(level.name)) or _is_cut(title) or not view.encloses(_seen(title)):
		_note(6, n, "'%s' %s" % [title.text, _short(title.get_global_rect())])
	var combos: Control = hud.find_child("ComboGoals", true, false) as Control
	if not level.required_combos.is_empty():
		if not combos.is_visible_in_tree():
			_note(7, n, "only rings")
		elif combos.has_method(&"cut_names") and not (combos.call(&"cut_names") as PackedStringArray).is_empty():
			_note(7, n, "cut: %s" % str(combos.call(&"cut_names")))
	var gauge: Control = hud.find_child("EntropyGauge", true, false) as Control
	if level.entropy_enabled:
		var names: PackedStringArray = gauge.call(&"names_drawn") if gauge.has_method(&"names_drawn") else PackedStringArray()
		if not gauge.is_visible_in_tree() or names != PackedStringArray([Names.BASIS, Names.EQUILIBRIUM, Names.OVERLORD]):
			_note(8, n, "%s in %.0f px" % [str(names), gauge.size.x])
	var chip: Control = hud.find_child("ParChip", true, false) as Control
	if chip.is_visible_in_tree():
		var words: String = str(chip.call(&"shown_text")) if chip.has_method(&"shown_text") else ""
		# Its word stands between the two numbers in both forms.
		if not words.contains(I18n.t("%d · best %d").get_slice("%d", 1)):
			_note(9, n, "'%s'" % words)
	for node: Node in hud.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.is_visible_in_tree() and not label.text.is_empty() and label.get_theme_font_size(&"font_size") < 12:
			_note(10, n, "%s %d px" % [label.name, label.get_theme_font_size(&"font_size")])
	_look_at_readouts(hud, n)
	var grid: Control = board.find_child("GridContainer", true, false) as Control
	var paged: bool = ((hud.call(&"layout_plan") as Dictionary).get(&"steps", []) as Array).has(&"page_scroll")
	if paged and not _listed(window, font, n):
		_note(11, n, "the page scrolls")
	elif not paged and not view.encloses(grid.get_global_rect()):
		_note(11, n, "the board %s" % _short(grid.get_global_rect()))


## Every readout stands whole between the sides of its place (its wing, or the
## window), is as wide as it asks to be there, and lies over no other one.
func _look_at_readouts(hud: Control, n: int) -> void:
	var plan: Dictionary = hud.call(&"layout_plan")
	var place: Rect2 = Rect2(hud.global_position, hud.size)
	if StringName(plan.get(&"arrangement", &"")) == &"wings":
		place = (plan[&"rects"] as Dictionary)[&"wing_left"]
		place.position += hud.global_position
	var seen: Dictionary = {}
	for node_name: String in READOUTS:
		var part: Control = hud.find_child(node_name, true, false) as Control
		if part == null or not part.is_visible_in_tree() or part.size.x <= 1.0 or part.size.y <= 1.0:
			continue
		var rect: Rect2 = part.get_global_rect()
		if rect.position.x < place.position.x - 0.75 or rect.end.x > place.end.x + 0.75:
			_note(12, n, "%s %s in %s" % [node_name, _short(rect), _short(place)])
		if part.has_method(&"strip_size"):
			var asks: Vector2 = part.call(&"strip_size", part.size.x)
			if asks.x > part.size.x + 0.75 or asks.y > part.size.y + 1.0:
				_note(12, n, "%s asks for %.0fx%.0f in %s" % [node_name, asks.x, asks.y, _short(rect)])
		# What the pane hides lies over nothing.
		rect = _seen(part)
		for other: String in seen:
			var both: Rect2 = rect.intersection(seen[other])
			if both.size.x > 0.75 and both.size.y > 0.75:
				_note(12, n, "%s %s over %s %s" % [node_name, _short(rect), other, _short(seen[other])])
		seen[node_name] = rect


## What the plan of `hud` came to, for comparing two of them.
static func _signature(hud: Control) -> String:
	var plan: Dictionary = hud.call(&"layout_plan")
	return "cell %.0f %s scale %.2f words %s" % [float(plan.get(&"cell", 0.0)), str(plan.get(&"steps", [])), float(plan.get(&"control_scale", 0.0)), str(plan.get(&"row_words", 0))]


## Whether PAGE_SCROLLS lists the case.
static func _listed(window: Vector2i, font: float, n: int) -> bool:
	for line: String in PAGE_SCROLLS:
		var words: PackedStringArray = line.split(" ", false)
		if words[0] == "%dx%d@%.1f" % [window.x, window.y, font] and words[1].split(",").has(str(n)):
			return true
	return false


## The part of `control` that is on screen where something above it clips.
static func _seen(control: Control) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	var up: Node = control.get_parent()
	while up is Control:
		if (up as Control).clip_contents or up is ScrollContainer:
			rect = rect.intersection((up as Control).get_global_rect())
		up = up.get_parent()
	return rect


## One line of `label`'s text, in px.
static func _line_height(label: Label) -> float:
	return label.get_theme_font(&"font").get_height(label.get_theme_font_size(&"font_size"))


## The whole lines `label`'s height holds. How many it draws of its text is
## the engine's to say: get_visible_line_count().
static func _lines_held(label: Label) -> int:
	var style: StyleBox = label.get_theme_stylebox(&"normal")
	var pad: float = style.get_minimum_size().y if style != null else 0.0
	return floori((label.size.y - pad + 0.01) / ceilf(_line_height(label)))


## Whether `label` cuts its text ("..." or a line it cannot show).
static func _is_cut(label: Label) -> bool:
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return label.get_line_count() > label.get_visible_line_count()
	var width: float = label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")).x
	return width > label.size.x + 0.5


static func _short(rect: Rect2) -> String:
	return "[%.0f %.0f %.0fx%.0f]" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


## One line of the dump.
func _row(board: Control, hud: Control, n: int, window: Vector2i, font: float) -> Dictionary:
	var plan: Dictionary = hud.call(&"layout_plan")
	var steps: PackedStringArray = PackedStringArray()
	for step: Variant in plan.get(&"steps", []):
		steps.append(str(step))
	var help: Label = hud.find_child("Status", true, false) as Label
	var title: Label = hud.find_child("LevelLabel", true, false) as Label
	return {
		"size": "%dx%d" % [window.x, window.y], "font": font, "n": n, "lang": String(_language),
		"cell": snappedf((board.call(&"get_cell_rect", Vector2i.ZERO) as Rect2).size.x, 0.1),
		"plan_cell": snappedf(float(plan.get(&"cell", 0.0)), 0.1),
		"arrangement": str(plan.get(&"arrangement", "")), "steps": steps,
		"corner_words": bool(plan.get(&"corner_words", false)), "row_words": int(plan.get(&"row_words", 0)),
		"help": help.text, "help_lines": [help.get_line_count(), help.get_visible_line_count()], "title": title.text,
	}
