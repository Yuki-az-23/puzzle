extends Control
## The game screen's HUD (scene: hud.tscn). There is no side panel (spec
## 15.34 draft, design docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md
## Part B): every part is a direct child of the HUD, placed in its rect of
## BoardLayout.plan() (LAYOUT below) round the board:
##   corners        MenuButton ("Levels", the levels icon; it goes to level
##                  select) top left; the language flag (LanguagePicker)
##                  and SettingsButton top right
##   LevelLabel     the level name on one line, centred: "Level 18:
##                  Fragment, Gather, Resolve", shortened to "Lv 18: ..."
##                  only when the full text does not fit, then cut with
##                  "..." (short_level_title()). The accessible name is
##                  always the full title and the world; the tooltip the
##                  line's whole text and the world
##   CountLine      (an HFlowContainer) the wave readout (WaveIndicator,
##                  "NEXT WAVE 4 of 5" and one pip per wave, spec 15.14),
##                  the score with its stars and their marks (ScoreDisplay)
##                  and the wave timer (PulseTimer)
##   ComboLine      (an HFlowContainer) the required combos (ComboGoals),
##                  the wave per source (WavePreview, until Task 16 of the
##                  plan drops it) and ZoneProgress: one row per Observer
##                  (tag, accepted types, LED meter, "delivered/need"; a
##                  waiting Observer, spec 15.29, also up to three waiting
##                  marks, see ZONE ROWS)
##   Status         the help sentence (help_label()), centred above the
##                  board, at most two lines, cut with "..." after that (one
##                  line when the plan takes help_one_line); its tooltip and
##                  accessible name keep it whole
##   EntropyGauge   the thin gauge under the board, hidden on levels without
##                  entropy
##   the control row: the operator tray (OperatorTray, named "Operators" for
##                  screen readers; on the web src/ui/aria_support.gd puts
##                  "Operators: " before the first tray button's
##                  description), the rewind buttons (RewindControl, spec
##                  15.19), Rotate, Remove, Hint, Tutorial, Restart and the
##                  "Hide notes" / "Show notes" toggle (MistakesButton, only
##                  while the board marks the mistakes of the last attempt,
##                  spec 15.11, set_mistakes_available(); it emits
##                  mistakes_toggled), in one HFlowContainer: "ControlRow"
##                  sideways (the tray first), "ButtonRow" upright, where the
##                  tray has its own row
##   PulseButton    the one filled pill: sideways at the control row's end,
##                  upright in the bottom trailing corner
##   KeyLine        the keys of the shown controls (KEY LINE)
## The board's WavePacer drives WaveIndicator and PulseTimer. There is no
## separate turn counter: a turn is a wave.
##
## LAYOUT (spec 15.34 draft; src/ui/board_layout.gd, BoardLayout)
##   On every re-fit (a resize, a part that changed its size, a reveal, the
##   language, the theme) _relayout() measures the parts (_measure_parts():
##   the corners, the level line on one line, the count and combo lines as
##   they wrap at the inner width, two lines of help, the gauge, the
##   control row or, upright, the button row and the tray, and the key line
##   while it is wanted), asks BoardLayout.plan() for the view, the form,
##   the grid and the level, mirrors the plan in right to left
##   (BoardLayout.mirrored()) and puts each part in its rect (_apply_plan()).
##   A part with no rect is hidden (the header lines, the key line). The
##   plan decides what gives way, in its order (key line, gaps, the level
##   line into the corners' row, one line of help, the cell to its floor,
##   then the page scrolls; upright first the tray's words and a row of its
##   own). layout_plan() gives the last plan (for tests); board_area() is
##   the plan's board rect grown by BoardLayout.margin(), in the HUD's
##   coordinates; page_min_height() is the page the board makes scroll when
##   the plan took page_scroll (GameBoard._update_page()), 0 otherwise.
##   set_grid_size() tells the HUD the grid; board_area_changed tells the
##   board to lay out again. The sideways phone form (UiStyle.FORM_SIDEWAYS)
##   is laid out as landscape stacked until the wings arrive (Task 14 of
##   the plan); until then every view is stacked.
##
## REVEAL (simpler start, src/systems/hud_reveal.gd): the board calls
## apply_reveal(HudReveal.shown_controls(level, show_all)) with the ids
## (node names) of the controls this level shows; every other managed
## control is hidden (Rotate from level 2, the score from 3, the wave list
## from 4, Remove and the rewind buttons from 5; the wave timer only on
## auto-pulse levels; the gauge and the combo goals by the level's data).
## The tray hides the tiles of types the level does not offer itself
## (OperatorTray SHOWN TILES). Hidden controls take no room (the lines are
## measured without them), and the Tutorial pill shows only while it is
## both revealed and available (_tutorial_shown()). first_focus() and
## info_first_focus() give the first shown control, so Tab never lands on a
## hidden one. Before the first apply_reveal() everything is shown. The
## keys of a hidden control still work; the board decides them as before.
##
##     const Hud := preload("res://src/ui/hud.gd")
##
## The HUD only shows values and reports button presses through signals; the
## board (game_board.gd) owns the game state and calls the set_* methods.
## Everything is built in code in _ready(). The HUD sets UiStyle.theme() on
## itself (so it looks the same with or without Main above it) and its own
## parts use UiStyle type variations: HEADER_LARGE (HEADER_SMALL in the
## compact layout) for the level name, LABEL_STATUS / LABEL_STATUS_ERROR for
## the help sentence, BUTTON_ICON / BUTTON_RAIL for the small buttons and
## BUTTON_PULSE for Pulse (glass pills, DARK STAGE LOOK). The operator
## tray's buttons are black-glass pills too, each with the board's operator
## glass pill on it (OperatorTray LOOK). Call apply_theme() after a settings
## change.
##
## COMPACT LAYOUT (spec 15.16): when the view is smaller than 1280x720 or
## upright (UiStyle.is_compact()) the level name is HEADER_SMALL, the
## score, combos, gauge, wave chips and timer use their `compact` forms
## and Pulse BUTTON_PULSE_COMPACT. Targets stay 44 px and text 12 px.
##
## TUTORIAL PILL (spec 15.30; `tutorial_button`, "TutorialButton")
##   A round black-glass icon button (ICON BUTTONS: ? in a circle) named
##   "Tutorial", the Tutorial key (KeyBindings.TUTORIAL, default T) in its
##   tooltip and description; it emits tutorial_pressed and the board opens
##   the level's tutorial (GameBoard.request_tutorial(&"button")). Like Hint
##   it is disabled outside planning (set_mode()), and a press of it while
##   disabled (a click, a tap, Enter / Space) still emits tutorial_pressed,
##   so the board says why on the status line (touch has no tooltip; as for
##   the rewind buttons). set_tutorial_available() hides it on a level with
##   nothing to show; otherwise it is always on screen, right after Hint in
##   the control row. On a touch phone its tooltip has no "Shortcut:"
##   sentence; its accessible description always keeps the key.
##
## REWIND (spec 15.19; src/ui/rewind_control.gd, `rewind_control`)
##   Two buttons: RewindButton (tap = one wave back, hold 0.7 s = to wave 1;
##   it carries the stamina as three pips and the number "2 of 3") and
##   RewindFirstButton ("To wave 1", the same as the hold, for players who
##   cannot hold; it shows its cost as one pip and the number). The HUD only
##   places them in the control row and passes the board's state on
##   (set_rewind_state()); the board connects to the control's signals. They
##   never change parents. While a press of it (or of the rewind key) is
##   down (RewindControl.press_down()) a re-fit waits for press_released,
##   so a window re-fitted or turned mid-press (spec 15.25) never drops the
##   press half-way.
##
## PULSE WORD: Pulse shows its play triangle with the word "Pulse" (and the
##   replay's skip sign with "Skip"), and the icon alone where its widest
##   face with the word does not fit its rect (_fit_pulse()). The tooltips
##   and accessible descriptions keep the name and the keys.
##
## DARK STAGE LOOK (game look spec sections 8, 10 and 11; Phase 2)
##   The HUD floats on the stage: no panel, no box and no calm backing
##   behind any part. Every button is a black-glass pill (GlassPillBox,
##   UiStyle.pill_button_box(&"glass", ...): the corners, the control row,
##   the rewind buttons, the tray's operator pills); Pulse (BUTTON_PULSE /
##   BUTTON_PULSE_COMPACT) is the one filled pill, stage.fill with on.stage
##   ink. Focus: the focus.ring ring with the focus.gap always; a glass pill
##   also brightens (a faint lift) and a warm light.solus halo surrounds it
##   (none in high contrast or under reduced motion); the focus box paints
##   no fill or edge over the state box, so a disabled or pressed pill keeps
##   its look with focus. Disabled: glass at half alpha with no highlight
##   and a faded dashed edge, Pulse hollow and dashed; pressed: a heavier
##   light.solus edge. The help sentence is stage.ink. The wave heading is
##   small JetBrains Mono capitals; numbers (score, Observer counts, wave
##   readout, timer) are JetBrains Mono. Each Observer row is an LED
##   segment meter (lit segments in light.solus, the count written beside
##   it, so the meter is never colour alone). The wave pips, the earned
##   stars and their marks, the done combo marks, the meters, the rewind
##   pips and the auto-pulse ring light in light.solus; unlit stars and the
##   ring's track are stage.muted. The read-only info controls draw their
##   focus ring only for visible (keyboard) focus: has_focus(true), so a tap
##   on a phone leaves no ring. While planning a faint warm halo breathes
##   around Pulse with the music phrase (UiStyle.glow_level, one breath per
##   4 s, never a flash; still under reduced motion, absent in high
##   contrast). The gauge colours, the banner and flash, the dialogs and the
##   tutorial stage keep the Synth Console look for now (spec section 8).
##
## ICON BUTTONS (src/ui/hud_icons.gd, HudIcons): Levels, Restart, Settings,
## Hint, Tutorial, Rotate and Remove are round 44 px icon buttons
## (UiStyle.BUTTON_ICON) with no word and no keycap on them; Pulse is the
## play triangle with "Pulse" (the skip sign with "Skip" in the replay;
## PULSE WORD), and the mistakes toggle keeps its word. Each keeps its
## name as its accessible name, and its tooltip names it, says what it
## does and draws the keys as keycaps ("Rotate: Turns the selected
## operator. Shortcut: R"); the accessible descriptions say the keys in
## plain text ("Shortcut: X, Delete or Backspace."). The icons that mean
## time (play, skip, rewind, to wave 1) are never mirrored in Hebrew.
## KEY LINE (simpler start; spec 15.34 draft): `key_line` ("KeyLine"), the
## last line of the screen, writes the keys of the controls shown now as
## "1-4 pick · R turn · X remove · B rewind · H hint · T tutorial · P pulse"
## (KEY_LINE_TEMPLATES, one catalog key each, joined through one more;
## HudReveal says which are shown; an action with no key is left out;
## Restart is not on it). It follows refresh_key_hints() (bindings, key
## hints coming or going), apply_reveal(), the language and the theme. It
## is hidden while key hints are (a touch phone), and it is the first part
## to give way (BoardLayout's key_line step).
## refresh_key_hints() reads the keys from KeyBindings. It runs when the
## HUD is built and whenever the mode changes; call it after the bindings
## change and when key hints come back (the board does both). While key
## hints are hidden (a touch phone with no key pressed yet, KeyHints, spec
## 15.23) the tray and the rewind buttons draw no keys and the tooltips
## leave "Shortcut:" out; the accessible descriptions are the same.
##
## Languages (spec 15.22): every text the HUD writes is in the active
## language (I18n). Texts handed in (the level and world name, the status
## line, the hint note) are shown as given, so the caller translates them.
## Right to left (Hebrew) the plan is mirrored (Levels top right, Pulse
## bottom left upright), the text parts follow the language, and the drawn
## rows mirror their own drawing (the ZoneProgress rows, _row_x(); the wave
## indicator, combo goals, stars and pulse timer). The operator tray stays
## left to right.
##
## ZONE ROWS (spec 15.29): set_zones() takes the board's entries with
## `need` (required + waiting marks), `waiting` (the marks) and `waits` (a
## waiting Observer). Each row's width is reserved per level: the widest
## count it may show (need = required + GameTypes.WAITING_CAP on a waiting
## row, else its need) plus, on a waiting row, room for three marks. The
## reserve only grows and starts again with set_level_title() (or when the
## number of rows changes), so the combo line never widens mid-level.
## Each row's accessibility_name is its progress sentence and its
## accessibility_description the waiting sentence ("O2 has waited 2 waves;
## it now asks for 6.", "" without marks); the list's name says both.
## zone_waiting_marks(index) gives the marks a row shows (for tests).

signal pulse_pressed()
signal hint_pressed()
## The Tutorial pill was pressed (spec 15.30; the board opens the tutorial).
signal tutorial_pressed()
signal restart_pressed()
signal menu_pressed()
signal settings_pressed()
## A tray button was pressed (GameTypes.OpType).
signal operator_chosen(op_type: int)
signal rotate_pressed()
signal remove_pressed()
## The mistakes toggle was pressed; `shown` is the new state.
signal mistakes_toggled(shown: bool)
## Portrait form only: board_area() changed (a resize, the grid size, a row
## that wraps differently). The board lays the grid out again.
signal board_area_changed()

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const WavePreview := preload("res://src/ui/wave_preview.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const Names := preload("res://src/systems/names.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const PulseTimer := preload("res://src/ui/pulse_timer.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Shell := preload("res://src/main/main.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
## KEY LINE: the text size (before the font scale) and the items, in order:
## the control's reveal id, its action and its template with the key token
## (catalog keys, each a whole phrase of its own).
const KEY_LINE_PX: int = 12
const KEY_LINE_IDS: Array[StringName] = [
	&"OperatorTray", &"RotateButton", &"RemoveButton", &"RewindControl", &"HintButton",
	&"TutorialButton", &"PulseButton",
]
const KEY_LINE_ACTIONS: Array[StringName] = [
	KeyBindings.SELECT_OP_1, KeyBindings.ROTATE, KeyBindings.REMOVE, KeyBindings.REWIND, KeyBindings.HINT,
	KeyBindings.TUTORIAL, KeyBindings.PULSE,
]
const KEY_LINE_TEMPLATES: Array[String] = [
	"{key:select_op_1}-{key:select_op_4} pick", "{key:rotate_operator} turn", "{key:remove_operator} remove",
	"{key:rewind_wave} rewind", "{key:show_hint} hint", "{key:open_tutorial} tutorial", "{key:start_pulse} pulse",
]
const HudIcons := preload("res://src/ui/hud_icons.gd")

## Plan phase: everything enabled, the main button says "Pulse".
const MODE_PLAN: StringName = &"plan"
## Cascade replay: the tray is locked, the main button says "Skip".
const MODE_REPLAY: StringName = &"replay"
## Level over or failed to load: tray and main button disabled.
const MODE_LOCKED: StringName = &"locked"

## The level line's short form ("Lv 25: ...") replaces "Level 25: ..." only
## when the full text would not fit on one line (style spec 4.3 item 3).
const LEVEL_PREFIX_FULL: String = "Level %d: %s"
const LEVEL_PREFIX_SHORT: String = "Lv %d: %s"
## Space between the parts of the panel (UiStyle.COMPACT_GAP when compact).
const SEPARATION: int = 6
## Keycap size on the small buttons and on Pulse.
## Below this view width (points) Pulse and Skip show their icon only
## (ICON BUTTONS in the header).
const PULSE_WORD_MIN_WIDTH: float = 400.0
## Most segments of a collector's LED meter.
const METER_MAX_SEGMENTS: int = 16
## Gap between the buttons of the edit row and of the button row.
const ROW_GAP: int = 8
## Redraws of the Pulse button's halo per second (it breathes slowly).
const GLOW_FPS: float = 20.0
## Upright tablets (TABLET PANEL in PORTRAIT): Pulse's widest width in
## points (253 px at 1024x1366), so the largest tablet keeps a Pulse of a
## comfortable size; a longer label keeps its own width. BoardLayout's
## number (spec 15.34 draft), aliased here.
const TABLET_PULSE_MAX: float = BoardLayout.TABLET_PULSE_MAX
const ZONE_ROW_GAP: int = 12
## LAYOUT: the gap between the parts of a header line, and the help
## sentence's widest width (before the font scale).
const HEADER_GAP: int = 12
const HELP_MAX_W: int = 640
## Smallest width of an Observer row's LED meter in the combo line.
const ZONE_METER_MIN: float = 48.0
## A waiting mark in an Observer row (ZONE ROWS): its radius as a share of
## the row's height, and the gap after each mark.
const ZONE_MARK_RADIUS: float = 0.18
const ZONE_MARK_GAP: float = 3.0
var entropy_gauge: EntropyGauge = null
var wave_preview: WavePreview = null
var operator_tray: OperatorTray = null
var score_display: ScoreDisplay = null
## The wave / turn readout and heading of the wave list (spec 15.14).
var wave_indicator: WaveIndicator = null
## Required combos with their state (hidden when the level needs none).
var combo_goals: ComboGoals = null
## Planning time / auto-pulse countdown above the Pulse button (spec 15.14).
var pulse_timer: PulseTimer = null
var pulse_button: Button = null
var hint_button: Button = null
## The Tutorial pill next to Hint (spec 15.30, TUTORIAL PILL in the header).
var tutorial_button: Button = null
## The level has a tutorial to open (set_tutorial_available()); the pill is
## shown exactly then (TUTORIAL PILL in the header).
var _tutorial_available: bool = true
## REVEAL: the managed ids (HudReveal.CONTROL_IDS) the last apply_reveal()
## hid; empty before it (everything shown).
var _reveal_hidden: Dictionary[StringName, bool] = {}
## What the board last asked of the gauge (set_entropy_visible()), before
## the reveal is applied to it.
var _entropy_wanted: bool = true
var restart_button: Button = null
var menu_button: Button = null
var settings_button: Button = null
## The language button right of the level title and the score (spec 15.22).
var language_picker: LanguagePicker = null
var rotate_button: Button = null
var remove_button: Button = null
## Shows / hides the mistake markers; hidden when the board has none.
var mistakes_button: Button = null
## The rewind buttons and the stamina readout (spec 15.19).
var rewind_control: RewindControl = null

## The key-hint line under the last row (KEY LINE): the keys of the shown
## controls, written as words with caps; hidden while key hints are.
var key_line: RichTextLabel = null
var _key_line_wanted: bool = false
var _button_row: HFlowContainer = null
## The Pulse button's minimum width with its planning face (the play
## triangle and "Pulse"), measured by _pulse_button_widest().
var _pulse_planning_width: float = 0.0
## The same with the triangle alone (PULSE WORD).
var _pulse_planning_bare_width: float = 0.0
## The Pulse button's minimum width with its replay face: the skip sign
## and "Skip", and the sign alone (_pulse_button_widest()).
var _skip_full_width: float = 0.0
var _skip_bare_width: float = 0.0
## The Pulse button's tallest minimum height over those labels (portrait: the
## panel keeps one height between planning and replay).
var _pulse_tallest: float = 0.0
## True when the replay face leaves out "Skip" because the sign and the
## word do not fit the Pulse button's room (_place_rewind()).
var _skip_bare: bool = false
## A layout left the rewind control in its row because a press was down
## (REWIND in the header); it is placed again when the press is over.
var _rewind_move_waiting: bool = false
## Portrait: Pulse shows its triangle without "Pulse" (PULSE WORD).
var _pulse_bare: bool = false
var _compact: bool = false
## The breathing halo around the Pulse button (drawn by _draw_pulse_glow()).
var _pulse_glow: GlassPillBox = null
var _glow_clock: float = 0.0
var _glow_redraw: float = 0.0
var _level_label: Label = null
## The level line's number and name (set_level_title()).
var _level_number: int = 0
var _level_name: String = ""
var _world_name: String = ""
var _status_label: Label = null
## The Observer rows: an HFlowContainer in the combo line (rows side by
## side where they fit).
var _zones_box: Container = null
var _zones: Array[Dictionary] = []
## Per row, the count it reserves width for this level (ZONE ROWS).
var _zone_reserve: PackedInt32Array = PackedInt32Array()
var _mode: StringName = MODE_PLAN
var _status_is_error: bool = false
## True while the status line shows the level's cue (spec 15.30, set_status()
## with `cue`): upright it then shows the whole cue (CUE LINES in PORTRAIT).
var _status_cue: bool = false
## The status line's text as given to set_status() (the label may show the
## cue's shorter form instead, CUE LINES) and the cue's shorter form.
var _status_full: String = ""
var _status_cue_short: String = ""
## The level's hint text, read only by the screen reader (set_hint_note()).
var _hint_note: String = ""
## Portrait form (spec 15.25), fixed when the HUD is built: Main reopens the
## screen when the window turns (UiStyle.portrait_form()).
var _portrait: bool = false
## Portrait: the grid size the board lays out (set_grid_size()).
var _grid_cells: Vector2i = Vector2i(1, 1)
## Portrait: the board's area (board_area()) and the HUD size it was made for.
var _board_area: Rect2 = Rect2()
var _laying_out: bool = false
## LAYOUT: the header's count line and combo line (HFlowContainers).
var _count_line: HFlowContainer = null
var _combo_line: HFlowContainer = null
## LAYOUT: the last plan, the view it was made for, the page height it
## asks for (page_min_height()) and whether a layout is queued.
var _plan: Dictionary = {}
var _plan_for: Vector2 = Vector2(-1.0, -1.0)
var _page_need: float = 0.0
var _relayout_queued: bool = false
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.theme()
	_portrait = UiStyle.portrait_form()
	_build()
	_style_rail()
	_apply_compact(UiStyle.is_compact(size) or _portrait, true)
	_layout_panel()
	set_mode(MODE_PLAN)


func _process(delta: float) -> void:
	# The Pulse button's halo breathes while planning (a few redraws a second).
	_glow_clock += delta
	_glow_redraw -= delta
	if _glow_redraw <= 0.0 and pulse_button != null and pulse_button.is_visible_in_tree():
		_glow_redraw = 1.0 / GLOW_FPS
		pulse_button.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and pulse_button != null and not _laying_out:
		_relayout()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## True while the HUD uses its compact layout.
func is_compact() -> bool:
	return _compact


## True when the HUD was built in its upright form (UiStyle.portrait_form()).
func is_portrait() -> bool:
	return _portrait


## The rect, in HUD coordinates, the board lays its grid out in: the plan's
## board rect grown by BoardLayout.margin() (LAYOUT in the header). Lays
## the HUD out first when the plan is not for its size.
func board_area() -> Rect2:
	if _plan.is_empty() or not _plan_for.is_equal_approx(_view_size()):
		_relayout(false)
	return _board_area


## The grid's columns and rows, for BoardLayout.plan(). The board calls it
## before layout_plan() and board_area().
func set_grid_size(cells: Vector2i) -> void:
	var wanted: Vector2i = Vector2i(maxi(1, cells.x), maxi(1, cells.y))
	if wanted == _grid_cells:
		return
	_grid_cells = wanted
	_relayout(false)


## The height the board screen's page needs when the plan's last give-way
## step is page_scroll (BoardLayout): the lowest part's end plus the edge;
## 0 while everything fits the view. The board makes its PageScroll that
## tall (GameBoard._update_page()).
func page_min_height() -> float:
	if _plan.is_empty() or not _plan_for.is_equal_approx(_view_size()):
		_relayout(false)
	return _page_need


## The last layout plan (BoardLayout.plan(), mirrored in right to left):
## {arrangement, cell, floor, steps, rects, row_holds, stacked_cell,
## wings_cell}, rects in the HUD's coordinates. Lays the HUD out first when
## the plan is not for its size.
func layout_plan() -> Dictionary:
	if _plan.is_empty() or not _plan_for.is_equal_approx(_view_size()):
		_relayout(false)
	return _plan


## The help sentence (the board's status line, "Status"): centred above the
## board, at most two lines (one when the plan takes help_one_line), cut
## with "..." after that; its tooltip and accessible name keep it whole.
func help_label() -> Label:
	return _status_label


## "Level 7: The Perfect Loop" ("Lv 7: The Perfect Loop" when that does not
## fit, see short_level_title()). The accessible name always says the full
## title and the world name; the tooltip says the line's uncut text and the
## world name (level_tooltip()).
func set_level_title(number: int, level_name: String, world_name: String = "") -> void:
	var title: String = I18n.t(LEVEL_PREFIX_FULL) % [number, level_name]
	_level_number = number
	_level_name = level_name
	_world_name = world_name
	_level_label.text = title
	_level_label.accessibility_name = title if world_name.is_empty() else I18n.t("%s. World: %s.") % [title, world_name]
	_level_label.tooltip_text = level_tooltip(title, world_name)
	_fit_level_title()
	# ZONE ROWS: a new level reserves its rows' widths again.
	_zone_reserve = PackedInt32Array()
	# The cell floor follows the level (BoardLayout.cell_floor()); the
	# wave list's strip size starts again (WavePreview STRIP).
	wave_preview.reset_strip_size()
	_queue_relayout()


## The level line's tooltip: `shown` (the line's text before any "..." cut,
## so the whole name is reachable when the label elides it) and, on a
## second line, the world name. Pure.
static func level_tooltip(shown: String, world_name: String) -> String:
	return shown if world_name.is_empty() else "%s\n%s" % [shown, world_name]


## The text the level line shows: "Level N: name" when it fits `width` px in
## `font` at `px`, else "Lv N: name" (the label then cuts it with "..." if it
## is still too long). Pure.
static func short_level_title(number: int, level_name: String, font: Font, px: int, width: float) -> String:
	var full: String = I18n.t(LEVEL_PREFIX_FULL) % [number, level_name]
	if font == null or width <= 0.0:
		return full
	if font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= width + 0.5:
		return full
	return I18n.t(LEVEL_PREFIX_SHORT) % [number, level_name]


## Picks the level line's full or short form for its current width and font.
func _fit_level_title() -> void:
	if _level_label == null or _level_number <= 0:
		return
	var face: Font = _level_label.get_theme_font(&"font")
	var px: int = _level_label.get_theme_font_size(&"font_size")
	var text: String = short_level_title(_level_number, _level_name, face, px, _level_label.size.x)
	if _level_label.text != text:
		_level_label.text = text
		_level_label.tooltip_text = level_tooltip(text, _world_name)


## The level's required combos (ids) and those triggered so far.
func set_required_combos(required: Array[StringName], triggered: Array[StringName]) -> void:
	combo_goals.set_goals(required, triggered)
	_queue_relayout()


## Per-collector progress: the Array from GameSession.zone_progress()
## ({zone_index, pos, accepts, delivered, required, waiting, need, met}),
## plus `waits` (bool) from the board (ZONE ROWS in the header).
func set_zones(progress: Array[Dictionary]) -> void:
	var rebuild: bool = progress.size() != _zones.size()
	_zones = progress.duplicate()
	if rebuild:
		_queue_relayout()
	if rebuild or _zone_reserve.size() != _zones.size():
		_zone_reserve.resize(_zones.size())
		_zone_reserve.fill(0)
	for index: int in _zones.size():
		_zone_reserve[index] = maxi(_zone_reserve[index], zone_reserve_count(_zones[index]))
	if rebuild:
		for child: Node in _zones_box.get_children():
			_zones_box.remove_child(child)
			child.queue_free()
		for index: int in _zones.size():
			var row: Control = Control.new()
			row.name = "Zone%d" % (index + 1)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.draw.connect(_draw_zone_row.bind(row, index))
			_zones_box.add_child(row)
	_size_zone_rows()
	var parts: PackedStringArray = PackedStringArray()
	for zone: Dictionary in _zones:
		parts.append(_zone_text(zone))
	_zones_box.accessibility_name = I18n.t_noted("%s: %s. (HUD delivery list: its heading, each one's progress)") % [Names.OBSERVERS, "; ".join(parts)]
	_zones_box.accessibility_description = I18n.t("Density that each %s still needs to win the level.") % Names.OBSERVER
	var row_index: int = 0
	for child: Node in _zones_box.get_children():
		if child is Control:
			var row: Control = child as Control
			if row_index < _zones.size():
				row.accessibility_name = _zone_progress_text(_zones[row_index])
				row.accessibility_description = _zone_waited_text(_zones[row_index])
			row_index += 1
			row.queue_redraw()


## The waiting marks row `index` shows (0 for an unknown row; spec 15.29).
func zone_waiting_marks(index: int) -> int:
	if index < 0 or index >= _zones.size():
		return 0
	return clampi(int(_zones[index].get("waiting", 0)), 0, GameTypes.WAITING_CAP)


## Observer row `index` of the delivery list (named "Zone<index + 1>"), or
## null for an unknown row; its accessibility_description is the waiting
## sentence (spec 15.29).
func zone_row(index: int) -> Control:
	return _zones_box.get_node_or_null("Zone%d" % (index + 1)) as Control


## The largest count a zone entry's row may show over its level: required +
## GameTypes.WAITING_CAP on a waiting row, else its need (ZONE ROWS). Pure.
static func zone_reserve_count(zone: Dictionary) -> int:
	var required: int = zone.get("required", 0)
	if bool(zone.get("waits", false)):
		return required + GameTypes.WAITING_CAP
	return maxi(required, int(zone.get("need", required)))


## One line of feedback above the board ("Kin armed...", "Cannot place
## here: cell is a wall"). `spoken`: the line's screen-reader name when it
## differs from `text` (the board leaves key names out of the written line on
## a touch phone and keeps them in the spoken one, spec 15.23); "" = `text`.
## `cue`: the line is the level's cue (spec 15.30); upright the status line
## then takes as many lines as the whole cue needs (CUE LINES in PORTRAIT),
## and the next status line without it goes back to the normal rule.
## `cue_short`: with `cue`, the cue's shorter form (a shorter ending), shown
## upright only where the whole `text` cannot get its lines (CUE LINES).
func set_status(text: String, is_error: bool = false, spoken: String = "", cue: bool = false, cue_short: String = "") -> void:
	_status_cue = cue and not text.is_empty()
	_status_full = text
	_status_cue_short = cue_short if _status_cue else ""
	_status_is_error = is_error
	_status_label.text = text
	_status_label.accessibility_name = text if spoken.is_empty() else spoken
	_status_label.tooltip_text = text
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS_ERROR if is_error else UiStyle.LABEL_STATUS


## True while the status line shows the level's cue (set_status() `cue`).
func status_cue_shown() -> bool:
	return _status_cue


## True while the language button's popup of flags is open; the WavePacer
## holds the wave clock meanwhile (spec 15.14, 15.22).
func language_popup_open() -> bool:
	return language_picker != null and is_instance_valid(language_picker) and language_picker.popup_open()


## MODE_PLAN, MODE_REPLAY or MODE_LOCKED.
func set_mode(mode: StringName) -> void:
	_mode = mode
	var plan: bool = mode == MODE_PLAN
	operator_tray.set_locked(not plan)
	hint_button.disabled = not plan
	tutorial_button.disabled = not plan
	pulse_button.disabled = mode == MODE_LOCKED
	refresh_key_hints()
	if not plan:
		set_edit_enabled(false)
	set_process(plan and not UiStyle.reduced_motion() and not UiStyle.high_contrast())
	if pulse_button != null:
		pulse_button.queue_redraw()


## Rewrites every label and description that names a key from the current
## bindings. An action without a key gets no "(key)" and no "Shortcut:".
func refresh_key_hints() -> void:
	if pulse_button == null:
		return
	# ICON BUTTONS: no button shows a keycap. Each icon button's tooltip
	# names it ("Rotate: Turns ..."), with its keys drawn as caps; the
	# accessible names and descriptions stay plain text.
	var tooltips: Dictionary[Button, String] = {}
	# The tooltips without their "Shortcut:" sentence, for a touch phone.
	var bare: Dictionary[Button, String] = {}
	var named: Callable = func(word: String, text: String) -> String:
		return I18n.t_noted("%s: %s (button name, what it does)") % [word, text]
	if _mode == MODE_REPLAY:
		# Confirm (Space, Enter) and the pulse key both skip.
		pulse_button.accessibility_name = I18n.t("Skip the cascade animation")
		var skip_text: String = named.call(I18n.t("Skip"), I18n.t("Finishes the replay of this turn at once."))
		pulse_button.accessibility_description = I18n.t("Finishes the replay of this turn at once.") + shortcut_text(KeyBindings.ACCEPT)
		tooltips[pulse_button] = skip_text + shortcut_tokens(KeyBindings.ACCEPT)
		bare[pulse_button] = skip_text
	else:
		pulse_button.accessibility_name = I18n.t("Start pulse")
		var pulse_text: String = I18n.t("Emits the wave and runs the cascade for this turn.")
		pulse_button.accessibility_description = pulse_text + shortcut_text(KeyBindings.PULSE)
		tooltips[pulse_button] = named.call(I18n.t("Pulse"), pulse_text) + shortcut_tokens(KeyBindings.PULSE)
		bare[pulse_button] = named.call(I18n.t("Pulse"), pulse_text)
	_show_pulse_face()
	var rotate_text: String = I18n.t("Turns the selected operator clockwise.")
	rotate_button.accessibility_description = rotate_text + shortcut_text(KeyBindings.ROTATE)
	tooltips[rotate_button] = named.call(I18n.t("Rotate"), rotate_text) + shortcut_tokens(KeyBindings.ROTATE)
	bare[rotate_button] = named.call(I18n.t("Rotate"), rotate_text)
	var remove_text: String = I18n.t("Returns the selected operator to the tray.")
	remove_button.accessibility_description = remove_text + shortcut_text(KeyBindings.REMOVE)
	tooltips[remove_button] = named.call(I18n.t("Remove"), remove_text) + shortcut_tokens(KeyBindings.REMOVE)
	bare[remove_button] = named.call(I18n.t("Remove"), remove_text)
	# The hint is drawn on the board (spec 15.17); the level's own hint text
	# only reaches the screen reader, through set_hint_note().
	var hint_note: String = "" if _hint_note.is_empty() else " %s" % _hint_note
	var hint_text: String = I18n.t("Shows a hint on the board; each press shows more. Hints are free.")
	hint_button.accessibility_description = hint_text + shortcut_text(KeyBindings.HINT) + hint_note
	tooltips[hint_button] = named.call(I18n.t("Hint"), hint_text) + shortcut_tokens(KeyBindings.HINT)
	bare[hint_button] = named.call(I18n.t("Hint"), hint_text)
	var tutorial_text: String = I18n.t("Shows how this level works, step by step.")
	tutorial_button.accessibility_description = tutorial_text + shortcut_text(KeyBindings.TUTORIAL)
	tooltips[tutorial_button] = named.call(I18n.t("Tutorial"), tutorial_text) + shortcut_tokens(KeyBindings.TUTORIAL)
	bare[tutorial_button] = named.call(I18n.t("Tutorial"), tutorial_text)
	var restart_text: String = I18n.t("Starts this level again.")
	restart_button.accessibility_description = restart_text + shortcut_text(KeyBindings.RESTART)
	tooltips[restart_button] = named.call(I18n.t("Restart"), restart_text) + shortcut_tokens(KeyBindings.RESTART)
	bare[restart_button] = named.call(I18n.t("Restart"), restart_text)
	var menu_text: String = I18n.t("Back to the level select screen.")
	menu_button.accessibility_description = menu_text + shortcut_text(KeyBindings.BACK)
	tooltips[menu_button] = named.call(I18n.t("Levels"), menu_text) + shortcut_tokens(KeyBindings.BACK)
	bare[menu_button] = named.call(I18n.t("Levels"), menu_text)
	var settings_text: String = I18n.t("Opens the accessibility settings.")
	settings_button.accessibility_description = settings_text
	tooltips[settings_button] = named.call(I18n.t("Settings"), settings_text)
	bare[settings_button] = named.call(I18n.t("Settings"), settings_text)
	# The plain tooltip (also what tests and screen readers read) names the
	# keys in words.
	var keyed: Dictionary[Button, StringName] = {
		pulse_button: KeyBindings.ACCEPT if _mode == MODE_REPLAY else KeyBindings.PULSE,
		rotate_button: KeyBindings.ROTATE, remove_button: KeyBindings.REMOVE,
		hint_button: KeyBindings.HINT, tutorial_button: KeyBindings.TUTORIAL,
		restart_button: KeyBindings.RESTART, menu_button: KeyBindings.BACK,
	}
	var hints: bool = Keycap.hints_shown()
	for button: Button in tooltips:
		if hints:
			var plain: String = bare[button] + (shortcut_text(keyed[button]) if keyed.has(button) else "")
			Keycap.set_tooltip(button, plain, tooltips[button] if keyed.has(button) else "")
		else:
			# Key hints hidden (a touch phone, spec 15.23): no "Shortcut:"
			# on screen; the accessible description keeps it.
			Keycap.set_tooltip(button, bare[button], "")
	operator_tray.refresh_key_hints()
	rewind_control.refresh_key_hints()
	_refresh_key_line()
	# A word of another width can change a part's size.
	_queue_relayout()


## Shows `stamina` on the rewind buttons (the board passes the live
## RewindStamina once the HUD is built).
func bind_rewind(stamina: RewindStamina) -> void:
	rewind_control.bind(stamina)


## What the rewind buttons need to know: the 0-based wave being planned, the
## number of waves, and whether the board can rewind at all right now.
func set_rewind_state(wave_index: int, turns_total: int, planning: bool) -> void:
	rewind_control.set_state(wave_index, turns_total, planning)


## Sets the level's written hint (already expanded, may be ""). It is added to
## the Hint button's accessible description only: on screen the hint is
## drawn on the board, never written out (spec 15.17).
func set_hint_note(text: String) -> void:
	_hint_note = text.strip_edges()
	refresh_key_hints()


## "Rotate (R)", or just "Rotate" when `key` is empty. Plain text only: the
## HUD's buttons show no key (ICON BUTTONS); their tooltips draw it as a cap.
static func with_key(text: String, key: String) -> String:
	return text if key.is_empty() else "%s (%s)" % [text, key]


## " Shortcut: X, Delete or Backspace." for the current keys of `action`, ""
## when it has none.
static func shortcut_text(action: StringName) -> String:
	var keys: String = KeyBindings.keys_text(action)
	return "" if keys.is_empty() else " " + I18n.t("Shortcut: %s.") % keys


## shortcut_text() with a key token in place of the key names, for a
## tooltip that draws them as keycaps (Keycap.set_tooltip).
static func shortcut_tokens(action: StringName) -> String:
	return "" if KeyBindings.keys_text(action).is_empty() else " " + I18n.t("Shortcut: %s.") % ("{keys:%s}" % action)


## Enables Rotate / Remove (an operator is selected or under the cursor).
func set_edit_enabled(enabled: bool) -> void:
	var allow: bool = enabled and _mode == MODE_PLAN
	rotate_button.disabled = not allow
	remove_button.disabled = not allow


## Shows the mistakes toggle when `available` (the board marks the mistakes of
## the last attempt) with the state `shown`, and hides it otherwise.
func set_mistakes_available(available: bool, shown: bool) -> void:
	mistakes_button.visible = available
	mistakes_button.set_pressed_no_signal(shown)
	_refresh_mistakes_button()
	# The toggle joins the control row, which may grow.
	_queue_relayout()


## True while the toggle is visible and set to show the markers.
func mistakes_shown() -> bool:
	return mistakes_button.visible and mistakes_button.button_pressed


func _refresh_mistakes_button() -> void:
	var shown: bool = mistakes_button.button_pressed
	mistakes_button.text = I18n.t("Hide notes") if shown else I18n.t("Show notes")
	mistakes_button.accessibility_name = I18n.t("Notes: shown") if shown else I18n.t("Notes: hidden")
	mistakes_button.accessibility_description = I18n.t("Shows or hides the notes from your last try on the cells.")
	mistakes_button.tooltip_text = mistakes_button.accessibility_description


func _on_mistakes_toggled(shown: bool) -> void:
	_refresh_mistakes_button()
	mistakes_toggled.emit(shown)


## Shows or hides the entropy gauge (levels with "entropy": null have none;
## the reveal may hide it too).
func set_entropy_visible(shown: bool) -> void:
	_entropy_wanted = shown
	entropy_gauge.visible = shown and revealed(&"EntropyGauge")


## REVEAL: shows the managed controls (HudReveal.CONTROL_IDS) whose ids are
## in `shown` and hides the others, then lays the HUD out again. The tray
## tiles follow the level's stock (OperatorTray SHOWN TILES); the gauge and
## the combo goals are only ever hidden here (they show themselves by their
## data); the Tutorial pill also needs set_tutorial_available().
func apply_reveal(shown: Array[StringName]) -> void:
	var hidden: Dictionary[StringName, bool] = {}
	for id: StringName in HudReveal.CONTROL_IDS:
		if not shown.has(id):
			hidden[id] = true
	var changed: bool = hidden != _reveal_hidden
	_reveal_hidden = hidden
	for control: Control in [pulse_button, hint_button, restart_button, menu_button, settings_button,
			wave_indicator, rotate_button, score_display, wave_preview, remove_button, rewind_control, pulse_timer]:
		control.visible = revealed(StringName(control.name))
	entropy_gauge.visible = _entropy_wanted and revealed(&"EntropyGauge")
	if not revealed(&"ComboGoals"):
		combo_goals.visible = false
	if tutorial_button != null:
		tutorial_button.visible = _tutorial_shown()
	if changed:
		# The first info control may be another one now: the board links it
		# again (GameBoard._link_tab_order()).
		for control: Control in [score_display, combo_goals, entropy_gauge, wave_indicator]:
			control.focus_previous = NodePath()
	_refresh_key_line()
	_layout_panel()


## KEY LINE: the text of the line for the controls shown now ("" when
## none): one template per item, an item whose action has no key left out,
## joined with " · ".
func key_line_text() -> String:
	var text: String = ""
	for index: int in KEY_LINE_IDS.size():
		var id: StringName = KEY_LINE_IDS[index]
		var shown: bool = revealed(id)
		if id == &"TutorialButton":
			shown = _tutorial_shown()
		elif id == &"OperatorTray":
			shown = operator_tray != null and operator_tray.first_shown() != null
		if not shown or KeyBindings.label(KEY_LINE_ACTIONS[index]).is_empty():
			continue
		if id == &"OperatorTray" and KeyBindings.label(KeyBindings.SELECT_OPS[KeyBindings.SELECT_OPS.size() - 1]).is_empty():
			continue
		var words: String = I18n.t(KEY_LINE_TEMPLATES[index])
		text = words if text.is_empty() else I18n.t_noted("%s · %s (key hint list)") % [text, words]
	return text


## KEY LINE: writes the line again (after a reveal, a binding, the language
## or key hints coming or going). It shows while key hints show, it has
## words and the plan keeps it (the key_line step hides it).
func _refresh_key_line() -> void:
	if key_line == null:
		return
	var text: String = key_line_text()
	_key_line_wanted = Keycap.hints_shown() and not text.is_empty()
	if text.is_empty():
		key_line.clear()
		key_line.accessibility_name = ""
	else:
		Keycap.fill_rich_text(key_line, text, KEY_LINE_PX)
	if not _key_line_wanted:
		key_line.visible = false


## REVEAL: whether the control with node name `id` is shown by the last
## apply_reveal() (true for every id before it, and for ids it does not
## manage).
func revealed(id: StringName) -> bool:
	return not _reveal_hidden.has(id)


## The Tutorial pill is shown: the level has something to show and the
## reveal shows it.
func _tutorial_shown() -> bool:
	return _tutorial_available and revealed(&"TutorialButton")


## The visible controls of `controls`, in order.
static func _shown_only(controls: Array[Control]) -> Array[Control]:
	var result: Array[Control] = []
	for control: Control in controls:
		if control != null and control.visible:
			result.append(control)
	return result


## First control of the Tab order after the grid: the first shown tray tile
## (REVEAL; Pulse when the tray shows none, a level that failed to load).
func first_focus() -> Control:
	var tile: Button = operator_tray.first_shown()
	return tile if tile != null else pulse_button


## Last button of the Tab order (the Settings button).
func last_focus() -> Control:
	return settings_button


## First read-only info control (the score; the first shown one of the
## score, the combo goals, the gauge and the wave readout while the reveal
## hides the score). The board links it after the Settings button, so Tab
## goes grid -> tray -> buttons -> info -> grid.
func info_first_focus() -> Control:
	if _portrait:
		return wave_indicator
	for control: Control in [score_display, combo_goals, entropy_gauge]:
		if control.visible:
			return control
	return wave_indicator


## Last read-only info control (the Observers' progress list): the header
## reads top to bottom, the count line (wave readout, score, timer), then the
## combo line (combos, wave list, Observers).
func info_last_focus() -> Control:
	return _zones_box


## Re-reads font scale, contrast and colours for the whole HUD.
func apply_theme() -> void:
	theme = UiStyle.theme()
	ThemePalette.restyle_tree(self)
	_style_rail()
	set_process(_mode == MODE_PLAN and not UiStyle.reduced_motion() and not UiStyle.high_contrast())
	set_status(_status_full, _status_is_error, _status_label.accessibility_name, _status_cue, _status_cue_short)
	entropy_gauge.apply_theme()
	wave_preview.apply_theme()
	operator_tray.apply_theme()
	score_display.apply_theme()
	combo_goals.apply_theme()
	wave_indicator.apply_theme()
	pulse_timer.apply_theme()
	rewind_control.apply_theme()
	_refresh_key_line()
	_size_zone_rows()
	_apply_compact(_compact, true)
	for child: Node in _zones_box.get_children():
		if child is Control:
			(child as Control).queue_redraw()
	_layout_panel()


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

func _build() -> void:
	# Every part is a direct child of the HUD, placed from the plan's rects
	# (LAYOUT in the header). Text inside follows the language.
	# Corners: Levels (top left), the language flag and Settings (top right).
	menu_button = _rail_button(I18n.t("Levels"), I18n.t("Levels"), "")
	menu_button.name = "MenuButton"
	HudIcons.attach(menu_button, &"levels")
	menu_button.pressed.connect(_emit_pressed.bind(&"menu_pressed"))
	add_child(menu_button)
	language_picker = LanguagePicker.new()
	language_picker.compact = true
	add_child(language_picker)
	settings_button = _rail_button(I18n.t("Settings"), I18n.t("Settings"), I18n.t("Opens the accessibility settings."))
	settings_button.name = "SettingsButton"
	HudIcons.attach(settings_button, &"settings")
	settings_button.pressed.connect(_emit_pressed.bind(&"settings_pressed"))
	add_child(settings_button)

	_level_label = Label.new()
	_level_label.text = I18n.t("Level")
	_level_label.theme_type_variation = UiStyle.HEADER_LARGE
	_level_label.name = "LevelLabel"
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_label.clip_text = true
	_level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_level_label.resized.connect(_fit_level_title)
	add_child(_level_label)

	# The count line: the wave readout, the score and the wave timer.
	_count_line = _header_flow("CountLine")
	wave_indicator = WaveIndicator.new()
	wave_indicator.name = "WaveIndicator"
	wave_indicator.total_changed.connect(_queue_relayout)
	_count_line.add_child(wave_indicator)
	score_display = ScoreDisplay.new()
	score_display.name = "ScoreDisplay"
	_count_line.add_child(score_display)
	pulse_timer = PulseTimer.new()
	pulse_timer.name = "PulseTimer"
	_count_line.add_child(pulse_timer)

	# The combo line: the required combos, the wave list (until Task 16 of
	# the plan) and the Observers' rows (each starts with its "O1" tag; the
	# accessible name says "Observers: ...").
	_combo_line = _header_flow("ComboLine")
	combo_goals = ComboGoals.new()
	combo_goals.name = "ComboGoals"
	_combo_line.add_child(combo_goals)
	wave_preview = WavePreview.new()
	wave_preview.name = "WavePreview"
	wave_preview.content_changed.connect(_queue_relayout)
	_combo_line.add_child(wave_preview)
	_zones_box = HFlowContainer.new()
	_zones_box.add_theme_constant_override(&"h_separation", ZONE_ROW_GAP)
	_zones_box.add_theme_constant_override(&"v_separation", 4)
	_zones_box.name = "ZoneProgress"
	_zones_box.focus_mode = Control.FOCUS_ALL
	_zones_box.draw.connect(_draw_zone_focus)
	_zones_box.focus_entered.connect(_zones_box.queue_redraw)
	_zones_box.focus_exited.connect(_zones_box.queue_redraw)
	_combo_line.add_child(_zones_box)

	_status_label = Label.new()
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS
	_status_label.name = "Status"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.max_lines_visible = 2
	_status_label.clip_text = true
	_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_status_label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	add_child(_status_label)

	entropy_gauge = EntropyGauge.new()
	entropy_gauge.name = "EntropyGauge"
	entropy_gauge.balance_hints = true  # predicted value, advice row, announcements (spec 15.13)
	entropy_gauge.thin = true
	add_child(entropy_gauge)

	# The tray. No "OPERATORS" title (style spec 4.3 item 5): the tiles
	# carry their key number and name; the tray keeps the group name for
	# screen readers. The operators keep their key order (1 to 4) in every
	# language.
	operator_tray = OperatorTray.new()
	operator_tray.name = "OperatorTray"
	operator_tray.accessibility_name = I18n.t("Operators")
	operator_tray.set_meta(AriaSupport.GROUP_META, true)
	operator_tray.operator_chosen.connect(_on_operator_chosen)
	operator_tray.layout_direction = Control.LAYOUT_DIRECTION_LTR

	# The control row (landscape: the tray first, then the buttons; upright
	# the tray has its own row and this holds the buttons). It wraps instead
	# of growing past its rect at large font scales.
	var button_row: HFlowContainer = HFlowContainer.new()
	button_row.name = "ControlRow" if not _portrait else "ButtonRow"
	button_row.alignment = FlowContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override(&"h_separation", ROW_GAP)
	button_row.add_theme_constant_override(&"v_separation", SEPARATION)
	button_row.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	add_child(button_row)
	_button_row = button_row
	# A button shown or hidden after the plan lays the HUD out again (as the
	# header lines, _header_flow()).
	button_row.minimum_size_changed.connect(_queue_relayout)
	if _portrait:
		add_child(operator_tray)
	else:
		button_row.add_child(operator_tray)
	rewind_control = RewindControl.new()
	rewind_control.press_released.connect(_on_rewind_press_released)
	button_row.add_child(rewind_control)
	# Key names in the labels and descriptions come from refresh_key_hints().
	rotate_button = _rail_button(I18n.t("Rotate"), I18n.t("Rotate operator"), "")
	rotate_button.name = "RotateButton"
	HudIcons.attach(rotate_button, &"rotate")
	rotate_button.pressed.connect(_emit_pressed.bind(&"rotate_pressed"))
	remove_button = _rail_button(I18n.t("Remove"), I18n.t("Remove operator"), "")
	remove_button.name = "RemoveButton"
	HudIcons.attach(remove_button, &"remove")
	remove_button.pressed.connect(_emit_pressed.bind(&"remove_pressed"))
	hint_button = _rail_button(I18n.t("Hint"), I18n.t("Hint"), "")
	hint_button.name = "HintButton"
	HudIcons.attach(hint_button, &"hint")
	hint_button.pressed.connect(_emit_pressed.bind(&"hint_pressed"))
	tutorial_button = _rail_button(I18n.t("Tutorial"), I18n.t("Tutorial"), "")
	tutorial_button.name = "TutorialButton"
	HudIcons.attach(tutorial_button, &"tutorial")
	tutorial_button.pressed.connect(_emit_pressed.bind(&"tutorial_pressed"))
	tutorial_button.gui_input.connect(_on_tutorial_disabled_input)
	restart_button = _rail_button(I18n.t("Restart"), I18n.t("Restart level"), "")
	restart_button.name = "RestartButton"
	HudIcons.attach(restart_button, &"restart")
	restart_button.pressed.connect(_emit_pressed.bind(&"restart_pressed"))
	mistakes_button = _rail_button(I18n.t("Hide notes"), I18n.t("Notes"), "")
	mistakes_button.name = "MistakesButton"
	mistakes_button.toggle_mode = true
	mistakes_button.button_pressed = true
	mistakes_button.visible = false
	mistakes_button.toggled.connect(_on_mistakes_toggled)
	_refresh_mistakes_button()
	for button: Button in [rotate_button, remove_button, hint_button, tutorial_button, restart_button, mistakes_button]:
		button_row.add_child(button)

	pulse_button = Keycap.KeyButton.new()
	pulse_button.focus_mode = Control.FOCUS_ALL
	pulse_button.accessibility_name = I18n.t("Start pulse")
	pulse_button.name = "PulseButton"
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE
	pulse_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TARGET)
	pulse_button.draw.connect(_draw_pulse_glow)
	# The play triangle and the word (ICON BUTTONS); the glow is drawn first.
	HudIcons.attach_with_word(pulse_button, &"play", I18n.t("Pulse"))
	pulse_button.pressed.connect(_emit_pressed.bind(&"pulse_pressed"))
	add_child(pulse_button)

	key_line = Keycap.make_rich_label(KEY_LINE_PX)
	key_line.name = "KeyLine"
	# Its size comes from the plan (_measure_key_line()).
	key_line.fit_content = false
	key_line.scroll_active = false
	key_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Words follow the language (Hebrew mirrors them).
	key_line.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	key_line.visible = false
	add_child(key_line)


## A centred header line that wraps (the count line, the combo line).
func _header_flow(node_name: String) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = node_name
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override(&"h_separation", HEADER_GAP)
	flow.add_theme_constant_override(&"v_separation", 4)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	add_child(flow)
	# A part that changes its size after the plan (a score, the timer) lays
	# the header out again, so the line never keeps a stale height.
	flow.minimum_size_changed.connect(_queue_relayout)
	return flow


## The visible controls under `node` that take keyboard focus.
static func _collect_focusable(node: Node, into: Array[Control]) -> void:
	for child: Node in node.get_children():
		var control: Control = child as Control
		if control == null or not control.visible:
			continue
		if control.focus_mode == Control.FOCUS_ALL:
			into.append(control)
		_collect_focusable(control, into)


## Upright windows narrower than SMALL_PHONE_MIN_W or shorter than
## SMALL_PHONE_MIN_H are small phones: the cell floor there is
## UiStyle.PORTRAIT_MIN_CELL (portrait_floor()). 360 wide is the common
## Android, and 375x635 an iPhone with Safari's bars; both keep 44 (spec 15.35).
## The numbers live in BoardLayout (spec 15.34 draft); these are aliases.
const SMALL_PHONE_MIN_W: float = BoardLayout.SMALL_PHONE_MIN_W
const SMALL_PHONE_MIN_H: float = BoardLayout.SMALL_PHONE_MIN_H
## The upright cell floors (spec 15.25 amendment 2026-11-21).
const PORTRAIT_FLOOR_EARLY: float = BoardLayout.FLOOR
const PORTRAIT_FLOOR_LATE: float = BoardLayout.FLOOR_LATE
const PORTRAIT_FLOOR_LAST_EARLY: int = BoardLayout.FLOOR_LAST_EARLY


## The upright cell floor (pure): the plan keeps the board's cell at least
## this before the page scrolls. UiStyle.PORTRAIT_MIN_CELL (24) on a small phone
## (`view` under SMALL_PHONE_MIN_W x SMALL_PHONE_MIN_H), else 44 on levels 1-12 and 28 after them.
## BoardLayout.cell_floor() for the upright form holds the rule.
static func portrait_floor(view: Vector2, level: int) -> float:
	return BoardLayout.cell_floor(view, UiStyle.FORM_UPRIGHT, level)


## Lines an HFlowContainer makes of children `widths` wide in `width` with
## `gap` between them (the container's own rule: a child goes on the line
## when it still fits after the gap, a line's first child always does).
## Returns the index of the line of each child.
static func flow_lines(widths: Array[float], width: float, gap: float) -> Array[int]:
	var lines: Array[int] = []
	var line: int = -1
	var x: float = 0.0
	for w: float in widths:
		if line < 0 or x + gap + w > width + 0.5:
			line += 1
			x = w
		else:
			x += gap + w
		lines.append(line)
	return lines


## The mistakes toggle keeps the width of its wider label ("Show notes" /
## "Hide notes"), so a press never makes its row wrap anew (portrait, and
## the landscape rows the Tutorial pill is measured against).
func _fit_mistakes_width() -> void:
	var face: Font = mistakes_button.get_theme_font(&"font")
	var px: int = mistakes_button.get_theme_font_size(&"font_size")
	var text_w: Callable = func(text: String) -> float:
		return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var widest: float = maxf(text_w.call(I18n.t("Show notes")), text_w.call(I18n.t("Hide notes")))
	var width: float = ceilf(mistakes_button.get_minimum_size().x - float(text_w.call(mistakes_button.text)) + widest)
	if not is_equal_approx(mistakes_button.custom_minimum_size.x, width):
		mistakes_button.custom_minimum_size.x = width


## True while the view is too narrow for Pulse's and Skip's word
## (PULSE_WORD_MIN_WIDTH).
func _pulse_word_dropped() -> bool:
	var width: float = _view_width()
	return width > 0.0 and width < PULSE_WORD_MIN_WIDTH - 0.5


## The width of the board's view: the HUD's own width, or the board's
## PageScroll's when the HUD is on its page (its scroll bar would make the
## HUD narrower, and the word must not come and go with the page).
func _view_width() -> float:
	var page: Node = get_parent()
	if page != null and page.get_parent() is ScrollContainer:
		return (page.get_parent() as ScrollContainer).size.x
	return size.x


## Shows Pulse's face for the mode: the play triangle and "Pulse" while
## planning, the skip sign and "Skip" during the replay, each without its
## word where it has no room (_pulse_bare / _skip_bare, ICON BUTTONS).
func _show_pulse_face() -> void:
	if pulse_button == null:
		return
	var replay: bool = _mode == MODE_REPLAY
	var dropped: bool = _pulse_word_dropped() or (_skip_bare if replay else _pulse_bare)
	HudIcons.set_icon(pulse_button, &"skip" if replay else &"play")
	HudIcons.set_word(pulse_button, "" if dropped else (I18n.t("Skip") if replay else I18n.t("Pulse")))


## A small rail button (BUTTON_RAIL; Keycap's KeyButton draws its tooltip
## with keycaps), at least 44 x 44.
func _rail_button(text_value: String, a11y_name: String, a11y_description: String) -> Button:
	var button: Button = Keycap.KeyButton.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = text_value if a11y_name.is_empty() else a11y_name
	button.accessibility_description = a11y_description
	button.tooltip_text = a11y_description
	button.theme_type_variation = UiStyle.BUTTON_RAIL
	button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TARGET)
	return button


## The breathing halo box of the Pulse button (the rail, titles and buttons
## come from the Theme's type variations): a glass pill with nothing but its
## halo. Runs after every settings change.
func _style_rail() -> void:
	_pulse_glow = GlassPillBox.new()
	_pulse_glow.fill = Color(0, 0, 0, 0)
	_pulse_glow.highlight = Color(0, 0, 0, 0)
	_pulse_glow.edge = Color(0, 0, 0, 0)
	_pulse_glow.halo_width = UiStyle.GLOW_WIDTH * 1.5


## The halo around the Pulse button while planning: it breathes with the
## music phrase (UiStyle.glow_level); still under reduced motion, none in high
## contrast or while the button is disabled.
func _draw_pulse_glow() -> void:
	if _pulse_glow == null or pulse_button.disabled or _mode != MODE_PLAN:
		return
	var halo: Color = UiStyle.glow_color(UiStyle.color(&"stage.fill"), _glow_clock)
	if halo.a <= 0.0:
		return
	# The same shape as the pill it lights (its corners follow its padding).
	var pill: GlassPillBox = pulse_button.get_theme_stylebox(&"normal") as GlassPillBox
	_pulse_glow.max_radius = pill.max_radius if pill != null else -1.0
	_pulse_glow.halo = halo
	pulse_button.draw_style_box(_pulse_glow, Rect2(Vector2.ZERO, pulse_button.size))


## LAYOUT: lays the HUD out from a new plan now (see _relayout()).
func _layout_panel() -> void:
	_relayout()


## LAYOUT: lays the HUD out once on the next idle frame, however often it is
## asked in a frame (a part changed its size).
func _queue_relayout() -> void:
	if _relayout_queued or not is_inside_tree():
		return
	_relayout_queued = true
	_relayout_deferred.call_deferred()


func _relayout_deferred() -> void:
	_relayout_queued = false
	if is_inside_tree():
		_relayout()


## The board screen's view: the HUD's size, or the PageScroll's when the
## HUD is on its page (the page is taller than the view).
func _view_size() -> Vector2:
	var page: Node = get_parent()
	if page != null and page.get_parent() is ScrollContainer:
		return (page.get_parent() as ScrollContainer).size
	return size


## The form the plan is made for: the sideways phone form is laid out as
## landscape until the wings arrive (Task 14 of the plan).
static func _plan_form() -> StringName:
	var form: StringName = UiStyle.form()
	return UiStyle.FORM_LANDSCAPE if form == UiStyle.FORM_SIDEWAYS else form


## LAYOUT: measures the parts, asks BoardLayout.plan() for the view, places
## every part in its rect (mirrored in right to left) and works out
## board_area() and page_min_height(). Emits board_area_changed when the
## area moved, unless `notify` is false (the board is asking).
func _relayout(notify: bool = true) -> void:
	if _laying_out or pulse_button == null:
		return
	var view: Vector2 = _view_size()
	if view.x < 1.0 or view.y < 1.0:
		return
	_laying_out = true
	var form: StringName = _plan_form()
	var fs: float = ThemePalette.font_scale()
	var parts: Dictionary = _measure_parts(view, form, fs)
	var plan: Dictionary = BoardLayout.plan(view, form, _grid_cells, _level_number, fs, parts)
	if I18n.is_rtl():
		plan = BoardLayout.mirrored(plan, view.x)
	_plan = plan
	_plan_for = view
	_apply_plan(plan, fs)
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var area: Rect2 = Rect2()
	if rects.has(&"board"):
		var board: Rect2 = rects[&"board"]
		area = board.grow(BoardLayout.margin(view, form, float(plan.get(&"cell", 0.0))))
	var need: float = 0.0
	if (plan.get(&"steps", []) as Array).has(&"page_scroll"):
		for id: Variant in rects:
			need = maxf(need, (rects[id] as Rect2).end.y)
		need += _bpx(BoardLayout.EDGE_UPRIGHT if form == UiStyle.FORM_UPRIGHT else BoardLayout.EDGE, fs)
	_page_need = ceilf(need)
	_laying_out = false
	if not area.is_equal_approx(_board_area):
		_board_area = area
		if notify:
			board_area_changed.emit()


## BoardLayout's px rule (its _px()): `base` scaled by the font scale,
## at least 8.
static func _bpx(base: int, font_scale: float) -> float:
	return float(maxi(8, roundi(float(base) * clampf(font_scale, 0.8, 2.0))))


## LAYOUT: the parts' natural sizes for BoardLayout.plan() (see its INPUT).
func _measure_parts(view: Vector2, form: StringName, fs: float) -> Dictionary:
	var upright: bool = form == UiStyle.FORM_UPRIGHT
	var edge: float = _bpx(BoardLayout.EDGE_UPRIGHT if upright else BoardLayout.EDGE, fs)
	var inner: float = maxf(1.0, view.x - 2.0 * edge)
	var parts: Dictionary = {}
	if language_picker.visible:
		parts[&"corners"] = language_picker.get_combined_minimum_size()
	parts[&"level_line"] = _level_line_size()
	parts[&"count_line"] = _line_size([wave_indicator, score_display, pulse_timer] as Array[Control], inner, float(HEADER_GAP))
	parts[&"combo_line"] = _line_size([combo_goals, wave_preview, _zones_box] as Array[Control], inner, float(HEADER_GAP))
	var line: float = _status_line_height()
	var help_w: float = minf(inner, ceilf(_bpx(HELP_MAX_W, fs)))
	parts[&"help"] = Vector2(help_w, line * 2.0)
	parts[&"help_one"] = Vector2(help_w, line)
	if entropy_gauge.visible:
		parts[&"gauge"] = Vector2(1.0, _bpx(BoardLayout.GAUGE_H, fs))
	var gap: float = _bpx(BoardLayout.GAP, fs)
	if upright:
		var buttons: Array[Control] = []
		for child: Node in _button_row.get_children():
			buttons.append(child as Control)
		parts[&"row_upright"] = _line_size(buttons, inner, float(ROW_GAP), float(SEPARATION))
		if operator_tray.visible:
			operator_tray.width_limit = inner
			parts[&"tray"] = operator_tray.get_combined_minimum_size()
	else:
		operator_tray.width_limit = 0.0
		var row: Array[Control] = []
		for child: Node in _button_row.get_children():
			row.append(child as Control)
		parts[&"row"] = _line_size(row, maxf(1.0, inner - gap - _bpx(BoardLayout.PULSE_MAX_W, fs)), float(ROW_GAP), float(SEPARATION))
		# The wings are not built yet (Task 14 of the plan): a wing as large
		# as the view keeps every size stacked.
		parts[&"wing_left"] = view
		parts[&"wing_right"] = view
	if _key_line_wanted:
		parts[&"key_line"] = _key_line_size(inner)
	return parts


## The level line's natural size: its whole text on one line.
func _level_line_size() -> Vector2:
	var font: Font = _level_label.get_theme_font(&"font")
	var px: int = _level_label.get_theme_font_size(&"font_size")
	var style: StyleBox = _level_label.get_theme_stylebox(&"normal")
	var pad: Vector2 = style.get_minimum_size() if style != null else Vector2.ZERO
	var width: float = font.get_string_size(I18n.t(LEVEL_PREFIX_FULL) % [_level_number, _level_name] if _level_number > 0 else _level_label.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	return Vector2(ceilf(width + pad.x + 2.0), ceilf(maxf(font.get_height(px) + pad.y, _level_label.get_combined_minimum_size().y)))


## One line of the help sentence (its font and padding).
func _status_line_height() -> float:
	var font: Font = _status_label.get_theme_font(&"font")
	var px: int = _status_label.get_theme_font_size(&"font_size")
	var style: StyleBox = _status_label.get_theme_stylebox(&"normal")
	return ceilf(font.get_height(px) + (style.get_minimum_size().y if style != null else 0.0))


## The key line's natural size at most `inner` wide.
func _key_line_size(inner: float) -> Vector2:
	key_line.size = Vector2(inner, maxf(1.0, key_line.size.y))
	var width: float = ceilf(float(key_line.get_content_width())) + 2.0
	var height: float = ceilf(float(key_line.get_content_height()))
	if width <= 2.0 or height <= 0.0:
		return Vector2.ZERO
	return Vector2(minf(width, inner), height)


## A wrapping line of `controls` (the shown ones) at most `max_w` wide,
## `gap` apart: its natural size (the widest of its lines, the lines'
## heights and `v_gap` between them, the flow's v_separation). A part with a strip size (the score, the
## combos, the wave list, the Observers' rows) is given that width.
func _line_size(controls: Array[Control], max_w: float, gap: float, v_gap: float = 4.0) -> Vector2:
	var widths: Array[float] = []
	var heights: Array[float] = []
	for part: Control in controls:
		if part == null or not part.visible:
			continue
		var want: Vector2 = Vector2.ZERO
		if part == _zones_box:
			want = _zones_strip_size(max_w)
		elif part.has_method(&"strip_size"):
			want = part.call(&"strip_size", max_w)
		else:
			want = part.get_combined_minimum_size()
		if want.x <= 0.0 or want.y <= 0.0:
			continue
		want.x = minf(ceilf(want.x), max_w)
		if part == _zones_box or part.has_method(&"strip_size"):
			if not is_equal_approx(part.custom_minimum_size.x, want.x):
				part.custom_minimum_size.x = want.x
		var least: Vector2 = part.get_combined_minimum_size()
		widths.append(ceilf(maxf(want.x, least.x)))
		heights.append(maxf(want.y, least.y))
	if widths.is_empty():
		return Vector2.ZERO
	var lines: Array[int] = flow_lines(widths, max_w, gap)
	var line_w: Array[float] = []
	var line_h: Array[float] = []
	for index: int in widths.size():
		var at: int = lines[index]
		if at >= line_w.size():
			line_w.append(widths[index])
			line_h.append(heights[index])
		else:
			line_w[at] += gap + widths[index]
			line_h[at] = maxf(line_h[at], heights[index])
	var widest: float = 0.0
	var total: float = 0.0
	for index: int in line_w.size():
		widest = maxf(widest, line_w[index])
		total += line_h[index] + (v_gap if index > 0 else 0.0)
	return Vector2(ceilf(minf(widest, max_w)), ceilf(total))


## LAYOUT: puts every part in its rect of `plan` (a part with no rect is
## hidden when the HUD owns its visibility: the header lines, the key line).
func _apply_plan(plan: Dictionary, fs: float) -> void:
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var steps: Array = plan.get(&"steps", []) as Array
	_put(menu_button, rects.get(&"levels"))
	_put(settings_button, rects.get(&"settings"))
	if rects.has(&"flag"):
		_put(language_picker, rects[&"flag"])
	_put(_level_label, rects.get(&"level_line"))
	_level_label.visible = rects.has(&"level_line")
	_count_line.visible = rects.has(&"count_line")
	_put(_count_line, rects.get(&"count_line"))
	_combo_line.visible = rects.has(&"combo_line")
	_put(_combo_line, rects.get(&"combo_line"))
	_status_label.max_lines_visible = 1 if steps.has(&"help_one_line") else 2
	_put(_status_label, rects.get(&"help"))
	if rects.has(&"gauge"):
		_put(entropy_gauge, rects[&"gauge"])
	var holds: Dictionary = plan.get(&"row_holds", {}) as Dictionary
	for id: StringName in [&"row", &"row_2", &"row_3"]:
		if not rects.has(id):
			continue
		match StringName(holds.get(id, &"all")):
			&"tray":
				_put(operator_tray, rects[id])
			_:
				_put(_button_row, rects[id])
	_fit_pulse(rects.get(&"pulse"), fs)
	key_line.visible = _key_line_wanted and rects.has(&"key_line")
	if key_line.visible:
		_put(key_line, rects[&"key_line"])


## Moves `control` to `rect` (a Rect2 or null: left where it is).
func _put(control: Control, rect: Variant) -> void:
	if control == null or not rect is Rect2:
		return
	var box: Rect2 = rect
	# A Control never sets its size below its minimum, and a container's
	# cached minimum can still be the one from before a part changed this
	# frame: measure it again first, or the part keeps a stale height. The
	# size goes first: a right-to-left Control keeps its right edge when its
	# size changes, so the position is set last.
	control.update_minimum_size()
	control.size = box.size.ceil()
	control.position = box.position.floor()


## Puts Pulse in `rect` with its word, or with its icon only where its
## widest face with the word does not fit (ICON BUTTONS).
func _fit_pulse(rect: Variant, _fs: float) -> void:
	if not rect is Rect2:
		return
	var box: Rect2 = rect
	_pulse_button_widest()
	_pulse_bare = _pulse_planning_width > box.size.x + 0.5
	_skip_bare = _skip_full_width > box.size.x + 0.5
	_show_pulse_face()
	_put(pulse_button, box)


## True while the rewind control must stay where it is (a press of it is
## down, REWIND in the header); notes that it is to be placed again.
func _keep_rewind_put() -> bool:
	if rewind_control == null or not rewind_control.press_down() or rewind_control.get_parent() == null:
		return false
	_rewind_move_waiting = true
	return true


## The press is over: a layout that left the rewind control in place runs
## again (deferred, after the board has acted on the release).
func _on_rewind_press_released() -> void:
	if not _rewind_move_waiting:
		return
	_rewind_move_waiting = false
	if is_inside_tree():
		_layout_panel.call_deferred()


## The Tutorial pill was clicked, tapped or activated while disabled (a
## replay, the level's end): emits tutorial_pressed anyway, so the board says
## why (GameBoard.request_tutorial() refuses gently; touch has no tooltip).
func _on_tutorial_disabled_input(event: InputEvent) -> void:
	if not tutorial_button.disabled:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var click: bool = mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if click or (event.is_action_pressed(&"ui_accept") and not event.is_echo()):
		tutorial_pressed.emit()


## Shows the Tutorial pill, or hides it on a level that has neither tutorial
## steps nor an intro text (none today; spec 15.30).
func set_tutorial_available(available: bool) -> void:
	if tutorial_button == null or _tutorial_available == available:
		return
	_tutorial_available = available
	tutorial_button.visible = _tutorial_shown()
	_refresh_key_line()
	_layout_panel()


## The Pulse button's minimum width with its widest face (ICON BUTTONS: the
## play triangle with "Pulse", the skip sign with "Skip", and each icon
## alone), so the Pulse row does not change shape between planning and
## replay. Notes each form's width; the face shown is put back.
func _pulse_button_widest() -> float:
	var forms: Array[Array] = [
		[&"play", I18n.t("Pulse")],
		[&"skip", I18n.t("Skip")],
		[&"skip", ""],
		[&"play", ""],
	]
	# Out of the tree (the HUD is moved with the board's page) the theme is
	# not the window's: keep the widths measured in the tree.
	if not pulse_button.is_inside_tree() and _pulse_planning_width > 0.0:
		return maxf(maxf(_pulse_planning_width, _skip_full_width), maxf(_skip_bare_width, _pulse_planning_bare_width))
	var widest: float = 0.0
	_pulse_tallest = 0.0
	for index: int in forms.size():
		HudIcons.set_icon(pulse_button, forms[index][0])
		HudIcons.set_word(pulse_button, forms[index][1])
		# Read the size from its parts, not get_combined_minimum_size(): its
		# cache is renewed only on the next layout pass.
		var least: Vector2 = pulse_button.custom_minimum_size.max(pulse_button.get_minimum_size()) if pulse_button.is_inside_tree() else pulse_button.get_combined_minimum_size()
		var width: float = least.x
		widest = maxf(widest, width)
		_pulse_tallest = maxf(_pulse_tallest, least.y)
		match index:
			0: _pulse_planning_width = width
			1: _skip_full_width = width
			2: _skip_bare_width = width
			3: _pulse_planning_bare_width = width
	_show_pulse_face()
	return widest


## Switches between the normal and the compact layout (see the header).
## `force` re-applies the sizes after a settings change.
func _apply_compact(compact: bool, force: bool = false) -> void:
	if compact == _compact and not force:
		return
	_compact = compact
	var gap: int = UiStyle.COMPACT_GAP if compact else SEPARATION
	_button_row.add_theme_constant_override(&"v_separation", gap)
	_level_label.theme_type_variation = UiStyle.HEADER_SMALL if compact else UiStyle.HEADER_LARGE
	_fit_level_title()
	score_display.compact = compact
	combo_goals.compact = compact
	entropy_gauge.compact = compact
	wave_preview.compact = compact
	pulse_timer.compact = compact
	# Pulse's variation first: its width (HudIcons.fit_width()) follows the
	# variation's font.
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE_COMPACT if compact else UiStyle.BUTTON_PULSE
	_refresh_key_line()


## Lines `text` takes in the status line at `width` (its font, word wrap as
## the label's; a pixel less room, so a measured fit never wraps on
## screen). At least 1.
func _status_text_lines(text: String, width: float) -> int:
	if text.is_empty() or width <= 1.0:
		return 1
	var font: Font = _status_label.get_theme_font(&"font")
	var px: int = _status_label.get_theme_font_size(&"font_size")
	var style: StyleBox = _status_label.get_theme_stylebox(&"normal")
	var room: float = width - (style.get_minimum_size().x if style != null else 0.0) - 1.0
	var flags: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var height: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, px, -1, flags).y
	return maxi(1, ceili(height / font.get_height(px) - 0.05))


func _emit_pressed(signal_name: StringName) -> void:
	emit_signal(signal_name)


func _on_operator_chosen(op_type: int) -> void:
	operator_chosen.emit(op_type)


# ----------------------------------------------------------------------------
# Collector progress rows
# ----------------------------------------------------------------------------

func _size_zone_rows() -> void:
	var height: float = _zone_row_height()
	var index: int = 0
	for child: Node in _zones_box.get_children():
		if child is Control:
			# Rows side by side need their own width (tag, types, the
			# smallest meter, the count).
			(child as Control).custom_minimum_size = Vector2(_zone_row_width(index), height)
			index += 1


func _zone_row_height() -> float:
	return maxf(24.0, float(ThemePalette.font_size(14)) * 1.7)


## Width a collector row needs with a meter ZONE_METER_MIN wide: its tag, its
## types (or "any"), the meter, the count at its level's widest ("12/12",
## ZONE ROWS) and, on a waiting row, three marks.
func _zone_row_width(index: int) -> float:
	if index < 0 or index >= _zones.size():
		return 0.0
	var zone: Dictionary = _zones[index]
	var font_size: int = ThemePalette.font_size(14)
	var face: Font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	var width: float = face.get_string_size(Names.observer_tag(index), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 8.0
	var accepts: Array[int] = _zone_accepts(zone)
	if accepts.is_empty() or accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT:
		width += face.get_string_size(I18n.t("any"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 8.0
	else:
		width += float(accepts.size()) * (_zone_row_height() * 0.6 + 6.0) + 2.0
	var reserved: int = _zone_reserve[index] if index < _zone_reserve.size() else zone_reserve_count(zone)
	var count: String = "%d/%d" % [reserved, reserved]
	width += ZONE_METER_MIN + 10.0 + face.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	if bool(zone.get("waits", false)):
		width += _zone_marks_width()
	return ceilf(width)


## Room for three waiting marks before the count on a waiting row.
func _zone_marks_width() -> float:
	var radius: float = _zone_row_height() * ZONE_MARK_RADIUS
	return float(GameTypes.WAITING_CAP) * (radius * 2.0 + ZONE_MARK_GAP) + ZONE_MARK_GAP


## Size the Observer rows need in a line at most `max_width` wide (the
## combo line): side by side while they fit, ZONE_ROW_GAP apart.
func _zones_strip_size(max_width: float) -> Vector2:
	var widths: Array[float] = []
	for index: int in _zones.size():
		widths.append(minf(_zone_row_width(index), max_width))
	if widths.is_empty():
		return Vector2.ZERO
	var lines: Array[int] = flow_lines(widths, max_width, float(ZONE_ROW_GAP))
	var widest: float = 0.0
	var x: float = 0.0
	for index: int in widths.size():
		x = widths[index] if index == 0 or lines[index] != lines[index - 1] else x + float(ZONE_ROW_GAP) + widths[index]
		widest = maxf(widest, x)
	var count: int = lines[lines.size() - 1] + 1
	return Vector2(ceilf(widest), _zone_row_height() * float(count) + 4.0 * float(count - 1))


func _zone_accepts(zone: Dictionary) -> Array[int]:
	var accepts: Array[int] = []
	var raw: Array = zone.get("accepts", [])
	for value: Variant in raw:
		if value is int:
			accepts.append(value)
	return accepts


## A row's whole spoken text: its progress and, with marks, the waiting
## sentence.
func _zone_text(zone: Dictionary) -> String:
	var waited: String = _zone_waited_text(zone)
	var progress: String = _zone_progress_text(zone)
	return progress if waited.is_empty() else "%s %s" % [progress, waited]


## "O2 has waited 2 waves; it now asks for 6." ("" without marks).
func _zone_waited_text(zone: Dictionary) -> String:
	var marks: int = clampi(int(zone.get("waiting", 0)), 0, GameTypes.WAITING_CAP)
	if marks <= 0:
		return ""
	var required: int = zone.get("required", 0)
	return GridCell.waited_text(int(zone.get("zone_index", 0)), marks, int(zone.get("need", required + marks)))


## "Observer 1 for Amplitude, 3 of 6 delivered" (of its need).
func _zone_progress_text(zone: Dictionary) -> String:
	var index: int = zone.get("zone_index", 0)
	var delivered: int = zone.get("delivered", 0)
	var required: int = zone.get("required", 0)
	var need: int = zone.get("need", required)
	var accepts: Array[int] = _zone_accepts(zone)
	var names: PackedStringArray = PackedStringArray()
	for type: int in accepts:
		names.append(GameTypes.particle_type_name(type))
	var accepts_text: String = I18n.t("any type")
	if not names.is_empty() and names.size() < GameTypes.PARTICLE_TYPE_COUNT:
		accepts_text = I18n.join_list(names)
	return I18n.t("%s %d for %s, %d of %d delivered") % [Names.OBSERVER, index + 1, accepts_text, delivered, need]


## Segments of a collector's LED meter for `required` (one per particle up
## to METER_MAX_SEGMENTS, at least 1) and how many of them are lit.
static func meter_segments(delivered: int, required: int) -> Vector2i:
	var count: int = clampi(required, 1, METER_MAX_SEGMENTS)
	var fraction: float = clampf(float(delivered) / float(maxi(1, required)), 0.0, 1.0)
	var lit: int = floori(fraction * float(count) + 0.0001)
	if delivered > 0 and lit == 0:
		lit = 1
	return Vector2i(count, lit)


func _draw_zone_row(row: Control, index: int) -> void:
	if index < 0 or index >= _zones.size():
		return
	var zone: Dictionary = _zones[index]
	var delivered: int = zone.get("delivered", 0)
	var required: int = zone.get("required", 0)
	var need: int = zone.get("need", required)
	var met: bool = zone.get("met", false)
	var accepts: Array[int] = _zone_accepts(zone)
	var any_type: bool = accepts.is_empty() or accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT
	var area: Vector2 = row.size
	var font_size: int = ThemePalette.font_size(14)
	var face: Font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	var baseline: float = area.y * 0.5 + (face.get_ascent(font_size) - face.get_descent(font_size)) * 0.5
	var x: float = 0.0
	# Right to left (Hebrew) the row is mirrored (_row_x()).
	var rtl: bool = row.is_layout_rtl()
	# Observer number ("O1"), then the accepted types as shapes.
	var tag: String = Names.observer_tag(index)
	var tag_width: float = face.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	row.draw_string(face, Vector2(_row_x(rtl, area.x, x, tag_width), baseline), tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text_dim())
	x += tag_width + 8.0
	var icon_radius: float = area.y * 0.3
	if any_type:
		var any_text: String = I18n.t("any")
		var any_width: float = face.get_string_size(any_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		row.draw_string(face, Vector2(_row_x(rtl, area.x, x, any_width), baseline), any_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text())
		x += any_width + 8.0
	else:
		for type: int in accepts:
			Particle.draw_icon(row, Vector2(_row_x(rtl, area.x, x, icon_radius * 2.0) + icon_radius, area.y * 0.5), icon_radius, type)
			x += icon_radius * 2.0 + 6.0
		x += 2.0
	# Count at the far end (mono), the LED meter in between.
	var progress: String = "%d/%d" % [delivered, need]
	var progress_width: float = face.get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var color: Color = ThemePalette.good() if met else ThemePalette.text()
	row.draw_string(face, Vector2(_row_x(rtl, area.x, area.x - progress_width, progress_width), baseline), progress, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
	var end: float = area.x - progress_width
	# A waiting row keeps room for three marks before the count and draws
	# the ones it has, nearest the count first (ZONE ROWS).
	if bool(zone.get("waits", false)):
		var radius: float = area.y * ZONE_MARK_RADIUS
		var marks_room: float = _zone_marks_width()
		var marks: int = zone_waiting_marks(index)
		for k: int in marks:
			var left: float = end - float(k + 1) * (radius * 2.0 + ZONE_MARK_GAP)
			GridCell.draw_waiting_mark(row, Vector2(_row_x(rtl, area.x, left, radius * 2.0) + radius, area.y * 0.5), radius)
		end -= marks_room
	var meter_width: float = end - 10.0 - x
	var meter: Rect2 = Rect2(_row_x(rtl, area.x, x, meter_width), area.y * 0.5 - 5.0, meter_width, 10.0)
	if meter.size.x > 8.0:
		_draw_meter(row, meter, delivered, need, met, rtl)


## Where something `w` wide whose left edge is `left` in a left-to-right row
## `row_width` wide is drawn: there, or mirrored right to left.
static func _row_x(rtl: bool, row_width: float, left: float, w: float) -> float:
	return row_width - left - w if rtl else left


## An LED segment meter in `rect`: a dark socket strip with one segment per
## particle (at most METER_MAX_SEGMENTS); lit segments light in light.solus
## (Dark Stage Phase 2; the count beside it turns status.good once the
## collector is satisfied). Unlit segments keep a rim,
## so the count of lit ones reads without colour. `from_right` (right to
## left) lights the segments from the right end.
func _draw_meter(row: Control, rect: Rect2, delivered: int, required: int, met: bool, from_right: bool = false) -> void:
	var segments: Vector2i = meter_segments(delivered, required)
	UiStyle.panel_box(&"inset").draw(row.get_canvas_item(), rect)
	var gap: float = 2.0
	var inner: Rect2 = rect.grow(-2.0)
	var width: float = (inner.size.x - gap * float(segments.x - 1)) / float(segments.x)
	if width < 1.5:
		# Too narrow for segments: one bar.
		var fraction: float = clampf(float(delivered) / float(maxi(1, required)), 0.0, 1.0)
		var lit_width: float = inner.size.x * fraction
		var start: float = inner.end.x - lit_width if from_right else inner.position.x
		row.draw_rect(Rect2(start, inner.position.y, lit_width, inner.size.y), UiStyle.color(&"light.solus"), true)
		return
	# Dark Stage Phase 2: the LEDs light in light.solus (the count beside
	# them turns status.good once the Observer is satisfied).
	var lit_color: Color = UiStyle.color(&"light.solus")
	var off_color: Color = UiStyle.color(&"signal.off")
	for k: int in segments.x:
		var offset: float = float(k) * (width + gap)
		var cell_x: float = inner.end.x - offset - width if from_right else inner.position.x + offset
		var cell: Rect2 = Rect2(cell_x, inner.position.y, width, inner.size.y)
		row.draw_rect(cell, lit_color if k < segments.y else off_color, true)


func _draw_zone_focus() -> void:
	if _zones_box.has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(_zones_box.get_canvas_item(), Rect2(Vector2.ZERO, _zones_box.size))
