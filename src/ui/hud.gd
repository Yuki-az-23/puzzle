extends Control
## The game screen's HUD (scene: hud.tscn): a side panel on the right with,
## top to bottom:
##   LevelLabel     the level name on one line: "Level 18: Fragment,
##                  Gather, Resolve", shortened to "Lv 18: Fragment, Gather,
##                  Resolve" only when the full text does not fit, then cut
##                  with "..." if
##                  still too long (short_level_title()). The accessible name
##                  is always the full title ("Level 25: ..." and the world);
##                  the tooltip is the line's whole, uncut text (the full
##                  title, or the "Lv 18: ..." form when shortened)
##                  and the world, so a cut name is always reachable
##   ScoreDisplay   score, combo multiplier, the three stars with their score
##                  marks under them ("win", "1,900", "2,650")
##   ComboGoals     the level's required combos, each done / not yet (hidden
##                  on levels that require none; src/ui/combo_goals.gd)
##   EntropyGauge   hidden on levels without entropy
##   WaveIndicator  THE wave / turn readout: "NEXT WAVE 4 of 5" (or "THIS
##                  WAVE" while it replays) and one pip per wave (spec 15.14)
##   WavePreview    the wave per source, under that heading (spec 5.3)
##   ZoneProgress   one row per collector: tag, accepted types, LED meter
##                  and "delivered/need"; a waiting Observer (spec 15.29)
##                  also shows up to three waiting marks (◔, drawn by
##                  GridCell.draw_waiting_mark()) beside the count, and its
##                  row keeps the width of "need/need" at required +
##                  WAITING_CAP and three marks from the level's first
##                  set_zones() (ZONE ROWS below)
##   Status         one line of feedback (two lines tall)
## then, always visible below: the operator tray (OperatorTray, no section
## title at any size: its tiles carry their key number and name, and the tray
## itself is named "Operators" for screen readers; on the web, where
## godot-aria mirrors only buttons, src/ui/aria_support.gd puts "Operators: "
## before the first tray button's description) with Rotate /
## Remove, the wave timer (PulseTimer: planning time, or the auto-pulse
## countdown) right above the Pulse button, the rewind buttons with the
## stamina (RewindControl, spec 15.19, see REWIND below) left of the Pulse
## button, and the Hint, Tutorial (TUTORIAL PILL below), Restart, Menu and
## Settings buttons, plus a "Hide notes" / "Show notes" toggle
## (MistakesButton) that is only visible while the board marks the mistakes
## of the last attempt (spec 15.11, set_mistakes_available(); it emits
## mistakes_toggled). The board's WavePacer drives WaveIndicator and
## PulseTimer. There is no separate turn counter: a turn is a wave.
##
## REVEAL (simpler start, src/systems/hud_reveal.gd): the board calls
## apply_reveal(HudReveal.shown_controls(level, show_all)) with the ids
## (node names) of the controls this level shows; every other managed
## control is hidden (Rotate from level 2, the score from 3, the wave list
## from 4, Remove and the rewind buttons from 5; the wave timer only on
## auto-pulse levels; the gauge and the combo goals by the level's data).
## The tray hides the tiles of types the level does not offer itself
## (OperatorTray SHOWN TILES). Hidden controls take no room: the portrait
## rows (_portrait_rows()) and the strip skip them, the edit row hides
## itself when nothing in it is shown (_sync_edit_row()), the status line
## takes the timer's room when there is no timer (CUE LINES too), and the
## Tutorial pill shows only while it is both revealed and available
## (_tutorial_shown()). first_focus() and info_first_focus() give the first
## shown control, so Tab never lands on a hidden one. Before the first
## apply_reveal() everything is shown. The keys of a hidden control still
## work; the board decides them as before.
##
## The info part (LevelLabel to Status) sits in a ScrollContainer (InfoScroll)
## that only scrolls when it must (large font scale, a window shorter than the
## 1280x720 design size). It follows the keyboard focus, so Tab to a read-only
## info control (score, combos, gauge, wave readout, wave list, collectors)
## scrolls it into view. At font scale 1.0 and 1280x720 it fits without
## scrolling on every level, in every wave, during the replay and in the
## planning after it (the ScoreDisplay keeps one height whether a combo is
## shown or not); tests/ui/test_hud_layout_smoke.gd checks this for every
## wave of every level. The rail is UiStyle.SIZE_RAIL (392) wide at font
## scale 1.0 and widens with the font scale up to UiStyle.SIZE_RAIL_MAX (480,
## reached at 1.5; rail_width_at(), style spec 3.3 / 4.3), so the buttons
## below take fewer rows and leave the info block more room.
##
##     const Hud := preload("res://src/ui/hud.gd")
##
## The HUD only shows values and reports button presses through signals; the
## board (game_board.gd) owns the game state and calls the set_* methods.
## Everything is built in code in _ready(). The HUD sets UiStyle.theme() on
## itself (so it looks the same with or without Main above it) and its own
## parts use UiStyle type variations: PANEL_RAIL / PANEL_RAIL_COMPACT for the
## rail, HEADER_LARGE for the level name, LABEL_STATUS / LABEL_STATUS_ERROR for the status line, BUTTON_RAIL for the
## small buttons and BUTTON_PULSE for Pulse (glass pills, DARK STAGE LOOK).
## The operator tray's buttons are black-glass pills too, each with the
## board's operator glass pill on it (OperatorTray LOOK). Call apply_theme() after a settings change.
##
## COMPACT LAYOUT (spec 15.16, visual style spec question 11): when the HUD
## is smaller than 1280x720 (UiStyle.is_compact(), windows down to 960x540)
## the rail is UiStyle.COMPACT_RAIL_MIN wide (it does not grow with the
## font scale), 4 px from the window edge, PANEL_RAIL_COMPACT (10 px padding)
## with 4 px gaps, and:
##   - the tray's buttons are short wide keys (OperatorTray.compact) when
##     four of them fit;
##   - the level name is HEADER_SMALL, the score LABEL_NUMERIC, the combos,
##     the entropy bars and the wave chips smaller (their `compact` forms);
##   - the wave timer sits left of the Pulse button in one row (PulseRow, the
##     timer in its one-line compact form, the button BUTTON_PULSE_COMPACT)
##     when both fit, otherwise above it;
##   - the mistakes toggle moves to the edit row (after Remove), so the
##     button row stays one row;
##   - the status line is one line, and grows to a second when its text
##     needs it and the info block still fits without scrolling; past that
##     it is cut with "..." (the full text is its tooltip and accessible
##     name);
##   - a focused mistakes toggle keeps the focus when it moves between rows.
## Everything still fits without scrolling at 960x540 on every level and wave
## (tests/ui/test_hud_layout_smoke.gd). reserved_width_for() is the width the
## board must leave free.
##
## PORTRAIT (spec 15.25; UiStyle.portrait_form() when the HUD is built)
##   An upright window has no rail. _build_portrait() moves the same nodes
##   into other containers once, after _build() (a flip reloads the screen,
##   so the form never changes on a live HUD):
##   - InfoStrip: the info block's ScrollContainer, full width at the top,
##     on the calm backing (UiStyle.calm_box(), a CalmShadeBox: a soft dark
##     shade, never bordered, its edge fading within the padding; Dark Stage
##     Phase 2, game look spec section 8). It clips only while it is cut, so
##     a focused pill's ring and halo are not cut at its edge. STRIP ORDER
##     (spec 15.25, amendment 2026-11-21), by meaning and width:
##     1. TitleRow: the level line over the wave readout (TitleColumn), the
##        language button beside both (a black-glass pill, FlagButton.glass;
##        at least 44 x 44, so the row is 44 px tall and the two short lines
##        fit beside it). Where the player is comes first.
##     2. StripFlow (an HFlowContainer, STRIP_GAP_H between parts): the wave
##        list (what comes next), the score with its star marks (how it
##        goes), the thin gauge (levels 7+, EntropyGauge.thin), the combo
##        goals and the collector rows (the goals). Each part is as wide as
##        its content on one line (its strip_size(); the gauge
##        STRIP_GAUGE_WIDTH), so short parts share a line; a part alone on
##        its line stretches across it. Measured in Romansh, Russian and
##        Hebrew (the longest words): the wave readout beside the level line
##        saves a whole line on every level, which a readout in the flow
##        never did (it is 250-270 px wide and shared no line).
##     The strip sits left to right like the board; its lines follow the
##     language (Hebrew mirrors them). The strip's sizes only grow during a
##     level (set_level_title() resets them), so the board does not move
##     while a replay runs.
##   - ControlPanel (the rail's PanelContainer, renamed): full width at the
##     bottom. Top to bottom: StatusRow (the status line, one or two lines,
##     beside the timer, or above it when the timer would leave it less than
##     STATUS_MIN_SHARE of the width or, on a touch phone, too little for
##     the touch line in two lines (_touch_line_fits()); the timer's compact
##     text shrinks to fit the width, PulseTimer.width_limit), the tray,
##     the edit row (Rotate, Remove, the mistakes toggle (see MISTAKES
##     TOGGLE), the rewind buttons,
##     and any button of the last row that fits there without a new line)
##     and the last row: Hint,
##     Restart, Menu, Settings and Pulse, the largest button, at the bottom
##     right (bottom left right to left). Pulse is first in that row's tree,
##     so Settings stays last in the Tab order; the row is laid out in the
##     opposite direction. Tab order: strip, board, panel, Settings last.
##   _layout_portrait() picks the rows and heights by the give-way order of
##   spec 15.25 as amended on 2026-11-21: (1) the strip shows ALL of itself,
##   with no scroll bar, and the board gives way, down to the cell floor
##   portrait_floor() (44 px on levels 1-12 and 28 px after them; 24 px,
##   UiStyle.PORTRAIT_MIN_CELL, on a phone under SMALL_PHONE_MIN_W x
##   SMALL_PHONE_MIN_H (360 x 600) such as 360x560; never above what the width allows). STRIP PLAN
##   (strip_plan(), _plan_strip()) gives the strip's height line by line;
##   STRIP CUT (strip_cut()) drops the board's margins first, and only when
##   the cell would still fall under the floor do the strip's last lines go,
##   one by one: the strip then scrolls inside itself (the fallback; its bar
##   shows, `_strip_cut`; strip_fit() gives the numbers). The status line's
##   second line (status_second_line()) never costs a whole strip a line: on a
##   touch phone, whose help line ("Tap again to turn, hold to remove, drag
##   to move") wants two, the board gives way for it down to its floor
##   where that is a touch target (levels 1-12), else down to
##   PORTRAIT_MIN_CELL, and a strip that already scrolls (the fallback)
##   gives it one more line; with key hints only where it costs no cell. Measured at font scale 1.0
##   (tests/ui/test_hud_layout_smoke.gd checks the list, STRIP_FALLBACKS;
##   levels 1, 7, 13, 21, 25 in en, rm, ru, he, with key hints and on a
##   touch phone; 32 of 160 cases fall back): at 430x740 everything fits;
##   at 402x679 and 390x664 level 25 falls back; at 360x560 levels 21 and
##   25. The round icon buttons (ICON BUTTONS) made the control panel's rows
##   shorter: the Russian cases of levels 7, 13 and 21 and level 13 with key
##   hints fit since (49 before). Level 1 fits everywhere. (2) the cell is floor(min(w / cols,
##   h / rows)) (at least UiStyle.PORTRAIT_MIN_CELL; under it the board's
##   margins give way to 0, so the grid stays between the strip and the
##   panel); (3) above font scale 1.0 the board screen may scroll as one
##   page (GameBoard's PageScroll, from portrait_min_height()).
##   CUE LINES (spec 15.30, amendment 2026-11-25): while the level's start
##   cue is shown (set_status() `cue`), the wave timer takes a narrower slot
##   (PulseTimer cue_slot: sized for what planning shows, not "(paused)";
##   same text size and line height) and the status line takes the lines
##   the whole cue needs, beside the timer or above it, whichever is lower
##   (_status_text_lines() measures it with the label's own font). The
##   board gives way for them, the margins first (strip_keep(): the strip
##   keeps every line it shows), but never under its floor: portrait_floor()
##   or the cell it had, whichever is smaller (PORTRAIT_MIN_CELL above font
##   scale 1.0, where the page scrolls instead: _portrait_need counts the
##   cue). Where the whole cue cannot get its lines, its shorter form
##   (`cue_short`, the board's cue_short_text(): "Tap Tutorial.") is tried
##   the same way. Where neither fits, the board is already at that floor
##   with the whole strip and a one-line status: the whole cue shows cut
##   with "..." beside the narrower timer, so the cue's own words still fit
##   (the tooltip and the accessible name carry it whole).
##   Measured at font scale 1.0 in en and he (test_hud_layout_smoke
##   CUE_CUT, 8 of 56): at 390x664 levels 7, 19 and 21, at 360x560 level
##   17; level 16 at 360x560 and, in English, levels 7 and 21 at 402x679
##   show the short form. Font scale
##   2.0 and 668x890 (768x1024) always show the whole cue. After the first
##   action the cue goes and the status line and the timer are back to the
##   rule above; the strip and the cell are what they are without a cue.
##   FOCUS in the strip: the read-only parts ring only a visible (keyboard)
##   focus (has_focus(true)); a tap never scrolls the strip, and Tab
##   scrolls a cut strip to the focused part (_on_strip_focus()). The arrow
##   keys move by the strip's visual lines (_link_strip(), Main.link_lines();
##   Down from its last line and Up from its first leave it). board_area()
##   is the rect between the strip and
##   the panel minus the board margin; set_grid_size() tells the HUD the
##   grid; board_area_changed tells the board to lay out again. Pulse and the
##   tray are never in a region that scrolls on its own.
##   PULSE WORD: Pulse shows its play triangle with the word "Pulse" (and
##   the replay's skip sign with "Skip"), and the icon alone when the view
##   is narrower than PULSE_WORD_MIN_WIDTH (400) or Pulse does not fit
##   beside the last row with its word (ICON BUTTONS). The tooltips and
##   accessible descriptions keep the name and the keys.
##   MISTAKES TOGGLE (shown after "Retry and show my mistakes"): it joins the
##   edit row when that adds no line to the panel; otherwise it sits in the
##   strip's top line between the level lines and the language button (only
##   while that leaves the level lines STATUS_MIN_SHARE of the width; above
##   font scale 1.0 it may stay in the panel, where the page scroll takes
##   over). In portrait it keeps the width of its wider label, so a press
##   never wraps a row anew. Without it, level 25 at 360x560 would need a
##   third button line and lose the 24 px floor.
##   TABLET PANEL (spec 15.25 amendment 2026-11-22, "board first"): an
##   upright window wider than UiStyle.PORTRAIT_MAX_WIDTH (600) is laid out
##   at its real width (scale up to UiStyle.PORTRAIT_TABLET_SCALE, so 768x1024
##   is 668 points wide). The strip spreads across that width as it is; the
##   panel puts the tray and the edit row side by side in TrayLine (an
##   HBoxContainer made only when first needed, TRAY_LINE_GAP between them;
##   tray_line_fits()) when they fit, and moves the rewind buttons to the
##   last row before Settings when that alone lets them fit and the last
##   row still fits beside Pulse (_portrait_rows()). The last row keeps
##   Pulse at the bottom right, at most TABLET_PULSE_MAX points wide (or
##   its label's width when that is wider); the room left goes between the
##   last row's buttons and Pulse. TrayLine follows the locale: right to
##   left the tray is on the right and the edit row on the left, as Pulse
##   is. The mistakes toggle goes to the strip's top line when that makes
##   the panel shorter, TrayLine counted (_portrait_rest()). The board's cell may grow past 104 px with
##   the width and keeps room for its edge marks (GameBoard.board_cell_for(),
##   max_cell_for()). A phone (600 points or narrower) is laid out exactly
##   as before: no TrayLine, the same rows, except that Pulse is one row
##   (PULSE ROW, _phone_width(): SIZE_SHRINK_CENTER at its own minimum height,
##   not the row's, which was up to 272 px at font 2.0) and capped at
##   TABLET_PULSE_MAX wide like a tablet's. STRIP_FALLBACKS measured again
##   after it: unchanged (32 cases).
##   The landscape rail and its rules below are untouched in this form.
##
## TALL RAIL (spec 15.16 amendment 2026-11-22): on a sideways screen taller
##   than 16:9 (UiStyle.is_tall_landscape(): 4:3 tablets, 1280x800) the
##   rail is as tall as its parts and centred on the window's height, so no
##   hollow band opens between the info block and the controls; the info
##   block keeps the tallest height it needed in this level (it only grows,
##   so nothing moves during a replay). When the parts do not fit the
##   height, the rail is full height again and the info block scrolls
##   (_fit_tall_rail()). 16:9 and wider screens keep the full-height rail.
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
##   nothing to show; otherwise it is always on screen. In landscape it
##   costs the rail no line where it can: after Hint when that adds no line
##   to the button row, else at the end of the edit row (Rotate / Remove /
##   mistakes toggle), and only when neither fits does the button row wrap
##   (_place_tutorial_pill(), after the rewind buttons are placed). In
##   portrait it ends the edit row when it adds no line there (on an
##   upright tablet only when the tray still shares that line), else it is
##   the second button of the last row, after Hint. On a touch phone its
##   tooltip has no "Shortcut:" sentence; its accessible description always
##   keeps the key.
##
## REWIND (spec 15.19; src/ui/rewind_control.gd, `rewind_control`)
##   Two buttons: RewindButton (tap = one wave back, hold 0.7 s = to wave 1;
##   it carries the stamina as three pips and the number "2 of 3") and
##   RewindFirstButton ("To wave 1", the same as the hold, for players who
##   cannot hold; it shows its cost as one pip and the number). The HUD only places them and passes the board's state on
##   (set_rewind_state()); the board connects to the control's signals. They
##   cost the rail no height at any size:
##   - they sit in PulseLine, the row of the Pulse button, left of it, where
##     the Pulse button has width to spare (1280x720 at every font scale, and
##     the compact layout whenever the timer is above the Pulse button). At
##     font scale 1.0 on the 1280x720 rail the Rewind button has room for its
##     wide form: the rewind arrow with the word "Rewind";
##   - in the compact layout with the timer LEFT of the Pulse button
##     (960x540 at font scale 1.0) that row is full, so they move into the
##     button row, before Settings (which stays the last control of the Tab
##     order). They move there too whenever even their narrow form does not
##     fit beside the Pulse button's planning face (a long translation at a
##     large font scale, e.g. Polish "Impuls" at 960x540 and font scale 2.0).
##     The row's word buttons then use 6 px side padding and the row 4 px
##     gaps (_tighten_button_row()), so it stays one row.
##   A focused rewind button keeps the focus when it moves between rows.
##   While a press of it (or of the rewind key) is down
##   (RewindControl.press_down()) it does not move at all: a layout then
##   leaves it in its row and places it again once the press is over
##   (press_released), so a window re-fitted or turned mid-press (spec
##   15.25) never drops the press half-way.
##
## REPLAY LABEL (_place_rewind())
##   During the replay the Pulse button shows the skip sign with "Skip".
##   When that does not fit the button's room in its row (960x540 at font
##   scale 2.0, in English too), the word is left out and the sign stays;
##   the tooltip and the accessible description still name it and the keys
##   ("Shortcut: ..."). When even the sign alone does not fit beside the rewind
##   buttons (compact layout), they move into the button row while the
##   replay runs, as they do for planning, and come back after it.
##
## DARK STAGE LOOK (game look spec sections 8, 10 and 11; Phase 2)
##   The HUD floats on the stage: no bordered rail or panel box. The rail
##   (PANEL_RAIL / PANEL_RAIL_COMPACT) and the portrait ControlPanel are the
##   calm backing (UiStyle.calm_box(), a soft unbordered shade with the same
##   padding as before, flat calm.shade in high contrast). Every button is a
##   black-glass pill (GlassPillBox, UiStyle.pill_button_box(&"glass", ...):
##   BUTTON_RAIL, the tight button row, the rewind buttons, the tray's
##   operator pills); Pulse (BUTTON_PULSE / BUTTON_PULSE_COMPACT) is the one
##   filled pill, stage.fill with on.stage ink. A pill's corner radius keeps
##   its padded content inside the round (GlassPillBox.radius_for_pads), so a
##   44 px rail button is a full capsule and a two-line rewind button a
##   rounded rectangle; each pill keeps the size of the chamfered box it
##   replaced, so no row changes size. Focus: the focus.ring ring with the
##   focus.gap always; a glass pill also brightens (a faint lift) and a warm
##   light.solus halo surrounds it (none in high contrast or under reduced
##   motion); the focus box paints no fill or edge over the state box, so
##   a disabled or pressed pill keeps its look with focus. Disabled: glass at
##   half alpha with no highlight and a faded dashed edge, Pulse hollow and
##   dashed; pressed: a heavier light.solus edge. The status line is stage.ink. The wave heading is
##   small JetBrains Mono capitals; numbers (score, collector counts, wave
##   readout, timer) are JetBrains Mono. Each collector row is an LED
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
## ICON BUTTONS (src/ui/hud_icons.gd, HudIcons): Menu, Restart, Settings,
## Hint, Tutorial, Rotate and Remove are round 44 px icon buttons
## (UiStyle.BUTTON_ICON) with no word and no keycap on them; Pulse is the
## play triangle with "Pulse" (the skip sign with "Skip" in the replay;
## PULSE WORD), and the mistakes toggle keeps its word. Each keeps its
## name as its accessible name, and its tooltip names it, says what it
## does and draws the keys as keycaps ("Rotate: Turns the selected
## operator. Shortcut: R"); the accessible descriptions say the keys in
## plain text ("Shortcut: X, Delete or Backspace."). The icons that mean
## time (play, skip, rewind, to wave 1) are never mirrored in Hebrew.
## KEY LINE (simpler start): `key_line` ("KeyLine"), the last row of the rail,
## writes the keys of the controls shown now as "R turn · X remove · B rewind
## · H hint · T tutorial · F5 restart" (KEY_LINE_TEMPLATES, one catalog key
## each, joined through one more; HudReveal says which are shown; an action
## with no key is left out). It follows refresh_key_hints() (bindings, key
## hints coming or going), apply_reveal(), the language and the theme. It is
## hidden while key hints are (a touch phone). In the landscape rail it gives
## way first: it is shown only while the info block fits above it
## (_fit_key_line(), from the column's room, so showing it never changes
## the answer; a snug tall rail grows for it while it fits the window);
## in the compact layout (960x540) also before the status
## line's second line. Upright it is the panel's last row, under Pulse's row,
## shown only where the board keeps its cell and the strip what it shows
## (the board's margins may give way; _layout_portrait()): only where the
## width limits the grid, as on a tall phone (390x844), not where the
## height does (390x664, the 768x1024 tablet on level 5).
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
## The rail's column follows the language: right to left (Hebrew) its rows
## mirror, and the drawn rows mirror with them (the ZoneProgress rows,
## _row_x(); the wave indicator, combo goals, stars and pulse timer each
## mirror their own drawing). The operator tray stays left to right.
##
## ZONE ROWS (spec 15.29): set_zones() takes the board's entries with
## `need` (required + waiting marks), `waiting` (the marks) and `waits` (a
## waiting Observer). Each row's width is reserved per level: the widest
## count it may show (need = required + GameTypes.WAITING_CAP on a waiting
## row, else its need) plus, on a waiting row, room for three marks. The
## reserve only grows and starts again with set_level_title() (or when the
## number of rows changes), so the portrait strip never widens mid-level.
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
	&"RotateButton", &"RemoveButton", &"RewindControl", &"HintButton",
	&"TutorialButton", &"RestartButton",
]
const KEY_LINE_ACTIONS: Array[StringName] = [
	KeyBindings.ROTATE, KeyBindings.REMOVE, KeyBindings.REWIND, KeyBindings.HINT,
	KeyBindings.TUTORIAL, KeyBindings.RESTART,
]
const KEY_LINE_TEMPLATES: Array[String] = [
	"{key:rotate_operator} turn", "{key:remove_operator} remove", "{key:rewind_wave} rewind",
	"{key:show_hint} hint", "{key:open_tutorial} tutorial", "{key:restart_level} restart",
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
## The font scale at which the rail reaches UiStyle.SIZE_RAIL_MAX.
const RAIL_FULL_SCALE: float = 1.5
## Space between the parts of the panel (UiStyle.COMPACT_GAP when compact).
const SEPARATION: int = 6
## Distance of the rail from the window edge (UiStyle.COMPACT_EDGE when
## compact).
const EDGE: float = 8.0
## Keycap size on the rail buttons and on Pulse.
## Below this view width (points) Pulse and Skip show their icon only
## (ICON BUTTONS in the header).
const PULSE_WORD_MIN_WIDTH: float = 400.0
## Most segments of a collector's LED meter.
const METER_MAX_SEGMENTS: int = 16
## Gap between the buttons of the edit row and of the button row.
const ROW_GAP: int = 8
## Side padding of the button row's text buttons while the rewind buttons
## share that row (compact layout, see REWIND in the header).
const TIGHT_PAD: float = 6.0
## Redraws of the Pulse button's halo per second (it breathes slowly).
const GLOW_FPS: float = 20.0
## Portrait form (spec 15.25): the strip's and the control panel's distance
## from the window edge, their padding, and the strip's least height in
## lines of the info block (the TitleRow: level line and wave readout).
const PORTRAIT_EDGE: float = UiStyle.COMPACT_EDGE
const PORTRAIT_PAD_H: float = 4.0
const PORTRAIT_PAD_V: float = 4.0
## Upright tablets (TABLET PANEL in PORTRAIT): the gap between the tray and
## the edit row when they share a line.
const TRAY_LINE_GAP: int = 12
## Upright tablets (TABLET PANEL in PORTRAIT): Pulse's widest width in
## points (253 px at 1024x1366), so the largest tablet keeps a Pulse of a
## comfortable size; a longer label keeps its own width. BoardLayout's
## number (spec 15.34 draft), aliased here.
const TABLET_PULSE_MAX: float = BoardLayout.TABLET_PULSE_MAX
## Portrait: the least share of the control panel's width the status line
## keeps beside the wave timer; with less the timer goes under it.
const STATUS_MIN_SHARE: float = 0.4
## Portrait strip: the gap between parts on one line of the StripFlow, and
## between collector rows side by side.
const STRIP_GAP_H: int = 10
const ZONE_ROW_GAP: int = 12
## Smallest width of a collector row's LED meter in the portrait strip, and
## the width the thin gauge asks for there (it grows with the line).
const ZONE_METER_MIN: float = 48.0
## A waiting mark in an Observer row (ZONE ROWS): its radius as a share of
## the row's height, and the gap after each mark.
const ZONE_MARK_RADIUS: float = 0.18
const ZONE_MARK_GAP: float = 3.0
const STRIP_GAUGE_WIDTH: float = 150.0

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
var _fit_queued: bool = false
## The line is wanted but has no room (_fit_key_line()).
var _key_line_yielded: bool = false
## _key_line_height()'s last measure: {text, width, height}.
var _key_line_measure: Dictionary = {}

var _panel: PanelContainer = null
var _column: VBoxContainer = null
var _info: VBoxContainer = null
## The level title and the score, beside the language button (_build()).
var _title_column: VBoxContainer = null
var _info_scroll: ScrollContainer = null
var _edit_row: HFlowContainer = null
var _button_row: HFlowContainer = null
## Timer and Pulse button: stacked, or side by side when compact.
var _pulse_row: BoxContainer = null
## The Pulse button's own row: the rewind buttons (when they are not in the
## button row) and the Pulse button.
var _pulse_line: HBoxContainer = null
## True while the button row's text buttons use TIGHT_PAD.
var _buttons_tight: bool = false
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
## The collector rows: a VBoxContainer in the rail, an HFlowContainer in the
## portrait strip (rows side by side where they fit).
var _zones_box: Container = null
## Portrait: the strip's flow of the info parts under the TitleRow
## (STRIP ORDER in PORTRAIT).
var _strip_flow: HFlowContainer = null
## Portrait: the strip's plan of the last layout (strip_plan()) and whether
## the strip is cut (scrolls, the fallback).
var _strip_cut: bool = false
var _strip_link_queued: bool = false
## Portrait: strip_fit() of the last layout.
var _strip_fit: Dictionary = {}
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
## Upright, while the cue is shown: the lines it needs, whether it sits above
## the timer and whether it got them ({} otherwise); for tests
## (status_cue_fit()).
var _cue_fit: Dictionary = {}
## The level's hint text, read only by the screen reader (set_hint_note()).
var _hint_note: String = ""
## Portrait form (spec 15.25), fixed when the HUD is built: Main reopens the
## screen when the window turns (UiStyle.portrait_form()).
var _portrait: bool = false
## The portrait status row: the status line and, beside it, the wave timer.
var _status_row: BoxContainer = null
## Upright tablets: the line that holds the tray and the edit row side by
## side (TABLET PANEL in PORTRAIT); null until first needed.
var _tray_line: HBoxContainer = null
## TALL RAIL: the rail is as tall as its parts; the info block's height (it
## only grows during a level) and a queued fit.
var _rail_snug: bool = false
var _rail_info_h: float = 0.0
var _rail_fit_queued: bool = false
## Portrait: the grid size the board lays out (set_grid_size()).
var _grid_cells: Vector2i = Vector2i(1, 1)
## Portrait: the board's area (board_area()) and the HUD size it was made for.
var _board_area: Rect2 = Rect2()
var _area_for: Vector2 = Vector2(-1.0, -1.0)
## Portrait: the height the board screen needs for 24 px cells under the
## two-line strip (portrait_min_height()).
var _portrait_need: float = 0.0
var _laying_out: bool = false
var _strip_relayout_queued: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.theme()
	_portrait = UiStyle.portrait_form()
	_build()
	if _portrait:
		_build_portrait()
		get_viewport().gui_focus_changed.connect(_on_strip_focus)
	else:
		# TALL RAIL: the rail follows its parts' sizes.
		_info.minimum_size_changed.connect(_queue_tall_rail)
		_column.minimum_size_changed.connect(_queue_tall_rail)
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
	if what == NOTIFICATION_RESIZED and _panel != null and not _laying_out:
		_layout_panel()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Width of the side panel in pixels for the current HUD size. The board keeps
## the grid out of this strip.
func panel_width() -> float:
	return panel_width_for(size.x)


## Width the side panel takes on a screen that is `total_width` x
## `total_height` pixels at the current font scale (usable before the HUD
## itself has been laid out). See rail_width_at().
static func panel_width_for(total_width: float, total_height: float = UiStyle.BASE_HEIGHT) -> float:
	return rail_width_at(total_width, total_height, ThemePalette.font_scale())


## The rail width at font scale `scale` (pure; style spec 3.3 / 4.3, spec
## 15.16). At 1280x720 and up: UiStyle.SIZE_RAIL at scale 1.0 (and below),
## growing linearly to UiStyle.SIZE_RAIL_MAX at RAIL_FULL_SCALE and staying
## there. Compact screens (UiStyle.is_compact()): UiStyle.COMPACT_RAIL_MIN at
## every scale, so a 12x12 grid keeps 44 px cells (the info block scrolls
## instead). Never past half the screen.
static func rail_width_at(total_width: float, total_height: float, scale: float) -> float:
	var wanted: float = UiStyle.COMPACT_RAIL_MIN
	if not UiStyle.is_compact(Vector2(total_width, total_height)):
		var grow: float = clampf((scale - 1.0) / (RAIL_FULL_SCALE - 1.0), 0.0, 1.0)
		wanted = lerpf(UiStyle.SIZE_RAIL, UiStyle.SIZE_RAIL_MAX, grow)
	return minf(wanted, maxf(120.0, total_width * 0.5))


## The width the board must leave free at the right of a `view` sized
## screen: the rail plus its distance from the edge on both sides.
static func reserved_width_for(view: Vector2) -> float:
	if UiStyle.portrait_form():
		# Portrait (spec 15.25): no rail; the strip and the control panel are
		# above and below the board (board_area()).
		return 0.0
	return panel_width_for(view.x, view.y) + 2.0 * edge_for(view)


## Distance of the rail from the screen edge for a `view` sized screen.
static func edge_for(view: Vector2) -> float:
	return UiStyle.compact_or(view, EDGE, UiStyle.COMPACT_EDGE)


## True while the HUD uses its compact layout.
func is_compact() -> bool:
	return _compact


## True when the HUD was built in its portrait form (PORTRAIT in the header).
func is_portrait() -> bool:
	return _portrait


## Portrait form: the rect, in HUD coordinates, the board lays its grid out
## in: between the info strip and the control panel, full width, minus the
## board margin (UiStyle.COMPACT_BOARD_MARGIN) on every side. Landscape: the
## room left of the rail, as the board computes it (BOARD_MARGIN or the
## compact margin, the rail's reserved width).
func board_area() -> Rect2:
	if not _portrait:
		var margin: float = UiStyle.compact_or(size, 16.0, UiStyle.COMPACT_BOARD_MARGIN)
		return Rect2(margin, margin,
			maxf(40.0, size.x - reserved_width_for(size) - margin * 2.0), maxf(40.0, size.y - margin * 2.0))
	if not _area_for.is_equal_approx(size):
		_layout_portrait(false)
	return _board_area


## Portrait form: the grid's columns and rows, so the strip and the status
## line take only room that costs the board no cell pixels. The board calls it
## before board_area().
func set_grid_size(cells: Vector2i) -> void:
	var wanted: Vector2i = Vector2i(maxi(1, cells.x), maxi(1, cells.y))
	if wanted == _grid_cells:
		return
	_grid_cells = wanted
	if _portrait:
		_layout_portrait(false)


## Portrait form: true when the info strip is cut and scrolls inside itself
## (the fallback of STRIP CUT in PORTRAIT); false when it shows all of
## itself, and always false in landscape.
func strip_scrolls() -> bool:
	return _portrait and _strip_cut


## Portrait form, for tests: {whole: the cell the whole strip would leave
## (strip_cut()'s, with one status line), floor: the floor the layout kept}.
## A cut strip (strip_scrolls()) is a fallback only when whole < floor.
## Empty in landscape.
func strip_fit() -> Dictionary:
	return _strip_fit.duplicate() if _portrait else {}


## Portrait form: the height the board screen needs at its width for 24 px
## cells (UiStyle.PORTRAIT_MIN_CELL) under the strip's first line and above the
## control panel. The board scrolls as one page when its height is less and
## the font scale is above 1.0 (spec 15.25). 0 in landscape.
func portrait_min_height() -> float:
	return _portrait_need if _portrait else 0.0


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
	# Portrait: the cell floor follows the level (portrait_floor()); the
	# wave list's strip size starts again (WavePreview STRIP).
	if _portrait:
		wave_preview.reset_strip_size()
		_on_strip_lines_changed()
	elif _rail_snug or _rail_info_h > 0.0:
		# TALL RAIL: the info block's height starts again with the level.
		_rail_info_h = 0.0
		_queue_tall_rail()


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


## Per-collector progress: the Array from GameSession.zone_progress()
## ({zone_index, pos, accepts, delivered, required, waiting, need, met}),
## plus `waits` (bool) from the board (ZONE ROWS in the header).
func set_zones(progress: Array[Dictionary]) -> void:
	var rebuild: bool = progress.size() != _zones.size()
	_zones = progress.duplicate()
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


## One line of feedback under the info block ("Kin armed...", "Cannot place
## here: cell is a wall"). `spoken`: the line's screen-reader name when it
## differs from `text` (the board leaves key names out of the written line on
## a touch phone and keeps them in the spoken one, spec 15.23); "" = `text`.
## `cue`: the line is the level's cue (spec 15.30); upright the status line
## then takes as many lines as the whole cue needs (CUE LINES in PORTRAIT),
## and the next status line without it goes back to the normal rule.
## `cue_short`: with `cue`, the cue's shorter form (a shorter ending), shown
## upright only where the whole `text` cannot get its lines (CUE LINES).
func set_status(text: String, is_error: bool = false, spoken: String = "", cue: bool = false, cue_short: String = "") -> void:
	var was_cue: bool = _status_cue
	_status_cue = cue and not text.is_empty()
	_status_full = text
	_status_cue_short = cue_short if _status_cue else ""
	_status_is_error = is_error
	_status_label.text = text
	_status_label.accessibility_name = text if spoken.is_empty() else spoken
	_status_label.tooltip_text = text
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS_ERROR if is_error else UiStyle.LABEL_STATUS
	_fit_status_lines()
	if _portrait and (_status_cue or was_cue) and is_inside_tree():
		_layout_portrait()


## True while the status line shows the level's cue (set_status() `cue`).
func status_cue_shown() -> bool:
	return _status_cue


## Upright, while the cue is shown: {&"lines", &"stacked", &"taken", &"short",
## &"beside_w", &"tried_cell", &"floor"} (the lines the shown form needs,
## whether it sits above the timer, whether the layout gave it them, whether
## it is the short form, the width beside the timer, the best cell a form
## needing more lines could get and the floor it had to keep; tried_cell -1
## when no form needed more); {} otherwise (CUE LINES in PORTRAIT).
func status_cue_fit() -> Dictionary:
	return _cue_fit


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
	tooltips[menu_button] = named.call(I18n.t("Menu"), menu_text) + shortcut_tokens(KeyBindings.BACK)
	bare[menu_button] = named.call(I18n.t("Menu"), menu_text)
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
	if _panel != null and size.x > 0.0:
		# A word of another width can change which form of a row fits.
		if _portrait:
			_layout_portrait()
		else:
			_fit_pulse_row(panel_width_for(size.x, size.y))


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
	if _portrait and size.x > 0.0:
		# The toggle joins the edit row, which may wrap.
		_layout_portrait()
	elif _panel != null and size.x > 0.0:
		# The Tutorial pill may share the edit row with it (TUTORIAL PILL).
		_fit_pulse_row(panel_width_for(size.x, size.y))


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
	_sync_edit_row()
	_refresh_key_line()
	if _panel != null and size.x > 0.0:
		_layout_panel()


## KEY LINE: the text of the line for the controls shown now ("" when
## none): one template per item, an item whose action has no key left out,
## joined with " · ".
func key_line_text() -> String:
	var text: String = ""
	for index: int in KEY_LINE_IDS.size():
		var id: StringName = KEY_LINE_IDS[index]
		var shown: bool = _tutorial_shown() if id == &"TutorialButton" else revealed(id)
		if not shown or KeyBindings.label(KEY_LINE_ACTIONS[index]).is_empty():
			continue
		var words: String = I18n.t(KEY_LINE_TEMPLATES[index])
		text = words if text.is_empty() else I18n.t_noted("%s · %s (key hint list)") % [text, words]
	return text


## KEY LINE: the line gives way before anything else in the rail: it is shown
## only while the info block fits above it (the status keeps its lines and
## nothing scrolls). Runs with every fit of the status lines. The room is
## worked out from the column (_key_line_room(), the info block's height
## without the line), never from the info block's current size, so showing
## or hiding the line never changes the answer: a line shown and then taken
## back would let the info block's scroll bar come and go, and its wrapped
## labels follow one sort late, without end. In the compact layout not while
## the status line is cut to one line. A snug tall rail grows for it while
## it still fits the window.
func _fit_key_line() -> void:
	if key_line == null or _info == null or _column == null or _column.size.x < 60.0 or not _key_line_wanted:
		return
	var needed: float = _key_line_height(_column.size.x)
	var gap: float = float(_column.get_theme_constant(&"separation"))
	var fits: bool = false
	if _rail_snug:
		# TALL RAIL: the rail is as tall as its parts; the line fits while
		# the rail with it still fits the window.
		var shown: float = key_line.custom_minimum_size.y + gap if key_line.visible else 0.0
		var need: float = ceilf(_panel.get_combined_minimum_size().y) - shown
		fits = need + needed + gap <= size.y - edge_for(size) * 2.0 + 0.5
	else:
		var room: float = _key_line_room()
		fits = room > 0.0 and _info.get_combined_minimum_size().y + needed + gap <= room + 0.5 \
			and not (_compact and _status_label != null and _status_label.max_lines_visible == 1)
	_key_line_yielded = not fits
	if fits:
		_show_key_line(needed)
	else:
		key_line.visible = false


## KEY LINE: the height the column gives the info block while the key line
## is hidden: its height less every other shown row and the gaps between.
func _key_line_room() -> float:
	var gap: float = float(_column.get_theme_constant(&"separation"))
	var room: float = _column.size.y
	var rows: int = 0
	for child: Node in _column.get_children():
		var row: Control = child as Control
		if row == null or not row.visible or row.is_set_as_top_level() or row == key_line:
			continue
		rows += 1
		if row != _info_scroll:
			room -= row.get_combined_minimum_size().y
	return room - gap * float(maxi(0, rows - 1))


## KEY LINE: the height of the line at `width` px (its words wrap). Kept
## per text and width: measuring wakes the label's layout, which would
## otherwise call the fits that ask again, without end.
func _key_line_height(width: float) -> float:
	var text: String = key_line.get_parsed_text()
	if _key_line_measure.get(&"text", "") == text and is_equal_approx(float(_key_line_measure.get(&"width", -1.0)), width):
		return float(_key_line_measure[&"height"])
	if not is_equal_approx(key_line.size.x, width):
		key_line.size = Vector2(maxf(1.0, width), key_line.size.y)
	var height: float = ceilf(float(key_line.get_content_height()))
	_key_line_measure = {&"text": text, &"width": width, &"height": height}
	return height


## KEY LINE: shows the line `height` px tall (its own minimum, not
## fit_content: a label that sizes itself from its width would be laid out
## once at a narrower width's height first).
func _show_key_line(height: float) -> void:
	key_line.custom_minimum_size = Vector2(0.0, height)
	key_line.visible = true


## KEY LINE: writes the line again (after a reveal, a binding, the language
## or key hints coming or going) and shows it only while key hints show.
func _refresh_key_line() -> void:
	if key_line == null:
		return
	var text: String = key_line_text()
	_key_line_wanted = Keycap.hints_shown() and not text.is_empty()
	_key_line_yielded = _key_line_yielded and _key_line_wanted
	if _portrait:
		# Upright the panel's layout decides (_layout_portrait(), KEY LINE);
		# every caller lays out again after this.
		if not _key_line_wanted:
			key_line.visible = false
	if text.is_empty():
		key_line.clear()
		key_line.accessibility_name = ""
	else:
		Keycap.fill_rich_text(key_line, text, KEY_LINE_PX)
	if not _portrait:
		if not _key_line_wanted:
			key_line.visible = false
		elif not key_line.visible:
			# It comes in through _fit_key_line(), measured (KEY LINE).
			_key_line_yielded = true
			_queue_fit_key_line()


## REVEAL: whether the control with node name `id` is shown by the last
## apply_reveal() (true for every id before it, and for ids it does not
## manage).
func revealed(id: StringName) -> bool:
	return not _reveal_hidden.has(id)


## The Tutorial pill is shown: the level has something to show and the
## reveal shows it.
func _tutorial_shown() -> bool:
	return _tutorial_available and revealed(&"TutorialButton")


## REVEAL: the edit row hides itself while none of its children is shown
## (level 1 has neither Rotate nor Remove), so its line and gap go.
func _sync_edit_row() -> void:
	if _edit_row == null:
		return
	var any: bool = false
	for child: Node in _edit_row.get_children():
		var control: Control = child as Control
		if control != null and control.visible:
			any = true
			break
	_edit_row.visible = any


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


## Last read-only info control (the collector progress list).
## Portrait: the first is the wave readout under the level name (the
## TitleRow), then the StripFlow in STRIP ORDER: wave list, score, gauge,
## combos, collectors (the language button is reached from the title row).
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
	# The tight boxes hold the old colours; _apply_compact() makes them again.
	_buttons_tight = false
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
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	add_child(_panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", SEPARATION)
	# The board is always left to right (game_board.gd); inside the rail,
	# rows and text follow the language (Hebrew mirrors them, spec 15.22).
	column.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_panel.add_child(column)
	_column = column

	# Info block (scrolls only when a large font scale or a short window makes
	# it too tall).
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "InfoScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Tab to an info control scrolls it into view (large font scales).
	scroll.follow_focus = true
	column.add_child(scroll)
	var info: VBoxContainer = VBoxContainer.new()
	info.name = "Info"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", SEPARATION)
	scroll.add_child(info)
	_info = info
	_info_scroll = scroll
	scroll.resized.connect(_fit_status_lines)
	# The info block grows (a longer status, a wave list) without the scroll moving.
	info.minimum_size_changed.connect(_queue_fit_key_line)

	_level_label = Label.new()
	_level_label.text = I18n.t("Level")
	_level_label.theme_type_variation = UiStyle.HEADER_LARGE
	_level_label.name = "LevelLabel"
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_label.clip_text = true
	_level_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_label.resized.connect(_fit_level_title)
	# The title row: the level title with the score under it and, at the
	# right end, the language button (spec 15.22; it opens the seven flags in a
	# popup). The button sits beside both, so its 44 px target never makes
	# the info block taller than the title and the score already are.
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.name = "TitleRow"
	title_row.add_theme_constant_override(&"separation", ROW_GAP)
	info.add_child(title_row)
	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.name = "TitleColumn"
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_column.add_theme_constant_override(&"separation", SEPARATION)
	title_row.add_child(title_column)
	_title_column = title_column
	title_column.add_child(_level_label)
	language_picker = LanguagePicker.new()
	language_picker.compact = true
	language_picker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	title_row.add_child(language_picker)

	score_display = ScoreDisplay.new()
	score_display.name = "ScoreDisplay"
	title_column.add_child(score_display)

	combo_goals = ComboGoals.new()
	combo_goals.name = "ComboGoals"
	info.add_child(combo_goals)

	entropy_gauge = EntropyGauge.new()
	entropy_gauge.name = "EntropyGauge"
	entropy_gauge.balance_hints = true  # predicted value, advice row, announcements (spec 15.13)
	info.add_child(entropy_gauge)

	# The wave block: one readout that is also the heading of the per-source
	# list right under it (spec 15.14, 5.3).
	wave_indicator = WaveIndicator.new()
	wave_indicator.name = "WaveIndicator"
	info.add_child(wave_indicator)
	wave_preview = WavePreview.new()
	wave_preview.name = "WavePreview"
	info.add_child(wave_preview)

	# Collector rows (no title: each row starts with its "C1" tag; the
	# accessible name says "Collectors: ...").
	if _portrait:
		_zones_box = HFlowContainer.new()
		_zones_box.add_theme_constant_override(&"h_separation", ZONE_ROW_GAP)
		_zones_box.add_theme_constant_override(&"v_separation", 4)
	else:
		_zones_box = VBoxContainer.new()
		_zones_box.add_theme_constant_override(&"separation", 4)
	_zones_box.name = "ZoneProgress"
	_zones_box.focus_mode = Control.FOCUS_ALL
	_zones_box.draw.connect(_draw_zone_focus)
	_zones_box.focus_entered.connect(_zones_box.queue_redraw)
	_zones_box.focus_exited.connect(_zones_box.queue_redraw)
	info.add_child(_zones_box)

	_status_label = Label.new()
	_status_label.theme_type_variation = UiStyle.LABEL_STATUS
	_status_label.name = "Status"
	_status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(_status_label)

	# Controls (always visible). No "OPERATORS" title (style spec 4.3 item
	# 5): the tiles carry their key number and name; the tray keeps the group
	# name for screen readers.
	operator_tray = OperatorTray.new()
	operator_tray.name = "OperatorTray"
	operator_tray.accessibility_name = I18n.t("Operators")
	operator_tray.set_meta(AriaSupport.GROUP_META, true)
	operator_tray.operator_chosen.connect(_on_operator_chosen)
	# The operators keep their key order (1 to 4) in every language.
	operator_tray.layout_direction = Control.LAYOUT_DIRECTION_LTR
	column.add_child(operator_tray)

	# Flow containers: the buttons wrap instead of widening the panel when a
	# large font scale makes them too wide for one row.
	var edit_row: HFlowContainer = HFlowContainer.new()
	edit_row.name = "EditRow"
	edit_row.add_theme_constant_override(&"h_separation", ROW_GAP)
	edit_row.add_theme_constant_override(&"v_separation", SEPARATION)
	column.add_child(edit_row)
	_edit_row = edit_row
	# Key names in the labels and descriptions come from refresh_key_hints().
	rotate_button = _rail_button(I18n.t("Rotate"), I18n.t("Rotate operator"), "")
	rotate_button.name = "RotateButton"
	HudIcons.attach(rotate_button, &"rotate")
	rotate_button.pressed.connect(_emit_pressed.bind(&"rotate_pressed"))
	edit_row.add_child(rotate_button)
	remove_button = _rail_button(I18n.t("Remove"), I18n.t("Remove operator"), "")
	remove_button.name = "RemoveButton"
	HudIcons.attach(remove_button, &"remove")
	remove_button.pressed.connect(_emit_pressed.bind(&"remove_pressed"))
	edit_row.add_child(remove_button)

	# The timer and the Pulse button: stacked, or side by side (timer first)
	# in the compact layout (_apply_compact()).
	_pulse_row = BoxContainer.new()
	_pulse_row.name = "PulseRow"
	_pulse_row.vertical = true
	_pulse_row.add_theme_constant_override(&"separation", SEPARATION)
	column.add_child(_pulse_row)
	pulse_timer = PulseTimer.new()
	pulse_timer.name = "PulseTimer"
	_pulse_row.add_child(pulse_timer)

	pulse_button = Keycap.KeyButton.new()
	pulse_button.focus_mode = Control.FOCUS_ALL
	pulse_button.accessibility_name = I18n.t("Start pulse")
	pulse_button.name = "PulseButton"
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE
	pulse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pulse_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON_PRIMARY)
	pulse_button.draw.connect(_draw_pulse_glow)
	# The play triangle and the word (ICON BUTTONS); the glow is drawn first.
	HudIcons.attach_with_word(pulse_button, &"play", I18n.t("Pulse"))
	pulse_button.pressed.connect(_emit_pressed.bind(&"pulse_pressed"))
	# The Pulse button's row: the rewind buttons sit left of it (spec 15.19),
	# or in the button row when this row is full (_place_rewind()).
	_pulse_line = HBoxContainer.new()
	_pulse_line.name = "PulseLine"
	_pulse_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pulse_line.add_theme_constant_override(&"separation", SEPARATION)
	_pulse_row.add_child(_pulse_line)
	rewind_control = RewindControl.new()
	rewind_control.press_released.connect(_on_rewind_press_released)
	_pulse_line.add_child(rewind_control)
	_pulse_line.add_child(pulse_button)

	var button_row: HFlowContainer = HFlowContainer.new()
	button_row.name = "ButtonRow"
	button_row.add_theme_constant_override(&"h_separation", ROW_GAP)
	button_row.add_theme_constant_override(&"v_separation", SEPARATION)
	column.add_child(button_row)
	_button_row = button_row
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
	menu_button = _rail_button(I18n.t("Menu"), I18n.t("Menu"), "")
	menu_button.name = "MenuButton"
	HudIcons.attach(menu_button, &"menu")
	menu_button.pressed.connect(_emit_pressed.bind(&"menu_pressed"))
	settings_button = _rail_button(I18n.t("Settings"), I18n.t("Settings"), I18n.t("Opens the accessibility settings."))
	settings_button.name = "SettingsButton"
	HudIcons.attach(settings_button, &"settings")
	settings_button.pressed.connect(_emit_pressed.bind(&"settings_pressed"))
	mistakes_button = _rail_button(I18n.t("Hide notes"), I18n.t("Notes"), "")
	mistakes_button.name = "MistakesButton"
	mistakes_button.toggle_mode = true
	mistakes_button.button_pressed = true
	mistakes_button.visible = false
	mistakes_button.toggled.connect(_on_mistakes_toggled)
	_refresh_mistakes_button()
	# Settings stays last: it is the end of the Tab order (last_focus()).
	for button: Button in [hint_button, tutorial_button, restart_button, menu_button, mistakes_button, settings_button]:
		# The icon buttons stay round (ICON BUTTONS); the mistakes toggle
		# keeps its word and stretches.
		if not HudIcons.is_icon_only(button):
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button_row.add_child(button)

	key_line = Keycap.make_rich_label(KEY_LINE_PX)
	key_line.name = "KeyLine"
	# Its height is measured and set where it is shown (_show_key_line()).
	key_line.fit_content = false
	# Words follow the language (Hebrew mirrors them), like the rail.
	key_line.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	key_line.visible = false
	column.add_child(key_line)


## The portrait form (PORTRAIT in the header): the same nodes as the rail,
## in other containers. Runs once, after _build().
func _build_portrait() -> void:
	_panel.name = "ControlPanel"
	# The info strip: the info block's ScrollContainer, at the top of the HUD.
	AriaSupport.move_subtree(_info_scroll, self, false)
	_info_scroll.name = "InfoStrip"
	# The strip is placed left to right like the board; its lines follow the
	# language (Hebrew mirrors them, spec 15.22).
	_info.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	# The strip shows all of itself (no bar) unless it is cut (STRIP CUT in
	# PORTRAIT); a tap never scrolls it, Tab scrolls it only for a visible
	# focus (_on_strip_focus()).
	_info_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_info_scroll.follow_focus = false
	# Its first line: the level name over the wave readout, the language
	# button beside both (TitleRow). Under it the StripFlow (STRIP ORDER in
	# PORTRAIT).
	AriaSupport.move_subtree(wave_indicator, _title_column, false)
	entropy_gauge.thin = true
	_strip_flow = HFlowContainer.new()
	_strip_flow.name = "StripFlow"
	_strip_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip_flow.add_theme_constant_override(&"h_separation", STRIP_GAP_H)
	_strip_flow.add_theme_constant_override(&"v_separation", UiStyle.COMPACT_GAP)
	_info.add_child(_strip_flow)
	_info.move_child(_title_column.get_parent(), 0)
	_info.move_child(_strip_flow, 1)
	for part: Control in _strip_parts_all():
		AriaSupport.move_subtree(part, _strip_flow, false)
		part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		part.minimum_size_changed.connect(_on_strip_lines_changed)
	score_display.size_flags_horizontal = Control.SIZE_FILL
	wave_preview.content_changed.connect(_on_strip_lines_changed)
	# The first line's height follows the wave readout, whose pips wrap with
	# its width: lay out again when it changes.
	(_title_column.get_parent() as Control).minimum_size_changed.connect(_on_strip_lines_changed)
	# Arrow keys move by the strip's visual lines (_link_strip()).
	for box: Container in [_info, _strip_flow]:
		box.sort_children.connect(_queue_link_strip)
	# The control panel, top to bottom: the status line with the wave timer
	# beside it, the tray, the edit row (Rotate, Remove, the mistakes toggle,
	# the rewind buttons and any button of the last row that fits there), and
	# the last row: Pulse at the right end (left in right to left), the
	# other buttons before it. Pulse comes first in that row's tree, so the
	# Tab order still ends with Settings; the row is laid out in the
	# opposite direction to put it last on screen.
	_status_row = BoxContainer.new()
	_status_row.name = "StatusRow"
	_status_row.add_theme_constant_override(&"separation", UiStyle.COMPACT_GAP)
	_column.add_child(_status_row)
	_column.move_child(_status_row, 0)
	AriaSupport.move_subtree(_status_label, _status_row, false)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	AriaSupport.move_subtree(pulse_timer, _status_row, false)
	AriaSupport.move_subtree(rewind_control, _edit_row, false)
	rewind_control.wide = false
	AriaSupport.move_subtree(_button_row, _pulse_row, false)
	_pulse_row.vertical = false
	_pulse_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pulse_line.size_flags_vertical = Control.SIZE_FILL
	_pulse_line.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_button_row.size_flags_horizontal = Control.SIZE_FILL
	_button_row.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	# PULSE ROW: on a phone Pulse is one row tall (at least its primary
	# height), centred in the last row; the room above it goes to the board.
	pulse_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER if _phone_width() else Control.SIZE_EXPAND_FILL
	# Room the panel keeps for the tallest Pulse label goes to the last row,
	# so Pulse stays at the bottom edge in every mode.
	_pulse_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for flow: HFlowContainer in [_edit_row, _button_row]:
		flow.add_theme_constant_override(&"h_separation", UiStyle.COMPACT_GAP)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_info_scroll.anchor_left = 0.0
	_info_scroll.anchor_right = 1.0
	_info_scroll.anchor_top = 0.0
	_info_scroll.anchor_bottom = 0.0


func _queue_link_strip() -> void:
	if not _strip_link_queued:
		_strip_link_queued = true
		_link_strip.call_deferred()


## Portrait: the strip's focusable controls linked by visual line
## (Main.link_lines(), spec 15.25 "Wrapped rows"): Left / Right along a line
## (mirrored in right to left), Up / Down to the nearest control of the line
## above / below. Down from the last line and Up from the first are left to
## Godot, so they leave the strip (to the board, or the window's top).
## Lines are read from the laid-out rects: a control whose top is below the
## bottom of the line so far starts a new line.
func _link_strip() -> void:
	_strip_link_queued = false
	if not _portrait or _info == null or not is_inside_tree():
		return
	var controls: Array[Control] = []
	_collect_focusable(_info, controls)
	controls.sort_custom(func(a: Control, b: Control) -> bool:
		var ra: Rect2 = a.get_global_rect()
		var rb: Rect2 = b.get_global_rect()
		if not is_equal_approx(ra.position.y, rb.position.y):
			return ra.position.y < rb.position.y
		return ra.position.x < rb.position.x)
	var lines: Array = []
	var bottom: float = -INF
	for control: Control in controls:
		var rect: Rect2 = control.get_global_rect()
		if lines.is_empty() or rect.position.y >= bottom - 0.5:
			lines.append([] as Array[Control])
			bottom = rect.end.y
		else:
			bottom = maxf(bottom, rect.end.y)
		(lines[lines.size() - 1] as Array[Control]).append(control)
	# link_row() wants each line in the container's order: left to right, or
	# right to left where the line is mirrored (parts of a line may start
	# lower: they are centred in its height).
	for line: Array[Control] in lines:
		line.sort_custom(func(a: Control, b: Control) -> bool:
			return a.get_global_rect().get_center().x < b.get_global_rect().get_center().x)
		if not line.is_empty() and line[0].is_layout_rtl():
			line.reverse()
	Shell.link_lines(lines)
	if not lines.is_empty():
		for control: Control in lines[0]:
			control.focus_neighbor_top = NodePath()
		for control: Control in lines[lines.size() - 1]:
			control.focus_neighbor_bottom = NodePath()


## The visible controls under `node` that take keyboard focus.
static func _collect_focusable(node: Node, into: Array[Control]) -> void:
	for child: Node in node.get_children():
		var control: Control = child as Control
		if control == null or not control.visible:
			continue
		if control.focus_mode == Control.FOCUS_ALL:
			into.append(control)
		_collect_focusable(control, into)


func _on_strip_lines_changed() -> void:
	if not _laying_out and not _strip_relayout_queued:
		_strip_relayout_queued = true
		_strip_relayout.call_deferred()


func _strip_relayout() -> void:
	_strip_relayout_queued = false
	_layout_portrait()


## The strip's parts under its first line, in STRIP ORDER (see PORTRAIT).
func _strip_parts_all() -> Array[Control]:
	return [wave_preview, score_display, entropy_gauge, combo_goals, _zones_box]


## Portrait: a focus that moves into a cut strip by keyboard scrolls it into
## view (follow_focus is off, so a tap never scrolls the strip).
func _on_strip_focus(control: Control) -> void:
	if control == null or not _strip_cut or not _info.is_ancestor_of(control):
		return
	_scroll_strip_to.call_deferred(control)


func _scroll_strip_to(control: Control) -> void:
	if is_instance_valid(control) and control.has_focus(true) and _strip_cut:
		_info_scroll.ensure_control_visible(control)


## The control panel's box in the portrait form: the calm backing (Dark
## Stage Phase 2) with PORTRAIT_PAD_H / PORTRAIT_PAD_V padding, as the strip.
func _portrait_box() -> StyleBox:
	return UiStyle.calm_box(PORTRAIT_PAD_H, PORTRAIT_PAD_V)




## The room a box's content margins take, left + right and top + bottom.
## A ScrollContainer places its child inside the panel's content margins, not
## inside its minimum size (a box's minimum can be larger than its margins).
static func box_margins(box: StyleBox) -> Vector2:
	if box == null:
		return Vector2.ZERO
	return Vector2(box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT),
		box.get_margin(SIDE_TOP) + box.get_margin(SIDE_BOTTOM))


## Portrait: sizes the strip's parts for an inner width of `width` (each at
## its own one-line width, at most `width`: their custom_minimum_size.x) and
## returns strip_plan() for them under the TitleRow.
func _plan_strip(width: float, strip_box: StyleBox) -> Dictionary:
	var items: Array[Vector2] = []
	for part: Control in _strip_parts_all():
		if not part.visible:
			continue
		var want: Vector2 = Vector2.ZERO
		if part == wave_preview:
			want = wave_preview.strip_size(width)
		elif part == score_display:
			want = score_display.strip_size(width)
		elif part == combo_goals:
			want = combo_goals.strip_size(width)
		elif part == _zones_box:
			want = _zones_strip_size(width)
		else:
			var gauge_min: Vector2 = part.get_combined_minimum_size()
			want = Vector2(minf(maxf(STRIP_GAUGE_WIDTH, gauge_min.x), width), gauge_min.y)
		if want.x <= 0.0:
			continue
		want.x = minf(ceilf(want.x), width)
		if not is_equal_approx(part.custom_minimum_size.x, want.x):
			part.custom_minimum_size.x = want.x
		# The flow measures its children in whole pixels (rounded down), and
		# a part's own minimum may be wider than the width it was given.
		items.append(Vector2(floorf(maxf(want.x, part.get_combined_minimum_size().x)), want.y))
	var title_h: float = (_title_column.get_parent() as Control).get_combined_minimum_size().y
	return strip_plan(title_h, items, width, float(STRIP_GAP_H), float(UiStyle.COMPACT_GAP), box_margins(strip_box).y)


## STRIP PLAN (pure): the strip's lines. `title_h` is its first line (the
## TitleRow), `items` the parts under it (their widths and heights), laid out
## like the StripFlow (flow_lines() in `width`, `h_gap` between parts,
## `v_gap` between lines), `box_v` the strip box's top + bottom padding.
## Returns {lines: the line of each item, heights: each line's height,
## bottoms: the strip's height when it shows its first line only ([0]) or
## up to the end of line k ([k + 1]), full: the whole strip's height}.
static func strip_plan(title_h: float, items: Array[Vector2], width: float, h_gap: float, v_gap: float, box_v: float) -> Dictionary:
	var widths: Array[float] = []
	for item: Vector2 in items:
		widths.append(minf(item.x, width))
	var lines: Array[int] = flow_lines(widths, width, h_gap)
	var heights: Array[float] = []
	for index: int in items.size():
		while heights.size() <= lines[index]:
			heights.append(0.0)
		heights[lines[index]] = maxf(heights[lines[index]], items[index].y)
	var bottoms: Array[float] = [box_v + title_h]
	for height: float in heights:
		bottoms.append(bottoms[bottoms.size() - 1] + v_gap + height)
	return {&"lines": lines, &"heights": heights, &"bottoms": bottoms, &"full": bottoms[bottoms.size() - 1]}


## Upright windows narrower than SMALL_PHONE_MIN_W or shorter than
## SMALL_PHONE_MIN_H are small phones: the cell floor there is
## UiStyle.PORTRAIT_MIN_CELL (portrait_floor()). 360 wide is the common
## Android, and 375x635 an iPhone with Safari's bars; both keep 44 (spec 15.35).
## The numbers live in BoardLayout (spec 15.34 draft); these are aliases.
const SMALL_PHONE_MIN_W: float = BoardLayout.SMALL_PHONE_MIN_W
const SMALL_PHONE_MIN_H: float = BoardLayout.SMALL_PHONE_MIN_H
## The cell floors the strip gives way to (spec 15.25 amendment 2026-11-21).
const PORTRAIT_FLOOR_EARLY: float = BoardLayout.FLOOR
const PORTRAIT_FLOOR_LATE: float = BoardLayout.FLOOR_LATE
const PORTRAIT_FLOOR_LAST_EARLY: int = BoardLayout.FLOOR_LAST_EARLY


## The cell floor (pure): the strip shows all of itself while the board's
## cell stays at least this. UiStyle.PORTRAIT_MIN_CELL (24) on a small phone
## (`view` under SMALL_PHONE_MIN_W x SMALL_PHONE_MIN_H), else 44 on levels 1-12 and 28 after them.
## BoardLayout.cell_floor() for the upright form holds the rule.
static func portrait_floor(view: Vector2, level: int) -> float:
	return BoardLayout.cell_floor(view, UiStyle.FORM_UPRIGHT, level)


## STRIP CUT (pure): how much of the strip shows. `bottoms` from
## strip_plan(); `avail_h` the height between the window's edges less the
## panel; `rows` the grid's rows; `width_cell` the cell the width allows;
## `margin` the board's top and bottom margin; `floor_px` portrait_floor().
## The floor is never above what the width or the strip's first line alone
## allow. The whole strip when the cell keeps the floor, else with the
## margins at 0, else the strip's last lines go one by one (each with the
## margin, then without). When even the first line alone leaves less than
## UiStyle.PORTRAIT_MIN_CELL, the margins shrink and `cell` is that smaller
## cell (the board keeps the minimum; a caller compares choices by it).
## Returns {cut: lines under the first that show (bottoms.size() - 1 = all),
## strip_h, margin_v, cell, floor: the floor it kept (floor_px lowered as
## above), whole: the cell the whole strip would leave without margins (a
## cut strip is a fallback only when whole < floor)}.
static func strip_cut(bottoms: Array[float], avail_h: float, rows: float, width_cell: float, margin: float, floor_px: float) -> Dictionary:
	var cell_for: Callable = func(strip: float, gap: float) -> float:
		return floorf(minf(width_cell, (avail_h - gap * 2.0 - strip) / maxf(1.0, rows)))
	var floor_eff: float = minf(floor_px, minf(floorf(width_cell), float(cell_for.call(bottoms[0], 0.0))))
	var whole: float = cell_for.call(bottoms[bottoms.size() - 1], 0.0)
	for k: int in range(bottoms.size() - 1, -1, -1):
		for gap: float in [margin, 0.0]:
			var cell: float = cell_for.call(bottoms[k], gap)
			if cell >= floor_eff and cell >= UiStyle.PORTRAIT_MIN_CELL:
				return {&"cut": k, &"strip_h": bottoms[k], &"margin_v": gap, &"cell": cell, &"floor": floor_eff, &"whole": whole}
	var low: float = UiStyle.PORTRAIT_MIN_CELL
	var margin_v: float = clampf(floorf((avail_h - bottoms[0] - maxf(1.0, rows) * low) * 0.5), 0.0, margin)
	return {&"cut": 0, &"strip_h": bottoms[0], &"margin_v": margin_v, &"cell": cell_for.call(bottoms[0], 0.0), &"floor": floor_eff, &"whole": whole}


## strip_cut()'s choice with the strip kept at line `k` of `bottoms` (pure):
## the board's margins stay while the cell keeps `floor_px`, else they give
## way to 0 first, then the cell, which may fall under the floor (the cue's
## lines, CUE LINES in PORTRAIT); a `cell` under `floor_px` means it does
## not fit. Returns {cut: k, strip_h, margin_v, cell}.
static func strip_keep(bottoms: Array[float], k: int, avail_h: float, rows: float, width_cell: float, margin: float, floor_px: float = UiStyle.PORTRAIT_MIN_CELL) -> Dictionary:
	var cell: float = 0.0
	for gap: float in [margin, 0.0]:
		cell = floorf(minf(width_cell, (avail_h - gap * 2.0 - bottoms[k]) / maxf(1.0, rows)))
		if cell >= floor_px - 0.001 or gap == 0.0:
			return {&"cut": k, &"strip_h": bottoms[k], &"margin_v": gap, &"cell": cell}
	return {&"cut": k, &"strip_h": bottoms[k], &"margin_v": 0.0, &"cell": cell}


## Whether the portrait status line takes its second line (pure).
## `one` / `two` are strip_cut()'s choices with the panel at one and at two
## status lines. Never when the second line shows less of the strip, nor
## when it would take the cell under UiStyle.PORTRAIT_MIN_CELL (the page
## height portrait_min_height() counts one line). `touch` (key hints hidden;
## the touch help line "Tap again to turn, hold to remove, drag to move"
## wants two lines and is cut in one): where the floor is a touch target
## (`floor_px` >= UiStyle.SIZE_TARGET, levels 1-12) the cell gives way down
## to it (never under the one-line cell when that is already below it);
## under a smaller floor the help line wins down to PORTRAIT_MIN_CELL.
## With key hints only when the cell stays the same. `one_whole`: the
## one-line choice shows the whole strip. A whole strip never gives a line
## for it; a strip that already scrolls (the fallback) gives one more line
## to the touch help line, the board keeping its floor.
static func status_second_line(one: Dictionary, two: Dictionary, touch: bool, floor_px: float, one_whole: bool = true) -> bool:
	var cell_one: float = float(one[&"cell"])
	var cell_two: float = float(two[&"cell"])
	if cell_two < UiStyle.PORTRAIT_MIN_CELL:
		return false
	if int(two[&"cut"]) != int(one[&"cut"]):
		return touch and not one_whole and cell_two >= minf(floor_px, cell_one) - 0.001
	if is_equal_approx(cell_two, cell_one):
		return true
	if not touch:
		return false
	if floor_px < UiStyle.SIZE_TARGET:
		return true
	return cell_two >= minf(floor_px, cell_one) - 0.001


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


## Height of `controls` laid out by flow_lines() in `width` (`v_gap` between
## lines); 0 for none.
static func flow_height(controls: Array[Control], width: float, gap: float, v_gap: float) -> float:
	var widths: Array[float] = []
	for control: Control in controls:
		widths.append(control.get_combined_minimum_size().x)
	var lines: Array[int] = flow_lines(widths, width, gap)
	var heights: Dictionary[int, float] = {}
	for index: int in controls.size():
		heights[lines[index]] = maxf(heights.get(lines[index], 0.0), controls[index].get_combined_minimum_size().y)
	var total: float = 0.0
	for line: int in heights:
		total += heights[line]
	return total + v_gap * float(maxi(0, heights.size() - 1))


## One line's width of `controls` with `gap` between them.
static func line_width(controls: Array[Control], gap: float) -> float:
	var total: float = 0.0
	for control: Control in controls:
		total += control.get_combined_minimum_size().x
	return total + gap * float(maxi(0, controls.size() - 1))


## PORTRAIT, REVEAL: the buttons of `row` (laid out as `controls` in
## `width`) stretch along their line unless one would then cover more than
## `pulse_area`, the Pulse button's area; then they keep their own widths,
## centred, so Pulse stays the largest button.
func _limit_stretch(row: FlowContainer, controls: Array[Control], width: float, gap: float, pulse_area: float) -> void:
	var widths: Array[float] = []
	for control: Control in controls:
		widths.append(control.get_combined_minimum_size().x)
	var lines: Array[int] = flow_lines(widths, width, gap)
	var stretch: bool = true
	for line: int in (lines.back() + 1 if not lines.is_empty() else 0):
		var used: float = -gap
		var count: int = 0
		for index: int in lines.size():
			if lines[index] == line:
				used += widths[index] + gap
				count += 1
		for index: int in lines.size():
			if lines[index] == line:
				var stretched: float = widths[index] + (width - used) / float(count)
				if stretched * controls[index].get_combined_minimum_size().y > pulse_area + 0.5:
					stretch = false
	row.alignment = FlowContainer.ALIGNMENT_BEGIN if stretch else FlowContainer.ALIGNMENT_CENTER
	for control: Control in controls:
		# An icon button stays a round 44 px pill (ICON BUTTONS).
		if control is Button and not HudIcons.is_icon_only(control):
			control.size_flags_horizontal = Control.SIZE_EXPAND_FILL if stretch else Control.SIZE_FILL


## Puts `control` into `home` at `index` (keeping a focused button's focus).
func _place(control: Control, home: Container, index: int) -> void:
	if control == rewind_control and _keep_rewind_put():
		return
	if control.get_parent() != home:
		var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		var had_focus: bool = focused != null and (focused == control or control.is_ancestor_of(focused))
		if control == rewind_control:
			rewind_control.cancel_press()
		AriaSupport.move_subtree(control, home, false)
		if had_focus and focused.is_visible_in_tree():
			focused.grab_focus.call_deferred()
	if control.get_index() != index:
		home.move_child(control, index)


## The control panel's button rows for `inner` px with `gap` gaps. The edit row holds Rotate, Remove, the
## mistakes toggle (while it is visible and `with_mistakes`; else it is in
## the strip, MISTAKES TOGGLE in PORTRAIT) and the rewind buttons; the last
## row the other buttons beside Pulse (`pulse_w` wide). While that row does not fit on one line, a
## button of it (never Settings) that fits on the edit row's last line
## without a new line moves there. Returns edit, last (Array[Control]),
## buttons_w (the last row's width), edit_h, last_h, one_line (the last
## row fits beside Pulse on one line) and edit_w (the edit row on one line).
func _portrait_rows(inner: float, gap: float, pulse_w: float, with_mistakes: bool = true) -> Dictionary:
	# REVEAL: hidden controls take no room in either row.
	var edit: Array[Control] = _shown_only([rotate_button, remove_button])
	if mistakes_button.visible and with_mistakes:
		edit.append(mistakes_button)
	if rewind_control.visible:
		edit.append(rewind_control)
	var last: Array[Control] = _shown_only([hint_button, restart_button, menu_button, settings_button])
	var candidates: Array[Control] = _shown_only([hint_button, restart_button, menu_button])
	# TUTORIAL PILL in PORTRAIT: at the end of the edit row when it adds no
	# line there (and on an upright tablet does not take the tray's line),
	# else in the last row after Hint, where it may move up like Hint.
	if _tutorial_shown():
		var edit_widths: Array[float] = []
		for control: Control in edit:
			edit_widths.append(control.get_combined_minimum_size().x)
		var lines_before: int = 0 if edit_widths.is_empty() else flow_lines(edit_widths, inner, gap).back() + 1
		var pill_w: float = tutorial_button.get_combined_minimum_size().x
		edit_widths.append(pill_w)
		var keeps_line: bool = flow_lines(edit_widths, inner, gap).back() + 1 == lines_before
		if keeps_line and size.x > UiStyle.PORTRAIT_MAX_WIDTH + 0.5:
			# The tray's line is judged without the rewind buttons, which may
			# move to the last row (below).
			var tray_w: float = operator_tray.get_combined_minimum_size().x
			var core: Array[Control] = edit.duplicate()
			core.erase(rewind_control)
			var core_w: float = line_width(core, gap)
			keeps_line = tray_line_fits(tray_w, core_w + gap + pill_w, inner, float(TRAY_LINE_GAP)) \
				or not tray_line_fits(tray_w, core_w, inner, float(TRAY_LINE_GAP))
		if keeps_line:
			edit.append(tutorial_button)
		else:
			last.insert(1, tutorial_button)
			candidates.insert(1, tutorial_button)
	for candidate: Control in candidates:
		if line_width(last, gap) + gap + pulse_w <= inner + 0.5:
			break
		var widths: Array[float] = []
		for control: Control in edit:
			widths.append(control.get_combined_minimum_size().x)
		var before: int = 0 if widths.is_empty() else flow_lines(widths, inner, gap).back() + 1
		widths.append(candidate.get_combined_minimum_size().x)
		if flow_lines(widths, inner, gap).back() + 1 == before:
			# Hint stays before the pill when both are up there.
			if candidate == hint_button and edit.has(tutorial_button):
				edit.insert(edit.find(tutorial_button), candidate)
			else:
				edit.append(candidate)
			last.erase(candidate)
	# TABLET PANEL in PORTRAIT: on an upright tablet the rewind buttons go
	# to the last row (before Settings) when that lets the tray and the edit
	# row share a line and the last row still fits beside Pulse.
	if size.x > UiStyle.PORTRAIT_MAX_WIDTH + 0.5 and edit.has(rewind_control):
		var tray_w: float = operator_tray.get_combined_minimum_size().x
		var tray_gap: float = float(TRAY_LINE_GAP)
		var without: Array[Control] = edit.duplicate()
		without.erase(rewind_control)
		var with_rewind: Array[Control] = last.duplicate()
		with_rewind.insert(with_rewind.find(settings_button), rewind_control)
		if not tray_line_fits(tray_w, line_width(edit, gap), inner, tray_gap) \
				and tray_line_fits(tray_w, line_width(without, gap), inner, tray_gap) \
				and line_width(with_rewind, gap) + gap + pulse_w <= inner + 0.5:
			edit = without
			last = with_rewind
	var one_line: float = line_width(last, gap)
	var widest: float = 0.0
	for control: Control in last:
		widest = maxf(widest, control.get_combined_minimum_size().x)
	var buttons_w: float = one_line
	if one_line + gap + pulse_w > inner + 0.5:
		buttons_w = maxf(widest, inner - pulse_w - gap)
	var result: Dictionary = {
		&"edit": edit,
		&"last": last,
		&"buttons_w": buttons_w,
		&"edit_h": flow_height(edit, inner, gap, gap),
		&"last_h": maxf(flow_height(last, buttons_w, gap, gap), _pulse_tallest),
		&"one_line": one_line + gap + pulse_w <= inner + 0.5,
		&"edit_w": line_width(edit, gap),
	}
	return result


## The control panel's height without its status row for the rows `rows`
## (a _portrait_rows() result): the tray, the edit row and the last row,
## one under the other, or on an upright tablet the tray and the edit row
## side by side when they fit (TABLET PANEL in PORTRAIT).
func _portrait_rest(rows: Dictionary, inner: float, gap: float, tray_h: float) -> float:
	var box_y: float = _panel.get_theme_stylebox(&"panel").get_minimum_size().y
	if size.x > UiStyle.PORTRAIT_MAX_WIDTH + 0.5 \
			and tray_line_fits(operator_tray.get_combined_minimum_size().x, float(rows[&"edit_w"]), inner, float(TRAY_LINE_GAP)):
		return box_y + gap * 2.0 + maxf(tray_h, float(rows[&"edit_h"])) + float(rows[&"last_h"])
	# An edit row with nothing shown is hidden (REVEAL): no gap for it.
	var gaps: float = 3.0 if not (rows[&"edit"] as Array).is_empty() else 2.0
	return box_y + tray_h + gap * gaps + float(rows[&"edit_h"]) + float(rows[&"last_h"])


## TABLET PANEL (pure): whether the tray (`tray_w` wide) and the edit row
## on one line (`edit_w`) fit `inner` px side by side with `gap` between.
static func tray_line_fits(tray_w: float, edit_w: float, inner: float, gap: float) -> bool:
	return tray_w > 0.0 and edit_w > 0.0 and tray_w + gap + edit_w <= inner + 0.5


## TABLET PANEL: puts the tray and the edit row side by side in TrayLine
## (`on`, the edit row `edit_w` wide on one line) or back into the panel's
## column, one under the other. TrayLine exists only once it was needed, so
## a phone's tree is as it was. The focus stays where it is, and nothing
## moves while the rewind buttons in the edit row are pressed.
func _set_tray_line(on: bool, edit_w: float) -> void:
	if not on and _tray_line == null:
		return
	# A press of the rewind buttons in the edit row stays put (REWIND in the
	# header): moving the row would cancel it. The release lays out again.
	if rewind_control.get_parent() == _edit_row and (on != (operator_tray.get_parent() == _tray_line)) and _keep_rewind_put():
		return
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var moved: bool = false
	if on:
		if _tray_line == null:
			_tray_line = HBoxContainer.new()
			_tray_line.name = "TrayLine"
			_tray_line.add_theme_constant_override(&"separation", TRAY_LINE_GAP)
			# The operators first in reading order: on the left, on the
			# right in right to left (the tray pins its own keys' order).
			_tray_line.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
			_column.add_child(_tray_line)
		_column.move_child(_tray_line, _status_row.get_index() + 1)
		_tray_line.visible = true
		if operator_tray.get_parent() != _tray_line:
			AriaSupport.move_subtree(operator_tray, _tray_line, false)
			AriaSupport.move_subtree(_edit_row, _tray_line, false)
			moved = true
		_tray_line.move_child(operator_tray, 0)
		_edit_row.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
		_edit_row.size_flags_horizontal = Control.SIZE_SHRINK_END
		_edit_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_edit_row.custom_minimum_size.x = ceilf(edit_w)
	else:
		if operator_tray.get_parent() == _tray_line:
			var at: int = _tray_line.get_index()
			AriaSupport.move_subtree(operator_tray, _column, false)
			AriaSupport.move_subtree(_edit_row, _column, false)
			_column.move_child(operator_tray, at)
			_column.move_child(_edit_row, at + 1)
			moved = true
		_tray_line.visible = false
		_edit_row.size_flags_horizontal = Control.SIZE_FILL
		_edit_row.size_flags_vertical = Control.SIZE_FILL
		_edit_row.custom_minimum_size.x = 0.0
	if moved and focused != null and is_instance_valid(focused) and focused.is_inside_tree() and focused.is_visible_in_tree():
		focused.grab_focus.call_deferred()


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


## Portrait: the panel's rows beside Pulse with its word or with its icon
## only (`bare`): {bare, pulse_w, rows (the _portrait_rows() result), fits:
## the narrowest last row fits beside Pulse (wrapped if it must), one_line:
## on one line}.
func _portrait_pulse_rows(inner: float, gap: float, bare: bool, with_mistakes: bool = true) -> Dictionary:
	var pulse_w: float = maxf(UiStyle.SIZE_TARGET * 2.0, maxf(_pulse_planning_bare_width if bare else _pulse_planning_width, _skip_bare_width))
	var rows: Dictionary = _portrait_rows(inner, gap, pulse_w, with_mistakes)
	return {
		&"bare": bare,
		&"pulse_w": pulse_w,
		&"rows": rows,
		&"fits": float(rows[&"buttons_w"]) + gap + pulse_w <= inner + 0.5,
		&"one_line": bool(rows[&"one_line"]),
	}


## Portrait: Pulse with its word, unless the view is narrower than
## PULSE_WORD_MIN_WIDTH, or the last row does not fit beside it at all, or
## fits on one line only without the word, or takes less height without it. A _portrait_pulse_rows() result;
## the mistakes toggle counts in the edit row with `with_mistakes`.
func _pick_pulse_rows(inner: float, gap: float, with_mistakes: bool) -> Dictionary:
	if _pulse_word_dropped():
		return _portrait_pulse_rows(inner, gap, true, with_mistakes)
	var pick: Dictionary = _portrait_pulse_rows(inner, gap, false, with_mistakes)
	if not bool(pick[&"one_line"]):
		var bare_pick: Dictionary = _portrait_pulse_rows(inner, gap, true, with_mistakes)
		if bool(bare_pick[&"one_line"]) or not bool(pick[&"fits"]) or _rows_height(bare_pick) < _rows_height(pick) - 0.5:
			pick = bare_pick
	return pick


## The height of a _portrait_pulse_rows() result's two rows.
static func _rows_height(pick: Dictionary) -> float:
	var rows: Dictionary = pick[&"rows"]
	return float(rows[&"edit_h"]) + float(rows[&"last_h"])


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


## The portrait layout (PORTRAIT in the header): places the strip and the
## control panel, picks the panel's rows, the status line's lines and the
## strip's height, and works out board_area(). Emits board_area_changed when
## the area moved (unless `notify` is false: the board is asking).
func _layout_portrait(notify: bool = true) -> void:
	if _laying_out or _panel == null:
		return
	_laying_out = true
	var view: Vector2 = size
	pulse_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER if _phone_width() else Control.SIZE_EXPAND_FILL
	var edge: float = PORTRAIT_EDGE
	var margin: float = UiStyle.COMPACT_BOARD_MARGIN
	var gap: float = float(UiStyle.COMPACT_GAP)
	var panel_box: StyleBox = _panel.get_theme_stylebox(&"panel")
	var inner: float = maxf(UiStyle.SIZE_TARGET, view.x - edge * 2.0 - panel_box.get_minimum_size().x)
	operator_tray.compact = operator_tray.compact_width() <= inner
	var tray_h: float = operator_tray.get_combined_minimum_size().y
	# Pulse: room for its planning word and the replay's "Skip" (each only
	# when it fits, see REPLAY LABEL and ICON BUTTONS).
	_tighten_button_row(true)
	_pulse_button_widest()
	# _portrait_rows() places the Tutorial pill.
	if tutorial_button != null:
		tutorial_button.visible = _tutorial_shown()
	# Pulse's word goes only when Pulse does not fit beside the last row
	# with it (or the view is narrower than PULSE_WORD_MIN_WIDTH).
	if mistakes_button.visible:
		_fit_mistakes_width()
	var pulse_pick: Dictionary = _pick_pulse_rows(inner, gap, true)
	_pulse_bare = pulse_pick[&"bare"]
	var pulse_w: float = pulse_pick[&"pulse_w"]
	var rows_now: Dictionary = pulse_pick[&"rows"]
	# The mistakes toggle (MISTAKES TOGGLE in PORTRAIT): in the edit row when
	# it adds no line to the panel there, else in the strip's top line.
	var title_row: Container = _title_column.get_parent() as Container
	var strip_box: StyleBox = _info_scroll.get_theme_stylebox(&"panel")
	var in_strip: bool = false
	if mistakes_button.visible:
		var out_pick: Dictionary = _pick_pulse_rows(inner, gap, false)
		var out_rows: Dictionary = out_pick[&"rows"]
		var strip_inner: float = view.x - edge * 2.0 - box_margins(strip_box).x
		var title_room: float = strip_inner - language_picker.get_combined_minimum_size().x \
			- mistakes_button.get_combined_minimum_size().x - float(ROW_GAP) * 2.0
		in_strip = _portrait_rest(out_rows, inner, gap, tray_h) < _portrait_rest(rows_now, inner, gap, tray_h) - 0.5 \
			and title_room >= strip_inner * STATUS_MIN_SHARE
		if in_strip:
			rows_now = out_rows
			_pulse_bare = out_pick[&"bare"]
			pulse_w = out_pick[&"pulse_w"]
	if _mode != MODE_REPLAY:
		_show_pulse_face()
	if in_strip:
		mistakes_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mistakes_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_place(mistakes_button, title_row, 1)
	else:
		mistakes_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mistakes_button.size_flags_vertical = Control.SIZE_FILL
	var line: float = ceilf(UiStyle.font_for(&"caption").get_height(UiStyle.type_px(&"caption")))
	pulse_timer.width_limit = inner
	# The usual slot first; the cue's narrower one is chosen below (CUE LINES).
	pulse_timer.cue_slot = false
	# REVEAL: a level with no wave timer gives the status line its room.
	var timer_shown: bool = pulse_timer.visible
	var timer: Vector2 = pulse_timer.get_combined_minimum_size() if timer_shown else Vector2.ZERO
	# Above the timer when it leaves the line too little; with two lines on a
	# touch phone also when the touch help line would not fit them beside it
	# (one line cuts that line anyway).
	var stacked_one: bool = timer_shown and inner - timer.x - gap < inner * STATUS_MIN_SHARE
	var stacked_two: bool = timer_shown and (stacked_one or not _touch_line_fits(inner - timer.x - gap))
	var status_one: float = line + gap + timer.y if stacked_one else maxf(line, timer.y)
	# Two lines are two line heights and the label's line spacing.
	var line_two: float = line * 2.0 + float(_status_label.get_theme_constant(&"line_spacing"))
	var status_two: float = line_two + gap + timer.y if stacked_two else maxf(line_two, timer.y)
	# The strip's plan (STRIP PLAN in PORTRAIT): its first line, then the
	# lines the StripFlow makes of the parts at their own widths.
	var plan: Dictionary = _plan_strip(view.x - edge * 2.0 - box_margins(strip_box).x, strip_box)
	var bottoms: Array[float] = []
	bottoms.assign(plan[&"bottoms"])
	var strip_two: float = bottoms[0]
	var cols: float = float(_grid_cells.x)
	var rows: float = float(_grid_cells.y)
	var fixed: float = edge * 2.0 + margin * 2.0
	var width_cell: float = (view.x - margin * 2.0) / cols
	# How good a panel height is for the board: more of the strip shown
	# first, then the larger cell.
	var floor_for_rows: float = portrait_floor(view, _level_number)
	var room_for: Callable = func(panel_h: float) -> float:
		var pick: Dictionary = strip_cut(bottoms, view.y - edge * 2.0 - panel_h, rows, width_cell, margin, floor_for_rows)
		return float(pick[&"cut"]) * 10000.0 + float(pick[&"cell"])
	# An upright tablet (TABLET PANEL in PORTRAIT): the tray and the edit
	# row share a line where they fit.
	var wide: bool = view.x > UiStyle.PORTRAIT_MAX_WIDTH + 0.5
	var rest_for: Callable = _portrait_rest.bind(inner, gap, tray_h)
	var chosen: Dictionary = rows_now
	var edit: Array[Control] = chosen[&"edit"]
	var last: Array[Control] = chosen[&"last"]
	var all_edit: Array[Control] = []
	all_edit.assign(edit)
	if not mistakes_button.visible:
		all_edit.append(mistakes_button)
		mistakes_button.custom_minimum_size.x = UiStyle.SIZE_TARGET
	for index: int in all_edit.size():
		_place(all_edit[index], _edit_row, index)
	for index: int in last.size():
		_place(last[index], _button_row, index)
	_sync_edit_row()
	var buttons_w: float = chosen[&"buttons_w"]
	_button_row.custom_minimum_size = Vector2(buttons_w, 0.0)
	# TABLET PANEL: Pulse at most TABLET_PULSE_MAX wide (its label's width
	# when wider); the last row's buttons keep the room left, at its start.
	var pulse_cap: float = ceilf(maxf(pulse_w, TABLET_PULSE_MAX))
	var capped: bool = inner - buttons_w - gap > pulse_cap + 0.5
	_pulse_line.size_flags_horizontal = Control.SIZE_FILL if capped else Control.SIZE_EXPAND_FILL
	_pulse_line.custom_minimum_size.x = pulse_cap if capped else 0.0
	_button_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL if capped else Control.SIZE_FILL
	var room: float = inner - buttons_w - gap
	var bare: bool = _skip_full_width > room + 0.5
	if bare != _skip_bare:
		_skip_bare = bare
		if _mode == MODE_REPLAY:
			_show_pulse_face()
	var panel_rest: float = rest_for.call(chosen)
	var edit_w: float = line_width(edit, gap)
	_set_tray_line(wide and tray_line_fits(operator_tray.get_combined_minimum_size().x, edit_w, inner, float(TRAY_LINE_GAP)), edit_w)
	# REVEAL: a row with few buttons (levels 1-4) would stretch them wider
	# than Pulse, which stays the largest button: they keep their width then.
	var pulse_area: float = (pulse_cap if capped else maxf(pulse_w, room)) * float(chosen[&"last_h"])
	if _tray_line == null or not _tray_line.visible:
		_limit_stretch(_edit_row, edit, inner, gap, pulse_area)
	_limit_stretch(_button_row, last, buttons_w, gap, pulse_area)
	var panel_one: float = panel_rest + status_one
	var panel_two: float = panel_rest + status_two
	# Pulse at the right end (the left end right to left).
	_pulse_row.layout_direction = Control.LAYOUT_DIRECTION_LTR if I18n.is_rtl() else Control.LAYOUT_DIRECTION_RTL
	# The status row: the status line, one or two lines, beside the timer;
	# above it when the timer leaves the line less than STATUS_MIN_SHARE of
	# the width (a large font scale, a long translation); set below.
	# STRIP CUT: the whole strip unless the cell would fall under the floor
	# (portrait_floor()); the board's top and bottom margins give way first,
	# then the strip's last lines (it scrolls then, its bar beside it).
	var floor_px: float = portrait_floor(view, _level_number)
	var choice: Dictionary = strip_cut(bottoms, view.y - edge * 2.0 - panel_one, rows, width_cell, margin, floor_px)
	var cut: bool = int(choice[&"cut"]) < bottoms.size() - 1
	_strip_fit = {&"whole": choice[&"whole"], &"floor": choice[&"floor"]}
	if cut:
		var bar_w: float = _info_scroll.get_v_scroll_bar().get_combined_minimum_size().x
		plan = _plan_strip(view.x - edge * 2.0 - box_margins(strip_box).x - bar_w, strip_box)
		bottoms.assign(plan[&"bottoms"])
		choice = strip_cut(bottoms, view.y - edge * 2.0 - panel_one, rows, width_cell, margin, floor_px)
		cut = int(choice[&"cut"]) < bottoms.size() - 1
	# The status line's second line (status_second_line()): never at the
	# strip's cost. On a touch phone, whose help line ("Tap again to turn,
	# hold to remove, drag to move") wants two lines, the board gives way
	# for it down to its floor; elsewhere only where the cell stays as it is.
	var choice_two: Dictionary = strip_cut(bottoms, view.y - edge * 2.0 - panel_two, rows, width_cell, margin, floor_px)
	var two: bool = status_second_line(choice, choice_two, not Keycap.hints_shown(), floor_px, not cut)
	if two:
		choice = choice_two
	var panel_h: float = panel_two if two else panel_one
	_status_row.vertical = stacked_two if two else stacked_one
	var status_lines: int = 2 if two else 1
	var status_h: float = line_two if two else line
	# CUE LINES (spec 15.30, amendment 2026-11-25): while the level's cue is
	# shown the status line takes the lines the whole cue needs, beside the
	# timer or above it (whichever is lower), and the board gives way for it;
	# the strip keeps what it shows and the cell its floor.
	_cue_fit = {}
	var cue_extra: float = 0.0
	if _status_cue:
		# The timer's narrower slot (PulseTimer cue_slot): sized for what
		# planning shows, not for "(paused)".
		pulse_timer.cue_slot = true
		var cue_timer: Vector2 = pulse_timer.get_combined_minimum_size() if timer_shown else Vector2.ZERO
		var spacing: float = float(_status_label.get_theme_constant(&"line_spacing"))
		var lines_for: Callable = func(count: int) -> float:
			return line * float(count) + spacing * float(maxi(0, count - 1))
		# No timer (REVEAL): the cue has the whole width, never stacked.
		var beside_w: float = inner - cue_timer.x - gap if timer_shown else inner
		# The whole cue, else its shorter form (set_status() `cue_short`).
		var forms: Array[String] = [_status_full]
		if not _status_cue_short.is_empty():
			forms.append(_status_cue_short)
		var shown: String = _status_full
		var taken: bool = false
		var need_lines: int = 1
		var stack: bool = false
		# The best cell a form that needed more lines could get (strip_keep(),
		# margins at 0 when they would cost the floor) and that floor.
		var tried: float = -1.0
		var tried_floor: float = UiStyle.PORTRAIT_MIN_CELL
		for form: String in forms:
			var beside: int = _status_text_lines(form, beside_w)
			var above: int = _status_text_lines(form, inner)
			var beside_h: float = maxf(lines_for.call(beside), cue_timer.y)
			var above_h: float = lines_for.call(above) + gap + cue_timer.y
			stack = timer_shown and (stacked_one or above_h < beside_h - 0.5)
			need_lines = above if stack else beside
			var cue_status: float = above_h if stack else beside_h
			taken = need_lines <= status_lines and stack == _status_row.vertical
			# The page height above font scale 1.0 (portrait_min_height())
			# keeps room for the whole cue, so the page scrolls rather than
			# cut it.
			if form == _status_full:
				cue_extra = maxf(0.0, panel_rest + cue_status - panel_one)
			if not taken:
				var cue_avail: float = view.y - edge * 2.0 - panel_rest - cue_status
				var cell_now: float = float(choice[&"cell"])
				# Above font scale 1.0 the page scrolls (portrait_min_height()
				# counts the cue), its cells at least PORTRAIT_MIN_CELL.
				var cue_floor: float = UiStyle.PORTRAIT_MIN_CELL
				if ThemePalette.font_scale() <= 1.0 + 0.001:
					cue_floor = maxf(UiStyle.PORTRAIT_MIN_CELL, minf(floor_px, cell_now))
				# The margins give way first whenever they would take the
				# cell under that floor.
				var cue_choice: Dictionary = strip_keep(bottoms, int(choice[&"cut"]), cue_avail, rows, width_cell, margin, cue_floor)
				if ThemePalette.font_scale() > 1.0 + 0.001 and float(cue_choice[&"cell"]) < UiStyle.PORTRAIT_MIN_CELL:
					# Above font scale 1.0 a cut strip scrolls, as it may there.
					cue_choice = strip_cut(bottoms, cue_avail, rows, width_cell, margin, UiStyle.PORTRAIT_MIN_CELL)
				tried = maxf(tried, float(cue_choice[&"cell"]))
				tried_floor = cue_floor
				if float(cue_choice[&"cell"]) >= cue_floor - 0.001:
					taken = true
					choice = cue_choice
					cut = int(choice[&"cut"]) < bottoms.size() - 1
					panel_h = panel_rest + cue_status
					_status_row.vertical = stack
					status_lines = need_lines
					status_h = lines_for.call(need_lines)
			if taken:
				shown = form
				break
		if not taken:
			# Neither form gets its lines: the whole cue with "...", as any
			# long line; its tooltip (the same text) and accessible name
			# carry it whole.
			shown = _status_full
		_status_label.text = shown
		# The timer keeps the narrower slot while the cue is shown, cut or not.
		_cue_fit = {&"lines": need_lines, &"stacked": stack, &"taken": taken, &"short": shown != _status_full, &"beside_w": beside_w, &"tried_cell": tried, &"floor": tried_floor}
	# KEY LINE upright: under the last row, only where the board keeps its
	# cell (its margins may give way) and the strip what it shows: a smaller
	# board would cost a touch target, the banner's room and the tablet's
	# width. Decided after the status and cue lines, which come first.
	var key_shown: bool = false
	if key_line != null and _key_line_wanted:
		var key_h: float = _key_line_height(inner)
		if key_h > 0.0:
			var key_floor: float = float(choice[&"cell"])
			var with_key: Dictionary = strip_keep(bottoms, int(choice[&"cut"]), view.y - edge * 2.0 - panel_h - key_h - gap,
				rows, width_cell, margin, key_floor)
			key_shown = float(with_key[&"cell"]) >= key_floor - 0.001
			if key_shown:
				panel_h += key_h + gap
				choice = with_key
				_show_key_line(key_h)
	if key_line != null and not key_shown:
		key_line.visible = false
	var margin_v: float = float(choice[&"margin_v"])
	var strip_h: float = float(choice[&"strip_h"])
	_strip_cut = cut
	_info_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if cut else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# A whole strip needs no clipping: a focused language pill's ring and
	# halo may then reach past the strip's edge instead of ending in a hard
	# line there. A cut strip clips (its hidden lines must not show).
	_info_scroll.clip_contents = cut
	if not cut:
		_info_scroll.scroll_vertical = 0
	var need_before: float = _portrait_need
	_portrait_need = fixed + strip_two + panel_one + cue_extra + rows * UiStyle.PORTRAIT_MIN_CELL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.max_lines_visible = status_lines
	_status_label.custom_minimum_size = Vector2(0.0, status_h)
	pulse_timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Place the strip and the panel.
	_info_scroll.offset_left = edge
	_info_scroll.offset_right = -edge
	_info_scroll.offset_top = edge
	_info_scroll.offset_bottom = edge + strip_h
	_panel.offset_left = edge
	_panel.offset_right = -edge
	_panel.offset_top = -edge - panel_h
	_panel.offset_bottom = -edge
	# Measuring Pulse's forms may have let a container sort in between: sort
	# them again with the sizes kept.
	for row: Container in [_edit_row, _button_row, _pulse_line, _pulse_row, _status_row, _column]:
		row.queue_sort()
	var area: Rect2 = Rect2(margin, edge + strip_h + margin_v,
		maxf(1.0, view.x - margin * 2.0), maxf(1.0, view.y - edge * 2.0 - margin_v * 2.0 - strip_h - panel_h))
	_area_for = view
	_laying_out = false
	# A new page height (the cue's lines, CUE LINES) is the board's news too:
	# it sizes its PageScroll from portrait_min_height().
	if not area.is_equal_approx(_board_area) or not is_equal_approx(need_before, _portrait_need):
		_board_area = area
		if notify:
			board_area_changed.emit()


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
	if _portrait:
		_panel.add_theme_stylebox_override(&"panel", _portrait_box())
		# The strip: the calm backing (Dark Stage Phase 2), no rail box.
		_info_scroll.add_theme_stylebox_override(&"panel", UiStyle.calm_box(PORTRAIT_PAD_H, PORTRAIT_PAD_V))
		_info_scroll.queue_redraw()
	_panel.queue_redraw()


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


func _layout_panel() -> void:
	if _portrait:
		_layout_portrait()
		return
	_apply_compact(UiStyle.is_compact(size))
	var width: float = panel_width_for(size.x, size.y)
	var edge: float = edge_for(size)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -width - edge
	_panel.offset_right = -edge
	_panel.offset_top = edge
	_panel.offset_bottom = -edge
	_fit_pulse_row(width)
	_fit_tall_rail()


## TALL RAIL (spec 15.16, amendment 2026-11-22): on a tall sideways screen
## (UiStyle.is_tall_landscape()) the rail is as tall as its parts, with no
## hollow band between the status line and the tray: the info block is as
## tall as its content (the tallest it has been on this level, so nothing
## under it moves back up), the compact status line keeps room for its two
## lines, and the rail is centred on the window's height like the board.
## When that does not fit (a large font scale) the rail is full height and
## the info block scrolls, as on 16:9 screens. Elsewhere nothing changes.
func _fit_tall_rail() -> void:
	_rail_fit_queued = false
	if _portrait or _panel == null:
		return
	var tall: bool = UiStyle.is_tall_landscape(size)
	if not tall:
		if _rail_snug:
			_rail_snug = false
			_info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_info_scroll.custom_minimum_size.y = 0.0
		# Also after the fallback below, which keeps the two-line minimum.
		if not is_equal_approx(_status_label.custom_minimum_size.y, _status_min_h()):
			_status_label.custom_minimum_size.y = _status_min_h()
		return
	var edge: float = edge_for(size)
	if _compact:
		var line: float = UiStyle.font_for(&"caption").get_height(UiStyle.type_px(&"caption"))
		var two: float = ceilf(line * 2.0 + float(_status_label.get_theme_constant(&"line_spacing")))
		if not is_equal_approx(_status_label.custom_minimum_size.y, two):
			_status_label.custom_minimum_size.y = two
	_rail_info_h = maxf(_rail_info_h, ceilf(_info.get_combined_minimum_size().y))
	_info_scroll.size_flags_vertical = Control.SIZE_FILL
	if not is_equal_approx(_info_scroll.custom_minimum_size.y, _rail_info_h):
		_info_scroll.custom_minimum_size.y = _rail_info_h
	var need: float = ceilf(_panel.get_combined_minimum_size().y)
	var room: float = size.y - edge * 2.0
	if need > room + 0.5:
		_rail_snug = false
		_info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_info_scroll.custom_minimum_size.y = 0.0
		_panel.anchor_bottom = 1.0
		_panel.offset_top = edge
		_panel.offset_bottom = -edge
		return
	_rail_snug = true
	var top: float = floorf((size.y - need) * 0.5)
	_panel.anchor_bottom = 0.0
	_panel.offset_top = top
	_panel.offset_bottom = top + need


## TALL RAIL: fits the rail again once its parts changed size (deferred).
func _queue_tall_rail() -> void:
	if _rail_fit_queued or _portrait or not UiStyle.is_tall_landscape(size):
		return
	_rail_fit_queued = true
	_fit_tall_rail.call_deferred()


## The status line's least height as _apply_compact() sets it.
func _status_min_h() -> float:
	var line: float = UiStyle.font_for(&"caption").get_height(UiStyle.type_px(&"caption"))
	return ceilf(line) if _compact else ceilf(line * 2.0 + 2.0)


## Compact: the timer and the Pulse button share one row, and the tray uses
## its short wide keys, when they fit in the rail at the current font scale;
## otherwise the timer goes above the button and the tray keeps its tall keys.
func _fit_pulse_row(panel_width: float) -> void:
	if _portrait:
		return
	var inner: float = panel_width - UiStyle.COMPACT_RAIL_PAD * 2.0
	operator_tray.compact = _compact and operator_tray.compact_width() <= inner
	var button: float = _pulse_button_widest()
	if not _compact:
		_pulse_row.vertical = true
		var box: StyleBox = _panel.get_theme_stylebox(&"panel")
		_place_rewind(panel_width - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT), button)
		return
	# No timer (REVEAL): nothing shares Pulse's row, so the rewind buttons
	# stay beside it (_place_rewind()).
	_pulse_row.vertical = not pulse_timer.visible \
		or pulse_timer.compact_width() + float(UiStyle.COMPACT_GAP) + maxf(button, UiStyle.SIZE_TARGET * 2.0) > inner
	_place_rewind(inner, button)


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
	if is_inside_tree() and _panel != null:
		_layout_panel.call_deferred()


## Puts the rewind buttons where they cost no height (see REWIND in the
## header): left of the Pulse button, or, while the compact timer shares that
## row, in the button row before Settings. `inner` is the rail's inner width,
## `pulse_width` the Pulse button's widest minimum width. Also picks the
## replay face (REPLAY LABEL in the header): the skip sign with "Skip"
## when it fits the Pulse button's room, else the sign alone; and when
## even that does not fit beside the rewind buttons, they move to the button
## row while the replay runs.
func _place_rewind(inner: float, pulse_width: float) -> void:
	# Compact: the button row also when even the narrow form does not fit
	# beside the Pulse button's planning face (a long translated "Pulse" at a
	# large font scale, spec 15.22). English always fits.
	rewind_control.wide = false
	var line_gap: float = float(_pulse_line.get_theme_constant(&"separation"))
	var narrow: float = rewind_control.get_combined_minimum_size().x
	if not rewind_control.visible:
		# REVEAL: hidden, it takes no room beside Pulse.
		line_gap = 0.0
		narrow = 0.0
	var beside: bool = narrow + line_gap + _pulse_planning_width <= inner + 0.5
	var in_buttons: bool = _compact and (not _pulse_row.vertical or not beside)
	# The replay label: the room the Pulse button has in its row.
	var room: float = inner if in_buttons else inner - narrow - line_gap
	if not in_buttons and _compact and _mode == MODE_REPLAY and _skip_bare_width > room + 0.5:
		in_buttons = true
		room = inner
	var bare: bool = _skip_full_width > room + 0.5
	if bare != _skip_bare:
		_skip_bare = bare
		if _mode == MODE_REPLAY:
			_show_pulse_face()
	pulse_width = maxf(_pulse_planning_width, _skip_bare_width if bare else _skip_full_width)
	var home: Container = _button_row if in_buttons else _pulse_line
	if _keep_rewind_put():
		in_buttons = rewind_control.get_parent() == _button_row
		home = rewind_control.get_parent() as Container
	if rewind_control.get_parent() != home:
		# Leaving the tree drops the focus: give it back after the move.
		var focused: Control = null
		for button: Button in [rewind_control.rewind_button, rewind_control.first_button]:
			if button.has_focus():
				focused = button
		rewind_control.cancel_press()
		AriaSupport.move_subtree(rewind_control, home, false)
		if focused != null and focused.is_visible_in_tree():
			focused.grab_focus.call_deferred()
	if in_buttons:
		if rewind_control.get_index() != settings_button.get_index() - 1:
			_button_row.move_child(rewind_control, settings_button.get_index())
			# Settings stays last: it is the end of the Tab order.
			_button_row.move_child(settings_button, _button_row.get_child_count() - 1)
	elif rewind_control.get_index() != 0:
		_pulse_line.move_child(rewind_control, 0)
	var gap: float = float(_pulse_line.get_theme_constant(&"separation"))
	# The wide form (arrow and word) when it fits beside the Pulse button and is
	# no taller than it, so the row keeps its height.
	rewind_control.wide = (not in_buttons and rewind_control.wide_width() + gap + pulse_width <= inner + 0.5
		and rewind_control.wide_size().y <= pulse_button.get_combined_minimum_size().y + 0.5)
	rewind_control.size_flags_horizontal = Control.SIZE_FILL
	_tighten_button_row(in_buttons)
	_place_tutorial_pill(inner)


## The button row's word buttons with TIGHT_PAD side padding and 4 px gaps
## (`tight`), so the rewind buttons fit beside them in one row; or their
## normal BUTTON_RAIL look.
func _tighten_button_row(tight: bool) -> void:
	if tight == _buttons_tight:
		return
	_buttons_tight = tight
	_button_row.add_theme_constant_override(&"h_separation", UiStyle.COMPACT_GAP if tight else ROW_GAP)
	var buttons: Array[Button] = [hint_button, tutorial_button, restart_button, menu_button, settings_button]
	if _portrait:
		buttons.append_array([rotate_button, remove_button, mistakes_button])
	for button: Button in buttons:
		# An icon button keeps its round box (ICON BUTTONS).
		if HudIcons.is_icon_only(button):
			continue
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			if not tight:
				button.remove_theme_stylebox_override(state)
				continue
			button.add_theme_stylebox_override(state, UiStyle.pill_button_box(&"glass", state, TIGHT_PAD, 6.0))


## Landscape rail (TUTORIAL PILL in the header): the Tutorial pill is always
## shown on a level with a tutorial, and costs the button row and the edit
## row no line against the rail without it where it can. The first of these
## that adds no line is used: 1. after Hint in the button row; 2. at the end
## of the edit row (after Remove, or the compact mistakes toggle); 3. after
## Hint anyway, and the row wraps. `inner` is the rail's inner width. A
## focused pill keeps the focus when it moves (_place()).
func _place_tutorial_pill(inner: float) -> void:
	if tutorial_button == null or _portrait:
		return
	_home_tutorial_pill(inner)
	_sync_edit_row()
	# Measuring may have resized buttons while a row was sorting (a sort
	# asked for then is dropped): sort the rows again.
	for row: Container in [_edit_row, _button_row]:
		row.queue_sort.call_deferred()


## _place_tutorial_pill() without the sorts after it.
func _home_tutorial_pill(inner: float) -> void:
	tutorial_button.visible = _tutorial_shown()
	if mistakes_button.visible:
		# A press switches "Show notes" / "Hide notes": the toggle keeps
		# the wider width, so the rows measured here never wrap anew.
		_fit_mistakes_width()
	if not _tutorial_shown():
		_place(tutorial_button, _button_row, hint_button.get_index() + 1 if hint_button.get_parent() == _button_row else 0)
		return
	# The rows as they are without the pill: the pill may not add a line. An
	# edit row with nothing shown (REVEAL, level 1) counts its one line, the
	# height the rail always gave it.
	var base_buttons: int = _row_lines(_button_row, inner, false)
	var base_edit: int = maxi(1, _row_lines(_edit_row, inner, false))
	if _row_lines(_button_row, inner, true) <= base_buttons:
		_place(tutorial_button, _button_row, hint_button.get_index() + 1)
		return
	if _row_lines(_edit_row, inner, true) <= base_edit:
		_place(tutorial_button, _edit_row, _edit_row.get_child_count() - (1 if tutorial_button.get_parent() == _edit_row else 0))
		return
	# Nothing fits: after Hint, and the row wraps.
	_place(tutorial_button, _button_row, hint_button.get_index() + 1)


## Landscape: the flow lines `row` (the button row or the edit row) needs at
## `inner` with its visible buttons, and `with_pill` the Tutorial pill too
## (after Hint in the button row, at the end of the edit row).
func _row_lines(row: Container, inner: float, with_pill: bool) -> int:
	var pill_w: float = tutorial_button.get_combined_minimum_size().x
	var widths: Array[float] = []
	for child: Node in row.get_children():
		var control: Control = child as Control
		if control == null or control == tutorial_button or not control.visible:
			continue
		widths.append(control.get_combined_minimum_size().x)
		if with_pill and control == hint_button:
			widths.append(pill_w)
	if with_pill and row == _edit_row:
		widths.append(pill_w)
	if widths.is_empty():
		return 0
	return flow_lines(widths, inner, float(row.get_theme_constant(&"h_separation"))).back() + 1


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
	if _panel != null and size.x > 0.0:
		_layout_panel()


## True upright at the width of a phone (600 points or narrower). Decided in
## _layout_portrait() from the size it lays out for, so a resize follows.
func _phone_width() -> bool:
	return UiStyle.portrait_form() and size.x <= UiStyle.PORTRAIT_MAX_WIDTH + 0.5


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
	_panel.theme_type_variation = UiStyle.PANEL_RAIL_COMPACT if compact else UiStyle.PANEL_RAIL
	for box: BoxContainer in [_column, _info, _title_column, _pulse_row, _pulse_line]:
		box.add_theme_constant_override(&"separation", gap)
	for flow: HFlowContainer in [_edit_row, _button_row]:
		flow.add_theme_constant_override(&"v_separation", gap)
	# The mistakes toggle: in the button row, or (compact) after Remove in the
	# edit row, so the button row never wraps onto a second row.
	var mistakes_home: HFlowContainer = _edit_row if compact else _button_row
	if mistakes_button.get_parent() != mistakes_home:
		# Leaving the tree drops the focus: give it back after the move.
		var had_focus: bool = mistakes_button.has_focus()
		AriaSupport.move_subtree(mistakes_button, mistakes_home, false)
		if not compact:
			_button_row.move_child(mistakes_button, settings_button.get_index())
		if had_focus and mistakes_button.is_visible_in_tree():
			mistakes_button.grab_focus.call_deferred()
	_level_label.theme_type_variation = UiStyle.HEADER_SMALL if compact else UiStyle.HEADER_LARGE
	_fit_level_title()
	score_display.compact = compact
	combo_goals.compact = compact
	entropy_gauge.compact = compact
	wave_preview.compact = compact
	# Pulse's variation first: its width (HudIcons.fit_width()) follows the
	# variation's font.
	pulse_button.theme_type_variation = UiStyle.BUTTON_PULSE_COMPACT if compact else UiStyle.BUTTON_PULSE
	pulse_button.custom_minimum_size.y = UiStyle.COMPACT_BUTTON_PRIMARY if compact else UiStyle.SIZE_BUTTON_PRIMARY
	_fit_pulse_row(panel_width_for(size.x, size.y))
	pulse_timer.compact = compact
	pulse_timer.size_flags_horizontal = Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
	pulse_timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER if compact else Control.SIZE_FILL
	# The status line: two lines tall, or (compact) one line that grows to a
	# second only when the text needs it, cut with "..." after that (the full
	# text is the tooltip and the accessible name).
	var line: float = UiStyle.font_for(&"caption").get_height(UiStyle.type_px(&"caption"))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if compact:
		_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_status_label.custom_minimum_size = Vector2(0.0, ceilf(line))
	else:
		_status_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_status_label.custom_minimum_size = Vector2(0.0, ceilf(line * 2.0 + 2.0))
	_refresh_key_line()
	_fit_status_lines()


## Portrait on a touch phone (key hints hidden, spec 15.23): whether the
## board's touch status line ("<operator> selected. Tap again to turn, hold
## to remove, drag to move.", with each operator name) fits two lines of
## `width`. When it does not, the status line goes above the timer, so the
## line players read most on a phone is never cut. Always true while keys
## are shown.
func _touch_line_fits(width: float) -> bool:
	if Keycap.hints_shown():
		return true
	if width <= 0.0:
		return false
	var font: Font = UiStyle.font_for(&"caption")
	var px: int = UiStyle.type_px(&"caption")
	var template: String = I18n.t("%s selected. Tap again to turn, hold to remove, drag to move.")
	for op_name: String in Names.OPERATORS:
		var lines: float = font.get_multiline_string_size(template % op_name, HORIZONTAL_ALIGNMENT_LEFT, width, px).y / font.get_height(px)
		if lines > 2.05:
			return false
	return true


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


## Fits the key line on the next idle frame (once, however often it is
## asked in a frame).
func _queue_fit_key_line() -> void:
	if _fit_queued:
		return
	_fit_queued = true
	_fit_key_line_deferred.call_deferred()


func _fit_key_line_deferred() -> void:
	_fit_queued = false
	if not _portrait:
		_fit_key_line()


## Compact: the status line may take a second line when its text needs one
## and the info block still fits without scrolling; otherwise one line, cut
## with "...". Normal layout: no limit.
func _fit_status_lines() -> void:
	if _status_label == null:
		return
	if _portrait:
		return  # _layout_portrait() sets the lines
	_queue_fit_key_line()
	if not _compact:
		_status_label.max_lines_visible = -1
		return
	_status_label.max_lines_visible = 2
	if _info == null or _info_scroll == null or _info_scroll.size.y <= 0.0:
		return
	# The key line gives way before the status line's second line: it is
	# fitted first, with the status at two lines (KEY LINE).
	_fit_key_line()
	var avail: float = _info_scroll.size.y
	if key_line != null and _column != null and not _rail_snug and _column.size.x >= 60.0:
		avail = _key_line_room()
		if key_line.visible:
			avail -= key_line.custom_minimum_size.y + float(_column.get_theme_constant(&"separation"))
	if _info.get_combined_minimum_size().y > avail + 0.5:
		_status_label.max_lines_visible = 1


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
			# Portrait: rows side by side need their own width (tag, types,
			# the smallest meter, the count).
			(child as Control).custom_minimum_size = Vector2(_zone_row_width(index) if _portrait else 0.0, height)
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


## Size the collector rows need in a row at most `max_width` wide (the
## portrait strip): side by side while they fit, ZONE_ROW_GAP apart.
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
