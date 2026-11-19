extends HBoxContainer
## RewindControl: the HUD's two rewind buttons and the stamina readout (spec
## 15.19). It only shows a RewindStamina (src/systems/rewind_stamina.gd) and
## reports what the player asked for; the board (game_board.gd) owns the
## rewind itself.
##
##     const RewindControl := preload("res://src/ui/rewind_control.gd")
##     var control: RewindControl = RewindControl.new()
##     control.bind(stamina)                          # the live RewindStamina
##     control.set_state(wave_index, turns_total, planning)
##     control.rewind_requested.connect(func(to_first: bool) -> void: ...)
##
## PARTS
##   RewindButton       the Rewind button. It carries the stamina ON it: a
##                      rewind pictogram (two arrowheads pointing left), three
##                      pips (lit = a point of stamina, hollow = spent; filled
##                      against hollow, so never colour alone) and the number
##                      ("2 of 3"). In the WIDE form (`wide`, set by the HUD
##                      when the row has room) the word "Rewind" and the
##                      rewind key as a keycap take the pictogram's place,
##                      with the pips and the number on a second line under
##                      them; in the narrow form the key is in the tooltip
##                      (drawn as a keycap) and in the accessible description.
##   RewindFirstButton  "To wave 1": a skip-to-start pictogram and a "1". The
##                      second way to the hold action, for players who cannot
##                      hold (switch access, a screen reader, some touch
##                      users): one activation does what holding does.
##   Both are at least UiStyle.SIZE_TARGET (44 px) wide and tall, focusable
##   also while disabled, and say in their accessible description and tooltip
##   what they do, what it costs, how much stamina is left and, when
##   disabled, why (RewindStamina.describe()).
##
## TAP AND HOLD (on RewindButton, with the mouse, a finger, Enter / Space on
## the focused button, or the rewind key through press_begin() / press_end())
##   released within RewindStamina.TAP_SECONDS    -> rewind_requested(false)
##   held for RewindStamina.HOLD_SECONDS (0.7 s)  -> rewind_requested(true),
##                                                   once, while still down
##   released in between                          -> hold_cancelled, nothing
##   While the hold runs past the tap time a bar fills along the bottom of
##   the button (hold_fraction()); it is a plain bar in every mode, steps
##   with the frames and never flashes. When the hold completes without
##   enough stamina for wave 1, refused(true) is emitted instead. An
##   activation that comes without a press (an accessibility click) is a tap.
##   The hold belongs to this button only: its press never reaches the grid,
##   so it cannot start the board's own long press.
##
## Time moves with step(delta); _process() calls it. Tests call
## set_process(false) and step() themselves, never a real wait.
##
## Sizes follow the font scale (narrow_size(), wide_size()); call
## apply_theme() after a settings change and refresh_key_hints() after the
## bindings change. mouse_filter of the row is PASS; the buttons stop it.

## The player asked for a rewind: one wave back (false) or to wave 1 (true).
signal rewind_requested(to_first: bool)
## The player asked for a rewind that is not possible now (a completed hold
## without the stamina for wave 1). The board says why.
signal refused(to_first: bool)
## A hold was released after the tap time and before it completed.
signal hold_cancelled()

const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")

## Text size of the number ("2 of 3") before the font scale.
const NUMBER_PX: int = 12
## Pictogram height, pip size and gaps before the font scale.
const GLYPH_PX: float = 12.0
const PIP_WIDTH: float = 8.0
const PIP_HEIGHT: float = 6.0
const PIP_GAP: float = 3.0
## Padding inside the narrow button (the button box draws its own edge).
const PAD_X: float = 5.0
const PAD_Y: float = 3.0
## Side padding of the wide button.
const WIDE_PAD_X: float = 8.0
## Height of the hold bar.
const HOLD_BAR: float = 3.0

var rewind_button: Button = null
var first_button: Button = null
## The stamina shown (bind()).
var stamina: RewindStamina = null
## Wide form: the word "Rewind" and the keycap are on the Rewind button.
var wide: bool = false:
	set(value):
		if wide != value:
			wide = value
			_update_sizes()

var _wave_index: int = 0
var _turns_total: int = 0
var _planning: bool = false
## A press of the Rewind button (or the key) is down.
var _down: bool = false
var _held: float = 0.0
## The hold of this press already did its work (or was refused).
var _fired: bool = false
## Frame of the last release: the `pressed` that belongs to it is ignored.
var _release_frame: int = -1


func _init() -> void:
	name = "RewindControl"
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override(&"separation", UiStyle.SPACE_1)
	rewind_button = Keycap.KeyButton.new()
	rewind_button.name = "RewindButton"
	_setup_button(rewind_button)
	rewind_button.accessibility_name = "Rewind"
	rewind_button.draw.connect(_draw_rewind)
	rewind_button.button_down.connect(press_begin)
	rewind_button.button_up.connect(press_end)
	rewind_button.pressed.connect(_on_rewind_pressed)
	add_child(rewind_button)
	first_button = Keycap.KeyButton.new()
	first_button.name = "RewindFirstButton"
	_setup_button(first_button)
	first_button.accessibility_name = "To wave 1"
	first_button.draw.connect(_draw_first)
	first_button.pressed.connect(_on_first_pressed)
	add_child(first_button)


func _ready() -> void:
	_update_sizes()
	_refresh()


func _process(delta: float) -> void:
	step(delta)


func _exit_tree() -> void:
	_drop_press()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Shows `p_stamina` and follows its changes.
func bind(p_stamina: RewindStamina) -> void:
	if stamina == p_stamina:
		return
	if stamina != null and stamina.changed.is_connected(_refresh):
		stamina.changed.disconnect(_refresh)
	stamina = p_stamina
	if stamina != null:
		stamina.changed.connect(_refresh)
	_refresh()


## What the board is doing: the 0-based wave being planned, the number of
## waves, and whether a rewind can happen at all (false during the replay,
## after the end, under a dialog).
func set_state(wave_index: int, turns_total: int, planning: bool) -> void:
	_wave_index = wave_index
	_turns_total = turns_total
	_planning = planning
	_refresh()


## True when a rewind of this kind is possible right now.
func can_rewind(to_first: bool) -> bool:
	return stamina != null and stamina.can_rewind(to_first, _wave_index, _planning)


## A press of the Rewind button or of the rewind key went down. Returns false
## (and starts nothing) when not even one wave back is possible.
func press_begin() -> bool:
	if _down or not can_rewind(false):
		return false
	_down = true
	_held = 0.0
	_fired = false
	rewind_button.queue_redraw()
	return true


## The press ended. A short one is a tap (one wave back); a longer one that
## did not complete the hold is cancelled and does nothing.
func press_end() -> void:
	if not _down:
		return
	var held: float = _held
	var fired: bool = _fired
	_drop_press()
	_release_frame = Engine.get_process_frames()
	if fired:
		return
	if held <= RewindStamina.TAP_SECONDS:
		if can_rewind(false):
			rewind_requested.emit(false)
	else:
		hold_cancelled.emit()


## Forgets a running press without acting on it (the board lost the plan
## phase, the focus went away, the control left the tree).
func cancel_press() -> void:
	_drop_press()


## Moves the hold on by `delta` seconds; at RewindStamina.HOLD_SECONDS it asks
## for "to wave 1" once.
func step(delta: float) -> void:
	if not _down or _fired:
		return
	if not can_rewind(false):
		_drop_press()
		return
	_held += maxf(0.0, delta)
	if _held >= RewindStamina.HOLD_SECONDS:
		_fired = true
		if can_rewind(true):
			rewind_requested.emit(true)
		else:
			refused.emit(true)
	rewind_button.queue_redraw()


## True while a press is down and has not acted yet.
func is_holding() -> bool:
	return _down and not _fired


## How far the hold bar is filled, 0-1: 0 during the tap time, then rising to
## 1 at RewindStamina.HOLD_SECONDS.
func hold_fraction() -> float:
	if not _down:
		return 0.0
	if _fired:
		return 1.0
	var span: float = RewindStamina.HOLD_SECONDS - RewindStamina.TAP_SECONDS
	return clampf((_held - RewindStamina.TAP_SECONDS) / span, 0.0, 1.0)


## Re-reads fonts, sizes and colours after a settings change.
func apply_theme() -> void:
	_update_sizes()
	_refresh()


## Re-reads the rewind key for the keycap, the tooltip and the description.
func refresh_key_hints() -> void:
	_update_sizes()
	_refresh()


## Size of the narrow Rewind button at the current font scale.
func narrow_size() -> Vector2:
	var face: Font = ThemePalette.font(UiStyle.WEIGHT_MEDIUM)
	var number: Vector2 = face.get_string_size(_sample_number(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _number_px())
	var content: float = maxf(maxf(number.x, _pips_width()), _glyph_width())
	var tall: float = PAD_Y * 2.0 + _unit(GLYPH_PX) + 2.0 + _unit(PIP_HEIGHT) + 1.0 + ceilf(face.get_height(_number_px()))
	return Vector2(maxf(UiStyle.SIZE_TARGET, ceilf(content + PAD_X * 2.0)), maxf(UiStyle.SIZE_TARGET, ceilf(tall)))


## Size of the wide Rewind button at the current font scale: the word and
## the keycap on one line, the pips and the number on a second.
func wide_size() -> Vector2:
	var face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
	var top: Vector2 = face.get_string_size("Rewind", HORIZONTAL_ALIGNMENT_LEFT, -1.0, _label_px())
	top.y = face.get_height(_label_px())
	var key: String = _key_text()
	if not key.is_empty():
		var cap: Vector2 = Keycap.cap_size(key, _cap_px())
		top = Vector2(top.x + _unit(6.0) + cap.x, maxf(top.y, cap.y))
	var number_face: Font = ThemePalette.font(UiStyle.WEIGHT_MEDIUM)
	var number: Vector2 = number_face.get_string_size(_sample_number(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _number_px())
	var bottom: Vector2 = Vector2(_pips_width() + _unit(5.0) + number.x, ceilf(number_face.get_height(_number_px())))
	return Vector2(
		maxf(UiStyle.SIZE_TARGET, ceilf(maxf(top.x, bottom.x) + WIDE_PAD_X * 2.0)),
		maxf(UiStyle.SIZE_TARGET, ceilf(top.y + 2.0 + bottom.y + PAD_Y * 2.0)))


## Width of the whole control in its wide form at the current font scale.
func wide_width() -> float:
	return wide_size().x + float(get_theme_constant(&"separation")) + _first_width()


## Width of the whole control in its narrow form.
func narrow_width() -> float:
	return narrow_size().x + float(get_theme_constant(&"separation")) + _first_width()


# ----------------------------------------------------------------------------
# Internals
# ----------------------------------------------------------------------------

func _setup_button(button: Button) -> void:
	button.text = ""
	button.focus_mode = Control.FOCUS_ALL
	button.theme_type_variation = UiStyle.BUTTON_RAIL
	button.size_flags_vertical = Control.SIZE_FILL
	# The press belongs to the button: nothing below it (the grid) sees it.
	button.mouse_filter = Control.MOUSE_FILTER_STOP


func _drop_press() -> void:
	_down = false
	_held = 0.0
	_fired = false
	if rewind_button != null:
		rewind_button.queue_redraw()


func _on_rewind_pressed() -> void:
	# A press that came through button_down / button_up was handled there.
	# `pressed` alone is an activation without a press (accessibility click).
	if _down or _release_frame == Engine.get_process_frames():
		return
	if can_rewind(false):
		rewind_requested.emit(false)


func _on_first_pressed() -> void:
	if can_rewind(true):
		rewind_requested.emit(true)
	else:
		refused.emit(true)


func _refresh() -> void:
	if rewind_button == null or first_button == null:
		return
	var one: bool = can_rewind(false)
	var all: bool = can_rewind(true)
	rewind_button.disabled = not one
	first_button.disabled = not all
	if not one and _down:
		_drop_press()
	var keys: String = KeyBindings.keys_text(KeyBindings.REWIND)
	var about_one: String = "Rewind is not available." if stamina == null else stamina.describe(false, _wave_index, _planning)
	var about_all: String = "Rewind is not available." if stamina == null else stamina.describe(true, _wave_index, _planning)
	var shortcut: String = "" if keys.is_empty() else " Shortcut: %s; hold it for wave 1." % keys
	var tokens: String = "" if keys.is_empty() else " Shortcut: {keys:%s}; hold it for wave 1." % KeyBindings.REWIND
	rewind_button.accessibility_description = about_one + shortcut
	Keycap.set_tooltip(rewind_button, about_one + shortcut, about_one + tokens)
	first_button.accessibility_description = about_all
	Keycap.set_tooltip(first_button, about_all, "")
	rewind_button.queue_redraw()
	first_button.queue_redraw()


func _update_sizes() -> void:
	if rewind_button == null or first_button == null:
		return
	rewind_button.custom_minimum_size = wide_size() if wide else narrow_size()
	first_button.custom_minimum_size = Vector2(_first_width(), UiStyle.SIZE_TARGET)
	rewind_button.queue_redraw()
	first_button.queue_redraw()


## A size that grows with the font scale and never shrinks below its base.
static func _unit(base: float) -> float:
	return roundf(base * maxf(1.0, ThemePalette.font_scale()))


func _number_px() -> int:
	return ThemePalette.font_size(NUMBER_PX)


func _label_px() -> int:
	return UiStyle.text_px(UiStyle.RAIL_BUTTON_PX)


func _cap_px() -> int:
	return ThemePalette.font_size(UiStyle.RAIL_BUTTON_PX - 1)


## The widest number the readout can show (digits have one width in the mono
## face only, so the size is measured on the full text).
func _sample_number() -> String:
	return "%d of %d" % [RewindStamina.MAX_STAMINA, RewindStamina.MAX_STAMINA]


func _number_text() -> String:
	return "0 of %d" % RewindStamina.MAX_STAMINA if stamina == null else stamina.count_text()


func _pips_width() -> float:
	var count: float = float(RewindStamina.MAX_STAMINA)
	return count * _unit(PIP_WIDTH) + (count - 1.0) * _unit(PIP_GAP)


func _glyph_width() -> float:
	return roundf(_unit(GLYPH_PX) * 1.5)


func _first_width() -> float:
	var face: Font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	var one: float = face.get_string_size("1", HORIZONTAL_ALIGNMENT_LEFT, -1.0, _number_px()).x
	return maxf(UiStyle.SIZE_TARGET, ceilf(maxf(_glyph_width() + _unit(3.0), one) + PAD_X * 2.0))


func _key_text() -> String:
	return KeyBindings.label(KeyBindings.REWIND)


func _ink(button: Button) -> Color:
	return UiStyle.color(&"text.disabled") if button.disabled else ThemePalette.text()


## Two arrowheads pointing left, `height` tall, their left tip at `at`.
func _draw_arrows(canvas: Control, at: Vector2, height: float, ink: Color) -> float:
	var half: float = height * 0.5
	var arrow: float = roundf(height * 0.75)
	for index: int in 2:
		var x: float = at.x + float(index) * arrow
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(x, at.y + half), Vector2(x + arrow, at.y), Vector2(x + arrow, at.y + height)]), ink)
	return arrow * 2.0


## The stamina pips, left edge at `at`: lit = filled, spent = a hollow socket
## with a line.control rim.
func _draw_pips(canvas: Control, at: Vector2, dim: bool) -> void:
	var have: int = 0 if stamina == null else stamina.stamina
	var size: Vector2 = Vector2(_unit(PIP_WIDTH), _unit(PIP_HEIGHT))
	var lit: Color = UiStyle.color(&"signal")
	if dim:
		lit = lit.lerp(UiStyle.color(&"text.disabled"), 0.5)
	for index: int in RewindStamina.MAX_STAMINA:
		var rect: Rect2 = Rect2(at + Vector2(float(index) * (size.x + _unit(PIP_GAP)), 0.0), size)
		if index < have:
			canvas.draw_rect(rect, lit, true)
		else:
			canvas.draw_rect(rect, UiStyle.color(&"signal.off"), true)
			canvas.draw_rect(rect.grow(-0.5), UiStyle.color(&"line.control"), false, 1.0)


func _draw_number(canvas: Control, center_x: float, top: float, ink: Color) -> void:
	var face: Font = ThemePalette.font(UiStyle.WEIGHT_MEDIUM)
	var px: int = _number_px()
	var text: String = _number_text()
	var width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	canvas.draw_string(face, Vector2(center_x - width * 0.5, top + face.get_ascent(px)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)


func _draw_rewind() -> void:
	var button: Button = rewind_button
	var area: Vector2 = button.size
	var ink: Color = _ink(button)
	var glyph: float = _unit(GLYPH_PX)
	var pip_height: float = _unit(PIP_HEIGHT)
	var number_face: Font = ThemePalette.font(UiStyle.WEIGHT_MEDIUM)
	var number_height: float = ceilf(number_face.get_height(_number_px()))
	if wide:
		# Line 1: the word and the keycap. Line 2: the pips and the number.
		var face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
		var px: int = _label_px()
		var word: float = face.get_string_size("Rewind", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		var key: String = _key_text()
		var cap: Vector2 = Vector2.ZERO if key.is_empty() else Keycap.cap_size(key, _cap_px())
		var top_width: float = word + (0.0 if key.is_empty() else _unit(6.0) + cap.x)
		var top_height: float = maxf(face.get_height(px), cap.y)
		var total: float = top_height + 2.0 + number_height
		var y: float = maxf(PAD_Y, (area.y - total) * 0.5)
		var x: float = (area.x - top_width) * 0.5
		var baseline: float = y + top_height * 0.5 + (face.get_ascent(px) - face.get_descent(px)) * 0.5
		button.draw_string(face, Vector2(x, baseline).round(), "Rewind", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
		if not key.is_empty():
			Keycap.draw_cap(button.get_canvas_item(), Rect2(Vector2(x + word + _unit(6.0), y + (top_height - cap.y) * 0.5).round(), cap), key, _cap_px(),
				Color(1.0, 1.0, 1.0, 0.45) if button.disabled else Color.WHITE)
		y += top_height + 2.0
		var number_width: float = number_face.get_string_size(_number_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _number_px()).x
		var low_width: float = _pips_width() + _unit(5.0) + number_width
		var low_x: float = (area.x - low_width) * 0.5
		_draw_pips(button, Vector2(low_x, y + (number_height - pip_height) * 0.5).round(), button.disabled)
		_draw_number(button, low_x + _pips_width() + _unit(5.0) + number_width * 0.5, y, ink)
	else:
		var stack: float = glyph + 2.0 + pip_height + 1.0 + number_height
		var y: float = maxf(PAD_Y, (area.y - stack) * 0.5)
		_draw_arrows(button, Vector2((area.x - _glyph_width()) * 0.5, y).round(), glyph, ink)
		y += glyph + 2.0
		_draw_pips(button, Vector2((area.x - _pips_width()) * 0.5, y).round(), button.disabled)
		y += pip_height + 1.0
		_draw_number(button, area.x * 0.5, y, ink)
	_draw_hold_bar(button)


## The hold bar: an outlined track along the bottom of the button that fills
## from the left while the hold runs. A plain bar in every mode.
func _draw_hold_bar(button: Button) -> void:
	var fraction: float = hold_fraction()
	if fraction <= 0.0:
		return
	var track: Rect2 = Rect2(4.0, button.size.y - HOLD_BAR - 3.0, button.size.x - 8.0, HOLD_BAR + 2.0)
	button.draw_rect(track, UiStyle.color(&"signal.off"), true)
	button.draw_rect(Rect2(track.position + Vector2.ONE, Vector2((track.size.x - 2.0) * fraction, HOLD_BAR)), ThemePalette.text(), true)
	button.draw_rect(track.grow(-0.5), UiStyle.color(&"line.control"), false, 1.0)


## Skip to the start: a bar and two arrowheads, with a "1" under them.
func _draw_first() -> void:
	var button: Button = first_button
	var area: Vector2 = button.size
	var ink: Color = _ink(button)
	var glyph: float = _unit(GLYPH_PX)
	var face: Font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	var px: int = _number_px()
	var line: float = ceilf(face.get_height(px))
	var stack: float = glyph + 2.0 + line
	var y: float = maxf(PAD_Y, (area.y - stack) * 0.5)
	var bar: float = maxf(2.0, _unit(2.0))
	var x: float = roundf((area.x - (_glyph_width() + bar + 1.0)) * 0.5)
	button.draw_rect(Rect2(x, roundf(y), bar, glyph), ink, true)
	_draw_arrows(button, Vector2(x + bar + 1.0, roundf(y)), glyph, ink)
	var one: float = face.get_string_size("1", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	button.draw_string(face, Vector2((area.x - one) * 0.5, y + glyph + 2.0 + face.get_ascent(px)).round(), "1", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
