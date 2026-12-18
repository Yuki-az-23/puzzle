extends Control
## The game screen's HUD (scene: hud.tscn). There is no side panel (spec
## 15.34, design docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md
## Part B): every part is a direct child of the HUD, placed in its rect of
## BoardLayout.plan() (LAYOUT below) round the board:
##   corners        MenuButton ("Levels", the levels icon; it goes to level
##                  select) top left; the language flag (LanguagePicker)
##                  and SettingsButton top right
##   LevelLabel     the level name on one line, leading: "Level 18:
##                  Fragment, Gather, Resolve", shortened to "Lv 18: ..."
##                  only when the full text does not fit, then cut with
##                  "..." (short_level_title()). The accessible name is
##                  always the full title and the world; the tooltip the
##                  line's whole text and the world
##   CountLine      (an HFlowContainer) in this order: the wave readout
##                  (WaveIndicator, "NEXT WAVE 4 of 5" and one pip per
##                  wave, spec 15.14), the Observers readout ("◎ 1/2",
##                  ObserversReadout, OBSERVERS below), from level 14
##                  the par chip ("Kin 2 · best 1", ParChip,
##                  src/ui/par_chip.gd, spec 15.38; display only, the board
##                  sets its counts with par_chip.set_par()). The chip
##                  never adds a line: it takes room the other parts leave,
##                  before the score (which is last, its reserved room at
##                  the line's trailing end) or after an earlier part, full, then
##                  "2 · best 1", then "2/1"; where they fill one whole line
##                  it is put away at that size (hidden, no Tab stop; the
##                  result screen still gives the count) (_fit_par_chip(),
##                  par_chip_put_away(), ParChip GIVE-WAY),
##                  and last the three stars with their targets written
##                  under them and the score with its last gain
##                  (ScoreDisplay; owner 2026-12-02: its reserved room is at
##                  the line's trailing end, not a gap in the middle)
##                  All four stand on one text baseline, the score's
##                  (_share_count_baseline(), src/ui/row_baseline.gd)
##   ComboLine      (an HFlowContainer) the combo row: the required combos
##                  (ComboGoals, "Needs: Full Spectrum ○"). The wave per
##                  source is not drawn: the Emitters' plates show the
##                  counts and the WaveIndicator speaks the wave (spec 15.34)
##   Status         the help sentence (help_label()), above the board on
##                  its axis (HEADER TEXT), at most two lines (its line spacing is 0, so two
##                  lines are the two line heights the plan reserves), cut with "..." after that (one
##                  line when the plan takes help_one_line; a start cue that
##                  would be cut drops its Tutorial suffix first,
##                  _fit_help_text()); its tooltip and accessible name keep it whole
##   EntropyGauge   the thin gauge under the board, hidden on levels without
##                  entropy
##   the control row: the operator tray (OperatorTray, named "Operators" for
##                  screen readers; on the web src/ui/aria_support.gd puts
##                  "Operators: " before the first tray button's
##                  description), the rewind buttons (RewindControl, spec
##                  15.19), Hint, Tutorial, Restart and the Notes toggle
##                  (MistakesButton, a 44 px round icon, the notes icon,
##                  named "Notes: shown" / "Notes: hidden", its tooltip
##                  "Hide notes" / "Show notes" over what it does; only
##                  while the board marks the mistakes of the last attempt,
##                  spec 15.11, set_mistakes_available(); it emits
##                  mistakes_toggled), in one HFlowContainer: "ControlRow"
##                  sideways (the tray first), "ButtonRow" upright, where the
##                  tray has its own row
##   PulseButton    the one filled pill: sideways at the control row's end,
##                  upright in the bottom trailing corner. It carries the
##                  wave countdown (PULSE FACE). Only on a level with a
##                  countdown (HudReveal's PulseButton, a data row; first
##                  world design Part H: the Observer is the pulse control).
##                  NO PULSE: without it _measure_parts() gives the plan no
##                  Pulse parts (&"pulse", &"pulse_least", &"tray_beside",
##                  &"row_alone", &"wing_pulse"; the landscape row is
##                  measured at the whole inner width), so the control row
##                  is the tray and the round buttons, centred, and in the
##                  wings the button row takes Pulse's place at the right
##                  wing's bottom (BoardLayout NO PULSE)
##   KeyLine        the keys of the shown controls (KEY LINE)
##   ContextButtons Rotate ("Turn") and Remove beside the operator they act
##                  on (CONTEXT BUTTONS), not in any row
## The board's WavePacer drives WaveIndicator and the Pulse face (pulse_face).
## There is no separate turn counter: a turn is a wave.
##
## LAYOUT (spec 15.34; src/ui/board_layout.gd, BoardLayout)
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
##   board to lay out again. arrangement() gives the plan's arrangement
##   (BoardLayout.STACKED or WINGS). The sideways phone form
##   (UiStyle.FORM_SIDEWAYS, spec 15.35) is planned as itself: wings,
##   EDGE_SIDEWAYS from the sides; stacked only when the wings would leave
##   the board under WINGS_MIDDLE_MIN (BoardLayout's wings_refused step).
##
## WINGS (design B.2; spec 15.34 as amended 2026-12-03): in landscape a
##   grid whose stacked plan is cramped (its cell under the floor, a
##   give-way step past "gaps", or a cell under 0.8 of the wings cell) takes
##   the wings when they give the larger cell (BoardLayout.plan(),
##   prefers_wings(); test_hud_layout_smoke's LAYOUT_FALLBACKS lists the
##   give-way steps each window and level takes). _measure_parts() then also measures
##   each wing part at the wing's width (_measure_wings()); _apply_wings()
##   puts each part in its &"wing_parts" rect. The left wing: Levels, the
##   level line, the count line, the combo goals, the gauge (no words), the
##   help sentence and the tray, two tiles a line (columns 2; 44 px tiles
##   when the plan took tray_44). In landscape the level line takes two
##   lines when even its short form ("Lv 25: ...") would be cut at the
##   wing's width and the wing has the height (the plan's level_one_line
##   step gives the second line back first; _set_level_lines(): word wrap,
##   the whole title when it wraps onto two lines, else the short form).
##   WIDE LEFT WING (landscape only, _relayout()): the left wing grows into
##   the width the board does not use (BoardLayout.wings_spare(), up to
##   WING_W_WIDE_MAX), so the title, the wave readout and the par chip keep
##   their words; never when it would cost the board a pixel of cell, a
##   give-way step or the par chip. The sideways phone's wings never widen
##   and keep the level line on one line. The right wing: the flag and Settings, the
##   button row (Hint, Tutorial, Restart, Notes, Rewind and To wave 1,
##   aligned to the end, wrapped) and Pulse the wing's full width at its
##   bottom (no Pulse: the button row at the bottom). No key line in wings. When the plan took combo_icons the combo
##   goals show their marks only (ComboGoals.icons_only; the names stay in
##   their accessible text and tooltip). WING SCROLL: a wing the plan gives a
##   page (&"wing_pages", its last give-way step wing_scroll) scrolls inside
##   itself: its parts keep their plan places less the wing's offset (no
##   container, so no part changes parent and the Tab links stay), a wheel
##   or a touch drag over the wing moves it (a drag past WING_DRAG_DEADZONE
##   cancels the press it started on, so a scroll never fires Pulse,
##   Restart or a Rewind hold), a part that takes the keyboard
##   focus is scrolled into view, and a thin bar (WingScrollLeft /
##   WingScrollRight, drawn on the wing's inner side) shows where the wing
##   stands. wing_scroll_offset() gives the offset (tests). _arrange() moves the tray out of the
##   control row (a child of the HUD) and back, only when the arrangement
##   changes, and emits focus_order_changed (deferred) so the board links
##   the Tab order again (the links are paths). In right to left the wings
##   swap sides (BoardLayout.mirrored()); the grid stays left to right.
##
## HEADER TEXT (owner 2026-12-03, replacing the leading column of
##   2026-12-02 in the stacked arrangement). Stacked (landscape and
##   upright), BoardLayout centres each header line's rect on the view's
##   middle, the axis of the gauge, the board and the control row, and the
##   text inside is centred too: the level line and the help sentence are
##   HORIZONTAL_ALIGNMENT_CENTER and the count and combo lines' flows are
##   ALIGNMENT_CENTER (the help box is a fixed reading width, HELP_MAX_W,
##   wider than a small board, so its text must be centred in it to sit on
##   the board's axis). In the wings the lines lead: LEFT and
##   ALIGNMENT_BEGIN, on the wing's leading edge. A Label whose
##   is_layout_rtl() is true draws LEFT on its right edge (checked headless
##   on Godot 4.6), and the labels and flows follow the application locale,
##   so Hebrew leads from the right with no extra code. _align_header()
##   sets both, at the build and whenever _arrange() changes the
##   arrangement.
##   THE SCORE'S ROOM. The count line ends in the score's reserved room (a
##   longer score and the gain, ScoreDisplay.trailing_room()), which is not
##   seen; centred as a box, the line's ink stood half that room left of
##   the axis (49 px on old level 5, now 29, at 1024x768, 2026-12-03). So a
##   centred count line that is on one line is moved by half the room toward
##   its trailing side
##   (_balance_count_line(), after every sort of the line; ink_shift()):
##   the line itself stands that far from its plan rect (count_line_shift()),
##   its parts stay inside it, and it never passes the view's edge.
##   A wrapped count line and the wings stay on the plan's rect.
##
## REVEAL (simpler start, src/systems/hud_reveal.gd): the board calls
## apply_reveal(HudReveal.shown_controls(level, show_all, timer_off)) with the ids
## (node names) of the controls this level shows; every other managed
## control is hidden (Rotate and the par chip from level 14, the score from 19,
## Remove and the rewind buttons from 29; the countdown on Pulse
## (the id &"PulseTimer", pulse_face.revealed) on every level unless the
## player's timer setting is Off;
## the gauge and the combo goals by the level's data).
## The tray hides the tiles of types the level does not offer itself
## (OperatorTray SHOWN TILES). Hidden controls take no room (the lines are
## measured without them), and the Tutorial pill shows only while it is
## both revealed and available (_tutorial_shown()). The Tab chains below
## hold only shown controls, so Tab never lands on a hidden one. Before the
## first apply_reveal() everything is shown. The keys of a hidden control
## still work; the board decides them as before.
##
## TAB ORDER (spec 15.34): Levels -> the count line in its drawn
## order (wave, Observers, par, then the stars and score last) -> combo
## goals -> gauge (info_chain()) -> the board's stops (the cursor
## cell, Turn and Remove, the hint chip; GameBoard._link_tab_order()) ->
## the tray's tiles -> Rewind -> To wave 1 -> Hint -> Tutorial -> Restart
## -> Notes -> Pulse -> the flag -> Settings (control_chain()) -> Levels.
## Only shown stops; the same order in right to left. When the shown stops
## change (a layout, the reveal, Notes or the Tutorial pill coming or going)
## _note_focus_order() emits focus_order_changed (deferred) and the board
## links the chain again. Arrow keys inside the control row are left to
## Godot's geometric search, which follows the drawn places, so Right moves
## to the control drawn on the right in Hebrew too (the tray's inside stays
## left to right).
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
## score, combos, gauge and timer use their `compact` forms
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
##   never change parents (in wings they move to the row's end). While a press of it (or of the rewind key) is
##   down (RewindControl.press_down()) a re-fit waits for press_released
##   (_relayout() returns at once, _keep_rewind_put(); board_area(),
##   layout_plan() and page_min_height() give the last plan meanwhile), so
##   a window re-fitted or turned mid-press (spec 15.25) never slides the
##   control row from under the pointer and never drops the press half-way.
##   The release lays the HUD out again, deferred, and emits
##   board_area_changed when the area moved. A press of a tray tile waits
##   the same way (_keep_tray_put(): button_down / button_up of the tiles),
##   because a re-fit between stacked and wings moves the tray to another
##   parent, and a control taken out of the tree loses its press. A release
##   that never arrives (the window or application loses focus, the tile
##   loses focus or is hidden) ends the wait too (_drop_tray_press()), so a
##   lost release never holds later re-fits back. A drag on
##   the board needs nothing: the grid keeps the pointer.
##
## PULSE WORD: Pulse shows its play triangle with the word "Pulse" (and the
##   replay's skip sign with "Skip"), and the icon alone where its widest
##   face with the word does not fit its rect (_fit_pulse()). The tooltips
##   and accessible descriptions keep the name and the keys. A view narrower
##   than PulseFace.WORD_MIN_WIDTH drops the word too (PulseFace.drop_word():
##   the time is the information).
##
## PULSE FACE (spec 15.34 / 15.36, Part D; src/ui/pulse_face.gd): the
##   wave countdown is drawn on Pulse itself: the time left ("0:42", "‖ 0:42"
##   while the clock is held, a warning triangle and "0:08!" in the last 10
##   s) on a small line under the icon and the word, and a thin line along
##   the pill's bottom edge that drains. Its width counts in Pulse's minimum
##   width (HudIcons.set_sub_line()), so the bare and worded forms above
##   account for it. Upright the plan gets Pulse's least size as
##   &"pulse_least" (the time keeps 12 px at font scale 0.8, so the face can
##   be wider than PULSE_MIN_W scaled). Pulse's accessible name never
##   changes with the seconds.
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
##   contrast). PULSE READY: set_pulse_ready(true) lifts that halo (the
##   board's "Now Pulse." moment: the follow-me demo's moves are all
##   repeated, spec 15.30 as amended 2026-12-11): the same halo, brighter
##   and reaching further (pulse_ready_halo(), pulse_ready_halo_width(),
##   pure), never a change of Pulse's size, colour or place, and no new
##   part. Its level (pulse_ready_level(), 0..1) eases at the stage lights'
##   pace (pulse_ready_step(), pure: StageLight's rise and fall, so never
##   faster than UiStyle.LIGHT_EASE_MIN); the frame loop moves it, a test
##   calls step_pulse_ready(delta) after set_process(false). Where the
##   planning halo is off (high contrast, reduced motion) there is no
##   lifted halo either: the ready cue is then the status line's words
##   alone. Outside planning nothing is drawn and the level waits at its
##   target. The board gives every Observer the same ready halo
##   (observer_ready_halo(), pure; OBSERVER TAP in game_board.gd: an
##   Observer tap pulses too), breathing on glow_clock(). The gauge colours, the banner and flash, the dialogs and the
##   tutorial stage keep the Synth Console look for now (spec section 8).
##
## ICON BUTTONS (src/ui/hud_icons.gd, HudIcons): Levels, Restart, Settings,
## Hint, Tutorial, Rotate, Remove and the Notes toggle are round 44 px icon
## buttons (UiStyle.BUTTON_ICON) with no word and no keycap on them; Pulse is
## the play triangle with "Pulse" (the skip sign with "Skip" in the replay;
## PULSE WORD). Each keeps its
## name as its accessible name, and its tooltip names it, says what it
## does and draws the keys as keycaps ("Rotate: Turns the selected
## operator. Shortcut: R"); the accessible descriptions say the keys in
## plain text ("Shortcut: X, Delete or Backspace."). The icons that mean
## time (play, skip, rewind, to wave 1) are never mirrored in Hebrew.
## KEY LINE (simpler start; spec 15.34): `key_line` ("KeyLine"), the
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
## parts mirror their own drawing (the Observers readout, the wave
## indicator, combo goals and stars; the Pulse face is centred). The operator tray stays
## left to right.
##
## OBSERVERS (spec 15.34, design B.3; spec 15.29): set_zones() hands
## the board's entries (`need` = required + waiting marks, `waiting` the
## marks, `waits` a waiting Observer) to the count line's Observers readout
## (src/ui/observers_readout.gd, node "ObserversReadout"): "◎ 1/2", each
## Observer's progress and waiting sentence as its accessible description.
## Its width is reserved per level (set_level_title() starts it again), so
## the count line never widens mid-level. After each plan, on a waiting
## level whose cell is under ObserversReadout.WAIT_CHIP_BELOW (48 px, where
## the cell draws no marks), the readout shows the wait chip "O2 waits ◔◔"
## instead (_relayout()). It is the tutorial's `collectors` target.
## zone_waiting_marks(index) gives the marks it holds (for tests).
##
## CONTEXT BUTTONS (spec 15.34, design B.3; src/ui/context_buttons.gd):
## `context_buttons` holds `rotate_button` ("RotateButton") and
## `remove_button` ("RemoveButton"), two round 44 px icon buttons that stand
## beside the operator the board acts on, on every form (touch too). The
## HUD names them, writes their tooltips and descriptions with their keys
## and sets each one's `visible` from the reveal (Rotate from level 14,
## Remove from level 29); the board shows the pair with show_context() while
## it has a target (GameBoard.context_target()) and hides it with
## hide_context(). Leaving planning (set_mode()) hides them; a reveal or a
## theme change places them again (ContextButtons.refit()). They emit
## rotate_pressed and remove_pressed as the row buttons did.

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
## Pulse's word ("Pulse") came or went (narrow phones drop it; the play
## triangle and the time stay): the board writes its ready line again
## (pulse_word_shown()).
signal pulse_word_changed()
## The mistakes toggle was pressed; `shown` is the new state.
signal mistakes_toggled(shown: bool)
## Portrait form only: board_area() changed (a resize, the grid size, a row
## that wraps differently). The board lays the grid out again.
signal board_area_changed()
## The shown Tab stops changed, or the tray changed parents (TAB ORDER and
## WINGS in the header): the board's Tab links are stale, and it makes them
## again.
signal focus_order_changed()

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
## Seconds the gauge's touch readout stays in the help sentence.
const HELP_READOUT_SEC: float = 4.0
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const PulseFace := preload("res://src/ui/pulse_face.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const ObserversReadout := preload("res://src/ui/observers_readout.gd")
const ParChip := preload("res://src/ui/par_chip.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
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
const ContextButtons := preload("res://src/ui/context_buttons.gd")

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
## (PULSE WORD in the header; PulseFace.drop_word()).
const PULSE_WORD_MIN_WIDTH: float = PulseFace.WORD_MIN_WIDTH
## Gap between the buttons of the button row; the rewind control's two
## buttons (RewindControl.BUTTON_GAP) and, landscape stacked, Pulse
## (BoardLayout.ROW_PULSE_GAP) stand the same gap apart.
const ROW_GAP: int = 8
## Redraws of the Pulse button's halo per second (it breathes slowly).
const GLOW_FPS: float = 20.0
## PULSE READY: the lifted halo of a ready board (the follow-me demo's
## ready line, spec 15.30; only where Pulse shows, from level 14, spec
## 15.41). Its alpha is the planning
## halo's plus this much (the planning halo breathes between
## UiStyle.GLOW_ALPHA_MIN and _MAX, so ready is always above its peak), and
## it reaches this many times as far.
const PULSE_READY_ALPHA_LIFT: float = 0.26
const PULSE_READY_WIDTH_GAIN: float = 2.0
## Upright tablets (BoardLayout, Pulse's rect): Pulse's widest width in
## points (253 px at 1024x1366), so the largest tablet keeps a Pulse of a
## comfortable size; a longer label keeps its own width. BoardLayout's
## number (spec 15.34), aliased here.
const TABLET_PULSE_MAX: float = BoardLayout.TABLET_PULSE_MAX
## LAYOUT: the gap between the parts of a header line, and the help
## sentence's widest width (before the font scale).
const HEADER_GAP: int = 12
## WING SCROLL: the bar's width and its gap from the wing, and one wheel
## step (points at scale 1).
const WING_BAR_W: int = 3
const WING_BAR_GAP: int = 2
const WING_WHEEL_STEP: int = 40
## WING SCROLL: how far (points) a finger travels on a wing before it is a
## scroll and no longer a press (the press under it is cancelled).
const WING_DRAG_DEADZONE: float = 10.0
const HELP_MAX_W: int = 640
var entropy_gauge: EntropyGauge = null
var operator_tray: OperatorTray = null
var score_display: ScoreDisplay = null
## The wave / turn readout (spec 15.14); it speaks the whole wave (spec 15.34).
var wave_indicator: WaveIndicator = null
## Required combos with their state (hidden when the level needs none).
var combo_goals: ComboGoals = null
## "◎ 1/2" in the count line (OBSERVERS in the header).
var observers_readout: ObserversReadout = null
## The par chip on the count line (spec 15.38; HudReveal from level 14).
var par_chip: ParChip = null
## GIVE-WAY: the last _fit_par_chip() found no room and put the chip away.
var _par_chip_away: bool = false
## PAR CHIP, A LINE OF ITS OWN (_fit_par_chip()): true while the left wing's
## count line is measured or laid out and _relayout() found that the line
## costs the board nothing.
var _chip_line_ok: bool = false
## Whether _relayout() gave the left wing's par chip that line.
var _wing_chip_line: bool = false
## Planning time / auto-pulse countdown above the Pulse button (spec 15.14).
## The wave countdown drawn on Pulse (PULSE FACE); WavePacer drives it.
var pulse_face: PulseFace = null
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
## CONTEXT BUTTONS: the pair beside the operator, and its two buttons.
var context_buttons: ContextButtons = null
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
## True when the replay face leaves out "Skip" because the sign and the
## word do not fit the Pulse button's room (_place_rewind()).
var _skip_bare: bool = false
## A layout left the rewind control in its row because a press was down
## (REWIND in the header); it is placed again when the press is over.
var _rewind_move_waiting: bool = false
## WINGS: true while the parts stand in the wings (_arrange()).
var _wings: bool = false
## WINGS: a press of a tray tile is down (button_down, not yet button_up),
## and a layout waited for it.
var _tray_press_down: bool = false
var _tray_move_waiting: bool = false
## Portrait: Pulse shows its triangle without "Pulse" (PULSE WORD).
var _pulse_bare: bool = false
## pulse_word_shown() when _show_pulse_face() last ran (pulse_word_changed).
var _pulse_word_was: bool = true
var _compact: bool = false
## The breathing halo around the Pulse button (drawn by _draw_pulse_glow()).
var _pulse_glow: GlassPillBox = null
var _glow_clock: float = 0.0
var _glow_redraw: float = 0.0
## PULSE READY: what set_pulse_ready() asked for, and the eased level.
var _pulse_ready: bool = false
var _pulse_ready_level: float = 0.0
var _level_label: Label = null
## The level line's number and name (set_level_title()).
var _level_number: int = 0
var _level_name: String = ""
var _world_name: String = ""
var _status_label: Label = null
## The board's last zone entries (OBSERVERS).
var _zones: Array[Dictionary] = []
var _mode: StringName = MODE_PLAN
var _status_is_error: bool = false
## True while the status line shows the level's cue (spec 15.30, set_status()
## with `cue`).
var _status_cue: bool = false
## The line's shorter form (the cue alone, the guide line without its key),
## written when the whole line would be cut (set_status()).
var _status_bare: String = ""
## The line's shortest form, written when `_status_bare` would be cut too.
var _status_tiny: String = ""
## The status line's text as given to set_status().
var _status_full: String = ""
## show_help_for(): seconds left (-1 = no loan), the sentence to put back
## (text, is_error, spoken, cue) and a counter that retires old timers.
var _help_loan_left: float = -1.0
var _help_before: Array = ["", false, "", false, ""]
var _help_loan_id: int = 0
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
## The count line's planned x (NAN before the first plan) and how far it
## stands from it now (THE SCORE'S ROOM).
var _count_line_x: float = NAN
var _count_line_shift: float = 0.0
var _combo_line: HFlowContainer = null
## LAYOUT: the last plan, the view it was made for, the page height it
## asks for (page_min_height()) and whether a layout is queued.
var _plan: Dictionary = {}
var _plan_for: Vector2 = Vector2(-1.0, -1.0)
## The left wing measured at its wide width (WIDE LEFT WING in _relayout()).
var _wide_left_wing: bool = false
## WIDE LEFT WING: the widest the wide left wing may be (the least wing plus
## BoardLayout.wings_spare() of the least plan), and whether it asks for the
## whole cap (WING_W_WIDE_MAX) or only for its title and wave readout.
var _wide_left_room: float = 0.0
var _wide_left_whole: bool = false
var _page_need: float = 0.0
var _relayout_queued: bool = false
## TAB ORDER: the instance ids of the stops at the last _note_focus_order().
var _focus_key: Array[int] = []
## WING SCROLL: the wings that scroll (_setup_wing_scroll()) and their bars.
var _wing_scroll: Dictionary = {}
## WING SCROLL: the touches that started on a scrolling wing: touch index ->
## {"id": wing id, "travel": points moved, "scrolling": past the deadzone}.
var _wing_touches: Dictionary = {}
var _wing_bars: Dictionary = {}
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.theme()
	_portrait = UiStyle.portrait_form()
	_build()
	_style_rail()
	_apply_compact(UiStyle.is_compact(size) or _portrait, true)
	_layout_panel()
	set_mode(MODE_PLAN)
	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.gui_focus_changed.is_connected(_on_focus_changed):
		viewport.gui_focus_changed.connect(_on_focus_changed)


func _process(delta: float) -> void:
	# The Pulse button's halo breathes while planning (a few redraws a second).
	_glow_clock += delta
	_glow_redraw -= delta
	if _glow_redraw <= 0.0 and pulse_button != null and pulse_button.is_visible_in_tree():
		_glow_redraw = 1.0 / GLOW_FPS
		pulse_button.queue_redraw()
	step_pulse_ready(delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and pulse_button != null and not _laying_out:
		_relayout()
	# A tile's release that happens while the window is away never arrives
	# (no button_up): the tray's wait ends here (_drop_tray_press()).
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_drop_tray_press()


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


## The last plan's arrangement: BoardLayout.STACKED or BoardLayout.WINGS.
func arrangement() -> StringName:
	return StringName(layout_plan().get(&"arrangement", &""))


## The help sentence (the board's status line, "Status"): above the board
## on its axis (HEADER TEXT), at most two lines (one when the plan takes help_one_line), cut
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
	# OBSERVERS: a new level reserves the readout's width again.
	observers_readout.reset_reserve()
	par_chip.reset_reserve()
	# The cell floor follows the level (BoardLayout.cell_floor()).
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
	if _level_label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		# Two lines (landscape wings): the whole title when it wraps onto
		# two lines, else the short form (cut with "..." on its second line
		# if even that is too long).
		var full: String = I18n.t(LEVEL_PREFIX_FULL) % [_level_number, _level_name]
		var style: StyleBox = _level_label.get_theme_stylebox(&"normal")
		var inner: float = _level_label.size.x - (style.get_minimum_size().x if style != null else 0.0)
		text = full if _level_title_lines(full, inner) <= 2 else I18n.t(LEVEL_PREFIX_SHORT) % [_level_number, _level_name]
	if _level_label.text != text:
		_level_label.text = text
		_level_label.tooltip_text = level_tooltip(text, _world_name)


## The level's required combos (ids) and those triggered so far.
func set_required_combos(required: Array[StringName], triggered: Array[StringName]) -> void:
	combo_goals.set_goals(required, triggered)
	_queue_relayout()


## Per-collector progress: the Array from GameSession.zone_progress()
## ({zone_index, pos, accepts, delivered, required, waiting, need, met}),
## plus `waits` (bool) from the board (OBSERVERS in the header).
func set_zones(progress: Array[Dictionary]) -> void:
	var resized: bool = progress.size() != _zones.size()
	_zones = progress.duplicate()
	observers_readout.set_zones(_zones)
	_fit_wait_chip()
	if resized:
		_queue_relayout()


## The waiting marks Observer `index` holds in the readout (0 for an
## unknown one; spec 15.29).
func zone_waiting_marks(index: int) -> int:
	return observers_readout.waiting_marks(index)


## OBSERVERS: the readout shows the wait chip while the plan's cell is under
## ObserversReadout.WAIT_CHIP_BELOW on a waiting level. Its width covers
## both forms, so this never moves the count line.
func _fit_wait_chip() -> void:
	if observers_readout == null:
		return
	var cell: float = float(_plan.get(&"cell", 0.0))
	observers_readout.set_chip_form(cell > 0.0 and ObserversReadout.chip_form_for(_zones, cell))


## One line of feedback above the board ("Kin armed...", "Cannot place
## here: cell is a wall"). `spoken`: the line's screen-reader name when it
## differs from `text` (the board leaves key names out of the written line on
## a touch phone and keeps them in the spoken one, spec 15.23); "" = `text`.
## `cue`: the line is the level's cue (spec 15.30; status_cue_shown()). The
## help sentence shows it like any other line: at most two lines, cut with
## "..." after that, whole in its tooltip and accessible name.
## `_cue_short`: the cue's shorter form (GameBoard.cue_short_text()); kept in
## the signature for its callers, not shown since the help sentence has one
## rule for every line (spec 15.34, B.1).
## `cue_bare`: the line's shorter form, written instead of `text` when
## `text` would be cut with "..." (_fit_help_text()): for the cue, the cue
## without its pointer to the tutorial (GameBoard.cue_bare_text()), since the
## Tutorial pill is on screen; for the follow-me guide line, its form without
## a key (GameBoard._follow_guide()). The tooltip and the accessible name
## keep `text` / `spoken`. "" = none.
## `tiny`: a shorter form still, written when `cue_bare` would be cut too
## (the guide line's tiny form, "Tap the frame."). "" = none.
func set_status(text: String, is_error: bool = false, spoken: String = "", cue: bool = false, _cue_short: String = "", cue_bare: String = "", tiny: String = "") -> void:
	_help_loan_left = -1.0
	_status_cue = cue and not text.is_empty()
	_status_full = text
	_status_bare = cue_bare if cue_bare != text else ""
	_status_tiny = tiny if tiny != text and tiny != cue_bare else ""
	_status_is_error = is_error
	_status_label.text = text
	_status_label.accessibility_name = text if spoken.is_empty() else spoken
	_status_label.tooltip_text = text
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS_ERROR if is_error else UiStyle.LABEL_STATUS
	_fit_help_text()


## The help sentence's written text: the whole line, or its shorter form
## (`_status_bare`) when the whole line needs more lines than the label
## shows (it would end in "..."). Called on set_status() and when the
## label's place or line count changes.
func _fit_help_text() -> void:
	if _status_label == null:
		return
	if _status_label.text != _status_full:
		_status_label.text = _status_full
	if _status_bare.is_empty() or not _status_label.is_inside_tree() or _status_label.size.x <= 0.0:
		return
	if _status_label.get_line_count() > _status_label.max_lines_visible:
		_status_label.text = _status_bare
		if not _status_tiny.is_empty() and _status_label.get_line_count() > _status_label.max_lines_visible:
			_status_label.text = _status_tiny


## Shows `text` as the help sentence for `seconds`, then puts the previous
## sentence back (a later set_status() ends the loan and keeps its own text).
## The touch readout of the gauge uses it (spec 15.34, B.3). The time
## runs on the tree's clock; step() is the same clock for a test.
func show_help_for(text: String, seconds: float) -> void:
	if _help_loan_left < 0.0:
		_help_before = [_status_full, _status_is_error, _status_label.accessibility_name, _status_cue, _status_bare, _status_tiny]
	set_status(text, false)
	_help_loan_left = maxf(seconds, 0.0)
	_help_loan_id += 1
	if is_inside_tree() and seconds > 0.0:
		# A bound method, not a lambda: a HUD freed before the timer fires
		# loses the connection with it, so nothing runs on a freed HUD.
		get_tree().create_timer(seconds).timeout.connect(_end_help_loan.bind(_help_loan_id))


## Advances the loan of show_help_for() by `delta` seconds.
func step(delta: float) -> void:
	if _help_loan_left < 0.0:
		return
	_help_loan_left -= delta
	if _help_loan_left > 0.0:
		return
	_finish_help_loan()


## The tree timer of loan `id` ran out: ends it, unless a newer loan or a
## set_status() has replaced it.
func _end_help_loan(id: int) -> void:
	if id == _help_loan_id and _help_loan_left >= 0.0:
		_finish_help_loan()


## Puts back the help sentence from before the loan.
func _finish_help_loan() -> void:
	_help_loan_left = -1.0
	var before: Array = _help_before
	set_status(before[0] as String, before[1] as bool, before[2] as String, before[3] as bool, "", before[4] as String, before[5] as String)


## A tap on the gauge: on a touch phone (no key hints) its numbers and advice
## go into the help sentence for HELP_READOUT_SEC.
func _on_gauge_tapped() -> void:
	if Keycap.hints_shown() or not entropy_gauge.is_visible_in_tree():
		return
	show_help_for(entropy_gauge.readout(), HELP_READOUT_SEC)


## True while the status line shows the level's cue (set_status() `cue`).
func status_cue_shown() -> bool:
	return _status_cue


## True while the language button's popup of flags is open; the WavePacer
## holds the wave clock meanwhile (spec 15.14, 15.22).
func language_popup_open() -> bool:
	return language_picker != null and is_instance_valid(language_picker) and language_picker.popup_open()


## PULSE READY (LOOK in the header): lifts (true) or lowers the halo round
## Pulse. The level eases in the frame loop; where no halo is drawn (not
## planning, high contrast, reduced motion) it goes to its target at once.
func set_pulse_ready(on: bool) -> void:
	if _pulse_ready == on:
		return
	_pulse_ready = on
	_settle_pulse_ready()
	if pulse_button != null:
		pulse_button.queue_redraw()


## What set_pulse_ready() last asked for.
func pulse_ready() -> bool:
	return _pulse_ready


## The lifted halo's eased level, 0 (the planning halo) to 1 (ready).
func pulse_ready_level() -> float:
	return _pulse_ready_level


## Moves the lifted halo's level by `delta` seconds (the frame loop's step;
## tests call it after set_process(false)). Redraws Pulse while it moves.
func step_pulse_ready(delta: float) -> void:
	var next: float = pulse_ready_step(_pulse_ready_level, _pulse_ready, delta)
	if is_equal_approx(next, _pulse_ready_level):
		return
	_pulse_ready_level = next
	if pulse_button != null:
		pulse_button.queue_redraw()


## The level goes straight to its target while no halo is drawn at all, so
## nothing eases unseen and a later wave never starts with a falling halo.
func _settle_pulse_ready() -> void:
	if _mode != MODE_PLAN or UiStyle.reduced_motion() or UiStyle.high_contrast():
		_pulse_ready_level = 1.0 if _pulse_ready else 0.0


## PULSE READY, pure: `level` (0..1) after `delta` seconds on its way to 1
## (`on`) or 0, at StageLight's pace: 0 to full over RISE_SECONDS, full to 0
## over FALL_SECONDS, both at least UiStyle.LIGHT_EASE_MIN.
static func pulse_ready_step(level: float, on: bool, delta: float) -> float:
	var held: float = clampf(level, 0.0, 1.0)
	if delta <= 0.0:
		return held
	if on:
		return minf(held + delta / StageLight.RISE_SECONDS, 1.0)
	return maxf(held - delta / StageLight.FALL_SECONDS, 0.0)


## PULSE READY, pure: the planning halo `base` lifted by `level` (0..1): the
## same colour with more alpha. A halo that is off (alpha 0: high contrast,
## reduced motion) stays off.
static func pulse_ready_halo(base: Color, level: float) -> Color:
	if base.a <= 0.0:
		return base
	return Color(base, minf(base.a + PULSE_READY_ALPHA_LIFT * clampf(level, 0.0, 1.0), 1.0))


## PULSE READY, pure (OBSERVER TAP, spec 15.30 amendment 2026-12-12): the
## same lifted halo for an Observer cell, which has no planning halo of its
## own: pulse_ready_halo() faded in by `level`, so at 0 nothing is drawn and
## at 1 it is Pulse's ready halo. Off where `base` is off.
static func observer_ready_halo(base: Color, level: float) -> Color:
	var lit: Color = pulse_ready_halo(base, level)
	return Color(lit, lit.a * clampf(level, 0.0, 1.0))


## The breathing clock of the planning halo (UiStyle.glow_color()'s time),
## for the board's Observer halo, which breathes with Pulse's.
func glow_clock() -> float:
	return _glow_clock


## PULSE READY, pure: how far the halo reaches at `level` (0..1).
static func pulse_ready_halo_width(level: float) -> float:
	return UiStyle.GLOW_WIDTH * 1.5 * lerpf(1.0, PULSE_READY_WIDTH_GAIN, clampf(level, 0.0, 1.0))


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
		hide_context()
	set_process(plan and not UiStyle.reduced_motion() and not UiStyle.high_contrast())
	_settle_pulse_ready()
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


## CONTEXT BUTTONS: shows Turn and Remove beside `op`, the operator's cell
## (HUD coordinates), inside `board` (the board's area) and this HUD, apart
## from `blocked` (the other operators' cells) and, where a side allows it,
## from `pieces` (the Emitter, Observer and Barrier cells), and never over
## a part of the HUD (context_keep_off(); ContextButtons KEEP OFF THE HUD).
## Only while planning; with no button revealed nothing shows.
func show_context(op: Rect2, board: Rect2, blocked: Array[Rect2], pieces: Array[Rect2] = []) -> void:
	if _mode != MODE_PLAN:
		hide_context()
		return
	context_buttons.place(op, board, Rect2(Vector2.ZERO, size), blocked, pieces, context_keep_off())


## CONTEXT BUTTONS: the rects (HUD coordinates) Turn and Remove never cover:
## every part of the layout plan but the board (the help sentence, the
## header lines, the gauge, the control rows, Pulse, the key line, the
## corners; in the wings, both wings).
func context_keep_off() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var rects: Dictionary = layout_plan().get(&"rects", {}) as Dictionary
	for id: Variant in rects:
		if StringName(id) == &"board":
			continue
		var rect: Rect2 = rects[id]
		if rect.has_area():
			out.append(rect)
	return out


## CONTEXT BUTTONS: hides the pair.
func hide_context() -> void:
	if context_buttons != null:
		context_buttons.hide_buttons()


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
	# A round icon (ICON BUTTONS): no word on it. The state is the pressed
	# pill's heavier edge and the name; the tooltip says what a press does
	# ("Hide notes") over what the toggle is for.
	var shown: bool = mistakes_button.button_pressed
	mistakes_button.accessibility_name = I18n.t("Notes: shown") if shown else I18n.t("Notes: hidden")
	mistakes_button.accessibility_description = I18n.t("Shows or hides the notes from your last try on the cells.")
	var action: String = I18n.t("Hide notes") if shown else I18n.t("Show notes")
	mistakes_button.tooltip_text = "%s\n%s" % [action, mistakes_button.accessibility_description]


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
	_reveal_hidden = hidden
	for control: Control in [pulse_button, hint_button, restart_button, menu_button, settings_button,
			wave_indicator, rotate_button, score_display, remove_button, rewind_control, par_chip]:
		control.visible = revealed(StringName(control.name))
	pulse_face.revealed = revealed(&"PulseTimer")
	pulse_face.refresh()
	entropy_gauge.visible = _entropy_wanted and revealed(&"EntropyGauge")
	# CONTEXT BUTTONS: the pair takes the size of the buttons it shows now.
	context_buttons.refit()
	if not revealed(&"ComboGoals"):
		combo_goals.visible = false
	if tutorial_button != null:
		tutorial_button.visible = _tutorial_shown()
	_refresh_key_line()
	_layout_panel()
	_note_focus_order()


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
		elif id == &"PulseButton":
			# The P key stays an untaught shortcut with no Pulse button: the
			# Observer is the on-screen control for that action.
			shown = true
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


## TAB ORDER: the stops of `controls` that can take the focus now (shown
## on screen, focus_mode not none), in order.
static func _focus_stops(controls: Array[Control]) -> Array[Control]:
	var result: Array[Control] = []
	for control: Control in controls:
		if control == null or not is_instance_valid(control) or control.focus_mode == Control.FOCUS_NONE:
			continue
		var shown: bool = control.is_visible_in_tree() if control.is_inside_tree() else control.visible
		if shown:
			result.append(control)
	return result


## TAB ORDER: the stops before the board, top of the screen first: Levels,
## the count line's parts in their drawn order (the wave readout, the
## Observers readout, the par chip where its GIVE-WAY put it, the stars and
## score last: CountLine's child order), the combo goals (right after Levels when
## the plan put them in the corner row, combo_in_corners), the gauge. Only
## the shown ones.
func info_chain() -> Array[Control]:
	var list: Array[Control] = [menu_button]
	# RESCUE combo_in_corners: the combo goals are in the corner row, drawn
	# before the count line, so they come right after Levels.
	var combo_first: bool = (_plan.get(&"steps", []) as Array).has(&"combo_in_corners")
	if combo_first:
		list.append(combo_goals)
	list.append_array(_count_line_order())
	if not combo_first:
		list.append(combo_goals)
	list.append(entropy_gauge)
	return _focus_stops(list)


## The count line's parts in CountLine's child order (the par chip moves
## among them, _fit_par_chip()); before the header is built, _count_parts().
func _count_line_order() -> Array[Control]:
	var parts: Array[Control] = _count_parts()
	if _count_line == null:
		return parts
	var ordered: Array[Control] = []
	for child: Node in _count_line.get_children():
		var control: Control = child as Control
		if control != null and parts.has(control):
			ordered.append(control)
	for part: Control in parts:
		if not ordered.has(part):
			ordered.append(part)
	return ordered


## TAB ORDER: the stops after the board (and its Turn / Remove pair and the
## hint chip, which the board puts between): the tray's tiles in type order,
## Rewind, To wave 1, Hint, Tutorial, Restart, Notes, Pulse, the flag,
## Settings. Only the shown ones.
func control_chain() -> Array[Control]:
	var list: Array[Control] = []
	if operator_tray != null:
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			list.append(operator_tray.button_for(op_type))
	if rewind_control != null:
		list.append(rewind_control.rewind_button)
		list.append(rewind_control.first_button)
	list.append_array([hint_button, tutorial_button, restart_button, mistakes_button, pulse_button] as Array[Control])
	if language_picker != null:
		list.append(language_picker.opener())
	list.append(settings_button)
	return _focus_stops(list)


## First stop after the board's own stops: the first of control_chain()
## (Settings, which every level shows, when nothing is on screen; never
## Pulse, which a level with no countdown hides).
func first_focus() -> Control:
	var chain: Array[Control] = control_chain()
	return chain[0] if not chain.is_empty() else settings_button


## Last stop of the Tab order (Settings); Tab from it goes to Levels.
func last_focus() -> Control:
	return settings_button


## Last stop before the board: the last shown of info_chain() (the gauge
## on a level with chaos, else the combo goals, else the Observers readout).
func info_last_focus() -> Control:
	var chain: Array[Control] = info_chain()
	return chain[chain.size() - 1] if not chain.is_empty() else menu_button


## TAB ORDER: emits focus_order_changed (deferred) when the shown stops are
## other than at the last call, so the board links the chain again (its
## links are paths, and a hidden stop would break the walk).
func _note_focus_order() -> void:
	var key: Array[int] = []
	for control: Control in info_chain() + control_chain():
		key.append(control.get_instance_id())
	if key == _focus_key:
		return
	_focus_key = key
	focus_order_changed.emit.call_deferred()


## Re-reads font scale, contrast and colours for the whole HUD.
func apply_theme() -> void:
	theme = UiStyle.theme()
	ThemePalette.restyle_tree(self)
	_style_rail()
	set_process(_mode == MODE_PLAN and not UiStyle.reduced_motion() and not UiStyle.high_contrast())
	_settle_pulse_ready()
	set_status(_status_full, _status_is_error, _status_label.accessibility_name, _status_cue, "", _status_bare, _status_tiny)
	entropy_gauge.apply_theme()
	operator_tray.apply_theme()
	score_display.apply_theme()
	combo_goals.apply_theme()
	wave_indicator.apply_theme()
	pulse_face.apply_theme()
	rewind_control.apply_theme()
	observers_readout.apply_theme()
	par_chip.apply_theme()
	_refresh_key_line()
	_apply_compact(_compact, true)
	_layout_panel()
	context_buttons.refit()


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
	# HEADER TEXT: centred stacked, leading in the wings (_align_header()).
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_label.clip_text = true
	_level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_level_label.resized.connect(_fit_level_title)
	add_child(_level_label)

	# The count line: the wave readout, the score (its gain and the star
	# targets) and the Observers readout.
	_count_line = _header_flow("CountLine")
	wave_indicator = WaveIndicator.new()
	wave_indicator.name = "WaveIndicator"
	wave_indicator.total_changed.connect(_queue_relayout)
	_count_line.add_child(wave_indicator)
	observers_readout = ObserversReadout.new()
	observers_readout.name = "ObserversReadout"
	_count_line.add_child(observers_readout)
	par_chip = ParChip.new()
	par_chip.name = "ParChip"
	_count_line.add_child(par_chip)
	# The score is last (owner 2026-12-02, tidy header): its strip width
	# keeps room for a four-digit score and the gain, and that room is then
	# at the line's trailing end, where it is not seen as a gap.
	score_display = ScoreDisplay.new()
	score_display.name = "ScoreDisplay"
	_count_line.add_child(score_display)
	_count_line.sort_children.connect(_balance_count_line)

	# The combo row: the required combos.
	_combo_line = _header_flow("ComboLine")
	combo_goals = ComboGoals.new()
	combo_goals.name = "ComboGoals"
	_combo_line.add_child(combo_goals)

	_status_label = Label.new()
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS
	_status_label.name = "Status"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.max_lines_visible = 2
	_status_label.clip_text = true
	_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	# Two lines are exactly two line heights (_status_line_height() * 2, what
	# the plan reserves): with the theme's line spacing they need 2 px more
	# and the second line is cut to "...".
	_status_label.add_theme_constant_override(&"line_spacing", 0)
	_status_label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	# The paragraph's direction is the language's, never AUTO: AUTO takes the
	# direction of the first strong letter, so a Hebrew line that opens with
	# a Latin name ("Kin ...", "O2: ...") came out left to right (the rule of
	# Keycap.fill_rich_text()). The HUD is rebuilt on a language change.
	_status_label.text_direction = Control.TEXT_DIRECTION_RTL if I18n.is_rtl() else Control.TEXT_DIRECTION_LTR
	_status_label.resized.connect(_fit_help_text)
	add_child(_status_label)

	entropy_gauge = EntropyGauge.new()
	entropy_gauge.name = "EntropyGauge"
	entropy_gauge.balance_hints = true  # predicted value, advice row, announcements (spec 15.13)
	entropy_gauge.thin = true
	entropy_gauge.tapped.connect(_on_gauge_tapped)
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
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var tile: Button = operator_tray.button_for(op_type)
		if tile != null:
			tile.button_down.connect(_on_tray_button_down)
			tile.button_up.connect(_on_tray_button_up)
			# A press whose release is lost (focus moved away, the tile hidden)
			# must not hold every later re-fit back. A focus loss mid-press is
			# safe to end the wait on: BaseButton itself drops the press when
			# it loses focus (it ends press_attempt and emits button_up), so
			# no pressed tile is left to re-parent.
			tile.focus_exited.connect(_drop_tray_press)
			tile.visibility_changed.connect(_drop_tray_press)
	rewind_control = RewindControl.new()
	rewind_control.press_released.connect(_on_rewind_press_released)
	button_row.add_child(rewind_control)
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
	mistakes_button = _rail_button("", I18n.t("Notes: shown"), "")
	mistakes_button.name = "MistakesButton"
	HudIcons.attach(mistakes_button, &"notes")
	mistakes_button.toggle_mode = true
	mistakes_button.button_pressed = true
	mistakes_button.visible = false
	mistakes_button.toggled.connect(_on_mistakes_toggled)
	_refresh_mistakes_button()
	for button: Button in [hint_button, tutorial_button, restart_button, mistakes_button]:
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
	# The countdown under them (PULSE FACE), drawn after the icon and word.
	pulse_face = PulseFace.new()
	pulse_face.attach(pulse_button)
	pulse_face.reserve_changed.connect(_on_pulse_reserve_changed)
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

	# CONTEXT BUTTONS: last, so they draw over every other part. Key names in
	# the descriptions and tooltips come from refresh_key_hints().
	context_buttons = ContextButtons.new()
	rotate_button = context_buttons.rotate_button
	rotate_button.accessibility_name = I18n.t("Rotate operator")
	rotate_button.pressed.connect(_emit_pressed.bind(&"rotate_pressed"))
	remove_button = context_buttons.remove_button
	remove_button.accessibility_name = I18n.t("Remove operator")
	remove_button.pressed.connect(_emit_pressed.bind(&"remove_pressed"))
	add_child(context_buttons)


## A header line that wraps (the count line, the combo line; HEADER TEXT).
func _header_flow(node_name: String) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = node_name
	# HEADER TEXT: centred stacked, leading in the wings (_align_header()).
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
## The numbers live in BoardLayout (spec 15.34); these are aliases.
const SMALL_PHONE_MIN_W: float = BoardLayout.SMALL_PHONE_MIN_W
const SMALL_PHONE_MIN_H: float = BoardLayout.SMALL_PHONE_MIN_H


## The upright cell floor (pure): the plan keeps the board's cell at least
## this before the page scrolls. BoardLayout.CELL_MIN (24, the same value as
## UiStyle.PORTRAIT_MIN_CELL) on a small phone (`view` under
## SMALL_PHONE_MIN_W x SMALL_PHONE_MIN_H), else 44 on levels 1-46 and 28 after them (BoardLayout.cell_floor()).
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


## True while the view is too narrow for Pulse's and Skip's word
## (PULSE_WORD_MIN_WIDTH).
func _pulse_word_dropped() -> bool:
	var width: float = _view_width()
	return PulseFace.drop_word(width)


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
	var word_now: bool = pulse_word_shown()
	if word_now != _pulse_word_was:
		_pulse_word_was = word_now
		pulse_word_changed.emit()


## True while Pulse shows its word while planning ("Pulse" beside the play
## triangle); false on a view that drops it, where the button shows only the
## triangle and the time, so a written line that sends the player to pulse
## names what is there instead ("Now tap the Observer to pulse.", short
## "Tap the triangle."; OBSERVER TAP in game_board.gd).
func pulse_word_shown() -> bool:
	return not (_pulse_word_dropped() or _pulse_bare)


## The status line's whole text as given to set_status() (the help sentence
## may show a shorter form of it).
func status_text() -> String:
	return _status_full


## The countdown took or gave back its line on Pulse (PULSE FACE): Pulse's
## widths changed, so the HUD is laid out again (deferred).
func _on_pulse_reserve_changed() -> void:
	if is_inside_tree():
		_layout_panel.call_deferred()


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
## music phrase (UiStyle.glow_level); none under reduced motion, in high
## contrast or while the button is disabled. PULSE READY lifts it
## (pulse_ready_halo(), pulse_ready_halo_width()); the halo is drawn outside
## the button's rect, so Pulse never changes its size.
func _draw_pulse_glow() -> void:
	if _pulse_glow == null or pulse_button.disabled or _mode != MODE_PLAN:
		return
	var halo: Color = pulse_ready_halo(UiStyle.glow_color(UiStyle.color(&"stage.fill"), _glow_clock), _pulse_ready_level)
	if halo.a <= 0.0:
		return
	_pulse_glow.halo_width = pulse_ready_halo_width(_pulse_ready_level)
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


## The form the plan is made for: the window's form (UiStyle.form()).
static func _plan_form() -> StringName:
	return UiStyle.form()


## LAYOUT: measures the parts, asks BoardLayout.plan() for the view, places
## every part in its rect (mirrored in right to left) and works out
## board_area() and page_min_height(). Emits board_area_changed when the
## area moved, unless `notify` is false (the board is asking).
func _relayout(notify: bool = true) -> void:
	if _laying_out or pulse_button == null:
		return
	# A press of the rewind control is down: the re-fit waits for its
	# release (REWIND in the header), or the control row would slide from
	# under the pointer and the hold would stop counting.
	if not _plan.is_empty() and (_keep_rewind_put() or _keep_tray_put()):
		return
	var view: Vector2 = _view_size()
	if view.x < 1.0 or view.y < 1.0:
		return
	_laying_out = true
	var form: StringName = _plan_form()
	var fs: float = ThemePalette.font_scale()
	_wide_left_wing = false
	_wing_chip_line = false
	var parts: Dictionary = _measure_parts(view, form, fs)
	var plan: Dictionary = BoardLayout.plan(view, form, _grid_cells, _level_number, fs, parts)
	if plan.get(&"arrangement", &"") == BoardLayout.WINGS and revealed(&"ParChip"):
		# PAR CHIP, A LINE OF ITS OWN (owner 2026-12-03: the chip dropped
		# its word while the wing stood empty under the tray): a left wing
		# gives the chip one more line, in its widest form, when that costs
		# the board nothing (the same test as the wide wing: the same cell
		# and no give-way step the plan did not take already, so a phone
		# held sideways plans as it did).
		_wing_chip_line = true
		var lined_parts: Dictionary = _measure_parts(view, form, fs)
		var lined: Dictionary = BoardLayout.plan(view, form, _grid_cells, _level_number, fs, lined_parts)
		if _wide_costs_nothing(plan, lined):
			parts = lined_parts
			plan = lined
		else:
			_wing_chip_line = false
	if form == UiStyle.FORM_LANDSCAPE and plan.get(&"arrangement", &"") == BoardLayout.WINGS:
		# WIDE LEFT WING (owner 2026-12-02, "widen it"; 2026-12-03, "the
		# widest width that keeps the board's cell"): a landscape left wing
		# grows into the room the board does not use (the least wing plus
		# BoardLayout.wings_spare(), at most WING_W_WIDE_MAX): first the
		# whole of that room, then only its title and wave readout on one
		# line each. A width is kept when the plan stays wings with the
		# same cell, no give-way step it did not take already and the par
		# chip still shown where it was; else the parts are measured again
		# at the least width. The sideways phone form never widens.
		var least_w: float = (parts.get(&"wing_left", Vector2.ZERO) as Vector2).x
		var chip_shown: bool = not _par_chip_away_at(least_w)
		var least_plan: Dictionary = plan
		_wide_left_room = least_w + BoardLayout.wings_spare(plan)
		var kept: bool = false
		for whole: bool in [true, false]:
			_wide_left_wing = true
			_wide_left_whole = whole
			var wide_parts: Dictionary = _measure_parts(view, form, fs)
			var wide_w: float = (wide_parts.get(&"wing_left", Vector2.ZERO) as Vector2).x
			var wide: Dictionary = {}
			if wide_w > least_w:
				wide = BoardLayout.plan(view, form, _grid_cells, _level_number, fs, wide_parts)
			# The par chip counts too: a count line on one line has no room
			# left for it, and the wide wing must not put it away (owner
			# 2026-12-02, "Keep best count": on old level 25, now 64, the par
			# chip wins over the whole title).
			if _wide_costs_nothing(least_plan, wide) and not (chip_shown and _par_chip_away_at(wide_w)):
				parts = wide_parts
				plan = wide
				kept = true
				break
		if not kept:
			_wide_left_wing = false
			parts = _measure_parts(view, form, fs)
			plan = BoardLayout.plan(view, form, _grid_cells, _level_number, fs, parts)
	if I18n.is_rtl():
		plan = BoardLayout.mirrored(plan, view.x)
	_plan = plan
	_plan_for = view
	_apply_plan(plan, fs)
	_fit_wait_chip()
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var area: Rect2 = Rect2()
	if rects.has(&"board"):
		var board: Rect2 = rects[&"board"]
		# The plan's margin: upright it may have given way (board_margins).
		area = board.grow(float(plan.get(&"margin", BoardLayout.margin(view, form, float(plan.get(&"cell", 0.0))))))
	var need: float = 0.0
	if (plan.get(&"steps", []) as Array).has(&"page_scroll"):
		for id: Variant in rects:
			need = maxf(need, (rects[id] as Rect2).end.y)
		need += _bpx(_edge_for(form), fs)
	_page_need = ceilf(need)
	_laying_out = false
	_note_focus_order()
	if not area.is_equal_approx(_board_area):
		_board_area = area
		if notify:
			board_area_changed.emit()


## The plan's edge for `form` (BoardLayout: EDGE, EDGE_UPRIGHT upright,
## EDGE_SIDEWAYS sideways), before the font scale.
static func _edge_for(form: StringName) -> int:
	if form == UiStyle.FORM_UPRIGHT:
		return BoardLayout.EDGE_UPRIGHT
	if form == UiStyle.FORM_SIDEWAYS:
		return BoardLayout.EDGE_SIDEWAYS
	return BoardLayout.EDGE


## The count line's parts, in order (CountLine in the header).
## Whether the wide left wing's plan `wide` costs the board nothing next to
## `least` (WIDE LEFT WING): still wings, the same cell, no new step.
static func _wide_costs_nothing(least: Dictionary, wide: Dictionary) -> bool:
	if wide.is_empty() or wide.get(&"arrangement", &"") != BoardLayout.WINGS:
		return false
	if float(wide.get(&"cell", 0.0)) < float(least.get(&"cell", 0.0)) - 0.001:
		return false
	var had: Array = least.get(&"steps", []) as Array
	for step: Variant in wide.get(&"steps", []) as Array:
		if not had.has(step):
			return false
	return true


## Whether the count line laid `width` wide puts the par chip away (it
## measures the line at that width; _apply_plan() measures it again).
func _par_chip_away_at(width: float) -> bool:
	_chip_line_ok = _wing_chip_line
	_line_size(_count_parts(), width, float(HEADER_GAP))
	_chip_line_ok = false
	return par_chip_put_away()


func _count_parts() -> Array[Control]:
	return [wave_indicator, observers_readout, score_display, par_chip] as Array[Control]


## The par chip's GIVE-WAY (ParChip): with `widths` / `heights` the count
## line's other shown parts (`others`, in order), puts the chip where it
## keeps the line count those parts take alone, so the chip never adds a
## line: the longest form first (full, then "2 · best 1", then "2/1"),
## just before the stars and score (which stay last) first, then after an
## earlier part (never before the wave readout); the child order of
## CountLine follows. When no place
## keeps the line count (the other parts fill one whole line), the chip is
## put away: hidden at this size, so it adds no line (par_chip_put_away();
## the next fit with room shows it again). Appends the chip's size where it
## goes. A LINE OF ITS OWN (owner 2026-12-03), two cases only. Where the
## wave readout dropped its heading to stay on one line (a narrow wing, a
## phone at font 2.0) and no form of the chip fits on the others' lines, the
## chip takes the row that saved, in its widest form that fits the width
## (a form that fits on the others' lines always comes first: taking the
## line for the full form made old level 13's (now 47) wing at 1024x600, font 1.5,
## taller than before and it scrolled). And the left wing's chip takes one
## more line, widest form first, when _relayout() found that it costs the
## board nothing (_chip_line_ok: the same cell, no give-way step the plan
## did not take already). Otherwise the chip never adds a line.
func _fit_par_chip(others: Array[Control], widths: Array[float], heights: Array[float], max_w: float, gap: float) -> void:
	var alone: int = _line_count(widths, max_w, gap)
	var chosen_form: int = ParChip.FORM_SHORT
	var chosen_at: int = widths.size()
	var found: bool = false
	# The chip goes before the score, which stays last (its reserved room at
	# the trailing end); else as far toward the end as fits.
	var last: int = widths.size()
	if not others.is_empty() and others.back() == score_display:
		last = widths.size() - 1
	# A LINE OF ITS OWN (see above). `bare`: the wave readout dropped its
	# heading to stay on one line (WaveIndicator's NARROW form "bare").
	var bare: bool = others.has(wave_indicator) and wave_indicator.narrow_form(minf(wave_indicator.strip_size(INF).x, max_w)) == &"bare"
	for form: int in ParChip.FORMS:
		var chip_w: float = minf(ceilf(par_chip.width_for(form)), max_w)
		var at: int = last
		while at >= mini(1, widths.size()):
			var trial: Array[float] = widths.duplicate()
			trial.insert(at, chip_w)
			if _line_count(trial, max_w, gap) <= maxi(1, alone):
				chosen_form = form
				chosen_at = at
				found = true
				break
			at -= 1
		if not found and _chip_line_ok and par_chip.width_for(form) <= max_w + 0.5:
			# The wing's free line: the widest form wins.
			chosen_form = form
			chosen_at = last
			found = true
		if found:
			break
	if not found and bare:
		# No form fits on the others' lines: the row the heading saved.
		for form: int in ParChip.FORMS:
			if par_chip.width_for(form) <= max_w + 0.5:
				chosen_form = form
				chosen_at = last
				found = true
				break
	_par_chip_away = not found and par_chip.width_for(ParChip.FORM_SHORT) > 0.0
	par_chip.visible = not _par_chip_away
	if _par_chip_away:
		return
	par_chip.set_form(chosen_form)
	var want: Vector2 = par_chip.strip_size(max_w)
	if want.x <= 0.0 or want.y <= 0.0:
		return
	want.x = minf(ceilf(want.x), max_w)
	if not is_equal_approx(par_chip.custom_minimum_size.x, want.x):
		par_chip.custom_minimum_size.x = want.x
	widths.insert(chosen_at, want.x)
	heights.insert(chosen_at, want.y)
	# CountLine's child order: the chip right after the part before it.
	if par_chip.get_parent() == _count_line:
		var to: int = 0
		if chosen_at > 0 and chosen_at - 1 < others.size():
			var before: Control = others[chosen_at - 1]
			to = before.get_index() if par_chip.get_index() < before.get_index() else before.get_index() + 1
		if par_chip.get_index() != to:
			_count_line.move_child(par_chip, to)


## GIVE-WAY: true when the last fit of the count line found no place for
## the chip in the other parts' lines, so the chip is put away at this size
## (tests: test_hud_layout_smoke PAR_CHIP_AWAY).
func par_chip_put_away() -> bool:
	return _par_chip_away and revealed(&"ParChip")


## The number of lines flow_lines() makes of `widths`.
static func _line_count(widths: Array[float], max_w: float, gap: float) -> int:
	if widths.is_empty():
		return 0
	var lines: Array[int] = flow_lines(widths, max_w, gap)
	return lines[lines.size() - 1] + 1


## BoardLayout's px rule (its _px()): `base` scaled by the font scale,
## at least 8.
static func _bpx(base: int, font_scale: float) -> float:
	return float(maxi(8, roundi(float(base) * clampf(font_scale, 0.8, 2.0))))


## LAYOUT: the parts' natural sizes for BoardLayout.plan() (see its INPUT).
func _measure_parts(view: Vector2, form: StringName, fs: float) -> Dictionary:
	var upright: bool = form == UiStyle.FORM_UPRIGHT
	var edge: float = _bpx(_edge_for(form), fs)
	var inner: float = maxf(1.0, view.x - 2.0 * edge)
	var parts: Dictionary = {}
	# NO PULSE (BoardLayout): Pulse and the parts that make room for it are
	# given only while the level shows it (HudReveal's PulseButton, a data
	# row: a level with a countdown).
	var pulse_shown: bool = pulse_button.visible
	if pulse_shown:
		parts[&"pulse"] = pulse_button.get_combined_minimum_size()
	if language_picker.visible:
		parts[&"corners"] = language_picker.get_combined_minimum_size()
	parts[&"level_line"] = _level_line_size()
	_share_count_baseline()
	score_display.gain_under = false
	entropy_gauge.slim_height = 0.0
	if upright and score_display.visible:
		# RESCUE gain_under: the count line with the gain under the score,
		# measured first, so the plain count line (its par chip form and its
		# parts' strip widths) is what the last measure leaves.
		score_display.gain_under = true
		parts[&"count_line_gain_under"] = _line_size(_count_parts(), inner, float(HEADER_GAP))
		score_display.gain_under = false
	parts[&"count_line"] = _line_size(_count_parts(), inner, float(HEADER_GAP))
	parts[&"combo_line"] = _line_size([combo_goals] as Array[Control], inner, float(HEADER_GAP))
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
		if pulse_shown:
			# The Pulse face's time keeps 12 px at every font scale (PulseFace).
			parts[&"pulse_least"] = pulse_button.get_combined_minimum_size()
		if operator_tray.visible:
			if pulse_shown:
				# RESCUE tray_beside_pulse: the tray in the room beside Pulse,
				# its tiles down to TRAY_TILE_BESIDE; then the plain tray.
				operator_tray.width_limit = _tray_beside_limit(inner, fs)
				operator_tray.tile_floor = _bpx(BoardLayout.TRAY_TILE_BESIDE, fs)
				parts[&"tray_beside"] = operator_tray.get_combined_minimum_size()
			operator_tray.tile_floor = 0.0
			operator_tray.width_limit = inner
			parts[&"tray"] = operator_tray.get_combined_minimum_size()
	else:
		operator_tray.tile_floor = 0.0
		operator_tray.width_limit = 0.0
		_measure_wings(parts, fs, form)
		# Stacked last, so the parts keep their stacked strip widths until
		# _apply_plan() takes the wings. The row as stacked shows it: the
		# tray first on one line, then the rewind control and the buttons
		# (the tray may be in the left wing now).
		# Stacked always stands EDGE from the sides, also in the sideways
		# form (whose wings stand EDGE_SIDEWAYS; BoardLayout._stacked()).
		inner = maxf(1.0, view.x - 2.0 * _bpx(BoardLayout.EDGE, fs))
		var row: Array[Control] = [operator_tray, rewind_control, hint_button, tutorial_button, restart_button, mistakes_button]
		var sizes: Dictionary = {operator_tray: operator_tray.grid_size(GameTypes.OP_TYPE_COUNT, false)}
		# The room the row has: beside Pulse, or (NO PULSE) the whole width.
		var room: float = inner
		if pulse_shown:
			room = maxf(1.0, inner - _bpx(BoardLayout.ROW_PULSE_GAP, fs) - _bpx(BoardLayout.PULSE_MAX_W, fs))
		parts[&"row"] = _line_size(row, room, float(ROW_GAP), float(SEPARATION), sizes)
		# The tray alone wider than the room beside Pulse on a phone held
		# sideways: the row on its own line (BoardLayout's row_alone, the
		# sideways form only; never without Pulse, the row has the width).
		if pulse_shown and form == UiStyle.FORM_SIDEWAYS and operator_tray.visible and (sizes[operator_tray] as Vector2).x > room + 0.5:
			parts[&"row_alone"] = _line_size(row, inner, float(ROW_GAP), float(SEPARATION), sizes)
		parts[&"count_line"] = _line_size(_count_parts(), inner, float(HEADER_GAP))
		parts[&"combo_line"] = _line_size([combo_goals] as Array[Control], inner, float(HEADER_GAP))
	if _key_line_wanted:
		parts[&"key_line"] = _key_line_size(inner)
	return parts


## RESCUE tray_beside_pulse: the width four tall tiles may take beside
## Pulse, the inner width less BoardLayout.TRAY_PULSE_GAP and Pulse's least
## width (PULSE_MIN_W, or its face's least).
func _tray_beside_limit(inner: float, fs: float) -> float:
	var pulse_min: float = maxf(_bpx(BoardLayout.PULSE_MIN_W, fs), pulse_button.get_combined_minimum_size().x)
	return maxf(1.0, inner - _bpx(BoardLayout.TRAY_PULSE_GAP, fs) - pulse_min)


## The level line's natural size: its whole text on one line.
func _level_line_size() -> Vector2:
	var font: Font = _level_label.get_theme_font(&"font")
	var px: int = _level_label.get_theme_font_size(&"font_size")
	var style: StyleBox = _level_label.get_theme_stylebox(&"normal")
	var pad: Vector2 = style.get_minimum_size() if style != null else Vector2.ZERO
	var width: float = font.get_string_size(I18n.t(LEVEL_PREFIX_FULL) % [_level_number, _level_name] if _level_number > 0 else _level_label.text,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	# The label's own minimum counts only while it is on one line (on two
	# lines it is the wrapped height, not the line's).
	var own: float = _level_label.get_combined_minimum_size().y if _level_label.autowrap_mode == TextServer.AUTOWRAP_OFF else 0.0
	return Vector2(ceilf(width + pad.x + 2.0), ceilf(maxf(font.get_height(px) + pad.y, own)))


## The level line's width on one line, in its full form ("Level 7: ...") or
## its short one ("Lv 7: ..."), with the label's padding.
func _level_title_width(short: bool) -> float:
	if _level_number <= 0:
		return _level_line_size().x
	var font: Font = _level_label.get_theme_font(&"font")
	var px: int = _level_label.get_theme_font_size(&"font_size")
	var style: StyleBox = _level_label.get_theme_stylebox(&"normal")
	var pad: float = style.get_minimum_size().x if style != null else 0.0
	var text: String = I18n.t(LEVEL_PREFIX_FULL) % [_level_number, _level_name]
	if short:
		text = I18n.t(LEVEL_PREFIX_SHORT) % [_level_number, _level_name]
	return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + pad + 2.0)


## The level line's height on two lines (WINGS, landscape).
func _level_two_lines_height() -> float:
	var font: Font = _level_label.get_theme_font(&"font")
	var px: int = _level_label.get_theme_font_size(&"font_size")
	var style: StyleBox = _level_label.get_theme_stylebox(&"normal")
	var pad: float = style.get_minimum_size().y if style != null else 0.0
	return ceilf(font.get_height(px) * 2.0 + float(_level_label.get_theme_constant(&"line_spacing")) + pad)


## How many lines `text` takes in the level label at `width` (word wrap, as
## the label wraps it on two lines).
func _level_title_lines(text: String, width: float) -> int:
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.add_string(text, _level_label.get_theme_font(&"font"), _level_label.get_theme_font_size(&"font_size"))
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.width = maxf(1.0, width)
	return paragraph.get_line_count()


## The level label on one line (cut with "..." when too long) or wrapped on
## at most two (the landscape wings, when the plan gave it the height).
func _set_level_lines(lines: int) -> void:
	var wrap: TextServer.AutowrapMode = TextServer.AUTOWRAP_WORD_SMART if lines > 1 else TextServer.AUTOWRAP_OFF
	if _level_label.autowrap_mode == wrap:
		return
	_level_label.autowrap_mode = wrap
	_level_label.max_lines_visible = 2 if lines > 1 else -1
	_fit_level_title()


## ONE BASELINE on the count line: the wave readout, the Observers readout
## and the par chip draw their text on the score's baseline
## (src/ui/row_baseline.gd), in every form and whether or not the score is
## shown on this level.
func _share_count_baseline() -> void:
	var baseline: float = score_display.text_baseline()
	wave_indicator.row_baseline = baseline
	observers_readout.row_baseline = baseline
	par_chip.row_baseline = baseline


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
	width = minf(width, inner)
	# A line that wraps can wrap otherwise at its own narrower width (a
	# keycap moving to the other line changes its height): measured again.
	if width < inner:
		key_line.size = Vector2(width, key_line.size.y)
		height = maxf(height, ceilf(float(key_line.get_content_height())))
	return Vector2(width, height)


## A wrapping line of `controls` (the shown ones) at most `max_w` wide,
## `gap` apart: its natural size (the widest of its lines, the lines'
## heights and `v_gap` between them, the flow's v_separation). A part with a strip size (the score, the
## Observers readout, the combos) is given that width. A
## part in `sizes` (Control -> Vector2) is measured at that size instead.
func _line_size(controls: Array[Control], max_w: float, gap: float, v_gap: float = 4.0, sizes: Dictionary = {}) -> Vector2:
	var widths: Array[float] = []
	var heights: Array[float] = []
	var chip: bool = false
	var measured: Array[Control] = []
	for part: Control in controls:
		if part != null and part == par_chip:
			# Placed last, in the room the others leave (_fit_par_chip(),
			# which shows or puts it away; so the reveal decides here, not
			# its visibility).
			chip = revealed(&"ParChip")
			continue
		if part == null or not part.visible:
			continue
		if sizes.has(part):
			# A size given for the arrangement measured (the tray's lines).
			var given: Vector2 = sizes[part]
			if given.x > 0.0 and given.y > 0.0:
				widths.append(ceilf(minf(given.x, max_w)))
				heights.append(ceilf(given.y))
				measured.append(part)
			continue
		var want: Vector2 = Vector2.ZERO
		if part.has_method(&"strip_size"):
			want = part.call(&"strip_size", max_w)
		else:
			want = part.get_combined_minimum_size()
		if want.x <= 0.0 or want.y <= 0.0:
			continue
		want.x = minf(ceilf(want.x), max_w)
		if part.has_method(&"strip_size"):
			if not is_equal_approx(part.custom_minimum_size.x, want.x):
				part.custom_minimum_size.x = want.x
		var least: Vector2 = part.get_combined_minimum_size()
		widths.append(ceilf(maxf(want.x, least.x)))
		# A strip size is the part's own height at that width. Its cached
		# combined minimum size lags a frame behind a new width (a wave
		# readout just widened from 0 still reports its wrapped height), so
		# it is not taken here: a stale height flipped the board into a
		# page scroll while that page was being built.
		heights.append(want.y if part.has_method(&"strip_size") else maxf(want.y, least.y))
		measured.append(part)
	if chip:
		_fit_par_chip(measured, widths, heights, max_w, gap)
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
	var wings: bool = StringName(plan.get(&"arrangement", &"")) == BoardLayout.WINGS
	_arrange(wings)
	if wings:
		_apply_wings(plan, fs)
		return
	combo_goals.icons_only = false
	_setup_wing_scroll({})
	_apply_rescue(steps, fs)
	_put(menu_button, rects.get(&"levels"))
	_put(settings_button, rects.get(&"settings"))
	if rects.has(&"flag"):
		_put(language_picker, rects[&"flag"])
	_set_level_lines(1)
	_put(_level_label, rects.get(&"level_line"))
	_level_label.visible = rects.has(&"level_line")
	_count_line.visible = rects.has(&"count_line")
	_put(_count_line, rects.get(&"count_line"))
	if rects.has(&"count_line"):
		_count_line_x = floorf((rects[&"count_line"] as Rect2).position.x)
		_count_line_shift = 0.0
	# THE SCORE'S ROOM: the line's place bounds its move, so it is sorted
	# (and balanced) again where it now stands.
	_count_line.queue_sort()
	_combo_line.visible = rects.has(&"combo_line")
	_put(_combo_line, rects.get(&"combo_line"))
	_status_label.max_lines_visible = 1 if steps.has(&"help_one_line") else 2
	_put(_status_label, rects.get(&"help"))
	_fit_help_text()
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


## RESCUE (BoardLayout's header): the forms the upright rescue steps of
## the plan ask for. gain_under measures the count line again with the gain
## under the score (its parts' strip widths and the par chip's form and
## place follow, as the wings measure theirs again); tray_beside_pulse
## gives the tray the room beside Pulse and its lower tile floor;
## gauge_thin makes the gauge slim. Without the steps every part is in its
## plain form (_measure_parts() left them so).
func _apply_rescue(steps: Array, fs: float) -> void:
	var view: Vector2 = _view_size()
	var inner: float = maxf(1.0, view.x - 2.0 * _bpx(BoardLayout.EDGE_UPRIGHT, fs))
	if steps.has(&"gain_under"):
		score_display.gain_under = true
		_line_size(_count_parts(), inner, float(HEADER_GAP))
	if steps.has(&"tray_beside_pulse"):
		operator_tray.width_limit = _tray_beside_limit(inner, fs)
		operator_tray.tile_floor = _bpx(BoardLayout.TRAY_TILE_BESIDE, fs)
	entropy_gauge.slim_height = _bpx(BoardLayout.GAUGE_SLIM_H, fs) if steps.has(&"gauge_thin") else 0.0


## WINGS: the parts' natural sizes in the wings, into `parts` (see
## BoardLayout's INPUT): the left wing's items top to bottom (Levels, the
## level line, the count line, the combo goals, the gauge, the help
## sentence, the tray two tiles a line), each wing's width, the right
## wing's button row (Hint, Tutorial, Restart, Notes, then the rewind
## control) and Pulse (only while it shows: NO PULSE in BoardLayout).
func _measure_wings(parts: Dictionary, fs: float, form: StringName) -> void:
	var round_px: float = BoardLayout.round_size(fs)
	var tray_shown: bool = operator_tray.visible
	var tray: Vector2 = operator_tray.grid_size(2, false) if tray_shown else Vector2.ZERO
	var tray_44: Vector2 = operator_tray.grid_size(2, true) if tray_shown else Vector2.ZERO
	# The score row cannot wrap: the wing is at least as wide as its widest
	# form (the widest score and gain this level shows), so a gain never
	# pushes the count line past the wing.
	var score_w: float = score_display.stable_width() if score_display.visible else 0.0
	var left_least: float = maxf(maxf(round_px, score_w), maxf(tray.x, tray_44.x))
	var left_w: float = BoardLayout.wing_width(fs, left_least)
	if _wide_left_wing:
		# A desktop or tablet has the room: the whole of what the board
		# leaves free (_wide_left_room), or only the title and the wave
		# readout on one line each (BoardLayout.left_wing_width(), up to
		# WING_W_WIDE_MAX). Only taken when it costs the board nothing (WIDE
		# LEFT WING, _relayout()).
		var wave_w: float = wave_indicator.strip_size(INF).x if wave_indicator.visible else 0.0
		var wanted: float = INF if _wide_left_whole else maxf(_level_line_size().x, wave_w)
		left_w = maxf(left_w, minf(BoardLayout.left_wing_width(fs, left_least, wanted), floorf(_wide_left_room)))
	var flag: Vector2 = parts.get(&"corners", Vector2.ZERO)
	var corner_w: float = round_px + (flag.x + _bpx(BoardLayout.GAP_TIGHT, fs) if flag.x > 0.0 else 0.0)
	var rewind_w: float = rewind_control.get_combined_minimum_size().x if rewind_control.visible else 0.0
	var right_least: float = maxf(corner_w, rewind_w)
	if pulse_button.visible:
		right_least = maxf(right_least, _bpx(BoardLayout.PULSE_MIN_W, fs))
	var right_w: float = BoardLayout.wing_width(fs, right_least)
	var items: Array = []
	items.append([&"levels", Vector2(round_px, round_px)])
	# The level line: one line; in landscape a title that would be cut even
	# in its short form takes two lines while the wing has the height (its
	# one-line size is the tight one, BoardLayout's level_one_line). The
	# sideways phone keeps one line.
	var title: Vector2 = _level_line_size()
	if form == UiStyle.FORM_LANDSCAPE and _level_title_width(true) > left_w + 0.5:
		items.append([&"level_line", Vector2(left_w, _level_two_lines_height()), Vector2(left_w, title.y)])
	else:
		items.append([&"level_line", Vector2(left_w, title.y)])
	_chip_line_ok = _wing_chip_line
	items.append([&"count_line", _line_size(_count_parts(), left_w, float(HEADER_GAP))])
	_chip_line_ok = false
	# The combo goals' icons form (combo_icons): the marks only, one line.
	var was_icons: bool = combo_goals.icons_only
	combo_goals.icons_only = false
	var combo: Vector2 = _line_size([combo_goals] as Array[Control], left_w, float(HEADER_GAP))
	combo_goals.icons_only = true
	var combo_icons: Vector2 = _line_size([combo_goals] as Array[Control], left_w, float(HEADER_GAP))
	combo_goals.icons_only = was_icons
	items.append([&"combo_line", combo, combo_icons if combo_icons != Vector2.ZERO else combo])
	if entropy_gauge.visible:
		items.append([&"gauge", Vector2(left_w, _bpx(BoardLayout.GAUGE_H, fs))])
	var line: float = _status_line_height()
	items.append([&"help", Vector2(left_w, line * 2.0), Vector2(left_w, line)])
	if tray_shown:
		items.append([&"tray", tray, tray_44])
	parts[&"wing_left_items"] = items
	parts[&"wing_left"] = Vector2(left_w, 1.0)
	parts[&"wing_right"] = Vector2(right_w, 1.0)
	var row: Array[Control] = [hint_button, tutorial_button, restart_button, mistakes_button, rewind_control]
	parts[&"wing_row"] = _line_size(row, right_w, float(ROW_GAP), float(SEPARATION))
	if pulse_button.visible:
		parts[&"wing_pulse"] = Vector2(right_w, maxf(_bpx(BoardLayout.TRAY_TILE, fs), pulse_button.get_combined_minimum_size().y))


## WINGS: puts every part in its rect of the plan's wing_parts. The count and
## combo lines are measured again at the wing's width first (their parts keep
## the stacked strip widths from _measure_parts()). The key line has no place
## in the wings.
func _apply_wings(plan: Dictionary, fs: float) -> void:
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var parts: Dictionary = plan.get(&"wing_parts", {}) as Dictionary
	var steps: Array = plan.get(&"steps", []) as Array
	var left: Rect2 = rects.get(&"wing_left", Rect2())
	combo_goals.icons_only = steps.has(&"combo_icons")
	_chip_line_ok = _wing_chip_line
	_line_size(_count_parts(), left.size.x, float(HEADER_GAP))
	_chip_line_ok = false
	_line_size([combo_goals] as Array[Control], left.size.x, float(HEADER_GAP))
	_put(menu_button, parts.get(&"levels"))
	_put(settings_button, parts.get(&"settings"))
	if parts.has(&"flag"):
		_put(language_picker, parts[&"flag"])
	_level_label.visible = parts.has(&"level_line")
	var level_rect: Rect2 = parts.get(&"level_line", Rect2())
	_set_level_lines(2 if level_rect.size.y > _level_line_size().y + 1.0 else 1)
	_put(_level_label, parts.get(&"level_line"))
	_fit_level_title()
	_count_line.visible = parts.has(&"count_line")
	_put(_count_line, parts.get(&"count_line"))
	if parts.has(&"count_line"):
		_count_line_x = floorf((parts[&"count_line"] as Rect2).position.x)
		_count_line_shift = 0.0
	_combo_line.visible = parts.has(&"combo_line")
	_put(_combo_line, parts.get(&"combo_line"))
	_status_label.max_lines_visible = 1 if steps.has(&"help_one_line") else 2
	_put(_status_label, parts.get(&"help"))
	_fit_help_text()
	if parts.has(&"gauge"):
		_put(entropy_gauge, parts[&"gauge"])
	operator_tray.compact = steps.has(&"tray_44")
	_put(operator_tray, parts.get(&"tray"))
	_put(_button_row, parts.get(&"row"))
	_fit_pulse(parts.get(&"pulse"), fs)
	key_line.visible = false
	_setup_wing_scroll(plan)


# ----------------------------------------------------------------------------
# WING SCROLL (see WINGS in the header)
# ----------------------------------------------------------------------------

## The parts of the wing `id` (&"wing_left" or &"wing_right"; the ids keep
## their wing in right to left, only the rects move).
func _wing_controls(id: StringName) -> Array[Control]:
	if id == &"wing_left":
		return [menu_button, _level_label, _count_line, _combo_line, entropy_gauge, _status_label, operator_tray]
	return [settings_button, language_picker, _button_row, pulse_button]


## The wing's scroll offset (0 when it does not scroll; for tests).
func wing_scroll_offset(id: StringName) -> float:
	return float((_wing_scroll.get(id, {}) as Dictionary).get("offset", 0.0))


## The wings that scroll: id -> {rect, page, offset, parts, base}.
func wing_scrolls() -> Dictionary:
	return _wing_scroll


## Takes the plan's wing pages (none: no wing scrolls). A wing that still
## scrolls keeps its offset, held inside its new range.
func _setup_wing_scroll(plan: Dictionary) -> void:
	var pages: Dictionary = plan.get(&"wing_pages", {}) as Dictionary
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var old: Dictionary = _wing_scroll
	_wing_scroll = {}
	for id: StringName in [&"wing_left", &"wing_right"]:
		var bar: Control = _wing_bars.get(id) as Control
		if not pages.has(id) or not rects.has(id):
			if bar != null:
				bar.visible = false
			continue
		var parts: Array[Control] = []
		var base: Array[float] = []
		for part: Control in _wing_controls(id):
			if part != null and part.visible and part.get_parent() == self:
				parts.append(part)
				base.append(part.position.y)
		var rect: Rect2 = rects[id]
		var entry: Dictionary = {"rect": rect, "page": float(pages[id]), "offset": 0.0, "parts": parts, "base": base}
		if old.has(id):
			entry["offset"] = float((old[id] as Dictionary).get("offset", 0.0))
		_wing_scroll[id] = entry
		if bar == null:
			bar = Control.new()
			bar.name = "WingScrollLeft" if id == &"wing_left" else "WingScrollRight"
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.focus_mode = Control.FOCUS_NONE
			bar.draw.connect(_draw_wing_bar.bind(bar, id))
			add_child(bar)
			_wing_bars[id] = bar
		var inner_right: bool = rect.get_center().x < size.x * 0.5
		var x: float = rect.end.x + WING_BAR_GAP if inner_right else rect.position.x - WING_BAR_GAP - WING_BAR_W
		bar.position = Vector2(x, rect.position.y)
		bar.size = Vector2(WING_BAR_W, rect.size.y)
		bar.visible = true
		_scroll_wing(id, 0.0)


## Moves the wing `id` by `delta` points (down the content when positive),
## held between 0 and its page less its height.
func _scroll_wing(id: StringName, delta: float) -> void:
	if not _wing_scroll.has(id):
		return
	var entry: Dictionary = _wing_scroll[id]
	var rect: Rect2 = entry["rect"]
	var most: float = maxf(0.0, float(entry["page"]) - rect.size.y)
	var offset: float = clampf(float(entry["offset"]) + delta, 0.0, most)
	entry["offset"] = offset
	var parts: Array[Control] = entry["parts"]
	var base: Array[float] = entry["base"]
	for i: int in parts.size():
		if is_instance_valid(parts[i]):
			parts[i].position.y = base[i] - roundf(offset)
	var bar: Control = _wing_bars.get(id) as Control
	if bar != null:
		bar.queue_redraw()


## The wing a point (HUD coordinates) is over, or &"".
func _wing_at(point: Vector2) -> StringName:
	for id: StringName in _wing_scroll:
		var rect: Rect2 = (_wing_scroll[id] as Dictionary)["rect"]
		if rect.has_point(point):
			return id
	return &""


## A wheel or a touch drag over a wing that scrolls moves it (see WINGS).
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		_wing_touches.erase((event as InputEventScreenTouch).index)
		return
	if _wing_scroll.is_empty() or not is_visible_in_tree():
		return
	var to_local: Transform2D = get_global_transform_with_canvas().affine_inverse()
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if not button.pressed or (button.button_index != MOUSE_BUTTON_WHEEL_UP and button.button_index != MOUSE_BUTTON_WHEEL_DOWN):
			return
		var id: StringName = _wing_at(to_local * button.position)
		if id == &"":
			return
		var step: float = _bpx(WING_WHEEL_STEP, ThemePalette.font_scale()) * maxf(1.0, button.factor)
		_scroll_wing(id, step if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		var id: StringName = _wing_at(to_local * touch.position)
		if id != &"":
			_wing_touches[touch.index] = {"id": id, "travel": 0.0, "scrolling": false}
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		var track: Dictionary = _wing_touches.get(drag.index, {}) as Dictionary
		if track.is_empty():
			var at: StringName = _wing_at(to_local * drag.position)
			if at == &"":
				return
			track = {"id": at, "travel": 0.0, "scrolling": false}
			_wing_touches[drag.index] = track
		var id: StringName = track["id"]
		if not _wing_scroll.has(id):
			return
		var dy: float = (to_local.basis_xform(drag.relative)).y
		if not bool(track["scrolling"]):
			track["travel"] = float(track["travel"]) + absf(dy)
			if float(track["travel"]) < WING_DRAG_DEADZONE:
				return
			track["scrolling"] = true
			_cancel_wing_presses(id)
		_scroll_wing(id, -dy)


## A finger that scrolls a wing is not a press: every button of the wing
## that is held down under it lets go without firing (`pressed` is not
## emitted on the release; a Rewind hold is dropped). Toggling `disabled`
## is the one BaseButton call that forgets a press attempt for any focus
## mode.
func _cancel_wing_presses(id: StringName) -> void:
	var entry: Dictionary = _wing_scroll.get(id, {}) as Dictionary
	for part: Control in (entry.get("parts", []) as Array[Control]):
		if not is_instance_valid(part):
			continue
		if part.has_method("cancel_press"):
			part.call("cancel_press")
		var stack: Array[Node] = [part]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children())
			var button: BaseButton = node as BaseButton
			if button == null or button.disabled:
				continue
			var drawn: int = button.get_draw_mode()
			if drawn == BaseButton.DRAW_PRESSED or drawn == BaseButton.DRAW_HOVER_PRESSED:
				button.disabled = true
				button.disabled = false


## A scroll in progress on a wing (a touch past the deadzone; tests).
func wing_drag_scrolling() -> bool:
	for track: Dictionary in _wing_touches.values():
		if bool(track["scrolling"]):
			return true
	return false


## A part of a scrolling wing that takes the focus is scrolled into view.
func _on_focus_changed(control: Control) -> void:
	if control == null or _wing_scroll.is_empty():
		return
	for id: StringName in _wing_scroll:
		var entry: Dictionary = _wing_scroll[id]
		for part: Control in (entry["parts"] as Array[Control]):
			if not is_instance_valid(part) or (part != control and not part.is_ancestor_of(control)):
				continue
			var rect: Rect2 = entry["rect"]
			var top: float = control.global_position.y - global_position.y
			var bottom: float = top + control.size.y
			if top < rect.position.y:
				_scroll_wing(id, top - rect.position.y)
			elif bottom > rect.end.y:
				_scroll_wing(id, bottom - rect.end.y)
			return


## The wing's thin bar: a faint track and the part on screen.
func _draw_wing_bar(bar: Control, id: StringName) -> void:
	if not _wing_scroll.has(id):
		return
	var entry: Dictionary = _wing_scroll[id]
	var height: float = bar.size.y
	var page: float = maxf(height, float(entry["page"]))
	var track: Color = UiStyle.color(&"stage.muted")
	track.a *= 0.3
	bar.draw_rect(Rect2(Vector2.ZERO, bar.size), track)
	var thumb_h: float = maxf(_bpx(WING_BAR_W * 4, 1.0), height * height / page)
	var most: float = maxf(1.0, page - height)
	var y: float = (height - thumb_h) * clampf(float(entry["offset"]) / most, 0.0, 1.0)
	bar.draw_rect(Rect2(0.0, y, bar.size.x, thumb_h), UiStyle.color(&"stage.muted"))


## WINGS: moves the parts between the arrangements (landscape only; the
## upright HUD never takes wings). In the wings the tray is the HUD's own
## child, two tiles a line, just before the control row (so Tab still goes
## tray -> buttons) and the rewind control ends the row; stacked, the tray
## is back at the row's start on one line with the rewind control after it.
## The header lines are centred stacked and lead in the wings (HEADER
## TEXT, _align_header()). A tile
## that had the keyboard focus keeps it, and focus_order_changed tells the
## board its Tab links are stale. Never called while a press of a tray tile
## or the rewind control is down (_relayout() waits).
func _arrange(wings: bool) -> void:
	if _portrait or wings == _wings or operator_tray == null:
		return
	_wings = wings
	var focus: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had_focus: bool = focus != null and operator_tray.is_ancestor_of(focus)
	if wings:
		operator_tray.columns = 2
		operator_tray.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		operator_tray.reparent(self, false)
		move_child(operator_tray, _button_row.get_index())
		_button_row.move_child(rewind_control, -1)
	else:
		operator_tray.columns = GameTypes.OP_TYPE_COUNT
		operator_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		operator_tray.compact = false
		operator_tray.reparent(_button_row, false)
		_button_row.move_child(operator_tray, 0)
		_button_row.move_child(rewind_control, 1)
	_button_row.alignment = FlowContainer.ALIGNMENT_END if wings else FlowContainer.ALIGNMENT_CENTER
	_align_header()
	if had_focus and focus.is_inside_tree():
		focus.grab_focus.call_deferred()
	focus_order_changed.emit.call_deferred()


## HEADER TEXT: the level title, the help sentence and the count and combo
## lines are centred in the stacked arrangement and lead in the wings.
func _align_header() -> void:
	var text: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if _wings else HORIZONTAL_ALIGNMENT_CENTER
	var flow: FlowContainer.AlignmentMode = FlowContainer.ALIGNMENT_BEGIN if _wings else FlowContainer.ALIGNMENT_CENTER
	for label: Label in [_level_label, _status_label]:
		if label != null:
			label.horizontal_alignment = text
	for line: HFlowContainer in [_count_line, _combo_line]:
		if line != null:
			line.alignment = flow


## HEADER TEXT, THE SCORE'S ROOM (pure): how far a centred one-line count
## line moves toward its trailing side: half the score's trailing `room`,
## at most `outer_free`, the distance from the line's trailing end to the
## view's edge; never backwards.
static func ink_shift(room: float, outer_free: float) -> float:
	return floorf(clampf(room * 0.5, 0.0, maxf(0.0, outer_free)))


## HEADER TEXT, THE SCORE'S ROOM: after the count line sorted its parts,
## stands the line ink_shift() from its plan rect when it is centred and on
## one line (see the header), and on the plan rect otherwise. It starts
## from the planned place (_count_line_x) every time, so nothing adds up.
func _balance_count_line() -> void:
	if _count_line == null or is_nan(_count_line_x):
		return
	_count_line_shift = _count_line_ink_shift()
	_count_line.position.x = _count_line_x + _count_line_shift


## How far the count line stands from its plan rect now, in px (negative:
## toward the left, right to left); 0 when it is on it.
func count_line_shift() -> float:
	return _count_line_shift


## The signed shift _balance_count_line() gives the line as its parts lie now.
func _count_line_ink_shift() -> float:
	if score_display == null or not score_display.visible:
		return 0.0
	if _count_line.alignment != FlowContainer.ALIGNMENT_CENTER:
		return 0.0
	var room: float = score_display.trailing_room(score_display.size.x)
	if room <= 0.0:
		return 0.0
	var first: float = INF
	var last: float = -INF
	for child: Node in _count_line.get_children():
		var part: Control = child as Control
		if part == null or not part.visible or part.top_level:
			continue
		if part.position.y >= score_display.position.y + score_display.size.y or part.position.y + part.size.y <= score_display.position.y:
			# A part on another line: a wrapped count line stays as it is.
			return 0.0
		first = minf(first, part.position.x)
		last = maxf(last, part.position.x + part.size.x)
	var rtl: bool = _count_line.is_layout_rtl()
	var edge: float = _bpx(BoardLayout.EDGE_UPRIGHT if _plan_form() == UiStyle.FORM_UPRIGHT else BoardLayout.EDGE, ThemePalette.font_scale())
	var outer_free: float = _count_line_x + first - edge if rtl else _view_size().x - edge - (_count_line_x + last)
	var shift: float = ink_shift(room, outer_free)
	return -shift if rtl else shift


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


## True while the tray must stay where it is (a press of one of its tiles is
## down, WINGS in the header); notes that it is to be placed again.
func _keep_tray_put() -> bool:
	if not _tray_press_down:
		return false
	_tray_move_waiting = true
	return true


func _on_tray_button_down() -> void:
	_tray_press_down = true


## A tile's press is over (released, inside or not): a layout that waited
## runs again, deferred, after the tile has emitted its press.
func _on_tray_button_up() -> void:
	_drop_tray_press()


## The tray's press is over or lost (button_up, a tile's focus_exited or
## visibility_changed, the window or application losing focus): the wait of
## _keep_tray_put() ends and a layout that waited runs again, deferred.
func _drop_tray_press() -> void:
	if not _tray_press_down and not _tray_move_waiting:
		return
	_tray_press_down = false
	if not _tray_move_waiting:
		return
	_tray_move_waiting = false
	if is_inside_tree():
		_layout_panel.call_deferred()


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
	for index: int in forms.size():
		HudIcons.set_icon(pulse_button, forms[index][0])
		HudIcons.set_word(pulse_button, forms[index][1])
		# Read the size from its parts, not get_combined_minimum_size(): its
		# cache is renewed only on the next layout pass.
		var least: Vector2 = pulse_button.custom_minimum_size.max(pulse_button.get_minimum_size()) if pulse_button.is_inside_tree() else pulse_button.get_combined_minimum_size()
		var width: float = least.x
		widest = maxf(widest, width)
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
	# Pulse's variation first: its width (HudIcons.fit_width()) follows the
	# variation's font.
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE_COMPACT if compact else UiStyle.BUTTON_PULSE
	_refresh_key_line()


func _emit_pressed(signal_name: StringName) -> void:
	emit_signal(signal_name)


func _on_operator_chosen(op_type: int) -> void:
	operator_chosen.emit(op_type)
