extends Control
## The play data question (spec 15.21): "Help test <game>?" over the title
## screen, asked once on the web version, in the Synth Console look.
##
##     const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
##     if PlayDataConsent.should_ask(): add_child(PlayDataConsent.new())
##
## A full-window overlay ("PlayDataConsent"): a scrim in the bg.base token
## that takes every pointer event, and a centred PANEL_CHAMFER panel with the
## question, a short plain text on what each answer sends, and three buttons
## of the same kind and weight in one wrapping row, from least to most data:
##   "CountsOnlyButton"     "Level counts only"    -> share_play_data counts
##   "ShareResultsButton"   "Share results only"   -> anonymous
##   "ShareDetailedButton"  "Share detailed play"  -> detailed
## None is styled as the main one. Focus starts on "Level counts only", the
## least data, so a key pressed by habit right after the dialog opens never
## opts in to more. "Off" is not on the card; it is a choice in Settings.
## Tab, Shift+Tab and the arrows stay among the three (the screen under it is
## out of reach; the title screen also disables its menu meanwhile).
## The texts say what each level sends, field by field as play_report.gd
## sends them and the server stores them: level counts carry no number at
## all (level, outcome, stars, first win, game version, day; one added to a
## shared tally); results only carries no name (a random tester number) and
## is never linked; only detailed play is linked
## to a landing page sign-up made in this browser, when there is one
## (PlayTelemetry.try_link(); results sent earlier stay under an unlinked
## id). answer(choice) is what a button does; Escape / back
## (cancel()) is "Level counts only". Every answer sets play_data_asked, so the
## question never comes back; the setting stays in Settings, Progress.
## The dialog announces itself (Shell.announce) and each button has an
## accessibility name and description. It emits `answered(choice)` and
## frees itself. Every text goes through I18n (spec 15.22); the game's title
## inside the question (title_text()) stays as it is.
##
## should_ask(): PlayTelemetry.is_web() (the web version, or
## PlayTelemetry.web_override = 1 in a test) and play_data_asked is false.
##
## mode_to_ask(settings = null) (spec 15.28, 4.4): which question the title
## should ask now, on `settings` (null: the SettingsManager autoload).
## MODE_NONE off the web; MODE_CHOICES when never asked; MODE_AGE when
## sharing is "anonymous" or "detailed" and the 16-and-over answer is
## unknown; MODE_TERMS when sharing is "detailed" under terms below
## PlayReport.TERMS_VERSION and no terms question of that version was
## answered (play_data_terms_seen; so "Keep what I share now" is final);
## else MODE_NONE. should_ask() does not use it yet.
##
## FIT: the panel is at most PANEL_WIDTH x font scale wide (never wider than
## the window less the gutters), the text wraps and the buttons wrap onto
## more rows, so it fits 960x540 and 1280x720 at every font scale (0.8-2.0)
## without scrolling; buttons stay 44 px tall. The body text sits in a
## ScrollContainer named "Body" (no sideways scroll) as tall as the text,
## or as the window leaves once the title, the buttons, the gaps and the
## gutters have their room (spec 15.25: a phone held upright at font scale
## 2.0); then the body scrolls inside the panel and the title and the three
## buttons stay on screen. Where the text fits (every landscape size) it
## does not scroll and the panel looks as before. The whole body is in the
## announcement, so a screen reader never needs to scroll it. Upright
## (UiStyle.portrait_form()) the three buttons stack, each the panel's full
## width, and their text wraps instead of widening the panel. A wrapped
## button learns its height only after a sort, so a change of a button's
## minimum size fits the panel again (deferred, once per frame). When
## that leaves the body short of room (upright; or a translation longer
## than the English at font scale 2.0 on a 960x540 window), the title takes
## the smaller HEADER_SMALL style so the body gets more lines; on a compact
## landscape window the gutters and the panel's padding then shrink to
## TIGHT as well, and only upright may the body scroll after that. Upright
## the gutters above and below the panel and its padding shrink to TIGHT
## only when the body would get less than its least height (SIZE_TARGET)
## and the panel would be taller than the window; the title, the body and
## the buttons are then SPACE_1 apart too, and SPACE_1 is all that is left
## above and below the panel (the buttons keep their 44 px).
## The gutters left and right of the panel never shrink upright: a dialog
## is at most the window - 32 wide there (spec 15.25).
## A wrapped button reports the height of its new width only later, so the
## fit works its height out itself (_button_height()); with the button's
## own, late answer the two fits (normal, TIGHT) would each undo the other
## without end.
##
## KEYBOARD: while Body is shorter than its text (body_scrolls()) it is a
## focus stop with the theme's ScrollContainer focus ring
## (draw_focus_border), before the three buttons: Up and Shift+Tab from
## "Level counts only" reach it, Down and Tab from it reach "Level counts
## only", and the ring closes from the last button to it. A focused Body
## scrolls one line with Up / Down, a page with Page Up / Page Down and to
## its ends with Home / End; Up at its top and Down at its end move the
## focus on instead. The focus still starts on "Level counts only". Where
## the text fits, Body takes no focus and the ring is the three buttons.

## The player answered (one of PlayReport.DETAIL_LEVELS).
signal answered(choice: StringName)

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Names := preload("res://src/systems/names.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const I18n := preload("res://src/systems/i18n.gd")

## The question; %s is the game's title (Names.GAME_TITLE, never translated).
const TITLE: String = "Help test %s?"
const BODY: String = "Level counts only: each finished level adds one to a shared tally (level, win or which loss, stars, first win, game version, day), with no number, so it cannot be traced to you. Results only adds scores, times and more, under a random number. Detailed adds each wave's operators, linked to a sign-up. Turn it off in Settings, Progress."
const PANEL_WIDTH: float = 560.0
const SCRIM_ALPHA: float = 0.86
## The gutters and the panel's padding where the normal ones would make the
## body scroll on a compact landscape window (FIT in the header).
const TIGHT: int = UiStyle.SPACE_2

## The three buttons' texts and descriptions, in CHOICES order (translated
## where they are shown).
const CHOICE_LABELS: Array[String] = ["Level counts only", "Share results only", "Share detailed play"]
const CHOICE_DESCRIPTIONS: Array[String] = [
	"Adds one to a shared tally for each level you finish: the level, win or which loss, stars, whether it is your first win there, the game version and the day. No number, nothing to trace back to you. Turn it off in Settings, Progress.",
	"Sends the level counts, plus each level's result (win or which loss, stars, score, chaos, particles lost), waves played, tries, hints, rewinds, times, when you finished, the game version and your browser type, under a random tester number. The server also keeps when that number first and last sent data. Never linked to a sign-up, not even if you pick Detailed later.",
	"Sends the level counts and the same as results only, plus which operators you placed, where and facing which way, on each wave, and what each wave collected and lost. Linked to your sign-up if you signed up on our site in this browser.",
]
## [node name, button text, choice, description]
const CHOICES: Array[Array] = [
	["CountsOnlyButton", CHOICE_LABELS[0], PlayReport.DETAIL_COUNTS, CHOICE_DESCRIPTIONS[0]],
	["ShareResultsButton", CHOICE_LABELS[1], PlayReport.DETAIL_ANONYMOUS, CHOICE_DESCRIPTIONS[1]],
	["ShareDetailedButton", CHOICE_LABELS[2], PlayReport.DETAIL_DETAILED, CHOICE_DESCRIPTIONS[2]],
]

## The questions mode_to_ask() can name (see the header).
const MODE_NONE: StringName = &""
const MODE_CHOICES: StringName = &"choices"
const MODE_AGE: StringName = &"age"
const MODE_TERMS: StringName = &"terms"

var buttons: Array[Button] = []
var _panel: PanelContainer = null
var _column: VBoxContainer = null
var _title: Label = null
var _body: Label = null
var _body_scroll: ScrollContainer = null
var _row: HFlowContainer = null
var _done: bool = false
var _fit_queued: bool = false


## True when the question should be asked now (see the header).
static func should_ask() -> bool:
	if not PlayTelemetry.is_web():
		return false
	var settings: Shell.SettingsScript = Shell.settings()
	return settings != null and not settings.play_data_asked


## The question to ask now, one of the MODE_ constants (see the header).
static func mode_to_ask(settings: Node = null) -> StringName:
	if not PlayTelemetry.is_web():
		return MODE_NONE
	var manager: Node = settings if settings != null else Shell.settings()
	if manager == null:
		return MODE_NONE
	if not bool(manager.get(&"play_data_asked")):
		return MODE_CHOICES
	var share: StringName = StringName(str(manager.get(&"share_play_data")))
	if PlayReport.sends_attempts(share) and int(manager.get(&"play_data_age_ok")) == Shell.SettingsScript.AGE_UNKNOWN:
		return MODE_AGE
	if share == PlayReport.DETAIL_DETAILED and int(manager.get(&"play_data_terms")) < PlayReport.TERMS_VERSION \
			and int(manager.get(&"play_data_terms_seen")) < PlayReport.TERMS_VERSION:
		return MODE_TERMS
	return MODE_NONE


func _init() -> void:
	name = "PlayDataConsent"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_apply_look()
	resized.connect(_fit)
	for button: Button in buttons:
		button.minimum_size_changed.connect(_queue_fit)
	_fit()
	var settings: Shell.SettingsScript = Shell.settings()
	if settings != null:
		settings.setting_changed.connect(_on_setting_changed)
	Shell.focus_silently(buttons[0])
	Shell.announce(I18n.t("%s %s Three choices: %s, %s, %s.") % [title_text(), I18n.t(BODY),
		I18n.t(CHOICE_LABELS[0]), I18n.t(CHOICE_LABELS[1]), I18n.t(CHOICE_LABELS[2])])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiStyle.color(&"bg.base"), SCRIM_ALPHA))


## Stores `choice` (and that the question was answered) and closes.
func answer(choice: StringName) -> void:
	if _done:
		return
	_done = true
	var settings: Shell.SettingsScript = Shell.settings()
	if settings != null:
		settings.set_share_play_data(choice)
		settings.set_play_data_asked(true)
	Shell.announce(I18n.t("Play data: %s.") % _choice_text(choice))
	answered.emit(choice)
	queue_free()


## Escape / back: the same as "Level counts only".
func cancel() -> void:
	answer(PlayReport.DETAIL_COUNTS)


func is_open() -> bool:
	return not _done and is_inside_tree()


func _choice_text(choice: StringName) -> String:
	for i: int in CHOICES.size():
		if CHOICES[i][2] == choice:
			return I18n.t(CHOICE_LABELS[i])
	return str(choice)


## "Help test Equilibrium?" in the active language.
static func title_text() -> String:
	return I18n.t(TITLE) % Names.GAME_TITLE


func _build() -> void:
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.name = "ConsentPanel"
	_panel.theme_type_variation = UiStyle.PANEL_CHAMFER
	center.add_child(_panel)

	_column = VBoxContainer.new()
	_column.name = "Column"
	_panel.add_child(_column)

	_title = Label.new()
	_title.name = "ConsentTitle"
	_title.text = title_text()
	_title.theme_type_variation = UiStyle.HEADER_LARGE
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_title)

	_body = Label.new()
	_body.name = "ConsentBody"
	_body.text = I18n.t(BODY)
	_body.theme_type_variation = UiStyle.LABEL_BODY
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll = ScrollContainer.new()
	_body_scroll.name = "Body"
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_scroll.focus_mode = Control.FOCUS_NONE
	_body_scroll.follow_focus = false
	_body_scroll.accessibility_name = I18n.t(BODY)
	_body_scroll.gui_input.connect(_on_body_input)
	_column.add_child(_body_scroll)
	_body_scroll.add_child(_body)

	_row = HFlowContainer.new()
	_row.name = "Choices"
	_column.add_child(_row)
	for i: int in CHOICES.size():
		var entry: Array = CHOICES[i]
		var button: Button = Shell.make_button(I18n.t(CHOICE_LABELS[i]), &"button", I18n.t(CHOICE_DESCRIPTIONS[i]))
		button.remove_meta(Shell.META_FONT)
		button.remove_meta(Shell.META_KIND)
		button.theme_type_variation = &""
		button.name = str(entry[0])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON)
		var choice: StringName = entry[2]
		button.pressed.connect(answer.bind(choice))
		_row.add_child(button)
		buttons.append(button)
	_link_focus()


## Focus stays among the three buttons: arrows and Tab walk them in a ring.
## Up, Down, Tab and Shift+Tab follow the order of the buttons; Left and Right
## follow the drawing, so in a right-to-left language (the row is mirrored)
## Right still moves to the button drawn on the right (spec 15.22, as in
## Shell.link_row).
func _link_focus() -> void:
	var count: int = buttons.size()
	for i: int in count:
		var button: Button = buttons[i]
		var before: Button = buttons[(i - 1 + count) % count]
		var after: Button = buttons[(i + 1) % count]
		var rtl: bool = button.is_layout_rtl()
		# Up / Shift+Tab and Down / Tab: the ring, with Body before the first.
		var up: Control = before
		var down: Control = after
		if body_scrolls() and i == 0:
			up = _body_scroll
		if body_scrolls() and i == count - 1:
			down = _body_scroll
		for side: StringName in [&"focus_neighbor_top", &"focus_previous"]:
			button.set(side, button.get_path_to(up))
		for side: StringName in [&"focus_neighbor_bottom", &"focus_next"]:
			button.set(side, button.get_path_to(down))
		button.focus_neighbor_left = button.get_path_to(after if rtl else before)
		button.focus_neighbor_right = button.get_path_to(before if rtl else after)
	if _body_scroll != null:
		var first: NodePath = _body_scroll.get_path_to(buttons[0])
		var last: NodePath = _body_scroll.get_path_to(buttons[count - 1])
		for side: StringName in [&"focus_neighbor_top", &"focus_previous"]:
			_body_scroll.set(side, last)
		for side: StringName in [&"focus_neighbor_bottom", &"focus_next"]:
			_body_scroll.set(side, first)
		var here: NodePath = NodePath(".")
		_body_scroll.focus_neighbor_left = here
		_body_scroll.focus_neighbor_right = here


func _apply_look() -> void:
	Shell.style_tree(self)
	queue_redraw()


## The height _fit_body() last found for Body (may be negative).
var _body_room_left: float = 0.0


func _fit() -> void:
	if _panel == null:
		return
	var view: Vector2 = size if size.x > 0.0 else get_viewport_rect().size
	var compact: bool = UiStyle.is_compact(view)
	# Compact: a slimmer edge, so the full list of what is sent fits 960x540
	# at font scale 2.0 (spec 15.21).
	_fit_with(view, float(UiStyle.SPACE_4), UiStyle.SPACE_3 if compact else UiStyle.SPACE_6)
	var short: bool = _body_room_left < UiStyle.SIZE_TARGET if UiStyle.portrait_form() else body_scrolls() and compact
	if short:
		# A long translation at font scale 2.0: on a 960x540 window the body
		# is one line short, and upright (360x560) the title and the three
		# stacked buttons leave it less than its least height. The gutters
		# and the panel's edge give way (TIGHT).
		_fit_with(view, float(TIGHT), TIGHT, UiStyle.portrait_form())
	queue_redraw()


## _fit() with `gutter` px between the panel and the window and `pad` px
## inside the panel's edge; `close` puts the title, the body and the stacked
## buttons SPACE_1 apart (upright, when nothing else is left to give).
## Upright the gutters at the sides stay SPACE_4 whatever `gutter` is, so
## the panel is never wider than the window - 32 (spec 15.25).
func _fit_with(view: Vector2, gutter: float, pad: int, close: bool = false) -> void:
	var compact: bool = UiStyle.is_compact(view)
	var side: float = maxf(gutter, float(UiStyle.SPACE_4)) if UiStyle.portrait_form() else gutter
	var width: float = minf(float(UiStyle.px(int(PANEL_WIDTH))), view.x - side * 2.0)
	_column.add_theme_constant_override(&"separation", UiStyle.SPACE_1 if close else (UiStyle.SPACE_2 if compact else UiStyle.SPACE_3))
	_row.add_theme_constant_override(&"h_separation", UiStyle.SPACE_2)
	_row.add_theme_constant_override(&"v_separation", UiStyle.SPACE_1 if close else UiStyle.SPACE_2)
	var inner: float = maxf(width - float(pad) * 2.0, 120.0)
	if UiStyle.portrait_form():
		# Upright the three buttons stack, full width, and their text wraps.
		for button: Button in buttons:
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size = Vector2(inner, UiStyle.SIZE_BUTTON)
			button.size = Vector2(inner, button.size.y)
	_title.custom_minimum_size = Vector2(inner, 0.0)
	_body.custom_minimum_size = Vector2(inner, 0.0)
	# Above and below, a panel that is `close` keeps only SPACE_1 of gutter.
	_fit_body(view, inner, float(pad), float(_column.get_theme_constant(&"separation")), float(UiStyle.SPACE_1) if close else gutter)
	var box: StyleBox = _panel.get_theme_stylebox(&"panel")
	if box != null:
		var padded: StyleBox = box.duplicate()
		padded.content_margin_left = pad
		padded.content_margin_right = pad
		padded.content_margin_top = pad
		padded.content_margin_bottom = pad
		_panel.add_theme_stylebox_override(&"panel", padded)


## A wrapped button knows its height only after its first sort at its new
## width: fit again once then (deferred, at most once per frame; a fit that
## changes nothing changes no minimum, so this settles).
func _queue_fit() -> void:
	if _fit_queued:
		return
	_fit_queued = true
	_run_queued_fit.call_deferred()


func _run_queued_fit() -> void:
	_fit_queued = false
	_fit()


## Gives Body the body text's height at `inner` px wide, or the height the
## window leaves (see FIT in the header); when it must scroll, the text
## gives the scroll bar its width.
func _fit_body(view: Vector2, inner: float, pad: float, gap: float, gutter: float) -> void:
	_title.size = Vector2(inner, _title.size.y)
	_body.size = Vector2(inner, _body.size.y)
	_body.custom_minimum_size = Vector2(inner, 0.0)
	var need: float = _wrapped_height(_body)
	_title.theme_type_variation = UiStyle.HEADER_LARGE
	var room: float = _body_room(view, inner, pad, gap, gutter)
	if need > room:
		# Short of room (upright, or a long translation at font scale 2.0
		# on a 960x540 window): a smaller title gives the body lines.
		_title.theme_type_variation = UiStyle.HEADER_SMALL
		room = _body_room(view, inner, pad, gap, gutter)
	_body_room_left = room
	var scrolls: bool = need > room
	if scrolls:
		var bar_width: float = _body_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		_body.custom_minimum_size = Vector2(maxf(inner - bar_width, 60.0), 0.0)
		_body.size = Vector2(_body.custom_minimum_size.x, _body.size.y)
		need = _wrapped_height(_body)
	_body_scroll.custom_minimum_size = Vector2(0.0, maxf(minf(need, room), UiStyle.SIZE_TARGET))
	_set_body_scrolls(scrolls)


## The height left for Body once the title, the buttons, the gaps, the
## panel's padding and the gutters have theirs.
func _body_room(view: Vector2, inner: float, pad: float, gap: float, gutter: float) -> float:
	var title_h: float = _wrapped_height(_title)
	return view.y - gutter * 2.0 - pad * 2.0 - title_h - _choices_height(inner) - gap * 2.0


## True while Body is shorter than its text: it then takes the focus (see
## KEYBOARD in the header).
func body_scrolls() -> bool:
	return _body_scroll != null and _body_scroll.focus_mode != Control.FOCUS_NONE


## Makes Body a focus stop with a focus ring while it scrolls, before the
## three buttons in the Tab and Up/Down order, or takes it out of the order.
func _set_body_scrolls(scrolls: bool) -> void:
	if scrolls == body_scrolls():
		return
	var focused: bool = _body_scroll.has_focus()
	_body_scroll.focus_mode = Control.FOCUS_ALL if scrolls else Control.FOCUS_NONE
	_body_scroll.draw_focus_border = scrolls
	_link_focus()
	if focused and not scrolls:
		Shell.focus_silently(buttons[0])


## Up / Down (and Page Up / Page Down, Home / End) scroll a focused Body;
## Up at the top and Down at the end leave it as focus moves do (the last
## and the first button).
func _on_body_input(event: InputEvent) -> void:
	if not body_scrolls() or not event.is_pressed():
		return
	var bar: VScrollBar = _body_scroll.get_v_scroll_bar()
	var end: int = int(maxf(bar.max_value - bar.page, 0.0))
	var at: int = _body_scroll.scroll_vertical
	var line: int = maxi(_body.get_line_height(), 1)
	var page: int = maxi(int(_body_scroll.size.y) - line, line)
	var to: int = at
	if event.is_action(&"ui_down", true) and at < end:
		to = at + line
	elif event.is_action(&"ui_up", true) and at > 0:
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
	_body_scroll.scroll_vertical = clampi(to, 0, end)
	_body_scroll.accept_event()


## The height `label` needs at its current width. Not
## get_combined_minimum_size(): the Control caches that, and before the
## first sort the cache can still hold the height of a narrower width.
static func _wrapped_height(label: Control) -> float:
	return maxf(label.get_minimum_size().y, label.custom_minimum_size.y)


## The height of the three buttons wrapped into rows `inner` px wide (as the
## HFlowContainer lays them out).
func _choices_height(inner: float) -> float:
	var h_gap: float = float(_row.get_theme_constant(&"h_separation"))
	var v_gap: float = float(_row.get_theme_constant(&"v_separation"))
	var lines: int = 0
	var line_width: float = 0.0
	var line_height: float = 0.0
	var total: float = 0.0
	for button: Button in buttons:
		var size_of: Vector2 = button.get_minimum_size().max(button.custom_minimum_size)
		if button.autowrap_mode != TextServer.AUTOWRAP_OFF:
			size_of = Vector2(inner, _button_height(button, inner))
		if lines == 0 or line_width + h_gap + size_of.x > inner + 0.5:
			if lines > 0:
				total += line_height + v_gap
			lines += 1
			line_width = size_of.x
			line_height = size_of.y
		else:
			line_width += h_gap + size_of.x
			line_height = maxf(line_height, size_of.y)
	return total + line_height


## The height a button whose text wraps takes at `width` px, worked out as
## Button does it (its text wrapped inside its widest box). The button's own
## get_minimum_size() still gives the height of its last width until it is
## shaped again, after the fit.
static func _button_height(button: Button, width: float) -> float:
	var edge: Vector2 = Vector2.ZERO
	for box_name: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box: StyleBox = button.get_theme_stylebox(box_name)
		if box != null:
			edge = edge.max(box.get_minimum_size())
	var text: String = button.atr(button.text)
	var lines: TextParagraph = TextParagraph.new()
	lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	lines.width = maxf(width - edge.x, 1.0)
	lines.add_string(text, button.get_theme_font(&"font"), button.get_theme_font_size(&"font_size"), button.language)
	return maxf(ceilf(lines.get_size().y) + edge.y, button.custom_minimum_size.y)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"share_play_data" or key == &"play_data_asked":
		return
	_panel.remove_theme_stylebox_override(&"panel")
	_apply_look()
	_fit.call_deferred()
