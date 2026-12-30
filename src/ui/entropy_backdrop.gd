extends ColorRect
## The board's background on every level: one shader on a full-rect
## ColorRect (src/ui/look/board_stage.gdshader). It always draws the landing
## page's stage, and on an entropy level (spec 15.13) the entropy patterns
## over it, which show where chaos sits between order and chaos.
##
##     const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
##     var backdrop: EntropyBackdrop = EntropyBackdrop.new()
##     board.add_child(backdrop); board.move_child(backdrop, 0)  # behind all
##     backdrop.configure(session.entropy)   # null / disabled: stage only
##     backdrop.set_floor(grid_bottom_y, cell_px, room_px)  # the board floor
##     backdrop.set_pills(rects, levels, kinds, weights, keys)  # the pills
##     backdrop.set_pill_levels(levels, weights)  # only their lights moved
##     backdrop.set_chaos(chaos)             # replayed or predicted value
##
## The node is always visible. `is_active()` means "the entropy patterns are
## on" (an enabled entropy level), never visibility; `stage_shown()` means
## the stage is wanted (visible, not high contrast).
##
## THE STAGE (look port plan 2026-11-24 T3, port design sections 4 and 8)
## The page's stage_main (src/ui/look/stage_main.gdshaderinc): its ground,
## each lit operator's tint wash, the pills' soft floor reflection, its
## vignette and tone curve, and its grain. The board gives the pills with
## `set_pills(rects, levels, kinds, weights)`: each pill's box in this node's
## own pixels (a box wider than tall is a pill on its side), its light 0..1
## (the operator view's StageLight level), its operator type (GameTypes.OpType,
## which is the page's pill kind) and an optional weight 0..1 (the view's
## fade-in alpha). At most STAGE_PILLS are kept, the bottom row first (sorted
## by the box's lower edge, then left to right), as the page's reflection
## matters most there; a pill whose lower edge is within one cell of the
## floor reflects at weight 1, any other at REFLECTION_UPPER_ROWS (the
## page's 1 and 0.3). `set_floor(y, cell, room)` puts the floor
## FLOOR_OFFSET cells under the grid's bottom edge (NO_FLOOR upright: no
## reflection) and says how much room the board area has under it.
##
## PILLS THAT GO. An operator removed (a key, a hold, a drag off, a rewind
## to a wave without it) leaves the set while its light may still be up. A
## kept pill with a key and light that a new set_pills() lacks stays as a
## ghost: its last box, light and type, with its weight (which scales both
## its wash and its reflection) falling to 0 over StageLight.FALL_SECONDS,
## then it is dropped. So its light on the stage is never cut in one frame
## (UiStyle.LIGHT_EASE_MIN). Ghosts keep their slots: live pills get
## STAGE_PILLS minus the ghosts. `ghost_count()`, `pill_act(key)`.
##
## Each part follows the effective look level (LookLevel.effective(): the
## Graphics setting, reduced motion, high contrast; `set_graphics()`; the
## node reads it from the settings on every change):
##   - The operators' light on the stage (tint wash, the light in the
##     reflection) only at Full (LookLevel.stage_operators()); `operator_gate()`
##     eases it in over StageLight.RISE_SECONDS and out over FALL_SECONDS.
##   - The floor reflection only at Full, in landscape, with at least half a
##     cell of room (StageLight.reflection_shown(), `reflection_wanted()`);
##     u_reflect (`reflection_level()`) eases the same way, so it is never
##     cut in one frame.
##   - The grain is the page's: it steps GRAIN_STEPS_PER_SEC (14) times a
##     second at Full (`grain_steps()`) and stands still at Light and under
##     reduced motion, where it stays visible (owner answer 4). The step is
##     a whole number 0..GRAIN_CYCLE-1 that only moves the hash.
##   - High contrast: the stage gives way to a flat ground, bg.base (spec
##     14.6's #1a1a1a screen) unless `flat_token` names another token (the
##     title sets board.bg: its mock's high contrast is a pure black
##     ground). `flat_level()`
##     (u_flat) rises over FALL_SECONDS (0.8 s) into high contrast and falls
##     over RISE_SECONDS (0.5 s) out of it: no frame changes it by more than
##     1 / LIGHT_EASE_MIN of its range per second.
##   - The violet stage glow of the earlier Dark Stage is off (u_violet 0, a
##     call of the port design: the page has none); `violet_strength()`.
##   Nothing changes on screen in less than UiStyle.LIGHT_EASE_MIN except
##   the grain's step, which is the page's own and never brighter than
##   0.026 of full scale on black.
##
## THE ENTROPY PATTERNS (`entropy_on`, drawn over the stage)
## The look follows EntropyMood.position() (p, -1 order .. 0 balance .. 1
## chaos), and each state has its own PATTERN, so it never relies on hue:
##   order (p < 0)    a still, rigid lattice, cool
##   balance (p ~ 0)  soft concentric rings that breathe slowly (6 s)
##   chaos (p > 0)    warped, drifting contour lines and a static grain, warm
## The patterns cross-fade with p. Everything is dim (a few percent of
## luminance over the background), animates at well under one cycle per
## second and never flashes (WCAG 2.3.1). Grid cells and HUD panels are
## opaque and drawn above it, so it never touches their legibility.
##
## Settings (ThemePalette): reduced motion freezes the animation and makes
## set_chaos() jump, so it is a still image of the current value; high
## contrast shows none of it (STRENGTH_HIGH_CONTRAST is 0): the setting
## promises "a plain dark background", and since the HUD has no panels the
## readouts stand on this ground itself. The gauge and the spoken texts say
## the chaos there. A colour-blind mode desaturates the tints and thickens
## the pattern lines.
##
## PER-FRAME WORK. `_process` (and `step(delta)`, which tests call with
## set_process(false)) runs only while there is something to move: the
## entropy patterns, the grain's step at Full (a uniform only when the step
## changes), a level that is still easing, or a ghost that fades. At rest
## at Light, under reduced motion or in high contrast it does nothing. The
## pills cost work only when the board gives them: set_pills() (allocates)
## when the set or the boxes changed, set_pill_levels() (in place) while
## only the lights move.
## The shader is compiled once and shared; per frame only uniforms change.
## The node takes no input (MOUSE_FILTER_IGNORE, no focus).

const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const STAGE_SHADER: Shader = preload("res://src/ui/look/board_stage.gdshader")

## How fast the shown mood follows a new value (p units per second).
const GLIDE_PER_SEC: float = 1.6
## Drift of the chaos pattern per second at full motion (shader units).
const FLOW_PER_SEC: float = 0.12
## One breath of the balance rings, in seconds.
const BREATH_SECONDS: float = 6.0
const STRENGTH_NORMAL: float = 1.0
## High contrast: no pattern at all (it was 0.45, about six grey levels of
## rings and contour lines behind the readouts of the wings).
const STRENGTH_HIGH_CONTRAST: float = 0.0
## floor_y while no floor is set: far below any screen.
const NO_FLOOR: float = 1.0e6
## The stage shader's pill slots (u_pill[8]).
const STAGE_PILLS: int = 8
## The reflection weight of a pill above the bottom row (index.html 1322).
const REFLECTION_UPPER_ROWS: float = 0.3
## The floor lies this share of a cell under the grid's bottom edge.
const FLOOR_OFFSET: float = 0.06
## Steps a second of the grain at Full, and the number of distinct steps.
const GRAIN_STEPS_PER_SEC: float = LookLevel.GRAIN_STEPS_PER_SEC
const GRAIN_CYCLE: int = 251

const _U_MOOD: StringName = &"mood"
const _U_FLOW: StringName = &"flow"
const _U_BREATH: StringName = &"breath"
const _U_SIZE: StringName = &"rect_size"
const _U_ENTROPY_ON: StringName = &"entropy_on"
const _U_FLAT: StringName = &"u_flat"
const _U_GRAIN: StringName = &"u_grain"

var _entropy: EntropyManager = null
var _target: float = 0.0
var _shown: float = 0.0
var _chaos: float = 50.0
var _flow: float = 0.0
var _breath_time: float = 0.0
var _shader_material: ShaderMaterial = null
var _floor_y: float = NO_FLOOR
var _cell: float = 48.0
var _room: float = 0.0
## The effective look level (LookLevel.LEVELS).
var _level: StringName = LookLevel.FULL
## The pills as given, sorted bottom row first, at most STAGE_PILLS:
## {"rect": Rect2, "level": float, "kind": int, "weight": float}.
var _pills: Array[Dictionary] = []
## Eased levels 0..1 (see THE STAGE) and whether they have been set once.
var _flat: float = 0.0
var _op_gate: float = 1.0
var _reflect: float = 0.0
## The UiStyle token of the ground (the node's colour and the shader's
## base_color, which high contrast shows flat). Set it before the node
## enters the tree, or call apply_theme() after.
var flat_token: StringName = &"bg.base"
var _levels_set: bool = false
var _grain_time: float = 0.0
var _grain_value: int = 0
## Uniform arrays, kept to avoid a new allocation per push.
var _u_pill: PackedVector4Array = PackedVector4Array()
var _u_act: PackedFloat32Array = PackedFloat32Array()
var _u_refw: PackedFloat32Array = PackedFloat32Array()
var _u_kind: PackedInt32Array = PackedInt32Array()
var _u_turn: PackedFloat32Array = PackedFloat32Array()
var _ghost_count: int = 0
var _pill_sets: int = 0


func _init() -> void:
	name = "EntropyBackdrop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = STAGE_SHADER
	material = _shader_material
	visible = true
	_u_pill.resize(STAGE_PILLS)
	_u_act.resize(STAGE_PILLS)
	_u_refw.resize(STAGE_PILLS)
	_u_kind.resize(STAGE_PILLS)
	_u_turn.resize(STAGE_PILLS)
	set_process(false)


func _enter_tree() -> void:
	ThemePalette.connect_changed(_on_setting_changed)
	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_push_stage):
		viewport.size_changed.connect(_push_stage)
	apply_theme()


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)
	var viewport: Viewport = get_viewport()
	if viewport != null and viewport.size_changed.is_connected(_push_stage):
		viewport.size_changed.disconnect(_push_stage)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _shader_material != null:
		_shader_material.set_shader_parameter(_U_SIZE, size)
		_push_stage()


## Shows the entropy patterns for `entropy` at its current chaos, without
## animation; for null or a disabled manager the stage alone. The node stays
## visible either way.
func configure(entropy: EntropyManager) -> void:
	_entropy = entropy
	var active: bool = entropy != null and entropy.enabled
	visible = true
	if _shader_material != null:
		_shader_material.set_shader_parameter(_U_ENTROPY_ON, active)
	if active:
		set_chaos(entropy.chaos, false)
	else:
		_target = 0.0
		_shown = 0.0
		_push_uniforms()
	_update_processing()


## The board's floor, in this node's own pixels: the grid's bottom edge
## `y_px` (the floor lies FLOOR_OFFSET cells under it), the cell size and the
## room under it inside the board area (the reflection needs half a cell).
## NO_FLOOR (upright) draws no reflection.
func set_floor(y_px: float, cell_px: float = 48.0, room_px: float = 0.0) -> void:
	if is_nan(y_px) or is_nan(cell_px) or is_nan(room_px):
		return
	if is_equal_approx(y_px, _floor_y) and is_equal_approx(cell_px, _cell) and is_equal_approx(room_px, _room):
		return
	_floor_y = y_px
	_cell = maxf(1.0, cell_px)
	_room = maxf(0.0, room_px)
	_sort_weights()
	_push_stage()
	_update_processing()


## The operators' pills (see THE STAGE): boxes in this node's pixels, light
## levels 0..1, operator types, optional weights 0..1 (1 when missing) and
## optional keys (pill_key(cell); -1 or missing: no identity). A kept pill
## with a key and light that is missing from the new set becomes a GHOST
## (see PILLS THAT GO): it keeps its last box, light and type while its
## weight falls to 0 over StageLight.FALL_SECONDS. Allocates; the board
## calls it only when the set of pills or their boxes changed, and
## set_pill_levels() on the frames where only the lights moved.
func set_pills(rects: Array[Rect2], levels: PackedFloat32Array, kinds: PackedInt32Array,
		weights: PackedFloat32Array = PackedFloat32Array(),
		keys: PackedInt32Array = PackedInt32Array()) -> void:
	_pill_sets += 1
	var present: Dictionary[int, bool] = {}
	for i: int in mini(keys.size(), rects.size()):
		if keys[i] >= 0:
			present[keys[i]] = true
	var ghosts: Array[Dictionary] = []
	for pill: Dictionary in _pills:
		var key: int = int(pill["key"])
		if bool(pill["ghost"]):
			ghosts.append(pill)
		elif key >= 0 and not present.has(key) and float(pill["level"]) > 0.0 and float(pill["weight"]) > 0.0:
			pill["ghost"] = true
			pill["src"] = -1
			ghosts.append(pill)
	var order: Array[int] = []
	for i: int in rects.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ra: Rect2 = rects[a]
		var rb: Rect2 = rects[b]
		if not is_equal_approx(ra.end.y, rb.end.y):
			return ra.end.y > rb.end.y
		return ra.position.x < rb.position.x)
	_pills.clear()
	var room: int = maxi(0, STAGE_PILLS - mini(ghosts.size(), STAGE_PILLS))
	for i: int in mini(order.size(), room):
		var at: int = order[i]
		_pills.append({
			"rect": rects[at],
			"level": clampf(levels[at], 0.0, 1.0) if at < levels.size() else 0.0,
			"kind": kinds[at] if at < kinds.size() else 0,
			"weight": clampf(weights[at], 0.0, 1.0) if at < weights.size() else 1.0,
			"refw": 1.0,
			"key": keys[at] if at < keys.size() else -1,
			"src": at,
			"ghost": false,
		})
	_ghost_count = 0
	for ghost: Dictionary in ghosts:
		if _pills.size() >= STAGE_PILLS:
			break
		_pills.append(ghost)
		_ghost_count += 1
	_sort_weights()
	_push_stage()
	_update_processing()


## The lights and weights of the pills last given to set_pills(), in the
## same order and count, when only they moved (no box, type or pill
## changed): updates the kept pills in place, with no allocation.
func set_pill_levels(levels: PackedFloat32Array, weights: PackedFloat32Array = PackedFloat32Array()) -> void:
	for pill: Dictionary in _pills:
		var at: int = int(pill["src"])
		if at < 0:
			continue
		pill["level"] = clampf(levels[at], 0.0, 1.0) if at < levels.size() else 0.0
		pill["weight"] = clampf(weights[at], 0.0, 1.0) if at < weights.size() else 1.0
	_push_stage()


## The key of the pill on `cell` (for set_pills()).
static func pill_key(cell: Vector2i) -> int:
	return cell.y * 4096 + cell.x


## The light a kept pill with `key` sends to the shader now (its u_act),
## a ghost's included; -1 when no kept pill has that key.
func pill_act(key: int) -> float:
	for i: int in _pills.size():
		if int(_pills[i]["key"]) == key:
			return _u_act[i] if i < STAGE_PILLS else 0.0
	return -1.0


## How many times set_pills() ran (tests: a quiet frame sends no boxes).
func pill_set_count() -> int:
	return _pill_sets


## How many ghosts are still fading out.
func ghost_count() -> int:
	return _ghost_count


## The pills kept, in the order the shader gets them (see set_pills()); each
## also carries "refw", its reflection weight.
func stage_pills() -> Array[Dictionary]:
	return _pills


## The effective look level to draw at (LookLevel.LEVELS). The node calls it
## itself from the settings on every change; tests call it directly.
func set_graphics(look_level: StringName) -> void:
	if look_level not in LookLevel.LEVELS:
		return
	_level = look_level
	if not _levels_set:
		_levels_set = true
		_flat = _flat_target()
		_op_gate = _gate_target()
		_reflect = _reflect_target()
	_push_stage()
	_update_processing()


## The effective look level in use.
func graphics_level() -> StringName:
	return _level


## Moves the backdrop to `chaos` (0-100): it glides there, or jumps when
## `animate` is false or reduced motion is on.
func set_chaos(chaos: float, animate: bool = true) -> void:
	if is_nan(chaos):
		return
	_chaos = chaos
	_target = EntropyMood.position_for(_entropy, chaos)
	if not animate or ThemePalette.reduced_motion():
		_shown = _target
	_push_uniforms()


## The chaos value last given to set_chaos().
func get_chaos() -> float:
	return _chaos


## The mood position the backdrop is heading to.
func get_mood_target() -> float:
	return _target


## The mood position drawn right now.
func get_mood_shown() -> float:
	return _shown


## True while the entropy patterns are on (an enabled entropy level). It
## does not mean visibility: the node is always visible.
func is_active() -> bool:
	return _entropy != null and _entropy.enabled


## True while the stage is wanted: visible and not high contrast (on the way
## to high contrast it eases out, flat_level()).
func stage_shown() -> bool:
	return visible and not ThemePalette.high_contrast() and _level != LookLevel.CONTRAST


## The grain is drawn (every level but high contrast).
func grain_shown() -> bool:
	return LookLevel.grain_shown(_level)


## The grain steps (Full only); else it stands still where it was.
func grain_steps() -> bool:
	return LookLevel.grain_steps(_level)


## The grain's step now (0..GRAIN_CYCLE-1).
func grain_value() -> int:
	return _grain_value


## The grain's step at `time_sec` of stepping (pure).
static func grain_step_at(time_sec: float) -> int:
	return int(floorf(maxf(time_sec, 0.0) * GRAIN_STEPS_PER_SEC)) % GRAIN_CYCLE


## The floor reflection is wanted: Full, landscape (a floor is set), room of
## half a cell under the grid, neither high contrast nor reduced motion.
func reflection_wanted() -> bool:
	if not LookLevel.reflection_shown(_level) or _floor_y >= NO_FLOOR * 0.5:
		return false
	return StageLight.reflection_shown(false, _level == LookLevel.CONTRAST, _level == LookLevel.REDUCED, _room, _cell)


## The reflection's eased level 0..1 (u_reflect).
func reflection_level() -> float:
	return _reflect


## The flat high-contrast ground's eased level 0..1 (u_flat).
func flat_level() -> float:
	return _flat


## The operators' light on the stage, eased 0..1 (Full only).
func operator_gate() -> float:
	return _op_gate


## The violet stage glow's strength (u_violet.w): 0, as on the page.
func violet_strength() -> float:
	if _shader_material == null:
		return 0.0
	var violet: Variant = _shader_material.get_shader_parameter(&"u_violet")
	return (violet as Vector4).w if violet is Vector4 else 0.0


## Re-reads the colours and the accessibility settings.
func apply_theme() -> void:
	if _shader_material == null:
		return
	var high_contrast: bool = ThemePalette.high_contrast()
	var color_blind: bool = ThemePalette.color_blind_mode() != &"off"
	color = UiStyle.color(flat_token)
	_shader_material.set_shader_parameter(&"base_color", color)
	_shader_material.set_shader_parameter(&"order_tint", ThemePalette.order_color())
	_shader_material.set_shader_parameter(&"chaos_tint", ThemePalette.chaos_color().lerp(UiStyle.color(&"status.warn"), 0.35))
	_shader_material.set_shader_parameter(&"calm_tint", ThemePalette.good())
	_shader_material.set_shader_parameter(&"strength", STRENGTH_HIGH_CONTRAST if high_contrast else STRENGTH_NORMAL)
	_shader_material.set_shader_parameter(&"pattern_boost", 1.0 if color_blind else 0.0)
	var desaturate: float = 0.0
	if color_blind:
		desaturate = 0.6
	elif high_contrast:
		desaturate = 0.4
	_shader_material.set_shader_parameter(&"desaturate", desaturate)
	_shader_material.set_shader_parameter(_U_SIZE, size)
	_shader_material.set_shader_parameter(_U_ENTROPY_ON, is_active())
	if ThemePalette.reduced_motion():
		_shown = _target
	_push_uniforms()
	set_graphics(LookLevel.of_settings(ThemePalette.settings()))


func _process(delta: float) -> void:
	step(delta)


## One frame of `delta` seconds: the entropy patterns, the grain's step and
## the eased levels. Tests call it with set_process(false).
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	if is_active():
		if ThemePalette.reduced_motion():
			if _shown != _target:
				_shown = _target
				_push_uniforms()
		else:
			_shown = move_toward(_shown, _target, GLIDE_PER_SEC * delta)
			_flow = fmod(_flow + delta * FLOW_PER_SEC * EntropyMood.motion_speed(_shown), 1000.0)
			_breath_time = fmod(_breath_time + delta, BREATH_SECONDS)
			_push_uniforms()
	if grain_steps():
		_grain_time = fmod(_grain_time + delta, float(GRAIN_CYCLE) / GRAIN_STEPS_PER_SEC)
		var grain: int = grain_step_at(_grain_time)
		if grain != _grain_value:
			_grain_value = grain
			if _shader_material != null:
				_shader_material.set_shader_parameter(_U_GRAIN, float(_grain_value))
	var moved: bool = false
	var flat: float = _ease(_flat, _flat_target(), delta, StageLight.FALL_SECONDS, StageLight.RISE_SECONDS)
	var gate: float = _ease(_op_gate, _gate_target(), delta, StageLight.RISE_SECONDS, StageLight.FALL_SECONDS)
	var reflect: float = _ease(_reflect, _reflect_target(), delta, StageLight.RISE_SECONDS, StageLight.FALL_SECONDS)
	moved = flat != _flat or gate != _op_gate or reflect != _reflect
	if _ghost_count > 0:
		moved = true
		_fade_ghosts(delta)
	_flat = flat
	_op_gate = gate
	_reflect = reflect
	if moved:
		_push_stage()
	_update_processing()


## `value` moved towards `target`: a rise takes `rise_sec` for the whole
## range, a fall `fall_sec`.
static func _ease(value: float, target: float, delta: float, rise_sec: float, fall_sec: float) -> float:
	if target > value:
		return minf(target, value + delta / rise_sec)
	return maxf(target, value - delta / fall_sec)


func _flat_target() -> float:
	return 1.0 if _level == LookLevel.CONTRAST else 0.0


func _gate_target() -> float:
	return 1.0 if LookLevel.stage_operators(_level) else 0.0


func _reflect_target() -> float:
	return 1.0 if reflection_wanted() else 0.0


## Processing only while something moves (see PER-FRAME WORK).
func _update_processing() -> void:
	var easing: bool = _flat != _flat_target() or _op_gate != _gate_target() or _reflect != _reflect_target()
	set_process(is_active() or grain_steps() or easing or _ghost_count > 0)


## The ghosts' weights fall by `delta` / FALL_SECONDS; one at 0 is dropped.
func _fade_ghosts(delta: float) -> void:
	var gone: int = 0
	for pill: Dictionary in _pills:
		if bool(pill["ghost"]):
			pill["weight"] = maxf(0.0, float(pill["weight"]) - delta / StageLight.FALL_SECONDS)
			if float(pill["weight"]) <= 0.0:
				gone += 1
	if gone == 0:
		return
	var kept: Array[Dictionary] = []
	for pill: Dictionary in _pills:
		if not bool(pill["ghost"]) or float(pill["weight"]) > 0.0:
			kept.append(pill)
	_pills = kept
	_ghost_count = maxi(0, _ghost_count - gone)


## The reflection weight of each kept pill: 1 within a cell of the floor.
func _sort_weights() -> void:
	for pill: Dictionary in _pills:
		var rect: Rect2 = pill["rect"]
		pill["refw"] = 1.0 if _floor_y - rect.end.y < _cell else REFLECTION_UPPER_ROWS


## Window pixels per pixel of this node, and the window's size: the shader
## works in window pixels (FRAGCOORD), y up.
func _window_transform() -> Transform2D:
	if not is_inside_tree():
		return Transform2D.IDENTITY
	return get_viewport().get_final_transform() * get_global_transform_with_canvas()


func _window_size() -> Vector2:
	if not is_inside_tree():
		return size
	var viewport: Viewport = get_viewport()
	if viewport is Window:
		return Vector2((viewport as Window).size)
	if viewport is SubViewport:
		return Vector2((viewport as SubViewport).size)
	return size


## Sends the stage's uniforms: the window, the floor, the pills and the eased
## levels. Called when one of them changes, never on a quiet frame.
func _push_stage() -> void:
	if _shader_material == null:
		return
	var xf: Transform2D = _window_transform()
	var res: Vector2 = _window_size()
	var scale_px: float = xf.get_scale().x
	var floor_y: float = NO_FLOOR
	if _floor_y < NO_FLOOR * 0.5:
		floor_y = res.y - (xf * Vector2(0.0, _floor_y + FLOOR_OFFSET * _cell)).y
	else:
		floor_y = -NO_FLOOR
	var send: bool = _op_gate > 0.0 or _reflect > 0.0
	var total: float = 0.0
	for i: int in STAGE_PILLS:
		if send and i < _pills.size():
			var pill: Dictionary = _pills[i]
			var rect: Rect2 = pill["rect"]
			var center: Vector2 = xf * rect.get_center()
			var long_half: float = maxf(rect.size.x, rect.size.y) * 0.5 * scale_px
			var short_half: float = minf(rect.size.x, rect.size.y) * 0.5 * scale_px
			var light: float = float(pill["level"])
			var act: float = light * light * (3.0 - 2.0 * light) * _op_gate * float(pill["weight"])
			_u_pill[i] = Vector4(center.x, res.y - center.y, short_half, long_half)
			_u_act[i] = act
			_u_refw[i] = float(pill["refw"]) * float(pill["weight"])
			_u_kind[i] = int(pill["kind"])
			_u_turn[i] = 1.0 if rect.size.x > rect.size.y + 0.01 else 0.0
			total += act
		else:
			_u_pill[i] = Vector4.ZERO
			_u_act[i] = 0.0
			_u_refw[i] = 0.0
			_u_kind[i] = 0
			_u_turn[i] = 0.0
	_shader_material.set_shader_parameter(&"u_res", res)
	_shader_material.set_shader_parameter(&"u_floor", floor_y)
	_shader_material.set_shader_parameter(&"u_pill", _u_pill)
	_shader_material.set_shader_parameter(&"u_act", _u_act)
	_shader_material.set_shader_parameter(&"u_refw", _u_refw)
	_shader_material.set_shader_parameter(&"u_kind", _u_kind)
	_shader_material.set_shader_parameter(&"u_turn", _u_turn)
	_shader_material.set_shader_parameter(&"u_wash", 1.0 / maxf(1.0, total))
	_shader_material.set_shader_parameter(&"u_reflect", _reflect)
	_shader_material.set_shader_parameter(&"u_violet", Vector4.ZERO)
	_shader_material.set_shader_parameter(_U_FLAT, _flat)
	_shader_material.set_shader_parameter(_U_GRAIN, float(_grain_value))


func _push_uniforms() -> void:
	if _shader_material == null:
		return
	var still: bool = ThemePalette.reduced_motion()
	_shader_material.set_shader_parameter(_U_MOOD, _shown)
	_shader_material.set_shader_parameter(_U_FLOW, _flow)
	var breath: float = 0.5 if still else 0.5 - 0.5 * cos(TAU * _breath_time / BREATH_SECONDS)
	_shader_material.set_shader_parameter(_U_BREATH, breath)


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	apply_theme()
