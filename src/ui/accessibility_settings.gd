extends Control
## Settings screen (spec 14.4, plus audio, controls and progress).
##
## Accessibility: high contrast, font scale (0.8-2.0), reduced motion,
## colour-blind mode, screen-reader announcements, and a testing aid that
## shows every announcement as text on screen.
## Auto-pulse timer (spec 15.14, WCAG 2.2.1): "AutoPulseTimerOption" chooses
## how long the countdown of an auto-pulse level runs: Standard, Long (x2),
## Very long (x4) or Off (I pulse myself) (SettingsManager.auto_pulse_timer).
## Audio: mute (AudioInit.user_muted), SFX volume and music volume
## (AudioManager). The three values are stored through SaveManager in the
## section "audio" (keys "muted", "sfx_volume", "music_volume"); Main applies
## them again at startup.
## Controls (spec 15.9): one row per action of KeyBindings.ACTIONS showing its
## keys as keycaps (Keycap; the hidden "KeysLabel" keeps the same line as
## plain text), with four buttons:
##   Change  press it, then press a key: that key replaces the action's keys
##   Add     press it, then press a key: the action gets one more key
##   Clear   removes the action's own keys (fixed keys stay)
##   Reset   back to the default keys of that action
## and "Reset all controls" below them (press twice). While the screen waits
## for a key ("capture") every key press is taken by it: Escape cancels, any
## other key is offered to KeyBindings, which refuses reserved keys and keys
## another action uses; a refusal keeps the capture open. A click or tap
## anywhere else, losing focus, or Back also cancels. Each step is shown on
## the status line and announced ("Press a key for Rotate operator.",
## "Rotate operator is now Q."). The rows only call KeyBindings; saving and
## the InputMap follow from its `changed` signal (SettingsManager, GameEvents).
## Progress: reset all stars and best scores, after a confirmation.
##
## Every change applies at once. The accessibility values and the key
## bindings are stored by SettingsManager.
##
## setup(params): {return_to: StringName, return_params: Dictionary}. Back
## (the button, Escape, the system back request) navigates to `return_to`
## with `return_params`; without them it returns to the title screen.
##
## Keys: Up/Down move between the settings, Left/Right change a slider or
## move along the buttons of a controls row, Enter or Space toggles or opens,
## Escape goes back (or cancels a key capture, or closes the reset
## confirmation when it is open). W A S D, or whatever the player bound,
## work like the arrows; the hint at the bottom names the current keys as
## keycaps ("KeyHintCaps"; the hidden "KeyHint" keeps it as plain text).

const Shell := preload("res://src/main/main.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")

const COLUMN_WIDTH: float = 780.0
const CONTROL_WIDTH: float = 240.0
const PREVIEW_CELL: float = 34.0
const SWITCH_SIZE: Vector2 = Vector2(52.0, 28.0)
const SWITCH_ICONS: Array[StringName] = [
	&"checked", &"unchecked", &"checked_disabled", &"unchecked_disabled",
	&"checked_mirrored", &"unchecked_mirrored", &"checked_disabled_mirrored", &"unchecked_disabled_mirrored",
]
const ANNOUNCER_GROUP: StringName = &"sr_announcer"
## The buttons of a controls row stand in one line up to this font scale and
## in two lines above it.
const BINDING_WRAP_SCALE: float = 1.3
const CONTROLS_HELP: String = "Choose Change, then press the new key. Escape cancels. The arrow keys, Enter, Space and Escape always work and cannot be given to another action. Tab, F1 and F2 are reserved."
const COLOR_BLIND_LABELS: Dictionary = {
	&"off": "Off",
	&"deuteranopia": "Deuteranopia",
	&"protanopia": "Protanopia",
	&"tritanopia": "Tritanopia",
}

## Screen that Back returns to.
var return_to: StringName = Shell.SCREEN_TITLE
## Params that screen is opened with.
var return_params: Dictionary = {}

var _back_button: Button = null
var _scroll: ScrollContainer = null
var _status_label: Label = null

var _high_contrast: CheckButton = null
var _font_slider: HSlider = null
var _font_value: Label = null
var _reduced_motion: CheckButton = null
var _color_blind: OptionButton = null
## Auto-pulse timer choice, in WaveClock.TIMER_MODES order.
var _auto_pulse_timer: OptionButton = null
var _preview: Control = null
var _sr_toggle: CheckButton = null
var _toast_toggle: CheckButton = null
var _toast_row: PanelContainer = null
var _mute_toggle: CheckButton = null
var _sfx_slider: HSlider = null
var _sfx_value: Label = null
var _music_slider: HSlider = null
var _music_value: Label = null
var _reset_button: Button = null
var _confirm_panel: PanelContainer = null
var _confirm_label: Label = null
var _cancel_button: Button = null
var _confirm_button: Button = null

## The focusable setting controls, top to bottom (without the Back button).
var _controls: Array[Control] = []
## The controls rows, in the order of KeyBindings.ACTIONS.
var _binding_rows: Array[BindingRow] = []
var _key_hint: Label = null
## _key_hint as the player sees it, with keycaps (key_hint_caps_text()).
var _key_hint_caps: RichTextLabel = null
var _reset_keys_button: Button = null
## True after the first press of "Reset all controls" (the second confirms).
var _reset_keys_armed: bool = false
## The action a key is being captured for (&"" = no capture).
var _capture_action: StringName = &""
## The capture adds a key (Add) instead of replacing the keys (Change).
var _capture_adding: bool = false
## The button that started the capture; pressing it again cancels.
var _capture_button: Button = null
## True while a slider is being dragged with the pointer.
var _dragging: bool = false
## Transparent icon that reserves the space of the hand-drawn switch.
var _switch_icon: ImageTexture = null


func setup(params: Dictionary) -> void:
	var target: Variant = params.get("return_to", Shell.SCREEN_TITLE)
	if target is StringName or target is String:
		var id: StringName = StringName(str(target))
		if Shell.SCREEN_SCENES.has(id) and id != Shell.SCREEN_SETTINGS:
			return_to = id
	var given: Variant = params.get("return_params", {})
	if given is Dictionary:
		return_params = given


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_sync()
	_apply_settings()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.progress_changed.connect(_update_reset_texts)
	_bindings().changed.connect(_on_bindings_changed)
	Shell.focus_silently(_high_contrast)
	Shell.announce("Settings. %s" % key_hint_text())


func _input(event: InputEvent) -> void:
	if not is_capturing_key():
		return
	# While a key is being captured nothing else may act on the keyboard.
	if event is InputEventKey:
		var key: InputEventKey = event
		get_viewport().set_input_as_handled()
		if not key.pressed or key.echo:
			return
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if code == KEY_ESCAPE:
			cancel_key_capture()
		else:
			_capture_key(code)
	elif event is InputEventAction:
		# Synthetic actions (touch buttons, tests): only "cancel" means something.
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"ui_cancel"):
			cancel_key_capture()
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		# A press anywhere else ends the capture; the press itself still acts.
		# On the capturing button it is left to the button, which cancels.
		if not event.is_pressed():
			return
		var at: Vector2 = Vector2.ZERO
		if event is InputEventMouseButton:
			at = (event as InputEventMouseButton).position
		else:
			at = (event as InputEventScreenTouch).position
		if _capture_button == null or not _capture_button.get_global_rect().has_point(at):
			cancel_key_capture()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		handle_back()


## Back / Escape: cancels a key capture or closes the reset confirmation when
## one is open, otherwise returns to the screen the settings were opened from.
func handle_back() -> bool:
	if is_capturing_key():
		cancel_key_capture()
		return true
	if is_reset_confirmation_open():
		_close_confirmation("Reset cancelled. Your progress is unchanged.")
		return true
	Shell.flush_saves()
	Shell.go_to(return_to, return_params)
	return true


## True while the "really reset?" question is shown.
func is_reset_confirmation_open() -> bool:
	return _confirm_panel != null and _confirm_panel.visible


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override(&"margin_left", 40)
	margin.add_theme_constant_override(&"margin_right", 40)
	margin.add_theme_constant_override(&"margin_top", 24)
	margin.add_theme_constant_override(&"margin_bottom", 16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", 12)
	margin.add_child(layout)

	var header: HBoxContainer = HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override(&"separation", 16)
	layout.add_child(header)

	_back_button = Shell.make_button("Back", &"button", _back_description())
	_back_button.name = "BackButton"
	_back_button.pressed.connect(handle_back)
	header.add_child(_back_button)

	var title: Label = Shell.make_label("Settings", 32, &"text")
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	layout.add_child(_scroll)

	var scroll_margin: MarginContainer = MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Room for the focus outline, which is drawn outside the controls.
	scroll_margin.add_theme_constant_override(&"margin_left", 6)
	scroll_margin.add_theme_constant_override(&"margin_right", 14)
	scroll_margin.add_theme_constant_override(&"margin_top", 6)
	scroll_margin.add_theme_constant_override(&"margin_bottom", 6)
	_scroll.add_child(scroll_margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	column.add_theme_constant_override(&"separation", 8)
	scroll_margin.add_child(column)

	_build_accessibility(column)
	_build_audio(column)
	_build_controls(column)
	_build_progress(column)

	_status_label = Shell.make_label("", 16, &"accent")
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(320.0, 0.0)
	layout.add_child(_status_label)

	_key_hint = Shell.make_label(key_hint_text(), 14, &"muted")
	_key_hint.name = "KeyHint"
	_key_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_key_hint.custom_minimum_size = Vector2(320.0, 0.0)
	layout.add_child(_key_hint)
	# What the player sees: the same hint with the keys drawn as keycaps.
	# KeyHint stays as its plain-text copy, hidden.
	_key_hint_caps = Keycap.make_rich_label(14)
	_key_hint_caps.name = "KeyHintCaps"
	_key_hint_caps.custom_minimum_size = Vector2(320.0, 0.0)
	layout.add_child(_key_hint_caps)
	_key_hint.visible = false


func _build_accessibility(column: VBoxContainer) -> void:
	_add_section(column, "Accessibility")

	_high_contrast = _make_toggle("HighContrastToggle", "High contrast")
	_high_contrast.toggled.connect(_on_high_contrast_toggled)
	_add_row(column, "HighContrastRow", "High contrast",
		"Stronger borders, a plain dark background and white text.", _high_contrast, _high_contrast)

	_font_slider = _make_slider("FontScaleSlider", "Font scale",
		Shell.SettingsScript.FONT_SCALE_MIN, Shell.SettingsScript.FONT_SCALE_MAX, 0.1)
	_font_slider.value_changed.connect(_on_font_scale_changed)
	_font_value = _make_value_label("FontScaleValue")
	_add_row(column, "FontScaleRow", "Font scale",
		"Text size, from 80 to 200 percent.", _slider_box(_font_slider, _font_value), _font_slider)

	_reduced_motion = _make_toggle("ReducedMotionToggle", "Reduced motion")
	_reduced_motion.toggled.connect(_on_reduced_motion_toggled)
	_add_row(column, "ReducedMotionRow", "Reduced motion",
		"Turns off animations. Cascades resolve at once and show text labels instead.", _reduced_motion, _reduced_motion)

	_color_blind = OptionButton.new()
	_color_blind.name = "ColorBlindOption"
	_color_blind.focus_mode = Control.FOCUS_ALL
	_color_blind.custom_minimum_size = Vector2(CONTROL_WIDTH - 60.0, 48.0)
	_color_blind.set_meta(Shell.META_FONT, 18)
	_color_blind.set_meta(Shell.META_KIND, &"button")
	for mode: StringName in Shell.SettingsScript.COLOR_BLIND_MODES:
		_color_blind.add_item(str(COLOR_BLIND_LABELS.get(mode, String(mode).capitalize())))
	_color_blind.item_selected.connect(_on_color_blind_selected)
	Shell.wire_feedback(_color_blind)
	_preview = Control.new()
	_preview.name = "ParticlePreview"
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview.draw.connect(_draw_preview)
	var option_box: HBoxContainer = HBoxContainer.new()
	option_box.add_theme_constant_override(&"separation", 12)
	option_box.add_child(_preview)
	option_box.add_child(_color_blind)
	_add_row(column, "ColorBlindRow", "Colour-blind mode",
		"Changes the particle colours. Particles also always differ by shape.", option_box, _color_blind)

	_auto_pulse_timer = OptionButton.new()
	_auto_pulse_timer.name = "AutoPulseTimerOption"
	_auto_pulse_timer.focus_mode = Control.FOCUS_ALL
	_auto_pulse_timer.custom_minimum_size = Vector2(CONTROL_WIDTH, 48.0)
	_auto_pulse_timer.set_meta(Shell.META_FONT, 18)
	_auto_pulse_timer.set_meta(Shell.META_KIND, &"button")
	for mode: StringName in WaveClock.TIMER_MODES:
		_auto_pulse_timer.add_item(str(WaveClock.TIMER_LABELS.get(mode, String(mode).capitalize())))
	_auto_pulse_timer.item_selected.connect(_on_auto_pulse_timer_selected)
	Shell.wire_feedback(_auto_pulse_timer)
	_add_row(column, "AutoPulseTimerRow", "Auto-pulse timer",
		"Some levels pulse by themselves when the planning time runs out. Long and Very long give two and four times the time; Off lets you pulse yourself.",
		_auto_pulse_timer, _auto_pulse_timer)

	_sr_toggle = _make_toggle("ScreenReaderToggle", "Screen-reader announcements")
	_sr_toggle.toggled.connect(_on_sr_toggled)
	_add_row(column, "ScreenReaderRow", "Screen-reader announcements",
		"Describes what happens in the game to screen readers.", _sr_toggle, _sr_toggle)

	_toast_toggle = _make_toggle("AnnouncementTextToggle", "Show announcements as text")
	_toast_toggle.toggled.connect(_on_toast_toggled)
	_toast_row = _add_row(column, "AnnouncementTextRow", "Show announcements as text",
		"Shows every announcement at the bottom of the screen for a few seconds.", _toast_toggle, _toast_toggle)


func _build_audio(column: VBoxContainer) -> void:
	_add_section(column, "Audio")

	_mute_toggle = _make_toggle("MuteToggle", "Mute")
	_mute_toggle.toggled.connect(_on_mute_toggled)
	_add_row(column, "MuteRow", "Mute", "Silences all sound and music.", _mute_toggle, _mute_toggle)

	_sfx_slider = _make_slider("SfxVolumeSlider", "Sound effects volume", 0.0, 100.0, 5.0)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_sfx_value = _make_value_label("SfxVolumeValue")
	_add_row(column, "SfxVolumeRow", "Sound effects volume",
		"Operators, particles, combos and menu sounds.", _slider_box(_sfx_slider, _sfx_value), _sfx_slider)

	_music_slider = _make_slider("MusicVolumeSlider", "Music volume", 0.0, 100.0, 5.0)
	_music_slider.value_changed.connect(_on_music_changed)
	_music_value = _make_value_label("MusicVolumeValue")
	_add_row(column, "MusicVolumeRow", "Music volume",
		"The ambient background music.", _slider_box(_music_slider, _music_value), _music_slider)


func _build_controls(column: VBoxContainer) -> void:
	_add_section(column, "Controls")
	var help: Label = Shell.make_label(CONTROLS_HELP, 14, &"muted")
	help.name = "ControlsHelp"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(320.0, 0.0)
	column.add_child(help)

	for action: StringName in KeyBindings.action_ids():
		_binding_rows.append(_build_binding_row(column, action))

	_reset_keys_button = Shell.make_button("Reset all controls", &"button")
	_reset_keys_button.name = "ResetControlsButton"
	_reset_keys_button.custom_minimum_size = Vector2(CONTROL_WIDTH - 40.0, 48.0)
	_reset_keys_button.pressed.connect(_on_reset_keys_pressed)
	_reset_keys_button.focus_exited.connect(_disarm_reset_keys)
	_add_row(column, "ResetControlsRow", "Reset all controls",
		"Puts every key back to its default. Press twice to confirm.", _reset_keys_button, _reset_keys_button)


## One action: its name and keys on the left, Change / Add / Clear / Reset on
## the right. Change is the row's stop in the Up/Down order; Left/Right walk
## along the four buttons.
func _build_binding_row(column: VBoxContainer, action: StringName) -> BindingRow:
	var entry: BindingRow = BindingRow.new()
	entry.action = action
	entry.grid = GridContainer.new()
	entry.grid.name = "Buttons"
	entry.grid.columns = 4
	entry.grid.add_theme_constant_override(&"h_separation", 8)
	entry.grid.add_theme_constant_override(&"v_separation", 8)
	entry.change = _make_binding_button(entry, "Change", "Change_%s" % action)
	entry.change.pressed.connect(_on_capture_pressed.bind(entry, false))
	entry.add = _make_binding_button(entry, "Add", "Add_%s" % action)
	entry.add.pressed.connect(_on_capture_pressed.bind(entry, true))
	entry.clear = _make_binding_button(entry, "Clear", "Clear_%s" % action)
	entry.clear.pressed.connect(_on_clear_pressed.bind(entry))
	entry.reset = _make_binding_button(entry, "Reset", "Reset_%s" % action)
	entry.reset.pressed.connect(_on_reset_action_pressed.bind(entry))
	# Filled in by _refresh_binding_row(); set here so _add_row() keeps it.
	entry.change.accessibility_description = "Press Enter, then press the new key."
	entry.row = _add_row(column, "KeyRow_%s" % action, KeyBindings.action_name(action), "", entry.grid, entry.change)
	entry.keys_label = entry.row.find_child("RowHelp", true, false) as Label
	entry.keys_label.name = "KeysLabel"
	# What the player sees: the same line with the keys drawn as keycaps.
	# KeysLabel stays as its plain-text copy, hidden.
	entry.caps = Keycap.make_rich_label(15)
	entry.caps.name = "KeyCaps"
	entry.caps.custom_minimum_size = entry.keys_label.custom_minimum_size
	entry.keys_label.add_sibling(entry.caps)
	entry.keys_label.visible = false
	for button: Button in [entry.add, entry.clear, entry.reset]:
		button.focus_entered.connect(_set_row_active.bind(entry.row, true))
		button.focus_exited.connect(_set_row_active.bind(entry.row, false))
	for button: Button in [entry.change, entry.add]:
		button.focus_exited.connect(_on_capture_focus_lost.bind(button))
	return entry


func _make_binding_button(entry: BindingRow, text: String, node_name: String) -> Button:
	var button: Button = Shell.make_button(text, &"button")
	button.name = node_name
	button.set_meta(Shell.META_FONT, 16)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.grid.add_child(button)
	return button


func _build_progress(column: VBoxContainer) -> void:
	_add_section(column, "Progress")

	_reset_button = Shell.make_button("Reset progress", &"danger")
	_reset_button.name = "ResetButton"
	_reset_button.custom_minimum_size = Vector2(CONTROL_WIDTH - 40.0, 48.0)
	_reset_button.pressed.connect(_on_reset_pressed)
	_add_row(column, "ResetRow", "Reset progress",
		"Erases all stars and best scores. Settings are kept.", _reset_button, _reset_button)

	_confirm_panel = Shell.make_panel(&"note")
	_confirm_panel.name = "ResetConfirm"
	_confirm_panel.visible = false
	column.add_child(_confirm_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	_confirm_panel.add_child(box)
	_confirm_label = Shell.make_label("", 18, &"text")
	_confirm_label.name = "ConfirmLabel"
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.custom_minimum_size = Vector2(320.0, 0.0)
	box.add_child(_confirm_label)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 16)
	box.add_child(buttons)
	_cancel_button = Shell.make_button("Cancel", &"primary", "Keeps your progress.")
	_cancel_button.name = "CancelResetButton"
	_cancel_button.custom_minimum_size = Vector2(140.0, 48.0)
	_cancel_button.pressed.connect(_on_reset_cancelled)
	buttons.add_child(_cancel_button)
	_confirm_button = Shell.make_button("Yes, reset progress", &"danger", "Erases all stars and best scores. This cannot be undone.")
	_confirm_button.name = "ConfirmResetButton"
	_confirm_button.custom_minimum_size = Vector2(220.0, 48.0)
	_confirm_button.pressed.connect(_on_reset_confirmed)
	buttons.add_child(_confirm_button)


func _add_section(column: VBoxContainer, title: String) -> void:
	var label: Label = Shell.make_label(title, 22, &"accent")
	label.name = "%sSection" % title
	column.add_child(label)


## One setting: title and explanation on the left, `widget` on the right.
## `focus_control` is the control inside `widget` that takes keyboard focus.
func _add_row(column: VBoxContainer, row_name: String, title: String, help: String, widget: Control, focus_control: Control) -> PanelContainer:
	var row: PanelContainer = Shell.make_panel(&"row")
	row.name = row_name
	column.add_child(row)

	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 16)
	row.add_child(box)

	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 2)
	box.add_child(texts)
	var title_label: Label = Shell.make_label(title, 18, &"text")
	title_label.name = "RowTitle"
	texts.add_child(title_label)
	var help_label: Label = Shell.make_label(help, 14, &"muted")
	help_label.name = "RowHelp"
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.custom_minimum_size = Vector2(280.0, 0.0)
	texts.add_child(help_label)

	widget.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(widget)

	if focus_control.accessibility_description.is_empty():
		focus_control.accessibility_description = help
	focus_control.tooltip_text = help
	focus_control.focus_entered.connect(_set_row_active.bind(row, true))
	focus_control.focus_exited.connect(_set_row_active.bind(row, false))
	_controls.append(focus_control)
	return row


func _make_toggle(node_name: String, spoken_name: String) -> CheckButton:
	var toggle: CheckButton = CheckButton.new()
	toggle.name = node_name
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.custom_minimum_size = Vector2(120.0, Shell.MIN_TARGET)
	toggle.set_meta(Shell.META_FONT, 16)
	toggle.set_meta(Shell.META_KIND, &"toggle")
	toggle.accessibility_name = spoken_name
	# The default switch icons are too dim on the dark panels: reserve their
	# space with a transparent icon and draw the switch in code.
	for icon_name: StringName in SWITCH_ICONS:
		toggle.add_theme_icon_override(icon_name, _switch_placeholder())
	toggle.draw.connect(_draw_switch.bind(toggle))
	Shell.wire_feedback(toggle)
	return toggle


func _switch_placeholder() -> Texture2D:
	if _switch_icon == null:
		var image: Image = Image.create_empty(int(SWITCH_SIZE.x), int(SWITCH_SIZE.y), false, Image.FORMAT_RGBA8)
		_switch_icon = ImageTexture.create_from_image(image)
	return _switch_icon


## Draws the on/off switch of `toggle` where its icon would be. On and off
## differ by knob position and fill, and by the "On" / "Off" text beside it.
func _draw_switch(toggle: CheckButton) -> void:
	var on: bool = toggle.button_pressed
	var box: StyleBox = toggle.get_theme_stylebox(&"normal")
	var right: float = box.get_margin(SIDE_RIGHT) if box != null else 0.0
	var origin: Vector2 = Vector2(toggle.size.x - SWITCH_SIZE.x - right, (toggle.size.y - SWITCH_SIZE.y) * 0.5)
	var half: float = SWITCH_SIZE.y * 0.5
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.set_corner_radius_all(int(half))
	track.set_border_width_all(2)
	track.anti_aliasing = true
	track.bg_color = Shell.color(&"accent") if on else Shell.color(&"panel_hover")
	track.border_color = Shell.color(&"accent") if on else Shell.color(&"muted")
	toggle.draw_style_box(track, Rect2(origin, SWITCH_SIZE))
	var knob: Vector2 = origin + Vector2(SWITCH_SIZE.x - half if on else half, half)
	toggle.draw_circle(knob, half - 5.0, Shell.color(&"on_accent") if on else Shell.color(&"muted"), true, -1.0, true)


func _make_slider(node_name: String, spoken_name: String, low: float, high: float, step: float) -> HSlider:
	var slider: HSlider = HSlider.new()
	slider.name = node_name
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_ALL
	# The mouse wheel scrolls the page, it must not change a value on the way.
	slider.scrollable = false
	slider.custom_minimum_size = Vector2(CONTROL_WIDTH - 70.0, Shell.MIN_TARGET)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.set_meta(Shell.META_KIND, &"slider")
	slider.accessibility_name = spoken_name
	slider.drag_started.connect(_on_drag_started)
	slider.drag_ended.connect(_on_drag_ended.bind(slider))
	Shell.wire_feedback(slider)
	return slider


func _make_value_label(node_name: String) -> Label:
	var label: Label = Shell.make_label("", 16, &"text")
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _slider_box(slider: HSlider, value_label: Label) -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	box.add_child(slider)
	box.add_child(value_label)
	return box


# ----------------------------------------------------------------------------
# State -> controls
# ----------------------------------------------------------------------------

## Copies the current values into the controls (without firing their
## signals) and refreshes every text that states a value.
func _sync() -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		_high_contrast.set_pressed_no_signal(settings_node.high_contrast_mode)
		_font_slider.set_value_no_signal(settings_node.font_scale)
		_reduced_motion.set_pressed_no_signal(settings_node.reduced_motion)
		var index: int = Shell.SettingsScript.COLOR_BLIND_MODES.find(settings_node.color_blind_mode)
		_color_blind.select(maxi(index, 0))
		_auto_pulse_timer.select(maxi(WaveClock.TIMER_MODES.find(settings_node.auto_pulse_timer), 0))
		_sr_toggle.set_pressed_no_signal(settings_node.sr_announcements)
	var announcer: Shell.SrAnnouncer = _announcer()
	_toast_toggle.set_pressed_no_signal(announcer != null and announcer.toast_enabled)
	_toast_row.visible = announcer != null and _sr_toggle.button_pressed
	_mute_toggle.set_pressed_no_signal(Shell.is_muted())
	_sfx_slider.set_value_no_signal(roundf(Shell.get_volume(&"sfx") * 100.0))
	_music_slider.set_value_no_signal(roundf(Shell.get_volume(&"music") * 100.0))
	_update_texts()
	_link_focus()


func _update_texts() -> void:
	for toggle: CheckButton in [_high_contrast, _reduced_motion, _sr_toggle, _toast_toggle, _mute_toggle]:
		toggle.text = "On" if toggle.button_pressed else "Off"
	_font_value.text = _percent(_font_slider.value * 100.0)
	_sfx_value.text = _percent(_sfx_slider.value)
	_music_value.text = _percent(_music_slider.value)
	var sideways: String = _bindings().pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT)
	_font_slider.accessibility_description = "Text size, currently %s. %s change it." % [_spoken_percent(_font_slider.value * 100.0), sideways]
	_sfx_slider.accessibility_description = "Currently %s. %s change it." % [_spoken_percent(_sfx_slider.value), sideways]
	_music_slider.accessibility_description = "Currently %s. %s change it." % [_spoken_percent(_music_slider.value), sideways]
	_color_blind.accessibility_name = "Colour-blind mode, %s" % _color_blind_label()
	_auto_pulse_timer.accessibility_name = "Auto-pulse timer, %s" % _auto_pulse_timer_label()
	_update_binding_texts()
	_update_reset_texts()
	if _preview != null:
		_preview.queue_redraw()


func _update_reset_texts() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	var total: int = save_node.total_stars() if save_node != null else 0
	_confirm_label.text = "Reset all progress? This erases every star and best score (%s so far) and locks all levels after level 1 again. Your settings are kept. This cannot be undone." % _stars_text(total)
	_reset_button.accessibility_name = "Reset progress"
	_reset_button.accessibility_description = "Erases all stars and best scores, %s so far. Asks for confirmation first." % _stars_text(total)


## Fonts, colours and sizes for the current settings.
func _apply_settings() -> void:
	Shell.style_tree(self)
	var value_width: float = 58.0 * Shell.font_scale()
	for label: Label in [_font_value, _sfx_value, _music_value]:
		label.custom_minimum_size = Vector2(value_width, 0.0)
	var wrap: bool = Shell.font_scale() > BINDING_WRAP_SCALE
	for entry: BindingRow in _binding_rows:
		entry.grid.columns = 2 if wrap else 4
	var popup: PopupMenu = _color_blind.get_popup()
	popup.add_theme_font_size_override(&"font_size", Shell.font_px(18))
	popup.add_theme_constant_override(&"v_separation", 14)
	var timer_popup: PopupMenu = _auto_pulse_timer.get_popup()
	timer_popup.add_theme_font_size_override(&"font_size", Shell.font_px(18))
	timer_popup.add_theme_constant_override(&"v_separation", 14)
	var count: int = GameTypes.PARTICLE_COLORS.size()
	_preview.custom_minimum_size = Vector2(PREVIEW_CELL * float(count), PREVIEW_CELL)
	_preview.queue_redraw()


## The four particle types in the current colours, so a colour-blind mode can
## be judged without starting a level.
func _draw_preview() -> void:
	var hc: bool = Shell.is_high_contrast()
	var count: int = GameTypes.PARTICLE_COLORS.size()
	var cell: float = _preview.size.x / float(maxi(count, 1))
	var radius: float = minf(cell, _preview.size.y) * 0.36
	for type: int in count:
		var center: Vector2 = Vector2(cell * (float(type) + 0.5), _preview.size.y * 0.5)
		var fill: Color = Shell.particle_color(type)
		var outline: Color = Color.WHITE if hc else fill.lightened(0.45)
		Shell.draw_particle(_preview, type, center, radius, fill, outline, 2.0 if hc else 1.5)


## Up/Down walk through Back and the visible settings. The two confirmation
## buttons sit side by side below the Reset button.
func _link_focus() -> void:
	var order: Array[Control] = [_back_button]
	for control: Control in _controls:
		if control.is_visible_in_tree():
			order.append(control)
	Shell.link_column(order, true)
	# A controls row: Left/Right along its buttons; Up/Down leave the row the
	# way its Change button does.
	for entry: BindingRow in _binding_rows:
		var buttons: Array[Control] = [entry.change, entry.add, entry.clear, entry.reset]
		var above: Node = entry.change.get_node_or_null(entry.change.focus_neighbor_top)
		var below: Node = entry.change.get_node_or_null(entry.change.focus_neighbor_bottom)
		Shell.link_row(buttons, false)
		for button: Control in [entry.add, entry.clear, entry.reset]:
			if above != null:
				button.focus_neighbor_top = button.get_path_to(above)
			if below != null:
				button.focus_neighbor_bottom = button.get_path_to(below)
	if not is_reset_confirmation_open():
		return
	_reset_button.focus_neighbor_bottom = _reset_button.get_path_to(_cancel_button)
	_back_button.focus_neighbor_top = _back_button.get_path_to(_cancel_button)
	for button: Button in [_cancel_button, _confirm_button]:
		button.focus_neighbor_top = button.get_path_to(_reset_button)
		button.focus_neighbor_bottom = button.get_path_to(_back_button)
	_cancel_button.focus_neighbor_left = _cancel_button.get_path_to(_confirm_button)
	_cancel_button.focus_neighbor_right = _cancel_button.get_path_to(_confirm_button)
	_confirm_button.focus_neighbor_left = _confirm_button.get_path_to(_cancel_button)
	_confirm_button.focus_neighbor_right = _confirm_button.get_path_to(_cancel_button)


func _set_row_active(row: PanelContainer, active: bool) -> void:
	row.set_meta(Shell.META_ACTIVE, active)
	Shell.restyle(row)


## Shows `text` on the status line and announces it.
func _report(text: String) -> void:
	_status_label.text = text
	Shell.announce(text)


func _announcer() -> Shell.SrAnnouncer:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(ANNOUNCER_GROUP) as Shell.SrAnnouncer


func _back_description() -> String:
	match return_to:
		Shell.SCREEN_TITLE:
			return "Returns to the title screen."
		Shell.SCREEN_LEVEL_SELECT:
			return "Returns to the level select."
		Shell.SCREEN_GAME:
			return "Returns to the level."
	return "Returns to the previous screen."


func _auto_pulse_timer_label() -> String:
	var index: int = _auto_pulse_timer.selected
	if index < 0 or index >= WaveClock.TIMER_MODES.size():
		return str(WaveClock.TIMER_LABELS[WaveClock.TIMER_STANDARD])
	return str(WaveClock.TIMER_LABELS.get(WaveClock.TIMER_MODES[index], "Standard"))


func _color_blind_label() -> String:
	var index: int = _color_blind.selected
	if index < 0 or index >= Shell.SettingsScript.COLOR_BLIND_MODES.size():
		return "Off"
	var mode: StringName = Shell.SettingsScript.COLOR_BLIND_MODES[index]
	return str(COLOR_BLIND_LABELS.get(mode, String(mode).capitalize()))


# ----------------------------------------------------------------------------
# Controls (key bindings)
# ----------------------------------------------------------------------------

## One row of the Controls section.
class BindingRow:
	extends RefCounted
	var action: StringName = &""
	var row: PanelContainer = null
	var keys_label: Label = null
	var caps: RichTextLabel = null
	var grid: GridContainer = null
	var change: Button = null
	var add: Button = null
	var clear: Button = null
	var reset: Button = null


## The bindings this screen shows and edits (the player's).
func _bindings() -> KeyBindings:
	return KeyBindings.active()


## The hint at the bottom of the screen, with the keys as they are bound now.
func key_hint_text() -> String:
	var bindings: KeyBindings = _bindings()
	return "%s move between settings. %s change a slider or move along a row. %s toggles or opens. %s goes back." % [
		bindings.pair_text(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN),
		bindings.pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT),
		bindings.describe(KeyBindings.ACCEPT),
		bindings.describe(KeyBindings.BACK),
	]


## key_hint_text() with every key as a keycap token (Keycap.cap_token());
## Keycap.plain_text() of it is key_hint_text().
func key_hint_caps_text() -> String:
	var bindings: KeyBindings = _bindings()
	return "%s move between settings. %s change a slider or move along a row. %s toggles or opens. %s goes back." % [
		_pair_caps(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN),
		_pair_caps(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT),
		KeyBindings.join_labels(_capped(bindings.labels_for(KeyBindings.ACCEPT))),
		KeyBindings.join_labels(_capped(bindings.labels_for(KeyBindings.BACK))),
	]


## KeyBindings.pair_text() with every key as a keycap token.
func _pair_caps(first: StringName, second: StringName) -> String:
	var fixed: PackedStringArray = PackedStringArray()
	for action: StringName in [first, second]:
		for key: Key in KeyBindings.fixed_keys(action):
			if not KeyBindings.UNLISTED_KEYS.has(key):
				fixed.append(Keycap.cap_token(KeyBindings.display_label(key)))
				break
	var custom: PackedStringArray = _capped(_bindings().custom_labels([first, second]))
	var text: String = KeyBindings.join_labels(fixed, "and")
	if custom.is_empty():
		return text
	if text.is_empty():
		return KeyBindings.join_labels(custom, "and")
	return "%s (or %s)" % [text, KeyBindings.join_labels(custom, "and")]


static func _capped(labels: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for text: String in labels:
		out.append(Keycap.cap_token(text))
	return out


## True while the screen waits for the key of a Change or Add.
func is_capturing_key() -> bool:
	return _capture_action != &""


## The action the screen is waiting for a key for (&"" = none).
func capture_action() -> StringName:
	return _capture_action


## Ends a key capture without changing anything. `announce_it` says so on the
## status line and to the screen reader.
func cancel_key_capture(announce_it: bool = true) -> void:
	if not is_capturing_key():
		return
	var action: StringName = _capture_action
	_end_capture()
	if announce_it:
		var keys: String = _bindings().describe(action)
		if keys.is_empty():
			_report("Cancelled. %s still has no key." % KeyBindings.action_name(action))
		else:
			_report("Cancelled. %s is still %s." % [KeyBindings.action_name(action), keys])


func _end_capture() -> void:
	_capture_action = &""
	_capture_adding = false
	_capture_button = null
	_update_binding_texts()


## What a row shows under the action name: "Up arrow (always) or W", "R",
## "No key".
func _keys_summary(action: StringName) -> String:
	var bindings: KeyBindings = _bindings()
	var parts: PackedStringArray = PackedStringArray()
	var fixed: String = bindings.describe_fixed(action)
	if not fixed.is_empty():
		parts.append("%s (always)" % fixed)
	for key: Key in bindings.custom_keys(action):
		parts.append(KeyBindings.display_label(key))
	if parts.is_empty():
		return "No key"
	return KeyBindings.join_labels(parts)


## _keys_summary() with every key as a keycap token (Keycap.cap_token()).
func _keys_caps(action: StringName) -> String:
	var bindings: KeyBindings = _bindings()
	var parts: PackedStringArray = PackedStringArray()
	var fixed: PackedStringArray = PackedStringArray()
	for key: Key in KeyBindings.fixed_keys(action):
		if not KeyBindings.UNLISTED_KEYS.has(key):
			fixed.append(Keycap.cap_token(KeyBindings.display_label(key)))
	if not fixed.is_empty():
		parts.append("%s (always)" % KeyBindings.join_labels(fixed))
	for key: Key in bindings.custom_keys(action):
		parts.append(Keycap.cap_token(KeyBindings.display_label(key)))
	if parts.is_empty():
		return "No key"
	return KeyBindings.join_labels(parts)


## Key names, spoken names and descriptions of every controls row, and the
## key hint at the bottom.
func _update_binding_texts() -> void:
	var bindings: KeyBindings = _bindings()
	for entry: BindingRow in _binding_rows:
		var action: StringName = entry.action
		var action_name: String = KeyBindings.action_name(action)
		var summary: String = _keys_summary(action)
		var capturing: bool = _capture_action == action
		entry.keys_label.text = "Press a key now. Escape cancels." if capturing else summary
		entry.keys_label.set_meta(Shell.META_COLOR, &"accent" if capturing else &"muted")
		Shell.restyle(entry.keys_label)
		var caps_text: String = "Press a key now. %s cancels." % Keycap.cap_token(KeyBindings.display_label(KEY_ESCAPE)) if capturing else _keys_caps(action)
		Keycap.fill_rich_text(entry.caps, caps_text, 15, Shell.color(&"accent" if capturing else &"muted"))

		var fixed: String = bindings.describe_fixed(action)
		var keeps: String = (" %s always works." % fixed) if not fixed.is_empty() else ""
		var defaults: PackedStringArray = PackedStringArray()
		for key: Key in KeyBindings.default_keys(action):
			defaults.append(KeyBindings.display_label(key))
		var default_text: String = KeyBindings.join_labels(defaults)

		entry.change.accessibility_name = "%s: %s. Change key" % [action_name, summary]
		entry.change.accessibility_description = "Press %s, then press the new key. It replaces the keys you set.%s Escape cancels. %s reaches Add, Clear and Reset." % [
			bindings.describe(KeyBindings.ACCEPT), keeps, bindings.describe(KeyBindings.MOVE_RIGHT)]
		entry.add.accessibility_name = "Add a key for %s" % action_name
		entry.add.accessibility_description = "Press it, then press the extra key. Up to %d keys of your own. Escape cancels." % KeyBindings.MAX_KEYS
		entry.clear.accessibility_name = "Clear the keys of %s" % action_name
		entry.clear.accessibility_description = "Removes the keys you set.%s" % keeps
		entry.reset.accessibility_name = "Reset %s" % action_name
		entry.reset.accessibility_description = ("Back to the default: %s." % default_text) if not default_text.is_empty() else "Back to the default: no key of your own."
		for button: Button in [entry.change, entry.add, entry.clear, entry.reset]:
			button.tooltip_text = button.accessibility_description
	if _key_hint != null:
		_key_hint.text = key_hint_text()
	if _key_hint_caps != null:
		Keycap.fill_rich_text(_key_hint_caps, key_hint_caps_text(), 14, Shell.color(&"muted"))
	if _reset_keys_button != null:
		_reset_keys_button.text = "Press again to reset" if _reset_keys_armed else "Reset all controls"
		_reset_keys_button.accessibility_name = "Reset all controls"
		_reset_keys_button.accessibility_description = "Press again to put every key back to its default." if _reset_keys_armed else "Puts every key back to its default. Press twice to confirm."


func _on_bindings_changed(_action: StringName) -> void:
	_update_texts()


## Change (`adding` false) or Add (`adding` true) was pressed: wait for a key.
## Pressing the same button again cancels.
func _on_capture_pressed(entry: BindingRow, adding: bool) -> void:
	var button: Button = entry.add if adding else entry.change
	if is_capturing_key():
		var same: bool = _capture_button == button
		cancel_key_capture(same)
		if same:
			return
	var action_name: String = KeyBindings.action_name(entry.action)
	if adding and _bindings().custom_keys(entry.action).size() >= KeyBindings.MAX_KEYS:
		_report("%s already has %d keys. Change or clear them first." % [action_name, KeyBindings.MAX_KEYS])
		return
	# The capture belongs to its button: it ends when the button loses focus,
	# so the button has to have it (a press from code does not move focus).
	if not button.has_focus():
		Shell.focus_silently(button)
	_capture_action = entry.action
	_capture_adding = adding
	_capture_button = button
	_update_binding_texts()
	if adding:
		_report("Press a key to add for %s. Escape cancels." % action_name)
	else:
		_report("Press a key for %s. Escape cancels." % action_name)


## A key arrived during a capture. An accepted key ends the capture; a
## refused one (reserved, used by another action) keeps it open.
func _capture_key(code: Key) -> void:
	var bindings: KeyBindings = _bindings()
	var action: StringName = _capture_action
	var adding: bool = _capture_adding
	var verdict: KeyBindings.Result = bindings.check(action, code, adding)
	if not verdict.ok:
		_report("%s Press another key, or Escape to cancel." % verdict.message)
		return
	# End the capture first: the change refreshes the rows through `changed`.
	_end_capture()
	var result: KeyBindings.Result = bindings.add_key(action, code) if adding else bindings.rebind(action, code)
	Shell.notify_pressed()
	_report(result.message)


func _on_capture_focus_lost(button: Button) -> void:
	if is_capturing_key() and _capture_button == button:
		cancel_key_capture()


func _on_clear_pressed(entry: BindingRow) -> void:
	cancel_key_capture(false)
	_report(_bindings().clear(entry.action).message)


func _on_reset_action_pressed(entry: BindingRow) -> void:
	cancel_key_capture(false)
	_report(_bindings().reset_action(entry.action).message)


## "Reset all controls": the first press asks, the second one resets.
func _on_reset_keys_pressed() -> void:
	cancel_key_capture(false)
	var bindings: KeyBindings = _bindings()
	if bindings.is_all_default():
		_reset_keys_armed = false
		_update_binding_texts()
		_report("All controls already use their default keys.")
		return
	if not _reset_keys_armed:
		_reset_keys_armed = true
		_update_binding_texts()
		_report("Reset every key to its default? Press again to confirm, or move away to keep your keys.")
		return
	_reset_keys_armed = false
	bindings.reset_all()
	_update_binding_texts()
	_report("All controls are back to their default keys.")


func _disarm_reset_keys() -> void:
	if _reset_keys_armed:
		_reset_keys_armed = false
		_update_binding_texts()


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value)


static func _spoken_percent(value: float) -> String:
	return "%d percent" % roundi(value)


static func _on_off(on: bool) -> String:
	return "on" if on else "off"


static func _stars_text(stars: int) -> String:
	return "1 star" if stars == 1 else "%d stars" % stars


# ----------------------------------------------------------------------------
# Controls -> state
# ----------------------------------------------------------------------------

func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_sync()
	_apply_settings()


func _on_high_contrast_toggled(on: bool) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_high_contrast(on)
	_sync()
	_report("High contrast %s." % _on_off(on))


func _on_reduced_motion_toggled(on: bool) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_reduced_motion(on)
	_sync()
	_report("Reduced motion %s." % _on_off(on))


func _on_color_blind_selected(index: int) -> void:
	var modes: Array[StringName] = Shell.SettingsScript.COLOR_BLIND_MODES
	if index < 0 or index >= modes.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_color_blind_mode(modes[index])
	_sync()
	_report("Colour-blind mode: %s." % _color_blind_label())


func _on_auto_pulse_timer_selected(index: int) -> void:
	if index < 0 or index >= WaveClock.TIMER_MODES.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_auto_pulse_timer(WaveClock.TIMER_MODES[index])
	_sync()
	_report("Auto-pulse timer: %s." % _auto_pulse_timer_label())


func _on_sr_toggled(on: bool) -> void:
	# Say "off" while announcements still work, and "on" once they do.
	if not on:
		Shell.announce("Screen-reader announcements off.")
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_sr_announcements(on)
	_sync()
	_status_label.text = "Screen-reader announcements %s." % _on_off(on)
	if on:
		Shell.announce(_status_label.text)


func _on_toast_toggled(on: bool) -> void:
	var announcer: Shell.SrAnnouncer = _announcer()
	if announcer != null:
		announcer.set_toast_enabled(on)
	_sync()
	_report("Announcements are shown as text on screen." if on else "Announcements are no longer shown as text.")


func _on_font_scale_changed(value: float) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_font_scale(value)
	_sync()
	_slider_feedback("Font scale %s." % _spoken_percent(_font_slider.value * 100.0))


func _on_mute_toggled(on: bool) -> void:
	Shell.set_muted(on)
	_store_audio(Shell.AUDIO_KEY_MUTED, on)
	_sync()
	_report("Sound muted." if on else "Sound on.")


func _on_sfx_changed(value: float) -> void:
	var linear: float = clampf(value / 100.0, 0.0, 1.0)
	Shell.set_volume(&"sfx", linear)
	_store_audio(Shell.AUDIO_KEY_SFX, linear)
	_update_texts()
	_slider_feedback("Sound effects volume %s." % _spoken_percent(value))


func _on_music_changed(value: float) -> void:
	var linear: float = clampf(value / 100.0, 0.0, 1.0)
	Shell.set_volume(&"music", linear)
	_store_audio(Shell.AUDIO_KEY_MUSIC, linear)
	_update_texts()
	_slider_feedback("Music volume %s." % _spoken_percent(value))


func _store_audio(key: String, value: Variant) -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.set_value(Shell.AUDIO_SECTION, key, value)


## A slider changed. While it is dragged only the status line follows; the
## announcement and the click come once, when the drag ends. A keyboard step
## gets both at once.
func _slider_feedback(text: String) -> void:
	_status_label.text = text
	if _dragging:
		return
	Shell.notify_pressed()
	Shell.announce(text)


func _on_drag_started() -> void:
	_dragging = true


func _on_drag_ended(changed: bool, _slider: HSlider) -> void:
	_dragging = false
	if changed and not _status_label.text.is_empty():
		Shell.announce(_status_label.text)


func _on_reset_pressed() -> void:
	if is_reset_confirmation_open():
		Shell.focus_silently(_cancel_button)
		return
	_update_reset_texts()
	_confirm_panel.visible = true
	_link_focus()
	Shell.focus_silently(_cancel_button)
	_status_label.text = ""
	Shell.announce("%s Cancel is selected. Press %s for Yes, reset progress." % [_confirm_label.text, _bindings().describe(KeyBindings.MOVE_RIGHT)])
	# The question appears below the button: bring it into view.
	get_tree().create_timer(0.05).timeout.connect(_reveal_confirmation)


func _reveal_confirmation() -> void:
	if is_reset_confirmation_open() and _scroll != null:
		_scroll.ensure_control_visible(_confirm_panel)


func _on_reset_cancelled() -> void:
	_close_confirmation("Reset cancelled. Your progress is unchanged.")


func _on_reset_confirmed() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.reset_progress()
		save_node.flush()
	_close_confirmation("Progress reset. All stars and best scores were erased.")


func _close_confirmation(message: String) -> void:
	_confirm_panel.visible = false
	_link_focus()
	Shell.focus_silently(_reset_button)
	_report(message)
