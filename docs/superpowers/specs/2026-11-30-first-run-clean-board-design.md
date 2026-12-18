# First run and the clean board — unified design

Date: 2026-11-30. Status: built (releases 1-4, merged in bf3ab16); the Part G watched sessions have not been run. On 2026-12-01 the owner answered all 13 open
items with "Take all": every recommendation in section 7 is now the owner's
decision, and the body below states the decided rules. It brings
together everything decided on 2026-11-30 (the clean board, the timer on every
level, the fresh start, levels 1-10, the relief copy, phones old to new) so it
can be planned and built as one programme. When built it becomes spec rulings
**15.34-15.39** of `2026-05-14-operator-matrix-design.md` (draft texts in the
appendix). Line numbers are from master at `ad40549` (build 0.32.0); where a
plan later corrects a line number, the plan is right.

Sources: the approved mock `.superpowers/mocks/2026-11-30/board-clean.html`;
the session transcript of 2026-11-30; the side-session notes
`first-win-plan.md` (with its claim check, which wins over the plan above it),
`onboarding-proposal.md` and `tandem-noir-early-levels-report.md`. Nothing
here was run through the verifier or measured on a device unless it says so.
A `~` marks a figure that is an estimate.

## 1. Intent and why

Players still feel the board is crowded. The owner looked at the board after
the simpler start shipped and said: "the side deack feeling over to much make
it claen as i asked in this gmae" (tandem-noir.vercel.app). The answer is a
board with no side panel: a small header above the board, one row of controls
under it, three corners, nothing boxed. The owner chose that ("A: no side
panel") and then asked for one change: the wave time is never unlimited; the
pulse can be pressed or fires by itself.

At the same time the first minute is still too long and too easy in the wrong
way. Today a web player meets the splash, a 65-word play data card, the title
and two pulses on level 1 before a win, and levels 1-4 all share one answer
("one Kin at the corner of the L"). The owner: "fisrt the lavel 1-5 is so
ezey and showing same pattren slotion so we need to rethink them". And:
"Fresh-start routing first".

The owner's last words set the frame for this document: keep the reading of
`board-clean.html`, make it fit old and new phones ("like s20 and iphone 13"),
and unify every spec of this conversation into one full implementation plan.

## 2. Goals, non-goals, anti-goals

### Goals

- A first-time player wins level 1 in under 60 s from the landing page's play
  button on a fast connection (loading excluded), and in under 90 s at the
  median. Presses before the win: 4 on the web (play button, Continue, cell,
  Pulse), 3 on desktop.
- The board screen reads like the mock: level, wave, score and stars in one
  header; the gauge as one thin line over the board; one help sentence; one
  control row; three corners. No rail, no strip, no panel, no box.
- Every level has a wave countdown carried by the Pulse button. Pulse can be
  pressed any time.
  *Amendment (2026-12-17, owner):* from level 14 on (the countdown step) only.
  Levels 1-13 (level 1, the first stretch 2-10 and the waves step 11-13) have
  no countdown and no Pulse button; there a tap on an Observer, Enter on it or
  P fires the pulse (main spec 15.36 as amended, 15.41).
- Levels 1-10: one new idea per level, a different solution shape each time,
  the obvious move wrong from level 2 on, tiny boards.
- Words of relief, not blame, wherever a try ends or a move is refused.
- The board screen fits and keeps 44 px targets and 12 px text on phones from
  about 2016 to now, upright and sideways, named examples the Galaxy S20 and
  the iPhone 13, measured in the browser's visible area. One named exception:
  the iPhone SE 1st gen held sideways in Safari (~568x270) is drawn at ~0.96
  (~42 px targets, ~11.6 px text; C.3).

### Non-goals

- No change to any rule of the simulation (`GameSession`, `CascadeResolver`,
  operators, scoring formula, entropy, waiting Observers).
- Levels 11-25 keep their boards and solutions in this programme. Only their
  timer data and level 21's text change. The 11-20 reshuffle of the
  onboarding proposal is a later programme, after a playtest.
- Level select, Settings and the result screen keep their layout (Synth
  Console until Dark Stage Phase 3 reaches them). They change only in words.
- No new play data field, no new count kind, no new server schema.
- No change to the splash's look or its one press, and no "Skip to levels"
  door on it (owner decided, item 10).
- No chapter cards between worlds in this programme (owner decided, item 11:
  deferred until levels 1-10 are playtested).

### Anti-goals (a failure even if it works)

- A keyboard, switch or screen-reader player loses a way to do or hear
  something that the removed panel gave them.
- A phone player meets a control under 44 CSS px or text under 12 CSS px on
  a phone the device table lists, outside a case this document names.
- Anything is sent before the player answers the play data question (spec
  15.21, 15.28). (The board's `ActionLog` always records in memory,
  `game_board.gd:5995-6030`, and `SaveManager.note_attempt()` counts at every
  sharing level; only sending is gated, and that stays so.)
- A first-time player loses level 1 to the clock before their first action.
- The board copies Tandem Noir's game (only its teaching principles are used).
- A tutorial wall, a dialog or a long cue comes back in the first minute.
- Tests are weakened to pass instead of moved to what still shows the rule.

## 3. Constraints

- **Consent (15.21, 15.28).** `share_play_data` stays `off` until the player
  answers on the title. Nothing is sent at `off` (spec line 942); the
  in-memory `ActionLog` and the save's attempt count are game state, not
  sent; the attempt number (`attempts_<n>`) counts every finish, also before
  the answer (owner decided, item 7). "Not now" on the card stores nothing
  but its own counter and leaves `share_play_data` at `off` (item 6). Only
  the title's cards and Settings, Progress store
  terms 2. A log never carries actions from before the yes (15.28). Desktop
  is never asked (`play_data_consent.gd:234-235`).
- **Accessibility.** Full keyboard play with rebindable keys (15.9); a screen
  reader hears every readout the eye sees; 44 px targets and 12 px text in
  CSS px (15.16, 15.25); high contrast; reduced motion (no smooth drains, no
  flashing); colour is never the only signal; WCAG 2.2.1: a time limit can be
  turned off or extended.
- **Languages (15.22).** Seven languages, English text is the key, every new
  or changed key lands in all six catalogs in the same commit; Hebrew right to
  left with the board, the tray and the stage pinned left to right. Proper
  names stay English (15.20, 15.27).
- **Web.** One thread; the engine is ~14 MB (`index.wasm.gz` 9.4 MB +
  `index.pck` 4.9 MB). No new shader loop without the owner's yes (look spec
  section 7). The godot-aria shell is never edited; page additions go in the
  Web preset's `html/head_include`.
- **Graphics.** Every new view part asks `LookLevel`; Light graphics and the
  `GraphicsGuard` fallback keep working; Dark Stage tokens only (one red on
  the board: the refused edge).
- **Repository.** Pure rules in `RefCounted` scripts, unit-tested; the board
  replays a computed turn; no `class_name`; `addons/` untouched.

## 4. Approaches considered

### First run

- **A. Splash Continue goes straight into level 1 on a save with no star
  (chosen by the owner, "Fresh-start routing first").** About 10 lines in
  `creator_splash.gd`. The title and its play data card come after the first
  win. Cost: the first win is never counted (see Part A).
- B. Keep the title, but put the play data card after the first win. Still
  one extra press (Play) and the title's reading before the first action.
- C. Add a "Skip to levels" door on the splash. Two buttons on a screen the
  owner chose as one press. Rejected by the owner (item 10, 2026-12-01):
  Levels on the board is the door.

### Board layout

- **A. No side panel (chosen: "A: no side panel").** Header above, one row
  below, corners; on short wide windows the header and row move to the sides
  ("wings"). New layout engine; the rail, strip and panel code goes.
- B. Half the panel: keep a slim rail with the tray and Pulse. Less rewrite,
  but the "side deck" feeling the owner named stays.
- C. Restyle the current rail lighter (no box, fewer lines). Cheapest, and the
  owner has already said the restyles do not reach the idea.

### Big grids on short windows (10x10 to 12x12)

- A. Always stacked; cells shrink (12x12 at 1280x720 ~36 px, at 960x540
  ~24 px). Simple; breaks 44 px badly.
- B. Always wings on big grids. Predictable; wastes the stacked form where it
  fits.
- **C. One rule picks the arrangement with the larger cell; ties and every
  case where stacked meets the level's floor go to stacked (my call; the
  mock asked "wings or 40 px cells", see Decisions).**

### Phones held sideways

- **A. A sideways-phone form laid out at the window's own size, using the
  wings arrangement, plus a gentle "Turn your phone upright for a bigger
  board" line when the cell falls under the level's floor (owner decided,
  item 4).**
- B. Only show the line and keep today's scaled 960x540 base (24-31 CSS px
  targets, 6-8 px text on every sideways phone). Cheap, and it fails the
  owner's "responsive" request.
- C. Lock the PWA to portrait. Fails players who cannot rotate a mounted
  phone, and browser tabs ignore the lock.

### The timer

- **A. A per-level `auto_pulse` key in every level file (chosen, my call).**
  Already parsed and tested (`level_data.gd:152-160`, range 10-300 s).
- B. A default table in code by level number, the file overriding it. One
  fewer edit per level, one more place to look.

### Levels 1-10

- **Wrong-first spine with grafts (from the judged onboarding proposal,
  score 37 of 50).** Most traced levels, least churn after level 10.
- Structure plan (29): rewrites all 25 levels and moves Echo, Prism and
  waiting Observers.
- Par-and-stars plan (29): wrong arithmetic on L2, never teaches Resonance.

## 5. Parts

### Part A — First-run routing

**What changes.**

- `src/menus/creator_splash.gd:344-349` `continue_to_title()` becomes
  `continue_on()`: when `Shell.saves()` exists, `total_stars() == 0`
  (`src/levels/save_manager.gd:186-190`) and `Shell.levels().has_level(1)`, it
  calls `Shell.go_to(Shell.SCREEN_GAME, {"level_number": 1})`; otherwise the
  title. It keeps the `_leaving` guard and releases the music hold. Continue,
  Confirm, Escape and Main's back (`:292-301`) all call it. The fallback
  `BACK_TARGETS` `&"splash": &"title"` (`main.gd:143`) stays.
- The splash header (`:22`), Main's header (`main.gd:32-39`) and CLAUDE.md
  "Creator splash" say where Continue leads.
- The board treats this start as a fresh start (spec 15.30) and keeps 15.30's
  rule unchanged (`src/systems/tutorial_policy.gd`): on the first visit level
  1's cue and the guide glow show and no tutorial opens; after
  `FAILS_TO_OPEN` (2) finished tries that were not won, the next fresh start
  (a routed launch counts) opens level 1's tutorial once.
- **"Not now" on the play data card** (owner decided, item 6). The choices
  card (`src/ui/play_data_consent.gd`) gains a fourth button, "Not now", the
  same size as the three it joins. Focus and Escape go to it (today Escape is
  Level counts only). It stores nothing but a counter
  (`SettingsManager.play_data_not_now`, section `play_data`):
  `share_play_data` stays `off`, `play_data_asked` stays false, nothing is
  sent, and the title menu is enabled again. The card is asked again on the
  next launch (never twice in one launch), at most twice: after the third
  "Not now" the title no longer asks, and the question lives only in
  Settings, Progress. Any other answer ends the question as today.

**Rules.**

- "Fresh" means no star on any level. A player who loses level 1 and closes
  the tab is routed back into level 1 on every launch, by design.
- The title, its play data card and its language bar are first seen after
  level 1 (Next level -> level 2 keeps going; the title comes with Levels ->
  Back, or on the next launch, which opens the title because a star exists).
  A whole first session may pass without the card. That is safe: nothing is
  sent at `off`. The routed start never shows the card, so it never blocks
  the board.
- Under this route the first win is never counted: nothing is held on the
  device for later sending (claim check: holding it breaks 15.21/15.28).
  Level 1 is measured by watching players (Part G). The owner accepted this
  (item 7, "Take all", 2026-12-01).
- The attempt number (`attempts_<n>`, `SaveManager.note_attempt()`) is game
  state: it counts every finished try, also those before the answer, and
  15.21 says so (item 7). Only what is sent waits for the answer.
- The language of the first board is the browser's (`settings_manager.gd:450-458`
  reads `navigator.language` on every load). The HUD flag stays in the
  board's top-right corner. The title's language bar is first shown on the
  first title, after level 1 (owner decided, item 9: the browser language and
  the board's flag cover level 1).
- Browser Back on level 1 goes to level select (`main.gd:146`), as today. To
  be checked on the web build.

**Tests.** `tests/ui/test_splash_smoke.gd:482-512` expect `&"game"` level 1
on its scratch (fresh) save; a new pass seeds one star and expects the title.
`test_full_game` adds Main itself and starts on the title (`main.gd:221-224`):
no change. Check `test_shell_smoke` and `test_rotation_smoke` for a
splash-to-title assumption. "Not now": `test_settings_play_data` (three
"Not now" answers on three launches, then no ask; `share_play_data` stays
`off`; a second title in the same launch does not ask) and the consent pass
of `test_menus_smoke` (four equal buttons, focus and Escape on "Not now").

**Spec.** 15.37 (appendix); amendments to 15.21 (the first title may come
after level 1; "Not now"; the attempt number is game state) and 15.22 (the
language bar's first show moves, spec line 958).

### Part B — The clean board

*Amendment (2026-12-17, owner): the control row without Pulse.* On a level
with no countdown (levels 1-13 since the first world, main spec 15.41) there
is no Pulse button: the control row is the tray, Hint, Tutorial and Restart
(Rewind from level 29), measured at the whole inner width (`BoardLayout`, NO
PULSE), and upright and in the wings the other parts take Pulse's room. The
Observer is the on-screen pulse control there, and the key line keeps "P
pulse". Everything below holds for the levels with Pulse (14 on). Main spec
15.34 and 15.35 as amended 2026-12-17.

The mock is the target. Where the mock and the text proposal shown before it
differ, the mock wins, because it is what the owner looked at: the flag stays
top right; Rewind keeps its word and pips beside a small round To wave 1;
three stars with written targets sit in the header; the key line is a static
faint line at the bottom.

Where the mock breaks a project rule, the rule wins, and the builder fixes the
mock's value:

| Mock value | Rule | Build value |
|---|---|---|
| Context buttons 40 px (`.ctx .rb`) | 44 px targets | 44 px |
| Count line and key line mono 11 px | 12 px text | 12 px (`UiStyle.text_px`) |
| Key line "Space pulse" | Keys come from `KeyBindings`; Pulse is P (`key_bindings.gd:149`), Space is a fixed confirm key | Built from `KeyBindings.label()` |
| Star targets "1.5k / 2k" | No short-number form exists in `I18n` | Full numbers via `I18n.group_digits()` ("1,500 / 2,000") |
| Red chaos fill on the gauge | One red on the board (the refused edge); gauge colours are not in this programme (game-look design lines 446-479 plan `gauge.order` / `gauge.chaos` next) | Today's gauge colours, unchanged; the thin line takes the planned tokens when that work lands |
| Level 25 named "Equilibrium" | Its name is "Hold Equilibrium" | Read from the level |

#### B.1 The parts, landscape stacked (mock frame 1, 1280x720)

Top to bottom, nothing boxed, on the board's own ground (`EntropyBackdrop`,
`FilmLayer` unchanged):

1. **Corners.** Top left: Levels (44 px round glass icon, `HudIcons` id
   `levels`, name and tooltip "Levels"; it is today's `MenuButton`,
   `hud.gd:1592`, which already goes to level select, `game_board.gd:3673`).
   Top right: the language flag (`LanguagePicker`, `hud.gd:1459`, 44 px glass
   pill) then Settings (`hud.gd:1596`). 16 px from the edges (10 px upright).
2. **Level line**, top centre: number in `stage.muted`, name in `stage.ink`,
   mono 12 px caps (`LevelLabel`, `hud.gd:1436`, today a large header).
3. **Count line** under it: "WAVE 1 OF 4" + pips (`WaveIndicator`,
   `hud.gd:1478`) · score (`ScoreDisplay`, `hud.gd:1463`) · three star marks
   with their targets written under them · the Observers readout (B.3) · the
   par chip from level 2 (Part E). Mono 12 px.
4. **Help sentence** (`Status`, `hud.gd:1502`, `set_status()` `:933`): 14 px
   Space Grotesk, at most 2 lines, centred. It carries the start cue (15.30),
   refusals, "Watch the pulse." during a replay and the touch help line.
5. **Gauge**: one thin line the board's width, 18 px tall, directly over the
   board (B.3).
6. **Board**, centred in the whole width (no `Hud.reserved_width_for()`).
   Its free margin is today's per form: 16 px in landscape (6 px,
   `UiStyle.COMPACT_BOARD_MARGIN`, in the compact layout, `ui_style.gd:476-478`),
   and `GameBoard.LOST_MARK_REACH` 0.45 cell on every side in tall landscape
   and upright. (My call: a 0.45-cell margin everywhere would drop level 25
   below 44 px at 960x540, which today keeps 44.)
7. **Control row**, 16 px under the board's free margin: tray tiles (56 px
   glass pills) · a 1 px separator · Rewind (word + pips) and To wave 1
   (44 px round) · Hint, Tutorial, Restart (44 px round) · Notes (only after
   "Retry with notes on the board", B.3) · Pulse at the trailing end (56 px
   filled pill with the countdown, Part D).
8. **Key line** at the bottom edge, mono 12 px, `stage.muted`, built from
   `KeyBindings` and `HudReveal` for the shown controls ("1-4 pick · R turn ·
   X remove · B rewind · H hint · T tutorial · P pulse"). Hidden on touch
   (15.23). It is the first part to give way.

Rotate and Remove leave the row: see B.3.

#### B.2 Arrangements, forms and the layout rule

One pure script decides every size: `src/ui/board_layout.gd` (`BoardLayout`,
`RefCounted`, unit test `tests/unit/test_board_layout.gd`). Input: the view
size in points, the form (Part C), the grid size, the level number, the font
scale, and the measured natural sizes of the header, help, row and key line.
Output: the arrangement, the cell size, and a rect for every part. The HUD and
the board only read it. It replaces `Hud.strip_plan()`, `strip_cut()`,
`_fit_tall_rail()`, the TALL RAIL / TABLET PANEL / CUE LINES rules and
`board_cell_for()`'s area input.

Two arrangements:

- **Stacked**: header and gauge above the board, control row and key line
  below (mock frames 1 and 2).
- **Wings**: the board uses the full height in the middle; left wing (top to
  bottom) Levels, level line, count line, combo goals, gauge (no words), help
  sentence, tray tiles (2 per line); right wing flag + Settings, Hint /
  Tutorial / Restart, Rewind + To wave 1, Pulse at the bottom (mock frame 3).
  Wings are ~186 px wide at 960 (mock, not measured) and are unboxed.
- **Wings give-way** (My call; shortest sideways phones, e.g. 752x290 and
  568x270): help sentence to one line (cut with "...", whole in its tooltip
  and spoken text) → tray tiles 56 -> 44 px → combo goals to their icons
  (names in the accessible text) → gaps 12 -> 8 px → only then the wing
  scrolls inside itself (never the board, never the page). The tray stays in
  the left wing. Each use past the first step is a `LAYOUT_FALLBACKS` entry.
  *Amended 2026-12-01 (Task 17):* the wing scroll is drawn (a thin bar at the
  wing's edge; wheel, drag and focus move it; `Hud.wing_scrolls()`), so it is
  allowed in landscape too, not only sideways (`test_board_layout::
  test_scrolling_wing`, which replaces `test_landscape_takes_no_scrolling_wing`).
  The `WINGS_MIDDLE_MIN` refusal stays: wings are never taken when the middle
  would be too narrow for the board.
  *Amended 2026-12-01 (Task 14 ruling, Task 18):* B.2 never weighed a
  sliver-wide board, so the `WINGS_MIDDLE_MIN` refusal (128 px, scaled with
  the font: 256 at font 2.0) holds in every form. Landscape at font 1.5 and
  2.0 on the small windows (960x540, 1024x600, 1280x720) stays stacked and
  gives way to `cell_to_floor` and `page_scroll`. The sideways form at font
  2.0 refuses the wings at every reference size (two 372 px wings leave no
  256 px column) and falls back to stacked, with the first step
  `wings_refused`; its page scrolls and the upright line (15.35) offers the
  bigger board. Stacked in a sideways window, a tray wider than the room
  beside Pulse takes its own line with Pulse under it at its end (the
  `row_alone` part). Every refused case is a `LAYOUT_FALLBACKS` line,
  checked by the matrix of `test_hud_layout_smoke` (C.4).

**The rule.** Compute the cell for both arrangements. Use stacked when its
cell is at least the level's floor (B.4) or at least the wings cell; else
wings. The cell is never above `GameBoard.MAX_CELL_SIZE` (104 px) and never
below 24 px, with one exception (amended 2026-12-01, ruling F7): in the
sideways phone form a board whose rows do not fit at 24 px (a 12-row board at
752x290) takes the cell that fits, at least `BoardLayout.CELL_MIN_SIDEWAYS`
(22 px) while its rows set it (step `cell_to_fit`). A board too wide for the
column between the wings keeps the width's cell, which may be under 22 px
(step `cell_to_width`: 12 columns give 21 px at 667x325 and 15 px at
568x270; the board never runs under a wing). This width case, first a draft
reading of F7 (fix round 1 of task 17), was ratified on 2026-12-01 (spec
15.35). Each such case is a `LAYOUT_FALLBACKS` entry, and
`test_board_layout::test_cell_bounds` pins the least cell of every width case
(`SIDEWAYS_WIDTH_FLOORS`). The upright line (15.35)
offers the bigger board. The arrangement is chosen at load and at each re-fit; a level may
be stacked and the next one wings.

Estimated outcomes (hand estimates from the mock, not measured; the plan's
first task measures them with `shots.gd -- --size`):

| View | 5x5 | 8x8 | 10x10 | 12x12 |
|---|---|---|---|---|
| 1280x720 | stacked, ~78 | stacked, ~52 | wings, ~63 | wings, ~57 |
| 1024x600 | stacked | wings | wings | wings, ~48 |
| 960x540 | stacked, ~55 | wings, ~59 | wings, ~52 | wings, **44** |
| 1280x960 (tall tablet) | stacked | stacked | stacked | stacked, ~54 |

The tallest level, level 25 (12x12; levels 23 and 24 are 12 wide by 10 rows,
`grid_size` is `[width, height]`), keeps 44 px at 960x540 in wings: 540 less
two 6 px margins is 528 = 12 x 44 (mock frame 3 shows 528 px); levels 23 and
24 get at least 44 px. This holds only with
today's compact margin (B.1 item 6); the 44 px rule of 15.16 / style doc 7.1
stays unchanged. (The earlier draft's "~40 px either way" came from a
0.45-cell margin on every form; it was a regression and is dropped.)

**Spare height.** Upright on a tall phone the board is width-limited. The
header is pinned to the top, the control row to the bottom (thumbs, Safari's
bottom bar), and the board is centred in what is left. The cell never grows
past the width limit. No hollow band is filled with new content.

**Give-way order** when the stacked height does not fit (upright first, then
landscape stacked): key line hides → gaps 12 -> 8 px → the level line joins
the corner row (between Levels and the flag) → the help sentence keeps one
line, cut with "..." and whole in its tooltip and spoken text (a cue cut this
way is listed, as `CUE_CUT` does today) → the board's cell gives way down to
the floor → only then the page scrolls (`PageScroll`, today only at font scale
above 1.0). Each case where a step past "gaps" is used is listed in a test
table (`LAYOUT_FALLBACKS`, replacing `STRIP_FALLBACKS` and `CUE_CUT`) with its
reason.
*Amended 2026-12-01 (R3-pre, item 4):* upright, the board's free margins
(0.45 cell on every side, B.1 item 6) give way first, down to 0, before the
cell shrinks (step `board_margins`, `BoardLayout.STACKED_STEPS`); the cell
then gives way to the floor, and only then the page scrolls. The margin is
what is left over, `(free height - rows x cell) / 2`, capped at 0.45 cell, so
a board that fits keeps its whole margin. Landscape and the sideways form
keep their margins (`test_board_layout::test_upright_board_margins_give_way_before_the_cell`).
At font 1.0 this takes off the page scroll level 9 at 390x664, 360x664 and
402x679, level 18 at 390x664 and 402x679, level 23 at 390x664 and level 5 at
375x635; the cases that still scroll are `LAYOUT_FALLBACKS` lines with the measured
shortfall. The `row_alone` part (Pulse under the tray's own line) is the
sideways form's only.
*Amended 2026-12-01 (R4-scroll, owner: "Allow 24-25 px cells"):* upright,
when the cell would still be under its least after `cell_to_floor`, six
**rescue steps** come before `page_scroll`, in this order
(`BoardLayout.RESCUE_STEPS`): `tray_beside_pulse` (the bare tiles go back
beside Pulse with their own 8 px gap, tiles down to 53 px wide and still 66 px
tall, Pulse at least 96 px; the plan's `tray_row` step is undone),
`gain_under` (the "+gain" goes under the score;
the par chip takes the form that fits, pinned in `PAR_CHIP_GAIN_UNDER`),
`tight_lines` (the header's line gaps and the rows' gap go to 6 px),
`combo_in_corners` (the combo goals join the corner row beside Levels when
the level line is not there and they fit), `gauge_thin` (the gauge line goes
from 18 to 10 px with no words and no top strip: the bar takes half the
row, 5 px, the diamond sits on the bar's line and nothing is drawn outside
the row; the top and bottom edges go from 10 to 8 px, the sides keep 10, and
the step is taken for the edges too on a level with no gauge), and last `cell_to_least` (on
levels 13-25 only, the cell goes under the 28 px floor down to 24 px). A step
is taken only when it lowers the used height, and the steps are kept only
when together they end the scroll; otherwise the plan is exactly the one
before this amendment. At font 1.0 this takes off the page scroll level 25 at
390x664 and 402x679 (28 px), levels 18, 23 and 25 at 360x664 (28, 27, 27 px),
levels 11, 18, 23 and 25 at 375x635 (42, 28, 26, 25 px), and also level 13 at
360x560 and 375x553 (24 px) and levels 23 and 25 at 360x712 (27 px); at font
2.0 level 13 at 768x1024. No level 1-12 cell changes. Every case is a
`LAYOUT_FALLBACKS` line.

**Upright control rows.** Row 1: tray tiles + Pulse (Pulse at least 96 px
wide, at most 150 px; at most `Hud.TABLET_PULSE_MAX` 220 on tablets). Row 2:
Rewind + To wave 1, Hint, Tutorial, Restart, Notes. When the tray does not fit
beside Pulse, tray tiles first drop their word (icon + count, the word stays
in the name), then the tray takes its own row; never more than 3 rows. Pulse
stays in the bottom trailing corner.

#### B.3 Where every removed or moved part goes

| Part today | Its duties | On the clean board |
|---|---|---|
| Rail (node "Panel" at `hud.gd:1401`, theme variation `PanelRail`, `ui_style.gd:541`) / `ControlPanel` / `InfoStrip` / `StripFlow` / `StatusRow` / `TrayLine` (`hud.gd:1401`, `:1627`, `:1630`, `:1645`, `:1673`, `:2179`) | Containers and fit rules | Gone. `BoardLayout` places the parts. `board_area()` / `board_area_changed` stay as the board's interface |
| `WavePreview` chips (`hud.gd:1481`) | The next wave per Emitter, focusable, spoken in full; tutorial target `wave` (5 steps) | Chips gone (owner decided, item 3, "Take all", 2026-12-01). The Emitter plates and stream badges (15.32) show the counts. `WaveIndicator`'s accessible description carries the whole next wave as today's chips spoke it ("Next wave: 3 Amplitude circle particles from Emitter 1, moving right"). Target `wave` points at the count line's wave readout. (The fallback drafted for a "no", the chips as one more header row, was not taken. Until the chips are removed in release 2 they sit in that row only as a step of the build.) |
| `ZoneProgress` rows (`hud.gd:1493`) | Each Observer's progress and waiting sentence (15.29), the last info stop in the Tab order, target `collectors` | On the board: the Observer ring "d/need". In the count line: one focusable **Observers readout** "◎ 1/2" (Observers satisfied / all). Its accessible description reads each Observer's progress and waiting sentence. On levels 19-20, when the cell is under `MARKS_MIN_EXTENT` 48, it shows the mock's chip "O2 waits ◔◔" instead. Target `collectors` points at it |
| `ScoreDisplay` combo line ("x5 combo", "+4175") | Visible gain during the replay | The score readout shows "+4,175" beside the score for 1.5 s after a change (no motion under reduced motion; it appears and leaves). The combo name stays in the spoken announcement and the banner |
| `ComboGoals` (`hud.gd:1467`) | Required combos (levels 8, 18, 23, 25) | Stacked: a second count-line row "Needs: Full Spectrum ○". Wings: in the left wing (mock frame 3). Shown by level data as today |
| `EntropyGauge` full form | Numbers, ticks, prediction, advice arrow, zone announcements, target `gauge` (8 steps) | Thin board-wide line: the Equilibrium zone box, the now tick, the ◇ prediction, and the advice arrow beside the ◇ (shape, never colour alone). Words "BASIS / EQUILIBRIUM / OVERLORD" above it when the board is at least 360 px wide, else none. Numbers and advice stay in the accessible text and tooltip. On touch, a tap on the gauge writes them into the help sentence for 4 s ("Chaos 45% · next 52% · more order"). Colours as today (gauge colours are out of scope) |
| `PulseTimer` (`hud.gd:1546`) | Countdown, warning, Paused, stopwatch | Inside Pulse (Part D). The stopwatch is not drawn; planning time is still measured for the result screen |
| `Status` line | Help, cue, refusals, replay text | The help sentence (B.1 item 4). An error keeps `LABEL_STATUS_ERROR` plus a leading "!" shape, never colour alone |
| `RotateButton`, `RemoveButton` in `EditRow` (`hud.gd:1521-1533`) | Tab-reachable, keycap tooltips, disabled outside planning; Rotate from L2, Remove from L5 | **Context buttons**: two 44 px round icons beside the selected operator, on every form (touch too: switch and screen-reader users on touch need buttons). Placed on the side with room (trailing, else leading, else above), never over the operator or another operator. Shown while planning when an operator is selected (click, tap, Enter) **or** the keyboard cursor rests on an operator's cell (My call: keyboard players move the cursor without selecting, and R / X already act on the cursor cell); hidden otherwise. Keys R / X act on the cursor cell as today. Tab: cell → Turn → Remove → next control. Shown by `HudReveal` as today |
| `MistakesButton` (`hud.gd:1600`; today "Show mistakes" / "Hide mistakes", name "Mistake markers: shown / hidden", `hud.gd:1138-1140`) | Toggle the markers after a retry | Named "Notes" (Part F); a 44 px round icon in the control row, present only while notes exist |
| `KeyLine` (`hud.gd:1615`) | Keys of shown controls | B.1 item 8 |
| TitleRow language button | Flag, popup holds the wave time | Top-right corner; `focus_language_picker()` and `WavePacer.HOLD_LANGUAGE` unchanged |
| `WaveIndicator` heading "NEXT WAVE / THIS WAVE" | Readout + pips | "WAVE 1 OF 4" + pips while planning; "THIS WAVE" form during the replay, same place |

**Tab order (new, `_link_tab_order()` `game_board.gd:2394`).** Levels → count
line readouts in their drawn order (wave, score, Observers, and par where its
give-way puts it) → combo goals → gauge → board
(cursor) → context buttons → tray → Rewind → To wave 1 → Hint → Tutorial →
Restart → Notes → Pulse → flag → Settings → back to Levels. Rows that wrap
link with `Main.link_lines()`; mirrored rows with `Main.link_row()`.
*Amended 2026-12-01 (R4-scroll):* where the rescue step `combo_in_corners`
puts the combo goals in the corner row (B.2), they come right after Levels,
before the count line, as they are drawn; in Hebrew the corner row mirrors
with the rest of the corners.

**Right to left.** Corners and wings mirror (Levels top right in Hebrew); the
header and help follow the locale; the board, the tray's inside and the
context buttons' order stay left to right; the control row follows the locale
as `TrayLine` does today.

**Tutorial point targets** (`HudReveal.POINT_TARGET_IDS`;
`game_board.gd:1150`; `tutorial_player.gd:86-99`): `tray` (4 steps), `gauge`
(8), `score` (2) keep their parts; `wave` and `collectors` retarget as above.

**`HudReveal`.** `WavePreview` is removed; `ZoneProgress` becomes the
Observers readout (fixed); `PulseTimer` becomes the Pulse countdown, shown on
every level unless the setting is Off; `ParChip` (the par chip) added, shown
from level 2 (ruling F11, 2026-12-01: the id is `&"ParChip"`, the node's
name, like every other `HudReveal` id; the earlier draft called it `par`).
"Show all controls" still shows every by-level control.

**Rotation (15.25).** A flip still reopens the screen and waits while
`layout_flip_blocked()`. `RewindControl` keeps its press-down rule wherever
`BoardLayout` puts it.

**Look.** Every button is a black-glass pill (`UiStyle.pill_button_box()`),
Pulse the one filled pill. The calm backings (`calm_box()`) go with the rail.
Dark Stage Phase 2's open items (gauge colours, banner, flash, dialogs,
tutorial stage; game-look design lines 446-479) are not in this programme but
must not be re-done twice: coordinate with that work.

#### B.4 Cell floors

- Landscape: 44 px (15.16), level 25 (12 rows) at 960x540 included (B.2).
- Upright: 44 px on levels 1-12, 28 px after (`BoardLayout.FLOOR` /
  `FLOOR_LATE`; the old `Hud.PORTRAIT_FLOOR_*` aliases are gone), never below 24 (`PORTRAIT_MIN_CELL`).
  *Amended 2026-12-01 (R4-scroll, owner: "Allow 24-25 px cells"):* on levels
  13-25 the last upright rescue step, `cell_to_least` (B.2), may take the cell
  under 28 px, down to 24, before the page scrolls (375x635: level 23 at
  26 px, level 25 at 25 px). Levels 1-12 never go under their floor this way.
- The small-phone rule changes (Part C): 360-wide Androids are not small.
- Sideways phone (Part C, amended 2026-12-01, F7): the cell that fits, never
  below 22 px (`CELL_MIN_SIDEWAYS`) while the rows set it; where the width
  between the wings sets it, the width's cell (21 px at 667x325, down to 15 px
  at 568x270 on 12 columns; ratified 2026-12-01); under the floor the upright
  line shows.

### Part C — Phones, old to new

#### C.1 Reference devices (visible area, browser bars shown, CSS px)

The page never scrolls (`overflow: hidden`, `touch-action: none`), so the
bars stay shown in play: plan for the bars-shown size. `~` = estimated from
known bar heights; confirm on a device or a device cloud.

| Device | Upright, bars shown | Upright, PWA | Sideways, bars shown |
|---|---|---|---|
| iPhone SE 1st gen (320x568) | ~320x460 | ~320x548 | ~568x270 |
| iPhone 8 / SE2 / SE3 (375x667) | ~375x553 | ~375x647 | ~667x325 |
| iPhone 13 mini / X / 11 Pro (375x812) | ~375x635 | ~375x768 | ~724x335 |
| **iPhone 12 / 13 / 14 (390x844)** | **390x664** (tested) | ~390x797 | **~750x340** |
| iPhone 16 Pro (402x874) | 402x679 (tested) | ~402x780 | — |
| iPhone Pro Max (430x932) | ~430x740 (tested) | ~430x885 | ~840x380 |
| Old Android 360x640 (S7, Moto G) | ~360x560 (tested floor) | ~360x592 | — |
| Galaxy S8 / S9 (360x740) | ~360x612-660 | ~360x716 | ~692x300 |
| **Galaxy S20 (360x800; FHD+ default, DPR 3; WQHD+ gives DPR 4, same points)** | **~360x664** (3-button) / **~360x712** (gesture) | ~360x776 | **~752x290** |
| Galaxy A1x / A2x (360x800, approx) | ~360x700 | ~360x760 | — |
| Pixel 7 / Galaxy A5x (411x914, DPR 2.625) | ~411x795 | ~411x860 | ~870x350 |
| Z Fold 5 cover (~344x882, unsourced) | ~344x780 | ~344x840 | — |
| Z Fold 3/4 cover (~280x653, unsourced) | ~280x560 | ~280x620 | — |

The iPhone 14 Pro / 15 / 15 Pro / 16 are 393x852 and sit between the 390 and
402 rows. The Fold sizes have no source yet; confirm them on a device cloud
before they become test sizes.

#### C.2 What breaks today (recon, from `UiStyle.content_base_size()`)

- **Every phone held sideways** gets the 960x540 base scaled down
  (`ui_style.gd:846-851`): on an iPhone 13 in Safari a 44 px target is ~28
  CSS px and 12 px text ~7.6 px; on an S20 in Chrome ~24 px and ~6.4 px.
  No test renders a sideways phone.
- **Under 360 wide** (SE 1st gen, Fold covers) the upright layout is drawn at
  0.78-0.89: targets 34-39 px, text 9-11 px.
- **`Hud.PORTRAIT_SMALL` 375x640** (`hud.gd:1875`) makes every 360-wide
  Android a "small phone": the S20 gets a 24 px cell floor on levels 1-12.
- **No safe-area handling** and the page body is plain black, not `board.bg`.
- Tall 20:9 phones leave a hollow band (handled by B.2's spare-height rule).

#### C.3 Forms and rules

Main still owns the form (`_fit_window()`, `main.gd:411-434`). Three forms:

| Form | When | Base |
|---|---|---|
| Upright | height >= 1.15 x width (hysteresis as today) | own size at scale 1 from **320** wide (was 360) and 540 tall; smaller windows scale evenly to 320x540; tablets as today (`PORTRAIT_TABLET_SCALE` 1.15) |
| **Sideways phone** (new) | landscape (not upright), on a touch-only device (`KeyHints`' device test: web matchMedia `(any-pointer: fine)` false and `(pointer: coarse)` true; native `OS.has_feature("mobile")`), and height under 540 points; it is left again at 560 tall or more (hysteresis) | own size at scale 1 down to **280** tall; under 280 tall, scale = height / 280 |
| Landscape | every other landscape window, desktop windows under 540 tall included | as today (`content_base_size()`), incl. tall landscape tablets |

**Form state (My call).** `UiStyle.portrait_form()` is a bool today. It
becomes `UiStyle.form()` returning `&"landscape"`, `&"upright"` or
`&"sideways"` (set by Main with `set_form()`); `portrait_form()` stays as
`form() == &"upright"`, so every landscape guard of 15.25 keeps working.
`content_base_size()` takes the form instead of the `portrait` bool.

**Flip rule.** Entering or leaving the sideways form is a flip like 15.25's:
the screen reopens through `Main._reload_for_layout()` and waits while
`GameBoard.layout_flip_blocked()`. A size change inside one form only re-fits.

**Desktop guard.** A short desktop window is never a sideways phone: it keeps
today's scaled landscape base and never shows the "turn upright" line. A
touch laptop with a fine pointer is not touch-only, so it is landscape too.

**Play data (no new schema).** The action log's `form` context and its flip
event keep the two words "portrait" and "landscape"; the sideways form is
logged as "landscape". So "landscape" in play data includes sideways phones,
and a touch device that crosses 540 / 560 tall between landscape and
sideways reopens the board without a logged flip.

**Tests that change** (pinned today): `tests/unit/test_ui_style.gd:578` and
`:671` (640x360 -> 960x540 stays true for a non-touch window; a new case for
the sideways form), `:620` (the 360x560 floor at scale 1 becomes 320x540) and
`:688` (`PORTRAIT_MIN` 360x560 -> 320x540); `tests/ui/test_rotation_smoke.gd`
gains the upright <-> sideways flips.

Rules:

- **Sideways phone** (owner decided, item 4: supported, with the gentle
  "turn upright" line on big boards) uses the wings arrangement always. The board takes the
  full height less 8 px top and bottom. When the cell would fall under the
  level's floor, the help sentence says once per level "Turn your phone
  upright for a bigger board." (key-free, dismissed by any action). The
  orientation is never locked; the PWA stays "any" (`export_presets.cfg:39`).
  Estimates: iPhone 13 Safari (750x340): 5x5 ~55 px, 8x8 ~36 px, 12 rows
  ~25 px. S20 Chrome (752x290): scale 1, 44 px targets and 12 px text; 12
  rows ~23 px cells (the upright line shows). SE 1st gen (568x270): scale
  ~0.96, ~42 px targets, ~11.6 px text: the one named exception to the 44 /
  12 rule (My call: a 280 floor keeps the S20 whole; going lower squeezes
  the wings past their give-way order, B.2).
- **Width 320.** The upright layout must fit at 320 wide: Pulse at least
  96 px, the flag stays, the tray takes its own row when needed (B.2).
  Under 320 (Fold 3/4 cover ~280) the layout scales; that rare case is named
  in the spec.
- **Small phone** (cell floor 24) becomes: width under 360 or height under
  600. The S20 (360x664) and S8 keep the 44 px floor on levels 1-12.
- **Short phones** (iPhone SE2/3 in Safari, ~375x553) are small phones under
  the rule above (height under 600), so their cell floor is 24. They use
  B.2's give-way order. With levels 1-10 on 3x3-6x6 boards they keep 44 px;
  levels 11-12 (8x8) come to ~34 px there (estimate). That is above their
  floor of 24, so it is not a fallback and is not listed in
  `LAYOUT_FALLBACKS`.
- **Safe areas.** First step: `html, body { background: #030304 }` (the
  `board.bg` colour) in `html/head_include`, so notch bands and the area
  behind moving bars match the stage. `viewport-fit=cover` stays out: without
  it the browser keeps the canvas inside the safe area, so no control sits
  under a notch or the home bar. (Full-bleed with `env(safe-area-inset-*)`
  read through a probe element and `WebValue.truthy()` is a later step, only
  with a device check.) Pinned in `tests/unit/test_web_preset.gd`.
- **Dynamic bars.** Keep re-fitting on every resize without a reload; size
  for the bars-shown height; never `100vh`.
- **DPR.** `content_base_size()` is tested at DPR 2, 2.625 (Pixel 7, 1080
  px gives 411.43 points), 3 (iPhone 13; S20 at its FHD+ default, 360x800)
  and 4 (S20 with WQHD+ turned on, the same 360x800 points).
- **Browser Back** on the web is not yet exercised: check it on a phone in
  release 1 (Part A).

#### C.4 Tested sizes

Each runs in `screens/shots.gd -- --size WxH` (also `--touch`; `--lang he` on
the marked ones) and in the HUD layout smoke (fit, 44 px, 12 px, no hollow
band, `LAYOUT_FALLBACKS`), on one level of each grid size (1, 5, 9, 13, 18,
23, 25 after the rework; the new L1-10 boards too).

- Upright: 320x460 (he), 360x560 (he), **360x664 S20** (he), 360x712,
  375x553, 375x635, **390x664 iPhone 13** (he), 390x750, 390x797, 402x679,
  412x795, 430x740, 344x780, 768x1024.
- Sideways: 568x270, 667x325, **750x340 iPhone 13**, **752x290 S20**,
  800x360, 844x390, 870x350.
- Landscape: 960x540, 1024x600, 1280x720, 1024x768, 1366x1024.
- Form edges: 673x841 (Fold inner), 1000x1100 (hysteresis); rotation smoke
  390x664 -> 750x340 -> 390x664 with a wave in progress.
- Unit (`test_ui_style.gd`, `test_board_layout.gd`): the base and the plan for
  every size above.

### Part D — A countdown on every level (from level 14 since 2026-12-17)

*Amendment (2026-12-17, owner): a countdown from the countdown step.* Levels
1-13 set `"auto_pulse": null` (removed in the data, so `WavePacer` cannot fire
a countdown nobody sees); every level from 14 (`GameTypes.FIRST_COUNTDOWN_LEVEL`,
"On the Clock", cue "New: each wave has a clock.") keeps the table below,
renumbered: 60 s on 14-31, 55 on 32-44, 50 on 45-50, 45 on 51-59, and 90, 85,
80, 70, 60 on 60-64. The level 1 clock rule below (`HOLD_GUIDE`, wave 1's
countdown waits for the first placement) moved to level 14; level 1 has no
countdown. Level numbers below are this design's own (25 levels). Main spec
15.36 as amended, 15.41.

**Owner:** "the timmer of the time should not be inifnty the puls can be
trigger or it will be triggerd automticly"; "60 s, shorter later".

**Table** (seconds per wave at the Standard setting):

| Levels | Seconds |
|---|---|
| 1-5 (World 1) | 60 |
| 6-10 (World 2) | 55 |
| 11-15 (World 3) | 50 |
| 16-20 (World 4) | 45 |
| 21, 22, 23, 24, 25 (World 5) | 90, 85, 80, 70, 60 |

World 5 grows again (owner decided, item 1, "Take all", 2026-12-01). Today
World 5 has 180, 165, 150, 135, 120 s; level 21's own note says a careful
first plan takes about a minute (`level_21.json:9`); World 5 has the biggest
boards. The option "keep shrinking" (40, 38, 36, 34, 30) was not taken.
Within each world the values never increase; World 5 starts above World 4
on purpose.

**What changes.**

- Every level file gets `"auto_pulse": {"plan_seconds": N}` per the table.
- **Two rule changes in the clock** (pure rules, unit-tested):
  - `WaveClock.begin_wave()` (`src/systems/wave_clock.gd:182-195`) calls
    `_start_break()` (`:211-217`) on every wave, wave 1 too, so today wave 1
    opens with "Next wave in 2". New: `begin_wave(0)` goes straight to
    `PHASE_PLAN`; waves 2 and later keep the break. `rewind_to(0)` follows
    the same rule.
  - Level 1's deferred start (owner decided, item 2: from the first
    placement, on level 1 only): a new
    `WavePacer` hold, `HOLD_GUIDE` (beside `HOLD_TUTORIAL` and the others,
    `src/main/wave_pacer.gd:66-74`), held from the load of level 1 until
    the first placement. Level 1 is the only level with `"guide": true`, and
    no other level holds. As with every hold, nothing on the clock moves
    (`WaveClock.advance(delta, held)`, `wave_pacer.gd:234`), so wave 1's
    planning time on level 1 counts from the first placement. Once released,
    the hold does not return in that visit: removing or moving the operator
    does not hold again (level 1 has one wave and no Rewind, so no rewind
    can reach it); a restart (F5) or a new load holds again.
  - Tests that change: `tests/unit/test_wave_clock.gd` (the asserts that
    wave 1 starts in `PHASE_BREAK`, `:46` and `:58`, become wave 2 asserts;
    a new test that wave 1 starts in `PHASE_PLAN`), and a `WavePacer` pass in
    `test_wave_timing_smoke.gd` for `HOLD_GUIDE`.
- **The Pulse face.** The countdown moves into Pulse (`hud.gd:1552`): icon,
  word, the time left ("0:42", mono) and a thin line along the pill's bottom
  edge that drains. `PulseTimer`'s rules move with it:
  - last 10 s: a warning triangle and "!" ("0:08!") plus `warn` colour, never
    colour alone; no pulsing, no flashing;
    *as built (Task 13, accepted 2026-12-01):* the warning is shape only
    (triangle, "!", a heavier line) in Pulse's own ink: `status.warn` on
    `stage.fill` is under 3:1, so the `warn` colour is not used on the pill;
  - held (menu, tutorial, hint, dialog, language popup): "‖" and the time;
  - reduced motion: the line steps in whole seconds;
  - high contrast: the line's empty track has a 2 px `line.control` outline;
    *as built (Task 13, accepted 2026-12-01):* where `line.control` would
    not reach 3:1 on Pulse's fill (as in high contrast), the outline is
    Pulse's own ink, `on.stage` (`PulseFace.outline_color()`);
  - replay: the face is "Skip" with no time;
  - setting Off: no time and no line; Pulse shows its word only.
  - Narrow phones drop the word before the time (the time is the information).
- **Speech.** No changing seconds in Pulse's accessible name. Spoken as today
  at wave 1's start and at 10 and 5 s. The first countdown of a save adds
  "Settings can give more time." once.
- **The 2 s break** ("Next wave in 2") stays between waves; wave 1 starts
  with no break (my call; a rule change, see above).
- **Level 1.** The owner set 60 s. A new player may read until the clock fires
  an empty pulse and lose before acting. So on level 1 only, wave 1's
  countdown starts at the first placement (the guide glow shows until then;
  Pulse shows the held state "‖" and the full time). Owner decided, item 2
  ("Take all", 2026-12-01).
- **Level 21** loses its timer cue and intro sentence ("Every wave has a timer
  now."); it leaves `CUE_LEVELS`.
- `HudReveal`: the countdown is shown on every level while the setting is not
  Off (today `hud_reveal.gd:24-26`, `:108-109` show it only on 21-25 and
  ignore the setting).
- Play data: `timing.waves[].auto` and the action log's `pulse.auto` are true
  on many more levels. No schema change; the build number splits before and
  after.

**Tests.** Rewrite `test_shipped_levels_auto_pulse_schedule`
(`test_level_progression_format.gd:116-141`): every level timed; level 1 is
60; non-increasing within worlds 1-4; World 5 is exactly 90, 85, 80, 70, 60.
`test_hud_reveal.gd:16` (`test_level_one_exact`, the exact control list of
level 1: it gains the Pulse countdown), `:70` and `:74-77`
(`test_timer_only_on_auto_pulse_levels`): shown on every level, hidden at
Off. `test_wave_clock.gd` as above.
`test_wave_timing_smoke.gd`: a pass on level 1 at 60 s, one with Off, the
Pulse face states. `test_board_smoke`: the guided start with a running clock.
`verify_levels.gd` and `hint_player.gd` ignore time.

**Spec.** 15.36 (appendix). Amends 5.1 ("Plan (unlimited time)"), 15.12 line
797, 15.14 (the 2026-11-28 amendment at line 822 is withdrawn; the countdown's
place; no break before wave 1), 15.30 line 1060 (level 21's cue, and its
"Next wave in 2" before wave 1). Narrative A.8 (timers mark the new
days, `narrative-design.md:154-160`, `:305`, `:456-461`) gets a new rule
(owner decided, item 12): the 15.36 table is the day-1 table; on day N each
level's seconds are its day-1 seconds x 0.85 per day after day 1
(0.85^(N-1)), never under 30 s. Examples at Standard: level 1 on day 2 ~51 s;
level 21 on day 2 ~76 s; level 16 on day 5 ~23 s, so 30 s. The player's
Auto-pulse timer setting still applies on top (Long x2, Very long x4, Off).
The new days no longer bring the timer; they shorten it. Text in the
appendix ("Narrative A.8").

### Part E — Levels 1-10 and the par chip

**Principles (from Tandem Noir, never its game).** One idea per level in one
sentence (the "New: ..." cue, at most 40 characters, no keys, no
device-specific verbs); then practise it with no new rule; the obvious move is
wrong from level 2; a rule is shown, then used as a tool; a different
solution shape every level; tiny boards; par on screen (owner decided,
item 5).

**Levels** (replaced in place; 25 levels total; `"entropy": null` on 1-6;
`allow_static` on 1-3 only; "traced" = traced by hand, not yet verified):

| L | Grid | New idea | Cue | Trap | Solution shape | HUD added |
|---|---|---|---|---|---|---|
| 1 | 3x3 | Place a Kin | New: a Kin turns a stream. | None: guide glow, silent arming, facing right; **1 wave** | L, 1 Kin | base set |
| 2 | 4x4, Barrier at [3,0] | Facing | New: a Kin can face any way. | A Kin on the corner sends the stream into the Barrier (traced) | Z, 2 Kins; stock 3; solution 280, all 3 Kins 230 | Rotate, par |
| 3 | 4x4 | Merging | New: two streams can share one Kin. | A Kin on the Observer's corner turns one stream only (untraced) | Crossing merge; stock 2, par 1 | score |
| 4 | 4x4 | One type per Observer | New: an Observer takes one type. | The wave-1 facing sends the wave-2 type to the wrong Observer (traced) | One cell, turned between waves; stock 2, par 1 | — |
| 5 | 4x4 | Cap of 9 (and Rewind) | New: at most 9; the rest is lost. | The junction overflows in wave 2 (traced); a wave-1-only stream clears the "held layout" warning | Split: move one Kin, add a second | Remove, Rewind |
| 6 | 4x3 | Tide | New: a Tide shatters small particles. | A Tide on single particles (traced) | Chain added later: the Tide in wave 2; par 2 = stock | Tide tile |
| 7 | 5x5 | Gauge, Overlord end | New: too much chaos loses. | Kins alone deliver all but overload (untraced) | Loop: Kin, Tide, Kin | gauge |
| 8 | 5x5 | Perfect Loop (Kin then Tide on the same particles); a Tide halves density 5 or more | New: Kin, then Tide: a Perfect Loop. | The Tide on the busier line meets single particles in wave 1 | Merge then refine on the second stream ("Sharpen"), `required_combos: ["perfect_loop"]` as today's level 8; **must not use the Barrier U**, which failed twice in tracing | combo goal |
| 9 | 5x5 | Basis end; the Equilibrium edge bonus | New: too much order loses too. | The L7 habit refines too much and sinks the gauge (untraced) | Subtract: remove the Tide in wave 2; the 3-star score needs the edge bonus (a tutorial step and the hint name it, as today's level 9 intro does) | — |
| 10 | 6x6 | Boss practice: both gauge ends, cap; particles with no Observer | none | The wave-1 layout drifts past a limit or overflows by wave 3; one Emitter's type has no Observer, and its particles must be kept off the Observers' lines (untraced) | Rebuild once; a shape unlike 1-9 | — |

**Rules levels 11-25 rely on** (My call; the earlier draft dropped them).
Today's levels 6-10 teach four things that later levels use and that the
first table left out: the Perfect Loop (required again on level 23), the
Tide's halving of density 5 or more, the Equilibrium edge bonus, and
particles with no Observer. Levels 11-25 keep their boards, so all four stay
in 1-10: the Perfect Loop and the halving on level 8 (its "Sharpen" shape is
already a Kin then a Tide on the same particles), the edge bonus on level 9,
the Observer-less type on level 10. Level 8 gains a cue, so the cue list
below includes it, and `ComboGoals` keep showing on levels 8, 18, 23, 25.

Notes for the builder:

- Level 2 shows the Barrier without naming it; the path preview shows the
  stream stopping. Its tutorial step names it.
- Level 5 teaches Rewind: a tutorial step and the hint "Rewind takes back a
  wave." Rewind is revealed on 5 (`HudReveal` from 5, as today).
- The reveal table (`hud_reveal.gd:52`: Rotate 2, score 3, Remove and Rewind
  5) already matches. The "wave preview from 4" entry goes with the chips.
- Each `_design` records the level's shape; a hand check that no two match.
- On levels 1-5: intro at most 15 words, hint at most 20.
- Tutorials play the wrong move first, then the fix; captions name only what
  their demo shows (`test_tutorial`).
- `CUE_LEVELS` (`test_level_progression_format.gd:166`) becomes 1-9, 11, 14,
  16, 17, 19 (8 joins with the Perfect Loop; 21 leaves with the timer).
- A 3x3 board at the 104 px cell cap may look empty. Owner decided (item
  13): keep level 1 at 3x3 and the cap at 104 px; watch it in Part G; lower
  the cap only if players say so.

**Old saves** (owner decided, item 8, "Take all", 2026-12-01). Testers' stars
on levels 1-10 now sit on new puzzles. That is accepted for test builds. The
build number is raised (as every release does), the tutorial flags of levels
1-10 (`tutorial/seen_<n>`, `tutorial/popped_<n>`, `progress/fails_<n>`) are
reset once on the first load of a save from before the new levels, and
progress (stars, unlocks, every level 11-25 flag) is never wiped.

**Par chip** (owner decided, item 5). A display-only chip in the count
line from level 2: "Kin 2 · best 1" (operators used / the stored solution's
count; no new level key). Stars stay score-based (15.5's formula unchanged).
**How "used" is counted (My call):** the most operators on the board at once
in any wave of the try (the peak), counted the same way for the player and
for the stored solution. A move or a turn costs nothing; an operator placed
and later removed still counts, because it was used. While planning, the
chip shows the peak so far, the current board included. Reason: the stock
already limits the peak, so it is the one count that reads the same on the
board, on the result screen and in the verifier, whatever a solution does
between waves.
Convention: a level that shows par usually gives one spare operator (level
6 gives none by design: par 2 = stock; as built, levels 9 and 10 give none
either), and its `3_star` is above
`solution - 50`; `verify_levels.gd` warns when the `3_star` rule fails (on
levels 2-10; a note on 11-25). The result
screen adds "You used 3; best is 2". `HudReveal` id `ParChip` from 2 (ruling
F11; was `par`).

**Process.** Draft L2, 4, 5, 6 outside `src/levels/data`, check each with
`tests/verify_levels.gd -- --file PATH` (exists, `verify_levels.gd:10,17`) and
`level_slack.gd`; then L3, 7-10; then replace in place. After the set: full
`verify_levels`, `hint_player` (also `--scramble`, `--late`),
`test_full_game`. Measure every new board on the clean board at the C.4 sizes.

**Tests.** `test_level_progression_format` (`CUE_LEVELS`, "New: " prefix,
and a new check that level 1 has one wave), `test_hud_reveal.gd:16`
(`test_level_one_exact` checks level 1's HUD control list, not its waves),
`test_board_smoke` guided start,
`test_tutorial`, `test_hud_reveal`, `test_display_names`, `test_i18n`,
`test_ru_glossary`, `i18n_pseudo` (plain, `--rtl`, `--size 960x540`,
`--size 390x664`); `test_save_manager` (old saves: stars kept, flags of 1-10
reset once, 11-25 untouched); `test_par_count` and `test_level_verifier`
(the par count and the `3_star` warning).

**Spec.** 15.38 (appendix). Amends section 7's World 1-2 tables, 15.30's cue
list, 15.12's note on `allow_static` (unchanged values, restated), 15.5 (par
convention) and the simpler-start design's level table.

### Part F — Relief, not blame

English is the key; a rewrite is a new key in all six catalogs in one commit,
then `i18n_extract.gd -- --prune`. `test_i18n` and `test_ru_glossary` pass;
tests that compare English text move with it.

| # | Now | Where | New |
|---|---|---|---|
| 1 | "What went wrong"; "What went wrong, most costly first." | `level_complete.gd:313`, `:1202`, `:2991` | "What happened"; "What happened, most costly first." |
| 2 | "Retry and show my mistakes" | `level_complete.gd:2240` | "Retry with notes on the board" |
| 3 | "Mistake %d of %d. %s"; "And %s more smaller mistake(s)." | `level_complete.gd:1264`; `attempt_analysis.gd:207` | "Note %d of %d. %s"; "And %s more smaller note(s)." (3 plural forms in ru/pl/uk) |
| 4 | "Pattern you missed" (3 keys) | `level_complete.gd:1890`, `:1929` | "A pattern to try" |
| 5 | "The hint knows no way to win from here." | `game_board.gd:5895` | "This try can't be won from here. Rewind a wave or restart." On levels 1-4 (no Rewind yet): "This try can't be won from here. Restart for a fresh start." |
| 6 | "... Level failed." (spoken, overload and stasis) | `game_board.gd:5276`, `:5282` | "... This try is over; Retry starts fresh." |
| 7 | "INCOMPLETE"; "Level not completed"; "Level not completed. %s" | `game_board.gd:5284-5285`; `level_complete.gd:771` | "NOT YET"; "Not yet"; "Not yet. %s" |
| 8 | "operators are locked outside the plan phase" | `game_session.gd:196` | "Operators can change once the pulse has finished." |
| 9 | "cell already holds an operator" | `grid_manager.gd:216`, `game_board.gd:3086` | "This cell is taken. Pick an empty cell, or move the operator first." (key-free, true for every input) |
| 10 | Locked level: lock only, reason in the tooltip | `level_select.gd:708-714` | A visible caption from the existing key "Earn at least one star on level %d to unlock it." (the rule is a star, not a win) |
| 11 | "Place operators, send the pulse, and steer chaos into %s." | `title_screen.gd:209` | "Guide light into calm. Your first win takes a minute." (no display name typed) |
| 12 | "Show mistakes" / "Hide mistakes"; name "Mistake markers" / "Mistake markers: shown" / "Mistake markers: hidden"; description "Shows or hides the marks on the cells where your last attempt went wrong." | `hud.gd:1138-1140`, `:1599`; `game_board.gd:5608` | "Show notes" / "Hide notes"; name "Notes: shown" / "Notes: hidden"; tooltip and description "Shows or hides the notes from your last try on the cells."; announcement (`game_board.gd:5608`) "Notes shown." / "Notes hidden." |
| 13 | "No mistakes." | `level_complete.gd:1153`, `:2946`; `attempt_analysis.gd:165`, `:250` | "Nothing to note." |
| 14 | "mistakes" (the word in the analysis text) | `attempt_analysis.gd:248` | "notes" |
| 15 | "Mistake %d above is this pattern: fix that one first." | `missed_pattern.gd:264` | "Note %d above is this pattern: try that one first." |
| 16 | "Pattern you missed: %s. %s" (spoken / plain form) | `missed_pattern.gd:553` | "A pattern to try: %s. %s" |
| 17 | The "went wrong" descriptions | `hud.gd:1140`, `level_complete.gd:2241` | Reworded with "notes" and "your last try" (row 12's form) |
| 18 | "Rewind failed: the earlier waves could not be played again."; "Rewind failed. Nothing was changed." | `game_board.gd:1919-1920` | "Rewind did not work: the earlier waves could not be played again. Nothing was changed."; "Rewind did not work. Nothing was changed." |

Words to avoid on player text: failed, wrong, mistake, lost (for the
player). The table above is the list found by a search of `I18n.t(` keys on
2026-11-30; the builder repeats the search (`grep -rn "mistake\|went
wrong\|failed\|Level failed" src`) before the copy commit and adds any row
it finds. "Lost" stays for particles (a game term). Spec 15.11 and 15.16 name
the renamed tab; both are amended (15.39).

### Part G — Measuring by watching

Counts cannot see the first win under Part A, and fewer than 50 testers a week
make counts anecdotes. Run 5 watched sessions after release 1 (baseline) and
again after release 3.

**Players and devices.** One iPhone 13-class (Safari), one 360-wide Android
(S20 or A-series, Chrome), one old phone (iPhone 8/SE2 or a 360x640 Android),
one desktop with a mouse, one keyboard-only or screen-reader player if
possible. None has played before. Note device, browser, orientation, whether
bars were shown, the chosen language.

**Script.** The host sends the landing link and says only: "Play as you like
and think aloud. I will not help." Screen share, or watch over the shoulder.
Stop at 10 minutes or when the player stops.

**Observe and time (stopwatch from the play button):**

- time to the first board action, and to "LEVEL COMPLETE" on level 1;
- every pause over 5 s and what was on screen;
- whether the cue was read (ask after), whether the guide glow was followed;
- whether the countdown fired before the player pulsed, and their reaction;
- taps on things that are not controls; looks for a missing control;
- whether level 2 was won without the tutorial; the first self-found win;
- whether level 1's 3x3 board looks empty or too big (item 13; ask after if
  the player says nothing);
- the furthest level in 10 minutes and where they stopped;
- on phones: whether they turned the phone, and anything cut or tiny.

**Three questions after.** "What were you trying to do on level 2?" "What did
the line on the Pulse button mean?" "Would you play again tomorrow? Why?"

**Pass bar.** 4 of 5 win level 1 in under 60 s (loading excluded); 3 of 5
win level 2 without the tutorial; no player names the timer as stress on
levels 1-3; no player meets a control they cannot hit. Notes go into a dated
file under `docs/superpowers/` (no personal data).

## 6. Order of delivery

| Release | Contents | Depends on | Why this order |
|---|---|---|---|
| 1. First run | Part A routing and "Not now" on the play data card; Part F copy; C's page colour and `PORTRAIT_SMALL` fix on today's HUD; build bump | nothing | The owner's "first"; small, low risk; gives a baseline for Part G |
| — | Part G baseline sessions | release 1 | Measure before the big change |
| 2. Clean board | Part B (`BoardLayout`, header, row, context buttons, Observers readout, Pulse face with today's timer data, wings, wave chips removed); Part C forms (320 floor, sideways phone, tested sizes) | release 1 | Levels must be measured on the board they will live on |
| 3. Levels 1-10 | Part E (drafts may start in parallel outside `data/` right after release 1); the par chip; the one-time tutorial flag reset for old saves | release 2 | Fit and cues measured on the new board |
| 4. Timer everywhere | Part D data (World 5 90-60 s), `HudReveal`, level 21 text, the level 1 clock rule (`HOLD_GUIDE`); the narrative A.8 day rule (spec text) | releases 2 (Pulse face) and 3 (new level 1) | The countdown needs its home and its first level |
| — | Part G second sessions | release 4 | The full first run |

Releases 3 and 4 may ship together if the owner wants one tester build.
Each release: spec amendments, CLAUDE.md, `application/config/version`, the
whole suite, `shots.gd` at the C.4 sizes, `i18n_extract` 0/0/0, `i18n_pseudo`
clean, web export. CLAUDE.md's "PWA in landscape" is corrected to "any".

## 7. Decisions

### Owner decided

| Decision | Owner's words |
|---|---|
| Board with no side panel | "A: no side panel" |
| Why: the panel feels heavy | "the side deack feeling over to much make it claen as i asked in this gmae" |
| The mock is the target, on old and new phones | "still the redaing needed as we made in the ... board-clean.html, and doent forget to take in condiser reposive to diffrent mobile stcrren form old to new resltuion like s20 and iphone 13" |
| No unlimited time; Pulse early or auto | "the timmer of the time should not be inifnty the puls can be trigger or it will be triggerd automticly" |
| Wave length | "60 s, shorter later" |
| Rework the early levels | "fisrt the lavel 1-5 is so ezey and showing same pattren slotion so we need to rethink them" |
| Fresh start first | "Fresh-start routing first" |
| Tandem Noir: principles only | Owner's brief; the study notes "nothing of its game is to be copied" |
| A fast first win; relief, not guilt | The first-win guide the owner pasted on 2026-11-30 at 23:02 ("as well think about this"); it asks for a first win "in under 5 minutes" and says "Aim for relief." The under-60 s target in section 2 is ours, read from the side-session note `first-win-plan.md`, not the guide's |
| The splash stays, one press | CLAUDE.md, Creator splash (owner's earlier choice) |
| Consent rules hold | Spec 15.21 / 15.28 (owner's earlier rulings) |

**The 13 open items, answered 2026-12-01.** The owner answered the list that
stood here as "Still open" with the words "Take all". Each recommendation is
now the owner's decision:

| # | Decision | Owner's words |
|---|---|---|
| 1 | World 5's countdown grows again: 90, 85, 80, 70, 60 s on levels 21-25 at Standard (biggest boards; level 21's first plan takes about a minute). "Keep shrinking" (40 -> 30 s) is not taken (Part D) | "Take all" (2026-12-01) |
| 2 | Level 1's wave-1 countdown starts at the first placement, on level 1 only (`HOLD_GUIDE`, Part D). A reader must not lose before acting | "Take all" (2026-12-01) |
| 3 | The wave list chips are dropped (amends 5.3 / 15.14); the Emitter plates show the counts, the wave readout speaks the whole wave. The fallback in B.3 is not taken | "Take all" (2026-12-01) |
| 4 | Sideways phones are supported with their own form (Part C), with the gentle "turn upright" line on big boards | "Take all" (2026-12-01) |
| 5 | The par chip "Kin 2 · best 1" shows from level 2, display only; stars stay score-based; "used" is the peak count (Part E) | "Take all" (2026-12-01) |
| 6 | "Not now" on the play data card: a 4th equal button with focus and Escape; asked again on the next launch, at most twice, then only in Settings (Part A; amends 15.21, where the question never returned) | "Take all" (2026-12-01) |
| 7 | `attempts_<n>` is game state, and 15.21 says so; level 1's first win is not counted (Part A) | "Take all" (2026-12-01) |
| 8 | Old saves: testers' stars on levels 1-10 sitting on new puzzles is accepted for test builds; the build is raised; the tutorial flags of 1-10 are reset; progress is never wiped (Part E) | "Take all" (2026-12-01) |
| 9 | The language bar's first show moves to the first title (after level 1); the browser language and the board's flag cover level 1 (Part A) | "Take all" (2026-12-01) |
| 10 | No "Skip to levels" door on the splash; the splash stays one press; Levels on the board is the door | "Take all" (2026-12-01) |
| 11 | Chapter cards between worlds are deferred until levels 1-10 are playtested | "Take all" (2026-12-01) |
| 12 | Story new days (narrative A.8): timers no longer mark day 2. Day N multiplies the day-1 table (15.36) by 0.85 per day, floor 30 s (Part D, appendix) | "Take all" (2026-12-01) |
| 13 | Level 1 keeps its 3x3 board at the 104 px cell cap; watch it in Part G; lower the cap only if players say so (Part E) | "Take all" (2026-12-01) |

### My calls

| Call | Reason | Cost if wrong |
|---|---|---|
| Mock beats the earlier text proposal (flag top right, Rewind + To wave 1, stars in header, key line static) | The mock is what the owner saw | Moving 4 parts |
| Context buttons 44 px, text 12 px, full numbers, Pulse key from bindings, gauge colours unchanged (no red fill) | Project rules beat the mock's values; gauge colours belong to the game-look work | None; restyle |
| One `BoardLayout` rule picks stacked or wings by cell size | Covers every grid and window with one tested rule | If the owner wants one arrangement only, a constant |
| Observers readout "◎ 1/2" in the count line | Screen readers and the Tab order need the per-Observer progress the rows gave | One small chip |
| Context buttons shown on touch too | Switch and screen-reader users on touch need buttons | Some clutter on phones |
| Gauge numbers on touch via the help sentence for 4 s | Touch has no tooltip | A 4 s line |
| "Menu" becomes "Levels" (it already opens level select) | The word says where it goes; key exists | One catalog key |
| Width floor 320 upright; small phone = width < 360 or height < 600 (so the SE2/3 in Safari is small, floor 24) | "Old to new" phones; the S20 is not small | A 320 layout pass |
| Sideways-phone form with wings + "turn upright" line | "Responsive to different mobile screen forms" | A new form and its tests |
| Sideways form only on touch-only devices, entered under 540 tall and left at 560; crossing it is a flip (reopen, waits on `layout_flip_blocked()`); `UiStyle.form()` replaces the bool | A short desktop window must never say "turn your phone"; the flip and hysteresis rules of 15.25 already work | A device input in `_fit_window()` |
| Sideways base at scale 1 down to 280 tall (was 320) | Keeps the S20 (752x290) at 44 px / 12 px; only the SE 1st gen (~270) scales, to ~0.96 | Tighter wings on 280-320 tall phones |
| Wings give-way: help to one line, tray 56 -> 44 px, combo goals to icons, gaps 8, then the wing scrolls | The shortest sideways phones need a defined order; the board never shrinks for chrome first | One more `LAYOUT_FALLBACKS` branch |
| Board margin as today per form (16 / 6 px compact; 0.45 cell only tall landscape and upright) | Keeps level 25 at 44 px at 960x540, as today | Lost marks have less room at 960x540, as today |
| Context buttons show on selection or when the keyboard cursor rests on an operator | Keyboard players move the cursor without selecting; R / X act on the cursor cell | Buttons appear on cursor moves |
| Par "used" = the peak number of operators on the board in any wave, same for the solution | Reads the same on the board, the result screen and the verifier; moves and turns are free | One counting rule to explain |
| Levels 8-10 keep teaching the Perfect Loop, the Tide's halving of 5+, the edge bonus and Observer-less particles; level 8 gets a cue | Levels 11-25 keep their boards and use all four (level 23 requires the Perfect Loop) | Level 8 is no longer a pure practice level |
| Page colour `#030304`, no `viewport-fit=cover` yet | Safe without inset data | Notch bands are dark, not full-bleed |
| Timer as a level file key | Already parsed and tested | One edit per level |
| No break before wave 1 (a `WaveClock` rule change); Off hides the countdown | Wave 1 has nothing to separate; Off means "I pulse myself" | One rule and its tests; one line |
| Level 21 drops its timer cue | Its subject is gone | A cue |
| Copy texts in Part F | Relief words, true for every input | Catalog churn |
| No device-side holding of the first-win count | Claim check: breaks 15.21/15.28 | L1 measured only by watching |

### Still open for the owner

None of the 13 items remain: all were decided on 2026-12-01 (above). One new
question came out of putting items 2 and 12 together. It blocks nothing in
this programme:

| # | Question | Recommendation |
|---|---|---|
| 14 | On the story's new days (day 2 and later), does level 1 still hold its first countdown until the first placement? | No: a player on day 2 has played; level 1 then runs its day-N seconds from the load. Decide before narrative Phase 4 builds `new_day.gd` |

Settled since the first draft: "12-row levels at 960x540, wings or 40 px"
(they keep 44 px in wings with today's compact margin, B.2).

## 8. Left to the builder

- Exact gaps, the wings' inner order on 3+ tray types, the Pulse word / time
  drop width, and the measured values behind every `~` here.
- The `LAYOUT_FALLBACKS` list, with a reason for each entry.
- New icon for Notes in `HudIcons` (strokes in code, never mirrored if it
  means time).
- The level drafts' numbers, star thresholds and tutorial steps, within E.
- The place of "Not now" in the play data card's row (it must be the same
  size as the other three buttons; focus and Escape are fixed on it).
- How the new-day seconds (narrative A.8) round to whole seconds; that is
  narrative Phase 4's builder, not this programme.

## Appendix — Draft spec texts

New rulings go after 15.33. Each amended ruling also gets a dated bullet
("**Amendment (2026-11-30): ...**") pointing here.

### 15.34 The clean board

An addition (2026-11-30, design `2026-11-30-first-run-clean-board-design.md`,
Part B). Overrides 15.16's rail sentences, 15.25's strip and panel, 15.14's
"HUD fit" list, 15.19's rewind placement, 15.29's HUD row and 15.30's pill
place.

Amends 5.3 and 15.14 (owner decided, item 3, 2026-12-01): the per-source
wave chips (`WavePreview`) are gone. The Emitter plates show the counts (15.32)
and the wave readout speaks the whole wave: its accessible description reads
"Next wave: 3 Amplitude circle particles from Emitter 1, moving down; ..." while
planning, "This wave: ..." during the replay and "No more waves." once the level
is over (`WaveIndicator.set_wave_particles()`, `next_wave_spoken()`). The
tutorial's `wave` point highlights the readout. Nothing about the wave is lost
to a keyboard or screen-reader player.

The board screen has no side panel, strip or panel box. A header (level line;
count line with wave readout and pips, score, three star marks with written
targets, the Observers readout, combo goals where the level asks for them;
one help sentence of at most two lines) sits above a thin board-wide gauge
over the board; one control row (tray, Rewind and To wave 1, Hint, Tutorial,
Restart, Notes when present, Pulse with the countdown) sits under it; Levels
is top left, the flag and Settings top right; a key line built from the
bindings sits at the bottom edge except on touch. Turn and Remove are 44 px
buttons beside the selected operator. When the stacked form would put the
cell under the level's floor and the side form gives a larger cell, the header
and the controls move to the two sides ("wings"). One pure plan decides every
size. Every readout the panel had stays reachable by keyboard and spoken in
full. The wave list leaves the screen; the Emitter
plates (15.32) show the counts and the wave readout speaks the whole next wave
(amends 5.3 and 15.14). From level 2 the count line also shows par (15.38).

### 15.35 Phones, old to new

An addition (2026-11-30, Part C). Amends 15.16 and 15.25.

The reference devices are the table in Part C.1, sized by the browser's
visible area with its bars shown, and include the Galaxy S20 (about 360x664 /
360x712 upright, 752x290 sideways) and the iPhone 13 (390x664 upright,
750x340 sideways). Upright windows are laid out at their own size from 320x540
(was 360x560). A landscape window under 540 points tall on a touch-only
device is a sideways phone (left again at 560 tall; entering or leaving it is
a flip as in 15.25; a short desktop window stays landscape): it is laid out
at its own size down to 280 tall, in the wings arrangement, and offers "Turn your phone upright for a bigger board." when the cell falls
under the level's floor (once per visit of a level, key-free, ended by any
board action); the orientation is never locked. A board whose rows do not fit
at 24 px there takes the cell that fits, never below 22 px unless the width
binds (amended 2026-12-01; a board too wide between the wings keeps the
width's cell). Only the board screen uses the sideways size; the menus keep the
landscape base until they get their own sideways layout. Below 280 tall it
scales evenly; the iPhone SE 1st gen held sideways (~270) is the one named
case under 44 px targets and 12 px text. A phone is "small"
(cell floor 24) when it is under 360 wide or 600 tall. The page behind the
canvas is the stage's colour; the canvas stays inside the safe area.

### 15.36 A countdown on every level (as proposed here; from level 14 since 2026-12-17, see Part D's amendment)

An addition (2026-11-30, Part D; values decided by the owner 2026-12-01).
Overrides 5.1's "unlimited time", 15.12's
"auto-pulse is for World 5 and, at most, the end of World 4", and 15.14's
amendment of 2026-11-28. Amends narrative A.8 (below).

Every level has a wave countdown: 60 s on levels 1-5, 55 on 6-10, 50 on
11-15, 45 on 16-20, and 90, 85, 80, 70 and 60 s on levels 21, 22, 23, 24 and
25, at the Standard setting. Pulse can be pressed at any time; at 0:00 the pulse fires by
itself. Wave 1 starts with no break; the 2 s break stays before every later
wave. The countdown is on the Pulse button (the time and a line that
drains), with a warning shape in the last 10 s, a held state, a whole-second
step under reduced motion and an outlined track in high contrast. The
"Auto-pulse timer" setting keeps Standard, Long x2, Very long x4 and Off; Off
removes the countdown. On level 1 only, wave 1's countdown starts at the
first placement; until then the clock is held. Level 21 no longer
introduces the timer.

### Narrative A.8 — the new days (amendment)

An amendment (2026-12-01, owner decided, item 12) to
`2026-11-20-narrative-design.md` A.8 "The new days" (`:154-160`), its
comparison row (`:305`) and Phase 4 (`:456-461`).

Every level already has a countdown on day 1 (15.36), so the new days no
longer bring the timer; they shorten it. The 15.36 table is the day-1 table.
On day N each level's seconds are its day-1 seconds x 0.85 per day after day
1 (0.85^(N-1)), never under 30 s. The player's "Auto-pulse timer" setting
still applies on top, Off included, because accessibility settings outrank
difficulty. This replaces "day 2 uses World 5's schedule (180 s -> 120 s);
each later day multiplies it by 0.85, floor 60 s", and Phase 4's
`new_day.gd` takes each level's own seconds instead of using World 5's
schedule for levels that have none.

### 15.37 First run

An addition (2026-11-30, Part A). Amends 15.21 and 15.22.

On a save with no star, the creator splash's Continue opens level 1, not the
title. The title, its play data question and its language bar are first shown
after level 1. Nothing is sent before the player answers; the first win of a player routed this way is not counted. A player with no star
is routed to level 1 on every launch. 15.30's tutorial rule is unchanged
for this start. 15.22's sentence on the language bar's
first show and the question "on the first launch, over the open bar" now
reads "on the first title of a launch". The play data card gains a fourth
button of the same size, "Not now", which has the focus and answers Escape
(Escape was Level counts only). "Not now" stores nothing but its own counter;
sharing stays off and nothing is sent. The card asks again on the next
launch, at most twice; after that the question is only in Settings, Progress
(amends 15.21, where the question never returned). The attempt number is game
state, counted on every finish, also before the answer (amends 15.21).

### 15.38 Levels 1-10

An addition (2026-11-30, Part E). Amends section 7, 15.30's cue list and the
simpler-start design's level table.

Levels 1-10 teach one idea each on boards of 3x3 to 6x6 (table in Part E):
Kin, facing, merging, one type per Observer, the cap and Rewind, Tide, the
Overlord end, the Perfect Loop and the Tide's halving of density 5 or more,
the Basis end and the Equilibrium edge bonus, then a practice level with a
type that has no Observer. From level 2 the obvious move
is wrong and the path preview shows why before the pulse; no two stored
solutions share a shape. Level 1 has one wave. `allow_static` stays on 1-3,
`"entropy": null` on 1-6. Cue levels are 1-9, 11, 14, 16, 17, 19 and
21 (21 leaves the list in release 4, 15.36). From
level 2 the header shows par (operators used and the
stored solution's count, each the most operators on the board at once in any
wave); stars stay score-based, and a level that shows par sets its 3-star
score above the solution's score less 50 (amends 15.5). Level 1 stays 3x3
at the 104 px cell cap. A save from before these levels keeps its stars and
progress; the tutorial flags of levels 1-10 are reset once.

Par is display only: no rule, score, star, sound, action-log event or play
data field reads it. The chip ("Kin 2 · best 1"; the level's one operator
type by its display name, "Operators" on a level that offers two or more)
sits in the count line where the other parts leave room (at the end, or
after an earlier part): where there is too little it drops the name ("2 ·
best 1"), then the words ("2/1"). It never adds a header line (Task 24
ruling): where the other parts fill one whole line, the chip is put away
at that size, hidden and no Tab stop, and the result screen's Summary still
gives the count (upright tablets and font 2.0; never a phone at font 1.0;
each case pinned in `test_hud_layout_smoke` `PAR_CHIP_AWAY`). Its accessible name and tooltip are always the whole sentence
("2 operators used; the best solution uses 1."), and it is a Tab stop in the
count line's drawn order, before the combo goals. "Used" is the peak so far: the finished waves' peaks and the
most on the board in the wave being planned; a move or a turn costs nothing,
an operator placed and removed still counts, and a rewind gives back the
count of the wave it returns to. The result screen's Summary adds "You used
2; best is 2." and never names a cell, place or direction of the solution.
`verify_levels.gd` warns when a level 2-10 sets its 3-star score at or under
the solution's score less 50; on levels 11-25, whose stars this programme
does not change, it prints the same gap as a note (raising them is the
owner's call).

**Amendment (2026-11-30) to 15.5:** the scoring formula and the star
thresholds' meaning are unchanged. A level that shows par (from level 2)
should set `3_star` above the stored solution's score less 50, so that three
stars and matching par come together; `verify_levels.gd` checks it (a warning
on levels 2-10, the levels that show par and were rebuilt, a note on
11-25; see 15.38).

**Amendment (2026-12-01, owner: "do the patch to the stars to fit the
score"): stars fit par on levels 2-25.** Levels 11-25 keep their boards and
solutions, but their `3_star` is raised where it sat at or under the stored
solution's score less 50 (14 levels: 11-16 and 18-25; level 17 already fit):
it is now the stored solution's score rounded down to 10. `1_star` and
`2_star` are unchanged (no `2_star` reached the new `3_star`). The
verifier's par check is a warning on every level that shows par (2-25), the
note on 11-25 is gone, and a full `verify_levels.gd` run prints no par
warning. Where the text above says "a note on 11-25" or "whose stars this
programme does not change", this amendment replaces it. Build 0.36.1.

### 15.39 Words of relief

An addition (2026-11-30, Part F). Amends 15.11 and 15.16.

Text that ends a try or refuses a move names what happened and the next step,
never blame. The result tab is "What happened", its entries are notes, the
missed pattern is "A pattern to try", the retry is "Retry with notes on the
board", an unfinished level is "Not yet", and a refusal says how to go on.
"Lost" stays a particle term only.
