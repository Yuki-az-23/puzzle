# Release notes: the first world (build 0.42.0)

For the owner. Branch `first-world`, 2026-12-18: one commit on that branch,
not pushed, not merged into master, not deployed.

The design is `docs/superpowers/specs/2026-12-17-first-world-design.md`.
The rules are spec 15.41 in `docs/superpowers/specs/2026-05-14-operator-matrix-design.md`.
The plan is `docs/superpowers/plans/2026-12-17-first-world.md`.

## 1. Deploy order

Deploying is your step. No script deploys anything.

1. **The server first** (Railway, `services/equilibrium-api`).
   - On start it runs migration `008_levels_64.sql`. It lets a level count
     name levels 1-64 (before: 1-55).
   - The request schemas accept level 1-64 (`LEVEL_COUNT` 64 in `src/app.js`).
   - The schemas accept the new remove word `cycle` (the tap after up clears a
     piece).
   - Why first: the old server refuses a 0.42.0 count or attempt on levels
     56-64, and a Detailed attempt whose action log holds a "Cell cleared."
     remove. The game drops a refused attempt for good, so that play data
     would be lost.
   - Check: the deploy log says `migrations applied: 008_levels_64.sql` once,
     then `database schema up to date`.
2. **The screen-reader gate, before the site** (your hands, on the export).
   - Export the game (`$GODOT --headless --path . --export-release "Web"
     build/web/index.html`) and serve `build/web/` locally.
   - Run the three checks of section 4 with a real screen reader (VoiceOver
     with Safari, or NVDA with Firefox): on level 1 the ready Observer's
     announcement says how to fire; Enter on the Observer fires; P fires.
   - **Hold the site deploy if Enter on the Observer does not fire.** Levels
     1-13 have no Pulse button any more, so for a screen-reader player Enter
     on the Observer (or P) is the only way to send the pulse. Keep 0.41.1
     live until it works.
3. **Then the site and the game together** (Cloudflare Worker, `deploy/site`).
   - Run `bash deploy/site/scripts/build-site.sh` (or `npm run build` in
     `deploy/site`). It exports the game again into `deploy/site/dist/play/`.
     The `dist/` folder there now is stale (an older build).
   - Then `npx wrangler deploy` in `deploy/site`, as in `deploy/site/README.md`
     ("Deploy", steps 3, 5 and 6).
   - The landing page changes with it: it says 64 levels, that each
     Observer needs exactly its number, that the gauge comes from level 35,
     and that the pulse is fired by tapping an Observer.

The build number is `0.42.0` (`project.godot`). Each queued attempt keeps the
build that played it, so old 55-level attempts still go out under their own
numbering.

### If something goes wrong

- **Fix forward only.** Once 0.42.0 has been served, never redeploy an older
  game dist (no `wrangler rollback` past it). 0.42.0 renumbers every save one
  way (version 5, 64 levels); an older build reads such a save as its own,
  under the wrong level numbers, and keeps writing it that way, so a later
  0.42.x cannot repair it.
- **Keep the server at this version or newer** while any 0.42.0 client can
  send. An older server refuses levels 56-64 and the remove word `cycle`,
  and the game drops a refused attempt for good.
- **Migration 008 is additive** (it only widens the level check to 1-64). It
  can stay if the server code alone is ever rolled back.
- Optional: take a Railway Postgres backup before step 1.

## 2. What changed for a player

- **64 levels.** Level 1 First Pulse stays first. Nine new boards follow it
  (2-10). Every old level from 2 on moved up by 9 (old 2 is now 11, old 55 is
  now 64).
- **The first stretch, levels 2-10.** Nine small boards, Kin only, one wave
  each, no clock, no gauge, no score line. Each teaches one thing with a
  "New: ..." line: turning, clearing after up, a Barrier, exactly the number,
  adding two streams, a tight stock, two Observers, a bigger board, and fewer
  is better.
- **Stars by fewest pieces on 1-10.** 3 stars for the best count, 2 for one
  piece more, 1 for any other win. The checker proves the best count cannot be
  beaten. The score is still kept and sent, but never shown there. The best
  count chip ("Kin 2 · best 1") shows only after the level's first win.
- **No Pulse button on 1-13.** The player taps the Observer (or presses Enter
  on it) to send the pulse. P still pulses everywhere.
- **The tap cycle, on every level.** A tap on an empty cell places a piece
  facing right. Each tap turns it clockwise: right, down, left, up. The tap
  after up takes it away ("Cell cleared."). There is no select step. A drag
  still moves a piece and a hold still removes it. R turns and wraps from up
  to right without clearing.
- **Exactly the number, on every level.** An Observer wins only with exactly
  its number. Too few and too many both miss. A wave that puts an Observer
  over its number ends the try in that wave. "Too many" looks calm, never red.
  On 22 later levels (38-64) an Observer's number was raised to what its
  stored solution delivers; their redesign is the next project.
- **Forecast and ready.** While planning, each Observer shows what it will
  hold after the pulse (a faint arc and count; a spill when it would be too
  many). When the whole board would win, the Observers show a play triangle
  and breathe, and the line says "Now tap the Observer."
- **A miss keeps the pieces (1-10).** A try that does not win shows its end
  banner, then the board plans again with the same pieces. The line says how
  it missed: "0 of 2: 2 short. Change the board, then tap the Observer." No
  result screen; only a win goes there. A tap on the Observer of an empty
  board says "Place a Kin first." and fires nothing.
- **The waves step, levels 11-13.** More than one wave, still no clock. Level
  11's line: "New: each wave comes from elsewhere."
- **The clock from level 14.** Level 14 On the Clock is the first countdown
  ("New: each wave has a clock."). Its wave 1 clock starts at the first
  placement. With the timer set to Off it says "New: Pulse sends each wave."
- **Returning testers** are led once to the first level of 2-10 they have no
  star on: the title's Play button and the splash's Continue go there, with a
  subline like "Level 2 · Downstream". It stops when 2-10 all have a star, or
  when they pick a level in level select.
- **Old saves** move to the new numbers once. Stars, best scores and reach are
  kept. Levels 2-10 open below the reach. The tutorial facts of 11 and 14 are
  forgotten, so their new lines and tutorials show.
- **Seven languages.** Every new text is in all six translations. They are
  drafts; a native speaker has not checked them.

## 3. Calls made under "finish the task"

The owner accepted all of them on 2026-12-20 (the 6.5 s demo cap, level
14's Off texts and design section 7 by name).

You asked to finish without stopping for questions. These are the calls that
would have been your questions. Each is small and easy to reverse.

1. **Teaching on 2-10 (Q1, option a).** Levels 2-10 open straight onto the
   board with their "New:" line: no tutorial and no demo on the first visit.
   After two misses in one visit, the board plays the demo once. (The other
   option: the tutorial and the demo on every first visit.) Lives in
   `TutorialPolicy`.
2. **No "Try again" button.** After a miss the board itself is the try again.
3. **Ready means the whole board wins.** An exact Observer beside a short one
   looks full but calm, with no triangle. Ready shows on every level, and
   Pulse's halo lights with it where Pulse shows.
4. **Waiting Observers (57-59): a fed one never gains a mark, and losing one
   never makes it ask for less than it holds.** A fed
   Observer never gains a mark: its marks fall to
   `max(marks - 1, min(marks, delivered - required))`, so an Observer fed
   past its need stays over and the try ends.
5. **The best-count chip on 1-10 shows only after the first win.**
6. **The first-stretch lead for returning testers** (above).
7. **Demos play the best line.** There is no second stored line, so a star
   after a demo can be 3.
8. **Board 3 (Full Circle)** has one Kin, a stock of 1 and two Emitters. The
   nearer stream sends too few. The taught way to try the other one is the
   tap past up (it takes the Kin away); a drag or a hold also works, and the
   demo after two misses shows the drag (FollowPlan prefers a move to a clear
   and a place). The lines after the first placement and the out-of-stock
   refusal now say the clear ("Tap it to turn; after up, a tap takes it
   away.", "No Kin left. After up, a tap takes one away."). Two earlier
   versions of the board were tried and dropped.
9. **Level 14 at timer Off** uses its own cue and intro ("New: Pulse sends
   each wave."), and its tutorial shows only the steps for that mode
   (`"cue_timer_off"`, `"intro_timer_off"`, a step's `"timer"` key).
10. **The demo's length cap** (`FollowPlan.MAX_SEC`) went from 6.0 to 6.5 s,
    so level 45 wave 3 (6.31 s) keeps your `MIN_TEMPO` 0.6. The clock is held
    while the demo plays, so the player loses no time.
11. **The P key on an empty board of 1-10** is refused like the Observer tap
    ("Place a Kin first."); 1-10 show no Pulse button. The countdown never
    does this.
12. **Level 1 has no countdown** (`"auto_pulse": null`, like 2-13), as the
    spec says.
13. **The stored lines of 1-13 place facing right only** (the verifier's
    `RIGHT_ONLY_LAST` is 13: level 14's stored line places facing down).
14. **Only a 3-star win is found on ten later levels.** After the quick fix
    of the exact rule (an Observer's number raised to its stored line's
    delivery on 22 levels), the spoilt-play search finds no 1- or 2-star win
    on 41, 44, 45, 46, 48, 50, 53, 59, 61 and 64. Near-misses that used to
    earn a star there now miss. Their redesign is the next project.
15. **Level 14 brings Rotate too.** The Off cue says "New: Pulse sends each
    wave." because Pulse is the new thing at Off, but the Rotate button (and
    the par chip of score levels) also first appear on 14, at every timer
    setting, without a line of their own (R still turns; the tap cycle is
    taught on 2-3).

The design's section 7 lists the rest of my calls ("My calls"; calls 2-7
above are six of them); read them there.

## 4. Not checked yet

- **Screen reader on the web build.** Closed by the owner on 2026-12-20 on
  the browser check below; 0.42.0 went live that day. Nobody has run VoiceOver on the 0.42.0
  web export. Three things to check by hand: on level 1, the ready Observer's
  announcement says how to fire; Enter on the Observer fires; P fires. The
  spoken texts and the Enter path are covered by tests, but not a real screen
  reader.
  - **Checked in a browser on 2026-12-18 (no screen reader).** The 0.42.0 web
    export, served locally, played by keyboard alone. Everything the game
    sent to the page's live region was recorded. Levels 1 and 2 were won and
    level 2 was missed once.
  - **Works, in the words the page received:**
    - The tap cycle by Enter: "Kin facing down." ... "Cell cleared.".
    - "Ready: tap the Observer, or press Enter on it."
    - Enter on the Observer fires the pulse, and P fires on a ready board.
    - P on an empty board: "Place a Kin first."
    - A miss: "Not yet. Observer 1 got 0 of 3.", then "0 of 3: 3 short.
      Change the board, then tap the Observer."
    - With no Kin left: "No Kin left. After up, a tap takes one away. Press X
      on a placed Kin to take it back."
    - A pieces win: "Level complete. Level 2: Downstream. 3 of 3 stars.
      Nothing to note." The Summary shows "You used 1; best is 1." and no
      "What happened" tab.
    - Each line goes out with the game's language. The page root is an
      "application", so keys reach the game.
  - **Still for a person:** whether VoiceOver actually speaks these lines,
    and none is dropped when two come close together.
  - **Found, not new (master behaves the same):**
    - Moving the cursor between cells says nothing on the web. The add-on
      (godot-aria) mirrors buttons, ranges and labels, not grid cells, so a
      blind web player hears no cell names while moving. On the desktop,
      Godot reads the cells' names.
    - On the result screen the page lists Retry and Level select twice.
      `level_complete.gd` `_arrange_buttons()` moves the buttons with
      `remove_child` / `add_child` instead of `AriaSupport.move_subtree()`.
    - Neither blocks this release: 0.41.1 has both.
- **The follow-me marks on small cells, in Hebrew and on touch: checked
  2026-12-18.**
  - What was shot: `screens/shots.gd`'s `board_follow` and
    `board_follow_move` (level 14) on touch, both contrast modes, font 1.0
    and 2.0. Sizes: 320x460, and in Hebrew 360x560.
  - Fit: all 16 states fit, short by 0.
  - At font 1.0 the frame, the ghost, the dashed target and the guide line
    read well. Hebrew mirrors the HUD and keeps the board left to right.
  - At font 2.0 on these phones the board sits at its 24-point least and the
    page scrolls (the planned give-way). The marks still draw, but small.
  - **One problem, not new:** in wave 2 the round Turn button, about 88
    points at font 2.0, has no free side beside the selected Kin. So it sits
    over the board and hides the Observer and the slide's target cell.
    - Why: the last Kin placed in wave 1 stays selected into wave 2.
    - This is the old context-button rule (0.41.1 has it). It shows only at
      the largest font on the smallest phones.
    - A small fix if you want one: hide Turn and Remove while the follow-me
      marks show on a board whose cells are under 44 points, or clear the
      selection when a new wave's planning starts.
- **Real phones.** Every phone size was laid out and measured in the headless
  tool, not on a device.
- **Real players.** Nobody outside the build has played the first stretch.
- **Translations.** All six are drafts. Some new lines in ru, uk, pl, he and
  rm need a native check (the "on one" lines, and the Hebrew "ב%s").

## 5. Reading play data after this build

`/admin/levels` and `/admin/testers` mix level numbers from different builds
(this was so before this build too). Level 11 of 0.42.0 is level 2 of 0.41.x.
Read them per build, with SQL on `build`; `/admin/counts?build=0.42.0` keeps
the builds apart.

`pulses_to_first_win` (the public totals and the measures export) is now
counted per tester, build and level, so a level number of one build never
adds to another build's first win. Ship this server before the first month
is summed (2027-03-01 at the earliest); a summed row cannot be split again.

## 6. Small things left

The deferred minor points of every task are in
`.superpowers/sdd/2026-12-17-first-world/progress.md` (the "minor (deferred)"
lines). The final whole-branch review sorts them.
