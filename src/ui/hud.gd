extends Control
## The game screen's HUD (scene: hud.tscn): a side panel on the right with
## the level name and turn counter (LevelInfo), score and combo multiplier
## (ScoreDisplay), the entropy gauge (EntropyGauge, hidden on levels without
## entropy), the upcoming wave (WavePreview), per-collector progress, a status
## line, the operator tray (OperatorTray) with Rotate / Remove, and the Pulse,
## Hint, Restart, Menu and Settings buttons, plus a "Hide mistakes" /
## "Show mistakes" toggle (MistakesButton) that is only visible while the
## board marks the mistakes of the last attempt (spec 15.11,
## set_mistakes_available(); it emits mistakes_toggled).
##
##     const Hud := preload("res://src/ui/hud.gd")
##
## The HUD only shows values and reports button presses through signals; the
## board (game_board.gd) owns the game state and calls the set_* methods.
## Everything is built in code in _ready(). Fonts and colours come from
## theme_palette.gd; call apply_theme() after a settings change.
##
## Button labels and descriptions name the keys as they are bound right now
## ("Rotate (R)", "Shortcut: X, Delete or Backspace."): refresh_key_hints()
## reads them from KeyBindings. It runs when the HUD is built and whenever
## the mode changes; call it after the bindings change.

signal pulse_pressed()
signal hint_pressed()
signal restart_pressed()
signal menu_pressed()
signal settings_pressed()
## A tray button was pressed (GameTypes.OpType).
signal operator_chosen(op_type: int)
signal rotate_pressed()
signal remove_pressed()
## The mistakes toggle was pressed; `shown` is the new state.
signal mistakes_toggled(shown: bool)

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const WavePreview := preload("res://src/ui/wave_preview.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

## Plan phase: everything enabled, the main button says "Pulse".
const MODE_PLAN: StringName = &"plan"
## Cascade replay: the tray is locked, the main button says "Skip".
const MODE_REPLAY: StringName = &"replay"
## Level over or failed to load: tray and main button disabled.
const MODE_LOCKED: StringName = &"locked"

const PANEL_MIN_WIDTH: float = 340.0
const PANEL_MAX_WIDTH: float = 440.0

var entropy_gauge: EntropyGauge = null
var wave_preview: WavePreview = null
var operator_tray: OperatorTray = null
var score_display: ScoreDisplay = null
var pulse_button: Button = null
var hint_button: Button = null
var restart_button: Button = null
var menu_button: Button = null
var settings_button: Button = null
var rotate_button: Button = null
var remove_button: Button = null
## Shows / hides the mistake markers; hidden when the board has none.
var mistakes_button: Button = null

var _panel: PanelContainer = null
var _level_label: Label = null
var _turn_label: Label = null
var _status_label: Label = null
var _zones_box: VBoxContainer = null
var _zones: Array[Dictionary] = []
var _mode: StringName = MODE_PLAN
var _status_is_error: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_layout_panel()
	set_mode(MODE_PLAN)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _panel != null:
		_layout_panel()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Width of the side panel in pixels for the current HUD size. The board keeps
## the grid out of this strip.
func panel_width() -> float:
	return panel_width_for(size.x)


## Width the side panel takes on a screen that is `total_width` pixels wide
## (usable before the HUD itself has been laid out).
static func panel_width_for(total_width: float) -> float:
	var wanted: float = clampf(total_width * 0.3, PANEL_MIN_WIDTH, PANEL_MAX_WIDTH)
	return minf(wanted, maxf(120.0, total_width * 0.5))


## "Level 7: The Perfect Loop" plus the world name underneath.
func set_level_title(number: int, level_name: String, world_name: String = "") -> void:
	var title: String = "Level %d: %s" % [number, level_name]
	_level_label.text = title
	_level_label.accessibility_name = title if world_name.is_empty() else "%s. World: %s." % [title, world_name]
	_level_label.tooltip_text = world_name


## "Turn 3/8" (1-based).
func set_turn(current: int, total: int) -> void:
	_turn_label.text = "Turn %d/%d" % [current, total]
	_turn_label.accessibility_name = "Turn %d of %d" % [current, total]


## Per-collector progress: the Array from GameSession.zone_progress()
## ({zone_index, pos, accepts, delivered, required, met}).
func set_zones(progress: Array[Dictionary]) -> void:
	var rebuild: bool = progress.size() != _zones.size()
	_zones = progress.duplicate()
	if rebuild:
		for child: Node in _zones_box.get_children():
			_zones_box.remove_child(child)
			child.queue_free()
		for index: int in _zones.size():
			var row: Control = Control.new()
			row.name = "Zone%d" % (index + 1)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.draw.connect(_draw_zone_row.bind(row, index))
			_zones_box.add_child(row)
	_size_zone_rows()
	var parts: PackedStringArray = PackedStringArray()
	for zone: Dictionary in _zones:
		parts.append(_zone_text(zone))
	_zones_box.accessibility_name = "Collectors: %s." % "; ".join(parts)
	_zones_box.accessibility_description = "Density that each collector still needs to win the level."
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).queue_redraw()


## One line of feedback under the info block ("Adder armed...", "Cannot place
## here: cell is a wall").
func set_status(text: String, is_error: bool = false) -> void:
	_status_is_error = is_error
	_status_label.text = text
	_status_label.accessibility_name = text
	ThemePalette.style_label(_status_label, 14, ThemePalette.danger() if is_error else ThemePalette.text_dim())


## MODE_PLAN, MODE_REPLAY or MODE_LOCKED.
func set_mode(mode: StringName) -> void:
	_mode = mode
	var plan: bool = mode == MODE_PLAN
	operator_tray.set_locked(not plan)
	hint_button.disabled = not plan
	pulse_button.disabled = mode == MODE_LOCKED
	refresh_key_hints()
	if not plan:
		set_edit_enabled(false)


## Rewrites every label and description that names a key from the current
## bindings. An action without a key gets no "(key)" and no "Shortcut:".
func refresh_key_hints() -> void:
	if pulse_button == null:
		return
	if _mode == MODE_REPLAY:
		# Confirm (Space, Enter) and the pulse key both skip.
		pulse_button.text = with_key("Skip", KeyBindings.display_label(KEY_SPACE))
		pulse_button.accessibility_name = "Skip the cascade animation"
		pulse_button.accessibility_description = "Finishes the replay of this turn at once.%s" % shortcut_text(KeyBindings.ACCEPT)
	else:
		pulse_button.text = with_key("Pulse", KeyBindings.label(KeyBindings.PULSE))
		pulse_button.accessibility_name = "Start pulse"
		pulse_button.accessibility_description = "Emits the wave and runs the cascade for this turn.%s" % shortcut_text(KeyBindings.PULSE)
	rotate_button.text = with_key("Rotate", KeyBindings.label(KeyBindings.ROTATE))
	rotate_button.accessibility_description = "Turns the selected operator clockwise.%s" % shortcut_text(KeyBindings.ROTATE)
	remove_button.text = with_key("Remove", KeyBindings.label(KeyBindings.REMOVE))
	remove_button.accessibility_description = "Returns the selected operator to the tray.%s" % shortcut_text(KeyBindings.REMOVE)
	hint_button.text = with_key("Hint", KeyBindings.label(KeyBindings.HINT))
	hint_button.accessibility_description = "Shows the hint for this level.%s" % shortcut_text(KeyBindings.HINT)
	restart_button.accessibility_description = "Starts this level again.%s" % shortcut_text(KeyBindings.RESTART)
	menu_button.accessibility_description = "Back to the level select screen.%s" % shortcut_text(KeyBindings.BACK)
	for button: Button in [pulse_button, rotate_button, remove_button, hint_button, restart_button, menu_button]:
		button.tooltip_text = button.accessibility_description
	operator_tray.refresh_key_hints()


## "Rotate (R)", or just "Rotate" when `key` is empty.
static func with_key(text: String, key: String) -> String:
	return text if key.is_empty() else "%s (%s)" % [text, key]


## " Shortcut: X, Delete or Backspace." for the current keys of `action`, ""
## when it has none.
static func shortcut_text(action: StringName) -> String:
	var keys: String = KeyBindings.keys_text(action)
	return "" if keys.is_empty() else " Shortcut: %s." % keys


## Enables Rotate / Remove (an operator is selected or under the cursor).
func set_edit_enabled(enabled: bool) -> void:
	var allow: bool = enabled and _mode == MODE_PLAN
	rotate_button.disabled = not allow
	remove_button.disabled = not allow


## Shows the mistakes toggle when `available` (the board marks the mistakes of
## the last attempt) with the state `shown`, and hides it otherwise.
func set_mistakes_available(available: bool, shown: bool) -> void:
	mistakes_button.visible = available
	mistakes_button.set_pressed_no_signal(shown)
	_refresh_mistakes_button()


## True while the toggle is visible and set to show the markers.
func mistakes_shown() -> bool:
	return mistakes_button.visible and mistakes_button.button_pressed


func _refresh_mistakes_button() -> void:
	var shown: bool = mistakes_button.button_pressed
	mistakes_button.text = "Hide mistakes" if shown else "Show mistakes"
	mistakes_button.accessibility_name = "Mistake markers: %s" % ("shown" if shown else "hidden")
	mistakes_button.accessibility_description = "Shows or hides the marks on the cells where your last attempt went wrong."
	mistakes_button.tooltip_text = mistakes_button.accessibility_description


func _on_mistakes_toggled(shown: bool) -> void:
	_refresh_mistakes_button()
	mistakes_toggled.emit(shown)


## Shows or hides the entropy gauge (levels with "entropy": null have none).
func set_entropy_visible(shown: bool) -> void:
	entropy_gauge.visible = shown


## First control of the Tab order after the grid (the first tray button).
func first_focus() -> Control:
	return operator_tray.button_for(0)


## Last button of the Tab order (the Settings button).
func last_focus() -> Control:
	return settings_button


## First read-only info control (the score). The board links it after the
## Settings button, so Tab goes grid -> tray -> buttons -> info -> grid.
func info_first_focus() -> Control:
	return score_display


## Last read-only info control (the collector progress list).
func info_last_focus() -> Control:
	return _zones_box


## Re-reads font scale, contrast and colours for the whole HUD.
func apply_theme() -> void:
	ThemePalette.restyle_tree(self)
	set_status(_status_label.text, _status_is_error)
	entropy_gauge.apply_theme()
	wave_preview.apply_theme()
	operator_tray.apply_theme()
	score_display.apply_theme()
	_size_zone_rows()
	_status_label.custom_minimum_size = Vector2(0.0, float(ThemePalette.font_size(14)) * 2.7)
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).queue_redraw()
	_layout_panel()


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	ThemePalette.style_panel(_panel)
	add_child(_panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", 8)
	_panel.add_child(column)

	# Info block (scrolls when a large font scale makes it too tall).
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "InfoScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var info: VBoxContainer = VBoxContainer.new()
	info.name = "Info"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 8)
	scroll.add_child(info)

	var level_info: HBoxContainer = HBoxContainer.new()
	level_info.name = "LevelInfo"
	level_info.add_theme_constant_override(&"separation", 10)
	info.add_child(level_info)
	_level_label = ThemePalette.make_label("Level", 20)
	_level_label.name = "LevelLabel"
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_info.add_child(_level_label)
	_turn_label = ThemePalette.make_label("Turn 1/1", 18, ThemePalette.accent())
	_turn_label.name = "TurnLabel"
	_turn_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	level_info.add_child(_turn_label)

	score_display = ScoreDisplay.new()
	score_display.name = "ScoreDisplay"
	info.add_child(score_display)

	entropy_gauge = EntropyGauge.new()
	entropy_gauge.name = "EntropyGauge"
	info.add_child(entropy_gauge)

	info.add_child(_section_title("Next wave"))
	wave_preview = WavePreview.new()
	wave_preview.name = "WavePreview"
	info.add_child(wave_preview)

	info.add_child(_section_title("Collectors"))
	_zones_box = VBoxContainer.new()
	_zones_box.name = "ZoneProgress"
	_zones_box.focus_mode = Control.FOCUS_ALL
	_zones_box.add_theme_constant_override(&"separation", 4)
	_zones_box.draw.connect(_draw_zone_focus)
	_zones_box.focus_entered.connect(_zones_box.queue_redraw)
	_zones_box.focus_exited.connect(_zones_box.queue_redraw)
	info.add_child(_zones_box)

	_status_label = ThemePalette.make_label("", 14, ThemePalette.text_dim())
	_status_label.name = "Status"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(0.0, float(ThemePalette.font_size(14)) * 2.7)
	info.add_child(_status_label)

	# Controls (always visible).
	column.add_child(_section_title("Operators"))
	operator_tray = OperatorTray.new()
	operator_tray.name = "OperatorTray"
	operator_tray.operator_chosen.connect(_on_operator_chosen)
	column.add_child(operator_tray)

	# Flow containers: the buttons wrap instead of widening the panel when a
	# large font scale makes them too wide for one row.
	var edit_row: HFlowContainer = HFlowContainer.new()
	edit_row.name = "EditRow"
	edit_row.add_theme_constant_override(&"h_separation", 8)
	edit_row.add_theme_constant_override(&"v_separation", 8)
	column.add_child(edit_row)
	# Key names in the labels and descriptions come from refresh_key_hints().
	rotate_button = ThemePalette.make_button("Rotate", "Rotate operator", "", 15)
	rotate_button.name = "RotateButton"
	rotate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rotate_button.pressed.connect(_emit_pressed.bind(&"rotate_pressed"))
	edit_row.add_child(rotate_button)
	remove_button = ThemePalette.make_button("Remove", "Remove operator", "", 15)
	remove_button.name = "RemoveButton"
	remove_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_button.pressed.connect(_emit_pressed.bind(&"remove_pressed"))
	edit_row.add_child(remove_button)

	pulse_button = ThemePalette.make_button("Pulse", "Start pulse", "", 22, ThemePalette.good())
	pulse_button.name = "PulseButton"
	pulse_button.custom_minimum_size = Vector2(0.0, 56.0)
	pulse_button.pressed.connect(_emit_pressed.bind(&"pulse_pressed"))
	column.add_child(pulse_button)

	var button_row: HFlowContainer = HFlowContainer.new()
	button_row.name = "ButtonRow"
	button_row.add_theme_constant_override(&"h_separation", 8)
	button_row.add_theme_constant_override(&"v_separation", 8)
	column.add_child(button_row)
	hint_button = ThemePalette.make_button("Hint", "Hint", "", 15)
	hint_button.name = "HintButton"
	hint_button.pressed.connect(_emit_pressed.bind(&"hint_pressed"))
	restart_button = ThemePalette.make_button("Restart", "Restart level", "", 15)
	restart_button.name = "RestartButton"
	restart_button.pressed.connect(_emit_pressed.bind(&"restart_pressed"))
	menu_button = ThemePalette.make_button("Menu", "Menu", "", 15)
	menu_button.name = "MenuButton"
	menu_button.pressed.connect(_emit_pressed.bind(&"menu_pressed"))
	settings_button = ThemePalette.make_button("Settings", "Settings", "Opens the accessibility settings.", 15)
	settings_button.name = "SettingsButton"
	settings_button.pressed.connect(_emit_pressed.bind(&"settings_pressed"))
	mistakes_button = ThemePalette.make_button("Hide mistakes", "Mistake markers", "", 15)
	mistakes_button.name = "MistakesButton"
	mistakes_button.toggle_mode = true
	mistakes_button.button_pressed = true
	mistakes_button.visible = false
	mistakes_button.toggled.connect(_on_mistakes_toggled)
	_refresh_mistakes_button()
	# Settings stays last: it is the end of the Tab order (last_focus()).
	for button: Button in [hint_button, restart_button, menu_button, mistakes_button, settings_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button_row.add_child(button)


func _section_title(text: String) -> Label:
	var label: Label = ThemePalette.make_label(text.to_upper(), 12, ThemePalette.text_dim())
	label.name = "%sTitle" % text.replace(" ", "")
	return label


func _layout_panel() -> void:
	var width: float = panel_width()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -width - 8.0
	_panel.offset_right = -8.0
	_panel.offset_top = 8.0
	_panel.offset_bottom = -8.0


func _emit_pressed(signal_name: StringName) -> void:
	emit_signal(signal_name)


func _on_operator_chosen(op_type: int) -> void:
	operator_chosen.emit(op_type)


# ----------------------------------------------------------------------------
# Collector progress rows
# ----------------------------------------------------------------------------

func _size_zone_rows() -> void:
	var height: float = maxf(24.0, float(ThemePalette.font_size(14)) * 1.7)
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).custom_minimum_size = Vector2(0.0, height)


func _zone_accepts(zone: Dictionary) -> Array[int]:
	var accepts: Array[int] = []
	var raw: Array = zone.get("accepts", [])
	for value: Variant in raw:
		if value is int:
			accepts.append(value)
	return accepts


func _zone_text(zone: Dictionary) -> String:
	var index: int = zone.get("zone_index", 0)
	var delivered: int = zone.get("delivered", 0)
	var required: int = zone.get("required", 0)
	var accepts: Array[int] = _zone_accepts(zone)
	var names: PackedStringArray = PackedStringArray()
	for type: int in accepts:
		names.append(GameTypes.particle_type_name(type))
	var accepts_text: String = "any type"
	if not names.is_empty() and names.size() < GameTypes.PARTICLE_TYPE_COUNT:
		accepts_text = " and ".join(names)
	return "collector %d for %s, %d of %d delivered" % [index + 1, accepts_text, delivered, required]


func _draw_zone_row(row: Control, index: int) -> void:
	if index < 0 or index >= _zones.size():
		return
	var zone: Dictionary = _zones[index]
	var delivered: int = zone.get("delivered", 0)
	var required: int = zone.get("required", 0)
	var met: bool = zone.get("met", false)
	var accepts: Array[int] = _zone_accepts(zone)
	var any_type: bool = accepts.is_empty() or accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT
	var area: Vector2 = row.size
	var font_size: int = ThemePalette.font_size(14)
	var face: Font = ThemePalette.font()
	var baseline: float = area.y * 0.5 + (face.get_ascent(font_size) - face.get_descent(font_size)) * 0.5
	var x: float = 0.0
	# Collector number, then the accepted types as shapes.
	var tag: String = "C%d" % (index + 1)
	row.draw_string(face, Vector2(x, baseline), tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text_dim())
	x += face.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 8.0
	var icon_radius: float = area.y * 0.3
	if any_type:
		row.draw_string(face, Vector2(x, baseline), "any", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text())
		x += face.get_string_size("any", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 8.0
	else:
		for type: int in accepts:
			Particle.draw_icon(row, Vector2(x + icon_radius, area.y * 0.5), icon_radius, type)
			x += icon_radius * 2.0 + 6.0
		x += 2.0
	# Progress text on the right, bar in between.
	var progress: String = "%d / %d" % [delivered, required]
	var progress_width: float = face.get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var color: Color = ThemePalette.good() if met else ThemePalette.text()
	row.draw_string(face, Vector2(area.x - progress_width, baseline), progress, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
	var bar: Rect2 = Rect2(x, area.y * 0.5 - 5.0, area.x - progress_width - 10.0 - x, 10.0)
	if bar.size.x > 8.0:
		row.draw_rect(bar, Color(1.0, 1.0, 1.0, 0.1), true)
		var fraction: float = clampf(float(delivered) / float(maxi(1, required)), 0.0, 1.0)
		if fraction > 0.0:
			row.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y)), ThemePalette.good() if met else ThemePalette.accent(), true)
		row.draw_rect(bar, ThemePalette.panel_border(), false, 1.0)


func _draw_zone_focus() -> void:
	if _zones_box.has_focus():
		_zones_box.draw_rect(Rect2(Vector2(-3.0, -3.0), _zones_box.size + Vector2(6.0, 6.0)), ThemePalette.focus(), false, 2.0)
