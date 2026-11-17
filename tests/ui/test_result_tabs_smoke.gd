extends SceneTree
## Headless smoke test of the result screen's tabs and fit (visual style spec
## 4.4 / 4.5, spec 15.11), through Main.
##
##   godot --headless --path . --script res://tests/ui/test_result_tabs_smoke.gd
##
## Checks: which tabs exist and which one opens (a failure with an analysis
## opens on "What went wrong", a 3-star win shows Summary only and no tab
## bar, a failure without an analysis keeps the generic reasons on its own
## tab); the tabs' screen-reader names ("..., tab 2 of 2, selected");
## Ctrl+Tab / Ctrl+Shift+Tab from anywhere; Left/Right on the tab bar and
## Down into the page; every button on screen, the panel inside the window
## and the page no wider than it (no page scroll) at font scale 1.0, at 2.0
## (failure on both tabs and a 2-star win, normal and high contrast).
## Then all of it again on a 960x540 window (the compact layout, spec
## 15.16), where the buttons must also stay at least 44 px tall. A 2-star
## win whose missed pattern has no operators (a perfect turn, spec 15.17)
## shows the pattern block with the pattern pictogram and no strip, its name
## and points, a change that points to the perfect-turn mistake row instead of
## repeating it, an accessible name that starts "Pattern you missed", and
## fits at both sizes and at font scale 2.0. Every other kind without
## operators is rendered once too (denser particles and fewer operators from
## level 9's spoilt plays, a near miss from a made-up analysis), and a
## failure whose pattern has no points (level 19's natural start) shows no
## points line. No mistake row ever shares the pattern's pictogram, and no
## mistake row's advice is repeated in the pattern's accessible name.
## A check also fails when the engine logs an error. Exit code = number of
## failed checks (max 100). Progress and settings go to scratch files; the
## player's files are never written.

const GameSession := preload("res://src/systems/game_session.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const MissedPattern := preload("res://src/systems/missed_pattern.gd")
const MistakePictogram := preload("res://src/ui/mistake_pictogram.gd")

const MAIN_SCENE: String = "res://src/main/main.tscn"
const SCRATCH_SAVE: String = "user://test_result_tabs_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_result_tabs_settings.cfg"
const WATCHDOG_SEC: float = 90.0
const BUTTONS: Array[String] = ["NextButton", "RetryButton", "LevelSelectButton", "RetryMistakesButton"]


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


func _initialize() -> void:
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
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_settings.call("set_reduced_motion", true)

	# The design size (headless windows start square).
	root.size = Vector2i(1280, 720)
	await _frames(2)
	_check(root.get_visible_rect().size == Vector2(1280, 720), "the window is 1280x720 (%s)" % str(root.get_visible_rect().size))
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	_main = packed.instantiate() as Control
	root.add_child(_main)
	await _frames(4)

	await _test_failure_with_analysis()
	await _test_failure_without_analysis()
	await _test_three_star_win()
	await _test_pattern_without_operators()
	await _test_other_pattern_kinds()
	await _test_large_font_and_contrast()

	# The compact layout (spec 15.16): the same screens on a 960x540 window.
	root.size = Vector2i(960, 540)
	await _frames(3)
	_check(root.get_visible_rect().size == Vector2(960, 540), "the view is 960x540 (%s)" % str(root.get_visible_rect().size))
	_compact = true
	await _test_failure_with_analysis()
	await _test_failure_without_analysis()
	await _test_three_star_win()
	await _test_pattern_without_operators()
	await _test_other_pattern_kinds()
	await _test_large_font_and_contrast()
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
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

func _navigate(screen: StringName, params: Dictionary = {}) -> void:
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


func _failed_session(level_number: int) -> GameSession:
	var session: GameSession = GameSession.create(_levels.call(&"load_level", level_number))
	while not session.is_finished:
		session.resolve_pulse()
	return session


## Level 1's stored solution without the second action of its first turn: a
## win below 3 stars whose missed pattern is a perfect turn (no operators).
func _perfect_turn_session() -> GameSession:
	var level: Variant = _levels.call(&"load_level", 1)
	var session: GameSession = GameSession.create(level)
	while not session.is_finished:
		var actions: Array = session.level.solution_actions(session.turn_index).duplicate()
		if session.turn_index == 0 and actions.size() > 1:
			actions.remove_at(1)
		session.apply_actions(actions)
		session.resolve_pulse()
		if not session.is_finished:
			session.begin_plan()
	return session


## Level `number`'s stored solution with action `index` of `turn` dropped
## (-1: every action of that turn).
func _spoilt_session(number: int, turn: int, index: int) -> GameSession:
	var level: Variant = _levels.call(&"load_level", number)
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


## Level 19's natural start (its _design): Subtractor and Multiplier placed on
## turn 0 and never swapped. It loses while scoring more than the best known
## play, so its pattern has no points.
func _natural_start_session() -> GameSession:
	var level: Variant = _levels.call(&"load_level", 19)
	var session: GameSession = GameSession.create(level)
	session.apply_actions([{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"},
		{"op": "place", "type": "multiplier", "pos": [4, 7], "dir": "up"}])
	while not session.is_finished:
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
	_check(ids == [&"summary", &"mistakes"], "two tabs, Summary then What went wrong (%s)" % str(ids))
	_check(screen.call(&"current_tab") == &"mistakes", "a failure opens on What went wrong")
	var summary_tab: Button = screen.call(&"tab_button", &"summary")
	var mistakes_tab: Button = screen.call(&"tab_button", &"mistakes")
	_check(summary_tab != null and mistakes_tab != null and (_find("Tabs") as Control).is_visible_in_tree(), "the tab bar is shown")
	if summary_tab == null or mistakes_tab == null:
		return
	_check(str(mistakes_tab.accessibility_name) == "What went wrong, tab 2 of 2, selected", "the open tab's name ('%s')" % mistakes_tab.accessibility_name)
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


func _test_failure_without_analysis() -> void:
	_section("failure without an analysis")
	var session: GameSession = _failed_session(1)
	await _navigate(&"level_complete", _params(session, false))
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check(screen.call(&"current_tab") == &"mistakes", "the generic reasons get the What went wrong tab")
	var reason: Control = _find("Reason1") as Control
	_check(reason != null and reason.is_visible_in_tree(), "the reasons are shown")
	_check(_find("RetryMistakesButton") == null, "no 'Retry and show my mistakes' without markers")
	_check_fits("without an analysis")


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
	_check(clean != null and clean.is_visible_in_tree(), "'No mistakes.' is shown")
	var primary: Button = screen.call(&"primary_button")
	var primary_name: String = str(primary.name) if primary != null else "?"
	_check(_focus_name() == primary_name, "the main button has the first focus (got %s)" % _focus_name())
	await _ctrl_tab()
	_check(screen.call(&"current_tab") == &"summary" and _focus_name() == primary_name, "Ctrl+Tab does nothing with one tab (focus %s)" % _focus_name())
	_check_fits("on a 3-star win")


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
			if tip != null and str(row.accessibility_name).contains(tip.text.trim_prefix("Try: ")):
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
	_check(change != null and change.text == str(pattern.get("change", "")), "the change is shown %s ('%s')" % [where, change.text if change != null else "?"])
	_check(str(row.accessibility_name).begins_with("Pattern you missed: %s" % name), "the accessible name ('%s')" % row.accessibility_name)
	var view: Rect2 = root.get_visible_rect()
	_check(row.get_global_rect().size.x <= view.size.x + 1.0, "the block is no wider than the window %s" % where)


func _test_pattern_without_operators() -> void:
	_section("a pattern without operators")
	var session: GameSession = _perfect_turn_session()
	_check(session.outcome == &"win" and session.stars > 0 and session.stars < 3, "a win below 3 stars (%s, %d stars)" % [session.outcome, session.stars])
	var params: Dictionary = _params(session, true)
	var pattern: Dictionary = (params["analysis"] as Dictionary).get("pattern", {})
	_check(str(pattern.get("kind", "")) == MissedPattern.KIND_PERFECT and (pattern.get("sequence", [0]) as Array).is_empty(),
			"the analysis names a perfect turn without operators (%s)" % str(pattern.get("kind", "")))
	_check(int(pattern.get("mistake", 0)) >= 1 and str(pattern.get("change", "")).begins_with("Mistake "),
			"the perfect turn points to its mistake row ('%s')" % str(pattern.get("change", "")))
	await _navigate(&"level_complete", params)
	var screen: Control = _screen()
	if screen == null:
		_check(false, "the result screen is shown")
		return
	_check(screen.call(&"current_tab") == &"mistakes", "a 2-star win opens on What went wrong")
	_check_pattern_block("at font scale 1.0", pattern)
	_check_fits("with a pattern without operators")
	var announcement: String = str(screen.call(&"_announcement"))
	_check(announcement.contains(str(pattern.get("text", "@"))) and not announcement.contains("Make turn 3 perfect"),
			"the announcement does not repeat the perfect-turn advice")


## The other kinds without operators, once each: denser particles and fewer
## operators (level 9 spoilt), near miss (made up: no shipped solution earns
## it), and a failure's pattern without points (level 19's natural start).
func _test_other_pattern_kinds() -> void:
	_section("the other patterns without operators")
	var cases: Array = [
		[MissedPattern.KIND_VALUE, _params(_spoilt_session(9, 2, -1), true), true],
		[MissedPattern.KIND_EFFICIENCY, _params(_spoilt_session(9, 2, 0), true), true],
	]
	var near: Dictionary = _params(_spoilt_session(9, 2, 0), true)
	var near_pattern: Dictionary = {"kind": MissedPattern.KIND_NEAR_MISS, "id": "", "name": MissedPattern.NAME_NEAR_MISS,
		"sequence": [], "wave": -1, "points": 200, "points_text": "about 200 more points", "turns": [],
		"change": MissedPattern.near_miss_text()}
	near_pattern["text"] = MissedPattern.spoken(near_pattern)
	(near["analysis"] as Dictionary)["pattern"] = near_pattern
	cases.append([MissedPattern.KIND_NEAR_MISS, near, true])
	var natural: GameSession = _natural_start_session()
	_check(natural.outcome != &"win", "level 19's natural start loses (%s)" % natural.outcome)
	cases.append([MissedPattern.KIND_SEQUENCE, _params(natural, true), false])
	for case: Array in cases:
		var params: Dictionary = case[1]
		var pattern: Dictionary = (params["analysis"] as Dictionary).get("pattern", {})
		_check(str(pattern.get("kind", "")) == str(case[0]), "the analysis names a '%s' pattern (got '%s')" % [case[0], pattern.get("kind", "")])
		await _navigate(&"level_complete", params)
		if _screen() == null:
			_check(false, "the result screen is shown")
			continue
		await _frames(2)
		var where: String = "for '%s'" % str(case[0])
		if (pattern.get("sequence", []) as Array).is_empty():
			_check_pattern_block(where, pattern, bool(case[2]))
		else:
			var row: Control = _find("MissedPattern") as Control
			_check(row != null and row.is_visible_in_tree() and row.find_child("PatternStrip", true, false) != null, "the strip is shown %s" % where)
			_check(row != null and row.find_child("PatternPoints", true, false) == null, "no points line without points %s" % where)
			_check(row != null and str(row.accessibility_name) == str(pattern.get("text", "")) and not str(row.accessibility_name).contains("more points"),
					"the accessible name has no points %s ('%s')" % [where, row.accessibility_name if row != null else "?"])
		_check_fits(where)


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
	var perfect: Dictionary = _params(_perfect_turn_session(), true)
	await _navigate(&"level_complete", perfect)
	await _frames(3)
	_check_pattern_block("at font scale 2.0", (perfect["analysis"] as Dictionary).get("pattern", {}))
	_check_fits("with a pattern without operators at font scale 2.0")
	# Normal contrast too (the tab bar and its separations set the width):
	# a failure on both tabs and a 2-star win.
	_settings.call(&"set_high_contrast", false)
	await _frames(2)
	await _navigate(&"level_complete", _params(session, true))
	await _frames(3)
	screen = _screen()
	if screen != null:
		_check_fits("on a failure's What went wrong at font scale 2.0 in normal contrast")
		screen.call(&"open_tab", &"summary")
		await _frames(3)
		_check_fits("on a failure's Summary at font scale 2.0 in normal contrast")
	await _navigate(&"level_complete", win)
	await _frames(3)
	_check_fits("on a 2-star win at font scale 2.0 in normal contrast")
	_settings.call(&"set_font_scale", 1.0)
	_settings.call(&"set_high_contrast", false)
	await _frames(3)
	_check_fits("after going back to font scale 1.0")
