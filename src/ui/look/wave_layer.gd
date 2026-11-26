extends Control
## WaveLayer: the forward waves of a replayed pulse on the game's board (look
## port plan 2026-11-24 T5; port design 9a). The board puts it between its
## PathLayer and its OperatorLayer, over the grid's rect, and feeds it the
## ReplayLightPlan of each pulse and its look clock every frame:
##
##     const WaveLayer := preload("res://src/ui/look/wave_layer.gd")
##     var waves: WaveLayer = WaveLayer.new()       # named "WaveLayer"
##     waves.grid_size = Vector2i(cols, rows)
##     waves.show_plan(plan)                        # at the press of Pulse
##     waves.advance(clock)                         # every frame
##     waves.fade_out()                             # skip, rewind, a new level
##
## The maths is LookWave's with each front's own speed (ReplayLightPlan
## .front_value()): a point's light is a constant times LookWave.envelope(),
## which rises from 5 % to its peak in 0.565 s and falls in 0.695 s. Fronts
## that meet are summed and soft-capped at LookWave.OVERLAP_CAP (1.2 x one
## peak). One front's peak is WAVE_GAIN (0.2) linear light at Full and
## BAND_GAIN alpha at Light. The colours are LookWave.WAVE_COLORS: no red.
##
## Levels: at Full ONE additive ColorRect "Waves" with wave.gdshader (eight
## front slots, a fixed loop); at Light a child "Bands" draws each front as
## a soft band of vertex colours (one triangle array per front, no shader);
## nothing under reduced motion or in high contrast (LookWave.wave_shown()).
## The two gates (shader, bands) move like a light while a front is alive:
## a change of the Graphics level, reduced motion or high contrast lets a
## front fall over StageLight.FALL_SECONDS or rise over RISE_SECONDS, never
## cut or shown in one frame; while nothing is alive they are set at once.
## `fade_out()` lets every live front fall over FALL_SECONDS (the gates go
## to 0), then forgets them; the next `show_plan()` opens the gates again,
## rising.
##
## SLOTS. The shader has LookWave.WAVE_SLOTS (8) front slots, and the bands
## the same budget. A front gets a slot only within ADMIT_SECONDS of its start
## (while it is still dark, see ReplayLightPlan FRONTS) and keeps it until it
## ends; a front that finds every slot taken then is never drawn. So no front
## pops in mid-envelope when a slot frees, and none is cut to make room.
##
## COST. At Light each band vertex needs the capped sum of every front at its
## point. Each frame the live fronts are copied into flat arrays with a
## bounding box each, and a vertex adds only the fronts whose box holds it
## (`share_evaluations()` counts those extra evaluations, for the tests).
##
## It takes no input and no focus, and does no work while nothing is alive:
## once its plans and fronts are gone it hides and stops redrawing
## (`bands_redraws()` counts the Bands redraws it asked for).

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const LookWave := preload("res://src/ui/look/look_wave.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const WAVE_SHADER: Shader = preload("res://src/ui/look/wave.gdshader")

## Linear light of one front's peak in the wave shader (design call: 0.2).
const WAVE_GAIN: float = 0.2
## Alpha of one front's peak in the Light level's bands.
const BAND_GAIN: float = 0.22
## Samples along a band, and vertices across it (in half widths).
const BAND_STEPS: int = 16
const BAND_ACROSS: PackedFloat32Array = [-2.0, -1.0, 0.0, 1.0, 2.0]
## Seconds after its start within which a front may still take a free slot.
const ADMIT_SECONDS: float = 0.1
## Half widths across a front past which its light counts as none (exp(-9)).
const BOX_HALF_WIDTHS: float = 3.0

## The grid's columns and rows (the shader's u_cells).
var grid_size: Vector2i = Vector2i.ONE:
	set(value):
		grid_size = Vector2i(maxi(1, value.x), maxi(1, value.y))
		if _material != null:
			_material.set_shader_parameter(&"u_cells", Vector2(grid_size))

var _plans: Array[ReplayLightPlan] = []
var _fronts: Array[Dictionary] = []
var _clock: float = 0.0
var _clock_set: bool = false
var _shader_gate: float = 0.0
var _band_gate: float = 0.0
var _fading: bool = false
## Slot owners: front id -> front, in the order they were given a slot.
var _slots: Dictionary[String, Dictionary] = {}
## Fronts alive that found no slot (never drawn).
var _left_out: Dictionary[String, bool] = {}
var _idle: bool = true
var _redraws: int = 0
var _evaluations: int = 0
## The live fronts as flat data (see COST), rebuilt each frame.
var _f_origin: PackedVector2Array = PackedVector2Array()
var _f_dir: PackedVector2Array = PackedVector2Array()
var _f_crest: PackedFloat32Array = PackedFloat32Array()
var _f_length: PackedFloat32Array = PackedFloat32Array()
var _f_speed: PackedFloat32Array = PackedFloat32Array()
var _f_box: Array[Rect2] = []
var _material: ShaderMaterial = null
var _rect: ColorRect = null
var _bands: Node2D = null
var _wa: PackedVector4Array = PackedVector4Array()
var _wb: PackedVector4Array = PackedVector4Array()
var _wc: PackedVector4Array = PackedVector4Array()
var _band_indices: PackedInt32Array = PackedInt32Array()
var _band_points: PackedVector2Array = PackedVector2Array()
var _band_tints: PackedColorArray = PackedColorArray()


func _init() -> void:
	name = "WaveLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_wa.resize(LookWave.WAVE_SLOTS)
	_wb.resize(LookWave.WAVE_SLOTS)
	_wc.resize(LookWave.WAVE_SLOTS)
	_material = ShaderMaterial.new()
	_material.shader = WAVE_SHADER
	_material.set_shader_parameter(&"u_cells", Vector2(grid_size))
	_material.set_shader_parameter(&"u_shape", Vector4(LookWave.WAVE_SPEED, LookWave.WAVE_RISE, LookWave.WAVE_FALL, LookWave.WAVE_HALF))
	_material.set_shader_parameter(&"u_shape2", Vector4(LookWave.WAVE_WIDEN, LookWave.WAVE_FADE, LookWave.WAVE_BACK, 0.0))
	_material.set_shader_parameter(&"u_cap", Vector2(LookWave.OVERLAP_KNEE, LookWave.OVERLAP_CAP))
	var colors: PackedVector4Array = PackedVector4Array()
	for color: Color in LookWave.WAVE_COLORS:
		colors.append(Vector4(color.r, color.g, color.b, 1.0))
	colors.append(Vector4(LookWave.WAVE_PRISM_B.r, LookWave.WAVE_PRISM_B.g, LookWave.WAVE_PRISM_B.b, 1.0))
	_material.set_shader_parameter(&"u_colors", colors)
	_rect = ColorRect.new()
	_rect.name = "Waves"
	# a shader that fails to compile draws this colour: nothing
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)
	_bands = Node2D.new()
	_bands.name = "Bands"
	_bands.material = LightTextures.additive_material()
	_bands.draw.connect(_draw_bands)
	add_child(_bands)
	resized.connect(_on_resized)


## Starts drawing `plan`'s fronts (a new pulse). Earlier pulses' fronts that
## are still alive stay until they end.
func show_plan(plan: ReplayLightPlan) -> void:
	if plan == null:
		return
	_fading = false
	_idle = false
	if not _plans.has(plan):
		_plans.append(plan)


## Lets every live front fall over StageLight.FALL_SECONDS, then forgets it.
func fade_out() -> void:
	if _plans.is_empty():
		return
	_fading = true


## Moves to the board's clock `now` (seconds, only forward) and draws.
func advance(now: float) -> void:
	var delta: float = now - _clock if _clock_set else 0.0
	_clock = now
	_clock_set = true
	if _idle:
		return
	_collect()
	_step_gates(maxf(delta, 0.0))
	if _fading and wave_gate() <= 0.0:
		_plans.clear()
		_fronts.clear()
		_slots.clear()
		_left_out.clear()
		_fading = false
	if _plans.is_empty() and _fronts.is_empty():
		_hide()
		_idle = true
		return
	_update_shader()
	_pack_fronts()
	_redraw_bands()


## Fronts lit this frame (0 once the gates have closed).
func lit_fronts() -> int:
	return _fronts.size() if wave_gate() > 0.0 else 0


## The fronts drawn this frame.
func fronts_now() -> Array[Dictionary]:
	return _fronts


## Whether the layer has stopped working (nothing alive, already hidden).
func is_idle() -> bool:
	return _idle


## Bands redraws asked for so far (see COST).
func bands_redraws() -> int:
	return _redraws


## Extra front evaluations the bands' shares have needed so far (see COST).
func share_evaluations() -> int:
	return _evaluations


## The higher of the two gates.
func wave_gate() -> float:
	return maxf(_shader_gate, _band_gate)


## (shader gate, band gate).
func wave_gates() -> Vector2:
	return Vector2(_shader_gate, _band_gate)


## Whether the wave shader's rect is drawn this frame.
func shader_drawn() -> bool:
	return _rect.visible


## The wave's light at `point` (cells) as drawn now, in shares of one
## front's peak (before the gain): the plans' capped sum times the higher
## gate. 0 when nothing shows.
func brightness_at(point: Vector2) -> float:
	var sum: float = 0.0
	for front: Dictionary in _fronts:
		sum += ReplayLightPlan.front_value(front, point, _clock)
	return LookWave.soft_cap(sum) * wave_gate()


## The gates' targets for the current settings: (shader, bands).
static func wanted_gates(look: StringName) -> Vector2:
	var reduced: bool = look == LookLevel.REDUCED
	var contrast: bool = look == LookLevel.CONTRAST
	if not LookWave.wave_shown(reduced, contrast):
		return Vector2.ZERO
	return Vector2(1.0, 0.0) if LookLevel.wave_shader(look) else Vector2(0.0, 1.0)


## The fronts alive now that hold a slot (see SLOTS).
func _collect() -> void:
	var alive: Dictionary[String, Dictionary] = {}
	var keep: Array[ReplayLightPlan] = []
	for plan: ReplayLightPlan in _plans:
		if plan.fronts_pending(_clock):
			keep.append(plan)
		var prefix: String = "%d|" % plan.get_instance_id()
		for front: Dictionary in plan.fronts:
			if ReplayLightPlan.front_alive(front, _clock):
				alive[prefix + String(front["key"])] = front
	_plans = keep
	var slots: Dictionary[String, Dictionary] = {}
	for id: String in _slots:
		if alive.has(id):
			slots[id] = alive[id]
	var left_out: Dictionary[String, bool] = {}
	for id: String in alive:
		if slots.has(id):
			continue
		var front: Dictionary = alive[id]
		var fresh: bool = _clock - ReplayLightPlan.front_start(front) <= ADMIT_SECONDS
		if fresh and not _left_out.has(id) and slots.size() < LookWave.WAVE_SLOTS:
			slots[id] = front
		else:
			left_out[id] = true
	_slots = slots
	_left_out = left_out
	_fronts.clear()
	for id: String in _slots:
		_fronts.append(_slots[id])


func _step_gates(delta: float) -> void:
	var want: Vector2 = wanted_gates(LookLevel.of_settings(ThemePalette.settings()))
	if _fading:
		want = Vector2.ZERO
	if _fronts.is_empty() and not _fading:
		_shader_gate = want.x
		_band_gate = want.y
		return
	_shader_gate = _toward(_shader_gate, want.x, delta)
	_band_gate = _toward(_band_gate, want.y, delta)


static func _toward(value: float, target: float, delta: float) -> float:
	if target > value:
		return minf(target, value + delta / StageLight.RISE_SECONDS)
	return maxf(target, value - delta / StageLight.FALL_SECONDS)


func _hide() -> void:
	if _rect.visible:
		_rect.visible = false
	_fronts.clear()
	_redraw_bands()


func _redraw_bands() -> void:
	_redraws += 1
	_bands.queue_redraw()


## The live fronts as flat data with a bounding box each (see COST).
func _pack_fronts() -> void:
	var count: int = _fronts.size()
	_f_origin.resize(count)
	_f_dir.resize(count)
	_f_crest.resize(count)
	_f_length.resize(count)
	_f_speed.resize(count)
	_f_box.resize(count)
	for i: int in count:
		var front: Dictionary = _fronts[i]
		var origin: Vector2 = front["origin"]
		var dir: Vector2 = front["dir"]
		var length: float = front["length"]
		_f_origin[i] = origin
		_f_dir[i] = dir
		_f_crest[i] = front["t_crest"]
		_f_length[i] = length
		_f_speed[i] = front["speed"]
		var reach: float = LookWave.half_width(length) * BOX_HALF_WIDTHS
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var box: Rect2 = Rect2(origin - dir * LookWave.WAVE_BACK, Vector2.ZERO)
		box = box.expand(origin + dir * length)
		box = box.expand(origin - dir * LookWave.WAVE_BACK + side * reach)
		box = box.expand(origin - dir * LookWave.WAVE_BACK - side * reach)
		box = box.expand(origin + dir * length + side * reach)
		box = box.expand(origin + dir * length - side * reach)
		_f_box[i] = box


## Front `i`'s light at `point` (ReplayLightPlan.front_value() on the flat data).
func _value(i: int, point: Vector2) -> float:
	var dir: Vector2 = _f_dir[i]
	var rel: Vector2 = point - _f_origin[i]
	var d: float = rel.dot(dir)
	var form: float = LookWave.shape(d, rel.dot(Vector2(-dir.y, dir.x)), _f_length[i])
	if form <= 0.0:
		return 0.0
	return form * LookWave.envelope(_clock - _f_crest[i] - d / _f_speed[i])


func _on_resized() -> void:
	_rect.position = Vector2.ZERO
	_rect.size = size


func _update_shader() -> void:
	var shown: bool = _shader_gate > 0.0 and not _fronts.is_empty()
	if _rect.visible != shown:
		_rect.visible = shown
	if not shown:
		return
	for i: int in LookWave.WAVE_SLOTS:
		if i < _fronts.size():
			var front: Dictionary = _fronts[i]
			var origin: Vector2 = front["origin"]
			var dir: Vector2 = front["dir"]
			_wa[i] = Vector4(origin.x, origin.y, dir.x, dir.y)
			_wb[i] = Vector4(_clock - float(front["t_crest"]), front["length"], float(front["kind"]), 1.0)
			_wc[i] = Vector4(front["speed"], 0.0, 0.0, 0.0)
		else:
			_wb[i] = Vector4.ZERO
			_wc[i] = Vector4.ZERO
	_material.set_shader_parameter(&"u_wa", _wa)
	_material.set_shader_parameter(&"u_wb", _wb)
	_material.set_shader_parameter(&"u_wc", _wc)
	_material.set_shader_parameter(&"u_time", _clock)
	_material.set_shader_parameter(&"u_gain", WAVE_GAIN * _shader_gate)


## The Light level's bands: each front a soft band of vertex colours, its
## share of the capped sum at every vertex (as the shader's).
func _draw_bands() -> void:
	if _fronts.is_empty() or _band_gate <= 0.0:
		return
	var cell: Vector2 = size / Vector2(grid_size)
	var lanes: int = BAND_ACROSS.size()
	if _band_indices.is_empty():
		for n: int in BAND_STEPS:
			for k: int in lanes - 1:
				var a: int = n * lanes + k
				var b: int = a + lanes
				_band_indices.append_array(PackedInt32Array([a, a + 1, b + 1, a, b + 1, b]))
		_band_points.resize((BAND_STEPS + 1) * lanes)
		_band_tints.resize(_band_points.size())
	var gain: float = BAND_GAIN * _band_gate
	if _f_origin.size() != _fronts.size():
		_pack_fronts()
	for index: int in _fronts.size():
		var front: Dictionary = _fronts[index]
		var origin: Vector2 = _f_origin[index]
		var dir: Vector2 = _f_dir[index]
		var side: Vector2 = Vector2(-dir.y, dir.x)
		var length: float = _f_length[index]
		var others: PackedInt32Array = _overlapping(index)
		var color: Color = LookWave.WAVE_COLORS[clampi(int(front["kind"]), 0, LookWave.WAVE_COLORS.size() - 1)]
		var any: bool = false
		var vertex: int = 0
		for n: int in BAND_STEPS + 1:
			var d: float = lerpf(-LookWave.WAVE_BACK, length, float(n) / float(BAND_STEPS))
			var half: float = LookWave.half_width(d)
			for k: float in BAND_ACROSS:
				var point: Vector2 = origin + dir * d + side * k * half
				var own: float = _share(index, others, point)
				any = any or own > 0.001
				_band_points[vertex] = point * cell
				_band_tints[vertex] = Color(color, own * gain)
				vertex += 1
		if any:
			RenderingServer.canvas_item_add_triangle_array(_bands.get_canvas_item(), _band_indices, _band_points, _band_tints)


## The other fronts whose boxes meet front `index`'s box.
func _overlapping(index: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for j: int in _f_box.size():
		if j != index and _f_box[j].intersects(_f_box[index], true):
			out.append(j)
	return out


## Front `index`'s share of the capped sum at `point`; `others` are the
## fronts that may reach it (_overlapping()).
func _share(index: int, others: PackedInt32Array, point: Vector2) -> float:
	var own: float = _value(index, point)
	if own <= 0.0:
		return 0.0
	var sum: float = own
	for j: int in others:
		if _f_box[j].has_point(point):
			_evaluations += 1
			sum += _value(j, point)
	return own * LookWave.soft_cap(sum) / sum


## Front `index` (of fronts_now())'s share of the capped sum at `point` as
## the bands draw it (for the tests).
func band_share(index: int, point: Vector2) -> float:
	_pack_fronts()
	return _share(index, _overlapping(index), point)
