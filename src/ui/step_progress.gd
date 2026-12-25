extends HBoxContainer
## Step progress of the tutorial (spec 15.10): one pip per step and the text
## "Step 2 of 5", at the leading edge of the tutorial panel (the left in left
## to right, the right in Hebrew, where the row mirrors on its own; owner
## 2026-12-02, the step line leads like the caption above it)
## under the picture and above its buttons. Pure UI; the tutorial player owns it.
##
##     const StepProgress := preload("res://src/ui/step_progress.gd")
##     var progress: StepProgress = StepProgress.new()
##     progress.step_chosen.connect(_go_to)      # a pip was pressed
##     progress.pip_focused.connect(_announce_pip)
##     progress.show_step(index, total)          # after every step change
##
## THE PIPS (never colour alone, spec 14): Synth Console LEDs, drawn by the
## static draw_pip() that the HUD's wave indicator uses too
##   done      a lit LED with a tick cut into it
##   current   a wide chamfered pill with an outline (larger than the others;
##             on the HUD, Dark Stage, a capsule: see draw_pip()'s `lit`)
##   upcoming  a dark, unlit LED socket with a rim (hollow)
##   Their size follows the font scale, their colours the UiStyle tokens
##   (high contrast, colour-blind modes). Each pip is a Button of at least
##   ThemePalette.MIN_TOUCH_TARGET pixels: a click, a tap, or Confirm on a
##   focused pip emits step_chosen(index). Tab reaches them (the player puts
##   them in its focus cycle); a focused pip draws a focus ring and emits
##   pip_focused(index), which the player announces (pip_speech()).
##   Screen readers read each pip as "Step 2 of 5" with "done", "showing now"
##   or "not seen yet" as its description.
##
## The text is a UiStyle.LABEL_STEP label (JetBrains Mono, the numeric step
## of the type scale), so it takes its look from the UiStyle Theme above it.
##
## It is always one row, and gives way to a narrow card by itself (`room`,
## size_in()): first every pip is exactly the touch target with no gap, and
## the text as large as the rest of the row lets it be, never under
## UiStyle.MIN_TEXT_PX (its distance from the pips closes up from TEXT_GAP to
## TEXT_GAP_TIGHT only to keep it there); then the text goes (the pips show
## the same; each pip's accessible name still says it, and the player
## announces every step).

## A pip was pressed (click, tap or Confirm): show step `index` (from 0).
signal step_chosen(index: int)
## A pip got the keyboard focus.
signal pip_focused(index: int)

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const StepProgressScript := preload("res://src/ui/step_progress.gd")
const I18n := preload("res://src/systems/i18n.gd")

const STATE_DONE: StringName = &"done"
const STATE_CURRENT: StringName = &"current"
const STATE_UPCOMING: StringName = &"upcoming"
## What a screen reader is told about a pip in each state (English, the
## catalog key; every text here is shown through I18n.t(), spec 15.22).
const STATE_WORDS: Dictionary = {
	&"done": "done", &"current": "showing now", &"upcoming": "not seen yet",
}
## The same as the first sentence of a pip's description.
const STATE_SENTENCES: Dictionary = {
	&"done": "Done.", &"current": "Showing now.", &"upcoming": "Not seen yet.",
}
## Size unit of a pip's shape before the font scale (a done dot is 1.2
## units wide, the current pill 2.6 x 1.3).
const PIP_UNIT: int = 15
## The current pip's size in units.
const CURRENT_PIP: Vector2 = Vector2(2.6, 1.3)
## Between two pips; free before the text (with the font scale where there
## is room), and the least of it.
const PIP_GAP: int = 2
const TEXT_GAP: int = 8
const TEXT_GAP_TIGHT: int = 4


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
		if is_hovered() and not has_focus():
			UiStyle.box(UiStyle.color(&"surface.hover"), Color(0, 0, 0, 0), 0, UiStyle.CUT_S, 0.0, 0.0).draw(
				get_canvas_item(), Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)))
		StepProgressScript.draw_pip(self, center, unit, state)
		if has_focus():
			UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2(5.0, 5.0), size - Vector2(10.0, 10.0)))


## Draws one LED pip centred on `center` (the shapes of the HUD's wave
## indicator and of the tutorial's step progress; never colour alone):
##   STATE_DONE      a lit LED (token signal) with a tick cut into it
##   STATE_CURRENT   a chamfered pill (accent, text.primary rim, a faint
##                   static halo; no halo in high contrast), 2.6 x 1.3 units;
##                   `playing` adds a "play" arrow head
##   STATE_UPCOMING  a dark LED socket with a line.control rim (hollow)
## `unit` is the size unit in pixels (a done LED is 1.2 units wide).
## `lit` (alpha > 0) replaces the accent of the current pill and the signal
## of a done LED (the HUD's wave readout lights them in light.solus, Dark
## Stage Phase 2); the play arrow is then drawn in surface.panel, and the
## current pill is a capsule of the same size (pip_box(): the HUD's glass
## pills are round, and a chamfered lozenge among them read as a broken
## shape). The tutorial's step progress, still Synth Console, gives no
## `lit` and keeps the chamfer.
static func draw_pip(canvas: CanvasItem, center: Vector2, unit: float, state: StringName, playing: bool = false, lit: Color = Color(0, 0, 0, 0)) -> void:
	var hc: bool = UiStyle.high_contrast()
	match state:
		STATE_CURRENT:
			var pill: Vector2 = CURRENT_PIP * unit
			var rect: Rect2 = Rect2(center - pill * 0.5, pill)
			var accent: Color = UiStyle.color(&"accent") if lit.a <= 0.0 else lit
			if lit.a > 0.0:
				pip_box(lit, true, hc, UiStyle.color(&"text.primary")).draw(canvas.get_canvas_item(), rect)
			else:
				var box: ChamferStyleBox = UiStyle.box(accent, UiStyle.color(&"text.primary"),
					UiStyle.BORDER_CONTROL if not hc else 3, maxf(3.0, roundf(pill.y * 0.32)), 0.0, 0.0)
				if not hc:
					box.glow_color = Color(accent, UiStyle.GLOW_ALPHA_MAX)
					box.glow_width = UiStyle.GLOW_WIDTH
				box.draw(canvas.get_canvas_item(), rect)
			if playing:
				var radius: float = pill.y * 0.5
				ThemePalette.draw_arrow_head(canvas, center + Vector2(radius * 0.45, 0.0), Vector2.RIGHT,
					radius * 0.9, radius * 0.95, UiStyle.color(&"on.accent") if lit.a <= 0.0 else UiStyle.color(&"surface.panel"))
		STATE_DONE:
			var radius: float = unit * 0.6
			UiStyle.draw_led(canvas, center, radius, true, 0.0, lit)
			var tick: PackedVector2Array = PackedVector2Array([
				center + Vector2(-0.42, 0.02) * radius,
				center + Vector2(-0.12, 0.34) * radius,
				center + Vector2(0.44, -0.32) * radius,
			])
			canvas.draw_polyline(tick, UiStyle.color(&"surface.panel"), maxf(2.0, radius * 0.26), true)
		_:
			UiStyle.draw_led(canvas, center, unit * 0.55, false)
			if hc:
				canvas.draw_arc(center, unit * 0.55 - 1.5, 0.0, TAU, 24, UiStyle.color(&"line.control"), 3.0, true)


## The box of a capsule pip of the HUD (Dark Stage): the wave readout's
## current pip and the rewind button's stamina pips. `on`: filled with
## `color`; off: an unlit signal.off socket with a line.control rim (a
## shape, never colour alone). `rim` (alpha > 0, an `on` pip) adds an
## outline (2 px in high contrast) and, outside high contrast, a faint
## static halo of `color`: the current wave's pip.
static func pip_box(color: Color, on: bool, hc: bool, rim: Color = Color(0, 0, 0, 0)) -> GlassPillBox:
	var mode: StringName = UiStyle.color_blind_mode()
	var box: GlassPillBox = GlassPillBox.new()
	box.highlight = Color(0, 0, 0, 0)
	if on:
		box.fill = color
		box.edge = rim
		box.edge_width = 2.0 if hc else 1.0
		if rim.a > 0.0 and not hc:
			box.halo = Color(color, UiStyle.GLOW_ALPHA_MAX)
			box.halo_width = UiStyle.GLOW_WIDTH
	else:
		box.fill = UiStyle.color_for(&"signal.off", hc, mode)
		box.edge = UiStyle.color_for(&"line.control", hc, mode)
		box.edge_width = 1.0
	return box


## Draws one capsule pip in `rect` (pip_box()).
static func draw_capsule_pip(canvas: CanvasItem, rect: Rect2, color: Color, on: bool) -> void:
	pip_box(color, on, UiStyle.high_contrast()).draw(canvas.get_canvas_item(), rect)


var _pips: Array[Pip] = []
var _label: Label = null
## The free room before the text: a part of the row, so it stands between the
## pips and the text in both directions (a container's margins never mirror).
var _air: Control = null
var _index: int = 0
var _total: int = 0

## The width the row may take (see the header); INF: all it wants.
var room: float = INF:
	set(value):
		if room != value:
			room = value
			if _total > 0:
				show_step(_index, _total)


func _init() -> void:
	name = "StepProgress"
	alignment = BoxContainer.ALIGNMENT_BEGIN
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override(&"separation", PIP_GAP)
	_air = Control.new()
	_air.name = "Air"
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_air)
	_label = Label.new()
	_label.name = "StepLabel"
	# "Step 2 of 5": a mono readout (UiStyle.LABEL_STEP, from the Theme).
	_label.theme_type_variation = UiStyle.LABEL_STEP
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_label)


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
	_label.text = I18n.t("Step %d of %d") % [_index + 1, _total] if _total > 0 else ""
	_label.accessibility_name = _label.text
	var look: Dictionary = _look(room)
	_label.visible = int(look["px"]) > 0
	_air.visible = _label.visible
	if _label.visible and _label.get_theme_font_size(&"font_size") != int(look["px"]):
		_label.add_theme_font_size_override(&"font_size", look["px"])
		# A Label keeps the least size of its old font until the next frame.
		_label.update_minimum_size()
	_air.custom_minimum_size.x = maxf(0.0, float(look["margin"]) - float(look["gap"]))
	add_theme_constant_override(&"separation", look["gap"])
	for i: int in _pips.size():
		var pip: Pip = _pips[i]
		pip.state = state_of(i)
		pip.unit = look["unit"]
		pip.custom_minimum_size = Vector2(look["current"] if pip.state == STATE_CURRENT else look["side"], look["side"])
		pip.accessibility_name = I18n.t("Step %d of %d") % [i + 1, _total]
		var words: String = I18n.t(str(STATE_WORDS[pip.state]))
		var action: String = I18n.t("Plays this step again.") if pip.state == STATE_CURRENT else I18n.t("Shows this step.")
		pip.accessibility_description = "%s %s" % [I18n.t(str(STATE_SENTENCES[pip.state])), action]
		pip.tooltip_text = I18n.t("Step %d of %d, %s") % [i + 1, _total, words]
		pip.queue_redraw()


## The size of the row where it may take `width` px.
func size_in(width: float) -> Vector2:
	return _look(width)["size"]


## The row in `width` px (see the header): {unit, side and current (a pip's
## square, the current one's width), gap, margin (before the text), px (of
## the text; 0: without it), size}.
func _look(width: float) -> Dictionary:
	var touch: float = float(ThemePalette.MIN_TOUCH_TARGET)
	var count: int = _total
	var unit: float = float(UiStyle.px(PIP_UNIT))
	var side: float = maxf(touch, unit * 1.9)
	var current: float = maxf(side, unit * 3.0)
	var margin: int = UiStyle.px(TEXT_GAP)
	var px: int = UiStyle.type_px(&"numeric")
	var words: Vector2 = _words(px)
	var full: Vector2 = Vector2(side * float(count - 1) + current + float(PIP_GAP * count + margin) + words.x, maxf(side, words.y))
	if full.x <= width + 0.01:
		return {"unit": unit, "side": side, "current": current, "gap": PIP_GAP, "margin": margin, "px": px, "size": full}
	# The current pip's pill stays inside the touch target.
	unit = minf(unit, floorf((touch - 4.0) / CURRENT_PIP.x))
	var pips: float = touch * float(count)
	for air: int in [TEXT_GAP, TEXT_GAP_TIGHT]:
		px = UiStyle.type_px(&"numeric")
		while px >= UiStyle.MIN_TEXT_PX and _words(px).x > width - pips - float(air) + 0.01:
			px -= 1
		if px >= UiStyle.MIN_TEXT_PX:
			words = _words(px)
			margin = clampi(floori(width - pips - words.x), air, margin)
			return {"unit": unit, "side": touch, "current": touch, "gap": 0, "margin": margin, "px": px,
				"size": Vector2(pips + float(margin) + words.x, maxf(touch, words.y))}
	return {"unit": unit, "side": touch, "current": touch, "gap": 0, "margin": 0, "px": 0, "size": Vector2(pips, touch)}


## The size of "Step 2 of 5" at `px`.
func _words(px: int) -> Vector2:
	return _label.get_theme_font(&"font").get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).ceil()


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
	return I18n.t("Step %d of %d, %s") % [index + 1, _total, I18n.t(str(STATE_WORDS[state_of(index)]))]


func _on_pip_pressed(index: int) -> void:
	step_chosen.emit(index)


func _on_pip_focused(index: int) -> void:
	pip_focused.emit(index)
