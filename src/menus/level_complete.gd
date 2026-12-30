extends Control
## Result screen shown after a level ends (spec 15.11, 15.14, 15.17; layout:
## visual style spec 4.4 / 4.5, "Synth Console").
##
## setup(params):
##   level_number: int
##   outcome: StringName   &"win" | &"overload" | &"stasis" | &"incomplete"
##                         (anything else is treated as &"incomplete")
##   score: int, stars: int (0-3), best_score: int
##   summary: Dictionary   GameSession.get_summary(); optional, used for the
##                         breakdown and for the explanation of a failure
##   analysis: Dictionary  AttemptAnalysis.analyse_session() of this attempt;
##                         optional (spec 15.11). With it, every result short
##                         of a full score gets a "What happened" tab and a
##                         3-star win the line "Nothing to note."
##   timing: Dictionary    WaveClock.summary() of this attempt; optional (spec
##                         15.14). With it, the Summary tab has a "Time"
##                         section with the planning + replay time of every
##                         wave and the total as sums (grid "WaveTimes",
##                         time_sum(); spoken: WaveClock.result_rows();
##                         every sum is the sum of the whole seconds written
##                         beside it, and the total is the real time of the
##                         try in whole seconds, WaveClock.shown_times());
##                         never on a level that stars by pieces.
##   rewinds_used: int     rewinds of this attempt (spec 15.19); optional.
##                         Above 0 the Breakdown gets the row "Rewinds used"
##                         with the number. It never changes score or stars.
##   by_pieces: bool       true when the level's stars count pieces
##                         ("stars_by": "pieces"): no score, points, best
##                         score or times; the stars and the pieces used say
##                         it (ALONE below).
##   par: Dictionary       {"used": int, "best": int} (spec 15.38); optional,
##                         given only where the board shows the par chip.
##                         With it, Summary opens with "You used 3 pieces.
##                         The best is 2." ("Par", ParCount.result_text()).
##                         Display only: never a cell, place or direction of
##                         the solution.
##   attempt_record: Dictionary   GameSession.get_attempt_record(); optional.
##                         "Retry with notes on the board" hands it to the board
##                         with the markers, so a language change there can
##                         write the markers' notes again (spec 15.22).
##   tab: StringName       the tab to open (TAB_SUMMARY / TAB_MISTAKES);
##                         optional, ignored when that tab is not shown.
##                         reload_params() gives it, so a layout flip or a
##                         language change reopens the screen on the open tab.
## Missing score / stars are taken from the summary, a missing best score
## from SaveManager.
##
## reload_params() -> Dictionary: the params this screen was opened with plus
## "tab", the open tab (Main's reopen contract, spec 15.22 / 15.25). Cards
## open on the page are not kept: they come back closed. focus_default()
## puts the focus on the main button (after a layout flip).
##
## This screen only shows the result. Recording it (SaveManager.record_result)
## is the job of whoever ends the level, before navigating here: "Next level"
## is offered only when SaveManager already reports the next level unlocked.
##
## LANGUAGE (spec 15.22): every text this screen writes goes through I18n
## (templates translated before they are filled; level names with t_data()).
## The analysis texts arrive already translated (AttemptAnalysis), and
## explain_failure() uses the same sentences.
##
## LAYOUT (fits 1280x720 at font scale 1.0; the page itself never scrolls)
##   One chamfered panel ("Panel") with three parts:
##   - Left, "Outcome" (in "OutcomeScroll", which scrolls only at large font
##     scales): an LED and the level ("LevelLine"), the outcome ("Heading"),
##     then on a win the stars ("Stars", animated in unless reduced motion;
##     never wider than the column, _fit_landscape_stars()),
##     the score ("Score", mono, on one line of the column,
##     _fit_landscape_score()), the best score ("Best") and the next-star
##     hint; on a failure the plain-language lead ("Lead") and "Score" (with
##     the best score after it only where a win holds one that this try did
##     not pass, fail_score_text()).
##   - Right, the tabs ("Tabs", buttons with the ButtonTab look) over one
##     sunken page ("TabPanel"), each page its own scroll region:
##       "Summary" (SummaryScroll / SummaryBody): "Nothing to note." on a 3-star
##         win, the ending text after the last level or the note that the
##         next level is locked, the par line ("Par", with the "par"
##         param), "Points" (where the score came from, ScoreParts: its sum
##         is the score), "Breakdown" and "Time".
##       "What happened" (Scroll / WhatWentWrong), only when there is
##         something to show: the mistakes of an analysis and the pattern you
##         missed, or, on a failure without an analysis, the generic "What
##         happened" / "What to try" lists (explain_failure()).
##     A 3-star win (or any result without that tab) opens on Summary,
##     everything else on What happened. A tab that would be empty is left
##     out (Summary gets "NoDetails" when it is the only tab); with one tab
##     the tab bar is hidden.
##   - Bottom, the buttons ("Buttons"), always on screen: the main action is
##     larger, primary-styled, exactly centred and has the first focus: Next
##     level on a win with an unlocked next level, Retry otherwise (failure,
##     no next level, level 64). When it fits, the first two other buttons
##     sit left and right of it in two equal slots (Retry | Next level |
##     Level select); the rest, or all of them when that does not fit (narrow
##     window, large font), sit on a centred row below. "Retry with notes on
##     the board" (when the analysis has board markers) starts the level with
##     {"level_number", "mistakes": analysis.markers} (plus the attempt
##     record and the language, see attempt_record), so the board marks
##     the cells. The arrangement follows window resizes and font scale.
##
## What happened (spec 15.11): the mistakes of THIS attempt, most costly
## first, each a focusable card ("Mistake1"...): a pictogram, one sentence
## that says what happened where ("Head", the note's `title`) and under it,
## quiet and with a small picture, what it cost ("CostLine": "This cost the
## win." after three empty stars, "This cost a star." after one, "About 60
## points."; left out when it cost nothing that can be said). Its accessible
## name adds the row and the column, which are never written.
## At most one short line stands above them ("StarLine" on a win below 3
## stars: "50 more points make 3 stars."). The heading "What happened"
## ("MistakesTitle") is there only when no tab bar says it.
## The pattern you missed (spec 15.17, "MissedPattern" with "PatternStrip")
## comes after them: operators in order, its name, about how many points, the
## kind of change, never a cell or a direction; none on 3 stars. Above the
## text (font scale over DISPLAY_MAX_SCALE, and always upright, where a card
## is too narrow for a strip beside its text) the strip takes the card's width
## and its tiles shrink to fit it (down to PATTERN_MIN_SIDE), so it never
## widens the page on a narrow phone.
##
## CARDS: a card has two faces. The advice of a card (a mistake's `try`,
## node "Try"; the pattern's kind of change, node "PatternChange") is
## its back face, hidden until the player opens that card: a click or tap on
## it (a press that moved more than TAP_SLOP is a scroll, not a tap), or
## Confirm (ui_accept) while it has focus. The same again closes it; cards
## open and close independently (is_card_open(), set_card_open(),
## toggle_card(), card_rows()).
##   Front (closed): the pictogram, the title, what it cost and the cue
##     CUE_SHOW.
##   Back (open): the same pictogram and title, the advice in the place of
##     the cost line, and the cue CUE_HIDE.
## The faces differ by more than colour: the back's panel is
## UiStyle.panel_box(&"row_back") (two large cut corners and a heavier edge
## where the front has four small ones; the same padding, fill and edge
## colour), and the cue line ("Cue") has a chevron drawn in code (pointing
## right on the front, down on the back) and other words. Every card is one
## focus stop and at least UiStyle.SIZE_TARGET tall. A card without advice
## has no cue and does not open. The focus and the pointer change a card's
## fill and edge only, never its size.
##
## THE FLIP: an opened or closed card turns around its horizontal middle
## axis: its vertical scale goes from 1 to FLIP_EDGE_SCALE (edge-on, never
## 0), the face changes there, and the scale goes back to exactly 1
## (flip_scale(): eased at both ends, FLIP_SEC = 2 x UiStyle.MOTION_FAST in
## all). The face changes exactly edge-on at every frame rate: the frame
## that would pass the middle of the turn is drawn at the middle, with the
## new face, and its left-over time goes into the next frame
## (_step_flips()). Only the scale moves: no fade, no brightness change, no
## flash.
## Under reduced motion, outside the tree and on a hidden tab page the face
## changes at once; turning reduced motion on or switching tabs ends every
## running flip (finish_flips()). is_card_open() is the state that was asked
## for and is true from the moment of the press; card_face_open() is the face
## on screen, half a flip later; is_card_flipping() is true in between. A
## second press during a flip turns the card back from where it is (the
## scale is the same at t and 1 - t, so nothing jumps) and it always ends on
## the face asked for at scale 1. A turning card keeps its whole place for
## the pointer (CardPanel._has_point() tests the rectangle the layout gave
## it, not the flatter one that is drawn), so a second click or tap during a
## flip reaches it wherever on the card it lands.
## The scale is the card's own (the CardPanel's, a PanelContainer), with the
## pivot kept at the middle of its size. Container.fit_child_in_rect() sets
## a child's scale back to 1 on every sort, and the new face's height causes
## a sort, so the scale is given again on the holder's sort_children signal
## and on the card's resized (_apply_flip()). The layout never sees the
## scale, and a turning card changes its height only edge-on, with its face,
## so the rows below move at that moment only.
## A face that is shorter than the one before makes the page shorter; a
## page scrolled to its end would then jump by that much in the one frame
## the card is edge-on. So the page body keeps its height at the edge and
## lets it go, eased, over the second half of the turn (_turn_face_at_edge(),
## _step_settle()): the page glides to its new end. Without motion (reduced
## motion, finish_flips()) nothing is held.
## The page scrolls to an opened card only once
## it has turned (_reveal_card(); never while it is edge-on): a card that
## fits the tab page is brought fully into view; a card taller than the page
## (large font scales) gets its top edge at the top of the page, so its
## title and the start of the advice are what the player sees, and the rest
## is one scroll away.
## step(delta) is one frame of all of this screen's motion (_process() only
## calls it): a test calls set_process(false) and steps it, with no waits.
##
## KEY HINTS (spec 15.11): the decoration that only a keyboard or gamepad
## player needs dissolves while the pointer is in use. An InputMode
## (src/ui/input_mode.gd, fed from _input(), which never consumes the event
## for it, with this screen's own clock, the time step() has counted) tells
## the two apart: real mouse movement (more than a few pixels within half a
## second; not zero motion, not jitter or slow drift, not the page scrolling
## under a resting pointer), a mouse button or a touch is the pointer; a
## key, a gamepad button or a stick at the moment it is pushed is the
## keyboard. After a key, and while one is held, the keyboard keeps the mode
## for a moment (InputMode.KEY_HOLD_SEC), so a held key with a moving mouse,
## or a gamepad axis that rests off-centre, can never make the hints go on
## and off quickly: nothing here flashes, with or without reduced motion.
## The screen opens in the mode the player is already in
## (InputMode.shared(), which Main keeps up to date): someone who came here
## with the mouse or by touch sees no key hints and no focus ring until a
## key is used; without Main (a test that adds the screen itself) it opens
## in keyboard mode. In pointer mode the Confirm
## keycap of every cue, the "Ctrl Tab switch tabs" hint, the focus ring of
## the tabs and buttons and the focused look of a card fade out over
## UiStyle.MOTION_FAST (at once under reduced motion); the next key brings
## them back at once and still does its normal action. On a touch phone
## (spec 15.23, KeyHints: touch only and no key pressed yet) the screen
## opens with no key hints at all whatever the mode: the Ctrl+Tab hint is
## hidden and the cues have no keycap; the first key press brings both back
## (KeyHints.changed). Only alpha and
## colours change (key_hints_alpha(), input_mode()): the faded keycap and
## hint keep their place, a card's edge is drawn inside its rectangle, and
## the focus ring outside the control, so nothing changes size or moves.
## The focus owner is never touched, Tab and the arrows go on from where the
## focus was, and no accessible name or description changes. The pointer's
## own feedback (the card under it is raised, with no ring; not on a touch
## phone, _on_row_pointer()) stays. It is the
## same in high contrast, where the ring that comes back is the
## high-contrast ring. This rule is applied on this screen only.
##
## A pattern without
## operators (a perfect turn, denser particles, an end bonus) shows the
## pattern pictogram ("PatternIcon", PATTERN_ICON: a magnifier, a shape no
## mistake row uses) instead of the strip, with the same name, points (the
## "PatternPoints" label is left out when points_text is "", as on a failure
## that outscored the best known play) and change. When the pattern repeats a
## mistake row, its change points to that row (AttemptAnalysis), so neither
## the screen nor the announcement says the same advice twice. Above font scale
## 1.25 the pattern's strip sits over its text, the heading drops from the
## display to the title step and the Ctrl+Tab hint is hidden.
##
## COMPACT (windows below 1280x720, UiStyle.is_compact(); spec 15.16): the
## page margins are PAGE_MARGIN_COMPACT / PAGE_MARGIN_V_COMPACT, the columns
## SPACE_4 apart, the heading uses the title step and the Ctrl+Tab hint is
## hidden (each tab's accessible description still names the keys), so the
## tab bar fits beside the outcome at 960x540; at large font scales the
## outcome column narrows (to OUTCOME_MIN_COMPACT) to leave the tabs room,
## and the heading's type shrinks until its longest word fits that column
## (_fit_heading()). In any landscape layout, tab names too long for the room left
## end in "..." (full name in the tooltip and the accessible name;
## _fit_outcome_column()). In every layout the [label, value] grids never break a
## word or number: their labels wrap first, and at a large font scale beside
## the outcome a value goes under its label (_fit_value_grid()). Where every
## row fits on one line the grids of a page share one label column.
##
## UPRIGHT (spec 15.25, UiStyle.portrait_form(), read once when the screen
## is built; Main reopens it when the form changes and calls
## focus_default()): the panel is one column. The outcome ("Outcome": the
## eyebrow, the heading, the stars and the score; no "OutcomeScroll" and no
## "Trace") is on top and never scrolls; its stars shrink to the width
## (_portrait_star_base()). The notes that sit under the score in landscape
## open a page instead, with their names and texts (_move_notes_to_pages()):
## "Best", "StarHint" and a failure's "Lead" on Summary, so nothing but the
## star line stands above the notes (a failure with no notes or no Summary
## has its "Lead" on What happened).
## At font scales above 1.0 the parts that never scroll (the outcome, the
## tabs and the footer) give up type, a step a frame, down to their size at
## font scale 1.0, until the screen fits the window with the page at least
## SIZE_TARGET tall (_squeeze_upright(); the page keeps its full type).
## THREE LINES (owner, 2026-12-03): at font scales above 1.0 the page's
## floor is not SIZE_TARGET but PAGE_FLOOR_LINES (3) full lines of its body
## text (page_floor()). The parts around it give way in a fixed order,
## RESCUE_STEPS, one a frame and only while the floor is not met, before any
## type is squeezed: `star_line` (the line over the notes goes; Summary says
## it too), `heading_step` (the heading one type step down, to the
## heading step), `score_line` (a failure's "Score 140. Best score 140."
## shrinks until it is one line; a win's score stands beside its stars, on
## one line or as the word over the number, whichever is the larger type).
## rescue_steps() says which were taken. Then the squeeze above runs against
## the same floor, and, when the type has reached its size at font scale 1.0
## and the floor is still not met, on down to UiStyle.MIN_TEXT_PX (`_squeeze`
## under 1 / scale: the last resort on the smallest phones). The page scroll,
## the footer and the pages' own scrolling are as before. A
## [label, value] grid too narrow for a label's longest word beside its
## value's puts each value under its label.
## FIRST NOTE (phone audit, G6): at font scale 1.0 and under, a phone that
## opens on What happened shows the first card whole, upright and sideways.
## While first_note_short() says how much of it lies below the fold, the same
## RESCUE_STEPS are taken (sideways only the star line: the rest stands
## beside the page), and never any type is squeezed for it. A win at 320x460,
## where the stars and the score leave the page about 60 px, shows the first
## card's sentence and the start of what it cost.
## On a phone "Retry with notes on the board" reads "Retry with notes" (its
## accessible name and tooltip keep the long words). Under the outcome comes
## the tab bar: each name on one line, every tab as wide as its name needs,
## with type down to ONE_LINE_BASE; where that is not enough the tabs share
## the width equally and wrap their names between words (the text gets smaller
## until each word fits its tab, _fit_portrait_tabs(); never cut with "...").
## Then the tab page, which takes
## the height that is left and scrolls inside. The panel's padding is
## PORTRAIT_PANEL_PADDING. The footer: the main button alone on its line at
## the full width, the other buttons two per line at equal widths in reading
## order; a button whose longest word does not fit half a line gets a line
## of its own, as does a last one left alone (_portrait_lines()). Their type
## gets smaller, down to ONE_LINE_BASE, where that puts every one on one line
## (_fit_footer()); else their text wraps between words. Keys there
## (Main.link_lines()): Up/Down move to the nearest button of the line above /
## below, Left/Right along a line (no wrapping; mirrored right to left); Up
## from the main button goes where it goes in landscape (the last card, or a
## text page's scroll and then the tab), Down from the last line stays. On a
## page without cards only Up from the main button scrolls the page with the
## arrows (Down moves to the next footer line); Page Up/Down scroll it as
## always. The cards and their flip are the same as in landscape.
##
## SIDEWAYS (spec 15.35, amended 2026-12-03: the phone held sideways,
## UiStyle.form() == FORM_SIDEWAYS, laid out at its own size, about 568-870
## x 280-390; read once like UPRIGHT, whose rules it takes: _portrait is
## true too). The window is short, so the outcome stands beside the tabs
## as in landscape: "OutcomeScroll" (SIDEWAYS_OUTCOME_SHARE of the panel, more
## only for a word that needs it, SIDEWAYS_OUTCOME_MAX at most; its heading
## stands on one line where the label step allows it, _fit_heading();
## scrolling inside itself when the heading, the stars and the score are
## taller than the window allows) and "Trace" left of "TabArea", whose tabs
## share its width (_fit_portrait_tabs()) and whose page scrolls. The notes
## move to the pages as upright, and a card's padding above and below is
## SIDEWAYS_CARD_PAD_V. The footer is ONE line: "Buttons" is a
## row, the main button first, then every other button in "MoreButtons" /
## "Line1": SIZE_TARGET high with every button's words on one line, each as
## wide as its words need, where ONE_LINE_BASE allows it (_fit_footer()); else
## all of one width, their text wrapping between words. The parts
## that never scroll give up type as upright (_squeeze_upright()), but
## against a floor of one full line of the page's body text
## (PAGE_FLOOR_LINES_SIDEWAYS, at every font scale; page_floor(): three
## lines do not fit a 280-390 px window beside the outcome, and chasing them
## squeezed the tabs and the footer frame after frame, but less than one
## line showed half an eyebrow), and the rescue steps are taken at every
## font scale, also while the score (and a win's stars) are below the
## outcome column's fold on entry (outcome_short(), amended 2026-12-04: a
## heading that fills the column hid them at 844x390, font 2.0, a win's and
## a failure's alike): the star line, the heading a step down, a win's score
## on one line beside the stars, which keep at least SIDEWAYS_STAR_SHARE of the
## column and are not squeezed there (a failure's sentence keeps wrapping
## in the column); then the squeeze. Each
## button on the one footer line is as tall as the main button (its "Line"
## rows fill the row's height); in landscape the main button is taller
## (SIZE_BUTTON_PRIMARY, style spec) and upright it stands on a line of
## its own, both by design. Keys: the
## footer is one visual line (Main.link_lines(): Left/Right along it, no
## wrapping, mirrored right to left); Up from any of its buttons goes where
## Up from the main button goes upright.
##
## ALONE (phone audit, G5): the win of a level that stars by pieces has no
## score, no points, no times and no notes, so there is no tab and no page:
## the outcome is the whole result, centred in the panel in every form
## (_stand_alone()): the level, the heading, the stars, "You used 3 pieces.
## The best is 2." or "2 pieces: that is the best." ("Par",
## ParCount.stars_text()) and what brings the next star ("StarHint": "Win with
## 2 pieces for the next star."). Each line is as narrow as keeps its number
## of lines (_fit_alone()), so no word stands alone on the last one. In
## landscape the lines have the panel's width, up to ALONE_WIDTH times the
## font scale, and the stars get smaller before anything scrolls. With
## something to say on Summary (the ending, a locked next level) the tabs are
## there as always.
##
## KEYS
##   Left/Right move between the buttons in reading order (wrapping).
##   Ctrl+Tab / Ctrl+Shift+Tab switch tabs from anywhere (focus moves to the
##   tab bar when it was on the page that closes). On the tab bar, Left/Right
##   switch tabs (the focused tab is the open one) and Down enters the page.
##   Up from the buttons goes to the last row of the open page (the rows
##   form a column; Up from the first row reaches the tab bar, Down from the
##   last comes back to the main button). On a page without rows, Up/Down
##   from the buttons scroll it while it can scroll and Up then reaches the
##   tab bar. Page Up/Down always scroll the open page. Escape goes to the
##   level select.
##   Confirm on a focused card turns it over to its advice and back (see
##   CARDS). Any key, also one of these, brings back the key hints that the
##   pointer dissolved, and does its own job as well (see KEY HINTS).
##   THE TAB RING: Tab and Shift+Tab walk every shown control that takes the
##   focus (the tabs, the open page's cards, the buttons), in the order of
##   the tree, the order Godot walks them by itself, and the last leads to
##   the first: every stop names both its neighbours (focus_next /
##   focus_previous; tab_stops(), _link_tab_ring(), written again with the
##   arrows' neighbours whenever a tab opens or the footer is arranged).
##   An order with open ends had one silent stop a lap on the web: where a
##   control's neighbour is the other end of the order and it names none
##   itself, godot-aria swallows the Tab and gives the focus up, so that the
##   browser can go on to the rest of the page; the game's page has nothing
##   there, so no control had the focus, nothing was announced and Enter did
##   nothing until the next Tab. (Settings, the board and the lessons name
##   their neighbours too, each for its own order.) A control added to this
##   screen that takes the focus is in the ring by itself; one that is no
##   button announces its name when it gets the focus, as the cards do
##   (test_result_tabs_smoke, `-- --tab`).
## Screen readers: each tab's accessible name is "What happened, tab 2 of
## 2, selected"; switching tabs is announced; the screen announcement on
## arrival is the result (heading, level, score or reasons, the titles of
## the mistakes most costly first and the pattern's name and points) and
## says that each card opens for what to try; it reads no advice. A card's
## accessible name is its title ("Note 1 of 3. ..." with the place and what it
## cost;
## the pattern's name and points); its accessible description says "Closed"
## and how to open it, with the keys in words from KeyBindings, or "Open",
## the advice and how to hide it. A focused card is read as name plus
## description; opening one announces its advice, closing it says "What to
## try hidden."; both are said at the press, not when the flip ends, and the
## accessible description changes at the press too. The flip and the key
## hints change nothing a screen reader reads: the cue's accessible name
## keeps the key's name when the keycap has faded.
## A card that takes the focus from a mouse click or tap (the left button is
## down, the test Shell.notify_focus() uses) is about to be toggled by that
## same click, so only its name is announced then, not the "Closed. Press
## ..." of a state that is already changing; the toggle announces the rest.
## On the web the cards are PanelContainers, which godot-aria does not
## mirror (AriaSupport.page_state() is empty for a container): there the
## name, the open / closed state and the
## advice reach a screen reader only through these announcements (the
## announcer's live region), not as attributes of an element.
##
## LOOK: UiStyle type variations and tokens only (PANEL_CHAMFER, PANEL_INSET,
## BUTTON_PRIMARY, BUTTON_TAB, LABEL_*, HEADER_*; the cards draw
## UiStyle.panel_box "row" / "row_active" / "row_back" / "row_back_active"
## as a panel override, blended by the key hints, _style_row()); the
## outcome colour (accent / danger / stasis / text), the mono score and the
## LED are token overrides refreshed in _restyle() on every setting change.
## Each tab carries an LED (UiStyle.style_led_tab), lit on the open tab, so
## the open tab is never shown by colour alone. The LEDs breathe with
## UiStyle.glow_level() (no halo under reduced motion or in high contrast);
## faint static scanlines lie under the panel's content (none under reduced
## motion or in high contrast).

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const MistakePictogram := preload("res://src/ui/mistake_pictogram.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const I18n := preload("res://src/systems/i18n.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const ScoreParts := preload("res://src/systems/score_parts.gd")
const HeldText := preload("res://src/ui/held_text.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")

## Tab ids, in tab-bar order, and their titles.
const TAB_SUMMARY: StringName = &"summary"
const TAB_MISTAKES: StringName = &"mistakes"
const TAB_TITLES: Dictionary = {&"summary": "Summary", &"mistakes": "What happened"}
## The pictogram (MistakePictogram kind) of every missed pattern without
## operators ("PatternIcon"); no mistake row uses it, so the block never looks
## like a repeat of a row above it.
const PATTERN_ICON: String = MistakePictogram.KIND_PATTERN

## Margin around the panel and its horizontal padding (UiStyle.panel_box).
const PAGE_MARGIN: float = 48.0
const PAGE_MARGIN_V: float = 32.0
const PANEL_PADDING: float = 24.0
## The panel's padding upright (spec 15.25), on every side.
const PORTRAIT_PANEL_PADDING: float = float(UiStyle.SPACE_3)
## Sideways the window is low: the page's margin and the panel's padding
## above and below, and the gaps round the footer's rule.
const SIDEWAYS_EDGE_V: float = float(UiStyle.SPACE_2)
## The level line's lamp at font scale 1.0, px.
const LED_SIDE: float = 12.0
## The stars' size in landscape at font scale 1.0, px; less only when three
## stars would be wider than the outcome column (_fit_landscape_stars()).
const STAR_BASE: float = 56.0
## The largest star upright at font scale 1.0, px (_portrait_star_base()).
const PORTRAIT_STAR_MAX: float = 40.0
## The same for a result that stands alone upright (ALONE in the header).
const ALONE_STAR_MAX: float = 60.0
## Landscape, a result that stands alone: the width of its lines at font
## scale 1.0 (never past the panel), and the least star size its stars give
## way to where the window is too low for the lines (_fit_landscape_stars()).
const ALONE_WIDTH: float = 560.0
const ALONE_STAR_MIN: float = 20.0
## Upright: how much of their type the parts that never scroll give up per
## step when the screen does not fit (_squeeze_upright()).
const SQUEEZE_STEP_MAX: float = 0.5
const SQUEEZE_STEP_MIN: float = 0.05
## Upright: frames a fitting screen is measured again (_squeeze_checks).
const SQUEEZE_SETTLE_FRAMES: int = 3
## Sideways: how often one fit may follow a tab area that changed its width
## (_settle_sideways()).
const REFITS_MOST: int = 8
## Upright at font scales above 1.0: the lines of body text the tab page
## shows at least (THREE LINES in the header).
const PAGE_FLOOR_LINES: int = 3
## Sideways (SIDEWAYS in the header): the page's floor is one full line of
## its body text, never less than SIZE_TARGET.
const PAGE_FLOOR_LINES_SIDEWAYS: int = 1
## What gives way for those lines, and for the first note of What happened
## (FIRST NOTE in the header), before any type is squeezed, in order.
const RESCUE_STAR_LINE: StringName = &"star_line"
const RESCUE_HEADING: StringName = &"heading_step"
const RESCUE_SCORE: StringName = &"score_line"
const RESCUE_STEPS: Array[StringName] = [RESCUE_STAR_LINE, RESCUE_HEADING, RESCUE_SCORE]
## The type's last floor under the squeeze, as a share of its size at font
## scale 1.0 (never under MIN_TEXT_PX, _squeezed_px()).
const SQUEEZE_LAST_SHARE: float = 0.6
## A screen short by more than this share of the window's height takes every
## rescue step at once (_squeeze_upright()).
const RESCUE_ALL_SHARE: float = 0.2
## The page margins of the compact layout.
const PAGE_MARGIN_COMPACT: float = 16.0
const PAGE_MARGIN_V_COMPACT: float = 12.0
## Width of the outcome column at font scale 1.0 (grows up to x1.2, never
## more than OUTCOME_SHARE of the panel's inner width).
const OUTCOME_WIDTH: float = 440.0
const OUTCOME_SHARE: float = 0.4
## Sideways: the share of the panel's inner width the outcome column takes,
## and the most of it: the notes beside it need the room more.
const SIDEWAYS_OUTCOME_SHARE: float = 0.32
const SIDEWAYS_OUTCOME_MAX: float = 0.5
## Around a sum of times (time_sum()) and an operator's name with its sign
## (isolated_names()): Hebrew keeps them left to right.
const LTR_ISOLATE: String = "\u2066"
const POP_ISOLATE: String = "\u2069"
const NO_BREAK_SPACE: String = HeldText.NO_BREAK_SPACE
## On every label made here: the text it was given, for a screen reader
## (isolated_names() and HeldText write into the label's own).
const META_PLAIN: StringName = &"plain_text"
## The table of the waves' times (_build_timing()).
const TIME_GRID: String = "WaveTimes"
## SIDEWAYS: a failure's score line may be this share of its size, so that
## "Best score 11,550." is not broken in its middle (_break_fail_score()).
const FAIL_SCORE_SHARE: float = 0.8
## Phones: the smallest type, px at font scale 1.0, that the tab names and
## the footer's buttons take to stand on one line; below it they wrap.
const ONE_LINE_BASE: int = 14
## Sideways: a card's padding above and below, px (elsewhere the panel's own).
const SIDEWAYS_CARD_PAD_V: float = 6.0
## The side of a star in a card's cost line at font scale 1.0, px.
const COST_STAR_BASE: float = 15.0
## Sideways, a win's score beside its stars (RESCUE_SCORE): the least share
## of the outcome column the stars keep.
const SIDEWAYS_STAR_SHARE: float = 0.4
## The narrowest the outcome column gets in the compact layout, to leave the
## tab bar its width (_fit_outcome_column()).
const OUTCOME_MIN_COMPACT: float = 220.0
## Above this font scale the outcome heading uses the title step, not display.
const DISPLAY_MAX_SCALE: float = 1.25
## The smallest operator tile of the pattern strip when it stands above the
## text and shrinks to the card's width (_strip_side()).
const PATTERN_MIN_SIDE: float = 32.0
## The main button (Next level / Retry): larger than the others.
const PRIMARY_MIN_WIDTH: float = 240.0
const SIDE_MIN_WIDTH: float = 150.0
const BUTTON_GAP: int = 16
## The share of a [label, value] grid that its labels may keep before they
## wrap (_fit_value_grid()), and the gap between its columns, px: the small
## one where a row does not fit with the other.
const VALUE_GRID_KEY_SHARE: float = 0.4
const VALUE_GRID_GAP: float = float(UiStyle.SPACE_6)
const VALUE_GRID_GAP_SMALL: float = float(UiStyle.SPACE_2)
## Button arrangements (choose_button_layout()).
const LAYOUT_ROW: StringName = &"row"
const LAYOUT_STACK: StringName = &"stack"
const STAR_SEC: float = 0.35
const COUNT_SEC: float = 0.6
## One arrow-key scroll step at font scale 1.0, px.
const SCROLL_STEP: float = 48.0
## The cue line of a card that opens for its advice (closed / open).
const CUE_SHOW: String = "Show what to try"
const CUE_HIDE: String = "Hide what to try"
## The sentence of the screen announcement that replaces the advice texts.
const CARDS_HINT: String = "Each card opens for what to try."
## A pointer press that moved further than this (px) before its release is a
## drag (scrolling the page), not a tap on the card.
const TAP_SLOP: float = 12.0
## Side of the cue's chevron at font scale 1.0, px.
const CHEVRON_SIDE: float = 12.0
## One whole card flip, seconds: the card closes to its edge, the face
## changes, the card opens again (flip_scale()).
const FLIP_SEC: float = 2.0 * UiStyle.MOTION_FAST
## The vertical scale of a card that is edge-on. Never 0: a control without
## height cannot map the pointer and would vanish for a frame.
const FLIP_EDGE_SCALE: float = 0.04

var level_number: int = 0
var outcome: StringName = GameTypes.OUTCOME_INCOMPLETE
var score: int = 0
var stars: int = 0
var best_score: int = 0
var summary: Dictionary = {}
## AttemptAnalysis result of this attempt (empty when none was given).
var analysis: Dictionary = {}
## WaveClock.clean_summary() of the "timing" param ({} = no time rows).
var timing: Dictionary = {}
## Rewinds of this attempt (the "rewinds_used" param, spec 15.19); 0 = no row.
var rewinds_used: int = 0
## The attempt record from setup() ({} without one).
var attempt_record: Dictionary = {}
## The "par" param (spec 15.38): {"used", "best"}, {} without one.
var par: Dictionary = {}
## The "by_pieces" param: the stars count pieces and the score is hidden.
var by_pieces: bool = false
## True when the outcome is the whole result: no tab and no page (ALONE in
## the header). Set by _build().
var _alone: bool = false

var _next_level: int = 0
## The params setup() was given, without "tab" (reload_params()).
var _given_params: Dictionary = {}
## The tab setup() was asked to open (&"" = the default).
var _start_tab: StringName = &""
## The portrait form (spec 15.25), read once in _ready(): a flip reopens the
## screen.
var _portrait: bool = false
## Portrait: the width inside the panel, from the view (_restyle());
## sideways the width of the tab area beside the outcome.
var _portrait_inner: float = 0.0
## The sideways phone form (SIDEWAYS in the header), read once in _ready().
var _sideways: bool = false
## Portrait: the footer lines under the main button ("MoreButtons", a
## VBoxContainer of HBoxContainers "Line1", ...), and how the side buttons
## are spread over them (indices into _side_buttons).
var _lines_box: VBoxContainer = null
var _line_plan: Array = []
## Upright: the share (1.0 down to 1 / font scale) of their type that the
## outcome, the tabs and the footer keep, so they fit the window (_squeeze_upright()).
var _squeeze: float = 1.0
## Upright: frames _squeeze_upright() still looks after the screen fits, as
## wrapped text settles its height a frame after its width.
var _squeeze_checks: int = 0
## Phones: the type has been given back once in this fit (GROWS BACK).
var _regrown: bool = false
## Sideways: how often this fit followed the tab area (REFITS_MOST).
var _refits: int = 0
## How many of RESCUE_STEPS are taken (phones).
var _rescue: int = 0
## Phones: first_note_short() at the last look (_squeeze_upright()).
var _note_short_was: float = 0.0
## "50 more points make 3 stars." over the notes (null without it).
var _star_line: Label = null
## Upright, RESCUE_SCORE on a win: the row the stars and the score share.
var _score_row: HBoxContainer = null
## Upright, RESCUE_SCORE on a win: the score is written in two lines, the
## word over the number (_set_score_stacked()).
var _score_stacked: bool = false
var _panel: PanelContainer = null
var _page: MarginContainer = null
## An HBoxContainer (landscape: outcome | tabs) or, upright, a VBoxContainer.
var _columns: BoxContainer = null
var _outcome_scroll: ScrollContainer = null
var _outcome_box: VBoxContainer = null
var _led: Control = null
var _heading: Label = null
var _star_row: Shell.StarRow = null
var _score_label: Label = null
var _tab_bar: HBoxContainer = null
## The last outcome column fit: (normal column width, inner width, compact 1/0).
var _outcome_fit: Vector3 = Vector3.ZERO
var _tab_hint: RichTextLabel = null
## The spacer before the tab hint, shown and hidden with it (a shown spacer
## adds a separation to the tab bar's width).
var _tab_spacer: Control = null
var _tab_group: ButtonGroup = null
## Tab ids, their buttons and their pages (ScrollContainers), in order.
var _tab_ids: Array[StringName] = []
var _tabs: Array[Button] = []
var _pages: Array[ScrollContainer] = []
var _current_tab: int = -1
var _next_button: Button = null
var _retry_button: Button = null
var _levels_button: Button = null
var _retry_mistakes_button: Button = null
## The main button (_next_button or _retry_button).
var _primary_button: Button = null
## The other buttons, in reading order.
var _side_buttons: Array[Button] = []
var _buttons_box: BoxContainer = null
var _primary_row: HBoxContainer = null
var _left_slot: HBoxContainer = null
var _right_slot: HBoxContainer = null
var _more_row: HFlowContainer = null
var _button_layout: StringName = &""
var _tween: Tween = null
## The focusable "What happened" entries, in ranked order.
var _mistake_rows: Array[PanelContainer] = []
var _pictograms: Array[MistakePictogram] = []
## The card a pointer press started on, and where (a tap toggles it).
var _press_row: PanelContainer = null
var _press_at: Vector2 = Vector2.ZERO
## The card just opened, scrolled into view once the page is laid out again
## (after _reveal_frames frames).
var _reveal_row: PanelContainer = null
var _reveal_frames: int = 0
## The operator pictogram strip of "A pattern to try" (null without one).
var _pattern_strip: Control = null
var _pattern_line: BoxContainer = null
## Seconds since the screen opened (the LED's breathing).
var _clock: float = 0.0
## Keyboard or pointer, from the input events this screen sees (KEY HINTS).
var _input_mode: InputMode = InputMode.new()
## How strongly the keyboard-only decoration shows: 1 in keyboard mode, 0
## once it has dissolved in pointer mode.
var _key_hints: float = 1.0
## Button -> [its own focus box, the ring colour, the gap colour]: the focus
## rings of the tabs and buttons, whose alpha follows _key_hints.
var _focus_boxes: Dictionary = {}
## The page body whose height is let go slowly after a card on it got
## shorter (_hold_height()): null when none, else its height at the start,
## the height it goes to and how far it is (0-1).
var _settle_body: Control = null
var _settle_from: float = 0.0
var _settle_to: float = 0.0
var _settle_t: float = 0.0


## A card: a PanelContainer that keeps its whole place for the pointer while
## it is drawn flatter (THE FLIP in the header). `point` is in the card's own
## scaled coordinates; the test is made against the rectangle the layout
## gave the card, so a click on any part of the card's place reaches it at
## every moment of a flip.
class CardPanel extends PanelContainer:
	func _has_point(point: Vector2) -> bool:
		var on_screen: Vector2 = Vector2(point.x, pivot_offset.y + (point.y - pivot_offset.y) * scale.y)
		return Rect2(Vector2.ZERO, size).has_point(on_screen)


## The small picture in a card's cost line: empty stars, one for a star and
## three for the win. The outline of a StarRow is made for big stars; at this
## size its points ran into each other and past the row's box. These are a
## little fuller, thinner in line, and each is whole in its own square.
class CostStars extends Shell.StarRow:
	## The inner corners' share of the radius (a big star's is 0.42).
	const INNER: float = 0.5
	## How far a point of such a star reaches past its line's middle, in line
	## widths: half a width over the sine of half the point's angle.
	const TIP: float = 1.14

	func line_px() -> float:
		return maxf(1.0, star_px() * 0.08) * (1.25 if high_contrast else 1.0)

	func gap_px() -> float:
		return star_px() * 0.12

	func middle(index: int) -> Vector2:
		var px: float = star_px()
		return Vector2(px * 0.5 + (px + gap_px()) * float(index), maxf(size.y, px) * 0.5)

	## The ten corners of star `index`, from its top point.
	func points(index: int) -> PackedVector2Array:
		var radius: float = star_px() * 0.5 - line_px() * TIP
		var out: PackedVector2Array = PackedVector2Array()
		for corner: int in 10:
			var way: Vector2 = Vector2.UP.rotated(PI * 0.2 * float(corner))
			out.append(middle(index) + way * radius * (1.0 if corner % 2 == 0 else INNER))
		return out

	func _draw() -> void:
		var ink: Color = UiStyle.color_for(&"star.empty", high_contrast)
		for index: int in total:
			var outline: PackedVector2Array = points(index)
			outline.append(outline[0])
			draw_polyline(outline, ink, line_px(), true)


func setup(params: Dictionary) -> void:
	_given_params = params.duplicate(true)
	_given_params.erase("tab")
	var given_tab: Variant = params.get("tab", &"")
	_start_tab = StringName(str(given_tab)) if given_tab is StringName or given_tab is String else &""
	var given_summary: Variant = params.get("summary", {})
	if given_summary is Dictionary:
		summary = given_summary
	level_number = int(_number(params, "level_number", _number(summary, "level_number", 0.0)))
	score = int(_number(params, "score", _number(summary, "score", 0.0)))
	stars = clampi(int(_number(params, "stars", _number(summary, "stars", 0.0))), 0, 3)
	var given_outcome: Variant = params.get("outcome", summary.get("outcome", ""))
	outcome = GameTypes.OUTCOME_INCOMPLETE
	if given_outcome is StringName or given_outcome is String:
		var text: String = str(given_outcome)
		for known: StringName in [GameTypes.OUTCOME_WIN, GameTypes.OUTCOME_OVERLOAD, GameTypes.OUTCOME_STASIS]:
			if text == String(known):
				outcome = known
	best_score = int(_number(params, "best_score", -1.0))
	if best_score < 0:
		var save_node: Shell.SaveScript = Shell.saves()
		best_score = save_node.get_best_score(level_number) if save_node != null else 0
	if is_win():
		best_score = maxi(best_score, score)
	analysis = clean_analysis(params.get("analysis", {}))
	timing = WaveClock.clean_summary(params.get("timing", {}))
	rewinds_used = maxi(0, int(_number(params, "rewinds_used", 0.0)))
	var record: Variant = params.get("attempt_record", {})
	attempt_record = (record as Dictionary).duplicate(true) if record is Dictionary else {}
	by_pieces = bool(params.get("by_pieces", false))
	par = {}
	var given_par: Variant = params.get("par", {})
	if given_par is Dictionary and (given_par as Dictionary).has("used") and (given_par as Dictionary).has("best"):
		par = {"used": maxi(0, int(_number(given_par, "used", 0.0))), "best": maxi(0, int(_number(given_par, "best", 0.0)))}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_next_level = _find_next_level()
	# Open in the mode the player is in (KEY HINTS): no key hints and no
	# focus ring for someone who came here with the mouse or by touch.
	_input_mode.start_as((InputMode.shared() as InputMode).mode)
	_key_hints = _key_hints_target()
	_sideways = UiStyle.form() == UiStyle.FORM_SIDEWAYS
	_portrait = UiStyle.portrait_form() or _sideways
	_build()
	_restyle()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	get_viewport().size_changed.connect(_on_resized)
	(KeyHints.shared() as KeyHints).changed.connect(_on_key_hints_changed)
	_arrange_buttons()
	for row: PanelContainer in _mistake_rows:
		# A container sets its children's scale back to 1 whenever it sorts
		# them; a card that is turning gets its scale again right after.
		var holder: Container = row.get_parent() as Container
		if holder != null and not holder.sort_children.is_connected(_apply_flips):
			holder.sort_children.connect(_apply_flips)
	Shell.focus_silently(_primary_button)
	_play_intro()
	Shell.announce(_announcement())


## The params to open this screen again with (see the header): those of
## setup() plus the open tab.
func reload_params() -> Dictionary:
	var params: Dictionary = _given_params.duplicate(true)
	var open: StringName = current_tab()
	if open != &"":
		params["tab"] = open
	return params


## The focus on the main button (Main, after a layout flip).
func focus_default() -> void:
	Shell.focus_silently(_primary_button)


func _process(delta: float) -> void:
	step(delta)


## One frame of this screen's own motion, `delta` seconds long: the card
## flips, the key hints' fade, the scroll to an opened card (once it has
## turned) and the LED's breath. _process() calls it; a test stops
## processing (set_process(false)) and calls it with its own deltas.
func step(delta: float) -> void:
	_clock += delta
	_step_flips(delta)
	_step_settle(delta)
	_step_key_hints(delta)
	if _reveal_row != null and not is_card_flipping(_reveal_row):
		_reveal_frames -= 1
		if _reveal_frames <= 0:
			_reveal_card()
	# Only the LED breathes; nothing moves under reduced motion or in high
	# contrast (no glow there), so the redraw is skipped then.
	if _led != null and not UiStyle.reduced_motion() and not UiStyle.high_contrast():
		_led.queue_redraw()
		if _current_tab >= 0 and _current_tab < _tabs.size():
			_tabs[_current_tab].queue_redraw()


func _input(event: InputEvent) -> void:
	# Keyboard or pointer (KEY HINTS). The event is only looked at: a key
	# that brings the hints back still does what it always does.
	# The clock is this screen's own (step()), so a test can drive it.
	if _input_mode.feed(event, _clock):
		_on_input_mode_changed()
	# Ctrl+Tab / Ctrl+Shift+Tab: the next / previous tab, from anywhere.
	var with_mods: InputEventWithModifiers = event as InputEventWithModifiers
	if _tab_ids.size() > 1 and with_mods != null and with_mods.ctrl_pressed and event.is_action_pressed(&"ui_focus_next", true, false):
		get_viewport().set_input_as_handled()
		cycle_tab(-1 if with_mods.shift_pressed else 1)
		return
	var scroll: ScrollContainer = _open_page()
	if scroll == null:
		return
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var room: float = bar.max_value - bar.page
	if room <= 0.5:
		return
	var step: float = 0.0
	if event.is_action_pressed(&"ui_page_down", true):
		step = 5.0
	elif event.is_action_pressed(&"ui_page_up", true):
		step = -5.0
	elif not _page_has_rows() and _focus_on_buttons():
		# Rows move the focus instead (their focus neighbours); a page of
		# text scrolls with the arrows, and Up at its top reaches the tabs.
		# Upright Down moves between the footer lines, and only Up from the
		# main button scrolls.
		if _portrait:
			if event.is_action_pressed(&"ui_up", true) and scroll.scroll_vertical > 0 \
					and get_viewport().gui_get_focus_owner() == _primary_button:
				step = -1.0
		elif event.is_action_pressed(&"ui_down", true) and float(scroll.scroll_vertical) < room - 0.5:
			step = 1.0
		elif event.is_action_pressed(&"ui_up", true) and scroll.scroll_vertical > 0:
			step = -1.0
	if step != 0.0:
		scroll.scroll_vertical += int(step * SCROLL_STEP * Shell.font_scale())
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		handle_back()


## Back / Escape: to the level select, focused on this level.
func handle_back() -> bool:
	Shell.go_to(Shell.SCREEN_LEVEL_SELECT, {"level_number": level_number})
	return true


func is_win() -> bool:
	return outcome == GameTypes.OUTCOME_WIN


# ----------------------------------------------------------------------------
# Tabs
# ----------------------------------------------------------------------------

## The tab ids shown, in order (TAB_SUMMARY, TAB_MISTAKES).
func tab_ids() -> Array[StringName]:
	return _tab_ids.duplicate()


## The id of the open tab (&"" when there is none).
func current_tab() -> StringName:
	return _tab_ids[_current_tab] if _current_tab >= 0 and _current_tab < _tab_ids.size() else &""


## The tab button of `id` (null when that tab is not shown).
func tab_button(id: StringName) -> Button:
	var index: int = _tab_ids.find(id)
	return _tabs[index] if index >= 0 else null


## Opens the tab `id`; false when there is no such tab.
func open_tab(id: StringName) -> bool:
	var index: int = _tab_ids.find(id)
	if index < 0:
		return false
	_select_tab(index, true)
	return true


## Opens the next (`step` 1) or previous (-1) tab, wrapping. When the focus
## was inside the page that closes, it moves to the new tab button.
func cycle_tab(step: int) -> void:
	if _tab_ids.size() < 2:
		return
	var index: int = posmod(_current_tab + step, _tab_ids.size())
	var focused: Control = get_viewport().gui_get_focus_owner()
	var was_in_page: bool = focused != null and _current_tab >= 0 and _pages[_current_tab].is_ancestor_of(focused)
	var was_on_tab: bool = focused != null and _tabs.has(focused as Button)
	_select_tab(index, true)
	if was_in_page or was_on_tab:
		Shell.focus_silently(_tabs[index])


## Shows page `index`, presses its tab, renames the tabs for screen readers
## and links the focus again. `announce`: say the new tab.
func _select_tab(index: int, announce: bool) -> void:
	if index < 0 or index >= _tab_ids.size():
		return
	var changed: bool = index != _current_tab
	_current_tab = index
	if changed:
		# A card must not be left half turned on a page that closes.
		finish_flips()
	for i: int in _tab_ids.size():
		var open: bool = i == index
		_pages[i].visible = open
		_tabs[i].set_pressed_no_signal(open)
		_tabs[i].accessibility_name = _tab_spoken(i)
		_tabs[i].queue_redraw()
	if _buttons_box != null:
		_link_focus()
	if changed and _portrait and is_inside_tree():
		# Upright the open page counts for the fit (_squeeze_upright()).
		_refits = 0
		_squeeze_checks = SQUEEZE_SETTLE_FRAMES
		_queue_squeeze()
	if announce and changed:
		Shell.announce(I18n.t("%s, tab %d of %d.") % [I18n.t(str(TAB_TITLES[_tab_ids[index]])), index + 1, _tab_ids.size()])


## "What happened, tab 2 of 2, selected".
func _tab_spoken(index: int) -> String:
	var title: String = I18n.t(str(TAB_TITLES[_tab_ids[index]]))
	if index == _current_tab:
		return I18n.t("%s, tab %d of %d, selected") % [title, index + 1, _tab_ids.size()]
	return I18n.t("%s, tab %d of %d") % [title, index + 1, _tab_ids.size()]


func _open_page() -> ScrollContainer:
	return _pages[_current_tab] if _current_tab >= 0 and _current_tab < _pages.size() else null


## The focusable rows of the open page (only What happened has rows).
func _open_rows() -> Array[PanelContainer]:
	if current_tab() == TAB_MISTAKES:
		return _mistake_rows
	return [] as Array[PanelContainer]


func _page_has_rows() -> bool:
	return not _open_rows().is_empty()


func _focus_on_buttons() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused != null and _buttons_box != null and _buttons_box.is_ancestor_of(focused)


func _on_tab_focus(index: int) -> void:
	# The focused tab is the open one (Left/Right on the tab bar switch).
	if index != _current_tab:
		_select_tab(index, true)


func _on_tab_toggled(pressed: bool, index: int) -> void:
	if pressed and index != _current_tab:
		_select_tab(index, true)
	elif not pressed and index == _current_tab:
		_tabs[index].set_pressed_no_signal(true)


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

## Explains a failed attempt in the words of the notes (the sentences are
## AttemptAnalysis' own). Returns {heading: String, lead: String, reasons:
## Array[String], heard: Array[String], tips: Array[String]}: `heard` has each
## reason as a screen reader says it, an Observer always with its tag; written
## it has one only where two ask for the same number (WHICH OBSERVER in
## AttemptAnalysis). `p_summary` is
## GameSession.get_summary() (may be empty). `limits` (_limits()) holds the
## level's equilibrium_min, equilibrium_max, overload_threshold and
## stagnation_threshold and the operators it gives ("ops"); missing keys use
## the game defaults and all four operators.
static func explain_failure(p_outcome: StringName, p_summary: Dictionary, limits: Dictionary = {}) -> Dictionary:
	var reasons: Array[String] = []
	var heard: Array[String] = []
	var tips: Array[String] = []
	var heading: String = I18n.t("Not yet")
	var lead: String = ""
	var has_chaos: bool = p_summary.has("chaos") and bool(p_summary.get("entropy_enabled", true))
	var chaos: float = _number(p_summary, "chaos", 50.0)
	var played: int = int(_number(p_summary, "turns_played", 0.0))
	var waves: int = int(_number(p_summary, "turns_total", 0.0))
	var lost: int = int(_number(p_summary, "lost_total", 0.0))
	var zone_min: float = _number(limits, "equilibrium_min", GameTypes.DEFAULT_EQUILIBRIUM_MIN)
	var zone_max: float = _number(limits, "equilibrium_max", GameTypes.DEFAULT_EQUILIBRIUM_MAX)
	var overload_at: float = _number(limits, "overload_threshold", GameTypes.DEFAULT_OVERLOAD_THRESHOLD)
	var stasis_at: float = _number(limits, "stagnation_threshold", GameTypes.DEFAULT_STAGNATION_THRESHOLD)
	var ops: Array[int] = []
	ops.assign(limits.get("ops", range(GameTypes.OP_TYPE_COUNT)))
	# Every wave was played: it did not end early.
	var last_wave: bool = waves > 0 and played >= waves
	# The wave it ended in, as a note names it.
	var wave: String = AttemptAnalysis.waves_heading([played]) if played > 0 else I18n.t("The last wave")

	match p_outcome:
		GameTypes.OUTCOME_OVERLOAD:
			heading = Names.OVERLORD
			lead = (I18n.t("%s: chaos rules.") if last_wave else I18n.t("%s: chaos rules, so the level ended early.")) % I18n.t(Names.ENDING_OVERLORD)
			if has_chaos:
				reasons.append(AttemptAnalysis.overload_text(wave, chaos, overload_at))
			if lost > 0:
				reasons.append(I18n.tn("%d particle was lost on the way. Every lost particle adds chaos.", "%d particles were lost on the way. Every lost particle adds chaos.", lost) % lost)
			tips.append(AttemptAnalysis.chaos_advice(true, ops, lost > 0))
		GameTypes.OUTCOME_STASIS:
			heading = Names.BASIS
			lead = (I18n.t("%s: the board is all order.") if last_wave else I18n.t("%s: the board is all order, so the level ended early.")) % I18n.t(Names.ENDING_BASIS)
			if has_chaos:
				reasons.append(AttemptAnalysis.stasis_text(wave, chaos, stasis_at))
			tips.append(AttemptAnalysis.chaos_advice(false, ops, false))
		_:
			# EARLY END (first world, the exact rule): an Observer got too many
			# before the last wave, which ends the try at once. Then only that
			# Observer is a reason: the waves that never came leave no short
			# Observer, no required combo and no chaos to judge, and their
			# particles were never lost (final review 2026-12-18, spec 15.11).
			var early: bool = waves > 1 and played > 0 and played < waves
			if early:
				lead = I18n.t("The try ended in wave %d of %d: an %s got too many.") % [played, waves, Names.OBSERVER]
			elif waves == 1:
				# A level of one wave (level 1): its own sentence.
				lead = I18n.t("The one wave was played, but not every goal was met.")
			else:
				lead = I18n.t("All waves were played, but not every goal was met.")
			var zones: Variant = p_summary.get("zones", [])
			var zone_list: Array = zones if zones is Array else []
			var zone_short: bool = false
			# The ones without their number: [zone index, delivered, need].
			var missed: Array = []
			for index: int in zone_list.size():
				if not (zone_list[index] is Dictionary):
					continue
				var zone: Dictionary = zone_list[index]
				var delivered: int = int(_number(zone, "delivered", 0.0))
				var need: int = _zone_need(zone)
				var state: StringName = StringName(zone.get("state", GameTypes.zone_state(delivered, need)))
				if state == GameTypes.ZONE_OVER or (state != GameTypes.ZONE_EXACT and not early):
					zone_short = zone_short or state != GameTypes.ZONE_OVER
					missed.append([int(_number(zone, "zone_index", float(index))), delivered, need])
			var tagged: bool = _zones_need_tags(zone_list)
			if missed.size() > 1 and not tagged:
				reasons.append(AttemptAnalysis.the_observers(missed) + ".")
				var each: PackedStringArray = PackedStringArray()
				for entry: Array in missed:
					each.append(_missed_text(AttemptAnalysis.observer_text(entry[0]), entry))
				heard.append(" ".join(each))
			else:
				for entry: Array in missed:
					var tag: String = "" if zone_list.size() == 1 else AttemptAnalysis.observer_text(entry[0])
					reasons.append(_missed_text(tag if tag.is_empty() or tagged else AttemptAnalysis.one_observer(), entry))
					heard.append(_missed_text(tag, entry))
			if zone_short:
				tips.append(I18n.t("Each %s takes only the type it shows. Turn more of those particles toward it.") % Names.OBSERVER)
			var missing: Variant = [] if early else p_summary.get("missing_required_combos", [])
			var missing_list: Array = missing if missing is Array else []
			for combo: Variant in missing_list:
				var combo_id: StringName = StringName(str(combo))
				if not GameTypes.combo_by_id(combo_id).is_empty():
					reasons.append(AttemptAnalysis.required_text(combo_id))
					tips.append(AttemptAnalysis.pass_text(combo_id))
			# Chaos decides only after the last wave, never after an early end.
			if has_chaos and not early and (chaos > zone_max or chaos < zone_min):
				reasons.append(AttemptAnalysis.chaos_end_text(chaos, zone_min, zone_max))
				tips.append(AttemptAnalysis.chaos_advice(chaos > zone_max, ops, lost > 0))
			if lost > 0 and zone_short:
				reasons.append(I18n.tn("%d particle was lost instead of collected.", "%d particles were lost instead of collected.", lost) % lost)
			if reasons.is_empty() and not early:
				reasons.append(I18n.t("At least one goal of the level was still open when the last wave ended."))
				tips.append(I18n.t("Open the hint during the level to see how the goals can be reached."))
	# Every other reason, which all come after the Observers', is heard as
	# it is written.
	heard.append_array(reasons.slice(heard.size()))
	return {"heading": heading, "lead": lead, "reasons": reasons, "heard": heard, "tips": tips}


## How an Observer missed its number, `entry` as [zone index, delivered,
## need]; `who` as for AttemptAnalysis.short_text().
static func _missed_text(who: String, entry: Array) -> String:
	if int(entry[1]) > int(entry[2]):
		return AttemptAnalysis.too_many_text(who, entry[1], entry[2])
	return AttemptAnalysis.short_text(who, entry[1], entry[2])


## True where the numbers of a summary's `zones` do not tell its Observers
## apart, so that the page writes their tags.
static func _zones_need_tags(zones: Array) -> bool:
	var numbers: Array[int] = []
	for zone: Variant in zones:
		if zone is Dictionary:
			numbers.append(int(_number(zone, "required", float(_zone_need(zone)))))
	return AttemptAnalysis.same_numbers(numbers)


func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override(&"margin_left", int(PAGE_MARGIN))
	margin.add_theme_constant_override(&"margin_right", int(PAGE_MARGIN))
	margin.add_theme_constant_override(&"margin_top", int(PAGE_MARGIN_V))
	margin.add_theme_constant_override(&"margin_bottom", int(PAGE_MARGIN_V))
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = margin
	_page.minimum_size_changed.connect(_on_page_size_asked)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.theme_type_variation = UiStyle.PANEL_CHAMFER
	_panel.draw.connect(_draw_scanlines)
	margin.add_child(_panel)

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	_panel.add_child(layout)

	# Upright: one column, the outcome over the tabs (see UPRIGHT); sideways
	# the outcome beside them, as in landscape (SIDEWAYS).
	var columns: BoxContainer = VBoxContainer.new() if _portrait and not _sideways else HBoxContainer.new()
	columns.name = "Columns"
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override(&"separation", UiStyle.SPACE_6)
	layout.add_child(columns)
	_columns = columns

	_outcome_box = VBoxContainer.new()
	_outcome_box.minimum_size_changed.connect(_on_page_size_asked)
	_outcome_box.name = "Outcome"
	_outcome_box.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	if _portrait and not _sideways:
		# Never scrolls: the tab page under it takes what is left.
		_outcome_box.size_flags_horizontal = Control.SIZE_FILL
		_outcome_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_outcome_box.add_theme_constant_override(&"separation", UiStyle.SPACE_1)
		columns.add_child(_outcome_box)
	else:
		_outcome_scroll = ScrollContainer.new()
		_outcome_scroll.name = "OutcomeScroll"
		_outcome_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_outcome_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		columns.add_child(_outcome_scroll)
		_outcome_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_outcome_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_outcome_box.alignment = BoxContainer.ALIGNMENT_CENTER
		_outcome_scroll.add_child(_outcome_box)

		var trace: VSeparator = VSeparator.new()
		trace.name = "Trace"
		columns.add_child(trace)

	var tab_area: VBoxContainer = VBoxContainer.new()
	tab_area.name = "TabArea"
	tab_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_area.add_theme_constant_override(&"separation", 0)
	columns.add_child(tab_area)
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Tabs"
	_tab_bar.add_theme_constant_override(&"separation", UiStyle.SPACE_1)
	_tab_bar.minimum_size_changed.connect(_refit_outcome, CONNECT_DEFERRED)
	tab_area.add_child(_tab_bar)
	var tab_panel: PanelContainer = PanelContainer.new()
	tab_panel.name = "TabPanel"
	tab_panel.theme_type_variation = UiStyle.PANEL_INSET
	tab_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_area.add_child(tab_panel)

	var summary_scroll: ScrollContainer = _make_page("SummaryScroll")
	var summary_body: VBoxContainer = _make_page_body(summary_scroll, "SummaryBody")
	var mistakes_scroll: ScrollContainer = _make_page("Scroll")
	var mistakes_body: VBoxContainer = _make_page_body(mistakes_scroll, "WhatWentWrong")

	_build_eyebrow()
	var failure: Dictionary = {}
	if is_win():
		_build_win(summary_body, mistakes_body)
	else:
		failure = explain_failure(outcome, summary, _limits())
		_build_failure(mistakes_body, failure)
	if not by_pieces:
		_build_par(summary_body)
		_build_points(summary_body)
		_build_breakdown(summary_body)
		_build_timing(summary_body)
	_alone = is_win() and by_pieces and summary_body.get_child_count() == 0 and mistakes_body.get_child_count() == 0
	if _alone:
		_stand_alone()
	elif _portrait:
		_move_notes_to_pages(summary_body, mistakes_body)

	var has_mistakes_tab: bool = mistakes_body.get_child_count() > 0
	if summary_body.get_child_count() == 0 and not has_mistakes_tab and not _alone:
		var none: Label = _wrapped(I18n.t("No details were recorded for this attempt."), UiStyle.LABEL_MUTED)
		none.name = "NoDetails"
		summary_body.add_child(none)
	if summary_body.get_child_count() > 0:
		_add_tab(TAB_SUMMARY, summary_scroll, tab_panel)
	else:
		summary_scroll.free()
	if has_mistakes_tab:
		_add_tab(TAB_MISTAKES, mistakes_scroll, tab_panel)
	else:
		mistakes_scroll.free()
	_build_tab_hint()
	_tab_bar.visible = _tab_ids.size() > 1
	var notes_title: Control = mistakes_body.get_node_or_null("MistakesTitle") as Control if has_mistakes_tab else null
	if notes_title != null:
		# The open tab says "What happened" already.
		notes_title.visible = not _tab_bar.visible
	var first: int = _tab_ids.find(TAB_MISTAKES)
	if _start_tab != &"" and _tab_ids.has(_start_tab):
		first = _tab_ids.find(_start_tab)
	_select_tab(first if first >= 0 else 0, false)

	var rule: HSeparator = HSeparator.new()
	rule.name = "Rule"
	if _sideways:
		layout.add_theme_constant_override(&"separation", int(SIDEWAYS_EDGE_V))
		rule.add_theme_constant_override(&"separation", 1)
	layout.add_child(rule)
	_build_buttons(layout)


## ALONE (see the header): hides the tab area and centres the outcome in the
## panel. Its lines get their widths in _fit_alone().
func _stand_alone() -> void:
	(_columns.get_node("TabArea") as Control).hide()
	var trace: Control = _columns.get_node_or_null("Trace") as Control
	if trace != null:
		trace.hide()
	if _outcome_scroll != null:
		_outcome_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_outcome_box.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		_outcome_scroll.resized.connect(_fit_landscape_stars, CONNECT_DEFERRED)
		_outcome_box.minimum_size_changed.connect(_fit_landscape_stars, CONNECT_DEFERRED)
	else:
		_outcome_box.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		_outcome_box.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	var eyebrow: HBoxContainer = _outcome_box.get_node("Eyebrow") as HBoxContainer
	eyebrow.alignment = BoxContainer.ALIGNMENT_CENTER
	(eyebrow.get_node("LevelLine") as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_star_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for line: Label in _alone_lines():
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## ALONE: the outcome's lines of text, top to bottom.
func _alone_lines() -> Array[Label]:
	var lines: Array[Label] = [_heading]
	for line_name: String in ["Par", "StarHint"]:
		var line: Label = _outcome_box.get_node_or_null(line_name) as Label
		if line != null:
			lines.append(line)
	return lines


## ALONE: gives each line of text the smallest width that keeps its number of
## lines (HeldText.balanced_width()), so a wrapped one is shared out evenly
## round the middle. After the type was set.
func _fit_alone() -> void:
	if not _alone:
		return
	var column: float = _portrait_inner if _portrait else _outcome_box.custom_minimum_size.x
	for line: Label in _alone_lines():
		line.custom_minimum_size.x = _balanced(line, HeldText.whole(line), column)
	var eyebrow: HBoxContainer = _outcome_box.get_node("Eyebrow") as HBoxContainer
	var level_line: Label = eyebrow.get_node("LevelLine") as Label
	level_line.custom_minimum_size.x = _balanced(level_line, level_line.text.to_upper(), column - _led.custom_minimum_size.x - float(eyebrow.get_theme_constant(&"separation")))


## The width that `text` in `label`'s type gets in a column `column` px wide.
static func _balanced(label: Label, text: String, column: float) -> float:
	var face: Font = label.get_theme_font(&"font")
	return minf(maxf(column, 0.0), ceilf(HeldText.balanced_width(text, face, label.get_theme_font_size(&"font_size"), floorf(column))) + 1.0)


## Upright: the outcome keeps the heading, the stars and the score (spec
## 15.25); the notes under them go to the top of a page. The best score (on
## a level that stars by pieces the pieces used), the next-star hint and a
## failure's lead open Summary: on What happened the first note says it. A
## failure without notes or a Summary has its lead on What happened. Their
## texts and names stay.
func _move_notes_to_pages(summary_body: VBoxContainer, mistakes_body: VBoxContainer) -> void:
	var at: int = 0
	for note_name: String in ["Par", "Best", "StarHint"]:
		var note: Node = _outcome_box.get_node_or_null(note_name)
		if note != null:
			AriaSupport.move_subtree(note, summary_body, false)
			summary_body.move_child(note, at)
			at += 1
	var lead: Node = _outcome_box.get_node_or_null("Lead")
	if lead != null:
		var body: VBoxContainer = summary_body if _has_mistakes() and summary_body.get_child_count() > 0 else mistakes_body
		AriaSupport.move_subtree(lead, body, false)
		body.move_child(lead, 0)


## One tab page: a vertical scroll region that follows the focus.
func _make_page(node_name: String) -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# A tap of a finger that trembles is no swipe: it turns its card.
	scroll.scroll_deadzone = FingerScroll.SLOP
	FingerScroll.watch(scroll)
	scroll.scroll_started.connect(_on_page_dragged)
	return scroll


## The finger moves the page: its press opens no card, wherever it lifts, and
## no card that is still turning pulls the page back under it.
func _on_page_dragged() -> void:
	_press_row = null
	_reveal_row = null


func _make_page_body(scroll: ScrollContainer, node_name: String) -> VBoxContainer:
	var body: VBoxContainer = VBoxContainer.new()
	body.name = node_name
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	# A little room on the right for the scroll bar and the focus ring.
	var pad: MarginContainer = MarginContainer.new()
	pad.name = "Pad"
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, UiStyle.SPACE_1 if _sideways and side != &"margin_left" else UiStyle.SPACE_2)
	pad.add_theme_constant_override(&"margin_right", UiStyle.SPACE_4)
	pad.add_child(body)
	scroll.add_child(pad)
	return body


## Adds the tab `id` for `page` (put into `holder`).
func _add_tab(id: StringName, page: ScrollContainer, holder: PanelContainer) -> void:
	var index: int = _tab_ids.size()
	holder.add_child(page)
	if _tab_group == null:
		_tab_group = ButtonGroup.new()
		_tab_group.allow_unpress = false
	var tab: Button = Button.new()
	tab.name = "Tab_%s" % id
	tab.text = I18n.t(str(TAB_TITLES[id]))
	tab.theme_type_variation = UiStyle.BUTTON_TAB
	tab.toggle_mode = true
	tab.button_group = _tab_group
	tab.focus_mode = Control.FOCUS_ALL
	tab.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TAB)
	if _portrait:
		# The tabs share the width; a long name wraps, it is never cut.
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tab.accessibility_description = I18n.t("Left and Right switch tabs; Control+Tab switches them from anywhere on this screen.") if not OS.has_feature("web") else I18n.t("Left and Right switch tabs.")
	Shell.wire_feedback(tab)
	tab.toggled.connect(_on_tab_toggled.bind(index))
	tab.focus_entered.connect(_on_tab_focus.bind(index))
	_tab_bar.add_child(tab)
	_tab_ids.append(id)
	_tabs.append(tab)
	_pages.append(page)


## "Ctrl + Tab" key caps at the right end of the tab bar (not on the web,
## where the browser keeps Ctrl+Tab for itself).
func _build_tab_hint() -> void:
	if _tab_ids.size() < 2 or OS.has_feature("web"):
		return
	_tab_spacer = Control.new()
	_tab_spacer.name = "TabHintSpacer"
	_tab_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_bar.add_child(_tab_spacer)
	_tab_hint = Keycap.make_rich_label(_caption_base())
	_tab_hint.name = "TabHint"
	_tab_hint.size_flags_horizontal = Control.SIZE_SHRINK_END
	_tab_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tab_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tab_bar.add_child(_tab_hint)


## The tab hint text, refreshed with the settings.
func _fill_tab_hint() -> void:
	if _tab_hint == null:
		return
	Keycap.fill_rich_text(_tab_hint, I18n.t("%s %s switch tabs") % [Keycap.cap_token("Ctrl"), Keycap.cap_token("Tab")], _caption_base(), UiStyle.color(&"text.secondary"))


static func _caption_base() -> int:
	var spec: Array = UiStyle.TYPE_SCALE[&"caption"]
	return int(spec[0])


## The LED and "Level 8: Wave Collapse" over the heading.
func _build_eyebrow() -> void:
	var eyebrow: HBoxContainer = HBoxContainer.new()
	eyebrow.name = "Eyebrow"
	eyebrow.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	_outcome_box.add_child(eyebrow)
	_led = Control.new()
	_led.name = "Led"
	_led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_led.draw.connect(_draw_led)
	eyebrow.add_child(_led)
	var level_line: Label = _label(_level_title(), UiStyle.LABEL_CAPTION)
	level_line.name = "LevelLine"
	level_line.uppercase = true
	level_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eyebrow.add_child(level_line)

	_heading = _label(I18n.t("Level complete") if is_win() else "", UiStyle.HEADER_DISPLAY)
	_heading.name = "Heading"
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome_box.add_child(_heading)


func _build_win(summary_body: VBoxContainer, mistakes_body: VBoxContainer) -> void:
	_star_row = Shell.StarRow.new()
	_star_row.name = "Stars"
	_star_row.total = 3
	_star_row.earned = stars
	_star_row.base_size = STAR_BASE
	_star_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_outcome_box.add_child(_star_row)

	if not by_pieces:
		_score_label = _label(_score_text(score), UiStyle.LABEL_NUMERIC_LARGE)
		_score_label.name = "Score"
		_outcome_box.add_child(_score_label)

		var best_text: String = I18n.t("Best score %s") % Shell.format_score(best_score)
		if score >= best_score and score > 0:
			best_text = I18n.t("Best score %s. This is your best run.") % Shell.format_score(best_score)
		var best_label: Label = _wrapped(best_text, UiStyle.LABEL_MUTED)
		best_label.name = "Best"
		_outcome_box.add_child(best_label)
	elif not par.is_empty():
		var used_label: Label = _wrapped(ParCount.stars_text(int(par["used"]), int(par["best"])), UiStyle.LABEL_BODY)
		used_label.name = "Par"
		_outcome_box.add_child(used_label)

	var star_hint: String = _next_star_text()
	if _has_mistakes() and stars < 3 and not _portrait:
		# The star line over the notes says it (on a phone Summary does too).
		star_hint = ""
	if not star_hint.is_empty():
		var hint: Label = _wrapped(star_hint, UiStyle.LABEL_MUTED)
		hint.name = "StarHint"
		_outcome_box.add_child(hint)

	var level_node: Shell.LevelsScript = Shell.levels()
	var last_level: int = level_node.get_level_count() if level_node != null else GameTypes.LEVEL_COUNT
	var save_node: Shell.SaveScript = Shell.saves()
	if level_number >= last_level and _all_levels_won(last_level):
		var total: int = save_node.total_stars() if save_node != null else 0
		var ending: Label = _wrapped(
			I18n.t("%s holds. You have balanced the whole board: all %d levels are complete, with %d of %d stars. Thank you for playing.") % [Names.EQUILIBRIUM, last_level, total, last_level * 3],
			UiStyle.LABEL_ACCENT)
		ending.name = "Ending"
		summary_body.add_child(ending)
	elif _next_level == 0 and level_number < last_level:
		var waiting: Label = _wrapped(_no_next_text(), UiStyle.LABEL_MUTED)
		waiting.name = "NoNextNote"
		summary_body.add_child(waiting)
	if stars >= 3 and bool(analysis.get("full_score", false)) and not by_pieces:
		var clean: Label = _wrapped(I18n.t("Nothing to note."), UiStyle.LABEL_GOOD)
		clean.name = "NoMistakes"
		summary_body.add_child(clean)
	elif _has_mistakes():
		_build_mistakes(mistakes_body)
	if _has_pattern():
		_build_pattern(mistakes_body)


func _build_failure(mistakes_body: VBoxContainer, failure: Dictionary) -> void:
	_heading.text = str(failure.get("heading", ""))
	var lead: Label = _wrapped(str(failure.get("lead", "")), UiStyle.LABEL_BODY)
	lead.name = "Lead"
	_outcome_box.add_child(lead)

	if not by_pieces:
		_score_label = _wrapped(fail_score_text(score, best_score), UiStyle.LABEL_NUMERIC)
		_score_label.name = "Score"
		_outcome_box.add_child(_score_label)

	if _has_mistakes():
		# The specific mistakes of this attempt replace the generic lists.
		_build_mistakes(mistakes_body)
	else:
		_build_generic_failure(mistakes_body, failure)
	if _has_pattern():
		_build_pattern(mistakes_body)


## The score line of a try that was not won. A best score of 0 is left out:
## it teaches nothing. So is one below this try's score: the saved best is
## the best WIN (the board records a score only for a win), a lost try can
## score more, and "Score 250. Best score 200." would read as a new best
## that the line itself denies.
static func fail_score_text(p_score: int, p_best: int) -> String:
	if p_best <= 0 or p_score > p_best:
		return _score_text(p_score)
	return I18n.t("%s. Best score %s.") % [_score_text(p_score), Shell.format_score(p_best)]


## `text` with every sentence on a line of its own (a narrow column would
## break "Score 0. Best score 280." before its last number).
static func sentence_lines(text: String) -> String:
	return text.replace(". ", ".\n")


## The generic explanation (explain_failure), used without an analysis.
func _build_generic_failure(body: VBoxContainer, failure: Dictionary) -> void:
	var reasons: Array = failure.get("reasons", [])
	var heard: Array = failure.get("heard", reasons)
	if not reasons.is_empty():
		body.add_child(_section_title(I18n.t("What happened"), "ReasonsTitle"))
		for i: int in reasons.size():
			var reason: Label = _wrapped(str(reasons[i]), UiStyle.LABEL_BODY)
			reason.name = "Reason%d" % (i + 1)
			reason.accessibility_name = str(heard[i])
			body.add_child(reason)
	var tips: Array = failure.get("tips", [])
	if not tips.is_empty():
		body.add_child(_section_title(I18n.t("What to try"), "TipsTitle"))
		for i: int in tips.size():
			var tip: Label = _wrapped(str(tips[i]), UiStyle.LABEL_BODY)
			tip.name = "Tip%d" % (i + 1)
			body.add_child(tip)


## "What happened": the star line, one focusable entry per mistake (most
## costly first), "and N more", and the gap to the best known play per turn.
func _build_mistakes(body: VBoxContainer) -> void:
	body.add_child(_section_title(I18n.t("What happened"), "MistakesTitle"))
	var star_text: String = str(analysis.get("star_line", ""))
	if not star_text.is_empty():
		_star_line = _wrapped(star_text, UiStyle.LABEL_CAPTION)
		_star_line.name = "StarLine"
		body.add_child(_star_line)
	var mistakes: Array = analysis.get("mistakes", [])
	for i: int in mistakes.size():
		body.add_child(_mistake_row(i, mistakes.size(), mistakes[i]))
	var more_text: String = str(analysis.get("more_text", ""))
	if not more_text.is_empty():
		var more: Label = _wrapped(more_text, UiStyle.LABEL_MUTED)
		more.name = "MoreMistakes"
		body.add_child(more)
	# Points are worth nothing on a try that was not won.
	var gap_text: String = str(analysis.get("turn_gap_text", "")) if is_win() else ""
	if not gap_text.is_empty():
		var gaps: Label = _wrapped(gap_text, UiStyle.LABEL_MUTED)
		gaps.name = "TurnGaps"
		body.add_child(gaps)


## One card: pictogram | the note's title / what it cost / cue. The advice
## ("Try") takes the place of the cost line on the back face (see CARDS in
## the header).
func _mistake_row(index: int, total: int, mistake: Dictionary) -> PanelContainer:
	var row: PanelContainer = CardPanel.new()
	row.name = "Mistake%d" % (index + 1)
	row.theme_type_variation = UiStyle.PANEL_ROW
	row.focus_mode = Control.FOCUS_ALL
	# PASS: the wheel and a touch drag over a card still scroll the page.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var blocking: bool = int(mistake.get("stars", 0)) > 0
	var token: StringName = &"status.danger" if blocking else &"accent"
	var icon: MistakePictogram = MistakePictogram.create(str(mistake.get("kind", "")), _icon_side(), UiStyle.color(token))
	icon.set_meta(&"mistake_token", token)
	icon.name = "Pictogram"
	line.add_child(icon)
	_pictograms.append(icon)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(texts)
	var head: Label = _wrapped(str(mistake.get("title", "")), UiStyle.LABEL_BODY)
	head.name = "Head"
	texts.add_child(head)
	if not str(mistake.get("cost_text", "")).is_empty():
		texts.add_child(_cost_line(row, mistake))
	var try_text: String = str(mistake.get("try", ""))
	if not try_text.is_empty():
		var tip: Label = _wrapped(try_text, UiStyle.LABEL_MUTED)
		tip.name = "Try"
		_add_advice(row, texts, tip)
	for child: Node in texts.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.accessibility_name = I18n.t("Note %d of %d. %s") % [index + 1, total, Names.spoken_text(mistake_title(mistake))]
	_wire_row(row)
	return row


## The quiet line under a note's title: what it cost ("Cost"), after its
## picture ("CostStars"): one empty star for a star, all three for the win.
func _cost_line(row: PanelContainer, mistake: Dictionary) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.name = "CostLine"
	line.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	var costs: StringName = StringName(str(mistake.get("costs", "")))
	if costs == AttemptAnalysis.COST_WIN or costs == AttemptAnalysis.COST_STAR:
		var picture: CostStars = CostStars.new()
		picture.name = "CostStars"
		picture.total = 3 if costs == AttemptAnalysis.COST_WIN else 1
		picture.base_size = COST_STAR_BASE
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(picture)
		row.set_meta(&"cost_stars", picture)
	var cost: Label = _wrapped(str(mistake.get("cost_text", "")), UiStyle.LABEL_CAPTION)
	cost.name = "Cost"
	line.add_child(cost)
	row.set_meta(&"front_line", line)
	return line


## Focus and pointer handling shared by the mistake cards and the pattern.
func _wire_row(row: PanelContainer) -> void:
	row.focus_entered.connect(_on_row_focus.bind(row))
	row.focus_exited.connect(_on_row_blur.bind(row))
	row.mouse_entered.connect(_on_row_pointer.bind(row, true))
	row.mouse_exited.connect(_on_row_pointer.bind(row, false))
	row.gui_input.connect(_on_row_input.bind(row))
	# The card turns around its middle, whatever its size becomes.
	row.resized.connect(_apply_flip.bind(row))
	_mistake_rows.append(row)
	_refresh_card(row)


# ----------------------------------------------------------------------------
# Cards that open for their advice (see CARDS in the header)
# ----------------------------------------------------------------------------

## Makes `row` a card that opens: `advice` (its text is what is spoken when
## the card opens) goes into `texts`, hidden (it is the back face), with the
## cue line after it: the chevron and "CueText", the words with the Confirm
## keycap (_fill_cue(): the cap alone fades, see KEY HINTS in the header).
func _add_advice(row: PanelContainer, texts: VBoxContainer, advice: Label) -> void:
	advice.visible = false
	texts.add_child(advice)
	var cue: HBoxContainer = HBoxContainer.new()
	cue.name = "Cue"
	cue.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	texts.add_child(cue)
	var chevron: Control = Control.new()
	chevron.name = "Chevron"
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chevron.draw.connect(_draw_chevron.bind(chevron, row))
	cue.add_child(chevron)
	var cue_text: RichTextLabel = Keycap.make_rich_label(_caption_base())
	cue_text.name = "CueText"
	cue_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cue.add_child(cue_text)
	row.set_meta(&"advice_label", advice)
	row.set_meta(&"advice_chevron", chevron)
	row.set_meta(&"advice_cue", cue_text)
	row.set_meta(&"advice_open", false)
	row.set_meta(&"face_open", false)


## The focusable cards of "What happened", in order (the mistakes, then
## the pattern you missed).
func card_rows() -> Array[PanelContainer]:
	return _mistake_rows.duplicate()


## True when `row` is a card with advice to show.
func card_has_advice(row: PanelContainer) -> bool:
	return row != null and is_instance_valid(row) and row.has_meta(&"advice_label")


## True when the advice of `row` is asked for: from the moment the card is
## opened, before it has turned (card_face_open() says which face shows).
func is_card_open(row: PanelContainer) -> bool:
	return card_has_advice(row) and bool(row.get_meta(&"advice_open", false))


## Opens the card `row` when it is closed, closes it when it is open.
func toggle_card(row: PanelContainer) -> void:
	TapGuard.answered()
	set_card_open(row, not is_card_open(row))


## Shows (`open`) or hides the advice of `row` by turning the card over (at
## once under reduced motion, outside the tree or on a hidden page); the
## other cards stay as they are. With `announce` the advice (or that it is
## hidden) is announced, now, not when the turn ends. Does nothing for a card
## without advice or one already asked to be in that state.
func set_card_open(row: PanelContainer, open: bool, announce: bool = true) -> void:
	if not card_has_advice(row) or is_card_open(row) == open:
		return
	row.set_meta(&"advice_open", open)
	row.accessibility_description = _card_description(row)
	var advice: Label = row.get_meta(&"advice_label")
	if Shell.is_reduced_motion() or not is_inside_tree() or not row.is_visible_in_tree():
		# No motion: the face changes at once.
		_end_flip(row)
	elif is_card_flipping(row):
		# Asked again while it turns: it turns back from where it is. The
		# scale is the same at t and 1 - t (flip_scale()), so nothing jumps,
		# and the face it must end on is checked again at the edge.
		row.set_meta(&"flip_t", 1.0 - float(row.get_meta(&"flip_t")))
		row.set_meta(&"flip_carry", 0.0)
	else:
		row.set_meta(&"flip_t", 0.0)
		row.set_meta(&"flip_carry", 0.0)
	if open:
		_reveal_row = row
		_reveal_frames = 2
	if announce:
		Shell.announce(str(advice.get_meta(META_PLAIN)) if open else I18n.t("What to try hidden."))


## True while the back face of `row` (its advice) is the one on screen. It
## follows is_card_open() half a flip later (at once without motion).
func card_face_open(row: PanelContainer) -> bool:
	return card_has_advice(row) and bool(row.get_meta(&"face_open", false))


## True while `row` is turning.
func is_card_flipping(row: PanelContainer) -> bool:
	return row != null and is_instance_valid(row) and row.has_meta(&"flip_t")


## Ends every flip now: each card shows the face that was asked for, at full
## size (a setting that turns motion off, a tab that closes, a test).
func finish_flips() -> void:
	for row: PanelContainer in _mistake_rows:
		if is_card_flipping(row):
			_end_flip(row)
	_end_settle()


## The vertical scale of a card `t` (0-1) of the way through a flip: 1, down
## to FLIP_EDGE_SCALE at the middle, back to exactly 1. Eased at both ends
## (the turn starts and stops gently) and the same at t and 1 - t.
static func flip_scale(t: float) -> float:
	var turn: float = smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))
	return maxf(FLIP_EDGE_SCALE, absf(cos(turn * PI)))


## Moves every turning card on by `delta` seconds. The face changes
## exactly edge-on, whatever the frame rate: the frame that would pass the
## middle of the turn is drawn at the middle (FLIP_EDGE_SCALE) with the new
## face, and the time it had left over goes into the next frame. A frame
## long enough to pass the whole turn ends it. The flip ends at exactly full
## size.
func _step_flips(delta: float) -> void:
	for row: PanelContainer in _mistake_rows:
		if not is_card_flipping(row):
			continue
		var t: float = float(row.get_meta(&"flip_t")) + float(row.get_meta(&"flip_carry", 0.0)) + maxf(delta, 0.0) / FLIP_SEC
		row.set_meta(&"flip_carry", 0.0)
		if t >= 1.0:
			_end_flip(row)
			continue
		if t >= 0.5 and card_face_open(row) != is_card_open(row):
			row.set_meta(&"flip_carry", t - 0.5)
			t = 0.5
			row.set_meta(&"flip_t", t)
			_turn_face_at_edge(row)
		row.set_meta(&"flip_t", t)
		_apply_flip(row)


## Ends the flip of `row` (also when none runs): the face that was asked
## for, at full size.
func _end_flip(row: PanelContainer) -> void:
	if row.has_meta(&"flip_t"):
		row.remove_meta(&"flip_t")
	if row.has_meta(&"flip_carry"):
		row.remove_meta(&"flip_carry")
	if card_face_open(row) != is_card_open(row):
		_show_face(row, is_card_open(row))
	_apply_flip(row)


## Changes the face of the edge-on `row`. A face that is shorter than the
## one before makes the page shorter; a page that is scrolled to its end
## would then jump by that much in one frame. So the page body keeps its
## height for now and lets it go over the second half of the turn
## (_step_settle()): the page glides, it never jumps.
func _turn_face_at_edge(row: PanelContainer) -> void:
	var body: Control = row.get_parent() as Control
	var before: float = body.size.y if body != null else 0.0
	_show_face(row, is_card_open(row))
	if body == null:
		return
	_end_settle()
	var after: float = body.get_combined_minimum_size().y
	if after < before - 0.5:
		_settle_body = body
		_settle_from = before
		_settle_to = after
		_settle_t = 0.0
		body.custom_minimum_size.y = before


## Lets the held page body (_turn_face_at_edge()) come down to its own
## height, eased, over UiStyle.MOTION_FAST.
func _step_settle(delta: float) -> void:
	if _settle_body == null:
		return
	if not is_instance_valid(_settle_body):
		_settle_body = null
		return
	_settle_t += maxf(delta, 0.0) / UiStyle.MOTION_FAST
	if _settle_t >= 1.0:
		_end_settle()
		return
	_settle_body.custom_minimum_size.y = roundf(lerpf(_settle_from, _settle_to, smoothstep(0.0, 1.0, _settle_t)))


## Gives the held page body its own height back now.
func _end_settle() -> void:
	if _settle_body != null and is_instance_valid(_settle_body):
		_settle_body.custom_minimum_size.y = 0.0
	_settle_body = null


## Puts the front (`open` false) or the back face of `row` on screen.
func _show_face(row: PanelContainer, open: bool) -> void:
	row.set_meta(&"face_open", open)
	_refresh_card(row)


## Gives `row` the scale of its flip (1 when it is not turning), around its
## middle. Called on every step, when the card's size changes and after its
## container sorted it (Container.fit_child_in_rect() sets the scale to 1).
func _apply_flip(row: PanelContainer) -> void:
	if not is_instance_valid(row):
		return
	row.pivot_offset = row.size * 0.5
	var wanted: Vector2 = Vector2.ONE
	if row.has_meta(&"flip_t"):
		wanted = Vector2(1.0, flip_scale(float(row.get_meta(&"flip_t"))))
	if row.scale != wanted:
		row.scale = wanted


## _apply_flip() for every turning card (the containers' sort_children).
func _apply_flips() -> void:
	for row: PanelContainer in _mistake_rows:
		if is_card_flipping(row):
			_apply_flip(row)


## Brings the look, the face, the cue and the accessible description of
## `row` in line with its state, the font scale and the contrast mode.
func _refresh_card(row: PanelContainer) -> void:
	row.custom_minimum_size = Vector2(0.0, UiStyle.SIZE_TARGET)
	_style_row(row)
	var back: bool = card_face_open(row)
	if row.has_meta(&"front_line"):
		(row.get_meta(&"front_line") as Control).visible = not back
	if row.has_meta(&"cost_stars"):
		(row.get_meta(&"cost_stars") as CostStars).refresh(Shell.font_scale(), UiStyle.high_contrast())
	if not card_has_advice(row):
		row.accessibility_description = ""
		return
	var advice: Label = row.get_meta(&"advice_label")
	advice.visible = back
	var chevron: Control = row.get_meta(&"advice_chevron")
	var side: float = roundf(CHEVRON_SIDE * Shell.font_scale())
	chevron.custom_minimum_size = Vector2(side, side)
	chevron.queue_redraw()
	_fill_cue(row)
	row.accessibility_description = _card_description(row)


## The cue line of `row`: the words of the face that shows, then the Confirm
## keycap, drawn as strongly as the key hints show (KEY HINTS). The cap keeps
## its place when it has faded, so the line never changes size.
func _fill_cue(row: PanelContainer) -> void:
	var cue_text: RichTextLabel = row.get_meta(&"advice_cue")
	Keycap.fill_rich_text(cue_text, I18n.t("%s {key:%s}") % [I18n.t(CUE_HIDE) if card_face_open(row) else I18n.t(CUE_SHOW), KeyBindings.ACCEPT],
			_caption_base(), UiStyle.color(&"text.secondary"), Color(1.0, 1.0, 1.0, _key_hints))


## The panel of `row`: the front or the back face (UiStyle.panel_box "row" /
## "row_back": another shape, not another colour), blended towards its
## focused look by as much as the key hints show (KEY HINTS); under the
## pointer it is raised, with no ring. Every one of these boxes has the same
## padding, so a card never changes size with it.
func _style_row(row: PanelContainer) -> void:
	var back: bool = card_face_open(row)
	var box: ChamferStyleBox = UiStyle.panel_box(&"row_back" if back else &"row")
	var active: ChamferStyleBox = UiStyle.panel_box(&"row_back_active" if back else &"row_active")
	var ring: float = _key_hints if bool(row.get_meta(&"row_focused", false)) else 0.0
	var raised: float = 1.0 if bool(row.get_meta(&"row_hovered", false)) else ring
	box.bg_color = box.bg_color.lerp(active.bg_color, raised)
	if ring > 0.0:
		box.border_color = box.border_color.lerp(active.border_color, ring)
		box.border_width = roundi(lerpf(float(box.border_width), float(active.border_width), ring))
	if _sideways:
		box.set_content_margin(SIDE_TOP, SIDEWAYS_CARD_PAD_V)
		box.set_content_margin(SIDE_BOTTOM, SIDEWAYS_CARD_PAD_V)
	row.add_theme_stylebox_override(&"panel", box)


## "Closed. Press Enter or Space to show what to try." / "Open. Send one
## less. Press Enter or Space to hide it." ("" for a card without advice).
func _card_description(row: PanelContainer) -> String:
	if not card_has_advice(row):
		return ""
	var keys: String = KeyBindings.keys_text(KeyBindings.ACCEPT)
	if not is_card_open(row):
		if keys.is_empty():
			return I18n.t("Closed. Open it to show what to try.")
		return I18n.t("Closed. Press %s to show what to try.") % keys
	# The advice is written with signs ("a Kin [+]"); it is heard in words.
	var advice: Label = row.get_meta(&"advice_label")
	var advice_spoken: String = Names.spoken_text(str(advice.get_meta(META_PLAIN)))
	if keys.is_empty():
		return I18n.t("Open. %s") % advice_spoken
	return I18n.t("Open. %s Press %s to hide it.") % [advice_spoken, keys]


## What a screen reader hears for `row`: its name, then its description.
func card_spoken(row: PanelContainer) -> String:
	var text: String = str(row.accessibility_name)
	var more: String = str(row.accessibility_description)
	return text if more.is_empty() else "%s %s" % [text, more]


## Confirm on the focused card, or a click / tap on it, opens or closes it.
func _on_row_input(event: InputEvent, row: PanelContainer) -> void:
	if not card_has_advice(row):
		return
	if event.is_action_pressed(&"ui_accept"):
		row.accept_event()
		toggle_card(row)
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		# A touch that stops a gliding page opens nothing.
		_press_row = null if FingerScroll.gliding(_open_page()) else row
		_press_at = click.global_position
	elif _press_row == row:
		_press_row = null
		if click.global_position.distance_to(_press_at) <= maxf(TAP_SLOP, FingerScroll.tap_reach(_open_page())):
			toggle_card(row)
		elif row.has_focus():
			# A drag, not a tap: the focus announcement gave only the name
			# (it expected a toggle), so say the card's state now.
			Shell.announce(str(row.accessibility_description))


## Scrolls the open page to the card that was just opened. A card that fits
## the page is brought fully into view. A taller one gets its top at the top
## of the page (ensure_control_visible() would align its bottom and push its
## title and the start of the advice out of view).
func _reveal_card() -> void:
	var row: PanelContainer = _reveal_row
	_reveal_row = null
	var scroll: ScrollContainer = _open_page()
	if row == null or not is_instance_valid(row) or scroll == null or not scroll.is_ancestor_of(row) or not is_card_open(row):
		return
	if row.size.y <= scroll.size.y:
		scroll.ensure_control_visible(row)
		return
	var top: float = row.get_global_rect().position.y - scroll.get_global_rect().position.y
	if absf(top) >= 1.0:
		scroll.scroll_vertical += roundi(top)


## The cue's chevron: pointing right on the front face (left, right to
## left), down on the back.
func _draw_chevron(chevron: Control, row: PanelContainer) -> void:
	var side: float = minf(chevron.size.x, chevron.size.y)
	var centre: Vector2 = chevron.size * 0.5
	var reach: float = side * 0.34
	var points: PackedVector2Array = PackedVector2Array()
	if card_face_open(row):
		points = PackedVector2Array([centre + Vector2(-reach, -reach * 0.5), centre + Vector2(0.0, reach * 0.5), centre + Vector2(reach, -reach * 0.5)])
	else:
		var way: float = -1.0 if chevron.is_layout_rtl() else 1.0
		points = PackedVector2Array([centre + Vector2(-reach * 0.5 * way, -reach), centre + Vector2(reach * 0.5 * way, 0.0), centre + Vector2(-reach * 0.5 * way, reach)])
	chevron.draw_polyline(points, UiStyle.color(&"text.secondary"), maxf(2.0, side / 6.0), true)


## One note as it is heard, without its advice: what happened, where, and
## what it cost.
static func mistake_title(mistake: Dictionary) -> String:
	var heard: PackedStringArray = PackedStringArray([str(mistake.get("what", mistake.get("title", "")))])
	var cost: String = str(mistake.get("cost_text", ""))
	if not cost.is_empty():
		heard.append(cost)
	return " ".join(heard)


func _icon_side() -> float:
	return roundf(26.0 * Shell.font_scale())


func _on_row_focus(row: PanelContainer) -> void:
	row.set_meta(&"row_focused", true)
	_style_row(row)
	Shell.notify_focus()
	if Shell._silent_focus:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and card_has_advice(row):
		# This click also toggles the card: its state is announced by the
		# toggle, so "Closed. Press ..." here would be stale.
		Shell.announce(str(row.accessibility_name))
	else:
		Shell.announce(card_spoken(row))


func _on_row_blur(row: PanelContainer) -> void:
	row.set_meta(&"row_focused", false)
	_style_row(row)


## The pointer came over `row` or left it: raised or not. Never on a touch
## phone, where a finger that has gone would leave the card raised.
func _on_row_pointer(row: PanelContainer, over: bool) -> void:
	row.set_meta(&"row_hovered", over and Keycap.hints_shown())
	_style_row(row)


# ----------------------------------------------------------------------------
# Key hints that dissolve while the pointer is used (KEY HINTS in the header)
# ----------------------------------------------------------------------------

## &"keyboard" or &"pointer" (InputMode.KEYBOARD / POINTER).
func input_mode() -> StringName:
	return _input_mode.mode


## How strongly the keyboard-only decoration shows, 0-1.
func key_hints_alpha() -> float:
	return _key_hints


## 1 in keyboard mode where key hints are shown at all, else 0 (a touch
## phone with no key pressed yet: KeyHints, spec 15.23).
func _key_hints_target() -> float:
	return 1.0 if _input_mode.is_keyboard() and Keycap.hints_shown() else 0.0


func _on_input_mode_changed() -> void:
	# The keyboard brings the hints back at once; so does reduced motion in
	# either direction. Otherwise step() fades them out.
	if _input_mode.is_keyboard() or Shell.is_reduced_motion():
		_key_hints = _key_hints_target()
		_apply_key_hints()


## The first key on a touch phone (KeyHints.changed): the Ctrl+Tab hint and
## the cue keycaps come back at once.
func _on_key_hints_changed() -> void:
	_key_hints = _key_hints_target()
	_restyle()
	_apply_key_hints()


func _step_key_hints(delta: float) -> void:
	var target: float = _key_hints_target()
	if is_equal_approx(_key_hints, target):
		return
	if target > 0.0 or Shell.is_reduced_motion():
		_key_hints = target
	else:
		_key_hints = move_toward(_key_hints, target, maxf(delta, 0.0) / UiStyle.MOTION_FAST)
	_apply_key_hints()


## Gives every tab and button of this screen a focus box of its own, so its
## ring can fade without touching the Theme. After the tabs were styled.
func _install_focus_boxes() -> void:
	_focus_boxes.clear()
	var buttons: Array[Button] = []
	buttons.append_array(_tabs)
	buttons.append(_primary_button)
	buttons.append_array(_side_buttons)
	for button: Button in buttons:
		if button == null or not is_instance_valid(button):
			continue
		var box: ChamferStyleBox = UiStyle.button_box(&"tab" if _tabs.has(button) else &"button", &"focus")
		_focus_boxes[button] = [box, box.border_color, box.gap_color]
		button.add_theme_stylebox_override(&"focus", box)


## Shows the keyboard-only decoration at the strength of _key_hints: the
## Confirm keycap of every cue, the Ctrl+Tab hint, the focus rings of the
## tabs and buttons, the focused look of a card. Only alpha and colours
## change (and a card's edge inside its own rectangle): nothing moves, and
## the focus owner and every accessible text stay as they are.
func _apply_key_hints() -> void:
	if _tab_hint != null:
		_tab_hint.modulate.a = _key_hints
	for row: PanelContainer in _mistake_rows:
		if not is_instance_valid(row):
			continue
		if card_has_advice(row):
			_fill_cue(row)
		if bool(row.get_meta(&"row_focused", false)):
			_style_row(row)
	for button: Variant in _focus_boxes:
		var entry: Array = _focus_boxes[button]
		var box: ChamferStyleBox = entry[0]
		var ring: Color = entry[1]
		var gap: Color = entry[2]
		box.border_color = Color(ring, ring.a * _key_hints)
		box.gap_color = Color(gap, gap.a * _key_hints)


func _has_mistakes() -> bool:
	var mistakes: Array = analysis.get("mistakes", [])
	return not mistakes.is_empty()


# ----------------------------------------------------------------------------
# A pattern to try (spec 15.17)
# ----------------------------------------------------------------------------

## True when the result is short of 3 stars and the analysis names a pattern.
func _has_pattern() -> bool:
	if stars >= 3:
		return false
	var pattern: Variant = analysis.get("pattern", {})
	if not (pattern is Dictionary):
		return false
	var found: Dictionary = pattern
	return not found.is_empty() and not str(found.get("name", "")).is_empty()


## The operators of the pattern, in order (OpType values that exist).
func _pattern_sequence() -> Array[int]:
	var sequence: Array[int] = []
	var pattern: Dictionary = analysis.get("pattern", {})
	var given: Variant = pattern.get("sequence", [])
	if given is Array or given is PackedInt32Array:
		for value: Variant in given:
			if (value is int or value is float) and int(value) >= 0 and int(value) < GameTypes.OP_TYPE_COUNT:
				sequence.append(int(value))
	return sequence


## One focusable card: pictograms | "A pattern to try" / name / points /
## change / cue. The change is its advice: shown only while the card is open
## (see CARDS in the header). Joins the mistake cards for Up/Down.
func _build_pattern(body: VBoxContainer) -> void:
	var pattern: Dictionary = analysis.get("pattern", {})
	var row: PanelContainer = CardPanel.new()
	row.name = "MissedPattern"
	row.theme_type_variation = UiStyle.PANEL_ROW
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(row)
	# Strip beside the text; above it at large font scales and upright (_restyle()).
	var line: BoxContainer = BoxContainer.new()
	line.add_theme_constant_override(&"separation", UiStyle.SPACE_4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	_pattern_line = line
	var sequence: Array[int] = _pattern_sequence()
	if not sequence.is_empty():
		_pattern_strip = Control.new()
		_pattern_strip.name = "PatternStrip"
		_pattern_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pattern_strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_pattern_strip.set_meta(&"sequence", sequence)
		_pattern_strip.draw.connect(_draw_pattern_strip)
		_pattern_strip.resized.connect(_size_pattern_strip)
		_size_pattern_strip()
		line.add_child(_pattern_strip)
	else:
		# A pattern without operators (perfect turn, denser particles, the end
		# bonuses): the pattern pictogram stands in for the strip.
		var icon: MistakePictogram = MistakePictogram.create(PATTERN_ICON, _icon_side(), UiStyle.color(&"accent"))
		icon.set_meta(&"mistake_token", &"accent")
		icon.name = "PatternIcon"
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(icon)
		_pictograms.append(icon)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(texts)
	var title: Label = _wrapped(I18n.t("A pattern to try"), UiStyle.LABEL_CAPTION)
	title.name = "PatternTitle"
	title.uppercase = true
	texts.add_child(title)
	var name_label: Label = _wrapped(str(pattern.get("name", "")), UiStyle.HEADER_SMALL)
	name_label.name = "PatternName"
	texts.add_child(name_label)
	var points_text: String = str(pattern.get("points_text", ""))
	if not points_text.is_empty():
		var points: Label = _wrapped(points_text.substr(0, 1).to_upper() + points_text.substr(1), UiStyle.LABEL_ACCENT)
		points.name = "PatternPoints"
		texts.add_child(points)
	var change: String = str(pattern.get("change", ""))
	if not change.is_empty():
		var change_label: Label = _wrapped(change, UiStyle.LABEL_MUTED)
		change_label.name = "PatternChange"
		_add_advice(row, texts, change_label)
	for child: Node in texts.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.accessibility_name = _pattern_title()
	_wire_row(row)


## The block's title for screen readers: its name and points, without the
## kind of change (the advice, heard when the card is opened).
func _pattern_title() -> String:
	var pattern: Dictionary = analysis.get("pattern", {})
	var text: String = _pattern_spoken()
	var change: String = str(pattern.get("change", ""))
	if not change.is_empty() and text.ends_with(change):
		text = text.trim_suffix(change).strip_edges()
	return text


## The whole block (title and change) as one sentence for screen readers.
func _pattern_spoken() -> String:
	var pattern: Dictionary = analysis.get("pattern", {})
	var text: String = str(pattern.get("text", ""))
	if text.is_empty():
		text = I18n.t("A pattern to try: %s.") % str(pattern.get("name", ""))
	return text


func _pattern_side() -> float:
	return roundf(40.0 * Shell.font_scale())


## The strip's width in tiles: each tile 1, each chevron gap between two 0.5.
func _strip_span(count: int) -> float:
	return float(count) + 0.5 * float(maxi(0, count - 1))


## The tile side the strip draws at. Beside the text it is _pattern_side().
## Above the text (large font scales, upright) the strip fills the card's width and
## its tiles shrink to fit that width (never above _pattern_side(), never
## below PATTERN_MIN_SIDE), so a long pattern at font 2.0 on a narrow phone
## stays on screen instead of widening the page.
func _strip_side() -> float:
	var side: float = _pattern_side()
	if _pattern_strip == null or not is_instance_valid(_pattern_strip):
		return side
	if _pattern_line == null or not _pattern_line.vertical:
		return side
	var sequence: Array[int] = _pattern_strip.get_meta(&"sequence", [] as Array[int])
	var span: float = _strip_span(sequence.size())
	if span <= 0.0 or _pattern_strip.size.x <= 0.0:
		return side
	return floorf(clampf(_pattern_strip.size.x / span, minf(side, PATTERN_MIN_SIDE), side))


func _size_pattern_strip() -> void:
	if _pattern_strip == null or not is_instance_valid(_pattern_strip):
		return
	var sequence: Array[int] = _pattern_strip.get_meta(&"sequence", [] as Array[int])
	var span: float = _strip_span(sequence.size())
	var natural: float = _pattern_side()
	var minimum: Vector2 = Vector2(natural * span, natural)
	if _pattern_line != null and _pattern_line.vertical:
		# Above the text: ask only for the smallest tiles; the line gives the
		# strip its whole width and _strip_side() fits the tiles to it.
		var side: float = _strip_side()
		minimum = Vector2(minf(natural, PATTERN_MIN_SIDE) * span, side)
	if _pattern_strip.custom_minimum_size != minimum:
		_pattern_strip.custom_minimum_size = minimum
	_pattern_strip.queue_redraw()


## Operator tiles without arrows (the pattern never names a direction),
## joined by chevrons that read left to right.
func _draw_pattern_strip() -> void:
	var sequence: Array[int] = _pattern_strip.get_meta(&"sequence", [] as Array[int])
	var side: float = _strip_side()
	var gap: float = side * 0.5
	var ink: Color = UiStyle.color(&"text.secondary")
	for i: int in sequence.size():
		var x: float = float(i) * (side + gap)
		OperatorView.draw_operator(_pattern_strip, Rect2(x, 0.0, side, side), sequence[i], Vector2i.ZERO)
		if i + 1 < sequence.size():
			var mid: Vector2 = Vector2(x + side + gap * 0.5, side * 0.5)
			var arm: float = gap * 0.28
			_pattern_strip.draw_polyline(PackedVector2Array([
				mid + Vector2(-arm, -arm * 1.3), mid + Vector2(arm, 0.0), mid + Vector2(-arm, arm * 1.3)]), ink, maxf(2.0, side * 0.07))


## A copy of `value` that is safe to read: {} unless it is a Dictionary, and
## only the Dictionary entries of "mistakes" and "markers" are kept.
static func clean_analysis(value: Variant) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var given: Dictionary = value
	var clean: Dictionary = given.duplicate(true)
	for key: String in ["mistakes", "markers"]:
		var kept: Array = []
		var entries: Variant = given.get(key, [])
		if entries is Array:
			for entry: Variant in entries:
				if entry is Dictionary:
					kept.append(entry)
		clean[key] = kept
	return clean


## The par line of a score level (spec 15.38): "You used 3 pieces; the best
## is 2." Skipped without the "par" param.
func _build_par(body: VBoxContainer) -> void:
	if par.is_empty():
		return
	var text: String = ParCount.result_text(int(par["used"]), int(par["best"]))
	if text.is_empty():
		return
	var line: Label = _wrapped(text, UiStyle.LABEL_BODY)
	line.name = "Par"
	body.add_child(line)


## Where the score came from (ScoreParts): one row per part, its points in a
## column of their own, and last the score they add up to. Skipped without an
## attempt record and on a score of 0.
func _build_points(body: VBoxContainer) -> void:
	var rows: Array[PackedStringArray] = ScoreParts.rows(attempt_record)
	if rows.is_empty():
		return
	body.add_child(_section_title(I18n.t("Your points"), "PointsTitle"))
	var grid: GridContainer = _value_grid("Points")
	body.add_child(grid)
	for index: int in rows.size():
		var points: Label = _add_value_row(grid, rows[index], index == rows.size() - 1)
		points.size_flags_horizontal = Control.SIZE_FILL
		# Units under units: a label swaps left and right in a mirrored
		# layout, numbers do not.
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if I18n.is_rtl() else HORIZONTAL_ALIGNMENT_RIGHT


## The other numbers of the try (breakdown_rows()), as two columns (labels,
## mono values). Skipped when there is nothing to tell.
func _build_breakdown(body: VBoxContainer) -> void:
	var rows: Array[PackedStringArray] = breakdown_rows(summary, rewinds_used)
	if rows.is_empty():
		return
	body.add_child(_section_title(I18n.t("This try"), "BreakdownTitle"))
	var grid: GridContainer = _value_grid("Breakdown")
	body.add_child(grid)
	var heard: Array[PackedStringArray] = breakdown_rows(summary, rewinds_used, true)
	for index: int in rows.size():
		_add_value_row(grid, rows[index], false)
		(grid.get_child(2 * index) as Label).accessibility_name = heard[index][0]


## Planning + replay time per wave and the total (spec 15.14), laid out like
## the breakdown: each row a sum on one line, the heading says what is added
## (a phone broke "0:12 planning + 0:04 replay = 0:16" in two on every wave).
## A screen reader hears the words. Skipped without timing.
func _build_timing(body: VBoxContainer) -> void:
	var rows: Array[PackedStringArray] = WaveClock.result_rows(timing)
	if rows.is_empty():
		return
	body.add_child(_section_title(I18n.t("Time: planning + pulse"), "WaveTimesTitle"))
	var grid: GridContainer = _value_grid(TIME_GRID)
	body.add_child(grid)
	for index: int in rows.size():
		var last: bool = index == rows.size() - 1
		# The heading says that these are times.
		var row: PackedStringArray = PackedStringArray([I18n.t("Total") if last else rows[index][0].replace(" ", NO_BREAK_SPACE), time_sum(timing, index)])
		_add_value_row(grid, row, last).accessibility_name = rows[index][1]
		(grid.get_child(2 * index) as Label).accessibility_name = rows[index][0]


## The sum of the wave record `index` of `p_timing` (WaveClock.clean_summary()),
## past the last one of the whole try: "0:12 + 0:04 = 0:16", " (auto-pulse)"
## when the countdown fired the wave. Every number is one of
## WaveClock.shown_times(): a wave's time is the sum of the two written before
## it, the total's planning and replay are the sums of the rows above it, and
## the total itself is the real time of the try in whole seconds (each time
## rounded down by itself gave "0:17 + 0:01 = 0:19"). Left to right in every
## language. A sum holds together (no-break spaces) unless `whole` is false.
static func time_sum(p_timing: Dictionary, index: int, whole: bool = true) -> String:
	var shown: Dictionary = WaveClock.shown_times(p_timing)
	var waves: Array = shown["waves"]
	var plan: int = int(shown["plan"])
	var replay: int = int(shown["replay"])
	var auto: bool = false
	if index >= 0 and index < waves.size():
		var record: Dictionary = waves[index]
		plan = int(record["plan"])
		replay = int(record["replay"])
		auto = bool(record["auto"])
	var sum: String = "%s + %s = %s" % [WaveClock.clock_text(float(plan)), WaveClock.clock_text(float(replay)), WaveClock.clock_text(float(plan + replay))]
	sum = LTR_ISOLATE + (sum.replace(" ", NO_BREAK_SPACE) if whole else sum) + POP_ISOLATE
	return I18n.t("%s (auto-pulse)") % sum if auto else sum


## The sums of the table of times hold together while the widest of them fits
## `room`, the width of the table; at a large font scale on a phone they break
## between two of their numbers.
func _join_sums(grid: GridContainer, room: float) -> void:
	var whole: bool = true
	for i: int in range(1, grid.get_child_count(), 2):
		@warning_ignore("integer_division")
		whole = whole and _longest_word(grid.get_child(i) as Label, time_sum(timing, i / 2)) <= room
	for i: int in range(1, grid.get_child_count(), 2):
		@warning_ignore("integer_division")
		(grid.get_child(i) as Label).text = time_sum(timing, i / 2, whole)


func _value_grid(node_name: String) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.name = node_name
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", int(VALUE_GRID_GAP))
	grid.add_theme_constant_override(&"v_separation", UiStyle.SPACE_1)
	grid.resized.connect(_fit_value_grid.bind(grid))
	return grid


## Fits every [label, value] grid of the pages to the width they have now.
func _fit_value_grids() -> void:
	for grid: Node in find_children("*", "GridContainer", true, false):
		_fit_value_grid(grid as GridContainer)


## Keeps a [label, value] grid inside its width without breaking a word: the
## labels stay on one line while every row fits; else the gap between the
## columns gives way first (VALUE_GRID_GAP_SMALL), then the labels wrap (as
## wide as the values leave them, never narrower than their longest word),
## and last each value goes under its label. Where every row of the page's
## grids fits, they share one label column (_shared_key_width()). A value is
## never narrower than its longest word, so "370", "5 of 5" or a sum of times never break inside.
func _fit_value_grid(grid: GridContainer) -> void:
	if not is_instance_valid(grid) or grid.size.x <= 0.0:
		return
	var labels: Array[Node] = grid.get_children()
	# The page's width comes from the window, not from a grid that is still as
	# wide as its unwrapped rows.
	var room: float = minf(grid.size.x, _page_width())
	if str(grid.name) == TIME_GRID:
		_join_sums(grid, room)
	var key_full: float = 0.0
	var key_word: float = 0.0
	var value_full: float = 0.0
	var value_word: float = 0.0
	for i: int in range(0, labels.size() - 1, 2):
		var key_label: Label = labels[i] as Label
		var value_label: Label = labels[i + 1] as Label
		key_full = maxf(key_full, _text_width(key_label, HeldText.whole(key_label)))
		key_word = maxf(key_word, _longest_word(key_label))
		value_full = maxf(value_full, _text_width(value_label, HeldText.whole(value_label)))
		value_label.custom_minimum_size.x = ceilf(_longest_word(value_label))
		value_word = maxf(value_word, value_label.custom_minimum_size.x)
	var sep: float = VALUE_GRID_GAP if key_full + VALUE_GRID_GAP + value_word <= room else VALUE_GRID_GAP_SMALL
	grid.add_theme_constant_override(&"h_separation", int(sep))
	var wrap_keys: bool = key_full + sep + value_full > room + 0.5
	# Where the values wrap anyway, a short label ("Wave 1") stays whole, as
	# far as the longest word of a value leaves it the room.
	var key_most: float = clampf(room - sep - value_word, key_word, key_full)
	var key_width: float = clampf(maxf(room - sep - value_full, room * VALUE_GRID_KEY_SHARE), key_word, key_most)
	# When even a wrapped label and its value's longest word do not fit side by
	# side, each value goes under its label.
	var stacked: bool = key_word + sep + value_word > room + 0.5
	grid.columns = 1 if stacked else 2
	if stacked:
		key_width = room
	var key_least: float = ceilf(minf(key_width, room)) if wrap_keys else _shared_key_width(grid, room)
	for i: int in range(0, labels.size() - 1, 2):
		var key_label: Label = labels[i] as Label
		key_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_keys else TextServer.AUTOWRAP_OFF
		key_label.custom_minimum_size.x = key_least
		HeldText.hold(key_label)


## The label column that `grid` shares with the other [label, value] grids of
## its page, so that the values of all of them begin at one place: the widest
## label of them all; 0 (each grid its own) where a row of any of them would
## not stand on one line of `room` with it.
func _shared_key_width(grid: GridContainer, room: float) -> float:
	var keys: float = 0.0
	var values: float = 0.0
	for other: Node in grid.get_parent().get_children():
		if not other is GridContainer:
			continue
		for i: int in other.get_child_count():
			var label: Label = other.get_child(i) as Label
			var width: float = _text_width(label, HeldText.whole(label))
			if i % 2 == 0:
				keys = maxf(keys, width)
			else:
				values = maxf(values, width)
	return ceilf(keys) if ceilf(keys) + VALUE_GRID_GAP + values <= room else 0.0


## The width the window leaves the tabs and their page: on a phone
## _portrait_inner; else what the outcome column, the trace and the gaps
## between them leave of the panel.
func _tab_area_width() -> float:
	if _portrait:
		return _portrait_inner if _portrait_inner > 0.0 else INF
	var trace: Control = _columns.get_node_or_null("Trace") as Control
	var beside: float = _outcome_scroll.get_combined_minimum_size().x + (trace.get_combined_minimum_size().x if trace != null else 0.0)
	return _inner_width() - beside - 2.0 * float(_columns.get_theme_constant(&"separation"))


## The width of a tab page's body: the tab area's (_tab_area_width()) less the
## page's inset box, its Pad (_make_page_body()) and the scroll bar.
func _page_width() -> float:
	var width: float = _tab_area_width() - float(UiStyle.SPACE_2 + UiStyle.SPACE_4)
	var holder: Control = _tab_bar.get_parent().get_node_or_null("TabPanel") as Control if _tab_bar != null else null
	if holder != null:
		var box: StyleBox = holder.get_theme_stylebox(&"panel")
		if box != null:
			width -= box.get_minimum_size().x
	var page: ScrollContainer = _open_page()
	if page != null:
		# The scroll bar's width counts while the page scrolls.
		width -= page.get_v_scroll_bar().get_combined_minimum_size().x
	return width


## The width of `text` in `label`'s font.
static func _text_width(label: Label, text: String) -> float:
	var font: Font = label.get_theme_font(&"font")
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label.get_theme_font_size(&"font_size")).x


## The width of the widest word of `text` (label's own unless given) in
## `label`'s font; held words, "0 of 3", count as one (HeldText).
static func _longest_word(label: Label, text: String = "") -> float:
	var widest: float = 0.0
	for word: String in HeldText.words(HeldText.whole(label) if text.is_empty() else text):
		widest = maxf(widest, _text_width(label, word))
	return widest


## Shrinks the heading's type until its longest word fits the outcome column
## (a narrow compact column at a large font scale), so "Overlord" never
## breaks inside the word; never below MIN_TEXT_PX.
func _fit_heading() -> void:
	if _heading == null:
		return
	_heading.remove_theme_font_size_override(&"font_size")
	var width: float = _portrait_inner if _portrait and not _sideways else _outcome_box.custom_minimum_size.x
	if width <= 0.0 or _heading.text.is_empty():
		return
	var px: int = _heading.get_theme_font_size(&"font_size")
	var squeezed: int = _squeezed_px(px)
	if _rescued(RESCUE_HEADING):
		# THREE LINES: one type step down.
		squeezed = _squeezed_px(mini(px, UiStyle.type_px(&"heading")))
	var widest: float = _longest_word(_heading) * float(squeezed) / float(px)
	if widest > width:
		squeezed = maxi(UiStyle.MIN_TEXT_PX, floori(float(squeezed) * width / widest * 0.98))
	if (_sideways or not _portrait) and not _alone:
		# On one line of its column, down to the label step, before it wraps.
		var one: int = _one_line_px(_heading, _heading.text, squeezed, width)
		if one >= _squeezed_px(UiStyle.type_px(&"label")):
			squeezed = one
	if squeezed != px:
		_heading.add_theme_font_size_override(&"font_size", squeezed)


## [label, value]: the label muted (plain text on the total row), the value
## in the mono face, wrapping when it is long. Returns the value's label.
func _add_value_row(grid: GridContainer, row: PackedStringArray, strong: bool) -> Label:
	var key_label: Label = _label(row[0], UiStyle.LABEL_BODY if strong else UiStyle.LABEL_MUTED)
	key_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	HeldText.watch(key_label)
	grid.add_child(key_label)
	var value_label: Label = _wrapped(row[1], UiStyle.LABEL_NUMERIC)
	grid.add_child(value_label)
	return value_label


## [label, value] pairs about a try that its points do not tell, and nothing
## that teaches nothing: the waves played when it ended early, the particles
## lost when there were any, what each Observer got when the level was not
## won, the chaos at the end on a level with a gauge, and "Rewinds used" when
## `p_rewinds_used` is above 0 (spec 15.19; shown with or without a summary).
## Each of several Observers is "Observer" beside its number, and has its tag
## where the numbers do not tell them apart and in what is `heard`.
static func breakdown_rows(p_summary: Dictionary, p_rewinds_used: int = 0, heard: bool = false) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	var waves: int = int(_number(p_summary, "turns_total", 0.0))
	var played: int = int(_number(p_summary, "turns_played", 0.0))
	if played < waves:
		rows.append(PackedStringArray([I18n.t("Waves played"), I18n.t("%d of %d") % [played, waves]]))
	var lost: int = int(_number(p_summary, "lost_total", 0.0))
	if lost > 0:
		rows.append(PackedStringArray([I18n.t("Particles lost"), str(lost)]))
	var zones: Variant = p_summary.get("zones", [])
	if zones is Array and not bool(p_summary.get("won", true)):
		var tagged: bool = (zones as Array).size() > 1 and (heard or _zones_need_tags(zones))
		for entry: Variant in (zones as Array):
			if entry is Dictionary:
				var zone: Dictionary = entry
				var index: int = int(_number(zone, "zone_index", 0.0)) if tagged else -1
				rows.append(PackedStringArray([AttemptAnalysis.observer_text(index),
						I18n.t("%d of %d") % [int(_number(zone, "delivered", 0.0)), _zone_need(zone)]]))
	if p_summary.has("chaos") and bool(p_summary.get("entropy_enabled", false)):
		rows.append(PackedStringArray([I18n.t("Chaos at the end"), _percent(_number(p_summary, "chaos", 0.0))]))
	if p_rewinds_used > 0:
		rows.append(PackedStringArray([I18n.t("Rewinds used"), str(p_rewinds_used)]))
	return rows


## The buttons: the main action (Next level on a win when the next level is
## unlocked, Retry otherwise) is larger, primary-styled and exactly centred
## on its own row; the others sit symmetrically beside it or below it (see
## choose_button_layout() and _arrange_buttons()).
func _build_buttons(layout: VBoxContainer) -> void:
	_buttons_box = BoxContainer.new()
	_buttons_box.vertical = not _sideways
	_buttons_box.name = "Buttons"
	_buttons_box.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	layout.add_child(_buttons_box)
	_primary_row = HBoxContainer.new()
	_primary_row.name = "PrimaryRow"
	_primary_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_primary_row.add_theme_constant_override(&"separation", BUTTON_GAP)
	_buttons_box.add_child(_primary_row)
	if _portrait:
		# Upright: the main button alone at the full width, the others on
		# lines of two below it (_arrange_portrait()).
		_buttons_box.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
		_lines_box = VBoxContainer.new()
		_lines_box.name = "MoreButtons"
		_lines_box.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
		# The arrows pick the nearest button of a line by its place, so the
		# links are made again once the lines are laid out.
		_lines_box.sort_children.connect(_link_focus, CONNECT_DEFERRED)
		if _sideways:
			# One footer line (SIDEWAYS): the main button and the line of
			# the others share the width, every button as wide as the next.
			_buttons_box.add_theme_constant_override(&"separation", BUTTON_GAP)
			_primary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_lines_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		# Two equal side slots keep the main button in the middle whatever
		# sits beside it.
		_left_slot = HBoxContainer.new()
		_left_slot.name = "LeftSlot"
		_left_slot.alignment = BoxContainer.ALIGNMENT_END
		_left_slot.add_theme_constant_override(&"separation", BUTTON_GAP)
		_primary_row.add_child(_left_slot)
		# A flow row below: at large font sizes the buttons wrap instead of
		# overflowing.
		_more_row = HFlowContainer.new()
		_more_row.name = "MoreButtons"
		_more_row.alignment = FlowContainer.ALIGNMENT_CENTER
		_more_row.add_theme_constant_override(&"h_separation", BUTTON_GAP)
		_more_row.add_theme_constant_override(&"v_separation", UiStyle.SPACE_2)

	var next_first: bool = is_win() and _next_level > 0
	if next_first:
		_next_button = _make_button(I18n.t("Next level"), true, I18n.t("Starts level %d, %s.") % [_next_level, _name_of(_next_level)])
		_next_button.name = "NextButton"
		_next_button.pressed.connect(_on_next)

	_retry_button = _make_button(I18n.t("Retry"), not next_first, I18n.t("Plays level %d again.") % level_number)
	_retry_button.name = "RetryButton"
	_retry_button.pressed.connect(_on_retry)

	var markers: Array = analysis.get("markers", [])
	if not markers.is_empty() and not bool(analysis.get("full_score", false)):
		var full_text: String = I18n.t("Retry with notes on the board")
		_retry_mistakes_button = _make_button(I18n.t("Retry with notes") if _portrait else full_text, false,
				I18n.t("Plays level %d again and shows the notes from your last try on the cells.") % level_number)
		if _portrait:
			# A phone's button has room for the short words only.
			_retry_mistakes_button.accessibility_name = full_text
			_retry_mistakes_button.tooltip_text = full_text
		_retry_mistakes_button.name = "RetryMistakesButton"
		_retry_mistakes_button.pressed.connect(_on_retry_with_mistakes)

	_levels_button = _make_button(I18n.t("Level select"), false, I18n.t("Returns to the level select."))
	_levels_button.name = "LevelSelectButton"
	_levels_button.pressed.connect(handle_back)

	_primary_button = _next_button if next_first else _retry_button
	_primary_row.add_child(_primary_button)
	if _portrait:
		_buttons_box.add_child(_lines_box)
	else:
		_right_slot = HBoxContainer.new()
		_right_slot.name = "RightSlot"
		_right_slot.alignment = BoxContainer.ALIGNMENT_BEGIN
		_right_slot.add_theme_constant_override(&"separation", BUTTON_GAP)
		_primary_row.add_child(_right_slot)
		_buttons_box.add_child(_more_row)

	# The others, in reading order: beside the main button the first goes
	# left and the second right; the rest go below.
	_side_buttons.clear()
	if next_first:
		_side_buttons.append(_retry_button)
		_side_buttons.append(_levels_button)
		if _retry_mistakes_button != null:
			_side_buttons.append(_retry_mistakes_button)
	else:
		if _retry_mistakes_button != null:
			_side_buttons.append(_retry_mistakes_button)
		_side_buttons.append(_levels_button)
	if _portrait:
		# Every button fills its share of a line and wraps its text between
		# words; the two of a line are as tall as each other.
		for button: Button in [_primary_button] + _side_buttons:
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.size_flags_vertical = Control.SIZE_FILL
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size.x = 0.0
		# In the tree from the start, so _portrait_lines() measures them in
		# the Theme's font size; _arrange_portrait() puts them on lines.
		for button: Button in _side_buttons:
			_lines_box.add_child(button)
		if _sideways:
			_lines_box.size_flags_stretch_ratio = float(maxi(1, _side_buttons.size()))
			# The one footer line is one line of text high.
			_primary_button.custom_minimum_size.y = UiStyle.SIZE_TARGET
		return
	for button: Button in _side_buttons:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_more_row.add_child(button)


## A button with the Theme's look: ButtonPrimary (56 px tall, at least
## PRIMARY_MIN_WIDTH) or the plain Button (44 px, at least SIDE_MIN_WIDTH).
## Wired to the UI sounds; its accessible name is its text.
func _make_button(text: String, primary: bool, description: String) -> Button:
	var button: Button = Shell.make_button(text, &"primary" if primary else &"button", description)
	# The Theme draws it: drop the Shell kit's size metadata (no style_tree()
	# runs on this screen); the kind stays as a marker for tests.
	button.remove_meta(Shell.META_FONT)
	if primary:
		button.theme_type_variation = UiStyle.BUTTON_PRIMARY
		button.custom_minimum_size = Vector2(PRIMARY_MIN_WIDTH, UiStyle.SIZE_BUTTON_PRIMARY)
	else:
		button.custom_minimum_size = Vector2(SIDE_MIN_WIDTH, UiStyle.SIZE_BUTTON)
	return button


## How the buttons are arranged: LAYOUT_ROW puts the first two `side_widths`
## left and right of the main button (both slots as wide as the wider one,
## so the main button stays centred) when that fits in `available` pixels;
## LAYOUT_STACK puts every other button on a centred row below it.
static func choose_button_layout(primary_width: float, side_widths: PackedFloat32Array, available: float, gap: float = float(BUTTON_GAP)) -> StringName:
	if side_widths.size() < 2:
		return LAYOUT_STACK
	var side: float = maxf(side_widths[0], side_widths[1])
	if side * 2.0 + primary_width + gap * 2.0 <= available:
		return LAYOUT_ROW
	return LAYOUT_STACK


## The current arrangement (LAYOUT_ROW or LAYOUT_STACK).
func button_layout() -> StringName:
	return _button_layout


## The main button (Next level, or Retry): centred, focused first.
func primary_button() -> Button:
	return _primary_button


## Places the side buttons for the current width and font scale (called
## after building, after a settings change and when the window resizes) and
## links the focus order again. Keeps the focus where it was.
func _arrange_buttons() -> void:
	if _primary_button == null or not is_inside_tree():
		return
	if _portrait:
		_arrange_portrait()
		return
	var widths: PackedFloat32Array = PackedFloat32Array()
	for button: Button in _side_buttons:
		widths.append(button.get_combined_minimum_size().x)
	var available: float = _inner_width()
	var wanted: StringName = choose_button_layout(_primary_button.get_combined_minimum_size().x, widths, available)
	var focused: Control = get_viewport().gui_get_focus_owner()
	var side_width: float = 0.0
	if wanted == LAYOUT_ROW:
		side_width = maxf(widths[0], widths[1])
		_place_button(_side_buttons[0], _left_slot)
		_place_button(_side_buttons[1], _right_slot)
		for i: int in range(2, _side_buttons.size()):
			_place_button(_side_buttons[i], _more_row)
	else:
		for button: Button in _side_buttons:
			_place_button(button, _more_row)
	_left_slot.custom_minimum_size = Vector2(side_width, 0.0)
	_right_slot.custom_minimum_size = Vector2(side_width, 0.0)
	_left_slot.visible = wanted == LAYOUT_ROW
	_right_slot.visible = wanted == LAYOUT_ROW
	_more_row.visible = _more_row.get_child_count() > 0
	_button_layout = wanted
	_link_focus()
	if focused != null and is_instance_valid(focused) and focused is Button and _side_buttons.has(focused as Button):
		Shell.focus_silently(focused)


## Upright (spec 15.25): puts the side buttons on the lines of
## _portrait_lines() under the main button (only when that changes) and
## links the focus again. Keeps the focus where it was.
func _arrange_portrait() -> void:
	var plan: Array = _portrait_lines()
	if plan != _line_plan:
		var focused: Control = get_viewport().gui_get_focus_owner()
		# The new lines go in first, so each button moves straight into its
		# line (_place_button()); the old lines (and, on the first call, the
		# buttons _build_buttons() put in _lines_box) are left behind.
		var old_children: Array[Node] = _lines_box.get_children()
		var lines: Array[HBoxContainer] = []
		for i: int in plan.size():
			var line: HBoxContainer = HBoxContainer.new()
			line.add_theme_constant_override(&"separation", BUTTON_GAP)
			if _sideways:
				# One footer line (SIDEWAYS): every button as tall as the
				# main button, or as the tallest wrapped one.
				line.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_lines_box.add_child(line)
			lines.append(line)
			for index: int in plan[i]:
				_place_button(_side_buttons[index], line)
		for old: Node in old_children:
			if old.get_parent() == _lines_box and not (old is Button and _side_buttons.has(old as Button)):
				_lines_box.remove_child(old)
				old.free()
		# Named once the old lines are gone, so the names stay "Line1", ...
		for i: int in lines.size():
			lines[i].name = "Line%d" % (i + 1)
		_line_plan = plan
		if focused != null and is_instance_valid(focused) and focused is Button and _side_buttons.has(focused as Button):
			Shell.focus_silently(focused)
	_lines_box.visible = not plan.is_empty()
	_button_layout = LAYOUT_STACK
	_link_focus()


## Puts a side button last under `parent`. A button under another parent
## moves with AriaSupport.move_subtree() (REPARENT in aria_support.gd: a
## remove_child() / add_child() pair would leave the web page a second
## element for it, so a screen reader lists it twice); one already there
## only moves to the end, without leaving the tree.
func _place_button(button: Button, parent: Node) -> void:
	var from: Node = button.get_parent()
	if from == parent:
		parent.move_child(button, -1)
	elif from == null:
		parent.add_child(button)
	else:
		AriaSupport.move_subtree(button, parent, false)


## Upright: the side buttons spread over footer lines, as Arrays of indices
## into _side_buttons, top to bottom. Two buttons share a line when each one's
## longest word fits half of it; any other button, and a last one left
## over, has a line of its own.
func _portrait_lines() -> Array:
	if _sideways:
		# SIDEWAYS: every side button on the one footer line.
		var line: Array = []
		for index: int in _side_buttons.size():
			line.append(index)
		return [line] if not line.is_empty() else []
	var room: float = _portrait_inner if _portrait_inner > 0.0 else _inner_width()
	var half: float = floorf((room - float(BUTTON_GAP)) / 2.0)
	var fits: Array[bool] = []
	for button: Button in _side_buttons:
		fits.append(_button_word_width(button) <= half)
	var plan: Array = []
	var i: int = 0
	while i < _side_buttons.size():
		if i + 1 < _side_buttons.size() and fits[i] and fits[i + 1]:
			plan.append([i, i + 1])
			i += 2
		else:
			plan.append([i])
			i += 1
	return plan


## The width `button` needs for its longest word: the word and the
## button's own padding.
static func _button_word_width(button: Button) -> float:
	var face: Font = button.get_theme_font(&"font")
	var style: StyleBox = button.get_theme_stylebox(&"normal")
	var pad: float = style.get_minimum_size().x if style != null else 0.0
	if face == null:
		return pad
	var px: int = button.get_theme_font_size(&"font_size")
	var widest: float = 0.0
	for word: String in TranslationServer.translate(button.text).split(" ", false):
		widest = maxf(widest, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	return ceilf(widest) + pad


## Buttons in reading order: the main row left to right, then the row below.
func _button_order() -> Array[Control]:
	var order: Array[Control] = []
	for child: Node in _left_slot.get_children():
		order.append(child as Control)
	order.append(_primary_button)
	for child: Node in _right_slot.get_children():
		order.append(child as Control)
	for child: Node in _more_row.get_children():
		order.append(child as Control)
	return order


## Focus neighbours (see KEYS in the header): Left/Right walk the buttons
## in reading order; Down from the main row goes to the row below, Up from
## there to the main button; Up from the main row reaches the last row of
## the open page, else the open tab; the rows form a column between the open
## tab (above the first) and the main button (below the last); the tabs form
## a wrapping row whose Down enters the page. Tab and Shift+Tab: THE TAB
## RING (_link_tab_ring()).
func _link_focus() -> void:
	if _primary_button == null or (_left_slot == null and _lines_box == null):
		return
	var rows: Array[PanelContainer] = _open_rows()
	var open_tab: Control = _tabs[_current_tab] if _tab_bar.visible and _current_tab >= 0 else null
	var above: Control = rows[rows.size() - 1] if not rows.is_empty() else open_tab
	if _sideways:
		# SIDEWAYS: the footer is one visual line, the main button first.
		var line: Array[Control] = [_primary_button]
		for row: Node in _lines_box.get_children():
			for child: Node in row.get_children():
				line.append(child as Control)
		Shell.link_lines([line])
		for control: Control in line:
			control.focus_neighbor_top = control.get_path_to(above if above != null else control)
	elif _portrait:
		# Upright: the footer lines (UPRIGHT in the header).
		var lines: Array = [[_primary_button]]
		for line: Node in _lines_box.get_children():
			lines.append(line.get_children())
		Shell.link_lines(lines)
		_primary_button.focus_neighbor_top = _primary_button.get_path_to(above if above != null else _primary_button)
	else:
		var order: Array[Control] = _button_order()
		Shell.link_row(order, true)
		var main_row: Array[Control] = []
		for control: Control in order:
			if control.get_parent() != _more_row:
				main_row.append(control)
		var below: Control = _more_row.get_child(0) as Control if _more_row.get_child_count() > 0 else null
		for control: Control in order:
			if main_row.has(control):
				control.focus_neighbor_top = control.get_path_to(above if above != null else control)
				control.focus_neighbor_bottom = control.get_path_to(below if below != null else control)
			else:
				control.focus_neighbor_top = control.get_path_to(_primary_button)
				control.focus_neighbor_bottom = control.get_path_to(control)
	for i: int in rows.size():
		var entry: Control = rows[i]
		var up: Control = rows[i - 1] if i > 0 else (open_tab if open_tab != null else entry)
		var down: Control = rows[i + 1] if i + 1 < rows.size() else _primary_button
		entry.focus_neighbor_top = entry.get_path_to(up)
		entry.focus_neighbor_bottom = entry.get_path_to(down)
		entry.focus_neighbor_left = entry.get_path_to(entry)
		entry.focus_neighbor_right = entry.get_path_to(entry)
	var tab_controls: Array[Control] = []
	for tab: Button in _tabs:
		tab_controls.append(tab)
	Shell.link_row(tab_controls, true)
	for tab: Button in _tabs:
		tab.focus_neighbor_top = tab.get_path_to(tab)
		tab.focus_neighbor_bottom = tab.get_path_to(rows[0] if not rows.is_empty() else _primary_button)
	_link_tab_ring()


## THE TAB RING (KEYS in the header): the controls Tab stops at, in its
## order: every shown control of this screen that takes the focus
## (FOCUS_ALL), a parent before its children, in the order of the tree. That
## is the walk of Control.find_next_valid_focus() for a control that names
## no neighbour: through shown Controls only, none that is set as top level.
func tab_stops() -> Array[Control]:
	var stops: Array[Control] = []
	_collect_tab_stops(self, stops)
	return stops


func _collect_tab_stops(from: Control, stops: Array[Control]) -> void:
	for child: Node in from.get_children(true):
		var control: Control = child as Control
		if control == null or not control.visible or control.is_set_as_top_level():
			continue
		if control.focus_mode == Control.FOCUS_ALL:
			stops.append(control)
		_collect_tab_stops(control, stops)


## THE TAB RING: every stop names the stop after it and the stop before it,
## and the last and the first name each other, so the order has no end. The
## order itself is not changed.
func _link_tab_ring() -> void:
	var stops: Array[Control] = tab_stops()
	var count: int = stops.size()
	for i: int in count:
		var stop: Control = stops[i]
		stop.focus_next = stop.get_path_to(stops[(i + 1) % count])
		stop.focus_previous = stop.get_path_to(stops[(i - 1 + count) % count])


# ----------------------------------------------------------------------------
# Look
# ----------------------------------------------------------------------------

## True below 1280x720 (the compact layout, see the header).
func _is_compact() -> bool:
	return is_inside_tree() and UiStyle.is_compact(get_viewport_rect().size)


## The page margin at the sides (PAGE_MARGIN, or the compact one).
func _page_margin() -> float:
	return PAGE_MARGIN_COMPACT if _is_compact() else PAGE_MARGIN


## The panel's padding at the sides (PANEL_PADDING; upright
## PORTRAIT_PANEL_PADDING).
func _panel_padding() -> float:
	return PORTRAIT_PANEL_PADDING if _portrait else PANEL_PADDING


## The width inside the panel, from the view (1184 outside the tree).
func _inner_width() -> float:
	if not is_inside_tree():
		return 1184.0
	return get_viewport_rect().size.x - 2.0 * _page_margin() - 2.0 * _panel_padding()


## Upright: the panel's own box with PORTRAIT_PANEL_PADDING on every side,
## `edge_v` above and below.
static func _portrait_panel_box(edge_v: float = PORTRAIT_PANEL_PADDING) -> StyleBox:
	var box: StyleBox = UiStyle.panel_box(&"panel")
	for side: int in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, PORTRAIT_PANEL_PADDING)
	for side: int in [SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, edge_v)
	return box


## Upright: the stars' base size (px at font scale 1.0): `most`, or less when
## three stars and their gaps at `scale` would be wider than `inner`.
static func _portrait_star_base(scale: float, inner: float, most: float = PORTRAIT_STAR_MAX) -> float:
	# A StarRow is 3 stars and 2 gaps of 0.22 star.
	var fit: float = floorf(inner / (3.0 + 2.0 * 0.22) / maxf(scale, 0.1))
	return maxf(8.0, minf(most, fit))


## Landscape: the stars keep STAR_BASE unless three of them at the font
## scale are wider than the outcome text width (_outcome_box's least width,
## the column less the scroll bar's room); then they shrink to it, as they do
## upright (_portrait_star_base()'s rule). Without it the stars at font scale
## 2.0 (385 px) pushed the column past its width by the scroll bar's 8 px
## (screens/shots.gd -- --size 1024x768, result_win3). A result that stands
## alone (ALONE) also gives up star size, down to ALONE_STAR_MIN, where its
## lines would not fit the height; the height the window leaves it does not
## depend on the stars, so the size is found at once.
func _fit_landscape_stars() -> void:
	if _star_row == null or _portrait:
		return
	var scale: float = Shell.font_scale()
	var width: float = _outcome_box.custom_minimum_size.x
	var base: float = STAR_BASE
	if width > 0.0:
		base = maxf(8.0, minf(STAR_BASE, floorf(width / (3.0 + 2.0 * 0.22) / maxf(scale, 0.1))))
	if _alone and _outcome_scroll.size.y >= 1.0:
		var lines: float = _outcome_box.get_combined_minimum_size().y - _star_row.get_combined_minimum_size().y
		base = clampf(floorf((_outcome_scroll.size.y - lines) / maxf(scale, 0.1)), minf(ALONE_STAR_MIN, base), base)
	if not is_equal_approx(_star_row.base_size, base):
		_star_row.base_size = base
		_star_row.refresh(scale, UiStyle.high_contrast())


## In landscape: a lost try's score line breaks after its sentence, never in
## one (_break_fail_score()), and a win's score stands on one line of the
## outcome column, its type smaller where the number is long. Measured with the final score, not
## the one the intro is counting, so the column never grows while it counts.
func _fit_landscape_score() -> void:
	if _score_label == null or _portrait:
		return
	if not is_win():
		_score_label.remove_theme_font_size_override(&"font_size")
		var own: int = _score_label.get_theme_font_size(&"font_size")
		var fitted: int = _break_fail_score(own)
		if fitted != own:
			_score_label.add_theme_font_size_override(&"font_size", fitted)
		return
	var px: int = _one_line_px(_score_label, _score_text(score), UiStyle.type_px(&"title"), _outcome_box.custom_minimum_size.x)
	if _score_label.get_theme_font_size(&"font_size") != px:
		_score_label.add_theme_font_size_override(&"font_size", px)


## Sideways (SIDEWAYS in the header): the outcome column's width,
## SIDEWAYS_OUTCOME_SHARE of the panel's inner width or what its widest part that
## does not wrap needs, never more than SIDEWAYS_OUTCOME_MAX of it (the tabs
## beside it keep the rest; the heading, the stars and a win's score are
## fitted to the column, _fit_heading() and _apply_upright_type(), so none of
## them says how wide it is), and the tab area's width beside it (_portrait_inner): the rest, less the trace and the gaps.
func _fit_sideways_columns() -> void:
	var inner: float = _inner_width()
	if _alone:
		_outcome_scroll.custom_minimum_size = Vector2.ZERO
		_outcome_box.custom_minimum_size = Vector2(inner - float(UiStyle.SPACE_4), 0.0)
		_portrait_inner = inner - float(UiStyle.SPACE_4)
		return
	var column: float = roundf(minf(OUTCOME_WIDTH, inner * SIDEWAYS_OUTCOME_SHARE))
	var widest: float = 0.0
	for child: Node in _outcome_box.get_children():
		var part: Control = child as Control
		if part != null and part.visible and part != _heading and part != _star_row and not (is_win() and (part == _score_label or part == _score_row)):
			widest = maxf(widest, part.get_combined_minimum_size().x)
	column = maxf(column, ceilf(widest) + float(UiStyle.SPACE_4))
	column = minf(column, floorf(inner * SIDEWAYS_OUTCOME_MAX))
	_outcome_scroll.custom_minimum_size = Vector2(column, 0.0)
	_outcome_box.custom_minimum_size = Vector2(column - float(UiStyle.SPACE_4), 0.0)
	var trace: Control = _columns.get_node_or_null("Trace") as Control
	var trace_w: float = trace.get_combined_minimum_size().x if trace != null else 0.0
	_portrait_inner = inner - column - trace_w - 2.0 * float(UiStyle.SPACE_3)


## Upright: the type of the parts that never scroll (the outcome, the tabs
## and the footer) at _squeeze of its size: the stars, the level line, the
## score, the buttons, the tabs and the heading.
func _apply_upright_type() -> void:
	var scale: float = Shell.font_scale()
	if _sideways:
		# The column first: the stars and a win's score are fitted to it.
		_fit_sideways_columns()
	if _star_row != null:
		var star_room: float = _outcome_box.custom_minimum_size.x if _sideways else _portrait_inner
		if _sideways and _rescued(RESCUE_SCORE) and is_win() and _score_label != null:
			# Beside the score (SIDEWAYS): the stars leave the score its one
			# line at its type, and keep at least SIDEWAYS_STAR_SHARE of the
			# column; the score then fits the rest (below).
			var face: Font = _score_label.get_theme_font(&"font")
			var score_px: int = _squeezed_px(UiStyle.type_px(&"title"))
			var score_width: float = ceilf(face.get_string_size(_score_text(score), HORIZONTAL_ALIGNMENT_LEFT, -1.0, score_px).x) + 1.0 if face != null else 0.0
			star_room = maxf(star_room * SIDEWAYS_STAR_SHARE, star_room - score_width - float(UiStyle.SPACE_3))
		# Beside the score their share is their limit: no squeeze on top.
		# ALONE has no score: its stars give way with its words.
		var star_squeeze: float = 1.0 if _sideways and not _alone and _rescued(RESCUE_SCORE) else _squeeze
		_star_row.base_size = maxf(8.0, floorf(_portrait_star_base(scale, star_room, ALONE_STAR_MAX if _alone and not _sideways else PORTRAIT_STAR_MAX) * star_squeeze))
		_star_row.refresh(scale, UiStyle.high_contrast())
	# The lamp keeps to the size of the level line's words.
	var lamp: float = roundf(LED_SIDE * scale * _squeeze)
	_led.custom_minimum_size = Vector2(lamp, lamp)
	var level_line: Label = _outcome_box.get_node_or_null("Eyebrow/LevelLine") as Label
	var squeezable: Array[Control] = [level_line]
	if _alone:
		# Alone they are in the part that never scrolls.
		squeezable.append_array(_alone_lines().slice(1))
	if _score_label != null:
		squeezable.append(_score_label)
	squeezable.append_array(_side_buttons)
	var stacked: bool = false
	for control: Control in squeezable:
		if control != null:
			control.remove_theme_font_size_override(&"font_size")
			var px: int = control.get_theme_font_size(&"font_size")
			if is_win() and control == _score_label:
				px = UiStyle.type_px(&"title")
			var squeezed: int = _squeezed_px(px)
			if control == _score_label and _sideways and not is_win():
				squeezed = _break_fail_score(squeezed)
			elif control == _score_label and _rescued(RESCUE_SCORE):
				if is_win() and _star_row != null:
					# Beside the stars: on one line, or the word over the
					# number where that is the larger type. Measured with
					# the final score, not the one the intro is counting.
					var stars_size: Vector2 = _star_row.get_combined_minimum_size()
					# Sideways the row stands in the outcome column.
					var row_width: float = _outcome_box.custom_minimum_size.x if _sideways else _portrait_inner
					var room: float = row_width - stars_size.x - float(UiStyle.SPACE_3)
					var one: int = _one_line_px(_score_label, _score_text(score), squeezed, room)
					var two: int = _two_line_px(_score_label, _score_lines(score), squeezed, room, stars_size.y)
					stacked = two > one
					squeezed = maxi(one, two)
				else:
					# A failure's sentence: one line of the whole width.
					squeezed = _one_line_px(_score_label, fail_score_text(score, best_score), squeezed, _portrait_inner)
			elif control == _score_label and _sideways and is_win():
				# SIDEWAYS: a win's score on one line of the outcome column.
				squeezed = _one_line_px(_score_label, _score_text(score), squeezed, _outcome_box.custom_minimum_size.x)
			if squeezed != px or (is_win() and control == _score_label):
				control.add_theme_font_size_override(&"font_size", squeezed)
	_set_score_stacked(stacked)
	if _primary_button != null:
		_primary_button.add_theme_font_size_override(&"font_size", _squeezed_px(UiStyle.type_px(&"label" if _sideways else &"heading")))
	if _sideways:
		_fit_sideways_columns()
	_fit_footer()
	_fit_portrait_tabs(_portrait_inner)
	_fit_heading()
	_fit_alone()


## Phones: the footer's words on one line where their type may stay at
## ONE_LINE_BASE or above: upright each side button in its share of a line
## (_portrait_lines()), sideways the whole footer, every button as wide as
## its words need. Else they keep their type and wrap, as wide as each other.
func _fit_footer() -> void:
	var buttons: Array[Button] = _side_buttons.duplicate()
	if _sideways:
		buttons.push_front(_primary_button)
	if buttons.is_empty() or _lines_box == null:
		return
	var px: int = buttons[0].get_theme_font_size(&"font_size")
	var least: int = mini(px, _squeezed_px(UiStyle.text_px(ONE_LINE_BASE)))
	var fitted: int = px
	while fitted > least and not _footer_fits(buttons, fitted):
		fitted -= 1
	var one_line: bool = _footer_fits(buttons, fitted)
	if one_line and fitted != px:
		for button: Button in buttons:
			button.add_theme_font_size_override(&"font_size", fitted)
	if not _sideways:
		return
	var others: float = 0.0
	for button: Button in buttons:
		button.autowrap_mode = TextServer.AUTOWRAP_OFF if one_line else TextServer.AUTOWRAP_WORD_SMART
		var need: float = _button_width(button, fitted)
		if button == _primary_button:
			_primary_row.size_flags_stretch_ratio = need if one_line else 1.0
		else:
			button.size_flags_stretch_ratio = need if one_line else 1.0
			others += need
	others += float(BUTTON_GAP * maxi(0, _side_buttons.size() - 1))
	_lines_box.size_flags_stretch_ratio = others if one_line else float(maxi(1, _side_buttons.size()))


## True when the words of `buttons` stand on one line at `px` (_fit_footer()).
func _footer_fits(buttons: Array[Button], px: int) -> bool:
	var room: float = _inner_width()
	if _sideways:
		var all: float = float(BUTTON_GAP * (buttons.size() - 1))
		for button: Button in buttons:
			all += _button_width(button, px)
		return all <= room
	var half: float = floorf((room - float(BUTTON_GAP)) / 2.0)
	for i: int in buttons.size():
		var alone: bool = i == buttons.size() - 1 and buttons.size() % 2 == 1
		if _button_width(buttons[i], px) > (room if alone else half):
			return false
	return true


## The width of `button` with its words on one line at `px`.
static func _button_width(button: Button, px: int) -> float:
	var face: Font = button.get_theme_font(&"font")
	var style: StyleBox = button.get_theme_stylebox(&"normal")
	var pad: float = style.get_minimum_size().x if style != null else 0.0
	if face == null:
		return pad
	return ceilf(face.get_string_size(TranslationServer.translate(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0 + pad


## `px` at the upright _squeeze, never under MIN_TEXT_PX (and `px` itself
## when it is smaller already); `px` as it is in landscape.
func _squeezed_px(px: int) -> int:
	if not _portrait or _squeeze >= 1.0:
		return px
	return mini(px, maxi(UiStyle.MIN_TEXT_PX, roundi(float(px) * _squeeze)))


## SIDEWAYS, a failure's score line at `px`: where it is longer than one line
## of the outcome column, a line for each of its sentences, at the largest
## size from `px` down to FAIL_SCORE_SHARE of it at which each of them is one
## line. Gives that size; `px` where there is none (it then wraps).
func _break_fail_score(px: int) -> int:
	var text: String = fail_score_text(score, best_score)
	var face: Font = _score_label.get_theme_font(&"font")
	var room: float = _outcome_box.custom_minimum_size.x
	var fitted: int = px
	if face != null and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > room:
		var longest: String = ""
		for sentence: String in sentence_lines(text).split("\n"):
			if sentence.length() > longest.length():
				longest = sentence
		var line_px: int = _one_line_px(_score_label, longest, px, room)
		if float(line_px) >= float(px) * FAIL_SCORE_SHARE:
			text = sentence_lines(text)
			fitted = line_px
	if HeldText.whole(_score_label) != text:
		_score_label.text = text
		HeldText.hold(_score_label)
	return fitted


## Upright, RESCUE_SCORE: the largest size from `px` down to MIN_TEXT_PX at
## which `text`, in `label`'s font, is one line of `width` px.
func _one_line_px(label: Label, text: String, px: int, width: float) -> int:
	var face: Font = label.get_theme_font(&"font")
	if face == null or width <= 0.0:
		return px
	var fitted: int = px
	while fitted > UiStyle.MIN_TEXT_PX and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted).x > width:
		fitted -= 1
	return fitted


## Upright, RESCUE_SCORE on a win: the largest size from `px` down at which
## the two lines of `text` ("Score" over "4,210", _score_lines()) are each
## at most `width` px wide and together no higher than `height` (the stars
## beside them, so the row does not grow). 0 when `text` is not two lines or
## they fit at no size from MIN_TEXT_PX up.
func _two_line_px(label: Label, text: String, px: int, width: float, height: float) -> int:
	var face: Font = label.get_theme_font(&"font")
	var lines: PackedStringArray = text.split("\n")
	if face == null or width <= 0.0 or lines.size() != 2:
		return 0
	var spacing: float = float(label.get_theme_constant(&"line_spacing"))
	var fitted: int = px
	while fitted >= UiStyle.MIN_TEXT_PX:
		var widest: float = 0.0
		# Each line's own height: a fallback font's (Hebrew, Cyrillic) may
		# be more than the face's.
		var tall: float = spacing
		for line: String in lines:
			var line_size: Vector2 = face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted)
			widest = maxf(widest, line_size.x)
			tall += maxf(line_size.y, face.get_height(fitted))
		if widest <= width and tall <= height + 0.5:
			return fitted
		fitted -= 1
	return 0


## The win's score in two lines, the word over the number ("Score" over
## "4,210"): the template's break is where its number begins or ends.
func _score_lines(value: int) -> String:
	var template: String = I18n.t("Score %s")
	if template.contains(" %s"):
		template = template.replace(" %s", "\n%s")
	else:
		template = template.replace("%s ", "%s\n")
	return template % Shell.format_score(value)


## The win's score as it is written now: _score_text(), or its two lines
## while the score stands stacked beside the stars (RESCUE_SCORE).
func _shown_score(value: int) -> String:
	return _score_lines(value) if _score_stacked else _score_text(value)


## Upright, RESCUE_SCORE on a win: whether the score is written in two lines.
## The label is rewritten at once unless the intro is counting (its next
## frame writes it).
func _set_score_stacked(on: bool) -> void:
	if on == _score_stacked:
		return
	_score_stacked = on
	if _score_label != null and is_win() and not (_tween != null and _tween.is_valid() and _tween.is_running()):
		_score_label.text = _shown_score(score)


## Upright, at font scales above 1.0: while the screen does not fit the
## window with the page at least SIZE_TARGET tall, the parts that never
## scroll give up type, a step a frame (in proportion to what is missing,
## SQUEEZE_STEP_MIN to SQUEEZE_STEP_MAX), down to their size at font scale
## 1.0 (_squeeze from 1.0 to 1 / scale). At font scale 1.0 nothing changes:
## the screen fits as it is. It measures once a frame, after the containers
## sorted, and SQUEEZE_SETTLE_FRAMES more times once it fits, because
## wrapped text settles its height a frame after its width. A type that was
## squeezed for a wrong first measurement grows back (GROWS BACK).
func _squeeze_upright() -> void:
	if not _portrait or not is_inside_tree() or _page == null:
		return
	# A wrapped button's height follows its width, which its line set after
	# its type changed: ask again, so the lines, the tab bar and the page
	# shrink with it.
	var wrapped: Array[Button] = [_primary_button]
	wrapped.append_array(_side_buttons)
	wrapped.append_array(_tabs)
	for button: Button in wrapped:
		button.update_minimum_size()
		var line: Container = button.get_parent() as Container
		if line != null:
			line.queue_sort()
	# A page that was hidden while its grids wrapped keeps its old width.
	var open_page: ScrollContainer = _open_page()
	if open_page != null:
		for part: Node in [open_page] + open_page.get_children():
			if part is Control:
				(part as Control).update_minimum_size()
	if _sideways:
		_settle_sideways()
	var floor_share: float = 1.0 / maxf(Shell.font_scale(), 1.0)
	var view: Vector2 = get_viewport_rect().size
	var need: Vector2 = _page.get_combined_minimum_size()
	var tab_panel: Control = _tab_bar.get_parent().get_node_or_null("TabPanel") as Control
	var page_floor_now: float = page_floor()
	if tab_panel != null:
		need.y += maxf(0.0, page_floor_now - tab_panel.get_combined_minimum_size().y)
	var fits: bool = need.x <= view.x + 0.5 and need.y <= view.y + 0.5
	# SIDEWAYS: a win's stars and score below the outcome column's fold do
	# not fit either, at any font scale.
	var outcome_px: float = outcome_short()
	var outcome_short: bool = outcome_px > 0.5
	# How many times its height the outcome column would need (1.0: fits).
	var outcome_ratio: float = 1.0
	if outcome_short and _outcome_scroll.size.y >= 1.0:
		outcome_ratio = (_outcome_scroll.size.y + outcome_px) / _outcome_scroll.size.y
	fits = fits and not outcome_short
	# FIRST NOTE: a wish at font scale 1.0 that takes the rescue steps, never
	# the type. Looked at twice, so a page that is still being laid out takes
	# no step. Sideways only the star line gives the page height.
	var note_px: float = first_note_short() if Shell.font_scale() <= 1.0 else 0.0
	var note_steps: int = 1 if _sideways else RESCUE_STEPS.size()
	var note_short: bool = note_px > 0.5 and absf(note_px - _note_short_was) <= 0.5 and _rescue < note_steps
	_note_short_was = note_px
	var rescued: bool = not fits and _rescue < RESCUE_STEPS.size() and (Shell.font_scale() > 1.0 or outcome_short or _sideways)
	if (rescued or note_short) and need.x <= view.x + 0.5:
		# THREE LINES: the next rescue step, before any type is squeezed;
		# all that are left at once where the screen is short by more than
		# RESCUE_ALL_SHARE of the window (they would all be taken one frame
		# after another, and the fit must settle within a few frames).
		if rescued and (need.y > view.y * (1.0 + RESCUE_ALL_SHARE) or outcome_ratio > 1.0 + RESCUE_ALL_SHARE):
			_rescue = RESCUE_STEPS.size()
		else:
			_rescue += 1
		_squeeze_checks = SQUEEZE_SETTLE_FRAMES
		_apply_rescue()
		_apply_upright_type()
		_arrange_portrait()
		_queue_squeeze()
		return
	# With the three lines still missing at the type of font scale 1.0, the
	# squeeze goes on to its last floor.
	if not fits and (page_floor_now > float(UiStyle.SIZE_TARGET) or outcome_short or _alone) and _squeeze <= floor_share + 0.001:
		floor_share *= SQUEEZE_LAST_SHARE
	if fits or _squeeze <= floor_share + 0.001:
		if _squeeze_checks > 0:
			_squeeze_checks -= 1
			_queue_squeeze()
		elif fits and _squeeze < 1.0 and not _regrown and Shell.font_scale() <= 1.0:
			# GROWS BACK: a measurement while the screen was still being laid
			# out was too large. Tried once in a fit, so it cannot go to and
			# fro: a type that has no room is squeezed again. Not in large type:
			# there the squeeze is the rule and its measure is close.
			_regrown = true
			_squeeze = 1.0
			if _rescue != 0:
				_rescue = 0
				_apply_rescue()
			_refits = 0
			_squeeze_checks = SQUEEZE_SETTLE_FRAMES
			_apply_upright_type()
			_arrange_portrait()
			_queue_squeeze()
		return
	var short: float = maxf(maxf(need.x / view.x, need.y / view.y), outcome_ratio)
	var step: float = clampf(_squeeze * (1.0 - 1.0 / short), SQUEEZE_STEP_MIN, SQUEEZE_STEP_MAX)
	_squeeze = maxf(floor_share, _squeeze - step)
	_squeeze_checks = SQUEEZE_SETTLE_FRAMES
	_apply_upright_type()
	_arrange_portrait()
	_queue_squeeze()


## GROWS BACK: the screen, or the outcome column that scrolls by itself, asks
## for another size after the fit has ended with a smaller type: it looks again.
func _on_page_size_asked() -> void:
	if _portrait and _squeeze < 1.0 and not _regrown:
		_queue_squeeze()


## Sideways (SIDEWAYS in the header), each frame of the fit: the outcome
## column's width follows its parts' sizes, which a change of type sets only
## a frame later (a win's score at its full type is wider than the column
## until it is fitted). Asks the column again, and when the tab area is not
## as wide as the tabs were fitted to (_portrait_inner), fits the type again,
## so no tab is fitted to a width it never gets (a name broken mid-word). At
## most REFITS_MOST times in one fit: a column whose width answers the type
## with another width would be fitted every frame for ever.
func _settle_sideways() -> void:
	_outcome_box.update_minimum_size()
	_outcome_scroll.update_minimum_size()
	_columns.queue_sort()
	var area: Control = _columns.get_node_or_null("TabArea") as Control
	if area != null and area.visible and area.size.x > 0.0 and absf(area.size.x - _portrait_inner) > 0.5 and _refits < REFITS_MOST:
		_refits += 1
		_apply_upright_type()
		_arrange_portrait()
		_squeeze_checks = maxi(_squeeze_checks, 1)


## SIDEWAYS (see the header): how far, in px, the bottom of the score (a
## win's beside its stars or under them, a failure's sentence; ALONE the
## outcome's last line) lies below the outcome column's visible height with
## the column at its top; 0 when it shows, and on every other screen and
## form.
func outcome_short() -> float:
	if not _sideways or _outcome_scroll == null:
		return 0.0
	var last: Control = _score_row if _score_row != null else _score_label
	if _alone:
		last = _alone_lines().back()
	if last == null or not last.is_visible_in_tree() or _outcome_scroll.size.y < 1.0:
		return 0.0
	var top: float = _outcome_scroll.get_global_rect().position.y - float(_outcome_scroll.scroll_vertical)
	return maxf(0.0, last.get_global_rect().end.y - top - _outcome_scroll.size.y)


## Phones (FIRST NOTE in the header): how far, in px, the bottom of the first
## card lies below the open What happened page with the page at its top; 0
## when it is whole, turned over, or on every other screen, tab and form.
func first_note_short() -> float:
	var page: ScrollContainer = _open_page()
	if not _portrait or not _page_has_rows() or page == null or page.size.y < 1.0:
		return 0.0
	var first: PanelContainer = _mistake_rows[0]
	if card_face_open(first) or is_card_flipping(first):
		return 0.0
	var top: float = page.get_global_rect().position.y - float(page.scroll_vertical)
	return maxf(0.0, first.get_global_rect().end.y - top - page.size.y)


## Upright: the height the tab panel ("TabPanel") gets at least:
## UiStyle.SIZE_TARGET, and at font scales above 1.0 PAGE_FLOOR_LINES lines
## of the page's body text with the page's top margin and the panel's own
## edges (THREE LINES in the header); sideways PAGE_FLOOR_LINES_SIDEWAYS
## such lines at every font scale (SIDEWAYS in the header).
func page_floor() -> float:
	if _alone:
		return 0.0
	var least: float = float(UiStyle.SIZE_TARGET)
	# Sideways the window is too low for three lines beside the outcome
	# (SIDEWAYS in the header): one full line, at every font scale.
	if not _portrait or (Shell.font_scale() <= 1.0 and not _sideways) or _tab_bar == null:
		return least
	var px: int = UiStyle.type_px(&"body")
	var line: float = UiStyle.font_for(&"body").get_height(px) + float(get_theme_constant(&"line_spacing", &"Label"))
	var edges: float = 0.0
	var tab_panel: Control = _tab_bar.get_parent().get_node_or_null("TabPanel") as Control
	if tab_panel != null:
		var box: StyleBox = tab_panel.get_theme_stylebox(&"panel")
		edges = box.get_minimum_size().y if box != null else 0.0
	var lines: int = PAGE_FLOOR_LINES_SIDEWAYS if _sideways else PAGE_FLOOR_LINES
	return maxf(least, ceilf(float(UiStyle.SPACE_2) + float(lines) * line + edges))


## The RESCUE_STEPS taken so far (THREE LINES in the header; for tests).
func rescue_steps() -> Array[StringName]:
	return RESCUE_STEPS.slice(0, _rescue)


func _rescued(step: StringName) -> bool:
	return _portrait and _rescue > RESCUE_STEPS.find(step)


## Applies the rescue steps that are not type (the type ones are in
## _apply_upright_type() and _fit_heading()): the line over the notes goes (on
## a phone Summary says it too), and a win's score stands beside its stars.
func _apply_rescue() -> void:
	if _star_line != null:
		_star_line.visible = not _rescued(RESCUE_STAR_LINE)
	if _star_row == null or _score_label == null or not is_win():
		return
	var beside: bool = _rescued(RESCUE_SCORE)
	if beside == (_score_row != null):
		return
	if beside:
		_score_row = HBoxContainer.new()
		_score_row.name = "ScoreRow"
		_score_row.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
		var at: int = _star_row.get_index()
		_outcome_box.add_child(_score_row)
		_outcome_box.move_child(_score_row, at)
		AriaSupport.move_subtree(_star_row, _score_row, false)
		AriaSupport.move_subtree(_score_label, _score_row, false)
		_star_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var at: int = _score_row.get_index()
		AriaSupport.move_subtree(_star_row, _outcome_box, false)
		AriaSupport.move_subtree(_score_label, _outcome_box, false)
		_outcome_box.move_child(_star_row, at)
		_outcome_box.move_child(_score_label, at + 1)
		_score_label.size_flags_horizontal = Control.SIZE_FILL
		_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_score_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_set_score_stacked(false)
		_score_row.queue_free()
		_score_row = null


## Runs _squeeze_upright() on the next frame (once).
func _queue_squeeze() -> void:
	if is_inside_tree() and not get_tree().process_frame.is_connected(_squeeze_upright):
		get_tree().process_frame.connect(_squeeze_upright, CONNECT_ONE_SHOT)


## Whether the fit of a phone screen is still taking its steps, one a frame
## (for tests and shots: the screen a player sees is the settled one).
func fit_pending() -> bool:
	return is_inside_tree() and get_tree().process_frame.is_connected(_squeeze_upright)


## Phones: each tab's name on one line, every tab as wide as its name needs,
## where the type may stay at ONE_LINE_BASE or above. Else the tabs share the
## bar's width equally and their text gets smaller (never under MIN_TEXT_PX)
## until each word of every name fits its tab, so a name wraps between words.
## A name is never cut.
func _fit_portrait_tabs(inner: float) -> void:
	if _tabs.is_empty():
		return
	for tab: Button in _tabs:
		tab.clip_text = false
		tab.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		tab.tooltip_text = ""
		tab.remove_theme_font_size_override(&"font_size")
	var names_room: float = inner - float(_tab_bar.get_theme_constant(&"separation")) * float(_tabs.size() - 1)
	var each: float = floorf(names_room / float(_tabs.size()))
	var first: Button = _tabs[0]
	var style: StyleBox = first.get_theme_stylebox(&"normal")
	var extra: float = style.get_minimum_size().x if style != null else 0.0
	# The LED beside the name takes its room too.
	if first.icon != null and not first.expand_icon and first.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		extra += float(first.icon.get_width()) + float(first.get_theme_constant(&"h_separation"))
	var room: float = each - extra
	var face: Font = first.get_theme_font(&"font")
	if face == null or room <= 0.0:
		return
	var base_px: int = first.get_theme_font_size(&"font_size")
	var px: int = _squeezed_px(base_px)
	var one: int = px
	while one > mini(px, _squeezed_px(UiStyle.text_px(ONE_LINE_BASE))) and _tab_names_width(face, one, extra) > names_room:
		one -= 1
	var one_line: bool = _tab_names_width(face, one, extra) <= names_room
	for tab: Button in _tabs:
		tab.autowrap_mode = TextServer.AUTOWRAP_OFF if one_line else TextServer.AUTOWRAP_WORD_SMART
		tab.size_flags_stretch_ratio = _tab_name_width(face, tab, one) + extra if one_line else 1.0
	if one_line:
		px = one
	while not one_line and px > UiStyle.MIN_TEXT_PX and _widest_tab_word(face, px) > room:
		px -= 1
	if px != base_px:
		for tab: Button in _tabs:
			tab.add_theme_font_size_override(&"font_size", px)


## The width of `tab`'s name in `face` at `px`, and of all the names, each
## with `extra` px round it.
static func _tab_name_width(face: Font, tab: Button, px: int) -> float:
	return ceilf(face.get_string_size(TranslationServer.translate(tab.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0


func _tab_names_width(face: Font, px: int, extra: float) -> float:
	var all: float = 0.0
	for tab: Button in _tabs:
		all += _tab_name_width(face, tab, px) + extra
	return all


## The widest word of the tab names in `face` at `px`.
func _widest_tab_word(face: Font, px: int) -> float:
	var widest: float = 0.0
	for tab: Button in _tabs:
		for word: String in TranslationServer.translate(tab.text).split(" ", false):
			widest = maxf(widest, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	return widest


## Token overrides that the Theme cannot carry (outcome colour, score face,
## sizes that follow the font scale). Called on build and on every setting
## change; the Theme itself is swapped by Main.
func _restyle() -> void:
	var scale: float = Shell.font_scale()
	_squeeze = 1.0
	_regrown = false
	_refits = 0
	_squeeze_checks = SQUEEZE_SETTLE_FRAMES
	if _rescue != 0:
		_rescue = 0
		_apply_rescue()
	var compact: bool = _is_compact()
	var inner: float = _inner_width()
	var page_v: int = int(SIDEWAYS_EDGE_V if _sideways else (PAGE_MARGIN_V_COMPACT if compact else PAGE_MARGIN_V))
	for side: StringName in [&"margin_left", &"margin_right"]:
		_page.add_theme_constant_override(side, int(_page_margin()))
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		_page.add_theme_constant_override(side, page_v)
	var column: float = roundf(minf(OUTCOME_WIDTH * clampf(scale, 0.8, 1.2), inner * OUTCOME_SHARE))
	if _sideways:
		# Beside the tabs (SIDEWAYS): the tab area takes what the outcome
		# column, the gaps and the trace leave.
		_panel.add_theme_stylebox_override(&"panel", _portrait_panel_box(SIDEWAYS_EDGE_V))
		_columns.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
		_fit_sideways_columns()
	elif _portrait:
		# One column (UPRIGHT): the outcome is as wide as the panel.
		_portrait_inner = inner
		_panel.add_theme_stylebox_override(&"panel", _portrait_panel_box())
		_columns.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
		_outcome_box.custom_minimum_size = Vector2.ZERO
	else:
		_columns.add_theme_constant_override(&"separation", UiStyle.SPACE_4 if compact else UiStyle.SPACE_6)
		_outcome_scroll.custom_minimum_size = Vector2(column, 0.0)
		# A fixed text width, with room for the scroll bar: the text wraps the
		# same whether or not the bar shows, so the layout cannot flip-flop.
		_outcome_box.custom_minimum_size = Vector2(column - float(UiStyle.SPACE_4), 0.0)
		if _alone:
			# Nothing beside it: a measure that grows with the type, as far
			# as the panel goes (ALONE).
			_outcome_scroll.custom_minimum_size = Vector2.ZERO
			_outcome_box.custom_minimum_size = Vector2(minf(ALONE_WIDTH * maxf(scale, 1.0), inner) - float(UiStyle.SPACE_4), 0.0)
	_heading.theme_type_variation = UiStyle.HEADER_DISPLAY if scale <= DISPLAY_MAX_SCALE and not compact else UiStyle.HEADER_TITLE
	_heading.add_theme_color_override(&"font_color", UiStyle.color(_outcome_token()))
	if _score_label != null:
		if is_win():
			_score_label.add_theme_font_size_override(&"font_size", UiStyle.type_px(&"title"))
		else:
			_score_label.add_theme_color_override(&"font_color", UiStyle.color(&"text.secondary"))
	var led_side: float = roundf(LED_SIDE * scale)
	_led.custom_minimum_size = Vector2(led_side, led_side)
	_led.queue_redraw()
	if _star_row != null:
		_star_row.refresh(scale, UiStyle.high_contrast())
	if _primary_button != null:
		_primary_button.add_theme_font_size_override(&"font_size", UiStyle.type_px(&"label" if _sideways else &"heading"))
	for i: int in _tabs.size():
		_tabs[i].custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TAB)
		# An LED lit on the open tab: selected is never colour alone.
		UiStyle.style_led_tab(_tabs[i], func() -> bool: return i == _current_tab)
	if _tab_hint != null:
		# Large type needs the room for the tabs themselves.
		# No key hints on a touch phone (KeyHints, spec 15.23).
		_tab_hint.visible = scale <= DISPLAY_MAX_SCALE and not compact and Keycap.hints_shown()
		_tab_spacer.visible = _tab_hint.visible
	_fill_tab_hint()
	if _portrait:
		_apply_upright_type()
		_queue_squeeze()
	else:
		_fit_outcome_column(column, inner, compact)
	_fit_heading()
	_fit_alone()
	_fit_value_grids()
	if _pattern_line != null:
		_pattern_line.vertical = scale > DISPLAY_MAX_SCALE or _portrait
	for icon: MistakePictogram in _pictograms:
		if is_instance_valid(icon):
			var token: StringName = icon.get_meta(&"mistake_token", &"accent")
			icon.color = UiStyle.color(token)
			icon.custom_minimum_size = Vector2(_icon_side(), _icon_side())
	_size_pattern_strip()
	for row: PanelContainer in _mistake_rows:
		if is_instance_valid(row):
			_refresh_card(row)
	_install_focus_boxes()
	_apply_key_hints()
	_panel.queue_redraw()


## In the compact layout the tab bar keeps its full width: the outcome
## column gives up what the tabs need (down to OUTCOME_MIN_COMPACT), so the
## panel never grows past the window at large font scales. When even that is
## not enough (wide stars at font scale 2.0), the tabs share what is left
## and cut their words with "..." (the full name stays in the tooltip and
## the accessible name). The full layout keeps its outcome column: tab names
## that a translation makes too long for the rest drop the Ctrl+Tab hint
## first and are then cut the same way. Section captions wrap, so a long
## caption never widens a page. The tabs' width is the tab bar's own minimum (its
## separations and whole-pixel rounding included), plus what clipped tabs
## need to show their whole names. It runs again when the tab bar's minimum
## size changes (_refit_outcome()).
func _fit_outcome_column(column: float, inner: float, compact: bool) -> void:
	_outcome_fit = Vector3(column, inner, 1.0 if compact else 0.0)
	_fit_landscape_score()
	var clip: bool = false
	if _tab_bar.visible:
		var tabs: float = _tab_bar.get_combined_minimum_size().x
		for tab: Button in _tabs:
			tabs += _tab_full_width(tab) - tab.get_combined_minimum_size().x
		var hint_width: float = 0.0
		if _tab_hint != null and _tab_hint.visible:
			hint_width = _tab_hint.get_combined_minimum_size().x + _tab_spacer.get_combined_minimum_size().x + 2.0 * float(_tab_bar.get_theme_constant(&"separation"))
		var trace: Control = _columns.get_node_or_null("Trace") as Control
		var gap: float = float(UiStyle.SPACE_4 if compact else UiStyle.SPACE_6)
		var spare: float = inner - gap * 2.0 - (trace.get_combined_minimum_size().x if trace != null else 0.0) - tabs
		if compact:
			var fitted: float = roundf(clampf(spare, OUTCOME_MIN_COMPACT, column))
			if fitted < column:
				_outcome_scroll.custom_minimum_size = Vector2(fitted, 0.0)
				_outcome_box.custom_minimum_size = Vector2(fitted - float(UiStyle.SPACE_4), 0.0)
				_fit_heading()
				_fit_landscape_score()
			clip = spare + 0.5 < _outcome_box.get_combined_minimum_size().x + float(UiStyle.SPACE_4)
		else:
			# The full layout keeps its outcome column; a translation whose
			# tab names do not fit beside it first gives up the Ctrl+Tab hint
			# (each tab's accessible description still names the keys), then
			# cuts the names with "...".
			var lacking: bool = spare + 0.5 < column
			if _tab_hint != null and _tab_hint.visible and lacking:
				_tab_hint.visible = false
				_tab_spacer.visible = false
				spare += hint_width
				lacking = spare + 0.5 < column
			clip = lacking
	_fit_landscape_stars()
	for tab: Button in _tabs:
		if tab.clip_text != clip:
			tab.clip_text = clip
			tab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if clip else TextServer.OVERRUN_NO_TRIMMING
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL if clip else Control.SIZE_FILL
			tab.tooltip_text = tab.text if clip else ""


## The width tab `tab` needs to show its whole name.
func _tab_full_width(tab: Button) -> float:
	var width: float = tab.get_combined_minimum_size().x
	if tab.clip_text:
		var font: Font = tab.get_theme_font(&"font")
		width += font.get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tab.get_theme_font_size(&"font_size")).x
	return width


func _refit_outcome() -> void:
	if _outcome_fit.z > 0.5 and is_inside_tree():
		_fit_outcome_column(_outcome_fit.x, _outcome_fit.y, true)
		_fit_value_grids()


## The colour token of the outcome (heading and LED).
func _outcome_token() -> StringName:
	match outcome:
		GameTypes.OUTCOME_WIN:
			return &"accent"
		GameTypes.OUTCOME_OVERLOAD:
			return &"status.danger"
		GameTypes.OUTCOME_STASIS:
			return &"status.stasis"
	return &"text.primary"


## The status LED: lit in the outcome colour (lime signal on a win), a hollow
## socket for an unfinished level, so it is never colour alone.
func _draw_led() -> void:
	var side: float = minf(_led.size.x, _led.size.y)
	var lit: bool = outcome != GameTypes.OUTCOME_INCOMPLETE
	var tint: Color = UiStyle.color(&"signal") if is_win() else UiStyle.color(_outcome_token())
	UiStyle.draw_led(_led, _led.size * 0.5, side * 0.5 - 1.0, lit, _clock, tint)


## Faint static scanlines over the panel's face, under its content.
func _draw_scanlines() -> void:
	var cut: float = UiStyle.CUT_L
	UiStyle.draw_scanlines(_panel, Rect2(Vector2(cut, cut), _panel.size - Vector2(cut, cut) * 2.0))


# ----------------------------------------------------------------------------
# Intro
# ----------------------------------------------------------------------------

## Stars pop in one after another and the score counts up; with reduced
## motion (or nothing to animate) the final state is shown at once.
func _play_intro() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if not is_win():
		return
	_star_row.reveal = 3.0
	if _score_label != null:
		_score_label.text = _shown_score(score)
	if Shell.is_reduced_motion() or stars <= 0:
		return
	_star_row.reveal = 0.0
	if _score_label != null:
		_score_label.text = _shown_score(0)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_star_row, ^"reveal", float(stars), STAR_SEC * float(stars)).set_delay(0.15)
	if _score_label != null:
		_tween.tween_method(_set_counted_score, 0.0, float(score), COUNT_SEC).set_delay(0.15)


func _set_counted_score(value: float) -> void:
	if _score_label == null:
		return
	_score_label.text = _shown_score(roundi(value))


func _finish_intro() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if is_win():
		_star_row.reveal = 3.0
		if _score_label != null:
			_score_label.text = _shown_score(score)


func _find_next_level() -> int:
	var level_node: Shell.LevelsScript = Shell.levels()
	var save_node: Shell.SaveScript = Shell.saves()
	if level_node == null or save_node == null:
		return 0
	var candidate: int = level_number + 1
	if candidate > level_node.get_level_count():
		return 0
	if not level_node.has_level(candidate) or not save_node.is_unlocked(candidate):
		return 0
	return candidate


## Every level has a star. (A save from before levels 2-10 were added can win
## the last level with those never played.)
func _all_levels_won(last_level: int) -> bool:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node == null:
		return false
	for n: int in range(1, last_level + 1):
		if save_node.get_stars(n) <= 0:
			return false
	return true


func _no_next_text() -> String:
	var level_node: Shell.LevelsScript = Shell.levels()
	if level_node != null and not level_node.has_level(level_number + 1):
		return I18n.t("Level %d is not available yet. More levels are coming soon.") % (level_number + 1)
	return I18n.t("Level %d is still locked.") % (level_number + 1)


func _next_star_text() -> String:
	# The next star is a score threshold, or fewer pieces where stars count
	# pieces.
	if by_pieces:
		return ParCount.next_star_text(stars, int(par["best"])) if not par.is_empty() else ""
	if stars >= 3:
		return ""
	var key: String = "star_3" if stars == 2 else "star_2"
	var threshold: int = int(_number(summary, key, 0.0))
	if threshold <= 0:
		return ""
	return I18n.tn("%d of 3 stars. The next star needs %s point.", "%d of 3 stars. The next star needs %s points.", threshold) % [
		stars, Shell.format_score(threshold)]


func _name_of(n: int) -> String:
	var level_node: Shell.LevelsScript = Shell.levels()
	var meta: Dictionary = level_node.get_level_meta(n) if level_node != null else {}
	if not meta.has("name"):
		return I18n.t("Level %d") % n
	return I18n.t_data(str(meta["name"]))


func _level_title() -> String:
	var level_name: String = I18n.t_data(str(summary.get("level_name", "")))
	if level_name.is_empty():
		level_name = _name_of(level_number)
	return I18n.t("Level %d: %s") % [level_number, level_name]


## What explain_failure() needs to know of this level: the operators it
## gives and its entropy limits (left out, so the game defaults, when the
## level has no entropy block or cannot be read).
func _limits() -> Dictionary:
	var limits: Dictionary = {}
	var level_node: Shell.LevelsScript = Shell.levels()
	if level_node == null or not level_node.has_level(level_number):
		return limits
	var level: LevelData = level_node.load_level(level_number)
	if level == null:
		return limits
	limits["ops"] = AttemptAnalysis.stocked(level)
	if not level.entropy_enabled:
		return limits
	limits["equilibrium_min"] = level.equilibrium_min
	limits["equilibrium_max"] = level.equilibrium_max
	limits["overload_threshold"] = level.overload_threshold
	limits["stagnation_threshold"] = level.stagnation_threshold
	return limits


func _announcement() -> String:
	if is_win():
		var text: String = I18n.t("Level complete. %s. %s. %d of 3 stars.") % [_level_title(), _score_text(score), stars]
		if by_pieces:
			text = I18n.t("Level complete. %s. %d of 3 stars.") % [_level_title(), stars]
			for line: String in [ParCount.stars_text(int(par["used"]), int(par["best"])) if not par.is_empty() else "", _next_star_text()]:
				if not line.is_empty():
					text += " " + line
		if _next_button == null and level_number >= GameTypes.LEVEL_COUNT:
			text += " " + I18n.t("You have completed the final level.")
		if stars >= 3 and bool(analysis.get("full_score", false)) and not by_pieces:
			text += " " + I18n.t("Nothing to note.")
		elif _has_mistakes():
			text += " " + _mistakes_announcement()
		if _has_pattern():
			text += " " + _pattern_title()
		if _has_advice():
			text += " " + I18n.t(CARDS_HINT)
		return text
	var failure: Dictionary = explain_failure(outcome, summary, _limits())
	var parts: PackedStringArray = PackedStringArray([str(failure.get("heading", "")) + ".", _level_title() + ".", str(failure.get("lead", ""))])
	if _has_mistakes():
		parts.append(_mistakes_announcement())
		if _has_pattern():
			parts.append(_pattern_title())
		if _has_advice():
			parts.append(I18n.t(CARDS_HINT))
		return " ".join(parts)
	var reasons: Array = failure.get("heard", [])
	for reason: Variant in reasons:
		parts.append(str(reason))
	var tips: Array = failure.get("tips", [])
	for tip: Variant in tips:
		parts.append(str(tip))
	if _has_pattern():
		parts.append(_pattern_title())
	if _has_advice():
		parts.append(I18n.t(CARDS_HINT))
	return " ".join(parts)


## True when a mistake or the pattern shown has advice behind its card.
func _has_advice() -> bool:
	var mistakes: Array = analysis.get("mistakes", [])
	for mistake: Variant in mistakes:
		if mistake is Dictionary and not str((mistake as Dictionary).get("try", "")).is_empty():
			return true
	if _has_pattern():
		var pattern: Dictionary = analysis.get("pattern", {})
		return not str(pattern.get("change", "")).is_empty()
	return false


## "What happened, most costly first. 1: ... 2: ... And 2 more smaller
## mistakes." The titles only: the advice is behind each card.
func _mistakes_announcement() -> String:
	var parts: PackedStringArray = PackedStringArray([I18n.t("What happened, most costly first.")])
	var star_text: String = str(analysis.get("star_line", ""))
	if not star_text.is_empty():
		parts.append(star_text)
	var mistakes: Array = analysis.get("mistakes", [])
	for i: int in mistakes.size():
		parts.append("%d: %s" % [i + 1, mistake_title(mistakes[i])])
	var more_text: String = str(analysis.get("more_text", ""))
	if not more_text.is_empty():
		parts.append(more_text)
	return " ".join(parts)


## A right-to-left `text` with every operator's name and sign kept left to
## right, "Kin [+]" as the tray draws it: a Hebrew line turned them around
## (GameBoard.signed_written() does the same for the status line).
static func isolated_names(text: String) -> String:
	return RegEx.create_from_string("[A-Za-z]+ \\[[-+*/]\\]").sub(text, LTR_ISOLATE + "$0" + POP_ISOLATE, true)


## A label with a Theme type variation (UiStyle.LABEL_* / HEADER_*).
func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = isolated_names(text) if I18n.is_rtl() else text
	label.set_meta(META_PLAIN, text)
	label.theme_type_variation = variation
	# The language's paragraph direction, never AUTO (which follows the
	# first strong letter: a Hebrew note that opens with "O1" or a Latin name
	# was laid out left to right). The screen is rebuilt on a language change.
	label.text_direction = Control.TEXT_DIRECTION_RTL if I18n.is_rtl() else Control.TEXT_DIRECTION_LTR
	return label


## A label that wraps at the width it is given.
func _wrapped(text: String, variation: StringName) -> Label:
	var label: Label = _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	HeldText.watch(label)
	return label


## A small upper-case accent caption over a section of a tab page.
func _section_title(text: String, node_name: String) -> Label:
	var title: Label = _label(text, UiStyle.LABEL_CAPTION)
	title.name = node_name
	title.uppercase = true
	# A long translation wraps instead of widening the page: an unwrapped
	# caption sets the page's minimum width and pushes the tab bar past the
	# window, where its last tab is cut without an ellipsis.
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override(&"font_color", UiStyle.color(&"accent"))
	title.set_meta(&"accent_caption", true)
	return title


static func _score_text(value: int) -> String:
	return I18n.t("Score %s") % Shell.format_score(value)


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value)


## What a zone entry asked for at the end: its need (required + waiting
## marks, spec 15.29); an entry without "need" (older params) its required.
static func _zone_need(zone: Dictionary) -> int:
	return int(_number(zone, "need", _number(zone, "required", 0.0)))


## Numeric value of `source[key]`, `fallback` when missing or not a number.
static func _number(source: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = source.get(key, fallback)
	if value is int or value is float:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback


## The outcome column's width follows the window; then the buttons.
func _on_resized() -> void:
	_restyle()
	_arrange_buttons()


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	_restyle()
	for title: Node in find_children("*", "Label", true, false):
		if title.has_meta(&"accent_caption"):
			(title as Label).add_theme_color_override(&"font_color", UiStyle.color(&"accent"))
	_arrange_buttons()
	if key == Shell.SettingsScript.SETTING_REDUCED_MOTION and Shell.is_reduced_motion():
		_finish_intro()
		finish_flips()
		_step_key_hints(0.0)


func _on_next() -> void:
	if _next_level > 0:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": _next_level})


func _on_retry() -> void:
	Shell.go_to(Shell.SCREEN_GAME, {"level_number": level_number})


## Retry with the board marking where this attempt went wrong (plain data).
func _on_retry_with_mistakes() -> void:
	var markers: Array = analysis.get("markers", [])
	var params: Dictionary = {"level_number": level_number, "mistakes": markers.duplicate(true)}
	if not attempt_record.is_empty():
		# The markers' notes are in the language of this screen; the board
		# writes them again from the record after a language change.
		params["mistakes_record"] = attempt_record.duplicate(true)
		params["mistakes_language"] = String(I18n.language())
	Shell.go_to(Shell.SCREEN_GAME, params)
