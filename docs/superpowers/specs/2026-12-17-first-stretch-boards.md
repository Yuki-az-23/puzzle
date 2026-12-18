# The first stretch's boards, levels 2-10 (sketch for the owner)

First world, Task 6.2 (design `2026-12-17-first-world-design.md`, Parts B, C
and G). Nine new boards after level 1 First Pulse, one idea each, before the
practice levels from 11 on. Every board: one wave, Kin [+] only, no gauge, no
countdown and no Pulse button (`"auto_pulse": null`), stars by pieces (3 at
the best count, 2 at one more, 1 otherwise), grid 3x3 to 6x6. The stored
solution uses exactly the best, places every Kin facing right and taps it
round to its facing (THE TAP CYCLE), and no Kin in it is reached by two
Emitters' streams (the verifier's new SHARED KINS check).

The cues are the brief's wording, unchanged (all within 40 characters and,
on the boards below, true).

Legend: `E>2` an Emitter facing right that sends 2 Amplitude; `O3` an
Observer that asks exactly 3; `###` a Barrier; `K>` a Kin of the best
solution and its facing; `.` an empty cell. Rows top to bottom, columns left
to right.

"Proof" is the verifier's fewest-pieces proof: every layout of fewer pieces
played, none wins. "Every layout played" counts are exhaustive (every cell
and facing, up to the stock or 3 Kins); "meets a particle" means a particle
reaches that Kin in the pulse. "Slack" is `level_slack.gd` on the board: how many
winning layouts it found and their stars.

## 2 Downstream, 4x3 - facing

```
   .   .   .   .
  E>3  .  Kv   .
   .   .  O3   .
```

- Idea: a new Kin faces right; one more tap turns it down.
- Cue: "New: tap a Kin to turn it."
- Best: 1 Kin. Proof: 1 layout of fewer pieces, 0 ms.
- Trap: the Kin facing right anywhere on the row sends the stream off the
  edge; a Kin one column early falls past the Observer.
- Slack: all 40 layouts played, 1 win (the stored one).

## 3 Full Circle, 4x4 - the tap cycle round, and away

```
  E>1  .   .   .
   .   .  O2   .
   .   .   .   .
  E>2  .  K^   .
```

- Idea: taps go right, down, left, up; a tap after up takes the Kin away.
- Cue: "New: after up, a tap takes it away."
- Picture: two Emitters on the left edge. The top one sends 1 along the top
  row, straight over the Observer (asks 2); the bottom one sends 2 along the
  bottom row. Stock 1.
- Best: 1 Kin, on the bottom stream in the Observer's column, facing up
  (placed facing right, then three taps). Proof: 1 layout of fewer pieces,
  0 ms.
- Trap: the first stream read (top left, next to the Observer) has a cell
  in line with the Observer, level 2's shape, and it never wins: facing down
  it gives 1 of 2; right and up send the 1 off the board; left sends it back
  out through its own Emitter. No Kin reaches both streams (they share no
  cell), so 1 + 2 is never made, and one Kin makes no loop.
- How a level-2 player meets it: the first tap places the Kin above the
  Observer, facing right, and the status line says so ("Kin placed on row 1,
  column 3, facing right. 0 left. Tap it to turn; after up, a tap takes it
  away."; with key hints "Tap it or press R to turn; after up, a tap takes it
  away."; final review 2026-12-18, before "Tap it to rotate."): 0 of 2. Each
  further tap writes its own line: "Kin facing down." (1 of 2), "Kin facing
  left." (0), "Kin facing up." (0). A tap on another cell is refused with the
  red edge: "No Kin left. After up, a tap takes one away." (before: "Take one
  back first."). One more tap on the Kin: "Cell cleared.", and the Kin is back
  in the tray. On the bottom stream, under the Observer, the tap places it
  facing right ("... 0 left."), then "Kin facing down.", "Kin facing left.",
  and the tap to up fills it, 2 of 2: the status line becomes the ready line,
  "Now tap the Observer." The current piece's own line, "Tap to turn. After
  up, a tap takes it away. Drag to move." (with key hints, R and X in it), is
  what the board's plan line (`_plan_status()`) says while a piece is
  current, the stock is spent and no tap has written a line of its own; each
  tap replaces it with its own line. (Walked on the real board, 2026-12-17;
  the lines corrected against the code in Task 7.1.)
- Tutorial: the same picture in small (3x4). A Kin on the top stream is
  tapped down, left, up (one tap each); one more tap and it is gone; then a
  Kin is placed on the bottom stream and tapped round to up, which fills the
  Observer (its screen-reader sentence says the bottom Emitter's 2 fill it).
- Slack: all 52 layouts played, 1 win (the stored one).

## 4 Detour, 4x4 - a Barrier

```
  Ev2  .   .   .
   .   .   .   .
  K>   .   .  Kv
   .   .  ### O2
```

- Idea: the straight line along the bottom row is blocked; two Kins route
  round the Barrier. The first board that needs two Kins.
- Cue: "New: a Barrier stops a stream."
- Best: 2 Kins. Proof: 13 layouts of fewer pieces, 0 ms.
- Trap: the one-Kin line along the bottom row runs into the Barrier.
- Every layout of up to 3 Kins played: 2 wins of 2 Kins (rows 1 and 2) and
  70 of 3; in 6 of the 70 every Kin meets a particle, the other 64 hold a
  Kin no particle reaches.
- Slack: 71 winners found, 2 at 3 stars (rows 1 and 2), 69 at 2 stars.

## 5 Just Enough, 4x4 - the exact number

```
  Ev2  .   .   .
   .   .   .   .
   .   .   .  O3
   .  E>3  .  K^
```

- Idea: two Emitters, 2 and 3; the Observer asks exactly 3, so only the 3
  is turned in and the 2 flies off.
- Cue: "New: exactly the number, no more."
- Best: 1 Kin. Proof: 1 layout, 0 ms.
- Trap: the stream met first (the 2, top left) gives 2 of 3; both give 5,
  too many. The stock is 2, so the try with both can be built.
- Every layout of up to 2 Kins played: 1 win of 1 Kin and 44 of 2; 43 are
  the stored Kin plus one that changes nothing, 1 carries the 3 round
  another way. In 12 of the 44 both Kins meet a particle.
- Slack: all 1300 layouts played, 45 wins, 1 at 3 stars, 44 at 2 stars.

## 6 Add Up, 5x3 - two streams make one number

```
  Ev1  .   .   .  Ev2
  K>   .  O3   .  K<
   .   .   .   .   .
```

- Idea: 1 + 2 = 3; both streams must arrive.
- Cue: "New: two streams can add up."
- Best: 2 Kins. Proof: 17 layouts, 1 ms.
- Trap: either stream alone is short. A Kin that takes both streams wins
  only in layouts of 3, so sharing never saves a piece.
- Slack: all 15184 layouts played, 40 wins, 1 at 3 stars, 39 at 2 stars.

## 7 Shortcut, 4x4 - the stock is tight

```
  E>2 Kv   .  ###
   .   .   .   .
   .   .  ###  .
   .  K>   .  O2
```

- Idea: the obvious route needs three Kins and the tray holds two; turning
  early needs only two.
- Cue: "New: the stock is tight."
- Best: 2 Kins (= the stock). Proof: 9 layouts, 1 ms.
- Trap: turning down at the end of the row meets the second Barrier and
  needs a third Kin the tray does not have.
- Slack: all 1104 layouts played, 1 win: with a stock of 2 the only win is
  the stored one. With a third Kin, more than the tray holds, 33 layouts
  of 3 would win, 5 of them with every Kin meeting a particle.

## 8 Two Homes, 4x4 - two Observers, two numbers

```
   .  Ev3 Ev2  .
   .   .   .   .
   .  K>   .  O3
  O2   .  K<   .
```

- Idea: each Observer asks its own number; the streams cross to reach the
  right homes.
- Cue: "New: two Observers, two numbers."
- Best: 2 Kins. Proof: 25 layouts, 2 ms.
- Trap: the near pairing (left stream to the left Observer) gives 3 of 2
  and 2 of 3.
- Every layout of up to 3 Kins played: 1 win of 2 and 29 of 3; in 5 of the
  29 every Kin meets a particle.
- Slack: all 15184 layouts played, 30 wins, 1 at 3 stars, 29 at 2 stars.

## 9 Open Field, 6x6 - everything together

```
  E>2  .  Kv   .   .   .
   .   .   .   .   .   .
   .   .   .   .  Kv  E<3
   .  ###  .   .   .   .
  E>1  .   .   .   .   .
   .  O2  K<   .  O3   .
```

- Idea: facing, a Barrier, the exact number and two Observers on a bigger
  board; the third stream (the 1) is left alone.
- Cue: "New: a bigger board."
- Best: 3 Kins (every layout of up to 3 Kins played: 2 winning layouts of
  3; the other turns the 2 down column 3). Proof: 1881 layouts of fewer
  pieces, about 0.4 s.
- Trap: the 1 runs over both Observers' row; turned into either it spoils
  that number. The straight drop of the 2 at the first cell meets the
  Barrier.
- Slack: 142 winners found, 2 at 3 stars, 140 at 2 stars.

## 10 Less Is More, 5x5 - the first squeeze

```
   .   .   .   .   .
   .   .   .   .   .
  O3  E>2 K<   .   .
   .   .   .   .   .
  K^   .   .  E<1  .
```

- Idea: the best uses fewer pieces than the U-turn a player is likely to
  build first (a guess from the board, not measured with players). A Kin
  facing left just past Emitter 1 sends its stream back through its own
  Emitter into the Observer.
- Cue: "New: the best uses fewer."
- Best: 2 Kins. Proof: 25 layouts, 1 ms.
- Trap: the U-turn round Emitter 1 (three Kins) plus the corner Kin is 4
  Kins, 1 star.
- Shared Kins: one of the 4 winning layouts of 2 shares a Kin (the corner
  stream turned up into the Kin at row 2); it is not shorter than the best
  and the stored line does not use it.
- Slack: 765 winners found, 4 at 3 stars, 235 at 2 stars, 526 at 1 star.

## Open points for the owner

- Board 3 keeps one Kin (stock 1) and gets a second Emitter that sends too
  few, so the cell a level-2 player tries first can never win and the one
  Kin has to leave it to try again; the taught way is the tap after up (a
  drag also moves it and a hold also takes it away; controller's ruling, fix
  round 2).
- Since Task 6.4 (design Q1, my call (a) under the owner's "finish the
  task"), these boards open straight onto the board with their cue: no
  first-visit tutorial and no first-visit demo (`TutorialPolicy`: the first
  stretch never gets the first-visit demo). The demo plays once after two
  misses in a visit, and at a fresh start only after two finished misses
  (`FAILS_TO_FOLLOW_STRETCH`). So on 3, 7 and 10 the lesson is the player's
  to find first. (Before Task 6.4 every one of these boards had a cue and so
  played the follow-me demo of the stored best line on its first visit,
  which gave the answer away.)
- Level 14 is now "On the Clock", the countdown step ("New: each wave has a
  clock."; at the timer setting Off "New: Pulse sends each wave."): it keeps
  the old "Turn" board and stored solution, but no longer teaches facing,
  which level 2 teaches first. (When this sketch was first written it still said
  "New: a Kin can face any way.")
- Level 5 repeats board 3's "the first stream met sends too few" (2 of 3
  from the top left stream). Judged acceptable reinforcement: 5's new idea is
  that more is too many (both streams give 5 of 3), and the stock of 2 lets
  the player build that try.
