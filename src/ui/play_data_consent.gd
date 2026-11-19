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
## minimum size fits the panel again (deferred, once per frame).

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
		for side: StringName in [&"focus_neighbor_top", &"focus_previous"]:
			button.set(side, button.get_path_to(before))
		for side: StringName in [&"focus_neighbor_bottom", &"focus_next"]:
			button.set(side, button.get_path_to(after))
		button.focus_neighbor_left = button.get_path_to(after if rtl else before)
		button.focus_neighbor_right = button.get_path_to(before if rtl else after)


func _apply_look() -> void:
	Shell.style_tree(self)
	queue_redraw()


func _fit() -> void:
	if _panel == null:
		return
	var view: Vector2 = size if size.x > 0.0 else get_viewport_rect().size
	var compact: bool = UiStyle.is_compact(view)
	var gutter: float = float(UiStyle.SPACE_4)
	var width: float = minf(float(UiStyle.px(int(PANEL_WIDTH))), view.x - gutter * 2.0)
	# Compact: a slimmer edge, so the full list of what is sent fits 960x540
	# at font scale 2.0 (spec 15.21).
	var pad: int = UiStyle.SPACE_3 if compact else UiStyle.SPACE_6
	_column.add_theme_constant_override(&"separation", UiStyle.SPACE_2 if compact else UiStyle.SPACE_3)
	_row.add_theme_constant_override(&"h_separation", UiStyle.SPACE_2)
	_row.add_theme_constant_override(&"v_separation", UiStyle.SPACE_2)
	var inner: float = maxf(width - float(pad) * 2.0, 120.0)
	if UiStyle.portrait_form():
		# Upright the three buttons stack, full width, and their text wraps.
		for button: Button in buttons:
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size = Vector2(inner, UiStyle.SIZE_BUTTON)
			button.size = Vector2(inner, button.size.y)
	_title.custom_minimum_size = Vector2(inner, 0.0)
	_body.custom_minimum_size = Vector2(inner, 0.0)
	_fit_body(view, inner, float(pad), float(_column.get_theme_constant(&"separation")), gutter)
	var box: StyleBox = _panel.get_theme_stylebox(&"panel")
	if box != null:
		var padded: StyleBox = box.duplicate()
		padded.content_margin_left = pad
		padded.content_margin_right = pad
		padded.content_margin_top = pad
		padded.content_margin_bottom = pad
		_panel.add_theme_stylebox_override(&"panel", padded)
	queue_redraw()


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
	var title_h: float = _wrapped_height(_title)
	var room: float = view.y - gutter * 2.0 - pad * 2.0 - title_h - _choices_height(inner) - gap * 2.0
	var need: float = _wrapped_height(_body)
	if need > room:
		var bar_width: float = _body_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		_body.custom_minimum_size = Vector2(maxf(inner - bar_width, 60.0), 0.0)
		_body.size = Vector2(_body.custom_minimum_size.x, _body.size.y)
		need = _wrapped_height(_body)
	_body_scroll.custom_minimum_size = Vector2(0.0, maxf(minf(need, room), UiStyle.SIZE_TARGET))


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


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if key == &"share_play_data" or key == &"play_data_asked":
		return
	_panel.remove_theme_stylebox_override(&"panel")
	_apply_look()
	_fit.call_deferred()
