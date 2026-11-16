extends Control
## The entropy gauge (spec 6.1): a CHAOS bar growing from the left and an
## ORDER bar growing from the right that meet at the current chaos value, with
## the equilibrium zone as a green band, the overload / stasis thresholds as
## ticks, and numeric labels. Hidden by the HUD on levels without entropy.
##
##     const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
##
## Focusable; accessibility_name is kept as
## "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70."

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")

## Gauge speed in chaos points per second while animating.
const ANIMATION_SPEED: float = 45.0

var equilibrium_min: float = GameTypes.DEFAULT_EQUILIBRIUM_MIN
var equilibrium_max: float = GameTypes.DEFAULT_EQUILIBRIUM_MAX
var overload_threshold: float = GameTypes.DEFAULT_OVERLOAD_THRESHOLD
var stagnation_threshold: float = GameTypes.DEFAULT_STAGNATION_THRESHOLD

var _target: float = GameTypes.DEFAULT_CHAOS_START
var _shown: float = GameTypes.DEFAULT_CHAOS_START


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


func _ready() -> void:
	apply_theme()
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_update_accessibility()


## Copies the thresholds and the current chaos from a level's EntropyManager
## (no animation).
func configure(entropy: EntropyManager) -> void:
	if entropy == null:
		return
	equilibrium_min = entropy.equilibrium_min
	equilibrium_max = entropy.equilibrium_max
	overload_threshold = entropy.overload_threshold
	stagnation_threshold = entropy.stagnation_threshold
	set_chaos(entropy.chaos, false)


## Shows `value` (0-100). With `animate` the bars glide there, unless reduced
## motion is on.
func set_chaos(value: float, animate: bool = true) -> void:
	_target = clampf(value, GameTypes.CHAOS_MIN, GameTypes.CHAOS_MAX)
	if not animate or ThemePalette.reduced_motion() or not is_inside_tree():
		_shown = _target
		set_process(false)
	else:
		set_process(not is_equal_approx(_shown, _target))
	_update_accessibility()
	queue_redraw()


## The chaos value the gauge is heading to.
func get_chaos() -> float:
	return _target


## True when the shown value is inside the equilibrium zone.
func in_equilibrium() -> bool:
	return _target >= equilibrium_min and _target <= equilibrium_max


## "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70."
func describe() -> String:
	return "Chaos %d percent, Order %d percent. Equilibrium zone %d to %d." % [
		roundi(_target), roundi(GameTypes.CHAOS_MAX - _target), roundi(equilibrium_min), roundi(equilibrium_max),
	]


## Re-reads font scale and colours.
func apply_theme() -> void:
	var label_size: int = ThemePalette.font_size(14)
	custom_minimum_size = Vector2(200.0, float(label_size) + float(ThemePalette.font_size(12)) * 1.4 + 52.0)
	queue_redraw()


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _target, ANIMATION_SPEED * delta * maxf(1.0, absf(_target - _shown) / 10.0))
	queue_redraw()
	if is_equal_approx(_shown, _target):
		_shown = _target
		set_process(false)


func _update_accessibility() -> void:
	var state: String = "Inside the equilibrium zone." if in_equilibrium() else "Outside the equilibrium zone."
	accessibility_name = describe()
	accessibility_description = "%s Overload at %d, stasis at %d." % [state, roundi(overload_threshold), roundi(stagnation_threshold)]


func _draw() -> void:
	var width: float = size.x
	if width < 20.0:
		return
	var high_contrast: bool = ThemePalette.high_contrast()
	var label_size: int = ThemePalette.font_size(14)
	var face: Font = ThemePalette.font()
	var text_color: Color = ThemePalette.text()
	var chaos_color: Color = ThemePalette.chaos_color()
	var order_color: Color = ThemePalette.order_color()

	# Labels with numeric values.
	var baseline: float = face.get_ascent(label_size)
	var chaos_text: String = "CHAOS %d%%" % roundi(_shown)
	var order_text: String = "ORDER %d%%" % roundi(GameTypes.CHAOS_MAX - _shown)
	draw_string(face, Vector2(0.0, baseline), chaos_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_size, chaos_color.lightened(0.25))
	draw_string(face, Vector2(0.0, baseline), order_text, HORIZONTAL_ALIGNMENT_RIGHT, width, label_size, order_color.lightened(0.3))

	var top: float = float(label_size) + 8.0
	var bar_height: float = 13.0
	var gap: float = 4.0
	var meet: float = width * _shown / GameTypes.CHAOS_MAX
	var chaos_rect: Rect2 = Rect2(0.0, top, width, bar_height)
	var order_rect: Rect2 = Rect2(0.0, top + bar_height + gap, width, bar_height)
	var track: Color = Color(1.0, 1.0, 1.0, 0.08)
	draw_rect(chaos_rect, track, true)
	draw_rect(order_rect, track, true)

	# Equilibrium band behind both bars.
	var band_left: float = width * equilibrium_min / GameTypes.CHAOS_MAX
	var band_right: float = width * equilibrium_max / GameTypes.CHAOS_MAX
	var band: Rect2 = Rect2(band_left, top - 3.0, band_right - band_left, bar_height * 2.0 + gap + 6.0)
	var good: Color = ThemePalette.good()
	draw_rect(band, Color(good.r, good.g, good.b, 0.22), true)
	draw_rect(band, good, false, 2.0)

	# The two bars meet at the chaos value.
	if meet > 0.5:
		draw_rect(Rect2(0.0, top, meet, bar_height), chaos_color, true)
	if width - meet > 0.5:
		draw_rect(Rect2(meet, top + bar_height + gap, width - meet, bar_height), order_color, true)
	if high_contrast:
		draw_rect(chaos_rect, Color.WHITE, false, 2.0)
		draw_rect(order_rect, Color.WHITE, false, 2.0)

	# Threshold ticks: overload (red) and stasis (grey).
	var overload_x: float = width * overload_threshold / GameTypes.CHAOS_MAX
	var stasis_x: float = width * stagnation_threshold / GameTypes.CHAOS_MAX
	var tick_top: float = top - 4.0
	var tick_bottom: float = top + bar_height * 2.0 + gap + 4.0
	draw_line(Vector2(overload_x, tick_top), Vector2(overload_x, tick_bottom), ThemePalette.danger(), 3.0)
	draw_line(Vector2(stasis_x, tick_top), Vector2(stasis_x, tick_bottom), ThemePalette.muted().lightened(0.3), 3.0)

	# Marker at the current value.
	var marker_color: Color = good if (_shown >= equilibrium_min and _shown <= equilibrium_max) else text_color
	draw_line(Vector2(meet, tick_top), Vector2(meet, tick_bottom), marker_color, 2.0)
	ThemePalette.draw_arrow_head(self, Vector2(meet, tick_bottom - 1.0), Vector2.UP, 8.0, 12.0, marker_color)

	# Zone legend.
	var small: int = ThemePalette.font_size(12)
	var legend_y: float = tick_bottom + 9.0 + face.get_ascent(small)
	var legend: String = "zone %d-%d" % [roundi(equilibrium_min), roundi(equilibrium_max)]
	draw_string(face, Vector2(0.0, legend_y), legend, HORIZONTAL_ALIGNMENT_CENTER, width, small, good)

	if has_focus():
		draw_rect(Rect2(Vector2(-3.0, -3.0), size + Vector2(6.0, 6.0)), ThemePalette.focus(), false, 2.0)
