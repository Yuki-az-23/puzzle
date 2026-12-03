extends ColorRect
## FilmLayer: the landing page's two fixed layers over the board, in one
## full-rect quad (film_overlay.gdshader): the CSS vignette and the film grain
## (a 220 CSS px tile at 0.42 that never moves; film_grain.gd). On the board
## it sits above the board's layers and below the Overlay (cursor) and the
## HUD, as the page puts it over the stage and the pills and under reading
## text (look port plan 2026-11-24 T3).
##
##     const FilmLayer := preload("res://src/ui/look/film_layer.gd")
##     var film: FilmLayer = FilmLayer.new()   # named "FilmLayer"
##     board.add_child(film)
##
## The tile is the baked one nearest the display's scale (1x, 2x or 3x,
## FilmGrain.BAKED_SIDES), drawn one texel per window pixel, so a speck is
## one pixel on any display and no tile is ever made during play (a single-
## threaded web build could not make one on a worker thread). That is a call
## of the port: a 1.5x display gets the 2x tile's noise.
##
## Levels (LookLevel.film_shown()): shown at Full, Light and under reduced
## motion (still: the tile never moves), not in high contrast. `level()` is
## the layer's gate 0..1: it falls over StageLight.FALL_SECONDS (0.8 s) into
## high contrast and rises over RISE_SECONDS (0.5 s) out of it, so neither
## the grain nor the vignette is ever cut in one frame. The node is hidden
## only while the gate is 0. `_process` runs only while the gate moves;
## `step(delta)` is the same for tests. It takes no input and no focus.
##
## `use_title_film()` gives the title screen (and the creator splash, which
## stands on the same ground) its mock's film instead of the
## page's (title.html: grain as strong as its 0.045, a vignette of 75% 75% at the centre
## that starts at 55% and reaches 0.55): a quieter grain under reading text
## and a deeper edge. The board keeps the page's values.

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const FilmGrain := preload("res://src/ui/look/film_grain.gd")
const OVERLAY_SHADER: Shader = preload("res://src/ui/look/film_overlay.gdshader")

## The grain's strength on the title. The mock's .grain is 0.045 of a
## denser tile; 0.08 of ours gives the same measured speckle (a pixel
## spread of about 2.6 of 255 on the ground).
const TITLE_GRAIN := 0.08

var _material: ShaderMaterial = null
var _gate: float = 1.0
var _gate_set: bool = false
var _level: StringName = LookLevel.FULL
var _tile_side: int = 0


func _init() -> void:
	name = "FilmLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	color = Color(0.0, 0.0, 0.0, 0.0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_material = ShaderMaterial.new()
	_material.shader = OVERLAY_SHADER
	material = _material
	set_process(false)


func _enter_tree() -> void:
	ThemePalette.connect_changed(_on_setting_changed)
	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_push):
		viewport.size_changed.connect(_push)
	_use_tile()
	set_graphics(LookLevel.of_settings(ThemePalette.settings()))


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)
	var viewport: Viewport = get_viewport()
	if viewport != null and viewport.size_changed.is_connected(_push):
		viewport.size_changed.disconnect(_push)


## The effective look level (LookLevel.LEVELS); the first call sets the
## gate at once, later ones ease it.
func set_graphics(look_level: StringName) -> void:
	if look_level not in LookLevel.LEVELS:
		return
	_level = look_level
	if not _gate_set:
		_gate_set = true
		_gate = _target()
	_push()
	set_process(_gate != _target())


## The title's film: the mock's grain strength and vignette (see header).
func use_title_film() -> void:
	_material.set_shader_parameter(&"u_grain_k", TITLE_GRAIN)
	_material.set_shader_parameter(&"u_vig_at", Vector2(0.5, 0.5))
	_material.set_shader_parameter(&"u_vig_radii", Vector2(0.75, 0.75))
	_material.set_shader_parameter(&"u_vig_from", 0.55)
	_material.set_shader_parameter(&"u_vig_max", 0.55)


## The film's gate 0..1 (grain and vignette together).
func level() -> float:
	return _gate


## The film is wanted at this level (it may still be easing).
func film_wanted() -> bool:
	return LookLevel.film_shown(_level)


## The baked tile's side in texels.
func tile_side() -> int:
	return _tile_side


## The baked scale nearest the display's: 1, 2 or 3.
static func baked_scale(screen_scale: float) -> int:
	return clampi(roundi(screen_scale), 1, 3)


func _process(delta: float) -> void:
	step(delta)


## One frame of `delta` seconds of the gate's ease.
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	var target: float = _target()
	if target > _gate:
		_gate = minf(target, _gate + delta / StageLight.RISE_SECONDS)
	else:
		_gate = maxf(target, _gate - delta / StageLight.FALL_SECONDS)
	_push()
	set_process(_gate != target)


func _target() -> float:
	return 1.0 if film_wanted() else 0.0


func _use_tile() -> void:
	var dpr: int = baked_scale(DisplayServer.screen_get_scale() if is_inside_tree() else 1.0)
	var texture: Texture2D = FilmGrain.request(float(dpr))
	if texture == null:
		return
	_tile_side = FilmGrain.texels(float(dpr))
	_material.set_shader_parameter(&"u_tile", texture)
	_material.set_shader_parameter(&"u_tile_px", float(_tile_side))


func _push() -> void:
	if _material == null:
		return
	var res: Vector2 = size
	if is_inside_tree():
		var viewport: Viewport = get_viewport()
		if viewport is Window:
			res = Vector2((viewport as Window).size)
		elif viewport is SubViewport:
			res = Vector2((viewport as SubViewport).size)
	_material.set_shader_parameter(&"u_res", res)
	_material.set_shader_parameter(&"u_grain_on", _gate if _tile_side > 0 else 0.0)
	_material.set_shader_parameter(&"u_vig_on", _gate)
	visible = _gate > 0.0


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	set_graphics(LookLevel.of_settings(ThemePalette.settings()))
