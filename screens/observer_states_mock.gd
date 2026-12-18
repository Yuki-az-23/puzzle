extends SceneTree
## Owner mock of the Observer's forecast and ready look (first world, Parts
## D and E; GridCell FORECAST AND READY): real GridCells on the board's
## ground in three states, short (a forecast under the need: the ghost count
## and arc), ready (the forecast wins: the play triangle and, at Full, the
## breath at its peak) and over (too many: the calm spill), at 104 px and
## 32 px, in the normal look (Full graphics) and in high contrast. One PNG
## per look and size, the 32 px ones also four times larger (nearest), so
## the small cell can be judged pixel by pixel. Not part of the game: the
## Web preset leaves screens/ out.
##
## It needs a display (PNGs come from the window):
##   $GODOT --path . --script res://screens/observer_states_mock.gd -- --out /tmp/observer_mock
## --out DIR (default user://observer_mock/). Headless it prints that it
## saves nothing and exits 0. It points SettingsManager at a scratch file and
## puts the player's settings path back before it quits. Exit code: 0, or 1
## when a PNG could not be written or the autoloads are missing.

const GridCell := preload("res://src/grid/grid_cell.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const GRID_CELL_SCENE: PackedScene = preload("res://src/grid/grid_cell.tscn")

const DEFAULT_OUT: String = "user://observer_mock/"
const SCRATCH_SETTINGS: String = "user://observer_mock_settings.cfg"
const SIZES: Array[int] = [104, 32]
const STATES: Array[StringName] = [&"short", &"ready", &"over"]
## The gap round and between the cells (px) and the zoom of a small shot.
const GAP: int = 24
const ZOOM_SMALL: int = 4

var _out_dir: String = DEFAULT_OUT
var _settings: Node = null
var _real_settings_path: String = ""
var _saved: PackedStringArray = PackedStringArray()
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find("--out")
	if at >= 0 and at + 1 < args.size():
		_out_dir = args[at + 1]
	if not _out_dir.ends_with("/"):
		_out_dir += "/"
	if DisplayServer.get_name() == "headless":
		print("observer_states_mock: headless, no PNGs (run it with a display)")
		quit(0)
		return
	_settings = root.get_node_or_null("SettingsManager")
	if _settings == null:
		print("observer_states_mock: the autoloads are missing")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_real_settings_path = _settings.get(&"settings_path")
	var scratch: String = SCRATCH_SETTINGS.replace(".cfg", "_%d.cfg" % OS.get_process_id())
	_settings.set(&"settings_path", scratch)
	_settings.call(&"load_from_disk")
	_settings.call(&"set_reduced_motion", false)
	_settings.call(&"set_color_blind_mode", &"off")
	_settings.call(&"set_graphics", &"full", false)
	for high_contrast: bool in [false, true]:
		_settings.call(&"set_high_contrast", high_contrast)
		for extent: int in SIZES:
			await _shoot(extent, high_contrast)
	_restore(scratch)
	print("observer_states_mock: %d PNG(s) in %s" % [_saved.size(), ProjectSettings.globalize_path(_out_dir)])
	for path: String in _saved:
		print("  " + path)
	quit(1 if _failed > 0 else 0)


## One picture: the three states side by side at `extent` px.
func _shoot(extent: int, high_contrast: bool) -> void:
	var width: int = GAP + STATES.size() * (extent + GAP)
	var height: int = extent + GAP * 2
	# One window pixel per cell pixel: no stretch to the game's base size.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 1.0
	root.size = Vector2i(width, height)
	var ground: ColorRect = ColorRect.new()
	ground.color = UiStyle.color(&"board.bg")
	ground.size = Vector2(width, height)
	root.add_child(ground)
	var cells: Array[GridCell] = []
	for i: int in STATES.size():
		var cell: GridCell = GRID_CELL_SCENE.instantiate() as GridCell
		cell.configure(Vector2i(i, 0))
		cell.position = Vector2(GAP + i * (extent + GAP), GAP)
		cell.size = Vector2(extent, extent)
		cell.custom_minimum_size = Vector2(extent, extent)
		ground.add_child(cell)
		cell.set_collector(0, [0] as Array[int], 4)
		cell.forecast_shown = true
		match STATES[i]:
			&"short":
				cell.set_delivered(1)
				cell.set_forecast(3, 4, GameTypes.ZONE_SHORT)
			&"ready":
				cell.set_delivered(1)
				cell.set_forecast(4, 4, GameTypes.ZONE_EXACT)
				cell.set_ready(true)
			&"over":
				cell.set_delivered(2)
				cell.set_forecast(6, 4, GameTypes.ZONE_OVER)
		cells.append(cell)
	# Settle every light, then hold the breath at its peak (half a period
	# after the ready look came on) and stop the clock there.
	for cell: GridCell in cells:
		cell.set_process(false)
		cell._process(1.0)
		cell._process(StageLight.BREATH_PERIOD * 0.5 - 1.0)
		cell.queue_redraw()
	for frame: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var name: String = "observer_%s_%dpx" % ["high_contrast" if high_contrast else "normal", extent]
	_save(image, name)
	if extent < 64 and image != null:
		var zoomed: Image = image.duplicate() as Image
		zoomed.resize(image.get_width() * ZOOM_SMALL, image.get_height() * ZOOM_SMALL, Image.INTERPOLATE_NEAREST)
		_save(zoomed, name + "_x%d" % ZOOM_SMALL)
	ground.queue_free()
	await process_frame


func _save(image: Image, name: String) -> void:
	var path: String = ProjectSettings.globalize_path(_out_dir + name + ".png")
	if image != null and image.save_png(path) == OK:
		_saved.append(path)
	else:
		_failed += 1
		print("observer_states_mock: could not save %s" % path)


func _restore(scratch: String) -> void:
	if _settings == null or _real_settings_path.is_empty():
		return
	# A pending save goes to the scratch file, never to the player's.
	_settings.call(&"flush")
	_settings.set(&"settings_path", _real_settings_path)
	_settings.call(&"load_from_disk")
	if FileAccess.file_exists(scratch):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))
