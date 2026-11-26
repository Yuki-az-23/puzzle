extends Control
## Title screen: the game name, a one-line pitch and the main menu, in the
## Synth Console look (visual style spec, section 4.1; spec 15.15).
##
## Play continues at the highest unlocked level that has a level file (the
## level select opens instead when there is none). Quit is shown on desktop
## builds only. On Safari (web) a note recommends another browser; it never
## blocks the game and can be dismissed.
##
## PLAY DATA (spec 15.21, 15.28 4.4): on the web version, while
## PlayDataConsent.mode_to_ask() names a question (never asked: "Help test
## ...?"; then the 16-and-over question, then the new Detailed terms), the
## card (src/ui/play_data_consent.gd) opens over the menu and takes the
## focus. After an answer the title asks mode_to_ask() again and opens the
## next card when there is one (age first, then terms). show_consent(mode)
## opens a card at any time (tests, screenshots; MODE_NONE: the question
## mode_to_ask() names, else the choices); consent_dialog() returns it while
## it is open. Escape / back gives the card's least answer (handle_back(),
## PlayDataConsent.cancel()). While it is open the menu buttons under it
## are disabled and out of the focus chain (menu_blocked()), and their
## handlers do nothing: on the web, godot-aria's hidden HTML copy of a
## button can still emit `pressed`, so the question stays modal for screen
## reader users too. Answering restores them. A "No" to the age question
## from a player who shared asks the server to delete what this browser
## sent; the card is gone when the answer comes, so the title says it when
## that delete did not reach the server (PlayDataConsent.AGE_DELETE_FAILED;
## PlayTelemetry sends it again by itself).
##
## LANGUAGE (spec 15.22): a bar of flags (LanguagePicker, collapsible form)
## sits centred at the bottom edge, outside the menu panel, pinned left to
## right in Hebrew. Collapsed it is one button, the active flag; pressing it
## opens the seven flags in place, and a pick folds it back. It opens by itself
## on the first title of a launch for LanguagePicker.FIRST_SHOW_SECONDS. The
## fit counts it: the frame's bottom margin keeps the panel above the bar,
## and the browser note sits above it too. Down from the last menu button
## (the last of the secondary row in the menu row tier) goes to the bar, Up
## from any bar button back to it; Left / Right move along the open row.
## Escape folds an open bar (handle_back()). The play data question blocks
## it with the menu. After a language change Main reopens this screen and
## calls focus_language_picker(), which focuses the folded bar.
##
## LOOK
##   Everything comes from the UiStyle Theme that Main sets (type variations,
##   chamfered boxes, the focus ring) and from UiStyle colour tokens, so high
##   contrast, the colour-blind modes and the font scale follow live. The menu
##   panel ("MenuPanel", PANEL_CHAMFER) carries a PanelTrace on top: faint
##   static scanlines and two lit accent traces along its cut corners, with a
##   signal LED at the end of the top one. The traces and the LED breathe
##   with UiStyle.glow_level() (one slow breath per half music phrase, never a
##   flash). The operator tiles are lit sockets in their operator colour.
##
## The background (a faint grid with particles drifting along its lines, and
## static scanlines) is drawn in code. It stands still when reduced motion is
## on, and then the glow and the scanlines are left out (design call 2: glow
## is decoration, so reduced motion drops it); in high contrast the
## particles, glow and scanlines are left out.
##
## The key hint under the menu names the keys as they are bound right now:
## "KeyHintCaps" draws them as keycaps (key_hint_caps_text()); its
## accessibility_name is the same sentence as plain text (key_hint_text()).
## It follows rebinding. While key hints are hidden (a touch phone with no
## key pressed yet; KeyHints, spec 15.23) the whole line is hidden, and it
## comes back with the first key press (KeyHints.changed); meanwhile the
## entry announcement (entry_announcement()) ends with key_hint_text().
##
## FIT (windows below 1280x720 are compact, UiStyle.is_compact(); spec
## 15.16; visual style spec 4.1 "As built" and 5.4): the title screen never
## scrolls. _fit_compact() tries these tiers in order and keeps the first one
## whose panel fits the window's height (fit_tier, FIT_*):
##   FIT_NORMAL      gaps SPACE_3 (SPACE_2 compact), the panel SPACE_3 (SPACE_1
##                   compact) from the window edge;
##   FIT_TIGHT       gaps SPACE_1, the panel SPACE_1 from the edge with
##                   SPACE_3 / SPACE_2 padding, and the pitch and the key hint
##                   wrap as wide as PITCH_WIDTH x font scale (never less
##                   than PITCH_WIDTH; or the window) allows, so they take
##                   fewer lines;
##   FIT_TITLE_STEP  the game name at the "title" step instead of "display";
##   FIT_NO_DECOR    the operator tiles, the rule and the subtitle ("Quantum
##                   Equilibrium State of Notion") are hidden (decoration);
##   FIT_HEADING     the game name at the "heading" step;
##   FIT_MENU_ROW    Level select, Settings and Quit side by side in one row
##                   ("MenuRow") under Play, when they fit the column's width
##                   (Up/Down still walk the menu in order, Left/Right walk
##                   the row; a focused button keeps the focus).
## With these, the menu fits 1280x720 and 960x540 at every font scale (0.8
## to 2.0). Buttons stay at least 44 px tall and no text goes below
## MIN_TEXT_PX. The ScrollContainer stays as a safety net only (it scrolls
## only vertically, and follows the focus). On every window the panel keeps
## inside the window's width: the title's type shrinks further until it fits
## on one line, and the pitch wraps narrower than PITCH_WIDTH when it must.
##
## PORTRAIT (spec 15.25, UiStyle.portrait_form(); Main reopens the screen
## when the form flips): the same tiers, with the menu min(MENU_WIDTH, the
## room inside the panel) wide (portrait_menu_width()), so it fits a 360 px
## wide window; at font scale 1.0 it fits 360x560 and up without
## scrolling; above 1.0 the ScrollContainer may scroll (spec 15.25 allows a
## page scroll there). The language bar's flags grow less with the font
## scale so the open row fits the window (LanguagePicker.max_row_width).
## The browser note stacks its Dismiss button under its text (one line,
## never wrapped: its one-word label keeps its width), is
## NOTE_PORTRAIT_SHARE of the window high at most (its text scrolls inside
## "NoteScroll" beyond that) and, while shown, its height is kept free under
## the panel (the frame's bottom margin), so the menu never sits under it.
## The stars line wraps when it is wider than the panel's room
## (_fit_stars_label()), and the fit measures the wrapping texts at their
## new width (_needed_height() clears the cached minimum sizes upright).
## The play data question survives a flip: reload_params() carries it
## ({"consent": true, "consent_mode": its mode, "consent_age_for": the
## choice its age question waits for, if any}) and setup() opens it again.
## focus_default() (Main, after a flip) puts the focus on the question's
## default button while it is open, else on Play.

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")

const GAME_NAME: String = Names.GAME_TITLE
const GAME_SUBTITLE: String = Names.GAME_SUBTITLE
## The pitch line; %s is Names.EQUILIBRIUM (filled after translation).
const PITCH: String = "Place operators, send the pulse, and steer chaos into %s."
const NOTE_SAFARI: String = "Safari has known WebGL 2 problems and supports single-finger touch only. The game still runs, but Chrome, Firefox or Edge will give you a smoother experience."
const NOTE_IOS: String = "On iPhone and iPad every browser uses Safari's engine, which has known WebGL 2 problems and supports single-finger touch only. The game still runs; a desktop browser gives the smoothest experience."
const NOTE_SECTION: String = "web"
const NOTE_KEY: String = "browser_note_dismissed"

const MENU_WIDTH: float = 360.0
const PITCH_WIDTH: float = 600.0
## Upright, the browser note is at most this share of the window's height.
const NOTE_PORTRAIT_SHARE: float = 0.45

## Fit tiers of _fit_compact() (see FIT in the header), in the order tried.
const FIT_NORMAL: int = 0
const FIT_TIGHT: int = 1
const FIT_TITLE_STEP: int = 2
const FIT_NO_DECOR: int = 3
const FIT_HEADING: int = 4
const FIT_MENU_ROW: int = 5

const GRID_STEP: float = 64.0
const DRIFT_COUNT: int = 18
const DRIFT_RADIUS: float = 9.0

var _scroll: ScrollContainer = null
var _frame: MarginContainer = null
var _title: Label = null
var _pitch: Label = null
var _subtitle: Label = null
var _column: VBoxContainer = null
var _menu: VBoxContainer = null
var _menu_row: HBoxContainer = null
var _panel: PanelContainer = null
var _trace: PanelTrace = null
var _play_button: Button = null
var _level_select_button: Button = null
var _settings_button: Button = null
var _quit_button: Button = null
var _dismiss_button: Button = null
var _note_panel: PanelContainer = null
var _note_label: Label = null
## Upright only: the note's text scrolls in here when it is too tall.
var _note_scroll: ScrollContainer = null
var _stars_label: Label = null
var _star_icon: Shell.StarRow = null
var _key_hint_caps: RichTextLabel = null
var _tile_row: HBoxContainer = null
var _rule: HSeparator = null
var _tiles: Array[PanelContainer] = []
var _tile_labels: Array[Label] = []
var _consent: PlayDataConsent = null
## The seven flags in a bar at the bottom edge (spec 15.22).
var language_picker: LanguagePicker = null

## The fit tier _fit_compact() chose last (FIT_*; see the header).
var fit_tier: int = FIT_NORMAL

## Level the Play button starts (0: open the level select instead).
var _continue_level: int = 0
## The play data question was open when the screen was reopened (setup()).
var _reopen_consent: bool = false
var _reopen_mode: StringName = &""
var _reopen_age_for: StringName = &""

var _drift_pos: PackedVector2Array = PackedVector2Array()
var _drift_dir: PackedVector2Array = PackedVector2Array()
var _drift_speed: PackedFloat32Array = PackedFloat32Array()
var _drift_type: PackedInt32Array = PackedInt32Array()
var _drift_area: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh_progress()
	_apply_settings()
	resized.connect(_seed_drift)
	resized.connect(_fit_compact)
	_fit_compact()
	_seed_drift()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
		settings_node.key_bindings_changed.connect(_on_bindings_changed)
	(KeyHints.shared() as KeyHints).changed.connect(_on_key_hints_changed)
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.progress_changed.connect(_refresh_progress)
	Shell.focus_silently(_play_button)
	Shell.announce(entry_announcement())
	language_picker.start_first_show()
	if _reopen_consent:
		show_consent(_reopen_mode, _reopen_age_for)
	elif PlayDataConsent.should_ask():
		show_consent()


## Main calls it before the screen enters the tree: {"consent": true}
## reopens the play data question (a layout flip while it was open), with
## "consent_mode" and "consent_age_for" (see PLAY DATA in the header).
func setup(params: Dictionary) -> void:
	_reopen_consent = bool(params.get("consent", false))
	_reopen_mode = StringName(str(params.get("consent_mode", "")))
	if _reopen_mode not in [PlayDataConsent.MODE_CHOICES, PlayDataConsent.MODE_AGE, PlayDataConsent.MODE_TERMS]:
		_reopen_mode = PlayDataConsent.MODE_NONE
	_reopen_age_for = StringName(str(params.get("consent_age_for", "")))


## What Main reopens this screen with (a layout flip, a language change):
## the open play data question stays open until it is answered.
func reload_params() -> Dictionary:
	var dialog: PlayDataConsent = consent_dialog()
	if dialog == null:
		return {}
	var params: Dictionary = {"consent": true, "consent_mode": String(dialog.mode)}
	if dialog.age_for != &"":
		params["consent_age_for"] = String(dialog.age_for)
	return params


## The default focus (Main, after a layout flip): the play data question's
## default button while it is open, else Play.
func focus_default() -> void:
	var dialog: PlayDataConsent = consent_dialog()
	if dialog != null and not dialog.buttons.is_empty():
		dialog.focus_default()
	elif _play_button != null:
		Shell.focus_silently(_play_button)


## What the title says when it opens. While key hints are hidden (a touch
## phone, spec 15.23) the KeyHintCaps line is hidden, and with it the only
## node that carries key_hint_text(); the announcement then ends with that
## sentence, so a screen reader still hears it.
func entry_announcement() -> String:
	var text: String = I18n.t("%s. %s. Title screen. %s") % [GAME_NAME, GAME_SUBTITLE, _play_button.accessibility_name]
	if not Keycap.hints_shown():
		text = "%s %s" % [text, key_hint_text()]
	return text


## Opens a play data question over the menu (see PLAY DATA in the header)
## and returns it; the open one when it is already open. `mode` is one of
## PlayDataConsent's MODE_ constants (MODE_NONE: the card picks); `age_for`
## opens the choices card at its age question for that choice.
func show_consent(mode: StringName = &"", age_for: StringName = &"") -> PlayDataConsent:
	if consent_dialog() != null:
		return _consent
	_consent = PlayDataConsent.new()
	_consent.mode = mode
	_consent.age_for = age_for
	_consent.answered.connect(_on_consent_answered)
	var driver: PlayTelemetry = get_tree().get_first_node_in_group(PlayTelemetry.GROUP) as PlayTelemetry if is_inside_tree() else null
	if driver != null and not driver.delete_finished.is_connected(_on_play_delete_finished):
		driver.delete_finished.connect(_on_play_delete_finished)
	add_child(_consent)
	_block_menu(true)
	return _consent


## True while the menu under the play data question takes no input.
func menu_blocked() -> bool:
	return consent_dialog() != null


## The buttons of the menu (and the browser note's dismiss button).
func _menu_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for button: Button in [_play_button, _level_select_button, _settings_button, _quit_button, _dismiss_button]:
		if button != null:
			list.append(button)
	return list


func _block_menu(blocked: bool) -> void:
	for button: Button in _menu_buttons():
		button.disabled = blocked
		button.focus_mode = Control.FOCUS_NONE if blocked else Control.FOCUS_ALL
	if language_picker != null:
		language_picker.set_blocked(blocked)


## The play data question while it is open, else null.
func consent_dialog() -> PlayDataConsent:
	if _consent != null and is_instance_valid(_consent) and _consent.is_open():
		return _consent
	return null


## Escape / back: answers an open play data question with the least it
## offers ("Level counts only", "No" to the age question, "Keep what I share
## now"; PlayDataConsent.cancel()), or folds an open language bar (focus
## on its button when the focus was in it). Main calls it before its own
## back handling.
func handle_back() -> bool:
	var dialog: PlayDataConsent = consent_dialog()
	if dialog != null:
		dialog.cancel()
		return true
	if language_picker != null and language_picker.is_open():
		var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		language_picker.collapse(focused != null and language_picker.is_ancestor_of(focused))
		return true
	return false


func _process(delta: float) -> void:
	var count: int = _drift_pos.size()
	var margin: float = DRIFT_RADIUS * 2.0
	for i: int in count:
		var pos: Vector2 = _drift_pos[i] + _drift_dir[i] * _drift_speed[i] * delta
		if pos.x > _drift_area.x + margin:
			pos.x = -margin
		elif pos.x < -margin:
			pos.x = _drift_area.x + margin
		if pos.y > _drift_area.y + margin:
			pos.y = -margin
		elif pos.y < -margin:
			pos.y = _drift_area.y + margin
		_drift_pos[i] = pos
	queue_redraw()
	if _trace != null:
		_trace.queue_redraw()


func _draw() -> void:
	var hc: bool = Shell.is_high_contrast()
	var grid_color: Color = Shell.color(&"grid")
	# One pixel in high contrast too: the grid token is already strong there,
	# and the backdrop must not compete with the panel.
	var width: float = 1.0
	var offset: Vector2 = _grid_offset()
	var x: float = offset.x
	while x <= size.x:
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), grid_color, width)
		x += GRID_STEP
	var y: float = offset.y
	while y <= size.y:
		draw_line(Vector2(0.0, y), Vector2(size.x, y), grid_color, width)
		y += GRID_STEP
	if hc:
		return
	UiStyle.draw_scanlines(self, Rect2(Vector2.ZERO, size))
	for i: int in _drift_pos.size():
		var fill: Color = Color(Shell.particle_color(_drift_type[i]), 0.42)
		Shell.draw_particle(self, _drift_type[i], _drift_pos[i], DRIFT_RADIUS, fill)


## "Move with the arrow keys, W A S D or Tab. Select with Enter or Space.",
## with the keys the player has bound.
static func key_hint_text() -> String:
	var bindings: KeyBindings = KeyBindings.active()
	var move: String = KeyBindings.join_labels(PackedStringArray([I18n.t("the arrow keys"), bindings.move_cluster_text(), "Tab"]))
	return I18n.t("Move with %s. Select with %s.") % [move, bindings.describe(KeyBindings.ACCEPT)]


## key_hint_text() with every key name as a keycap token (Keycap.cap_token());
## Keycap.plain_text() of it is key_hint_text().
static func key_hint_caps_text() -> String:
	var bindings: KeyBindings = KeyBindings.active()
	var cluster: PackedStringArray = PackedStringArray()
	for text: String in bindings.custom_labels(KeyBindings.MOVE_CLUSTER):
		cluster.append(Keycap.cap_token(text))
	var accept: PackedStringArray = PackedStringArray()
	for text: String in bindings.labels_for(KeyBindings.ACCEPT):
		accept.append(Keycap.cap_token(text))
	var move: String = KeyBindings.join_labels(PackedStringArray([I18n.t("the arrow keys"), " ".join(cluster), Keycap.cap_token("Tab")]))
	return I18n.t("Move with %s. Select with %s.") % [move, KeyBindings.join_labels(accept)]


## True when `user_agent` is Safari itself (not a Chromium or Firefox browser
## that merely mentions Safari in its user agent).
static func is_safari_user_agent(user_agent: String) -> bool:
	var lower: String = user_agent.to_lower()
	if not lower.contains("safari"):
		return false
	for other: String in ["chrome", "chromium", "crios", "fxios", "edg", "opr", "android"]:
		if lower.contains(other):
			return false
	return true


## The browser recommendation for `user_agent` (spec 13.1), "" when none is
## needed.
static func browser_note(user_agent: String) -> String:
	var lower: String = user_agent.to_lower()
	if lower.contains("iphone") or lower.contains("ipad") or lower.contains("ipod"):
		return I18n.t(NOTE_IOS)
	if is_safari_user_agent(user_agent):
		return I18n.t(NOTE_SAFARI)
	return ""


## Shows the browser note with `text` ("" hides it). Called at startup on web;
## public so the note can be checked without a browser.
func show_browser_note(text: String) -> void:
	_note_panel.visible = not text.is_empty()
	_note_label.text = text
	_link_focus()
	if UiStyle.portrait_form():
		_fit_compact.call_deferred()


## A Theme-styled label: `variation` is a UiStyle LABEL_* / HEADER_* name.
static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


## A Shell button (sounds, accessibility, 44 px target) that takes its look
## from the Theme variation `variation` ("" = plain Button) instead of the
## Shell kit's per-node overrides.
static func _button(text: String, variation: StringName, description: String) -> Button:
	var button: Button = Shell.make_button(text, &"button", description)
	button.remove_meta(Shell.META_FONT)
	button.remove_meta(Shell.META_KIND)
	button.theme_type_variation = variation
	var tall: bool = variation == UiStyle.BUTTON_PRIMARY
	button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON_PRIMARY if tall else UiStyle.SIZE_BUTTON)
	# Upright a label that is wider than the menu wraps instead of widening
	# the panel past the window (spec 15.25).
	if UiStyle.portrait_form():
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button


func _build() -> void:
	# The menu is centred while it fits. At large font scales it can be taller
	# than the window; then it scrolls, and the focused button stays in view.
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)

	var frame: MarginContainer = MarginContainer.new()
	frame.name = "Frame"
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		frame.add_theme_constant_override(side, UiStyle.SPACE_3)
	center.add_child(frame)
	_frame = frame

	_panel = PanelContainer.new()
	_panel.name = "MenuPanel"
	_panel.theme_type_variation = UiStyle.PANEL_CHAMFER
	frame.add_child(_panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	_panel.add_child(column)
	_column = column

	var tile_row: HBoxContainer = HBoxContainer.new()
	tile_row.name = "OperatorRow"
	tile_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tile_row.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	column.add_child(tile_row)
	_tile_row = tile_row
	# The operators keep their key order (1 to 4) in every language.
	tile_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for op_type: int in GameTypes.OP_SYMBOLS.size():
		var tile: PanelContainer = PanelContainer.new()
		tile.name = "Operator_%d" % op_type
		tile.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TARGET)
		var symbol: Label = _label(GameTypes.op_symbol(op_type), UiStyle.LABEL_NUMERIC_LARGE)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_child(symbol)
		tile_row.add_child(tile)
		_tiles.append(tile)
		_tile_labels.append(symbol)

	var title: Label = _label(GAME_NAME, UiStyle.HEADER_DISPLAY)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_title = title

	# The subtitle is decoration: it goes with the tiles and the rule when
	# the window is short (FIT_NO_DECOR), and it wraps like the pitch.
	var subtitle: Label = _label(GAME_SUBTITLE, UiStyle.LABEL_MUTED)
	subtitle.name = "Subtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.custom_minimum_size = Vector2(PITCH_WIDTH, 0.0)
	column.add_child(subtitle)
	_subtitle = subtitle

	var pitch: Label = _label(I18n.t(PITCH) % Names.EQUILIBRIUM, UiStyle.LABEL_MUTED)
	pitch.name = "Pitch"
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Wraps inside the panel instead of widening it past the window.
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pitch.custom_minimum_size = Vector2(PITCH_WIDTH, 0.0)
	column.add_child(pitch)
	_pitch = pitch

	var menu: VBoxContainer = VBoxContainer.new()
	menu.name = "Menu"
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.custom_minimum_size = Vector2(MENU_WIDTH, 0.0)
	menu.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	column.add_child(menu)
	_menu = menu

	_play_button = _button(I18n.t("Play"), UiStyle.BUTTON_PRIMARY, "")
	_play_button.name = "PlayButton"
	_play_button.pressed.connect(_on_play)
	menu.add_child(_play_button)

	_level_select_button = _button(I18n.t("Level select"), &"", I18n.t("Choose any unlocked level."))
	_level_select_button.name = "LevelSelectButton"
	_level_select_button.pressed.connect(_on_level_select)
	menu.add_child(_level_select_button)

	_settings_button = _button(I18n.t("Settings"), &"", I18n.t("Accessibility, audio and progress settings."))
	_settings_button.name = "SettingsButton"
	_settings_button.pressed.connect(_on_settings)
	menu.add_child(_settings_button)

	_quit_button = _button(I18n.t("Quit"), &"", I18n.t("Closes the game."))
	_quit_button.name = "QuitButton"
	_quit_button.pressed.connect(_on_quit)
	_quit_button.visible = not OS.has_feature("web") and not OS.has_feature("mobile")
	menu.add_child(_quit_button)

	# FIT_MENU_ROW puts the three secondary buttons in here (see the header).
	_menu_row = HBoxContainer.new()
	_menu_row.name = "MenuRow"
	_menu_row.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	_menu_row.visible = false
	menu.add_child(_menu_row)

	var rule: HSeparator = HSeparator.new()
	rule.name = "Rule"
	column.add_child(rule)
	_rule = rule

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.name = "StarsRow"
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	column.add_child(stars_row)
	_star_icon = Shell.StarRow.new()
	_star_icon.total = 1
	_star_icon.earned = 1
	_star_icon.base_size = float(UiStyle.TYPE_SCALE[&"label"][0])
	_star_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stars_row.add_child(_star_icon)
	_stars_label = _label("", UiStyle.LABEL_NUMERIC)
	_stars_label.name = "StarsLabel"
	stars_row.add_child(_stars_label)

	_key_hint_caps = Keycap.make_rich_label(_step_px(&"caption"))
	_key_hint_caps.name = "KeyHintCaps"
	_key_hint_caps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_hint_caps.custom_minimum_size = Vector2(MENU_WIDTH, 0.0)
	column.add_child(_key_hint_caps)

	# Last child of the panel, so it draws over the column (it takes no input).
	_trace = PanelTrace.new()
	_trace.name = "PanelTrace"
	_panel.add_child(_trace)

	language_picker = LanguagePicker.new()
	language_picker.name = "LanguageBar"
	language_picker.collapsible = true
	# The flags keep their order in a right-to-left language too.
	language_picker.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(language_picker)
	language_picker.open_changed.connect(_on_bar_open_changed)
	language_picker.minimum_size_changed.connect(_place_bar)
	_place_bar()

	_build_note()
	_fill_key_hint()
	_link_focus()


## Picks the first fit tier (see FIT in the header) whose panel fits the
## window's height, and keeps the panel inside the window's width.
func _fit_compact() -> void:
	var view: Vector2 = get_viewport_rect().size if size.x < 1.0 else size
	if UiStyle.portrait_form():
		language_picker.max_row_width = view.x - float(UiStyle.SPACE_2 * 2)
		_fit_note(view)
	var tier: int = FIT_NORMAL
	while true:
		var width: float = _apply_fit(view, tier)
		var last: bool = tier >= FIT_MENU_ROW or (tier == FIT_HEADING and not _row_fits(width))
		if last or _needed_height(width, tier >= FIT_MENU_ROW) <= view.y + 0.5:
			break
		tier += 1
	fit_tier = tier
	_set_menu_row(tier >= FIT_MENU_ROW)


## Applies fit tier `tier` for a window of `view`; returns the width the
## column will get (for _needed_height()).
func _apply_fit(view: Vector2, tier: int) -> float:
	var compact: bool = UiStyle.is_compact(view)
	var tight: bool = tier >= FIT_TIGHT
	var edge: int = UiStyle.SPACE_1 if compact or tight else UiStyle.SPACE_3
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top"]:
		_frame.add_theme_constant_override(side, edge)
	# The language bar at the bottom edge: the panel stays above it (and,
	# upright, above the browser note).
	_frame.add_theme_constant_override(&"margin_bottom", edge + bar_room() + note_room())
	var gap: int = UiStyle.SPACE_1 if tight else (UiStyle.SPACE_2 if compact else UiStyle.SPACE_3)
	_column.add_theme_constant_override(&"separation", gap)
	if tight:
		var padded: StyleBox = UiStyle.panel_box(&"panel")
		padded.content_margin_left = float(UiStyle.SPACE_3)
		padded.content_margin_right = float(UiStyle.SPACE_3)
		padded.content_margin_top = float(UiStyle.SPACE_2)
		padded.content_margin_bottom = float(UiStyle.SPACE_2)
		_panel.add_theme_stylebox_override(&"panel", padded)
	else:
		_panel.remove_theme_stylebox_override(&"panel")
	_tile_row.visible = tier < FIT_NO_DECOR
	_rule.visible = tier < FIT_NO_DECOR
	_subtitle.visible = tier < FIT_NO_DECOR
	# The room inside the panel, less a scroll bar's width.
	var box: StyleBox = _panel.get_theme_stylebox(&"panel")
	var room: float = view.x - 2.0 * float(edge) - (box.get_minimum_size().x if box != null else 0.0) - float(UiStyle.SPACE_3)
	# Never narrower than at font scale 1.0: at 0.8 a narrower column wraps
	# the pitch onto more lines and makes the panel taller (Russian, 960x540).
	var text_width: float = PITCH_WIDTH * (maxf(1.0, UiStyle.font_scale()) if tight else 1.0)
	var wrap_width: float = minf(text_width, maxf(120.0, room))
	_pitch.custom_minimum_size = Vector2(wrap_width, 0.0)
	_subtitle.custom_minimum_size = Vector2(wrap_width, 0.0)
	_key_hint_caps.custom_minimum_size = Vector2(wrap_width if tight else minf(MENU_WIDTH, wrap_width), 0.0)
	if UiStyle.portrait_form():
		_menu.custom_minimum_size = Vector2(portrait_menu_width(room), 0.0)
		_fit_stars_label(room)
	_title.remove_theme_font_size_override(&"font_size")
	if tier >= FIT_HEADING:
		_title.add_theme_font_size_override(&"font_size", UiStyle.type_px(&"heading"))
	elif tier >= FIT_TITLE_STEP:
		_title.add_theme_font_size_override(&"font_size", UiStyle.type_px(&"title"))
	var font: Font = _title.get_theme_font(&"font")
	var px: int = _title.get_theme_font_size(&"font_size")
	var wide: float = font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	if wide > room and room > 0.0:
		_title.add_theme_font_size_override(&"font_size", maxi(UiStyle.MIN_TEXT_PX, floori(float(px) * room / wide * 0.98)))
	var width: float = 0.0
	for child: Node in _column.get_children():
		var part: Control = child as Control
		if part != null and part.visible and part != _pitch and part != _subtitle and part != _key_hint_caps:
			width = maxf(width, part.get_combined_minimum_size().x)
	return maxf(width, maxf(_pitch.custom_minimum_size.x, _key_hint_caps.custom_minimum_size.x))


## Upright: the stars line wraps when it is wider than `room` beside its
## star (a long translation at a large font scale, e.g. Hebrew at 360 wide
## and font scale 2.0), so the panel never gets wider than the window.
func _fit_stars_label(room: float) -> void:
	var font: Font = _stars_label.get_theme_font(&"font")
	var px: int = _stars_label.get_theme_font_size(&"font_size")
	var natural: float = font.get_string_size(_stars_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var row: HBoxContainer = _stars_label.get_parent() as HBoxContainer
	var beside: float = _star_icon.get_combined_minimum_size().x + float(row.get_theme_constant(&"separation") if row != null else 0)
	var avail: float = floorf(room - beside)
	var wrap: bool = natural > avail + 0.5 and avail > 0.0
	_stars_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	_stars_label.custom_minimum_size = Vector2(avail if wrap else 0.0, 0.0)


## The menu's width upright: MENU_WIDTH, or the room inside the panel
## (`room`, as _apply_fit() measures it) when that is narrower.
static func portrait_menu_width(room: float) -> float:
	return floorf(minf(MENU_WIDTH, maxf(UiStyle.SIZE_TARGET, room)))


## The secondary menu buttons that are shown (Quit is desktop-only).
func _secondary_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for button: Button in [_level_select_button, _settings_button, _quit_button]:
		if button.visible:
			buttons.append(button)
	return buttons


## True when the secondary buttons fit side by side in a column `width` wide.
func _row_fits(width: float) -> bool:
	var total: float = 0.0
	var buttons: Array[Button] = _secondary_buttons()
	for button: Button in buttons:
		total += _one_line_width(button)
	total += float(maxi(0, buttons.size() - 1) * _menu_row.get_theme_constant(&"separation"))
	return total <= width + 0.5


## The width `button` needs to show its text on one line (its minimum width;
## a wrapping button upright measures its text, since its minimum ignores it).
static func _one_line_width(button: Button) -> float:
	var least: float = button.get_combined_minimum_size().x
	if button.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return least
	var font: Font = button.get_theme_font(&"font")
	var box: StyleBox = button.get_theme_stylebox(&"normal")
	var text_width: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, button.get_theme_font_size(&"font_size")).x
	return maxf(least, ceilf(text_width) + (box.get_minimum_size().x if box != null else 0.0))


## The menu's height: Play over the secondary buttons, in a column or (with
## `row`) side by side.
func _menu_height(row: bool) -> float:
	var gap: float = float(_menu.get_theme_constant(&"separation"))
	var height: float = _play_button.get_combined_minimum_size().y
	var buttons: Array[Button] = _secondary_buttons()
	if buttons.is_empty():
		return height
	var tallest: float = 0.0
	for button: Button in buttons:
		var h: float = button.get_combined_minimum_size().y
		tallest = maxf(tallest, h)
		if not row:
			height += h + gap
	return height + (tallest + gap if row else 0.0)


## Moves the secondary buttons into MenuRow (`row`) or back into the menu
## column, keeping the keyboard focus where it was.
func _set_menu_row(row: bool) -> void:
	if _menu_row.visible == row:
		return
	var viewport: Viewport = get_viewport()
	var focused: Control = viewport.gui_get_focus_owner() if viewport != null else null
	var buttons: Array[Button] = [_level_select_button, _settings_button, _quit_button]
	for i: int in buttons.size():
		var button: Button = buttons[i]
		button.reparent(_menu_row if row else _menu, false)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if row else Control.SIZE_FILL
		if not row:
			_menu.move_child(button, i + 1)
	_menu_row.visible = row
	_link_focus()
	if focused != null and focused in buttons:
		Shell.focus_silently(focused)


## The height the scroll's content needs when the column is `width` wide
## (`row`: the secondary buttons side by side): the frame margins, the
## panel's padding, the visible parts and the gaps.
func _needed_height(width: float, row: bool) -> float:
	# The wrapping parts take their height from their width: give them the
	# width the column will give them (the container lays them out again).
	# A Control caches its combined minimum size, and a resize alone does
	# not clear that cache, so a label that was wider before reports the
	# line count of its old width. Upright that undercounts the pitch (360x560
	# with key hints hidden scrolled by 15 px at font scale 1.0), so the
	# cache is cleared there. Landscape keeps the measurement its fit tiers
	# were tuned with (spec 15.25: no landscape layout value changes).
	var fresh: bool = UiStyle.portrait_form()
	for part: Control in [_pitch, _subtitle, _key_hint_caps]:
		part.size = Vector2(width, part.size.y)
		if fresh:
			part.update_minimum_size()
	var total: float = 0.0
	var count: int = 0
	for child: Node in _column.get_children():
		var part: Control = child as Control
		if part == null or not part.visible:
			continue
		total += _menu_height(row) if part == _menu else part.get_combined_minimum_size().y
		count += 1
	total += float(maxi(0, count - 1) * _column.get_theme_constant(&"separation"))
	var box: StyleBox = _panel.get_theme_stylebox(&"panel")
	total += box.get_minimum_size().y if box != null else 0.0
	return total + float(_frame.get_theme_constant(&"margin_top") + _frame.get_theme_constant(&"margin_bottom"))


## The size of a TYPE_SCALE step at font scale 1.0 (Keycap scales it).
static func _step_px(step: StringName) -> int:
	var spec: Array = UiStyle.TYPE_SCALE[step]
	var px: int = spec[0]
	return px


func _build_note() -> void:
	_note_panel = PanelContainer.new()
	_note_panel.name = "BrowserNote"
	_note_panel.theme_type_variation = UiStyle.PANEL_NOTE
	_note_panel.visible = false
	add_child(_note_panel)
	_note_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_note_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Upright the note keeps the 16 px gutter and stacks Dismiss under its
	# text (see PORTRAIT in the header).
	var portrait: bool = UiStyle.portrait_form()
	var side: float = float(UiStyle.SPACE_4 if portrait else UiStyle.SPACE_6)
	_note_panel.offset_left = side
	_note_panel.offset_right = -side
	_note_panel.offset_bottom = -float(UiStyle.SPACE_4 + bar_room())
	_note_panel.offset_top = _note_panel.offset_bottom

	var row: BoxContainer = VBoxContainer.new() if portrait else HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiStyle.SPACE_2 if portrait else UiStyle.SPACE_4)
	_note_panel.add_child(row)

	_note_label = _label("", UiStyle.LABEL_BODY)
	_note_label.name = "NoteLabel"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if portrait:
		_note_scroll = ScrollContainer.new()
		_note_scroll.name = "NoteScroll"
		_note_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_note_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_note_scroll)
		_note_scroll.add_child(_note_label)
	else:
		_note_label.custom_minimum_size = Vector2(320.0, 0.0)
		row.add_child(_note_label)

	_dismiss_button = _button(I18n.t("Dismiss"), &"", I18n.t("Hides the browser recommendation."))
	_dismiss_button.name = "DismissNoteButton"
	_dismiss_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if portrait:
		_dismiss_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		# One short word: a wrapping button reports no minimum width, so in
		# a shrinking slot it would fall to 44 px and break letter by letter.
		_dismiss_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	_dismiss_button.pressed.connect(_on_dismiss_note)
	row.add_child(_dismiss_button)

	if not OS.has_feature("web"):
		return
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		var dismissed: Variant = save_node.get_value(NOTE_SECTION, NOTE_KEY, false)
		if dismissed is bool and dismissed:
			return
	var user_agent: Variant = JavaScriptBridge.eval("navigator.userAgent", true)
	if user_agent is String:
		var agent_text: String = user_agent
		show_browser_note(browser_note(agent_text))


func _link_focus() -> void:
	var order: Array[Control] = []
	for button: Button in [_play_button, _level_select_button, _settings_button, _quit_button, _dismiss_button]:
		if button != null and button.is_visible_in_tree():
			order.append(button)
	Shell.link_column(order, true)
	if _menu_row != null and _menu_row.visible:
		var row: Array[Control] = []
		for button: Button in _secondary_buttons():
			row.append(button)
		Shell.link_row(row, false)
	if language_picker == null or language_picker.focus_target() == null:
		return
	# Down from the bottom of the menu reaches the bar, Up from the bar
	# returns there. The note's Dismiss button is below the menu, so the
	# last menu button is the one above the bar, not the column's last.
	var menu_last: Array[Control] = []
	if _menu_row != null and _menu_row.visible:
		for button: Button in _secondary_buttons():
			menu_last.append(button)
	else:
		for button: Button in [_quit_button, _settings_button, _level_select_button, _play_button]:
			if button != null and button.is_visible_in_tree():
				menu_last.append(button)
				break
	if _dismiss_button != null and _dismiss_button.is_visible_in_tree():
		menu_last = [_dismiss_button]
	if menu_last.is_empty():
		return
	var bar: Control = language_picker.focus_target()
	for control: Control in menu_last:
		control.focus_neighbor_bottom = control.get_path_to(bar)
	for each: Button in language_picker.all_buttons():
		each.focus_neighbor_top = each.get_path_to(menu_last[0])


## Upright: gives the note's text scroll the height of the text at the
## note's width, at most what keeps the note NOTE_PORTRAIT_SHARE of `view`
## high, and places the note above the bar.
func _fit_note(view: Vector2) -> void:
	if _note_scroll == null:
		return
	_note_panel.offset_bottom = -float(UiStyle.SPACE_4 + bar_room())
	var box: StyleBox = _note_panel.get_theme_stylebox(&"panel")
	var pad: Vector2 = box.get_minimum_size() if box != null else Vector2.ZERO
	var inner: float = maxf(120.0, view.x - 2.0 * float(UiStyle.SPACE_4) - pad.x)
	var gap: float = float(UiStyle.SPACE_2)
	var cap: float = maxf(UiStyle.SIZE_TARGET, view.y * NOTE_PORTRAIT_SHARE - pad.y - gap - _dismiss_button.get_combined_minimum_size().y)
	_note_label.size = Vector2(inner, _note_label.size.y)
	var need: float = maxf(_note_label.get_minimum_size().y, _note_label.custom_minimum_size.y)
	if need > cap:
		# The scroll bar takes some width: measure the text again without it.
		var bar_width: float = _note_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		_note_label.size = Vector2(inner - bar_width, _note_label.size.y)
		need = maxf(_note_label.get_minimum_size().y, _note_label.custom_minimum_size.y)
	_note_scroll.custom_minimum_size = Vector2(0.0, minf(need, cap))
	_note_panel.offset_top = _note_panel.offset_bottom - _note_panel.get_combined_minimum_size().y


## The height the browser note keeps free under the menu panel: upright,
## while it is shown, its height and a gap; 0 otherwise (in landscape it
## sits over the window's lower edge as before).
func note_room() -> int:
	if not UiStyle.portrait_form() or _note_panel == null or not _note_panel.visible:
		return 0
	return int(ceilf(_note_panel.get_combined_minimum_size().y)) + UiStyle.SPACE_4 + UiStyle.SPACE_2


## The height the language bar takes at the bottom edge, with its gap.
func bar_room() -> int:
	if language_picker == null:
		return 0
	return int(ceilf(language_picker.get_combined_minimum_size().y)) + UiStyle.SPACE_2


## Centres the language bar at the bottom edge at its own size.
func _place_bar() -> void:
	language_picker.reset_size()
	language_picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, UiStyle.SPACE_2)
	language_picker.grow_horizontal = Control.GROW_DIRECTION_BOTH
	language_picker.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _on_bar_open_changed(_open: bool) -> void:
	_place_bar()
	_link_focus()


## Puts the focus on the language bar (Main calls it after a language change).
func focus_language_picker() -> void:
	if language_picker != null and language_picker.focus_target() != null:
		Shell.focus_silently(language_picker.focus_target())


## The key hint, plain and with keycaps, for the current bindings and look.
func _fill_key_hint() -> void:
	_key_hint_caps.visible = Keycap.hints_shown()
	Keycap.fill_rich_text(_key_hint_caps, key_hint_caps_text(), _step_px(&"caption"), UiStyle.color(&"text.secondary"))


## Play label, continue target and the star total.
func _refresh_progress() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	var level_node: Shell.LevelsScript = Shell.levels()
	_continue_level = 0
	var total_stars: int = 0
	var max_stars: int = GameTypes.LEVEL_COUNT * 3
	var has_progress: bool = false
	if save_node != null and level_node != null:
		total_stars = save_node.total_stars()
		max_stars = level_node.get_level_count() * 3
		has_progress = total_stars > 0 or save_node.get_best_score(1) > 0
		for n: int in range(level_node.get_level_count(), 0, -1):
			if save_node.is_unlocked(n) and level_node.has_level(n):
				_continue_level = n
				break

	if _continue_level == 0:
		_play_button.text = I18n.t("Play")
		_play_button.accessibility_name = I18n.t("Play")
		_play_button.accessibility_description = I18n.t("Opens the level select.")
	else:
		var meta: Dictionary = level_node.get_level_meta(_continue_level)
		var level_name: String = str(meta.get("name", "Level %d" % _continue_level))
		# The fallback name of a level without a file is a template of its own
		# (as in level_select.gd); a name from a level file is level data.
		level_name = (I18n.t("Level %d") % _continue_level) if level_name == "Level %d" % _continue_level else I18n.t_data(level_name)
		_play_button.text = (I18n.t("Continue: Level %d") % _continue_level) if has_progress else I18n.t("Play")
		_play_button.accessibility_name = _play_button.text
		_play_button.accessibility_description = I18n.t("Starts level %d, %s.") % [_continue_level, level_name]
	_play_button.tooltip_text = _play_button.accessibility_description
	_stars_label.text = I18n.tn("%d of %d star", "%d of %d stars", max_stars) % [total_stars, max_stars]


## Colours and boxes that are not in the Theme (operator tiles, the key hint
## caps, the star icon), and whether the background animates.
func _apply_settings() -> void:
	Shell.style_tree(self)
	var hc: bool = Shell.is_high_contrast()
	for op_type: int in _tiles.size():
		var tint: Color = GameTypes.op_color(op_type, Shell.color_blind_mode())
		var fill: Color = UiStyle.color(&"surface.panel") if hc else UiStyle.color(&"surface.cell").lerp(tint, 0.10)
		var edge: Color = UiStyle.color(&"line.control") if hc else tint
		var socket: ChamferStyleBox = UiStyle.box(fill, edge, UiStyle.BORDER_CONTROL, UiStyle.CUT_M, float(UiStyle.SPACE_2), 0.0)
		if not hc:
			socket.glow_color = Color(tint, UiStyle.GLOW_ALPHA_MIN)
			socket.glow_width = UiStyle.GLOW_WIDTH
		_tiles[op_type].add_theme_stylebox_override(&"panel", socket)
		_tile_labels[op_type].add_theme_color_override(&"font_color", UiStyle.color(&"text.primary") if hc else tint)
	_stars_label.add_theme_color_override(&"font_color", UiStyle.color(&"text.secondary"))
	_fill_key_hint()
	set_process(not Shell.is_reduced_motion() and not hc)
	queue_redraw()
	_trace.queue_redraw()


func _grid_offset() -> Vector2:
	return Vector2(fmod(size.x * 0.5, GRID_STEP), fmod(size.y * 0.5, GRID_STEP))


## Places the drifting particles on grid lines. The same seed every time, so
## the still picture shown with reduced motion never changes.
func _seed_drift() -> void:
	_drift_area = size
	_drift_pos.clear()
	_drift_dir.clear()
	_drift_speed.clear()
	_drift_type.clear()
	if size.x < GRID_STEP or size.y < GRID_STEP:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260514
	var offset: Vector2 = _grid_offset()
	var columns: int = int((size.x - offset.x) / GRID_STEP) + 1
	var rows: int = int((size.y - offset.y) / GRID_STEP) + 1
	for i: int in DRIFT_COUNT:
		var horizontal: bool = i % 2 == 0
		var forward: bool = rng.randf() < 0.5
		if horizontal:
			var line_y: float = offset.y + GRID_STEP * float(rng.randi_range(0, rows - 1))
			_drift_pos.append(Vector2(rng.randf_range(0.0, size.x), line_y))
			_drift_dir.append(Vector2.RIGHT if forward else Vector2.LEFT)
		else:
			var line_x: float = offset.x + GRID_STEP * float(rng.randi_range(0, columns - 1))
			_drift_pos.append(Vector2(line_x, rng.randf_range(0.0, size.y)))
			_drift_dir.append(Vector2.DOWN if forward else Vector2.UP)
		_drift_speed.append(rng.randf_range(18.0, 46.0))
		_drift_type.append(i % GameTypes.PARTICLE_COLORS.size())
	queue_redraw()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply_settings()
	_fit_compact.call_deferred()


func _on_bindings_changed(_action: StringName) -> void:
	_fill_key_hint()


## Key hints came back (a key pressed on a touch phone): the key line shows.
func _on_key_hints_changed() -> void:
	_fill_key_hint()
	_fit_compact.call_deferred()


## A card was answered: the next question when there is one (age first,
## then terms), else the menu again with Play focused.
func _on_consent_answered(_choice: StringName) -> void:
	# The answered card frees itself; out of the tree now, so the next card
	# gets the name "PlayDataConsent" (screen readers and tests find it so).
	if _consent != null and _consent.get_parent() == self:
		remove_child(_consent)
	_consent = null
	var next: StringName = PlayDataConsent.mode_to_ask()
	if next != PlayDataConsent.MODE_NONE:
		show_consent(next)
		return
	_block_menu(false)
	Shell.focus_silently(_play_button)


## The delete an age "No" asked for ended (see PLAY DATA in the header). A
## card that is still open says it itself (the request could not start).
func _on_play_delete_finished(ok: bool) -> void:
	if not ok and consent_dialog() == null:
		Shell.announce(I18n.t(PlayDataConsent.AGE_DELETE_FAILED))


func _on_play() -> void:
	if menu_blocked():
		return
	if _continue_level > 0:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": _continue_level})
	else:
		Shell.go_to(Shell.SCREEN_LEVEL_SELECT, {})


func _on_level_select() -> void:
	if menu_blocked():
		return
	Shell.go_to(Shell.SCREEN_LEVEL_SELECT, {"level_number": _continue_level})


func _on_settings() -> void:
	if menu_blocked():
		return
	Shell.go_to(Shell.SCREEN_SETTINGS, {"return_to": Shell.SCREEN_TITLE, "return_params": {}})


func _on_quit() -> void:
	if menu_blocked():
		return
	Shell.flush_saves()
	get_tree().quit()


func _on_dismiss_note() -> void:
	if menu_blocked():
		return
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.set_value(NOTE_SECTION, NOTE_KEY, true)
	show_browser_note("")
	Shell.focus_silently(_play_button)


## Drawn over the menu panel (its parent, a PanelContainer, lays it over the
## content area; it draws over the whole panel rect): faint static scanlines,
## and two lit accent traces that follow the panel's two cut corners, with a
## signal LED where the top trace ends. The glow around the traces breathes
## with UiStyle.glow_level(). Reduced motion leaves the glow and the
## scanlines out (the traces and the LED stay, solid), and high contrast
## draws the traces solid, with no glow and no scanlines.
class PanelTrace:
	extends Control

	## Length of each trace along its edge, as a share of the panel width.
	const RUN_SHARE: float = 0.22
	const RUN_MAX: float = 200.0
	const LED_RADIUS: float = 3.5

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	## The whole panel rect in this control's coordinates.
	func panel_rect() -> Rect2:
		var panel: Control = get_parent() as Control
		if panel == null:
			return Rect2(Vector2.ZERO, size)
		return Rect2(-position, panel.size)

	## The two trace polylines (top-left and bottom-right), for drawing and tests.
	func trace_lines() -> Array[PackedVector2Array]:
		var rect: Rect2 = panel_rect()
		var cut: float = ChamferStyleBox.clamped_cut(rect, UiStyle.CUT_L)
		var run: float = minf(rect.size.x * RUN_SHARE, RUN_MAX)
		var inset: float = 1.0
		var p: Vector2 = rect.position
		var e: Vector2 = rect.end
		var top: PackedVector2Array = PackedVector2Array([
			Vector2(p.x + inset, p.y + cut + run * 0.35), Vector2(p.x + inset, p.y + cut),
			Vector2(p.x + cut, p.y + inset), Vector2(p.x + cut + run, p.y + inset),
		])
		var bottom: PackedVector2Array = PackedVector2Array([
			Vector2(e.x - inset, e.y - cut - run * 0.35), Vector2(e.x - inset, e.y - cut),
			Vector2(e.x - cut, e.y - inset), Vector2(e.x - cut - run, e.y - inset),
		])
		var lines: Array[PackedVector2Array] = [top, bottom]
		return lines

	func _draw() -> void:
		var rect: Rect2 = panel_rect()
		if rect.size.x < 8.0 or rect.size.y < 8.0:
			return
		var hc: bool = UiStyle.high_contrast()
		var inner: Rect2 = rect.grow(-float(UiStyle.BORDER_CONTROL))
		UiStyle.draw_scanlines(self, inner)
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		var lit: Color = UiStyle.color(&"accent")
		var halo: Color = UiStyle.glow_color(lit, t)
		var lines: Array[PackedVector2Array] = trace_lines()
		for line: PackedVector2Array in lines:
			if not hc and halo.a > 0.0:
				draw_polyline(line, halo, float(UiStyle.BORDER_CONTROL) + UiStyle.GLOW_WIDTH * 2.0, true)
			draw_polyline(line, lit, float(UiStyle.BORDER_CONTROL), true)
		var top: PackedVector2Array = lines[0]
		var led_at: Vector2 = top[top.size() - 1] + Vector2(LED_RADIUS * 3.0, LED_RADIUS * 0.0 + 1.0)
		UiStyle.draw_led(self, led_at, LED_RADIUS, true, t)
