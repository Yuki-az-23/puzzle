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
##   RewindButton       the Rewind button. It carries the stamina ON it: the
##                      HUD's rewind icon (HudIcons &"rewind", an arrow
##                      turning back to the left; never mirrored), three
##                      pips (small capsules; lit = a point of stamina, hollow
##                      = spent; filled against hollow, so never colour
##                      alone). No number is
##                      drawn: the count is in the accessible description
##                      ("2 of 3 left"). The NARROW form is the word
##                      "Rewind" over the pips; where the row has no room for
##                      that word (set_controls(), `word`) it is BARE: a round
##                      button like its neighbours, the icon over the pips
##                      (bare_places()). In the WIDE form (`wide`; no
##                      HUD sets it at present) the icon has the
##                      word beside it, with the pips on a second line. The key is never on the
##                      button: it is in the tooltip (drawn as a keycap) and
##                      in the accessible description.
##   RewindFirstButton  "To wave 1": a round icon button like Hint
##                      (HudIcons.attach(), &"to_first", a bar and a
##                      triangle pointing left), with its small word under
##                      the icon where the row has room (set_controls()):
##                      its cost (2; 1 while wave 2 is planned) is in the
##                      tooltip and the accessible description. The second way to the
##                      hold action, for players who cannot hold (switch
##                      access, a screen reader, some touch users): one
##                      activation does what holding does.
##   Both are black-glass pills (UiStyle.pill_button_box(&"glass", ...), Dark
##   Stage Phase 2: rounded rectangles whose round keeps the padded content
##   inside), and the lit pips are light.solus.
##   Both are at least UiStyle.SIZE_TARGET (44 px) wide and tall, focusable
##   also while disabled, and say in their accessible description and tooltip
##   what they do, what it costs, how much stamina is left and, when
##   disabled, why (RewindStamina.describe()). A DISABLED button that is
##   clicked, tapped or activated with Enter / Space emits refused(), so the
##   board says the reason on the status line and to the screen reader.
##   Every text is in the active language (I18n, spec 15.22).
##
## TAP AND HOLD (on RewindButton, with the mouse, a finger, Enter / Space on
## the focused button, or the rewind key through press_begin(true) /
## press_end())
##   released before RewindStamina.HOLD_SECONDS   -> rewind_requested(false):
##                                                   ANY release before the
##                                                   hold completes is a tap
##   held for RewindStamina.HOLD_SECONDS (0.7 s)  -> rewind_requested(true),
##                                                   once, while still down
##   From RewindStamina.HOLD_BAR_DELAY on a bar fills along the bottom of
##   the button (hold_fraction(), hold_track()); it is a plain bar in every
##   mode, steps
##   with the frames and never flashes. When the hold completes without
##   enough stamina for wave 1, refused(true) is emitted instead. An
##   activation that comes without a press (an accessibility click) is a tap.
##   The hold belongs to this button only: its press never reaches the grid,
##   so it cannot start the board's own long press.
##
## CANCELLING (nothing is rewound, nothing is said)
##   A pointer press that slides off the button: the hold counts only while
##   the press is still inside (its time starts again if the pointer comes
##   back), and the tap comes from the button's own `pressed`, which Godot
##   emits only for a release inside. A release outside does nothing.
##   Focus leaving the Rewind button during a press of Enter / Space on it.
##   The window or the application losing focus (the key's release would be
##   lost), and, for a press of the rewind key, the action no longer being
##   pressed (Input.is_action_pressed) without a release having arrived.
##
## MOVING (spec 15.25) A press is never dropped because the HUD moves the
##   control: while press_down() is true the HUD leaves it in its row (a
##   window that is turned or re-fitted mid-press, while Main holds the
##   form flip back), and press_released tells it to place the control
##   again once the press is over.
##
## Time moves with step(delta); _process() calls it. Tests call
## set_process(false) and step() themselves, never a real wait.
##
## Sizes follow the control scale the HUD gives (set_controls(), E1: at a
## large font scale the controls are held back to 44 px before one of them
## would leave the screen), or the font scale while nobody gave one
## (narrow_size(), wide_size(); size_at() is the narrow Rewind button's size
## at any scale). Call
## apply_theme() after a settings change and refresh_key_hints() after the
## bindings change or when key hints come back (KeyHints, spec 15.23: while
## they are hidden the tooltip has no "Shortcut:"; the accessible
## description keeps it). mouse_filter of the row is PASS; the buttons stop it.

## The player asked for a rewind: one wave back (false) or to wave 1 (true).
signal rewind_requested(to_first: bool)
## The player asked for a rewind that is not possible now (a completed hold
## without the stamina for wave 1, or a disabled button that was clicked,
## tapped or activated). The board says why.
signal refused(to_first: bool)
## A press of the Rewind button or the rewind key ended (released, fired and
## released, or cancelled). The HUD places the control again (MOVING).
signal press_released()

const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const I18n := preload("res://src/systems/i18n.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
## The word on the wide Rewind button and its accessible name (English, the
## catalog key; shown through I18n.t()).
const REWIND_WORD: String = "Rewind"
## The word under the To wave 1 icon and its accessible name.
const FIRST_WORD: String = "To wave 1"

## Text size of the word on the narrow button before the font scale.
const NUMBER_PX: int = 12
## Pip size and gaps before the font scale.
const PIP_WIDTH: float = 8.0
const PIP_HEIGHT: float = 6.0
const PIP_GAP: float = 3.0
## Between the two buttons while nobody gave another gap: the gap between
## the buttons of the HUD's control row (Hud.ROW_GAP). Where the row gives
## some of its gap the HUD gives that here too (set_controls()), so the row
## has one gap.
const BUTTON_GAP: int = UiStyle.SPACE_2
## Padding inside the narrow button (the button box draws its own edge):
## the side padding of the round buttons' low pills with a word, its
## neighbours in the row.
const PAD_X: float = HudIcons.PILL_WORD_PAD
const PAD_Y: float = 3.0
## Side padding of the wide button.
const WIDE_PAD_X: float = 8.0
## Height of the hold bar.
const HOLD_BAR: float = 3.0
## From the bare button's bottom edge to its hold bar: at the very bottom the
## round shape is too narrow for one.
const BARE_BAR_BOTTOM: float = 4.0

var rewind_button: Button = null
var first_button: Button = null
## The stamina shown (bind()).
var stamina: RewindStamina = null
## Wide form: the word "Rewind" is beside the icon on the Rewind button.
var wide: bool = false:
	set(value):
		if wide != value:
			wide = value
			_update_sizes()

## The scale of both buttons (set_controls()); 0: the font scale.
var _control_scale: float = 0.0
## Whether To wave 1 shows its word.
var _first_word: bool = false
## Whether the narrow Rewind button shows its word (else it is bare).
var _word: bool = true
var _wave_index: int = 0
var _turns_total: int = 0
var _planning: bool = false
## A press of the Rewind button (or the key) is down.
var _down: bool = false
var _held: float = 0.0
## The hold of this press already did its work (or was refused).
var _fired: bool = false
## The press is the rewind key's (press_begin(true)), not the button's.
var _from_key: bool = false
## A button press was cancelled while still down: the `pressed` its release
## may still bring is not a tap.
var _swallow: bool = false


func _init() -> void:
	name = "RewindControl"
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override(&"separation", BUTTON_GAP)
	rewind_button = Keycap.KeyButton.new()
	rewind_button.name = "RewindButton"
	_setup_button(rewind_button)
	rewind_button.accessibility_name = I18n.t(REWIND_WORD)
	rewind_button.draw.connect(_draw_rewind)
	rewind_button.button_down.connect(_on_rewind_down)
	rewind_button.button_up.connect(_on_rewind_up)
	rewind_button.pressed.connect(_on_rewind_pressed)
	rewind_button.focus_exited.connect(_on_rewind_focus_exited)
	rewind_button.gui_input.connect(_on_disabled_input.bind(rewind_button))
	add_child(rewind_button)
	first_button = Keycap.KeyButton.new()
	first_button.name = "RewindFirstButton"
	_setup_button(first_button)
	first_button.accessibility_name = I18n.t(FIRST_WORD)
	# A round icon button like Hint, Tutorial and Restart (its own theme
	# variation, size and focus look).
	HudIcons.attach(first_button, &"to_first")
	first_button.pressed.connect(_on_first_pressed)
	first_button.gui_input.connect(_on_disabled_input.bind(first_button))
	add_child(first_button)


func _ready() -> void:
	_update_sizes()
	_refresh()


func _process(delta: float) -> void:
	step(delta)


func _exit_tree() -> void:
	_drop_press()


func _notification(what: int) -> void:
	# A release that happens while the window is away never arrives.
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_press()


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


## The cost of this kind of rewind on the wave being planned.
func cost(to_first: bool) -> int:
	return RewindStamina.cost(to_first, _wave_index)


## A press went down: of the rewind key (`from_key` true; the board calls
## this) or of the Rewind button. Returns false (and starts nothing) when not
## even one wave back is possible.
func press_begin(from_key: bool = false) -> bool:
	if _down or not can_rewind(false):
		return false
	_down = true
	_held = 0.0
	_fired = false
	_from_key = from_key
	rewind_button.queue_redraw()
	return true


## The press of the rewind key ended (the board calls this). Before the hold
## completed it is a tap, one wave back, however long it lasted.
func press_end() -> void:
	if not _down:
		return
	var fired: bool = _fired
	_drop_press()
	if not fired and can_rewind(false):
		rewind_requested.emit(false)


## Forgets a running press without acting on it (the board lost the plan
## phase, the focus went away, the control left the tree).
func cancel_press() -> void:
	if _down and not _from_key:
		_swallow = true
	_drop_press()


## Moves the hold on by `delta` seconds; at RewindStamina.HOLD_SECONDS it asks
## for "to wave 1" once. A key press whose action is no longer pressed is
## dropped; a button press counts only while it is still inside the button.
func step(delta: float) -> void:
	if not _down or _fired:
		return
	if not can_rewind(false):
		_drop_press()
		return
	if _from_key:
		if not Input.is_action_pressed(KeyBindings.REWIND):
			_drop_press()
			return
	elif not _press_inside():
		if _held > 0.0:
			_held = 0.0
			rewind_button.queue_redraw()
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


## True while a press of the button or the key is down, also after its hold
## acted (MOVING in the header).
func press_down() -> bool:
	return _down


## How far the hold bar is filled, 0-1: 0 for the first
## RewindStamina.HOLD_BAR_DELAY seconds, then rising to 1 at HOLD_SECONDS.
func hold_fraction() -> float:
	if not _down:
		return 0.0
	if _fired:
		return 1.0
	var span: float = RewindStamina.HOLD_SECONDS - RewindStamina.HOLD_BAR_DELAY
	return clampf((_held - RewindStamina.HOLD_BAR_DELAY) / span, 0.0, 1.0)


## Re-reads fonts, sizes and colours after a settings change.
func apply_theme() -> void:
	_update_sizes()
	_refresh()


## Re-reads the rewind key for the keycap, the tooltip and the description.
func refresh_key_hints() -> void:
	_update_sizes()
	_refresh()


## Gives both buttons their scale (over 0), each its word (`first_word`: To
## wave 1's, `word`: Rewind's) and the pair its gap (the HUD, from the plan).
## A press that is down goes on (MOVING).
func set_controls(control_scale: float, first_word: bool, gap: int = BUTTON_GAP, word: bool = true) -> void:
	if gap != get_theme_constant(&"separation"):
		add_theme_constant_override(&"separation", gap)
	if is_equal_approx(control_scale, _control_scale) and first_word == _first_word and word == _word:
		return
	_control_scale = control_scale
	_first_word = first_word
	_word = word
	_update_sizes()


## Size of the narrow Rewind button at a control scale: the word over the
## pips, in the active language; without `worded` a round button (pure).
static func size_at(control_scale: float, worded: bool = true) -> Vector2:
	if not worded:
		return HudIcons.pill_size("", control_scale)
	var face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
	var px: int = _text_at(NUMBER_PX, control_scale)
	var word: float = face.get_string_size(I18n.t(REWIND_WORD), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var content: float = maxf(word, _pips_width_at(control_scale))
	var tall: float = PAD_Y * 2.0 + _narrow_tall(control_scale)
	# At least the round icon buttons' height, so the row keeps its height
	# and the hold bar has room under the pips.
	return Vector2(maxf(UiStyle.SIZE_TARGET, ceilf(content + PAD_X * 2.0)), maxf(HudIcons.pill_side(control_scale), ceilf(tall)))


## Where the bare Rewind button draws (pure): &"icon" where a low pill has
## its icon, &"pips" under it, and &"bar", the hold's, as long as the round
## shape is wide there.
static func bare_places(control_scale: float) -> Dictionary:
	var size: Vector2 = size_at(control_scale, false)
	var icon: Rect2 = HudIcons.pill_icon_rect(size, true)
	var pips: Vector2 = Vector2(_pips_width_at(control_scale), _unit_at(PIP_HEIGHT, control_scale))
	var bottom: float = size.y - _unit_at(BARE_BAR_BOTTOM, control_scale)
	# One pixel inside the round edge.
	var radius: float = size.y * 0.5 - 1.0
	var down: float = bottom - size.y * 0.5
	var half: float = floorf(sqrt(maxf(0.0, radius * radius - down * down)))
	return {
		&"icon": icon,
		&"pips": Rect2(Vector2(roundf((size.x - pips.x) * 0.5), icon.end.y + 3.0), pips),
		&"bar": Rect2(size.x * 0.5 - half, bottom - HOLD_BAR - 2.0, half * 2.0, HOLD_BAR + 2.0),
	}


## Height of the narrow button's word and pips.
static func _narrow_tall(control_scale: float) -> float:
	return ceilf(UiStyle.font(UiStyle.WEIGHT_SEMIBOLD).get_height(_text_at(NUMBER_PX, control_scale))) + 3.0 + _unit_at(PIP_HEIGHT, control_scale)


## Size of the narrow Rewind button now.
func narrow_size() -> Vector2:
	return size_at(_scale(), _word)


## Size of the wide Rewind button now: the icon and
## the word on one line, the pips on a second.
func wide_size() -> Vector2:
	var face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
	var top: Vector2 = face.get_string_size(label_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _label_px())
	top.y = face.get_height(_label_px())
	top.x += _wide_icon_side() + _unit(4.0)
	var bottom: Vector2 = Vector2(_pips_width(), _unit(PIP_HEIGHT))
	return Vector2(
		maxf(UiStyle.SIZE_TARGET, ceilf(maxf(top.x, bottom.x) + WIDE_PAD_X * 2.0)),
		maxf(HudIcons.pill_side(_scale()), ceilf(top.y + 2.0 + bottom.y + PAD_Y * 2.0)))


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
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The press belongs to the button: nothing below it (the grid) sees it.
	button.mouse_filter = Control.MOUSE_FILTER_STOP


func _drop_press() -> void:
	var was_down: bool = _down
	_down = false
	_held = 0.0
	_fired = false
	_from_key = false
	if rewind_button != null:
		rewind_button.queue_redraw()
	if was_down:
		press_released.emit()


## True while the Rewind button's own press (pointer, or Enter / Space on the
## focused button) is down AND still inside the button.
func _press_inside() -> bool:
	var drawn: int = rewind_button.get_draw_mode()
	return drawn == BaseButton.DRAW_PRESSED or drawn == BaseButton.DRAW_HOVER_PRESSED


func _on_rewind_down() -> void:
	_swallow = false
	press_begin(false)


## Godot emits `pressed` only for a release inside the button (and for an
## activation without a press, an accessibility click): that is the tap.
func _on_rewind_pressed() -> void:
	if _swallow:
		_swallow = false
		return
	if _down and _from_key:
		return
	var fired: bool = _down and _fired
	_drop_press()
	if fired:
		return
	# The page's own element of the button is pressed also while it is off.
	if can_rewind(false):
		rewind_requested.emit(false)
	else:
		refused.emit(false)


## `button_up` comes after `pressed`, and also for a release outside the
## button: whatever is left of the press is dropped, nothing is rewound.
func _on_rewind_up() -> void:
	_swallow = false
	if _down and not _from_key:
		_drop_press()


func _on_rewind_focus_exited() -> void:
	if _down and not _from_key:
		cancel_press()


## A disabled button was clicked, tapped or activated: ask the board to say
## why (touch has no tooltip to read the reason from).
func _on_disabled_input(event: InputEvent, button: Button) -> void:
	if not button.disabled:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var click: bool = mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	var key: bool = event.is_action_pressed(&"ui_accept") and not event.is_echo()
	if click or key:
		refused.emit(button == first_button)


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
	var unavailable: String = I18n.t("Rewind is not available.")
	var about_one: String = unavailable if stamina == null else stamina.describe(false, _wave_index, _planning)
	var about_all: String = unavailable if stamina == null else stamina.describe(true, _wave_index, _planning)
	var shortcut: String = "" if keys.is_empty() else " " + I18n.t("Shortcut: %s; hold it for wave 1.") % keys
	var tokens: String = "" if keys.is_empty() else " " + I18n.t("Shortcut: {keys:rewind_wave}; hold it for wave 1.")
	rewind_button.accessibility_description = about_one + shortcut
	if Keycap.hints_shown():
		Keycap.set_tooltip(rewind_button, about_one + shortcut, about_one + tokens)
	else:
		# The tooltip names no key on a touch phone (spec 15.23).
		Keycap.set_tooltip(rewind_button, about_one, "")
	first_button.accessibility_description = about_all
	Keycap.set_tooltip(first_button, about_all, "")
	rewind_button.queue_redraw()
	first_button.queue_redraw()


func _update_sizes() -> void:
	if rewind_button == null or first_button == null:
		return
	rewind_button.custom_minimum_size = wide_size() if wide else narrow_size()
	HudIcons.set_pill(first_button, I18n.t(FIRST_WORD) if _first_word else "", _scale())
	# The narrow button's content stands in its middle: with that much room
	# over and under it the ends can be as round as its neighbours'.
	if wide:
		_style_pill(rewind_button, WIDE_PAD_X, PAD_Y)
	elif not _word:
		# Round, as its neighbours: what it draws lies inside the circle.
		var half: float = floorf(rewind_button.custom_minimum_size.y * 0.5)
		_style_pill(rewind_button, half, half)
	else:
		_style_pill(rewind_button, PAD_X, maxf(PAD_Y, floorf((rewind_button.custom_minimum_size.y - _narrow_tall(_scale())) * 0.5)))
	rewind_button.queue_redraw()
	first_button.queue_redraw()


## A black-glass pill for `button` (Dark Stage Phase 2): its corners no
## rounder than keeps the drawn content (inset `pad_x` x `pad_y`) inside the
## shape; its size comes from custom_minimum_size, never from the box.
func _style_pill(button: Button, pad_x: float, pad_y: float) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(state, UiStyle.pill_button_box(&"glass", state, pad_x, pad_y))


## The scale the buttons have: the HUD's, or the font scale.
func _scale() -> float:
	return _control_scale if _control_scale > 0.0 else ThemePalette.font_scale()


## A size that grows with a scale and never shrinks below its base.
static func _unit_at(base: float, control_scale: float) -> float:
	return roundf(base * maxf(1.0, control_scale))


func _unit(base: float) -> float:
	return _unit_at(base, _scale())


static func _text_at(base: int, control_scale: float) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, roundi(float(base) * control_scale))


func _number_px() -> int:
	return _text_at(NUMBER_PX, _scale())


func _label_px() -> int:
	return _text_at(UiStyle.RAIL_BUTTON_PX, _scale())


## The side of the icon beside the word in the wide form.
func _wide_icon_side() -> float:
	return roundf(UiStyle.font(UiStyle.WEIGHT_SEMIBOLD).get_height(_label_px()))


## The word drawn on the Rewind button (over the pips in the narrow form,
## beside the icon in the wide one), in the active language.
func label_text() -> String:
	return I18n.t(REWIND_WORD)


static func _pips_width_at(control_scale: float) -> float:
	var count: float = float(RewindStamina.MAX_STAMINA)
	return count * _unit_at(PIP_WIDTH, control_scale) + (count - 1.0) * _unit_at(PIP_GAP, control_scale)


func _pips_width() -> float:
	return _pips_width_at(_scale())


## Width of the To wave 1 button now.
func _first_width() -> float:
	return HudIcons.pill_size(I18n.t(FIRST_WORD) if _first_word else "", _scale()).x


## The cost shown on the To wave 1 button ("2"; "1" while wave 2 is planned).
func first_cost_text() -> String:
	return str(cost(true))


func _ink(button: Button) -> Color:
	return UiStyle.color(&"text.disabled") if button.disabled else ThemePalette.text()


## Icon `id` (HudIcons) in `rect`, its lines as wide as the HUD's icons of
## that size. Pure geometry from HudIcons: never mirrored right to left.
func _draw_glyph(canvas: Control, id: StringName, rect: Rect2, ink: Color) -> void:
	var side: float = minf(rect.size.x, rect.size.y)
	HudIcons.draw_icon(canvas, id, rect, ink, HudIcons.stroke_width(side))


## The stamina pips, left edge at `at`: small capsules, the HUD's pip
## (StepProgress.draw_capsule_pip()): lit = filled in light.solus (Dark
## Stage Phase 2), spent = a hollow socket with a line.control rim.
func _draw_pips(canvas: Control, at: Vector2, dim: bool) -> void:
	var have: int = 0 if stamina == null else stamina.stamina
	var size: Vector2 = Vector2(_unit(PIP_WIDTH), _unit(PIP_HEIGHT))
	var lit: Color = UiStyle.color(&"light.solus")
	if dim:
		lit = lit.lerp(UiStyle.color(&"text.disabled"), 0.5)
	for index: int in RewindStamina.MAX_STAMINA:
		var rect: Rect2 = Rect2(at + Vector2(float(index) * (size.x + _unit(PIP_GAP)), 0.0), size)
		StepProgress.draw_capsule_pip(canvas, rect, lit, index < have)


func _draw_rewind() -> void:
	var button: Button = rewind_button
	var area: Vector2 = button.size
	var ink: Color = _ink(button)
	var pip_height: float = _unit(PIP_HEIGHT)
	if wide:
		# Line 1: the icon and the word. Line 2: the pips.
		var face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
		var px: int = _label_px()
		var word_text: String = label_text()
		var word: float = face.get_string_size(word_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		var icon: float = _wide_icon_side()
		var top_width: float = icon + _unit(4.0) + word
		var top_height: float = face.get_height(px)
		var total: float = top_height + 2.0 + pip_height
		var y: float = maxf(PAD_Y, (area.y - total) * 0.5)
		var x: float = (area.x - top_width) * 0.5
		_draw_glyph(button, &"rewind", Rect2(Vector2(x, y + (top_height - icon) * 0.5).round(), Vector2(icon, icon)), ink)
		var baseline: float = y + top_height * 0.5 + (face.get_ascent(px) - face.get_descent(px)) * 0.5
		button.draw_string(face, Vector2(x + icon + _unit(4.0), baseline).round(), word_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
		y += top_height + 2.0
		_draw_pips(button, Vector2((area.x - _pips_width()) * 0.5, y).round(), button.disabled)
	elif not _word:
		# Bare: the icon over the pips.
		var places: Dictionary = bare_places(_scale())
		_draw_glyph(button, &"rewind", places[&"icon"], ink)
		_draw_pips(button, (places[&"pips"] as Rect2).position, button.disabled)
	else:
		# Narrow: the word over the pips.
		var face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
		var px: int = _number_px()
		var word_text: String = label_text()
		var word: float = face.get_string_size(word_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		var word_height: float = ceilf(face.get_height(px))
		var y: float = maxf(PAD_Y, (area.y - word_height - 3.0 - pip_height) * 0.5)
		button.draw_string(face, Vector2((area.x - word) * 0.5, y + face.get_ascent(px)).round(), word_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
		_draw_pips(button, Vector2((area.x - _pips_width()) * 0.5, y + word_height + 3.0).round(), button.disabled)
	_draw_hold_bar(button)


## The hold bar: an outlined track along the bottom of the button that fills
## from the left while the hold runs. A plain bar in every mode.
func _draw_hold_bar(button: Button) -> void:
	var fraction: float = hold_fraction()
	if fraction <= 0.0:
		return
	var track: Rect2 = hold_track()
	button.draw_rect(track, UiStyle.color(&"signal.off"), true)
	button.draw_rect(Rect2(track.position + Vector2.ONE, Vector2((track.size.x - 2.0) * fraction, HOLD_BAR)), ThemePalette.text(), true)
	button.draw_rect(track.grow(-0.5), UiStyle.color(&"line.control"), false, 1.0)


## Where the hold bar's track lies on the Rewind button now.
func hold_track() -> Rect2:
	if not wide and not _word:
		return bare_places(_scale())[&"bar"]
	var button: Button = rewind_button
	# Kept inside the pill's rounded corners: the inset is where the
	# corner's arc crosses the track's lowest row (1 px above the edge),
	# plus 1 px so the outline clears the glass edge too.
	var bottom: float = 1.0
	var inset: float = 4.0
	var box: StyleBox = button.get_theme_stylebox(&"normal")
	if box != null and box.has_method(&"corner_radius"):
		var r: float = float(box.call(&"corner_radius", Rect2(Vector2.ZERO, button.size)))
		var up: float = minf(r, bottom)
		inset = maxf(inset, ceilf(r - sqrt(maxf(0.0, r * r - (r - up) * (r - up)))) + 1.0)
	return Rect2(inset, button.size.y - bottom - HOLD_BAR - 2.0, maxf(0.0, button.size.x - 2.0 * inset), HOLD_BAR + 2.0)


