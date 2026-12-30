extends Control
## Title screen: the game name, a one-line pitch and the main menu on the
## Dark Stage ground, with a stage band where two pulses of the real rules
## pass each other through four upright pills (Dark Stage Phase 3, first
## slice: the title and its play data cards; the game look spec's section 8
## keeps the status; the entry menu plan, sections 1 to 4; the mock
## .superpowers/mocks/2026-11-26/title.html). The layout rules are the pure
## TitleLayout (src/menus/title_layout.gd), the takes the pure TitleStage
## (src/systems/title_stage.gd), played by TitleStageView; this screen
## builds the nodes, measures them and keeps the first arrangement that
## fits. Level select, Settings and the result screen keep Synth Console.
## On a slow device GraphicsGuard (src/main/graphics_guard.gd) switches Full
## to Light here too: it is announced, the band goes dark (eased, the stage
## kind none) and the arrangement stays; the next visit opens QUIET.
##
## MENU (spec "simpler start", the title): one Play (the filled pill, its
## word always "Play") with a subline under it, PlaySubline, "Level %d · %s"
## naming the level Play starts (Play and the subline share PlayGroup, a
## small gap of their own): the highest unlocked level that has a
## level file (the level select opens instead when there is none; then the
## subline is hidden), or, while a returning tester's save has the first
## stretch lead, the level it leads to (SaveManager.first_stretch_lead(),
## first world design Part L). Under it the icon row, IconRow (an HFlowContainer,
## centred; at the start side in SIDE): Levels (LevelSelectButton, icon
## levels), Settings (icon settings) and Quit (icon quit), each a glass pill
## with its icon over one small word (HudIcons.attach_labelled()), a
## rounded tile of one corner radius and, when the row fits on one line,
## one width (_set_icon_form()); a row
## that is wider than the menu wraps into lines (icon_lines()). The word is
## each button's accessibility_name; the tooltip and the description stay
## the button's own sentence. On a fresh save (SaveManager.total_stars()
## == 0) Levels and the whole StarsRow are hidden; both appear with the
## first star (progress_changed refreshes, links and fits again), so a save
## with old stars shows them at once. Quit is shown on desktop builds only.
##
## THE NOTE (web only, spec 13.1). In Safari one short sentence says where
## the game runs more smoothly (browser_note(): on a computer another
## browser; on an iPhone or iPad, where every browser is Safari's engine, a
## computer) with a Dismiss that is kept. It is as wide as its text needs
## (_fit_note()), stands above the footer, under the column, and its height
## is kept free there (note_room()), so it covers nothing. It gives way to
## the menu: where the title does not fit with it (every phone held
## sideways, a small window with large text) it stays away (_fit()).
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
## the server did not confirm that delete (PlayDataConsent.AGE_DELETE_FAILED;
## PlayTelemetry sends it again by itself). While a card is open the stage
## does not run (stage_running()): no new take starts, not even in the lead
## of dark, and the QUIET pills do not light (pills_turning()).
##
## THE TREE (children of this screen, back to front):
##   Ground      an EntropyBackdrop (configure(null): the stage alone, no
##               floor and so no reflection), the board's own ground, flat
##               board.bg (#000) in high contrast (flat_token), as the
##               mock's. The four pills light it as the board's operators
##               light the board's stage (THE GROUND'S LIGHT below);
##   Stage       a TitleStageView (src/menus/title_stage_view.gd) on the
##               stage band (stage_band_rect()), shown while the arrangement
##               has a stage: the four upright pills with their names drawn
##               under them, the stream, and the two pulses of TitleStage
##               (living) or its still picture; stage_view() returns it;
##   FilmLayer   the vignette and the fixed grain;
##   Scroll      a vertical ScrollContainer (a safety net; it follows the
##               focus) holding Frame (a MarginContainer) and Column: Symbol
##               (BrandSymbol), Title, Subtitle, Pitch, OperatorRow (four
##               Operator_N, each a PillView OperatorView and a Name
##               RichTextLabel: the name, then its sign in mono),
##               Menu (PlayGroup: PlayButton, PlaySubline; IconRow:
##               LevelSelectButton, SettingsButton, QuitButton), and,
##               when the arrangement puts them there, StarsRow and
##               KeyHintCaps. Each part has a spacer "Gap_<part>" before it,
##               so every gap is its own (TitleLayout.gaps());
##   Footer      a strip at the bottom edge (TitleLayout.footer_height(), or
##               taller for a two-line key hint): StarsRow and KeyHintCaps
##               when they are placed there, and BarRoom, the room the
##               language bar is laid over; its margins are
##               TitleLayout.footer_edges() (the mock's 72 / 32 in SIDE,
##               32 / 32 in QUIET at 1280);
##   LanguageBar, BrowserNote, PlayDataConsent (while open).
##
## THE GROUND'S LIGHT (owner, 2026-12-03). The ground is fed the way the
## board feeds its backdrop (GameBoard._feed_stage()): _feed_ground() gives
## it the boxes (OperatorView.pill_box(), in the ground's own pixels), light
## levels and types of the four pills on screen, the stage band's in SIDE
## and TOP (TitleStageView.pills(); the view calls _feed_ground() at the end
## of each of its steps, after_step) or the operator row's in QUIET (step()
## feeds them, and the screen keeps processing while one is lit), and none
## when the arrangement shows no pill. EntropyBackdrop.set_pills() when a
## box or the set changed, set_pill_levels() while only the lights move,
## nothing on a frame with no light. What is drawn is LookLevel's answer,
## asked by the backdrop itself (LookLevel.stage_operators()): the tint wash
## round a lit pill at Full only; none at Light, under reduced motion or in
## high contrast, where the fed lights change nothing on the ground. A live
## change of level eases the wash (the backdrop's operator gate), and a pill
## that leaves the set while lit (a resize to another arrangement) fades as
## the backdrop's ghost (the two rows have their own pill keys), so no light
## on the ground is cut in less than UiStyle.LIGHT_EASE_MIN. ground()
## returns the node, ground_fed() the pills last given.
##
## ARRANGEMENTS (TitleLayout ARRANGEMENTS; fit_arrangement, fit_tier): the
## stage kind is LookLevel.title_stage() of the current settings (living at
## Full, none at Light, still under reduced motion and in high contrast).
## The arrangement is chosen with the kind of the screen's entry or its last
## resize (layout_kind): a setting change while the title is open (the
## guard's switch to Light) changes what the band shows, eased, and never
## moves the layout; the next visit or resize picks the new arrangement.
## _fit() asks TitleLayout.candidates() and applies them in order; the
## first whose column fits the window's height (and whose stage band fits,
## TitleLayout.stage_band(), with room for the pills' labels at least in
## their short form, TitleStageView.labels_fit()) wins:
##   SIDE   sideways with a stage: the column at the start side (left; right
##          in Hebrew), its text start aligned, the band beside it on the
##          game name's baseline, the stars under the menu, the key hint in
##          the footer;
##   TOP    upright with a stage: the band across the top, the column
##          centred under it, the stars in the footer, the key hint in the
##          column;
##   QUIET  no stage: the centred column, whose operator row shows the four
##          upright pills over their names; they light one after another
##          (PILL_TURN_SECONDS apart), except under reduced motion and in
##          high contrast. Its tiers are FIT_* below (the old title's tiers,
##          same order and values); each tier with the pill row is tried
##          with PILL_CELL (the mock's 46 x 74 pills) and then with
##          PILL_CELL_SMALL before it gives way.
## The key hint goes into the column instead of the footer when it would
## take more than two lines beside the stars and the language bar. If no
## candidate fits, the last one tried stays (QUIET FIT_MENU_ROW, where the
## icon row's words sit beside their icons, _set_icon_form(); it stops at
## FIT_HEADING when the icon row would not fit the column on one line) and
## the page may scroll. Buttons stay at least 44 px tall and no text goes
## below MIN_TEXT_PX; the game name shrinks until it fits the column on one
## line.
##
## LANGUAGE (spec 15.22): a bar of flags (LanguagePicker, collapsible form)
## laid over the footer's end (right; left in Hebrew), pinned left to right.
## Upright it sits at the footer's end folded and centred while open (the
## stars are hidden meanwhile). Collapsed it is one button, the active
## flag, with the language's own name and a caret when the footer has room
## (_name_toggle(): sideways always, upright when it fits beside the stars;
## LanguagePicker NAMED); pressing it opens the seven flags in place, and a pick folds it
## back. It opens by itself on the first title of a launch for
## LanguagePicker.FIRST_SHOW_SECONDS. The footer keeps the open bar's width
## free sideways (BarRoom), so nothing moves when it opens. Down from Play
## goes to the icon row's first button, Left / Right move along the icon
## row's lines, Up / Down between them (Main.link_lines()). Down from the
## icon row's last line (or Dismiss) goes to the bar, Up from any bar button
## to the last of them (Quit on desktop); Left / Right move along the open
## row. Escape folds an open bar (handle_back()). The
## play data question blocks it with the menu. After a language change Main
## reopens this screen and calls focus_language_picker(), which focuses the
## folded bar.
##
## LOOK: the Theme's type variations (HEADER_DISPLAY, LABEL_BODY, ...), the
## filled pill of the HUD's Pulse for Play (UiStyle.BUTTON_PULSE, the compact
## form in a compact window), its subline in stage.muted at SUBLINE_STEP,
## and black-glass pills (UiStyle.BUTTON_GLASS) with an icon over a word
## (HudIcons' labelled form, its own size) for the icon row. The game
## name is TitleLayout.title_px_at() (the mock's 60 px in a roomy sideways
## window) with a little negative letter spacing (TITLE_SPACING). The pitch,
## the operator names and the stars count are stage.ink; each name's sign
## is JetBrains Mono in stage.muted (the mock's legend); the stars count is
## mono at STARS_STEP beside a STARS_ICON_PX star; the subtitle is upper
## case, medium weight, SUBTITLE_STEP, letter spaced, stage.muted; the key
## hint is stage.muted at the caption size. The wrapping texts get a balanced width
## (BalancedText). High contrast, the colour-blind modes and the font scale
## follow live (a setting change fits again, deferred).
##
## The key hint names the keys as they are bound right now: "KeyHintCaps"
## draws them as keycaps in the title's look (Keycap's `stage`: a near-black
## face, the neutral line.stage edge; the glass buttons share that edge,
## UiStyle.PILL_EDGE_STAGE) (key_hint_caps_text()); its accessibility_name is
## the same sentence as plain text (key_hint_text()). It follows rebinding.
## While key hints are hidden (a touch phone with no key pressed yet;
## KeyHints, spec 15.23) the line is hidden, and it comes back with the
## first key press (KeyHints.changed); meanwhile the entry announcement
## (entry_announcement()) ends with key_hint_text().
##
## PORTRAIT (spec 15.25, UiStyle.portrait_form(); Main reopens the screen
## when the form flips): TOP, then QUIET; the menu is min(MENU_WIDTH_UPRIGHT, the
## column) wide; at font scale 1.0 it fits 360x560 and up without
## scrolling; above 1.0 the ScrollContainer may scroll. The language bar's
## flags grow less with the font scale so the open row fits the window
## (LanguagePicker.max_row_width). The browser note is as wide as the
## window less its gutters and stacks its Dismiss button under its text; it
## is NOTE_SHARE of the window high at most (its text scrolls inside
## "NoteScroll" beyond that). The stars line wraps
## when it is wider than its room (_fit_stars_label()). The play data
## question survives a flip: reload_params() carries it ({"consent": true,
## "consent_mode": its mode, "consent_age_for": the choice its age question
## waits for, if any}) and setup() opens it again. focus_default() (Main,
## after a flip) puts the focus on the question's default button while it
## is open, else on Play.
##
## SIDEWAYS (spec 15.35, amended 2026-12-03: the phone held sideways,
## UiStyle.form() == FORM_SIDEWAYS, laid out at its own size, about 568-870
## x 280-390; Main reopens the screen when the form flips): SIDE, then
## QUIET, as in landscape (TitleLayout.candidates() with upright false),
## with the upright rules for what a short, narrow window needs
## (narrow_form()): the language bar keeps only its folded width in the
## footer and the open bar is centred over it, wrapping to the window
## (LanguagePicker.max_row_width); the menu's labels wrap; the column
## leaves the scroll bar its room. When no candidate fits the height (a
## 280 px window, large type) the page scrolls inside "Scroll" with the
## focused button in view, at every font scale.
##
## VISITS: `stage_visit` counts the titles shown in this launch (0 first);
## the stage picks its takes from it. A reopen (a layout flip, a language
## change) is not a new visit: reload_params() carries "stage_visit" and
## setup() keeps it. A tool sets the static `stage_visit_override` (>= 0) to
## pin it, and puts it back to -1.

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const TitleLayout := preload("res://src/menus/title_layout.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const FilmLayer := preload("res://src/ui/look/film_layer.gd")
const BrandSymbol := preload("res://src/ui/brand_symbol.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const TitleStageView := preload("res://src/menus/title_stage_view.gd")
const ScreenWarmer := preload("res://src/main/screen_warmer.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")

const GAME_NAME: String = Names.GAME_TITLE
const GAME_SUBTITLE: String = Names.GAME_SUBTITLE
## The pitch line (spec 15.39); it names nothing, so it has no placeholder.
const PITCH: String = "Guide light into calm. Your first win takes a minute."
const NOTE_SAFARI: String = "The game works in Safari. It runs more smoothly in Chrome, Firefox or Edge."
const NOTE_IOS: String = "The game works here. It runs more smoothly on a computer."
const NOTE_SECTION: String = "web"
const NOTE_KEY: String = "browser_note_dismissed"

const MENU_WIDTH: float = TitleLayout.MENU_WIDTH
const PITCH_WIDTH: float = float(TitleLayout.PITCH_WIDTH)
## The browser note is at most this share of the window's height.
const NOTE_SHARE: float = 0.45

## QUIET's fit tiers (TitleLayout), in the order tried.
const FIT_NORMAL: int = TitleLayout.FIT_NORMAL
const FIT_TIGHT: int = TitleLayout.FIT_TIGHT
const FIT_TITLE_STEP: int = TitleLayout.FIT_TITLE_STEP
const FIT_NO_DECOR: int = TitleLayout.FIT_NO_DECOR
const FIT_HEADING: int = TitleLayout.FIT_HEADING
const FIT_MENU_ROW: int = TitleLayout.FIT_MENU_ROW

## The QUIET pills' cell at font scale 1.0 (UiStyle.px()): a pill of
## 74 x 46 (OperatorView.PILL_LENGTH of the cell), the mock's --pw 46.
const PILL_CELL: int = 86
## The smaller QUIET pill cell, tried before a tier gives way (a phone
## with the Quit button and the key hint).
const PILL_CELL_SMALL: int = 52
## The QUIET pills' gap (with PILL_CELL the mock's 94 px from pill to pill);
## the one-line legend keeps UiStyle.SPACE_4.
const PILL_GAP: int = UiStyle.SPACE_2
## Longest the stage's first cycle waits for the next screens to load.
const WARM_WAIT_MSEC: int = 6000
## Seconds between two QUIET pills lighting.
const PILL_TURN_SECONDS: float = 3.0
## The subtitle's letter spacing in px.
const SUBTITLE_SPACING: int = 2
## The subtitle's type step (12 px at font scale 1.0, the mock's).
const SUBTITLE_STEP: StringName = &"section"
## The side column's least gap to the window's top (it is centred in the
## height above the footer; the mock's side column has no top margin).
const COLUMN_TOP_MIN: int = UiStyle.SPACE_4
## The game name's letter spacing in px (the mock's -0.025 em of 60 px).
const TITLE_SPACING: int = -1
## Play's text in every layout (the mock's 18 px; the weight stays the
## variation's own) and its subline's (14 px).
const PLAY_TEXT_STEP: StringName = &"label"
const SUBLINE_STEP: StringName = &"caption"
## Text step of the icon row's words when they sit beside their icons.
const WORD_BESIDE_STEP: StringName = &"body"
## The stars count's type step (mono, 13 px) and its star's size.
const STARS_STEP: StringName = &"numeric.small"
const STARS_ICON_PX: float = 16.0
## The legend: the name's px and weight, the sign's px (the mock's 13 / 12).
const LEGEND_NAME_PX: int = 13
const LEGEND_SIGN_STEP: StringName = &"section"
## The symbol's width at font scale 1.0.
const SYMBOL_WIDTH: float = BrandSymbol.BASE_WIDTH

## Pins stage_visit when >= 0 (screenshots); -1: count the visits.
static var stage_visit_override: int = -1
static var _visit_count: int = 0

var _ground: EntropyBackdrop = null
var _stage: TitleStageView = null
## When this title was built (WARM_WAIT_MSEC counts from here).
var _opened_msec: int = 0
var _film: FilmLayer = null
## THE GROUND'S LIGHT: the pills the ground is fed from (the stage band's,
## the QUIET row's, or none), whether they are the QUIET row's, and what was
## sent last (kept to compare and to avoid a new array per frame).
var _ground_views: Array[OperatorView] = []
var _ground_quiet: bool = false
var _ground_dirty: bool = true
var _ground_lit: bool = false
var _ground_rects: Array[Rect2] = []
var _ground_levels: PackedFloat32Array = PackedFloat32Array()
var _ground_weights: PackedFloat32Array = PackedFloat32Array()
var _ground_kinds: PackedInt32Array = PackedInt32Array()
var _ground_keys: PackedInt32Array = PackedInt32Array()
var _scroll: ScrollContainer = null
var _frame: MarginContainer = null
var _column: VBoxContainer = null
var _symbol: BrandSymbol = null
var _title: Label = null
var _pitch: Label = null
var _subtitle: Label = null
var _legend_row: GridContainer = null
var _legend_labels: Array[RichTextLabel] = []
var _spaced_fonts: Dictionary[String, FontVariation] = {}
var _pill_views: Array[OperatorView] = []
var _menu: VBoxContainer = null
## Under Play: "Level %d · %s", the level Play starts (MENU in the header).
var _play_subline: Label = null
var _play_group: VBoxContainer = null
var _words_beside: bool = false
## The icon row: Levels, Settings, Quit (MENU in the header).
var _icon_row: HFlowContainer = null
var _play_button: Button = null
var _level_select_button: Button = null
var _settings_button: Button = null
var _quit_button: Button = null
var _dismiss_button: Button = null
var _note_panel: PanelContainer = null
var _note_label: Label = null
## Upright only: the note's text scrolls in here when it is too tall.
var _note_scroll: ScrollContainer = null
var _stars_row: HBoxContainer = null
var _stars_label: Label = null
var _star_icon: Shell.StarRow = null
var _key_hint_caps: RichTextLabel = null
var _footer: HBoxContainer = null
var _footer_fill: Control = null
var _bar_room: Control = null
var _consent: PlayDataConsent = null
## The seven flags in a bar at the footer (spec 15.22).
var language_picker: LanguagePicker = null

## The column's parts in order, the spacer before each and its gap key.
var _flow_parts: Array[Control] = []
var _flow_gaps: Array[Control] = []
var _flow_keys: Array[StringName] = []

## The stage kind the arrangement is chosen with (see ARRANGEMENTS).
var layout_kind: StringName = LookLevel.TITLE_LIVING
## What _fit() chose last (TitleLayout.SIDE / TOP / QUIET) and its tier.
var fit_arrangement: StringName = TitleLayout.QUIET
var fit_tier: int = FIT_NORMAL
## The stage band of the chosen arrangement ({} for QUIET).
var _band: Dictionary = {}
var _footer_h: float = TitleLayout.footer_height()
var _edge: int = UiStyle.SPACE_4
## The footer's margins at its start (the stars, the key hint) and its end
## (the language bar): TitleLayout.footer_edges().
## The QUIET pills' cell _fit() is trying (PILL_CELL or PILL_CELL_SMALL).
var _pill_cell: int = PILL_CELL
var _foot_start: int = UiStyle.SPACE_4
var _foot_end: int = UiStyle.SPACE_4
var _hint_place: StringName = TitleLayout.PLACE_FOOTER
var _stars_place: StringName = TitleLayout.PLACE_FOOTER
var _fitting: bool = false
## The column width of the candidate applied last.
var _column_w: float = 0.0

## Which title of this launch this is (see VISITS in the header).
var stage_visit: int = 0
var _pill_clock: float = 0.0
var _pill_next: int = 0

## Level the Play button starts (0: open the level select instead).
var _continue_level: int = 0
## The play data question was open when the screen was reopened (setup()).
var _reopen_consent: bool = false
var _reopen_mode: StringName = &""
var _reopen_age_for: StringName = &""
## The visit a reopened screen keeps (-1: a new visit).
var _reopen_visit: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if stage_visit_override >= 0:
		stage_visit = stage_visit_override
	elif _reopen_visit >= 0:
		stage_visit = _reopen_visit
	else:
		stage_visit = _visit_count
		_visit_count += 1
	layout_kind = _current_stage_kind()
	_build()
	FingerScroll.open(_scroll)
	_refresh_progress()
	_apply_settings()
	resized.connect(_on_resized)
	_fit()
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
	_reopen_visit = int(params.get("stage_visit", -1))


## What Main reopens this screen with (a layout flip, a language change):
## the visit (the same takes), and the open play data question stays open
## until it is answered.
func reload_params() -> Dictionary:
	var dialog: PlayDataConsent = consent_dialog()
	if dialog == null:
		return {"stage_visit": stage_visit}
	var params: Dictionary = {"stage_visit": stage_visit, "consent": true, "consent_mode": String(dialog.mode)}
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
	# The level Play starts, as its subline shows it.
	if _continue_level > 0:
		text = "%s %s" % [text, _play_button.accessibility_description]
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
	_update_processing()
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
## offers ("Not now" to the choices, "No" to the age question, "Keep what I
## share now"; PlayDataConsent.cancel()), or folds an open language bar (focus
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


## True while the arrangement has a stage band (SIDE, TOP).
func stage_shown() -> bool:
	return fit_arrangement != TitleLayout.QUIET


## True while the stage plays: it is shown, the stage kind is the living one
## (Full graphics, no reduced motion, no high contrast) and no play data
## question is open.
func stage_running() -> bool:
	return stage_shown() and _current_stage_kind() == LookLevel.TITLE_LIVING and consent_dialog() == null


## The stage band in this screen's coordinates (Rect2() for QUIET).
func stage_band_rect() -> Rect2:
	if _band.is_empty() or not stage_shown():
		return Rect2()
	var rect: Rect2 = _band[&"rect"]
	return rect


## The stage band's whole TitleLayout.stage_band() answer ({} for QUIET).
func stage_band() -> Dictionary:
	return _band.duplicate() if stage_shown() else {}


## The stage band's view (TitleStageView; hidden for QUIET).
func stage_view() -> TitleStageView:
	return _stage


## True while the QUIET pills light one after another (not while a play
## data card is open).
func pills_turning() -> bool:
	if fit_arrangement != TitleLayout.QUIET or _pill_views.is_empty() or not _pill_views[0].is_visible_in_tree():
		return false
	if consent_dialog() != null:
		return false
	return not Shell.is_reduced_motion() and not Shell.is_high_contrast()


## Nothing moves that a short stop would spoil (Main loads the next screens
## meanwhile, src/main/screen_warmer.gd). QUIET's pills light slowly: calm.
func calm_now() -> bool:
	return not _stage.visible or _stage.calm_now()


# The stage's cycle waits in its dark while the next screens are being
# loaded, at most WARM_WAIT_MSEC: Play then answers at once.
func _next_screens_loading() -> bool:
	return ScreenWarmer.busy(get_tree()) and Time.get_ticks_msec() - _opened_msec < WARM_WAIT_MSEC


func _current_stage_kind() -> StringName:
	return LookLevel.title_stage(LookLevel.of_settings(ThemePalette.settings()))


func _process(delta: float) -> void:
	step(delta)
	# The turn has stopped (a card opened) and the last light has fallen.
	if not _wants_process():
		set_process(false)


## One frame of the QUIET pills' turn and of the ground's light (tests call
## it with _process off).
func step(delta: float) -> void:
	if pills_turning():
		_pill_clock -= delta
		if _pill_clock <= 0.0:
			_pill_views[_pill_next].light_up()
			_pill_next = (_pill_next + 1) % _pill_views.size()
			_pill_clock = PILL_TURN_SECONDS
	_feed_ground()


func _update_processing() -> void:
	set_process(_wants_process())


# The QUIET pills turn, or one of them is still lit on the ground.
func _wants_process() -> bool:
	return pills_turning() or (_ground_quiet and _ground_lit)


## The ground (an EntropyBackdrop; THE GROUND'S LIGHT in the header).
func ground() -> EntropyBackdrop:
	return _ground


## How many pills the ground was last fed (4 with a stage band or the QUIET
## pill row, else 0).
func ground_fed() -> int:
	return _ground_views.size()


# THE GROUND'S LIGHT: which pills light the ground in the arrangement just
# fitted, then a feed with their boxes.
func _choose_ground_pills() -> void:
	var views: Array[OperatorView] = []
	var quiet: bool = false
	if _stage.visible:
		views = _stage.pills()
	elif fit_arrangement == TitleLayout.QUIET and not _pill_views.is_empty() and _pill_views[0].is_visible_in_tree():
		views = _pill_views
		quiet = true
	_ground_views = views
	_ground_quiet = quiet
	_ground_dirty = true
	_feed_ground()


# THE GROUND'S LIGHT (see the header): the boxes when one moved or the set
# changed, else only the lights; nothing on a frame with no light.
func _feed_ground() -> void:
	if _ground == null or not is_inside_tree():
		return
	var lit: bool = false
	for view: OperatorView in _ground_views:
		if view.light_level() > 0.0:
			lit = true
			break
	if not (_ground_dirty or lit or _ground_lit):
		return
	var count: int = _ground_views.size()
	var boxes: bool = _ground_dirty or _ground_rects.size() != count
	if _ground_rects.size() != count:
		_ground_rects.resize(count)
		_ground_levels.resize(count)
		_ground_weights.resize(count)
		_ground_kinds.resize(count)
		_ground_keys.resize(count)
	var to_ground: Transform2D = _ground.get_global_transform().affine_inverse()
	for i: int in count:
		var view: OperatorView = _ground_views[i]
		var box: Rect2 = OperatorView.pill_box(Rect2(Vector2.ZERO, view.size), view.dir)
		var rect: Rect2 = to_ground * view.get_global_transform() * box
		if not rect.is_equal_approx(_ground_rects[i]):
			_ground_rects[i] = rect
			boxes = true
		_ground_levels[i] = view.light_level()
		_ground_weights[i] = 1.0
		_ground_kinds[i] = view.op_type
		# The band's pills and the QUIET row's are different pills: one that
		# leaves while lit fades as the backdrop's ghost.
		_ground_keys[i] = EntropyBackdrop.pill_key(Vector2i(i, 2 if _ground_quiet else 1))
	_ground_dirty = false
	_ground_lit = lit
	if boxes:
		_ground.set_pills(_ground_rects, _ground_levels, _ground_kinds, _ground_weights, _ground_keys)
	else:
		_ground.set_pill_levels(_ground_levels, _ground_weights)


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
## needed. `touch_points` is the page's navigator.maxTouchPoints: an iPad
## calls itself a Mac, but no Mac has a touch screen.
static func browser_note(user_agent: String, touch_points: int = 0) -> String:
	var lower: String = user_agent.to_lower()
	if lower.contains("iphone") or lower.contains("ipad") or lower.contains("ipod") or (lower.contains("macintosh") and touch_points > 1):
		return I18n.t(NOTE_IOS)
	if is_safari_user_agent(user_agent):
		return I18n.t(NOTE_SAFARI)
	return ""


## Shows the browser note with `text` ("" hides it) where the title has room
## for it (THE NOTE). Called at startup on web; public so the note can be
## checked without a browser.
func show_browser_note(text: String) -> void:
	_note_label.text = text
	_note_panel.visible = not text.is_empty()
	_link_focus()
	_fit.call_deferred()


## A Theme-styled label: `variation` is a UiStyle LABEL_* / HEADER_* name.
static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


## A Shell button (sounds, accessibility, 44 px target) that takes its look
## from the Theme variation `variation` instead of the Shell kit's per-node
## overrides. _fit() gives Play its own height.
static func _button(text: String, variation: StringName, description: String) -> Button:
	var button: Button = Shell.make_button(text, &"button", description)
	button.remove_meta(Shell.META_FONT)
	button.remove_meta(Shell.META_KIND)
	button.theme_type_variation = variation
	button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON)
	# Upright and sideways a label that is wider than the menu wraps instead
	# of widening the column past the window (spec 15.25, 15.35).
	if narrow_form():
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button


## A button of the icon row: a glass pill with `id`'s icon over `word`
## (HudIcons.attach_labelled()); `word` is its accessibility_name too.
func _icon_button(word: String, id: StringName, description: String) -> Button:
	var button: Button = _button(word, UiStyle.BUTTON_GLASS, description)
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon_row.add_child(button)
	HudIcons.attach_labelled(button, id, word)
	return button


## The icon row's form: the icon over its word, or (`beside`, the menu row
## tier, the last resort of a crowded title) the icon then the word on one
## line, which is a line lower. The words stay the buttons' own. Over their
## words the three pills are one shape: one corner radius (a rounded tile at
## every font scale, never a capsule that narrows where the word sits) and
## one width (the widest word's of the buttons that are shown,
## HudIcons.share_labelled_width()) whenever the row then still fits the
## menu on one line, else each its own width; beside their words they
## are the theme's capsules, one text line high.
func _set_icon_form(beside: bool, scale: float) -> void:
	# The tile's corner radius before the font scale.
	const TILE_RADIUS: int = 14
	const TILE_KEY: StringName = &"icon_tile_key"
	const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]
	_words_beside = beside
	var row: Array[Button] = [_level_select_button, _settings_button, _quit_button]
	var radius: float = float(UiStyle.px(TILE_RADIUS))
	var key: String = "%s|%s|%s|%s" % [radius, UiStyle.high_contrast(), UiStyle.reduced_motion(), UiStyle.color_blind_mode()]
	for button: Button in row:
		var word: String = HudIcons.word_of(button)
		var id: StringName = HudIcons.icon_of(button)
		button.custom_minimum_size = Vector2.ZERO
		if not beside:
			button.remove_theme_font_size_override(&"font_size")
			if str(button.get_meta(TILE_KEY, "")) != key:
				button.set_meta(TILE_KEY, key)
				for state: StringName in STATES:
					button.add_theme_stylebox_override(state, UiStyle.pill_button_box(&"glass", state, 12.0, 8.0, radius, UiStyle.PILL_EDGE_STAGE))
			HudIcons.attach_labelled(button, id, word)
			continue
		if button.has_meta(TILE_KEY):
			button.remove_meta(TILE_KEY)
			for state: StringName in STATES:
				button.remove_theme_stylebox_override(state)
		# The word at the body step, the pill one text line high (44 px at
		# least); attach_with_word() sets the width.
		var px: int = UiStyle.type_px_at(WORD_BESIDE_STEP, scale)
		button.add_theme_font_size_override(&"font_size", px)
		HudIcons.attach_with_word(button, id, word)
		var box: StyleBox = button.get_theme_stylebox(&"normal")
		var pads: float = 0.0 if box == null else box.get_margin(SIDE_TOP) + box.get_margin(SIDE_BOTTOM)
		button.custom_minimum_size.y = maxf(float(UiStyle.SIZE_TARGET), ceilf(button.get_theme_font(&"font").get_height(px) + pads))
	if not beside:
		# One width, unless that would break a row that fits the menu on one
		# line at the buttons' own widths (long words at a large font scale):
		# then each keeps its own width, so the fit is never worse for it.
		# Only the buttons that are shown share it: a hidden one's longer
		# word (Quit on the web, Levels on a fresh save) widens nothing.
		var shown: Array[Button] = []
		for button: Button in row:
			if button.visible:
				shown.append(button)
			else:
				var hidden: Array[Button] = [button]
				HudIcons.share_labelled_width(hidden)
		HudIcons.share_labelled_width(shown)
		if not _row_fits(_menu.custom_minimum_size.x):
			for button: Button in shown:
				var alone: Array[Button] = [button]
				HudIcons.share_labelled_width(alone)


## Whether the icon row shows each word beside its icon (_set_icon_form()).
func icon_words_beside() -> bool:
	return _words_beside


## A spacer before a column part (its height is the part's gap).
func _gap(part_name: String) -> Control:
	var gap: Control = Control.new()
	gap.name = "Gap_%s" % part_name
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.focus_mode = Control.FOCUS_NONE
	return gap


## Adds `part` to the column after its spacer (`key`: its TitleLayout gap;
## &"" for the first part, which has none).
func _add_part(part: Control, key: StringName) -> void:
	var gap: Control = null
	if key != &"":
		gap = _gap(str(part.name))
		_column.add_child(gap)
	_column.add_child(part)
	_flow_parts.append(part)
	_flow_gaps.append(gap)
	_flow_keys.append(key)


## The screen's ground colour (board.bg), which Main's cover fade takes.
func ground_color() -> Color:
	return UiStyle.color(&"board.bg")


func _build() -> void:
	_ground = EntropyBackdrop.new()
	_ground.name = "Ground"
	# The mock's ground in both contrast modes (--stage: #030304, high
	# contrast #000): board.bg, not the Synth Console screens' bg.base
	# (#1a1a1a in high contrast, spec 14.6).
	_ground.flat_token = &"board.bg"
	add_child(_ground)
	_ground.configure(null)
	_ground.set_floor(EntropyBackdrop.NO_FLOOR, 48.0, 0.0)

	# The miniature level reads left to right in every language (the view
	# pins itself so); a play data card holds it (no new cycle starts).
	_stage = TitleStageView.new()
	_stage.visible = false
	_stage.hold_check = func() -> bool: return consent_dialog() != null
	_opened_msec = Time.get_ticks_msec()
	_stage.wait_check = _next_screens_loading
	_stage.after_step = _feed_ground
	_stage.start(stage_visit, _current_stage_kind())
	add_child(_stage)

	_film = FilmLayer.new()
	_film.use_title_film()
	add_child(_film)

	# A safety net: at large font scales the column can be taller than its
	# room; then it scrolls above the footer (_apply()), from a button too,
	# and the focused button stays in view.
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_frame = MarginContainer.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_frame)

	_column = VBoxContainer.new()
	_column.name = "Column"
	_column.add_theme_constant_override(&"separation", 0)
	_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_frame.add_child(_column)

	_symbol = BrandSymbol.new()
	_symbol.base_width = SYMBOL_WIDTH
	_add_part(_symbol, &"")

	_title = _label(GAME_NAME, UiStyle.HEADER_DISPLAY)
	_title.name = "Title"
	_add_part(_title, &"symbol")

	_subtitle = _label(GAME_SUBTITLE, UiStyle.LABEL_CAPTION)
	_subtitle.name = "Subtitle"
	_subtitle.uppercase = true
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_part(_subtitle, &"subtitle")

	_pitch = _label(I18n.t(PITCH), UiStyle.LABEL_BODY)
	_pitch.name = "Pitch"
	_pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_part(_pitch, &"pitch")

	_legend_row = GridContainer.new()
	_legend_row.name = "OperatorRow"
	_legend_row.columns = GameTypes.OP_SYMBOLS.size()
	_legend_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_row.add_theme_constant_override(&"h_separation", UiStyle.SPACE_4)
	_legend_row.add_theme_constant_override(&"v_separation", UiStyle.SPACE_2)
	# The operators keep their key order (1 to 4) in every language.
	_legend_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for op_type: int in GameTypes.OP_SYMBOLS.size():
		var item: VBoxContainer = VBoxContainer.new()
		item.name = "Operator_%d" % op_type
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_constant_override(&"separation", UiStyle.SPACE_1)
		var view: OperatorView = OperatorView.new()
		view.name = "PillView"
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		view.configure(op_type, Vector2i.ZERO, Vector2i.ZERO)
		item.add_child(view)
		_pill_views.append(view)
		var label: RichTextLabel = RichTextLabel.new()
		label.name = "Name"
		label.bbcode_enabled = false
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.focus_mode = Control.FOCUS_NONE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_meta(&"op_type", op_type)
		label.accessibility_name = Names.spoken(op_type)
		label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
		item.add_child(label)
		_legend_labels.append(label)
		_legend_row.add_child(item)
	_add_part(_legend_row, &"legend")

	_menu = VBoxContainer.new()
	_menu.name = "Menu"
	_add_part(_menu, &"menu")

	_play_button = _button(I18n.t("Play"), UiStyle.BUTTON_PULSE, "")
	_play_button.name = "PlayButton"
	_play_button.pressed.connect(_on_play)
	# Play and its subline are one group with a small gap of their own, so
	# the subline reads as Play's (MENU in the header).
	_play_group = VBoxContainer.new()
	_play_group.name = "PlayGroup"
	_play_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(_play_group)
	_play_group.add_child(_play_button)

	# The level Play starts, under it (MENU in the header); Play's
	# description says the same to a screen reader.
	_play_subline = _label("", UiStyle.LABEL_CAPTION)
	_play_subline.name = "PlaySubline"
	_play_subline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play_subline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_play_subline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_group.add_child(_play_subline)

	_icon_row = HFlowContainer.new()
	_icon_row.name = "IconRow"
	_icon_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_icon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The row knows how many lines it needs only once it has been laid out.
	# While _fit() tries a narrow column it stands on two lines, and a page
	# laid out in that moment kept that height (the engine tells the page
	# only of a least height that ends up another than before): the column
	# stood 25 px too low until the first swipe made it jump.
	_icon_row.sort_children.connect(_on_icon_row_sorted)
	_menu.add_child(_icon_row)

	_level_select_button = _icon_button(I18n.t("Levels"), &"levels", I18n.t("Choose any unlocked level."))
	_level_select_button.name = "LevelSelectButton"
	_level_select_button.pressed.connect(_on_level_select)

	_settings_button = _icon_button(I18n.t("Settings"), &"settings", I18n.t("Accessibility, audio and progress settings."))
	_settings_button.name = "SettingsButton"
	_settings_button.pressed.connect(_on_settings)

	_quit_button = _icon_button(I18n.t("Quit"), &"quit", I18n.t("Closes the game."))
	_quit_button.name = "QuitButton"
	_quit_button.pressed.connect(_on_quit)
	_quit_button.visible = not OS.has_feature("web") and not OS.has_feature("mobile")

	_stars_row = HBoxContainer.new()
	_stars_row.name = "StarsRow"
	_stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars_row.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	_star_icon = Shell.StarRow.new()
	_star_icon.total = 1
	_star_icon.earned = 1
	_star_icon.base_size = STARS_ICON_PX
	_star_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stars_row.add_child(_star_icon)
	_stars_label = _label("", UiStyle.LABEL_NUMERIC)
	_stars_label.add_theme_font_override(&"font", UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM))
	_stars_label.name = "StarsLabel"
	_stars_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stars_row.add_child(_stars_label)
	_add_part(_stars_row, &"stars")

	_key_hint_caps = Keycap.make_rich_label(_step_px(&"caption"))
	_key_hint_caps.name = "KeyHintCaps"
	_add_part(_key_hint_caps, &"stars")

	_footer = HBoxContainer.new()
	_footer.name = "Footer"
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_theme_constant_override(&"separation", UiStyle.SPACE_4)
	add_child(_footer)
	_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_footer_fill = Control.new()
	_footer_fill.name = "FooterFill"
	_footer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(_footer_fill)
	_bar_room = Control.new()
	_bar_room.name = "BarRoom"
	_bar_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_child(_bar_room)

	language_picker = LanguagePicker.new()
	language_picker.name = "LanguageBar"
	language_picker.collapsible = true
	# The flags keep their order in a right-to-left language too.
	language_picker.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(language_picker)
	language_picker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	language_picker.open_changed.connect(_on_bar_open_changed)
	language_picker.minimum_size_changed.connect(_place_bar)

	_build_note()
	_fill_key_hint()
	_link_focus()


## True upright and in the sideways phone form (PORTRAIT, SIDEWAYS in the
## header): the window is narrow or short, so the language bar folds into
## the footer and the menu's labels wrap.
static func narrow_form() -> bool:
	return UiStyle.portrait_form() or UiStyle.form() == UiStyle.FORM_SIDEWAYS


## The window in layout points.
func _view() -> Vector2:
	return get_viewport_rect().size if size.x < 1.0 else size


## Applies the candidates of TitleLayout.candidates() in order and keeps the
## first that fits (see ARRANGEMENTS in the header).
func _fit() -> void:
	if _column == null or _fitting or not is_inside_tree():
		return
	_fitting = true
	var view: Vector2 = _view()
	var upright: bool = UiStyle.portrait_form()
	var touch: bool = not Keycap.hints_shown()
	if narrow_form():
		language_picker.max_row_width = view.x - float(UiStyle.SPACE_2 * 2)
	_note_panel.visible = not _note_label.text.is_empty()
	_fit_note(view)
	var chosen: Dictionary = _choose(view, upright, touch)
	if _note_panel.visible and not bool(chosen[&"fitted"]):
		# No room for both: the note gives way, never the menu (THE NOTE).
		_note_panel.visible = false
		chosen = _choose(view, upright, touch)
	fit_arrangement = chosen[&"arrangement"]
	fit_tier = int(chosen[&"tier"])
	_link_focus()
	var staged: bool = bool(chosen[&"stage"]) and not _band.is_empty()
	var was_shown: bool = _stage.visible
	_stage.visible = staged
	if staged:
		var rect: Rect2 = _band[&"rect"]
		_stage.position = rect.position
		_stage.size = rect.size
		# A band that comes back starts again from its lead of dark; one that
		# stays eases to the new kind.
		if was_shown:
			_stage.set_kind(_current_stage_kind())
		else:
			_stage.start(stage_visit, _current_stage_kind())
		_stage.set_band(_band)
	else:
		if was_shown:
			_stage.stop()
		_band = {}
	_fit_note(view)
	_place_bar()
	_choose_ground_pills()
	_update_processing()
	_fitting = false


## The page is laid out after its row of buttons (see _build()).
func _on_icon_row_sorted() -> void:
	_scroll.queue_sort()


## Applies the candidates in order until one fits; the last one tried, with
## "fitted" (false: none fits, the page scrolls).
func _choose(view: Vector2, upright: bool, touch: bool) -> Dictionary:
	var chosen: Dictionary = {}
	for candidate: Dictionary in TitleLayout.candidates(view, upright, layout_kind, touch):
		chosen = candidate.duplicate()
		chosen[&"fitted"] = false
		# The QUIET pills at the mock's size first, then at PILL_CELL_SMALL,
		# before the candidate gives way to the next.
		for cell: int in ([PILL_CELL, PILL_CELL_SMALL] if bool(candidate[&"pills"]) else [PILL_CELL]):
			_pill_cell = cell
			if _apply(view, candidate, upright):
				chosen[&"fitted"] = true
				return chosen
		var quiet: bool = candidate[&"arrangement"] == TitleLayout.QUIET
		if quiet and int(candidate[&"tier"]) == FIT_HEADING and not _row_fits(_column_w):
			break
	return chosen


## Applies `c` (a TitleLayout candidate) for a window of `view`; true when
## it fits. Leaves the nodes as `c` wants them either way.
func _apply(view: Vector2, c: Dictionary, upright: bool) -> bool:
	var arrangement: StringName = c[&"arrangement"]
	var side: bool = arrangement == TitleLayout.SIDE
	var tight: bool = bool(c[&"tight"])
	var scale: float = UiStyle.font_scale()
	var compact: bool = UiStyle.is_compact(view)
	var edge: int = TitleLayout.edge_px(view, upright, tight)
	_edge = edge
	var foot: Vector2i = TitleLayout.footer_edges(edge, side)
	_foot_start = foot.x
	_foot_end = foot.y
	var gaps: Dictionary = TitleLayout.gaps(tight, compact)

	_symbol.visible = bool(c[&"symbol"])
	_subtitle.visible = bool(c[&"subtitle"])
	var pills: bool = bool(c[&"pills"])
	_legend_row.visible = pills or bool(c[&"legend"])
	for view_node: OperatorView in _pill_views:
		view_node.visible = pills
		var cell: float = float(UiStyle.px(_pill_cell))
		view_node.custom_minimum_size = Vector2(cell, cell)
	_legend_row.add_theme_constant_override(&"h_separation", UiStyle.px(PILL_GAP) if pills else UiStyle.SPACE_4)

	# The game name on one line, as wide as the column allows.
	var px: int = TitleLayout.title_px_at(c[&"title_step"], scale, view, upright)
	_title.add_theme_font_size_override(&"font_size", px)
	_title.add_theme_font_override(&"font", _spaced(UiStyle.font(UiStyle.WEIGHT_BOLD), TITLE_SPACING))
	var font: Font = _title.get_theme_font(&"font")
	var name_width: float = font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var column: float = TitleLayout.column_width(view, arrangement, upright, tight, name_width, scale)
	if narrow_form():
		# Room for the scroll bar when the page scrolls.
		column = minf(column, view.x - 2.0 * float(edge) - float(UiStyle.SPACE_3))
	column = floorf(maxf(UiStyle.SIZE_TARGET, column))
	if name_width > column:
		_title.add_theme_font_size_override(&"font_size", maxi(UiStyle.MIN_TEXT_PX, floori(float(px) * column / name_width * 0.98)))

	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if side else HORIZONTAL_ALIGNMENT_CENTER
	var flag: int = Control.SIZE_SHRINK_BEGIN if side else Control.SIZE_SHRINK_CENTER
	for label: Label in [_title, _subtitle, _pitch]:
		label.horizontal_alignment = align
	for part: Control in [_symbol, _subtitle, _pitch, _legend_row, _menu, _stars_row]:
		part.size_flags_horizontal = flag
	_stars_row.alignment = BoxContainer.ALIGNMENT_BEGIN if side else BoxContainer.ALIGNMENT_CENTER
	_icon_row.alignment = FlowContainer.ALIGNMENT_BEGIN if side else FlowContainer.ALIGNMENT_CENTER
	_column.size_flags_horizontal = flag
	_column.custom_minimum_size = Vector2(column, 0.0)

	# The menu: Play the filled pill, its subline, the icon row of glass
	# pills. The menu row tier gives the menu the whole column sideways and
	# puts each word beside its icon (one line lower).
	var menu_width: float = column if bool(c[&"menu_row"]) and not upright else TitleLayout.menu_width(column, upright)
	_column_w = column
	_menu.custom_minimum_size = Vector2(menu_width, 0.0)
	_menu.add_theme_constant_override(&"separation", int(gaps[&"buttons"]))
	_play_group.add_theme_constant_override(&"separation", UiStyle.px(UiStyle.SPACE_1))
	_icon_row.add_theme_constant_override(&"h_separation", int(gaps[&"buttons"]))
	_icon_row.add_theme_constant_override(&"v_separation", int(gaps[&"buttons"]))
	_play_button.theme_type_variation = UiStyle.BUTTON_PULSE_COMPACT if compact else UiStyle.BUTTON_PULSE
	_play_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, TitleLayout.play_height(view))
	_set_icon_form(bool(c[&"menu_row"]), scale)
	_play_button.add_theme_font_size_override(&"font_size", UiStyle.type_px_at(PLAY_TEXT_STEP, scale))
	_play_subline.add_theme_font_size_override(&"font_size", UiStyle.type_px_at(SUBLINE_STEP, scale))
	_play_subline.custom_minimum_size = Vector2(menu_width, 0.0)
	_subtitle.add_theme_font_size_override(&"font_size", UiStyle.type_px_at(SUBTITLE_STEP, scale))
	_stars_label.add_theme_font_size_override(&"font_size", UiStyle.type_px_at(STARS_STEP, scale))
	_fill_legend()

	# The wrapping texts at a balanced width inside the column.
	_set_wrap(_pitch, _pitch.text, column)
	_set_wrap(_subtitle, _subtitle.text.to_upper(), column)

	# The legend: four across, or two by two when four are wider than the column.
	_legend_row.columns = GameTypes.OP_SYMBOLS.size()
	if _legend_row.get_combined_minimum_size().x > column + 0.5:
		_legend_row.columns = 2

	# The stars and the key hint: in the column or in the footer.
	var hint_shown: bool = c[&"key_hint"] != TitleLayout.PLACE_NONE and Keycap.hints_shown()
	var hint_place: StringName = c[&"key_hint"]
	var stars_place: StringName = c[&"stars"]
	_name_toggle(view, edge, upright, stars_place)
	var bar_reserve: float = _bar_reserve(narrow_form())
	var footer_room: float = view.x - float(_foot_start + _foot_end) - bar_reserve - float(_footer.get_theme_constant(&"separation"))
	_move_part(_stars_row, stars_place == TitleLayout.PLACE_FOOTER)
	# A hidden stars row (a fresh save) takes no room and is not fitted.
	if _stars_row.visible:
		if stars_place == TitleLayout.PLACE_FOOTER:
			_fit_stars_label(footer_room)
			footer_room -= _stars_row.get_combined_minimum_size().x + float(_footer.get_theme_constant(&"separation"))
		else:
			_fit_stars_label(column)
	var fh: float = TitleLayout.footer_height()
	if hint_shown and hint_place == TitleLayout.PLACE_FOOTER:
		var lines: float = _hint_height(footer_room)
		var one: float = _hint_height(100000.0)
		if footer_room < 120.0 or lines > 2.0 * one + 4.0:
			hint_place = TitleLayout.PLACE_COLUMN
		else:
			fh = maxf(fh, lines + 2.0 * float(UiStyle.SPACE_2))
	_hint_place = hint_place if hint_shown else TitleLayout.PLACE_NONE
	_stars_place = stars_place
	_key_hint_caps.visible = hint_shown
	_move_part(_key_hint_caps, hint_place == TitleLayout.PLACE_FOOTER)
	_footer_fill.visible = not (hint_shown and hint_place == TitleLayout.PLACE_FOOTER)
	if hint_place == TitleLayout.PLACE_FOOTER:
		_key_hint_caps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_key_hint_caps.custom_minimum_size = Vector2.ZERO
		_key_hint_caps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_key_hint_caps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		_key_hint_caps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side else HORIZONTAL_ALIGNMENT_CENTER
		_key_hint_caps.custom_minimum_size = Vector2(column, 0.0)
		_key_hint_caps.size_flags_horizontal = Control.SIZE_FILL
	if _stars_row.visible:
		fh = maxf(fh, _stars_row.get_combined_minimum_size().y + 2.0 * float(UiStyle.SPACE_2))
	# The bar's flags grow with the font scale: the footer keeps them inside.
	var toggle: Control = language_picker.toggle_button()
	var open_h: float = (toggle.get_combined_minimum_size().y if toggle != null else UiStyle.SIZE_TARGET) + 2.0 * LanguagePicker.BAR_PAD
	fh = maxf(fh, maxf(open_h, language_picker.get_combined_minimum_size().y) + 2.0 * float(UiStyle.SPACE_1))
	_footer_h = ceilf(fh)
	_place_footer(view)

	_layout_gaps(gaps)
	var needed: float = _column_height(column)
	var bottom: float = _footer_h + float(note_room())
	var top: float = float(edge)
	var fits: bool = true
	_band = {}
	match arrangement:
		TitleLayout.SIDE:
			var rtl: bool = is_layout_rtl()
			var width: float = maxf(column, _column.get_combined_minimum_size().x)
			# The column is centred in the whole height above the footer, as
			# the mock's side column is, not below the edge: COLUMN_TOP_MIN keeps
			# it off the window's top when it is tall.
			top = float(mini(edge, COLUMN_TOP_MIN))
			var room: float = view.y - top - bottom
			var col_top: float = top + maxf(0.0, (room - needed) * 0.5)
			var col_x: float = view.x - float(edge) - width if rtl else float(edge)
			var baseline: float = col_top + _height_before(_title, column) + _title_ascent()
			_band = TitleLayout.stage_band(view, Rect2(col_x, col_top, width, needed), baseline, false, rtl, scale)
			fits = bool(_band[&"fits"]) and TitleStageView.labels_fit(float(int(_band[&"cell"])), scale, _band.get(&"lane", &"narrow"))
		TitleLayout.TOP:
			_band = TitleLayout.stage_band(view, Rect2(), 0.0, true, is_layout_rtl(), scale, bool(c[&"small_band"]))
			fits = bool(_band[&"fits"]) and TitleStageView.labels_fit(float(int(_band[&"cell"])), scale, _band.get(&"lane", &"narrow"))
			var rect: Rect2 = _band[&"rect"]
			top = rect.end.y + float(UiStyle.SPACE_2 if tight else UiStyle.SPACE_4)
		_:
			# Sideways the QUIET column is centred in the whole height above
			# the footer too (the desktop mock's), not below the edge.
			top = float(UiStyle.SPACE_2 if tight else (edge if upright else mini(edge, COLUMN_TOP_MIN)))
	_frame.add_theme_constant_override(&"margin_left", edge)
	_frame.add_theme_constant_override(&"margin_right", edge)
	_frame.add_theme_constant_override(&"margin_top", int(top))
	# A column taller than its room scrolls in a page that ends above the
	# footer (and the note): nothing there may lie over a button of the menu.
	var room_enough: bool = top + needed + bottom <= view.y + 0.5
	_scroll.offset_bottom = 0.0 if room_enough else -ceilf(bottom)
	_frame.add_theme_constant_override(&"margin_bottom", int(ceilf(bottom)) if room_enough else 0)
	return fits and room_enough


## A copy of `base` with `spacing` px between glyphs (cached per base).
func _spaced(base: Font, spacing: int) -> FontVariation:
	var key: String = "%d:%d" % [base.get_instance_id(), spacing]
	if _spaced_fonts.has(key):
		return _spaced_fonts[key]
	var spaced: FontVariation = FontVariation.new()
	spaced.base_font = base
	# An outer variation does not inherit the inner one's axes: copy the
	# weight, or the font falls back to the file's default.
	if base is FontVariation:
		spaced.variation_opentype = (base as FontVariation).variation_opentype
	spaced.spacing_glyph = spacing
	_spaced_fonts[key] = spaced
	return spaced


## Writes the legend's names: the name (Space Grotesk, semibold, stage.ink)
## and its sign in brackets (JetBrains Mono, stage.muted), at the font scale.
func _fill_legend() -> void:
	var scale: float = UiStyle.font_scale()
	var name_px: int = maxi(UiStyle.MIN_TEXT_PX, roundi(float(LEGEND_NAME_PX) * scale))
	var sign_px: int = UiStyle.type_px_at(LEGEND_SIGN_STEP, scale)
	var ink: Color = UiStyle.color(&"stage.ink")
	var muted: Color = UiStyle.color(&"stage.muted")
	for label: RichTextLabel in _legend_labels:
		var op_type: int = int(label.get_meta(&"op_type", 0))
		label.clear()
		label.push_font(UiStyle.font(UiStyle.WEIGHT_SEMIBOLD), name_px)
		label.push_color(ink)
		label.add_text(Names.operator(op_type))
		label.pop()
		label.pop()
		label.push_font(UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM), sign_px)
		label.push_color(muted)
		label.add_text(" [%s]" % Names.sign_of(op_type))
		label.pop()
		label.pop()


## Gives a wrapping label the balanced width for `text` in `column`.
func _set_wrap(label: Label, text: String, column: float) -> void:
	var font: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	var width: float = minf(column, ceilf(BalancedText.balanced_width(text, font, px, column)))
	label.custom_minimum_size = Vector2(width, 0.0)


## The key hint's height at `width` (one line at a very large width).
func _hint_height(width: float) -> float:
	_key_hint_caps.custom_minimum_size = Vector2.ZERO
	_key_hint_caps.size = Vector2(maxf(1.0, width), _key_hint_caps.size.y)
	_key_hint_caps.update_minimum_size()
	return _key_hint_caps.get_combined_minimum_size().y


## The width the footer keeps free for the language bar: in landscape the
## open bar's (it opens in place), upright and on a sideways phone
## (`upright` true, narrow_form()) the folded one's (the open bar is
## centred, over the hidden stars).
func _bar_reserve(upright: bool) -> float:
	var toggle: float = language_picker.toggle_width(language_picker.toggle_name)
	var folded: float = language_picker.get_combined_minimum_size().x if not language_picker.is_open() else toggle
	if upright:
		return maxf(toggle, folded)
	var open: float = LanguagePicker.bar_width(language_picker.toggle_width(false), I18n.LANGUAGES.size(), float(LanguagePicker.BAR_GAP))
	return ceilf(maxf(maxf(open, toggle), language_picker.get_combined_minimum_size().x))


## Shows the language's name on the folded toggle (LanguagePicker NAMED)
## when the footer has room for it: sideways always (the open bar it keeps
## free is wider), upright when the stars on one line, the footer's gap and
## the named toggle fit between the edges (or no stars are shown).
func _name_toggle(view: Vector2, edge: int, upright: bool, stars_place: StringName) -> void:
	var named: bool = true
	if upright and stars_place == TitleLayout.PLACE_FOOTER and _stars_row.visible:
		var font: Font = _stars_label.get_theme_font(&"font")
		var px: int = _stars_label.get_theme_font_size(&"font_size")
		var stars: float = font.get_string_size(_stars_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x \
			+ _star_icon.get_combined_minimum_size().x + float(_stars_row.get_theme_constant(&"separation"))
		var need: float = stars + float(_footer.get_theme_constant(&"separation")) + language_picker.toggle_width(true)
		named = need <= view.x - 2.0 * float(edge)
	language_picker.toggle_name = named


## Moves `part` (StarsRow or KeyHintCaps) into the footer or back into the
## column after its spacer.
func _move_part(part: Control, to_footer: bool) -> void:
	var index: int = _flow_parts.find(part)
	if to_footer:
		if part.get_parent() != _footer:
			AriaSupport.move_subtree(part, _footer, false)
		var at: int = 0 if part == _stars_row else _footer_fill.get_index()
		_footer.move_child(part, mini(at, _footer.get_child_count() - 1))
		_footer.move_child(_footer_fill, _footer.get_child_count() - 1)
		_footer.move_child(_bar_room, _footer.get_child_count() - 1)
		if part == _stars_row and _key_hint_caps.get_parent() == _footer:
			_footer.move_child(_key_hint_caps, _stars_row.get_index() + 1)
	elif part.get_parent() != _column:
		AriaSupport.move_subtree(part, _column, false)
		var gap: Control = _flow_gaps[index]
		_column.move_child(part, gap.get_index() + 1 if gap != null else 0)
	if part == _stars_row:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER if to_footer else Control.SIZE_FILL


## Puts the footer at the bottom edge, _footer_h high, `edge` in from the sides.
func _place_footer(_view_size: Vector2) -> void:
	var rtl: bool = is_layout_rtl()
	_footer.offset_left = float(_foot_end if rtl else _foot_start)
	_footer.offset_right = -float(_foot_start if rtl else _foot_end)
	_footer.offset_bottom = 0.0
	_footer.offset_top = -_footer_h
	_bar_room.custom_minimum_size = Vector2(_bar_reserve(narrow_form()), 0.0)


## Shows the spacer before every shown column part but the first, at its gap.
func _layout_gaps(gaps: Dictionary) -> void:
	var first: bool = true
	for i: int in _flow_parts.size():
		var part: Control = _flow_parts[i]
		var shown: bool = part.visible and part.get_parent() == _column
		var gap: Control = _flow_gaps[i]
		if gap != null:
			gap.visible = shown and not first
			gap.custom_minimum_size = Vector2(0.0, float(int(gaps.get(_flow_keys[i], 0))))
		if shown:
			first = false


## The column's height when it is `column` wide: its shown parts and
## spacers, the wrapping ones measured at the width they will get.
func _column_height(column: float) -> float:
	return _height_before(null, column)


## The height of the column's shown children before `stop` (null: all).
func _height_before(stop: Control, column: float) -> float:
	var total: float = 0.0
	for child: Node in _column.get_children():
		var part: Control = child as Control
		if part == stop:
			break
		if part == null or not part.visible:
			continue
		if part == _menu:
			total += _menu_height()
			continue
		if part is Label and (part as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			var width: float = part.custom_minimum_size.x if part.size_flags_horizontal != Control.SIZE_FILL else column
			part.size = Vector2(maxf(1.0, width), part.size.y)
			part.update_minimum_size()
		elif part == _key_hint_caps:
			part.size = Vector2(column, part.size.y)
			part.update_minimum_size()
		total += part.get_combined_minimum_size().y
	return total


## From the top of the game name's label to its text baseline.
func _title_ascent() -> float:
	var font: Font = _title.get_theme_font(&"font")
	var px: int = _title.get_theme_font_size(&"font_size")
	var box: StyleBox = _title.get_theme_stylebox(&"normal")
	return (box.get_margin(SIDE_TOP) if box != null else 0.0) + font.get_ascent(px)


## The stars line wraps when it is wider than `room` beside its star (a long
## translation at a large font scale), so it never pushes past the window.
func _fit_stars_label(room: float) -> void:
	var font: Font = _stars_label.get_theme_font(&"font")
	var px: int = _stars_label.get_theme_font_size(&"font_size")
	var natural: float = font.get_string_size(_stars_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var beside: float = _star_icon.get_combined_minimum_size().x + float(_stars_row.get_theme_constant(&"separation"))
	var avail: float = floorf(room - beside)
	var wrap: bool = natural > avail + 0.5 and avail > 0.0
	_stars_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	_stars_label.custom_minimum_size = Vector2(avail if wrap else 0.0, 0.0)
	if wrap:
		# Its height at this width now, not a frame later: the footer is
		# measured from it.
		_stars_label.size = Vector2(avail, _stars_label.size.y)
	_stars_label.update_minimum_size()


## The menu's width upright: MENU_WIDTH_UPRIGHT, or `room` when that is narrower.
static func portrait_menu_width(room: float) -> float:
	return TitleLayout.menu_width(room, true)


## The icon row's buttons that are shown (Levels after the first star,
## Quit on desktop builds only).
func _icon_buttons() -> Array[Control]:
	var buttons: Array[Control] = []
	for button: Button in [_level_select_button, _settings_button, _quit_button]:
		if button.visible:
			buttons.append(button)
	return buttons


## The icon row's shown buttons in the lines they take in a menu `width`
## wide (the HFlowContainer's own wrapping: a button goes on the next line
## when it would end past the width); one line when they all fit.
func icon_lines(width: float = -1.0) -> Array[Array]:
	if width < 0.0:
		width = maxf(_menu.custom_minimum_size.x, _icon_row.size.x)
	var gap: float = float(_icon_row.get_theme_constant(&"h_separation"))
	var lines: Array[Array] = []
	var line: Array[Control] = []
	var used: float = 0.0
	for button: Control in _icon_buttons():
		var w: float = button.get_combined_minimum_size().x
		if not line.is_empty() and used + gap + w > width + 0.5:
			lines.append(line)
			line = []
			used = 0.0
		used += (gap if not line.is_empty() else 0.0) + w
		line.append(button)
	if not line.is_empty():
		lines.append(line)
	return lines


## True when the icon row takes one line in a menu `width` wide.
func _row_fits(width: float) -> bool:
	return icon_lines(width).size() <= 1


## The menu's height at its width: Play, its subline (when shown) and the
## icon row's lines.
func _menu_height() -> float:
	var width: float = _menu.custom_minimum_size.x
	var gap: float = float(_menu.get_theme_constant(&"separation"))
	var height: float = _play_button.get_combined_minimum_size().y
	if _play_subline.visible:
		_play_subline.size = Vector2(maxf(1.0, width), _play_subline.size.y)
		_play_subline.update_minimum_size()
		height += float(_play_group.get_theme_constant(&"separation")) + _play_subline.get_combined_minimum_size().y
	var lines: Array[Array] = icon_lines(width)
	if lines.is_empty():
		return height
	height += gap + float(lines.size() - 1) * float(_icon_row.get_theme_constant(&"v_separation"))
	for line: Array in lines:
		var tallest: float = 0.0
		for button: Control in line:
			tallest = maxf(tallest, button.get_combined_minimum_size().y)
		height += tallest
	return height


## The size of a TYPE_SCALE step at font scale 1.0 (Keycap scales it).
static func _step_px(step: StringName) -> int:
	var spec: Array = UiStyle.TYPE_SCALE[step]
	var px: int = spec[0]
	return px


func _build_note() -> void:
	_note_panel = PanelContainer.new()
	_note_panel.name = "BrowserNote"
	_note_panel.visible = false
	add_child(_note_panel)

	# Upright Dismiss stands under the text (PORTRAIT), else beside it.
	var portrait: bool = UiStyle.portrait_form()
	var row: BoxContainer = VBoxContainer.new() if portrait else HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiStyle.SPACE_2 if portrait else UiStyle.SPACE_4)
	_note_panel.add_child(row)

	_note_label = _label("", UiStyle.LABEL_BODY)
	_note_label.name = "NoteLabel"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_scroll = ScrollContainer.new()
	_note_scroll.name = "NoteScroll"
	_note_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_note_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_note_scroll)
	_note_scroll.add_child(_note_label)

	_dismiss_button = _button(I18n.t("Dismiss"), UiStyle.BUTTON_GLASS, I18n.t("Hides the browser recommendation."))
	_dismiss_button.name = "DismissNoteButton"
	_dismiss_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dismiss_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	# One short word: a wrapping button reports no minimum width, so in a
	# shrinking slot it would fall to 44 px and break letter by letter.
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
	var touch_points: Variant = JavaScriptBridge.eval("navigator.maxTouchPoints || 0", true)
	if user_agent is String:
		var agent_text: String = user_agent
		show_browser_note(browser_note(agent_text, int(touch_points) if touch_points is int or touch_points is float else 0))


## The focus links of the menu (LANGUAGE in the header): Play, the icon
## row's lines, Dismiss, top to bottom (wrapping round), Left / Right along
## each icon line; then Down from the lowest of them to the bar.
func _link_focus() -> void:
	if _icon_row == null:
		return
	var lines: Array[Array] = icon_lines()
	var dismiss: Control = _dismiss_button if _dismiss_button != null and _dismiss_button.is_visible_in_tree() else null
	var order: Array[Control] = [_play_button]
	for line: Array in lines:
		order.append(line[0] as Control)
	if dismiss != null:
		order.append(dismiss)
	Shell.link_column(order, true)
	if not lines.is_empty():
		Shell.link_lines(lines)
		var above: Control = _play_button
		var below: Control = dismiss if dismiss != null else _play_button
		for button: Control in lines[0]:
			button.focus_neighbor_top = button.get_path_to(above)
		for button: Control in lines[lines.size() - 1]:
			button.focus_neighbor_bottom = button.get_path_to(below)
		_play_button.focus_neighbor_bottom = _play_button.get_path_to(lines[0][0] as Control)
		if dismiss != null:
			dismiss.focus_neighbor_top = dismiss.get_path_to(lines[lines.size() - 1][0] as Control)
		else:
			_play_button.focus_neighbor_top = _play_button.get_path_to(lines[lines.size() - 1][0] as Control)
	if language_picker == null or language_picker.focus_target() == null:
		return
	# Down from the bottom line of the menu reaches the bar, Up from the bar
	# returns to the last menu button (Quit on desktop). The note's Dismiss
	# button is below the menu, so then it is the one above the bar.
	var menu_last: Array[Control] = []
	if not lines.is_empty():
		for button: Control in lines[lines.size() - 1]:
			menu_last.append(button)
	else:
		menu_last = [_play_button]
	if dismiss != null:
		menu_last = [dismiss]
	var bar: Control = language_picker.focus_target()
	for control: Control in menu_last:
		control.focus_neighbor_bottom = control.get_path_to(bar)
	for each: Button in language_picker.all_buttons():
		each.focus_neighbor_top = each.get_path_to(menu_last[menu_last.size() - 1])


## Gives the note its size and its place above the footer (THE NOTE): its
## text is as wide as its one line or what the window leaves it, as high as
## its lines at that width, at most what keeps the note NOTE_SHARE of `view`
## high. It stands under the column: at the column's edge in SIDE, else in
## the middle.
func _fit_note(view: Vector2) -> void:
	if not _note_panel.visible:
		return
	var upright: bool = UiStyle.portrait_form()
	var box: StyleBox = _note_panel.get_theme_stylebox(&"panel")
	var pad: Vector2 = box.get_minimum_size() if box != null else Vector2.ZERO
	var side: float = float(UiStyle.SPACE_4 if narrow_form() else UiStyle.SPACE_6)
	var button: Vector2 = _dismiss_button.get_combined_minimum_size()
	var gap: float = float(UiStyle.SPACE_2 if upright else UiStyle.SPACE_4)
	var inner: float = maxf(120.0, view.x - 2.0 * side - pad.x - (0.0 if upright else gap + button.x))
	if not upright:
		var line: float = _note_label.get_theme_font(&"font").get_string_size(_note_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _note_label.get_theme_font_size(&"font_size")).x
		inner = minf(inner, ceilf(line) + 2.0)
	var cap: float = maxf(UiStyle.SIZE_TARGET, view.y * NOTE_SHARE - pad.y - (gap + button.y if upright else 0.0))
	_note_label.size = Vector2(inner, _note_label.size.y)
	var need: float = maxf(_note_label.get_minimum_size().y, _note_label.custom_minimum_size.y)
	if need > cap:
		# The scroll bar takes some width: measure the text again without it.
		var bar_width: float = _note_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		_note_label.size = Vector2(inner - bar_width, _note_label.size.y)
		need = maxf(_note_label.get_minimum_size().y, _note_label.custom_minimum_size.y)
	_note_scroll.custom_minimum_size = Vector2(inner, minf(need, cap))
	var note: Vector2 = _note_panel.get_combined_minimum_size()
	var x: float = floorf((view.x - note.x) * 0.5)
	if fit_arrangement == TitleLayout.SIDE:
		x = view.x - float(_edge) - note.x if is_layout_rtl() else float(_edge)
	x = clampf(x, 0.0, maxf(0.0, view.x - note.x))
	_note_panel.size = note
	_note_panel.position = Vector2(x, view.y - _footer_h - float(UiStyle.SPACE_2) - note.y)


## The height the browser note keeps free under the column: while it is
## shown its height and a gap, else 0.
func note_room() -> int:
	if _note_panel == null or not _note_panel.visible:
		return 0
	return int(ceilf(_note_panel.get_combined_minimum_size().y)) + UiStyle.SPACE_4 + UiStyle.SPACE_2


## The height of the footer the language bar sits in.
func footer_height() -> float:
	return _footer_h


## Lays the language bar over the footer (see LANGUAGE in the header).
func _place_bar() -> void:
	if language_picker == null or _footer == null:
		return
	var view: Vector2 = _view()
	var bar_size: Vector2 = language_picker.get_combined_minimum_size()
	var upright: bool = narrow_form()
	var rtl: bool = is_layout_rtl()
	var x: float = float(_foot_end) if rtl else view.x - float(_foot_end) - bar_size.x
	if upright and language_picker.is_open():
		x = (view.x - bar_size.x) * 0.5
	var y: float = view.y - _footer_h * 0.5 - bar_size.y * 0.5
	language_picker.size = bar_size
	language_picker.position = Vector2(roundf(maxf(0.0, x)), roundf(y))
	# Upright the open bar is centred over the stars: they step aside.
	_stars_row.modulate.a = 0.0 if upright and language_picker.is_open() and _stars_row.get_parent() == _footer else 1.0


func _on_bar_open_changed(_open: bool) -> void:
	_place_bar()
	_link_focus()


## Puts the focus on the language bar (Main calls it after a language change).
func focus_language_picker() -> void:
	if language_picker != null and language_picker.focus_target() != null:
		Shell.focus_silently(language_picker.focus_target())


## The key hint, plain and with keycaps, for the current bindings and look.
func _fill_key_hint() -> void:
	_key_hint_caps.visible = Keycap.hints_shown() and _hint_place != TitleLayout.PLACE_NONE
	Keycap.fill_rich_text(_key_hint_caps, key_hint_caps_text(), _step_px(&"caption"), UiStyle.color(&"stage.muted"), Color.WHITE, true)


## Play's subline and description, the continue target, the star total,
## and what a fresh save hides (MENU in the header). A change while the
## title is open links and fits it again.
func _refresh_progress() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	var level_node: Shell.LevelsScript = Shell.levels()
	_continue_level = 0
	var total_stars: int = 0
	var max_stars: int = GameTypes.LEVEL_COUNT * 3
	if save_node != null and level_node != null:
		total_stars = save_node.total_stars()
		max_stars = level_node.get_level_count() * 3
		for n: int in range(level_node.get_level_count(), 0, -1):
			if save_node.is_unlocked(n) and level_node.has_level(n):
				_continue_level = n
				break
		var lead: int = save_node.first_stretch_lead(level_node.has_level)
		if lead > 0:
			_continue_level = lead

	_play_button.text = I18n.t("Play")
	_play_button.accessibility_name = I18n.t("Play")
	if _continue_level == 0:
		_play_button.accessibility_description = I18n.t("Opens the level select.")
		_play_subline.text = ""
	else:
		var meta: Dictionary = level_node.get_level_meta(_continue_level)
		var level_name: String = str(meta.get("name", "Level %d" % _continue_level))
		# The fallback name of a level without a file is a template of its own
		# (as in level_select.gd); a name from a level file is level data.
		level_name = (I18n.t("Level %d") % _continue_level) if level_name == "Level %d" % _continue_level else I18n.t_data(level_name)
		_play_button.accessibility_description = I18n.t("Starts level %d, %s.") % [_continue_level, level_name]
		_play_subline.text = I18n.t("Level %d · %s") % [_continue_level, level_name]
	_play_subline.visible = not _play_subline.text.is_empty()
	_play_button.tooltip_text = _play_button.accessibility_description
	_stars_label.text = I18n.tn("%d of %d star", "%d of %d stars", max_stars) % [total_stars, max_stars]
	# Levels and the stars wait for the first star (a fresh save).
	var won: bool = total_stars > 0
	var changed: bool = _level_select_button.visible != won or _stars_row.visible != won
	_level_select_button.visible = won
	_stars_row.visible = won
	if changed and is_inside_tree():
		_link_focus()
		_fit.call_deferred()


## The text under Play ("" when it is hidden).
func play_subline() -> String:
	return _play_subline.text if _play_subline.visible else ""


## Colours and boxes that are not in the Theme (the stage inks, the
## subtitle's spacing, the note's calm box, the key hint caps), and whether
## the QUIET pills turn.
func _apply_settings() -> void:
	Shell.style_tree(self)
	var ink: Color = UiStyle.color(&"stage.ink")
	var muted: Color = UiStyle.color(&"stage.muted")
	_pitch.add_theme_color_override(&"font_color", ink)
	_subtitle.add_theme_color_override(&"font_color", muted)
	_subtitle.add_theme_font_override(&"font", _spaced(UiStyle.font(UiStyle.WEIGHT_MEDIUM), SUBTITLE_SPACING))
	_title.add_theme_font_override(&"font", _spaced(UiStyle.font(UiStyle.WEIGHT_BOLD), TITLE_SPACING))
	# Each operator name sits on an opaque plate of the ground, drawn after
	# its pill (and so over the pill's aura), so a lit pill never lowers the
	# name's contrast.
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = UiStyle.color(&"board.bg")
	plate.set_corner_radius_all(6)
	plate.set_content_margin_all(0.0)
	for label: RichTextLabel in _legend_labels:
		label.add_theme_stylebox_override(&"normal", plate)
	_fill_legend()
	_stars_label.add_theme_color_override(&"font_color", ink)
	_play_subline.add_theme_color_override(&"font_color", muted)
	_note_panel.add_theme_stylebox_override(&"panel", UiStyle.calm_box(float(UiStyle.SPACE_4), float(UiStyle.SPACE_3)))
	_fill_key_hint()
	_update_processing()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply_settings()
	_fit.call_deferred()


## A resize picks the arrangement of the look as it is now (see
## ARRANGEMENTS in the header).
func _on_resized() -> void:
	layout_kind = _current_stage_kind()
	_fit()


func _on_bindings_changed(_action: StringName) -> void:
	_fill_key_hint()
	_fit.call_deferred()


## Key hints came back (a key pressed on a touch phone): the key line shows.
func _on_key_hints_changed() -> void:
	_fill_key_hint()
	_fit.call_deferred()


## A card was answered: the next question when there is one (age first,
## then terms), else the menu again with Play focused.
func _on_consent_answered(_choice: StringName) -> void:
	# An answer is one the player has read the question of.
	TapGuard.changed()
	# The answered card frees itself at the end of the frame. It stays in the
	# tree until then (the finger that answered is still on it, and the engine
	# asks it), hidden and under another name: the next card gets the name
	# "PlayDataConsent" (screen readers and tests find it so).
	if _consent != null and _consent.get_parent() == self:
		_consent.name = "AnsweredConsent"
		_consent.hide()
	_consent = null
	var next: StringName = PlayDataConsent.mode_to_ask()
	if next != PlayDataConsent.MODE_NONE:
		show_consent(next)
		return
	_block_menu(false)
	_stage.refresh_processing()
	_update_processing()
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
