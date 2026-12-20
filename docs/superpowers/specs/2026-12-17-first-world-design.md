# The first world: a first stretch you can solve

Status: draft for the owner's approval, 2026-12-17. Nothing is built yet.
Project 1 of 2 from the onboarding brainstorm of 2026-12-16. Project 2 ("the
climb after it") is outlined in the appendix and is out of scope here.

Sources:
- The owner's answers in the brainstorm.
- The play data on the server: 8 testers, 61 tries, 48 of them with layouts.
- A reading of all 42 puzzles on puzzle-pipes.com, the owner's reference.
- A code map of every touchpoint: six readers plus one completeness critic. Its raw output is in this session's scratchpad.

Spec sections cited as "15.x" are in
`docs/superpowers/specs/2026-05-14-operator-matrix-design.md`. Level numbers
are today's (1-55) unless a sentence says "new". The new numbering is in
Part A.

## 1. Intent and why

Equilibrium began as a pure routing puzzle, in the spirit of Lumen and of the
pipe puzzles on puzzle-pipes.com: streams of light and sound through
bottlenecks and junctions. It drifted into a game of many verbs:
- placing, turning, moving, removing and rewinding;
- waves and a countdown on every level;
- a score with combos, a chaos gauge, merging, types and caps;
- four operators.

Testers keep pushing pieces around without grasping the purpose. The data
says the leak is staying:
- 7 of 8 testers played under about 4 minutes in all.
- Only about 40% of the non-owner testers ever used all four hand verbs.
- Research on gesture recall: above 85% for 6-9 gestures, about 60% for
  18-22.
- Our level 1 already asks the player to hold 9 things, 2 of which have no
  match on the reference site. Level 20 asks for 20 things.

The owner wants two things:
- **"A little joy of solving"**: an addictive loop where each board is a small,
  clear puzzle you can see yourself solve.
- **A curve that ends up brutal** ("crush their soul"), reached step by step.

The fix is to start where the reference starts. The first stretch of boards
uses only verbs that a puzzle-pipes player already knows:
- place a piece (Light Up);
- turn it (Pipes);
- straight flight (Light Up);
- Barriers (Light Up);
- the Observer's number (Hashi);
- limited stock (Battleships).

Each board has one wave, the result is shown live while you place, and the
goal is a number you hit exactly. Everything else arrives later, one idea at a
time, each named with a "New:" line.

## 2. Goals, non-goals, anti-goals

### Goals
- A new player can solve levels 1-10 using only the hands taught on level 1:
  tap to place, tap to turn, and a tap after up takes the piece away.
- The player sees the result before firing. Each Observer shows what it will
  hold ("2 of 4"), so solving is planning, not trial and error.
- The goal is one number per Observer, hit exactly. Too few and too many both
  miss. This applies to the whole game.
- Stars on the first stretch reward elegance: fewest pieces, against a best
  that the level checker proves minimal.
- Tapping the Observer fires the pulse. It is the end of the stream and the
  natural thing to press, so the first stretch has no Pulse button.
- The game stays whole at every step of delivery (section 6), with every test
  green.

### Non-goals (later, in project 2)
- A redesign of waves, the countdown's place once Pulse is gone, colour as a
  puzzle element, the unmatched rules, stars and score after the first stretch,
  a type menu on a held blank cell, the real redesign of levels 29-55, and the
  theme and music.
- New operators or new rules.

### Anti-goals (a failure even if it works)
- A wall of tutorials or words before the first board. The board should teach;
  words name only the one new thing.
- Red, shaking or blame for a miss. "Too many" is calm, never red. The only
  red stays the refused edge (spec 15.31), and words follow the never-blame list
  (spec 15.39, 15.29).
- Exploring costs stars. Trying a piece and taking it back must never lower a
  rating: stars count the pieces on the board at the tap.
- A first stretch whose "best" is not really the best. The checker must prove
  it, or the 3 stars are a lie.
- A returning player loses progress or stars.

## 3. Constraints

The project's standing rules all hold. These are the ones this design leans
on most:

- **Rules live in the simulation** (`GameSession`). Any rule about exactly full,
  would win, too many or pieces counted at the pulse is decided there. The
  board only asks and replays.
- **Light rules.** No light rises from 0 to full in under `UiStyle.LIGHT_EASE_MIN`
  (0.5 s). Halos and breath are off under reduced motion and in high contrast;
  meaning is never carried by colour alone.
- **Accessibility:**
  - 44 px targets and 12 px text, in every form (landscape, upright, sideways).
  - Every text reaches screen readers. Spoken texts keep their keys (spec 15.23).
  - Every action that is not movement, Confirm or Back has a control on
    screen (spec 15.9). On the first stretch, the Observer cell is that control
    for the pulse.
- **Languages.** Every new or changed text goes through `I18n` into all seven
  languages in the same change. Names come from `Names`. A cue is at most 40
  characters (`CUE_MAX_CHARS`) and starts with "New: ".
- **Tests** never touch the player's save or settings.
- **Play data.** A new action-log kind, word or key changes `ActionLog`,
  `services/equilibrium-api/src/schemas.js` and `measures.js` together. The
  server must accept a value before any build sends it. A change to what is
  sent changes the Detailed wording in every catalog.
- **Deploying** is a human step. The server deploy goes first (Part K).

## 4. Approaches considered

The owner picked approach 2 on 2026-12-16.

1. **Rebuild levels 1-22 in place** as one-wave routing boards.
   - Today's world 1 also teaches merging (10), one type per Observer (15) and
     the cap of 9 (20), and none of those has a match on the site.
   - They would leave world 1, and level 23 onward would build on lessons that
     no longer exist. It only works if project 2 lands in the same release.
2. **A new first stretch before today's levels (chosen).**
   - Nine new one-wave boards come after today's level 1.
   - Today's 2-4, already a wave lesson with no name, become the waves step.
   - Everything after them stays.
   - Cost: every later level number moves up by 9, and old saves get a
     one-time renumbering, as twice before (RENUMBER_V3, V4).
   - It ships on its own, and project 2 then reshapes the climb.
3. **Rebuild the whole early ladder now**: the new first world, then waves,
   merging, types and the cap, each as its own step. This is the most coherent
   result, but it is projects 1 and 2 at once, a much bigger change before
   anyone plays it.

Why 2: adding before the old content keeps every later lesson's
prerequisites, and today's 1-4 become the waves step almost for free.

In every approach:
- The tap cycle, the live fill and the exact rule apply everywhere.
- The first stretch has no Pulse button.
- Later levels keep Pulse and score stars until project 2.

## 5. Parts

### Part A: The level order and renumbering

**New order** (64 levels, Hum grows from 22 to 31; `GameTypes.WORLD_SIZES` =
[31, 13, 6, 9, 5]):

| New | What | From |
|---|---|---|
| 1 | First Pulse | today's 1, kept (its hands and stars change, Parts C and G) |
| 2-10 | **the first stretch**: nine new one-wave boards (Part B) | new |
| 11 | **the waves step**, cue "New: each wave comes from elsewhere." | today's 2 (Next Column) |
| 12-13 | waves practice | today's 3-4 |
| 14 | **the countdown step**, cue "New: each wave has a clock." | today's 5 (Turn), cue and tutorial rewritten |
| 15-64 | as today | today's 6-55, plus 9 |

- **No countdown before the countdown step.** Levels 1-13 set
  `"auto_pulse": null`.
  - Hiding only the drawing would let the countdown fire unseen
    (`WavePacer` reads the level data), which breaks spec 15.12's "shown and
    announced".
  - Spec 15.36's "a countdown on every level" becomes "from the countdown step
    on".
  - The schedule test exempts levels without a countdown.
- **On the countdown step**, wave 1's clock starts at the first edit, as level
  1's does today (the guide hold moves with the countdown; the mechanism is
  the builder's). The once-per-save line "Settings can give more time." then
  first plays there.
- **One offset.** Every number threshold moves up by 9:
  - `TutorialPolicy.FOLLOW_LAST_LEVEL` 19 → 28.
  - `HudReveal` Rotate 5 → 14, ParChip 5 → 14, score 10 → 19, Remove and
    Rewind 20 → 29.
  - `BoardLayout.FLOOR_LAST_EARLY` 37 → 46.
  - `GameBoard.CUE_SUFFIX_FROM` 23 → 32.
  - `CUE_LEVELS` gains 11 and 14 (the 14 teaching levels from 5 on shift by
    9).
  - The level lists in tests.
  - Where a number is the first stretch's own boundary, it is one constant
    (for example `GameTypes.FIRST_STRETCH_LAST = 10`), never a literal.
  - `TutorialPolicy.FIRST_VISIT_PLAIN_LAST` depends on the owner's answer in
    section 7 (Q1).
- **Files.**
  - Rename the files from the top down (55 → 64 first), so no file
    overwrites another.
  - Update each file's `"id"` and `"number"`.
  - The nine new boards go in `world_1/level_02.json` to `level_10.json`.
  - `_design` notes dated before 2026-12-17 keep their old numbers, as before.

### Part B: The first stretch (new levels 2-10)

Each board teaches one idea with the matched verbs only:
- Kin only.
- One wave.
- No gauge (`"entropy": null`), no combos, no waiting Observers.
- Grids from 3x3 to 6x6.
- Stars by fewest pieces (Part G).

Each board's intent (the builder designs the boards; the owner sees them as
pictures before their tutorials are written):

| New | Idea | Intent |
|---|---|---|
| 2 | Facing | The Kin must face down: tap again to turn. |
| 3 | Turning back | The obvious first try faces the wrong way past up, so the player meets "a tap after up takes it away". |
| 4 | Barriers | A Barrier blocks the straight line; two Kins route round it. |
| 5 | The number, exactly | Two Emitters; routing both gives too many. Route only the one that makes the number. |
| 6 | Sum | Two Emitters must both arrive: 1 + 2 = 3. |
| 7 | Tight stock | The obvious route uses three Kins; a shorter route uses two. No Kin serves two streams: that stays today's level 10 lesson (new 19). |
| 8 | Two Observers | Each Observer has its own number; one route feeds one, the other the other. |
| 9 | Bigger board | 5x5 or 6x6; the ideas together. |
| 10 | The first squeeze | Its best uses fewer pieces than any first solution a player finds. This is where "joy" starts turning into "brutal". |

No first-stretch board's stored line uses a Kin that two Emitters' streams reach, and none needs one for its best count. The verifier checks the stored line; the board design keeps sharing from being shorter. A stack from one Emitter merging on a Kin (as on level 1) is allowed.

Every board must pass:
- **The verifier**, adapted:
  - Its stored solution wins.
  - Doing nothing does not win.
  - The static-play check is skipped on one-wave levels: there it is the
    solution itself, which is why level 1 alone carries `allow_static`
    today.
  - The new **fewest-pieces proof** (Part G) holds.
- **The hint follower** (it wins by hints alone).
- **The follow-plan pins** and **the HUD layout matrix**, with at least one
  first-stretch board and one waves-step board added to `CLEAN_LEVELS`,
  `BOARD_LEVELS` and the pseudo-locale states.

Whether the stream that must stay unrouted (board 5) counts as "lost":
- Its particles fly off the board as today, with the lost mark and the lost
  sound.
- On a board that wins, nothing calls that a mistake: no analysis row, and
  the result screen of a win shows stars and pieces only.

### Part C: The hands: the tap cycle (the whole game)

**Tapping (or Enter on the cell):**
- On an **empty cell**, it places the armed type facing right.
- On a **placed piece**, each tap turns it clockwise: right → down → left →
  up.
- The tap after up **takes it away** ("Cell cleared").
- There is no select step. The first tap on any piece turns it. That piece
  becomes the current one, which R, X and the Turn and Remove buttons act on;
  the context buttons show for it as they do for a selected piece today.

**The other gestures stay:**
- **Hold** still removes, as an untaught shortcut. The hold ring still draws
  while a hold runs, because it shows what the press is doing. The status lines
  stop teaching it.
- **Drag** still moves.
- **R and the HUD Turn button** keep wrapping from up to right and never clear,
  so a keyboard player has a turn that cannot take a piece away. X removes.
  The tap stays the taught way, and no guide line offers R for a turn that
  crosses up.

**Placing:**
- A placement always faces right. The remembered placement direction
  (`_place_dir = op.dir`, `game_board.gd:2683`) and R's pre-turn of an armed type
  (`:4830-4837`) go.
- After a clear, the next tap on an empty cell places the armed type again.
  On a one-type level that is always that type.

**Running out:**
- When the stock is used up, the type stays armed.
- A tap on an empty cell is refused with the red refused edge and "No Kin left.
  After up, a tap takes one away." (final review 2026-12-18, so the refusal
  teaches the tap cycle's clear; before "Take one back first."; within spec
  15.39's "a refusal says how to go on"; the screen-reader text adds the key).
  The placement line says "Tap it to turn.", and on a pieces level whose stock
  is then used up "Tap it to turn; after up, a tap takes it away.".
- The placement ghost is not drawn while nothing can be placed, so no other
  red appears (today it draws `ThemePalette.danger()`, `game_board.gd:6082`).

**Words:**
- Each step is announced: "Kin facing down", "Cell cleared".
- The touch status line becomes "Tap to turn. After up, a tap takes it away.
  Drag to move."

**Follow-me and tutorials** follow the cycle:
- `FollowPlan` counts taps by the cycle. A turn that crosses up is a clear and
  a fresh placement (2 or more taps). A removal is the taps to clear, shown
  with tap rings, not the hold ring.
- The pinned step tables and tempo are measured again.
- The tutorial stage draws one tap ring per tap.
- Level 32's (new 41) removal caption becomes "tap it until it goes".
- Tutorial demos of levels 1-14 place facing right and show each turning tap.
  Later demos may keep a one-step facing until project 2.

**Action log:**
- A turn by tap is logged as `rotate`, as today.
- A clear by the cycle is `remove` with a new how word `cycle`. The server
  accepts it first (Part K).
- The Detailed text already says "turn or remove", so this is not new terms.

### Part D: Live fill (the whole game)

While a wave is planned, each Observer shows what it will hold once this
pulse has played. The board already computes the whole pulse on every change
(`_update_preview()`, `session.preview_pulse()`).

- **The simulation** gains a pure helper. It returns, for each Observer, what
  it will hold after this wave, its need after this wave, and a state: short,
  exact or over. Every view reads the helper; no view adds anything up itself.
- **The count** shows the forecast ("2/4" in the ring or plate, and "2 of 4" in
  words) in a ghost style while it differs from what the Observer holds now.
  The fill draws the forecast as a ghost arc. During the replay the count and
  fill rise as today.
- **Too many:**
  - The ghost spills over the rim ("5 of 4").
  - It is drawn in `light.solus` or `stage.muted`, never red, and never in
    `status.good`. Today an overfilled Observer draws in the good colour
    (`grid_cell.gd:1188`), which would now read as a success that misses.
  - High contrast gives it a shape of its own (outline only).
- **Light:** the ghost is a light, so it eases as `StageLight` does (0.5 s up,
  0.8 s down) and jumps under reduced motion. The count text changes at once.
- **Spoken:**
  - An edit's announcement ends with the forecast of each Observer whose
    forecast changed ("Observer: 2 of 4 after the pulse").
  - It is said once per change, not on every frame. The cell's description
    carries the same.
- **Shared views:** the tutorial stage and the title stage share the Observer
  drawing. The ghost and spill default off there.
- **Small cells:** a forecast that moves from "9/9" to "10/9" must not jump the
  count between forms in the middle of an edit. The layout reserves the wider
  text (SMALL CELLS, `observer_layout()`).
- **Waiting Observers** (today's 48-50): the ghost compares against the need
  after this wave.

### Part E: The Observer is the button

- **The pulse:** tapping an Observer (or Enter on it, or P) fires the pulse.
  This exists today as OBSERVER TAP.
- **Ready:** the board is ready when the forecast wins (the preview's outcome
  is a win). This is decided for the whole board, not per Observer.
  - When ready, every Observer shows a **play triangle** inside its ring and
    **breathes** gently.
  - Its spoken name becomes "Observer, ready: tap or press Enter to pulse"
    (the owner's wording plus the key, spec 15.23). The change to ready is
    announced once.
  - An Observer that alone is exact, while another is short, looks full but
    calm, with no triangle, because the triangle promises a win.
  - On the waves step's earlier waves, a win is not possible yet, so there
    is no triangle. The status line says "Tap the Observer to send this wave."
- **Every level:** ready shows on every level, the late hard ones included, because it is the same forecast the live fill and the gauge's prediction already give. On levels with Pulse, Pulse's ready halo lights on the same ready.
- **Follow-me's wave moment:** on a wave before the last, follow-me keeps its own "you copied this wave" moment. When the board equals the stored wave, the guide line says "Now tap the Observer to send this wave." ("Now Pulse, or tap the Observer." where Pulse shows), and the halos light as today. It is follow-me's alone: no triangle, no breath.
- **One meaning of ready:** this replaces both of today's meanings, the
  follow-me "board equals the stored wave" (`follow_ready()`) and level 1's "all
  stock placed" (`_guided_ready_to_pulse()`). A stored wave that wins is ready
  by this rule too.
- **The look:**
  - The triangle is the `HudIcons` play stroke.
  - The breath is the Observer's own `light.solus` glow (not Pulse's
    `stage.fill`). It is off under reduced motion and in high contrast; the
    triangle stays, so meaning is shape, not light.
  - It needs its own `LookLevel` rows.
  - A mock of the Observer's states (short, exact and ready, over, on normal
    and small cells, in both contrast modes) goes to the owner before the look
    is built.
- **Fire anyway:**
  - A tap fires even when not ready.
  - A pulse whose result is not a win is a miss. The try counts as finished
    and not won: `note_attempt`, `note_fail`, `level_finished` and the
    anonymous count go out as today, with outcome `incomplete`.
  - That feeds the follow-me and tutorial rules as today.
  - **One exception:** on the first stretch, a tap on an Observer while the
    board has no piece on it does not fire. It says "Place a Kin first." calmly,
    so a first-time player's stray tap does not end their first visit's demo.
    Doing nothing never wins (the verifier checks it), so nothing is lost.
- **A miss on the first stretch** (stars by pieces, Part G):
  - After the replay, the Observer keeps showing how it missed: "3 of 4: one
    short" or "5 of 4: one too many".
  - Words follow the never-blame list.
  - The end banner reads as today.
  - Then the board goes straight back to planning with the pieces kept. The
    miss line stays on the status line: "3 of 4: one short. Change the board,
    then tap the Observer." There is no Try again button and no result screen:
    **the board is the try again**, and only a win goes to the result screen.
    This keeps the control row from shifting when a button would appear.
  - The next try is a fresh attempt: new session, clock and timing rows.
  - It is not a fresh start for `TutorialPolicy`, so no tutorial pops up
    mid-flow. The fail counts still apply at the next fresh start.
  - After two misses in one visit, the board shows the moves once (the
    follow-me demo), as Q1 (a) decides.
  - A flip, a language change or Settings after a miss reopens the board with
    the pieces and the miss line, not the result screen.
  - "What happened" and Retry with notes are not reachable on these levels;
    `test_full_game`'s failure pass moves to a later level.
- **A miss after the first stretch:** goes to the result screen as today.
- **Celebration only for a win.** A pulse that ends a try without a win does
  not add "PERFECT WAVE" to its line or play the perfect chord. Today it can,
  because `perfect` ignores the need (`game_session.gd:766`, `game_board.gd:6797`,
  `audio_manager.gd:717`). The flood and the vibration are already held back.
  The score formula is unchanged.

### Part F: The exact rule (the whole game)

An Observer needs exactly its number, summed over the level. Too few and too
many both miss.

- **In the simulation:**
  - `_zones_met()` (`game_session.gd:713`) tests equality.
  - `zone_progress()` gains the state (short, exact, over), and `met` means
    exact.
  - The board's own copy at `game_board.gd:4536` is removed in favour of the
    session's.
  - The outcome stays `incomplete`, so play data, the server enum and the
    haptics are untouched.
- **Over before the last wave ends the try then.**
  - Delivery only grows, and a waiting Observer that is over never gains a
    mark, so an Observer that is over can never come back to exact.
  - The try ends in the wave the first Observer goes over, and the replay
    shows it at once.
  - With the quick fix below, no stored solution goes over before its last
    wave (measured).
- **Waiting Observers:** exact against the need at the end
  (`required + marks`). A fed Observer never gains a mark, and loses one only down to
  what it already holds: marks after = max(marks − 1, min(marks, delivered − required)),
  within 0 to the cap (final review 2026-12-18; the min() keeps an overfed Observer
  over). Otherwise
  catching up exactly in a middle wave would drop the need below the delivery and
  end the try (spec 15.29 amended). The stored lines of today's 48-50 hold no mark,
  so they are unchanged.
- **What happened:**
  - `AttemptAnalysis` gains a too-many note (it skips every Observer at or
    over its need today, `attempt_analysis.gd:377-411`). Wording: "O1 got 5 of
    4: one more than it asks." / "Try: send one less."
  - The spec 15.11 list ("spilled over a collector's cap") is reconciled.
  - The board's `_incomplete_reason` and the verifier's `why_not_won` learn the
    same.
- **Hints:**
  - `HintPlanner` judges "solved" by the win under the exact rule, then by
    stars.
  - The broad hint never advises sending more where that would go over.
- **The quick fix for levels 29-55:**
  - 22 levels over-deliver in their stored solutions (28 of 69 Observers).
  - Each such Observer's number is set to what its stored solution
    delivers, and then every verifier rule runs again.
  - Every text that names a changed number changes in all seven languages:
    level 38's hint "needs 60 of 70", and any other the builder finds.
  - Two tutorial demos that over-deliver (level 32 steps 2-3, and the demo
    the code map found in new 41) set their numbers to what they deliver.
  - The `_design` notes record the fix; the real redesign is project 2's.
- **Test fixtures** that win with surplus (`tests/test_base.gd:167-183`,
  `required = 1`) are made exact.

### Part G: Stars by fewest pieces (the first stretch)

Levels marked `"stars_by": "pieces"` (levels 1-10; the key's name is the
builder's) earn:
- 3 stars for a win with the best count or fewer;
- 2 for one piece over;
- 1 for any other win.

- **The count** is the pieces on the board at the Observer tap (the owner's
  rule), counted by the session. Pieces placed and taken back while exploring
  do not count.
- **ParCount** changes to the same count everywhere: the most pieces on the
  board at any pulse. Its contract ("no rule or star reads it") is rewritten.
- **The best** is `ParCount.of_solution()`.
- **The proof** is a new verifier check: an exhaustive search over every
  placement and facing with fewer pieces than the best finds no win. Its
  budget is at most 60 s per level, which bounds the boards' size and stock;
  the builder measures it. `level_slack.gd` already has an exact search to
  start from.
- **The score is hidden** on these levels:
  - no score line;
  - no points in the status line or in announcements ("Level complete. 3
    stars.");
  - no score, best score or "points to the next star" on the result screen,
    which shows the stars and "You used 2; best is 1.";
  - on level select, stars only, with no "Best" score.
- **The score is still kept:** computed and saved as today, and sent in play
  data. The server needs no change for it. `SaveManager` also keeps the fewest
  pieces of a win.
- **The par chip** stays hidden until the level has been won once. After
  that it shows "Kin 2 · best 1", so a replay has a target. On a first visit
  the board does not say a better solution exists.
  - On piece-star levels the chip is a data row: shown once the level has a star.
    "Show all controls" never brings it back before that, so `HudReveal` takes a
    "won before" input.
  - On score levels it stays a by-level row from the countdown step (14) on.
    Levels 11-13 have no chip, as today's 2-4 had none.
- **The debug console** `win` command sets stars by pieces on these levels.
- **Score levels** (11 on) keep score stars and the existing par warning.

### Part H: The HUD on the first stretch and the waves step

The rows decided by data never come back through "Show all controls":
- Pulse shows only where the level has a countdown.
- The wave readout shows only where the level has more than one wave.
- The score shows only where stars are by score.

`HudReveal`'s ALWAYS list loses PulseButton and WaveIndicator.

- **BoardLayout** gets a Pulse-absent input.
  - With no Pulse, the control row is the tray, Hint, Tutorial and Restart,
    centred.
  - Upright and in the wings, the same parts take Pulse's room.
  - The left-out Pulse must not drop the measured right wing
    (`board_layout.gd:961`, `:1031`).
  - Every give-way step taken is re-recorded in `LAYOUT_FALLBACKS`. Level 1's
    lines change too.
- **The P key** stays as an untaught shortcut, and the key line keeps
  "P pulse", because the Observer is the on-screen control for that action.
  `test_full_game` keeps firing levels with P.
- **The waves step** (11-13) has no Pulse and no countdown. The Observer fires
  each wave, and the wave readout shows (more than one wave). The countdown
  step (14) brings Pulse back, carrying the countdown, until project 2 moves
  it.
- **Skipping a replay:** with no Pulse/Skip button, Enter, P and a tap on the
  board skip as today. The replay status's spoken text names Enter.
- **Lines that name Pulse** have forms with no Pulse wherever Pulse is hidden:
  "Pick an operator, place it, then press Pulse." and the ready line.
  "Tap the triangle." (the narrow-phone ready line) is kept only where Pulse
  shows. On Pulse-free boards the ready line is "Now tap the Observer." (spoken
  "Now tap the Observer, or press Enter on it.").
- **One-wave boards** drop "Wave 1 of 1" from spoken texts.

### Part I: Teaching on the first stretch

- **Level 1** keeps its tutorial on the first visit, its guide glow, its
  silent arming and its follow-me demo.
- **The waves step (11)** and **the countdown step (14)** are teaching levels.
  Each has a cue, a first-visit tutorial and (by the cue) the first-visit demo
  of today.
- **Levels 2-10** (Q1, decided (a), my call under the owner's "finish the
  task", 2026-12-17; easy to reverse in `TutorialPolicy`):
  - They open straight onto the board. Their one new idea is on the status line
    as a "New:" line.
  - There is no tutorial pop-up and no demo on the first visit; the Tutorial
    pill is there.
  - After two misses in one visit, the board plays the demo once by itself.
  - Their "New:" lines are cues, but on 2-10 a cue no longer turns on the
    first-visit tutorial or demo.
  - The after-a-miss demo at the next fresh start (`follow_at_start`) needs two
    finished misses on 2-10, not one, matching the in-visit rule.
  - The demo plays the stored best line, so a star after a demo can be 3. There
    is no second stored line.
  - The first-visit demo on today's 2-4 (new 11-13) stays, as the owner added it
    on 2026-12-15.
  - The alternative (b) was today's rules: every level opens its tutorial on
    the first visit, and a teaching level plays the demo. It was not taken,
    because the demo plays the best line and hands the player the 3-star
    solution before they try.
- **Silent arming** stays on every one-type level.

### Part J: Words, languages, accessibility

- **Every new text** goes into all seven languages:
  - the cues;
  - "No Kin left. After up, a tap takes one away.";
  - "Cell cleared", "Kin facing down" and the other facings;
  - the forecast and ready lines;
  - "Place a Kin first.";
  - the miss lines ("3 of 4: one short", "5 of 4: one too many");
  - the miss line's second sentence ("Change the board, then tap the Observer.");
  - the too-many note;
  - the Pulse-free status lines.

  Run `i18n_extract.gd` `--todo` for nl, he, ru, pl, uk and rm, then the
  pseudo-locale sweep (also `--rtl` and upright). `test_ru_glossary` holds the
  Russian words.
- **Names:** every name comes from `Names`. "Kin" in a written line is
  `Names.signed()` where the tray shows the sign.
- **The web screen reader:** godot-aria mirrors buttons, ranges and labels,
  not grid cells. On Pulse-free boards the pulse is reached by Enter on the
  Observer and by P, and the change to ready is announced with its key, so a
  browser screen-reader player hears how to fire. This is checked on the web
  build before release.

### Part K: Play data, server, landing page

**The server** (`services/equilibrium-api`) accepts, before the game build
ships:
- levels 1-64 (`schemas.js:215`, `:260`);
- the remove how word `cycle`, in `schemas.js` and `measures.js` together.

`measures.js`'s `place_remove` ("placed and removed again within one wave")
will now count cycle overshoots; its meaning is noted in its doc.

**The game build:**
- Raised to 0.42.0.
- Attempts are sent under their build, so the old and new numberings never mix
  in the public totals.
- The admin per-level views mix numberings across builds, as at 48 → 55. That
  is accepted, and `?build=` separates them.

**The landing page:**
- "55 levels" becomes "64 levels".
- The Privacy text's "level number (1 to 55)" becomes "1 to 64".
- `docs/landing/index.html:553-554` ("Each Observer ... needs a total
  density") says "exactly".
- `deploy/site` tests update with it, and the page ships with the game build.

**Deploy order:** server, then site plus game.

### Part L: Old saves

- `SaveManager.LEVELS_VERSION` 5 and `RENUMBER_V5`:
  - level 1 stays;
  - every level n ≥ 2 moves to n + 9;
  - `progress/unlocked_through` keeps the reach.
- A save with progress unlocks 2-10 below its reach, as earlier renumberings
  did. Nothing is lost.
- The tutorial facts (`seen_`, `popped_`, `fails_`) of new 11 and 14 are
  forgotten once, so their new cues and tutorials open.
- Old stars on level 1 stay, even if piece stars would now rate that win
  higher. A replay can raise them.
- **Returning testers meet the new stretch.**
  - The migration sets a lead flag.
  - While the flag is set and some level of 2-10 has no star, the title's Play
    (and the splash's route) leads to the lowest such level.
  - The flag clears when all of 2-10 have a star or the player picks a level
    in level select.
  - Without this, every tester past level 1 would land on 11 or later and never
    see the new boards.

## 6. Order of delivery

Each step leaves the game whole and every test green. Nothing a player sees
on levels 2-55 changes before step 6, except the hands (step 3) and the
exact rule (step 1).

1. **Exact rule.** The simulation, the too-many note, the celebration
   held back on a miss, the quick fix for 29-55, the text changes, the
   fixtures, the verifier and hint wording.
2. **Live fill and the ready Observer.** First the mock to the owner, then the
   simulation helper, the cell looks, the light rules, the announcements and
   `LookLevel`.
3. **The tap cycle.** Input, refusals, texts, `FollowPlan`, tutorial taps,
   action log. The server word `cycle` is deployed first.
4. **HUD by data.** Pulse, countdown, wave readout and score rows;
   `BoardLayout` without Pulse; the Pulse-free lines.
5. **Stars by pieces.** The level key, the session count, ParCount's new
   contract, the proof in the verifier, the hidden score, the result screen and
   level select, and the miss flow (the board as the try again). Level 1 moves to piece stars
   here.
6. **The first stretch.**
   - The owner sees the nine board sketches.
   - Then: the boards, their tutorials (or none, by Q1), the renumbering and
     RENUMBER_V5, the waves step and the countdown step, the thresholds, the
     server range, the landing page, and build 0.42.0.
7. **Docs and release checks.**
   - Docs: the spec amendments (section 9), CLAUDE.md and the script headers.
   - Checks: the full test list in CLAUDE.md, shots at every phone size
     including `--touch` and `--lang he`, and the web build with a screen
     reader.

## 7. Decisions

### The owner decided (2026-12-16)

- Waves come in as their own step, after the first stretch.
- The first stretch uses matched verbs only:
  - place, turn, straight flight, Barriers, the Observer's number, stock;
  - one wave a board;
  - no countdown, gauge, score line or wave readout;
  - the live result while placing;
  - tapping the Observer fires as the payoff;
  - unmatched ideas later, one at a time, each with a "New:" line.
- Stars on the first stretch are fewest pieces: 1 for solving, 2 for one
  over, 3 for the best. The count is the pieces on the board at the Observer
  tap. The checker proves the best minimal. The score is hidden there.
- The hands are the tap cycle (A):
  - a tap on empty places facing right; each tap turns clockwise; the next tap
    after up clears;
  - hold removes as an untaught shortcut, and drag moves;
  - Enter cycles; R and X still work;
  - "Kin facing down" and "Cell cleared" are announced;
  - when out of stock, a tap on an empty cell is refused with the red edge and
    "No Kin left";
  - a full Observer shows a play triangle and breathes;
  - its spoken name is "Observer, ready: tap to pulse".
- The exact rule (a) for the whole game. Levels 29-55 get the quick fix;
  their redesign is project 2's. "Too many" looks calm, never red.
- Fire anyway (B): an Observer fires before it is exactly full; a miss shows
  and the try counts as lost.
- Build approach 2: a new first stretch before today's levels; today's 1-4 as
  the waves step; the countdown hidden until its own step; renumbering; no
  Pulse button on the first stretch; later levels keep Pulse and score stars
  until project 2.

### My calls (check these while reading)

The owner accepted every call below on 2026-12-20.

1. **Nine new boards**, so new 1-10 is the first stretch and the offset is 9.
   The board intents in Part B are mine. The owner sees the boards before
   their tutorials are written.
2. **A miss on the first stretch** shows how it missed, and the board goes
   back to planning with the pieces kept. There is no Try again button: the
   board is the try again. Only a win goes to the result screen.
3. **"Ready" is the whole board's forecast win**, not one Observer's exact
   fill. An exact Observer beside a short one looks full and calm, with no
   triangle.
4. **No pulse from an empty board** on the first stretch ("Place a Kin
   first."), so one stray tap cannot end a first visit's demo.
5. **Over before the last wave ends the try** in that wave.
6. **R and the Turn button wrap from up to right and never clear.** Only the
   tap and Enter clear after up.
7. **The ready Observer's look:**
   - the triangle from `HudIcons`;
   - the breath in the Observer's own `light.solus`, not Pulse's fill;
   - off under reduced motion and in high contrast, where the triangle stays;
   - the spoken name keeps its key.
8. **The ghost eases as a light**; the count text changes at once.
9. **The par chip** shows only after the level's first win.
10. **The score is hidden but kept** on piece-star levels: saved and sent.
    Level select shows stars only there.
11. **Data rows:** Pulse by countdown, the wave readout by waves, the score
    by score stars. "Show all controls" never brings them back on the first
    stretch.
12. **The P key still fires**, and the key line keeps "P pulse".
13. **The countdown is removed in data** (`"auto_pulse": null` on 1-13), not
    hidden in the HUD. On the countdown step, wave 1's clock starts at the first
    edit.
14. **Cue wordings** within 40 characters:
    - "New: each wave comes from elsewhere." (the brainstorm's "the next wave
      comes from somewhere else" is 45);
    - "New: each wave has a clock."
15. **"No Kin left. After up, a tap takes one away."** names the next step (spec 15.39; final review 2026-12-18, before "Take one back first.").
16. **The remove how word `cycle`** is not new terms.
17. **Old saves:**
    - progress below the reach unlocks 2-10;
    - the tutorial facts of 11 and 14 are forgotten once;
    - old level 1 stars stay.
18. **Celebration only for a win.** The perfect bonus formula is unchanged.
19. **The unrouted stream** on a winning board is shown as lost, as today,
    and is never called a mistake there.
20. **Tutorial demos of 1-14 follow the cycle** (facing right, each tap shown).
    Later demos wait for project 2.
21. **Hints and fire anyway:** hints keep today's rules, and a star earned
    after a hint still counts.
22. **The proof's budget** is at most 60 s per level.
23. **Follow-me keeps its own "wave copied" moment** on waves before the last.
    The triangle and breath mean only "this board wins".
24. **Ready shows on every level**, and Pulse's halo lights on it.
25. **A fed waiting Observer's need never falls below what it holds.**
26. **The par chip on piece-star levels** is a data row, shown once won.
27. **Returning testers are led** to the unstarred levels of 2-10 once.
28. **No shared Kin on the first stretch.** Board 7 becomes "a shorter route".
29. **Demos play the best line.** There is no second stored line, and the
    after-a-miss demo on 2-10 needs two misses.

### Decided under the owner's "finish the task" (2026-12-17)

The owner asked me to finish without stopping for questions. These would have
been the owner's questions. I took my recommended option; each is easy to
reverse.

- **Q1. Teaching on levels 2-10: (a).**
  - They go straight onto the board with a "New:" line.
  - The demo plays by itself after two misses in one visit.
  - The alternative was today's tutorial and demo on every first visit.
  - This sets the first-visit demo levels to 1 and the waves step 11-13, plus
    every cue level after 10.

## 8. Left to the builder

- The nine boards' layouts, names, stock, numbers and intros, within Part B's
  intents and the proof's budget.
- How "piece stars" is marked in the level file, and where the first-stretch
  boundary constant lives.
- The spill's exact drawing, within Part D's rules and the owner's mock review.
  The same goes for the triangle's place on plate and stacked cells.
- How the board reopens with the pieces and the miss line after a flip or a
  language change.
- How the next try after a miss is logged without a new action-log kind or new consent wording.
  If that proves impossible, the builder stops and asks, because the alternative
  changes the Detailed text.
- The mechanism that starts the countdown step's first clock at the first edit.
- How `FollowPlan` orders taps under the cycle, and its new tempo, within the
  existing fit rules.
- The proof's algorithm, and splitting the verifier run if it grows slow.

## 9. Specs and docs to amend (dated 2026-12-17, owner)

The operator-matrix spec:
- 6.3, 6.4 and 15.7: the exact rule.
- 15.5: surplus still scores; stars by pieces on the first stretch.
- 15.11: the too-many note; no result screen for a first-stretch miss.
- 15.12: static play skipped on one-wave levels; the proof.
- 13.2, 13.3, 15.9 and 15.23: the tap cycle and its texts. The Observer is the
  on-screen pulse control.
- 15.14 and 15.36: the countdown from the countdown step on; data rows.
- 15.17: hints and the exact rule.
- 15.29: waiting Observers and exact.
- 15.30: follow-me under the cycle and Q1. This also settles the existing
  clash between the 15.30 and 15.38 amendments of 2026-12-12.
- 15.34 and 15.35: the control row without Pulse.
- 15.38: par is a star rule on the first stretch; the first boards.
- 15.39: the miss words.
- 15.40: the new order, the counts and RENUMBER_V5.
- Section 7's world 1 table.

Other docs:
- `2026-11-27-simpler-start-design.md:169`: "never insert levels" is
  overturned by approach 2.
- `2026-11-30-first-run-clean-board-design.md`: the control row and Part D.
- The narrative design's A.8 day shortening applies only to levels with a
  countdown.
- `CLAUDE.md`: the level counts, lists and gestures. This includes "a
  countdown on every level", "always Pulse" and the follow-me thresholds.
- The `##` headers of every script changed.

## 10. Tests that change (summary)

- **Unit tests:**
  - `test_session` (exact, over, zone states, stars);
  - `test_entropy_and_score`, `test_par_count`, `test_attempt_analysis`,
    `test_missed_pattern`, `test_hint_planner`;
  - `test_follow_plan` (the cycle, its pins and tempo);
  - `test_tutorial_policy`, `test_hud_reveal`, `test_level_progression_format`
    (lists, the countdown schedule, allow_static, shapes, cue lists);
  - `test_board_layout`, `test_action_log` (the word `cycle`);
  - `test_cell_labels`, `test_board_visuals`, `test_stage_light`,
    `test_look_level`, `test_display_names`, `test_i18n`.
- **Verifier and tools:** `verify_levels`, `hint_player`, `level_slack`.
- **Smoke tests:** the board (follow pass, refusals, the cycle), HUD layout
  (`LAYOUT_FALLBACKS`, `CLEAN_LEVELS`), the full game (the failure pass moves
  off level 1), wave timing (the guide hold moves), touch hints, rewind,
  rotation, language and menus.
- **The rest:** `shots.gd`, `i18n_pseudo.gd`, and the `deploy/site` and
  `services/equilibrium-api` tests.

## Appendix: Project 2, "the climb after it" (not in scope)

To brainstorm after project 1 ships and has been watched:
- Waves as a designed lesson.
- Where the countdown lives once Pulse is gone.
- Colour as a puzzle element: operators change both the sum and the colour.
- The unmatched rules, one at a time.
- Stars and score after the first stretch.
- A type menu on a held blank cell once there are two or more types. Hold is
  the least-learned gesture, at about 50%.
- The redesign of levels 29-55 with readable targets.
- **Theme and music**, relayed from the side chat
  (`local_ad9dedaa-08ce-45d2-9881-e4490c0a1ea5`); not yet confirmed in this
  brainstorm:
  - "The waves are your days. You can't choose what comes, only how you meet it."
  - Basis is the rigid "should", Overlord is pushing through to burnout, and
    Equilibrium is recalibration.
  - Never punish a change; losses are weather, never words; rest is part of
    the loop.
  - Music: a new wave shifts the synth rhythm, which stays slightly off until
    the board fits. The groove returns live while planning, and the pulse adds
    a swell. A board that fits only partly keeps the beat off with a soft hum
    under it (owner, side chat, 2026-12-16).
