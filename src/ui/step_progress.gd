extends HFlowContainer
## Step progress of the tutorial (spec 15.10): one pip per step and the text
## "Step 2 of 5", centred in the tutorial panel under the picture and above
## its buttons. Pure UI; the tutorial player owns it.
##
##     const StepProgress := preload("res://src/ui/step_progress.gd")
##     var progress: StepProgress = StepProgress.new()
##     progress.step_chosen.connect(_go_to)      # a pip was pressed
##     progress.pip_focused.connect(_announce_pip)
##     progress.show_step(index, total)          # after every step change
##
## THE PIPS (never colour alone, spec 14)
##   done      a small filled circle with a tick cut into it
##   current   a wide filled pill with an outline (larger than the others)
##   upcoming  a hollow ring
##   Their size follows the font scale, their colours high contrast and the
##   colour-blind palettes (ThemePalette). Each pip is a Button of at least
##   ThemePalette.MIN_TOUCH_TARGET pixels: a click, a tap, or Confirm on a
##   focused pip emits step_chosen(index). Tab reaches them (the player puts
##   them in its focus cycle); a focused pip draws a focus ring and emits
##   pip_focused(index), which the player announces (pip_speech()).
##   Screen readers read each pip as "Step 2 of 5" with "done", "showing now"
##   or "not seen yet" as its description.
##
## The flow wraps on a narrow panel: the text then goes under the pips, and
## with many steps at font scale 2.0 the pips wrap too, all centred.

## A pip was pressed (click, tap or Confirm): show step `index` (from 0).
signal step_chosen(index: int)
## A pip got the keyboard focus.
signal pip_focused(index: int)

const ThemePalette := preload("res://src/ui/theme_palette.gd")

const STATE_DONE: StringName = &"done"
const STATE_CURRENT: StringName = &"current"
const STATE_UPCOMING: StringName = &"upcoming"
## What a screen reader is told about a pip in each state.
const STATE_WORDS: Dictionary = {
	&"done": "done", &"current": "showing now", &"upcoming": "not seen yet",
}
## Font size of "Step 2 of 5" before the font scale.
const LABEL_SIZE: int = 17
## Size unit of a pip's shape before the font scale (a done dot is 1.2
## units wide, the current pill 2.6 x 1.3).
const PIP_UNIT: int = 15


## One pip: a flat Button that draws its shape.
class Pip:
	extends Button

	## &"done", &"current" or &"upcoming".
	var state: StringName = &"upcoming"
	## Size unit of the shape, in pixels (follows the font scale).
	var unit: float = 10.0

	func _init() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
			add_theme_stylebox_override(style, empty)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var hc: bool = ThemePalette.high_contrast()
		var line: float = maxf(3.0 if hc else 2.0, unit * (0.24 if hc else 0.18))
		if is_hovered() and not has_focus():
			draw_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(ThemePalette.accent(), 0.16), true)
		match state:
			&"current":
				var pill: Vector2 = Vector2(unit * 2.6, unit * 1.3)
				var box: StyleBoxFlat = StyleBoxFlat.new()
				box.bg_color = ThemePalette.accent()
				box.border_color = ThemePalette.text()
				box.set_border_width_all(int(line))
				box.set_corner_radius_all(roundi(pill.y * 0.5))
				box.anti_aliasing = true
				draw_style_box(box, Rect2(center - pill * 0.5, pill))
			&"done":
				var radius: float = unit * 0.6
				var fill: Color = ThemePalette.text_dim()
				draw_circle(center, radius, fill, true, -1.0, true)
				var ink: Color = ThemePalette.contrast_on(fill)
				var tick: PackedVector2Array = PackedVector2Array([
					center + Vector2(-0.42, 0.02) * radius,
					center + Vector2(-0.12, 0.34) * radius,
					center + Vector2(0.44, -0.32) * radius,
				])
				draw_polyline(tick, ink, maxf(2.0, radius * 0.24), true)
			_:
				draw_arc(center, unit * 0.55, 0.0, TAU, 24, ThemePalette.text_dim(), line, true)
		if has_focus():
			var ring: StyleBoxFlat = StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = ThemePalette.focus()
			ring.set_border_width_all(3)
			ring.set_corner_radius_all(8)
			draw_style_box(ring, Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)))


var _pips: Array[Pip] = []
var _label: Label = null
var _label_box: MarginContainer = null
var _index: int = 0
var _total: int = 0


func _init() -> void:
	name = "StepProgress"
	alignment = FlowContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"h_separation", 2)
	add_theme_constant_override(&"v_separation", 2)
	_label_box = MarginContainer.new()
	_label_box.name = "LabelBox"
	_label_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = ThemePalette.make_label("", LABEL_SIZE)
	_label.name = "StepLabel"
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label_box.add_child(_label)
	add_child(_label_box)


## Shows step `index` (from 0) of `total`: rebuilds the pips when the number
## of steps changed, sets every pip's state, the text and the sizes.
func show_step(index: int, total: int) -> void:
	_total = maxi(0, total)
	_index = clampi(index, 0, maxi(0, _total - 1))
	while _pips.size() > _total:
		var gone: Pip = _pips.pop_back()
		remove_child(gone)
		gone.queue_free()
	while _pips.size() < _total:
		var pip: Pip = Pip.new()
		var at: int = _pips.size()
		pip.name = "Pip%d" % (at + 1)
		pip.pressed.connect(_on_pip_pressed.bind(at))
		pip.focus_entered.connect(_on_pip_focused.bind(at))
		add_child(pip)
		move_child(pip, at)
		_pips.append(pip)
	_label.text = "Step %d of %d" % [_index + 1, _total] if _total > 0 else ""
	_label.accessibility_name = _label.text
	ThemePalette.style_label(_label, LABEL_SIZE)
	_label_box.add_theme_constant_override(&"margin_left", ThemePalette.font_size(8))
	var unit: float = float(ThemePalette.font_size(PIP_UNIT))
	var side: Vector2 = Vector2(maxf(ThemePalette.MIN_TOUCH_TARGET, unit * 1.9), maxf(ThemePalette.MIN_TOUCH_TARGET, unit * 1.9))
	for i: int in _pips.size():
		var pip: Pip = _pips[i]
		pip.state = state_of(i)
		pip.unit = unit
		pip.custom_minimum_size = Vector2(maxf(side.x, unit * 3.0), side.y) if pip.state == STATE_CURRENT else side
		pip.accessibility_name = "Step %d of %d" % [i + 1, _total]
		var words: String = str(STATE_WORDS[pip.state])
		pip.accessibility_description = "%s%s. %s" % [words.left(1).to_upper(), words.substr(1), "Plays this step again." if pip.state == STATE_CURRENT else "Shows this step."]
		pip.tooltip_text = "Step %d of %d, %s" % [i + 1, _total, words]
		pip.queue_redraw()


## &"done", &"current" or &"upcoming" for step `index`.
func state_of(index: int) -> StringName:
	if index == _index:
		return STATE_CURRENT
	return STATE_DONE if index < _index else STATE_UPCOMING


## The pips, first step first (the player links them into its focus cycle).
func pips() -> Array[Button]:
	var out: Array[Button] = []
	for pip: Pip in _pips:
		out.append(pip)
	return out


## "Step 2 of 5" (empty before show_step()).
func text() -> String:
	return _label.text


## The text label (for tests and layout).
func label() -> Label:
	return _label


## What a screen reader hears when pip `index` gets the focus: "Step 2 of 5,
## done" (the player adds how to show it, with the key as bound right now).
## Never "Step 2 of 5: ", which is how a step itself is announced.
func pip_speech(index: int) -> String:
	if index < 0 or index >= _total:
		return ""
	return "Step %d of %d, %s" % [index + 1, _total, STATE_WORDS[state_of(index)]]


func _on_pip_pressed(index: int) -> void:
	step_chosen.emit(index)


func _on_pip_focused(index: int) -> void:
	pip_focused.emit(index)
