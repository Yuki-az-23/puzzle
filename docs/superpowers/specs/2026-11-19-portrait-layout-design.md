# Portrait layout for phones held upright — design

Asked by the user after testing on an iPhone (2026-11-19): the game must work
with the phone held upright, "Game Boy" style, the board on top and the
controls under it. Decided by the user: a real portrait layout (not a "turn
your phone" prompt), and wide boards get smaller squares in portrait.

## Why

Testers open `equilibrium.solorpunk.com/play/` in a phone browser and hold
the phone upright. Today the game has no portrait layout: `UiStyle.content_base_size()`
always returns a 16:9 base (at least 960x540), so a 390x844 phone gets a
960-wide landscape layout on a 960x2077 canvas, drawn at about 0.41x. Text
shows at about 5 CSS px, 44 px buttons at about 18 CSS px, the HUD rail sits
on the right of a mostly empty screen. Every fit test still passes, because
the tests measure logical pixels, never what the player sees.

## Goals

- Held upright, every screen is laid out at the phone's own width, so the
  game's 44 px targets and 12 px text are 44 and 12 CSS px on the phone.
- The board screen: board on top, full width; controls at the bottom, in thumb
  reach; the info the player needs while planning stays visible.
- Every level is playable upright (levels 13-25 with smaller squares).
- Turning the phone mid-game keeps the game: wave, placed operators, timers,
  tutorial step, open result tab.
- Keyboard, screen reader, high contrast, reduced motion, font scale
  0.8-2.0, the six languages and right to left all keep working upright.

## Non-goals

- No change to the landscape layouts (1280x720 and compact 960x540 stay as
  they are, and their tests keep passing unchanged).
- No native iOS/Android export, no new gestures, no board zoom or pan.
- No change to levels, rules, the simulation or the save format.

## Anti-goals (a failure even if it "works")

- Text under 12 px or targets under 44 px as seen on the phone (squares on
  wide boards are the one agreed exception, see below).
- A portrait layout that is the landscape one squeezed (a rail beside a
  390 px board).
- Losing the player's wave, operators or timer on a rotation, or a layout
  that flickers between forms while Safari's toolbar slides in and out.

## Approaches

**Logical width** (my call; the user handed over the how).
- (chosen) **Portrait base = the phone's own width.** Upright, Main lays the
  game out at the window's width in points, so 1 logical px = 1 CSS px.
  Every screen gets a portrait form. Largest piece of work: every screen and
  every fit test.
- Portrait only on the board screen, menus left as today: the menus would stay
  at 5 px text. Rejected.
- A middle logical width (about 540) for all screens: less rework, but every
  44 px target shows at about 32 CSS px and 12 px text at about 9. Breaks the
  game's own minimums. Rejected.

**Rotation mid-game** (my call).
- (chosen) **Reopen the screen** through the mechanism a language change
  already uses (`Main._reload_for_language()`, `reload_params()`, the board's
  resume state). It is tested end to end (also mid-replay and on the end
  banner), and it lets each screen build its portrait or landscape tree once.
- Re-arrange the live node tree on resize: no reload, but every screen needs
  two layouts that can switch both ways at any moment, a larger test surface,
  and the rail/panel move breaks focus and popups. Rejected.

**Wide boards** (decided by the user): **smaller squares**. Upright at 390
points, levels 1-12 keep squares of 44 px or more; levels 13-17 (9 wide) get
about 39 px, 18-22 (10 wide) about 35, 23-25 (12 wide) about 31. The rejected
option was a "turn your phone" prompt on those levels.

## What changes

### 1. Orientation and the base size (`UiStyle`, `Main`)

- New `UiStyle.is_portrait(view)`. A window is portrait when its height is at
  least 1.15x its width; it returns to landscape when its width is at least
  its height; in between it keeps the current form (hysteresis, so a near-square
  desktop window or Safari's toolbar cannot flip it back and forth). Main keeps
  the current form; the pure function takes it as an argument.
- `content_base_size()` gets a portrait branch (the landscape branch is
  unchanged):
  - width in points from 360 to 600: the window itself at scale 1;
  - narrower than 360 or shorter than 560: scaled down uniformly so the
    logical size is at least 360x560 (like landscape below 960x540 today);
  - wider than 600 (a tablet upright): scaled up from a 600-wide base.
- `is_compact(view)` is true in portrait too (small gaps, 44 px primary
  buttons). Code that builds a different structure asks `is_portrait()`.
- Main reopens the current screen when the form flips (not on every resize):
  a generalised `_reload_for_layout()` beside `_reload_for_language()`, same
  `reload_params()` contract, plus the screen's focus put back on its default
  control. A height change alone (Safari's toolbar) only re-fits.
- **A flip waits** (my call) while the board is replaying a turn or shows its
  end banner: a rotation is often an accident, and reloading there would skip
  the replay (`skip_replay()`). Until the replay and banner are over, the
  base keeps the old form and only re-fits; then the flip happens. A flip
  also waits while a pointer press (tap, hold, drag, rewind hold) is down.
- **What a flip keeps** (my call): everything the board's resume state keeps
  today (waves, layouts, timers, hint marks, mistake markers), plus the open
  tutorial and its step (new in the resume state; a resumed board still does
  not open a closed tutorial), the result screen's open tab (a new
  `reload_params()` there), the Settings tab (already remembered for the
  session) and the title's play data question (it is shown again until it is
  answered). Short-lived things close: an open confirmation, the hint panel,
  the HUD language popup, flipped mistake cards. Focus goes to the screen's
  default control.
- The Web preset's PWA orientation goes from landscape to "any"
  (`progressive_web_app/orientation`); `test_web_preset.gd` checks it.

### 2. The board screen

Sketch at 390x664 (an iPhone 14's page area in Safari, both bars shown):

```
┌────────────────────────────┐
│ Level 10: …   ★★☆ 120  [🇬🇧]│  info strip: title, score/stars, flag
│ WAVE 2 of 5 ●●○○○   ⏱ 0:41  │  wave readout + timer
│ ▕═══════◆════▏ chaos        │  gauge as a thin bar (levels 7+)
├────────────────────────────┤
│                            │
│           BOARD            │  full width, square cells
│        (8x8: 46 px)        │
│                            │
├────────────────────────────┤
│ Kin selected. Tap again …  │  status line, 2 lines max
│ [+ x1][- x0][* x0][/ x0]   │  tray
│ [Rotate] [Remove] [«][|«]  │  edit row with rewind
│ [Hint][Restart][Menu][⚙] [ PULSE ] │ (builder arranges these two rows)
└────────────────────────────┘
```

- The HUD gets a portrait form: an **info strip** above the board and a
  **control panel** below it, both full width. The board sits between them
  and takes all the room that is left; cell size stays
  `floor(min(width / cols, height / rows))`, so the width limits wide boards.
- When room is short, things give way in this order (my call, after the
  builder check):
  1. *Superseded on 2026-11-21 (spec 15.25, amendment):* ~~The info strip
     shrinks to two lines (level and wave) and scrolls inside itself for the
     rest (score detail, wave preview, collector rows, combo goals).~~ At
     font scale 1.0 the info strip shows all of itself, and the board gives
     way instead: cells down to 44 px on levels 1-12 and 28 px on all levels
     at 390x664 and larger phones, 24 px (`PORTRAIT_MIN_CELL`) on phones
     smaller than 375x640. Only where the whole strip would push the cell
     under that floor do its last lines scroll inside it (measured list in
     the spec amendment). Its order: the level line over the wave readout
     with the language button beside both, then a flow of the wave list, the
     score with its star marks, the thin gauge, the combo goals and the
     Observers' rows.
  2. The board gets narrower than the screen: cell size is
     `floor(min(width / cols, height / rows))` as today, with a portrait
     floor of 24 px.
  3. Only at font scales above 1.0, if the board at 24 px, the two info lines
     and the control panel still do not fit, the whole board screen scrolls
     vertically as one page (spec 15.16 forbids a page scroll only at font
     scale 1.0). Pulse and the tray are never inside a region that scrolls
     on its own.
  The control panel keeps every control (its rows may wrap). The status line
  (the sketch's line under the board) is part of the control panel and always
  visible; it wraps to two lines and is then cut with "…" as in compact.
  Required at font scale 1.0: no page scroll at 360x560 and up; cells at
  least 44 px on levels 1-12 and at least 28 px on all levels at 390x664.
- The gauge (levels 7+) gets a portrait form: one thin horizontal bar with the
  prediction diamond and the "more order / more chaos" arrow, not the 82 px
  block. Same announcements.
- Pulse is the largest button and sits bottom right (bottom left in right to
  left), within thumb reach. Menu and Settings both stay (spec 15.16).
- Everything tied to the rail moves: `Hud.reserved_width_for()` becomes a
  reserved rect (top and bottom in portrait), used by `_layout()`, the
  tutorial's margin and the hint overlay (`_tell_hint_board()`).
- Overlays: the banner goes over the board (not below it, where the control
  panel is); the dialog is `view.x - 32` wide at most; the tutorial panel may
  cover the control panel (as compact already allows); the HUD language popup
  opens above its flag when there is no room below.
- The board stays pinned left to right; the vertical split is not mirrored;
  rows inside the control panel mirror as today.
- Touch thresholds (`DRAG_THRESHOLD` 20, `TAP_SLOP` 10) are logical px; upright
  they become real CSS px. The builder checks drag and hold on 31 px squares
  and changes them only with a reason.

### 3. Menus

- **Splash:** already stacks when the window is tall; gets real portrait tests.
- **Title:** the menu is `min(360, room)` wide; the iPhone browser note
  stacks its button under its text; the language bar fits (6 x 44 + gaps).
  The 960x540 font 2.0 check for the side-by-side menu row stays landscape
  only.
- **Play data question:** its body scrolls inside the panel when it does not
  fit (font scale 2.0).
- **Level select:** as many card columns per world as fit (2 at 390). Up/Down
  walk the visual rows inside a world and then into the next world; Left/Right
  as today; right to left mirrored.
- **Settings:** side margins 16; a row that does not fit puts its control
  under its text, full width; the tab bar wraps to two lines of three
  (amended 2026-12-29: for the keys it is one row however it is drawn, as its
  spoken help says: Left/Right walk all the tabs, Down enters the page, Up
  reaches Back); confirmations stack their two buttons
  (Confirm on top). The Controls tab is hidden on touch phones already.
- **Result screen:** stacked: the outcome (heading, stars, score) on top,
  never scrolling; the tabs and their scrolling page under it; the buttons
  in the footer, the main one full width, the others two per row.
- **Dialogs and popups:** no fixed width over `view.x - 32`.
- Keyboard rule for every wrapped row: Up/Down move to the visual line above
  or below, Left/Right along the line (today wrapped rows only link
  Left/Right).

### 4. Spec and docs

- New spec ruling **15.25 Portrait layout** (this design, short). 15.16's
  "HUD stays a right-hand rail" becomes "in landscape".
- The visual style doc gets section 7.2, Portrait, with the sketch and sizes.
- CLAUDE.md: the portrait helpers, the reload on rotation, the new test
  sizes. `config/version` goes to 0.25.0.

## Checks (what "fits" means upright)

Portrait sizes: **390x664** (iPhone page area in Safari), **360x560** (the
floor), **430x740** (a large phone), and 768x1024 (a tablet upright, scaled
from 600).

- At font scale 1.0 no screen scrolls as a page; only the regions spec 15.16
  lists, plus the portrait info strip, scroll inside themselves.
- At font scales 0.8-2.0: no clipped text, no horizontal scroll; at 2.0 the
  board and every control stay on screen.
- Targets at least 44 px and text at least 12 px in logical px, which upright
  equals CSS px. Cells: at least 44 on levels 1-12 at 390 wide; the others as
  the width allows, never under 28 px at 390 wide.
- Every level and every tutorial step at 390x664 and 360x560
  (`test_hud_layout_smoke.gd` gets a portrait pass with board-above-controls
  assertions instead of "grid left of the rail"); `shots.gd` runs clean at
  `--size 390x664` and `--size 360x560`, also with `--touch`, `--lang he` and
  both contrast modes (`rail_row()` gets a portrait rule); the menus,
  settings, result, language, touch and splash smoke tests get a portrait pass;
  `i18n_pseudo.gd -- --size 390x664` exits 0.
- A rotation test: flip landscape -> portrait -> landscape mid-wave, on the
  result screen, in Settings, during a tutorial step: same wave, operators,
  timer, tab, step; a rotation during a replay or the end banner waits for
  its end and skips nothing; no flip from a height change alone.
- `test_ui_style.gd`: the portrait branch of `content_base_size()` and the
  hysteresis of `is_portrait()`; the landscape cases unchanged.
- After deploy, in phone emulation (390x844, touch): play level 1 upright,
  rotate, play on. A real iPhone check by the tester.

## Left to the builder

- The exact arrangement of the control panel's rows and the info strip's
  lines, within the priorities above, and how the thin gauge is drawn (from
  existing tokens).
- How the HUD builds its portrait form (a second container tree or the same
  nodes in different containers), as long as rotation goes through the reload.
- Whether the touch thresholds need new values (with a test showing why).
- The order of work. All of it ships together in one update, because a
  portrait base with landscape menus would overflow.
