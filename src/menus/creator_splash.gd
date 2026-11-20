extends Control
## Creator splash: a short personal note from the game's creator, shown once
## when the game starts, before the title screen (Main decides when; see
## "The splash" in the header of src/main/main.gd). It recommends playing
## with headphones, somewhere quiet, under a blanket, next to a
## black-and-white drawing of exactly that (src/ui/blanket_illustration.gd).
## It also carries the content note that the game gently touches on grief
## and guilt (spec 15.27 A.11).
##
## CONTINUING
##   One press continues to the title screen: the Continue button (click, tap,
##   or Confirm on it; it has the focus from the start), Confirm (ui_accept)
##   anywhere, Escape (ui_cancel), or a system / browser back request
##   (handle_back()). Nothing advances on a timer: a screen-reader user gets
##   all the time they need. The button shows the Confirm key as a keycap and
##   follows rebinding.
##
## GENTLE (the game promises a gentle experience)
##   The screen plays no sound when it opens and nothing flashes. While it is
##   open it holds the music back (AudioManager.set_music_hold(true) in
##   _ready()), so the music does not fade in behind the note; the hold is
##   released in continue_to_title() and again in _exit_tree(), so no way of
##   leaving the screen keeps it. The only motion is the slow breath of the
##   drawing's screen glow, which is off under reduced motion and in high
##   contrast (BlanketIllustration).
##
## ACCESSIBILITY
##   The focus starts on Continue (set silently, no focus tick). The whole
##   note is announced through GameEvents.announce (spoken_text()): the
##   signature, the heading, the four lines (the last is the content note on
##   grief and guilt, spec 15.27 A.11: it comes before any story; its English
##   wording is fixed by spec A.11 and it is translated in the catalogs like
##   every other splash line), the drawing's description
##   (BlanketIllustration.DESCRIPTION) and how to continue. The drawing
##   carries the same description itself (accessibility_name "Drawing"). The
##   button's accessibility_description names its key as text.
##
## LOOK AND FIT
##   Everything comes from the UiStyle Theme that Main sets (type variations,
##   the chamfered panel, the primary button), so contrast, colour-blind mode
##   and font scale follow live. The screen never scrolls. _fit() tries the
##   arrangements of _candidates() in order and keeps the first whose panel
##   fits the window (fit_index, fit_stacked, fit_side): the drawing beside
##   the text at ILLUSTRATION_SIDES from the largest down, then the drawing
##   stacked above the text at STACKED_SIDES (stacked first on a window that
##   is taller than wide), each first with the heading at the "title" step
##   and then at the "heading" step. The text column is as wide as TEXT_WIDTH
##   x font scale or as the window allows, and its lines wrap. With these the
##   note fits 1280x720 and 960x540 (compact, UiStyle.is_compact(): smaller
##   gaps and a 44 px button) at every font scale from 0.8 to 2.0; Continue
##   stays at least 44 px tall and no text goes below UiStyle.MIN_TEXT_PX.
##   Upright (spec 15.25, UiStyle.portrait_form()) the window is taller
##   than wide, so the stacked arrangements come first; the note fits
##   390x664, 360x560, 430x740 and 768x1024 at font scale 1.0 and below.
##   Upright the screen is built inside a ScrollContainer ("Scroll", no
##   sideways scroll, starting at the top, not following the focus): when no
##   arrangement fits the height (a small phone at a large font scale, where
##   spec 15.25 allows a page scroll), the most compact stacked one is used
##   and the note scrolls. Confirm continues from anywhere, as always.
##   Continue, the only focus stop, scrolls a note that scrolls with the
##   keys (_on_continue_input()): Up / Down a line, Page Up / Page Down a
##   page, Home / End to the ends, so a keyboard player can read all of it
##   before going on. When
##   Continue with its keycap is wider than the text column, the keycap
##   moves above the word (_place_key_icon()). After
##   a layout flip Main reopens the screen and calls focus_default()
##   (Continue).

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
const I18n := preload("res://src/systems/i18n.gd")

const HEADING: String = "Best with headphones"
## One keyboard scroll step (a line of body text at font scale 1.0).
const BODY_LINE_PX: int = 24
const LINES: PackedStringArray = [
	"This game is made of sound as much as light.",
	"Find a quiet spot. A blanket helps.",
	"Take your time. You can rest whenever you like.",
	"This game gently touches on grief and guilt.",
]
const SIGNATURE: String = "A note from the game's creator"
const CONTINUE: String = "Continue"

## Width of the text column at font scale 1.0.
const TEXT_WIDTH: float = 440.0
## The narrowest text column an arrangement may leave.
const TEXT_WIDTH_MIN: float = 220.0
const BUTTON_WIDTH: float = 200.0
## Sizes of the (square) drawing, in the order tried: beside the text, and
## stacked above it.
const ILLUSTRATION_SIDES: Array[float] = [280.0, 240.0, 200.0, 168.0, 136.0, 112.0, 96.0]
const STACKED_SIDES: Array[float] = [200.0, 160.0, 128.0, 96.0]
## Heading type steps, in the order tried.
const HEADING_STEPS: Array[StringName] = [&"title", &"heading"]

var _frame: MarginContainer = null
var _panel: PanelContainer = null
var _layout: BoxContainer = null
var _illustration: BlanketIllustration = null
var _text_column: VBoxContainer = null
var _heading: Label = null
var _lines: Array[Label] = []
var _signature: Label = null
var _continue_button: Button = null
var _leaving: bool = false

## What _fit() chose last: the index into _candidates(), whether the drawing
## is stacked above the text, and the drawing's side in px.
var fit_index: int = 0
var fit_stacked: bool = false
var fit_side: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	accessibility_name = I18n.t(SIGNATURE)
	_hold_music(true)
	_build()
	_refresh_key()
	resized.connect(_fit)
	_fit()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
		settings_node.key_bindings_changed.connect(_on_bindings_changed)
	Shell.focus_silently(_continue_button)
	Shell.announce(spoken_text())


func _exit_tree() -> void:
	_hold_music(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		continue_to_title()


## Main's "back" (Android back, browser back): the same as Continue.
func handle_back() -> bool:
	continue_to_title()
	return true


## The default focus (Main, after a layout flip, spec 15.25): Continue.
func focus_default() -> void:
	if _continue_button != null:
		Shell.focus_silently(_continue_button)


## Up / Down, Page Up / Page Down and Home / End on Continue scroll an
## upright note that scrolls (see LOOK AND FIT); otherwise they do nothing
## here.
func _on_continue_input(event: InputEvent) -> void:
	var scroll: ScrollContainer = get_node_or_null("Scroll") as ScrollContainer
	if scroll == null or not event.is_pressed():
		return
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var end: int = int(maxf(bar.max_value - bar.page, 0.0))
	if end <= 0:
		return
	var at: int = scroll.scroll_vertical
	var line: int = maxi(UiStyle.text_px(BODY_LINE_PX), 1)
	var page: int = maxi(int(scroll.size.y) - line, line)
	var to: int = at
	if event.is_action(&"ui_down", true):
		to = at + line
	elif event.is_action(&"ui_up", true):
		to = at - line
	elif event.is_action(&"ui_page_down", true):
		to = at + page
	elif event.is_action(&"ui_page_up", true):
		to = at - page
	elif event.is_action(&"ui_end", true):
		to = end
	elif event.is_action(&"ui_home", true):
		to = 0
	else:
		return
	scroll.scroll_vertical = clampi(to, 0, end)
	_continue_button.accept_event()


## Leaves for the title screen (once; later calls do nothing).
func continue_to_title() -> void:
	if _leaving:
		return
	_leaving = true
	_hold_music(false)
	Shell.go_to(Shell.SCREEN_TITLE, {})


## The whole note as one run of sentences for screen readers: the note, the
## drawing's description, and how to continue with the keys of Confirm as
## they are bound right now.
static func spoken_text() -> String:
	var keys: String = KeyBindings.keys_text(KeyBindings.ACCEPT)
	var how: String = I18n.t("Activate Continue to go on.") if keys.is_empty() else I18n.t("Press %s to continue.") % keys
	var lines: PackedStringArray = PackedStringArray()
	for i: int in LINES.size():
		lines.append(I18n.t(LINES[i]))
	return I18n.t_noted("%s. %s. %s %s: %s %s (splash: signature, heading, lines, picture, its description, how to go on)") % [
		I18n.t(SIGNATURE), I18n.t(HEADING), " ".join(lines),
		I18n.t(BlanketIllustration.NAME), I18n.t(BlanketIllustration.DESCRIPTION), how]


## Holds the music back while the note is open, or lets it start (see
## GENTLE). The AudioManager is called by method name, as in Shell: the game
## must run without it.
static func _hold_music(held: bool) -> void:
	var audio: Node = Shell.autoload_node("AudioManager")
	if audio != null and audio.has_method(&"set_music_hold"):
		audio.call(&"set_music_hold", held)


## A Theme-styled label that wraps inside the text column.
static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _build() -> void:
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UiStyle.portrait_form():
		# Upright the note may scroll (see LOOK AND FIT).
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = false
		add_child(scroll)
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(center)
	else:
		add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_frame = MarginContainer.new()
	_frame.name = "Frame"
	center.add_child(_frame)

	_panel = PanelContainer.new()
	_panel.name = "NotePanel"
	_panel.theme_type_variation = UiStyle.PANEL_CHAMFER
	_frame.add_child(_panel)

	_layout = BoxContainer.new()
	_layout.name = "Layout"
	_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(_layout)

	_illustration = BlanketIllustration.new()
	_illustration.name = "Illustration"
	_illustration.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_illustration.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layout.add_child(_illustration)

	_text_column = VBoxContainer.new()
	_text_column.name = "TextColumn"
	_text_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layout.add_child(_text_column)

	_heading = _label(I18n.t(HEADING), UiStyle.HEADER_TITLE)
	_heading.name = "Heading"
	_text_column.add_child(_heading)

	for i: int in LINES.size():
		var line: Label = _label(I18n.t(LINES[i]), UiStyle.LABEL_BODY)
		line.name = "Line_%d" % i
		_text_column.add_child(line)
		_lines.append(line)

	_signature = _label(I18n.t(SIGNATURE), UiStyle.LABEL_MUTED)
	_signature.name = "Signature"
	_text_column.add_child(_signature)

	# A Shell button (sounds, accessibility, 44 px target) with the Theme's
	# primary look, as on the title screen.
	_continue_button = Shell.make_button(I18n.t(CONTINUE), &"button", "")
	_continue_button.name = "ContinueButton"
	_continue_button.remove_meta(Shell.META_FONT)
	_continue_button.remove_meta(Shell.META_KIND)
	_continue_button.theme_type_variation = UiStyle.BUTTON_PRIMARY
	_continue_button.pressed.connect(continue_to_title)
	_continue_button.gui_input.connect(_on_continue_input)
	_text_column.add_child(_continue_button)


## The Continue button's keycap and its spoken shortcut, for the keys bound
## right now.
func _refresh_key() -> void:
	var key: String = KeyBindings.label(KeyBindings.ACCEPT)
	Keycap.set_button_key(_continue_button, key)
	_continue_button.accessibility_name = I18n.t(CONTINUE)
	var shortcut: String = "" if key.is_empty() else " " + I18n.t("Shortcut: %s.") % key
	_continue_button.accessibility_description = I18n.t("Opens the title screen.") + shortcut
	_continue_button.tooltip_text = I18n.t("Opens the title screen.")


## Every arrangement _fit() may use for a window of `view`, in the order
## tried, as [stacked: bool, side: float, heading step: StringName].
static func _candidates(view: Vector2) -> Array[Array]:
	var beside: Array[Array] = []
	var stacked: Array[Array] = []
	for step: StringName in HEADING_STEPS:
		for side: float in ILLUSTRATION_SIDES:
			beside.append([false, side, step])
		for side: float in STACKED_SIDES:
			stacked.append([true, side, step])
	var all: Array[Array] = []
	if view.y > view.x:
		all.append_array(stacked)
		all.append_array(beside)
	else:
		all.append_array(beside)
		all.append_array(stacked)
	return all


## Picks the first arrangement that fits the window (see LOOK AND FIT); the
## last one when none does.
func _fit() -> void:
	if _layout == null:
		return
	var view: Vector2 = get_viewport_rect().size if size.x < 1.0 else size
	var candidates: Array[Array] = _candidates(view)
	var chosen: int = candidates.size() - 1
	var fits: bool = false
	for i: int in candidates.size():
		if _apply(view, candidates[i]):
			chosen = i
			fits = true
			break
	var scroll: ScrollContainer = get_node_or_null("Scroll") as ScrollContainer
	if not fits and scroll != null:
		# Upright the note scrolls: the most compact stacked arrangement, in
		# the width the scroll bar leaves.
		for i: int in range(candidates.size() - 1, -1, -1):
			if bool(candidates[i][0]):
				chosen = i
				break
		view.x -= scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if not fits:
		_apply(view, candidates[chosen])
	fit_index = chosen
	var picked: Array = candidates[chosen]
	fit_stacked = picked[0]
	fit_side = picked[1]


## Lays the screen out as `candidate` for a window of `view`. Returns true
## when the panel then fits the window in both directions.
func _apply(view: Vector2, candidate: Array) -> bool:
	var stacked: bool = candidate[0]
	var side: float = candidate[1]
	var step: StringName = candidate[2]
	var compact: bool = UiStyle.is_compact(view)
	var edge: int = UiStyle.SPACE_1 if compact else UiStyle.SPACE_3
	for margin: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		_frame.add_theme_constant_override(margin, edge)
	var gap: int = UiStyle.SPACE_3 if compact else UiStyle.SPACE_6
	var text_gap: int = UiStyle.SPACE_1 if compact else UiStyle.SPACE_3
	_layout.vertical = stacked
	_layout.add_theme_constant_override(&"separation", gap)
	_text_column.add_theme_constant_override(&"separation", text_gap)
	_illustration.side = side

	_heading.add_theme_font_size_override(&"font_size", UiStyle.type_px(step))
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if stacked else HORIZONTAL_ALIGNMENT_LEFT
	var labels: Array[Label] = [_heading, _signature]
	labels.append_array(_lines)
	for label: Label in labels:
		label.horizontal_alignment = align
	_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if stacked else Control.SIZE_SHRINK_BEGIN
	_continue_button.custom_minimum_size = Vector2(BUTTON_WIDTH, UiStyle.COMPACT_BUTTON_PRIMARY if compact else UiStyle.SIZE_BUTTON_PRIMARY)

	var box: StyleBox = _panel.get_theme_stylebox(&"panel")
	var pad: Vector2 = box.get_minimum_size() if box != null else Vector2.ZERO
	var room: Vector2 = view - Vector2(2.0 * float(edge), 2.0 * float(edge)) - pad
	var text_room: float = room.x if stacked else room.x - side - float(gap)
	var text_width: float = floorf(minf(TEXT_WIDTH * maxf(1.0, UiStyle.font_scale()), text_room))
	var wide_enough: bool = text_width >= TEXT_WIDTH_MIN
	text_width = maxf(text_width, minf(TEXT_WIDTH_MIN, maxf(8.0, text_room)))
	# The wrapping labels take their height from their width: give them the
	# width the column will have, then read the height they need.
	var text_height: float = 0.0
	var parts: int = 0
	for child: Node in _text_column.get_children():
		var part: Control = child as Control
		if part == null or not part.visible:
			continue
		if part is Label:
			part.custom_minimum_size = Vector2(text_width, 0.0)
			part.size = Vector2(text_width, part.size.y)
			part.update_minimum_size()
		text_height += part.get_combined_minimum_size().y
		parts += 1
	text_height += float(maxi(0, parts - 1) * text_gap)
	if UiStyle.portrait_form():
		_place_key_icon(text_room)
	var button_width: float = _continue_button.get_combined_minimum_size().x
	var needed: Vector2 = Vector2.ZERO
	if stacked:
		needed = Vector2(maxf(side, maxf(text_width, button_width)), side + float(gap) + text_height)
	else:
		needed = Vector2(side + float(gap) + maxf(text_width, button_width), maxf(side, text_height))
	return wide_enough and needed.x <= room.x + 0.5 and needed.y <= room.y + 0.5


## Upright: the Continue button's keycap sits beside its word (as Keycap
## places it) while that fits `room`, else above the word, so the button
## never widens the note past a narrow window at a large font scale.
func _place_key_icon(room: float) -> void:
	_continue_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	if _continue_button.get_combined_minimum_size().x <= room + 0.5:
		return
	_continue_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_refresh_key()
	_fit.call_deferred()


func _on_bindings_changed(_action: StringName) -> void:
	_refresh_key()
	if UiStyle.portrait_form():
		# Keycap placed the cap beside the word again: fit it anew.
		_fit.call_deferred()
