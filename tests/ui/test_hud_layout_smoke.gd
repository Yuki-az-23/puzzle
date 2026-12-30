extends SceneTree
## HUD layout smoke test (spec 15.34 "clean board", 15.14 "HUD fit",
## 15.16, 15.25, 15.29, 15.30). The board screen has no side panel and no
## info strip: the HUD places its parts (the corners, the header lines, the
## help sentence, the gauge, the control rows, Pulse and the key line) in
## the rects of BoardLayout.plan() (Hud.layout_plan()).
##
## Run:
##   $GODOT --headless --path . --script res://tests/ui/test_hud_layout_smoke.gd
##   ... -- --tab     the Tab walk alone
##   ... -- --sideways-tutorial   SIDEWAYS TUTORIAL alone
##   ... -- --tutorial-fit        the tutorial fit passes alone
##   IN PARTS (each with its own HOME, side by side; together the whole run):
##   ... -- --matrix              CLEAN BOARD and THE MATRIX alone
##   ... -- --matrix --sizes 390x664,752x290   only at those window sizes;
##       LAYOUT_FALLBACKS is then checked for those sizes only
##   ... -- --matrix --print-fallbacks   also prints LAYOUT_FALLBACKS as the
##       plans came out ("PIN" lines, for the sizes that ran)
##   ... -- --rest                everything but THE MATRIX
##   ... -- --waiting             THE WAITING CHIP'S ROOM alone
##   ... -- --whole-lines         WHOLE LINES ON A SMALL PHONE alone
##   ... -- --header-rows         THE HEADER'S ROWS alone
##   ... -- --tiles               THE TILES' INSIDE alone
##
## Passes:
##  - CLEAN BOARD and THE MATRIX (_test_clean_board(), spec 15.34 / 15.35,
##    design C.4): CLEAN_LEVELS (one level of each grid size) at every
##    MATRIX_SIZES size (upright, landscape and the form edges; the board
##    gets UiStyle.content_base_size() of each, in the form Main would pick)
##    and at SIDEWAYS_CLEAN_SIZES on a touch phone (the sideways form), at
##    font scale 1.0 and 2.0 (1.5 on MATRIX_MID_FONT_SIZES), and at font 2.0
##    in Hebrew at MATRIX_HEBREW_SIZES; every level at 1280x720 and 960x540;
##    through every wave (planning, replay, after the replay). _check_clean():
##    no node named Panel, ControlPanel, InfoStrip, StripFlow or TrayLine in
##    the HUD; every visible button at least 44 x 44; every visible text at
##    least 12 px (568x270 excepted in CSS px, see SIDEWAYS_CLEAN_SIZES);
##    THE HELP SENTENCE IS WHOLE (E3 of the mobile audit design 2026-12-22):
##    every line of it is drawn, in planning, in the replay and after it, and
##    its box holds two lines at font scale 1.0; LINE BREAKS (_check_line_breaks()):
##    a name on two lines breaks after its colon, the sentence's last word is
##    alone on a line only where no wrap helps; the Levels button in the top
##    leading corner and Settings in the top trailing corner,
##    BoardLayout.edge_of() from them; the grid centred in the width when
##    stacked; Pulse in the bottom trailing corner upright; each part exactly
##    in its plan rect (1 px for the floor / ceil of _put()); no part
##    overlaps another (the plan's rects and the wings' parts); every part
##    inside the view, what scrolls inside its pane, and nothing pressed in
##    that pane; the Tutorial pill right after Hint; the par chip wherever
##    HudReveal shows it, with its word. Every give-way step past key_line
##    and gaps must be a LAYOUT_FALLBACKS line, and every line must be taken
##    (both ways, _check_fallbacks()).
##  - NO PULSE (first world design Part H, BoardLayout NO PULSE): levels
##    1-13 have no countdown (GameTypes.FIRST_COUNTDOWN_LEVEL), so the
##    matrix's levels 1, 9 and 11 show no Pulse: no Pulse rect, each stacked
##    control line centred on the view's axis, Pulse hidden through every
##    wave. The WINGS pass runs one fixture board, level 64 with its
##    countdown taken out (_strip_countdown()), for the right wing's button
##    row at its bottom: no level without a countdown takes the wings in
##    landscape.
##  - Font scale 2.0, Hebrew (mirrored corners), touch (no key line), "Show
##    all controls", the mistakes toggle, the replay in every language: the
##    same _check_clean() rules.
##  - Every tutorial step fits 960x540 and both phones at font scale 1.0 and
##    2.0, its grid, gauge and gauge note inside the picture, and keeps the
##    rules of the card (tests/tutorial_card.gd: the frame of a control it
##    names is round the control's place on this board and off the card, or
##    the card shows its small picture) (`-- --tutorial-fit` runs these
##    alone); the dialog upright; the HUD's language list upright and
##    sideways (_test_portrait_popup(), _sideways_lists(), what it must be:
##    language_list_checks.gd).
##  - THE HELP SENTENCE NEVER CUT (_long_sentences(), E3): long sentences of
##    the board, in English and Russian, on touch phones upright and
##    sideways at font scale 1.0, 1.5 and 2.0 (`-- --help-whole` alone).
##  - WORDS UNDER THE ICONS (_row_words(), E5): level 35 at 390x664, 402x679
##    and 412x795 on a touch phone has a word under every round icon, in all
##    seven languages, in English also beside Notes (`-- --words` alone).
##  - SIDEWAYS TUTORIAL (_test_sideways_tutorial(), spec 15.35): every step
##    of every level's tutorial on a touch phone held sideways, at each of
##    Shots.SIDEWAYS_TUTORIAL_SIZES, font scale 1.0 and 2.0, in English:
##    screens/shots.gd's measurer (Shots.measure_screen()) must find no
##    region short by more than its Shots.SIDEWAYS_TUTORIAL_PINS pin (by
##    region and node name), every pin must still be taken, and the panel
##    and its buttons must lie inside the window.
##  - Waiting Observers (spec 15.29) and REVEAL (HudReveal).
##  - THE WAITING CHIP'S ROOM (_waiting_rooms(); `-- --waiting` alone): on
##    levels 57 and 58, whose header keeps room for one waiting chip from the
##    first wave, the count line is on every upright phone, at font scale 1.0
##    and 2.0, as low as where nobody waits, the score stands over the fold of
##    the scrolling readouts, and no mark moves anything in that line; on the
##    small iPhones in every language. (Level 59 keeps room for two chips, a
##    row of their own.)
##  - THE HEADER'S ROWS (_header_rows(); `-- --header-rows` alone): where the
##    count line wraps, every row is centred on the view's axis by what is
##    seen of it (a row whose room reaches the edge stays), the wave's
##    replay moves nothing, and the wave's pips stand on the middle of its
##    text, also in the one row of a desktop window.
##  - THE TILES' INSIDE (_tiles_inside(); `-- --tiles` alone): with 1 to 4
##    tiles, on the desktop, in the wings and in a narrow window with keys,
##    the piece keeps its size and the key cap, where it has room, is clear
##    of the outline, the piece and the count; last_drawn_key() tells the
##    truth; a touch phone draws no cap.
##  - TAB ORDER (_test_tab_walk()): levels 1, 29 and 57 (and 29 with the
##    Notes toggle) at 1280x720 and 390x664, and 752x290 sideways on a touch
##    phone (spec 15.35, the wings; every stop must also lie inside the
##    window, scrolling readouts bring it there), in English and Hebrew: Tab from
##    Levels visits exactly the expected stops and returns to Levels,
##    Shift+Tab walks them backwards, every focused control is on screen
##    and every readout on the walk has a description.
##  - WINGS (E2, _test_wings()): levels 62 and 64 at 960x540 and 1024x600
##    take the wings (Hud.arrangement()) with cells of at least 44, and at
##    752x290 on a touch phone; what is read lies in the leading wing, what is
##    pressed in the trailing one, none over the board; the tiles in one row;
##    Pulse at the trailing wing's bottom; in Hebrew the wings swap sides and
##    the grid stays left to right. _check_clean() compares the wings' parts
##    with the plan's wing_parts.
##
## Exit code: number of failed checks (capped at 100). The player's save and
## settings are never written: both point at scratch files for the run.

const GameSession := preload("res://src/systems/game_session.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const LanguagePicker := preload("res://src/ui/language_picker.gd")
const LanguageListChecks := preload("res://tests/ui/language_list_checks.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const Hud := preload("res://src/ui/hud.gd")
const BalancedText := preload("res://src/ui/balanced_text.gd")
const Finger := preload("res://tests/ui/finger.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const ObserversReadout := preload("res://src/ui/observers_readout.gd")
const Shots := preload("res://screens/shots.gd")
const RowBaseline := preload("res://src/ui/row_baseline.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const TutorialCard := preload("res://tests/tutorial_card.gd")
const TutorialPlayer := preload("res://src/ui/tutorial_player.gd")
## TAB ORDER: the levels of the exact Tab walk (one with neither score nor
## Remove, one with every control of the first levels, one with waiting
## Observers and a gauge).
const TAB_WALK_LEVELS: Array[int] = [1, 29, 57]
## TAB ORDER: the sideways phone of the walk (the Galaxy S20, spec 15.35).
const SIDEWAYS_TAB_FRAME: Vector2 = Vector2(752.0, 290.0)

const BOARD_SCENE: String = "res://src/main/game_board.tscn"
const SCRATCH_SAVE: String = "user://test_hud_layout_save.cfg"
const SCRATCH_SETTINGS: String = "user://test_hud_layout_settings.cfg"
## CLEAN BOARD: the levels (one of each grid size) measured through every
## wave at every MATRIX size, in the numbering of the first world (64
## levels, Task 6.1; 1, 20, 32, 36, 38, 46, 53 and 55 of spec 15.40's 55
## levels, the boards that were levels 1, 5, 9, 11, 13, 18, 23 and 25 before
## the practice levels). 41 is the 5x5 board with the gauge (spec 15.38; no
## page scroll on the upright phones at font 1.0), 45 the 8x8 board that
## level 41 (32 of 55, 9 of 25) was before the rebuild of spec 15.38. 9 is
## the first stretch's 6x6 board and 11 the waves step (first world Part A),
## both with no countdown and so no Pulse, like level 1 (NO PULSE). The
## practice levels are measured by the sweep at 1280x720 and 960x540 only.
const CLEAN_LEVELS: Array[int] = [1, 9, 11, 29, 41, 45, 47, 55, 62, 64]
## THE MATRIX (spec 15.35, design C.4): the tested window sizes, each with
## CLEAN_LEVELS at font scale 1.0 and 2.0. Upright phones (Main lays them
## out upright), then landscape windows (1024x768, 1366x1024 and 1180x820
## are the tablets held sideways, where spec 15.34's amendment of 2026-12-03
## sends the larger grids to the wings) and the form edges (673x841 the
## Fold's inner screen, upright tablet; 1000x1100 inside the hysteresis,
## landscape).
const MATRIX_SIZES: Array[Vector2] = [
	Vector2(320.0, 460.0), Vector2(360.0, 560.0), Vector2(360.0, 664.0), Vector2(360.0, 712.0),
	Vector2(375.0, 553.0), Vector2(375.0, 635.0), Vector2(390.0, 664.0), Vector2(390.0, 750.0),
	Vector2(390.0, 797.0), Vector2(402.0, 679.0), Vector2(412.0, 795.0), Vector2(430.0, 740.0),
	Vector2(344.0, 780.0), Vector2(768.0, 1024.0),
	Vector2(960.0, 540.0), Vector2(1024.0, 600.0), Vector2(1280.0, 720.0), Vector2(1024.0, 768.0),
	Vector2(1366.0, 1024.0), Vector2(1180.0, 820.0), Vector2(673.0, 841.0), Vector2(1000.0, 1100.0),
]
## Sideways phones (spec 15.35, touch only): CLEAN_LEVELS at these sizes too,
## in the sideways form, at font scale 1.0 and 2.0; their give-way steps join
## LAYOUT_FALLBACKS (key hints are always hidden there, so they are recorded
## without them). 568x270 is the one named exception to the 44 px / 12 px
## rule in CSS px (drawn at ~0.96); in the view's own points it keeps both.
const SIDEWAYS_CLEAN_SIZES: Array[Vector2] = [
	Vector2(568.0, 270.0), Vector2(667.0, 325.0), Vector2(750.0, 340.0), Vector2(752.0, 290.0),
	Vector2(800.0, 360.0), Vector2(844.0, 390.0), Vector2(870.0, 350.0),
]
## THE MATRIX at font scale 1.5 too: the landscape sizes where the
## WINGS_MIDDLE_MIN refusal (spec B.2 amendment) can fire.
const MATRIX_MID_FONT_SIZES: Array[Vector2] = [Vector2(960.0, 540.0), Vector2(1024.0, 600.0), Vector2(1280.0, 720.0)]
## THE MATRIX in Hebrew at font scale 2.0 (Review Focus 3): the smallest
## upright and sideways sizes (the sideways one on a touch phone).
const MATRIX_HEBREW_SIZES: Array[Vector2] = [Vector2(320.0, 460.0), Vector2(752.0, 290.0)]
## Every level is also measured at these two sizes.
const SWEEP_SIZES: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]
## The nodes of the side panel and the info strip, which are gone.
const GONE: Array[String] = ["Panel", "ControlPanel", "InfoStrip", "StripFlow", "TrayLine"]
## Where the plan gives way past key_line and gaps (GIVE-WAY in
## BoardLayout's header): "sizes levels step reason", the sizes and the
## levels comma lists. A size is the window's, with "@1.5" / "@2.0" at that
## font scale and "/he" in Hebrew (_fallback_size()). Recorded at font 1.0
## with key hints, on sideways phones (touch, key hints hidden), and in THE
## MATRIX at font 1.5 / 2.0 and in Hebrew. The pass fails when the steps the
## plans took differ from this list either way (_check_fallbacks()).
## `-- --matrix --print-fallbacks` prints the list as it is now: a change of
## the plan that takes a step more, or fewer, changes these lines, and a
## line more needs its reason.
const LAYOUT_FALLBACKS: PackedStringArray = [
	"320x460,360x560,375x553,320x460@2.0,360x560@2.0,360x664@2.0,375x553@2.0,375x635@2.0,390x664@2.0,402x679@2.0,320x460@2.0/he 1,9,11,29,41,45,47,55,62,64 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"360x664,375x635,390x664,402x679,430x740,390x797@2.0,412x795@2.0,344x780@2.0,360x712@2.0,390x750@2.0 29,41,45,47,55,62,64 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"360x712,390x750 41,45,47,55,64 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"412x795 55 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"768x1024 9,41,45,47,55,62,64 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"1024x768 62 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"673x841,768x1024@2.0,673x841@2.0,430x740@2.0 9,29,41,45,47,55,62,64 level_line_in_corners the level's name joins the corner row, whole, before the board shrinks",
	"320x460,360x560,375x553,360x664,375x635,390x664,390x750 64 combo_in_corners the needed combos stand under the name in the corner row",
	"402x679,430x740,673x841 55,64 combo_in_corners the needed combos stand under the name in the corner row",
	"768x1024 55,62,64 combo_in_corners the needed combos stand under the name in the corner row",
	"1024x768 62 combo_in_corners the needed combos stand under the name in the corner row",
	"320x460@2.0,360x560@2.0,375x553@2.0,375x635@2.0,320x460@2.0/he 1,9,11,29,41,45,47,55,62,64 help_one_line large text: the help sentence takes one line, in its short form",
	"360x664@2.0,402x679@2.0,390x797@2.0,412x795@2.0,344x780@2.0,360x712@2.0,390x750@2.0,430x740@2.0 29,41,45,47,55,62,64 help_one_line large text: the help sentence takes one line, in its short form",
	"390x664@2.0 11,29,41,45,47,55,62,64 help_one_line large text: the help sentence takes one line, in its short form",
	"768x1024@2.0,673x841@2.0 9,29,41,45,47,55,62,64 help_one_line large text: the help sentence takes one line, in its short form",
	"320x460,360x560,375x553,320x460@2.0,360x560@2.0,375x553@2.0,320x460@2.0/he 1,9,11,29,41,45,47,55,62,64 board_margins upright: the board's free margin gives way before its cells",
	"360x664@2.0,375x635@2.0,390x664@2.0,402x679@2.0,360x664,375x635,390x664,402x679,430x740,412x795@2.0,360x712@2.0,390x750@2.0,430x740@2.0 29,41,45,47,55,62,64 board_margins upright: the board's free margin gives way before its cells",
	"390x797@2.0 41,45,47,55,62,64 board_margins upright: the board's free margin gives way before its cells",
	"344x780@2.0 55,62,64 board_margins upright: the board's free margin gives way before its cells",
	"360x712 55 board_margins upright: the board's free margin gives way before its cells",
	"768x1024 41,45,47,55,64 board_margins upright: the board's free margin gives way before its cells",
	"673x841,673x841@2.0 9,29,41,45,47,55,62,64 board_margins upright: the board's free margin gives way before its cells",
	"768x1024@2.0 9,41,45,47,55,62,64 board_margins upright: the board's free margin gives way before its cells",
	"320x460,375x553,375x635@2.0,390x664@2.0 41,45,47,55,62,64 tray_low upright: the tiles are as low as Pulse, for a cell under 44",
	"360x560,360x664@2.0,402x679@2.0,375x635,390x664,402x679,412x795@2.0,360x712@2.0,390x750@2.0,673x841@2.0,430x740@2.0 45,47,55,62,64 tray_low upright: the tiles are as low as Pulse, for a cell under 44",
	"320x460@2.0,360x560@2.0,375x553@2.0,320x460@2.0/he 29,41,45,47,55,62,64 tray_low upright: the tiles are as low as Pulse, for a cell under 44",
	"360x664 55 tray_low upright: the tiles are as low as Pulse, for a cell under 44",
	"390x797@2.0,673x841,768x1024@2.0 55,62,64 tray_low upright: the tiles are as low as Pulse, for a cell under 44",
	"344x780@2.0 55,62 tray_low upright: the tiles are as low as Pulse, for a cell under 44",
	"320x460,375x635@2.0 41,45,47,55,62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"360x560,375x553,360x664@2.0,390x664@2.0,402x679@2.0,375x635,390x664,402x679,360x712@2.0,390x750@2.0,673x841@2.0,430x740@2.0 45,47,55,62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"320x460@2.0,360x560@2.0,375x553@2.0,320x460@2.0/he,568x270@2.0,752x290@2.0,752x290@2.0/he 29,41,45,47,55,62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"360x664 55 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"390x797@2.0,667x325@2.0,750x340@2.0,800x360@2.0,844x390@2.0 55,62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"412x795@2.0 47,55,62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"344x780@2.0 55,62 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"673x841,768x1024@2.0 62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"568x270,752x290,960x540@2.0 62 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"870x350@2.0 41,47,55,62,64 tight_lines every gap is 6 px, for a cell under 44 or a wing that is full",
	"320x460,360x560,375x553,360x560@2.0,360x664@2.0,375x635@2.0,390x664@2.0,402x679@2.0,673x841@2.0,430x740@2.0 29,41,45,47,55,62,64 cell_to_floor the height sets the cell, not the width",
	"320x460@2.0,375x553@2.0,320x460@2.0/he 9,29,41,45,47,55,62,64 cell_to_floor the height sets the cell, not the width",
	"360x664,344x780@2.0 55 cell_to_floor the height sets the cell, not the width",
	"375x635,360x712@2.0,390x750@2.0,673x841,768x1024@2.0 41,45,47,55,62,64 cell_to_floor the height sets the cell, not the width",
	"390x664,402x679 41,45,47,55,64 cell_to_floor the height sets the cell, not the width",
	"390x797@2.0 55,62,64 cell_to_floor the height sets the cell, not the width",
	"412x795@2.0 45,47,55,62,64 cell_to_floor the height sets the cell, not the width",
	"768x1024 45,47,55,64 cell_to_floor the height sets the cell, not the width",
	"320x460,360x560,375x553 55,62,64 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"320x460@2.0,360x560@2.0,375x553@2.0,320x460@2.0/he 45,47,55,62,64 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"360x664@2.0,390x664@2.0,402x679@2.0,360x712@2.0,390x750@2.0 45,55,62,64 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"375x635@2.0 41,45,47,55,62,64 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"412x795@2.0 62 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"673x841@2.0 45,64 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"430x740@2.0 45,62,64 header_scroll the count and combo lines scroll; the help sentence and every control stay",
	"320x460 55,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"360x560,375x553,360x560@2.0 55,62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"320x460@2.0,320x460@2.0/he 41,55,62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"360x664@2.0,402x679@2.0 47,62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"375x553@2.0 47,55,62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"375x635@2.0 45,47,62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"390x664@2.0 47,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"375x635 45,62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"390x664 45 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"390x797@2.0 62,64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"412x795@2.0,390x750@2.0 64 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"360x712@2.0,673x841@2.0 62 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"430x740@2.0 55 cell_to_least the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	"568x270@2.0 41,45,47,55,62,64 wing_scroll the readouts scroll in the leading wing; the help sentence and every control stay",
	"752x290@2.0,752x290@2.0/he 29,41,45,47,55,62,64 wing_scroll the readouts scroll in the leading wing; the help sentence and every control stay",
	"667x325@2.0,750x340@2.0,800x360@2.0,844x390@2.0 55,62,64 wing_scroll the readouts scroll in the leading wing; the help sentence and every control stay",
	"568x270 62 wing_scroll the readouts scroll in the leading wing; the help sentence and every control stay",
	"870x350@2.0 41,47,55,62,64 wing_scroll the readouts scroll in the leading wing; the help sentence and every control stay",
	"752x290@2.0,752x290@2.0/he,752x290 64 cell_to_fit sideways: the rows fit only under 24 px",
	"568x270@2.0,568x270 45,47,55,62,64 cell_to_width sideways: the columns between the wings fit only under 24 px",
	"667x325@2.0,667x325 62,64 cell_to_width sideways: the columns between the wings fit only under 24 px",
]
## The reason of each step, for `--print-fallbacks` (the end of a line).
const STEP_REASONS: Dictionary[StringName, String] = {
	&"level_line_in_corners": "the level's name joins the corner row, whole, before the board shrinks",
	&"combo_in_corners": "the needed combos stand under the name in the corner row",
	&"help_one_line": "large text: the help sentence takes one line, in its short form",
	&"board_margins": "upright: the board's free margin gives way before its cells",
	&"tray_row": "upright: tiles and buttons need more than one line; the tiles stand above",
	&"tray_low": "upright: the tiles are as low as Pulse, for a cell under 44",
	&"tight_lines": "every gap is 6 px, for a cell under 44 or a wing that is full",
	&"cell_to_floor": "the height sets the cell, not the width",
	&"header_scroll": "the count and combo lines scroll; the help sentence and every control stay",
	&"cell_to_least": "the cell goes under its floor, for whole lines of the readouts or where they already scroll",
	&"wing_scroll": "the readouts scroll in the leading wing; the help sentence and every control stay",
	&"cell_to_fit": "sideways: the rows fit only under 24 px",
	&"cell_to_width": "sideways: the columns between the wings fit only under 24 px",
}
## Languages whose replay is measured (_test_replay_fit()): English and the
## longest "Skip" + Space labels.
const REPLAY_LANGUAGES: Array[StringName] = [&"en", &"ru", &"uk", &"nl", &"pl", &"rm", &"he"]
## Portrait frames (spec 15.25): an iPhone's page area in Safari and the floor.
const PORTRAIT_FRAMES: Array[Vector2] = [Vector2(390.0, 664.0), Vector2(360.0, 560.0)]
## Waiting Observers (spec 15.29): per level with one, the actions that,
## applied after wave 1's stored solution, leave its waiting Observer
## unfed (level 57: no Echo for the Amplitude Observer, now only the level
## key, since it plays WAITING_LINE below; level 58: the Kin one
## column over, away from the Frequency Observer). The level goes on.
const WAITING_UNFED: Dictionary = {
	57: [{"op": "remove", "pos": [4, 7]}],
	58: [{"op": "move", "from": [4, 6], "to": [3, 6]}],
}
## A level whose stored solution feeds its waiting Observer again after wave
## 1 plays this line instead: per wave, the board is cleared and set to these
## actions (the last entry repeats). Level 57 (waves redesigned 2026-12-02):
## the Tide alone, [1,1], then [4,7], then [1,1]; the Amplitude Observer is
## never fed, its marks go 1, 2, 3 and the level goes on to wave 4.
const WAITING_LINE: Dictionary = {
	57: [
		[{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"}],
		[{"op": "place", "type": "subtractor", "pos": [4, 7], "dir": "up"}],
		[{"op": "place", "type": "subtractor", "pos": [1, 1], "dir": "up"}],
		[{"op": "place", "type": "subtractor", "pos": [4, 7], "dir": "up"}],
	],
}
## CUE CUT: cue levels whose cue carries the Tutorial suffix (from
## GameBoard.CUE_SUFFIX_FROM, 32): the boards that were levels 6-9 before
## the practice levels of spec 15.40.
const CUE_CUT_LEVELS: Array[int] = [32, 35, 38, 41]
## The reveal pass (HudReveal): the levels and frames it measures.
const REVEAL_LEVELS: Array[int] = [1, 14, 29, 60]
## KEY WORDS (HudReveal.KEY_WORD_IDS): the item of the key line that each id
## stands for (Hud.KEY_LINE_TEMPLATES); it has no control (audit 2026-12-22).
const KEY_WORDS: Dictionary[StringName, String] = {
	&"TurnKey": "{key:rotate_operator} turn", &"RemoveKey": "{key:remove_operator} remove",
}
const REVEAL_FRAMES: Array[Vector2] = [
	Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0),
]
## The plan rect id of each HUD part that _check_clean() compares (the rows
## by BoardLayout's row_holds).
const PART_OF_RECT: Dictionary = {
	&"levels": "menu_button", &"settings": "settings_button", &"flag": "language_picker",
	&"level_line": "_level_label", &"count_line": "_count_line", &"combo_line": "_combo_line",
	&"help": "_status_label", &"gauge": "entropy_gauge", &"pulse": "pulse_button", &"key_line": "key_line",
}


## Counts engine errors (not warnings) logged while the test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		if file.contains("addons/") or file.contains("stream_peer_tcp") or file.contains("tcp_server"):
			return
		count += 1
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass

var _failures: int = 0
var _checks: int = 0
var _catcher: ErrorCatcher = null
## Engine errors already reported by _check_no_errors().
var _errors_seen: int = 0
var _saves: Node = null
var _levels: Node = null
var _settings: Node = null
var _real_save_path: String = ""
var _real_settings_path: String = ""
## CLEAN BOARD: "size level step" -> "form arrangement" for every give-way
## step past key_line and gaps the measured plans took (_record_steps()).
var _taken: Dictionary = {}
## Where the tutorial's card stood for the steps about a control:
## "<window> font <scale>" -> {side -> Array of steps} (_note_card()).
var _control_steps: Dictionary = {}
## Whether _record_steps() records now (font 1.0, English, key hints).
var _recording: bool = false
## IN PARTS: the window sizes `--sizes` names ("390x664"); empty = all.
var _only_sizes: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_catcher = ErrorCatcher.new()
	OS.add_logger(_catcher)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	print("")
	print("=== HUD layout smoke test ===")
	_saves = root.get_node_or_null("SaveManager")
	_levels = root.get_node_or_null("LevelManager")
	_settings = root.get_node_or_null("SettingsManager")
	_check(_saves != null and _levels != null and _settings != null, "autoloads are in the tree")
	if _saves == null or _levels == null or _settings == null:
		_finish()
		return
	_real_save_path = _saves.get("save_path")
	_saves.set("save_path", SCRATCH_SAVE)
	_saves.call("load_from_disk")
	# No pass here is about a first visit, which opens the
	# tutorial since spec 15.40: every board opens straight onto the grid.
	_saves.call("mark_all_tutorials_seen")
	_real_settings_path = _settings.get("settings_path")
	if FileAccess.file_exists(SCRATCH_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_settings.set("settings_path", SCRATCH_SETTINGS)
	_settings.call("load_from_disk")
	_check(is_equal_approx(float(_settings.get("font_scale")), 1.0), "font scale 1.0")
	var count: int = _levels.call("get_level_count")
	_check(count == 64, "64 levels (%d)" % count)

	# `-- --tab` runs the Tab walk alone (TAB ORDER).
	if OS.get_cmdline_user_args().has("--tab"):
		await _tab_walks()
		_finish()
		return
	# `-- --sideways-tutorial` runs SIDEWAYS TUTORIAL alone.
	if OS.get_cmdline_user_args().has("--sideways-tutorial"):
		await _sideways_tutorials(count)
		_finish()
		return
	# `-- --cue-cut` runs CUE CUT alone.
	if OS.get_cmdline_user_args().has("--cue-cut"):
		for window: Vector2 in [Vector2(960.0, 540.0), Vector2(1024.0, 768.0), Vector2(1280.0, 720.0)]:
			for n: int in CUE_CUT_LEVELS:
				await _test_cue_cut(n, window)
		_finish()
		return
	# `-- --tutorial-fit` runs the tutorial fit passes alone (no dialog
	# or popup).
	if OS.get_cmdline_user_args().has("--tutorial-fit"):
		await _tutorial_fits(count, false)
		_finish()
		return
	# `-- --words` runs WORDS UNDER THE ICONS alone.
	if OS.get_cmdline_user_args().has("--words"):
		await _row_words()
		_finish()
		return
	# `-- --help-whole` runs THE HELP SENTENCE NEVER CUT alone.
	if OS.get_cmdline_user_args().has("--help-whole"):
		await _long_sentences()
		_finish()
		return
	# `-- --waiting` runs THE WAITING CHIP'S ROOM alone.
	if OS.get_cmdline_user_args().has("--waiting"):
		await _waiting_rooms()
		_finish()
		return
	# `-- --whole-lines` runs WHOLE LINES ON A SMALL PHONE alone.
	if OS.get_cmdline_user_args().has("--whole-lines"):
		await _whole_lines()
		_finish()
		return
	# `-- --header-rows` and `-- --tiles` run THE HEADER'S ROWS and THE
	# TILES' INSIDE alone.
	if OS.get_cmdline_user_args().has("--header-rows"):
		await _header_rows()
		_finish()
		return
	if OS.get_cmdline_user_args().has("--tiles"):
		await _tiles_inside()
		_finish()
		return
	# IN PARTS: `-- --matrix [--sizes a,b]` runs THE MATRIX alone, `-- --rest`
	# everything else.
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var sizes_at: int = args.find("--sizes")
	if sizes_at >= 0 and sizes_at + 1 < args.size():
		_only_sizes = args[sizes_at + 1].split(",", false)
	if not args.has("--rest"):
		await _matrix(count)
	if args.has("--matrix"):
		_finish()
		return

	# Font scale 2.0.
	_settings.call("set_font_scale", 2.0)
	for n: int in [62, 64]:
		await _test_clean_board(n, Vector2(1280.0, 720.0))
	await _test_clean_board(64, Vector2(960.0, 540.0))
	await _test_clean_board(64, Vector2(390.0, 664.0))
	await _test_clean_board(60, Vector2(360.0, 560.0))
	_settings.call("set_font_scale", 1.0)
	# Hebrew: the corners and Pulse mirror, the board stays left to right.
	_settings.call("set_language", &"he")
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0)]:
		for n: int in [44, 64]:
			await _test_clean_board(n, window)
	_settings.call("set_language", I18n.ENGLISH)
	# Touch phones (spec 15.23): no key line.
	for window: Vector2 in [Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		await _test_touch(62, window)
	# "Show controls early" on the first level.
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		await _test_show_all(1, window)
	# The mistakes toggle shown ("Retry and show my mistakes").
	for window: Vector2 in [Vector2(960.0, 540.0), Vector2(390.0, 664.0), Vector2(360.0, 560.0)]:
		for n: int in [47, 62, 64]:
			await _test_mistakes(n, window)
	# The replay (Skip on Pulse) in every language at font scale 2.0.
	_settings.call("set_font_scale", 2.0)
	for code: StringName in REPLAY_LANGUAGES:
		await _test_replay_fit(62, code)
	_settings.call("set_font_scale", 1.0)
	# Every tutorial step fits.
	await _tutorial_fits(count, true)
	await _sideways_lists()
	await _row_words()
	await _long_sentences()
	# SIDEWAYS TUTORIAL (spec 15.35): every step on the sideways phones.
	await _sideways_tutorials(count)
	# REVEAL (simpler start): what each level shows, and Tab never lands on
	# a hidden control.
	for frame: Vector2 in REVEAL_FRAMES:
		for n: int in REVEAL_LEVELS:
			await _test_reveal(n, frame)
	# TAB ORDER (spec 15.34, Review Focus 2): the exact walk.
	await _tab_walks()
	# WINGS (design B.2): big grids on short windows.
	for code: StringName in [I18n.ENGLISH, &"he"]:
		_settings.call("set_language", code)
		for window: Vector2 in [Vector2(960.0, 540.0), Vector2(1024.0, 600.0)]:
			for n: int in [62, 64]:
				await _test_wings(n, window)
		# NO PULSE: the trailing wing keeps its button row, at its bottom.
		await _test_wings(64, Vector2(960.0, 540.0), true)
		# The phone held sideways (E2).
		KeyHints.touch_override = 1
		KeyHints.shared().reset()
		for n: int in [34, 62]:
			await _test_wings(n, SIDEWAYS_TAB_FRAME)
		KeyHints.touch_override = -1
		KeyHints.shared().reset()
	_settings.call("set_language", I18n.ENGLISH)
	# CUE CUT: a start cue is never cut with "..." when the cue alone fits;
	# the Tutorial suffix goes first (the Tutorial pill is on screen).
	for window: Vector2 in [Vector2(960.0, 540.0), Vector2(1024.0, 768.0), Vector2(1280.0, 720.0)]:
		for n: int in CUE_CUT_LEVELS:
			await _test_cue_cut(n, window)
	# The count line (spec 15.34, design B.3): wave, score, star
	# marks, the Observers readout; the score's gain; the wait chip.
	for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(390.0, 664.0)]:
		await _test_count_line(57, frame)
	# Waiting Observers (spec 15.29): an unfed wave and a starved one.
	for n: int in WAITING_UNFED:
		for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0)]:
			for scale: float in [1.0, 2.0]:
				await _test_waiting(n, frame, scale, false)
				await _test_waiting(n, frame, scale, true)
		for frame: Vector2 in PORTRAIT_FRAMES:
			await _test_waiting(n, frame, 1.0, false)
			await _test_waiting(n, frame, 1.0, true)
	await _two_waiting()
	await _waiting_rooms()
	await _header_rows()
	await _tiles_inside()
	await _whole_lines()
	_finish()


## CLEAN BOARD and THE MATRIX: the levels at every size, every level at two
## sizes, then font scale 1.5 and 2.0 and Hebrew; last the pinned list.
func _matrix(count: int) -> void:
	_recording = true
	var done: Dictionary = {}
	for window: Vector2 in _asked(MATRIX_SIZES):
		for n: int in CLEAN_LEVELS:
			done["%s %d" % [_size_name(window), n]] = true
			await _test_clean_board(n, window)
	for window: Vector2 in _asked(SWEEP_SIZES):
		for n: int in range(1, count + 1):
			if not done.has("%s %d" % [_size_name(window), n]):
				await _test_clean_board(n, window)
	await _sideways_matrix(CLEAN_LEVELS)
	# THE MATRIX at font scale 2.0 (and 1.5 on the landscape sizes of the
	# WINGS_MIDDLE_MIN refusal), then in Hebrew on the smallest sizes.
	for scale: float in [1.5, 2.0]:
		_settings.call("set_font_scale", scale)
		for window: Vector2 in _asked(MATRIX_SIZES if scale == 2.0 else MATRIX_MID_FONT_SIZES):
			for n: int in CLEAN_LEVELS:
				await _test_clean_board(n, window)
		if scale == 2.0:
			await _sideways_matrix(CLEAN_LEVELS)
	_settings.call("set_language", &"he")
	for window: Vector2 in _asked(MATRIX_HEBREW_SIZES):
		if UiStyle.form_for(window, UiStyle.FORM_LANDSCAPE, true) == UiStyle.FORM_SIDEWAYS:
			KeyHints.touch_override = 1
			KeyHints.shared().reset()
		for n: int in CLEAN_LEVELS:
			await _test_clean_board(n, window)
		KeyHints.touch_override = -1
		KeyHints.shared().reset()
	_settings.call("set_language", I18n.ENGLISH)
	_settings.call("set_font_scale", 1.0)
	_recording = false
	if OS.get_cmdline_user_args().has("--print-fallbacks"):
		_print_fallbacks()
	_check_fallbacks()


## IN PARTS: the sizes of `list` that `--sizes` asks for (all without it).
func _asked(list: Array[Vector2]) -> Array[Vector2]:
	if _only_sizes.is_empty():
		return list
	var out: Array[Vector2] = []
	for window: Vector2 in list:
		if _only_sizes.has(_size_name(window)):
			out.append(window)
	return out


## IN PARTS: true when a pinned line's size word ("390x664@2.0/he") belongs
## to this run.
func _size_asked(word: String) -> bool:
	return _only_sizes.is_empty() or _only_sizes.has(word.get_slice("@", 0).get_slice("/", 0))


func _finish() -> void:
	if _saves != null:
		_saves.call("reset_progress")
		_saves.call("flush")
		if FileAccess.file_exists(SCRATCH_SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SAVE))
		if not _real_save_path.is_empty():
			_saves.set("save_path", _real_save_path)
			_saves.call("load_from_disk")
	if _settings != null and not _real_settings_path.is_empty():
		_settings.call("flush")
		_settings.set("settings_path", _real_settings_path)
		_settings.call("load_from_disk")
		if FileAccess.file_exists(SCRATCH_SETTINGS):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	_check_no_errors("during the whole run")
	OS.remove_logger(_catcher)
	print("")
	print("=== %d of %d check(s) failed ===" % [_failures, _checks])
	quit(mini(_failures, 100))


func _check(condition: bool, what: String) -> void:
	_checks += 1
	if condition:
		print("  ok    %s" % what)
	else:
		_failures += 1
		print("  FAIL  %s" % what)


func _check_no_errors(where: String) -> void:
	_checks += 1
	if _catcher.count > _errors_seen:
		_failures += 1
		print("  FAIL  no engine errors %s" % where)
		for index: int in range(_errors_seen, _catcher.count):
			print("          %s" % _catcher.messages[index])
		_errors_seen = _catcher.count
	else:
		print("  ok    no engine errors %s" % where)


func _section(title: String) -> void:
	print("")
	print("--- %s ---" % title)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await process_frame


## "1280x720" for a window size.
static func _size_name(window: Vector2) -> String:
	return "%dx%d" % [roundi(window.x), roundi(window.y)]


## True when Main would lay a window of `window` points out upright.
static func _upright(window: Vector2) -> bool:
	return UiStyle.is_portrait(window, false)


## The board's frame for a window of `window` points (Main's content scale
## size), in the form Main would pick.
static func _frame_for(window: Vector2) -> Vector2:
	return Vector2(UiStyle.content_base_size(window, 1.0, _form_of(window)))


## The form Main would pick for `window` on this device (touch only while
## KeyHints.touch_override is 1).
static func _form_of(window: Vector2) -> StringName:
	return UiStyle.form_for(window, UiStyle.FORM_LANDSCAPE, KeyHints.touch_override == 1)


## A board for a window of `window` points: the form set as Main sets it
## (put back by _free_any_board()).
func _make_any_board(n: int, window: Vector2) -> Control:
	if _upright(window):
		return await _make_portrait_board(n, _frame_for(window))
	if _form_of(window) == UiStyle.FORM_SIDEWAYS:
		UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
	return await _make_board(n, _frame_for(window))


func _free_any_board(board: Control) -> void:
	await _free_portrait_board(board)


## A board inside a plain Control of `frame_size` (the board fills its parent).
func _make_board(n: int, frame_size: Vector2) -> Control:
	var frame: Control = Control.new()
	frame.name = "Frame"
	# At the window's left in Hebrew too (the board pins itself so anyway).
	frame.layout_direction = Control.LAYOUT_DIRECTION_LTR
	frame.position = Vector2.ZERO
	frame.size = frame_size
	root.add_child(frame)
	var packed: PackedScene = load(BOARD_SCENE) as PackedScene
	var board: Control = packed.instantiate() as Control
	board.call("setup", {"level_number": n})
	frame.add_child(board)
	await _frames(3)
	board.call("close_dialog")
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.set_process(false)
	await _frames(3)
	return board


func _free_board(board: Control) -> void:
	var frame: Node = board.get_parent() if board != null else null
	if frame != null and is_instance_valid(frame):
		frame.queue_free()
	await _frames(2)


func _hud(board: Control) -> Control:
	return board.get_node_or_null("HUD") as Control


## The HUD wherever it is (a PageScroll moves it under the board's page).
func _any_hud(board: Control) -> Control:
	return board.find_child("HUD", true, false) as Control


func _part(hud: Control, node_name: String) -> Control:
	return hud.find_child(node_name, true, false) as Control


## A portrait board: the form is set before the board is built (as Main does)
## and put back by _free_portrait_board().
func _make_portrait_board(n: int, frame: Vector2) -> Control:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	return await _make_board(n, frame)


func _free_portrait_board(board: Control) -> void:
	await _free_board(board)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## THE MATRIX: `levels` at every SIDEWAYS_CLEAN_SIZES size on a touch phone
## (the sideways form), at the current font scale.
func _sideways_matrix(levels: Array[int]) -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	for window: Vector2 in _asked(SIDEWAYS_CLEAN_SIZES):
		for n: int in levels:
			await _test_clean_board(n, window)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## CLEAN BOARD: level `n` for a window of `window` through every wave:
## planning, replay and the planning after the replay, each held to
## _check_clean(), with the readouts, the banner, the score and the combos.
## A level with no countdown (NO PULSE, levels 1-13) keeps Pulse hidden
## through every wave.
##
## THE PLAYER'S PAST is set for each board, so a size gives the same plan
## alone and after other sizes: a level never played at font scale 1.0 (its
## first visit's demo and lines), one won before at the larger ones; a level
## that stars by pieces in both, because its piece count comes with the first
## win and takes a line of the header.
func _test_clean_board(n: int, window: Vector2) -> void:
	var pasts: Array[bool] = [ThemePalette.font_scale() > 1.0]
	if n <= GameTypes.FIRST_STRETCH_LAST:
		pasts = [false, true]
	for won: bool in pasts:
		_set_past(n, won)
		await _clean_board(n, window, won)


## The scratch save as a player has it who never played level `n`, or has won
## it (every lesson counts as seen either way).
func _set_past(n: int, won: bool) -> void:
	_saves.call("reset_progress")
	_saves.call("mark_all_tutorials_seen")
	if won:
		_saves.call("note_attempt", n)
		_saves.call("record_result", n, 1, 1)


## One board of _test_clean_board(), through every wave.
func _clean_board(n: int, window: Vector2, won: bool) -> void:
	var at: String = _size_name(window)
	var fs: float = ThemePalette.font_scale()
	var where: String = "level %d%s at %s%s%s" % [n, " (won before)" if won else "", at, " font %.1f" % fs if fs > 1.0 else "", " " + I18n.language() if I18n.language() != I18n.ENGLISH else ""]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var session: GameSession = board.get("session") as GameSession
	var level: LevelData = board.get("level") as LevelData
	if session == null or level == null or _any_hud(board) == null:
		_check(false, "%s: board, session and HUD exist" % where)
		await _free_any_board(board)
		return
	# The texts are checked in English only (the other passes check the
	# layout in another language).
	var english: bool = I18n.language() == I18n.ENGLISH
	var label: String = "%s plan" % where
	_check_clean(board, label, n, window)
	_check_hidden(board, label, level)
	_check_icon_buttons(board, label, _reach(board))
	_check_score_height(board, label)
	if english:
		_check_one_readout(board, label, "Next wave")
		_check_score_marks(board, label, level)
		_check_combos(board, label, level, false)
	var wave: int = 0
	while not session.is_finished and wave < 40:
		wave += 1
		if wave > 1:
			label = "%s wave %d plan" % [where, wave]
			_check_clean(board, label + " (after the replay)", n, window)
			if english:
				_check_one_readout(board, label + " (after the replay)", "Next wave")
				_check_banner(board, label, wave - 1)
		board.call("play_solution_step")
		await _frames(1)
		if wave > 1:
			_check_clean(board, label, n, window)
		board.call("start_pulse")
		await _frames(4)
		label = "%s wave %d replay" % [where, wave]
		_check(bool(board.call("is_replaying")), "%s: the replay runs" % label)
		if english:
			_check_one_readout(board, label, "This wave")
		_check_clean(board, label, n, window)
		board.call("skip_replay")
		await _frames(2)
	_check(session.outcome == GameTypes.OUTCOME_WIN, "%s: the stored solution wins" % where)
	if not level.has_auto_pulse():
		_check(not (_any_hud(board).get("pulse_button") as Control).visible, "%s: no countdown, so Pulse stayed hidden through every wave" % where)
	_check_clean(board, "%s won" % where, n, window)
	if english:
		_check_combos(board, "%s won" % where, level, true)
		var indicator_end: Control = _any_hud(board).get("wave_indicator") as Control
		_check(indicator_end.accessibility_description == "No more waves.", "%s: the wave readout says '%s' at the end" % [where, indicator_end.accessibility_description])
	_check_no_errors(where)
	await _free_any_board(board)


## NO PULSE, the WINGS fixture: takes the countdown out of `board`'s loaded
## level, as a level file with "auto_pulse": null would have it
## (auto_pulse_seconds 0; the pacer configured again and stopped, as
## _make_board() leaves it), and lays the HUD out again with the reveal that
## follows (no PulseButton). Only _test_wings() uses it: no level without a
## countdown (1-13) takes the wings in landscape. Nothing is recorded there.
func _strip_countdown(board: Control) -> void:
	var level: LevelData = board.get("level") as LevelData
	var session: GameSession = board.get("session") as GameSession
	if level == null or session == null:
		_check(false, "NO PULSE: the board has a level and a session")
		return
	level.auto_pulse_seconds = 0
	var pacer: Node = board.get_node_or_null("WavePacer")
	if pacer != null:
		pacer.call("level_loaded", session, level, null)
		pacer.set_process(false)
	board.call("_refresh_hud")
	await _frames(3)
	var hud: Control = _any_hud(board)
	_check(hud != null and not (hud.get("pulse_button") as Control).visible and not bool(hud.call("revealed", &"PulseButton")),
		"NO PULSE level %d: the countdown is gone and Pulse is hidden" % int(level.number))


## The board's page where it scrolls (the plan took page_scroll), else an
## empty rect (the board's own rect is used).
func _reach(board: Control) -> Rect2:
	var hud: Control = _any_hud(board)
	if hud == null or hud.get_parent() == board:
		return Rect2()
	return hud.get_global_rect()


## The clean board's rules (header, CLEAN BOARD) on `board`, level `n`, for
## a window of `window`; records the plan's give-way steps (_record_steps()).
func _check_clean(board: Control, label: String, n: int, window: Vector2) -> void:
	var hud: Control = _any_hud(board)
	if hud == null:
		_check(false, "%s: the HUD exists" % label)
		return
	var plan: Dictionary = _standing_plan(hud)
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var steps: Array = plan.get(&"steps", []) as Array
	var view: Vector2 = hud.get("_plan_for") as Vector2
	var origin: Vector2 = hud.global_position
	var upright: bool = UiStyle.portrait_form()
	var rtl: bool = I18n.is_rtl()
	var fs: float = ThemePalette.font_scale()
	var paged: bool = steps.has(&"page_scroll")
	# What scrolls (THE READOUTS SCROLL): the parts in the plan's pane.
	var pane: Rect2 = plan.get(&"pane", Rect2())
	var scrolled: Array[StringName] = []
	if pane.has_area():
		scrolled.append_array([&"count_line", &"combo_line"] as Array[StringName])
		if bool(plan.get(&"gauge_in_pane", false)):
			scrolled.append(&"gauge")
	_check_cells(board, label, paged)
	_record_steps(window, n, steps, StringName(plan.get(&"arrangement", &"")))
	# THE PIECE COUNT (E6): shown exactly where the reveal shows it, and never
	# a bare number.
	var chip: Control = hud.get("par_chip") as Control
	var chip_wanted: bool = bool(hud.call("revealed", &"ParChip"))
	var used_word: String = I18n.t("%d · best %d").get_slice("%d", 1)
	_check(chip.visible == chip_wanted and (not chip_wanted or str(chip.call("shown_text")).contains(used_word)),
		"%s: the piece count is %s" % [label, "shown with its word ('%s')" % str(chip.call("shown_text")) if chip_wanted else "hidden"])
	_check_help_whole(hud, label)
	_check_line_breaks(hud, label)
	_check_one_baseline(hud, label)
	# No side panel and no strip.
	var gone: PackedStringArray = PackedStringArray()
	for node_name: String in GONE:
		if hud.find_child(node_name, true, false) != null:
			gone.append(node_name)
	_check(gone.is_empty(), "%s: no side panel or strip node %s" % [label, str(gone)])
	# 44 px targets and 12 px text.
	var small: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node as BaseButton
		if button.is_visible_in_tree() and (button.size.x < 43.5 or button.size.y < 43.5):
			small.append("%s %s" % [button.name, str(button.size)])
	_check(small.is_empty(), "%s: every visible button is at least 44 x 44 %s" % [label, str(small)])
	var tiny: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Label", true, false):
		var text_label: Label = node as Label
		if text_label.is_visible_in_tree() and not text_label.text.is_empty() and text_label.get_theme_font_size(&"font_size") < 12:
			tiny.append("%s %d" % [text_label.name, text_label.get_theme_font_size(&"font_size")])
	for node: Node in hud.find_children("*", "RichTextLabel", true, false):
		var rich: RichTextLabel = node as RichTextLabel
		if rich.is_visible_in_tree() and not rich.text.is_empty() and rich.get_theme_font_size(&"normal_font_size") < 12:
			tiny.append("%s %d" % [rich.name, rich.get_theme_font_size(&"normal_font_size")])
	_check(tiny.is_empty(), "%s: every visible text is at least 12 px %s" % [label, str(tiny)])
	_check_header_text(hud, label, rects, rtl)
	# Each part in its rect.
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in PART_OF_RECT:
		var part: Control = hud.get(PART_OF_RECT[id]) as Control
		if not rects.has(id) or part == null or not part.is_visible_in_tree():
			continue
		var want: Rect2 = rects[id]
		if id == &"count_line":
			# THE SCORE'S ROOM: the line stands its ink shift from the plan
			# rect (_check_count_ink() checks where that puts the ink).
			want.position.x += float(hud.call("count_line_shift"))
		_compare(wrong, String(id), part, want, origin)
	var holds: Dictionary = plan.get(&"row_holds", {}) as Dictionary
	for id: StringName in [&"row", &"row_2", &"row_3"]:
		if not rects.has(id):
			continue
		var tiles: Control = hud.get("operator_tray") as Control
		var buttons: Control = hud.get("_button_row") as Control
		match StringName(holds.get(id, &"all")):
			&"tray":
				_compare(wrong, String(id), tiles, rects[id], origin)
			&"buttons":
				_compare(wrong, String(id), buttons, rects[id], origin)
			_:
				# The landscape row: tiles and buttons side by side in its rect.
				var both: Rect2 = buttons.get_global_rect()
				if tiles.is_visible_in_tree():
					both = both.merge(tiles.get_global_rect())
				_compare_rect(wrong, String(id), both, rects[id], origin)
	# WINGS: the parts in the wings' rects (wing_parts).
	var wing_parts: Dictionary = plan.get(&"wing_parts", {}) as Dictionary
	if plan.get(&"arrangement") == &"wings":
		for id: StringName in PART_OF_RECT:
			var part: Control = hud.get(PART_OF_RECT[id]) as Control
			if wing_parts.has(id) and part != null and part.is_visible_in_tree():
				_compare(wrong, String(id), part, wing_parts[id], origin)
		var tray: Control = hud.get("operator_tray") as Control
		if wing_parts.has(&"tray") and tray.is_visible_in_tree():
			# The tiles stand at the trailing end of the line they were given.
			var line: Rect2 = wing_parts[&"tray"]
			var got: Rect2 = Rect2(tray.get_global_rect().position - origin, tray.size)
			var past: float = got.position.x - line.position.x if rtl else got.end.x - line.end.x
			if not line.grow(1.0).encloses(got) or absf(got.size.y - line.size.y) > 1.0 or absf(past) > 1.0:
				wrong.append("tray %s, planned at the trailing end of %s" % [str(got), str(line)])
		if wing_parts.has(&"row"):
			_compare(wrong, "row", hud.get("_button_row") as Control, wing_parts[&"row"], origin)
	_check(wrong.is_empty(), "%s: every part is in its plan rect %s" % [label, str(wrong)])
	# No part overlaps another (the plan's rects; the wings by their parts).
	var placed: Dictionary = {}
	for id: Variant in rects:
		if id != &"wing_left" and id != &"wing_right":
			placed[id] = rects[id]
	for id: Variant in wing_parts:
		placed["wing " + String(id)] = wing_parts[id]
	# Of what scrolls only the pane is seen.
	if pane.has_area():
		for id: StringName in scrolled:
			placed.erase(id)
			placed.erase("wing " + String(id))
		placed["pane"] = pane
	var overlaps: PackedStringArray = PackedStringArray()
	var ids: Array = placed.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: Rect2 = placed[ids[i]]
			var b: Rect2 = placed[ids[j]]
			if a.has_area() and b.has_area() and a.grow(-0.5).intersects(b.grow(-0.5)):
				overlaps.append("%s %s / %s %s" % [ids[i], str(a), ids[j], str(b)])
	_check(overlaps.is_empty(), "%s: no part overlaps another %s" % [label, str(overlaps)])
	# NO PULSE (BoardLayout): a board that hides Pulse has no Pulse rect;
	# stacked, each control line is centred on the view's axis; in the wings
	# the button row stands at the right wing's bottom (its page's end).
	if not (hud.get("pulse_button") as Control).visible:
		_check(not rects.has(&"pulse") and not wing_parts.has(&"pulse"), "%s: no Pulse, no Pulse rect" % label)
		if plan.get(&"arrangement") == &"stacked":
			var lines: Dictionary = {}
			for id: StringName in [&"row", &"row_2", &"row_3"]:
				if rects.has(id):
					var r: Rect2 = rects[id]
					var key: int = roundi(r.get_center().y)
					var span: Vector2 = lines.get(key, Vector2(INF, -INF))
					lines[key] = Vector2(minf(span.x, r.position.x), maxf(span.y, r.end.x))
			var off: PackedStringArray = PackedStringArray()
			for key: Variant in lines:
				var span: Vector2 = lines[key]
				if absf((span.x + span.y) * 0.5 - view.x * 0.5) > 1.0:
					off.append("%.0f-%.0f at y %d" % [span.x, span.y, int(key)])
			_check(not lines.is_empty() and off.is_empty(), "%s: no Pulse, every control line is centred (view %.0f) %s" % [label, view.x, str(off)])
		elif wing_parts.has(&"row") and rects.has(&"wing_right"):
			# (mirrored() keeps the ids: wing_right is the trailing wing.)
			var trailing: Rect2 = rects[&"wing_right"]
			_check(absf((wing_parts[&"row"] as Rect2).end.y - trailing.end.y) <= 1.0, "%s: no Pulse, the button row at the trailing wing's bottom (%s, %s)" % [label, str(wing_parts[&"row"]), str(trailing)])
	# The corners.
	var edge: float = float(BoardLayout.edge_of(UiStyle.form())) + 0.5
	var levels: Rect2 = (hud.get("menu_button") as Control).get_global_rect()
	var settings: Rect2 = (hud.get("settings_button") as Control).get_global_rect()
	var lead_gap: float = (origin.x + view.x - levels.end.x) if rtl else (levels.position.x - origin.x)
	var trail_gap: float = (settings.position.x - origin.x) if rtl else (origin.x + view.x - settings.end.x)
	_check(lead_gap >= -0.5 and lead_gap <= edge and levels.position.y - origin.y <= edge
			and trail_gap >= -0.5 and trail_gap <= edge and settings.position.y - origin.y <= edge,
		"%s: Levels in the top %s corner and Settings in the top %s corner (%s, %s)" % [label,
			"right" if rtl else "left", "left" if rtl else "right", str(levels), str(settings)])
	# The grid centred in the width when stacked.
	var grid: Control = board.find_child("GridContainer", true, false) as Control
	if plan.get(&"arrangement") == &"stacked" and grid != null:
		var grid_rect: Rect2 = grid.get_global_rect()
		var middle: float = origin.x + view.x * 0.5
		_check(absf(grid_rect.get_center().x - middle) <= 1.0,
			"%s: the grid is centred in the width (%.1f, the middle %.1f)" % [label, grid_rect.get_center().x, middle])
		if rects.has(&"board"):
			var board_rect: Rect2 = rects[&"board"]
			_check(Rect2(origin + board_rect.position, board_rect.size).grow(1.0).encloses(grid_rect),
				"%s: the grid %s lies in the plan's board %s" % [label, str(grid_rect), str(board_rect)])
	# Pulse in the bottom trailing corner upright.
	if upright and rects.has(&"pulse"):
		var pulse: Rect2 = rects[&"pulse"]
		var lowest: float = 0.0
		var outer: bool = true
		for id: Variant in rects:
			if id == &"key_line" or id == &"pulse":
				continue
			var other: Rect2 = rects[id]
			lowest = maxf(lowest, other.end.y)
			if other.end.y > pulse.position.y + 0.5:
				outer = outer and (other.position.x >= pulse.end.x - 0.5 if rtl else other.end.x <= pulse.position.x + 0.5) \
					or (other.end.y <= pulse.position.y + 0.5)
		_check(pulse.end.y >= lowest - 0.5 and outer,
			"%s: Pulse %s is in the bottom %s corner" % [label, str(pulse), "left" if rtl else "right"])
	# Inside the view: every part, of what scrolls its pane.
	if not paged:
		var outside: PackedStringArray = PackedStringArray()
		var frame: Rect2 = Rect2(origin, view).grow(0.5)
		for id: Variant in placed:
			var rect: Rect2 = placed[id]
			if not frame.encloses(Rect2(origin + rect.position, rect.size)):
				outside.append("%s %s" % [id, str(rect)])
		_check(outside.is_empty(), "%s: every part is inside the view %s" % [label, str(outside)])
	# Nothing pressed scrolls (E1).
	if pane.has_area():
		var box: Control = hud.get("_pane_box") as Control
		var pressed_in: PackedStringArray = PackedStringArray()
		for node: Node in box.find_children("*", "BaseButton", true, false):
			pressed_in.append(node.name)
		_check(box.is_visible_in_tree() and pressed_in.is_empty(), "%s: only readouts scroll %s" % [label, str(pressed_in)])
	# The Tutorial pill right after Hint.
	var hint: Control = hud.get("hint_button") as Control
	var tutorial: Control = hud.get("tutorial_button") as Control
	if hint != null and tutorial != null and hint.is_visible_in_tree() and tutorial.is_visible_in_tree():
		var after: Control = null
		var parent: Node = hint.get_parent()
		for i: int in range(hint.get_index() + 1, parent.get_child_count()):
			var sibling: Control = parent.get_child(i) as Control
			if sibling != null and sibling.visible:
				after = sibling
				break
		_check(after == tutorial, "%s: the Tutorial pill comes right after Hint (%s)" % [label, after.name if after != null else "nothing"])


## The HUD's plan as its parts stand now: a help sentence that is too long
## for the box the plan gave it stands `help_grown()` points beyond it, and
## the readouts beside it lent `help_lent()` of them (THE HELP SENTENCE in
## hud.gd). So the checks of overlaps and of the window see it where it is.
func _standing_plan(hud: Control) -> Dictionary:
	var plan: Dictionary = (hud.call("layout_plan") as Dictionary).duplicate(true)
	var more: float = float(hud.call("help_grown"))
	if more <= 0.0:
		return plan
	var parts: Dictionary = plan[&"wing_parts"] if plan.get(&"arrangement") == BoardLayout.WINGS else plan[&"rects"]
	var help: Rect2 = parts[&"help"]
	help.size.y += more
	if plan.has(&"pane"):
		var pane: Rect2 = plan[&"pane"]
		more = float(hud.call("help_lent"))
		pane.size.y -= more
		if pane.position.y < help.position.y:
			help.position.y -= more
		else:
			pane.position.y += more
			var held: Array[StringName] = [&"count_line", &"combo_line"]
			if bool(plan.get(&"gauge_in_pane", false)):
				held.append(&"gauge")
			for id: StringName in held:
				if parts.has(id):
					var part: Rect2 = parts[id]
					part.position.y += more
					parts[id] = part
		plan[&"pane"] = pane
	parts[&"help"] = help
	return plan


## E3 (mobile audit design 2026-12-22): the help sentence is never cut. As
## many lines as its text needs are drawn (the Label's own count), inside the
## window, with no "..." of ours in it; at font scale 1.0 its box holds two.
func _check_help_whole(hud: Control, label: String) -> void:
	var help: Label = hud.call("help_label") as Label
	if help == null or not help.is_visible_in_tree():
		_check(false, "%s: the help sentence is on the screen" % label)
		return
	var line: float = float(hud.call("_status_line_height"))
	var room: int = floori((help.size.y + 0.01) / line)
	_check(help.text.is_empty() or (help.get_line_count() <= help.get_visible_line_count() and not help.text.ends_with("...") and not help.text.ends_with("…")),
		"%s: the help sentence is whole (%d of %d lines at %d px: '%s')" % [label, help.get_visible_line_count(), help.get_line_count(), help.get_theme_font_size(&"font_size"), help.text])
	if ThemePalette.font_scale() <= 1.0:
		_check(room >= 2, "%s: the help sentence has room for two lines (%.0f px, a line %.0f)" % [label, help.size.y, line])


## LINE BREAKS (Hud's header): a level's name on two lines breaks after its
## colon where each half stands on one, no word of the help sentence is cut,
## and its last word is alone on a line only where no narrower wrap helps.
func _check_line_breaks(hud: Control, label: String) -> void:
	var title: Label = _part(hud, "LevelLabel") as Label
	if title != null and title.is_visible_in_tree() and title.get_line_count() == 2:
		var plain: String = title.text.replace("\n", " ")
		_check(title.text == Hud.name_broken(plain, title.get_theme_font(&"font"), title.get_theme_font_size(&"font_size"), title.size.x),
			"%s: the name on two lines breaks after its colon where it can ('%s' in %.0f px)" % [label, title.text.replace("\n", " / "), title.size.x])
	var help: Label = hud.call("help_label") as Label
	if help == null or not help.is_visible_in_tree():
		return
	var wrap: float = help.size.x - help.get_theme_stylebox(&"normal").get_minimum_size().x
	_check(BalancedText.words_fit(help.text, help.get_theme_font(&"font"), help.get_theme_font_size(&"font_size"), wrap), "%s: no word of the help sentence is cut in two ('%s' at %d px in %.0f)" % [label, help.text, help.get_theme_font_size(&"font_size"), wrap])
	var better: float = BalancedText.sentence_width(help.text, help.get_theme_font(&"font"), help.get_theme_font_size(&"font_size"), wrap)
	_check(is_equal_approx(better, wrap), "%s: the help sentence's last word is not left alone on a line ('%s' wraps at %.0f px, at %.0f it is not)" % [label, help.text, wrap, better])


## ONE BASELINE (Hud's _share_count_baseline()): the parts of the count line
## that stand side by side write on one line, and the two counts among them
## keep a gap that grows with their letters (Hud.count_gap()).
func _check_one_baseline(hud: Control, label: String) -> void:
	var parts: Array[Control] = []
	for member: StringName in [&"wave_indicator", &"observers_readout", &"par_chip", &"score_display"] as Array[StringName]:
		var part: Control = hud.get(member) as Control
		if part.is_visible_in_tree() and part.size.x > 0.0:
			parts.append(part)
	var apart: PackedStringArray = PackedStringArray()
	for i: int in parts.size():
		for other: Control in parts.slice(i + 1):
			var one: Rect2 = parts[i].get_rect()
			var two: Rect2 = other.get_rect()
			if one.position.y >= two.end.y - 0.5 or two.position.y >= one.end.y - 0.5:
				continue
			var first: float = one.position.y + float(parts[i].call(&"text_baseline"))
			var second: float = two.position.y + float(other.call(&"text_baseline"))
			if absf(first - second) > 0.75:
				apart.append("%s %.1f, %s %.1f" % [parts[i].name, first, other.name, second])
			if parts[i].name == &"ObserversReadout" and other.name == &"ParChip":
				# "0/1" and "0 · best 5" are two counts, not one.
				var gap: float = maxf(two.position.x - one.end.x, one.position.x - two.end.x)
				var letters: float = maxf(float(parts[i].call(&"drawn_px")), float(other.call(&"drawn_px")))
				_check(gap >= letters * 0.95, "%s: the two counts beside each other stand apart (%.0f px, letters of %.0f)" % [label, gap, letters])
	_check(apart.is_empty(), "%s: readouts side by side write on one line %s" % [label, str(apart)])


## ONE BASELINE on level 59, whose two Observers can both wait, on the phones:
## in a narrow row the readout keeps two lines for its two chips, and what
## stands beside it writes on the first of them.
func _two_waiting() -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	for scale: float in [1.0, 2.0] as Array[float]:
		_settings.call("set_font_scale", scale)
		for window: Vector2 in SIDEWAYS_CLEAN_SIZES + PORTRAIT_FRAMES:
			var board: Control = await _make_any_board(59, window)
			_check_one_baseline(_any_hud(board), "level 59 at %s font %.1f" % [_size_name(window), scale])
			await _free_any_board(board)
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## The small iPhones of THE WAITING CHIP'S ROOM in every language.
const WAITING_ROOM_SIZES: Array[Vector2] = [Vector2(320.0, 460.0), Vector2(375.0, 553.0), Vector2(375.0, 635.0)]


## THE WAITING CHIP'S ROOM on the upright phones: the matrix's sizes and the
## one between them where level 58 lost two pixels a cell to it.
func _waiting_rooms() -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	var phones: Array[Vector2] = MATRIX_SIZES.filter(func(window: Vector2) -> bool: return window.x < UiStyle.PORTRAIT_MAX_WIDTH and window.y > window.x)
	phones.append(Vector2(360.0, 640.0))
	for scale: float in [1.0, 2.0] as Array[float]:
		_settings.call("set_font_scale", scale)
		for window: Vector2 in phones:
			for n: int in [57, 58] as Array[int]:
				await _test_waiting_room(n, window, scale)
	_settings.call("set_font_scale", 1.0)
	for code: StringName in I18n.LANGUAGES:
		_settings.call("set_language", code)
		for window: Vector2 in WAITING_ROOM_SIZES:
			for n: int in [57, 58] as Array[int]:
				if code != I18n.ENGLISH:
					await _test_waiting_room(n, window, 1.0)
	_settings.call("set_language", I18n.ENGLISH)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


func _test_waiting_room(n: int, window: Vector2, scale: float) -> void:
	var where: String = "waiting room: level %d at %s font %.1f %s" % [n, _size_name(window), scale, _settings.get("language")]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var hud: Hud = _any_hud(board) as Hud
	var readout: ObserversReadout = hud.observers_readout
	var line: Control = hud.get("_count_line") as Control
	var zones: Array[Dictionary] = (hud.get("_zones") as Array[Dictionary]).duplicate(true)
	# The stars and the score over the fold (375x553: only the stars' tips
	# showed), on the smallest phone most of them. Large text scrolls.
	var pane: Control = hud.get("_pane_box") as Control
	var score: Rect2 = (hud.score_display.get_node("ScoreLabel") as Control).get_global_rect()
	if pane.visible and scale == 1.0:
		var seen: float = score.intersection(pane.get_global_rect()).size.y / score.size.y
		_check(seen >= (0.99 if window.x >= 360.0 else 0.7), "%s: the score stands over the fold (%.0f%% of it)" % [where, seen * 100.0])
	# The marks come and go, the header stands still.
	var stood: Dictionary = _count_line_rects(line)
	var height: float = line.size.y
	for marks: int in [1, 2, 3, 0] as Array[int]:
		hud.set_zones(_zones_waiting(zones, marks, true))
		hud.call("_relayout")
		await _frames(1)
		_check(_count_line_rects(line) == stood, "%s: %d mark(s) move nothing (%s)" % [where, marks, readout.shown_text()])
	# The same header where nobody waits.
	readout.reset_reserve()
	hud.set_zones(_zones_waiting(zones, 0, false))
	hud.call("_relayout")
	await _frames(1)
	_check(height <= line.size.y + 0.5, "%s: the chip's room costs no row (%.0f px, %.0f where nobody waits)" % [where, height, line.size.y])
	await _free_any_board(board)


## `zones` with `marks` on every waiting Observer; `waits` false: a level where
## nobody can wait.
func _zones_waiting(zones: Array[Dictionary], marks: int, waits: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = zones.duplicate(true)
	for zone: Dictionary in out:
		if bool(zone.get("waits", false)):
			zone["waiting"] = marks
			zone["need"] = int(zone["required"]) + marks
			zone["waits"] = waits
	return out


## Where the shown parts of the count line stand.
func _count_line_rects(line: Control) -> Dictionary:
	var out: Dictionary = {}
	for part: Node in line.get_children():
		if part is Control and (part as Control).visible:
			out[part.name] = (part as Control).get_global_rect()
	return out


## HEADER TEXT (owner 2026-12-03): stacked, the level line, the count and
## combo lines and the help sentence are each centred on the view's middle
## (the board's axis), rect and text alike; in the wings they lead: LEFT
## alignment and ink on the leading side of the label (left, or right in
## right to left), flows from their leading edge.
func _check_header_text(hud: Control, label: String, rects: Dictionary, rtl: bool) -> void:
	var plan: Dictionary = hud.call("layout_plan") as Dictionary
	var stacked: bool = plan.get(&"arrangement", &"") == BoardLayout.STACKED
	for node_name: String in ["LevelLabel", "Status"]:
		var text_label: Label = _part(hud, node_name) as Label
		if text_label == null or not text_label.is_visible_in_tree() or text_label.text.is_empty():
			continue
		var wanted: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if stacked else HORIZONTAL_ALIGNMENT_LEFT
		_check(text_label.horizontal_alignment == wanted and text_label.is_layout_rtl() == rtl,
			"%s: %s is %s (%s)" % [label, node_name, "centred" if stacked else "aligned to its leading edge", "right to left" if rtl else "left to right"])
		var ink: Rect2 = Rect2()
		for i: int in mini(text_label.text.length(), 400):
			var r: Rect2 = text_label.get_character_bounds(i)
			if r.size.x > 0.0:
				ink = r if ink.size.x <= 0.0 else ink.merge(r)
		if ink.size.x <= 0.0:
			continue
		# A wrapped line keeps its trailing space inside the label's width (it
		# can sit on the leading side right to left), so allow one font size.
		var slack: float = maxf(8.0, float(text_label.get_theme_font_size(&"font_size")))
		if stacked:
			var off: float = absf(ink.get_center().x - text_label.size.x * 0.5)
			_check(off <= slack or ink.size.x >= text_label.size.x - slack,
				"%s: %s's text is centred in its box (off by %.1f, ink %s, width %.0f)" % [label, node_name, off, str(ink), text_label.size.x])
		else:
			var lead_gap: float = text_label.size.x - ink.end.x if rtl else ink.position.x
			_check(lead_gap <= slack, "%s: %s's text starts at its leading edge (gap %.1f, ink %s, width %.0f)" % [label, node_name, lead_gap, str(ink), text_label.size.x])
	for node_name: String in ["CountLine", "ComboLine"]:
		var flow: FlowContainer = _part(hud, node_name) as FlowContainer
		if flow == null or not flow.is_visible_in_tree():
			continue
		_check(flow.alignment == (FlowContainer.ALIGNMENT_CENTER if stacked else FlowContainer.ALIGNMENT_BEGIN) and flow.is_layout_rtl() == rtl,
			"%s: %s %s" % [label, node_name, "is centred" if stacked else "starts at its leading edge"])
	# The count line is as tall as its parts (the plan's measure and the
	# flow agree: a taller rect was an empty row in a wide wing).
	var count: FlowContainer = _part(hud, "CountLine") as FlowContainer
	if count != null and count.is_visible_in_tree():
		_check(count.size.y <= count.get_combined_minimum_size().y + 1.0,
			"%s: the count line is as tall as its parts (%.0f, parts %.0f)" % [label, count.size.y, count.get_combined_minimum_size().y])
		# THE SCORE'S ROOM: the row that moves keeps inside the line's box.
		var beside: PackedStringArray = PackedStringArray()
		for child: Node in count.get_children():
			var part: Control = child as Control
			if part != null and part.visible and not Rect2(Vector2.ZERO, count.size).grow(0.5).encloses(part.get_rect()):
				beside.append("%s at %s" % [part.name, str(part.get_rect())])
		_check(beside.is_empty(), "%s: the count line (%s) holds its parts %s" % [label, str(count.size), str(beside)])
	if not stacked or not rects.has(&"board"):
		return
	# One axis: every header line outside the corner row is centred on the
	# view's middle, where the board is.
	var view_w: float = (hud.get("_plan_for") as Vector2).x
	_check_count_ink(hud, label, view_w, rtl)
	for id: StringName in BoardLayout.HEADER_LINES:
		# A line in the corner row is placed by that row (a step is listed
		# when tried, also when the line was too wide to join the row).
		if not rects.has(id) or ((id == &"level_line" or id == &"combo_line") and rects.has(&"levels")
				and (rects[id] as Rect2).position.y < (rects[&"levels"] as Rect2).end.y):
			continue
		var r: Rect2 = rects[id]
		_check(absf(r.get_center().x - view_w * 0.5) <= 1.0, "%s: the %s is centred on the view (%s, view %.0f)" % [label, id, str(r), view_w])
	_check(absf((rects[&"board"] as Rect2).get_center().x - view_w * 0.5) <= 1.0, "%s: the board is on the same axis (%s)" % [label, str(rects[&"board"])])


## THE SCORE'S ROOM (Hud's HEADER TEXT): the row of a stacked count line that
## ends in the score is centred by its ink, the score's unseen trailing room
## left out: the ink's middle is on the view's, or the row stands at the
## view's edge. Its other rows are centred as boxes.
func _check_count_ink(hud: Control, label: String, view_w: float, rtl: bool) -> void:
	var flow: FlowContainer = _part(hud, "CountLine") as FlowContainer
	var score: Control = _part(hud, "ScoreDisplay") as Control
	if flow == null or score == null or not flow.is_visible_in_tree() or not score.is_visible_in_tree():
		return
	var room: float = float(score.call("trailing_room", score.size.x))
	var first: float = INF
	var last: float = -INF
	for child: Node in flow.get_children():
		var part: Control = child as Control
		if part == null or not part.visible:
			continue
		if part.position.y >= score.position.y + score.size.y or part.position.y + part.size.y <= score.position.y:
			continue
		# In the window, not in the line's parent: the line can stand in the
		# pane that scrolls.
		var box: Rect2 = part.get_global_rect()
		first = minf(first, box.position.x - hud.global_position.x)
		last = maxf(last, box.end.x - hud.global_position.x)
	if room <= 0.0:
		return
	var ink_middle: float = (first + room + last) * 0.5 if rtl else (first + last - room) * 0.5
	var edge: float = float(BoardLayout.EDGE_UPRIGHT if UiStyle.form() == UiStyle.FORM_UPRIGHT else BoardLayout.EDGE)
	var at_edge: bool = first <= edge + 1.0 if rtl else last >= view_w - edge - 1.0
	_check(absf(ink_middle - view_w * 0.5) <= 1.5 or at_edge,
		"%s: the score's row is centred on the view by its ink (ink middle %.1f, view %.0f, room %.0f, row %.0f..%.0f)" % [label, ink_middle, view_w, room, first, last])
	_check(first >= edge - 1.0 and last <= view_w - edge + 1.0, "%s: and stays inside the view's edges (%.0f..%.0f)" % [label, first, last])


## SMALL CELLS and LOST MARKS (GridCell's and GameBoard's headers; owner,
## 2026-12-03), on every board this test lays out: no text inside a cell is
## under 12 px, each lies on its own cell and no two of a cell overlap; a
## lost cross lies whole inside the window (where the board does not scroll
## as a page), off the chaos gauge and off every Emitter's and Observer's
## texts.
func _check_cells(board: Control, label: String, paged: bool) -> void:
	var cells: Dictionary = board.get("_cells") as Dictionary
	var small: PackedStringArray = PackedStringArray()
	var off: PackedStringArray = PackedStringArray()
	var over: PackedStringArray = PackedStringArray()
	var texts: Array[Rect2] = []
	for pos: Variant in cells:
		var cell: Control = cells[pos] as Control
		var drawn: Array[Dictionary] = cell.call("drawn_labels")
		# A text at the 12 px floor can be wider than a cell under about
		# 20 px (568x270 on the largest grids), and an Observer's two rows
		# are higher than one under 18 px: they stay centred and may pass the
		# cell's sides by at most 2 px each, its top and bottom by 1.5. (The
		# ring stands round them: ObserverRing.over_cell().)
		var room: Rect2 = Rect2(Vector2.ZERO, cell.size).grow(0.01)
		if cell.size.x < 20.0:
			room = room.grow_individual(2.0, 0.0, 2.0, 0.0)
		if cell.size.y < 18.0:
			room = room.grow_individual(0.0, 1.5, 0.0, 1.5)
		for i: int in drawn.size():
			var rect: Rect2 = drawn[i][&"rect"]
			texts.append(Rect2(cell.global_position + rect.position, rect.size))
			if int(drawn[i][&"size"]) < UiStyle.MIN_TEXT_PX:
				small.append("%s '%s' %d px" % [str(pos), drawn[i][&"text"], int(drawn[i][&"size"])])
			if not room.encloses(rect):
				off.append("%s '%s' %s" % [str(pos), drawn[i][&"text"], str(rect)])
			for k: int in i:
				if rect.grow(-0.01).intersects(drawn[k][&"rect"] as Rect2):
					over.append("%s '%s' on '%s'" % [str(pos), drawn[i][&"text"], drawn[k][&"text"]])
	_check(small.is_empty(), "%s: no text in a cell is under 12 px %s" % [label, str(small.slice(0, 4))])
	_check(off.is_empty(), "%s: every cell's texts lie on the cell %s" % [label, str(off.slice(0, 4))])
	_check(over.is_empty(), "%s: no two texts of a cell overlap %s" % [label, str(over.slice(0, 4))])
	var marks: Array[Rect2] = board.call("lost_marks_now")
	if marks.is_empty():
		return
	var layer: Control = board.get("_path_layer") as Control
	# The board fills the window (its frame here).
	var view: Rect2 = board.get_global_rect().grow(0.5)
	var gauge: Control = _any_hud(board).get("entropy_gauge") as Control
	var wrong: PackedStringArray = PackedStringArray()
	for mark: Rect2 in marks:
		var cross: Rect2 = Rect2(layer.get_global_transform() * mark.position, mark.size)
		if not paged and not view.encloses(cross):
			wrong.append("%s leaves the window" % str(cross))
		if gauge != null and gauge.is_visible_in_tree() and cross.grow(-0.5).intersects(gauge.get_global_rect()):
			wrong.append("%s on the gauge %s" % [str(cross), str(gauge.get_global_rect())])
		for text: Rect2 in texts:
			if cross.grow(-0.5).intersects(text):
				wrong.append("%s on a cell's text %s" % [str(cross), str(text)])
	_check(wrong.is_empty(), "%s: every lost cross is in the window, off the gauge and off the cells' texts %s" % [label, str(wrong.slice(0, 3))])


## WINGS (E2): level `n` for a window of `window` takes the wings: what is
## read in the leading one, what is pressed in the trailing one, none over the
## grid; the tiles in one row; Pulse at the trailing wing's bottom; right to
## left the wings swap sides and the grid does not mirror. Then the clean
## board's rules.
func _test_wings(n: int, window: Vector2, no_pulse: bool = false) -> void:
	var where: String = "wings level %d%s at %s %s" % [n, " (no Pulse)" if no_pulse else "", _size_name(window), I18n.language()]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	if no_pulse:
		await _strip_countdown(board)
	var hud: Control = _any_hud(board)
	if hud == null:
		_check(false, "%s: the HUD exists" % where)
		await _free_any_board(board)
		return
	var plan: Dictionary = hud.call("layout_plan")
	_check(hud.call("arrangement") == BoardLayout.WINGS, "%s: the wings (%s; stacked %.0f, wings %.0f)" % [where,
		str(hud.call("arrangement")), float(plan.get(&"stacked_cell", 0.0)), float(plan.get(&"wings_cell", 0.0))])
	if UiStyle.form() == UiStyle.FORM_LANDSCAPE:
		_check(float(plan.get(&"cell", 0.0)) >= 44.0, "%s: cells of at least 44 (%.0f)" % [where, float(plan.get(&"cell", 0.0))])
	var rects: Dictionary = plan.get(&"rects", {}) as Dictionary
	var origin: Vector2 = hud.global_position
	var view: Vector2 = hud.get("_plan_for") as Vector2
	var rtl: bool = I18n.is_rtl()
	# (mirrored() keeps the ids: wing_left is the leading wing, on the right in
	# right to left.)
	var leading: Rect2 = rects.get(&"wing_left", Rect2())
	var trailing: Rect2 = rects.get(&"wing_right", Rect2())
	leading.position += origin
	trailing.position += origin
	_check((leading.get_center().x < trailing.get_center().x) != rtl, "%s: the wing with what is read leads (%s, %s)" % [where, str(leading), str(trailing)])
	var grid: Control = board.find_child("GridContainer", true, false) as Control
	var grid_rect: Rect2 = grid.get_global_rect()
	# Every shown part: inside its wing, apart from the grid.
	var outside: PackedStringArray = PackedStringArray()
	var over: PackedStringArray = PackedStringArray()
	for field: String in ["menu_button", "_level_label", "_status_label", "_count_line", "_combo_line", "entropy_gauge",
			"settings_button", "language_picker", "operator_tray", "_button_row", "pulse_button"]:
		var part: Control = hud.get(field) as Control
		if part == null or not part.is_visible_in_tree():
			continue
		var read: bool = field in ["menu_button", "_level_label", "_status_label", "_count_line", "_combo_line", "entropy_gauge"]
		var r: Rect2 = part.get_global_rect()
		if (plan.get(&"pane", Rect2()) as Rect2).has_area() and field in ["_count_line", "_combo_line"]:
			r = r.intersection((hud.get("_pane_box") as Control).get_global_rect())
		if not (leading if read else trailing).grow(1.0).encloses(r):
			outside.append("%s %s" % [field, str(r)])
		if r.grow(-0.5).intersects(grid_rect):
			over.append("%s %s" % [field, str(r)])
	_check(outside.is_empty(), "%s: what is read in the leading wing, what is pressed in the trailing one (%s, %s) %s" % [where, str(leading), str(trailing), str(outside)])
	_check(over.is_empty(), "%s: no part over the grid %s %s" % [where, str(grid_rect), str(over)])
	# The tiles: one row.
	var tray: Control = hud.get("operator_tray") as Control
	var tops: Dictionary = {}
	var shown: int = 0
	for tile: Node in tray.get_children():
		var button: Control = tile as Control
		if button == null or not button.visible:
			continue
		shown += 1
		tops[roundi(button.get_global_rect().position.y)] = true
	_check(shown > 0 and tops.size() == 1, "%s: the %d tiles in one row (%s)" % [where, shown, str(tops.keys())])
	# Pulse at the bottom of the trailing wing (NO PULSE: the button row).
	var bottom_part: Control = hud.get("_button_row" if no_pulse else "pulse_button") as Control
	var pulse: Rect2 = bottom_part.get_global_rect()
	_check(trailing.grow(1.0).encloses(pulse) and absf(pulse.end.y - trailing.end.y) <= 1.0,
		"%s: %s %s at the bottom of the trailing wing %s" % [where, "the button row" if no_pulse else "Pulse", str(pulse), str(trailing)])
	# The grid stays left to right.
	var cells: Dictionary = board.get("_cells") as Dictionary
	var first: Control = cells.get(Vector2i(0, 0)) as Control
	var second: Control = cells.get(Vector2i(1, 0)) as Control
	_check(first != null and second != null and first.get_global_rect().position.x < second.get_global_rect().position.x,
		"%s: the grid stays left to right" % where)
	_check_clean(board, where, n, window)
	_check_no_errors(where)
	await _free_any_board(board)


## CUE CUT: on a fresh start of level `n` with its tutorial seen (spec
## 15.40: a first visit opens the tutorial instead) the start cue is on the
## help sentence. When the whole line ("New: ... Press T for the tutorial.")
## needs more lines than the label shows, the label writes the cue alone
## (Hud._fit_help_text()), so no start cue ends in "..." when the cue alone
## fits; the tooltip and the accessible name keep the whole line.
func _test_cue_cut(n: int, window: Vector2) -> void:
	_section("CUE CUT level %d at %s" % [n, _size_name(window)])
	_saves.call("reset_tutorials")
	_saves.call("mark_all_tutorials_seen")
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var label: Label = hud.call("help_label") as Label
	var full: String = str(board.call("cue_text", true))
	var spoken: String = str(board.call("cue_text", false))
	var bare: String = str(board.call("cue_bare_text"))
	var where: String = "level %d at %s (%s)" % [n, _size_name(window), str(hud.call("arrangement"))]
	_check(bool(board.call("is_cue_shown")) and not full.is_empty() and not bare.is_empty(), "%s: the start cue is shown" % where)
	var lines: int = label.get_line_count()
	_check(label.text == full or label.text == bare, "%s: the help sentence is the whole cue line or the cue alone ('%s')" % [where, label.text])
	if label.text == bare:
		var probe: Label = label.duplicate(0) as Label
		hud.add_child(probe)
		probe.size = label.size
		probe.text = full
		var full_lines: int = probe.get_line_count()
		probe.free()
		_check(full_lines > label.max_lines_visible,
				"%s: the suffix is dropped only when the whole line would be cut (%d lines of %d)" % [where, full_lines, label.max_lines_visible])
		_check(lines <= label.max_lines_visible,
				"%s: the cue alone fits, no '...' (%d lines of %d: '%s')" % [where, lines, label.max_lines_visible, label.text])
	else:
		_check(lines <= label.max_lines_visible,
				"%s: the whole cue line fits, no '...' (%d lines of %d: '%s')" % [where, lines, label.max_lines_visible, label.text])
	_check(label.tooltip_text == full and str(label.accessibility_name) == spoken,
			"%s: tooltip and accessible name keep the whole line" % where)
	await _free_any_board(board)
	_check_no_errors("on the cue cut of %s" % where)


## Adds to `wrong` when `part`'s rect is not `rect` (HUD coordinates) within
## 1 px.
func _compare(wrong: PackedStringArray, id: String, part: Control, rect: Rect2, origin: Vector2) -> void:
	if part == null:
		wrong.append("%s missing" % id)
		return
	_compare_rect(wrong, id, part.get_global_rect(), rect, origin)


## The same for a rect on the screen.
func _compare_rect(wrong: PackedStringArray, id: String, got: Rect2, rect: Rect2, origin: Vector2) -> void:
	var want: Rect2 = Rect2(origin + rect.position, rect.size)
	if (got.position - want.position).abs().x > 1.0 or (got.position - want.position).abs().y > 1.0 \
			or (got.size - want.size).abs().x > 1.0 or (got.size - want.size).abs().y > 1.0:
		wrong.append("%s %s, planned %s" % [id, str(got), str(want)])


## CLEAN BOARD: notes every give-way step past key_line and gaps in `steps`
## (with key hints, or sideways; while _recording), under _fallback_size().
func _record_steps(window: Vector2, n: int, steps: Array, arrangement: StringName) -> void:
	if not _recording:
		return
	if not Keycap.hints_shown() and UiStyle.form() != UiStyle.FORM_SIDEWAYS:
		return
	for step: Variant in steps:
		if step == &"key_line" or step == &"gaps":
			continue
		_taken["%s %d %s" % [_fallback_size(window), n, String(step)]] = "%s %s" % [String(UiStyle.form()), String(arrangement)]


## The size word of a LAYOUT_FALLBACKS line: "390x664" at font scale 1.0 in
## English, "390x664@2.0" at font scale 2.0, "320x460@2.0/he" in Hebrew.
static func _fallback_size(window: Vector2) -> String:
	var word: String = _size_name(window)
	var fs: float = ThemePalette.font_scale()
	if not is_equal_approx(fs, 1.0):
		word += "@%.1f" % fs
	if I18n.language() != I18n.ENGLISH:
		word += "/" + String(I18n.language())
	return word


## CLEAN BOARD: the steps taken equal LAYOUT_FALLBACKS exactly.
func _check_fallbacks() -> void:
	var listed: Dictionary = {}
	for line: String in LAYOUT_FALLBACKS:
		var words: PackedStringArray = line.split(" ", false)
		_check(words.size() >= 4, "LAYOUT_FALLBACKS '%s' has sizes, levels, a step and a reason" % line)
		if words.size() < 3:
			continue
		for size: String in words[0].split(",", false):
			if _size_asked(size):
				for level: String in words[1].split(",", false):
					listed["%s %s %s" % [size, level, words[2]]] = true
	var extra: PackedStringArray = PackedStringArray()
	for key: String in _taken:
		if not listed.has(key):
			extra.append(key)
	var unused: PackedStringArray = PackedStringArray()
	for key: String in listed:
		if not _taken.has(key):
			unused.append(key)
	extra.sort()
	unused.sort()
	for key: String in extra:
		print("  TAKEN, NOT LISTED: %s (%s)" % [key, _taken[key]])
	_check(extra.is_empty() and unused.is_empty(),
		"the give-way steps taken equal LAYOUT_FALLBACKS (taken, not listed: %s; listed, not taken: %s)" % [str(extra), str(unused)])


## `--print-fallbacks`: the steps taken as LAYOUT_FALLBACKS lines, by step;
## the sizes with the same levels share a line.
func _print_fallbacks() -> void:
	for step: StringName in STEP_REASONS:
		var levels_of: Dictionary = {}
		for key: String in _taken:
			var words: PackedStringArray = key.split(" ")
			if StringName(words[2]) == step:
				(levels_of.get_or_add(words[0], []) as Array).append(words[1])
		var sizes_of: Dictionary = {}
		for size: String in levels_of:
			(sizes_of.get_or_add(",".join(PackedStringArray(levels_of[size] as Array)), []) as Array).append(size)
		for levels: String in sizes_of:
			print("PIN\t%s %s %s %s" % [",".join(PackedStringArray(sizes_of[levels] as Array)), levels, step, STEP_REASONS[step]])


## Touch phones (spec 15.23): level `n` with key hints hidden has no key
## line and keeps the clean board's rules.
func _test_touch(n: int, window: Vector2) -> void:
	var where: String = "touch level %d at %s" % [n, _size_name(window)]
	_section(where)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var line: Control = hud.get("key_line") as Control
	_check(line == null or not line.is_visible_in_tree(), "%s: no key line" % where)
	_check(not ((hud.call("layout_plan") as Dictionary).get(&"rects", {}) as Dictionary).has(&"key_line"),
		"%s: the plan keeps no room for a key line" % where)
	_check_clean(board, where, n, window)
	_check_icon_buttons(board, where, _reach(board))
	_check_no_errors(where)
	await _free_any_board(board)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## "Show controls early" (Settings, Display): every by-level control is on
## level `n`, and the clean board's rules hold.
func _test_show_all(n: int, window: Vector2) -> void:
	var where: String = "show all controls level %d at %s" % [n, _size_name(window)]
	_section(where)
	_settings.call("set_show_all_controls", true)
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var shown: Array[StringName] = HudReveal.shown_controls(level, true, false, _won_before(level))
	var hidden: PackedStringArray = PackedStringArray()
	for id: StringName in shown:
		if id == &"PulseTimer":
			# The countdown is drawn on Pulse (PulseFace), not a node of its own;
			# level 1 is timed since spec 15.36 (Task 28).
			var face: Object = hud.get(&"pulse_face") as Object
			if face == null or not bool(face.get(&"revealed")):
				hidden.append(String(id))
			continue
		if KEY_WORDS.has(id):
			if not _key_word_written(hud, id):
				hidden.append(String(id))
			continue
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null or not node.is_visible_in_tree():
			if id != &"TutorialButton" and id != &"ComboGoals":
				hidden.append(String(id))
	_check(hidden.is_empty(), "%s: every control HudReveal shows is visible %s" % [where, str(hidden)])
	_check_clean(board, where, n, window)
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_show_all_controls", false)


## The mistakes toggle shown ("Retry and show my mistakes") on level `n`:
## it joins the control row and the clean board's rules hold.
func _test_mistakes(n: int, window: Vector2) -> void:
	var where: String = "mistakes toggle level %d at %s" % [n, _size_name(window)]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	hud.call("set_mistakes_available", true, true)
	await _frames(3)
	var toggle: Control = hud.find_child("MistakesButton", true, false) as Control
	_check(toggle != null and toggle.is_visible_in_tree(), "%s: the toggle is shown" % where)
	_check_clean(board, where, n, window)
	_check_icon_buttons(board, where, _reach(board))
	_check_no_errors(where)
	await _free_any_board(board)


## Level `n`'s first replay at 960x540 in language `code`: Pulse shows
## Skip in its rect and the clean board's rules hold.
func _test_replay_fit(n: int, code: StringName) -> void:
	var window: Vector2 = Vector2(960.0, 540.0)
	var where: String = "replay level %d at 960x540 %s font %.1f" % [n, code, ThemePalette.font_scale()]
	_section(where)
	_settings.call("set_language", code)
	var board: Control = await _make_any_board(n, window)
	board.call("play_solution_step")
	await _frames(1)
	board.call("start_pulse")
	await _frames(4)
	_check(bool(board.call("is_replaying")), "%s: the replay runs" % where)
	_check_clean(board, where, n, window)
	board.call("skip_replay")
	await _frames(2)
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_language", I18n.ENGLISH)


## REVEAL: every id of HudReveal.CONTROL_IDS the level does not show is not
## on screen (the tiles by their tray, the rest anywhere in the HUD).
## A key word (KEY_WORDS) is written in the key line's text exactly on the
## levels that show it.
## What the board reads for HudReveal's `won_before`: a star saved for the
## level (the scratch save of this run), which shows a piece-star level's
## par chip.
func _won_before(level: LevelData) -> bool:
	return _saves != null and level != null and int(_saves.call("get_stars", level.number)) > 0


## KEY WORDS: the key line's text (written also where the line itself gave
## way) names the key `id` stands for.
func _key_word_written(hud: Control, id: StringName) -> bool:
	return Keycap.plain_text(str(hud.call("key_line_text"))).contains(Keycap.plain_text(I18n.t(KEY_WORDS[id])))


func _check_hidden(board: Control, label: String, level: LevelData) -> void:
	var hud: Control = _any_hud(board)
	var shown: Array[StringName] = HudReveal.shown_controls(level, false, false, _won_before(level))
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in HudReveal.CONTROL_IDS:
		if id == &"PulseTimer":
			# The countdown is drawn on Pulse (PulseFace), not a node of its own.
			var face: Object = hud.get(&"pulse_face") as Object
			if face == null or bool(face.get(&"revealed")) != shown.has(id):
				wrong.append("%s %s" % [id, "missing" if face == null else ("hidden" if shown.has(id) else "shown")])
			continue
		if KEY_WORDS.has(id):
			if _key_word_written(hud, id) != shown.has(id):
				wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
			continue
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null:
			wrong.append("%s missing" % id)
		elif node.is_visible_in_tree() != shown.has(id):
			# The Tutorial pill is also hidden on a level with no tutorial and
			# ComboGoals while it has no goals: shown ids may be hidden.
			var excused: bool = id == &"TutorialButton" or id == &"ComboGoals"
			if not shown.has(id) or not excused:
				wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
	_check(wrong.is_empty(), "%s: the HUD shows exactly what HudReveal says %s" % [label, str(wrong)])


## ICON BUTTONS (hud.gd, src/ui/hud_icons.gd): every icon button on screen is
## round, or a pill of the same height with its small word under the icon
## (E5), at least 44 x 44, inside the window, has no keycap on it, and, while
## key hints are shown, names its key in its tooltip. A row has all its words
## or none: Levels and Settings, and Hint, Tutorial, Restart and Notes.
func _check_icon_buttons(board: Control, label: String, reach: Rect2 = Rect2()) -> void:
	var hud: Control = _any_hud(board)
	# `reach`: the board's page where it scrolls (font scale above 1.0).
	var window: Rect2 = (reach if reach.has_area() else board.get_global_rect()).grow(0.5)
	var wrong: PackedStringArray = PackedStringArray()
	for key: String in ["hint_button", "tutorial_button", "restart_button", "mistakes_button", "menu_button", "settings_button"]:
		var button: Button = hud.get(key) as Button
		if button == null or not button.is_visible_in_tree():
			continue  # REVEAL: not on this level
		var rect: Rect2 = button.get_global_rect()
		var word: String = HudIcons.word_of(button)
		var fault: String = ""
		if HudIcons.icon_of(button) == &"":
			fault = "no icon"
		elif rect.size.x < 43.5 or rect.size.y < 43.5:
			fault = "smaller than 44"
		elif word.is_empty() and absf(rect.size.x - rect.size.y) > 1.0:
			fault = "no word and not round"
		elif not word.is_empty() and HudIcons.pill_word_rect(word, float((hud.call("layout_plan") as Dictionary).get(&"control_scale", 1.0)), rect.size).size.x > rect.size.x - 8.0:
			fault = "its word '%s' wider than the pill" % word
		elif not window.encloses(rect):
			fault = "outside"
		elif button.icon != null or not Keycap.key_of(button).is_empty():
			fault = "a keycap"
		elif button != hud.get("settings_button") and button != hud.get("mistakes_button") and Keycap.hints_shown() \
				and not KeyBindings.label(_action_of(hud, button)).is_empty() \
				and not button.tooltip_text.contains(KeyBindings.label(_action_of(hud, button))):
			fault = "no key in the tooltip"
		if not fault.is_empty():
			wrong.append("%s %s %s" % [button.name, fault, str(rect)])
	_check(wrong.is_empty(), "%s: the icon buttons are round or carry their word, at least 44 x 44, inside the window, keyed in the tooltip %s" % [label, str(wrong)])
	for row: Array in [["menu_button", "settings_button"], ["hint_button", "tutorial_button", "restart_button", "mistakes_button"]]:
		var words: PackedStringArray = PackedStringArray()
		var shown: int = 0
		for key: String in row:
			var button: Button = hud.get(key) as Button
			if button != null and button.is_visible_in_tree():
				shown += 1
				if not HudIcons.word_of(button).is_empty():
					words.append(HudIcons.word_of(button))
		_check(words.is_empty() or words.size() == shown, "%s: a row of icons has all its words or none (%s, %d buttons)" % [label, str(words), shown])


func _action_of(hud: Control, button: Button) -> StringName:
	if button == hud.get("tutorial_button"):
		return KeyBindings.TUTORIAL
	if button == hud.get("restart_button"):
		return KeyBindings.RESTART
	if button == hud.get("menu_button"):
		return KeyBindings.BACK
	return &"show_hint"


## One wave / turn readout (it speaks the wave; the chips are gone).
func _check_one_readout(board: Control, label: String, caption: String) -> void:
	var hud: Control = _any_hud(board)
	var indicators: Array[Node] = hud.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node.get_script() == WaveIndicator)
	var previews: Array[Node] = hud.find_children("WavePreview", "Control", true, false)
	var extra: PackedStringArray = PackedStringArray()
	for node: Node in hud.find_children("*", "Label", true, false):
		var text: String = (node as Label).text
		# "Turn 3 of 5" (a turn number), not a sentence that starts with the
		# verb, such as GameBoard.UPRIGHT_LINE.
		var turn_label: bool = text.begins_with("Turn ") and text.length() > 5 and text.substr(5, 1).is_valid_int()
		if turn_label or text.to_upper() == "NEXT WAVE" or text.begins_with("Wave "):
			extra.append(text)
	_check(indicators.size() == 1 and previews.is_empty() and extra.is_empty() and _part(hud, "TurnLabel") == null,
		"%s: one wave readout, no wave chips, no other turn or wave label %s" % [label, str(extra)])
	var indicator: WaveIndicator = hud.get("wave_indicator") as WaveIndicator
	_check(indicator.caption_text() == caption and indicator.accessibility_description.begins_with(caption),
		"%s: the heading says '%s' and the readout speaks '%s'" % [label, indicator.caption_text(), indicator.accessibility_description.left(48)])


func _check_score_marks(board: Control, label: String, level: LevelData) -> void:
	var score: ScoreDisplay = _any_hud(board).get("score_display") as ScoreDisplay
	var marks: PackedStringArray = score.star_marks()
	var stars: Control = score.get_node_or_null("Stars") as Control
	# What two and three stars ask, each with its small stars (E6: no "win" and
	# no bare number); a level that stars by pieces shows no score.
	var shown: Control = score.get_node_or_null("StarMarks") as Control
	_check(marks.size() == 2 and marks[0].replace(",", "") == str(level.star_2) and marks[1].replace(",", "") == str(level.star_3),
		"%s: star marks %s" % [label, str(marks)])
	if score.is_visible_in_tree():
		_check(stars != null and shown != null and stars.size.x > 40.0 and shown.size.x > 40.0 and stars.size.y >= 14.0 and shown.size.y >= float(UiStyle.MIN_TEXT_PX)
			and shown.position.y >= stars.position.y + stars.size.y - 1.0,
			"%s: the marks stand under the stars (%s, %s)" % [label, str(stars.get_rect()) if stars != null else "none", str(shown.get_rect()) if shown != null else "none"])
	_check(score.accessibility_description.contains("%d points" % level.star_2) and score.accessibility_description.contains("%d points" % level.star_3),
		"%s: the marks are in the accessible description" % label)


## The ScoreDisplay keeps its height when a combo multiplier and a gain
## appear (the worst case: a large score, a x9 combo, a five-digit gain).
func _check_score_height(board: Control, label: String) -> void:
	var score: ScoreDisplay = _any_hud(board).get("score_display") as ScoreDisplay
	var plain: float = score.get_combined_minimum_size().y
	var before: int = score.get_score()
	score.set_score(99999)
	score.set_multiplier(9)
	score.set_gain(99999)
	var with_combo: float = score.get_combined_minimum_size().y
	score.set_multiplier(1)
	score.clear_gain()
	score.set_score(before)
	_check(is_equal_approx(plain, with_combo), "%s: the score keeps its height with a combo shown (%.0f / %.0f px)" % [label, plain, with_combo])


## The banner after wave `wave` (1-based) names the wave and never says
## "Turn"; the status line does not repeat it.
func _check_banner(board: Control, label: String, wave: int) -> void:
	var banner: Label = board.get("_banner_label") as Label
	var text: String = banner.text if banner != null else ""
	var status: Label = _part(_any_hud(board), "Status") as Label
	var status_text: String = status.text.strip_edges() if status != null else ""
	# In a wing it may break after its colon (BannerPlace, ITS LINES).
	_check(text.replace("\n", " ").begins_with("Wave %d: +" % wave) and not text.contains("Turn") and not status_text.is_empty() and not text.contains(status_text),
		"%s: the banner says '%s', the status '%s'" % [label, text.replace("\n", " | "), status_text])


func _check_combos(board: Control, label: String, level: LevelData, expect_done: bool) -> void:
	var goals: ComboGoals = _any_hud(board).get("combo_goals") as ComboGoals
	if level.required_combos.is_empty():
		_check(not goals.visible, "%s: no required combo, ComboGoals hidden" % label)
		return
	var all_listed: bool = goals.visible and goals.goals == level.required_combos
	var state_ok: bool = true
	for combo_id: StringName in level.required_combos:
		state_ok = state_ok and goals.is_done(combo_id) == expect_done \
			and goals.accessibility_name.contains("%s, %s" % [GameTypes.combo_name(combo_id), "done" if expect_done else "not done yet"])
	_check(all_listed and state_ok and goals.focus_mode == Control.FOCUS_ALL and not goals.accessibility_description.is_empty(),
		"%s: required combos %s shown as %s ('%s')" % [label, str(level.required_combos), "done" if expect_done else "not done", goals.accessibility_name])


## Every tutorial step fits: every level at 960x540 and upright on
## PORTRAIT_FRAMES, at font scale 1.0 and 2.0; with `dialogs` also the
## intro dialog and the language popup upright.
func _tutorial_fits(count: int, dialogs: bool) -> void:
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for n: int in range(1, count + 1):
			await _test_tutorial_fit(n, Vector2(960.0, 540.0), scale)
		for frame: Vector2 in PORTRAIT_FRAMES:
			for n: int in range(1, count + 1):
				await _test_portrait_tutorial(n, frame, scale)
			if dialogs:
				await _test_portrait_dialog(frame, scale)
				await _test_portrait_popup(frame, scale)
				await _test_portrait_popup(frame, scale, &"he")
	_settings.call("set_font_scale", 1.0)
	_print_control_steps()


## Every step of level `n`'s tutorial on `frame` at font scale `scale`: the
## panel and its buttons lie inside the frame (spec 15.16), and the
## picture's grid, gauge and gauge note inside the picture.
func _test_tutorial_fit(n: int, frame: Vector2, scale: float) -> void:
	var holder: Control = Control.new()
	holder.name = "Frame"
	holder.size = frame
	root.add_child(holder)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": n})
	holder.add_child(board)
	await _frames(4)
	# Spec 15.30: tutorials are closed by default; open it as the Tutorial
	# key does, so every level keeps its fit coverage.
	if not bool(board.call("is_tutorial_open")):
		board.call("open_tutorial")
		await _frames(2)
	_check(bool(board.call("is_tutorial_open")), "level %d: the tutorial opens" % n)
	if not bool(board.call("is_tutorial_open")):
		await _free_board(board)
		return
	var where: String = "level %d tutorial %dx%d font %.1f" % [n, roundi(frame.x), roundi(frame.y), scale]
	var tutorial: Control = board.call("get_tutorial")
	# The steps the player shows (a step's "timer" mode, first world fix
	# round 1 of Task 6.3), not every step in the file.
	var total: int = int(tutorial.call("step_count"))
	var outside: PackedStringArray = PackedStringArray()
	var short: PackedStringArray = PackedStringArray()
	var overrun: PackedStringArray = PackedStringArray()
	var rules: PackedStringArray = PackedStringArray()
	for step: int in total:
		await _frames(3)
		# The picture's grid, gauge and gauge note lie inside the picture
		# (the settled picture: the note is written at the demo's end).
		tutorial.call("finish_animation")
		await _frames(1)
		_note_card(tutorial, n, step, frame, scale, rules)
		var stage: Control = tutorial.find_child("Stage", true, false) as Control
		if stage != null and stage.is_visible_in_tree():
			var box: Rect2 = stage.get_global_rect().grow(0.5)
			for piece_name: String in ["Board", "Gauge", "GaugeNote"]:
				var piece: Control = stage.get_node_or_null(piece_name) as Control
				if piece != null and piece.is_visible_in_tree() and not box.encloses(piece.get_global_rect()):
					overrun.append("step %d %s %s in %s" % [step + 1, piece_name, str(piece.get_global_rect()), str(stage.get_global_rect())])
		var parts: Array[Control] = [tutorial.find_child("Panel", true, false) as Control]
		for button_name: String in ["SkipButton", "BackButton", "ReplayButton", "NextButton"]:
			parts.append(tutorial.find_child(button_name, true, false) as Control)
		for part: Control in parts:
			if part == null or not part.is_visible_in_tree():
				continue
			var rect: Rect2 = part.get_global_rect()
			if rect.position.x < -0.5 or rect.position.y < -0.5 or rect.end.x > frame.x + 0.5 or rect.end.y > frame.y + 0.5:
				outside.append("step %d %s %s" % [step + 1, part.name, str(rect)])
		var next: Control = tutorial.find_child("NextButton", true, false) as Control
		if next.size.y < 43.5:
			short.append("step %d %.0f" % [step + 1, next.size.y])
		tutorial.call("next")
	_check(outside.is_empty(), "%s: every step's panel and buttons fit %s" % [where, str(outside)])
	_check(short.is_empty(), "%s: Next is at least 44 px tall %s" % [where, str(short)])
	_check(overrun.is_empty(), "%s: every step's grid, gauge and gauge note lie inside the picture %s" % [where, str(overrun)])
	_check(rules.is_empty(), "%s: every step keeps the rules of the card %s" % [where, str(rules)])
	_check_no_errors(where)
	await _free_board(board)


## What is wrong with the card of the step on screen (TutorialCard), added
## to `rules`; how the card of a step about a control stands goes to
## _control_steps.
func _note_card(tutorial: Control, n: int, step: int, window: Vector2, scale: float, rules: PackedStringArray) -> void:
	var player: TutorialPlayer = tutorial as TutorialPlayer
	for problem: String in TutorialCard.problems(player):
		rules.append("step %d: %s" % [step + 1, problem])
	if player.named_control() != &"" and player.current_step().demo == null:
		var key: String = "%s font %.1f" % [_size_name(window), scale]
		var stands: Dictionary = _control_steps.get_or_add(key, {})
		var side: StringName = player.layout_plan()["stands"]
		(stands.get_or_add(side, []) as Array).append("%d.%d %s" % [n, step + 1, player.named_control()])


## Prints where the card stood for the steps about a control, by window.
func _print_control_steps() -> void:
	for key: String in _control_steps:
		var stands: Dictionary = _control_steps[key]
		for side: StringName in stands:
			var steps: Array = stands[side]
			print("  info  %s: %d step(s) about a control, the card %s it: %s" % [key, steps.size(), side if side != &"alone" else &"shows a small picture of", ", ".join(PackedStringArray(steps))])
	_control_steps.clear()


## SIDEWAYS TUTORIAL: every level's tutorial at every
## Shots.SIDEWAYS_TUTORIAL_SIZES size on a touch phone, font 1.0 and 2.0, in
## English; then every pin of Shots.SIDEWAYS_TUTORIAL_PINS must have been
## taken (a pin no longer needed must be removed).
func _sideways_tutorials(count: int) -> void:
	_settings.call("set_language", I18n.ENGLISH)
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	var taken: Dictionary = {}
	for scale: float in [1.0, 2.0]:
		_settings.call("set_font_scale", scale)
		for window: Vector2 in Shots.SIDEWAYS_TUTORIAL_SIZES:
			for n: int in range(1, count + 1):
				await _test_sideways_tutorial(n, window, scale, taken)
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()
	var unused: PackedStringArray = PackedStringArray()
	for size_key: String in Shots.SIDEWAYS_TUTORIAL_PINS:
		var levels: Dictionary = Shots.SIDEWAYS_TUTORIAL_PINS[size_key] as Dictionary
		for n: int in levels:
			for region: String in (levels[n] as Dictionary):
				if not taken.has("%s %d %s" % [size_key, n, region]):
					unused.append("%s level %d %s" % [size_key, n, region])
	_check(unused.is_empty(), "sideways tutorial: every SIDEWAYS_TUTORIAL_PINS pin is still taken %s" % str(unused))
	_print_control_steps()


## Level `n`'s tutorial sideways for a window of `window` points at font
## scale `scale`: each step measured with Shots.measure_screen(); a region
## short by more than its pin fails, a pinned one is noted in `taken`.
func _test_sideways_tutorial(n: int, window: Vector2, scale: float, taken: Dictionary) -> void:
	var size_key: String = _size_name(window)
	_check(_form_of(window) == UiStyle.FORM_SIDEWAYS, "%s is sideways on a touch phone" % size_key)
	UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
	var frame: Vector2 = _frame_for(window)
	var board: Control = await _make_board(n, frame)
	if not bool(board.call("is_tutorial_open")):
		board.call("open_tutorial")
		await _frames(2)
	var where: String = "sideways tutorial level %d %s font %.1f" % [n, size_key, scale]
	_check(bool(board.call("is_tutorial_open")), "%s: the tutorial opens" % where)
	if not bool(board.call("is_tutorial_open")):
		await _free_portrait_board(board)
		return
	var tutorial: Control = board.call("get_tutorial")
	# The steps the player shows (a step's "timer" mode, first world fix
	# round 1 of Task 6.3), not every step in the file.
	var total: int = int(tutorial.call("step_count"))
	var short: PackedStringArray = PackedStringArray()
	var outside: PackedStringArray = PackedStringArray()
	var rules: PackedStringArray = PackedStringArray()
	for step: int in total:
		await _frames(2)
		# At rest: the whole caption, the still picture and its frames.
		tutorial.call("finish_animation")
		await _frames(2)
		_note_card(tutorial, n, step, window, scale, rules)
		var rows: Array[Dictionary] = Shots.measure_screen(board, Rect2(Vector2.ZERO, frame), &"tutorial", "", scale, false)
		for row: Dictionary in rows:
			var short_by: float = float(row["short_by"])
			if short_by <= 0.5:
				continue
			var pin: float = Shots.tutorial_pin(size_key, n, scale, row)
			if short_by <= pin + 0.5:
				taken["%s %d %s" % [size_key, n, Shots.pin_name(row)]] = true
			else:
				short.append("step %d %s short by %.0f (%s)" % [step + 1, row["region"], short_by, row["detail"]])
		for part_name: String in ["Panel", "SkipButton", "BackButton", "ReplayButton", "NextButton"]:
			var part: Control = tutorial.find_child(part_name, true, false) as Control
			if part == null or not part.is_visible_in_tree():
				continue
			var rect: Rect2 = part.get_global_rect()
			if rect.position.x < -0.5 or rect.position.y < -0.5 or rect.end.x > frame.x + 0.5 or rect.end.y > frame.y + 0.5:
				outside.append("step %d %s %s" % [step + 1, part_name, str(rect)])
		tutorial.call("next")
	_check(short.is_empty(), "%s: no region short beyond its pin %s" % [where, str(short)])
	_check(outside.is_empty(), "%s: the panel and its buttons lie inside the window %s" % [where, str(outside)])
	_check(rules.is_empty(), "%s: every step keeps the rules of the card %s" % [where, str(rules)])
	_check_no_errors(where)
	await _free_portrait_board(board)


## Every step of level `n`'s tutorial upright (see _test_tutorial_fit()).
func _test_portrait_tutorial(n: int, frame: Vector2, scale: float) -> void:
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	await _test_tutorial_fit(n, frame, scale)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The intro dialog (every level has a tutorial instead, so level 64's
## intro is shown the way load_level() shows one): upright it is at most
## the window's width - 32 and lies inside the window.
func _test_portrait_dialog(frame: Vector2, scale: float) -> void:
	var where: String = "dialog portrait %dx%d font %.1f" % [roundi(frame.x), roundi(frame.y), scale]
	_section(where)
	UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	var holder: Control = Control.new()
	holder.name = "Frame"
	holder.size = frame
	root.add_child(holder)
	var board: Control = (load(BOARD_SCENE) as PackedScene).instantiate() as Control
	board.call("setup", {"level_number": 64})
	holder.add_child(board)
	await _frames(4)
	board.call("close_dialog")
	var level: LevelData = board.get("level") as LevelData
	board.call("_show_dialog", &"intro", "Level %d" % level.number, level.intro, "Start")
	await _frames(4)
	var panel: Control = board.find_child("Dialog", false, false).find_child("Panel", true, false) as Control
	var rect: Rect2 = panel.get_global_rect() if panel != null else Rect2()
	_check(panel != null and panel.is_visible_in_tree(), "%s: the intro dialog opens" % where)
	_check(rect.size.x <= frame.x - 32.0 + 0.5 and Rect2(Vector2.ZERO, frame).grow(0.5).encloses(rect),
		"%s: the dialog %s is at most %.0f wide and inside the window" % [where, str(rect), frame.x - 32.0])
	_check_no_errors(where)
	holder.queue_free()
	await _frames(2)
	UiStyle.set_form(UiStyle.FORM_LANDSCAPE)


## The HUD's language popup upright: inside the window, at most its width -
## 32, all seven flags at least 44 x 44. The root's content is the frame
## here (content_scale_size, aspect ignored: a headless window keeps its own
## size), as on a phone, so the popup measures the real screen.
func _test_portrait_popup(frame: Vector2, scale: float, language: StringName = &"en") -> void:
	var where: String = "language popup portrait %dx%d font %.1f %s" % [roundi(frame.x), roundi(frame.y), scale, language]
	_section(where)
	_settings.call("set_language", language)
	var real_scale: Vector2i = root.content_scale_size
	var real_aspect: Window.ContentScaleAspect = root.content_scale_aspect
	root.content_scale_size = Vector2i(frame)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	await _frames(2)
	var board: Control = await _make_portrait_board(44, frame)
	var picker: Control = _any_hud(board).get("language_picker") as Control
	picker.call("open_popup")
	await _frames(3)
	var popup: Window = picker.find_child("LanguagePopup", true, false) as Window
	_check(popup != null and popup.visible, "%s: the popup opens" % where)
	var wrong: PackedStringArray = LanguageListChecks.problems(picker, frame)
	_check(wrong.is_empty(), "%s: one line per language, flag and name, in sight and in the window %s" % [where, str(wrong)])
	if popup != null:
		popup.hide()
	await _frames(2)
	# A flag button near the bottom of the window opens its popup above it.
	var low: Control = LanguagePicker.new()
	low.set("compact", true)
	board.add_child(low)
	low.position = Vector2(frame.x - 80.0, frame.y - 60.0)
	await _frames(2)
	low.call("open_popup")
	await _frames(2)
	var low_popup: Window = low.find_child("LanguagePopup", true, false) as Window
	var low_rect: Rect2 = Rect2(Vector2(low_popup.position), Vector2(low_popup.size)) if low_popup != null else Rect2()
	var opener: Control = low.call("opener") as Control
	_check(low_popup != null and low_popup.visible and Rect2(Vector2.ZERO, frame).grow(0.5).encloses(low_rect)
		and low_rect.end.y <= opener.get_global_rect().position.y + 0.5,
		"%s: near the bottom it opens above its flag (%s, flag %s)" % [where, str(low_rect), str(opener.get_global_rect())])
	if low_popup != null:
		low_popup.hide()
	await _frames(2)
	_check_no_errors(where)
	await _free_portrait_board(board)
	_settings.call("set_language", I18n.ENGLISH)
	root.content_scale_size = real_scale
	root.content_scale_aspect = real_aspect
	await _frames(2)


## The language list on phones held sideways, where it is higher than the
## room and scrolls inside itself, at font scale 1.0 and 2.0, in English and
## Hebrew; opened by a finger it shows no focus ring, by a key it does.
func _sideways_lists() -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	for scale: float in [1.0, 2.0] as Array[float]:
		_settings.call("set_font_scale", scale)
		for window: Vector2 in [Vector2(752.0, 290.0), Vector2(568.0, 270.0), Vector2(863.0, 355.0)] as Array[Vector2]:
			for language: StringName in [&"en", &"he"] as Array[StringName]:
				await _test_sideways_list(window, scale, language)
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


func _test_sideways_list(window: Vector2, scale: float, language: StringName) -> void:
	var where: String = "language list sideways %s font %.1f %s" % [_size_name(window), scale, language]
	_section(where)
	_settings.call("set_language", language)
	var real_scale: Vector2i = root.content_scale_size
	var real_aspect: Window.ContentScaleAspect = root.content_scale_aspect
	var frame: Vector2 = _frame_for(window)
	root.content_scale_size = Vector2i(frame)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	await _frames(2)
	var board: Control = await _make_any_board(44, window)
	_check(UiStyle.form() == UiStyle.FORM_SIDEWAYS, "%s: a touch phone held sideways" % where)
	var picker: Control = _any_hud(board).get("language_picker") as Control
	var opener: Control = picker.call("opener") as Control
	for keyed: bool in [false, true] as Array[bool]:
		opener.grab_focus(not keyed)
		picker.call("open_popup")
		await _frames(3)
		var wrong: PackedStringArray = LanguageListChecks.problems(picker, frame)
		_check(wrong.is_empty(), "%s: one line per language, flag and name, in sight and in the window %s" % [where, str(wrong)])
		var target: Control = picker.call("focus_target_in_popup") as Control
		_check(target != null and target.has_focus() and target.has_focus(true) == keyed,
			"%s: the chosen language has the focus, its ring %s" % [where, "shown after a key" if keyed else "not shown to a finger"])
		var popup: Window = picker.find_child("LanguagePopup", true, false) as Window
		if popup != null:
			popup.hide()
		await _frames(2)
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_language", I18n.ENGLISH)
	root.content_scale_size = real_scale
	root.content_scale_aspect = real_aspect
	await _frames(2)


## THE HELP SENTENCE NEVER CUT (E3): the longest sentences the board writes
## with no shorter form, in English and in Russian (the longest words), on a
## level with few readouts, one with a gauge and one with everything, at font
## scale 1.0, 1.5 and 2.0 on touch phones. The sentence is whole in 12 px or
## more and over nothing else; the readouts that gave it room keep a row of
## theirs; a short sentence gives the room back.
func _long_sentences() -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	for scale: float in [1.0, 1.5, 2.0] as Array[float]:
		_settings.call("set_font_scale", scale)
		for window: Vector2 in [Vector2(752.0, 290.0), Vector2(568.0, 270.0), Vector2(402.0, 679.0), Vector2(360.0, 640.0)] as Array[Vector2]:
			for code: StringName in [I18n.ENGLISH, &"ru"] as Array[StringName]:
				_settings.call("set_language", code)
				for n: int in [14, 35, 62] as Array[int]:
					await _test_long_sentences(n, window, code, scale)
	_settings.call("set_font_scale", 1.0)
	_settings.call("set_language", I18n.ENGLISH)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


func _test_long_sentences(n: int, window: Vector2, code: StringName, scale: float) -> void:
	var where: String = "long sentences level %d %s font %.1f %s" % [n, _size_name(window), scale, code]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var label: Label = hud.call("help_label") as Label
	hud.call("set_status", "Kin")
	await _frames(1)
	var home: Rect2 = label.get_global_rect()
	var type: int = label.get_theme_font_size(&"font_size")
	var sentences: Array[String] = [
		I18n.t("Rewind did not work: the earlier waves could not be played again. Nothing was changed."),
		I18n.t("%s at %d percent chaos: the board is all order. This try is over; Retry starts fresh.") % ["Basis", 0],
	]
	if window.x > window.y:
		sentences.append(I18n.t("Turn your phone upright for a bigger board."))
	for sentence: String in sentences:
		hud.call("set_status", sentence)
		await _frames(1)
		var name: String = "%s '%s...'" % [where, sentence.left(18)]
		_check(label.text == sentence and label.get_line_count() <= label.get_visible_line_count(),
			"%s: whole (%d of %d lines, %d px, %s)" % [name, label.get_visible_line_count(), label.get_line_count(), label.get_theme_font_size(&"font_size"), str(label.size)])
		var px: int = label.get_theme_font_size(&"font_size")
		_check(px >= UiStyle.MIN_TEXT_PX, "%s: in 12 px or more" % name)
		_check_line_breaks(hud, name)
		if px < type:
			# The largest type its place allows: a pixel more, and its lines
			# are higher than the box with the line that is free beside it.
			var font: Font = label.get_theme_font(&"font")
			var lines: int = roundi(font.get_multiline_string_size(sentence, HORIZONTAL_ALIGNMENT_LEFT, label.size.x, px + 1).y / font.get_height(px + 1))
			var place: float = home.size.y + minf(float(hud.call("_status_line_height", type)), float(hud.call("_help_room")))
			var higher: float = float(lines) * float(hud.call("_status_line_height", px + 1))
			_check(higher > place + 0.5, "%s: in the largest type its place allows (%d px of %d; %d lines of %d px need %.0f, there are %.0f)" % [name, px, type, lines, px + 1, higher, place])
		var over: PackedStringArray = PackedStringArray()
		var box: Rect2 = label.get_global_rect().grow(-0.5)
		var readouts: Control = hud.find_child("ReadoutsPane", true, false) as Control
		for part: Control in [readouts, hud.find_child("CountLine", true, false), hud.get("combo_goals"), hud.get("entropy_gauge"), hud.get("menu_button"), hud.get("_level_label"), hud.get("settings_button")]:
			if part != null and part.is_visible_in_tree() and not readouts.is_ancestor_of(part) and part.get_global_rect().intersects(box):
				over.append(part.name)
		_check(over.is_empty() and board.get_global_rect().encloses(box), "%s: over nothing else, inside the window %s %s" % [name, str(over), str(box)])
		var scrolls: Dictionary = hud.call("wing_scrolls")
		if not scrolls.is_empty():
			var pane: Rect2 = scrolls[&"pane"]["rect"]
			_check(pane.size.y >= 17.0 * scale, "%s: the readouts keep a row (%s)" % [name, str(pane)])
	hud.call("set_status", "Kin")
	await _frames(1)
	_check(label.get_global_rect().is_equal_approx(home) and label.get_theme_font_size(&"font_size") == type,
		"%s: a short sentence gives the room back (%s, %s)" % [where, str(label.get_global_rect()), str(home)])
	_check_no_errors(where)
	await _free_any_board(board)


## WHOLE LINES ON A SMALL PHONE (A WHOLE LINE in board_layout.gd): an iPhone SE
## in Safari and a small Android phone, at font scale 1.0, on every level whose
## header scrolled there. Where 2 px of the cell are enough nothing scrolls;
## on levels 55, 62 and 64, which ask for combos, no line that is seen at rest
## is cut.
func _whole_lines() -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	for window: Vector2 in [Vector2(375.0, 553.0), Vector2(360.0, 560.0)] as Array[Vector2]:
		for n: int in [55, 57, 58, 59, 60, 61, 62, 63, 64] as Array[int]:
			await _test_whole_lines(n, window)
	await _test_words_or_readouts()
	await _test_sentence_borrows()
	await _test_free_room_first()
	await _test_pane_keeps_its_place()
	await _test_pane_follows_the_keys()
	await _test_a_finger_focus_stays_undrawn()
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## The small words under the round buttons never cost the readouts
## (_costs_nothing() in board_layout.gd): level 55 on an iPhone SE in Safari.
## With the Notes button in the row the words left 27 of 101 px of the
## readouts in sight (fourth review, 2026-12-24).
func _test_words_or_readouts() -> void:
	_section("words or readouts")
	for code: StringName in [&"en", &"ru", &"pl"] as Array[StringName]:
		_settings.call("set_language", code)
		for notes: bool in [false, true] as Array[bool]:
			var where: String = "level 55 375x553 %s%s" % [code, ", the Notes button shown" if notes else ""]
			var board: Control = await _make_any_board(55, Vector2(375.0, 553.0))
			var hud: Control = _any_hud(board)
			hud.call("set_mistakes_available", notes, true)
			await _frames(3)
			var plan: Dictionary = hud.call("layout_plan")
			var shown: float = (plan[&"pane"] as Rect2).size.y if plan.has(&"pane") else INF
			_check(shown >= 57.0, "%s: the readouts keep their lines (%.0f px in sight)" % [where, shown])
			_check_no_errors(where)
			await _free_any_board(board)
	_settings.call("set_language", I18n.ENGLISH)


## THE SENTENCE BORROWS (board_layout.gd): at a larger type the plan gives the
## help sentence one line, and a sentence that needs two takes the second from
## the readouts, in the type the player asked for; also where all of them
## showed. They stand still again, whole, with a short sentence, and nothing
## cuts what is drawn round them then.
func _test_sentence_borrows() -> void:
	for case: Array in [[&"en", 47, 2.0], [&"ru", 35, 2.0], [&"ru", 41, 1.5]] as Array[Array]:
		_settings.call("set_language", case[0])
		_settings.call("set_font_scale", case[2])
		var where: String = "the sentence borrows, level %d 390x664 %s @%.1f" % [case[1], case[0], case[2]]
		_section(where)
		var board: Control = await _make_any_board(case[1], Vector2(390.0, 664.0))
		var hud: Control = _any_hud(board)
		var label: Label = hud.call("help_label") as Label
		var pane: Control = hud.find_child("ReadoutsPane", true, false) as Control
		var type: int = hud.call("_status_px")
		_check((hud.call("layout_plan")[&"steps"] as Array).has(&"help_one_line") and not (hud.call("layout_plan")[&"steps"] as Array).has(&"header_scroll"),
			"%s: one line for the sentence, readouts that do not scroll" % where)
		_check(label.get_line_count() == 2 and label.get_theme_font_size(&"font_size") == type and label.get_visible_line_count() == 2,
			"%s: '%s' on two lines in %d px (%d lines, %d px)" % [where, label.text, type, label.get_line_count(), label.get_theme_font_size(&"font_size")])
		_check(not (hud.call("wing_scrolls") as Dictionary).is_empty() and pane.clip_contents, "%s: the readouts scroll meanwhile" % where)
		hud.call("set_status", "Kin")
		await _frames(1)
		_check((hud.call("wing_scrolls") as Dictionary).is_empty() and not pane.clip_contents, "%s: with a short one they stand still, whole" % where)
		_check_no_errors(where)
		await _free_any_board(board)
	_settings.call("set_font_scale", 1.0)
	_settings.call("set_language", I18n.ENGLISH)


## THE FREE ROOM FIRST: the second line of a sentence stands on what is free
## over the board, and only the rest of it is borrowed from the readouts (last
## review, 2026-12-25: level 24 on a phone of 412x795, text size 1.5: the
## score was cut through and the points of its stars gone, over 51 empty
## points).
func _test_free_room_first() -> void:
	for case: Array in [[&"en", 24, 1.5, Vector2(412.0, 795.0), false], [&"ru", 14, 2.0, Vector2(412.0, 795.0), false], [&"ru", 19, 1.2, Vector2(360.0, 640.0), true]] as Array[Array]:
		_settings.call("set_language", case[0])
		_settings.call("set_font_scale", case[2])
		var where: String = "free room first, level %d %s %s @%.1f" % [case[1], _size_name(case[3]), case[0], case[2]]
		_section(where)
		var board: Control = await _make_any_board(case[1], case[3])
		var hud: Control = _any_hud(board)
		if case[4]:
			hud.call("set_mistakes_available", true, true)
			await _frames(3)
		var label: Label = hud.call("help_label") as Label
		var type: int = hud.call("_status_px")
		_check(label.get_line_count() == 2 and label.get_theme_font_size(&"font_size") == type, "%s: '%s' on two lines in %d px (%d, %d px)" % [where, label.text, type, label.get_line_count(), label.get_theme_font_size(&"font_size")])
		_check((hud.call("wing_scrolls") as Dictionary).is_empty(), "%s: the readouts stay whole" % where)
		_check(label.get_global_rect().end.y <= (board.get("_grid") as Control).get_global_rect().position.y, "%s: the line ends over the board" % where)
		_check_no_errors(where)
		await _free_any_board(board)
	_settings.call("set_font_scale", 1.0)
	_settings.call("set_language", I18n.ENGLISH)


## The readouts stay where the player scrolled them: a passing sentence that
## leaves them whole, or a new layout, does not send them back to their top,
## and one that has the keyboard focus is in sight again after it (last
## review, 2026-12-25: level 47, text size 1.5, a tap on the gauge).
func _test_pane_keeps_its_place() -> void:
	_settings.call("set_font_scale", 1.5)
	var where: String = "the readouts keep their place, level 47 390x664 @1.5"
	_section(where)
	var board: Control = await _make_any_board(47, Vector2(390.0, 664.0))
	var hud: Control = _any_hud(board)
	_check(not (hud.call("wing_scrolls") as Dictionary).is_empty(), "%s: they scroll under the opening line" % where)
	hud.call("_scroll_pane", 1000.0)
	var at: float = hud.call("wing_scroll_offset")
	_check(at > 10.0, "%s: scrolled to %.0f" % [where, at])
	hud.call("show_help_for", "42%", 4.0)
	_check((hud.call("wing_scrolls") as Dictionary).is_empty(), "%s: whole under a short line" % where)
	hud.call("step", 5.0)
	_check(is_equal_approx(float(hud.call("wing_scroll_offset")), at), "%s: after it they are where they were (%.0f, %.0f)" % [where, hud.call("wing_scroll_offset"), at])
	hud.call("_relayout")
	await _frames(2)
	_check(is_equal_approx(float(hud.call("wing_scroll_offset")), at), "%s: and after a new layout (%.0f, %.0f)" % [where, hud.call("wing_scroll_offset"), at])
	hud.call("show_help_for", "42%", 4.0)
	await _tap_readout(hud, hud.get("score_display") as Control)
	hud.call("step", 5.0)
	_check(is_equal_approx(float(hud.call("wing_scroll_offset")), at), "%s: and after a tap on one of them while the short line stood (%.0f, %.0f)" % [where, hud.call("wing_scroll_offset"), at])
	board.call("_focus_cursor")
	await _frames(1)
	_check(is_equal_approx(float(hud.call("wing_scroll_offset")), at), "%s: and with the focus back on the board (%.0f, %.0f)" % [where, hud.call("wing_scroll_offset"), at])
	hud.call("_scroll_pane", -1000.0)
	_check(float(hud.call("wing_scroll_offset")) == 0.0, "%s: scrolled back to the top" % where)
	var score: Control = hud.get("score_display") as Control
	for passing: bool in [false, true]:
		if passing:
			hud.call("show_help_for", "42%", 4.0)
			hud.call("step", 5.0)
		else:
			score.grab_focus()
		await _frames(1)
		var pane: Rect2 = (hud.call("wing_scrolls") as Dictionary)[&"pane"]["rect"]
		pane.position += hud.global_position
		_check(pane.grow(1.0).encloses(score.get_global_rect()), "%s: the focused score is whole%s (%s in %s)" % [where, " after a passing line" if passing else "", str(score.get_global_rect()), str(pane)])
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_font_scale", 1.0)


## The readout the keys stand on is in sight, also under a sentence that takes
## a line from the pane, and that is no place the player scrolled to: with the
## keys back on the board the readouts are seen from their top again (closing
## review, 2026-12-25: level 25, text size 1.2: after one look at the score
## every sentence of two lines cut the wave readout). The player's own scroll
## goes before the keys' readout.
func _test_pane_follows_the_keys() -> void:
	const LONG: PackedStringArray = ["This try can't be won any more. Tap Restart.", "Hint: tap Kin [+], then tap the framed cell until it faces down."]
	_settings.call("set_font_scale", 1.2)
	var where: String = "the keys in the readouts, level 25 375x553 @1.2"
	_section(where)
	var board: Control = await _make_any_board(25, Vector2(375.0, 553.0))
	var hud: Control = _any_hud(board)
	var score: Control = hud.get("score_display") as Control
	var wave: Control = hud.get("wave_indicator") as Control
	_check((hud.call("wing_scrolls") as Dictionary).is_empty(), "%s: they are whole at the start" % where)
	score.grab_focus()
	await _frames(1)
	hud.call("set_status", LONG[0])
	_check(not (hud.call("wing_scrolls") as Dictionary).is_empty() and _readout_seen(hud, score), "%s: the focused score is whole under a sentence of two lines" % where)
	hud.call("set_status", LONG[1])
	_check(not (hud.call("wing_scrolls") as Dictionary).is_empty() and _readout_seen(hud, score), "%s: and under a second one after it" % where)
	hud.call("_relayout")
	await _frames(2)
	_check(not (hud.call("wing_scrolls") as Dictionary).is_empty() and _readout_seen(hud, score), "%s: and after a new layout" % where)
	board.call("_focus_cursor")
	await _frames(1)
	_check(float(hud.call("wing_scroll_offset")) == 0.0 and _readout_seen(hud, wave), "%s: with the keys on the board the wave readout is whole again (%.0f)" % [where, hud.call("wing_scroll_offset")])
	for text: String in ["Kin", LONG[0], LONG[1]] as Array[String]:
		hud.call("set_status", text)
		_check(float(hud.call("wing_scroll_offset")) == 0.0 and _readout_seen(hud, wave), "%s: and stays so under '%s' (%.0f)" % [where, text, hud.call("wing_scroll_offset")])
	# A finger on a readout, also on the one the keys stand on, takes them as
	# they are: nothing moves, then or at the next line.
	for touched: Control in [score, wave] as Array[Control]:
		board.call("_focus_cursor")
		await _frames(1)
		hud.call("_scroll_pane", -1000.0)
		score.grab_focus()
		await _frames(1)
		var shown: float = hud.call("wing_scroll_offset")
		_check(shown > 0.0 and _readout_seen(hud, score), "%s: the keys bring the score in sight (%.0f)" % [where, shown])
		await _tap_readout(hud, touched)
		_check(root.gui_get_focus_owner() == touched and not touched.has_focus(true), "%s: a tap gives %s a focus that is not drawn" % [where, touched.name])
		_check(is_equal_approx(float(hud.call("wing_scroll_offset")), shown), "%s: a finger that lands on %s moves nothing (%.0f, %.0f)" % [where, touched.name, hud.call("wing_scroll_offset"), shown])
		hud.call("set_status", LONG[0])
		_check(is_equal_approx(float(hud.call("wing_scroll_offset")), shown), "%s: nor does the next line (%.0f, %.0f)" % [where, hud.call("wing_scroll_offset"), shown])
	board.call("_focus_cursor")
	await _frames(1)
	score.grab_focus()
	await _frames(1)
	hud.call("_scroll_pane", -1000.0)
	for text: String in [LONG[1], "Kin", LONG[0]] as Array[String]:
		hud.call("set_status", text)
		_check(float(hud.call("wing_scroll_offset")) == 0.0, "%s: the player's own scroll to the top stays under '%s' (%.0f)" % [where, text, hud.call("wing_scroll_offset")])
	_check_no_errors(where)
	await _free_any_board(board)
	_settings.call("set_font_scale", 1.0)


## A sentence so long that the wing makes a pane moves the readouts into it: a
## finger's focus on one of them comes along without a ring, and the pane opens
## at its top; the keys' focus keeps its ring and its readout in sight (last
## look, 2026-12-25: level 62 held sideways).
func _test_a_finger_focus_stays_undrawn() -> void:
	const LONG: String = "The Observer asks for more than this wave brings, so keep the pieces where they are and wait for the next wave."
	for by_key: bool in [false, true]:
		var where: String = "level 62 752x290, %s on the score" % ("the keys" if by_key else "a finger")
		_section(where)
		var board: Control = await _make_any_board(62, Vector2(752.0, 290.0))
		var hud: Control = _any_hud(board)
		var score: Control = hud.get("score_display") as Control
		if by_key:
			score.grab_focus()
			await _frames(1)
		else:
			await _tap_readout(hud, score)
		_check((hud.get("_pane") as Dictionary).is_empty() and root.gui_get_focus_owner() == score and score.has_focus(true) == by_key, "%s: no pane yet, the focus %s" % [where, "drawn" if by_key else "not drawn"])
		hud.call("set_status", LONG)
		await _frames(4)
		_check(not (hud.call("wing_scrolls") as Dictionary).is_empty(), "%s: a long sentence makes the readouts scroll" % where)
		_check(root.gui_get_focus_owner() == score and score.has_focus(true) == by_key, "%s: the focus is %s still" % [where, "drawn" if by_key else "not drawn"])
		if by_key:
			_check(_readout_seen(hud, score), "%s: the score is in sight" % where)
		else:
			_check(float(hud.call("wing_scroll_offset")) == 0.0, "%s: they are seen from their top (%.0f)" % [where, hud.call("wing_scroll_offset")])
		_check_no_errors(where)
		await _free_any_board(board)


## A finger taps the middle of what is seen of `part`.
func _tap_readout(hud: Control, part: Control) -> void:
	var seen: Rect2 = part.get_global_rect()
	var scrolls: Dictionary = hud.call("wing_scrolls")
	if not scrolls.is_empty() and (hud.get("_pane_box") as Control).is_ancestor_of(part):
		seen = seen.intersection((hud.get("_pane_box") as Control).get_global_rect())
	Finger.press(root, seen.get_center(), true)
	await _frames(1)
	Finger.press(root, seen.get_center(), false)
	await _frames(1)


## `part` is whole in the readouts' pane, or nothing scrolls there.
func _readout_seen(hud: Control, part: Control) -> bool:
	var scrolls: Dictionary = hud.call("wing_scrolls")
	if scrolls.is_empty():
		return true
	var pane: Rect2 = scrolls[&"pane"]["rect"]
	pane.position += hud.global_position
	return pane.grow(1.0).encloses(part.get_global_rect())


func _test_whole_lines(n: int, window: Vector2) -> void:
	var where: String = "whole lines level %d %s" % [n, _size_name(window)]
	_section(where)
	var board: Control = await _make_any_board(n, window)
	var hud: Control = _any_hud(board)
	var plan: Dictionary = hud.call("layout_plan")
	var scrolls: Dictionary = hud.call("wing_scrolls")
	_check(scrolls.is_empty() == not [55, 62, 64].has(n), "%s: the readouts %s" % [where, "scroll" if not scrolls.is_empty() else "stand still"])
	_check(float(plan[&"cell"]) >= BoardLayout.CELL_MIN_SIDEWAYS, "%s: cells of %.0f px" % [where, plan[&"cell"]])
	if not scrolls.is_empty():
		var foot: float = hud.global_position.y + (scrolls[&"pane"]["rect"] as Rect2).end.y
		var seen: int = 0
		var lines: Array[Rect2] = []
		for part: Control in [hud.get("wave_indicator"), hud.get("par_chip"), hud.get("observers_readout")] as Array[Control]:
			if part != null and part.is_visible_in_tree():
				lines.append(part.get_global_rect())
		var score: Control = hud.get("score_display") as Control
		if score != null and score.is_visible_in_tree():
			var places: Dictionary = score.call("places", score.size.x)
			for id: StringName in [&"score", &"marks"] as Array[StringName]:
				lines.append(Rect2(score.global_position + (places[id] as Rect2).position, (places[id] as Rect2).size))
		for line: Rect2 in lines:
			seen += 1 if line.end.y <= foot + 1.0 else 0
			_check(line.end.y <= foot + 1.0 or line.position.y >= foot - 1.0, "%s: no line is cut (%s, the pane ends at %.0f)" % [where, str(line), foot])
		_check(seen > 0, "%s: a line of the readouts is seen" % where)
	_check_no_errors(where)
	await _free_any_board(board)


## WORDS UNDER THE ICONS (E5) on a level with every control (35), upright at
## font scale 1.0 on a touch phone: from 390 points on each round button has
## its word in all seven languages (the row's gap gives way before a word
## does); beside Notes it still has it in English.
func _row_words() -> void:
	KeyHints.touch_override = 1
	KeyHints.shared().reset()
	for window: Vector2 in [Vector2(390.0, 664.0), Vector2(402.0, 679.0), Vector2(412.0, 795.0)] as Array[Vector2]:
		for code: StringName in I18n.LANGUAGES:
			var where: String = "words under the icons %s %s" % [_size_name(window), code]
			_section(where)
			_settings.call("set_language", code)
			var board: Control = await _make_any_board(35, window)
			var hud: Control = _any_hud(board)
			for notes: bool in [false, true] as Array[bool]:
				if notes and code != I18n.ENGLISH:
					continue
				if notes:
					hud.call("set_mistakes_available", true, true)
					await _frames(3)
				var bare: PackedStringArray = PackedStringArray()
				for key: String in ["menu_button", "settings_button", "hint_button", "tutorial_button", "restart_button", "mistakes_button"]:
					var button: Button = hud.get(key) as Button
					if button.is_visible_in_tree() and HudIcons.word_of(button).is_empty():
						bare.append(button.name)
				_check(bare.is_empty(), "%s%s: every round button has its word (without: %s)" % [where, " with Notes" if notes else "", ", ".join(bare)])
				_check_icon_buttons(board, where, _reach(board))
			_check_no_errors(where)
			await _free_any_board(board)
	_settings.call("set_language", I18n.ENGLISH)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


## Level `n` on `frame` at font scale `scale` (upright when the frame is):
## wave 1 leaves its waiting Observer unfed (WAITING_UNFED) and the stored
## solution plays on, or (`starved`) wave 1 is fired with nothing placed.
## After each replay the marks show on the HUD readout and the cell, the
## readout never widens, and the size's layout rules hold.
func _test_waiting(n: int, frame: Vector2, scale: float, starved: bool) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var portrait: bool = UiStyle.is_portrait(frame, false)
	var where: String = "level %d waiting %s font %.1f%s" % [n, at, scale, " starved" if starved else ""]
	_section(where)
	_settings.call("set_font_scale", scale)
	var board: Control = null
	if portrait:
		board = await _make_portrait_board(n, frame)
	else:
		board = await _make_board(n, frame)
	var session: GameSession = board.get("session") as GameSession
	var level: LevelData = board.get("level") as LevelData
	var hud: Control = _any_hud(board)
	var index: int = -1
	if level != null:
		for collector: LevelData.CollectorDef in level.collectors:
			if collector.waiting:
				index = collector.index
	_check(session != null and hud != null and index >= 0, "%s: the level has a waiting Observer (%d)" % [where, index])
	if session == null or hud == null or index < 0:
		await _free_waiting_board(board, portrait)
		return
	var readout: Control = hud.get("observers_readout") as Control
	var rows: Vector2 = readout.call("strip_size", 100000.0)
	var cells: Dictionary = board.get("_cells")
	var cell: Control = cells.get(level.collectors[index].pos) as Control
	var most: int = 0
	var wave: int = 0
	while not session.is_finished and wave < 10:
		wave += 1
		if not starved and WAITING_LINE.has(n):
			var line: Array = WAITING_LINE[n]
			for op: RefCounted in session.operators_placed():
				session.remove_operator(op.get("pos"))
			session.apply_actions(line[mini(wave - 1, line.size() - 1)])
			board.call("refresh_from_session")
		elif not starved:
			board.call("play_solution_step")
			if wave == 1:
				session.apply_actions(WAITING_UNFED[n])
				board.call("refresh_from_session")
		await _frames(1)
		board.call("start_pulse")
		await _frames(2)
		board.call("skip_replay")
		await _frames(3)
		var label: String = "%s wave %d" % [where, wave]
		var marks: int = session.zone_waiting(index)
		most = maxi(most, marks)
		if wave == 1 and not starved:
			_check(marks == 1, "%s: the unfed Observer holds one mark (%d)" % [label, marks])
		elif wave == 1:
			_check(marks == 0, "%s: a wave that ends the level gives no mark (%d)" % [label, marks])
		_check(int(hud.call("zone_waiting_marks", index)) == marks, "%s: the HUD readout holds %d mark(s)" % [label, marks])
		_check(cell != null and int(cell.call("waiting_marks")) == marks and int(cell.get("need")) == session.zone_need(index),
			"%s: the cell shows %d mark(s) and need %d" % [label, marks, session.zone_need(index)])
		var now: Vector2 = readout.call("strip_size", 100000.0)
		_check(now.is_equal_approx(rows), "%s: the Observers readout keeps its size (%s, at the start %s)" % [label, str(now), str(rows)])
		_check_clean(board, label, n, frame)
		if starved:
			_check(session.is_finished and session.score == 0, "%s: nothing placed ends the level with the score floored at 0 (%d)" % [label, session.score])
			var gain: Label = hud.find_child("GainLabel", true, false) as Label
			var danger: Color = UiStyle.color(&"status.danger")
			_check(gain != null and not gain.get_theme_color(&"font_color").is_equal_approx(danger),
				"%s: the gain '%s' is not drawn in the danger colour" % [label, gain.text if gain != null else ""])
			var status: Label = _part(hud, "Status") as Label
			_check(status.theme_type_variation != UiStyle.LABEL_STATUS_ERROR, "%s: the status line '%s' is no error" % [label, status.text])
	if n == 57 and not starved:
		_check(most == GameTypes.WAITING_CAP, "%s: the marks reach the cap (%d)" % [where, most])
	_check_no_errors(where)
	await _free_waiting_board(board, portrait)


## COUNT LINE: level `n` at `frame` (upright when taller than wide). The
## count line holds the wave readout, the Observers readout, the par chip
## where shown, then the stars and score last, in that order; the readout takes the focus and speaks spoken_for() of the
## zones; upright the wait chip carries the marks once the cell is under
## WAIT_CHIP_BELOW; a wave's end shows a "+" gain for GAIN_SECONDS (driven
## with step()) that never moves the score, and under reduced motion
## nothing moves at all.
func _test_count_line(n: int, frame: Vector2) -> void:
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	var portrait: bool = UiStyle.is_portrait(frame, false)
	var where: String = "count line: level %d at %s" % [n, at]
	_section(where)
	var board: Control = null
	if portrait:
		board = await _make_portrait_board(n, frame)
	else:
		board = await _make_board(n, frame)
	var session: GameSession = board.get("session") as GameSession
	var hud: Hud = _any_hud(board) as Hud
	_check(session != null and hud != null, "%s: board, session and HUD exist" % where)
	if session == null or hud == null:
		await _free_waiting_board(board, portrait)
		return
	var readout: ObserversReadout = hud.observers_readout
	var score: ScoreDisplay = hud.score_display
	# The order of the count line.
	var line: Control = hud.get("_count_line") as Control
	var order: Array[Control] = []
	for child: Node in line.get_children():
		if child is Control and (child as Control).visible:
			order.append(child as Control)
	# THE PIECE COUNT stands where the line stays shortest, after the wave.
	var want: Array[Control] = [hud.wave_indicator, readout, score]
	var rest: Array[Control] = order.filter(func(c: Control) -> bool: return c != hud.par_chip)
	_check(rest == want and order.front() == hud.wave_indicator and order.has(hud.par_chip) == hud.par_chip.visible,
		"%s: the count line reads wave, Observers, stars and score, the piece count after the wave (%s)" % [where, ", ".join(order.map(func(c: Control) -> String: return String(c.name)))])
	var level: LevelData = board.get("level") as LevelData
	_check(score.star_marks() == PackedStringArray([I18n.group_digits(level.star_2), I18n.group_digits(level.star_3)]),
		"%s: the star marks stand with the score (%s)" % [where, ", ".join(score.star_marks())])
	# The readout: focusable, and it speaks every Observer.
	var zones: Array[Dictionary] = hud.get("_zones")
	_check(readout.visible and readout.focus_mode == Control.FOCUS_ALL, "%s: the Observers readout is shown and takes the focus" % where)
	_check(readout.accessibility_description == ObserversReadout.spoken_for(zones),
		"%s: its description is spoken_for() of the zones (%s)" % [where, readout.accessibility_description])
	_check(readout.shown_text() == ObserversReadout.text_for(ObserversReadout.satisfied(zones), zones.size(), readout.worded()),
		"%s: it shows %s" % [where, readout.shown_text()])
	readout.grab_focus()
	await _frames(1)
	_check(readout.has_focus(), "%s: the readout holds the focus" % where)
	# One wave with the waiting Observer left unfed, then the gain.
	board.call("play_solution_step")
	session.apply_actions(WAITING_UNFED[n])
	board.call("refresh_from_session")
	await _frames(1)
	var score_at: Vector2 = score.get_node("ScoreLabel").global_position if score.has_node("ScoreLabel") else Vector2.ZERO
	var gain_label: Label = score.find_child("GainLabel", true, false) as Label
	var gain_at: Vector2 = gain_label.global_position
	board.call("start_pulse")
	await _frames(2)
	board.call("skip_replay")
	score.set_process(false)
	await _frames(3)
	zones = hud.get("_zones")
	var cell: float = float(hud.layout_plan().get(&"cell", 0.0))
	_check(readout.chip_form() == ObserversReadout.chip_form_for(zones, cell), "%s: the chip form follows the cell (%.0f px)" % [where, cell])
	if portrait:
		_check(cell < ObserversReadout.WAIT_CHIP_BELOW and readout.chip_form(), "%s: upright the cell is under %.0f px and the wait chip shows (%.0f)" % [where, ObserversReadout.WAIT_CHIP_BELOW, cell])
		_check(readout.shown_text().contains("waits"), "%s: the chip names the waiting Observer (%s)" % [where, readout.shown_text()])
	_check(readout.accessibility_description == ObserversReadout.spoken_for(zones) and readout.accessibility_description.contains("has waited"),
		"%s: after the unfed wave it still speaks every Observer and the wait (%s)" % [where, readout.accessibility_description])
	_check(score.gain_text().begins_with("+"), "%s: the wave's end shows a gain (%s)" % [where, score.gain_text()])
	_check(gain_label.text == score.gain_text() and is_equal_approx(gain_label.modulate.a, 1.0), "%s: the gain is drawn whole" % where)
	await _frames(1)
	_check(gain_label.global_position.is_equal_approx(gain_at), "%s: the gain has its slot from the start (%s, %s)" % [where, str(gain_label.global_position), str(gain_at)])
	if score.has_node("ScoreLabel"):
		_check(score.get_node("ScoreLabel").global_position.is_equal_approx(score_at), "%s: the score does not move for the gain" % where)
	score.step(1.0)
	_check(not score.gain_text().is_empty(), "%s: after 1.0 s the gain still shows" % where)
	score.step(ScoreDisplay.GAIN_SECONDS - 1.0 + 0.05)
	_check(score.gain_text().is_empty() and gain_label.text.is_empty(), "%s: after %.1f s the gain is gone" % [where, ScoreDisplay.GAIN_SECONDS])
	# Under reduced motion: the gain does not fade and the score jumps.
	_settings.call("set_reduced_motion", true)
	score.set_gain(4175)
	_check(score.gain_text() == "+4,175", "%s: digits are grouped (%s)" % [where, score.gain_text()])
	score.step(ScoreDisplay.GAIN_SECONDS - 0.1)
	_check(is_equal_approx(score.gain_alpha(), 1.0) and is_equal_approx(gain_label.modulate.a, 1.0), "%s: reduced motion: no fade (%.2f)" % [where, score.gain_alpha()])
	score.step(0.2)
	_check(score.gain_text().is_empty(), "%s: reduced motion: the gain just goes" % where)
	var before: int = score.get_score()
	score.set_score(before + 500, true)
	var shown: String = (score.get_node("ScoreLabel") as Label).text
	_check(shown.contains(I18n.group_digits(before + 500)) and not score.is_processing(), "%s: reduced motion: the score does not count up (%s)" % [where, shown])
	_settings.call("set_reduced_motion", false)
	_check_no_errors(where)
	await _free_waiting_board(board, portrait)


func _free_waiting_board(board: Control, portrait: bool) -> void:
	if portrait:
		await _free_portrait_board(board)
	else:
		await _free_board(board)
	_settings.call("set_font_scale", 1.0)


## Level `n` at `frame` (upright when taller than wide): every id of
## HudReveal.shown_controls() is visible, every other id of CONTROL_IDS is
## not, and the essential controls the level shows are on screen.
func _test_reveal(n: int, frame: Vector2) -> void:
	var upright: bool = frame.y > frame.x
	var at: String = "%dx%d" % [roundi(frame.x), roundi(frame.y)]
	_section("reveal: level %d at %s" % [n, at])
	if upright:
		UiStyle.set_form(UiStyle.FORM_UPRIGHT)
	var board: Control = await _make_board(n, frame)
	var hud: Control = _any_hud(board)
	var level: LevelData = board.get("level") as LevelData
	var shown: Array[StringName] = HudReveal.shown_controls(level, false, false, _won_before(level))
	var wrong: PackedStringArray = PackedStringArray()
	for id: StringName in HudReveal.CONTROL_IDS:
		if id == &"PulseTimer":
			# The countdown is drawn on Pulse now (PulseFace, spec 15.34 / 15.36
			# draft, Part D), not a node of its own.
			var face: Object = hud.get("pulse_face") as Object
			if face == null or bool(face.get("revealed")) != shown.has(id):
				wrong.append("%s %s" % [id, "missing" if face == null else ("hidden" if shown.has(id) else "shown")])
			continue
		if KEY_WORDS.has(id):
			if _key_word_written(hud, id) != shown.has(id):
				wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
			continue
		var node: Control = hud.find_child(String(id), true, false) as Control
		if node == null:
			wrong.append("%s missing" % id)
		elif node.is_visible_in_tree() != shown.has(id):
			wrong.append("%s %s" % [id, "hidden" if shown.has(id) else "shown"])
	_check(wrong.is_empty(), "reveal level %d %s: visible exactly %s %s" % [n, at, str(shown), str(wrong)])
	var label: String = "reveal level %d %s" % [n, at]
	_check_clean(board, label, n, frame)
	_check_no_errors("in the reveal pass, level %d at %s" % [n, at])
	if upright:
		await _free_portrait_board(board)
	else:
		await _free_board(board)


## TAB ORDER: every Tab walk (_test_tab_walk()), English then Hebrew.
func _tab_walks() -> void:
	for code: StringName in [I18n.ENGLISH, &"he"]:
		_settings.call("set_language", code)
		for frame: Vector2 in [Vector2(1280.0, 720.0), Vector2(390.0, 664.0), SIDEWAYS_TAB_FRAME]:
			for n: int in TAB_WALK_LEVELS:
				await _test_tab_walk(n, frame, false)
			await _test_tab_walk(29, frame, true)
	_settings.call("set_language", I18n.ENGLISH)


## TAB ORDER (Review Focus 2): on level `n` at `frame` (with the Notes
## toggle when `notes`), Tab from Levels visits exactly the expected stops
## (_expected_tab_walk(), built from the HUD's fields, not from its chain)
## and comes back to Levels; Shift+Tab walks them backwards. Every focused
## control is on screen, and each readout on the walk has an accessible
## description. A level with no countdown (NO PULSE, level 1): the walk
## must not reach the hidden Pulse, no stop's focus_next or focus_previous
## may name it, and the board's first stop after the grid is a shown control.
func _test_tab_walk(n: int, frame: Vector2, notes: bool) -> void:
	var upright: bool = frame.y > frame.x
	var sideways: bool = frame == SIDEWAYS_TAB_FRAME
	var at: String = "%dx%d %s%s%s" % [roundi(frame.x), roundi(frame.y), I18n.language(), " sideways touch" if sideways else "", " notes" if notes else ""]
	_section("Tab walk on level %d at %s" % [n, at])
	var board: Control = null
	if upright:
		board = await _make_portrait_board(n, frame)
	elif sideways:
		KeyHints.touch_override = 1
		(KeyHints.shared() as KeyHints).reset()
		UiStyle.set_form(UiStyle.FORM_SIDEWAYS)
		board = await _make_board(n, frame)
	else:
		board = await _make_board(n, frame)
	var hud: Control = _any_hud(board)
	var loaded: LevelData = board.get("level") as LevelData
	var no_pulse: bool = loaded != null and not loaded.has_auto_pulse()
	if notes:
		hud.call("set_mistakes_available", true, true)
	await _frames(3)
	var expected: Array[Control] = _expected_tab_walk(board)
	if no_pulse:
		var pulse: Control = hud.get("pulse_button") as Control
		var pointing: PackedStringArray = PackedStringArray()
		for control: Control in expected:
			for path: NodePath in [control.focus_next, control.focus_previous]:
				if not path.is_empty() and control.get_node_or_null(path) == pulse:
					pointing.append(str(control.name))
		var first: Control = hud.call("first_focus") as Control
		_check(not expected.has(pulse) and pointing.is_empty() and first != null and first != pulse and first.is_visible_in_tree(),
			"Tab walk level %d %s: no stop leads to the hidden Pulse (pointing: %s; first after the board: %s)" % [n, at, str(pointing), str(first.name) if first != null else "<none>"])
	var names: PackedStringArray = PackedStringArray()
	for control: Control in expected:
		names.append(str(control.name))
	(hud.get("menu_button") as Control).grab_focus()
	await _frames(1)
	# The screen is the frame's own rect: under right to left the harness's
	# top-level frame is mirrored (it lands at x 1280), the HUD inside it is not.
	var screen: Rect2 = (board.get_parent() as Control).get_global_rect().grow(0.5)
	for shift: bool in [false, true]:
		var walked: PackedStringArray = PackedStringArray()
		var wrong: PackedStringArray = PackedStringArray()
		var count: int = expected.size()
		for i: int in count:
			_tab(shift)
			await _frames(1)
			var owner: Control = root.gui_get_focus_owner()
			var want: Control = expected[count - 1 - i] if shift else expected[(i + 1) % count]
			walked.append(str(owner.name) if owner != null else "<none>")
			if owner != want:
				wrong.append("%d: %s, not %s" % [i + 1, walked[walked.size() - 1], str(want.name)])
			elif not owner.is_visible_in_tree():
				wrong.append("%d: %s hidden" % [i + 1, str(owner.name)])
			elif sideways and not screen.encloses(owner.get_global_rect()):
				wrong.append("%d: %s off screen at %s" % [i + 1, str(owner.name), str(owner.get_global_rect())])
		_check(wrong.is_empty(), "Tab walk level %d %s%s: exactly %s and back to Levels (walked %s; %s)"
			% [n, at, " (Shift)" if shift else "", ", ".join(names), ", ".join(walked), str(wrong)])
	var silent: PackedStringArray = PackedStringArray()
	for id: String in ["wave_indicator", "score_display", "observers_readout", "combo_goals", "entropy_gauge"]:
		var readout: Control = hud.get(id) as Control
		if expected.has(readout) and readout.accessibility_description.strip_edges().is_empty():
			silent.append(id)
	_check(silent.is_empty(), "Tab walk level %d %s: every readout on the walk has a description (missing %s)" % [n, at, str(silent)])
	_check_no_errors("in the Tab walk, level %d at %s" % [n, at])
	if sideways:
		await _free_board(board)
		UiStyle.set_form(UiStyle.FORM_LANDSCAPE)
		KeyHints.touch_override = -1
		(KeyHints.shared() as KeyHints).reset()
	elif upright:
		await _free_portrait_board(board)
	else:
		await _free_board(board)


## TAB ORDER: the stops of the board screen as they are seen, what is read
## first: Levels, the needed combos where they are drawn over the count line,
## the count line's parts in the order they are drawn (top line first, then
## in reading order), the needed combos under it, the gauge, the board's
## cursor cell, then what is pressed: the tiles and the round buttons by
## their lines from the top (on one line the tiles lead; the buttons in their
## drawn order), Pulse, the flag, Settings; the shown ones only.
func _expected_tab_walk(board: Control) -> Array[Control]:
	var hud: Control = _any_hud(board)
	var list: Array[Control] = [hud.get("menu_button") as Control]
	var count_line: Array[Control] = []
	for id: String in ["wave_indicator", "score_display", "observers_readout", "par_chip"]:
		var part: Control = hud.get(id) as Control
		if part != null and part.is_visible_in_tree():
			count_line.append(part)
	# Drawn order: by line (top first), then by reading direction.
	var flow: Control = (hud.get("wave_indicator") as Control).get_parent() as Control
	var rtl: bool = flow != null and flow.is_layout_rtl()
	count_line.sort_custom(func(a: Control, b: Control) -> bool:
		var ra: Rect2 = a.get_global_rect()
		var rb: Rect2 = b.get_global_rect()
		if absf(ra.position.y - rb.position.y) > 0.5 * minf(ra.size.y, rb.size.y):
			return ra.position.y < rb.position.y
		return ra.position.x > rb.position.x if rtl else ra.position.x < rb.position.x)
	var combos: Control = hud.get("combo_goals") as Control
	if combos.is_visible_in_tree() and combos.get_global_rect().position.y < flow.get_global_rect().position.y:
		list.append(combos)
		list.append_array(count_line)
	else:
		list.append_array(count_line)
		list.append(combos)
	list.append(hud.get("entropy_gauge") as Control)
	var cells: Dictionary = board.get("_cells") as Dictionary
	list.append(cells.get(board.get("_cursor")) as Control)
	var tray: Control = hud.get("operator_tray") as Control
	var tiles: Array[Control] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		tiles.append(tray.call("button_for", op_type) as Control)
	# The round buttons in the order the row draws them.
	var rewind: Control = hud.get("rewind_control") as Control
	var row: Control = hud.get("_button_row") as Control
	var buttons: Array[Control] = []
	for child: Node in row.get_children():
		if child == rewind:
			buttons.append(rewind.get("rewind_button") as Control)
			buttons.append(rewind.get("first_button") as Control)
		else:
			buttons.append(child as Control)
	var under: bool = tray.get_global_rect().position.y >= row.get_global_rect().end.y - 0.5
	if under:
		list.append_array(buttons)
	list.append_array(tiles)
	if not under:
		list.append_array(buttons)
	list.append(hud.get("pulse_button") as Control)
	list.append((hud.get("language_picker") as Control).call("opener") as Control)
	list.append(hud.get("settings_button") as Control)
	var shown: Array[Control] = []
	for control: Control in list:
		if control != null and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
			shown.append(control)
	return shown


func _tab(shift: bool) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event, true)


## THE HEADER'S ROWS: levels with one to four readouts, on the phones and in
## a desktop window.
func _header_rows() -> void:
	for touch: bool in [true, false] as Array[bool]:
		KeyHints.touch_override = 1 if touch else -1
		KeyHints.shared().reset()
		var windows: Array[Vector2] = [Vector2(1280.0, 720.0)]
		if touch:
			windows = [Vector2(390.0, 664.0), Vector2(360.0, 560.0), Vector2(320.0, 460.0)]
		for code: StringName in [I18n.ENGLISH, &"ru", &"he"] as Array[StringName]:
			_settings.call("set_language", code)
			for scale: float in [1.0, 1.5, 2.0] as Array[float]:
				_settings.call("set_font_scale", scale)
				for window: Vector2 in windows:
					for n: int in [11, 12, 13, 14, 15, 29, 35, 57, 64] as Array[int]:
						await _test_header_rows(n, window, "header rows: level %d at %s font %.1f %s" % [n, _size_name(window), scale, code])
	_settings.call("set_font_scale", 1.0)
	_settings.call("set_language", I18n.ENGLISH)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


func _test_header_rows(n: int, window: Vector2, where: String) -> void:
	var board: Control = await _make_any_board(n, window)
	var hud: Hud = _any_hud(board) as Hud
	var wave: WaveIndicator = hud.wave_indicator
	var line: Control = hud.get("_count_line") as Control
	var middle: float = RowBaseline.middle(wave.text_baseline(), UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM), int(wave._layout(wave.size.x)[&"px"]))
	_check(wave.centred == (hud.arrangement() == BoardLayout.STACKED), "%s: the wave readout knows whether its header is centred" % where)
	if wave.narrow_form(wave.size.x) != &"under":
		for pip: Rect2 in wave._layout(wave.size.x)[&"pips"] as Array:
			_check(absf(pip.get_center().y - middle) <= 0.75, "%s: the wave's pip %.1f stands on the middle of its text %.1f" % [where, pip.get_center().y, middle])
			break
	if hud.arrangement() == BoardLayout.STACKED:
		var axis: float = hud.global_position.x + (hud.get("_plan_for") as Vector2).x * 0.5
		var rows: Dictionary = {}
		for part: Control in [wave, hud.observers_readout, hud.par_chip, hud.score_display] as Array[Control]:
			if part.is_visible_in_tree():
				var key: int = roundi(part.position.y)
				if not rows.has(key):
					rows[key] = [] as Array[Control]
				(rows[key] as Array[Control]).append(part)
		for key: int in rows:
			var row: Array[Control] = rows[key]
			var box: Rect2 = row[0].get_global_rect()
			var seen: Rect2 = _seen_of(row[0])
			for part: Control in row:
				box = box.merge(part.get_global_rect())
				seen = seen.merge(_seen_of(part))
			# The room kept at the row's end reaches the edge: it stays there.
			var edge: float = 12.0
			var full: bool = box.position.x - hud.global_position.x <= edge if line.is_layout_rtl() else (hud.get("_plan_for") as Vector2).x - (box.end.x - hud.global_position.x) <= edge
			_check(full or absf(seen.get_center().x - axis) <= 3.0, "%s: the row of %s is centred by what is seen of it (%.0f, the axis %.0f)" % [where, row[0].name, seen.get_center().x, axis])
			if row.size() == 1 and row[0] == wave:
				_check(absf(seen.get_center().x - axis) <= 3.0, "%s: the wave line stands in the middle (%.0f, the axis %.0f)" % [where, seen.get_center().x, axis])
	var stood: Dictionary = _count_line_rects(line)
	wave.set_waves(0, wave.total, true)
	await _frames(2)
	_check(_count_line_rects(line) == stood, "%s: the replay moves nothing in the line" % where)
	await _free_any_board(board)


## What is seen of a part of the count line: the wave's own drawing; the
## score without the room it keeps for a longer one; else the part.
func _seen_of(part: Control) -> Rect2:
	var box: Rect2 = part.get_global_rect()
	if part is WaveIndicator:
		var drawn: Rect2 = (part as WaveIndicator).drawn_rect()
		return Rect2(box.position + drawn.position, drawn.size)
	if part is ScoreDisplay:
		var room: float = (part as ScoreDisplay).trailing_room(box.size.x)
		return Rect2(box.position + Vector2(room if part.is_layout_rtl() else 0.0, 0.0), box.size - Vector2(room, 0.0))
	return box


## THE TILES' INSIDE: levels with one, two, three and four tiles.
func _tiles_inside() -> void:
	var levels: Dictionary[int, int] = {}
	for n: int in [1, 32, 47, 64] as Array[int]:
		levels[n] = 0
	for touch: bool in [false, true] as Array[bool]:
		KeyHints.touch_override = 1 if touch else 0
		KeyHints.shared().reset()
		for scale: float in [1.0, 1.5, 2.0] as Array[float]:
			_settings.call("set_font_scale", scale)
			for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(960.0, 540.0), Vector2(390.0, 664.0)] as Array[Vector2]:
				for n: int in levels:
					levels[n] = await _test_tiles(n, window, touch, "tiles: level %d at %s font %.1f%s" % [n, _size_name(window), scale, " touch" if touch else ""])
	var counts: Array = levels.values()
	counts.sort()
	_check(counts == [1, 2, 3, 4], "tiles: the levels show 1, 2, 3 and 4 tiles (%s)" % str(levels))
	_settings.call("set_font_scale", 1.0)
	KeyHints.touch_override = -1
	KeyHints.shared().reset()


func _test_tiles(n: int, window: Vector2, touch: bool, where: String) -> int:
	var board: Control = await _make_any_board(n, window)
	var tray: OperatorTray = _any_hud(board).get("operator_tray") as OperatorTray
	var key_px: int = ThemePalette.font_size(10)
	for type: int in tray.shown_types():
		var button: Button = tray.button_for(type)
		var parts: Dictionary = OperatorTray.face(button.size, "x%d" % tray.stock_shown(type), ThemePalette.font_size(OperatorTray.COUNT_PX), OperatorTray.drawn_key(type), key_px, tray._style(button.size, key_px))
		var pill: Rect2 = OperatorView.pill_box(parts[&"tile"], Vector2i.ZERO)
		var cap: Rect2 = parts[&"cap"]
		var label: String = "%s: tile %s" % [where, button.size]
		_check((parts[&"tile"] as Rect2).size.x >= OperatorTray.SIGN_LEAST - 0.5, "%s: the piece keeps its size (%s)" % [label, pill])
		if cap.has_area():
			var clear: Rect2 = Rect2(Vector2.ZERO, button.size).grow(-4.99)
			_check(not touch and clear.encloses(cap) and clear.encloses(pill), "%s: the cap %s and the piece %s are clear of the outline" % [label, cap, pill])
			_check(cap.size.y < pill.size.y and not cap.intersects(pill) and not cap.intersects(parts[&"count"] as Rect2), "%s: the cap %s is smaller than the piece %s and off it" % [label, cap, pill])
		_check(not tray.was_drawn(type) or tray.last_drawn_key(type).is_empty() != cap.has_area(), "%s: last_drawn_key() '%s' tells whether a cap is there (%s)" % [label, tray.last_drawn_key(type), cap])
	var count: int = tray.shown_count()
	await _free_any_board(board)
	return count
