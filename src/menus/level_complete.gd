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
##   analysis: Dictionary  AttemptAnalysis.analyse_session() of this attempt;
##                         optional (spec 15.11). With it, every result short
##                         of a full score gets a "What went wrong" section and
##                         a 3-star win the line "No mistakes."
##   timing: Dictionary    WaveClock.summary() of this attempt; optional (spec
##                         15.14). With it, a "Time" section lists the
##                         planning + replay time of every wave and the total
##                         (grid "WaveTimes", WaveClock.result_rows()).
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
## Buttons: the main action is larger, primary-styled, exactly centred and
## has the first focus: Next level on a win with an unlocked next level,
## Retry otherwise (failure, no next level, level 25). When it fits, the
## first two other buttons sit left and right of it in two equal slots
## (Retry | Next level | Level select); the rest, or all of them when that
## does not fit (narrow window, large font), sit on a centred row below.
## The arrangement follows window resizes and font-scale changes.
##
## What went wrong (with an analysis, any outcome short of 3 stars): the
## mistakes of THIS attempt, most costly first, each with a pictogram, the
## turn, the place in words, what happened and what to try. On a failure it
## replaces the generic "What happened" / "What to try" lists (which stay as
## the fallback without an analysis). "Retry and show my mistakes" (shown
## when the analysis has board markers) starts the level with
## {"level_number", "mistakes": analysis.markers}, so the board marks the cells.
## Every entry can take keyboard focus and is announced when it does; the
## screen announcement lists them most costly first.
##
## Pattern you missed (spec 15.17; any result short of 3 stars whose
## analysis has a "pattern", AttemptAnalysis / MissedPattern.find()): one
## focusable entry ("MissedPattern") after the mistakes, with the operators of
## the pattern as pictograms in order ("PatternStrip"), its name, about how
## many points it would have added and the kind of arrangement change in
## plain words. It never names a cell or a direction. It is shown even when
## there are no other mistakes, is announced after them, and Up/Down reach it
## like a mistake entry. A 3-star result has none.
##
## Keys: Left/Right move between the buttons in reading order. Up/Down (and Page Up/Down)
## scroll the text when it does not fit; when there are mistake entries,
## Up/Down move through them instead (the text scrolls with the focus) and
## Page Up/Down still scroll. Escape goes to the level select.

const Shell := preload("res://src/main/main.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const MistakePictogram := preload("res://src/ui/mistake_pictogram.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")

const TEXT_WIDTH: float = 720.0
## Margin around the panel and padding inside it (see _build()).
const PAGE_MARGIN: float = 40.0
const PANEL_PADDING: float = 24.0
## The main button (Next level / Retry): larger than the others.
const PRIMARY_FONT: int = 24
const PRIMARY_MIN_SIZE: Vector2 = Vector2(240.0, 60.0)
const BUTTON_GAP: int = 16
## Button arrangements (choose_button_layout()).
const LAYOUT_ROW: StringName = &"row"
const LAYOUT_STACK: StringName = &"stack"
const STAR_SEC: float = 0.35
const COUNT_SEC: float = 0.6

var level_number: int = 0
var outcome: StringName = GameTypes.OUTCOME_INCOMPLETE
var score: int = 0
var stars: int = 0
var best_score: int = 0
var summary: Dictionary = {}
## AttemptAnalysis result of this attempt (empty when none was given).
var analysis: Dictionary = {}
## WaveClock.clean_summary() of the "timing" param ({} = no time rows).
var timing: Dictionary = {}

var _next_level: int = 0
var _scroll: ScrollContainer = null
var _star_row: Shell.StarRow = null
var _score_label: Label = null
var _next_button: Button = null
var _retry_button: Button = null
var _levels_button: Button = null
var _retry_mistakes_button: Button = null
## The main button (_next_button or _retry_button).
var _primary_button: Button = null
## The other buttons, in reading order.
var _side_buttons: Array[Button] = []
var _buttons_box: VBoxContainer = null
var _primary_row: HBoxContainer = null
var _left_slot: HBoxContainer = null
var _right_slot: HBoxContainer = null
var _more_row: HFlowContainer = null
var _button_layout: StringName = &""
var _tween: Tween = null
## The focusable "What went wrong" entries, in ranked order.
var _mistake_rows: Array[PanelContainer] = []
var _pictograms: Array[MistakePictogram] = []
## The operator pictogram strip of "Pattern you missed" (null without one).
var _pattern_strip: Control = null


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
	analysis = clean_analysis(params.get("analysis", {}))
	timing = WaveClock.clean_summary(params.get("timing", {}))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_next_level = _find_next_level()
	_build()
	Shell.style_tree(self)
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	get_viewport().size_changed.connect(_arrange_buttons)
	_arrange_buttons()
	Shell.focus_silently(_primary_button)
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
	if not _mistake_rows.is_empty():
		pass  # Up/Down move the focus through the entries (focus neighbours).
	elif event.is_action_pressed(&"ui_down", true):
		step = 1.0
	elif event.is_action_pressed(&"ui_up", true):
		step = -1.0
	if event.is_action_pressed(&"ui_page_down", true):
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
	margin.add_theme_constant_override(&"margin_left", int(PAGE_MARGIN))
	margin.add_theme_constant_override(&"margin_right", int(PAGE_MARGIN))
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
	_scroll.follow_focus = true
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
	_build_timing(body)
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
	if _has_mistakes() and stars < 3:
		star_hint = ""
	if not star_hint.is_empty():
		body.add_child(_wrapped(star_hint, 16, &"muted", true))
	if stars >= 3 and bool(analysis.get("full_score", false)):
		var clean: Label = _wrapped("No mistakes.", 18, &"accent", true)
		clean.name = "NoMistakes"
		body.add_child(clean)
	elif _has_mistakes():
		_build_mistakes(body)
	if _has_pattern():
		_build_pattern(body)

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

	if _has_mistakes():
		# The specific mistakes of this attempt replace the generic lists.
		_build_mistakes(body)
	else:
		_build_generic_failure(body, failure)
	if _has_pattern():
		_build_pattern(body)

	_score_label = Shell.make_label("%s. Best score %s." % [_score_text(score), Shell.format_score(best_score)], 16, &"muted")
	_score_label.name = "Score"
	body.add_child(_score_label)


## The generic explanation (explain_failure), used without an analysis.
func _build_generic_failure(body: VBoxContainer, failure: Dictionary) -> void:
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


## "What went wrong": the star line, one focusable entry per mistake (most
## costly first), "and N more", and the gap to the best known play per turn.
func _build_mistakes(body: VBoxContainer) -> void:
	var section: VBoxContainer = VBoxContainer.new()
	section.name = "WhatWentWrong"
	section.add_theme_constant_override(&"separation", 8)
	body.add_child(section)
	var title: Label = Shell.make_label("What went wrong", 18, &"accent")
	title.name = "MistakesTitle"
	section.add_child(title)
	var star_text: String = str(analysis.get("star_line", ""))
	if not star_text.is_empty():
		var star_label: Label = _wrapped(star_text, 16, &"muted", false)
		star_label.name = "StarLine"
		section.add_child(star_label)
	var mistakes: Array = analysis.get("mistakes", [])
	for i: int in mistakes.size():
		section.add_child(_mistake_row(i, mistakes.size(), mistakes[i]))
	var more_text: String = str(analysis.get("more_text", ""))
	if not more_text.is_empty():
		var more: Label = _wrapped(more_text, 16, &"muted", false)
		more.name = "MoreMistakes"
		section.add_child(more)
	var gap_text: String = str(analysis.get("turn_gap_text", ""))
	if not gap_text.is_empty():
		var gaps: Label = _wrapped(gap_text, 16, &"muted", false)
		gaps.name = "TurnGaps"
		section.add_child(gaps)


## One entry: pictogram | "Turn 2 - Hit a wall - About 60 points" / what / Try.
func _mistake_row(index: int, total: int, mistake: Dictionary) -> PanelContainer:
	var row: PanelContainer = Shell.make_panel(&"row")
	row.name = "Mistake%d" % (index + 1)
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var blocking: bool = int(mistake.get("stars", 0)) > 0
	var icon: MistakePictogram = MistakePictogram.create(str(mistake.get("kind", "")), _icon_side(), Shell.color(&"danger" if blocking else &"accent"))
	icon.set_meta(&"mistake_role", &"danger" if blocking else &"accent")
	icon.name = "Pictogram"
	line.add_child(icon)
	_pictograms.append(icon)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(texts)
	var head: Label = Shell.make_label(_mistake_head(mistake), 16, &"danger" if blocking else &"accent")
	head.name = "Head"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(head)
	var what: Label = Shell.make_label(str(mistake.get("what", "")), 17, &"text")
	what.name = "What"
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(what)
	var try_text: String = str(mistake.get("try", ""))
	if not try_text.is_empty():
		var tip: Label = Shell.make_label("Try: " + try_text, 16, &"muted")
		tip.name = "Try"
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(tip)
	for label: Label in [head, what]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.accessibility_name = "Mistake %d of %d. %s" % [index + 1, total, mistake_text(mistake)]
	row.focus_entered.connect(_on_mistake_focus.bind(row))
	row.focus_exited.connect(_on_mistake_blur.bind(row))
	_mistake_rows.append(row)
	return row


## "Turn 2 - Hit a wall - About 60 points" (the parts that exist).
static func _mistake_head(mistake: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var turn_text: String = str(mistake.get("turn_text", ""))
	if turn_text.begins_with("on "):
		turn_text = turn_text.substr(3)
	parts.append(turn_text.substr(0, 1).to_upper() + turn_text.substr(1) if not turn_text.is_empty() else "Whole level")
	parts.append(str(mistake.get("label", "")))
	var cost: String = str(mistake.get("cost_text", ""))
	if not cost.is_empty():
		parts.append(cost)
	return " - ".join(parts)


## One mistake as one spoken sentence group (head, what, try).
static func mistake_text(mistake: Dictionary) -> String:
	var text: String = "%s. %s" % [_mistake_head(mistake), str(mistake.get("what", ""))]
	var try_text: String = str(mistake.get("try", ""))
	if not try_text.is_empty():
		text += " Try: " + try_text
	return text


func _icon_side() -> float:
	return roundf(26.0 * Shell.font_scale())


func _on_mistake_focus(row: PanelContainer) -> void:
	row.set_meta(Shell.META_ACTIVE, true)
	Shell.restyle(row)
	Shell.notify_focus()
	if not Shell._silent_focus:
		Shell.announce(row.accessibility_name)


func _on_mistake_blur(row: PanelContainer) -> void:
	row.set_meta(Shell.META_ACTIVE, false)
	Shell.restyle(row)


func _has_mistakes() -> bool:
	var mistakes: Array = analysis.get("mistakes", [])
	return not mistakes.is_empty()


# ----------------------------------------------------------------------------
# Pattern you missed (spec 15.17)
# ----------------------------------------------------------------------------

## True when the result is short of 3 stars and the analysis names a pattern.
func _has_pattern() -> bool:
	if stars >= 3:
		return false
	var pattern: Variant = analysis.get("pattern", {})
	if not (pattern is Dictionary):
		return false
	var found: Dictionary = pattern
	return not found.is_empty() and not str(found.get("name", "")).is_empty()


## The operators of the pattern, in order (OpType values that exist).
func _pattern_sequence() -> Array[int]:
	var sequence: Array[int] = []
	var pattern: Dictionary = analysis.get("pattern", {})
	var given: Variant = pattern.get("sequence", [])
	if given is Array or given is PackedInt32Array:
		for value: Variant in given:
			if (value is int or value is float) and int(value) >= 0 and int(value) < GameTypes.OP_TYPE_COUNT:
				sequence.append(int(value))
	return sequence


## One focusable entry: pictograms | "Pattern you missed" / name / points /
## change. Joins the mistake entries for Up/Down.
func _build_pattern(body: VBoxContainer) -> void:
	var pattern: Dictionary = analysis.get("pattern", {})
	var row: PanelContainer = Shell.make_panel(&"row")
	row.name = "MissedPattern"
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.custom_minimum_size = Vector2(TEXT_WIDTH, 0.0)
	body.add_child(row)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var sequence: Array[int] = _pattern_sequence()
	if not sequence.is_empty():
		_pattern_strip = Control.new()
		_pattern_strip.name = "PatternStrip"
		_pattern_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pattern_strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_pattern_strip.set_meta(&"sequence", sequence)
		_pattern_strip.draw.connect(_draw_pattern_strip)
		_size_pattern_strip()
		line.add_child(_pattern_strip)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(texts)
	var title: Label = Shell.make_label("Pattern you missed", 18, &"accent")
	title.name = "PatternTitle"
	texts.add_child(title)
	var name_label: Label = Shell.make_label(str(pattern.get("name", "")), 17, &"text")
	name_label.name = "PatternName"
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(name_label)
	var points_text: String = str(pattern.get("points_text", ""))
	if not points_text.is_empty():
		var points: Label = Shell.make_label(points_text.substr(0, 1).to_upper() + points_text.substr(1), 16, &"accent")
		points.name = "PatternPoints"
		texts.add_child(points)
	var change: String = str(pattern.get("change", ""))
	if not change.is_empty():
		var change_label: Label = Shell.make_label(change, 16, &"muted")
		change_label.name = "PatternChange"
		change_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(change_label)
	for child: Node in texts.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.accessibility_name = _pattern_spoken()
	row.focus_entered.connect(_on_mistake_focus.bind(row))
	row.focus_exited.connect(_on_mistake_blur.bind(row))
	_mistake_rows.append(row)


## The block as one sentence for screen readers.
func _pattern_spoken() -> String:
	var pattern: Dictionary = analysis.get("pattern", {})
	var text: String = str(pattern.get("text", ""))
	if text.is_empty():
		text = "Pattern you missed: %s." % str(pattern.get("name", ""))
	return text


func _pattern_side() -> float:
	return roundf(40.0 * Shell.font_scale())


func _size_pattern_strip() -> void:
	if _pattern_strip == null or not is_instance_valid(_pattern_strip):
		return
	var sequence: Array[int] = _pattern_strip.get_meta(&"sequence", [] as Array[int])
	var side: float = _pattern_side()
	var count: int = sequence.size()
	_pattern_strip.custom_minimum_size = Vector2(side * float(count) + side * 0.5 * float(maxi(0, count - 1)), side)
	_pattern_strip.queue_redraw()


## Operator tiles without arrows (the pattern never names a direction),
## joined by chevrons that read left to right.
func _draw_pattern_strip() -> void:
	var sequence: Array[int] = _pattern_strip.get_meta(&"sequence", [] as Array[int])
	var side: float = _pattern_side()
	var gap: float = side * 0.5
	var ink: Color = Shell.color(&"muted")
	for i: int in sequence.size():
		var x: float = float(i) * (side + gap)
		OperatorView.draw_operator(_pattern_strip, Rect2(x, 0.0, side, side), sequence[i], Vector2i.ZERO)
		if i + 1 < sequence.size():
			var mid: Vector2 = Vector2(x + side + gap * 0.5, side * 0.5)
			var arm: float = gap * 0.28
			_pattern_strip.draw_polyline(PackedVector2Array([
				mid + Vector2(-arm, -arm * 1.3), mid + Vector2(arm, 0.0), mid + Vector2(-arm, arm * 1.3)]), ink, maxf(2.0, side * 0.07))


## A copy of `value` that is safe to read: {} unless it is a Dictionary, and
## only the Dictionary entries of "mistakes" and "markers" are kept.
static func clean_analysis(value: Variant) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var given: Dictionary = value
	var clean: Dictionary = given.duplicate(true)
	for key: String in ["mistakes", "markers"]:
		var kept: Array = []
		var entries: Variant = given.get(key, [])
		if entries is Array:
			for entry: Variant in entries:
				if entry is Dictionary:
					kept.append(entry)
		clean[key] = kept
	return clean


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


## Planning + replay time per wave and the total (spec 15.14), laid out like
## the breakdown. Skipped without timing.
func _build_timing(body: VBoxContainer) -> void:
	var rows: Array[PackedStringArray] = WaveClock.result_rows(timing)
	if rows.is_empty():
		return
	var title: Label = Shell.make_label("Time", 18, &"accent")
	title.name = "WaveTimesTitle"
	body.add_child(title)
	var grid: GridContainer = GridContainer.new()
	grid.name = "WaveTimes"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	grid.add_theme_constant_override(&"v_separation", 4)
	body.add_child(grid)
	for index: int in rows.size():
		var row: PackedStringArray = rows[index]
		var total_row: bool = index == rows.size() - 1
		var key_label: Label = Shell.make_label(row[0], 16, &"text" if total_row else &"muted")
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


## The buttons: the main action (Next level on a win when the next level is
## unlocked, Retry otherwise) is larger, primary-styled and exactly centred
## on its own row; the others sit symmetrically beside it or below it (see
## choose_button_layout() and _arrange_buttons()).
func _build_buttons(layout: VBoxContainer) -> void:
	_buttons_box = VBoxContainer.new()
	_buttons_box.name = "Buttons"
	_buttons_box.add_theme_constant_override(&"separation", 12)
	layout.add_child(_buttons_box)
	_primary_row = HBoxContainer.new()
	_primary_row.name = "PrimaryRow"
	_primary_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_primary_row.add_theme_constant_override(&"separation", BUTTON_GAP)
	_buttons_box.add_child(_primary_row)
	# Two equal side slots keep the main button in the middle whatever sits
	# beside it.
	_left_slot = HBoxContainer.new()
	_left_slot.name = "LeftSlot"
	_left_slot.alignment = BoxContainer.ALIGNMENT_END
	_left_slot.add_theme_constant_override(&"separation", BUTTON_GAP)
	_primary_row.add_child(_left_slot)
	# A flow row below: at large font sizes the buttons wrap instead of
	# overflowing.
	_more_row = HFlowContainer.new()
	_more_row.name = "MoreButtons"
	_more_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_more_row.add_theme_constant_override(&"h_separation", BUTTON_GAP)
	_more_row.add_theme_constant_override(&"v_separation", 10)

	var next_first: bool = is_win() and _next_level > 0
	if next_first:
		_next_button = Shell.make_button("Next level", &"primary", "Starts level %d, %s." % [_next_level, _name_of(_next_level)])
		_next_button.name = "NextButton"
		_next_button.pressed.connect(_on_next)

	_retry_button = Shell.make_button("Retry", &"button" if next_first else &"primary", "Plays level %d again." % level_number)
	_retry_button.name = "RetryButton"
	_retry_button.custom_minimum_size = Vector2(150.0, 48.0)
	_retry_button.pressed.connect(_on_retry)

	var markers: Array = analysis.get("markers", [])
	if not markers.is_empty() and not bool(analysis.get("full_score", false)):
		_retry_mistakes_button = Shell.make_button("Retry and show my mistakes", &"button",
				"Plays level %d again and marks the cells where this attempt went wrong." % level_number)
		_retry_mistakes_button.name = "RetryMistakesButton"
		_retry_mistakes_button.custom_minimum_size = Vector2(150.0, 48.0)
		_retry_mistakes_button.pressed.connect(_on_retry_with_mistakes)

	_levels_button = Shell.make_button("Level select", &"button", "Returns to the level select.")
	_levels_button.name = "LevelSelectButton"
	_levels_button.custom_minimum_size = Vector2(150.0, 48.0)
	_levels_button.pressed.connect(handle_back)

	_primary_button = _next_button if next_first else _retry_button
	_primary_button.set_meta(Shell.META_FONT, PRIMARY_FONT)
	_primary_button.custom_minimum_size = PRIMARY_MIN_SIZE
	_primary_row.add_child(_primary_button)
	_right_slot = HBoxContainer.new()
	_right_slot.name = "RightSlot"
	_right_slot.alignment = BoxContainer.ALIGNMENT_BEGIN
	_right_slot.add_theme_constant_override(&"separation", BUTTON_GAP)
	_primary_row.add_child(_right_slot)
	_buttons_box.add_child(_more_row)

	# The others, in reading order: beside the main button the first goes
	# left and the second right; the rest go below.
	_side_buttons.clear()
	if next_first:
		_side_buttons.append(_retry_button)
		_side_buttons.append(_levels_button)
		if _retry_mistakes_button != null:
			_side_buttons.append(_retry_mistakes_button)
	else:
		if _retry_mistakes_button != null:
			_side_buttons.append(_retry_mistakes_button)
		_side_buttons.append(_levels_button)
	for button: Button in _side_buttons:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_more_row.add_child(button)


## How the buttons are arranged: LAYOUT_ROW puts the first two `side_widths`
## left and right of the main button (both slots as wide as the wider one,
## so the main button stays centred) when that fits in `available` pixels;
## LAYOUT_STACK puts every other button on a centred row below it.
static func choose_button_layout(primary_width: float, side_widths: PackedFloat32Array, available: float, gap: float = float(BUTTON_GAP)) -> StringName:
	if side_widths.size() < 2:
		return LAYOUT_STACK
	var side: float = maxf(side_widths[0], side_widths[1])
	if side * 2.0 + primary_width + gap * 2.0 <= available:
		return LAYOUT_ROW
	return LAYOUT_STACK


## The current arrangement (LAYOUT_ROW or LAYOUT_STACK).
func button_layout() -> StringName:
	return _button_layout


## The main button (Next level, or Retry): centred, focused first.
func primary_button() -> Button:
	return _primary_button


## Places the side buttons for the current width and font scale (called
## after building, after a settings change and when the window resizes) and
## links the focus order again. Keeps the focus where it was.
func _arrange_buttons() -> void:
	if _primary_button == null or not is_inside_tree():
		return
	var widths: PackedFloat32Array = PackedFloat32Array()
	for button: Button in _side_buttons:
		widths.append(button.get_combined_minimum_size().x)
	var available: float = get_viewport_rect().size.x - 2.0 * PAGE_MARGIN - 2.0 * PANEL_PADDING
	var wanted: StringName = choose_button_layout(_primary_button.get_combined_minimum_size().x, widths, available)
	var focused: Control = get_viewport().gui_get_focus_owner()
	for button: Button in _side_buttons:
		var parent: Node = button.get_parent()
		if parent != null:
			parent.remove_child(button)
	var side_width: float = 0.0
	if wanted == LAYOUT_ROW:
		side_width = maxf(widths[0], widths[1])
		_left_slot.add_child(_side_buttons[0])
		_right_slot.add_child(_side_buttons[1])
		for i: int in range(2, _side_buttons.size()):
			_more_row.add_child(_side_buttons[i])
	else:
		for button: Button in _side_buttons:
			_more_row.add_child(button)
	_left_slot.custom_minimum_size = Vector2(side_width, 0.0)
	_right_slot.custom_minimum_size = Vector2(side_width, 0.0)
	_left_slot.visible = wanted == LAYOUT_ROW
	_right_slot.visible = wanted == LAYOUT_ROW
	_more_row.visible = _more_row.get_child_count() > 0
	_button_layout = wanted
	_link_focus()
	if focused != null and is_instance_valid(focused) and focused is Button and _side_buttons.has(focused as Button):
		Shell.focus_silently(focused)


## Buttons in reading order: the main row left to right, then the row below.
func _button_order() -> Array[Control]:
	var order: Array[Control] = []
	for child: Node in _left_slot.get_children():
		order.append(child as Control)
	order.append(_primary_button)
	for child: Node in _right_slot.get_children():
		order.append(child as Control)
	for child: Node in _more_row.get_children():
		order.append(child as Control)
	return order


## Left/Right walk the buttons in reading order (wrapping). Down from the
## main row goes to the row below, Up from there to the main button, Up from
## the main row to the last mistake entry (if any); the entries form a
## column whose Down end comes back to the main button.
func _link_focus() -> void:
	var order: Array[Control] = _button_order()
	Shell.link_row(order, true)
	var main_row: Array[Control] = []
	for control: Control in order:
		if control.get_parent() != _more_row:
			main_row.append(control)
	var below: Control = _more_row.get_child(0) as Control if _more_row.get_child_count() > 0 else null
	var above: Control = _mistake_rows[_mistake_rows.size() - 1] if not _mistake_rows.is_empty() else null
	for control: Control in order:
		if main_row.has(control):
			control.focus_neighbor_top = control.get_path_to(above if above != null else control)
			control.focus_neighbor_bottom = control.get_path_to(below if below != null else control)
		else:
			control.focus_neighbor_top = control.get_path_to(_primary_button)
			control.focus_neighbor_bottom = control.get_path_to(control)
	for i: int in _mistake_rows.size():
		var entry: Control = _mistake_rows[i]
		var up: Control = _mistake_rows[i - 1] if i > 0 else entry
		var down: Control = _mistake_rows[i + 1] if i + 1 < _mistake_rows.size() else _primary_button
		entry.focus_neighbor_top = entry.get_path_to(up)
		entry.focus_neighbor_bottom = entry.get_path_to(down)
		entry.focus_neighbor_left = entry.get_path_to(entry)
		entry.focus_neighbor_right = entry.get_path_to(entry)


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
		if stars >= 3 and bool(analysis.get("full_score", false)):
			text += " No mistakes."
		elif _has_mistakes():
			text += " " + _mistakes_announcement()
		if _has_pattern():
			text += " " + _pattern_spoken()
		return text
	var failure: Dictionary = explain_failure(outcome, summary, _limits())
	var parts: PackedStringArray = PackedStringArray([str(failure.get("heading", "")) + ".", _level_title() + ".", str(failure.get("lead", ""))])
	if _has_mistakes():
		parts.append(_mistakes_announcement())
		if _has_pattern():
			parts.append(_pattern_spoken())
		return " ".join(parts)
	var reasons: Array = failure.get("reasons", [])
	for reason: Variant in reasons:
		parts.append(str(reason))
	var tips: Array = failure.get("tips", [])
	for tip: Variant in tips:
		parts.append(str(tip))
	if _has_pattern():
		parts.append(_pattern_spoken())
	return " ".join(parts)


## "What went wrong, most costly first. 1: ... 2: ... And 2 more smaller mistakes."
func _mistakes_announcement() -> String:
	var parts: PackedStringArray = PackedStringArray(["What went wrong, most costly first."])
	var star_text: String = str(analysis.get("star_line", ""))
	if not star_text.is_empty():
		parts.append(star_text)
	var mistakes: Array = analysis.get("mistakes", [])
	for i: int in mistakes.size():
		parts.append("%d: %s" % [i + 1, mistake_text(mistakes[i])])
	var more_text: String = str(analysis.get("more_text", ""))
	if not more_text.is_empty():
		parts.append(more_text)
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
	_arrange_buttons()
	for icon: MistakePictogram in _pictograms:
		if is_instance_valid(icon):
			var role: StringName = icon.get_meta(&"mistake_role", &"accent")
			icon.color = Shell.color(role)
			icon.custom_minimum_size = Vector2(_icon_side(), _icon_side())
	_size_pattern_strip()
	if key == Shell.SettingsScript.SETTING_REDUCED_MOTION and Shell.is_reduced_motion():
		_finish_intro()


func _on_next() -> void:
	if _next_level > 0:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": _next_level})


func _on_retry() -> void:
	Shell.go_to(Shell.SCREEN_GAME, {"level_number": level_number})


## Retry with the board marking where this attempt went wrong (plain data).
func _on_retry_with_mistakes() -> void:
	var markers: Array = analysis.get("markers", [])
	Shell.go_to(Shell.SCREEN_GAME, {"level_number": level_number, "mistakes": markers.duplicate(true)})
