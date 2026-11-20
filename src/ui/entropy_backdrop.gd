extends ColorRect
## The board's background on every level: one shader on a full-rect
## ColorRect. It always draws the Dark Stage (the stage term), and on an
## entropy level (spec 15.13) the entropy patterns on top, which show where
## chaos sits between order and chaos.
##
##     const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
##     var backdrop: EntropyBackdrop = EntropyBackdrop.new()
##     board.add_child(backdrop); board.move_child(backdrop, 0)  # behind all
##     backdrop.configure(session.entropy)   # null / disabled: stage only
##     backdrop.set_floor(grid_bottom_y, cell_px)  # the floor band
##     backdrop.set_chaos(chaos)             # replayed or predicted value
##
## The node is always visible. `is_active()` means "the entropy patterns are
## on" (an enabled entropy level), never visibility; `stage_shown()` means
## the stage term is drawn (visible, not high contrast).
##
## THE STAGE (Dark Stage, docs/superpowers/specs/2026-11-20-game-look-design.md)
## A cheap term with no loops, every part a closed form of UV: the dark
## board.bg base (`stage_tint`); a faint violet radial tint (stage.chaos)
## centred at (0.5, 0.38), radius 0.6, peak alpha STAGE_VIOLET_ALPHA; a
## vignette; under `floor_y` (set_floor(): the grid's bottom edge) a warm
## light.solus band (`floor_tint`) at FLOOR_ALPHA that fades out over one
## cell height; and a grain, a hash of FRAGCOORD.xy that never changes over
## time, at GRAIN_ALPHA (`grain_on`). High contrast: no stage (`stage_on`
## off), the backdrop draws flat bg.base, and no grain. Reduced motion: no
## grain (the stage is still anyway).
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
## contrast mutes it (STRENGTH_HIGH_CONTRAST, desaturated); a colour-blind
## mode desaturates the tints and thickens the pattern lines.
##
## A level without entropy shows the stage alone and does no per-frame work
## (_process is off: the stage never moves). The shader is compiled once and
## shared; per frame only float uniforms change. The node takes no input
## (MOUSE_FILTER_IGNORE, no focus).

const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## How fast the shown mood follows a new value (p units per second).
const GLIDE_PER_SEC: float = 1.6
## Drift of the chaos pattern per second at full motion (shader units).
const FLOW_PER_SEC: float = 0.12
## One breath of the balance rings, in seconds.
const BREATH_SECONDS: float = 6.0
const STRENGTH_NORMAL: float = 1.0
const STRENGTH_HIGH_CONTRAST: float = 0.45
## The stage term's values (see THE STAGE; the shader writes the same literals).
const STAGE_VIOLET_ALPHA: float = 0.18
const FLOOR_ALPHA: float = 0.035
const GRAIN_ALPHA: float = 0.03
## floor_y while no floor is set: far below any screen.
const NO_FLOOR: float = 1.0e6

const _U_MOOD: StringName = &"mood"
const _U_FLOW: StringName = &"flow"
const _U_BREATH: StringName = &"breath"
const _U_SIZE: StringName = &"rect_size"
const _U_STAGE_ON: StringName = &"stage_on"
const _U_ENTROPY_ON: StringName = &"entropy_on"
const _U_GRAIN_ON: StringName = &"grain_on"
const _U_FLOOR_Y: StringName = &"floor_y"
const _U_FLOOR_FADE: StringName = &"floor_fade"

const SHADER_CODE: String = """
shader_type canvas_item;
render_mode unshaded;

uniform vec4 base_color : source_color = vec4(0.04, 0.04, 0.1, 1.0);
uniform vec4 order_tint : source_color = vec4(0.23, 0.51, 0.96, 1.0);
uniform vec4 chaos_tint : source_color = vec4(0.94, 0.37, 0.2, 1.0);
uniform vec4 calm_tint : source_color = vec4(0.2, 0.83, 0.6, 1.0);
uniform float mood = 0.0;
uniform float flow = 0.0;
uniform float breath = 0.5;
uniform float strength = 1.0;
uniform float pattern_boost = 0.0;
uniform float desaturate = 0.0;
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform bool stage_on = true;
uniform bool entropy_on = false;
uniform bool grain_on = true;
uniform vec4 stage_tint : source_color = vec4(0.012, 0.012, 0.016, 1.0);
uniform vec4 violet_tint : source_color = vec4(0.4, 0.1, 1.0, 1.0);
uniform vec4 floor_tint : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float floor_y = 1000000.0;
uniform float floor_fade = 48.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 tone(vec3 tint) {
	float grey = dot(tint, vec3(0.299, 0.587, 0.114));
	return mix(tint, vec3(grey), desaturate);
}

void fragment() {
	vec2 px = UV * rect_size;
	// THE STAGE: closed forms of UV only (no loops). Flat bg.base when off.
	vec3 ground = base_color.rgb;
	if (stage_on) {
		ground = stage_tint.rgb;
		float r = length(UV - vec2(0.5, 0.38)) / 0.6;
		ground = mix(ground, violet_tint.rgb, 0.18 * (1.0 - smoothstep(0.0, 1.0, r)));
		float below = px.y - floor_y;
		if (below >= 0.0) {
			ground = mix(ground, floor_tint.rgb, 0.035 * (1.0 - clamp(below / max(floor_fade, 1.0), 0.0, 1.0)));
		}
		ground *= 1.0 - 0.6 * smoothstep(0.45, 1.0, length(UV - 0.5) * 1.4);
	}
	vec3 col = ground;
	// The entropy patterns only while entropy_on (all amounts 0 otherwise).
	float on = entropy_on ? 1.0 : 0.0;
	float order_amt = clamp(-mood, 0.0, 1.0) * on;
	float chaos_amt = clamp(mood, 0.0, 1.0) * on;
	float calm_amt = (1.0 - clamp(abs(mood) / 0.25, 0.0, 1.0)) * on;
	float widen = 1.0 + pattern_boost;
	float k = 0.13 * strength;

	// ORDER: a rigid lattice with a heavier line every fourth cell; still.
	if (order_amt > 0.001) {
		float cell = 44.0;
		vec2 g = abs(fract(px / cell + 0.5) - 0.5) * cell;
		float fine = 1.0 - smoothstep(0.5 * widen, 0.5 * widen + 1.0, min(g.x, g.y));
		vec2 g4 = abs(fract(px / (cell * 4.0) + 0.5) - 0.5) * cell * 4.0;
		float major = 1.0 - smoothstep(widen, widen + 1.0, min(g4.x, g4.y));
		float lattice = max(fine * 0.5, major);
		col += tone(order_tint.rgb) * (lattice * 1.3 + 0.18) * order_amt * k;
	}

	// CHAOS: domain-warped contour lines drifting with `flow`, warm haze,
	// and a grain that never changes over time (no flicker).
	if (chaos_amt > 0.001) {
		vec2 q = px / 170.0;
		vec2 warp = vec2(vnoise(q + vec2(flow * 0.6, 1.7)), vnoise(q * 1.3 + vec2(5.2, -flow * 0.5))) - 0.5;
		q += warp * (0.5 + 1.8 * chaos_amt);
		float n = vnoise(q * 1.6 + vec2(-flow * 0.3, flow * 0.2));
		float bands = abs(fract(n * (3.0 + 5.0 * chaos_amt)) - 0.5);
		float edge = 0.035 * widen;
		float iso = 1.0 - smoothstep(edge, edge + 0.05, bands);
		float grain = hash(floor(px / 2.0)) - 0.5;
		vec3 warm = tone(chaos_tint.rgb);
		col += warm * (iso * 1.1 + n * 0.35) * chaos_amt * k;
		col += warm * grain * chaos_amt * 0.06 * strength;
	}

	// BALANCE: concentric rings around the middle that breathe slowly.
	if (calm_amt > 0.001) {
		vec2 c = px - rect_size * 0.5;
		float dist = length(c);
		float ring = abs(fract(dist / 72.0 - breath * 0.3) - 0.5);
		float edge = 0.03 * widen;
		float rings = 1.0 - smoothstep(edge, edge + 0.05, ring);
		rings *= 1.0 - smoothstep(0.15, 0.7, dist / max(max(rect_size.x, rect_size.y), 1.0));
		col += tone(calm_tint.rgb) * (rings * 0.9 + 0.12) * calm_amt * k * (0.85 + 0.15 * breath);
	}

	// A soft vignette keeps the edges quiet.
	float v = length(UV - 0.5) * 1.4;
	col = mix(col, ground, 0.5 * smoothstep(0.55, 1.0, v));
	if (grain_on) {
		col += vec3(hash(FRAGCOORD.xy) - 0.5) * 0.03;
	}
	COLOR = vec4(col, 1.0);
}
"""

static var _shared_shader: Shader = null

var _entropy: EntropyManager = null
var _target: float = 0.0
var _shown: float = 0.0
var _chaos: float = 50.0
var _flow: float = 0.0
var _breath_time: float = 0.0
var _shader_material: ShaderMaterial = null
var _floor_y: float = NO_FLOOR
var _floor_fade: float = 48.0


func _init() -> void:
	name = "EntropyBackdrop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _shared_shader == null:
		_shared_shader = Shader.new()
		_shared_shader.code = SHADER_CODE
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = _shared_shader
	material = _shader_material
	visible = true
	set_process(false)


func _enter_tree() -> void:
	ThemePalette.connect_changed(_on_setting_changed)
	apply_theme()


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _shader_material != null:
		_shader_material.set_shader_parameter(_U_SIZE, size)


## Shows the entropy patterns for `entropy` at its current chaos, without
## animation; for null or a disabled manager the stage alone (no per-frame
## work). The node stays visible either way.
func configure(entropy: EntropyManager) -> void:
	_entropy = entropy
	var active: bool = entropy != null and entropy.enabled
	visible = true
	set_process(active)
	if _shader_material != null:
		_shader_material.set_shader_parameter(_U_ENTROPY_ON, active)
	if active:
		set_chaos(entropy.chaos, false)
	else:
		_target = 0.0
		_shown = 0.0
		_push_uniforms()


## The top of the floor band, in the backdrop's own pixels (the grid's
## bottom edge); the band fades out over `fade_px` (one cell height).
## NO_FLOOR (or any value below the screen) draws no band.
func set_floor(y_px: float, fade_px: float = 48.0) -> void:
	if is_nan(y_px) or is_nan(fade_px):
		return
	if is_equal_approx(y_px, _floor_y) and is_equal_approx(fade_px, _floor_fade):
		return
	_floor_y = y_px
	_floor_fade = maxf(1.0, fade_px)
	if _shader_material != null:
		_shader_material.set_shader_parameter(_U_FLOOR_Y, _floor_y)
		_shader_material.set_shader_parameter(_U_FLOOR_FADE, _floor_fade)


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


## True while the Dark Stage is drawn: visible and not high contrast.
func stage_shown() -> bool:
	return visible and not ThemePalette.high_contrast()


## Re-reads the colours and the accessibility settings.
func apply_theme() -> void:
	if _shader_material == null:
		return
	var high_contrast: bool = ThemePalette.high_contrast()
	var color_blind: bool = ThemePalette.color_blind_mode() != &"off"
	color = ThemePalette.background()
	_shader_material.set_shader_parameter(&"base_color", ThemePalette.background())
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
	_shader_material.set_shader_parameter(_U_STAGE_ON, not high_contrast)
	_shader_material.set_shader_parameter(_U_GRAIN_ON, not high_contrast and not ThemePalette.reduced_motion())
	_shader_material.set_shader_parameter(_U_ENTROPY_ON, is_active())
	_shader_material.set_shader_parameter(&"stage_tint", ThemePalette.board_background())
	_shader_material.set_shader_parameter(&"violet_tint", ThemePalette.stage_chaos())
	_shader_material.set_shader_parameter(&"floor_tint", ThemePalette.solus())
	_shader_material.set_shader_parameter(_U_FLOOR_Y, _floor_y)
	_shader_material.set_shader_parameter(_U_FLOOR_FADE, _floor_fade)
	if ThemePalette.reduced_motion():
		_shown = _target
	_push_uniforms()


func _process(delta: float) -> void:
	if ThemePalette.reduced_motion():
		if _shown != _target:
			_shown = _target
			_push_uniforms()
		return
	_shown = move_toward(_shown, _target, GLIDE_PER_SEC * delta)
	_flow = fmod(_flow + delta * FLOW_PER_SEC * EntropyMood.motion_speed(_shown), 1000.0)
	_breath_time = fmod(_breath_time + delta, BREATH_SECONDS)
	_push_uniforms()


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
