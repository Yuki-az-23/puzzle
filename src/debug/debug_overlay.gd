extends CanvasLayer
## Developer debug tools (spec 10): the overlay panel (F1) and the console
## (F2). Main instances this scene in debug builds only; the scene also frees
## itself in _ready() when the build is not a debug build, so it can never be
## reached in a release.
##
## NODES (built in code)
##   DebugOverlay (this CanvasLayer, layer 100)
##   |- Marks     debug_marks.gd: operator range circles and the tracked
##   |            particle's path, drawn over the board (first child, so the
##   |            panel and the console cover it); never takes the mouse
##   |- Panel     the tool panel: docked to the right edge, draggable by its
##   |            header (double-click the header to dock it again), and
##   |            collapsible to the header alone
##   |- Console   debug_console.gd, bottom left
## Panel and console are hidden until toggled; Marks shows itself only while
## "ranges on" or a track is active. So the overlay never covers or blocks
## the board outside the panel and console rectangles.
##
## PARTICLE TRACKER: with "Click to track" ticked in the panel (and the panel
## open), a left click on a board cell runs "track at x,y" instead of reaching
## the board: during a replay the particle on that cell now, otherwise one
## that passed it in the last turn; clicking the same cell again picks the
## next one. The click is logged in the console like every panel action.
##
## The tools act on GameEvents.current_session (the GameSession) and
## GameEvents.current_board (the game board). Every panel control runs a
## console command (debug_commands.gd), so the panel and the console can not
## disagree and everything the panel does is logged in the console. Without a
## session (menus) the session tools answer "no level running".
##
## Board methods used, each only when the board has it:
##   is_replaying(), skip_replay(), start_pulse(), refresh_from_session(),
##   restart_level(), load_level(n), set_cascade_speed(mult),
##   set_show_paths(on), set_show_heatmap(on), set_wireframe(on),
##   get_cell_info(pos), cell_at_position(global_pos).
##
## KEYBOARD: while the console's input line has focus, no key reaches the
## game. Enter, Escape, Tab, the arrow keys up/down, PgUp/PgDn and the
## function keys are taken in _input(); text keys are taken by the LineEdit;
## whatever is left is swallowed in the shortcut and unhandled-input stages,
## which this node gets before the screens because it is Main's last child.
## Other code can ask is_capturing_keyboard().
##
## LOOK: the panel is a UiStyle chamfered box (bg.base at 93%, signal outline)
## with every control in JetBrains Mono at the fixed debug size FONT_SIZE;
## colours come from UiStyle tokens (text.primary, text.secondary, signal).

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const DebugCommands := preload("res://src/debug/debug_commands.gd")
const DebugConsole := preload("res://src/debug/debug_console.gd")
const DebugMarks := preload("res://src/debug/debug_marks.gd")

const ACTION_PANEL: StringName = &"debug_overlay"
const ACTION_CONSOLE: StringName = &"debug_console"
const OVERLAY_LAYER: int = 100
const PANEL_WIDTH: float = 304.0
const CONSOLE_HEIGHT: float = 250.0
const MARGIN: float = 8.0
const REFRESH_SEC: float = 0.2
const FONT_SIZE: int = 12
const NO_CELL: Vector2i = Vector2i(-1, -1)
## Lines of a command result shown in the panel (the console has all of it).
const FEEDBACK_LINES: int = 6

const UiStyle := preload("res://src/ui/ui_style.gd")

## Spawn direction choices; "auto" leaves the direction to the command.
const DIR_CHOICES: Array[String] = ["auto", "up", "right", "down", "left"]

## References and debug state shared with the console commands.
var context: DebugCommands.Context = DebugCommands.Context.new()
## The tool panel (null in a release build).
var panel: PanelContainer = null
## The console (null in a release build).
var console: DebugConsole = null
## Range circles and the tracked path over the board (null in a release build).
var marks: DebugMarks = null
## Cascade step being replayed (0 = the spawns), counted from
## GameEvents.cascade_event since the last pulse_started.
var cascade_step: int = 0
## Events replayed since the last pulse_started.
var cascade_events: int = 0
## The cell the force-spawn / force-operator tools act on.
var target_cell: Vector2i = Vector2i.ZERO
## The grid cell under the mouse, or NO_CELL.
var hovered_cell: Vector2i = NO_CELL

var _active: bool = false
var _docked: bool = true
var _collapsed: bool = false
var _dragging: bool = false
var _swallow_release: bool = false
var _slider_dragging: bool = false
var _levels_filled: bool = false
var _greeted: bool = false
var _refresh_left: float = 0.0
var _last_event_kind: StringName = &""
## Particle id of the last &"move" event of the current run of moves.
var _last_move_id: int = -1
var _live_combos: PackedStringArray = PackedStringArray()

var _scroll: ScrollContainer = null
var _body: VBoxContainer = null
var _fps_label: Label = null
var _collapse_button: Button = null
var _status_label: Label = null
var _step_label: Label = null
var _entropy_label: Label = null
var _chaos_slider: HSlider = null
var _god_button: Button = null
var _speed_buttons: Array[Button] = []
var _paths_check: CheckBox = null
var _heatmap_check: CheckBox = null
var _wireframe_check: CheckBox = null
var _ranges_check: CheckBox = null
var _track_check: CheckBox = null
var _target_label: Label = null
var _pick_button: Button = null
var _dir_option: OptionButton = null
var _type_option: OptionButton = null
var _density_option: OptionButton = null
var _op_option: OptionButton = null
var _level_option: OptionButton = null
var _unlock_check: CheckBox = null
var _inspector_label: Label = null
var _combo_label: Label = null
var _feedback_label: Label = null


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = OVERLAY_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	marks = DebugMarks.new()
	marks.context = context
	add_child(marks)
	_build_panel()
	_build_console()
	panel.hide()
	console.hide()
	_active = true
	_connect_events()
	get_viewport().size_changed.connect(_fit_panel)
	set_process(false)


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Shows / hides the tool panel (F1).
func toggle_panel() -> void:
	if not _active:
		return
	if panel.visible:
		panel.hide()
		_dragging = false
		_pick_button.set_pressed_no_signal(false)
	else:
		_fill_levels()
		panel.show()
		_fit_panel()
		_update_hover()
		_refresh_panel()
	set_process(panel.visible)


## Shows / hides the console (F2). Opening it puts the keyboard in its input
## line; closing it gives the keyboard back to what had it.
func toggle_console() -> void:
	if not _active:
		return
	if console.is_open():
		console.close()
	else:
		if not _greeted:
			_greeted = true
			console.print_line(Names.GAME_TITLE + " debug console. 'help' lists the commands; Up/Down recall, Tab completes.", DebugConsole.KIND_INFO)
		console.open()


func is_panel_open() -> bool:
	return _active and panel.visible


func is_console_open() -> bool:
	return _active and console.is_open()


## True while typing goes into the console; game shortcuts must not fire.
func is_capturing_keyboard() -> bool:
	return _active and console.has_input_focus()


## Runs a console command as if it had been typed (it is echoed in the
## console, not added to the history) and returns its output.
func run_command(line: String) -> String:
	if not _active:
		return ""
	var result: String = console.submit(line, false)
	_show_feedback(result)
	return result


## Runs a command without echo: the console's executor.
func execute(line: String) -> String:
	_sync_context()
	var result: String = DebugCommands.run(line, context)
	if context.clear_requested:
		context.clear_requested = false
		console.clear_output()
	# Commands can swap the board or the session (level, restart, win).
	_sync_context()
	_refresh_left = 0.0
	if panel.visible:
		_refresh_panel()
	return result


# ----------------------------------------------------------------------------
# Input
# ----------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _active:
		return
	if _is_toggle(event, ACTION_PANEL, KEY_F1):
		toggle_panel()
		get_viewport().set_input_as_handled()
		return
	if _is_toggle(event, ACTION_CONSOLE, KEY_F2):
		toggle_console()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if console.has_input_focus():
			var key: InputEventKey = event
			if console.handle_key(key):
				get_viewport().set_input_as_handled()
		return
	if event is InputEventAction:
		# Synthetic actions (touch buttons, tests) are shortcuts too.
		if console.has_input_focus():
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		_pick_input(event as InputEventMouseButton)
		if not get_viewport().is_input_handled():
			_track_input(event as InputEventMouseButton)


func _shortcut_input(event: InputEvent) -> void:
	_swallow_while_typing(event)


func _unhandled_key_input(event: InputEvent) -> void:
	_swallow_while_typing(event)


func _unhandled_input(event: InputEvent) -> void:
	_swallow_while_typing(event)


## Keys the console's LineEdit did not use (modifiers, key releases, keys it
## has no meaning for) stop here instead of reaching the game.
func _swallow_while_typing(event: InputEvent) -> void:
	if not _active or not console.has_input_focus():
		return
	if event is InputEventKey or event is InputEventAction or event is InputEventShortcut:
		get_viewport().set_input_as_handled()


func _is_toggle(event: InputEvent, action: StringName, fallback_key: Key) -> bool:
	if InputMap.has_action(action):
		return event.is_action_pressed(action)
	if event is InputEventKey:
		var key: InputEventKey = event
		var code: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
		return key.pressed and not key.echo and code == fallback_key
	return false


## "Pick" mode: the next left click on the board chooses the target cell
## instead of reaching the board.
func _pick_input(click: InputEventMouseButton) -> void:
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	if not click.pressed:
		if _swallow_release:
			_swallow_release = false
			get_viewport().set_input_as_handled()
		return
	if not panel.visible or not _pick_button.button_pressed:
		return
	if _over_own_ui(click.position):
		return
	_sync_context()
	var cell: Vector2i = _cell_at(click.position)
	if cell == NO_CELL:
		return
	target_cell = cell
	_pick_button.set_pressed_no_signal(false)
	_swallow_release = true
	get_viewport().set_input_as_handled()
	_refresh_panel()


## "Click to track" mode: a left click on a board cell tracks the particle
## there ("track at x,y") instead of reaching the board.
func _track_input(click: InputEventMouseButton) -> void:
	if click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return
	if not panel.visible or not context.track_click or _pick_button.button_pressed:
		return
	if _over_own_ui(click.position):
		return
	_sync_context()
	var cell: Vector2i = _cell_at(click.position)
	if cell == NO_CELL:
		return
	_swallow_release = true
	get_viewport().set_input_as_handled()
	run_command("track at %d,%d" % [cell.x, cell.y])


func _over_own_ui(point: Vector2) -> bool:
	if panel.visible and panel.get_global_rect().has_point(point):
		return true
	return console.visible and console.get_global_rect().has_point(point)


## The grid cell at a viewport position, or NO_CELL (also without a board).
func _cell_at(point: Vector2) -> Vector2i:
	var session: GameSession = context.session
	var board: Node = context.board
	if session == null or board == null or not board.has_method(&"cell_at_position"):
		return NO_CELL
	var value: Variant = board.call(&"cell_at_position", point)
	if value is Vector2i:
		var cell: Vector2i = value
		if session.grid.in_bounds(cell):
			return cell
	return NO_CELL


# ----------------------------------------------------------------------------
# GameEvents
# ----------------------------------------------------------------------------

func _autoload(node_name: String) -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(NodePath(node_name))


func _connect_events() -> void:
	var events: Node = _autoload("GameEvents")
	if events == null:
		return
	var handlers: Dictionary = {
		&"level_started": _on_level_started,
		&"pulse_started": _on_pulse_started,
		&"cascade_event": _on_cascade_event,
		&"turn_finished": _on_turn_finished,
	}
	for signal_name: StringName in handlers:
		var handler: Callable = handlers[signal_name]
		if events.has_signal(signal_name) and not events.is_connected(signal_name, handler):
			events.connect(signal_name, handler)


## Points the command context at the current session, board and autoloads.
func _sync_context() -> void:
	var events: Node = _autoload("GameEvents")
	context.events = events
	context.save = _autoload("SaveManager")
	context.levels = _autoload("LevelManager")
	context.telemetry = get_tree().get_first_node_in_group(&"telemetry") if is_inside_tree() else null
	context.session = null
	context.board = null
	if events == null:
		return
	var session_value: Variant = events.get(&"current_session")
	if session_value is GameSession:
		context.session = session_value
	var board_value: Variant = events.get(&"current_board")
	if board_value is Node and is_instance_valid(board_value):
		context.board = board_value


func _reset_step_counter() -> void:
	cascade_step = 0
	cascade_events = 0
	_last_event_kind = &""
	_last_move_id = -1
	_live_combos.clear()


func _on_level_started(_session: RefCounted) -> void:
	_reset_step_counter()
	# A new board starts with its own defaults; give it the debug choices once
	# it has finished loading.
	_apply_view_state.call_deferred()
	_refresh_left = 0.0


func _on_pulse_started(_turn: int) -> void:
	_reset_step_counter()
	_update_step_label()


func _on_cascade_event(event: Dictionary) -> void:
	cascade_events += 1
	var kind: StringName = &""
	var kind_value: Variant = event.get("t", &"")
	if kind_value is StringName or kind_value is String:
		kind = StringName(str(kind_value))
	# A cascade step opens with the moves of every live particle, ordered by
	# particle id, each particle once. So a new step starts at a move that
	# follows another kind of event, and also at a move whose id does not go
	# up: on a level without entropy a step can be nothing but moves, and then
	# no other event separates it from the next one.
	if kind == &"move":
		var move_id: int = -1
		var id_value: Variant = event.get("id", -1)
		if id_value is int:
			move_id = id_value
		if _last_event_kind != &"move" or move_id <= _last_move_id:
			cascade_step += 1
		_last_move_id = move_id
	elif kind == &"combo":
		_live_combos.append(DebugCommands.combo_event_text(event))
	_last_event_kind = kind
	_update_step_label()


func _on_turn_finished(_result: RefCounted) -> void:
	_last_event_kind = &""
	_refresh_left = 0.0


## Applies speed and view toggles that differ from a fresh board's defaults.
func _apply_view_state() -> void:
	if not _active:
		return
	_sync_context()
	if not is_equal_approx(context.speed, 1.0):
		_board_call(&"set_cascade_speed", [context.speed])
	if not context.show_paths:
		_board_call(&"set_show_paths", [false])
	if context.show_heatmap:
		_board_call(&"set_show_heatmap", [true])
	if context.wireframe:
		_board_call(&"set_wireframe", [true])


func _board_call(method: StringName, arguments: Array = []) -> Variant:
	var board: Node = context.board
	if board == null or not is_instance_valid(board) or not board.has_method(method):
		return null
	return board.callv(method, arguments)


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

func _build_console() -> void:
	console = DebugConsole.new()
	console.executor = execute
	console.completions = DebugCommands.command_names()
	add_child(console)
	console.anchor_left = 0.0
	console.anchor_right = 0.58
	console.anchor_top = 1.0
	console.anchor_bottom = 1.0
	console.offset_left = MARGIN
	console.offset_right = 0.0
	console.offset_top = -CONSOLE_HEIGHT
	console.offset_bottom = -MARGIN


func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.color(&"bg.base"), 0.93), UiStyle.color(&"signal"), 1, UiStyle.CUT_M, 8.0, 8.0))
	# Mono face for the whole panel (Synth Console look), inherited by its children.
	panel.theme = Theme.new()
	panel.theme.default_font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", 4)
	panel.add_child(column)

	# Header: drag handle, FPS, collapse, close.
	var header: HBoxContainer = _make_row()
	header.name = "Header"
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header.tooltip_text = "Drag to move. Double-click to dock on the right."
	header.gui_input.connect(_on_header_gui_input)
	column.add_child(header)
	var title: Label = _make_label("DEBUG  F1", UiStyle.color(&"signal"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_fps_label = _make_label("0 fps", UiStyle.color(&"text.secondary"))
	_fps_label.name = "Fps"
	header.add_child(_fps_label)
	_collapse_button = _make_button("-", "Collapse the panel to its header", _on_collapse_pressed)
	header.add_child(_collapse_button)
	header.add_child(_make_button("x", "Close the panel (F1 opens it again)", toggle_panel))

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(PANEL_WIDTH - 18.0, 80.0)
	column.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 4)
	_scroll.add_child(_body)

	_status_label = _make_text(DebugCommands.NO_LEVEL)
	_status_label.name = "Status"
	_body.add_child(_status_label)
	_step_label = _make_text("cascade step 0")
	_step_label.name = "CascadeStep"
	_body.add_child(_step_label)

	_add_section("Entropy")
	_entropy_label = _make_text("")
	_entropy_label.name = "Entropy"
	_body.add_child(_entropy_label)
	_chaos_slider = HSlider.new()
	_chaos_slider.name = "ChaosOverride"
	_chaos_slider.min_value = 0.0
	_chaos_slider.max_value = 100.0
	_chaos_slider.step = 1.0
	_chaos_slider.focus_mode = Control.FOCUS_NONE
	_chaos_slider.tooltip_text = "Entropy override: drag to set chaos (order is 100 - chaos)"
	_chaos_slider.value_changed.connect(_on_chaos_slider_changed)
	_chaos_slider.drag_started.connect(func() -> void: _slider_dragging = true)
	_chaos_slider.drag_ended.connect(_on_chaos_slider_released)
	_body.add_child(_chaos_slider)

	_add_section("Turn")
	var turn_row: HBoxContainer = _make_row()
	_body.add_child(turn_row)
	turn_row.add_child(_make_button("Skip turn", "Resolve the current turn at once, without the cascade", func() -> void: run_command("skip")))
	_god_button = _make_button("God: off", "God mode: no win or loss checks", _on_god_pressed)
	_god_button.name = "God"
	turn_row.add_child(_god_button)
	turn_row.add_child(_make_button("Restart", "Start the level again", func() -> void: run_command("restart")))
	var speed_row: HBoxContainer = _make_row()
	speed_row.name = "Speed"
	_body.add_child(speed_row)
	speed_row.add_child(_make_label("Speed", UiStyle.color(&"text.secondary")))
	for preset: float in DebugCommands.SPEED_PRESETS:
		var text: String = "%sx" % DebugCommands.fmt(preset)
		var speed_button: Button = _make_button(text, "Cascade playback speed %s" % text, _on_speed_pressed.bind(preset))
		speed_button.toggle_mode = true
		speed_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		speed_row.add_child(speed_button)
		_speed_buttons.append(speed_button)

	_add_section("View")
	var view_row: HBoxContainer = _make_row()
	_body.add_child(view_row)
	_paths_check = _make_check("Paths", "Predicted particle paths as dotted lines", _on_paths_toggled)
	view_row.add_child(_paths_check)
	_heatmap_check = _make_check("Heatmap", "Predicted particle visits per cell", _on_heatmap_toggled)
	view_row.add_child(_heatmap_check)
	_wireframe_check = _make_check("Wireframe", "Outlines and type labels only", _on_wireframe_toggled)
	view_row.add_child(_wireframe_check)
	var view_row_2: HBoxContainer = _make_row()
	_body.add_child(view_row_2)
	_ranges_check = _make_check("Ranges", "Operator range circles: the cells each operator's output reaches", _on_ranges_toggled)
	_ranges_check.name = "Ranges"
	view_row_2.add_child(_ranges_check)
	_track_check = _make_check("Click to track", "Particle tracker: click a cell on the board to trace a particle of the last turn (again: the next one)", _on_track_click_toggled)
	_track_check.name = "TrackClick"
	view_row_2.add_child(_track_check)
	view_row_2.add_child(_make_button("Clear", "Stop tracking the particle", func() -> void: run_command("track off")))

	_add_section("Target cell")
	var cell_row: HBoxContainer = _make_row()
	_body.add_child(cell_row)
	cell_row.add_child(_make_button("x-", "Target one column left", _step_target.bind(Vector2i(-1, 0))))
	cell_row.add_child(_make_button("x+", "Target one column right", _step_target.bind(Vector2i(1, 0))))
	cell_row.add_child(_make_button("y-", "Target one row up", _step_target.bind(Vector2i(0, -1))))
	cell_row.add_child(_make_button("y+", "Target one row down", _step_target.bind(Vector2i(0, 1))))
	_target_label = _make_label("0,0", UiStyle.color(&"signal"))
	_target_label.name = "Target"
	_target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell_row.add_child(_target_label)
	_pick_button = _make_button("Pick", "Then click a cell on the board to target it", Callable())
	_pick_button.toggle_mode = true
	cell_row.add_child(_pick_button)

	var spawn_row: HBoxContainer = _make_row()
	spawn_row.name = "ForceSpawn"
	_body.add_child(spawn_row)
	_type_option = _make_option(PackedStringArray(GameTypes.PARTICLE_TYPE_KEYS), "Particle type")
	spawn_row.add_child(_type_option)
	var densities: PackedStringArray = PackedStringArray()
	for density: int in range(GameTypes.MIN_DENSITY, GameTypes.MAX_DENSITY + 1):
		densities.append("d%d" % density)
	_density_option = _make_option(densities, "Particle density")
	spawn_row.add_child(_density_option)
	_dir_option = _make_option(PackedStringArray(DIR_CHOICES), "Direction of the spawned particle or the placed operator (auto: the source's direction, otherwise right)")
	spawn_row.add_child(_dir_option)
	spawn_row.add_child(_make_button("Spawn", "Queue this particle on the target cell for the next pulse", _on_spawn_pressed))

	var op_row: HBoxContainer = _make_row()
	op_row.name = "ForceOperator"
	_body.add_child(op_row)
	_op_option = _make_option(PackedStringArray(GameTypes.OP_TYPE_KEYS), "Operator type")
	_op_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op_row.add_child(_op_option)
	op_row.add_child(_make_button("Place", "Place this operator on the target cell, ignoring stock (uses the direction above)", _on_place_pressed))

	_add_section("Levels")
	var level_row: HBoxContainer = _make_row()
	_body.add_child(level_row)
	_level_option = _make_option(PackedStringArray(), "Level to jump to")
	_level_option.name = "LevelSelect"
	_level_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_option.clip_text = true
	level_row.add_child(_level_option)
	level_row.add_child(_make_button("Go", "Jump to this level", _on_level_go_pressed))
	var save_row: HBoxContainer = _make_row()
	_body.add_child(save_row)
	_unlock_check = _make_check("Unlock all levels", "Every level counts as unlocked for this run (not saved)", _on_unlock_toggled)
	_unlock_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_unlock_check)
	save_row.add_child(_make_button("Win", "Force-complete the level with 3 stars and open the result screen", func() -> void: run_command("win")))

	_add_section("Inspector (hover a cell)")
	_inspector_label = _make_text("")
	_inspector_label.name = "Inspector"
	_body.add_child(_inspector_label)

	_add_section("Combos")
	_combo_label = _make_text("")
	_combo_label.name = "ComboLog"
	_body.add_child(_combo_label)

	_add_section("Last command")
	_feedback_label = _make_text("")
	_feedback_label.name = "FeedbackLabel"
	_body.add_child(_feedback_label)


func _make_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	return row


func _make_label(text: String, color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	# A transparent `color` means "the default text colour".
	label.add_theme_color_override(&"font_color", color if color.a > 0.0 else UiStyle.color(&"text.primary"))
	return label


## A label for several lines of read-out text.
func _make_text(text: String) -> Label:
	var label: Label = _make_label(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _add_section(title: String) -> void:
	var label: Label = _make_label(title.to_upper(), UiStyle.color(&"text.secondary"))
	label.add_theme_font_size_override(&"font_size", FONT_SIZE - 2)
	# The debug tools stay English, also where a heading equals a catalog key.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_body.add_child(label)


## Panel buttons do not take keyboard focus, so the keyboard stays with the
## game while the panel is used with the mouse.
func _make_button(text: String, tip: String, pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.tooltip_text = tip
	button.accessibility_name = tip if not tip.is_empty() else text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(24.0, 24.0)
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	if pressed.is_valid():
		button.pressed.connect(pressed)
	return button


func _make_check(text: String, tip: String, toggled: Callable) -> CheckBox:
	var check: CheckBox = CheckBox.new()
	check.text = text
	check.tooltip_text = tip
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_font_size_override(&"font_size", FONT_SIZE)
	check.toggled.connect(toggled)
	return check


func _make_option(items: PackedStringArray, tip: String) -> OptionButton:
	var option: OptionButton = OptionButton.new()
	option.tooltip_text = tip
	option.accessibility_name = tip
	option.focus_mode = Control.FOCUS_NONE
	option.custom_minimum_size = Vector2(0.0, 24.0)
	option.add_theme_font_size_override(&"font_size", FONT_SIZE)
	option.get_popup().add_theme_font_size_override(&"font_size", FONT_SIZE)
	for item: String in items:
		option.add_item(item)
	return option


## Fills the level list the first time the panel opens (reads level names).
func _fill_levels() -> void:
	if _levels_filled:
		return
	_levels_filled = true
	var levels: Node = _autoload("LevelManager")
	_level_option.clear()
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var text: String = "%d" % number
		var exists: bool = true
		if levels != null:
			if levels.has_method(&"get_level_meta"):
				var meta_value: Variant = levels.call(&"get_level_meta", number)
				if meta_value is Dictionary:
					var meta: Dictionary = meta_value
					text = "%d  %s" % [number, str(meta.get("name", ""))]
			if levels.has_method(&"has_level"):
				var answer: Variant = levels.call(&"has_level", number)
				exists = not (answer is bool) or answer
		if not exists:
			text += "  (no file)"
		_level_option.add_item(text)
		_level_option.set_item_disabled(number - 1, not exists)
	_sync_context()
	if context.session != null:
		_level_option.select(clampi(context.session.level.number, 1, GameTypes.LEVEL_COUNT) - 1)


# ----------------------------------------------------------------------------
# Panel placement
# ----------------------------------------------------------------------------

## Sizes the panel for the viewport: docked to the right edge, or kept on
## screen where it was dragged to.
func _fit_panel() -> void:
	if not _active or not is_inside_tree():
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	_scroll.visible = not _collapsed
	_collapse_button.text = "+" if _collapsed else "-"
	if _docked:
		var height: float = 0.0 if _collapsed else maxf(120.0, view.y - 2.0 * MARGIN)
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
		panel.anchor_top = 0.0
		panel.anchor_bottom = 0.0
		panel.offset_left = -PANEL_WIDTH - MARGIN
		panel.offset_right = -MARGIN
		panel.offset_top = MARGIN
		panel.offset_bottom = MARGIN + height
		if _collapsed:
			panel.reset_size()
			panel.position.x = view.x - MARGIN - panel.size.x
		return
	var free_height: float = 0.0 if _collapsed else maxf(120.0, view.y - panel.position.y - MARGIN)
	panel.size = Vector2(PANEL_WIDTH, free_height)
	if _collapsed:
		panel.reset_size()
	panel.position = _clamp_panel(panel.position)


func _clamp_panel(at: Vector2) -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(
		clampf(at.x, 0.0, maxf(0.0, view.x - panel.size.x)),
		clampf(at.y, 0.0, maxf(0.0, view.y - 32.0)))


func _on_header_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.button_index != MOUSE_BUTTON_LEFT:
			return
		if click.pressed and click.double_click:
			_dragging = false
			_docked = true
			_fit_panel()
		else:
			_dragging = click.pressed
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event
		_docked = false
		panel.position = _clamp_panel(panel.position + motion.relative)
		_fit_panel()


func _on_collapse_pressed() -> void:
	_collapsed = not _collapsed
	_fit_panel()


# ----------------------------------------------------------------------------
# Panel tools
# ----------------------------------------------------------------------------

## A mouse drag applies once, when it is released; wheel steps apply at once.
func _on_chaos_slider_changed(value: float) -> void:
	if not _slider_dragging:
		run_command("set chaos %d" % roundi(value))


func _on_chaos_slider_released(changed: bool) -> void:
	_slider_dragging = false
	if changed:
		run_command("set chaos %d" % roundi(_chaos_slider.value))


func _on_god_pressed() -> void:
	_sync_context()
	var on: bool = context.session != null and context.session.god_mode
	run_command("god off" if on else "god on")


func _on_speed_pressed(preset: float) -> void:
	run_command("speed %s" % DebugCommands.fmt(preset))


func _on_paths_toggled(on: bool) -> void:
	_sync_context()
	context.show_paths = on
	_board_call(&"set_show_paths", [on])


func _on_heatmap_toggled(on: bool) -> void:
	_sync_context()
	context.show_heatmap = on
	_board_call(&"set_show_heatmap", [on])


func _on_wireframe_toggled(on: bool) -> void:
	_sync_context()
	context.wireframe = on
	_board_call(&"set_wireframe", [on])


func _on_ranges_toggled(on: bool) -> void:
	run_command("ranges on" if on else "ranges off")


func _on_track_click_toggled(on: bool) -> void:
	context.track_click = on
	if on:
		_pick_button.button_pressed = false


func _step_target(delta: Vector2i) -> void:
	_sync_context()
	target_cell = _clamp_target(target_cell + delta)
	_refresh_panel()


func _clamp_target(cell: Vector2i) -> Vector2i:
	var limit: Vector2i = Vector2i(GameTypes.GRID_MAX_SIZE, GameTypes.GRID_MAX_SIZE)
	if context.session != null:
		limit = context.session.grid.size
	return Vector2i(clampi(cell.x, 0, limit.x - 1), clampi(cell.y, 0, limit.y - 1))


## " up" etc. for a command line, or "" for "auto".
func _dir_suffix() -> String:
	var index: int = _dir_option.selected
	if index <= 0 or index >= DIR_CHOICES.size():
		return ""
	return " %s" % DIR_CHOICES[index]


func _on_spawn_pressed() -> void:
	var type_key: String = GameTypes.PARTICLE_TYPE_KEYS[clampi(_type_option.selected, 0, GameTypes.PARTICLE_TYPE_COUNT - 1)]
	var density: int = clampi(_density_option.selected + GameTypes.MIN_DENSITY, GameTypes.MIN_DENSITY, GameTypes.MAX_DENSITY)
	run_command("spawn %s %d at %d,%d%s" % [type_key, density, target_cell.x, target_cell.y, _dir_suffix()])


func _on_place_pressed() -> void:
	var op_key: String = GameTypes.OP_TYPE_KEYS[clampi(_op_option.selected, 0, GameTypes.OP_TYPE_COUNT - 1)]
	run_command("place %s at %d,%d%s" % [op_key, target_cell.x, target_cell.y, _dir_suffix()])


func _on_level_go_pressed() -> void:
	run_command("level %d" % (maxi(0, _level_option.selected) + 1))


func _on_unlock_toggled(on: bool) -> void:
	run_command("unlock" if on else "unlock off")


func _show_feedback(result: String) -> void:
	var lines: PackedStringArray = result.split("\n")
	if lines.size() > FEEDBACK_LINES:
		lines = lines.slice(0, FEEDBACK_LINES)
		lines.append("... (the console has the rest)")
	_feedback_label.text = "\n".join(lines)


# ----------------------------------------------------------------------------
# Refresh
# ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _active or not panel.visible:
		return
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = REFRESH_SEC
	_update_hover()
	_refresh_panel()


func _update_hover() -> void:
	_sync_context()
	hovered_cell = NO_CELL
	if not is_inside_tree():
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if _over_own_ui(mouse):
		return
	hovered_cell = _cell_at(mouse)


func _update_step_label() -> void:
	if not _active or not panel.visible:
		return
	_step_label.text = "cascade step %d   (%d event%s this pulse)" % [
		cascade_step, cascade_events, "" if cascade_events == 1 else "s"]


## Rewrites every read-out of the panel from the session.
func _refresh_panel() -> void:
	if not _active:
		return
	_sync_context()
	var session: GameSession = context.session
	_fps_label.text = "%d fps" % roundi(Engine.get_frames_per_second())
	_update_step_label()
	if _collapsed:
		return

	if session == null:
		_status_label.text = DebugCommands.NO_LEVEL
	else:
		_status_label.text = "Level %d: %s\n%s" % [session.level.number, session.level.name, DebugCommands.status_line(session)]
	_entropy_label.text = DebugCommands.entropy_line(session)
	_chaos_slider.editable = session != null
	if session != null and not _slider_dragging:
		_chaos_slider.set_value_no_signal(session.chaos)

	var god: bool = session != null and session.god_mode
	_god_button.text = "God: ON" if god else "God: off"
	for i: int in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(DebugCommands.SPEED_PRESETS[i], context.speed))
	_paths_check.set_pressed_no_signal(context.show_paths)
	_heatmap_check.set_pressed_no_signal(context.show_heatmap)
	_wireframe_check.set_pressed_no_signal(context.wireframe)
	_ranges_check.set_pressed_no_signal(context.show_ranges)
	_track_check.set_pressed_no_signal(context.track_click)
	var save: Node = context.save
	_unlock_check.set_pressed_no_signal(save != null and (&"unlock_all" in save) and save.get(&"unlock_all") == true)

	target_cell = _clamp_target(target_cell)
	_target_label.text = "%d,%d" % [target_cell.x, target_cell.y]

	if session == null:
		_inspector_label.text = DebugCommands.NO_LEVEL
		_combo_label.text = DebugCommands.NO_LEVEL
		return
	var inspected: Vector2i = hovered_cell if hovered_cell != NO_CELL else target_cell
	var origin: String = "under the mouse" if hovered_cell != NO_CELL else "target cell"
	_inspector_label.text = "%s - %s" % [origin, DebugCommands.describe_cell(session, context.board, inspected)]
	var combos: String = DebugCommands.combos_text(session)
	if not _live_combos.is_empty():
		combos = "this pulse: %s\n%s" % ["; ".join(_live_combos), combos]
	_combo_label.text = combos
