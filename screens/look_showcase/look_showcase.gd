extends Control
## LookShowcase: one scene that shows the landing page's look inside Godot,
## before any game component is changed. Run it with
##   $GODOT --path . res://screens/look_showcase/look_showcase.tscn
## Nothing in the game loads it, and `screens/` is not in the web export.
##
## WHAT IT SHOWS
##   Stage    the landing page's stage shader (stage.gdshader: ground, tint
##            wash, floor reflection, vignette, tone curve, the grain that
##            steps 14 times a second) and the page's two fixed layers
##            (film_overlay.gdshader: CSS vignette, film grain).
##   Board    SampleBoard: glass cells, the four operators as the page's
##            pills with their landing auras, Emitter, Observer, Barrier,
##            particles, the red refused-move edge.
##   HUD and menu samples in the page's language (LookWidgets).
##   Graphics Auto / Full / Light, live. Light: no aura shaders (the game's
##            cheap aura textures instead; the shaders are not even loaded),
##            the grain still, no reflection. Auto is Light on a touch-only
##            device (KeyHints), else Full.
##   Reduced motion (no aura, no halo, no breath, grain still) and High
##            contrast (flat ground, no glow, no grain), live.
##   Performance: frames per second, mean and worst frame time of the last
##            2 s, the renderer, draw calls, and a stress control that lights
##            extra auras (4, 12, 24, 48).
##
## LAYERS, as on the page (index.html 78-88: the grain and the vignette lie
## over the stage, the title, the pills, the slider and the call-to-action
## button, and under reading text). Children in order:
##   Stage, Board   the shader ground and the board
##   Under          the showy pieces of the samples: the gradient title, the
##                  two call-to-action buttons' faces, the tray pills, the
##                  switch's face. Each follows a placeholder of the layout
##                  in Ui (`_send_under()`, `_sync_faces()`).
##   FilmOverlay    CSS vignette and film grain
##   Ui             the layout, reading text, the gauge (in a `.text` section
##                  on the page), quiet buttons, focus rings
##
## SAFETY (first): every light is a StageLight (0.5 s up, 0.8 s down), and no
## setting, graphics level or stress count shows or cuts a lit light in one
## frame (SampleBoard, TIMING); the grain is the page's (0.026 of full scale
## on black) and is never raised; it steps only at the Full level; reduced
## motion stops the shader time, the grain and the breath. The shader time
## never wraps (a wrap would move every lit aura's pattern in one frame).
##
## THE PLAYER'S SETTINGS ARE NEVER TOUCHED. Reduced motion, high contrast and
## the graphics level are this scene's own variables. It calls no
## SettingsManager setter and no SaveManager function, and it uses none of
## the game's drawing helpers that read the player's settings. It holds the
## music back (AudioManager.set_music_hold) so the scene is silent.
##
## KEYS (every one also has a button): P pulse, X refused move, G graphics,
## M reduced motion, C high contrast, S stress, A auto demo, E single pass
## (the page's exact maths, to compare), V violet glow (not on the page's
## stage; off unless asked for), T pretend a touch
## device, Y vsync, Escape quit. Tab and the arrows move between buttons.
##
## COMMAND LINE, after "--":
##   --stress N          light N extra auras (0, 4, 12, 24, 48)
##   --seconds S         measure for S seconds (after a warm-up, vsync off,
##                       auto demo off) and print one LOOK_SHOWCASE line
##   --quit              quit after the measurement
##   --shot PATH         save a PNG of the window and quit (needs a display)
##   --at T              seconds before the shot (default 2.4)
##   --size WxH          window size in pixels
##   --scale F           pixels per point (default: the screen's own, 2 on a
##                       Retina display); "--scale 1" lays a 1280x720 pixel
##                       window out as a plain 1280x720 screen would
##   --keys LETTERS      press these keys in turn, one every 0.3 s (a check
##                       that every toggle works, e.g. --keys GGGMMCCSSSSSAEVTYXP)
##   --freeze T          hold the shader time at T seconds (two runs then draw
##                       the same frame, to compare pictures)
##   --graphics auto|full|light, --reduced, --contrast, --exact, --touch,
##   --violet, --lit (hold the four operators lit), --refused (hold the
##   refused edge at its peak)
## Exit code: 0, or 2 when --shot has no display, 3 when the PNG is not saved,
## 4 when the window drew no frame for 10 s after the shot began.

const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const Names := preload("res://src/systems/names.gd")
const Widgets := preload("res://screens/look_showcase/look_widgets.gd")
const SampleBoard := preload("res://screens/look_showcase/sample_board.gd")
const FilmGrain := preload("res://screens/look_showcase/film_grain.gd")

const STAGE_SHADER: Shader = preload("res://screens/look_showcase/stage.gdshader")
## Loaded when "1-pass" is first switched on (it holds all four auras).
const STAGE_EXACT_PATH: String = "res://screens/look_showcase/stage_exact.gdshader"
const OVERLAY_SHADER: Shader = preload("res://screens/look_showcase/film_overlay.gdshader")
const TITLE_SHADER: Shader = preload("res://screens/look_showcase/title_gradient.gdshader")

enum Graphics { AUTO, FULL, LIGHT }

const GRAPHICS_NAMES: PackedStringArray = ["Auto", "Full", "Light"]
const STRESS_STEPS: Array[int] = [0, 4, 12, 24, 48]
const EXTRA_NAMES: PackedStringArray = ["Demo", "1-pass", "Violet", "Touch", "Vsync"]
const GRAIN_STEPS_PER_SECOND: float = 14.0
const PERF_WINDOW_SECONDS: float = 2.0
const WARM_UP_SECONDS: float = 1.5
## A --shot that has drawn no frame this long after it began gives up (exit 4).
const SHOT_WATCHDOG_SECONDS: float = 10.0
const STAGE_PILLS: int = 8
## Room kept round a focused control for its ring (Widgets.focus_box: 7 px).
const RING: float = 8.0
## The violet glow's strength: the base of the page's face glow (index.html 998).
const VIOLET_STRENGTH: float = 0.05
## The compact layout (under 1280x720) has room for the keys only.
const LEGEND_KEYS: String = "P pulse · X refuse · G graphics · M motion · C contrast · S stress · A demo · E 1-pass · V violet · T touch · Y vsync · Esc quit"
const LEGEND: String = "P pulse · X refuse · G graphics · M reduced motion · C contrast · S stress · A demo · E single pass · V violet · T touch · Y vsync · Esc quit.  Owner's requests that today's look spec does not have: the red refused edge, the stepping grain, loops in the aura shaders. The violet glow is not on the page's stage."

var _graphics: int = Graphics.AUTO
var _reduced: bool = false
var _contrast: bool = false
var _exact: bool = false
var _violet: bool = false
var _touch_only: bool = false
var _vsync: bool = true
var _stress: int = 0
var _time: float = 0.0
var _portrait: bool = false

var _stage: ColorRect = null
var _stage_material: ShaderMaterial = null
var _stage_exact_material: ShaderMaterial = null
var _board: SampleBoard = null
var _overlay: ColorRect = null
var _overlay_material: ShaderMaterial = null
var _under: Control = null
var _ui: Control = null
## [placeholder in Ui, face in Under] pairs (see LAYERS).
var _faces: Array = []
var _scroll: ScrollContainer = null
var _sound_switch: Widgets.Switch = null
var _tray_lit: PackedFloat32Array = PackedFloat32Array()
var _sent: Dictionary = {}
var _tile_side: int = 0
var _pills: PackedVector4Array = PackedVector4Array()
var _acts: PackedFloat32Array = PackedFloat32Array()
var _weights: PackedFloat32Array = PackedFloat32Array()
var _kinds: PackedInt32Array = PackedInt32Array()
var _perf_label: Label = null
var _status_label: Label = null
var _graphics_bar: HBoxContainer = null
var _stress_bar: HBoxContainer = null
var _mode_buttons: Array[Button] = []
var _extra_buttons: Array[Button] = []
var _gauge: Widgets.Gauge = null
var _tray_pills: Array[ColorRect] = []
var _tray_layers: Array[SampleBoard.Layer] = []
var _rebuild_queued: bool = false

var _ring: PackedFloat32Array = PackedFloat32Array()
var _ring_head: int = 0
var _ring_sum: float = 0.0
var _last_usec: int = 0
var _perf_wait: float = 0.0
var _draw_calls: int = 0

var _opt_seconds: float = 0.0
var _opt_quit: bool = false
var _opt_shot: String = ""
var _opt_at: float = 2.4
var _opt_size: Vector2i = Vector2i.ZERO
var _opt_scale: float = 0.0
var _opt_freeze: float = -1.0
var _opt_keys: String = ""
var _keys_wait: float = 0.5
var _run_time: float = 0.0
var _measure_sum: float = 0.0
var _measure_worst: float = 0.0
var _measure_frames: int = 0
var _measure_auras: int = 0
var _measure_done: bool = false
var _shot_started: bool = false
var _size_retries: int = 0


func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var audio: Node = get_node_or_null(^"/root/AudioManager")
	if audio != null and audio.has_method(&"set_music_hold"):
		audio.call(&"set_music_hold", true)
	_touch_only = KeyHints.detect_touch_only()
	_parse_args()
	var window: Window = get_window()
	if _opt_size != Vector2i.ZERO:
		window.mode = Window.MODE_WINDOWED
		window.size = _opt_size
	if _opt_seconds > 0.0:
		_set_vsync(false)
	_fit_window()
	window.size_changed.connect(_fit_window)
	_build_stage()
	resized.connect(_queue_rebuild)
	get_viewport().gui_focus_changed.connect(_keep_ring_in_view)
	_apply_modes()
	_rebuild()
	_last_usec = Time.get_ticks_usec()


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match arg:
			"--stress":
				_stress = clampi(value.to_int(), 0, SampleBoard.STRESS_MAX)
				i += 1
			"--seconds":
				_opt_seconds = maxf(value.to_float(), 0.0)
				i += 1
			"--quit":
				_opt_quit = true
			"--shot":
				_opt_shot = value
				i += 1
			"--at":
				_opt_at = maxf(value.to_float(), 0.2)
				i += 1
			"--size":
				var parts: PackedStringArray = value.split("x")
				if parts.size() == 2:
					_opt_size = Vector2i(parts[0].to_int(), parts[1].to_int())
				i += 1
			"--scale":
				_opt_scale = maxf(value.to_float(), 0.0)
				i += 1
			"--keys":
				_opt_keys = value.to_upper()
				i += 1
			"--freeze":
				_opt_freeze = maxf(value.to_float(), 0.0)
				i += 1
			"--graphics":
				_graphics = maxi(0, ["auto", "full", "light"].find(value))
				i += 1
			"--reduced":
				_reduced = true
			"--contrast":
				_contrast = true
			"--exact":
				_exact = true
			"--touch":
				_touch_only = true
			"--violet":
				_violet = true
			"--no-violet":
				_violet = false
			"--lit", "--refused":
				pass
			_:
				print("look_showcase: unknown option ", arg)
		i += 1


func _has_arg(text: String) -> bool:
	return OS.get_cmdline_user_args().has(text)


## Lays the window out at its own size in points, as Main does (main.gd
## `_fit_window()`), with this scene's own portrait flag.
func _fit_window() -> void:
	var window: Window = get_window()
	var screen_scale: float = _screen_scale()
	var points: Vector2 = Vector2(window.size) / maxf(1.0, screen_scale)
	_portrait = UiStyle.is_portrait(points, _portrait)
	var base: Vector2i = UiStyle.content_base_size(Vector2(window.size), screen_scale, _portrait)
	if window.content_scale_size != base:
		window.content_scale_size = base
	_queue_rebuild()


## Window pixels per point: the screen's, or the --scale option.
func _screen_scale() -> float:
	if _opt_scale > 0.0:
		return _opt_scale
	return maxf(1.0, DisplayServer.screen_get_scale(get_window().current_screen))


func _build_stage() -> void:
	_stage = ColorRect.new()
	_stage.name = "Stage"
	_stage.color = Widgets.BG
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_stage_material = ShaderMaterial.new()
	_stage_material.shader = STAGE_SHADER
	_pills.resize(STAGE_PILLS)
	_acts.resize(STAGE_PILLS)
	_weights.resize(STAGE_PILLS)
	_kinds.resize(STAGE_PILLS)
	_board = SampleBoard.new()
	_board.name = "Board"
	add_child(_board)
	_under = Control.new()
	_under.name = "Under"
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_under.clip_contents = true
	add_child(_under)
	_overlay = ColorRect.new()
	_overlay.name = "FilmOverlay"
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_material = ShaderMaterial.new()
	_overlay_material.shader = OVERLAY_SHADER
	_overlay.material = _overlay_material
	_use_grain_tile()
	add_child(_overlay)
	_ui = Control.new()
	_ui.name = "Ui"
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ui)
	var grain: Dictionary = FilmGrain.stats(_screen_scale())
	print("look_showcase: film grain tile %d px: adds %.4f to black on average (peak %.3f) and takes %.4f from white; the shader grain is +/- 0.026 on black" % [_tile_side, grain["lift"], grain["peak"], grain["dark"]])


## The film grain tile of the display's scale: one texel per window pixel.
func _use_grain_tile() -> void:
	var side: int = FilmGrain.texels(_screen_scale())
	if side == _tile_side:
		return
	_tile_side = side
	_overlay_material.set_shader_parameter(&"u_tile", FilmGrain.tile(_screen_scale()))
	_overlay_material.set_shader_parameter(&"u_tile_px", float(side))


## The single-pass stage material, made the first time it is asked for.
func _exact_material() -> ShaderMaterial:
	if _stage_exact_material == null:
		_stage_exact_material = ShaderMaterial.new()
		_stage_exact_material.shader = load(STAGE_EXACT_PATH) as Shader
	return _stage_exact_material


# ----------------------------------------------------------------------------
# Modes
# ----------------------------------------------------------------------------

## The graphics level in use: Auto is Light on a touch-only device.
func _full_graphics() -> bool:
	if _graphics == Graphics.AUTO:
		return not _touch_only
	return _graphics == Graphics.FULL


func _apply_modes() -> void:
	_board.full = _full_graphics()
	_board.reduced = _reduced
	_board.high_contrast = _contrast
	_board.exact = _exact
	_board.stress = _stress
	_board.hold_ops = _has_arg("--lit")
	_board.hold_refused = _has_arg("--refused")
	if _opt_seconds > 0.0:
		_board.auto_demo = false
	_board.modes_changed()
	_apply_stage()
	_overlay.visible = not _contrast
	if _sound_switch != null and is_instance_valid(_sound_switch):
		_sound_switch.slide_seconds = 0.0 if _reduced else 0.18
	_sync_controls()


## The stage's ground: the page's shader, or the flat high-contrast ground.
## The shader also carries the lit operators' tint wash and reflection, so in
## high contrast it stays until those have fallen to nothing (the board's
## shader gate, 0.8 s at most); it is checked every frame.
func _apply_stage() -> void:
	var flat: bool = _contrast and _board.shader_gate() <= 0.0
	var material: ShaderMaterial = null
	if not flat:
		material = _exact_material() if _exact else _stage_material
	if _stage.material != material:
		_stage.material = material
		_stage.color = UiStyle.color_for(&"bg.base", true, &"off") if flat else Widgets.BG


func _set_graphics(level: int) -> void:
	_graphics = level
	_apply_modes()


func _set_stress(index: int) -> void:
	_stress = STRESS_STEPS[clampi(index, 0, STRESS_STEPS.size() - 1)]
	_apply_modes()


func _set_reduced(on: bool) -> void:
	_reduced = on
	_apply_modes()


func _set_contrast(on: bool) -> void:
	if _contrast == on:
		return
	_contrast = on
	_apply_modes()
	_queue_rebuild()


func _set_vsync(on: bool) -> void:
	_vsync = on
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)


func _extra_state(index: int) -> bool:
	match index:
		0:
			return _board.auto_demo
		1:
			return _exact
		2:
			return _violet
		3:
			return _touch_only
	return _vsync


func _toggle_extra(index: int) -> void:
	match index:
		0:
			_board.auto_demo = not _board.auto_demo
		1:
			_exact = not _exact
		2:
			_violet = not _violet
		3:
			_touch_only = not _touch_only
		_:
			_set_vsync(not _vsync)
	_apply_modes()


func _sync_controls() -> void:
	if _graphics_bar != null and is_instance_valid(_graphics_bar):
		Widgets.set_segment(_graphics_bar, _graphics)
	if _stress_bar != null and is_instance_valid(_stress_bar):
		Widgets.set_segment(_stress_bar, STRESS_STEPS.find(_stress))
	if _mode_buttons.size() == 2 and is_instance_valid(_mode_buttons[0]):
		_mode_buttons[0].set_pressed_no_signal(_reduced)
		_mode_buttons[1].set_pressed_no_signal(_contrast)
	for i: int in _extra_buttons.size():
		if is_instance_valid(_extra_buttons[i]):
			_extra_buttons[i].set_pressed_no_signal(_extra_state(i))
	if _status_label != null and is_instance_valid(_status_label):
		var used: String = "Full" if _full_graphics() else "Light"
		var text: String = "Graphics · %s" % GRAPHICS_NAMES[_graphics]
		if _graphics == Graphics.AUTO:
			text += " → %s" % used
		_status_label.text = text.to_upper()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_P:
			_board.pulse()
		KEY_X:
			_board.refuse()
		KEY_G:
			_set_graphics((_graphics + 1) % GRAPHICS_NAMES.size())
		KEY_M:
			_set_reduced(not _reduced)
		KEY_C:
			_set_contrast(not _contrast)
		KEY_S:
			_set_stress((STRESS_STEPS.find(_stress) + 1) % STRESS_STEPS.size())
		KEY_A:
			_toggle_extra(0)
		KEY_E:
			_toggle_extra(1)
		KEY_V:
			_toggle_extra(2)
		KEY_T:
			_toggle_extra(3)
		KEY_Y:
			_toggle_extra(4)
		KEY_ESCAPE:
			get_tree().quit(0)
		_:
			return
	get_viewport().set_input_as_handled()


# ----------------------------------------------------------------------------
# Layout
# ----------------------------------------------------------------------------

func _queue_rebuild() -> void:
	if _rebuild_queued or _ui == null:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var focused: Control = get_viewport().gui_get_focus_owner()
	var focus_name: String = String(focused.name) if focused != null and _ui.is_ancestor_of(focused) else "Pulse"
	for layer: Control in [_ui, _under]:
		for child: Node in layer.get_children():
			layer.remove_child(child)
			child.queue_free()
	_faces.clear()
	_tray_pills.clear()
	_tray_layers.clear()
	_tray_lit.clear()
	_mode_buttons.clear()
	_extra_buttons.clear()
	_scroll = null
	_sound_switch = null
	var view: Vector2 = size
	_under.position = Vector2.ZERO
	_under.size = view
	if _portrait:
		_layout_portrait(view)
	else:
		_layout_landscape(view)
	_sync_controls()
	# once more after the containers have placed their children
	_sync_faces.call_deferred()
	var again: Control = _ui.find_child(focus_name, true, false) as Control
	if again != null:
		again.grab_focus.call_deferred()


func _layout_landscape(view: Vector2) -> void:
	var k: float = minf(view.x / 1280.0, view.y / 720.0)
	var margin: float = roundf(32.0 * k)
	var gap: float = roundf(remap(k, 0.75, 1.0, 20.0, 40.0))
	var hud_w: float = maxf(262.0, roundf(280.0 * k))
	var menu_w: float = maxf(290.0, roundf(330.0 * k))
	var legend_h: float = 58.0
	var top: float = roundf(18.0 * k)
	var board_top: float = top + 30.0
	var cell: float = floorf(minf((view.x - 2.0 * margin - 2.0 * gap - hud_w - menu_w) / float(SampleBoard.COLS), view.y * 0.58 / float(SampleBoard.ROWS)))
	_board.set_cell(cell)
	_board.position = Vector2(margin, board_top)
	var board_title: Label = Widgets.label("Sample board", &"eyebrow", _contrast)
	board_title.position = Vector2(margin, top)
	_ui.add_child(board_title)
	var column_h: float = view.y - top - legend_h
	var hud_x: float = margin + cell * float(SampleBoard.COLS) + gap
	var hud: VBoxContainer = _column(Vector2(hud_x, top), Vector2(hud_w, column_h), k)
	_fill_hud(hud, true)
	_fill_perf(hud)
	var menu: VBoxContainer = _column(Vector2(view.x - margin - menu_w, top), Vector2(menu_w, column_h), k)
	_fill_menu(menu, k)
	_fill_controls(menu)
	var legend: Label = Widgets.label(LEGEND if k >= 1.0 else LEGEND_KEYS, &"mono", _contrast)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.position = Vector2(margin, view.y - legend_h)
	legend.size = Vector2(view.x - 2.0 * margin, legend_h - 6.0)
	legend.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_ui.add_child(legend)


func _layout_portrait(view: Vector2) -> void:
	var margin: float = 16.0
	var cell: float = floorf(minf((view.x - 2.0 * margin) / float(SampleBoard.COLS), view.y * 0.42 / float(SampleBoard.ROWS)))
	_board.set_cell(cell)
	var board_w: float = cell * float(SampleBoard.COLS)
	_board.position = Vector2(roundf((view.x - board_w) * 0.5), 32.0)
	var board_title: Label = Widgets.label("Sample board", &"eyebrow", _contrast)
	board_title.position = Vector2(margin, 8.0)
	_ui.add_child(board_title)
	# The scroll area is RING wider than the column on every side, so the
	# focus ring (7 px outside its control) is never cut by the area's edge;
	# _keep_ring_in_view() does what follow_focus would, with the same room.
	var scroll: ScrollContainer = ScrollContainer.new()
	var scroll_top: float = 32.0 + cell * float(SampleBoard.ROWS) + 14.0 - RING
	scroll.position = Vector2(margin - RING, scroll_top)
	scroll.size = Vector2(view.x - 2.0 * (margin - RING), view.y - scroll_top)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	_ui.add_child(scroll)
	_scroll = scroll
	_under.position = scroll.position
	_under.size = scroll.size
	var padded: MarginContainer = MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		padded.add_theme_constant_override(side, int(RING))
	padded.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(padded)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	column.custom_minimum_size = Vector2(view.x - 2.0 * margin - 10.0, 0.0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	padded.add_child(column)
	_fill_actions(column)
	_fill_controls(column)
	_fill_hud(column, false)
	_fill_menu(column, 0.75)
	_fill_perf(column)
	var legend: Label = Widgets.label(LEGEND, &"mono", _contrast)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(legend)


## Scrolls the upright form's area so that the focused control AND its ring
## are inside it.
func _keep_ring_in_view(control: Control) -> void:
	if _scroll == null or not is_instance_valid(_scroll) or control == null or not _scroll.is_ancestor_of(control):
		return
	var top: float = control.global_position.y - _scroll.global_position.y
	var bottom: float = top + control.size.y
	if top < RING:
		_scroll.scroll_vertical += int(floorf(top - RING))
	elif bottom > _scroll.size.y - RING:
		_scroll.scroll_vertical += int(ceilf(bottom - (_scroll.size.y - RING)))


## Puts `face` in the Under layer (below the film grain and the vignette, as
## the page has it) and keeps it on `placeholder`, a control of the layout.
func _send_under(placeholder: Control, face: Control) -> void:
	if face.get_parent() != null:
		face.get_parent().remove_child(face)
	face.set_anchors_preset(Control.PRESET_TOP_LEFT)
	face.visible = false
	_under.add_child(face)
	_faces.append([placeholder, face])
	placeholder.item_rect_changed.connect(_sync_faces)


## Gives every face its placeholder's place and size (when they differ). It
## runs every frame as well: a scroll moves a placeholder without a signal.
func _sync_faces() -> void:
	for pair: Array in _faces:
		var placeholder: Control = pair[0] as Control
		var face: Control = pair[1] as Control
		if not is_instance_valid(placeholder) or not is_instance_valid(face) or not placeholder.is_inside_tree():
			continue
		var at: Vector2 = placeholder.global_position
		if face.size != placeholder.size:
			face.size = placeholder.size
		if not face.global_position.is_equal_approx(at):
			face.global_position = at
		face.visible = placeholder.size.x > 0.0 and placeholder.is_visible_in_tree()


func _column(at: Vector2, extent: Vector2, k: float) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.position = at
	column.size = extent
	column.add_theme_constant_override(&"separation", roundi(maxf(6.0, 10.0 * k)))
	_ui.add_child(column)
	return column


func _fill_actions(column: VBoxContainer) -> void:
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	var pulse: Widgets.Cta = Widgets.Cta.new("Pulse", _contrast)
	pulse.name = "Pulse"
	pulse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pulse.pressed.connect(_board.pulse)
	actions.add_child(pulse)
	_send_under(pulse, pulse.face)
	var refuse: Button = Widgets.quiet_button("Refuse a move", _contrast)
	refuse.name = "Refuse"
	refuse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	refuse.pressed.connect(_board.refuse)
	actions.add_child(refuse)
	column.add_child(actions)


func _fill_hud(column: VBoxContainer, with_actions: bool) -> void:
	column.add_child(Widgets.label("HUD sample", &"eyebrow", _contrast))
	var wave: HBoxContainer = HBoxContainer.new()
	wave.add_theme_constant_override(&"separation", 10)
	wave.add_child(Widgets.label("Next wave 2 of 5", &"sub", _contrast))
	var pips: Widgets.Pips = Widgets.Pips.new(_contrast)
	pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pips.custom_minimum_size = Vector2(70.0, 12.0)
	wave.add_child(pips)
	column.add_child(wave)
	_gauge = Widgets.Gauge.new(_contrast)
	column.add_child(_gauge)
	column.add_child(Widgets.line(_contrast))
	var tray: HBoxContainer = HBoxContainer.new()
	tray.add_theme_constant_override(&"separation", 4)
	for kind: int in _board.operator_count():
		tray.add_child(_tray_item(kind))
	column.add_child(tray)
	column.add_child(Widgets.line(_contrast))
	if with_actions:
		_fill_actions(column)


## One operator of the tray: a small pill (the same shader as on the board,
## with its own size), its drawn sign, its name and how many are left. The
## pill and its sign are in the Under layer, on the item's `holder`.
func _tray_item(kind: int) -> Control:
	var item: VBoxContainer = VBoxContainer.new()
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_constant_override(&"separation", 2)
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(Widgets.TAP, 54.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face: Control = Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var half: Vector2 = Vector2(15.0, 24.0)
	var pill: ColorRect = SampleBoard.make_pill(SampleBoard.make_pill_material(kind), Vector2.ZERO, half)
	(pill.material as ShaderMaterial).set_shader_parameter(&"u_hc", 1.0 if _contrast else 0.0)
	face.add_child(pill)
	var sign_layer: SampleBoard.Layer = SampleBoard.Layer.new()
	sign_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_layer.painter = func(canvas: CanvasItem) -> void:
		SampleBoard.draw_symbol(canvas, kind, Vector2.ZERO, 5.0, 2.0, _board.sign_color(kind))
	face.add_child(sign_layer)
	face.resized.connect(func() -> void:
		var center: Vector2 = (face.size * 0.5).round()
		SampleBoard.place_pill(pill, center, half)
		sign_layer.position = center)
	item.add_child(holder)
	_send_under(holder, face)
	var name_label: Label = Widgets.label("%s %d" % [Names.operator(kind), 3 - kind % 2], &"legend", _contrast)
	name_label.add_theme_color_override(&"font_color", Color.WHITE if _contrast else Widgets.OP_INK[kind])
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_child(name_label)
	_tray_pills.append(pill)
	_tray_layers.append(sign_layer)
	_tray_lit.append(-1.0)
	return item


func _fill_perf(column: VBoxContainer) -> void:
	column.add_child(Widgets.label("Performance", &"eyebrow", _contrast))
	_perf_label = Widgets.label("measuring", &"mono", _contrast)
	_perf_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_perf_label.add_theme_color_override(&"font_color", Widgets.mute(_contrast))
	column.add_child(_perf_label)


func _fill_menu(column: VBoxContainer, k: float) -> void:
	column.add_child(Widgets.label("Menu sample", &"eyebrow", _contrast))
	var title_px: int = roundi(clampf(46.0 * k, 34.0, 46.0))
	var title: Label = Widgets.label(Names.GAME_TITLE, &"h1", _contrast, title_px)
	var title_material: ShaderMaterial = ShaderMaterial.new()
	title_material.shader = TITLE_SHADER
	title_material.set_shader_parameter(&"u_height", float(title_px) * 1.2)
	title_material.set_shader_parameter(&"u_on", 0.0 if _contrast else 1.0)
	title.material = title_material
	# the layout keeps an unseen copy; the gradient title is under the grain
	var title_place: Label = Widgets.label(Names.GAME_TITLE, &"h1", _contrast, title_px)
	title_place.self_modulate = Color(1, 1, 1, 0)
	column.add_child(title_place)
	_send_under(title_place, title)
	# The page's own line (index.html 449), whole. Here it is 322 px wide
	# (the engine spaces letters by whole pixels: 2 px for the page's 0.2em
	# and for its narrow-screen 0.14em alike), so it wraps in a column
	# narrower than that, as it does at 960x540.
	var sub: Label = Widgets.label(Names.GAME_SUBTITLE, &"sub", _contrast)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(sub)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	var play: Widgets.Cta = Widgets.Cta.new("Play", _contrast)
	play.name = "Play"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(play)
	_send_under(play, play.face)
	var settings: Button = Widgets.quiet_button("Settings", _contrast)
	settings.name = "Settings"
	settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_child(settings)
	column.add_child(buttons)
	column.add_child(Widgets.line(_contrast))
	var sound: Widgets.Switch = Widgets.Switch.new(true, _contrast)
	sound.name = "Sound"
	sound.slide_seconds = 0.0 if _reduced else 0.18
	_sound_switch = sound
	column.add_child(Widgets.row("Sound", sound, _contrast))
	_send_under(sound, sound.face)
	column.add_child(Widgets.line(_contrast))


func _fill_controls(column: VBoxContainer) -> void:
	_status_label = Widgets.label("Graphics", &"eyebrow", _contrast)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status_label)
	_graphics_bar = Widgets.segment(GRAPHICS_NAMES, _graphics, _contrast, _set_graphics)
	_name_children(_graphics_bar, "Graphics")
	column.add_child(_graphics_bar)
	var modes: HBoxContainer = HBoxContainer.new()
	modes.add_theme_constant_override(&"separation", 6)
	var mode_names: PackedStringArray = ["Reduced motion", "High contrast"]
	for i: int in mode_names.size():
		var button: Button = Widgets.quiet_button(mode_names[i], _contrast, true)
		button.name = "Mode%d" % i
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggled.connect(_set_reduced if i == 0 else _set_contrast)
		modes.add_child(button)
		_mode_buttons.append(button)
	column.add_child(modes)
	var stress_names: PackedStringArray = PackedStringArray()
	for count: int in STRESS_STEPS:
		stress_names.append("Stress 0" if count == 0 else str(count))
	_stress_bar = Widgets.segment(stress_names, STRESS_STEPS.find(_stress), _contrast, _set_stress)
	_name_children(_stress_bar, "Stress")
	column.add_child(_stress_bar)
	var extras: HBoxContainer = HBoxContainer.new()
	extras.add_theme_constant_override(&"separation", 4)
	for i: int in EXTRA_NAMES.size():
		var button: Button = Widgets.quiet_button(EXTRA_NAMES[i], _contrast, true)
		button.name = "Extra%d" % i
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 12)
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var box: StyleBoxFlat = button.get_theme_stylebox(state) as StyleBoxFlat
			box.content_margin_left = 6.0
			box.content_margin_right = 6.0
		button.pressed.connect(_toggle_extra.bind(i))
		extras.add_child(button)
		_extra_buttons.append(button)
	column.add_child(extras)


func _name_children(bar: Control, prefix: String) -> void:
	for i: int in bar.get_child_count():
		bar.get_child(i).name = "%s%d" % [prefix, i]


# ----------------------------------------------------------------------------
# Every frame
# ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real: float = float(now - _last_usec) / 1000000.0
	_last_usec = now
	_note_frame(real)
	_run_time += real
	# index.html 1946: the page clamps a frame's step to 0.05 s
	var dt: float = clampf(delta, 0.0, 0.05)
	# The time never wraps: a wrap would move every drop, dash and ray of a
	# lit aura in one frame (their rates do not close on any round number).
	# A float keeps half a millisecond for more than two hours.
	if _opt_freeze >= 0.0:
		_time = _opt_freeze
	elif not _reduced:
		_time += dt
	_board.step(dt)
	_apply_stage()
	_feed_shaders()
	_feed_hud()
	_sync_faces()
	_perf_wait -= real
	if _perf_wait <= 0.0:
		_perf_wait = 0.25
		_draw_calls = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_show_perf()
	_step_unattended(real)


## True while the shader grain steps: only at the Full level and without
## reduced motion. The Light level's grain is still (index.html 1996's still
## case), as its draft says: the one fast element is not on phones.
func _grain_steps() -> bool:
	return _full_graphics() and not _reduced


## Sends this frame's shader values; each is sent only when it changed.
func _feed_shaders() -> void:
	var window: Window = get_window()
	var res: Vector2 = Vector2(window.size)
	var px: float = res.x / maxf(size.x, 1.0)
	# Under reduced motion _time stands still, so a falling aura keeps its
	# pattern while it fades.
	var grain: float = float(int(floorf(_time * GRAIN_STEPS_PER_SECOND)) % 251) if _grain_steps() else 0.0
	_board.set_shader_frame(_time, grain, res.y)
	_use_grain_tile()
	Widgets.send(_sent, _overlay_material, &"u_res", res)
	if _stage.material == null:
		return
	# The stage knows the pills only while the shader gate is open (the Full
	# level's wash and reflection); stage_act() carries the gate.
	var gate: float = _board.shader_gate()
	for kind: int in mini(_board.operator_count(), STAGE_PILLS):
		if gate > 0.0:
			var pill: Rect2 = _board.stage_pill(kind)
			var center: Vector2 = (_board.position + pill.position) * px
			_pills[kind] = Vector4(center.x, res.y - center.y, pill.size.x * px, pill.size.y * px)
			_acts[kind] = _board.stage_act(kind)
			_weights[kind] = _board.stage_reflection_weight(kind)
			_kinds[kind] = kind
		else:
			_pills[kind] = Vector4.ZERO
			_acts[kind] = 0.0
	var room: float = size.y - (_board.position.y + _board.floor_y())
	var reflect: float = gate if StageLight.reflection_shown(_portrait, false, false, room, _board.cell) else 0.0
	var violet: Vector4 = Vector4.ZERO
	if _violet:
		var at: Vector2 = (_board.position + Vector2(_board.size.x * 0.5, _board.size.y * 0.3)) * px
		violet = Vector4(at.x, res.y - at.y, _board.size.x * 0.55 * px, VIOLET_STRENGTH)
	var material: ShaderMaterial = _stage.material as ShaderMaterial
	Widgets.send(_sent, material, &"u_res", res)
	if _exact:
		# only the single pass draws something that moves with the time
		Widgets.send(_sent, material, &"u_time", _time)
	Widgets.send(_sent, material, &"u_grain", grain)
	Widgets.send(_sent, material, &"u_pill", _pills)
	Widgets.send(_sent, material, &"u_act", _acts)
	Widgets.send(_sent, material, &"u_refw", _weights)
	Widgets.send(_sent, material, &"u_kind", _kinds)
	Widgets.send(_sent, material, &"u_floor", res.y - (_board.position.y + _board.floor_y()) * px)
	Widgets.send(_sent, material, &"u_wash", _board.wash())
	Widgets.send(_sent, material, &"u_reflect", reflect)
	Widgets.send(_sent, material, &"u_violet", violet)


## The tray follows the board's lights; a pill and its sign are touched only
## when their operator's level changed. The gauge's mark only moves.
func _feed_hud() -> void:
	for kind: int in _tray_pills.size():
		if not is_instance_valid(_tray_pills[kind]):
			continue
		var level: float = _board.light_level(kind)
		if _tray_lit[kind] != level:
			_tray_lit[kind] = level
			_tray_pills[kind].set_instance_shader_parameter(&"lit", SampleBoard.page_ease(level))
			_tray_layers[kind].queue_redraw()
	if _gauge != null and is_instance_valid(_gauge) and not _reduced:
		_gauge.value = 0.5 + 0.16 * sin(_time * 0.21)


# ----------------------------------------------------------------------------
# Performance
# ----------------------------------------------------------------------------

func _note_frame(seconds: float) -> void:
	_ring.append(seconds)
	_ring_sum += seconds
	while _ring.size() - _ring_head > 1 and _ring_sum - _ring[_ring_head] >= PERF_WINDOW_SECONDS:
		_ring_sum -= _ring[_ring_head]
		_ring_head += 1
	if _ring_head > 8192:
		_ring = _ring.slice(_ring_head)
		_ring_head = 0


func _show_perf() -> void:
	if _perf_label == null or not is_instance_valid(_perf_label):
		return
	var count: int = _ring.size() - _ring_head
	var worst: float = 0.0
	for i: int in range(_ring_head, _ring.size()):
		worst = maxf(worst, _ring[i])
	var mean: float = _ring_sum / float(maxi(count, 1))
	var window: Window = get_window()
	_perf_label.text = "%d fps · mean %.1f ms · worst %.1f ms (last 2 s)\n%s · %s\n%d shader auras lit · grain %s · %d draw calls · vsync %s · %d x %d px" % [
		roundi(1.0 / maxf(mean, 0.000001)), mean * 1000.0, worst * 1000.0,
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
		_board.lit_shader_auras(), "none" if _contrast else ("steps" if _grain_steps() else "still"),
		_draw_calls, "on" if _vsync else "off", window.size.x, window.size.y]


func _step_unattended(real: float) -> void:
	if _opt_keys != "":
		_keys_wait -= real
		if _keys_wait <= 0.0:
			_keys_wait = 0.3
			var press: InputEventKey = InputEventKey.new()
			press.keycode = OS.find_keycode_from_string(_opt_keys[0])
			press.pressed = true
			_opt_keys = _opt_keys.substr(1)
			Input.parse_input_event(press)
	if _opt_shot != "":
		if _shot_started and _run_time > _opt_at + SHOT_WATCHDOG_SECONDS:
			# The window stopped drawing (seen on macOS when it was hidden):
			# say so and quit rather than wait for the caller's timeout.
			print("look_showcase: no frame was drawn for %.0f s; %s was not saved" % [SHOT_WATCHDOG_SECONDS, _opt_shot])
			get_tree().quit(4)
			return
		if _run_time >= _opt_at and not _shot_started:
			# The window system may have resized the window (seen on macOS
			# when one run follows another): ask again and wait.
			var shot_window: Window = get_window()
			if _opt_size != Vector2i.ZERO and shot_window.size != _opt_size and _size_retries < 5:
				_size_retries += 1
				print("look_showcase: the window is %s, not %s; setting it again" % [shot_window.size, _opt_size])
				shot_window.mode = Window.MODE_WINDOWED
				shot_window.size = _opt_size
				_opt_at = _run_time + 1.2
				return
			_shot_started = true
			_save_shot()
		return
	if _opt_seconds <= 0.0 or _measure_done:
		return
	if _run_time < WARM_UP_SECONDS:
		return
	_measure_sum += real
	_measure_worst = maxf(_measure_worst, real)
	_measure_frames += 1
	_measure_auras = maxi(_measure_auras, _board.lit_shader_auras())
	if _measure_sum < _opt_seconds:
		return
	_measure_done = true
	var mean: float = _measure_sum / float(maxi(_measure_frames, 1))
	var window: Window = get_window()
	print("LOOK_SHOWCASE stress=%d graphics=%s grain=%s reduced=%s contrast=%s exact=%s shader_auras=%d fps=%.1f mean_ms=%.2f worst_ms=%.2f frames=%d seconds=%.1f draw_calls=%d vsync=%s window=%dx%d renderer=%s driver=%s adapter=\"%s\" api=\"%s\"" % [
		_stress, "full" if _full_graphics() else "light", "stepping" if _grain_steps() and not _contrast else "still",
		_reduced, _contrast, _exact, _measure_auras,
		1.0 / maxf(mean, 0.000001), mean * 1000.0, _measure_worst * 1000.0, _measure_frames, _measure_sum,
		_draw_calls, "on" if _vsync else "off", window.size.x, window.size.y,
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	if _opt_quit:
		get_tree().quit(0)


func _save_shot() -> void:
	if DisplayServer.get_name() == "headless":
		print("look_showcase: --shot needs a display; nothing was saved")
		get_tree().quit(2)
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(_opt_shot)
	if error != OK:
		print("look_showcase: could not save ", _opt_shot, " (error ", error, ")")
		get_tree().quit(3)
		return
	print("look_showcase: saved %s (%d x %d)" % [_opt_shot, image.get_width(), image.get_height()])
	get_tree().quit(0)
