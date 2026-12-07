extends BoxContainer
## The language picker (spec 15.22): one flag per language, drawn in code
## (LanguageFlags; never an emoji).
##
##     const LanguagePicker := preload("res://src/ui/language_picker.gd")
##     var picker: LanguagePicker = LanguagePicker.new()
##     picker.compact = true          # the HUD: one button that opens the row
##     add_child(picker)
##
## Three forms:
##   row         (the default; the Settings Language row) seven flag buttons
##               side by side, the active language marked; with
##               `vertical = true` (BoxContainer's own property) a column.
##               WRAPPED (spec 15.25; the Settings row upright): with
##               max_row_width set and too small for the seven at 44 px,
##               the flags sit in lines of equal length ("Line_0",
##               "Line_1": four and three), each as wide as the room
##               allows; flag_lines() gives them top to bottom and
##               lines_changed says when they changed (the buttons moved to
##               other parents, so every focus path to or from them must be
##               set again). Left / Right move along a line and stop at its
##               ends, Up / Down between the lines (the flag at the same
##               place in the line, the last one when that line is
##               shorter); the owner links the first line's Up and the last
##               line's Down. Wider, it is one row again.
##   compact     (compact = true; the game HUD) one flag button showing the
##               active language with a small chevron; pressing it opens a
##               popup with the same seven flags, focus on the active one.
##               The button is a black-glass pill (FlagButton.glass, Dark
##               Stage Phase 2: UiStyle.pill_box()) as tall as the button
##               (FlagButton.full_pill: 44 px, like the round Settings
##               button beside it), the flag in a thin edge_token rim, its
##               focus ring shown for keyboard focus only.
##               Escape or a click outside closes it without a change.
##               The popup opens under the button, or above it when there
##               is no room below; it is never wider than the window - 32
##               (spec 15.25, a phone held upright): when the seven flags in a
##               row would be, they sit in two rows of four and three (Up / Down
##               move between the rows).
##   collapsible (collapsible = true; the title screen's bar at the bottom)
##               the row, folded to one "LanguageToggle" button (the active
##               flag with an upward open mark) while collapsed. The toggle
##               opens the row in place (open_row(), focus on the active
##               flag); a pick, the active flag or collapse() folds it back
##               (focus on the toggle). The seven flags and the toggle always
##               exist and only change visibility, so nothing is freed in
##               its own `pressed` and set_blocked() survives a fold.
##               flag_buttons() is empty while it is folded. Opening fades
##               the flags in over UiStyle.MOTION_FAST (not under reduced
##               motion or high contrast); folding is immediate.
##               GLASS (Dark Stage Phase 3, entry menu plan T3a): the toggle
##               is a black-glass pill (FlagButton.glass, as the HUD's
##               opener); the open row is one glass pill, "FlagBar" (a
##               PanelContainer with a GlassPillBox padded by BAR_PAD,
##               holding the HBoxContainer "Flags"), and its flags are bar
##               items (FlagButton.bar_item): no box of their own, a faint
##               glass light on hover, the active one ringed in light.solus
##               (ring_rect(), RING_WIDTH, RING_RADIUS) with a light.solus
##               LED bar under the flag (a shape, not colour alone), the
##               focus ring inside the button for keyboard focus only.
##               bar_width() is the open bar's width; every flag and its
##               ring stay inside the bar's round ends.
##               NAMED (the entry menu mock): with toggle_name set (the
##               title, when its footer has room) the folded toggle shows
##               the flag, the language's own name (I18n.native_name(),
##               stage.ink, never translated) and a thin upward caret
##               (stage.muted) in its glass pill; toggle_width() measures
##               it with and without the name. The title's pills, flag rims
##               and open bar use the neutral UiStyle.PILL_EDGE_STAGE edge.
##               UPRIGHT (spec 15.25): the title sets max_row_width to the
##               window's width, and the flags grow less with the font scale
##               so the seven fit in one row (never below 44 px).
##               FIRST SHOW: start_first_show() opens it once per launch (a
##               static flag) for FIRST_SHOW_SECONDS and folds it after
##               that; the countdown waits while any of its buttons has the
##               focus or the pointer (a collapse never takes the focus from
##               a keyboard or screen-reader player). _process() drives it
##               through step(delta); tests call set_process(false) and
##               step() (and reset_first_show() first). A manual open has no
##               countdown.
##
## Choosing a flag calls SettingsManager.set_language(code) and emits
## language_chosen(code). Main hears the setting and reopens the screen in
## the new language (main.gd, "Language"); the picker itself changes nothing
## else. Without the autoload (a --script test) only the signal is emitted.
##
## The row form (Settings) and the compact form's popup keep the Synth
## Console look below until the rest of Phase 3.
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
## The collapsible form opened (true) or folded (false).
signal open_changed(open: bool)
## The row form wrapped into lines, changed its lines or became one row
## again: the flag buttons have new parents (see WRAPPED in the header).
signal lines_changed

const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const I18n := preload("res://src/systems/i18n.gd")
const LanguageFlags := preload("res://src/ui/language_flags.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")

## Flag picture size before the font scale (3:2).
const FLAG_BASE: Vector2 = Vector2(30.0, 20.0)
## How long the collapsible form stays open on its first show.
const FIRST_SHOW_SECONDS: float = 4.0
## The collapsible form's open bar: the glass pill's padding round the
## flags, and the gap between two flags.
const BAR_PAD: float = 6.0
const BAR_GAP: int = 2

## The collapsible form has had its first show in this launch.
static var _first_show_done: bool = false


## One flag: a flat Button that draws the flag, its rim, the active mark and
## the focus ring.
class FlagButton:
	extends Button

	const UiStyleRef := preload("res://src/ui/ui_style.gd")
	const LanguageFlagsRef := preload("res://src/ui/language_flags.gd")
	const ThemePaletteRef := preload("res://src/ui/theme_palette.gd")
	const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")

	## The glass pill's inset from the button's top and bottom and from its
	## sides (none of either when full_pill), the reach past the flag that
	## glass_width() keeps room for (a glass flag's rim, glass_rim_reach(),
	## reaches less), and the room kept between that reach and the pill's
	## outline (glass_width()).
	const GLASS_INSET: float = 4.0
	const GLASS_SIDE: float = 2.0
	const GLASS_RIM: float = 2.0
	const GLASS_ROOM: float = 2.0
	## A bar item's active ring (GLASS in the picker's header): its width,
	## its corners' radius (both at its centre line) and its inset from the
	## button's edge to the ring's outer side.
	const RING_WIDTH: float = 2.0
	const RING_RADIUS: float = 12.0
	const RING_INSET: float = 1.0
	## A named toggle (NAMED in the picker's header): the pill's padding
	## before the flag and after the caret, the gaps round the name, and the
	## name's size before the font scale (the mock's 10 / 14 / 8 / 13).
	const NAME_PAD_START: float = 10.0
	const NAME_PAD_END: float = 14.0
	const NAME_GAP: float = 8.0
	const NAME_TEXT_PX: int = 13

	var code: StringName = &"en"
	## The active language: thicker rim and the LED bar.
	var active: bool = false
	## Draw a "opens a list" chevron right of the flag (the compact button).
	var chevron: bool = false
	## Where the chevron points (down: a popup below; up: the title's bar).
	var chevron_dir: Vector2 = Vector2.DOWN
	var flag_size: Vector2 = Vector2(30.0, 20.0)
	## The black-glass pill look (Dark Stage Phase 2; the HUD's compact
	## opener): a UiStyle.pill_box() behind the flag, and the focus ring only
	## for visible (keyboard) focus, so a tap leaves no ring.
	var glass: bool = false:
		set(value):
			glass = value
			queue_redraw()
	## The glass pill is the whole button (the HUD's opener: as tall as the
	## round 44 px Settings button beside it), not inset by GLASS_INSET.
	var full_pill: bool = false:
		set(value):
			full_pill = value
			queue_redraw()
	## A flag on the collapsible form's glass bar (GLASS in the picker's
	## header): no box of its own, the light.solus ring and LED when active.
	var bar_item: bool = false:
		set(value):
			bar_item = value
			queue_redraw()
	## The language's own name drawn right of the flag, before a thin caret
	## (the title's toggle, NAMED in the picker's header); "" for none.
	var label: String = "":
		set(value):
			label = value
			queue_redraw()
	## The glass pill's resting edge and the flag rims (line.control; the
	## title's collapsible form: UiStyle.PILL_EDGE_STAGE).
	var edge_token: StringName = &"line.control":
		set(value):
			edge_token = value
			queue_redraw()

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
		if bar_item and not chevron:
			return bar_flag_rect(size, flag_size)
		if named():
			return Rect2(Vector2(pill_rect().position.x + NAME_PAD_START, (size.y - flag_size.y) * 0.5).round(), flag_size.round())
		var extra: float = flag_size.y * 0.7 if chevron else 0.0
		var origin: Vector2 = (size - Vector2(flag_size.x + extra, flag_size.y)) * 0.5
		if not glass:
			origin.y -= flag_size.y * 0.12  # room for the LED bar underneath
		return Rect2(origin.round(), flag_size.round())

	## A bar item's flag in a button of `button_size`: centred, raised a
	## little to leave room for the LED bar under it.
	static func bar_flag_rect(button_size: Vector2, flag: Vector2) -> Rect2:
		var origin: Vector2 = (button_size - flag) * 0.5
		origin.y -= flag.y * 0.12
		return Rect2(origin.round(), flag.round())

	## The LED bar under a flag drawn at `flag`.
	static func led_rect(flag: Rect2) -> Rect2:
		return Rect2(flag.position.x + flag.size.x * 0.2, flag.end.y + 4.0, flag.size.x * 0.6, maxf(3.0, flag.size.y * 0.16))

	## A bar item's active ring along its centre line in a button of
	## `button_size` (corners of RING_RADIUS).
	static func ring_rect(button_size: Vector2) -> Rect2:
		var inset: float = RING_INSET + RING_WIDTH * 0.5
		return Rect2(Vector2(inset, inset), button_size - Vector2(inset, inset) * 2.0)

	## The active ring's colour: light.solus in the given contrast mode and
	## the current colour-blind mode.
	static func ring_color(hc: bool) -> Color:
		return UiStyleRef.color_for(&"light.solus", hc, UiStyleRef.color_blind_mode())

	## Shows its label (a chevron toggle with a name).
	func named() -> bool:
		return chevron and not label.is_empty()

	## The label's font size: the caption size, with the font scale.
	static func label_px() -> int:
		return UiStyleRef.text_px(NAME_TEXT_PX)

	## The width of `text` at label_px().
	static func label_width(text: String) -> float:
		return ceilf(UiStyleRef.font(UiStyleRef.WEIGHT_MEDIUM).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_px()).x)

	## The least width of a named toggle with a `flag` picture (NAMED in the
	## picker's header): the pads, the flag, the name and the caret.
	static func named_width(flag: Vector2, text: String) -> float:
		var caret: float = roundf(flag.y * 0.5)
		return 4.0 + NAME_PAD_START + flag.x + NAME_GAP + label_width(text) + NAME_GAP + caret + NAME_PAD_END

	## The glass pill's rect in the button: GLASS_INSET from the top and
	## bottom and GLASS_SIDE from the sides, or with full_pill the button.
	func pill_rect() -> Rect2:
		return pill_rect_in(size, full_pill)

	## pill_rect() in a button of `button_size`.
	static func pill_rect_in(button_size: Vector2, full: bool) -> Rect2:
		if full:
			return Rect2(Vector2.ZERO, button_size)
		return Rect2(Vector2(GLASS_SIDE, GLASS_INSET), button_size - Vector2(GLASS_SIDE, GLASS_INSET) * 2.0)

	## The width of the rim drawn round a glass button's flag: a thin 1 px
	## line in edge_token in both contrast modes (the pill and the chevron
	## already say what the button is, so the active language gets no heavy
	## rim there; a 3 px one stuck out of the pill's round end).
	const GLASS_RIM_WIDTH: float = 1.0

	## How far that rim reaches past the flag: its own width, and nothing in
	## high contrast, where the pill's edge is 2 px and a rim outside the
	## flag ran its corners into it (the rim is then drawn on the flag's
	## outermost pixel). Never more than GLASS_RIM.
	static func glass_rim_reach(hc: bool) -> float:
		return 0.0 if hc else GLASS_RIM_WIDTH

	## The least width of a glass button `height` tall around content
	## `content` (the flag and the chevron, centred), a whole number: the
	## flag's corners and its rim stay GLASS_ROOM px inside the pill's round
	## ends. `full`: the pill is the whole button (full_pill).
	static func glass_width(content: Vector2, height: float, full: bool = false) -> float:
		var side: float = 0.0 if full else GLASS_SIDE
		var radius: float = (height - (0.0 if full else GLASS_INSET * 2.0)) * 0.5
		var reach: float = minf(radius, content.y * 0.5 + GLASS_RIM)
		var inset: float = radius - sqrt(maxf(0.0, radius * radius - reach * reach))
		return ceilf(content.x + 2.0 * (side + inset + GLASS_ROOM))

	func _draw() -> void:
		var ci: RID = get_canvas_item()
		if bar_item:
			_draw_bar_item(ci)
			return
		if glass:
			# The state box, then the focus box over it (the focus box paints
			# no fill or edge of its own, UiStyle.pill_box()).
			var state: StringName = &"normal"
			if disabled:
				state = &"disabled"
			elif button_pressed or is_hovered():
				state = &"hover"
			UiStyleRef.pill_box(state, &"glass", edge_token).draw(ci, pill_rect())
			if has_focus(true):
				UiStyleRef.pill_box(&"focus").draw(ci, pill_rect())
		elif is_hovered() and not has_focus():
			UiStyleRef.box(UiStyleRef.color(&"surface.hover"), Color(0, 0, 0, 0), 0, UiStyleRef.CUT_S, 0.0, 0.0).draw(
				ci, Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)))
		var rect: Rect2 = flag_rect()
		LanguageFlagsRef.draw_flag(self, code, rect)
		if named():
			_draw_name(rect)
			return
		# Rim: shows the edge of a white flag on any background. Heavy and
		# light round the active flag of a row; thin on a glass button.
		var rim_width: float = 3.0 if active else 1.0
		var rim: Color = UiStyleRef.color(&"text.primary") if active else UiStyleRef.color(edge_token)
		var rim_rect: Rect2 = rect.grow(rim_width * 0.5)
		if glass:
			rim_width = GLASS_RIM_WIDTH
			rim = UiStyleRef.color(edge_token)
			rim_rect = rect.grow(glass_rim_reach(UiStyleRef.high_contrast()) - rim_width * 0.5)
		draw_rect(rim_rect, rim, false, rim_width)
		if active and not chevron:
			var bar: Rect2 = Rect2(rect.position.x + rect.size.x * 0.2, rect.end.y + 4.0, rect.size.x * 0.6, maxf(3.0, rect.size.y * 0.16))
			UiStyleRef.box(UiStyleRef.color(&"signal"), UiStyleRef.color(&"text.primary"),
				1 if not UiStyleRef.high_contrast() else 2, 2.0, 0.0, 0.0).draw(ci, bar)
		if chevron:
			var tip: Vector2 = Vector2(rect.end.x + flag_size.y * 0.42, rect.get_center().y + flag_size.y * 0.12 * chevron_dir.y)
			ThemePaletteRef.draw_arrow_head(self, tip, chevron_dir, flag_size.y * 0.32, flag_size.y * 0.36,
				UiStyleRef.color(&"text.secondary"))
		if has_focus() and not glass:
			UiStyleRef.focus_box(UiStyleRef.CUT_S).draw(ci, Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)))

	## A named toggle after its pill and flag: the flag's thin rim, the name
	## in stage.ink and a thin upward caret in stage.muted (the mock's), and
	## the focus ring for keyboard focus (drawn by the pill above).
	func _draw_name(flag: Rect2) -> void:
		var hc: bool = UiStyleRef.high_contrast()
		var rim_width: float = 2.0 if hc else 1.0
		draw_rect(flag.grow(rim_width * 0.5), UiStyleRef.color(edge_token), false, rim_width)
		var face: Font = UiStyleRef.font(UiStyleRef.WEIGHT_MEDIUM)
		var px: int = label_px()
		var x: float = flag.end.x + NAME_GAP
		var baseline: float = size.y * 0.5 + (face.get_ascent(px) - face.get_descent(px)) * 0.5
		draw_string(face, Vector2(x, baseline).round(), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, UiStyleRef.color(&"stage.ink"))
		var caret: float = roundf(flag_size.y * 0.5)
		var cx: float = x + label_width(label) + NAME_GAP + caret * 0.5
		var cy: float = size.y * 0.5
		var half: float = caret * 0.5
		var tip_y: float = cy - half * 0.5 * -chevron_dir.y
		var arm_y: float = cy + half * 0.5 * -chevron_dir.y
		draw_polyline(PackedVector2Array([Vector2(cx - half, arm_y), Vector2(cx, tip_y), Vector2(cx + half, arm_y)]),
			UiStyleRef.color(&"stage.muted"), 2.0 if hc else 1.6, true)

	## A flag on the glass bar: a faint glass light on hover, the flag and
	## its thin rim, the active ring and LED, the focus ring inside the
	## button (keyboard focus only).
	func _draw_bar_item(ci: RID) -> void:
		var hc: bool = UiStyleRef.high_contrast()
		var ring: Rect2 = ring_rect(size)
		if is_hovered() and not disabled:
			var light: PackedVector2Array = GlassPillBox.rounded_points(ring, RING_RADIUS)
			draw_colored_polygon(light, Color(UiStyleRef.color(&"surface.hover"), 1.0 if hc else 0.8))
		var rect: Rect2 = flag_rect()
		LanguageFlagsRef.draw_flag(self, code, rect)
		var rim_width: float = 2.0 if hc else 1.0
		draw_rect(rect.grow(rim_width * 0.5), UiStyleRef.color(edge_token), false, rim_width)
		if active:
			var outline: PackedVector2Array = GlassPillBox.rounded_points(ring, RING_RADIUS)
			outline.append(outline[0])
			draw_polyline(outline, ring_color(hc), RING_WIDTH, true)
			draw_rect(led_rect(rect), ring_color(hc), true)
		if has_focus(true):
			var focus: GlassPillBox = UiStyleRef.pill_box(&"focus")
			var inset: float = focus.ring_gap + focus.ring_width
			focus.max_radius = maxf(2.0, RING_RADIUS + RING_WIDTH * 0.5 + RING_INSET - inset)
			focus.halo = Color(0, 0, 0, 0)
			focus.draw(ci, Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0))


## One button that opens the popup (HUD) instead of the row of seven.
var compact: bool = false:
	set(value):
		compact = value
		if is_node_ready():
			_rebuild()

## The folding row of the title screen (see the header). Set before _ready.
var collapsible: bool = false:
	set(value):
		collapsible = value
		if is_node_ready():
			_rebuild()

## The collapsible form's toggle shows the language's own name and a caret
## beside its flag (NAMED in the header); the title sets it when there is
## room.
var toggle_name: bool = false:
	set(value):
		if value == toggle_name:
			return
		toggle_name = value
		if _toggle != null:
			_apply_toggle_name()
			_size_buttons()

## The widest the flags in a row may be, 0 for no limit (the title's bar
## and the Settings row upright, spec 15.25): above font scale 1.0 the flags
## grow less, so the row fits; never below their size at font scale 1.0
## (44 px targets). The row form wraps into lines when the seven at 44 px
## are wider than this (WRAPPED in the header); the collapsible form never
## wraps.
var max_row_width: float = 0.0:
	set(value):
		if is_equal_approx(value, max_row_width):
			return
		max_row_width = value
		if is_node_ready():
			_size_buttons()

var _buttons: Array[FlagButton] = []
var _opener: FlagButton = null
var _toggle: FlagButton = null
## The collapsible form's glass bar and the row of flags on it.
var _bar: PanelContainer = null
var _bar_row: HBoxContainer = null
## The collapsible form shows its seven flags.
var _open: bool = false
## Seconds left of the first show; below 0: no countdown.
var _countdown: float = -1.0
var _blocked: bool = false
var _fade: Tween = null
var _popup: PopupPanel = null
var _popup_row: GridContainer = null
## The row form wrapped: its lines top to bottom (empty: one row), and how
## many flags a full line holds (0: one row).
var _lines: Array[HBoxContainer] = []
var _per_line: int = 0
## `vertical` is set by the wrapped form (a column of lines), not by the
## owner (a column of flags).
var _wrapped: bool = false


func _init() -> void:
	name = "LanguagePicker"
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override(&"separation", 2)


func _ready() -> void:
	accessibility_name = I18n.t("Language")
	_rebuild()
	ThemePalette.connect_changed(_on_setting_changed)
	set_process(collapsible)


func _process(delta: float) -> void:
	step(delta)


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


## The flag buttons of the row form (the popup's while it is built), in
## I18n.LANGUAGES order. Empty in the compact form while the popup is closed
## and in the collapsible form while it is folded.
func flag_buttons() -> Array[FlagButton]:
	if collapsible and not _open:
		var none: Array[FlagButton] = []
		return none
	return _buttons


## The row form's flags as visual lines, top to bottom, each an Array of
## Controls in I18n.LANGUAGES order: one line unless it is wrapped. Empty
## where flag_buttons() is.
func flag_lines() -> Array:
	var lines: Array = []
	var shown: Array[FlagButton] = flag_buttons()
	var per_line: int = _per_line if _per_line > 0 else shown.size()
	for i: int in shown.size():
		if i % per_line == 0:
			lines.append([] as Array[Control])
		(lines[lines.size() - 1] as Array[Control]).append(shown[i])
	return lines


## Every button the picker holds, shown or not (the collapsible form's
## toggle first): for focus links that must hold in both states.
func all_buttons() -> Array[FlagButton]:
	var list: Array[FlagButton] = []
	for button: FlagButton in [_toggle, _opener]:
		if button != null:
			list.append(button)
	list.append_array(_buttons)
	return list


## The collapsible form's one button while folded (null otherwise).
func toggle_button() -> FlagButton:
	return _toggle if collapsible and not _open else null


## True in the row form; the collapsible form: its seven flags show; the
## compact form: its popup is open.
func is_open() -> bool:
	if collapsible:
		return _open
	if compact:
		return popup_open()
	return true


## Opens the collapsible form's row (focus on the active flag when
## `focus_active`). No countdown: it stays open until a pick or collapse().
func open_row(focus_active: bool = true) -> void:
	if not collapsible or _open:
		return
	_open = true
	_countdown = -1.0
	_apply_open()
	_fade_in()
	open_changed.emit(true)
	if focus_active:
		var target: Control = focus_target()
		if target != null and target.focus_mode != Control.FOCUS_NONE:
			target.grab_focus()


## Folds the collapsible form back to its toggle (focus on the toggle when
## `focus_toggle`).
func collapse(focus_toggle: bool = true) -> void:
	if not collapsible or not _open:
		return
	_open = false
	_countdown = -1.0
	_apply_open()
	open_changed.emit(false)
	if focus_toggle and _toggle != null and _toggle.focus_mode != Control.FOCUS_NONE:
		_toggle.grab_focus()


## Opens the collapsible form for FIRST_SHOW_SECONDS, once per launch;
## returns whether it did. The focus stays where it is.
func start_first_show() -> bool:
	if not collapsible or _first_show_done:
		return false
	_first_show_done = true
	if not _open:
		_open = true
		_apply_open()
		open_changed.emit(true)
	_countdown = FIRST_SHOW_SECONDS
	return true


## Tests: lets the next start_first_show() open the bar again.
static func reset_first_show() -> void:
	_first_show_done = false


## Seconds left of the first show (below 0: none running).
func first_show_left() -> float:
	return _countdown


## Advances the first show's countdown; waits while one of the buttons has
## the focus or the pointer, and while the picker is blocked (the title's
## play data question covers it: the 4 s start once it is answered).
func step(delta: float) -> void:
	if _countdown < 0.0 or _blocked:
		return
	for button: FlagButton in all_buttons():
		if button.is_visible_in_tree() and (button.has_focus() or button.is_hovered()):
			return
	_countdown -= delta
	if _countdown <= 0.0:
		collapse(false)


## Disables every button (now and those built later) and takes them out of
## the focus chain, or gives them back (the title's play data question).
func set_blocked(blocked: bool) -> void:
	_blocked = blocked
	_apply_blocked()


## The compact form's button (null in the row form).
func opener() -> FlagButton:
	return _opener


## The control to focus first: the active flag of the row, the opener, or
## the folded collapsible form's toggle.
func focus_target() -> Control:
	if _opener != null:
		return _opener
	if collapsible and not _open:
		return _toggle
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
	if collapsible and _open:
		collapse(true)
	if code == I18n.language():
		language_chosen.emit(code)
		return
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
		_popup_row = GridContainer.new()
		_popup_row.name = "Flags"
		_popup_row.add_theme_constant_override(&"h_separation", 2)
		_popup_row.add_theme_constant_override(&"v_separation", 2)
		_popup.add_child(_popup_row)
		_popup.popup_hide.connect(_on_popup_hidden)
		add_child(_popup)
	_popup_row.columns = I18n.LANGUAGES.size()
	_fill(_popup_row, false)
	var view: Vector2 = get_viewport_rect().size
	_popup.reset_size()
	if _popup.get_contents_minimum_size().x > view.x - 32.0:
		_popup_row.columns = ceili(float(I18n.LANGUAGES.size()) / 2.0)
		_link_rows(_popup_row.columns)
	_apply_blocked()
	var window_rect: Rect2 = _opener.get_global_rect()
	_popup.reset_size()
	var wanted: Vector2 = _popup.get_contents_minimum_size()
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
	_lines.clear()
	_per_line = 0
	_wrapped = false
	_opener = null
	_toggle = null
	_bar = null
	_bar_row = null
	if compact:
		_opener = _make_button(I18n.language(), true)
		_opener.name = "LanguageButton"
		_opener.glass = true
		_opener.full_pill = true
		_opener.accessibility_name = I18n.t("Language")
		_opener.accessibility_description = "%s. %s" % [I18n.native_name(I18n.language()), I18n.t("Opens the list of languages.")]
		_opener.tooltip_text = I18n.t("Language: %s") % I18n.native_name(I18n.language())
		_opener.pressed.connect(open_popup)
		add_child(_opener)
	elif collapsible:
		_toggle = _make_button(I18n.language(), true)
		_toggle.name = "LanguageToggle"
		_toggle.glass = true
		_toggle.chevron_dir = Vector2.UP
		_toggle.accessibility_name = I18n.t("Language")
		_toggle.accessibility_description = "%s. %s" % [I18n.native_name(I18n.language()), I18n.t("Opens the list of languages.")]
		_toggle.tooltip_text = I18n.t("Language: %s") % I18n.native_name(I18n.language())
		_toggle.pressed.connect(open_row)
		_toggle.edge_token = UiStyle.PILL_EDGE_STAGE
		add_child(_toggle)
		_apply_toggle_name()
		_bar = PanelContainer.new()
		_bar.name = "FlagBar"
		_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_bar()
		add_child(_bar)
		_bar_row = HBoxContainer.new()
		_bar_row.name = "Flags"
		_bar_row.add_theme_constant_override(&"separation", BAR_GAP)
		_bar.add_child(_bar_row)
		_fill(_bar_row, true)
		_apply_open()
	else:
		_fill(self, true)
	_size_buttons()
	_apply_blocked()


## The collapsible form: the toggle or the seven flags.
func _apply_open() -> void:
	if not collapsible:
		return
	if _toggle != null:
		_toggle.visible = not _open
	if _bar != null:
		_bar.visible = _open
	for button: FlagButton in _buttons:
		button.visible = _open


## The open bar's glass pill (follows high contrast and the colour-blind
## modes; set again on a setting change).
func _style_bar() -> void:
	if _bar == null:
		return
	var pill: GlassPillBox = UiStyle.pill_box(&"normal", &"glass", UiStyle.PILL_EDGE_STAGE)
	pill.content_margin_left = BAR_PAD
	pill.content_margin_right = BAR_PAD
	pill.content_margin_top = BAR_PAD
	pill.content_margin_bottom = BAR_PAD
	_bar.add_theme_stylebox_override(&"panel", pill)


## The toggle's name (NAMED in the header): the active language's own name
## while toggle_name, else none.
func _apply_toggle_name() -> void:
	if _toggle != null:
		_toggle.label = I18n.native_name(I18n.language()) if toggle_name else ""


## The collapsible form's toggle width with its name shown (`named`) or
## not, at the current font scale (the title asks before it sets
## toggle_name).
func toggle_width(named: bool) -> float:
	if _toggle == null:
		return 0.0
	var flag: Vector2 = _toggle.flag_size
	var height: float = maxf(ThemePalette.MIN_TOUCH_TARGET, flag.y + 20.0)
	var extra: float = flag.y * 0.7
	var width: float = maxf(flag.x + 14.0 + extra, FlagButton.glass_width(Vector2(flag.x + extra, flag.y), height, _toggle.full_pill))
	if named:
		width = maxf(width, FlagButton.named_width(flag, I18n.native_name(I18n.language())))
	return ceilf(maxf(ThemePalette.MIN_TOUCH_TARGET, width))


## The width of one flag on the open bar (a bar item), for bar_width().
func bar_item_width() -> float:
	if _buttons.is_empty():
		return ThemePalette.MIN_TOUCH_TARGET
	return _buttons[0].custom_minimum_size.x


## The open bar's width for `count` flags `item_width` wide, `gap` apart.
static func bar_width(item_width: float, count: int, gap: float) -> float:
	return float(count) * item_width + gap * float(count - 1) + 2.0 * BAR_PAD


func _fade_in() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	modulate.a = 1.0
	if UiStyle.reduced_motion() or UiStyle.high_contrast() or not is_inside_tree():
		return
	modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(self, ^"modulate:a", 1.0, UiStyle.MOTION_FAST)


func _apply_blocked() -> void:
	for button: FlagButton in all_buttons():
		button.disabled = _blocked
		button.focus_mode = Control.FOCUS_NONE if _blocked else Control.FOCUS_ALL


## Up / Down between the rows of the popup's flags when they wrap to
## `columns` per row (the order of _buttons is the reading order).
func _link_rows(columns: int) -> void:
	for i: int in _buttons.size():
		var here: FlagButton = _buttons[i]
		var above: int = i - columns
		var below: int = i + columns
		here.focus_neighbor_top = here.get_path_to(_buttons[above]) if above >= 0 else NodePath(".")
		here.focus_neighbor_bottom = here.get_path_to(_buttons[below]) if below < _buttons.size() else NodePath(".")


func _fill(row: Container, own_row: bool) -> void:
	if not own_row:
		for child: Node in row.get_children():
			row.remove_child(child)
			child.queue_free()
	_buttons.clear()
	for code: StringName in I18n.LANGUAGES:
		var button: FlagButton = _make_button(code, false)
		button.name = "Flag_%s" % code
		button.bar_item = collapsible and own_row
		if button.bar_item:
			button.edge_token = UiStyle.PILL_EDGE_STAGE
		button.active = code == I18n.language()
		button.accessibility_name = I18n.t("Language: %s") % I18n.native_name(code)
		button.accessibility_description = I18n.t("Active language.") if button.active else I18n.t("Switches the game to this language.")
		button.tooltip_text = I18n.native_name(code)
		button.pressed.connect(choose.bind(code))
		row.add_child(button)
		_buttons.append(button)
	_link_buttons(own_row and vertical and not _wrapped, row.is_layout_rtl())
	_size_buttons()


## The arrows along the row (Left / Right) or the column (Up / Down) walk
## it and wrap; Tab leaves it. A mirrored row (right to left) runs the
## other way on screen, so Left and Right swap. Wrapped into lines (see the
## header): Left / Right stop at a line's ends, Up / Down move between the
## lines and stay on the flag in the first / last line.
func _link_buttons(along_column: bool, mirrored: bool) -> void:
	var count: int = _buttons.size()
	for i: int in count:
		var here: FlagButton = _buttons[i]
		if _per_line > 0:
			var first: int = i - i % _per_line
			var last: int = mini(first + _per_line, count) - 1
			var before_in_line: NodePath = here.get_path_to(_buttons[maxi(i - 1, first)])
			var after_in_line: NodePath = here.get_path_to(_buttons[mini(i + 1, last)])
			here.focus_neighbor_left = after_in_line if mirrored else before_in_line
			here.focus_neighbor_right = before_in_line if mirrored else after_in_line
			var above: int = i - _per_line
			var below: int = mini(i + _per_line, count - 1)
			# A shorter last line: the flag under this one, or its last flag.
			if below < first + _per_line:
				below = i
			here.focus_neighbor_top = here.get_path_to(_buttons[above if above >= 0 else i])
			here.focus_neighbor_bottom = here.get_path_to(_buttons[below])
			continue
		var before: NodePath = here.get_path_to(_buttons[(i - 1 + count) % count])
		var after: NodePath = here.get_path_to(_buttons[(i + 1) % count])
		if along_column:
			here.focus_neighbor_top = before
			here.focus_neighbor_bottom = after
		else:
			here.focus_neighbor_left = after if mirrored else before
			here.focus_neighbor_right = before if mirrored else after


## The row form: `per_line` flags in each line (0: one row, the flags the
## picker's own children). The buttons stay the same objects; the one with
## the focus keeps it.
func _arrange_lines(per_line: int) -> void:
	if per_line == _per_line or compact or collapsible or _buttons.is_empty():
		return
	if _buttons[0].get_parent() != self and not _lines.has(_buttons[0].get_parent() as HBoxContainer):
		return  # the popup's flags
	var focused: FlagButton = null
	for button: FlagButton in _buttons:
		if button.has_focus():
			focused = button
		button.get_parent().remove_child(button)
	for line: HBoxContainer in _lines:
		remove_child(line)
		line.queue_free()
	_lines.clear()
	_per_line = per_line
	_wrapped = per_line > 0
	vertical = _wrapped
	for i: int in _buttons.size():
		if not _wrapped:
			add_child(_buttons[i])
			continue
		if i % per_line == 0:
			var line: HBoxContainer = HBoxContainer.new()
			line.name = "Line_%d" % _lines.size()
			line.alignment = alignment
			line.add_theme_constant_override(&"separation", get_theme_constant(&"separation"))
			add_child(line)
			_lines.append(line)
		_lines[_lines.size() - 1].add_child(_buttons[i])
	_link_buttons(false, is_layout_rtl())
	if focused != null and focused.focus_mode != Control.FOCUS_NONE:
		focused.grab_focus()
	lines_changed.emit()


func _make_button(code: StringName, as_opener: bool) -> FlagButton:
	var button: FlagButton = FlagButton.new()
	button.code = code
	button.chevron = as_opener
	button.active = as_opener
	return button


func _size_buttons() -> void:
	var scale: float = clampf(UiStyle.font_scale(), 1.0, 1.5)
	var target: float = ThemePalette.MIN_TOUCH_TARGET
	if max_row_width > 0.0:
		var count: int = I18n.LANGUAGES.size()
		var gap: float = float(get_theme_constant(&"separation"))
		var room: float = max_row_width
		if not compact and not collapsible:
			# The Settings row: lines of equal length when one row of 44 px
			# flags is wider than the room.
			var per_line: int = 0
			if float(count) * target + gap * float(count - 1) > max_row_width:
				var fit: int = maxi(1, floori((max_row_width + gap) / (target + gap)))
				per_line = ceili(float(count) / ceilf(float(count) / float(fit)))
			_arrange_lines(per_line)
			if per_line > 0:
				count = per_line
		# The collapsible form's bar: its padding is not room for flags, and
		# a flag's width is rounded, so half a pixel more is kept per flag.
		var slack: float = 14.0
		if collapsible:
			gap = float(BAR_GAP)
			room -= 2.0 * BAR_PAD
			slack = 14.5
		var each: float = (room - gap * float(count - 1)) / float(count)
		scale = clampf(minf(scale, floorf((each - slack) / FLAG_BASE.x * 100.0) / 100.0), 1.0, 1.5)
	elif not compact and not collapsible:
		_arrange_lines(0)
	var flag: Vector2 = (FLAG_BASE * scale).round()
	for button: FlagButton in all_buttons():
		button.flag_size = flag
		var extra: float = flag.y * 0.7 if button.chevron else 0.0
		var height: float = maxf(target, flag.y + 20.0)
		var width: float = flag.x + 14.0 + extra
		if button.glass:
			width = maxf(width, FlagButton.glass_width(Vector2(flag.x + extra, flag.y), height, button.full_pill))
		if button.named():
			width = maxf(width, FlagButton.named_width(flag, button.label))
		# A whole number: a fractional width put the pill's edge between pixels.
		button.custom_minimum_size = Vector2(ceilf(maxf(target, width)), height)
		button.queue_redraw()


func _on_popup_hidden() -> void:
	_buttons.clear()
	if _opener != null and is_instance_valid(_opener) and _opener.is_inside_tree():
		_opener.grab_focus()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_style_bar()
	_size_buttons()
	for button: FlagButton in _buttons:
		button.queue_redraw()
	for extra: FlagButton in [_opener, _toggle]:
		if extra != null:
			extra.queue_redraw()
