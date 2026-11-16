extends Control
## Result screen shown after a level ends.
##
## setup(params):
##   level_number: int
##   outcome: StringName   &"win" | &"overload" | &"stasis" | &"incomplete"
##                         (anything else is treated as &"incomplete")
##   score: int, stars: int (0-3), best_score: int
##   summary: Dictionary   GameSession.get_summary(); optional, used for the
##                         breakdown and for the explanation of a failure
## Missing score / stars are taken from the summary, a missing best score
## from SaveManager.
##
## This screen only shows the result. Recording it (SaveManager.record_result)
## is the job of whoever ends the level, before navigating here: "Next level"
## is offered only when SaveManager already reports the next level unlocked.
##
## Win: heading, stars (animated in unless reduced motion), score, best score,
## breakdown; buttons Next level (when it exists and is unlocked), Retry,
## Level select. After the last level an ending message is shown.
## Failure: what happened, in plain language with the numbers of this
## attempt, and what to try; buttons Retry, Level select.
##
## Keys: Left/Right move between the buttons, Up/Down (and Page Up/Down)
## scroll the text when it does not fit, Escape goes to the level select.

const Shell := preload("res://src/main/main.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")

const TEXT_WIDTH: float = 720.0
const STAR_SEC: float = 0.35
const COUNT_SEC: float = 0.6

var level_number: int = 0
var outcome: StringName = GameTypes.OUTCOME_INCOMPLETE
var score: int = 0
var stars: int = 0
var best_score: int = 0
var summary: Dictionary = {}

var _next_level: int = 0
var _scroll: ScrollContainer = null
var _star_row: Shell.StarRow = null
var _score_label: Label = null
var _next_button: Button = null
var _retry_button: Button = null
var _levels_button: Button = null
var _tween: Tween = null


func setup(params: Dictionary) -> void:
	var given_summary: Variant = params.get("summary", {})
	if given_summary is Dictionary:
		summary = given_summary
	level_number = int(_number(params, "level_number", _number(summary, "level_number", 0.0)))
	score = int(_number(params, "score", _number(summary, "score", 0.0)))
	stars = clampi(int(_number(params, "stars", _number(summary, "stars", 0.0))), 0, 3)
	var given_outcome: Variant = params.get("outcome", summary.get("outcome", ""))
	outcome = GameTypes.OUTCOME_INCOMPLETE
	if given_outcome is StringName or given_outcome is String:
		var text: String = str(given_outcome)
		for known: StringName in [GameTypes.OUTCOME_WIN, GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS]:
			if text == String(known):
				outcome = known
	best_score = int(_number(params, "best_score", -1.0))
	if best_score < 0:
		var save_node: Shell.SaveScript = Shell.saves()
		best_score = save_node.get_best_score(level_number) if save_node != null else 0
	if is_win():
		best_score = maxi(best_score, score)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_next_level = _find_next_level()
	_build()
	Shell.style_tree(self)
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	_link_focus()
	_play_intro()
	Shell.announce(_announcement())


func _input(event: InputEvent) -> void:
	# The text has nothing focusable in it, so the arrow keys scroll it.
	if _scroll == null:
		return
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	if bar.max_value <= bar.page:
		return
	var step: float = 0.0
	if event.is_action_pressed(&"ui_down", true):
		step = 1.0
	elif event.is_action_pressed(&"ui_up", true):
		step = -1.0
	elif event.is_action_pressed(&"ui_page_down", true):
		step = 5.0
	elif event.is_action_pressed(&"ui_page_up", true):
		step = -5.0
	if step != 0.0:
		_scroll.scroll_vertical += int(step * 48.0 * Shell.font_scale())
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		handle_back()


## Back / Escape: to the level select, focused on this level.
func handle_back() -> bool:
	Shell.go_to(Shell.SCREEN_LEVEL_SELECT, {"level_number": level_number})
	return true


func is_win() -> bool:
	return outcome == GameTypes.OUTCOME_WIN


## Explains a failed attempt. Returns {heading: String, lead: String,
## reasons: Array[String], tips: Array[String]}. `p_summary` is
## GameSession.get_summary() (may be empty). `limits` holds the level's
## equilibrium_min, equilibrium_max, overload_threshold and
## stagnation_threshold; missing keys use the game defaults.
static func explain_failure(p_outcome: StringName, p_summary: Dictionary, limits: Dictionary = {}) -> Dictionary:
	var reasons: Array[String] = []
	var tips: Array[String] = []
	var heading: String = "Level not completed"
	var lead: String = ""
	var has_chaos: bool = p_summary.has("chaos") and bool(p_summary.get("entropy_enabled", true))
	var chaos: float = _number(p_summary, "chaos", 50.0)
	var turns_played: int = int(_number(p_summary, "turns_played", 0.0))
	var turns_total: int = int(_number(p_summary, "turns_total", 0.0))
	var lost: int = int(_number(p_summary, "lost_total", 0.0))
	var zone_min: float = _number(limits, "equilibrium_min", GameTypes.DEFAULT_EQUILIBRIUM_MIN)
	var zone_max: float = _number(limits, "equilibrium_max", GameTypes.DEFAULT_EQUILIBRIUM_MAX)
	var overload_at: float = _number(limits, "overload_threshold", GameTypes.DEFAULT_OVERLOAD_THRESHOLD)
	var stasis_at: float = _number(limits, "stagnation_threshold", GameTypes.DEFAULT_STAGNATION_THRESHOLD)
	var when: String = "at the end of a turn"
	if turns_played > 0 and turns_total > 0:
		when = "when turn %d of %d ended" % [turns_played, turns_total]

	match p_outcome:
		GameTypes.OUTCOME_OVERLOAD:
			heading = "Overload"
			lead = "Chaos took over the grid, so the level ended early."
			if has_chaos:
				reasons.append("Chaos was at %s %s. The level fails as soon as chaos is %s or higher at the end of a turn." % [_percent(chaos), when, _percent(overload_at)])
			else:
				reasons.append("Chaos reached the overload limit of %s at the end of a turn." % _percent(overload_at))
			if lost > 0:
				reasons.append("%s lost on the way. Every lost particle adds chaos." % _plural(lost, "particle was", "particles were"))
			tips.append("Chaos rises with every particle that is emitted, lost, copied by a Multiplier [*] or split by a Divider [/].")
			tips.append("Chaos falls when particles are collected, merged by an Adder [+] or resolved by a Subtractor [-].")
			tips.append("Try guiding more particles into a collector, or place a Subtractor after a Multiplier so the copies are resolved again.")
		GameTypes.OUTCOME_STASIS:
			heading = "Stasis"
			lead = "The grid froze in too much order, so the level ended early."
			if has_chaos:
				reasons.append("Chaos was at %s %s. The level fails as soon as chaos is %s or lower at the end of a turn." % [_percent(chaos), when, _percent(stasis_at)])
			else:
				reasons.append("Chaos fell to the stasis limit of %s at the end of a turn." % _percent(stasis_at))
			tips.append("Collecting particles, merging them with an Adder [+] and resolving them with a Subtractor [-] all lower chaos.")
			tips.append("Keep some energy in the grid: use fewer Adders and Subtractors, or add a Multiplier [*] or a Divider [/], which raise chaos.")
		_:
			if turns_total > 0:
				lead = "All %s were played, but not every goal was met." % _plural(turns_total, "turn", "turns")
			else:
				lead = "The last turn was played, but not every goal was met."
			var zones: Variant = p_summary.get("zones", [])
			var zone_missed: bool = false
			if zones is Array:
				var zone_list: Array = zones
				for entry: Variant in zone_list:
					if not (entry is Dictionary):
						continue
					var zone: Dictionary = entry
					if bool(zone.get("met", false)):
						continue
					zone_missed = true
					reasons.append("The collector in %s received %d of %d density." % [
						_describe_zone(zone), int(_number(zone, "delivered", 0.0)), int(_number(zone, "required", 0.0)),
					])
			if zone_missed:
				tips.append("Check that particles reach each collector and that it accepts their type. A collector counts density, so merging particles with an Adder [+] before they arrive loses nothing.")
			var missing: Variant = p_summary.get("missing_required_combos", [])
			if missing is Array:
				var missing_list: Array = missing
				for combo_id: Variant in missing_list:
					var combo: Dictionary = GameTypes.combo_by_id(StringName(str(combo_id)))
					if combo.is_empty():
						reasons.append("The required combo \"%s\" was not triggered." % str(combo_id))
						continue
					var sequence: PackedInt32Array = PackedInt32Array(combo.get("sequence", []))
					reasons.append("The required combo %s was not triggered." % str(combo.get("name", combo_id)))
					tips.append("For %s, one particle has to pass these operators in this order: %s." % [
						str(combo.get("name", combo_id)), _sequence_text(sequence),
					])
			if has_chaos and chaos > zone_max:
				reasons.append("Chaos ended at %s, above the equilibrium zone of %s to %s." % [_percent(chaos), _percent(zone_min), _percent(zone_max)])
				tips.append("Lower chaos before the last turn ends: collect more particles, merge with an Adder [+] or resolve with a Subtractor [-].")
			elif has_chaos and chaos < zone_min:
				reasons.append("Chaos ended at %s, below the equilibrium zone of %s to %s." % [_percent(chaos), _percent(zone_min), _percent(zone_max)])
				tips.append("Raise chaos before the last turn ends: use fewer Adders and Subtractors, or add a Multiplier [*] or a Divider [/].")
			if lost > 0 and zone_missed:
				reasons.append("%s lost instead of collected." % _plural(lost, "particle was", "particles were"))
			if reasons.is_empty():
				reasons.append("At least one goal of the level was still open when the last turn ended.")
				tips.append("Open the hint during the level to see how the goals can be reached.")
	return {"heading": heading, "lead": lead, "reasons": reasons, "tips": tips}


func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override(&"margin_left", 40)
	margin.add_theme_constant_override(&"margin_right", 40)
	margin.add_theme_constant_override(&"margin_top", 28)
	margin.add_theme_constant_override(&"margin_bottom", 28)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = Shell.make_panel(&"panel")
	panel.name = "Panel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size = Vector2(TEXT_WIDTH + 80.0, 0.0)
	margin.add_child(panel)

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", 10)
	panel.add_child(layout)

	var failure: Dictionary = {}
	if not is_win():
		failure = explain_failure(outcome, summary, _limits())

	var heading_role: StringName = &"accent"
	if outcome == GameTypes.OUTCOME_OVERLOAD:
		heading_role = &"danger"
	elif outcome == GameTypes.OUTCOME_STASIS:
		heading_role = &"stasis"
	elif not is_win():
		heading_role = &"text"
	var heading: Label = Shell.make_label("Level complete" if is_win() else str(failure.get("heading", "")), 40, heading_role)
	heading.name = "Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(heading)

	var level_line: Label = Shell.make_label(_level_title(), 20, &"muted")
	level_line.name = "LevelLine"
	level_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(level_line)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(_scroll)

	var body: VBoxContainer = VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override(&"separation", 10)
	_scroll.add_child(body)

	if is_win():
		_build_win(body)
	else:
		_build_failure(body, failure)
	_build_breakdown(body)
	_build_buttons(layout)


func _build_win(body: VBoxContainer) -> void:
	_star_row = Shell.StarRow.new()
	_star_row.name = "Stars"
	_star_row.total = 3
	_star_row.earned = stars
	_star_row.base_size = 64.0
	_star_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(_star_row)

	_score_label = Shell.make_label(_score_text(score), 36, &"text")
	_score_label.name = "Score"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_score_label)

	var best_text: String = "Best score %s" % Shell.format_score(best_score)
	if score >= best_score and score > 0:
		best_text = "Best score %s. This is your best run." % Shell.format_score(best_score)
	var best_label: Label = Shell.make_label(best_text, 18, &"muted")
	best_label.name = "Best"
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(best_label)

	var star_hint: String = _next_star_text()
	if not star_hint.is_empty():
		body.add_child(_wrapped(star_hint, 16, &"muted", true))

	var level_node: Shell.LevelsScript = Shell.levels()
	var last_level: int = level_node.get_level_count() if level_node != null else GameTypes.LEVEL_COUNT
	if level_number >= last_level:
		var save_node: Shell.SaveScript = Shell.saves()
		var total: int = save_node.total_stars() if save_node != null else 0
		var ending: Label = _wrapped(
			"Equilibrium holds. You have balanced the whole Operator Matrix: all %d levels are complete, with %d of %d stars. Thank you for playing." % [last_level, total, last_level * 3],
			20, &"accent", true)
		ending.name = "Ending"
		body.add_child(ending)
	elif _next_level == 0:
		var waiting: Label = _wrapped(_no_next_text(), 16, &"muted", true)
		waiting.name = "NoNextNote"
		body.add_child(waiting)


func _build_failure(body: VBoxContainer, failure: Dictionary) -> void:
	var lead: Label = _wrapped(str(failure.get("lead", "")), 20, &"text", true)
	lead.name = "Lead"
	body.add_child(lead)

	var reasons: Array = failure.get("reasons", [])
	if not reasons.is_empty():
		body.add_child(Shell.make_label("What happened", 18, &"accent"))
		for i: int in reasons.size():
			var reason: Label = _wrapped(str(reasons[i]), 17, &"text", false)
			reason.name = "Reason%d" % (i + 1)
			body.add_child(reason)
	var tips: Array = failure.get("tips", [])
	if not tips.is_empty():
		body.add_child(Shell.make_label("What to try", 18, &"accent"))
		for i: int in tips.size():
			var tip: Label = _wrapped(str(tips[i]), 17, &"text", false)
			tip.name = "Tip%d" % (i + 1)
			body.add_child(tip)

	_score_label = Shell.make_label("%s. Best score %s." % [_score_text(score), Shell.format_score(best_score)], 16, &"muted")
	_score_label.name = "Score"
	body.add_child(_score_label)


## Numbers from the summary, as two columns. Skipped without a summary.
func _build_breakdown(body: VBoxContainer) -> void:
	var rows: Array[PackedStringArray] = breakdown_rows(summary)
	if rows.is_empty():
		return
	var title: Label = Shell.make_label("Breakdown", 18, &"accent")
	title.name = "BreakdownTitle"
	body.add_child(title)
	var grid: GridContainer = GridContainer.new()
	grid.name = "Breakdown"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 4)
	body.add_child(grid)
	for row: PackedStringArray in rows:
		var key_label: Label = Shell.make_label(row[0], 16, &"muted")
		key_label.custom_minimum_size = Vector2(220.0, 0.0)
		grid.add_child(key_label)
		var value_label: Label = Shell.make_label(row[1], 16, &"text")
		value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value_label.custom_minimum_size = Vector2(TEXT_WIDTH - 244.0, 0.0)
		grid.add_child(value_label)


## [label, value] pairs describing a GameSession summary (empty when the
## summary is empty).
static func breakdown_rows(p_summary: Dictionary) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	if p_summary.is_empty():
		return rows
	var turns_total: int = int(_number(p_summary, "turns_total", 0.0))
	if turns_total > 0:
		rows.append(PackedStringArray(["Turns played", "%d of %d" % [int(_number(p_summary, "turns_played", 0.0)), turns_total]]))
	var turn_scores: Variant = p_summary.get("turn_scores", [])
	if turn_scores is Array:
		var score_list: Array = turn_scores
		if not score_list.is_empty():
			var parts: PackedStringArray = PackedStringArray()
			for value: Variant in score_list:
				parts.append(Shell.format_score(int(_number({"v": value}, "v", 0.0))))
			rows.append(PackedStringArray(["Score per turn", " + ".join(parts)]))
	if p_summary.has("collected_total"):
		rows.append(PackedStringArray(["Particles collected", str(int(_number(p_summary, "collected_total", 0.0)))]))
	if p_summary.has("lost_total"):
		rows.append(PackedStringArray(["Particles lost", str(int(_number(p_summary, "lost_total", 0.0)))]))
	var perfect: int = int(_number(p_summary, "perfect_turns", 0.0))
	if perfect > 0:
		rows.append(PackedStringArray(["Perfect turns", "%d (+%d each)" % [perfect, GameTypes.PERFECT_TURN_BONUS]]))
	var combos: Variant = p_summary.get("combos", [])
	if combos is Array:
		var combo_list: Array = combos
		var counts: Dictionary = {}
		for combo_name: Variant in combo_list:
			counts[str(combo_name)] = int(counts.get(str(combo_name), 0)) + 1
		var combo_parts: PackedStringArray = PackedStringArray()
		for combo_name: String in counts:
			var times: int = counts[combo_name]
			combo_parts.append(combo_name if times == 1 else "%s x%d" % [combo_name, times])
		if not combo_parts.is_empty():
			rows.append(PackedStringArray(["Combos", ", ".join(combo_parts)]))
	var efficiency: int = int(_number(p_summary, "efficiency_bonus", 0.0))
	if efficiency > 0:
		rows.append(PackedStringArray(["Unused operators", "+%s" % Shell.format_score(efficiency)]))
	var near_miss: int = int(_number(p_summary, "near_miss_bonus", 0.0))
	if near_miss > 0:
		rows.append(PackedStringArray(["Near-miss bonus", "+%s" % Shell.format_score(near_miss)]))
	if p_summary.has("chaos") and bool(p_summary.get("entropy_enabled", false)):
		var chaos: float = _number(p_summary, "chaos", 0.0)
		rows.append(PackedStringArray(["Final chaos", "%s (order %s)" % [_percent(chaos), _percent(100.0 - chaos)]]))
	var zones: Variant = p_summary.get("zones", [])
	if zones is Array:
		var zone_list: Array = zones
		var zone_parts: PackedStringArray = PackedStringArray()
		for entry: Variant in zone_list:
			if entry is Dictionary:
				var zone: Dictionary = entry
				zone_parts.append("%d of %d" % [int(_number(zone, "delivered", 0.0)), int(_number(zone, "required", 0.0))])
		if not zone_parts.is_empty():
			rows.append(PackedStringArray(["Density delivered", ", ".join(zone_parts)]))
	return rows


func _build_buttons(layout: VBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Buttons"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 16)
	layout.add_child(row)

	if is_win() and _next_level > 0:
		_next_button = Shell.make_button("Next level", &"primary", "Starts level %d, %s." % [_next_level, _name_of(_next_level)])
		_next_button.name = "NextButton"
		_next_button.custom_minimum_size = Vector2(180.0, 48.0)
		_next_button.pressed.connect(_on_next)
		row.add_child(_next_button)

	_retry_button = Shell.make_button("Retry", &"button" if is_win() else &"primary", "Plays level %d again." % level_number)
	_retry_button.name = "RetryButton"
	_retry_button.custom_minimum_size = Vector2(150.0, 48.0)
	_retry_button.pressed.connect(_on_retry)
	row.add_child(_retry_button)

	_levels_button = Shell.make_button("Level select", &"button", "Returns to the level select.")
	_levels_button.name = "LevelSelectButton"
	_levels_button.custom_minimum_size = Vector2(180.0, 48.0)
	_levels_button.pressed.connect(handle_back)
	row.add_child(_levels_button)


func _link_focus() -> void:
	var order: Array[Control] = []
	if _next_button != null:
		order.append(_next_button)
	order.append(_retry_button)
	order.append(_levels_button)
	Shell.link_row(order, true)
	for control: Control in order:
		control.focus_neighbor_top = control.get_path_to(control)
		control.focus_neighbor_bottom = control.get_path_to(control)
	if _next_button != null:
		Shell.focus_silently(_next_button)
	elif is_win():
		Shell.focus_silently(_levels_button)
	else:
		Shell.focus_silently(_retry_button)


## Stars pop in one after another and the score counts up; with reduced
## motion (or nothing to animate) the final state is shown at once.
func _play_intro() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if not is_win():
		return
	_star_row.reveal = 3.0
	_score_label.text = _score_text(score)
	if Shell.is_reduced_motion() or stars <= 0:
		return
	_star_row.reveal = 0.0
	_score_label.text = _score_text(0)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_star_row, ^"reveal", float(stars), STAR_SEC * float(stars)).set_delay(0.15)
	_tween.tween_method(_set_counted_score, 0.0, float(score), COUNT_SEC).set_delay(0.15)


func _set_counted_score(value: float) -> void:
	_score_label.text = _score_text(roundi(value))


func _finish_intro() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if is_win():
		_star_row.reveal = 3.0
		_score_label.text = _score_text(score)


func _find_next_level() -> int:
	var level_node: Shell.LevelsScript = Shell.levels()
	var save_node: Shell.SaveScript = Shell.saves()
	if level_node == null or save_node == null:
		return 0
	var candidate: int = level_number + 1
	if candidate > level_node.get_level_count():
		return 0
	if not level_node.has_level(candidate) or not save_node.is_unlocked(candidate):
		return 0
	return candidate


func _no_next_text() -> String:
	var level_node: Shell.LevelsScript = Shell.levels()
	if level_node != null and not level_node.has_level(level_number + 1):
		return "Level %d is not available yet. More levels are coming soon." % (level_number + 1)
	return "Level %d is still locked." % (level_number + 1)


func _next_star_text() -> String:
	if stars >= 3:
		return "Top rating: 3 of 3 stars."
	var key: String = "star_3" if stars == 2 else "star_2"
	var threshold: int = int(_number(summary, key, 0.0))
	if threshold <= 0:
		return ""
	return "%d of 3 stars. The next star needs %s points." % [stars, Shell.format_score(threshold)]


func _name_of(n: int) -> String:
	var level_node: Shell.LevelsScript = Shell.levels()
	var meta: Dictionary = level_node.get_level_meta(n) if level_node != null else {}
	return str(meta.get("name", "Level %d" % n))


func _level_title() -> String:
	var level_name: String = str(summary.get("level_name", ""))
	if level_name.is_empty():
		level_name = _name_of(level_number)
	return "Level %d: %s" % [level_number, level_name]


## The entropy limits of this level (game defaults when the level has no
## entropy block or cannot be read).
func _limits() -> Dictionary:
	var limits: Dictionary = {}
	var level_node: Shell.LevelsScript = Shell.levels()
	if level_node == null or not level_node.has_level(level_number):
		return limits
	var level: LevelData = level_node.load_level(level_number)
	if level == null or not level.entropy_enabled:
		return limits
	limits["equilibrium_min"] = level.equilibrium_min
	limits["equilibrium_max"] = level.equilibrium_max
	limits["overload_threshold"] = level.overload_threshold
	limits["stagnation_threshold"] = level.stagnation_threshold
	return limits


func _announcement() -> String:
	if is_win():
		var text: String = "Level complete. %s. %s. %d of 3 stars." % [_level_title(), _score_text(score), stars]
		if _next_button == null and level_number >= GameTypes.LEVEL_COUNT:
			text += " You have completed the final level."
		return text
	var failure: Dictionary = explain_failure(outcome, summary, _limits())
	var parts: PackedStringArray = PackedStringArray([str(failure.get("heading", "")) + ".", _level_title() + ".", str(failure.get("lead", ""))])
	var reasons: Array = failure.get("reasons", [])
	for reason: Variant in reasons:
		parts.append(str(reason))
	var tips: Array = failure.get("tips", [])
	for tip: Variant in tips:
		parts.append(str(tip))
	return " ".join(parts)


func _wrapped(text: String, base_size: int, role: StringName, centered: bool) -> Label:
	var label: Label = Shell.make_label(text, base_size, role)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 0.0)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func _score_text(value: int) -> String:
	return "Score %s" % Shell.format_score(value)


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value)


static func _plural(count: int, one: String, many: String) -> String:
	return "%d %s" % [count, one if count == 1 else many]


## "row 5, column 1 (accepts red)" for a zone_progress() entry; rows and
## columns count from 1.
static func _describe_zone(zone: Dictionary) -> String:
	var where: String = "the grid"
	var pos: Variant = zone.get("pos")
	if pos is Vector2i:
		var cell: Vector2i = pos
		where = "row %d, column %d" % [cell.y + 1, cell.x + 1]
	var accepts: Variant = zone.get("accepts", [])
	if accepts is Array:
		var accept_list: Array = accepts
		if accept_list.is_empty() or accept_list.size() >= GameTypes.PARTICLE_TYPE_NAMES.size():
			return "%s (accepts any type)" % where
		var names: PackedStringArray = PackedStringArray()
		for type: Variant in accept_list:
			names.append(GameTypes.particle_type_name(int(_number({"v": type}, "v", -1.0))).to_lower())
		return "%s (accepts %s)" % [where, " and ".join(names)]
	return where


## "Divider [/], then Adder [+], then Subtractor [-]".
static func _sequence_text(sequence: PackedInt32Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for op_type: int in sequence:
		parts.append("%s [%s]" % [GameTypes.op_name(op_type), GameTypes.op_symbol(op_type)])
	return ", then ".join(parts)


## Numeric value of `source[key]`, `fallback` when missing or not a number.
static func _number(source: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = source.get(key, fallback)
	if value is int or value is float:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	Shell.style_tree(self)
	if key == Shell.SettingsScript.SETTING_REDUCED_MOTION and Shell.is_reduced_motion():
		_finish_intro()


func _on_next() -> void:
	if _next_level > 0:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": _next_level})


func _on_retry() -> void:
	Shell.go_to(Shell.SCREEN_GAME, {"level_number": level_number})
