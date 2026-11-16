extends Control
## Title screen: the game name, a one-line pitch and the main menu.
##
## Play continues at the highest unlocked level that has a level file (the
## level select opens instead when there is none). Quit is shown on desktop
## builds only. On Safari (web) a note recommends another browser; it never
## blocks the game and can be dismissed.
##
## The background (a faint grid with particles drifting along its lines) is
## drawn in code. It stands still when reduced motion is on, and the
## particles are left out in high contrast.
##
## The key hint under the menu names the keys as they are bound right now
## (key_hint_text(), from KeyBindings).

const Shell := preload("res://src/main/main.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

const GAME_NAME: String = "The Operator Matrix"
const PITCH: String = "Place operators, send the pulse, and steer chaos into equilibrium."
const NOTE_SAFARI: String = "Safari has known WebGL 2 problems and supports single-finger touch only. The game still runs, but Chrome, Firefox or Edge will give you a smoother experience."
const NOTE_IOS: String = "On iPhone and iPad every browser uses Safari's engine, which has known WebGL 2 problems and supports single-finger touch only. The game still runs; a desktop browser gives the smoothest experience."
const NOTE_SECTION: String = "web"
const NOTE_KEY: String = "browser_note_dismissed"

const MENU_WIDTH: float = 360.0
const PITCH_WIDTH: float = 640.0

const GRID_STEP: float = 64.0
const DRIFT_COUNT: int = 18
const DRIFT_RADIUS: float = 9.0

var _scroll: ScrollContainer = null
var _play_button: Button = null
var _level_select_button: Button = null
var _settings_button: Button = null
var _quit_button: Button = null
var _dismiss_button: Button = null
var _note_panel: PanelContainer = null
var _stars_label: Label = null
var _star_icon: Shell.StarRow = null
var _tiles: Array[PanelContainer] = []
var _tile_labels: Array[Label] = []

## Level the Play button starts (0: open the level select instead).
var _continue_level: int = 0

var _drift_pos: PackedVector2Array = PackedVector2Array()
var _drift_dir: PackedVector2Array = PackedVector2Array()
var _drift_speed: PackedFloat32Array = PackedFloat32Array()
var _drift_type: PackedInt32Array = PackedInt32Array()
var _drift_area: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh_progress()
	_apply_settings()
	resized.connect(_seed_drift)
	_seed_drift()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.progress_changed.connect(_refresh_progress)
	Shell.focus_silently(_play_button)
	Shell.announce("%s. Title screen. %s" % [GAME_NAME, _play_button.accessibility_name])


func _process(delta: float) -> void:
	var count: int = _drift_pos.size()
	if count == 0:
		return
	var margin: float = DRIFT_RADIUS * 2.0
	for i: int in count:
		var pos: Vector2 = _drift_pos[i] + _drift_dir[i] * _drift_speed[i] * delta
		if pos.x > _drift_area.x + margin:
			pos.x = -margin
		elif pos.x < -margin:
			pos.x = _drift_area.x + margin
		if pos.y > _drift_area.y + margin:
			pos.y = -margin
		elif pos.y < -margin:
			pos.y = _drift_area.y + margin
		_drift_pos[i] = pos
	queue_redraw()


func _draw() -> void:
	var grid_color: Color = Shell.color(&"grid")
	var width: float = 2.0 if Shell.is_high_contrast() else 1.0
	var offset: Vector2 = _grid_offset()
	var x: float = offset.x
	while x <= size.x:
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), grid_color, width)
		x += GRID_STEP
	var y: float = offset.y
	while y <= size.y:
		draw_line(Vector2(0.0, y), Vector2(size.x, y), grid_color, width)
		y += GRID_STEP
	if Shell.is_high_contrast():
		return
	for i: int in _drift_pos.size():
		var fill: Color = Color(Shell.particle_color(_drift_type[i]), 0.42)
		Shell.draw_particle(self, _drift_type[i], _drift_pos[i], DRIFT_RADIUS, fill)


## True when `user_agent` is Safari itself (not a Chromium or Firefox browser
## that merely mentions Safari in its user agent).
## "Move with the arrow keys, W A S D or Tab. Select with Enter or Space.",
## with the keys the player has bound.
static func key_hint_text() -> String:
	var bindings: KeyBindings = KeyBindings.active()
	var move: String = KeyBindings.join_labels(PackedStringArray(["the arrow keys", bindings.move_cluster_text(), "Tab"]))
	return "Move with %s. Select with %s." % [move, bindings.describe(KeyBindings.ACCEPT)]


static func is_safari_user_agent(user_agent: String) -> bool:
	var lower: String = user_agent.to_lower()
	if not lower.contains("safari"):
		return false
	for other: String in ["chrome", "chromium", "crios", "fxios", "edg", "opr", "android"]:
		if lower.contains(other):
			return false
	return true


## The browser recommendation for `user_agent` (spec 13.1), "" when none is
## needed.
static func browser_note(user_agent: String) -> String:
	var lower: String = user_agent.to_lower()
	if lower.contains("iphone") or lower.contains("ipad") or lower.contains("ipod"):
		return NOTE_IOS
	if is_safari_user_agent(user_agent):
		return NOTE_SAFARI
	return ""


## Shows the browser note with `text` ("" hides it). Called at startup on web;
## public so the note can be checked without a browser.
func show_browser_note(text: String) -> void:
	_note_panel.visible = not text.is_empty()
	var label: Label = _note_panel.find_child("NoteLabel", true, false) as Label
	if label != null:
		label.text = text
	_link_focus()


func _build() -> void:
	# The menu is centred while it fits. At large font scales it can be taller
	# than the window; then it scrolls, and the focused button stays in view.
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)

	var frame: MarginContainer = MarginContainer.new()
	frame.name = "Frame"
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		frame.add_theme_constant_override(side, 12)
	center.add_child(frame)

	var panel: PanelContainer = Shell.make_panel(&"panel")
	panel.name = "MenuPanel"
	frame.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", 14)
	panel.add_child(column)

	var tile_row: HBoxContainer = HBoxContainer.new()
	tile_row.name = "OperatorRow"
	tile_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tile_row.add_theme_constant_override(&"separation", 10)
	column.add_child(tile_row)
	for op_type: int in GameTypes.OP_SYMBOLS.size():
		var tile: PanelContainer = PanelContainer.new()
		tile.custom_minimum_size = Vector2(44.0, 44.0)
		var symbol: Label = Label.new()
		symbol.text = GameTypes.op_symbol(op_type)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		symbol.set_meta(Shell.META_FONT, 26)
		tile.add_child(symbol)
		tile_row.add_child(tile)
		_tiles.append(tile)
		_tile_labels.append(symbol)

	var title: Label = Shell.make_label(GAME_NAME, 56, &"text")
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var pitch: Label = Shell.make_label(PITCH, 20, &"muted")
	pitch.name = "Pitch"
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Wraps inside the panel instead of widening it past the window.
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pitch.custom_minimum_size = Vector2(PITCH_WIDTH, 0.0)
	column.add_child(pitch)

	var menu: VBoxContainer = VBoxContainer.new()
	menu.name = "Menu"
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.custom_minimum_size = Vector2(MENU_WIDTH, 0.0)
	menu.add_theme_constant_override(&"separation", 10)
	column.add_child(menu)

	_play_button = Shell.make_button("Play", &"primary")
	_play_button.name = "PlayButton"
	_play_button.pressed.connect(_on_play)
	menu.add_child(_play_button)

	_level_select_button = Shell.make_button("Level Select", &"button", "Choose any unlocked level.")
	_level_select_button.name = "LevelSelectButton"
	_level_select_button.pressed.connect(_on_level_select)
	menu.add_child(_level_select_button)

	_settings_button = Shell.make_button("Settings", &"button", "Accessibility, audio and progress settings.")
	_settings_button.name = "SettingsButton"
	_settings_button.pressed.connect(_on_settings)
	menu.add_child(_settings_button)

	_quit_button = Shell.make_button("Quit", &"button", "Closes the game.")
	_quit_button.name = "QuitButton"
	_quit_button.pressed.connect(_on_quit)
	_quit_button.visible = not OS.has_feature("web") and not OS.has_feature("mobile")
	menu.add_child(_quit_button)

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.name = "StarsRow"
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override(&"separation", 8)
	column.add_child(stars_row)
	_star_icon = Shell.StarRow.new()
	_star_icon.total = 1
	_star_icon.earned = 1
	_star_icon.base_size = 20.0
	_star_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stars_row.add_child(_star_icon)
	_stars_label = Shell.make_label("", 18, &"muted")
	_stars_label.name = "StarsLabel"
	stars_row.add_child(_stars_label)

	var hint: Label = Shell.make_label(key_hint_text(), 14, &"muted")
	hint.name = "KeyHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(MENU_WIDTH, 0.0)
	column.add_child(hint)

	_build_note()
	_link_focus()


func _build_note() -> void:
	_note_panel = Shell.make_panel(&"note")
	_note_panel.name = "BrowserNote"
	_note_panel.visible = false
	add_child(_note_panel)
	_note_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_note_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_note_panel.offset_left = 24.0
	_note_panel.offset_right = -24.0
	_note_panel.offset_bottom = -16.0
	_note_panel.offset_top = -16.0

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	_note_panel.add_child(row)

	var label: Label = Shell.make_label("", 16, &"text")
	label.name = "NoteLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size = Vector2(320.0, 0.0)
	row.add_child(label)

	_dismiss_button = Shell.make_button("Dismiss", &"button", "Hides the browser recommendation.")
	_dismiss_button.name = "DismissNoteButton"
	_dismiss_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dismiss_button.pressed.connect(_on_dismiss_note)
	row.add_child(_dismiss_button)

	if not OS.has_feature("web"):
		return
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		var dismissed: Variant = save_node.get_value(NOTE_SECTION, NOTE_KEY, false)
		if dismissed is bool and dismissed:
			return
	var user_agent: Variant = JavaScriptBridge.eval("navigator.userAgent", true)
	if user_agent is String:
		var agent_text: String = user_agent
		show_browser_note(browser_note(agent_text))


func _link_focus() -> void:
	var order: Array[Control] = []
	for button: Button in [_play_button, _level_select_button, _settings_button, _quit_button, _dismiss_button]:
		if button != null and button.is_visible_in_tree():
			order.append(button)
	Shell.link_column(order, true)


## Play label, continue target and the star total.
func _refresh_progress() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	var level_node: Shell.LevelsScript = Shell.levels()
	_continue_level = 0
	var total_stars: int = 0
	var max_stars: int = GameTypes.LEVEL_COUNT * 3
	var has_progress: bool = false
	if save_node != null and level_node != null:
		total_stars = save_node.total_stars()
		max_stars = level_node.get_level_count() * 3
		has_progress = total_stars > 0 or save_node.get_best_score(1) > 0
		for n: int in range(level_node.get_level_count(), 0, -1):
			if save_node.is_unlocked(n) and level_node.has_level(n):
				_continue_level = n
				break

	if _continue_level == 0:
		_play_button.text = "Play"
		_play_button.accessibility_name = "Play"
		_play_button.accessibility_description = "Opens the level select."
	else:
		var meta: Dictionary = level_node.get_level_meta(_continue_level)
		var level_name: String = str(meta.get("name", "Level %d" % _continue_level))
		_play_button.text = ("Continue: Level %d" % _continue_level) if has_progress else "Play"
		_play_button.accessibility_name = _play_button.text
		_play_button.accessibility_description = "Starts level %d, %s." % [_continue_level, level_name]
	_play_button.tooltip_text = _play_button.accessibility_description
	_stars_label.text = "%d of %d stars" % [total_stars, max_stars]


func _apply_settings() -> void:
	Shell.style_tree(self)
	var hc: bool = Shell.is_high_contrast()
	for op_type: int in _tiles.size():
		var tint: Color = GameTypes.op_color(op_type)
		var fill: Color = Color.BLACK if hc else Shell.color(&"background").lerp(tint, 0.16)
		_tiles[op_type].add_theme_stylebox_override(&"panel", Shell.make_box(fill, tint, 2, 8, 6.0, 2.0))
		_tile_labels[op_type].add_theme_color_override(&"font_color", Color.WHITE if hc else tint)
	set_process(not Shell.is_reduced_motion() and not hc)
	queue_redraw()


func _grid_offset() -> Vector2:
	return Vector2(fmod(size.x * 0.5, GRID_STEP), fmod(size.y * 0.5, GRID_STEP))


## Places the drifting particles on grid lines. The same seed every time, so
## the still picture shown with reduced motion never changes.
func _seed_drift() -> void:
	_drift_area = size
	_drift_pos.clear()
	_drift_dir.clear()
	_drift_speed.clear()
	_drift_type.clear()
	if size.x < GRID_STEP or size.y < GRID_STEP:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260514
	var offset: Vector2 = _grid_offset()
	var columns: int = int((size.x - offset.x) / GRID_STEP) + 1
	var rows: int = int((size.y - offset.y) / GRID_STEP) + 1
	for i: int in DRIFT_COUNT:
		var horizontal: bool = i % 2 == 0
		var forward: bool = rng.randf() < 0.5
		if horizontal:
			var line_y: float = offset.y + GRID_STEP * float(rng.randi_range(0, rows - 1))
			_drift_pos.append(Vector2(rng.randf_range(0.0, size.x), line_y))
			_drift_dir.append(Vector2.RIGHT if forward else Vector2.LEFT)
		else:
			var line_x: float = offset.x + GRID_STEP * float(rng.randi_range(0, columns - 1))
			_drift_pos.append(Vector2(line_x, rng.randf_range(0.0, size.y)))
			_drift_dir.append(Vector2.DOWN if forward else Vector2.UP)
		_drift_speed.append(rng.randf_range(18.0, 46.0))
		_drift_type.append(i % GameTypes.PARTICLE_COLORS.size())
	queue_redraw()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply_settings()


func _on_play() -> void:
	if _continue_level > 0:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": _continue_level})
	else:
		Shell.go_to(Shell.SCREEN_LEVEL_SELECT, {})


func _on_level_select() -> void:
	Shell.go_to(Shell.SCREEN_LEVEL_SELECT, {"level_number": _continue_level})


func _on_settings() -> void:
	Shell.go_to(Shell.SCREEN_SETTINGS, {"return_to": Shell.SCREEN_TITLE, "return_params": {}})


func _on_quit() -> void:
	Shell.flush_saves()
	get_tree().quit()


func _on_dismiss_note() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.set_value(NOTE_SECTION, NOTE_KEY, true)
	show_browser_note("")
	Shell.focus_silently(_play_button)
