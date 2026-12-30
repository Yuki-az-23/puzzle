extends SceneTree
## Headless smoke test of the tutorial's card (src/ui/tutorial_player.gd;
## audit design 2026-12-22, section C): every step of every level, on the
## card alone (no board; test_hud_layout_smoke.gd opens it on the board).
##
##   godot --headless --path . --script res://tests/ui/test_tutorial_card_smoke.gd
##   ... -- row | cells | large | languages | wide | control | answer | keys | shown    (one pass)
##
## A step is right when TutorialCard.problems() (tests/tutorial_card.gd) is
## empty: the card inside the window; every part whole on the card and none
## over another; no word out of the caption's box and none under the form's
## least size; buttons of 44 px with whole words, 10 px of air between two
## lines of them, focus ring included; everything the picture draws inside
## the picture; the frame round a control whole, on the screen and off the
## card; no pointer line on a phone and none across a word.
##   ROW        the step row: 1-6 steps at many widths and font scales
##   CELLS      the twelve phone windows of the work order (touch phone,
##              font scale 1.0, English): no picture's cell under
##              TutorialCard.LEAST_CELLS, in points
##   LARGE      the same windows at font scale 1.5 and 2.0: no cell under
##              TutorialCard.LEAST_EVER
##   LANGUAGES  360x640 and 752x290 in all seven languages at 1.0, 1.5, 2.0
##   WIDE       960x540, 1280x720 and an upright tablet, with keycaps
##   CONTROL    a control that moves, hides or fills the window while its
##              step is open; a window that changes its size
##   ANSWER     a tap on the control a step frames goes on, and closes the
##              lesson after its last step
##   KEYS       on the board, at 1280x720 and 960x540: the board's key line is
##              not drawn while the lesson is open and is back, at its place,
##              by every way it closes
##   SHOWN      the frame goes round what a control shows, not round the
##              room it keeps free for a longer score
##
## Exit code = number of failed checks (engine errors count as failures).

const TutorialCard := preload("res://tests/tutorial_card.gd")
const ParChip := preload("res://src/ui/par_chip.gd")
const TutorialPlayer := preload("res://src/ui/tutorial_player.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const I18n := preload("res://src/systems/i18n.gd")

const SCRATCH_SETTINGS: String = "user://test_tutorial_card_settings.cfg"
const SCRATCH_SAVE: String = "user://test_tutorial_card_save.cfg"
const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const TWO_WINDOWS: Array[Vector2] = [Vector2(360.0, 640.0), Vector2(752.0, 290.0)]
const TOUCH: float = 44.0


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
var _catcher: ErrorCatcher = ErrorCatcher.new()
var _settings: Node = null
var _holder: Control = null
var _levels: Array[LevelData] = []


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	OS.add_logger(_catcher)
	_settings = root.get_node_or_null(^"SettingsManager")
	if _settings == null:
		print("FAIL  no SettingsManager")
		quit(1)
		return
	_settings.set(&"settings_path", SCRATCH_SETTINGS)
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.call(&"load_from_disk")
	_settings.call(&"set_language", I18n.ENGLISH)
	_holder = Control.new()
	_holder.name = "Window"
	_holder.theme = UiStyle.build_theme()
	root.add_child(_holder)
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		_levels.append(LevelData.load_from_file("res://src/levels/data/world_%d/level_%02d.json" % [_world_of(number), number]))
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var passes: Dictionary[String, Callable] = {
		"row": _test_row, "cells": _test_cells, "large": _test_large, "languages": _test_languages,
		"wide": _test_wide, "control": _test_control, "answer": _test_answer, "keys": _test_keys, "shown": _test_shown,
	}
	for pass_name: String in passes:
		if only.is_empty() or only.has(pass_name):
			print("")
			print("--- %s ---" % pass_name)
			await passes[pass_name].call()
	_font_scale(1.0)
	_touch(false)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	_settings.call(&"set_language", I18n.ENGLISH)
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	print("")
	print("%d of %d check(s) failed" % [_failures, _checks])
	quit(mini(_failures, 100))


static func _world_of(number: int) -> int:
	var last: int = 0
	for index: int in GameTypes.WORLD_SIZES.size():
		last += int(GameTypes.WORLD_SIZES[index])
		if number <= last:
			return index + 1
	return GameTypes.WORLD_SIZES.size()


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _check_no_errors(where: String) -> void:
	_check(_catcher.messages.is_empty(), "%s: no engine errors %s" % [where, _catcher.messages])
	_catcher.messages.clear()


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


func _font_scale(scale: float) -> void:
	_settings.call(&"set_font_scale", scale)


## Key hints as on a touch phone, or as on a computer.
func _touch(on: bool) -> void:
	KeyHints.touch_override = 1 if on else -1
	KeyHints.shared().reset()


# ----------------------------------------------------------------------------
# The walk over all steps
# ----------------------------------------------------------------------------

## Opens every level's tutorial (also with the timer off, where it has steps
## of its own then) in a window laid out at `view`, stops every step at its
## end and gathers what is wrong: {steps, problems, least (the smallest cell
## in points), at (its step)}.
func _walk(view: Vector2, points: Vector2) -> Dictionary:
	_holder.size = view
	var player: TutorialPlayer = TutorialPlayer.new()
	_holder.add_child(player)
	player.size = view
	await _frames(2)
	var problems: PackedStringArray = PackedStringArray()
	var least: float = INF
	var at: String = "-"
	var steps: int = 0
	for level: LevelData in _levels:
		for timer_off: bool in [false, true]:
			if timer_off and level.tutorial.steps_for(true).size() == level.tutorial.steps.size():
				continue
			if not player.open(level, {}, 0, timer_off):
				problems.append("%d: the tutorial does not open" % level.number)
				continue
			for step: int in player.step_count():
				player.finish_animation()
				steps += 1
				var where: String = "%d.%d%s" % [level.number, step + 1, " (timer off)" if timer_off else ""]
				for problem: String in TutorialCard.problems(player):
					problems.append("%s %s" % [where, problem])
				var cell: float = TutorialCard.cell_points(player, points)
				if cell > 0.0 and cell < least:
					least = cell
					at = where
				if step + 1 < player.step_count():
					player.next()
			player.close()
	player.queue_free()
	await _frames(1)
	return {"steps": steps, "problems": problems, "least": least, "at": at}


## The walk in a phone's window of `points`: nothing wrong, and no cell under
## `goal` points.
func _walk_phone(points: Vector2, goal: float, where: String) -> void:
	UiStyle.set_form(TutorialCard.form_of(points))
	var seen: Dictionary = await _walk(TutorialCard.view_of(points), points)
	var problems: PackedStringArray = seen["problems"]
	_check(problems.is_empty(), "%s: %d steps, nothing wrong %s" % [where, seen["steps"], _some(problems)])
	_check(float(seen["least"]) >= goal - 0.05, "%s: no cell under %.0f points (the least %.1f, step %s)" % [where, goal, seen["least"], seen["at"]])
	_check_no_errors(where)


## The first entries of a long list.
static func _some(list: PackedStringArray) -> String:
	if list.size() <= 12:
		return str(list)
	return "%s and %d more" % [str(list.slice(0, 12)), list.size() - 12]


func _test_cells() -> void:
	_touch(true)
	for points: Vector2 in TutorialCard.LEAST_CELLS:
		await _walk_phone(points, TutorialCard.LEAST_CELLS[points], "%.0fx%.0f" % [points.x, points.y])


func _test_large() -> void:
	_touch(true)
	for scale: float in [1.5, 2.0]:
		_font_scale(scale)
		for points: Vector2 in TutorialCard.LEAST_CELLS:
			await _walk_phone(points, TutorialCard.LEAST_EVER, "font %.1f %.0fx%.0f" % [scale, points.x, points.y])
	_font_scale(1.0)


func _test_languages() -> void:
	_touch(true)
	for code: String in I18n.LANGUAGES:
		_settings.call(&"set_language", code)
		for scale: float in [1.0, 1.5, 2.0]:
			_font_scale(scale)
			for points: Vector2 in TWO_WINDOWS:
				var goal: float = TutorialCard.LEAST_CELLS[points] if scale < 1.01 else TutorialCard.LEAST_EVER
				await _walk_phone(points, goal, "%s font %.1f %.0fx%.0f" % [code, scale, points.x, points.y])
	_font_scale(1.0)
	_settings.call(&"set_language", I18n.ENGLISH)


## Wide windows keep their panel, their pointer lines and their keycaps.
func _test_wide() -> void:
	_touch(false)
	for scale: float in [1.0, 2.0]:
		_font_scale(scale)
		for view: Vector2 in [Vector2(960.0, 540.0), Vector2(1280.0, 720.0), Vector2(1024.0, 768.0)]:
			UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
			var where: String = "font %.1f %.0fx%.0f" % [scale, view.x, view.y]
			var seen: Dictionary = await _walk(view, view)
			_check((seen["problems"] as PackedStringArray).is_empty(), "%s: %d steps, nothing wrong %s" % [where, seen["steps"], _some(seen["problems"])])
			_check(float(seen["least"]) >= 34.0, "%s: the least cell %.1f (step %s)" % [where, seen["least"], seen["at"]])
			_check_no_errors(where)
		_touch(true)
		await _walk_phone(Vector2(768.0, 1024.0), 44.0 if scale < 1.01 else TutorialCard.LEAST_EVER, "font %.1f tablet 768x1024" % scale)
		_touch(false)
	_font_scale(1.0)


# ----------------------------------------------------------------------------
# The step row
# ----------------------------------------------------------------------------

## The row is one line at any width: its gaps and its text's size give way,
## then the text, never a pip's touch target.
func _test_row() -> void:
	for scale: float in [1.0, 1.5, 2.0]:
		_font_scale(scale)
		var wrong: PackedStringArray = PackedStringArray()
		var worded: int = 0
		for total: int in range(1, 7):
			for width: float in [280.0, 318.0, 334.0, 348.0, 360.0, 460.0]:
				var row: StepProgress = StepProgress.new()
				_holder.add_child(row)
				row.show_step(total - 1, total)
				row.room = width
				var where: String = "%d steps in %.0f px" % [total, width]
				var needs: Vector2 = row.get_combined_minimum_size()
				if needs.x > width + 0.01:
					wrong.append("%s: %.1f px wide" % [where, needs.x])
				if absf(row.size_in(width).x - needs.x) > 1.01:
					wrong.append("%s: size_in() says %.1f, it is %.1f" % [where, row.size_in(width).x, needs.x])
				for pip: Button in row.pips():
					if pip.get_combined_minimum_size().x < TOUCH or pip.get_combined_minimum_size().y < TOUCH:
						wrong.append("%s: a pip of %s" % [where, pip.get_combined_minimum_size()])
				if row.label().is_visible_in_tree():
					worded += 1
					if row.label().get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
						wrong.append("%s: text of %d px" % [where, row.label().get_theme_font_size(&"font_size")])
				row.free()
		_check(wrong.is_empty(), "font %.1f: the row fits, with whole touch targets (%d of 36 with their text) %s" % [scale, worded, wrong])
	_font_scale(1.0)
	# Six steps on an iPhone 17 Pro (360 px on the card): the text gets
	# smaller before it goes.
	var six: StepProgress = StepProgress.new()
	_holder.add_child(six)
	six.show_step(5, 6)
	six.room = 360.0
	_check(six.label().is_visible_in_tree() and six.text() == "Step 6 of 6", "six steps in 360 px still say '%s' (%d px)" % [six.text(), six.label().get_theme_font_size(&"font_size")])
	six.room = 300.0
	_check(not six.label().is_visible_in_tree() and six.pips()[5].accessibility_name == "Step 6 of 6", "in 300 px the pips stand alone and say it to a screen reader")
	six.free()
	# The text keeps its distance from the last pip while there is room, and
	# comes closer only before it would go; the same in both directions. A row
	# of its own for each: a direction changed on a live row only mirrors what
	# stands, and a container's margins never mirror. [steps, width, font
	# scale, least distance, greatest].
	for look: Array in [[2, 460.0, 1.0, 10, 10], [6, 360.0, 1.0, 8, 8], [6, 348.0, 1.0, 4, 4], [2, 346.0, 2.0, 16, 16], [4, 346.0, 2.0, 8, 16]]:
		_font_scale(look[2])
		var gaps: PackedFloat32Array = PackedFloat32Array()
		for direction: int in [Control.LAYOUT_DIRECTION_LTR, Control.LAYOUT_DIRECTION_RTL]:
			var row: StepProgress = StepProgress.new()
			row.layout_direction = direction as Control.LayoutDirection
			_holder.add_child(row)
			row.show_step(1, look[0])
			row.room = look[1]
			row.size = Vector2(row.room, row.get_combined_minimum_size().y)
			await _frames(2)
			var last: Rect2 = row.pips()[-1].get_global_rect()
			var text: Rect2 = row.label().get_global_rect()
			gaps.append(last.position.x - text.end.x if row.is_layout_rtl() else text.position.x - last.end.x)
			row.free()
		_check(gaps[0] > float(look[3]) - 0.51 and gaps[0] < float(look[4]) + 0.51 and absf(gaps[0] - gaps[1]) < 0.51,
			"%d steps in %.0f px, font %.1f: the text stands %d to %d px from the last pip, the same left to right and right to left %s" % [look[0], look[1], look[2], look[3], look[4], gaps])
	_font_scale(1.0)
	_check_no_errors("the step row")


# ----------------------------------------------------------------------------
# A control that moves
# ----------------------------------------------------------------------------

## The step of a level that names a control and has no demo of its own:
## [level, step].
func _control_step(point: StringName) -> Array:
	for level: LevelData in _levels:
		for index: int in level.tutorial.steps.size():
			var step: TutorialData.Step = level.tutorial.steps[index]
			if step.point == point and step.demo == null and step.timer != &"off":
				return [level, index]
	return []


func _test_control() -> void:
	_touch(true)
	for points: Vector2 in [Vector2(402.0, 679.0), Vector2(752.0, 290.0)]:
		UiStyle.set_form(TutorialCard.form_of(points))
		var view: Vector2 = TutorialCard.view_of(points)
		_holder.size = view
		var where: String = "%.0fx%.0f" % [points.x, points.y]
		var tray: Control = Control.new()
		tray.name = "Tray"
		_holder.add_child(tray)
		tray.size = Vector2(170.0, 56.0)
		tray.position = Vector2(12.0, view.y - 68.0)
		var player: TutorialPlayer = TutorialPlayer.new()
		_holder.add_child(player)
		player.size = view
		await _frames(2)
		var found: Array = _control_step(&"tray")
		_check(player.open(found[0], {&"tray": tray}, found[1]), "%s: level %d step %d opens" % [where, (found[0] as LevelData).number, int(found[1]) + 1])
		player.finish_animation()
		await _frames(2)
		var frame: Rect2 = player.control_frame()
		_check(frame.encloses(tray.get_rect()) and TutorialCard.problems(player).is_empty(),
			"%s: the card stands beside the tray, its frame round it (%s, %s) %s" % [where, player.layout_plan()["stands"], frame, TutorialCard.problems(player)])
		_check(not player.get_stage().visible, "%s: no small picture of a tray that is on the screen" % where)
		# Area by area the board moves its controls: the card follows.
		tray.position = Vector2(view.x - 182.0, 40.0)
		await _frames(3)
		var moved: Rect2 = player.control_frame()
		_check(moved.encloses(tray.get_rect()) and TutorialCard.problems(player).is_empty(),
			"%s: the tray moves, the card and the frame follow (%s, %s) %s" % [where, player.layout_plan()["stands"], moved, TutorialCard.problems(player)])
		# Gone from the screen: the card shows a small picture of it.
		tray.visible = false
		await _frames(3)
		_check(not player.control_frame().has_area() and player.get_stage().visible and player.get_stage().shown_control() == &"tray" and TutorialCard.problems(player).is_empty(),
			"%s: a hidden tray: no frame, a small picture of it on the card %s" % [where, TutorialCard.problems(player)])
		tray.visible = true
		tray.position = Vector2(8.0, 8.0)
		tray.size = view - Vector2(16.0, 16.0)
		await _frames(3)
		_check(not player.control_frame().has_area() and player.get_stage().visible and TutorialCard.problems(player).is_empty(),
			"%s: no room beside a tray as large as the window: the small picture again %s" % [where, TutorialCard.problems(player)])
		# The window gets lower (a browser's bar comes back).
		tray.size = Vector2(170.0, 56.0)
		tray.position = Vector2(12.0, view.y - 40.0 - 68.0)
		var lower: Vector2 = view - Vector2(0.0, 40.0)
		_holder.size = lower
		player.size = lower
		await _frames(3)
		_check(TutorialCard.problems(player).is_empty() and player.control_frame().has_area(),
			"%s: a window 40 px lower: the card fits again %s" % [where, TutorialCard.problems(player)])
		player.close()
		player.queue_free()
		tray.queue_free()
		await _frames(2)
		_check_no_errors(where)


## "Tap Pulse" stands on the card and Pulse is the one bright, framed thing
## outside it: a tap there is the answer the step asked for (second picture
## round, A02: it did nothing). It goes on, and closes the lesson after the
## last step; the control itself is not pressed.
func _test_answer() -> void:
	_touch(true)
	for points: Vector2 in [Vector2(402.0, 679.0), Vector2(752.0, 290.0)]:
		UiStyle.set_form(TutorialCard.form_of(points))
		var view: Vector2 = TutorialCard.view_of(points)
		_holder.size = view
		var where: String = "%.0fx%.0f" % [points.x, points.y]
		var pulse: Button = Button.new()
		_holder.add_child(pulse)
		pulse.size = Vector2(156.0, 64.0)
		pulse.position = view - Vector2(168.0, 76.0)
		var fired: Array[int] = [0]
		pulse.pressed.connect(func() -> void: fired[0] += 1)
		var player: TutorialPlayer = TutorialPlayer.new()
		_holder.add_child(player)
		player.size = view
		await _frames(2)
		var level: LevelData = LevelData.load_from_file("res://src/levels/data/world_1/level_14.json")
		_check(player.open(level, {&"pulse": pulse}) and player.control_frame().has_area(), "%s: level 14's lesson frames Pulse" % where)
		var middle: Vector2 = player.control_frame().get_center()
		var steps: int = player.step_count()
		for index: int in steps - 1:
			_finger(middle, middle)
			await _frames(2)
			_check(player.is_open() and player.step_index() == index + 1, "%s: a tap on the framed Pulse goes on (step %d)" % [where, player.step_index() + 1])
		# Off the frame, or a finger that slides off it, is no answer.
		var beside: Vector2 = Vector2(player.control_frame().position.x - 6.0, view.y - 3.0)
		_check(not player.control_frame().has_point(beside) and not (player.layout_plan()["panel"] as Rect2).has_point(beside), "%s: a spot beside the frame and off the card" % where)
		_finger(beside, beside)
		_finger(middle, beside)
		await _frames(2)
		_check(player.is_open() and player.step_index() == steps - 1, "%s: a tap beside it, or a finger that slides off, does nothing" % where)
		# The card itself: a tap on its picture or words goes on (also one of a
		# finger that wanders a little), a swipe over it does nothing.
		player.call(&"back")
		player.finish_animation()
		await _frames(2)
		var card: Rect2 = player.layout_plan()["panel"]
		var words: Vector2 = Vector2(card.get_center().x, card.position.y + 34.0)
		_finger(words, words + Vector2(0.0, minf(60.0, card.size.y * 0.3)))
		_finger(words, words + Vector2(80.0, 0.0))
		await _frames(2)
		_check(player.is_open() and player.step_index() == steps - 2, "%s: a swipe over the card stays on its step (%d)" % [where, player.step_index() + 1])
		_finger(words, words + Vector2(4.0, 12.0))
		await _frames(2)
		_check(player.is_open() and player.step_index() == steps - 1, "%s: a tap on the card goes on, also one that wanders (step %d)" % [where, player.step_index() + 1])
		player.finish_animation()
		_finger(middle, middle)
		await _frames(2)
		_check(not player.is_open(), "%s: on the last step the tap closes the lesson" % where)
		_check(fired[0] == 0, "%s: the button under it was never pressed" % where)
		player.queue_free()
		pulse.queue_free()
		await _frames(2)
		_check_no_errors(where)


## The keys of the board's last line do nothing while a lesson is open, and the
## bottoms of its caps looked out under the card: it is not drawn then. It
## keeps its room (the plan does not change) and comes back with every way out.
func _test_keys() -> void:
	_touch(false)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
	var saves: Node = root.get_node(^"SaveManager")
	var real_path: String = saves.get(&"save_path")
	saves.set(&"save_path", SCRATCH_SAVE)
	saves.call(&"load_from_disk")
	saves.call(&"mark_all_tutorials_seen")
	for view: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]:
		_holder.size = view
		# 29: a card over the whole board; 14: one beside Pulse, answered there.
		for number: int in [29, 14]:
			var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
			board.call(&"setup", {"level_number": number})
			_holder.add_child(board)
			await _frames(5)
			var hud: Control = board.find_child("HUD", true, false) as Control
			var line: Control = hud.get(&"key_line")
			var player: TutorialPlayer = board.call(&"get_tutorial")
			var where: String = "%.0fx%.0f level %d" % [view.x, view.y, number]
			var kept: bool = ((hud.call(&"layout_plan") as Dictionary)[&"rects"] as Dictionary).has(&"key_line")
			var before: Rect2 = line.get_global_rect()
			_check(line.is_visible_in_tree() == kept and (kept or view.x < 1280.0), "%s: with no lesson the key line shows where the plan keeps it (%s)" % [where, kept])
			for way: String in ["skip", "last", "escape", "back", "tap"]:
				_check(board.call(&"open_tutorial"), "%s: the lesson opens (%s)" % [where, way])
				player.finish_animation()
				await _frames(3)
				_check(not line.is_visible_in_tree(), "%s: no key line while the lesson is open" % where)
				_check(((hud.call(&"layout_plan") as Dictionary)[&"rects"] as Dictionary).has(&"key_line") == kept, "%s: the plan is the same" % where)
				# What lays the HUD out again must not bring it back.
				hud.call(&"refresh_key_hints")
				await _frames(3)
				_check(not line.is_visible_in_tree(), "%s: nor after the HUD was laid out again" % where)
				match way:
					"skip":
						(player.find_child("SkipButton", true, false) as Button).pressed.emit()
					"last":
						for step: int in player.step_count():
							player.finish_animation()
							(player.find_child("NextButton", true, false) as Button).pressed.emit()
					"escape":
						var key: InputEventKey = InputEventKey.new()
						key.keycode = KEY_ESCAPE
						key.physical_keycode = KEY_ESCAPE
						key.pressed = true
						root.push_input(key, true)
					"back":
						board.call(&"handle_back")
					"tap":
						if number != 14:
							board.call(&"close_dialog")
						for step: int in player.step_count() if number == 14 else 0:
							player.finish_animation()
							var at: Vector2 = player.control_frame().get_center()
							_finger(at, at)
							await _frames(2)
				await _frames(3)
				_check(not player.is_open(), "%s: the lesson closes (%s)" % [where, way])
				_check(line.is_visible_in_tree() == kept and line.get_global_rect().is_equal_approx(before), "%s: the key line is as before (%s)" % [where, way])
			board.queue_free()
			await _frames(2)
			_check_no_errors(where)
	saves.call(&"flush")
	saves.set(&"save_path", real_path)
	saves.call(&"load_from_disk")
	if FileAccess.file_exists(SCRATCH_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))


## A press at `from`, lifted at `to`, in the window's own pixels.
func _finger(from: Vector2, to: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = _holder.get_global_transform_with_canvas() * (from if down else to)
		event.global_position = event.position
		root.push_input(event, true)


## The score keeps room for a longer number and for its last gain: the frame
## ends where its words end (faults 70 and 147).
func _test_shown() -> void:
	_touch(true)
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	_holder.size = Vector2(402.0, 679.0)
	for rtl: bool in [false, true]:
		var where: String = "right to left" if rtl else "left to right"
		var row: HBoxContainer = HBoxContainer.new()
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		var stars: Control = Control.new()
		stars.custom_minimum_size = Vector2(60.0, 30.0)
		row.add_child(stars)
		var words: Label = Label.new()
		words.text = "Score 0"
		words.custom_minimum_size = Vector2(150.0, 0.0)
		row.add_child(words)
		var gain: Label = Label.new()
		gain.custom_minimum_size = Vector2(80.0, 0.0)
		row.add_child(gain)
		_holder.add_child(row)
		row.position = Vector2(20.0, 100.0)
		await _frames(2)
		var wide: float = words.get_theme_font(&"font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, words.get_theme_font_size(&"font_size")).x
		var shown: Rect2 = TutorialPlayer.shown_rect(row)
		var expected: float = 60.0 + float(row.get_theme_constant(&"separation")) + wide
		_check(shown.size.x >= expected + 3.0 and shown.size.x <= expected + 8.0, "%s: %.0f px wide of a row of %.0f px, a little further than the words go (%.0f)" % [where, shown.size.x, row.size.x, expected])
		var edge: float = row.get_global_rect().end.x if rtl else row.get_global_rect().position.x
		_check(absf((shown.end.x if rtl else shown.position.x) - edge) <= 1.0, "%s: from the row's leading end (%s in %s)" % [where, shown, row.get_global_rect()])
		row.queue_free()
	# The count of pieces draws one line in a row as tall as the stars.
	for rtl: bool in [false, true]:
		var chip: ParChip = ParChip.new()
		chip.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		_holder.add_child(chip)
		chip.set_par("", 0, 1, 40)
		chip.size = Vector2(160.0, 39.0)
		chip.position = Vector2(20.0, 100.0)
		chip.row_baseline = 15.0
		await _frames(2)
		var line: Rect2 = TutorialPlayer.shown_rect(chip)
		var room: Rect2 = chip.get_global_rect()
		var where: String = "right to left" if rtl else "left to right"
		_check(line.size.y < 22.0 and line.position.y >= room.position.y - 1.0 and line.end.y < room.position.y + 24.0, "%s: the count's frame is as high as its words (%s in %s)" % [where, line, room])
		_check(line.size.x < 130.0 and absf((line.end.x if rtl else line.position.x) - (room.end.x if rtl else room.position.x)) <= 1.0, "%s: and as wide (%s in %s)" % [where, line, room])
		chip.queue_free()
	var plain: Control = Control.new()
	plain.size = Vector2(90.0, 40.0)
	_holder.add_child(plain)
	_check(TutorialPlayer.shown_rect(plain) == plain.get_global_rect(), "a control that draws itself is its whole rectangle")
	plain.queue_free()
	# The wave readout draws itself, in the room its widest state needs (steps
	# that point at the waves: levels 11, 60, 64).
	for rtl: bool in [false, true]:
		var where: String = "wave readout, " + ("right to left" if rtl else "left to right")
		var waves: WaveIndicator = WaveIndicator.new()
		waves.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		_holder.add_child(waves)
		waves.position = Vector2(20.0, 100.0)
		waves.set_waves(0, 3)
		waves.size = waves.strip_size(600.0) + Vector2(24.0, 0.0)
		await _frames(1)
		var pips: Array[Rect2] = []
		pips.assign(waves._layout(waves.size.x)["pips"])
		var whole: Rect2 = waves.get_global_rect()
		var last: Rect2 = Rect2(whole.position + pips[pips.size() - 1].position, pips[pips.size() - 1].size)
		var shown: Rect2 = TutorialPlayer.shown_rect(waves)
		var beside: float = last.position.x - shown.position.x if rtl else shown.end.x - last.end.x
		_check(beside >= 0.0 and beside <= 4.0, "%s: it ends at the last pip (%.0f px beside it, the control goes on for %.0f)" % [where, beside, last.position.x - whole.position.x if rtl else whole.end.x - last.end.x])
		_check(absf(shown.end.x - whole.end.x if rtl else shown.position.x - whole.position.x) <= 1.0 and is_equal_approx(shown.size.y, whole.size.y), "%s: from its leading edge, as high as the control (%s in %s)" % [where, shown, whole])
		waves.queue_free()
	# The game's own score display, on a step that points at it.
	var found: Array = _control_step(&"score")
	var level: LevelData = found[0]
	var score: ScoreDisplay = ScoreDisplay.new()
	score.compact = true
	_holder.add_child(score)
	score.set_thresholds(level.star_2, level.star_3)
	score.set_score(0)
	score.position = Vector2(20.0, 100.0)
	score.size = Vector2(340.0, 40.0)
	var player: TutorialPlayer = TutorialPlayer.new()
	_holder.add_child(player)
	player.size = _holder.size
	await _frames(2)
	_check(player.open(level, {&"score": score}, found[1]), "level %d step %d opens" % [level.number, int(found[1]) + 1])
	player.finish_animation()
	await _frames(3)
	var frame: Rect2 = player.control_frame()
	_check(frame.has_area() and frame.size.x < score.size.x - 60.0, "the frame round 'Score 0' is %.0f px wide, its display %.0f" % [frame.size.x, score.size.x])
	_check(TutorialCard.problems(player).is_empty(), "nothing wrong on that card %s" % TutorialCard.problems(player))
	player.close()
	player.queue_free()
	score.queue_free()
	await _frames(2)
	_check_no_errors("what a control shows")
