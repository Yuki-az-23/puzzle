extends BoxContainer
## The language picker (spec 15.22): one flag per language, drawn in code
## (LanguageFlags; never an emoji).
##
##     const LanguagePicker := preload("res://src/ui/language_picker.gd")
##     var picker: LanguagePicker = LanguagePicker.new()
##     picker.compact = true          # the HUD: one button that opens the row
##     add_child(picker)
##
## Two forms:
##   row      (compact = false) six flag buttons side by side, the active
##            language marked; with `vertical = true` (BoxContainer's own
##            property) a column instead: the title screen's right edge.
##   compact  (compact = true; the game HUD) one flag button showing the
##            active language with a small chevron; pressing it opens a popup
##            with the same six flags, focus on the active one. Escape or a
##            click outside closes it without a change.
##
## Choosing a flag calls SettingsManager.set_language(code) and emits
## language_chosen(code). Main hears the setting and reopens the screen in
## the new language (main.gd, "Language"); the picker itself changes nothing
## else. Without the autoload (a --script test) only the signal is emitted.
##
## Accessibility: each flag button is a real Button of at least 44 x 44
## (ThemePalette.MIN_TOUCH_TARGET), reached with Tab and the arrow keys,
## pressed with Confirm. Its tooltip is the language's own name
## ("Nederlands", "עברית"), so a speaker of that language finds it whatever
## language is active; its accessible name says what the control is for as
## well ("Language: Nederlands", the word "Language" in the active
## language), so a screen reader that lands on a flag never hears a bare
## language name; the description says whether it is the active language.
## The picker itself is named "Language". Left / Right follow the screen:
## right to left (Hebrew) the row is mirrored, so Right moves to the flag
## drawn on the right, the one before in I18n.LANGUAGES order. The active flag is never marked by colour alone: it has a
## thicker text.primary rim and a lit LED bar under it (UiStyle.draw_led).

## A flag was chosen (also when it is the active language already).
signal language_chosen(code: StringName)

const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const I18n := preload("res://src/systems/i18n.gd")
const LanguageFlags := preload("res://src/ui/language_flags.gd")

## Flag picture size before the font scale (3:2).
const FLAG_BASE: Vector2 = Vector2(30.0, 20.0)


## One flag: a flat Button that draws the flag, its rim, the active mark and
## the focus ring.
class FlagButton:
	extends Button

	const UiStyleRef := preload("res://src/ui/ui_style.gd")
	const LanguageFlagsRef := preload("res://src/ui/language_flags.gd")
	const ThemePaletteRef := preload("res://src/ui/theme_palette.gd")

	var code: StringName = &"en"
	## The active language: thicker rim and the LED bar.
	var active: bool = false
	## Draw a "opens a list" chevron right of the flag (the compact button).
	var chevron: bool = false
	var flag_size: Vector2 = Vector2(30.0, 20.0)

	func _init() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
			add_theme_stylebox_override(style, empty)
		for sig: Signal in [focus_entered, focus_exited, mouse_entered, mouse_exited]:
			sig.connect(queue_redraw)

	func flag_rect() -> Rect2:
		var extra: float = flag_size.y * 0.7 if chevron else 0.0
		var origin: Vector2 = (size - Vector2(flag_size.x + extra, flag_size.y)) * 0.5
		origin.y -= flag_size.y * 0.12  # room for the LED bar underneath
		return Rect2(origin.round(), flag_size.round())

	func _draw() -> void:
		var ci: RID = get_canvas_item()
		if is_hovered() and not has_focus():
			UiStyleRef.box(UiStyleRef.color(&"surface.hover"), Color(0, 0, 0, 0), 0, UiStyleRef.CUT_S, 0.0, 0.0).draw(
				ci, Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)))
		var rect: Rect2 = flag_rect()
		LanguageFlagsRef.draw_flag(self, code, rect)
		# Rim: shows the edge of a white flag on any background.
		var rim_width: float = 3.0 if active else 1.0
		var rim: Color = UiStyleRef.color(&"text.primary") if active else UiStyleRef.color(&"line.control")
		draw_rect(rect.grow(rim_width * 0.5), rim, false, rim_width)
		if active and not chevron:
			var bar: Rect2 = Rect2(rect.position.x + rect.size.x * 0.2, rect.end.y + 4.0, rect.size.x * 0.6, maxf(3.0, rect.size.y * 0.16))
			UiStyleRef.box(UiStyleRef.color(&"signal"), UiStyleRef.color(&"text.primary"),
				1 if not UiStyleRef.high_contrast() else 2, 2.0, 0.0, 0.0).draw(ci, bar)
		if chevron:
			var tip: Vector2 = Vector2(rect.end.x + flag_size.y * 0.42, rect.get_center().y + flag_size.y * 0.12)
			ThemePaletteRef.draw_arrow_head(self, tip, Vector2.DOWN, flag_size.y * 0.32, flag_size.y * 0.36,
				UiStyleRef.color(&"text.secondary"))
		if has_focus():
			UiStyleRef.focus_box(UiStyleRef.CUT_S).draw(ci, Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)))


## One button that opens the popup (HUD) instead of the row of six.
var compact: bool = false:
	set(value):
		compact = value
		if is_node_ready():
			_rebuild()

var _buttons: Array[FlagButton] = []
var _opener: FlagButton = null
var _popup: PopupPanel = null
var _popup_row: HBoxContainer = null


func _init() -> void:
	name = "LanguagePicker"
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 2)


func _ready() -> void:
	accessibility_name = I18n.t("Language")
	_rebuild()
	ThemePalette.connect_changed(_on_setting_changed)


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


## The flag buttons of the row form (the popup's while it is built), in
## I18n.LANGUAGES order. Empty in the compact form while the popup is closed.
func flag_buttons() -> Array[FlagButton]:
	return _buttons


## The compact form's button (null in the row form).
func opener() -> FlagButton:
	return _opener


## The control to focus first: the active flag of the row, or the opener.
func focus_target() -> Control:
	if _opener != null:
		return _opener
	for button: FlagButton in _buttons:
		if button.active:
			return button
	return _buttons[0] if not _buttons.is_empty() else null


func popup_open() -> bool:
	return _popup != null and _popup.visible


## Chooses `code` as if its flag was pressed (tests, keyboard shortcuts).
func choose(code: StringName) -> void:
	if not I18n.is_language(code):
		return
	if popup_open():
		_popup.hide()
	var settings: Node = ThemePalette.settings()
	if settings != null and settings.has_method(&"set_language"):
		settings.call(&"set_language", code)
	language_chosen.emit(code)


## Opens the compact form's popup (focus on the active flag).
func open_popup() -> void:
	if _opener == null:
		return
	if _popup == null:
		_popup = PopupPanel.new()
		_popup.name = "LanguagePopup"
		_popup.add_theme_stylebox_override(&"panel", UiStyle.panel_box())
		_popup_row = HBoxContainer.new()
		_popup_row.name = "Flags"
		_popup_row.add_theme_constant_override(&"separation", 2)
		_popup.add_child(_popup_row)
		_popup.popup_hide.connect(_on_popup_hidden)
		add_child(_popup)
	_fill(_popup_row, false)
	var window_rect: Rect2 = _opener.get_global_rect()
	_popup.reset_size()
	var wanted: Vector2 = _popup.get_contents_minimum_size()
	var view: Vector2 = get_viewport_rect().size
	var x: float = clampf(window_rect.end.x - wanted.x, 0.0, maxf(0.0, view.x - wanted.x))
	var y: float = window_rect.end.y + 4.0
	if y + wanted.y > view.y:
		y = maxf(0.0, window_rect.position.y - wanted.y - 4.0)
	_popup.popup(Rect2i(Vector2i(int(x), int(y)), Vector2i(wanted.ceil())))
	var target: Control = focus_target_in_popup()
	if target != null:
		target.grab_focus.call_deferred()


func focus_target_in_popup() -> Control:
	for button: FlagButton in _buttons:
		if button.active:
			return button
	return _buttons[0] if not _buttons.is_empty() else null


func _rebuild() -> void:
	for child: Node in get_children():
		if child != _popup:
			remove_child(child)
			child.queue_free()
	_buttons.clear()
	_opener = null
	if compact:
		_opener = _make_button(I18n.language(), true)
		_opener.name = "LanguageButton"
		_opener.accessibility_name = I18n.t("Language")
		_opener.accessibility_description = "%s. %s" % [I18n.native_name(I18n.language()), I18n.t("Opens the list of languages.")]
		_opener.tooltip_text = I18n.t("Language: %s") % I18n.native_name(I18n.language())
		_opener.pressed.connect(open_popup)
		add_child(_opener)
	else:
		_fill(self, true)
	_size_buttons()


func _fill(row: BoxContainer, own_row: bool) -> void:
	if not own_row:
		for child: Node in row.get_children():
			row.remove_child(child)
			child.queue_free()
	_buttons.clear()
	for code: StringName in I18n.LANGUAGES:
		var button: FlagButton = _make_button(code, false)
		button.name = "Flag_%s" % code
		button.active = code == I18n.language()
		button.accessibility_name = I18n.t("Language: %s") % I18n.native_name(code)
		button.accessibility_description = I18n.t("Active language.") if button.active else I18n.t("Switches the game to this language.")
		button.tooltip_text = I18n.native_name(code)
		button.pressed.connect(choose.bind(code))
		row.add_child(button)
		_buttons.append(button)
	# The arrows along the row (Left / Right) or the column (Up / Down) walk
	# it and wrap; Tab leaves it. A mirrored row (right to left) runs the
	# other way on screen, so Left and Right swap.
	var along_column: bool = own_row and vertical
	var mirrored: bool = not along_column and row.is_layout_rtl()
	for i: int in _buttons.size():
		var here: FlagButton = _buttons[i]
		var before: NodePath = here.get_path_to(_buttons[(i - 1 + _buttons.size()) % _buttons.size()])
		var after: NodePath = here.get_path_to(_buttons[(i + 1) % _buttons.size()])
		if along_column:
			here.focus_neighbor_top = before
			here.focus_neighbor_bottom = after
		else:
			here.focus_neighbor_left = after if mirrored else before
			here.focus_neighbor_right = before if mirrored else after
	_size_buttons()


func _make_button(code: StringName, as_opener: bool) -> FlagButton:
	var button: FlagButton = FlagButton.new()
	button.code = code
	button.chevron = as_opener
	button.active = as_opener
	return button


func _size_buttons() -> void:
	var scale: float = clampf(UiStyle.font_scale(), 1.0, 1.5)
	var flag: Vector2 = (FLAG_BASE * scale).round()
	var target: float = ThemePalette.MIN_TOUCH_TARGET
	for button: FlagButton in _buttons + ([_opener] if _opener != null else []):
		button.flag_size = flag
		var width: float = flag.x + 14.0 + (flag.y * 0.7 if button.chevron else 0.0)
		button.custom_minimum_size = Vector2(maxf(target, width), maxf(target, flag.y + 20.0))
		button.queue_redraw()


func _on_popup_hidden() -> void:
	_buttons.clear()
	if _opener != null and is_instance_valid(_opener) and _opener.is_inside_tree():
		_opener.grab_focus()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_size_buttons()
	for button: FlagButton in _buttons:
		button.queue_redraw()
	if _opener != null:
		_opener.queue_redraw()
