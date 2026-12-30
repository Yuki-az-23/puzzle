extends Control
## The game screen's HUD (scene: hud.tscn). There is no side panel (spec
## 15.34, design docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md
## Part B, and the phone audit docs/superpowers/specs/2026-12-22-mobile-audit-design.md
## section E): every part is placed in its rect of BoardLayout.plan() (LAYOUT
## below) round the board:
##   corners        MenuButton ("Levels", the levels icon; it goes to level
##                  select) top left; the language flag (LanguagePicker)
##                  and SettingsButton top right
##   LevelLabel     the level's name, always whole, never "...": "Level 18:
##                  Fragment, Gather, Resolve" in the header's type; where it
##                  does not fit so, a smaller type, a second line or
##                  "Lv 18: ...", whichever reads largest (title_fit()). The
##                  accessible name is always the full title and the world;
##                  the tooltip the full title and the world
##   CountLine      (an HFlowContainer) in this order: the wave readout
##                  (WaveIndicator, "NEXT WAVE 4 of 5" and one pip per
##                  wave, spec 15.14), the Observers readout ("◎ 1/2",
##                  ObserversReadout, OBSERVERS below), the par chip ("Used
##                  2 · best 1", ParChip, src/ui/par_chip.gd, spec 15.38;
##                  display only, the board sets its counts with
##                  par_chip.set_par()), and last the three stars with their
##                  targets under them and the score with its last gain
##                  (ScoreDisplay; owner 2026-12-02: its reserved room is at
##                  the line's trailing end, not a gap in the middle).
##                  THE PIECE COUNT stands where the line stays shortest,
##                  "2 · best 1" where only that saves a line, then in a
##                  smaller type (_count_fit(), count_place());
##                  it always shows, with its word, whatever room there is.
##                  Side by side they write on one line
##                  (_share_count_baseline(), src/ui/row_baseline.gd)
##   ComboLine      (an HFlowContainer) the combo row: the needed combos by
##                  name (ComboGoals, "Needs: Full Spectrum ○"). The wave per
##                  source is not drawn: the Emitters' plates show the
##                  counts and the WaveIndicator speaks the wave (spec 15.34)
##   Status         the help sentence (help_label()), THE HELP SENTENCE below
##   EntropyGauge   the thin gauge under the board, hidden on levels without
##                  entropy
##   OperatorTray   the operator tiles in one row (named "Pieces" for
##                  screen readers; on the web src/ui/aria_support.gd puts
##                  "Operators: " before the first tile's description)
##   the button row (an HFlowContainer, "ControlRow" in landscape,
##                  "ButtonRow" upright): the rewind buttons (RewindControl,
##                  spec 15.19), Hint, Tutorial, Restart and the Notes toggle
##                  (MistakesButton, the notes icon,
##                  named "Notes: shown" / "Notes: hidden", its tooltip
##                  "Hide notes" / "Show notes" over what it does; only
##                  while the board marks the mistakes of the last attempt,
##                  spec 15.11, set_mistakes_available(); it emits
##                  mistakes_toggled)
##   PulseButton    the one filled pill: in landscape at the control row's
##                  end, upright in the bottom trailing corner, in the wings
##                  across the trailing wing's bottom. It carries the
##                  wave countdown (PULSE FACE). Only on a level with a
##                  countdown (HudReveal's PulseButton, a data row; first
##                  world design Part H: the Observer is the pulse control).
##                  NO PULSE: without it _measure_parts() gives the plan no
##                  &"pulse" and the controls no Pulse size (BoardLayout
##                  NO PULSE)
##   KeyLine        the keys of the shown controls (KEY LINE)
##   ReadoutsPane   (hidden while the plan has no pane) THE READOUTS SCROLL
##                  below
## The board's WavePacer drives WaveIndicator and the Pulse face (pulse_face).
## There is no separate turn counter: a turn is a wave.
##
## THE FIRST RULE (phone audit E1): what is pressed is always whole on the
## screen and never scrolls: Levels, the flag, Settings, the tiles, Hint,
## Tutorial, Restart, Notes, Rewind, To wave 1 and Pulse, in every form, at
## every font scale (tests/ui/test_controls_in_reach.gd opens all 64 levels).
##
## LAYOUT (spec 15.34; src/ui/board_layout.gd, BoardLayout)
##   On every re-fit (a resize, a part that changed its size, a reveal, the
##   language, the theme) _relayout() measures the parts (_measure_parts():
##   the level's name, the count and combo lines as they wrap at the inner
##   width, two lines of help, the gauge, the key line while it is wanted;
##   the controls come in several sizes, so the plan gets functions that
##   measure them: _measure_controls(), _corner_text(), _wing_info() and
##   _measure_wing_controls()), asks BoardLayout.plan() for the view, the
##   form, the grid and the level, mirrors the plan in right to left
##   (BoardLayout.mirrored()) and puts each part in its rect (_apply_plan()).
##   A part with no rect is hidden (the header lines, the key line). The
##   plan decides what gives way and in which order (GIVE-WAY in
##   BoardLayout's header).
##   MEASURING AND PLACING ARE ONE: what a part is measured with is what it
##   is placed with. The name, the count line and the tiles are worked out by
##   one function each (_level_fit(), _count_fit(), _tray_row(),
##   _row_block()), called with the same arguments for the plan and for the
##   placing, and remembered between the two (_fits).
##   layout_plan() gives the last plan (for tests); board_area() is
##   the plan's board rect grown by its margin, in the HUD's
##   coordinates; page_min_height() is the page the board makes scroll when
##   the plan took page_scroll (GameBoard._update_page()), 0 otherwise.
##   set_grid_size() tells the HUD the grid; board_area_changed tells the
##   board to lay out again. arrangement() gives the plan's arrangement
##   (BoardLayout.STACKED or WINGS). The sideways phone form
##   (UiStyle.FORM_SIDEWAYS, spec 15.35) is planned as itself: wings,
##   EDGE_SIDEWAYS from the sides; stacked only when the wings would leave
##   the board under WINGS_MIDDLE_MIN (BoardLayout's wings_refused step).
##
## THE CONTROLS' OWN SCALE (E1, E5): the plan gives the scale of everything
##   that is pressed (&"control_scale", at most the font scale) and says
##   whether the small words stand under the round icons (&"corner_words"
##   for Levels and Settings, &"row_words" for the button row; Rewind's own
##   word is the last to go).
##   _size_controls() hands both to the parts: HudIcons.set_pill(),
##   RewindControl.set_controls(), LanguagePicker.control_scale,
##   PulseFace.control_scale and the tiles (OperatorTray.set_tiles()).
##
## THE HELP SENTENCE (E3): the one line that says what to do is never cut.
##   set_status() hands up to three forms of it (the text, `cue_bare`,
##   `tiny`); _fit_help_text() writes the longest that fits the box the plan
##   gave it (two lines stacked, up to four in the wings; one at a large font
##   scale where the plan took help_one_line, never lower than two lines of
##   the smallest type). Where none fits, one more line, or what there is of
##   one (_grow_help()): what is free anyway goes first, and the readouts in
##   their pane give the rest, down to one row of theirs; then a type a pixel
##   smaller, and again, never under UiStyle.MIN_TEXT_PX; then all the room
##   there is; and in a wing whose readouts stand still the plan is made again
##   with what the sentence needs (&"help_least"), so that they scroll while
##   it is written.
##   A level's own hint (set_status() `own`) gives way later than any other
##   line: its shorter form is the same few words on every level, so before
##   that one is written it takes a line more where there is one, and then a
##   type down to OWN_HINT_GIVES of the asked one (_write_own_hint()).
##   The next sentence gives all of it back. The board and the controls never
##   move for it. Its tooltip and accessible name are always the whole line.
##
## LINE BREAKS: a level's name on two lines breaks after its colon where each
##   half stands on one ("Level 6:" over "Add Up"; name_broken()), and the
##   help sentence does not leave its last word alone on a line where a
##   narrower wrap of as many lines takes a word down to it
##   (BalancedText.sentence_width()). _settle_help() narrows the wrap by the
##   label's own padding, so its text and its rect stay what they are.
##
## WINGS (E2; BoardLayout WINGS): the sideways phone, and a landscape grid
##   whose stacked plan is cramped. The leading wing is what is read: Levels
##   with the level's name beside it, the help sentence, the count line, the
##   needed combos, the gauge. The trailing wing is what is pressed: the flag
##   and Settings, the tiles in one row, the round buttons (Hint, Tutorial,
##   Restart, Notes, then Rewind and To wave 1, aligned to the end, wrapped
##   onto a second line) and Pulse. No key line. In right to left the wings
##   swap sides; the grid stays left to right. _arrange() moves the rewind
##   buttons to the row's end and aligns the text (HEADER TEXT).
##
## THE READOUTS SCROLL (E1: only information does): where a large font scale
##   leaves no room for them the plan gives a pane (&"pane", its last
##   give-way steps wing_scroll and header_scroll). The combo line (first:
##   what the level asks for is seen without a finger), the count line and,
##   in a wing with even less room, the gauge then move into `_pane_box`
##   ("ReadoutsPane", clipped); every other time they are the HUD's own
##   children. A wheel or a finger's drag over the pane moves it (a drag past
##   PANE_DRAG_DEADZONE; _scroll_pane()), a part in it that the keys stand on
##   is in sight for as long as they do (_settle_pane()), a thin bar beside it
##   (ReadoutsBar) shows where it
##   stands, and an edge it goes on behind fades into the ground
##   (ReadoutsFade, pane_more()). The help sentence and every control stay
##   outside. Upright, a plan that left the help sentence one line has the
##   pane also where it shows all of them (THE SENTENCE BORROWS in
##   board_layout.gd): nothing scrolls and no bar is drawn until a sentence
##   takes its second line from it.
##   wing_scrolls() and wing_scroll_offset() say what scrolls (tests, the
##   screenshot measurer).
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
##   the axis (49 px on old level 5, now 29, at 1024x768, 2026-12-03). So the
##   row that ends in the score is moved by half the room toward its trailing
##   side (_balance_count_line(), after every sort of the line; ink_shift()),
##   never past the view's edge: a centred count line on one line stands that
##   far from its plan rect (count_line_shift()), its parts inside it; in a
##   wrapped one (every phone's, 2026-12-24: the stars stood 30 px left of the
##   title) the line stays on the plan's rect, which has the room for it
##   (_count_line_of()), and the parts of that row move inside it.
##   A row without the score needs no move: its parts are no wider than what
##   they show, the wave readout too (WaveIndicator CENTRED), so the flow
##   centres them.
##   The wings stay as planned.
##
## REVEAL (simpler start, src/systems/hud_reveal.gd): the board calls
## apply_reveal(HudReveal.shown_controls(level, show_all, timer_off)) with the ids
## (node names) of the controls this level shows; every other managed
## control is hidden (the par chip from level 14, the score from 19,
## the rewind buttons from 29; the countdown on Pulse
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
## TAB ORDER (spec 15.34, phone audit E): what is read, the board, what is
## pressed, top to bottom as it is seen. Levels -> the count line in its
## drawn order (wave, Observers, par, then the stars and score last) -> combo
## goals (before the count line where they are drawn over it) -> gauge
## (info_chain()) -> the board's stops (the cursor
## cell; GameBoard._link_tab_order()) -> the tray's tiles ->
## the button row in its drawn order (stacked: Rewind, To wave 1, Hint,
## Tutorial, Restart, Notes; in the wings the rewind buttons are the last
## line, so Hint, Tutorial, Restart, Notes, Rewind, To wave 1); upright the
## row stands over the tiles, so there it comes before them -> Pulse ->
## the flag -> Settings (control_chain()) -> Levels.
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
##   A black-glass icon button (ICON BUTTONS: a question mark) named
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
##   it carries the stamina as three pips under its word, or under its icon
##   where even the word has no room, BoardLayout.WORDS_BARE) and
##   RewindFirstButton ("To wave 1", the same as the hold, for players who
##   cannot hold; its cost is in its tooltip). The HUD only
##   places them in the button row and passes the board's state on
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
##   so a tile never slides from under the finger that presses it. A release
##   that never arrives (the window or application loses focus, the tile
##   loses focus or is hidden) ends the wait too (_drop_tray_press()), so a
##   lost release never holds later re-fits back. A drag on
##   the board needs nothing: the grid keeps the pointer.
##
## PULSE WORD: Pulse shows its play triangle with the word "Pulse" (and the
##   replay's skip sign with "Skip"), each in the largest type that fits its
##   rect (PulseFace.word_px(), at least PulseFace.WORD_MIN_PX), and the icon
##   alone where even that does not fit (_fit_pulse()). The tooltips
##   and accessible descriptions keep the name and the keys.
##
## PULSE FACE (spec 15.34 / 15.36, Part D; src/ui/pulse_face.gd): the
##   wave countdown is drawn on Pulse itself: the time left ("0:42", "‖ 0:42"
##   while the clock is held, a warning triangle and "0:08!" in the last 10
##   s) on a small line under the icon and the word, and a thin line along
##   the pill's bottom edge that drains. Its width counts in Pulse's minimum
##   width (HudIcons.set_sub_line()) and in the least Pulse the plan is given
##   (PulseFace.pulse_size()). Pulse's accessible name never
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
## Hint, Tutorial and the Notes toggle are glass icon buttons 44 px high (more
## with THE CONTROLS' OWN SCALE; UiStyle.BUTTON_ICON), with no keycap on them:
## a low pill with a small word under the icon ("Levels", "Hint") where the
## row has room for every word of it, else the round icon alone, never some
## of a row (E5; the words are the first thing to give way); Pulse is
## the play triangle with "Pulse" (the skip sign with "Skip" in the replay;
## PULSE WORD). Each keeps its
## name as its accessible name, and its tooltip names it, says what it
## does and draws the keys as keycaps ("Restart: Starts this level
## again. Shortcut: F5"); the accessible descriptions say the keys in
## plain text ("Shortcut: F5."). The icons that mean
## time (play, skip, rewind, to wave 1) are never mirrored in Hebrew.
## KEY LINE (simpler start; spec 15.34): `key_line` ("KeyLine"), the
## last line of the screen, writes the keys of the controls shown now as
## "1-4 pick · R turn · X remove · B rewind · H hint · T tutorial · P pulse"
## (KEY_LINE_TEMPLATES, one catalog key each, joined through one more;
## HudReveal says which are shown; the pick keys are those of the level's
## pieces, "1 pick", "1-2 pick", KeyBindings.select_key_tokens(); an action
## with no key is left out; Restart is not on it). It follows refresh_key_hints() (bindings, key
## hints coming or going), apply_reveal(), the language and the theme. It
## is hidden while key hints are (a touch phone), and it is the first part
## to give way (BoardLayout's key_line step). While a lesson is open
## (set_lesson_open()) it keeps its room and is not drawn: its keys do
## nothing then, and the bottoms of its caps looked out under the card.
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
## OBSERVERS (spec 15.34, design B.3; spec 15.29): on a level with more than
## one Observer (HudReveal; one Observer's ring says it all) set_zones() hands
## the board's entries (`need` = required + waiting marks, `waiting` the
## marks, `waits` a waiting Observer) to the count line's Observers readout
## (src/ui/observers_readout.gd, node "ObserversReadout"): "◎ 1/2", with the
## word ("◎ Observers 1/2") where that makes the count line no higher
## (_count_fit()), each Observer's progress and waiting sentence as its
## accessible description. While a wave is planned the board hands it the
## forecast as well (ObserversReadout.set_forecast()): the count is of the
## Observers whose rings are green.
## Its width is reserved per level (set_level_title() starts it again), so
## the count line never widens mid-level. After each plan, on a waiting
## level whose cell is under ObserversReadout.WAIT_CHIP_BELOW (48 px, where
## the cell draws no marks), the readout shows the wait chip "0/20 waits ◔◔"
## instead (_fit_wait_chip()). The room kept for it from the level's start
## costs the header no row that the chip's word can save: there only the chip
## without it, "0/20 ◔◔", has its room in every state (_count_fit()). It is
## the tutorial's `collectors` target.
## zone_waiting_marks(index) gives the marks it holds (for tests).
##
## NO BUTTONS ON THE BOARD (audit 2026-12-22, spec 15.34 amended): the HUD
## puts nothing over the board's cells while a wave is planned
## (GameBoard, A FINGER'S CELL).

signal pulse_pressed()
signal hint_pressed()
## The Tutorial pill was pressed (spec 15.30; the board opens the tutorial).
signal tutorial_pressed()
signal restart_pressed()
signal menu_pressed()
signal settings_pressed()
## A tray button was pressed (GameTypes.OpType).
signal operator_chosen(op_type: int)
## Pulse's word ("Pulse") came or went (PULSE WORD: a Pulse with no room for it
## keeps the play triangle and the time): the board writes its ready line
## again (pulse_word_shown()).
signal pulse_word_changed()
## The mistakes toggle was pressed; `shown` is the new state.
signal mistakes_toggled(shown: bool)
## Portrait form only: board_area() changed (a resize, the grid size, a row
## that wraps differently). The board lays the grid out again.
signal board_area_changed()
## The shown Tab stops or their order changed, or a readout changed parents
## (TAB ORDER, WINGS and THE READOUTS SCROLL in the header): the board's Tab
## links are stale, and it makes them again.
signal focus_order_changed()

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
## The buttons set_way_back() can light.
const WAY_REWIND: StringName = &"rewind"
const WAY_RESTART: StringName = &"restart"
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
const BalancedText := preload("res://src/ui/balanced_text.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const RewindControl := preload("res://src/ui/rewind_control.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const I18n := preload("res://src/systems/i18n.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const HintPips := preload("res://src/ui/hint_pips.gd")
const LitMark := preload("res://src/ui/lit_mark.gd")
## KEY LINE: the text size (before the font scale) and the items, in order:
## the control's reveal id (&"TurnKey" and &"RemoveKey" have no control, only
## these words: HudReveal KEY WORDS), its action and its template with the key
## token (catalog keys, each a whole phrase of its own; "%s": the keys of the
## pieces the tray shows).
const KEY_LINE_PX: int = 12
const KEY_LINE_IDS: Array[StringName] = [
	&"OperatorTray", &"TurnKey", &"RemoveKey", &"RewindControl", &"HintButton",
	&"TutorialButton", &"PulseButton",
]
const KEY_LINE_ACTIONS: Array[StringName] = [
	KeyBindings.SELECT_OP_1, KeyBindings.ROTATE, KeyBindings.REMOVE, KeyBindings.REWIND, KeyBindings.HINT,
	KeyBindings.TUTORIAL, KeyBindings.PULSE,
]
const KEY_LINE_TEMPLATES: Array[String] = [
	"%s pick", "{key:rotate_operator} turn", "{key:remove_operator} remove",
	"{key:rewind_wave} rewind", "{key:show_hint} hint", "{key:open_tutorial} tutorial", "{key:start_pulse} pulse",
]
const HudIcons := preload("res://src/ui/hud_icons.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
## Plan phase: everything enabled, the main button says "Pulse".
const MODE_PLAN: StringName = &"plan"
## Cascade replay: the tray is locked, the main button says "Skip".
const MODE_REPLAY: StringName = &"replay"
## Level over or failed to load: tray and main button disabled.
const MODE_LOCKED: StringName = &"locked"
## The level's name, and its short form for where that reads larger
## (title_fit()).
const LEVEL_PREFIX_FULL: String = "Level %d: %s"
const LEVEL_PREFIX_SHORT: String = "Lv %d: %s"
## Gap between the buttons of the button row, and between its lines; the
## rewind control's two buttons and, landscape stacked, Pulse
## (BoardLayout.ROW_PULSE_GAP) stand the same gap apart. Between the buttons
## it gives way first where that saves the row a line (row_gap()).
const ROW_GAP: int = 8
## E4: what the level's name is worth on two lines (title_fit()): on a line of
## its own a second line costs the board height, beside a button it does not;
## a third line; and in the short form.
const TWO_LINES_ALONE: float = 0.75
const TWO_LINES_BESIDE: float = 1.0 - float(BoardLayout.RANK_SECOND_LINE) / 100.0
const THREE_LINES: float = 0.6
const SHORT_NAME: float = 0.9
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
## LAYOUT: the gaps between the parts of a header line (count_gap() at the
## font scale) and between its lines when it wraps.
const HEADER_GAP: int = 12
const HEADER_LINE_GAP: int = 4
## WINGS, at a control scale of 1.0: the height the level's name may take
## beside Levels, a tile's least height and Pulse's.
const WING_NAME_H: float = 48.0
const WING_TILE_H: float = 48.0
const WING_PULSE_H: float = 52.0
## THE READOUTS SCROLL: the bar's width and its gap from the pane, one wheel
## step, and how far a finger travels before it is a scroll (points).
const PANE_BAR_W: int = 3
const PANE_BAR_GAP: int = 4
## How high the soft edge is where the pane goes on (before the font scale).
const PANE_FADE_H: int = 14
## The same where the pane's edge stands between two lines: only the room under
## the letters fades, the line itself stays as bright as any other.
const PANE_FADE_BETWEEN: int = 5
const PANE_WHEEL_STEP: int = 40
const PANE_DRAG_DEADZONE: float = 10.0
## The help sentence's widest width stacked (before the font scale).
const HELP_MAX_W: int = 640
## The smallest type a level's own hint is written in, as a share of the asked
## one, before a shorter form takes its place (_write_own_hint()).
const OWN_HINT_GIVES: float = 0.85

var entropy_gauge: EntropyGauge = null
var operator_tray: OperatorTray = null
var score_display: ScoreDisplay = null
## The wave / turn readout (spec 15.14); it speaks the whole wave (spec 15.34).
var wave_indicator: WaveIndicator = null
## Required combos with their state (hidden when the level needs none).
var combo_goals: ComboGoals = null
## "◎ 1/2" in the count line (OBSERVERS in the header).
var observers_readout: ObserversReadout = null
## The piece count on the count line (THE PIECE COUNT; spec 15.38).
var par_chip: ParChip = null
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
## The language button, a flag, beside Settings (spec 15.22).
var language_picker: LanguagePicker = null
## Shows / hides the mistake markers; hidden when the board has none.
var mistakes_button: Button = null
## The rewind buttons and the stamina readout (spec 15.19).
var rewind_control: RewindControl = null
## The key-hint line under the last row (KEY LINE): the keys of the shown
## controls, written as words with caps; hidden while key hints are.
var key_line: RichTextLabel = null
var _key_line_wanted: bool = false
## The board's lesson is open (set_lesson_open()).
var _lesson_open: bool = false
var _button_row: HFlowContainer = null
## The replay face shows its sign without "Skip" (PULSE WORD).
var _skip_bare: bool = false
## PULSE WORD: the type each face's word has in Pulse's rect (_fit_pulse()): 0
## the icon stands alone, -1 not laid out yet.
var _pulse_px: int = -1
var _skip_px: int = -1
## A layout left the rewind control in its row because a press was down
## (REWIND in the header); it is placed again when the press is over.
var _rewind_move_waiting: bool = false
## WINGS: true while the parts stand in the wings (_arrange()).
var _wings: bool = false
## A press of a tray tile is down (button_down, not yet button_up), and a
## layout waited for it (REWIND in the header).
var _tray_press_down: bool = false
var _tray_move_waiting: bool = false
## Pulse shows its triangle without "Pulse" (PULSE WORD).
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
## QUIET PULSE: what set_pulse_quiet() asked for.
var _pulse_quiet: bool = false
var _pulse_ready_level: float = 0.0
var _level_label: Label = null
## The level line's number and name (set_level_title()).
var _level_number: int = 0
var _level_name: String = ""
var _world_name: String = ""
var _status_label: Label = null
## The box the plan gave the help sentence, the points it stands beyond it now
## (_grow_help()), and whether its text is being chosen.
var _help_home: Rect2 = Rect2()
var _help_more: float = 0.0
var _fitting_help: bool = false
## How much narrower than its box it is wrapped (LINE BREAKS, _inset_help()).
var _help_inset: float = 0.0
## What a long sentence asked of the plan (&"help_least"; 0: nothing), and
## the room there was without it (_give_help_room_back()).
var _help_least: float = 0.0
var _help_had: float = 0.0
## The board's last zone entries (OBSERVERS).
var _zones: Array[Dictionary] = []
var _mode: StringName = MODE_PLAN
var _status_is_error: bool = false
## True while the status line shows the level's cue (spec 15.30, set_status()
## with `cue`).
var _status_cue: bool = false
## The line's shorter form (the cue alone, the guide line without its key),
## written where the whole line does not fit (THE HELP SENTENCE).
var _status_bare: String = ""
## The line's shortest form, written where `_status_bare` does not fit either.
var _status_tiny: String = ""
## True while the status line is the hint's (set_hint_voice()).
var _hint_voice: bool = false
## True while the status line is the level's own hint (set_status() `own`).
var _status_own: bool = false
## The status line's text as given to set_status().
var _status_full: String = ""
## show_help_for(): seconds left (-1 = no loan), the sentence to put back
## (the arguments of set_status()) and a counter that retires old timers.
var _help_loan_left: float = -1.0
var _help_before: Array = ["", false, "", false, "", "", "", false]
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
## LAYOUT: what the parts measured for the plan under way, taken again for its
## placing (_level_fit(), _count_fit()); empty at the start of every plan.
var _fits: Dictionary = {}
var _page_need: float = 0.0
var _relayout_queued: bool = false
## TAB ORDER: the instance ids of the stops at the last _note_focus_order().
var _focus_key: Array[int] = []
## THE READOUTS SCROLL: the clipped pane, the bar beside it, what it holds
## (_keep_pane(); {} without a pane. A pane may show all it holds: whether it
## scrolls, _pane_scrolls() says) and the touches that started on it:
## touch index -> {"travel": points moved, "scrolling": past the deadzone}.
var _pane_box: Control = null
var _pane_bar: Control = null
var _pane_fade: Control = null
var _pane: Dictionary = {}
## Where the player scrolled the readouts to with a wheel or a finger: a
## longer line or a new layout that leaves less to scroll does not forget it,
## and what the keys brought into sight is no such place (_settle_pane()).
var _pane_want: float = 0.0
## The player has scrolled since the focus last moved: the readout it stands
## on may be out of sight.
var _pane_let_go: bool = false
var _pane_touches: Dictionary = {}
## One row of the count line: the least the pane is made for the help
## sentence's sake (_help_room()).
var _pane_row: float = 0.0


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


## The last layout plan (BoardLayout.plan(), mirrored in right to left; see
## its OUTPUT), rects in the HUD's coordinates. Lays the HUD out first when
## the plan is not for its size.
func layout_plan() -> Dictionary:
	if _plan.is_empty() or not _plan_for.is_equal_approx(_view_size()):
		_relayout(false)
	return _plan


## The last plan's arrangement: BoardLayout.STACKED or BoardLayout.WINGS.
func arrangement() -> StringName:
	return StringName(layout_plan().get(&"arrangement", &""))


## The leading wing in the window's coordinates (WINGS); Rect2() while the board
## is stacked. A caption lies in it (GameBoard.caption_place()): the other wing
## is what is pressed.
func leading_wing() -> Rect2:
	if arrangement() != BoardLayout.WINGS:
		return Rect2()
	return get_global_transform() * ((layout_plan().get(&"rects", {}) as Dictionary).get(&"wing_left", Rect2()) as Rect2)


## The help sentence (the board's status line, "Status"; THE HELP SENTENCE in
## the header): above the board on its axis, or under the level's name in the
## leading wing; its tooltip and accessible name are always the whole line.
func help_label() -> Label:
	return _status_label


## Where the help sentence's lines are drawn, in the window's coordinates;
## Rect2() while it says nothing.
func help_lines() -> Rect2:
	if _status_label.text.is_empty() or not _status_label.is_visible_in_tree():
		return Rect2()
	var drawn: Rect2 = _status_label.get_global_rect()
	var high: float = 0.0
	for line: int in _status_label.get_visible_line_count():
		high += _status_label.get_line_height(line)
	if _status_label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		drawn.position.y += (drawn.size.y - high) * 0.5
	drawn.size.y = high
	return drawn


## "Level 7: The Perfect Loop", written whole in whatever room there is
## (title_fit()). The accessible name and the tooltip (level_tooltip()) always
## say the full title and the world name.
func set_level_title(number: int, level_name: String, world_name: String = "") -> void:
	var title: String = I18n.t(LEVEL_PREFIX_FULL) % [number, level_name]
	_level_number = number
	_level_name = level_name
	_world_name = world_name
	_level_label.text = title
	_level_label.accessibility_name = title if world_name.is_empty() else I18n.t("%s. World: %s.") % [title, world_name]
	_level_label.tooltip_text = level_tooltip(title, world_name)
	# OBSERVERS: a new level reserves the readout's width again.
	observers_readout.reset_reserve()
	par_chip.reset_reserve()
	# The cell floor follows the level (BoardLayout.cell_floor()).
	_queue_relayout()


## The level line's tooltip: `shown` (the full title) and, on a
## second line, the world name. Pure.
static func level_tooltip(shown: String, world_name: String) -> String:
	return shown if world_name.is_empty() else "%s\n%s" % [shown, world_name]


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
## `cue`: the line is the level's cue (spec 15.30; status_cue_shown()); the
## help sentence shows it like any other line.
## THREE FORMS (THE HELP SENTENCE in the header): `text`, then `cue_bare`, its
## shorter form (for the cue, the cue without its pointer to the tutorial,
## GameBoard.cue_bare_text(); for the follow-me guide line, its form without
## a key, GameBoard._follow_guide()), then `tiny`, shorter still ("Tap the
## frame."); "" = none. The longest that its box shows whole is written. The
## tooltip and the accessible name keep `text` / `spoken`. A line that may be
## long has all three.
## `_cue_short`: kept in the signature for its callers, not shown.
## `own`: `text` is the level's own hint, which its shorter forms do not
## replace word for word: it is written a little smaller before one of them.
func set_status(text: String, is_error: bool = false, spoken: String = "", cue: bool = false, _cue_short: String = "", cue_bare: String = "", tiny: String = "", own: bool = false) -> void:
	_help_loan_left = -1.0
	_status_own = own
	_status_cue = cue and not text.is_empty()
	_status_full = text
	_status_bare = cue_bare if cue_bare != text else ""
	_status_tiny = tiny if tiny != text and tiny != cue_bare else ""
	_status_is_error = is_error
	_status_label.text = text
	_status_label.accessibility_name = text if spoken.is_empty() else spoken
	_status_label.tooltip_text = text
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS_ERROR if is_error else UiStyle.LABEL_STATUS
	_give_help_room_back()
	_fit_help_text()


## The help sentence's written text (THE HELP SENTENCE in the header): the
## longest of its forms (set_status(): the line, `_status_bare`,
## `_status_tiny`) that its box shows whole. In the box the plan gave it and
## the wanted type first; where no form fits so, with a line more, or what
## there is of one (_grow_help()); then a pixel smaller, and again, never
## under UiStyle.MIN_TEXT_PX; last with all the room there is. Called on
## set_status() and when the box changes.
func _fit_help_text() -> void:
	if _status_label == null or _fitting_help:
		return
	_fitting_help = true
	_grow_help(0.0)
	_choose_help()
	_settle_help()
	_fitting_help = false


func _choose_help() -> void:
	var wanted: int = _status_px()
	if not _status_label.is_inside_tree() or _status_label.size.x <= 1.0 or _status_full.is_empty():
		_write_help(_status_full, wanted)
		return
	if _status_own and _write_own_hint(wanted):
		return
	var forms: PackedStringArray = [_status_full]
	for shorter: String in [_status_bare, _status_tiny]:
		if not shorter.is_empty():
			forms.append(shorter)
	# The last step's line more, or what there is of one, stays: a smaller
	# type can stand in it.
	if _write_in_room(forms, wanted):
		return
	var room: float = _help_room()
	var px: int = wanted
	while px > UiStyle.MIN_TEXT_PX:
		px -= 1
		if _write_longest(forms, px):
			break
	# The room it needs in this type, and no more.
	var need: float = float(_status_label.get_line_count()) * _status_line_height(px)
	_grow_help(clampf(need - _help_home.size.y, 0.0, room))
	_write_help(_status_label.text, px)
	# A wing whose readouts stand still has no more to give: the plan lets
	# them scroll while this sentence is written.
	var had: float = _help_home.size.y + room
	if _wings and _pane.is_empty() and need > had + 0.5 and not is_equal_approx(need, _help_least):
		_help_least = need
		_help_had = had
		_queue_relayout()


## Writes the level's own hint whole: in the box the plan gave it, else with
## a line more where there is room for one, else in a smaller type, down to
## OWN_HINT_GIVES of `wanted`. False when it stands in none of them: the box
## is the plan's again.
func _write_own_hint(wanted: int) -> bool:
	var own: PackedStringArray = [_status_full]
	if _write_in_room(own, wanted):
		return true
	_grow_help(0.0)
	var least: int = maxi(UiStyle.MIN_TEXT_PX, ceili(float(wanted) * OWN_HINT_GIVES))
	for px: int in range(wanted - 1, least - 1, -1):
		if _write_longest(own, px):
			return true
	return false


## Writes the longest of `forms` that stands whole in type `px`: in the box
## the plan gave the sentence, else with a line more: first on what is free
## under it, then with what the readouts can lend (_grow_help()). False when
## none does; the box keeps the last step.
func _write_in_room(forms: PackedStringArray, px: int) -> bool:
	var line: float = _status_line_height(px)
	var grown: float = -1.0
	for more: float in [0.0, minf(line, _help_free()), minf(line, _help_room())] as Array[float]:
		if more <= grown:
			continue
		grown = more
		_grow_help(more)
		if _write_longest(forms, px):
			return true
	return false


## A new sentence that would have fitted before the last long one asked the
## plan for room (_choose_help()): the readouts get their place back.
func _give_help_room_back() -> void:
	if _help_least <= 0.0:
		return
	var shortest: String = _status_full
	for form: String in [_status_bare, _status_tiny]:
		if not form.is_empty():
			shortest = form
	_write_help(shortest, UiStyle.MIN_TEXT_PX)
	if float(_status_label.get_line_count()) * _status_line_height(UiStyle.MIN_TEXT_PX) <= _help_had + 0.5:
		_help_least = 0.0
		_queue_relayout()


## Writes the longest of `forms` that the box shows whole in type `px`, no
## word of it cut in two; false when none does (the last one then stands in
## it).
func _write_longest(forms: PackedStringArray, px: int) -> bool:
	var font: Font = _status_label.get_theme_font(&"font")
	for form: String in forms:
		_write_help(form, px)
		# The Label's own count of what it draws: a line it has not the full
		# height for is not drawn at all.
		if _status_label.get_line_count() <= _status_label.get_visible_line_count() and BalancedText.words_fit(form, font, px, _status_label.size.x):
			return true
	return false


## What the help sentence can take beyond the box the plan gave it: what is
## free under it, and from the readouts in their pane all but one row of them.
func _help_room() -> float:
	return _help_free() + (0.0 if _pane.is_empty() else maxf(0.0, (_plan[&"pane"] as Rect2).size.y - _pane_row))


## What is free under the box the plan gave the help sentence. In a wing the
## pane fills all there is.
func _help_free() -> float:
	if _wings and not _pane.is_empty():
		return 0.0
	var rects: Dictionary = _plan.get(&"rects", {}) as Dictionary
	var under: float = _help_home.end.y
	if _wings:
		under = (rects[&"wing_left"] as Rect2).end.y
		var parts: Dictionary = _plan.get(&"wing_parts", {}) as Dictionary
		for id: StringName in [&"count_line", &"combo_line", &"gauge"] as Array[StringName]:
			if parts.has(id):
				under = minf(under, (parts[id] as Rect2).position.y - float(BoardLayout.GAP_LEAST))
	elif rects.has(&"gauge"):
		under = (rects[&"gauge"] as Rect2).position.y - float(BoardLayout.GAP_LEAST)
	elif rects.has(&"board"):
		# Also the board's margin: only the crosses of lost particles use it,
		# and they keep off the HUD's parts.
		under = (rects[&"board"] as Rect2).position.y - float(BoardLayout.GAP_LEAST)
	return maxf(0.0, under - _help_home.end.y)


## The points the help sentence stands beyond the box the plan gave it
## (_grow_help(); layout_plan() is the plan without them).
func help_grown() -> float:
	return _help_more


## The points of help_grown() that the readouts lent: their pane is that much
## lower.
func help_lent() -> float:
	return maxf(0.0, _help_more - _help_free()) if not _pane.is_empty() else 0.0


## Gives the help sentence `more` points beyond the box the plan gave it: on
## what is free under it, and for the rest the readouts' pane under it (or
## over it, stacked) is lower.
func _grow_help(more: float) -> void:
	if not _help_home.has_area():
		return
	_help_more = more
	var box: Rect2 = _help_home
	box.size.y += more
	if not _pane.is_empty():
		var pane: Rect2 = _plan[&"pane"]
		var lent: float = help_lent()
		pane.size.y -= lent
		if pane.position.y < box.position.y:
			box.position.y -= lent
		else:
			pane.position.y += lent
		if not pane.is_equal_approx(_pane["rect"]):
			_put_pane(pane)
			_pane["rect"] = pane
			_settle_pane()
	_put(_status_label, box)


## LINE BREAKS: wraps the written sentence so that its last word is not alone
## on a line.
func _settle_help() -> void:
	if not _status_label.is_inside_tree() or _status_label.text.is_empty():
		return
	var width: float = _status_label.size.x
	_inset_help(floorf(width - BalancedText.sentence_width(_status_label.text, _status_label.get_theme_font(&"font"), _status_label.get_theme_font_size(&"font_size"), width)))


## The help sentence wraps `inset` points inside its box: at the trailing side
## in the wings, shared by both sides where it is centred (HEADER TEXT).
func _inset_help(inset: float) -> void:
	if is_equal_approx(inset, _help_inset):
		return
	_help_inset = inset
	if inset <= 0.0:
		_status_label.remove_theme_stylebox_override(&"normal")
		return
	var pad: StyleBoxEmpty = StyleBoxEmpty.new()
	pad.set_content_margin_all(0.0)
	var left: float = inset * 0.5 if not _wings else (inset if I18n.is_rtl() else 0.0)
	pad.content_margin_left = left
	pad.content_margin_right = inset - left
	_status_label.add_theme_stylebox_override(&"normal", pad)


## Writes `text` in the help sentence in type `px`, as many lines of it as its
## box holds, wrapped at the whole width of it.
func _write_help(text: String, px: int) -> void:
	_inset_help(0.0)
	if _status_label.text != text:
		_status_label.text = text
	if _status_label.get_theme_font_size(&"font_size") != px:
		_status_label.add_theme_font_size_override(&"font_size", px)
	_status_label.max_lines_visible = maxi(1, floori((_status_label.size.y + 0.01) / _status_line_height(px)))


## The help sentence's type as the theme gives it (_fit_help_text() may have
## lowered the label's own).
func _status_px() -> int:
	return UiStyle.theme().get_font_size(&"font_size", _status_label.theme_type_variation)


## One line of the help sentence in type `px` (0: the theme's): its font and
## padding.
func _status_line_height(px: int = 0) -> float:
	var font: Font = _status_label.get_theme_font(&"font")
	var style: StyleBox = _status_label.get_theme_stylebox(&"normal")
	return ceilf(font.get_height(px if px > 0 else _status_px()) + (style.get_minimum_size().y if style != null else 0.0))


## Shows `text` as the help sentence for `seconds`, then puts the previous
## sentence back (a later set_status() ends the loan and keeps its own text).
## The touch readout of the gauge uses it (spec 15.34, B.3). The time
## runs on the tree's clock; step() is the same clock for a test.
func show_help_for(text: String, seconds: float) -> void:
	if _help_loan_left < 0.0:
		_help_before = [_status_full, _status_is_error, _status_label.accessibility_name, _status_cue, "", _status_bare, _status_tiny, _status_own]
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
	callv(&"set_status", _help_before)


## A tap on the gauge: on a touch phone (no key hints) its numbers and advice
## go into the help sentence for HELP_READOUT_SEC.
func _on_gauge_tapped() -> void:
	if Keycap.hints_shown() or not entropy_gauge.is_visible_in_tree() or wing_drag_scrolling():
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


## QUIET PULSE: true while a press of Pulse would lose the try (the board
## asks the same question for the line above it, GameBoard._pulse_loses()).
## Pulse is then an outline, as large and as pressable as before; Skip, in the
## replay, is always the filled pill.
func set_pulse_quiet(on: bool) -> void:
	if _pulse_quiet == on:
		return
	_pulse_quiet = on
	_style_pulse()


## What set_pulse_quiet() last asked for.
func pulse_quiet() -> bool:
	return _pulse_quiet


func _style_pulse() -> void:
	if pulse_button == null:
		return
	var look: StringName = UiStyle.BUTTON_PULSE_COMPACT if _compact else UiStyle.BUTTON_PULSE
	if _pulse_quiet and _mode == MODE_PLAN:
		look = UiStyle.BUTTON_PULSE_QUIET_COMPACT if _compact else UiStyle.BUTTON_PULSE_QUIET
	if pulse_button.theme_type_variation != look:
		pulse_button.theme_type_variation = look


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
	# A press on Pulse counts when it lifts, and by then Pulse may be another
	# button: the clock sent the wave (Pulse is now Skip) or the replay ended
	# (Skip is now Pulse). Turning it off for a moment makes the engine drop a
	# press under way (a finger's, a mouse's, Enter's), so its lift neither
	# skips a wave unseen nor sends one nobody asked for.
	if mode != _mode:
		pulse_button.disabled = true
	_mode = mode
	_style_pulse()
	var plan: bool = mode == MODE_PLAN
	operator_tray.set_locked(not plan)
	hint_button.disabled = not plan
	tutorial_button.disabled = not plan
	pulse_button.disabled = mode == MODE_LOCKED
	refresh_key_hints()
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
	# names it ("Hint: Shows ..."), with its keys drawn as caps; the
	# accessible names and descriptions stay plain text.
	var tooltips: Dictionary[Button, String] = {}
	# The tooltips without their "Shortcut:" sentence, for a touch phone.
	var bare: Dictionary[Button, String] = {}
	var named: Callable = func(word: String, text: String) -> String:
		return I18n.t_noted("%s: %s (button name, what it does)") % [word, text]
	if _mode == MODE_REPLAY:
		# Confirm (Space, Enter) and the pulse key both skip.
		pulse_button.accessibility_name = I18n.t("Skip the pulse animation")
		var skip_text: String = named.call(I18n.t("Skip"), I18n.t("Shows the end of this pulse at once."))
		pulse_button.accessibility_description = I18n.t("Shows the end of this pulse at once.") + shortcut_text(KeyBindings.ACCEPT)
		tooltips[pulse_button] = skip_text + shortcut_tokens(KeyBindings.ACCEPT)
		bare[pulse_button] = skip_text
	else:
		pulse_button.accessibility_name = I18n.t("Start pulse")
		var pulse_text: String = I18n.t("Sends this wave through the board.")
		pulse_button.accessibility_description = pulse_text + shortcut_text(KeyBindings.PULSE)
		tooltips[pulse_button] = named.call(I18n.t("Pulse"), pulse_text) + shortcut_tokens(KeyBindings.PULSE)
		bare[pulse_button] = named.call(I18n.t("Pulse"), pulse_text)
	_show_pulse_face()
	# The hint's marks are on the board and its words in the help sentence
	# (GameBoard._hint_words()); the level's own hint text is part of this
	# description while the first press would write it (set_hint_note()).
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
## the Hint button's accessible description; on screen the hint speaks in the
## help sentence, which the board writes (GameBoard._hint_words()).
func set_hint_note(text: String) -> void:
	_hint_note = text.strip_edges()
	refresh_key_hints()


## The Hint button while a hint shows: lit, with one pip for each press there
## is and a lit one for each press done (HintPlanner.pips(); Vector2i.ZERO:
## no hint, the button as always).
func set_hint_pips(pips: Vector2i) -> void:
	(hint_button.get_node("HintPips") as HintPips).set_pips(pips)
	(LitMark.of(hint_button) as LitMark).set_lit(pips != Vector2i.ZERO)


## The help sentence is the hint's while a hint shows (the board says when:
## not for a refusal, which keeps its own colour): it is written in the light
## the Hint button and the hint's marks have, so the eye goes from the button
## to the words and on to the board. Off: the sentence's own ink.
func set_hint_voice(on: bool) -> void:
	_hint_voice = on
	if on:
		_status_label.add_theme_color_override(&"font_color", UiStyle.color(&"light.solus"))
	else:
		_status_label.remove_theme_color_override(&"font_color")


## Lights the button that leads back from a try that can't be won any more:
## WAY_REWIND, WAY_RESTART or &"" for none (the hint's LOST tier).
func set_way_back(way: StringName) -> void:
	(LitMark.of(rewind_control.rewind_button) as LitMark).set_lit(way == WAY_REWIND)
	(LitMark.of(restart_button) as LitMark).set_lit(way == WAY_RESTART)


## " Shortcut: X, Delete or Backspace." for the current keys of `action`, ""
## when it has none.
static func shortcut_text(action: StringName) -> String:
	var keys: String = KeyBindings.keys_text(action)
	return "" if keys.is_empty() else " " + I18n.t("Shortcut: %s.") % keys


## shortcut_text() with a key token in place of the key names, for a
## tooltip that draws them as keycaps (Keycap.set_tooltip).
static func shortcut_tokens(action: StringName) -> String:
	return "" if KeyBindings.keys_text(action).is_empty() else " " + I18n.t("Shortcut: %s.") % ("{keys:%s}" % action)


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
			wave_indicator, score_display, rewind_control, par_chip]:
		control.visible = revealed(StringName(control.name))
	observers_readout.revealed = revealed(&"ObserversReadout")
	pulse_face.revealed = revealed(&"PulseTimer")
	pulse_face.refresh()
	entropy_gauge.visible = _entropy_wanted and revealed(&"EntropyGauge")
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
	var picks: String = "" if operator_tray == null else KeyBindings.active().select_key_tokens(operator_tray.shown_types())
	for index: int in KEY_LINE_IDS.size():
		var id: StringName = KEY_LINE_IDS[index]
		var shown: bool = revealed(id) and not KeyBindings.label(KEY_LINE_ACTIONS[index]).is_empty()
		if id == &"TutorialButton":
			shown = shown and _tutorial_shown()
		elif id == &"OperatorTray":
			shown = not picks.is_empty()
		elif id == &"PulseButton":
			# The P key stays an untaught shortcut with no Pulse button: the
			# Observer is the on-screen control for that action.
			shown = not KeyBindings.label(KEY_LINE_ACTIONS[index]).is_empty()
		if not shown:
			continue
		var words: String = I18n.t(KEY_LINE_TEMPLATES[index])
		if id == &"OperatorTray":
			words = words % picks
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


## KEY LINE: the board says when its lesson opens and closes. Nothing is laid
## out again: the line stands where the last plan put it.
func set_lesson_open(open: bool) -> void:
	if _lesson_open == open:
		return
	_lesson_open = open
	if key_line != null:
		var lined: bool = StringName(_plan.get(&"arrangement", &"")) != BoardLayout.WINGS \
				and _key_line_wanted and (_plan.get(&"rects", {}) as Dictionary).has(&"key_line")
		key_line.visible = lined and not open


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
## Observers readout, the par chip where _count_fit() put it, the stars and
## score last: CountLine's child order), the combo goals (right after Levels when
## the plan put them in the corner row, combo_in_corners), the gauge. Only
## the shown ones.
func info_chain() -> Array[Control]:
	var list: Array[Control] = [menu_button]
	# The combo goals drawn before the count line (in the corner row, or at
	# the top of the scrolling pane) come right after Levels.
	var combo_first: bool = bool(_plan.get(&"combo_first", false))
	if combo_first:
		list.append(combo_goals)
	list.append_array(_count_line_order())
	if not combo_first:
		list.append(combo_goals)
	list.append(entropy_gauge)
	return _focus_stops(list)


## The count line's parts in CountLine's child order (the par chip moves
## among them, _count_fit()); before the header is built, _count_parts().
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


## TAB ORDER: the stops after the board, line by line from the top: the
## tray's tiles in type order and the button row in its drawn order (the
## rewind buttons first, or in the wings last), the row first where it stands
## over the tiles (upright beside Pulse); then Pulse, the flag, Settings. Only
## the shown ones.
func control_chain() -> Array[Control]:
	var tiles: Array[Control] = []
	if operator_tray != null:
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			tiles.append(operator_tray.button_for(op_type))
	var row: Array[Control] = [hint_button, tutorial_button, restart_button, mistakes_button]
	if rewind_control != null:
		var rewind: Array[Control] = [rewind_control.rewind_button, rewind_control.first_button]
		row = row + rewind if _wings else rewind + row
	var list: Array[Control] = row + tiles if _row_over_tiles() else tiles + row
	list.append(pulse_button)
	if language_picker != null:
		list.append(language_picker.opener())
	list.append(settings_button)
	return _focus_stops(list)


## True when the button row's line stands over the tiles' (by the last plan).
func _row_over_tiles() -> bool:
	var rects: Dictionary = _plan.get(&"rects", {}) as Dictionary
	var holds: Dictionary = _plan.get(&"row_holds", {}) as Dictionary
	var tray_at: Variant = holds.find_key(&"tray")
	var row_at: Variant = holds.find_key(&"buttons")
	if _wings or tray_at == null or row_at == null or not rects.has(tray_at) or not rects.has(row_at):
		return false
	return (rects[row_at] as Rect2).end.y <= (rects[tray_at] as Rect2).position.y + 0.5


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
	set_hint_voice(_hint_voice)
	set_status(_status_full, _status_is_error, _status_label.accessibility_name, _status_cue, "", _status_bare, _status_tiny, _status_own)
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
	# Its lines, type and form come from title_fit(), so nothing is cut; these
	# two let the HUD give the label its size whatever its text asks for, and
	# lines stand as title_fit() measured them.
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_label.clip_text = true
	_level_label.add_theme_constant_override(&"line_spacing", 0)
	_level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	add_child(_level_label)

	# The count line: the wave readout, the Observers readout, the piece count
	# and the score.
	_count_line = _header_flow("CountLine")
	wave_indicator = WaveIndicator.new()
	wave_indicator.name = "WaveIndicator"
	wave_indicator.centred = not _wings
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
	# and the second line would not fit.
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
	entropy_gauge.balance_hints = true  # predicted value, both numbers, announcements (spec 15.13)
	entropy_gauge.tapped.connect(_on_gauge_tapped)
	add_child(entropy_gauge)

	# The tray. No "OPERATORS" title (style spec 4.3 item 5): the tiles
	# carry their key number and name; the tray keeps the group name for
	# screen readers. The operators keep their key order (1 to 4) in every
	# language.
	operator_tray = OperatorTray.new()
	operator_tray.name = "OperatorTray"
	operator_tray.accessibility_name = I18n.t("Pieces")
	operator_tray.set_meta(AriaSupport.GROUP_META, true)
	operator_tray.operator_chosen.connect(_on_operator_chosen)
	operator_tray.layout_direction = Control.LAYOUT_DIRECTION_LTR

	add_child(operator_tray)

	# The buttons beside the tiles, or in a row of their own (_place_controls());
	# they wrap where the plan measured them so.
	var button_row: HFlowContainer = HFlowContainer.new()
	button_row.name = "ControlRow" if not _portrait else "ButtonRow"
	button_row.alignment = FlowContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override(&"h_separation", ROW_GAP)
	button_row.add_theme_constant_override(&"v_separation", ROW_GAP)
	button_row.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	add_child(button_row)
	_button_row = button_row
	# A button shown or hidden after the plan lays the HUD out again (as the
	# header lines, _header_flow()).
	button_row.minimum_size_changed.connect(_queue_relayout)
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var tile: Button = operator_tray.button_for(op_type)
		if tile != null:
			tile.button_down.connect(_on_tray_button_down)
			tile.button_up.connect(_on_tray_button_up)
			# A press whose release is lost (focus moved away, the tile hidden)
			# must not hold every later re-fit back. A focus loss mid-press is
			# safe to end the wait on: BaseButton itself drops the press when
			# it loses focus (it ends press_attempt and emits button_up).
			tile.focus_exited.connect(_drop_tray_press)
			tile.visibility_changed.connect(_drop_tray_press)
	rewind_control = RewindControl.new()
	rewind_control.press_released.connect(_on_rewind_press_released)
	button_row.add_child(rewind_control)
	hint_button = _rail_button(I18n.t("Hint"), I18n.t("Hint"), "")
	hint_button.name = "HintButton"
	HudIcons.attach(hint_button, &"hint")
	hint_button.add_child(HintPips.new())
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
	# Its size comes from the plan (_key_line_size()).
	key_line.fit_content = false
	key_line.scroll_active = false
	key_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Words follow the language (Hebrew mirrors them).
	key_line.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	key_line.visible = false
	add_child(key_line)

	# THE READOUTS SCROLL: empty and hidden until a plan has a pane.
	_pane_box = Control.new()
	_pane_box.name = "ReadoutsPane"
	_pane_box.clip_contents = true
	_pane_bar = Control.new()
	_pane_bar.name = "ReadoutsBar"
	_pane_bar.draw.connect(_draw_pane_bar)
	_pane_fade = Control.new()
	_pane_fade.name = "ReadoutsFade"
	_pane_fade.draw.connect(_draw_pane_fade)
	for control: Control in [_pane_box, _pane_bar, _pane_fade]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		control.visible = false
		add_child(control)


## A header line that wraps (the count line, the combo line; HEADER TEXT).
func _header_flow(node_name: String) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = node_name
	# HEADER TEXT: centred stacked, leading in the wings (_align_header()).
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override(&"h_separation", HEADER_GAP)
	flow.add_theme_constant_override(&"v_separation", HEADER_LINE_GAP)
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
## this before the readouts scroll. BoardLayout.CELL_MIN (24, the same value as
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


## The size of a flow line of parts `sizes`, `gap` apart, at most `max_w` wide
## (flow_lines()), its lines `v_gap` apart: as wide as its widest line. Pure.
static func flow_size(sizes: Array[Vector2], max_w: float, gap: float, v_gap: float) -> Vector2:
	var lines: Array[int] = flow_lines(_widths_of(sizes), max_w, gap)
	var widest: float = 0.0
	var total: float = 0.0
	var line_w: float = 0.0
	var line_h: float = 0.0
	for index: int in sizes.size():
		if index > 0 and lines[index] != lines[index - 1]:
			total += line_h + v_gap
			line_w = 0.0
			line_h = 0.0
		line_w += sizes[index].x + (gap if line_w > 0.0 else 0.0)
		line_h = maxf(line_h, sizes[index].y)
		widest = maxf(widest, line_w)
	return Vector2(widest, total + line_h).ceil()


## Where the lines of that flow line end, from its top; `inner`: the place in
## `sizes` of a part with more than one line of its own -> where its first one
## ends in it, where nothing beside it goes on below that. Pure.
static func flow_ends(sizes: Array[Vector2], max_w: float, gap: float, v_gap: float, inner: Dictionary = {}) -> Array[float]:
	var lines: Array[int] = flow_lines(_widths_of(sizes), max_w, gap)
	var ends: Array[float] = []
	var top: float = 0.0
	var from: int = 0
	while from < sizes.size():
		var to: int = from
		var high: float = 0.0
		while to < sizes.size() and lines[to] == lines[from]:
			high = maxf(high, sizes[to].y)
			to += 1
		for index: int in range(from, to):
			var end: float = float(inner.get(index, high))
			var beside: bool = false
			for other: int in range(from, to):
				beside = beside or (other != index and sizes[other].y > end)
			if end < high and not beside:
				ends.append(top + end)
		ends.append(top + high)
		top += high + v_gap
		from = to
	return ends


## The number of lines flow_lines() makes of `sizes`. Pure.
static func line_count(sizes: Array[Vector2], max_w: float, gap: float) -> int:
	return 0 if sizes.is_empty() else flow_lines(_widths_of(sizes), max_w, gap)[sizes.size() - 1] + 1


static func _widths_of(sizes: Array[Vector2]) -> Array[float]:
	var widths: Array[float] = []
	for size_of: Vector2 in sizes:
		widths.append(size_of.x)
	return widths


## The lines `text` takes in `font` at `px` in a column `width` wide; 0 where
## a word of it is wider than that (it would be broken inside). Pure.
static func title_lines(text: String, font: Font, px: int, width: float) -> int:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= width:
		return 1
	for word: String in text.split(" ", false):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > width:
			return 0
	return BalancedText.line_count(text, font, px, width)


## LINE BREAKS (pure): the name `text` broken after its colon ("Level 6:" over
## "Add Up") where each half stands on one line `width` px wide in `font` at
## `px`; else `text` as it is.
static func name_broken(text: String, font: Font, px: int, width: float) -> String:
	var colon: int = text.find(": ")
	if colon < 0:
		return text
	var halves: PackedStringArray = [text.left(colon + 1), text.substr(colon + 2)]
	for half: String in halves:
		if font.get_string_size(half, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > width:
			return text
	return "\n".join(halves)


## How the level's name stands whole in a box `width` x `height` px (E4,
## pure): `full` ("Level 25: Hold Equilibrium") or `short` ("Lv 25: ...") in
## `font`, on one to three lines, in the type `wanted_px` or smaller, never
## under UiStyle.MIN_TEXT_PX. Of what fits it takes what reads largest: a
## type's worth is its size, times SHORT_NAME for the short form, times
## `two_lines` (0-1) for a second line and THREE_LINES more for a third.
## Returns &"text", &"written" (the same with its line break, name_broken()),
## &"px", &"lines", &"size" (the block, balanced on several lines), &"rank"
## (0: the full name in the wanted type on one line; more is smaller) and
## &"fits" (false: nothing fits, the short form in the least type on the
## lines it needs).
static func title_fit(full: String, short: String, font: Font, wanted_px: int, width: float, height: float, two_lines: float) -> Dictionary:
	var top: int = maxi(wanted_px, UiStyle.MIN_TEXT_PX)
	var best: Array = []
	var best_worth: float = 0.0
	for px: int in range(top, UiStyle.MIN_TEXT_PX - 1, -1):
		for text: String in [full, short]:
			var lines: int = title_lines(text, font, px, width)
			if lines < 1 or lines > 3 or ceilf(font.get_height(px)) * float(lines) > height + 0.5:
				continue
			var worth: float = float(px) * (1.0 if text == full else SHORT_NAME)
			worth *= 1.0 if lines == 1 else (two_lines if lines == 2 else two_lines * THREE_LINES)
			if worth > best_worth:
				best_worth = worth
				best = [text, px, lines]
	var fits: bool = not best.is_empty()
	if not fits:
		best = [short, UiStyle.MIN_TEXT_PX, maxi(1, BalancedText.line_count(short, font, UiStyle.MIN_TEXT_PX, maxf(1.0, width)))]
	var shown: String = best[0]
	var shown_px: int = best[1]
	var written: String = name_broken(shown, font, shown_px, width) if int(best[2]) == 2 else shown
	var block_w: float = 0.0
	if int(best[2]) > 1 and written == shown:
		block_w = BalancedText.balanced_width(shown, font, shown_px, width)
	else:
		# Measured by its halves: after a hard break the engine lets one long
		# word stand out of a narrower box instead of counting a line for it.
		for line: String in written.split("\n"):
			block_w = maxf(block_w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, shown_px).x)
	return {
		&"text": shown, &"written": written, &"px": shown_px, &"lines": best[2],
		&"size": Vector2(minf(ceilf(block_w) + 2.0, maxf(1.0, width)), ceilf(font.get_height(shown_px)) * float(best[2])),
		&"rank": roundi(100.0 * (1.0 - best_worth / float(top))), &"fits": fits,
	}


## Shows Pulse's face for the mode: the play triangle and "Pulse" while
## planning, the skip sign and "Skip" during the replay, each in its own type
## (_fit_pulse()) or without its word where it has no room (_pulse_bare /
## _skip_bare, PULSE WORD).
func _show_pulse_face() -> void:
	if pulse_button == null:
		return
	var replay: bool = _mode == MODE_REPLAY
	var bare: bool = _skip_bare if replay else _pulse_bare
	var px: int = _skip_px if replay else _pulse_px
	if bare or px <= 0:
		# The icon alone takes its side from the type too.
		px = UiStyle.type_px_at(&"heading", float(_plan.get(&"control_scale", ThemePalette.font_scale())))
	if pulse_button.get_theme_font_size(&"font_size") != px:
		pulse_button.add_theme_font_size_override(&"font_size", px)
	HudIcons.set_icon(pulse_button, &"skip" if replay else &"play")
	HudIcons.set_word(pulse_button, "" if bare else (I18n.t("Skip") if replay else I18n.t("Pulse")))
	if pulse_word_shown() != _pulse_word_was:
		_pulse_word_was = pulse_word_shown()
		pulse_word_changed.emit()


## True while Pulse shows its word while planning ("Pulse" beside the play
## triangle); false where it has no room for it, and the button shows only the
## triangle and the time, so a written line that sends the player to pulse
## names what is there instead ("Now tap the Observer to pulse.", short
## "Tap the triangle."; OBSERVER TAP in game_board.gd).
func pulse_word_shown() -> bool:
	return not _pulse_bare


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
	if _pulse_glow == null or pulse_button.disabled or _mode != MODE_PLAN or _pulse_quiet:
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
	# A press of the rewind control or a tile is down: the re-fit waits for its
	# release (REWIND in the header), or the control would slide from
	# under the pointer and the hold would stop counting.
	if not _plan.is_empty() and (_keep_rewind_put() or _keep_tray_put()):
		return
	var view: Vector2 = _view_size()
	if view.x < 1.0 or view.y < 1.0:
		return
	_laying_out = true
	_fits.clear()
	var form: StringName = _plan_form()
	var fs: float = ThemePalette.font_scale()
	var plan: Dictionary = BoardLayout.plan(view, form, _grid_cells, _level_number, fs, _measure_parts(view, form, fs))
	if I18n.is_rtl():
		plan = BoardLayout.mirrored(plan, view.x)
	_plan = plan
	_plan_for = view
	_apply_plan(plan, view, form, fs)
	_share_count_baseline()
	_fit_wait_chip()
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var area: Rect2 = Rect2()
	if rects.has(&"board"):
		# The plan's margin: upright it may have given way (board_margins).
		area = (rects[&"board"] as Rect2).grow(float(plan.get(&"margin", 0.0)))
	var need: float = 0.0
	if (plan.get(&"steps", []) as Array).has(&"page_scroll"):
		for id: Variant in rects:
			need = maxf(need, (rects[id] as Rect2).end.y)
		need += _stacked_edge(form)
	_page_need = ceilf(need)
	_laying_out = false
	_note_focus_order()
	if not area.is_equal_approx(_board_area):
		_board_area = area
		if notify:
			board_area_changed.emit()


## The stacked arrangement's edge from the view's sides for `form` (the
## sideways form's too, when its wings were refused), and the width between
## the two (BoardLayout STACKED).
static func _stacked_edge(form: StringName) -> float:
	return float(BoardLayout.EDGE_UPRIGHT if form == UiStyle.FORM_UPRIGHT else BoardLayout.EDGE)


static func _stacked_inner(view: Vector2, form: StringName) -> float:
	return view.x - 2.0 * _stacked_edge(form)


# --- measuring -------------------------------------------------------------

## LAYOUT: what BoardLayout.plan() is given (see its INPUT).
func _measure_parts(view: Vector2, form: StringName, fs: float) -> Dictionary:
	var inner: float = _stacked_inner(view, form)
	var count: Dictionary = _count_fit(inner)
	var line: float = _status_line_height()
	var help_w: float = minf(inner, roundf(float(HELP_MAX_W) * fs))
	var parts: Dictionary = {
		&"level_line": _level_fit(inner, INF, TWO_LINES_ALONE)[&"size"],
		&"count_line": count[&"size"],
		&"pane_least": count[&"row"],
		&"count_ends": count[&"ends"],
		&"combo_line": _combo_size(inner),
		&"combo_ends": combo_goals.line_ends(inner) if combo_goals.visible else ([] as Array[float]),
		&"help": Vector2(help_w, line * float(BoardLayout.HELP_LINES_LEAST)),
		# One line, but never lower than two in the smallest type.
		&"help_one": Vector2(help_w, maxf(line, 2.0 * _status_line_height(UiStyle.MIN_TEXT_PX))),
		&"controls": _measure_controls.bind(view, form),
		&"corner_text": _corner_text,
	}
	if form != UiStyle.FORM_UPRIGHT:
		parts[&"wing_info"] = _wing_info.bind(form, fs)
		parts[&"wing_controls"] = _measure_wing_controls
	if pulse_button.visible:
		parts[&"pulse"] = pulse_button.custom_minimum_size.max(Vector2.ONE)
	if entropy_gauge.visible:
		parts[&"gauge"] = entropy_gauge.strip_size(inner)
		parts[&"gauge_tall"] = entropy_gauge.tall_size(inner)
	if _key_line_wanted:
		parts[&"key_line"] = _key_line_size(inner)
	return parts


## The level's name in a box `width` x `height` (title_fit()), in the theme's
## type for it.
func _level_fit(width: float, height: float, two_lines: float) -> Dictionary:
	var key: String = "level %.0f %.0f %.2f" % [floorf(width), minf(height, 100000.0), two_lines]
	if not _fits.has(key):
		var variation: StringName = _level_label.theme_type_variation
		var full: String = _level_label.text
		var short: String = full
		if _level_number > 0:
			full = I18n.t(LEVEL_PREFIX_FULL) % [_level_number, _level_name]
			short = I18n.t(LEVEL_PREFIX_SHORT) % [_level_number, _level_name]
		var theme_now: Theme = UiStyle.theme()
		_fits[key] = title_fit(full, short, theme_now.get_font(&"font", variation), theme_now.get_font_size(&"font_size", variation), floorf(width), height, two_lines)
	return _fits[key]


func _count_parts() -> Array[Control]:
	return [wave_indicator, observers_readout, score_display, par_chip] as Array[Control]


## The count line's parts, in order, at most `max_w` wide (CountLine in the
## header): &"parts" (Array[Control]) with their &"sizes", the par chip's
## &"form" and place (THE PIECE COUNT: where the line has the fewest lines,
## written out in full before it is shortened, as near the score as it
## stands, never before the wave readout), the whole line's &"size" and the
## height of its first &"row". &"observers_word": the Observers readout has
## the name of what it counts, where that makes the line no higher.
## &"chip_word": it has the room for the word of its waiting chips in every
## state, where that makes the line no higher, and always `in_wing`, where a
## row costs the board nothing. In a wing the line leads, so its box needs no
## room for THE SCORE'S ROOM.
func _count_fit(max_w: float, in_wing: bool = false) -> Dictionary:
	var key: String = "count %.0f%s" % [floorf(max_w), " wing" if in_wing else ""]
	if _fits.has(key):
		return _fits[key]
	var fit: Dictionary = _count_line_of(max_w, true, in_wing)
	if not in_wing and ObserversReadout.has_waiting(_zones):
		var bare: Dictionary = _count_line_of(max_w, false, in_wing)
		if (bare[&"size"] as Vector2).y < (fit[&"size"] as Vector2).y:
			fit = bare
	_fits[key] = fit
	return fit


## _count_fit() with the room for the waiting chips' word, or without it: then
## the readout has what is left over on its line, for the word while it fits.
func _count_line_of(max_w: float, chip_word: bool, in_wing: bool) -> Dictionary:
	var gap: float = float(count_gap())
	var parts: Array[Control] = []
	var sizes: Array[Vector2] = []
	for part: Control in [wave_indicator, observers_readout, score_display] as Array[Control]:
		if not part.visible:
			continue
		var part_size: Vector2 = observers_readout.room_size(max_w, false, chip_word) if part == observers_readout else part.call(&"strip_size", max_w)
		part_size = part_size.ceil()
		if part_size.x > 0.0 and part_size.y > 0.0:
			parts.append(part)
			sizes.append(Vector2(minf(part_size.x, max_w), part_size.y))
	var form: int = ParChip.FORM_FULL
	if par_chip.visible and par_chip.width_for(ParChip.FORM_SHORT) > 0.0:
		var last: int = sizes.size() - (1 if parts.has(score_display) else 0)
		var choices: Array[Dictionary] = par_chip.choices(max_w)
		var chips: Array[Vector2] = []
		for choice: Dictionary in choices:
			chips.append(choice[&"size"])
		var best: Vector2i = count_place(chips, sizes, last, max_w, gap)
		form = choices[best.x][&"form"]
		parts.insert(best.y, par_chip)
		sizes.insert(best.y, chips[best.x])
	var worded: bool = false
	var at_observers: int = parts.find(observers_readout)
	if at_observers >= 0:
		var with_word: Array[Vector2] = sizes.duplicate()
		with_word[at_observers] = observers_readout.room_size(max_w, true, chip_word).ceil()
		if flow_size(with_word, max_w, gap, float(HEADER_LINE_GAP)).y <= flow_size(sizes, max_w, gap, float(HEADER_LINE_GAP)).y:
			worded = with_word[at_observers].x > sizes[at_observers].x or observers_readout.fits_word(sizes[at_observers].x)
			sizes = with_word
		if not chip_word:
			var own: float = sizes[at_observers].x
			var most: float = ceilf(observers_readout.room_size(max_w, false, true).x)
			sizes[at_observers].x = maxf(own, minf(most, own + line_spare(sizes, at_observers, max_w, gap)))
	var row: float = 0.0
	var on_line: Array[int] = flow_lines(_widths_of(sizes), max_w, gap)
	for index: int in sizes.size():
		if on_line[index] == 0:
			row = maxf(row, sizes[index].y)
	var inner: Dictionary = {}
	var box: Vector2 = flow_size(sizes, max_w, gap, float(HEADER_LINE_GAP))
	var at_score: int = parts.find(score_display)
	if at_score >= 0:
		inner[at_score] = score_display.first_line(max_w)
		if not in_wing and on_line.max() > 0:
			# THE SCORE'S ROOM: the score's row moves inside this box.
			var row_w: float = max_w - line_spare(sizes, at_score, max_w, gap)
			box.x = maxf(box.x, row_w + 2.0 * ink_shift(score_display.trailing_room(sizes[at_score].x), (max_w - row_w) * 0.5))
	return {
		&"parts": parts, &"sizes": sizes, &"form": form, &"row": row, &"observers_word": worded, &"chip_word": chip_word,
		&"size": box,
		&"ends": flow_ends(sizes, max_w, gap, float(HEADER_LINE_GAP), inner),
	}


## What is left over on the line of part `at`, in a flow of `sizes` at most
## `max_w` wide, `gap` apart (whole pixels). Pure.
static func line_spare(sizes: Array[Vector2], at: int, max_w: float, gap: float) -> float:
	var on_line: Array[int] = flow_lines(_widths_of(sizes), max_w, gap)
	var used: float = -gap
	for index: int in sizes.size():
		if on_line[index] == on_line[at]:
			used += gap + sizes[index].x
	return maxf(0.0, floorf(max_w - used))


## The gap between the parts of the count line: it grows with the letters, or
## "0/1" and "0 · best 5" beside it would read as one count.
static func count_gap() -> int:
	return maxi(HEADER_GAP, UiStyle.px(HEADER_GAP))


## THE PIECE COUNT's place in a line of parts `sizes` at most `max_w` wide,
## `gap` apart: the first of its sizes `chips` that gives the line the fewest
## lines, as near before the part `last` as it stands, never first. (index in
## `chips`, index in the line). Pure.
static func count_place(chips: Array[Vector2], sizes: Array[Vector2], last: int, max_w: float, gap: float) -> Vector2i:
	var best: Vector2i = Vector2i(0, last)
	var fewest: int = 0
	for index: int in chips.size():
		for at: int in range(last, mini(1, sizes.size()) - 1, -1):
			var trial: Array[Vector2] = sizes.duplicate()
			trial.insert(at, chips[index])
			var lines: int = line_count(trial, max_w, gap)
			if fewest == 0 or lines < fewest:
				fewest = lines
				best = Vector2i(index, at)
	return best


## The needed combos in a line at most `max_w` wide; zero on a level with none.
func _combo_size(max_w: float) -> Vector2:
	return (combo_goals.strip_size(max_w) as Vector2).ceil() if combo_goals.visible else Vector2.ZERO


## The plan's &"corner_text": the level's name, and under it the needed
## combos, in the corner row's free span.
func _corner_text(width: float, height: float, with_combos: bool) -> Dictionary:
	var combo: Vector2 = _combo_size(width) if with_combos else Vector2.ZERO
	if width < 1.0 or (with_combos and combo == Vector2.ZERO):
		return {}
	var fit: Dictionary = _level_fit(width, height - combo.y, TWO_LINES_BESIDE)
	if not bool(fit[&"fits"]):
		return {}
	var out: Dictionary = {&"level": fit[&"size"], &"rank": fit[&"rank"]}
	if with_combos:
		out[&"combo"] = combo
	return out


## The height the level's name may take beside Levels in a wing: as high as
## the round button, or a little higher.
static func _wing_name_height(form: StringName, fs: float) -> float:
	return WING_NAME_H * (1.0 if form == UiStyle.FORM_SIDEWAYS else maxf(1.0, fs))


## The plan's &"wing_info": what is read, in a leading wing `width` wide with
## Levels `levels_width` wide in its corner and the level's name at most
## `name_height` high beside it.
func _wing_info(width: float, levels_width: float, name_height: float, form: StringName, fs: float) -> Dictionary:
	var name_w: float = maxf(1.0, width - levels_width - float(BoardLayout.GAP_TIGHT))
	var fit: Dictionary = _level_fit(name_w, minf(name_height, _wing_name_height(form, fs)), TWO_LINES_BESIDE)
	var count: Dictionary = _count_fit(width, true)
	return {
		&"level_line": Vector2(name_w, (fit[&"size"] as Vector2).y), &"rank": fit[&"rank"],
		&"help_line": _status_line_height(), &"help_least": _help_least,
		&"count_line": count[&"size"], &"pane_least": count[&"row"],
		&"combo_line": _combo_size(width),
		&"gauge": Vector2(width, entropy_gauge.strip_size(width).y) if entropy_gauge.visible else Vector2.ZERO,
		&"gauge_tall": Vector2(width, entropy_gauge.tall_size(width).y) if entropy_gauge.visible else Vector2.ZERO,
	}


## The gap between the buttons of a row at most `max_w` wide (pure): ROW_GAP,
## or less, never under BoardLayout.GAP_LEAST, where that saves the row a
## line. `sizes` (gap: float) -> Array[Vector2] gives the row's parts.
static func row_gap(sizes: Callable, max_w: float) -> float:
	var least: float = float(BoardLayout.GAP_LEAST)
	var fewest: int = line_count(sizes.call(least), max_w, least)
	var gap: float = float(ROW_GAP)
	while gap > least and line_count(sizes.call(gap), max_w, gap) > fewest:
		gap -= 1.0
	return gap


## The button row at most `max_w` wide: &"size", and &"gap" between its
## buttons (row_gap()), which _put_buttons() gives the row and the rewind pair.
func _button_flow(control_scale: float, words: int, wings: bool, max_w: float) -> Dictionary:
	var gap: float = row_gap(func(at: float) -> Array[Vector2]: return _button_sizes(control_scale, words, wings, at), max_w)
	return {&"size": flow_size(_button_sizes(control_scale, words, wings, gap), max_w, gap, float(ROW_GAP)), &"gap": gap}


## The sizes of the button row's shown parts, in its order, at a control scale:
## the rewind buttons (`gap` apart) first (stacked) or last (`wings`); the
## small words by `words` (BoardLayout.WORDS_*).
func _button_sizes(control_scale: float, words: int, wings: bool, gap: float = float(ROW_GAP)) -> Array[Vector2]:
	var sizes: Array[Vector2] = []
	var main: bool = words >= BoardLayout.WORDS_MAIN
	var every: bool = words >= BoardLayout.WORDS_ALL
	if hint_button.visible:
		sizes.append(HudIcons.pill_size(I18n.t("Hint") if main else "", control_scale))
	if tutorial_button.visible:
		sizes.append(HudIcons.pill_size(I18n.t("Tutorial") if main else "", control_scale))
	if restart_button.visible:
		sizes.append(HudIcons.pill_size(I18n.t("Restart") if main else "", control_scale))
	if mistakes_button.visible:
		sizes.append(HudIcons.pill_size(I18n.t("Notes") if main else "", control_scale))
	if rewind_control.visible:
		var one_wave: Vector2 = RewindControl.size_at(control_scale, words >= BoardLayout.WORDS_NONE)
		var to_first: Vector2 = HudIcons.pill_size(I18n.t(RewindControl.FIRST_WORD) if every else "", control_scale)
		var both: Vector2 = Vector2(one_wave.x + gap + to_first.x, maxf(one_wave.y, to_first.y))
		sizes.insert(sizes.size() if wings else 0, both)
	return sizes


## The language button's size at a control scale; zero while it is hidden.
func _flag_size(control_scale: float) -> Vector2:
	return LanguagePicker.opener_size(control_scale) if language_picker.visible else Vector2.ZERO


## The least width of the tray's row: every tile a finger's target.
static func _tray_least(count: int) -> float:
	return UiStyle.SIZE_TARGET * float(count) + float(OperatorTray.SEPARATION_LEAST * maxi(0, count - 1))


## The least Pulse upright: with its word, or without it where the tiles
## would then have no room beside it.
func _pulse_least(control_scale: float, view: Vector2) -> Vector2:
	var worded: Vector2 = PulseFace.pulse_size(I18n.t("Pulse"), control_scale, pulse_face.has_time())
	if _tray_least(operator_tray.shown_count()) <= BoardLayout.tray_room(view.x, control_scale, worded.x):
		return worded
	return PulseFace.pulse_size("", control_scale, pulse_face.has_time())


## The tiles upright (OperatorTray.row_for()): in the room beside Pulse where
## that holds them all, else across the view; `low`: as low as Pulse.
func _tray_row(control_scale: float, low: bool, view: Vector2, form: StringName) -> Dictionary:
	var count: int = operator_tray.shown_count()
	var room: float = _stacked_inner(view, form)
	if pulse_button.visible:
		var beside: float = BoardLayout.tray_room(view.x, control_scale, _pulse_least(control_scale, view).x)
		if _tray_least(count) <= beside:
			room = beside
	return OperatorTray.row_for(count, control_scale, room, roundf(float(BoardLayout.TRAY_TILE) * control_scale) if low else 0.0)


## The landscape control row beside Pulse, at most the inner width: &"size",
## and in it &"tray" and &"buttons" (Rect2, left to right; the tray first).
## One line where it fits; else the lower of the buttons wrapped beside the
## tray and the tray over the buttons.
func _row_block(control_scale: float, words: int, view: Vector2) -> Dictionary:
	var gap: float = float(ROW_GAP)
	var room: float = _stacked_inner(view, UiStyle.FORM_LANDSCAPE)
	if pulse_button.visible:
		room -= float(BoardLayout.ROW_PULSE_GAP) + roundf(float(BoardLayout.PULSE_MAX_W) * control_scale)
	var count: int = operator_tray.shown_count()
	var tray: Vector2 = OperatorTray.row_for(count, control_scale, room)[&"size"] if count > 0 else Vector2.ZERO
	var tray_w: float = tray.x + gap if count > 0 else 0.0
	var beside: Vector2 = _button_flow(control_scale, words, false, room - tray_w)[&"size"]
	if tray_w + beside.x <= room + 0.001:
		var under: Vector2 = _button_flow(control_scale, words, false, room)[&"size"]
		if count == 0 or maxf(tray.y, beside.y) <= tray.y + gap + under.y:
			var tall: float = maxf(tray.y, beside.y)
			return {
				&"size": Vector2(tray_w + beside.x, tall),
				&"tray": Rect2(Vector2(0.0, floorf((tall - tray.y) * 0.5)), tray),
				&"buttons": Rect2(Vector2(tray_w, floorf((tall - beside.y) * 0.5)), beside),
			}
	var wrapped: Vector2 = _button_flow(control_scale, words, false, room)[&"size"]
	var wide: float = maxf(tray.x, wrapped.x)
	return {
		&"size": Vector2(wide, tray.y + gap + wrapped.y),
		&"tray": Rect2(Vector2(floorf((wide - tray.x) * 0.5), 0.0), tray),
		&"buttons": Rect2(Vector2(floorf((wide - wrapped.x) * 0.5), tray.y + gap), wrapped),
	}


## The plan's &"controls": what is pressed, at a control scale and with these
## words.
func _measure_controls(control_scale: float, corner_words: bool, row_words: int, view: Vector2, form: StringName) -> Dictionary:
	var out: Dictionary = {
		&"levels": HudIcons.pill_size(I18n.t("Levels") if corner_words else "", control_scale),
		&"settings": HudIcons.pill_size(I18n.t("Settings") if corner_words else "", control_scale),
		&"corners": _flag_size(control_scale),
	}
	if form != UiStyle.FORM_UPRIGHT:
		out[&"row"] = _row_block(control_scale, row_words, view)[&"size"]
		return out
	out[&"row_upright"] = _button_flow(control_scale, row_words, false, _stacked_inner(view, form))[&"size"]
	if operator_tray.shown_count() > 0:
		out[&"tray"] = _tray_row(control_scale, false, view, form)[&"size"]
		out[&"tray_low"] = _tray_row(control_scale, true, view, form)[&"size"]
	if pulse_button.visible:
		out[&"pulse_least"] = _pulse_least(control_scale, view)
	return out


## The plan's &"wing_controls": the trailing wing at a control scale, at most
## `room` wide. It would like the width at which the tiles are at their own
## size, Hint, Tutorial, Restart and Notes share a line and Settings keeps its
## word beside the flag, as far as `room` gives it.
func _measure_wing_controls(control_scale: float, words: int, room: float) -> Dictionary:
	var gap: float = float(ROW_GAP)
	var count: int = operator_tray.shown_count()
	var flag: Vector2 = _flag_size(control_scale)
	var flag_w: float = float(BoardLayout.GAP_TIGHT) + flag.x if flag.x > 0.0 else 0.0
	var sizes: Array[Vector2] = _button_sizes(control_scale, words, true)
	var tray: Vector2 = OperatorTray.row_for(count, control_scale)[&"size"] if count > 0 else Vector2.ZERO
	var pulse: Vector2 = Vector2.ZERO
	var least: float = maxf(HudIcons.pill_size("", control_scale).x + flag_w, _tray_least(count))
	if pulse_button.visible:
		pulse = PulseFace.pulse_size(I18n.t("Pulse"), control_scale, pulse_face.has_time())
		least = maxf(least, PulseFace.pulse_size("", control_scale, pulse_face.has_time()).x)
	for button_size: Vector2 in sizes:
		least = maxf(least, button_size.x)
	var most: float = maxf(float(BoardLayout.WING_W), room)
	var round_ones: Array[Vector2] = sizes.slice(0, sizes.size() - 1) if rewind_control.visible else sizes
	var width: float = maxf(maxf(float(BoardLayout.WING_W), least), maxf(tray.x, pulse.x))
	for like: float in [flow_size(round_ones, INF, gap, gap).x, HudIcons.pill_size(I18n.t("Settings"), control_scale).x + flag_w]:
		if like <= most:
			width = maxf(width, like)
	width = clampf(ceilf(width), float(BoardLayout.WING_W), most)
	var out: Dictionary = {&"width": least, &"want": width, &"row": _button_flow(control_scale, words, true, width)[&"size"]}
	if count > 0:
		out[&"tray"] = tray
		out[&"tray_least"] = maxf(UiStyle.SIZE_TARGET, roundf(WING_TILE_H * control_scale))
	if pulse != Vector2.ZERO:
		var pulse_least: float = maxf(roundf(WING_PULSE_H * control_scale), pulse.y)
		out[&"pulse"] = Vector2(width, maxf(roundf(float(BoardLayout.TRAY_TILE) * control_scale), pulse_least))
		out[&"pulse_least"] = pulse_least
	return out


## ONE BASELINE for the parts of the count line that stand side by side: the
## score's where the score is among them; else the lowest of their own first
## lines, so a smaller type and a readout on two lines write on one line with
## what is beside them (src/ui/row_baseline.gd).
func _share_count_baseline() -> void:
	var readouts: Array[Control] = [wave_indicator, observers_readout, par_chip]
	for part: Control in readouts:
		var baseline: float = 0.0
		if score_display.visible and absf(score_display.position.y - part.position.y) < 1.0:
			baseline = score_display.text_baseline()
		else:
			for other: Control in readouts:
				if other.visible and absf(other.position.y - part.position.y) < 1.0:
					baseline = maxf(baseline, float(other.call(&"own_baseline")))
		part.set(&"row_baseline", baseline)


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


# --- placing ---------------------------------------------------------------

## LAYOUT: puts every part in its rect of `plan` (a part with no rect is
## hidden when the HUD owns its visibility: the header lines, the key line).
func _apply_plan(plan: Dictionary, view: Vector2, form: StringName, fs: float) -> void:
	var wings: bool = StringName(plan.get(&"arrangement", &"")) == BoardLayout.WINGS
	var rects: Dictionary = plan.get(&"wing_parts" if wings else &"rects", {}) as Dictionary
	_arrange(wings)
	_size_controls(float(plan.get(&"control_scale", fs)), bool(plan.get(&"corner_words", false)), int(plan.get(&"row_words", BoardLayout.WORDS_NONE)))
	_put(menu_button, rects.get(&"levels"))
	_put(settings_button, rects.get(&"settings"))
	_put(language_picker, rects.get(&"flag"))
	_place_name(plan, rects, view, form, fs)
	_place_pane(plan, rects)
	var line_w: float = _stacked_inner(view, form)
	if wings:
		line_w = ((plan[&"rects"] as Dictionary)[&"wing_left"] as Rect2).size.x
	_place_count_line(rects.get(&"count_line"), line_w)
	_place_combo_line(rects.get(&"combo_line"))
	_put_part(entropy_gauge, rects.get(&"gauge"))
	_keep_pane(plan)
	_help_home = rects.get(&"help", Rect2())
	_fit_help_text()
	_place_controls(plan, rects, view, form)
	_fit_pulse(rects.get(&"pulse"), float(plan.get(&"control_scale", fs)))
	var lined: bool = not wings and _key_line_wanted and rects.has(&"key_line")
	key_line.visible = lined and not _lesson_open
	if lined:
		_put(key_line, rects[&"key_line"])


## THE CONTROLS' OWN SCALE: gives every control its scale and the round
## buttons their small words (E5).
func _size_controls(control_scale: float, corner_words: bool, row_words: int) -> void:
	var main: bool = row_words >= BoardLayout.WORDS_MAIN
	HudIcons.set_pill(menu_button, I18n.t("Levels") if corner_words else "", control_scale)
	HudIcons.set_pill(settings_button, I18n.t("Settings") if corner_words else "", control_scale)
	HudIcons.set_pill(hint_button, I18n.t("Hint") if main else "", control_scale)
	HudIcons.set_pill(tutorial_button, I18n.t("Tutorial") if main else "", control_scale)
	HudIcons.set_pill(restart_button, I18n.t("Restart") if main else "", control_scale)
	HudIcons.set_pill(mistakes_button, I18n.t("Notes") if main else "", control_scale)
	language_picker.control_scale = control_scale
	pulse_face.control_scale = control_scale
	pulse_face.refresh()


## The level's name in its rect: worked out with the arguments the plan had
## for that place (beside Levels in a wing, in the corner row, on a line of
## its own).
func _place_name(plan: Dictionary, rects: Dictionary, view: Vector2, form: StringName, fs: float) -> void:
	_level_label.visible = rects.has(&"level_line")
	if not _level_label.visible:
		return
	var box: Rect2 = rects[&"level_line"]
	var steps: Array = plan.get(&"steps", []) as Array
	var fit: Dictionary = {}
	if _wings:
		fit = _level_fit(box.size.x, minf(float(plan.get(&"name_height", INF)), _wing_name_height(form, fs)), TWO_LINES_BESIDE)
	elif steps.has(&"level_line_in_corners"):
		var levels: Rect2 = rects[&"levels"]
		var other: Rect2 = rects.get(&"flag", rects[&"settings"])
		var left: Rect2 = levels if levels.position.x < other.position.x else other
		var right: Rect2 = other if left == levels else levels
		var combo: float = (rects[&"combo_line"] as Rect2).size.y if steps.has(&"combo_in_corners") else 0.0
		var tall: float = maxf(levels.size.y, (rects[&"settings"] as Rect2).size.y) + 2.0 * BoardLayout.NAME_OVERHANG
		fit = _level_fit(right.position.x - left.end.x - 2.0 * float(BoardLayout.GAP_TIGHT), tall - combo, TWO_LINES_BESIDE)
	else:
		fit = _level_fit(_stacked_inner(view, form), INF, TWO_LINES_ALONE)
	var lines: int = int(fit[&"lines"])
	_level_label.text = String(fit[&"written"])
	if _level_label.get_theme_font_size(&"font_size") != int(fit[&"px"]):
		_level_label.add_theme_font_size_override(&"font_size", int(fit[&"px"]))
	_level_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if lines > 1 else TextServer.AUTOWRAP_OFF
	_level_label.max_lines_visible = lines if lines > 1 else -1
	_put(_level_label, box)


## The count line in its rect, its parts in the order, the form and the
## widths they were measured with at `max_w` (_count_fit()).
func _place_count_line(rect: Variant, max_w: float) -> void:
	_count_line.visible = rect is Rect2
	if not _count_line.visible:
		return
	if _count_line.get_theme_constant(&"h_separation") != count_gap():
		_count_line.add_theme_constant_override(&"h_separation", count_gap())
	var fit: Dictionary = _count_fit(max_w, _wings)
	_pane_row = float(fit[&"row"])
	var parts: Array[Control] = fit[&"parts"]
	var sizes: Array[Vector2] = fit[&"sizes"]
	par_chip.set_form(int(fit[&"form"]))
	observers_readout.set_worded(bool(fit[&"observers_word"]), bool(fit[&"chip_word"]))
	for index: int in parts.size():
		# The height follows the width in every part but the wave readout,
		# which would set its own only after it was laid out.
		var least: Vector2 = Vector2(sizes[index].x, sizes[index].y if parts[index] == wave_indicator else parts[index].custom_minimum_size.y)
		if not parts[index].custom_minimum_size.is_equal_approx(least):
			parts[index].custom_minimum_size = least
		if parts[index].get_index() != index:
			_count_line.move_child(parts[index], index)
	_put_part(_count_line, rect)
	_count_line_x = _count_line.position.x
	_count_line_shift = 0.0
	# THE SCORE'S ROOM: the line's place bounds its move, so it is sorted
	# (and balanced) again where it now stands.
	_count_line.queue_sort()


func _place_combo_line(rect: Variant) -> void:
	_combo_line.visible = rect is Rect2
	if not _combo_line.visible:
		return
	var least: Vector2 = (rect as Rect2).size.ceil()
	if not combo_goals.custom_minimum_size.is_equal_approx(least):
		combo_goals.custom_minimum_size = least
	_put_part(_combo_line, rect)


## The tiles and the button row in their rects.
func _place_controls(plan: Dictionary, rects: Dictionary, view: Vector2, form: StringName) -> void:
	var control_scale: float = float(plan.get(&"control_scale", 1.0))
	var words: int = int(plan.get(&"row_words", BoardLayout.WORDS_NONE))
	if _wings:
		if rects.has(&"tray"):
			# The tiles take the height the wing has for them and stand at its
			# trailing end, under Settings.
			var room: Rect2 = rects[&"tray"]
			var row: Dictionary = OperatorTray.row_for(operator_tray.shown_count(), control_scale, room.size.x, room.size.y)
			var tray: Vector2 = row[&"size"]
			_put_tiles(row, Rect2(room.position.x if I18n.is_rtl() else room.end.x - tray.x, room.position.y, tray.x, tray.y))
		_put_buttons(rects.get(&"row"), control_scale, words)
		return
	var holds: Dictionary = plan.get(&"row_holds", {}) as Dictionary
	for id: StringName in [&"row", &"row_2", &"row_3"] as Array[StringName]:
		if not rects.has(id):
			continue
		var at: Rect2 = rects[id]
		match StringName(holds.get(id, &"all")):
			&"tray":
				_put_tiles(_tray_row(control_scale, (plan.get(&"steps", []) as Array).has(&"tray_low"), view, form), at)
			&"buttons":
				_put_buttons(at, control_scale, words)
			_:
				var block: Dictionary = _row_block(control_scale, words, view)
				var tray: Rect2 = block[&"tray"]
				var buttons: Rect2 = block[&"buttons"]
				if I18n.is_rtl():
					# The plan's rects are mirrored; what is inside this one is not.
					tray.position.x = at.size.x - tray.end.x
					buttons.position.x = at.size.x - buttons.end.x
				if tray.size.x > 0.0:
					_put_tiles(OperatorTray.row_for(operator_tray.shown_count(), control_scale, tray.size.x), Rect2(at.position + tray.position, tray.size))
				_put_buttons(Rect2(at.position + buttons.position, buttons.size), control_scale, words)


## The button row in `rect`, with the gap it was measured with.
func _put_buttons(rect: Variant, control_scale: float, words: int) -> void:
	if rect is Rect2:
		var gap: int = int(_button_flow(control_scale, words, _wings, (rect as Rect2).size.x)[&"gap"])
		if gap != _button_row.get_theme_constant(&"h_separation"):
			_button_row.add_theme_constant_override(&"h_separation", gap)
		rewind_control.set_controls(control_scale, words >= BoardLayout.WORDS_ALL, gap, words >= BoardLayout.WORDS_NONE)
	_put(_button_row, rect)


## The tiles at the size and gap of `row` (OperatorTray.row_for()) in `rect`.
func _put_tiles(row: Dictionary, rect: Rect2) -> void:
	operator_tray.set_tiles(row[&"tile"], float(row[&"gap"]))
	_put(operator_tray, rect)


## Pulse in `rect`, each of its two faces in the largest type that fits it
## with the time, or its icon alone (PULSE WORD).
func _fit_pulse(rect: Variant, control_scale: float) -> void:
	if not rect is Rect2:
		return
	var box: Vector2 = (rect as Rect2).size
	_pulse_px = PulseFace.word_px(I18n.t("Pulse"), box, control_scale, pulse_face.has_time())
	_skip_px = PulseFace.word_px(I18n.t("Skip"), box, control_scale, pulse_face.has_time())
	_pulse_bare = _pulse_px <= 0
	_skip_bare = _skip_px <= 0
	_show_pulse_face()
	_put(pulse_button, rect)


# --- the readouts' pane ----------------------------------------------------

## THE READOUTS SCROLL: moves the readouts into the pane while the plan has
## one, and back among the HUD's own parts when it has none.
func _place_pane(plan: Dictionary, rects: Dictionary) -> void:
	var inside: Array[Control] = []
	if plan.has(&"pane"):
		inside.append(_count_line)
		if rects.has(&"combo_line") and not (plan.get(&"steps", []) as Array).has(&"combo_in_corners"):
			inside.append(_combo_line)
		if bool(plan.get(&"gauge_in_pane", false)):
			inside.append(entropy_gauge)
	for part: Control in [_count_line, _combo_line, entropy_gauge] as Array[Control]:
		_rehome(part, _pane_box if inside.has(part) else self as Control)
	_pane_box.visible = not inside.is_empty()
	_pane_bar.visible = _pane_box.visible
	_pane_fade.visible = _pane_box.visible
	if not _pane_box.visible:
		return
	_put_pane(plan[&"pane"])


## The pane, its fade and its bar in `pane`.
func _put_pane(pane: Rect2) -> void:
	_put(_pane_box, pane)
	_put(_pane_fade, pane)
	# The bar on the pane's far side: toward the board in a wing, at the
	# trailing edge above it.
	var on_right: bool = pane.get_center().x < _view_size().x * 0.5 if _wings else not I18n.is_rtl()
	_put(_pane_bar, Rect2(pane.end.x + float(PANE_BAR_GAP) if on_right else pane.position.x - float(PANE_BAR_GAP + PANE_BAR_W), pane.position.y, float(PANE_BAR_W), pane.size.y))


## Moves `part` to `home` (the pane or the HUD), where it is not there yet;
## its place among the HUD's parts, its keyboard focus and the web's reader
## elements (AriaSupport REPARENT) come with it.
func _rehome(part: Control, home: Control) -> void:
	if part.get_parent() == home:
		return
	var focus: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had_focus: bool = focus != null and (focus == part or part.is_ancestor_of(focus))
	# A finger's focus is not drawn, and stays so.
	var drawn: bool = had_focus and focus.has_focus(true)
	AriaSupport.move_subtree(part, home, false)
	if home == self:
		move_child(part, _status_label.get_index() + (1 if part == entropy_gauge else 0))
	if had_focus and focus.is_inside_tree():
		focus.grab_focus.call_deferred(not drawn)
	# The board's Tab links are paths: they are made again.
	focus_order_changed.emit.call_deferred()


## _put() for a part that may stand in the pane: `rect` is in the HUD's
## coordinates.
func _put_part(part: Control, rect: Variant) -> void:
	if rect is Rect2 and part.get_parent() == _pane_box:
		var box: Rect2 = rect
		box.position -= _pane_box.position
		_put(part, box)
	else:
		_put(part, rect)


## Notes what the pane holds and where; a pane that scrolled already keeps its
## place (_settle_pane()).
func _keep_pane(plan: Dictionary) -> void:
	_pane = {}
	if not plan.has(&"pane"):
		_pane_want = 0.0
		return
	var parts: Array[Control] = []
	var base: Array[float] = []
	for child: Node in _pane_box.get_children():
		var part: Control = child as Control
		if part != null and part.visible:
			parts.append(part)
			base.append(part.position.y)
	_pane = {"rect": plan[&"pane"], "page": float(plan.get(&"pane_page", 0.0)), "offset": 0.0, "parts": parts, "base": base, "ends": plan.get(&"pane_ends", [])}
	_settle_pane()


## The player scrolls the readouts by `delta` points from where they are (down
## the page when positive). There they stay, whatever the keys stand on.
func _scroll_pane(delta: float) -> void:
	if _pane.is_empty():
		return
	_pane_want = clampf(float(_pane["offset"]) + delta, 0.0, _pane_most())
	_pane_let_go = true
	_settle_pane()


## The furthest the pane scrolls: its page less its height.
func _pane_most() -> float:
	return maxf(0.0, float(_pane["page"]) - (_pane["rect"] as Rect2).size.y)


## Puts the pane's content where the player had it (`_pane_want`), as far as
## the pane goes there now; while the keys stand on a readout only so far from
## there that this one is in sight (from its top where it is the taller).
func _settle_pane() -> void:
	if _pane.is_empty():
		return
	var offset: float = clampf(_pane_want, 0.0, _pane_most())
	var stands: Control = _focused_readout()
	if stands != null:
		var top: float = stands.global_position.y - _pane_box.global_position.y + roundf(float(_pane["offset"]))
		var bottom: float = top + stands.size.y
		offset = clampf(minf(maxf(offset, bottom - (_pane["rect"] as Rect2).size.y), top), 0.0, _pane_most())
	_pane["offset"] = offset
	# Nothing is cut where nothing scrolls (a focus ring round a readout).
	_pane_box.clip_contents = _pane_scrolls()
	var parts: Array[Control] = _pane["parts"]
	var base: Array[float] = _pane["base"]
	for index: int in parts.size():
		if is_instance_valid(parts[index]):
			parts[index].position.y = base[index] - roundf(offset)
	_pane_bar.queue_redraw()
	_pane_fade.queue_redraw()


## What scrolls now: {} or {&"pane": {"rect" (in the HUD's coordinates),
## "page" (the height of what it holds), "offset", "parts" (the controls in
## it), "base", "ends" (where a line of it ends, a "rect" that stands still
## ends on one of them where it can: BoardLayout, A WHOLE LINE)}}. A pane
## that shows all it holds does not.
func wing_scrolls() -> Dictionary:
	return {&"pane": _pane} if _pane_scrolls() else {}


## Whether the pane holds more than it shows (upright it may show all, THE
## SENTENCE BORROWS).
func _pane_scrolls() -> bool:
	return not _pane.is_empty() and float(_pane["page"]) > (_pane["rect"] as Rect2).size.y + 0.5


## How far the readouts are scrolled, in points (tests).
func wing_scroll_offset(_id: StringName = &"pane") -> float:
	return float(_pane.get("offset", 0.0))


## A finger is scrolling the readouts (a touch past the deadzone; tests).
func wing_drag_scrolling() -> bool:
	for track: Dictionary in _pane_touches.values():
		if bool(track["scrolling"]):
			return true
	return false


## A wheel or a finger's drag over the readouts' pane moves it. The finger's
## way is measured from where it was: with a second finger down the web engine
## measures it from that one (FingerScroll's header). A touch that the phone
## takes away moves nothing.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		_pane_touches.erase((event as InputEventScreenTouch).index)
		return
	if not _pane_scrolls() or not is_visible_in_tree():
		return
	var to_local: Transform2D = get_global_transform_with_canvas().affine_inverse()
	var pane: Rect2 = _pane["rect"]
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		var down: bool = button.button_index == MOUSE_BUTTON_WHEEL_DOWN
		if button.pressed and (down or button.button_index == MOUSE_BUTTON_WHEEL_UP) and pane.has_point(to_local * button.position):
			_scroll_pane(float(PANE_WHEEL_STEP) * maxf(1.0, button.factor) * (1.0 if down else -1.0))
			get_viewport().set_input_as_handled()
		elif button.pressed and button.button_index == MOUSE_BUTTON_LEFT and pane.has_point(to_local * button.position):
			# A finger or a click takes hold of the readouts where they are,
			# also where the keys had moved them: they do not jump under it,
			# nor at the next line.
			_scroll_pane(0.0)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if pane.has_point(to_local * touch.position):
			_pane_touches[touch.index] = {"at": touch.position, "travel": 0.0, "scrolling": false}
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if not _pane_touches.has(drag.index) or FingerScroll.taken(drag.position):
			return
		var track: Dictionary = _pane_touches[drag.index]
		var dy: float = to_local.basis_xform(drag.position - (track["at"] as Vector2)).y
		track["at"] = drag.position
		track["travel"] = float(track["travel"]) + absf(dy)
		if float(track["travel"]) >= PANE_DRAG_DEADZONE:
			track["scrolling"] = true
			_scroll_pane(-dy)


## The readout in the pane that the keys stand on; null for a focus that is
## not drawn (a finger's) and after the player's own scroll.
func _focused_readout() -> Control:
	var control: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() and not _pane_let_go else null
	return control if control != null and _pane_box.is_ancestor_of(control) and control.has_focus(true) else null


## The focus moved: a readout the keys stand on comes into sight, and when
## they leave it the readouts go back to where the player had them. (The press
## of a finger on one: _input().)
func _on_focus_changed(_control: Control) -> void:
	_pane_let_go = false
	_settle_pane()


## The pane's thin bar: a faint track and the part of the page on screen.
## None while the pane shows all of it.
func _draw_pane_bar() -> void:
	if not _pane_scrolls():
		return
	var tall: float = _pane_bar.size.y
	var page: float = maxf(tall, float(_pane["page"]))
	var track: Color = UiStyle.color(&"stage.muted")
	track.a *= 0.3
	_pane_bar.draw_rect(Rect2(Vector2.ZERO, _pane_bar.size), track)
	var thumb: float = maxf(float(PANE_BAR_W * 4), tall * tall / page)
	var share: float = clampf(float(_pane["offset"]) / maxf(1.0, page - tall), 0.0, 1.0)
	_pane_bar.draw_rect(Rect2(0.0, (tall - thumb) * share, _pane_bar.size.x, thumb), UiStyle.color(&"stage.muted"))


## Whether a pane `height` high over a page `page` high, scrolled by `offset`,
## has more above it (x) and below it (y), 1 or 0 (pure).
static func pane_more(page: float, height: float, offset: float) -> Vector2i:
	return Vector2i(1 if offset > 0.5 else 0, 1 if offset < page - height - 0.5 else 0)


## The pane's soft edges: where it goes on, what it holds fades into the
## ground, so a line the edge cuts reads as "more", never as a mistake.
func _draw_pane_fade() -> void:
	if _pane.is_empty():
		return
	var box: Vector2 = _pane_fade.size
	var tall: float = minf(float(UiStyle.px(PANE_FADE_H)), box.y * 0.4)
	var more: Vector2i = pane_more(float(_pane["page"]), box.y, float(_pane["offset"]))
	var ground: Color = UiStyle.color(&"board.bg")
	var clear: Color = Color(ground, 0.0)
	if more.x > 0:
		_draw_fade(Rect2(0.0, 0.0, box.x, tall), ground, clear)
	if more.y > 0:
		var foot: float = float(_pane["offset"]) + box.y
		if (_pane["ends"] as Array).any(func(end: float) -> bool: return absf(end - foot) < 1.5):
			tall = minf(tall, float(UiStyle.px(PANE_FADE_BETWEEN)))
		_draw_fade(Rect2(0.0, box.y - tall, box.x, tall), clear, ground)


func _draw_fade(box: Rect2, top: Color, bottom: Color) -> void:
	_pane_fade.draw_polygon(
		PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


## WINGS: the rewind buttons stand at the button row's end in the wings (their
## own line) and at its start stacked; the header's text leads or is centred
## (HEADER TEXT). focus_order_changed tells the board that the Tab order is
## another. Never called while a press of a tile or the rewind control is
## down (_relayout() waits).
func _arrange(wings: bool) -> void:
	if wings == _wings:
		return
	_wings = wings
	_button_row.move_child(rewind_control, -1 if wings else 0)
	_button_row.alignment = FlowContainer.ALIGNMENT_END if wings else FlowContainer.ALIGNMENT_CENTER
	_align_header()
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
	if wave_indicator != null:
		wave_indicator.centred = not _wings


## HEADER TEXT, THE SCORE'S ROOM (pure): how far a centred one-line count
## line moves toward its trailing side: half the score's trailing `room`,
## at most `outer_free`, the distance from the line's trailing end to the
## view's edge; never backwards.
static func ink_shift(room: float, outer_free: float) -> float:
	return floorf(clampf(room * 0.5, 0.0, maxf(0.0, outer_free)))


## HEADER TEXT, THE SCORE'S ROOM: after the count line sorted its parts,
## moves the score's row by ink_shift() when the line is centred (see the
## header): the whole line where that is its one row, else that row's parts.
## It starts from the planned place (_count_line_x) and the places the sort
## has just given every time, so nothing adds up. The parts have their places
## now, so each row shares its baseline again.
func _balance_count_line() -> void:
	if _count_line == null or is_nan(_count_line_x):
		return
	_share_count_baseline()
	var row: Array[Control] = _score_row()
	var one_row: bool = _count_line.get_children().all(func(child: Node) -> bool: return not (child is Control and (child as Control).visible) or row.has(child))
	var shift: float = _score_row_shift(row, one_row)
	_count_line_shift = shift if one_row else 0.0
	_count_line.position.x = _count_line_x + _count_line_shift
	if not one_row:
		for part: Control in row:
			part.position.x += shift


## How far the count line stands from its plan rect now, in px (negative:
## toward the left, right to left); 0 when it is on it.
func count_line_shift() -> float:
	return _count_line_shift


## The shown parts of the count line that stand in the score's row now, the
## score among them; none on a line without it.
func _score_row() -> Array[Control]:
	var row: Array[Control] = []
	if score_display == null or not score_display.visible:
		return row
	for child: Node in _count_line.get_children():
		var part: Control = child as Control
		if part == null or not part.visible or part.top_level:
			continue
		if part.position.y < score_display.position.y + score_display.size.y and part.position.y + part.size.y > score_display.position.y:
			row.append(part)
	return row


## The signed shift _balance_count_line() gives `row` (_score_row()) as its
## parts lie now; a row under others keeps inside the line's box.
func _score_row_shift(row: Array[Control], one_row: bool) -> float:
	if row.is_empty() or _count_line.alignment != FlowContainer.ALIGNMENT_CENTER:
		return 0.0
	var room: float = score_display.trailing_room(score_display.size.x)
	if room <= 0.0:
		return 0.0
	var first: float = INF
	var last: float = -INF
	for part: Control in row:
		first = minf(first, part.position.x)
		last = maxf(last, part.position.x + part.size.x)
	var rtl: bool = _count_line.is_layout_rtl()
	var edge: float = _stacked_edge(_plan_form())
	var at: float = _count_line_x + (_pane_box.position.x if _count_line.get_parent() == _pane_box else 0.0)
	var outer_free: float = at + first - edge if rtl else _view_size().x - edge - (at + last)
	if not one_row:
		outer_free = minf(outer_free, first if rtl else _count_line.size.x - last)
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


## True while the rewind control must stay where it is (a press of it is
## down, REWIND in the header); notes that it is to be placed again.
func _keep_rewind_put() -> bool:
	if rewind_control == null or not rewind_control.press_down() or rewind_control.get_parent() == null:
		return false
	_rewind_move_waiting = true
	return true


## True while the tray must stay where it is (a press of one of its tiles is
## down, REWIND in the header); notes that it is to be placed again.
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


## Switches between the normal and the compact layout (see the header).
## `force` re-applies the sizes after a settings change.
func _apply_compact(compact: bool, force: bool = false) -> void:
	if compact == _compact and not force:
		return
	_compact = compact
	_level_label.theme_type_variation = UiStyle.HEADER_SMALL if compact else UiStyle.HEADER_LARGE
	score_display.compact = compact
	combo_goals.compact = compact
	# Pulse's variation first: its width (HudIcons.fit_width()) follows the
	# variation's font.
	_style_pulse()
	_refresh_key_line()


func _emit_pressed(signal_name: StringName) -> void:
	emit_signal(signal_name)


func _on_operator_chosen(op_type: int) -> void:
	operator_chosen.emit(op_type)
