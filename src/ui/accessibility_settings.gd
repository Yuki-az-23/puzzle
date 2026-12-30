extends Control
## Settings screen (spec 14.4, plus audio, controls and progress), laid out as
## one tab per category (visual style spec 4.6, owner decision 2026-11-17) in
## the Synth Console look (spec 15.15 / 15.16).
##
## Layout, top to bottom: the header (Back, the "Settings" title and a mono
## readout "03 / 06  SOUND"), the tab bar ("Tabs": one Button per tab,
## "<Name>Tab", with an LED that is lit on the selected tab), the page panel
## ("PagePanel": a chamfered panel with faint static scanlines and one
## ScrollContainer "Scroll" with follow_focus, which holds every tab page,
## "<Name>Section", only the selected one visible), and the footer (the status
## line and the key hint). At 1280x720 and 960x540, font scale 1.0, every
## tab but Controls fits without scrolling; Controls scrolls inside its page. Back and
## the tab bar never scroll away.
##
## Tabs (TABS; ids in this order):
##   display        High contrast, Font scale, Colour-blind mode (with the four
##                  particle types as the board draws them, Particle.draw_icon():
##                  glass beads in the current colours, the flat patterned
##                  shapes in high contrast; "ParticlePreview",
##                  beside the option, or above it at font scales over
##                  BINDING_WRAP_SCALE so the row fits a 960 px window),
##                  Language (spec 15.22): "LanguageRow" holds the seven flags of
##                  LanguagePicker in its row form. Each flag is a focus stop
##                  with its own ring and its own accessible name (the
##                  language's own name); Left/Right walk the flags (wrapping),
##                  Up/Down leave the row from any flag, Tab passes all seven;
##                  the active flag is the row's stop. Choosing a flag sets
##                  SettingsManager.language; Main reopens this screen in the
##                  new language and calls focus_language_picker().
##   display        also "ShowAllControlsToggle" (SettingsManager.show_all_controls,
##                  simpler start): the HUD controls that come by level
##                  (HudReveal.BY_LEVEL: Rewind, the score, ...) early;
##                  never Pulse and the others that follow the level's data.
##   motion         Reduced motion; Graphics (look port design section 5):
##                  "GraphicsOption" chooses Full (the default) or Light
##                  (SettingsManager.graphics, LookLevel.GRAPHICS_LEVELS);
##                  the player's Full also stops the automatic slow-frame
##                  switch for the launch (src/main/graphics_guard.gd), whose
##                  switch to Light this row then shows;
##                  Auto-pulse timer (spec 15.14, WCAG 2.2.1):
##                  "AutoPulseTimerOption" chooses how long the countdown of an
##                  auto-pulse level runs: Standard, Long (x2), Very long (x4)
##                  or Off (I pulse myself) (SettingsManager.auto_pulse_timer);
##                  Vibration (spec 15.18): "VibrationOption" chooses Off,
##                  Soft or Strong (SettingsManager.haptics) for a phone or a
##                  game controller. Beside it in the same row (below it at
##                  font scales over BINDING_WRAP_SCALE) the button
##                  "VibrationTestButton" ("Test") plays the pulse pattern
##                  once; it is shown only while something can vibrate (the
##                  Haptics node of Main says so; a controller plugged in or
##                  out updates it) and vibration is not Off; when it hides
##                  while it has focus, focus moves to the option. Both controls
##                  keep their own focus ring, as the row has two. On a
##                  touch device whose browser has no navigator.vibrate, with
##                  no controller (every iPhone and iPad browser;
##                  Haptics.browser_cannot_vibrate()), the option stays as it
##                  is, never disabled or hidden, and the row's help text,
##                  the option's description and tooltip and the status line
##                  after a choice say that this device's browser cannot
##                  vibrate (_vibration_help_text()). The Test button's
##                  status says the test was "sent", and what to check when
##                  nothing was felt: the game cannot know. It sits on
##                  this tab because it is a sensory setting like Reduced
##                  motion, and this tab has the room.
##   sound          Mute (AudioInit.user_muted), SFX volume and music volume
##                  (AudioManager). The three values are stored through
##                  SaveManager in the section "audio" (keys "muted",
##                  "sfx_volume", "music_volume"); Main applies them again at
##                  startup.
##   screen_reader  Screen-reader announcements, and a testing aid that shows
##                  every announcement as text on screen (shown only while
##                  announcements are on)
##   controls       (spec 15.9) one row per action of KeyBindings.ACTIONS
##                  showing its keys as keycaps (Keycap; the hidden "KeysLabel"
##                  keeps the same line as plain text), with four buttons:
##                    Change  press it, then press a key: that key replaces the
##                            action's keys
##                    Add     press it, then press a key: one more key
##                    Clear   removes the action's own keys (fixed keys stay)
##                    Reset   back to the default keys of that action
##                  and "Reset all controls" below them (press twice). While
##                  the screen waits for a key ("capture") every key press is
##                  taken by it: Escape cancels, any other key is offered to
##                  KeyBindings, which refuses reserved keys and keys another
##                  action uses; a refusal keeps the capture open. A click or
##                  tap anywhere else, losing focus, a tab switch, or Back also
##                  cancels. Each step is shown on the status line and
##                  announced ("Press a key for Rotate piece.", "Rotate
##                  piece is now Q."). The rows only call KeyBindings;
##                  saving and the InputMap follow from its `changed` signal
##                  (SettingsManager, GameEvents).
##   progress       Reset all stars and best scores, after a confirmation
##                  ("ResetConfirm"; leaving the tab closes it unanswered).
##                  Play data (spec 15.21): "Share play data"
##                  ("SharePlayDataOption": Off / Level counts only / Results only / Detailed,
##                  SettingsManager.share_play_data; choosing also answers the
##                  title screen's question) and "Delete my play data"
##                  ("DeletePlayDataButton", then "DeleteDataConfirm" with
##                  "CancelDeleteButton" / "ConfirmDeleteButton", the same
##                  pattern as the reset; at most one question is open).
##                  Confirming empties the queue and asks the server to delete
##                  the attempts of every tester id this browser sent
##                  (PlayTelemetry.delete_my_data(); the status line reports
##                  the answer, or that this browser has no record of data
##                  sent under a number (PlayTelemetry.deleted_sent_data()),
##                  and says that sharing goes on as chosen, and
##                  focus moves to the Share option). Both rows show on every
##                  platform; off the web they say that only the web version
##                  collects play data, and the delete button is disabled.
##                  Lowering the share level while a batch is on its way says
##                  that batch may still arrive. Reset progress also gives a
##                  new tester id (PlayTelemetry keeps the old one, so Delete
##                  still reaches its data) and sets the title's "Not now"
##                  count back to 0 (spec 15.37).
##                  Spec 15.28, 4.4: choosing Results only or Detailed while
##                  the 16-and-over answer is not "Yes" opens "AgeConfirm"
##                  below the row ("Are you 16 or older?", "AgeNoButton" /
##                  "AgeYesButton", focus on No; the pattern of the reset);
##                  the option shows the choice meanwhile. "Yes" stores the
##                  answer and the choice; "No" stores the answer and puts
##                  the option back (a player who was at Results only or
##                  Detailed is moved to Level counts only, and what this
##                  browser sent is deleted: SettingsManager, PlayTelemetry;
##                  when the server does not confirm that delete the status
##                  line says so and that it is tried again,
##                  PlayDataConsent.AGE_DELETE_FAILED). Escape is "No", as
##                  on the title's card (spec 15.28, 4.4); only another tab
##                  closes it unanswered: the option goes back and nothing
##                  is stored. After a "No" the two
##                  items carry the tooltip "For players aged 16 and over",
##                  the row's visible help says so too
##                  (PlayDataConsent.AGE_ONLY_NOTE, before the privacy
##                  link: touch has no tooltip),
##                  and picking one asks again (the owner's ruling: the
##                  answer can be given again; a disabled PopupMenu item
##                  cannot be pressed at all, so they stay enabled). Every
##                  stored choice stores play_data_terms and
##                  play_data_terms_seen = PlayReport.TERMS_VERSION first
##                  (this row and the title's card are the only places that
##                  store terms 2; the option allows picking the item already
##                  shown, so "Pick Detailed again" works, and a Detailed
##                  picked again tells PlayTelemetry.detailed_picked_again()).
##                  The row's help ends with
##                  PlayDataConsent.LINK_TEXT; at Detailed under older terms
##                  it says KEPT_EARLIER_DETAILED before it. The long help
##                  of both rows is one short paragraph per sentence under
##                  the title and its control (_add_row(), `paragraphs`); its
##                  spoken copy is one text.
##
## Every change applies at once. The accessibility values and the key
## bindings are stored by SettingsManager. The selected tab is remembered for
## the session (a static variable); the first opening shows Display.
##
## TOUCH PHONES (spec 15.23): while key hints are hidden (KeyHints: a touch
## phone with no key pressed yet) the Controls tab is hidden (its button,
## and select_tab() / Ctrl+Tab / the arrows skip it; a remembered Controls
## tab opens Display) and so is the key hint line (KeyHintCaps). Both come
## back with the first key press (KeyHints.changed). The tab numbers count
## the shown tabs (tab_position(): "Progress, tab 5 of 5"), and a tab
## button's tooltip is its name alone (its accessible description keeps the
## key instructions); other spoken texts do not change.
##
## setup(params): {return_to: StringName, return_params: Dictionary}. Back
## (the button, Escape, the system back request) navigates to `return_to`
## with `return_params`; without them it returns to the title screen.
##
## Public: select_tab(tab, focus_tab, announce) with a tab id or index,
## current_tab(), current_tab_index(), tab_count(), handle_back(),
## is_reset_confirmation_open(), is_delete_confirmation_open(),
## is_capturing_key(), capture_action(),
## cancel_key_capture(), key_hint_text(), key_hint_caps_text(),
## focus_language_picker(), focus_default() (the first control of the open
## tab, else its tab button).
##
## Language (spec 15.22): every text on this screen goes through I18n; key
## names (KeyBindings), the readout's numbers and the node names stay as they
## are. Tab names are TAB_TITLES (English keys). The screen is built once in
## the active language; a language change rebuilds it (Main).
##
## The header's title and readout never push the page wider: past their
## room (a long translation) they are cut with "..." and keep the whole text
## in their tooltips (_fit_header(); upright they wrap instead).
##
## UPRIGHT (spec 15.25, UiStyle.portrait_form(), read once when the screen
## is built; Main reopens it when the form changes and calls
## focus_default()): side margins SPACE_4 (16) instead of 48, slimmer page
## and row padding. The header flows (the title on its own line when it does
## not fit beside Back; title and readout wrap, never cut; a title whose
## longest word is wider than the header gets a smaller font, as far as the
## word needs, never below MIN_TEXT_PX, _fit_header_portrait()). The tab bar is a
## grid of PORTRAIT_TAB_COLUMNS (two lines of three; five tabs on a touch
## phone: three and two). That is only how it is drawn: for the keys it is
## ONE ROW, as in landscape and as every tab's spoken help says (Keys, below;
## _link_focus()). Left/Right go to the previous / next tab across the end of
## a drawn line and wrap at the two ends as on one line (right to left the
## lines are mirrored, so Right is always the tab drawn on the right, and
## Left from the leftmost tab of the first line goes on to the rightmost of
## the second); Down from any tab, of either line, enters the page, and Up
## from any tab reaches Back. Nothing of this changes what is drawn or what
## a finger does. Past a third of
## the view the tabs' text gets smaller until each word fits
## (_fit_tab_font()). A row whose control does not fit beside its text
## (_fit_row(): PORTRAIT_TEXT_MIN for the text plus the control's one-line
## width, _wanted_width()) puts the control under the text at the row's full
## width, and a wrapping button that stays beside the text keeps that
## one-line width (_hold_width()); option buttons and row buttons wrap their text, sliders shrink to
## PORTRAIT_SLIDER_MIN, binding buttons are two lines of two (their text
## gets smaller when a long translation would make the two columns wider
## than the row, _fit_binding_font()), and the
## language flags shrink to the row (_portrait_row_room()) and, when the
## seven at 44 px are wider than it, wrap into two lines (four and three;
## LanguagePicker, WRAPPED: Left/Right along a line, stopping at its ends,
## Up/Down between the lines and out of the row, Tab through all seven in
## reading order). The key hint
## sits at the end of the pages. The Reset progress and Delete my play data
## questions stack their buttons full width, Confirm above Cancel (the order
## of Up/Down and Tab; Left/Right still move between the two, as in
## landscape; the focus still opens on Cancel).
## SIDEWAYS (spec 15.35, amended 2026-12-03 and 2026-12-22: a touch phone
## held sideways, UiStyle.FORM_SIDEWAYS, laid out at its own size, 280-390 px
## high): the UPRIGHT build above (_portrait is true too), with what the low
## window needs.
## THE HEAD LINE: Back, the title and all shown tabs (five on a touch phone,
## six once a key brings the Controls tab back) share one line ("TabRow"),
## each tab as wide as its own name needs (tab_line(): the names on one line
## down to the caption type, else on two lines of text, whole words always).
## What does not fit gives way by its width (_head_fit(), _place_head(); the
## same window, font scale and language always give the same head):
## HEAD_TITLE, all of it, without the readout (the lit tab says it);
## HEAD_TABS, Back and the tabs, the title and the readout one small line
## over the page ("PageHead"), which opens at its first row (page_top(), the
## scroll bar shows that something is above; a page that scrolls by less
## than that line gets empty room at its end, _fill_page(), and one that
## shows whole shows the line too); HEAD_TWO_LINES, Back, the
## title and the readout on a line of their own over the tabs. In every one
## of them the shown tabs stand on one line (_tab_columns), a row for the keys
## whose two ends stop: Left/Right walk it and do not wrap, Up from the
## tabs reaches Back, Down enters the page, and on the head line the first
## tab's side toward Back reaches it (mirrored right to left, _link_focus()).
## The rows: the status line takes no room while it says nothing; a control
## is no wider than its words and keeps that width beside its text
## (_hold_width()), the colour-blind preview stands beside its option, and
## the help takes the rest of the row. So at 752x290 and font scale 1.0 a
## page opens with three whole rows.
## ONE FULL ROW (owner, 2026-12-04): a fixed header that leaves the page
## less than one full row (the open tab's first row, wholly in view as the
## page opens, page_short()) has failed. While the page is still short, two
## more things give way, one step a frame (the shared driver
## src/ui/give_way.gd, GiveWay), in the order of SIDEWAYS_STEPS, each kept:
## `gaps` (the screen's top and bottom margins go down to SPACE_1) and
## `page_scrolls` (the whole head, as HEAD_TWO_LINES, moves to the top of the
## page, so only a status line that says something stays fixed).
## page_scrolls is the one stated exception to "a full row on entry":
## nothing is fixed any more, the page opens at its top with Back in view
## (once a visit, _opened_at_top) and holds its first row whole once that
## head has scrolled away (Screen reader at 568x270, font 2.0: a 248 px row
## in a 280 px window). A change of font scale or contrast starts again from
## no step (GiveWay.restart()); a resize within the form keeps the steps
## taken, the scroll and the focus, and only adds steps while short (a
## browser toolbar), unless the view grew by more than GiveWay.REGROW_SHARE
## (GiveWay.resized()); another tab may take more steps (its first row),
## never fewer; side_steps() says which were taken, head_form() what stands
## on the head line.
## Spoken texts do not change with the form.
##
## WHERE A PAGE OPENS (every form): at its first row (page_top()), or, when
## the screen was opened again for a control of it (the flags, after a change
## of language), with that control in view. The focus is given before the
## rows have their width, and following it left the page in its middle on
## every phone held upright; so the page is put in its place once more when
## they have it (_place_page()).
##
## Compact layout (spec 15.16, a window below 1280x720): rows have SPACE_1
## padding top and bottom, the gap between rows is COMPACT_GAP and the page
## panel is slimmer (_apply_compact()), so Display fits 960x540 at font
## scale 1.0 without scrolling.
##
## Keys: Ctrl+Tab / Ctrl+Shift+Tab (and Ctrl+Page Down / Ctrl+Page Up) switch
## to the next / previous tab from anywhere and put the focus on that tab
## (matched through the InputMap; not named on screen on the web, where the
## browser keeps those keys: there the hint names Left/Right on the tab bar).
## Tab / Shift+Tab: the tab bar is a single stop (the selected tab), then
## every control of the open page, then Back, so Tab alone reaches every
## setting of the chosen page.
## THE TAB BAR IS ONE ROW FOR THE KEYS, however it is drawn (one line, or
## upright two): what a tab's accessibility description says is the
## contract. Left/Right move along the tabs in their order (wrapping; not
## sideways, see THE HEAD LINE) and select the focused tab; Down from any
## tab enters the page and Up from any tab reaches Back. In a page Up/Down
## move between the settings (Up from the first one returns to the tab bar,
## Down from the last one reaches Back), Left/Right change a slider or move
## along the buttons of a controls row, Enter or Space toggles or opens,
## Escape goes back (or cancels a key capture, or closes the reset
## or delete confirmation when it is open). W A S D, or whatever the player bound, work
## like the arrows; the hint at the bottom names the current keys as keycaps
## ("KeyHintCaps"; the hidden "KeyHint" keeps it as plain text). Above font
## scale 1.3 the hint moves from the footer to the end of the scrolled page,
## so the settings keep the height. Focus that
## lands in a hidden page by code (a test, a press) selects that page's tab.
##
## Screen readers: every tab button is named "Display, tab 1 of 6, selected";
## a tab switch announces the tab and the rows it holds. Every control keeps
## an accessibility_name and an accessibility_description.
##
## Look: sizes come from UiStyle.TYPE_SCALE steps and colours from UiStyle
## tokens (through the Shell kit of main.gd, which reads the same tokens).
## The selected tab's LED breathes slowly with UiStyle.glow_level(); it holds
## still under reduced motion and has no halo in high contrast.

const Shell := preload("res://src/main/main.gd")
## The most of the header's width the tab readout ("03 / 06  SOUND") takes
## before it is cut with "..." (_fit_header()).
const HEADER_READOUT_SHARE: float = 0.45
## caption_place(): a line this wide, in heights of the caption's type (some 22
## letters), is enough by itself.
const CAPTION_LINE_EMS: float = 13.0
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Particle := preload("res://src/particles/particle.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const HapticsPlan := preload("res://src/systems/haptics_plan.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const Haptics := preload("res://src/systems/haptics.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const PlayTelemetry := preload("res://src/systems/play_telemetry.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const I18n := preload("res://src/systems/i18n.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const GiveWay := preload("res://src/ui/give_way.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")

## The names on the tabs, in TABS order (English; shown through I18n).
const TAB_TITLES: Array[String] = ["Display", "Motion & time", "Sound", "Screen reader", "Controls", "Progress"]
## The tabs in order: id, the name on the tab, the node name stem
## ("<node>Tab" button, "<node>Section" page).
const TABS: Array[Dictionary] = [
	{"id": &"display", "title": TAB_TITLES[0], "node": "Display"},
	{"id": &"motion", "title": TAB_TITLES[1], "node": "Motion"},
	{"id": &"sound", "title": TAB_TITLES[2], "node": "Sound"},
	{"id": &"screen_reader", "title": TAB_TITLES[3], "node": "ScreenReader"},
	{"id": &"controls", "title": TAB_TITLES[4], "node": "Controls"},
	{"id": &"progress", "title": TAB_TITLES[5], "node": "Progress"},
]
const TAB_DISPLAY: int = 0
const TAB_MOTION: int = 1
const TAB_SOUND: int = 2
const TAB_SCREEN_READER: int = 3
const TAB_CONTROLS: int = 4
const TAB_PROGRESS: int = 5
## A tab announcement lists its rows up to this many, else counts them.
const ANNOUNCE_ROWS_MAX: int = 4
## SIDEWAYS, ONE FULL ROW (see the header): what gives way, in order.
const SIDE_GAPS: StringName = &"gaps"
const SIDE_PAGE_SCROLLS: StringName = &"page_scrolls"
const SIDEWAYS_STEPS: Array[StringName] = [SIDE_GAPS, SIDE_PAGE_SCROLLS]
## WHERE A PAGE OPENS (see the header): the frames in which the rows of a
## page that opens take their width (sideways it may last longer: _give says
## when they have).
const OPEN_FRAMES: int = 6
## SIDEWAYS, THE HEAD LINE (see the header): what stands on it.
const HEAD_TITLE: StringName = &"title"
const HEAD_TABS: StringName = &"tabs"
const HEAD_TWO_LINES: StringName = &"two_lines"
## The most a tab whose name takes two lines is high (px at font scale 1.0;
## one line is UiStyle.SIZE_TAB).
const HEAD_LINE_MAX: int = 48

const CONTROL_WIDTH: float = 240.0
## Portrait (spec 15.25): the least width, at font scale 1.0, a row's title
## and explanation keep beside its control; with less the control goes under
## the text, full width (_fit_row()).
const PORTRAIT_TEXT_MIN: int = 150
## Portrait: the tab bar's tabs per line (two lines of three).
const PORTRAIT_TAB_COLUMNS: int = 3
## Portrait: the narrowest a slider gets under its text (px).
const PORTRAIT_SLIDER_MIN: float = 120.0
## Portrait: px kept free beside a row's widest content (_portrait_row_room()).
const PORTRAIT_ROOM_SLACK: float = 2.0
## The colour-blind preview: px per particle type, and the bead's body radius
## as a share of it (12 px and more, so the bead shows all of itself:
## Particle.bead_detail()).
const PREVIEW_CELL: float = 34.0
const PREVIEW_RADIUS: float = 0.36
const SWITCH_SIZE: Vector2 = Vector2(52.0, 28.0)
const SWITCH_ICONS: Array[StringName] = [
	&"checked", &"unchecked", &"checked_disabled", &"unchecked_disabled",
	&"checked_mirrored", &"unchecked_mirrored", &"checked_disabled_mirrored", &"unchecked_disabled_mirrored",
]
const ANNOUNCER_GROUP: StringName = &"sr_announcer"
## The buttons of a controls row stand in one line up to this font scale and
## in two lines above it.
const BINDING_WRAP_SCALE: float = 1.3
## %s is the space bar's name in the active language (KeyBindings.key_label()).
const CONTROLS_HELP: String = "Choose Change, then press the new key. Escape cancels. The arrow keys, Enter, %s and Escape always work and cannot be given to another action. Tab, F1 and F2 are reserved."
const COLOR_BLIND_LABELS: Dictionary = {
	&"off": "Off",
	&"deuteranopia": "Deuteranopia",
	&"protanopia": "Protanopia",
	&"tritanopia": "Tritanopia",
}
## Row metadata: a controls row (its own active look; its buttons keep their
## focus rings).
const META_BINDING_ROW: StringName = &"settings_binding_row"
## Button metadata, portrait: its landscape minimum width (_portrait_button()).
const META_WANTED: StringName = &"settings_wanted_width"
## Portrait: on a RowBox, the width at which it last went beside its text
## (_fit_row()).
const META_SIDE_WIDTH: StringName = &"settings_side_width"
## The Share play data choices, in the order of PlayReport.DETAIL_LEVELS.
const SHARE_LABELS: Array[String] = ["Off", "Level counts only", "Results only", "Detailed"]
const SHARE_HELP: String = "What the web version sends to the test server. Level counts only: one added to a shared tally for each finished level (level, win or which loss, stars, first win, game version, day), with no number and nothing to trace back to you. Results only: the level counts, plus each level's result (win or which loss, stars, score, chaos, particles lost), waves played, tries, hints, rewinds, times, when you finished, the game version and your browser type, under a random tester number, never linked to a sign-up. Detailed: the same as results only, plus what you placed on each wave and what each wave collected and lost, and everything you do on the board in each try: every operator you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show or hide your mistakes, each time you open Settings and each change of language or of upright or landscape, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, the small layout, text size, whether the device is touch only, reduced motion and the timer setting. A try you leave for the menu is sent too. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use."
const SHARE_HELP_DESKTOP: String = "Only the web version sends play data. There it sends nothing, level counts only, your results, or also everything you do on the board with its time."
## The Share row's help at Detailed under terms older than PlayReport.TERMS_VERSION.
const KEPT_EARLIER_DETAILED: String = "You kept the earlier Detailed. Pick Detailed again to add the new data."
## Said after a delete too: a delete stops the link until Detailed is picked again.
const DELETE_RELINK: String = "Your new play data is not linked to your sign-up until you pick Detailed again."
## Ends with DELETE_RELINK (one literal, so it is one catalog key).
const DELETE_HELP: String = "Deletes everything this browser sent to the test server and starts a new tester number. Sharing stays as chosen above. Level counts carry no number, so they cannot be found or deleted. What was already added to the published totals carries no number either and cannot be taken out. Your new play data is not linked to your sign-up until you pick Detailed again."
const DELETE_HELP_DESKTOP: String = "Only the web version collects play data; nothing was collected here."
const RESET_CANCELLED: String = "Reset cancelled. Your progress is unchanged."
const DELETE_CANCELLED: String = "Nothing was deleted."


## A "really?" question under a button: the panel with its text and the
## Cancel / Yes buttons. At most one is open at a time.
class Confirmation:
	extends RefCounted
	## The button that opens it (the question sits below its row).
	var owner: Button = null
	var panel: PanelContainer = null
	var label: Label = null
	var cancel: Button = null
	var confirm: Button = null
	## Said when it closes unanswered.
	var cancelled_text: String = ""

	func is_open() -> bool:
		return panel != null and panel.visible

## The tab selected last in this session (opening the screen again shows it).
static var _remembered_tab: int = 0

## Screen that Back returns to.
var return_to: StringName = Shell.SCREEN_TITLE
## Params that screen is opened with.
var return_params: Dictionary = {}

var _back_button: Button = null
var _title: Label = null
var _readout: Label = null
var _scroll: ScrollContainer = null
var _page_panel: PanelContainer = null
var _status_label: Label = null

## Index into TABS of the selected tab.
var _tab: int = 0
## One Button per tab, in TABS order.
var _tab_buttons: Array[Button] = []
## One page (VBoxContainer "<Name>Section") per tab, in TABS order.
var _pages: Array[VBoxContainer] = []
## The focusable setting controls of each page, top to bottom.
var _page_controls: Array = []
## The row titles of each page, for the tab announcement.
var _page_titles: Array = []
## Index of the page the _build_* functions are filling.
var _building: int = 0
## Every setting row (PanelContainer), for styling.
var _rows: Array[PanelContainer] = []
## Portrait: RowBox instance id -> the width at which the row went beside
## its text and then had to go under it again (the page's scroll bar came
## and narrowed it). _fit_row() keeps such a row under its text at that
## width; a new screen size (_on_resized()) and a settings or font change
## (_on_setting_changed()) forget them.
var _row_side_failed: Dictionary = {}
## Controls that show focus through their row's ring, not their own.
var _ring_on_row: Array[Control] = []

var _high_contrast: CheckButton = null
var _font_slider: HSlider = null
var _font_value: Label = null
var _reduced_motion: CheckButton = null
## "Show controls early" toggle (Display tab; simpler start).
var _show_all: CheckButton = null
var _color_blind: OptionButton = null
## Auto-pulse timer choice, in WaveClock.TIMER_MODES order.
var _auto_pulse_timer: OptionButton = null
## Graphics level, in LookLevel.GRAPHICS_LEVELS order.
var _graphics: OptionButton = null
## Vibration strength, in HapticsPlan.LEVELS order.
var _vibration: OptionButton = null
var _vibration_test: Button = null
var _vibration_box: BoxContainer = null
## The Vibration row's help line: it says so when the browser cannot vibrate.
var _vibration_help: Label = null
var _preview: Control = null
## The particle preview and the colour-blind option: side by side, or the
## preview above the option at large text (_apply_settings()).
var _color_blind_box: BoxContainer = null
var _sr_toggle: CheckButton = null
var _toast_toggle: CheckButton = null
var _toast_row: PanelContainer = null
var _mute_toggle: CheckButton = null
var _sfx_slider: HSlider = null
var _sfx_value: Label = null
var _music_slider: HSlider = null
var _music_value: Label = null
var _reset_button: Button = null
var _confirm_panel: PanelContainer = null
var _confirm_label: Label = null
var _cancel_button: Button = null
var _confirm_button: Button = null
var _reset_confirmation: Confirmation = null
var _share_option: OptionButton = null
var _delete_button: Button = null
var _delete_confirmation: Confirmation = null
## The age question under the Share row (spec 15.28, 4.4), and the item
## waiting for its answer (-1: none).
var _age_confirmation: Confirmation = null
var _age_pending: int = -1
var _share_help_label: Label = null
## The Language row (Display tab): seven flags (LanguagePicker, row form).
var _language_picker: LanguagePicker = null

## The controls rows, in the order of KeyBindings.ACTIONS.
var _binding_rows: Array[BindingRow] = []
var _key_hint: Label = null
## _key_hint as the player sees it, with keycaps (key_hint_caps_text()).
var _key_hint_caps: RichTextLabel = null
## Where the key hint sits at normal text sizes (the footer), and where it
## moves at large ones (the end of the scrolled pages).
var _footer: VBoxContainer = null
## caption_place(): what it was found for, what was
## found ([the place, its lines]) and the lines of the last one asked for.
var _caption_key: int = 0
var _caption_found: Array = [Rect2(), 2]
var _caption_lines: int = 2
var _pages_stack: VBoxContainer = null
var _reset_keys_button: Button = null
## True after the first press of "Reset all controls" (the second confirms).
var _reset_keys_armed: bool = false
## The action a key is being captured for (&"" = no capture).
var _capture_action: StringName = &""
## The capture adds a key (Add) instead of replacing the keys (Change).
var _capture_adding: bool = false
## The button that started the capture; pressing it again cancels.
var _capture_button: Button = null
## True while a slider is being dragged with the pointer.
var _dragging: bool = false
## Transparent icon that reserves the space of the hand-drawn switch.
var _switch_icon: ImageTexture = null
## The compact layout (spec 15.16): the window is smaller than 1280x720.
var _compact: bool = false
## The portrait form (spec 15.25), read once in _ready(): a flip reopens the
## screen (Main).
var _portrait: bool = false
## The sideways phone form (spec 15.35, amended 2026-12-03), read once in
## _ready(); it takes the upright rules too (_portrait is true), with every
## tab on one line.
var _sideways: bool = false
## SIDEWAYS, THE HEAD LINE: what stands on it now (HEAD_TITLE, HEAD_TABS or
## HEAD_TWO_LINES).
var _head_form: StringName = &""
## The tab bar's tabs per line in the grid: PORTRAIT_TAB_COLUMNS upright,
## the shown tabs sideways (_shown_tab_count()).
var _tab_columns: int = PORTRAIT_TAB_COLUMNS
## The tab bar: an HFlowContainer, or in portrait a GridContainer of
## _tab_columns columns (how it is drawn; the keys take it as one row).
var _tabs_bar: Container = null
## SIDEWAYS, ONE FULL ROW: the steps taken (SIDEWAYS_STEPS), and the parts
## that THE HEAD LINE and the steps move.
var _give: GiveWay = null
## The view the steps were fitted to (GiveWay.resized()), and whether the
## page was opened at its top for page_scrolls (once a visit).
var _side_view: Vector2 = Vector2.ZERO
var _opened_at_top: bool = false
## The page opens at its first row once the fit has settled (the title over
## the page; set on entry and by another tab, _on_side_settled()).
var _open_at_row: bool = true
## The frames left in which an opening page is put in its place
## (_open_in_place()).
var _open_frames: int = 0
var _margin: MarginContainer = null
var _layout: VBoxContainer = null
var _header: Container = null
var _deck: VBoxContainer = null
var _tab_row: HBoxContainer = null
var _page_head: VBoxContainer = null
var _head_text: HFlowContainer = null
## The margins round the pages (_fill_page() gives it its lower one).
var _page_margin: MarginContainer = null


func setup(params: Dictionary) -> void:
	var target: Variant = params.get("return_to", Shell.SCREEN_TITLE)
	if target is StringName or target is String:
		var id: StringName = StringName(str(target))
		if Shell.SCREEN_SCENES.has(id) and id != Shell.SCREEN_SETTINGS:
			return_to = id
	var given: Variant = params.get("return_params", {})
	if given is Dictionary:
		return_params = given


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# SRAnnouncer.PLACE_GROUP: caption_place().
	add_to_group(&"caption_place")
	_tab = clampi(_remembered_tab, 0, TABS.size() - 1)
	if not tab_shown(_tab):
		_tab = TAB_DISPLAY
	_sideways = UiStyle.form() == UiStyle.FORM_SIDEWAYS
	_portrait = UiStyle.portrait_form() or _sideways
	if _sideways:
		_give = GiveWay.new(self, SIDEWAYS_STEPS, page_short, _apply_side_step, _on_side_settled)
	_tab_columns = _shown_tab_count() if _sideways else PORTRAIT_TAB_COLUMNS
	_build()
	# A finger scrolls a page from a row, a button or across a slider too
	# (self: sideways the head can move into the page).
	FingerScroll.open(_scroll, self)
	_show_page(_tab)
	_sync()
	_apply_settings()
	resized.connect(_on_resized)
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.progress_changed.connect(_update_reset_texts)
	_bindings().changed.connect(_on_bindings_changed)
	(KeyHints.shared() as KeyHints).changed.connect(_on_key_hints_changed)
	_apply_key_hints()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	if _sideways:
		_side_view = size if size.x >= 1.0 else get_viewport_rect().size
		_give.restart()
	_open_in_place()
	focus_default()
	Shell.announce(I18n.t("Settings. %s %s") % [_tab_announcement(_tab), key_hint_text()])


## Where a caption lies on this screen, in the window's coordinates
## (SRAnnouncer, A PLACE OF ITS OWN): on the footer, whose status line writes
## what the caption says; a box at the window's end lay half over it. Where that
## box would reach a control over the footer (most phones: the footer is lower
## than a caption, or has no height), on the text of a row (_free_text()), else
## on the best place where nothing is pressed (SRAnnouncer.free_place()), for
## caption_lines() lines.
func caption_place() -> Rect2:
	_caption_lines = Shell.SrAnnouncer.CAPTION_LINES
	if _footer == null or not _footer.is_visible_in_tree():
		return Rect2()
	var taken: Array[Rect2] = _pressed_places()
	if _status_label.is_visible_in_tree() and not _status_label.text.is_empty():
		# Not half over the status line either.
		taken.append(_status_label.get_global_rect())
	var view: Vector2 = get_viewport_rect().size
	var heights: Array[float] = [Shell.SrAnnouncer.box_height_most(1), Shell.SrAnnouncer.box_height_most()]
	var key: int = hash([taken, view, heights, _scroll.scroll_vertical, _tab, is_layout_rtl()])
	if key != _caption_key:
		_caption_key = key
		_caption_found = _find_caption_place(taken, view, heights)
	_caption_lines = _caption_found[1]
	return _caption_found[0]


## The lines a caption has on caption_place() (SRAnnouncer): one where two
## would reach a control.
func caption_lines() -> int:
	return _caption_lines


## caption_place(), looked for: [the place, its lines].
func _find_caption_place(taken: Array[Rect2], view: Vector2, heights: Array[float]) -> Array:
	var line: Rect2 = _footer.get_global_rect()
	var text: Rect2 = _free_text()
	var page: Rect2 = _scroll.get_global_rect()
	var area: Rect2 = Rect2(page.position.x, Shell.SrAnnouncer.CAPTION_TOP, page.size.x, view.y - 2.0 * Shell.SrAnnouncer.CAPTION_TOP)
	var pressed: Array[Rect2] = _pressed_places()
	# On the footer one line is enough where it holds a few words; in larger type
	# two lines anywhere come before one, which has two or three words.
	if not _caption_fits(line, heights[-1], pressed, view) and line.size.x >= CAPTION_LINE_EMS * UiStyle.type_px(Shell.SrAnnouncer.CAPTION_TYPE) \
			and _caption_fits(line, heights[0], pressed, view):
		return [line, 1]
	for lines: int in range(heights.size(), 0, -1):
		# On the footer it covers the status line whole, which says the same.
		if _caption_fits(line, heights[lines - 1], pressed, view):
			return [line, lines]
		if _caption_fits(text, heights[lines - 1], taken, view):
			return [text, lines]
		var free: Array = Shell.SrAnnouncer.free_place(area, taken, heights, false, lines)
		if (free[0] as Rect2).has_area():
			return free
	return [Rect2(), heights.size()]


## A caption `high` px high on `place` touches none of `taken`.
func _caption_fits(place: Rect2, high: float, taken: Array[Rect2], view: Vector2) -> bool:
	var box: Rect2 = Shell.SrAnnouncer.box_on_place(place, high, view)
	return Shell.SrAnnouncer.is_place(place) and not taken.any(func(other: Rect2) -> bool: return other.intersects(box))


## The widest text column of a row of the open tab that is whole on screen, from
## the row's edge to its control, the lowest of equals; where a caption is higher
## than the row it stays inside the page, off the tabs over it, and keeps clear of
## the controls of the rows beside it as well.
## Where no row is whole (large type on a low phone) the part that
## shows counts. Rect2() where every row has its control under its text.
func _free_text() -> Rect2:
	var page: Rect2 = _scroll.get_global_rect()
	var pressed: Array[Rect2] = _pressed_places()
	var shown: Array[PanelContainer] = _rows.filter(func(row: PanelContainer) -> bool: return row.is_visible_in_tree() and row.get_global_rect().intersects(page))
	var whole: Array[PanelContainer] = shown.filter(func(row: PanelContainer) -> bool: return page.grow(1.0).encloses(row.get_global_rect()))
	var best: Rect2 = Rect2()
	for row: PanelContainer in shown if whole.is_empty() else whole:
		var free: Rect2 = row.get_global_rect().intersection(page)
		var texts: Rect2 = (row.find_child("RowTitle", true, false).get_parent() as Control).get_global_rect()
		var over: float = maxf(0.0, (Shell.SrAnnouncer.box_height_most() - free.size.y) * 0.5)
		free.position.y = clampf(free.position.y, page.position.y + over, maxf(page.position.y + over, page.end.y - free.size.y - over))
		var left: float = texts.position.x if is_layout_rtl() else free.position.x
		var right: float = free.end.x if is_layout_rtl() else texts.end.x
		for other: Rect2 in pressed:
			if other.intersects(free.grow_individual(0.0, over, 0.0, over)):
				if is_layout_rtl():
					left = maxf(left, other.end.x)
				else:
					right = minf(right, other.position.x)
		if right - left >= best.size.x - 0.5:
			best = Rect2(left, free.position.y, maxf(0.0, right - left), free.size.y)
	return best


## Where the screen is pressed, as far as it shows: the open tab's controls, the
## tabs and Back.
func _pressed_places() -> Array[Rect2]:
	var page: Rect2 = _scroll.get_global_rect()
	var pressed: Array[Rect2] = []
	for control: Control in _pages[_tab].find_children("*", "Control", true, false) + (_tab_buttons as Array) + [_back_button]:
		if control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree():
			continue
		var shown: Rect2 = control.get_global_rect()
		if _scroll.is_ancestor_of(control):
			shown = shown.intersection(page)
		if shown.has_area():
			pressed.append(shown)
	return pressed


## The screen's default focus: the first setting of the open tab, else its
## tab button (also after a layout flip reopened the screen, Main).
func focus_default() -> void:
	if _tab_buttons.is_empty():
		return
	var first: Control = _first_control(_tab)
	Shell.focus_silently(first if first != null else _tab_buttons[_tab])


func _process(_delta: float) -> void:
	# Only the lit LED of the selected tab breathes (one small redraw).
	if _tab >= 0 and _tab < _tab_buttons.size():
		_tab_buttons[_tab].queue_redraw()
	if _open_frames > 0:
		_open_frames -= 1
		_place_page()
		if _open_frames == 0:
			_update_processing()


func _input(event: InputEvent) -> void:
	if not is_capturing_key():
		_tab_shortcut(event)
		return
	# While a key is being captured nothing else may act on the keyboard.
	if event is InputEventKey:
		var key: InputEventKey = event
		get_viewport().set_input_as_handled()
		if not key.pressed or key.echo:
			return
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if code == KEY_ESCAPE:
			cancel_key_capture()
		else:
			_capture_key(code)
	elif event is InputEventAction:
		# Synthetic actions (touch buttons, tests): only "cancel" means something.
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"ui_cancel"):
			cancel_key_capture()
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		# A press anywhere else ends the capture; the press itself still acts.
		# On the capturing button it is left to the button, which cancels.
		if not event.is_pressed():
			return
		var at: Vector2 = Vector2.ZERO
		if event is InputEventMouseButton:
			at = (event as InputEventMouseButton).position
		else:
			at = (event as InputEventScreenTouch).position
		if _capture_button == null or not _capture_button.get_global_rect().has_point(at):
			cancel_key_capture()


## Ctrl+Tab / Ctrl+Shift+Tab, Ctrl+Page Down / Ctrl+Page Up: next / previous
## tab. Taken before the GUI, so Tab does not also move the focus. Matched
## through the InputMap (ui_focus_next / ui_focus_prev / ui_page_down /
## ui_page_up with Ctrl held), like the result screen.
func _tab_shortcut(event: InputEvent) -> void:
	var with_mods: InputEventWithModifiers = event as InputEventWithModifiers
	if with_mods == null or not with_mods.ctrl_pressed or with_mods.alt_pressed or with_mods.meta_pressed:
		return
	var step: int = 0
	if event.is_action_pressed(&"ui_focus_prev", true, false):
		step = -1
	elif event.is_action_pressed(&"ui_focus_next", true, false):
		step = -1 if with_mods.shift_pressed else 1
	elif event.is_action_pressed(&"ui_page_down", true, false):
		step = 1
	elif event.is_action_pressed(&"ui_page_up", true, false):
		step = -1
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	select_tab(_next_shown_tab(_tab, step), true, true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		handle_back()


## Back / Escape: cancels a key capture or closes the reset confirmation when
## one is open, otherwise returns to the screen the settings were opened from.
func handle_back() -> bool:
	if is_capturing_key():
		cancel_key_capture()
		return true
	var open: Confirmation = _open_confirmation()
	if open == _age_confirmation and open != null:
		# Spec 15.28, 4.4: Escape is "No", here as on the title's card.
		_on_age_answered(false)
		return true
	if open != null:
		_close_confirmation(open, open.cancelled_text)
		return true
	Shell.flush_saves()
	Shell.go_to(return_to, return_params)
	return true


## True while the "really reset?" question is shown.
func is_reset_confirmation_open() -> bool:
	return _reset_confirmation != null and _reset_confirmation.is_open()


## True while the "really delete my play data?" question is shown.
func is_delete_confirmation_open() -> bool:
	return _delete_confirmation != null and _delete_confirmation.is_open()


## The open question, or null.
func _open_confirmation() -> Confirmation:
	for confirmation: Confirmation in [_reset_confirmation, _delete_confirmation, _age_confirmation]:
		if confirmation != null and confirmation.is_open():
			return confirmation
	return null


# ----------------------------------------------------------------------------
# Tabs
# ----------------------------------------------------------------------------

## Number of tabs.
func tab_count() -> int:
	return TABS.size()


## Index into TABS of the selected tab.
func current_tab_index() -> int:
	return _tab


## Id of the selected tab (&"display", &"controls", ...).
func current_tab() -> StringName:
	return TABS[_tab]["id"]


## Selects a tab by id (StringName) or index (int, wrapping). `focus_tab`
## moves the keyboard focus to its tab button; `announce` says the tab and
## its rows. Leaving the Progress tab closes an open reset question
## unanswered; a key capture is cancelled. Returns false for an unknown id.
func select_tab(tab: Variant, focus_tab: bool = false, announce: bool = false) -> bool:
	var index: int = -1
	if tab is int:
		index = wrapi(tab, 0, TABS.size())
	elif tab is StringName or tab is String:
		for i: int in TABS.size():
			if TABS[i]["id"] == StringName(str(tab)):
				index = i
	if index < 0 or not tab_shown(index):
		return false
	if index != _tab:
		if is_capturing_key():
			cancel_key_capture()
		var open: Confirmation = _open_confirmation()
		if open != null:
			open.panel.visible = false
			_status_label.text = open.cancelled_text
			_status_room()
			if open == _age_confirmation:
				_age_pending = -1
				_sync()
		_show_page(index)
		_link_focus()
		if _scroll != null:
			_scroll.scroll_vertical = page_top()
			_open_at_row = true
	if focus_tab and not _tab_buttons[index].has_focus():
		_tab_buttons[index].grab_focus()
	if announce:
		Shell.announce(_tab_announcement(index))
	return true


## False for the Controls tab while key hints are hidden (TOUCH PHONES).
func tab_shown(index: int) -> bool:
	return index != TAB_CONTROLS or Keycap.hints_shown()


## Where tab `index` stands in the tab bar as the player sees it:
## Vector2i(position from 1, number of tabs), counting only shown tabs
## (tab_shown()), so the names, the announcements and the readout say
## "tab 5 of 5" for Progress while Controls is hidden (TOUCH PHONES).
func tab_position(index: int) -> Vector2i:
	var place: int = 0
	var count: int = 0
	for i: int in TABS.size():
		if not tab_shown(i):
			continue
		count += 1
		if i <= index:
			place = count
	return Vector2i(maxi(1, place), maxi(1, count))


## How many tabs are shown (tab_shown()).
func _shown_tab_count() -> int:
	return tab_position(0).y


## The tab `step` (+1 / -1) from `from`, wrapping, skipping hidden tabs.
func _next_shown_tab(from: int, step: int) -> int:
	var index: int = from
	for i: int in TABS.size():
		index = wrapi(index + step, 0, TABS.size())
		if tab_shown(index):
			return index
	return from


## Shows or hides what names keys: the Controls tab and the key hint line
## (TOUCH PHONES in the header). Leaves a Controls tab that is hidden.
func _apply_key_hints() -> void:
	var shown: bool = Keycap.hints_shown()
	if _key_hint_caps != null:
		_key_hint_caps.visible = shown
	if _tab_buttons.size() > TAB_CONTROLS:
		_tab_buttons[TAB_CONTROLS].visible = shown
	if _sideways:
		# Sideways every shown tab stays on the one line.
		_tab_columns = _shown_tab_count()
		var grid: GridContainer = _tabs_bar as GridContainer
		if grid != null and grid.columns != _tab_columns:
			grid.columns = _tab_columns
			_place_head()
	if not tab_shown(_tab):
		var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		var focused: bool = owner != null and (owner == _tab_buttons[_tab] or _pages[_tab].is_ancestor_of(owner))
		_show_page(TAB_DISPLAY)
		if focused:
			_tab_buttons[TAB_DISPLAY].grab_focus()
	_link_focus()


## Key hints came back (a key pressed on a touch phone) or went.
func _on_key_hints_changed() -> void:
	_apply_key_hints()
	_update_texts()


## Shows page `index`, hides the others, and updates the tab buttons.
func _show_page(index: int) -> void:
	_tab = index
	_remembered_tab = index
	for i: int in _pages.size():
		_pages[i].visible = i == index
	for i: int in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == index)
		_tab_buttons[i].queue_redraw()
	_update_tab_texts()
	_update_processing()
	if _sideways:
		# Another tab's first row may need more of the page (ONE FULL ROW).
		_give.measure_new_page()


## Frames are needed by the breathing LED, unless it holds still, and by a
## page that is being put in its place (_open_in_place()).
func _update_processing() -> void:
	set_process(_open_frames > 0 or not (UiStyle.reduced_motion() or UiStyle.high_contrast()))


## The page is put where it opens in each of the next frames (_place_page()).
func _open_in_place() -> void:
	_open_frames = OPEN_FRAMES
	_update_processing()


func _update_tab_texts() -> void:
	var sideways: String = _bindings().pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT)
	var down: String = _bindings().describe(KeyBindings.MOVE_DOWN)
	for i: int in _tab_buttons.size():
		var button: Button = _tab_buttons[i]
		var selected: bool = i == _tab
		var at: Vector2i = tab_position(i)
		if selected:
			button.accessibility_name = I18n.t("%s, tab %d of %d, selected") % [_tab_title(i), at.x, at.y]
		else:
			button.accessibility_name = I18n.t("%s, tab %d of %d") % [_tab_title(i), at.x, at.y]
		button.accessibility_description = I18n.t("%s move along the tabs. %s or Tab enters the page.") % [sideways, down]
		if tab_shortcut_shown():
			button.accessibility_description += " " + I18n.t("Ctrl+Tab and Ctrl+Shift+Tab switch tabs from anywhere.")
		# The hover tooltip is the key instructions; while key hints are
		# hidden (a touch phone, spec 15.23) it is the tab's name only. The
		# description keeps the keys for screen readers.
		button.tooltip_text = button.accessibility_description if Keycap.hints_shown() else _tab_title(i)
	if _readout != null:
		_readout.text = _readout_text(_tab)
		_readout.tooltip_text = _readout.text
		_fit_header()


## The header's readout while the tab `index` is open: "03 / 05  SOUND".
func _readout_text(index: int) -> String:
	var at: Vector2i = tab_position(index)
	return "%02d / %02d  %s" % [at.x, at.y, _tab_title(index).to_upper()]


## The width the readout needs for its longest text among the shown tabs, on
## one line at the font size `px`.
func _readout_longest(px: int) -> float:
	var face: Font = _readout.get_theme_font(&"font")
	var longest: float = 0.0
	for i: int in TABS.size():
		if tab_shown(i):
			longest = maxf(longest, ceilf(face.get_string_size(_readout_text(i), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0)
	return longest


## The width `label` needs for its whole text on one line.
static func _label_natural_width(label: Label) -> float:
	var face: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	var width: float = 0.0
	if face != null:
		width = ceilf(face.get_string_size(TranslationServer.translate(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0
	var style: StyleBox = label.get_theme_stylebox(&"normal")
	if style != null:
		width += style.get_minimum_size().x
	return width


## The header's readout keeps its natural width while the title leaves room
## for it, and at least HEADER_READOUT_SHARE of the header; past that (a long translated tab name at a large font
## scale) it is cut with "...", and the title takes the rest, cut the same
## way. So no translation can make the page wider than the window; English
## never reaches either limit. The whole texts are in the tooltips.
func _fit_header() -> void:
	if _readout == null or _readout.get_parent() == null:
		return
	if _portrait:
		_fit_header_portrait()
		return
	var header: Control = _readout.get_parent() as Control
	var natural: float = _label_natural_width(_readout)
	var cap: float = natural
	if header.size.x >= 1.0:
		# The room the title leaves free, and at least HEADER_READOUT_SHARE
		# of the header when the title is long too.
		var title_width: float = _label_natural_width(_title)
		var gaps: float = float(header.get_theme_constant(&"separation")) * 2.0
		var room: float = header.size.x - _back_button.size.x - title_width - gaps
		cap = minf(natural, floorf(maxf(room, header.size.x * HEADER_READOUT_SHARE)))
	if not is_equal_approx(_readout.custom_minimum_size.x, cap):
		_readout.custom_minimum_size = Vector2(cap, 0.0)


## Portrait (spec 15.25): the header is a flow row. The title keeps its
## whole width, beside Back when it fits there, else on its own line, and
## wraps at word breaks past the header's width (its font shrinks while one
## word is wider than the header, past the heading step only as far as that
## word needs, never below UiStyle.MIN_TEXT_PX). The readout takes the width
## of the longest one (_readout_longest(); its type shrinks until that is one
## line), so it stands beside the title on every tab or under it on every
## tab, and the tab bar does not move while the player goes along it. Nothing
## is cut.
func _fit_header_portrait() -> void:
	var header: Control = _readout.get_parent() as Control
	# The header's room from the view: a header that something else made too
	# wide must not hold the texts wide.
	var room: float = get_viewport_rect().size.x - float(UiStyle.SPACE_4 * 2) if is_inside_tree() else header.size.x
	if header.size.x >= 1.0:
		room = minf(room, header.size.x)
	if room < 1.0:
		return
	if _sideways:
		if _head_form != HEAD_TITLE:
			_fit_header_one_line(room)
		return
	var readout_px: int = Shell.font_px(int(_readout.get_meta(Shell.META_FONT, _type_size(&"caption"))))
	while readout_px > UiStyle.MIN_TEXT_PX and _readout_longest(readout_px) > room:
		readout_px -= 1
	_readout.add_theme_font_size_override(&"font_size", readout_px)
	# Beside Back when it fits there, else on a line of its own (the header
	# flows), never squeezed so that it breaks inside the word: a title whose
	# longest word is wider than the header (Russian at font scale 2.0 on a
	# phone) gets a smaller font until the word fits: past the heading step
	# only as far as the word needs ("Налаштування" at 360x560, font 2.0),
	# never below UiStyle.MIN_TEXT_PX. From the title's own size, not an
	# override an earlier view left.
	var title_px: int = Shell.font_px(int(_title.get_meta(Shell.META_FONT, _type_size(&"title"))))
	var title_floor: int = mini(title_px, UiStyle.MIN_TEXT_PX)
	while title_px > title_floor and _title_word_width(title_px) > room:
		title_px -= 1
	if _title.get_theme_font_size(&"font_size") != title_px:
		_title.add_theme_font_size_override(&"font_size", title_px)
	var title_cap: float = minf(_label_natural_width(_title), room)
	var readout_cap: float = minf(_readout_longest(readout_px), room)
	if not is_equal_approx(_title.custom_minimum_size.x, title_cap):
		_title.custom_minimum_size = Vector2(title_cap, 0.0)
	if not is_equal_approx(_readout.custom_minimum_size.x, readout_cap):
		_readout.custom_minimum_size = Vector2(readout_cap, 0.0)


## SIDEWAYS, while the title is not on THE HEAD LINE: the title and the
## readout on one line of `room` px, after Back when it is on that line
## (HEAD_TWO_LINES), the title no taller than Back. Both types shrink
## together, in their own proportion, as far as the longest readout needs
## (the same size on every tab), never under MIN_TEXT_PX. Also over the page
## (HEAD_TABS, "PageHeadText").
func _fit_header_one_line(room: float) -> void:
	var line_box: Container = _title.get_parent() as Container
	var gap: float = float(line_box.get_theme_constant(&"h_separation")) if line_box != null else 0.0
	var title_room: float = room
	if _back_button.get_parent() == line_box:
		title_room -= _back_button.get_combined_minimum_size().x + gap
	title_room -= gap
	var line: float = _back_button.get_combined_minimum_size().y
	var face: Font = _title.get_theme_font(&"font")
	var readout_face: Font = _readout.get_theme_font(&"font")
	var style: StyleBox = _title.get_theme_stylebox(&"normal")
	var pad: Vector2 = style.get_minimum_size() if style != null else Vector2.ZERO
	var text: String = TranslationServer.translate(_title.text)
	var title_base: int = Shell.font_px(int(_title.get_meta(Shell.META_FONT, _type_size(&"title"))))
	var readout_base: int = Shell.font_px(int(_readout.get_meta(Shell.META_FONT, _type_size(&"caption"))))
	var px: int = title_base
	var readout_px: int = readout_base
	# Over the page the title is a line of the page: no taller than the
	# readout beside it, which keeps its own type.
	var over_page: bool = line_box != null and line_box == _head_text
	if over_page and readout_face != null:
		line = readout_face.get_height(readout_base) + pad.y
	if face != null and readout_face != null:
		while px > UiStyle.MIN_TEXT_PX:
			if not over_page:
				readout_px = clampi(roundi(float(readout_base) * float(px) / float(title_base)), UiStyle.MIN_TEXT_PX, readout_base)
			var width: float = ceilf(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0 + pad.x \
					+ _readout_longest(readout_px)
			if width <= title_room and face.get_height(px) + pad.y <= line:
				break
			px -= 1
	_title.add_theme_font_size_override(&"font_size", px)
	_readout.add_theme_font_size_override(&"font_size", readout_px)
	var title_cap: float = minf(_label_natural_width(_title), room)
	if not is_equal_approx(_title.custom_minimum_size.x, title_cap):
		_title.custom_minimum_size = Vector2(title_cap, 0.0)
	var readout_cap: float = minf(_label_natural_width(_readout), room)
	if not is_equal_approx(_readout.custom_minimum_size.x, readout_cap):
		_readout.custom_minimum_size = Vector2(readout_cap, 0.0)


## The width the title's longest word needs at the font size `px`, measured
## as _label_natural_width() measures a whole text. It only measures: the
## label's text and size are not touched.
func _title_word_width(px: int) -> float:
	var face: Font = _title.get_theme_font(&"font")
	var widest: float = 0.0
	if face != null:
		for word: String in TranslationServer.translate(_title.text).split(" ", false):
			widest = maxf(widest, ceilf(face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0)
	var style: StyleBox = _title.get_theme_stylebox(&"normal")
	if style != null:
		widest += style.get_minimum_size().x
	return widest


## The name of tab `index` in the active language.
static func _tab_title(index: int) -> String:
	return I18n.t(TAB_TITLES[index])


## "Sound, tab 3 of 6: Mute, Sound effects volume, Music volume."
func _tab_announcement(index: int) -> String:
	var titles: PackedStringArray = PackedStringArray()
	if index < _page_titles.size():
		for title: String in _page_titles[index]:
			titles.append(title)
	var title: String = _tab_title(index)
	var at: Vector2i = tab_position(index)
	if titles.is_empty():
		return I18n.t("%s, tab %d of %d.") % [title, at.x, at.y]
	if titles.size() > ANNOUNCE_ROWS_MAX:
		return I18n.tn("%s, tab %d of %d: %d setting, first %s.", "%s, tab %d of %d: %d settings, first %s.", titles.size()) % [
			title, at.x, at.y, titles.size(), titles[0]]
	return I18n.t("%s, tab %d of %d: %s.") % [title, at.x, at.y, ", ".join(titles)]


## Focus moved somewhere: a tab button selects its tab (and says so), a
## control in a hidden page selects that page, and a control in the page is
## scrolled into view together with its focus ring.
func _on_focus_changed(control: Control) -> void:
	if control == null or not is_instance_valid(control) or not is_ancestor_of(control):
		return
	if _scroll != null and _scroll.is_ancestor_of(control):
		_reveal_ring.call_deferred(control)
	var tab_index: int = _tab_buttons.find(control as Button) if control is Button else -1
	if tab_index >= 0:
		if tab_index != _tab:
			select_tab(tab_index, false, true)
		return
	for i: int in _pages.size():
		if i != _tab and _pages[i].is_ancestor_of(control):
			select_tab(i)
			return


## ScrollContainer.follow_focus shows the control itself; the focus ring is
## drawn outside it (UiStyle.focus_box expand margin), so scroll a little
## further when the ring would be cut at the top or bottom edge. Only for the
## focus of a key or a screen reader: under a finger the page stays where it is
## (it jumped by up to 44 px, and the swipe that followed moved nothing).
func _reveal_ring(control: Control) -> void:
	if not is_instance_valid(control) or not control.has_focus(true) or _scroll == null:
		return
	var ring: float = float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST + UiStyle.FOCUS_GAP + 2)
	var view: Rect2 = _scroll.get_global_rect()
	var target: Rect2 = control.get_global_rect().grow(ring)
	if target.end.y > view.end.y:
		_scroll.scroll_vertical += ceili(target.end.y - view.end.y)
	elif target.position.y < view.position.y:
		_scroll.scroll_vertical -= ceili(view.position.y - target.position.y)


func _on_tab_toggled(_on: bool, index: int) -> void:
	select_tab(index)
	_tab_buttons[index].set_pressed_no_signal(true)


## Faint static scanlines inside the page panel (none in high contrast or
## under reduced motion).
func _draw_page_panel() -> void:
	var inner: Rect2 = Rect2(Vector2.ZERO, _page_panel.size).grow_individual(-2.0, -UiStyle.CUT_L, -2.0, -UiStyle.CUT_L)
	UiStyle.draw_scanlines(_page_panel, inner)


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

## Size in px at font scale 1.0 of a UiStyle.TYPE_SCALE step (the Shell kit
## scales it).
static func _type_size(step: StringName) -> int:
	var spec: Array = UiStyle.TYPE_SCALE.get(step, UiStyle.TYPE_SCALE[&"body"])
	return int(spec[0])


func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	var side: int = UiStyle.SPACE_4 if _portrait else UiStyle.SPACE_12
	margin.add_theme_constant_override(&"margin_left", side)
	margin.add_theme_constant_override(&"margin_right", side)
	margin.add_theme_constant_override(&"margin_top", UiStyle.SPACE_3 if _portrait else UiStyle.SPACE_4)
	margin.add_theme_constant_override(&"margin_bottom", UiStyle.SPACE_2 if _portrait else UiStyle.SPACE_3)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin = margin

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", UiStyle.SPACE_2 if _portrait else UiStyle.SPACE_3)
	margin.add_child(layout)
	_layout = layout

	# Upright the header is a flow row: the readout goes under the title
	# when both do not fit (_fit_header()).
	var header: Container = HFlowContainer.new() if _portrait else HBoxContainer.new()
	header.name = "Header"
	_header = header
	if _portrait:
		header.add_theme_constant_override(&"h_separation", UiStyle.SPACE_3)
		header.add_theme_constant_override(&"v_separation", 0)
	else:
		header.add_theme_constant_override(&"separation", UiStyle.SPACE_4)
	layout.add_child(header)

	_back_button = Shell.make_button(I18n.t("Back"), &"button", _back_description())
	_back_button.name = "BackButton"
	_back_button.set_meta(Shell.META_FONT, _type_size(&"label"))
	# Sideways the head line's room goes to the tabs: Back is as wide as its word.
	_back_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET if _sideways else 96.0, UiStyle.SIZE_BUTTON)
	_back_button.pressed.connect(handle_back)
	header.add_child(_back_button)

	_title = Shell.make_label(I18n.t("Settings"), _type_size(&"title"), &"text")
	_title.name = "Title"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# A long translation is cut with "..." instead of pushing the page wider
	# (_fit_header()); the whole text stays in the tooltip and the name.
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _portrait:
		# Upright the title and the readout wrap instead (_fit_header()).
		_title.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.tooltip_text = _title.text
	_title.accessibility_name = _title.text
	header.add_child(_title)

	_readout = Shell.make_label("", _type_size(&"caption"), &"muted")
	_readout.name = "TabReadout"
	_readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_readout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_readout.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _portrait:
		_readout.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(_readout)
	header.resized.connect(_fit_header)

	# The tab bar sits on the page panel: no gap between them.
	var deck: VBoxContainer = VBoxContainer.new()
	deck.name = "Deck"
	deck.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck.add_theme_constant_override(&"separation", 0)
	layout.add_child(deck)
	_deck = deck

	# Upright: two lines of three (a grid). Only drawn so: the keys take
	# the tabs as one row (_link_focus()).
	var tabs: Container = null
	if _portrait:
		var grid: GridContainer = GridContainer.new()
		grid.columns = _tab_columns
		tabs = grid
	else:
		tabs = HFlowContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override(&"h_separation", UiStyle.SPACE_1)
	tabs.add_theme_constant_override(&"v_separation", UiStyle.SPACE_1)
	if _sideways:
		# THE HEAD LINE (SIDEWAYS in the header): Back and the title join
		# the tab bar's line where they fit (_place_head()).
		_tab_row = HBoxContainer.new()
		_tab_row.name = "TabRow"
		_tab_row.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
		deck.add_child(_tab_row)
		tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tab_row.add_child(tabs)
	else:
		deck.add_child(tabs)
	_tabs_bar = tabs
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in TABS.size():
		var button: Button = Shell.make_button(_tab_title(i), &"tab")
		button.name = "%sTab" % TABS[i]["node"]
		button.set_meta(Shell.META_FONT, _type_size(&"label"))
		button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_TAB)
		if _portrait:
			# A third of the bar each; a long name wraps, it is never cut.
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		button.button_group = group
		# `toggled`: a click on the page's element sends no `pressed`.
		button.toggled.connect(_on_tab_toggled.bind(i))
		tabs.add_child(button)
		_tab_buttons.append(button)

	_page_panel = PanelContainer.new()
	_page_panel.name = "PagePanel"
	_page_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_panel.draw.connect(_draw_page_panel)
	deck.add_child(_page_panel)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_page_panel.add_child(_scroll)

	var scroll_margin: MarginContainer = MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Room for the focus outline, which is drawn outside the controls.
	scroll_margin.add_theme_constant_override(&"margin_left", UiStyle.SPACE_2)
	scroll_margin.add_theme_constant_override(&"margin_right", UiStyle.SPACE_1 if _portrait else UiStyle.SPACE_4)
	scroll_margin.add_theme_constant_override(&"margin_top", UiStyle.SPACE_1 if _sideways else UiStyle.SPACE_2)
	scroll_margin.add_theme_constant_override(&"margin_bottom", UiStyle.SPACE_3)
	_scroll.add_child(scroll_margin)
	_page_margin = scroll_margin

	var stack: VBoxContainer = VBoxContainer.new()
	stack.name = "Pages"
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override(&"separation", UiStyle.SPACE_4)
	scroll_margin.add_child(stack)
	_pages_stack = stack
	if _sideways:
		stack.minimum_size_changed.connect(_fill_page)
		_scroll.resized.connect(_fill_page)
		# The title and the readout where THE HEAD LINE has no room for them,
		# and the whole head at page_scrolls, stand here, over the pages.
		_page_head = VBoxContainer.new()
		_page_head.name = "PageHead"
		_page_head.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
		_page_head.visible = false
		stack.add_child(_page_head)
		_head_text = HFlowContainer.new()
		_head_text.name = "PageHeadText"
		_head_text.add_theme_constant_override(&"h_separation", UiStyle.SPACE_3)
		# Fitted before it had its width, it stood on two lines until another
		# tab was opened.
		_head_text.resized.connect(_fit_header)
		_page_head.add_child(_head_text)
	for i: int in TABS.size():
		var page: VBoxContainer = VBoxContainer.new()
		page.name = "%sSection" % TABS[i]["node"]
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
		stack.add_child(page)
		_pages.append(page)
		_page_controls.append([])
		_page_titles.append(PackedStringArray())

	_building = TAB_DISPLAY
	_build_display(_pages[TAB_DISPLAY])
	_building = TAB_MOTION
	_build_motion(_pages[TAB_MOTION])
	_building = TAB_SOUND
	_build_audio(_pages[TAB_SOUND])
	_building = TAB_SCREEN_READER
	_build_screen_reader(_pages[TAB_SCREEN_READER])
	_building = TAB_CONTROLS
	_build_controls(_pages[TAB_CONTROLS])
	_building = TAB_PROGRESS
	_build_progress(_pages[TAB_PROGRESS])

	var footer: VBoxContainer = VBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override(&"separation", UiStyle.SPACE_1)
	layout.add_child(footer)
	_footer = footer

	_status_label = Shell.make_label("", _type_size(&"body"), &"accent")
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(_text_min_width(), 0.0)
	footer.add_child(_status_label)

	_key_hint = Shell.make_label(key_hint_text(), _type_size(&"caption"), &"muted")
	_key_hint.name = "KeyHint"
	_key_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_key_hint.custom_minimum_size = Vector2(_text_min_width(), 0.0)
	footer.add_child(_key_hint)
	# What the player sees: the same hint with the keys drawn as keycaps.
	# KeyHint stays as its plain-text copy, hidden.
	_key_hint_caps = Keycap.make_rich_label(_type_size(&"caption"))
	_key_hint_caps.name = "KeyHintCaps"
	_key_hint_caps.custom_minimum_size = Vector2(_text_min_width(), 0.0)
	footer.add_child(_key_hint_caps)
	_key_hint.visible = false


func _build_display(page: VBoxContainer) -> void:
	_high_contrast = _make_toggle("HighContrastToggle", I18n.t("High contrast"))
	_high_contrast.toggled.connect(_on_high_contrast_toggled)
	_add_row(page, "HighContrastRow", I18n.t("High contrast"),
		I18n.t("Stronger borders, a plain dark background and white text."), _high_contrast, _high_contrast)

	_font_slider = _make_slider("FontScaleSlider", I18n.t("Font scale"),
		Shell.SettingsScript.FONT_SCALE_MIN, Shell.SettingsScript.FONT_SCALE_MAX, 0.1)
	_font_slider.value_changed.connect(_on_font_scale_changed)
	_font_value = _make_value_label("FontScaleValue")
	_add_row(page, "FontScaleRow", I18n.t("Font scale"),
		I18n.t("Text size, from 80 to 200 percent."), _slider_box(_font_slider, _font_value), _font_slider)

	_color_blind = OptionButton.new()
	_color_blind.name = "ColorBlindOption"
	_color_blind.focus_mode = Control.FOCUS_ALL
	_color_blind.custom_minimum_size = Vector2(CONTROL_WIDTH - 60.0, UiStyle.SIZE_BUTTON)
	_color_blind.set_meta(Shell.META_FONT, _type_size(&"label"))
	_color_blind.set_meta(Shell.META_KIND, &"button")
	for mode: StringName in Shell.SettingsScript.COLOR_BLIND_MODES:
		_color_blind.add_item(_color_blind_name(mode))
	_portrait_option(_color_blind)
	_color_blind.item_selected.connect(_on_color_blind_selected)
	Shell.wire_feedback(_color_blind)
	_preview = Control.new()
	_preview.name = "ParticlePreview"
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_preview.draw.connect(_draw_preview)
	var option_box: BoxContainer = BoxContainer.new()
	option_box.name = "ColorBlindBox"
	option_box.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	_color_blind_box = option_box
	option_box.add_child(_preview)
	option_box.add_child(_color_blind)
	if _portrait:
		_color_blind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_row(page, "ColorBlindRow", I18n.t("Colour-blind mode"),
		I18n.t("Changes the particle colours. Particles also always differ by shape."), option_box, _color_blind)

	_show_all = _make_toggle("ShowAllControlsToggle", I18n.t("Show controls early"))
	_show_all.toggled.connect(_on_show_all_toggled)
	_add_row(page, "ShowAllControlsRow", I18n.t("Show controls early"),
		I18n.t("Shows Rewind and some others early, not Pulse."), _show_all, _show_all)

	_build_language_row(page)


## The Language row (spec 15.22): the seven flags of LanguagePicker in its row
## form. Each flag is a stop of its own: Left/Right walk the flags (the
## picker links them, wrapping), Up/Down leave the row from any of them, Tab
## goes through all seven; the active flag is the row's stop in the Up/Down
## order. Each flag draws its own focus ring and is named in its own language
## (the picker), so the row's ring only shows that a flag has focus.
## Choosing a flag changes the setting; Main then opens this screen again in
## the new language and calls focus_language_picker().
func _build_language_row(page: VBoxContainer) -> void:
	_language_picker = LanguagePicker.new()
	_language_picker.alignment = BoxContainer.ALIGNMENT_BEGIN
	var row: PanelContainer = _add_row(page, "LanguageRow", I18n.t("Language"),
		I18n.t("The language of every text and announcement."),
		_language_picker, _language_picker)
	# _add_row() took the picker itself as the row's control; the stop is the
	# active flag, which keeps its own ring like every other flag.
	var stop: Control = _language_picker.focus_target()
	_language_picker.tooltip_text = ""
	_language_picker.accessibility_description = ""
	_ring_on_row.erase(_language_picker)
	var controls: Array = _page_controls[_building]
	controls[controls.size() - 1] = stop
	for button: Button in _language_picker.flag_buttons():
		button.focus_entered.connect(_set_row_active.bind(row, true))
		button.focus_exited.connect(_set_row_active.bind(row, false))
	# Upright the flags wrap into lines (_fit_portrait()): the buttons move,
	# so every focus path to and from them is set again.
	_language_picker.lines_changed.connect(_link_focus)


## Main calls this after a language change reopened the screen: the Display
## tab, focus on the (new) active flag.
func focus_language_picker() -> void:
	if _language_picker == null:
		return
	select_tab(TAB_DISPLAY)
	var target: Control = _language_picker.focus_target()
	if target != null:
		Shell.focus_silently(target)
	_open_in_place()


func _build_motion(page: VBoxContainer) -> void:
	_reduced_motion = _make_toggle("ReducedMotionToggle", I18n.t("Reduced motion"))
	_reduced_motion.toggled.connect(_on_reduced_motion_toggled)
	_add_row(page, "ReducedMotionRow", I18n.t("Reduced motion"),
		I18n.t("Turns off animations. Particles jump cell to cell; words say what happens."), _reduced_motion, _reduced_motion)

	_graphics = OptionButton.new()
	_graphics.name = "GraphicsOption"
	_graphics.focus_mode = Control.FOCUS_ALL
	_graphics.custom_minimum_size = Vector2(CONTROL_WIDTH, UiStyle.SIZE_BUTTON)
	_graphics.set_meta(Shell.META_FONT, _type_size(&"label"))
	_graphics.set_meta(Shell.META_KIND, &"button")
	for level: StringName in LookLevel.GRAPHICS_LEVELS:
		_graphics.add_item(LookLevel.graphics_label(level))
	_portrait_option(_graphics)
	_graphics.item_selected.connect(_on_graphics_selected)
	Shell.wire_feedback(_graphics)
	_add_row(page, "GraphicsRow", I18n.t("Graphics"),
		I18n.t("Light uses simpler light and grain, for slower devices."), _graphics, _graphics)

	_auto_pulse_timer = OptionButton.new()
	_auto_pulse_timer.name = "AutoPulseTimerOption"
	_auto_pulse_timer.focus_mode = Control.FOCUS_ALL
	_auto_pulse_timer.custom_minimum_size = Vector2(CONTROL_WIDTH, UiStyle.SIZE_BUTTON)
	_auto_pulse_timer.set_meta(Shell.META_FONT, _type_size(&"label"))
	_auto_pulse_timer.set_meta(Shell.META_KIND, &"button")
	for mode: StringName in WaveClock.TIMER_MODES:
		_auto_pulse_timer.add_item(WaveClock.timer_label(mode))
	_portrait_option(_auto_pulse_timer)
	_auto_pulse_timer.item_selected.connect(_on_auto_pulse_timer_selected)
	Shell.wire_feedback(_auto_pulse_timer)
	_add_row(page, "AutoPulseTimerRow", I18n.t("Auto-pulse timer"),
		I18n.t("Some levels pulse by themselves when the planning time runs out. Long and Very long give two and four times the time; Off lets you pulse yourself."),
		_auto_pulse_timer, _auto_pulse_timer)

	_vibration = OptionButton.new()
	_vibration.name = "VibrationOption"
	_vibration.focus_mode = Control.FOCUS_ALL
	_vibration.custom_minimum_size = Vector2(CONTROL_WIDTH - 100.0, UiStyle.SIZE_BUTTON)
	_vibration.set_meta(Shell.META_FONT, _type_size(&"label"))
	_vibration.set_meta(Shell.META_KIND, &"button")
	for level: StringName in HapticsPlan.LEVELS:
		_vibration.add_item(HapticsPlan.level_label(level))
	_portrait_option(_vibration)
	_vibration.item_selected.connect(_on_vibration_selected)
	Shell.wire_feedback(_vibration)
	_vibration_test = Shell.make_button(I18n.t("Test"), &"button", I18n.t("Plays one pulse at the chosen strength."))
	_vibration_test.name = "VibrationTestButton"
	_vibration_test.set_meta(Shell.META_FONT, _type_size(&"label"))
	_vibration_test.custom_minimum_size = Vector2(88.0, UiStyle.SIZE_BUTTON)
	_vibration_test.accessibility_name = I18n.t("Test vibration")
	_portrait_button(_vibration_test)
	_vibration_test.pressed.connect(_on_vibration_test_pressed)
	_vibration_box = BoxContainer.new()
	_vibration_box.name = "VibrationBox"
	_vibration_box.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	_vibration_box.add_child(_vibration)
	_vibration_box.add_child(_vibration_test)
	if _portrait:
		_vibration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: PanelContainer = _add_row(page, "VibrationRow", I18n.t("Vibration"),
		_vibration_help_text(), _vibration_box, _vibration)
	_vibration_help = row.find_child("RowHelp", true, false) as Label
	# The row's second control: next after the option in the focus order.
	# With two controls the row's ring would not say which has the focus, so
	# both keep their own.
	_ring_on_row.erase(_vibration)
	_vibration_test.focus_entered.connect(_set_row_active.bind(row, true))
	_vibration_test.focus_exited.connect(_set_row_active.bind(row, false))
	(_page_controls[_building] as Array).append(_vibration_test)
	var driver: Haptics = _haptics()
	if driver != null:
		driver.availability_changed.connect(_on_vibration_availability_changed)


func _build_screen_reader(page: VBoxContainer) -> void:
	_sr_toggle = _make_toggle("ScreenReaderToggle", I18n.t("Screen-reader announcements"))
	_sr_toggle.toggled.connect(_on_sr_toggled)
	_add_row(page, "ScreenReaderRow", I18n.t("Screen-reader announcements"),
		I18n.t("Describes what happens in the game to screen readers."), _sr_toggle, _sr_toggle)

	_toast_toggle = _make_toggle("AnnouncementTextToggle", I18n.t("Show announcements as text"))
	_toast_toggle.toggled.connect(_on_toast_toggled)
	_toast_row = _add_row(page, "AnnouncementTextRow", I18n.t("Show announcements as text"),
		I18n.t("Shows announcements as text, two lines at a time. Tap the screen or press a key to take it away."), _toast_toggle, _toast_toggle)


func _build_audio(page: VBoxContainer) -> void:
	_mute_toggle = _make_toggle("MuteToggle", I18n.t("Mute"))
	_mute_toggle.toggled.connect(_on_mute_toggled)
	_add_row(page, "MuteRow", I18n.t("Mute"), I18n.t("Silences all sound and music."), _mute_toggle, _mute_toggle)

	_sfx_slider = _make_slider("SfxVolumeSlider", I18n.t("Sound effects volume"), 0.0, 100.0, 5.0)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_sfx_value = _make_value_label("SfxVolumeValue")
	_add_row(page, "SfxVolumeRow", I18n.t("Sound effects volume"),
		I18n.t("Pieces, particles, combos and menu sounds."), _slider_box(_sfx_slider, _sfx_value), _sfx_slider)

	_music_slider = _make_slider("MusicVolumeSlider", I18n.t("Music volume"), 0.0, 100.0, 5.0)
	_music_slider.value_changed.connect(_on_music_changed)
	_music_value = _make_value_label("MusicVolumeValue")
	_add_row(page, "MusicVolumeRow", I18n.t("Music volume"),
		I18n.t("The ambient background music."), _slider_box(_music_slider, _music_value), _music_slider)


func _build_controls(page: VBoxContainer) -> void:
	var help: Label = Shell.make_label(I18n.t(CONTROLS_HELP) % KeyBindings.key_label(KEY_SPACE), _type_size(&"caption"), &"muted")
	help.name = "ControlsHelp"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(_text_min_width(), 0.0)
	page.add_child(help)

	for action: StringName in KeyBindings.action_ids():
		_binding_rows.append(_build_binding_row(page, action))

	_reset_keys_button = Shell.make_button(I18n.t("Reset all controls"), &"button")
	_reset_keys_button.name = "ResetControlsButton"
	_reset_keys_button.set_meta(Shell.META_FONT, _type_size(&"body"))
	_reset_keys_button.custom_minimum_size = Vector2(CONTROL_WIDTH - 40.0, UiStyle.SIZE_BUTTON)
	_portrait_button(_reset_keys_button)
	_reset_keys_button.pressed.connect(_on_reset_keys_pressed)
	_reset_keys_button.focus_exited.connect(_disarm_reset_keys)
	_add_row(page, "ResetControlsRow", I18n.t("Reset all controls"),
		I18n.t("Puts every key back to its default. Press twice to confirm."), _reset_keys_button, _reset_keys_button)


## One action: its name and keys on the left, Change / Add / Clear / Reset on
## the right. Change is the row's stop in the Up/Down order; Left/Right walk
## along the four buttons.
func _build_binding_row(page: VBoxContainer, action: StringName) -> BindingRow:
	var entry: BindingRow = BindingRow.new()
	entry.action = action
	entry.grid = GridContainer.new()
	entry.grid.name = "Buttons"
	entry.grid.columns = 4
	entry.grid.add_theme_constant_override(&"h_separation", UiStyle.SPACE_2)
	entry.grid.add_theme_constant_override(&"v_separation", UiStyle.SPACE_2)
	entry.change = _make_binding_button(entry, I18n.t("Change"), "Change_%s" % action)
	entry.change.pressed.connect(_on_capture_pressed.bind(entry, false))
	entry.add = _make_binding_button(entry, I18n.t("Add"), "Add_%s" % action)
	entry.add.pressed.connect(_on_capture_pressed.bind(entry, true))
	entry.clear = _make_binding_button(entry, I18n.t("Clear"), "Clear_%s" % action)
	entry.clear.pressed.connect(_on_clear_pressed.bind(entry))
	entry.reset = _make_binding_button(entry, I18n.t("Reset"), "Reset_%s" % action)
	entry.reset.pressed.connect(_on_reset_action_pressed.bind(entry))
	# Filled in by _refresh_binding_row(); set here so _add_row() keeps it.
	entry.change.accessibility_description = I18n.t("Press Enter, then press the new key.")
	entry.row = _add_row(page, "KeyRow_%s" % action, KeyBindings.action_name(action), "", entry.grid, entry.change)
	entry.row.set_meta(META_BINDING_ROW, true)
	_ring_on_row.erase(entry.change)
	entry.keys_label = entry.row.find_child("RowHelp", true, false) as Label
	entry.keys_label.name = "KeysLabel"
	# What the player sees: the same line with the keys drawn as keycaps.
	# KeysLabel stays as its plain-text copy, hidden.
	entry.caps = Keycap.make_rich_label(_type_size(&"body"))
	entry.caps.name = "KeyCaps"
	entry.caps.custom_minimum_size = entry.keys_label.custom_minimum_size
	entry.keys_label.add_sibling(entry.caps)
	entry.keys_label.visible = false
	for button: Button in [entry.add, entry.clear, entry.reset]:
		button.focus_entered.connect(_set_row_active.bind(entry.row, true))
		button.focus_exited.connect(_set_row_active.bind(entry.row, false))
	for button: Button in [entry.change, entry.add]:
		button.focus_exited.connect(_on_capture_focus_lost.bind(button))
	return entry


func _make_binding_button(entry: BindingRow, text: String, node_name: String) -> Button:
	var button: Button = Shell.make_button(text, &"button")
	button.name = node_name
	button.set_meta(Shell.META_FONT, _type_size(&"body"))
	button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.grid.add_child(button)
	return button


func _build_progress(page: VBoxContainer) -> void:
	_reset_button = Shell.make_button(I18n.t("Reset progress"), &"danger")
	_reset_button.name = "ResetButton"
	_reset_button.set_meta(Shell.META_FONT, _type_size(&"label"))
	_reset_button.custom_minimum_size = Vector2(CONTROL_WIDTH - 40.0, UiStyle.SIZE_BUTTON)
	_portrait_button(_reset_button)
	_reset_button.pressed.connect(_on_reset_pressed)
	_add_row(page, "ResetRow", I18n.t("Reset progress"),
		I18n.t("Erases all stars and best scores. Settings are kept."), _reset_button, _reset_button)
	_reset_confirmation = _build_confirmation(page, _reset_button, "ResetConfirm",
		["CancelResetButton", I18n.t("Keeps your progress.")],
		["ConfirmResetButton", I18n.t("Yes, reset progress"), I18n.t("Erases all stars and best scores. This cannot be undone.")],
		I18n.t(RESET_CANCELLED))
	_reset_confirmation.label.name = "ConfirmLabel"
	_reset_confirmation.confirm.pressed.connect(_on_reset_confirmed)
	_confirm_panel = _reset_confirmation.panel
	_confirm_label = _reset_confirmation.label
	_cancel_button = _reset_confirmation.cancel
	_confirm_button = _reset_confirmation.confirm

	# Play data (spec 15.21).
	_share_option = OptionButton.new()
	_share_option.name = "SharePlayDataOption"
	_share_option.focus_mode = Control.FOCUS_ALL
	_share_option.custom_minimum_size = Vector2(CONTROL_WIDTH, UiStyle.SIZE_BUTTON)
	_share_option.set_meta(Shell.META_FONT, _type_size(&"label"))
	_share_option.set_meta(Shell.META_KIND, &"button")
	for i: int in SHARE_LABELS.size():
		_share_option.add_item(I18n.t(SHARE_LABELS[i]))
	_portrait_option(_share_option)
	# Picking the item already shown must reach _on_share_selected too: it is
	# how a Detailed under older terms agrees to the new ones, and how a
	# player relinks after Delete my play data (KEPT_EARLIER_DETAILED,
	# DELETE_RELINK). Without it OptionButton emits nothing for that pick.
	_share_option.allow_reselect = true
	_share_option.item_selected.connect(_on_share_selected)
	Shell.wire_feedback(_share_option)
	var share_row: PanelContainer = _add_row(page, "SharePlayDataRow", I18n.t("Share play data"),
		_share_help(), _share_option, _share_option, _share_help_parts())
	_share_help_label = share_row.find_child("RowHelp", true, false) as Label
	_age_confirmation = _build_confirmation(page, _share_option, "AgeConfirm",
		["AgeNoButton", ""],
		["AgeYesButton", I18n.t(PlayDataConsent.AGE_YES), ""],
		"", I18n.t(PlayDataConsent.AGE_NO), &"button", _on_age_answered.bind(false))
	_age_confirmation.label.name = "AgeConfirmLabel"
	_age_confirmation.label.text = I18n.t(PlayDataConsent.AGE_QUESTION)
	_age_confirmation.confirm.pressed.connect(_on_age_answered.bind(true))

	_delete_button = Shell.make_button(I18n.t("Delete my play data"), &"danger")
	_delete_button.name = "DeletePlayDataButton"
	_delete_button.set_meta(Shell.META_FONT, _type_size(&"label"))
	_delete_button.custom_minimum_size = Vector2(CONTROL_WIDTH - 40.0, UiStyle.SIZE_BUTTON)
	_portrait_button(_delete_button)
	_delete_button.pressed.connect(_on_delete_pressed)
	# Off the web nothing was collected: nothing to delete.
	_delete_button.disabled = not PlayTelemetry.is_web()
	_add_row(page, "DeletePlayDataRow", I18n.t("Delete my play data"),
		_delete_help(), _delete_button, _delete_button, PlayDataConsent.paragraphs(_delete_help()))
	_delete_confirmation = _build_confirmation(page, _delete_button, "DeleteDataConfirm",
		["CancelDeleteButton", I18n.t("Keeps your play data.")],
		["ConfirmDeleteButton", I18n.t("Yes, delete it"), I18n.t("Deletes your play data on the test server. This cannot be undone.")],
		I18n.t(DELETE_CANCELLED))
	_delete_confirmation.label.name = "DeleteConfirmLabel"
	_delete_confirmation.confirm.pressed.connect(_on_delete_confirmed)


## A hidden question below `owner`'s row (see Confirmation). `cancel` is
## [node name, description], `confirm` [node name, text, description]; the
## texts are already translated. `cancel_text` replaces "Cancel",
## `confirm_kind` the danger look, and `on_cancel` what the cancel button
## does (else it closes the question with `cancelled_text`).
func _build_confirmation(page: VBoxContainer, owner: Button, panel_name: String, cancel: Array, confirm: Array, cancelled_text: String,
		cancel_text: String = "", confirm_kind: StringName = &"danger", on_cancel: Callable = Callable()) -> Confirmation:
	var confirmation := Confirmation.new()
	confirmation.owner = owner
	confirmation.cancelled_text = cancelled_text
	confirmation.panel = Shell.make_panel(&"note")
	confirmation.panel.name = panel_name
	confirmation.panel.visible = false
	page.add_child(confirmation.panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	confirmation.panel.add_child(box)
	confirmation.label = Shell.make_label("", _type_size(&"label"), &"text")
	confirmation.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirmation.label.custom_minimum_size = Vector2(_text_min_width(), 0.0)
	box.add_child(confirmation.label)
	# Side by side, Cancel first; upright stacked at full width, Confirm on
	# top (spec 15.25).
	var buttons: BoxContainer = BoxContainer.new()
	buttons.vertical = _portrait
	buttons.alignment = BoxContainer.ALIGNMENT_BEGIN if _portrait else BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", UiStyle.SPACE_3 if _portrait else UiStyle.SPACE_4)
	box.add_child(buttons)
	confirmation.cancel = Shell.make_button(I18n.t("Cancel") if cancel_text.is_empty() else cancel_text, &"primary", str(cancel[1]))
	confirmation.cancel.name = str(cancel[0])
	confirmation.cancel.custom_minimum_size = Vector2(140.0, UiStyle.SIZE_BUTTON_PRIMARY)
	if on_cancel.is_valid():
		confirmation.cancel.pressed.connect(on_cancel)
	else:
		confirmation.cancel.pressed.connect(_close_confirmation.bind(confirmation, cancelled_text))
	confirmation.confirm = Shell.make_button(str(confirm[1]), confirm_kind, str(confirm[2]))
	confirmation.confirm.name = str(confirm[0])
	confirmation.confirm.custom_minimum_size = Vector2(220.0, UiStyle.SIZE_BUTTON_PRIMARY)
	if _portrait:
		for button: Button in [confirmation.cancel, confirmation.confirm]:
			button.custom_minimum_size.x = 0.0
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		buttons.add_child(confirmation.confirm)
		buttons.add_child(confirmation.cancel)
	else:
		buttons.add_child(confirmation.cancel)
		buttons.add_child(confirmation.confirm)
	return confirmation


## One setting: title and explanation on the left, `widget` on the right.
## Upright (spec 15.25) a row whose widget does not fit beside the text puts
## it under the text at full width (_fit_row()).
## `focus_control` is the control inside `widget` that takes keyboard focus.
## The row belongs to the page being built (_building).
## `paragraphs`: the help of a row with a long text, in its parts. It stands
## under the title and the widget at the row's full width ("RowStack"), one
## paragraph per part, so the widget is on the screen with the title: beside
## the text it stood halfway down it, and upright under all of it.
func _add_row(page: VBoxContainer, row_name: String, title: String, help: String, widget: Control, focus_control: Control,
		paragraphs: PackedStringArray = PackedStringArray()) -> PanelContainer:
	var row: PanelContainer = PanelContainer.new()
	row.name = row_name
	page.add_child(row)
	_rows.append(row)

	var box: BoxContainer = BoxContainer.new()
	box.name = "RowBox"
	box.add_theme_constant_override(&"separation", UiStyle.SPACE_3 if _portrait else UiStyle.SPACE_4)
	var stack: VBoxContainer = null
	if paragraphs.is_empty():
		row.add_child(box)
	else:
		stack = VBoxContainer.new()
		stack.name = "RowStack"
		stack.add_theme_constant_override(&"separation", UiStyle.SPACE_1)
		row.add_child(stack)
		stack.add_child(box)
	if _portrait:
		box.pre_sort_children.connect(_fit_row.bind(box))

	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override(&"separation", 2)
	box.add_child(texts)
	var title_label: Label = Shell.make_label(title, _type_size(&"label"), &"text")
	title_label.name = "RowTitle"
	if _portrait:
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(title_label)
	var help_label: Label = Shell.make_label(help, _type_size(&"caption"), &"muted")
	help_label.name = "RowHelp"
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.custom_minimum_size = Vector2(0.0 if _portrait else 280.0, 0.0)
	if stack == null:
		texts.add_child(help_label)
	else:
		help_label.text = "\n".join(paragraphs)
		help_label.add_theme_constant_override(&"paragraph_spacing", UiStyle.SPACE_1)
		stack.add_child(help_label)

	widget.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(widget)

	if focus_control.accessibility_description.is_empty():
		focus_control.accessibility_description = help
	focus_control.tooltip_text = help
	focus_control.focus_entered.connect(_set_row_active.bind(row, true))
	focus_control.focus_exited.connect(_set_row_active.bind(row, false))
	(_page_controls[_building] as Array).append(focus_control)
	(_page_titles[_building] as PackedStringArray).append(title)
	_page_titles[_building] = _page_titles[_building]
	_ring_on_row.append(focus_control)
	return row


## Portrait (spec 15.25): `option`, the OptionButton of a row, fills the row
## and wraps its text, so it is never wider than the page nor cut.
func _portrait_option(option: OptionButton) -> void:
	if not _portrait:
		return
	option.fit_to_longest_item = false
	_portrait_button(option)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Portrait: `button` wraps its text instead of growing past the page. Its
## landscape width stays as META_WANTED, the width _fit_row() wants for it
## beside the text.
func _portrait_button(button: Button) -> void:
	if not _portrait:
		return
	# Sideways a control is no wider than its words: its row's help gets the
	# room, and fewer lines.
	button.set_meta(META_WANTED, UiStyle.SIZE_TARGET if _sideways else button.custom_minimum_size.x)
	button.custom_minimum_size.x = 0.0
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Portrait: the width `control` wants on one line, for the decision of
## _fit_row(): a wrapping button its whole text (an option its longest item
## and its arrow), at least its landscape width (META_WANTED); a box the sum
## (or, vertical, the largest) of its shown children; anything else its
## minimum width.
func _wanted_width(control: Control) -> float:
	if control is Button and (control as Button).autowrap_mode != TextServer.AUTOWRAP_OFF:
		var button: Button = control as Button
		var texts: PackedStringArray = PackedStringArray([button.text])
		var extra: float = 0.0
		if button is OptionButton:
			var option: OptionButton = button as OptionButton
			for i: int in option.item_count:
				texts.append(option.get_item_text(i))
			var arrow: Texture2D = option.get_theme_icon(&"arrow")
			extra = (float(arrow.get_width()) if arrow != null else 0.0) + float(option.get_theme_constant(&"arrow_margin"))
		var face: Font = button.get_theme_font(&"font")
		var px: int = button.get_theme_font_size(&"font_size")
		var widest: float = 0.0
		if face != null:
			for text: String in texts:
				widest = maxf(widest, face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
		var style: StyleBox = button.get_theme_stylebox(&"normal")
		var width: float = ceilf(widest) + extra + (style.get_minimum_size().x if style != null else 0.0)
		return maxf(width, float(button.get_meta(META_WANTED, 0.0)))
	if control is BoxContainer:
		var box: BoxContainer = control as BoxContainer
		var total: float = 0.0
		var shown: int = 0
		for child: Node in box.get_children():
			var item: Control = child as Control
			if item == null or not item.visible:
				continue
			var each: float = _wanted_width(item)
			total = maxf(total, each) if box.vertical else total + each
			shown += 1
		if not box.vertical and shown > 1:
			total += float(box.get_theme_constant(&"separation") * (shown - 1))
		return maxf(total, box.get_combined_minimum_size().x)
	return maxf(control.get_combined_minimum_size().x, float(control.get_meta(META_WANTED, 0.0)))


## The least width of a wrapping text block (status, key hint, help, a
## question): 320 px, or none upright, where the page is narrower.
func _text_min_width() -> float:
	return 0.0 if _portrait else 320.0


## Portrait (spec 15.25), before `box` (a row's RowBox) lays out: its
## control stays beside the text while the text keeps PORTRAIT_TEXT_MIN
## (scaled) and its title's whole width; otherwise it goes under the text,
## where it takes the row's full width (the default SIZE_FILL). Decided from
## widths only. Beside the text its wrapping buttons get that one-line width
## as their minimum (_hold_width()). One loop is left that widths alone cannot see: beside the
## text, the help wraps narrower and the page grows; the page's scroll bar
## then narrows the row under its need, the row goes under the text, the page
## shrinks, the scroll bar goes and the row fits beside again (an endless
## sort at 412x795, font 0.8, the Reset row). So a row that went beside at a
## width and had to go under again stays under at that width
## (_row_side_failed) until the screen's size or a setting changes.
func _fit_row(box: BoxContainer) -> void:
	if box.get_child_count() < 2 or box.size.x < 1.0:
		return
	var texts: Control = box.get_child(0) as Control
	var widget: Control = box.get_child(1) as Control
	var title: Label = texts.get_node_or_null("RowTitle") as Label
	var text_need: float = float(UiStyle.px(PORTRAIT_TEXT_MIN))
	if title != null:
		text_need = maxf(text_need, _label_natural_width(title))
	var gap: float = float(box.get_theme_constant(&"separation"))
	var stacked: bool = text_need + gap + _wanted_width(widget) > box.size.x
	var id: int = box.get_instance_id()
	if not stacked and box.vertical and _row_side_failed.has(id) and box.size.x <= float(_row_side_failed[id]) + 0.5:
		stacked = true
	if box.vertical != stacked:
		if stacked and box.has_meta(META_SIDE_WIDTH):
			_row_side_failed[id] = float(box.get_meta(META_SIDE_WIDTH))
		if not stacked:
			box.set_meta(META_SIDE_WIDTH, box.size.x)
		box.vertical = stacked
	if _sideways:
		# A low window: the text takes the room beside the control, so its
		# help needs fewer lines (upright an option shares it).
		widget.size_flags_horizontal = Control.SIZE_FILL
	_hold_width(widget, not stacked)


## Portrait: the wrapping buttons of a row's `control` (the control itself,
## or those inside its box) keep their one-line width (_wanted_width()) while
## the row is `beside` its text, and no width of their own under it, where
## the control fills the row. Without it a wrapping button beside the text
## gets only its margins: a strip with one letter per line (an upright
## tablet, 768x1024). _fit_row() puts a row beside only when that width
## fits, so it is never more than the room the text leaves.
func _hold_width(control: Control, beside: bool) -> void:
	if control is Button:
		var button: Button = control as Button
		if button.autowrap_mode == TextServer.AUTOWRAP_OFF:
			return
		var width: float = _wanted_width(button) if beside else 0.0
		if not is_equal_approx(button.custom_minimum_size.x, width):
			button.custom_minimum_size.x = width
	elif control is BoxContainer:
		for child: Node in control.get_children():
			if child is Control and (child as Control).visible:
				_hold_width(child as Control, beside)


func _make_toggle(node_name: String, spoken_name: String) -> CheckButton:
	var toggle: CheckButton = CheckButton.new()
	toggle.name = node_name
	toggle.focus_mode = Control.FOCUS_ALL
	toggle.custom_minimum_size = Vector2(120.0, Shell.MIN_TARGET)
	toggle.set_meta(Shell.META_FONT, _type_size(&"body"))
	toggle.set_meta(Shell.META_KIND, &"toggle")
	toggle.accessibility_name = spoken_name
	# The default switch icons are too dim on the dark panels: reserve their
	# space with a transparent icon and draw the switch in code.
	for icon_name: StringName in SWITCH_ICONS:
		toggle.add_theme_icon_override(icon_name, _switch_placeholder())
	toggle.draw.connect(_draw_switch.bind(toggle))
	Shell.wire_feedback(toggle)
	return toggle


func _switch_placeholder() -> Texture2D:
	if _switch_icon == null:
		var image: Image = Image.create_empty(int(SWITCH_SIZE.x), int(SWITCH_SIZE.y), false, Image.FORMAT_RGBA8)
		_switch_icon = ImageTexture.create_from_image(image)
	return _switch_icon


## Draws the on/off switch of `toggle` where its icon would be: a chamfered
## socket with a square knob and an LED. On: knob right in the accent colour,
## LED lit at the left. Off: knob left, LED dark at the right. Position,
## fill and the "On" / "Off" text beside it all differ, not colour alone.
## Right to left (is_layout_rtl(), Hebrew) the whole switch is mirrored, as
## the CheckButton mirrors its icon space: it sits at the left edge, on puts
## the knob at the left and the LED at the right.
func _draw_switch(toggle: CheckButton) -> void:
	var on: bool = toggle.button_pressed
	var rtl: bool = toggle.is_layout_rtl()
	var box: StyleBox = toggle.get_theme_stylebox(&"normal")
	var right: float = box.get_margin(SIDE_RIGHT) if box != null else 0.0
	var origin: Vector2 = Vector2(toggle.size.x - SWITCH_SIZE.x - right, (toggle.size.y - SWITCH_SIZE.y) * 0.5)
	if rtl:
		origin.x = box.get_margin(SIDE_LEFT) if box != null else 0.0
	var mirror: Callable = func(x: float, width: float) -> float:
		return origin.x + SWITCH_SIZE.x - (x - origin.x) - width if rtl else x
	var accent: Color = UiStyle.color(&"accent")
	var track: ChamferStyleBox = UiStyle.box(UiStyle.color(&"surface.cell"), accent if on else UiStyle.color(&"line.control"),
		UiStyle.BORDER_CONTROL, UiStyle.CUT_S, 0.0, 0.0)
	toggle.draw_style_box(track, Rect2(origin, SWITCH_SIZE))
	var inset: float = 5.0
	var knob_side: float = SWITCH_SIZE.y - inset * 2.0
	var knob_x: float = mirror.call(origin.x + (SWITCH_SIZE.x - inset - knob_side if on else inset), knob_side)
	var knob: ChamferStyleBox = UiStyle.box(accent if on else UiStyle.color(&"text.secondary"), Color(0, 0, 0, 0), 0, 3.0, 0.0, 0.0)
	toggle.draw_style_box(knob, Rect2(Vector2(knob_x, origin.y + inset), Vector2(knob_side, knob_side)))
	var led_x: float = mirror.call(origin.x + (inset + 6.0 if on else SWITCH_SIZE.x - inset - 6.0), 0.0)
	UiStyle.draw_led(toggle, Vector2(led_x, origin.y + SWITCH_SIZE.y * 0.5), 3.5, on, 0.0)


func _make_slider(node_name: String, spoken_name: String, low: float, high: float, step: float) -> HSlider:
	var slider: HSlider = HSlider.new()
	slider.name = node_name
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_ALL
	# The mouse wheel scrolls the page, it must not change a value on the way.
	slider.scrollable = false
	slider.custom_minimum_size = Vector2(CONTROL_WIDTH - 70.0, Shell.MIN_TARGET)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.set_meta(Shell.META_KIND, &"slider")
	slider.accessibility_name = spoken_name
	slider.drag_started.connect(_on_drag_started)
	slider.drag_ended.connect(_on_drag_ended.bind(slider))
	Shell.wire_feedback(slider)
	return slider


## A value readout ("100%"): mono digits (set in _apply_settings()).
func _make_value_label(node_name: String) -> Label:
	var label: Label = Shell.make_label("", _type_size(&"numeric"), &"text")
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _slider_box(slider: HSlider, value_label: Label) -> HBoxContainer:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
	# Takes the row's width when the box is under the text (portrait); beside
	# the text the box has its minimum width, so this changes nothing there.
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _portrait:
		# Its landscape width is what _fit_row() wants beside the text; under
		# it, the slider fills the row and may be narrower than that.
		slider.set_meta(META_WANTED, slider.custom_minimum_size.x)
		slider.custom_minimum_size.x = PORTRAIT_SLIDER_MIN
	box.add_child(slider)
	box.add_child(value_label)
	return box


# ----------------------------------------------------------------------------
# State -> controls
# ----------------------------------------------------------------------------

## Copies the current values into the controls (without firing their
## signals) and refreshes every text that states a value.
func _sync() -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		_high_contrast.set_pressed_no_signal(settings_node.high_contrast_mode)
		_font_slider.set_value_no_signal(settings_node.font_scale)
		_reduced_motion.set_pressed_no_signal(settings_node.reduced_motion)
		_show_all.set_pressed_no_signal(settings_node.show_all_controls)
		var index: int = Shell.SettingsScript.COLOR_BLIND_MODES.find(settings_node.color_blind_mode)
		_color_blind.select(maxi(index, 0))
		_auto_pulse_timer.select(maxi(WaveClock.TIMER_MODES.find(settings_node.auto_pulse_timer), 0))
		_vibration.select(maxi(HapticsPlan.LEVELS.find(settings_node.haptics), 0))
		_graphics.select(maxi(LookLevel.GRAPHICS_LEVELS.find(settings_node.graphics), 0))
		_sr_toggle.set_pressed_no_signal(settings_node.sr_announcements)
		_share_option.select(maxi(PlayReport.DETAIL_LEVELS.find(settings_node.share_play_data), 0))
	var announcer: Shell.SrAnnouncer = _announcer()
	_toast_toggle.set_pressed_no_signal(announcer != null and announcer.toast_enabled)
	_toast_row.visible = announcer != null and _sr_toggle.button_pressed
	var driver: Haptics = _haptics()
	var can_test: bool = driver != null and driver.can_vibrate() \
		and _vibration_level() != HapticsPlan.LEVEL_OFF
	# Hiding the focused button would leave the keyboard with no focus at all.
	if not can_test and _vibration_test.has_focus():
		_vibration.grab_focus()
	_vibration_test.visible = can_test
	# A controller plugged in or out changes what the row can promise.
	var vibration_help: String = _vibration_help_text()
	if _vibration_help != null and _vibration_help.text != vibration_help:
		_vibration_help.text = vibration_help
	_vibration.accessibility_description = vibration_help
	_vibration.tooltip_text = vibration_help
	_mute_toggle.set_pressed_no_signal(Shell.is_muted())
	_sfx_slider.set_value_no_signal(roundf(Shell.get_volume(&"sfx") * 100.0))
	_music_slider.set_value_no_signal(roundf(Shell.get_volume(&"music") * 100.0))
	_update_texts()
	_link_focus()


func _update_texts() -> void:
	for toggle: CheckButton in [_high_contrast, _reduced_motion, _show_all, _sr_toggle, _toast_toggle, _mute_toggle]:
		toggle.text = I18n.t("On") if toggle.button_pressed else I18n.t("Off")
		toggle.queue_redraw()
	_font_value.text = _percent(_font_slider.value * 100.0)
	_sfx_value.text = _percent(_sfx_slider.value)
	_music_value.text = _percent(_music_slider.value)
	var sideways: String = _bindings().pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT)
	_font_slider.accessibility_description = I18n.t("Text size, currently %s. %s change it.") % [_spoken_percent(_font_slider.value * 100.0), sideways]
	_sfx_slider.accessibility_description = I18n.t("Currently %s. %s change it.") % [_spoken_percent(_sfx_slider.value), sideways]
	_music_slider.accessibility_description = I18n.t("Currently %s. %s change it.") % [_spoken_percent(_music_slider.value), sideways]
	_color_blind.accessibility_name = I18n.t("Colour-blind mode, %s") % _color_blind_label()
	_auto_pulse_timer.accessibility_name = I18n.t("Auto-pulse timer, %s") % _auto_pulse_timer_label()
	_vibration.accessibility_name = I18n.t("Vibration, %s") % HapticsPlan.level_label(_vibration_level())
	_graphics.accessibility_name = I18n.t("Graphics, %s") % LookLevel.graphics_label(_graphics_level())
	_share_option.accessibility_name = I18n.t("Share play data, %s") % _share_label()
	var help: String = _share_help()
	var age_no: bool = Shell.settings() != null and Shell.settings().play_data_age_ok == Shell.SettingsScript.AGE_NO
	if _share_help_label != null:
		_share_help_label.text = "\n".join(_share_help_parts())
	_share_option.tooltip_text = help
	_share_option.accessibility_description = help
	for i: int in PlayReport.DETAIL_LEVELS.size():
		var only_16: bool = age_no and PlayReport.sends_attempts(PlayReport.DETAIL_LEVELS[i])
		_share_option.set_item_tooltip(i, I18n.t(PlayDataConsent.AGE_ONLY) if only_16 else "")
	_delete_button.accessibility_name = I18n.t("Delete my play data")
	_delete_button.accessibility_description = "%s %s" % [_delete_help(), I18n.t("Asks for confirmation first.")]
	_delete_confirmation.label.text = _delete_question()
	_update_binding_texts()
	_update_reset_texts()
	_update_tab_texts()
	if _preview != null:
		_preview.queue_redraw()


func _update_reset_texts() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	var total: int = save_node.total_stars() if save_node != null else 0
	_confirm_label.text = I18n.t("Reset all progress? This erases every star and best score (%s so far) and locks all levels after level 1 again. Your settings are kept. This cannot be undone.") % _stars_text(total)
	_reset_button.accessibility_name = I18n.t("Reset progress")
	_reset_button.accessibility_description = I18n.t("Erases all stars and best scores, %s so far. Asks for confirmation first.") % _stars_text(total)


## A new window size: the compact layout follows it (see _apply_compact()).
func _on_resized() -> void:
	_row_side_failed.clear()
	if _compact != _is_compact_view():
		_apply_settings()
	elif _portrait:
		_fit_portrait()
	if _sideways and is_inside_tree():
		# A resize within the form keeps the steps, the scroll and the focus
		# (GiveWay.resized()).
		_give.resized(_side_view, size)
		_side_view = size


## Portrait (spec 15.25): sizes that follow the view's width, which the
## containers cannot give: the Language row's flags shrink to fit a row or
## wrap into lines (LanguagePicker.max_row_width),
## and the header's caps (_fit_header()).
func _fit_portrait() -> void:
	if not _portrait or not is_inside_tree():
		return
	if _language_picker != null:
		_language_picker.max_row_width = _portrait_row_room()
	if _sideways:
		_place_head()
	else:
		_fit_tab_font()
	_fit_binding_font()
	_fit_header()


## Portrait: a tab is a third of the view wide, less its LED and padding. At
## large text its longest word would not fit and would break inside the
## word: the tabs' text then gets smaller, the same for all six, until every
## word fits (never below UiStyle.MIN_TEXT_PX). Their names stay as they are.
func _fit_tab_font() -> void:
	if _tab_buttons.is_empty():
		return
	var first: Button = _tab_buttons[0]
	var text_room: float = _tab_text_room()
	var face: Font = first.get_theme_font(&"font")
	# From the tab's own size, not an override an earlier, narrower view left.
	var base_px: int = Shell.font_px(int(first.get_meta(Shell.META_FONT, _type_size(&"label"))))
	if face == null or text_room <= 0.0:
		return
	var words: PackedStringArray = PackedStringArray()
	for button: Button in _tab_buttons:
		words.append_array(button.text.split(" ", false))
	var px: int = base_px
	while px > UiStyle.MIN_TEXT_PX and _widest_word(face, words, px) > text_room:
		px -= 1
	for button: Button in _tab_buttons:
		button.add_theme_font_size_override(&"font_size", px)


## Portrait: the room for the text of one tab on the bar's line, less its
## LED and padding.
func _tab_text_room() -> float:
	var gap: float = float(_tabs_bar.get_theme_constant(&"h_separation"))
	var room: float = get_viewport_rect().size.x - float(UiStyle.SPACE_4 * 2)
	var each: float = floorf((room - gap * float(_tab_columns - 1)) / float(_tab_columns))
	return each - _tab_pad()


## The padding of a tab left and right of its text (its LED included).
func _tab_pad() -> float:
	var style: StyleBox = _tab_buttons[0].get_theme_stylebox(&"normal")
	return style.get_minimum_size().x if style != null else 0.0


## Portrait: a controls row has its four buttons in two lines of two under
## its text. Their labels are one word each and cannot wrap; when the two
## columns are wider than the row (a long translation at a large text size)
## the text of all the binding buttons gets smaller, the same for every row,
## until they fit (never below UiStyle.MIN_TEXT_PX).
func _fit_binding_font() -> void:
	if _binding_rows.is_empty():
		return
	var first: BindingRow = _binding_rows[0]
	var room: float = _portrait_row_room() - float(first.grid.get_theme_constant(&"h_separation"))
	var face: Font = first.change.get_theme_font(&"font")
	var style: StyleBox = first.change.get_theme_stylebox(&"normal")
	var pad: float = style.get_minimum_size().x if style != null else 0.0
	var base_px: int = Shell.font_px(int(first.change.get_meta(Shell.META_FONT, _type_size(&"body"))))
	if face == null or room <= 0.0:
		return
	var columns: Array[PackedStringArray] = [
		PackedStringArray([first.change.text, first.clear.text]),
		PackedStringArray([first.add.text, first.reset.text]),
	]
	var px: int = base_px
	while px > UiStyle.MIN_TEXT_PX:
		var total: float = 0.0
		for words: PackedStringArray in columns:
			total += maxf(UiStyle.SIZE_TARGET, ceilf(_widest_word(face, words, px)) + pad)
		if total <= room:
			break
		px -= 1
	for entry: BindingRow in _binding_rows:
		for button: Button in [entry.change, entry.add, entry.clear, entry.reset]:
			button.add_theme_font_size_override(&"font_size", px)


## The width of the widest of `words` in `face` at `px`.
static func _widest_word(face: Font, words: PackedStringArray, px: int) -> float:
	var widest: float = 0.0
	for word: String in words:
		widest = maxf(widest, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	return widest


## Portrait: the width inside a setting row when the view is just wide
## enough, taken from the view (not from a laid-out row, which a too wide
## child would have widened already): the side margins, the page panel's and
## the scroll margin's insets, the row's padding and the scroll bar.
func _portrait_row_room() -> float:
	# PORTRAIT_ROOM_SLACK: the page panel's edge, a little wider in high
	# contrast than its padding says.
	var room: float = get_viewport_rect().size.x - float(UiStyle.SPACE_4 * 2 + UiStyle.SPACE_2 + UiStyle.SPACE_1) - PORTRAIT_ROOM_SLACK
	if _page_panel != null:
		var panel: StyleBox = _page_panel.get_theme_stylebox(&"panel")
		room -= panel.get_minimum_size().x if panel != null else 0.0
	if not _rows.is_empty():
		var row: StyleBox = _rows[0].get_theme_stylebox(&"panel")
		room -= row.get_minimum_size().x if row != null else 0.0
	if _scroll != null:
		room -= _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	return maxf(0.0, room)


func _is_compact_view() -> bool:
	return is_inside_tree() and UiStyle.is_compact(get_viewport_rect().size)


## The compact layout (spec 15.16, below 1280x720): rows with less padding,
## smaller gaps between them and a slimmer page panel, so the Display tab
## with its four rows fits 960x540 at font scale 1.0 without scrolling.
## Targets stay 44 px and text 12 px or more.
func _apply_compact() -> void:
	_compact = _is_compact_view()
	for page: VBoxContainer in _pages:
		page.add_theme_constant_override(&"separation", UiStyle.COMPACT_GAP if _compact else UiStyle.SPACE_2)


## Fonts, colours and sizes for the current settings.
func _apply_settings() -> void:
	_apply_compact()
	Shell.style_tree(self)
	_page_panel.add_theme_stylebox_override(&"panel", _page_box())
	for row: PanelContainer in _rows:
		_style_row(row)
	_style_tabs()
	# The row's ring shows the focus of its one control; a second ring inside
	# it would be noise. Controls rows keep the rings of their four buttons.
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for control: Control in _ring_on_row:
		control.add_theme_stylebox_override(&"focus", none)
	# Numbers in the mono face.
	var mono: Font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)
	for label: Label in [_font_value, _sfx_value, _music_value, _readout]:
		label.add_theme_font_override(&"font", mono)
	_title.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_BOLD))
	var value_width: float = 58.0 * Shell.font_scale()
	for label: Label in [_font_value, _sfx_value, _music_value]:
		label.custom_minimum_size = Vector2(value_width, 0.0)
	# Upright (spec 15.25) a phone is narrower still: always wrapped.
	var wrap: bool = _portrait or Shell.font_scale() > BINDING_WRAP_SCALE
	for entry: BindingRow in _binding_rows:
		entry.grid.columns = 2 if wrap else 4
	# Side by side, the preview and the option outgrow a 960 px window at
	# font scale 2.0: above BINDING_WRAP_SCALE the preview sits on top.
	# Sideways a row is as wide as on a desktop: only large text stacks them.
	var stack: bool = Shell.font_scale() > BINDING_WRAP_SCALE if _sideways else wrap
	_color_blind_box.vertical = stack
	_vibration_box.vertical = stack
	for option: OptionButton in [_color_blind, _graphics, _auto_pulse_timer, _vibration, _share_option]:
		_style_list(option.get_popup())
	var count: int = GameTypes.PARTICLE_COLORS.size()
	_preview.custom_minimum_size = Vector2(PREVIEW_CELL * float(count), PREVIEW_CELL)
	_preview.queue_redraw()
	_update_processing()
	_page_panel.queue_redraw()
	_place_key_hint()
	_update_binding_texts()
	_fit_portrait()


## An option's open list: the text of the controls, and every line at least
## SIZE_TARGET high, so a finger picks the line it means.
func _style_list(popup: PopupMenu) -> void:
	var px: int = Shell.font_px(_type_size(&"label"))
	popup.add_theme_font_size_override(&"font_size", px)
	var line: float = popup.get_theme_font(&"font").get_height(px)
	popup.add_theme_constant_override(&"v_separation", maxi(UiStyle.SPACE_3, ceili(float(UiStyle.SIZE_TARGET) - line)))


## At large text the key hint would take most of the 720 px: there it moves
## from the footer to the end of the pages, below the settings, so it scrolls
## with them (and is still announced when the screen opens). Upright it is
## always there: several lines at a phone's width.
func _place_key_hint() -> void:
	var target: VBoxContainer = _pages_stack if _portrait or Shell.font_scale() > BINDING_WRAP_SCALE else _footer
	for node: Control in [_key_hint, _key_hint_caps]:
		if node.get_parent() != target:
			AriaSupport.move_subtree(node, target, false)


## The page panel: a chamfered panel whose top-left corner stays square, so
## the first tab sits on it.
func _page_box() -> ChamferStyleBox:
	var box: ChamferStyleBox = UiStyle.panel_box(&"panel")
	box.corners = ChamferStyleBox.CORNER_TOP_RIGHT | ChamferStyleBox.CORNER_BOTTOM_RIGHT | ChamferStyleBox.CORNER_BOTTOM_LEFT
	box.content_margin_left = UiStyle.SPACE_1 if _portrait else UiStyle.SPACE_4
	box.content_margin_right = UiStyle.SPACE_1 if _portrait else UiStyle.SPACE_2
	box.content_margin_top = UiStyle.SPACE_2 if _compact else UiStyle.SPACE_4
	box.content_margin_bottom = UiStyle.SPACE_2 if _compact else UiStyle.SPACE_3
	if _sideways:
		# A low window: the height goes to the rows. The corners are cut less
		# too, or they would ask for more height than this padding.
		box.cut = UiStyle.CUT_M
		box.content_margin_top = UiStyle.SPACE_1
		box.content_margin_bottom = UiStyle.SPACE_1
	return box


## Tab buttons: the ButtonTab look with an LED at the left (UiStyle).
## Upright (spec 15.25) a tab is a third of a phone wide: its padding shrinks
## to the LED (drawn at SPACE_3 from the left edge) and a small gap.
func _style_tabs() -> void:
	var radius: float = 4.0 * maxf(1.0, Shell.font_scale() * 0.8)
	for i: int in _tab_buttons.size():
		UiStyle.style_led_tab(_tab_buttons[i], func() -> bool: return i == _tab)
		if not _portrait:
			continue
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var box: ChamferStyleBox = _tab_buttons[i].get_theme_stylebox(state) as ChamferStyleBox
			box.content_margin_left = float(UiStyle.SPACE_3) + radius * 2.0 + float(UiStyle.SPACE_2)
			box.content_margin_right = float(UiStyle.SPACE_2)
			if _sideways:
				box.content_margin_top = float(UiStyle.SPACE_1)
				box.content_margin_bottom = float(UiStyle.SPACE_1)
				# One height in every state: the thicker edge of the selected
				# tab and its cut take no more than the padding does (else the
				# line, and the page under it, moved 2 px from tab to tab).
				var edge: int = box.border_width if box.sized_border < 0 else box.sized_border
				box.cut = clampf(float(UiStyle.SPACE_1 * 2 - edge * 2 - box.bottom_edge), 0.0, box.cut)
	if _sideways:
		# Back stands on the tabs' line (THE HEAD LINE): no higher than they.
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var back_box: StyleBox = _back_button.get_theme_stylebox(state)
			back_box.content_margin_top = float(UiStyle.SPACE_1)
			back_box.content_margin_bottom = float(UiStyle.SPACE_1)


## A setting row, plain or active: the same size (sized_border), or the rows
## below would jump under the finger that touches one. A focused plain row
## carries the focus ring; a controls row whose buttons have focus is raised
## with an accent edge (its focused button draws the ring).
func _style_row(row: PanelContainer) -> void:
	var active: bool = row.get_meta(Shell.META_ACTIVE, false)
	var box: ChamferStyleBox = null
	if row.has_meta(META_BINDING_ROW):
		box = UiStyle.panel_box(&"row")
		box.content_margin_top = UiStyle.SPACE_2
		box.content_margin_bottom = UiStyle.SPACE_2
		if active:
			box.sized_border = box.border_width
			box.bg_color = UiStyle.color(&"surface.raised")
			box.border_color = UiStyle.color(&"accent")
			box.border_width = UiStyle.BORDER_CONTROL
	else:
		box = UiStyle.panel_box(&"row_active" if active else &"row")
		box.sized_border = UiStyle.panel_box(&"row").border_width
		if _compact:
			box.content_margin_top = UiStyle.SPACE_1
			box.content_margin_bottom = UiStyle.SPACE_1
	if _portrait:
		box.content_margin_left = UiStyle.SPACE_2
		box.content_margin_right = UiStyle.SPACE_2
	row.add_theme_stylebox_override(&"panel", box)


## The four particle types as the board draws them (spec 15.33: the glass
## bead in the current colours, the flat patterned shape in high contrast),
## so a colour-blind mode can be judged without starting a level. Still
## icons: no digit, no rings, no halo.
func _draw_preview() -> void:
	var count: int = GameTypes.PARTICLE_COLORS.size()
	var cell: float = _preview.size.x / float(maxi(count, 1))
	var radius: float = preview_radius(_preview.size, count)
	for type: int in count:
		var center: Vector2 = Vector2(cell * (float(type) + 0.5), _preview.size.y * 0.5)
		Particle.draw_icon(_preview, center, radius, type)


## Body radius (px) of one particle of the preview, for a preview of `size`
## that shows `count` types side by side (0 when there is none).
static func preview_radius(size: Vector2, count: int) -> float:
	if count <= 0:
		return 0.0
	return minf(size.x / float(count), size.y) * PREVIEW_RADIUS


## The focusable controls of page `index` that are shown, top to bottom.
func _shown_controls(index: int) -> Array[Control]:
	var out: Array[Control] = []
	for control: Control in _page_controls[index]:
		if control.visible and _visible_below_page(control, _pages[index]):
			out.append(control)
	return out


## True when every node between `control` and `page` is visible (the page
## itself may be hidden).
static func _visible_below_page(control: Control, page: Control) -> bool:
	var node: Node = control.get_parent()
	while node != null and node != page:
		if node is CanvasItem and not (node as CanvasItem).visible:
			return false
		node = node.get_parent()
	return node == page


## The first focusable setting of page `index`, or null.
func _first_control(index: int) -> Control:
	var shown: Array[Control] = _shown_controls(index)
	return shown[0] if not shown.is_empty() else null


## Focus order. The tab bar is ONE ROW in every form, also where it is drawn
## in two lines (upright): Left/Right along the shown tabs in their order
## (Main.link_row(): mirrored right to left; wrapping, but not sideways,
## where the row's ends stop and Back may stand at its start), Up from any
## tab to Back, Down from any tab into the page. The links read no place on
## screen, so a new layout of the tab bar needs no new links.
## The page: Up/Down through its settings, Up from
## the first to the tab bar, Down from the last to Back. Back: Down to the tab
## bar, Up to the last setting. The two buttons of an open confirmation sit
## side by side below the button that opened it (upright stacked, Confirm
## above Cancel: Up/Down go through them as drawn and Left/Right still move
## between them, as side by side). Tab / Shift+Tab (_link_tab_order): Back, the
## selected tab only (one stop for the tab bar), every control of the open
## page, Back again.
func _link_focus() -> void:
	if _tab_buttons.is_empty():
		return
	_link_tab_order()
	var tab_button: Button = _tab_buttons[_tab]
	var order: Array[Control] = _shown_controls(_tab)
	var tab_controls: Array[Control] = []
	for button: Button in _tab_buttons:
		if button.visible:
			tab_controls.append(button)
	Shell.link_row(tab_controls, not _sideways)
	# The tab bar follows Back: to its right, or to its left right to left.
	var tabs_side_right: bool = not _back_button.is_layout_rtl()
	_back_button.focus_neighbor_left = _back_button.get_path_to(_back_button if tabs_side_right else tab_button)
	_back_button.focus_neighbor_right = _back_button.get_path_to(tab_button if tabs_side_right else _back_button)
	_back_button.focus_neighbor_bottom = _back_button.get_path_to(tab_button)
	var first: Control = order[0] if not order.is_empty() else _back_button
	var last: Control = order[order.size() - 1] if not order.is_empty() else tab_button
	_back_button.focus_neighbor_top = _back_button.get_path_to(last)
	for button: Button in _tab_buttons:
		button.focus_neighbor_top = button.get_path_to(_back_button)
		button.focus_neighbor_bottom = button.get_path_to(first)
	if _tab_row != null and _back_button.get_parent() == _tab_row and not tab_controls.is_empty():
		# SIDEWAYS, THE HEAD LINE: Back at the start of the tab bar's line,
		# so the first tab's toward-Back side reaches it (one visual line,
		# mirrored right to left), and Back's other side has nothing.
		# After link_row(), which links the tabs among themselves.
		var first_tab: Control = tab_controls[0]
		if tabs_side_right:
			first_tab.focus_neighbor_left = first_tab.get_path_to(_back_button)
		else:
			first_tab.focus_neighbor_right = first_tab.get_path_to(_back_button)
	if order.is_empty():
		return
	Shell.link_column(order, false)
	first.focus_neighbor_top = first.get_path_to(tab_button)
	last.focus_neighbor_bottom = last.get_path_to(_back_button)
	_link_language_flags()
	# A controls row: Left/Right along its buttons; Up/Down leave the row the
	# way its Change button does.
	for entry: BindingRow in _binding_rows:
		var buttons: Array[Control] = [entry.change, entry.add, entry.clear, entry.reset]
		var above: Node = entry.change.get_node_or_null(entry.change.focus_neighbor_top)
		var below: Node = entry.change.get_node_or_null(entry.change.focus_neighbor_bottom)
		Shell.link_row(buttons, false)
		for button: Control in [entry.add, entry.clear, entry.reset]:
			if above != null:
				button.focus_neighbor_top = button.get_path_to(above)
			if below != null:
				button.focus_neighbor_bottom = button.get_path_to(below)
	var open: Confirmation = _open_confirmation()
	if open == null or _tab != TAB_PROGRESS:
		return
	# The question sits between its button and the next setting (or Back).
	var at: int = order.find(open.owner)
	var next: Control = order[at + 1] if at >= 0 and at + 1 < order.size() else _back_button
	if _portrait:
		# Stacked: the button, Confirm, Cancel, the next setting.
		open.owner.focus_neighbor_bottom = open.owner.get_path_to(open.confirm)
		next.focus_neighbor_top = next.get_path_to(open.cancel)
		open.confirm.focus_neighbor_top = open.confirm.get_path_to(open.owner)
		open.confirm.focus_neighbor_bottom = open.confirm.get_path_to(open.cancel)
		open.cancel.focus_neighbor_top = open.cancel.get_path_to(open.confirm)
		open.cancel.focus_neighbor_bottom = open.cancel.get_path_to(next)
	else:
		open.owner.focus_neighbor_bottom = open.owner.get_path_to(open.cancel)
		next.focus_neighbor_top = next.get_path_to(open.cancel)
		for button: Button in [open.cancel, open.confirm]:
			button.focus_neighbor_top = button.get_path_to(open.owner)
			button.focus_neighbor_bottom = button.get_path_to(next)
	open.cancel.focus_neighbor_left = open.cancel.get_path_to(open.confirm)
	open.cancel.focus_neighbor_right = open.cancel.get_path_to(open.confirm)
	open.confirm.focus_neighbor_left = open.confirm.get_path_to(open.cancel)
	open.confirm.focus_neighbor_right = open.confirm.get_path_to(open.cancel)


## Tab / Shift+Tab order (focus_next / focus_previous). The tab bar is one
## stop, the selected tab: Tab from it enters the open page, so a player who
## uses only Tab reaches every setting of the page they chose (Left/Right
## choose the page). From any other tab button (clicked), Tab also enters
## the open page and Shift+Tab returns to Back.
func _link_tab_order() -> void:
	var tab_button: Button = _tab_buttons[_tab]
	var chain: Array[Control] = [_back_button, tab_button]
	for control: Control in _shown_controls(_tab):
		var entry: BindingRow = _binding_row_of(control)
		if entry != null:
			chain.append_array([entry.change, entry.add, entry.clear, entry.reset] as Array[Control])
		elif _language_picker != null and control == _language_picker.focus_target():
			chain.append_array(_language_flags())
		else:
			chain.append(control)
		var open: Confirmation = _open_confirmation()
		if open != null and control == open.owner and _tab == TAB_PROGRESS:
			# In the order drawn: upright Confirm is on top.
			if _portrait:
				chain.append_array([open.confirm, open.cancel] as Array[Control])
			else:
				chain.append_array([open.cancel, open.confirm] as Array[Control])
	for i: int in chain.size():
		var here: Control = chain[i]
		var after: Control = chain[(i + 1) % chain.size()]
		var before: Control = chain[(i - 1 + chain.size()) % chain.size()]
		here.focus_next = here.get_path_to(after)
		here.focus_previous = here.get_path_to(before)
	var page_first: Control = chain[2] if chain.size() > 2 else _back_button
	for button: Button in _tab_buttons:
		if button != tab_button:
			button.focus_next = button.get_path_to(page_first)
			button.focus_previous = button.get_path_to(_back_button)


## The seven flags of the Language row (empty before it is built).
func _language_flags() -> Array[Control]:
	var out: Array[Control] = []
	if _language_picker != null:
		for button: Button in _language_picker.flag_buttons():
			out.append(button)
	return out


## The Language row: Left/Right along the flags (wrapping); Up/Down leave the
## row from any flag the way the active flag (the row's stop) does.
func _link_language_flags() -> void:
	var flags: Array[Control] = _language_flags()
	if flags.is_empty():
		return
	var stop: Control = _language_picker.focus_target()
	var above: Node = stop.get_node_or_null(stop.focus_neighbor_top)
	var below: Node = stop.get_node_or_null(stop.focus_neighbor_bottom)
	var lines: Array = _language_picker.flag_lines()
	if lines.size() > 1:
		# Wrapped (upright): the lines as drawn. The first line leaves the
		# row upwards, the last one downwards; between them Up/Down change
		# line (the flag in the same place: the lines start at one edge and
		# the flags are equally wide, so that is the nearest one).
		Shell.link_lines(lines)
		for i: int in lines.size():
			var line: Array[Control] = lines[i]
			for at: int in line.size():
				var flag: Control = line[at]
				var up: Node = above
				var down: Node = below
				if i > 0:
					var over: Array[Control] = lines[i - 1]
					up = over[mini(at, over.size() - 1)]
				if i < lines.size() - 1:
					var under: Array[Control] = lines[i + 1]
					down = under[mini(at, under.size() - 1)]
				flag.focus_neighbor_top = flag.get_path_to(up) if up != null else NodePath(".")
				flag.focus_neighbor_bottom = flag.get_path_to(down) if down != null else NodePath(".")
		return
	Shell.link_row(flags, true)
	for flag: Control in flags:
		if above != null:
			flag.focus_neighbor_top = flag.get_path_to(above)
		if below != null:
			flag.focus_neighbor_bottom = flag.get_path_to(below)


## The controls row whose Change button is `control`, or null.
func _binding_row_of(control: Control) -> BindingRow:
	for entry: BindingRow in _binding_rows:
		if entry.change == control:
			return entry
	return null


func _set_row_active(row: PanelContainer, active: bool) -> void:
	row.set_meta(Shell.META_ACTIVE, active)
	_style_row(row)


## Shows `text` on the status line and announces it. The announcer speaks an
## operator's sign in words ("Select Kin [+]" is heard as "Select Kin, plus").
func _report(text: String) -> void:
	_status_label.text = text
	_status_room()
	Shell.announce(text)


func _announcer() -> Shell.SrAnnouncer:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(ANNOUNCER_GROUP) as Shell.SrAnnouncer


func _back_description() -> String:
	match return_to:
		Shell.SCREEN_TITLE:
			return I18n.t("Returns to the title screen.")
		Shell.SCREEN_LEVEL_SELECT:
			return I18n.t("Returns to the level select.")
		Shell.SCREEN_GAME:
			return I18n.t("Returns to the level.")
	return I18n.t("Returns to the previous screen.")


func _auto_pulse_timer_label() -> String:
	var index: int = _auto_pulse_timer.selected
	if index < 0 or index >= WaveClock.TIMER_MODES.size():
		return WaveClock.timer_label(WaveClock.TIMER_STANDARD)
	return WaveClock.timer_label(WaveClock.TIMER_MODES[index])


## The name of a colour-blind mode in the active language.
static func _color_blind_name(mode: StringName) -> String:
	if COLOR_BLIND_LABELS.has(mode):
		return I18n.t(str(COLOR_BLIND_LABELS[mode]))
	return String(mode).capitalize()


## The Delete my play data row's text: the web one, or the desktop one.
static func _delete_help() -> String:
	return I18n.t(DELETE_HELP) if PlayTelemetry.is_web() else I18n.t(DELETE_HELP_DESKTOP)


## The level the Graphics option shows.
func _graphics_level() -> StringName:
	var index: int = _graphics.selected
	if index < 0 or index >= LookLevel.GRAPHICS_LEVELS.size():
		return LookLevel.GRAPHICS_DEFAULT
	return LookLevel.GRAPHICS_LEVELS[index]


## The level the Vibration option shows.
func _vibration_level() -> StringName:
	var index: int = _vibration.selected
	if index < 0 or index >= HapticsPlan.LEVELS.size():
		return HapticsPlan.LEVEL_DEFAULT
	return HapticsPlan.LEVELS[index]


## The Vibration row's help text, also the option's description and tooltip:
## what vibrates, or, in a browser that cannot vibrate and with no
## controller, that plainly (spec 15.18, amended 2026-12-03).
func _vibration_help_text() -> String:
	var driver: Haptics = _haptics()
	if driver != null and driver.browser_cannot_vibrate():
		return I18n.t("This device's browser cannot vibrate. iPhone and iPad browsers have no vibration.")
	return I18n.t("Short, soft pulses on a phone or a game controller. Nothing when a try ends without a win.")


## Main's vibration driver, or null (the screen run on its own).
func _haptics() -> Haptics:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(Haptics.GROUP) as Haptics


func _color_blind_label() -> String:
	var index: int = _color_blind.selected
	if index < 0 or index >= Shell.SettingsScript.COLOR_BLIND_MODES.size():
		return I18n.t("Off")
	return _color_blind_name(Shell.SettingsScript.COLOR_BLIND_MODES[index])


# ----------------------------------------------------------------------------
# Controls (key bindings)
# ----------------------------------------------------------------------------

## One row of the Controls tab.
class BindingRow:
	extends RefCounted
	var action: StringName = &""
	var row: PanelContainer = null
	var keys_label: Label = null
	var caps: RichTextLabel = null
	var grid: GridContainer = null
	var change: Button = null
	var add: Button = null
	var clear: Button = null
	var reset: Button = null


## The bindings this screen shows and edits (the player's).
func _bindings() -> KeyBindings:
	return KeyBindings.active()


## The hint at the bottom of the screen, with the keys as they are bound now.
func key_hint_text() -> String:
	var bindings: KeyBindings = _bindings()
	return I18n.t("%s move between settings. %s change a slider or move along a row. %s toggles or opens. %s. %s goes back.") % [
		bindings.pair_text(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN),
		bindings.pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT),
		bindings.describe(KeyBindings.ACCEPT),
		_tab_keys_text(false),
		bindings.describe(KeyBindings.BACK),
	]


## key_hint_text() with every key as a keycap token (Keycap.cap_token());
## Keycap.plain_text() of it is key_hint_text().
func key_hint_caps_text() -> String:
	var bindings: KeyBindings = _bindings()
	return I18n.t("%s move between settings. %s change a slider or move along a row. %s toggles or opens. %s. %s goes back.") % [
		_pair_caps(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN),
		_pair_caps(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT),
		KeyBindings.join_labels(_capped(bindings.labels_for(KeyBindings.ACCEPT))),
		_tab_keys_text(true),
		KeyBindings.join_labels(_capped(bindings.labels_for(KeyBindings.BACK))),
	]


## True when the Ctrl+Tab shortcut is named on screen: not on the web, where
## the browser keeps Ctrl+Tab and Ctrl+Page Up / Down for its own tabs (the
## shortcut still works where the browser lets it through).
static func tab_shortcut_shown() -> bool:
	return not OS.has_feature("web")


## "Ctrl+Tab and Ctrl+Shift+Tab switch tabs" (fixed keys, not actions, so not
## rebindable), or on the web "Left and Right on the tab bar switch tabs", as
## keycap tokens when `caps`.
func _tab_keys_text(caps: bool) -> String:
	if not tab_shortcut_shown():
		var sideways: String = _pair_caps(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT) if caps else _bindings().pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT)
		return I18n.t("%s on the tab bar switch tabs") % sideways
	var names: PackedStringArray = PackedStringArray(["Ctrl+Tab", "Ctrl+Shift+Tab"])
	if caps:
		names = _capped(names)
	return I18n.t("%s switch tabs") % KeyBindings.join_labels(names, "and")


## KeyBindings.pair_text() with every key as a keycap token.
func _pair_caps(first: StringName, second: StringName) -> String:
	var fixed: PackedStringArray = PackedStringArray()
	for action: StringName in [first, second]:
		for key: Key in KeyBindings.fixed_keys(action):
			if not KeyBindings.UNLISTED_KEYS.has(key):
				fixed.append(Keycap.cap_token(KeyBindings.display_label(key)))
				break
	var custom: PackedStringArray = _capped(_bindings().custom_labels([first, second]))
	var text: String = KeyBindings.join_labels(fixed, "and")
	if custom.is_empty():
		return text
	if text.is_empty():
		return KeyBindings.join_labels(custom, "and")
	return I18n.t("%s (or %s)") % [text, KeyBindings.join_labels(custom, "and")]


static func _capped(labels: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for text: String in labels:
		out.append(Keycap.cap_token(text))
	return out


## True while the screen waits for the key of a Change or Add.
func is_capturing_key() -> bool:
	return _capture_action != &""


## The action the screen is waiting for a key for (&"" = none).
func capture_action() -> StringName:
	return _capture_action


## Ends a key capture without changing anything. `announce_it` says so on the
## status line and to the screen reader.
func cancel_key_capture(announce_it: bool = true) -> void:
	if not is_capturing_key():
		return
	var action: StringName = _capture_action
	_end_capture()
	if announce_it:
		var keys: String = _bindings().describe(action)
		if keys.is_empty():
			_report(I18n.t("Cancelled. %s still has no key.") % KeyBindings.action_name(action))
		else:
			_report(I18n.t("Cancelled. %s is still %s.") % [KeyBindings.action_name(action), keys])


func _end_capture() -> void:
	_capture_action = &""
	_capture_adding = false
	_capture_button = null
	_update_binding_texts()


## What a row shows under the action name: "Up arrow (always) or W", "R",
## "No key".
func _keys_summary(action: StringName) -> String:
	var bindings: KeyBindings = _bindings()
	var parts: PackedStringArray = PackedStringArray()
	var fixed: String = bindings.describe_fixed(action)
	if not fixed.is_empty():
		parts.append(I18n.t("%s (always)") % fixed)
	for key: Key in bindings.custom_keys(action):
		parts.append(KeyBindings.display_label(key))
	if parts.is_empty():
		return I18n.t("No key")
	return KeyBindings.join_labels(parts)


## _keys_summary() with every key as a keycap token (Keycap.cap_token()).
func _keys_caps(action: StringName) -> String:
	var bindings: KeyBindings = _bindings()
	var parts: PackedStringArray = PackedStringArray()
	var fixed: PackedStringArray = PackedStringArray()
	for key: Key in KeyBindings.fixed_keys(action):
		if not KeyBindings.UNLISTED_KEYS.has(key):
			fixed.append(Keycap.cap_token(KeyBindings.display_label(key)))
	if not fixed.is_empty():
		parts.append(I18n.t("%s (always)") % KeyBindings.join_labels(fixed))
	for key: Key in bindings.custom_keys(action):
		parts.append(Keycap.cap_token(KeyBindings.display_label(key)))
	if parts.is_empty():
		return I18n.t("No key")
	return KeyBindings.join_labels(parts)


## Key names, spoken names and descriptions of every controls row, and the
## key hint at the bottom.
func _update_binding_texts() -> void:
	var bindings: KeyBindings = _bindings()
	var body: int = _type_size(&"body")
	for entry: BindingRow in _binding_rows:
		var action: StringName = entry.action
		var action_name: String = KeyBindings.action_spoken_name(action)
		var summary: String = _keys_summary(action)
		var capturing: bool = _capture_action == action
		entry.keys_label.text = I18n.t("Press a key now. %s cancels.") % KeyBindings.display_label(KEY_ESCAPE) if capturing else summary
		entry.keys_label.set_meta(Shell.META_COLOR, &"accent" if capturing else &"muted")
		Shell.restyle(entry.keys_label)
		var caps_text: String = I18n.t("Press a key now. %s cancels.") % Keycap.cap_token(KeyBindings.display_label(KEY_ESCAPE)) if capturing else _keys_caps(action)
		Keycap.fill_rich_text(entry.caps, caps_text, body, Shell.color(&"accent" if capturing else &"muted"))

		var fixed: String = bindings.describe_fixed(action)
		var keeps: String = (" " + I18n.t("%s always works.") % fixed) if not fixed.is_empty() else ""
		var defaults: PackedStringArray = PackedStringArray()
		for key: Key in KeyBindings.default_keys(action):
			defaults.append(KeyBindings.display_label(key))
		var default_text: String = KeyBindings.join_labels(defaults)

		entry.change.accessibility_name = I18n.t("%s: %s. Change key") % [action_name, summary]
		# Add stands after Change: on its right, or on its left right to left.
		var toward_add: StringName = KeyBindings.MOVE_LEFT if entry.change.is_layout_rtl() else KeyBindings.MOVE_RIGHT
		entry.change.accessibility_description = I18n.t("Press %s, then press the new key. It replaces the keys you set.%s Escape cancels. %s reaches Add, Clear and Reset.") % [
			bindings.describe(KeyBindings.ACCEPT), keeps, bindings.describe(toward_add)]
		entry.add.accessibility_name = I18n.t("Add a key for %s") % action_name
		entry.add.accessibility_description = I18n.tn("Press it, then press the extra key. Up to %d key of your own. Escape cancels.", "Press it, then press the extra key. Up to %d keys of your own. Escape cancels.", KeyBindings.MAX_KEYS) % KeyBindings.MAX_KEYS
		entry.clear.accessibility_name = I18n.t("Clear the keys of %s") % action_name
		entry.clear.accessibility_description = I18n.t("Removes the keys you set.") + keeps
		entry.reset.accessibility_name = I18n.t("Reset %s") % action_name
		entry.reset.accessibility_description = (I18n.t("Back to the default: %s.") % default_text) if not default_text.is_empty() else I18n.t("Back to the default: no key of your own.")
		for button: Button in [entry.change, entry.add, entry.clear, entry.reset]:
			button.tooltip_text = button.accessibility_description
	if _key_hint != null:
		_key_hint.text = key_hint_text()
	if _key_hint_caps != null:
		Keycap.fill_rich_text(_key_hint_caps, key_hint_caps_text(), _type_size(&"caption"), Shell.color(&"muted"))
	if _reset_keys_button != null:
		_reset_keys_button.text = I18n.t("Press again to reset") if _reset_keys_armed else I18n.t("Reset all controls")
		_reset_keys_button.accessibility_name = I18n.t("Reset all controls")
		_reset_keys_button.accessibility_description = I18n.t("Press again to put every key back to its default.") if _reset_keys_armed else I18n.t("Puts every key back to its default. Press twice to confirm.")


func _on_bindings_changed(_action: StringName) -> void:
	_update_texts()


## Change (`adding` false) or Add (`adding` true) was pressed: wait for a key.
## Pressing the same button again cancels.
func _on_capture_pressed(entry: BindingRow, adding: bool) -> void:
	var button: Button = entry.add if adding else entry.change
	if is_capturing_key():
		var same: bool = _capture_button == button
		cancel_key_capture(same)
		if same:
			return
	var action_name: String = KeyBindings.action_name(entry.action)
	if adding and _bindings().custom_keys(entry.action).size() >= KeyBindings.MAX_KEYS:
		_report(I18n.t("%s already has %d keys. Change or clear them first.") % [action_name, KeyBindings.MAX_KEYS])
		return
	# The capture belongs to its button: it ends when the button loses focus,
	# so the button has to have it (a press from code does not move focus).
	# Focusing it also shows the Controls tab, before the capture starts.
	if not button.has_focus():
		Shell.focus_silently(button)
	_capture_action = entry.action
	_capture_adding = adding
	_capture_button = button
	_update_binding_texts()
	if adding:
		_report(I18n.t("Press a key to add for %s. Escape cancels.") % action_name)
	else:
		_report(I18n.t("Press a key for %s. Escape cancels.") % action_name)


## A key arrived during a capture. An accepted key ends the capture; a
## refused one (reserved, used by another action) keeps it open.
func _capture_key(code: Key) -> void:
	var bindings: KeyBindings = _bindings()
	var action: StringName = _capture_action
	var adding: bool = _capture_adding
	var verdict: KeyBindings.Result = bindings.check(action, code, adding)
	if not verdict.ok:
		_report(I18n.t("%s Press another key, or Escape to cancel.") % verdict.message)
		return
	# End the capture first: the change refreshes the rows through `changed`.
	_end_capture()
	var result: KeyBindings.Result = bindings.add_key(action, code) if adding else bindings.rebind(action, code)
	Shell.notify_pressed()
	_report(result.message)


func _on_capture_focus_lost(button: Button) -> void:
	if is_capturing_key() and _capture_button == button:
		cancel_key_capture()


func _on_clear_pressed(entry: BindingRow) -> void:
	cancel_key_capture(false)
	_report(_bindings().clear(entry.action).message)


func _on_reset_action_pressed(entry: BindingRow) -> void:
	cancel_key_capture(false)
	_report(_bindings().reset_action(entry.action).message)


## "Reset all controls": the first press asks, the second one resets.
func _on_reset_keys_pressed() -> void:
	cancel_key_capture(false)
	var bindings: KeyBindings = _bindings()
	if bindings.is_all_default():
		_reset_keys_armed = false
		_update_binding_texts()
		_report(I18n.t("All controls already use their default keys."))
		return
	if not _reset_keys_armed:
		_reset_keys_armed = true
		TapGuard.changed()
		_update_binding_texts()
		_report(I18n.t("Reset every key to its default? Press again to confirm, or move away to keep your keys."))
		return
	_reset_keys_armed = false
	bindings.reset_all()
	_update_binding_texts()
	_report(I18n.t("All controls are back to their default keys."))


func _disarm_reset_keys() -> void:
	if _reset_keys_armed:
		_reset_keys_armed = false
		_update_binding_texts()


static func _percent(value: float) -> String:
	return I18n.t_noted("%d%% (a percentage)") % roundi(value)


static func _spoken_percent(value: float) -> String:
	return I18n.tn("%d percent", "%d percent", roundi(value)) % roundi(value)


static func _stars_text(stars: int) -> String:
	return I18n.tn("%d star", "%d stars", stars) % stars


# ----------------------------------------------------------------------------
# SIDEWAYS: THE HEAD LINE and ONE FULL ROW (see the header)
# ----------------------------------------------------------------------------

## The least width at which `text` stands on at most two lines, broken
## between words only.
static func two_line_width(face: Font, text: String, px: int) -> float:
	var words: PackedStringArray = text.split(" ", false)
	var least: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	for i: int in range(1, words.size()):
		least = minf(least, _widest_word(face, PackedStringArray([" ".join(words.slice(0, i)), " ".join(words.slice(i))]), px))
	return least


## How the tabs `names` stand side by side in `room` px (the room of their
## texts alone): {"px": the type, "lines": the lines of text of a name,
## "widths": the width of each text}. Each name on one line, in the largest
## type from `base_px` down to `line_px`; else on up to two lines, together
## no higher than `height`, in the largest type down to
## UiStyle.MIN_TEXT_PX. "px" is 0 when they do not fit at all.
static func tab_line(face: Font, base_px: int, line_px: int, names: PackedStringArray, room: float, height: float) -> Dictionary:
	for lines: int in [1, 2]:
		for px: int in range(base_px, (line_px if lines == 1 else UiStyle.MIN_TEXT_PX) - 1, -1):
			if lines == 2 and face.get_multiline_string_size("A\nA", HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).y > height:
				continue
			var widths: PackedFloat32Array = PackedFloat32Array()
			var total: float = 0.0
			for text: String in names:
				var width: float = two_line_width(face, text, px) if lines == 2 else face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
				widths.append(ceilf(width) + 1.0)
				total += ceilf(width) + 1.0
			if total <= room:
				return {"px": px, "lines": lines, "widths": widths}
	return {"px": 0, "lines": 0, "widths": PackedFloat32Array()}


## What THE HEAD LINE holds in the window's width: {"form": HEAD_TITLE,
## HEAD_TABS or HEAD_TWO_LINES, "title_px": the title's type on the line,
## "tabs": tab_line()}. At page_scrolls the head is in the page: two lines.
func _head_fit() -> Dictionary:
	var face: Font = _tab_buttons[0].get_theme_font(&"font")
	var base_px: int = Shell.font_px(int(_tab_buttons[0].get_meta(Shell.META_FONT, _type_size(&"label"))))
	var line_px: int = mini(base_px, UiStyle.text_px(_type_size(&"caption")))
	var names: PackedStringArray = PackedStringArray()
	for button: Button in _tab_buttons:
		if button.visible:
			names.append(button.text)
	var box: StyleBox = _tab_buttons[0].get_theme_stylebox(&"normal")
	var height: float = maxf(float(HEAD_LINE_MAX), float(UiStyle.px(HEAD_LINE_MAX))) - (box.get_minimum_size().y if box != null else 0.0)
	var room: float = get_viewport_rect().size.x - float(UiStyle.SPACE_4 * 2)
	var in_page: bool = _give.has(SIDE_PAGE_SCROLLS)
	if in_page and _pages_stack.size.x >= 1.0:
		room = minf(room, _pages_stack.size.x)
	room -= _tab_pad() * float(names.size()) + float(_tabs_bar.get_theme_constant(&"h_separation") * (names.size() - 1))
	var back: float = _back_button.get_combined_minimum_size().x
	if not in_page:
		# The title at the tabs' own size beside Back, while the tabs' type
		# stays readable; it then grows as far as the line has room left.
		var title_px: int = Shell.font_px(_type_size(&"label"))
		var title_room: float = room - back - float(UiStyle.SPACE_3 * 2)
		var tabs: Dictionary = tab_line(face, base_px, line_px, names, title_room - _title_line_width(title_px), height)
		if int(tabs["px"]) >= line_px:
			for width: float in tabs["widths"] as PackedFloat32Array:
				title_room -= width
			var title_face: Font = _title.get_theme_font(&"font")
			var most: int = Shell.font_px(int(_title.get_meta(Shell.META_FONT, _type_size(&"title"))))
			while title_px < most and _title_line_width(title_px + 1) <= title_room and title_face.get_height(title_px + 1) <= height:
				title_px += 1
			return {"form": HEAD_TITLE, "title_px": title_px, "tabs": tabs}
		tabs = tab_line(face, base_px, line_px, names, room - back - float(UiStyle.SPACE_2), height)
		if int(tabs["px"]) > 0:
			return {"form": HEAD_TABS, "title_px": 0, "tabs": tabs}
	return {"form": HEAD_TWO_LINES, "title_px": 0, "tabs": tab_line(face, base_px, line_px, names, room, height)}


## The width of the whole title on one line at `px`.
func _title_line_width(px: int) -> float:
	return ceilf(_title.get_theme_font(&"font").get_string_size(TranslationServer.translate(_title.text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0


## What stands on THE HEAD LINE now (HEAD_TITLE, HEAD_TABS, HEAD_TWO_LINES;
## &"" in the other forms; tests).
func head_form() -> StringName:
	return _head_form


## THE HEAD LINE: puts Back, the title, the readout and the tab bar where
## _head_fit() says, and gives the tabs their type and widths. The same
## window, font scale and steps always give the same head. Keeps the focus,
## and links it again when a part has moved.
func _place_head() -> void:
	if _tab_buttons.is_empty() or _page_head == null or _footer == null or not is_inside_tree():
		return
	var fit: Dictionary = _head_fit()
	var focused: Control = get_viewport().gui_get_focus_owner()
	var homes: Array[Node] = [_back_button.get_parent(), _header.get_parent(), _tab_row.get_parent()]
	_head_form = fit["form"]
	var two_lines: bool = _head_form == HEAD_TWO_LINES
	# Back: at the start of the tabs' line, or of a line of its own.
	var back_home: Container = _header if two_lines else _tab_row
	if _back_button.get_parent() != back_home:
		AriaSupport.move_subtree(_back_button, back_home, false)
	back_home.move_child(_back_button, 0)
	# The title: after Back on either line, else over the page. The readout
	# goes with it, but has no place on the tabs' line: the lit tab says it.
	var title_home: Container = _tab_row if _head_form == HEAD_TITLE else (_header if two_lines else _head_text)
	var readout_home: Container = _header if _head_form == HEAD_TITLE else title_home
	for pair: Array in [[_title, title_home], [_readout, readout_home]]:
		if (pair[0] as Control).get_parent() != pair[1]:
			AriaSupport.move_subtree(pair[0] as Control, pair[1] as Container, false)
	title_home.move_child(_title, 0 if title_home == _head_text else 1)
	readout_home.move_child(_readout, readout_home.get_child_count() - 1)
	_header.visible = two_lines
	_head_text.visible = _head_form == HEAD_TABS
	_title.size_flags_horizontal = Control.SIZE_FILL if _head_form == HEAD_TITLE else Control.SIZE_EXPAND_FILL
	_tab_row.add_theme_constant_override(&"separation", UiStyle.SPACE_3 if _head_form == HEAD_TITLE else UiStyle.SPACE_2)
	if _head_form == HEAD_TITLE:
		_title.add_theme_font_size_override(&"font_size", int(fit["title_px"]))
		_title.custom_minimum_size = Vector2(_title_line_width(int(fit["title_px"])), 0.0)
	# page_scrolls: the head's lines in their order at the top of the page;
	# else over the page panel.
	var in_page: bool = _give.has(SIDE_PAGE_SCROLLS)
	var header_home: Container = _page_head if in_page else _layout
	if _header.get_parent() != header_home:
		AriaSupport.move_subtree(_header, header_home, false)
	header_home.move_child(_header, 0)
	var row_home: Container = _page_head if in_page else _deck
	if _tab_row.get_parent() != row_home:
		AriaSupport.move_subtree(_tab_row, row_home, false)
	row_home.move_child(_tab_row, 1 if in_page else 0)
	_page_head.move_child(_head_text, _page_head.get_child_count() - 1)
	_page_head.visible = in_page or _head_form == HEAD_TABS
	_pages_stack.move_child(_page_head, 0)
	_fill_page()
	var tabs: Dictionary = fit["tabs"]
	var widths: PackedFloat32Array = tabs["widths"]
	var at: int = 0
	# Beside Back every tab is as high as Back: the line is level and the
	# tabs stand on the page.
	var high: float = maxf(float(UiStyle.SIZE_TAB), 0.0 if two_lines else _back_button.get_combined_minimum_size().y)
	for button: Button in _tab_buttons:
		button.add_theme_font_size_override(&"font_size", maxi(int(tabs["px"]), UiStyle.MIN_TEXT_PX))
		button.custom_minimum_size.y = high
		if button.visible:
			button.custom_minimum_size.x = maxf(UiStyle.SIZE_TARGET, widths[at] + _tab_pad()) if at < widths.size() else UiStyle.SIZE_TARGET
			at += 1
	if homes != ([_back_button.get_parent(), _header.get_parent(), _tab_row.get_parent()] as Array[Node]):
		_link_focus()
	if focused != null and is_instance_valid(focused) and focused.is_inside_tree() and not focused.has_focus():
		Shell.focus_silently(focused)


## The SIDEWAYS_STEPS taken now (tests).
func side_steps() -> Array[StringName]:
	return _give.taken_steps() if _give != null else ([] as Array[StringName])


## Whether the page shows less than one full row: the open tab's first row
## is not wholly inside the page as the page opens (page_top()). A title
## over the page is above the fold then; from page_scrolls the page opens at
## its top (Back in view) and must hold the row once that head, with Back
## and the tabs, has scrolled away.
func page_short() -> bool:
	if _scroll == null or _tab < 0 or _tab >= _pages.size():
		return false
	for row: Node in _pages[_tab].get_children():
		if row is PanelContainer and (row as Control).visible:
			var top: float = _scroll.get_global_rect().position.y - float(_scroll.scroll_vertical)
			var bottom: float = (row as Control).get_global_rect().end.y - top - float(_head_offset())
			return bottom > _scroll.size.y + 0.5
	return false


## Where a page opens (scroll_vertical): at its top, or, with the title and
## the readout over the page (HEAD_TABS), at its first row, the title's
## line just above the fold (the scroll bar shows it is there). From
## page_scrolls Back is in the page and the page opens at its top.
func page_top() -> int:
	if _page_head != null and _page_head.is_ancestor_of(_back_button):
		return 0
	return _head_offset()


## The height of the page's head (PageHead and the gap under it) while it
## is shown, else 0.
func _head_offset() -> int:
	if not _sideways or _page_head == null or not _page_head.visible:
		return 0
	return int(ceilf(_page_head.size.y + float(_pages_stack.get_theme_constant(&"separation"))))


## SIDEWAYS, HEAD_TABS: a page that scrolls, but by less than the title's line
## over it, could not open at its first row and stood with that line cut
## through (Sound at 568x270). It gets the missing height as empty room under
## its last row. A page that shows whole needs none: the line shows too.
## While the status line comes, the page is 0 px high for a moment; the room
## taken away then let the page slip back over the title's line.
func _fill_page() -> void:
	if _page_margin == null or _scroll == null or _scroll.size.y < 1.0:
		return
	var least: int = UiStyle.SPACE_3
	var spare: float = _scroll.size.y - _pages_stack.get_combined_minimum_size().y \
			- float(_page_margin.get_theme_constant(&"margin_top") + least)
	var room: int = least
	if _head_form == HEAD_TABS and spare < 0.0:
		room += maxi(0, ceili(float(page_top()) + spare))
	if _page_margin.get_theme_constant(&"margin_bottom") != room:
		_page_margin.add_theme_constant_override(&"margin_bottom", room)


## The fit has settled: a page just opened (entry, another tab) stands where
## it opens (_place_page()).
func _on_side_settled() -> void:
	if _open_at_row:
		_open_at_row = false
		_place_page()


## Puts a page that just opened where it opens: at page_top(), and from
## there only as far as a control that was asked for needs (the flags after
## a change of language, focus_language_picker()). The first control of the
## page is not asked for: it has the focus because something must, and on a
## touch phone nothing shows it. The focus is given before the rows have
## their width, and ScrollContainer.follow_focus then scrolls to where the
## control stood, so this runs once they have it.
func _place_page() -> void:
	if _scroll == null or _tab < 0 or _tab >= _pages.size():
		return
	var at: float = float(page_top())
	var focused: Control = get_viewport().gui_get_focus_owner()
	var asked: bool = focused != null and _pages[_tab].is_ancestor_of(focused) and (focused != _first_control(_tab) or Keycap.hints_shown())
	if asked:
		# Its whole row where the page has the height for it.
		var shown: Control = focused
		for row: Node in _pages[_tab].get_children():
			if row is PanelContainer and row.is_ancestor_of(focused) and (row as Control).size.y <= _scroll.size.y:
				shown = row
		# Measured in the page itself: a new scroll moves the rows only at
		# the next layout.
		var page_y: float = (_scroll.get_child(0) as Control).get_global_rect().position.y
		var ring: float = float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST + UiStyle.FOCUS_GAP + 2)
		at = maxf(at, shown.get_global_rect().end.y + ring - page_y - _scroll.size.y)
		at = minf(at, maxf(0.0, shown.get_global_rect().position.y - ring - page_y))
	_scroll.scroll_vertical = roundi(at)


## SIDEWAYS: the status line takes no room while it says nothing (its line
## and its gap were an empty strip under the page); a line that says
## something may make the page short.
func _status_room() -> void:
	if not _sideways or _status_label == null:
		return
	_status_label.visible = not _status_label.text.is_empty()
	# A footer that shows nothing takes no gap either.
	var empty: bool = true
	for child: Node in _footer.get_children():
		if child is Control and (child as Control).visible and (child as Control).get_combined_minimum_size().y > 0.0:
			empty = false
	# (only the deck and the footer are left on the screen's own column).
	var header_in_column: bool = _header.get_parent() == _layout and _header.visible
	_layout.add_theme_constant_override(&"separation", 0 if empty and not header_in_column else UiStyle.SPACE_1)
	_give.measure()


## Places the parts for the steps taken (_give); the same steps always
## give the same screen.
func _apply_side_step() -> void:
	var gaps: bool = _give.has(SIDE_GAPS)
	_margin.add_theme_constant_override(&"margin_top", UiStyle.SPACE_1 if gaps else UiStyle.SPACE_2)
	_margin.add_theme_constant_override(&"margin_bottom", UiStyle.SPACE_1 if gaps else UiStyle.SPACE_2)
	if _page_panel != null:
		_page_panel.add_theme_stylebox_override(&"panel", _page_box())
	_fit_portrait()
	_status_room()
	if _give.has(SIDE_PAGE_SCROLLS) and not _opened_at_top:
		# Opened at its top, Back in view, once a visit: a later re-fit
		# (a resize) keeps the player's place.
		_opened_at_top = true
		_scroll.set_deferred(&"scroll_vertical", 0)
	_link_focus()


# ----------------------------------------------------------------------------
# Controls -> state
# ----------------------------------------------------------------------------

func _on_setting_changed(key: StringName, _value: Variant) -> void:
	# The widths the held rows were measured at belong to the old font and
	# look (_fit_row()).
	_row_side_failed.clear()
	_sync()
	_apply_settings()
	if _sideways and key in [&"font_scale", &"high_contrast"]:
		_give.restart()


func _on_high_contrast_toggled(on: bool) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_high_contrast(on)
	_sync()
	_report(I18n.t("High contrast on.") if on else I18n.t("High contrast off."))


func _on_reduced_motion_toggled(on: bool) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_reduced_motion(on)
	_sync()
	_report(I18n.t("Reduced motion on.") if on else I18n.t("Reduced motion off."))


func _on_show_all_toggled(on: bool) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_show_all_controls(on)
	_sync()
	_report(I18n.t("Later controls shown early.") if on else I18n.t("Controls follow the level."))


func _on_color_blind_selected(index: int) -> void:
	var modes: Array[StringName] = Shell.SettingsScript.COLOR_BLIND_MODES
	if index < 0 or index >= modes.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_color_blind_mode(modes[index])
	_sync()
	_report(I18n.t("Colour-blind mode: %s.") % _color_blind_label())


func _on_auto_pulse_timer_selected(index: int) -> void:
	if index < 0 or index >= WaveClock.TIMER_MODES.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_auto_pulse_timer(WaveClock.TIMER_MODES[index])
	_sync()
	_report(I18n.t("Auto-pulse timer: %s.") % _auto_pulse_timer_label())


func _on_graphics_selected(index: int) -> void:
	if index < 0 or index >= LookLevel.GRAPHICS_LEVELS.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_graphics(LookLevel.GRAPHICS_LEVELS[index])
	_sync()
	_report(I18n.t("Graphics: %s.") % LookLevel.graphics_label(_graphics_level()))


func _on_vibration_selected(index: int) -> void:
	if index < 0 or index >= HapticsPlan.LEVELS.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_haptics(HapticsPlan.LEVELS[index])
	_sync()
	var driver: Haptics = _haptics()
	if _vibration_level() != HapticsPlan.LEVEL_OFF and driver != null and driver.browser_cannot_vibrate():
		_report(I18n.t("Vibration: %s. This device's browser cannot vibrate.") % HapticsPlan.level_label(_vibration_level()))
		return
	_report(I18n.t("Vibration: %s.") % HapticsPlan.level_label(_vibration_level()))


func _on_share_selected(index: int) -> void:
	if index < 0 or index >= PlayReport.DETAIL_LEVELS.size():
		return
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null and PlayReport.sends_attempts(PlayReport.DETAIL_LEVELS[index]) \
			and settings_node.play_data_age_ok != Shell.SettingsScript.AGE_YES:
		# Results only and Detailed are for players aged 16 and over: ask first.
		_age_pending = index
		var stored: int = maxi(PlayReport.DETAIL_LEVELS.find(settings_node.share_play_data), 0)
		_age_confirmation.cancelled_text = I18n.t("Share play data: %s.") % I18n.t(SHARE_LABELS[stored])
		_open_question(_age_confirmation, I18n.t(PlayDataConsent.AGE_YES), I18n.t("%s No is selected. Press %s for Yes."))
		return
	_store_share(index)


## Stores the Share choice `index` (with the current terms; it answers the
## title screen's question too) and reports it.
func _store_share(index: int) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	var detailed_again: bool = settings_node != null and PlayReport.DETAIL_LEVELS[index] == PlayReport.DETAIL_DETAILED \
			and settings_node.share_play_data == PlayReport.DETAIL_DETAILED
	if settings_node != null:
		settings_node.set_play_data_terms(PlayReport.TERMS_VERSION)
		settings_node.set_play_data_terms_seen(PlayReport.TERMS_VERSION)
		settings_node.set_share_play_data(PlayReport.DETAIL_LEVELS[index])
		# Choosing here answers the title screen's question too.
		settings_node.set_play_data_asked(true)
	var driver: PlayTelemetry = _telemetry()
	if detailed_again and driver != null:
		# The level did not change, so no setting_changed tells the sender.
		driver.detailed_picked_again()
	_sync()
	var note: String = "" if PlayTelemetry.is_web() else " " + I18n.t("Only the web version sends play data.")
	if PlayTelemetry.is_web() and driver != null and driver.is_busy() \
			and PlayReport.DETAIL_LEVELS[index] != PlayReport.DETAIL_DETAILED:
		note = " " + I18n.t("One batch already on its way may still arrive; Delete my play data removes it.")
	_report(I18n.t("Share play data: %s.") % _share_label() + note)


## The age question's answer (see the header): "Yes" stores the waiting
## choice, "No" puts the option back.
func _on_age_answered(ok: bool) -> void:
	var index: int = _age_pending
	_age_pending = -1
	_age_confirmation.panel.visible = false
	var settings_node: Shell.SettingsScript = Shell.settings()
	var was_sharing: bool = settings_node != null and PlayReport.sends_attempts(settings_node.share_play_data)
	if settings_node != null:
		settings_node.set_play_data_age_ok(ok)
	_link_focus()
	Shell.focus_silently(_share_option)
	if ok and index >= 0:
		_store_share(index)
		return
	_sync()
	var text: String = I18n.t("Share play data: %s.") % _share_label()
	if not ok and was_sharing:
		# PlayTelemetry asked the server to delete what this browser sent.
		var failed: bool = PlayDataConsent.age_delete_failed_now(get_tree() if is_inside_tree() else null)
		var driver: PlayTelemetry = _telemetry()
		if not failed and driver != null and driver.is_busy(PlayTelemetry.KIND_DELETE) \
				and not driver.delete_finished.is_connected(_on_age_delete_finished):
			driver.delete_finished.connect(_on_age_delete_finished, CONNECT_ONE_SHOT)
		text = "%s %s" % [text, I18n.t(PlayDataConsent.AGE_DELETE_FAILED) if failed else I18n.t(PlayDataConsent.AGE_NO_DELETES)]
	_report(text)


## The delete a "No" to the age question asked for ended: a failed one is
## said (PlayTelemetry sends it again by itself), a confirmed one is not.
func _on_age_delete_finished(ok: bool) -> void:
	if not ok:
		_report(I18n.t(PlayDataConsent.AGE_DELETE_FAILED))


## True while the age question under the Share row is open.
func is_age_confirmation_open() -> bool:
	return _age_confirmation != null and _age_confirmation.is_open()


## The Share play data row's help (see the header).
func _share_help() -> String:
	return " ".join(_share_help_parts())


## _share_help() as the paragraphs of the row: one for each sentence of what
## is sent, then the notes for this player and the link.
func _share_help_parts() -> PackedStringArray:
	var parts: PackedStringArray = PlayDataConsent.paragraphs(I18n.t(SHARE_HELP) if PlayTelemetry.is_web() else I18n.t(SHARE_HELP_DESKTOP))
	var settings_node: Shell.SettingsScript = Shell.settings()
	if PlayTelemetry.is_web() and settings_node != null and settings_node.share_play_data == PlayReport.DETAIL_DETAILED \
			and settings_node.play_data_terms < PlayReport.TERMS_VERSION:
		parts.append(I18n.t(KEPT_EARLIER_DETAILED))
	if settings_node != null and settings_node.play_data_age_ok == Shell.SettingsScript.AGE_NO:
		# On screen, not only in the items' tooltips (touch has none).
		parts.append(I18n.t(PlayDataConsent.AGE_ONLY_NOTE))
	parts.append(I18n.t(PlayDataConsent.LINK_TEXT))
	return parts


## The choice the Share play data option shows.
func _share_label() -> String:
	var index: int = _share_option.selected
	if index < 0 or index >= SHARE_LABELS.size():
		index = 0
	return I18n.t(SHARE_LABELS[index])


func _delete_question() -> String:
	if not PlayTelemetry.is_web():
		return "%s %s" % [I18n.t("Delete your play data?"), I18n.t(DELETE_HELP_DESKTOP)]
	return I18n.t("Delete your play data? The test server deletes every attempt this browser sent, and you get a new tester number. Sharing stays as it is. This cannot be undone.")


## Main's play data sender, or null (the screen run on its own).
func _telemetry() -> PlayTelemetry:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(PlayTelemetry.GROUP) as PlayTelemetry


func _on_vibration_test_pressed() -> void:
	var driver: Haptics = _haptics()
	if driver != null and driver.play_test():
		# "Sent", not "played": the game cannot know that anything moved (a
		# phone in silent mode, a browser that accepts the call and does nothing).
		_report(I18n.t("Vibration test sent. If you felt nothing, check the device's silent mode and vibration setting."))
	elif driver != null and driver.browser_cannot_vibrate():
		_report(_vibration_help_text())
	else:
		_report(I18n.t("Nothing here can vibrate right now."))


## A controller was plugged in or out: show or hide the Test button, and
## write the row's help text again.
func _on_vibration_availability_changed() -> void:
	_sync()


func _on_sr_toggled(on: bool) -> void:
	# Say "off" while announcements still work, and "on" once they do.
	if not on:
		Shell.announce(I18n.t("Screen-reader announcements off."))
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_sr_announcements(on)
	_sync()
	_status_label.text = I18n.t("Screen-reader announcements on.") if on else I18n.t("Screen-reader announcements off.")
	_status_room()
	if on:
		Shell.announce(_status_label.text)


func _on_toast_toggled(on: bool) -> void:
	var announcer: Shell.SrAnnouncer = _announcer()
	if announcer != null:
		announcer.set_toast_enabled(on)
	_sync()
	_report(I18n.t("Announcements are shown as text on screen.") if on else I18n.t("Announcements are no longer shown as text."))


func _on_font_scale_changed(value: float) -> void:
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.set_font_scale(value)
	_sync()
	_slider_feedback(I18n.t("Font scale %s.") % _spoken_percent(_font_slider.value * 100.0), &"font_scale")


func _on_mute_toggled(on: bool) -> void:
	Shell.set_muted(on)
	_store_audio(Shell.AUDIO_KEY_MUTED, on)
	_sync()
	_report(I18n.t("Sound muted.") if on else I18n.t("Sound on."))


func _on_sfx_changed(value: float) -> void:
	var linear: float = clampf(value / 100.0, 0.0, 1.0)
	Shell.set_volume(&"sfx", linear)
	_store_audio(Shell.AUDIO_KEY_SFX, linear)
	_update_texts()
	_slider_feedback(I18n.t("Sound effects volume %s.") % _spoken_percent(value), &"sfx_volume")


func _on_music_changed(value: float) -> void:
	var linear: float = clampf(value / 100.0, 0.0, 1.0)
	Shell.set_volume(&"music", linear)
	_store_audio(Shell.AUDIO_KEY_MUSIC, linear)
	_update_texts()
	_slider_feedback(I18n.t("Music volume %s.") % _spoken_percent(value), &"music_volume")


func _store_audio(key: String, value: Variant) -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.set_value(Shell.AUDIO_SECTION, key, value)


## A slider changed. While it is dragged only the status line follows; the
## announcement and the click come once, when the drag ends. A keyboard step
## gets both at once, and its caption takes the place of the step's before it
## (SRAnnouncer, A NEWER VALUE; `slider`: which value it is).
func _slider_feedback(text: String, slider: StringName) -> void:
	_status_label.text = text
	_status_room()
	if _dragging:
		return
	Shell.notify_pressed()
	var announcer: Shell.SrAnnouncer = _announcer()
	if announcer != null:
		announcer.newest_of(slider)
	Shell.announce(text)


func _on_drag_started() -> void:
	_dragging = true


func _on_drag_ended(changed: bool, _slider: HSlider) -> void:
	_dragging = false
	if changed and not _status_label.text.is_empty():
		Shell.announce(_status_label.text)


func _on_reset_pressed() -> void:
	_update_reset_texts()
	_open_question(_reset_confirmation, I18n.t("Yes, reset progress"))


func _on_delete_pressed() -> void:
	if not PlayTelemetry.is_web():
		return
	_delete_confirmation.label.text = _delete_question()
	_open_question(_delete_confirmation, I18n.t("Yes, delete it"))


## Shows `confirmation` (closing any other), focuses its Cancel and reads it
## (`spoken`, when given, instead of the Cancel sentence).
func _open_question(confirmation: Confirmation, yes_text: String, spoken: String = "") -> void:
	if confirmation.is_open():
		Shell.focus_silently(confirmation.cancel)
		return
	if _tab != TAB_PROGRESS:
		select_tab(TAB_PROGRESS)
	for other: Confirmation in [_reset_confirmation, _delete_confirmation, _age_confirmation]:
		if other != confirmation and other.is_open():
			other.panel.visible = false
			if other == _age_confirmation:
				_age_pending = -1
				_sync()
	confirmation.panel.visible = true
	TapGuard.changed()
	_link_focus()
	Shell.focus_silently(confirmation.cancel)
	_status_label.text = ""
	_status_room()
	# Yes is drawn after Cancel: on its right, or on its left right to left.
	var toward_yes: StringName = KeyBindings.MOVE_LEFT if confirmation.cancel.is_layout_rtl() else KeyBindings.MOVE_RIGHT
	if spoken.is_empty():
		Shell.announce(I18n.t("%s Cancel is selected. Press %s for %s.") % [confirmation.label.text, _bindings().describe(toward_yes), yes_text])
	else:
		Shell.announce(spoken % [confirmation.label.text, _bindings().describe(toward_yes)])
	# The question appears below the button: bring it into view.
	get_tree().create_timer(0.05).timeout.connect(_reveal_confirmation)


func _reveal_confirmation() -> void:
	var open: Confirmation = _open_confirmation()
	if open != null and _scroll != null:
		_scroll.ensure_control_visible(open.panel)


func _on_reset_confirmed() -> void:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.reset_progress()
		save_node.flush()
	# A fresh start is a new tester too (spec 15.21). PlayTelemetry remembers
	# every id it sent, so Delete my play data still reaches the old one.
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null and not settings_node.tester_id.is_empty():
		settings_node.renew_tester_id()
	# The title's "Not now" count starts again (spec 15.37).
	if settings_node != null:
		settings_node.set_play_data_not_now(0)
	_close_confirmation(_reset_confirmation, I18n.t("Progress reset. All stars and best scores were erased."))


func _on_delete_confirmed() -> void:
	var driver: PlayTelemetry = _telemetry()
	if not PlayTelemetry.is_web() or driver == null:
		if driver != null:
			driver.delete_my_data()
		_close_confirmation(_delete_confirmation, "%s %s" % [I18n.t("Nothing to delete."), I18n.t(DELETE_HELP_DESKTOP)])
		return
	if not driver.delete_finished.is_connected(_on_delete_finished):
		driver.delete_finished.connect(_on_delete_finished, CONNECT_ONE_SHOT)
	_close_confirmation(_delete_confirmation, I18n.t("Deleting your play data..."))
	driver.delete_my_data()


func _on_delete_finished(ok: bool) -> void:
	var driver: PlayTelemetry = _telemetry()
	if ok:
		if driver != null and not driver.deleted_sent_data():
			_report(I18n.t("This browser has no record of play data sent under a number, so there is nothing it can delete. Sharing is still: %s.") % _share_label())
		else:
			_report("%s %s %s" % [I18n.t("Your play data was deleted. You have a new tester number. Sharing is still: %s.") % _share_label(),
				I18n.t("Level counts stay, because they carry no number."), I18n.t(DELETE_RELINK)])
		if _tab == TAB_PROGRESS:
			Shell.focus_silently(_share_option)
	else:
		_report(I18n.t("The test server did not confirm the delete. You have a new tester number, and the delete is tried again the next time you play."))


func _close_confirmation(confirmation: Confirmation, message: String) -> void:
	confirmation.panel.visible = false
	TapGuard.changed()
	if confirmation == _age_confirmation:
		_age_pending = -1
		_sync()
	_link_focus()
	Shell.focus_silently(confirmation.owner)
	_report(message)
